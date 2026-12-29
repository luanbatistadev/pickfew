import AVFoundation
import Flutter
import Photos
import UIKit

final class DeviceChannel: NSObject, FlutterStreamHandler {
  private let galleryQueue = DispatchQueue(label: "pickfew.device.gallery", qos: .utility)
  private let changesQueue = DispatchQueue(label: "pickfew.device.changes", qos: .userInitiated)
  private let sizesQueue = DispatchQueue(label: "pickfew.device.sizes", qos: .utility)
  private let thumbnailQueue = DispatchQueue(label: "pickfew.device.thumbnail", qos: .userInitiated)
  private let thumbnailSlots = DispatchSemaphore(value: 4)
  private let sharpQueue = DispatchQueue(label: "pickfew.device.sharp", qos: .userInitiated)
  private let sharpSlots = DispatchSemaphore(value: 4)
  private let jobsLock = NSLock()
  private var jobs: [String: ImageJob] = [:]
  private var thermalObserver: NSObjectProtocol?
  private let libraryChanges = LibraryChanges()
  static let imageManager = PHCachingImageManager()
  private static let thumbnailTimeout: TimeInterval = 8
  private static let sharpTimeout: TimeInterval = 20

  func register(with messenger: FlutterBinaryMessenger) {
    let methods = FlutterMethodChannel(name: "pickfew/device", binaryMessenger: messenger)
    methods.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    let events = FlutterEventChannel(name: "pickfew/device/thermal", binaryMessenger: messenger)
    events.setStreamHandler(self)
    let library = FlutterEventChannel(name: "pickfew/device/library", binaryMessenger: messenger)
    library.setStreamHandler(libraryChanges)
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
    case "assetStamps":
      let ids = call.arguments as? [String]
      replyOffMain(result, on: changesQueue) { Self.assetStamps(ids) }
    case "changesSince":
      let token = call.arguments as? FlutterStandardTypedData
      replyOffMain(result, on: changesQueue) { Self.changesSince(token?.data) }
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
      let token = args["token"] as? String ?? UUID().uuidString
      if args["allowNetwork"] as? Bool == true {
        let job = ImageJob(slots: sharpSlots, reply: result)
        run(job, token: token, on: sharpQueue, timeout: Self.sharpTimeout) { job in
          Self.sharpImage(id: id, width: width, height: height, job: job)
        }
        return
      }
      let allowDegraded = args["allowDegraded"] as? Bool ?? true
      let job = ImageJob(slots: thumbnailSlots, reply: result)
      run(job, token: token, on: thumbnailQueue, timeout: Self.thumbnailTimeout) { job in
        Self.thumbnail(id: id, width: width, height: height, allowDegraded: allowDegraded, job: job)
      }
    case "cancelThumbnail":
      if let token = call.arguments as? String {
        cancel(token: token)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func run(
    _ job: ImageJob, token: String, on queue: DispatchQueue, timeout: TimeInterval,
    request: @escaping (ImageJob) -> PHImageRequestID
  ) {
    jobsLock.lock()
    jobs[token] = job
    jobsLock.unlock()
    job.onFinish = { [weak self] in
      guard let self else { return }
      self.jobsLock.lock()
      if self.jobs[token] === job {
        self.jobs[token] = nil
      }
      self.jobsLock.unlock()
    }
    queue.async {
      guard !job.isFinished else { return }
      job.slots.wait()
      guard job.acquire() else {
        job.slots.signal()
        return
      }
      job.setRequest(request(job))
      DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
        job.timeOut()
      }
    }
  }

  private func cancel(token: String) {
    jobsLock.lock()
    let job = jobs.removeValue(forKey: token)
    jobsLock.unlock()
    job?.cancel()
  }

  private static func sharpImage(id: String, width: Int, height: Int, job: ImageJob) -> PHImageRequestID {
    guard width > 0, height > 0,
          let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    else {
      job.finish(nil, degraded: true)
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
      job.finish(image, degraded: false, quality: 0.85)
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
    id: String, width: Int, height: Int, allowDegraded: Bool, job: ImageJob
  ) -> PHImageRequestID {
    guard width > 0, height > 0,
          let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    else {
      job.finish(nil, degraded: true)
      return PHInvalidImageRequestID
    }
    let options = PHImageRequestOptions()
    options.isNetworkAccessAllowed = false
    options.deliveryMode = .opportunistic
    options.resizeMode = .fast
    return imageManager.requestImage(
      for: asset,
      targetSize: CGSize(width: width, height: height),
      contentMode: .aspectFill,
      options: options
    ) { image, info in
      let degraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
      if degraded && image != nil {
        if allowDegraded {
          job.keepDegraded(image)
        }
        return
      }
      job.finish(image, degraded: image == nil)
    }
  }

  private static func assetStamps(_ ids: [String]?) -> [String: Any] {
    let assets: PHFetchResult<PHAsset>
    if let ids {
      assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
    } else {
      let options = PHFetchOptions()
      options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
      assets = PHAsset.fetchAssets(with: options)
    }
    let count = assets.count
    var identifiers: [String] = []
    identifiers.reserveCapacity(count)
    var modified: [Int64] = []
    var created: [Int64] = []
    var width: [Int64] = []
    var height: [Int64] = []
    var duration: [Int64] = []
    var kinds: [UInt8] = []
    var flags: [UInt8] = []
    modified.reserveCapacity(count)
    created.reserveCapacity(count)
    width.reserveCapacity(count)
    height.reserveCapacity(count)
    duration.reserveCapacity(count)
    kinds.reserveCapacity(count)
    flags.reserveCapacity(count)
    assets.enumerateObjects { asset, _, _ in
      identifiers.append(asset.localIdentifier)
      modified.append(millis(asset.modificationDate ?? asset.creationDate))
      created.append(millis(asset.creationDate))
      width.append(Int64(asset.pixelWidth))
      height.append(Int64(asset.pixelHeight))
      duration.append(Int64(asset.duration * 1000))
      kinds.append(UInt8(clamping: asset.mediaType.rawValue))
      var flag: UInt8 = 0
      if asset.mediaSubtypes.contains(.photoScreenshot) { flag |= 1 }
      if asset.isFavorite { flag |= 2 }
      flags.append(flag)
    }
    return [
      "ids": identifiers,
      "modified": packed(modified),
      "created": packed(created),
      "width": packed(width),
      "height": packed(height),
      "duration": packed(duration),
      "kinds": FlutterStandardTypedData(bytes: Data(kinds)),
      "flags": FlutterStandardTypedData(bytes: Data(flags)),
    ]
  }

  private static func millis(_ date: Date?) -> Int64 {
    Int64((date?.timeIntervalSince1970 ?? 0) * 1000)
  }

  private static func packed(_ values: [Int64]) -> FlutterStandardTypedData {
    values.withUnsafeBufferPointer { FlutterStandardTypedData(int64: Data(buffer: $0)) }
  }

  private static func changesSince(_ data: Data?) -> [String: Any] {
    guard #available(iOS 16, *) else { return ["full": true] }
    let library = PHPhotoLibrary.shared()
    let current = archived(library.currentChangeToken)
    guard let data,
          let token = try? NSKeyedUnarchiver.unarchivedObject(ofClass: PHPersistentChangeToken.self, from: data)
    else {
      return ["full": true, "token": current]
    }
    do {
      let changes = try library.fetchPersistentChanges(since: token)
      var inserted = Set<String>()
      var updated = Set<String>()
      var deleted = Set<String>()
      var latest = token
      for change in changes {
        let details = try change.changeDetails(for: .asset)
        inserted.formUnion(details.insertedLocalIdentifiers)
        updated.formUnion(details.updatedLocalIdentifiers)
        deleted.formUnion(details.deletedLocalIdentifiers)
        latest = change.changeToken
      }
      return [
        "inserted": Array(inserted),
        "updated": Array(updated),
        "deleted": Array(deleted),
        "token": archived(latest),
      ]
    } catch {
      return ["full": true, "token": current]
    }
  }

  @available(iOS 16, *)
  private static func archived(_ token: PHPersistentChangeToken) -> Any {
    guard let data = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) else {
      return NSNull()
    }
    return FlutterStandardTypedData(bytes: data)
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

final class ImageJob {
  let slots: DispatchSemaphore
  var onFinish: (() -> Void)?
  private let reply: FlutterResult
  private let lock = NSLock()
  private var finished = false
  private var acquired = false
  private var requestID = PHInvalidImageRequestID
  private var degradedImage: UIImage?

  init(slots: DispatchSemaphore, reply: @escaping FlutterResult) {
    self.slots = slots
    self.reply = reply
  }

  var isFinished: Bool {
    lock.lock()
    defer { lock.unlock() }
    return finished
  }

  func acquire() -> Bool {
    lock.lock()
    defer { lock.unlock() }
    guard !finished else { return false }
    acquired = true
    return true
  }

  func setRequest(_ id: PHImageRequestID) {
    lock.lock()
    let cancelNow = finished
    if !finished {
      requestID = id
    }
    lock.unlock()
    if cancelNow && id != PHInvalidImageRequestID {
      DeviceChannel.imageManager.cancelImageRequest(id)
    }
  }

  func keepDegraded(_ image: UIImage?) {
    lock.lock()
    degradedImage = image
    lock.unlock()
  }

  func cancel() {
    finish(nil, degraded: true, cancelRequest: true)
  }

  func timeOut() {
    lock.lock()
    let fallback = degradedImage
    lock.unlock()
    finish(fallback, degraded: true, cancelRequest: true)
  }

  func finish(_ image: UIImage?, degraded: Bool, quality: CGFloat = 0.8, cancelRequest: Bool = false) {
    lock.lock()
    guard !finished else {
      lock.unlock()
      return
    }
    finished = true
    let release = acquired
    let pending = requestID
    let fallback = image ?? degradedImage
    degradedImage = nil
    lock.unlock()
    if cancelRequest && pending != PHInvalidImageRequestID {
      DeviceChannel.imageManager.cancelImageRequest(pending)
    }
    if release {
      slots.signal()
    }
    onFinish?()
    onFinish = nil
    let isDegraded = degraded || image == nil
    let reply = self.reply
    DispatchQueue.global(qos: .userInitiated).async {
      let data = fallback?.jpegData(compressionQuality: quality).map(FlutterStandardTypedData.init(bytes:))
      DispatchQueue.main.async {
        reply(["data": data ?? NSNull(), "degraded": isDegraded])
      }
    }
  }
}

final class LibraryChanges: NSObject, FlutterStreamHandler, PHPhotoLibraryChangeObserver {
  private var sink: FlutterEventSink?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    PHPhotoLibrary.shared().register(self)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    PHPhotoLibrary.shared().unregisterChangeObserver(self)
    sink = nil
    return nil
  }

  func photoLibraryDidChange(_ changeInstance: PHChange) {
    DispatchQueue.main.async { [weak self] in
      self?.sink?("changed")
    }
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
  private var audioActive = false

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
      activateAudio()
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
    deactivateAudio()
  }

  private func activateAudio() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback)
    try? session.setActive(true)
    audioActive = true
  }

  private func deactivateAudio() {
    guard audioActive else { return }
    audioActive = false
    let session = AVAudioSession.sharedInstance()
    try? session.setActive(false, options: .notifyOthersOnDeactivation)
    try? session.setCategory(.soloAmbient)
  }

  private static func millis(_ time: CMTime?) -> Int {
    guard let time, time.isNumeric else { return 0 }
    return Int(time.seconds * 1000)
  }
}
