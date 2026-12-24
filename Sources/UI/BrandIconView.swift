import AppKit
import SwiftUI

/// Loads and caches bundled official brand icons from `QuotaBar.app/Contents/Resources/Icons/`.
@MainActor
private final class BrandIconCache {
    static let shared = BrandIconCache()

    struct CachedIcon {
        let image: NSImage
        let isTemplate: Bool
    }

    private var cache: [String: CachedIcon?] = [:]

    private let aliasMap: [String: String] = [
        "openai": "codex",
        "anthropic": "claude",
        "claudeplatform": "claude",
        "trae": "traecn",
        "qwen": "qwencloud",
        "alibabatokenplan": "alibaba",
        "moonshot": "kimi",
        "xai": "grok",
        "opencodego": "opencode"
    ]

    func icon(for providerID: String) -> CachedIcon? {
        let rawKey = providerID.lowercased()
        let key = aliasMap[rawKey] ?? rawKey

        if let hit = cache[key] {
            return hit
        }

        let loaded = loadFromBundle(key: key)
        cache[key] = loaded
        return loaded
    }

    private func loadFromBundle(key: String) -> CachedIcon? {
        let customDir = ProcessInfo.processInfo.environment["QUOTABAR_ICONS_DIR"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }

        func findURL(name: String, ext: String) -> URL? {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Icons") {
                return url
            }
            if let customDir {
                let candidate = customDir.appendingPathComponent("\(name).\(ext)")
                if FileManager.default.fileExists(atPath: candidate.path) {
                    return candidate
                }
            }
            return nil
        }

        // 1. Prefer full-color official Brand-ProviderIcon (.png / .svg)
        for ext in ["png", "svg"] {
            if let url = findURL(name: "Brand-ProviderIcon-\(key)", ext: ext),
               let img = NSImage(contentsOf: url) {
                img.isTemplate = false
                return CachedIcon(image: img, isTemplate: false)
            }
        }

        // 2. Fallback to crisp official monochrome template SVG (tinted in brand color on dark glass)
        if let url = findURL(name: "ProviderIcon-\(key)", ext: "svg"),
           let img = NSImage(contentsOf: url) {
            img.isTemplate = true
            return CachedIcon(image: img, isTemplate: true)
        }

        return nil
    }
}

/// Official brand icon view for mainstream AI coding harnesses and model subscriptions.
struct BrandIconView: View {
    let providerID: String
    var size: CGFloat = 15

    var body: some View {
        let id = providerID.lowercased()
        if let cached = BrandIconCache.shared.icon(for: id) {
            if cached.isTemplate {
                Image(nsImage: cached.image)
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .foregroundStyle(templateTint(for: id))
                    .frame(width: size, height: size)
            } else {
                Image(nsImage: cached.image)
                    .renderingMode(.original)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            }
        } else {
            FallbackMonogramBadge(providerID: id, size: size)
        }
    }

    private func templateTint(for id: String) -> Color {
        switch id {
        case "cursor", "opencode", "grok", "xai", "ollama":
            return .white.opacity(0.92)
        default:
            return Color(hex: ProviderRegistry.metadata(for: id).accentHex)
        }
    }
}

private struct FallbackMonogramBadge: View {
    let providerID: String
    let size: CGFloat

    var body: some View {
        let meta = ProviderRegistry.metadata(for: providerID)
        let letter = String(meta.displayName.prefix(1)).uppercased()
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color(hex: meta.accentHex).opacity(0.24))
            Text(letter)
                .font(.system(size: size * 0.60, weight: .bold, design: .rounded))
                .foregroundStyle(Color(hex: meta.accentHex))
        }
        .frame(width: size, height: size)
    }
}

extension Image {
    @MainActor static var companion: Image {
        guard let icon = BrandIconCache.shared.icon(for: "companion") else {
            return Image(systemName: "cat")
        }
        return Image(nsImage: icon.image).renderingMode(.template)
    }
}
