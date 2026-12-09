#!/bin/zsh
# Builds the macOS app without Xcode, on top of the official release of the
# same version: nibs, assets, and resources come from its bundle, and only the
# executable is rebuilt. Run after `zig build` has produced GhosttyKit.xcframework.
set -euo pipefail
cd "${0:A:h}"

build=${GHOSTTY_BUILD_DIR:-$HOME/.local/share/ghostty-build}
official=${GHOSTTY_RESOURCE_APP:-/Applications/Ghostty.app}
[[ -d $official ]] || official='/Applications/Ghostty Tabs.app'
sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
kit=GhosttyKit.xcframework/macos-arm64
out=$build/out
app=${GHOSTTY_APP_PATH:-"$build/Ghostty Tabs.app"}
target=arm64-apple-macos13.0
if [[ -e $app ]]; then
  print -u2 "Output already exists; choose a new GHOSTTY_APP_PATH: $app"
  exit 1
fi
[[ -d $official ]] || { print -u2 'Set GHOSTTY_RESOURCE_APP to an existing app bundle.'; exit 1; }
mkdir -p $out

sources=("${(@f)$(find Sources -name '*.swift' -not -path 'Sources/App/iOS/*' -not -name '*_UIKit.swift')}")

for m in Sources/Helpers/*.m; do
  clang -c -fobjc-arc -O2 -target $target -isysroot $sdk -ISources/Helpers -o $out/${m:t:r}.o $m
done

swiftc -module-name Ghostty -target $target -sdk $sdk -O -wmo -swift-version 5 -enable-bare-slash-regex \
  -import-objc-header Sources/App/macOS/ghostty-bridging-header.h \
  -ISources/Helpers -I$kit/Headers -F$build \
  -Xcc -fmodule-map-file=$kit/Headers/module.modulemap \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  -Xlinker -dead_strip \
  $out/*.o $kit/libghostty.a -lc++ -framework Sparkle \
  -framework Carbon -framework CoreVideo -framework IOSurface -framework Metal \
  -framework CoreText -framework QuartzCore -framework CoreGraphics \
  -o $out/ghostty $sources

stage=$(mktemp -d "$build/bundle.XXXXXX")
trap 'rm -rf "$stage"' EXIT
bundle="$stage/Ghostty Tabs.app"
ditto "$official" "$bundle"
cp "$out/ghostty" "$bundle/Contents/MacOS/ghostty"
plutil -replace CFBundleIdentifier -string com.custw.ghostty-tabs "$bundle/Contents/Info.plist"
plutil -replace CFBundleName -string "Ghostty Tabs" "$bundle/Contents/Info.plist"
# Distribution versions must describe this fork, not the resource app.
if [[ -n ${GHOSTTY_APP_VERSION:-} ]]; then
  plutil -replace CFBundleShortVersionString -string "$GHOSTTY_APP_VERSION" "$bundle/Contents/Info.plist"
fi
if [[ -n ${GHOSTTY_APP_BUILD_NUMBER:-} ]]; then
  plutil -replace CFBundleVersion -string "$GHOSTTY_APP_BUILD_NUMBER" "$bundle/Contents/Info.plist"
fi
plutil -replace GhosttyTabsSourceCommit -string "$(git rev-parse HEAD)" "$bundle/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string "Ghostty Tabs" "$bundle/Contents/Info.plist" 2>/dev/null || true
# This build has no update feed; the official one must not replace it.
plutil -remove SUPublicEDKey "$bundle/Contents/Info.plist" 2>/dev/null || true
rm -rf "$bundle/Contents/_CodeSignature"
zsh ./sign-local.sh "$bundle"
mkdir -p "${app:h}"
mv "$bundle" "$app"
echo "Built: $app"
