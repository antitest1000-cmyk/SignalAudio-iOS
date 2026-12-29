import Foundation
import SwiftUI

struct YouTubeVideo: Identifiable, Decodable {
    struct VideoIdentifier: Decodable { var videoId: String? }
    struct Thumbnail: Decodable { var url: URL }
    struct Snippet: Decodable {
        var title: String
        var channelTitle: String
        var thumbnails: [String: Thumbnail]?
    }
    var identifier: VideoIdentifier
    var snippet: Snippet
    enum CodingKeys: String, CodingKey { case identifier = "id", snippet }
    var id: String { identifier.videoId ?? "" }
    var thumbnail: URL? { (snippet.thumbnails?["medium"] ?? snippet.thumbnails?["default"])?.url }
    var watchURL: URL? { YouTubeCatalog.musicURL(videoID: id) }
}
struct YouTubeCatalog {
    private struct SearchResponse: Decodable { var items: [YouTubeVideo] }
    static var apiKey: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "YouTubeDataAPIKey") as? String else { return nil }
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return key.isEmpty || key.hasPrefix("$(") ? nil : key
    }
    static func musicURL(videoID: String) -> URL? {
        guard !videoID.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "https"; components.host = "music.youtube.com"; components.path = "/watch"
        components.queryItems = [URLQueryItem(name: "v", value: videoID)]
        return components.url
    }
    static func searchURL(query: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"; components.host = "music.youtube.com"; components.path = "/search"
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        return components.url
    }
    enum CatalogError: LocalizedError {
        case missingKey, rejected(Int), invalidRequest
        var errorDescription: String? {
            switch self {
            case .missingKey: return "The YouTube Data API key is not configured."
            case .rejected(let status): return "YouTube returned HTTP \(status). Check your API access, restrictions, and quota."
            case .invalidRequest: return "The catalog request was invalid."
            }
        }
    }
    static func search(query: String) async throws -> [YouTubeVideo] {
        guard let key = apiKey else { throw CatalogError.missingKey }
        var components = URLComponents()
        components.scheme = "https"; components.host = "www.googleapis.com"; components.path = "/youtube/v3/search"
        components.queryItems = [
            .init(name: "part", value: "snippet"),
            .init(name: "q", value: query),
            .init(name: "type", value: "video"),
            .init(name: "videoCategoryId", value: "10"),
            .init(name: "maxResults", value: "25"),
            .init(name: "key", value: key)
        ]
        guard let url = components.url else { throw CatalogError.invalidRequest }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 25
        if let identifier = Bundle.main.bundleIdentifier { request.setValue(identifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier") }
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CatalogError.invalidRequest }
        guard (200..<300).contains(http.statusCode) else { throw CatalogError.rejected(http.statusCode) }
        return try JSONDecoder().decode(SearchResponse.self, from: data).items.filter { !$0.id.isEmpty }
    }
}
@MainActor
struct YouTubeCatalogView: View {
    @Environment(\.openURL) private var openURL
    @State private var query = ""
    @State private var results: [YouTubeVideo] = []
    @State private var loading = false
    @State private var searched = false
    @State private var error: String?
    @State private var task: Task<Void, Never>?
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                TextField("Search YouTube Music", text: $query).autocorrectionDisabled().submitLabel(.search).onSubmit { search() }
                if !query.isEmpty { Button { task?.cancel(); loading = false; query = ""; results = []; searched = false; error = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary) }.accessibilityLabel("Clear search") }
            }.padding(15).background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
            Button { search() } label: {
                HStack {
                    Text(YouTubeCatalog.apiKey == nil ? "Search in YouTube Music" : "Search YouTube catalog").font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: YouTubeCatalog.apiKey == nil ? "arrow.up.right" : "magnifyingglass")
                }.padding(14).foregroundStyle(Theme.background).background(Theme.accent, in: RoundedRectangle(cornerRadius: 14))
            }.buttonStyle(.plain).disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loading)
            if YouTubeCatalog.apiKey == nil {
                EmptyLibrary(icon: "play.rectangle", title: "Explore YouTube Music", detail: "Search opens the official service. Configure a YouTube Data API key in the Xcode project for in-app search results.")
            } else {
                HStack {
                    Text("YouTube results").font(.headline)
                    Spacer()
                    if !query.isEmpty, let url = YouTubeCatalog.searchURL(query: query) { Link("Open in YouTube Music", destination: url).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent) }
                }
                if loading { ProgressView().frame(maxWidth: .infinity).padding(16) }
                if let error { Text(error).font(.footnote).foregroundStyle(Theme.secondary) }
                if searched && results.isEmpty && !loading && error == nil { EmptyLibrary(icon: "music.note", title: "No results", detail: "Try a different search.") }
                LazyVStack(spacing: 14) {
                    ForEach(results) { video in
                        if let url = video.watchURL {
                            Link(destination: url) {
                                HStack(spacing: 12) {
                                    AsyncImage(url: video.thumbnail) { image in
                                        image.resizable().scaledToFit()
                                    } placeholder: {
                                        Rectangle().fill(Theme.surface).overlay(Image(systemName: "play.rectangle").foregroundStyle(Theme.secondary))
                                    }.frame(width: 112, height: 63)
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(video.snippet.title).font(.subheadline.weight(.medium)).foregroundStyle(.white).lineLimit(3)
                                        Text(video.snippet.channelTitle).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(Theme.accent)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
            Text("Playback is handled by YouTube Music. Your account, region, and membership determine its playback features and ads.").font(.footnote).foregroundStyle(Theme.secondary)
        }.onDisappear { task?.cancel(); loading = false }
    }
    private func search() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !loading else { return }
        guard YouTubeCatalog.apiKey != nil else {
            if let url = YouTubeCatalog.searchURL(query: trimmed) { openURL(url) }
            return
        }
        task?.cancel(); loading = true; error = nil; results = []; searched = true
        task = Task { @MainActor in
            do {
                let response = try await YouTubeCatalog.search(query: trimmed)
                if !Task.isCancelled { results = response; loading = false }
            } catch {
                if !Task.isCancelled {
                    // Report status only, never print a request URL containing the API key.
                    self.error = (error as? YouTubeCatalog.CatalogError)?.localizedDescription ?? "Unable to reach the YouTube catalog. Try again or open YouTube Music."
                    loading = false
                }
            }
        }
    }
}
