import AppKit
// Render the same two live traces and memory bar used by the desktop card.
let directory=URL(fileURLWithPath:CommandLine.arguments[1])
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels=size*scale
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
        let context=NSGraphicsContext.current!.cgContext
        context.scaleBy(x:Double(pixels)/1024,y:Double(pixels)/1024)
        let box=NSBezierPath(roundedRect:NSRect(x:95,y:95,width:834,height:834),xRadius:195,yRadius:195)
        NSGraphicsContext.saveGraphicsState()
        let shadow=NSShadow();shadow.shadowBlurRadius=25;shadow.shadowOffset=NSSize(width:0,height:-12)
        shadow.shadowColor=NSColor.black.withAlphaComponent(0.3);shadow.set()
        NSColor.black.setFill();box.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting:NSColor(srgbRed:0.15,green:0.36,blue:0.60,alpha:1),ending:NSColor(srgbRed:0.03,green:0.08,blue:0.22,alpha:1))!.draw(in:box,angle:-55)
        box.lineWidth=8;NSColor.white.withAlphaComponent(0.45).setStroke();box.stroke()
        func stroke(_ coords:[(Int,Int)],_ color:NSColor,_ w:CGFloat) {
            let line=NSBezierPath()
            for (i,pt) in coords.enumerated() {
                let point=NSPoint(x:pt.0,y:pt.1)
                if i==0 {line.move(to:point)} else {line.line(to:point)}
            }
            color.setStroke();line.lineWidth=w;line.lineJoinStyle = .round;line.lineCapStyle = .round;line.stroke()
        }
        stroke([(222,565),(315,565),(407,739),(516,374),(621,631),(690,526),(802,526)],NSColor(srgbRed:0.41,green:0.86,blue:1,alpha:1),58)
        stroke([(235,278),(789,278)],NSColor.white.withAlphaComponent(0.23),54)
        stroke([(235,278),(573,278)],NSColor(srgbRed:0.48,green:1,blue:0.78,alpha:1),54)
        NSGraphicsContext.restoreGraphicsState()
        let filename="icon_\(size)x\(size)"+(scale==2 ? "@2x" : "")+".png"
        try rep.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(filename))
    }
}
// Encode PNG representations directly so a command-line SDK suffices.
func chunk(_ type:String,_ bytes:Data) -> Data {
    var length=UInt32(bytes.count+8).bigEndian
    return Data(type.utf8)+withUnsafeBytes(of:&length) {Data($0)}+bytes
}
var parts=Data()
for (tag,file) in [("icp4","16x16"),("ic11","16x16@2x"),("icp5","32x32"),("ic12","32x32@2x"),("ic07","128x128"),("ic13","128x128@2x"),("ic08","256x256"),("ic14","256x256@2x"),("ic09","512x512"),("ic10","512x512@2x")] {
    let data=try Data(contentsOf:directory.appendingPathComponent("icon_"+file+".png"))
    parts+=chunk(tag,data)
}
try chunk("icns",parts).write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
