/*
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

import BitChordCore
import Foundation
import UniformTypeIdentifiers

/// Fetches a remote audio asset to a temporary file so AVAssetReader, which refuses non-local
/// URLs, can decode it.
///
/// Networking goes through the injected `URLSession`, so tests can stub it. `maxBytes` bounds the
/// download to the opening of the file — enough for a head region of any container that keeps its
/// index up front (MP3, ADTS, fast-start M4A, YouTube's fragmented M4A).
///
/// A resolved YouTube stream needs two things from its caller that this module cannot know:
/// `headers`, the resolver's `mediaHeaders`, which have to go out on every media request or the
/// server refuses or truncates the response; and `patchHead`, which the app wires to
/// StreamResolution's `YouTubeMP4InitSegment.patchDurations(in:)`, because AVFoundation reports
/// YouTube's fragmented AAC at twice its real length unless the `moov` durations are zeroed. The
/// patch is applied to the opening of the downloaded copy before anything reads it.
public struct VersionRemoteAudioFetcher: Sendable {
    /// How much of the opening ``patchHead`` is handed: a fragmented `moov` is well under this.
    public static let patchWindowBytes = 1_024 * 1_024

    public var session: URLSession
    public var directory: URL
    public var maxBytes: Int64?
    public var headers: [String: String]
    public var patchHead: (@Sendable (inout Data) -> Void)?

    public init(
        session: URLSession = BitChordHTTP.session,
        directory: URL = FileManager.default.temporaryDirectory,
        maxBytes: Int64? = nil,
        headers: [String: String] = [:],
        patchHead: (@Sendable (inout Data) -> Void)? = nil
    ) {
        self.session = session
        self.directory = directory
        self.maxBytes = maxBytes
        self.headers = headers
        self.patchHead = patchHead
    }

    public enum FetchError: Error, Equatable {
        case httpStatus(Int)
        case empty
    }

    /// Downloads `url` (or its first ``maxBytes``) and returns the local file. The caller deletes it.
    public func localCopy(of url: URL) async throws -> URL {
        var request = URLRequest(url: url)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        if let maxBytes, maxBytes > 0 {
            request.setValue("bytes=0-\(maxBytes - 1)", forHTTPHeaderField: "Range")
        }
        let (downloaded, response) = try await session.download(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            try? FileManager.default.removeItem(at: downloaded)
            throw FetchError.httpStatus(http.statusCode)
        }
        // AVFoundation picks a parser from the extension, so the copy keeps the remote one, or
        // takes one from the response's MIME type when the URL has none (googlevideo's
        // `/videoplayback` has none).
        var fileExtension = url.pathExtension
        if fileExtension.isEmpty, let mime = response.mimeType,
           let type = UTType(mimeType: mime), let preferred = type.preferredFilenameExtension {
            fileExtension = preferred
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var destination = directory.appendingPathComponent("alignment-\(UUID().uuidString)")
        if !fileExtension.isEmpty { destination.appendPathExtension(fileExtension) }
        try FileManager.default.moveItem(at: downloaded, to: destination)
        let size = (try? FileManager.default.attributesOfItem(atPath: destination.path)[.size] as? NSNumber)?.int64Value ?? 0
        if size <= 0 {
            try? FileManager.default.removeItem(at: destination)
            throw FetchError.empty
        }
        if let patchHead {
            do {
                try Self.patchOpening(of: destination, with: patchHead)
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        }
        return destination
    }

    /// Hands the opening of `file` to `patch` and writes it back in place when it changed. The
    /// patch only rewrites header fields, so the length never changes.
    static func patchOpening(of file: URL, with patch: (inout Data) -> Void) throws {
        let handle = try FileHandle(forUpdating: file)
        defer { try? handle.close() }
        let original = try handle.read(upToCount: patchWindowBytes) ?? Data()
        var patched = original
        patch(&patched)
        guard patched != original, patched.count == original.count else { return }
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: patched)
    }
}
