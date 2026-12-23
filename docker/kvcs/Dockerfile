# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: Copyright contributors to the vLLM project

ARG BASE_IMAGE
FROM ${BASE_IMAGE}

# Keep the CUDA libraries and generated files from the matching upstream build.
RUN --mount=type=bind,target=/tmp/kvcs \
    site="$(python3 -c 'import sysconfig; print(sysconfig.get_path("platlib"))')" \
    && tar -xf /tmp/kvcs/source.tar -C "$site" \
    && install -m 755 /tmp/kvcs/vllm-rs "$site/vllm/vllm-rs"

ARG VLLM_BUILD_COMMIT
ARG VLLM_BUILD_PIPELINE
ARG VLLM_BUILD_URL
ARG VLLM_IMAGE_TAG
ENV VLLM_BUILD_COMMIT=${VLLM_BUILD_COMMIT} \
    VLLM_BUILD_PIPELINE=${VLLM_BUILD_PIPELINE} \
    VLLM_BUILD_URL=${VLLM_BUILD_URL} \
    VLLM_IMAGE_TAG=${VLLM_IMAGE_TAG}
LABEL ai.vllm.build.commit="${VLLM_BUILD_COMMIT}" \
      ai.vllm.build.pipeline="${VLLM_BUILD_PIPELINE}" \
      ai.vllm.build.url="${VLLM_BUILD_URL}" \
      ai.vllm.image.tag="${VLLM_IMAGE_TAG}"
