import AVFoundation
@main struct ImportCheck {
 static func main() async throws {
 for bad in ["file:///tmp/test.mov","https://x.com/abc","https://x.com/i/status/no","https://user@example.com/clip.mp4","http://example.org/a"] {precondition((try? MediaInput.parse(bad)) == nil)}
 for link in ["https://twitter.com/test/status/123?s=20","https://x.com/i/web/status/123/video/1"] {let p = try MediaInput.parse(link); precondition(p.id == "123")}
 print("URL validation passed")
 for arg in CommandLine.arguments.dropFirst() {
 do {
 let url:URL
 if arg.hasPrefix("/") {url = try await MediaInput.copyFile(URL(fileURLWithPath:arg))} else {url = try await MediaInput.fetch(arg)}
 defer {try? FileManager.default.removeItem(at:url)}
 let a=AVURLAsset(url:url);let duration=try await a.load(.duration).seconds;let videos=try await a.loadTracks(withMediaType:.video);precondition(duration>=0.5 && !videos.isEmpty);print("Video",duration)
 let out=try await Tendies.export(url,folder:URL(fileURLWithPath:FileManager.default.currentDirectoryPath+"/QA"),start:0,length:min(1,duration));print(out.lastPathComponent)
 }catch {print("FAIL",error.localizedDescription);exit(1)}
 }
 }
}