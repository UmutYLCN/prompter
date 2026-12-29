import Foundation
import Carbon

final class HotKeyManager {
    enum Action: UInt32, CaseIterable {
        case togglePlay = 1
        case speedUp = 2
        case speedDown = 3
        case rewind = 4
        case forward = 5
        case toggleClickThrough = 6
        case toggleVisibility = 7
        case resetToTop = 8
        case opacityDown = 9
        case opacityUp = 10
        case openEditor = 11
        case snapToCamera = 12

        var keyCode: UInt32 {
            switch self {
            case .togglePlay: return UInt32(kVK_Space)
            case .speedUp: return UInt32(kVK_UpArrow)
            case .speedDown: return UInt32(kVK_DownArrow)
            case .rewind: return UInt32(kVK_LeftArrow)
            case .forward: return UInt32(kVK_RightArrow)
            case .toggleClickThrough: return UInt32(kVK_ANSI_L)
            case .toggleVisibility: return UInt32(kVK_ANSI_H)
            case .resetToTop: return UInt32(kVK_ANSI_R)
            case .opacityDown: return UInt32(kVK_ANSI_LeftBracket)
            case .opacityUp: return UInt32(kVK_ANSI_RightBracket)
            case .openEditor: return UInt32(kVK_ANSI_E)
            case .snapToCamera: return UInt32(kVK_ANSI_C)
            }
        }
    }

    private static let signature: OSType = 0x50524D50 // 'PRMP'

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private let onAction: (Action) -> Void

    init(onAction: @escaping (Action) -> Void) {
        self.onAction = onAction
        registerEventHandler()
        registerAllHotKeys()
    }

    deinit {
        unregisterAll()
    }

    private func registerEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event = event, let userData = userData else {
                return noErr
            }

            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )

            guard status == noErr,
                  hotKeyID.signature == HotKeyManager.signature,
                  let action = HotKeyManager.Action(rawValue: hotKeyID.id) else {
                return noErr
            }

            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                manager.onAction(action)
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )
    }

    private func registerAllHotKeys() {
        let modifiers = UInt32(controlKey | shiftKey)

        for action in Action.allCases {
            var hotKeyRef: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: action.rawValue)
            let status = RegisterEventHotKey(
                action.keyCode,
                modifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &hotKeyRef
            )
            if status == noErr, let ref = hotKeyRef {
                hotKeyRefs.append(ref)
            }
        }
    }

    private func unregisterAll() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }
}
