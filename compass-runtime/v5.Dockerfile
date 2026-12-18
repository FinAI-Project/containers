# Model 5.0: compass-app-jasper apps/jp-index-short production.py. As v4, except bin/pre-run-v5.sh replaces
# pre-run.sh: the data are Snowflake tables, not a parquet dataset. No torch or cudf; nvcc builds compass-solver.
ARG PYTHON_VERSION=3.12
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04 AS cuda
FROM python:${PYTHON_VERSION}-slim-bookworm

ARG GIT_COMMIT
ARG APP_USER=compass
ARG APP_DIR=/app

ENV TZ=Asia/Singapore
ENV RUNTIME_VERSION="${GIT_COMMIT}"
ENV DEBIAN_FRONTEND=noninteractive

COPY --from=cuda /usr/local/cuda-12.8 /usr/local/cuda

RUN set -e; \
    apt-get update; \
    apt-get install -y --no-install-recommends build-essential tzdata git make cmake curl rsync unzip; \
    ln -snf "/usr/share/zoneinfo/${TZ}" /etc/localtime; \
    echo "${TZ}" > /etc/timezone; \
    curl -fsSL "https://downloads.rclone.org/rclone-current-linux-amd64.zip" -o /tmp/rclone.zip; \
    unzip /tmp/rclone.zip -d /tmp; \
    install -m 755 /tmp/rclone-*-linux-amd64/rclone /usr/local/bin/rclone; \
    rm -rf /tmp/rclone*; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*; \
    useradd --create-home "${APP_USER}"; \
    mkdir -p "${APP_DIR}" /data /output; \
    chown -R "${APP_USER}:${APP_USER}" "${APP_DIR}" /data /output;

ENV JOB_MODEL_VERSION="v5"
ENV CUDA_HOME="/usr/local/cuda"
ENV VIRTUAL_ENV="${APP_DIR}/.venv"
ENV PATH="${VIRTUAL_ENV}/bin:${CUDA_HOME}/bin:${PATH}"
ENV LD_LIBRARY_PATH="${CUDA_HOME}/lib64"
ENV SNOWFLAKE_HOME="/home/${APP_USER}/.snowflake"

USER ${APP_USER}
WORKDIR ${APP_DIR}
COPY --chown=${APP_USER}:${APP_USER} . .
# Nested submodules with git@github.com: URLs go through HTTPS and the credential helper.
RUN set -e; \
    mv bin/pre-run-v5.sh bin/pre-run.sh; \
    python -m venv .venv; \
    pip install --no-cache -r requirements-v5.txt; \
    git config --global credential.helper '/app/bin/git-credential-helper.py'; \
    git config --global --add safe.directory /app/code; \
    git config --global url."https://github.com/".insteadOf "git@github.com:";

CMD ["/app/bin/start.sh"]
