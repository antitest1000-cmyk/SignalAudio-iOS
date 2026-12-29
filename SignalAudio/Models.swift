import Foundation

enum TrackSource: String, Codable, CaseIterable {
    case file, stream
}
struct Track: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var artist: String = "Unknown Artist"
    var album: String = "Unknown Album"
    var source: TrackSource
    var location: String
    var duration: Double = 0
    var artwork: String?
    var favorite = false
    var added = Date()
    var lyrics: String = ""
    var subtitle: String { artist == "Unknown Artist" ? album : artist }
}
struct Playlist: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var trackIDs: [UUID] = []
    var created = Date()
}
enum RepeatMode: String, Codable, CaseIterable {
    case off, all, one
    var next: Self { switch self { case .off: return .all; case .all: return .one; case .one: return .off } }
}
struct LibraryState: Codable {
    var tracks: [Track] = []
    var playlists: [Playlist] = []
    var history: [UUID] = []
    var queue: [UUID] = []
    var index: Int?
    var position: Double = 0
    var repeatMode: RepeatMode = .off
    var shuffled = false
}
struct LyricLine: Identifiable, Hashable {
    var id: Int
    var time: Double?
    var text: String
}
enum LyricParser {
    static func parse(_ raw: String) -> [LyricLine] {
        let regex = try! NSRegularExpression(pattern: #"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]"#)
        var values: [(Double?, String)] = []
        for line in raw.components(separatedBy: .newlines) {
            let ns = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: ns.length))
            if matches.isEmpty {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty && !trimmed.hasPrefix("[") { values.append((nil, trimmed)) }
                continue
            }
            let end = NSMaxRange(matches.last!.range)
            let content = ns.substring(from: end).trimmingCharacters(in: .whitespaces)
            for match in matches {
                let minutes = Double(ns.substring(with: match.range(at: 1))) ?? 0
                let seconds = Double(ns.substring(with: match.range(at: 2))) ?? 0
                let fracRange = match.range(at: 3)
                let fraction = fracRange.location == NSNotFound ? 0 : (Double(ns.substring(with: fracRange)) ?? 0) / pow(10, Double(fracRange.length))
                values.append((minutes * 60 + seconds + fraction, content))
            }
        }
        if values.contains(where: { $0.0 != nil }) {
            values = values.filter { $0.0 != nil }.sorted { ($0.0 ?? 0) < ($1.0 ?? 0) }
        }
        return values.enumerated().map { LyricLine(id: $0.offset, time: $0.element.0, text: $0.element.1) }
    }
}
func timeText(_ t: Double) -> String {
    guard t.isFinite, t >= 0 else { return "0:00" }
    let seconds = Int(min(t, 864000))
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
}
