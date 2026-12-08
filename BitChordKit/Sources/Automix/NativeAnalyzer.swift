/*
 * Ported from Orchard (https://github.com/SFG5453/Orchard).
 *
 * Copyright (C) 2026 SFG545 (original Orchard implementation)
 * Copyright (C) 2026 Kushagra Singh (BitChord adaptation)
 *
 * Orchard's original source is licensed under the GNU Affero General Public
 * License, version 3 or later. Per AGPLv3 section 13, this file is combined
 * here into BitChord -- a work licensed under the GNU General Public
 * License, version 3 or later -- and remains itself governed by the AGPLv3
 * as part of that combination.
 *
 * This program is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Affero
 * General Public License for more details.
 *
 * You should have received a copy of the GNU Affero General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import AutomixAnalyzer
import Foundation
import os

// Swift faces of the native analyzer (TrackFeatures.kt and the DSP analysis
// in the Android smart playback stack). On Android these wrap JNI and carry an
// `available` flag for a library that may fail to load; here the C++ is linked
// into the module, so it is always present and the flag is gone.

/// The CPU budget for Automix's background analysis, not its audible mix algorithm. Maps from
/// Core's Automix performance setting.
public enum AutomixAnalysisBudget: String, Sendable, CaseIterable {
    /// Analysis yields to decoding and playback (background QoS).
    case efficient
    case balanced
    case performance

    /// The queue priority analysis runs at. Efficient mode yields rather than competing for a core.
    ///
    /// Android runs efficient mode at `THREAD_PRIORITY_BACKGROUND` and the others at the default
    /// priority. The iOS equivalents are one step up from the literal names: `.background` QoS is
    /// throttled to the point of being deferred outright while the device is busy or the app is in
    /// the background, and an analysis that lands after the transition it was for is worth nothing.
    var qos: DispatchQoS {
        self == .efficient ? .utility : .userInitiated
    }
}

/// Whole-track envelope, structure and key analysis from the native DSP analyzer
/// (`AutomixAnalyzer/analyzer/audio_analysis.cpp`).
///
/// This answers "where does the music actually end, where can a transition enter and leave, how
/// loud is it there, and is anyone singing" — plus a beat grid from autocorrelation.
enum TrackFeatures {
    private static let logger = Logger(subsystem: "com.music.bitchord", category: "Automix")

    /// The rate the analyzer's window and hop constants assume, deliberately low, because envelope
    /// and structure work needs time resolution rather than bandwidth, and an eighth of the
    /// samples is an eighth of the work.
    static let sampleRate: Double = bc_automix_analysis_sample_rate()

    /// Analyses `samples`, which must be mono float PCM at ``sampleRate``.
    ///
    /// Nil when the analyzer declined the input or its output did not parse. Callers treat that as
    /// "no evidence", which the policy already degrades on.
    static func analyze(_ samples: [Float], durationSeconds: Double) -> Features? {
        if samples.isEmpty { return nil }
        let pointer = samples.withUnsafeBufferPointer { buffer in
            bc_automix_analyze_json(buffer.baseAddress, buffer.count, sampleRate, durationSeconds)
        }
        guard let pointer else { return nil }
        defer { bc_automix_free(pointer) }
        let data = Data(bytes: pointer, count: strlen(pointer))
        guard let features = parse(data) else {
            logger.warning("Could not parse analysis output")
            return nil
        }
        return features
    }

    /// The subset of the analyzer's output the transition policy reads.
    struct Features: Sendable, Equatable {
        var duration: Double
        var bpm: Double
        var beatInterval: Double
        var firstBeat: Double
        var beatConfidence: Double
        var key: String
        var keyConfidence: Double
        var audibleStartTime: Double
        var pickupTime: Double
        var introEndTime: Double
        var outroStartTime: Double
        var contentEndTime: Double
        var mixInTime: Double
        var mixOutTime: Double
        var vocalProbability: Double
        var downbeats: [Double]
        var phraseBoundaries: [Double]
        var vocalActivityMask: [Double]
        var energyCurve: [EnergySample]
        var lowEnergyCurve: [EnergySample]
        var mixInCandidates: [MixCandidate]
        var mixOutCandidates: [MixCandidate]
    }

    /// Parses the bridge's JSON with the same forgiveness as `JSONObject.optDouble`: a missing,
    /// null or non-finite scalar reads as 0, and array entries that are not finite are skipped.
    static func parse(_ data: Data) -> Features? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }

        func number(_ value: Any?) -> Double? {
            guard let value = value as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
            return value.doubleValue
        }
        func scalar(_ name: String) -> Double { number(root[name])?.orZero ?? 0 }
        func doubles(_ name: String) -> [Double] {
            guard let array = root[name] as? [Any] else { return [] }
            return array.compactMap { number($0) }.filter(\.isFinite)
        }
        func energyCurve(_ name: String) -> [EnergySample] {
            guard let array = root[name] as? [Any] else { return [] }
            return array.compactMap { entry in
                guard let point = entry as? [String: Any],
                      let time = number(point["t"]), let energy = number(point["e"]),
                      time.isFinite, energy.isFinite else { return nil }
                return EnergySample(time: time, energy: energy)
            }
        }
        func cuePoints(_ name: String) -> [MixCandidate] {
            guard let array = root[name] as? [Any] else { return [] }
            return array.compactMap { entry in
                guard let point = entry as? [String: Any], let time = number(point["t"]), time.isFinite else {
                    return nil
                }
                return MixCandidate(
                    time: time,
                    score: number(point["s"])?.orZero ?? 0,
                    type: point["y"] as? String ?? ""
                )
            }
        }

        return Features(
            duration: scalar("duration"),
            bpm: scalar("bpm"),
            beatInterval: scalar("beatInterval"),
            firstBeat: scalar("firstBeat"),
            beatConfidence: scalar("beatConfidence"),
            key: root["key"] as? String ?? "",
            keyConfidence: scalar("keyConfidence"),
            audibleStartTime: scalar("audibleStartTime"),
            pickupTime: scalar("pickupTime"),
            introEndTime: scalar("introEndTime"),
            outroStartTime: scalar("outroStartTime"),
            contentEndTime: scalar("contentEndTime"),
            mixInTime: scalar("mixInTime"),
            mixOutTime: scalar("mixOutTime"),
            vocalProbability: scalar("vocalProbability"),
            downbeats: doubles("downbeats"),
            phraseBoundaries: doubles("phraseBoundaries"),
            vocalActivityMask: doubles("vocalActivityMask"),
            energyCurve: energyCurve("energyCurve"),
            lowEnergyCurve: energyCurve("lowEnergyCurve"),
            mixInCandidates: cuePoints("mixInCandidates"),
            mixOutCandidates: cuePoints("mixOutCandidates")
        )
    }
}

/// Sample-rate conversion with the analyzer's anti-aliasing windowed-sinc filter
/// (`analyzer/resampler.cpp`).
///
/// A windowed-sinc conversion rather than decimation: dropping samples would fold everything
/// above the target Nyquist back into the band the analysis reads, and an aliased spectrum yields
/// a *wrong* tempo, key or beat grid rather than a noisy one, which the planner would then trust.
enum AutomixResampler {
    /// `samples` converted from `inputRate` to `outputRate`; the input unchanged when the rates
    /// already match, and nil when the input is empty or a rate is unusable.
    static func resample(_ samples: [Float], from inputRate: Double, to outputRate: Double) -> [Float]? {
        if samples.isEmpty || !(inputRate > 0) || !(outputRate > 0) { return nil }
        if abs(inputRate - outputRate) < 1e-6 { return samples }
        var produced = 0
        let pointer = samples.withUnsafeBufferPointer { buffer in
            bc_automix_resample(buffer.baseAddress, buffer.count, inputRate, outputRate, &produced)
        }
        guard let pointer, produced > 0 else { return nil }
        defer { bc_automix_free(pointer) }
        return Array(UnsafeBufferPointer(start: pointer, count: produced))
    }
}

