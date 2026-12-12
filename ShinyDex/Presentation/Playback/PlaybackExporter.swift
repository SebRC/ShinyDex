import AVFoundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

protocol RecordablePlayback: UIView {
    var recordingDuration: CFTimeInterval { get }
    func prepareForRecording()
    func render(at time: CFTimeInterval, in context: CGContext)
}

final class PlaybackExporter {
    enum Format {
        case video
        case gif

        var title: String {
            switch self {
            case .video: return "video"
            case .gif: return "GIF"
            }
        }

        fileprivate var framesPerSecond: Int32 {
            switch self {
            case .video: return 30
            case .gif: return 15
            }
        }

        fileprivate var renderScale: CGFloat {
            switch self {
            case .video: return 2
            case .gif: return 1
            }
        }

        fileprivate var fileExtension: String {
            switch self {
            case .video: return "mp4"
            case .gif: return "gif"
            }
        }
    }

    fileprivate static let framesPerBatch = 4

    fileprivate let scene: RecordablePlayback
    fileprivate let format: Format
    fileprivate let pixelSize: CGSize
    fileprivate let frameCount: Int
    fileprivate let outputURL: URL
    fileprivate let onProgress: (Double) -> Void
    fileprivate let onFinish: (URL?) -> Void
    fileprivate var writer: AVAssetWriter?
    fileprivate var writerInput: AVAssetWriterInput?
    fileprivate var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    fileprivate var gifDestination: CGImageDestination?
    fileprivate var nextFrame = 0

    init(scene: RecordablePlayback, format: Format, fileName: String, onProgress: @escaping (Double) -> Void, onFinish: @escaping (URL?) -> Void) {
        self.scene = scene
        self.format = format
        self.onProgress = onProgress
        self.onFinish = onFinish
        let scale = format.renderScale
        pixelSize = CGSize(width: (scene.bounds.width * scale / 2).rounded() * 2, height: (scene.bounds.height * scale / 2).rounded() * 2)
        frameCount = Int((scene.recordingDuration * Double(format.framesPerSecond)).rounded(.up))
        let safeName = fileName.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeName.isEmpty ? "journey" : safeName).\(format.fileExtension)")
    }

    func start() {
        try? FileManager.default.removeItem(at: outputURL)
        scene.prepareForRecording()
        let isReady: Bool
        switch format {
        case .video: isReady = startVideo()
        case .gif: isReady = startGIF()
        }
        guard isReady else {
            onFinish(nil)
            return
        }
        renderNextBatch()
    }

    // MARK: Rendering

    fileprivate func renderNextBatch() {
        var rendered = 0
        while rendered < PlaybackExporter.framesPerBatch && nextFrame < frameCount {
            if format == .video && writerInput?.isReadyForMoreMediaData != true {
                break
            }
            guard renderFrame(nextFrame) else {
                fail()
                return
            }
            nextFrame += 1
            rendered += 1
        }
        onProgress(Double(nextFrame) / Double(max(frameCount, 1)))
        guard nextFrame >= frameCount else {
            DispatchQueue.main.async { [self] in renderNextBatch() }
            return
        }
        finish()
    }

    fileprivate func renderFrame(_ index: Int) -> Bool {
        let time = Double(index) / Double(format.framesPerSecond)
        switch format {
        case .video: return appendVideoFrame(at: time, index: index)
        case .gif: return addGIFFrame(at: time)
        }
    }

    fileprivate func draw(at time: CFTimeInterval, in context: CGContext, flipping: Bool) {
        context.setFillColor(Color.background.cgColor)
        context.fill(CGRect(origin: .zero, size: pixelSize))
        if flipping {
            context.translateBy(x: 0, y: pixelSize.height)
            context.scaleBy(x: 1, y: -1)
        }
        context.scaleBy(x: pixelSize.width / scene.bounds.width, y: pixelSize.height / scene.bounds.height)
        scene.render(at: time, in: context)
    }

    // MARK: Video

    fileprivate func startVideo() -> Bool {
        guard let writer = try? AVAssetWriter(outputURL: outputURL, fileType: .mp4) else { return false }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(pixelSize.width),
            AVVideoHeightKey: Int(pixelSize.height)
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(pixelSize.width),
            kCVPixelBufferHeightKey as String: Int(pixelSize.height)
        ])
        guard writer.canAdd(input) else { return false }
        writer.add(input)
        guard writer.startWriting() else { return false }
        writer.startSession(atSourceTime: .zero)
        self.writer = writer
        writerInput = input
        self.adaptor = adaptor
        return true
    }

    fileprivate func appendVideoFrame(at time: CFTimeInterval, index: Int) -> Bool {
        guard let adaptor = adaptor, let pool = adaptor.pixelBufferPool else { return false }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        guard let pixelBuffer = buffer else { return false }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(pixelBuffer), width: Int(pixelSize.width), height: Int(pixelSize.height), bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer), space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return false }
        draw(at: time, in: context, flipping: true)
        return adaptor.append(pixelBuffer, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: format.framesPerSecond))
    }

    // MARK: GIF

    fileprivate func startGIF() -> Bool {
        guard let destination = CGImageDestinationCreateWithURL(outputURL as CFURL, UTType.gif.identifier as CFString, frameCount, nil) else { return false }
        CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        gifDestination = destination
        return true
    }

    fileprivate func addGIFFrame(at time: CFTimeInterval) -> Bool {
        guard let destination = gifDestination,
              let context = CGContext(data: nil, width: Int(pixelSize.width), height: Int(pixelSize.height), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        draw(at: time, in: context, flipping: true)
        guard let image = context.makeImage() else { return false }
        let delay = 1 / Double(format.framesPerSecond)
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay]] as CFDictionary)
        return true
    }

    // MARK: Finishing

    fileprivate func finish() {
        switch format {
        case .video:
            writerInput?.markAsFinished()
            writer?.finishWriting { [self] in
                let succeeded = writer?.status == .completed
                DispatchQueue.main.async { [self] in onFinish(succeeded ? outputURL : nil) }
            }
        case .gif:
            let succeeded = gifDestination.map(CGImageDestinationFinalize) ?? false
            onFinish(succeeded ? outputURL : nil)
        }
    }

    fileprivate func fail() {
        writer?.cancelWriting()
        onFinish(nil)
    }
}
