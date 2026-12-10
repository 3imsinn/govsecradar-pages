#!/usr/bin/env bash
# The runner streams a trusted, previously validated website archive on stdin.
set -euo pipefail
umask 022
root=${1:-/srv/www/govsecradar}
mkdir -p "$root/releases"
cd "$root"
exec 9>.publish.lock
flock -x 9

work=$(mktemp -d .publish.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/site"
tar --no-same-owner --no-same-permissions -xzf - -C "$work/site"
test -s "$work/site/index.html"
test -s "$work/site/api/feed.json"
previous=$(readlink current || true)
if [[ -d current ]]; then
    if diff -qr -- current/ "$work/site/" > /dev/null; then
        echo 'Website already current'
        exit 0
    else
        status=$?
        [[ $status == 1 ]] || exit "$status"
    fi
fi

release=$(mktemp -d releases/site.XXXXXXXX)
mv -T "$work/site" "$release"
ln -s "$release" "$work/current"
mv -Tf "$work/current" current
find releases -mindepth 1 -maxdepth 1 -type d -name 'site.*' -mtime +2 \
    ! -path "$release" ! -path "$previous" -exec rm -r -- {} +
