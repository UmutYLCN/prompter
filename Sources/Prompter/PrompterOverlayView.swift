import AppKit
import SwiftUI

private struct ContentHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct PrompterOverlayView: View {
    @ObservedObject var state: PrompterState
    weak var panel: PrompterPanel?

    @State private var resizeStartFrame: NSRect?

    var body: some View {
        ZStack(alignment: .top) {
            // Translucent background container
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(state.isClickThrough ? state.backgroundOpacity : max(0.005, state.backgroundOpacity)))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            state.isClickThrough
                                ? Color.clear
                                : Color.white.opacity(0.22),
                            lineWidth: 1
                        )
                )

            if !state.isClickThrough {
                WindowDragArea()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            // Main content
            VStack(spacing: 0) {
                if !state.isClickThrough {
                    ZStack {
                        WindowDragArea()
                        Capsule()
                            .fill(Color.white.opacity(0.32))
                            .frame(width: 38, height: 4)
                            .allowsHitTesting(false)
                    }
                    .frame(height: 14)
                    .frame(maxWidth: .infinity)
                    .help("Konumu değiştirmek için sürükle")
                }

                // Top progress line
                GeometryReader { barGeo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(state.isClickThrough ? 0.08 : 0.14))
                        Capsule()
                            .fill(
                                state.isInvisibleToCapture
                                    ? Color.green.opacity(0.85)
                                    : Color.orange.opacity(0.90)
                            )
                            .frame(width: max(0, barGeo.size.width * state.scrollProgress))
                    }
                }
                .frame(height: 2.5)
                .padding(.horizontal, 14)
                .padding(.top, state.isClickThrough ? 7 : 1)

                // Scrolling viewport
                GeometryReader { viewport in
                    ZStack(alignment: .top) {
                        scrollingText(viewportHeight: viewport.size.height)
                            .mask(verticalFadeMask)

                        if state.showReadingGuide {
                            readingGuide(viewportHeight: viewport.size.height)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .clipped()
                    .overlay {
                        if !state.isClickThrough {
                            WindowDragArea()
                        }
                    }
                    .onAppear {
                        state.viewportHeight = viewport.size.height
                    }
                    .onChange(of: viewport.size.height) { _, newHeight in
                        state.viewportHeight = newHeight
                    }
                }
                .padding(.bottom, state.isClickThrough ? 8 : 4)

                // Bottom HUD controls (hidden in Ghost / Click-Through mode)
                if !state.isClickThrough {
                    hudControlBar
                        .padding(.horizontal, 10)
                        .padding(.bottom, 8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Transient Toast Pill (top-right)
            if let toast = state.toastMessage {
                HStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.78))
                                .overlay(
                                    Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                                )
                        )
                        .padding(.top, 12)
                        .padding(.trailing, 12)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
                .allowsHitTesting(false)
            }

            // Custom resize grip at bottom-right when unlocked
            if !state.isClickThrough {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        ResizeGripView()
                            .frame(width: 18, height: 18)
                            .padding(3)
                            .gesture(
                                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                                    .onChanged { value in
                                        guard let panel = panel else { return }
                                        if resizeStartFrame == nil {
                                            resizeStartFrame = panel.frame
                                        }
                                        if let start = resizeStartFrame {
                                            panel.resizeFromBottomRight(
                                                deltaWidth: value.translation.width,
                                                deltaHeight: value.translation.height,
                                                startFrame: start
                                            )
                                        }
                                    }
                                    .onEnded { _ in
                                        resizeStartFrame = nil
                                    }
                            )
                            .help("Boyutlandırmak için sürükle")
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.16), value: state.isClickThrough)
        .animation(.easeInOut(duration: 0.18), value: state.toastMessage)
    }

    @ViewBuilder
    private func scrollingText(viewportHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
                .frame(height: viewportHeight * 0.24)

            Text(state.scriptText.isEmpty ? "Metin girmek için 'Metin ve Ayarlar' (⌃⇧E) düğmesine tıklayın." : state.scriptText)
                .font(.system(size: state.fontSize, weight: .medium))
                .lineSpacing(state.lineSpacing)
                .foregroundStyle(state.textColorPreset.color.opacity(state.textOpacity))
                .shadow(color: .black.opacity(0.88), radius: 3, x: 0, y: 1)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, state.horizontalPadding)

            Spacer()
                .frame(height: viewportHeight * 0.72)
        }
        .background(
            GeometryReader { contentGeo in
                Color.clear
                    .preference(key: ContentHeightPreferenceKey.self, value: contentGeo.size.height)
            }
        )
        .onPreferenceChange(ContentHeightPreferenceKey.self) { height in
            state.contentHeight = height
        }
        .scaleEffect(x: state.isMirrored ? -1 : 1, y: 1)
        .offset(y: -state.scrollOffset)
    }

    private var verticalFadeMask: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .white, location: 0.12),
                .init(color: .white, location: 0.82),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    @ViewBuilder
    private func readingGuide(viewportHeight: CGFloat) -> some View {
        let guideHeight = max(30, CGFloat(state.fontSize) * 1.45)
        let topOffset = max(0, viewportHeight * 0.24 - 4)

        HStack(spacing: 0) {
            Text("▸")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.green.opacity(0.85))
                .padding(.leading, 8)
            Spacer()
            Text("◂")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.green.opacity(0.85))
                .padding(.trailing, 8)
        }
        .frame(height: guideHeight)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .padding(.horizontal, 4)
        .padding(.top, topOffset)
        .allowsHitTesting(false)
    }

    private var hudControlBar: some View {
        HStack(spacing: 8) {
            // Privacy status badge
            Button {
                state.toggleInvisibleToCapture()
            } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(state.isInvisibleToCapture ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(state.isInvisibleToCapture ? "Gizli" : "Görünür")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(state.isInvisibleToCapture ? Color.green.opacity(0.95) : Color.orange)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill((state.isInvisibleToCapture ? Color.green : Color.orange).opacity(0.16))
                )
            }
            .buttonStyle(.plain)
            .help(state.isInvisibleToCapture ? "Ekran paylaşımında ve kayıtta GİZLİ" : "Dikkat: Ekran paylaşımında GÖRÜNÜR (tıkla gizle)")

            Divider()
                .frame(height: 16)
                .overlay(Color.white.opacity(0.2))

            // Play/Pause
            Button {
                state.togglePlay()
            } label: {
                Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 24, height: 22)
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Başlat / Duraklat (⌃⇧Space)")

            // Reset
            Button {
                state.resetToTop()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Başa Sar (⌃⇧R)")

            // Speed controls
            HStack(spacing: 3) {
                Button {
                    state.adjustSpeed(by: -8)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 18, height: 20)
                }
                .buttonStyle(HUDIconButtonStyle())
                .help("Yavaşlat (⌃⇧↓)")

                Text("\(Int(state.scrollSpeed.rounded()))")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(minWidth: 24)
                    .help("Kaydırma hızı (px/sn)")

                Button {
                    state.adjustSpeed(by: 8)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 18, height: 20)
                }
                .buttonStyle(HUDIconButtonStyle())
                .help("Hızlandır (⌃⇧↑)")
            }

            Divider()
                .frame(height: 16)
                .overlay(Color.white.opacity(0.2))

            // Compact opacity slider
            HStack(spacing: 4) {
                Image(systemName: "circle.lefthalf.filled")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.75))
                Slider(value: $state.backgroundOpacity, in: 0.0...0.90)
                    .controlSize(.mini)
                    .frame(width: 68)
                Text("%\(Int((state.backgroundOpacity * 100).rounded()))")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 30, alignment: .trailing)
            }
            .help("Arka plan şeffaflığı (⌃⇧[ / ⌃⇧])")

            Spacer(minLength: 4)

            // Snap to camera
            Button {
                state.onSnapToCamera?()
            } label: {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 24, height: 22)
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Kameraya Hizala (⌃⇧C)")

            // Edit script & settings
            Button {
                state.onOpenEditor?()
            } label: {
                Image(systemName: "doc.text")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 24, height: 22)
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Metin ve Ayarlar (⌃⇧E)")

            // Ghost / Click-Through Lock Button
            Button {
                state.toggleClickThrough()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Kilitle (⌃⇧L)")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.accentColor.opacity(0.88))
                )
            }
            .buttonStyle(.plain)
            .help("Hayalet Mod: tıklamalar doğrudan arkadaki uygulamalara geçer (⌃⇧L)")
            .padding(.trailing, 10)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.black.opacity(0.64))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                )
        )
    }
}

private struct HUDIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.65 : 0.92))
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.22 : 0.10))
            )
    }
}

private struct ResizeGripView: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            let offsets: [CGFloat] = [5, 9.5, 14]
            for offset in offsets {
                path.move(to: CGPoint(x: size.width - offset, y: size.height - 2))
                path.addLine(to: CGPoint(x: size.width - 2, y: size.height - offset))
            }
            context.stroke(path, with: .color(.white.opacity(0.45)), lineWidth: 1.2)
        }
    }
}

private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragNSView {
        WindowDragNSView()
    }

    func updateNSView(_ nsView: WindowDragNSView, context: Context) {}
}

private final class WindowDragNSView: NSView {
    private var isDragging = false
    private var initialMouseLocation: NSPoint?
    private var initialWindowOrigin: NSPoint?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.001).cgColor
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.001).cgColor
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window = window, window.isMovable else { return }
        initialMouseLocation = NSEvent.mouseLocation
        initialWindowOrigin = window.frame.origin
        isDragging = true
        NSCursor.closedHand.push()
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging,
              let window = window,
              let startMouse = initialMouseLocation,
              let startOrigin = initialWindowOrigin else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - startMouse.x
        let dy = current.y - startMouse.y
        window.setFrameOrigin(NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        endDragIfNeeded(saveFrame: true)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            endDragIfNeeded(saveFrame: false)
        }
    }

    private func endDragIfNeeded(saveFrame: Bool) {
        guard isDragging else { return }
        isDragging = false
        initialMouseLocation = nil
        initialWindowOrigin = nil
        NSCursor.pop()
        if saveFrame {
            (window as? PrompterPanel)?.saveCurrentFrame()
        }
    }
}
