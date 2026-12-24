#!/bin/zsh
# Gets the official scrcpy build (it includes adb) that ships inside Difaf, and refuses any other file.
set -e
cd "${0:A:h}"
V=5.2
SHA=d17e8898825532316eb8b15fb1cd2a2c23059d621b1d5ff5918469c7b2ecf454
F="scrcpy-macos-aarch64-v$V.tar.gz"
mkdir -p vendor
[ -f "vendor/$F" ] || curl -fL --proto '=https' -o "vendor/$F" "https://github.com/Genymobile/scrcpy/releases/download/v$V/$F"
echo "$SHA  vendor/$F" | shasum -a 256 -c - || { rm -f "vendor/$F"; exit 1; }
rm -rf vendor/scrcpy; mkdir vendor/scrcpy
tar -xzf "vendor/$F" -C vendor/scrcpy --strip-components 1
