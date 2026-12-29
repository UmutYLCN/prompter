import AppKit
import SwiftUI

final class PrompterPanel: NSPanel {
    private static let frameDefaultsKey = "prompter.panelFrame"
    private static let defaultSize = NSSize(width: 680, height: 220)

    private weak var prompterState: PrompterState?
    private var frameObservers: [NSObjectProtocol] = []
    private var scrollMonitor: Any?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(state: PrompterState) {
        self.prompterState = state
        let initialRect = Self.loadSavedFrame() ?? Self.cameraCenteredFrame(size: Self.defaultSize)

        super.init(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = true
        isMovableByWindowBackground = false
        minSize = NSSize(width: 380, height: 120)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false

        let hostingView = NSHostingView(rootView: PrompterOverlayView(state: state, panel: self))
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        contentView = hostingView

        applyState(state)
        observeFrameChanges()
        installScrollMonitor()
    }

    deinit {
        for observer in frameObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        if let monitor = scrollMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    func applyState(_ state: PrompterState) {
        sharingType = state.isInvisibleToCapture ? .none : .readOnly
        ignoresMouseEvents = state.isClickThrough
        isMovable = !state.isClickThrough
        isMovableByWindowBackground = false

        if state.isOverlayVisible {
            orderFrontRegardless()
            // Re-assert sharingType after ordering front for maximum safety on macOS compositors
            sharingType = state.isInvisibleToCapture ? .none : .readOnly
        } else {
            orderOut(nil)
        }
    }

    func saveCurrentFrame() {
        Self.saveFrame(frame)
    }

    func snapToCamera() {
        let target = Self.cameraCenteredFrame(size: frame.size)
        setFrame(target, display: true, animate: true)
        Self.saveFrame(target)
        prompterState?.showToast("Kameraya hizalandı")
    }

    func resizeFromBottomRight(deltaWidth: CGFloat, deltaHeight: CGFloat, startFrame: NSRect) {
        let newWidth = max(minSize.width, startFrame.width + deltaWidth)
        let newHeight = max(minSize.height, startFrame.height + deltaHeight)
        // Anchor top-left corner while resizing down-right
        let newOriginY = startFrame.maxY - newHeight
        let nextFrame = NSRect(x: startFrame.origin.x, y: newOriginY, width: newWidth, height: newHeight)
        setFrame(nextFrame, display: true, animate: false)
    }

    private func observeFrameChanges() {
        let center = NotificationCenter.default
        let moveObserver = center.addObserver(
            forName: NSWindow.didMoveNotification,
            object: self,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            Self.saveFrame(self.frame)
        }
        let resizeObserver = center.addObserver(
            forName: NSWindow.didResizeNotification,
            object: self,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            Self.saveFrame(self.frame)
        }
        frameObservers = [moveObserver, resizeObserver]
    }

    private func installScrollMonitor() {
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self = self,
                  event.window === self,
                  let state = self.prompterState,
                  !state.isClickThrough else {
                return event
            }
            let multiplier: CGFloat = event.hasPreciseScrollingDeltas ? 1.0 : 12.0
            let deltaY = event.scrollingDeltaY * multiplier
            // Natural scrolling feeling: scrolling up moves text down (offset decreases)
            Task { @MainActor in
                state.nudgeScroll(by: -deltaY)
            }
            return nil
        }
    }

    private static func cameraCenteredFrame(size: NSSize) -> NSRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let clampedWidth = min(size.width, visible.width - 24)
        let clampedHeight = min(size.height, visible.height - 24)
        let x = visible.midX - clampedWidth / 2
        let y = visible.maxY - clampedHeight - 8
        return NSRect(x: x, y: y, width: clampedWidth, height: clampedHeight)
    }

    private static func saveFrame(_ rect: NSRect) {
        UserDefaults.standard.set(NSStringFromRect(rect), forKey: frameDefaultsKey)
    }

    private static func loadSavedFrame() -> NSRect? {
        guard let str = UserDefaults.standard.string(forKey: frameDefaultsKey) else {
            return nil
        }
        let rect = NSRectFromString(str)
        guard rect.width >= 380, rect.height >= 120 else {
            return nil
        }
        // Make sure saved frame still intersects at least one connected screen
        let onScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(rect) }
        return onScreen ? rect : nil
    }
}
