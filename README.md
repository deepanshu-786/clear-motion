# Clear Motion

**Your space, in motion.**

A native macOS video wallpaper experiment with a minimal SwiftUI interface. Clear Motion is a customized derivative of [Phosphene](https://github.com/kageroumado/phosphene), whose native wallpaper engine is MIT-licensed.

**Source snapshot:** v1.5 · Motion interpolation · macOS 26+ · Apple silicon personal build.

> Experimental project. Native lock-screen integration uses undocumented macOS APIs and may break with system updates. Not affiliated with Apple.

## This version

Added optional local Apple VideoToolbox interpolation to roughly 120 fps; shortened and revised the easing curve to reduce the near-zero-rate tail.

69 regression checks passed; a local playback benchmark on the test Mac measured p95 frame gaps around 113 ms before and 24 ms after. Not an Apple-equivalence benchmark.

## Build

Requirements: an Apple silicon Mac with Xcode and a macOS 26+ SDK (newer SDK needed where newer APIs are compiled), Git, and an internet connection for the initial Swift Package Manager dependency resolution.

```bash
./scripts/build.sh
```

The build is a local ad-hoc-signed development app at `build/DerivedData/Build/Products/Release/Phosphene.app`. The Xcode project/scheme retains its upstream internal name. Open the app from Finder; select the wallpaper in System Settings. If you prefer Xcode, open `Phosphene.xcodeproj`, select the **Phosphene** scheme and build for My Mac. Do not bypass macOS security protections.

## Credits and licensing

Project maintainer: Deepanshu Chaudhary. Clear Motion was developed with AI-assisted engineering and manual testing. It is a customized derivative of the open-source [Phosphene](https://github.com/kageroumado/phosphene) engine by kageroumado, not a from-scratch implementation of Apple's wallpaper system. The original MIT copyright and permission notice are preserved in [LICENSE](LICENSE); see [NOTICE.md](NOTICE.md) for the upstream revision and dependency notices.

Swift package dependencies have their own licenses and are resolved from the pinned URLs in Package.resolved; they are not vendored here. Verify their redistribution permissions (including Propofol) and Apple's distribution requirements before publishing any binary. No personal wallpapers, credentials, or signing keys are included.
