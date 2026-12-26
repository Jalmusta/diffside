#!/bin/bash
# Render the tap entry from the final, stapled archive's version and SHA-256.
set -euo pipefail
version=${1:-}
checksum=${2:-}
if [[ $# != 2 || ! "$version" =~ ^[0-9]+(\.[0-9]+){1,2}(-beta)?$ || ! "$checksum" =~ ^[0-9a-f]{64}$ ]]; then
    echo "Usage: $0 VERSION SHA256" >&2
    exit 2
fi
cat <<RUBY
cask "diffside" do
  version "$version"
  sha256 "$checksum"

  url "https://github.com/denis-egaluev/diffside/releases/download/v#{version}/Diffside-#{version}.zip"
  name "Diffside"
  desc "Local Git review tool with inline conversations for coding agents"
  homepage "https://github.com/denis-egaluev/diffside"

  depends_on macos: :sequoia

  app "Diffside.app"

  uninstall quit: "local.diffside.mac"
end
RUBY
