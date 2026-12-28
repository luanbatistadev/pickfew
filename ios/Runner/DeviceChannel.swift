import Flutter
import Photos
import UIKit

final class DeviceChannel: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let workQueue = DispatchQueue(label: "pickfew.device", qos: .utility)
  private var thermalObserver: NSObjectProtocol?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DeviceChannel()
    let methods = FlutterMethodChannel(name: "pickfew/device", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methods)
    let events = FlutterEventChannel(name: "pickfew/device/thermal", binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "storage":
      result(storage())
    case "thermalLevel":
      result(Self.thermalName(ProcessInfo.processInfo.thermalState))
    case "localFileSizes":
      let ids = call.arguments as? [String] ?? []
      replyOffMain(result) { Self.localFileSizes(ids) }
    case "galleryBytes":
      replyOffMain(result) { Self.galleryBytes() }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    thermalObserver = NotificationCenter.default.addObserver(
      forName: ProcessInfo.thermalStateDidChangeNotification,
      object: nil,
      queue: .main
    ) { _ in
      events(Self.thermalName(ProcessInfo.processInfo.thermalState))
    }
    events(Self.thermalName(ProcessInfo.processInfo.thermalState))
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let thermalObserver {
      NotificationCenter.default.removeObserver(thermalObserver)
    }
    thermalObserver = nil
    return nil
  }

  private func replyOffMain(_ result: @escaping FlutterResult, work: @escaping () -> Any) {
    workQueue.async {
      let value = work()
      DispatchQueue.main.async { result(value) }
    }
  }

  private func storage() -> [String: Int64] {
    let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
    let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: keys)
    return [
      "total": Int64(values?.volumeTotalCapacity ?? 0),
      "free": values?.volumeAvailableCapacityForImportantUsage ?? 0,
    ]
  }

  private static func thermalName(_ state: ProcessInfo.ThermalState) -> String {
    switch state {
    case .fair: return "fair"
    case .serious: return "serious"
    case .critical: return "critical"
    default: return "nominal"
    }
  }

  private static func localFileSizes(_ ids: [String]) -> [String: Int64] {
    var sizes: [String: Int64] = [:]
    PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil).enumerateObjects { asset, _, _ in
      if let size = localSize(of: asset) {
        sizes[asset.localIdentifier] = size
      }
    }
    return sizes
  }

  private static func galleryBytes() -> [String: Int64] {
    var photos: Int64 = 0
    var videos: Int64 = 0
    PHAsset.fetchAssets(with: nil).enumerateObjects { asset, _, _ in
      autoreleasepool {
        guard let size = localSize(of: asset) else { return }
        switch asset.mediaType {
        case .image: photos += size
        case .video: videos += size
        default: break
        }
      }
    }
    return ["photos": photos, "videos": videos]
  }

  private static func localSize(of asset: PHAsset) -> Int64? {
    let resources = PHAssetResource.assetResources(for: asset)
    let edited = resources.first { $0.type == .fullSizePhoto || $0.type == .fullSizeVideo }
    guard let primary = edited ?? resources.first(where: { $0.type == .photo || $0.type == .video }) else {
      return nil
    }
    if isMarkedNotLocal(primary) {
      return nil
    }
    guard primary.responds(to: NSSelectorFromString("fileSize")),
          let size = primary.value(forKey: "fileSize") as? NSNumber
    else {
      return nil
    }
    return size.int64Value
  }

  private static func isMarkedNotLocal(_ resource: PHAssetResource) -> Bool {
    let hasKey = ["locallyAvailable", "isLocallyAvailable"].contains {
      resource.responds(to: NSSelectorFromString($0))
    }
    guard hasKey, let available = resource.value(forKey: "locallyAvailable") as? NSNumber else {
      return false
    }
    return !available.boolValue
  }
}
