import AppKit
let dir=URL(fileURLWithPath:CommandLine.arguments[1])
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels=size*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
        let transform=NSAffineTransform()
        transform.scale(by:CGFloat(pixels)/1024);transform.concat()
        let rect=NSRect(x:72,y:72,width:880,height:880)
        let tile=NSBezierPath(roundedRect:rect,xRadius:200,yRadius:200)
        NSGradient(starting:NSColor(red:0.13,green:0.34,blue:0.74,alpha:1),ending:NSColor(red:0.03,green:0.06,blue:0.21,alpha:1))!.draw(in:tile,angle:-75)
        let arrow=NSBezierPath()
        arrow.move(to:NSPoint(x:265,y:660));arrow.line(to:NSPoint(x:430,y:510));arrow.line(to:NSPoint(x:265,y:360))
        arrow.lineCapStyle = .round;arrow.lineJoinStyle = .round;arrow.lineWidth=76
        NSColor.white.setStroke();arrow.stroke()
        let line=NSBezierPath(roundedRect:NSRect(x:502,y:315,width:285,height:76),xRadius:38,yRadius:38)
        NSColor(red:0.38,green:0.96,blue:0.83,alpha:1).setFill();line.fill()
        let file="icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(file))
        NSGraphicsContext.current=nil
    }
}
