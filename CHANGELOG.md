# Changelog

Historical milestones were all built on 22 December 2026. The source archive was assembled later on the same date.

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
