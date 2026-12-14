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
                .dpadUp: .systemShortcut(.missionControl),
                .dpadDown: .systemShortcut(.applicationWindows),
                .triangle: chord(KeyChord.tab, [.option]),
            ],
            .options: optionsLayer,
        ]
    )

    public static let document = ShortcutsDocument(shortcuts: config, palette: PaletteDefaults.items)

    /// O que um atalho de sistema faz no Omarchy.
    public enum SystemAction: Equatable, Sendable {
        case chord(KeyChord)
        /// Console que desce do topo da tela, como o gesto de três dedos: abrir aberto ou recolher recolhido não faz nada.
        case openConsole, closeConsole
    }

    /// Equivalente dos atalhos de sistema do macOS; `nil` se não há. Os dois do Mission Control, que no Mac ficam em
    /// L2 com as setas verticais, viram o console nas mesmas posições.
    public static func action(for shortcut: SystemShortcut) -> SystemAction? {
        switch shortcut {
        case .nextWindow: .chord(KeyChord(KeyChord.tab, [.option]))
        case .missionControl: .closeConsole
        case .applicationWindows: .openConsole
        case .spaceLeft: .chord(KeyChord(KeyChord.tab, [.command, .shift]))
        case .spaceRight: .chord(KeyChord(KeyChord.tab, [.command]))
        case .accessibilityShortcut: nil
        }
    }

    private static var baseLayer: [ButtonID: TriggerAction] {
        var layer = ShortcutDefaults.config.layers[nil] ?? [:]
        layer[.triangle] = chord(KeyChord.space, [])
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
