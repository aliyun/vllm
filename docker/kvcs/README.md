# CUDA images for aliyun/vllm

[KVCS Docker](https://github.com/aliyun/vllm/actions/workflows/kvcs-docker.yml)
builds Linux AMD64 and ARM64 images on native GitHub-hosted runners for pushes
to `main` and `kvcs/**`. Each runner checks the image architecture, CUDA-enabled
PyTorch, the vLLM import and the Rust frontend. The shared tag is published to
`ghcr.io/aliyun/vllm` only after both builds pass. The smoke tests do not run GPU inference.

Both build paths install the native `mooncake_client` from
[`v0.3.14-69125bdca354`](https://github.com/gtt116/Mooncake/commit/69125bdca3543ed4e09576b118ddbabd4b51f3c6)
and the official `libkvcs` 0.6.0 package. The build verifies both downloads by
SHA-256 and checks that the executable loads the packaged SDK. The existing
Python environment is unchanged.

To use KVCS, start `mooncake_client` with `MOONCAKE_DFS_FS_ADAPTER=kvcs-lowlevel`
and `MOONCAKE_DFS_SINGLE_TENANT=true`. Use a matching Mooncake master, mount
the EFC socket at `/var/run/kvcs/efc-grpc.sock` and share EFC's `/dev/shm`.
Python callers can connect via `MooncakeDistributedStore.setup_dummy()`.
The image does not start the service or change the backend of embedded stores.

For a manual build, select **Run workflow** and choose the branch. Clear
`publish` for a build-only run. For example, to test the 0.35 branch:

```bash
gh workflow run kvcs-docker.yml --repo aliyun/vllm --ref kvcs/v0.35.0 -f publish=false
```

Tags combine the branch and the first 12 characters of the Git commit,
for example `kvcs-v0.35.0-0123456789ab`. Docker selects the matching architecture
when you pull this tag. Append `-amd64` or `-arm64` to select a specific build.

The default build reuses pinned upstream CUDA libraries and packages the
checked-out Python code and a fresh `vllm-rs` binary. Select `from_source` to
use the repository's `docker/Dockerfile` and build the CUDA kernels too.
Branches without a pinned runtime, changes to native build inputs or
dependencies, and deleted Python package files trigger this full build
automatically. Full builds need considerably more disk space and time.
