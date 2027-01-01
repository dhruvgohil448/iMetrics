#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
case "${1:-}" in
  internal) flags=(-xcconfig Config/InternalQA.xcconfig) ;;
  release) flags=() ;;
  *) echo 'Usage: Tools/archive.sh internal|release [--unsigned]' >&2; exit 2 ;;
esac
case "${2:-}" in
  --unsigned) flags+=(CODE_SIGNING_ALLOWED=NO) ;;
  "") ;;
  *) exit 2 ;;
esac
out=$(mktemp -d "${TMPDIR:-/tmp}/iMetrics-$1.XXXXXXXX")
echo "Output $out"
archive="$out/iMetrics.xcarchive"
xcodebuild -scheme iMetrics -configuration Release -destination generic/platform=iOS \
  -archivePath "$archive" -derivedDataPath "$out/Build" ${flags[@]+"${flags[@]}"} archive
app="$archive/Products/Applications/iMetrics.app"
python3 Tools/check_bundle.py "$1" "$app" "${2:-}"
if [[ "$1" = internal && -z "${2:-}" ]]; then
  xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/internal" \
    -exportOptionsPlist Config/InternalExport.plist
fi
