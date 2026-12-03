import Cocoa
import FlutterMacOS

// Routes a single FlutterEventChannel's listen/cancel callbacks to closures.
private final class ChannelSinkRouter: NSObject, FlutterStreamHandler {
  var onListen: ((FlutterEventSink?) -> Void)?
  func onListen(withArguments _: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    onListen?(events); return nil
  }
  func onCancel(withArguments _: Any?) -> FlutterError? {
    onListen?(nil); return nil
  }
}

class MainFlutterWindow: NSWindow, NSMenuDelegate {
  private let companion = CompanionPort()

  private var contactSink: FlutterEventSink?
  private var messageSink: FlutterEventSink?

  private let contactRouter = ChannelSinkRouter()
  private let messageRouter = ChannelSinkRouter()

  private func publishContacts() {
    var snapshot: [String: Any] = [
      "connected": companion.identified, "loading": companion.refreshing,
      "messagingReady": companion.messagingReady,
    ]
    snapshot["contacts"] = companion.contacts?.map { ["name": $0.name, "id": $0.publicKey] }
    snapshot["error"] = companion.contactError
    snapshot["status"] = companion.status
    contactSink?(snapshot)
  }

  private func publishMessage(_ event: [String: Any]) {
    messageSink?(event)
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    menu.addItem(withTitle: companion.status, action: nil, keyEquivalent: "")
    menu.addItem(.separator())
    let names = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
    let ports = names.filter {
      $0.hasPrefix("cu.") && ($0.lowercased().contains("usb") || $0.hasPrefix("cu.SLAB_"))
    }.sorted()
    if ports.isEmpty {
      menu.addItem(withTitle: "No USB serial ports found", action: nil, keyEquivalent: "")
    }
    for name in ports {
      let item = menu.addItem(withTitle: name, action: #selector(selectPort(_:)), keyEquivalent: "")
      item.representedObject = "/dev/" + name
      item.target = self
    }
    if companion.identified {
      if let error = companion.contactError {
        menu.addItem(withTitle: error, action: nil, keyEquivalent: "")
      }
      if let contacts = companion.contacts {
        menu.addItem(withTitle: "Radio contacts: " + String(contacts.count), action: nil, keyEquivalent: "")
      }
      if companion.refreshing {
        menu.addItem(withTitle: "Refreshing contacts…", action: nil, keyEquivalent: "")
      } else {
        menu.addItem(withTitle: "Refresh contacts", action: #selector(refreshContacts), keyEquivalent: "").target = self
      }
    }
    if companion.active {
      menu.addItem(.separator())
      menu.addItem(withTitle: "Disconnect", action: #selector(disconnectPort), keyEquivalent: "").target = self
    }
  }

  @objc private func selectPort(_ sender: NSMenuItem) {
    if let path = sender.representedObject as? String { companion.connect(path: path) }
  }

  @objc private func refreshContacts() { companion.refreshContacts() }

  @objc private func disconnectPort() { companion.disconnect() }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    let messenger = flutterViewController.engine.binaryMessenger

    contactRouter.onListen = { [weak self] sink in
      self?.contactSink = sink
      self?.publishContacts()
    }
    FlutterEventChannel(name: "darklink/radioContacts", binaryMessenger: messenger)
      .setStreamHandler(contactRouter)

    messageRouter.onListen = { [weak self] sink in self?.messageSink = sink }
    FlutterEventChannel(name: "darklink/radioMessages", binaryMessenger: messenger)
      .setStreamHandler(messageRouter)

    companion.contactsChanged = { [weak self] in self?.publishContacts() }

    companion.messageReceived = { [weak self] msg in
      var event: [String: Any] = [
        "type": "received",
        "senderKeyPrefix": msg.senderKeyPrefix,
        "text": msg.text,
        "timestamp": msg.timestamp,
        "pathLen": msg.pathLen,
      ]
      if let snr = msg.snr { event["snr"] = snr }
      self?.publishMessage(event)
    }
    companion.messageSent = { [weak self] result in
      self?.publishMessage([
        "type": "sent",
        "ack": result.ack,
        "timeout": result.estimatedTimeout,
        "flooded": result.flooded,
      ])
    }
    companion.messageConfirmed = { [weak self] ack in
      self?.publishMessage(["type": "confirmed", "ack": ack])
    }

    FlutterMethodChannel(name: "darklink/companion", binaryMessenger: messenger).setMethodCallHandler {
      [weak self] call, result in
      switch call.method {
      case "refreshContacts":
        self?.companion.refreshContacts()
        result(nil)
      case "sendMessage":
        guard let args = call.arguments as? [String: Any],
              let key = args["recipientKey"] as? String,
              let text = args["text"] as? String else {
          result(FlutterError(code: "INVALID_ARGS", message: "recipientKey and text required", details: nil))
          return
        }
        let sent = self?.companion.sendMessage(recipientKeyHex: key, text: text) ?? false
        result(sent)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
    let menu = NSMenu(title: "Companion")
    menuNeedsUpdate(menu)
    menu.delegate = self
    let item = NSMenuItem(title: "Companion", action: nil, keyEquivalent: "")
    item.submenu = menu
    NSApp.mainMenu?.addItem(item)
  }
}
