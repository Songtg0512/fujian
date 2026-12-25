import Foundation

/// Three-part semantic version (`v1.3.0` / `1.4.0`) used for comparing installed app builds against GitHub Releases.
public struct SemanticVersion: Comparable, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let rawTag: String
    public let components: [Int]
    public let prerelease: String?

    public init?(parsing raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withoutPrefix: String
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            withoutPrefix = String(trimmed.dropFirst())
        } else {
            withoutPrefix = trimmed
        }

        let dashParts = withoutPrefix.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard let corePart = dashParts.first, !corePart.isEmpty else { return nil }

        let numericStrings = corePart.split(separator: ".", omittingEmptySubsequences: false)
        guard !numericStrings.isEmpty else { return nil }

        var parsedNumbers: [Int] = []
        for segment in numericStrings {
            guard let num = Int(segment), num >= 0 else { return nil }
            parsedNumbers.append(num)
        }
        while parsedNumbers.count < 3 {
            parsedNumbers.append(0)
        }

        self.rawTag = trimmed.hasPrefix("v") || trimmed.hasPrefix("V") ? "v\(corePart)" : "v\(corePart)"
        self.components = parsedNumbers
        if dashParts.count > 1, !dashParts[1].isEmpty {
            self.prerelease = String(dashParts[1])
        } else {
            self.prerelease = nil
        }
    }

    public var displayVersion: String {
        components.prefix(3).map(String.init).joined(separator: ".")
    }

    public var normalizedTag: String {
        if let prerelease {
            return "v\(displayVersion)-\(prerelease)"
        }
        return "v\(displayVersion)"
    }

    public var description: String {
        normalizedTag
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for idx in 0..<count {
            let l = idx < lhs.components.count ? lhs.components[idx] : 0
            let r = idx < rhs.components.count ? rhs.components[idx] : 0
            if l != r { return l < r }
        }
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (.some, nil): return true   // 1.4.0-beta < 1.4.0
        case (nil, .some): return false
        case (.some(let lp), .some(let rp)): return lp < rp
        }
    }
}

/// Decoded payload from `https://api.github.com/repos/Songtg0512/fujian/releases/latest`.
public struct GitHubReleaseManifest: Codable, Equatable, Sendable {
    public struct Asset: Codable, Equatable, Sendable {
        public let name: String
        public let size: Int64
        public let browserDownloadURL: URL

        enum CodingKeys: String, CodingKey {
            case name
            case size
            case browserDownloadURL = "browser_download_url"
        }
    }

    public let tagName: String
    public let name: String?
    public let body: String?
    public let htmlURL: URL
    public let draft: Bool
    public let prerelease: Bool
    public let publishedAt: String?
    public let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case draft
        case prerelease
        case publishedAt = "published_at"
        case assets
    }

    public var semanticVersion: SemanticVersion? {
        SemanticVersion(parsing: tagName)
    }

    /// Preferred `.zip` bundle asset for automatic in-place extraction and replacement.
    public var preferredZipAsset: Asset? {
        assets.first(where: { $0.name.lowercased().hasSuffix("-universal.zip") })
            ?? assets.first(where: { $0.name.lowercased().hasSuffix(".zip") })
    }

    /// Preferred `.dmg` disk image asset for manual installation fallback.
    public var preferredDmgAsset: Asset? {
        assets.first(where: { $0.name.lowercased().hasSuffix("-universal.dmg") })
            ?? assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") })
    }

    /// Optional `SHA256SUMS.txt` asset published by `package-release.sh`.
    public var checksumAsset: Asset? {
        assets.first(where: { $0.name == "SHA256SUMS.txt" })
    }

    /// Extracts concise feature/changelog lines from the GitHub Release Markdown body,
    /// stripping trailing installation instructions and raw SHA-256 blocks.
    public var cleanReleaseNotes: String {
        guard let raw = body?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return "包含功能优化与体验改进。"
        }
        let lines = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")

        var kept: [String] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("## 浮笺") || trimmed.hasPrefix("> 浮生半日") {
                continue
            }
            if trimmed.hasPrefix("### 下载与安装") || trimmed.hasPrefix("### SHA-256") {
                break
            }
            kept.append(line)
        }

        while kept.first?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            kept.removeFirst()
        }
        while kept.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            kept.removeLast()
        }
        let joined = kept.joined(separator: "\n")
        return joined.isEmpty ? raw : joined
    }

    /// Parses `shasum -a 256` output (`<64-hex>  <filename>`) for a target asset name.
    public static func parseSHA256Checksum(from checksumContent: String, forAssetName assetName: String) -> String? {
        let lines = checksumContent.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "*" })
            guard parts.count >= 2 else { continue }
            let hashCandidate = String(parts[0]).lowercased()
            let fileCandidate = String(parts[1])
            guard hashCandidate.count == 64,
                  hashCandidate.allSatisfy({ $0.isHexDigit }) else {
                continue
            }
            if fileCandidate == assetName || URL(fileURLWithPath: fileCandidate).lastPathComponent == assetName {
                return hashCandidate
            }
        }
        return nil
    }
}
