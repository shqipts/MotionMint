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
 struct Video:Identifiable,Sendable {
  let number:Int, url:URL, thumbnail:URL?, details:String, author:String, caption:String, fromX:Bool
  var id:Int {number}
 }
 static func session()->URLSession {
  let cfg=URLSessionConfiguration.ephemeral;cfg.httpCookieStorage=nil;cfg.urlCredentialStorage=nil;cfg.urlCache=nil;cfg.timeoutIntervalForResource=180;cfg.httpAdditionalHeaders=["User-Agent":"MotionMint/1.5"]
  return URLSession(configuration:cfg)
 }
 static func options(_ text:String) async throws -> [Video] {
  let p=try parse(text)
  guard let id=p.id else {return [Video(number:1,url:p.url,thumbnail:nil,details:"Direct video",author:"",caption:"",fromX:false)]}
  let client=session();defer {client.invalidateAndCancel()}
  let lookup=URL(string:"https://api.fxtwitter.com/status/"+id)!
  let (file,response)=try await client.download(from:lookup,delegate:Transfer(2000000,lookup.host,{_ in}));defer {try? FileManager.default.removeItem(at:file)}
  let failed=Problem("No public MP4 available. Try another post or a direct link.")
  guard (response as? HTTPURLResponse)?.statusCode==200,let obj=try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as? [String:Any],let tweet=obj["tweet"] as? [String:Any],let media=tweet["media"] as? [String:Any],let videos=media["videos"] as? [[String:Any]] else {throw failed}
  let author=(tweet["author"] as? [String:Any])?["screen_name"] as? String ?? "X"
  let caption=tweet["text"] as? String ?? ""
  var results=[Video]()
  for (i,v) in videos.enumerated() {
   let variants=(v["variants"] as? [[String:Any]] ?? []).sorted {($0["bitrate"] as? Int ?? 0)>($1["bitrate"] as? Int ?? 0)}
   let links=variants.compactMap{$0["url"] as? String} + [v["url"] as? String ?? ""]
   guard let video=links.compactMap({URL(string:$0)}).first(where:{valid($0) && $0.host=="video.twimg.com" && $0.pathExtension.lowercased()=="mp4"}) else {continue}
   var thumb:URL?
   if let raw=v["thumbnail_url"] as? String,let u=URL(string:raw),valid(u),u.host=="pbs.twimg.com" {thumb=u}
   let seconds=Int(min(86400,max(0,(v["duration"] as? Double ?? 0).rounded())))
   let label=seconds>0 ? String(format:"%d:%02d",seconds/60,seconds%60) : "MP4"
   results.append(Video(number:i+1,url:video,thumbnail:thumb,details:label,author:author,caption:caption,fromX:true))
  }
  guard !results.isEmpty else {throw failed};return results
 }
 static func download(_ choice:Video,report:@escaping @Sendable(String)->Void = {_ in})async throws -> URL {
  let url=choice.url,session=session();defer {session.invalidateAndCancel()}
  report("Downloading…")
  let (file,response)=try await session.download(from:url,delegate:Transfer(250000000,choice.fromX ? url.host : nil,report));defer {try? FileManager.default.removeItem(at:file)}
  try Task.checkCancellation()
  guard (response as? HTTPURLResponse)?.statusCode==200,let size=try file.resourceValues(forKeys:[.fileSizeKey]).fileSize,size>0,size<=250000000 else {throw Problem("Download failed. Use a public video under 250 MB.")}
  let header=try FileHandle(forReadingFrom:file);defer {try? header.close()}
  let bytes=try header.read(upToCount:12) ?? Data()
  guard bytes.count==12,["ftyp","moov","mdat","wide","free"].contains(String(decoding:bytes[4..<8],as:UTF8.self)) else {throw Problem("That link didn't return an MP4 or MOV video.")}
  let target=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension.lowercased()=="mov" ? "mov":"mp4")
  try FileManager.default.moveItem(at:file,to:target);return target
 }
}
