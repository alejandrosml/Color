// SPDX-License-Identifier: MIT
import AVFoundation
import Accelerate
import Flutter
import ImageIO
import PhotosUI
import StoreKit
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var native: ColorNative?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ColorNative") {
      native = ColorNative(registrar: registrar)
      ColorOpenRequests.shared.connect(registrar.messenger())
    }
  }
}

/// The window of Color. The gestures of the system that start at an edge of
/// the screen — going home, the control centre — wait for a second swipe, so
/// that a trait drawn near an edge stays a trait.
class ColorViewController: FlutterViewController {
  override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
}

/// The drawings that iOS asks Color to open. A drawing of Color's own folder
/// opens where it is; one of elsewhere is copied in the temporary folder, and
/// the studio puts the copy with its drawings. The other side is
/// lib/open_requests.dart.
final class ColorOpenRequests {
  static let shared = ColorOpenRequests()

  private let copying = DispatchQueue(label: "org.edupaint.open", qos: .userInitiated)
  private var channel: FlutterMethodChannel?
  /// What was asked for before the studio listens; nil once it does.
  private var waiting: [[String: Any]]? = []

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "org.edupaint/open", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "ready" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.waiting ?? [])
      self?.waiting = nil
    }
    self.channel = channel
  }

  func take(_ urls: [URL]) {
    for url in urls where url.isFileURL && url.pathExtension.lowercased() == "edupaint" {
      copying.async {
        guard let request = ColorOpenRequests.request(for: url) else { return }
        DispatchQueue.main.async { self.send(request) }
      }
    }
  }

  private func send(_ request: [String: Any]) {
    if waiting == nil {
      channel?.invokeMethod("open", arguments: request)
    } else {
      waiting?.append(request)
    }
  }

  private static func request(for url: URL) -> [String: Any]? {
    let files = FileManager.default
    if let documents = ColorNative.userFolder(.documentDirectory) {
      let own = URL(fileURLWithPath: documents).appendingPathComponent("Dessins")
      if url.resolvingSymlinksInPath().deletingLastPathComponent().path
          == own.resolvingSymlinksInPath().path {
        return ["path": own.appendingPathComponent(url.lastPathComponent).path, "copy": false]
      }
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let inbox = files.temporaryDirectory.appendingPathComponent("color-inbox")
      .appendingPathComponent(UUID().uuidString)
    let copy = inbox.appendingPathComponent(url.lastPathComponent)
    var refused: NSError?
    var copied = false
    // A drawing kept in iCloud is brought first.
    NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &refused) {
      do {
        try files.createDirectory(at: inbox, withIntermediateDirectories: true)
        try files.copyItem(at: $0, to: copy)
        copied = true
      } catch {
        // Nothing to open: the person sees Color as it was.
      }
    }
    return copied ? ["path": copy.path, "copy": true] : nil
  }
}

/// A picture that Color does not read by itself — HEIC, WebP, TIFF — or that
/// is larger than it takes, made again as one that it reads: upright, its
/// longer side of 4096 pixels at most. The other side is lib/image_choice.dart.
enum ColorPictures {
  private static let most = 4096

  /// Nil when Color reads the file as it is, or when the system does not
  /// know it either.
  static func readable(path: String) -> Data? {
    let once = [kCGImageSourceShouldCache: false] as CFDictionary
    guard path.hasPrefix("/"), !path.utf8.contains(0),
          let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, once),
          let type = CGImageSourceGetType(source) as String?,
          let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, once) as? [CFString: Any],
          let width = facts[kCGImagePropertyPixelWidth] as? Int,
          let height = facts[kCGImagePropertyPixelHeight] as? Int,
          width > 0, height > 0 else { return nil }
    // The bounds of lib/raster_source.dart.
    if ["public.png", "public.jpeg"].contains(type), width <= 8192, height <= 8192,
       width * height <= 16 * 1024 * 1024 {
      return nil
    }
    let made: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: min(max(width, height), most),
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, made as CFDictionary) else {
      return nil
    }
    // A picture one can see through stays so.
    let opaque = [CGImageAlphaInfo.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
    let bytes = NSMutableData()
    guard let target = CGImageDestinationCreateWithData(
      bytes, (opaque ? "public.jpeg" : "public.png") as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(
      target, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    return CGImageDestinationFinalize(target) ? bytes as Data : nil
  }
}

/// « Color parle » (Color 1.5): the voice of the device says a few words for a
/// child who does not read yet: the name of a tool, an advice, the card of an
/// animal. The voice is the one the person chose in the settings of the
/// device, and nothing leaves it. The other side is lib/voice.dart. The last
/// sentence is what matters: it cuts the one before.
final class ColorVoice {
  // To find a voice, or to open the one that speaks, can take the system a
  // while: never on the thread of the interface, which draws meanwhile. One
  // thing at a time, in their order.
  private let work = DispatchQueue(label: "org.edupaint.voice", qos: .userInitiated)
  private lazy var synthesizer = AVSpeechSynthesizer()
  // As `ready` found them, when « Color parle » was last switched on or a
  // language chosen.
  private var voices: [String: AVSpeechSynthesisVoice] = [:]

  /// Longer than any text of Color.
  private static let mostCharacters = 4096

  func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let method = call.method
    guard ["ready", "say", "stop"].contains(method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    let values = call.arguments as? [String: Any]
    let language = values?["language"] as? String ?? ""
    let text = values?["text"] as? String ?? ""
    work.async {
      var said: Any?
      switch method {
      case "ready":
        self.voices[language] = AVSpeechSynthesisVoice(language: language)
        said = self.voices[language] != nil
      case "say": said = self.say(text, language)
      default: self.stop()
      }
      let answer = said
      DispatchQueue.main.async { result(answer) }
    }
  }

  private func say(_ text: String, _ language: String) -> Bool {
    guard !text.isEmpty, text.count <= ColorVoice.mostCharacters,
          let voice = voices[language] ?? AVSpeechSynthesisVoice(language: language) else {
      return false
    }
    voices[language] = voice
    stop()
    let sentence = AVSpeechUtterance(string: text)
    sentence.voice = voice
    // A little slower than the voice's own pace.
    sentence.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
    synthesizer.speak(sentence)
    return true
  }

  private func stop() {
    if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
  }
}

/// « Emporter le film » (Color 1.5): the pictures of the film of a drawing,
/// which Dart paints and hands over one by one, become a video that every
/// telephone plays (H.264 in an MP4). The other side is lib/film_export.dart.
/// Off the main thread, one picture at a time: a picture is answered once it
/// is taken, and the next one comes then.
final class ColorFilm {
  private let work = DispatchQueue(label: "org.edupaint.film", qos: .userInitiated)
  private var writer: AVAssetWriter?
  private var input: AVAssetWriterInput?
  private var pictures: AVAssetWriterInputPixelBufferAdaptor?
  private var width = 0
  private var height = 0
  private var clock = CMTime.zero

  func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let values = call.arguments as? [String: Any]
    func reply(_ done: @escaping () -> Bool) {
      work.async {
        let answer = done()
        DispatchQueue.main.async { result(answer) }
      }
    }
    switch call.method {
    case "begin":
      guard let path = values?["path"] as? String, path.hasPrefix("/"),
            let width = values?["width"] as? Int, let height = values?["height"] as? Int,
            (2...4096).contains(width), (2...4096).contains(height),
            width % 2 == 0, height % 2 == 0 else {
        result(false)
        return
      }
      reply { self.begin(URL(fileURLWithPath: path), width: width, height: height) }
    case "add":
      guard let rgba = (values?["rgba"] as? FlutterStandardTypedData)?.data,
            let milliseconds = values?["milliseconds"] as? Int, milliseconds > 0 else {
        result(false)
        return
      }
      reply { self.add(rgba, milliseconds: milliseconds) }
    case "finish":
      work.async { self.finish { done in DispatchQueue.main.async { result(done) } } }
    case "abandon":
      reply {
        self.writer?.cancelWriting()
        self.forget()
        return true
      }
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func begin(_ url: URL, width: Int, height: Int) -> Bool {
    writer?.cancelWriting()
    forget()
    // What a film cut short left there; the system refuses to write over it.
    try? FileManager.default.removeItem(at: url)
    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return false }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 5_000_000,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
      ],
      AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
      ],
    ])
    input.expectsMediaDataInRealTime = false
    let pictures = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
      ])
    guard writer.canAdd(input) else { return false }
    writer.add(input)
    writer.shouldOptimizeForNetworkUse = true
    guard writer.startWriting() else { return false }
    writer.startSession(atSourceTime: .zero)
    self.writer = writer
    self.input = input
    self.pictures = pictures
    self.width = width
    self.height = height
    clock = .zero
    return true
  }

  private func add(_ rgba: Data, milliseconds: Int) -> Bool {
    guard let writer = writer, let input = input, let pictures = pictures,
          rgba.count == width * height * 4 else { return false }
    // The encoder takes the pictures at its own pace.
    let limit = Date().addingTimeInterval(20)
    while !input.isReadyForMoreMediaData {
      guard writer.status == .writing, Date() < limit else { return false }
      Thread.sleep(forTimeInterval: 0.004)
    }
    var made: CVPixelBuffer?
    guard let pool = pictures.pixelBufferPool,
          CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) == kCVReturnSuccess,
          let buffer = made else { return false }
    CVPixelBufferLockBaseAddress(buffer, [])
    let copied = rgba.withUnsafeBytes { bytes -> Bool in
      guard let from = bytes.baseAddress,
            let to = CVPixelBufferGetBaseAddress(buffer) else { return false }
      var source = vImage_Buffer(
        data: UnsafeMutableRawPointer(mutating: from), height: vImagePixelCount(height),
        width: vImagePixelCount(width), rowBytes: width * 4)
      var target = vImage_Buffer(
        data: to, height: vImagePixelCount(height), width: vImagePixelCount(width),
        rowBytes: CVPixelBufferGetBytesPerRow(buffer))
      // Red, green, blue, alpha to blue, green, red, alpha.
      return vImagePermuteChannels_ARGB8888(
        &source, &target, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags)) == kvImageNoError
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    guard copied, pictures.append(buffer, withPresentationTime: clock) else { return false }
    clock = clock + CMTime(value: CMTimeValue(milliseconds), timescale: 1000)
    return true
  }

  private func finish(_ done: @escaping (Bool) -> Void) {
    guard let writer = writer, let input = input, writer.status == .writing else {
      forget()
      done(false)
      return
    }
    input.markAsFinished()
    // The last picture stays until here.
    writer.endSession(atSourceTime: clock)
    writer.finishWriting {
      let whole = writer.status == .completed
      self.work.async {
        self.forget()
        done(whole)
      }
    }
  }

  private func forget() {
    writer = nil
    input = nil
    pictures = nil
  }
}

/// What only iOS does for Color: speak, play its small sounds, print the sheet, and
/// put a copy of a file where the person chooses. The other side is in lib/:
/// studio_sounds.dart, studio_printer.dart and studio_files.dart. A sound is
/// never worth an error: whatever fails there is silence.
final class ColorNative: NSObject, UIDocumentPickerDelegate, PHPickerViewControllerDelegate,
  UIAdaptivePresentationControllerDelegate, AVAudioPlayerDelegate
{
  private let registrar: FlutterPluginRegistrar
  private var channels: [FlutterMethodChannel] = []
  private let voice = ColorVoice()
  private let film = ColorFilm()
  private var players: [Int: AVAudioPlayer] = [:]
  private var sessionReady = false
  private var pendingCopy: FlutterResult?
  private var pendingPhoto: FlutterResult?
  private var pendingOpen: FlutterResult?
  /// Which of the panels opened from here is the last one.
  private var turn = 0
  private var printing = false

  /// More sounds, or longer ones, than Color has are not Color's: 71 since
  /// Color 1.3, the grains of the gestures included.
  private static let mostSounds = 128
  private static let mostBytes = 1 << 20

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
    let messenger = registrar.messenger()
    let sound = FlutterMethodChannel(name: "org.edupaint/sound", binaryMessenger: messenger)
    sound.setMethodCallHandler { [weak self] call, result in
      guard call.method == "play" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.play(call.arguments) ?? false)
    }
    let spoken = FlutterMethodChannel(name: "org.edupaint/voice", binaryMessenger: messenger)
    spoken.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      // A device put to silence stays silent.
      self.prepareSession()
      self.voice.answer(call, result)
    }
    let films = FlutterMethodChannel(name: "org.edupaint/film", binaryMessenger: messenger)
    films.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      self.film.answer(call, result)
    }
    let printer = FlutterMethodChannel(name: "org.edupaint/print", binaryMessenger: messenger)
    printer.setMethodCallHandler { [weak self] call, result in
      guard call.method == "printImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self = self else {
        result(FlutterError(code: "PRINT_FAILED", message: "Color n’est plus là.", details: nil))
        return
      }
      self.printImage(call.arguments, result: result)
    }
    let files = FlutterMethodChannel(name: "org.edupaint/files", binaryMessenger: messenger)
    files.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "saveAs": self.saveAs(call.arguments, result: result)
      case "choosePhoto": self.choosePhoto(result: result)
      // The panel of « Ouvrir » is not of this file: Dart asks when it went.
      case "panelGone": self.panelGone(result)
      case "readablePicture":
        guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
          result(nil)
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let bytes = ColorPictures.readable(path: path)
          DispatchQueue.main.async { result(bytes.map(FlutterStandardTypedData.init(bytes:))) }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
    let folders = FlutterMethodChannel(name: "org.edupaint/folders", binaryMessenger: messenger)
    folders.setMethodCallHandler { call, result in
      switch call.method {
      case "support": result(ColorNative.userFolder(.applicationSupportDirectory))
      case "documents": result(ColorNative.userFolder(.documentDirectory))
      case "temporary": result(ColorNative.userFolder(.cachesDirectory))
      default: result(FlutterMethodNotImplemented)
      }
    }
    let country = FlutterMethodChannel(name: "org.edupaint/country", binaryMessenger: messenger)
    country.setMethodCallHandler { call, result in
      switch call.method {
      case "signs": result(ColorNative.countrySigns())
      case "store": ColorNative.storeCountry { result($0) }
      default: result(FlutterMethodNotImplemented)
      }
    }
    channels = [sound, spoken, films, printer, files, folders, country]
  }

  /// What the device says of its country, for the paint pot
  /// (lib/country_signs.dart), at once: the region of the settings and the
  /// time zone. The country of the App Store, which may be slow, is asked
  /// apart ("store"): it never keeps them waiting.
  static func countrySigns() -> [String: Any] {
    var codes: [String] = []
    if let region = Locale.current.region?.identifier {
      codes.append(region)
    }
    return ["codes": codes, "timeZone": TimeZone.current.identifier]
  }

  /// The country of the App Store (three letters), or nil.
  static func storeCountry(_ done: @escaping (String?) -> Void) {
    Task {
      let store = await Storefront.current
      let code = store?.countryCode
      await MainActor.run { done(code) }
    }
  }

  /// A folder of Color in the user's domain, as path_provider gave it before
  /// (lib/app_folders.dart): its own folder (Application Support, which
  /// Dart makes when it is missing), the documents, the caches.
  static func userFolder(_ directory: FileManager.SearchPathDirectory) -> String? {
    NSSearchPathForDirectoriesInDomains(directory, .userDomainMask, true).first
  }

  /// The controller of the window of Color.
  private func root() -> UIViewController? {
    if let controller = registrar.viewController { return controller }
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    return (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
  }

  /// The controller above which a panel of the system opens.
  private func presenter() -> UIViewController? {
    var top = root()
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  // MARK: Sounds

  /// Ambient: the sounds and the voice of Color mix with whatever plays, and
  /// the silent switch of the device silences them.
  private func prepareSession() {
    if sessionReady { return }
    try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [])
    sessionReady = true
  }

  /// Starts the sound `id` from its beginning. `wav` comes with the first
  /// request for a sound and is kept for the next ones. True when the sound
  /// started; false also says that its bytes are wanted again.
  private func play(_ arguments: Any?) -> Bool {
    guard let values = arguments as? [String: Any],
          let id = values["id"] as? Int,
          id >= 0, id < ColorNative.mostSounds else { return false }
    prepareSession()
    if let bytes = values["wav"] as? FlutterStandardTypedData {
      // The engine keeps the bytes of the message only until the answer: the
      // sound gets a copy of its own.
      let owned = bytes.data.withUnsafeBytes { Data($0) }
      guard owned.count >= 44, owned.count <= ColorNative.mostBytes,
            let player = try? AVAudioPlayer(data: owned) else {
        players[id] = nil
        return false
      }
      player.delegate = self
      player.prepareToPlay()
      players[id] = player
    }
    guard let player = players[id] else { return false }
    // The same sound asked again while it plays starts again, from its
    // beginning. Never stop(): it would undo the preparation, and the sound
    // would be prepared again before every play.
    player.currentTime = 0
    if player.isPlaying { return true }
    return player.play()
  }

  /// A sound that has finished is no longer prepared, as Apple documents:
  /// prepared again at once, so that the next request starts it without
  /// waiting.
  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    player.currentTime = 0
    player.prepareToPlay()
  }

  // MARK: Printing

  /// « Imprimer » : the print panel of iOS, one page, the picture as large as
  /// the paper allows. Nothing goes to a printer unless the person confirms.
  private func printImage(_ arguments: Any?, result: @escaping FlutterResult) {
    guard !printing else {
      result(FlutterError(code: "PRINT_BUSY", message: "Une impression est déjà ouverte.", details: nil))
      return
    }
    guard let values = arguments as? [String: Any],
          let bytes = values["rgba"] as? FlutterStandardTypedData,
          let width = values["width"] as? Int,
          let height = values["height"] as? Int,
          let name = values["name"] as? String,
          width > 0, height > 0, width <= 8192, height <= 8192,
          bytes.data.count == width * height * 4 else {
      result(FlutterError(code: "INVALID_ARGUMENT",
                          message: "Une image, sa taille et son nom sont nécessaires.", details: nil))
      return
    }
    guard UIPrintInteractionController.isPrintingAvailable else {
      result(FlutterError(code: "NO_PRINTER",
                          message: "Cet appareil ne sait pas imprimer.", details: nil))
      return
    }
    // Opaque pixels, four bytes each, rows from the top: the fourth byte is
    // not read.
    let owned = bytes.data.withUnsafeBytes { Data($0) }
    guard let provider = CGDataProvider(data: owned as CFData),
          let space = CGColorSpace(name: CGColorSpace.sRGB),
          let pixels = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: width * 4, space: space,
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: true,
                               intent: .defaultIntent) else {
      result(FlutterError(code: "PRINT_FAILED",
                          message: "L’image du dessin n’a pas pu être préparée.", details: nil))
      return
    }
    let controller = UIPrintInteractionController.shared
    let info = UIPrintInfo(dictionary: nil)
    info.outputType = .photo
    info.orientation = width > height ? .landscape : .portrait
    info.jobName = name
    controller.printInfo = info
    controller.printingItem = UIImage(cgImage: pixels)
    printing = true
    let finished: UIPrintInteractionController.CompletionHandler = { [weak self] _, completed, error in
      self?.printing = false
      if let error = error {
        result(FlutterError(code: "PRINT_FAILED", message: error.localizedDescription, details: nil))
        return
      }
      result(completed ? "printed" : "cancelled")
    }
    let shown: Bool
    if UIDevice.current.userInterfaceIdiom == .pad, let view = presenter()?.view {
      // On an iPad the panel points at the middle of the window.
      let middle = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
      shown = controller.present(from: middle, in: view, animated: true, completionHandler: finished)
    } else {
      shown = controller.present(animated: true, completionHandler: finished)
    }
    // A panel that does not open never calls back: the studio would wait for
    // it, and take no other gesture.
    if !shown {
      printing = false
      result(FlutterError(code: "PRINT_FAILED",
                          message: "Le panneau d’impression ne s’est pas ouvert.", details: nil))
    }
  }

  // MARK: A photo of the device

  /// « Sur une image », « Dans les photos » : the panel of iOS, which shows
  /// the photos without giving Color access to them. The answer is a copy of
  /// the one that was touched, in the temporary folder.
  private func choosePhoto(result: @escaping FlutterResult) {
    guard pendingPhoto == nil, let presenter = presenter() else {
      result(FlutterError(code: "PHOTOS_BUSY", message: "Un panneau est déjà ouvert.", details: nil))
      return
    }
    var wanted = PHPickerConfiguration()
    wanted.filter = .images
    wanted.selectionLimit = 1
    wanted.preferredAssetRepresentationMode = .current
    let picker = PHPickerViewController(configuration: wanted)
    picker.delegate = self
    pendingPhoto = result
    presenter.present(picker, animated: true)
    picker.presentationController?.delegate = self
    turn += 1
    let mine = turn
    whenGone({ [weak picker] in picker?.presentingViewController != nil }, quiet: 3) { [weak self] in
      if let self = self, self.turn == mine { self.answer(&self.pendingPhoto) }
    }
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    let answer = pendingPhoto
    pendingPhoto = nil
    picker.dismiss(animated: true)
    guard let photo = results.first?.itemProvider else {
      answer?(nil)
      return
    }
    photo.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, error in
      // The file goes when this block ends: Color keeps a copy of its own.
      var copy: URL?
      if let url = url {
        let inbox = FileManager.default.temporaryDirectory.appendingPathComponent("color-inbox")
          .appendingPathComponent(UUID().uuidString)
        let target = inbox.appendingPathComponent(url.lastPathComponent)
        do {
          try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
          try FileManager.default.copyItem(at: url, to: target)
          copy = target
        } catch {
          copy = nil
        }
      }
      DispatchQueue.main.async {
        if let copy = copy {
          answer?(copy.path)
        } else {
          answer?(FlutterError(code: "PHOTO_FAILED",
                               message: error?.localizedDescription ?? "Cette photo n’a pas pu être lue.",
                               details: nil))
        }
      }
    }
  }

  // MARK: A copy where the person chooses

  /// « Exporter » : the panel of iOS where the person chooses a place — Files,
  /// iCloud Drive, another application — for a copy of the file at `path`,
  /// which waits in Color's temporary folder. The answer is the name of the
  /// copy, or nothing when the panel was closed.
  private func saveAs(_ arguments: Any?, result: @escaping FlutterResult) {
    guard pendingCopy == nil else {
      result(FlutterError(code: "SAVE_BUSY", message: "Un panneau est déjà ouvert.", details: nil))
      return
    }
    guard let values = arguments as? [String: Any],
          let path = values["path"] as? String,
          FileManager.default.fileExists(atPath: path) else {
      result(FlutterError(code: "INVALID_ARGUMENT",
                          message: "Un fichier et son nom sont nécessaires.", details: nil))
      return
    }
    guard let presenter = presenter() else {
      result(FlutterError(code: "SAVE_FAILED",
                          message: "La fenêtre de Color est introuvable.", details: nil))
      return
    }
    let picker = UIDocumentPickerViewController(forExporting: [URL(fileURLWithPath: path)], asCopy: true)
    picker.delegate = self
    picker.shouldShowFileExtensions = true
    pendingCopy = result
    presenter.present(picker, animated: true)
    picker.presentationController?.delegate = self
    turn += 1
    let mine = turn
    // A long while: the copy of a film may still be on its way.
    whenGone({ [weak picker] in picker?.presentingViewController != nil }, quiet: 30) { [weak self] in
      if let self = self, self.turn == mine { self.answer(&self.pendingCopy) }
    }
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = pendingCopy
    pendingCopy = nil
    result?(urls.first?.lastPathComponent ?? "")
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let result = pendingCopy
    pendingCopy = nil
    result?(nil)
  }

  // MARK: A panel that goes without a word

  /// A panel pulled down with a finger can be closed without a word to its
  /// own delegate: the one of the photos says nothing then, and that of the
  /// files not always. Without an answer the studio would wait for ever, and
  /// take no other gesture. Here is the first of the two ways to know.
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    let closed = presentationController.presentedViewController
    if closed is PHPickerViewController {
      answer(&pendingPhoto)
    } else if closed is UIDocumentPickerViewController {
      answer(&pendingCopy)
      answer(&pendingOpen)
    }
  }

  private func answer(_ waiting: inout FlutterResult?) {
    let result = waiting
    waiting = nil
    result?(nil)
  }

  /// The second way, which depends on no one: the panel is looked at twice a
  /// second. [then] is called [quiet] seconds after it has gone, which leaves
  /// the time to say what was chosen in it, or half a minute after it should
  /// have come and did not: a slow device takes seconds to open it.
  private func whenGone(_ shown: @escaping () -> Bool, quiet: Int, seen: Bool = false,
                        absent: Int = 0, then: @escaping () -> Void) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
      guard let self = self else { return }
      if shown() {
        self.whenGone(shown, quiet: quiet, seen: true, then: then)
      } else if absent < 2 * (seen ? quiet : 30) {
        self.whenGone(shown, quiet: quiet, seen: seen, absent: absent + 1, then: then)
      } else {
        then()
      }
    }
  }

  /// « Ouvrir » : its panel is that of the library file_selector, which
  /// listens to the two buttons alone. Dart asks here when it has gone.
  private func panelGone(_ result: @escaping FlutterResult) {
    answer(&pendingOpen)
    pendingOpen = result
    turn += 1
    let mine = turn
    whenGone({ [weak self] in
      guard let self = self, let panel = self.documentPanel else { return false }
      if panel.presentationController?.delegate == nil {
        panel.presentationController?.delegate = self
      }
      return true
    }, quiet: 10) { [weak self] in
      if let self = self, self.turn == mine { self.answer(&self.pendingOpen) }
    }
  }

  /// The panel of files that is over Color, whoever opened it.
  private var documentPanel: UIViewController? {
    var over = root()
    while let controller = over {
      if controller is UIDocumentPickerViewController { return controller }
      over = controller.presentedViewController
    }
    return nil
  }
}
