/*
Creates a 4-directional spatial parallax MP4 from a single image by scaling
it slightly beyond the output frame and moving the crop window in a smooth
circular path (right → down → left → up → right). The result looks like a
slow camera orbit around the scene.
*/

import AVFoundation
import CoreImage
import ImageIO

final class SingleImageSpatialConverter {

    let imageURL: URL
    let outputVideoURL: URL
    let duration: Double
    let fps: Double
    let cycles: Double
    /// How far the crop window travels as a fraction of image dimension (e.g. 0.06 = 6%)
    let panFraction: Double

    init(
        imageURL: URL,
        outputVideoURL: URL,
        duration: Double = 8.0,
        fps: Double = 60.0,
        cycles: Double = 2.0,
        panFraction: Double = 0.06
    ) {
        self.imageURL = imageURL
        self.outputVideoURL = outputVideoURL
        self.duration = duration
        self.fps = fps
        self.cycles = cycles
        self.panFraction = panFraction
    }

    func convert() throws {
        guard
            let source = CGImageSourceCreateWithURL(imageURL as CFURL, nil),
            let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            throw ConversionError.couldNotLoadImage
        }

        let outW = cgImage.width
        let outH = cgImage.height

        // Scale factor: image is rendered larger so the circular pan never exposes edges
        let scale = 1.0 + 2.0 * panFraction
        let scaledW = Int(Double(outW) * scale)
        let scaledH = Int(Double(outH) * scale)

        // Pan amplitude in pixels (how far the crop centre moves from the image centre)
        let ampX = Double(outW) * panFraction
        let ampY = Double(outH) * panFraction

        let baseCI = CIImage(cgImage: cgImage)
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        // Remove existing output file
        try? FileManager.default.removeItem(at: outputVideoURL)

        let writer = try AVAssetWriter(outputURL: outputVideoURL, fileType: .mp4)

        let videoSettings: [String: Any] = [
            AVVideoCodecKey:                 AVVideoCodecType.h264,
            AVVideoWidthKey:                 outW,
            AVVideoHeightKey:                outH,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey:    outW * outH * 3,
                AVVideoProfileLevelKey:      AVVideoProfileLevelH264HighAutoLevel,
            ],
        ]

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false

        let bufferAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey           as String: outW,
            kCVPixelBufferHeightKey          as String: outH,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: bufferAttrs
        )

        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let ciContext   = CIContext(options: [.useSoftwareRenderer: false])
        let totalFrames = Int(duration * fps)
        let timescale   = Int32(fps)

        // Crop rect stays fixed at output size; we translate the image under it
        let cropRect = CGRect(x: 0, y: 0, width: outW, height: outH)

        for frameIndex in 0..<totalFrames {
            while !input.isReadyForMoreMediaData {
                Thread.sleep(forTimeInterval: 0.005)
            }

            let t     = Double(frameIndex) / Double(totalFrames)
            let angle = 2.0 * .pi * cycles * t

            // Circular offset: right(cos) and down(sin) from centre of scaled image
            let offsetX = ampX * cos(angle)
            let offsetY = ampY * sin(angle)

            // Translate so the desired region aligns with (0,0) for cropping
            let centerX = (Double(scaledW) - Double(outW)) / 2.0
            let centerY = (Double(scaledH) - Double(outH)) / 2.0
            let tx = -(centerX + offsetX)
            let ty = -(centerY + offsetY)

            let frame = baseCI
                .transformed(by: CGAffineTransform(translationX: tx, y: ty))
                .cropped(to: cropRect)

            var pixelBuffer: CVPixelBuffer?
            CVPixelBufferCreate(
                kCFAllocatorDefault,
                outW, outH,
                kCVPixelFormatType_32BGRA,
                bufferAttrs as CFDictionary,
                &pixelBuffer
            )
            guard let buffer = pixelBuffer else { continue }

            ciContext.render(frame, to: buffer)

            let frameTime = CMTimeMake(value: Int64(frameIndex), timescale: timescale)
            adaptor.append(buffer, withPresentationTime: frameTime)
        }

        input.markAsFinished()

        let semaphore = DispatchSemaphore(value: 0)
        writer.finishWriting { semaphore.signal() }
        semaphore.wait()

        if writer.status == .failed {
            throw writer.error ?? ConversionError.writingFailed
        }
    }

    enum ConversionError: LocalizedError {
        case couldNotLoadImage
        case writingFailed

        var errorDescription: String? {
            switch self {
            case .couldNotLoadImage: return "Could not load image."
            case .writingFailed:     return "Video writing failed."
            }
        }
    }
}
