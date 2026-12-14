import Testing
@testable import JoystickCore

@Suite struct WindowLayerTests {
    static let ms: UInt64 = 1_000_000

    @Test func toqueCurtoEmR2EClique() {
        var layer = WindowLayer()
        #expect(layer.handle(.r2, pressed: true, timeNs: 0) == .consumed)
        #expect(layer.handle(.r2, pressed: false, timeNs: 100 * Self.ms) == .rightClick)
    }

    @Test func segurarEDesistirNaoClica() {
        var layer = WindowLayer()
        _ = layer.handle(.r2, pressed: true, timeNs: 0)
        #expect(layer.handle(.r2, pressed: false, timeNs: 501 * Self.ms) == .consumed)
    }

    @Test(arguments: [(ButtonID.dpadUp, WindowLayer.Action.fullscreen), (.dpadDown, .restore),
                      (.dpadLeft, .moveToLeftWorkspace), (.dpadRight, .moveToRightWorkspace)])
    func direcionalAgeNaJanelaESuprimeOClique(button: ButtonID, action: WindowLayer.Action) {
        var layer = WindowLayer()
        _ = layer.handle(.r2, pressed: true, timeNs: 0)
        #expect(layer.handle(button, pressed: true, timeNs: 50 * Self.ms) == .window(action))
        #expect(layer.handle(button, pressed: false, timeNs: 90 * Self.ms) == .consumed)
        #expect(layer.handle(.r2, pressed: false, timeNs: 100 * Self.ms) == .consumed)
        #expect(layer.handle(button, pressed: true, timeNs: 200 * Self.ms) == .pass)
    }

    @Test func setaSoltaDepoisDeR2ContinuaDaCamada() {
        var layer = WindowLayer()
        _ = layer.handle(.r2, pressed: true, timeNs: 0)
        _ = layer.handle(.dpadUp, pressed: true, timeNs: 1)
        _ = layer.handle(.r2, pressed: false, timeNs: 2)
        #expect(layer.handle(.dpadUp, pressed: false, timeNs: 3) == .consumed)
    }

    @Test func setaApertadaAntesEOutrosBotoesPassam() {
        var layer = WindowLayer()
        #expect(layer.handle(.dpadUp, pressed: true, timeNs: 0) == .pass)
        _ = layer.handle(.r2, pressed: true, timeNs: 1)
        #expect(layer.handle(.dpadUp, pressed: false, timeNs: 2) == .pass)
        #expect(layer.handle(.cross, pressed: true, timeNs: 3) == .pass)
    }
}
