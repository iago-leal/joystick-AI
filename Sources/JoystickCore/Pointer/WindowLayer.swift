import Foundation

/// R2 com o direcional age sobre a janela ativa no Omarchy, como os gestos de quatro dedos do trackpad.
///
/// R2 também é o clique direito. Por isso o clique espera o soltar, e só sai num toque curto em que o direcional não
/// foi usado. Fica fora da configuração de atalhos, que não aceita os botões de apontamento como modificadores (RN-05).
public struct WindowLayer: Sendable {
    /// Segurar R2 além disso e soltar sem usar o direcional é desistência, e não clique.
    public static let tapNs: UInt64 = 500_000_000

    public enum Action: Equatable, Sendable {
        case fullscreen, restore, moveToLeftWorkspace, moveToRightWorkspace
    }

    public enum Output: Equatable, Sendable {
        /// O botão segue o caminho normal.
        case pass
        /// O botão pertence à camada e não faz mais nada.
        case consumed
        case window(Action)
        case rightClick
    }

    private var pressedAt: UInt64?
    private var used = false
    private var consumed: Set<ButtonID> = []

    public init() {}

    public mutating func handle(_ button: ButtonID, pressed: Bool, timeNs: UInt64) -> Output {
        if button == .r2 {
            if pressed {
                pressedAt = timeNs
                used = false
                return .consumed
            }
            defer { pressedAt = nil }
            guard let pressedAt, !used, timeNs >= pressedAt, timeNs - pressedAt <= Self.tapNs else { return .consumed }
            return .rightClick
        }
        guard pressed else { return consumed.remove(button) == nil ? .pass : .consumed }
        guard pressedAt != nil, let action = Self.action(for: button) else { return .pass }
        used = true
        consumed.insert(button)
        return .window(action)
    }

    private static func action(for button: ButtonID) -> Action? {
        switch button {
        case .dpadUp: .fullscreen
        case .dpadDown: .restore
        case .dpadLeft: .moveToLeftWorkspace
        case .dpadRight: .moveToRightWorkspace
        default: nil
        }
    }
}
