# jp-index-short production.py (compass-app-jasper apps/jp-index-short); the Job comes from its deploy/job.yaml.
# Build context: the repo root, for git-credential-helper.py of compass-runtime/bin.
# devel: the pod builds compass-solver's CUDA backtest library with nvcc.
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04

ARG GIT_COMMIT
ARG APP_USER=compass
ARG APP_DIR=/app

ENV TZ=Asia/Singapore
ENV RUNTIME_VERSION="${GIT_COMMIT}"
ENV DEBIAN_FRONTEND=noninteractive

RUN set -e; \
    apt-get update; \
    apt-get install -y --no-install-recommends python3.12 python3.12-venv build-essential cmake make git ca-certificates tzdata; \
    ln -snf "/usr/share/zoneinfo/${TZ}" /etc/localtime; \
    echo "${TZ}" > /etc/timezone; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*; \
    userdel --remove ubuntu 2>/dev/null || true; \
    useradd --create-home "${APP_USER}"; \
    mkdir -p "${APP_DIR}/bin" /output; \
    chown -R "${APP_USER}:${APP_USER}" "${APP_DIR}" /output;

ENV VIRTUAL_ENV="${APP_DIR}/.venv"
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

USER ${APP_USER}
WORKDIR ${APP_DIR}
COPY --chown=${APP_USER}:${APP_USER} compass-index-short/requirements.txt ./
COPY --chown=${APP_USER}:${APP_USER} --chmod=755 compass-runtime/bin/git-credential-helper.py compass-index-short/start.sh bin/
RUN set -e; \
    python3.12 -m venv .venv; \
    pip install --no-cache-dir -r requirements.txt; \
    git config --global credential.helper '/app/bin/git-credential-helper.py'; \
    git config --global --add safe.directory /app/code;

CMD ["/app/bin/start.sh"]
