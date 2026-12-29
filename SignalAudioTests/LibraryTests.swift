import Foundation
import XCTest
@testable import SignalAudio

final class LibraryTests: XCTestCase {
    func testPlainLyrics() {
        let lines = LyricParser.parse("First line\nSecond line")
        XCTAssertEqual(lines.map(\.text), ["First line", "Second line"])
        XCTAssertNil(lines.first?.time)
    }
    func testLRCParsingAndSorting() {
        let lines = LyricParser.parse("[00:10.50]Second\n[00:02.125][00:07.1]First")
        XCTAssertEqual(lines.map(\.text), ["First", "First", "Second"])
        XCTAssertEqual(lines[0].time ?? 0, 2.125, accuracy: 0.001)
        XCTAssertEqual(lines[1].time ?? 0, 7.1, accuracy: 0.001)
        XCTAssertEqual(lines[2].time ?? 0, 10.5, accuracy: 0.001)
    }
    func testLibraryRoundTrip() throws {
        let song = Track(title: "Example", source: .file, location: "example.m4a", favorite: true)
        let p = Playlist(name: "Test", trackIDs: [song.id])
        let state = LibraryState(tracks: [song], playlists: [p], history: [song.id], queue: [song.id], index: 0, position: 12, repeatMode: .one)
        let data = try JSONEncoder().encode(state)
        let value = try JSONDecoder().decode(LibraryState.self, from: data)
        XCTAssertEqual(value.tracks.first?.title, "Example")
        XCTAssertEqual(value.playlists.first?.trackIDs, [song.id])
        XCTAssertEqual(value.queue, [song.id])
        XCTAssertEqual(value.position, 12)
        XCTAssertEqual(value.repeatMode, .one)
    }
    func testYouTubeHandoffURLs() {
        let search = YouTubeCatalog.searchURL(query: "A & B")
        XCTAssertEqual(search?.host, "music.youtube.com")
        XCTAssertEqual(URLComponents(url: search!, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "A & B")
        let watch = YouTubeCatalog.musicURL(videoID: "example")
        XCTAssertEqual(watch?.path, "/watch")
        XCTAssertEqual(URLComponents(url: watch!, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "example")
        XCTAssertNil(YouTubeCatalog.musicURL(videoID: ""))
    }
    func testTimeAndRepeat() {
        XCTAssertEqual(timeText(65.12), "1:05")
        XCTAssertEqual(timeText(.infinity), "0:00")
        XCTAssertEqual(RepeatMode.off.next, .all)
        XCTAssertEqual(RepeatMode.all.next, .one)
        XCTAssertEqual(RepeatMode.one.next, .off)
    }
}
