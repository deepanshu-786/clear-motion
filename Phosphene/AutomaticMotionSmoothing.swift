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
    private(set) var preparingCompatibility = false
    @ObservationIgnored private var codecChecked: [String: FileIdentity] = [:]
    private(set) var failedIDs: Set<String> = []
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var restartAfterCancellation = false
    private let prefs: WallpaperPrefsService

    init(prefs: WallpaperPrefsService) { self.prefs = prefs }

    func isEligible(_ entry: VideoDeploymentService.EntryInfo) -> Bool {
        MotionSmoothingPlan.canPrepare(fps: entry.fps, duration: entry.duration,
                                      resolution: entry.resolution, sourceIsHDR: entry.sourceIsHDR)
    }

    /// The confirmed delete runs synchronously on the same actor. Cancel any
    /// pending encoder before removing the source; its defer removes the temporary
    /// output and its cancellation/identity checks prevent republishing the cache.
    func cancelForDeletion(_ id: String) {
        guard currentID == id else { return }
        restartAfterCancellation = true
        task?.cancel()
    }

    /// On startup and after imports, prepare every eligible original. This makes
    /// wallpapers ready even when the app is later closed and selected in Settings.
    func prepare() {
        guard task == nil else { return }
        task = Task { [weak self] in
            guard let self else { return }
            defer {
                task = nil; currentID = nil; progress = 0; preparingCompatibility = false
                if restartAfterCancellation {
                    restartAfterCancellation = false
                    prepare()
                }
            }
            while !Task.isCancelled {
                let entries = VideoDeploymentService.listEntries()
                let unchecked = entries.filter { entry in
                    guard !failedIDs.contains(entry.id), let identity = FileIdentity(of: VideoDeploymentService.videoURL(for: entry)) else { return false }
                    return codecChecked[entry.id] != identity
                }
                if let entry = unchecked.first(where: { $0.id == prefs.currentVideoID }) ?? unchecked.first {
                    guard VideoWorkGate.shared.beginWork() else { return }
                    currentID = entry.id
                    preparingCompatibility = true
                    progress = 0
                    do {
                        _ = try await VideoDeploymentService.repairCodecIfNeeded(entry)
                        if let updated = VideoDeploymentService.listEntries().first(where: { $0.id == entry.id }) {
                            codecChecked[entry.id] = FileIdentity(of: VideoDeploymentService.videoURL(for: updated))
                        }
                    } catch {
                        if !Task.isCancelled { failedIDs.insert(entry.id); Log.video.info("Automatic codec preparation unavailable: \(error.localizedDescription)") }
                    }
                    VideoWorkGate.shared.endWork()
                    currentID = nil
                    preparingCompatibility = false
                    if Task.isCancelled { return }
                    continue
                }
                guard VTLowLatencyFrameInterpolationConfiguration.isSupported else { return }
                let eligible = entries.filter {
                    MotionSmoothingPlan.shouldPrepare(fps: $0.fps, duration: $0.duration,
                        resolution: $0.resolution, sourceIsHDR: $0.sourceIsHDR,
                        hasSmoothCopy: hasSmoothFile($0),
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
                    if Task.isCancelled {
                        VideoWorkGate.shared.endWork()
                        return
                    }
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

    private func hasSmoothFile(_ entry: VideoDeploymentService.EntryInfo) -> Bool {
        let directory = VideoDeploymentService.videoURL(for: entry).deletingLastPathComponent()
        return (entry.variants ?? []).contains {
            $0.motionInterpolated == true && $0.isAvailable(in: directory, library: VideoDeploymentService.videosFolderURL)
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
