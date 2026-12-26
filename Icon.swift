// The generator code is MIT-licensed. See BRANDING.md for the Diffside icon artwork.
import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = size * scale
        let image = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:n, pixelsHigh:n, bitsPerSample:8,
                                      samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext(bitmapImageRep:image)!
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(n)/1024, y: CGFloat(n)/1024)
        let outline = NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824), xRadius:192,yRadius:192)
        NSGraphicsContext.saveGraphicsState()
        let shadow=NSShadow()
        shadow.shadowOffset=NSSize(width:0,height:-16);shadow.shadowBlurRadius=24
        shadow.shadowColor=NSColor.black.withAlphaComponent(0.35);shadow.set()
        outline.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(colors:[NSColor(srgbRed:0.06,green:0.3,blue:0.32,alpha:1),
                           NSColor(srgbRed:0.06,green:0.55,blue:0.48,alpha:1),
                           NSColor(srgbRed:0.25,green:0.84,blue:0.72,alpha:1)])!.draw(in:outline,angle:58)
        NSColor.white.withAlphaComponent(0.28).setStroke();outline.lineWidth=6;outline.stroke()
        NSGraphicsContext.saveGraphicsState()
        context.cgContext.translateBy(x:512,y:512)
        context.cgContext.concatenate(CGAffineTransform(a:1,b:0,c:0.32,d:1,tx:0,ty:0))
        for y in [-108,108] {
            let bar=NSBezierPath(roundedRect:NSRect(x:-194,y:y-44,width:388,height:88),xRadius:32,yRadius:32)
            NSColor.white.setFill();bar.fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale==1 ? "" : "@2x"
        try image.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
