import XCTest
@testable import WorkoutCore

/// 3.7: the gym playlist — reading Spotify's "Copy link", and what a rest end does to the music.
final class Version37Tests: XCTestCase {
    func testPlaylistLinks() {
        let id = "37i9dQZF1DXdxcBWuJkbcy"
        XCTAssertEqual(SpotifyLink.playlistURI(from: " https://open.spotify.com/playlist/\(id)?si=abc123 \n"), "spotify:playlist:\(id)")
        XCTAssertEqual(SpotifyLink.playlistURI(from: "https://open.spotify.com/intl-de/playlist/\(id)"), "spotify:playlist:\(id)")
        XCTAssertEqual(SpotifyLink.playlistURI(from: "spotify:playlist:\(id)"), "spotify:playlist:\(id)")
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://open.spotify.com/track/\(id)"))
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://example.com/playlist/\(id)"))
        XCTAssertNil(SpotifyLink.playlistURI(from: "my gym songs"))
        XCTAssertEqual(SpotifyLink.webURL(of: "spotify:playlist:\(id)")?.absoluteString, "https://open.spotify.com/playlist/\(id)")
    }

    func testRestEndMusicAndOldFiles() throws {
        let a = UUID(), b = UUID(), p = "spotify:playlist:x"
        XCTAssertEqual(RestEndMusic.decide(playlist: "", connected: true, startedFor: nil, visit: a), .asBefore)
        XCTAssertEqual(RestEndMusic.decide(playlist: p, connected: false, startedFor: nil, visit: a), .asBefore)
        XCTAssertEqual(RestEndMusic.decide(playlist: p, connected: true, startedFor: nil, visit: a), .startPlaylist(p))
        XCTAssertEqual(RestEndMusic.decide(playlist: p, connected: true, startedFor: a, visit: a), .resume)
        XCTAssertEqual(RestEndMusic.decide(playlist: p, connected: true, startedFor: b, visit: a), .startPlaylist(p))
        let old = try JSONDecoder().decode(SoundChoice.self, from: Data(#"{"restSound":"soft","pauseMusicInRest":true}"#.utf8))
        XCTAssertEqual(old.gymPlaylist, "")
        XCTAssertEqual(old.gymPlaylistName, "")
    }
}
