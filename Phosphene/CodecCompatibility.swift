import AVFoundation
import Foundation

/// Wallpapers must use a codec macOS's native wallpaper renderer can decode.
/// Detect unsupported inputs and create an internal playback file automatically.
/// The source is never overwritten. A local VLC/FFmpeg decoder is used when
/// AVFoundation lacks the necessary decoder (e.g. AV1 on an M1 Mac).
nonisolated enum CodecCompatibility {
    static let playbackFilename = "codec_playback.mp4"
    enum Failure: LocalizedError {
        case decoderUnavailable, conversionFailed, invalidPlayback, timedOut
        var errorDescription: String? {
            switch self {
            case .decoderUnavailable: "This codec needs a software decoder. Install the free VLC player or FFmpeg and retry the import."
            case .conversionFailed: "The installed software decoder couldn't convert this video. The source remains unchanged."
            case .invalidPlayback: "The converted video did not pass playback validation. The source remains unchanged."
            case .timedOut: "Video preparation took too long. The source remains unchanged."
            }
        }
    }

    /// The asset's metadata alone isn't enough: AV1 on M1 exposes its tracks,
    /// resolution and frame rate even though no native decoder can open a frame.
    @concurrent
    static func canDecode(_ url: URL) async -> Bool {
        do {
            let asset = AVURLAsset(url: url)
            guard try await asset.load(.isPlayable),
                  let track = try await asset.loadTracks(withMediaType: .video).first else { return false }
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ])
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else { return false }
            reader.add(output)
            guard reader.startReading() else { return false }
            defer { reader.cancelReading() }
            return output.copyNextSampleBuffer()?.imageBuffer != nil
        } catch { return false }
    }

    private static var ffmpeg: URL? {
        let paths = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]
        return paths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }).map { URL(fileURLWithPath: $0) }
    }
    private static var vlc: URL? {
        let path = "/Applications/VLC.app/Contents/MacOS/VLC"
        return FileManager.default.isExecutableFile(atPath: path) ? URL(fileURLWithPath: path) : nil
    }

    @concurrent
    static func normalize(source: URL, destination: URL) async throws {
        guard source.isFileURL, destination.isFileURL,
              destination.lastPathComponent == playbackFilename,
              !FileManager.default.fileExists(atPath: destination.path) else { throw Failure.invalidPlayback }
        let asset = AVURLAsset(url: source)
        let videoTrack = try? await asset.loadTracks(withMediaType: .video).first
        let fps = if let t = videoTrack { (try? await t.load(.nominalFrameRate)).map(Double.init) } else { nil as Double? }
        let duration = try? await asset.load(.duration)
        let size = if let t = videoTrack { try? await t.load(.naturalSize) } else { nil as CGSize? }
        let hasHDR = if let t = videoTrack { (try? await t.load(.mediaCharacteristics).contains(.containsHDRVideo)) ?? false } else { false }
        // A supported native MOV or MP4 stays exactly as-is. For unsupported
        // HDR, avoid silently flattening the dynamic range with an SDR encoder.
        if hasHDR && ffmpeg == nil { throw Failure.decoderUnavailable }
        var completed = false
        defer { if !completed { try? FileManager.default.removeItem(at: destination) } }

        var attempted = false
        if let executable = ffmpeg {
            attempted = true
            // Hardware HEVC encode, software source decode, no resizing or FPS
            // conversion. Only local files are allowed; no shell interpretation.
            let args = ["-nostdin","-hide_banner","-loglevel","error","-y","-protocol_whitelist","file,pipe",
                        "-i",source.path,"-map","0:v:0","-an","-sn","-dn","-c:v","hevc_videotoolbox",
                        "-tag:v","hvc1","-q:v","75"] + (hasHDR ? ["-pix_fmt","p010le"] : ["-pix_fmt","nv12"])
                        + ["-movflags","+faststart",destination.path]
            do {
                try await run(executable, arguments: args, directory: destination.deletingLastPathComponent())
                if await validate(destination, sourceFPS: fps, sourceDuration: duration, sourceSize: size, sourceHDR: hasHDR) {
                    completed = true; return
                }
            } catch is CancellationError { throw CancellationError() }
            catch { /* Try the existing VLC decoder below. */ }
            try? FileManager.default.removeItem(at: destination)
        }
        if let executable = vlc, !hasHDR {
            attempted = true
            // VLC is invoked as a separate offline process, never via a shell.
            // Use the known local output basename so path characters cannot
            // be interpreted as part of VLC's output-chain syntax.
            let rate = fps.flatMap { $0.isFinite && $0 >= 1 && $0 <= 240 ? $0 : nil }
            let fpsOption = rate.map { ",fps=" + String($0) } ?? ""
            let chain = "#transcode{vcodec=h264,venc=x264" + fpsOption + ",acodec=none}:std{access=file,mux=mp4,dst=" + playbackFilename + "}"
            let args = ["-I","dummy","--no-video-title-show","--no-audio","--no-sout-audio",
                        "--no-metadata-network-access","--avcodec-hw=none","--play-and-exit",
                        "--sout-x264-preset=ultrafast","--sout-x264-crf=17",source.path,"--sout",chain]
            try await run(executable, arguments: args, directory: destination.deletingLastPathComponent())
            guard await validate(destination, sourceFPS: fps, sourceDuration: duration, sourceSize: size, sourceHDR: hasHDR) else { throw Failure.invalidPlayback }
            completed = true; return
        }
        throw attempted ? Failure.conversionFailed : Failure.decoderUnavailable
    }

    @concurrent
    private static func run(_ executable: URL, arguments: [String], directory: URL) async throws {
        try Task.checkCancellation()
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let start = ContinuousClock.now
        do {
            while process.isRunning {
                try Task.checkCancellation()
                if start.duration(to: .now) > .seconds(1200) { throw Failure.timedOut }
                try await Task.sleep(for:.milliseconds(150))
            }
            try Task.checkCancellation()
            guard process.terminationStatus == 0 else { throw Failure.conversionFailed }
        } catch {
            if process.isRunning { process.terminate(); process.waitUntilExit() }
            throw error
        }
    }

    @concurrent
    private static func validate(_ output: URL, sourceFPS: Double?, sourceDuration: CMTime?, sourceSize: CGSize?, sourceHDR: Bool) async -> Bool {
        guard await canDecode(output) else { return false }
        do {
            let asset = AVURLAsset(url: output)
            guard let track = try await asset.loadTracks(withMediaType:.video).first else { return false }
            let fps = Double(try await track.load(.nominalFrameRate))
            let size = try await track.load(.naturalSize)
            let duration = try await asset.load(.duration)
            guard duration.isNumeric, duration.seconds > 0, size.width > 0, size.height > 0, fps > 0 else { return false }
            if let sourceFPS, sourceFPS > 0, abs(sourceFPS - fps) > max(0.5, sourceFPS * 0.02) { return false }
            if let sourceDuration, sourceDuration.isNumeric, abs(sourceDuration.seconds - duration.seconds) > max(0.25, sourceDuration.seconds * 0.02) { return false }
            if let sourceSize, sourceSize.width > 0, sourceSize.height > 0, size != sourceSize { return false }
            if sourceHDR, !(try await track.load(.mediaCharacteristics)).contains(.containsHDRVideo) { return false }
            return true
        } catch { return false }
    }
}
