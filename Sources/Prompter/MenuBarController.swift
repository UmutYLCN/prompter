import AppKit

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let state: PrompterState
    private let statusItem: NSStatusItem
    private let menu: NSMenu

    private let playPauseItem = NSMenuItem()
    private let resetItem = NSMenuItem()
    private let clickThroughItem = NSMenuItem()
    private let visibilityItem = NSMenuItem()
    private let stealthItem = NSMenuItem()
    private let opacityMenu = NSMenu(title: "Hızlı Şeffaflık")
    private var opacityItems: [(Double, NSMenuItem)] = []

    init(state: PrompterState) {
        self.state = state
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.menu = NSMenu()
        super.init()

        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "Prompter")
                ?? NSImage(systemSymbolName: "rectangle.on.rectangle.slash", accessibilityDescription: "Prompter")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Gizli Prompter"
        }

        buildMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    private func buildMenu() {
        playPauseItem.target = self
        playPauseItem.action = #selector(togglePlay)
        menu.addItem(playPauseItem)

        resetItem.title = "Başa Sar (⌃⇧R)"
        resetItem.target = self
        resetItem.action = #selector(resetToTop)
        menu.addItem(resetItem)

        menu.addItem(.separator())

        clickThroughItem.title = "Hayalet Mod / Tıklama Kilidi (⌃⇧L)"
        clickThroughItem.target = self
        clickThroughItem.action = #selector(toggleClickThrough)
        menu.addItem(clickThroughItem)

        visibilityItem.title = "Prompterı Göster (⌃⇧H)"
        visibilityItem.target = self
        visibilityItem.action = #selector(toggleVisibility)
        menu.addItem(visibilityItem)

        stealthItem.title = "Ekran Paylaşımında Gizli (Google Meet)"
        stealthItem.target = self
        stealthItem.action = #selector(toggleStealth)
        menu.addItem(stealthItem)

        menu.addItem(.separator())

        let opacityParent = NSMenuItem(title: "Hızlı Şeffaflık", action: nil, keyEquivalent: "")
        let presets: [Double] = [0.0, 0.25, 0.45, 0.65, 0.85]
        for value in presets {
            let pct = Int((value * 100).rounded())
            let item = NSMenuItem(
                title: "%\(pct)",
                action: #selector(selectOpacityPreset(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = value
            opacityMenu.addItem(item)
            opacityItems.append((value, item))
        }
        opacityParent.submenu = opacityMenu
        menu.addItem(opacityParent)

        let snapItem = NSMenuItem(title: "Kameraya Hizala (⌃⇧C)", action: #selector(snapToCamera), keyEquivalent: "")
        snapItem.target = self
        menu.addItem(snapItem)

        let editorItem = NSMenuItem(title: "Metin Düzenleyici ve Ayarlar… (⌃⇧E)", action: #selector(openEditor), keyEquivalent: "")
        editorItem.target = self
        menu.addItem(editorItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Çıkış", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    func menuWillOpen(_ menu: NSMenu) {
        playPauseItem.title = state.isPlaying ? "Duraklat (⌃⇧Space)" : "Oynat (⌃⇧Space)"
        clickThroughItem.state = state.isClickThrough ? .on : .off
        visibilityItem.state = state.isOverlayVisible ? .on : .off
        stealthItem.state = state.isInvisibleToCapture ? .on : .off

        for (value, item) in opacityItems {
            item.state = abs(state.backgroundOpacity - value) < 0.04 ? .on : .off
        }
    }

    @objc private func togglePlay() {
        state.togglePlay()
    }

    @objc private func resetToTop() {
        state.resetToTop()
    }

    @objc private func toggleClickThrough() {
        state.toggleClickThrough()
    }

    @objc private func toggleVisibility() {
        state.toggleVisibility()
    }

    @objc private func toggleStealth() {
        state.toggleInvisibleToCapture()
    }

    @objc private func selectOpacityPreset(_ sender: NSMenuItem) {
        if let value = sender.representedObject as? Double {
            state.setOpacity(value)
        }
    }

    @objc private func snapToCamera() {
        state.onSnapToCamera?()
    }

    @objc private func openEditor() {
        state.onOpenEditor?()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
