import CoreImage
import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Potong objek utama dari foto (sama seperti "angkat subjek" di app Foto).
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SubjectCutout")
    else { return }
    let channel = FlutterMethodChannel(
      name: "wearwhat/cutout", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "cutout", let bytes = call.arguments as? FlutterStandardTypedData
      else { return result(FlutterMethodNotImplemented) }
      DispatchQueue.global(qos: .userInitiated).async {
        let png = AppDelegate.liftSubject(bytes.data)
        DispatchQueue.main.async {
          result(png.map { FlutterStandardTypedData(bytes: $0) })
        }
      }
    }
  }

  /// PNG transparan berisi objek utama, atau nil (iOS < 17, atau tidak ada objek).
  private static func liftSubject(_ data: Data) -> Data? {
    guard #available(iOS 17.0, *) else { return nil }
    guard let image = CIImage(data: data, options: [.applyOrientationProperty: true])
    else { return nil }
    let handler = VNImageRequestHandler(ciImage: image)
    let request = VNGenerateForegroundInstanceMaskRequest()
    do {
      try handler.perform([request])
      guard let mask = request.results?.first else { return nil }
      let buffer = try mask.generateMaskedImage(
        ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: true)
      return CIContext().pngRepresentation(
        of: CIImage(cvPixelBuffer: buffer), format: .RGBA8,
        colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    } catch {
      return nil
    }
  }
}
