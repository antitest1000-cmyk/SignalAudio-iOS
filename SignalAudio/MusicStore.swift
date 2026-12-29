import Combine
import AVFoundation
import Foundation
import MediaPlayer
import UIKit

@MainActor
final class MusicStore: ObservableObject {
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var history: [UUID] = []
    @Published private(set) var queue: [UUID] = []
    @Published private(set) var index: Int?
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var shuffled = false
    @Published private(set) var sleepDeadline: Date?
    @Published private(set) var importing = false
    @Published var errorMessage: String?
    
    private let player = AVPlayer()
    private let directory: URL
    private let files: URL
    private let stateURL: URL
    private var periodic: Any?
    private var endObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var itemObserver: NSKeyValueObservation?
    private var playerObserver: NSKeyValueObservation?
    private var lastSave: Date = .distantPast
    private var sleepTimer: Timer?
    private var wasPlayingBeforeInterruption = false
    private var artworkCache: [String: UIImage] = [:]

    var current: Track? { guard let index, queue.indices.contains(index) else { return nil }; return track(queue[index]) }
    var favorites: [Track] { tracks.filter(\.favorite) }
    var recent: [Track] { history.compactMap(track) }
    var userFiles: [Track] { tracks.filter { $0.source == .file } }
    
    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let folder = base.appendingPathComponent("SignalAudio", isDirectory: true)
        directory = folder
        files = folder.appendingPathComponent("Media", isDirectory: true)
        stateURL = folder.appendingPathComponent("library.json")
        do { try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true) }
        catch { errorMessage = "Unable to create the library: \(error.localizedDescription)" }
        restore()
        configurePlayback()
        if current != nil { loadCurrent(autoplay: false, start: position) }
    }
    
    func track(_ id: UUID) -> Track? { tracks.first { $0.id == id } }
    func playlistTracks(_ playlist: Playlist) -> [Track] { playlist.trackIDs.compactMap(track) }
    func url(for t: Track) -> URL? {
        t.source == .file ? files.appendingPathComponent(t.location) : URL(string: t.location)
    }
    func image(for t: Track) -> UIImage? {
        guard let filename = t.artwork else { return nil }
        if let image = artworkCache[filename] { return image }
        guard let image = UIImage(contentsOfFile: files.appendingPathComponent(filename).path) else { return nil }
        artworkCache[filename] = image
        return image
    }
    
    private func restore() {
        guard FileManager.default.fileExists(atPath: stateURL.path) else { return }
        do {
            let data = try Data(contentsOf: stateURL)
            let state = try JSONDecoder().decode(LibraryState.self, from: data)
            tracks = state.tracks; playlists = state.playlists; history = state.history
            queue = state.queue; index = state.index; position = state.position
            repeatMode = state.repeatMode; shuffled = state.shuffled
            if let index, !queue.indices.contains(index) || current == nil { self.index = nil }
        } catch {
            let backup = directory.appendingPathComponent("library-recovery-\(UUID().uuidString).json")
            try? FileManager.default.copyItem(at: stateURL, to: backup)
            errorMessage = "The saved library could not be restored. Your audio files have not been deleted."
        }
    }
    func save() {
        let snapshot = LibraryState(tracks: tracks, playlists: playlists, history: history, queue: queue, index: index, position: position, repeatMode: repeatMode, shuffled: shuffled)
        do { try JSONEncoder().encode(snapshot).write(to: stateURL, options: .atomic) }
        catch { errorMessage = "Library save failed: \(error.localizedDescription)" }
        lastSave = Date()
    }

    func importFiles(_ urls: [URL]) async {
        guard !importing else { return }
        importing = true
        defer { importing = false; save() }
        var failures: [String] = []
        for original in urls {
            let scoped = original.startAccessingSecurityScopedResource()
            defer { if scoped { original.stopAccessingSecurityScopedResource() } }
            let id = UUID()
            let ext = original.pathExtension.isEmpty ? "audio" : original.pathExtension
            let filename = "\(id.uuidString).\(ext)"
            let dst = files.appendingPathComponent(filename)
            do {
                try await Task.detached(priority: .userInitiated) { try FileManager.default.copyItem(at: original, to: dst) }.value
                let asset = AVURLAsset(url: dst)
                guard try await asset.load(.isPlayable) else {
                    try? FileManager.default.removeItem(at: dst)
                    failures.append("\(original.lastPathComponent): unsupported audio")
                    continue
                }
                var t = Track(id: id, title: original.deletingPathExtension().lastPathComponent, source: .file, location: filename)
                await populateMetadata(&t, from: asset)
                tracks.insert(t, at: 0)
            } catch {
                try? FileManager.default.removeItem(at: dst)
                failures.append("\(original.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if !failures.isEmpty { errorMessage = failures.joined(separator: "\n") }
    }
    private func populateMetadata(_ track: inout Track, from asset: AVURLAsset) async {
        if let raw = try? await asset.load(.duration), raw.seconds.isFinite, raw.seconds > 0 { track.duration = raw.seconds }
        guard let metadata = try? await asset.load(.commonMetadata) else { return }
        for item in metadata {
            switch item.commonKey {
            case .commonKeyTitle:
                if let value = try? await item.load(.stringValue), !value.isEmpty { track.title = value }
            case .commonKeyArtist:
                if let value = try? await item.load(.stringValue), !value.isEmpty { track.artist = value }
            case .commonKeyAlbumName:
                if let value = try? await item.load(.stringValue), !value.isEmpty { track.album = value }
            case .commonKeyArtwork:
                if track.artwork == nil, let data = try? await item.load(.dataValue), let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.82) {
                    let name = "\(track.id.uuidString).jpg"
                    if (try? jpeg.write(to: files.appendingPathComponent(name), options: .atomic)) != nil { track.artwork = name }
                }
            default: break
            }
        }
    }
    func addStream(title: String, artist: String, urlString: String) -> Bool {
        let value = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: value), url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else {
            errorMessage = "Enter a direct HTTPS audio or HLS URL that you are authorized to play."
            return false
        }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        tracks.insert(Track(title: cleanTitle.isEmpty ? (url.lastPathComponent.isEmpty ? host : url.lastPathComponent) : cleanTitle, artist: cleanArtist.isEmpty ? host : cleanArtist, album: "Streams", source: .stream, location: url.absoluteString), at: 0)
        save(); return true
    }
    func toggleFavorite(_ id: UUID) {
        guard let i = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[i].favorite.toggle(); save()
    }
    func setLyrics(_ lyrics: String, for id: UUID) {
        guard let i = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[i].lyrics = lyrics; save()
    }
    func createPlaylist(_ name: String) {
        let s = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        playlists.append(Playlist(name: s)); save()
    }
    func renamePlaylist(_ id: UUID, name: String) {
        let s = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[i].name = s; save()
    }
    func deletePlaylist(_ id: UUID) { playlists.removeAll { $0.id == id }; save() }
    func addToPlaylist(_ trackID: UUID, playlistID: UUID) {
        guard track(trackID) != nil, let i = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        if !playlists[i].trackIDs.contains(trackID) { playlists[i].trackIDs.append(trackID); save() }
    }
    func removeFromPlaylist(_ trackID: UUID, playlistID: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        playlists[i].trackIDs.removeAll { $0 == trackID }; save()
    }
    func removeTrack(_ id: UUID) {
        guard let t = track(id) else { return }
        let previousCurrent = current?.id
        let currentIndex = index ?? 0
        let wasPlaying = isPlaying
        if previousCurrent == id { player.pause(); player.replaceCurrentItem(with: nil) }
        if t.source == .file, let url = url(for: t) { try? FileManager.default.removeItem(at: url) }
        if let art = t.artwork { try? FileManager.default.removeItem(at: files.appendingPathComponent(art)); artworkCache[art] = nil }
        let removedBefore = queue.prefix(currentIndex).filter { $0 == id }.count
        tracks.removeAll { $0.id == id }; history.removeAll { $0 == id }
        for i in playlists.indices { playlists[i].trackIDs.removeAll { $0 == id } }
        queue.removeAll { $0 == id }
        if queue.isEmpty { index = nil; position = 0; duration = 0; player.pause(); player.replaceCurrentItem(with: nil); isPlaying = false; updateNowPlaying() }
        else if previousCurrent == id { index = min(max(0, currentIndex - removedBefore), queue.count - 1); loadCurrent(autoplay: wasPlaying) }
        else if index != nil { index = max(0, currentIndex - removedBefore) }
        save()
    }
    func clearHistory() { history.removeAll(); save() }
    
    func play(_ list: [Track], startID: UUID? = nil) {
        guard !list.isEmpty else { return }
        let desired = startID ?? list[0].id
        if shuffled {
            queue = [desired] + list.map(\.id).filter { $0 != desired }.shuffled()
            index = 0
        } else {
            queue = list.map(\.id); index = queue.firstIndex(of: desired) ?? 0
        }
        loadCurrent(autoplay: true)
    }
    func enqueue(_ t: Track, next: Bool = false) {
        if let index, next { queue.insert(t.id, at: min(index + 1, queue.count)) }
        else { queue.append(t.id) }
        if index == nil { index = 0; loadCurrent(autoplay: false) }
        save()
    }
    func selectQueue(_ i: Int) {
        guard queue.indices.contains(i) else { return }
        index = i; loadCurrent(autoplay: true)
    }
    func removeQueueItem(_ i: Int) {
        guard queue.indices.contains(i), i != index else { return }
        queue.remove(at: i)
        if let index, i < index { self.index = index - 1 }
        save()
    }
    func moveQueueItem(_ from: Int, by offset: Int) {
        let to = from + offset
        guard queue.indices.contains(from), queue.indices.contains(to) else { return }
        queue.swapAt(from, to)
        if index == from { index = to } else if index == to { index = from }
        save()
    }
    func toggleShuffle() {
        shuffled.toggle()
        if shuffled, let index, index + 1 < queue.count {
            queue = Array(queue.prefix(index + 1)) + queue.suffix(from: index + 1).shuffled()
        }
        save()
    }
    func cycleRepeat() { repeatMode = repeatMode.next; save() }
    func togglePlayback() { isPlaying ? pause() : resume() }
    func resume() {
        guard current != nil else { return }
        if player.currentItem == nil { loadCurrent(autoplay: true, start: position); return }
        if duration > 0 && position >= duration - 0.25 { seek(0) }
        do { try AVAudioSession.sharedInstance().setActive(true) }
        catch { errorMessage = error.localizedDescription }
        player.play()
        isPlaying = true; recordCurrent(); updateNowPlaying(); save()
    }
    func pause() { player.pause(); isPlaying = false; updateNowPlaying(); save() }
    func seek(_ value: Double) {
        guard value.isFinite, duration > 0 else { return }
        position = min(max(0, value), duration)
        player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlaying(); save()
    }
    func previous() {
        if position > 3 { seek(0); return }
        guard let index else { return }
        if index > 0 { self.index = index - 1; loadCurrent(autoplay: true) }
        else { seek(0) }
    }
    func next() { advance(automatic: false) }
    private func advance(automatic: Bool) {
        guard let index else { return }
        if automatic && repeatMode == .one { seek(0); resume(); return }
        if index + 1 < queue.count { self.index = index + 1; loadCurrent(autoplay: true) }
        else if repeatMode == .all && !queue.isEmpty { self.index = 0; loadCurrent(autoplay: true) }
        else { pause(); if automatic { position = duration; save() } }
    }
    private func recordCurrent() {
        guard let id = current?.id else { return }
        history.removeAll { $0 == id }; history.insert(id, at: 0)
        if history.count > 500 { history = Array(history.prefix(500)) }
    }
    private func loadCurrent(autoplay: Bool, start: Double = 0) {
        player.pause(); isPlaying = false; itemObserver = nil
        guard let t = current, let url = url(for: t) else { player.replaceCurrentItem(with: nil); return }
        if t.source == .file && !FileManager.default.fileExists(atPath: url.path) {
            player.replaceCurrentItem(with: nil); errorMessage = "This audio file is missing. Import it again."; return
        }
        position = max(0, start); duration = t.duration
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        itemObserver = item.observe(\.status, options: [.new]) { [weak self, weak item] _, _ in
            Task { @MainActor in
                guard let self, let item, item === self.player.currentItem else { return }
                if item.status == .failed { self.isPlaying = false; self.errorMessage = item.error?.localizedDescription ?? "This item could not be played."; self.updateNowPlaying() }
                if item.status == .readyToPlay {
                    let value = item.duration.seconds
                    if value.isFinite && value > 0 { self.duration = value }
                    self.updateNowPlaying()
                }
            }
        }
        if start > 0 { player.seek(to: CMTime(seconds: start, preferredTimescale: 600)) }
        if autoplay { resume() } else { updateNowPlaying(); save() }
    }
    private func configurePlayback() {
        do { try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: []) }
        catch { errorMessage = error.localizedDescription }
        player.automaticallyWaitsToMinimizeStalling = true
        periodic = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.3, preferredTimescale: 600), queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                if time.seconds.isFinite && time.seconds >= 0 { self.position = time.seconds }
                let d = self.player.currentItem?.duration.seconds ?? 0
                if d.isFinite && d > 0 { self.duration = d }
                self.checkSleep()
                if self.isPlaying && Date().timeIntervalSince(self.lastSave) > 10 { self.save(); self.updateNowPlaying() }
            }
        }
        playerObserver = player.observe(\.rate, options: [.new]) { [weak self] observed, _ in
            Task { @MainActor in
                guard let self else { return }
                if observed.rate > 0 { self.isPlaying = true }
                self.updateNowPlaying()
            }
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
                self.advance(automatic: true)
            }
        }
        interruptionObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let opts = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in
                guard let self, let raw, let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                if type == .began { self.wasPlayingBeforeInterruption = self.isPlaying; self.pause() }
                else if self.wasPlayingBeforeInterruption && AVAudioSession.InterruptionOptions(rawValue: opts).contains(.shouldResume) { self.resume(); self.wasPlayingBeforeInterruption = false }
            }
        }
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.resume() }; return .success }
        commands.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.pause() }; return .success }
        commands.togglePlayPauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.togglePlayback() }; return .success }
        commands.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.next() }; return .success }
        commands.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.previous() }; return .success }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(e.positionTime) }
            return .success
        }
    }
    private func updateNowPlaying() {
        guard let t = current else { MPNowPlayingInfoCenter.default().nowPlayingInfo = nil; return }
        var info: [String: Any] = [MPMediaItemPropertyTitle: t.title, MPMediaItemPropertyArtist: t.artist, MPMediaItemPropertyAlbumTitle: t.album, MPNowPlayingInfoPropertyElapsedPlaybackTime: position, MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        if let image = image(for: t) { info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image } }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
    func setSleep(minutes: Int?) {
        sleepTimer?.invalidate(); sleepTimer = nil
        guard let minutes else { sleepDeadline = nil; return }
        sleepDeadline = Date().addingTimeInterval(Double(minutes * 60))
        sleepTimer = Timer.scheduledTimer(withTimeInterval: Double(minutes * 60), repeats: false) { [weak self] _ in
            Task { @MainActor in self?.checkSleep() }
        }
    }
    private func checkSleep() {
        if let deadline = sleepDeadline, Date() >= deadline { setSleep(minutes: nil); pause() }
    }
}
