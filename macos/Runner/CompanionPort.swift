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

  func refreshContacts() {
    guard identified, !refreshing else { return }
    transfer = ContactTransfer()
    outgoing = ContactTransfer.query
    written = 0
    deadline = ProcessInfo.processInfo.systemUptime + 10
    contactError = nil
    contactsChanged?()
  }

  private var written = 0
  private(set) var status = "Disconnected"
  var active: Bool { descriptor >= 0 }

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
        if probe != nil {
          if let identity = try probe?.identify(frame: frame) {
            status = "Connected: " + identity.board + " · " + identity.firmware
            probe = nil
            identified = true
            contactsChanged?()
          }
        } else if refreshing {
          if [2, 3].contains(frame[0]) { deadline = now + 10 }
          if let completed = try transfer?.receive(frame: frame) {
            contacts = completed
            transfer = nil
            contactsChanged?()
          }
        }
      }
    } catch CompanionProbe.Failure.timeout {
      disconnect("Identification timed out")
    } catch {
      disconnect("Unsupported or malformed device reply")
    }
  }
}
