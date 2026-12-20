#!/usr/bin/env bash
# Panel deployment, CLI shortcuts, web systemd unit, ordered init & health checks.
set -euo pipefail

: "${PROJECT_ROOT:=.}"
: "${PANEL_REPO:=xing-chen29/NEU-campus-ipv6-free-panel}"

deploy_panel_files() {
  local work_dir="$1"
  local panel_version="${2:-}"
  mkdir -p "${work_dir}"

  if [[ -f "${PROJECT_ROOT}/sb-user.py" && -d "${PROJECT_ROOT}/panel" && -d "${PROJECT_ROOT}/web" && -f "${PROJECT_ROOT}/neu-library-direct-rules.csv" ]]; then
    echo "[INFO] 使用本地源码目录: ${PROJECT_ROOT}"
    cp -f "${PROJECT_ROOT}/sb-user.py" "${work_dir}/sb-user.py"
    cp -f "${PROJECT_ROOT}/neu-library-direct-rules.csv" "${work_dir}/neu-library-direct-rules.csv"
    rm -rf "${work_dir}/panel" "${work_dir}/web"
    cp -r "${PROJECT_ROOT}/panel" "${work_dir}/panel"
    cp -r "${PROJECT_ROOT}/web" "${work_dir}/web"
  else
    local tag pkg tmp_dir
    if [[ -n "${panel_version}" ]]; then
      tag="v${panel_version#v}"
    else
      tag="$(resolve_github_latest_tag "${PANEL_REPO}")"
    fi
    pkg="neu-panel-${tag}.tar.gz"
    tmp_dir="$(mktemp -d)"
    echo "[INFO] 下载发布包 ${pkg}..."
    curl -fsSL --max-time 120 "$(gh_url "https://github.com/${PANEL_REPO}/releases/download/${tag}/${pkg}")" -o "${tmp_dir}/${pkg}"
    curl -fsSL --max-time 30 "$(gh_url "https://github.com/${PANEL_REPO}/releases/download/${tag}/SHA256SUMS")" -o "${tmp_dir}/SHA256SUMS"
    (
      cd "${tmp_dir}"
      awk -v f="${pkg}" '$2 == f {print; found=1} END {exit !found}' SHA256SUMS | sha256sum -c -
    ) || {
      rm -rf "${tmp_dir}"
      echo "[ERROR] ${pkg} SHA256 校验失败。" >&2
      return 1
    }
    rm -rf "${work_dir}/panel" "${work_dir}/web"
    tar -xzf "${tmp_dir}/${pkg}" -C "${work_dir}"
    rm -rf "${tmp_dir}"
  fi

  chmod 0700 "${work_dir}/sb-user.py"
  find "${work_dir}/panel" -type f -name '*.py' -exec chmod 0644 {} +
  find "${work_dir}/web" -type f -exec chmod 0644 {} +
}

install_cli_commands() {
  local work_dir="$1"
  chmod 0700 "${work_dir}/sb-user.py"
  ln -sf "${work_dir}/sb-user.py" /usr/bin/sb-user

  cat > /usr/local/bin/sb <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ $# -eq 0 ]]; then
  exec /usr/bin/sb-user menu
fi
exec /usr/bin/sb-user "$@"
EOF
  chmod 0755 /usr/local/bin/sb
}

write_web_systemd_unit() {
  local work_dir="$1"
  local web_port="$2"

  cat > /etc/systemd/system/sb-user-web.service <<EOF
[Unit]
Description=NEU Campus IPv6 Free Panel Web & Collector Service
After=network-online.target sing-box.service
Wants=network-online.target sing-box.service

[Service]
Type=simple
WorkingDirectory=${work_dir}
Environment=SB_WORK_DIR=${work_dir}
Environment=SB_USER_WEB_PORT=${web_port}
Environment=PYTHONUNBUFFERED=1
ExecStart=/usr/bin/python3 ${work_dir}/sb-user.py web --port ${web_port}
Restart=on-failure
RestartSec=3s
TimeoutStopSec=15s
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF

  systemctl disable --now sb-user-collect.timer sb-user-collect.service >/dev/null 2>&1 || true
  rm -f /etc/systemd/system/sb-user-collect.timer /etc/systemd/system/sb-user-collect.service
  systemctl daemon-reload
}

initialize_panel_and_start() {
  local work_dir="$1"
  local admin_user="$2"
  local web_port="$3"
  local unit i

  SB_WORK_DIR="${work_dir}" /usr/bin/sb-user init
  if ! SB_WORK_DIR="${work_dir}" /usr/bin/sb-user list 2>/dev/null | awk -v u="${admin_user}" '$2 == u {found=1} END {exit !found}'; then
    SB_WORK_DIR="${work_dir}" /usr/bin/sb-user add "${admin_user}" 0
  fi
  SB_WORK_DIR="${work_dir}" /usr/bin/sb-user render

  systemctl enable --now sing-box.service sb-user-nginx.service sb-user-web.service

  for unit in sing-box.service sb-user-nginx.service sb-user-web.service; do
    systemctl is-active --quiet "${unit}" || {
      echo "[ERROR] 服务未处于运行状态: ${unit}" >&2
      return 1
    }
  done

  for ((i = 1; i <= 10; i++)); do
    if curl -fsS --max-time 3 "http://127.0.0.1:${web_port}/admin" >/dev/null 2>&1; then
      echo "[INFO] 健康检查通过：http://127.0.0.1:${web_port}/admin"
      return 0
    fi
    sleep 1
  done
  echo "[ERROR] 健康检查失败：sb-user-web 未在 127.0.0.1:${web_port} 响应。" >&2
  return 1
}
