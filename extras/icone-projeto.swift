import AppKit
// O ícone dos arquivos de projeto: uma folha com o canto dobrado e só o logo, sem texto.
let out=CommandLine.arguments[1]; try? FileManager.default.createDirectory(atPath:out,withIntermediateDirectories:true)
func k(_ h:Int,_ a:CGFloat=1)->CGColor{CGColor(srgbRed:CGFloat(h>>16&255)/255,green:CGFloat(h>>8&255)/255,blue:CGFloat(h&255)/255,alpha:a)}
for (n,px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
 let r=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:px,pixelsHigh:px,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 let c=NSGraphicsContext(bitmapImageRep:r)!.cgContext; c.scaleBy(x:CGFloat(px)/1024,y:CGFloat(px)/1024)
 let (x0,x1,y0,y1,f,q):(CGFloat,CGFloat,CGFloat,CGFloat,CGFloat,CGFloat)=(162,862,62,962,196,44)
 let p=CGMutablePath(); p.move(to:.init(x:x0+q,y:y0)); p.addArc(tangent1End:.init(x:x1,y:y0),tangent2End:.init(x:x1,y:y1),radius:q); p.addLine(to:.init(x:x1,y:y1-f)); p.addLine(to:.init(x:x1-f,y:y1)); p.addArc(tangent1End:.init(x:x0,y:y1),tangent2End:.init(x:x0,y:y0),radius:q); p.addArc(tangent1End:.init(x:x0,y:y0),tangent2End:.init(x:x1,y:y0),radius:q); p.closeSubpath()
 c.saveGState(); c.setShadow(offset:.init(width:0,height:-10*CGFloat(px)/1024),blur:26*CGFloat(px)/1024,color:k(0,0.32)); c.setFillColor(k(0xFAF9F6)); c.addPath(p); c.fillPath(); c.restoreGState()
 c.saveGState(); c.addPath(p); c.clip(); c.drawLinearGradient(CGGradient(colorsSpace:nil,colors:[k(0xFFFFFF),k(0xECEAE4)] as CFArray,locations:[0,1])!,start:.init(x:512,y:y1),end:.init(x:512,y:y0),options:[]); c.restoreGState()
 if px>32 { c.addPath(p); c.setStrokeColor(k(0x8D8980,0.55)); c.setLineWidth(4); c.strokePath() }
 // A dobra.
 let d=CGMutablePath(); d.move(to:.init(x:x1-f,y:y1)); d.addArc(tangent1End:.init(x:x1-f,y:y1-f),tangent2End:.init(x:x1,y:y1-f),radius:q*0.7); d.addLine(to:.init(x:x1,y:y1-f)); d.closeSubpath()
 c.saveGState(); c.setShadow(offset:.init(width:-4*CGFloat(px)/1024,height:-8*CGFloat(px)/1024),blur:18*CGFloat(px)/1024,color:k(0,0.22)); c.setFillColor(k(0xDDD9CF)); c.addPath(d); c.fillPath(); c.restoreGState()
 // O logo: as mesmas proporções do ícone do app. A página clara vira tinta escura para aparecer no papel.
 let s:CGFloat=px<=32 ? 1.12:0.95, cx:CGFloat=512, cy:CGFloat=px<=32 ? 450:440
 c.setFillColor(k(0x1B1C1D)); c.fill(CGRect(x:cx-224*s,y:cy-118*s,width:208*s,height:300*s)); c.setFillColor(k(0xE0352B)); c.fill(CGRect(x:cx+16*s,y:cy-182*s,width:208*s,height:300*s))
 try! r.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(out)/icon_\(n).png"))
}
