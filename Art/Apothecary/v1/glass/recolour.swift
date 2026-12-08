import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Usage: recolour <catalogDir> <outDir> [--write]
// Recolours each <vessel>-cobalt imageset (day + night) into new glass colours, by hue band (cobalt's blues only:
// brass, cork, ivory labels and grey steel sit outside it), and writes a contact sheet per appearance.
let args = CommandLine.arguments
let catalog = URL(fileURLWithPath: args[1])
let out = URL(fileURLWithPath: args[2])
let write = args.contains("--write")
let vessels = ["bottle", "tablets", "capsules", "powder", "tincture", "ointment", "syringe", "pen", "vial"]

struct Target { let name: String; let hue: Double; let sat: Double; let val: Double; let lift: Double }
let targets = [
    Target(name: "ruby", hue: 352, sat: 1.0, val: 0.92, lift: 0.04),
    Target(name: "teal", hue: 176, sat: 0.95, val: 0.95, lift: 0.06),
    Target(name: "rose", hue: 346, sat: 0.72, val: 1.0, lift: 0.40),
    Target(name: "smoke", hue: 215, sat: 0.10, val: 0.95, lift: 0.18),
]

func load(_ url: URL) -> CGImage {
    let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}
func bitmap(_ w: Int, _ h: Int) -> CGContext {
    CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func save(_ image: CGImage, _ url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil); CGImageDestinationFinalize(dest)
}
func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double { let t = min(max((x - e0) / (e1 - e0), 0), 1); return t * t * (3 - 2 * t) }
func hsv(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
    let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
    var h = 0.0
    if d > 0 { if mx == r { h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6) } else if mx == g { h = 60 * ((b - r) / d + 2) } else { h = 60 * ((r - g) / d + 4) } }
    if h < 0 { h += 360 }
    return (h, mx == 0 ? 0 : d / mx, mx)
}
func rgb(_ h: Double, _ s: Double, _ v: Double) -> (Double, Double, Double) {
    let c = v * s, x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1)), m = v - c
    let (r, g, b): (Double, Double, Double)
    switch h { case ..<60: (r, g, b) = (c, x, 0); case ..<120: (r, g, b) = (x, c, 0); case ..<180: (r, g, b) = (0, c, x)
    case ..<240: (r, g, b) = (0, x, c); case ..<300: (r, g, b) = (x, 0, c); default: (r, g, b) = (c, 0, x) }
    return (r + m, g + m, b + m)
}
func recolour(_ image: CGImage, _ t: Target) -> CGImage {
    let w = image.width, h = image.height, ctx = bitmap(w, h)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let p = ctx.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)
    for i in 0..<(w * h) {
        let a = Double(p[i * 4 + 3]) / 255; guard a > 0 else { continue }
        let r = Double(p[i * 4]) / 255 / a, g = Double(p[i * 4 + 1]) / 255 / a, b = Double(p[i * 4 + 2]) / 255 / a
        let (hh, ss, vv) = hsv(min(r, 1), min(g, 1), min(b, 1))
        // Cobalt's blues, 200–268°, feathered; only coloured pixels.
        let hueW = smooth(182, 202, hh) * (1 - smooth(266, 286, hh))
        let wgt = hueW * smooth(0.07, 0.22, ss)
        guard wgt > 0 else { continue }
        let s2 = min(ss * t.sat, 1), v2 = min(vv * t.val + t.lift * (1 - vv), 1)
        let (nr, ng, nb) = rgb(t.hue, s2, v2)
        let fr = r + (nr - r) * wgt, fg = g + (ng - g) * wgt, fb = b + (nb - b) * wgt
        p[i * 4] = UInt8(min(max(fr * a, 0), 1) * 255); p[i * 4 + 1] = UInt8(min(max(fg * a, 0), 1) * 255); p[i * 4 + 2] = UInt8(min(max(fb * a, 0), 1) * 255)
    }
    return ctx.makeImage()!
}

let existing = ["amber", "green", "cobalt", "plum"]
for appearance in ["day", "night"] {
    let cell = 132, cols = vessels.count, rows = existing.count + targets.count
    let sheet = bitmap(cols * cell, rows * cell)
    sheet.setFillColor(appearance == "day" ? CGColor(srgbRed: 0.95, green: 0.90, blue: 0.83, alpha: 1) : CGColor(srgbRed: 0.18, green: 0.09, blue: 0.13, alpha: 1))
    sheet.fill(CGRect(x: 0, y: 0, width: cols * cell, height: rows * cell))
    for (c, vessel) in vessels.enumerated() {
        let src = load(catalog.appendingPathComponent("\(vessel)-cobalt.imageset/\(vessel)-cobalt-\(appearance)@3x.png"))
        var row = 0
        for name in existing {
            let img = load(catalog.appendingPathComponent("\(vessel)-\(name).imageset/\(vessel)-\(name)-\(appearance)@3x.png"))
            sheet.draw(img, in: CGRect(x: c * cell, y: (rows - 1 - row) * cell, width: cell, height: cell)); row += 1
        }
        for t in targets {
            let img = recolour(src, t)
            sheet.draw(img, in: CGRect(x: c * cell, y: (rows - 1 - row) * cell, width: cell, height: cell)); row += 1
            if write {
                let set = catalog.appendingPathComponent("\(vessel)-\(t.name).imageset")
                try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
                save(img, set.appendingPathComponent("\(vessel)-\(t.name)-\(appearance)@3x.png"))
                let json = """
                {
                  "images" : [
                    { "filename" : "\(vessel)-\(t.name)-day@3x.png", "idiom" : "universal", "scale" : "3x" },
                    { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "filename" : "\(vessel)-\(t.name)-night@3x.png", "idiom" : "universal", "scale" : "3x" }
                  ],
                  "info" : { "author" : "xcode", "version" : 1 }
                }
                """
                try? json.write(to: set.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
            }
        }
    }
    save(sheet.makeImage()!, out.appendingPathComponent("sheet-\(appearance).png"))
}
print("done")
