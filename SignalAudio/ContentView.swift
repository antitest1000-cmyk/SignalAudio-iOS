import SwiftUI
import UniformTypeIdentifiers

enum MainTab: String, CaseIterable {
    case listen = "Listen", library = "Library", search = "Search", settings = "Settings"
    var icon: String { switch self { case .listen: return "waveform"; case .library: return "rectangle.stack"; case .search: return "magnifyingglass"; case .settings: return "slider.horizontal.3" } }
}
@MainActor
struct ContentView: View {
    @EnvironmentObject var music: MusicStore
    @State private var tab: MainTab = .listen
    @State private var player = false
    @State private var addMenu = false
    @State private var importer = false
    @State private var stream = false

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch tab {
                case .listen: NavigationStack { ListenView(add: { addMenu = true }) }
                case .library: NavigationStack { LibraryView(add: { addMenu = true }) }
                case .search: NavigationStack { SearchView(add: { addMenu = true }) }
                case .settings: NavigationStack { SettingsView(add: { addMenu = true }) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let current = music.current {
                MiniPlayer(track: current) { player = true }.padding(.horizontal, 14).padding(.bottom, 7)
            }
            HStack(spacing: 2) {
                ForEach(MainTab.allCases, id: \.self) { item in
                    Button { tab = item } label: {
                        VStack(spacing: 5) {
                            Image(systemName: item.icon).font(.system(size: 19, weight: tab == item ? .semibold : .regular))
                            Text(item.rawValue).font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(tab == item ? Theme.accent : Theme.secondary)
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                    }.buttonStyle(.plain).accessibilityAddTraits(tab == item ? .isSelected : [])
                }
            }.padding(.horizontal, 13).padding(.top, 5).background(Theme.background)
        }
        .background(Theme.background.ignoresSafeArea())
        .confirmationDialog("Add music", isPresented: $addMenu, titleVisibility: .visible) {
            Button("Import audio files") { importer = true }
            Button("Add authorized stream URL") { stream = true }
        }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): Task { await music.importFiles(urls) }
            case .failure(let error): music.errorMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $stream) { StreamSheet().presentationDetents([.medium, .large]) }
        .sheet(isPresented: $player) { PlayerView().presentationDragIndicator(.visible) }
        .alert("Signal Audio", isPresented: Binding(get: { music.errorMessage != nil }, set: { if !$0 { music.errorMessage = nil } })) {
            Button("OK", role: .cancel) { music.errorMessage = nil }
        } message: { Text(music.errorMessage ?? "") }
        .overlay(alignment: .top) {
            if music.importing {
                HStack(spacing: 10) { ProgressView().tint(Theme.accent); Text("Importing music…").font(.subheadline.weight(.medium)) }
                    .padding(12).background(.regularMaterial, in: Capsule()).padding(.top, 4)
                    .accessibilityLabel("Importing music")
            }
        }
    }
}
@MainActor
struct MiniPlayer: View {
    @EnvironmentObject var music: MusicStore
    var track: Track
    var open: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: open) {
                    HStack(spacing: 10) {
                        Artwork(track: track, corner: 9).frame(width: 47, height: 47)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(track.artist).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
                Button { music.togglePlayback() } label: { Image(systemName: music.isPlaying ? "pause.fill" : "play.fill").font(.title3).frame(width: 35, height: 43) }.buttonStyle(.plain).accessibilityLabel(music.isPlaying ? "Pause" : "Play")
                Button { music.next() } label: { Image(systemName: "forward.end.fill").font(.body).frame(width: 35, height: 43) }.buttonStyle(.plain).accessibilityLabel("Next")
            }.padding(9)
            GeometryReader { g in
                Capsule().fill(Theme.accent).frame(width: music.duration > 0 ? g.size.width * min(1, max(0, music.position / music.duration)) : 0)
            }.frame(height: 2).padding(.horizontal, 13)
        }
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 16)).clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
@MainActor
struct StreamSheet: View {
    @EnvironmentObject var music: MusicStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var artist = ""
    @State private var url = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Stream information") {
                    TextField("Title", text: $title)
                    TextField("Artist (optional)", text: $artist)
                    TextField("https://…", text: $url).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section { Text("Use a direct audio or HLS address that you own or have permission to play. Ordinary webpage links are not audio streams. Streams need an internet connection.").font(.footnote).foregroundStyle(.secondary) }
            }
            .navigationTitle("Add stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { if music.addStream(title: title, artist: artist, urlString: url) { dismiss() } }.disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
