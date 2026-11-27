#!/bin/bash
# Batmon installer: downloads the latest release, verifies its SHA-256 and installs Batmon.app.
#
#   curl -fsSL https://raw.githubusercontent.com/loll31/batmon/main/install.sh | bash
#
# Batmon is ad-hoc signed, not notarized. A browser download is quarantined and Gatekeeper blocks
# it; a curl download is not quarantined, so the app installed by this script opens normally.
#
# Options (environment variables):
#   BATMON_VERSION=0.2.0       install this version instead of the latest release
#   BATMON_DEST=~/Applications install into this folder instead of /Applications
#   BATMON_NO_OPEN=1           do not launch Batmon after installing

# Everything is inside main(), called on the last line, so a partial download never runs.
main() {
    set -euo pipefail

    local repo="loll31/batmon"
    local dest="${BATMON_DEST:-/Applications}"
    local app="$dest/Batmon.app"

    say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
    die() { printf '\033[31mError:\033[0m %s\n' "$*" >&2; exit 1; }

    [ "$(uname -s)" = "Darwin" ] || die "Batmon runs on macOS only."
    [ "$(uname -m)" = "arm64" ] || die "This build is for Apple Silicon Macs only."
    local major
    major="$(sw_vers -productVersion | cut -d. -f1)"
    [ "$major" -ge 13 ] || die "Batmon needs macOS 13 or later (this Mac runs $(sw_vers -productVersion))."

    local version="${BATMON_VERSION:-}"
    if [ -z "$version" ]; then
        say "Looking up the latest release"
        version="$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" |
            sed -n 's/.*"tag_name": *"v\{0,1\}\([^"]*\)".*/\1/p' | head -n 1)"
        [ -n "$version" ] || die "Could not find the latest release of $repo."
    fi
    version="${version#v}"

    local zip="Batmon-$version-macos-arm64.zip"
    local url="https://github.com/$repo/releases/download/v$version"
    # Global, not local: the EXIT trap runs after main() has returned.
    BATMON_TMP="$(mktemp -d)"
    trap 'rm -rf "${BATMON_TMP:-}"' EXIT
    local tmp="$BATMON_TMP"

    say "Downloading Batmon $version"
    curl -fL --progress-bar -o "$tmp/$zip" "$url/$zip" || die "Download failed: $url/$zip"
    curl -fsSL -o "$tmp/$zip.sha256" "$url/$zip.sha256" || die "Could not download the checksum."

    say "Verifying the checksum"
    (cd "$tmp" && shasum -a 256 -c "$zip.sha256" >/dev/null) || die "Checksum mismatch: the download is corrupt."

    ditto -x -k "$tmp/$zip" "$tmp/unzipped"
    [ -d "$tmp/unzipped/Batmon.app" ] || die "The archive does not contain Batmon.app."

    # Quit a running copy of the app being replaced (not other copies, e.g. a development build).
    if pgrep -f "$app/Contents/MacOS/batmon" >/dev/null; then
        say "Quitting the running Batmon"
        pkill -f "$app/Contents/MacOS/batmon" || true
        sleep 1
    fi

    # /Applications is writable for admin users; fall back to sudo otherwise.
    local sudo=""
    mkdir -p "$dest" 2>/dev/null || true
    if [ ! -w "$dest" ] || { [ -e "$app" ] && [ ! -w "$app" ]; }; then
        say "Administrator password needed to write to $dest"
        sudo="sudo"
    fi

    say "Installing to $app"
    $sudo rm -rf "$app"
    $sudo ditto "$tmp/unzipped/Batmon.app" "$app"
    # curl does not quarantine, but clear the flag in case the archive was fetched another way.
    $sudo xattr -dr com.apple.quarantine "$app" 2>/dev/null || true

    say "Batmon $version installed."
    echo "    On first launch, allow Bluetooth when asked, and enable Batmon in"
    echo "    System Settings > Privacy & Security > Input Monitoring for HID devices."

    if [ -z "${BATMON_NO_OPEN:-}" ]; then
        open "$app"
    fi
}

main "$@"
