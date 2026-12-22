# Clear Motion

**Your space, in motion.**

A native macOS video wallpaper experiment with a minimal SwiftUI interface. Clear Motion is a customized derivative of [Phosphene](https://github.com/kageroumado/phosphene), whose native wallpaper engine is MIT-licensed.

**Source snapshot:** v1.9.2 · Untinted Liquid Glass and sliding controls · macOS 26+ · Apple silicon personal build.

> Experimental project. Native lock-screen integration uses undocumented macOS APIs and may break with system updates. Not affiliated with Apple.

## This version

Replaced colored glass materials with Apple's untinted clear Liquid Glass variant. Removed the blue tint from surfaces, selection capsules, switch and slider tracks, toolbar and neutral backgrounds. Selected capsules and switch thumbs follow the drag position continuously, grow subtly while moving and settle with a spring animation. Existing accessibility controls, custom colors and wallpaper features remain.

Compiled against the actual SwiftUI Glass.clear and interactive APIs in the macOS 27.3 SDK; signed the personal build and ran the focused core suite. The controls use Apple's rendering material with a custom sliding layout, not a claim of identical pixels or timing to every Apple control.

## Features

- Import local video wallpapers and select them in macOS System Settings → Wallpaper.
- Native desktop and lock-screen animation, with independent screen scope.
- Play after unlock or gradually ease into a still frame; global pause and occlusion-aware playback.
- Automatic, local frame interpolation for compatible SDR videos; cached output is reused.
- Native decoding preflight; automatic fallback to an installed VLC or FFmpeg decoder for unsupported codecs, without altering the original.
- Native Apple Liquid Glass controls and surfaces with spring-animated selection capsules.
- Light, dark and custom appearance with colors, gradients and an optional background image.
- Confirmed deletion releases generated playback and interpolation caches, with the imported original recoverable from Trash.
- Public-API desktop-only compatibility mode if native extension integration breaks.

## Quick start

1. Build the application from source (see below). Open the resulting app.
2. Import an MP4, MOV, or another compatible video. The app prepares supported videos internally; if native decoding is unavailable, an already-installed VLC or FFmpeg can be used.
3. Click **Set wallpaper**. In **System Settings → Wallpaper → Clear Motion — Video Wallpapers**, select your video.
4. Choose which screen animates, and **Play on unlock** or **Freeze on unlock**. When supported, smoothing is automatic. Keep the host app open until background processing finishes.
5. To restore a static wallpaper, select one in System Settings. Compatibility mode only animates the desktop while the app is running.

## Architecture at a glance

```mermaid
flowchart LR
  A[Local video] --> B[Native decoding probe]
  B -->|Supported| C[Media library]
  B -->|Unsupported| D[Offline codec fallback]
  D --> C
  C --> E[Automatic motion interpolation]
  C --> F[Wallpaper extension]
  E --> F
  F --> G[Desktop and lock screen]
  H[SwiftUI settings] --> I[Playback policy]
  I --> F
```

See [the architecture notes](docs/ARCHITECTURE.md) and [testing notes](docs/TESTING.md).

## What was tested

The personal build was exercised on a 16-inch Apple silicon MacBook Pro (M1 Pro), macOS 27.4 beta, built with Xcode 27.3 / macOS 27.3 SDK. Checks included native preview and wallpaper selection, original-file preservation, local frame interpolation on supported clips, and the 76-test focused regression suite. No universal codec support, exact Apple animation parity, all-device compatibility, or production-readiness guarantee is claimed.

## Known limits

- Native lock-screen behavior is experimental and relies on private WallpaperExtensionKit integration. Cold pre-login immediately after reboot is not supported.
- Codec support depends on source format and available native/software decoders. VLC/FFmpeg are optional external installations and are **not bundled**. Corrupted, protected, unsupported HDR, or unusual inputs may be rejected.
- Smoothing is optional at runtime based on hardware capability, frame rate, dimensions, duration and available storage. Some 4K inputs were not successfully interpolated. Original playback remains available where supported.
- Interpolated frames and compatibility copies can use additional storage and energy; the app cleans its generated copies when the corresponding wallpaper is deleted.
- The personal builds are ad-hoc signed, not Apple-notarized. Do not disable platform security. Public binary distribution is a separate release-engineering step.

## Version history

See [CHANGELOG.md](CHANGELOG.md) for genuine development milestones. The commits in this archive are reconstructed from saved source snapshots and all were originally developed on 22 December 2026.

## Build

Requirements: an Apple silicon Mac with Xcode and a macOS 26+ SDK (newer SDK needed where newer APIs are compiled), Git, and an internet connection for the initial Swift Package Manager dependency resolution.

```bash
./scripts/build.sh
```

The build is a local ad-hoc-signed development app at `build/DerivedData/Build/Products/Release/Phosphene.app`. The Xcode project/scheme retains its upstream internal name. Open the app from Finder; select the wallpaper in System Settings. If you prefer Xcode, open `Phosphene.xcodeproj`, select the **Phosphene** scheme and build for My Mac. Do not bypass macOS security protections.

Run the focused regression suite:

```bash
./scripts/test-core.sh
```

The script runs isolated policy/math/storage regression tests, not a full end-to-end secure lock-screen UI test. Some tests exercise Trash only on generated test fixtures. Historical versions have fewer tests.

## Credits and licensing

Project maintainer: Deepanshu Chaudhary. Clear Motion was developed with AI-assisted engineering and manual testing. It is a customized derivative of the open-source [Phosphene](https://github.com/kageroumado/phosphene) engine by kageroumado, not a from-scratch implementation of Apple's wallpaper system. The original MIT copyright and permission notice are preserved in [LICENSE](LICENSE); see [NOTICE.md](NOTICE.md) for the upstream revision and dependency notices.

Swift package dependencies have their own licenses and are resolved from the pinned URLs in Package.resolved; they are not vendored here. Verify their redistribution permissions (including Propofol) and Apple's distribution requirements before publishing any binary. No personal wallpapers, credentials, or signing keys are included.
