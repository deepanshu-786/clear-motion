# Testing and release notes

## Reproduce the focused checks

Run `./scripts/test-core.sh` on macOS with Xcode selected. This builds an isolated SwiftPM harness from the production reducer, policy, easing math, variant selection and file-cleanup code; it runs 76 focused tests in v1.9.2. It does not exercise every inherited upstream test.

The cleanup tests create disposable synthetic files, test native Trash behavior, and clean only their own fixtures. No real wallpaper should be removed by the test suite.

## Manual smoke test

- Import a short known-good MP4/MOV. Confirm a thumbnail, preview playback, wallpaper tile and both screen options.
- Import a compatible low-rate SDR video and wait for automatic smoothing; check source and variant metadata, and unlock transition.
- On a Mac without native AV1 decoding but with VLC or FFmpeg installed, import an AV1 clip. Confirm that a separate compatible playback file is prepared and the original remains unchanged.
- Delete a disposable test clip while its generated copy exists; verify the copied source is in Trash and the derived file is removed. Never use irreplaceable user media for this test.
- Try a corrupt file, an unsupported codec, sleep, covered desktop, and a relock during deceleration.
- Restore a normal wallpaper and verify the app exits without altering unrelated wallpaper settings.

## Actual personal-build evidence

- v1.9.2: Compiled against the actual SwiftUI Glass.clear and interactive APIs in the macOS 27.3 SDK; signed the personal build and ran the focused core suite. The controls use Apple's rendering material with a custom sliding layout, not a claim of identical pixels or timing to every Apple control.

- v1.9.1: Built and installed on Apple silicon; checked the host interface, animation-scope selectors, after-unlock choices, pause control and custom appearance. 76 focused core regressions passed on the UI redesign. Original imported wallpaper hashes were preserved.

- v1.8 was built on Apple M1 Pro with Xcode 27.3; tested on macOS 27.4 beta.
- Real 4K60 AV1 clip: native AVFoundation decoding failed (missing decoder), offline VLC conversion produced a native-decodable 3840×2160 copy near 60 fps, app selected it in System Settings, and source hashes matched.
- A synthetic 15fps clip was decoded and interpolated to ~120fps in the low-FPS worker test.
- The 76 focused regressions passed. No claim is made that all third-party code or future operating systems were tested.
