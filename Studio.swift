import SwiftUI
import PhotosUI
import AVKit
import UniformTypeIdentifiers

struct Clip: Transferable {
    let url:URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType:.movie) { file in
            let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(file.file.pathExtension.isEmpty ? "mov" : file.file.pathExtension)
            try FileManager.default.copyItem(at:file.file,to:target)
            return Clip(url:target)
        }
    }
}
@main struct MotionMint:App {
    var body: some Scene { WindowGroup { Studio().preferredColorScheme(.dark) } }
}
struct Exported:Identifiable { let id=UUID();let url:URL }
struct ShareFile:UIViewControllerRepresentable {
 let file:URL
 func makeUIViewController(context:Context)->UIActivityViewController {
  UIActivityViewController(activityItems:[file],applicationActivities:nil)
 }
 func updateUIViewController(_ controller:UIActivityViewController,context:Context){}
}
struct Studio:View {
    @State private var photos=false
    @State private var files=false
    @State private var download=false
    @State private var received:(URL,Bool)?
    @State private var tend = false
    @State private var exported:Exported?
    @State private var work:URL?
    @State private var picked:PhotosPickerItem?
    @State private var source:URL?
    @State private var player = AVPlayer()
    @State private var duration = 0.0
    @State private var start = 0.0
    @State private var length = 3.0
    @State private var key = 1.5
    @State private var audio = true
    @State private var hasAudio = false
    @State private var busy = ""
    @State private var message = ""
    @State private var saved = false
    @State private var wall = true
    @State private var span = 90
    let accent = Color(red:0.43,green:0.98,blue:0.79)
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.04,green:0.19,blue:0.21),Color(white:0.045),.black],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
            ScrollView {
                VStack(spacing:20) {
                    HStack {
                        Image(systemName:"livephoto").foregroundColor(accent)
                        Text("MotionMint").font(.title2.bold())
                        Spacer()
                        if source != nil { picker }
                    }.padding(.top,12)
                    Picker("Convert video to",selection:$tend) {
                        Text("Live Photo").tag(false); Text(".tendies file").tag(true)
                    }.pickerStyle(.segmented).onChange(of:tend) { _ in if source != nil {configure()} }
                    if source == nil {
                        VStack(spacing:18) {
                            Image(systemName:"livephoto.play").font(.system(size:86,weight:.light)).foregroundStyle(accent).padding(40).background(accent.opacity(0.06),in:Circle()).padding(.top,50)
                            Text("Pick a moment.").font(.largeTitle.bold())
                            Text(tend ? "Create a looping wallpaper file to share or save in Files." : "Make a Lock Screen wallpaper or a regular Live Photo.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                            picker.padding(.top)
                        }.padding(.horizontal,8)
                    } else { editor }
                    Label("Processed on this iPhone",systemImage:"lock.fill").font(.footnote).foregroundStyle(.secondary)
                }.padding(20).frame(maxWidth:580)
            }.disabled(!busy.isEmpty)
            if !busy.isEmpty { Color.black.opacity(0.56).ignoresSafeArea(); ProgressView(busy).padding(30).background(.regularMaterial,in:RoundedRectangle(cornerRadius:20)) }
        }.tint(accent)
        .sheet(item:$exported,onDismiss:{if let work {try? FileManager.default.removeItem(at:work)};work=nil}) { item in ShareFile(file:item.url) }
        .photosPicker(isPresented:$photos,selection:$picked,matching:.videos,preferredItemEncoding:.current)
        .fileImporter(isPresented:$files,allowedContentTypes:[.movie]) { result in
            switch result {
            case .success(let url): Task {await load(nil,file:url)}
            case .failure(let error): saved=false;message=error.localizedDescription
            }
        }
        .sheet(isPresented:$download,onDismiss:{
            if let (url,auto)=received {received=nil;Task {await load(nil,local:url,auto:auto)}}
        }) { Downloader(tend:tend,wall:wall,span:span,audio:audio){url,auto in received=(url,auto)} }
        .onChange(of:picked) { item in if let item { Task { await load(item) } } }
        .alert(saved ? "Saved to Photos" : "MotionMint",isPresented:Binding(get:{!message.isEmpty},set:{if !$0 {message = ""}})) {Button("OK") {message = ""}} message:{Text(message)}
    }
    var picker:some View {
        Menu {
            Button {photos=true} label:{Label("Photo Library",systemImage:"photo.on.rectangle")}
            Button {files=true} label:{Label("Files",systemImage:"folder")}
            Button {player.pause();download=true} label:{Label("From URL",systemImage:"link")}
        } label: {
            Label(source == nil ? "Choose a video" : "Change",systemImage:"photo.on.rectangle").font(.headline).padding(.horizontal,16).padding(.vertical,12).background(accent,in:Capsule()).foregroundStyle(.black)
        }
    }
    var editor:some View {
        VStack(spacing:16) {
            VideoPlayer(player:player).frame(height:280).background(.black).clipShape(RoundedRectangle(cornerRadius:20))
            Button {player.currentItem?.forwardPlaybackEndTime = time(start+length);player.seek(to:time(start),toleranceBefore:.zero,toleranceAfter:.zero);player.play()} label:{Label("Preview source",systemImage:"play.fill")}
            VStack(spacing:10) {
                control("Start",$start,max(0,duration-length))
                if tend {
                    control("Length",$length,min(10,duration),low:0.5)
                    Text("Silent loop • Up to 10 seconds. Choose Save to Files in the share sheet.").font(.footnote)
                } else {
                Toggle("Lock Screen wallpaper",isOn:$wall).disabled(duration < 2).onChange(of:wall) { on in guard !tend else {return};length = on ? 2 : min(duration,3);start = min(start,duration-length);key = on ? 0 : length/2;player.isMuted = tend || on || !audio;showKey() }
                if wall {
                    Picker("Wake timing",selection:$span) { Text("Extended").tag(90);Text("Quick").tag(25);Text("Classic").tag(0) }.pickerStyle(.segmented).onChange(of:span) { _ in length = 2;start = min(start,duration-length);showKey() }
                    if span != 0 {control("Source length",$length,min(4,duration),low:0.5)}
                    Text(span == 0 ? "Original two-second export" : (span == 90 ? "Motion ends at 1.5 s. If iOS cuts it short, try Quick." : "Fits the action into 0.42 s. The last frame becomes the cover.")).font(.footnote)
                } else {
                if duration < 2 {Text("Wallpaper needs at least 2 seconds.")}
                control("Length",$length,min(3,duration),low:0.5)
                control("Key photo",$key,max(0,length-0.06))
                if hasAudio {Toggle("Keep sound",isOn:$audio).onChange(of:audio){ player.isMuted = !$0 }} } }
            }.padding().background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:20))
            Button {Task {await save()}} label:{Label(tend ? "Export .tendies" : (wall ? "Save Wallpaper" : "Save Live Photo"),systemImage:tend ? "square.and.arrow.up" : "livephoto").font(.headline).foregroundStyle(.black).frame(maxWidth:.infinity).padding().background(accent,in:Capsule())}
        }
    }
    func control(_ title:String,_ value:Binding<Double>,_ high:Double,low:Double = 0) -> some View {
        VStack(spacing:2) {
            HStack {Text(title);Spacer();Text(String(format:"%.2f s",value.wrappedValue)).monospacedDigit().foregroundStyle(accent)}
            if high > low { Slider(value:Binding(get:{min(high,value.wrappedValue)},set:{ v in
                value.wrappedValue = v;start = min(start,max(0,duration-length));key = min(key,length-0.06);showKey()
            }),in:low...high).accessibilityLabel(title) }
        }
    }
    func showKey() {
        player.pause();player.currentItem?.forwardPlaybackEndTime = .invalid
        player.seek(to:time(start+(tend ? 0 : wall && span != 0 ? length-0.05 : key)),toleranceBefore:.zero,toleranceAfter:.zero)
    }
    func configure() {
        length = tend ? min(10,duration) : (wall ? 2 : min(duration,3))
        start = min(start,max(0,duration-length));key = wall ? 0 : length/2
        player.isMuted = tend || wall || !audio;showKey()
    }
    @MainActor func load(_ item:PhotosPickerItem?,file:URL?=nil,local:URL?=nil,auto:Bool=false) async {
        guard busy.isEmpty else {return};busy = "Opening video…";player.pause();saved = false
        defer {busy = "";picked = nil}
        var pending:URL?
        do {
            let clip:Clip
            if let local {clip=Clip(url:local)}
            else if let file {clip=Clip(url:try await MediaInput.copyFile(file))}
            else if let item,let selected=try await item.loadTransferable(type:Clip.self){clip=selected}
            else {throw Problem("Choose a video available in Photos.")}
            pending = clip.url
            let asset = AVURLAsset(url:clip.url)
            let seconds = try await asset.load(.duration).seconds
            guard seconds.isFinite,seconds >= 0.5,try await !asset.loadTracks(withMediaType:.video).isEmpty else {throw Problem("Choose a video at least half a second long.")}
            hasAudio = try await !asset.loadTracks(withMediaType:.audio).isEmpty
            let old = source;source = clip.url;duration = seconds;start = 0;if seconds < 2 {wall=false}
            player.replaceCurrentItem(with:AVPlayerItem(asset:asset));configure()
            if let old {try? FileManager.default.removeItem(at:old)}
            if auto {busy="";await save()}
        } catch { if let pending {try? FileManager.default.removeItem(at:pending)};message = error.localizedDescription }
    }
    @MainActor func save() async {
        guard let source,busy.isEmpty else {return};showKey();saved = false;busy = "Making Live Photo…"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {busy = "";if work != folder {try? FileManager.default.removeItem(at:folder)}}
        do {
            if tend {
                busy = "Creating .tendies…"
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                let file = try await Tendies.export(source,folder:folder,start:start,length:length)
                work = folder;exported = Exported(url:file);return
            }
            let permission = await PHPhotoLibrary.requestAuthorization(for:.addOnly)
            guard permission == .authorized || permission == .limited else {throw Problem("Allow MotionMint to add photos in Settings, then try again.")}
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let (image,movie) = wall ? try await Wall.make(source,folder,start:start,length:length,span:span) : try await Mint.convert(source,folder,start:start,length:length,key:key,sound:audio && hasAudio)
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with:.photo,fileURL:image,options:nil)
                request.addResource(with:.pairedVideo,fileURL:movie,options:nil)
            }
            saved = true;message = wall ? "Choose the new Live Photo in Settings → Wallpaper → Add New Wallpaper. Check the play button before adding." : "Touch and hold your new Live Photo in Photos to play it."
        } catch {message = error.localizedDescription}
    }
}
