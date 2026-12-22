# Architecture and implementation notes

## Components

| Component | Responsibility |
|---|---|
| `Phosphene/ClearMotionApp.swift` | SwiftUI library, preview, preferences, appearance, confirmed deletion |
| `VideoDeploymentService.swift` | Import/copy, metadata, thumbnails and atomic library publication |
| `CodecCompatibility.swift` | Test actual native decoding; use an installed local decoder if needed |
| `AutomaticMotionSmoothing.swift` / `SmoothMotionService.swift` | Single background queue, native VideoToolbox frame synthesis, cached variants |
| `MotionCacheCleanup.swift` | Discard only validated reproducible files when deleting their library entry |
| `PlaybackModel.swift` / `PlaybackPolicy.swift` | Pure state and policy for lock, desktop, pause, power and visibility |
| `VideoRenderer+Playback.swift` / `RampMath.swift` | Timestamp, frame delivery, playback-rate easing and pause |
| `WallpaperXPCHandler.swift` | Experimental native wallpaper extension integration |
| `DesktopFallback` | Public API desktop-layer fallback while host app is running |

## Design choices

- Original files are separate from generated video variants. A compatible internal copy is created only when native decoding fails.
- Background preparation is sequential and validates resulting files before atomic publication.
- Cached copies are recoverable by recalculation, so generated files can be discarded when the wallpaper is removed. The imported source is recoverable in Trash.
- Playback state is separate from rendering; the reducer can be exercised without a lock-screen session.
- Native wallpaper presentation is an undocumented macOS capability, isolated from the public desktop fallback. The latter cannot animate the secure lock screen.
- The 120 fps copy is an interpolation target, not an assertion that the monitor always delivers 120 unique frames or that Apple uses the same algorithm.

## Upstream

The inherited Phosphene engine supplies native wallpaper integration, playback pipeline and supporting SwiftUI components. See [NOTICE](../NOTICE.md). This repository retains upstream internal source names for build stability.
