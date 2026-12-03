import Foundation

var payload = [UInt8](repeating: 0, count: 82)
payload[0] = 13
payload[1] = 14
payload[20...22] = Array("USB".utf8)[...]
payload[60...62] = Array("1.0".utf8)[...]
let reply: [UInt8] = [62, 82, 0] + payload
precondition(CompanionProbe.query == [60, 2, 0, 22, 14])
for split in 0..<reply.count {
  var probe = CompanionProbe(now: 10)
  let first = try probe.receive([0, 62, 1, 0, 9] + reply.prefix(split), now: 11)
  precondition(first == nil)
  let result = try probe.receive(Array(reply.dropFirst(split)), now: 12)
  precondition(result == CompanionIdentity(board: "USB", firmware: "1.0"))
}
for invalid: [UInt8] in [[62, 0, 0], [62, 177, 0], [62, 2, 0, 13, 14], [62, 2, 0, 13, 99]] {
  var probe = CompanionProbe(now: 0)
  do {
    _ = try probe.receive(invalid, now: 1)
    fatalError("Accepted malformed or unsupported reply")
  } catch is CompanionProbe.Failure {}
}
var silent = CompanionProbe(now: 0)
do {
  _ = try silent.receive([], now: 5)
  fatalError("Silent device failed to time out")
} catch CompanionProbe.Failure.timeout {}

var contacts = ContactTransfer()
let start: [UInt8] = [2, 1, 0, 0, 0]
let end: [UInt8] = [4, 0, 0, 0, 0]
var entry = [UInt8](repeating: 0, count: 148)
entry[0] = 3
entry[1] = 0xab
entry[100...103] = Array("Mesh".utf8)[...]
let stream: [UInt8] = [start, entry, end].flatMap { [62, UInt8($0.count), 0] + $0 }
var contactFramer = CompanionFramer()
var completed: [[RadioContact]] = []
for byte in stream {
  for frame in try contactFramer.receive([byte]) {
    if let result = try contacts.receive(frame: frame) { completed.append(result) }
  }
}
precondition(completed == [[RadioContact(publicKey: "ab" + String(repeating: "00", count: 31), name: "Mesh")]])
var empty = ContactTransfer()
_ = try empty.receive(frame: [2, 0, 0, 0, 0])
let emptyResult = try empty.receive(frame: end)
precondition(emptyResult == [])
for frames in [[end], [start, Array(entry.dropLast())], [start, entry, entry]] {
  var transfer = ContactTransfer()
  do {
    for frame in frames { _ = try transfer.receive(frame: frame) }
    fatalError("Invalid contact transfer accepted")
  } catch CompanionProbe.Failure.malformed {}
}
