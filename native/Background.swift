import AppKit

let size = NSSize(width: 640, height: 380)
let canvas = NSImage(size: size)
canvas.lockFocus()
func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ hex: Int) {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1).setFill()
    NSRect(x:x, y:y, width:w, height:h).fill()
}
func title(_ text: String, _ y: CGFloat, _ n: CGFloat) {
    let attrs: [NSAttributedString.Key:Any] = [.font: NSFont.boldSystemFont(ofSize: n),
                                              .foregroundColor: NSColor(calibratedWhite: 0.98, alpha: 1)]
    let w = (text as NSString).size(withAttributes: attrs).width
    (text as NSString).draw(at:NSPoint(x:(640-w)/2,y:y),withAttributes:attrs)
}
rect(0,0,640,380,0x14252d)
for i in 0..<95 {
    rect(0,4*i,640,2,0x192e35)
}
for x in [12,608] {
    for y in [12,348] {
        rect(x+6,y,8,20,0xffcb63)
        rect(x,y+6,20,8,0xffcb63)
    }
}
rect(36,88,568,42,0xd1e4d9)
rect(260,190,102,18,0xe94c54)
for i in 0...5 {
    rect(342+i*7,156+i*7,7,86-14*i,0xffcb63)
}
title("超级小丑  /  SUPER JOKER",300,28)
title("将游戏拖入「应用程序」文件夹",47,18)
title("Drag to Applications",24,13)
canvas.unlockFocus()
let bitmap = NSBitmapImageRep(data: canvas.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to: URL(fileURLWithPath:CommandLine.arguments[1]))
