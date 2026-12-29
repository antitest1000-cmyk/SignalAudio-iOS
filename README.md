# Signal Audio for iOS

A clean-room, native iOS music player produced after static inspection of the provided Melo 8.4.2 Android package. The application uses SwiftUI, AVFoundation and MediaPlayer. It has an original name, icon, layout and implementation and does not embed the Android APK, its assets, third-party service credentials, JavaScript extraction code, native libraries or extracted source.

## No Mac?

Use the included GitHub Actions workflow to create an unsigned IPA in the cloud. See [BUILD-WITHOUT-MAC.md](BUILD-WITHOUT-MAC.md). The resulting package must still be signed for your device.

## Open and run

Requirements: a Mac with Xcode 15 or newer, the iOS 17 SDK or newer, and an iPhone or iPad running iOS 17 or newer. There are no third-party Swift packages, CocoaPods or server dependencies.

1. Unzip the complete folder. Double-click `SignalAudio.xcodeproj`.
2. Select the **SignalAudio** scheme.
3. Pick an iOS simulator and press Run (Command-R).
4. To install on a physical iPhone, connect your device, enable Developer Mode if prompted, and select your Apple account/team in **SignalAudio → Signing & Capabilities**. Choose a unique bundle identifier if `com.signalaudio.player` conflicts. Select the device and run.
5. For distribution, an Apple Developer account and provisioning are required. Use Xcode's Product → Archive and the Organizer distribution flow. A signed IPA is not included.

## Use the app

- **Listen**: recently played tracks, favorites, on-device tracks and recently imported music.
- **Library**: filter by songs, albums, artists or playlists. Create playlists and use a track's ellipsis menu to add it to a playlist, queue, or favorites.
- **Search**: choose YouTube Music or your local library. Search the official music catalog and open a result in YouTube Music. Library search covers song title, artist, and album.
- **Add music**: select audio files using the Files picker, or save a direct HTTPS audio/HLS URL you are authorized to use. The app copies file imports into its private library and reads available artwork and metadata.
- **Player**: tap the bottom mini player to open the full screen. Play, pause, seek, skip, repeat, shuffle, favorite, change audio route, reorder or remove queued tracks. The sleep timer pauses playback after the selected interval.
- **Lyrics**: use the pencil button to paste text or import an UTF-8 LRC/text file. Timestamped lyrics highlight the currently playing line, and tapping a timed line seeks to its position.
- **Offline**: imported files remain available without a connection. Remote audio URLs require network access and are not downloaded by the app.
- Your collection, playlists, favorites, queue, recent history, and playback position are stored locally in Application Support. Deleting an imported track removes the private app copy, not the original selection in Files.

## YouTube Music integration

The Search tab defaults to YouTube Music. Enter a query to open the official service even without API setup. To enable search results inside Signal Audio:

1. Enable the YouTube Data API v3 in a Google Cloud project you own.
2. Create an API key restricted to the YouTube Data API and appropriate app restrictions; never use server-side credentials.
3. In Xcode, open the SignalAudio target's Build Settings, find the user-defined setting `YOUTUBE_DATA_API_KEY`, and populate it in your local Debug/Release configuration. API keys in iOS binaries can be extracted; for production, use an appropriately restricted provider integration or backend.
4. Run the app, select Search → YouTube Music, and submit a query. The official Data API returns music-category video metadata. Tap a result to open its official YouTube Music URL.

This is an official catalog metadata search, not an unofficial YouTube Music playback API. The app never extracts audio from YouTube, interferes with ads, or bypasses restrictions. The official service handles playback; account and membership determine ad-free listening and other features. The local player remains separate. No remote music, accounts, subscription, or sample songs are bundled.

References: [YouTube Data API search](https://developers.google.com/youtube/data/reference/rest/v3/search/list), [YouTube Developer Policies guide](https://developers.google.com/youtube/terms/developer-policies-guide), [YouTube Music membership features](https://support.google.com/youtubemusic/answer/6313529).

## Source map

| File | Responsibility |
| --- | --- |
| `SignalAudioApp.swift` | Entry point, dependency injection and persistence on backgrounding |
| `Models.swift` | Codable library and queue models, repeat state, LRC parser, time formatting |
| `MusicStore.swift` | Import, metadata reading, library persistence, queue, playback, remote commands, sleep timer |
| `Components.swift` | Artwork, cards, track row, audio output picker |
| `ContentView.swift` | Persistent tabs, import and URL entry, mini player, full player presentation |
| `LibraryViews.swift` | Listen, library, collection, search and settings |
| `PlayerView.swift` | Full player, queue, synced lyrics, timer |
| `YouTubeCatalog.swift` | Official catalog search and YouTube Music playback handoff |
| `SignalAudioTests/LibraryTests.swift` | Codable persistence, LRC parsing, repeat and formatting tests |

## Verification status

The project structure, plist, scheme XML, asset catalog JSON, icon format and project file references were validated on Linux. An iOS SDK and Xcode are not available in this environment, so Swift compilation, the simulator UI, background playback, device audio routes, file import, and XCTest execution still require validation on a Mac. This is an iOS source project, not an already built or signed application.

Run the tests using Product → Test (Command-U), or:

```sh
xcodebuild -project SignalAudio.xcodeproj -scheme SignalAudio -list
xcodebuild -project SignalAudio.xcodeproj -scheme SignalAudio -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
# Use a simulator name from xcrun simctl list devices available:
xcodebuild -project SignalAudio.xcodeproj -scheme SignalAudio -destination 'platform=iOS Simulator,name=YOUR_SIMULATOR' test
```

### Device acceptance checklist

1. Import two supported audio files with distinct metadata; check artwork, title, artist, duration and playback.
2. Create a playlist, favorite a track, add a track to the queue and reorder the queue.
3. Test seeking, next, previous, repeat-one, repeat-all and shuffle on a finite-length file.
4. Background the app and verify audio continues and Control Center / lock-screen commands work.
5. Trigger an audio interruption and confirm that it can resume when the system allows it.
6. Import an LRC file with simple timestamps, test highlighting and tapping a lyric.
7. Set a 15-minute sleep timer and confirm that playback pauses.
8. Relaunch: library, favorites, playlists, queue and saved position should be restored, but the app should not start playing automatically.
9. Turn off networking: an imported file should still play. Test remote streaming with your own accessible HTTPS media URL.
10. Delete an imported copy and verify that the original is unaffected.
11. Search without a YouTube API key and verify that the official music search opens. Configure your restricted key, test the native metadata results, and tap one to open YouTube Music.

See `APK-ANALYSIS.md` for findings and the feature gap.
