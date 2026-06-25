#!/bin/bash

# dc-init.sh - Initialize host environment for yt-dlp-telegram-bot Docker Compose setup.
# Creates the user/group specified in .env (if they don't already exist)
# and ensures ./downloads directory exists with correct ownership.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"
DOWNLOADS_DIR="${SCRIPT_DIR}/downloads"

# ---------- helpers ----------

info()  { printf '✅ %s\n' "$*"; }
warn()  { printf '⚠️  %s\n' "$*"; }
error() { printf '❌ %s\n' "$*" >&2; exit 1; }

need_root() {
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root (or via sudo)."
    fi
}

# ---------- load .env ----------

if [[ ! -f "$ENV_FILE" ]]; then
    error ".env file not found at ${ENV_FILE}. Create one with YTDLTG_USER and YTDLTG_GROUP variables."
fi

# Source only the variables we care about, ignoring comments and empty lines.
# shellcheck disable=SC1090
source "$ENV_FILE"

if [[ -z "${YTDLTG_USER:-}" ]]; then
    error "YTDLTG_USER is not set in ${ENV_FILE}."
fi

if [[ -z "${YTDLTG_GROUP:-}" ]]; then
    error "YTDLTG_GROUP is not set in ${ENV_FILE}."
fi

# ---------- main ----------

need_root

# --- group ---
if getent group "$YTDLTG_GROUP" > /dev/null 2>&1; then
    info "Group '${YTDLTG_GROUP}' already exists."
else
    groupadd "$YTDLTG_GROUP"
    info "Group '${YTDLTG_GROUP}' created."
fi

# --- user ---
if id "$YTDLTG_USER" > /dev/null 2>&1; then
    info "User '${YTDLTG_USER}' already exists."

    # Make sure the user belongs to the target group.
    if ! id -nG "$YTDLTG_USER" | grep -qw "$YTDLTG_GROUP"; then
        usermod -aG "$YTDLTG_GROUP" "$YTDLTG_USER"
        info "Added user '${YTDLTG_USER}' to group '${YTDLTG_GROUP}'."
    fi
else
    useradd -r -M -s /usr/sbin/nologin -g "$YTDLTG_GROUP" "$YTDLTG_USER"
    info "User '${YTDLTG_USER}' created (system, no home, nologin)."
fi

# --- downloads directory ---
if [[ -d "$DOWNLOADS_DIR" ]]; then
    info "Directory '${DOWNLOADS_DIR}' already exists. Updating ownership."
else
    sudo -u "$YTDLTG_USER" mkdir -p "$DOWNLOADS_DIR"
    info "Directory '${DOWNLOADS_DIR}' created by '${YTDLTG_USER}'."
fi

chown -R "${YTDLTG_USER}:${YTDLTG_GROUP}" "$DOWNLOADS_DIR"
chmod -R 775 "$DOWNLOADS_DIR"
info "Ownership set to ${YTDLTG_USER}:${YTDLTG_GROUP} on '${DOWNLOADS_DIR}'."

# ---------- write UID/GID to .env ----------

YTDLTG_UID="$(id -u "$YTDLTG_USER")"
YTDLTG_GID="$(getent group "$YTDLTG_GROUP" | cut -d: -f3)"

# Remove old entries if present, then append fresh values.
sed -i '/^YTDLTG_UID=/d; /^YTDLTG_GID=/d' "$ENV_FILE"
echo "YTDLTG_UID=${YTDLTG_UID}" >> "$ENV_FILE"
echo "YTDLTG_GID=${YTDLTG_GID}" >> "$ENV_FILE"

info "Written YTDLTG_UID=${YTDLTG_UID} and YTDLTG_GID=${YTDLTG_GID} to ${ENV_FILE}."

# ---------- summary ----------

echo ""
printf 'YTDLTG_USER  = %s (uid=%s)\n' "$YTDLTG_USER" "$YTDLTG_UID"
printf 'YTDLTG_GROUP = %s (gid=%s)\n' "$YTDLTG_GROUP" "$YTDLTG_GID"
echo ""
info "Initialization complete."
