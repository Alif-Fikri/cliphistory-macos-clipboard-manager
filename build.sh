#!/bin/zsh
# Build ClipHistory.app. Pakai: ./build.sh          (build ke ./build)
#                              ./build.sh install  (build + salin ke /Applications)
set -e
cd "$(dirname "$0")"

APP="build/ClipHistory.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS"

swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macosx14.0 \
  -framework AppKit -framework SwiftUI -framework Carbon -framework ServiceManagement \
  Sources/*.swift -o "$APP/Contents/MacOS/ClipHistory"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>ClipHistory</string>
  <key>CFBundleDisplayName</key><string>ClipHistory</string>
  <key>CFBundleIdentifier</key><string>id.fikri.cliphistory</string>
  <key>CFBundleExecutable</key><string>ClipHistory</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF

codesign --force --sign - "$APP"
echo "Built: $APP"

if [[ "$1" == "install" ]]; then
  pkill -x ClipHistory 2>/dev/null || true
  rm -rf /Applications/ClipHistory.app
  cp -R "$APP" /Applications/ClipHistory.app
  open /Applications/ClipHistory.app
  echo "Installed: /Applications/ClipHistory.app"
fi
