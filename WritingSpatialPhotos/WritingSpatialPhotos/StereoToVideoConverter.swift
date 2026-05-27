/*
Converts a stereo left/right image pair into a parallax MP4 video by smoothly
oscillating between the two eye views. Objects closer to the camera have higher
disparity between L and R, so they appear to move more — producing a natural
3D depth illusion on any flat screen without glasses.
*/

import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO

final class StereoToVideoConverter {

    let leftImageURL: URL
    let rightImageURL: URL
    let outputVideoURL: URL
    let duration: Double
    let fps: Double
    let cycles: Double  // How many L→R→L oscillations per video

    init(
        leftImageURL: URL,
        rightImageURL: URL,
        outputVideoURL: URL,
        duration: Double = 8.0,
        fps: Double = 60.0,
        cycles: Double = 3.0
    ) {
        self.leftImageURL = leftImageURL
        self.rightImageURL = rightImageURL
        self.outputVideoURL = outputVideoURL
        self.duration = duration
        self.fps = fps
        self.cycles = cycles
    }

    func convert() throws {
        // Load both images
        guard
            let leftSource  = CGImageSourceCreateWithURL(leftImageURL  as CFURL, nil),
            let rightSource = CGImageSourceCreateWithURL(rightImageURL as CFURL, nil),
            let leftCG      = CGImageSourceCreateImageAtIndex(leftSource,  0, nil),
            let rightCG     = CGImageSourceCreateImageAtIndex(rightSource, 0, nil)
        else {
            throw ConversionError.couldNotLoadImages
        }

        guard leftCG.width == rightCG.width, leftCG.height == rightCG.height else {
            throw ConversionError.imageSizesMismatch
        }

        let width  = leftCG.width
        let height = leftCG.height

        let leftCI  = CIImage(cgImage: leftCG)
        let rightCI = CIImage(cgImage: rightCG)

        // Remove existing output file
        try? FileManager.default.removeItem(at: outputVideoURL)

        let writer = try AVAssetWriter(outputURL: outputVideoURL, fileType: .mp4)

        let videoSettings: [String: Any] = [
            AVVideoCodecKey:                 AVVideoCodecType.h264,
            AVVideoWidthKey:                 width,
            AVVideoHeightKey:                height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey:    width * height * 3,
                AVVideoProfileLevelKey:      AVVideoProfileLevelH264HighAutoLevel,
            ],
        ]

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false

        let bufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey           as String: width,
            kCVPixelBufferHeightKey          as String: height,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: bufferAttributes
        )

        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let ciContext    = CIContext(options: [.useSoftwareRenderer: false])
        let totalFrames  = Int(duration * fps)
        let timescale    = Int32(fps)

        for frameIndex in 0..<totalFrames {
            while !input.isReadyForMoreMediaData {
                Thread.sleep(forTimeInterval: 0.005)
            }

            // Smooth sinusoidal oscillation: 0 = full left, 1 = full right
            let t     = Double(frameIndex) / Double(totalFrames)
            let blend = (1.0 - cos(2.0 * .pi * cycles * t)) / 2.0

            // Blend L and R using Core Image dissolve
            var blendedCI: CIImage
            if blend <= 0.001 {
                blendedCI = leftCI
            } else if blend >= 0.999 {
                blendedCI = rightCI
            } else {
                let filter = CIFilter.dissolveTransition()
                filter.inputImage  = leftCI
                filter.targetImage = rightCI
                filter.time        = Float(blend)
                blendedCI = filter.outputImage ?? leftCI
            }

            // Render into pixel buffer
            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferCreate(
                kCFAllocatorDefault,
                width, height,
                kCVPixelFormatType_32BGRA,
                bufferAttributes as CFDictionary,
                &pixelBuffer
            )
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else { continue }

            ciContext.render(blendedCI, to: buffer)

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
        case couldNotLoadImages
        case imageSizesMismatch
        case writingFailed

        var errorDescription: String? {
            switch self {
            case .couldNotLoadImages:   return "Could not load left or right image."
            case .imageSizesMismatch:   return "Left and right images must be the same size."
            case .writingFailed:        return "Video writing failed."
            }
        }
    }
}
