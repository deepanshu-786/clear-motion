#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/clear-motion-tests.XXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/Sources/PlaybackCore" "$TMP/Tests/PlaybackCoreTests"
cat > "$TMP/Package.swift" <<'SWIFT'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(name: "PlaybackRegression",
    platforms: [.macOS(.v26)],
    targets: [.target(name:"PlaybackCore"),
              .testTarget(name:"PlaybackCoreTests",dependencies:["PlaybackCore"])])
SWIFT
for f in FileIdentity HDRMode PathSafety PlaybackModel PlaybackPolicy RampMath VariantSelection VideoVariant; do
  cp "$ROOT/PhospheneExtension/$f.swift" "$TMP/Sources/PlaybackCore/"
done
for f in MotionCacheCleanup MotionSmoothingPlan; do
  cp "$ROOT/Phosphene/$f.swift" "$TMP/Sources/PlaybackCore/"
done
{ echo 'import Foundation'; awk '/^extension PathSafety \{/{p=1} p{print} p && /^\}/{exit}' "$ROOT/PhospheneExtension/AppearancePair.swift"; } > "$TMP/Sources/PlaybackCore/PathSafetySupport.swift"
for f in MotionCacheCleanupTests MotionSmoothingPlanTests PlaybackPolicyTests PlaybackReducerTests RampMathTests SmoothVariantTests; do
  { echo '@testable import PlaybackCore'; cat "$ROOT/PhospheneTests/$f.swift"; } > "$TMP/Tests/PlaybackCoreTests/$f.swift"
done
cd "$TMP"
xcrun swift test
