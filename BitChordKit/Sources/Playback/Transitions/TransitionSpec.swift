import Foundation

// The plain-data description of one transition the engine executes: when it starts, how long the
// two tracks overlap, and how each deck's gain moves. The only transition is a standard
// equal-power crossfade; `CrossfadeController` executes it.

/// Low-pass and high-pass cutoffs for one side of a transition.
///
/// A low-pass at or above ``openHz`` and a high-pass at or below ``offHz`` are inaudible, so they
/// mean "not filtering" — the state both decks return to between transitions. Same limits as the
/// Android `TransitionFilterProcessor.OPEN_HZ` / `OFF_HZ`, so a DSP port reads them unchanged.
public struct TransitionFilterCutoffs: Hashable, Sendable {
    public var lowPassHz: Float
    public var highPassHz: Float

    public static let openHz: Float = 20_000
    public static let offHz: Float = 20
    public static let open = TransitionFilterCutoffs(lowPassHz: openHz, highPassHz: offHz)

    public init(lowPassHz: Float, highPassHz: Float) {
        self.lowPassHz = lowPassHz
        self.highPassHz = highPassHz
    }

    public var isOpen: Bool { lowPassHz >= Self.openHz && highPassHz <= Self.offHz }
}

/// How one deck's gain moves across the transition, as a function of progress 0…1.
public enum TransitionGainCurve: Hashable, Sendable {
    /// `sin(p·π/2)`. With ``equalPowerFall`` on the other deck, `rise² + fall² = 1` exactly, so two
    /// tracks fading past each other hold constant power and the blend has no dip in the middle —
    /// the standard crossfade law the Android controller moved to from `sqrt`.
    case equalPowerRise
    /// `cos(p·π/2)`.
    case equalPowerFall

    public func gain(at progress: Double) -> Float {
        let p = min(max(progress, 0), 1)
        switch self {
        case .equalPowerRise: return Float(sin(p * .pi / 2))
        case .equalPowerFall: return Float(cos(p * .pi / 2))
        }
    }
}

/// One transition, in the outgoing track's own timeline.
public struct TransitionSpec: Hashable, Sendable {
    /// Where in the outgoing track the incoming one starts sounding, in seconds.
    public var startTime: TimeInterval
    /// How long both are audible, in seconds (so a pause moves progress with the music rather than
    /// with the wall clock).
    public var overlap: TimeInterval
    public var outgoingGain: TransitionGainCurve
    public var incomingGain: TransitionGainCurve

    public init(
        startTime: TimeInterval,
        overlap: TimeInterval,
        outgoingGain: TransitionGainCurve = .equalPowerFall,
        incomingGain: TransitionGainCurve = .equalPowerRise
    ) {
        self.startTime = startTime
        self.overlap = overlap
        self.outgoingGain = outgoingGain
        self.incomingGain = incomingGain
    }

    /// Where the outgoing track's part of the transition ends.
    public var endTime: TimeInterval { startTime + overlap }

    /// The standard crossfade: equal-power, unfiltered, the incoming track from its first frame,
    /// timed so the fade ends exactly as the outgoing track does.
    public static func crossfade(endingAt end: TimeInterval, overlap: TimeInterval) -> TransitionSpec {
        TransitionSpec(startTime: end - overlap, overlap: overlap)
    }
}
