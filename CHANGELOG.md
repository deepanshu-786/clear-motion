# Changelog

Historical milestones were all built on 22 December 2026. The source archive was assembled later on the same date.

## v1.9.2 — Untinted Liquid Glass and sliding controls

Replaced colored glass materials with Apple's untinted clear Liquid Glass variant. Removed the blue tint from surfaces, selection capsules, switch and slider tracks, toolbar and neutral backgrounds. Selected capsules and switch thumbs follow the drag position continuously, grow subtly while moving and settle with a spring animation. Existing accessibility controls, custom colors and wallpaper features remain.

Compiled against the actual SwiftUI Glass.clear and interactive APIs in the macOS 27.3 SDK; signed the personal build and ran the focused core suite. The controls use Apple's rendering material with a custom sliding layout, not a claim of identical pixels or timing to every Apple control.

## v1.9.1 — Native Liquid Glass controls

Redesigned the user interface with native SwiftUI Liquid Glass and interactive, spring-animated selection capsules, switches, appearance sliders, library cards and preview controls. Retained all wallpaper playback and theme features.

Built and installed on Apple silicon; checked the host interface, animation-scope selectors, after-unlock choices, pause control and custom appearance. 76 focused core regressions passed on the UI redesign. Original imported wallpaper hashes were preserved.

## v1.8 — Codec compatibility

Added native decoding preflight and automatic offline software-decoder fallback for formats such as AV1 on M1; retained originals, native preview, and cleanup of generated compatible copies.

76 focused regression tests passed. Exact 4K60 AV1 source was repaired internally and selected as the active native wallpaper. Native MP4 and MOV were tested. Requires installed VLC or FFmpeg for unsupported native codecs; arbitrary codecs and 4K interpolation are not guaranteed.

## v1.7 — Automatic storage cleanup

Confirmed deletion cancels pending interpolation, discards reproducible smoothed copies, and keeps the imported source recoverable in Trash.

75 tests passed, including real macOS Trash cleanup on synthetic files.

## v1.6 — Automatic motion preparation

Moved interpolation into an automatic app-lifetime background queue; included lower-frame-rate clips and safe fallbacks. Removed the manual smoothing button.

72 regression checks passed; actual 15 fps sample produced 120 fps output. Not every codec, resolution or HDR clip is supported.

## v1.5 — Motion interpolation

Added optional local Apple VideoToolbox interpolation to roughly 120 fps; shortened and revised the easing curve to reduce the near-zero-rate tail.

69 regression checks passed; a local playback benchmark on the test Mac measured p95 frame gaps around 113 ms before and 24 ms after. Not an Apple-equivalence benchmark.

## v1.4 — Gradual unlock transition

Made Play on unlock and Freeze on unlock explicit alternatives; enabled a gradual playback-rate ramp on unlocking.

66 regression checks passed. Low-frame-rate footage could still stutter at slow speeds.

## v1.3 — Screen scopes and deletion

Restored Both screens, Lock screen only and Desktop only; retained freeze/pause controls; confirmed deletion to Trash.

56 automated policy checks passed. Secure-screen frame continuity was not visually verified.

## v1.2 — Unlock playback controls

Added continuous motion, freeze-on-unlock and global pause; adjusted lock-to-desktop playback policy.

Freeze stopped abruptly; later releases add gradual easing.

## v1.1 — Launch stability

Replaced the crashing SwiftUI AVKit preview with AVFoundation AVPlayerLayer; retained video import and native wallpaper selection.

Opened with an imported video on the test Mac. Superseded by later fixes.

## v1.0 — Initial prototype

Native wallpaper extension, importing local videos, desktop fallback and custom appearance.

Initial preview could crash on launch; archive only, not part of the eight-day plan.
