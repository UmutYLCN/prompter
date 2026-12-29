import AppKit
import SwiftUI

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var state: PrompterState!
    private var panel: PrompterPanel!
    private var editorWindow: NSWindow?
    private var menuBarController: MenuBarController!
    private var hotKeyManager: HotKeyManager!

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()

        state = PrompterState()
        panel = PrompterPanel(state: state)

        state.onWindowConfigChanged = { [weak self] in
            guard let self = self else { return }
            self.panel.applyState(self.state)
            self.editorWindow?.sharingType = self.state.isInvisibleToCapture ? .none : .readOnly
        }
        state.onSnapToCamera = { [weak self] in
            self?.panel.snapToCamera()
        }
        state.onOpenEditor = { [weak self] in
            self?.showEditorWindow()
        }

        menuBarController = MenuBarController(state: state)
        hotKeyManager = HotKeyManager { [weak self] action in
            self?.handleHotKey(action)
        }

        panel.applyState(state)

        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.prompter.stealth.openEditor"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.state.isOverlayVisible = true
                self.panel.applyState(self.state)
                self.showEditorWindow()
            }
        }

        if CommandLine.arguments.contains("--editor") {
            showEditorWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        state.isOverlayVisible = true
        panel.applyState(state)
        showEditorWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if sender === editorWindow {
            sender.orderOut(nil)
            return false
        }
        return true
    }

    private func handleHotKey(_ action: HotKeyManager.Action) {
        switch action {
        case .togglePlay:
            state.togglePlay()
        case .speedUp:
            state.adjustSpeed(by: 8)
        case .speedDown:
            state.adjustSpeed(by: -8)
        case .rewind:
            state.nudgeScroll(by: -90)
        case .forward:
            state.nudgeScroll(by: 90)
        case .toggleClickThrough:
            state.toggleClickThrough()
        case .toggleVisibility:
            state.toggleVisibility()
        case .resetToTop:
            state.resetToTop()
        case .opacityDown:
            state.adjustOpacity(by: -0.10)
        case .opacityUp:
            state.adjustOpacity(by: 0.10)
        case .openEditor:
            showEditorWindow()
        case .snapToCamera:
            panel.snapToCamera()
        }
    }

    private func showEditorWindow() {
        if editorWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 820, height: 580),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Prompter — Metin Düzenleyici ve Ayarlar"
            window.minSize = NSSize(width: 780, height: 540)
            window.isReleasedWhenClosed = false
            window.level = .floating
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
            window.delegate = self
            window.contentView = NSHostingView(rootView: EditorWindowView(state: state))
            editorWindow = window
        }

        guard let window = editorWindow else { return }
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            let w = min(window.frame.width, visible.width - 40)
            let h = min(window.frame.height, visible.height - 40)
            let x = visible.midX - w / 2
            let y = visible.midY - h / 2
            window.setFrame(NSRect(x: x, y: y, width: w, height: h), display: true)
        }
        window.sharingType = state.isInvisibleToCapture ? .none : .readOnly
        NSApp.activate(ignoringOtherApps: true)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // Application Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "Prompter'dan Çık",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit Menu (enables ⌘Z / ⌘X / ⌘C / ⌘V / ⌘A inside TextEditor)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Düzen")

        let undoItem = NSMenuItem(title: "Geri Al", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(undoItem)

        let redoItem = NSMenuItem(title: "Yinele", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(redoItem)

        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Kes", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Kopyala", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Yapıştır", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Tümünü Seç", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
