import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let kind = "keyboard"
let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { fatalError("RGB context creation failed") }
func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->CGColor { CGColor(srgbRed:r,green:g,blue:b,alpha:1) }
let white=color(0.97,0.98,1)
let bg = kind=="keyboard" ? color(0.10,0.24,0.55) : kind=="scholar" ? color(0.26,0.15,0.46) : color(0.035,0.27,0.20)
let top = kind=="keyboard" ? color(0.21,0.49,0.88) : kind=="scholar" ? color(0.49,0.30,0.75) : color(0.08,0.55,0.39)
ctx.setFillColor(bg);ctx.fill(CGRect(x:0,y:0,width:size,height:size))
let gradient=CGGradient(colorsSpace:cs,colors:[bg,top] as CFArray,locations:[0,1])!
ctx.drawLinearGradient(gradient,start:CGPoint(x:0,y:0),end:CGPoint(x:1024,y:1024),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ c:CGColor) {
    ctx.setFillColor(c)
    ctx.addPath(CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerWidth:radius,cornerHeight:radius,transform:nil))
    ctx.fillPath()
}
func line(_ pts:[CGPoint],_ width:CGFloat,_ c:CGColor) {
    guard let first=pts.first else{return}
    ctx.beginPath();ctx.move(to:first);for p in pts.dropFirst(){ctx.addLine(to:p)}
    ctx.setLineWidth(width);ctx.setLineCap(.round);ctx.setLineJoin(.round);ctx.setStrokeColor(c);ctx.strokePath()
}
func poly(_ pts:[CGPoint],_ c:CGColor) {
    guard let first=pts.first else{return}
    ctx.beginPath();ctx.move(to:first);for p in pts.dropFirst(){ctx.addLine(to:p)}
    ctx.closePath();ctx.setFillColor(c);ctx.fillPath()
}
if kind=="keyboard" {
    rect(172,220,680,414,65,white)
    for row in 0..<2 {for col in 0..<5 {rect(220+CGFloat(col)*120,491-CGFloat(row)*105,90,76,15,bg)}}
    rect(220,263,90,72,15,bg);rect(340,263,354,72,15,bg);rect(724,263,80,72,15,bg)
    let mint=color(0.65,0.92,1)
    line([CGPoint(x:312,y:740),CGPoint(x:711,y:740),CGPoint(x:655,y:796)],36,mint)
    line([CGPoint(x:711,y:682),CGPoint(x:312,y:682),CGPoint(x:368,y:626)],36,mint)
} else if kind=="scholar" {
    let gold=color(1,0.80,0.40)
    poly([CGPoint(x:130,y:620),CGPoint(x:512,y:790),CGPoint(x:894,y:620),CGPoint(x:512,y:450)],white)
    ctx.beginPath();ctx.move(to:CGPoint(x:270,y:505));ctx.addLine(to:CGPoint(x:512,y:395));ctx.addLine(to:CGPoint(x:754,y:505));ctx.addLine(to:CGPoint(x:754,y:344));ctx.addCurve(to:CGPoint(x:270,y:344),control1:CGPoint(x:660,y:230),control2:CGPoint(x:364,y:230));ctx.closePath();ctx.setFillColor(white);ctx.fillPath()
    line([CGPoint(x:857,y:593),CGPoint(x:857,y:359)],30,gold);rect(835,310,44,75,22,gold)
} else {
    rect(171,260,682,490,115,white)
    poly([CGPoint(x:305,y:285),CGPoint(x:257,y:170),CGPoint(x:443,y:285)],white)
    for (i,h) in [92,175,260,335,260,175,92].enumerated(){rect(250+CGFloat(i)*75,505-CGFloat(h)/2,42,CGFloat(h),21,bg)}
    rect(730,675,83,24,12,color(0.68,0.96,0.82))
}
let dir=URL(fileURLWithPath:"App/Assets.xcassets/AppIcon.appiconset",isDirectory:true)
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
let url=dir.appendingPathComponent("AppIcon.png")
guard let img=ctx.makeImage(),let dest=CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil) else{fatalError("PNG destination failed")}
CGImageDestinationAddImage(dest,img,nil)
guard CGImageDestinationFinalize(dest) else{fatalError("PNG write failed")}
// Decode the actual written PNG into a known RGBX layout and reject blank, monochrome or transparent artwork.
guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),let decoded=CGImageSourceCreateImageAtIndex(source,0,nil),decoded.width==size,decoded.height==size,decoded.alphaInfo == .none || decoded.alphaInfo == .noneSkipLast || decoded.alphaInfo == .noneSkipFirst else {fatalError("Invalid opaque 1024x1024 PNG")}
guard let check=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size*4,space:cs,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {fatalError("Verification context failed")}
check.draw(decoded,in:CGRect(x:0,y:0,width:size,height:size))
guard let bytes=check.data?.assumingMemoryBound(to:UInt8.self) else {fatalError("Missing decoded pixels")}
var bright=0;var colored=0;var black=0
for y in stride(from:0,to:size,by:4){for x in stride(from:0,to:size,by:4){
    let i=(y*size+x)*4
    let r=Int(bytes[i]),g=Int(bytes[i+1]),b=Int(bytes[i+2])
    if min(r,g,b)>215{bright+=1}
    if max(r,g,b)-min(r,g,b)>45{colored+=1}
    if max(r,g,b)<15{black+=1}
}}
guard bright>2000,colored>15000,black<100 else {fatalError("Artwork rejected: bright=\(bright), colored=\(colored), black=\(black)")}
print("Decoded icon verified: bright=\(bright), colored=\(colored), black=\(black)")
try Data("{\"info\":{\"author\":\"xcode\",\"version\":1}}".utf8).write(to:dir.deletingLastPathComponent().appendingPathComponent("Contents.json"))
try Data("{\"images\":[{\"filename\":\"AppIcon.png\",\"idiom\":\"universal\",\"platform\":\"ios\",\"size\":\"1024x1024\"}],\"info\":{\"author\":\"xcode\",\"version\":1}}".utf8).write(to:dir.appendingPathComponent("Contents.json"))
