import AppKit
// Duas páginas, a branca e a vermelha, separadas pela dobra.
let out=CommandLine.arguments[1]; try? FileManager.default.createDirectory(atPath:out,withIntermediateDirectories:true)
for (n,px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
 let r=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:px,pixelsHigh:px,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:r); let c=NSGraphicsContext.current!.cgContext; c.scaleBy(x:CGFloat(px)/1024,y:CGFloat(px)/1024)
 let box=CGRect(x:100,y:100,width:824,height:824), path=CGPath(roundedRect:box,cornerWidth:186,cornerHeight:186,transform:nil)
 c.saveGState(); c.addPath(path); c.clip()
 func k(_ h:Int)->CGColor{CGColor(srgbRed:CGFloat(h>>16&255)/255,green:CGFloat(h>>8&255)/255,blue:CGFloat(h&255)/255,alpha:1)}
 c.drawLinearGradient(CGGradient(colorsSpace:nil,colors:[k(0x2A2A28),k(0x0E0E0D)] as CFArray,locations:[0,1])!,start:CGPoint(x:512,y:924),end:CGPoint(x:512,y:100),options:[])
 c.restoreGState(); c.addPath(path); c.setStrokeColor(k(0x3A3A37)); c.setLineWidth(4); c.strokePath()
 c.setFillColor(k(0xECE9E2)); c.fill(CGRect(x:288,y:394,width:208,height:300)); c.setFillColor(k(0xE0352B)); c.fill(CGRect(x:528,y:330,width:208,height:300))
 try! r.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(out)/icon_\(n).png"))
}
