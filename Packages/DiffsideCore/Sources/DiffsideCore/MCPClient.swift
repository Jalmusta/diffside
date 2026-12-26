import Foundation

public struct MCPActivity: Codable, Equatable, Sendable {
  public static let serverVersion = "1.7"
  public let version: String
  public let date: Date

  private static func file(_ client: MCPClient?, database: URL) -> URL {
    database.deletingLastPathComponent().appendingPathComponent("Activity", isDirectory: true)
      .appendingPathComponent((client?.rawValue ?? "Other") + ".json")
  }

  public static func record(_ client: String?, database: URL) throws {
    let path = file(client.flatMap(MCPClient.identify), database: database)
    try FileManager.default.createDirectory(
      at: path.deletingLastPathComponent(),
      withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let item = MCPActivity(version: serverVersion, date: Date())
    try JSONEncoder().encode(item).write(to: path, options: .atomic)
  }

  public static func last(_ client: MCPClient?, database: URL) -> MCPActivity? {
    guard let data = try? Data(contentsOf: file(client, database: database)) else { return nil }
    return try? JSONDecoder().decode(MCPActivity.self, from: data)
  }
}

public enum MCPClient: String, CaseIterable, Identifiable, Sendable {
  case codex = "Codex"
  case claudeCode = "Claude Code"
  case desktop = "Claude Desktop"
  case cursor = "Cursor"
  case code = "Visual Studio Code"
  case insiders = "VS Code Insiders"
  case copilot = "GitHub Copilot CLI"
  case warp = "Warp"
  case gemini = "Gemini CLI"

  public var id: String { rawValue }
  public var bundleID: String? {
    switch self {
    case .codex: "com.openai.codex"
    case .desktop: "com.anthropic.claudefordesktop"
    case .cursor: "com.todesktop.230313mzl4w4u92"
    case .code: "com.microsoft.VSCode"
    case .insiders: "com.microsoft.VSCodeInsiders"
    case .warp: "dev.warp.Warp-Stable"
    default: nil
    }
  }

  public var executable: String? {
    switch self {
    case .codex: "codex"
    case .claudeCode: "claude"
    case .copilot: "copilot"
    case .gemini: "gemini"
    default: nil
    }
  }

  // Match known clients by their reported identifiers. Only these cases can select a local app icon.
  public static func identify(_ label: String) -> Self? {
    let key = label.lowercased().filter { $0.isLetter || $0.isNumber }
    switch key {
    case "codex", "codexcli", "codexclirs", "codexmcpclient", "codexappserver",
      "codexdesktop", "openaicodex", "codexvscode", "codexexec":
      return .codex
    case "claudecode", "claudecodecli", "claudecli", "claudecodemcpclient": return .claudeCode
    case "claudeai", "claudeaidesktop", "claudedesktop", "claudefordesktop": return .desktop
    case "cursor", "cursoragent", "cursorvscode", "cursoride", "cursormcpclient": return .cursor
    case "vscode", "visualstudiocode", "vscodecopilot": return .code
    case "vscodeinsiders", "visualstudiocodeinsiders": return .insiders
    case "copilotcli", "githubcopilotcli": return .copilot
    case "warp", "warpterminal", "warpmcpclient": return .warp
    case "geminicli", "googlegeminicli": return .gemini
    default: return nil
    }
  }

  // A single short label, never an arbitrary multiline string or a reviewer impersonation.
  public static func label(_ value: String?) -> String? {
    guard let value, value.utf8.count <= 256, value.unicodeScalars.count <= 48,
      value.rangeOfCharacter(from: .controlCharacters) == nil,
      value.rangeOfCharacter(from: .newlines) == nil
    else { return nil }
    let label = value.trimmingCharacters(in: .whitespaces)
    guard !label.isEmpty, !["вы", "you"].contains(label.lowercased()) else { return nil }
    return label
  }

  public static func displayName(name: String?, title: String?) -> String? {
    let name = label(name)
    let title = label(title)
    return (name.flatMap(identify) ?? title.flatMap(identify))?.rawValue ?? title ?? name
  }
}
