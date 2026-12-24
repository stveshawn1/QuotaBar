import AppKit
import SwiftUI

/// Animated companion pet view that plays the exact frame timings from the Codex 8x9 atlas.
struct PetSpriteView: View {
    let atlas: PetSpriteAtlas?
    let state: PetAnimationState
    var size: CGSize = CGSize(width: 34, height: 36)
    var onTap: () -> Void = {}
    var onHoverChange: (Bool) -> Void = { _ in }

    @State private var frameIndex: Int = 0
    @State private var isHovered: Bool = false
    @State private var isPressed: Bool = false
    @State private var timer: Timer?

    var body: some View {
        Button {
            onTap()
        } label: {
            ZStack {
                if let atlas, let img = currentImage(from: atlas) {
                    Image(nsImage: img)
                        .interpolation(.high)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: size.width, height: size.height)
                } else {
                    // Graceful built-in fallback mascot when no ~/.codex/pets spritesheet is installed.
                    fallbackIcon
                        .font(.system(size: size.width * 0.52, weight: .semibold))
                        .foregroundStyle(fallbackColor)
                        .frame(width: size.width, height: size.height)
                }
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isHovered ? Color.white.opacity(0.14) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isHovered ? Color.white.opacity(0.24) : Color.clear, lineWidth: 0.75)
            )
            .scaleEffect(isPressed ? 0.90 : (isHovered ? 1.09 : 1.0))
            .offset(y: isHovered ? -1.0 : 0)
            .animation(.spring(response: 0.24, dampingFraction: 0.65), value: isHovered)
            .animation(.spring(response: 0.16, dampingFraction: 0.6), value: isPressed)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressTrackingButtonStyle(isPressed: $isPressed))
        .onHover { hovering in
            isHovered = hovering
            onHoverChange(hovering)
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .onAppear { startAnimationLoop() }
        .onDisappear { stopAnimationLoop() }
        .onChange(of: state) { _, _ in
            frameIndex = 0
            startAnimationLoop()
        }
    }

    private func currentImage(from atlas: PetSpriteAtlas) -> NSImage? {
        let frames = atlas.frames(for: state)
        guard !frames.isEmpty else { return nil }
        return frames[frameIndex % frames.count]
    }

    @ViewBuilder private var fallbackIcon: some View {
        switch state {
        case .running: Image(systemName: "bolt.heart.fill")
        case .failed:  Image(systemName: "exclamationmark.triangle.fill")
        case .jumping: Image(systemName: "sparkles")
        default:       Image.companion.resizable().frame(width: size.width * 0.7, height: size.height * 0.7)
        }
    }

    private var fallbackColor: Color {
        switch state {
        case .failed:  return Color(red: 0.98, green: 0.38, blue: 0.38)
        case .running: return Color(red: 0.35, green: 0.75, blue: 1.0)
        default:       return Color(hex: 0x48D5D1)
        }
    }

    private func startAnimationLoop() {
        stopAnimationLoop()
        guard atlas != nil else { return }
        scheduleNextFrame()
    }

    private func scheduleNextFrame() {
        let durations = state.frameDurationsMs
        guard !durations.isEmpty else { return }
        let ms = durations[frameIndex % durations.count]
        timer = Timer.scheduledTimer(withTimeInterval: Double(ms) / 1000.0, repeats: false) { _ in
            Task { @MainActor in
                frameIndex = (frameIndex + 1) % durations.count
                scheduleNextFrame()
            }
        }
    }

    private func stopAnimationLoop() {
        timer?.invalidate()
        timer = nil
    }
}

/// Captures tactile press state without stealing focus or adding macOS default button chrome.
struct PressTrackingButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, newValue in
                isPressed = newValue
            }
    }
}
