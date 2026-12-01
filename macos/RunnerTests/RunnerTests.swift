import Cocoa
import FlutterMacOS
import XCTest

final class RunnerTests: XCTestCase {
  @MainActor
  func testRunnerOpensFlutterWindow() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, "org.notoryx.notoryxDarklink")
    XCTAssertTrue(NSApplication.shared.windows.contains {
      $0.contentViewController is FlutterViewController
    })
  }
}
