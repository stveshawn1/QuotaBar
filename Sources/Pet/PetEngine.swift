import AppKit
import CoreGraphics
import Foundation
import ImageIO

/// Matches the official Codex Pet 8x9 atlas specification (192x208 per cell).
enum PetAnimationState: Int, CaseIterable {
    case idle = 0
    case runningRight = 1
    case runningLeft = 2
    case waving = 3
    case jumping = 4
    case failed = 5
    case waiting = 6
    case running = 7
    case review = 8

    var frameDurationsMs: [Int] {
        switch self {
        case .idle:         return [280, 110, 110, 140, 140, 320]
        case .runningRight: return [120, 120, 120, 120, 120, 120, 120, 220]
        case .runningLeft:  return [120, 120, 120, 120, 120, 120, 120, 220]
        case .waving:       return [140, 140, 140, 280]
        case .jumping:      return [140, 140, 140, 140, 280]
        case .failed:       return [140, 140, 140, 140, 140, 140, 140, 240]
        case .waiting:      return [220, 160, 160, 160, 160, 280]
        case .running:      return [120, 120, 120, 120, 120, 220]
        case .review:       return [150, 150, 150, 150, 150, 280]
        }
    }

    var frameCount: Int { frameDurationsMs.count }
}

struct PetDescriptor: Identifiable, Equatable {
    let id: String
    let displayName: String
    let description: String
    let spritesheetURL: URL
}

/// Loads, slices, and Retina-downsamples a Codex-compatible 8x9 WebP/PNG pet spritesheet for ultra-low RAM.
final class PetSpriteAtlas {
    static let columns = 8
    static let rows = 9

    let descriptor: PetDescriptor
    private var framesByRow: [Int: [NSImage]] = [:]

    init?(descriptor: PetDescriptor) {
        self.descriptor = descriptor
        guard let source = CGImageSourceCreateWithURL(descriptor.spritesheetURL as CFURL, nil),
              let fullCG = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }

        let cellW = fullCG.width / Self.columns
        let cellH = fullCG.height / Self.rows
        guard cellW > 0, cellH > 0 else { return nil }

        // Downsample each frame to 96x104 (crisp 2.5x Retina for 34x36pt) so total memory stays tiny (~15MB).
        let targetW = min(cellW, 96)
        let targetH = min(cellH, 104)

        for state in PetAnimationState.allCases {
            var rowFrames: [NSImage] = []
            for col in 0..<state.frameCount {
                let rect = CGRect(
                    x: col * cellW,
                    y: state.rawValue * cellH,
                    width: cellW,
                    height: cellH
                )
                if let cropped = fullCG.cropping(to: rect),
                   let scaled = Self.downsample(cropped, width: targetW, height: targetH) {
                    let img = NSImage(cgImage: scaled, size: NSSize(width: targetW, height: targetH))
                    rowFrames.append(img)
                }
            }
            if !rowFrames.isEmpty {
                framesByRow[state.rawValue] = rowFrames
            }
        }
    }

    func frames(for state: PetAnimationState) -> [NSImage] {
        framesByRow[state.rawValue] ?? framesByRow[PetAnimationState.idle.rawValue] ?? []
    }

    private static func downsample(_ cgImage: CGImage, width: Int, height: Int) -> CGImage? {
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return cgImage
        }
        ctx.interpolationQuality = .high
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage() ?? cgImage
    }
}

/// Discovers installed pets from `~/.codex/pets/*/pet.json` (read-only, non-invasive).
enum PetDiscovery {
    private struct RawPetJSON: Decodable {
        let id: String?
        let displayName: String?
        let description: String?
        let spritesheetPath: String?
    }

    static func discoverInstalledPets() -> [PetDescriptor] {
        let petsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex/pets", isDirectory: true)
        guard let folders = try? FileManager.default.contentsOfDirectory(
            at: petsDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var result: [PetDescriptor] = []
        for folder in folders {
            let metaURL = folder.appendingPathComponent("pet.json")
            guard let data = try? Data(contentsOf: metaURL),
                  let raw = try? JSONDecoder().decode(RawPetJSON.self, from: data) else {
                continue
            }
            let spriteName = raw.spritesheetPath ?? "spritesheet.webp"
            let spriteURL = folder.appendingPathComponent(spriteName)
            guard FileManager.default.fileExists(atPath: spriteURL.path) else { continue }

            result.append(PetDescriptor(
                id: raw.id ?? folder.lastPathComponent,
                displayName: raw.displayName ?? folder.lastPathComponent,
                description: raw.description ?? "",
                spritesheetURL: spriteURL
            ))
        }
        return result.sorted { $0.displayName < $1.displayName }
    }
}
