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
