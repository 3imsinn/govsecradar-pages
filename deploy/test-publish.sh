#!/usr/bin/env bash
set -euo pipefail
script=$(realpath "$(dirname "$0")/publish.sh")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir -p site/api
echo first >site/index.html
echo '[]' >site/api/feed.json
publish() { tar -C site -czf - . | bash "$script" "$tmp/www"; }
publish
first=$(readlink www/current)
publish
[[ $(readlink www/current) == "$first" ]]
echo changed >site/index.html
publish & pid=$!
publish
wait "$pid"
second=$(readlink www/current)
[[ "$second" != "$first" && $(ls www/releases | wc -l) -eq 2 ]]
rm site/api/feed.json
if publish; then exit 1; fi
[[ $(readlink www/current) == "$second" && -f www/current/api/feed.json ]]
