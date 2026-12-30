# MotionMint

Convert video on iPhone to a Live Photo or a looping `.tendies` wallpaper file. Choose a clip, trim it and preview the source. Save Live Photos to Photos, or use the share sheet to save a silent `.tendies` file to Files (up to 10 seconds). The app does not install wallpaper packages. Lock Screen motion depends on iOS.

## Getting started with 1.5

The release IPA is unsigned. Sign it with your own credentials before installing on an iPhone running iOS 16 or later.

1. Select **Live Photo** or **.tendies file** before importing.
2. Tap **Choose a video** (or **Change**). Pick **Photo Library**, **Files**, or **From URL**.
3. Paste a direct HTTPS MP4/MOV or public X post link and tap **Find videos**. All available videos are selected by default. Tap thumbnails to change the selection, then **Save & Convert**. Each downloaded original is saved to Photos before conversion, even for `.tendies`. Stopping does not remove saved originals. For manual trimming, select just one video, turn off **Convert automatically**, and tap **Save & Edit**.
4. For local clips or manual editing, set the start and length, preview the source, then tap the save or export button.

### Outputs

- **Live Photo:** Allow adding to Photos. Turn off Lock Screen wallpaper for a regular Live Photo (0.5–3 seconds) with a selectable key photo and optional sound.
- **Lock Screen wallpaper:** Use a source at least two seconds long. Automatic Live Photo conversion falls back to a regular Live Photo for shorter clips. Try Extended, Quick or Classic. The preview shows the source, not the iPhone's wake animation. Select the saved photo in Wallpaper settings.
- **.tendies:** Creates a silent loop. Automatic conversion uses the first 10 seconds or the entire clip if shorter. Choose **Save to Files** in the share sheet. A compatible viewer is required.

### Privacy and troubleshooting

Conversion runs on the device. For X links, MotionMint sends the post ID to FxTwitter, loads thumbnails from pbs.twimg.com and downloads selected videos from video.twimg.com. It does not sign in to X. Private or unavailable posts may fail. Only download media you have permission to use.

Downloads are limited to 250 MB. Use an actual video URL, not a webpage or streaming playlist. If a link fails, try a local copy through Files. Clips must be playable and at least half a second long.

## Build

Open `MotionMint.xcodeproj` in Xcode and choose the MotionMint scheme. Deployment target: iOS 16.0. Select your own signing team to run on a device. No signing material is included.

Unsigned Release build from the repository root:

```bash
set -e
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
out=$(mktemp -d)
xcodebuild -project MotionMint.xcodeproj -scheme MotionMint -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$out/DD" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir "$out/Payload"
ditto "$out/DD/Build/Products/Release-iphoneos/MotionMint.app" "$out/Payload/MotionMint.app"
(cd "$out" && ditto -c -k --norsrc --keepParent Payload MotionMint-unsigned.ipa)
printf '%s\n' "$out/MotionMint-unsigned.ipa"
```

Standalone conversion checks are in `Tests/`. Supply your own test media. `Project.rb` is an optional project generator requiring Ruby xcodeproj. Wallpaper metadata adapted from pudding0503/live-photo-batch; see `Credits.txt`.
