import AVFoundation
import ImageIO
import UniformTypeIdentifiers
import CoreImage

enum Wall {
 static let fail = Problem("Wallpaper export failed. Try another two-second segment.")
 static func sourceOffset(_ i:Int,length:Double,span:Int)->Double {
 guard span > 0 else {return Double(i)/60}
 let marker = max(25,span)
 return (length-0.05)*Double(min(span,max(0,i-marker+span)))/Double(span)
 }
 static func make(_ url:URL,_ folder:URL,start:Double,length:Double,span:Int) async throws -> (URL,URL) {
 guard [0,25,90].contains(span),length >= 0.5,length <= 4 else {throw fail}
 let marker = max(25,span)
 var hold: CGImage?
 let g = AVAssetImageGenerator(asset:AVURLAsset(url:url)); g.appliesPreferredTrackTransform = true;g.maximumSize = CGSize(width:2160,height:2160)
 g.requestedTimeToleranceBefore = time(0.08);g.requestedTimeToleranceAfter = time(0.02)
 let first = try await g.image(at:time(start)).image
 let w = first.width/2*2,h = first.height/2*2
 let raw = folder.appendingPathComponent("raw.mov"), movie = folder.appendingPathComponent("wall.mov"),pic = folder.appendingPathComponent("wall.heic")
 let writer = try AVAssetWriter(outputURL:raw,fileType:.mov);writer.movieTimeScale = 600
 let tag = AVMutableMetadataItem();tag.identifier = .quickTimeMetadataContentIdentifier;let id = UUID().uuidString;tag.value = id as NSString;tag.dataType = kCMMetadataBaseDataType_UTF8 as String;writer.metadata = [tag]
 let input = AVAssetWriterInput(mediaType:.video,outputSettings:[AVVideoCodecKey:AVVideoCodecType.hevc,AVVideoWidthKey:w,AVVideoHeightKey:h,AVVideoCompressionPropertiesKey:[AVVideoAllowFrameReorderingKey:false,AVVideoExpectedSourceFrameRateKey:60,AVVideoAverageBitRateKey:12000000] as [String:Any]])
 input.mediaTimeScale = 600
 let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,kCVPixelBufferWidthKey as String:w,kCVPixelBufferHeightKey as String:h,kCVPixelBufferIOSurfacePropertiesKey as String:[:]])
 guard writer.canAdd(input) else {throw fail}; writer.add(input);guard writer.startWriting() else {throw writer.error ?? fail};writer.startSession(atSourceTime:.zero)
 defer {if writer.status == .writing {writer.cancelWriting()}}
 let ci = CIContext(options:[.cacheIntermediates:false]);guard let pool = adaptor.pixelBufferPool else {throw fail}
 for i in 0..<120 {
 let frame:CGImage
 if i == 0 {frame = first} else if let hold {frame = hold} else {frame = try await g.image(at:time(start+sourceOffset(i,length:length,span:span))).image}
 if span > 0 && i == marker {hold = frame}
 var count = 0
 while !input.isReadyForMoreMediaData {guard writer.status == .writing,count < 2500 else {throw writer.error ?? fail};try await Task.sleep(nanoseconds:2000000);count += 1}
 try autoreleasepool {
 var buffer:CVPixelBuffer?;guard CVPixelBufferPoolCreatePixelBuffer(nil,pool,&buffer)==0,let buffer else {throw fail}
 ci.render(CIImage(cgImage:frame),to:buffer)
 guard adaptor.append(buffer,withPresentationTime:CMTime(value:Int64(i*10),timescale:600)) else {throw writer.error ?? fail}
 }
 }
 writer.endSession(atSourceTime:time(2));input.markAsFinished();await writer.finishWriting();guard writer.status == .completed else {throw writer.error ?? fail}
 try mux(raw,movie,marker:marker)
 let cover = AVAssetImageGenerator(asset:AVURLAsset(url:movie));cover.requestedTimeToleranceAfter = .zero
 cover.requestedTimeToleranceBefore = .zero
 let im = try await cover.image(at:time(span == 0 ? 0 : Double(marker)/60)).image
 guard let d = CGImageDestinationCreateWithURL(pic as CFURL,UTType.heic.identifier as CFString,1,nil) else {throw fail}
 CGImageDestinationAddImage(d,im,[kCGImagePropertyMakerAppleDictionary as String:["17":id],kCGImageDestinationLossyCompressionQuality as String:0.97] as CFDictionary);guard CGImageDestinationFinalize(d) else {throw fail};return (pic,movie)
 }
 // Only handle the single-track, nonfragmented movie produced above. Existing video offsets stay fixed.
 static func mux(_ raw:URL,_ out:URL,marker:Int)throws {
 let a = try Data(contentsOf:raw)
 func word(_ n:Int)->Data {var x = UInt32(n).bigEndian;return withUnsafeBytes(of:&x){Data($0)}}
 func boxes(_ r:Range<Int>)throws -> [String:Range<Int>] {
 var p = r.lowerBound,b = [String:Range<Int>]()
 while p<r.upperBound {guard p+8<=r.upperBound else {throw fail};let n = a[p..<p+4].reduce(0){$0*256+Int($1)};guard n>=8,p+n<=r.upperBound else {throw fail};let k = String(decoding:a[p+4..<p+8],as:UTF8.self);if k == "trak" && b[k] != nil {throw fail};b[k] = p..<p+n;p += n};return b
 }
 let root = try boxes(0..<a.count);guard let m = root["moov"],m.upperBound == a.count,root["mdat"] != nil else {throw fail}
 let p = m.lowerBound,children = try boxes(p+8..<a.count);guard let t = children["trak"],let header = children["mvhd"],header.upperBound<=t.lowerBound else {throw fail}
 let track = try boxes(t.lowerBound+8..<t.upperBound);guard let tk = track["tkhd"],tk.count>=32 else {throw fail};let pos = tk.lowerBound+(a[tk.lowerBound+8]==1 ? 28:20);guard a[pos..<pos+4] == word(1) else {throw fail}
 var x = WallData.track0,y = WallData.track1,payload = Data();for _ in 0..<120 {payload.append(WallData.sample0)}
 // Template track 3: tkhd duration and elst empty edit, in movie ticks.
 guard y[36..<40] == word(251),y[124..<128] == word(250) else {throw fail}
 y.replaceSubrange(36..<40,with:word(marker*10+1))
 y.replaceSubrange(124..<128,with:word(marker*10))
 x.replaceSubrange(WallData.offset0..<WallData.offset0+4,with:word(p+8));y.replaceSubrange(WallData.offset1..<WallData.offset1+4,with:word(p+8+payload.count));payload.append(WallData.sample1)
 var moov = Data(a[m]);moov.replaceSubrange(header.upperBound-p-4..<header.upperBound-p,with:word(4));moov.insert(contentsOf:x+y,at:t.upperBound-p);moov.replaceSubrange(0..<4,with:word(moov.count))
 var result = Data(a.prefix(p));result.append(word(payload.count+8));result.append(Data("mdat".utf8));result.append(payload);result.append(moov);try result.write(to:out)
 }
}
