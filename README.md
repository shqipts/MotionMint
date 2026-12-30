# MotionMint

Convert video on iPhone to a Live Photo or a looping `.tendies` wallpaper file. Choose a clip, trim it and preview the source. Save Live Photos to Photos, or use the share sheet to save a silent `.tendies` file to Files (up to 10 seconds). The app does not install wallpaper packages. Lock Screen motion depends on iOS.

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
