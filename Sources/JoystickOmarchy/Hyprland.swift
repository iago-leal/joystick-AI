import Foundation

enum Hyprland {
    /// A curva de velocidade já vem do núcleo; a aceleração do sistema por cima dela deixaria o cursor imprevisível.
    /// Vale só para o mouse virtual e só até o Hyprland recarregar a configuração, que não é alterada.
    static func disableAcceleration(of device: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["hyprctl", "eval", "hl.device({ name = \"\(device)\", accel_profile = \"flat\", sensitivity = 0 })"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 { warn("o Hyprland recusou o ajuste de aceleração do mouse virtual") }
        } catch {
            warn("hyprctl indisponível; o cursor fica com a aceleração do sistema")
        }
    }
}
