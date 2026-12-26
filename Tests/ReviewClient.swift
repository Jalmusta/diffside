import DiffsideCore
import Foundation

// Launch the same framed stdio helper that ships inside the app, on an isolated database.
struct ReviewClient {
  let executable: URL
  let database: URL
  var clientInfo: [String: String]? = nil

  static func environment(database: URL) -> [String: String] {
    var values = ["DIFFSIDE_TEST_DB": database.path]
    // Preserve Xcode's coverage output location without passing the user's environment to MCP.
    values["LLVM_PROFILE_FILE"] = ProcessInfo.processInfo.environment["LLVM_PROFILE_FILE"]
    return values
  }

  func call(_ name: String, _ arguments: [String: Any], expectError: Bool = false) throws
    -> [String: Any]
  {
    typealias JSON = [String: Any]
    let process = Process()
    process.executableURL = executable
    process.environment = ReviewClient.environment(database: database)
    let input = Pipe()
    let output = Pipe()
    process.standardInput = input
    process.standardOutput = output
    try process.run()
    var initialization: JSON = ["protocolVersion": "2025-11-25"]
    initialization["clientInfo"] = clientInfo
    let requests: [JSON] = [
      [
        "jsonrpc": "2.0", "id": 1, "method": "initialize",
        "params": initialization,
      ],
      ["jsonrpc": "2.0", "method": "notifications/initialized"],
      ["jsonrpc": "2.0", "id": "methods", "method": "tools/list"],
      [
        "jsonrpc": "2.0", "id": 3, "method": "tools/call",
        "params": ["name": name, "arguments": arguments] as JSON,
      ],
    ]
    for request in requests {
      var data = try JSONSerialization.data(withJSONObject: request)
      data.append(10)
      input.fileHandleForWriting.write(data)
    }
    input.fileHandleForWriting.closeFile()
    let replies = output.fileHandleForReading.readDataToEndOfFile().split(separator: 10)
    process.waitUntilExit()
    guard process.terminationStatus == 0, replies.count == 3,
      let initMessage = try JSONSerialization.jsonObject(with: Data(replies[0])) as? JSON,
      let initResult = initMessage["result"] as? JSON,
      initResult["protocolVersion"] as? String == "2025-11-25",
      let list = try JSONSerialization.jsonObject(with: Data(replies[1])) as? JSON,
      list["id"] as? String == "methods", let catalog = list["result"] as? JSON,
      let tools = catalog["tools"] as? [JSON],
      Set(tools.compactMap { $0["name"] as? String }) == [
        "list_threads", "list_reviews", "get_review", "reply", "create_thread", "open_diff", "watch_threads",
      ],
      tools.allSatisfy({ tool in
        let schema = tool["inputSchema"] as! JSON
        let properties = schema["properties"] as! JSON
        let writes = ["create_thread", "reply"].contains(tool["name"] as! String)
        return (properties["agent_name"] != nil) == writes
          && !(schema["required"] as! [String]).contains("agent_name")
      }),
      let last = try JSONSerialization.jsonObject(with: Data(replies[2])) as? JSON,
      let result = last["result"] as? JSON, let content = result["content"] as? [JSON],
      let body = content.first?["text"] as? String
    else { throw Problem("Invalid MCP response.") }
    guard result["isError"] as? Bool == expectError else {
      throw Problem("Unexpected MCP result: " + body)
    }
    if expectError { return [:] }
    return try JSONSerialization.jsonObject(with: Data(body.utf8)) as! JSON
  }
}
