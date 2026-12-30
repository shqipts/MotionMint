import Foundation

private final class Transfer: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
 let limit:Int64
 let report:@Sendable (String)->Void
 let host:String?
 init(_ limit:Int64,_ host:String?,_ report:@escaping @Sendable(String)->Void){self.limit=limit;self.host=host;self.report=report}
 func urlSession(_ session:URLSession,downloadTask:URLSessionDownloadTask,didFinishDownloadingTo location:URL){}
 func urlSession(_ session:URLSession,downloadTask:URLSessionDownloadTask,didWriteData bytesWritten:Int64,totalBytesWritten n:Int64,totalBytesExpectedToWrite total:Int64){
  if max(n,total)>limit {downloadTask.cancel();return}
  if limit>2000000 {report(total>0 ? "Downloading · \(min(100,100*n/total))%" : String(format:"Downloading · %.1f MB",Double(n)/1e6))}
 }
 func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping(URLRequest?)->Void){
  guard let u=request.url,MediaInput.valid(u),host==nil || u.host==host else {completionHandler(nil);return};completionHandler(request)
 }
}

enum MediaInput {
 static func valid(_ u:URL)->Bool {u.scheme?.lowercased()=="https" && u.user==nil && u.password==nil && !(u.host ?? "").isEmpty}
 static func parse(_ raw:String)throws -> (url:URL,id:String?) {
  guard let u=URL(string:raw.trimmingCharacters(in:.whitespacesAndNewlines)),valid(u),let h=u.host?.lowercased() else {throw Problem("Paste an HTTPS video or public X post link.")}
  guard ["x.com","www.x.com","mobile.x.com","twitter.com","mobile.twitter.com","www.twitter.com"].contains(h) else {return (u,nil)}
  let parts=u.path.split(separator:"/")
  guard let i=parts.firstIndex(of:"status"),i+1<parts.count,parts[i+1].count<=20,UInt64(parts[i+1]) != nil else {throw Problem("Copy the link to an X post, not a profile.")}
  return (u,String(parts[i+1]))
 }
 static func copyFile(_ url:URL) async throws ->URL {
  let open=url.startAccessingSecurityScopedResource();defer {if open {url.stopAccessingSecurityScopedResource()}}
  let to=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension)
  var error:NSError?,failure:Error?
  NSFileCoordinator().coordinate(readingItemAt:url,options:[],error:&error){ u in do {try FileManager.default.copyItem(at:u,to:to)}catch {failure=error} }
  if let issue=failure ?? error {try? FileManager.default.removeItem(at:to);throw issue};return to
 }
 static func fetch(_ text:String,report:@escaping @Sendable(String)->Void = {_ in})async throws -> URL {
  let p=try parse(text);var url=p.url
  let cfg=URLSessionConfiguration.ephemeral;cfg.httpCookieStorage=nil;cfg.urlCredentialStorage=nil;cfg.urlCache=nil;cfg.timeoutIntervalForResource=180;cfg.httpAdditionalHeaders=["User-Agent":"MotionMint/1.4"]
  let session=URLSession(configuration:cfg);defer {session.invalidateAndCancel()}
  if let id=p.id {
   report("Finding the public X video…")
   let lookup=URL(string:"https://api.fxtwitter.com/status/"+id)!
   let (file,response)=try await session.download(from:lookup,delegate:Transfer(2000000,lookup.host,report));defer {try? FileManager.default.removeItem(at:file)}
   guard (response as? HTTPURLResponse)?.statusCode==200,let obj=try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as? [String:Any],let tweet=obj["tweet"] as? [String:Any],let media=tweet["media"] as? [String:Any],let videos=media["videos"] as? [[String:Any]],let link=videos.first?["url"] as? String,let video=URL(string:link),valid(video),video.host=="video.twimg.com",video.pathExtension.lowercased()=="mp4" else {throw Problem("No public MP4 available. Try another post or a direct link.")};url=video
  }
  report("Downloading…")
  let (file,response)=try await session.download(from:url,delegate:Transfer(250000000,p.id == nil ? nil : url.host,report));defer {try? FileManager.default.removeItem(at:file)}
  try Task.checkCancellation()
  guard (response as? HTTPURLResponse)?.statusCode==200,let size=try file.resourceValues(forKeys:[.fileSizeKey]).fileSize,size>0,size<=250000000 else {throw Problem("Download failed. Use a public video under 250 MB.")}
  let header=try FileHandle(forReadingFrom:file);defer {try? header.close()}
  let bytes=try header.read(upToCount:12) ?? Data()
  guard bytes.count==12,["ftyp","moov","mdat","wide","free"].contains(String(decoding:bytes[4..<8],as:UTF8.self)) else {throw Problem("That link didn't return an MP4 or MOV video.")}
  let target=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension.lowercased()=="mov" ? "mov":"mp4")
  try FileManager.default.moveItem(at:file,to:target);return target
 }
}
