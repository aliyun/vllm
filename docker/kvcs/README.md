# CUDA images for aliyun/vllm

[KVCS Docker](https://github.com/aliyun/vllm/actions/workflows/kvcs-docker.yml)
builds a Linux AMD64 image on pushes to `main` and `kvcs/**`. It publishes to
`ghcr.io/aliyun/vllm` after checking the CUDA-enabled PyTorch build, the vLLM
import and the Rust frontend. The smoke test does not run GPU inference.

For a manual build, select **Run workflow** and choose the branch. Clear
`publish` for a build-only run. For example, to test the 0.35 branch:

```bash
gh workflow run kvcs-docker.yml --repo aliyun/vllm --ref kvcs/v0.35.0 -f publish=false
```

Tags combine the branch and the first 12 characters of the Git commit,
for example `kvcs-v0.35.0-0123456789ab`. The job summary shows the published tag.

The default build reuses pinned upstream CUDA libraries and packages the
checked-out Python code and a fresh `vllm-rs` binary. Select `from_source` to
use the repository's `docker/Dockerfile` and build the CUDA kernels too.
Branches without a pinned runtime, changes to native build inputs or
dependencies, and deleted Python package files trigger this full build
automatically. Full builds need considerably more disk space and time.
