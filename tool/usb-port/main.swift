import Foundation
import Darwin

func until(_ predicate: () -> Bool) {
  let end = ProcessInfo.processInfo.systemUptime + 7
  while !predicate() && ProcessInfo.processInfo.systemUptime < end {
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
  }
  precondition(predicate(), "Serial state transition timed out")
}

let port = CompanionPort()
for _ in 0..<2 {
  var master: Int32 = -1
  var slave: Int32 = -1
  var name = [CChar](repeating: 0, count: 256)
  precondition(openpty(&master, &slave, &name, nil, nil) == 0)
  port.connect(path: String(cString: name))
  precondition(port.active, port.status)
  close(slave)
  var event = pollfd(fd: master, events: Int16(POLLIN), revents: 0)
  precondition(poll(&event, 1, 1000) == 1)
  var query = [UInt8](repeating: 0, count: 5)
  let count = query.withUnsafeMutableBytes { read(master, $0.baseAddress!, $0.count) }
  precondition(count == 5 && query == CompanionProbe.query)
  var reply = [UInt8](repeating: 0, count: 85)
  reply[0...4] = [62, 82, 0, 13, 14]
  reply[23] = 65
  reply[63] = 66
  let sent = reply.withUnsafeBytes { write(master, $0.baseAddress!, $0.count) }
  precondition(sent == reply.count)
  until { port.status == "Connected: A · B" }
  close(master)
  until { !port.active }
}
