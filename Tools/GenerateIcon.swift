import AppKit
import CoreText

// Native glyph outlines preserve the exact Hiragino typeface.
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let font = CTFontCreateWithName("HiraginoSans-W6" as CFString, 760, nil)
precondition(CTFontCopyPostScriptName(font) as String == "HiraginoSans-W6")
let characters: [UniChar] = Array("SW".utf16)
var glyphs = [CGGlyph](repeating: 0, count: characters.count)
precondition(CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count))
var advances = [CGSize](repeating: .zero, count: glyphs.count)
CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, glyphs.count)
let path = CGMutablePath()
var x: CGFloat = 0
for (index, glyph) in glyphs.enumerated() {
    if let outline = CTFontCreatePathForGlyph(font, glyph, nil) {
        path.addPath(outline, transform: CGAffineTransform(translationX: x, y: 0))
    }
    x += advances[index].width
}
let bounds = path.boundingBoxOfPath
let scale = min(740 / bounds.width, 620 / bounds.height)
func render(pixels: Int, url: URL) throws {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4, space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    context.translateBy(x: 512 - bounds.midX * scale, y: 512 - bounds.midY * scale)
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    context.addPath(path)
    context.fillPath()
    let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}
try render(pixels: 1024, url: root.appendingPathComponent("Artwork/Small-Writer-Icon-1024.png"))
let catalog = root.appendingPathComponent("Assets.xcassets/AppIcon.appiconset")
var images: [[String: String]] = []
try render(pixels: 1024, url: catalog.appendingPathComponent("Icon-iOS-1024.png"))
images.append(["idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "Icon-iOS-1024.png"])
for points in [16,32,128,256,512] {
    for density in [1,2] {
        let filename = "Icon-mac-\(points)@\(density)x.png"
        try render(pixels: points * density, url: catalog.appendingPathComponent(filename))
        images.append(["idiom":"mac", "size":"\(points)x\(points)", "scale":"\(density)x", "filename":filename])
    }
}
let info: [String: Any] = ["images":images, "info":["author":"xcode", "version":1]]
try JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys]).write(to: catalog.appendingPathComponent("Contents.json"))
print("Generated HiraginoSans-W6 SW icon, opaque white sRGB, 1024px and macOS sizes")
