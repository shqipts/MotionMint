import AVFoundation
@main struct Check {
 static func main() async throws {
 let a = CommandLine.arguments, url = URL(fileURLWithPath:a[1]);let length = try await AVURLAsset(url:url).load(.duration).seconds
 let file = try await Tendies.export(url,folder:URL(fileURLWithPath:a[2]),start:0,length:length)
 print(file.path)
 for bad in [0.0,11.0] {do { _ = try await Tendies.export(url,folder:URL(fileURLWithPath:a[2]),start:0,length:bad);fatalError("accepted invalid duration") } catch {print("Rejected",bad)}}
 }
}