import Testing
import Foundation
import CoreGraphics
@MainActor struct MotionSmoothingPlanTests {
    @Test func lowFpsFactors() {
        #expect(MotionSmoothingPlan.factor(for: 8) == 8)
        #expect(MotionSmoothingPlan.factor(for: 15) == 8)
        #expect(MotionSmoothingPlan.factor(for: 24) == 4)
        #expect(MotionSmoothingPlan.factor(for: 30) == 4)
        #expect(MotionSmoothingPlan.factor(for: 60) == 2)
        #expect(MotionSmoothingPlan.factor(for: 120) == nil)
        #expect(MotionSmoothingPlan.factor(for: .nan) == nil)
    }
    @Test func eligibleOriginalIsAutomaticallyPreparedOnce() {
        let size = CGSize(width:1280,height:720)
        #expect(MotionSmoothingPlan.shouldPrepare(fps:30,duration:20,resolution:size,sourceIsHDR:false,hasSmoothCopy:false,failed:false))
        #expect(!MotionSmoothingPlan.shouldPrepare(fps:30,duration:20,resolution:size,sourceIsHDR:false,hasSmoothCopy:true,failed:false))
        #expect(!MotionSmoothingPlan.shouldPrepare(fps:30,duration:20,resolution:size,sourceIsHDR:false,hasSmoothCopy:false,failed:true))
    }
    @Test func unsupportedOriginalsRemainPlayable() {
        let hd = CGSize(width:1280,height:720)
        #expect(!MotionSmoothingPlan.canPrepare(fps:30,duration:20,resolution:hd,sourceIsHDR:true))
        #expect(!MotionSmoothingPlan.canPrepare(fps:30,duration:121,resolution:hd,sourceIsHDR:false))
        #expect(!MotionSmoothingPlan.canPrepare(fps:30,duration:20,resolution:CGSize(width:1281,height:720),sourceIsHDR:false))
        #expect(MotionSmoothingPlan.canPrepare(fps:15,duration:20,resolution:CGSize(width:3840,height:2160),sourceIsHDR:false))
    }
}
