#!/bin/bash
set -euo pipefail
source_directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
output_path="${1:-$source_directory/ubuntu-touch/build/daemon/musicfox-daemon}"
run_tests=false
if [[ ${1:-} == --test ]]; then
    output_path="$source_directory/ubuntu-touch/build/daemon/musicfox-daemon"
    run_tests=true
elif [[ $# -gt 1 ]]; then
    printf 'Usage: %s [--test] [output]\n' "$0" >&2
    exit 2
fi
if [[ $# == 1 && ${1:-} != --test && ${1:-} == -* ]]; then
    printf 'Usage: %s [--test] [output]\n' "$0" >&2
    exit 2
fi
mkdir -p "$(dirname -- "$output_path")"
output_path="$(cd -- "$(dirname -- "$output_path")" && pwd)/$(basename -- "$output_path")"

target_arch="${ARCH:-$(uname -m)}"
goarm=""
case "$target_arch" in
    aarch64|arm64) goarch=arm64 ;;
    armhf|armv7hl|armv7) goarch=arm; goarm=7 ;;
    x86_64|amd64) goarch=amd64 ;;
    *)
        printf 'Unsupported Ubuntu Touch architecture: %s\n' "$target_arch" >&2
        exit 1
        ;;
esac

go_command="${MUSICFOX_GO:-}"
if [[ -z "$go_command" ]]; then
    for candidate in "$(command -v go-1.23 || true)" /usr/lib/go-1.23/bin/go \
                     "$(command -v go || true)" "$source_directory/luneos/.sdk/go-toolchain/go/bin/go"; do
        if [[ -n "$candidate" && -x "$candidate" ]]; then
            version=$("$candidate" env GOVERSION 2>/dev/null || true)
            if [[ "$version" =~ ^go1\.([0-9]+) ]] && (( BASH_REMATCH[1] >= 23 )); then
                go_command="$candidate"
                break
            fi
        fi
    done
fi
if [[ -z "$go_command" ]]; then
    printf 'Go 1.23+ is required; install Go or set MUSICFOX_GO.\n' >&2
    exit 1
fi

export GOCACHE="${GOCACHE:-$source_directory/ubuntu-touch/build/cache/go-build}"
export GOMODCACHE="${GOMODCACHE:-$source_directory/ubuntu-touch/build/cache/go-mod}"
export GOTOOLCHAIN=local
export GOOS=linux
export GOARCH="$goarch"
export CGO_ENABLED=0
if [[ -n "$goarm" ]]; then
    export GOARM="$goarm"
fi
overlay="$source_directory/ubuntu-touch/build/daemon/overlay.json"
python3 "$source_directory/luneos/backend/overlay.py" "$overlay"
if [[ "$run_tests" == true ]]; then
    "$go_command" -C "$source_directory/daemon" test -mod=readonly -vet=off \
        -overlay "$overlay" github.com/go-musicfox/netease-music/service -run '^TestLuneOS' -count=1
fi
"$go_command" -C "$source_directory/daemon" build \
    -mod=readonly -overlay "$overlay" -ldflags '-s -w' -o "$output_path" .
printf 'Ubuntu Touch daemon (%s): %s\n' "$target_arch" "$output_path"
