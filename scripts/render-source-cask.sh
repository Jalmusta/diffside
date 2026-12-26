#!/bin/bash
# Render the third-party source cask from the exact archive attached to the release.
set -euo pipefail
version=${1:-}
checksum=${2:-}
if [[ $# != 2 || ! "$version" =~ ^[0-9]+(\.[0-9]+){1,2}(-beta)?$ || ! "$checksum" =~ ^[0-9a-f]{64}$ ]]; then
    echo "Usage: $0 VERSION SHA256" >&2
    exit 2
fi
# open_diff locates the app via argv[0]. A PATH lookup alone may supply only the command name.
cat <<RUBY
cask "diffside" do
  version "$version"
  sha256 "$checksum"

  url "https://github.com/denis-egaluev/diffside/releases/download/v#{version}/Diffside-#{version}-source.zip"
  name "Diffside"
  desc "Review local Git changes and discuss them with coding agents"
  homepage "https://github.com/denis-egaluev/diffside"

  depends_on macos: :sequoia

  app "Diffside.app"
  command_wrapper "diffside-mcp", executable: "#{appdir}/Diffside.app/Contents/MacOS/diffside-mcp"
  command_wrapper "diffside",
                  executable: "/bin/bash",
                  args:       ["#{staged_path}/Diffside-#{version}/scripts/homebrew-launcher.sh"],
                  env:        { DIFFSIDE_HOMEBREW_APP: "#{appdir}/Diffside.app" }

  preflight_steps do
    run "/bin/bash", args: ["{{staged_path}}/Diffside-{{version}}/scripts/build-with-clt.sh", "{{temp}}/build"]
    move "build/Diffside.app", "Diffside.app", source_base: :temp, target_base: :staged_path
  end

  caveats <<~EOS
    Diffside builds locally using Apple's Command Line Tools.
    Open Diffside in Applications or use diffside . to review the current repository.
    Quit Diffside before upgrading and restart connected MCP clients afterwards.
  EOS
end
RUBY
