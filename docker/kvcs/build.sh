#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: Copyright contributors to the vLLM project
set -euo pipefail

sha=$(git rev-parse HEAD)
test "$sha" = "$GITHUB_SHA"
branch=${GITHUB_REF_NAME//[^a-zA-Z0-9_.-]/-}
tag="${branch:0:109}-${sha:0:12}"
image="ghcr.io/aliyun/vllm:$tag"
url="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
platform="linux/$ARCH"
args=(--platform "$platform" --load --provenance=false
    --build-arg "VLLM_BUILD_COMMIT=$sha" --build-arg VLLM_BUILD_PIPELINE=github-actions
    --build-arg "VLLM_BUILD_URL=$url" --build-arg "VLLM_IMAGE_TAG=$image"
    --label "org.opencontainers.image.source=$GITHUB_SERVER_URL/$GITHUB_REPOSITORY"
    --label "org.opencontainers.image.revision=$sha"
    --label "org.opencontainers.image.version=$tag"
    --label "org.opencontainers.image.url=$url")

# Pin the multi-platform CUDA image index and its source tree.
case "$GITHUB_REF_NAME" in
    main)
        base=124544149d2b97548cbac09ded95dbe51da9255f
        digest=1e677792c92d1d34b53a2c26da904c039db035924cb5e36e41a158128c0f2c46
        ;;
    kvcs/v0.34.0)
        base=62d4bc3c7e33b1b6c906e233e6af2d3506c482ca
        digest=20fdb089454afbb324efa4110a2c025ff7b27cc1a086e07aa580b18df8ad1ce1
        ;;
    kvcs/v0.35.0)
        base=4cc0dd4cb95e7cbe783e2532778520cfda95b914
        digest=626d4b152473e627bf5e90e91e4e37a654e9e3701c27926e89acec55a6cc3c56
        ;;
    *) FROM_SOURCE=true ;;
esac

stage_base() {
    docker pull --platform "$platform" --quiet "$1"
    docker tag "$1" "$2"
}

context=$(mktemp -d)
trap 'rm -rf "$context"' EXIT

if [[ ${FROM_SOURCE:-false} == true ]] ||
    ! git diff --quiet "$base" HEAD -- csrc ':!csrc/cpu' cmake CMakeLists.txt \
        requirements setup.py pyproject.toml docker/Dockerfile ||
    ! git diff --quiet --no-renames --diff-filter=D "$base" HEAD -- vllm; then
    echo "Building vllm-openai from source"
    for name in BUILD_BASE_IMAGE FINAL_BASE_IMAGE; do
        ref=$(jq -er --arg name "$name" '.variable[$name].default' docker/versions.json)
        local_ref="kvcs-build:${name,,}"
        stage_base "$ref" "$local_ref"
        args+=(--build-arg "$name=$local_ref")
    done
    docker buildx build --builder default "${args[@]}" --tag kvcs-build:runtime \
        --target vllm-openai --file docker/Dockerfile --build-arg INSTALL_KV_CONNECTORS=true \
        --build-arg max_jobs=2 --build-arg nvcc_threads=1 .
else
    echo "Reusing the CUDA runtime from $base and rebuilding Python and Rust from $sha"
    stage_base "vllm/vllm-openai@sha256:$digest" kvcs-build:runtime
    version=$(docker run --rm --network none --entrypoint python3 kvcs-build:runtime \
        -c 'from importlib.metadata import version; print(version("vllm"))')
    VLLM_RS_BUILD_VERSION="${version%%+*}+g${sha:0:12}" CARGO_PROFILE_RELEASE_LTO=off \
        cargo build --locked --release --manifest-path rust/Cargo.toml \
        -p vllm-cmd --bin vllm-rs --features native-tls-vendored

    git archive --format=tar HEAD vllm > "$context/source.tar"
    cp rust/target/release/vllm-rs "$context/"
fi

abi=$(docker run --rm --network none --entrypoint python3 kvcs-build:runtime \
    -c 'import sys; print("cp%d%d" % sys.version_info[:2])')
bash docker/kvcs/prepare-client.sh "$context" "$abi"
docker buildx build --builder default "${args[@]}" --tag "$image" --network none \
    --file docker/kvcs/Dockerfile --build-arg BASE_IMAGE=kvcs-build:runtime "$context"

test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = "$platform"
docker run --rm --network none --entrypoint python3 "$image" -c \
    'import torch, vllm; assert torch.version.cuda; print(vllm.__version__, torch.version.cuda)'
docker run --rm --network none --entrypoint vllm-rs "$image" --version
docker run --rm -i --network none --entrypoint bash "$image" -euo pipefail <<'CHECK'
# GitHub-hosted runners have no GPU driver mounted.
export LD_LIBRARY_PATH="/usr/local/cuda/compat:$LD_LIBRARY_PATH"
LD_BIND_NOW=1 mooncake_client --version
store=$(python3 -c 'from mooncake import _store; print(_store.__file__)')
sdk=$(dpkg-query -L libkvcs | grep '/libkvcs\.so\.0$')
for binary in "$store" "$(dirname "$store")/mooncake_client"; do
    linked=$(ldd "$binary" | awk '/libkvcs/ {print $3}')
    test "$linked" -ef "$sdk"
done
CHECK
echo "image=$image" >> "$GITHUB_OUTPUT"
