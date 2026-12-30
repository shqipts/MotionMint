import AVFoundation
import ImageIO
import UniformTypeIdentifiers
import zlib

// Store JPEGs directly. Only the central directory stays in memory.
private struct Archive {
 let file:FileHandle
 var entries=Data(), count=0
 func bytes(_ fields:[(Int,Int)]) -> Data {
  var d=Data(); for (value,width) in fields {for i in 0..<width {d.append(UInt8(truncatingIfNeeded:value >> (8*i)))}};return d
 }
 mutating func add(_ path:String,_ data:Data)throws {
  let name=Data(path.utf8), pos=Int(try file.offset()), size=data.count
  guard pos+size < 500_000_000 else {throw Problem("Choose a shorter clip.")}
  let crc=data.withUnsafeBytes { Int(crc32(0,$0.bindMemory(to:UInt8.self).baseAddress,UInt32(size))) }
  let fields=bytes([(20,2),(0,2),(0,2),(0,2),(33,2),(crc,4),(size,4),(size,4),(name.count,2),(0,2)])
  try file.write(contentsOf:bytes([(0x04034b50,4)])+fields+name);try file.write(contentsOf:data)
  entries.append(bytes([(0x02014b50,4),(20,2)])+fields+bytes([(0,2),(0,2),(0,2),(0,4),(pos,4)])+name);count += 1
 }
 func finish()throws {
  let pos=Int(try file.offset());try file.write(contentsOf:entries);try file.write(contentsOf:bytes([(0x06054b50,4),(0,4),(count,2),(count,2),(entries.count,4),(pos,4),(0,2)]));try file.close()
 }
}

enum Tendies {
 static func export(_ url:URL,folder:URL,start:Double,length:Double) async throws -> URL {
  let asset=AVURLAsset(url:url), duration=try await asset.load(.duration).seconds
  guard start>=0,length>=0.5,length<=10,start+length<=duration+0.001 else {throw Problem("Select between 0.5 and 10 seconds.")}
  let id=Int.random(in:10000...99999999), name="Mint\(id)", screen="1170w-2532h@3x~iphone"
  let base="descriptors/\(name)/", content=base+"versions/1/contents/", bundle="\(name)-\(screen).wallpaper", ca="\(name)_Background-\(screen).ca", path=content+bundle+"/"+ca+"/"
  let output=folder.appendingPathComponent(name+".tendies")
  try Data().write(to:output,options:.withoutOverwriting)
  var done=false; defer {if !done {try? FileManager.default.removeItem(at:output)}}
  var zip=Archive(file:try FileHandle(forWritingTo:output))
  let generator=AVAssetImageGenerator(asset:asset);generator.appliesPreferredTrackTransform=true;generator.maximumSize=CGSize(width:1280,height:1280)
  generator.requestedTimeToleranceBefore=time(0.06);generator.requestedTimeToleranceAfter=time(0.016)
  let count=Int((length*30).rounded());var w=0,h=0
  for i in 0..<count {
   try Task.checkCancellation()
   let image=try await generator.image(at:time(start+Double(i)*length/Double(count))).image
   if i==0 {w=image.width;h=image.height}
   try autoreleasepool {
    let data=NSMutableData();guard image.width==w,image.height==h,let dest=CGImageDestinationCreateWithData(data,UTType.jpeg.identifier as CFString,1,nil) else {throw Problem("Cannot prepare video frames.")}
    CGImageDestinationAddImage(dest,image,[kCGImageDestinationLossyCompressionQuality:0.87] as CFDictionary);guard CGImageDestinationFinalize(dest) else {throw Problem("Frame encoding failed.")}
    try zip.add(path+"assets/\(i).jpg",data as Data)
   }
  }
  func plist(_ object:Any,_ format:PropertyListSerialization.PropertyListFormat = .binary)throws -> Data {try PropertyListSerialization.data(fromPropertyList:object,format:format,options:0)}
  try zip.add(base+"com.apple.posterkit.role.identifier",Data("PRPosterRoleLockScreen".utf8))
  try zip.add(base+"com.apple.posterkit.provider.descriptor.identifier",Data(String(id).utf8))
  try zip.add(base+"providerInfo.plist",try NSKeyedArchiver.archivedData(withRootObject:NSMutableDictionary(dictionary:["kConfigurationLastUseDateKey":Date()]),requiringSecureCoding:true))
  try zip.add(content+"com.apple.posterkit.provider.contents.userInfo",try plist(["posterEnvironmentOverrides":Data("{0=}".utf8),"wallpaperRepresentingFileName":bundle,"wallpaperRepresentingIdentifier":String(id)] as [String:Any]))
  let variant:[String:Any]=["identifier":id,"type":"LayeredAnimation","name":name,"floatingAnimationFileNameKey":ca,"backgroundAnimationFileName":ca]
  let info:[String:Any]=["version":1,"identifier":id,"name":name,"contentVersion":2.01,"preferredProminentColor":["default":"#FFFFFF","dark":"#000000"],"assets":["lockAndHome":["default":variant]],"appearanceAware":true,"logicalScreenClass":screen,"family":name]
  try zip.add(content+bundle+"/Wallpaper.plist",try plist(info))
  let index:[String:Any]=["documentWidth":Double(w),"documentHeight":Double(h),"documentResizesToView":true,"rootDocument":"main.caml","geometryFlipped":false,"scalesToFitInPlayer":true,"unitsInPixelsInPlayer":true,"loopingEnabled":true,"loopStart":0.0,"loopEnd":length]
  try zip.add(path+"index.xml",try plist(index,.xml))
  let geometry="bounds=\"0 0 \(w) \(h)\" position=\"\(Double(w)/2) \(Double(h)/2)\" contentsFormat=\"RGBA8\""
  let frames=(0..<count).map{"<CGImage src=\"assets/\($0).jpg\"/>"}.joined()
  let states=["Locked","Unlock","Sleep"]
  let definitions=states.map{"<LKState name=\"\($0)\"><elements/></LKState>"}.joined()
  let transitions=states.flatMap{[($0,"*"),("*",$0)]}.map{"<LKStateTransition fromState=\"\($0.0)\" toState=\"\($0.1)\"><elements/></LKStateTransition>"}.joined()
  let xml="""
  <?xml version="1.0" encoding="UTF-8"?>
  <caml xmlns="http://www.apple.com/CoreAnimation/1.0"><CALayer name="_FLOATING" \(geometry)>
  <sublayers><CATransformLayer name="Mint" \(geometry)><sublayers><CALayer name="Frames" \(geometry)>
  <contents type="CGImage" src="assets/0.jpg"/><animations><animation type="CAKeyframeAnimation" keyPath="contents" calculationMode="discrete" beginTime="1e-100" duration="\(length)" removedOnCompletion="0" repeatCount="inf" speed="1" autoreverses="0"><values>\(frames)</values></animation></animations>
  </CALayer></sublayers></CATransformLayer></sublayers><states>\(definitions)</states><stateTransitions>\(transitions)</stateTransitions></CALayer></caml>
  """
  try zip.add(path+"main.caml",Data(xml.utf8));try zip.finish();done=true;return output
 }
}
