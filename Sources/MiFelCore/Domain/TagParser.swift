import Foundation

public enum TagParser {
    /// Extracts inline `#tags` supporting Unicode/Chinese letters, digits, `_`, `-`.
    /// Supports common Chinese & English punctuation delimiters while excluding URL fragments like `https://a.com/#section`.
    public static func extractInlineTags(from text: String) -> [String] {
        let pattern = #"(?:^|[\s（(\[【,，。；;、：:「『“《‘"])#([\p{L}\p{N}_\-]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return []
        }
        let nsText = text as NSString
        let range = NSRange(location: 0, length: nsText.length)
        var seen = Set<String>()
        var result: [String] = []
        for match in regex.matches(in: text, options: [], range: range) {
            guard match.numberOfRanges >= 2 else { continue }
            let tagRange = match.range(at: 1)
            guard tagRange.location != NSNotFound else { continue }
            let tag = nsText.substring(with: tagRange).trimmingCharacters(in: .whitespacesAndNewlines)
            if !tag.isEmpty && seen.insert(tag).inserted {
                result.append(tag)
            }
        }
        return result
    }

    public static func mergedTags(text: String, manualTags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tag in extractInlineTags(from: text) {
            if seen.insert(tag).inserted {
                result.append(tag)
            }
        }
        for raw in manualTags {
            var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            while cleaned.hasPrefix("#") {
                cleaned = String(cleaned.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if !cleaned.isEmpty && seen.insert(cleaned).inserted {
                result.append(cleaned)
            }
        }
        return result
    }
}
