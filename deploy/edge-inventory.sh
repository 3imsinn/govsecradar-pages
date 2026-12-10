#!/usr/bin/env bash
# Read deployment provenance without printing environment variables or credentials.
set -eu
if ! docker ps >/dev/null 2>&1; then
    echo 'Container inventory unavailable for deployment user'
    exit 0
fi
for id in $(docker ps -q); do
    ports=$(docker port "$id" 2>/dev/null || true)
    if ! grep -Eq ':443$' <<<"$ports"; then continue; fi
    docker inspect --format 'Edge={{.Name}} Project={{index .Config.Labels "com.docker.compose.project"}} Compose={{index .Config.Labels "com.docker.compose.project.config_files"}}' "$id"
    dir=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$id")
    origin=$(git -C "$dir" remote get-url origin 2>/dev/null || true)
    # Whitelist the GitLab project path, including nested groups. Strip userinfo.
    if [[ $origin =~ ^(https://([^/@]+@)?gitlab\.com/|git@gitlab\.com:)([a-zA-Z0-9._/-]+)$ ]]; then
        project=${BASH_REMATCH[3]}
        printf 'GitLab project: %s\n' "${project%.git}"
    else
        echo 'No identifiable gitlab.com checkout at Compose working directory'
    fi
done
