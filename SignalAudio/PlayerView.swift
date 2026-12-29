import SwiftUI
import UniformTypeIdentifiers

enum PlayerPanel: String, CaseIterable { case nowPlaying = "Player", queue = "Queue", lyrics = "Lyrics" }
@MainActor
struct PlayerView: View {
    @EnvironmentObject var music: MusicStore
    @Environment(\.dismiss) private var dismiss
    @State private var panel = PlayerPanel.nowPlaying
    @State private var scrub: Double = 0
    @State private var dragging = false
    @State private var editLyrics = false
    @State private var lyricsDraft = ""
    @State private var lyricsTrackID: UUID?
    @State private var importLyrics = false
    @State private var lyricImportError: String?
    @State private var sleepSheet = false
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.down").font(.title3.weight(.semibold)).frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel("Close player")
                Spacer()
                Text("NOW PLAYING").font(.caption2.weight(.semibold)).tracking(2).foregroundStyle(Theme.secondary)
                Spacer()
                Button { sleepSheet = true } label: { Image(systemName: music.sleepDeadline == nil ? "moon" : "moon.fill").foregroundStyle(music.sleepDeadline == nil ? Theme.secondary : Theme.accent).font(.title3).frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel("Sleep timer")
            }
            HStack(spacing: 6) {
                ForEach(PlayerPanel.allCases, id: \.self) { p in
                    Button { panel = p } label: {
                        Text(p.rawValue).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(10)
                            .background(panel == p ? Theme.elevated : .clear, in: Capsule())
                            .foregroundStyle(panel == p ? Theme.accent : Theme.secondary)
                    }.buttonStyle(.plain)
                }
            }.padding(4).background(Theme.surface, in: Capsule())
            if let t = music.current {
                switch panel {
                case .nowPlaying:
                    ScrollView {
                        VStack(spacing: 21) {
                            Artwork(track: t, corner: 25).frame(maxWidth: 360).padding(.horizontal, 12).padding(.vertical, 6)
                            HStack(spacing: 14) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(t.title).font(.title2.bold()).lineLimit(2)
                                    Text(t.artist).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(1)
                                }
                                Spacer()
                                Button { music.toggleFavorite(t.id) } label: {
                                    Image(systemName: t.favorite ? "heart.fill" : "heart").font(.title2).foregroundStyle(t.favorite ? Theme.accent : .white).frame(width: 45, height: 45)
                                }.buttonStyle(.plain).accessibilityLabel(t.favorite ? "Unfavorite" : "Favorite")
                            }
                            transport
                            HStack {
                                Label(t.source == .file ? "On device" : "Stream", systemImage: t.source == .file ? "internaldrive" : "dot.radiowaves.left.and.right").font(.caption).foregroundStyle(Theme.secondary)
                                Spacer()
                                RoutePicker().frame(width: 45, height: 40)
                            }
                        }.padding(.bottom, 10)
                    }.scrollIndicators(.hidden)
                case .queue:
                    QueueView()
                    transport
                case .lyrics:
                    LyricsView(track: t, edit: {
                        lyricsTrackID = t.id; lyricsDraft = t.lyrics; editLyrics = true
                    })
                    transport
                }
            } else {
                Spacer()
                EmptyLibrary(icon: "waveform", title: "Nothing playing", detail: "Choose a song from your library.")
                Spacer()
            }
        }.padding(20).padding(.top, 10)
            .background(Theme.background.ignoresSafeArea())
            .sheet(isPresented: $editLyrics) {
                NavigationStack {
                    VStack(alignment: .leading) {
                        Text("Paste lyrics you have permission to use. Plain text and timestamped LRC are supported.").font(.footnote).foregroundStyle(Theme.secondary).padding(.horizontal).padding(.top)
                        TextEditor(text: $lyricsDraft).padding(12).font(.system(.body, design: .monospaced)).scrollContentBackground(.hidden).background(Theme.surface)
                    }.background(Theme.background).navigationTitle("Edit lyrics").navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editLyrics = false } }
                            ToolbarItemGroup(placement: .confirmationAction) {
                                Button { importLyrics = true } label: { Image(systemName: "doc") }.accessibilityLabel("Import lyrics file")
                                Button("Save") { if let id = lyricsTrackID { music.setLyrics(lyricsDraft, for: id) }; editLyrics = false }
                            }
                        }
                }
                .fileImporter(isPresented: $importLyrics, allowedContentTypes: [.plainText, UTType(filenameExtension: "lrc") ?? .plainText]) { result in
                    do {
                        let url = try result.get()
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        lyricsDraft = try String(contentsOf: url, encoding: .utf8)
                    } catch { lyricImportError = error.localizedDescription }
                }
                .alert("Lyrics import failed", isPresented: Binding(get: { lyricImportError != nil }, set: { if !$0 { lyricImportError = nil } })) {
                    Button("OK", role: .cancel) { lyricImportError = nil }
                } message: { Text(lyricImportError ?? "") }
            }
            .sheet(isPresented: $sleepSheet) {
                VStack(alignment: .leading, spacing: 20) { Text("Sleep timer").font(.title2.bold()); SleepControls(); Spacer() }
                    .padding(24).padding(.top, 12).presentationDetents([.medium]).presentationDragIndicator(.visible).background(Theme.background)
            }
    }
    private var transport: some View {
        VStack(spacing: 11) {
            Slider(value: Binding(get: { dragging ? scrub : min(music.position, max(1, music.duration)) }, set: { scrub = $0 }), in: 0...max(1, music.duration), onEditingChanged: { editing in
                if editing { scrub = music.position; dragging = true }
                else { music.seek(scrub); dragging = false }
            }).tint(Theme.accent).disabled(music.duration <= 0)
            HStack {
                Text(timeText(dragging ? scrub : music.position))
                Spacer()
                Text(music.duration > 0 ? timeText(music.duration) : "Live / unknown")
            }.font(.caption.monospacedDigit()).foregroundStyle(Theme.secondary)
            HStack(spacing: 0) {
                Button { music.toggleShuffle() } label: { Image(systemName: "shuffle").font(.title3).foregroundStyle(music.shuffled ? Theme.accent : Theme.secondary).frame(maxWidth: .infinity) }.accessibilityLabel("Shuffle \(music.shuffled ? "on" : "off")")
                Button { music.previous() } label: { Image(systemName: "backward.end.fill").font(.title2).frame(maxWidth: .infinity) }.accessibilityLabel("Previous")
                Button { music.togglePlayback() } label: { Image(systemName: music.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 28, weight: .semibold)).foregroundStyle(Theme.background).frame(width: 72, height: 72).background(Theme.accent, in: Circle()) }.accessibilityLabel(music.isPlaying ? "Pause" : "Play")
                Button { music.next() } label: { Image(systemName: "forward.end.fill").font(.title2).frame(maxWidth: .infinity) }.accessibilityLabel("Next")
                Button { music.cycleRepeat() } label: { Image(systemName: music.repeatMode == .one ? "repeat.1" : "repeat").font(.title3).foregroundStyle(music.repeatMode == .off ? Theme.secondary : Theme.accent).frame(maxWidth: .infinity) }.accessibilityLabel("Repeat \(music.repeatMode.rawValue)")
            }.buttonStyle(.plain)
        }
    }
}
@MainActor
struct QueueView: View {
    @EnvironmentObject var music: MusicStore
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                SectionLabel(text: "Play queue", subtitle: "\(music.queue.count) tracks")
                ForEach(Array(music.queue.enumerated()), id: \.offset) { entry in
                    if let t = music.track(entry.element) {
                        HStack(spacing: 12) {
                            Button { music.selectQueue(entry.offset) } label: {
                                HStack(spacing: 12) {
                                    Artwork(track: t, corner: 8).frame(width: 48, height: 48)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(t.title).font(.subheadline.weight(.semibold)).lineLimit(1).foregroundStyle(music.index == entry.offset ? Theme.accent : .white)
                                        Text(t.artist).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength: 3)
                                }
                            }.buttonStyle(.plain)
                            if music.index == entry.offset {
                                Image(systemName: "waveform").foregroundStyle(Theme.accent)
                            }
                            Menu {
                                if entry.offset > 0 { Button { music.moveQueueItem(entry.offset, by: -1) } label: { Label("Move up", systemImage: "arrow.up") } }
                                if entry.offset + 1 < music.queue.count { Button { music.moveQueueItem(entry.offset, by: 1) } label: { Label("Move down", systemImage: "arrow.down") } }
                                if music.index != entry.offset { Button(role: .destructive) { music.removeQueueItem(entry.offset) } label: { Label("Remove", systemImage: "minus.circle") } }
                            } label: { Image(systemName: "ellipsis").foregroundStyle(Theme.secondary).font(.body).frame(width: 32, height: 40) }.accessibilityLabel("Queue options")
                        }
                    }
                }
            }
        }.scrollIndicators(.hidden).frame(maxHeight: .infinity)
    }
}
@MainActor
struct LyricsView: View {
    @EnvironmentObject var music: MusicStore
    var track: Track
    var edit: () -> Void
    var lines: [LyricLine] { LyricParser.parse(track.lyrics) }
    var active: Int? { lines.last { if let time = $0.time { return time <= music.position }; return false }?.id }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionLabel(text: "Lyrics", subtitle: track.title)
                Spacer()
                Button(action: edit) { Image(systemName: "pencil").font(.title3).frame(width: 44, height: 44).foregroundStyle(Theme.accent).background(Theme.surface, in: Circle()) }.buttonStyle(.plain).accessibilityLabel("Edit lyrics")
            }
            if lines.isEmpty {
                Spacer()
                EmptyLibrary(icon: "quote.opening", title: "No lyrics", detail: "Add plain or timestamped lyrics to this track.")
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 24) {
                            ForEach(lines) { line in
                                Button {
                                    if let time = line.time { music.seek(time) }
                                } label: {
                                    Text(line.text.isEmpty ? "♪" : line.text).font(.system(size: 26, weight: .bold))
                                        .foregroundStyle(line.time == nil || active == line.id ? .white : Theme.secondary.opacity(0.65))
                                        .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                                }.buttonStyle(.plain).id(line.id).disabled(line.time == nil)
                            }
                        }.padding(.vertical, 12)
                    }.scrollIndicators(.hidden)
                        .onChange(of: active) { _, id in if let id { withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(id, anchor: .center) } } }
                }
            }
        }.frame(maxHeight: .infinity)
    }
}
@MainActor
struct SleepControls: View {
    @EnvironmentObject var music: MusicStore
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            if let deadline = music.sleepDeadline {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    HStack { Text("Pauses in").font(.subheadline); Spacer(); Text(timeText(max(0, deadline.timeIntervalSince(context.date)))).monospacedDigit().foregroundStyle(Theme.accent) }
                }
                Button("Cancel timer") { music.setSleep(minutes: nil) }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
            } else {
                Text("Pause after").font(.subheadline).foregroundStyle(Theme.secondary)
                HStack(spacing: 8) {
                    ForEach([15, 30, 45, 60], id: \.self) { minutes in
                        Button("\(minutes)m") { music.setSleep(minutes: minutes) }.font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 12).background(Theme.elevated, in: Capsule()).buttonStyle(.plain)
                    }
                }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface, in: RoundedRectangle(cornerRadius: 17))
    }
}
