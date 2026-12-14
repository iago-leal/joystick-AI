import Foundation
import Glibc
import JoystickCore

/// Atende a janela do editor por um soquete local, uma mensagem JSON por linha: chegam `EditorRequest`, saem
/// `EditorPage`. Só uma janela por vez; a nova toma o lugar da anterior. Todo acesso ocorre na fila `editor`.
final class EditorServer {
    static var path: String {
        (ProcessInfo.processInfo.environment["XDG_RUNTIME_DIR"] ?? "/run/user/\(getuid())") + "/joystick-ai.sock"
    }

    private let queue: DispatchQueue
    private let input: DispatchQueue
    private let store: ConfigStore
    private let controller: ControllerRouter
    private var listener: DispatchSourceRead?
    private var client: Client?

    private final class Client {
        let fd: Int32
        let source: DispatchSourceRead
        let editor: OmarchyEditor
        var buffer = Data()
        var lastPage: EditorPage?
        var timer: DispatchSourceTimer?

        init(fd: Int32, queue: DispatchQueue, editor: OmarchyEditor) {
            self.fd = fd
            self.editor = editor
            source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
            source.setCancelHandler { Glibc.close(fd) }
        }
    }

    /// Maior mensagem aceita; o texto de uma ação tem no máximo 1.000 caracteres.
    private static let maxLine = 1 << 16
    private static let statusInterval = 5

    init(queue: DispatchQueue, input: DispatchQueue, store: ConfigStore, controller: ControllerRouter) {
        self.queue = queue
        self.input = input
        self.store = store
        self.controller = controller
    }

    func start() {
        unlink(Self.path)
        let fd = socket(AF_UNIX, Int32(SOCK_STREAM.rawValue) | Int32(SOCK_NONBLOCK.rawValue) | Int32(SOCK_CLOEXEC.rawValue), 0)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(Self.path.utf8)
        guard fd >= 0, bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { return failed(fd) }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0, chmod(Self.path, 0o600) == 0, listen(fd, 2) == 0 else { return failed(fd) }
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.accept(from: fd) }
        source.resume()
        listener = source
        store.onExternalChange = { [weak self] in
            guard let self, let client = self.client else { return }
            client.editor.configChanged(current: self.store.current, invalid: self.store.invalid)
            self.send(to: client)
        }
    }

    private func failed(_ fd: Int32) {
        if fd >= 0 { Glibc.close(fd) }
        warn("o editor de atalhos não poderá se conectar (\(String(cString: strerror(errno))))")
    }

    private func accept(from listener: Int32) {
        let fd = Glibc.accept(listener, nil, nil)
        guard fd >= 0 else { return }
        _ = fcntl(fd, F_SETFL, O_NONBLOCK)
        _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
        if let client { drop(client) }
        let editor = OmarchyEditor(current: store.current, invalid: store.invalid) { [store] in store.save($0, confirmBackup: $1) }
        let client = Client(fd: fd, queue: queue, editor: editor)
        self.client = client
        client.source.setEventHandler { [weak self, weak client] in
            if let client { self?.read(client) }
        }
        client.source.resume()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .seconds(Self.statusInterval), leeway: .seconds(1))
        timer.setEventHandler { [weak self, weak client] in
            if let client { self?.refreshStatus(client) }
        }
        timer.resume()
        client.timer = timer
    }

    private func drop(_ client: Client) {
        setIdentifying(false, client)
        client.timer?.cancel()
        client.source.cancel()
        if self.client === client { self.client = nil }
    }

    private func read(_ client: Client) {
        var bytes = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = Glibc.read(client.fd, &bytes, bytes.count)
            if count < 0 && errno == EINTR { continue }
            if count < 0 && errno == EAGAIN { break }
            guard count > 0 else { return drop(client) }
            client.buffer.append(contentsOf: bytes.prefix(count))
            guard client.buffer.count <= Self.maxLine else { return drop(client) }
        }
        while let end = client.buffer.firstIndex(of: 0x0A) {
            let line = client.buffer[client.buffer.startIndex..<end]
            client.buffer = Data(client.buffer[client.buffer.index(after: end)...])
            guard let request = try? JSONDecoder().decode(EditorRequest.self, from: Data(line)) else {
                warn("pedido do editor ignorado")
                continue
            }
            client.editor.handle(request)
            if request.op == .identify { setIdentifying(client.editor.identifying, client) }
        }
        // Responde sempre: a página desfaz o que o editor tiver recusado.
        client.lastPage = nil
        send(to: client)
    }

    private func setIdentifying(_ on: Bool, _ client: Client) {
        input.async { [weak self, weak client, controller, queue] in
            controller.setIdentification(on ? { button in
                queue.async {
                    guard let self, let client, self.client === client else { return }
                    client.editor.identified(button)
                    self.send(to: client)
                }
            } : nil)
        }
    }

    private func refreshStatus(_ client: Client) {
        input.async { [weak self, weak client, controller, queue] in
            let status = controller.status
            queue.async {
                guard let self, let client, self.client === client else { return }
                client.editor.model = status.model
                client.editor.charge = status.charge
                self.send(to: client)
            }
        }
    }

    private func send(to client: Client) {
        let page = client.editor.page
        guard page != client.lastPage, var data = try? JSONEncoder().encode(page) else { return }
        client.lastPage = page
        data.append(0x0A)
        let sent = data.withUnsafeBytes { buffer -> Bool in
            var offset = 0
            while offset < buffer.count {
                let count = Glibc.send(client.fd, buffer.baseAddress! + offset, buffer.count - offset, Int32(MSG_NOSIGNAL))
                if count > 0 { offset += count; continue }
                if errno == EINTR { continue }
                var waiting = pollfd(fd: client.fd, events: Int16(POLLOUT), revents: 0)
                // Uma janela travada não pode segurar a fila.
                guard errno == EAGAIN, poll(&waiting, 1, 500) > 0 else { return false }
            }
            return true
        }
        if !sent { drop(client) }
    }
}
