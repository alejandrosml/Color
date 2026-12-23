import AVFoundation
import Accelerate
import Cocoa
import FlutterMacOS
import ImageIO
import StoreKit

/// Foundation performs the safe-save operation for a file selected by the user.
/// It does not require creating an arbitrary sibling in the selected directory.
enum EduPaintAtomicFileWriter {
  static func write(path: String, data: Data) throws {
    guard path.hasPrefix("/"), !path.utf8.contains(0) else {
      throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteInvalidFileNameError,
                    userInfo: [NSLocalizedDescriptionKey: "Le chemin du fichier est invalide."])
    }
    let url = URL(fileURLWithPath: path)
    try checkDestination(url)
    let coordinator = NSFileCoordinator(filePresenter: nil)
    var coordinationError: NSError?
    var writeError: Error?
    coordinator.coordinate(writingItemAt: url, options: .forReplacing,
                           error: &coordinationError) { coordinatedURL in
      do {
        try checkDestination(coordinatedURL)
        try data.write(to: coordinatedURL, options: .atomic)
        // Against a power cut: the file, then the folder that names it.
        keepOnDisk(coordinatedURL.path)
        keepOnDisk(coordinatedURL.deletingLastPathComponent().path)
      } catch {
        writeError = error
      }
    }
    if let error = coordinationError { throw error }
    if let error = writeError { throw error }
  }

  /// Asks macOS to put `path` on the disk itself, past the disk's own cache
  /// (F_FULLFSYNC), as a plain flush does not. Best effort: the file is
  /// written either way, and a folder outside what the sandbox opens is
  /// left as it is.
  private static func keepOnDisk(_ path: String) {
    let descriptor = open(path, O_RDONLY)
    guard descriptor >= 0 else { return }
    _ = fcntl(descriptor, F_FULLFSYNC)
    close(descriptor)
  }

  private static func checkDestination(_ url: URL) throws {
    do {
      let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
      guard attributes[.type] as? FileAttributeType == .typeRegular else {
        throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteInvalidFileNameError,
                      userInfo: [NSLocalizedDescriptionKey:
                        "Choisissez un fichier ordinaire, pas un dossier ou un lien symbolique."])
      }
    } catch let error as NSError {
      // A new file is valid. Permission failures must still be reported.
      if error.domain == NSCocoaErrorDomain &&
          (error.code == NSFileReadNoSuchFileError || error.code == NSFileNoSuchFileError) {
        return
      }
      throw error
    }
  }
}

/// The drawings that the person chose in a panel, kept within reach from one
/// start of Color to the next (Color 1.5). The sandbox of macOS forgets them
/// when Color ends, unless Color keeps a bookmark of the file: « Mes dessins »
/// holds it with the card. The other side is lib/file_access.dart.
private final class EduPaintFileAccess {
  /// What was opened by a bookmark, until Color ends: a drawing taken from
  /// « Mes dessins » is saved again in its file.
  private var opened: [URL] = []

  static func bookmark(path: String) -> Data? {
    guard path.hasPrefix("/"), !path.utf8.contains(0) else { return nil }
    return try? URL(fileURLWithPath: path).bookmarkData(options: [.withSecurityScope],
                                                        includingResourceValuesForKeys: nil,
                                                        relativeTo: nil)
  }

  /// Where the file of `bookmark` is now, even moved or renamed, ready to be
  /// read and written; nil when it is gone, thrown away, or on a disk that is
  /// not there: nothing is mounted and nothing is asked for it.
  func regain(bookmark: Data) -> String? {
    var stale = false
    guard let url = try? URL(resolvingBookmarkData: bookmark,
                             options: [.withSecurityScope, .withoutUI, .withoutMounting],
                             relativeTo: nil, bookmarkDataIsStale: &stale),
          url.isFileURL,
          !url.pathComponents.contains(where: { $0 == ".Trash" || $0 == ".Trashes" }) else {
      return nil
    }
    if !opened.contains(url), url.startAccessingSecurityScopedResource() {
      opened.append(url)
    }
    return FileManager.default.isReadableFile(atPath: url.path) ? url.path : nil
  }

  deinit {
    for url in opened { url.stopAccessingSecurityScopedResource() }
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

/// One request to print a drawing: the print panel of macOS, as a sheet on
/// Color's window. Nothing goes to a printer unless the person confirms it
/// there.
private final class EduPaintPrintJob: NSObject {
  private let result: FlutterResult
  private let finished: () -> Void

  init(result: @escaping FlutterResult, finished: @escaping () -> Void) {
    self.result = result
    self.finished = finished
    super.init()
  }

  /// One page: the image as large as the page allows, never distorted, in
  /// the middle of the paper, the page turned the way the image is.
  func run(image: NSImage, pixelsWide: Int, pixelsHigh: Int, name: String, window: NSWindow) {
    // A copy: what suits a drawing never becomes the person's default for
    // other documents.
    guard let info = NSPrintInfo.shared.copy() as? NSPrintInfo else {
      finish(FlutterError(code: "PRINT_FAILED",
                          message: "Les réglages d’impression sont indisponibles.", details: nil))
      return
    }
    info.orientation = pixelsWide > pixelsHigh ? .landscape : .portrait
    // What a printer cannot reach is rarely the same on each side: the image
    // keeps to the larger margin on both sides, and to a centimetre and a
    // half, which another printer chosen in the panel can reach as well.
    let paper = info.paperSize
    let reach = info.imageablePageBounds
    let least: CGFloat = 43
    func margin(_ first: CGFloat, _ second: CGFloat) -> CGFloat {
      let larger = max(first, second)
      return larger.isFinite && larger >= 0 && larger < 144 ? max(least, larger) : least
    }
    let across = margin(reach.minX, paper.width - reach.maxX)
    let down = margin(reach.minY, paper.height - reach.maxY)
    info.leftMargin = across
    info.rightMargin = across
    info.topMargin = down
    info.bottomMargin = down
    // One page, whatever the paper and the direction finally chosen in the
    // panel: the view is larger than any sheet of paper, in the proportions
    // of the image, and « fit » reduces it to the page of the moment.
    info.horizontalPagination = .fit
    info.verticalPagination = .fit
    info.isHorizontallyCentered = true
    info.isVerticallyCentered = true

    let enlargement = 4000 / CGFloat(max(pixelsWide, pixelsHigh))
    let view = NSImageView(frame: NSRect(x: 0, y: 0, width: CGFloat(pixelsWide) * enlargement,
                                         height: CGFloat(pixelsHigh) * enlargement))
    view.imageScaling = .scaleProportionallyUpOrDown
    view.image = image

    let operation = NSPrintOperation(view: view, printInfo: info)
    operation.jobTitle = name
    operation.showsPrintPanel = true
    operation.showsProgressPanel = true
    operation.printPanel.options = [.showsCopies, .showsPaperSize, .showsOrientation, .showsPreview]
    operation.runModal(for: window, delegate: self,
                       didRun: #selector(printOperationDidRun(_:success:contextInfo:)),
                       contextInfo: nil)
  }

  /// AppKit calls this when the operation is over: confirmed, given up, or
  /// failed — AppKit does not tell a failure from a cancellation.
  @objc func printOperationDidRun(_ printOperation: NSPrintOperation, success: Bool,
                                  contextInfo: UnsafeMutableRawPointer?) {
    finish(success ? "printed" : "cancelled")
  }

  private func finish(_ answer: Any?) {
    let done = finished
    result(answer)
    // The window lets go of this job here: nothing after this line.
    done()
  }
}

/// The small sounds of the studio. The Rust core holds them and hands each of
/// them here once, as the bytes of a WAV file; macOS plays them, several at
/// once when the grains of a gesture overlap. The other
/// side is lib/studio_sounds.dart. A sound is never worth an error: whatever
/// fails here is silence, and the answer `false`.
private final class EduPaintSounds {
  /// More sounds, or longer ones, than Color has are not Color's: 71 since
  /// Color 1.3, the grains of the gestures included.
  private static let mostSounds = 128
  private static let mostBytes = 1 << 20
  private var sounds: [Int: NSSound] = [:]

  /// Starts the sound `id`, from its beginning. `wav` comes with the first
  /// request for a sound and is kept for the next ones. True when the sound
  /// was started; false also says that its bytes are wanted again.
  func play(id: Int, wav: Data?) -> Bool {
    guard id >= 0, id < EduPaintSounds.mostSounds else { return false }
    if let wav = wav {
      guard wav.count >= 44, wav.count <= EduPaintSounds.mostBytes,
            let sound = NSSound(data: wav) else {
        sounds[id] = nil
        return false
      }
      sounds[id] = sound
    }
    guard let sound = sounds[id] else { return false }
    // The same sound asked again while it plays starts again, from its
    // beginning, without being stopped and started anew.
    if sound.isPlaying {
      sound.currentTime = 0
      return true
    }
    return sound.play()
  }
}

/// « Color parle » (Color 1.5): the voice of the device says a few words for a
/// child who does not read yet: the name of a tool, an advice, the card of an
/// animal. The voice is the one the person chose in the settings of the
/// device, and nothing leaves it. The other side is lib/voice.dart. The last
/// sentence is what matters: it cuts the one before.
private final class EduPaintVoice {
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
    guard !text.isEmpty, text.count <= EduPaintVoice.mostCharacters,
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
private final class EduPaintFilm {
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

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  private var filesChannel: FlutterMethodChannel?
  private var lifecycleChannel: FlutterMethodChannel?
  private var printChannel: FlutterMethodChannel?
  private var soundChannel: FlutterMethodChannel?
  private var voiceChannel: FlutterMethodChannel?
  private var filmChannel: FlutterMethodChannel?
  private var foldersChannel: FlutterMethodChannel?
  private var countryChannel: FlutterMethodChannel?
  private var openChannel: FlutterMethodChannel?
  // The drawings asked for before the studio listens; nil once it does.
  private var drawingsToOpen: [[String: Any]]? = []
  private let sounds = EduPaintSounds()
  private let voice = EduPaintVoice()
  private let film = EduPaintFilm()
  private let fileAccess = EduPaintFileAccess()
  private var printJob: EduPaintPrintJob?
  private var diagnostics: EduPaintDiagnostics?
  private var lifecycleHandlerReady = false
  private let fileWriteQueue = DispatchQueue(label: "org.edupaint.files", qos: .userInitiated)
  private var closeRequestQueued = false

  /// A folder of Color in the user's domain, as path_provider gave it before
  /// (lib/app_folders.dart): its own folder (Application Support, which
  /// Dart makes when it is missing), the documents, the caches. On the Mac
  /// its own folder and the caches are shared by the programs of a person
  /// outside a sandbox: the identifier of Color comes after them, as it did.
  static func userFolder(_ directory: FileManager.SearchPathDirectory) -> String? {
    guard let path = NSSearchPathForDirectoriesInDomains(directory, .userDomainMask, true).first
    else { return nil }
    guard directory == .applicationSupportDirectory || directory == .cachesDirectory,
          let identifier = Bundle.main.bundleIdentifier else { return path }
    return URL(fileURLWithPath: path).appendingPathComponent(identifier).path
  }

  func requestExitDecision(_ completion: @escaping (Bool) -> Void) {
    guard lifecycleHandlerReady, let channel = lifecycleChannel else {
      // No studio yet, or none any more: no drawing to ask about. A Color that
      // does not start must still let itself be closed.
      completion(true)
      return
    }
    channel.invokeMethod("requestExit", arguments: nil) { response in
      // Missing Dart handlers, malformed replies and platform errors all cancel.
      let reply = response as? [String: Any]
      let shouldExit = reply?["response"] as? String == "exit"
      DispatchQueue.main.async { completion(shouldExit) }
    }
  }

  /// Hands the drawings asked for in the Finder to the studio
  /// (lib/open_requests.dart). macOS lets Color read and write them, as if
  /// they had been chosen in its panel.
  func openDrawings(_ urls: [URL]) {
    for url in urls where url.isFileURL && url.pathExtension.lowercased() == "edupaint" {
      let request: [String: Any] = ["path": url.path, "copy": false]
      if drawingsToOpen == nil {
        openChannel?.invokeMethod("open", arguments: request)
      } else {
        drawingsToOpen?.append(request)
      }
    }
  }

  /// The session of the person ends: Dart keeps the drawing for the next
  /// start, then `done`. Without Dart there is nothing to wait for.
  func keepForNextStart(_ done: @escaping () -> Void) {
    guard lifecycleHandlerReady, let channel = lifecycleChannel else {
      DispatchQueue.main.async(execute: done)
      return
    }
    channel.invokeMethod("sessionEnds", arguments: nil) { _ in
      DispatchQueue.main.async(execute: done)
    }
  }

  override func performClose(_ sender: Any?) {
    requestApplicationClose()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    // The native close button also consults the delegate. Never remove the
    // Flutter view before Dart can present and complete its save confirmation.
    requestApplicationClose()
    return false
  }

  private func requestApplicationClose() {
    guard !closeRequestQueued else { return }
    closeRequestQueued = true
    // Leave AppKit's close-button action before requesting an asynchronous
    // Flutter confirmation through the application's public lifecycle channel.
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.closeRequestQueued = false
      NSApplication.shared.terminate(self)
    }
  }

  /// « Imprimer » : the picture of the sheet, handed to the print panel of
  /// macOS. The other side is lib/studio_printer.dart.
  private func printImage(arguments: Any?, result: @escaping FlutterResult) {
    guard printJob == nil, attachedSheet == nil else {
      result(FlutterError(code: "PRINT_BUSY",
                          message: "Un panneau est déjà ouvert sur la fenêtre.", details: nil))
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
    // The engine keeps the bytes of the message only until the answer: the
    // image gets a copy of its own, which lives as long as the image does.
    let owned = bytes.data.withUnsafeBytes { buffer in
      Data(bytes: buffer.baseAddress!, count: buffer.count)
    }
    // Opaque pixels, four bytes each, rows from the top: the fourth byte is
    // not read.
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
    let image = NSImage(cgImage: pixels, size: NSSize(width: width, height: height))
    let job = EduPaintPrintJob(result: result) { [weak self] in self?.printJob = nil }
    printJob = job
    job.run(image: image, pixelsWide: width, pixelsHigh: height, name: name, window: self)
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    let visibleSize = (self.screen ?? NSScreen.main)?.visibleFrame.size
    let initialWidth = min(1280, max(680, (visibleSize?.width ?? 1360) - 80))
    let initialHeight = min(850, max(520, (visibleSize?.height ?? 930) - 80))
    self.contentViewController = flutterViewController
    self.setFrame(NSRect(x: windowFrame.origin.x, y: windowFrame.origin.y,
                        width: initialWidth, height: initialHeight), display: true)
    self.minSize = NSSize(width: 680, height: 520)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(name: "org.edupaint/files",
                                      binaryMessenger: flutterViewController.engine.binaryMessenger)
    let writeQueue = fileWriteQueue
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "writeAtomic": break
      case "keepAccess":
        let path = (call.arguments as? [String: Any])?["path"] as? String
        result(path.flatMap(EduPaintFileAccess.bookmark(path:)).map(FlutterStandardTypedData.init(bytes:)))
        return
      case "readablePicture":
        guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
          result(nil)
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let bytes = ColorPictures.readable(path: path)
          DispatchQueue.main.async { result(bytes.map(FlutterStandardTypedData.init(bytes:))) }
        }
        return
      case "regainAccess":
        let kept = (call.arguments as? [String: Any])?["access"] as? FlutterStandardTypedData
        result(kept.flatMap { self?.fileAccess.regain(bookmark: $0.data) })
        return
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      guard let arguments = call.arguments as? [String: Any],
            let path = arguments["path"] as? String,
            let bytes = arguments["bytes"] as? FlutterStandardTypedData else {
        result(FlutterError(code: "INVALID_ARGUMENT",
                            message: "Un chemin et des données binaires sont nécessaires.", details: nil))
        return
      }
      let data = bytes.data
      writeQueue.async {
        do {
          try EduPaintAtomicFileWriter.write(path: path, data: data)
          DispatchQueue.main.async { result(nil) }
        } catch {
          let fileError = error as NSError
          DispatchQueue.main.async {
            result(FlutterError(code: "WRITE_FAILED", message: fileError.localizedDescription,
                                details: ["domain": fileError.domain, "code": fileError.code]))
          }
        }
      }
    }
    filesChannel = channel
    let folders = FlutterMethodChannel(name: "org.edupaint/folders",
                                       binaryMessenger: flutterViewController.engine.binaryMessenger)
    folders.setMethodCallHandler { call, result in
      switch call.method {
      case "support": result(MainFlutterWindow.userFolder(.applicationSupportDirectory))
      case "documents": result(MainFlutterWindow.userFolder(.documentDirectory))
      case "temporary": result(MainFlutterWindow.userFolder(.cachesDirectory))
      default: result(FlutterMethodNotImplemented)
      }
    }
    foldersChannel = folders
    let drawings = FlutterMethodChannel(name: "org.edupaint/open",
                                        binaryMessenger: flutterViewController.engine.binaryMessenger)
    drawings.setMethodCallHandler { [weak self] call, result in
      guard call.method == "ready" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.drawingsToOpen ?? [])
      self?.drawingsToOpen = nil
    }
    openChannel = drawings
    // What the Mac says of its country, for the paint pot
    // (lib/country_signs.dart), at once: the region of the settings and the
    // time zone. The country of the App Store, which may be slow, is asked
    // apart ("store"): it never keeps them waiting.
    let country = FlutterMethodChannel(name: "org.edupaint/country",
                                       binaryMessenger: flutterViewController.engine.binaryMessenger)
    country.setMethodCallHandler { call, result in
      switch call.method {
      case "signs":
        var codes: [String] = []
        if let region = Locale.current.region?.identifier {
          codes.append(region)
        }
        let signs: [String: Any] = ["codes": codes, "timeZone": TimeZone.current.identifier]
        result(signs)
      case "store":
        Task {
          let store = await Storefront.current
          let code = store?.countryCode
          await MainActor.run { result(code) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    countryChannel = country
    lifecycleChannel = FlutterMethodChannel(name: "org.edupaint/lifecycle",
                                           binaryMessenger: flutterViewController.engine.binaryMessenger)
    lifecycleChannel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setHandlerReady" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let ready = call.arguments as? Bool else {
        result(FlutterError(code: "INVALID_ARGUMENT", message: "Expected a Boolean readiness state.", details: nil))
        return
      }
      self?.lifecycleHandlerReady = ready
      result(nil)
    }
    printChannel = FlutterMethodChannel(name: "org.edupaint/print",
                                        binaryMessenger: flutterViewController.engine.binaryMessenger)
    printChannel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "printImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let window = self else {
        result(FlutterError(code: "PRINT_FAILED",
                            message: "La fenêtre de Color n’existe plus.", details: nil))
        return
      }
      window.printImage(arguments: call.arguments, result: result)
    }
    soundChannel = FlutterMethodChannel(name: "org.edupaint/sound",
                                        binaryMessenger: flutterViewController.engine.binaryMessenger)
    soundChannel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "play" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let window = self,
            let values = call.arguments as? [String: Any],
            let id = values["id"] as? Int else {
        result(false)
        return
      }
      // The engine keeps the bytes of the message only until the answer:
      // the sound gets a copy of its own.
      var wav: Data?
      if let bytes = values["wav"] as? FlutterStandardTypedData {
        wav = bytes.data.withUnsafeBytes { buffer -> Data? in
          guard let base = buffer.baseAddress, buffer.count > 0 else { return nil }
          return Data(bytes: base, count: buffer.count)
        }
      }
      result(window.sounds.play(id: id, wav: wav))
    }
    voiceChannel = FlutterMethodChannel(name: "org.edupaint/voice",
                                        binaryMessenger: flutterViewController.engine.binaryMessenger)
    voiceChannel?.setMethodCallHandler { [weak self] call, result in
      guard let window = self else {
        result(false)
        return
      }
      window.voice.answer(call, result)
    }
    filmChannel = FlutterMethodChannel(name: "org.edupaint/film",
                                       binaryMessenger: flutterViewController.engine.binaryMessenger)
    filmChannel?.setMethodCallHandler { [weak self] call, result in
      guard let window = self else {
        result(false)
        return
      }
      window.film.answer(call, result)
    }

    super.awakeFromNib()
    self.delegate = self
    diagnostics = EduPaintDiagnostics(window: self,
      messenger: flutterViewController.engine.binaryMessenger)
  }
}

/// Opt-in observations only: never activates a window or requests a Flutter frame.
private final class EduPaintDiagnostics {
  private weak var window: NSWindow?
  private let channel: FlutterMethodChannel
  private let enabled = ProcessInfo.processInfo.arguments.contains("--edupaint-diagnostics") ||
    Bundle.main.url(forResource: "edupaint-diagnostics", withExtension: "enabled") != nil
  private let queue = DispatchQueue(label: "org.edupaint.diagnostics", qos: .utility)
  private var observers: [NSObjectProtocol] = []
  private var logURL: URL?

  init(window: NSWindow, messenger: FlutterBinaryMessenger) {
    self.window = window
    channel = FlutterMethodChannel(name: "org.edupaint/diagnostics", binaryMessenger: messenger)
    if enabled {
      do {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
          in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = base.appendingPathComponent("EduPaintStudy/diagnostics", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("session-\(ProcessInfo.processInfo.processIdentifier).jsonl")
        try Data().write(to: url, options: .atomic)
        logURL = url
      } catch {
        NSLog("EduPaint diagnostics unavailable: %@", String(describing: error))
      }
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      switch call.method {
      case "configure":
        result(["enabled": self.enabled && self.logURL != nil,
                "path": self.logURL?.path ?? ""])
      case "record":
        if self.enabled, let payload = call.arguments as? [String: Any] {
          self.record(event: payload["event"] as? String ?? "dart", dart: payload)
        }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    guard enabled, logURL != nil else { return }
    let notifications: [Notification.Name] = [
      NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification,
      NSApplication.didChangeOcclusionStateNotification,
      NSWindow.didChangeOcclusionStateNotification, NSWindow.didBecomeKeyNotification,
      NSWindow.didResignKeyNotification, NSWindow.didResizeNotification,
      NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
      NSWindow.willBeginSheetNotification, NSWindow.didEndSheetNotification,
    ]
    for name in notifications {
      observers.append(NotificationCenter.default.addObserver(forName: name,
        object: nil, queue: .main) { [weak self] notification in
          guard let self = self else { return }
          if let changedWindow = notification.object as? NSWindow,
             changedWindow !== self.window { return }
          let event = notification.name.rawValue
          self.record(event: event)
          self.channel.invokeMethod("snapshot", arguments: event)
        })
    }
    record(event: "native-installed")
  }

  deinit {
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    channel.setMethodCallHandler(nil)
  }

  private func record(event: String, dart: [String: Any]? = nil) {
    guard let url = logURL, let window = window else { return }
    var record: [String: Any] = [
      "timestamp": Date().timeIntervalSince1970,
      "event": event,
      "native": [
        "appActive": NSApp.isActive,
        "appVisible": NSApp.occlusionState.contains(.visible),
        "windowVisible": window.isVisible,
        "windowOcclusionVisible": window.occlusionState.contains(.visible),
        "windowKey": window.isKeyWindow,
        "windowMain": window.isMainWindow,
        "windowMiniaturized": window.isMiniaturized,
        "attachedSheet": window.attachedSheet != nil,
      ],
    ]
    if let dart = dart { record["dart"] = dart }
    guard var bytes = try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]) else { return }
    bytes.append(0x0A)
    let output = bytes
    queue.async {
      // Bound an accidental long diagnostic session without touching documents.
      guard let handle = try? FileHandle(forWritingTo: url) else { return }
      defer { try? handle.close() }
      do {
        if try handle.seekToEnd() < 2 * 1024 * 1024 { try handle.write(contentsOf: output) }
      } catch { /* A diagnostic failure must not affect the drawing session. */ }
    }
  }
}
