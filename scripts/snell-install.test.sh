#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=snell-install.sh
source "${SCRIPT_DIR}/snell-install.sh"

fail() {
  echo "[FAIL] $1" >&2
  exit 1
}

assert_no_transaction_files() {
  local install_bin="$1"
  ! compgen -G "${install_bin}.new.*" >/dev/null || fail "staging file was not removed"
  ! compgen -G "${install_bin}.bak.*" >/dev/null || fail "backup file was not removed"
}

test_registration_payload() {
  PORT="443"
  PSK=$'0123456789"\\\nabcdef'
  VERSION="6"
  REPORT_IP='edge"host\name'

  local payload
  payload="$(build_registration_payload)"
  [ "$(jq -r '.port' <<<"$payload")" = "$PORT" ] || fail "payload port mismatch"
  [ "$(jq -r '.psk' <<<"$payload")" = "$PSK" ] || fail "payload PSK was not escaped"
  [ "$(jq -r '.version' <<<"$payload")" = "$VERSION" ] || fail "payload version mismatch"
  [ "$(jq -r '.ip' <<<"$payload")" = "$REPORT_IP" ] || fail "payload IP was not escaped"
}

prepare_fixture() {
  local root="$1"
  INSTALL_BIN="${root}/snell-server"
  CONFIG_DIR="${root}/etc-snell"
  CONFIG_FILE="${CONFIG_DIR}/snell-server.conf"
  META_FILE="${CONFIG_DIR}/.install_meta"
  SERVICE_NAME="snell-server-test"

  mkdir -p "$CONFIG_DIR"
  printf '#!/bin/sh\n# old-binary\n' > "$INSTALL_BIN"
  chmod 0755 "$INSTALL_BIN"
  printf '[snell-server]\nlisten = 0.0.0.0:443\npsk = 0123456789abcdef\ndns-ip-preference = default\n' > "$CONFIG_FILE"
  cp "$CONFIG_FILE" "${root}/config.expected"

  API_URL=""
  NODE_ID=""
  TOKEN=""
  VERSION="6"
  SNELL_VERSION="v6.0.0rc"
  VARIANT="official"
  REPORT_IP=""
  PORT=""
  PSK=""
}

check_root() { :; }
ensure_tools() { :; }
verify_token() { :; }
sleep() { :; }

download_binary() {
  printf '#!/bin/sh\n# new-binary\n' > "$1"
  chmod 0755 "$1"
}

systemctl() {
  case "${1:-}" in
    restart) return 0 ;;
    is-active)
      if [ "${SYSTEMCTL_MODE}" = "reject-new" ] && grep -q 'new-binary' "$INSTALL_BIN"; then
        return 1
      fi
      return 0
      ;;
    *) return 0 ;;
  esac
}

test_reinstall_success() {
  local root="$1"
  prepare_fixture "$root"
  SYSTEMCTL_MODE="accept"

  (do_reinstall >/dev/null)

  grep -q 'new-binary' "$INSTALL_BIN" || fail "new binary was not installed"
  cmp -s "$CONFIG_FILE" "${root}/config.expected" || fail "config changed after update"
  assert_no_transaction_files "$INSTALL_BIN"
}

test_reinstall_rollback() {
  local root="$1" status
  prepare_fixture "$root"
  SYSTEMCTL_MODE="reject-new"

  set +e
  (do_reinstall >/dev/null 2>&1)
  status=$?
  set -e

  [ "$status" -ne 0 ] || fail "failed service start should make update fail"
  grep -q 'old-binary' "$INSTALL_BIN" || fail "old binary was not restored"
  cmp -s "$CONFIG_FILE" "${root}/config.expected" || fail "config changed during rollback"
  assert_no_transaction_files "$INSTALL_BIN"
}

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

test_registration_payload
test_reinstall_success "${TMP_ROOT}/success"
test_reinstall_rollback "${TMP_ROOT}/rollback"

echo "snell-install tests passed"
