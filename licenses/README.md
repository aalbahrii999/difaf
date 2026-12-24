# Third-party software in the Mac download · برامج الآخرين داخل ملف الماك

Taken unmodified from the official scrcpy 5.2 release for macOS (see `mac/fetch.sh` for its address and checksum).

| Part | Licence | Source |
|---|---|---|
| scrcpy 5.2 | Apache 2.0 | https://github.com/Genymobile/scrcpy/tree/v5.2 |
| FFmpeg 9.1, built into scrcpy | LGPL 2.1 or later | https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz |
| SDL 3, built into scrcpy | Zlib | https://github.com/libsdl-org/SDL |
| dav1d, built into scrcpy | BSD 2-Clause | https://code.videolan.org/videolan/dav1d |
| libusb, built into scrcpy | LGPL 2.1 or later | https://github.com/libusb/libusb |
| adb 37.0.4 | Apache 2.0 and others, see the notice | https://android.googlesource.com/platform/packages/modules/adb |

scrcpy's `release/build_macos.sh` and `app/deps/` rebuild it with a changed FFmpeg or libusb. Put the result in `mac/vendor/scrcpy` and run `mac/build.sh`.
