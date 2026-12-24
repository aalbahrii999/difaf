/// scrcpy's picture options. The numbers were measured on a Galaxy S24 and a Mac with a 2560x1600 screen.
func pictureOptions(dex: Bool, usb: Bool, best: Bool, smooth: Bool) -> [String] {
    var o = best || !usb ? ["--max-fps=60"] : []
    if best {   // for watching video: more detail and data, at the cost of a little delay
        if dex { o.append("--new-display=2560x1600/267") }   // the same layout as below, drawn finer
        o += ["--video-codec=h265", usb ? "--video-bit-rate=60M" : "--video-bit-rate=12M", "--video-buffer=60", "--audio-buffer=60"]
        return o
    }
    if dex { o.append("--new-display=1920x1200/200") }
    // On a weak link, at scrcpy's default 8 Mbit/s frames sometimes queue for 0.4 s; at these rates they do not.
    // The desktop keeps its full size, since its text is small.
    if !usb { o += dex ? ["--video-bit-rate=6M"] : ["--video-bit-rate=4M", "--max-size=1600"] }
    // Wi-Fi delivers frames unevenly; a short buffer evens them out at the cost of that much delay.
    if !usb && smooth { o.append("--video-buffer=25") }
    return o
}
