
#!/usr/bin/env bash

# LightWatch Azure VM Deployment
# Downloads a release from private Blob Storage,
# verifies its checksum, deploys it and rolls back on failure.

set -Eeuo pipefail

# ------------------------------------------
# INPUT PARAMETERS
# ------------------------------------------

STORAGE_ACCOUNT="${1:?Storage account required}"
CONTAINER="${2:?Blob container required}"
ZIP_BLOB="${3:?ZIP blob name required}"
CHECKSUM_BLOB="${4:?Checksum blob name required}"
VERSION="${5:?Release version required}"
COMMIT="${6:?Git commit required}"

# ------------------------------------------
# CONFIGURATION
# ------------------------------------------

ROOT="/var/www/lightwatch"
RELEASES="${ROOT}/releases"
CURRENT="${ROOT}/current"

LOG_DIR="/var/log/lightwatch"
LOG_FILE="${LOG_DIR}/deployments.log"

RELEASE_ID="${VERSION}-${COMMIT}"
RELEASE_DIR="${RELEASES}/${RELEASE_ID}"

WORK_DIR="$(mktemp -d /tmp/lightwatch-deploy.XXXXXX)"

START_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
PREVIOUS_RELEASE="$(readlink -f "${CURRENT}" 2>/dev/null || true)"

STATUS="FAILED"
SWITCHED=false

# ------------------------------------------
# LOGGING
# ------------------------------------------

mkdir -p "${ROOT}" "${RELEASES}" "${LOG_DIR}"

log() {
    echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"
}

record_deployment() {
    local end_time
    end_time="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

    printf '%s | release=%s | commit=%s | status=%s | start=%s | end=%s | previous=%s | current=%s\n' \
        "${START_TIME}" \
        "${RELEASE_ID}" \
        "${COMMIT}" \
        "${STATUS}" \
        "${START_TIME}" \
        "${end_time}" \
        "${PREVIOUS_RELEASE:-none}" \
        "$(readlink -f "${CURRENT}" 2>/dev/null || echo none)" \
        >> "${LOG_FILE}"
}

# ------------------------------------------
# RELEASE SWITCHING
# ------------------------------------------

switch_release() {
    local target="$1"
    local temporary_link="${ROOT}/current.new"

    ln -sfn "${target}" "${temporary_link}"

    mv -Tf "${temporary_link}" "${CURRENT}"
}

# ------------------------------------------
# AUTOMATIC ROLLBACK
# ------------------------------------------

rollback() {
    log "Deployment failed. Starting rollback."

    if [[ "${SWITCHED}" == "true" ]]; then

        if [[ -n "${PREVIOUS_RELEASE}" && -d "${PREVIOUS_RELEASE}" ]]; then

            switch_release "${PREVIOUS_RELEASE}"

            if nginx -t; then
                systemctl reload nginx
            fi

            if curl --fail --silent \
                http://127.0.0.1/health.json >/dev/null; then

                log "Rollback successful: ${PREVIOUS_RELEASE}"

            else
                log "WARNING: Previous release restored, but health check failed."
            fi

        else
            log "WARNING: No valid previous release available."
        fi
    else
        log "Failure occurred before the active release was switched."
    fi

    STATUS="FAILED"
    record_deployment
}

on_error() {
    local exit_code="$1"

    # Prevent an error inside rollback from triggering another ERR trap.
    trap - ERR
    set +e

    rollback

    exit "${exit_code}"
}

# ------------------------------------------
# CLEANUP
# ------------------------------------------

cleanup() {
    rm -rf "${WORK_DIR}"
}

trap cleanup EXIT
trap 'on_error $?' ERR

# ------------------------------------------
# VALIDATE INPUT
# ------------------------------------------

if [[ ! "${VERSION}" =~ ^[A-Za-z0-9._-]+$ ]]; then
    log "ERROR: Invalid release version."
    exit 1
fi

if [[ ! "${COMMIT}" =~ ^[a-fA-F0-9]{40}$ ]]; then
    log "ERROR: Invalid Git commit SHA."
    exit 1
fi

for command in az unzip sha256sum curl nginx systemctl python3; do
    command -v "${command}" >/dev/null 2>&1
done

ZIP_NAME="$(basename "${ZIP_BLOB}")"
CHECKSUM_NAME="$(basename "${CHECKSUM_BLOB}")"

if [[ "${ZIP_NAME}" != "lightwatch-v${VERSION}.zip" ]]; then
    log "ERROR: Unexpected ZIP filename."
    exit 1
fi

if [[ "${CHECKSUM_NAME}" != "${ZIP_NAME}.sha256" ]]; then
    log "ERROR: Unexpected checksum filename."
    exit 1
fi

if [[ -e "${RELEASE_DIR}" ]]; then
    log "ERROR: Release already exists: ${RELEASE_DIR}"
    exit 1
fi

log "Starting LightWatch deployment."
log "Release: ${RELEASE_ID}"
log "Commit: ${COMMIT}"
log "Previous release: ${PREVIOUS_RELEASE:-none}"

# ------------------------------------------
# STEP 1: MANAGED IDENTITY LOGIN
# ------------------------------------------

log "Authenticating with Azure Managed Identity."

az login --identity \
    --client-id 4bad2be1-fc79-4da7-b155-21d31017d0f0 \
    --output none

# ------------------------------------------
# STEP 2: DOWNLOAD RELEASE
# ------------------------------------------

log "Downloading release ZIP."

az storage blob download \
    --account-name "${STORAGE_ACCOUNT}" \
    --container-name "${CONTAINER}" \
    --name "${ZIP_BLOB}" \
    --file "${WORK_DIR}/${ZIP_NAME}" \
    --auth-mode login \
    --overwrite true \
    --output none

log "Downloading SHA256 checksum."

az storage blob download \
    --account-name "${STORAGE_ACCOUNT}" \
    --container-name "${CONTAINER}" \
    --name "${CHECKSUM_BLOB}" \
    --file "${WORK_DIR}/${CHECKSUM_NAME}" \
    --auth-mode login \
    --overwrite true \
    --output none

# ------------------------------------------
# STEP 3: VERIFY CHECKSUM
# ------------------------------------------

log "Verifying SHA256 checksum."

cd "${WORK_DIR}"

sha256sum -c "${CHECKSUM_NAME}"

# ------------------------------------------
# STEP 4: EXTRACT RELEASE
# ------------------------------------------

log "Extracting release package."

mkdir -p "${WORK_DIR}/extracted"

unzip -q "${WORK_DIR}/${ZIP_NAME}" \
    -d "${WORK_DIR}/extracted"

APP_DIR="${WORK_DIR}/extracted/site"

for file in index.html styles.css logic.js app.js health.json version.json; do
    if [[ ! -s "${APP_DIR}/${file}" ]]; then
        log "ERROR: Required file missing: ${file}"
        exit 1
    fi
done

# ------------------------------------------
# STEP 5: VERIFY RELEASE METADATA
# ------------------------------------------

log "Verifying version and commit metadata."

python3 - "${APP_DIR}/version.json" "${VERSION}" "${COMMIT}" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as file:
    data = json.load(file)

if data.get("version") != sys.argv[2]:
    raise SystemExit("Release version mismatch")

if data.get("commit") != sys.argv[3]:
    raise SystemExit("Release commit mismatch")

print("Release version and commit verified.")
PY

# ------------------------------------------
# STEP 6: PREPARE RELEASE DIRECTORY
# ------------------------------------------

log "Preparing versioned release."

mkdir -p "${RELEASE_DIR}"

cp -a "${APP_DIR}/." "${RELEASE_DIR}/"

chown -R www-data:www-data "${RELEASE_DIR}"

# ------------------------------------------
# STEP 7: SWITCH ACTIVE RELEASE
# ------------------------------------------

log "Switching active release."

switch_release "${RELEASE_DIR}"

SWITCHED=true

# ------------------------------------------
# STEP 8: NGINX VALIDATION
# ------------------------------------------

log "Validating Nginx configuration."

nginx -t

systemctl reload nginx

# ------------------------------------------
# STEP 9: APPLICATION HEALTH CHECKS
# ------------------------------------------

log "Checking application health."

HEALTH_OK=false

for attempt in $(seq 1 15); do

    if curl --fail --silent \
        http://127.0.0.1/health.json >/dev/null; then

        HEALTH_OK=true
        break
    fi

    sleep 2
done

if [[ "${HEALTH_OK}" != "true" ]]; then
    log "ERROR: Health endpoint failed."
    false
fi

curl --fail --silent \
    http://127.0.0.1/health.json \
    | grep -q '"status":"ok"'

for asset in index.html styles.css logic.js app.js; do

    curl --fail --silent \
        "http://127.0.0.1/${asset}" >/dev/null

done

# ------------------------------------------
# STEP 10: VERIFY LIVE VERSION
# ------------------------------------------

log "Verifying live application version."

ACTUAL_VERSION="$(curl --fail --silent \
    http://127.0.0.1/version.json)"

python3 - "${ACTUAL_VERSION}" "${VERSION}" "${COMMIT}" <<'PY'
import json
import sys

data = json.loads(sys.argv[1])

if data.get("version") != sys.argv[2]:
    raise SystemExit("Live version mismatch")

if data.get("commit") != sys.argv[3]:
    raise SystemExit("Live commit mismatch")

print("Live release verification successful.")
PY

# ------------------------------------------
# STEP 11: SUCCESS
# ------------------------------------------

STATUS="SUCCESS"

record_deployment

log "=========================================="
log "LIGHTWATCH DEPLOYMENT SUCCESSFUL"
log "Version: ${VERSION}"
log "Commit: ${COMMIT}"
log "Current release: $(readlink -f "${CURRENT}")"
log "Previous release: ${PREVIOUS_RELEASE:-none}"
log "=========================================="

trap - ERR

exit 0
