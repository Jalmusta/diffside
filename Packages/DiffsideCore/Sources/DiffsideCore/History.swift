import Foundation

public struct Preferences: Codable, Sendable {
  public var recent = [String]()
  public var bases = [String: String]()
  public var seen = [String]()
  public var seenAt: [Date]?
  public var recentAt: [String: Date]?
  public var split = false
  public var wrap = true
  public var tree = true
  public var size = 13
  public var context = 3

  public init() {}
}

extension Preferences {
  public static let historyLifetime: TimeInterval = 90 * 86_400

  // Older builds stored an ordered array without dates. Give each existing mark a full lifetime.
  public mutating func cleanHistory(now: Date, revisited: Set<String> = []) {
    let cutoff = now.addingTimeInterval(-Self.historyLifetime)
    let dates = seenAt ?? []
    var marks: [(String, Date)] = []
    for (i, key) in seen.enumerated() {
      let date = dates.indices.contains(i) ? dates[i] : now
      if revisited.contains(key) || date > cutoff {
        marks.append((key, revisited.contains(key) ? now : date))
      }
    }
    let kept = marks.suffix(1500)
    seen = kept.map { $0.0 }
    seenAt = kept.map { $0.1 }
    var paths = recentAt ?? [:]
    for path in Set(recent).union(bases.keys) where paths[path] == nil { paths[path] = now }
    paths = paths.filter { $0.value > cutoff }
    recent = Array(recent.filter { paths[$0] != nil }.prefix(12))
    bases = bases.filter { paths[$0.key] != nil }
    recentAt = paths.filter { recent.contains($0.key) || bases[$0.key] != nil }
  }

  public mutating func visit(_ path: String, now: Date = Date()) {
    recent = Array(([path] + recent.filter { $0 != path }).prefix(12))
    if recentAt == nil { recentAt = [:] }
    recentAt?[path] = now
  }

  public mutating func mark(_ key: String, viewed: Bool, now: Date = Date()) {
    if seenAt?.count != seen.count { cleanHistory(now: now) }
    if let i = seen.firstIndex(of: key) {
      seen.remove(at: i)
      seenAt?.remove(at: i)
    }
    if viewed {
      seen.append(key)
      seenAt?.append(now)
      if seen.count > 1500 {
        seen.removeFirst()
        seenAt?.removeFirst()
      }
    }
  }
}
