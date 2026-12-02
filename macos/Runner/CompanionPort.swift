import Foundation
import Darwin

// Accessed on the main run loop. Reads and writes are nonblocking.
final class CompanionPort {
  private var descriptor: Int32 = -1
  private var original = termios()
  private var timer: Timer?
  private var probe: CompanionProbe?
  private var framer = CompanionFramer()
  private var outgoing = CompanionProbe.query
  private var transfer: ContactTransfer?
  private var deadline: TimeInterval = 0
  private(set) var identified = false
  private(set) var contacts: [RadioContact]?
  private(set) var contactError: String?
  var contactsChanged: (() -> Void)?
  var refreshing: Bool { transfer != nil }

  // MARK: – Contact refresh

  func refreshContacts() {
    guard identified, !refreshing else { return }
    transfer = ContactTransfer()
    enqueue(ContactTransfer.query)
    deadline = ProcessInfo.processInfo.systemUptime + 10
    contactError = nil
    contactsChanged?()
  }

  // MARK: – Messaging

  private(set) var messagingReady = false
  private var appStartSent = false
  private var fetching = false
  private var pendingSentAck: UInt32? = nil
  var messageReceived: ((IncomingMessage) -> Void)?
  var messageSent: ((SentResult) -> Void)?
  var messageConfirmed: ((UInt32) -> Void)? // called with the ack value from PUSH_CODE_SEND_CONFIRMED

  func sendMessage(recipientKeyHex: String, text: String) -> Bool {
    guard messagingReady, !fetching else { return false }
    guard let frame = MessageOut.frame(
      recipientKeyHex: recipientKeyHex,
      text: text,
      timestamp: UInt32(Date().timeIntervalSince1970)
    ) else { return false }
    enqueue(frame)
    return true
  }

  func fetchMessages() {
    guard messagingReady, !fetching else { return }
    fetching = true
    enqueue(MessageFetch.query)
  }

  // MARK: – Command queue

  private var commandQueue: [[UInt8]] = []
  private var written = 0
  private(set) var status = "Disconnected"
  var active: Bool { descriptor >= 0 }

  private func enqueue(_ frame: [UInt8]) {
    if outgoing.isEmpty && written == 0 {
      outgoing = frame
    } else {
      commandQueue.append(frame)
    }
  }

  private func dequeueNext() {
    guard !commandQueue.isEmpty else { return }
    outgoing = commandQueue.removeFirst()
    written = 0
  }

  func disconnect(_ message: String = "Disconnected") {
    timer?.invalidate()
    timer = nil
    if descriptor >= 0 {
      _ = tcsetattr(descriptor, TCSANOW, &original)
      Darwin.close(descriptor)
      descriptor = -1
    }
    if refreshing { contactError = message }
    transfer = nil
    identified = false
    framer = CompanionFramer()
    probe = nil
    messagingReady = false
    appStartSent = false
    fetching = false
    pendingSentAck = nil
    commandQueue.removeAll()
    outgoing = []
    written = 0
    status = message
    contactsChanged?()
  }

  deinit { disconnect() }

  func connect(path: String) {
    disconnect()
    contacts = nil
    contactError = nil
    contactsChanged?()
    let fd = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK | O_CLOEXEC)
    guard fd >= 0 else { status = "Could not open port"; return }
    guard tcgetattr(fd, &original) == 0, ioctl(fd, TIOCEXCL) == 0 else {
      Darwin.close(fd)
      status = "Port unavailable"
      return
    }
    descriptor = fd
    var config = original
    cfmakeraw(&config)
    config.c_cflag |= tcflag_t(CLOCAL | CREAD)
    config.c_cflag &= ~tcflag_t(CRTSCTS)
    guard cfsetspeed(&config, speed_t(B115200)) == 0,
          tcsetattr(fd, TCSANOW, &config) == 0,
          tcflush(fd, TCIFLUSH) == 0 else {
      disconnect("Could not configure port")
      return
    }
    written = 0
    commandQueue.removeAll()
    outgoing = CompanionProbe.query
    probe = CompanionProbe(now: ProcessInfo.processInfo.systemUptime)
    status = "Identifying companion…"
    let tick = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.pollPort() }
    timer = tick
    RunLoop.main.add(tick, forMode: .common)
    pollPort()
  }

  private func pollPort() {
    var event = pollfd(fd: descriptor, events: Int16(POLLIN | POLLOUT), revents: 0)
    let count = poll(&event, 1, 0)
    if count < 0 && errno == EINTR { return }
    guard count >= 0, event.revents & Int16(POLLERR | POLLHUP | POLLNVAL) == 0 else {
      disconnect("Device disconnected")
      return
    }
    if written < outgoing.count && event.revents & Int16(POLLOUT) != 0 {
      let result = outgoing.withUnsafeBytes { raw in
        Darwin.write(descriptor, raw.baseAddress!.advanced(by: written), raw.count - written)
      }
      if result > 0 { written += result }
      if result < 0 && errno != EAGAIN && errno != EINTR {
        disconnect("Device write failed")
        return
      }
    }
    // Dequeue next command once the current one is fully written.
    if written >= outgoing.count && !commandQueue.isEmpty {
      dequeueNext()
    }

    var bytes = [UInt8](repeating: 0, count: 512)
    var received = 0
    if event.revents & Int16(POLLIN) != 0 {
      received = bytes.withUnsafeMutableBytes { Darwin.read(descriptor, $0.baseAddress!, $0.count) }
      if received < 0 && (errno == EAGAIN || errno == EINTR) { received = 0 }
      else if received <= 0 { disconnect("Device disconnected"); return }
    }
    do {
      let now = ProcessInfo.processInfo.systemUptime
      _ = try probe?.receive([], now: now)
      if refreshing && now >= deadline { disconnect("Contact refresh timed out"); return }
      for frame in try framer.receive(Array(bytes.prefix(received))) {
        try processFrame(frame, now: now)
      }
    } catch CompanionProbe.Failure.timeout {
      disconnect("Identification timed out")
    } catch {
      disconnect("Unsupported or malformed device reply")
    }
  }

  private func processFrame(_ frame: [UInt8], now: TimeInterval) throws {
    guard let code = frame.first else { return }

    if probe != nil {
      guard let identity = try probe?.identify(frame: frame) else { return }
      status = "Connected: " + identity.board + " · " + identity.firmware
      probe = nil
      identified = true
      // Kick off app-start to enable messaging.
      if !appStartSent {
        appStartSent = true
        enqueue(AppStart.query)
      }
      contactsChanged?()
      return
    }

    // RESP_CODE_SELF_INFO (5) — app-start acknowledged.
    if code == 5 && !messagingReady {
      messagingReady = true
      contactsChanged?()
      // Fetch any messages that arrived while we were identifying.
      fetchMessages()
      return
    }

    // Push notifications can arrive at any time.
    if code == 0x83 { // PUSH_CODE_MSG_WAITING
      if !fetching { fetchMessages() }
      return
    }
    if code == 0x82 { // PUSH_CODE_SEND_CONFIRMED
      guard frame.count >= 5 else { return }
      let ack = frame[1..<5].enumerated().reduce(UInt32(0)) { $0 | (UInt32($1.element) << (8 * $1.offset)) }
      messageConfirmed?(ack)
      return
    }

    // Contact transfer frames.
    if refreshing {
      if [2, 3].contains(code) { deadline = now + 10 }
      if let completed = try? transfer?.receive(frame: frame) {
        contacts = completed
        transfer = nil
        contactsChanged?()
      }
      return
    }

    // Message fetch responses.
    if fetching {
      if code == 10 { // RESP_CODE_NO_MORE_MESSAGES
        fetching = false
        return
      }
      if code == 7 || code == 16, let msg = IncomingMessage.parse(frame: frame) {
        messageReceived?(msg)
        // Keep fetching until NO_MORE_MESSAGES.
        enqueue(MessageFetch.query)
        return
      }
      // Channel messages (8, 17) or unexpected: stop fetching.
      if code == 8 || code == 17 {
        enqueue(MessageFetch.query)
        return
      }
      fetching = false
      return
    }

    // RESP_CODE_SENT (6) — reply to CMD_SEND_TXT_MSG.
    if code == 6, let result = SentResult.parse(frame: frame) {
      messageSent?(result)
    }
  }
}
