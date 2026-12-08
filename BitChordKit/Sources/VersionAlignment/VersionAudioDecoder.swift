/*
 * Modeled on Orchard's own AudioDecoder (https://github.com/SFG5453/Orchard)
 * by way of BitChord's Android AudioDecoder, with AVAssetReader standing in
 * for the platform MediaCodec path.
 *
 * Copyright (C) 2026 Kushagra Singh
 *
 * This program is free software: you can redistribute it and/or modify it
 * under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
 * General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import AVFoundation
import BitChordCore
import Foundation
import os
import UniformTypeIdentifiers

/// Decodes a region of a track to float PCM, for ``VersionAudioAligner``.
///
/// Only a region: the aligner reads each cut's opening, and decoding a whole album's worth of
/// audio to analyse forty-five seconds of it would cost battery for nothing.
///
/// A partially written file (a cached head still downloading) decodes up to within about a second
/// of where its bytes stop; see ``read(asset:track:start:end:sink:abort:)`` for why that takes a
/// second pass on iOS.
///
/// Everything here is best-effort. A container AVFoundation cannot parse (WebM/Opus among them —
/// the rendition provider should hand over an AAC/M4A, MP3, FLAC or ALAC copy), a region past the
/// end, a file that vanished — all return nil, and the caller falls back to no analysis.
///
/// Remote URLs work too: `AVAssetReader` refuses non-local assets, so a remote asset is fetched to
/// a temporary file first (see ``VersionRemoteAudioFetcher``) and deleted after decoding.
public enum VersionAudioDecoder {
    private static let logger = Logger(subsystem: "com.music.bitchord", category: "VersionAlignment")

    /// Where decode loops run. `copyNextSampleBuffer` decodes synchronously, so it belongs on a
    /// thread of its own rather than blocking Swift's cooperative pool for seconds at a time.
    private static let decodeQueue = DispatchQueue(
        label: "com.music.bitchord.alignment.decode",
        qos: .utility,
        attributes: .concurrent
    )

    /// Decoded mono PCM. `startSeconds` is where the first sample really sits on the track's
    /// timeline, which can be slightly before what was asked for.
    public struct MonoPCM: Sendable, Equatable {
        public var samples: [Float]
        public var sampleRate: Double
        public var startSeconds: Double

        public var durationSeconds: Double { sampleRate > 0 ? Double(samples.count) / sampleRate : 0 }
    }

    /// The audio duration the container advertises, without decoding it. Queue metadata isn't
    /// always trustworthy, so this is the fallback when a track's own duration is missing.
    public static func containerDuration(
        of url: URL,
        fetcher: VersionRemoteAudioFetcher = VersionRemoteAudioFetcher()
    ) async -> Double? {
        await withLocalCopy(of: url, fetcher: fetcher) { local in
            let asset = AVURLAsset(url: local)
            do {
                guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else { return nil }
                let seconds = try await asset.load(.duration).seconds
                return seconds.isFinite && seconds > 0 ? seconds : nil
            } catch {
                logger.debug("No readable duration in \(local.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
    }

    /// Decodes `start` to `end` seconds of `url`, downmixed to mono, at the container's own rate.
    ///
    /// `abort` is polled once per decoded buffer; answering true abandons the decode as if it had
    /// failed. A whole-track decode is the longest single thing analysis does and holds tens of
    /// megabytes while it runs, so a caller that no longer wants the answer wants it stopped.
    public static func decodeMono(
        _ url: URL,
        from start: Double = 0,
        to end: Double = .infinity,
        fetcher: VersionRemoteAudioFetcher = VersionRemoteAudioFetcher(),
        abort: @escaping @Sendable () -> Bool = { false }
    ) async -> MonoPCM? {
        let sink = MonoSink()
        guard let format = await decode(url, from: start, to: end, into: sink, fetcher: fetcher, abort: abort) else {
            return nil
        }
        return MonoPCM(samples: sink.samples, sampleRate: format.sampleRate, startSeconds: format.startSeconds)
    }

    // MARK: - Decode loop

    /// What a decode learned about its output, once it has run.
    struct DecodedFormat {
        var sampleRate: Double
        var startSeconds: Double
    }

    /// Reduces each decoded buffer as it arrives, so a whole-track decode never holds the
    /// interleaved multichannel audio at once — only what the caller actually keeps.
    class PCMSink: @unchecked Sendable {
        func consume(_ interleaved: UnsafeBufferPointer<Float>, channels: Int) {}
        /// Frames consumed so far.
        var frames: Int { 0 }
        var isEmpty: Bool { frames == 0 }
        /// How many AVAssetReaders this decode has constructed for a range. Constructing one
        /// parses the container and re-resolves the track — the cost the recovery pass bounds —
        /// and nothing else exposes it; the recovery tests are its only reader. Written and read
        /// on the decode queue, one decode per sink.
        var readerStarts = 0
    }

    /// Downmixes to mono: the mean of every channel.
    final class MonoSink: PCMSink, @unchecked Sendable {
        var samples: [Float] = []

        override func consume(_ interleaved: UnsafeBufferPointer<Float>, channels: Int) {
            let frames = interleaved.count / channels
            for frame in 0..<frames {
                var sum: Float = 0
                let base = frame * channels
                for channel in 0..<channels { sum += interleaved[base + channel] }
                samples.append(sum / Float(channels))
            }
        }

        override var frames: Int { samples.count }
    }

    /// Whether AVAssetReader can open `url` in place. `ipod-library://` asset URLs from the media
    /// library count as local; they are not network resources.
    static func isReadableInPlace(_ url: URL) -> Bool {
        url.isFileURL || url.scheme?.lowercased() == "ipod-library"
    }

    private static func withLocalCopy<T>(
        of url: URL,
        fetcher: VersionRemoteAudioFetcher,
        _ body: (URL) async -> T?
    ) async -> T? {
        if isReadableInPlace(url) { return await body(url) }
        let local: URL
        do {
            local = try await fetcher.localCopy(of: url)
        } catch {
            logger.debug("Could not fetch a remote asset for decoding: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        defer { try? FileManager.default.removeItem(at: local) }
        return await body(local)
    }

    /// Shared by the mono entry point so there is one read loop to get right.
    static func decode(
        _ url: URL,
        from start: Double,
        to end: Double,
        into sink: PCMSink,
        fetcher: VersionRemoteAudioFetcher = VersionRemoteAudioFetcher(),
        abort: @escaping @Sendable () -> Bool
    ) async -> DecodedFormat? {
        if !(end > start) { return nil }
        return await withLocalCopy(of: url, fetcher: fetcher) { local in
            let asset = AVURLAsset(url: local)
            let track: AVAssetTrack
            do {
                guard let first = try await asset.loadTracks(withMediaType: .audio).first else { return nil }
                track = first
            } catch {
                logger.debug("Could not open \(local.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
            let job = UncheckedSendable((asset, track, sink))
            return await withCheckedContinuation { continuation in
                decodeQueue.async {
                    let (asset, track, sink) = job.value
                    continuation.resume(returning: read(asset: asset, track: track, start: start, end: end, sink: sink, abort: abort))
                }
            }
        }
    }

    /// Length the recovery re-reads start at, and the ceiling they double up to.
    static let recoveryInitialChunkSeconds = 1.0
    static let recoveryMaxChunkSeconds = 16.0

    /// Floor for ``recoveryReaderBudget(from:to:)``: the start-ups a recovery pass may use before
    /// its range is even counted.
    static let recoveryMaxReaders = 64

    /// The most reader start-ups one recovery pass may use for `start..<end`.
    static func recoveryReaderBudget(from start: Double, to end: Double) -> Int {
        guard end.isFinite else { return recoveryMaxReaders }
        let range = max(0, end - start)
        let chunks = range / recoveryMaxChunkSeconds
        return chunks < Double(Int.max - recoveryMaxReaders) ? recoveryMaxReaders + Int(chunks) : Int.max
    }

    /// What one recovery re-read returned, reduced to what the schedule needs.
    struct RecoveryRead: Equatable {
        var aborted = false
        var finished = false
        var framesAdded = 0
        var decodedEnd: Double?
    }

    /// Walks the re-read ranges for a read that failed partway, calling `read` one range at a time.
    @discardableResult
    static func recover(
        from start: Double,
        to end: Double,
        sampleRate: Double,
        read: (_ start: Double, _ end: Double) -> RecoveryRead
    ) -> Bool {
        guard sampleRate > 0 else { return false }
        let budget = recoveryReaderBudget(from: start, to: end)
        var cursor = start
        var chunk = recoveryInitialChunkSeconds
        var readers = 0
        while cursor < end - 0.01, readers < budget {
            readers += 1
            let result = read(cursor, min(end, cursor + chunk))
            if result.aborted { return true }
            let advance = Double(result.framesAdded) / sampleRate
            let reached = result.decodedEnd ?? (cursor + advance)
            if advance < 0.01 {
                guard chunk > 1.0 else { return false }
                cursor = max(reached, cursor)
                chunk = 1.0
                continue
            }
            guard reached > cursor else { return false }
            cursor = reached
            chunk = result.finished ? min(chunk * 2, 16.0) : 1.0
        }
        if readers >= budget, cursor < end - 0.01 {
            logger.debug("Recovery stopped at its \(budget, privacy: .public)-reader budget")
        }
        return false
    }

    /// Reads `start..<end` into `sink`, recovering the tail of a file that stops partway.
    private static func read(
        asset: AVAsset,
        track: AVAssetTrack,
        start: Double,
        end: Double,
        sink: PCMSink,
        abort: () -> Bool
    ) -> DecodedFormat? {
        var state = ReadState()
        let outcome = readRange(asset: asset, track: track, start: start, end: end, sink: sink, state: &state, abort: abort)
        if outcome == .failed {
            let aborted = Self.recover(from: state.decodedEnd ?? max(0, start), to: end, sampleRate: state.sampleRate) { rangeStart, rangeEnd in
                let before = sink.frames
                let result = readRange(asset: asset, track: track, start: rangeStart, end: rangeEnd, sink: sink, state: &state, abort: abort)
                return RecoveryRead(
                    aborted: result == .aborted,
                    finished: result == .finished,
                    framesAdded: sink.frames - before,
                    decodedEnd: state.decodedEnd
                )
            }
            if aborted { return nil }
        }
        if outcome == .aborted { return nil }
        guard !sink.isEmpty, state.sampleRate > 0, let actualStart = state.actualStart else { return nil }
        return DecodedFormat(sampleRate: state.sampleRate, startSeconds: actualStart)
    }

    /// What the reads of one decode have learned so far.
    private struct ReadState {
        var channels = 0
        var sampleRate = 0.0
        var actualStart: Double?
        var decodedEnd: Double?
    }

    private enum RangeOutcome { case finished, failed, aborted, unopened }

    /// Frames at the front of a decoded buffer that the sink already holds.
    static func leadingOverlapFrames(
        presentation: Double,
        decodedEnd: Double?,
        sampleRate: Double,
        frames: Int
    ) -> Int {
        guard presentation.isFinite, let decodedEnd, presentation < decodedEnd, sampleRate > 0 else { return 0 }
        let overlap = (decodedEnd - presentation) * sampleRate
        if overlap >= Double(frames) { return frames }
        return overlap > 0 ? Int(overlap.rounded()) : 0
    }

    private static func readRange(
        asset: AVAsset,
        track: AVAssetTrack,
        start: Double,
        end: Double,
        sink: PCMSink,
        state: inout ReadState,
        abort: () -> Bool
    ) -> RangeOutcome {
        let reader: AVAssetReader
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            logger.debug("No reader: \(error.localizedDescription, privacy: .public)")
            return .unopened
        }
        sink.readerStarts += 1
        let startTime = CMTime(seconds: max(0, start), preferredTimescale: 1_000_000)
        let duration = end.isFinite
            ? CMTime(seconds: end - max(0, start), preferredTimescale: 1_000_000)
            : CMTime.positiveInfinity
        reader.timeRange = CMTimeRange(start: startTime, duration: duration)

        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsNonInterleaved: false,
            AVLinearPCMIsBigEndianKey: false,
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return .unopened }
        reader.add(output)
        guard reader.startReading() else {
            logger.debug("Reader would not start: \(reader.error?.localizedDescription ?? "unknown", privacy: .public)")
            return .unopened
        }

        var scratch: [Float] = []
        while true {
            if abort() {
                reader.cancelReading()
                return .aborted
            }
            guard let buffer = output.copyNextSampleBuffer() else { break }
            if let format = CMSampleBufferGetFormatDescription(buffer),
               let description = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee {
                if state.channels == 0 {
                    state.channels = Int(description.mChannelsPerFrame)
                    state.sampleRate = description.mSampleRate
                } else if Int(description.mChannelsPerFrame) != state.channels {
                    break
                }
            }
            let channels = state.channels
            if channels <= 0 { continue }
            guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let floats = CMBlockBufferGetDataLength(block) / MemoryLayout<Float>.stride
            let usable = floats - floats % channels
            if usable == 0 { continue }
            if scratch.count < floats { scratch = [Float](repeating: 0, count: floats) }
            let status = scratch.withUnsafeMutableBytes { bytes in
                CMBlockBufferCopyDataBytes(
                    block,
                    atOffset: 0,
                    dataLength: usable * MemoryLayout<Float>.stride,
                    destination: bytes.baseAddress!
                )
            }
            if status != kCMBlockBufferNoErr { continue }
            let presentation = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
            if state.actualStart == nil {
                state.actualStart = presentation.isFinite ? presentation : max(0, start)
            }
            let frames = usable / channels
            let leading = leadingOverlapFrames(
                presentation: presentation,
                decodedEnd: state.decodedEnd,
                sampleRate: state.sampleRate,
                frames: frames
            )
            let kept = usable - leading * channels
            if kept > 0 {
                scratch.withUnsafeBufferPointer { pointer in
                    sink.consume(UnsafeBufferPointer(rebasing: pointer[(leading * channels)..<usable]), channels: channels)
                }
            }
            if presentation.isFinite {
                let end = presentation + Double(frames) / state.sampleRate
                state.decodedEnd = max(state.decodedEnd ?? end, end)
            } else if let decodedEnd = state.decodedEnd {
                state.decodedEnd = decodedEnd + Double(frames) / state.sampleRate
            }
        }

        if reader.status == .failed {
            logger.debug("Reader stopped early: \(reader.error?.localizedDescription ?? "unknown", privacy: .public)")
            return .failed
        }
        return .finished
    }
}

/// Carries a value the compiler cannot prove Sendable across a queue hop whose ownership is
/// already exclusive: the decode loop is the only thing touching the reader, track and sink.
struct UncheckedSendable<Value>: @unchecked Sendable {
    let value: Value
    init(_ value: Value) { self.value = value }
}
