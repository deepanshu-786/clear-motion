import Foundation

/// Only generated, reproducible motion copies are discarded permanently.
/// The imported original and every unrelated file remain recoverable in Trash.
nonisolated enum MotionCacheCleanup {
    struct Outcome: Sendable {
        var trashedDirectory: URL?
        var removed: Set<String> = []
        var warnings: Bool = false
    }

    static func generatedNames(originalFilename: String, variants: [VideoVariant]) -> Set<String> {
        Set(variants.compactMap { variant in
            let name = variant.filename
            guard variant.motionInterpolated == true,
                  name.caseInsensitiveCompare(originalFilename) != .orderedSame,
                  PathSafety.isSafeComponent(name), name.hasPrefix("motion_smooth_"),
                  name.hasSuffix("fps.mp4") else { return nil }
            let number = name.dropFirst("motion_smooth_".count).dropLast("fps.mp4".count)
            guard let fps = Int(number), fps > 0, fps <= 240, String(fps) == number else { return nil }
            return name
        })
    }

    /// The caller validates the entry directory and holds the library lock.
    static func trashLibraryCopy(_ directory: URL, originalFilename: String, variants: [VideoVariant], compatibilityFilename: String? = nil) throws -> Outcome {
        let fm = FileManager.default
        var names = generatedNames(originalFilename: originalFilename, variants: variants)
        // A decoded compatibility copy is reproducible just like a smooth copy.
        if compatibilityFilename == "codec_playback.mp4",
           originalFilename.caseInsensitiveCompare("codec_playback.mp4") != .orderedSame {
            names.insert("codec_playback.mp4")
        }
        guard PathSafety.isSafeComponent(originalFilename),
              PathSafety.isItem(at: directory, ofType: .typeDirectory) else { throw CocoaError(.fileWriteInvalidFileName) }
        let original = directory.appendingPathComponent(originalFilename)
        guard PathSafety.contained(original, in: directory), PathSafety.isItem(at: original, ofType: .typeRegular),
              let identity = FileIdentity(of: original) else { throw CocoaError(.fileNoSuchFile) }
        var result: NSURL?
        try unsafe fm.trashItem(at: directory, resultingItemURL: &result)
        let trashURL = result as URL?
        guard !names.isEmpty else { return Outcome(trashedDirectory: trashURL) }
        // Do not touch anything if Foundation could not identify the actual moved
        // folder or the copied original no longer matches the one just trashed.
        guard let trashURL, PathSafety.isItem(at: trashURL, ofType: .typeDirectory),
              FileIdentity(of: trashURL.appendingPathComponent(originalFilename)) == identity else {
            return Outcome(trashedDirectory: trashURL, warnings: true)
        }
        var outcome = Outcome(trashedDirectory: trashURL)
        for name in names {
            let cache = trashURL.appendingPathComponent(name)
            // A malicious or malformed metadata record may not delete a symlink,
            // a directory, an original or a file outside this entry.
            guard PathSafety.contained(cache, in: trashURL) else { outcome.warnings = true; continue }
            if !fm.fileExists(atPath: cache.path) {
                outcome.removed.insert(name)
                continue
            }
            guard PathSafety.isItem(at: cache, ofType: .typeRegular) else { outcome.warnings = true; continue }
            do {
                try fm.removeItem(at: cache)
                outcome.removed.insert(name)
            } catch {
                outcome.warnings = true
            }
        }
        return outcome
    }
}
