#!/usr/bin/env bash
# Clone GITHUB_REPO at GITHUB_SHA with the two submodules jp-index-short needs, run production.py on the
# Snowflake export base SNOWFLAKE_TABLE, write to OUTPUT_DIR and print summary.json.
set -euo pipefail

: "${GITHUB_REPO:?}" "${GITHUB_SHA:?}" "${SNOWFLAKE_TABLE:?}" "${OUTPUT_DIR:?}"
WORK_DIR="${WORK_DIR:-/app/work}"
CODE="${WORK_DIR}/code"
# compass-core-data refuses a cache directory readable by group or others.
export DATA_CACHE_DIR="${WORK_DIR}/cache"
mkdir -p "${WORK_DIR}"
mkdir -m 700 -p "${DATA_CACHE_DIR}"
# The connector reads config.toml and connections.toml from SNOWFLAKE_HOME and refuses files others can read;
# the mounted secret is root's, so copy it.
export SNOWFLAKE_HOME="${WORK_DIR}/snowflake"
mkdir -m 700 -p "${SNOWFLAKE_HOME}"
install -m 600 "${SNOWFLAKE_SECRET_DIR:-/etc/snowflake}"/{config,connections}.toml "${SNOWFLAKE_HOME}/"

echo "[index-short] ${GITHUB_REPO}@${GITHUB_SHA}, table ${SNOWFLAKE_TABLE}, output ${OUTPUT_DIR}"
git init -q "${CODE}"
git -C "${CODE}" remote add origin "https://github.com/${GITHUB_REPO}.git"
git -C "${CODE}" fetch -q --depth 1 origin "${GITHUB_SHA}"
git -C "${CODE}" checkout -q FETCH_HEAD
# Not recursive: the submodules inside these two are not needed (apps/jp-index-short/Makefile).
git -C "${CODE}" submodule update -q --init --depth 1 extern/compass-solver extern/compass-core-data

SOURCE="snowflake://ELXFVTR-SG/${SNOWFLAKE_TABLE}"
make -C "${CODE}/apps/jp-index-short" production \
    ARGS="data.source=${SOURCE} data.dim_source=${SOURCE} input_check.stale_after_days=null output.dir=${OUTPUT_DIR}"

echo "[index-short] summary.json"
cat "${OUTPUT_DIR}"/*/summary.json
