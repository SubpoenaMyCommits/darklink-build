import XCTest

final class CompanionProtocolTests: XCTestCase {

  // MARK: – AppStart

  func testAppStartQueryFrameHasCorrectHeader() {
    let q = AppStart.query
    XCTAssertEqual(q[0], 0x3c)          // outgoing marker
    XCTAssertEqual(q[1], 16)            // 16-byte payload
    XCTAssertEqual(q[2], 0)
    XCTAssertEqual(q[3], 1)             // CMD_APP_START
    let name = q.suffix(from: 11).prefix(8)
    XCTAssertEqual(Array(name), Array("DARKLINK".utf8))
  }

  // MARK: – MessageFetch

  func testMessageFetchQueryFrame() {
    let q = MessageFetch.query
    XCTAssertEqual(q, [0x3c, 1, 0, 10])
  }

  // MARK: – IncomingMessage

  func testParsesV2ContactMessage() {
    // code 7, 6-byte key prefix, path_len, txt_type, 4-byte timestamp, text
    let key: [UInt8] = [0xaa, 0xbb, 0xcc, 0xdd, 0xee, 0xff]
    let ts: UInt32 = 1_700_000_000
    let tsBytes: [UInt8] = [
      UInt8(ts & 0xFF), UInt8((ts >> 8) & 0xFF),
      UInt8((ts >> 16) & 0xFF), UInt8((ts >> 24) & 0xFF),
    ]
    let frame: [UInt8] = [7] + key + [2, 0] + tsBytes + Array("hello".utf8)
    let msg = IncomingMessage.parse(frame: frame)
    XCTAssertNotNil(msg)
    XCTAssertEqual(msg?.senderKeyPrefix, "aabbccddeeff")
    XCTAssertEqual(msg?.text, "hello")
    XCTAssertEqual(msg?.timestamp, ts)
    XCTAssertNil(msg?.snr)
  }

  func testParsesV3ContactMessageWithSNR() {
    let key: [UInt8] = [0x11, 0x22, 0x33, 0x44, 0x55, 0x66]
    let ts: UInt32 = 1_700_000_001
    let tsBytes: [UInt8] = [
      UInt8(ts & 0xFF), UInt8((ts >> 8) & 0xFF),
      UInt8((ts >> 16) & 0xFF), UInt8((ts >> 24) & 0xFF),
    ]
    // SNR byte: 20 = 20/4 = 5.0 dB; 2 reserved bytes; then same as V2
    let frame: [UInt8] = [16, 20, 0, 0] + key + [1, 0] + tsBytes + Array("world".utf8)
    let msg = IncomingMessage.parse(frame: frame)
    XCTAssertNotNil(msg)
    XCTAssertEqual(msg?.senderKeyPrefix, "112233445566")
    XCTAssertEqual(msg?.text, "world")
    XCTAssertEqual(msg?.snr, 5.0)
  }

  func testRejectsMalformedV3TooShort() {
    XCTAssertNil(IncomingMessage.parse(frame: [16, 20, 0]))
  }

  func testRejectsUnknownCode() {
    let frame: [UInt8] = [99] + [UInt8](repeating: 0, count: 20)
    XCTAssertNil(IncomingMessage.parse(frame: frame))
  }

  // MARK: – SentResult

  func testParsesSentResult() {
    // [6, flood, _, ack(4 LE), timeout(4 LE)]
    let ack: UInt32 = 0x0A0B0C0D
    let timeout: UInt32 = 30000
    var frame: [UInt8] = [6, 1, 0]
    for shift in [0, 8, 16, 24] { frame.append(UInt8((ack >> shift) & 0xFF)) }
    for shift in [0, 8, 16, 24] { frame.append(UInt8((timeout >> shift) & 0xFF)) }
    let result = SentResult.parse(frame: frame)
    XCTAssertNotNil(result)
    XCTAssertEqual(result?.ack, ack)
    XCTAssertEqual(result?.estimatedTimeout, timeout)
    XCTAssertTrue(result?.flooded == true)
  }

  func testRejectsSentResultWrongCode() {
    XCTAssertNil(SentResult.parse(frame: [5] + [UInt8](repeating: 0, count: 9)))
  }

  func testRejectsSentResultTooShort() {
    XCTAssertNil(SentResult.parse(frame: [6, 0, 0, 0]))
  }

  // MARK: – MessageOut

  func testBuildsValidOutgoingFrame() {
    let key = "aabbccddeeff001122334455" // 24 hex = 12 bytes, but only first 12 hex (6 bytes) used
    let frame = MessageOut.frame(recipientKeyHex: key, text: "hi", timestamp: 1_000)
    XCTAssertNotNil(frame)
    XCTAssertEqual(frame?[0], 0x3c)   // outgoing marker
    XCTAssertEqual(frame?[3], 2)      // CMD_SEND_TXT_MSG
    XCTAssertEqual(frame?[4], 0)      // txt_type plain
    XCTAssertEqual(frame?[5], 0)      // attempt
  }

  func testRejectsKeyTooShort() {
    XCTAssertNil(MessageOut.frame(recipientKeyHex: "aabb", text: "hi", timestamp: 0))
  }

  func testRejectsTextTooLong() {
    let key = String(repeating: "aa", count: 6)
    let longText = String(repeating: "x", count: 200)
    XCTAssertNil(MessageOut.frame(recipientKeyHex: key, text: longText, timestamp: 0))
  }
}
