import SwiftUI
import AVFoundation
import Photos

private struct BatchShare:UIViewControllerRepresentable {
 let files:[URL]
 func makeUIViewController(context:Context)->UIActivityViewController {UIActivityViewController(activityItems:files,applicationActivities:nil)}
 func updateUIViewController(_ controller:UIActivityViewController,context:Context){}
}
struct Downloader:View {
 let tend:Bool,wall:Bool,span:Int,audio:Bool
 let complete:(URL,Bool)->Void
 @Environment(\.dismiss) private var dismiss
 @State private var text=""
 @State private var auto=true
 @State private var status=""
 @State private var issue=""
 @State private var job:Task<Void,Never>?
 @State private var items=[MediaInput.Video]()
 @State private var selected=Set<Int>()
 @State private var saved=Set<Int>()
 @State private var results=[URL]()
 @State private var converted=0
 @State private var share=false
 @State private var finished=false
 @State private var current=0
 @State private var folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
 private let mint=Color(red:0.43,green:0.98,blue:0.79)
 var chosen:[MediaInput.Video] {items.filter{selected.contains($0.id)}}
 var body:some View {
  NavigationStack {
   ScrollView {
    VStack(alignment:.leading,spacing:16){
     if items.isEmpty {
      TextField("Public X post or direct video URL",text:$text,axis:.vertical).lineLimit(1...4).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().padding().background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:16))
      Text("Public X links send the post ID to FxTwitter. Direct HTTPS MP4 or MOV links are also supported. Only save videos you have permission to use.").font(.footnote).foregroundStyle(.secondary)
     } else if let first=items.first {
      if first.fromX {
       Text("@"+first.author).font(.headline)
       Text(first.caption).lineLimit(4).font(.subheadline)
      }
      HStack {Text("\(selected.count) of \(items.count) selected");Spacer();Button(selected.count == items.count ? "Clear" : "Select all"){selected=selected.count == items.count ? [] : Set(items.map(\.id))}}.font(.subheadline).disabled(finished)
      LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10){ForEach(items){item in card(item)}}.disabled(finished)
      if !finished {
       if selected.count==1 {Toggle("Convert automatically",isOn:$auto)}
       Text("Each original is saved to Photos first. " + (selected.count==1 && !auto ? "Then trim it in the editor." : (tend ? "Export up to 10 seconds per .tendies file." : "Save each converted Live Photo separately."))).font(.footnote).foregroundStyle(.secondary)
       Text("Best MP4 available · 250 MB limit per video").font(.caption).foregroundStyle(.secondary)
      }
     }
    }.padding().disabled(job != nil)
   }.safeAreaInset(edge:.bottom){controls}
   .navigationTitle("From URL").navigationBarTitleDisplayMode(.inline).toolbar {ToolbarItem(placement:.cancellationAction){Button(job != nil ? "Stop" : finished ? "Done" : "Cancel"){if let job {job.cancel()} else {dismiss()}}}}
  }.tint(mint).interactiveDismissDisabled(job != nil || !results.isEmpty)
  .sheet(isPresented:$share){BatchShare(files:results)}
 }
 var controls:some View {
  VStack(spacing:10){
   if !issue.isEmpty {Text(issue).font(.footnote).foregroundStyle(.orange).lineLimit(5)}
   if job != nil {HStack{ProgressView();Text(status)}.frame(maxWidth:.infinity)}
   else if finished {
    Text("\(saved.count) saved to Photos · \(converted) converted").font(.subheadline)
    if !results.isEmpty {Button("Share / Save to Files"){share=true}.buttonStyle(.borderedProminent).foregroundStyle(.black)}
   } else {
    Button {start()} label:{Text(action).bold().frame(maxWidth:.infinity).padding(.vertical,8)}.buttonStyle(.borderedProminent).foregroundStyle(.black).disabled(items.isEmpty ? text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty : selected.isEmpty)
    if !items.isEmpty {Button("Change link"){items=[];selected=[];issue=""}}
   }
  }.padding().frame(maxWidth:.infinity).background(.ultraThinMaterial)
 }
 var action:String {
  if items.isEmpty {return "Find videos"}
  if selected.count==1 && !auto {return "Save & Edit"}
  return "Save & Convert \(selected.count) → " + (tend ? ".tendies" : "Live Photo")
 }
 func card(_ v:MediaInput.Video)->some View {
  let on=selected.contains(v.id)
  return Button {if on {selected.remove(v.id)} else {selected.insert(v.id)}} label:{
   Color.black.aspectRatio(0.8,contentMode:.fit).overlay {
    AsyncImage(url:v.thumbnail){phase in
     if let image=phase.image {image.resizable().scaledToFit()} else {Label("Video \(v.number)",systemImage:"film").foregroundStyle(.white)}
    }
   }.overlay(alignment:.topTrailing){Image(systemName:on ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(on ? mint : .white).background(.black,in:Circle()).padding(8)}
    .overlay(alignment:.bottomLeading){Label("\(v.number) · \(v.details)",systemImage:saved.contains(v.id) ? "checkmark":"play.fill").font(.caption.bold()).foregroundStyle(.white).padding(6).background(.black.opacity(0.7),in:Capsule()).padding(6)}
    .clipShape(RoundedRectangle(cornerRadius:14)).overlay(RoundedRectangle(cornerRadius:14).stroke(on ? mint : .gray,lineWidth:on ? 2 : 1))
  }.buttonStyle(.plain).accessibilityLabel("Video \(v.number), \(v.details)").accessibilityValue(on ? "Selected":"Not selected")
 }
 @MainActor func start(){
  issue="";status="Looking up videos…"
  job=Task {
   defer {job=nil}
   do {
    if items.isEmpty {
     let list=try await MediaInput.options(text);try Task.checkCancellation();items=list;selected=Set(list.map(\.id));return
    }
    let batch=chosen
    let permission=await PHPhotoLibrary.requestAuthorization(for:.addOnly)
    guard permission == .authorized || permission == .limited else {throw Problem("Allow MotionMint to add videos to Photos in Settings.")}
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    for (i,item) in batch.enumerated(){
     if Task.isCancelled {break}
     current=item.id;let step="\(i+1)/\(batch.count) · "
     do {
      try await process(item,step:step,manual:batch.count==1 && !auto)
      if batch.count==1 && !auto && issue.isEmpty && !Task.isCancelled {return}
     } catch {if !Task.isCancelled {issue += "Video \(item.number): \(error.localizedDescription)\n"}}
    }
    if Task.isCancelled {issue="Stopped. Videos already saved remain in Photos."}
    finished = !saved.isEmpty
    if !results.isEmpty && !Task.isCancelled {share=true}
   } catch {if !Task.isCancelled {issue=error.localizedDescription}}
  }
 }
 @MainActor func process(_ item:MediaInput.Video,step:String,manual:Bool) async throws {
  try Task.checkCancellation();status=step+"Downloading…"
  let url=try await MediaInput.download(item){s in Task {@MainActor in if current==item.id {status=step+s}}}
  var keep=false;defer {if !keep {try? FileManager.default.removeItem(at:url)}}
  current=0;let asset=AVURLAsset(url:url);let duration=try await asset.load(.duration).seconds
  guard duration.isFinite,duration>0,try await asset.load(.isPlayable),try await !asset.loadTracks(withMediaType:.video).isEmpty else {throw Problem("Not a playable video.")}
  try Task.checkCancellation();status=step+"Saving original to Photos…"
  try await PHPhotoLibrary.shared().performChanges {
   PHAssetCreationRequest.forAsset().addResource(with:.video,fileURL:url,options:nil)
  }
  saved.insert(item.id);try Task.checkCancellation()
  guard duration>=0.5 else {throw Problem("Saved, but too short to convert.")}
  if manual {keep=true;complete(url,false);dismiss();return}
  status=step+"Converting…"
  if tend {
   let file=try await Tendies.export(url,folder:folder,start:0,length:min(10,duration));results.append(file)
  } else {
   let sub=folder.appendingPathComponent(UUID().uuidString);try FileManager.default.createDirectory(at:sub,withIntermediateDirectories:true);defer {try? FileManager.default.removeItem(at:sub)}
   let length=min(3,duration),sound=try await !asset.loadTracks(withMediaType:.audio).isEmpty
   let (photo,movie) = wall && duration>=2 ? try await Wall.make(url,sub,start:0,length:2,span:span) : try await Mint.convert(url,sub,start:0,length:length,key:length/2,sound:sound && audio)
   try Task.checkCancellation()
   try await PHPhotoLibrary.shared().performChanges {
    let request=PHAssetCreationRequest.forAsset();request.addResource(with:.photo,fileURL:photo,options:nil);request.addResource(with:.pairedVideo,fileURL:movie,options:nil)
   }
  }
  converted += 1
 }
}
