import CoreGraphics
import Foundation
import ImageIO

public enum PictureMode: String, CaseIterable, Codable, Sendable {
  case sideBySide = "Рядом"
  case difference = "Разница"
  case wipe = "Шторка"
}

public struct ImagePoint: Codable, Equatable, Sendable {
  public let x: Int
  public let y: Int
  public let width: Int
  public let height: Int

  public var areaWidth: Int?
  public var areaHeight: Int?

  public var label: String {
    let origin = "x \(x), y \(y)"
    if let areaWidth, let areaHeight { return "\(origin) · \(areaWidth) × \(areaHeight) px" }
    return origin + " px"
  }

  public func belongs(to picture: PreviewImage) -> Bool {
    guard width == picture.width, height == picture.height,
      (0..<width).contains(x), (0..<height).contains(y)
    else { return false }
    if let areaWidth, let areaHeight {
      return areaWidth > 0 && areaHeight > 0 && areaWidth <= width - x && areaHeight <= height - y
    }
    return areaWidth == nil && areaHeight == nil
  }

  public init(x: Int, y: Int, width: Int, height: Int, areaWidth: Int? = nil, areaHeight: Int? = nil) {
    self.x = x
    self.y = y
    self.width = width
    self.height = height
    self.areaWidth = areaWidth
    self.areaHeight = areaHeight
  }
}

public struct PreviewImage: Sendable {
  public let image: CGImage
  public let width: Int
  public let height: Int
  public var dimensions: String { "\(width) × \(height)" }

  public func reviewSnapshot() -> Data? {
    let factor = min(1, 960 / Double(max(image.width, image.height)))
    let w = max(1, Int(Double(image.width) * factor))
    let h = max(1, Int(Double(image.height) * factor))
    guard
      let context = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8,
        bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let data = NSMutableData()
    guard let frame = context.makeImage(),
      let dest = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(dest, frame, nil)
    return CGImageDestinationFinalize(dest) ? data as Data : nil
  }

  public func point(at location: CGPoint, in size: CGSize) -> ImagePoint? {
    guard location.x >= 0, location.y >= 0, location.x < size.width, location.y < size.height
    else { return nil }
    return ImagePoint(
      x: min(width - 1, Int(location.x / size.width * CGFloat(width))),
      y: min(height - 1, Int(location.y / size.height * CGFloat(height))),
      width: width, height: height)
  }

  public func position(of point: ImagePoint, in size: CGSize) -> CGPoint? {
    guard point.belongs(to: self) else { return nil }
    return CGPoint(
      x: (CGFloat(point.x) + 0.5) / CGFloat(width) * size.width,
      y: (CGFloat(point.y) + 0.5) / CGFloat(height) * size.height)
  }

  public func selection(from start: CGPoint, to end: CGPoint, in size: CGSize) -> ImagePoint? {
    guard let first = point(at: start, in: size) else { return nil }
    if max(abs(start.x - end.x), abs(start.y - end.y)) < 3 { return first }
    let bounded = CGPoint(
      x: min(size.width.nextDown, max(0, end.x)),
      y: min(size.height.nextDown, max(0, end.y)))
    guard let last = point(at: bounded, in: size) else { return nil }
    return ImagePoint(
      x: min(first.x, last.x), y: min(first.y, last.y),
      width: width, height: height, areaWidth: abs(last.x - first.x) + 1,
      areaHeight: abs(last.y - first.y) + 1)
  }

  public func region(of point: ImagePoint, in size: CGSize) -> CGRect? {
    guard point.belongs(to: self), let w = point.areaWidth, let h = point.areaHeight else {
      return nil
    }
    let scaleX = size.width / CGFloat(width)
    let scaleY = size.height / CGFloat(height)
    return CGRect(
      x: CGFloat(point.x) * scaleX, y: CGFloat(point.y) * scaleY,
      width: CGFloat(w) * scaleX, height: CGFloat(h) * scaleY)
  }

  public init(image: CGImage, width: Int, height: Int) {
    self.image = image
    self.width = width
    self.height = height
  }
}

public struct PicturePair: Sendable {
  public let old: PreviewImage?
  public let new: PreviewImage?
  public let width: Int
  public let height: Int
  public let reduced: Bool
  public var both: Bool { old != nil && new != nil }

  public func drawnSize(of picture: PreviewImage, in canvas: CGSize) -> CGSize {
    CGSize(
      width: canvas.width * CGFloat(picture.image.width) / CGFloat(width),
      height: canvas.height * CGFloat(picture.image.height) / CGFloat(height))
  }

  private struct Source {
    let source: CGImageSource
    let width: Int
    let height: Int
    init(_ data: Data) throws {
      let options = [kCGImageSourceShouldCache: false] as CFDictionary
      guard let src = CGImageSourceCreateWithData(data as CFData, options),
        let info = CGImageSourceCopyPropertiesAtIndex(src, 0, options) as? [CFString: Any],
        let w = info[kCGImagePropertyPixelWidth] as? Int,
        let h = info[kCGImagePropertyPixelHeight] as? Int,
        (1...100_000).contains(w), (1...100_000).contains(h)
      else {
        throw Problem(String(localized: "Не удалось определить размер изображения."))
      }
      let rotated = (5...8).contains(info[kCGImagePropertyOrientation] as? Int ?? 1)
      source = src
      width = rotated ? h : w
      height = rotated ? w : h
    }

    func decode(scale: Double) throws -> PreviewImage {
      let length = max(1, Int((Double(max(width, height)) * scale).rounded()))
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceThumbnailMaxPixelSize: length,
      ]
      guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
      else {
        throw Problem(String(localized: "Не удалось прочитать изображение."))
      }
      return PreviewImage(image: image, width: width, height: height)
    }
  }

  public init(before: Data?, after: Data?) throws {
    let a = try before.map(Source.init)
    let b = try after.map(Source.init)
    let w = max(a?.width ?? 0, b?.width ?? 0)
    let h = max(a?.height ?? 0, b?.height ?? 0)
    guard w > 0, h > 0 else { throw Problem(String(localized: "Нет изображений для сравнения.")) }
    // Both sides use one scale and origin, even when their dimensions differ.
    let scale = min(1, 2560.0 / Double(max(w, h)), sqrt(4_000_000.0 / Double(w * h)))
    reduced = scale < 1
    old = try a?.decode(scale: scale)
    try Task.checkCancellation()
    new = try b?.decode(scale: scale)
    width = max(old?.image.width ?? 0, new?.image.width ?? 0)
    height = max(old?.image.height ?? 0, new?.image.height ?? 0)
  }

  public struct Difference: Sendable {
    public let layer: CGImage
    public let changed: Int
    public let total: Int
  }

  public func difference() throws -> Difference {
    guard let old, let new else { throw Problem(String(localized: "Чтобы сравнить изображения, нужны обе версии файла.")) }
    let stride = width * 4
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    func render(_ picture: PreviewImage) throws -> CGContext {
      guard
        let context = CGContext(
          data: nil, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: stride, space: space,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue)
      else { throw Problem(String(localized: "Не удалось подготовить изображение.")) }
      context.clear(CGRect(x: 0, y: 0, width: width, height: height))
      let image = picture.image
      context.draw(
        image, in: CGRect(x: 0, y: height - image.height, width: image.width, height: image.height))
      return context
    }
    let a = try render(old)
    let b = try render(new)
    defer { withExtendedLifetime(b) {} }
    guard let lhs = a.data?.assumingMemoryBound(to: UInt8.self),
      let rhs = b.data?.assumingMemoryBound(to: UInt8.self)
    else { throw Problem(String(localized: "Не удалось сравнить изображения.")) }
    var changed = 0
    // Compare all four premultiplied components in a common color space. Reuse
    // the first bitmap for the highlight mask to avoid allocating a third buffer.
    for y in 0..<height {
      if y.isMultiple(of: 32) { try Task.checkCancellation() }
      for x in 0..<width {
        let i = y * stride + x * 4
        let inOld = y < old.image.height && x < old.image.width
        let inNew = y < new.image.height && x < new.image.width
        if inOld != inNew || lhs[i] != rhs[i] || lhs[i + 1] != rhs[i + 1]
          || lhs[i + 2] != rhs[i + 2] || lhs[i + 3] != rhs[i + 3]
        {
          changed += 1
          lhs[i] = 255
          lhs[i + 1] = 55
          lhs[i + 2] = 121
          lhs[i + 3] = 255
        } else {
          lhs[i] = 0
          lhs[i + 1] = 0
          lhs[i + 2] = 0
          lhs[i + 3] = 0
        }
      }
    }
    guard let image = a.makeImage() else { throw Problem(String(localized: "Не удалось подсветить различия на изображении.")) }
    return Difference(layer: image, changed: changed, total: width * height)
  }
}

// Serializing the relatively large bitmap allocations also bounds peak memory on quick file switches.
public actor ImageReader {
  public static let shared = ImageReader()
  public func decode(_ preview: Preview) throws -> PicturePair {
    try Task.checkCancellation()
    return try PicturePair(before: preview.oldImage, after: preview.newImage)
  }
  public func changes(_ pair: PicturePair) throws -> PicturePair.Difference {
    try Task.checkCancellation()
    return try pair.difference()
  }
}
