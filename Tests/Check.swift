import AVFoundation
import ImageIO
@main struct Check {
 static func main() async throws {
  for sound in [true,false] {
   let folder = URL(fileURLWithPath:CommandLine.arguments[2]).appendingPathComponent(UUID().uuidString)
   try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
   let (photo,movie) = try await Mint.convert(URL(fileURLWithPath:CommandLine.arguments[1]), folder, start:1.2, length:2.5, key:0.8, sound:sound)
   let src = CGImageSourceCreateWithURL(photo as CFURL,nil)!
   let props = CGImageSourceCopyPropertiesAtIndex(src,0,nil)! as NSDictionary
   let id = (props[kCGImagePropertyMakerAppleDictionary] as! NSDictionary)["17"] as! String
   let asset = AVURLAsset(url:movie)
   let duration = try await asset.load(.duration).seconds
   let items = try await asset.load(.metadata)
   let tag = try await items.first{$0.identifier == .quickTimeMetadataContentIdentifier}?.load(.stringValue)
   let tracks = try await asset.loadTracks(withMediaType:.metadata)
   let audio = try await asset.loadTracks(withMediaType:.audio)
   let reader = try AVAssetReader(asset:asset)
   let output = AVAssetReaderTrackOutput(track:tracks[0],outputSettings:nil); reader.add(output); let adaptor = AVAssetReaderOutputMetadataAdaptor(assetReaderTrackOutput:output); reader.startReading()
   var hit: AVTimedMetadataGroup?
   while let g = adaptor.nextTimedMetadataGroup() { print(g.timeRange.start.seconds,g.items.count); if !g.items.isEmpty {hit = g;break} }
   guard let group = hit else {throw Problem("No marker")}
   precondition(id == tag && !id.isEmpty && abs(duration-2.5)<0.08 && (!audio.isEmpty)==sound)
   precondition(abs(group.timeRange.start.seconds-0.8)<0.04 && group.items.first?.identifier?.rawValue == "mdta/com.apple.quicktime.still-image-time")
   print("PASS",duration,"audio",sound,"still",group.timeRange.start.seconds,folder.path)
  }
 }
}
