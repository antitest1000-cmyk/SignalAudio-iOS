import SwiftUI

@MainActor
struct ListenView: View {
    @EnvironmentObject var music: MusicStore
    var add: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Header(title: "Listen", action: add)
                if let featured = music.recent.first ?? music.tracks.first {
                    Button {
                        music.play(music.recent.isEmpty ? music.tracks : music.recent, startID: featured.id)
                    } label: {
                        HStack(spacing: 18) {
                            Artwork(track: featured, corner: 18).frame(width: 120, height: 120)
                            VStack(alignment: .leading, spacing: 8) {
                                Text(music.recent.isEmpty ? "Start listening" : "Pick up again").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                                Text(featured.title).font(.title2.bold()).lineLimit(2)
                                Text(featured.artist).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(1)
                                Image(systemName: "play.fill").font(.body.weight(.semibold)).foregroundStyle(Theme.background)
                                    .frame(width: 38, height: 38).background(Theme.accent, in: Circle())
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(15).frame(maxWidth: .infinity, alignment: .leading)
                        .background(LinearGradient(colors: [Theme.elevated, Theme.surface], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26))
                    }.buttonStyle(.plain)
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        Image(systemName: "waveform.circle").font(.system(size: 58, weight: .ultraLight)).foregroundStyle(Theme.accent)
                        Text("Your music.\nOn your terms.").font(.system(size: 32, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                        Text("Import songs from Files or add an authorized audio stream.").foregroundStyle(Theme.secondary).font(.subheadline)
                        Button(action: add) { Label("Add music", systemImage: "plus").font(.subheadline.weight(.semibold)).padding(.vertical, 12).padding(.horizontal, 18).foregroundStyle(Theme.background).background(Theme.accent, in: Capsule()) }.buttonStyle(.plain)
                    }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                        .background(LinearGradient(colors: [Theme.elevated, Theme.surface], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26))
                }
                HStack(spacing: 12) {
                    NavigationLink { CollectionView(title: "Favorites", kind: .favorites) } label: { collectionTile("Favorites", count: music.favorites.count, icon: "heart.fill") }
                    NavigationLink { CollectionView(title: "On device", kind: .local) } label: { collectionTile("On device", count: music.userFiles.count, icon: "arrow.down.circle.fill") }
                }.buttonStyle(.plain)
                if !music.recent.isEmpty {
                    SectionLabel(text: "Recently played")
                    TrackList(tracks: Array(music.recent.prefix(7)))
                }
                if !music.tracks.isEmpty {
                    SectionLabel(text: "Recently added")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 15) {
                            ForEach(Array(music.tracks.prefix(12))) { t in
                                Button { music.play(music.tracks, startID: t.id) } label: {
                                    VStack(alignment: .leading, spacing: 7) {
                                        Artwork(track: t, corner: 14).frame(width: 128, height: 128)
                                        Text(t.title).font(.subheadline.weight(.semibold)).lineLimit(1).frame(width: 128, alignment: .leading)
                                        Text(t.artist).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                                    }
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }.padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 22)
        }.scrollIndicators(.hidden).background(Theme.background).toolbar(.hidden, for: .navigationBar)
    }
    private func collectionTile(_ title: String, count: Int, icon: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 9) {
                Image(systemName: icon).font(.title3).foregroundStyle(Theme.accent)
                Text(title).font(.subheadline.weight(.semibold))
                Text("\(count) tracks").font(.caption).foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.secondary)
        }.padding(15).frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
    }
}
enum LibraryCategory: String, CaseIterable { case songs = "Songs", albums = "Albums", artists = "Artists", playlists = "Playlists" }
enum CollectionKind: Hashable { case favorites, local, history, album(String), artist(String), playlist(UUID) }
@MainActor
struct LibraryView: View {
    @EnvironmentObject var music: MusicStore
    var add: () -> Void
    @State private var filter: LibraryCategory = .songs
    @State private var create = false
    @State private var name = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                Header(title: "Library", action: add)
                HStack {
                    Text("\(music.tracks.count) tracks").font(.subheadline).foregroundStyle(Theme.secondary)
                    Spacer()
                    Button { name = ""; create = true } label: { Label("New playlist", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent) }.buttonStyle(.plain)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        ForEach(LibraryCategory.allCases, id: \.self) { category in
                            Button { filter = category } label: {
                                Text(category.rawValue).font(.subheadline.weight(.semibold))
                                    .padding(.vertical, 10).padding(.horizontal, 17)
                                    .foregroundStyle(category == filter ? Theme.background : .white)
                                    .background(category == filter ? Theme.accent : Theme.surface, in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                switch filter {
                case .songs:
                    if music.tracks.isEmpty { EmptyLibrary(icon: "music.note.list", title: "No tracks yet", detail: "Add audio files to make this library yours.") }
                    else { TrackList(tracks: music.tracks) }
                case .albums:
                    let albums = Dictionary(grouping: music.tracks, by: \.album)
                    if albums.isEmpty { EmptyLibrary(icon: "square.stack", title: "No albums yet", detail: "Album tags from imported music appear here.") }
                    ForEach(albums.keys.sorted(), id: \.self) { key in
                        NavigationLink { CollectionView(title: key, kind: .album(key)) } label: {
                            groupRow(title: key, count: albums[key]?.count ?? 0, track: albums[key]?.first, symbol: "square.stack")
                        }.buttonStyle(.plain)
                    }
                case .artists:
                    let artists = Dictionary(grouping: music.tracks, by: \.artist)
                    if artists.isEmpty { EmptyLibrary(icon: "person.crop.circle", title: "No artists yet", detail: "Artists from imported music appear here.") }
                    ForEach(artists.keys.sorted(), id: \.self) { key in
                        NavigationLink { CollectionView(title: key, kind: .artist(key)) } label: {
                            groupRow(title: key, count: artists[key]?.count ?? 0, track: artists[key]?.first, symbol: "person.crop.circle")
                        }.buttonStyle(.plain)
                    }
                case .playlists:
                    if music.playlists.isEmpty { EmptyLibrary(icon: "music.note.list", title: "No playlists yet", detail: "Create a playlist, then add tracks using their options menu.") }
                    ForEach(music.playlists) { p in
                        NavigationLink { CollectionView(title: p.name, kind: .playlist(p.id)) } label: {
                            groupRow(title: p.name, count: p.trackIDs.count, track: music.playlistTracks(p).first, symbol: "music.note.list")
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(20)
        }
        .background(Theme.background).toolbar(.hidden, for: .navigationBar)
        .alert("New playlist", isPresented: $create) {
            TextField("Playlist name", text: $name)
            Button("Create") { music.createPlaylist(name); filter = .playlists }
            Button("Cancel", role: .cancel) {}
        }
    }
    private func groupRow(title: String, count: Int, track: Track?, symbol: String) -> some View {
        HStack(spacing: 14) {
            if let track { Artwork(track: track, corner: 10).frame(width: 58, height: 58) }
            else { Image(systemName: symbol).font(.title2).foregroundStyle(Theme.accent).frame(width: 58, height: 58).background(Theme.surface, in: RoundedRectangle(cornerRadius: 10)) }
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline).lineLimit(1)
                Text("\(count) tracks").font(.caption).foregroundStyle(Theme.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.secondary)
        }.padding(.vertical, 4)
    }
}

@MainActor
struct CollectionView: View {
    @EnvironmentObject var music: MusicStore
    @Environment(\.dismiss) private var dismiss
    var title: String
    var kind: CollectionKind
    @State private var rename = false
    @State private var name = ""
    @State private var confirmDelete = false
    private var playlist: Playlist? { if case let .playlist(id) = kind { return music.playlists.first { $0.id == id } }; return nil }
    private var tracks: [Track] {
        switch kind {
        case .favorites: return music.favorites
        case .local: return music.userFiles
        case .history: return music.recent
        case .album(let name): return music.tracks.filter { $0.album == name }
        case .artist(let name): return music.tracks.filter { $0.artist == name }
        case .playlist: return playlist.map(music.playlistTracks) ?? []
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 16) {
                    Artwork(track: tracks.first, corner: 16).frame(width: 116, height: 116)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(playlist?.name ?? title).font(.title.bold()).lineLimit(3)
                        Text("\(tracks.count) tracks").font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    Spacer(minLength: 0)
                }
                if tracks.isEmpty { EmptyLibrary(icon: "music.note", title: "Nothing here yet", detail: "Add tracks to this collection to start listening.") }
                else {
                    HStack(spacing: 10) {
                        Button { music.play(tracks) } label: { Label("Play", systemImage: "play.fill").font(.subheadline.bold()).foregroundStyle(Theme.background).frame(maxWidth: .infinity).padding(14).background(Theme.accent, in: Capsule()) }
                        Button { if !music.shuffled { music.toggleShuffle() }; music.play(tracks) } label: { Label("Shuffle", systemImage: "shuffle").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(14).background(Theme.surface, in: Capsule()) }
                    }.buttonStyle(.plain)
                    TrackList(tracks: tracks, playlistID: playlist?.id)
                }
            }.padding(20)
        }
        .background(Theme.background)
        .navigationTitle(playlist?.name ?? title).navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            if let p = playlist {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { name = p.name; rename = true } label: { Label("Rename", systemImage: "pencil") }
                        Button(role: .destructive) { confirmDelete = true } label: { Label("Delete playlist", systemImage: "trash") }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
        }
        .alert("Rename playlist", isPresented: $rename) {
            TextField("Name", text: $name)
            Button("Save") { if let p = playlist { music.renamePlaylist(p.id, name: name) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete playlist?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { if let p = playlist { music.deletePlaylist(p.id); dismiss() } }
        } message: { Text("Songs remain in your library.") }
    }
}
@MainActor
struct SearchView: View {
    @EnvironmentObject var music: MusicStore
    var add: () -> Void
    @State private var query = ""
    @State private var youtube = true
    private var matches: [Track] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return music.tracks }
        return music.tracks.filter { [$0.title, $0.artist, $0.album].joined(separator: " ").localizedCaseInsensitiveContains(clean) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                Header(title: "Search", action: add)
                Picker("Music source", selection: $youtube) {
                    Text("YouTube Music").tag(true)
                    Text("My library").tag(false)
                }.pickerStyle(.segmented)
                if youtube {
                    YouTubeCatalogView()
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                        TextField("Songs, artists, albums", text: $query).autocorrectionDisabled().submitLabel(.search)
                        if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary) }.buttonStyle(.plain).accessibilityLabel("Clear search") }
                    }.padding(15).background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    SectionLabel(text: query.isEmpty ? "All music" : "Results", subtitle: "\(matches.count) tracks")
                    if matches.isEmpty { EmptyLibrary(icon: "magnifyingglass", title: "No matches", detail: "Search your imported tracks or add more music.") }
                    else { TrackList(tracks: matches) }
                }
            }.padding(20)
        }.scrollDismissesKeyboard(.interactively).background(Theme.background).toolbar(.hidden, for: .navigationBar)
    }
}
@MainActor
struct SettingsView: View {
    @EnvironmentObject var music: MusicStore
    var add: () -> Void
    @State private var clearHistory = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Header(title: "Settings", action: nil)
                SectionLabel(text: "Playback")
                VStack(spacing: 0) {
                    HStack {
                        Label("Shuffle", systemImage: "shuffle")
                        Spacer()
                        Toggle("Shuffle", isOn: Binding(get: { music.shuffled }, set: { _ in music.toggleShuffle() })).labelsHidden()
                    }.padding(15)
                    Divider().padding(.leading, 15)
                    Button { music.cycleRepeat() } label: {
                        HStack {
                            Label("Repeat", systemImage: "repeat")
                            Spacer()
                            Text(music.repeatMode.rawValue.capitalized).foregroundStyle(Theme.secondary)
                        }.padding(15)
                    }.buttonStyle(.plain)
                    Divider().padding(.leading, 15)
                    HStack {
                        Label("Audio output", systemImage: "airplayaudio")
                        Spacer()
                        RoutePicker().frame(width: 45, height: 35)
                    }.padding(.horizontal, 15).padding(.vertical, 8)
                }.background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                SectionLabel(text: "Library")
                VStack(spacing: 0) {
                    Button(action: add) { HStack { Label("Add music", systemImage: "plus.circle"); Spacer(); Image(systemName: "chevron.right").foregroundStyle(Theme.secondary).font(.caption) }.padding(15) }.buttonStyle(.plain)
                    Divider().padding(.leading, 15)
                    NavigationLink { CollectionView(title: "Listening history", kind: .history) } label: {
                        HStack { Label("Listening history", systemImage: "clock.arrow.circlepath"); Spacer(); Text("\(music.history.count)").foregroundStyle(Theme.secondary); Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.secondary) }.padding(15)
                    }.buttonStyle(.plain)
                    Divider().padding(.leading, 15)
                    Button(role: .destructive) { clearHistory = true } label: { HStack { Label("Clear listening history", systemImage: "trash"); Spacer() }.padding(15).foregroundStyle(.red) }.buttonStyle(.plain)
                }.background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                SectionLabel(text: "Sleep timer")
                SleepControls()
                Text("Signal Audio · 1.0").font(.caption).foregroundStyle(Theme.secondary)
            }.padding(20)
        }
        .background(Theme.background).toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Clear listening history?", isPresented: $clearHistory) { Button("Clear", role: .destructive) { music.clearHistory() } }
    }
}
