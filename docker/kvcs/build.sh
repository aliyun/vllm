#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: Copyright contributors to the vLLM project
set -euo pipefail

sha=$(git rev-parse HEAD)
test "$sha" = "$GITHUB_SHA"
branch=${GITHUB_REF_NAME//[^a-zA-Z0-9_.-]/-}
tag="${branch:0:115}-${sha:0:12}"
image="ghcr.io/aliyun/vllm:$tag"
url="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
args=(--platform linux/amd64 --load --provenance=false --tag "$image"
    --build-arg "VLLM_BUILD_COMMIT=$sha" --build-arg VLLM_BUILD_PIPELINE=github-actions
    --build-arg "VLLM_BUILD_URL=$url" --build-arg "VLLM_IMAGE_TAG=$image"
    --label "org.opencontainers.image.source=$GITHUB_SERVER_URL/$GITHUB_REPOSITORY"
    --label "org.opencontainers.image.revision=$sha"
    --label "org.opencontainers.image.version=$tag"
    --label "org.opencontainers.image.url=$url")

# Pin each CUDA runtime and the source tree used to check native compatibility.
case "$GITHUB_REF_NAME" in
    main)
        base=124544149d2b97548cbac09ded95dbe51da9255f
        digest=8f3e602c198af99520767793d6668eccdfa9a94a802e46e908a979008f23074a
        ;;
    kvcs/v0.34.0)
        base=62d4bc3c7e33b1b6c906e233e6af2d3506c482ca
        digest=cf5b2fdd087eb4f6d261736967cc5cde974bd22ff4df50365f8fa419b6b4c484
        ;;
    kvcs/v0.35.0)
        base=4cc0dd4cb95e7cbe783e2532778520cfda95b914
        digest=2bc6605febd23ee04e059289f098f85346c403fb43c674df16279ed1aeb7d9ff
        ;;
    *) FROM_SOURCE=true ;;
esac

stage_base() {
    docker pull --platform linux/amd64 --quiet "$1"
    docker tag "$1" "$2"
}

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
    docker buildx build --builder default "${args[@]}" --target vllm-openai --file docker/Dockerfile \
        --build-arg max_jobs=2 --build-arg nvcc_threads=1 .
else
    echo "Reusing the CUDA runtime from $base and rebuilding Python and Rust from $sha"
    stage_base "vllm/vllm-openai@sha256:$digest" kvcs-build:runtime
    version=$(docker run --rm --network none --entrypoint python3 kvcs-build:runtime \
        -c 'from importlib.metadata import version; print(version("vllm"))')
    VLLM_RS_BUILD_VERSION="${version%%+*}+g${sha:0:12}" CARGO_PROFILE_RELEASE_LTO=off \
        cargo build --locked --release --manifest-path rust/Cargo.toml \
        -p vllm-cmd --bin vllm-rs --features native-tls-vendored

    context=$(mktemp -d)
    git archive --format=tar HEAD vllm > "$context/source.tar"
    cp rust/target/release/vllm-rs "$context/"
    docker buildx build --builder default "${args[@]}" --network none --file docker/kvcs/Dockerfile \
        --build-arg BASE_IMAGE=kvcs-build:runtime "$context"
fi

docker run --rm --network none --entrypoint python3 "$image" -c \
    'import torch, vllm; assert torch.version.cuda; print(vllm.__version__, torch.version.cuda)'
docker run --rm --network none --entrypoint vllm-rs "$image" --version
echo "image=$image" >> "$GITHUB_OUTPUT"
