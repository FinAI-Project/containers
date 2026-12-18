# Model 5.0, slim: v5 with only the CUDA it uses (nvcc, the cudart headers, NVRTC), not the whole toolkit. Python,
# CUDA, the compilers and the libraries come from conda-forge, installed exactly as v5-slim/pixi.lock pins them.
ARG PIXI_VERSION=0.87.0

FROM ghcr.io/prefix-dev/pixi:${PIXI_VERSION}-bookworm AS build
# The environment's path, the same in both stages: a conda environment cannot be moved.
WORKDIR /app
COPY v5-slim/pixi.toml v5-slim/pixi.lock ./
# The build host has no GPU; this is the CUDA driver version the solve assumes.
ENV CONDA_OVERRIDE_CUDA=12.8
# --locked: install exactly pixi.lock, fail if it no longer matches pixi.toml.
RUN set -e; \
    pixi install --locked; \
    pixi shell-hook -s bash > /activate.sh

FROM debian:bookworm-slim

ARG GIT_COMMIT
ARG APP_USER=compass
ARG APP_DIR=/app

ENV TZ=Asia/Singapore
ENV RUNTIME_VERSION="${GIT_COMMIT}"
ENV DEBIAN_FRONTEND=noninteractive

RUN set -e; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates tzdata git curl rsync; \
    ln -snf "/usr/share/zoneinfo/${TZ}" /etc/localtime; \
    echo "${TZ}" > /etc/timezone; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*; \
    useradd --create-home "${APP_USER}"; \
    mkdir -p "${APP_DIR}" /data /output; \
    chown -R "${APP_USER}:${APP_USER}" "${APP_DIR}" /data /output;

COPY --from=build /app/.pixi/envs/default /app/.pixi/envs/default
# Every bash, login or not, activates the environment: start.sh and the scripts it runs, and kubectl exec.
COPY --from=build /activate.sh /etc/profile.d/pixi.sh
ENV BASH_ENV=/etc/profile.d/pixi.sh

ENV JOB_MODEL_VERSION="v5"
ENV CONDA_PREFIX="${APP_DIR}/.pixi/envs/default"
ENV CUDA_HOME="${CONDA_PREFIX}"
ENV PATH="${CONDA_PREFIX}/bin:${PATH}"
ENV SNOWFLAKE_HOME="/home/${APP_USER}/.snowflake"

USER ${APP_USER}
WORKDIR ${APP_DIR}
COPY --chown=${APP_USER}:${APP_USER} bin bin
# Nested submodules with git@github.com: URLs go through HTTPS and the credential helper.
RUN set -e; \
    mv bin/pre-run-v5.sh bin/pre-run.sh; \
    git config --global credential.helper '/app/bin/git-credential-helper.py'; \
    git config --global --add safe.directory /app/code; \
    git config --global url."https://github.com/".insteadOf "git@github.com:";

CMD ["/app/bin/start.sh"]
