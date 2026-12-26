import AppKit
import CoreText
import SwiftUI

// Keep the glyphs, image mask and text on the same clock, including on slow frames.
struct WelcomeFrame {
  static let revealStart = 3.82
  static let solid = 5.08
  static let greetingStart = 5.39
  static let duration = 6.48
  let time: Double
  let size: CGSize

  private func unit(_ start: Double, _ end: Double) -> Double {
    min(1, max(0, (time - start) / (end - start)))
  }

  // Zero velocity at both ends. Use for opacity and gentle changes in direction.
  static func ease(_ fraction: Double) -> Double {
    let x = min(1, max(0, fraction))
    return x * x * (3 - 2 * x)
  }

  func phase(_ start: Double, _ end: Double) -> Double {
    Self.ease((time - start) / (end - start))
  }

  // Peak speed at 40% of the flight, with a longer, softer approach to the target.
  func flight(_ start: Double, _ end: Double) -> Double {
    let x = unit(start, end)
    let tail = 1 - x
    return 1 - tail * tail * tail * tail * (1 + 4 * x + 10 * x * x)
  }

  func illumination(distance: Double, lane: Double, seed: Double) -> Double {
    let delay = 0.82 * distance + 0.32 * lane + 0.10 * seed
    return phase(delay, delay + 0.78)
  }

  var compact: Double { min(1, size.height / 680) }
  var unfurl: Double { phase(0.04, 1.94) }
  var reveal: Double {
    // Limit acceleration in the middle, where the diagonal travels over the white bars.
    let x = unit(Self.revealStart, Self.solid)
    return x + 0.32 * x * (1 - x) * (2 * x - 1)
  }
  var sweep: Double { reveal * 1.12 - 0.06 }
  var shadow: Double { phase(Self.solid, 5.58) }
  var echoes: Double { phase(5.27, 5.84) }

  // Keep the ASCII icon large through the white bars. Only then let it settle above the title.
  var side: Double {
    let large = min(482, size.height * 0.68)
    let small = 184 * compact
    let inhale = 0.035 * large * phase(3.21, 4.42)
    let shrink = flight(4.62, 5.64)
    let rebound = phase(5.24, 5.51) * (1 - flight(5.51, 5.92))
    return (large + inhale) * (1 - shrink) + small * (shrink - 0.05 * rebound)
  }
  var center: CGPoint {
    let lift = 99 * flight(4.82, 5.73) - 5 * phase(5.44, 5.96)
    return CGPoint(x: size.width / 2, y: size.height / 2 - lift * compact)
  }
}

// Move each column along one continuous curve. Its rows keep the same vertical
// order all the way to the icon, even when the two waves cross each other.
struct WelcomeWave {
  let phase: Double
  let growth: Double
  let flow: Double

  init(_ frame: WelcomeFrame) {
    phase = -0.75 + 4.12 * frame.phase(0.13, 2.67) + 1.10 * frame.phase(1.97, 3.47)
    growth = 0.10 + 0.90 * frame.unfurl
    flow = frame.time * 1.22
  }

  func sample(_ x: Double, lane: Double, strand: Double) -> (y: Double, depth: Double) {
    let swell = sin(2.6 * x - flow + 0.60 * strand)
    let angle = 3.85 * x + phase + 0.28 * swell + 0.12 * strand
    let depth = strand * cos(angle)
    let crest = strand * sin(angle) * (0.91 + 0.10 * swell)
    let width = 0.50 + 0.09 * depth + 0.055 * sin(4.2 * x - flow)
    let drift = 0.12 * sin(5.1 * x - flow + 0.35 * strand)
    return ((crest + drift + lane * width) * growth, depth)
  }
}

struct WelcomeArt {
  // Sample the very image that will replace the text, including its transparency and bevel.
  @MainActor static let shared = WelcomeArt(icon: NSApp.applicationIconImage)
  let icon: Image
  private let points: [Point]
  private let face: CTFont
  private let alphabet: [CGGlyph]
  private let symbols = Array("+*=:+#%+/*@".unicodeScalars)
  private let punctuation = Array("/><=:".unicodeScalars)

  private struct Point {
    let x, y: Double
    let lane: Double
    let strand: Double
    let offset: Double
    let seed: Int
    let tone: Int
  }

  @MainActor private init(icon image: NSImage) {
    icon = Image(nsImage: image)
    let face = CTFontCreateWithName("Menlo-Bold" as CFString, 13, nil)
    self.face = face
    let characters = (32...126).map { UniChar($0) }
    var glyphs = [CGGlyph](repeating: 0, count: characters.count)
    CTFontGetGlyphsForCharacters(face, characters, &glyphs, characters.count)
    alphabet = glyphs

    var rect = CGRect(x: 0, y: 0, width: 512, height: 512)
    let bitmap = image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
      .map { NSBitmapImageRep(cgImage: $0) }
    var samples = [Point]()
    let columns = 60
    let rows = 40
    for j in 0..<rows {
      for i in 0..<columns {
        let u = (Double(i) + 0.5) / Double(columns)
        let v = (Double(j) + 0.5) / Double(rows)
        guard let bitmap,
          let ink = bitmap.colorAt(
            x: Int(u * Double(bitmap.pixelsWide)), y: Int(v * Double(bitmap.pixelsHigh))),
          ink.alphaComponent > 0.6
        else { continue }
        let tone = ink.redComponent > 0.82 ? 8 : max(0, min(7, Int(ink.greenComponent * 8)))
        let hash = (i * 197 + j * 157 + i * j * 97) % 991
        samples.append(
          Point(
            x: u - 0.5, y: 0.5 - v,
            lane: (4.5 - Double(j / 4)) / 3.5,
            strand: j.isMultiple(of: 2) ? 1 : -1,
            offset: (j / 2).isMultiple(of: 2) ? -0.25 : 0.25, seed: hash, tone: tone))
      }
    }
    points = samples
  }

  private func glyph(_ ascii: Unicode.Scalar) -> CGGlyph { alphabet[Int(ascii.value) - 32] }

  // Draw each group in one Core Text call instead of laying out a view per character.
  private struct Run {
    var glyphs = [CGGlyph]()
    var positions = [CGPoint]()
    mutating func add(_ glyph: CGGlyph, _ x: Double, _ y: Double) {
      glyphs.append(glyph)
      positions.append(CGPoint(x: x, y: y))
    }
    func draw(_ cg: CGContext, _ font: CTFont, _ r: Double, _ g: Double, _ b: Double, _ a: Double) {
      guard !glyphs.isEmpty && a > 0 else { return }
      cg.setFillColor(red: r, green: g, blue: b, alpha: a)
      CTFontDrawGlyphs(font, glyphs, positions, glyphs.count, cg)
    }
  }

  func draw(_ cg: CGContext, frame f: WelcomeFrame) {
    cg.translateBy(x: f.center.x, y: f.center.y)
    cg.scaleBy(x: 1, y: -1)
    cg.textMatrix = .identity
    guard f.time > 0 else { return }
    if f.echoes > 0 { drawEchoes(cg, frame: f) }
    guard f.reveal < 1 else { return }

    let side = f.side
    let size = min(15, side / (32.5 + 6.5 * f.phase(2.44, 3.30)))
    let font = CTFontCreateCopyWithAttributes(face, size, nil, nil)
    let amplitude = min(f.size.height * 0.18, f.size.width * 0.116, 172)
    let ribbon = WelcomeWave(f)
    let span = min(1020, f.size.width * 0.55) * (0.65 + 0.35 * f.unfurl)
    let exposure = f.phase(0, 0.58)
    let sweep = f.sweep
    let shades = 20
    var plus = [Run](repeating: Run(), count: shades + 1)
    var minus = plus
    let blends = 12
    var ink = [Run](repeating: Run(), count: 9 * (blends + 1))
    var glints = [Run](repeating: Run(), count: 9)

    for p in points {
      let x = (p.x + p.offset / 60) * 2.5
      let seed = Double(p.seed) / 991
      let lit = f.illumination(distance: abs(x), lane: abs(p.lane), seed: seed)
      guard lit > 0 else { continue }
      // Neighbouring rows travel together. Delay the tips slightly without
      // letting individual symbols jump ahead of the rest of the ribbon.
      let launch = 1.90 + 0.24 * x * x + 0.04 * x * p.strand
      let travel = f.flight(launch, launch + 1.36)
      let loose = 1 - travel
      let arc = sin(travel * .pi)
      let wave = ribbon.sample(x, lane: p.lane, strand: p.strand)
      let px =
        x * span * loose + p.x * side * travel
        + arc * p.strand * amplitude * 0.16 - size * 0.30
      let py =
        amplitude * wave.y * loose + p.y * side * travel
        + arc * amplitude * (0.48 * x + 0.13 * p.strand) - size * 0.36

      let arrival = f.phase(launch + 0.52, launch + 1.09)
      if arrival < 1 {
        let depthLight = 0.75 + wave.depth * 0.23 - abs(p.lane) * 0.32 + seed * 0.22
        let edges = min(1, (1.07 - abs(x)) * 3.7)
        let brightness = min(1, depthLight * edges * lit + arc * 0.18)
        let level = max(0, Int((brightness * (1 - arrival) * Double(shades)).rounded()))
        if level > 0 {
          let phase = p.seed % 12
          let code: Unicode.Scalar
          if abs(p.lane) > 0.8 && phase < 8 {
            code = phase.isMultiple(of: 2) ? "." : ":"
          } else if phase < 7 {
            code = p.strand > 0 ? "+" : "-"
          } else {
            code = punctuation[phase - 7]
          }
          if p.strand > 0 {
            plus[level].add(glyph(code), px, py)
          } else {
            minus[level].add(glyph(code), px, py)
          }
        }
      }
      if arrival > 0 {
        let code: Unicode.Scalar =
          p.tone == 8
          ? (p.seed.isMultiple(of: 4) ? "#" : "=")
          : symbols[p.seed % symbols.count]
        let character = glyph(code)
        // Retire each glyph just behind the diagonal reveal, including its overhanging edges.
        let distance = 0.5 + 0.5 * (p.x + p.y) - sweep
        let remaining = min(1, max(0, (distance + 0.12) / 0.16))
        let blend = Int((arrival * remaining * Double(blends)).rounded())
        if blend > 0 { ink[blend * 9 + p.tone].add(character, px, py) }
        let edge = abs(distance)
        if edge < 0.12 {
          let strength = Int((1 - edge / 0.12) * 8)
          glints[strength].add(character, px, py)
        }
      }
    }

    for i in 1...shades {
      let k = Double(i) / Double(shades)
      plus[i].draw(cg, font, 0.17 + 0.37 * k, 0.96, 0.72 + 0.13 * k, k * exposure)
      minus[i].draw(cg, font, 1, 0.31 + 0.28 * k, 0.37 + 0.18 * k, min(1, k * 1.13) * exposure)
    }
    for blend in 1...blends {
      let alpha = Double(blend) / Double(blends)
      for i in 0...7 {
        let k = Double(i) / 8
        ink[blend * 9 + i].draw(cg, font, 0.035 + 0.22 * k, 0.35 + 0.78 * k, 0.38 + 0.64 * k, alpha)
      }
      ink[blend * 9 + 8].draw(cg, font, 1, 1, 1, alpha)
    }
    for i in 1...8 {
      glints[i].draw(cg, font, 0.83, 1, 0.99, Double(i) / 8)
    }
  }

  // The completed icon sends a soft pulse back out along both sides of the window.
  private func drawEchoes(_ cg: CGContext, frame f: WelcomeFrame) {
    let extent = min(f.size.width / 2, 1140)
    guard extent > 0 else { return }
    let height = min(118, f.size.height * 0.14)
    var plus = [Run](repeating: Run(), count: 17)
    var minus = plus
    let expansion = f.phase(5.39, 6.45)
    for i in 0...Int(extent / 10) {
      let x = Double(i) * 10
      let u = x / extent
      let edge = min(1, max(0, (x - 86) / 155)) * min(1, (1.08 - u) * 3.6)
      let age = f.phase(5.27 + 0.55 * u, 5.84 + 0.55 * u)
      let front = max(0, 1 - abs(u - expansion * 1.4) * 4)
      guard age > 0 && edge > 0 else { continue }
      for j in -8...8 {
        let v = Double(j) / 8
        let fan = height * (0.36 + 0.64 * age + 0.24 * front)
        let right = sin(6.6 * u + 0.83 * v + 1.2 * age + 0.37 * sin(7.7 * u - 1.8 * age))
        let left = sin(7.4 * u - 0.69 * v + 0.72 * age - 0.46 * cos(5.1 * u + 1.5 * age))
        let light = age * edge * (1 - abs(v)) * (0.68 + 0.29 * cos(4 * u + v) + front)
        let level = min(16, Int((light * 13).rounded()))
        if level < 1 { continue }
        let dot = (i * 37 + (j + 8) * 17) % 11 < 6 || level < 4
        plus[level].add(glyph(dot ? "." : "+"), x - 4, fan * (0.65 * right + 0.79 * v + 0.16))
        minus[level].add(glyph(dot ? "." : "-"), -x - 4, fan * (-0.56 * left + 0.67 * v + 0.05))
      }
    }
    for i in 1...16 {
      let alpha = Double(i) * 0.027 * f.echoes
      plus[i].draw(cg, face, 0.36, 0.94, 0.84, alpha)
      minus[i].draw(cg, face, 1, 0.54, 0.56, alpha * 1.1)
    }
  }
}
