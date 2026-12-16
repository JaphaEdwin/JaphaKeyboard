import AppKit
import Foundation

let kind = "keyboard"
let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func color(_ r: CGFloat,_ g: CGFloat,_ b: CGFloat) -> NSColor { NSColor(srgbRed:r,green:g,blue:b,alpha:1) }
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ c:NSColor) {
    c.setFill(); NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:radius,yRadius:radius).fill()
}
func line(_ pts:[NSPoint],_ width:CGFloat,_ c:NSColor) {
    guard let first=pts.first else{return}
    let p=NSBezierPath();p.move(to:first);for point in pts.dropFirst(){p.line(to:point)}
    p.lineWidth=width;p.lineCapStyle = .round;p.lineJoinStyle = .round;c.setStroke();p.stroke()
}
let white=color(0.96,0.98,1)
let bg:NSColor = kind=="keyboard" ? color(0.12,0.25,0.58) : kind=="scholar" ? color(0.27,0.18,0.46) : color(0.055,0.31,0.24)
let top:NSColor = kind=="keyboard" ? color(0.24,0.51,0.85) : kind=="scholar" ? color(0.47,0.31,0.72) : color(0.11,0.52,0.39)
NSGradient(starting:bg,ending:top)!.draw(in:NSRect(x:0,y:0,width:1024,height:1024),angle:90)
if kind=="keyboard" {
    rect(172,220,680,414,65,white)
    for row in 0..<2 { for col in 0..<5 { rect(220+CGFloat(col)*120,491-CGFloat(row)*105,90,76,15,bg) } }
    rect(220,263,90,72,15,bg);rect(340,263,354,72,15,bg);rect(724,263,80,72,15,bg)
    let mint=color(0.65,0.92,1)
    line([NSPoint(x:312,y:740),NSPoint(x:711,y:740),NSPoint(x:655,y:796)],36,mint)
    line([NSPoint(x:711,y:682),NSPoint(x:312,y:682),NSPoint(x:368,y:626)],36,mint)
} else if kind=="scholar" {
    let gold=color(1,0.80,0.40)
    let p=NSBezierPath();p.move(to:NSPoint(x:130,y:620));p.line(to:NSPoint(x:512,y:790));p.line(to:NSPoint(x:894,y:620));p.line(to:NSPoint(x:512,y:450));p.close();white.setFill();p.fill()
    let q=NSBezierPath();q.move(to:NSPoint(x:270,y:505));q.line(to:NSPoint(x:512,y:395));q.line(to:NSPoint(x:754,y:505));q.line(to:NSPoint(x:754,y:344));q.curve(to:NSPoint(x:270,y:344),controlPoint1:NSPoint(x:660,y:230),controlPoint2:NSPoint(x:364,y:230));q.close();white.setFill();q.fill()
    line([NSPoint(x:857,y:593),NSPoint(x:857,y:359)],30,gold);rect(835,310,44,75,22,gold)
} else {
    let mint=color(0.68,0.96,0.82)
    rect(171,260,682,490,115,white)
    let p=NSBezierPath();p.move(to:NSPoint(x:305,y:285));p.line(to:NSPoint(x:257,y:170));p.line(to:NSPoint(x:443,y:285));p.close();white.setFill();p.fill()
    for (i,h) in [92,175,260,335,260,175,92].enumerated() {
        rect(250+CGFloat(i)*75,505-CGFloat(h)/2,42,CGFloat(h),21,bg)
    }
    rect(730,675,83,24,12,mint)
}
NSGraphicsContext.restoreGraphicsState()
let dir=URL(fileURLWithPath:"App/Assets.xcassets/AppIcon.appiconset",isDirectory:true)
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
let catalog=dir.deletingLastPathComponent()
try Data("{\"info\":{\"author\":\"xcode\",\"version\":1}}".utf8).write(to:catalog.appendingPathComponent("Contents.json"))
try rep.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent("AppIcon.png"))
try Data("{\"images\":[{\"filename\":\"AppIcon.png\",\"idiom\":\"universal\",\"platform\":\"ios\",\"size\":\"1024x1024\"}],\"info\":{\"author\":\"xcode\",\"version\":1}}".utf8).write(to:dir.appendingPathComponent("Contents.json"))
