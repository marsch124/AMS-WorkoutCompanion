import Foundation

/// 3.6 (his pick): two quick nods with AirPods in = Set done.
/// Fed with the head's forward-backward turning speed (radians per second, from the AirPods);
/// a nod is a quick dip down followed by a quick lift; two nods within `window` seconds fire once.
public struct NodDetector: Sendable {
    /// How fast the head must dip and lift to count (radians per second).
    public var threshold: Double = 1.6
    /// The two nods must fall within this many seconds.
    public var window: TimeInterval = 1.3
    /// After a double nod, nothing counts for this long, so one long nodding fires once.
    public var pause: TimeInterval = 2.0

    /// The first quick swing of a nod under way: its direction and time.
    private var swing: (down: Bool, at: TimeInterval)?
    private var nods: [TimeInterval] = []
    private var quietUntil: TimeInterval = 0

    public init() {}

    /// One reading: `time` in seconds, `pitchRate` the turning speed (down is negative).
    /// Returns true once, when the second nod completes.
    public mutating func feed(time: TimeInterval, pitchRate: Double) -> Bool {
        guard time >= quietUntil else { return false }
        if let s = swing, time - s.at > 0.5 { swing = nil }
        guard abs(pitchRate) > threshold else { return false }
        // Either way round (down-up or up-down): a swing and the opposite swing within half a second is one nod.
        let down = pitchRate < 0
        guard let s = swing, s.down != down else {
            if swing == nil { swing = (down, time) }
            return false
        }
        swing = nil
        nods = nods.filter { time - $0 < window } + [time]
        guard nods.count >= 2 else { return false }
        nods = []
        quietUntil = time + pause
        return true
    }
}
