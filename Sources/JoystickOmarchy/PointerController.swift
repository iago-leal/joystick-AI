import Foundation
import JoystickCore

/// Liga os controles ao mouse virtual: movimento e rolagem a 120 Hz e cliques, com as regras do `JoystickCore`.
///
/// Todo acesso ocorre na fila `input`.
final class PointerController {
    private let queue: DispatchQueue
    private let pointer: VirtualPointer
    private let settings: PointerSettings
    private var registry = ActiveControllerRegistry<ObjectIdentifier>()
    private var gamepads: [ObjectIdentifier: Gamepad] = [:]
    private var engine: PointerMotionEngine
    private var scroll: ScrollMapper
    private var scrollAxis = ScrollAxisLock()
    private var clicks: ClickStateMachine
    private var timer: DispatchSourceTimer?
    private var lastTickNs: UInt64 = 0

    /// Maior intervalo aceito entre ticks, para que um atraso do sistema não vire salto do cursor.
    private static let maxTickSeconds = 0.05
    /// O duplo clique é reconhecido pelos aplicativos no Linux; a posição só alimenta a contagem do núcleo.
    private static let anyPoint = ScreenPoint(x: 0, y: 0)

    init(queue: DispatchQueue, pointer: VirtualPointer, settings: PointerSettings) {
        self.queue = queue
        self.pointer = pointer
        self.settings = settings
        engine = PointerMotionEngine(settings: settings)
        scroll = ScrollMapper(unit: .pixel, settings: settings)
        clicks = ClickStateMachine(settings: settings)
    }

    func attach(_ gamepad: Gamepad, onGone: @escaping () -> Void) {
        let key = ObjectIdentifier(gamepad)
        gamepads[key] = gamepad
        _ = registry.connect(key: key, info: gamepad.info, accepted: true)
        say("conectado: \(gamepad.info.name) (\(gamepad.info.model.rawValue), \(gamepad.info.connection.rawValue))"
            + (registry.isActive(key) ? "" : ", na fila"))
        gamepad.onChange = { [weak self] change, time in self?.handle(change, from: key, time: time) }
        gamepad.onGone = { [weak self] in
            self?.detach(key)
            onGone()
        }
    }

    /// Solta tudo e para; usado na desconexão do controle ativo e no encerramento.
    func releaseAll() {
        clicks.releaseAll().forEach(pointer.post)
        _ = engine.setLeftStick(x: 0, y: 0, pressed: [])
        _ = engine.setRightStick(x: 0, y: 0)
        scroll.reset()
        scrollAxis = ScrollAxisLock()
        pointer.resetScroll()
        stopTimer()
    }

    private func detach(_ key: ObjectIdentifier) {
        let outcome = registry.disconnect(key: key)
        if outcome.wasActive { releaseAll() }
        gamepads[key] = nil
        say("desconectado: \(outcome.removed?.name ?? "controle")" + (outcome.promoted.map { "; ativo: \($0.name)" } ?? ""))
    }

    private func handle(_ change: Gamepad.Change, from key: ObjectIdentifier, time: UInt64) {
        switch change {
        case .button(let button, let pressed):
            guard pressed ? registry.press(button, from: key) : registry.release(button, from: key) else { return }
            let action = pressed ? clicks.press(button, at: Self.anyPoint, timeNs: time)
                : clicks.release(button, at: Self.anyPoint, timeNs: time)
            if let action { pointer.post(action) }
        case .leftStick(let x, let y):
            guard registry.isActive(key) else { return }
            let stick = Normalization.stick(x: x, y: y, deadzone: settings.deadzone)
            apply(engine.setLeftStick(x: stick.x, y: stick.y, pressed: registry.pressed))
        case .rightStick(let x, let y):
            guard registry.isActive(key) else { return }
            let raw = Normalization.stick(x: x, y: y, deadzone: settings.deadzone)
            let stick = scrollAxis.filter(x: raw.x, y: raw.y)
            let out = engine.setRightStick(x: stick.x, y: stick.y)
            if out.scrollOnset {
                scroll.reset()
                pointer.resetScroll()
                scrollStep(dt: PointerMotionEngine.tickInterval)
            }
            apply(out)
        }
    }

    private func apply(_ out: MotionOutput) {
        if let move = out.move { pointer.move(by: move) }
        switch out.timer {
        case .start: startTimer()
        case .stop: stopTimer()
        case .none: break
        }
    }

    private func tick() {
        let now = MonotonicClock.nowNs()
        let dt = min(Self.maxTickSeconds, Double(now &- lastTickNs) / 1e9)
        lastTickNs = now
        apply(engine.tick(dt: dt, pressed: registry.pressed))
        scrollStep(dt: dt)
    }

    private func scrollStep(dt: Double) {
        let stick = engine.state.rightStick
        guard stick.x != 0 || stick.y != 0 else { return }
        let step = scroll.step(x: stick.x, y: stick.y, dt: dt,
                               precision: PointerMotionEngine.precisionActive(pressed: registry.pressed))
        pointer.scroll(vertical: step.vertical, horizontal: step.horizontal)
    }

    private func startTimer() {
        guard timer == nil else { return }
        lastTickNs = MonotonicClock.nowNs()
        let source = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        let interval = DispatchTimeInterval.nanoseconds(Int(PointerMotionEngine.tickInterval * 1e9))
        source.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(1))
        source.setEventHandler { [weak self] in self?.tick() }
        source.resume()
        timer = source
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }
}
