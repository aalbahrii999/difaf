#!/bin/zsh
# Makes the files for a GitHub release in dist/. The phone app must be signed with the release key.
set -e
cd "${0:A:h}"
[ -n "$DIFAF_KEYSTORE" ] || [ -n "$DIFAF_DEV" ] || { echo "Set DIFAF_KEYSTORE and DIFAF_KEYSTORE_PASS, or DIFAF_DEV=1 for a test package."; exit 1; }
V=$(sed -n 's/.*versionName="\([^"]*\)".*/\1/p' android/AndroidManifest.xml)
tests/run.sh
android/build.sh
mac/build.sh
codesign --verify --deep --strict mac/build/Difaf.app
rm -rf dist; mkdir dist
ditto -c -k --keepParent mac/build/Difaf.app "dist/Difaf-$V-mac-arm64.zip"
cp android/build/Difaf.apk "dist/Difaf-$V.apk"
(cd dist && shasum -a 256 Difaf-* > SHA256SUMS.txt)
ls -lh dist
