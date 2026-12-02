import AMSIcons
import SwiftUI
import WorkoutCore

/// Settings → Sounds (since 1.23): the "rest over" sound, the vibration and the spoken countdown.
/// Nothing is kept until Save.
struct SoundsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft = SoundChoice.load()
    /// 3.7: what he pasted or typed into the playlist box; emptied once it is read as a playlist.
    @State private var link = ""
    private var spotify: SpotifyRemote { .shared }

    var body: some View {
        Form {
            Section("Rest over sound") {
                ForEach(RestSound.allCases, id: \.self) { s in
                    row(s.title, chosen: draft.restSound == s, id: "sounds-sound-\(s.rawValue)") {
                        draft.restSound = s
                        Cues.shared.preview(s)
                    }
                }
            }
            Section("Vibration") {
                ForEach(Buzz.allCases, id: \.self) { b in
                    row(b.title, chosen: draft.buzz == b, id: "sounds-buzz-\(b.rawValue)") {
                        draft.buzz = b
                        Cues.shared.preview(b)
                    }
                }
            }
            Section {
                Toggle("Spoken countdown", isOn: $draft.spokenCountdown)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("sounds-spoken")
            } footer: {
                Text("Says three, two, one and the halfway point in interval workouts.")
            }
            // 3.6, his music round.
            Section {
                Toggle("Pause music during rests", isOn: $draft.pauseMusicInRest)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("sounds-pause-music")
            } footer: {
                Text("At the gym your music pauses when a rest starts and plays on when it ends. One press on the AirPods still stops or starts it at any time.")
            }
            Section {
                Toggle("Double nod = Set done", isOn: $draft.nodSetDone)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("sounds-nod")
            } footer: {
                Text("With AirPods Pro, 3 or Max in: nod twice, quickly, on a machine page to save the set. Or say \"Hey Siri, set done in Workout Companion\".")
            }
            // 3.7, his pick: his own Spotify playlist when a gym rest ends.
            Section {
                if !draft.gymPlaylist.isEmpty {
                    HStack {
                        Label(draft.gymPlaylistName.isEmpty ? "Playlist chosen" : draft.gymPlaylistName,
                              systemImage: "music.note.list")
                            .foregroundStyle(Theme.ink)
                            .accessibilityIdentifier("sounds-playlist-name")
                        Spacer()
                        Button(role: .destructive) {
                            draft.gymPlaylist = ""
                            draft.gymPlaylistName = ""
                        } label: {
                            Label("Remove", systemImage: "minus.circle")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("sounds-playlist-remove")
                    }
                }
                HStack {
                    TextField(draft.gymPlaylist.isEmpty ? "Spotify playlist link" : "Another playlist link", text: $link)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("sounds-playlist")
                    PasteButton(payloadType: String.self) { texts in
                        if let text = texts.first { Task { @MainActor in link = text } }
                    }
                    .labelStyle(.titleAndIcon)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(Theme.accent)
                }
                if !link.trimmingCharacters(in: .whitespaces).isEmpty, SpotifyLink.playlistURI(from: link) == nil {
                    Text("Not a Spotify playlist link")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("sounds-playlist-wrong")
                }
                HStack {
                    Button { spotify.connectFromSettings() } label: {
                        Label(spotify.connected ? "Connect again" : "Connect Spotify", systemImage: "link")
                            .lineLimit(1)
                    }
                    .layoutPriority(1)
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(!spotify.installed)
                    .accessibilityIdentifier("sounds-spotify-connect")
                    Spacer()
                    Text(spotify.status)
                        .font(.footnote)
                        .foregroundStyle(spotify.connected ? .green : Theme.muted)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("sounds-spotify-status")
                }
            } header: {
                Text("Gym playlist")
            } footer: {
                Text("In Spotify: ••• › Share › Copy link, then Paste here. When the first rest of a gym visit ends, this playlist starts; after later rests it plays on. Connect Spotify once at the start: the link lasts about an hour.")
            }
            .onChange(of: link) { _, text in
                guard let uri = SpotifyLink.playlistURI(from: text) else { return }
                // Emptied a moment later: a box being typed in ignores a change made while it reports one.
                DispatchQueue.main.async { link = "" }
                draft.gymPlaylist = uri
                draft.gymPlaylistName = ""
                Task {
                    if let name = await SpotifyName.of(uri), draft.gymPlaylist == uri { draft.gymPlaylistName = name }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .readableWidth(680)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Sounds")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .bottomActions(cancel: { dismiss() }, save: {
            draft.save()
            dismiss()
        }, cancelID: "sounds-cancel", saveID: "sounds-save")
    }

    private func row(_ title: String, chosen: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Theme.ink)
                Spacer()
                if chosen { ControlMarkView(.check, size: 18, colour: Theme.accent) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}
