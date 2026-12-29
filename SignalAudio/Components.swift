import SwiftUI
import AVKit

enum Theme {
    static let background = Color(red: 0.045, green: 0.065, blue: 0.075)
    static let surface = Color(red: 0.085, green: 0.12, blue: 0.13)
    static let elevated = Color(red: 0.12, green: 0.16, blue: 0.17)
    static let accent = Color(red: 0.62, green: 0.95, blue: 0.74)
    static let secondary = Color(red: 0.59, green: 0.67, blue: 0.67)
}
@MainActor
struct Artwork: View {
    @EnvironmentObject var music: MusicStore
    var track: Track?
    var corner: CGFloat = 12
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let track, let image = music.image(for: track) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    let value = track?.id.uuidString.utf8.first ?? 65
                    let palette: [Color] = [Color(red: 0.15, green: 0.34, blue: 0.29), Color(red: 0.19, green: 0.28, blue: 0.40), Color(red: 0.41, green: 0.25, blue: 0.36), Color(red: 0.38, green: 0.30, blue: 0.20)]
                    let c = palette[Int(value) % palette.count]
                    LinearGradient(colors: [c, Theme.surface], startPoint: .topLeading, endPoint: .bottomTrailing)
                    ZStack {
                        Circle().strokeBorder(.white.opacity(0.13), lineWidth: max(1, proxy.size.width * 0.018)).frame(width: proxy.size.width * 0.67)
                        Circle().strokeBorder(.white.opacity(0.08), lineWidth: 1).frame(width: proxy.size.width * 0.83)
                        Image(systemName: track?.source == .stream ? "dot.radiowaves.left.and.right" : "waveform").font(.system(size: proxy.size.width * 0.29, weight: .light)).foregroundStyle(Theme.accent)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: corner))
        .accessibilityHidden(true)
    }
}
@MainActor
struct SectionLabel: View {
    var text: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(text).font(.system(size: 22, weight: .semibold))
            if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(Theme.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
@MainActor
struct EmptyLibrary: View {
    var icon: String
    var title: String
    var detail: String
    var body: some View {
        VStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 34, weight: .light)).foregroundStyle(Theme.accent).padding(8)
            Text(title).font(.title3.weight(.semibold))
            Text(detail).font(.subheadline).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(26).background(Theme.surface, in: RoundedRectangle(cornerRadius: 22))
    }
}
@MainActor
struct TrackRow: View {
    @EnvironmentObject var music: MusicStore
    let track: Track
    var collection: [Track]
    var playlistID: UUID? = nil
    @State private var confirmDelete = false
    var body: some View {
        HStack(spacing: 12) {
            Button {
                music.play(collection, startID: track.id)
            } label: {
                HStack(spacing: 12) {
                    Artwork(track: track, corner: 9).frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(track.title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                            .foregroundStyle(music.current?.id == track.id ? Theme.accent : .white)
                        Text(track.subtitle).font(.system(size: 12)).foregroundStyle(Theme.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if music.current?.id == track.id && music.isPlaying { Image(systemName: "waveform").font(.caption).foregroundStyle(Theme.accent) }
                    else if track.duration > 0 { Text(timeText(track.duration)).font(.caption2.monospacedDigit()).foregroundStyle(Theme.secondary) }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Menu {
                Button { music.toggleFavorite(track.id) } label: { Label(track.favorite ? "Remove from favorites" : "Favorite", systemImage: track.favorite ? "heart.slash" : "heart") }
                Button { music.enqueue(track, next: true) } label: { Label("Play next", systemImage: "text.insert") }
                Button { music.enqueue(track) } label: { Label("Add to queue", systemImage: "list.bullet") }
                if !music.playlists.isEmpty {
                    Menu("Add to playlist") {
                        ForEach(music.playlists) { p in Button(p.name) { music.addToPlaylist(track.id, playlistID: p.id) } }
                    }
                }
                if let playlistID {
                    Button(role: .destructive) { music.removeFromPlaylist(track.id, playlistID: playlistID) } label: { Label("Remove from playlist", systemImage: "minus.circle") }
                }
                Button(role: .destructive) { confirmDelete = true } label: { Label("Delete from library", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").font(.body.weight(.medium)).foregroundStyle(Theme.secondary).frame(width: 34, height: 44)
            }.accessibilityLabel("Options for \(track.title)")
        }
        .padding(.vertical, 5)
        .confirmationDialog("Delete \(track.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete imported copy", role: .destructive) { music.removeTrack(track.id) }
        } message: { Text("This also removes the song from playlists and history. Your original file in Files is not changed.") }
    }
}
@MainActor
struct TrackList: View {
    var tracks: [Track]
    var playlistID: UUID? = nil
    var body: some View {
        LazyVStack(spacing: 4) {
            ForEach(tracks) { track in
                TrackRow(track: track, collection: tracks, playlistID: playlistID)
                if track.id != tracks.last?.id { Divider().overlay(.white.opacity(0.045)).padding(.leading, 66) }
            }
        }
    }
}
@MainActor
struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.tintColor = UIColor(Theme.secondary)
        v.activeTintColor = UIColor(Theme.accent)
        return v
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}
@MainActor
struct Header: View {
    var title: String
    var action: (() -> Void)?
    var actionIcon = "plus"
    var body: some View {
        HStack {
            Text(title).font(.system(size: 34, weight: .bold, design: .default)).tracking(-0.8)
            Spacer()
            if let action {
                Button(action: action) { Image(systemName: actionIcon).font(.system(size: 19, weight: .semibold)).frame(width: 47, height: 47).background(Theme.surface, in: Circle()) }.buttonStyle(.plain).accessibilityLabel("Add music")
            }
        }
    }
}
