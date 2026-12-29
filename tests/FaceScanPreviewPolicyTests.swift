import Foundation

@main struct FaceScanPreviewPolicyTests {
    static func main() {
        var checks = 0
        func check(_ value: Bool, _ name: String) { precondition(value, name); checks += 1 }
        let id = UUID()
        for (width, height) in [(640.0, 480.0), (1280, 720), (1920, 1080), (480, 640), (1, 1)] {
            let scale = FaceScanPreviewPolicy.previewScale(width: width, height: height)!
            check(width * scale <= 640 && height * scale <= 640 && scale <= 1, "Preview fits without dropping larger camera frames")
        }
        for value in [0.0, -1, .nan, .infinity, 20_000] {
            check(FaceScanPreviewPolicy.previewScale(width: value, height: 480) == nil, "Invalid preview dimensions refused")
        }
        for capture in [false, true] {
            for authorization in [false, true] {
                for unlocked in [false, true] {
                    for automatic in [false, true] {
                        let result = FaceScanPreviewPolicy.permits(session: id, currentSession: id,
                            capturing: capture, authorized: authorization, desktopUnlocked: unlocked,
                            automaticAttempt: automatic, timestamp: 100, now: 100.1)
                        check(result == (capture && authorization && unlocked && !automatic), "Preview cannot bypass a lifecycle gate")
                    }
                }
            }
        }
        for session in [nil, UUID()] as [UUID?] {
            check(!FaceScanPreviewPolicy.permits(session: id, currentSession: session,
                capturing: true, authorized: true, desktopUnlocked: true,
                automaticAttempt: false, timestamp: 100, now: 100), "Cancelled/replaced capture rejects queued frames")
        }
        for time in [-1.0, .nan, .infinity, 102.0] {
            check(!FaceScanPreviewPolicy.permits(session: id, currentSession: id,
                capturing: true, authorized: true, desktopUnlocked: true,
                automaticAttempt: false, timestamp: time, now: 100), "Invalid/future preview refused")
        }
        check(!FaceScanPreviewPolicy.permits(session: id, currentSession: id, capturing: true,
            authorized: true, desktopUnlocked: true, automaticAttempt: false,
            timestamp: 98, now: 100), "Stale frame refused")
        for (value, expected) in [(Double.nan, 0.0), (.infinity, 0.0), (-1, 0), (0.5, 0.5), (2, 1)] {
            check(FaceScanPreviewPolicy.progress(value) == expected, "Displayed progress stays finite and bounded")
        }
        for (fraction, count) in [(0.0, 0), (0.3333333333333333, 16), (0.5, 24),
                                  (0.999, 47), (1.0, 48), (2.0, 48), (Double.nan, 0)] {
            check(FaceScanPreviewPolicy.completedTicks(fraction) == count,
                  "Scan ticks reflect bounded progress without showing completion early")
        }
        func cue(_ step: Int, _ symbol: String, hold: Double? = nil,
                 preview: Bool = true, progress: Double = 0.4) -> FaceScanPreviewPolicy.DirectionCue? {
            FaceScanPreviewPolicy.directionCue(step: step, hasPreview: preview, progress: progress,
                                              holdProgress: hold, guidanceSymbol: symbol)
        }
        check(cue(2, "arrow.left.and.right") == .turnEitherSide, "Turn arrows stay visible until the pose is detected")
        check(cue(2, "arrow.left.and.right", hold: 0) == nil, "Arrows hide as soon as the correct pose is held")
        check(cue(2, "arrow.left.and.right", hold: 0.8) == nil, "Arrows stay hidden during the hold")
        check(cue(3, "person.crop.square") == .returnToCenter, "Returning to center uses inward arrows")
        check(cue(2, "arrow.left.and.right", preview: false) == nil, "No arrows before the camera preview")
        check(cue(3, "person.crop.square", progress: 1) == nil, "No arrows after completion")
        check(cue(2, "sun.max") == nil && cue(1, "person.crop.square") == nil, "Setup and lighting hints do not show turn arrows")
        let turn = "arrow.left.and.right"
        let turnLess = "arrow.down.right.and.arrow.up.left"
        check([cue(2, turn), cue(2, turn, hold: 0), cue(2, turn, hold: 0.4), cue(2, turn)]
                == [.turnEitherSide, nil, nil, .turnEitherSide],
              "Moving out of the right pose brings the same directional cue back")
        check(cue(2, turnLess) == .returnToCenter,
              "An over-turn cue points inward instead of asking the user to turn farther")
        check(cue(3, "person.crop.square", hold: 0) == nil && cue(3, "person.crop.square") == .returnToCenter,
              "Centering cues follow whether the returning pose is held")
        print("PASS \(checks) camera preview lifecycle checks; no camera or person images")
    }
}
