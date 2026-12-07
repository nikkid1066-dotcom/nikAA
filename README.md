# nikAA (iOS)

A native SwiftUI iOS YouTube Music client inspired by **Clash-Projects/LastWave-Native**, featuring the **Liquid Glass UI**, **Mood Studio** (customizable background & accent colors for any mood), **Synced Lyrics (LRCLIB)**, **15-Band Equalizer**, **Up Next Queue**, and **Lock Screen / Background Audio**.

## Features
- **Mood Studio (`MoodColorPickerView`)**: Pick **any** background color via the native color wheel, hex input, or 8 curated mood presets (*Midnight*, *Calm Ocean*, *Warm Sunset*, *Forest Zen*, *Lavender Haze*, *Neon Cyber*, *Rose Velvet*, *Golden Hour*), plus live Ambient Glow & Glass Frost sliders.
- **Liquid Glass UI**: Floating translucent tab bar, floating mini-player, refracting ambient backdrop, and adaptive light/dark text contrast.
- **YouTube Music Streaming (`InnerTubeService`)**: Search songs, videos, albums, artists, and playlists, and stream audio directly.
- **Synced Lyrics (`LyricsService`)**: Millisecond-synced lyrics via LRCLIB with tap-to-seek.
- **15-Band Equalizer & Queue**: Parametric EQ presets (*Flat*, *Bass Boost*, *Vocal Clarity*, *V-Shape*, *AutoEQ Studio*, *Late Night*), Automix crossfade, and reorderable queue.

## Building `nikAA.ipa` (on Windows via GitHub Actions)
Since Xcode only runs on macOS, this project includes `.github/workflows/build-ipa.yml`:
1. Push the `nikaa` folder to a GitHub repository.
2. Open the **Actions** tab and run **Build nikAA iOS IPA** (or push to `main`).
3. Download the `nikAA-iOS-IPA` artifact (`nikAA.ipa`).
4. Sideload `nikAA.ipa` onto your iPhone using **Sideloadly** or **AltStore**.

## Building Locally on macOS
```bash
brew install xcodegen
xcodegen generate
open Nikaa.xcodeproj
```
