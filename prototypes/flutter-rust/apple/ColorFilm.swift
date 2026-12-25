// SPDX-License-Identifier: MIT
// The same on the Mac, the iPhone and the iPad: both Xcode projects compile this file.
import AVFoundation
import Accelerate
import CoreMedia
import CoreVideo
import Foundation
#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif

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
