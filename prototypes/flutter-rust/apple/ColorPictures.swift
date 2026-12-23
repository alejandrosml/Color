// SPDX-License-Identifier: MIT
// The same on the Mac, the iPhone and the iPad: both Xcode projects compile this file.
import CoreGraphics
import Foundation
import ImageIO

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
