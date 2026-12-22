#!/usr/bin/env bash
set -euo pipefail

case "$1" in
    verify|package) ;;
    *) echo 'Usage: install-ci-tools.sh verify|package' >&2; exit 2 ;;
esac

# 保留官方包内 bin 和 share 的相对位置，供 XcodeGen 查找 SettingPresets。
tools=$(mktemp -d "$RUNNER_TEMP/novel-tools.XXXXXX")
cd "$tools"

fetch_zip() {
    local archive="$1" url="$2" checksum="$3"
    curl --fail --silent --show-error --location --retry 2 --max-time 120 "$url" -o "$archive"
    printf '%s  %s\n' "$checksum" "$archive" | shasum -a 256 -c -
}

fetch_zip xcodegen.zip \
    https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip \
    85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b
unzip -q xcodegen.zip
test -f xcodegen/share/xcodegen/SettingPresets/Platforms/iOS.yml
chmod +x xcodegen/bin/xcodegen
xcodegen/bin/xcodegen --version
echo "$tools/xcodegen/bin" >> "$GITHUB_PATH"

if [[ "$1" == verify ]]; then
    fetch_zip swiftformat.zip \
        https://github.com/nicklockwood/SwiftFormat/releases/download/0.63.0/swiftformat.zip \
        28c7802e11fa5ae113d903066439c6bb1be20a8ac1ad9709c42616a7e273fb0f
    fetch_zip swiftlint.zip \
        https://github.com/realm/SwiftLint/releases/download/0.65.1/portable_swiftlint.zip \
        c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0
    unzip -q swiftformat.zip swiftformat -d bin
    unzip -q swiftlint.zip swiftlint -d bin
    chmod +x bin/swiftformat bin/swiftlint
    bin/swiftformat --version
    bin/swiftlint version
    echo "$tools/bin" >> "$GITHUB_PATH"
fi
