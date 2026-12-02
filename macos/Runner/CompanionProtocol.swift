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

// CMD_APP_START initializes the companion session and returns RESP_CODE_SELF_INFO (5).
// Sent once after identification; we do not parse the full self-info payload.
struct AppStart {
  // Payload: [1, 0×7 reserved, "DARKLINK"]
  static let query: [UInt8] = [0x3c, 16, 0, 1, 0, 0, 0, 0, 0, 0, 0] + Array("DARKLINK".utf8)
}

// CMD_SYNC_NEXT_MESSAGE retrieves the next queued message from the radio.
// Returns RESP_CODE_CONTACT_MSG_RECV (7), RESP_CODE_CONTACT_MSG_RECV_V3 (16),
// RESP_CODE_CHANNEL_MSG_RECV (8/17), or RESP_CODE_NO_MORE_MESSAGES (10).
struct MessageFetch {
  static let query: [UInt8] = [0x3c, 1, 0, 10]
}

struct IncomingMessage {
  let senderKeyPrefix: String // 12 hex chars (6 bytes)
  let text: String
  let timestamp: UInt32
  let pathLen: UInt8
  let snr: Float?

  static func parse(frame: [UInt8]) -> IncomingMessage? {
    guard let code = frame.first else { return nil }
    var offset = 1
    var snr: Float? = nil
    if code == 16 { // RESP_CODE_CONTACT_MSG_RECV_V3
      guard frame.count > 4 else { return nil }
      let snrByte = Int8(bitPattern: frame[1])
      snr = Float(snrByte) / 4.0
      offset = 4 // skip SNR + 2 reserved
    } else if code != 7 { // RESP_CODE_CONTACT_MSG_RECV
      return nil
    }
    guard frame.count >= offset + 12 else { return nil }
    let senderKeyPrefix = frame[offset..<offset + 6].map { String(format: "%02x", $0) }.joined()
    offset += 6
    let pathLen = frame[offset]
    let txtType = frame[offset + 1]
    offset += 2
    guard frame.count >= offset + 4 else { return nil }
    let timestamp = frame[offset..<offset + 4].enumerated().reduce(UInt32(0)) {
      $0 | (UInt32($1.element) << (8 * $1.offset))
    }
    offset += 4
    if txtType == 2 { offset += 4 } // skip 4-byte signature
    guard frame.count > offset else { return nil }
    let text = String(decoding: frame[offset...], as: UTF8.self)
    return IncomingMessage(
      senderKeyPrefix: senderKeyPrefix,
      text: text,
      timestamp: timestamp,
      pathLen: pathLen,
      snr: snr
    )
  }
}

// RESP_CODE_SENT (6) reply to CMD_SEND_TXT_MSG.
struct SentResult {
  let ack: UInt32
  let estimatedTimeout: UInt32
  let flooded: Bool

  static func parse(frame: [UInt8]) -> SentResult? {
    guard frame.first == 6, frame.count >= 10 else { return nil }
    let ack = frame[2..<6].enumerated().reduce(UInt32(0)) { $0 | (UInt32($1.element) << (8 * $1.offset)) }
    let timeout = frame[6..<10].enumerated().reduce(UInt32(0)) { $0 | (UInt32($1.element) << (8 * $1.offset)) }
    return SentResult(ack: ack, estimatedTimeout: timeout, flooded: frame[1] == 1)
  }
}

// Builds a CMD_SEND_TXT_MSG wire frame targeting a contact by their full public key hex string.
// Returns nil when the key is malformed or the message is too long for a single frame.
struct MessageOut {
  static func frame(recipientKeyHex: String, text: String, timestamp: UInt32) -> [UInt8]? {
    guard recipientKeyHex.count >= 12 else { return nil }
    var keyBytes: [UInt8] = []
    for i in stride(from: 0, to: 12, by: 2) {
      let start = recipientKeyHex.index(recipientKeyHex.startIndex, offsetBy: i)
      let end = recipientKeyHex.index(start, offsetBy: 2)
      guard let byte = UInt8(recipientKeyHex[start..<end], radix: 16) else { return nil }
      keyBytes.append(byte)
    }
    var ts = timestamp
    let tsBytes: [UInt8] = withUnsafeBytes(of: &ts) { Array($0) }
    let textBytes = Array(text.utf8)
    // payload: CMD(1) + txt_type(1) + attempt(1) + timestamp(4) + key_prefix(6) + text
    let payload: [UInt8] = [2, 0, 0] + tsBytes + keyBytes + textBytes
    guard payload.count <= 176 else { return nil }
    return [0x3c, UInt8(payload.count & 0xFF), UInt8((payload.count >> 8) & 0xFF)] + payload
  }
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
