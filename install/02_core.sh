#!/usr/bin/env bash
# sing-box binary, TLS cert, base configs, Clash templates, and independent Nginx.
set -euo pipefail

: "${SING_BOX_VERSION:=}"
: "${PUBLIC_IPV4:=}"
: "${PUBLIC_IPV6:=}"

install_singbox_binary() {
  local work_dir="$1" arch="$2" tag version url tmp_dir bin_path
  if [[ -n "${SING_BOX_VERSION}" ]]; then
    version="${SING_BOX_VERSION#v}"
  else
    tag="$(resolve_github_latest_tag "SagerNet/sing-box")"
    version="${tag#v}"
  fi
  url="$(gh_url "https://github.com/SagerNet/sing-box/releases/download/v${version}/sing-box-${version}-linux-${arch}.tar.gz")"
  tmp_dir="$(mktemp -d)"
  mkdir -p "${work_dir}"
  echo "[INFO] 下载 sing-box v${version} (${arch})..."
  curl -fsSL --max-time 120 "${url}" -o "${tmp_dir}/sing-box.tar.gz"
  tar -xzf "${tmp_dir}/sing-box.tar.gz" -C "${tmp_dir}"
  bin_path="${tmp_dir}/sing-box-${version}-linux-${arch}/sing-box"
  if [[ ! -f "${bin_path}" ]]; then
    rm -rf "${tmp_dir}"
    echo "[ERROR] 压缩包中缺少 sing-box 可执行文件。" >&2
    return 1
  fi
  install -m 0755 "${bin_path}" "${work_dir}/sing-box"
  rm -rf "${tmp_dir}"
}

render_singbox_base_configs() {
  local work_dir="$1" hy2_port="$2" tuic_port="$3"
  local cert_dir="${work_dir}/cert" sni="bing.com"
  BASE_PASS="$(openssl rand -hex 16)"
  BASE_UUID="$(cat /proc/sys/kernel/random/uuid)"
  export BASE_PASS BASE_UUID

  mkdir -p "${work_dir}/conf" "${work_dir}/subscribe" "${work_dir}/users" "${cert_dir}"
  chmod 0700 "${work_dir}/users" "${cert_dir}"
  openssl req -x509 -nodes -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
    -days 3650 -subj "/CN=${sni}" -keyout "${cert_dir}/server.key" -out "${cert_dir}/server.crt" >/dev/null 2>&1
  chmod 0600 "${cert_dir}/server.key"
  chmod 0644 "${cert_dir}/server.crt"
  CERT_SHA256="$(openssl x509 -in "${cert_dir}/server.crt" -noout -fingerprint -sha256 | sed 's/^.*=//; s/://g' | tr '[:upper:]' '[:lower:]')"
  export CERT_SHA256

  printf '{"log":{"level":"warn","timestamp":true}}\n' > "${work_dir}/conf/00_log.json"
  printf '{"outbounds":[{"type":"direct","tag":"direct"}]}\n' > "${work_dir}/conf/01_outbounds.json"
  printf '{"route":{"final":"direct","rules":[{"protocol":"bittorrent","action":"reject"}]}}\n' > "${work_dir}/conf/02_route.json"
  cat > "${work_dir}/conf/12_hysteria2_inbounds.json" <<EOF
{"inbounds":[{"type":"hysteria2","tag":"hy2-base-in","listen":"::","listen_port":${hy2_port},"users":[{"password":"${BASE_PASS}"}],"tls":{"enabled":true,"certificate_path":"${cert_dir}/server.crt","key_path":"${cert_dir}/server.key"}}]}
EOF
  cat > "${work_dir}/conf/13_tuic_inbounds.json" <<EOF
{"inbounds":[{"type":"tuic","tag":"tuic-base-in","listen":"::","listen_port":${tuic_port},"users":[{"uuid":"${BASE_UUID}","password":"${BASE_PASS}"}],"congestion_control":"bbr","tls":{"enabled":true,"alpn":["h3"],"certificate_path":"${cert_dir}/server.crt","key_path":"${cert_dir}/server.key"}}]}
EOF
}

verify_singbox_config() { "$1/sing-box" check -C "$1/conf"; }

write_subscription_base_files() {
  local work_dir="$1" http_port="$2" hy2_port="$3" tuic_port="$4" sni="bing.com" ip
  if [[ -n "${PUBLIC_IPV4}" ]]; then
    SUB_BASE_URL="http://${PUBLIC_IPV4}:${http_port}"
  else
    SUB_BASE_URL="http://[${PUBLIC_IPV6}]:${http_port}"
  fi
  export SUB_BASE_URL
  printf '%s\n' "${SUB_BASE_URL}" > "${work_dir}/users/subscription-base-url"
  chmod 0600 "${work_dir}/users/subscription-base-url"

  printf 'proxies:\n' > "${work_dir}/subscribe/proxies"
  for ip in "${PUBLIC_IPV6}" "${PUBLIC_IPV4}"; do
    [[ -z "${ip}" ]] && continue
    printf '  - {name: "Hysteria2 [%s]", type: hysteria2, server: %s, port: %s, up: "200 Mbps", down: "1000 Mbps", password: %s, sni: %s, skip-cert-verify: false, fingerprint: %s}\n' \
      "${ip}" "${ip}" "${hy2_port}" "${BASE_PASS}" "${sni}" "${CERT_SHA256}" >> "${work_dir}/subscribe/proxies"
    printf '  - {name: "TUIC [%s]", type: tuic, server: %s, port: %s, uuid: %s, password: %s, alpn: [h3], reduce-rtt: true, request-timeout: 8000, udp-relay-mode: native, congestion-controller: bbr, sni: %s, skip-cert-verify: false, fingerprint: %s, udp: true}\n' \
      "${ip}" "${ip}" "${tuic_port}" "${BASE_UUID}" "${BASE_PASS}" "${sni}" "${CERT_SHA256}" >> "${work_dir}/subscribe/proxies"
  done
  chmod 0600 "${work_dir}/subscribe/proxies"

  cat > "${work_dir}/subscribe/base-template.yaml" <<EOF
mixed-port: 7890
allow-lan: true
bind-address: '*'
mode: rule
find-process-mode: always
log-level: info
ipv6: true
external-controller: 127.0.0.1:10000
experimental: {ignore-resolve-fail: true}
sniffer: {enable: true, override-destination: true, force-dns-mapping: true, parse-pure-ip: true, sniff: {HTTP: {ports: [80, 8080-8880], override-destination: true}, TLS: {ports: [443, 8443], override-destination: true}, QUIC: {ports: [443, 8443], override-destination: true}}}
dns:
  enable: true
  ipv6: true
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  use-hosts: true
  default-nameserver: ['2400:3200::1', '2402:4e00::', '223.5.5.5', '119.29.29.29']
  nameserver: ['2400:3200::1', '2402:4e00::', '223.5.5.5', '119.29.29.29']
proxy-providers:
  所有节点:
    type: http
    url: ${SUB_BASE_URL}/base/proxies
    interval: 3600
    override: {additional-suffix: " |v4v6"}
    health-check: {enable: true, url: https://www.gstatic.com/generate_204, interval: 300}
  仅IPv6节点:
    type: http
    url: ${SUB_BASE_URL}/base/proxies
    interval: 3600
    filter: ".*:.*"
    override:
      additional-suffix: " |v6"
    health-check: {enable: true, url: https://www.gstatic.com/generate_204, interval: 300}
rule-providers:
  reject:
    type: http
    behavior: domain
    url: "https://cdn.jsdelivr.net/gh/Loyalsoldier/clash-rules@release/reject.txt"
    path: ./ruleset/reject.yaml
    interval: 86400
proxies:
proxy-groups:
  - name: 🚀 节点选择
    type: select
    use: ['所有节点']
  - name: ♻️ 自动选择
    type: url-test
    url: http://www.gstatic.com/generate_204
    interval: 300
    tolerance: 50
    use: ['仅IPv6节点']
  - name: 🆓 免流节点
    type: select
    proxies: ['♻️ 自动选择', '🚀 节点选择']
    use: ['所有节点']
  - name: 🛑 全球拦截
    type: select
    proxies: [REJECT, DIRECT]
rules:
  - PROCESS-NAME,tailscaled.exe,DIRECT
  - DOMAIN-SUFFIX,neu.edu.cn,DIRECT
  - RULE-SET,reject,🛑 全球拦截
  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
  - IP-CIDR,100.64.0.0/10,DIRECT,no-resolve
  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,169.254.0.0/16,DIRECT,no-resolve
  - IP-CIDR,224.0.0.0/4,DIRECT,no-resolve
  - MATCH,🆓 免流节点
EOF
  chmod 0600 "${work_dir}/subscribe/base-template.yaml"
}

configure_nginx() {
  local work_dir="$1" http_port="$2" web_port="$3" listen_v6=""
  [[ -e /proc/net/if_inet6 ]] && listen_v6="    listen [::]:${http_port};"
  cat > "${work_dir}/nginx.conf" <<EOF
worker_processes auto;
pid ${work_dir}/nginx.pid;
error_log /var/log/nginx/sb-user-error.log warn;
events { worker_connections 1024; }
http {
  include /etc/nginx/mime.types;
  default_type application/octet-stream;
  server_tokens off;
  sendfile on;
  keepalive_timeout 65;
  gzip on;
  gzip_comp_level 5; gzip_min_length 256; gzip_vary on;
  gzip_types text/plain text/css application/javascript application/json text/yaml application/xml image/svg+xml;
  upstream sb_user_web {
    server 127.0.0.1:${web_port};
    keepalive 16;
  }
  server {
    listen ${http_port};
${listen_v6}
    server_name _;
    client_max_body_size 64k;
    access_log off;
    location ~ "^/user/[a-f0-9]{64}/(campus|normal|proxies|direct-rules)$" {
      proxy_pass http://sb_user_web;
      proxy_http_version 1.1;
      proxy_set_header Connection "";
      proxy_connect_timeout 5s; proxy_read_timeout 30s; proxy_send_timeout 30s;
      proxy_next_upstream error timeout http_502 http_503;
      proxy_next_upstream_tries 2;
      proxy_set_header Host \$host;
      proxy_set_header X-Real-IP \$remote_addr;
      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto \$scheme;
      proxy_redirect off;
    }
    location ^~ /admin/static/ {
      alias ${work_dir}/web/;
      autoindex off;
      expires 1h;
      add_header Cache-Control "public, max-age=3600";
      add_header X-Content-Type-Options "nosniff";
      add_header Referrer-Policy "no-referrer";
    }
    location ~ "^/admin(?:/(?:login/[a-f0-9]{64}|static/[A-Za-z0-9_./-]+|api(?:/.*)?))?/?$" {
      proxy_pass http://sb_user_web;
      proxy_http_version 1.1;
      proxy_set_header Connection "";
      proxy_connect_timeout 10s; proxy_read_timeout 180s; proxy_send_timeout 180s;
      proxy_next_upstream error timeout http_502 http_503;
      proxy_next_upstream_tries 2;
      proxy_set_header Host \$host;
      proxy_set_header X-Real-IP \$remote_addr;
      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto \$scheme;
      proxy_redirect off;
    }
    location / { return 404; }
  }
}
EOF
  nginx -t -c "${work_dir}/nginx.conf"
}

write_core_systemd_units() {
  local work_dir="$1"
  systemctl disable --now nginx.service >/dev/null 2>&1 || true
  cat > /etc/systemd/system/sing-box.service <<EOF
[Unit]
Description=sing-box proxy service
After=network-online.target nss-lookup.target
Wants=network-online.target
[Service]
Type=simple
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW
ExecStart=${work_dir}/sing-box run -C ${work_dir}/conf
ExecReload=/bin/kill -HUP \$MAINPID
Restart=on-failure
RestartSec=3s
LimitNOFILE=infinity
[Install]
WantedBy=multi-user.target
EOF
  cat > /etc/systemd/system/sb-user-nginx.service <<EOF
[Unit]
Description=NEU Campus IPv6 Free Panel Nginx Reverse Proxy
After=network-online.target sb-user-web.service
Wants=network-online.target sb-user-web.service
[Service]
Type=forking
PIDFile=${work_dir}/nginx.pid
ExecStartPre=/usr/sbin/nginx -t -c ${work_dir}/nginx.conf
ExecStart=/usr/sbin/nginx -c ${work_dir}/nginx.conf
ExecReload=/usr/sbin/nginx -c ${work_dir}/nginx.conf -s reload
ExecStop=/usr/sbin/nginx -c ${work_dir}/nginx.conf -s quit
Restart=on-failure
RestartSec=3s
[Install]
WantedBy=multi-user.target
EOF
}
