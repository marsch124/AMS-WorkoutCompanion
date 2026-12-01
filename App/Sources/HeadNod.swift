import CoreMotion
import WorkoutCore

/// 3.6 (his pick): listens to the AirPods' head movement on a machine page; two quick nods = Set done.
/// Only AirPods Pro, 3 and Max report head movement; with others nothing happens.
@MainActor
final class HeadNod {
    static let shared = HeadNod()
    private let manager = CMHeadphoneMotionManager()
    private var detector = NodDetector()
    private var action: (() -> Void)?

    /// Starts listening (when switched on in Settings › Sounds); `action` runs on a double nod.
    func start(_ action: @escaping () -> Void) {
        guard SoundChoice.load().nodSetDone, !Cues.shared.quiet, manager.isDeviceMotionAvailable else { return }
        self.action = action
        detector = NodDetector()
        guard !manager.isDeviceMotionActive else { return }
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.detector.feed(time: motion.timestamp, pitchRate: motion.rotationRate.x) {
                    self.action?()
                }
            }
        }
    }

    func stop() {
        action = nil
        if manager.isDeviceMotionActive { manager.stopDeviceMotionUpdates() }
    }
}
