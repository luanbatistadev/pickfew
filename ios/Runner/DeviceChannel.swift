import AVFoundation
import Flutter
import Photos
import UIKit

final class DeviceChannel: NSObject, FlutterStreamHandler {
  private let galleryQueue = DispatchQueue(label: "pickfew.device.gallery", qos: .utility)
  private let sizesQueue = DispatchQueue(label: "pickfew.device.sizes", qos: .utility)
  private let thumbnailQueue = DispatchQueue(label: "pickfew.device.thumbnail", qos: .userInitiated)
  private let thumbnailSlots = DispatchSemaphore(value: 4)
  private let sharpQueue = DispatchQueue(label: "pickfew.device.sharp", qos: .userInitiated)
  private let sharpSlots = DispatchSemaphore(value: 4)
  private let sharpLock = NSLock()
  private var sharpRequests: [String: PHImageRequestID] = [:]
  private var thermalObserver: NSObjectProtocol?
  private static let imageManager = PHCachingImageManager()
  private static let thumbnailTimeout: TimeInterval = 8

  func register(with messenger: FlutterBinaryMessenger) {
    let methods = FlutterMethodChannel(name: "pickfew/device", binaryMessenger: messenger)
    methods.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    let events = FlutterEventChannel(name: "pickfew/device/thermal", binaryMessenger: messenger)
    events.setStreamHandler(self)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "storage":
      result(storage())
    case "thermalLevel":
      result(Self.thermalName(ProcessInfo.processInfo.thermalState))
    case "localFileSizes":
      let ids = call.arguments as? [String] ?? []
      replyOffMain(result, on: sizesQueue) { Self.fileSizes(ids)["local"] ?? [:] }
    case "fileSizes":
      let ids = call.arguments as? [String] ?? []
      replyOffMain(result, on: sizesQueue) { Self.fileSizes(ids) }
    case "longVideos":
      let limit = call.arguments as? Int ?? 300
      replyOffMain(result, on: sizesQueue) { Self.longVideos(limit: limit) }
    case "galleryBytes":
      replyOffMain(result, on: galleryQueue) { Self.galleryBytes() }
    case "thumbnail":
      guard let args = call.arguments as? [String: Any],
            let id = args["id"] as? String,
            let width = args["width"] as? Int,
            let height = args["height"] as? Int
      else {
        result(nil)
        return
      }
      if args["allowNetwork"] as? Bool == true, let token = args["token"] as? String {
        sharpThumbnail(id: id, width: width, height: height, token: token, result: result)
        return
      }
      let allowDegraded = args["allowDegraded"] as? Bool ?? true
      let slots = thumbnailSlots
      thumbnailQueue.async {
        slots.wait()
        Self.thumbnail(id: id, width: width, height: height, allowDegraded: allowDegraded) { image in
          DispatchQueue.global(qos: .userInitiated).async {
            let data = image?.jpegData(compressionQuality: 0.8).map(FlutterStandardTypedData.init(bytes:))
            slots.signal()
            DispatchQueue.main.async { result(data) }
          }
        }
      }
    case "cancelThumbnail":
      if let token = call.arguments as? String {
        cancelSharp(token: token)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func sharpThumbnail(id: String, width: Int, height: Int, token: String, result: @escaping FlutterResult) {
    sharpLock.lock()
    sharpRequests[token] = PHInvalidImageRequestID
    sharpLock.unlock()
    let slots = sharpSlots
    sharpQueue.async { [weak self] in
      guard let self, self.isSharpPending(token) else {
        DispatchQueue.main.async { result(nil) }
        return
      }
      slots.wait()
      guard self.isSharpPending(token) else {
        slots.signal()
        DispatchQueue.main.async { result(nil) }
        return
      }
      let requestID = Self.sharpImage(id: id, width: width, height: height) { [weak self] image in
        self?.finishSharp(token: token)
        DispatchQueue.global(qos: .userInitiated).async {
          let data = image?.jpegData(compressionQuality: 0.85).map(FlutterStandardTypedData.init(bytes:))
          slots.signal()
          DispatchQueue.main.async { result(data) }
        }
      }
      self.sharpLock.lock()
      let pending = self.sharpRequests[token] != nil
      if pending {
        self.sharpRequests[token] = requestID
      }
      self.sharpLock.unlock()
      if !pending && requestID != PHInvalidImageRequestID {
        Self.imageManager.cancelImageRequest(requestID)
      }
    }
  }

  private func isSharpPending(_ token: String) -> Bool {
    sharpLock.lock()
    defer { sharpLock.unlock() }
    return sharpRequests[token] != nil
  }

  private func finishSharp(token: String) {
    sharpLock.lock()
    sharpRequests[token] = nil
    sharpLock.unlock()
  }

  private func cancelSharp(token: String) {
    sharpLock.lock()
    let requestID = sharpRequests.removeValue(forKey: token)
    sharpLock.unlock()
    if let requestID, requestID != PHInvalidImageRequestID {
      Self.imageManager.cancelImageRequest(requestID)
    }
  }

  private static func sharpImage(
    id: String, width: Int, height: Int,
    completion: @escaping (UIImage?) -> Void
  ) -> PHImageRequestID {
    guard width > 0, height > 0,
          let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    else {
      completion(nil)
      return PHInvalidImageRequestID
    }
    let options = PHImageRequestOptions()
    options.isNetworkAccessAllowed = true
    options.deliveryMode = .highQualityFormat
    options.resizeMode = .exact
    return imageManager.requestImage(
      for: asset,
      targetSize: CGSize(width: width, height: height),
      contentMode: .aspectFill,
      options: options
    ) { image, _ in
      completion(image)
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

  private func replyOffMain(_ result: @escaping FlutterResult, on queue: DispatchQueue, work: @escaping () -> Any) {
    queue.async {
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

  private static func thumbnail(
    id: String, width: Int, height: Int, allowDegraded: Bool,
    completion: @escaping (UIImage?) -> Void
  ) {
    guard width > 0, height > 0,
          let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    else {
      completion(nil)
      return
    }
    let options = PHImageRequestOptions()
    options.isNetworkAccessAllowed = false
    options.deliveryMode = .opportunistic
    options.resizeMode = .fast
    let lock = NSLock()
    var best: UIImage?
    var finished = false
    let finish: (UIImage?) -> Void = { image in
      lock.lock()
      guard !finished else {
        lock.unlock()
        return
      }
      finished = true
      let value = image ?? best
      lock.unlock()
      completion(value)
    }
    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + thumbnailTimeout) {
      finish(nil)
    }
    imageManager.requestImage(
      for: asset,
      targetSize: CGSize(width: width, height: height),
      contentMode: .aspectFill,
      options: options
    ) { image, info in
      let degraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
      if degraded && image != nil {
        if allowDegraded {
          lock.lock()
          best = image
          lock.unlock()
        }
        return
      }
      finish(image)
    }
  }

  private static func longVideos(limit: Int) -> [String] {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "duration", ascending: false)]
    options.fetchLimit = limit
    var ids: [String] = []
    PHAsset.fetchAssets(with: .video, options: options).enumerateObjects { asset, _, _ in
      ids.append(asset.localIdentifier)
    }
    return ids
  }

  private static func fileSizes(_ ids: [String]) -> [String: [String: Int64]] {
    var local: [String: Int64] = [:]
    var cloud: [String: Int64] = [:]
    PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil).enumerateObjects { asset, _, _ in
      autoreleasepool {
        let resources = PHAssetResource.assetResources(for: asset)
        local[asset.localIdentifier] = size(of: resources, local: true)
        cloud[asset.localIdentifier] = size(of: resources, local: false)
      }
    }
    return ["local": local, "cloud": cloud]
  }

  private static func galleryBytes() -> [String: Int64] {
    var photos: Int64 = 0
    var videos: Int64 = 0
    PHAsset.fetchAssets(with: nil).enumerateObjects { asset, _, _ in
      autoreleasepool {
        guard let size = size(of: PHAssetResource.assetResources(for: asset), local: true) else {
          return
        }
        switch asset.mediaType {
        case .image: photos += size
        case .video: videos += size
        default: break
        }
      }
    }
    return ["photos": photos, "videos": videos]
  }

  private static func size(of resources: [PHAssetResource], local: Bool) -> Int64? {
    let types = Set(resources.map(\.type))
    let primary = pick(types, edited: [.fullSizePhoto, .fullSizeVideo], original: [.photo, .video])
    guard let primary, let primarySize = size(of: resources, type: primary, local: local) else {
      return nil
    }
    let paired = pick(types, edited: [.fullSizePairedVideo], original: [.pairedVideo])
    let pairedSize = paired.flatMap { size(of: resources, type: $0, local: local) } ?? 0
    return primarySize + pairedSize
  }

  private static func pick(
    _ types: Set<PHAssetResourceType>,
    edited: [PHAssetResourceType],
    original: [PHAssetResourceType]
  ) -> PHAssetResourceType? {
    edited.first(where: types.contains) ?? original.first(where: types.contains)
  }

  private static func size(
    of resources: [PHAssetResource], type: PHAssetResourceType, local: Bool
  ) -> Int64? {
    guard let resource = resources.first(where: { $0.type == type }),
          isMarkedNotLocal(resource) != local
    else {
      return nil
    }
    return dataSize(of: resource)
  }

  private static func dataSize(of resource: PHAssetResource) -> Int64? {
    if #available(iOS 27, *), let size = resource.dataSize, size > 0 {
      return Int64(size)
    }
    guard resource.responds(to: NSSelectorFromString("fileSize")),
          let size = resource.value(forKey: "fileSize") as? NSNumber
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

final class StreamingVideoFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    let params = args as? [String: Any] ?? [:]
    return StreamingVideoView(
      frame: frame,
      viewId: viewId,
      assetId: params["id"] as? String ?? "",
      allowNetwork: params["allowNetwork"] as? Bool ?? false,
      messenger: messenger
    )
  }
}

final class PlayerLayerView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }

  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

final class StreamingVideoView: NSObject, FlutterPlatformView {
  private let container: PlayerLayerView
  private let channel: FlutterMethodChannel
  private var requestID = PHInvalidImageRequestID
  private var player: AVPlayer?
  private var statusObservation: NSKeyValueObservation?
  private var timeObserver: Any?
  private var isReady = false
  private var released = false

  init(frame: CGRect, viewId: Int64, assetId: String, allowNetwork: Bool, messenger: FlutterBinaryMessenger) {
    container = PlayerLayerView(frame: frame)
    container.backgroundColor = .clear
    container.playerLayer.videoGravity = .resizeAspect
    channel = FlutterMethodChannel(name: "pickfew/video/\(viewId)", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    request(assetId: assetId, allowNetwork: allowNetwork)
  }

  deinit {
    release()
  }

  func view() -> UIView {
    container
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "play":
      player?.play()
    case "pause":
      player?.pause()
    case "seek":
      if let millis = call.arguments as? Int {
        player?.seek(to: CMTime(value: CMTimeValue(millis), timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero)
      }
    case "position":
      result(Self.millis(player?.currentTime()))
      return
    case "duration":
      result(Self.millis(player?.currentItem?.duration))
      return
    case "dispose":
      release()
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }

  private func request(assetId: String, allowNetwork: Bool) {
    guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject else {
      DispatchQueue.main.async { [weak self] in self?.send(["status": "error"]) }
      return
    }
    let options = PHVideoRequestOptions()
    options.isNetworkAccessAllowed = allowNetwork
    options.deliveryMode = .automatic
    options.progressHandler = { [weak self] progress, _, _, _ in
      DispatchQueue.main.async {
        self?.send(["status": "loading", "progress": progress])
      }
    }
    requestID = PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) {
      [weak self] item, info in
      DispatchQueue.main.async {
        self?.received(item, info: info)
      }
    }
  }

  private func received(_ item: AVPlayerItem?, info: [AnyHashable: Any]?) {
    requestID = PHInvalidImageRequestID
    guard !released, info?[PHImageCancelledKey] as? Bool != true else { return }
    guard let item else {
      let error = info?[PHImageErrorKey] as? NSError
      send(["status": "error", "message": error?.localizedDescription ?? ""])
      return
    }
    let player = AVPlayer(playerItem: item)
    self.player = player
    container.playerLayer.player = player
    statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
      DispatchQueue.main.async {
        self?.statusChanged(item)
      }
    }
    timeObserver = player.addPeriodicTimeObserver(
      forInterval: CMTime(value: 1, timescale: 4),
      queue: .main
    ) { [weak self] time in
      guard let self, let player = self.player else { return }
      self.channel.invokeMethod(
        "position",
        arguments: ["position": Self.millis(time), "playing": player.timeControlStatus != .paused]
      )
    }
  }

  private func statusChanged(_ item: AVPlayerItem) {
    guard !released else { return }
    switch item.status {
    case .readyToPlay:
      guard !isReady else { return }
      isReady = true
      try? AVAudioSession.sharedInstance().setCategory(.playback)
      send(["status": "ready", "duration": Self.millis(item.duration)])
      player?.play()
    case .failed:
      send(["status": "error", "message": item.error?.localizedDescription ?? ""])
    default:
      break
    }
  }

  private func send(_ state: [String: Any]) {
    guard !released else { return }
    channel.invokeMethod("state", arguments: state)
  }

  private func release() {
    guard !released else { return }
    released = true
    if requestID != PHInvalidImageRequestID {
      PHImageManager.default().cancelImageRequest(requestID)
      requestID = PHInvalidImageRequestID
    }
    statusObservation?.invalidate()
    statusObservation = nil
    if let timeObserver {
      player?.removeTimeObserver(timeObserver)
    }
    timeObserver = nil
    player?.pause()
    player?.replaceCurrentItem(with: nil)
    container.playerLayer.player = nil
    player = nil
    channel.setMethodCallHandler(nil)
  }

  private static func millis(_ time: CMTime?) -> Int {
    guard let time, time.isNumeric else { return 0 }
    return Int(time.seconds * 1000)
  }
}
