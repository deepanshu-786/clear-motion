import Foundation
import Observation
import os
import VideoToolbox

/// App-lifetime background worker. The UI never has to start interpolation.
/// Only one video is encoded at a time; originals stay in place and the
/// existing transactional variant publisher installs validated output.
@MainActor
@Observable
final class AutomaticMotionSmoothing {
    private(set) var currentID: String?
    private(set) var progress = 0.0
    private(set) var failedIDs: Set<String> = []
    @ObservationIgnored private var task: Task<Void, Never>?
    private let prefs: WallpaperPrefsService

    init(prefs: WallpaperPrefsService) { self.prefs = prefs }

    func isEligible(_ entry: VideoDeploymentService.EntryInfo) -> Bool {
        MotionSmoothingPlan.canPrepare(fps: entry.fps, duration: entry.duration,
                                      resolution: entry.resolution, sourceIsHDR: entry.sourceIsHDR)
    }

    /// On startup and after imports, prepare every eligible original. This makes
    /// wallpapers ready even when the app is later closed and selected in Settings.
    func prepare() {
        guard task == nil, VTLowLatencyFrameInterpolationConfiguration.isSupported else { return }
        task = Task { [weak self] in
            guard let self else { return }
            defer { task = nil; currentID = nil; progress = 0 }
            while !Task.isCancelled {
                let entries = VideoDeploymentService.listEntries()
                let eligible = entries.filter {
                    MotionSmoothingPlan.shouldPrepare(fps: $0.fps, duration: $0.duration,
                        resolution: $0.resolution, sourceIsHDR: $0.sourceIsHDR,
                        hasSmoothCopy: $0.variants?.contains(where: { $0.motionInterpolated == true }) == true,
                        failed: failedIDs.contains($0.id))
                }
                guard let entry = eligible.first(where: { $0.id == prefs.currentVideoID })
                        ?? eligible.first else { return }
                guard VideoWorkGate.shared.beginWork() else { return }
                currentID = entry.id
                progress = 0
                do {
                    try await generate(entry)
                } catch is CancellationError {
                    VideoWorkGate.shared.endWork()
                    return
                } catch {
                    // Fall back quietly, without prompting or retrying the same
                    // failed video endlessly. A new app launch can retry once.
                    failedIDs.insert(entry.id)
                    Log.video.info("Automatic smoothing unavailable for entry: \(error.localizedDescription)")
                }
                VideoWorkGate.shared.endWork()
                currentID = nil
                progress = 0
            }
        }
    }

    private func generate(_ entry: VideoDeploymentService.EntryInfo) async throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("clear-motion-auto-smooth-" + UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: folder) }
        let source = VideoDeploymentService.videoURL(for: entry)
        guard let identity = FileIdentity(of: source) else { throw SmoothMotionService.Failure.reader }
        // A copy can take several hundred MB; preserve free space for the OS,
        // including the staging copy used by atomic publication.
        let attrs = try fm.attributesOfFileSystem(forPath: source.deletingLastPathComponent().path)
        let free = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        guard free > 1_500_000_000 else { throw CocoaError(.fileWriteOutOfSpace) }
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        let output = folder.appendingPathComponent("smooth.mp4")
        let result = try await SmoothMotionService.convert(source: source, destination: output) { [weak self] p in
            self?.progress = p
        }
        try Task.checkCancellation()
        guard let refreshed = VideoDeploymentService.listEntries().first(where: { $0.id == entry.id }),
              FileIdentity(of: VideoDeploymentService.videoURL(for: refreshed)) == identity
        else { throw SmoothMotionService.Failure.reader }
        let retained = (refreshed.variants ?? []).filter { $0.motionInterpolated != true }.map {
            (url: source.deletingLastPathComponent().appendingPathComponent($0.filename), variant: $0)
        }
        let variant = VideoVariant(filename: "motion_smooth_\(result.fps)fps.mp4", fps: result.fps,
            resolution: result.resolution, isHDR: false, motionInterpolated: true)
        try VideoDeploymentService.deployVariants(entryID: refreshed.id, source: identity, sourceIsHDR: false,
                                                  variants: retained + [(url: output, variant: variant)])
    }
}
