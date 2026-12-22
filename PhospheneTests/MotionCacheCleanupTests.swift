import Foundation
import CoreGraphics
import Testing

@MainActor struct MotionCacheCleanupTests {
    private let hd = CGSize(width: 1280, height: 720)
    private func v(_ name: String, _ smooth: Bool = true, fps: Int = 120) -> VideoVariant {
        VideoVariant(filename: name, fps: fps, resolution: hd, isHDR: false, motionInterpolated: smooth)
    }

    @Test func onlyRecognizedGeneratedCachesAreEligible() {
        let names = MotionCacheCleanup.generatedNames(originalFilename: "original.mp4", variants: [
            v("motion_smooth_120fps.mp4"), v("motion_smooth_96fps.mp4", fps: 96),
            v("original.mp4"), v("../motion_smooth_120fps.mp4"), v("motion_smooth_1234fps.mp4"),
            v("variant_30fps.mp4", false), v("motion_smooth_60fps.mp4", false)
        ])
        #expect(names == ["motion_smooth_120fps.mp4", "motion_smooth_96fps.mp4"])
        #expect(MotionCacheCleanup.generatedNames(originalFilename: "MOTION_SMOOTH_120FPS.MP4", variants: [v("motion_smooth_120fps.mp4")]).isEmpty)
    }

    @Test func trashFreesGeneratedCopyAndPreservesOriginal() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("clearmotion-cache-test-" + UUID().uuidString, isDirectory: true)
        let entry = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: entry, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let sourceData = Data([1, 3, 5, 7])
        let original = entry.appendingPathComponent("original.mp4")
        try sourceData.write(to: original)
        try Data(repeating: 1, count: 2048).write(to: entry.appendingPathComponent("motion_smooth_120fps.mp4"))
        try Data([9]).write(to: entry.appendingPathComponent("variant_30fps.mp4"))
        let foreign = root.appendingPathComponent("outside.mp4")
        try Data([2]).write(to: foreign)
        try fm.createSymbolicLink(at: entry.appendingPathComponent("motion_smooth_96fps.mp4"), withDestinationURL: foreign)
        let outcome = try MotionCacheCleanup.trashLibraryCopy(entry, originalFilename: "original.mp4",
            variants: [v("motion_smooth_120fps.mp4"), v("variant_30fps.mp4", false), v("motion_smooth_96fps.mp4", fps: 96)])
        let trash = try #require(outcome.trashedDirectory)
        defer { try? fm.moveItem(at: trash, to: root.appendingPathComponent("recovered-test")) }
        #expect(!fm.fileExists(atPath: entry.path))
        #expect(outcome.removed == ["motion_smooth_120fps.mp4"])
        #expect(outcome.warnings) // The intentionally unsafe symlink is not followed.
        #expect(try Data(contentsOf: trash.appendingPathComponent("original.mp4")) == sourceData)
        #expect(!fm.fileExists(atPath: trash.appendingPathComponent("motion_smooth_120fps.mp4").path))
        #expect(try Data(contentsOf: trash.appendingPathComponent("variant_30fps.mp4")) == Data([9]))
        #expect(try Data(contentsOf: foreign) == Data([2]))
    }

    @Test func compatibilityCopyAlsoDiscardedButImportedSourceRecoverable() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("clearmotion-codec-cache-test-" + UUID().uuidString, isDirectory: true)
        let entry = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: entry, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let original = Data([1, 2, 3])
        try original.write(to: entry.appendingPathComponent("original-av1.mp4"))
        try Data([9]).write(to: entry.appendingPathComponent("codec_playback.mp4"))
        try Data([7]).write(to: entry.appendingPathComponent("motion_smooth_120fps.mp4"))
        let outcome = try MotionCacheCleanup.trashLibraryCopy(entry, originalFilename: "original-av1.mp4",
            variants: [v("motion_smooth_120fps.mp4")], compatibilityFilename: "codec_playback.mp4")
        let trash = try #require(outcome.trashedDirectory)
        defer { try? fm.moveItem(at: trash, to: root.appendingPathComponent("recovered-test")) }
        #expect(!outcome.warnings)
        #expect(outcome.removed == ["codec_playback.mp4", "motion_smooth_120fps.mp4"])
        #expect(try Data(contentsOf: trash.appendingPathComponent("original-av1.mp4")) == original)
    }

    @Test func missingGeneratedFileIsHarmless() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("clearmotion-cache-test-" + UUID().uuidString, isDirectory: true)
        let entry = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: entry, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        try Data([1]).write(to: entry.appendingPathComponent("original.mp4"))
        let outcome = try MotionCacheCleanup.trashLibraryCopy(entry, originalFilename: "original.mp4", variants: [v("motion_smooth_120fps.mp4")])
        let trash = try #require(outcome.trashedDirectory)
        defer { try? fm.moveItem(at: trash, to: root.appendingPathComponent("recovered-test")) }
        #expect(!outcome.warnings)
        #expect(outcome.removed == ["motion_smooth_120fps.mp4"])
        #expect(fm.fileExists(atPath: trash.appendingPathComponent("original.mp4").path))
    }
}
