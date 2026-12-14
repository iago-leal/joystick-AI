import Foundation
import JoystickCore

enum Hyprland {
    /// Ajusta só os dispositivos virtuais, e só até o Hyprland recarregar a configuração, que não é alterada.
    ///
    /// Mouse: a curva de velocidade já vem do núcleo, e a aceleração do sistema por cima dela deixaria o cursor
    /// imprevisível. Teclado: a repetição é a do `KeyRepeat`, mais lenta que a do teclado físico.
    static func configureDevices() {
        eval("hl.device({ name = \"\(VirtualPointer.name)\", accel_profile = \"flat\", sensitivity = 0 })")
        eval("hl.device({ name = \"\(VirtualKeyboard.name)\", repeat_delay = \(KeyRepeat.delayMs), "
            + "repeat_rate = \(1000 / KeyRepeat.intervalMs) })")
    }

    private static func eval(_ code: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["hyprctl", "eval", code]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 { warn("o Hyprland recusou um ajuste do mouse ou do teclado virtual") }
        } catch {
            warn("hyprctl indisponível; o cursor fica com a aceleração do sistema e as teclas com a repetição dele")
        }
    }
}
