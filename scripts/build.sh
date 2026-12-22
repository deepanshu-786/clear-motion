#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcodebuild -project Phosphene.xcodeproj -scheme Phosphene \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath "$PWD/build/DerivedData" \
  -clonedSourcePackagesDirPath "$PWD/build/Packages" \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= build
codesign --verify --deep --strict "$PWD/build/DerivedData/Build/Products/Release/Phosphene.app"
printf '\nBuilt local app in build/DerivedData/Build/Products/Release/Phosphene.app\n'
