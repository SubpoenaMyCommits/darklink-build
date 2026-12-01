import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSMenuDelegate, FlutterStreamHandler {
  private let companion = CompanionPort()

  private var contactSink: FlutterEventSink?

  private func publishContacts() {
    var snapshot: [String: Any] = [
      "connected": companion.identified, "loading": companion.refreshing
    ]
    snapshot["contacts"] = companion.contacts?.map { ["name": $0.name, "id": $0.publicKey] }
    snapshot["error"] = companion.contactError
    contactSink?(snapshot)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    contactSink = events
    publishContacts()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    contactSink = nil
    return nil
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
    FlutterEventChannel(name: "darklink/radioContacts", binaryMessenger: messenger).setStreamHandler(self)
    companion.contactsChanged = { [weak self] in self?.publishContacts() }
    FlutterMethodChannel(name: "darklink/companion", binaryMessenger: messenger).setMethodCallHandler {
      [weak self] call, result in
      guard call.method == "refreshContacts" else { result(FlutterMethodNotImplemented); return }
      self?.companion.refreshContacts()
      result(nil)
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
