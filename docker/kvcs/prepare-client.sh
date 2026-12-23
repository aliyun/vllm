#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: Copyright contributors to the vLLM project
set -euo pipefail

# Fetch just the wheel layer of ghcr.io/gtt116/kvcs/mooncake:v0.3.14-69125bdca354.
# Keep the existing Python bindings. The native client has no CPython dependency.
case "$ARCH" in
    amd64)
        layer=25c9ad10857fbde9cdf1c629234289cffc138467c461d6660d79d62fccc60f0c
        sdk=05920493a8b41b557c4c1db1d2ff1873bc793fac3cd6dcc76fdb88d110e886b2
        ;;
    arm64)
        layer=0d513cf7b693d8fda13446eb1bff4f421e0f8428e08486fe5ae28a2a0c883a9a
        sdk=2179dd588304b906fdde8296a9d913deac440783a6b1dea07cde02bce757735b
        ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

cd "$1"
repo=gtt116/kvcs/mooncake
token=$(curl -fsSL --retry 3 "https://ghcr.io/token?service=ghcr.io&scope=repository:$repo:pull" | jq -er .token)
curl -fsSL --retry 3 -H "Authorization: Bearer $token" \
    "https://ghcr.io/v2/$repo/blobs/sha256:$layer" -o layer.tar.gz
curl -fsSL --retry 3 "https://kvcachestore.oss-accelerate.aliyuncs.com/packages/libkvcs_0.6.0_${ARCH}.deb" -o libkvcs.deb
printf '%s  %s\n' "$layer" layer.tar.gz "$sdk" libkvcs.deb | sha256sum --check
tar -xOzf layer.tar.gz --wildcards 'tmp/mooncake-wheel/*.whl' > client.whl
unzip -q client.whl 'mooncake/mooncake_client' 'mooncake_transfer_engine.libs/*' -d client
mv client/mooncake client/bin
rm layer.tar.gz client.whl
