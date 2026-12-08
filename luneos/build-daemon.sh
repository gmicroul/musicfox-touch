#!/bin/bash
set -euo pipefail
source_directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
build_directory="${MUSICFOX_BUILD_DIR:-$source_directory/build}/daemon"
go_command="${MUSICFOX_GO:-$(command -v go || true)}"
if [[ -z "$go_command" && -x "$source_directory/.sdk/go-toolchain/go/bin/go" ]]; then
    go_command="$source_directory/.sdk/go-toolchain/go/bin/go"
fi
if [[ -z "$go_command" ]]; then
    printf 'Go 1.23+ is required; install Go or set MUSICFOX_GO.\n' >&2
    exit 1
fi
if [[ $# -gt 1 || ( $# == 1 && $1 != --test ) ]]; then
    printf 'Usage: %s [--test]\n' "$0" >&2
    exit 2
fi
export GOCACHE="${GOCACHE:-$source_directory/.sdk/go-cache}"
export GOMODCACHE="${GOMODCACHE:-$source_directory/.sdk/go-mod-cache}"
export GOTOOLCHAIN=local
python3 "$source_directory/backend/overlay.py" "$build_directory/overlay.json"
"$go_command" -C "$source_directory/../daemon" test -mod=readonly -vet=off \
    -overlay "$build_directory/overlay.json" \
    github.com/go-musicfox/netease-music/service -run '^TestLuneOS' -count=1
if [[ ${1:-} != --test ]]; then
    GOOS=linux GOARCH=arm64 CGO_ENABLED=0 "$go_command" -C "$source_directory/../daemon" build \
        -mod=readonly -overlay "$build_directory/overlay.json" -ldflags '-s -w' \
        -o "$build_directory/musicfox-daemon" .
fi
