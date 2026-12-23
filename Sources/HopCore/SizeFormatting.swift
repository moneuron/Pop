import Foundation

public enum SizeFormatting {
    /// Decimal units, exactly like Finder — the number users compare
    /// against; binary MiB read ~5% smaller and made every result look
    /// heavier than promised.
    public static func sizeText(_ bytes: Int64) -> String {
        let mb = Double(bytes) / 1_000_000
        if mb >= 1000 { return String(format: "%.1f GB", mb / 1000) }
        if mb >= 1 { return String(format: "%.1f MB", mb) }
        return String(format: "%.0f KB", Double(bytes) / 1000)
    }
}
