import Foundation

/// Mapeamento padrão no Omarchy: o do macOS (`ShortcutDefaults`) com os atalhos próprios do sistema trocados pelos do
/// Hyprland. `command` é a tecla Super e `option` é a Alt.
public enum OmarchyDefaults {
    public static let config = ShortcutConfig(
        modifiers: [.l1: [], .l2: [], .options: []],
        layers: [
            nil: baseLayer,
            .l1: ShortcutDefaults.config.layers[.l1] ?? [:],
            .l2: [
                .dpadLeft: chord(KeyChord.tab, [.command, .shift]),
                .dpadRight: chord(KeyChord.tab, [.command]),
                .dpadUp: chord(KeyChord.upArrow, [.command]),
                .dpadDown: chord(KeyChord.downArrow, [.command]),
                .triangle: chord(KeyChord.tab, [.option]),
            ],
            .options: optionsLayer,
        ]
    )

    public static let document = ShortcutsDocument(shortcuts: config, palette: PaletteDefaults.items)

    /// Equivalente dos atalhos de sistema do macOS, para um arquivo de configuração trazido do Mac; `nil` se não há.
    public static func chord(for shortcut: SystemShortcut) -> KeyChord? {
        switch shortcut {
        case .nextWindow: KeyChord(KeyChord.tab, [.option])
        case .missionControl: KeyChord(KeyChord.space, [.command])
        case .applicationWindows: KeyChord(KeyChord.downArrow, [.command])
        case .spaceLeft: KeyChord(KeyChord.tab, [.command, .shift])
        case .spaceRight: KeyChord(KeyChord.tab, [.command])
        case .accessibilityShortcut: nil
        }
    }

    private static var baseLayer: [ButtonID: TriggerAction] {
        var layer = ShortcutDefaults.config.layers[nil] ?? [:]
        // Menu do Omarchy.
        layer[.create] = chord(KeyChord.space, [.command])
        // Começa e encerra o ditado do Superwhisper.
        layer[.r3] = chord(KeyChord.space, [.option])
        return layer
    }

    private static var optionsLayer: [ButtonID: TriggerAction] {
        var layer = ShortcutDefaults.config.layers[.options] ?? [:]
        layer[.dpadRight] = chord(KeyChord.tab, [.option])
        layer[.dpadLeft] = chord(KeyChord.tab, [.option, .shift])
        return layer
    }

    private static func chord(_ keyCode: UInt16, _ modifiers: Set<KeyModifier>) -> TriggerAction {
        .chord(KeyChord(keyCode, modifiers), repeats: false)
    }
}
