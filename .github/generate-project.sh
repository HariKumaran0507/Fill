# Pinned download: Homebrew no longer supports Intel Macs (docs/issues.md, 5).
set -euo pipefail
version=2.49.1
checksum=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b
archive="$RUNNER_TEMP/xcodegen.zip"
curl -fsSL --retry 3 --max-time 120 -o "$archive" \
  "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip"
echo "$checksum  $archive" | shasum -a 256 -c -
unzip -q "$archive" -d "$RUNNER_TEMP"
"$RUNNER_TEMP/xcodegen/bin/xcodegen" generate
