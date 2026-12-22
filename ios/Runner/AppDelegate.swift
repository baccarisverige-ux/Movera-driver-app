import Flutter
import UIKit
import UserNotifications
import GoogleMaps
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // v0.18.157 (owner 2026-11-24 "Add to admin all kind of crash"): the
    // native crash catcher first, so a crash during start is caught too.
    MoveraCrashCatcher.install()
    if let mapsKey = Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String,
       !mapsKey.isEmpty,
       mapsKey != "$(GOOGLE_MAPS_API_KEY)" {
      GMSServices.provideAPIKey(mapsKey)
    }
    GeneratedPluginRegistrant.register(with: self)
    // driver-29: Ride check recordings stay out of iCloud and Finder backups.
    if let registrar = self.registrar(forPlugin: "MoveraBackupExclusion") {
      let channel = FlutterMethodChannel(
        name: "movera/backup", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "excludeFromBackup",
              let arguments = call.arguments as? [String: Any],
              let path = arguments["path"] as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        var url = URL(fileURLWithPath: path, isDirectory: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do {
          try url.setResourceValues(values)
          result(nil)
        } catch {
          result(FlutterError(
            code: "backup", message: error.localizedDescription, details: nil))
        }
      }
    }
    // Audit 2026-11-20 item 2: the screen stays on during an active trip
    // (lib/core/device/screen_awake.dart).
    if let registrar = self.registrar(forPlugin: "MoveraScreenAwake") {
      let screen = FlutterMethodChannel(
        name: "se.movera.driver/screen", binaryMessenger: registrar.messenger())
      screen.setMethodCallHandler { call, result in
        guard call.method == "keepOn" else {
          result(FlutterMethodNotImplemented)
          return
        }
        UIApplication.shared.isIdleTimerDisabled = (call.arguments as? Bool) == true
        result(nil)
      }
    }
    // Job 33: the face in the identity scan's pictures, on the phone.
    if let registrar = self.registrar(forPlugin: "MoveraFaceLook") {
      MoveraFaceLook.register(registrar.messenger())
    }
    // Job 33: Apple's proof that the scan comes from the real app.
    if let registrar = self.registrar(forPlugin: "MoveraAppProof") {
      MoveraAppProof.register(registrar.messenger())
    }
    // Stale standing fix (lib/core/live/fix_freshness.dart): "Your position
    // is old" while Movera is in the background. Shown only when the driver
    // already allowed notifications; never asks.
    if let registrar = self.registrar(forPlugin: "MoveraStaleFix") {
      let notices = FlutterMethodChannel(
        name: "se.movera.driver/notifications", binaryMessenger: registrar.messenger())
      notices.setMethodCallHandler { call, result in
        let center = UNUserNotificationCenter.current()
        switch call.method {
        case "staleFix":
          let arguments = call.arguments as? [String: Any]
          center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized ||
                  settings.authorizationStatus == .provisional else { return }
            let content = UNMutableNotificationContent()
            content.title = arguments?["title"] as? String ?? ""
            content.body = arguments?["body"] as? String ?? ""
            content.sound = .default
            center.add(UNNotificationRequest(
              identifier: "movera_stale_fix", content: content, trigger: nil))
          }
          result(nil)
        case "staleFixClear":
          center.removeDeliveredNotifications(withIdentifiers: ["movera_stale_fix"])
          center.removePendingNotificationRequests(withIdentifiers: ["movera_stale_fix"])
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

// v0.18.157 crash catcher (contract.json#crashCatcher.nativeReason), no third-party SDK:
// an uncaught NSException or a fatal signal writes its name, reason and stack to
// Application Support/movera_native_crash.json; the Dart side reads and deletes it at the
// next launch and sends it as a native_crash report. movera_device.json carries the device
// model and the iOS version. Keep the file names in step with lib/core/observability/crash_files.dart.
private var moveraCrashPath: [CChar] = []
private var moveraSignalBodies: [Int32: [CChar]] = [:]
private var moveraOldActions: [Int32: sigaction] = [:]
private var moveraOldExceptionHandler: (@convention(c) (NSException) -> Void)?

private func moveraSignalHandler(_ sig: Int32) {
  if let body = moveraSignalBodies[sig], !moveraCrashPath.isEmpty {
    moveraCrashPath.withUnsafeBufferPointer { path in
      // O_EXCL: a signal after an uncaught exception never overwrites its file.
      let fd = open(path.baseAddress!, O_WRONLY | O_CREAT | O_EXCL, 0o644)
      if fd >= 0 {
        body.withUnsafeBufferPointer { bytes in _ = write(fd, bytes.baseAddress!, bytes.count - 1) }
        close(fd)
      }
    }
  }
  // Hand the signal on as before (the previous handler, else the default: the app ends).
  if var old = moveraOldActions[sig] {
    sigaction(sig, &old, nil)
  } else {
    signal(sig, SIG_DFL)
  }
  raise(sig)
}

enum MoveraCrashCatcher {
  static func install() {
    let fm = FileManager.default
    guard let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appendingPathComponent("movera_native_crash.json")
    moveraCrashPath = Array(file.path.utf8CString)
    writeDevice(dir.appendingPathComponent("movera_device.json"))
    moveraOldExceptionHandler = NSGetUncaughtExceptionHandler()
    NSSetUncaughtExceptionHandler { exception in
      let body: [String: String] = [
        "name": exception.name.rawValue,
        "reason": exception.reason ?? "",
        "stack": exception.callStackSymbols.prefix(80).joined(separator: "\n"),
      ]
      if let data = try? JSONSerialization.data(withJSONObject: body) {
        let path = moveraCrashPath.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        try? data.write(to: URL(fileURLWithPath: path), options: .atomic)
      }
      moveraOldExceptionHandler?(exception)
    }
    let names: [(Int32, String)] = [(SIGABRT, "SIGABRT"), (SIGSEGV, "SIGSEGV"), (SIGBUS, "SIGBUS"), (SIGILL, "SIGILL"), (SIGFPE, "SIGFPE"), (SIGTRAP, "SIGTRAP")]
    for (sig, name) in names {
      moveraSignalBodies[sig] = Array("{\"name\":\"\(name)\",\"reason\":\"signal \(sig)\",\"stack\":\"\"}".utf8CString)
      var action = sigaction()
      action.__sigaction_u.__sa_handler = moveraSignalHandler
      sigemptyset(&action.sa_mask)
      var old = sigaction()
      if sigaction(sig, &action, &old) == 0 { moveraOldActions[sig] = old }
    }
  }

  private static func writeDevice(_ url: URL) {
    var info = utsname()
    uname(&info)
    let model = withUnsafePointer(to: &info.machine) {
      $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) { String(cString: $0) }
    }
    let body = ["model": model, "os": "iOS \(UIDevice.current.systemVersion)"]
    if let data = try? JSONSerialization.data(withJSONObject: body) { try? data.write(to: url, options: .atomic) }
  }
}

// Job 33 (lib/core/identity/device_face_camera.dart): finds the face in one camera picture with
// Apple Vision, on the phone, and makes the JPEG of a picture. Pictures stay in memory: nothing
// here writes a file or a log line, and nothing is sent.
enum MoveraFaceLook {
  private static let work = DispatchQueue(label: "se.movera.driver.face", qos: .userInitiated)
  private static let context = CIContext(options: [.cacheIntermediates: false])

  static func register(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "se.movera.driver/face", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "look" || call.method == "jpeg" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let arguments = call.arguments as? [String: Any] ?? [:]
      work.async {
        let answer: Any? = autoreleasepool {
          guard let picture = image(arguments) else { return nil }
          if call.method == "look" { return look(picture) }
          return jpeg(picture, maxBytes: arguments["maxBytes"] as? Int ?? 0)
        }
        DispatchQueue.main.async {
          result(answer ?? FlutterError(code: "face", message: nil, details: nil))
        }
      }
    }
  }

  /// The camera package's front picture: BGRA, upright and mirrored.
  private static func image(_ arguments: [String: Any]) -> CIImage? {
    guard let bytes = (arguments["bytes"] as? FlutterStandardTypedData)?.data,
          let width = arguments["width"] as? Int, let height = arguments["height"] as? Int,
          let rowBytes = arguments["rowBytes"] as? Int, bytes.count >= rowBytes * height else { return nil }
    return CIImage(
      bitmapData: bytes, bytesPerRow: rowBytes, size: CGSize(width: width, height: height),
      format: .BGRA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
  }

  private static func look(_ picture: CIImage) -> [Double]? {
    let request = VNDetectFaceRectanglesRequest()
    // Revision 3 (iOS 15) gives the pitch too, and angles without steps.
    request.revision = VNDetectFaceRectanglesRequestRevision3
    guard (try? VNImageRequestHandler(ciImage: picture, options: [:]).perform([request])) != nil else { return nil }
    let faces = request.results ?? []
    let degrees = 180 / Double.pi
    // Vision: yaw positive = counterclockwise seen from above. In the mirrored picture that is
    // the driver's own right. Pitch positive = down.
    let yaw = (faces.first?.yaw?.doubleValue ?? 0) * degrees
    let pitch = -(faces.first?.pitch?.doubleValue ?? 0) * degrees
    return [Double(faces.count), yaw, pitch]
  }

  private static func jpeg(_ picture: CIImage, maxBytes: Int) -> FlutterStandardTypedData? {
    // Mirrored back, so it is a true picture as on Android.
    let real = picture.oriented(.upMirrored)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    let quality = CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String)
    for step in [0.85, 0.7, 0.55, 0.4, 0.25] {
      if let data = context.jpegRepresentation(of: real, colorSpace: space, options: [quality: step]),
         data.count <= maxBytes {
        return FlutterStandardTypedData(bytes: data)
      }
    }
    return nil
  }
}
