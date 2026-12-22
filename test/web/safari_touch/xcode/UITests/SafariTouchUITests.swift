import XCTest

/// L-PIN-TAP-IPHONE (job 20): real simulator touches on the pin page in
/// Mobile Safari. The page (test/web/safari_touch/serve.js) counts what it
/// saw; after each gesture this test marks the phase on the server, which
/// prints and checks the counts at the end.
final class SafariTouchUITests: XCTestCase {
  private let base = "http://127.0.0.1:8765"

  private func mark(_ phase: String) {
    // The page posts every 200 ms: let the last counts arrive first.
    Thread.sleep(forTimeInterval: 1.5)
    let done = expectation(description: phase)
    let url = URL(string: "\(base)/mark?phase=\(phase)")!
    URLSession.shared.dataTask(with: url) { data, _, _ in
      if let data, let text = String(data: data, encoding: .utf8) {
        print("SAFARI-TOUCH \(phase) \(text)")
      }
      done.fulfill()
    }.resume()
    wait(for: [done], timeout: 10)
  }

  func testPinTouches() throws {
    // Safari is not launched by the test (a cold launch timed out at 40 s
    // in run 51134139455): the system opens the page, the test waits.
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    XCUIDevice.shared.system.open(URL(string: "\(base)/")!)
    XCTAssertTrue(
      safari.wait(for: .runningForeground, timeout: 180),
      "Safari is in front"
    )
    let pin = safari.webViews.firstMatch.buttons["pin"]
    if !pin.waitForExistence(timeout: 90) {
      print("SAFARI-TOUCH tree \(safari.debugDescription)")
      XCTFail("the pin page is open")
      return
    }
    let web = safari.webViews.firstMatch
    Thread.sleep(forTimeInterval: 2)
    mark("start")

    pin.tap()
    mark("pinTap")

    pin.tap()
    Thread.sleep(forTimeInterval: 0.15)
    pin.tap()
    mark("pinTwoTaps")

    pin.doubleTap()
    mark("pinDoubleTap")

    let onPin = pin.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    onPin.press(
      forDuration: 0.1,
      thenDragTo: onPin.withOffset(CGVector(dx: 120, dy: 0))
    )
    mark("pinDrag")

    let onMap = web.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.8))
    onMap.press(
      forDuration: 0.1,
      thenDragTo: onMap.withOffset(CGVector(dx: 0, dy: -120))
    )
    mark("mapDrag")

    pin.pinch(withScale: 2.5, velocity: 1.5)
    mark("pinPinch")

    mark("end")
  }
}
