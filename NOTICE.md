# Attribution and dependencies

- Clear Motion is a customized derivative of Phosphene 1.13.1 by **kageroumado**, upstream revision `25f4b81db69d31b47f0c291167c884b9dbfb719b` (https://github.com/kageroumado/phosphene). Preserve the original copyright and MIT License.
- Custom work includes the Clear Motion interface, unlock playback settings, smoothing preparation, generated-file cleanup and codec compatibility. The repository archive identifies the original engine and does not claim it was written from scratch.
- App icon and retained test fixtures are from the upstream source. No user-imported videos or private screenshots are included.
- The original upstream internal project/scheme/executable names remain `Phosphene`; the app's public name is Clear Motion, with a separate bundle ID. Public release tags are Clear Motion versions; internal Xcode marketing versions follow the engine's version ladder.

## Swift packages

See `Phosphene.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` for exact URLs and revisions.

| Package | Upstream | License observed in pinned local checkout |
|---|---|---|
| AppUpdater | https://github.com/mxcl/AppUpdater | Unlicense |
| Version | https://github.com/mxcl/Version | Apache-2.0 |
| Tiptoe | https://github.com/artginzburg/Tiptoe | MIT |
| Digoxin | https://github.com/kageroumado/digoxin | MIT |
| Propofol | https://github.com/kageroumado/propofol | No license file found in pinned checkout; redistribution permission not verified |

Copies of available third-party notices are under `licenses/`. Source packages are not included. Before distributing prebuilt DMGs, resolve the Propofol license question and any other third-party requirements; the existing builds were built for personal testing and are not certified for public distribution.

The current front end does not start the upstream anonymous counting or auto-update flow. Upstream source and dependencies for those capabilities remain in the tree, and this is not a comprehensive network/privacy audit.

VLC or FFmpeg may optionally be invoked when installed on the user's Mac to decode an unsupported video. Neither software decoder is bundled. Their separate licenses and trademarks remain with their respective projects.
