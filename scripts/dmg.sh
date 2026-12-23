#!/bin/bash
# Package an existing app; never rebuild or change its signature.
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 path/to/AdobeSave.app path/to/AdobeSave.dmg" >&2
    exit 2
fi
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
[[ -d "$app/Contents" ]] || { echo "App bundle not found: $app" >&2; exit 1; }
mkdir -p "$(dirname "$2")"
output=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
[[ ! -e "$output" ]] || { echo "Output already exists: $output" >&2; exit 1; }
script_dir=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/adobesave-dmg.XXXXXX")
mounted=false
cleanup() {
    if [[ "$mounted" == true ]]; then
        hdiutil detach "$work/volume" -quiet || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT
mkdir -p "$work/stage/.background" "$script_dir/../build/cache"
ditto "$app" "$work/stage/AdobeSave.app"
ln -s /Applications "$work/stage/Applications"
swift -module-cache-path "$script_dir/../build/cache" "$script_dir/dmg-background.swift" \
    "$work/stage/.background/install.png" "$app/Contents/Resources/AdobeSave.icns"
hdiutil create -srcfolder "$work/stage" -volname AdobeSave \
    -fs HFS+ -format UDRW "$work/writable.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$work/volume" "$work/writable.dmg"
mounted=true

# Generate Finder metadata directly, avoiding Apple Events and open windows.
python_lib="$script_dir/../build/dmg-python"
if [[ ! -f "$python_lib/.ready" ]]; then
    python3 -m pip install --target "$python_lib" --upgrade 'ds-store==1.3.4' 'mac-alias==2.2.4'
    touch "$python_lib/.ready"
fi
PYTHONPATH="$python_lib" python3 "$script_dir/dmg-layout.py" "$work/volume"

sync
hdiutil detach -quiet "$work/volume"
mounted=false
hdiutil convert -quiet "$work/writable.dmg" -format UDZO -imagekey zlib-level=9 -o "$work/installer.dmg"
hdiutil verify -quiet "$work/installer.dmg"
mv "$work/installer.dmg" "$output"
echo "Created $output"
