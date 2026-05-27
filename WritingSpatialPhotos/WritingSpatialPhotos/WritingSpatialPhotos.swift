/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
The entry point to the command-line application.
*/

import ArgumentParser // Available from Apple: https://github.com/apple/swift-argument-parser
import Foundation

@main
struct WritingSpatialPhotos: ParsableCommand {

    // --- Single image mode ---
    @Option(
        name: [.customShort("s"), .customLong("singleImage")],
        help: "A path to a single image for 4-directional circular spatial effect (no stereo pair needed)."
    )
    var singleImagePath: String?

    // --- Stereo pair mode ---
    @Option(
        name: [.customShort("l"), .customLong("leftImage")],
        help: "A path to a left eye image (stereo pair mode)."
    )
    var leftImagePath: String?

    @Option(
        name: [.customShort("r"), .customLong("rightImage")],
        help: "A path to a right eye image (stereo pair mode)."
    )
    var rightImagePath: String?

    @Option(
        name: [.customShort("o"), .customLong("outputImage")],
        help: "A path at which to write the output spatial HEIC (Vision Pro, stereo pair only)."
    )
    var outputImagePath: String?

    @Option(
        name: [.customShort("v"), .customLong("outputVideo")],
        help: "A path at which to write the output parallax MP4 (plays on any device)."
    )
    var outputVideoPath: String?

    @Option(
        name: [.customShort("b"), .customLong("baseline")],
        help: "Baseline between cameras in millimeters (stereo pair mode, default: 64)."
    )
    var baselineInMillimeters: Double = 64.0

    @Option(
        name: [.customShort("f"), .customLong("fov")],
        help: "Horizontal field of view in degrees (stereo pair mode, default: 80)."
    )
    var horizontalFOV: Double = 80.0

    @Option(
        name: [.customShort("d"), .customLong("disparityAdjustment")],
        help: "Disparity adjustment as fraction of image width (stereo pair mode, default: 0.02)."
    )
    var disparityAdjustment: Double = 0.02

    @Option(
        name: .long,
        help: "Duration of the output video in seconds (default: 8)."
    )
    var videoDuration: Double = 8.0

    @Option(
        name: .long,
        help: "Number of oscillation cycles in the video (default: 3 for stereo, 2 for single image)."
    )
    var videoCycles: Double? = nil

    @Option(
        name: .long,
        help: "Pan amount for single-image mode as fraction of image size (default: 0.06)."
    )
    var panFraction: Double = 0.06

    mutating func run() throws {

        guard outputImagePath != nil || outputVideoPath != nil else {
            throw ValidationError("Provide at least one of --outputImage or --outputVideo.")
        }

        // ------------------------------------------------------------------ //
        // Single image → 4-directional circular spatial MP4
        // ------------------------------------------------------------------ //
        if let singlePath = singleImagePath {
            guard let videoPath = outputVideoPath else {
                throw ValidationError("--singleImage requires --outputVideo.")
            }
            let inputURL  = URL(fileURLWithPath: singlePath)
            let outputURL = URL(fileURLWithPath: videoPath)
            let converter = SingleImageSpatialConverter(
                imageURL: inputURL,
                outputVideoURL: outputURL,
                duration: videoDuration,
                fps: 60.0,
                cycles: videoCycles ?? 2.0,
                panFraction: panFraction
            )
            print("Generating 4-directional spatial MP4…")
            try converter.convert()
            print("Spatial MP4 written to \(outputURL.path).")
            return
        }

        // ------------------------------------------------------------------ //
        // Stereo pair → HEIC and/or left-right parallax MP4
        // ------------------------------------------------------------------ //
        guard let leftPath = leftImagePath, let rightPath = rightImagePath else {
            throw ValidationError("Provide either --singleImage or both --leftImage and --rightImage.")
        }

        let leftImageURL  = URL(fileURLWithPath: leftPath)
        let rightImageURL = URL(fileURLWithPath: rightPath)

        if let imagePath = outputImagePath {
            let outputImageURL = URL(fileURLWithPath: imagePath)
            let converter = SpatialPhotoConverter(
                leftImageURL: leftImageURL,
                rightImageURL: rightImageURL,
                outputImageURL: outputImageURL,
                baselineInMillimeters: baselineInMillimeters,
                horizontalFOV: horizontalFOV,
                disparityAdjustment: disparityAdjustment
            )
            if FileManager.default.fileExists(atPath: outputImageURL.path()) {
                try FileManager.default.removeItem(at: outputImageURL)
            }
            try converter.convert()
            print("Spatial HEIC written to \(outputImageURL.path).")
        }

        if let videoPath = outputVideoPath {
            let outputVideoURL = URL(fileURLWithPath: videoPath)
            let converter = StereoToVideoConverter(
                leftImageURL: leftImageURL,
                rightImageURL: rightImageURL,
                outputVideoURL: outputVideoURL,
                duration: videoDuration,
                fps: 60.0,
                cycles: videoCycles ?? 3.0
            )
            print("Generating stereo parallax MP4…")
            try converter.convert()
            print("Parallax MP4 written to \(outputVideoURL.path).")
        }

    }

}
