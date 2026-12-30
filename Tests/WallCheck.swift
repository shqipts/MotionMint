import AVFoundation
import ImageIO
@main struct Test {
 static func main() async throws {
 let f = URL(fileURLWithPath:CommandLine.arguments[2]);try FileManager.default.createDirectory(at:f,withIntermediateDirectories:true)
 let seconds = 2.0
 let span = Int(CommandLine.arguments[3])!
 if span > 0 {
 let marker = max(25,span)
 let times = (0..<120).map { Wall.sourceOffset($0, length:4, span:span) }
 guard times[marker-span] == 0, times[marker-1] > 3.5, times[marker] < 4, times[marker] == times[119], times == times.sorted() else {throw Problem("Bad wake mapping")}
 }
 let (pic,mov) = try await Wall.make(URL(fileURLWithPath:CommandLine.arguments[1]),f,start:0.2,length:span == 0 ? 2 : 4,span:span)
 let a = AVURLAsset(url:mov); let v = try await a.loadTracks(withMediaType:.video)[0];let fps = try await v.load(.nominalFrameRate);let duration = try await a.load(.duration).seconds
 let p = CGImageSourceCopyPropertiesAtIndex(CGImageSourceCreateWithURL(pic as CFURL,nil)!,0,nil)! as NSDictionary
 let id = (p[kCGImagePropertyMakerAppleDictionary] as? NSDictionary)?["17"] as? String
 let mid = try await a.load(.metadata).first{$0.identifier == .quickTimeMetadataContentIdentifier}?.stringValue
 let meta = try await a.loadTracks(withMediaType:.metadata); let audio = try await a.loadTracks(withMediaType:.audio)
 print(fps,duration,meta.count,id == mid, audio.count); guard id != nil,id == mid,meta.count == 2,audio.isEmpty,abs(fps-60)<0.01,abs(duration-seconds)<0.01 else {throw Problem("Invalid wallpaper")}
 var counts = [Int]()
 for t in meta + [v] {let r = try AVAssetReader(asset:a);let o = AVAssetReaderTrackOutput(track:t,outputSettings:nil);r.add(o);r.startReading();var pts = -1.0;var n=0;while let b = o.copyNextSampleBuffer(){pts = CMSampleBufferGetPresentationTimeStamp(b).seconds;n += CMSampleBufferGetNumSamples(b)};if n == 1 {print("marker",pts);guard abs(pts-Double(max(span,25))/60)<0.002 else {throw Problem("Wrong marker")}};counts.append(n);print(n);guard n>0,r.status == .completed else {throw Problem("Missing metadata")}}
 guard counts.sorted() == [1,Int(seconds*60),Int(seconds*60)] else {throw Problem("Frame count mismatch")}
 }
}
