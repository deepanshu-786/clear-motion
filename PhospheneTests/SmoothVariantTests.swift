import Testing
import CoreGraphics
import Foundation
@MainActor struct SmoothVariantTests {
  @Test func keepsSmoothVariantAcrossLockAndUnlock() {
    let smooth = VideoVariant(filename:"motion_smooth_120fps.mp4",fps:120,resolution:CGSize(width:1280,height:720),isHDR:false,motionInterpolated:true)
    for p in [PlaybackPolicy.full,.paused,.reduced] {
      #expect(VariantSelection.variant(for:p,sourceIsHDR:false,sourceFPS:30,variants:[smooth]) == smooth)
    }
    #expect(VariantSelection.variant(for:.minimal,sourceIsHDR:false,sourceFPS:30,variants:[smooth]) == nil)
    #expect(VariantSelection.variant(for:.full,sourceIsHDR:true,sourceFPS:30,variants:[smooth]) == nil)
  }
  @Test func oldMetadataStillDecodes() throws {
    let old = try JSONDecoder().decode(VideoVariant.self,from:Data(#"{"filename":"variant_30fps.mp4","fps":30,"resolution":[1280,720]}"#.utf8))
    #expect(old.motionInterpolated == nil)
    #expect(VariantSelection.variant(for:.paused,sourceIsHDR:false,sourceFPS:60,variants:[old]) == nil)
  }
}
