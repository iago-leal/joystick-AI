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

    private static let queue = DispatchQueue(label: "hyprland")

    /// Abre ou recolhe o console do Omarchy, só se ele ainda não estiver assim. Não bloqueia a fila `input`.
    static func setConsole(open: Bool) {
        queue.async {
            eval("local ws = hl.get_active_special_workspace() "
                + "if (ws ~= nil and ws.name == \"special:qconsole\") ~= \(open) then "
                + "hl.dispatch(hl.dsp.workspace.toggle_special(\"qconsole\")) end")
        }
    }

    /// Os mesmos comandos dos gestos de quatro dedos; ao mudar de workspace, a tela acompanha a janela.
    static func perform(_ action: WindowLayer.Action) {
        let call = switch action {
        case .fullscreen: "fullscreen({ mode = \"fullscreen\", action = \"set\" })"
        case .restore: "fullscreen({ mode = \"fullscreen\", action = \"unset\" })"
        case .moveToLeftWorkspace: "move({ workspace = \"r-1\" })"
        case .moveToRightWorkspace: "move({ workspace = \"r+1\" })"
        }
        queue.async { eval("hl.dispatch(hl.dsp.window.\(call))") }
    }

    /// Abre o editor fora do serviço, para ele continuar aberto se o app for desligado.
    static func openEditor() {
        queue.async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["systemd-run", "--user", "--collect", "--quiet",
                                 FileManager.default.homeDirectoryForCurrentUser.path + "/.local/bin/joystick-ai-editor"]
            // No servidor MCP, a entrada e a saída são a conversa com a IA.
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            do { try process.run(); process.waitUntilExit() } catch { warn("não foi possível abrir o editor de atalhos") }
        }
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
            if process.terminationStatus != 0 { warn("o Hyprland recusou um comando do joystick-AI") }
        } catch {
            warn("hyprctl indisponível; o cursor fica com a aceleração do sistema e as teclas com a repetição dele")
        }
    }
}
