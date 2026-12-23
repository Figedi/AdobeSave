#!/bin/bash
set -euo pipefail

repo=Figedi/AdobeSave
account=local.figedi.AdobeSave
tools=build/vendor/Sparkle/bin
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
dir="build/releases/$version"
dmg="$dir/AdobeSave-$version.dmg"
feed="$dir/appcast.xml"
url="https://github.com/$repo/releases/download/v$version/"

if [[ "$("$tools/generate_keys" --account "$account" -p)" != "$(plutil -extract SUPublicEDKey raw Info.plist)" ]]; then
    echo "Missing or mismatched AdobeSave update key in Keychain" >&2
    exit 1
fi
if [[ "$1" == prepare ]]; then
    "$tools/generate_appcast" --account "$account" --maximum-deltas 0 --download-url-prefix "$url" "$dir"
fi
"$tools/sign_update" --account "$account" --verify "$feed"
field() { xmllint --xpath "string($1)" "$feed"; }
[[ "$(field '/rss/channel/*[local-name()="bundleIdentifier"]')" == "$account" ]]
[[ "$(field '/rss/channel/item[1]/*[local-name()="version"]')" == "$build" ]]
[[ "$(field '/rss/channel/item[1]/enclosure/@url')" == "$url$(basename "$dmg")" ]]
signature=$(field '/rss/channel/item[1]/enclosure/@*[local-name()="edSignature"]')
"$tools/sign_update" --account "$account" --verify "$dmg" "$signature"
echo "Verified signed feed and DMG for AdobeSave $version ($build)"
if [[ "$1" == publish ]]; then
    previous=$(gh api "repos/$repo/releases" --jq '[.[] | select(.draft == false and .prerelease == false)][0].tag_name // ""')
    if [[ -n "$previous" ]]; then
        last=$(gh release download "$previous" --repo "$repo" --pattern appcast.xml --output - |
            xmllint --xpath 'string(/rss/channel/item[1]/*[local-name()="version"])' -)
        if (( build <= last )); then
            echo "Increase CFBundleVersion above $last before publishing" >&2
            exit 1
        fi
    fi
    gh release create "v$version" "$dmg" "$feed" --repo "$repo" --latest --target "$(git rev-parse HEAD)" \
        --title "AdobeSave $version" --notes-file "${NOTES:-scripts/release-notes.md}"
fi
