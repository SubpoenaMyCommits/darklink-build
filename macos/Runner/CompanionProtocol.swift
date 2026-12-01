import Foundation

/// USB identification for the MeshCore companion protocol, revision 14.
struct CompanionIdentity: Equatable {
  let board: String
  let firmware: String
}

struct CompanionProbe {
  static let query: [UInt8] = [0x3c, 2, 0, 22, 14]
  private var buffer: [UInt8] = []
  private let deadline: TimeInterval

  enum Failure: Error { case malformed, timeout, unsupportedVersion }

  init(now: TimeInterval) { deadline = now + 5 }

  // Call with an empty chunk on idle ticks so a silent port also times out.
  mutating func receive(_ bytes: [UInt8], now: TimeInterval) throws -> CompanionIdentity? {
    guard now < deadline else { throw Failure.timeout }
    for byte in bytes {
      if buffer.isEmpty && byte != 0x3e { continue }
      buffer.append(byte)
      guard buffer.count >= 3 else { continue }
      let length = Int(buffer[1]) | (Int(buffer[2]) << 8)
      guard (1...176).contains(length) else { throw Failure.malformed }
      guard buffer.count == length + 3 else { continue }
      let frame = Array(buffer.dropFirst(3))
      buffer.removeAll(keepingCapacity: true)
      guard frame[0] == 13 else { continue }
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
    return nil
  }
}
