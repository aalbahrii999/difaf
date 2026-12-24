#!/bin/zsh
set -e
cd "${0:A:h}"
APP="build/Difaf.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/icon.iconset
swiftc -O -swift-version 5 -target arm64-apple-macos14 main.swift Picture.swift Parsing.swift Pairing.swift -o "$APP/Contents/MacOS/Difaf"
swiftc -swift-version 5 icon.swift -o build/mkicon && build/mkicon build/icon.iconset
clang -O2 -fobjc-arc -dynamiclib -arch arm64 -mmacosx-version-min=14.0 -framework AppKit scrollfix.m -o "$APP/Contents/Resources/scrollfix.dylib"
codesign --force --sign - "$APP/Contents/Resources/scrollfix.dylib"
iconutil -c icns build/icon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Difaf</string>
<key>CFBundleIdentifier</key><string>app.difaf</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>ar</string></array>
<key>LSHasLocalizedDisplayName</key><true/>
<key>CFBundleExecutable</key><string>Difaf</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.3</string>
<key>CFBundleVersion</key><string>4</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>To find your phone and show its screen.</string>
<key>NSDesktopFolderUsageDescription</key><string>To save files you send from your phone to the Desktop.</string>
<key>NSBonjourServices</key><array><string>_adb-tls-connect._tcp</string><string>_adb-tls-pairing._tcp</string></array>
</dict></plist>
P
cp -R en.lproj ar.lproj "$APP/Contents/Resources/"
plutil -lint -s "$APP"/Contents/Resources/*.lproj/*.strings
cp ../android/build/Difaf.apk "$APP/Contents/Resources/Difaf.apk"   # build the phone app first
[ -x vendor/scrcpy/scrcpy ] || ./fetch.sh
rm -rf "$APP/Contents/Resources/scrcpy" "$APP/Contents/Resources/licenses"; mkdir "$APP/Contents/Resources/scrcpy"
cp vendor/scrcpy/{scrcpy,adb,scrcpy-server,scrcpy.png,disconnected.png} "$APP/Contents/Resources/scrcpy/"
cp -R ../licenses "$APP/Contents/Resources/licenses"
xattr -cr "$APP"
codesign --force --sign - "$APP/Contents/Resources/scrcpy/scrcpy"   # adb keeps Google's signature
codesign --force --sign - "$APP"
echo "built $APP"
