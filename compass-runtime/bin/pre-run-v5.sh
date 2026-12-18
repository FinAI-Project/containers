#!/usr/bin/env bash
# v5's pre-run, installed as /app/bin/pre-run.sh. v4 downloads a parquet dataset into /data; v5 reads Snowflake
# tables in the job itself (SNOWFLAKE_TABLE), so this sets up the connection from the mounted secret instead. The
# CUDA environment is gen-cuda-env.py's, through cupy since v5 has no torch.

set -euo pipefail

if [ -z "${SNOWFLAKE_TABLE:-}" ]; then
    echo "ERROR: SNOWFLAKE_TABLE is not set" >&2
    exit 1
fi

echo "[pre-run][1/2] Generating CUDA environment..."
mkdir -p /tmp/runner
python - /tmp/runner/cuda.env <<'EOF'
import collections, sys
from cupy.cuda import runtime

count = runtime.getDeviceCount()
if count == 0:
    raise RuntimeError("No CUDA devices found")
props = [runtime.getDeviceProperties(i) for i in range(count)]
archs = sorted({f"{p['major']}{p['minor']}" for p in props})
models = collections.Counter(p["name"].decode() for p in props)
# CUDAARCHS: the variable CMake itself reads, so compass-solver builds for this GPU, not its default sm75.
lines = [f'export CMAKE_CUDA_ARCHITECTURES="{";".join(archs)}"', f'export CUDAARCHS="{";".join(archs)}"',
         f'export CUDA_GPU_MODELS="{";".join(f"{n}x{m}" for m, n in models.items())}"']
open(sys.argv[1], "w").write("\n".join(lines))
print("\n".join(lines))
EOF

# The connector reads config.toml and connections.toml from SNOWFLAKE_HOME and refuses files others can read;
# the mounted secret is root's, so copy it.
echo "[pre-run][2/2] Snowflake connection for ${SNOWFLAKE_TABLE}..."
mkdir -m 700 -p "${SNOWFLAKE_HOME}"
install -m 600 "${SNOWFLAKE_SECRET_DIR:-/etc/snowflake}"/{config,connections}.toml "${SNOWFLAKE_HOME}/"
