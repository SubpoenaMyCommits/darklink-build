import Foundation

/// USB identification for the MeshCore companion protocol, revision 14.
struct CompanionIdentity: Equatable {
  let board: String
  let firmware: String
}

struct CompanionFramer {
  private var buffer: [UInt8] = []

  mutating func receive(_ bytes: [UInt8]) throws -> [[UInt8]] {
    var frames: [[UInt8]] = []
    for byte in bytes {
      if buffer.isEmpty && byte != 0x3e { continue }
      buffer.append(byte)
      guard buffer.count >= 3 else { continue }
      let length = Int(buffer[1]) | (Int(buffer[2]) << 8)
      guard (1...176).contains(length) else { throw CompanionProbe.Failure.malformed }
      guard buffer.count == length + 3 else { continue }
      let frame = Array(buffer.dropFirst(3))
      buffer.removeAll(keepingCapacity: true)
      frames.append(frame)
    }
    return frames
  }
}

struct CompanionProbe {
  static let query: [UInt8] = [0x3c, 2, 0, 22, 14]
  private var framer = CompanionFramer()
  private let deadline: TimeInterval

  enum Failure: Error { case malformed, timeout, unsupportedVersion }

  init(now: TimeInterval) { deadline = now + 5 }

  // Call with an empty chunk on idle ticks so a silent port also times out.
  mutating func receive(_ bytes: [UInt8], now: TimeInterval) throws -> CompanionIdentity? {
    guard now < deadline else { throw Failure.timeout }
    for frame in try framer.receive(bytes) {
      if let identity = try identify(frame: frame) { return identity }
    }
    return nil
  }

  func identify(frame: [UInt8]) throws -> CompanionIdentity? {
      guard frame.first == 13 else { return nil }
      guard frame.count >= 2 else { throw Failure.malformed }
      guard frame[1] == 14 else { throw Failure.unsupportedVersion }
      guard frame.count >= 82 else { throw Failure.malformed }
      func field(_ range: Range<Int>) throws -> String {
        let bytes = frame[range].prefix { $0 != 0 }
        guard !bytes.isEmpty, bytes.allSatisfy({ (32...126).contains($0) }) else {
          throw Failure.malformed
        }
        return String(decoding: bytes, as: UTF8.self)
      }
      return try CompanionIdentity(board: field(20..<60), firmware: field(60..<80))
  }
}

struct RadioContact: Equatable {
  let publicKey: String
  let name: String
}

// Protocol 14 GET_CONTACTS without a 'since' argument.
struct ContactTransfer {
  static let query: [UInt8] = [0x3c, 1, 0, 4]
  private var advertisedCount: UInt32?
  private var pending: [RadioContact] = []
  private var identities = Set<String>()

  mutating func receive(frame: [UInt8]) throws -> [RadioContact]? {
    guard let code = frame.first else { throw CompanionProbe.Failure.malformed }
    switch code {
    case 2:
      guard advertisedCount == nil, frame.count == 5 else { throw CompanionProbe.Failure.malformed }
      advertisedCount = frame.dropFirst().reversed().reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    case 3:
      guard let total = advertisedCount, pending.count < total, frame.count == 148 else {
        throw CompanionProbe.Failure.malformed
      }
      let key = frame[1..<33].map { String(format: "%02x", $0) }.joined()
      guard identities.insert(key).inserted else { throw CompanionProbe.Failure.malformed }
      let name = String(decoding: frame[100..<132].prefix { $0 != 0 }, as: UTF8.self)
      pending.append(RadioContact(publicKey: key, name: name))
    case 4:
      // Firmware advertises the table size but skips entries with lastmod == 0.
      guard advertisedCount != nil, frame.count == 5 else { throw CompanionProbe.Failure.malformed }
      return pending
    case 1:
      throw CompanionProbe.Failure.malformed
    default:
      break // Unsolicited push notifications can arrive during enumeration.
    }
    return nil
  }
}
