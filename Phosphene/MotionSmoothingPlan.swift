import Foundation
import CoreGraphics

/// Pure automatic-smoothing admission policy, independent of the UI.
nonisolated enum MotionSmoothingPlan {
    static func factor(for fps: Double) -> Int? {
        guard fps.isFinite, fps >= 8, fps <= 61 else { return nil }
        if fps <= 15.25 { return 8 }
        if fps <= 30.5 { return 4 }
        return 2
    }
    static func canPrepare(fps: Double, duration: Double, resolution: CGSize, sourceIsHDR: Bool?) -> Bool {
        let w = resolution.width, h = resolution.height
        return sourceIsHDR == false && factor(for: fps) != nil && duration.isFinite && duration > 0 && duration <= 120
            && w.isFinite && h.isFinite && w >= 16 && h >= 16 && w <= 4096 && h <= 4096 && w * h <= 3840 * 2160
            && w.rounded() == w && h.rounded() == h && Int(w).isMultiple(of: 2) && Int(h).isMultiple(of: 2)
    }
    static func shouldPrepare(fps: Double, duration: Double, resolution: CGSize, sourceIsHDR: Bool?,
                              hasSmoothCopy: Bool, failed: Bool) -> Bool {
        !hasSmoothCopy && !failed && canPrepare(fps: fps, duration: duration, resolution: resolution, sourceIsHDR: sourceIsHDR)
    }
}
