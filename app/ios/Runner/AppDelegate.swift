import Flutter
import UIKit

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
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TreazureLocalNoteImages") else { return }
    FlutterMethodChannel(name: "treazure/local-note-images", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "privateRoot" else { result(FlutterMethodNotImplemented); return }
        do {
          var root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("note-images-v1", isDirectory: true)
          try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
          var values = URLResourceValues()
          values.isExcludedFromBackup = true
          try root.setResourceValues(values)
          result(root.path)
        } catch {
          result(FlutterError(code: "local_storage", message: "本机图片目录不可用", details: nil))
        }
      }
  }
}
