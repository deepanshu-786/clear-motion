import AVFoundation
import CoreVideo
import Foundation
import VideoToolbox

/// Creates a local high-frame-rate copy, leaving the original untouched.
/// Only decoded SDR video is accepted; unsupported hardware or clips fail safely.
nonisolated enum SmoothMotionService {
    struct Result: Sendable {
        var fps: Int
        var resolution: CGSize
        var frames: Int
    }
    enum Failure: LocalizedError {
        case unsupported, reader, writer, interpolation, invalidResult
        var errorDescription: String? {
            switch self {
            case .unsupported: "Motion smoothing requires a supported SDR video, 8–60 fps, up to 4K and two minutes."
            case .reader: "Could not decode this video."
            case .writer: "Could not encode the smoother copy."
            case .interpolation: "The Mac could not interpolate this clip."
            case .invalidResult: "The smoother copy failed validation."
            }
        }
    }

    @available(macOS 26.0, *)
    @concurrent
    static func convert(source: URL, destination: URL, progress: @escaping @MainActor @Sendable (Double) -> Void = { _ in }) async throws -> Result {
        let asset = AVURLAsset(url: source)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard tracks.count == 1, let track = tracks.first else { throw Failure.unsupported }
        let size = try await track.load(.naturalSize)
        let fps = Double(try await track.load(.nominalFrameRate))
        let duration = try await asset.load(.duration)
        let transform = try await track.load(.preferredTransform)
        let width = Int(size.width.rounded()), height = Int(size.height.rounded())
        let isHDR = (try await track.load(.mediaCharacteristics)).contains(.containsHDRVideo)
        guard MotionSmoothingPlan.canPrepare(fps: fps, duration: duration.seconds, resolution: size, sourceIsHDR: isHDR),
              let desiredFactor = MotionSmoothingPlan.factor(for: fps),
              VTLowLatencyFrameInterpolationConfiguration.isSupported else { throw Failure.unsupported }
        // Choose the highest supported factor for this clip, with conservative
        // fallback if a future processor has a different resolution/factor limit.
        let choices = [(8, 3), (4, 2), (2, 1)].filter { $0.0 <= desiredFactor }
        var configured: (Int, VTLowLatencyFrameInterpolationConfiguration)?
        for (factor, levels) in choices {
            if let found = VTLowLatencyFrameInterpolationConfiguration(frameWidth: width, frameHeight: height, numberOfInterpolatedFrames: levels) {
                configured = (factor, found)
                break
            }
        }
        guard let (factor, config) = configured else { throw Failure.unsupported }
        let targetFPS = Int((fps * Double(factor)).rounded())
        let phases = (1..<factor).map { Float($0) / Float(factor) }
        let processor = VTFrameProcessor()
        try processor.startSession(configuration: config)
        defer { processor.endSession() }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: config.sourcePixelBufferAttributes)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw Failure.reader }
        reader.add(output)

        let writer = try AVAssetWriter(outputURL: destination, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: max(2_000_000, min(25_000_000, width * height * targetFPS / 9)),
                AVVideoExpectedSourceFrameRateKey: targetFPS,
                AVVideoMaxKeyFrameIntervalKey: targetFPS * 2
            ]
        ]
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else { throw Failure.writer }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        input.transform = transform
        input.mediaTimeScale = 60000
        writer.movieTimeScale = 60000
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: config.destinationPixelBufferAttributes)
        guard writer.canAdd(input) else { throw Failure.writer }
        writer.add(input)
        guard writer.startWriting(), reader.startReading() else { throw writer.error ?? reader.error ?? Failure.writer }
        writer.startSession(atSourceTime: .zero)
        var complete = false
        defer { if !complete { reader.cancelReading(); writer.cancelWriting(); try? FileManager.default.removeItem(at: destination) } }

        guard let first = output.copyNextSampleBuffer(), let firstBuffer = first.imageBuffer else { throw Failure.reader }
        let origin = first.presentationTimeStamp
        var previousBuffer = firstBuffer
        var previousPTS = CMTime.zero
        var count = 0
        var sourceCount = 0
        func append(_ buffer: CVPixelBuffer, at time: CMTime) async throws {
            while !input.isReadyForMoreMediaData {
                try Task.checkCancellation()
                guard writer.status == .writing else { throw writer.error ?? Failure.writer }
                try await Task.sleep(for: .milliseconds(2))
            }
            guard adaptor.append(buffer, withPresentationTime: time) else { throw writer.error ?? Failure.writer }
            count += 1
        }
        try await append(firstBuffer, at: .zero)
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let buffer = sample.imageBuffer else { throw Failure.reader }
            let pts = sample.presentationTimeStamp - origin
            guard pts.isNumeric, pts > previousPTS else { continue }
            guard let prevFrame = VTFrameProcessorFrame(buffer: previousBuffer, presentationTimeStamp: previousPTS),
                  let nextFrame = VTFrameProcessorFrame(buffer: buffer, presentationTimeStamp: pts),
                  let pool = adaptor.pixelBufferPool else { throw Failure.interpolation }
            var destinations: [VTFrameProcessorFrame] = []
            for phase in phases {
                var generated: CVPixelBuffer?
                guard unsafe CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &generated) == kCVReturnSuccess,
                      let generated,
                      let frame = VTFrameProcessorFrame(buffer: generated, presentationTimeStamp: previousPTS + CMTimeMultiplyByFloat64(pts - previousPTS, multiplier: Double(phase)))
                else { throw Failure.interpolation }
                destinations.append(frame)
            }
            guard let parameters = VTLowLatencyFrameInterpolationParameters(sourceFrame: nextFrame, previousFrame: prevFrame, interpolationPhase: phases, destinationFrames: destinations) else { throw Failure.interpolation }
            // Output buffers must remain immutable until all interpolation work is done.
            for try await _ in processor.process(parameters: parameters) {}
            for frame in destinations {
                try await append(frame.buffer, at: frame.presentationTimeStamp)
            }
            try await append(buffer, at: pts)
            previousPTS = pts
            previousBuffer = buffer
            sourceCount += 1
            if sourceCount.isMultiple(of: 15) { await progress(min(0.98, pts.seconds / duration.seconds)) }
        }
        guard reader.status == .completed, count > factor else { throw reader.error ?? Failure.reader }
        input.markAsFinished()
        writer.endSession(atSourceTime: max(previousPTS + CMTime(seconds: 1 / fps, preferredTimescale: 60000), duration - origin))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure.writer }
        let result = AVURLAsset(url: destination)
        let actualDuration = try await result.load(.duration)
        let resultTracks = try await result.loadTracks(withMediaType: .video)
        guard let resultTrack = resultTracks.first,
              abs(actualDuration.seconds - duration.seconds) <= 0.1,
              Double(try await resultTrack.load(.nominalFrameRate)) >= fps * Double(factor) * 0.9
        else { throw Failure.invalidResult }
        complete = true
        await progress(1)
        return Result(fps: targetFPS, resolution: size, frames: count)
    }
}
