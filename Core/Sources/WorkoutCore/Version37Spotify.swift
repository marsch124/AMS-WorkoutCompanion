import Foundation

/// 3.7 (his pick): his gym playlist on Spotify. Reads what he pastes from Spotify's "Copy link".
public enum SpotifyLink {
    /// https://open.spotify.com/playlist/<id>?si=… (also with /intl-xx/ or /user/…/), or spotify:playlist:<id>
    /// → spotify:playlist:<id>. Anything else (a song, an album, words) → nil.
    public static func playlistURI(from text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var id: Substring?
        if t.hasPrefix("spotify:") {
            let parts = t.split(separator: ":")
            if let i = parts.firstIndex(of: "playlist"), i + 1 < parts.count { id = parts[i + 1] }
        } else if let url = URL(string: t), let host = url.host?.lowercased(),
                  host == "open.spotify.com" {
            let parts = url.path.split(separator: "/")
            if let i = parts.firstIndex(of: "playlist"), i + 1 < parts.count { id = parts[i + 1] }
        }
        guard let id, id.count == 22,  // Spotify's ids are 22 letters and digits
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return "spotify:playlist:\(id)"
    }

    /// The web address of a playlist, for asking Spotify its name.
    public static func webURL(of uri: String) -> URL? {
        guard uri.hasPrefix("spotify:playlist:") else { return nil }
        return URL(string: "https://open.spotify.com/playlist/\(uri.dropFirst("spotify:playlist:".count))")
    }
}

/// 3.7: what happens to the music when a gym rest ends.
public enum RestEndMusic: Equatable, Sendable {
    /// As in 3.6: whatever was playing plays on.
    case asBefore
    /// The first rest end of the visit: his playlist starts.
    case startPlaylist(String)
    /// A later rest end: the playlist plays on where it stopped.
    case resume

    public static func decide(playlist: String, connected: Bool, startedFor visit: UUID?, visit now: UUID) -> RestEndMusic {
        guard !playlist.isEmpty, connected else { return .asBefore }
        return visit == now ? .resume : .startPlaylist(playlist)
    }
}
