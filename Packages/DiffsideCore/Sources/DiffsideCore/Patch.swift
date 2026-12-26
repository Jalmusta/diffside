import Foundation

public struct PatchLine: Sendable {
  public enum Kind: Sendable { case same, addition, deletion, hunk, note, blank }
  public let kind: Kind
  public let text: String
  public var old: Int?
  public var new: Int?
  public var edits = [NSRange]()
  public static let blank = PatchLine(kind: .blank, text: "")

  public init(kind: Kind, text: String, old: Int? = nil, new: Int? = nil) {
    self.kind = kind
    self.text = text
    self.old = old
    self.new = new
  }
}

public struct Patch: Sendable {
  public var rows = [[PatchLine]]()
  public var hunks = [Int]()
  public var maxNumber = 0

  public init(_ raw: String, split: Bool) {
    var before = 0
    var after = 0
    var active = false
    var minus = [PatchLine]()
    var plus = [PatchLine]()
    func flush() {
      if minus.isEmpty && plus.isEmpty { return }
      for i in 0..<min(minus.count, plus.count) {
        if Task.isCancelled { return }
        Self.mark(&minus[i], &plus[i])
      }
      if split {
        for i in 0..<max(minus.count, plus.count) {
          rows.append([i < minus.count ? minus[i] : .blank, i < plus.count ? plus[i] : .blank])
        }
      } else {
        for line in minus { rows.append([line]) }
        for line in plus { rows.append([line]) }
      }
      minus.removeAll(keepingCapacity: true)
      plus.removeAll(keepingCapacity: true)
    }
    func appendBoth(_ line: PatchLine) {
      rows.append(split ? [line, line] : [line])
    }
    for var line in raw.components(separatedBy: "\n") {
      if Task.isCancelled { return }
      if line.hasSuffix("\r") { line.removeLast() }
      if line.hasPrefix("diff --git ") {
        flush()
        active = false
      }
      if line.hasPrefix("@@ ") {
        let parts = line.split(separator: " ", maxSplits: 3)
        guard parts.count >= 4, let start = Int(parts[1].dropFirst().prefix(while: \.isNumber)),
          let end = Int(parts[2].dropFirst().prefix(while: \.isNumber))
        else { continue }
        flush()
        before = start
        after = end
        active = true
        hunks.append(rows.count)
        appendBoth(PatchLine(kind: .hunk, text: line))
        continue
      }
      guard active, let sign = line.first else { continue }
      let text = String(line.dropFirst())
      switch sign {
      case "-":
        minus.append(PatchLine(kind: .deletion, text: text, old: before))
        before += 1
      case "+":
        plus.append(PatchLine(kind: .addition, text: text, new: after))
        after += 1
      case " ":
        flush()
        appendBoth(PatchLine(kind: .same, text: text, old: before, new: after))
        before += 1
        after += 1
      case "\\":
        flush()
        appendBoth(PatchLine(kind: .note, text: String(localized: "↵ В конце файла нет перевода строки")))
      default: break
      }
      maxNumber = max(maxNumber, before - 1, after - 1)
    }
    flush()
  }

  private static let token = try! NSRegularExpression(pattern: #"[\p{L}\p{N}_]+|\s+|."#)
  private static func mark(_ a: inout PatchLine, _ b: inout PatchLine) {
    guard a.text.utf8.count + b.text.utf8.count < 3000 else { return }
    let x = a.text as NSString
    let y = b.text as NSString
    let l = token.matches(in: a.text, range: NSRange(location: 0, length: x.length)).map(\.range)
    let r = token.matches(in: b.text, range: NSRange(location: 0, length: y.length)).map(\.range)
    let m = l.count
    let n = r.count
    guard m > 0, n > 0, m * n <= 12000 else { return }
    let left = l.map(x.substring(with:))
    let right = r.map(y.substring(with:))
    var scores = [Int](repeating: 0, count: (m + 1) * (n + 1))
    let width = n + 1
    for i in (0..<m).reversed() {
      for j in (0..<n).reversed() {
        let k = i * width + j
        scores[k] =
          left[i] == right[j] ? 1 + scores[k + width + 1] : max(scores[k + width], scores[k + 1])
      }
    }
    guard scores[0] * 4 >= min(m, n) else { return }
    var i = 0
    var j = 0
    while i < m || j < n {
      let k = i * width + j
      if i < m && j < n && left[i] == right[j] {
        i += 1
        j += 1
      } else if j == n || (i < m && scores[k + width] >= scores[k + 1]) {
        a.edits.append(l[i])
        i += 1
      } else {
        b.edits.append(r[j])
        j += 1
      }
    }
  }
}
