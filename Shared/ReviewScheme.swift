import DiffsideCore

// The app and its embedded helper must agree. Test bundles never handle production URLs.
extension ReviewTarget {
  #if UI_TEST
    static let scheme = "diffside-test"
    static let helperName = "diffside-test-mcp"
  #else
    static let scheme = "diffside"
    static let helperName = "diffside-mcp"
  #endif
}
