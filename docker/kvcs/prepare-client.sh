#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: Copyright contributors to the vLLM project
set -euo pipefail

cd "$1"
abi=$2
case "$ARCH" in
    amd64)
        machine=x86_64
        sdk=05920493a8b41b557c4c1db1d2ff1873bc793fac3cd6dcc76fdb88d110e886b2
        ;;
    arm64)
        machine=aarch64
        sdk=2179dd588304b906fdde8296a9d913deac440783a6b1dea07cde02bce757735b
        ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
case "$ARCH-$abi" in
    amd64-cp312) wheel_sha=0a3fd3a19830bbe4590a139e878aa94306209903e75eea0a8d23b085ce0e5242 ;;
    amd64-cp314) wheel_sha=c8d21e2afa9c090b205e26e5b7e1b82c7fe418368b456beb43e0460157e6dea1 ;;
    arm64-cp312) wheel_sha=af3fdbeb8e09bf37e177d9b03afd79eb85f606b9530d95f372df65ac87f97a5c ;;
    arm64-cp314) wheel_sha=858a919e786216a64f1f8c54a239bb240edf6ef3e1a9a8eb9a4f93a35dfc9b02 ;;
    *) echo "No KVCS wheel for $ARCH $abi" >&2; exit 1 ;;
esac

release=https://github.com/gtt116/Mooncake/releases/download/0.3.14-69125bdca354-kvcs0.6.0-cu13
wheel="mooncake_transfer_engine_cuda13-0.3.14-$abi-$abi-manylinux_2_35_$machine.whl"
curl -fsSL --retry 3 "$release/$wheel" -o "$wheel"
curl -fsSL --retry 3 "https://kvcachestore.oss-accelerate.aliyuncs.com/packages/libkvcs_0.6.0_${ARCH}.deb" -o libkvcs.deb
printf '%s  %s\n' "$wheel_sha" "$wheel" "$sdk" libkvcs.deb | sha256sum --check
