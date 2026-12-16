#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -m)" == arm64 ]] || { echo "Build on an Apple Silicon Mac"; exit 1; }
version=1.2.0
runtime=node-v24.24.0-darwin-arm64
mkdir -p .build
if [[ ! -f .build/node.tgz ]]; then
  curl --fail --location --retry 3 "https://nodejs.org/dist/v24.24.0/$runtime.tar.gz" -o .build/node.tgz
fi
echo 'a729e07b7a04780eaf657544ab0a6d6c25a64a06f835cbc4caf50d9fe4126e14  .build/node.tgz' | shasum -a 256 -c -
tar -xzf .build/node.tgz -C .build "$runtime/bin/node" "$runtime/LICENSE"
npm ci --ignore-scripts --no-audit --no-fund
node --test *.test.mjs
work=$(mktemp -d "$PWD/.build/package.XXXXXX")
app="$work/Gemini Mac CLI.app"
root="$app/Contents"
res="$root/Resources"
dep="$res/node_modules/gemini-mcp-bridge"
mkdir -p "$root/MacOS" "$root/Helpers" "$dep/lib" "$dep/page" "$work/App.iconset"
swift macos/icon.swift "$work/App.iconset"
iconutil -c icns "$work/App.iconset" -o "$res/App.icns"
swiftc -O -target arm64-apple-macosx15.0 main.swift -o "$root/Helpers/gemini-mac-cli"
swiftc -O -target arm64-apple-macosx15.0 -parse-as-library macos/Launcher.swift -o "$root/MacOS/Launcher"
cp -c ".build/$runtime/bin/node" "$root/Helpers/node"
cp ".build/$runtime/LICENSE" "$res/Node-LICENSE.txt"
cp node_modules/gemini-mcp-bridge/LICENSE "$dep/"
cp node_modules/gemini-mcp-bridge/page/icon.png "$dep/page/"
cp node_modules/gemini-mcp-bridge/lib/{genai,translator,tool-bridge,constants}.mjs "$dep/lib/"
cp macos/Original.command macos/Terminal.command "$res/"
cp gateway.mjs models.mjs prompt.mjs session.mjs "$res/"
cat > "$root/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Gemini Mac CLI</string>
<key>CFBundleExecutable</key><string>Launcher</string>
<key>CFBundleIconFile</key><string>App</string>
<key>CFBundleIdentifier</key><string>io.github.morton-wu-pm.gemini-mac-cli</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>4</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign -s - --force "$root/Helpers/gemini-mac-cli"
codesign -s - --force "$app"
codesign --verify --deep --strict "$app"
archive=Gemini-Mac-CLI-arm64.zip
(cd "$work" && zip -qyr -1 "$archive" "Gemini Mac CLI.app" && unzip -tq "$archive")
mv "$work/$archive" "$PWD/.build/$archive"
(cd .build && shasum -a 256 "$archive" > SHA256SUMS)
echo "$app"
