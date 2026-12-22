import DeviceCheck
import Flutter
import Foundation

// Job 33 (lib/core/identity/app_proof.dart): Apple App Attest says that the identity scan comes
// from the real app. Only the hash goes to Apple. Nothing here writes a log line. Apple is asked
// only when a scan is made.
enum MoveraAppProof {
  static func register(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "se.movera.driver/proof", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let service = DCAppAttestService.shared
      guard service.isSupported else {
        result(FlutterError(code: "no", message: nil, details: nil))
        return
      }
      if call.method == "newKey" {
        service.generateKey { keyId, error in answer(result, keyId, error) }
        return
      }
      guard call.method == "firstProof" || call.method == "laterProof" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let arguments = call.arguments as? [String: Any],
            let keyId = arguments["keyId"] as? String,
            let hash = (arguments["hash"] as? FlutterStandardTypedData)?.data else {
        result(FlutterError(code: "no", message: nil, details: nil))
        return
      }
      let done: (Data?, Error?) -> Void = { proof, error in
        answer(result, proof.map { FlutterStandardTypedData(bytes: $0) }, error)
      }
      if call.method == "firstProof" {
        service.attestKey(keyId, clientDataHash: hash, completionHandler: done)
      } else {
        service.generateAssertion(keyId, clientDataHash: hash, completionHandler: done)
      }
    }
  }

  private static func answer(_ result: @escaping FlutterResult, _ value: Any?, _ error: Error?) {
    DispatchQueue.main.async {
      result(value ?? FlutterError(code: word(error), message: nil, details: nil))
    }
  }

  /// `again`: Apple says try later with the same key. `key`: Apple does not take this key.
  private static func word(_ error: Error?) -> String {
    switch (error as? DCError)?.code {
    case .some(.serverUnavailable): return "again"
    case .some(.invalidKey): return "key"
    default: return "no"
    }
  }
}
