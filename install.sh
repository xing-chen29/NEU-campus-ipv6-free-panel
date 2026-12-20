#!/usr/bin/env bash
# Fresh VPS installer for NEU-campus-ipv6-free-panel (Ubuntu 20.04+/Debian 11+).
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
export PROJECT_ROOT="${SCRIPT_DIR}"

WORK_DIR="${SB_WORK_DIR:-/etc/sing-box}"
WEB_PORT="${SB_USER_WEB_PORT:-18081}"
HTTP_PORT="${HTTP_PORT:-8080}"
HY2_PORT="${HY2_PORT:-44300}"
TUIC_PORT="${TUIC_PORT:-44301}"
ADMIN_USER="${ADMIN_USER:-admin}"
PANEL_VERSION="${PANEL_VERSION:-}"
export SING_BOX_VERSION="${SING_BOX_VERSION:-}"
export GITHUB_PROXY="${GITHUB_PROXY:-}"
GITHUB_PROXY="${GITHUB_PROXY%/}"
export PANEL_REPO="${PANEL_REPO:-xing-chen29/NEU-campus-ipv6-free-panel}"
SUB_BASE_URL=""
UNINSTALL=0
AUTO_YES=0
ROLLBACK_REQUIRED=0
BACKUP_DIR=""

# shellcheck source=install/01_env.sh
. "${SCRIPT_DIR}/install/01_env.sh"
# shellcheck source=install/02_core.sh
. "${SCRIPT_DIR}/install/02_core.sh"
# shellcheck source=install/03_panel.sh
. "${SCRIPT_DIR}/install/03_panel.sh"

rollback_on_failure() {
  local exit_code=$?
  [[ "${exit_code}" -eq 0 || "${ROLLBACK_REQUIRED}" -eq 0 ]] && return 0
  echo "[WARN] 安装失败 (exit=${exit_code})，正在回滚..." >&2
  systemctl disable --now sb-user-web.service sb-user-nginx.service sing-box.service >/dev/null 2>&1 || true
  rm -f /etc/systemd/system/sb-user-web.service /etc/systemd/system/sb-user-nginx.service \
    /etc/systemd/system/sing-box.service /usr/bin/sb-user /usr/local/bin/sb /etc/sysctl.d/99-neu-bbr.conf
  systemctl daemon-reload >/dev/null 2>&1 || true
  rm -rf "${WORK_DIR}"
  [[ -n "${BACKUP_DIR}" && -d "${BACKUP_DIR}" ]] && mv "${BACKUP_DIR}" "${WORK_DIR}" || true
}

trap rollback_on_failure EXIT

usage() {
  echo "Usage: install.sh [--uninstall] [--yes] [--version vX.Y.Z] [--http-port PORT] [--hy2-port PORT] [--tuic-port PORT] [--admin-user NAME] [--sing-box-version VER] [-h|--help]"
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --uninstall) UNINSTALL=1; shift ;;
      --yes) AUTO_YES=1; shift ;;
      --version) PANEL_VERSION="${2:?--version requires a value}"; shift 2 ;;
      --http-port) HTTP_PORT="${2:?--http-port requires a value}"; shift 2 ;;
      --hy2-port) HY2_PORT="${2:?--hy2-port requires a value}"; shift 2 ;;
      --tuic-port) TUIC_PORT="${2:?--tuic-port requires a value}"; shift 2 ;;
      --admin-user) ADMIN_USER="${2:?--admin-user requires a value}"; shift 2 ;;
      --sing-box-version) SING_BOX_VERSION="${2:?--sing-box-version requires a value}"; shift 2 ;;
      -h|--help) ROLLBACK_REQUIRED=0; usage; exit 0 ;;
      *) echo "[ERROR] Unknown argument: $1" >&2; exit 1 ;;
    esac
  done
}

uninstall_panel() {
  ROLLBACK_REQUIRED=0
  require_root
  systemctl disable --now sb-user-web.service sing-box.service sb-user-nginx.service \
    sb-user-collect.timer sb-user-collect.service >/dev/null 2>&1 || true
  [[ -e /usr/bin/sb-user ]] && SB_WORK_DIR="${WORK_DIR}" /usr/bin/sb-user cleanup >/dev/null 2>&1 || true
  rm -f /etc/systemd/system/sb-user-web.service /etc/systemd/system/sb-user-nginx.service \
    /etc/systemd/system/sing-box.service /etc/systemd/system/sb-user-collect.timer \
    /etc/systemd/system/sb-user-collect.service /usr/bin/sb-user /usr/local/bin/sb \
    /etc/sysctl.d/99-neu-bbr.conf
  systemctl daemon-reload >/dev/null 2>&1 || true
  sysctl --system >/dev/null 2>&1 || true
  if [[ -d "${WORK_DIR}" ]]; then
    if [[ "${AUTO_YES}" -eq 1 || ! -t 0 ]]; then
      rm -rf "${WORK_DIR}"
    else
      local ans
      read -r -p "是否删除工作目录 ${WORK_DIR}（包含用户数据库与证书）？[y/N] " ans
      [[ "${ans}" =~ ^[Yy]$ ]] && rm -rf "${WORK_DIR}"
    fi
  fi
  echo "[INFO] 卸载完成。"
}

main() {
  parse_args "$@"
  [[ "${UNINSTALL}" -eq 1 ]] && { uninstall_panel; return 0; }
  require_root; detect_os; detect_arch; install_base_packages; check_python3
  setup_github_proxy; detect_public_ips; configure_sysctl
  if [[ -d "${WORK_DIR}" ]]; then
    BACKUP_DIR="${WORK_DIR}.bak.$(date +%s)"
    cp -a "${WORK_DIR}" "${BACKUP_DIR}"
  fi
  ROLLBACK_REQUIRED=1
  install_singbox_binary "${WORK_DIR}" "${ARCH_SINGBOX}"
  render_singbox_base_configs "${WORK_DIR}" "${HY2_PORT}" "${TUIC_PORT}"
  verify_singbox_config "${WORK_DIR}"
  write_subscription_base_files "${WORK_DIR}" "${HTTP_PORT}" "${HY2_PORT}" "${TUIC_PORT}"
  configure_nginx "${WORK_DIR}" "${HTTP_PORT}" "${WEB_PORT}"
  write_core_systemd_units "${WORK_DIR}"
  deploy_panel_files "${WORK_DIR}" "${PANEL_VERSION}"
  install_cli_commands "${WORK_DIR}"
  write_web_systemd_unit "${WORK_DIR}" "${WEB_PORT}"
  initialize_panel_and_start "${WORK_DIR}" "${ADMIN_USER}" "${WEB_PORT}"
  ROLLBACK_REQUIRED=0
  [[ -n "${BACKUP_DIR}" && -d "${BACKUP_DIR}" ]] && rm -rf "${BACKUP_DIR}"
  echo "[INFO] 安装成功：${SUB_BASE_URL}/admin （获取一次性登录链接：sb-user login-url）"
}

main "$@"
