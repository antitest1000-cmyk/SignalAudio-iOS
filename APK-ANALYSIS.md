# Static analysis: Melo 8.4.2

## Input

- File: `melo-v8.4.2.apk`
- Package: `com.music.melo`
- Version name: 8.4.2
- Version code: 74
- APK SHA-256: `26ed1fc8957bd7443553f4433db6212d439a53286b35f44ce789e67a6dd07d9a`
- Android minimum SDK: 24
- The manifest declares target and compile SDK 37.
- Application/component namespace: `com.mochyy.mochymusic`.

## What was inspected

The Android package was inspected without running or installing it. The process decoded its binary Android manifest, enumerated ZIP entries, parsed DEX class definitions and string tables from all three DEX files, and extracted human-readable strings from the resource table. This establishes architecture and feature evidence but does not recover the original source code or prove the behavior of features at runtime. Some implementation classes are obfuscated. No online service calls were made.

## Architecture and observed features

| APK evidence | Interpretation |
| --- | --- |
| AndroidX activity-compose and compose module metadata | Native Android Compose interface |
| `com.mochyy.mochymusic.MainActivity`, app class and TV activity | Android application with phone/TV surfaces |
| `db/InternalDatabase` and `InternalDatabase_Impl` | Generated Room database implementation |
| `playback/MusicService`, `playback/ExoDownloadService` and queues | Media service, playback queue abstraction and download infrastructure |
| `models/PersistPlayerState`, `models/PersistQueue`, `models/QueueData` | Persisted player and queue state |
| `com/music/innertube`, `com/metrolist/innertubex`, `org/schabi/newpipe`, token/solver assets | Online catalog and playback resolution integrations |
| `betterlyrics`, `com/music/directlyrics`, `com/music/kugou` | Lyrics provider and timed lyric support |
| `eq/ParametricEQ`, `EqSettings`, `NormalizeSettings`, `ReverbSettings` | Audio effects, EQ, gain/normalization and reverb |
| `cast/ChromecastRenderer`, `cast/DlnaRenderer` | Casting and remote playback |
| `MochyCarAppService`, TV activity, widgets, phone link, Discord and recognition packages | Additional platform or service integrations |
| `importer/*`, import and sync resource strings | Playlist/media import, sync and local library management |
| Native libraries for multiple Android ABIs | Platform-specific Android components and audio/JNI code |
| Manifest foreground playback service, media, audio, local-network and wake-lock permissions | Android background/audio and connectivity capabilities |

## iOS design mapping

| Melo area | Signal Audio implementation | Status |
| --- | --- | --- |
| Android Compose UI | Original SwiftUI interface | Implemented in source |
| Media playback | AVPlayer + AVAudioSession | Implemented in source |
| Queue, repeat and shuffle | Swift state store, editable queue | Implemented in source |
| Room / player persistence | Codable JSON in Application Support | Implemented in source |
| Local music and offline listening | Files picker, sandbox copies, metadata/artwork | Implemented in source |
| Library and favorites | Songs, albums, artists, playlists, recent playback | Implemented in source |
| Search | Imported library metadata; official YouTube Data API music video search and YouTube Music link handoff | Implemented in source; native catalog results require developer key |
| Remote audio | User-supplied authorized HTTPS audio/HLS URL | Implemented in source |
| Timed lyrics | UTF-8 LRC parser, highlighting, seek and manual paste | Implemented in source |
| Background play and system media controls | Background audio mode, MPNowPlayingInfoCenter and MPRemoteCommandCenter | Implemented in source; device verification pending |
| Casting | Native AirPlay output picker | Partial; Chromecast/DLNA not included |
| Online catalog and accounts | Official YouTube Data API metadata search with YouTube Music handoff; no in-app private audio extraction or account integration | Partial |
| Streaming downloads, cloud sync, playlist-provider import | No source-specific download or sync logic | Not included |
| Audio laboratory, crossfade, AutoEQ, custom DAC passthrough, ReplayGain | Native AVPlayer only | Not included |
| Android Auto, widgets, phone link, Android TV, recognition, rich presence | Not ported | Not included |

The iOS platform cannot directly execute an Android APK, DEX bytecode, Android-native libraries or Android services. A full production port would need authorized data sources, iOS-specific replacements, Apple signing, and testing. The included project is a first native release with a narrower source and catalog workflow, not a claim of feature parity with Melo 8.4.2.

No original app branding, artwork, protected music, proprietary interface reproduction or authentication tokens are distributed with this project.
