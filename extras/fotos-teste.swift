import AppKit
import ImageIO
// Cria 100 fotos coloridas e numeradas, com hora, câmera e perfil sRGB. H = horizontal, V = vertical.
let out=URL(fileURLWithPath:CommandLine.arguments[1]); try! FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
let blocos=[(14,9,0),(10,11,30),(24,16,0),(18,17,20),(20,19,0),(14,21,30)] // quantas fotos, hora, minuto
let f=DateFormatter(); f.dateFormat="yyyy:MM:dd HH:mm:ss"; f.locale=Locale(identifier:"en_US_POSIX")
var i=0
for b in blocos { var t=Calendar.current.date(from:DateComponents(year:2026,month:11,day:28,hour:b.1,minute:b.2))!
 for k in 0..<b.0 { i+=1; let v=[2,3,5,8,9,12].contains(i%13), w=v ?2400:3600, h=v ?3600:2400
  let c=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
  NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:false)
  c.setFillColor(NSColor(hue:CGFloat(i*37%100)/100,saturation:0.5,brightness:0.85,alpha:1).cgColor); c.fill(CGRect(x:0,y:0,width:w,height:h))
  c.setStrokeColor(CGColor(gray:1,alpha:0.55)); c.setLineWidth(8); for q in 1..<8 { let x=CGFloat(w*q/8),y=CGFloat(h*q/8); c.move(to:.init(x:x,y:0)); c.addLine(to:.init(x:x,y:CGFloat(h))); c.move(to:.init(x:0,y:y)); c.addLine(to:.init(x:CGFloat(w),y:y)) }; c.strokePath()
  let s=NSAttributedString(string:"\(i)\(v ? "V":"H")",attributes:[.font:NSFont.boldSystemFont(ofSize:900),.foregroundColor:NSColor.black]), z=s.size(); s.draw(at:.init(x:(CGFloat(w)-z.width)/2,y:(CGFloat(h)-z.height)/2))
  t=t.addingTimeInterval(Double(20+(k*47)%90))
  let u=out.appendingPathComponent(String(format:"teste_%03d_%@.jpg",i,v ?"V":"H")), d=CGImageDestinationCreateWithURL(u as CFURL,"public.jpeg" as CFString,1,nil)!
  CGImageDestinationAddImage(d,c.makeImage()!,[kCGImageDestinationLossyCompressionQuality:0.85,kCGImagePropertyExifDictionary:[kCGImagePropertyExifDateTimeOriginal:f.string(from:t),kCGImagePropertyExifFNumber:1.8,kCGImagePropertyExifExposureTime:0.004,kCGImagePropertyExifISOSpeedRatings:[400]],kCGImagePropertyTIFFDictionary:[kCGImagePropertyTIFFModel:i%4==0 ? "Câmera B":"Câmera A"]] as CFDictionary); CGImageDestinationFinalize(d) } }
