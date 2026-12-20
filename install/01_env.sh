#!/usr/bin/env bash
# OS, architecture, packages, IP, GitHub proxy, and sysctl setup.
set -euo pipefail

: "${GITHUB_PROXY:=}"

require_root() {
  [[ "${EUID:-$(id -u)}" -eq 0 ]] || { echo "[ERROR] 请以 root 权限运行安装脚本。" >&2; return 1; }
}

detect_os() {
  if [[ ! -r /etc/os-release ]]; then
    echo "[ERROR] 无法读取 /etc/os-release。" >&2
    return 1
  fi
  # shellcheck disable=SC1091
  . /etc/os-release
  OS_ID="${ID:-unknown}"
  OS_VERSION_ID="${VERSION_ID:-0}"
  OS_VERSION_MAJOR="${OS_VERSION_ID%%.*}"
  local minor_raw="0"
  if [[ "${OS_VERSION_ID}" == *.* ]]; then
    minor_raw="${OS_VERSION_ID#*.}"
    minor_raw="${minor_raw%%.*}"
  fi
  if [[ ! "${OS_VERSION_MAJOR}" =~ ^[0-9]+$ || ! "${minor_raw}" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] 无法解析系统版本: ${OS_ID} ${OS_VERSION_ID}" >&2
    return 1
  fi
  local os_minor=$((10#${minor_raw}))
  case "${OS_ID}" in
    ubuntu)
      if ! (( OS_VERSION_MAJOR > 20 || (OS_VERSION_MAJOR == 20 && os_minor >= 4) )); then
        echo "[ERROR] 仅支持 Ubuntu 20.04+（当前: ${OS_VERSION_ID}）。" >&2
        return 1
      fi
      ;;
    debian)
      if ! (( OS_VERSION_MAJOR >= 11 )); then
        echo "[ERROR] 仅支持 Debian 11+（当前: ${OS_VERSION_ID}）。" >&2
        return 1
      fi
      ;;
    *)
      echo "[ERROR] 不支持的系统: ${OS_ID} ${OS_VERSION_ID}（仅支持 Ubuntu 20.04+ / Debian 11+）。" >&2
      return 1
      ;;
  esac
  export OS_ID OS_VERSION_ID OS_VERSION_MAJOR
}

detect_arch() {
  local machine
  machine="$(uname -m)"
  case "${machine}" in
    x86_64|amd64) ARCH_SINGBOX="amd64" ;;
    aarch64|arm64) ARCH_SINGBOX="arm64" ;;
    *)
      echo "[ERROR] 不支持的 CPU 架构: ${machine}（仅支持 amd64/arm64）。" >&2
      return 1
      ;;
  esac
  export ARCH_SINGBOX
}

install_base_packages() {
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y --no-install-recommends \
    ca-certificates curl tar python3 nginx iptables iproute2 openssl jq
  apt-get install -y --no-install-recommends qrencode >/dev/null 2>&1 || true
}

check_python3() {
  command -v python3 >/dev/null 2>&1 || { echo "[ERROR] 未检测到 python3。" >&2; return 1; }
  python3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 8) else 1)' || {
    echo "[ERROR] 需要 Python 3.8 及以上版本。" >&2; return 1
  }
}

detect_public_ips() {
  PUBLIC_IPV4="$(curl -4fsS --max-time 6 https://api.ipify.org 2>/dev/null || curl -4fsS --max-time 6 https://ipv4.icanhazip.com 2>/dev/null || true)"
  PUBLIC_IPV6="$(curl -6fsS --max-time 6 https://api64.ipify.org 2>/dev/null || curl -6fsS --max-time 6 https://ipv6.icanhazip.com 2>/dev/null || true)"
  PUBLIC_IPV4="${PUBLIC_IPV4//[[:space:]]/}"
  PUBLIC_IPV6="${PUBLIC_IPV6//[[:space:]]/}"
  if [[ -z "${PUBLIC_IPV4}" && -z "${PUBLIC_IPV6}" ]]; then
    echo "[ERROR] 未能检测到任何公网 IPv4 或 IPv6 地址。" >&2
    return 1
  fi
  export PUBLIC_IPV4 PUBLIC_IPV6
}

setup_github_proxy() {
  GITHUB_PROXY="${GITHUB_PROXY%/}"
  if [[ -z "${GITHUB_PROXY}" ]] && ! curl -fsSI --max-time 5 https://github.com >/dev/null 2>&1; then
    echo "[WARN] 直连 github.com 失败；如后续下载超时，可通过 GITHUB_PROXY 环境变量指定加速代理。" >&2
  fi
  export GITHUB_PROXY
}

gh_url() {
  local url="$1"
  local proxy="${GITHUB_PROXY%/}"
  if [[ -n "${proxy}" && "${url}" == https://github.com/* ]]; then
    printf '%s/%s\n' "${proxy}" "${url}"
  else
    printf '%s\n' "${url}"
  fi
}

resolve_github_latest_tag() {
  local repo="$1"
  local effective="" tag=""
  effective="$(curl -fsSLI -o /dev/null -w '%{url_effective}' --max-time 15 \
    "$(gh_url "https://github.com/${repo}/releases/latest")" 2>/dev/null || true)"
  tag="${effective##*/}"
  if [[ -z "${tag}" || "${tag}" == "latest" || ! "${tag}" =~ ^v?[0-9]+\.[0-9]+ ]]; then
    tag="$(curl -fsSL --max-time 15 "https://api.github.com/repos/${repo}/releases/latest" \
      | jq -r '.tag_name // empty' 2>/dev/null || true)"
  fi
  if [[ -z "${tag}" ]]; then
    echo "[ERROR] 无法解析 ${repo} 最新版本号。" >&2
    return 1
  fi
  printf '%s\n' "${tag}"
}

configure_sysctl() {
  cat > /etc/sysctl.d/99-neu-bbr.conf <<'EOF'
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.netfilter.nf_conntrack_max = 262144
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.core.rmem_default = 262144
net.core.wmem_default = 262144
net.ipv4.udp_mem = 65536 131072 262144
EOF
  modprobe nf_conntrack >/dev/null 2>&1 || true
  sysctl -p /etc/sysctl.d/99-neu-bbr.conf >/dev/null 2>&1 || sysctl --system >/dev/null 2>&1 || true
}
