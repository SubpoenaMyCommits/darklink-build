import Cocoa
import FlutterMacOS
import XCTest

final class RunnerTests: XCTestCase {
  @MainActor
  func testRunnerOpensFlutterWindow() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, "org.notoryx.notoryxDarklink")
    let menu = NSApplication.shared.mainMenu?.item(withTitle: "Companion")?.submenu
    XCTAssertNotNil(menu)
    menu?.update()
    XCTAssertEqual(menu?.items.first?.title, "Disconnected")
    XCTAssertTrue(NSApplication.shared.windows.contains {
      $0.contentViewController is FlutterViewController
    })
  }
}
