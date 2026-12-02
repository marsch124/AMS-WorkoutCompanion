import Foundation
import Observation
import Security
import SpotifyiOS
import UIKit
import WorkoutCore

/// 3.7 (his pick): his gym playlist on Spotify, through Spotify's own iOS kit (App Remote).
/// Connect once (Spotify opens, he allows it, the app comes back); the link holds about an hour.
/// The first rest end of a gym visit starts his playlist, later ones let it play on.
/// Every failure is quiet: the music then behaves as in 3.6, and the screens say what is missing.
@MainActor
@Observable
final class SpotifyRemote: NSObject {
    static let shared = SpotifyRemote()

    /// The app's public id at Spotify (not a secret); the secret is never in the app.
    private static let clientID = "5f40f22788214d84a2c733054f588bb7"
    private static let redirect = URL(string: "amsworkouts://spotify-callback")!

    private(set) var connected = false
    /// Words for Settings and the machine page when something went wrong ("Spotify said no").
    private(set) var problem: String?
    /// 3.7.1: the playlist should have started at a rest end but Spotify did not take it — the machine page offers a button.
    private(set) var startFailed = false

    /// The visit his playlist was started for; later rest ends of that visit only let it play on.
    private var startedFor: UUID?
    /// From Settings › Connect: once linked, the music Spotify started is paused again.
    private var pauseAfterConnect = false
    /// What to play as soon as the link is up (a rest end that came while connecting).
    private var waiting: RestEndMusic?

    private let quiet = ProcessInfo.processInfo.arguments.contains("-uitest")

    @ObservationIgnored private lazy var remote: SPTAppRemote = {
        let r = SPTAppRemote(configuration: SPTConfiguration(clientID: Self.clientID, redirectURL: Self.redirect),
                             logLevel: .none)
        r.delegate = self
        return r
    }()

    /// True when the Spotify app is on this device (never on the Mac).
    var installed: Bool {
        guard !quiet, let url = URL(string: "spotify:") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    /// The line Settings shows.
    var status: String {
        if !installed { return "Spotify app not on this device" }
        if connected { return "Connected" }
        return problem ?? "Not connected"
    }

    // MARK: Connecting

    /// Settings › Connect Spotify: Spotify opens, he allows it once, the app comes back; music Spotify started is paused.
    func connectFromSettings() {
        pauseAfterConnect = true
        authorize(playing: "")
    }

    /// Machine page › Connect: Spotify opens and starts his playlist straight away, then comes back.
    func connectAndPlay(_ playlist: String, visit: UUID) {
        pauseAfterConnect = false
        startFailed = false
        startedFor = visit
        authorize(playing: playlist)
    }

    /// 3.7.2: Spotify opens for a moment, starts the playlist and sends him back (only with the app in front).
    private func wake(_ playlist: String, visit: UUID) {
        guard UIApplication.shared.applicationState == .active else {
            startFailed = true
            return
        }
        pauseAfterConnect = false
        startedFor = visit
        startFailed = false
        authorize(playing: playlist)
    }

    private func authorize(playing uri: String) {
        guard !quiet else { return }
        problem = nil
        remote.authorizeAndPlayURI(uri) { [weak self] ok in
            Task { @MainActor in
                if !ok {
                    self?.problem = "Spotify did not open — is it installed and signed in?"
                    if !uri.isEmpty { self?.startFailed = true }
                }
            }
        }
    }

    /// amsworkouts://spotify-callback — Spotify's answer. True when the address was Spotify's.
    @discardableResult
    func handle(_ url: URL) -> Bool {
        guard url.scheme == "amsworkouts", url.host == "spotify-callback" else { return false }
        let answer = remote.authorizationParameters(from: url)
        if let token = answer?[SPTAppRemoteAccessTokenKey] {
            Token.save(token)
            remote.connectionParameters.accessToken = token
            remote.connect()
        } else {
            pauseAfterConnect = false
            startFailed = true
            problem = answer?[SPTAppRemoteErrorDescriptionKey].map { "Spotify said: \($0)" } ?? "Spotify did not allow the link."
        }
        return true
    }

    /// Back in front: link again with the saved key, while it still holds (Spotify must be running).
    func reconnectIfUseful() {
        guard !quiet, !connected, !SoundChoice.load().gymPlaylist.isEmpty, let token = Token.load() else { return }
        remote.connectionParameters.accessToken = token
        remote.connect()
    }

    /// Leaving the app: Spotify's kit asks to let go, and to link again on return.
    func disconnect() {
        guard !quiet, remote.isConnected else { return }
        remote.disconnect()
    }

    // MARK: The rest ends

    func restEnded(visit: UUID, pauseInRest: Bool) {
        guard !quiet else { return }
        let playlist = SoundChoice.load().gymPlaylist
        switch RestEndMusic.decide(playlist: playlist, connected: connected, startedFor: startedFor, visit: visit) {
        case .asBefore:
            guard !playlist.isEmpty else { return }
            if startedFor != visit {
                // 3.7.2: his test — the link is almost always gone by the rest end: a paused Spotify is put to sleep
                // by the iPhone, which cuts the link. So the first rest end wakes Spotify the way "Play playlist" does:
                // Spotify opens for a moment, starts the playlist and sends him straight back.
                Cues.shared.whenSoundFree { [weak self] in self?.wake(playlist, visit: visit) }
            } else if pauseInRest, Token.load() != nil {
                // A later rest: 3.6's letting go makes Spotify play on; with the link back, make sure.
                waiting = .resume
                reconnectIfUseful()
            }
        case .startPlaylist(let uri):
            startedFor = visit
            play(.startPlaylist(uri))
        case .resume:
            // 3.6's letting go already makes Spotify play on; this makes sure — unless he keeps music running anyway.
            if pauseInRest { play(.resume) }
        }
    }

    /// 3.7.1: asked only once the app has let go of the sound (Spotify refused while "Set 2" was still speaking),
    /// tried a second time a moment later, and on a second no the machine page offers "Play playlist".
    private func play(_ what: RestEndMusic?) {
        guard let what else { return }
        Cues.shared.whenSoundFree { [weak self] in self?.send(what, tries: 2) }
    }

    private func send(_ what: RestEndMusic, tries: Int) {
        guard let player = remote.playerAPI, remote.isConnected else {
            if case .startPlaylist(let uri) = what, let visit = startedFor { wake(uri, visit: visit) }
            return
        }
        let answer: SPTAppRemoteCallback = { [weak self] _, error in
            Task { @MainActor in
                guard let self else { return }
                if error == nil {
                    self.startFailed = false
                } else if tries > 1 {
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    self.send(what, tries: tries - 1)
                } else if case .startPlaylist(let uri) = what, let visit = self.startedFor {
                    // 3.7.2: Spotify did not take it through the link — wake it instead.
                    self.wake(uri, visit: visit)
                }
            }
        }
        switch what {
        case .startPlaylist(let uri): player.play(uri, callback: answer)
        case .resume: player.resume(answer)
        case .asBefore: break
        }
    }

    /// The saved key with its time; Spotify's keys last an hour, so it counts as gone after 55 minutes.
    enum Token {
        private static let service = "ams.workouts.spotify"
        private static let life: TimeInterval = 55 * 60

        private static var match: [String: Any] {
            [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
             kSecAttrAccount as String: "token"]
        }

        static func save(_ token: String) {
            let data = Data("\(Date().timeIntervalSince1970)|\(token)".utf8)
            SecItemDelete(match as CFDictionary)
            var add = match
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(add as CFDictionary, nil)
        }

        static func load() -> String? {
            var q = match
            q[kSecReturnData as String] = true
            var out: CFTypeRef?
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data,
                  let text = String(data: data, encoding: .utf8), let bar = text.firstIndex(of: "|"),
                  let when = TimeInterval(text[..<bar]) else { return nil }
            guard Date().timeIntervalSince1970 - when < life else { return nil }
            return String(text[text.index(after: bar)...])
        }
    }
}

extension SpotifyRemote: SPTAppRemoteDelegate {
    nonisolated func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        Task { @MainActor in
            connected = true
            problem = nil
            if pauseAfterConnect {
                pauseAfterConnect = false
                remote.playerAPI?.pause(nil)
            }
            if let w = waiting {
                waiting = nil
                play(w)
            }
        }
    }

    nonisolated func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        Task { @MainActor in
            connected = false
            // A rest end was waiting for the link: the playlist did not start — the machine page says so.
            if case .startPlaylist = waiting { startFailed = true }
            waiting = nil
        }
    }

    nonisolated func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        Task { @MainActor in connected = false }
    }
}

/// 3.7: the playlist's name, from Spotify's public page about it (no sign-in needed). Nil when offline or unknown.
enum SpotifyName {
    static func of(_ uri: String) async -> String? {
        guard let page = SpotifyLink.webURL(of: uri),
              var parts = URLComponents(string: "https://open.spotify.com/oembed") else { return nil }
        parts.queryItems = [URLQueryItem(name: "url", value: page.absoluteString)]
        guard let url = parts.url,
              let (data, reply) = try? await URLSession.shared.data(from: url),
              (reply as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String, !title.isEmpty else { return nil }
        return title
    }
}
