#!/usr/bin/env bash
# Usage: Tools/download.sh <url> <output-file>
#
# Downloads a direct file URL. Filemail share pages (filemail.com/d/<id>) are
# resolved to the file's direct link first, since fetching the page itself only
# returns HTML. Never prints the URL: Actions logs are public on public repos.
set -euo pipefail

url=$1
out=$2

if [[ "$url" =~ ^https://(www\.)?filemail\.com/d/([A-Za-z0-9]+)/?([?#].*)?$ ]]; then
  id=${BASH_REMATCH[2]}
  info=$(curl -fsS -H 'x-api-version: 2.0' -H 'source: WebApp' \
      "https://api.filemail.com/transfer/${id}?fprops=filename,downloadurl&fileslimit=-1") || {
    echo "::error::Filemail lookup failed (expired, deleted or password-protected transfer?)"; exit 1; }
  url=$(printf '%s' "$info" | python3 -c '
import json, sys
data = json.load(sys.stdin).get("data") or {}
files = data.get("files") or []
if data.get("isexpired") or data.get("blockdownloads") or len(files) != 1 or not files[0].get("downloadurl"):
    sys.exit("::error::Filemail transfer must be active, downloadable and contain exactly one file")
print(files[0]["downloadurl"])
')
  url=${url%$'\r'}
  echo "::add-mask::$url"
  echo "Resolved Filemail share link"
fi

curl -fsSL --retry 3 -o "$out" "$url" || {
  echo "::error::Download failed (check that the link is still valid)"; exit 1; }
