import SwiftUI
import AVFoundation
struct Downloader:View {
 let tend:Bool
 let complete:(URL,Bool)->Void
 @Environment(\.dismiss) private var dismiss
 @State private var text=""
 @State private var auto=true
 @State private var status=""
 @State private var issue=""
 @State private var job:Task<Void,Never>?
 var body:some View {
 NavigationStack {
 Form {
 Section("Video link") {
 TextField("https://x.com/… or direct video",text:$text,axis:.vertical).lineLimit(1...4).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(job != nil)
 Text("MP4 or MOV up to 250 MB. Public X links send the post ID to FxTwitter and download the first video. Use videos you have permission to save.").font(.footnote).foregroundStyle(.secondary)
 }
 Section {
 Toggle("Convert automatically",isOn:$auto).disabled(job != nil)
 Text(auto ? (tend ? "Converts the first 10 seconds or less, then opens Share → Save to Files." : "Converts with the current Live Photo settings and saves to Photos.") : "Open the editor after download to trim before converting.").font(.footnote)
 }
 if job != nil {HStack {ProgressView(); Text(status)}} else {
 if !issue.isEmpty {Text(issue).foregroundStyle(.orange)}
 Button(auto ? "Download & Convert" : "Download & Edit"){start()}.disabled(text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
 }
 }.navigationTitle("From URL").navigationBarTitleDisplayMode(.inline).toolbar {ToolbarItem(placement:.cancellationAction){Button("Cancel"){job?.cancel();dismiss()}}}
 }.interactiveDismissDisabled(job != nil)
 }
 @MainActor func start(){
 issue="";status="Connecting…"
 job=Task {
 var pending:URL?
 defer {if let pending {try? FileManager.default.removeItem(at:pending)};job=nil}
 do {
 let url=try await MediaInput.fetch(text){s in Task {@MainActor in status=s}}
 pending=url;try Task.checkCancellation();let asset=AVURLAsset(url:url)
 guard try await asset.load(.isPlayable),try await !asset.loadTracks(withMediaType:.video).isEmpty else {throw Problem("This is not a playable video.")}
 try Task.checkCancellation();pending=nil;complete(url,auto);dismiss()
 } catch {if !Task.isCancelled {issue=(error as? URLError)?.code == .cancelled ? "Download stopped. Check the 250 MB limit." : error.localizedDescription}}
 }
 }
}
