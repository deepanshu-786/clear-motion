<div align="center">

<img src="docs/media/hero.svg" alt="Clear Motion — Your space, in motion" width="100%">

# Clear Motion

**Live video wallpapers for macOS, without a price tag or a watermark.**

![macOS 26+](https://img.shields.io/badge/macOS-26%2B-111827?style=flat-square&logo=apple)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-tested-111827?style=flat-square)
![SwiftUI](https://img.shields.io/badge/SwiftUI-Liquid%20Glass-6754D9?style=flat-square&logo=swift)
![Version](https://img.shields.io/badge/release-1.9.2-6754D9?style=flat-square)
![License](https://img.shields.io/badge/engine-MIT-111827?style=flat-square)

[**Get started**](#get-started) · [**Features**](#make-your-mac-yours) · [**Release history**](#the-journey) · [**Architecture**](docs/ARCHITECTURE.md)

</div>

## Make your Mac yours

Bring a favorite video to your desktop and lock screen. Clear Motion combines a clean, native Liquid Glass interface with an automatic media preparation pipeline and detailed control over what happens when you unlock. **No subscription, no account, and no watermark added to your wallpaper.** Build it from source for free.

| | Feature | What it does |
|:--:|:--|:--|
| 🎞️ | **Bring your own video** | Import compatible local videos and preview them before choosing them in macOS Wallpaper settings. |
| 🖥️ | **Choose your screens** | Animate the desktop, the lock screen, or both. |
| 🌊 | **A softer unlock** | Keep the wallpaper playing or gradually ease into a still frame. |
| ✨ | **Automatic smooth motion** | Where supported, Apple's local VideoToolbox interpolation prepares higher-frame-rate copies automatically. |
| 🧩 | **Smarter codec compatibility** | Native decoding is checked first; an installed VLC or FFmpeg can prepare a compatible internal copy of an unsupported source, including AV1 on M1. |
| 🫧 | **Real Liquid Glass** | Untinted native SwiftUI clear glass, spring-animated selectors, sliding switches, and glass sliders. |
| 🎨 | **Make the app yours** | Light, dark, custom gradients, solid colors, and photo backgrounds with adjustable intensity. |
| 🪶 | **Pause when covered** | Optional occlusion-aware playback and a global pause control. |
| 🧹 | **Keep storage under control** | Remove a wallpaper and discard its generated copies; your external original is untouched. |

## Get started

> **Current release: v1.9.2 — source release.** This project is free to build. Public notarized DMG distribution is not yet available; the personal installer is not included in this repository.

### 1. Build locally

Requires an Apple silicon Mac, macOS 26 or newer, Xcode with a compatible SDK, Git, and internet access for initial Swift package resolution. Tested on an M1 Pro with Xcode 27.3 and macOS 27.4 beta.

```bash
git clone https://github.com/deepanshu-786/clear-motion.git
cd clear-motion
./scripts/build.sh
```

Open the built app at `build/DerivedData/Build/Products/Release/Phosphene.app` (the internal upstream scheme retains its name). Alternatively, open `Phosphene.xcodeproj` in Xcode, select the **Phosphene** scheme, and build for My Mac. Do not disable macOS security protections.

### 2. Set your wallpaper

1. Import a local MP4, MOV, or another compatible video. A synthetic sample is included in [examples](examples/).
2. Preview it, then click **Set wallpaper**. In **System Settings → Wallpaper**, select your video under Clear Motion.
3. Choose **Animate on** and **After unlock**. Supported motion and codec preparation happen automatically while the app is open.
4. To restore an Apple wallpaper, select it in System Settings. Desktop-only compatibility mode can also run behind desktop icons while the app remains open.

## The journey

Every tag represents a real saved development snapshot, with its own release notes. These snapshots were created during one development session on December 22, 2026; the Git history is reconstructed from those actual source archives.

| Version | Milestone |
|:--|:--|
| v1.9.2 | Untinted Liquid Glass, sliding capsules, spring transitions |
| v1.9.1 | Native glass UI overhaul, glass switches, appearance controls |
| v1.8 | Automatic decoder compatibility, including tested AV1 fallback |
| v1.7 | Automatic cache cleanup when a wallpaper is deleted |
| v1.6 | Automatic background interpolation |
| v1.5 | Motion interpolation and improved unlock easing |
| v1.4 | Gradual unlock transition and separate playback behavior |
| v1.3 | Screen scope options and confirmed deletion |
| v1.2 | Play, freeze, and global pause |
| v1.1 | Native preview launch repair |
| v1.0 | Initial experimental prototype (known launch crash; archive only) |

Read the [full changelog](CHANGELOG.md) for details, test results, and limitations.

## Under the hood

```mermaid
flowchart LR
  A[Your local video] --> B[Native decoding probe]
  B -->|Supported| C[Media library]
  B -->|Unsupported| D[Local decoder fallback]
  D --> C
  C --> E[Automatic motion interpolation]
  C --> F[Wallpaper extension]
  E --> F
  F --> G[Desktop and lock screen]
  H[SwiftUI glass controls] --> I[Playback policy]
  I --> F
```

- **Swift / SwiftUI:** native interface, accessibility, preferences, and animation.
- **AVFoundation / VideoToolbox:** preview, decoding, and compatible motion smoothing.
- **Wallpaper extension integration:** macOS wallpaper selection and playback policy.
- **Focused testing:** 76 automated policy, math, and storage regressions passed in the latest personal build.

```bash
./scripts/test-core.sh
```

Explore the [architecture](docs/ARCHITECTURE.md), [test approach](docs/TESTING.md), and [contribution guide](CONTRIBUTING.md).

## Compatibility & limitations

- The native lock-screen integration uses undocumented macOS capabilities and is experimental; OS updates may break it. The secure pre-login screen after reboot is not supported.
- Video compatibility depends on native decoding and optionally installed VLC/FFmpeg (neither is bundled). Corrupt, protected, unsupported HDR or unusual inputs can fail.
- Interpolation is hardware-, format- and resource-dependent. Not every 4K input can be interpolated. Original playback remains available where supported.
- The interface uses Apple's actual native glass material, with custom sliding transitions. Exact visual parity with all Apple's animations was not independently established.
- Personal builds are ad-hoc signed, not Apple-notarized. Public binary distribution requires dependency-license clearance and appropriate signing/notarization.

## Credits & license

Maintained by **Deepanshu Chaudhary**. Clear Motion is a customized, AI-assisted engineering project based on the MIT-licensed [Phosphene wallpaper engine](https://github.com/kageroumado/phosphene) by kageroumado. Original copyright and attribution are preserved. The project is not affiliated with Apple.

See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md) for the upstream revision, third-party notices, and distribution conditions. Dependencies are resolved separately at build time; no personal videos, passwords, or signing keys are included.

<div align="center">

**If you enjoy the project, consider starring it.**  
Ideas and reproducible bug reports are welcome.

*Make the desktop feel alive.*

</div>
