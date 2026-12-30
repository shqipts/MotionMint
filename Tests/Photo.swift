import Photos
import AppKit
let folder = URL(fileURLWithPath:CommandLine.arguments[1])
let pair = ["mint.jpg","mint.mov"].map{folder.appendingPathComponent($0)}
PHLivePhoto.request(withResourceFileURLs:pair,placeholderImage:nil,targetSize:CGSize(width:480,height:640),contentMode:.aspectFit) { photo,info in
 if info[PHLivePhotoInfoIsDegradedKey] as? Bool == true {return}
 print("Live Photo decoded", photo != nil, photo?.size as Any, info[PHLivePhotoInfoErrorKey] as Any);exit(photo == nil ? 1:0)
}
DispatchQueue.main.asyncAfter(deadline:.now()+20){exit(2)}
RunLoop.main.run()
