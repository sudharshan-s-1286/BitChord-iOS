import Foundation
import XCTest
@testable import VersionAlignment

/// An in-memory playback cache: renditions per video id.
final class FakeRenditionProvider: VersionRenditionProvider, @unchecked Sendable {
    private let lock = NSLock()
    private var byVideo: [String: [VersionRendition]] = [:]

    func set(_ renditions: [VersionRendition], for videoId: String) {
        lock.lock()
        byVideo[videoId] = renditions
        lock.unlock()
    }

    func renditions(of uri: URL) -> [VersionRendition] {
        lock.lock()
        defer { lock.unlock() }
        let videoId = URLComponents(url: uri, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "v" }?.value ?? ""
        return byVideo[videoId] ?? []
    }

    func cacheKey(of uri: URL) -> String {
        URLComponents(url: uri, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "v" }?.value ?? uri.absoluteString
    }

    /// A rendition backed by `file`, holding `fraction` of it.
    static func rendition(key: String, file: URL, cachedFraction: Double = 1) throws -> VersionRendition {
        let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.int64Value ?? 0
        return VersionRendition(key: key, contentLength: size, cachedPrefix: Int64(Double(size) * cachedFraction), fileURL: file)
    }
}

func XCTUnwrapAsync<T>(_ value: @autoclosure () async throws -> T?, file: StaticString = #filePath, line: UInt = #line) async throws -> T {
    let result = try await value()
    return try XCTUnwrap(result, file: file, line: line)
}

final class PatchCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
}
