import AVFoundation
import ImageIO
import UniformTypeIdentifiers

struct Problem: LocalizedError {
    let errorDescription:String?
    init(_ text:String) { errorDescription = text }
}
func time(_ seconds:Double) -> CMTime { CMTime(seconds:seconds,preferredTimescale:600) }

enum Mint {
    static func convert(_ url:URL,_ folder:URL,start:Double,length:Double,key:Double,sound:Bool) async throws -> (URL,URL) {
        let source = AVURLAsset(url:url)
        let clip = folder.appendingPathComponent("trim.mov")
        let photo = folder.appendingPathComponent("mint.jpg")
        let movie = folder.appendingPathComponent("mint.mov")
        let id = UUID().uuidString
        let failed = Problem("Could not convert this clip. Try another video or a shorter selection.")
        guard start >= 0, length >= 0.5, length <= 3, key >= 0, key < length,
              let session = AVAssetExportSession(asset:source,presetName:AVAssetExportPreset1920x1080) else { throw failed }
        session.timeRange = CMTimeRange(start:time(start),duration:time(length))
        session.outputURL = clip; session.outputFileType = .mov
        await session.export()
        guard session.status == .completed else { throw session.error ?? failed }
        let asset = AVURLAsset(url:clip)
        let generator = AVAssetImageGenerator(asset:asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        let (image,actual) = try await generator.image(at:time(key))
        guard let dest = CGImageDestinationCreateWithURL(photo as CFURL, UTType.jpeg.identifier as CFString,1,nil) else {throw failed}
        CGImageDestinationAddImage(dest,image,[kCGImagePropertyMakerAppleDictionary as String:["17":id],kCGImageDestinationLossyCompressionQuality as String:0.95] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {throw failed}
        let reader = try AVAssetReader(asset:asset)
        let writer = try AVAssetWriter(outputURL:movie,fileType:.mov)
        let tag = AVMutableMetadataItem();tag.identifier = .quickTimeMetadataContentIdentifier
        tag.value = id as NSString; tag.dataType = kCMMetadataBaseDataType_UTF8 as String
        writer.metadata = [tag]
        var streams:[(AVAssetReaderTrackOutput,AVAssetWriterInput)] = []
        for kind in (sound ? [AVMediaType.video,.audio] : [.video]) {
            guard let track = try await asset.loadTracks(withMediaType:kind).first else {
                if kind == .video { throw failed }; continue
            }
            guard let format = try await track.load(.formatDescriptions).first else {throw failed}
            let input = AVAssetWriterInput(mediaType:kind,outputSettings:nil,sourceFormatHint:format)
            if kind == .video { input.transform = try await track.load(.preferredTransform) }
            let output = AVAssetReaderTrackOutput(track:track,outputSettings:nil)
            guard reader.canAdd(output),writer.canAdd(input) else {throw failed}
            reader.add(output); writer.add(input); streams.append((output,input))
        }
        let marker = "mdta/com.apple.quicktime.still-image-time"
        let spec = [kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as String:marker,kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as String:kCMMetadataBaseDataType_SInt8 as String]
        var hint:CMFormatDescription?
        guard CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator:kCFAllocatorDefault,metadataType:kCMMetadataFormatType_Boxed,metadataSpecifications:[spec] as CFArray,formatDescriptionOut:&hint) == 0 else {throw failed}
        let meta = AVAssetWriterInput(mediaType:.metadata,outputSettings:nil,sourceFormatHint:hint)
        let adaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput:meta)
        guard writer.canAdd(meta) else {throw failed};writer.add(meta)
        guard writer.startWriting(), reader.startReading() else {throw writer.error ?? reader.error ?? failed}
        writer.startSession(atSourceTime:.zero)
        let still = AVMutableMetadataItem();still.identifier = AVMetadataIdentifier(rawValue:marker)
        still.dataType = kCMMetadataBaseDataType_SInt8 as String;still.value = NSNumber(value:Int8(0))
        let range = CMTimeRange(start:CMTimeMaximum(actual,.zero),duration:CMTime(value:1,timescale:30))
        guard adaptor.append(AVTimedMetadataGroup(items:[still],timeRange:range)) else {throw writer.error ?? failed}
        meta.markAsFinished()
        var deadline = Date().addingTimeInterval(30)
        while !streams.isEmpty {
            try Task.checkCancellation()
            guard writer.status == .writing,reader.status != .failed,Date() < deadline else {throw writer.error ?? reader.error ?? failed}
            var progressed = false
            for i in streams.indices.reversed() {
                let (out,input) = streams[i]
                guard input.isReadyForMoreMediaData else {continue}
                progressed = true
                if let sample = out.copyNextSampleBuffer() {
                    guard input.append(sample) else {throw writer.error ?? failed}
                } else {input.markAsFinished();streams.remove(at:i)}
            }
            if progressed {deadline = Date().addingTimeInterval(30)} else {try await Task.sleep(nanoseconds:2_000_000)}
        }
        guard reader.status == .completed else {throw reader.error ?? failed}
        await writer.finishWriting()
        guard writer.status == .completed else {throw writer.error ?? failed}
        return (photo,movie)
    }
}
