# Release notes

## 0.1.0 Beta

The first public beta of Diffside for macOS.

- Review a branch, a single commit or local changes in a unified or split view. Mark files as reviewed and return to the same place in each tab.
- Discuss specific lines, ranges and images with a coding agent over MCP. Save private drafts, publish threads and compare fixes with the original code.
- Compare images side by side, highlight changed pixels or use a swipe divider. Pin a comment to a point or rectangle.
- Use the English or Russian interface. Follow your Xcode theme and font or choose your own.

### Before installing

You need macOS 15 or later and current Apple Command Line Tools. The [Homebrew cask](README.md#install) builds locally. Quit Diffside before upgrading and restart MCP clients afterwards. The app uses a local ad hoc signature, so macOS may ask for permissions again after an update.

### Beta limitations

Diffside reads local Git refs. Fetch remote updates with your Git client. A connected client can access published threads from any of your projects. See [Privacy](PRIVACY.md). Live updates require a running client that watches for new comments.
