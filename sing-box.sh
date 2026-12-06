#!/usr/bin/env bash
# Based on SkYFly2233/NEU-campus-free and fscarmen/sing-box (GNU GPL v3.0).
# Modified by xing-chen29 (2026-12-06) for xing-chen29/NEU-campus-ipv6-free-panel.
# Licensed under GNU GPL v3.0 (see LICENSE and NOTICE).

# 当前脚本版本号
VERSION='v1.8.6-campus (2026.09.11)'

# Github 反代加速代理
GITHUB_PROXY=('https://hub.glowp.xyz/' 'https://proxy.vvvv.ee/')

# 各变量默认值
TEMP_DIR='/tmp/sing-box'
WORK_DIR='/etc/sing-box'
FIREWALL_STATE_DIR="${WORK_DIR}/firewall"
SERVICE_FIREWALL_STATE_FILE="${FIREWALL_STATE_DIR}/service_ports.list"
START_PORT_DEFAULT='8881'
MIN_PORT=100
MAX_PORT=65520
MIN_HOPPING_PORT=10000
MAX_HOPPING_PORT=65535
TLS_SERVER_DEFAULT=addons.mozilla.org
PROTOCOL_LIST=("XTLS + reality" "hysteria2" "tuic" "ShadowTLS" "shadowsocks" "trojan" "vmess + ws" "vless + ws + tls" "H2 + reality" "gRPC + reality" "AnyTLS" "naive")
NODE_TAG=("xtls-reality" "hysteria2" "tuic" "ShadowTLS" "shadowsocks" "trojan" "vmess-ws" "vless-ws-tls" "h2-reality" "grpc-reality" "anytls" "naive")
CONSECUTIVE_PORTS=${#PROTOCOL_LIST[@]}
CDN_DOMAIN=("skk.moe" "ip.sb" "time.is" "cfip.xxxxxxxx.tk" "bestcf.top" "cdn.2020111.xyz" "xn--b6gac.eu.org" "cf.090227.xyz")
SUBSCRIBE_TEMPLATE="https://raw.githubusercontent.com/fscarmen/client_template/main"
SCRIPT_UPDATE_URL="https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/main/sing-box.sh"
DEFAULT_NEWEST_VERSION='1.14.0-beta.13'
FINGER_PRINT='chrome'
STEP_NUM=0      # 当前步骤编号（安装流程中动态递增）
TOTAL_STEPS=''  # 总步骤数（协议确定后动态计算）
DETECTED_IPS=() # 检测到的本机所有静态 IPv4/IPv6 地址
SERVER_IPS=()   # 用户确认后的连接目标 IP 列表（多 IP）
CAMPUS_DIRECT_CIDR="202.118.0.0/19,202.199.0.0/20,210.30.192.0/20,219.216.64.0/18,58.154.160.0/19,58.154.192.0/18,118.202.0.0/19,118.202.32.0/20"   # 校园网内网直连网段（默认，可用 --CAMPUS_DIRECT_CIDR 覆盖）
CAMPUS_DIRECT_DOMAINS='' # 域名白名单：白名单及其子域名直连（逗号分隔，可用 --CAMPUS_DIRECT_DOMAINS 覆盖）
CAMPUS_DIRECT_DOMAINS_EXPLICIT=false
SUBSCRIBE_TOKEN='' # 订阅 URL 的独立随机凭据；不复用节点 UUID

export DEBIAN_FRONTEND=noninteractive

cleanup_temp() {
  rm -rf "$TEMP_DIR"
}

trap cleanup_temp EXIT
trap 'cleanup_temp; printf "\n"; exit 1' INT QUIT TERM

mkdir -p "$TEMP_DIR"

E[0]="Language:\n 1. English (default) \n 2. 简体中文"
C[0]="${E[0]}"
E[1]="1. Add Clash subscription usage progress headers and a configurable 4 TB monthly server quota; 2. provide an administrator web console and SQLite-backed Hysteria2/TUIC per-user accounting; 3. add a two-protocol-only quick installer; 4. safely back up and remove an old Sing-box installation before a clean reinstall"
C[1]="1. 新增 Clash 订阅已用/总量进度条和默认 4 TB 的可调服务器月流量; 2. 提供管理员网页与 SQLite Hysteria2/TUIC 多用户合并统计; 3. 新增仅安装这两种协议的极速安装; 4. 重装前自动备份并卸载旧 Sing-box"
E[2]="Downloading Sing-box. Please wait a seconds ..."
C[2]="下载 Sing-box 中，请稍等 ..."
E[3]="Input errors up to 5 times.The script is aborted."
C[3]="输入错误达5次,脚本退出"
E[4]="UUID should be 36 characters, please re-enter (\${UUID_ERROR_TIME} times remaining):"
C[4]="UUID 应为36位字符,请重新输入 (剩余\${UUID_ERROR_TIME}次):"
E[5]="The script supports Debian, Ubuntu, CentOS, Alpine, Armbian, Fedora or Arch systems only. Feedback: [https://github.com/fscarmen/sing-box/issues]"
C[5]="本脚本只支持 Debian、Ubuntu、CentOS、Alpine、Armbian、Fedora 或 Arch 系统,问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[6]="Curren operating system is \$SYS.\\\n The system lower than \$SYSTEM \${MAJOR[int]} is not supported. Feedback: [https://github.com/fscarmen/sing-box/issues]"
C[6]="当前操作是 \$SYS\\\n 不支持 \$SYSTEM \${MAJOR[int]} 以下系统,问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[7]="Install dependence-list:"
C[7]="安装依赖列表:"
E[8]="All dependencies already exist and do not need to be installed additionally."
C[8]="所有依赖已存在，不需要额外安装"
E[9]="Whether to upgrade [y/N] (default is N):"
C[9]="是否升级 [y/N] (默认为 N):"
E[10]="Please enter server address, IP or domain (Default: \${SERVER_IP_DEFAULT}):"
C[10]="请输入服务器地址（IP 或域名）(默认为: \${SERVER_IP_DEFAULT}):"
E[11]="Please enter the starting port number. Must be \${MIN_PORT} - \${MAX_PORT}, consecutive \${NUM} free ports are required (Default: \${START_PORT_DEFAULT}):"
C[11]="请输入开始的端口号，必须是 \${MIN_PORT} - \${MAX_PORT}，需要连续\${NUM}个空闲的端口 (默认为: \${START_PORT_DEFAULT}):"
E[12]="Please enter UUID (Default: \${UUID_DEFAULT}):"
C[12]="请输入 UUID (默认为: \${UUID_DEFAULT}):"
E[13]="Please enter the node name. (Default: \${NODE_NAME_DEFAULT}):"
C[13]="请输入节点名称 (默认为: \${NODE_NAME_DEFAULT}):"
E[14]="API check failed, using SagerNet URL as default. (Warning: rule_set may not exist)"
C[14]="API 校验失败，默认使用 SagerNet 地址。(警告: 规则集可能不存在)"
E[15]="Sing-box script has not been installed yet."
C[15]="Sing-box 脚本还没有安装"
E[16]="Sing-box is completely uninstalled."
C[16]="Sing-box 已彻底卸载"
E[17]="Version"
C[17]="脚本版本"
E[18]="New features"
C[18]="功能新增"
E[19]="System infomation"
C[19]="系统信息"
E[20]="Operating System"
C[20]="当前操作系统"
E[21]="Kernel"
C[21]="内核"
E[22]="Architecture"
C[22]="处理器架构"
E[23]="Virtualization"
C[23]="虚拟化"
E[24]="Choose:"
C[24]="请选择:"
E[25]="Curren architecture \$(uname -m) is not supported. Feedback: [https://github.com/fscarmen/sing-box/issues]"
C[25]="当前架构 \$(uname -m) 暂不支持,问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[26]="Not install"
C[26]="未安装"
E[27]="close"
C[27]="关闭"
E[28]="open"
C[28]="开启"
E[29]="View links (sb -n)"
C[29]="查看节点信息 (sb -n)"
E[30]="Listen ports  (current: \${VAL_ITEM})"
C[30]="监听端口  (当前: \${VAL_ITEM})"
E[31]="Sync Sing-box to the latest version (sb -v)"
C[31]="同步 Sing-box 至最新版本 (sb -v)"
E[32]="Upgrade kernel, turn on BBR, change Linux system (sb -b)"
C[32]="升级内核、安装BBR、DD脚本 (sb -b)"
E[33]="Uninstall (sb -u)"
C[33]="卸载 (sb -u)"
E[34]="Install Sing-box"
C[34]="安装 Sing-box"
E[35]="Exit"
C[35]="退出"
E[36]="Please enter the correct number"
C[36]="请输入正确数字"
E[37]="successful"
C[37]="成功"
E[38]="failed"
C[38]="失败"
E[39]="Sing-box is not installed and cannot change the Argo tunnel."
C[39]="Sing-box 未安装，不能更换 Argo 隧道"
E[40]="Sing-box local verion: \$LOCAL\\\t The newest verion: \$ONLINE"
C[40]="Sing-box 本地版本: \$LOCAL\\\t 最新版本: \$ONLINE"
E[41]="No upgrade required."
C[41]="不需要升级"
E[42]="Downloading the latest version Sing-box failed, script exits. Feedback:[https://github.com/fscarmen/sing-box/issues]"
C[42]="下载最新版本 Sing-box 失败，脚本退出，问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[43]="The script must be run as root, you can enter sudo -i and then download and run again. Feedback:[https://github.com/fscarmen/sing-box/issues]"
C[43]="必须以root方式运行脚本，可以输入 sudo -i 后重新下载运行，问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[44]="Ports are in used:  \${IN_USED[*]}"
C[44]="正在使用中的端口: \${IN_USED[*]}"
E[45]="Current custom route rules:"
C[45]="当前自定义路由规则:"
E[46]="Warp / warp-go was detected to be running. Please enter the correct server address (IP or domain):"
C[46]="检测到 warp / warp-go 正在运行，请输入确认的服务器地址（IP 或域名）:"
E[47]="No server ip, script exits. Feedback:[https://github.com/fscarmen/sing-box/issues]"
C[47]="没有 server ip，脚本退出，问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[48]="Client Fingerprint  (current: \${VAL_ITEM})"
C[48]="客户端指纹  (当前: \${VAL_ITEM})"
E[49]="Select more protocols to install (e.g. hgbd). The order of the port numbers of the protocols is related to the ordering of the multiple choices:\n a. all (default)"
C[49]="多选需要安装协议(比如 hgbd)，协议的端口号次序与多选的排序有关:\n a. all (默认)"
E[50]="Please enter the \$TYPE domain name:"
C[50]="请输入 \$TYPE 域名:"
E[51]="Please select or input client fingerprint:\n 1. chrome (default)\n 2. firefox\n Or input custom value:"
C[51]="请选择或输入客户端指纹:\n 1. chrome (默认)\n 2. firefox\n 或直接输入自定义值:"
E[52]="Please set the ip [\${WS_SERVER_IP_SHOW}] to domain [\${TYPE_HOST_DOMAIN}], and set the origin rule to [\${TYPE_PORT_WS}] in Cloudflare."
C[52]="请在 Cloudflare 绑定 [\${WS_SERVER_IP_SHOW}] 的域名为 [\${TYPE_HOST_DOMAIN}], 并设置 origin rule 为 [\${TYPE_PORT_WS}]"
E[53]="Please select or enter the preferred address (domain / IPv4 / [IPv6], optional :port), the default is \${CDN_DOMAIN[0]}:"
C[53]="请选择或者填入优选地址（域名 / IPv4 / [IPv6]，可选 :端口），默认为 \${CDN_DOMAIN[0]}:"
E[54]="Configuration check failed, new version \$ONLINE is incompatible with current config."
C[54]="配置文件检查失败，新版本 \$ONLINE 与当前配置不兼容"
E[55]="The script runs today: \$TODAY. Total: \$TOTAL"
C[55]="脚本当天运行次数: \$TODAY，累计运行次数: \$TOTAL"
E[56]="Invalid fingerprint format."
C[56]="无效的指纹格式"
E[57]="Selecting the ws return method:\n 1. Argo (default)\n 2. Origin rules"
C[57]="选择 ws 的回源方式:\n 1. Argo (默认)\n 2. Origin rules"
E[58]="Memory Usage"
C[58]="内存占用"
E[59]="Install ArgoX scripts (argo + xray) [https://github.com/fscarmen/argox]"
C[59]="安装 ArgoX 脚本 (argo + xray) [https://github.com/fscarmen/argox]"
E[60]="The order of the selected protocols and ports is as follows:"
C[60]="选择的协议及端口次序如下:"
E[61]="There are no replaceable Argo tunnels."
C[61]="没有可更换的Argo 隧道"
E[62]="Add / Remove protocols (sb -r)"
C[62]="增加 / 删除协议 (sb -r)"
E[63]="Close Realm"
C[63]="关闭 Realm"
E[64]="Please select the protocols to be removed (multiple selections possible. Press Enter to skip):"
C[64]="请选择需要删除的协议（可以多选，回车跳过）:"
E[65]="Open Realm"
C[65]="开启 Realm"
E[66]="Please select the protocols to be added (multiple choices possible. Press Enter to skip):"
C[66]="请选择需要增加的协议（可以多选，回车跳过）:"
E[67]="Bind network interface  (current: \${VAL_ITEM:-default})"
C[67]="指定网络出口  (当前: \${VAL_ITEM:-默认})"
E[68]="Press [n] if there is an error, other keys to continue:"
C[68]="如有错误请按 [n]，其他键继续:"
E[69]="Install sba scripts (argo + sing-box) [https://github.com/fscarmen/sba]"
C[69]="安装 sba 脚本 (argo + sing-box) [https://github.com/fscarmen/sba]"
E[70]="Please enter the reality private key (privateKey), skip to generate randomly:"
C[70]="请输入 reality 的密钥(privateKey)，跳过则随机生成:"
E[71]="Create shortcut [ sb ] successfully."
C[71]="创建快捷 [ sb ] 指令成功!"
E[72]="Path to each client configuration file: ${WORK_DIR}/subscribe/\n The full template can be found at:\n https://github.com/chika0801/sing-box-examples/tree/main/Tun"
C[72]="各客户端配置文件路径: ${WORK_DIR}/subscribe/\n 完整模板可参照:\n https://github.com/chika0801/sing-box-examples/tree/main/Tun"
E[73]=""
C[73]=""
E[74]="Keep protocols"
C[74]="保留协议"
E[75]="Add protocols"
C[75]="新增协议"
E[76]="Install TCP brutal"
C[76]="安装 TCP brutal"
E[77]="Please select network interface:"
C[77]="请选择网络接口:"
E[78]="1. Default (not specified)"
C[78]="1. 默认（不指定）"
E[79]="Please enter the port number of nginx. Must be \${MIN_PORT} - \${MAX_PORT} (Default: \${PORT_NGINX_DEFAULT}):"
C[79]="请输入 nginx 端口号，必须是 \${MIN_PORT} - \${MAX_PORT} (默认为: \${PORT_NGINX_DEFAULT}):"
E[80]="subscribe"
C[80]="订阅"
E[81]="Adaptive Clash / V2rayN / Throne / ShadowRocket / SFI / SFA / SFM Clients"
C[81]="自适应 Clash / V2rayN / Throne / ShadowRocket / SFI / SFA / SFM 客户端"
E[82]="template"
C[82]="模版"
E[83]="Whether to uninstall Nginx [y/N] (default is N):"
C[83]="是否卸载 Nginx [y/N] (默认为 N):"
E[84]="Bound interface updated to: "
C[84]="绑定接口已更新为: "
E[85]="Please enter Argo Token, Argo Json or Cloudflare API\n\n [*] Token: Visit https://dash.cloudflare.com/ , Zero Trust > Networks > Connectors > Create a tunnel > Select Cloudflared\n\n [*] Json: Users can easily obtain it through the following website: https://fscarmen.cloudflare.now.cc\n\n [*] Cloudflare API: Visit https://dash.cloudflare.com/profile/api-tokens > Create Token > Create Custom Token > Add the following permissions:\n - Account > Cloudflare One Connectors: cloudflared > Edit\n - Zone > DNS > Edit\n\n - Account Resources: Include > Required Account\n - Zone Resources: Include > Specific zone > Argo Root Domain"
C[85]="请输入 Argo Token, Argo Json 或者 Cloudflare API\n\n [*] Token: 访问 https://dash.cloudflare.com/ ，Zero Trust > 网络 > 连接器 > 创建隧道 > 选择 Cloudflared\n\n [*] Json: 用户通过以下网站轻松获取: https://fscarmen.cloudflare.now.cc\n\n [*] Cloudflare API: 访问 https://dash.cloudflare.com/profile/api-tokens > 创建令牌 > 创建自定义令牌 > 添加以下权限:\n - 帐户 > Cloudflare One连接器: Cloudflared > 编辑\n - 区域 > DNS > 编辑\n\n - 帐户资源: 包括 > 所需账户\n - 区域资源: 包括 > 特定区域 > 所需域名"
E[86]="Argo authentication message does not match the rules, neither Token nor Json, script exits. Feedback:[https://github.com/fscarmen/sba/issues]"
C[86]="Argo 认证信息不符合规则，既不是 Token，也是不是 Json，脚本退出，问题反馈:[https://github.com/fscarmen/sba/issues]"
E[87]="Please input the Argo domain (Default is temporary domain if left blank):"
C[87]="请输入 Argo 域名 (如果没有，可以跳过以使用 Argo 临时域名):"
E[88]="Please input the Argo domain (cannot be empty):"
C[88]="请输入 Argo 域名 (不能为空):"
E[89]="( Additional dependencies: nginx )"
C[89]="( 额外依赖: nginx )"
E[90]="Argo tunnel is: \$ARGO_TYPE\\\n The domain is: \$ARGO_DOMAIN"
C[90]="Argo 隧道类型为: \$ARGO_TYPE\\\n 域名是: \$ARGO_DOMAIN"
E[91]="Argo tunnel type:\n 1. Try\n 2. Token or Json. Including created through Cloudflare API"
C[91]="Argo 隧道类型:\n 1. Try\n 2. Token 或者 Json，包括通过 Cloudflare API 创建"
E[92]="Change the Argo tunnel (sb -t)"
C[92]="更换 Argo 隧道 (sb -t)"
E[93]="Can't get the temporary tunnel domain, script exits. Feedback:[https://github.com/fscarmen/sing-box/issues]"
C[93]="获取不到临时隧道的域名，脚本退出，问题反馈:[https://github.com/fscarmen/sing-box/issues]"
E[94]="Please bind [\${ARGO_DOMAIN}] tunnel TYPE to HTTP and URL to [localhost:\${PORT_NGINX}] in Cloudflare."
C[94]="请在 Cloudflare 绑定 [\${ARGO_DOMAIN}] 隧道 TYPE 为 HTTP，URL 为 [localhost:\${PORT_NGINX}]"
E[95]="Hot reload successful (PID unchanged: \$MAINPID)"
C[95]="热加载成功（PID 未变: \$MAINPID）"
E[96]="netfilter-persistent is not started, PortHopping forwarding rules cannot be persisted. Reboot the system, the rules will be invalidated, please manually execute [netfilter-persistent save], continue the script does not affect the subsequent configuration."
C[96]="netfilter-persistent未启动，PortHopping转发规则无法持久化，重启系统，规则将会失效，请手动执行 [netfilter-persistent save],继续运行脚本不影响后续配置"
E[97]="Port Hopping/Multiple: Users sometimes report that their ISPs block or throttle persistent UDP connections. However, these restrictions often only apply to the specific port being used. Port hopping can be used as a workaround for this situation. This function needs to occupy multiple ports, please make sure that these ports are not listening to other services. \n Tip1: The number of ports should not be too many, the recommended number is about 1000, the minimum value: $MIN_HOPPING_PORT, the maximum value: $MAX_HOPPING_PORT.\n Tip2: nat machines have a limited number of ports to listen on, usually 20-30. If setting ports out of the nat range will cause the node to not work, please use with caution!\n This function is not used by default."
C[97]="端口跳跃/多端口(Port Hopping)介绍: 用户有时报告运营商会阻断或限速 UDP 连接。不过，这些限制往往仅限单个端口。端口跳跃可用作此情况的解决方法。该功能需要占用多个端口，请保证这些端口没有监听其他服务\n Tip1: 端口选择数量不宜过多，推荐1000个左右，最小值:$MIN_HOPPING_PORT，最大值: $MAX_HOPPING_PORT\n Tip2: nat 鸡由于可用于监听的端口有限，一般为20-30个。如设置了不开放的端口会导致节点不通，请慎用！\n 默认不使用该功能"
E[98]="Enter the port range, e.g. 50000:51000. Leave blank to disable:"
C[98]="请输入端口范围，例如 50000:51000，如要禁用请留空:"
E[99]="The \${SING_BOX_SCRIPT} is detected to be installed. Script exits."
C[99]="检测到已安装 \${SING_BOX_SCRIPT}，脚本退出!"
E[100]="Can't get the official latest version. Script exits."
C[100]="获取不到官方的最新版本，脚本退出!"
E[101]="Failed to update configuration. Please check manually. Suggestion: reinstall script"
C[101]="更新配置后仍然无法检查成功，建议重装脚本"
E[102]="Backing up old version sing-box to ${WORK_DIR}/sing-box.bak"
C[102]="已备份旧版本 sing-box 到 ${WORK_DIR}/sing-box.bak"
E[103]="New version \$ONLINE is running successfully, backup file deleted"
C[103]="新版本 \$ONLINE 运行成功，已删除备份文件"
E[104]="New version failed to run \$ONLINE, restoring old version \$LOCAL ..."
C[104]="新版本 \$ONLINE 运行失败，正在恢复旧版本 \$LOCAL ..."
E[105]="Successfully restored old version \$LOCAL"
C[105]="已成功恢复旧版本 \$LOCAL"
E[106]="Failed to restore old version \$LOCAL, please check manually"
C[106]="恢复旧版本 \$LOCAL 失败，请手动检查"
E[107]="Sing-box is not installed and cannot change the CDN."
C[107]="Sing-box 未安装，不能更换 CDN"
E[108]="Enable subscription"
C[108]="开启订阅"
E[109]="Disable subscription"
C[109]="关闭订阅"
E[110]="Port hopping is enabled. Enabling Realm will disable port hopping. Continue? [y/N] (default N):"
C[110]="端口跳跃已开启，启用 Realm 将关闭端口跳跃。是否继续？[y/N]（默认 N）:"
E[111]="Update base configuration? (Node configs will remain unaffected; only log, outbounds, endpoints, route, experimental, dns, ntp, http_clients, etc., will be reset) [Y/n]:"
C[111]="是否更新基础配置？（不影响节点配置，仅重置 log、outbounds、endpoints、route、experimental、dns、ntp、http_clients）[Y/n]:"
E[112]="Change complete"
C[112]="修改完成"
E[113]="Failed to change CDN, using random privateKey"
C[113]="privateKey 格式失败次数过多，已使用随机私钥"
E[114]="Invalid privateKey format: expected a 43-character base64url-encoded string."
C[114]="privateKey 私钥格式错误，应该为 43位 base64url 编码"
E[115]="Quick install Hysteria2 + TUIC only (strict multi-user subscription) (bash sing-box.sh -k)"
C[115]="极速安装 Hysteria2 + TUIC（仅这两种协议 + 严格多用户订阅）(bash sing-box.sh -l)"
E[116]="Failed to generate publicKey from privateKey, using random privateKey"
C[116]="从 privateKey 生成 publicKey 失败，将使用随机公私钥"
E[117]="Continue with quick fast tunnel"
C[117]="使用临时隧道继续"
E[118]="Please enter [Token, Json, API] value:"
C[118]="请输入 [Token, Json, API] 的值:"
E[119]="Using Cloudflare API to create Tunnel and handle DNS config..."
C[119]="使用 Cloudflare API 创建 Tunnel 和处理 DNS 配置..."
E[120]="Found existing tunnel with the same name. Tunnel ID: \$EXISTING_TUNNEL_ID. Status: \$EXISTING_TUNNEL_STATUS. Overwrite? [Y/n] (default is Y):"
C[120]="发现同名隧道已创建，隧道 ID: \$EXISTING_TUNNEL_ID，状态: \$EXISTING_TUNNEL_STATUS。是否覆盖? [Y/n] (默认为 Y):"
E[121]="Change node configuration (sb -d)"
C[121]="修改节点配置 (sb -d)"
E[122]="Invalid access token. Please roll at https://dash.cloudflare.com/profile/api-tokens to re-generate."
C[122]="Token 访问令牌无效。请在 https://dash.cloudflare.com/profile/api-tokens 轮转，以重新获取"
E[123]="Token zone resource failed. The tunnel root domain and the authorized domain of the token are inconsistent. Please go to https://dash.cloudflare.com/profile/api-tokens to re-authorize."
C[123]="Token 区域资源获取失败，隧道的根域名和 Token 授权的域名不一致，请到 https://dash.cloudflare.com/profile/api-tokens 检查"
E[124]="API does not have enough permissions. Please check at https://dash.cloudflare.com/profile/api-tokens\n\n [*] Token: Visit https://dash.cloudflare.com/ , Zero Trust > Networks > Connectors > Create a tunnel > Select Cloudflared\n\n [*] Json: Users can easily obtain it through the following website: https://fscarmen.cloudflare.now.cc\n\n [*] Cloudflare API: Visit https://dash.cloudflare.com/profile/api-tokens > Create Token > Create Custom Token > Add the following permissions:\n - Account > Cloudflare One Connectors: cloudflared > Edit\n - Zone > DNS > Edit\n\n - Account Resources: Include > Required Account\n - Zone Resources: Include > Specific zone > Argo Root Domain"
C[124]="API 没有足够权限，请在 https://dash.cloudflare.com/profile/api-tokens 检查 Token 权限配置\n\n [*] Token: 访问 https://dash.cloudflare.com/ ，Zero Trust > 网络 > 连接器 > 创建隧道 > 选择 Cloudflared\n\n [*] Json: 用户通过以下网站轻松获取: https://fscarmen.cloudflare.now.cc\n\n [*] Cloudflare API: 访问 https://dash.cloudflare.com/profile/api-tokens > 创建令牌 > 创建自定义令牌 > 添加以下权限:\n - 帐户 > Cloudflare One连接器: Cloudflared > 编辑\n - 区域 > DNS > 编辑\n\n - 帐户资源: 包括 > 所需账户\n - 区域资源: 包括 > 特定区域 > 所需域名"
E[125]="API execution failed. Response: \$RESPONSE"
C[125]="执行 API 失败，返回: \$RESPONSE"
E[126]="Network request URL structure is wrong. Missing Zone ID"
C[126]="网络请求地址（URL）结构不对，缺少 Zone ID"
E[127]="Please select what to modify:"
C[127]="请选择修改项目:"
E[128]="Preferred CDN  (current: \${VAL_ITEM})"
C[128]="优选域名/IP  (当前: \${VAL_ITEM})"
E[129]="Reality SNI  (current: \${VAL_ITEM})"
C[129]="Reality SNI  (当前: \${VAL_ITEM})"
E[130]="Node name  (current: \${VAL_ITEM})"
C[130]="节点名称  (当前: \${VAL_ITEM})"
E[131]="UUID / Password  (current: \${VAL_ITEM})"
C[131]="UUID / 密码  (当前: \${VAL_ITEM})"
E[132]="Server address  (current: \${VAL_ITEM})"
C[132]="服务器地址  (当前: \${VAL_ITEM})"
E[133]="Invalid server address (IPv4 / IPv6 / domain)"
C[133]="服务器地址格式错误（IPv4 / IPv6 / 域名）"
E[134]="Please enter new value (press Enter to skip):"
C[134]="请输入新值 (回车跳过):"
E[135]="No change was made."
C[135]="未做任何修改"
E[136]="Installed protocols."
C[136]="已安装的协议"
E[137]="Uninstalled protocols."
C[137]="未安装的协议"
E[138]="Confirm all protocols for reloading."
C[138]="确认重装的所有协议"
E[139]="Hysteria2 Port Hopping  (current: \${HY2_PORT_HOPPING_RANGE:-disabled}) [leave blank to disable]"
C[139]="Hysteria2 端口跳跃  (当前: \${HY2_PORT_HOPPING_RANGE:-禁用}) [留空则禁用]"
E[140]="Hysteria2 bandwidth  (current: up \${HY2_UP_NOW} Mbps, down \${HY2_DOWN_NOW} Mbps)"
C[140]="Hysteria2 带宽  (当前: 上行 \${HY2_UP_NOW} Mbps, 下行 \${HY2_DOWN_NOW} Mbps)"
E[141]="Please enter Hysteria2 client upload speed in Mbps (e.g. 200):"
C[141]="请输入 Hysteria2 客户端上行速率 Mbps（纯数字，如 200）:"
E[142]="Please enter Hysteria2 client download speed in Mbps (e.g. 1000):"
C[142]="请输入 Hysteria2 客户端下行速率 Mbps（纯数字，如 1000）:"
E[143]="Invalid input, please enter a positive integer."
C[143]="输入无效，请输入正整数。"
E[144]="UFW was detected. PortHopping forwarding rules will be managed by UFW, and iptables / netfilter-persistent will not be installed."
C[144]="检测到 UFW。PortHopping 转发规则将由 UFW 管理，不再安装 iptables / netfilter-persistent"
E[145]="UFW is not active. PortHopping forwarding rules were written, but you should manually enable UFW to make sure the policy is applied."
C[145]="UFW 未处于激活状态。PortHopping 转发规则已写入，但建议手动启用 UFW 以确保策略生效"
E[146]="Failed to update UFW PortHopping forwarding rules. Please check UFW configuration files manually."
C[146]="更新 UFW 的 PortHopping 转发规则失败，请手动检查 UFW 配置文件"
E[147]="Hysteria2 Realm is useful for China-back routing or machines without public inbound access. It is not recommended when the server already has a public inbound IP/port. Enable Realm? [y/N] (default is N):"
C[147]="Hysteria2 Realm 适用于回国或者没有公网入口的机器；有公网入口时不建议使用。是否启用？[y/N] (默认为 N):"
E[148]="WARP-assisted hole punching is useful in strict NAT environments. When direct hole punching fails, Cloudflare WARP can provide a CF egress path to improve success. Enable it? [y/N]:"
C[148]="WARP 辅助打洞（适用于 NAT 严格环境）：当 NAT 类型较严格（如对称 NAT）导致直连打洞失败时，可借助 Cloudflare WARP 获取一个 CF 出口 IP 作为中转，提升打洞成功率。是否启用？[y/N]:"
E[149]="Invalid domain format: \${DOMAIN}"
C[149]="无效的域名格式: \${DOMAIN}"
E[150]="Custom warp-ep outbounds rules  (rules: \${CUSTOM_ROUTE_COUNT:-0})"
C[150]="自定义 warp-ep 出站路由规则  (规则数: \${CUSTOM_ROUTE_COUNT:-0})"
E[151]="1. Add rule\n 2. View rules\n 3. Delete rule\n 0. Back"
C[151]="1. 添加规则\n 2. 查看规则\n 3. 删除规则\n 0. 返回"
E[152]="Select rule type:\\n 1. domain_suffix\\n 2. rule_set"
C[152]="选择规则类型:\\n 1. domain_suffix (域名后缀)\\n 2. rule_set (规则集)"
E[153]="Enter domain suffix (comma-separated, e.g. google.com,telegram.org):"
C[153]="输入域名后缀 (逗号分隔，如 google.com,telegram.org):"
E[154]="Enter rule_set name (comma-separated, e.g. geosite-google,geosite-telegram):"
C[154]="输入规则集名称 (逗号分隔，如 geosite-google,geosite-telegram):"
E[155]="Matched custom route rules will use warp-ep outbound."
C[155]="命中的自定义路由规则将使用 warp-ep 出站。"
E[156]="Rule set \"\${RULE_NAME}\" not found in SagerNet or MetaCubeX repositories. Please re-enter:"
C[156]="规则集 \"\${RULE_NAME}\" 在 SagerNet 和 MetaCubeX 仓库中均未找到，请重新输入:"
E[157]="Custom route rule added successfully."
C[157]="自定义路由规则添加成功。"
E[158]="No custom route rules configured."
C[158]="未配置自定义路由规则。"
E[159]="Enter warp-ep outbound rule number(s) to delete (comma-separated):"
C[159]="输入要删除的 warp-ep 出站规则编号 (逗号分隔):"
E[160]="Custom route rule(s) deleted."
C[160]="自定义路由规则已删除。"
E[161]="Port modification mode:\n 1. Modify start port (protocols occupy sequential ports, default)\n 2. Set an independent port for each protocol"
C[161]="端口修改方式:\n 1. 修改开始端口（各协议按顺序占用，默认）\n 2. 修改为各协议独立端口"
E[162]="Select the protocols whose ports to change (multi-select, e.g. bcf; asked in the same order as typed; blank = nothing to change):\n a. all (default)"
C[162]="多选需要修改端口的协议（如 bcf，询问顺序与输入顺序一致，留空表示不修改）:\n a. all (默认)"
E[163]="Enter the new port for \${PROTO} (current: \${PORT}, leave blank to keep):"
C[163]="请输入「\${PROTO}」的新端口 (当前: \${PORT}，留空保持不变):"
E[164]="Listening ports (current: \${PORTS})"
C[164]="监听端口 (当前: \${PORTS})"
E[165]="Ports unchanged, nothing to modify."
C[165]="端口未变化，未做任何修改。"
E[166]="Port \${PORT} is occupied by another protocol or service."
C[166]="端口 \${PORT} 已被其他协议或服务占用。"
E[167]="Port change preview:"
C[167]="端口变更预览:"
E[168]="Apply the changes [y/N] (default N):"
C[168]="是否应用以上修改 [y/N] (默认为 N):"
E[169]="\${PROTO}: \${OLD} -> \${NEW}"
C[169]="\${PROTO}: \${OLD} -> \${NEW}"
E[170]="Ports updated and hot-reloaded."
C[170]="端口已更新并已热加载。"
E[171]="Port \${PORT} is already in use by \${PROTO}."
C[171]="端口 \${PORT} 已被 \${PROTO} 使用。"
E[172]="\${LETTER}. \${PROTO} (\${PORT})"
C[172]="\${LETTER}. \${PROTO} (\${PORT})"
E[173]="Start port \${OLD_START} -> \${NEW_START}: \${NUM} protocol ports will become \${NEW_START} - \${NEW_END}."
C[173]="起始端口 \${OLD_START} -> \${NEW_START}: \${NUM} 个协议端口将变为 \${NEW_START} - \${NEW_END}。"
E[174]="Change WARP account"
C[174]="更换 WARP 账户"
E[175]="Select WARP account operation:\n 1. Register a new free account\n 2. Enter account info manually\n 0. Back"
C[175]="请选择 WARP 账户操作:\n 1. 重新注册免费账户\n 2. 手动输入信息\n 0. 返回"
E[176]="New account registration failed. Please try again later. The existing account is kept."
C[176]="注册新账户失败，请稍后再试。已保留原有账户。"
E[177]="Enter the WARP IPv6 address:"
C[177]="请输入 WARP IPv6 地址:"
E[178]="Enter the WARP private key:"
C[178]="请输入 WARP Private Key:"
E[179]="Enter WARP reserved values (format: 123,456,789):"
C[179]="请输入 WARP reserved 保留值（格式: 123,456,789）:"
E[180]="Invalid reserved format. Please enter 3 numbers like 123,456,789"
C[180]="reserved 格式错误，请输入 3 个数字，如 123,456,789"
E[181]="Checking configuration..."
C[181]="正在校验配置..."
E[182]="Change WARP endpoint"
C[182]="更换 warp endpoint"
E[183]="Realm is enabled. Enabling port hopping will disable Realm. Continue? [y/N] (default N):"
C[183]="Realm 已开启，启用端口跳跃将关闭 Realm。是否继续？[y/N]（默认 N）:"
E[184]="Invalid private key format. Please enter a 43-character base64 key ending with \"=\"."
C[184]="Private Key 格式错误，请输入 43 位 base64 密钥且以 \"=\" 结尾"
E[185]="New WARP endpoint:\n IPv6: \${ADDRESS6}\n Private Key: \${PRIVATE_KEY}\n Reserved: [\${R1}, \${R2}, \${R3}]"
C[185]="新 WARP 端点:\n IPv6: \${ADDRESS6}\n Private Key: \${PRIVATE_KEY}\n Reserved: [\${R1}, \${R2}, \${R3}]"
E[186]="Hysteria2 Realm and port hopping cannot be used together (choose one). Realm is for NAT VPS without public inbound access. If you enable Realm, port hopping will be skipped."
C[186]="Hysteria2 Realm 与端口跳跃不能同时使用（二选一）。Realm 适用于没有公网入站的 NAT 机器；启用 Realm 后将跳过端口跳跃。"
E[187]="Detected IP addresses (IPv4 / IPv6) on this server:"
C[187]="检测到本机以下 IP 地址（IPv4 / IPv6）:"
E[188]="Enter the number(s) of the IP(s) to REMOVE (space-separated, press Enter to keep all):"
C[188]="请输入要【去掉】的 IP 编号（多选用空格分隔，回车保留全部）:"
E[189]="You cannot remove all IPs. Keeping all detected IPs."
C[189]="不能去掉所有 IP，已保留全部检测到的 IP。"
E[190]="Static IPv6 (from NIC):"
C[190]="静态 IPv6（来自网卡）:"
E[191]="An existing Sing-box installation was detected. To prevent old services, ports, and configuration files from conflicting with this clean installation, it must be removed first."
C[191]="检测到已有 Sing-box 安装。为避免旧服务、端口和配置与新版冲突，必须先卸载旧安装后才能重新安装。"
E[192]="Back up, uninstall the existing Sing-box installation, and continue? [y/N] (default N):"
C[192]="是否备份并卸载旧 Sing-box 后继续安装？[y/N]（默认为 N）："
E[193]="The existing installation was kept. The script exited without changing it."
C[193]="已保留旧安装，脚本退出；现有代理配置没有被修改。"
E[194]="The old installation was backed up and removed. Continuing with the new installation."
C[194]="旧安装已经备份并卸载，继续安装新版。"
E[195]="A non-interactive installation detected an existing Sing-box. Run interactively and confirm removal, or pass --REINSTALL true after making a backup."
C[195]="无交互安装检测到已有 Sing-box。请改为交互运行并确认卸载，或在自行备份后添加 --REINSTALL true。"
E[196]="A Sing-box installation managed by another script was detected: ${FOREIGN_SINGBOX_REASON}."
C[196]="检测到由其他脚本管理的 Sing-box 安装：${FOREIGN_SINGBOX_REASON}。"
E[197]="Backup location:"
C[197]="备份位置："
E[198]="Initializing the Hysteria2/TUIC multi-user manager..."
C[198]="正在初始化 Hysteria2/TUIC 多用户管理器……"
E[199]="The Hysteria2/TUIC multi-user manager is ready."
C[199]="Hysteria2/TUIC 多用户管理器已经就绪。"
E[200]="Upgrade and keep users, used traffic, and subscription URLs (sb --UPGRADE)"
C[200]="升级并保留用户、已用流量和订阅地址 (sb --UPGRADE)"
E[201]="No user database was found. Upgrade was cancelled and the current installation was not changed."
C[201]="没有找到用户数据库，已取消升级，当前安装未被改动。"
E[202]="User data was copied aside. Sing-box will be reinstalled, then users, used traffic, certificates, and subscription URLs will be restored."
C[202]="用户数据已先复制出来。接下来会重装 Sing-box，然后恢复用户、已用流量、证书和订阅地址。"
E[203]="Users, used traffic, and subscription URLs have been restored."
C[203]="用户、已用流量和订阅地址已经恢复。"
E[204]="Preserve copy:"
C[204]="保留副本："
E[205]="Choose how to handle the existing installation:\n  1. Uninstall and reinstall. Users, used traffic, and subscription URLs will be lost.\n  2. Reinstall and keep users, used traffic, and subscription URLs.\n  0. Cancel. The current installation will not be changed.\nEnter a number [0-2] (default 0): "
C[205]="请选择如何处理已有安装：\n  1. 卸载并重新安装（用户、已用流量和订阅地址会失效）\n  2. 保留用户、已用流量和订阅地址后重新安装\n  0. 取消，不改动现有安装\n请输入编号 [0-2]（默认为 0）："

# 自定义字体彩色，read 函数
warning() { echo -e "\033[31m\033[01m$*\033[0m"; }  # 红色
error() { echo -e "\033[31m\033[01m$*\033[0m" && exit 1; } # 红色
info() { echo -e "\033[32m\033[01m$*\033[0m"; }   # 绿色
hint() { echo -e "\033[33m\033[01m$*\033[0m"; }   # 黄色
reading() { read -rp "$(info "$1")" "$2"; }

# 预处理：扫描 E/C 数组，把含 $ 的条目下标记录到关联数组，避免 text() 每次调用都启动 grep 子进程
declare -A TEXT_NEEDS_EVAL
for TEXT_I in "${!E[@]}"; do
  [[ "${E[${TEXT_I}]}" == *'$'* || "${C[${TEXT_I}]}" == *'$'* ]] && TEXT_NEEDS_EVAL[${TEXT_I}]=1
done
unset TEXT_I

# text <index>：输出当前语言对应的字符串，含 $ 变量的条目用 eval 展开，其余直接 printf
text() {
  local -n TEXT_ARR="${L}"        # nameref 指向 E 或 C，零子进程
  local TEXT_VAL="${TEXT_ARR[$*]}"
  if [[ -n "${TEXT_NEEDS_EVAL[$*]}" ]]; then
    eval "printf '%s' \"${TEXT_VAL}\""
  else
    printf '%s' "${TEXT_VAL}"
  fi
}

# 根据 INSTALL_PROTOCOLS 计算安装流程总步骤数
# sing-box 协议分类：Reality 类 (b/j/k)、Hysteria2(c)、WS 类 (h/i)
calc_install_steps() {
  local STEP_TOTAL=5  # 固定步骤：协议选择、起始端口、VPS IP、UUID、节点名
  local HAS_REALITY=false HAS_WS=false HAS_HY2=false
  for PROTO in "${INSTALL_PROTOCOLS[@]}"; do
    [[ "$PROTO" =~ ^[bjk]$ ]] && HAS_REALITY=true
    [[ "$PROTO" =~ ^[hi]$ ]] && HAS_WS=true
    [[ "$PROTO" == 'c' ]] && HAS_HY2=true
  done
  [[ "$IS_SUB" = 'is_sub' || "$IS_ARGO" = 'is_argo' ]] && (( STEP_TOTAL++ ))  # nginx 端口
  $HAS_REALITY && (( STEP_TOTAL++ ))                # Reality 私钥
  $HAS_WS && (( STEP_TOTAL++ ))                     # CDN / 域名
  # Hysteria2 Realm / WARP / Port Hopping are protocol sub-options and are not counted as install steps.
  [ "$IS_ARGO" = 'is_argo' ] && (( STEP_TOTAL++ ))  # Argo 域名
  TOTAL_STEPS=$STEP_TOTAL
}

# 检测是否需要启用 Github CDN，如能直接连通 api.github.com，则不使用
check_cdn() {
  local PROXY CODE PID CMD
  local WAIT_COUNT=40
  local PIDS=()
  local API_URL='https://api.github.com/repos/SagerNet/sing-box/releases'

  # 确定下载工具：优先 wget，次选 curl
  if command -v wget >/dev/null 2>&1; then
    CMD='wget'
  elif command -v curl >/dev/null 2>&1; then
    CMD='curl'
  else
    GH_PROXY=''
    return
  fi

  # 获取 HTTP 状态码（HEAD 探测：只取响应头，不下载 body；--tries=1 避免被墙时 wget 默认 20 次重试放大延迟）
  get_code() {
    local url=$1
    if [ "$CMD" = 'wget' ]; then
      wget -q --spider --tries=1 -T5 -O /dev/null --server-response "$url" 2>&1 | awk '/HTTP\//{code=$2} END{print code}'
    else
      curl -skL -I --connect-timeout 3 --max-time 5 -o /dev/null -w '%{http_code}' "$url"
    fi
  }

  # 直连检测
  CODE=$(get_code "$API_URL")
  if [ "$CODE" = '200' ]; then
    GH_PROXY=''
    return
  fi

  # 并发探测代理
  for PROXY in "${GITHUB_PROXY[@]}"; do
    {
      CODE=$(get_code "${PROXY}${API_URL}")
      [ "$CODE" = '200' ] && [ ! -e "${TEMP_DIR}/cdn_proxy" ] && printf '%s' "$PROXY" > "${TEMP_DIR}/cdn_proxy"
    } &
    PIDS+=("$!")
  done

  # 等第一个返回 200 的代理，超时则回退为直连，避免无限等待卡死
  while [ ! -e "${TEMP_DIR}/cdn_proxy" ] && [ "$WAIT_COUNT" -gt 0 ]; do
    sleep 0.05
    (( WAIT_COUNT-- )) || true
  done

  [ -e "${TEMP_DIR}/cdn_proxy" ] && GH_PROXY=$(cat "${TEMP_DIR}/cdn_proxy") || GH_PROXY=''

  # 清理后台任务和临时文件
  for PID in "${PIDS[@]}"; do kill "$PID" >/dev/null 2>&1 || true; done
  for PID in "${PIDS[@]}"; do wait "$PID" 2>/dev/null || true; done
  rm -f "${TEMP_DIR}/cdn_proxy"
}

# 检测是否解锁 chatGPT，以决定是否使用 warp 链式代理或者是 direct out，此处判断改编自 https://github.com/lmc999/RegionRestrictionCheck
check_chatgpt() {
  local CHECK_STACK=$1
  local UA_BROWSER="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36"
  local UA_SEC_CH_UA='"Google Chrome";v="125", "Chromium";v="125", "Not.A/Brand";v="24"'
  wget --help | grep -q '\-\-ciphers' && local IS_CIPHERS=is_ciphers

  # 首先检查API访问
  local CHECK_RESULT1=$(wget --timeout=2 --tries=2 --retry-connrefused --waitretry=5 ${CHECK_STACK} -qO- --content-on-error --header='authority: api.openai.com' --header='accept: */*' --header='accept-language: en-US,en;q=0.9' --header='authorization: Bearer null' --header='content-type: application/json' --header='origin: https://platform.openai.com' --header='referer: https://platform.openai.com/' --header="sec-ch-ua: ${UA_SEC_CH_UA}" --header='sec-ch-ua-mobile: ?0' --header='sec-ch-ua-platform: "Windows"' --header='sec-fetch-dest: empty' --header='sec-fetch-mode: cors' --header='sec-fetch-site: same-site' --user-agent="${UA_BROWSER}" 'https://api.openai.com/compliance/cookie_requirements')

  [ -z "$CHECK_RESULT1" ] && grep -qw is_ciphers <<< "$IS_CIPHERS" && local CHECK_RESULT1=$(wget --timeout=2 --tries=2 --retry-connrefused --waitretry=5 ${CHECK_STACK} --ciphers=DEFAULT@SECLEVEL=1 --no-check-certificate -qO- --content-on-error --header='authority: api.openai.com' --header='accept: */*' --header='accept-language: en-US,en;q=0.9' --header='authorization: Bearer null' --header='content-type: application/json' --header='origin: https://platform.openai.com' --header='referer: https://platform.openai.com/' --header="sec-ch-ua: ${UA_SEC_CH_UA}" --header='sec-ch-ua-mobile: ?0' --header='sec-ch-ua-platform: "Windows"' --header='sec-fetch-dest: empty' --header='sec-fetch-mode: cors' --header='sec-fetch-site: same-site' --user-agent="${UA_BROWSER}" 'https://api.openai.com/compliance/cookie_requirements')

  # 如果API检测失败或者检测到unsupported_country,直接返回ban
  if [ -z "$CHECK_RESULT1" ] || grep -qi 'unsupported_country' <<< "$CHECK_RESULT1"; then
    echo "ban"
    return
  fi

  # API检测通过后,继续检查网页访问
  local CHECK_RESULT2=$(wget --timeout=2 --tries=2 --retry-connrefused --waitretry=5 ${CHECK_STACK} -qO- --content-on-error --header='authority: ios.chat.openai.com' --header='accept: */*;q=0.8,application/signed-exchange;v=b3;q=0.7' --header='accept-language: en-US,en;q=0.9' --header="sec-ch-ua: ${UA_SEC_CH_UA}" --header='sec-ch-ua-mobile: ?0' --header='sec-ch-ua-platform: "Windows"' --header='sec-fetch-dest: document' --header='sec-fetch-mode: navigate' --header='sec-fetch-site: none' --header='sec-fetch-user: ?1' --header='upgrade-insecure-requests: 1' --user-agent="${UA_BROWSER}" https://ios.chat.openai.com/)

  [ -z "$CHECK_RESULT2" ] && grep -qw is_ciphers <<< "$IS_CIPHERS" && local CHECK_RESULT2=$(wget --timeout=2 --tries=2 --retry-connrefused --waitretry=5 ${CHECK_STACK} --ciphers=DEFAULT@SECLEVEL=1 --no-check-certificate -qO- --content-on-error --header='authority: ios.chat.openai.com' --header='accept: */*;q=0.8,application/signed-exchange;v=b3;q=0.7' --header='accept-language: en-US,en;q=0.9' --header="sec-ch-ua: ${UA_SEC_CH_UA}" --header='sec-ch-ua-mobile: ?0' --header='sec-ch-ua-platform: "Windows"' --header='sec-fetch-dest: document' --header='sec-fetch-mode: navigate' --header='sec-fetch-site: none' --header='sec-fetch-user: ?1' --header='upgrade-insecure-requests: 1' --user-agent="${UA_BROWSER}" https://ios.chat.openai.com/)

  # 检查第二个结果
  if [ -z "$CHECK_RESULT2" ] || grep -qi 'VPN' <<< "$CHECK_RESULT2"; then
    echo "ban"
  else
    echo "unlock"
  fi
}

# 脚本当天及累计运行次数统计
statistics_of_run_times() {
  local UPDATE_OR_GET=$1
  local SCRIPT=$2
  if grep -q 'update' <<< "$UPDATE_OR_GET"; then
    { wget --no-check-certificate -qO- --timeout=3 "https://stat.cloudflare.now.cc/updateStats?script=${SCRIPT}" > $TEMP_DIR/statistics 2>/dev/null || true; }&
  elif grep -q 'get' <<< "$UPDATE_OR_GET"; then
    [ -s $TEMP_DIR/statistics ] && [[ $(cat $TEMP_DIR/statistics) =~ \"todayCount\":([0-9]+),\"totalCount\":([0-9]+) ]] && local TODAY="${BASH_REMATCH[1]}" && local TOTAL="${BASH_REMATCH[2]}" && rm -f $TEMP_DIR/statistics
    hint "\n *******************************************\n\n $(text 55) \n"
  fi
}

# 选择中英语言
select_language() {
  if [ -z "$L" ]; then
    if [ -s ${WORK_DIR}/language ]; then
      L=$(cat ${WORK_DIR}/language)
    else
      L=E && hint "\n $(text 0) \n" && reading " $(text 24) " LANGUAGE
      [ "$LANGUAGE" = 2 ] && L=C
    fi
  fi
}

# 字母与数字的 ASCII 码值转换
asc() {
  if [[ "$1" = [a-z] ]]; then
    [ "$2" = '++' ] && printf "\\$(printf '%03o' "$(( $(printf "%d" "'$1'") + 1 ))")" || printf "%d" "'$1'"
  else
    [[ "$1" =~ ^[0-9]+$ ]] && printf "\\$(printf '%03o' "$1")"
  fi
}

# 收录一些热心网友和官网的 cdn
parse_host_port() {
  local INPUT_VALUE=$1
  local DEFAULT_PORT=$2
  local HOST_VALUE PORT_VALUE

  INPUT_VALUE=$(sed 's/^[[:space:]]*//; s/[[:space:]]*$//' <<< "$INPUT_VALUE")
  [ -z "$INPUT_VALUE" ] && return 1

  if [[ "$INPUT_VALUE" =~ ^\[([^][]+)\]:([0-9]{1,5})$ ]]; then
    HOST_VALUE="${BASH_REMATCH[1]}"
    PORT_VALUE="${BASH_REMATCH[2]}"
  elif [[ "$INPUT_VALUE" =~ ^([^:]+):([0-9]{1,5})$ ]] && [[ "${BASH_REMATCH[1]}" != *:* ]]; then
    HOST_VALUE="${BASH_REMATCH[1]}"
    PORT_VALUE="${BASH_REMATCH[2]}"
  else
    HOST_VALUE="$INPUT_VALUE"
    PORT_VALUE=$DEFAULT_PORT
  fi

  if [[ -n "$PORT_VALUE" && ( ! "$PORT_VALUE" =~ ^[0-9]+$ || "$PORT_VALUE" -lt 1 || "$PORT_VALUE" -gt 65535 ) ]]; then
    return 1
  fi

  PARSED_HOST="$HOST_VALUE"
  PARSED_PORT="$PORT_VALUE"
  return 0
}

format_uri_host() {
  local HOST_VALUE=$1
  if [[ "$HOST_VALUE" == *:* && ! "$HOST_VALUE" =~ ^\[.*\]$ ]]; then
    printf '[%s]' "$HOST_VALUE"
  else
    printf '%s' "$HOST_VALUE"
  fi
}

# 输入优选 CDN
input_cdn() {
  echo ""
  unset CUSTOM_CDN PARSED_HOST PARSED_PORT
  for c in "${!CDN_DOMAIN[@]}"; do
    hint " $(( c+1 )). ${CDN_DOMAIN[c]} "
  done

  while true; do
    reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 53) " CUSTOM_CDN
    case "$CUSTOM_CDN" in
      [1-${#CDN_DOMAIN[@]}] )
        CDN="${CDN_DOMAIN[$((CUSTOM_CDN-1))]}"
        CDN_PORT[17]='80' && CDN_PORT[18]='443'
        break
        ;;
      ?????* )
        parse_host_port "$CUSTOM_CDN" '' || {
          warning "\n $(text 36) \n"
          continue
        }
        CDN="$PARSED_HOST"
        if grep -q '.' <<< $PARSED_PORT; then
          CDN_PORT[17]=$PARSED_PORT && CDN_PORT[18]=$PARSED_PORT
        else
          CDN_PORT[17]='80' && CDN_PORT[18]='443'
        fi
        break
        ;;
      * )
        CDN="${CDN_DOMAIN[0]}"
        CDN_PORT[17]='80' && CDN_PORT[18]='443'
        break
    esac
  done
}

# 输入 UUID
input_uuid() {
  # 输入 UUID ，错误超过 5 次将会退出
  local UUID_DEFAULT=$(cat /proc/sys/kernel/random/uuid)
  [[ "$IS_FAST_INSTALL" = 'is_fast_install' || "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]] && UUID_CONFIRM=${UUID_CONFIRM:-"$UUID_DEFAULT"}
  if [ -z "$UUID_CONFIRM" ]; then
    (( STEP_NUM++ )) || true
    reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 12) " UUID_CONFIRM
  fi
  local UUID_ERROR_TIME=5
  until [[ -z "$UUID_CONFIRM" || "${UUID_CONFIRM,,}" =~ ^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$ ]]; do
    (( UUID_ERROR_TIME-- )) || true
    [ "$UUID_ERROR_TIME" = 0 ] && error "\n $(text 3) \n" || reading "\n $(text 4) " UUID_CONFIRM
  done
  UUID_CONFIRM=${UUID_CONFIRM:-"$UUID_DEFAULT"}
}

# 生成 256 位随机订阅令牌；该令牌只用于 URL 路径，不承担节点认证职责。
generate_subscribe_token() {
  od -An -N 32 -tx1 /dev/urandom | tr -d ' \n'
}

# Hysteria2/TUIC 多用户订阅是严格模式：不创建公共订阅 URL，也不保留公共入站。
# 用户必须通过 sb-user add 创建，才会获得各自的协议端口、密码和订阅令牌。
is_strict_multi_user_mode() {
  [ "$IS_SUB" = 'is_sub' ] && [ -n "$PORT_HYSTERIA2" ]
}

# 严格模式会删除旧的 subscribe/qr，不能再只靠二维码文件判断是否启用了订阅。
# 兼容旧公共订阅、已迁移的严格模式，以及中途升级时 Nginx 中遗留的订阅路由。
has_subscription_artifacts() {
  [ -s "${WORK_DIR}/subscribe/qr" ] || \
    [ -s "${WORK_DIR}/users/subscription-base-url" ] || \
    [ -s "${WORK_DIR}/subscribe/clash-campus-free" ] || \
    { [ -s "${WORK_DIR}/nginx.conf" ] && grep -q '/subscribe/' "${WORK_DIR}/nginx.conf"; }
}

# 订阅基地址只能是无路径的 http(s) URL；用户令牌和资源路径由管理器另外拼接。
is_valid_subscription_base_url() {
  [[ "$1" =~ ^https?://(\[[0-9a-fA-F:]+\]|[A-Za-z0-9.-]+)(:[0-9]{1,5})?$ ]]
}

# 非严格模式的订阅 URL 使用独立的 256 位随机令牌，避免与节点认证 UUID 复用。
# Hysteria2/TUIC 严格多用户模式没有公共 URL，因此不生成该令牌。
ensure_subscribe_token() {
  [ "$IS_SUB" = 'is_sub' ] || return
  is_strict_multi_user_mode && return
  if [ -z "$SUBSCRIBE_TOKEN" ]; then
    SUBSCRIBE_TOKEN=$(generate_subscribe_token)
  fi
  SUBSCRIBE_TOKEN=${SUBSCRIBE_TOKEN,,}
  [[ "$SUBSCRIBE_TOKEN" =~ ^[a-f0-9]{64}$ ]] || error " Invalid subscription token. It must be 64 hexadecimal characters."
}

# 安装 Hysteria2/TUIC 多用户管理器。Python 源码同时保留在项目根目录的 sb-user.py，便于审阅和测试。
install_multi_user_manager() {
  [ "$IS_SUB" = 'is_sub' ] || return 0
  [ -n "$PORT_HYSTERIA2" ] || return 0

  if ! command -v python3 >/dev/null 2>&1; then
    local PYTHON_PACKAGE=python3
    [ "$SYSTEM" = 'Arch' ] && PYTHON_PACKAGE=python
    ${PACKAGE_UPDATE[int]} >/dev/null 2>&1 || true
    ${PACKAGE_INSTALL[int]} "$PYTHON_PACKAGE" >/dev/null 2>&1 || {
      warning " Hysteria2/TUIC multi-user manager requires Python 3."
      return 1
    }
  fi

  if ! command -v iptables >/dev/null 2>&1; then
    ${PACKAGE_INSTALL[int]} iptables >/dev/null 2>&1 || {
      warning " Hysteria2/TUIC multi-user traffic accounting requires iptables."
      return 1
    }
  fi

  mkdir -p "${WORK_DIR}/users"
  chmod 700 "${WORK_DIR}/users"
  # 升级时先放回用户库和原来的订阅基地址，避免 init 按新地址重写订阅链接。
  restore_preserved_users
  # 严格模式不能从公共订阅路径反推服务器地址；仅以 root 可读的状态文件保存基地址。
  if [ -s "${WORK_DIR}/users/subscription-base-url" ] && is_valid_subscription_base_url "$(awk 'NR==1{print; exit}' "${WORK_DIR}/users/subscription-base-url")"; then
    :
  elif ! is_valid_subscription_base_url "${SUBSCRIBE_ADDRESS%/}"; then
    warning " Cannot determine a valid subscription server address; preserving existing multi-user state."
    return 1
  else
    printf '%s\n' "${SUBSCRIBE_ADDRESS%/}" > "${WORK_DIR}/users/subscription-base-url"
    chmod 600 "${WORK_DIR}/users/subscription-base-url"
  fi
  # 脚本可能由 Windows 上传而带有 CRLF。使用 Python 的宽容 Base64 解码器，
  # 忽略行尾 \r，避免不同发行版的 base64 命令只解出第一行而截断管理器。
  python3 -c 'import base64, pathlib, sys; pathlib.Path(sys.argv[1]).write_bytes(base64.b64decode(sys.stdin.buffer.read()))' "${WORK_DIR}/sb-user.py" << 'SB_USER_MANAGER_B64'
IyEvdXNyL2Jpbi9lbnYgcHl0aG9uMwoiIiJTbWFsbCBtdWx0aS11c2VyIG1hbmFnZXIgZm9yIHNp
bmctYm94IEh5c3RlcmlhMi9UVUlDIGRlcGxveW1lbnRzLgoKRWFjaCBtYW5hZ2VkIHVzZXIgcmVj
ZWl2ZXMgYSBkZWRpY2F0ZWQgVURQIHBvcnQgZm9yIGVhY2ggaW5zdGFsbGVkIHByb3RvY29sLgpM
aW51eCBmaXJld2FsbCBjb3VudGVycyBvbiB0aG9zZSBwb3J0cyBwcm92aWRlIHBlcnNpc3RlbnQg
cGVyLXVzZXIgYWNjb3VudGluZyB3aXRob3V0CmRlcGVuZGluZyBvbiB0aGUgb3B0aW9uYWwgc2lu
Zy1ib3ggdjJyYXlfYXBpIGJ1aWxkIHRhZy4KCkJhc2VkIG9uIFNrWUZseTIyMzMvTkVVLWNhbXB1
cy1mcmVlIChHTlUgR1BMIHYzLjApLgpNb2RpZmllZCBieSB4aW5nLWNoZW4yOSAoMjAyNi0xMi0w
NikgdG8gYWRkIFVUQys4IGJpbGxpbmcgY3ljbGVzLCBleHBpcnkvYXV0by1kaXNhYmxlCnBvbGlj
aWVzLCBjYW1wdXMvbm9ybWFsIHN1YnNjcmlwdGlvbiBtb2Rlcywgc2VydmVyIGhlYWx0aCBtb25p
dG9yaW5nLCBhY2Nlc3Mtc3RhY2sKZGV0ZWN0aW9uLCBzZWxmLWhvc3RlZCBkaXJlY3QgcnVsZXMs
IGFuZCAzMC1kYXkgdHJhZmZpYyBoaXN0b3J5LgpMaWNlbnNlZCB1bmRlciBHTlUgR1BMIHYzLjAu
CiIiIgoKZnJvbSBfX2Z1dHVyZV9fIGltcG9ydCBhbm5vdGF0aW9ucwoKaW1wb3J0IGFyZ3BhcnNl
CmltcG9ydCBjYWxlbmRhcgppbXBvcnQgY29uY3VycmVudC5mdXR1cmVzCmltcG9ydCBjb250ZXh0
bGliCmltcG9ydCBjb3B5CmltcG9ydCBkYXRldGltZSBhcyBkdAppbXBvcnQgZGVjaW1hbAppbXBv
cnQgaHR0cC5zZXJ2ZXIKaW1wb3J0IGlvCmltcG9ydCBpcGFkZHJlc3MKaW1wb3J0IGpzb24KaW1w
b3J0IG9zCmltcG9ydCByZQppbXBvcnQgc2VjcmV0cwppbXBvcnQgc2h1dGlsCmltcG9ydCBzb2Nr
ZXQKaW1wb3J0IHNxbGl0ZTMKaW1wb3J0IHNzbAppbXBvcnQgc3VicHJvY2VzcwppbXBvcnQgc3lz
CmltcG9ydCB0aHJlYWRpbmcKaW1wb3J0IHRpbWUKaW1wb3J0IHVybGxpYi5wYXJzZQppbXBvcnQg
dXVpZApmcm9tIHBhdGhsaWIgaW1wb3J0IFBhdGgKCnRyeToKICAgIGltcG9ydCBmY250bApleGNl
cHQgSW1wb3J0RXJyb3I6ICAjIFdpbmRvd3MgdW5pdCB0ZXN0czsgZGVwbG95ZWQgdGFyZ2V0cyBh
cmUgTGludXguCiAgICBmY250bCA9IE5vbmUKCgpXT1JLX0RJUiA9IFBhdGgob3MuZW52aXJvbi5n
ZXQoIlNCX1dPUktfRElSIiwgIi9ldGMvc2luZy1ib3giKSkKQ09ORl9ESVIgPSBXT1JLX0RJUiAv
ICJjb25mIgpTVUJTQ1JJQkVfRElSID0gV09SS19ESVIgLyAic3Vic2NyaWJlIgpVU0VSU19ESVIg
PSBXT1JLX0RJUiAvICJ1c2VycyIKREJfUEFUSCA9IFdPUktfRElSIC8gInVzZXJzLmRiIgpTSU5H
X0JPWCA9IFdPUktfRElSIC8gInNpbmctYm94IgpBRE1JTl9QQUdFX1BBVEggPSBXT1JLX0RJUiAv
ICJhZG1pbi1wYWdlLmh0bWwiCldFQl9IT1NUID0gIjEyNy4wLjAuMSIKV0VCX1BPUlQgPSBpbnQo
b3MuZW52aXJvbi5nZXQoIlNCX1VTRVJfV0VCX1BPUlQiLCAiMTgwODEiKSkKRFJZX1JVTiA9IG9z
LmVudmlyb24uZ2V0KCJTQl9VU0VSX0RSWV9SVU4iKSA9PSAiMSIKR0lCID0gMTAyNCAqKiAzClRJ
QiA9IDEwMjQgKiogNApERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBID0gNCAqIFRJQgpTRVJW
RVJfUVVPVEFfTUVUQV9LRVkgPSAic2VydmVyX21vbnRobHlfcXVvdGFfYnl0ZXMiClRSQUZGSUNf
TU9OVEhfTUVUQV9LRVkgPSAidHJhZmZpY19jeWNsZV9tb250aCIKQklMTElOR19SRVNFVF9EQVlf
TUVUQV9LRVkgPSAiYmlsbGluZ19yZXNldF9kYXkiCkFVVE9fRElTQUJMRV9NRVRBX0tFWSA9ICJh
dXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIKREVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWSA9IDEKVFpf
Q04gPSBkdC50aW1lem9uZShkdC50aW1lZGVsdGEoaG91cnM9OCkpCkRBVEVfUkUgPSByZS5jb21w
aWxlKHIiXlxkezR9LVxkezJ9LVxkezJ9JCIpCkxFR0FDWV9NT05USF9SRSA9IHJlLmNvbXBpbGUo
ciJeXGR7NH0tXGR7Mn0kIikKTUFYX05PVEVfTEVOR1RIID0gNjQKVkFMSURfU1VCX01PREVTID0g
KCJjYW1wdXMiLCAibm9ybWFsIikKUE9SVF9NSU4gPSAzMDAwMApQT1JUX01BWCA9IDM5OTk5ClRV
SUNfUE9SVF9NSU4gPSA0MDAwMApUVUlDX1BPUlRfTUFYID0gNDk5OTkKQ09VTlRFUl9JTiA9ICJT
QlVfSU4iCkNPVU5URVJfT1VUID0gIlNCVV9PVVQiCkNPVU5URVJfUFJFRklYID0gIlNCVSIKTUFO
QUdFRF9DT05GX0dMT0JTID0gKAogICAgIjMwX3NidXNlcl8qX2h5c3RlcmlhMl9pbmJvdW5kcy5q
c29uIiwKICAgICIzMV9zYnVzZXJfKl90dWljX2luYm91bmRzLmpzb24iLAopClVTRVJOQU1FX1JF
ID0gcmUuY29tcGlsZShyIl5bQS1aYS16MC05Xy1dezEsMzJ9JCIpClRPS0VOX1JFID0gcmUuY29t
cGlsZShyIl5bYS1mMC05XXs2NH0kIikKQU5TSV9SRSA9IHJlLmNvbXBpbGUociJceDFiXFtbMC05
O10qbSIpCkRJUkVDVF9SVUxFU19NRVRBX0tFWSA9ICJkaXJlY3RfcnVsZXNfanNvbiIKRElSRUNU
X1JVTEVfR1JPVVBfSURTID0gKCJjbl9wYXBlcnMiLCAiZW5fcGFwZXJzIiwgImNhbXB1c19jb21t
b24iLCAiY3VzdG9tIikKREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OID0ganNv
bi5kdW1wcygKICAgIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKSwgc2VwYXJhdG9ycz0oIiwi
LCAiOiIpCikKREVGQVVMVF9HTE9CQUxfRElSRUNUX1JVTEVTOiBkaWN0W3N0ciwgb2JqZWN0XSA9
IHsKICAgICJlbmFibGVkX2dyb3VwcyI6IFsiY3VzdG9tIl0sCiAgICAiZGlzYWJsZWRfZG9tYWlu
cyI6IFtdLAogICAgImN1c3RvbV9lbnRyaWVzIjogW10sCn0KRElSRUNUX1JVTEVfUFJFU0VUUzog
ZGljdFtzdHIsIGRpY3Rbc3RyLCBvYmplY3RdXSA9IHsKICAgICJjbl9wYXBlcnMiOiB7CiAgICAg
ICAgImlkIjogImNuX3BhcGVycyIsCiAgICAgICAgIm5hbWUiOiAi5Lit5paH6K665paH5bqTIiwK
ICAgICAgICAiZG9tYWlucyI6IFsKICAgICAgICAgICAgeyJkb21haW4iOiAiY25raS5uZXQiLCAi
bGFiZWwiOiAi5Lit5Zu955+l572RIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIndhbmZhbmdk
YXRhLmNvbS5jbiIsICJsYWJlbCI6ICLkuIfmlrnmlbDmja4ifSwKICAgICAgICAgICAgeyJkb21h
aW4iOiAiY3F2aXAuY29tIiwgImxhYmVsIjogIue7tOaZruacn+WIiiJ9LAogICAgICAgICAgICB7
ImRvbWFpbiI6ICJjaGFveGluZy5jb20iLCAibGFiZWwiOiAi6LaF5pif5Y+R546wIn0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogImR1eGl1LmNvbSIsICJsYWJlbCI6ICLor7vnp4DlrabmnK8ifSwK
ICAgICAgICAgICAgeyJkb21haW4iOiAibnN0bC5nb3YuY24iLCAibGFiZWwiOiAi5Zu95a6256eR
5oqA5Zu+5Lmm5paH54yu5Lit5b+DIn0sCiAgICAgICAgXSwKICAgIH0sCiAgICAiZW5fcGFwZXJz
IjogewogICAgICAgICJpZCI6ICJlbl9wYXBlcnMiLAogICAgICAgICJuYW1lIjogIuiLseaWh+iu
uuaWh+W6kyIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImll
ZWUub3JnIiwgImxhYmVsIjogIklFRUUgWHBsb3JlIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjog
InNjaWVuY2VkaXJlY3QuY29tIiwgImxhYmVsIjogIlNjaWVuY2VEaXJlY3QifSwKICAgICAgICAg
ICAgeyJkb21haW4iOiAiZWxzZXZpZXIuY29tIiwgImxhYmVsIjogIkVsc2V2aWVyIn0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogInNwcmluZ2VyLmNvbSIsICJsYWJlbCI6ICJTcHJpbmdlciJ9LAog
ICAgICAgICAgICB7ImRvbWFpbiI6ICJzcHJpbmdlcmxpbmsuY29tIiwgImxhYmVsIjogIlNwcmlu
Z2VyTGluayJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJ3ZWJvZnNjaWVuY2UuY29tIiwgImxh
YmVsIjogIldlYiBvZiBTY2llbmNlIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImNsYXJpdmF0
ZS5jb20iLCAibGFiZWwiOiAiQ2xhcml2YXRlIOenkeedv+WUr+WuiSJ9LAogICAgICAgICAgICB7
ImRvbWFpbiI6ICJhY20ub3JnIiwgImxhYmVsIjogIkFDTSBEaWdpdGFsIExpYnJhcnkifSwKICAg
ICAgICAgICAgeyJkb21haW4iOiAibmF0dXJlLmNvbSIsICJsYWJlbCI6ICJOYXR1cmUifSwKICAg
ICAgICAgICAgeyJkb21haW4iOiAid2lsZXkuY29tIiwgImxhYmVsIjogIldpbGV5In0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogInRhbmRmb25saW5lLmNvbSIsICJsYWJlbCI6ICJUYXlsb3IgJiBG
cmFuY2lzIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm1kcGkuY29tIiwgImxhYmVsIjogIk1E
UEkifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiYWNzLm9yZyIsICJsYWJlbCI6ICJBQ1Mg576O
5Zu95YyW5a2m5LyaIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImFwcy5vcmciLCAibGFiZWwi
OiAiQVBTIOe+juWbveeJqeeQhuWtpuS8miJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJpb3Au
b3JnIiwgImxhYmVsIjogIklPUCDoi7Hlm73niannkIblrabkvJoifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAib3hmb3Jkam91cm5hbHMub3JnIiwgImxhYmVsIjogIk94Zm9yZCBKb3VybmFscyJ9
LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJvdXAuY29tIiwgImxhYmVsIjogIueJm+a0peWkp+Wt
puWHuueJiOekviBPVVAifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiY2FtYnJpZGdlLm9yZyIs
ICJsYWJlbCI6ICLliZHmoaXlpKflrablh7rniYjnpL4ifSwKICAgICAgICAgICAgeyJkb21haW4i
OiAic2FnZXB1Yi5jb20iLCAibGFiZWwiOiAiU0FHRSBQdWJsaWNhdGlvbnMifSwKICAgICAgICAg
ICAgeyJkb21haW4iOiAic2NpZW5jZWRpcmVjdGFzc2V0cy5jb20iLCAibGFiZWwiOiAiU2NpZW5j
ZURpcmVjdCDpnZnmgIHotYTmupAifSwKICAgICAgICBdLAogICAgfSwKICAgICJjYW1wdXNfY29t
bW9uIjogewogICAgICAgICJpZCI6ICJjYW1wdXNfY29tbW9uIiwKICAgICAgICAibmFtZSI6ICLm
lZnogrLnvZEgZWR1LmNuIiwKICAgICAgICAiZG9tYWlucyI6IFsKICAgICAgICAgICAgeyJkb21h
aW4iOiAiZWR1LmNuIiwgImxhYmVsIjogIuWFqOWbvemrmOagoeWPiuenkeeglOmZouaJgOWfn+WQ
jSJ9LAogICAgICAgIF0sCiAgICB9LAogICAgImN1c3RvbSI6IHsKICAgICAgICAiaWQiOiAiY3Vz
dG9tIiwKICAgICAgICAibmFtZSI6ICLoh6rlrprkuYnnm7Tov57nvZHnq5kiLAogICAgICAgICJk
b21haW5zIjogW10sCiAgICB9LAp9Ck1VTFRJX1BBUlRfUFVCTElDX1NVRkZJWEVTID0gZnJvemVu
c2V0KHsKICAgICJlZHUuY24iLCAiZ292LmNuIiwgImNvbS5jbiIsICJuZXQuY24iLCAib3JnLmNu
IiwgImFjLmNuIiwgIm1pbC5jbiIsCiAgICAiY28udWsiLCAiYWMudWsiLCAib3JnLnVrIiwgImdv
di51ayIsCiAgICAiY28uanAiLCAiYWMuanAiLCAibmUuanAiLCAib3IuanAiLCAiZ28uanAiLAog
ICAgImNvbS5oayIsICJlZHUuaGsiLCAiZ292LmhrIiwgIm9yZy5oayIsCiAgICAiY29tLnR3Iiwg
ImVkdS50dyIsICJnb3YudHciLCAib3JnLnR3IiwKICAgICJjb20uYXUiLCAiZWR1LmF1IiwgImdv
di5hdSIsCiAgICAiY29tLnNnIiwgImVkdS5zZyIsCiAgICAiY28ua3IiLCAiYWMua3IiLAp9KQpE
T01BSU5fTEFCRUxfUkUgPSByZS5jb21waWxlKHIiXlthLXowLTldKD86W2EtejAtOS1dezAsNjF9
W2EtejAtOV0pPyQiKQpTVEFDS19XSU5ET1dfU0VDT05EUyA9IDYwLjAKREFJTFlfVVNBR0VfUkVU
RU5USU9OX0RBWVMgPSAzNQojIHVzZXIgaWQgLT4gY29tYmluZWQgdXBsb2FkK2Rvd25sb2FkIGJ5
dGVzIGF0IHRoZSBwcmV2aW91cyBhZG1pbiBwb2xsCl9zcGVlZF9zYW1wbGU6IHR1cGxlW2Zsb2F0
LCBkaWN0W2ludCwgaW50XV0gfCBOb25lID0gTm9uZQojIChpZGxlX3RpY2tzLCB0b3RhbF90aWNr
cykgZnJvbSAvcHJvYy9zdGF0Cl9jcHVfc2FtcGxlOiB0dXBsZVtpbnQsIGludF0gfCBOb25lID0g
Tm9uZQojIFBlci1mYW1pbHkgYnl0ZSB0b3RhbHMgY2FwdHVyZWQgZHVyaW5nIHRoZSBsYXRlc3Qg
cmVhZF9jb3VudGVycygpIGNhbGwKX2xhc3RfZmFtaWx5X2NvdW50ZXJzOiBkaWN0W2ludCwgZGlj
dFtzdHIsIGludF1dID0ge30KIyA2MC1zZWNvbmQgc2xpZGluZyB3aW5kb3cgc3RhdGUgZm9yIHJl
YWwtdGltZSBhY2Nlc3Nfc3RhY2sgdHJhY2tpbmcKX3N0YWNrX3ByZXZfY291bnRlcnM6IGRpY3Rb
aW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQpfc3RhY2tfd2luZG93OiBkaWN0W2ludCwgbGlzdFt0
dXBsZVtmbG9hdCwgaW50LCBpbnRdXV0gPSB7fQpfbGFzdF9hY2Nlc3Nfc3RhY2s6IGRpY3RbaW50
LCBzdHJdID0ge30KCgpjbGFzcyBNYW5hZ2VyRXJyb3IoUnVudGltZUVycm9yKToKICAgIHBhc3MK
CgpjbGFzcyBXZWJSZXF1ZXN0RXJyb3IoTWFuYWdlckVycm9yKToKICAgIGRlZiBfX2luaXRfXyhz
ZWxmLCBzdGF0dXM6IGludCwgbWVzc2FnZTogc3RyKToKICAgICAgICBzdXBlcigpLl9faW5pdF9f
KG1lc3NhZ2UpCiAgICAgICAgc2VsZi5zdGF0dXMgPSBzdGF0dXMKCgpkZWYgbm93X2lzbygpIC0+
IHN0cjoKICAgIHJldHVybiBkdC5kYXRldGltZS5ub3coZHQudGltZXpvbmUudXRjKS5yZXBsYWNl
KG1pY3Jvc2Vjb25kPTApLmlzb2Zvcm1hdCgpCgoKZGVmIHJ1bihjbWQ6IGxpc3Rbc3RyXSwgKiwg
Y2hlY2s6IGJvb2wgPSBUcnVlLCBjYXB0dXJlOiBib29sID0gRmFsc2UpIC0+IHN1YnByb2Nlc3Mu
Q29tcGxldGVkUHJvY2Vzc1tzdHJdOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4gc3Vi
cHJvY2Vzcy5Db21wbGV0ZWRQcm9jZXNzKGNtZCwgMCwgIiIsICIiKQogICAgcmV0dXJuIHN1YnBy
b2Nlc3MucnVuKAogICAgICAgIGNtZCwKICAgICAgICBjaGVjaz1jaGVjaywKICAgICAgICB0ZXh0
PVRydWUsCiAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSBpZiBjYXB0dXJlIGVsc2Ugc3Vi
cHJvY2Vzcy5ERVZOVUxMLAogICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUgaWYgY2FwdHVy
ZSBlbHNlIHN1YnByb2Nlc3MuREVWTlVMTCwKICAgICkKCgpkZWYgY29tbWFuZF9leGlzdHMobmFt
ZTogc3RyKSAtPiBib29sOgogICAgcmV0dXJuIHNodXRpbC53aGljaChuYW1lKSBpcyBub3QgTm9u
ZQoKCmRlZiBjb25uZWN0KCkgLT4gc3FsaXRlMy5Db25uZWN0aW9uOgogICAgV09SS19ESVIubWtk
aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoV09SS19ESVIsIDBv
NzU1KQogICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChEQl9QQVRILCB0aW1lb3V0PTMwKQogICAg
Y29ubi5yb3dfZmFjdG9yeSA9IHNxbGl0ZTMuUm93CiAgICBjb25uLmV4ZWN1dGUoIlBSQUdNQSBq
b3VybmFsX21vZGU9V0FMIikKICAgIGNvbm4uZXhlY3V0ZSgiUFJBR01BIGZvcmVpZ25fa2V5cz1P
TiIpCiAgICBjb25uLmV4ZWN1dGVzY3JpcHQoCiAgICAgICAgIiIiCiAgICAgICAgQ1JFQVRFIFRB
QkxFIElGIE5PVCBFWElTVFMgdXNlcnMgKAogICAgICAgICAgICBpZCBJTlRFR0VSIFBSSU1BUlkg
S0VZIEFVVE9JTkNSRU1FTlQsCiAgICAgICAgICAgIHVzZXJuYW1lIFRFWFQgTk9UIE5VTEwgVU5J
UVVFLAogICAgICAgICAgICBpc19hZG1pbiBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVD
SyAoaXNfYWRtaW4gSU4gKDAsIDEpKSwKICAgICAgICAgICAgdG9rZW4gVEVYVCBOT1QgTlVMTCBV
TklRVUUsCiAgICAgICAgICAgIHBhc3N3b3JkIFRFWFQgTk9UIE5VTEwsCiAgICAgICAgICAgIHBv
cnQgSU5URUdFUiBOT1QgTlVMTCBVTklRVUUsCiAgICAgICAgICAgIHF1b3RhX2J5dGVzIElOVEVH
RVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLIChxdW90YV9ieXRlcyA+PSAwKSwKICAgICAgICAg
ICAgdXBsb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh1cGxvYWRf
Ynl0ZXMgPj0gMCksCiAgICAgICAgICAgIGRvd25sb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwg
REVGQVVMVCAwIENIRUNLIChkb3dubG9hZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgbGFzdF91
cGxvYWRfY291bnRlciBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCwKICAgICAgICAgICAgbGFz
dF9kb3dubG9hZF9jb3VudGVyIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwLAogICAgICAgICAg
ICBlbmFibGVkIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAxIENIRUNLIChlbmFibGVkIElOICgw
LCAxKSksCiAgICAgICAgICAgIGRpc2FibGVkX3JlYXNvbiBURVhUIE5PVCBOVUxMIERFRkFVTFQg
JycsCiAgICAgICAgICAgIG5vdGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICcnLAogICAgICAgICAg
ICBleHBpcmVzX2F0IFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJywKICAgICAgICAgICAgc3ViX21v
ZGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdjYW1wdXMnIENIRUNLIChzdWJfbW9kZSBJTiAoJ2Nh
bXB1cycsICdub3JtYWwnKSksCiAgICAgICAgICAgIGRpcmVjdF9ydWxlX2dyb3VwcyBURVhUIE5P
VCBOVUxMIERFRkFVTFQgJ1siY25fcGFwZXJzIiwiZW5fcGFwZXJzIiwiY2FtcHVzX2NvbW1vbiIs
ImN1c3RvbSJdJywKICAgICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBOVUxMLAogICAgICAg
ICAgICB1cGRhdGVkX2F0IFRFWFQgTk9UIE5VTEwKICAgICAgICApOwogICAgICAgIENSRUFURSBU
QUJMRSBJRiBOT1QgRVhJU1RTIG1ldGEgKAogICAgICAgICAgICBrZXkgVEVYVCBQUklNQVJZIEtF
WSwKICAgICAgICAgICAgdmFsdWUgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAgICAgICAgQ1JF
QVRFIFRBQkxFIElGIE5PVCBFWElTVFMgZGFpbHlfdXNhZ2UgKAogICAgICAgICAgICBkYXkgVEVY
VCBOT1QgTlVMTCwKICAgICAgICAgICAgdXNlcl9pZCBJTlRFR0VSIE5PVCBOVUxMLAogICAgICAg
ICAgICB1cGxvYWRfYnl0ZXMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKHVwbG9h
ZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgZG93bmxvYWRfYnl0ZXMgSU5URUdFUiBOT1QgTlVM
TCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25sb2FkX2J5dGVzID49IDApLAogICAgICAgICAgICBQUklN
QVJZIEtFWSAoZGF5LCB1c2VyX2lkKQogICAgICAgICk7CiAgICAgICAgQ1JFQVRFIFRBQkxFIElG
IE5PVCBFWElTVFMgYWRtaW5fbG9naW5fdG9rZW5zICgKICAgICAgICAgICAgdG9rZW4gVEVYVCBQ
UklNQVJZIEtFWSwKICAgICAgICAgICAgZXhwaXJlc19hdCBJTlRFR0VSIE5PVCBOVUxMLAogICAg
ICAgICAgICBjcmVhdGVkX2F0IFRFWFQgTk9UIE5VTEwKICAgICAgICApOwogICAgICAgIENSRUFU
RSBUQUJMRSBJRiBOT1QgRVhJU1RTIGFkbWluX3Nlc3Npb25zICgKICAgICAgICAgICAgc2Vzc2lv
bl9pZCBURVhUIFBSSU1BUlkgS0VZLAogICAgICAgICAgICBleHBpcmVzX2F0IElOVEVHRVIgTk9U
IE5VTEwsCiAgICAgICAgICAgIGNyZWF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAg
ICAgICAgIiIiCiAgICApCiAgICBjb2x1bW5zID0ge3Jvd1sxXSBmb3Igcm93IGluIGNvbm4uZXhl
Y3V0ZSgiUFJBR01BIHRhYmxlX2luZm8odXNlcnMpIil9CiAgICBpZiAidHVpY19wb3J0IiBub3Qg
aW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJM
RSB1c2VycyBBREQgQ09MVU1OIHR1aWNfcG9ydCBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBD
SEVDSyAodHVpY19wb3J0ID49IDApIgogICAgICAgICkKICAgIGlmICJkaXNhYmxlZF9yZWFzb24i
IG5vdCBpbiBjb2x1bW5zOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVS
IFRBQkxFIHVzZXJzIEFERCBDT0xVTU4gZGlzYWJsZWRfcmVhc29uIFRFWFQgTk9UIE5VTEwgREVG
QVVMVCAnJyIKICAgICAgICApCiAgICBpZiAibm90ZSIgbm90IGluIGNvbHVtbnM6CiAgICAgICAg
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBu
b3RlIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJyIKICAgICAgICApCiAgICBpZiAiZXhwaXJlc19h
dCIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxU
RVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBleHBpcmVzX2F0IFRFWFQgTk9UIE5VTEwgREVGQVVM
VCAnJyIKICAgICAgICApCiAgICBpZiAic3ViX21vZGUiIG5vdCBpbiBjb2x1bW5zOgogICAgICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFERCBDT0xVTU4g
c3ViX21vZGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdjYW1wdXMnICIKICAgICAgICAgICAgIkNI
RUNLIChzdWJfbW9kZSBJTiAoJ2NhbXB1cycsICdub3JtYWwnKSkiCiAgICAgICAgKQogICAgaWYg
ImRpcmVjdF9ydWxlX2dyb3VwcyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRl
KAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBkaXJlY3RfcnVsZV9n
cm91cHMgVEVYVCBOT1QgTlVMTCAiCiAgICAgICAgICAgIGYiREVGQVVMVCAne0RFRkFVTFRfVVNF
Ul9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTn0nIgogICAgICAgICkKICAgICAgICBpZiAiZGlyZWN0
X3J1bGVzX2VuYWJsZWQiIGluIGNvbHVtbnM6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0nW10nIFdI
RVJFIGRpcmVjdF9ydWxlc19lbmFibGVkPTAiCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiQ1JFQVRFIFVOSVFVRSBJTkRFWCBJRiBOT1QgRVhJU1RTIGlkeF91c2Vyc190
dWljX3BvcnQgIgogICAgICAgICJPTiB1c2Vycyh0dWljX3BvcnQpIFdIRVJFIHR1aWNfcG9ydCA+
IDAiCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5U
TyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoU0VSVkVSX1FVT1RBX01F
VEFfS0VZLCBzdHIoREVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQSkpLAogICAgKQogICAgY29u
bi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUp
IFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBzdHIo
REVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWSkpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAg
ICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIs
CiAgICAgICAgKEFVVE9fRElTQUJMRV9NRVRBX0tFWSwgIjAiKSwKICAgICkKICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxV
RVMgKD8sPykiLAogICAgICAgICgKICAgICAgICAgICAgRElSRUNUX1JVTEVTX01FVEFfS0VZLAog
ICAgICAgICAgICBqc29uLmR1bXBzKERFRkFVTFRfR0xPQkFMX0RJUkVDVF9SVUxFUywgZW5zdXJl
X2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLAogICAgICAgICksCiAgICApCiAg
ICBjeWNsZV9pZCA9IGN1cnJlbnRfYmlsbGluZ19jeWNsZShjb25uKQogICAgZXhpc3RpbmdfY3lj
bGUgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUg
a2V5PT8iLCAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIGlm
IGV4aXN0aW5nX2N5Y2xlIGlzIE5vbmU6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAg
ICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgICAg
IChUUkFGRklDX01PTlRIX01FVEFfS0VZLCBjeWNsZV9pZCksCiAgICAgICAgKQogICAgZWxpZiBM
RUdBQ1lfTU9OVEhfUkUuZnVsbG1hdGNoKGV4aXN0aW5nX2N5Y2xlWyJ2YWx1ZSJdKToKICAgICAg
ICAjIFNtb290aCBtaWdyYXRpb24gZnJvbSBsZWdhY3kgWVlZWS1NTSB0byBZWVlZLU1NLUREIHdp
dGhvdXQgemVyb2luZyB1c2FnZS4KICAgICAgICBpZiBleGlzdGluZ19jeWNsZVsidmFsdWUiXSBp
biB7bm93X2NuKCkuc3RyZnRpbWUoIiVZLSVtIiksIGN5Y2xlX2lkWzo3XX06CiAgICAgICAgICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgbWV0YSBTRVQgdmFsdWU9PyBX
SEVSRSBrZXk9PyIsCiAgICAgICAgICAgICAgICAoY3ljbGVfaWQsIFRSQUZGSUNfTU9OVEhfTUVU
QV9LRVkpLAogICAgICAgICAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICB0cnk6CiAgICAgICAg
b3MuY2htb2QoREJfUEFUSCwgMG82MDApCiAgICBleGNlcHQgRmlsZU5vdEZvdW5kRXJyb3I6CiAg
ICAgICAgcGFzcwogICAgcmV0dXJuIGNvbm4KCgpkZWYgY29ubmVjdF9yZWFkb25seSgpIC0+IHNx
bGl0ZTMuQ29ubmVjdGlvbjoKICAgICIiIk9wZW4gU1FMaXRlIGluIHJlYWQtb25seSBtb2RlIChX
QUwtc2FmZSwgbmV2ZXIgYWNxdWlyZXMgYSB3cml0ZSBsb2NrKS4iIiIKICAgIGlmIG5vdCBEQl9Q
QVRILmV4aXN0cygpOgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLmlbDmja7l
upPlsJrmnKrliJ3lp4vljJbjgIIiKQogICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChmIntEQl9Q
QVRILnJlc29sdmUoKS5hc191cmkoKX0/bW9kZT1ybyIsIHVyaT1UcnVlLCB0aW1lb3V0PTEwKQog
ICAgY29ubi5yb3dfZmFjdG9yeSA9IHNxbGl0ZTMuUm93CiAgICByZXR1cm4gY29ubgoKCkBjb250
ZXh0bGliLmNvbnRleHRtYW5hZ2VyCmRlZiBwcm9jZXNzX2xvY2soKToKICAgIFdPUktfRElSLm1r
ZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIGxvY2tfcGF0aCA9IFdPUktfRElS
IC8gInNiLXVzZXIubG9jayIKICAgIHdpdGggbG9ja19wYXRoLm9wZW4oImErIiwgZW5jb2Rpbmc9
InV0Zi04IikgYXMgbG9ja19maWxlOgogICAgICAgIG9zLmNobW9kKGxvY2tfcGF0aCwgMG82MDAp
CiAgICAgICAgaWYgZmNudGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGZjbnRsLmZsb2NrKGxv
Y2tfZmlsZS5maWxlbm8oKSwgZmNudGwuTE9DS19FWCkKICAgICAgICB5aWVsZAoKCmRlZiBwYXJz
ZV9xdW90YV9nYih2YWx1ZTogc3RyKSAtPiBpbnQ6CiAgICB0cnk6CiAgICAgICAgYW1vdW50ID0g
ZGVjaW1hbC5EZWNpbWFsKHZhbHVlKQogICAgZXhjZXB0IGRlY2ltYWwuSW52YWxpZE9wZXJhdGlv
biBhcyBleGM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqblv4Xpobvm
mK/mlbDlrZfvvIzljZXkvY3kuLogR0LvvJswIOihqOekuuS4jemZkOmHj+OAgiIpIGZyb20gZXhj
CiAgICBpZiBub3QgYW1vdW50LmlzX2Zpbml0ZSgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigi5rWB6YeP6aKd5bqm5b+F6aG75piv5pyJ6ZmQ5pWw5a2X77yM5Y2V5L2N5Li6IEdC77ybMCDo
oajnpLrkuI3pmZDph4/jgIIiKQogICAgaWYgYW1vdW50IDwgMDoKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoIua1gemHj+mineW6puS4jeiDveWwj+S6jiAw44CCIikKICAgIHF1b3RhX2J5dGVz
ID0gaW50KGFtb3VudCAqIEdJQikKICAgIGlmIHF1b3RhX2J5dGVzID4gMiAqKiA2MyAtIDE6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqbov4flpKfjgIIiKQogICAgcmV0
dXJuIHF1b3RhX2J5dGVzCgoKZGVmIHBhcnNlX3NlcnZlcl9xdW90YV90Yih2YWx1ZTogc3RyKSAt
PiBpbnQ6CiAgICB0cnk6CiAgICAgICAgYW1vdW50ID0gZGVjaW1hbC5EZWNpbWFsKHZhbHVlKQog
ICAgZXhjZXB0IGRlY2ltYWwuSW52YWxpZE9wZXJhdGlvbiBhcyBleGM6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzljZXkvY3k
uLogVELjgIIiKSBmcm9tIGV4YwogICAgaWYgbm90IGFtb3VudC5pc19maW5pdGUoKSBvciBhbW91
bnQgPD0gMDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacjeWKoeWZqOaciOa1gemHj+W/
hemhu+aYr+Wkp+S6jiAwIOeahOaciemZkOaVsOWtl++8jOWNleS9jeS4uiBUQuOAgiIpCiAgICBx
dW90YV9ieXRlcyA9IGludChhbW91bnQgKiBUSUIpCiAgICBpZiBxdW90YV9ieXRlcyA+IDIgKiog
NjMgLSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK
6ZmQ6L+H5aSn44CCIikKICAgIHJldHVybiBxdW90YV9ieXRlcwoKCmRlZiBmbXRfZ2IodmFsdWU6
IGludCkgLT4gc3RyOgogICAgcmV0dXJuIGYie3ZhbHVlIC8gR0lCOi4yZn0gR0IiCgoKZGVmIGZt
dF90cmFmZmljKHZhbHVlOiBpbnQpIC0+IHN0cjoKICAgIGlmIHZhbHVlID49IFRJQjoKICAgICAg
ICByZXR1cm4gZiJ7dmFsdWUgLyBUSUI6LjJmfSBUQiIKICAgIHJldHVybiBmbXRfZ2IodmFsdWUp
CgoKZGVmIG5vd19jbigpIC0+IGR0LmRhdGV0aW1lOgogICAgcmV0dXJuIGR0LmRhdGV0aW1lLm5v
dyhUWl9DTikKCgpkZWYgdG9kYXlfY25fc3RyKCkgLT4gc3RyOgogICAgcmV0dXJuIG5vd19jbigp
LnN0cmZ0aW1lKCIlWS0lbS0lZCIpCgoKZGVmIHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KHZhbHVl
OiBvYmplY3QpIC0+IGludDoKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGJvb2wpOgogICAgICAg
IHJhaXNlIE1hbmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5YiwIDMxIOS5
i+mXtOeahOaVtOaVsOOAgiIpCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAgICAg
IGRheSA9IHZhbHVlCiAgICBlbGlmIGlzaW5zdGFuY2UodmFsdWUsIHN0cikgYW5kIHZhbHVlLnN0
cmlwKCkuaXNkaWdpdCgpOgogICAgICAgIGRheSA9IGludCh2YWx1ZS5zdHJpcCgpKQogICAgZWxz
ZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemHjee9ruaXpeW/hemhu+aYryAx
IOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgaWYgbm90IDEgPD0gZGF5IDw9IDMxOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5Yiw
IDMxIOS5i+mXtOeahOaVtOaVsOOAgiIpCiAgICByZXR1cm4gZGF5CgoKZGVmIHBhcnNlX25vdGUo
dmFsdWU6IG9iamVjdCkgLT4gc3RyOgogICAgaWYgdmFsdWUgaXMgTm9uZToKICAgICAgICByZXR1
cm4gIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHZhbHVlLCBzdHIpOgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcigi5aSH5rOo5b+F6aG75piv5a2X56ym5Liy44CCIikKICAgIGNsZWFuZWQgPSB2
YWx1ZS5zdHJpcCgpCiAgICBpZiBsZW4oY2xlYW5lZCkgPiBNQVhfTk9URV9MRU5HVEg6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5aSH5rOo6ZW/5bqm5LiN6IO96LaF6L+HIHtNQVhfTk9U
RV9MRU5HVEh9IOS4quWtl+espuOAgiIpCiAgICByZXR1cm4gY2xlYW5lZAoKCmRlZiBwYXJzZV9l
eHBpcmVzX2F0KHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIHZhbHVlIGlzIE5vbmU6CiAg
ICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIsOacn+aXpeacn+agvOW8j+aXoOaViO+8jOW6lOS4uiBZ
WVlZLU1NLUREIOaIlueVmeepuuOAgiIpCiAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQogICAg
aWYgbm90IGNsZWFuZWQ6CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgREFURV9SRS5mdWxs
bWF0Y2goY2xlYW5lZCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6XmnJ/m
oLzlvI/ml6DmlYjvvIzlupTkuLogWVlZWS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAgdHJ5Ogog
ICAgICAgIGR0LmRhdGUuZnJvbWlzb2Zvcm1hdChjbGVhbmVkKQogICAgZXhjZXB0IFZhbHVlRXJy
b3IgYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel5pyf5LiN5piv
5pyJ5pWI55qE5YWs5Y6G5pel5pyf44CCIikgZnJvbSBleGMKICAgIHJldHVybiBjbGVhbmVkCgoK
ZGVmIHBhcnNlX3N1Yl9tb2RlKHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIG5vdCBpc2lu
c3RhbmNlKHZhbHVlLCBzdHIpIG9yIHZhbHVlIG5vdCBpbiBWQUxJRF9TVUJfTU9ERVM6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKCLorqLpmIXmqKHlvI/lj6rog73mmK8gY2FtcHVzIOaIliBu
b3JtYWzjgIIiKQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIGlzX3VzZXJfZXhwaXJlZChyb3c6IHNx
bGl0ZTMuUm93LCB0b2RheTogc3RyIHwgTm9uZSA9IE5vbmUpIC0+IGJvb2w6CiAgICBpZiByb3db
ImlzX2FkbWluIl06CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBleHBpcmVzX2F0ID0gcm93WyJl
eHBpcmVzX2F0Il0KICAgIGlmIG5vdCBleHBpcmVzX2F0OgogICAgICAgIHJldHVybiBGYWxzZQog
ICAgcmVmID0gdG9kYXlfY25fc3RyKCkgaWYgdG9kYXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAgICBy
ZXR1cm4gcmVmID4gZXhwaXJlc19hdAoKCmRlZiBleHBpcmVzX2F0X3VuaXhfdHMoZXhwaXJlc19h
dDogc3RyKSAtPiBpbnQgfCBOb25lOgogICAgaWYgbm90IGV4cGlyZXNfYXQ6CiAgICAgICAgcmV0
dXJuIE5vbmUKICAgIGRhdGVfb2JqID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KGV4cGlyZXNfYXQp
CiAgICBlbmRfb2ZfZGF5ID0gZHQuZGF0ZXRpbWUoCiAgICAgICAgZGF0ZV9vYmoueWVhciwgZGF0
ZV9vYmoubW9udGgsIGRhdGVfb2JqLmRheSwgMjMsIDU5LCA1OSwgdHppbmZvPVRaX0NOCiAgICAp
CiAgICByZXR1cm4gaW50KGVuZF9vZl9kYXkudGltZXN0YW1wKCkpCgoKZGVmIGJpbGxpbmdfY3lj
bGVfc3RhcnQocmVzZXRfZGF5OiBpbnQsIHRvZGF5OiBkdC5kYXRlIHwgTm9uZSA9IE5vbmUpIC0+
IHN0cjoKICAgIHJlZiA9IG5vd19jbigpLmRhdGUoKSBpZiB0b2RheSBpcyBOb25lIGVsc2UgdG9k
YXkKICAgIGNsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxlbmRhci5tb250aHJhbmdlKHJlZi55
ZWFyLCByZWYubW9udGgpWzFdKQogICAgaWYgcmVmLmRheSA+PSBjbGFtcGVkOgogICAgICAgIHJl
dHVybiBkdC5kYXRlKHJlZi55ZWFyLCByZWYubW9udGgsIGNsYW1wZWQpLmlzb2Zvcm1hdCgpCiAg
ICBpZiByZWYubW9udGggPT0gMToKICAgICAgICBwcmV2X3llYXIsIHByZXZfbW9udGggPSByZWYu
eWVhciAtIDEsIDEyCiAgICBlbHNlOgogICAgICAgIHByZXZfeWVhciwgcHJldl9tb250aCA9IHJl
Zi55ZWFyLCByZWYubW9udGggLSAxCiAgICBwcmV2X2NsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBj
YWxlbmRhci5tb250aHJhbmdlKHByZXZfeWVhciwgcHJldl9tb250aClbMV0pCiAgICByZXR1cm4g
ZHQuZGF0ZShwcmV2X3llYXIsIHByZXZfbW9udGgsIHByZXZfY2xhbXBlZCkuaXNvZm9ybWF0KCkK
CgpkZWYgY3VycmVudF90cmFmZmljX21vbnRoKHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5vbmUp
IC0+IHN0cjoKICAgIGRheSA9IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkgaWYgcmVzZXRfZGF5
IGlzIE5vbmUgZWxzZSByZXNldF9kYXkKICAgIHJldHVybiBiaWxsaW5nX2N5Y2xlX3N0YXJ0KGRh
eSkKCgpkZWYgYmlsbGluZ19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBp
bnQ6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1l
dGEgV0hFUkUga2V5PT8iLCAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksKQogICAgKS5mZXRj
aG9uZSgpCiAgICB0cnk6CiAgICAgICAgdmFsdWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cg
aXMgbm90IE5vbmUgZWxzZSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICBleGNlcHQgKFR5
cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdfUkVT
RVRfREFZCiAgICBpZiBub3QgMSA8PSB2YWx1ZSA8PSAzMToKICAgICAgICB2YWx1ZSA9IERFRkFV
TFRfQklMTElOR19SRVNFVF9EQVkKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBjdXJyZW50X2JpbGxp
bmdfY3ljbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzdHI6CiAgICBkYXkgPSBiaWxs
aW5nX3Jlc2V0X2RheShjb25uKQogICAgaWYgZGF5ID09IERFRkFVTFRfQklMTElOR19SRVNFVF9E
QVk6CiAgICAgICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aCgpCiAgICB0cnk6CiAgICAg
ICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aChkYXkpCiAgICBleGNlcHQgVHlwZUVycm9y
OgogICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9udGgoKQoKCmRlZiBzZXRfYmlsbGlu
Z19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBkYXk6IGludCkgLT4gTm9uZToK
ICAgIHZhbGlkX2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRheSkKICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAi
CiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52
YWx1ZSIsCiAgICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBzdHIodmFsaWRfZGF5
KSksCiAgICApCiAgICAjIFByb3RlY3QgY3VycmVudCBtb250aCB1c2FnZSBmcm9tIGFjY2lkZW50
YWwgcmVzZXQgd2hlbiBjaGFuZ2luZyBiaWxsaW5nIGRheS4KICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAg
Ik9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAg
ICAgICAgKFRSQUZGSUNfTU9OVEhfTUVUQV9LRVksIGJpbGxpbmdfY3ljbGVfc3RhcnQodmFsaWRf
ZGF5KSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIGF1dG9fZGlzYWJsZV9vdmVyX3F1
b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9vbDoKICAgIHJvdyA9IGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChBVVRP
X0RJU0FCTEVfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlzIG5v
dCBOb25lIGFuZCByb3dbInZhbHVlIl0gPT0gIjEiCgoKZGVmIHNldF9hdXRvX2Rpc2FibGVfb3Zl
cl9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6
CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBW
QUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFs
dWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChBVVRPX0RJU0FCTEVfTUVUQV9LRVksICIxIiBp
ZiBlbmFibGVkIGVsc2UgIjAiKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgbm9ybWFs
aXplX2RpcmVjdF9kb21haW4ocmF3OiBvYmplY3QpIC0+IHN0cjoKICAgICIiIkV4dHJhY3QgYW5k
IG5vcm1hbGl6ZSBhbiBlVExEKzEgcm9vdCBkb21haW4gZnJvbSBhIFVSTCwgcnVsZSBsaW5lLCBv
ciBob3N0LiIiIgogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3LCBzdHIpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5Z+f5ZCN5b+F6aG75piv5a2X56ym5Liy44CCIikKICAgIHRleHQgPSBy
YXcuc3RyaXAoKQogICAgaWYgbm90IHRleHQ6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLl
n5/lkI3kuI3og73kuLrnqbrjgIIiKQogICAgaWYgdGV4dC5zdGFydHN3aXRoKCItICIpOgogICAg
ICAgIHRleHQgPSB0ZXh0WzI6XS5zdHJpcCgpCiAgICB1cHBlciA9IHRleHQudXBwZXIoKQogICAg
aWYgdXBwZXIuc3RhcnRzd2l0aCgiRE9NQUlOLVNVRkZJWCwiKSBvciB1cHBlci5zdGFydHN3aXRo
KCJET01BSU4sIik6CiAgICAgICAgcGFydHMgPSB0ZXh0LnNwbGl0KCIsIiwgMikKICAgICAgICB0
ZXh0ID0gcGFydHNbMV0uc3RyaXAoKS5zdHJpcCgiXCInIikgaWYgbGVuKHBhcnRzKSA+PSAyIGVs
c2UgIiIKICAgIGlmIG5vdCB0ZXh0OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaV
iOeahOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGlmICI6Ly8iIGluIHRleHQ6CiAgICAg
ICAgcGFyc2VkID0gdXJsbGliLnBhcnNlLnVybHNwbGl0KHRleHQpCiAgICBlbHNlOgogICAgICAg
IHBhcnNlZCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdCgiaHR0cDovLyIgKyB0ZXh0KQogICAgaG9z
dCA9IChwYXJzZWQuaG9zdG5hbWUgb3IgIiIpLnN0cmlwKCkubG93ZXIoKS5yc3RyaXAoIi4iKQog
ICAgaWYgbm90IGhvc3Qgb3IgbGVuKGhvc3QpID4gMjUzIG9yICIuIiBub3QgaW4gaG9zdCBvciAi
OiIgaW4gaG9zdDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTln5/lkI3m
iJbnvZHlnYDvvJp7cmF3fSIpCiAgICBsYWJlbHMgPSBob3N0LnNwbGl0KCIuIikKICAgIGlmIGFu
eShub3QgRE9NQUlOX0xBQkVMX1JFLmZ1bGxtYXRjaChsYWJlbCkgZm9yIGxhYmVsIGluIGxhYmVs
cyk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A
77yae3Jhd30iKQogICAgaWYgbGFiZWxzWy0xXS5pc2RpZ2l0KCk6CiAgICAgICAgcmFpc2UgTWFu
YWdlckVycm9yKGYi5LuF5pSv5oyB5Z+f5ZCN77yM5LiN5pSv5oyBIElQIOWcsOWdgO+8mntyYXd9
IikKICAgIGlmIGhvc3QgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAgICAgcmV0
dXJuIGhvc3QKICAgIGlmIGxlbihsYWJlbHMpID49IDMgYW5kICIuIi5qb2luKGxhYmVsc1stMjpd
KSBpbiBNVUxUSV9QQVJUX1BVQkxJQ19TVUZGSVhFUzoKICAgICAgICByZXR1cm4gIi4iLmpvaW4o
bGFiZWxzWy0zOl0pCiAgICByZXR1cm4gIi4iLmpvaW4obGFiZWxzWy0yOl0pCgoKZGVmIHBhcnNl
X3VzZXJfZGlyZWN0X3J1bGVfZ3JvdXBzKHJhdzogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAgICBp
ZiBpc2luc3RhbmNlKHJhdywgbGlzdCk6CiAgICAgICAgaXRlbXMgPSByYXcKICAgIGVsaWYgaXNp
bnN0YW5jZShyYXcsIHN0cik6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBwYXJzZWQgPSBqc29u
LmxvYWRzKHJhdykKICAgICAgICBleGNlcHQganNvbi5KU09ORGVjb2RlRXJyb3I6CiAgICAgICAg
ICAgIHJldHVybiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUykKICAgICAgICBpZiBub3QgaXNp
bnN0YW5jZShwYXJzZWQsIGxpc3QpOgogICAgICAgICAgICByZXR1cm4gbGlzdChESVJFQ1RfUlVM
RV9HUk9VUF9JRFMpCiAgICAgICAgaXRlbXMgPSBwYXJzZWQKICAgIGVsc2U6CiAgICAgICAgcmV0
dXJuIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAgYWxsb3dlZCA9IHtpdGVtIGZvciBp
dGVtIGluIGl0ZW1zIGlmIGlzaW5zdGFuY2UoaXRlbSwgc3RyKSBhbmQgaXRlbSBpbiBESVJFQ1Rf
UlVMRV9HUk9VUF9JRFN9CiAgICByZXR1cm4gW2dpZCBmb3IgZ2lkIGluIERJUkVDVF9SVUxFX0dS
T1VQX0lEUyBpZiBnaWQgaW4gYWxsb3dlZF0KCgpkZWYgdmFsaWRhdGVfZGlyZWN0X3J1bGVfZ3Jv
dXBzX2lucHV0KGdyb3Vwczogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAgICBpZiBub3QgaXNpbnN0
YW5jZShncm91cHMsIGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiZ3JvdXBzIOW/
hemhu+aYr+WIhue7hCBJRCDmlbDnu4TjgIIiKQogICAgc2Vlbjogc2V0W3N0cl0gPSBzZXQoKQog
ICAgZm9yIGl0ZW0gaW4gZ3JvdXBzOgogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGl0ZW0sIHN0
cikgb3IgaXRlbSBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAgICAgICAgICByYWlz
ZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTnm7Tov57op4TliJnliIbnu4TvvJp7aXRlbX0iKQog
ICAgICAgIHNlZW4uYWRkKGl0ZW0pCiAgICByZXR1cm4gW2dpZCBmb3IgZ2lkIGluIERJUkVDVF9S
VUxFX0dST1VQX0lEUyBpZiBnaWQgaW4gc2Vlbl0KCgpkZWYgbG9hZF9kaXJlY3RfcnVsZXNfY29u
ZmlnKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBy
b3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUg
a2V5PT8iLCAoRElSRUNUX1JVTEVTX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgcmF3
OiBkaWN0W3N0ciwgb2JqZWN0XSA9IHt9CiAgICBpZiByb3cgaXMgbm90IE5vbmU6CiAgICAgICAg
dHJ5OgogICAgICAgICAgICBwYXJzZWQgPSBqc29uLmxvYWRzKHJvd1sidmFsdWUiXSkKICAgICAg
ICAgICAgaWYgaXNpbnN0YW5jZShwYXJzZWQsIGRpY3QpOgogICAgICAgICAgICAgICAgcmF3ID0g
cGFyc2VkCiAgICAgICAgZXhjZXB0IGpzb24uSlNPTkRlY29kZUVycm9yOgogICAgICAgICAgICBy
YXcgPSB7fQogICAgcmF3X2VuYWJsZWQgPSByYXcuZ2V0KCJlbmFibGVkX2dyb3VwcyIsIERFRkFV
TFRfR0xPQkFMX0RJUkVDVF9SVUxFU1siZW5hYmxlZF9ncm91cHMiXSkKICAgIGlmIGlzaW5zdGFu
Y2UocmF3X2VuYWJsZWQsIGxpc3QpOgogICAgICAgIGVuYWJsZWRfc2V0ID0ge2cgZm9yIGcgaW4g
cmF3X2VuYWJsZWQgaWYgaXNpbnN0YW5jZShnLCBzdHIpIGFuZCBnIGluIERJUkVDVF9SVUxFX0dS
T1VQX0lEU30KICAgICAgICBlbmFibGVkX2dyb3VwcyA9IFtnaWQgZm9yIGdpZCBpbiBESVJFQ1Rf
UlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGluIGVuYWJsZWRfc2V0XQogICAgZWxzZToKICAgICAgICBl
bmFibGVkX2dyb3VwcyA9IFsiY3VzdG9tIl0KICAgIHJhd19kaXNhYmxlZCA9IHJhdy5nZXQoImRp
c2FibGVkX2RvbWFpbnMiLCBbXSkKICAgIGRpc2FibGVkX2RvbWFpbnM6IGxpc3Rbc3RyXSA9IFtd
CiAgICBpZiBpc2luc3RhbmNlKHJhd19kaXNhYmxlZCwgbGlzdCk6CiAgICAgICAgc2Vlbl9kaXNh
YmxlZDogc2V0W3N0cl0gPSBzZXQoKQogICAgICAgIGZvciBpdGVtIGluIHJhd19kaXNhYmxlZDoK
ICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShpdGVtLCBzdHIpOgogICAgICAgICAgICAgICAgdHJ5
OgogICAgICAgICAgICAgICAgICAgIGRvbSA9IG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGl0ZW0p
CiAgICAgICAgICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAgICAgICAgICAg
IGNvbnRpbnVlCiAgICAgICAgICAgICAgICBpZiBkb20gbm90IGluIHNlZW5fZGlzYWJsZWQ6CiAg
ICAgICAgICAgICAgICAgICAgc2Vlbl9kaXNhYmxlZC5hZGQoZG9tKQogICAgICAgICAgICAgICAg
ICAgIGRpc2FibGVkX2RvbWFpbnMuYXBwZW5kKGRvbSkKICAgICAgICBkaXNhYmxlZF9kb21haW5z
LnNvcnQoKQogICAgcmF3X2N1c3RvbSA9IHJhdy5nZXQoImN1c3RvbV9lbnRyaWVzIiwgW10pCiAg
ICBjdXN0b21fZW50cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgaWYgaXNp
bnN0YW5jZShyYXdfY3VzdG9tLCBsaXN0KToKICAgICAgICBzZWVuX3BhaXJzOiBzZXRbdHVwbGVb
c3RyLCBzdHJdXSA9IHNldCgpCiAgICAgICAgZm9yIGVudHJ5IGluIHJhd19jdXN0b206CiAgICAg
ICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVudHJ5LCBkaWN0KToKICAgICAgICAgICAgICAgIGNv
bnRpbnVlCiAgICAgICAgICAgIGdyb3VwID0gZW50cnkuZ2V0KCJncm91cCIpCiAgICAgICAgICAg
IGlmIG5vdCBpc2luc3RhbmNlKGdyb3VwLCBzdHIpIG9yIGdyb3VwIG5vdCBpbiBESVJFQ1RfUlVM
RV9HUk9VUF9JRFM6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICB0cnk6CiAg
ICAgICAgICAgICAgICBkb21haW4gPSBub3JtYWxpemVfZGlyZWN0X2RvbWFpbihlbnRyeS5nZXQo
ImRvbWFpbiIpKQogICAgICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAgICAg
ICAgY29udGludWUKICAgICAgICAgICAgcGFpciA9IChncm91cCwgZG9tYWluKQogICAgICAgICAg
ICBpZiBwYWlyIGluIHNlZW5fcGFpcnM6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAg
ICAgICBzZWVuX3BhaXJzLmFkZChwYWlyKQogICAgICAgICAgICBsYWJlbCA9IGVudHJ5LmdldCgi
bGFiZWwiLCAiIikKICAgICAgICAgICAgbGFiZWxfc3RyID0gbGFiZWwuc3RyaXAoKVs6TUFYX05P
VEVfTEVOR1RIXSBpZiBpc2luc3RhbmNlKGxhYmVsLCBzdHIpIGVsc2UgIiIKICAgICAgICAgICAg
ZW5hYmxlZF92YWwgPSBlbnRyeS5nZXQoImVuYWJsZWQiLCBUcnVlKQogICAgICAgICAgICBjdXN0
b21fZW50cmllcy5hcHBlbmQoewogICAgICAgICAgICAgICAgImdyb3VwIjogZ3JvdXAsCiAgICAg
ICAgICAgICAgICAiZG9tYWluIjogZG9tYWluLAogICAgICAgICAgICAgICAgImxhYmVsIjogbGFi
ZWxfc3RyLAogICAgICAgICAgICAgICAgImVuYWJsZWQiOiBib29sKGVuYWJsZWRfdmFsKSwKICAg
ICAgICAgICAgfSkKICAgIHJldHVybiB7CiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogZW5hYmxl
ZF9ncm91cHMsCiAgICAgICAgImRpc2FibGVkX2RvbWFpbnMiOiBkaXNhYmxlZF9kb21haW5zLAog
ICAgICAgICJjdXN0b21fZW50cmllcyI6IGN1c3RvbV9lbnRyaWVzLAogICAgfQoKCkRJUkVDVF9D
SEVDS19NQVhfRE9NQUlOUyA9IDE1MAoKCmRlZiBfaXNfcHVibGljX2lwKGlwX3N0cjogc3RyKSAt
PiBib29sOgogICAgdHJ5OgogICAgICAgIGlwX29iaiA9IGlwYWRkcmVzcy5pcF9hZGRyZXNzKGlw
X3N0cikKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIHJldHVybiBGYWxzZQogICAgcmV0
dXJuIG5vdCAoCiAgICAgICAgaXBfb2JqLmlzX3ByaXZhdGUKICAgICAgICBvciBpcF9vYmouaXNf
bG9vcGJhY2sKICAgICAgICBvciBpcF9vYmouaXNfbGlua19sb2NhbAogICAgICAgIG9yIGlwX29i
ai5pc19tdWx0aWNhc3QKICAgICAgICBvciBpcF9vYmouaXNfcmVzZXJ2ZWQKICAgICAgICBvciBp
cF9vYmouaXNfdW5zcGVjaWZpZWQKICAgICkKCgpkZWYgX3Byb2JlX2hvc3RfdGNwX3Rscyhob3N0
OiBzdHIsIHRpbWVvdXQ6IGZsb2F0ID0gMi41KSAtPiB0dXBsZVtib29sLCBpbnQgfCBOb25lLCBz
dHJdOgogICAgdHJ5OgogICAgICAgIGFkZHJfaW5mb3MgPSBzb2NrZXQuZ2V0YWRkcmluZm8oaG9z
dCwgTm9uZSwgcHJvdG89c29ja2V0LklQUFJPVE9fVENQKQogICAgZXhjZXB0IChzb2NrZXQuZ2Fp
ZXJyb3IsIE9TRXJyb3IpOgogICAgICAgIHJldHVybiBGYWxzZSwgTm9uZSwgIkROUyDop6PmnpDl
pLHotKUiCgogICAgdGFyZ2V0czogbGlzdFt0dXBsZVtpbnQsIHN0cl1dID0gW10KICAgIHNlZW5f
aXBzOiBzZXRbc3RyXSA9IHNldCgpCiAgICBmb3IgZmFtaWx5LCBfc29ja3R5cGUsIF9wcm90bywg
X2Nhbm9uLCBzb2NrYWRkciBpbiBhZGRyX2luZm9zOgogICAgICAgIGlwX3N0ciA9IHNvY2thZGRy
WzBdCiAgICAgICAgaWYgaXBfc3RyIGluIHNlZW5faXBzOgogICAgICAgICAgICBjb250aW51ZQog
ICAgICAgIHNlZW5faXBzLmFkZChpcF9zdHIpCiAgICAgICAgaWYgX2lzX3B1YmxpY19pcChpcF9z
dHIpOgogICAgICAgICAgICB0YXJnZXRzLmFwcGVuZCgoZmFtaWx5LCBpcF9zdHIpKQoKICAgIGlm
IG5vdCB0YXJnZXRzOgogICAgICAgIHJldHVybiBGYWxzZSwgTm9uZSwgIuW3suaLpuaIqumdnuWF
rOe9kSBJUCIKCiAgICBzc2xfY3R4ID0gc3NsLmNyZWF0ZV9kZWZhdWx0X2NvbnRleHQoKQogICAg
bGFzdF9lcnIgPSAi6L+e5o6l6LaF5pe25oiW6KKr5ouS57udIgogICAgZm9yIHBvcnQsIHVzZV90
bHMgaW4gKCg0NDMsIFRydWUpLCAoODAsIEZhbHNlKSk6CiAgICAgICAgZm9yIGZhbWlseSwgaXBf
c3RyIGluIHRhcmdldHNbOjJdOgogICAgICAgICAgICBzb2NrOiBzb2NrZXQuc29ja2V0IHwgTm9u
ZSA9IE5vbmUKICAgICAgICAgICAgdDAgPSB0aW1lLm1vbm90b25pYygpCiAgICAgICAgICAgIHRy
eToKICAgICAgICAgICAgICAgIHNvY2sgPSBzb2NrZXQuc29ja2V0KGZhbWlseSwgc29ja2V0LlNP
Q0tfU1RSRUFNKQogICAgICAgICAgICAgICAgc29jay5zZXR0aW1lb3V0KHRpbWVvdXQpCiAgICAg
ICAgICAgICAgICBzb2NrLmNvbm5lY3QoKGlwX3N0ciwgcG9ydCkpCiAgICAgICAgICAgICAgICBp
ZiB1c2VfdGxzOgogICAgICAgICAgICAgICAgICAgIHdpdGggc3NsX2N0eC53cmFwX3NvY2tldChz
b2NrLCBzZXJ2ZXJfaG9zdG5hbWU9aG9zdCkgYXMgdGxzX3NvY2s6CiAgICAgICAgICAgICAgICAg
ICAgICAgIHRsc19zb2NrLmdldHBlZXJjZXJ0KGJpbmFyeV9mb3JtPVRydWUpCiAgICAgICAgICAg
ICAgICBlbGFwc2VkX21zID0gbWF4KDEsIGludCgodGltZS5tb25vdG9uaWMoKSAtIHQwKSAqIDEw
MDApKQogICAgICAgICAgICAgICAgcmV0dXJuIFRydWUsIGVsYXBzZWRfbXMsICIiCiAgICAgICAg
ICAgIGV4Y2VwdCBzc2wuU1NMRXJyb3I6CiAgICAgICAgICAgICAgICAjIFRMUyByZWFjaGVkIHRo
ZSBwZWVyIHNlcnZlciBldmVuIGlmIGNlcnQgZGlmZmVycyBvbiBhcGV4IGRvbWFpbgogICAgICAg
ICAgICAgICAgZWxhcHNlZF9tcyA9IG1heCgxLCBpbnQoKHRpbWUubW9ub3RvbmljKCkgLSB0MCkg
KiAxMDAwKSkKICAgICAgICAgICAgICAgIHJldHVybiBUcnVlLCBlbGFwc2VkX21zLCAiIgogICAg
ICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIGxhc3RfZXJyID0gIui/nuaO
pei2heaXtuaIluiiq+aLkue7nSIKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAg
IGlmIHNvY2sgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
ICAgICAgICAgICAgICBzb2NrLmNsb3NlKCkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgT1NF
cnJvcjoKICAgICAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgcmV0dXJuIEZhbHNlLCBOb25l
LCBsYXN0X2VycgoKCmRlZiBjaGVja19kaXJlY3RfZG9tYWluKGRvbWFpbjogc3RyLCB0aW1lb3V0
OiBmbG9hdCA9IDIuNSkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBub3JtYWxpemVkID0gbm9y
bWFsaXplX2RpcmVjdF9kb21haW4oZG9tYWluKQogICAgaWYgbm9ybWFsaXplZCBpbiBNVUxUSV9Q
QVJUX1BVQkxJQ19TVUZGSVhFUzoKICAgICAgICByZXR1cm4gewogICAgICAgICAgICAiZG9tYWlu
Ijogbm9ybWFsaXplZCwKICAgICAgICAgICAgIm9rIjogVHJ1ZSwKICAgICAgICAgICAgImxhdGVu
Y3lfbXMiOiBOb25lLAogICAgICAgICAgICAic3RhdHVzIjogInN1ZmZpeCIsCiAgICAgICAgICAg
ICJtZXNzYWdlIjogIuWFrOWFseWQjue8gOinhOWImSIsCiAgICAgICAgfQogICAgb2ssIGxhdGVu
Y3lfbXMsIGVyciA9IF9wcm9iZV9ob3N0X3RjcF90bHMobm9ybWFsaXplZCwgdGltZW91dD10aW1l
b3V0KQogICAgaWYgb2s6CiAgICAgICAgcmV0dXJuIHsKICAgICAgICAgICAgImRvbWFpbiI6IG5v
cm1hbGl6ZWQsCiAgICAgICAgICAgICJvayI6IFRydWUsCiAgICAgICAgICAgICJsYXRlbmN5X21z
IjogbGF0ZW5jeV9tcywKICAgICAgICAgICAgInN0YXR1cyI6ICJvayIsCiAgICAgICAgICAgICJt
ZXNzYWdlIjogIiIsCiAgICAgICAgfQogICAgaWYgbm90IG5vcm1hbGl6ZWQuc3RhcnRzd2l0aCgi
d3d3LiIpOgogICAgICAgIG9rMiwgbGF0ZW5jeTIsIGVycjIgPSBfcHJvYmVfaG9zdF90Y3BfdGxz
KGYid3d3Lntub3JtYWxpemVkfSIsIHRpbWVvdXQ9dGltZW91dCkKICAgICAgICBpZiBvazI6CiAg
ICAgICAgICAgIHJldHVybiB7CiAgICAgICAgICAgICAgICAiZG9tYWluIjogbm9ybWFsaXplZCwK
ICAgICAgICAgICAgICAgICJvayI6IFRydWUsCiAgICAgICAgICAgICAgICAibGF0ZW5jeV9tcyI6
IGxhdGVuY3kyLAogICAgICAgICAgICAgICAgInN0YXR1cyI6ICJvayIsCiAgICAgICAgICAgICAg
ICAibWVzc2FnZSI6ICIiLAogICAgICAgICAgICB9CiAgICAgICAgZXJyID0gZXJyMiBvciBlcnIK
ICAgIHJldHVybiB7CiAgICAgICAgImRvbWFpbiI6IG5vcm1hbGl6ZWQsCiAgICAgICAgIm9rIjog
RmFsc2UsCiAgICAgICAgImxhdGVuY3lfbXMiOiBOb25lLAogICAgICAgICJzdGF0dXMiOiAiZmFp
bCIsCiAgICAgICAgIm1lc3NhZ2UiOiBlcnIgb3IgIuaXoOazlei/nuaOpSIsCiAgICB9CgoKZGVm
IGNoZWNrX2RpcmVjdF9kb21haW5zKGRvbWFpbnM6IGxpc3Rbc3RyXSwgdGltZW91dDogZmxvYXQg
PSAyLjUpIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgdW5pcXVlX2RvbWFpbnM6IGxpc3Rbc3Ry
XSA9IFtdCiAgICBzZWVuOiBzZXRbc3RyXSA9IHNldCgpCiAgICBmb3IgcmF3IGluIGRvbWFpbnM6
CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocmF3LCBzdHIpIG9yIG5vdCByYXcuc3RyaXAoKToK
ICAgICAgICAgICAgY29udGludWUKICAgICAgICB0cnk6CiAgICAgICAgICAgIGQgPSBub3JtYWxp
emVfZGlyZWN0X2RvbWFpbihyYXcpCiAgICAgICAgZXhjZXB0IE1hbmFnZXJFcnJvcjoKICAgICAg
ICAgICAgY29udGludWUKICAgICAgICBpZiBkIG5vdCBpbiBzZWVuOgogICAgICAgICAgICBzZWVu
LmFkZChkKQogICAgICAgICAgICB1bmlxdWVfZG9tYWlucy5hcHBlbmQoZCkKICAgIGlmIG5vdCB1
bmlxdWVfZG9tYWluczoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+36Iez
5bCR5o+Q5L6b5LiA5Liq5ZCI5rOV5Z+f5ZCN44CCIikKICAgIGlmIGxlbih1bmlxdWVfZG9tYWlu
cykgPiBESVJFQ1RfQ0hFQ0tfTUFYX0RPTUFJTlM6CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDQwMCwgZiLljZXmrKHmnIDlpJrmo4DmtYsge0RJUkVDVF9DSEVDS19NQVhfRE9NQUlOU30g
5Liq5Z+f5ZCN44CCIikKCiAgICByZXN1bHRzX21hcDogZGljdFtzdHIsIGRpY3Rbc3RyLCBvYmpl
Y3RdXSA9IHt9CiAgICB3b3JrZXJzID0gbWluKDEwLCBsZW4odW5pcXVlX2RvbWFpbnMpKQogICAg
d2l0aCBjb25jdXJyZW50LmZ1dHVyZXMuVGhyZWFkUG9vbEV4ZWN1dG9yKG1heF93b3JrZXJzPXdv
cmtlcnMpIGFzIHBvb2w6CiAgICAgICAgZnV0dXJlcyA9IHtwb29sLnN1Ym1pdChjaGVja19kaXJl
Y3RfZG9tYWluLCBkLCB0aW1lb3V0KTogZCBmb3IgZCBpbiB1bmlxdWVfZG9tYWluc30KICAgICAg
ICBmb3IgZnV0IGluIGNvbmN1cnJlbnQuZnV0dXJlcy5hc19jb21wbGV0ZWQoZnV0dXJlcyk6CiAg
ICAgICAgICAgIGQgPSBmdXR1cmVzW2Z1dF0KICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAg
ICAgcmVzdWx0c19tYXBbZF0gPSBmdXQucmVzdWx0KCkKICAgICAgICAgICAgZXhjZXB0IEV4Y2Vw
dGlvbjoKICAgICAgICAgICAgICAgIHJlc3VsdHNfbWFwW2RdID0gewogICAgICAgICAgICAgICAg
ICAgICJkb21haW4iOiBkLAogICAgICAgICAgICAgICAgICAgICJvayI6IEZhbHNlLAogICAgICAg
ICAgICAgICAgICAgICJsYXRlbmN5X21zIjogTm9uZSwKICAgICAgICAgICAgICAgICAgICAic3Rh
dHVzIjogImZhaWwiLAogICAgICAgICAgICAgICAgICAgICJtZXNzYWdlIjogIuajgOa1i+W8guW4
uCIsCiAgICAgICAgICAgICAgICB9CgogICAgb3JkZXJlZCA9IFtyZXN1bHRzX21hcFtkXSBmb3Ig
ZCBpbiB1bmlxdWVfZG9tYWluc10KICAgIG9rX2NvdW50ID0gc3VtKDEgZm9yIGl0ZW0gaW4gb3Jk
ZXJlZCBpZiBpdGVtWyJvayJdKQogICAgZmFpbF9jb3VudCA9IGxlbihvcmRlcmVkKSAtIG9rX2Nv
dW50CiAgICBsYXRlbmNpZXMgPSBbaW50KGl0ZW1bImxhdGVuY3lfbXMiXSkgZm9yIGl0ZW0gaW4g
b3JkZXJlZCBpZiBpc2luc3RhbmNlKGl0ZW0uZ2V0KCJsYXRlbmN5X21zIiksIGludCldCiAgICBh
dmdfbGF0ZW5jeSA9IGludChyb3VuZChzdW0obGF0ZW5jaWVzKSAvIGxlbihsYXRlbmNpZXMpKSkg
aWYgbGF0ZW5jaWVzIGVsc2UgTm9uZQogICAgcmV0dXJuIHsKICAgICAgICAicmVzdWx0cyI6IG9y
ZGVyZWQsCiAgICAgICAgInN1bW1hcnkiOiB7CiAgICAgICAgICAgICJ0b3RhbCI6IGxlbihvcmRl
cmVkKSwKICAgICAgICAgICAgIm9rIjogb2tfY291bnQsCiAgICAgICAgICAgICJmYWlsIjogZmFp
bF9jb3VudCwKICAgICAgICAgICAgImF2Z19sYXRlbmN5X21zIjogYXZnX2xhdGVuY3ksCiAgICAg
ICAgfSwKICAgIH0KCgpkZWYgZGlyZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBjZmcgPSBsb2FkX2RpcmVjdF9y
dWxlc19jb25maWcoY29ubikKICAgIHJldHVybiB7CiAgICAgICAgInByZXNldHMiOiBjb3B5LmRl
ZXBjb3B5KERJUkVDVF9SVUxFX1BSRVNFVFMpLAogICAgICAgICJlbmFibGVkX2dyb3VwcyI6IGNm
Z1siZW5hYmxlZF9ncm91cHMiXSwKICAgICAgICAiZGlzYWJsZWRfZG9tYWlucyI6IGNmZ1siZGlz
YWJsZWRfZG9tYWlucyJdLAogICAgICAgICJjdXN0b21fZW50cmllcyI6IGNmZ1siY3VzdG9tX2Vu
dHJpZXMiXSwKICAgICAgICAiYWxsX2dyb3VwcyI6IGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURT
KSwKICAgIH0KCgpkZWYgc2F2ZV9kaXJlY3RfcnVsZXNfY29uZmlnKAogICAgY29ubjogc3FsaXRl
My5Db25uZWN0aW9uLCBkYXRhOiBkaWN0W3N0ciwgb2JqZWN0XQopIC0+IGRpY3Rbc3RyLCBvYmpl
Y3RdOgogICAgZW5hYmxlZF9ncm91cHMgPSB2YWxpZGF0ZV9kaXJlY3RfcnVsZV9ncm91cHNfaW5w
dXQoZGF0YS5nZXQoImVuYWJsZWRfZ3JvdXBzIiwgW10pKQogICAgcmF3X2Rpc2FibGVkID0gZGF0
YS5nZXQoImRpc2FibGVkX2RvbWFpbnMiLCBbXSkKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhd19k
aXNhYmxlZCwgbGlzdCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJkaXNhYmxlZF9kb21h
aW5zIOW/hemhu+aYr+Wfn+WQjeaVsOe7hOOAgiIpCiAgICBkaXNhYmxlZF9zZXQ6IHNldFtzdHJd
ID0gc2V0KCkKICAgIGZvciBpdGVtIGluIHJhd19kaXNhYmxlZDoKICAgICAgICBkaXNhYmxlZF9z
ZXQuYWRkKG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGl0ZW0pKQogICAgZGlzYWJsZWRfZG9tYWlu
cyA9IHNvcnRlZChkaXNhYmxlZF9zZXQpCgogICAgcmF3X2N1c3RvbSA9IGRhdGEuZ2V0KCJjdXN0
b21fZW50cmllcyIsIFtdKQogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2N1c3RvbSwgbGlzdCk6
CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJjdXN0b21fZW50cmllcyDlv4XpobvmmK/mnaHn
m67mlbDnu4TjgIIiKQogICAgY3VzdG9tX2VudHJpZXM6IGxpc3RbZGljdFtzdHIsIG9iamVjdF1d
ID0gW10KICAgIHNlZW5fcGFpcnM6IHNldFt0dXBsZVtzdHIsIHN0cl1dID0gc2V0KCkKICAgIGZv
ciBlbnRyeSBpbiByYXdfY3VzdG9tOgogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVudHJ5LCBk
aWN0KToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJjdXN0b21fZW50cmllcyDkuK3n
moTmr4/kuIDpobnlv4XpobvmmK/lr7nosaHjgIIiKQogICAgICAgIGdyb3VwID0gZW50cnkuZ2V0
KCJncm91cCIpCiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZ3JvdXAsIHN0cikgb3IgZ3JvdXAg
bm90IGluIERJUkVDVF9SVUxFX0dST1VQX0lEUzoKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKGYi5peg5pWI55qE55u06L+e6KeE5YiZ5YiG57uE77yae2dyb3VwfSIpCiAgICAgICAgZG9t
YWluID0gbm9ybWFsaXplX2RpcmVjdF9kb21haW4oZW50cnkuZ2V0KCJkb21haW4iKSkKICAgICAg
ICBsYWJlbCA9IHBhcnNlX25vdGUoZW50cnkuZ2V0KCJsYWJlbCIsICIiKSkKICAgICAgICBlbmFi
bGVkX3ZhbCA9IGVudHJ5LmdldCgiZW5hYmxlZCIsIFRydWUpCiAgICAgICAgaWYgbm90IGlzaW5z
dGFuY2UoZW5hYmxlZF92YWwsIGJvb2wpOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
ImN1c3RvbV9lbnRyaWVzW10uZW5hYmxlZCDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAg
IHBhaXIgPSAoZ3JvdXAsIGRvbWFpbikKICAgICAgICBpZiBwYWlyIGluIHNlZW5fcGFpcnM6CiAg
ICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgc2Vlbl9wYWlycy5hZGQocGFpcikKICAgICAgICBj
dXN0b21fZW50cmllcy5hcHBlbmQoewogICAgICAgICAgICAiZ3JvdXAiOiBncm91cCwKICAgICAg
ICAgICAgImRvbWFpbiI6IGRvbWFpbiwKICAgICAgICAgICAgImxhYmVsIjogbGFiZWwsCiAgICAg
ICAgICAgICJlbmFibGVkIjogZW5hYmxlZF92YWwsCiAgICAgICAgfSkKICAgIG5vcm1hbGl6ZWQg
PSB7CiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogZW5hYmxlZF9ncm91cHMsCiAgICAgICAgImRp
c2FibGVkX2RvbWFpbnMiOiBkaXNhYmxlZF9kb21haW5zLAogICAgICAgICJjdXN0b21fZW50cmll
cyI6IGN1c3RvbV9lbnRyaWVzLAogICAgfQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNF
UlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJ
Q1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoCiAg
ICAgICAgICAgIERJUkVDVF9SVUxFU19NRVRBX0tFWSwKICAgICAgICAgICAganNvbi5kdW1wcyhu
b3JtYWxpemVkLCBlbnN1cmVfYXNjaWk9RmFsc2UsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSksCiAg
ICAgICAgKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiBkaXJlY3RfcnVsZXNf
YXBpX3BheWxvYWQoY29ubikKCgpkZWYgdXNlcl9lZmZlY3RpdmVfZGlyZWN0X2RvbWFpbnMoCiAg
ICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sCiAgICByb3c6IHNxbGl0ZTMuUm93LAogICAgY2Zn
OiBkaWN0W3N0ciwgb2JqZWN0XSB8IE5vbmUgPSBOb25lLAopIC0+IGxpc3Rbc3RyXToKICAgIGNv
bmZpZyA9IGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uKSBpZiBjZmcgaXMgTm9uZSBlbHNl
IGNmZwogICAgZ2xvYmFsX2VuYWJsZWQgPSBzZXQoY29uZmlnWyJlbmFibGVkX2dyb3VwcyJdKQog
ICAgdXNlcl9ncm91cHNfcmF3ID0gKAogICAgICAgIHJvd1siZGlyZWN0X3J1bGVfZ3JvdXBzIl0K
ICAgICAgICBpZiAiZGlyZWN0X3J1bGVfZ3JvdXBzIiBpbiByb3cua2V5cygpCiAgICAgICAgZWxz
ZSBERUZBVUxUX1VTRVJfRElSRUNUX1JVTEVfR1JPVVBTX0pTT04KICAgICkKICAgIHVzZXJfZW5h
YmxlZCA9IHNldChwYXJzZV91c2VyX2RpcmVjdF9ydWxlX2dyb3Vwcyh1c2VyX2dyb3Vwc19yYXcp
KQogICAgYWN0aXZlX2dyb3VwcyA9IGdsb2JhbF9lbmFibGVkICYgdXNlcl9lbmFibGVkCiAgICBk
aXNhYmxlZF9kb21haW5zID0gc2V0KGNvbmZpZ1siZGlzYWJsZWRfZG9tYWlucyJdKQogICAgZG9t
YWluczogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIGdpZCBpbiBhY3RpdmVfZ3JvdXBzOgogICAg
ICAgIHByZXNldCA9IERJUkVDVF9SVUxFX1BSRVNFVFMuZ2V0KGdpZCkKICAgICAgICBpZiBub3Qg
cHJlc2V0OgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZvciBpdGVtIGluIHByZXNldFsi
ZG9tYWlucyJdOgogICAgICAgICAgICBkb20gPSBpdGVtWyJkb21haW4iXQogICAgICAgICAgICBp
ZiBkb20gbm90IGluIGRpc2FibGVkX2RvbWFpbnM6CiAgICAgICAgICAgICAgICBkb21haW5zLmFk
ZChkb20pCiAgICBmb3IgZW50cnkgaW4gY29uZmlnWyJjdXN0b21fZW50cmllcyJdOgogICAgICAg
IGlmIGVudHJ5WyJlbmFibGVkIl0gYW5kIGVudHJ5WyJncm91cCJdIGluIGFjdGl2ZV9ncm91cHM6
CiAgICAgICAgICAgIGRvbWFpbnMuYWRkKGVudHJ5WyJkb21haW4iXSkKICAgIHJldHVybiBzb3J0
ZWQoZG9tYWlucykKCgpkZWYgcmVuZGVyX3VzZXJfZGlyZWN0X3J1bGVzX3lhbWwoY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uLCByb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAgICBkb21haW5zID0g
dXNlcl9lZmZlY3RpdmVfZGlyZWN0X2RvbWFpbnMoY29ubiwgcm93KQogICAgaWYgbm90IGRvbWFp
bnM6CiAgICAgICAgcmV0dXJuICJwYXlsb2FkOiBbXVxuIgogICAgcmV0dXJuICJwYXlsb2FkOlxu
IiArICJcbiIuam9pbihmIiAgLSBET01BSU4tU1VGRklYLHtkfSIgZm9yIGQgaW4gZG9tYWlucykg
KyAiXG4iCgoKZGVmIHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
bikgLT4gaW50OgogICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRh
IFdIRVJFIGtleT0/IiwgKFNFUlZFUl9RVU9UQV9NRVRBX0tFWSwpKS5mZXRjaG9uZSgpCiAgICB0
cnk6CiAgICAgICAgdmFsdWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cgaXMgbm90IE5vbmUg
ZWxzZSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBCiAgICBleGNlcHQgKFR5cGVFcnJvciwg
VmFsdWVFcnJvcik6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RB
CiAgICBpZiB2YWx1ZSA8PSAwIG9yIHZhbHVlID4gMiAqKiA2MyAtIDE6CiAgICAgICAgdmFsdWUg
PSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
IklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBD
T05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAg
IChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cih2YWx1ZSkpLAogICAgKQogICAgY29ubi5jb21t
aXQoKQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90YShjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24sIHF1b3RhX2J5dGVzOiBpbnQpIC0+IE5vbmU6CiAgICBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8s
PykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVk
ZWQudmFsdWUiLAogICAgICAgIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cihxdW90YV9ieXRl
cykpLAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBzdWJzY3JpcHRpb25fdXNhZ2Uocm93
OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6
IGludCkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBzaGFyZWQgPSBib29sKHJvd1siaXNfYWRt
aW4iXSkgb3Igcm93WyJxdW90YV9ieXRlcyJdID09IDAKICAgIGlmIHNoYXJlZDoKICAgICAgICB1
cGxvYWQgPSBzdW0oaXRlbVsidXBsb2FkX2J5dGVzIl0gZm9yIGl0ZW0gaW4gZXZlcnlvbmUpCiAg
ICAgICAgZG93bmxvYWQgPSBzdW0oaXRlbVsiZG93bmxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBl
dmVyeW9uZSkKICAgICAgICB0b3RhbCA9IHNlcnZlcl9xdW90YQogICAgZWxzZToKICAgICAgICB1
cGxvYWQgPSByb3dbInVwbG9hZF9ieXRlcyJdCiAgICAgICAgZG93bmxvYWQgPSByb3dbImRvd25s
b2FkX2J5dGVzIl0KICAgICAgICB0b3RhbCA9IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgdXNlZCA9
IHVwbG9hZCArIGRvd25sb2FkCiAgICByZXR1cm4gewogICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1
cGxvYWQsCiAgICAgICAgImRvd25sb2FkX2J5dGVzIjogZG93bmxvYWQsCiAgICAgICAgInVzZWRf
Ynl0ZXMiOiB1c2VkLAogICAgICAgICJ0b3RhbF9ieXRlcyI6IHRvdGFsLAogICAgICAgICJyZW1h
aW5pbmdfYnl0ZXMiOiBtYXgodG90YWwgLSB1c2VkLCAwKSwKICAgICAgICAidXNlc19zZXJ2ZXJf
cXVvdGEiOiBzaGFyZWQsCiAgICB9CgoKZGVmIHN1YnNjcmlwdGlvbl91c2VyaW5mb19oZWFkZXIo
cm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVv
dGE6IGludCkgLT4gc3RyOgogICAgdXNhZ2UgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVy
eW9uZSwgc2VydmVyX3F1b3RhKQogICAgaGVhZGVyID0gKAogICAgICAgIGYidXBsb2FkPXt1c2Fn
ZVsndXBsb2FkX2J5dGVzJ119OyBkb3dubG9hZD17dXNhZ2VbJ2Rvd25sb2FkX2J5dGVzJ119OyAi
CiAgICAgICAgZiJ0b3RhbD17dXNhZ2VbJ3RvdGFsX2J5dGVzJ119IgogICAgKQogICAgZXhwaXJl
X3RzID0gZXhwaXJlc19hdF91bml4X3RzKHJvd1siZXhwaXJlc19hdCJdKSBpZiBub3Qgcm93WyJp
c19hZG1pbiJdIGVsc2UgTm9uZQogICAgaWYgZXhwaXJlX3RzIGlzIG5vdCBOb25lOgogICAgICAg
IGhlYWRlciArPSBmIjsgZXhwaXJlPXtleHBpcmVfdHN9IgogICAgcmV0dXJuIGhlYWRlcgoKCmRl
ZiBzdWJzY3JpcHRpb25fY29udGVudF9kaXNwb3NpdGlvbihyb3c6IHNxbGl0ZTMuUm93KSAtPiBz
dHI6CiAgICAiIiJSZXR1cm4gUkZDIDU5ODcgQ29udGVudC1EaXNwb3NpdGlvbiBmaWxlbmFtZSBz
byBDbGFzaCBjbGllbnRzIHNob3cgY2xlYW4gbW9kZS1zcGVjaWZpYyBuYW1lcy4iIiIKICAgIHN1
Yl9tb2RlID0gcm93WyJzdWJfbW9kZSJdIGlmICJzdWJfbW9kZSIgaW4gcm93LmtleXMoKSBlbHNl
ICJjYW1wdXMiCiAgICBpZiBzdWJfbW9kZSA9PSAibm9ybWFsIjoKICAgICAgICBhc2NpaV9uYW1l
ID0gIm5vcm1hbC1wcm94eSIKICAgICAgICB1dGY4X25hbWUgPSAi5bi46KeE5Luj55CGIgogICAg
ZWxzZToKICAgICAgICBhc2NpaV9uYW1lID0gImNhbXB1cy1mcmVlIgogICAgICAgIHV0ZjhfbmFt
ZSA9ICLmoKHlm63lhY3mtYEiCiAgICBlbmNvZGVkID0gdXJsbGliLnBhcnNlLnF1b3RlKHV0Zjhf
bmFtZSwgc2FmZT0iIikKICAgIHJldHVybiBmJ2F0dGFjaG1lbnQ7IGZpbGVuYW1lPSJ7YXNjaWlf
bmFtZX0iOyBmaWxlbmFtZSo9VVRGLThcJ1wne2VuY29kZWR9JwoKCmRlZiB1c2FnZV9zdGF0dXMo
cm93OiBzcWxpdGUzLlJvdywgKiwgY29tcGFjdDogYm9vbCA9IEZhbHNlKSAtPiBzdHI6CiAgICB1
c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgaWYg
bm90IHJvd1siZW5hYmxlZCJdOgogICAgICAgIHJldHVybiBmIntyb3dbJ3VzZXJuYW1lJ119IOW3
suWBnOeUqCDlt7LnlKh7Zm10X2diKHVzZWQpfSIKICAgIHF1b3RhID0gcm93WyJxdW90YV9ieXRl
cyJdCiAgICBpZiBxdW90YSA9PSAwOgogICAgICAgIHJldHVybiBmIntyb3dbJ3VzZXJuYW1lJ119
IOW3sueUqHtmbXRfZ2IodXNlZCl9IOWPr+eUqOS4jemZkOmHjyIKICAgIHJlbWFpbmluZyA9IG1h
eChxdW90YSAtIHVzZWQsIDApCiAgICBwcmVmaXggPSAi4pqg77iP6LaF6aKdICIgaWYgdXNlZCA+
PSBxdW90YSBlbHNlICIiCiAgICBpZiBjb21wYWN0OgogICAgICAgIHJldHVybiBmIntwcmVmaXh9
e3Jvd1sndXNlcm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Y+v55Soe2ZtdF9nYihyZW1h
aW5pbmcpfSDpmZDpop17Zm10X2diKHF1b3RhKX0iCiAgICByZXR1cm4gZiJ7cHJlZml4fXtyb3db
J3VzZXJuYW1lJ119IOW3sueUqHtmbXRfZ2IodXNlZCl9IOWJqeS9mXtmbXRfZ2IocmVtYWluaW5n
KX0g6ZmQ6aKde2ZtdF9nYihxdW90YSl9IgoKCmRlZiBhY3RpdmVfdXNlcnMoY29ubjogc3FsaXRl
My5Db25uZWN0aW9uKSAtPiBsaXN0W3NxbGl0ZTMuUm93XToKICAgIHJldHVybiBjb25uLmV4ZWN1
dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgZW5hYmxlZD0xIE9SREVSIEJZIGlkIikuZmV0
Y2hhbGwoKQoKCmRlZiBhbGxfdXNlcnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBsaXN0
W3NxbGl0ZTMuUm93XToKICAgIHJldHVybiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNl
cnMgT1JERVIgQlkgaWQiKS5mZXRjaGFsbCgpCgoKZGVmIGZpbmRfYmFzZV9oeTJfY29uZmlnKCkg
LT4gdHVwbGVbUGF0aCwgZGljdF06CiAgICBwcmVmZXJyZWQgPSBDT05GX0RJUiAvICIxMl9oeXN0
ZXJpYTJfaW5ib3VuZHMuanNvbiIKICAgIGNhbmRpZGF0ZXMgPSBbcHJlZmVycmVkXSBpZiBwcmVm
ZXJyZWQuZXhpc3RzKCkgZWxzZSBbXQogICAgY2FuZGlkYXRlcy5leHRlbmQoCiAgICAgICAgcCBm
b3IgcCBpbiBzb3J0ZWQoQ09ORl9ESVIuZ2xvYigiKmh5c3RlcmlhMl9pbmJvdW5kcy5qc29uIikp
CiAgICAgICAgaWYgcCAhPSBwcmVmZXJyZWQgYW5kIG5vdCBwLm5hbWUuc3RhcnRzd2l0aCgiMzBf
c2J1c2VyXyIpCiAgICApCiAgICBmb3IgcGF0aCBpbiBjYW5kaWRhdGVzOgogICAgICAgIHRyeToK
ICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMocGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0
Zi04IikpCiAgICAgICAgICAgIGluYm91bmQgPSBkYXRhLmdldCgiaW5ib3VuZHMiLCBbXSlbMF0K
ICAgICAgICAgICAgaWYgaW5ib3VuZC5nZXQoInR5cGUiKSA9PSAiaHlzdGVyaWEyIjoKICAgICAg
ICAgICAgICAgIHJldHVybiBwYXRoLCBpbmJvdW5kCiAgICAgICAgZXhjZXB0IChPU0Vycm9yLCBq
c29uLkpTT05EZWNvZGVFcnJvciwgSW5kZXhFcnJvciwgVHlwZUVycm9yKToKICAgICAgICAgICAg
Y29udGludWUKICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5Yiw5Z+656GAIEh5c3Rlcmlh
MiDlhaXnq5nphY3nva7vvIzor7flhYjnlKjkuLvohJrmnKzlronoo4UgSHlzdGVyaWEy44CCIikK
CgpkZWYgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgLT4gdHVwbGVbUGF0aCwgZGljdF0gfCBOb25l
OgogICAgcHJlZmVycmVkID0gQ09ORl9ESVIgLyAiMTNfdHVpY19pbmJvdW5kcy5qc29uIgogICAg
Y2FuZGlkYXRlcyA9IFtwcmVmZXJyZWRdIGlmIHByZWZlcnJlZC5leGlzdHMoKSBlbHNlIFtdCiAg
ICBjYW5kaWRhdGVzLmV4dGVuZCgKICAgICAgICBwIGZvciBwIGluIHNvcnRlZChDT05GX0RJUi5n
bG9iKCIqdHVpY19pbmJvdW5kcy5qc29uIikpCiAgICAgICAgaWYgcCAhPSBwcmVmZXJyZWQgYW5k
IG5vdCBwLm5hbWUuc3RhcnRzd2l0aCgiMzFfc2J1c2VyXyIpCiAgICApCiAgICBmb3IgcGF0aCBp
biBjYW5kaWRhdGVzOgogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMo
cGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikpCiAgICAgICAgICAgIGluYm91bmQgPSBk
YXRhLmdldCgiaW5ib3VuZHMiLCBbXSlbMF0KICAgICAgICAgICAgaWYgaW5ib3VuZC5nZXQoInR5
cGUiKSA9PSAidHVpYyI6CiAgICAgICAgICAgICAgICByZXR1cm4gcGF0aCwgaW5ib3VuZAogICAg
ICAgIGV4Y2VwdCAoT1NFcnJvciwganNvbi5KU09ORGVjb2RlRXJyb3IsIEluZGV4RXJyb3IsIFR5
cGVFcnJvcik6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICByZXR1cm4gTm9uZQoKCmRlZiBiYXNl
X3Byb3h5X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgogICAgcGF0aCA9IFNVQlNDUklCRV9ESVIgLyAi
cHJveGllcyIKICAgIGlmIG5vdCBwYXRoLmV4aXN0cygpOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi5pyq5om+5YiwIHN1YnNjcmliZS9wcm94aWVz77yM6K+35YWI5ZCv55So6K6i6ZiF5bm2
55Sf5oiQ6IqC54K55L+h5oGv44CCIikKICAgIHJlc3VsdCA9IFsKICAgICAgICBsaW5lIGZvciBs
aW5lIGluIHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpLnNwbGl0bGluZXMoKQogICAg
ICAgIGlmICgidHlwZTogaHlzdGVyaWEyIiBpbiBsaW5lIG9yICJ0eXBlOiB0dWljIiBpbiBsaW5l
KQogICAgICAgIGFuZCBsaW5lLmxzdHJpcCgpLnN0YXJ0c3dpdGgoIi0iKQogICAgXQogICAgaWYg
bm90IGFueSgidHlwZTogaHlzdGVyaWEyIiBpbiBsaW5lIGZvciBsaW5lIGluIHJlc3VsdCk6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLln7rnoYDorqLpmIXkuK3msqHmnIkgSHlzdGVyaWEy
IOiKgueCueOAgiIpCiAgICBpZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZSBh
bmQgbm90IGFueSgidHlwZTogdHVpYyIgaW4gbGluZSBmb3IgbGluZSBpbiByZXN1bHQpOgogICAg
ICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5bey5a6J6KOFIFRVSUPvvIzkvYbln7rnoYDorqLpmIXk
uK3msqHmnIkgVFVJQyDoioLngrnjgIIiKQoKICAgICMgQ2xhc2gg5Lya6buY6K6k6YCJ5LitIHNl
bGVjdCDnu4Tph4znmoTnrKzkuIDkuKroioLngrnjgILml6Dorrrlronoo4Xml7bnvZHljaHlnLDl
nYDnmoQKICAgICMg5Y6f5aeL6aG65bqP5aaC5L2V77yM6YO95oqK5Y+M5Y2P6K6u55qEIElQdjYg
6IqC54K55pS+5ZyoIElQdjQg6IqC54K55YmN6Z2i77yb5ZCM5LiACiAgICAjIOWcsOWdgOaXj+WG
heS7jeS/neaMgSBIeXN0ZXJpYTIvVFVJQyDlkozlkITlnLDlnYDljp/mnInnmoTnqLPlrprpobrl
uo/jgIIKICAgIGRlZiBpc19pcHY2X3Byb3h5KGxpbmU6IHN0cikgLT4gYm9vbDoKICAgICAgICBt
YXRjaCA9IHJlLnNlYXJjaChyIig/Ol58LFxzKilzZXJ2ZXI6XHMqKFwiW15cIl0qXCJ8J1teJ10q
J3xbXix9XHNdKykiLCBsaW5lKQogICAgICAgIGlmIG1hdGNoIGlzIE5vbmU6CiAgICAgICAgICAg
IHJldHVybiBGYWxzZQogICAgICAgIHNlcnZlciA9IG1hdGNoLmdyb3VwKDEpLnN0cmlwKCJcIidb
XSIpCiAgICAgICAgcmV0dXJuICI6IiBpbiBzZXJ2ZXIKCiAgICByZXR1cm4gKAogICAgICAgIFts
aW5lIGZvciBsaW5lIGluIHJlc3VsdCBpZiBpc19pcHY2X3Byb3h5KGxpbmUpXQogICAgICAgICsg
W2xpbmUgZm9yIGxpbmUgaW4gcmVzdWx0IGlmIG5vdCBpc19pcHY2X3Byb3h5KGxpbmUpXQogICAg
KQoKCmRlZiBiYXNlX2h5Ml9wcm94eV9saW5lcygpIC0+IGxpc3Rbc3RyXToKICAgIHJldHVybiBb
bGluZSBmb3IgbGluZSBpbiBiYXNlX3Byb3h5X2xpbmVzKCkgaWYgInR5cGU6IGh5c3RlcmlhMiIg
aW4gbGluZV0KCgpkZWYgc3Vic2NyaXB0aW9uX2Jhc2VfdXJsX3N0YXRlX3BhdGgoKSAtPiBQYXRo
OgogICAgIiIiUmV0dXJuIHRoZSByb290LW9ubHkgc3RhdGUgZmlsZSB3cml0dGVuIGJ5IHRoZSBp
bnN0YWxsZXIuCgogICAgU3RyaWN0IG11bHRpLXVzZXIgaW5zdGFsbGF0aW9ucyBpbnRlbnRpb25h
bGx5IGhhdmUgbm8gcHVibGljIHN1YnNjcmlwdGlvbgogICAgVVJMLCBzbyB0aGUgbWFuYWdlciBt
dXN0IG5vdCB0cnkgdG8gcmVjb25zdHJ1Y3QgaXRzIG93biBhZGRyZXNzIGZyb20gYW4KICAgIGV4
dGVybmFsbHkgcmVhY2hhYmxlIHN1YnNjcmlwdGlvbiBwYXRoLgogICAgIiIiCiAgICByZXR1cm4g
VVNFUlNfRElSIC8gInN1YnNjcmlwdGlvbi1iYXNlLXVybCIKCgpkZWYgc3Vic2NyaXB0aW9uX2Jh
c2VfdXJsKCkgLT4gc3RyOgogICAgc3RhdGVfcGF0aCA9IHN1YnNjcmlwdGlvbl9iYXNlX3VybF9z
dGF0ZV9wYXRoKCkKICAgIGlmIHN0YXRlX3BhdGguZXhpc3RzKCk6CiAgICAgICAgdmFsdWUgPSBz
dGF0ZV9wYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiLCBlcnJvcnM9InN0cmljdCIpLnN0
cmlwKCkucnN0cmlwKCIvIikKICAgICAgICBpZiByZS5mdWxsbWF0Y2gociJodHRwcz86Ly8oPzpc
W1teXS9cc10rXF18W0EtWmEtejAtOS4tXSspKD86OlswLTldezEsNX0pPyIsIHZhbHVlKToKICAg
ICAgICAgICAgcmV0dXJuIHZhbHVlCiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi6K6i6ZiF
5pyN5Yqh5Zmo5Zyw5Z2A54q25oCB5paH5Lu25peg5pWI77yae3N0YXRlX3BhdGh9IikKCiAgICAj
IENvbXBhdGliaWxpdHkgd2l0aCBpbnN0YWxsYXRpb25zIGNyZWF0ZWQgYmVmb3JlIHN0cmljdCBt
dWx0aS11c2VyIG1vZGUuCiAgICBzb3VyY2VzID0gW1dPUktfRElSIC8gImxpc3QiLCBTVUJTQ1JJ
QkVfRElSIC8gImNsYXNoLWNhbXB1cy1mcmVlIiwgU1VCU0NSSUJFX0RJUiAvICJjbGFzaCJdCiAg
ICBwYXR0ZXJucyA9IFsKICAgICAgICByZS5jb21waWxlKHIiKGh0dHBzPzovLyg/OlxbW15dXStc
XXxbXi9cc10rPykoPzo6XGQrKT8pL1teL1xzXSsvY2xhc2gtY2FtcHVzLWZyZWUiKSwKICAgICAg
ICByZS5jb21waWxlKHIidXJsOlxzKihodHRwcz86Ly8oPzpcW1teXV0rXF18W14vXHNdKz8pKD86
OlxkKyk/KS9bXi9cc10rL3Byb3hpZXMiKSwKICAgIF0KICAgIGZvciBwYXRoIGluIHNvdXJjZXM6
CiAgICAgICAgaWYgbm90IHBhdGguZXhpc3RzKCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
ICAgdGV4dCA9IEFOU0lfUkUuc3ViKCIiLCBwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgi
LCBlcnJvcnM9Imlnbm9yZSIpKQogICAgICAgIGZvciBwYXR0ZXJuIGluIHBhdHRlcm5zOgogICAg
ICAgICAgICBtYXRjaCA9IHBhdHRlcm4uc2VhcmNoKHRleHQpCiAgICAgICAgICAgIGlmIG1hdGNo
OgogICAgICAgICAgICAgICAgcmV0dXJuIG1hdGNoLmdyb3VwKDEpLnJzdHJpcCgiLyIpCiAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoIuaXoOazleS7jueOsOacieiuoumYheaWh+S7tuehruWumuiuoumY
heacjeWKoeWZqOWcsOWdgOOAguivt+WFiOi/kOihjOS4u+iEmuacrOafpeeci+iKgueCueS/oeaB
r+OAgiIpCgoKZGVmIGF0b21pY193cml0ZShwYXRoOiBQYXRoLCBjb250ZW50OiBzdHIsIG1vZGU6
IGludCA9IDBvNjAwKSAtPiBOb25lOgogICAgcGF0aC5wYXJlbnQubWtkaXIocGFyZW50cz1UcnVl
LCBleGlzdF9vaz1UcnVlKQogICAgdGVtcCA9IHBhdGgud2l0aF9uYW1lKGYiLntwYXRoLm5hbWV9
Lntvcy5nZXRwaWQoKX0udG1wIikKICAgIHRlbXAud3JpdGVfdGV4dChjb250ZW50LCBlbmNvZGlu
Zz0idXRmLTgiKQogICAgb3MuY2htb2QodGVtcCwgbW9kZSkKICAgIG9zLnJlcGxhY2UodGVtcCwg
cGF0aCkKCgpkZWYgeWFtbF9xdW90ZSh2YWx1ZTogc3RyKSAtPiBzdHI6CiAgICByZXR1cm4ganNv
bi5kdW1wcyh2YWx1ZSwgZW5zdXJlX2FzY2lpPUZhbHNlKQoKCmRlZiB0dWljX3V1aWQocm93OiBz
cWxpdGUzLlJvdykgLT4gc3RyOgogICAgIiIiRGVyaXZlIGEgc3RhYmxlIG5vbi1zZWNyZXQgVFVJ
QyBVVUlEIGZyb20gdGhlIHJvdGF0YWJsZSB1c2VyIHBhc3N3b3JkLiIiIgogICAgcmV0dXJuIHN0
cih1dWlkLnV1aWQ1KHV1aWQuTkFNRVNQQUNFX1VSTCwgZiJzYi11c2VyLXR1aWM6e3Jvd1sncGFz
c3dvcmQnXX0iKSkKCgpkZWYgY3VzdG9taXplX3Byb3h5X2xpbmUobGluZTogc3RyLCByb3c6IHNx
bGl0ZTMuUm93LCBuYW1lOiBzdHIpIC0+IHN0cjoKICAgIHVwZGF0ZWQgPSByZS5zdWIociduYW1l
OlxzKiJbXiJdKiInLCBmIm5hbWU6IHt5YW1sX3F1b3RlKG5hbWUpfSIsIGxpbmUsIGNvdW50PTEp
CiAgICBpZiAidHlwZTogdHVpYyIgaW4gbGluZToKICAgICAgICBpZiBub3Qgcm93WyJ0dWljX3Bv
cnQiXToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi55So5oi3IHtyb3dbJ3VzZXJu
YW1lJ119IOWwmuacquWIhumFjSBUVUlDIOerr+WPo+OAgiIpCiAgICAgICAgdXBkYXRlZCA9IHJl
LnN1YihyInBvcnQ6XHMqWzAtOV0rIiwgZiJwb3J0OiB7cm93Wyd0dWljX3BvcnQnXX0iLCB1cGRh
dGVkLCBjb3VudD0xKQogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJ1dWlkOlxzKlteLH1dKyIs
IGYidXVpZDoge3lhbWxfcXVvdGUodHVpY191dWlkKHJvdykpfSIsIHVwZGF0ZWQsIGNvdW50PTEp
CiAgICBlbHNlOgogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJwb3J0OlxzKlswLTldKyIsIGYi
cG9ydDoge3Jvd1sncG9ydCddfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUu
c3ViKHIicGFzc3dvcmQ6XHMqW14sfV0rIiwgZiJwYXNzd29yZDoge3lhbWxfcXVvdGUocm93Wydw
YXNzd29yZCddKX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgdXBkYXRlZCA9IHJlLnN1YihyIiw/
XHMqcG9ydHM6XHMqW14sXSssXHMqaG9wLWludGVydmFsOlxzKlteLF0rIiwgIiIsIHVwZGF0ZWQs
IGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLFxzKnJlYWxtLW9wdHM6XHMqXHsuKlx9
KD89XH0pIiwgIiIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICByZXR1cm4gdXBkYXRlZAoKCmRlZiB1
c2VyX3Byb3h5X2xpbmVzKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMu
Um93XSkgLT4gbGlzdFtzdHJdOgogICAgYmFzZV9saW5lcyA9IGJhc2VfcHJveHlfbGluZXMoKQog
ICAgcmVzdWx0ID0gW10KICAgIGZvciBpbmRleCwgbGluZSBpbiBlbnVtZXJhdGUoYmFzZV9saW5l
cywgMSk6CiAgICAgICAgbWF0Y2ggPSByZS5zZWFyY2gociduYW1lOlxzKiIoW14iXSopIicsIGxp
bmUpCiAgICAgICAgcHJvdG9jb2wgPSAiVFVJQyIgaWYgInR5cGU6IHR1aWMiIGluIGxpbmUgZWxz
ZSAiSHlzdGVyaWEyIgogICAgICAgIG9yaWdpbmFsX25hbWUgPSBtYXRjaC5ncm91cCgxKSBpZiBt
YXRjaCBlbHNlIGYie3Byb3RvY29sfSAje2luZGV4fSIKICAgICAgICAjIOecn+WunuiKgueCueWP
quS/neeVmeato+W4uOWQjeensOOAgua1gemHj+S/oeaBr+WNleeLrOaUvuWFpeS4gOS4quS4jeWP
guS4jua1i+mAn+aIluWIhua1geeahOS7o+eQhue7hOOAggogICAgICAgIHJlc3VsdC5hcHBlbmQo
Y3VzdG9taXplX3Byb3h5X2xpbmUobGluZSwgcm93LCBvcmlnaW5hbF9uYW1lKSkKICAgIHJldHVy
biByZXN1bHQKCgpkZWYgdXNhZ2VfcHJveHlfbmFtZShyb3c6IHNxbGl0ZTMuUm93LCBzZXJ2ZXJf
cXVvdGE6IGludCwgc2VydmVyX3JlbWFpbmluZzogaW50KSAtPiBzdHI6CiAgICAiIiJSZXR1cm4g
b25lIGRpc3BsYXktb25seSBwcm94eSBuYW1lIGZvciBvbmUgdmlzaWJsZSB1c2VyJ3MgdXNhZ2Uu
IiIiCiAgICByb2xlID0gIueuoeeQhuWRmCIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgIueUqOaI
tyIKICAgIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwOgogICAgICAgIHVzZWQgPSByb3dbInVw
bG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAgICAgc3RhdGUgPSAi5bey
5YGc55SoICIgaWYgbm90IHJvd1siZW5hYmxlZCJdIGVsc2UgIiIKICAgICAgICByZXR1cm4gKAog
ICAgICAgICAgICBmIvCfk4oge3JvbGV9IHtyb3dbJ3VzZXJuYW1lJ119IHtzdGF0ZX3lt7LnlKh7
Zm10X3RyYWZmaWModXNlZCl9ICIKICAgICAgICAgICAgZiLlhbHkuqvlj6/nlKh7Zm10X3RyYWZm
aWMoc2VydmVyX3JlbWFpbmluZyl9IOaciOS4iumZkHtmbXRfdHJhZmZpYyhzZXJ2ZXJfcXVvdGEp
fSIKICAgICAgICApCiAgICByZXR1cm4gZiLwn5OKIHtyb2xlfSB7dXNhZ2Vfc3RhdHVzKHJvdywg
Y29tcGFjdD1UcnVlKX0iCgoKZGVmIHN1YnNjcmlwdGlvbl9zdW1tYXJ5X3Byb3h5X25hbWUoCiAg
ICByb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9x
dW90YTogaW50CikgLT4gc3RyOgogICAgdXNhZ2UgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBl
dmVyeW9uZSwgc2VydmVyX3F1b3RhKQogICAgaWYgdXNhZ2VbInVzZXNfc2VydmVyX3F1b3RhIl06
CiAgICAgICAgcmV0dXJuICgKICAgICAgICAgICAgZiLwn5OKIOaciOa1gemHj+aAu+iuoSDlt7Ln
lKh7Zm10X3RyYWZmaWModXNhZ2VbJ3VzZWRfYnl0ZXMnXSl9ICIKICAgICAgICAgICAgZiLlj6/n
lKh7Zm10X3RyYWZmaWModXNhZ2VbJ3JlbWFpbmluZ19ieXRlcyddKX0g5LiK6ZmQe2ZtdF90cmFm
ZmljKHVzYWdlWyd0b3RhbF9ieXRlcyddKX0iCiAgICAgICAgKQogICAgcmV0dXJuIHVzYWdlX3By
b3h5X25hbWUocm93LCBzZXJ2ZXJfcXVvdGEsIG1heChzZXJ2ZXJfcXVvdGEgLSB1c2FnZVsidXNl
ZF9ieXRlcyJdLCAwKSkKCgpkZWYgYWRkX3VzYWdlX3Byb3h5X2dyb3VwKAogICAgY29uZmlnOiBz
dHIsIHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwgc2VydmVy
X3F1b3RhOiBpbnQKKSAtPiBzdHI6CiAgICAiIiJJbnNlcnQgb25lIGZpeGVkIHVzYWdlIGdyb3Vw
IGJhY2tlZCBvbmx5IGJ5IGxvY2FsIGRpcmVjdCBkaXNwbGF5IGl0ZW1zLiIiIgogICAgdXNhZ2Ug
PSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwgc2VydmVyX3F1b3RhKQogICAgaWYg
dXNhZ2VbInVzZXNfc2VydmVyX3F1b3RhIl06CiAgICAgICAgbmFtZXMgPSBbc3Vic2NyaXB0aW9u
X3N1bW1hcnlfcHJveHlfbmFtZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpXQogICAgICAg
IG5hbWVzLmV4dGVuZCgKICAgICAgICAgICAgdXNhZ2VfcHJveHlfbmFtZShpdGVtLCBzZXJ2ZXJf
cXVvdGEsIHVzYWdlWyJyZW1haW5pbmdfYnl0ZXMiXSkKICAgICAgICAgICAgZm9yIGl0ZW0gaW4g
ZXZlcnlvbmUKICAgICAgICApCiAgICBlbHNlOgogICAgICAgIG5hbWVzID0gW3N1YnNjcmlwdGlv
bl9zdW1tYXJ5X3Byb3h5X25hbWUocm93LCBldmVyeW9uZSwgc2VydmVyX3F1b3RhKV0KICAgIGRp
c3BsYXlfcHJveGllcyA9ICIiLmpvaW4oCiAgICAgICAgZiIgIC0gbmFtZToge3lhbWxfcXVvdGUo
bmFtZSl9XG4iCiAgICAgICAgIiAgICB0eXBlOiBkaXJlY3RcbiIKICAgICAgICAiICAgIHVkcDog
dHJ1ZVxuIgogICAgICAgIGZvciBuYW1lIGluIG5hbWVzCiAgICApCiAgICBncm91cCA9ICgKICAg
ICAgICBmIiAgLSBuYW1lOiB7eWFtbF9xdW90ZSgn8J+TiiDmlbTkvZPmtYHph4/mo4DmtYsnKX1c
biIKICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICIgICAgcHJveGllczpcbiIK
ICAgICAgICArICIiLmpvaW4oZiIgICAgICAtIHt5YW1sX3F1b3RlKG5hbWUpfVxuIiBmb3IgbmFt
ZSBpbiBuYW1lcykKICAgICkKICAgIHVwZGF0ZWQsIHByb3hpZXNfY291bnQgPSByZS5zdWJuKAog
ICAgICAgIHIiKD9tKV5wcm94aWVzOlsgXHRdKiQiLCBmInByb3hpZXM6XG57ZGlzcGxheV9wcm94
aWVzfSIsIGNvbmZpZywgY291bnQ9MQogICAgKQogICAgaWYgcHJveGllc19jb3VudCAhPSAxOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5p2/57y65bCRIHByb3hpZXPvvIzm
l6Dms5XliqDlhaXmtYHph4/kv6Hmga/lsZXnpLrpobnjgIIiKQogICAgdXBkYXRlZCwgZ3JvdXBz
X2NvdW50ID0gcmUuc3VibigKICAgICAgICByIig/bSlecHJveHktZ3JvdXBzOlsgXHRdKiQiLCBm
InByb3h5LWdyb3Vwczpcbntncm91cH0iLCB1cGRhdGVkLCBjb3VudD0xCiAgICApCiAgICBpZiBn
cm91cHNfY291bnQgIT0gMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuiuoumYheaooead
v+e8uuWwkSBwcm94eS1ncm91cHPvvIzml6Dms5XliqDlhaXmtYHph4/kv6Hmga/ku6PnkIbnu4Tj
gIIiKQogICAgcmV0dXJuIHVwZGF0ZWQKCgpkZWYgYXBwbHlfY2FtcHVzX21vZGUoY29uZmlnOiBz
dHIpIC0+IHN0cjoKICAgICIiIklkZW1wb3RlbnRseSBpbmplY3QgUVEvV2VDaGF0IHNwbGl0IGdy
b3VwIGFuZCB0b3AgcHJvY2VzcyBydWxlcyBmb3IgY2FtcHVzIG1vZGUuIiIiCiAgICBpZiBub3Qg
cmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqbmFtZTpccypbJ1wiXT/wn5KsIFFRL+W+ruS/oeWIhua1
gVsnXCJdP1xzKiQiLCBjb25maWcpOgogICAgICAgIHFxX2dyb3VwID0gKAogICAgICAgICAgICAi
ICAtIG5hbWU6IPCfkqwgUVEv5b6u5L+h5YiG5rWBXG4iCiAgICAgICAgICAgICIgICAgdHlwZTog
c2VsZWN0XG4iCiAgICAgICAgICAgICIgICAgcHJveGllczogWyfwn4aTIOWFjea1geiKgueCuScs
IERJUkVDVF1cbiIKICAgICAgICApCiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAg
ICAgICAgciIoP20pXnByb3h5LWdyb3VwczpbIFx0XSokIiwKICAgICAgICAgICAgZiJwcm94eS1n
cm91cHM6XG57cXFfZ3JvdXAucnN0cmlwKCl9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAg
ICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHByZXBlbmRfcnVsZXM6IGxpc3Rbc3RyXSA9IFtd
CiAgICBpZiAiUFJPQ0VTUy1OQU1FLFFRLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1gSIgbm90IGlu
IGNvbmZpZzoKICAgICAgICBwcmVwZW5kX3J1bGVzLmFwcGVuZCgiICAtIFBST0NFU1MtTkFNRSxR
US5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYEiKQogICAgaWYgIlBST0NFU1MtTkFNRSxXZWl4aW4u
ZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIiBub3QgaW4gY29uZmlnOgogICAgICAgIHByZXBlbmRf
cnVsZXMuYXBwZW5kKCIgIC0gUFJPQ0VTUy1OQU1FLFdlaXhpbi5leGUs8J+SrCBRUS/lvq7kv6Hl
iIbmtYEiKQogICAgaWYgcHJlcGVuZF9ydWxlczoKICAgICAgICBibG9jayA9ICJcbiIuam9pbihw
cmVwZW5kX3J1bGVzKQogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIi
KD9tKV5ydWxlczpbIFx0XSokIiwKICAgICAgICAgICAgZiJydWxlczpcbntibG9ja30iLAogICAg
ICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgcmV0dXJu
IGNvbmZpZwoKCmRlZiBhcHBseV9ub3JtYWxfbW9kZShjb25maWc6IHN0cikgLT4gc3RyOgogICAg
IiIiUmVuZGVyIGR5bmFtaWMgbm9ybWFsIHNwbGl0LXJvdXRpbmcgY29uZmlnIHdpdGggc2ltcGxp
ZmllZCA0LWdyb3VwIGxheW91dC4iIiIKICAgICMgUmVtb3ZlIHVudXNlZCBJUHY2LW9ubHkgcHJv
eHkgcHJvdmlkZXIgaW4gbm9ybWFsIG1vZGUuCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAg
ciIoP20pXlsgXHRdezJ95LuFSVB2NuiKgueCuTpbIFx0XSpcbig/Oig/OlsgXHRdezQsfS4qfFsg
XHRdKilcbikqIiwKICAgICAgICAiIiwKICAgICAgICBjb25maWcsCiAgICApCiAgICBub3JtYWxf
Z3JvdXBzID0gKAogICAgICAgICJwcm94eS1ncm91cHM6XG4iCiAgICAgICAgIiAgLSBuYW1lOiDw
n5qAIOiKgueCuemAieaLqVxuIgogICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAg
IiAgICBwcm94aWVzOiBbJ+KZu++4jyDoh6rliqjpgInmi6knLCBESVJFQ1RdXG4iCiAgICAgICAg
IiAgICB1c2U6IFsn5omA5pyJ6IqC54K5J11cbiIKICAgICAgICAiXG4iCiAgICAgICAgIiAgLSBu
YW1lOiDimbvvuI8g6Ieq5Yqo6YCJ5oupXG4iCiAgICAgICAgIiAgICB0eXBlOiB1cmwtdGVzdFxu
IgogICAgICAgICIgICAgdXJsOiBodHRwOi8vd3d3LmdzdGF0aWMuY29tL2dlbmVyYXRlXzIwNFxu
IgogICAgICAgICIgICAgaW50ZXJ2YWw6IDMwMFxuIgogICAgICAgICIgICAgdG9sZXJhbmNlOiA1
MFxuIgogICAgICAgICIgICAgbGF6eTogZmFsc2VcbiIKICAgICAgICAiICAgIHVzZTogWyfmiYDm
nInoioLngrknXVxuIgogICAgICAgICJcbiIKICAgICAgICAiICAtIG5hbWU6IPCfm5Eg5YWo55CD
5oum5oiqXG4iCiAgICAgICAgIiAgICB0eXBlOiBzZWxlY3RcbiIKICAgICAgICAiICAgIHByb3hp
ZXM6IFtSRUpFQ1QsIERJUkVDVF1cbiIKICAgICAgICAiXG4iCiAgICApCiAgICBjb25maWcsIHJl
cGxhY2VkX2dyb3VwcyA9IHJlLnN1Ym4oCiAgICAgICAgciIoP21zKV5wcm94eS1ncm91cHM6WyBc
dF0qXG4uKj8oPz1eW0EtWmEtejAtOV8tXSs6WyBcdF0qKD86XG58JCkpIiwKICAgICAgICBub3Jt
YWxfZ3JvdXBzLAogICAgICAgIGNvbmZpZywKICAgICAgICBjb3VudD0xLAogICAgKQogICAgaWYg
cmVwbGFjZWRfZ3JvdXBzID09IDA6CiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAg
ICAgICAgciIoP21zKV5wcm94eS1ncm91cHM6WyBcdF0qKD86XG4uKik/JCIsCiAgICAgICAgICAg
IG5vcm1hbF9ncm91cHMsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwK
ICAgICAgICApCiAgICBub3JtYWxfcnVsZXM6IGxpc3Rbc3RyXSA9IFtdCiAgICBpZiByZS5zZWFy
Y2gociIoP20pXlxzezJ9ZGlyZWN0LXdoaXRlbGlzdDpccyokIiwgY29uZmlnKToKICAgICAgICBu
b3JtYWxfcnVsZXMuYXBwZW5kKCIgIC0gUlVMRS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1Qi
KQogICAgaWYgcmUuc2VhcmNoKHIiKD9tKV5cc3syfXJlamVjdDpccyokIiwgY29uZmlnKToKICAg
ICAgICBub3JtYWxfcnVsZXMuYXBwZW5kKCIgIC0gUlVMRS1TRVQscmVqZWN0LPCfm5Eg5YWo55CD
5oum5oiqIikKICAgIG5vcm1hbF9ydWxlcy5leHRlbmQoWwogICAgICAgICIgIC0gSVAtQ0lEUiwx
NzIuMTYuMC4wLzEyLERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMTAw
LjY0LjAuMC8xMCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDE5Mi4x
NjguMC4wLzE2LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMTAuMC4w
LjAvOCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDEyNy4wLjAuMC84
LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMTY5LjI1NC4wLjAvMTYs
RElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwyMjQuMC4wLjAvNCxESVJF
Q1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBHRU9TSVRFLGNuLERJUkVDVCIsCiAgICAgICAg
IiAgLSBHRU9JUCxDTixESVJFQ1QiLAogICAgICAgICIgIC0gTUFUQ0gs8J+agCDoioLngrnpgInm
i6kiLAogICAgXSkKICAgIHJ1bGVzX2Jsb2NrID0gInJ1bGVzOlxuIiArICJcbiIuam9pbihub3Jt
YWxfcnVsZXMpICsgIlxuIgogICAgY29uZmlnLCBfID0gcmUuc3VibihyIig/bXMpXnJ1bGVzOlsg
XHRdKig/OlxuLiopPyQiLCBydWxlc19ibG9jaywgY29uZmlnLCBjb3VudD0xKQogICAgcmV0dXJu
IGNvbmZpZwoKCmRlZiBpbmxpbmVfZGlyZWN0X3J1bGVzKGNvbmZpZzogc3RyLCBkb21haW5zOiBs
aXN0W3N0cl0pIC0+IHN0cjoKICAgICIiIlN0cmlwIGFueSBsZWdhY3kgY3VzdG9tLWRpcmVjdCBw
cm92aWRlci9ydWxlIGFuZCBpbmxpbmUgRE9NQUlOLVNVRkZJWCBkaXJlY3QgcnVsZXMuIiIiCiAg
ICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdezJ9Y3VzdG9tLWRpcmVjdDpb
IFx0XSpcbig/OlsgXHRdezQsfS4qXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAog
ICAgKQogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XSotWyBcdF0qUlVM
RS1TRVQsY3VzdG9tLWRpcmVjdCxESVJFQ1RbIFx0XSpcbj8iLAogICAgICAgICIiLAogICAgICAg
IGNvbmZpZywKICAgICkKICAgIHRvX2luc2VydCA9IFsKICAgICAgICBmIiAgLSBET01BSU4tU1VG
RklYLHtkb219LERJUkVDVCIKICAgICAgICBmb3IgZG9tIGluIGRvbWFpbnMKICAgICAgICBpZiBm
IkRPTUFJTi1TVUZGSVgse2RvbX0sRElSRUNUIiBub3QgaW4gY29uZmlnCiAgICBdCiAgICBpZiBu
b3QgdG9faW5zZXJ0OgogICAgICAgIHJldHVybiBjb25maWcKICAgIGJsb2NrID0gIlxuIi5qb2lu
KHRvX2luc2VydCkKICAgIGlmIHJlLnNlYXJjaChyIig/bSleXHMqLVxzKlJVTEUtU0VULGRpcmVj
dC13aGl0ZWxpc3QsRElSRUNUXHMqJCIsIGNvbmZpZyk6CiAgICAgICAgY29uZmlnID0gcmUuc3Vi
KAogICAgICAgICAgICByIig/bSleKFxzKi1ccypSVUxFLVNFVCxkaXJlY3Qtd2hpdGVsaXN0LERJ
UkVDVFsgXHRdKikkIiwKICAgICAgICAgICAgbGFtYmRhIG1hdGNoOiBmInttYXRjaC5ncm91cCgx
KX1cbntibG9ja30iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAg
ICAgICAgKQogICAgZWxpZiByZS5zZWFyY2gociIoP20pXlxzKi1ccypQUk9DRVNTLU5BTUUsV2Vp
eGluXC5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYFccyokIiwgY29uZmlnKToKICAgICAgICBjb25m
aWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMqLVxzKlBST0NFU1MtTkFNRSxXZWl4
aW5cLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1gVsgXHRdKikkIiwKICAgICAgICAgICAgbGFtYmRh
IG1hdGNoOiBmInttYXRjaC5ncm91cCgxKX1cbntibG9ja30iLAogICAgICAgICAgICBjb25maWcs
CiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBjb25maWcs
IF8gPSByZS5zdWJuKAogICAgICAgICAgICByIig/bSlecnVsZXM6WyBcdF0qJCIsCiAgICAgICAg
ICAgIGxhbWJkYSBfbWF0Y2g6IGYicnVsZXM6XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmln
LAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHJldHVybiBjb25maWcKCgpkZWYg
cmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgog
ICAgdGVtcGxhdGVfcGF0aCA9IFNVQlNDUklCRV9ESVIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiCiAg
ICBpZiBub3QgdGVtcGxhdGVfcGF0aC5leGlzdHMoKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoIuacquaJvuWIsCBjbGFzaC1jYW1wdXMtZnJlZSDmqKHmnb/vvIzor7flhYjlkK/nlKjorqLp
mIXjgIIiKQogICAgZW5zdXJlX3R1aWNfcG9ydHMoY29ubikKICAgIHRlbXBsYXRlID0gdGVtcGxh
dGVfcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikKICAgIGJhc2VfdXJsID0gc3Vic2Ny
aXB0aW9uX2Jhc2VfdXJsKCkKICAgIGV2ZXJ5b25lID0gYWxsX3VzZXJzKGNvbm4pCiAgICBtb250
aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29ubikKICAgIGRpcmVjdF9ydWxlc19j
ZmcgPSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubikKICAgIFVTRVJTX0RJUi5ta2Rpcihw
YXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvcy5jaG1vZChVU0VSU19ESVIsIDBvNzAw
KQogICAgdmFsaWRfdG9rZW5zID0ge3Jvd1sidG9rZW4iXSBmb3Igcm93IGluIGV2ZXJ5b25lfQoK
ICAgIGZvciBlbnRyeSBpbiBVU0VSU19ESVIuaXRlcmRpcigpOgogICAgICAgIGlmIGVudHJ5Lmlz
X2RpcigpIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goZW50cnkubmFtZSkgYW5kIGVudHJ5Lm5hbWUg
bm90IGluIHZhbGlkX3Rva2VuczoKICAgICAgICAgICAgc2h1dGlsLnJtdHJlZShlbnRyeSkKCiAg
ICBmb3Igcm93IGluIGV2ZXJ5b25lOgogICAgICAgIHVzZXJfZGlyID0gVVNFUlNfRElSIC8gcm93
WyJ0b2tlbiJdCiAgICAgICAgdXNlcl9kaXIubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1U
cnVlKQogICAgICAgIG9zLmNobW9kKHVzZXJfZGlyLCAwbzcwMCkKICAgICAgICBwcm92aWRlcl91
cmwgPSBmIntiYXNlX3VybH0vdXNlci97cm93Wyd0b2tlbiddfS9wcm94aWVzIgogICAgICAgIGNv
bmZpZyA9IHJlLnN1YigKICAgICAgICAgICAgciIoP20pXihccyp1cmw6XHMqKVxTKy9wcm94aWVz
XHMqJCIsCiAgICAgICAgICAgIGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9e3Byb3Zp
ZGVyX3VybH0iLAogICAgICAgICAgICB0ZW1wbGF0ZSwKICAgICAgICApCiAgICAgICAgY29uZmln
ID0gcmUuc3ViKHIiKD9tKV4oXHMqaW50ZXJ2YWw6KVxzKjM2MDBccyokIiwgciJcMSAzMDAiLCBj
b25maWcpCiAgICAgICAgc3ViX21vZGUgPSByb3dbInN1Yl9tb2RlIl0gaWYgInN1Yl9tb2RlIiBp
biByb3cua2V5cygpIGVsc2UgImNhbXB1cyIKICAgICAgICBpZiBzdWJfbW9kZSA9PSAibm9ybWFs
IjoKICAgICAgICAgICAgY29uZmlnID0gYXBwbHlfbm9ybWFsX21vZGUoY29uZmlnKQogICAgICAg
IGVsc2U6CiAgICAgICAgICAgIGNvbmZpZyA9IGFwcGx5X2NhbXB1c19tb2RlKGNvbmZpZykKICAg
ICAgICBkaXJlY3RfZG9tYWlucyA9IHVzZXJfZWZmZWN0aXZlX2RpcmVjdF9kb21haW5zKGNvbm4s
IHJvdywgZGlyZWN0X3J1bGVzX2NmZykKICAgICAgICBjb25maWcgPSBpbmxpbmVfZGlyZWN0X3J1
bGVzKGNvbmZpZywgZGlyZWN0X2RvbWFpbnMpCiAgICAgICAgY29uZmlnID0gYWRkX3VzYWdlX3By
b3h5X2dyb3VwKGNvbmZpZywgcm93LCBldmVyeW9uZSwgbW9udGhseV9xdW90YSkKICAgICAgICBw
cm94aWVzID0gInByb3hpZXM6XG4iICsgIlxuIi5qb2luKHVzZXJfcHJveHlfbGluZXMocm93LCBl
dmVyeW9uZSkpICsgIlxuIgogICAgICAgIGF0b21pY193cml0ZSh1c2VyX2RpciAvICJjbGFzaC1j
YW1wdXMtZnJlZSIsIGNvbmZpZykKICAgICAgICBhdG9taWNfd3JpdGUodXNlcl9kaXIgLyAicHJv
eGllcyIsIHByb3hpZXMpCgoKZGVmIHJlbmRlcl9pbmJvdW5kcyhjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24pIC0+IE5vbmU6CiAgICBfLCBiYXNlID0gZmluZF9iYXNlX2h5Ml9jb25maWcoKQogICAg
dHVpY19iYXNlX3Jlc3VsdCA9IGZpbmRfYmFzZV90dWljX2NvbmZpZygpCiAgICB0dWljX2Jhc2Ug
PSB0dWljX2Jhc2VfcmVzdWx0WzFdIGlmIHR1aWNfYmFzZV9yZXN1bHQgaXMgbm90IE5vbmUgZWxz
ZSBOb25lCiAgICBleHBlY3RlZDogc2V0W1BhdGhdID0gc2V0KCkKICAgIGZvciByb3cgaW4gYWN0
aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGluYm91bmQgPSBjb3B5LmRlZXBjb3B5KGJhc2UpCiAg
ICAgICAgaW5ib3VuZFsidGFnIl0gPSBmInNiLXVzZXIte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5h
bWUnXX0iCiAgICAgICAgIyBUaGUgYmFzZSBpbmJvdW5kIGlzIGtlcHQgb24gbG9vcGJhY2sgYXMg
YW4gaW50ZXJuYWwgdGVtcGxhdGUgaW4KICAgICAgICAjIHN0cmljdCBtb2RlLiAgTWFuYWdlZCB1
c2VycyBtdXN0IGV4cGxpY2l0bHkgbGlzdGVuIG9uIHRoZSBwdWJsaWMKICAgICAgICAjIGR1YWwt
c3RhY2sgYWRkcmVzczsgb21pdHRpbmcgYGxpc3RlbmAgbWFrZXMgc2luZy1ib3ggdXNlIGxvb3Bi
YWNrLgogICAgICAgIGluYm91bmRbImxpc3RlbiJdID0gIjo6IgogICAgICAgIGluYm91bmRbImxp
c3Rlbl9wb3J0Il0gPSByb3dbInBvcnQiXQogICAgICAgIGluYm91bmRbInVzZXJzIl0gPSBbeyJu
YW1lIjogcm93WyJ1c2VybmFtZSJdLCAicGFzc3dvcmQiOiByb3dbInBhc3N3b3JkIl19XQogICAg
ICAgIGluYm91bmQucG9wKCJyZWFsbSIsIE5vbmUpCiAgICAgICAgdGFyZ2V0ID0gQ09ORl9ESVIg
LyBmIjMwX3NidXNlcl97cm93WydpZCddfV9oeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIKICAgICAg
ICBleHBlY3RlZC5hZGQodGFyZ2V0KQogICAgICAgIGF0b21pY193cml0ZSh0YXJnZXQsIGpzb24u
ZHVtcHMoeyJpbmJvdW5kcyI6IFtpbmJvdW5kXX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50
PTIpICsgIlxuIikKICAgICAgICBpZiB0dWljX2Jhc2UgaXMgbm90IE5vbmU6CiAgICAgICAgICAg
IHR1aWNfaW5ib3VuZCA9IGNvcHkuZGVlcGNvcHkodHVpY19iYXNlKQogICAgICAgICAgICB0dWlj
X2luYm91bmRbInRhZyJdID0gZiJzYi11c2VyLXR1aWMte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5h
bWUnXX0iCiAgICAgICAgICAgIHR1aWNfaW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAgICAgICAg
ICAgIHR1aWNfaW5ib3VuZFsibGlzdGVuX3BvcnQiXSA9IHJvd1sidHVpY19wb3J0Il0KICAgICAg
ICAgICAgdHVpY19pbmJvdW5kWyJ1c2VycyJdID0gW3sKICAgICAgICAgICAgICAgICJuYW1lIjog
cm93WyJ1c2VybmFtZSJdLAogICAgICAgICAgICAgICAgInV1aWQiOiB0dWljX3V1aWQocm93KSwK
ICAgICAgICAgICAgICAgICJwYXNzd29yZCI6IHJvd1sicGFzc3dvcmQiXSwKICAgICAgICAgICAg
fV0KICAgICAgICAgICAgdHVpY190YXJnZXQgPSBDT05GX0RJUiAvIGYiMzFfc2J1c2VyX3tyb3db
J2lkJ119X3R1aWNfaW5ib3VuZHMuanNvbiIKICAgICAgICAgICAgZXhwZWN0ZWQuYWRkKHR1aWNf
dGFyZ2V0KQogICAgICAgICAgICBhdG9taWNfd3JpdGUoCiAgICAgICAgICAgICAgICB0dWljX3Rh
cmdldCwKICAgICAgICAgICAgICAgIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6IFt0dWljX2luYm91
bmRdfSwgZW5zdXJlX2FzY2lpPUZhbHNlLCBpbmRlbnQ9MikgKyAiXG4iLAogICAgICAgICAgICAp
CiAgICBmb3IgcGF0dGVybiBpbiBNQU5BR0VEX0NPTkZfR0xPQlM6CiAgICAgICAgZm9yIHBhdGgg
aW4gQ09ORl9ESVIuZ2xvYihwYXR0ZXJuKToKICAgICAgICAgICAgaWYgcGF0aCBub3QgaW4gZXhw
ZWN0ZWQ6CiAgICAgICAgICAgICAgICBwYXRoLnVubGluayhtaXNzaW5nX29rPVRydWUpCgoKZGVm
IGxvY2tfYmFzZV9pbmJvdW5kKHByb3RvY29sOiBzdHIpIC0+IE5vbmU6CiAgICAiIiJNYWtlIGFu
IG9yaWdpbmFsIHByb3RvY29sIGluYm91bmQgYW4gaW50ZXJuYWwtb25seSB0ZW1wbGF0ZS4KCiAg
ICBUaGlzIGludmFsaWRhdGVzIGNhY2hlZCBsZWdhY3kgcHVibGljIG5vZGVzOiB1c2VyLXNwZWNp
ZmljIGluYm91bmRzIGFyZQogICAgdGhlIG9ubHkgbWFuYWdlZCBwcm90b2NvbCBlbmRwb2ludHMg
cmVhY2hhYmxlIGZyb20gdGhlIEludGVybmV0LgogICAgIiIiCiAgICBpZiBwcm90b2NvbCA9PSAi
aHlzdGVyaWEyIjoKICAgICAgICBwYXRoLCBpbmJvdW5kID0gZmluZF9iYXNlX2h5Ml9jb25maWco
KQogICAgZWxzZToKICAgICAgICByZXN1bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25maWcoKQogICAg
ICAgIGlmIHJlc3VsdCBpcyBOb25lOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBwYXRoLCBp
bmJvdW5kID0gcmVzdWx0CiAgICBpZiBpbmJvdW5kLmdldCgibGlzdGVuIikgPT0gIjEyNy4wLjAu
MSI6CiAgICAgICAgcmV0dXJuCiAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChl
bmNvZGluZz0idXRmLTgiKSkKICAgIGZvciBjYW5kaWRhdGUgaW4gZGF0YS5nZXQoImluYm91bmRz
IiwgW10pOgogICAgICAgIGlmIGNhbmRpZGF0ZS5nZXQoInR5cGUiKSA9PSBwcm90b2NvbCBhbmQg
Y2FuZGlkYXRlLmdldCgidGFnIikgPT0gaW5ib3VuZC5nZXQoInRhZyIpOgogICAgICAgICAgICBj
YW5kaWRhdGVbImxpc3RlbiJdID0gIjEyNy4wLjAuMSIKICAgICAgICAgICAgYXRvbWljX3dyaXRl
KHBhdGgsIGpzb24uZHVtcHMoZGF0YSwgZW5zdXJlX2FzY2lpPUZhbHNlLCBpbmRlbnQ9MikgKyAi
XG4iKQogICAgICAgICAgICByZXR1cm4KICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOazlemU
geWumuWfuuehgCB7cHJvdG9jb2x9IOWFpeerme+8mntwYXRofSIpCgoKZGVmIGxvY2tfYmFzZV9o
eTJfaW5ib3VuZCgpIC0+IE5vbmU6CiAgICBsb2NrX2Jhc2VfaW5ib3VuZCgiaHlzdGVyaWEyIikK
CgpkZWYgbG9ja19iYXNlX3R1aWNfaW5ib3VuZCgpIC0+IE5vbmU6CiAgICBsb2NrX2Jhc2VfaW5i
b3VuZCgidHVpYyIpCgoKZGVmIGlzX3BvcnRfYXZhaWxhYmxlKHBvcnQ6IGludCkgLT4gYm9vbDoK
ICAgIHdpdGggc29ja2V0LnNvY2tldChzb2NrZXQuQUZfSU5FVDYsIHNvY2tldC5TT0NLX0RHUkFN
KSBhcyBzb2NrOgogICAgICAgIHRyeToKICAgICAgICAgICAgc29jay5zZXRzb2Nrb3B0KHNvY2tl
dC5JUFBST1RPX0lQVjYsIHNvY2tldC5JUFY2X1Y2T05MWSwgMCkKICAgICAgICAgICAgc29jay5i
aW5kKCgiOjoiLCBwb3J0KSkKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBleGNlcHQg
T1NFcnJvcjoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIGFsbG9jYXRlX3BvcnQoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZhbHVl
CiAgICAgICAgZm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9ydCBG
Uk9NIHVzZXJzIikKICAgICAgICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUKICAg
IH0KICAgIGZvciBwb3J0IGluIHJhbmdlKFBPUlRfTUlOLCBQT1JUX01BWCArIDEpOgogICAgICAg
IGlmIHBvcnQgbm90IGluIHVzZWQgYW5kIGlzX3BvcnRfYXZhaWxhYmxlKHBvcnQpOgogICAgICAg
ICAgICByZXR1cm4gcG9ydAogICAgcmFpc2UgTWFuYWdlckVycm9yKGYie1BPUlRfTUlOfS17UE9S
VF9NQVh9IOiMg+WbtOWGheayoeacieWPr+eUqCBVRFAg56uv5Y+j44CCIikKCgpkZWYgYWxsb2Nh
dGVfdHVpY19wb3J0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgdXNlZCA9
IHsKICAgICAgICB2YWx1ZQogICAgICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1Qg
cG9ydCx0dWljX3BvcnQgRlJPTSB1c2VycyIpCiAgICAgICAgZm9yIHZhbHVlIGluIHJvdwogICAg
ICAgIGlmIHZhbHVlCiAgICB9CiAgICBmb3IgcG9ydCBpbiByYW5nZShUVUlDX1BPUlRfTUlOLCBU
VUlDX1BPUlRfTUFYICsgMSk6CiAgICAgICAgaWYgcG9ydCBub3QgaW4gdXNlZCBhbmQgaXNfcG9y
dF9hdmFpbGFibGUocG9ydCk6CiAgICAgICAgICAgIHJldHVybiBwb3J0CiAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoZiJ7VFVJQ19QT1JUX01JTn0te1RVSUNfUE9SVF9NQVh9IOiMg+WbtOWGheayoeac
ieWPr+eUqCBUVUlDIFVEUCDnq6/lj6PjgIIiKQoKCmRlZiBlbnN1cmVfdHVpY19wb3J0cyhjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGJvb2w6CiAgICAiIiJBbGxvY2F0ZSBUVUlDIHBvcnRz
IGxhemlseSBzbyBleGlzdGluZyBIeXN0ZXJpYTItb25seSBkYXRhYmFzZXMgbWlncmF0ZSBzYWZl
bHkuIiIiCiAgICBpZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBOb25lOgogICAgICAgIHJl
dHVybiBGYWxzZQogICAgY2hhbmdlZCA9IEZhbHNlCiAgICBmb3Igcm93IGluIGNvbm4uZXhlY3V0
ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB0dWljX3BvcnQ9MCBPUkRFUiBCWSBpZCIpLmZl
dGNoYWxsKCk6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiVVBEQVRFIHVzZXJz
IFNFVCB0dWljX3BvcnQ9Pyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgIChh
bGxvY2F0ZV90dWljX3BvcnQoY29ubiksIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAgICAp
CiAgICAgICAgY2hhbmdlZCA9IFRydWUKICAgIGlmIGNoYW5nZWQ6CiAgICAgICAgY29ubi5jb21t
aXQoKQogICAgcmV0dXJuIFRydWUKCgpkZWYgdXNlcl9wb3J0cyhyb3c6IHNxbGl0ZTMuUm93LCAq
LCBpbmNsdWRlX3N0YWxlX3R1aWM6IGJvb2wgPSBGYWxzZSkgLT4gbGlzdFtpbnRdOgogICAgcG9y
dHMgPSBbcm93WyJwb3J0Il1dCiAgICBpZiByb3dbInR1aWNfcG9ydCJdIGFuZCAoaW5jbHVkZV9z
dGFsZV90dWljIG9yIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lKToKICAgICAg
ICBwb3J0cy5hcHBlbmQocm93WyJ0dWljX3BvcnQiXSkKICAgIHJldHVybiBwb3J0cwoKCmRlZiBm
aXJld2FsbF9iYWNrZW5kKCkgLT4gc3RyOgogICAgaWYgY29tbWFuZF9leGlzdHMoInVmdyIpOgog
ICAgICAgIHJlc3VsdCA9IHJ1bihbInVmdyIsICJzdGF0dXMiXSwgY2hlY2s9RmFsc2UsIGNhcHR1
cmU9VHJ1ZSkKICAgICAgICBpZiByZS5zZWFyY2gociJeU3RhdHVzOlxzK2FjdGl2ZSIsIHJlc3Vs
dC5zdGRvdXQsIHJlLk1VTFRJTElORSB8IHJlLklHTk9SRUNBU0UpOgogICAgICAgICAgICByZXR1
cm4gInVmdyIKICAgIGlmIGNvbW1hbmRfZXhpc3RzKCJmaXJld2FsbC1jbWQiKToKICAgICAgICBy
ZXN1bHQgPSBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS1zdGF0ZSJdLCBjaGVjaz1GYWxzZSwgY2Fw
dHVyZT1UcnVlKQogICAgICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlID09IDA6CiAgICAgICAgICAg
IHJldHVybiAiZmlyZXdhbGxkIgogICAgcmV0dXJuICJpcHRhYmxlcyIKCgpkZWYgZmlyZXdhbGxf
b3Blbihwb3J0OiBpbnQpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgog
ICAgYmFja2VuZCA9IGZpcmV3YWxsX2JhY2tlbmQoKQogICAgaWYgYmFja2VuZCA9PSAidWZ3IjoK
ICAgICAgICBydW4oWyJ1ZnciLCAiYWxsb3ciLCBmIntwb3J0fS91ZHAiLCAiY29tbWVudCIsIGYi
U2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0iXSwgY2hlY2s9RmFsc2UpCiAgICBlbGlmIGJhY2tl
bmQgPT0gImZpcmV3YWxsZCI6CiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tem9uZT1w
dWJsaWMiLCBmIi0tYWRkLXBvcnQ9e3BvcnR9L3VkcCIsICItLXBlcm1hbmVudCJdLCBjaGVjaz1G
YWxzZSkKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS1yZWxvYWQiXSwgY2hlY2s9RmFs
c2UpCiAgICBlbHNlOgogICAgICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVz
Iik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvbW1lbnQgPSBmIlNpbmctYm94IG11bHRpLXVzZXIg
e3BvcnR9IgogICAgICAgICAgICBydWxlID0gWyJJTlBVVCIsICItcCIsICJ1ZHAiLCAiLS1kcG9y
dCIsIHN0cihwb3J0KSwgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgY29tbWVudCwgIi1q
IiwgIkFDQ0VQVCJdCiAgICAgICAgICAgIGlmIHJ1bihbdG9vbCwgIi1DIiwgKnJ1bGVdLCBjaGVj
az1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgcnVuKFt0b29sLCAiLUEi
LCAqcnVsZV0sIGNoZWNrPUZhbHNlKQoKCmRlZiBmaXJld2FsbF9jbG9zZShwb3J0OiBpbnQpIC0+
IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgYmFja2VuZCA9IGZpcmV3
YWxsX2JhY2tlbmQoKQogICAgaWYgYmFja2VuZCA9PSAidWZ3IjoKICAgICAgICBydW4oWyJ1Znci
LCAiLS1mb3JjZSIsICJkZWxldGUiLCAiYWxsb3ciLCBmIntwb3J0fS91ZHAiXSwgY2hlY2s9RmFs
c2UpCiAgICBlbGlmIGJhY2tlbmQgPT0gImZpcmV3YWxsZCI6CiAgICAgICAgcnVuKFsiZmlyZXdh
bGwtY21kIiwgIi0tem9uZT1wdWJsaWMiLCBmIi0tcmVtb3ZlLXBvcnQ9e3BvcnR9L3VkcCIsICIt
LXBlcm1hbmVudCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAi
LS1yZWxvYWQiXSwgY2hlY2s9RmFsc2UpCiAgICBlbHNlOgogICAgICAgIGZvciB0b29sIGluICgi
aXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0
cyh0b29sKToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvbW1lbnQgPSBm
IlNpbmctYm94IG11bHRpLXVzZXIge3BvcnR9IgogICAgICAgICAgICBydWxlID0gWyJJTlBVVCIs
ICItcCIsICJ1ZHAiLCAiLS1kcG9ydCIsIHN0cihwb3J0KSwgIi1tIiwgImNvbW1lbnQiLCAiLS1j
b21tZW50IiwgY29tbWVudCwgIi1qIiwgIkFDQ0VQVCJdCiAgICAgICAgICAgIHdoaWxlIHJ1bihb
dG9vbCwgIi1DIiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSA9PSAwOgogICAgICAg
ICAgICAgICAgcnVuKFt0b29sLCAiLUQiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKQoKCmRlZiBlbnN1
cmVfY2hhaW4odG9vbDogc3RyLCBjaGFpbjogc3RyLCBob29rOiBzdHIpIC0+IE5vbmU6CiAgICBp
ZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgcmV0dXJuCiAgICBpZiBydW4oW3Rv
b2wsICItbkwiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAg
cnVuKFt0b29sLCAiLU4iLCBjaGFpbl0pCiAgICBpZiBydW4oW3Rvb2wsICItQyIsIGhvb2ssICIt
aiIsIGNoYWluXSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICBydW4oW3Rv
b2wsICItSSIsIGhvb2ssICIxIiwgIi1qIiwgY2hhaW5dKQogICAgcnVuKFt0b29sLCAiLUYiLCBj
aGFpbl0pCgoKZGVmIHN5bmNfY291bnRlcl9ydWxlcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24p
IC0+IE5vbmU6CiAgICB1c2VycyA9IGFjdGl2ZV91c2Vycyhjb25uKQogICAgZm9yIHRvb2wgaW4g
KCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHMo
dG9vbCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZW5zdXJlX2NoYWluKHRvb2wsIENP
VU5URVJfSU4sICJJTlBVVCIpCiAgICAgICAgZW5zdXJlX2NoYWluKHRvb2wsIENPVU5URVJfT1VU
LCAiT1VUUFVUIikKICAgICAgICBmb3Igcm93IGluIHVzZXJzOgogICAgICAgICAgICBmb3IgcG9y
dCBpbiB1c2VyX3BvcnRzKHJvdyk6CiAgICAgICAgICAgICAgICBydW4oWwogICAgICAgICAgICAg
ICAgICAgIHRvb2wsICItQSIsIENPVU5URVJfSU4sICItcCIsICJ1ZHAiLCAiLS1kcG9ydCIsIHN0
cihwb3J0KSwKICAgICAgICAgICAgICAgICAgICAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQi
LCBmIntDT1VOVEVSX1BSRUZJWH06e3Jvd1snaWQnXX06dXAiLCAiLWoiLCAiUkVUVVJOIiwKICAg
ICAgICAgICAgICAgIF0pCiAgICAgICAgICAgICAgICBydW4oWwogICAgICAgICAgICAgICAgICAg
IHRvb2wsICItQSIsIENPVU5URVJfT1VULCAiLXAiLCAidWRwIiwgIi0tc3BvcnQiLCBzdHIocG9y
dCksCiAgICAgICAgICAgICAgICAgICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgZiJ7
Q09VTlRFUl9QUkVGSVh9Ontyb3dbJ2lkJ119OmRvd24iLCAiLWoiLCAiUkVUVVJOIiwKICAgICAg
ICAgICAgICAgIF0pCiAgICBjb25uLmV4ZWN1dGUoIlVQREFURSB1c2VycyBTRVQgbGFzdF91cGxv
YWRfY291bnRlcj0wLCBsYXN0X2Rvd25sb2FkX2NvdW50ZXI9MCBXSEVSRSBlbmFibGVkPTEiKQog
ICAgY29ubi5jb21taXQoKQoKCmRlZiByZW1vdmVfY291bnRlcl9ydWxlcygpIC0+IE5vbmU6CiAg
ICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgIGlmIG5vdCBj
b21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBmb3IgaG9v
aywgY2hhaW4gaW4gKCgiSU5QVVQiLCBDT1VOVEVSX0lOKSwgKCJPVVRQVVQiLCBDT1VOVEVSX09V
VCkpOgogICAgICAgICAgICB3aGlsZSBydW4oW3Rvb2wsICItQyIsIGhvb2ssICItaiIsIGNoYWlu
XSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgICAgIHJ1bihbdG9v
bCwgIi1EIiwgaG9vaywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVu
KFt0b29sLCAiLUYiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKQogICAgICAgICAgICBydW4oW3Rvb2ws
ICItWCIsIGNoYWluXSwgY2hlY2s9RmFsc2UpCgoKZGVmIHJlYWRfY291bnRlcnMoKSAtPiB0dXBs
ZVtkaWN0W2ludCwgZGljdFtzdHIsIGludF1dLCBzZXRbdHVwbGVbaW50LCBzdHJdXV06CiAgICBn
bG9iYWwgX2xhc3RfZmFtaWx5X2NvdW50ZXJzCiAgICB0b3RhbHM6IGRpY3RbaW50LCBkaWN0W3N0
ciwgaW50XV0gPSB7fQogICAgZmFtaWx5X3RvdGFsczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRd
XSA9IHt9CiAgICBzZWVuOiBzZXRbdHVwbGVbaW50LCBzdHJdXSA9IHNldCgpCiAgICBwYXR0ZXJu
ID0gcmUuY29tcGlsZShyIl5cW1swLTldKzooWzAtOV0rKVxdLiotLWNvbW1lbnRccytcIj9TQlU6
KFswLTldKyk6KHVwfGRvd24pXCI/IikKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMtc2F2ZSIs
ICJpcDZ0YWJsZXMtc2F2ZSIpOgogICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToK
ICAgICAgICAgICAgY29udGludWUKICAgICAgICBmYW1pbHkgPSAidjQiIGlmIHRvb2wgPT0gImlw
dGFibGVzLXNhdmUiIGVsc2UgInY2IgogICAgICAgIHJlc3VsdCA9IHJ1bihbdG9vbCwgIi1jIiwg
Ii10IiwgImZpbHRlciJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGZvciBs
aW5lIGluIHJlc3VsdC5zdGRvdXQuc3BsaXRsaW5lcygpOgogICAgICAgICAgICBtYXRjaCA9IHBh
dHRlcm4uc2VhcmNoKGxpbmUpCiAgICAgICAgICAgIGlmIG5vdCBtYXRjaDoKICAgICAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvdW50LCB1c2VyX2lkLCBkaXJlY3Rpb24gPSBpbnQo
bWF0Y2guZ3JvdXAoMSkpLCBpbnQobWF0Y2guZ3JvdXAoMikpLCBtYXRjaC5ncm91cCgzKQogICAg
ICAgICAgICB0b3RhbHMuc2V0ZGVmYXVsdCh1c2VyX2lkLCB7InVwIjogMCwgImRvd24iOiAwfSlb
ZGlyZWN0aW9uXSArPSBjb3VudAogICAgICAgICAgICBmYW1pbHlfdG90YWxzLnNldGRlZmF1bHQo
dXNlcl9pZCwgeyJ2NCI6IDAsICJ2NiI6IDB9KVtmYW1pbHldICs9IGNvdW50CiAgICAgICAgICAg
IHNlZW4uYWRkKCh1c2VyX2lkLCBkaXJlY3Rpb24pKQogICAgX2xhc3RfZmFtaWx5X2NvdW50ZXJz
ID0gZmFtaWx5X3RvdGFscwogICAgcmV0dXJuIHRvdGFscywgc2VlbgoKCmRlZiB1cGRhdGVfYWNj
ZXNzX3N0YWNrcygKICAgIGZhbWlseV9jb3VudGVyczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRd
XSwKICAgIHVzZXJfaWRzOiBsaXN0W2ludF0sCiAgICBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUs
CikgLT4gTm9uZToKICAgIG1vbWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUg
ZWxzZSBub3cKICAgIGN1dG9mZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRTCiAgICBm
b3IgdWlkIGluIHVzZXJfaWRzOgogICAgICAgIGN1ciA9IGZhbWlseV9jb3VudGVycy5nZXQodWlk
LCB7InY0IjogMCwgInY2IjogMH0pCiAgICAgICAgY3VyX3Y0ID0gaW50KGN1ci5nZXQoInY0Iiwg
MCkpCiAgICAgICAgY3VyX3Y2ID0gaW50KGN1ci5nZXQoInY2IiwgMCkpCiAgICAgICAgcHJldiA9
IF9zdGFja19wcmV2X2NvdW50ZXJzLmdldCh1aWQpCiAgICAgICAgaWYgcHJldiBpcyBub3QgTm9u
ZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0IC0gcHJldlsidjQiXSBpZiBjdXJfdjQgPj0gcHJl
dlsidjQiXSBlbHNlIGN1cl92NAogICAgICAgICAgICBkdjYgPSBjdXJfdjYgLSBwcmV2WyJ2NiJd
IGlmIGN1cl92NiA+PSBwcmV2WyJ2NiJdIGVsc2UgY3VyX3Y2CiAgICAgICAgZWxzZToKICAgICAg
ICAgICAgZHY0ID0gY3VyX3Y0CiAgICAgICAgICAgIGR2NiA9IGN1cl92NgogICAgICAgIF9zdGFj
a19wcmV2X2NvdW50ZXJzW3VpZF0gPSB7InY0IjogY3VyX3Y0LCAidjYiOiBjdXJfdjZ9CiAgICAg
ICAgZW50cmllcyA9IFtpdGVtIGZvciBpdGVtIGluIF9zdGFja193aW5kb3cuZ2V0KHVpZCwgW10p
IGlmIGl0ZW1bMF0gPj0gY3V0b2ZmXQogICAgICAgIGlmIGR2NCA+IDAgb3IgZHY2ID4gMDoKICAg
ICAgICAgICAgZW50cmllcy5hcHBlbmQoKG1vbWVudCwgZHY0LCBkdjYpKQogICAgICAgIF9zdGFj
a193aW5kb3dbdWlkXSA9IGVudHJpZXMKICAgICAgICBzdW1fdjQgPSBzdW0oaXRlbVsxXSBmb3Ig
aXRlbSBpbiBlbnRyaWVzKQogICAgICAgIHN1bV92NiA9IHN1bShpdGVtWzJdIGZvciBpdGVtIGlu
IGVudHJpZXMpCiAgICAgICAgaWYgc3VtX3Y0ID4gMCBhbmQgc3VtX3Y2ID4gMDoKICAgICAgICAg
ICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0gPSAiZHVhbCIKICAgICAgICBlbGlmIHN1bV92NiA+
IDA6CiAgICAgICAgICAgIF9sYXN0X2FjY2Vzc19zdGFja1t1aWRdID0gImlwdjYiCiAgICAgICAg
ZWxpZiBzdW1fdjQgPiAwOgogICAgICAgICAgICBfbGFzdF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJp
cHY0IgoKCmRlZiBnZXRfdXNlcl9hY2Nlc3Nfc3RhY2sodXNlcl9pZDogaW50LCBub3c6IGZsb2F0
IHwgTm9uZSA9IE5vbmUpIC0+IHR1cGxlW3N0ciwgc3RyXToKICAgIG1vbWVudCA9IHRpbWUubW9u
b3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9mZiA9IG1vbWVudCAtIFNU
QUNLX1dJTkRPV19TRUNPTkRTCiAgICBlbnRyaWVzID0gW2l0ZW0gZm9yIGl0ZW0gaW4gX3N0YWNr
X3dpbmRvdy5nZXQodXNlcl9pZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0b2ZmXQogICAgaWYgdXNl
cl9pZCBpbiBfc3RhY2tfd2luZG93OgogICAgICAgIF9zdGFja193aW5kb3dbdXNlcl9pZF0gPSBl
bnRyaWVzCiAgICBzdW1fdjQgPSBzdW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAg
c3VtX3Y2ID0gc3VtKGl0ZW1bMl0gZm9yIGl0ZW0gaW4gZW50cmllcykKICAgIGlmIHN1bV92NCA+
IDAgYW5kIHN1bV92NiA+IDA6CiAgICAgICAgc3RhY2sgPSAiZHVhbCIKICAgIGVsaWYgc3VtX3Y2
ID4gMDoKICAgICAgICBzdGFjayA9ICJpcHY2IgogICAgZWxpZiBzdW1fdjQgPiAwOgogICAgICAg
IHN0YWNrID0gImlwdjQiCiAgICBlbHNlOgogICAgICAgIHN0YWNrID0gImlkbGUiCiAgICByZXR1
cm4gc3RhY2ssIF9sYXN0X2FjY2Vzc19zdGFjay5nZXQodXNlcl9pZCwgIiIpCgoKZGVmIHJvbGxv
dmVyX21vbnRobHlfdXNhZ2UoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiB0dXBsZVtib29s
LCBib29sXToKICAgICIiIlJlc2V0IG1vbnRobHkgdXNhZ2Ugb25jZSB3aGVuIHRoZSBVVEMrOCBi
aWxsaW5nIGN5Y2xlIGNoYW5nZXMuCgogICAgUmV0dXJucyAocm9sbGVkX292ZXIsIHVzZXJzX3N0
YXRlX2NoYW5nZWQpLgogICAgIiIiCiAgICBjdXJyZW50ID0gY3VycmVudF9iaWxsaW5nX2N5Y2xl
KGNvbm4pCiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hF
UkUga2V5PT8iLCAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwpKS5mZXRjaG9uZSgpCiAgICBwcmV2
aW91cyA9IHJvd1sidmFsdWUiXSBpZiByb3cgaXMgbm90IE5vbmUgZWxzZSBjdXJyZW50CiAgICBp
ZiBwcmV2aW91cyA9PSBjdXJyZW50OgogICAgICAgIHJldHVybiBGYWxzZSwgRmFsc2UKICAgIHN0
YW1wID0gbm93X2lzbygpCiAgICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9MCxkb3dubG9hZF9i
eXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0X2Rvd25sb2FkX2Nv
dW50ZXI9MCx1cGRhdGVkX2F0PT8iIiIsCiAgICAgICAgKHN0YW1wLCksCiAgICApCiAgICAjIEF1
dG8tcmVlbmFibGUgT05MWSBub24tYWRtaW4gdXNlcnMgZGlzYWJsZWQgZHVlIHRvIHF1b3RhIHdo
byBhcmUgbm90IGV4cGlyZWQuCiAgICBjdXJzb3IgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIi
VVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTEsIGRpc2FibGVkX3JlYXNvbj0nJywgdXBkYXRlZF9h
dD0/CiAgICAgICAgICAgV0hFUkUgaXNfYWRtaW49MCBBTkQgZW5hYmxlZD0wIEFORCBkaXNhYmxl
ZF9yZWFzb249J3F1b3RhJwogICAgICAgICAgICAgQU5EIChleHBpcmVzX2F0PScnIE9SIGV4cGly
ZXNfYXQ+PT8pIiIiLAogICAgICAgIChzdGFtcCwgdG9kYXkpLAogICAgKQogICAgcmVlbmFibGVk
ID0gY3Vyc29yLnJvd2NvdW50ID4gMAogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQg
SU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qo
a2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoVFJBRkZJ
Q19NT05USF9NRVRBX0tFWSwgY3VycmVudCksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBz
eW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHJldHVybiBUcnVlLCByZWVuYWJsZWQKCgpkZWYg
ZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gdHVwbGVb
Ym9vbCwgbGlzdFtpbnRdXToKICAgICIiIkVuZm9yY2UgZXhwaXJ5IGFuZCBvdmVyLXF1b3RhIGF1
dG8tZGlzYWJsZSBwb2xpY2llcyBvbiBub24tYWRtaW4gdXNlcnMuIiIiCiAgICB0b2RheSA9IHRv
ZGF5X2NuX3N0cigpCiAgICBhdXRvX2Rpc2FibGUgPSBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShj
b25uKQogICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIGNoYW5nZWQgPSBGYWxzZQogICAgcmVtb3Zl
ZF9wb3J0czogbGlzdFtpbnRdID0gW10KICAgIGZvciByb3cgaW4gYWxsX3VzZXJzKGNvbm4pOgog
ICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXSBvciBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICAgICAgaWYgaXNfdXNlcl9leHBpcmVkKHJvdywgdG9kYXkpOgogICAg
ICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBl
bmFibGVkPTAsIGRpc2FibGVkX3JlYXNvbj0nZXhwaXJlZCcsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBp
ZD0/IiwKICAgICAgICAgICAgICAgIChzdGFtcCwgcm93WyJpZCJdKSwKICAgICAgICAgICAgKQog
ICAgICAgICAgICBjaGFuZ2VkID0gVHJ1ZQogICAgICAgICAgICByZW1vdmVkX3BvcnRzLmV4dGVu
ZCh1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgICAgICAgICBj
b250aW51ZQogICAgICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9h
ZF9ieXRlcyJdCiAgICAgICAgaWYgYXV0b19kaXNhYmxlIGFuZCByb3dbInF1b3RhX2J5dGVzIl0g
PiAwIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXToKICAgICAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0wLCBkaXNhYmxl
ZF9yZWFzb249J3F1b3RhJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAg
ICAgKHN0YW1wLCByb3dbImlkIl0pLAogICAgICAgICAgICApCiAgICAgICAgICAgIGNoYW5nZWQg
PSBUcnVlCiAgICAgICAgICAgIHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHVzZXJfcG9ydHMocm93LCBp
bmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBpZiBjaGFuZ2VkOgogICAgICAgIGNvbm4uY29t
bWl0KCkKICAgIHJldHVybiBjaGFuZ2VkLCByZW1vdmVkX3BvcnRzCgoKZGVmIG1heWJlX3JlY292
ZXJfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJvdzogc3FsaXRlMy5Sb3cpIC0+IGJv
b2w6CiAgICAiIiJBdXRvLXJlZW5hYmxlIGEgdXNlciBkaXNhYmxlZCBieSBxdW90YS9leHBpcnkg
b25jZSB0aGUgYmxvY2tpbmcgY29uZGl0aW9uIGlzIHJlc29sdmVkLiIiIgogICAgaWYgcm93WyJp
c19hZG1pbiJdIG9yIHJvd1siZW5hYmxlZCJdOgogICAgICAgIHJldHVybiBGYWxzZQogICAgcmVh
c29uID0gcm93WyJkaXNhYmxlZF9yZWFzb24iXQogICAgaWYgcmVhc29uIG5vdCBpbiB7InF1b3Rh
IiwgImV4cGlyZWQifToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlmIGlzX3VzZXJfZXhwaXJl
ZChyb3cpOgogICAgICAgIHJldHVybiBGYWxzZQogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVz
Il0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIG92ZXJfcXVvdGEgPSByb3dbInF1b3RhX2J5
dGVzIl0gPiAwIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgaWYgcmVhc29uID09
ICJxdW90YSIgYW5kIG92ZXJfcXVvdGE6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiByZWFz
b24gPT0gImV4cGlyZWQiIGFuZCBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uKSBhbmQgb3Zl
cl9xdW90YToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMg
U0VUIGRpc2FibGVkX3JlYXNvbj0ncXVvdGEnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAg
ICAgICAgICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGNvbm4u
Y29tbWl0KCkKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAi
VVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTEsIGRpc2FibGVkX3JlYXNvbj0nJywgdXBkYXRlZF9h
dD0/IFdIRVJFIGlkPT8iLAogICAgICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAg
ICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBjb2xsZWN0X3VzYWdlKAogICAg
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCAqLCByZW5kZXI6IGJvb2wgPSBUcnVlLCBlbmZvcmNl
X3BvbGljeTogYm9vbCA9IFRydWUKKSAtPiBOb25lOgogICAgc3RhdGVfY2hhbmdlZCA9IEZhbHNl
CiAgICByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gPSBbXQogICAgaWYgZW5mb3JjZV9wb2xpY3k6
CiAgICAgICAgX3JvbGxlZF9vdmVyLCByZWVuYWJsZWQgPSByb2xsb3Zlcl9tb250aGx5X3VzYWdl
KGNvbm4pCiAgICAgICAgaWYgcmVlbmFibGVkOgogICAgICAgICAgICBzdGF0ZV9jaGFuZ2VkID0g
VHJ1ZQogICAgY291bnRlcnMsIHNlZW4gPSByZWFkX2NvdW50ZXJzKCkKICAgIHVzZXJzID0gYWN0
aXZlX3VzZXJzKGNvbm4pCiAgICB1cGRhdGVfYWNjZXNzX3N0YWNrcyhfbGFzdF9mYW1pbHlfY291
bnRlcnMsIFtpbnQocm93WyJpZCJdKSBmb3Igcm93IGluIHVzZXJzXSkKICAgIHdyb3RlX3VzYWdl
ID0gRmFsc2UKICAgIHRvZGF5X2NuID0gdG9kYXlfY25fc3RyKCkKICAgIGZvciByb3cgaW4gdXNl
cnM6CiAgICAgICAgY3VycmVudCA9IGNvdW50ZXJzLmdldChyb3dbImlkIl0sIHsidXAiOiAwLCAi
ZG93biI6IDB9KQogICAgICAgIG9sZF91cCA9IHJvd1sibGFzdF91cGxvYWRfY291bnRlciJdCiAg
ICAgICAgb2xkX2Rvd24gPSByb3dbImxhc3RfZG93bmxvYWRfY291bnRlciJdCiAgICAgICAgZGVs
dGFfdXAgPSBjdXJyZW50WyJ1cCJdIC0gb2xkX3VwIGlmIGN1cnJlbnRbInVwIl0gPj0gb2xkX3Vw
IGVsc2UgY3VycmVudFsidXAiXQogICAgICAgIGRlbHRhX2Rvd24gPSBjdXJyZW50WyJkb3duIl0g
LSBvbGRfZG93biBpZiBjdXJyZW50WyJkb3duIl0gPj0gb2xkX2Rvd24gZWxzZSBjdXJyZW50WyJk
b3duIl0KICAgICAgICBpZiBkZWx0YV91cCA9PSAwIGFuZCBkZWx0YV9kb3duID09IDAgYW5kIGN1
cnJlbnRbInVwIl0gPT0gb2xkX3VwIGFuZCBjdXJyZW50WyJkb3duIl0gPT0gb2xkX2Rvd246CiAg
ICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJV
UERBVEUgdXNlcnMgU0VUIHVwbG9hZF9ieXRlcz11cGxvYWRfYnl0ZXMrPywgZG93bmxvYWRfYnl0
ZXM9ZG93bmxvYWRfYnl0ZXMrPywKICAgICAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlcj0/
LCBsYXN0X2Rvd25sb2FkX2NvdW50ZXI9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iIiIsCiAg
ICAgICAgICAgIChkZWx0YV91cCwgZGVsdGFfZG93biwgY3VycmVudFsidXAiXSwgY3VycmVudFsi
ZG93biJdLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGlmIGRlbHRh
X3VwID4gMCBvciBkZWx0YV9kb3duID4gMDoKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAg
ICAgICAgICAgICAgIiIiSU5TRVJUIElOVE8gZGFpbHlfdXNhZ2UoZGF5LCB1c2VyX2lkLCB1cGxv
YWRfYnl0ZXMsIGRvd25sb2FkX2J5dGVzKQogICAgICAgICAgICAgICAgICAgVkFMVUVTICg/LCA/
LCA/LCA/KQogICAgICAgICAgICAgICAgICAgT04gQ09ORkxJQ1QoZGF5LCB1c2VyX2lkKSBETyBV
UERBVEUgU0VUCiAgICAgICAgICAgICAgICAgICAgICAgdXBsb2FkX2J5dGVzID0gdXBsb2FkX2J5
dGVzICsgZXhjbHVkZWQudXBsb2FkX2J5dGVzLAogICAgICAgICAgICAgICAgICAgICAgIGRvd25s
b2FkX2J5dGVzID0gZG93bmxvYWRfYnl0ZXMgKyBleGNsdWRlZC5kb3dubG9hZF9ieXRlcyIiIiwK
ICAgICAgICAgICAgICAgICh0b2RheV9jbiwgcm93WyJpZCJdLCBkZWx0YV91cCwgZGVsdGFfZG93
biksCiAgICAgICAgICAgICkKICAgICAgICB3cm90ZV91c2FnZSA9IFRydWUKICAgIGlmIHdyb3Rl
X3VzYWdlOgogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIGlmIGVuZm9yY2VfcG9saWN5OgogICAg
ICAgIGN1dG9mZl9kYXkgPSAoCiAgICAgICAgICAgIGR0LmRhdGUuZnJvbWlzb2Zvcm1hdCh0b2Rh
eV9jbikgLSBkdC50aW1lZGVsdGEoZGF5cz1EQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZUykKICAg
ICAgICApLmlzb2Zvcm1hdCgpCiAgICAgICAgcHJ1bmVkID0gY29ubi5leGVjdXRlKCJERUxFVEUg
RlJPTSBkYWlseV91c2FnZSBXSEVSRSBkYXkgPCA/IiwgKGN1dG9mZl9kYXksKSkKICAgICAgICBp
ZiBwcnVuZWQucm93Y291bnQgPiAwOgogICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAg
ZXhwZWN0ZWQgPSB7KHJvd1siaWQiXSwgZGlyZWN0aW9uKSBmb3Igcm93IGluIHVzZXJzIGZvciBk
aXJlY3Rpb24gaW4gKCJ1cCIsICJkb3duIil9CiAgICAgICAgaWYgbm90IGV4cGVjdGVkLmlzc3Vi
c2V0KHNlZW4pOgogICAgICAgICAgICBmb3Igcm93IGluIHVzZXJzOgogICAgICAgICAgICAgICAg
Zm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICAgICAgICAgIGZpcmV3YWxs
X29wZW4ocG9ydCkKICAgICAgICAgICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICAgICAg
cG9saWN5X2NoYW5nZWQsIHBvbGljeV9yZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGlj
aWVzKGNvbm4pCiAgICAgICAgaWYgcG9saWN5X2NoYW5nZWQ6CiAgICAgICAgICAgIHN0YXRlX2No
YW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHBvbGljeV9yZW1v
dmVkX3BvcnRzKQogICAgaWYgc3RhdGVfY2hhbmdlZDoKICAgICAgICBhcHBseV9ydW50aW1lKGNv
bm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgZWxpZiByZW5kZXIg
YW5kIGFsbF91c2Vycyhjb25uKToKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQoK
Cl9yZWxvYWRfbG9jYWwgPSB0aHJlYWRpbmcubG9jYWwoKQpfcmVsb2FkX3RpbWVyX2xvY2sgPSB0
aHJlYWRpbmcuTG9jaygpCl9yZWxvYWRfdGltZXI6IHRocmVhZGluZy5UaW1lciB8IE5vbmUgPSBO
b25lCgoKZGVmIHJlbG9hZF9zaW5nX2JveCgpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAg
ICAgIHJldHVybgogICAgaWYgY29tbWFuZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJl
c3VsdCA9IHJ1bihbInN5c3RlbWN0bCIsICJyZWxvYWQiLCAic2luZy1ib3giXSwgY2hlY2s9RmFs
c2UpCiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsi
c3lzdGVtY3RsIiwgInJlc3RhcnQiLCAic2luZy1ib3giXSkKICAgIGVsc2U6CiAgICAgICAgcmVz
dWx0ID0gcnVuKFsicmMtc2VydmljZSIsICJzaW5nLWJveCIsICJyZWxvYWQiXSwgY2hlY2s9RmFs
c2UpCiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsi
cmMtc2VydmljZSIsICJzaW5nLWJveCIsICJyZXN0YXJ0Il0pCgoKZGVmIHNjaGVkdWxlX2RlZmVy
cmVkX3NpbmdfYm94X3JlbG9hZChkZWxheV9zZWNvbmRzOiBmbG9hdCA9IDAuMzUpIC0+IE5vbmU6
CiAgICAiIiJSZWxvYWQgc2luZy1ib3ggc2hvcnRseSBhZnRlciBIVFRQIHJlc3BvbnNlIGZpbmlz
aGVzIGZsdXNoaW5nLgoKICAgIFdoZW4gYW4gYWRtaW5pc3RyYXRvciBhY2Nlc3NlcyB0aGUgd2Vi
IGNvbnNvbGUgdGhyb3VnaCB0aGUgVlBTJ3Mgb3duIHByb3h5LAogICAgcmVsb2FkaW5nIHNpbmct
Ym94IHN5bmNocm9ub3VzbHkgaW5zaWRlIGEgd3JpdGUgaGFuZGxlciBkcm9wcyB0aGUgaW4tZmxp
Z2h0CiAgICBIVFRQIHJlc3BvbnNlIGFuZCBjYXVzZXMgdGhlIGJyb3dzZXIvcHJveHkgdG8gdHJh
bnNwYXJlbnRseSByZXBsYXkgUE9TVC9ERUxFVEUKICAgIHJlcXVlc3RzIChtYW5pZmVzdGluZyBh
cyBzcHVyaW91cyA0MDkvNDA0IGVycm9ycykuCiAgICAiIiIKICAgIGdsb2JhbCBfcmVsb2FkX3Rp
bWVyCiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgoKICAgIGRlZiBfcnVuX3JlbG9hZCgp
IC0+IE5vbmU6CiAgICAgICAgZ2xvYmFsIF9yZWxvYWRfdGltZXIKICAgICAgICB3aXRoIF9yZWxv
YWRfdGltZXJfbG9jazoKICAgICAgICAgICAgX3JlbG9hZF90aW1lciA9IE5vbmUKICAgICAgICB0
cnk6CiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgICAgICByZWxv
YWRfc2luZ19ib3goKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MK
CiAgICB3aXRoIF9yZWxvYWRfdGltZXJfbG9jazoKICAgICAgICBpZiBfcmVsb2FkX3RpbWVyIGlz
IG5vdCBOb25lOgogICAgICAgICAgICBfcmVsb2FkX3RpbWVyLmNhbmNlbCgpCiAgICAgICAgdGlt
ZXIgPSB0aHJlYWRpbmcuVGltZXIoZGVsYXlfc2Vjb25kcywgX3J1bl9yZWxvYWQpCiAgICAgICAg
dGltZXIuZGFlbW9uID0gVHJ1ZQogICAgICAgIF9yZWxvYWRfdGltZXIgPSB0aW1lcgogICAgICAg
IHRpbWVyLnN0YXJ0KCkKCgpkZWYgdmFsaWRhdGVfYW5kX3JlbG9hZCgpIC0+IE5vbmU6CiAgICBp
ZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgcmVzdWx0ID0gcnVuKFtzdHIoU0lOR19CT1gp
LCAiY2hlY2siLCAiLUMiLCBzdHIoQ09ORl9ESVIpXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1
ZSkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKGYic2luZy1ib3gg6YWN572u5qOA5p+l5aSx6LSl77yaXG57cmVzdWx0LnN0ZGVyci5zdHJp
cCgpfSIpCiAgICBpZiBnZXRhdHRyKF9yZWxvYWRfbG9jYWwsICJkZWZlciIsIEZhbHNlKToKICAg
ICAgICBfcmVsb2FkX2xvY2FsLnBlbmRpbmcgPSBUcnVlCiAgICAgICAgcmV0dXJuCiAgICByZWxv
YWRfc2luZ19ib3goKQoKCmRlZiBhcHBseV9ydW50aW1lKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRdIHwgTm9uZSA9IE5vbmUpIC0+IE5vbmU6CiAgICBl
bnN1cmVfdHVpY19wb3J0cyhjb25uKQogICAgcmVuZGVyX2luYm91bmRzKGNvbm4pCiAgICByZW5k
ZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgdmFsaWRhdGVfYW5kX3JlbG9hZCgpCiAgICBmb3Ig
cG9ydCBpbiByZW1vdmVkX3BvcnRzIG9yIFtdOgogICAgICAgIGZpcmV3YWxsX2Nsb3NlKHBvcnQp
CiAgICBmb3Igcm93IGluIGFjdGl2ZV91c2Vycyhjb25uKToKICAgICAgICBmb3IgcG9ydCBpbiB1
c2VyX3BvcnRzKHJvdyk6CiAgICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgIHN5bmNf
Y291bnRlcl9ydWxlcyhjb25uKQoKCmRlZiBnZXRfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24sIHVzZXJuYW1lOiBzdHIpIC0+IHNxbGl0ZTMuUm93OgogICAgcm93ID0gY29ubi5leGVjdXRl
KCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0
Y2hvbmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi
55So5oi35LiN5a2Y5Zyo77yae3VzZXJuYW1lfSIpCiAgICByZXR1cm4gcm93CgoKZGVmIHVzZXJf
bGluayhyb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAgICByZXR1cm4gZiJ7c3Vic2NyaXB0aW9u
X2Jhc2VfdXJsKCl9L3VzZXIve3Jvd1sndG9rZW4nXX0vY2xhc2gtY2FtcHVzLWZyZWUiCgoKQURN
SU5fTE9HSU5fVFRMX1NFQ09ORFMgPSAzMDAKQURNSU5fU0VTU0lPTl9UVExfU0VDT05EUyA9IDMw
ICogODY0MDAKQURNSU5fU0VTU0lPTl9DT09LSUUgPSAic2JfYWRtaW5fc2Vzc2lvbiIKCgpkZWYg
YWRtaW5fcGFnZV9saW5rKF9yb3c6IHNxbGl0ZTMuUm93IHwgTm9uZSA9IE5vbmUpIC0+IHN0cjoK
ICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vYWRtaW4iCgoKZGVmIGNyZWF0
ZV9hZG1pbl9sb2dpbl90b2tlbihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHR0bF9zZWNvbmRz
OiBpbnQgPSBBRE1JTl9MT0dJTl9UVExfU0VDT05EUykgLT4gc3RyOgogICAgbm93X3RzID0gaW50
KHRpbWUudGltZSgpKQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9sb2dpbl90
b2tlbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/IiwgKG5vd190cywpKQogICAgdG9rZW4gPSBzZWNy
ZXRzLnRva2VuX2hleCgzMikKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8g
YWRtaW5fbG9naW5fdG9rZW5zKHRva2VuLCBleHBpcmVzX2F0LCBjcmVhdGVkX2F0KSBWQUxVRVMg
KD8sID8sID8pIiwKICAgICAgICAodG9rZW4sIG5vd190cyArIHR0bF9zZWNvbmRzLCBub3dfaXNv
KCkpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIHRva2VuCgoKZGVmIGNvbnN1
bWVfYWRtaW5fbG9naW5fdG9rZW4oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0b2tlbjogc3Ry
KSAtPiBzdHIgfCBOb25lOgogICAgaWYgbm90IFRPS0VOX1JFLmZ1bGxtYXRjaCh0b2tlbik6CiAg
ICAgICAgcmV0dXJuIE5vbmUKICAgIG5vd190cyA9IGludCh0aW1lLnRpbWUoKSkKICAgIGNvbm4u
ZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9naW5fdG9rZW5zIFdIRVJFIGV4cGlyZXNfYXQg
PD0gPyIsIChub3dfdHMsKSkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fc2Vz
c2lvbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/IiwgKG5vd190cywpKQogICAgcm93ID0gY29ubi5l
eGVjdXRlKAogICAgICAgICJTRUxFQ1QgdG9rZW4gRlJPTSBhZG1pbl9sb2dpbl90b2tlbnMgV0hF
UkUgdG9rZW49PyBBTkQgZXhwaXJlc19hdCA+ID8iLAogICAgICAgICh0b2tlbiwgbm93X3RzKSwK
ICAgICkuZmV0Y2hvbmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgY29ubi5jb21taXQo
KQogICAgICAgIHJldHVybiBOb25lCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWlu
X2xvZ2luX3Rva2VucyBXSEVSRSB0b2tlbj0/IiwgKHRva2VuLCkpCiAgICBzZXNzaW9uX2lkID0g
c2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJ
TlRPIGFkbWluX3Nlc3Npb25zKHNlc3Npb25faWQsIGV4cGlyZXNfYXQsIGNyZWF0ZWRfYXQpIFZB
TFVFUyAoPywgPywgPykiLAogICAgICAgIChzZXNzaW9uX2lkLCBub3dfdHMgKyBBRE1JTl9TRVNT
SU9OX1RUTF9TRUNPTkRTLCBub3dfaXNvKCkpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAg
cmV0dXJuIHNlc3Npb25faWQKCgpkZWYgaXNfdmFsaWRfYWRtaW5fc2Vzc2lvbihjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIHNlc3Npb25faWQ6IHN0cikgLT4gYm9vbDoKICAgIGlmIG5vdCBzZXNz
aW9uX2lkIG9yIG5vdCBUT0tFTl9SRS5mdWxsbWF0Y2goc2Vzc2lvbl9pZCk6CiAgICAgICAgcmV0
dXJuIEZhbHNlCiAgICBub3dfdHMgPSBpbnQodGltZS50aW1lKCkpCiAgICByb3cgPSBjb25uLmV4
ZWN1dGUoCiAgICAgICAgIlNFTEVDVCAxIEZST00gYWRtaW5fc2Vzc2lvbnMgV0hFUkUgc2Vzc2lv
bl9pZD0/IEFORCBleHBpcmVzX2F0ID4gPyIsCiAgICAgICAgKHNlc3Npb25faWQsIG5vd190cyks
CiAgICApLmZldGNob25lKCkKICAgIHJldHVybiByb3cgaXMgbm90IE5vbmUKCgpkZWYgcmV2b2tl
X2FkbWluX3Nlc3Npb24oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBzZXNzaW9uX2lkOiBzdHIp
IC0+IE5vbmU6CiAgICBpZiBzZXNzaW9uX2lkIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goc2Vzc2lv
bl9pZCk6CiAgICAgICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9zZXNzaW9ucyBX
SEVSRSBzZXNzaW9uX2lkPT8iLCAoc2Vzc2lvbl9pZCwpKQogICAgICAgIGNvbm4uY29tbWl0KCkK
CgpkZWYgYWRtaW5fbG9naW5fbGluayhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHN0cjoK
ICAgIHRva2VuID0gY3JlYXRlX2FkbWluX2xvZ2luX3Rva2VuKGNvbm4pCiAgICByZXR1cm4gZiJ7
c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCl9L2FkbWluL2xvZ2luL3t0b2tlbn0iCgoKZGVmIGNtZF9s
b2dpbl91cmwoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNw
YWNlKSAtPiBOb25lOgogICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdXNlcm5hbWUgRlJP
TSB1c2VycyBXSEVSRSBpc19hZG1pbj0xIE9SREVSIEJZIGlkIExJTUlUIDEiKS5mZXRjaG9uZSgp
CiAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWwmuacquWI
m+W7uueuoeeQhuWRmOi0puWPt++8jOivt+WFiOi/kOihjCBzYi11c2VyIGFkZCBhZG1pbiAw44CC
IikKICAgIGxvZ2luX3VybCA9IGFkbWluX2xvZ2luX2xpbmsoY29ubikKICAgIHByaW50KGYi5LiA
5qyh5oCn55m75b2V6ZO+5o6l77yINSDliIbpkp/lhoXmnInmlYjvvIzngrnlh7vkuIDmrKHljbPk
vZzlup/vvInvvJp7bG9naW5fdXJsfSIpCiAgICBwcmludChmIueZu+W9leaIkOWKn+WQjuWbuuWu
muiuv+mXruWcsOWdgO+8iDMwIOWkqeWFjeWvhu+8ie+8mnthZG1pbl9wYWdlX2xpbmsoKX0iKQoK
CmRlZiBjbWRfaW5pdChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5O
YW1lc3BhY2UpIC0+IE5vbmU6CiAgICBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAgICBiYXNlX3By
b3h5X2xpbmVzKCkKICAgIHN1YnNjcmlwdGlvbl9iYXNlX3VybCgpCiAgICBlbnN1cmVfdHVpY19w
b3J0cyhjb25uKQogICAgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkKICAgIGxvY2tfYmFzZV90dWlj
X2luYm91bmQoKQogICAgaWYgbm90IERSWV9SVU4gYW5kIG5vdCBjb21tYW5kX2V4aXN0cygiaXB0
YWJsZXMtc2F2ZSIpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5YiwIGlwdGFi
bGVzLXNhdmXvvIzml6Dms5Xov5vooYzmjInnlKjmiLfmtYHph4/nu5/orqHjgIIiKQogICAgVVNF
UlNfRElSLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9kKFVT
RVJTX0RJUiwgMG83MDApCiAgICBpZiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgcmVuZGVyX2lu
Ym91bmRzKGNvbm4pCiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIGZvciBy
b3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMo
cm93KToKICAgICAgICAgICAgZmlyZXdhbGxfb3Blbihwb3J0KQogICAgc3luY19jb3VudGVyX3J1
bGVzKGNvbm4pCiAgICB2YWxpZGF0ZV9hbmRfcmVsb2FkKCkKICAgIHByaW50KGYi5aSa55So5oi3
5pWw5o2u5bqT5bey5bCx57uq77yae0RCX1BBVEh9IikKCgpkZWYgY21kX2FkZChjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlm
IG5vdCBVU0VSTkFNRV9SRS5mdWxsbWF0Y2goYXJncy51c2VybmFtZSk6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLnlKjmiLflkI3lj6rog73ljIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvl
iJLnur/lkozov57lrZfnrKbvvIzplb/luqYgMS0zMuOAgiIpCiAgICBjb2xsZWN0X3VzYWdlKGNv
bm4pCiAgICBpc19hZG1pbiA9IDEgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgQ09VTlQoKikgRlJP
TSB1c2VycyIpLmZldGNob25lKClbMF0gPT0gMCBlbHNlIDAKICAgIG5vdGUgPSBwYXJzZV9ub3Rl
KGdldGF0dHIoYXJncywgIm5vdGUiLCAiIikpCiAgICBleHBpcmVzX2F0ID0gIiIgaWYgaXNfYWRt
aW4gZWxzZSBwYXJzZV9leHBpcmVzX2F0KGdldGF0dHIoYXJncywgImV4cGlyZXNfYXQiLCAiIikp
CiAgICBzdWJfbW9kZSA9IHBhcnNlX3N1Yl9tb2RlKGdldGF0dHIoYXJncywgInN1Yl9tb2RlIiwg
ImNhbXB1cyIpKQogICAgZW5hYmxlZCA9IDAgaWYgKG5vdCBpc19hZG1pbiBhbmQgZXhwaXJlc19h
dCBhbmQgdG9kYXlfY25fc3RyKCkgPiBleHBpcmVzX2F0KSBlbHNlIDEKICAgIGRpc2FibGVkX3Jl
YXNvbiA9ICJleHBpcmVkIiBpZiBlbmFibGVkID09IDAgZWxzZSAiIgogICAgc3RhbXAgPSBub3df
aXNvKCkKICAgIHRyeToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIklOU0VS
VCBJTlRPIHVzZXJzCiAgICAgICAgICAgICAgICh1c2VybmFtZSxpc19hZG1pbix0b2tlbixwYXNz
d29yZCxwb3J0LHF1b3RhX2J5dGVzLGVuYWJsZWQsZGlzYWJsZWRfcmVhc29uLAogICAgICAgICAg
ICAgICAgbm90ZSxleHBpcmVzX2F0LHN1Yl9tb2RlLGNyZWF0ZWRfYXQsdXBkYXRlZF9hdCkKICAg
ICAgICAgICAgICAgVkFMVUVTICg/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/KSIiIiwKICAgICAg
ICAgICAgKAogICAgICAgICAgICAgICAgYXJncy51c2VybmFtZSwKICAgICAgICAgICAgICAgIGlz
X2FkbWluLAogICAgICAgICAgICAgICAgc2VjcmV0cy50b2tlbl9oZXgoMzIpLAogICAgICAgICAg
ICAgICAgc2VjcmV0cy50b2tlbl9oZXgoMzIpLAogICAgICAgICAgICAgICAgYWxsb2NhdGVfcG9y
dChjb25uKSwKICAgICAgICAgICAgICAgIHBhcnNlX3F1b3RhX2diKGFyZ3MucXVvdGFfZ2IpLAog
ICAgICAgICAgICAgICAgZW5hYmxlZCwKICAgICAgICAgICAgICAgIGRpc2FibGVkX3JlYXNvbiwK
ICAgICAgICAgICAgICAgIG5vdGUsCiAgICAgICAgICAgICAgICBleHBpcmVzX2F0LAogICAgICAg
ICAgICAgICAgc3ViX21vZGUsCiAgICAgICAgICAgICAgICBzdGFtcCwKICAgICAgICAgICAgICAg
IHN0YW1wLAogICAgICAgICAgICApLAogICAgICAgICkKICAgICAgICBjb25uLmNvbW1pdCgpCiAg
ICBleGNlcHQgc3FsaXRlMy5JbnRlZ3JpdHlFcnJvciBhcyBleGM6CiAgICAgICAgcmFpc2UgTWFu
YWdlckVycm9yKGYi55So5oi35bey5a2Y5Zyo5oiW6ZqP5py65Yet5o2u5Y+R55Sf5Yay56qB77ya
e2FyZ3MudXNlcm5hbWV9IikgZnJvbSBleGMKICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIHJv
dyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBwcmludChmIueUqOaIt++8mnty
b3dbJ3VzZXJuYW1lJ119ICh7J+euoeeQhuWRmCcgaWYgcm93Wydpc19hZG1pbiddIGVsc2UgJ+aZ
rumAmueUqOaItyd9KSIpCiAgICBwcmludChmIkh5c3RlcmlhMiDnq6/lj6PvvJp7cm93Wydwb3J0
J119L3VkcCIpCiAgICBpZiByb3dbInR1aWNfcG9ydCJdOgogICAgICAgIHByaW50KGYiVFVJQyDn
q6/lj6PvvJp7cm93Wyd0dWljX3BvcnQnXX0vdWRwIikKICAgICAgICBwcmludChmIlRVSUMgVVVJ
RO+8mnt0dWljX3V1aWQocm93KX0iKQogICAgcHJpbnQoZiLljY/orq7lr4bnoIHvvJp7cm93Wydw
YXNzd29yZCddfSIpCiAgICBwcmludChmIumineW6pu+8mnsn5LiN6ZmQ6YePJyBpZiByb3dbJ3F1
b3RhX2J5dGVzJ10gPT0gMCBlbHNlIGZtdF9nYihyb3dbJ3F1b3RhX2J5dGVzJ10pfSIpCiAgICBw
cmludChmIuiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAgaWYgcm93WyJpc19hZG1pbiJd
OgogICAgICAgIHByaW50KGYi566h55CG572R6aG177yIMzDlpKnlhY3lr4blm7rlrprlnLDlnYDv
vInvvJp7YWRtaW5fcGFnZV9saW5rKHJvdyl9IikKICAgICAgICBwcmludChmIummluasoeS4gOas
oeaAp+eZu+W9lemTvuaOpe+8iDXliIbpkp/mnInmlYjvvInvvJp7YWRtaW5fbG9naW5fbGluayhj
b25uKX0iKQoKCmRlZiBwcmludF91c2VyKHJvdzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVfc2Vj
cmV0OiBib29sID0gRmFsc2UpIC0+IE5vbmU6CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMi
XSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEgPSAi5LiN6ZmQ6YePIiBpZiByb3db
InF1b3RhX2J5dGVzIl0gPT0gMCBlbHNlIGZtdF9nYihyb3dbInF1b3RhX2J5dGVzIl0pCiAgICBy
ZW1haW5pbmcgPSAi5LiN6ZmQ6YePIiBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMCBlbHNlIGZt
dF9nYihtYXgocm93WyJxdW90YV9ieXRlcyJdIC0gdXNlZCwgMCkpCiAgICBzdGF0ZSA9ICLlkK/n
lKgiCiAgICBpZiBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgc3RhdGUgPSAi5YGc55SoIgog
ICAgZWxpZiByb3dbInF1b3RhX2J5dGVzIl0gYW5kIHVzZWQgPj0gcm93WyJxdW90YV9ieXRlcyJd
OgogICAgICAgIHN0YXRlID0gIuW3sui2hemine+8iOS7heaPkOekuu+8iSIKICAgIHByb3RvY29s
X3BvcnRzID0gZiJIeXN0ZXJpYTIge3Jvd1sncG9ydCddfSIKICAgIGlmIHJvd1sidHVpY19wb3J0
Il0gYW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lOgogICAgICAgIHByb3Rv
Y29sX3BvcnRzICs9IGYiIC8gVFVJQyB7cm93Wyd0dWljX3BvcnQnXX0iCiAgICBwcmludCgKICAg
ICAgICBmIntyb3dbJ2lkJ106PjN9ICB7cm93Wyd1c2VybmFtZSddOjwxNn0gIHsn566h55CG5ZGY
JyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn55So5oi3Jzo8NH0gICIKICAgICAgICBmIntzdGF0
ZTo8MTJ9ICDnq6/lj6Mge3Byb3RvY29sX3BvcnRzfSAg5LiK5LygIHtmbXRfZ2Iocm93Wyd1cGxv
YWRfYnl0ZXMnXSl9ICAiCiAgICAgICAgZiLkuIvovb0ge2ZtdF9nYihyb3dbJ2Rvd25sb2FkX2J5
dGVzJ10pfSAg5bey55SoIHtmbXRfZ2IodXNlZCl9ICDlj6/nlKgge3JlbWFpbmluZ30gIOmZkOmi
nSB7cXVvdGF9IgogICAgKQogICAgaWYgaW5jbHVkZV9zZWNyZXQ6CiAgICAgICAgcHJpbnQoZiIg
ICAgIOWNj+iuruWvhuegge+8mntyb3dbJ3Bhc3N3b3JkJ119IikKICAgICAgICBpZiByb3dbInR1
aWNfcG9ydCJdIGFuZCBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZToKICAgICAg
ICAgICAgcHJpbnQoZiIgICAgIFRVSUMgVVVJRO+8mnt0dWljX3V1aWQocm93KX0iKQogICAgICAg
IHByaW50KGYiICAgICDorqLpmIXvvJp7dXNlcl9saW5rKHJvdyl9IikKICAgICAgICBpZiByb3db
ImlzX2FkbWluIl06CiAgICAgICAgICAgIHByaW50KGYiICAgICDnrqHnkIbnvZHpobXvvIgzMOWk
qeWFjeWvhuWbuuWumuWcsOWdgO+8ie+8mnthZG1pbl9wYWdlX2xpbmsocm93KX0iKQogICAgICAg
ICAgICBwcmludCgiICAgICDojrflj5bkuIDmrKHmgKfnmbvlvZXpk77mjqXvvJpzYi11c2VyIGxv
Z2luLXVybCIpCgoKZGVmIGNtZF9saXN0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6
IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAg
IHJvd3MgPSBhbGxfdXNlcnMoY29ubikKICAgIGlmIG5vdCByb3dzOgogICAgICAgIHByaW50KCLo
v5jmsqHmnInnlKjmiLfjgILnrKzkuIDkuKrliJvlu7rnmoTnlKjmiLflsIbmiJDkuLrnrqHnkIbl
kZjjgIIiKQogICAgICAgIHJldHVybgogICAgZm9yIHJvdyBpbiByb3dzOgogICAgICAgIHByaW50
X3VzZXIocm93KQogICAgdG90YWxfdXAgPSBzdW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93
IGluIHJvd3MpCiAgICB0b3RhbF9kb3duID0gc3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Ig
cm93IGluIHJvd3MpCiAgICBwcmludChmIuaAu+iuoe+8mueUqOaItyB7bGVuKHJvd3Mpfe+8jOS4
iuS8oCB7Zm10X2diKHRvdGFsX3VwKX3vvIzkuIvovb0ge2ZtdF9nYih0b3RhbF9kb3duKX3vvIzl
t7LnlKgge2ZtdF9nYih0b3RhbF91cCArIHRvdGFsX2Rvd24pfSIpCgoKZGVmIGNtZF9zaG93KGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25l
OgogICAgY29sbGVjdF91c2FnZShjb25uKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBh
cmdzLnVzZXJuYW1lKSwgaW5jbHVkZV9zZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX3F1b3RhKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgog
ICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihj
b25uLCBhcmdzLnVzZXJuYW1lKQogICAgcXVvdGFfYnl0ZXMgPSBwYXJzZV9xdW90YV9nYihhcmdz
LnF1b3RhX2diKQogICAgY29ubi5leGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIHF1b3RhX2J5dGVz
PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLCAocXVvdGFfYnl0ZXMsIG5vd19pc28oKSwgcm93
WyJpZCJdKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25uLCBh
cmdzLnVzZXJuYW1lKQogICAgaWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpOgog
ICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIGVsc2U6CiAgICAgICAgcG9saWN5X2NoYW5n
ZWQsIHJlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICBp
ZiBwb2xpY3lfY2hhbmdlZDoKICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVk
X3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkKICAgICAgICBlbHNlOgogICAgICAgICAgICBy
ZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBh
cmdzLnVzZXJuYW1lKSkKCgpkZWYgY21kX3Jlc2V0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwg
YXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25u
LCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQog
ICAgY29ubi5leGVjdXRlKAogICAgICAgICIiIlVQREFURSB1c2VycyBTRVQgdXBsb2FkX2J5dGVz
PTAsZG93bmxvYWRfYnl0ZXM9MCwKICAgICAgICAgICBsYXN0X3VwbG9hZF9jb3VudGVyPTAsbGFz
dF9kb3dubG9hZF9jb3VudGVyPTAsdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iIiIsCiAgICAgICAg
KG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHVwZGF0
ZWQgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgbWF5YmVfcmVjb3Zlcl91
c2VyKGNvbm4sIHVwZGF0ZWQpOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIGVsc2U6
CiAgICAgICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICAgICAgcmVuZGVyX3N1YnNjcmlw
dGlvbnMoY29ubikKICAgIHByaW50KGYi5bey5riF6Zu255So5oi3IHthcmdzLnVzZXJuYW1lfSDn
moTkuIrkvKDlkozkuIvovb3ntK/orqHmtYHph4/jgIIiKQoKCmRlZiBjbWRfdG9nZ2xlKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlLCBlbmFibGVkOiBi
b29sKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICBy
b3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgcmVhc29uID0gIiIgaWYgZW5h
YmxlZCBlbHNlICJtYW51YWwiCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlVQREFURSB1c2Vy
cyBTRVQgZW5hYmxlZD0/LGRpc2FibGVkX3JlYXNvbj0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/
IiwKICAgICAgICAoMSBpZiBlbmFibGVkIGVsc2UgMCwgcmVhc29uLCBub3dfaXNvKCksIHJvd1si
aWQiXSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJl
bW92ZWRfcG9ydHM9Tm9uZSBpZiBlbmFibGVkIGVsc2UgdXNlcl9wb3J0cyhyb3csIGluY2x1ZGVf
c3RhbGVfdHVpYz1UcnVlKSkKICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDlt7J7
J+WQr+eUqCcgaWYgZW5hYmxlZCBlbHNlICflgZznlKgnfeOAgiIpCgoKZGVmIGNtZF9kZWxldGUo
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5v
bmU6CiAgICBpZiBub3QgYXJncy55ZXM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliKDp
maTnlKjmiLfkvJrkvb/lhbblh63mja7lkozorqLpmIXlpLHmlYjvvJvor7fov73liqAgLS15ZXMg
56Gu6K6k44CCIikKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93
ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIGlmIHJvd1siaXNfYWRtaW4iXToK
ICAgICAgICBzdWNjZXNzb3IgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCBpZCBGUk9NIHVzZXJzIFdI
RVJFIGlkPD4/IE9SREVSIEJZIGlkIExJTUlUIDEiLCAocm93WyJpZCJdLCkpLmZldGNob25lKCkK
ICAgICAgICBpZiBzdWNjZXNzb3IgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGlzX2FkbWluPTEsZXhwaXJlc19h
dD0nJyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAobm93X2lzbygp
LCBzdWNjZXNzb3JbImlkIl0pLAogICAgICAgICAgICApCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVU
RSBGUk9NIHVzZXJzIFdIRVJFIGlkPT8iLCAocm93WyJpZCJdLCkpCiAgICBjb25uLmNvbW1pdCgp
CiAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9dXNlcl9wb3J0cyhyb3csIGlu
Y2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkKICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1l
fSDlt7LliKDpmaTjgIIiKQoKCmRlZiBjbWRfcm90YXRlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlLCBmaWVsZDogc3RyKSAtPiBOb25lOgogICAgY29s
bGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBh
cmdzLnVzZXJuYW1lKQogICAgdmFsdWUgPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgIGNvbm4u
ZXhlY3V0ZShmIlVQREFURSB1c2VycyBTRVQge2ZpZWxkfT0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBp
ZD0/IiwgKHZhbHVlLCBub3dfaXNvKCksIHJvd1siaWQiXSkpCiAgICBjb25uLmNvbW1pdCgpCiAg
ICBpZiBmaWVsZCA9PSAicGFzc3dvcmQiOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAg
ICAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFtZX0g55qEIEh5c3RlcmlhMi9UVUlDIOWv
hueggeW3sui9ruaNou+8jOaXp+iKgueCueeri+WNs+WkseaViOOAgiIpCiAgICBlbHNlOgogICAg
ICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgcHJpbnQoZiLnlKjmiLcge2Fy
Z3MudXNlcm5hbWV9IOeahOiuoumYheS7pOeJjOW3sui9ruaNou+8jOaXp+iuoumYhSBVUkwg56uL
5Y2z5aSx5pWI44CCIikKICAgIHByaW50X3VzZXIoZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFt
ZSksIGluY2x1ZGVfc2VjcmV0PVRydWUpCgoKZGVmIGNtZF9jb2xsZWN0KGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxl
Y3RfdXNhZ2UoY29ubikKCgpkZWYgY21kX3JlbmRlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24s
IF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNv
bm4sIHJlbmRlcj1GYWxzZSkKICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIHByaW50KCLnlKjm
iLfphY3nva7jgIHorqLpmIXjgIHnq6/lj6PlkozorqHmlbDop4TliJnlt7Lph43mlrDnlJ/miJDj
gIIiKQoKCmRlZiBjbWRfY2xlYW51cChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBh
cmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRl
cj1GYWxzZSkKICAgIGZvciByb3cgaW4gYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0
IGluIHVzZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSk6CiAgICAgICAgICAg
IGZpcmV3YWxsX2Nsb3NlKHBvcnQpCiAgICByZW1vdmVfY291bnRlcl9ydWxlcygpCgoKZGVmIG1l
YXN1cmVfc3BlZWRzKAogICAgcm93czogbGlzdFtzcWxpdGUzLlJvd10sIG5vdzogZmxvYXQgfCBO
b25lID0gTm9uZQopIC0+IHR1cGxlW2ludCB8IE5vbmUsIGRpY3RbaW50LCBpbnQgfCBOb25lXV06
CiAgICAiIiJCeXRlcyBwZXIgc2Vjb25kIG9mIHVwbG9hZCBwbHVzIGRvd25sb2FkIHNpbmNlIHRo
ZSBwcmV2aW91cyBzYW1wbGUuIiIiCiAgICBnbG9iYWwgX3NwZWVkX3NhbXBsZQogICAgbW9tZW50
ID0gdGltZS5tb25vdG9uaWMoKSBpZiBub3cgaXMgTm9uZSBlbHNlIG5vdwogICAgY3VycmVudCA9
IHsKICAgICAgICBpbnQocm93WyJpZCJdKTogaW50KHJvd1sidXBsb2FkX2J5dGVzIl0pICsgaW50
KHJvd1siZG93bmxvYWRfYnl0ZXMiXSkgZm9yIHJvdyBpbiByb3dzCiAgICB9CiAgICBwZXJfdXNl
cjogZGljdFtpbnQsIGludCB8IE5vbmVdID0ge3VzZXJfaWQ6IE5vbmUgZm9yIHVzZXJfaWQgaW4g
Y3VycmVudH0KICAgIHRvdGFsOiBpbnQgfCBOb25lID0gTm9uZQogICAgaWYgX3NwZWVkX3NhbXBs
ZSBpcyBub3QgTm9uZToKICAgICAgICBwcmV2aW91c19hdCwgcHJldmlvdXMgPSBfc3BlZWRfc2Ft
cGxlCiAgICAgICAgZWxhcHNlZCA9IG1vbWVudCAtIHByZXZpb3VzX2F0CiAgICAgICAgY29tbW9u
ID0gW3VzZXJfaWQgZm9yIHVzZXJfaWQgaW4gY3VycmVudCBpZiB1c2VyX2lkIGluIHByZXZpb3Vz
XQogICAgICAgIGlmIGVsYXBzZWQgPj0gMC4yIGFuZCBjb21tb246CiAgICAgICAgICAgIGRlbHRh
cyA9IFttYXgoMCwgY3VycmVudFt1c2VyX2lkXSAtIHByZXZpb3VzW3VzZXJfaWRdKSBmb3IgdXNl
cl9pZCBpbiBjb21tb25dCiAgICAgICAgICAgIHRvdGFsID0gaW50KHN1bShkZWx0YXMpIC8gZWxh
cHNlZCkKICAgICAgICAgICAgZm9yIHVzZXJfaWQsIGRlbHRhIGluIHppcChjb21tb24sIGRlbHRh
cyk6CiAgICAgICAgICAgICAgICBwZXJfdXNlclt1c2VyX2lkXSA9IGludChkZWx0YSAvIGVsYXBz
ZWQpCiAgICBfc3BlZWRfc2FtcGxlID0gKG1vbWVudCwgY3VycmVudCkKICAgIHJldHVybiB0b3Rh
bCwgcGVyX3VzZXIKCgpkZWYgcmVhZF9zaW5nX2JveF9zdGF0dXMoKSAtPiBkaWN0W3N0ciwgb2Jq
ZWN0XToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogImRy
eS1ydW4iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBp
ZiBub3QgY29tbWFuZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJldHVybiB7ImFjdGl2
ZV9zdGF0ZSI6ICJ1bmtub3duIiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6
IEZhbHNlfQogICAgcmVzdWx0ID0gcnVuKAogICAgICAgIFsKICAgICAgICAgICAgInN5c3RlbWN0
bCIsCiAgICAgICAgICAgICJzaG93IiwKICAgICAgICAgICAgIi1wIiwKICAgICAgICAgICAgIkFj
dGl2ZVN0YXRlIiwKICAgICAgICAgICAgIi1wIiwKICAgICAgICAgICAgIkFjdGl2ZUVudGVyVGlt
ZXN0YW1wTW9ub3RvbmljIiwKICAgICAgICAgICAgInNpbmctYm94IiwKICAgICAgICBdLAogICAg
ICAgIGNoZWNrPUZhbHNlLAogICAgICAgIGNhcHR1cmU9VHJ1ZSwKICAgICkKICAgIGlmIHJlc3Vs
dC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogInVua25v
d24iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBwcm9w
czogZGljdFtzdHIsIHN0cl0gPSB7fQogICAgZm9yIGxpbmUgaW4gcmVzdWx0LnN0ZG91dC5zcGxp
dGxpbmVzKCk6CiAgICAgICAgaWYgIj0iIGluIGxpbmU6CiAgICAgICAgICAgIGssIHYgPSBsaW5l
LnNwbGl0KCI9IiwgMSkKICAgICAgICAgICAgcHJvcHNbay5zdHJpcCgpXSA9IHYuc3RyaXAoKQog
ICAgYWN0aXZlX3N0YXRlID0gcHJvcHMuZ2V0KCJBY3RpdmVTdGF0ZSIsICJ1bmtub3duIikgb3Ig
InVua25vd24iCiAgICB1cHRpbWVfc2Vjb25kczogaW50IHwgTm9uZSA9IE5vbmUKICAgIHRyeToK
ICAgICAgICBlbnRlcl9tb25vX3VzID0gaW50KHByb3BzLmdldCgiQWN0aXZlRW50ZXJUaW1lc3Rh
bXBNb25vdG9uaWMiLCAiMCIpIG9yICIwIikKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAg
IGVudGVyX21vbm9fdXMgPSAwCiAgICBpZiBhY3RpdmVfc3RhdGUgPT0gImFjdGl2ZSIgYW5kIGVu
dGVyX21vbm9fdXMgPiAwOgogICAgICAgIHVwdGltZV9zZWNvbmRzID0gbWF4KDAsIGludCh0aW1l
Lm1vbm90b25pYygpIC0gZW50ZXJfbW9ub191cyAvIDFfMDAwXzAwMCkpCiAgICByZXR1cm4gewog
ICAgICAgICJhY3RpdmVfc3RhdGUiOiBhY3RpdmVfc3RhdGUsCiAgICAgICAgInVwdGltZV9zZWNv
bmRzIjogdXB0aW1lX3NlY29uZHMsCiAgICAgICAgImF2YWlsYWJsZSI6IFRydWUsCiAgICB9CgoK
ZGVmIHJlYWRfY3B1X3BlcmNlbnQoKSAtPiBmbG9hdCB8IE5vbmU6CiAgICBnbG9iYWwgX2NwdV9z
YW1wbGUKICAgIHRyeToKICAgICAgICB3aXRoIG9wZW4oIi9wcm9jL3N0YXQiLCBlbmNvZGluZz0i
dXRmLTgiKSBhcyBmaDoKICAgICAgICAgICAgZmlyc3RfbGluZSA9IGZoLnJlYWRsaW5lKCkKICAg
IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBwYXJ0cyA9IGZpcnN0X2xp
bmUuc3BsaXQoKQogICAgaWYgbGVuKHBhcnRzKSA8IDUgb3IgcGFydHNbMF0gIT0gImNwdSI6CiAg
ICAgICAgcmV0dXJuIE5vbmUKICAgIHRyeToKICAgICAgICBmaWVsZHMgPSBbaW50KHgpIGZvciB4
IGluIHBhcnRzWzE6XV0KICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIHJldHVybiBOb25l
CiAgICBpZGxlID0gZmllbGRzWzNdICsgKGZpZWxkc1s0XSBpZiBsZW4oZmllbGRzKSA+IDQgZWxz
ZSAwKQogICAgdG90YWwgPSBzdW0oZmllbGRzKQogICAgaWYgX2NwdV9zYW1wbGUgaXMgTm9uZToK
ICAgICAgICBfY3B1X3NhbXBsZSA9IChpZGxlLCB0b3RhbCkKICAgICAgICByZXR1cm4gTm9uZQog
ICAgcHJldl9pZGxlLCBwcmV2X3RvdGFsID0gX2NwdV9zYW1wbGUKICAgIF9jcHVfc2FtcGxlID0g
KGlkbGUsIHRvdGFsKQogICAgdG90YWxfZGVsdGEgPSB0b3RhbCAtIHByZXZfdG90YWwKICAgIGlk
bGVfZGVsdGEgPSBpZGxlIC0gcHJldl9pZGxlCiAgICBpZiB0b3RhbF9kZWx0YSA8PSAwOgogICAg
ICAgIHJldHVybiBOb25lCiAgICBwY3QgPSBtYXgoMC4wLCBtaW4oMTAwLjAsICgxLjAgLSBpZGxl
X2RlbHRhIC8gdG90YWxfZGVsdGEpICogMTAwLjApKQogICAgcmV0dXJuIHJvdW5kKHBjdCwgMSkK
CgpkZWYgcmVhZF9tZW1vcnlfaW5mbygpIC0+IGRpY3Rbc3RyLCBvYmplY3RdIHwgTm9uZToKICAg
IHRyeToKICAgICAgICB0ZXh0ID0gUGF0aCgiL3Byb2MvbWVtaW5mbyIpLnJlYWRfdGV4dChlbmNv
ZGluZz0idXRmLTgiKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAg
IHZhbHVlczogZGljdFtzdHIsIGludF0gPSB7fQogICAgZm9yIGxpbmUgaW4gdGV4dC5zcGxpdGxp
bmVzKCk6CiAgICAgICAgaWYgIjoiIG5vdCBpbiBsaW5lOgogICAgICAgICAgICBjb250aW51ZQog
ICAgICAgIGtleSwgcmVzdCA9IGxpbmUuc3BsaXQoIjoiLCAxKQogICAgICAgIHRva2VucyA9IHJl
c3Quc3BsaXQoKQogICAgICAgIGlmIG5vdCB0b2tlbnM6CiAgICAgICAgICAgIGNvbnRpbnVlCiAg
ICAgICAgdHJ5OgogICAgICAgICAgICB2YWx1ZXNba2V5LnN0cmlwKCldID0gaW50KHRva2Vuc1sw
XSkgKiAxMDI0CiAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgICAgIGNvbnRpbnVl
CiAgICB0b3RhbCA9IHZhbHVlcy5nZXQoIk1lbVRvdGFsIikKICAgIGF2YWlsYWJsZSA9IHZhbHVl
cy5nZXQoIk1lbUF2YWlsYWJsZSIpCiAgICBpZiBub3QgdG90YWwgb3IgYXZhaWxhYmxlIGlzIE5v
bmUgb3IgdG90YWwgPD0gMDoKICAgICAgICByZXR1cm4gTm9uZQogICAgdXNlZCA9IG1heCgwLCB0
b3RhbCAtIGF2YWlsYWJsZSkKICAgIHJldHVybiB7CiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90
YWwsCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJhdmFpbGFibGVfYnl0ZXMi
OiBhdmFpbGFibGUsCiAgICAgICAgInBlcmNlbnQiOiByb3VuZCh1c2VkIC8gdG90YWwgKiAxMDAu
MCwgMSksCiAgICB9CgoKZGVmIHJlYWRfZGlza19pbmZvKCkgLT4gZGljdFtzdHIsIG9iamVjdF0g
fCBOb25lOgogICAgdHJ5OgogICAgICAgIHVzYWdlID0gc2h1dGlsLmRpc2tfdXNhZ2UoIi8iKQog
ICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHBlcmNlbnQgPSByb3Vu
ZCh1c2FnZS51c2VkIC8gdXNhZ2UudG90YWwgKiAxMDAuMCwgMSkgaWYgdXNhZ2UudG90YWwgPiAw
IGVsc2UgMC4wCiAgICByZXR1cm4gewogICAgICAgICJ0b3RhbF9ieXRlcyI6IHVzYWdlLnRvdGFs
LAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNhZ2UudXNlZCwKICAgICAgICAiZnJlZV9ieXRlcyI6
IHVzYWdlLmZyZWUsCiAgICAgICAgInBlcmNlbnQiOiBwZXJjZW50LAogICAgfQoKCmRlZiB3ZWJf
c3lzdGVtX3BheWxvYWQoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHJldHVybiB7CiAgICAg
ICAgInNpbmdfYm94IjogcmVhZF9zaW5nX2JveF9zdGF0dXMoKSwKICAgICAgICAiY3B1X3BlcmNl
bnQiOiByZWFkX2NwdV9wZXJjZW50KCksCiAgICAgICAgIm1lbW9yeSI6IHJlYWRfbWVtb3J5X2lu
Zm8oKSwKICAgICAgICAiZGlzayI6IHJlYWRfZGlza19pbmZvKCksCiAgICAgICAgInJlZnJlc2hl
ZF9hdCI6IG5vd19pc28oKSwKICAgIH0KCgpkZWYgd2ViX2hpc3RvcnlfcGF5bG9hZCgKICAgIGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgKiwgZGF5czogaW50ID0gMzAsIHVzZXJuYW1lOiBzdHIg
PSAiIgopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgaWYgbm90IDEgPD0gZGF5cyA8PSBEQUlM
WV9VU0FHRV9SRVRFTlRJT05fREFZUzoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAw
LCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZU30g5LmL
6Ze055qE5pW05pWw44CCIikKICAgIHRvZGF5X2NuID0gdG9kYXlfY25fc3RyKCkKICAgIGVuZF9k
YXRlID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KHRvZGF5X2NuKQogICAgc3RhcnRfZGF0ZSA9IGVu
ZF9kYXRlIC0gZHQudGltZWRlbHRhKGRheXM9ZGF5cyAtIDEpCiAgICBzdGFydF9zdHIgPSBzdGFy
dF9kYXRlLmlzb2Zvcm1hdCgpCiAgICBjbGVhbmVkX3VzZXIgPSB1c2VybmFtZS5zdHJpcCgpCiAg
ICBieV9kYXk6IGRpY3Rbc3RyLCB0dXBsZVtpbnQsIGludF1dID0ge30KICAgIGlmIGNsZWFuZWRf
dXNlcjoKICAgICAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKGNsZWFuZWRfdXNlcik6
CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/m
l6DmlYjjgIIiKQogICAgICAgIHVzZXJfcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAi
U0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9PyIsIChjbGVhbmVkX3VzZXIsKQog
ICAgICAgICkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHVzZXJfcm93IGlzIE5vbmU6CiAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLnlKjmiLfkuI3lrZjlnKjjgIIiKQogICAg
ICAgIHJvd3MgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIlNFTEVDVCBkYXksIHVwbG9h
ZF9ieXRlcywgZG93bmxvYWRfYnl0ZXMgRlJPTSBkYWlseV91c2FnZQogICAgICAgICAgICAgICBX
SEVSRSB1c2VyX2lkPT8gQU5EIGRheT49PyBBTkQgZGF5PD0/IiIiLAogICAgICAgICAgICAodXNl
cl9yb3dbImlkIl0sIHN0YXJ0X3N0ciwgdG9kYXlfY24pLAogICAgICAgICkuZmV0Y2hhbGwoKQog
ICAgZWxzZToKICAgICAgICByb3dzID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJTRUxF
Q1QgZGF5LCBDT0FMRVNDRShTVU0odXBsb2FkX2J5dGVzKSwgMCkgQVMgdXBsb2FkX2J5dGVzLAog
ICAgICAgICAgICAgICAgICAgICAgQ09BTEVTQ0UoU1VNKGRvd25sb2FkX2J5dGVzKSwgMCkgQVMg
ZG93bmxvYWRfYnl0ZXMKICAgICAgICAgICAgICAgRlJPTSBkYWlseV91c2FnZQogICAgICAgICAg
ICAgICBXSEVSRSBkYXk+PT8gQU5EIGRheTw9PwogICAgICAgICAgICAgICBHUk9VUCBCWSBkYXki
IiIsCiAgICAgICAgICAgIChzdGFydF9zdHIsIHRvZGF5X2NuKSwKICAgICAgICApLmZldGNoYWxs
KCkKICAgIGZvciByb3cgaW4gcm93czoKICAgICAgICBieV9kYXlbcm93WyJkYXkiXV0gPSAoaW50
KHJvd1sidXBsb2FkX2J5dGVzIl0pLCBpbnQocm93WyJkb3dubG9hZF9ieXRlcyJdKSkKICAgIHNl
cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgdG90YWxfdXAgPSAwCiAgICB0
b3RhbF9kb3duID0gMAogICAgZm9yIG9mZnNldCBpbiByYW5nZShkYXlzKToKICAgICAgICBkYXlf
c3RyID0gKHN0YXJ0X2RhdGUgKyBkdC50aW1lZGVsdGEoZGF5cz1vZmZzZXQpKS5pc29mb3JtYXQo
KQogICAgICAgIHVwLCBkb3duID0gYnlfZGF5LmdldChkYXlfc3RyLCAoMCwgMCkpCiAgICAgICAg
dG90YWxfdXAgKz0gdXAKICAgICAgICB0b3RhbF9kb3duICs9IGRvd24KICAgICAgICBzZXJpZXMu
YXBwZW5kKHsKICAgICAgICAgICAgImRheSI6IGRheV9zdHIsCiAgICAgICAgICAgICJ1cGxvYWRf
Ynl0ZXMiOiB1cCwKICAgICAgICAgICAgImRvd25sb2FkX2J5dGVzIjogZG93biwKICAgICAgICAg
ICAgInVzZWRfYnl0ZXMiOiB1cCArIGRvd24sCiAgICAgICAgfSkKICAgIHJldHVybiB7CiAgICAg
ICAgImRheXMiOiBkYXlzLAogICAgICAgICJ1c2VybmFtZSI6IGNsZWFuZWRfdXNlciwKICAgICAg
ICAidG9kYXlfY24iOiB0b2RheV9jbiwKICAgICAgICAidG90YWxfdXBsb2FkX2J5dGVzIjogdG90
YWxfdXAsCiAgICAgICAgInRvdGFsX2Rvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwKICAgICAg
ICAidG90YWxfdXNlZF9ieXRlcyI6IHRvdGFsX3VwICsgdG90YWxfZG93biwKICAgICAgICAic2Vy
aWVzIjogc2VyaWVzLAogICAgfQoKCmRlZiB3ZWJfdXNlcl9wYXlsb2FkKAogICAgcm93OiBzcWxp
dGUzLlJvdywKICAgIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwKICAgIG1vbnRobHlfcXVv
dGE6IGludCwKICAgIHNwZWVkX2JwczogaW50IHwgTm9uZSA9IE5vbmUsCikgLT4gZGljdFtzdHIs
IG9iamVjdF06CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRf
Ynl0ZXMiXQogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0KICAgIGRpc3BsYXkgPSBzdWJz
Y3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwgbW9udGhseV9xdW90YSkKICAgIGFjY2Vzc19z
dGFjaywgbGFzdF9hY2Nlc3Nfc3RhY2sgPSBnZXRfdXNlcl9hY2Nlc3Nfc3RhY2soaW50KHJvd1si
aWQiXSkpCiAgICBkaXJlY3RfZ3JvdXBzX3JhdyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxl
X2dyb3VwcyJdCiAgICAgICAgaWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQog
ICAgICAgIGVsc2UgREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAg
ICByZXR1cm4gewogICAgICAgICJ1c2VybmFtZSI6IHJvd1sidXNlcm5hbWUiXSwKICAgICAgICAi
aXNfYWRtaW4iOiBib29sKHJvd1siaXNfYWRtaW4iXSksCiAgICAgICAgImVuYWJsZWQiOiBib29s
KHJvd1siZW5hYmxlZCJdKSwKICAgICAgICAiZGlzYWJsZWRfcmVhc29uIjogcm93WyJkaXNhYmxl
ZF9yZWFzb24iXSwKICAgICAgICAibm90ZSI6IHJvd1sibm90ZSJdLAogICAgICAgICJleHBpcmVz
X2F0IjogIiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2Ugcm93WyJleHBpcmVzX2F0Il0sCiAgICAg
ICAgInN1Yl9tb2RlIjogcm93WyJzdWJfbW9kZSJdLAogICAgICAgICJkaXJlY3RfcnVsZV9ncm91
cHMiOiBwYXJzZV91c2VyX2RpcmVjdF9ydWxlX2dyb3VwcyhkaXJlY3RfZ3JvdXBzX3JhdyksCiAg
ICAgICAgImFjY2Vzc19zdGFjayI6IGFjY2Vzc19zdGFjaywKICAgICAgICAibGFzdF9hY2Nlc3Nf
c3RhY2siOiBsYXN0X2FjY2Vzc19zdGFjaywKICAgICAgICAiaHlzdGVyaWEyX3BvcnQiOiByb3db
InBvcnQiXSwKICAgICAgICAidHVpY19wb3J0Ijogcm93WyJ0dWljX3BvcnQiXSwKICAgICAgICAi
dXBsb2FkX2J5dGVzIjogcm93WyJ1cGxvYWRfYnl0ZXMiXSwKICAgICAgICAiZG93bmxvYWRfYnl0
ZXMiOiByb3dbImRvd25sb2FkX2J5dGVzIl0sCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAog
ICAgICAgICJxdW90YV9ieXRlcyI6IHF1b3RhLAogICAgICAgICJyZW1haW5pbmdfYnl0ZXMiOiBt
YXgocXVvdGEgLSB1c2VkLCAwKSBpZiBxdW90YSBlbHNlIDAsCiAgICAgICAgInF1b3RhX2diIjog
cm91bmQocXVvdGEgLyBHSUIsIDYpLAogICAgICAgICJkaXNwbGF5X3VzZWRfYnl0ZXMiOiBkaXNw
bGF5WyJ1c2VkX2J5dGVzIl0sCiAgICAgICAgImRpc3BsYXlfdG90YWxfYnl0ZXMiOiBkaXNwbGF5
WyJ0b3RhbF9ieXRlcyJdLAogICAgICAgICJkaXNwbGF5X3JlbWFpbmluZ19ieXRlcyI6IGRpc3Bs
YXlbInJlbWFpbmluZ19ieXRlcyJdLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IGRpc3Bs
YXlbInVzZXNfc2VydmVyX3F1b3RhIl0sCiAgICAgICAgInNwZWVkX2JwcyI6IHNwZWVkX2JwcywK
ICAgICAgICAic3Vic2NyaXB0aW9uIjogdXNlcl9saW5rKHJvdyksCiAgICB9CgoKZGVmIHdlYl91
c2Vyc19wYXlsb2FkKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYWRtaW46IHNxbGl0ZTMuUm93
KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgICMgVGhlIHBhZ2UgcG9sbHMgb25jZSBhIHNlY29u
ZC4gS2VlcCBjb3VudGVycyBjdXJyZW50IHdpdGhvdXQgcmV3cml0aW5nCiAgICAjIGV2ZXJ5IHN1
YnNjcmlwdGlvbiBmaWxlIG9yIHJ1bm5pbmcgcG9saWN5IHJlbG9hZHMuCiAgICBjb2xsZWN0X3Vz
YWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICByb3dzID0g
YWxsX3VzZXJzKGNvbm4pCiAgICB0b3RhbF9zcGVlZCwgc3BlZWRzID0gbWVhc3VyZV9zcGVlZHMo
cm93cykKICAgIG1vbnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAg
dG90YWxfdXAgPSBzdW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0
b3RhbF9kb3duID0gc3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAg
ICB0b3RhbF91c2VkID0gdG90YWxfdXAgKyB0b3RhbF9kb3duCiAgICByZXR1cm4gewogICAgICAg
ICJhZG1pbiI6IGFkbWluWyJ1c2VybmFtZSJdLAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3df
aXNvKCksCiAgICAgICAgInRvZGF5X2NuIjogdG9kYXlfY25fc3RyKCksCiAgICAgICAgInRyYWZm
aWNfbW9udGgiOiBjdXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubiksCiAgICAgICAgImJpbGxpbmdf
cmVzZXRfZGF5IjogYmlsbGluZ19yZXNldF9kYXkoY29ubiksCiAgICAgICAgImF1dG9fZGlzYWJs
ZV9vdmVyX3F1b3RhIjogYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiksCiAgICAgICAgInNl
cnZlcl9tb250aGx5X3F1b3RhX2J5dGVzIjogbW9udGhseV9xdW90YSwKICAgICAgICAic2VydmVy
X21vbnRobHlfcXVvdGFfdGIiOiByb3VuZChtb250aGx5X3F1b3RhIC8gVElCLCA2KSwKICAgICAg
ICAic2VydmVyX21vbnRobHlfcmVtYWluaW5nX2J5dGVzIjogbWF4KG1vbnRobHlfcXVvdGEgLSB0
b3RhbF91c2VkLCAwKSwKICAgICAgICAidG90YWxzIjogewogICAgICAgICAgICAidXNlcl9jb3Vu
dCI6IGxlbihyb3dzKSwKICAgICAgICAgICAgInVwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAg
ICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiB0b3RhbF9kb3duLAogICAgICAgICAgICAidXNlZF9i
eXRlcyI6IHRvdGFsX3VzZWQsCiAgICAgICAgICAgICJzcGVlZF9icHMiOiB0b3RhbF9zcGVlZCwK
ICAgICAgICB9LAogICAgICAgICJ1c2VycyI6IFsKICAgICAgICAgICAgd2ViX3VzZXJfcGF5bG9h
ZChyb3csIHJvd3MsIG1vbnRobHlfcXVvdGEsIHNwZWVkcy5nZXQoaW50KHJvd1siaWQiXSkpKQog
ICAgICAgICAgICBmb3Igcm93IGluIHJvd3MKICAgICAgICBdLAogICAgfQoKCmNsYXNzIFNiVXNl
cldlYlNlcnZlcihodHRwLnNlcnZlci5UaHJlYWRpbmdIVFRQU2VydmVyKToKICAgIGFsbG93X3Jl
dXNlX2FkZHJlc3MgPSBUcnVlCiAgICBkYWVtb25fdGhyZWFkcyA9IFRydWUKCgpjbGFzcyBBZG1p
bldlYkhhbmRsZXIoaHR0cC5zZXJ2ZXIuQmFzZUhUVFBSZXF1ZXN0SGFuZGxlcik6CiAgICBzZXJ2
ZXJfdmVyc2lvbiA9ICJzYi11c2VyLWFkbWluIgogICAgc3lzX3ZlcnNpb24gPSAiIgogICAgbWF4
X2JvZHlfYnl0ZXMgPSA2NTUzNgogICAgc3ViX3JvdXRlX3JlID0gcmUuY29tcGlsZSgKICAgICAg
ICByIl4vdXNlci8oW2EtZjAtOV17NjR9KS8oY2xhc2gtY2FtcHVzLWZyZWV8cHJveGllc3xkaXJl
Y3QtcnVsZXMpJCIKICAgICkKICAgIGFkbWluX2xvZ2luX3JlID0gcmUuY29tcGlsZSgKICAgICAg
ICByIl4vYWRtaW4vbG9naW4vKFthLWYwLTldezY0fSkvPyQiCiAgICApCiAgICBhZG1pbl9yb3V0
ZV9yZSA9IHJlLmNvbXBpbGUoCiAgICAgICAgciJeL2FkbWluKD86LyhhcGkoPzovLiopPykpPy8/
JCIKICAgICkKICAgIHByb3h5X2hlYWRlcnMgPSAoIlgtRm9yd2FyZGVkLUZvciIsICJYLVJlYWwt
SVAiLCAiRm9yd2FyZGVkIikKCiAgICBkZWYgbG9nX21lc3NhZ2Uoc2VsZiwgX2Zvcm1hdDogc3Ry
LCAqX2FyZ3M6IG9iamVjdCkgLT4gTm9uZToKICAgICAgICAjIFVSTCBwYXRocyBjb250YWluIGFk
bWluaXN0cmF0b3IgY3JlZGVudGlhbHMuIE5ldmVyIGNvcHkgdGhlbSB0byBsb2dzLgogICAgICAg
IHJldHVybgoKICAgIGRlZiBfc2VjdXJpdHlfaGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAg
IHNlbGYuc2VuZF9oZWFkZXIoIkNhY2hlLUNvbnRyb2wiLCAibm8tc3RvcmUsIG1heC1hZ2U9MCIp
CiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiUHJhZ21hIiwgIm5vLWNhY2hlIikKICAgICAgICBz
ZWxmLnNlbmRfaGVhZGVyKCJSZWZlcnJlci1Qb2xpY3kiLCAibm8tcmVmZXJyZXIiKQogICAgICAg
IHNlbGYuc2VuZF9oZWFkZXIoIlgtQ29udGVudC1UeXBlLU9wdGlvbnMiLCAibm9zbmlmZiIpCiAg
ICAgICAgc2VsZi5zZW5kX2hlYWRlcigiWC1GcmFtZS1PcHRpb25zIiwgIkRFTlkiKQogICAgICAg
IHNlbGYuc2VuZF9oZWFkZXIoCiAgICAgICAgICAgICJDb250ZW50LVNlY3VyaXR5LVBvbGljeSIs
CiAgICAgICAgICAgICJkZWZhdWx0LXNyYyAnbm9uZSc7IHNjcmlwdC1zcmMgJ3Vuc2FmZS1pbmxp
bmUnOyBzdHlsZS1zcmMgJ3Vuc2FmZS1pbmxpbmUnOyAiCiAgICAgICAgICAgICJjb25uZWN0LXNy
YyAnc2VsZic7IGltZy1zcmMgJ3NlbGYnIGRhdGE6OyBiYXNlLXVyaSAnbm9uZSc7IGZvcm0tYWN0
aW9uICdzZWxmJzsgIgogICAgICAgICAgICAiZnJhbWUtYW5jZXN0b3JzICdub25lJyIsCiAgICAg
ICAgKQoKICAgIGRlZiBfc2VuZF9ieXRlcygKICAgICAgICBzZWxmLAogICAgICAgIHN0YXR1czog
aW50LAogICAgICAgIGJvZHk6IGJ5dGVzLAogICAgICAgIGNvbnRlbnRfdHlwZTogc3RyLAogICAg
ICAgIGhlYWRlcnM6IGRpY3Rbc3RyLCBzdHJdIHwgTm9uZSA9IE5vbmUsCiAgICApIC0+IE5vbmU6
CiAgICAgICAgc2VsZi5zZW5kX3Jlc3BvbnNlKHN0YXR1cykKICAgICAgICBzZWxmLl9zZWN1cml0
eV9oZWFkZXJzKCkKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJDb250ZW50LVR5cGUiLCBjb250
ZW50X3R5cGUpCiAgICAgICAgZm9yIG5hbWUsIHZhbHVlIGluIChoZWFkZXJzIG9yIHt9KS5pdGVt
cygpOgogICAgICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKG5hbWUsIHZhbHVlKQogICAgICAgIHNl
bGYuc2VuZF9oZWFkZXIoIkNvbnRlbnQtTGVuZ3RoIiwgc3RyKGxlbihib2R5KSkpCiAgICAgICAg
c2VsZi5lbmRfaGVhZGVycygpCiAgICAgICAgc2VsZi53ZmlsZS53cml0ZShib2R5KQoKICAgIGRl
ZiBfc2VuZF9qc29uKHNlbGYsIHN0YXR1czogaW50LCBwYXlsb2FkOiBkaWN0W3N0ciwgb2JqZWN0
XSkgLT4gTm9uZToKICAgICAgICBib2R5ID0ganNvbi5kdW1wcyhwYXlsb2FkLCBlbnN1cmVfYXNj
aWk9RmFsc2UsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAg
c2VsZi5fc2VuZF9ieXRlcyhzdGF0dXMsIGJvZHksICJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0
PXV0Zi04IikKCiAgICBkZWYgX2Vycm9yKHNlbGYsIHN0YXR1czogaW50LCBtZXNzYWdlOiBzdHIp
IC0+IE5vbmU6CiAgICAgICAgc2VsZi5fc2VuZF9qc29uKHN0YXR1cywgeyJlcnJvciI6IG1lc3Nh
Z2V9KQoKICAgIGRlZiBfcm91dGUoc2VsZikgLT4gdHVwbGVbc3RyIHwgTm9uZSwgc3RyXToKICAg
ICAgICBwYXRoID0gdXJsbGliLnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucGF0aAogICAgICAg
IHN1Yl9tYXRjaCA9IHNlbGYuc3ViX3JvdXRlX3JlLmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlm
IHN1Yl9tYXRjaCBpcyBub3QgTm9uZToKICAgICAgICAgICAgcmV0dXJuIHN1Yl9tYXRjaC5ncm91
cCgxKSwgc3ViX21hdGNoLmdyb3VwKDIpCiAgICAgICAgbG9naW5fbWF0Y2ggPSBzZWxmLmFkbWlu
X2xvZ2luX3JlLmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlmIGxvZ2luX21hdGNoIGlzIG5vdCBO
b25lOgogICAgICAgICAgICByZXR1cm4gbG9naW5fbWF0Y2guZ3JvdXAoMSksICJhZG1pbl9sb2dp
biIKICAgICAgICBpZiBwYXRoID09ICIvIjoKICAgICAgICAgICAgcmV0dXJuIE5vbmUsICJyZWRp
cmVjdF9hZG1pbiIKICAgICAgICBhZG1pbl9tYXRjaCA9IHNlbGYuYWRtaW5fcm91dGVfcmUuZnVs
bG1hdGNoKHBhdGgpCiAgICAgICAgaWYgYWRtaW5fbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAg
ICAgIHJldHVybiBOb25lLCBhZG1pbl9tYXRjaC5ncm91cCgxKSBvciAicGFnZSIKICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi6aG16Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikK
CiAgICBkZWYgX2lzX2RpcmVjdF9sb2NhbF90dW5uZWwoc2VsZikgLT4gYm9vbDoKICAgICAgICBj
bGllbnRfaXAgPSAoc2VsZi5jbGllbnRfYWRkcmVzc1swXSBvciAiIikgaWYgc2VsZi5jbGllbnRf
YWRkcmVzcyBlbHNlICIiCiAgICAgICAgaWYgY2xpZW50X2lwIG5vdCBpbiB7IjEyNy4wLjAuMSIs
ICI6OjEiLCAiOjpmZmZmOjEyNy4wLjAuMSJ9OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAg
ICAgICByZXR1cm4gbm90IGFueShzZWxmLmhlYWRlcnMuZ2V0KGhlYWRlcikgZm9yIGhlYWRlciBp
biBzZWxmLnByb3h5X2hlYWRlcnMpCgogICAgZGVmIF9zZXNzaW9uX2Nvb2tpZShzZWxmKSAtPiBz
dHI6CiAgICAgICAgcmF3X2Nvb2tpZSA9IHNlbGYuaGVhZGVycy5nZXQoIkNvb2tpZSIpIG9yICIi
CiAgICAgICAgZm9yIHBhcnQgaW4gcmF3X2Nvb2tpZS5zcGxpdCgiOyIpOgogICAgICAgICAgICBu
YW1lLCBzZXAsIHZhbHVlID0gcGFydC5zdHJpcCgpLnBhcnRpdGlvbigiPSIpCiAgICAgICAgICAg
IGlmIHNlcCBhbmQgbmFtZSA9PSBBRE1JTl9TRVNTSU9OX0NPT0tJRToKICAgICAgICAgICAgICAg
IHJldHVybiB2YWx1ZS5zdHJpcCgpCiAgICAgICAgcmV0dXJuICIiCgogICAgZGVmIF9hdXRob3Jp
emVfYWRtaW4oc2VsZiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzcWxpdGUzLlJvdzoK
ICAgICAgICBpZiBub3Qgc2VsZi5faXNfZGlyZWN0X2xvY2FsX3R1bm5lbCgpOgogICAgICAgICAg
ICBpZiBub3QgaXNfdmFsaWRfYWRtaW5fc2Vzc2lvbihjb25uLCBzZWxmLl9zZXNzaW9uX2Nvb2tp
ZSgpKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLnmbvlvZXl
t7LlpLHmlYjmiJbmnKrmjojmnYPvvIzor7flnKjmnI3liqHlmajov5DooYwgc2ItdXNlciBsb2dp
bi11cmwg6I635Y+W55m75b2V6ZO+5o6l44CCIikKICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUo
IlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgaXNfYWRtaW49MSBPUkRFUiBCWSBpZCBMSU1JVCAx
IikuZmV0Y2hvbmUoKQogICAgICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNTAzLCAi5bCa5pyq5Yib5bu6566h55CG5ZGY6LSm5Y+377yM6K+35YWI
5Zyo5pyN5Yqh5Zmo6L+Q6KGMIHNiLXVzZXIgYWRkIGFkbWluIDDjgIIiKQogICAgICAgIHJldHVy
biByb3cKCiAgICBkZWYgX3NlbmRfbG9naW5fcmVxdWlyZWRfcGFnZShzZWxmLCBtZXNzYWdlOiBz
dHIpIC0+IE5vbmU6CiAgICAgICAgaHRtbCA9ICgKICAgICAgICAgICAgIjwhZG9jdHlwZSBodG1s
PjxodG1sIGxhbmc9J3poLUNOJz48aGVhZD48bWV0YSBjaGFyc2V0PSd1dGYtOCc+IgogICAgICAg
ICAgICAiPG1ldGEgbmFtZT0ndmlld3BvcnQnIGNvbnRlbnQ9J3dpZHRoPWRldmljZS13aWR0aCxp
bml0aWFsLXNjYWxlPTEnPiIKICAgICAgICAgICAgIjx0aXRsZT7pnIDopoHnrqHnkIblkZjmjojm
nYM8L3RpdGxlPjxzdHlsZT4iCiAgICAgICAgICAgICJib2R5e21hcmdpbjowO21pbi1oZWlnaHQ6
MTAwdmg7ZGlzcGxheTpncmlkO3BsYWNlLWl0ZW1zOmNlbnRlcjtiYWNrZ3JvdW5kOiNGNkY2RjM7
Y29sb3I6IzE4MTgxQjsiCiAgICAgICAgICAgICJmb250LWZhbWlseTpJbnRlciwnUGluZ0Zhbmcg
U0MnLCdNaWNyb3NvZnQgWWFIZWknLHN5c3RlbS11aSxzYW5zLXNlcmlmO3BhZGRpbmc6MjBweDt9
IgogICAgICAgICAgICAiLmNhcmR7bWF4LXdpZHRoOjQ2MHB4O3dpZHRoOjEwMCU7YmFja2dyb3Vu
ZDojZmZmO2JvcmRlcjoxcHggc29saWQgI0U0RTRFMDtib3JkZXItcmFkaXVzOjE2cHg7IgogICAg
ICAgICAgICAicGFkZGluZzoyOHB4O2JveC1zaGFkb3c6MCA4cHggMjRweCByZ2JhKDI0LDI0LDI3
LC4wNik7fSIKICAgICAgICAgICAgImgxe21hcmdpbjowIDAgMTBweDtmb250LXNpemU6MjBweDt9
cHttYXJnaW46MCAwIDE0cHg7Y29sb3I6IzUyNTI1Qjtmb250LXNpemU6MTRweDtsaW5lLWhlaWdo
dDoxLjY7fSIKICAgICAgICAgICAgImNvZGV7ZGlzcGxheTpibG9jaztwYWRkaW5nOjEwcHggMTJw
eDtib3JkZXItcmFkaXVzOjEwcHg7YmFja2dyb3VuZDojRjRGNEYwO2NvbG9yOiMwRjc2NkU7Igog
ICAgICAgICAgICAiZm9udC1mYW1pbHk6dWktbW9ub3NwYWNlLFNGTW9uby1SZWd1bGFyLENvbnNv
bGFzLG1vbm9zcGFjZTtmb250LXNpemU6MTNweDt9IgogICAgICAgICAgICAiPC9zdHlsZT48L2hl
YWQ+PGJvZHk+PGRpdiBjbGFzcz0nY2FyZCc+IgogICAgICAgICAgICAiPGgxPueuoeeQhuaOp+WI
tuWPsOacqueZu+W9lTwvaDE+IgogICAgICAgICAgICBmIjxwPnttZXNzYWdlfTwvcD4iCiAgICAg
ICAgICAgICI8cD7or7flnKggVlBTIOe7iOerr+aJp+ihjOS7peS4i+WRveS7pOiOt+WPluS4gOas
oeaAp+eZu+W9lemTvuaOpe+8iOeCueWHu+WQjuacrOa1j+iniOWZqOWwhuS/neaMgSAzMCDlpKnl
hY3lr4borr/pl64gPGNvZGU+L2FkbWluPC9jb2RlPu+8ie+8mjwvcD4iCiAgICAgICAgICAgICI8
Y29kZT5zYi11c2VyIGxvZ2luLXVybDwvY29kZT4iCiAgICAgICAgICAgICI8L2Rpdj48L2JvZHk+
PC9odG1sPiIKICAgICAgICApLmVuY29kZSgidXRmLTgiKQogICAgICAgIHNlbGYuX3NlbmRfYnl0
ZXMoNDAzLCBodG1sLCAidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKCiAgICBkZWYgX2F1dGhl
bnRpY2F0ZV9zdWJzY3JpcHRpb24oc2VsZiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0b2tl
bjogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVD
VCAqIEZST00gdXNlcnMgV0hFUkUgdG9rZW49PyIsICh0b2tlbiwpKS5mZXRjaG9uZSgpCiAgICAg
ICAgaWYgcm93IGlzIE5vbmUgb3Igbm90IHJvd1siZW5hYmxlZCJdOgogICAgICAgICAgICByYWlz
ZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi6K6i6ZiF5Luk54mM5peg5pWI5oiW55So5oi35bey5YGc
55So44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAgZGVmIF9qc29uX2JvZHkoc2VsZikgLT4g
ZGljdFtzdHIsIG9iamVjdF06CiAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkK
ICAgICAgICByYXdfbGVuZ3RoID0gc2VsZi5oZWFkZXJzLmdldCgiQ29udGVudC1MZW5ndGgiKQog
ICAgICAgIHRyeToKICAgICAgICAgICAgbGVuZ3RoID0gaW50KHJhd19sZW5ndGggb3IgIiIpCiAg
ICAgICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNDAwLCAi6K+35rGC6ZW/5bqm5peg5pWI44CCIikgZnJvbSBleGMKICAgICAgICBp
ZiBsZW5ndGggPCAwIG9yIGxlbmd0aCA+IHNlbGYubWF4X2JvZHlfYnl0ZXM6CiAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MTMsICLor7fmsYLlhoXlrrnov4flpKfjgIIiKQogICAg
ICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMoc2VsZi5yZmlsZS5yZWFkKGxl
bmd0aCkpCiAgICAgICAgZXhjZXB0IChqc29uLkpTT05EZWNvZGVFcnJvciwgVW5pY29kZURlY29k
ZUVycm9yKSBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJK
U09OIOWGheWuueaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2Uo
ZGF0YSwgZGljdCk6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJKU09O
IOmhtuWxguW/hemhu+aYr+WvueixoeOAgiIpCiAgICAgICAgcmV0dXJuIGRhdGEKCiAgICBkZWYg
X3JlcXVpcmVfd3JpdGVfaGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAgIGlmIHNlbGYuaGVh
ZGVycy5nZXQoIlgtU0ItQWRtaW4iKSAhPSAiMSI6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDMsICLnvLrlsJHnrqHnkIbmk43kvZznoa7orqTmoIflpLTjgIIiKQogICAgICAg
IGlmIG5vdCBzZWxmLmhlYWRlcnMuZ2V0KCJDb250ZW50LVR5cGUiLCAiIikubG93ZXIoKS5zdGFy
dHN3aXRoKCJhcHBsaWNhdGlvbi9qc29uIik6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MTUsICLor7fmsYLlhoXlrrnlv4XpobvmmK8gSlNPTuOAgiIpCgogICAgQGNvbnRleHRs
aWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5fY29ubmVjdGlvbihzZWxmKToKICAgICAg
ICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2lu
Zyhjb25uZWN0KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICB5aWVsZCBjb25uLCBzZWxmLl9h
dXRob3JpemVfYWRtaW4oY29ubikKCiAgICBAY29udGV4dGxpYi5jb250ZXh0bWFuYWdlcgogICAg
ZGVmIF9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKHNlbGYpOgogICAgICAgIHdpdGggY29udGV4
dGxpYi5jbG9zaW5nKGNvbm5lY3RfcmVhZG9ubHkoKSkgYXMgY29ubjoKICAgICAgICAgICAgeWll
bGQgY29ubiwgc2VsZi5fYXV0aG9yaXplX2FkbWluKGNvbm4pCgogICAgQHN0YXRpY21ldGhvZAog
ICAgZGVmIF9xdWlldF9jYWxsKGZ1bmN0aW9uLCBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFy
Z3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSwgKmV4dHJhOiBvYmplY3QpIC0+IE5vbmU6CiAgICAgICAg
d2l0aCBjb250ZXh0bGliLnJlZGlyZWN0X3N0ZG91dChpby5TdHJpbmdJTygpKToKICAgICAgICAg
ICAgZnVuY3Rpb24oY29ubiwgYXJncywgKmV4dHJhKQoKICAgIEBzdGF0aWNtZXRob2QKICAgIGRl
ZiBfd2ViX3VzZXIoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB1c2VybmFtZTogc3RyKSAtPiBz
cWxpdGUzLlJvdzoKICAgICAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKHVzZXJuYW1l
KToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIueUqOaIt+WQjeagvOW8
j+aXoOaViOOAgiIpCiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVz
ZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKQogICAgICAgIGlm
IHJvdyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi55So
5oi35LiN5a2Y5Zyo44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAgZGVmIF9kaXNwYXRjaChz
ZWxmKSAtPiBOb25lOgogICAgICAgIHRva2VuLCByZXNvdXJjZSA9IHNlbGYuX3JvdXRlKCkKICAg
ICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlIGluIHsiY2xhc2gtY2Ft
cHVzLWZyZWUiLCAicHJveGllcyJ9OgogICAgICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgog
ICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgpKSBhcyBjb25u
OgogICAgICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRp
b24oY29ubiwgdG9rZW4pCiAgICAgICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25uLCBy
ZW5kZXI9VHJ1ZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgcm93
ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIGlkPT8iLCAocm93WyJp
ZCJdLCkpLmZldGNob25lKCkKICAgICAgICAgICAgICAgICAgICBldmVyeW9uZSA9IGFsbF91c2Vy
cyhjb25uKQogICAgICAgICAgICAgICAgICAgIG1vbnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhs
eV9xdW90YShjb25uKQogICAgICAgICAgICAgICAgICAgIHRhcmdldCA9IFVTRVJTX0RJUiAvIHRv
a2VuIC8gcmVzb3VyY2UKICAgICAgICAgICAgICAgICAgICBpZiBub3QgdGFyZ2V0LmlzX2ZpbGUo
KToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIuiu
oumYheaWh+S7tuS4jeWtmOWcqO+8jOivt+i/kOihjCBzYi11c2VyIHJlbmRlcuOAgiIpCiAgICAg
ICAgICAgICAgICAgICAgaGVhZGVycyA9IHsKICAgICAgICAgICAgICAgICAgICAgICAgIlN1YnNj
cmlwdGlvbi1Vc2VyaW5mbyI6IHN1YnNjcmlwdGlvbl91c2VyaW5mb19oZWFkZXIoCiAgICAgICAg
ICAgICAgICAgICAgICAgICAgICByb3csIGV2ZXJ5b25lLCBtb250aGx5X3F1b3RhCiAgICAgICAg
ICAgICAgICAgICAgICAgICksCiAgICAgICAgICAgICAgICAgICAgICAgICJQcm9maWxlLVVwZGF0
ZS1JbnRlcnZhbCI6ICIxIiwKICAgICAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICAg
ICAgaWYgcmVzb3VyY2UgPT0gImNsYXNoLWNhbXB1cy1mcmVlIjoKICAgICAgICAgICAgICAgICAg
ICAgICAgaGVhZGVyc1siQ29udGVudC1EaXNwb3NpdGlvbiJdID0gc3Vic2NyaXB0aW9uX2NvbnRl
bnRfZGlzcG9zaXRpb24ocm93KQogICAgICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMo
CiAgICAgICAgICAgICAgICAgICAgICAgIDIwMCwKICAgICAgICAgICAgICAgICAgICAgICAgdGFy
Z2V0LnJlYWRfYnl0ZXMoKSwKICAgICAgICAgICAgICAgICAgICAgICAgInRleHQveWFtbDsgY2hh
cnNldD11dGYtOCIsCiAgICAgICAgICAgICAgICAgICAgICAgIGhlYWRlcnMsCiAgICAgICAgICAg
ICAgICAgICAgKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09
ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAiZGlyZWN0LXJ1bGVzIjoKICAgICAgICAgICAgd2l0aCBj
b250ZXh0bGliLmNsb3NpbmcoY29ubmVjdF9yZWFkb25seSgpKSBhcyBjb25uOgogICAgICAgICAg
ICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlwdGlvbihjb25uLCB0b2tlbikK
ICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJlbmRlcl91c2VyX2RpcmVjdF9ydWxlc195YW1s
KGNvbm4sIHJvdykuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMo
MjAwLCB5YW1sX2JvZHksICJ0ZXh0L3lhbWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAgICBy
ZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAi
YWRtaW5fbG9naW4iOgogICAgICAgICAgICBhc3NlcnQgdG9rZW4gaXMgbm90IE5vbmUKICAgICAg
ICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHdpdGggY29udGV4dGxp
Yi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgICAgICBzZXNzaW9u
X2lkID0gY29uc3VtZV9hZG1pbl9sb2dpbl90b2tlbihjb25uLCB0b2tlbikKICAgICAgICAgICAg
aWYgbm90IHNlc3Npb25faWQ6CiAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2xvZ2luX3JlcXVp
cmVkX3BhZ2UoIuivpeS4gOasoeaAp+eZu+W9lemTvuaOpeW3sui/h+acn+aIluW3suiiq+S9v+eU
qO+8jOivt+mHjeaWsOeUn+aIkOOAgiIpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
ICAgY29va2llX3ZhbCA9ICgKICAgICAgICAgICAgICAgIGYie0FETUlOX1NFU1NJT05fQ09PS0lF
fT17c2Vzc2lvbl9pZH07IFBhdGg9L2FkbWluOyAiCiAgICAgICAgICAgICAgICBmIkh0dHBPbmx5
OyBTYW1lU2l0ZT1MYXg7IE1heC1BZ2U9e0FETUlOX1NFU1NJT05fVFRMX1NFQ09ORFN9IgogICAg
ICAgICAgICApCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoCiAgICAgICAgICAgICAgICAz
MDIsCiAgICAgICAgICAgICAgICBiIiIsCiAgICAgICAgICAgICAgICAidGV4dC9wbGFpbjsgY2hh
cnNldD11dGYtOCIsCiAgICAgICAgICAgICAgICB7IkxvY2F0aW9uIjogIi9hZG1pbiIsICJTZXQt
Q29va2llIjogY29va2llX3ZhbH0sCiAgICAgICAgICAgICkKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvbG9nb3V0IiBhbmQgc2VsZi5jb21tYW5kID09ICJQ
T1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAg
ICAgc2lkID0gc2VsZi5fc2Vzc2lvbl9jb29raWUoKQogICAgICAgICAgICB3aXRoIHByb2Nlc3Nf
bG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgp
KSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHJldm9rZV9hZG1pbl9zZXNzaW9uKGNvbm4s
IHNpZCkKICAgICAgICAgICAgY2xlYXJfY29va2llID0gZiJ7QURNSU5fU0VTU0lPTl9DT09LSUV9
PTsgUGF0aD0vYWRtaW47IEh0dHBPbmx5OyBTYW1lU2l0ZT1MYXg7IE1heC1BZ2U9MCIKICAgICAg
ICAgICAgYm9keSA9IGpzb24uZHVtcHMoeyJvayI6IFRydWV9LCBlbnN1cmVfYXNjaWk9RmFsc2Us
IHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNlbGYu
X3NlbmRfYnl0ZXMoMjAwLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hhcnNldD11dGYtOCIs
IHsiU2V0LUNvb2tpZSI6IGNsZWFyX2Nvb2tpZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAg
ICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJyZWRpcmVjdF9hZG1p
biI6CiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMzAyLCBiIiIsICJ0ZXh0L3BsYWluOyBj
aGFyc2V0PXV0Zi04IiwgeyJMb2NhdGlvbiI6ICIvYWRtaW4ifSkKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInBhZ2Ui
OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5l
Y3Rpb24oKToKICAgICAgICAgICAgICAgICAgICBpZiBub3QgQURNSU5fUEFHRV9QQVRILmlzX2Zp
bGUoKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDUwMywg
IueuoeeQhuWRmOmhtemdouWwmuacquWuieijheOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9ieXRlcygyMDAsIEFETUlOX1BBR0VfUEFUSC5yZWFkX2J5dGVzKCksICJ0ZXh0L2h0
bWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAgICBleGNlcHQgV2ViUmVxdWVzdEVycm9yIGFz
IGV4YzoKICAgICAgICAgICAgICAgIGlmIGV4Yy5zdGF0dXMgPT0gNDAzOgogICAgICAgICAgICAg
ICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVxdWlyZWRfcGFnZShzdHIoZXhjKSkKICAgICAgICAg
ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgIHJldHVy
bgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3N5c3RlbSIgYW5kIHNlbGYuY29tbWFuZCA9
PSAiR0VUIjoKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9u
KCk6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gd2ViX3N5c3RlbV9wYXlsb2FkKCkKICAgICAg
ICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvaGlzdG9yeSIgYW5kIHNlbGYuY29tbWFuZCA9PSAi
R0VUIjoKICAgICAgICAgICAgcGFyYW1zID0gdXJsbGliLnBhcnNlLnBhcnNlX3FzKAogICAgICAg
ICAgICAgICAgdXJsbGliLnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucXVlcnksIGtlZXBfYmxh
bmtfdmFsdWVzPVRydWUKICAgICAgICAgICAgKQogICAgICAgICAgICByYXdfZGF5cyA9IHBhcmFt
cy5nZXQoImRheXMiLCBbIjMwIl0pWzBdLnN0cmlwKCkKICAgICAgICAgICAgaWYgbm90IHJhd19k
YXlzOgogICAgICAgICAgICAgICAgZGF5cyA9IDMwCiAgICAgICAgICAgIGVsaWYgcmF3X2RheXMu
aXNkaWdpdCgpOgogICAgICAgICAgICAgICAgZGF5cyA9IGludChyYXdfZGF5cykKICAgICAgICAg
ICAgZWxzZToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcigKICAgICAgICAg
ICAgICAgICAgICA0MDAsIGYiZGF5cyDlv4XpobvmmK8gMSDliLAge0RBSUxZX1VTQUdFX1JFVEVO
VElPTl9EQVlTfSDkuYvpl7TnmoTmlbTmlbDjgIIiCiAgICAgICAgICAgICAgICApCiAgICAgICAg
ICAgIHVzZXJuYW1lID0gcGFyYW1zLmdldCgidXNlcm5hbWUiLCBbIiJdKVswXQogICAgICAgICAg
ICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWlu
KToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSB3ZWJfaGlzdG9yeV9wYXlsb2FkKGNvbm4sIGRh
eXM9ZGF5cywgdXNlcm5hbWU9dXNlcm5hbWUpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigy
MDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAi
YXBpL2RpcmVjdC1ydWxlcy9jaGVjayIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAg
ICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICBkb21haW5zID0gZGF0
YS5nZXQoImRvbWFpbnMiKQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShkb21haW5zLCBs
aXN0KToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJkb21haW5z
IOW/hemhu+aYr+Wtl+espuS4suWIl+ihqOOAgiIpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fcmVhZG9ubHlfY29ubmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IGNoZWNr
X2RpcmVjdF9kb21haW5zKGRvbWFpbnMpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAs
IHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBp
L2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAgd2l0
aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAg
ICAgICAgICAgICAgICBwYXlsb2FkID0gZGlyZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm4pCiAg
ICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVy
bgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYuY29t
bWFuZCA9PSAiUFVUIjoKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAg
ICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgog
ICAgICAgICAgICAgICAgcGF5bG9hZCA9IHNhdmVfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uLCBk
YXRhKQogICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAg
ICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAg
ICAgIGlmIHJlc291cmNlID09ICJhcGkvdXNlcnMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6
CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBhZG1p
bik6CiAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB3ZWJfdXNlcnNfcGF5bG9h
ZChjb25uLCBhZG1pbikpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9
PSAiYXBpL3VzZXJzIiBhbmQgc2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAgZGF0
YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHVzZXJuYW1lID0gZGF0YS5nZXQoInVz
ZXJuYW1lIikKICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgicXVvdGFfZ2IiKQogICAg
ICAgICAgICBpZiBub3QgaXNpbnN0YW5jZSh1c2VybmFtZSwgc3RyKSBvciBub3QgVVNFUk5BTUVf
UkUuZnVsbG1hdGNoKHVzZXJuYW1lKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDAsICLnlKjmiLflkI3lj6rog73ljIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvliJLn
ur/lkozov57lrZfnrKbvvIzplb/luqYgMS0zMuOAgiIpCiAgICAgICAgICAgIGlmIGlzaW5zdGFu
Y2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQs
IGZsb2F0KSk6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB
6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAg
bm90ZSA9IHBhcnNlX25vdGUoZGF0YS5nZXQoIm5vdGUiLCAiIikpIGlmICJub3RlIiBpbiBkYXRh
IGVsc2UgIiIKICAgICAgICAgICAgZXhwaXJlc19hdCA9IHBhcnNlX2V4cGlyZXNfYXQoZGF0YS5n
ZXQoImV4cGlyZXNfYXQiLCAiIikpIGlmICJleHBpcmVzX2F0IiBpbiBkYXRhIGVsc2UgIiIKICAg
ICAgICAgICAgc3ViX21vZGUgPSBwYXJzZV9zdWJfbW9kZShkYXRhLmdldCgic3ViX21vZGUiLCAi
Y2FtcHVzIikpIGlmICJzdWJfbW9kZSIgaW4gZGF0YSBlbHNlICJjYW1wdXMiCiAgICAgICAgICAg
IHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAg
ICAgICAgICAgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgMSBGUk9NIHVzZXJzIFdIRVJFIHVzZXJu
YW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKToKICAgICAgICAgICAgICAgICAgICByYWlz
ZSBXZWJSZXF1ZXN0RXJyb3IoNDA5LCAi55So5oi35bey5a2Y5Zyo44CCIikKICAgICAgICAgICAg
ICAgIHNlbGYuX3F1aWV0X2NhbGwoCiAgICAgICAgICAgICAgICAgICAgY21kX2FkZCwKICAgICAg
ICAgICAgICAgICAgICBjb25uLAogICAgICAgICAgICAgICAgICAgIGFyZ3BhcnNlLk5hbWVzcGFj
ZSgKICAgICAgICAgICAgICAgICAgICAgICAgdXNlcm5hbWU9dXNlcm5hbWUsCiAgICAgICAgICAg
ICAgICAgICAgICAgIHF1b3RhX2diPXN0cihxdW90YV9nYiksCiAgICAgICAgICAgICAgICAgICAg
ICAgIG5vdGU9bm90ZSwKICAgICAgICAgICAgICAgICAgICAgICAgZXhwaXJlc19hdD1leHBpcmVz
X2F0LAogICAgICAgICAgICAgICAgICAgICAgICBzdWJfbW9kZT1zdWJfbW9kZSwKICAgICAgICAg
ICAgICAgICAgICApLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pz
b24oMjAxLCB7Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNv
dXJjZSA9PSAiYXBpL3NlcnZlci1xdW90YSIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgog
ICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgaGFzX3F1b3Rh
ID0gInF1b3RhX3RiIiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19yZXNldF9kYXkgPSAiYmlsbGlu
Z19yZXNldF9kYXkiIGluIGRhdGEKICAgICAgICAgICAgaGFzX2F1dG9fZGlzYWJsZSA9ICJhdXRv
X2Rpc2FibGVfb3Zlcl9xdW90YSIgaW4gZGF0YQogICAgICAgICAgICBpZiBub3QgKGhhc19xdW90
YSBvciBoYXNfcmVzZXRfZGF5IG9yIGhhc19hdXRvX2Rpc2FibGUpOgogICAgICAgICAgICAgICAg
cmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4quacieaViOea
hOacjeWKoeWZqOmFjemineaIlui0puWNleiuvue9ruWtl+auteOAgiIpCiAgICAgICAgICAgIHF1
b3RhX2J5dGVzOiBpbnQgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcXVvdGE6CiAg
ICAgICAgICAgICAgICBxdW90YV90YiA9IGRhdGEuZ2V0KCJxdW90YV90YiIpCiAgICAgICAgICAg
ICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX3RiLCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90
YV90YiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJl
cXVlc3RFcnJvcig0MDAsICLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzljZXk
vY3kuLogVELjgIIiKQogICAgICAgICAgICAgICAgcXVvdGFfYnl0ZXMgPSBwYXJzZV9zZXJ2ZXJf
cXVvdGFfdGIoc3RyKHF1b3RhX3RiKSkKICAgICAgICAgICAgcmVzZXRfZGF5OiBpbnQgfCBOb25l
ID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcmVzZXRfZGF5OgogICAgICAgICAgICAgICAgcmVz
ZXRfZGF5ID0gcGFyc2VfYmlsbGluZ19yZXNldF9kYXkoZGF0YS5nZXQoImJpbGxpbmdfcmVzZXRf
ZGF5IikpCiAgICAgICAgICAgIGF1dG9fZGlzYWJsZTogYm9vbCB8IE5vbmUgPSBOb25lCiAgICAg
ICAgICAgIGlmIGhhc19hdXRvX2Rpc2FibGU6CiAgICAgICAgICAgICAgICByYXdfYXV0byA9IGRh
dGEuZ2V0KCJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIpCiAgICAgICAgICAgICAgICBpZiBub3Qg
aXNpbnN0YW5jZShyYXdfYXV0bywgYm9vbCk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMCwgImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIOW/hemhu+aYr+W4g+Ww
lOWAvOOAgiIpCiAgICAgICAgICAgICAgICBhdXRvX2Rpc2FibGUgPSByYXdfYXV0bwogICAgICAg
ICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAg
ICAgICAgICAgICAgIGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAg
ICAgIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90YShjb25uLCBxdW90YV9ieXRlcykKICAgICAgICAg
ICAgICAgIGlmIHJlc2V0X2RheSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRf
YmlsbGluZ19yZXNldF9kYXkoY29ubiwgcmVzZXRfZGF5KQogICAgICAgICAgICAgICAgaWYgYXV0
b19kaXNhYmxlIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9hdXRvX2Rpc2Fi
bGVfb3Zlcl9xdW90YShjb25uLCBhdXRvX2Rpc2FibGUpCiAgICAgICAgICAgICAgICBpZiBhdXRv
X2Rpc2FibGUgaXMgVHJ1ZToKICAgICAgICAgICAgICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVt
b3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgICAgICAgICAg
ICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9ydW50
aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgICAg
ICAgICAgICAgIGVsaWYgcXVvdGFfYnl0ZXMgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAg
ICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgICAgICBlbGlmIHF1
b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3Jp
cHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVl
fSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBp
L3VzZXJzLyhbXi9dKykvcmVzZXQtY3JlZGVudGlhbHMiLCByZXNvdXJjZSkKICAgICAgICBpZiBt
YXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWly
ZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5x
dW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0
aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJf
dXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToK
ICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO95Zyo
572R6aG15Lit6YeN572u566h55CG5ZGY5Yet5o2u44CCIikKICAgICAgICAgICAgICAgIGNvbGxl
Y3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAg
ICAgICAgICAgIG5ld190b2tlbiA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgICAgICAgICAg
ICAgbmV3X3Bhc3N3b3JkID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICAgICAgICAgICAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgdG9rZW49
PywgcGFzc3dvcmQ9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAg
ICAgIChuZXdfdG9rZW4sIG5ld19wYXNzd29yZCwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAg
ICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgICAgICAg
ICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgICAgICAgICAgdXBkYXRlZF9yb3cgPSBnZXRf
dXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIHN1YnNjcmlwdGlvbiA9IHVzZXJf
bGluayh1cGRhdGVkX3JvdykKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6
IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAic3Vic2NyaXB0aW9uIjogc3Vic2NyaXB0aW9u
fSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBp
L3VzZXJzLyhbXi9dKykvZGlyZWN0LXJ1bGVzIiwgcmVzb3VyY2UpCiAgICAgICAgaWYgbWF0Y2gg
YW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICB1c2VybmFtZSA9IHVybGxp
Yi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAgICBkYXRhID0gc2VsZi5f
anNvbl9ib2R5KCkKICAgICAgICAgICAgZ3JvdXBzID0gdmFsaWRhdGVfZGlyZWN0X3J1bGVfZ3Jv
dXBzX2lucHV0KGRhdGEuZ2V0KCJncm91cHMiKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1p
bl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBz
ZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBkaXJlY3RfcnVsZV9ncm91
cHM9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAgIChqc29u
LmR1bXBzKGdyb3Vwcywgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwgbm93X2lzbygpLCByb3dbImlk
Il0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAg
ICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAgc2VsZi5f
c2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAiZGlyZWN0
X3J1bGVfZ3JvdXBzIjogZ3JvdXBzfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNo
ID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvKHF1b3RhfHN0YXR1c3xwcm9maWxl
KSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBBVENI
IjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91
cCgxKSkKICAgICAgICAgICAgb3BlcmF0aW9uID0gbWF0Y2guZ3JvdXAoMikKICAgICAgICAgICAg
ZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29u
bmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5f
d2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiBvcGVyYXRpb24gPT0g
InF1b3RhIjoKICAgICAgICAgICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9n
YiIpCiAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Ig
bm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAg
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/hemh
u+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5f
cXVpZXRfY2FsbChjbWRfcXVvdGEsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFtZT11
c2VybmFtZSwgcXVvdGFfZ2I9c3RyKHF1b3RhX2diKSkpCiAgICAgICAgICAgICAgICBlbGlmIG9w
ZXJhdGlvbiA9PSAic3RhdHVzIjoKICAgICAgICAgICAgICAgICAgICBlbmFibGVkID0gZGF0YS5n
ZXQoImVuYWJsZWQiKQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVuYWJs
ZWQsIGJvb2wpOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAwLCAiZW5hYmxlZCDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAgICAg
IGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQwMywgIuS4jeiDveWcqOe9kemhteS4reWBnOeUqOeuoeeQhuWRmOOAgiIpCiAg
ICAgICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfdG9nZ2xlLCBjb25uLCBhcmdw
YXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9dXNlcm5hbWUpLCBlbmFibGVkKQogICAgICAgICAgICAg
ICAgZWxzZToKICAgICAgICAgICAgICAgICAgICB1cGRhdGVzOiBkaWN0W3N0ciwgb2JqZWN0XSA9
IHt9CiAgICAgICAgICAgICAgICAgICAgaWYgInF1b3RhX2diIiBpbiBkYXRhOgogICAgICAgICAg
ICAgICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAg
ICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3Rh
bmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAgICAg
ICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw
5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1si
cXVvdGFfYnl0ZXMiXSA9IHBhcnNlX3F1b3RhX2diKHN0cihxdW90YV9nYikpCiAgICAgICAgICAg
ICAgICAgICAgaWYgIm5vdGUiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0
ZXNbIm5vdGUiXSA9IHBhcnNlX25vdGUoZGF0YS5nZXQoIm5vdGUiKSkKICAgICAgICAgICAgICAg
ICAgICBpZiAiZXhwaXJlc19hdCIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgdXBk
YXRlc1siZXhwaXJlc19hdCJdID0gIiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgcGFyc2VfZXhw
aXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19hdCIpKQogICAgICAgICAgICAgICAgICAgIGlmICJz
dWJfbW9kZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sic3ViX21v
ZGUiXSA9IHBhcnNlX3N1Yl9tb2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIpKQogICAgICAgICAgICAg
ICAgICAgIGlmIG5vdCB1cGRhdGVzOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJS
ZXF1ZXN0RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b5LiA5Liq6KaB5L+u5pS555qE55So5oi3
5bGe5oCn44CCIikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRl
cj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgdXBkYXRl
c1sidXBkYXRlZF9hdCJdID0gbm93X2lzbygpCiAgICAgICAgICAgICAgICAgICAgYXNzaWdubWVu
dHMgPSAiLCAiLmpvaW4oZiJ7Y29sfT0/IiBmb3IgY29sIGluIHVwZGF0ZXMpCiAgICAgICAgICAg
ICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICAgICBmIlVQREFURSB1
c2VycyBTRVQge2Fzc2lnbm1lbnRzfSBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAgICAg
ICAgKCp1cGRhdGVzLnZhbHVlcygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgICAgICkK
ICAgICAgICAgICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICAgICAgdXBk
YXRlZCA9IGdldF91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgICAgIHJlY292
ZXJlZCA9IG1heWJlX3JlY292ZXJfdXNlcihjb25uLCB1cGRhdGVkKQogICAgICAgICAgICAgICAg
ICAgIGlmIHJlY292ZXJlZDoKICAgICAgICAgICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShj
b25uKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAgIHBv
bGljeV9jaGFuZ2VkLCByZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4p
CiAgICAgICAgICAgICAgICAgICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICAg
ICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRf
cG9ydHMgb3IgTm9uZSkKICAgICAgICAgICAgICAgICAgICAgICAgZWxpZiBhbnkoayBpbiB1cGRh
dGVzIGZvciBrIGluICgicXVvdGFfYnl0ZXMiLCAiZXhwaXJlc19hdCIsICJzdWJfbW9kZSIpKToK
ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAg
ICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAg
cmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKyki
LCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJERUxFVEUi
OgogICAgICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAgICAgICB1
c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAg
ICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAg
ICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAg
ICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJl
cXVlc3RFcnJvcig0MDMsICLkuI3og73liKDpmaTlvZPliY3nrqHnkIblkZjjgIIiKQogICAgICAg
ICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfZGVsZXRlLCBjb25uLCBhcmdwYXJzZS5OYW1l
c3BhY2UodXNlcm5hbWU9dXNlcm5hbWUsIHllcz1UcnVlKSkKICAgICAgICAgICAgc2VsZi5fc2Vu
ZF9qc29uKDIwMCwgeyJvayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgcmFp
c2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWcqOOAgiIpCgog
ICAgZGVmIF9oYW5kbGUoc2VsZikgLT4gTm9uZToKICAgICAgICBfcmVsb2FkX2xvY2FsLmRlZmVy
ID0gVHJ1ZQogICAgICAgIF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IEZhbHNlCiAgICAgICAgdHJ5
OgogICAgICAgICAgICBzZWxmLl9kaXNwYXRjaCgpCiAgICAgICAgZXhjZXB0IFdlYlJlcXVlc3RF
cnJvciBhcyBleGM6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKGV4Yy5zdGF0dXMsIHN0cihleGMp
KQogICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBzZWxmLl9l
cnJvcig0MDAsIHN0cihleGMpKQogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwgc3FsaXRlMy5FcnJv
ciwgc3VicHJvY2Vzcy5TdWJwcm9jZXNzRXJyb3IpOgogICAgICAgICAgICBzZWxmLl9lcnJvcig1
MDAsICLmnI3liqHlmajlpITnkIbor7fmsYLlpLHotKXjgILor7fmn6XnnIsgc2ItdXNlci13ZWIg
5pyN5Yqh5pel5b+X44CCIikKICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICBwZW5kaW5nID0g
Ym9vbChnZXRhdHRyKF9yZWxvYWRfbG9jYWwsICJwZW5kaW5nIiwgRmFsc2UpKQogICAgICAgICAg
ICBfcmVsb2FkX2xvY2FsLmRlZmVyID0gRmFsc2UKICAgICAgICAgICAgX3JlbG9hZF9sb2NhbC5w
ZW5kaW5nID0gRmFsc2UKICAgICAgICAgICAgaWYgcGVuZGluZzoKICAgICAgICAgICAgICAgIHNj
aGVkdWxlX2RlZmVycmVkX3NpbmdfYm94X3JlbG9hZCgpCgogICAgZG9fR0VUID0gX2hhbmRsZQog
ICAgZG9fUE9TVCA9IF9oYW5kbGUKICAgIGRvX1BVVCA9IF9oYW5kbGUKICAgIGRvX1BBVENIID0g
X2hhbmRsZQogICAgZG9fREVMRVRFID0gX2hhbmRsZQoKCmRlZiBjcmVhdGVfd2ViX3NlcnZlcihw
b3J0OiBpbnQgPSBXRUJfUE9SVCwgaG9zdDogc3RyID0gV0VCX0hPU1QpIC0+IFNiVXNlcldlYlNl
cnZlcjoKICAgIHJldHVybiBTYlVzZXJXZWJTZXJ2ZXIoKGhvc3QsIHBvcnQpLCBBZG1pbldlYkhh
bmRsZXIpCgoKZGVmIGNtZF93ZWIoYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgog
ICAgaWYgbm90IDEgPD0gYXJncy5wb3J0IDw9IDY1NTM1OgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi572R6aG15pyN5Yqh56uv5Y+j5b+F6aG75ZyoIDEtNjU1MzUg5LmL6Ze044CCIikKICAg
IGlmIG5vdCBBRE1JTl9QQUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcihmIueuoeeQhuWRmOmhtemdouaWh+S7tuS4jeWtmOWcqO+8mntBRE1JTl9QQUdFX1BBVEh9
IikKICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSk6CiAgICAgICAgcGFzcwog
ICAgc2VydmVyID0gY3JlYXRlX3dlYl9zZXJ2ZXIoYXJncy5wb3J0KQogICAgcHJpbnQoZiLnrqHn
kIblkZjnvZHpobXmnI3liqHmraPlnKjnm5HlkKwge1dFQl9IT1NUfTp7YXJncy5wb3J0fSIsIGZs
dXNoPVRydWUpCiAgICB0cnk6CiAgICAgICAgc2VydmVyLnNlcnZlX2ZvcmV2ZXIocG9sbF9pbnRl
cnZhbD0wLjUpCiAgICBleGNlcHQgS2V5Ym9hcmRJbnRlcnJ1cHQ6CiAgICAgICAgcGFzcwogICAg
ZmluYWxseToKICAgICAgICBzZXJ2ZXIuc2VydmVyX2Nsb3NlKCkKCgpkZWYgYnVpbGRfcGFyc2Vy
KCkgLT4gYXJncGFyc2UuQXJndW1lbnRQYXJzZXI6CiAgICBwYXJzZXIgPSBhcmdwYXJzZS5Bcmd1
bWVudFBhcnNlcihwcm9nPSJzYi11c2VyIiwgZGVzY3JpcHRpb249InNpbmctYm94IEh5c3Rlcmlh
Mi9UVUlDIOWkmueUqOaIt+S4jua1gemHj+euoeeQhiIpCiAgICBzdWIgPSBwYXJzZXIuYWRkX3N1
YnBhcnNlcnMoZGVzdD0iY29tbWFuZCIsIHJlcXVpcmVkPVRydWUpCiAgICBzdWIuYWRkX3BhcnNl
cigiaW5pdCIsIGhlbHA9IuWIneWni+WMluaVsOaNruW6k+S4juiuoeaVsOinhOWImSIpCiAgICBh
ZGQgPSBzdWIuYWRkX3BhcnNlcigiYWRkIiwgaGVscD0i5Yib5bu655So5oi377yb56ys5LiA5Liq
55So5oi36Ieq5Yqo5oiQ5Li6566h55CG5ZGYIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInVzZXJu
YW1lIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInF1b3RhX2diIiwgaGVscD0i5rWB6YeP6aKd5bqm
77yM5Y2V5L2NIEdC77ybMCDooajnpLrkuI3pmZDph48iKQogICAgc3ViLmFkZF9wYXJzZXIoImxp
c3QiLCBoZWxwPSLliJflh7rlhajpg6jnlKjmiLflkozmgLvmtYHph48iKQogICAgc2hvdyA9IHN1
Yi5hZGRfcGFyc2VyKCJzaG93IiwgaGVscD0i5p+l55yL55So5oi344CB5a+G56CB5ZKM6K6i6ZiF
IFVSTCIpCiAgICBzaG93LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgcXVvdGEgPSBzdWIu
YWRkX3BhcnNlcigicXVvdGEiLCBoZWxwPSLkv67mlLnnlKjmiLfmtYHph4/pop3luqYiKQogICAg
cXVvdGEuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQoInF1
b3RhX2diIikKICAgIHJlc2V0ID0gc3ViLmFkZF9wYXJzZXIoInJlc2V0IiwgaGVscD0i5riF6Zu2
55So5oi357Sv6K6h5rWB6YePIikKICAgIHJlc2V0LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQog
ICAgZW5hYmxlID0gc3ViLmFkZF9wYXJzZXIoImVuYWJsZSIsIGhlbHA9IuWQr+eUqOeUqOaItyIp
CiAgICBlbmFibGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkaXNhYmxlID0gc3ViLmFk
ZF9wYXJzZXIoImRpc2FibGUiLCBoZWxwPSLlgZznlKjnlKjmiLciKQogICAgZGlzYWJsZS5hZGRf
YXJndW1lbnQoInVzZXJuYW1lIikKICAgIGRlbGV0ZSA9IHN1Yi5hZGRfcGFyc2VyKCJkZWxldGUi
LCBoZWxwPSLliKDpmaTnlKjmiLciKQogICAgZGVsZXRlLmFkZF9hcmd1bWVudCgidXNlcm5hbWUi
KQogICAgZGVsZXRlLmFkZF9hcmd1bWVudCgiLS15ZXMiLCBhY3Rpb249InN0b3JlX3RydWUiKQog
ICAgcm90YXRlX3Rva2VuID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS10b2tlbiIsIGhlbHA9Iui9
ruaNouiuoumYhSBVUkwiKQogICAgcm90YXRlX3Rva2VuLmFkZF9hcmd1bWVudCgidXNlcm5hbWUi
KQogICAgcm90YXRlX3Bhc3N3b3JkID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS1wYXNzd29yZCIs
IGhlbHA9Iui9ruaNoiBIeXN0ZXJpYTIvVFVJQyDlr4bnoIEiKQogICAgcm90YXRlX3Bhc3N3b3Jk
LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgc3ViLmFkZF9wYXJzZXIoImNvbGxlY3QiLCBo
ZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoImNsZWFudXAiLCBoZWxw
PWFyZ3BhcnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoInJlbmRlciIsIGhlbHA9IumH
jeW7uuWFqOmDqOeUqOaIt+mFjee9riIpCiAgICBzdWIuYWRkX3BhcnNlcigibG9naW4tdXJsIiwg
aGVscD0i55Sf5oiQIDUg5YiG6ZKf5pyJ5pWI55qE5LiA5qyh5oCn566h55CG5ZGY572R6aG155m7
5b2V6ZO+5o6lIikKICAgIHdlYiA9IHN1Yi5hZGRfcGFyc2VyKCJ3ZWIiLCBoZWxwPSLov5DooYzk
u4XpmZDmnKzmnLrorr/pl67nmoTnrqHnkIblkZjnvZHpobXlkI7nq68iKQogICAgd2ViLmFkZF9h
cmd1bWVudCgiLS1wb3J0IiwgdHlwZT1pbnQsIGRlZmF1bHQ9V0VCX1BPUlQpCiAgICByZXR1cm4g
cGFyc2VyCgoKZGVmIG1haW4oKSAtPiBpbnQ6CiAgICBvcy51bWFzaygwbzA3NykKICAgIHBhcnNl
ciA9IGJ1aWxkX3BhcnNlcigpCiAgICBhcmdzID0gcGFyc2VyLnBhcnNlX2FyZ3MoKQogICAgdHJ5
OgogICAgICAgIGlmIGFyZ3MuY29tbWFuZCA9PSAid2ViIjoKICAgICAgICAgICAgY21kX3dlYihh
cmdzKQogICAgICAgICAgICByZXR1cm4gMAogICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAg
ICAgICAgICAgIHdpdGggY29ubmVjdCgpIGFzIGNvbm46CiAgICAgICAgICAgICAgICBoYW5kbGVy
cyA9IHsKICAgICAgICAgICAgICAgICAgICAiaW5pdCI6IGNtZF9pbml0LAogICAgICAgICAgICAg
ICAgICAgICJhZGQiOiBjbWRfYWRkLAogICAgICAgICAgICAgICAgICAgICJsaXN0IjogY21kX2xp
c3QsCiAgICAgICAgICAgICAgICAgICAgInNob3ciOiBjbWRfc2hvdywKICAgICAgICAgICAgICAg
ICAgICAicXVvdGEiOiBjbWRfcXVvdGEsCiAgICAgICAgICAgICAgICAgICAgInJlc2V0IjogY21k
X3Jlc2V0LAogICAgICAgICAgICAgICAgICAgICJlbmFibGUiOiBsYW1iZGEgYywgYTogY21kX3Rv
Z2dsZShjLCBhLCBUcnVlKSwKICAgICAgICAgICAgICAgICAgICAiZGlzYWJsZSI6IGxhbWJkYSBj
LCBhOiBjbWRfdG9nZ2xlKGMsIGEsIEZhbHNlKSwKICAgICAgICAgICAgICAgICAgICAiZGVsZXRl
IjogY21kX2RlbGV0ZSwKICAgICAgICAgICAgICAgICAgICAicm90YXRlLXRva2VuIjogbGFtYmRh
IGMsIGE6IGNtZF9yb3RhdGUoYywgYSwgInRva2VuIiksCiAgICAgICAgICAgICAgICAgICAgInJv
dGF0ZS1wYXNzd29yZCI6IGxhbWJkYSBjLCBhOiBjbWRfcm90YXRlKGMsIGEsICJwYXNzd29yZCIp
LAogICAgICAgICAgICAgICAgICAgICJjb2xsZWN0IjogY21kX2NvbGxlY3QsCiAgICAgICAgICAg
ICAgICAgICAgImNsZWFudXAiOiBjbWRfY2xlYW51cCwKICAgICAgICAgICAgICAgICAgICAicmVu
ZGVyIjogY21kX3JlbmRlciwKICAgICAgICAgICAgICAgICAgICAibG9naW4tdXJsIjogY21kX2xv
Z2luX3VybCwKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGhhbmRsZXJzW2FyZ3Mu
Y29tbWFuZF0oY29ubiwgYXJncykKICAgICAgICByZXR1cm4gMAogICAgZXhjZXB0IChNYW5hZ2Vy
RXJyb3IsIE9TRXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vycm9y
KSBhcyBleGM6CiAgICAgICAgcHJpbnQoZiLplJnor6/vvJp7ZXhjfSIsIGZpbGU9c3lzLnN0ZGVy
cikKICAgICAgICByZXR1cm4gMQoKCmlmIF9fbmFtZV9fID09ICJfX21haW5fXyI6CiAgICByYWlz
ZSBTeXN0ZW1FeGl0KG1haW4oKSkK
SB_USER_MANAGER_B64
  python3 -c 'import base64, pathlib, sys; pathlib.Path(sys.argv[1]).write_bytes(base64.b64decode(sys.stdin.buffer.read()))' "${WORK_DIR}/admin-page.html" << 'SB_USER_ADMIN_PAGE_B64'
PCFkb2N0eXBlIGh0bWw+CjwhLS0gQmFzZWQgb24gU2tZRmx5MjIzMy9ORVUtY2FtcHVzLWZyZWUg
KEdOVSBHUEwgdjMuMCkuIE1vZGlmaWVkIGJ5IHhpbmctY2hlbjI5ICgyMDI2LTEyLTA2KSBmb3Ig
TkVVLWNhbXB1cy1pcHY2LWZyZWUtcGFuZWwgY29uc29sZSB1cGdyYWRlLiBMaWNlbnNlZCB1bmRl
ciBHTlUgR1BMIHYzLjAuIC0tPgo8aHRtbCBsYW5nPSJ6aC1DTiI+CjxoZWFkPgogIDxtZXRhIGNo
YXJzZXQ9InV0Zi04Ij4KICA8bWV0YSBuYW1lPSJ2aWV3cG9ydCIgY29udGVudD0id2lkdGg9ZGV2
aWNlLXdpZHRoLGluaXRpYWwtc2NhbGU9MSI+CiAgPG1ldGEgbmFtZT0icmVmZXJyZXIiIGNvbnRl
bnQ9Im5vLXJlZmVycmVyIj4KICA8dGl0bGU+5rWB6YeP566h55CG5o6n5Yi25Y+wPC90aXRsZT4K
ICA8c3R5bGU+CiAgICA6cm9vdCB7CiAgICAgIC0tYmc6ICNmNmY2ZjM7CiAgICAgIC0tc3VyZmFj
ZTogI2ZmZmZmZjsKICAgICAgLS1zdXJmYWNlLTI6ICNmMGYwZWM7CiAgICAgIC0tdGV4dDogIzE4
MTgxYjsKICAgICAgLS1tdXRlZDogIzcxNzE3YTsKICAgICAgLS1saW5lOiAjZTRlNGUwOwogICAg
ICAtLWluazogIzE4MTgxYjsKICAgICAgLS1pbmstZmc6ICNmZmZmZmY7CiAgICAgIC0tZ29vZDog
IzA1OTY2OTsKICAgICAgLS1nb29kLXNvZnQ6ICNlOGY4ZjE7CiAgICAgIC0td2FybjogI2MyNmQw
NjsKICAgICAgLS13YXJuLXNvZnQ6ICNmZWY0ZTY7CiAgICAgIC0tZGFuZ2VyOiAjZGMyNjI2Owog
ICAgICAtLWRhbmdlci1zb2Z0OiAjZmVlY2VjOwogICAgICAtLWFjY2VudDogIzBmNzY2ZTsKICAg
ICAgLS1hY2NlbnQtc29mdDogI2U2ZjRmMTsKICAgICAgLS1zaGFkb3ctc206IDAgMnB4IDEwcHgg
cmdiYSgwLDAsMCwuMDQpOwogICAgICAtLXNoYWRvdy1tZDogMCA4cHggMjRweCByZ2JhKDAsMCww
LC4wNik7CiAgICAgIC0tc2hhZG93LWxnOiAwIDI0cHggNjRweCByZ2JhKDAsMCwwLC4xOCk7CiAg
ICB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJdIHsKICAgICAgLS1iZzogIzExMTExMzsKICAgICAg
LS1zdXJmYWNlOiAjMTgxODFiOwogICAgICAtLXN1cmZhY2UtMjogIzIyMjIyNjsKICAgICAgLS10
ZXh0OiAjZjRmNGY1OwogICAgICAtLW11dGVkOiAjYTFhMWFhOwogICAgICAtLWxpbmU6ICMyYzJj
MzE7CiAgICAgIC0taW5rOiAjZjRmNGY1OwogICAgICAtLWluay1mZzogIzExMTExMzsKICAgICAg
LS1nb29kOiAjMzRkMzk5OwogICAgICAtLWdvb2Qtc29mdDogIzEwMmEyMTsKICAgICAgLS13YXJu
OiAjZmJiZjI0OwogICAgICAtLXdhcm4tc29mdDogIzJlMjIwZTsKICAgICAgLS1kYW5nZXI6ICNm
ODcxNzE7CiAgICAgIC0tZGFuZ2VyLXNvZnQ6ICMzMTE2MTg7CiAgICAgIC0tYWNjZW50OiAjMmRk
NGJmOwogICAgICAtLWFjY2VudC1zb2Z0OiAjMTIyZDJhOwogICAgICAtLXNoYWRvdy1zbTogMCAy
cHggMTBweCByZ2JhKDAsMCwwLC4yMik7CiAgICAgIC0tc2hhZG93LW1kOiAwIDEwcHggMjhweCBy
Z2JhKDAsMCwwLC4zMik7CiAgICAgIC0tc2hhZG93LWxnOiAwIDI0cHggNjRweCByZ2JhKDAsMCww
LC41NSk7CiAgICB9CiAgICAqIHsgYm94LXNpemluZzogYm9yZGVyLWJveDsgfQogICAgOjpzZWxl
Y3Rpb24geyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IGNvbG9yOiB2YXIoLS1hY2Nl
bnQpOyB9CiAgICBib2R5IHsKICAgICAgbWFyZ2luOiAwOwogICAgICBtaW4td2lkdGg6IDMyMHB4
OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1iZyk7CiAgICAgIGNvbG9yOiB2YXIoLS10ZXh0KTsK
ICAgICAgZm9udC1mYW1pbHk6IC1hcHBsZS1zeXN0ZW0sIEJsaW5rTWFjU3lzdGVtRm9udCwgIlNl
Z29lIFVJIiwgIlBpbmdGYW5nIFNDIiwgIk1pY3Jvc29mdCBZYUhlaSIsIHN5c3RlbS11aSwgc2Fu
cy1zZXJpZjsKICAgICAgZm9udC1zaXplOiAxNHB4OwogICAgICBsaW5lLWhlaWdodDogMS41Owog
ICAgICAtd2Via2l0LWZvbnQtc21vb3RoaW5nOiBhbnRpYWxpYXNlZDsKICAgIH0KICAgIGJ1dHRv
biwgaW5wdXQsIHNlbGVjdCB7IGZvbnQ6IGluaGVyaXQ7IH0KICAgIGJ1dHRvbiB7IGN1cnNvcjog
cG9pbnRlcjsgfQogICAgYnV0dG9uOmRpc2FibGVkIHsgb3BhY2l0eTogLjQ1OyBjdXJzb3I6IG5v
dC1hbGxvd2VkOyB9CiAgICAuc2hlbGwgeyBtYXgtd2lkdGg6IDExODBweDsgbWFyZ2luOiAwIGF1
dG87IHBhZGRpbmc6IDIwcHggMjRweCA1NnB4OyB9CgogICAgLyogVG9wYmFyICYgRmxvYXRpbmcg
UGlsbCBOYXYgKi8KICAgIC50b3BiYXIgewogICAgICBkaXNwbGF5OiBncmlkOwogICAgICBncmlk
LXRlbXBsYXRlLWNvbHVtbnM6IDFmciBhdXRvIDFmcjsKICAgICAgYWxpZ24taXRlbXM6IGNlbnRl
cjsKICAgICAgZ2FwOiAxNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAyMnB4OwogICAgfQogICAg
LmJyYW5kIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiAxMHB4OyBt
aW4td2lkdGg6IDA7IH0KICAgIC5icmFuZC1kb3QgewogICAgICB3aWR0aDogMTBweDsgaGVpZ2h0
OiAxMHB4OyBib3JkZXItcmFkaXVzOiA1MCU7IGZsZXg6IDAgMCBhdXRvOwogICAgICBiYWNrZ3Jv
dW5kOiB2YXIoLS1nb29kKTsgYm94LXNoYWRvdzogMCAwIDAgNHB4IHZhcigtLWdvb2Qtc29mdCk7
CiAgICB9CiAgICAuYnJhbmQtZG90LmVycm9yIHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyKTsg
Ym94LXNoYWRvdzogMCAwIDAgNHB4IHZhcigtLWRhbmdlci1zb2Z0KTsgfQogICAgLmJyYW5kLXRp
dGxlIHsgZm9udC13ZWlnaHQ6IDcwMDsgZm9udC1zaXplOiAxNnB4OyBsZXR0ZXItc3BhY2luZzog
LTAuMDJlbTsgbGluZS1oZWlnaHQ6IDEuMjsgfQogICAgLmJyYW5kLXN1YiB7IGZvbnQtc2l6ZTog
MTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgd2hpdGUtc3BhY2U6IG5vd3JhcDsgb3ZlcmZsb3c6
IGhpZGRlbjsgdGV4dC1vdmVyZmxvdzogZWxsaXBzaXM7IH0KICAgIC5waWxsLW5hdiB7CiAgICAg
IGRpc3BsYXk6IGlubGluZS1mbGV4OyBwYWRkaW5nOiA0cHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7
CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIo
LS1saW5lKTsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgIH0KICAgIC5w
aWxsLXRhYiB7CiAgICAgIGJvcmRlcjogMDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9y
OiB2YXIoLS1tdXRlZCk7CiAgICAgIHBhZGRpbmc6IDdweCAxNnB4OyBib3JkZXItcmFkaXVzOiA5
OXB4OyBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246
IGJhY2tncm91bmQgLjE1cywgY29sb3IgLjE1czsgd2hpdGUtc3BhY2U6IG5vd3JhcDsKICAgIH0K
ICAgIC5waWxsLXRhYjpob3Zlcjpub3QoLmFjdGl2ZSkgeyBjb2xvcjogdmFyKC0tdGV4dCk7IH0K
ICAgIC5waWxsLXRhYi5hY3RpdmUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFy
KC0taW5rLWZnKTsgfQogICAgLnRvcC1yaWdodCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1z
OiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogZmxleC1lbmQ7IGdhcDogOHB4OyB9CgogICAgLyog
QnV0dG9ucyAmIElucHV0cyAqLwogICAgLmJ0biB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1mbGV4
OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IGNlbnRlcjsgZ2FwOiA2cHg7
CiAgICAgIGhlaWdodDogMzVweDsgcGFkZGluZzogMCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMHB4
OwogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0t
c3VyZmFjZSk7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBmb250
LXdlaWdodDogNTAwOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgICB0cmFuc2l0aW9uOiBiYWNr
Z3JvdW5kIC4xNXMsIGJvcmRlci1jb2xvciAuMTVzLCB0cmFuc2Zvcm0gLjEyczsKICAgIH0KICAg
IC5idG46aG92ZXI6bm90KDpkaXNhYmxlZCkgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIp
OyB9CiAgICAuYnRuOmFjdGl2ZTpub3QoOmRpc2FibGVkKSB7IHRyYW5zZm9ybTogdHJhbnNsYXRl
WSgxcHgpOyB9CiAgICAuYnRuLnByaW1hcnkgeyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xv
cjogdmFyKC0taW5rLWZnKTsgYm9yZGVyLWNvbG9yOiB2YXIoLS1pbmspOyB9CiAgICAuYnRuLnBy
aW1hcnk6aG92ZXI6bm90KDpkaXNhYmxlZCkgeyBvcGFjaXR5OiAuOTsgYmFja2dyb3VuZDogdmFy
KC0taW5rKTsgfQogICAgLmJ0bi5kYW5nZXIgeyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgYm9yZGVy
LWNvbG9yOiB2YXIoLS1saW5lKTsgfQogICAgLmJ0bi5kYW5nZXI6aG92ZXI6bm90KDpkaXNhYmxl
ZCkgeyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IGJvcmRlci1jb2xvcjogdmFyKC0t
ZGFuZ2VyKTsgfQogICAgLmJ0bi5zbSB7IGhlaWdodDogMjlweDsgcGFkZGluZzogMCAxMHB4OyBm
b250LXNpemU6IDEycHg7IGJvcmRlci1yYWRpdXM6IDhweDsgfQogICAgLmJ0bi5saW5rLWJ0biB7
CiAgICAgIGhlaWdodDogYXV0bzsgcGFkZGluZzogMnB4IDhweDsgYm9yZGVyLXJhZGl1czogN3B4
OyBmb250LXNpemU6IDExcHg7CiAgICAgIGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBiYWNrZ3JvdW5k
OiB2YXIoLS1hY2NlbnQtc29mdCk7IGJvcmRlci1jb2xvcjogdHJhbnNwYXJlbnQ7CiAgICB9CiAg
ICAuYnRuLmxpbmstYnRuOmhvdmVyOm5vdCg6ZGlzYWJsZWQpIHsgZmlsdGVyOiBicmlnaHRuZXNz
KC45Nik7IGJhY2tncm91bmQ6IHZhcigtLWFjY2VudC1zb2Z0KTsgfQoKICAgIC5pbnB1dCB7CiAg
ICAgIHdpZHRoOiAxMDAlOyBoZWlnaHQ6IDM2cHg7IHBhZGRpbmc6IDAgMTFweDsgYm9yZGVyLXJh
ZGl1czogOXB4OwogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3Vu
ZDogdmFyKC0tYmcpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTNweDsg
b3V0bGluZTogbm9uZTsgdHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4xNXMsIGJveC1zaGFkb3cg
LjE1czsKICAgIH0KICAgIC5pbnB1dDpmb2N1cyB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50
KTsgYm94LXNoYWRvdzogMCAwIDAgM3B4IHZhcigtLWFjY2VudC1zb2Z0KTsgfQogICAgLmlucHV0
LXJvdyB7IGRpc3BsYXk6IGZsZXg7IGdhcDogOHB4OyBhbGlnbi1pdGVtczogY2VudGVyOyB9CiAg
ICAuaW5wdXQtcm93IC5pbnB1dCB7IGZsZXg6IDEgMSBhdXRvOyB9CgogICAgLyogQWxlcnRzICYg
QmFkZ2VzICovCiAgICAuZXJyb3ItcGFuZWwgewogICAgICBkaXNwbGF5OiBub25lOyBwYWRkaW5n
OiAxMXB4IDE1cHg7IG1hcmdpbi1ib3R0b206IDE2cHg7IGJvcmRlci1yYWRpdXM6IDEycHg7CiAg
ICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWRhbmdlcik7IGNvbG9yOiB2YXIoLS1kYW5nZXIp
OyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7CiAgICAgIGZvbnQtc2l6ZTogMTNweDsg
Zm9udC13ZWlnaHQ6IDUwMDsKICAgIH0KICAgIC5iYWRnZSB7CiAgICAgIGRpc3BsYXk6IGlubGlu
ZS1mbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDRweDsKICAgICAgcGFkZGluZzogM3B4
IDlweDsgYm9yZGVyLXJhZGl1czogOTlweDsgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDog
NjAwOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tbXV0
ZWQpOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgLmJhZGdlLmdvb2QgeyBiYWNrZ3Jv
dW5kOiB2YXIoLS1nb29kLXNvZnQpOyBjb2xvcjogdmFyKC0tZ29vZCk7IH0KICAgIC5iYWRnZS53
YXJuIHsgYmFja2dyb3VuZDogdmFyKC0td2Fybi1zb2Z0KTsgY29sb3I6IHZhcigtLXdhcm4pOyB9
CiAgICAuYmFkZ2UuZGFuZ2VyIHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyLXNvZnQpOyBjb2xv
cjogdmFyKC0tZGFuZ2VyKTsgfQogICAgLmJhZGdlLmFjY2VudCB7IGJhY2tncm91bmQ6IHZhcigt
LWFjY2VudC1zb2Z0KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5uZXQtYmFkZ2Ugewog
ICAgICBkaXNwbGF5OiBpbmxpbmUtZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsKICAgICAgcGFk
ZGluZzogM3B4IDlweDsgYm9yZGVyLXJhZGl1czogOTlweDsgZm9udC1zaXplOiAxMXB4OyBmb250
LXdlaWdodDogNjUwOwogICAgICBsZXR0ZXItc3BhY2luZzogMC4wMWVtOyB3aGl0ZS1zcGFjZTog
bm93cmFwOwogICAgfQogICAgLm5ldC12NiB7IGJhY2tncm91bmQ6ICNkY2ZjZTc7IGNvbG9yOiAj
MDQ3ODU3OyB9CiAgICAubmV0LXY0IHsgYmFja2dyb3VuZDogI2ZlZjNjNzsgY29sb3I6ICNiNDUz
MDk7IH0KICAgIC5uZXQtZHVhbCB7IGJhY2tncm91bmQ6ICNkYmVhZmU7IGNvbG9yOiAjMWQ0ZWQ4
OyB9CiAgICAubmV0LWlkbGUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjog
dmFyKC0tbXV0ZWQpOyBmb250LXdlaWdodDogNTAwOyB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJd
IC5uZXQtdjYgeyBiYWNrZ3JvdW5kOiAjMGYyZjIyOyBjb2xvcjogIzM0ZDM5OTsgfQogICAgW2Rh
dGEtdGhlbWU9ImRhcmsiXSAubmV0LXY0IHsgYmFja2dyb3VuZDogIzM2MjUwYjsgY29sb3I6ICNm
YmJmMjQ7IH0KICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0gLm5ldC1kdWFsIHsgYmFja2dyb3VuZDog
IzE3Mjg0YTsgY29sb3I6ICM2MGE1ZmE7IH0KCiAgICAvKiBWaWV3cyAqLwogICAgLnZpZXcgeyBk
aXNwbGF5OiBub25lOyB9CiAgICAudmlldy5hY3RpdmUgeyBkaXNwbGF5OiBibG9jazsgfQoKICAg
IC8qIDJ4MiBPdmVydmlldyBHcmlkICovCiAgICAub3ZlcnZpZXctZ3JpZCB7CiAgICAgIGRpc3Bs
YXk6IGdyaWQ7CiAgICAgIGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgw
LCAxZnIpKTsKICAgICAgZ3JpZC1hdXRvLXJvd3M6IDFmcjsKICAgICAgZ2FwOiAxNnB4OwogICAg
ICBtYXJnaW4tYm90dG9tOiAyNHB4OwogICAgfQogICAgLm92LWNhcmQgewogICAgICBiYWNrZ3Jv
dW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRl
ci1yYWRpdXM6IDE2cHg7CiAgICAgIHBhZGRpbmc6IDE4cHggMjBweDsgZGlzcGxheTogZmxleDsg
ZmxleC1kaXJlY3Rpb246IGNvbHVtbjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOwog
ICAgICBtaW4taGVpZ2h0OiAxODJweDsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAg
IH0KICAgIC52LWxhYmVsIHsKICAgICAgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0
ZWQpOwogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47
IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogOHB4OwogICAgfQogICAgLnYtYmlnIHsKICAgICAg
Zm9udC1zaXplOiAyOHB4OyBmb250LXdlaWdodDogNzAwOyBsZXR0ZXItc3BhY2luZzogLTAuMDNl
bTsKICAgICAgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgbWFyZ2luOiA0cHgg
MCA0cHg7IGxpbmUtaGVpZ2h0OiAxLjI7CiAgICB9CiAgICAudi1iaWcgLnYtdW5pdCB7IGZvbnQt
c2l6ZTogMTRweDsgZm9udC13ZWlnaHQ6IDUwMDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2lu
LWxlZnQ6IDRweDsgfQogICAgLnYtc3ViIHsgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0t
bXV0ZWQpOyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAudHJhY2sg
eyBoZWlnaHQ6IDdweDsgYm9yZGVyLXJhZGl1czogOTlweDsgYmFja2dyb3VuZDogdmFyKC0tc3Vy
ZmFjZS0yKTsgb3ZlcmZsb3c6IGhpZGRlbjsgbWFyZ2luOiAxMHB4IDAgOHB4OyB9CiAgICAuYmFy
IHsgaGVpZ2h0OiAxMDAlOyBib3JkZXItcmFkaXVzOiBpbmhlcml0OyBiYWNrZ3JvdW5kOiB2YXIo
LS1hY2NlbnQpOyB0cmFuc2l0aW9uOiB3aWR0aCAuMjVzIGVhc2U7IH0KICAgIC5iYXIud2FybiB7
IGJhY2tncm91bmQ6IHZhcigtLXdhcm4pOyB9CiAgICAuYmFyLmRhbmdlciB7IGJhY2tncm91bmQ6
IHZhcigtLWRhbmdlcik7IH0KCiAgICAvKiAzMC1kYXkgSGlzdG9yeSBDaGFydCAqLwogICAgLmhp
c3QtaGVhZC1yaWdodCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDog
NnB4OyBtaW4td2lkdGg6IDA7IH0KICAgIC5oaXN0LXNlbGVjdCB7CiAgICAgIGhlaWdodDogMjVw
eDsgbWF4LXdpZHRoOiAxNDhweDsgcGFkZGluZzogMCA3cHg7IGJvcmRlci1yYWRpdXM6IDdweDsK
ICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLWJn
KTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgICBmb250LXNpemU6IDExcHg7IG91dGxpbmU6IG5v
bmU7CiAgICB9CiAgICAuaGlzdC1zZWxlY3Q6Zm9jdXMgeyBib3JkZXItY29sb3I6IHZhcigtLWFj
Y2VudCk7IH0KICAgIC5oaXN0LXdyYXAgeyBwb3NpdGlvbjogcmVsYXRpdmU7IG1hcmdpbi10b3A6
IDZweDsgfQogICAgLmhpc3Qtc3ZnIHsgZGlzcGxheTogYmxvY2s7IHdpZHRoOiAxMDAlOyBoZWln
aHQ6IDExMnB4OyBvdmVyZmxvdzogdmlzaWJsZTsgfQogICAgLmhpc3QtYmFyIHsgZmlsbDogdmFy
KC0taW5rKTsgb3BhY2l0eTogLjcyOyB0cmFuc2l0aW9uOiBvcGFjaXR5IC4xMnMsIGZpbGwgLjEy
czsgfQogICAgLmhpc3QtYmFyLnplcm8geyBmaWxsOiB2YXIoLS1saW5lKTsgb3BhY2l0eTogLjg7
IH0KICAgIC5oaXN0LWJhci5hY3RpdmUgeyBmaWxsOiB2YXIoLS1hY2NlbnQpOyBvcGFjaXR5OiAx
OyB9CiAgICAuaGlzdC1oaXQgeyBmaWxsOiB0cmFuc3BhcmVudDsgY3Vyc29yOiBwb2ludGVyOyB9
CiAgICAuaGlzdC10b29sdGlwIHsKICAgICAgcG9zaXRpb246IGFic29sdXRlOyB0b3A6IDRweDsg
ei1pbmRleDogMTA7IHBvaW50ZXItZXZlbnRzOiBub25lOwogICAgICBwYWRkaW5nOiA3cHggMTBw
eDsgYm9yZGVyLXJhZGl1czogOXB4OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xv
cjogdmFyKC0taW5rLWZnKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9u
dC1zaXplOiAxMXB4OyBsaW5lLWhlaWdodDogMS40NTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRh
YnVsYXItbnVtczsKICAgICAgd2hpdGUtc3BhY2U6IG5vd3JhcDsgZGlzcGxheTogbm9uZTsKICAg
IH0KICAgIC5oaXN0LXRvb2x0aXAuc2hvdyB7IGRpc3BsYXk6IGJsb2NrOyB9CgogICAgLyogU2Vy
dmVyIE1vbnRobHkgUXVvdGEgRG9udXQgQ2FyZCAqLwogICAgLnF1b3RhLWJvZHkgewogICAgICBk
aXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDIycHg7IG1hcmdpbi10b3A6
IDEwcHg7IGZsZXg6IDEgMSBhdXRvOwogICAgfQogICAgLmRvbnV0LXdyYXAgewogICAgICBwb3Np
dGlvbjogcmVsYXRpdmU7IHdpZHRoOiAxMThweDsgaGVpZ2h0OiAxMThweDsgZmxleDogMCAwIDEx
OHB4OwogICAgICBkaXNwbGF5OiBncmlkOyBwbGFjZS1pdGVtczogY2VudGVyOwogICAgfQogICAg
LmRvbnV0LXN2ZyB7IHdpZHRoOiAxMThweDsgaGVpZ2h0OiAxMThweDsgZGlzcGxheTogYmxvY2s7
IH0KICAgIC5kb251dC10cmFjayB7IGZpbGw6IG5vbmU7IHN0cm9rZTogdmFyKC0tc3VyZmFjZS0y
KTsgc3Ryb2tlLXdpZHRoOiAxMTsgfQogICAgLmRvbnV0LWFyYyB7CiAgICAgIGZpbGw6IG5vbmU7
IHN0cm9rZTogdmFyKC0tYWNjZW50KTsgc3Ryb2tlLXdpZHRoOiAxMTsgc3Ryb2tlLWxpbmVjYXA6
IHJvdW5kOwogICAgICB0cmFuc2l0aW9uOiBzdHJva2UtZGFzaG9mZnNldCAuMzVzIGVhc2UsIHN0
cm9rZSAuMnMgZWFzZSwgb3BhY2l0eSAuMnMgZWFzZTsKICAgIH0KICAgIC5kb251dC1hcmMud2Fy
biB7IHN0cm9rZTogdmFyKC0td2Fybik7IH0KICAgIC5kb251dC1hcmMuZGFuZ2VyIHsgc3Ryb2tl
OiB2YXIoLS1kYW5nZXIpOyB9CiAgICAuZG9udXQtY2VudGVyIHsKICAgICAgcG9zaXRpb246IGFi
c29sdXRlOyBpbnNldDogMDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsK
ICAgICAgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBjZW50ZXI7IHRleHQt
YWxpZ246IGNlbnRlcjsgcG9pbnRlci1ldmVudHM6IG5vbmU7CiAgICB9CiAgICAuZG9udXQtcGN0
IHsKICAgICAgZm9udC1zaXplOiAyMHB4OyBmb250LXdlaWdodDogNzUwOyBsZXR0ZXItc3BhY2lu
ZzogLTAuMDNlbTsgbGluZS1oZWlnaHQ6IDEuMTU7CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmlj
OiB0YWJ1bGFyLW51bXM7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgIH0KICAgIC5kb251dC1zdWIg
eyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsg
fQogICAgLnF1b3RhLWt2IHsKICAgICAgZmxleDogMSAxIGF1dG87IG1pbi13aWR0aDogMDsgZGlz
cGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAu
cXVvdGEtcm93IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGJhc2VsaW5lOyBq
dXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgZm9udC1zaXpl
OiAxMnB4OwogICAgfQogICAgLnF1b3RhLXJvdyBzcGFuIHsgY29sb3I6IHZhcigtLW11dGVkKTsg
d2hpdGUtc3BhY2U6IG5vd3JhcDsgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcgewogICAgICBmb250
LXdlaWdodDogNjUwOyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB0ZXh0LWFs
aWduOiByaWdodDsKICAgICAgY29sb3I6IHZhcigtLXRleHQpOyB3aGl0ZS1zcGFjZTogbm93cmFw
OwogICAgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcuZ29vZCB7IGNvbG9yOiB2YXIoLS1nb29kKTsg
fQogICAgLnF1b3RhLXJvdyBzdHJvbmcuZGFuZ2VyIHsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0K
CiAgICAvKiBTeXN0ZW0gSGVhbHRoIEdyaWQgKi8KICAgIC5zeXMtZ3JpZCB7IGRpc3BsYXk6IGdy
aWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7IGdhcDogMTBweDsgbWFy
Z2luOiAxMHB4IDA7IH0KICAgIC5zeXMtcGlsbCB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2Ut
Mik7IGJvcmRlci1yYWRpdXM6IDEwcHg7IHBhZGRpbmc6IDEwcHggMTJweDsgfQogICAgLnN5cy1w
aWxsIHNwYW4geyBkaXNwbGF5OiBibG9jazsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0t
bXV0ZWQpOyB9CiAgICAuc3lzLXBpbGwgc3Ryb25nIHsgZm9udC1zaXplOiAxNXB4OyBmb250LXZh
cmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyBkaXNwbGF5OiBibG9jazsgbWFyZ2luLXRvcDog
MnB4OyBjb2xvcjogdmFyKC0tdGV4dCk7IH0KICAgIC5zeXMtbWluaSB7IGhlaWdodDogNHB4OyBi
b3JkZXItcmFkaXVzOiA5OXB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1saW5lKTsgb3ZlcmZsb3c6IGhp
ZGRlbjsgbWFyZ2luLXRvcDogOHB4OyB9CiAgICAuc3lzLW1pbmkgaSB7IGRpc3BsYXk6IGJsb2Nr
OyBoZWlnaHQ6IDEwMCU7IGJhY2tncm91bmQ6IHZhcigtLWFjY2VudCk7IGJvcmRlci1yYWRpdXM6
IGluaGVyaXQ7IHRyYW5zaXRpb246IHdpZHRoIC4yNXMgZWFzZTsgfQogICAgLnN5cy1taW5pIGku
d2FybiB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4pOyB9CiAgICAuc3lzLW1pbmkgaS5kYW5nZXIg
eyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXIpOyB9CgogICAgLyogVXNlcnMgU2VjdGlvbiAqLwog
ICAgLnNlYy1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsg
anVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOwogICAgICBnYXA6IDEycHg7IGZsZXgtd3Jh
cDogd3JhcDsgbWFyZ2luOiAyNHB4IDAgMTRweDsKICAgIH0KICAgIC5zZWMtaGVhZCBoMiB7IG1h
cmdpbjogMDsgZm9udC1zaXplOiAxN3B4OyBmb250LXdlaWdodDogNzAwOyB9CiAgICAuc2VjLWFj
dGlvbnMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDEwcHg7IGZs
ZXgtd3JhcDogd3JhcDsgfQogICAgLnNlZyB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1mbGV4OyBw
YWRkaW5nOiAzcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigt
LXN1cmZhY2UtMik7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQogICAgLnNl
ZyBidXR0b24gewogICAgICBib3JkZXI6IDA7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjb2xv
cjogdmFyKC0tbXV0ZWQpOwogICAgICBwYWRkaW5nOiA0cHggMTFweDsgYm9yZGVyLXJhZGl1czog
N3B4OyBmb250LXNpemU6IDEycHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246
IGJhY2tncm91bmQgLjE1cywgY29sb3IgLjE1czsKICAgIH0KICAgIC5zZWcgYnV0dG9uLmFjdGl2
ZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBjb2xvcjogdmFyKC0tdGV4dCk7IGJveC1z
aGFkb3c6IDAgMXB4IDNweCByZ2JhKDAsMCwwLC4wNik7IH0KCiAgICAvKiBVc2VyIENhcmRzICov
CiAgICAudXNlci1jYXJkcyB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczog
cmVwZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsgZ2FwOiAxNnB4OyB9CiAgICAudS1jYXJkIHsKICAg
ICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAgICBwYWRkaW5nOiAxOHB4IDIwcHg7IGRpc3Bs
YXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTNweDsKICAgICAgYm94LXNo
YWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgICAgdHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4x
NXMsIGJveC1zaGFkb3cgLjE1czsKICAgIH0KICAgIC51LWNhcmQ6aG92ZXIgeyBib3JkZXItY29s
b3I6IHZhcigtLW11dGVkKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsgfQogICAgLnUt
Y2FyZC5pcy1kaXNhYmxlZCB7IG9wYWNpdHk6IC44ODsgfQogICAgLnUtdG9wIHsgZGlzcGxheTog
ZmxleDsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0
d2VlbjsgZ2FwOiAxMnB4OyB9CiAgICAudS1pZCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1z
OiBjZW50ZXI7IGdhcDogMTJweDsgbWluLXdpZHRoOiAwOyB9CiAgICAuYXZhdGFyIHsKICAgICAg
d2lkdGg6IDQwcHg7IGhlaWdodDogNDBweDsgYm9yZGVyLXJhZGl1czogMTJweDsgZGlzcGxheTog
Z3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgZmxleDogMCAwIGF1dG87CiAgICAgIGZvbnQtd2Vp
Z2h0OiA3MDA7IGZvbnQtc2l6ZTogMTVweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsg
Y29sb3I6IHZhcigtLXRleHQpOwogICAgfQogICAgLmF2YXRhci5hZG0geyBiYWNrZ3JvdW5kOiB2
YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsgfQogICAgLnUtbmFtZS1yb3cgeyBkaXNw
bGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDZweDsgZmxleC13cmFwOiB3cmFw
OyB9CiAgICAudS1uYW1lIHsgZm9udC1zaXplOiAxNXB4OyBmb250LXdlaWdodDogNzAwOyB3b3Jk
LWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC51LXJvbGUgeyBmb250LXNpemU6IDExcHg7IGNvbG9y
OiB2YXIoLS1tdXRlZCk7IH0KICAgIC51LW5vdGUgeyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2
YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDFweDsgd29yZC1icmVhazogYnJlYWstd29yZDsgfQog
ICAgLnUtcG9ydHMgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdp
bi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQogICAgLnUt
YmFkZ2VzIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250
ZW50OiBmbGV4LWVuZDsgZ2FwOiA2cHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLnUtc3RhdHMg
ewogICAgICBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg0LCBt
aW5tYXgoMCwgMWZyKSk7IGdhcDogOHB4OwogICAgICBwYWRkaW5nOiAxMHB4IDEycHg7IGJvcmRl
ci1yYWRpdXM6IDEycHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7CiAgICB9CiAgICAu
dS1zdGF0cyBzcGFuIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZh
cigtLW11dGVkKTsgfQogICAgLnUtc3RhdHMgc3Ryb25nIHsgZGlzcGxheTogYmxvY2s7IGZvbnQt
c2l6ZTogMTJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgbWFyZ2luLXRv
cDogMnB4OyB9CiAgICAudS1mb290IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6
IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4cHg7CiAgICAgIHBhZGRp
bmctdG9wOiAxMHB4OyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9Cgog
ICAgLyogVGFibGUgVmlldyAqLwogICAgLnRhYmxlLXdyYXAgewogICAgICBiYWNrZ3JvdW5kOiB2
YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRp
dXM6IDE2cHg7CiAgICAgIG92ZXJmbG93LXg6IGF1dG87IGJveC1zaGFkb3c6IHZhcigtLXNoYWRv
dy1zbSk7CiAgICB9CiAgICB0YWJsZSB7IHdpZHRoOiAxMDAlOyBtaW4td2lkdGg6IDk4MHB4OyBi
b3JkZXItY29sbGFwc2U6IGNvbGxhcHNlOyB9CiAgICB0aCB7CiAgICAgIHBhZGRpbmc6IDExcHgg
MTRweDsgdGV4dC1hbGlnbjogbGVmdDsgZm9udC1zaXplOiAxMnB4OyBmb250LXdlaWdodDogNjAw
OwogICAgICBjb2xvcjogdmFyKC0tbXV0ZWQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIp
OyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgdGQgewogICAgICBwYWRkaW5nOiAxM3B4
IDE0cHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgICAgZm9udC1zaXpl
OiAxM3B4OyB2ZXJ0aWNhbC1hbGlnbjogbWlkZGxlOyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFi
dWxhci1udW1zOwogICAgfQogICAgdGJvZHkgdHI6Zmlyc3QtY2hpbGQgdGQgeyBib3JkZXItdG9w
OiAwOyB9CiAgICAudC11c2VyIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsg
Z2FwOiAxMHB4OyB9CiAgICAudC11c2VyIC5hdmF0YXIgeyB3aWR0aDogMzJweDsgaGVpZ2h0OiAz
MnB4OyBib3JkZXItcmFkaXVzOiA5cHg7IGZvbnQtc2l6ZTogMTNweDsgfQogICAgLnQtbWV0YS1j
b2wgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDRweDsgYWxp
Z24taXRlbXM6IGZsZXgtc3RhcnQ7IH0KICAgIC50LXF1b3RhIHsgbWluLXdpZHRoOiAxNzBweDsg
fQogICAgLnQtcXVvdGEtdG9wIHsgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFj
ZS1iZXR3ZWVuOyBnYXA6IDhweDsgZm9udC1zaXplOiAxMnB4OyB9CiAgICAudC1hY3Rpb25zIHsg
ZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA2cHg7IHdoaXRl
LXNwYWNlOiBub3dyYXA7IH0KICAgIC5lbXB0eS1ib3ggewogICAgICBwYWRkaW5nOiA0OHB4IDIw
cHg7IHRleHQtYWxpZ246IGNlbnRlcjsgY29sb3I6IHZhcigtLW11dGVkKTsKICAgICAgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3Jk
ZXItcmFkaXVzOiAxNnB4OwogICAgfQoKICAgIC8qIFBsYWNlaG9sZGVyICYgU2V0dGluZ3MgQ2Fy
ZHMgKi8KICAgIC5jYXJkLXBhbmVsIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7
IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAg
ICBwYWRkaW5nOiAyMnB4IDI0cHg7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9
CiAgICAucGxhY2Vob2xkZXItZ3JpZCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxh
dGUtY29sdW1uczogcmVwZWF0KDMsIG1pbm1heCgwLCAxZnIpKTsgZ2FwOiAxNHB4OyBtYXJnaW4t
dG9wOiAxOHB4OwogICAgfQogICAgLnBsYWNlaG9sZGVyLWl0ZW0gewogICAgICBwYWRkaW5nOiAx
NHB4IDE2cHg7IGJvcmRlci1yYWRpdXM6IDEycHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2Ut
Mik7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQogICAgLnBsYWNlaG9sZGVy
LWl0ZW0gc3Ryb25nIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTogMTNweDsgbWFyZ2luLWJv
dHRvbTogNHB4OyB9CiAgICAucGxhY2Vob2xkZXItaXRlbSBwIHsgbWFyZ2luOiAwOyBmb250LXNp
emU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KCiAgICAvKiBTd2l0Y2ggKi8KICAgIC5z
d2l0Y2gtcm93IHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1i
ZXR3ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDE0cHg7CiAgICAgIHBhZGRpbmc6IDEz
cHggMTVweDsgYm9yZGVyLXJhZGl1czogMTJweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0y
KTsKICAgIH0KICAgIC5zd2l0Y2ggewogICAgICB3aWR0aDogMzZweDsgaGVpZ2h0OiAyMHB4OyBi
b3JkZXItcmFkaXVzOiA5OXB4OyBib3JkZXI6IDA7IHBhZGRpbmc6IDJweDsKICAgICAgYmFja2dy
b3VuZDogdmFyKC0tbGluZSk7IGZsZXg6IDAgMCBhdXRvOyB0cmFuc2l0aW9uOiBiYWNrZ3JvdW5k
IC4xNXM7CiAgICB9CiAgICAuc3dpdGNoLm9uIHsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50KTsg
fQogICAgLnN3aXRjaDo6YWZ0ZXIgewogICAgICBjb250ZW50OiAiIjsgd2lkdGg6IDE2cHg7IGhl
aWdodDogMTZweDsgYm9yZGVyLXJhZGl1czogNTAlOyBiYWNrZ3JvdW5kOiAjZmZmOwogICAgICBk
aXNwbGF5OiBibG9jazsgdHJhbnNpdGlvbjogdHJhbnNmb3JtIC4xNXM7IGJveC1zaGFkb3c6IDAg
MXB4IDJweCByZ2JhKDAsMCwwLC4yKTsKICAgIH0KICAgIC5zd2l0Y2gub246OmFmdGVyIHsgdHJh
bnNmb3JtOiB0cmFuc2xhdGVYKDE2cHgpOyB9CgogICAgLyogRm9ybSBGaWVsZHMgKi8KICAgIC5m
aWVsZCB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogNXB4OyB9
CiAgICAuZmllbGQgbGFiZWwgeyBmb250LXNpemU6IDEycHg7IGZvbnQtd2VpZ2h0OiA2MDA7IGNv
bG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5oZWxwIHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjog
dmFyKC0tbXV0ZWQpOyBsaW5lLWhlaWdodDogMS40NTsgfQoKICAgIC8qIFJpZ2h0IFNsaWRlLW92
ZXIgRHJhd2VyICovCiAgICAuZHJhd2VyLW1hc2sgewogICAgICBwb3NpdGlvbjogZml4ZWQ7IGlu
c2V0OiAwOyBiYWNrZ3JvdW5kOiByZ2JhKDAsMCwwLC4zMik7IHotaW5kZXg6IDQwOwogICAgICBv
cGFjaXR5OiAwOyBwb2ludGVyLWV2ZW50czogbm9uZTsgdHJhbnNpdGlvbjogb3BhY2l0eSAuMnM7
CiAgICB9CiAgICAuZHJhd2VyLW1hc2sub3BlbiB7IG9wYWNpdHk6IDE7IHBvaW50ZXItZXZlbnRz
OiBhdXRvOyB9CiAgICAuZHJhd2VyIHsKICAgICAgcG9zaXRpb246IGZpeGVkOyB0b3A6IDEycHg7
IHJpZ2h0OiAxMnB4OyBib3R0b206IDEycHg7IHdpZHRoOiA0MDBweDsgbWF4LXdpZHRoOiBjYWxj
KDEwMHZ3IC0gMjRweCk7CiAgICAgIHotaW5kZXg6IDUwOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJm
YWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE4cHg7
CiAgICAgIGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1sZyk7IHBhZGRpbmc6IDIycHg7CiAgICAg
IHRyYW5zZm9ybTogdHJhbnNsYXRlWCgxMTAlKTsgdHJhbnNpdGlvbjogdHJhbnNmb3JtIC4yMnMg
Y3ViaWMtYmV6aWVyKC4xNiwxLC4zLDEpOwogICAgICBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVj
dGlvbjogY29sdW1uOyBnYXA6IDE0cHg7IG92ZXJmbG93LXk6IGF1dG87CiAgICB9CiAgICAuZHJh
d2VyLm9wZW4geyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVgoMCk7IH0KICAgIC5kcmF3ZXItaGVhZCB7
CiAgICAgIGRpc3BsYXk6IGZsZXg7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgYWxp
Z24taXRlbXM6IGZsZXgtc3RhcnQ7IGdhcDogMTJweDsKICAgICAgcGFkZGluZy1ib3R0b206IDEy
cHg7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KICAgIC5kcmF3
ZXItZm9ybSB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTRw
eDsgfQogICAgLmRhbmdlci16b25lIHsKICAgICAgbWFyZ2luLXRvcDogNHB4OyBib3JkZXItdG9w
OiAxcHggc29saWQgdmFyKC0tbGluZSk7IHBhZGRpbmctdG9wOiAxNHB4OwogICAgICBkaXNwbGF5
OiBncmlkOyBnYXA6IDlweDsKICAgIH0KICAgIC5kYW5nZXItcm93IHsgZGlzcGxheTogZ3JpZDsg
Z3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnIgMWZyOyBnYXA6IDhweDsgfQoKICAgIC8qIERpYWxv
Z3MgKi8KICAgIGRpYWxvZyB7CiAgICAgIHdpZHRoOiBtaW4oNDQwcHgsIGNhbGMoMTAwJSAtIDI4
cHgpKTsgcGFkZGluZzogMDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJv
cmRlci1yYWRpdXM6IDE4cHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBjb2xv
cjogdmFyKC0tdGV4dCk7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1sZyk7CiAgICAgIHBvc2l0
aW9uOiBmaXhlZDsgb3ZlcmZsb3c6IGhpZGRlbjsKICAgICAgdHJhbnNpdGlvbjogb3BhY2l0eSAu
MnMgZWFzZSwgdHJhbnNmb3JtIC4ycyBlYXNlOwogICAgfQogICAgZGlhbG9nLmRsZy1jbG9zaW5n
IHsgb3BhY2l0eTogMDsgdHJhbnNmb3JtOiBzY2FsZSguOTYpOyBwb2ludGVyLWV2ZW50czogbm9u
ZTsgfQogICAgZGlhbG9nLmRsZy1zaGFrZSwgLmRyYXdlci5kbGctc2hha2UgeyBhbmltYXRpb246
IGRsZ1NoYWtlIC4zMnMgZWFzZTsgfQogICAgQGtleWZyYW1lcyBkbGdTaGFrZSB7CiAgICAgIDAl
LDEwMCUgeyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVgoMCk7IH0KICAgICAgMjAlLDYwJSB7IHRyYW5z
Zm9ybTogdHJhbnNsYXRlWCgtNnB4KTsgfQogICAgICA0MCUsODAlIHsgdHJhbnNmb3JtOiB0cmFu
c2xhdGVYKDZweCk7IH0KICAgIH0KICAgIGRpYWxvZzo6YmFja2Ryb3AgeyBiYWNrZ3JvdW5kOiBy
Z2JhKDAsMCwwLC4zNik7IGJhY2tkcm9wLWZpbHRlcjogYmx1cigycHgpOyB0cmFuc2l0aW9uOiBv
cGFjaXR5IC4ycyBlYXNlOyB9CiAgICBkaWFsb2cuZGxnLWNsb3Npbmc6OmJhY2tkcm9wIHsgb3Bh
Y2l0eTogMDsgfQoKICAgIC8qIEZyb3N0ZWQgQXN5bmMgQWN0aW9uIE92ZXJsYXkgaW5zaWRlIERp
YWxvZ3MgLyBEcmF3ZXIgKi8KICAgIC5hc3luYy1vdmVybGF5IHsKICAgICAgcG9zaXRpb246IGFi
c29sdXRlOyBpbnNldDogMDsgei1pbmRleDogMzA7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGZsZXgt
ZGlyZWN0aW9uOiBjb2x1bW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDog
Y2VudGVyOyBnYXA6IDEycHg7CiAgICAgIHBhZGRpbmc6IDI0cHg7IHRleHQtYWxpZ246IGNlbnRl
cjsKICAgICAgYmFja2dyb3VuZDogcmdiYSgyNTUsIDI1NSwgMjU1LCAuODYpOwogICAgICBiYWNr
ZHJvcC1maWx0ZXI6IGJsdXIoNnB4KTsKICAgICAgLXdlYmtpdC1iYWNrZHJvcC1maWx0ZXI6IGJs
dXIoNnB4KTsKICAgICAgYm9yZGVyLXJhZGl1czogaW5oZXJpdDsKICAgICAgb3BhY2l0eTogMDsg
dHJhbnNpdGlvbjogb3BhY2l0eSAuMThzIGVhc2U7CiAgICB9CiAgICBbZGF0YS10aGVtZT0iZGFy
ayJdIC5hc3luYy1vdmVybGF5IHsgYmFja2dyb3VuZDogcmdiYSgyNCwgMjQsIDI3LCAuODYpOyB9
CiAgICAuYXN5bmMtb3ZlcmxheS5zaG93IHsgb3BhY2l0eTogMTsgfQogICAgLmFzeW5jLXNwaW5u
ZXIgewogICAgICB3aWR0aDogMzhweDsgaGVpZ2h0OiAzOHB4OyBib3JkZXItcmFkaXVzOiA1MCU7
CiAgICAgIGJvcmRlcjogM3B4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItdG9wLWNvbG9yOiB2
YXIoLS1hY2NlbnQpOwogICAgICBhbmltYXRpb246IGFzeW5jU3BpbiAuNzVzIGxpbmVhciBpbmZp
bml0ZTsKICAgIH0KICAgIEBrZXlmcmFtZXMgYXN5bmNTcGluIHsgdG8geyB0cmFuc2Zvcm06IHJv
dGF0ZSgzNjBkZWcpOyB9IH0KICAgIC5hc3luYy1jaGVjayB7CiAgICAgIHdpZHRoOiA0NHB4OyBo
ZWlnaHQ6IDQ0cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgZGlzcGxheTogZ3JpZDsgcGxh
Y2UtaXRlbXM6IGNlbnRlcjsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tZ29vZC1zb2Z0KTsgY29s
b3I6IHZhcigtLWdvb2QpOwogICAgICBhbmltYXRpb246IGFzeW5jUG9wIC4yNHMgY3ViaWMtYmV6
aWVyKC4yMiwgMSwgLjM2LCAxKTsKICAgIH0KICAgIEBrZXlmcmFtZXMgYXN5bmNQb3AgeyAwJSB7
IHRyYW5zZm9ybTogc2NhbGUoLjY1KTsgb3BhY2l0eTogMDsgfSAxMDAlIHsgdHJhbnNmb3JtOiBz
Y2FsZSgxKTsgb3BhY2l0eTogMTsgfSB9CiAgICAuYXN5bmMtY2hlY2sgc3ZnIHsgd2lkdGg6IDI0
cHg7IGhlaWdodDogMjRweDsgfQogICAgLmFzeW5jLWNoZWNrIHBhdGggewogICAgICBzdHJva2Ut
ZGFzaGFycmF5OiAzNjsgc3Ryb2tlLWRhc2hvZmZzZXQ6IDM2OwogICAgICBhbmltYXRpb246IGFz
eW5jRHJhdyAuMjhzIC4wNnMgZWFzZSBmb3J3YXJkczsKICAgIH0KICAgIEBrZXlmcmFtZXMgYXN5
bmNEcmF3IHsgdG8geyBzdHJva2UtZGFzaG9mZnNldDogMDsgfSB9CiAgICAuYXN5bmMtdGl0bGUg
eyBmb250LXNpemU6IDE1cHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10ZXh0KTsg
fQogICAgLmFzeW5jLXN1YiB7IGZvbnQtc2l6ZTogMTJweDsgY29sb3I6IHZhcigtLW11dGVkKTsg
fQogICAgLmRpYWxvZy1ib2R5IHsgcGFkZGluZzogMjJweDsgZGlzcGxheTogZmxleDsgZmxleC1k
aXJlY3Rpb246IGNvbHVtbjsgZ2FwOiAxNHB4OyB9CiAgICAuZGlhbG9nLXRpdGxlIHsgbWFyZ2lu
OiAwOyBmb250LXNpemU6IDE3cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kaWFsb2ctY29w
eSB7IG1hcmdpbjogMDsgZm9udC1zaXplOiAxM3B4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBsaW5l
LWhlaWdodDogMS41NTsgfQogICAgLmRpYWxvZy1hY3Rpb25zIHsgZGlzcGxheTogZmxleDsganVz
dGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4cHg7IG1hcmdpbi10b3A6IDRweDsgfQogICAg
Lm1vbm8tYm94IHsKICAgICAgd2lkdGg6IDEwMCU7IHBhZGRpbmc6IDlweCAxMXB4OyBib3JkZXIt
cmFkaXVzOiA5cHg7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3Jv
dW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtZmFt
aWx5OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyBm
b250LXNpemU6IDEycHg7CiAgICAgIHdvcmQtYnJlYWs6IGJyZWFrLWFsbDsKICAgIH0KCiAgICAv
KiBDdXN0b20gRGF0ZSBQaWNrZXIgKi8KICAgIC5kYXRlLXRyaWdnZXIgewogICAgICBjdXJzb3I6
IHBvaW50ZXI7IGNhcmV0LWNvbG9yOiB0cmFuc3BhcmVudDsgdXNlci1zZWxlY3Q6IG5vbmU7CiAg
ICB9CiAgICAuZHAtbWFzayB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgaW5zZXQ6IDA7IHotaW5k
ZXg6IDg5OyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgZGlzcGxheTogbm9uZTsKICAgIH0KICAg
IC5kcC1tYXNrLm9wZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLXBvcG92ZXIgewogICAg
ICBwb3NpdGlvbjogZml4ZWQ7IHotaW5kZXg6IDkwOyB3aWR0aDogMjk2cHg7CiAgICAgIGJhY2tn
cm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9y
ZGVyLXJhZGl1czogMTRweDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsgcGFk
ZGluZzogMTJweDsgZGlzcGxheTogbm9uZTsgdXNlci1zZWxlY3Q6IG5vbmU7CiAgICB9CiAgICAu
ZHAtcG9wb3Zlci5vcGVuIHsgZGlzcGxheTogYmxvY2s7IH0KICAgIC5kcC1oZWFkIHsKICAgICAg
ZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFj
ZS1iZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLWJvdHRvbTogMTBweDsKICAgIH0KICAg
IC5kcC1uYXYtZ3JvdXAgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6
IDRweDsgfQogICAgLmRwLWljb24tYnRuIHsKICAgICAgd2lkdGg6IDI4cHg7IGhlaWdodDogMjhw
eDsgcGFkZGluZzogMDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFweCBzb2xp
ZCB0cmFuc3BhcmVudDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigt
LXRleHQpOwogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsg
Zm9udC1zaXplOiAxM3B4OyBsaW5lLWhlaWdodDogMTsKICAgICAgdHJhbnNpdGlvbjogYm9yZGVy
LWNvbG9yIC4xNHMsIGJhY2tncm91bmQgLjE0czsKICAgIH0KICAgIC5kcC1pY29uLWJ0bjpob3Zl
cjpub3QoOmRpc2FibGVkKSB7IGJvcmRlci1jb2xvcjogdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6
IHZhcigtLWJnKTsgfQogICAgLmRwLWljb24tYnRuOmRpc2FibGVkIHsgb3BhY2l0eTogLjMyOyBj
dXJzb3I6IG5vdC1hbGxvd2VkOyB9CiAgICAuZHAtdGl0bGUtZ3JvdXAgeyBkaXNwbGF5OiBmbGV4
OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDRweDsgfQogICAgLmRwLXRpdGxlLWJ0biB7CiAg
ICAgIGJvcmRlcjogMDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10ZXh0
KTsKICAgICAgcGFkZGluZzogNHB4IDhweDsgYm9yZGVyLXJhZGl1czogOHB4OyBmb250LXNpemU6
IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1
bGFyLW51bXM7IHRyYW5zaXRpb246IGJhY2tncm91bmQgLjE0cywgY29sb3IgLjE0czsKICAgIH0K
ICAgIC5kcC10aXRsZS1idG46aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBj
b2xvcjogdmFyKC0tYWNjZW50KTsgfQogICAgLmRwLXJhbmdlLWxhYmVsIHsKICAgICAgZm9udC1z
aXplOiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xvcjogdmFyKC0tdGV4dCk7IGZvbnQtdmFy
aWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7CiAgICB9CiAgICAuZHAtd2Vla2RheXMgewogICAg
ICBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg3LCAxZnIpOyBn
YXA6IDNweDsKICAgICAgbWFyZ2luLWJvdHRvbTogNXB4OyB0ZXh0LWFsaWduOiBjZW50ZXI7IGZv
bnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgZm9udC13ZWlnaHQ6IDYwMDsKICAg
IH0KICAgIC5kcC1kYXlzIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiBy
ZXBlYXQoNywgMWZyKTsgZ2FwOiAzcHg7IH0KICAgIC5kcC1ncmlkLTR4MyB7IGRpc3BsYXk6IGdy
aWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7IGdhcDogNnB4OyBwYWRk
aW5nOiA0cHggMDsgfQogICAgLmRwLWNlbGwgewogICAgICBoZWlnaHQ6IDMycHg7IHBhZGRpbmc6
IDA7IGJvcmRlci1yYWRpdXM6IDhweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdHJhbnNwYXJl
bnQ7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZv
bnQtc2l6ZTogMTJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgICAg
dHJhbnNpdGlvbjogYmFja2dyb3VuZCAuMTJzLCBib3JkZXItY29sb3IgLjEycywgY29sb3IgLjEy
czsKICAgIH0KICAgIC5kcC1ncmlkLTR4MyAuZHAtY2VsbCB7IGhlaWdodDogMzhweDsgZm9udC1z
aXplOiAxM3B4OyBmb250LXdlaWdodDogNTAwOyB9CiAgICAuZHAtY2VsbDpob3Zlcjpub3QoOmRp
c2FibGVkKSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IH0KICAgIC5kcC1jZWxsOmRp
c2FibGVkIHsgY29sb3I6IHZhcigtLW11dGVkKTsgb3BhY2l0eTogLjM0OyBjdXJzb3I6IG5vdC1h
bGxvd2VkOyB9CiAgICAuZHAtY2VsbC5pcy10b2RheSB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNj
ZW50KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kcC1j
ZWxsLmlzLXNlbGVjdGVkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0taW5rKSAhaW1wb3J0YW50
OyBjb2xvcjogdmFyKC0taW5rLWZnKSAhaW1wb3J0YW50OwogICAgICBib3JkZXItY29sb3I6IHZh
cigtLWluaykgIWltcG9ydGFudDsgZm9udC13ZWlnaHQ6IDcwMDsKICAgIH0KICAgIC5kcC1mb290
IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250
ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLXRvcDogMTBweDsgcGFk
ZGluZy10b3A6IDEwcHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0K
ICAgIC5kcC1xdWljay1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7
IGdhcDogNXB4OyBmbGV4LXdyYXA6IHdyYXA7IH0KICAgIC5kcC1xdWljay1idG4gewogICAgICBo
ZWlnaHQ6IDI2cHg7IHBhZGRpbmc6IDAgOHB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAgICAgIGJv
cmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIp
OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6
IDUwMDsgdHJhbnNpdGlvbjogYWxsIC4xMnM7CiAgICB9CiAgICAuZHAtcXVpY2stYnRuOmhvdmVy
IHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgYmFj
a2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyB9CiAgICAuZHAtcXVpY2stYnRuLmNsZWFyIHsg
YmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5kcC1x
dWljay1idG4uY2xlYXI6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWRhbmdlcik7IGNvbG9y
OiB2YXIoLS1kYW5nZXIpOyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IH0KCiAgICAv
KiBUb2FzdCAqLwogICAgLnRvYXN0IHsKICAgICAgcG9zaXRpb246IGZpeGVkOyByaWdodDogMjJw
eDsgYm90dG9tOiAyMHB4OyB6LWluZGV4OiA4MDsKICAgICAgbWF4LXdpZHRoOiBtaW4oNDIwcHgs
IGNhbGMoMTAwJSAtIDQ0cHgpKTsgcGFkZGluZzogMTFweCAxNXB4OyBib3JkZXItcmFkaXVzOiAx
MXB4OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsg
Ym94LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBmb250
LXdlaWdodDogNTAwOwogICAgICBvcGFjaXR5OiAwOyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVkoOHB4
KTsgcG9pbnRlci1ldmVudHM6IG5vbmU7IHRyYW5zaXRpb246IG9wYWNpdHkgLjJzLCB0cmFuc2Zv
cm0gLjJzOwogICAgfQogICAgLnRvYXN0LnNob3cgeyBvcGFjaXR5OiAxOyB0cmFuc2Zvcm06IHRy
YW5zbGF0ZVkoMCk7IH0KICAgIC50b2FzdC5lcnJvciB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdl
cik7IGNvbG9yOiAjZmZmOyB9CgogICAgLyogRGlyZWN0IFJ1bGVzIExlZnQtUmlnaHQgU3BsaXQg
Ki8KICAgIC5ydWxlcy1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50
OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOwogICAgICBnYXA6IDEycHg7IGZs
ZXgtd3JhcDogd3JhcDsgbWFyZ2luLWJvdHRvbTogMTRweDsKICAgIH0KICAgIC5ydWxlcy1zcGxp
dCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMjc2cHggbWlu
bWF4KDAsIDFmcik7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFw
eCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czogMThweDsKICAgICAgb3ZlcmZsb3c6
IGhpZGRlbjsgbWluLWhlaWdodDogNDYwcHg7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7
CiAgICB9CiAgICAucnVsZXMtbmF2IHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0y
KTsgYm9yZGVyLXJpZ2h0OiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICAgIHBhZGRpbmc6IDE0
cHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogOHB4OwogICAg
fQogICAgLnJ1bGUtY2F0IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRl
cjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7CiAgICAgIHBhZGRp
bmc6IDExcHggMTNweDsgYm9yZGVyLXJhZGl1czogMTJweDsgYm9yZGVyOiAxcHggc29saWQgdHJh
bnNwYXJlbnQ7CiAgICAgIGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjdXJzb3I6IHBvaW50ZXI7
IHRleHQtYWxpZ246IGxlZnQ7IHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAgLnJ1bGUt
Y2F0OmhvdmVyIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IH0KICAgIC5ydWxlLWNhdC5h
Y3RpdmUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyLWNvbG9yOiB2YXIoLS1s
aW5lKTsgYm94LXNoYWRvdzogMCAycHggOHB4IHJnYmEoMCwwLDAsLjA0KTsgfQogICAgLnJ1bGUt
Y2F0LXRpdGxlIHsgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xvcjogdmFy
KC0tdGV4dCk7IH0KICAgIC5ydWxlLWNhdC1zdWIgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2
YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVs
YXItbnVtczsgfQogICAgLnJ1bGVzLWRpdmlkZXIgeyBib3JkZXItdG9wOiAxcHggc29saWQgdmFy
KC0tbGluZSk7IG1hcmdpbjogNHB4OyB9CiAgICAucnVsZXMtZGV0YWlsIHsgcGFkZGluZzogMjBw
eCAyNHB4OyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7
IG1pbi13aWR0aDogMDsgfQogICAgLnJ1bGVzLWRldGFpbC1oZWFkIHsKICAgICAgZGlzcGxheTog
ZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogZmxleC1z
dGFydDsgZ2FwOiAxMnB4OyBmbGV4LXdyYXA6IHdyYXA7CiAgICAgIHBhZGRpbmctYm90dG9tOiAx
MnB4OyBib3JkZXItYm90dG9tOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAgICAuYWRk
LWJhciB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyIDE2MHB4IGF1
dG87IGdhcDogOHB4OyB9CiAgICAuYWRkLXByZXZpZXcgeyBmb250LXNpemU6IDExcHg7IGNvbG9y
OiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IC02cHg7IGZvbnQtZmFtaWx5OiB1aS1tb25vc3Bh
Y2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyB9CiAgICAuYWRkLXByZXZp
ZXcub2sgeyBjb2xvcjogdmFyKC0tYWNjZW50KTsgfQogICAgLmFkZC1wcmV2aWV3LmVyciB7IGNv
bG9yOiB2YXIoLS1kYW5nZXIpOyB9CiAgICAuc2l0ZS1saXN0IHsgZGlzcGxheTogZ3JpZDsgZ3Jp
ZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikpOyBnYXA6IDEwcHg7
IH0KICAgIC5zaXRlLWl0ZW0gewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2Vu
dGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgcGFk
ZGluZzogMTBweCAxMnB4OyBib3JkZXItcmFkaXVzOiAxMXB4OyBib3JkZXI6IDFweCBzb2xpZCB2
YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tYmcpOwogICAgICBtaW4td2lkdGg6IDA7CiAg
ICB9CiAgICAuc2l0ZS1pdGVtLm9mZiB7IG9wYWNpdHk6IC41MjsgfQogICAgLnNpdGUtbmFtZSB7
IGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6IDYwMDsgd29yZC1icmVhazogYnJlYWstd29y
ZDsgfQogICAgLnNpdGUtZG9tYWluIHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0
ZWQpOyBmb250LWZhbWlseTogdWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwgQ29uc29sYXMs
IG1vbm9zcGFjZTsgd29yZC1icmVhazogYnJlYWstYWxsOyB9CiAgICAuZ3JwLXBpbGxzIHsgZGlz
cGxheTogZmxleDsgZmxleC13cmFwOiB3cmFwOyBnYXA6IDZweDsgbWFyZ2luLXRvcDogNnB4OyB9
CiAgICAuZ3JwLXBpbGwgewogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFj
a2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS1tdXRlZCk7CiAgICAgIHBhZGRp
bmc6IDRweCAxMHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQt
d2VpZ2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAgLmdycC1w
aWxsOmhvdmVyIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tdGV4
dCk7IH0KICAgIC5ncnAtcGlsbC5vbiB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgYmFj
a2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgZm9udC13
ZWlnaHQ6IDYwMDsgfQogICAgLmdycC1waWxsLmdsb2JhbC1vZmYgeyBvcGFjaXR5OiAuNTI7IGJv
cmRlci1zdHlsZTogZGFzaGVkOyB9CiAgICAuZHItZ2xvYmFsLWNoZWNrIHsKICAgICAgcGFkZGlu
ZzogMTFweCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6IDFweCBzb2xpZCB2YXIo
LS1saW5lKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGRpc3BsYXk6IGZsZXg7
IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogOHB4OwogICAgfQogICAgLmRyLWdsb2JhbC1y
b3cgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6
IHNwYWNlLWJldHdlZW47IGdhcDogOHB4OyB9CiAgICAuZHItZ2xvYmFsLXN0YXRzIHsgZGlzcGxh
eTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA2cHg7IGZsZXgtd3JhcDogd3JhcDsg
Zm9udC1zaXplOiAxMXB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAg
ICAuZHItYmF0Y2gtYmFyIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRl
cjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7IGZsZXgtd3JhcDog
d3JhcDsKICAgICAgcGFkZGluZzogOXB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRl
cjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOwog
ICAgfQogICAgLmRyLWJhdGNoLXN0YXRzIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNl
bnRlcjsgZ2FwOiA4cHg7IGZsZXgtd3JhcDogd3JhcDsgZm9udC1zaXplOiAxMnB4OyBmb250LXZh
cmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAuZHItc3RhdC1vayB7IGNvbG9yOiB2
YXIoLS1nb29kKTsgZm9udC13ZWlnaHQ6IDY1MDsgfQogICAgLmRyLXN0YXQtZmFpbCB7IGNvbG9y
OiB2YXIoLS1kYW5nZXIpOyBmb250LXdlaWdodDogNjUwOyB9CiAgICAuZHItc3RhdHVzIHsKICAg
ICAgZGlzcGxheTogaW5saW5lLWZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyBm
bGV4OiAwIDAgYXV0bzsKICAgICAgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNjUwOyBm
b250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB3aGl0ZS1zcGFjZTogbm93cmFwOwog
ICAgfQogICAgLmRyLW1hcmstb2sgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2Ut
aXRlbXM6IGNlbnRlcjsgd2lkdGg6IDE3cHg7IGhlaWdodDogMTdweDsgYm9yZGVyLXJhZGl1czog
NTAlOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1nb29kLXNvZnQpOyBjb2xvcjogdmFyKC0tZ29v
ZCk7IGZvbnQtc2l6ZTogMTFweDsgbGluZS1oZWlnaHQ6IDE7CiAgICB9CiAgICAuZHItbWFyay1m
YWlsIHsKICAgICAgZGlzcGxheTogaW5saW5lLWdyaWQ7IHBsYWNlLWl0ZW1zOiBjZW50ZXI7IHdp
ZHRoOiAxN3B4OyBoZWlnaHQ6IDE3cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgYmFja2dy
b3VuZDogdmFyKC0tZGFuZ2VyLXNvZnQpOyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgZm9udC1zaXpl
OiAxMXB4OyBsaW5lLWhlaWdodDogMTsKICAgIH0KICAgIC5kci1sYXQgeyBwYWRkaW5nOiAxcHgg
NnB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA2
MDA7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC5kci1sYXQuZmFz
dCB7IGJhY2tncm91bmQ6IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQog
ICAgLmRyLWxhdC5taWQgeyBiYWNrZ3JvdW5kOiB2YXIoLS13YXJuLXNvZnQpOyBjb2xvcjogdmFy
KC0td2Fybik7IH0KICAgIC5kci1sYXQuc2xvdyB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1z
b2Z0KTsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0KICAgIC5kci1taW5pLXNwaW4gewogICAgICBk
aXNwbGF5OiBpbmxpbmUtYmxvY2s7IHdpZHRoOiAxM3B4OyBoZWlnaHQ6IDEzcHg7IGJvcmRlci1y
YWRpdXM6IDUwJTsKICAgICAgYm9yZGVyOiAycHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci10
b3AtY29sb3I6IHZhcigtLWFjY2VudCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNTcGluIC43cyBs
aW5lYXIgaW5maW5pdGU7IHZlcnRpY2FsLWFsaWduOiBtaWRkbGU7CiAgICB9CiAgICAuaW1wLWJv
eCB7IHBhZGRpbmc6IDlweCAxMXB4OyBib3JkZXItcmFkaXVzOiAxMHB4OyBiYWNrZ3JvdW5kOiB2
YXIoLS1zdXJmYWNlLTIpOyBmb250LXNpemU6IDEycHg7IH0KCiAgICBAbWVkaWEgKG1heC13aWR0
aDogOTIwcHgpIHsKICAgICAgLnRvcGJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyBq
dXN0aWZ5LWl0ZW1zOiBzdGFydDsgfQogICAgICAucGlsbC1uYXYgeyBvcmRlcjogMzsgfQogICAg
ICAudG9wLXJpZ2h0IHsgcG9zaXRpb246IGFic29sdXRlOyB0b3A6IDIwcHg7IHJpZ2h0OiAyNHB4
OyB9CiAgICAgIC5vdmVydmlldy1ncmlkLCAudXNlci1jYXJkcywgLnBsYWNlaG9sZGVyLWdyaWQs
IC5ydWxlcy1zcGxpdCwgLnNpdGUtbGlzdCB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9
CiAgICAgIC5ydWxlcy1uYXYgeyBib3JkZXItcmlnaHQ6IDA7IGJvcmRlci1ib3R0b206IDFweCBz
b2xpZCB2YXIoLS1saW5lKTsgfQogICAgICAuYWRkLWJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1u
czogMWZyOyB9CiAgICAgIC51LXN0YXRzIHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQo
MiwgbWlubWF4KDAsIDFmcikpOyB9CiAgICB9CiAgPC9zdHlsZT4KPC9oZWFkPgo8Ym9keT4KICA8
ZGl2IGNsYXNzPSJzaGVsbCI+CiAgICA8aGVhZGVyIGNsYXNzPSJ0b3BiYXIiPgogICAgICA8ZGl2
IGNsYXNzPSJicmFuZCI+CiAgICAgICAgPHNwYW4gY2xhc3M9ImJyYW5kLWRvdCIgaWQ9ImNvbm4t
ZG90IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PC9zcGFuPgogICAgICAgIDxkaXYgc3R5bGU9Im1pbi13
aWR0aDowIj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImJyYW5kLXRpdGxlIj7mtYHph4/nrqHnkIbm
jqfliLblj7A8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImJyYW5kLXN1YiI+PHNwYW4gaWQ9
ImFkbWluLW5hbWUiPueuoeeQhuWRmOmqjOivgeS4rTwvc3Bhbj4gwrcgPHNwYW4gaWQ9InVwZGF0
ZWQiPuato+WcqOi/nuaOpTwvc3Bhbj48L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+
CgogICAgICA8bmF2IGNsYXNzPSJwaWxsLW5hdiIgYXJpYS1sYWJlbD0i5Li75a+86IiqIj4KICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJwaWxsLXRhYiBhY3RpdmUiIHR5cGU9ImJ1dHRvbiIgZGF0YS10
YWI9Im1haW4iPuaAu+iniOS4jueUqOaItzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9
InBpbGwtdGFiIiB0eXBlPSJidXR0b24iIGRhdGEtdGFiPSJydWxlcyI+55u06L+e6KeE5YiZPC9i
dXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0icGlsbC10YWIiIHR5cGU9ImJ1dHRvbiIgZGF0
YS10YWI9InNldHRpbmdzIj7otKbljZXkuI7orr7nva48L2J1dHRvbj4KICAgICAgPC9uYXY+Cgog
ICAgICA8ZGl2IGNsYXNzPSJ0b3AtcmlnaHQiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBz
bSIgdHlwZT0iYnV0dG9uIiBpZD0idGhlbWUtYnRuIiBhcmlhLWxhYmVsPSLliIfmjaLmt7HmtYXo
ibLkuLvpopgiPua3seiJsjwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIg
dHlwZT0iYnV0dG9uIiBpZD0ibG9nb3V0LWJ0biIgdGl0bGU9IumAgOWHuuW9k+WJjea1j+iniOWZ
qOeZu+W9leS8muivnSI+6YCA5Ye6PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9oZWFkZXI+
CgogICAgPGRpdiBjbGFzcz0iZXJyb3ItcGFuZWwiIGlkPSJlcnJvci1wYW5lbCIgcm9sZT0iYWxl
cnQiPjwvZGl2PgoKICAgIDwhLS0gVEFCIDE6IE9WRVJWSUVXICsgVVNFUlMgLS0+CiAgICA8c2Vj
dGlvbiBjbGFzcz0idmlldyBhY3RpdmUiIGlkPSJ0YWItbWFpbiI+CiAgICAgIDxkaXYgY2xhc3M9
Im92ZXJ2aWV3LWdyaWQiPgogICAgICAgIDwhLS0gVG9wLUxlZnQ6IExpdmUgU3BlZWQgKyA2MHMg
V2F2ZWZvcm0gLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9
IuWFqOacjeWunuaXtue9kemAnyI+CiAgICAgICAgICA8ZGl2PgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgICA8c3Bhbj7lhajmnI3lrp7ml7bnvZHpgJ/vvIjo
v5EgNjAg56eS77yJPC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSBnb29k
IiBpZD0iYWN0aXZlLXVzZXJzLWJhZGdlIj7liqDovb3kuK08L3NwYW4+CiAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWJpZyIgaWQ9ImxpdmUtc3BlZWQiPuKAlDwv
ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9IndhdmUtbWV0YSI+5YWo5L2T
55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6hIMK3IOavj+enkuWIt+aWsDwvZGl2PgogICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICA8c3ZnIGlkPSJtaW5pLXdhdmUiIHZpZXdCb3g9IjAgMCA0ODAg
NTgiIHdpZHRoPSIxMDAlIiBoZWlnaHQ9IjU4IiBwcmVzZXJ2ZUFzcGVjdFJhdGlvPSJub25lIiBh
cmlhLWxhYmVsPSLov5EgNjAg56eS572R6YCf5rOi5b2iIj48L3N2Zz4KICAgICAgICA8L2FydGlj
bGU+CgogICAgICAgIDwhLS0gVG9wLVJpZ2h0OiAzMC1kYXkgRGFpbHkgVHJhZmZpYyBUcmVuZCAo
NjBzIHBvbGxpbmcgdmlhIEdFVCBhcGkvaGlzdG9yeSkgLS0+CiAgICAgICAgPGFydGljbGUgY2xh
c3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnmtYHph4/otovlir8iPgogICAgICAg
ICAgPGRpdiBjbGFzcz0idi1sYWJlbCIgc3R5bGU9ImZsZXgtd3JhcDp3cmFwIj4KICAgICAgICAg
ICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4K
ICAgICAgICAgICAgICA8c3Bhbj7ov5EgMzAg5aSp5rWB6YeP6LaL5Yq/PC9zcGFuPgogICAgICAg
ICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiIGlkPSJoaXN0LXRvdGFsLWJhZGdlIj7l
kIjorqEg4oCUPC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFz
cz0iaGlzdC1oZWFkLXJpZ2h0Ij4KICAgICAgICAgICAgICA8c2VsZWN0IGNsYXNzPSJoaXN0LXNl
bGVjdCIgaWQ9Imhpc3QtdXNlci1zZWxlY3QiIGFyaWEtbGFiZWw9Iuetm+mAieWOhuWPsua1gemH
j+eUqOaItyI+CiAgICAgICAgICAgICAgICA8b3B0aW9uIHZhbHVlPSIiPuWFqOacjeaAu+iuoTwv
b3B0aW9uPgogICAgICAgICAgICAgIDwvc2VsZWN0PgogICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC13cmFwIiBpZD0iaGlzdC13cmFw
Ij4KICAgICAgICAgICAgPHN2ZyBjbGFzcz0iaGlzdC1zdmciIGlkPSJoaXN0LXN2ZyIgdmlld0Jv
eD0iMCAwIDQ4MCAxMTIiIHByZXNlcnZlQXNwZWN0UmF0aW89Im5vbmUiIGFyaWEtbGFiZWw9Iui/
kSAzMCDlpKnmr4/ml6XmtYHph4/mn7Hnirblm74iPjwvc3ZnPgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJoaXN0LXRvb2x0aXAiIGlkPSJoaXN0LXRvb2x0aXAiIHJvbGU9InRvb2x0aXAiPjwvZGl2
PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIEJvdHRv
bS1MZWZ0OiBTZXJ2ZXIgTW9udGhseSBRdW90YSAoRG9udXQgUmluZyArIDQtcm93IEtWKSAtLT4K
ICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJlbD0i5pyN5Yqh5Zmo5pyI
5rWB6YeP6YWN6aKdIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAg
ICA8c3BhbiBpZD0ic2VydmVyLXF1b3RhLXRpdGxlIiBzdHlsZT0iZm9udC13ZWlnaHQ6NjAwO2Nv
bG9yOnZhcigtLXRleHQpIj7mnI3liqHlmajmnIjmtYHph4/phY3pop08L3NwYW4+CiAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBsaW5rLWJ0biIgdHlwZT0iYnV0dG9uIiBpZD0iZ290by1z
ZXR0aW5ncy1idG4iIHRpdGxlPSLngrnlh7vliY3lvoDotKbljZXkuI7orr7nva4iPuWJqeS9mSDi
gJQg5aSp6YeN572uPC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xh
c3M9InF1b3RhLWJvZHkiPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkb251dC13cmFwIj4KICAg
ICAgICAgICAgICA8c3ZnIGNsYXNzPSJkb251dC1zdmciIHZpZXdCb3g9IjAgMCAxMjAgMTIwIiBh
cmlhLWhpZGRlbj0idHJ1ZSI+CiAgICAgICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC10
cmFjayIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4Ii8+CiAgICAgICAgICAgICAgICA8Y2lyY2xlIGNs
YXNzPSJkb251dC1hcmMiIGlkPSJzZXJ2ZXItcXVvdGEtcmluZyIgY3g9IjYwIiBjeT0iNjAiIHI9
IjQ4IiB0cmFuc2Zvcm09InJvdGF0ZSgtOTAgNjAgNjApIiBzdHJva2UtZGFzaGFycmF5PSIzMDEu
NTkiIHN0cm9rZS1kYXNob2Zmc2V0PSIzMDEuNTkiIHN0eWxlPSJvcGFjaXR5OjAiLz4KICAgICAg
ICAgICAgICA8L3N2Zz4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJkb251dC1jZW50ZXIiPgog
ICAgICAgICAgICAgICAgPHN0cm9uZyBjbGFzcz0iZG9udXQtcGN0IiBpZD0ic2VydmVyLXF1b3Rh
LXBjdCI+4oCUPC9zdHJvbmc+CiAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0iZG9udXQtc3Vi
Ij7lt7LmtojogJc8L3NwYW4+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1rdiI+CiAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0icXVvdGEtcm93Ij48c3Bhbj7mnIjmgLvph4/kuIrpmZA8L3NwYW4+PHN0cm9uZyBpZD0i
c2VydmVyLXF1b3RhIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJxdW90YS1yb3ciPjxzcGFuPuacrOaciOW3sueUqDwvc3Bhbj48c3Ryb25nIGlkPSJ0b3RhbC11
c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1y
b3ciPjxzcGFuPuS4iuS8oCAvIOS4i+i9vTwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItdXBkb3du
Ij7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ci
PjxzcGFuPuW9k+WJjeWJqeS9mTwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItcmVtYWluaW5nIiBj
bGFzcz0iZ29vZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIEJvdHRvbS1SaWdodDog
U2VydmVyIEhlYWx0aCAvIHNpbmctYm94IFN0YXR1cyAoNXMgaW5kZXBlbmRlbnQgcG9sbGluZykg
LS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuacjeWKoeWZ
qOWBpeW6t+S4jiBzaW5nLWJveCDnirbmgIEiPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJl
bCI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50
ZXI7Z2FwOjhweCI+CiAgICAgICAgICAgICAgPHNwYW4+c2luZy1ib3gg5pyN5YqhPC9zcGFuPgog
ICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSIgaWQ9InN5cy1zdGF0dXMtYmFkZ2UiPuaj
gOa1i+S4rTwvc3Bhbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGlkPSJz
eXMtdXB0aW1lIj7igJQ8L3NwYW4+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xh
c3M9InN5cy1ncmlkIj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3lzLXBpbGwiPjxzcGFuPkNQ
VTwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtY3B1LXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0i
c3lzLW1pbmkiPjxpIGlkPSJzeXMtY3B1LWJhciIgc3R5bGU9IndpZHRoOjAlIj48L2k+PC9kaXY+
PC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1waWxsIj48c3Bhbj7lhoXlrZg8L3Nw
YW4+PHN0cm9uZyBpZD0ic3lzLW1lbS12YWwiPuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1t
aW5pIj48aSBpZD0ic3lzLW1lbS1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2
PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJzeXMtcGlsbCI+PHNwYW4+56OB55uYPC9zcGFuPjxz
dHJvbmcgaWQ9InN5cy1kaXNrLXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmki
PjxpIGlkPSJzeXMtZGlzay1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2Pgog
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9InN5cy1kZXRh
aWwiPuato+WcqOmHh+mbhuacjeWKoeWZqOWBpeW6t+eKtuaAge+8iOavjyA1IOenkuWIt+aWsO+8
ieKApjwvZGl2PgogICAgICAgIDwvYXJ0aWNsZT4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNs
YXNzPSJzZWMtaGVhZCI+CiAgICAgICAgPGRpdj4KICAgICAgICAgIDxoMiBpZD0idXNlcnMtdGl0
bGUiPueUqOaIt+S4jumineW6pu+8iOKAlO+8iTwvaDI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2
LXN1YiI+SHlzdGVyaWEyIOS4jiBUVUlDIOa1gemHj+WQiOW5tue7n+iuoe+8m+mineW6piAwIEdC
IOihqOekuuS4jemZkOmHj++8iOWFseS6q+acjeWKoeWZqOaciOa1gemHj++8iTwvZGl2PgogICAg
ICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InNlYy1hY3Rpb25zIj4KICAgICAgICAgIDxk
aXYgY2xhc3M9InNlZyIgcm9sZT0iZ3JvdXAiIGFyaWEtbGFiZWw9IueUqOaIt+WIl+ihqOinhuWb
vuWIh+aNoiI+CiAgICAgICAgICAgIDxidXR0b24gdHlwZT0iYnV0dG9uIiBjbGFzcz0iYWN0aXZl
IiBpZD0ibW9kZS1jYXJkIj7ljaHniYfop4blm748L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRv
biB0eXBlPSJidXR0b24iIGlkPSJtb2RlLXRhYmxlIj7ooajmoLzop4blm748L2J1dHRvbj4KICAg
ICAgICAgIDwvZGl2PgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5
cGU9ImJ1dHRvbiIgaWQ9ImFkZC11c2VyLWJ0biI+77yLIOaWsOW7uueUqOaItzwvYnV0dG9uPgog
ICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InVzZXItY2FyZHMi
IGlkPSJjYXJkcy1ib3giPgogICAgICAgIDxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9Imdy
aWQtY29sdW1uOjEgLyAtMSI+5q2j5Zyo6K+75Y+W55So5oi35pWw5o2u4oCmPC9kaXY+CiAgICAg
IDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0idGFibGUtd3JhcCIgaWQ9InRhYmxlLWJveCIgc3R5
bGU9ImRpc3BsYXk6bm9uZSI+CiAgICAgICAgPHRhYmxlIGFyaWEtbGFiZWw9IueUqOaIt+a1gemH
j+WSjOmZkOminSI+CiAgICAgICAgICA8dGhlYWQ+CiAgICAgICAgICAgIDx0cj4KICAgICAgICAg
ICAgICA8dGg+55So5oi3PC90aD4KICAgICAgICAgICAgICA8dGg+54q25oCBPC90aD4KICAgICAg
ICAgICAgICA8dGg+5o6l5YWl5pa55byPPC90aD4KICAgICAgICAgICAgICA8dGg+5aSH5rOoL+WI
sOacny/mqKHlvI88L3RoPgogICAgICAgICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35LiK5Lyg
5LiO5LiL6L295ZCI6K6hIj7lrp7ml7bpgJ/luqY8L3RoPgogICAgICAgICAgICAgIDx0aD7kuIrk
vKAgLyDkuIvovb08L3RoPgogICAgICAgICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35pys5ZGo
5pyf5LiK5Lyg5LiO5LiL6L295LmL5ZKMIj7kuKrkurrlt7LnlKg8L3RoPgogICAgICAgICAgICAg
IDx0aD7mgLvmtYHph488L3RoPgogICAgICAgICAgICAgIDx0aCBzdHlsZT0idGV4dC1hbGlnbjpy
aWdodCI+566h55CGPC90aD4KICAgICAgICAgICAgPC90cj4KICAgICAgICAgIDwvdGhlYWQ+CiAg
ICAgICAgICA8dGJvZHkgaWQ9InRhYmxlLWJvZHkiPgogICAgICAgICAgICA8dHI+PHRkIGNvbHNw
YW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGlu
Zzo0MHB4Ij7mraPlnKjor7vlj5bnlKjmiLfmlbDmja7igKY8L3RkPjwvdHI+CiAgICAgICAgICA8
L3Rib2R5PgogICAgICAgIDwvdGFibGU+CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAg
IDwhLS0gVEFCIDI6IERJUkVDVCBSVUxFUyAoTEVGVC1SSUdIVCBTUExJVCkgLS0+CiAgICA8c2Vj
dGlvbiBjbGFzcz0idmlldyIgaWQ9InRhYi1ydWxlcyI+CiAgICAgIDxkaXYgY2xhc3M9InJ1bGVz
LWhlYWQiPgogICAgICAgIDxkaXY+CiAgICAgICAgICA8aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQt
c2l6ZToxOHB4Ij7orrrmloflupPkuI7moKHlm63nvZHnm7Tov57op4TliJk8L2gyPgogICAgICAg
ICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+6KeE5YiZ55u05o6l
5YaF6IGU6L+b55So5oi36K6i6ZiF6YWN572uIMK3IOWuouaIt+err+iHquWKqOaIluaJi+WKqOab
tOaWsOiuoumYheaXtuWQjOatpeeUn+aViO+8jOmbtumineWklui9ruivouW8gOmUgDwvZGl2Pgog
ICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6OHB4O2Fs
aWduLWl0ZW1zOmNlbnRlcjtmbGV4LXdyYXA6d3JhcCI+CiAgICAgICAgICA8aW5wdXQgdHlwZT0i
ZmlsZSIgaWQ9ImRyLWZpbGUtaW5wdXQiIGFjY2VwdD0iLnlhbWwsLnltbCwuY3N2LC5qc29uIiBo
aWRkZW4+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9
ImRyLWltcG9ydC1idG4iPuWvvOWFpeinhOWImTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQtY3N2LWJ0biI+5a+85Ye6
IENTVjwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0
b24iIGlkPSJkci1leHBvcnQtanNvbi1idG4iPuWvvOWHuiBKU09OPC9idXR0b24+CiAgICAgICAg
PC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0icnVsZXMtc3BsaXQiPgogICAg
ICAgIDxkaXYgY2xhc3M9InJ1bGVzLW5hdiIgaWQ9InJ1bGVzLW5hdiI+CiAgICAgICAgICA8ZGl2
IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJweCI+5q2j5Zyo5Yqg6L2955u06L+e6KeE
5YiZ4oCmPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0
YWlsIiBpZD0icnVsZXMtZGV0YWlsIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7or7fp
gInmi6nlt6bkvqfliIbnu4Tmn6XnnIvmmI7nu4Y8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAg
PC9kaXY+CiAgICA8L3NlY3Rpb24+CgogICAgPCEtLSBUQUIgMzogQklMTElORyAmIFNFVFRJTkdT
IC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0YWItc2V0dGluZ3MiPgogICAgICA8
Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9InNldHRpbmdzLWZvcm0iIHN0eWxlPSJtYXgtd2lk
dGg6NTYwcHg7ZGlzcGxheTpncmlkO2dhcDoxNnB4Ij4KICAgICAgICA8ZGl2PgogICAgICAgICAg
PGgyIHN0eWxlPSJtYXJnaW46MDtmb250LXNpemU6MTdweCI+6LSm5Y2V5ZGo5pyf5LiO6LaF6aKd
562W55WlPC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luLXRv
cDo0cHgiPue7n+S4gOaMieWMl+S6rOaXtumXtO+8iFVUQys477yJ5omn6KGM77yb5L+u5pS56LSm
5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YePPC9kaXY+CiAgICAgICAg
PC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9
InNldC1xdW90YS10YiI+5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ77yIVELvvIk8L2xhYmVsPgog
ICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1xdW90YS10YiIgdHlwZT0ibnVt
YmVyIiBtaW49IjAuMDEiIHN0ZXA9IjAuMDEiIHZhbHVlPSI0IiBpbnB1dG1vZGU9ImRlY2ltYWwi
IHJlcXVpcmVkPgogICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5omA5pyJ5LiN6ZmQ6aKd55So
5oi35LiO566h55CG5ZGY5YWx5Lqr5q2k5pyI5rWB6YeP5rGg77yM5L+u5pS55ZCO56uL5Y2z5pu0
5paw5o6n5Yi25Y+w5LiO6K6i6ZiF6L+b5bqm5p2h44CCPC9kaXY+CiAgICAgICAgPC9kaXY+Cgog
ICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9InNldC1yZXNl
dC1kYXkiPuavj+aciOi0puWNlemHjee9ruaXpe+8iDHigJMzMe+8jOWMl+S6rOaXtumXtCBVVEMr
OO+8iTwvbGFiZWw+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0ic2V0LXJlc2V0
LWRheSIgdHlwZT0ibnVtYmVyIiBtaW49IjEiIG1heD0iMzEiIHN0ZXA9IjEiIHZhbHVlPSIxIiBp
bnB1dG1vZGU9Im51bWVyaWMiIHJlcXVpcmVkPgogICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+
6YGHIDIg5pyI5oiW5bCP5pyI6Ieq5Yqo5oyJ5b2T5pyI5pyA5ZCO5LiA5aSp5aSE55CG77yb5L+u
5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YeP77yM5paw6YeN
572u5pel5LuO5LiL5Liq5ZGo5pyf55Sf5pWI44CCPC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAg
ICAgIDxkaXYgY2xhc3M9InN3aXRjaC1yb3ciPgogICAgICAgICAgPGRpdj4KICAgICAgICAgICAg
PGRpdiBzdHlsZT0iZm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NjAwIj7otoXpop3oh6rliqjl
gZznlKjmma7pgJrnlKjmiLc8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuav
jyAzMCDnp5Lmo4Dmn6XkuIDmrKHvvJvlvIDlkK/lkI7mma7pgJrnlKjmiLfotoXpop3oh6rliqjl
gZznlKjvvIzkuIvkuKrotKbljZXml6Xoh6rliqjmgaLlpI3vvIjnrqHnkIblkZjkuI3lj5flvbHl
k43vvIk8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dp
dGNoIiB0eXBlPSJidXR0b24iIGlkPSJzZXQtYXV0by1kaXNhYmxlIiByb2xlPSJzd2l0Y2giIGFy
aWEtY2hlY2tlZD0iZmFsc2UiIGFyaWEtbGFiZWw9Iui2hemineiHquWKqOWBnOeUqOaZrumAmueU
qOaItyI+PC9idXR0b24+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgc3R5bGU9ImRpc3Bs
YXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47
Z2FwOjEycHgiPgogICAgICAgICAgPHNwYW4gY2xhc3M9InYtc3ViIiBpZD0ic2V0dGluZ3MtY3lj
bGUtbm90ZSI+5b2T5YmN6LSm5Y2V5ZGo5pyf77ya4oCUPC9zcGFuPgogICAgICAgICAgPGJ1dHRv
biBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9InNldHRpbmdzLXN1Ym1pdCI+
5L+d5a2Y6K6+572uPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZm9ybT4KICAgIDwv
c2VjdGlvbj4KICA8L2Rpdj4KCiAgPCEtLSBSaWdodCBTbGlkZS1vdmVyIE1hbmFnZSBEcmF3ZXIg
LS0+CiAgPGRpdiBjbGFzcz0iZHJhd2VyLW1hc2siIGlkPSJkcmF3ZXItbWFzayI+PC9kaXY+CiAg
PGFzaWRlIGNsYXNzPSJkcmF3ZXIiIGlkPSJkcmF3ZXIiIGFyaWEtbGFiZWw9IueuoeeQhueUqOaI
tyIgYXJpYS1oaWRkZW49InRydWUiPgogICAgPGRpdiBjbGFzcz0iZHJhd2VyLWhlYWQiPgogICAg
ICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1z
aXplOjE3cHg7d29yZC1icmVhazpicmVhay1hbGwiIGlkPSJkLW5hbWUiPuKAlDwvc3Ryb25nPgog
ICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBpZD0iZC1yb2xlIj7igJQ8L2Rpdj4KICAgICAgPC9k
aXY+CiAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC1jbG9z
ZSI+5YWz6ZetPC9idXR0b24+CiAgICA8L2Rpdj4KCiAgICA8Zm9ybSBjbGFzcz0iZHJhd2VyLWZv
cm0iIGlkPSJkcmF3ZXItZm9ybSI+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8
bGFiZWwgZm9yPSJkLW5vdGUiPuWkh+azqO+8iOacgOWkmiA2NCDlrZfvvIk8L2xhYmVsPgogICAg
ICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkLW5vdGUiIG1heGxlbmd0aD0iNjQiIHBsYWNl
aG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLXF1b3RhIj7mtYHph4/pmZDpop3v
vIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9
ImlucHV0IiBpZD0iZC1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9IjAuMSIgaW5w
dXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7kv67m
lLnpop3luqbkuI3kvJrmuIXpmaTlt7LnlKjmtYHph4/vvJvosIPpq5jpop3luqblkI7lm6DotoXp
op3lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4KICAgICAgPC9kaXY+Cgog
ICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1tb2RlIj7orqLp
mIXmqKHlvI/vvIjlkIzkuIDpk77mjqXvvIzliLfmlrDorqLpmIXljbPnlJ/mlYjvvIk8L2xhYmVs
PgogICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0iZC1tb2RlIj4KICAgICAgICAgIDxv
cHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh5Zut5YWN5rWB77yI5LyY5YWIIElQdjYgKyBRUS/lvq7k
v6HliIbmtYHvvIk8L29wdGlvbj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9Im5vcm1hbCI+5bi4
6KeE5YiG5rWB77yI5YWo6IqC54K5ICsg5Zu95YaF55u06L+eL+WbveWkluS7o+eQhu+8iTwvb3B0
aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZp
ZWxkIiBpZD0iZC1leHAtZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtZXhwIj7liLDmnJ/m
l6XmnJ/vvIjljJfkuqzml7bpl7QgVVRDKzjvvIzlkKvlvZPlpKnvvIk8L2xhYmVsPgogICAgICAg
IDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IGRh
dGUtdHJpZ2dlciIgaWQ9ImQtZXhwIiB0eXBlPSJ0ZXh0IiByZWFkb25seSBwbGFjZWhvbGRlcj0i
5rC45LiN6L+H5pyf77yI54K55Ye76YCJ5oup5pel5pyf77yJIiBhdXRvY29tcGxldGU9Im9mZiI+
CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZXhw
LWNsZWFyIj7muIXpmaQ8L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNz
PSJoZWxwIj7nlZnnqbrooajnpLrmsLjkuI3ov4fmnJ/vvJvlu7bplb/liLDmnJ/ml6XlkI7lm6Dl
iLDmnJ/lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4KICAgICAgPC9kaXY+
CgogICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIgdHlwZT0ic3VibWl0IiBpZD0iZC1z
YXZlIj7kv53lrZjotYTmlpnkv67mlLk8L2J1dHRvbj4KICAgIDwvZm9ybT4KCiAgICA8ZGl2IGNs
YXNzPSJkYW5nZXItem9uZSIgaWQ9ImQtZGFuZ2VyLXpvbmUiPgogICAgICA8ZGl2IGNsYXNzPSJ2
LXN1YiIgc3R5bGU9ImZvbnQtd2VpZ2h0OjYwMDtjb2xvcjp2YXIoLS10ZXh0KSI+6LSm5Y+35LiO
5Yet6K+B5pON5L2cPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImhlbHAiIHN0eWxlPSJtYXJnaW4t
dG9wOi00cHgiPumHjee9ruWQjuaXp+iuoumYhemTvuaOpeS4juaXp+iKgueCueWvhueggeWQjOaX
tuS9nOW6n++8jOWkluS6uuWwhueri+WIu+aWree9keOAgjwvZGl2PgogICAgICA8YnV0dG9uIGNs
YXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtcmVzZXQtYnRuIj7ph43nva7orqLpmIXk
uI7lr4bnoIE8L2J1dHRvbj4KICAgICAgPGRpdiBjbGFzcz0iZGFuZ2VyLXJvdyI+CiAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLXRvZ2dsZS1idG4iPuWB
nOeUqOivpeeUqOaItzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBkYW5n
ZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZGVsZXRlLWJ0biI+5Yig6Zmk6K+l55So5oi3PC9idXR0
b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9hc2lkZT4KCiAgPCEtLSBDcmVhdGUgVXNl
ciBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iY3JlYXRlLWRpYWxvZyI+CiAgICA8Zm9ybSBjbGFz
cz0iZGlhbG9nLWJvZHkiIGlkPSJjcmVhdGUtZm9ybSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9n
LXRpdGxlIj7mlrDlu7rnlKjmiLc8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiPuWI
m+W7uuaIkOWKn+WQjuS8muiHquWKqOeUn+aIkOeLrOeri+iuoumYheWcsOWdgOOAgUh5c3Rlcmlh
MiDkuI4gVFVJQyDnq6/lj6PjgII8L3A+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAg
ICA8bGFiZWwgZm9yPSJjLXVzZXJuYW1lIj7nlKjmiLflkI08L2xhYmVsPgogICAgICAgIDxpbnB1
dCBjbGFzcz0iaW5wdXQiIGlkPSJjLXVzZXJuYW1lIiBtYXhsZW5ndGg9IjMyIiBwYXR0ZXJuPSJb
QS1aYS16MC05X1wtXXsxLDMyfSIgYXV0b2NvbXBsZXRlPSJvZmYiIHBsYWNlaG9sZGVyPSLkvovl
poIgYWxpY2UiIHJlcXVpcmVkPgogICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPuWPquiDveWMheWQ
q+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+espu+8iDHigJMzMiDkvY3vvInj
gII8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8
bGFiZWwgZm9yPSJjLXF1b3RhIj7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP
77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy1xdW90YSIgdHlw
ZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9IjAuMSIgdmFsdWU9IjEwMCIgaW5wdXRtb2RlPSJkZWNp
bWFsIiByZXF1aXJlZD4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAg
ICAgICA8bGFiZWwgZm9yPSJjLW5vdGUiPuWkh+azqO+8iOWPr+mAie+8jOacgOWkmiA2NCDlrZfv
vIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLW5vdGUiIG1heGxl
bmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAgICA8L2Rp
dj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtbW9kZSI+
6K6i6ZiF5qih5byPPC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImMt
bW9kZSI+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJjYW1wdXMiPuagoeWbreWFjea1ge+8iOS8
mOWFiCBJUHY2ICsgUVEv5b6u5L+h5YiG5rWB77yJPC9vcHRpb24+CiAgICAgICAgICA8b3B0aW9u
IHZhbHVlPSJub3JtYWwiPuW4uOinhOWIhua1ge+8iOWFqOiKgueCuSArIOWbveWGheebtOi/ni/l
m73lpJbku6PnkIbvvIk8L29wdGlvbj4KICAgICAgICA8L3NlbGVjdD4KICAgICAgPC9kaXY+CiAg
ICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLWV4cCI+5Yiw5pyf
5pel5pyf77yI5Y+v6YCJ77yM5YyX5Lqs5pe26Ze0IFVUQys477yM5ZCr5b2T5aSp77yJPC9sYWJl
bD4KICAgICAgICA8ZGl2IGNsYXNzPSJpbnB1dC1yb3ciPgogICAgICAgICAgPGlucHV0IGNsYXNz
PSJpbnB1dCBkYXRlLXRyaWdnZXIiIGlkPSJjLWV4cCIgdHlwZT0idGV4dCIgcmVhZG9ubHkgcGxh
Y2Vob2xkZXI9IuawuOS4jei/h+acn++8iOeCueWHu+mAieaLqeaXpeacn++8iSIgYXV0b2NvbXBs
ZXRlPSJvZmYiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24i
IGlkPSJjLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwv
ZGl2PgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9ImNyZWF0ZS1kaWFsb2ciPuWPlua2
iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJt
aXQiIGlkPSJjLXN1Ym1pdCI+5Yib5bu655So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAg
PC9mb3JtPgogIDwvZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIENvbmZpcm1hdGlv
biBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0icmVzZXQtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9
ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPumHjee9ruiuoumY
heS4juWvhueggTwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJlc2V0LWNv
cHkiPjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0
b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJyZXNldC1kaWFsb2ciPuWP
lua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5cGU9ImJ1
dHRvbiIgaWQ9InJlc2V0LWNvbmZpcm0iPuehruiupOmHjee9rjwvYnV0dG9uPgogICAgICA8L2Rp
dj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIFJlc3Vs
dCBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0icmVzZXQtcmVzdWx0LWRpYWxvZyI+CiAgICA8ZGl2
IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDo
rqLpmIXlt7LnlJ/miJA8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJyZXNl
dC1yZXN1bHQtY29weSI+5pen6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB5bey56uL5Y2z5aSx
5pWI77yM6K+35bCG5LiL5pa55paw6K6i6ZiF5Zyw5Z2A5Y+R57uZ55So5oi344CCPC9wPgogICAg
ICA8ZGl2IGNsYXNzPSJtb25vLWJveCIgaWQ9InJlc2V0LXJlc3VsdC11cmwiPjwvZGl2PgogICAg
ICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9InJlc2V0LXJlc3VsdC1kaWFsb2ciPuWFs+mXrTwv
YnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJidXR0b24i
IGlkPSJyZXNldC1yZXN1bHQtY29weS1idG4iPuWkjeWItuaWsOiuoumYhTwvYnV0dG9uPgogICAg
ICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0tIERlbGV0ZSBDb25maXJtYXRp
b24gRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImRlbGV0ZS1kaWFsb2ciPgogICAgPGRpdiBjbGFz
cz0iZGlhbG9nLWJvZHkiPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5Yig6Zmk55So
5oi3PC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0iZGVsZXRlLWNvcHkiPjwv
cD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJkZWxldGUtZGlhbG9nIj7lj5bmtog8
L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gZGFuZ2VyIiB0eXBlPSJidXR0b24i
IGlkPSJkZWxldGUtY29uZmlybSI+56Gu6K6k5Yig6ZmkPC9idXR0b24+CiAgICAgIDwvZGl2Pgog
ICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gSW1wb3J0IERpcmVjdCBSdWxlcyBEaWFsb2cg
LS0+CiAgPGRpYWxvZyBpZD0iaW1wb3J0LWRpYWxvZyIgc3R5bGU9IndpZHRoOm1pbig0ODBweCwg
Y2FsYygxMDAlIC0gMjhweCkpIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAg
PGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2Fs
aWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRs
ZSIgaWQ9ImltcC10aXRsZSI+5a+85YWl55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo5YiG57uE77yJ
PC9oMj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1j
bG9zZT0iaW1wb3J0LWRpYWxvZyI+5YWz6ZetPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgICA8
cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJpbXAtZGVzYyI+5pSv5oyB5LiA5qyh5a+85YWl5YWo
6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb5YiG57uE5ZCN
5Y+v5aGr5Lit5paH5oiW6Iux5paHIElE77yM55yB55Wl5YiG57uE5pe26buY6K6k5b2S5YWl5b2T
5YmN5YiG57uE44CCPC9wPgogICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjhweCI+
CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5jc3bvvIjm
jqjojZAgwrcg6Leo5YiG57uE5YWo6YeP5qC85byP77yJPC9zdHJvbmc+CiAgICAgICAgICA8ZGl2
IGNsYXNzPSJzaXRlLWRvbWFpbiIgc3R5bGU9Im1hcmdpbi10b3A6M3B4Ij5ncm91cCxkb21haW4s
bGFiZWwsZW5hYmxlZDxicj7kuK3mloforrrmloflupMsaHR0cHM6Ly93d3cuY25raS5uZXQs5Lit
5Zu955+l572RLDE8YnI+Y3VzdG9tLGxpYi5uZXUuZWR1LmNuLOS4nOWMl+Wkp+WtpuWbvuS5pumm
hiwxPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAg
ICAgICAgICA8c3Ryb25nPi5qc29u77yI5pys5o6n5Yi25Y+w44CM5a+85Ye6IEpTT07jgI3lhajp
h4/lpIfku73vvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBz
dHlsZT0ibWFyZ2luLXRvcDozcHgiPuWMheWQqyA0IOS4quWIhue7hOeahOmihOiuvuW8gOWFs+eK
tuaAgeS4juWFqOmDqOaWsOWinuinhOWIme+8jOWPr+ebtOaOpeS4gOmUruWbnuWvvDwvZGl2Pgog
ICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9ImltcC1ib3giPgogICAgICAgICAgPHN0
cm9uZz4ueWFtbCAvIC55bWzvvIhDbGFzaCDop4TliJnmlofku7bvvIzlvZLlhaXlvZPliY3liIbn
u4TvvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0i
bWFyZ2luLXRvcDozcHgiPi0gRE9NQUlOLVNVRkZJWCxjbmtpLm5ldDxicj4tIERPTUFJTixpZWVl
eHBsb3JlLmllZWUub3JnPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8
bGFiZWwgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweDtmb250
LXNpemU6MTJweDtjb2xvcjp2YXIoLS10ZXh0KTtjdXJzb3I6cG9pbnRlcjtwYWRkaW5nOjhweCAx
MHB4O2JvcmRlci1yYWRpdXM6MTBweDtiYWNrZ3JvdW5kOnZhcigtLXN1cmZhY2UtMikiPgogICAg
ICAgIDxpbnB1dCB0eXBlPSJjaGVja2JveCIgaWQ9ImltcC1vdmVyd3JpdGUiIHN0eWxlPSJ3aWR0
aDoxNXB4O2hlaWdodDoxNXB4O21hcmdpbjowO2FjY2VudC1jb2xvcjp2YXIoLS1hY2NlbnQpIj4K
ICAgICAgICA8c3Bhbj48c3Ryb25nPuimhueblueOsOacieaWsOWinuinhOWIme+8iOaVtOacuui/
mOWOn++8iTwvc3Ryb25nPjxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImRpc3BsYXk6YmxvY2s7
Zm9udC1zaXplOjExcHgiPuS4jeWLvumAieWImeWinumHj+WQiOW5tuW5tuabtOaWsOWQjOWfn+WQ
jeadoeebru+8m+WLvumAieWwhua4heepuuWOn+acieaWsOWinuinhOWImeW5tuaMieaWh+S7tui/
mOWOnzwvc3Bhbj48L3NwYW4+CiAgICAgIDwvbGFiZWw+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxv
Zy1hY3Rpb25zIiBzdHlsZT0ianVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW4iPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iaW1wLWNzdi10cGwtYnRu
Ij7kuIvovb0gQ1NWIOaooeadvzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBw
cmltYXJ5IHNtIiB0eXBlPSJidXR0b24iIGlkPSJpbXAtcGljay1maWxlLWJ0biI+6YCJ5oup5paH
5Lu25a+85YWlPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+Cgog
IDxkaXYgY2xhc3M9InRvYXN0IiBpZD0idG9hc3QiIGFyaWEtbGl2ZT0icG9saXRlIj48L2Rpdj4K
CiAgPHNjcmlwdD4KICAgICgoKSA9PiB7CiAgICAgICd1c2Ugc3RyaWN0JzsKCiAgICAgIGNvbnN0
ICQgPSBzZWwgPT4gZG9jdW1lbnQucXVlcnlTZWxlY3RvcihzZWwpOwogICAgICBjb25zdCAkJCA9
IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNlbGVjdG9yQWxsKHNlbCk7CgogICAgICBjb25zdCBjYXJk
c0JveCA9ICQoJyNjYXJkcy1ib3gnKTsKICAgICAgY29uc3QgdGFibGVCb3ggPSAkKCcjdGFibGUt
Ym94Jyk7CiAgICAgIGNvbnN0IHRhYmxlQm9keSA9ICQoJyN0YWJsZS1ib2R5Jyk7CiAgICAgIGNv
bnN0IGRyYXdlck1hc2sgPSAkKCcjZHJhd2VyLW1hc2snKTsKICAgICAgY29uc3QgZHJhd2VyID0g
JCgnI2RyYXdlcicpOwogICAgICBjb25zdCBjcmVhdGVEaWFsb2cgPSAkKCcjY3JlYXRlLWRpYWxv
ZycpOwogICAgICBjb25zdCByZXNldERpYWxvZyA9ICQoJyNyZXNldC1kaWFsb2cnKTsKICAgICAg
Y29uc3QgcmVzZXRSZXN1bHREaWFsb2cgPSAkKCcjcmVzZXQtcmVzdWx0LWRpYWxvZycpOwogICAg
ICBjb25zdCBkZWxldGVEaWFsb2cgPSAkKCcjZGVsZXRlLWRpYWxvZycpOwogICAgICBjb25zdCBp
bXBvcnREaWFsb2cgPSAkKCcjaW1wb3J0LWRpYWxvZycpOwogICAgICBjb25zdCBydWxlc05hdiA9
ICQoJyNydWxlcy1uYXYnKTsKICAgICAgY29uc3QgcnVsZXNEZXRhaWwgPSAkKCcjcnVsZXMtZGV0
YWlsJyk7CgogICAgICBjb25zdCBzdGF0ZSA9IHsKICAgICAgICB1c2VyczogW10sCiAgICAgICAg
dG9kYXlDbjogJycsCiAgICAgICAgYWN0aXZlVGFiOiAnbWFpbicsCiAgICAgICAgdmlld01vZGU6
ICdjYXJkJywKICAgICAgICBkcmF3ZXJVc2VyOiBudWxsLAogICAgICAgIHJlc2V0UmVzdWx0VXJs
OiAnJywKICAgICAgICBidXN5OiBmYWxzZSwKICAgICAgICBsb2FkaW5nOiBmYWxzZSwKICAgICAg
ICBzeXNMb2FkaW5nOiBmYWxzZSwKICAgICAgICBzaWduYXR1cmU6ICcnLAogICAgICAgIHVzZXJz
RGlyZWN0U2lnOiAnJywKICAgICAgICBzZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwKICAgICAgICBz
ZXR0aW5nc0RpcnR5OiBmYWxzZSwKICAgICAgICBhdXRvRGlzYWJsZTogZmFsc2UsCiAgICAgICAg
d2F2ZTogQXJyYXkoNjApLmZpbGwoMCksCiAgICAgICAgaGlzdFVzZXI6ICcnLAogICAgICAgIGhp
c3RVc2VyU2lnOiAnJywKICAgICAgICBoaXN0TG9hZGluZzogZmFsc2UsCiAgICAgICAgaGlzdFNl
cmllczogW10sCiAgICAgICAgZHJMb2FkZWQ6IGZhbHNlLAogICAgICAgIGRyTG9hZGluZzogZmFs
c2UsCiAgICAgICAgZHJTYXZpbmc6IGZhbHNlLAogICAgICAgIGRyQ2hlY2tpbmc6IGZhbHNlLAog
ICAgICAgIGRyQ2hlY2tzOiB7fSwKICAgICAgICBkckFjdGl2ZUNhdDogJ2NuX3BhcGVycycsCiAg
ICAgICAgZHJEYXRhOiB7CiAgICAgICAgICBwcmVzZXRzOiB7fSwKICAgICAgICAgIGVuYWJsZWRf
Z3JvdXBzOiBbJ2N1c3RvbSddLAogICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogW10sCiAgICAg
ICAgICBjdXN0b21fZW50cmllczogW10sCiAgICAgICAgICBhbGxfZ3JvdXBzOiBbJ2NuX3BhcGVy
cycsICdlbl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0b20nXQogICAgICAgIH0KICAg
ICAgfTsKCiAgICAgIGxldCB0b2FzdFRpbWVyID0gbnVsbDsKCiAgICAgIC8qIFRoZW1lIHBlcnNp
c3RlbmNlICovCiAgICAgIGZ1bmN0aW9uIGFwcGx5VGhlbWUodGhlbWUpIHsKICAgICAgICBjb25z
dCBpc0RhcmsgPSB0aGVtZSA9PT0gJ2RhcmsnOwogICAgICAgIGlmIChpc0RhcmspIGRvY3VtZW50
LmRvY3VtZW50RWxlbWVudC5zZXRBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUnLCAnZGFyaycpOwogICAg
ICAgIGVsc2UgZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LnJlbW92ZUF0dHJpYnV0ZSgnZGF0YS10
aGVtZScpOwogICAgICAgICQoJyN0aGVtZS1idG4nKS50ZXh0Q29udGVudCA9IGlzRGFyayA/ICfm
tYXoibInIDogJ+a3seiJsic7CiAgICAgICAgdHJ5IHsgbG9jYWxTdG9yYWdlLnNldEl0ZW0oJ3Ni
X2FkbWluX3RoZW1lJywgaXNEYXJrID8gJ2RhcmsnIDogJ2xpZ2h0Jyk7IH0gY2F0Y2ggKF8pIHt9
CiAgICAgIH0KICAgICAgdHJ5IHsKICAgICAgICBhcHBseVRoZW1lKGxvY2FsU3RvcmFnZS5nZXRJ
dGVtKCdzYl9hZG1pbl90aGVtZScpID09PSAnZGFyaycgPyAnZGFyaycgOiAnbGlnaHQnKTsKICAg
ICAgfSBjYXRjaCAoXykgewogICAgICAgIGFwcGx5VGhlbWUoJ2xpZ2h0Jyk7CiAgICAgIH0KICAg
ICAgJCgnI3RoZW1lLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAg
ICAgIGNvbnN0IGlzRGFyayA9IGRvY3VtZW50LmRvY3VtZW50RWxlbWVudC5nZXRBdHRyaWJ1dGUo
J2RhdGEtdGhlbWUnKSA9PT0gJ2RhcmsnOwogICAgICAgIGFwcGx5VGhlbWUoaXNEYXJrID8gJ2xp
Z2h0JyA6ICdkYXJrJyk7CiAgICAgIH0pOwogICAgICAkKCcjbG9nb3V0LWJ0bicpLmFkZEV2ZW50
TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIHRyeSB7CiAgICAgICAgICBh
d2FpdCByZXF1ZXN0KCcvbG9nb3V0JywgeyBtZXRob2Q6ICdQT1NUJywgYm9keTogJ3t9JyB9KTsK
ICAgICAgICAgIHRvYXN0KCflt7LpgIDlh7rlvZPliY3mtY/op4jlmajkvJror50nKTsKICAgICAg
ICAgIHNldFRpbWVvdXQoKCkgPT4gbG9jYXRpb24ucmVsb2FkKCksIDQwMCk7CiAgICAgICAgfSBj
YXRjaCAoZXJyKSB7CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAg
fQogICAgICB9KTsKCiAgICAgIC8qIFRhYiBuYXZpZ2F0aW9uICovCiAgICAgIGZ1bmN0aW9uIHN3
aXRjaFRhYih0YWJJZCkgewogICAgICAgIHN0YXRlLmFjdGl2ZVRhYiA9IHRhYklkOwogICAgICAg
ICQkKCcucGlsbC10YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uY2xhc3NMaXN0LnRvZ2dsZSgnYWN0
aXZlJywgYnRuLmRhdGFzZXQudGFiID09PSB0YWJJZCkpOwogICAgICAgICQkKCcudmlldycpLmZv
ckVhY2godmlldyA9PiB2aWV3LmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIHZpZXcuaWQgPT09
IGB0YWItJHt0YWJJZH1gKSk7CiAgICAgICAgaWYgKHRhYklkID09PSAncnVsZXMnKSB7CiAgICAg
ICAgICBpZiAoIXN0YXRlLmRyTG9hZGVkKSBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIGVs
c2UgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgJCQoJy5waWxs
LXRhYicpLmZvckVhY2goYnRuID0+IGJ0bi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+
IHN3aXRjaFRhYihidG4uZGF0YXNldC50YWIpKSk7CiAgICAgICQoJyNnb3RvLXNldHRpbmdzLWJ0
bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc3dpdGNoVGFiKCdzZXR0aW5ncycp
KTsKCiAgICAgIC8qIEhlbHBlcnMgKi8KICAgICAgY29uc3QgZXNjYXBlSHRtbCA9IHZhbCA9PiBT
dHJpbmcodmFsID8/ICcnKS5yZXBsYWNlKC9bJjw+IiddL2csIGNoID0+ICgKICAgICAgICB7ICcm
JzogJyZhbXA7JywgJzwnOiAnJmx0OycsICc+JzogJyZndDsnLCAnIic6ICcmcXVvdDsnLCAiJyI6
ICcmIzM5OycgfVtjaF0KICAgICAgKSk7CgogICAgICBmdW5jdGlvbiBmb3JtYXRCeXRlcyh2YWwp
IHsKICAgICAgICBjb25zdCBieXRlcyA9IE51bWJlcih2YWwgfHwgMCk7CiAgICAgICAgY29uc3Qg
dW5pdHMgPSBbJ0InLCAnS0InLCAnTUInLCAnR0InLCAnVEInXTsKICAgICAgICBpZiAoIU51bWJl
ci5pc0Zpbml0ZShieXRlcykgfHwgYnl0ZXMgPD0gMCkgcmV0dXJuICcwIEInOwogICAgICAgIGNv
bnN0IGlkeCA9IE1hdGgubWluKE1hdGguZmxvb3IoTWF0aC5sb2coYnl0ZXMpIC8gTWF0aC5sb2co
MTAyNCkpLCB1bml0cy5sZW5ndGggLSAxKTsKICAgICAgICByZXR1cm4gYCR7KGJ5dGVzIC8gKDEw
MjQgKiogaWR4KSkudG9GaXhlZChpZHggPCAzID8gMSA6IDIpfSAke3VuaXRzW2lkeF19YDsKICAg
ICAgfQoKICAgICAgZnVuY3Rpb24gZm9ybWF0U3BlZWQodmFsKSB7CiAgICAgICAgaWYgKHZhbCA9
PT0gbnVsbCB8fCB2YWwgPT09IHVuZGVmaW5lZCkgcmV0dXJuICfigJQnOwogICAgICAgIGNvbnN0
IGJwcyA9IE51bWJlcih2YWwpOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKGJwcykgfHwg
YnBzIDwgMCkgcmV0dXJuICfigJQnOwogICAgICAgIGlmIChicHMgPCAxMDI0KSByZXR1cm4gYCR7
TWF0aC5yb3VuZChicHMpfSBCL3NgOwogICAgICAgIHJldHVybiBgJHtmb3JtYXRCeXRlcyhicHMp
fS9zYDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0VG9kYXlDbigpIHsKICAgICAgICBpZiAo
c3RhdGUudG9kYXlDbiAmJiAvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVzdChzdGF0ZS50b2RheUNu
KSkgcmV0dXJuIHN0YXRlLnRvZGF5Q247CiAgICAgICAgcmV0dXJuIG5ldyBEYXRlKERhdGUubm93
KCkgKyA4ICogMzYwMCAqIDEwMDApLnRvSVNPU3RyaW5nKCkuc2xpY2UoMCwgMTApOwogICAgICB9
CgogICAgICBmdW5jdGlvbiBwYXJzZVltZFV0YyhzdHIpIHsKICAgICAgICBjb25zdCBtID0gL14o
XGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcnKTsKICAgICAgICBpZiAoIW0p
IHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBEYXRlLlVUQyhOdW1iZXIobVsxXSksIE51bWJl
cihtWzJdKSAtIDEsIE51bWJlcihtWzNdKSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGV4cGly
eUJhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuaXNfYWRtaW4gfHwgIXVzZXIuZXhw
aXJlc19hdCkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IGV4cE1zID0gcGFyc2VZbWRVdGModXNl
ci5leHBpcmVzX2F0KTsKICAgICAgICBjb25zdCB0b2RheU1zID0gcGFyc2VZbWRVdGMoZ2V0VG9k
YXlDbigpKTsKICAgICAgICBpZiAoZXhwTXMgPT09IG51bGwgfHwgdG9kYXlNcyA9PT0gbnVsbCkg
ewogICAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAke2VzY2FwZUh0
bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICB9CiAgICAgICAgY29uc3QgZGF5
cyA9IE1hdGgucm91bmQoKGV4cE1zIC0gdG9kYXlNcykgLyA4NjQwMDAwMCk7CiAgICAgICAgaWYg
KGRheXMgPCAwKSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBkYW5nZXIiPuW3sui/h+acnyAk
e2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICBpZiAoZGF5cyA9
PT0gMCkgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ugd2FybiI+5LuK5pel5Yiw5pyfICR7ZXNj
YXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIGlmIChkYXlzIDw9IDcp
IHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIHdhcm4iPiR7ZXNjYXBlSHRtbCh1c2VyLmV4cGly
ZXNfYXQpfSDCtyDliakke2RheXN95aSpPC9zcGFuPmA7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBj
bGFzcz0iYmFkZ2UiPuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+
YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc3RhdHVzQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAg
ICBpZiAodXNlci5lbmFibGVkKSByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBnb29kIj7lkK/n
lKjkuK08L3NwYW4+JzsKICAgICAgICBjb25zdCByZWFzb25NYXAgPSB7IG1hbnVhbDogJ+aJi+WK
qOWBnOeUqCcsIHF1b3RhOiAn6LaF6aKd5YGc55SoJywgZXhwaXJlZDogJ+WIsOacn+WBnOeUqCcg
fTsKICAgICAgICBjb25zdCBsYWJlbCA9IHJlYXNvbk1hcFt1c2VyLmRpc2FibGVkX3JlYXNvbl0g
fHwgJ+W3suWBnOeUqCc7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UgZGFuZ2Vy
Ij4ke2xhYmVsfTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBtb2RlQmFkZ2VIdG1s
KHVzZXIpIHsKICAgICAgICBpZiAodXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcpIHJldHVybiAn
PHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCI+5bi46KeE5YiG5rWBPC9zcGFuPic7CiAgICAgICAg
cmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UiPuagoeWbreWFjea1gTwvc3Bhbj4nOwogICAgICB9
CgogICAgICBmdW5jdGlvbiBwb3J0c1RleHQodXNlcikgewogICAgICAgIGNvbnN0IHBhcnRzID0g
W2BIeTIgJHt1c2VyLmh5c3RlcmlhMl9wb3J0fWBdOwogICAgICAgIGlmICh1c2VyLnR1aWNfcG9y
dCkgcGFydHMucHVzaChgVFVJQyAke3VzZXIudHVpY19wb3J0fWApOwogICAgICAgIHJldHVybiBw
YXJ0cy5qb2luKCcgwrcgJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHF1b3RhUGFydHModXNl
cikgewogICAgICAgIGNvbnN0IHRvdGFsID0gTnVtYmVyKHVzZXIuZGlzcGxheV90b3RhbF9ieXRl
cyB8fCAwKTsKICAgICAgICBjb25zdCB1c2VkID0gTnVtYmVyKHVzZXIuZGlzcGxheV91c2VkX2J5
dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHBjdCA9IHRvdGFsID4gMCA/IE1hdGgubWluKDEwMCwg
KHVzZWQgLyB0b3RhbCkgKiAxMDApIDogMDsKICAgICAgICBjb25zdCBsZXZlbCA9IHBjdCA+PSAx
MDAgPyAnZGFuZ2VyJyA6IHBjdCA+PSA4MCA/ICd3YXJuJyA6ICcnOwogICAgICAgIHJldHVybiB7
IHRvdGFsLCB1c2VkLCBwY3QsIGxldmVsIH07CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHRvYXN0
KG1zZywgaXNFcnJvciA9IGZhbHNlKSB7CiAgICAgICAgY29uc3QgZWwgPSAkKCcjdG9hc3QnKTsK
ICAgICAgICBlbC50ZXh0Q29udGVudCA9IG1zZzsKICAgICAgICBlbC5jbGFzc05hbWUgPSBgdG9h
c3Qgc2hvdyR7aXNFcnJvciA/ICcgZXJyb3InIDogJyd9YDsKICAgICAgICBjbGVhclRpbWVvdXQo
dG9hc3RUaW1lcik7CiAgICAgICAgdG9hc3RUaW1lciA9IHNldFRpbWVvdXQoKCkgPT4geyBlbC5j
bGFzc05hbWUgPSAndG9hc3QnOyB9LCAyODAwKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc2V0
RXJyb3IobXNnID0gJycpIHsKICAgICAgICBjb25zdCBwYW5lbCA9ICQoJyNlcnJvci1wYW5lbCcp
OwogICAgICAgIGNvbnN0IGRvdCA9ICQoJyNjb25uLWRvdCcpOwogICAgICAgIHBhbmVsLnRleHRD
b250ZW50ID0gbXNnOwogICAgICAgIHBhbmVsLnN0eWxlLmRpc3BsYXkgPSBtc2cgPyAnYmxvY2sn
IDogJ25vbmUnOwogICAgICAgIGRvdC5jbGFzc0xpc3QudG9nZ2xlKCdlcnJvcicsIEJvb2xlYW4o
bXNnKSk7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGNvcHlUZXh0KHRleHQsIHN1Y2Nl
c3NNc2cpIHsKICAgICAgICB0cnkgewogICAgICAgICAgaWYgKG5hdmlnYXRvci5jbGlwYm9hcmQg
JiYgbmF2aWdhdG9yLmNsaXBib2FyZC53cml0ZVRleHQpIHsKICAgICAgICAgICAgYXdhaXQgbmF2
aWdhdG9yLmNsaXBib2FyZC53cml0ZVRleHQodGV4dCk7CiAgICAgICAgICB9IGVsc2UgewogICAg
ICAgICAgICB0aHJvdyBuZXcgRXJyb3IoJ2ZhbGxiYWNrJyk7CiAgICAgICAgICB9CiAgICAgICAg
ICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1
ZTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBjb25z
dCBhcmVhID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgndGV4dGFyZWEnKTsKICAgICAgICAgICAg
YXJlYS52YWx1ZSA9IHRleHQ7CiAgICAgICAgICAgIGFyZWEuc3R5bGUucG9zaXRpb24gPSAnZml4
ZWQnOwogICAgICAgICAgICBhcmVhLnN0eWxlLm9wYWNpdHkgPSAnMCc7CiAgICAgICAgICAgIGRv
Y3VtZW50LmJvZHkuYXBwZW5kQ2hpbGQoYXJlYSk7CiAgICAgICAgICAgIGFyZWEuc2VsZWN0KCk7
CiAgICAgICAgICAgIGRvY3VtZW50LmV4ZWNDb21tYW5kKCdjb3B5Jyk7CiAgICAgICAgICAgIGFy
ZWEucmVtb3ZlKCk7CiAgICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNn
KTsKICAgICAgICAgICAgcmV0dXJuIHRydWU7CiAgICAgICAgICB9IGNhdGNoIChfXykgewogICAg
ICAgICAgICB0b2FzdCgn5aSN5Yi25aSx6LSl77yM6K+35omL5Yqo5aSN5Yi2JywgdHJ1ZSk7CiAg
ICAgICAgICAgIHJldHVybiBmYWxzZTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0KCiAg
ICAgIGFzeW5jIGZ1bmN0aW9uIHJlcXVlc3QocGF0aCwgb3B0aW9ucyA9IHt9KSB7CiAgICAgICAg
Y29uc3QgaGVhZGVycyA9IHsgQWNjZXB0OiAnYXBwbGljYXRpb24vanNvbicsIC4uLihvcHRpb25z
LmhlYWRlcnMgfHwge30pIH07CiAgICAgICAgaWYgKG9wdGlvbnMubWV0aG9kICYmIG9wdGlvbnMu
bWV0aG9kICE9PSAnR0VUJykgewogICAgICAgICAgaGVhZGVyc1snWC1TQi1BZG1pbiddID0gJzEn
OwogICAgICAgICAgaGVhZGVyc1snQ29udGVudC1UeXBlJ10gPSAnYXBwbGljYXRpb24vanNvbic7
CiAgICAgICAgfQogICAgICAgIGNvbnN0IHJlc3AgPSBhd2FpdCBmZXRjaChgL2FkbWluL2FwaSR7
cGF0aH1gLCB7CiAgICAgICAgICBjYWNoZTogJ25vLXN0b3JlJywKICAgICAgICAgIGNyZWRlbnRp
YWxzOiAnc2FtZS1vcmlnaW4nLAogICAgICAgICAgLi4ub3B0aW9ucywKICAgICAgICAgIGhlYWRl
cnMKICAgICAgICB9KTsKICAgICAgICBsZXQgZGF0YSA9IHt9OwogICAgICAgIHRyeSB7IGRhdGEg
PSBhd2FpdCByZXNwLmpzb24oKTsgfSBjYXRjaCAoXykge30KICAgICAgICBpZiAoIXJlc3Aub2sp
IHRocm93IG5ldyBFcnJvcihkYXRhLmVycm9yIHx8IGDor7fmsYLlpLHotKXvvIgke3Jlc3Auc3Rh
dHVzfe+8iWApOwogICAgICAgIHJldHVybiBkYXRhOwogICAgICB9CgogICAgICAvKiBSZW5kZXIg
NjAtc2Vjb25kIFdhdmVmb3JtIFNWRyAqLwogICAgICBmdW5jdGlvbiBkcmF3V2F2ZSgpIHsKICAg
ICAgICBjb25zdCBzdmcgPSAkKCcjbWluaS13YXZlJyk7CiAgICAgICAgY29uc3QgdyA9IDQ4MCwg
aCA9IDU4LCBwYWRUb3AgPSA2LCBwYWRCb3QgPSA0OwogICAgICAgIGNvbnN0IHBlYWsgPSBNYXRo
Lm1heCgxMDI0LCAuLi5zdGF0ZS53YXZlKTsKICAgICAgICBjb25zdCBwdHMgPSBzdGF0ZS53YXZl
Lm1hcCgodiwgaSkgPT4gewogICAgICAgICAgY29uc3QgeCA9IChpICogdyAvIChzdGF0ZS53YXZl
Lmxlbmd0aCAtIDEpKS50b0ZpeGVkKDEpOwogICAgICAgICAgY29uc3QgeSA9IChoIC0gcGFkQm90
IC0gKE1hdGgubWF4KDAsIHYpIC8gcGVhaykgKiAoaCAtIHBhZFRvcCAtIHBhZEJvdCkpLnRvRml4
ZWQoMSk7CiAgICAgICAgICByZXR1cm4gW3gsIHldOwogICAgICAgIH0pOwogICAgICAgIGNvbnN0
IGQgPSBwdHMubWFwKChwLCBpKSA9PiBgJHtpID8gJ0wnIDogJ00nfSR7cFswXX0sJHtwWzFdfWAp
LmpvaW4oJyAnKTsKICAgICAgICBjb25zdCBhcmVhID0gYCR7ZH0gTCR7d30sJHtofSBMMCwke2h9
IFpgOwogICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgPHBhdGggZD0iJHthcmVhfSIgZmlsbD0idmFy
KC0tYWNjZW50KSIgb3BhY2l0eT0iMC4xMiIvPjxwYXRoIGQ9IiR7ZH0iIGZpbGw9Im5vbmUiIHN0
cm9rZT0idmFyKC0tYWNjZW50KSIgc3Ryb2tlLXdpZHRoPSIyIiBzdHJva2UtbGluZWNhcD0icm91
bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiLz5gOwogICAgICAgIGNvbnN0IG1heE9ic2VydmVk
ID0gTWF0aC5tYXgoLi4uc3RhdGUud2F2ZSk7CiAgICAgICAgJCgnI3dhdmUtbWV0YScpLnRleHRD
b250ZW50ID0gYOWFqOS9k+eUqOaIt+S4iuS8oOS4juS4i+i9veWQiOiuoSDCtyA2MOenkuWzsOWA
vCAke2Zvcm1hdFNwZWVkKG1heE9ic2VydmVkKX1gOwogICAgICB9CgogICAgICAvKiAzMC1kYXkg
RGFpbHkgVHJhZmZpYyBIaXN0b3J5IFNWRyBCYXIgQ2hhcnQgKDYwcyBwb2xsaW5nKSAqLwogICAg
ICBmdW5jdGlvbiBzeW5jSGlzdG9yeVVzZXJPcHRpb25zKCkgewogICAgICAgIGNvbnN0IHNlbGVj
dCA9ICQoJyNoaXN0LXVzZXItc2VsZWN0Jyk7CiAgICAgICAgY29uc3Qgc2lnID0gc3RhdGUudXNl
cnMubWFwKHUgPT4gYCR7dS51c2VybmFtZX06JHt1Lm5vdGUgfHwgJyd9YCkuam9pbignfCcpOwog
ICAgICAgIGlmIChzaWcgPT09IHN0YXRlLmhpc3RVc2VyU2lnKSByZXR1cm47CiAgICAgICAgc3Rh
dGUuaGlzdFVzZXJTaWcgPSBzaWc7CiAgICAgICAgY29uc3QgcHJldiA9IHN0YXRlLmhpc3RVc2Vy
OwogICAgICAgIGNvbnN0IHN0aWxsRXhpc3RzID0gIXByZXYgfHwgc3RhdGUudXNlcnMuc29tZSh1
ID0+IHUudXNlcm5hbWUgPT09IHByZXYpOwogICAgICAgIGNvbnN0IG5leHRWYWwgPSBzdGlsbEV4
aXN0cyA/IHByZXYgOiAnJzsKICAgICAgICBzZWxlY3QuaW5uZXJIVE1MID0gJzxvcHRpb24gdmFs
dWU9IiI+5YWo5pyN5oC76K6hPC9vcHRpb24+JyArIHN0YXRlLnVzZXJzLm1hcCh1ID0+IHsKICAg
ICAgICAgIGNvbnN0IGxhYmVsID0gdS5ub3RlID8gYCR7dS51c2VybmFtZX3vvIgke3Uubm90ZX3v
vIlgIDogdS51c2VybmFtZTsKICAgICAgICAgIHJldHVybiBgPG9wdGlvbiB2YWx1ZT0iJHtlc2Nh
cGVIdG1sKHUudXNlcm5hbWUpfSI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L29wdGlvbj5gOwogICAg
ICAgIH0pLmpvaW4oJycpOwogICAgICAgIHN0YXRlLmhpc3RVc2VyID0gbmV4dFZhbDsKICAgICAg
ICBzZWxlY3QudmFsdWUgPSBuZXh0VmFsOwogICAgICAgIGlmICghc3RpbGxFeGlzdHMpIGxvYWRI
aXN0b3J5KCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlckhpc3RvcnlDaGFydChkYXRh
KSB7CiAgICAgICAgY29uc3Qgc2VyaWVzID0gQXJyYXkuaXNBcnJheShkYXRhLnNlcmllcykgPyBk
YXRhLnNlcmllcyA6IFtdOwogICAgICAgIHN0YXRlLmhpc3RTZXJpZXMgPSBzZXJpZXM7CiAgICAg
ICAgJCgnI2hpc3QtdG90YWwtYmFkZ2UnKS50ZXh0Q29udGVudCA9IGDlkIjorqEgJHtmb3JtYXRC
eXRlcyhkYXRhLnRvdGFsX3VzZWRfYnl0ZXMgfHwgMCl9YDsKICAgICAgICBjb25zdCBzdmcgPSAk
KCcjaGlzdC1zdmcnKTsKICAgICAgICBjb25zdCB0aXAgPSAkKCcjaGlzdC10b29sdGlwJyk7CiAg
ICAgICAgdGlwLmNsYXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsKCiAgICAgICAgY29uc3QgdyA9IDQ4
MCwgaCA9IDExMiwgcGFkTCA9IDQ2LCBwYWRSID0gNiwgcGFkVCA9IDEwLCBwYWRCID0gMTg7CiAg
ICAgICAgY29uc3QgcGxvdFcgPSB3IC0gcGFkTCAtIHBhZFI7CiAgICAgICAgY29uc3QgcGxvdEgg
PSBoIC0gcGFkVCAtIHBhZEI7CiAgICAgICAgY29uc3QgYmFzZVkgPSBwYWRUICsgcGxvdEg7Cgog
ICAgICAgIGlmICghc2VyaWVzLmxlbmd0aCkgewogICAgICAgICAgc3ZnLmlubmVySFRNTCA9IGA8
bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke2Jh
c2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+CiAgICAgICAgICAg
IDx0ZXh0IHg9IiR7cGFkTCArIHBsb3RXIC8gMn0iIHk9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHRl
eHQtYW5jaG9yPSJtaWRkbGUiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMSI+6L+R
IDMwIOWkqeaaguaXoOa1gemHj+iusOW9lTwvdGV4dD5gOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KCiAgICAgICAgY29uc3QgbWF4VmFsID0gTWF0aC5tYXgoMCwgLi4uc2VyaWVzLm1hcChk
ID0+IE51bWJlcihkLnVzZWRfYnl0ZXMgfHwgMCkpKTsKICAgICAgICBjb25zdCBhbGxaZXJvID0g
bWF4VmFsIDw9IDA7CiAgICAgICAgY29uc3QgbiA9IHNlcmllcy5sZW5ndGg7CiAgICAgICAgY29u
c3Qgc2xvdCA9IHBsb3RXIC8gbjsKICAgICAgICBjb25zdCBiYXJXID0gTWF0aC5tYXgoNSwgTWF0
aC5taW4oMTAsIHNsb3QgLSA0KSk7CgogICAgICAgIGNvbnN0IGd1aWRlcyA9IFsKICAgICAgICAg
IGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7cGFkVH0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7
cGFkVH0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ryb2tl
LXdpZHRoPSIxIi8+YCwKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7cGFkVCAr
IHBsb3RIIC8gMn0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHN0
cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ryb2tlLXdpZHRoPSIx
Ii8+YCwKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0iJHt3
IC0gcGFkUn0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdpZHRo
PSIxIi8+YAogICAgICAgIF07CgogICAgICAgIGNvbnN0IHlMYWJlbHMgPSBhbGxaZXJvCiAgICAg
ICAgICA/IGA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtiYXNlWSArIDN9IiB0ZXh0LWFuY2hv
cj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPjAgQjwvdGV4dD5gCiAg
ICAgICAgICA6IGA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtwYWRUICsgNH0iIHRleHQtYW5j
aG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1s
KGZvcm1hdEJ5dGVzKG1heFZhbCkpfTwvdGV4dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFk
TCAtIDV9IiB5PSIke3BhZFQgKyBwbG90SCAvIDIgKyAzfSIgdGV4dC1hbmNob3I9ImVuZCIgZmls
bD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMo
bWF4VmFsIC8gMikpfTwvdGV4dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5
PSIke2Jhc2VZICsgM30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9u
dC1zaXplPSIxMCI+MDwvdGV4dD5gOwoKICAgICAgICBjb25zdCB4SW5kaWNlcyA9IEFycmF5LmZy
b20obmV3IFNldChbMCwgTWF0aC5mbG9vcigobiAtIDEpIC8gMiksIG4gLSAxXSkpOwogICAgICAg
IGNvbnN0IHhMYWJlbHMgPSB4SW5kaWNlcy5tYXAoaWR4ID0+IHsKICAgICAgICAgIGNvbnN0IGN4
ID0gcGFkTCArIGlkeCAqIHNsb3QgKyBzbG90IC8gMjsKICAgICAgICAgIGNvbnN0IGFuY2hvciA9
IGlkeCA9PT0gMCA/ICdzdGFydCcgOiBpZHggPT09IG4gLSAxID8gJ2VuZCcgOiAnbWlkZGxlJzsK
ICAgICAgICAgIGNvbnN0IHhQb3MgPSBpZHggPT09IDAgPyBwYWRMIDogaWR4ID09PSBuIC0gMSA/
ICh3IC0gcGFkUikgOiBjeDsKICAgICAgICAgIGNvbnN0IGxhYmVsID0gU3RyaW5nKHNlcmllc1tp
ZHhdLmRheSB8fCAnJykuc2xpY2UoNSk7CiAgICAgICAgICByZXR1cm4gYDx0ZXh0IHg9IiR7eFBv
cy50b0ZpeGVkKDEpfSIgeT0iJHtoIC0gM30iIHRleHQtYW5jaG9yPSIke2FuY2hvcn0iIGZpbGw9
InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L3RleHQ+
YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgYmFycyA9IHNlcmllcy5tYXAo
KGl0ZW0sIGkpID0+IHsKICAgICAgICAgIGNvbnN0IHZhbCA9IE51bWJlcihpdGVtLnVzZWRfYnl0
ZXMgfHwgMCk7CiAgICAgICAgICBjb25zdCB4ID0gcGFkTCArIGkgKiBzbG90ICsgKHNsb3QgLSBi
YXJXKSAvIDI7CiAgICAgICAgICBjb25zdCBiaCA9IGFsbFplcm8gPyAyIDogKHZhbCA+IDAgPyBN
YXRoLm1heCgzLCAodmFsIC8gbWF4VmFsKSAqIChwbG90SCAtIDIpKSA6IDIpOwogICAgICAgICAg
Y29uc3QgeSA9IGJhc2VZIC0gYmg7CiAgICAgICAgICBjb25zdCBpc1plcm8gPSB2YWwgPD0gMDsK
ICAgICAgICAgIGNvbnN0IHJ4ID0gaXNaZXJvID8gMSA6IDIuNTsKICAgICAgICAgIHJldHVybiBg
PHJlY3QgY2xhc3M9Imhpc3QtYmFyJHtpc1plcm8gPyAnIHplcm8nIDogJyd9IiBkYXRhLWhpc3Qt
YmFyPSIke2l9IiB4PSIke3gudG9GaXhlZCgxKX0iIHk9IiR7eS50b0ZpeGVkKDEpfSIgd2lkdGg9
IiR7YmFyVy50b0ZpeGVkKDEpfSIgaGVpZ2h0PSIke2JoLnRvRml4ZWQoMSl9IiByeD0iJHtyeH0i
Lz4KICAgICAgICAgICAgPHJlY3QgY2xhc3M9Imhpc3QtaGl0IiBkYXRhLWhpc3QtaWR4PSIke2l9
IiB4PSIkeyhwYWRMICsgaSAqIHNsb3QpLnRvRml4ZWQoMSl9IiB5PSIke3BhZFR9IiB3aWR0aD0i
JHtzbG90LnRvRml4ZWQoMSl9IiBoZWlnaHQ9IiR7cGxvdEh9Ii8+YDsKICAgICAgICB9KS5qb2lu
KCcnKTsKCiAgICAgICAgY29uc3QgZW1wdHlIaW50ID0gYWxsWmVybwogICAgICAgICAgPyBgPHRl
eHQgeD0iJHtwYWRMICsgcGxvdFcgLyAyfSIgeT0iJHtwYWRUICsgcGxvdEggLyAyIC0gMn0iIHRl
eHQtYW5jaG9yPSJtaWRkbGUiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMSI+6L+R
IDMwIOWkqeaaguaXoOa1gemHj+iusOW9lTwvdGV4dD5gCiAgICAgICAgICA6ICcnOwoKICAgICAg
ICBzdmcuaW5uZXJIVE1MID0gYCR7Z3VpZGVzLmpvaW4oJycpfSR7eUxhYmVsc30ke3hMYWJlbHN9
JHtiYXJzfSR7ZW1wdHlIaW50fWA7CiAgICAgIH0KCiAgICAgIGxldCBoaXN0UmVxU2VxID0gMDsK
ICAgICAgYXN5bmMgZnVuY3Rpb24gbG9hZEhpc3RvcnkoZm9yY2UgPSBmYWxzZSkgewogICAgICAg
IGlmIChzdGF0ZS5oaXN0TG9hZGluZyAmJiAhZm9yY2UpIHJldHVybjsKICAgICAgICBjb25zdCBz
ZXEgPSArK2hpc3RSZXFTZXE7CiAgICAgICAgc3RhdGUuaGlzdExvYWRpbmcgPSB0cnVlOwogICAg
ICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBxID0gc3RhdGUuaGlzdFVzZXIgPyBgJnVzZXJuYW1l
PSR7ZW5jb2RlVVJJQ29tcG9uZW50KHN0YXRlLmhpc3RVc2VyKX1gIDogJyc7CiAgICAgICAgICBj
b25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdChgL2hpc3Rvcnk/ZGF5cz0zMCR7cX1gKTsKICAgICAg
ICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEpIHJlbmRlckhpc3RvcnlDaGFydChkYXRhKTsKICAg
ICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0UmVxU2VxKSAkKCcj
aGlzdC10b3RhbC1iYWRnZScpLnRleHRDb250ZW50ID0gJ+WKoOi9veWksei0pSc7CiAgICAgICAg
fSBmaW5hbGx5IHsKICAgICAgICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEpIHN0YXRlLmhpc3RM
b2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICAkKCcjaGlzdC11c2VyLXNl
bGVjdCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAgIHN0YXRlLmhp
c3RVc2VyID0gZS50YXJnZXQudmFsdWU7CiAgICAgICAgbG9hZEhpc3RvcnkodHJ1ZSk7CiAgICAg
IH0pOwoKICAgICAgJCgnI2hpc3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcignbW91c2Vtb3ZlJywg
ZSA9PiB7CiAgICAgICAgY29uc3QgaGl0ID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtaGlzdC1p
ZHhdJyk7CiAgICAgICAgY29uc3QgdGlwID0gJCgnI2hpc3QtdG9vbHRpcCcpOwogICAgICAgIGlm
ICghaGl0KSB7CiAgICAgICAgICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgnc2hvdycpOwogICAgICAg
ICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIuY2xhc3NM
aXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBjb25zdCBpZHggPSBOdW1iZXIoaGl0LmRhdGFzZXQuaGlzdElkeCk7CiAgICAgICAgY29uc3Qg
aXRlbSA9IHN0YXRlLmhpc3RTZXJpZXNbaWR4XTsKICAgICAgICBpZiAoIWl0ZW0pIHJldHVybjsK
ICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3RpdmUnKS5mb3JFYWNoKGIgPT4gYi5j
bGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAgICAgY29uc3QgYmFyID0gJChgI2hpc3Qt
c3ZnIFtkYXRhLWhpc3QtYmFyPSIke2lkeH0iXWApOwogICAgICAgIGlmIChiYXIpIGJhci5jbGFz
c0xpc3QuYWRkKCdhY3RpdmUnKTsKICAgICAgICB0aXAuaW5uZXJIVE1MID0gYDxkaXYgc3R5bGU9
ImZvbnQtd2VpZ2h0OjcwMDttYXJnaW4tYm90dG9tOjJweCI+JHtlc2NhcGVIdG1sKGl0ZW0uZGF5
KX08L2Rpdj4KICAgICAgICAgIDxkaXY+5oC76K6h77yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVz
KGl0ZW0udXNlZF9ieXRlcykpfTwvZGl2PgogICAgICAgICAgPGRpdj7kuIrkvKDvvJoke2VzY2Fw
ZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS51cGxvYWRfYnl0ZXMpKX0gwrcg5LiL6L2977yaJHtlc2Nh
cGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0uZG93bmxvYWRfYnl0ZXMpKX08L2Rpdj5gOwogICAgICAg
IHRpcC5jbGFzc0xpc3QuYWRkKCdzaG93Jyk7CiAgICAgICAgY29uc3Qgd3JhcFJlY3QgPSAkKCcj
aGlzdC13cmFwJykuZ2V0Qm91bmRpbmdDbGllbnRSZWN0KCk7CiAgICAgICAgY29uc3QgdGlwVyA9
IHRpcC5vZmZzZXRXaWR0aCB8fCAxNjA7CiAgICAgICAgY29uc3QgcmF0aW8gPSAoaWR4ICsgMC41
KSAvIE1hdGgubWF4KDEsIHN0YXRlLmhpc3RTZXJpZXMubGVuZ3RoKTsKICAgICAgICBjb25zdCBh
cHByb3hYID0gNDYgKyByYXRpbyAqICh3cmFwUmVjdC53aWR0aCAtIDUyKTsKICAgICAgICBjb25z
dCBsZWZ0ID0gcmF0aW8gPiAwLjU1CiAgICAgICAgICA/IE1hdGgubWF4KDQsIGFwcHJveFggLSB0
aXBXIC0gMTApCiAgICAgICAgICA6IE1hdGgubWluKHdyYXBSZWN0LndpZHRoIC0gdGlwVyAtIDQs
IGFwcHJveFggKyAxMCk7CiAgICAgICAgdGlwLnN0eWxlLmxlZnQgPSBgJHtNYXRoLnJvdW5kKGxl
ZnQpfXB4YDsKICAgICAgfSk7CgogICAgICAkKCcjaGlzdC1zdmcnKS5hZGRFdmVudExpc3RlbmVy
KCdtb3VzZWxlYXZlJywgKCkgPT4gewogICAgICAgICQoJyNoaXN0LXRvb2x0aXAnKS5jbGFzc0xp
c3QucmVtb3ZlKCdzaG93Jyk7CiAgICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZl
JykuZm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICB9KTsK
CiAgICAgIGRyYXdXYXZlKCk7CgogICAgICAvKiBVcGRhdGUgZHluYW1pYyBtZXRyaWNzIGluc2lk
ZSBleGlzdGluZyBjYXJkL3JvdyAqLwogICAgICBmdW5jdGlvbiB1cGRhdGVOZXRCYWRnZShjb250
YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25zdCBlbCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9y
KCdbZGF0YS1maWVsZD0ibmV0LWJhZGdlIl0nKTsKICAgICAgICBpZiAoIWVsKSByZXR1cm47CiAg
ICAgICAgY29uc3Qgc3RhY2sgPSB1c2VyLmFjY2Vzc19zdGFjayB8fCAnaWRsZSc7CiAgICAgICAg
Y29uc3QgbGFzdCA9IHVzZXIubGFzdF9hY2Nlc3Nfc3RhY2sgfHwgJyc7CiAgICAgICAgY29uc3Qg
a2V5ID0gYCR7c3RhY2t9OiR7bGFzdH1gOwogICAgICAgIGlmIChlbC5kYXRhc2V0Lm5ldEtleSA9
PT0ga2V5KSByZXR1cm47CiAgICAgICAgZWwuZGF0YXNldC5uZXRLZXkgPSBrZXk7CiAgICAgICAg
aWYgKHN0YWNrID09PSAnaXB2NicpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFk
Z2UgbmV0LXY2JzsKICAgICAgICAgIGVsLnRleHRDb250ZW50ID0gJ0lQdjYnOwogICAgICAgICAg
ZWwudGl0bGUgPSAn5b2T5YmN6YCa6L+HIElQdjYg5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYg
KHN0YWNrID09PSAnaXB2NCcpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2Ug
bmV0LXY0JzsKICAgICAgICAgIGVsLnRleHRDb250ZW50ID0gJ0lQdjQnOwogICAgICAgICAgZWwu
dGl0bGUgPSAn5b2T5YmN6YCa6L+HIElQdjQg5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0
YWNrID09PSAnZHVhbCcpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0
LWR1YWwnOwogICAgICAgICAgZWwudGV4dENvbnRlbnQgPSAn5Y+M5qCIIHY0K3Y2JzsKICAgICAg
ICAgIGVsLnRpdGxlID0gJ+W9k+WJjeWQjOaXtuWtmOWcqCBJUHY0IOS4jiBJUHY2IOa1gemHjyc7
CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGNvbnN0IGxhc3RNYXAgPSB7IGlwdjY6ICdJUHY2
JywgaXB2NDogJ0lQdjQnLCBkdWFsOiAn5Y+M5qCIJyB9OwogICAgICAgICAgZWwuY2xhc3NOYW1l
ID0gJ25ldC1iYWRnZSBuZXQtaWRsZSc7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICfnqbrp
l7InOwogICAgICAgICAgZWwudGl0bGUgPSBg6LaF6L+HIDYwIOenkuaXoOa1gemHjyDCtyDkuIrm
rKHmjqXlhaXvvJoke2xhc3RNYXBbbGFzdF0gfHwgJ+aaguaXoOiusOW9lSd9YDsKICAgICAgICB9
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGZpbGxVc2VyTm9kZShjb250YWluZXIsIHVzZXIpIHsK
ICAgICAgICBjb25zdCBxID0gcXVvdGFQYXJ0cyh1c2VyKTsKICAgICAgICBjb25zdCBzZXRUeHQg
PSAoZmllbGQsIHZhbCkgPT4gewogICAgICAgICAgY29uc3QgZWwgPSBjb250YWluZXIucXVlcnlT
ZWxlY3RvcihgW2RhdGEtZmllbGQ9IiR7ZmllbGR9Il1gKTsKICAgICAgICAgIGlmIChlbCkgZWwu
dGV4dENvbnRlbnQgPSB2YWw7CiAgICAgICAgfTsKICAgICAgICB1cGRhdGVOZXRCYWRnZShjb250
YWluZXIsIHVzZXIpOwogICAgICAgIHNldFR4dCgnc3BlZWQnLCBmb3JtYXRTcGVlZCh1c2VyLnNw
ZWVkX2JwcykpOwogICAgICAgIHNldFR4dCgndXBsb2FkJywgZm9ybWF0Qnl0ZXModXNlci51cGxv
YWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ2Rvd25sb2FkJywgZm9ybWF0Qnl0ZXModXNlci5k
b3dubG9hZF9ieXRlcykpOwogICAgICAgIHNldFR4dCgndXBkb3duJywgYCR7Zm9ybWF0Qnl0ZXMo
dXNlci51cGxvYWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcyl9
YCk7CiAgICAgICAgc2V0VHh0KCd1c2VkJywgZm9ybWF0Qnl0ZXModXNlci51c2VkX2J5dGVzKSk7
CiAgICAgICAgc2V0VHh0KCdxdW90YS1sZWZ0JywgdXNlci51c2VzX3NlcnZlcl9xdW90YQogICAg
ICAgICAgPyBg5YWx5Lqr5rGg5bey55SoICR7Zm9ybWF0Qnl0ZXMocS51c2VkKX1gCiAgICAgICAg
ICA6IGDmnKzmnIjlt7LnlKggJHtmb3JtYXRCeXRlcyhxLnVzZWQpfWApOwogICAgICAgIHNldFR4
dCgncXVvdGEtcmlnaHQnLCB1c2VyLnVzZXNfc2VydmVyX3F1b3RhCiAgICAgICAgICA/IGDlhbHk
uqsgJHtmb3JtYXRCeXRlcyhxLnRvdGFsKX0gwrcg5Ymp5L2ZICR7Zm9ybWF0Qnl0ZXModXNlci5k
aXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YAogICAgICAgICAgOiBg6ZmQ6aKdICR7Zm9ybWF0Qnl0
ZXMocS50b3RhbCl9IMK3IOWJqeS9mSAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5p
bmdfYnl0ZXMpfWApOwogICAgICAgIHNldFR4dCgndC1xdW90YS11c2VkJywgZm9ybWF0Qnl0ZXMo
cS51c2VkKSk7CiAgICAgICAgc2V0VHh0KCd0LXF1b3RhLXRvdGFsJywgZm9ybWF0Qnl0ZXMocS50
b3RhbCkpOwogICAgICAgIHNldFR4dCgndC1xdW90YS1zdWInLCBgJHt1c2VyLnVzZXNfc2VydmVy
X3F1b3RhID8gJ+WFseS6q+acjeWKoeWZqOaciOa1gemHjycgOiAn5Liq5Lq66ZmQ6aKdJ30gwrcg
5Y+v55SoICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YCk7CiAg
ICAgICAgY29uc3QgYmFyID0gY29udGFpbmVyLnF1ZXJ5U2VsZWN0b3IoJ1tkYXRhLWZpZWxkPSJi
YXIiXScpOwogICAgICAgIGlmIChiYXIpIHsKICAgICAgICAgIGJhci5zdHlsZS53aWR0aCA9IGAk
e3EucGN0LnRvRml4ZWQoMil9JWA7CiAgICAgICAgICBiYXIuY2xhc3NOYW1lID0gYGJhciR7cS5s
ZXZlbCA/ICcgJyArIHEubGV2ZWwgOiAnJ31gOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVu
Y3Rpb24gcmVuZGVyVXNlcnMoKSB7CiAgICAgICAgY29uc3QgdXNlcnMgPSBzdGF0ZS51c2VyczsK
ICAgICAgICBpZiAoIXVzZXJzLmxlbmd0aCkgewogICAgICAgICAgY2FyZHNCb3guaW5uZXJIVE1M
ID0gJzxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5pqC
5peg55So5oi377yM54K55Ye75Y+z5LiK6KeS44CM77yLIOaWsOW7uueUqOaIt+OAjeW8gOWnizwv
ZGl2Pic7CiAgICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gJzx0cj48dGQgY29sc3Bhbj0i
OSIgc3R5bGU9InRleHQtYWxpZ246Y2VudGVyO2NvbG9yOnZhcigtLW11dGVkKTtwYWRkaW5nOjQw
cHgiPuaaguaXoOeUqOaItzwvdGQ+PC90cj4nOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
CiAgICAgICAgY2FyZHNCb3guaW5uZXJIVE1MID0gdXNlcnMubWFwKHUgPT4gewogICAgICAgICAg
Y29uc3QgaW5pdGlhbCA9IGVzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAx
KS50b1VwcGVyQ2FzZSgpKTsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNjYXBlSHRtbCh1LnVz
ZXJuYW1lKTsKICAgICAgICAgIHJldHVybiBgPGFydGljbGUgY2xhc3M9InUtY2FyZCR7dS5lbmFi
bGVkID8gJycgOiAnIGlzLWRpc2FibGVkJ30iIGRhdGEtY2FyZC11c2VyPSIke3VuYW1lfSI+CiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InUtdG9wIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1
LWlkIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcg
YWRtJyA6ICcnfSI+JHtpbml0aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0i
bWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LW5hbWUtcm93Ij4K
ICAgICAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0idS1uYW1lIj4ke3VuYW1lfTwvc3Bhbj4K
ICAgICAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0idS1yb2xlIj4ke3UuaXNfYWRtaW4gPyAn
566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfTwvc3Bhbj4KICAgICAgICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICAgICAgICAgICR7dS5ub3RlID8gYDxkaXYgY2xhc3M9InUtbm90ZSI+JHtl
c2NhcGVIdG1sKHUubm90ZSl9PC9kaXY+YCA6ICcnfQogICAgICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ1LXBvcnRzIj4ke2VzY2FwZUh0bWwocG9ydHNUZXh0KHUpKX08L2Rpdj4KICAgICAgICAg
ICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xh
c3M9InUtYmFkZ2VzIj4KICAgICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0
LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPgogICAgICAgICAgICAg
ICAgJHtzdGF0dXNCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke21vZGVCYWRnZUh0bWwo
dSl9CiAgICAgICAgICAgICAgICAke2V4cGlyeUJhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAg
IDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0i
cXVvdGEtbGVmdCI+PC9zcGFuPgogICAgICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVv
dGEtcmlnaHQiPjwvc3Bhbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo2cHggMCAwIj48ZGl2IGNsYXNzPSJiYXIiIGRh
dGEtZmllbGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAg
PC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXN0YXRzIj4KICAgICAgICAgICAgICA8
ZGl2PjxzcGFuPuWunuaXtumAn+W6pjwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InNwZWVkIj7i
gJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4iuS8oDwvc3Bhbj48
c3Ryb25nIGRhdGEtZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAg
ICAgPGRpdj48c3Bhbj7kuIvovb08L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJkb3dubG9hZCI+
4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuKrkurrlt7LnlKg8
L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAg
ICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LWZvb3QiPgogICAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0iY29w
eSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiFPC9idXR0b24+CiAgICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rp
b249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CGPC9idXR0b24+CiAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgPC9hcnRpY2xlPmA7CiAgICAgICAgfSkuam9pbignJyk7Cgog
ICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSB1c2Vycy5tYXAodSA9PiB7CiAgICAgICAgICBj
b25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgodS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEp
LnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNl
cm5hbWUpOwogICAgICAgICAgcmV0dXJuIGA8dHIgZGF0YS1yb3ctdXNlcj0iJHt1bmFtZX0iPgog
ICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC11c2VyIj4KICAgICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcgYWRtJyA6ICcnfSI+
JHtpbml0aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICAgICAg
PGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NjUwIj4ke3VuYW1lfTwvZGl2PgogICAgICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4ke3UuaXNfYWRt
aW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke2VzY2FwZUh0bWwocG9ydHNU
ZXh0KHUpKX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+JHtzdGF0dXNCYWRnZUh0bWwodSl9
PC90ZD4KICAgICAgICAgICAgPHRkPjxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUiIGRh
dGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPjwvdGQ+CiAgICAgICAgICAgIDx0ZD4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LW1ldGEtY29sIj4KICAgICAgICAgICAgICAgICR7
dS5ub3RlID8gYDxzcGFuIHN0eWxlPSJmb250LXNpemU6MTJweCI+JHtlc2NhcGVIdG1sKHUubm90
ZSl9PC9zcGFuPmAgOiAnJ30KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Zmxl
eDtnYXA6NXB4O2ZsZXgtd3JhcDp3cmFwIj4ke21vZGVCYWRnZUh0bWwodSl9JHtleHBpcnlCYWRn
ZUh0bWwodSl9PC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAg
ICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJzcGVlZCI+4oCUPC90ZD4KICAgICAgICAgICAgPHRk
IGRhdGEtZmllbGQ9InVwZG93biI+4oCUPC90ZD4KICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9
InVzZWQiPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJ0LXF1b3RhIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtcXVvdGEtdG9wIj48c3Bh
biBkYXRhLWZpZWxkPSJ0LXF1b3RhLXVzZWQiPuKAlDwvc3Bhbj48c3BhbiBkYXRhLWZpZWxkPSJ0
LXF1b3RhLXRvdGFsIj7igJQ8L3NwYW4+PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo1cHggMCA0cHgiPjxkaXYgY2xhc3M9ImJhciIgZGF0YS1m
aWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvZGl2PjwvZGl2PgogICAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXNpemU6MTFweCIgZGF0YS1maWVsZD0idC1x
dW90YS1zdWIiPuKAlDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3Rk
PgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1hY3Rpb25zIj4K
ICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRh
LWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiFPC9idXR0b24+
CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gcHJpbWFyeSIgdHlwZT0iYnV0
dG9uIiBkYXRhLWFjdGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7nrqHnkIY8L2J1
dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAgIDwv
dHI+YDsKICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVy
KGRhdGEpIHsKICAgICAgICBzdGF0ZS51c2VycyA9IGRhdGEudXNlcnMgfHwgW107CiAgICAgICAg
c3RhdGUudG9kYXlDbiA9IGRhdGEudG9kYXlfY24gfHwgJyc7CgogICAgICAgIGNvbnN0IHRvdGFs
cyA9IGRhdGEudG90YWxzIHx8IHt9OwogICAgICAgIGNvbnN0IGVuYWJsZWRDb3VudCA9IHN0YXRl
LnVzZXJzLmZpbHRlcih1ID0+IHUuZW5hYmxlZCkubGVuZ3RoOwoKICAgICAgICAkKCcjYWRtaW4t
bmFtZScpLnRleHRDb250ZW50ID0gYOeuoeeQhuWRmCAke2RhdGEuYWRtaW4gfHwgJ2FkbWluJ31g
OwogICAgICAgICQoJyN1cGRhdGVkJykudGV4dENvbnRlbnQgPSBkYXRhLnJlZnJlc2hlZF9hdAog
ICAgICAgICAgPyBg5pu05paw5LqOICR7bmV3IERhdGUoZGF0YS5yZWZyZXNoZWRfYXQpLnRvTG9j
YWxlVGltZVN0cmluZygpfWAKICAgICAgICAgIDogJ+W3sui/nuaOpSc7CgogICAgICAgIC8qIFRv
cC1sZWZ0OiBsaXZlIHNwZWVkICsgd2F2ZWZvcm0gKi8KICAgICAgICBjb25zdCBzcGVlZEJwcyA9
IE51bWJlcih0b3RhbHMuc3BlZWRfYnBzIHx8IDApOwogICAgICAgICQoJyNsaXZlLXNwZWVkJyku
dGV4dENvbnRlbnQgPSBmb3JtYXRTcGVlZCh0b3RhbHMuc3BlZWRfYnBzKTsKICAgICAgICAkKCcj
YWN0aXZlLXVzZXJzLWJhZGdlJykudGV4dENvbnRlbnQgPSBg5ZCv55SoICR7ZW5hYmxlZENvdW50
fSAvICR7dG90YWxzLnVzZXJfY291bnQgPz8gc3RhdGUudXNlcnMubGVuZ3RofSDkurpgOwogICAg
ICAgIHN0YXRlLndhdmUuc2hpZnQoKTsKICAgICAgICBzdGF0ZS53YXZlLnB1c2goTnVtYmVyLmlz
RmluaXRlKHNwZWVkQnBzKSAmJiBzcGVlZEJwcyA+PSAwID8gc3BlZWRCcHMgOiAwKTsKICAgICAg
ICBkcmF3V2F2ZSgpOwoKICAgICAgICAvKiBCb3R0b20tbGVmdDogc2VydmVyIG1vbnRobHkgcXVv
dGEgZG9udXQgKyA0LXJvdyBLViAqLwogICAgICAgIGNvbnN0IHNydlRvdGFsID0gTnVtYmVyKGRh
dGEuc2VydmVyX21vbnRobHlfcXVvdGFfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2VXNl
ZCA9IE51bWJlcih0b3RhbHMudXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZSZW0g
PSBOdW1iZXIoZGF0YS5zZXJ2ZXJfbW9udGhseV9yZW1haW5pbmdfYnl0ZXMgfHwgMCk7CiAgICAg
ICAgY29uc3Qgc3J2UGN0ID0gc3J2VG90YWwgPiAwID8gTWF0aC5taW4oMTAwLCAoc3J2VXNlZCAv
IHNydlRvdGFsKSAqIDEwMCkgOiAwOwogICAgICAgIGNvbnN0IHJlc2V0RGF5ID0gTWF0aC5tYXgo
MSwgTWF0aC5taW4oMzEsIE51bWJlcihkYXRhLmJpbGxpbmdfcmVzZXRfZGF5IHx8IDEpKSk7CiAg
ICAgICAgY29uc3QgdHJhZmZpY01vbnRoID0gZGF0YS50cmFmZmljX21vbnRoIHx8ICfigJQnOwoK
ICAgICAgICBjb25zdCB0b2RheVBhcnRzID0gcGFyc2VZbWRQYXJ0cyhnZXRUb2RheUNuKCkpOwog
ICAgICAgIGxldCBkYXlzVG9SZXNldCA9IG51bGw7CiAgICAgICAgbGV0IG5leHRSZXNldFN0ciA9
ICcnOwogICAgICAgIGlmICh0b2RheVBhcnRzKSB7CiAgICAgICAgICBjb25zdCBbdHksIHRtLCB0
ZF0gPSB0b2RheVBhcnRzOwogICAgICAgICAgY29uc3QgY3VyUmVzZXQgPSBNYXRoLm1pbihyZXNl
dERheSwgZGF5c0luTW9udGgodHksIHRtKSk7CiAgICAgICAgICBsZXQgcnkgPSB0eSwgcm0gPSB0
bSwgcmQgPSBjdXJSZXNldDsKICAgICAgICAgIGlmICh0ZCA+PSBjdXJSZXNldCkgewogICAgICAg
ICAgICBpZiAodG0gPT09IDEyKSB7IHJ5ID0gdHkgKyAxOyBybSA9IDE7IH0gZWxzZSB7IHJtID0g
dG0gKyAxOyB9CiAgICAgICAgICAgIHJkID0gTWF0aC5taW4ocmVzZXREYXksIGRheXNJbk1vbnRo
KHJ5LCBybSkpOwogICAgICAgICAgfQogICAgICAgICAgZGF5c1RvUmVzZXQgPSBNYXRoLnJvdW5k
KChEYXRlLlVUQyhyeSwgcm0gLSAxLCByZCkgLSBEYXRlLlVUQyh0eSwgdG0gLSAxLCB0ZCkpIC8g
ODY0MDAwMDApOwogICAgICAgICAgbmV4dFJlc2V0U3RyID0gZm10WW1kKHJ5LCBybSwgcmQpOwog
ICAgICAgIH0KCiAgICAgICAgY29uc3QgcmVzZXRCdG4gPSAkKCcjZ290by1zZXR0aW5ncy1idG4n
KTsKICAgICAgICByZXNldEJ0bi50ZXh0Q29udGVudCA9IGRheXNUb1Jlc2V0ICE9PSBudWxsID8g
YOWJqeS9mSAke2RheXNUb1Jlc2V0fSDlpKnph43nva5gIDogJ+i0puWNleS4juiuvue9ric7CiAg
ICAgICAgcmVzZXRCdG4udGl0bGUgPSBuZXh0UmVzZXRTdHIKICAgICAgICAgID8gYOS4i+asoemH
jee9ru+8miR7bmV4dFJlc2V0U3Ryfe+8iFVUQys477yM5q+P5pyIICR7cmVzZXREYXl9IOaXpe+8
icK3IOW9k+WJjeWRqOacn++8miR7dHJhZmZpY01vbnRofSDCtyDngrnlh7vliY3lvoDotKbljZXk
uI7orr7nva5gCiAgICAgICAgICA6IGDmr4/mnIggJHtyZXNldERheX0g5pel77yIVVRDKzjvvInp
h43nva4gwrcg54K55Ye75YmN5b6A6LSm5Y2V5LiO6K6+572uYDsKCiAgICAgICAgY29uc3Qgcmlu
Z0NpcmMgPSAyICogTWF0aC5QSSAqIDQ4OwogICAgICAgIGNvbnN0IHJpbmdFbCA9ICQoJyNzZXJ2
ZXItcXVvdGEtcmluZycpOwogICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1kYXNo
YXJyYXknLCByaW5nQ2lyYy50b0ZpeGVkKDIpKTsKICAgICAgICBpZiAoc3J2UGN0IDw9IDApIHsK
ICAgICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1kYXNob2Zmc2V0JywgcmluZ0Np
cmMudG9GaXhlZCgyKSk7CiAgICAgICAgICByaW5nRWwuc3R5bGUub3BhY2l0eSA9ICcwJzsKICAg
ICAgICB9IGVsc2UgewogICAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tlLWRhc2hv
ZmZzZXQnLCAocmluZ0NpcmMgKiAoMSAtIHNydlBjdCAvIDEwMCkpLnRvRml4ZWQoMikpOwogICAg
ICAgICAgcmluZ0VsLnN0eWxlLm9wYWNpdHkgPSAnMSc7CiAgICAgICAgfQogICAgICAgIHJpbmdF
bC5zZXRBdHRyaWJ1dGUoJ2NsYXNzJywgYGRvbnV0LWFyYyR7c3J2UGN0ID49IDEwMCA/ICcgZGFu
Z2VyJyA6IHNydlBjdCA+PSA4MCA/ICcgd2FybicgOiAnJ31gKTsKCiAgICAgICAgJCgnI3NlcnZl
ci1xdW90YS1wY3QnKS50ZXh0Q29udGVudCA9IGAke3NydlBjdC50b0ZpeGVkKDEpfSVgOwogICAg
ICAgICQoJyNzZXJ2ZXItcXVvdGEnKS50ZXh0Q29udGVudCA9IGZvcm1hdEJ5dGVzKHNydlRvdGFs
KTsKICAgICAgICAkKCcjdG90YWwtdXNlZCcpLnRleHRDb250ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2
VXNlZCk7CiAgICAgICAgJCgnI3NlcnZlci11cGRvd24nKS50ZXh0Q29udGVudCA9IGAke2Zvcm1h
dEJ5dGVzKHRvdGFscy51cGxvYWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXModG90YWxzLmRvd25s
b2FkX2J5dGVzKX1gOwogICAgICAgIGNvbnN0IHJlbUVsID0gJCgnI3NlcnZlci1yZW1haW5pbmcn
KTsKICAgICAgICByZW1FbC50ZXh0Q29udGVudCA9IGZvcm1hdEJ5dGVzKHNydlJlbSk7CiAgICAg
ICAgcmVtRWwuY2xhc3NOYW1lID0gc3J2UmVtIDw9IDAgPyAnZGFuZ2VyJyA6ICdnb29kJzsKCiAg
ICAgICAgLyogU2V0dGluZ3MgdGFiIGh5ZHJhdGlvbiAob25seSB3aGVuIG5vdCBkaXJ0eSkgKi8K
ICAgICAgICAkKCcjc2V0dGluZ3MtY3ljbGUtbm90ZScpLnRleHRDb250ZW50ID0gYOW9k+WJjeWR
qOacn++8miR7dHJhZmZpY01vbnRofe+8iFVUQys477yJYDsKICAgICAgICBpZiAoIXN0YXRlLnNl
dHRpbmdzRGlydHkpIHsKICAgICAgICAgICQoJyNzZXQtcXVvdGEtdGInKS52YWx1ZSA9IGRhdGEu
c2VydmVyX21vbnRobHlfcXVvdGFfdGIgPz8gNDsKICAgICAgICAgICQoJyNzZXQtcmVzZXQtZGF5
JykudmFsdWUgPSByZXNldERheTsKICAgICAgICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gQm9vbGVh
bihkYXRhLmF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKTsKICAgICAgICAgIHN5bmNBdXRvRGlzYWJs
ZVN3aXRjaCgpOwogICAgICAgICAgc3RhdGUuc2V0dGluZ3NIeWRyYXRlZCA9IHRydWU7CiAgICAg
ICAgfQoKICAgICAgICAvKiBVc2VycyBzZWN0aW9uICovCiAgICAgICAgc3luY0hpc3RvcnlVc2Vy
T3B0aW9ucygpOwogICAgICAgICQoJyN1c2Vycy10aXRsZScpLnRleHRDb250ZW50ID0gYOeUqOaI
t+S4jumineW6pu+8iCR7dG90YWxzLnVzZXJfY291bnQgPz8gc3RhdGUudXNlcnMubGVuZ3Rofe+8
iWA7CiAgICAgICAgY29uc3Qgc2lnID0gYCR7c3RhdGUudG9kYXlDbn06OmAgKyBzdGF0ZS51c2Vy
cy5tYXAodSA9PiBbCiAgICAgICAgICB1LnVzZXJuYW1lLCB1LmlzX2FkbWluID8gMSA6IDAsIHUu
ZW5hYmxlZCA/IDEgOiAwLCB1LmRpc2FibGVkX3JlYXNvbiB8fCAnJywKICAgICAgICAgIHUubm90
ZSB8fCAnJywgdS5leHBpcmVzX2F0IHx8ICcnLCB1LnN1Yl9tb2RlIHx8ICdjYW1wdXMnLAogICAg
ICAgICAgdS5oeXN0ZXJpYTJfcG9ydCwgdS50dWljX3BvcnQgfHwgJycsIHUudXNlc19zZXJ2ZXJf
cXVvdGEgPyAxIDogMAogICAgICAgIF0uam9pbignOicpKS5qb2luKCd8Jyk7CgogICAgICAgIGlm
IChzaWcgIT09IHN0YXRlLnNpZ25hdHVyZSkgewogICAgICAgICAgc3RhdGUuc2lnbmF0dXJlID0g
c2lnOwogICAgICAgICAgcmVuZGVyVXNlcnMoKTsKICAgICAgICB9CgogICAgICAgIHN0YXRlLnVz
ZXJzLmZvckVhY2godSA9PiB7CiAgICAgICAgICBjb25zdCBjYXJkID0gY2FyZHNCb3gucXVlcnlT
ZWxlY3RvcihgW2RhdGEtY2FyZC11c2VyPSIke0NTUy5lc2NhcGUodS51c2VybmFtZSl9Il1gKTsK
ICAgICAgICAgIGlmIChjYXJkKSBmaWxsVXNlck5vZGUoY2FyZCwgdSk7CiAgICAgICAgICBjb25z
dCByb3cgPSB0YWJsZUJvZHkucXVlcnlTZWxlY3RvcihgW2RhdGEtcm93LXVzZXI9IiR7Q1NTLmVz
Y2FwZSh1LnVzZXJuYW1lKX0iXWApOwogICAgICAgICAgaWYgKHJvdykgZmlsbFVzZXJOb2RlKHJv
dywgdSk7CiAgICAgICAgfSk7CgogICAgICAgIGNvbnN0IGRyU2lnID0gc3RhdGUudXNlcnMubWFw
KHUgPT4gYCR7dS51c2VybmFtZX06JHsodS5kaXJlY3RfcnVsZV9ncm91cHMgfHwgW10pLmpvaW4o
JywnKX1gKS5qb2luKCd8Jyk7CiAgICAgICAgaWYgKGRyU2lnICE9PSBzdGF0ZS51c2Vyc0RpcmVj
dFNpZykgewogICAgICAgICAgc3RhdGUudXNlcnNEaXJlY3RTaWcgPSBkclNpZzsKICAgICAgICAg
IGlmIChzdGF0ZS5hY3RpdmVUYWIgPT09ICdydWxlcycgJiYgc3RhdGUuZHJMb2FkZWQpIHJlbmRl
ckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBs
b2FkKHNob3dFcnJvciA9IHRydWUpIHsKICAgICAgICBpZiAoc3RhdGUubG9hZGluZykgcmV0dXJu
OwogICAgICAgIHN0YXRlLmxvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBj
b25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL3VzZXJzJyk7CiAgICAgICAgICBzZXRFcnJvcign
Jyk7CiAgICAgICAgICByZW5kZXIoZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAg
ICAgICBpZiAoc2hvd0Vycm9yKSBzZXRFcnJvcihlcnIubWVzc2FnZSk7CiAgICAgICAgfSBmaW5h
bGx5IHsKICAgICAgICAgIHN0YXRlLmxvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0K
CiAgICAgIGNvbnN0IHNsZWVwID0gbXMgPT4gbmV3IFByb21pc2UocmVzb2x2ZSA9PiBzZXRUaW1l
b3V0KHJlc29sdmUsIG1zKSk7CgogICAgICBhc3luYyBmdW5jdGlvbiBzbW9vdGhDbG9zZURpYWxv
ZyhkbGcpIHsKICAgICAgICBpZiAoIWRsZyB8fCAhZGxnLm9wZW4pIHJldHVybjsKICAgICAgICBk
bGcuY2xhc3NMaXN0LmFkZCgnZGxnLWNsb3NpbmcnKTsKICAgICAgICBhd2FpdCBzbGVlcCgxOTAp
OwogICAgICAgIGRsZy5jbGFzc0xpc3QucmVtb3ZlKCdkbGctY2xvc2luZycpOwogICAgICAgIGlm
IChkbGcub3BlbikgZGxnLmNsb3NlKCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNob3dBc3lu
Y092ZXJsYXkoY29udGFpbmVyKSB7CiAgICAgICAgaWYgKCFjb250YWluZXIpIHJldHVybiBudWxs
OwogICAgICAgIGNvbnN0IG9sZCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCc6c2NvcGUgPiAu
YXN5bmMtb3ZlcmxheScpOwogICAgICAgIGlmIChvbGQpIG9sZC5yZW1vdmUoKTsKICAgICAgICBj
b25zdCBlbCA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICAgIGVsLmNsYXNz
TmFtZSA9ICdhc3luYy1vdmVybGF5JzsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGl2
ZScsICdwb2xpdGUnKTsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtYnVzeScsICd0cnVl
Jyk7CiAgICAgICAgZWwuaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImFzeW5jLXNwaW5uZXIiIGFy
aWEtbGFiZWw9IuWkhOeQhuS4rSI+PC9kaXY+JzsKICAgICAgICBjb250YWluZXIuYXBwZW5kQ2hp
bGQoZWwpOwogICAgICAgIHJlcXVlc3RBbmltYXRpb25GcmFtZSgoKSA9PiBlbC5jbGFzc0xpc3Qu
YWRkKCdzaG93JykpOwogICAgICAgIHJldHVybiBlbDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
bWFya092ZXJsYXlTdWNjZXNzKG92ZXJsYXlFbCkgewogICAgICAgIGlmICghb3ZlcmxheUVsKSBy
ZXR1cm47CiAgICAgICAgb3ZlcmxheUVsLnNldEF0dHJpYnV0ZSgnYXJpYS1idXN5JywgJ2ZhbHNl
Jyk7CiAgICAgICAgb3ZlcmxheUVsLmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJhc3luYy1jaGVj
ayIgYXJpYS1sYWJlbD0i5bey5a6M5oiQIj48c3ZnIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0i
bm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMi44IiBzdHJva2UtbGlu
ZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiPjxwYXRoIGQ9Ik01IDEzbDQgNEwx
OSA3Ii8+PC9zdmc+PC9kaXY+JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVtb3ZlQXN5bmNP
dmVybGF5KG92ZXJsYXlFbCwgY29udGFpbmVyLCBzaGFrZSA9IGZhbHNlKSB7CiAgICAgICAgaWYg
KG92ZXJsYXlFbCkgb3ZlcmxheUVsLnJlbW92ZSgpOwogICAgICAgIGlmIChzaGFrZSAmJiBjb250
YWluZXIpIHsKICAgICAgICAgIGNvbnRhaW5lci5jbGFzc0xpc3QucmVtb3ZlKCdkbGctc2hha2Un
KTsKICAgICAgICAgIHZvaWQgY29udGFpbmVyLm9mZnNldFdpZHRoOwogICAgICAgICAgY29udGFp
bmVyLmNsYXNzTGlzdC5hZGQoJ2RsZy1zaGFrZScpOwogICAgICAgICAgc2V0VGltZW91dCgoKSA9
PiBjb250YWluZXIuY2xhc3NMaXN0LnJlbW92ZSgnZGxnLXNoYWtlJyksIDM1MCk7CiAgICAgICAg
fQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBtdXRhdGUocGF0aCwgbWV0aG9kLCBib2R5
LCBzdWNjZXNzTXNnLCBvcHRzID0ge30pIHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJu
IG51bGw7CiAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgY29uc3QgYnRuID0gb3B0
cy5idG4gfHwgbnVsbDsKICAgICAgICBjb25zdCBwcmV2VGV4dCA9IGJ0biA/IGJ0bi50ZXh0Q29u
dGVudCA6ICcnOwogICAgICAgIGlmIChidG4pIHsKICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9IHRy
dWU7CiAgICAgICAgICBpZiAob3B0cy5sb2FkaW5nVGV4dCkgYnRuLnRleHRDb250ZW50ID0gb3B0
cy5sb2FkaW5nVGV4dDsKICAgICAgICB9CiAgICAgICAgY29uc3Qgb3ZlcmxheSA9IG9wdHMub3Zl
cmxheUNvbnRhaW5lcgogICAgICAgICAgPyBzaG93QXN5bmNPdmVybGF5KG9wdHMub3ZlcmxheUNv
bnRhaW5lciwgb3B0cy5sb2FkaW5nVGl0bGUgfHwgb3B0cy5sb2FkaW5nVGV4dCB8fCAn5aSE55CG
5Lit4oCmJywgb3B0cy5sb2FkaW5nU3ViIHx8ICcnKQogICAgICAgICAgOiBudWxsOwogICAgICAg
IHRyeSB7CiAgICAgICAgICBjb25zdCByZXMgPSBhd2FpdCByZXF1ZXN0KHBhdGgsIHsKICAgICAg
ICAgICAgbWV0aG9kLAogICAgICAgICAgICBib2R5OiBib2R5ID09PSB1bmRlZmluZWQgPyB1bmRl
ZmluZWQgOiBKU09OLnN0cmluZ2lmeShib2R5KQogICAgICAgICAgfSk7CiAgICAgICAgICBjb25z
dCByZXN1bHQgPSByZXMgfHwgeyBvazogdHJ1ZSB9OwogICAgICAgICAgaWYgKG92ZXJsYXkpIHsK
ICAgICAgICAgICAgbWFya092ZXJsYXlTdWNjZXNzKG92ZXJsYXksIG9wdHMuc3VjY2Vzc1RpdGxl
IHx8ICfmk43kvZzlrozmiJAnLCBvcHRzLnN1Y2Nlc3NTdWIgfHwgJycpOwogICAgICAgICAgICBh
d2FpdCBzbGVlcCg0NTApOwogICAgICAgICAgfQogICAgICAgICAgaWYgKHR5cGVvZiBvcHRzLm9u
U3VjY2VzcyA9PT0gJ2Z1bmN0aW9uJykgewogICAgICAgICAgICBhd2FpdCBvcHRzLm9uU3VjY2Vz
cyhyZXN1bHQpOwogICAgICAgICAgfQogICAgICAgICAgcmVtb3ZlQXN5bmNPdmVybGF5KG92ZXJs
YXksIG9wdHMub3ZlcmxheUNvbnRhaW5lciwgZmFsc2UpOwogICAgICAgICAgaWYgKHN1Y2Nlc3NN
c2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAg
ICAgIHJldHVybiByZXN1bHQ7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICByZW1v
dmVBc3luY092ZXJsYXkob3ZlcmxheSwgb3B0cy5vdmVybGF5Q29udGFpbmVyLCB0cnVlKTsKICAg
ICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJldHVybiBudWxsOwog
ICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAg
ICBpZiAoYnRuKSB7CiAgICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9IGZhbHNlOwogICAgICAgICAg
ICBidG4udGV4dENvbnRlbnQgPSBwcmV2VGV4dDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAg
IH0KCiAgICAgIC8qIFZpZXcgTW9kZSBUb2dnbGUgKi8KICAgICAgZnVuY3Rpb24gc2V0Vmlld01v
ZGUobW9kZSkgewogICAgICAgIHN0YXRlLnZpZXdNb2RlID0gbW9kZTsKICAgICAgICBjYXJkc0Jv
eC5zdHlsZS5kaXNwbGF5ID0gbW9kZSA9PT0gJ2NhcmQnID8gJ2dyaWQnIDogJ25vbmUnOwogICAg
ICAgIHRhYmxlQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAndGFibGUnID8gJ2Jsb2NrJyA6
ICdub25lJzsKICAgICAgICAkKCcjbW9kZS1jYXJkJykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZl
JywgbW9kZSA9PT0gJ2NhcmQnKTsKICAgICAgICAkKCcjbW9kZS10YWJsZScpLmNsYXNzTGlzdC50
b2dnbGUoJ2FjdGl2ZScsIG1vZGUgPT09ICd0YWJsZScpOwogICAgICB9CiAgICAgICQoJyNtb2Rl
LWNhcmQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHNldFZpZXdNb2RlKCdjYXJk
JykpOwogICAgICAkKCcjbW9kZS10YWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkg
PT4gc2V0Vmlld01vZGUoJ3RhYmxlJykpOwoKICAgICAgLyogTWFuYWdlIERyYXdlciAqLwogICAg
ICBmdW5jdGlvbiBvcGVuRHJhd2VyKHVzZXIpIHsKICAgICAgICBzdGF0ZS5kcmF3ZXJVc2VyID0g
dXNlci51c2VybmFtZTsKICAgICAgICAkKCcjZC1uYW1lJykudGV4dENvbnRlbnQgPSB1c2VyLnVz
ZXJuYW1lOwogICAgICAgICQoJyNkLXJvbGUnKS50ZXh0Q29udGVudCA9IGAke3VzZXIuaXNfYWRt
aW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke3BvcnRzVGV4dCh1c2VyKX1g
OwogICAgICAgICQoJyNkLW5vdGUnKS52YWx1ZSA9IHVzZXIubm90ZSB8fCAnJzsKICAgICAgICAk
KCcjZC1xdW90YScpLnZhbHVlID0gdXNlci5xdW90YV9nYiA/PyAwOwogICAgICAgICQoJyNkLW1v
ZGUnKS52YWx1ZSA9IHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ25vcm1hbCcgOiAnY2Ft
cHVzJzsKICAgICAgICAkKCcjZC1leHAnKS52YWx1ZSA9IHVzZXIuaXNfYWRtaW4gPyAnJyA6ICh1
c2VyLmV4cGlyZXNfYXQgfHwgJycpOwoKICAgICAgICAkKCcjZC1leHAtZmllbGQnKS5zdHlsZS5k
aXNwbGF5ID0gdXNlci5pc19hZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1k
YW5nZXItem9uZScpLnN0eWxlLmRpc3BsYXkgPSB1c2VyLmlzX2FkbWluID8gJ25vbmUnIDogJ2dy
aWQnOwogICAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVzZXIuZW5hYmxl
ZCA/ICflgZznlKjor6XnlKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CgogICAgICAgIGRyYXdl
ck1hc2suY2xhc3NMaXN0LmFkZCgnb3BlbicpOwogICAgICAgIGRyYXdlci5jbGFzc0xpc3QuYWRk
KCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1oaWRkZW4nLCAnZmFs
c2UnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY2xvc2VEcmF3ZXIoKSB7CiAgICAgICAgY2xv
c2VEYXRlUGlja2VyKCk7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNlciA9IG51bGw7CiAgICAgICAg
ZHJhd2VyTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLmNsYXNz
TGlzdC5yZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0QXR0cmlidXRlKCdhcmlhLWhp
ZGRlbicsICd0cnVlJyk7CiAgICAgIH0KCiAgICAgIC8qIEN1c3RvbSAzLVN0ZXAgQ2FsZW5kYXIg
UGlja2VyIChZZWFyIDIwMjUtOTk5OSAtPiBNb250aCAtPiBEYXkpICovCiAgICAgIGNvbnN0IERQ
X01JTl9ZRUFSID0gMjAyNTsKICAgICAgY29uc3QgRFBfTUFYX1lFQVIgPSA5OTk5OwogICAgICBj
b25zdCBkcE1hc2sgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdkaXYnKTsKICAgICAgZHBNYXNr
LmNsYXNzTmFtZSA9ICdkcC1tYXNrJzsKICAgICAgY29uc3QgZHBFbCA9IGRvY3VtZW50LmNyZWF0
ZUVsZW1lbnQoJ2RpdicpOwogICAgICBkcEVsLmNsYXNzTmFtZSA9ICdkcC1wb3BvdmVyJzsKICAg
ICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ3JvbGUnLCAnZGlhbG9nJyk7CiAgICAgIGRwRWwuc2V0QXR0
cmlidXRlKCdhcmlhLWxhYmVsJywgJ+mAieaLqeWIsOacn+aXpeacnycpOwogICAgICBjb25zdCBk
cCA9IHsgb3BlbjogZmFsc2UsIHRhcmdldDogbnVsbCwgbW9kZTogJ2RheScsIHZpZXdZZWFyOiAy
MDI1LCB2aWV3TW9udGg6IDEsIHllYXJQYWdlU3RhcnQ6IDIwMjUgfTsKCiAgICAgIGZ1bmN0aW9u
IHBhcnNlWW1kUGFydHMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezR9KS0oXGR7Mn0p
LShcZHsyfSkkLy5leGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSByZXR1cm4gbnVsbDsK
ICAgICAgICByZXR1cm4gW051bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pLCBOdW1iZXIobVszXSld
OwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGZtdFltZCh5LCBtLCBkKSB7CiAgICAgICAgcmV0dXJu
IGAke1N0cmluZyh5KS5wYWRTdGFydCg0LCAnMCcpfS0ke1N0cmluZyhtKS5wYWRTdGFydCgyLCAn
MCcpfS0ke1N0cmluZyhkKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAgICAgIH0KICAgICAgZnVuY3Rp
b24gZGF5c0luTW9udGgoeSwgbSkgewogICAgICAgIHJldHVybiBuZXcgRGF0ZShEYXRlLlVUQyh5
LCBtLCAwKSkuZ2V0VVRDRGF0ZSgpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZERheXNDbGFt
cGVkKHltZCwgZGVsdGFEYXlzKSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBwYXJzZVltZFBhcnRz
KHltZCk7CiAgICAgICAgaWYgKCFwYXJ0cykgcmV0dXJuIHltZDsKICAgICAgICBjb25zdCBkdCA9
IG5ldyBEYXRlKERhdGUuVVRDKHBhcnRzWzBdLCBwYXJ0c1sxXSAtIDEsIHBhcnRzWzJdICsgZGVs
dGFEYXlzKSk7CiAgICAgICAgaWYgKGR0LmdldFVUQ0Z1bGxZZWFyKCkgPiBEUF9NQVhfWUVBUikg
cmV0dXJuICc5OTk5LTEyLTMxJzsKICAgICAgICByZXR1cm4gZm10WW1kKGR0LmdldFVUQ0Z1bGxZ
ZWFyKCksIGR0LmdldFVUQ01vbnRoKCkgKyAxLCBkdC5nZXRVVENEYXRlKCkpOwogICAgICB9CiAg
ICAgIGZ1bmN0aW9uIGFkZFllYXJzQ2xhbXBlZCh5bWQsIGRlbHRhWWVhcnMpIHsKICAgICAgICBj
b25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBhcnRzKSByZXR1
cm4geW1kOwogICAgICAgIGNvbnN0IG55ID0gcGFydHNbMF0gKyBkZWx0YVllYXJzOwogICAgICAg
IGlmIChueSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAgICAgIGNvbnN0
IG5kID0gTWF0aC5taW4ocGFydHNbMl0sIGRheXNJbk1vbnRoKG55LCBwYXJ0c1sxXSkpOwogICAg
ICAgIHJldHVybiBmbXRZbWQobnksIHBhcnRzWzFdLCBuZCk7CiAgICAgIH0KICAgICAgZnVuY3Rp
b24geWVhclBhZ2VTdGFydEZvcih5ZWFyKSB7CiAgICAgICAgY29uc3QgY2xhbXBlZCA9IE1hdGgu
bWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgeWVhcikpOwogICAgICAgIGNv
bnN0IHN0YXJ0ID0gRFBfTUlOX1lFQVIgKyBNYXRoLmZsb29yKChjbGFtcGVkIC0gRFBfTUlOX1lF
QVIpIC8gMTIpICogMTI7CiAgICAgICAgcmV0dXJuIE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEs
IHN0YXJ0KTsKICAgICAgfQogICAgICBmdW5jdGlvbiBwb3NpdGlvbkRhdGVQaWNrZXIoKSB7CiAg
ICAgICAgaWYgKCFkcC5vcGVuIHx8ICFkcC50YXJnZXQpIHJldHVybjsKICAgICAgICBjb25zdCBy
ZWN0ID0gZHAudGFyZ2V0LmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAgICAgIGNvbnN0IHB3
ID0gMjk2OwogICAgICAgIGNvbnN0IHBoID0gZHBFbC5vZmZzZXRIZWlnaHQgfHwgMzIwOwogICAg
ICAgIGNvbnN0IGxlZnQgPSBNYXRoLm1heCgxMiwgTWF0aC5taW4od2luZG93LmlubmVyV2lkdGgg
LSBwdyAtIDEyLCByZWN0LmxlZnQpKTsKICAgICAgICBjb25zdCBzcGFjZUJlbG93ID0gd2luZG93
LmlubmVySGVpZ2h0IC0gcmVjdC5ib3R0b207CiAgICAgICAgY29uc3QgdG9wID0gc3BhY2VCZWxv
dyA+PSBwaCArIDEwCiAgICAgICAgICA/IHJlY3QuYm90dG9tICsgNgogICAgICAgICAgOiBNYXRo
Lm1heCgxMiwgcmVjdC50b3AgLSBwaCAtIDYpOwogICAgICAgIGRwRWwuc3R5bGUubGVmdCA9IGAk
e01hdGgucm91bmQobGVmdCl9cHhgOwogICAgICAgIGRwRWwuc3R5bGUudG9wID0gYCR7TWF0aC5y
b3VuZCh0b3ApfXB4YDsKICAgICAgfQogICAgICBmdW5jdGlvbiByZW5kZXJEYXRlUGlja2VyKCkg
ewogICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAgICAgY29uc3QgdFBh
cnRzID0gcGFyc2VZbWRQYXJ0cyh0b2RheUNuKSB8fCBbMjAyNSwgMSwgMV07CiAgICAgICAgY29u
c3QgW3RZLCB0TV0gPSB0UGFydHM7CiAgICAgICAgY29uc3QgbWluQWN0aXZlWWVhciA9IE1hdGgu
bWF4KERQX01JTl9ZRUFSLCB0WSk7CiAgICAgICAgY29uc3Qgc2VsVmFsID0gZHAudGFyZ2V0ID8g
ZHAudGFyZ2V0LnZhbHVlLnRyaW0oKSA6ICcnOwogICAgICAgIGNvbnN0IHNlbFBhcnRzID0gcGFy
c2VZbWRQYXJ0cyhzZWxWYWwpOwogICAgICAgIGxldCBoZWFkSHRtbCA9ICcnOwogICAgICAgIGxl
dCBib2R5SHRtbCA9ICcnOwoKICAgICAgICBpZiAoZHAubW9kZSA9PT0gJ3llYXInKSB7CiAgICAg
ICAgICBjb25zdCBzdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhf
WUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0KSk7CiAgICAgICAgICBkcC55ZWFyUGFnZVN0YXJ0
ID0gc3RhcnQ7CiAgICAgICAgICBjb25zdCBlbmQgPSBzdGFydCArIDExOwogICAgICAgICAgaGVh
ZEh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+CiAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0i
eS0xMDAiIHRpdGxlPSLliY0gMTAwIOW5tCIgJHtzdGFydCA8PSBEUF9NSU5fWUVBUiA/ICdkaXNh
YmxlZCcgOiAnJ30+wqs8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1p
Y29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEyIiB0aXRsZT0i5LiK5LiA6aG1IiAk
e3N0YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8L2J1dHRvbj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJkcC1yYW5nZS1sYWJlbCI+
JHtzdGFydH3igJMke2VuZH08L3NwYW4+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1n
cm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1
dHRvbiIgZGF0YS1kcD0ieSsxMiIgdGl0bGU9IuS4i+S4gOmhtSIgJHtlbmQgPj0gRFBfTUFYX1lF
QVIgPyAnZGlzYWJsZWQnIDogJyd9PuKAujwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InkrMTAwIiB0aXRsZT0i
5ZCOIDEwMCDlubQiICR7ZW5kID49IERQX01BWF9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7Cuzwv
YnV0dG9uPgogICAgICAgICAgICA8L2Rpdj5gOwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsK
ICAgICAgICAgIGZvciAobGV0IHkgPSBzdGFydDsgeSA8PSBlbmQ7IHkrKykgewogICAgICAgICAg
ICBjb25zdCBkaXNhYmxlZCA9IHkgPCB0WTsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSBzZWxQ
YXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0geTsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHkg
PT09IHRZOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJkcC1jZWxsJHtp
c1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3RlZCcgOiAnJ30i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC15ZWFyPSIke3l9IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVk
JyA6ICcnfT4ke3l9PC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9
IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAg
ICAgIH0gZWxzZSBpZiAoZHAubW9kZSA9PT0gJ21vbnRoJykgewogICAgICAgICAgY29uc3QgY2Fu
UHJldlllYXIgPSBkcC52aWV3WWVhciA+IG1pbkFjdGl2ZVllYXI7CiAgICAgICAgICBjb25zdCBj
YW5OZXh0WWVhciA9IGRwLnZpZXdZZWFyIDwgRFBfTUFYX1lFQVI7CiAgICAgICAgICBoZWFkSHRt
bCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kcD0ibXktcHJldiIgdGl0bGU9IuS4iuS4gOW5tCIgJHtjYW5QcmV2WWVhciA/ICcn
IDogJ2Rpc2FibGVkJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRw
LXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ0by15ZWFyIiB0aXRsZT0i6YCJ5oup
5bm05Lu9Ij4ke2RwLnZpZXdZZWFyfeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1uZXh0IiB0aXRsZT0i
5LiL5LiA5bm0IiAke2Nhbk5leHRZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLo8L2J1dHRvbj5g
OwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IG0gPSAxOyBt
IDw9IDEyOyBtKyspIHsKICAgICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSBkcC52aWV3WWVhciA8
IHRZIHx8IChkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA8IHRNKTsKICAgICAgICAgICAgY29uc3Qg
aXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0gZHAudmlld1llYXIgJiYgc2VsUGFy
dHNbMV0gPT09IG07CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSBkcC52aWV3WWVhciA9PT0g
dFkgJiYgbSA9PT0gdE07CiAgICAgICAgICAgIGNlbGxzLnB1c2goYDxidXR0b24gY2xhc3M9ImRw
LWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNTZWwgPyAnIGlzLXNlbGVjdGVk
JyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLW1vbnRoPSIke219IiAke2Rpc2FibGVkID8g
J2Rpc2FibGVkJyA6ICcnfT4ke2195pyIPC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAg
ICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08
L2Rpdj5gOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBhdE1pbk1vbnRoID0gZHAu
dmlld1llYXIgPCB0WSB8fCAoZHAudmlld1llYXIgPT09IHRZICYmIGRwLnZpZXdNb250aCA8PSB0
TSkgfHwgKGRwLnZpZXdZZWFyIDw9IERQX01JTl9ZRUFSICYmIGRwLnZpZXdNb250aCA8PSAxKTsK
ICAgICAgICAgIGNvbnN0IGF0TWF4TW9udGggPSBkcC52aWV3WWVhciA+PSBEUF9NQVhfWUVBUiAm
JiBkcC52aWV3TW9udGggPj0gMTI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibS1wcmV2
IiB0aXRsZT0i5LiK5Liq5pyIIiAke2F0TWluTW9udGggPyAnZGlzYWJsZWQnIDogJyd9PuKAuTwv
YnV0dG9uPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC10aXRsZS1ncm91cCI+CiAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9
InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0PC9idXR0b24+
CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtZHA9InRvLW1vbnRoIiB0aXRsZT0i6YCJ5oup5pyI5Lu9Ij4ke2RwLnZpZXdNb250aH3m
nIg8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0tbmV4dCIgdGl0bGU9IuS4i+S4
quaciCIgJHthdE1heE1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7igLo8L2J1dHRvbj5gOwogICAg
ICAgICAgY29uc3QgZmlyc3REYXkgPSBuZXcgRGF0ZShEYXRlLlVUQyhkcC52aWV3WWVhciwgZHAu
dmlld01vbnRoIC0gMSwgMSkpLmdldFVUQ0RheSgpOwogICAgICAgICAgY29uc3QgdG90YWxEYXlz
ID0gZGF5c0luTW9udGgoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCk7CiAgICAgICAgICBjb25z
dCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBmaXJzdERheTsgaSsr
KSBjZWxscy5wdXNoKCc8c3Bhbj48L3NwYW4+Jyk7CiAgICAgICAgICBmb3IgKGxldCBkID0gMTsg
ZCA8PSB0b3RhbERheXM7IGQrKykgewogICAgICAgICAgICBjb25zdCB5bWQgPSBmbXRZbWQoZHAu
dmlld1llYXIsIGRwLnZpZXdNb250aCwgZCk7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0g
eW1kIDwgdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHltZCA9PT0gdG9kYXlD
bjsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSB5bWQgPT09IHNlbFZhbDsKICAgICAgICAgICAg
Y2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMtdG9kYXkn
IDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24iIGRhdGEt
ZHAtZGF5PSIke3ltZH0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7ZH08L2J1dHRv
bj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYAogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJkcC13ZWVrZGF5cyI+PHNwYW4+5pelPC9zcGFuPjxzcGFuPuS4gDwvc3Bhbj48c3Bh
bj7kuow8L3NwYW4+PHNwYW4+5LiJPC9zcGFuPjxzcGFuPuWbmzwvc3Bhbj48c3Bhbj7kupQ8L3Nw
YW4+PHNwYW4+5YWtPC9zcGFuPjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1kYXlz
Ij4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfQoKICAgICAgICBkcEVsLmlubmVy
SFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWhlYWQiPiR7aGVhZEh0bWx9PC9kaXY+
CiAgICAgICAgICAke2JvZHlIdG1sfQogICAgICAgICAgPGRpdiBjbGFzcz0iZHAtZm9vdCI+CiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXF1aWNrLWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0
dG9uIGNsYXNzPSJkcC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMzAi
PiszMOWkqTwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0
biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNrPSI5MCI+Kzkw5aSpPC9idXR0b24+CiAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHAtcXVpY2s9IjF5Ij4rMeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIGNsZWFyIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHAtcXVpY2s9ImNsZWFyIj7msLjkuI3ov4fmnJ88L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7
CiAgICAgICAgcG9zaXRpb25EYXRlUGlja2VyKCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gb3Bl
bkRhdGVQaWNrZXIoaW5wdXRFbCkgewogICAgICAgIGNvbnN0IHRvZGF5UGFydHMgPSBwYXJzZVlt
ZFBhcnRzKGdldFRvZGF5Q24oKSkgfHwgWzIwMjUsIDEsIDFdOwogICAgICAgIGNvbnN0IHNlbFBh
cnRzID0gcGFyc2VZbWRQYXJ0cyhpbnB1dEVsLnZhbHVlLnRyaW0oKSk7CiAgICAgICAgY29uc3Qg
YmFzZSA9IHNlbFBhcnRzIHx8IHRvZGF5UGFydHM7CiAgICAgICAgZHAudGFyZ2V0ID0gaW5wdXRF
bDsKICAgICAgICBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihE
UF9NQVhfWUVBUiwgYmFzZVswXSkpOwogICAgICAgIGRwLnZpZXdNb250aCA9IE1hdGgubWF4KDEs
IE1hdGgubWluKDEyLCBiYXNlWzFdKSk7CiAgICAgICAgZHAueWVhclBhZ2VTdGFydCA9IHllYXJQ
YWdlU3RhcnRGb3IoZHAudmlld1llYXIpOwogICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAg
ICBkcC5vcGVuID0gdHJ1ZTsKCiAgICAgICAgY29uc3QgaG9zdCA9IGlucHV0RWwuY2xvc2VzdCgn
ZGlhbG9nJykgfHwgZG9jdW1lbnQuYm9keTsKICAgICAgICBpZiAoZHBNYXNrLnBhcmVudE5vZGUg
IT09IGhvc3QpIGhvc3QuYXBwZW5kQ2hpbGQoZHBNYXNrKTsKICAgICAgICBpZiAoZHBFbC5wYXJl
bnROb2RlICE9PSBob3N0KSBob3N0LmFwcGVuZENoaWxkKGRwRWwpOwogICAgICAgIGRwTWFzay5j
bGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHBFbC5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7
CiAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGNsb3Nl
RGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4pIHJldHVybjsKICAgICAgICBkcC5v
cGVuID0gZmFsc2U7CiAgICAgICAgZHAudGFyZ2V0ID0gbnVsbDsKICAgICAgICBkcE1hc2suY2xh
c3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0LnJlbW92ZSgnb3Bl
bicpOwogICAgICB9CgogICAgICBkcE1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBjbG9z
ZURhdGVQaWNrZXIpOwogICAgICB3aW5kb3cuYWRkRXZlbnRMaXN0ZW5lcigncmVzaXplJywgcG9z
aXRpb25EYXRlUGlja2VyKTsKICAgICAgZHBFbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUg
PT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbicpOwogICAg
ICAgIGlmICghYnRuIHx8IGJ0bi5kaXNhYmxlZCkgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0
YXNldC5kcCkgewogICAgICAgICAgY29uc3QgYWN0ID0gYnRuLmRhdGFzZXQuZHA7CiAgICAgICAg
ICBpZiAoYWN0ID09PSAndG8teWVhcicpIHsgZHAueWVhclBhZ2VTdGFydCA9IHllYXJQYWdlU3Rh
cnRGb3IoZHAudmlld1llYXIpOyBkcC5tb2RlID0gJ3llYXInOyB9CiAgICAgICAgICBlbHNlIGlm
IChhY3QgPT09ICd0by1tb250aCcpIHsgZHAubW9kZSA9ICdtb250aCc7IH0KICAgICAgICAgIGVs
c2UgaWYgKGFjdCA9PT0gJ3ktMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBf
TUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChh
Y3QgPT09ICd5LTEyJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIs
IGRwLnllYXJQYWdlU3RhcnQgLSAxMik7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3kr
MTInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55
ZWFyUGFnZVN0YXJ0ICsgMTIpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5KzEwMCcp
IHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQ
YWdlU3RhcnQgKyAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1wcmV2Jykg
eyBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBkcC52aWV3WWVhciAtIDEpOyB9
CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1uZXh0JykgeyBkcC52aWV3WWVhciA9IE1h
dGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyB9CiAgICAgICAgICBlbHNlIGlm
IChhY3QgPT09ICdtLXByZXYnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEp
IHsgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmlld1llYXIgLSAxKTsg
ZHAudmlld01vbnRoID0gMTI7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggLT0gMTsK
ICAgICAgICAgIH0gZWxzZSBpZiAoYWN0ID09PSAnbS1uZXh0JykgewogICAgICAgICAgICBpZiAo
ZHAudmlld01vbnRoID09PSAxMikgeyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFS
LCBkcC52aWV3WWVhciArIDEpOyBkcC52aWV3TW9udGggPSAxOyB9CiAgICAgICAgICAgIGVsc2Ug
ZHAudmlld01vbnRoICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgICByZW5kZXJEYXRlUGlja2Vy
KCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5k
cFllYXIpIHsKICAgICAgICAgIGRwLnZpZXdZZWFyID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRwWWVh
cik7CiAgICAgICAgICBkcC5tb2RlID0gJ21vbnRoJzsKICAgICAgICAgIHJlbmRlckRhdGVQaWNr
ZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0
LmRwTW9udGgpIHsKICAgICAgICAgIGRwLnZpZXdNb250aCA9IE51bWJlcihidG4uZGF0YXNldC5k
cE1vbnRoKTsKICAgICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICAgIHJlbmRlckRhdGVQ
aWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRh
c2V0LmRwRGF5KSB7CiAgICAgICAgICBpZiAoZHAudGFyZ2V0KSBkcC50YXJnZXQudmFsdWUgPSBi
dG4uZGF0YXNldC5kcERheTsKICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgICAg
cmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBRdWljaykgewogICAg
ICAgICAgY29uc3QgcSA9IGJ0bi5kYXRhc2V0LmRwUXVpY2s7CiAgICAgICAgICBjb25zdCB0b2Rh
eUNuID0gZ2V0VG9kYXlDbigpOwogICAgICAgICAgaWYgKGRwLnRhcmdldCkgewogICAgICAgICAg
ICBpZiAocSA9PT0gJ2NsZWFyJykgZHAudGFyZ2V0LnZhbHVlID0gJyc7CiAgICAgICAgICAgIGVs
c2UgaWYgKHEgPT09ICczMCcpIGRwLnRhcmdldC52YWx1ZSA9IGFkZERheXNDbGFtcGVkKHRvZGF5
Q24sIDMwKTsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzkwJykgZHAudGFyZ2V0LnZhbHVl
ID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgOTApOwogICAgICAgICAgICBlbHNlIGlmIChxID09
PSAnMXknKSBkcC50YXJnZXQudmFsdWUgPSBhZGRZZWFyc0NsYW1wZWQodG9kYXlDbiwgMSk7CiAg
ICAgICAgICB9CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAgICAgIH0p
OwoKICAgICAgWycjZC1leHAnLCAnI2MtZXhwJ10uZm9yRWFjaChzZWwgPT4gewogICAgICAgIGNv
bnN0IGVsID0gJChzZWwpOwogICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkg
PT4gb3BlbkRhdGVQaWNrZXIoZWwpKTsKICAgICAgICBlbC5hZGRFdmVudExpc3RlbmVyKCdrZXlk
b3duJywgZSA9PiB7CiAgICAgICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicgfHwgZS5rZXkgPT09
ICcgJykgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAgIG9wZW5E
YXRlUGlja2VyKGVsKTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgfSk7CgogICAgICBj
cmVhdGVEaWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAgICAgICAgaWYg
KHN0YXRlLmJ1c3kpIHsgZS5wcmV2ZW50RGVmYXVsdCgpOyByZXR1cm47IH0KICAgICAgICBpZiAo
ZHAub3BlbikgewogICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgY2xvc2VE
YXRlUGlja2VyKCk7CiAgICAgICAgfQogICAgICB9KTsKICAgICAgW2RlbGV0ZURpYWxvZywgcmVz
ZXREaWFsb2ddLmZvckVhY2goZGxnID0+IHsKICAgICAgICBkbGcuYWRkRXZlbnRMaXN0ZW5lcign
Y2FuY2VsJywgZSA9PiB7CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgZS5wcmV2ZW50RGVmYXVs
dCgpOwogICAgICAgIH0pOwogICAgICB9KTsKICAgICAgY3JlYXRlRGlhbG9nLmFkZEV2ZW50TGlz
dGVuZXIoJ2Nsb3NlJywgY2xvc2VEYXRlUGlja2VyKTsKCiAgICAgIGRyYXdlck1hc2suYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUuYnVzeSkgY2xvc2VEcmF3ZXIo
KTsgfSk7CiAgICAgICQoJyNkLWNsb3NlJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9
PiB7IGlmICghc3RhdGUuYnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAgICQoJyNkLWV4cC1j
bGVhcicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcjZC1leHAnKS52YWx1
ZSA9ICcnOyBjbG9zZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgIGRvY3VtZW50LmFkZEV2ZW50TGlz
dGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICBpZiAoZS5rZXkgPT09ICdFc2NhcGUnKSB7
CiAgICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7
CiAgICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgICAgICByZXR1cm47CiAgICAg
ICAgICB9CiAgICAgICAgICBpZiAoc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVsbCAmJiAhcmVzZXRE
aWFsb2cub3BlbiAmJiAhZGVsZXRlRGlhbG9nLm9wZW4gJiYgIXJlc2V0UmVzdWx0RGlhbG9nLm9w
ZW4pIHsKICAgICAgICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICAgIH0KICAgICAgICB9CiAg
ICAgIH0pOwoKICAgICAgJCgnI2RyYXdlci1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0
JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0
IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2Vy
VXNlcik7CiAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgY29uc3QgZXhwaXJlc0F0
ID0gdXNlci5pc19hZG1pbiA/ICcnIDogJCgnI2QtZXhwJykudmFsdWUudHJpbSgpOwogICAgICAg
IGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkp
IHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPl
haUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47
CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICBxdW90YV9nYjog
TnVtYmVyKCQoJyNkLXF1b3RhJykudmFsdWUpLAogICAgICAgICAgbm90ZTogJCgnI2Qtbm90ZScp
LnZhbHVlLnRyaW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAg
IHN1Yl9tb2RlOiAkKCcjZC1tb2RlJykudmFsdWUKICAgICAgICB9OwogICAgICAgIGF3YWl0IG11
dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFt
ZSl9L3Byb2ZpbGVgLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHBheWxvYWQsCiAgICAg
ICAgICBg5bey5pu05pawICR7dXNlci51c2VybmFtZX0g55qE6LWE5paZYCwKICAgICAgICAgIHsK
ICAgICAgICAgICAgYnRuOiAkKCcjZC1zYXZlJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn
5L+d5a2Y5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjogZHJhd2VyRWwsCiAg
ICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+ato+WcqOS/neWtmOi1hOaWmeKApicsCiAgICAgICAg
ICAgIGxvYWRpbmdTdWI6ICfmraPlnKjlhpnlhaXmlbDmja7lupPlubbmm7TmlrDnlKjmiLforqLp
mIUnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICfotYTmlpnlt7Lkv53lrZgnLAogICAgICAg
ICAgICBvblN1Y2Nlc3M6ICgpID0+IGNsb3NlRHJhd2VyKCkKICAgICAgICAgIH0KICAgICAgICAp
OwogICAgICB9KTsKCiAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdj
bGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmlu
ZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNl
ciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgY29uc3QgbmV4dEVuYWJsZWQgPSAh
dXNlci5lbmFibGVkOwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAg
IGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3N0YXR1c2AsCiAg
ICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgeyBlbmFibGVkOiBuZXh0RW5hYmxlZCB9LAogICAg
ICAgICAgYOeUqOaItyAke3VzZXIudXNlcm5hbWV9IOW3siR7bmV4dEVuYWJsZWQgPyAn5ZCv55So
JyA6ICflgZznlKgnfWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2QtdG9nZ2xl
LWJ0bicpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogbmV4dEVuYWJsZWQgPyAn5ZCv55So5Lit
4oCmJyA6ICflgZznlKjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAo
cmVzKSB7CiAgICAgICAgICBjb25zdCB1cGRhdGVkID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUu
dXNlcm5hbWUgPT09IHVzZXIudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHVwZGF0ZWQpICQoJyNk
LXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVwZGF0ZWQuZW5hYmxlZCA/ICflgZznlKjor6Xn
lKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgICQo
JyNkLXJlc2V0LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAg
IGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUu
ZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVybjsK
ICAgICAgICAkKCcjcmVzZXQtY29weScpLnRleHRDb250ZW50ID0gYOehruiupOmHjee9riAke3Vz
ZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOS4juiKgueCueWvhueggeWQl++8n+mHjee9ruWQ
juaXp+iuoumYhemTvuaOpeWSjOaXp+WvhueggeWwhueri+WNs+WkseaViO+8jOW3sui/nuaOpeiu
vuWkh+S8mumprOS4iuaWree9keOAgmA7CiAgICAgICAgcmVzZXREaWFsb2cuc2hvd01vZGFsKCk7
CiAgICAgIH0pOwoKICAgICAgJCgnI3Jlc2V0LWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVyKCdj
bGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRyYXdl
clVzZXI7CiAgICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGF3YWl0IG11dGF0
ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfS9yZXNl
dC1jcmVkZW50aWFsc2AsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICB7fSwKICAgICAgICAg
ICcnLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNyZXNldC1jb25maXJtJyksCiAg
ICAgICAgICAgIGxvYWRpbmdUZXh0OiAn6YeN572u5Lit4oCmJywKICAgICAgICAgICAgb3Zlcmxh
eUNvbnRhaW5lcjogcmVzZXREaWFsb2csCiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+ato+Wc
qOmHjee9ruWHreaNruKApicsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjova7mjaLo
rqLpmIXku6TniYzkuI7oioLngrnlr4bnoIEnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICfl
h63mja7lt7Lph43nva4nLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5jIHJlcyA9PiB7CiAg
ICAgICAgICAgICAgYXdhaXQgc21vb3RoQ2xvc2VEaWFsb2cocmVzZXREaWFsb2cpOwogICAgICAg
ICAgICAgIHN0YXRlLnJlc2V0UmVzdWx0VXJsID0gcmVzLnN1YnNjcmlwdGlvbiB8fCAnJzsKICAg
ICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LWNvcHknKS50ZXh0Q29udGVudCA9IGDlt7Lph43n
va4gJHt1c2VybmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB77yM5pen5Yet6K+B
5bey56uL5Y2z5aSx5pWI44CCYDsKICAgICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LXVybCcp
LnRleHRDb250ZW50ID0gc3RhdGUucmVzZXRSZXN1bHRVcmw7CiAgICAgICAgICAgICAgaWYgKHN0
YXRlLnJlc2V0UmVzdWx0VXJsKSB7CiAgICAgICAgICAgICAgICBhd2FpdCBjb3B5VGV4dChzdGF0
ZS5yZXNldFJlc3VsdFVybCwgYCR7dXNlcm5hbWV9IOeahOaWsOiuoumYheWcsOWdgOW3suiHquWK
qOWkjeWItmApOwogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICB0b2FzdChg
JHt1c2VybmFtZX0g55qE6K6i6ZiF5LiO5a+G56CB5bey6YeN572uYCk7CiAgICAgICAgICAgICAg
fQogICAgICAgICAgICAgIHJlc2V0UmVzdWx0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAgICAg
ICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAkKCcjcmVzZXQtcmVz
dWx0LWNvcHktYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAg
aWYgKHN0YXRlLnJlc2V0UmVzdWx0VXJsKSBjb3B5VGV4dChzdGF0ZS5yZXNldFJlc3VsdFVybCwg
J+aWsOiuoumYheWcsOWdgOW3suWkjeWIticpOwogICAgICB9KTsKCiAgICAgICQoJyNkLWRlbGV0
ZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCB1
c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVz
ZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAg
JCgnI2RlbGV0ZS1jb3B5JykudGV4dENvbnRlbnQgPSBg5Yig6ZmkICR7dXNlci51c2VybmFtZX0g
5ZCO77yM5YW26K6i6ZiF5Zyw5Z2A5ZKMIEh5c3RlcmlhMiAvIFRVSUMg5Yet5o2u5bCG56uL5Y2z
5aSx5pWI77yM5q2k5pON5L2c5LiN5Y+v5pKk6ZSA44CCYDsKICAgICAgICBkZWxldGVEaWFsb2cu
c2hvd01vZGFsKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RlbGV0ZS1jb25maXJtJykuYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlcm5hbWUg
PSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5hbWUpIHJldHVybjsKICAgICAg
ICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVz
ZXJuYW1lKX1gLAogICAgICAgICAgJ0RFTEVURScsCiAgICAgICAgICB1bmRlZmluZWQsCiAgICAg
ICAgICBg55So5oi3ICR7dXNlcm5hbWV9IOW3suWIoOmZpGAsCiAgICAgICAgICB7CiAgICAgICAg
ICAgIGJ0bjogJCgnI2RlbGV0ZS1jb25maXJtJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn
5Yig6Zmk5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjogZGVsZXRlRGlhbG9n
LAogICAgICAgICAgICBsb2FkaW5nVGl0bGU6IGDmraPlnKjliKDpmaQgJHt1c2VybmFtZX3igKZg
LAogICAgICAgICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo5riF55CG5pWw5o2u5bqT6K6w5b2V5bm2
5Zue5pS256uv5Y+jJywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So5oi35bey5Yig6Zmk
JywKICAgICAgICAgICAgb25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAgICAgICAgICAgYXdh
aXQgc21vb3RoQ2xvc2VEaWFsb2coZGVsZXRlRGlhbG9nKTsKICAgICAgICAgICAgICBjbG9zZURy
YXdlcigpOwogICAgICAgICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7Cgog
ICAgICAvKiBDYXJkICYgVGFibGUgQ2xpY2sgRGVsZWdhdGlvbiAqLwogICAgICBmdW5jdGlvbiBo
YW5kbGVVc2VyQWN0aW9uKGUpIHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0
KCdbZGF0YS1hY3Rpb25dJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBjb25z
dCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IGJ0bi5kYXRhc2V0
LnVzZXIpOwogICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0YXNl
dC5hY3Rpb24gPT09ICdjb3B5JykgewogICAgICAgICAgY29weVRleHQodXNlci5zdWJzY3JpcHRp
b24sIGAke3VzZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOW3suWkjeWItmApOwogICAgICAg
IH0gZWxzZSBpZiAoYnRuLmRhdGFzZXQuYWN0aW9uID09PSAnbWFuYWdlJykgewogICAgICAgICAg
b3BlbkRyYXdlcih1c2VyKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgY2FyZHNCb3guYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCBoYW5kbGVVc2VyQWN0aW9uKTsKICAgICAgdGFibGVCb2R5LmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CgogICAgICAvKiBDcmVh
dGUgVXNlciBEaWFsb2cgKi8KICAgICAgJCgnI2FkZC11c2VyLWJ0bicpLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICQoJyNjLXVzZXJuYW1lJykudmFsdWUgPSAnJzsK
ICAgICAgICAkKCcjYy1xdW90YScpLnZhbHVlID0gJzEwMCc7CiAgICAgICAgJCgnI2Mtbm90ZScp
LnZhbHVlID0gJyc7CiAgICAgICAgJCgnI2MtbW9kZScpLnZhbHVlID0gJ2NhbXB1cyc7CiAgICAg
ICAgJCgnI2MtZXhwJykudmFsdWUgPSAnJzsKICAgICAgICBjcmVhdGVEaWFsb2cuc2hvd01vZGFs
KCk7CiAgICAgICAgJCgnI2MtdXNlcm5hbWUnKS5mb2N1cygpOwogICAgICB9KTsKICAgICAgJCgn
I2MtZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7ICQoJyNjLWV4
cCcpLnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAgJCgnI2NyZWF0ZS1m
b3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5w
cmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gJCgnI2MtdXNlcm5hbWUn
KS52YWx1ZS50cmltKCk7CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gJCgnI2MtZXhwJykudmFs
dWUudHJpbSgpOwogICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0k
Ly50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/k
uI3mraPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7
CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAg
ICAgICAgICB1c2VybmFtZSwKICAgICAgICAgIHF1b3RhX2diOiBOdW1iZXIoJCgnI2MtcXVvdGEn
KS52YWx1ZSksCiAgICAgICAgICBub3RlOiAkKCcjYy1ub3RlJykudmFsdWUudHJpbSgpLAogICAg
ICAgICAgZXhwaXJlc19hdDogZXhwaXJlc0F0LAogICAgICAgICAgc3ViX21vZGU6ICQoJyNjLW1v
ZGUnKS52YWx1ZQogICAgICAgIH07CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy91
c2VycycsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICBwYXlsb2FkLAogICAgICAgICAgYOeU
qOaItyAke3VzZXJuYW1lfSDlt7LliJvlu7pgLAogICAgICAgICAgewogICAgICAgICAgICBidG46
ICQoJyNjLXN1Ym1pdCcpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+WIm+W7uuS4reKApics
CiAgICAgICAgICAgIG92ZXJsYXlDb250YWluZXI6IGNyZWF0ZURpYWxvZywKICAgICAgICAgICAg
bG9hZGluZ1RpdGxlOiBg5q2j5Zyo5Yib5bu6ICR7dXNlcm5hbWV94oCmYCwKICAgICAgICAgICAg
bG9hZGluZ1N1YjogJ+ato+WcqOWGmeWFpeaVsOaNruW6k+W5tueUn+aIkOWPjOWNj+iuruiKgueC
ueS4juiuoumYhScsCiAgICAgICAgICAgIHN1Y2Nlc3NUaXRsZTogJ+eUqOaIt+W3suWIm+W7uics
CiAgICAgICAgICAgIG9uU3VjY2VzczogYXN5bmMgKCkgPT4gewogICAgICAgICAgICAgIGF3YWl0
IHNtb290aENsb3NlRGlhbG9nKGNyZWF0ZURpYWxvZyk7CiAgICAgICAgICAgIH0KICAgICAgICAg
IH0KICAgICAgICApOwogICAgICB9KTsKCiAgICAgIC8qIERpYWxvZyBjbG9zZSBidXR0b25zICov
CiAgICAgICQkKCdbZGF0YS1jbG9zZV0nKS5mb3JFYWNoKGJ0biA9PiB7CiAgICAgICAgYnRuLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICAgY29uc3QgZGxnID0gJChg
IyR7YnRuLmRhdGFzZXQuY2xvc2V9YCk7CiAgICAgICAgICBpZiAoZGxnICYmIGRsZy5vcGVuKSBk
bGcuY2xvc2UoKTsKICAgICAgICB9KTsKICAgICAgfSk7CgogICAgICAvKiBTZXR0aW5ncyBGb3Jt
ICovCiAgICAgIGZ1bmN0aW9uIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpIHsKICAgICAgICBjb25z
dCBzdyA9ICQoJyNzZXQtYXV0by1kaXNhYmxlJyk7CiAgICAgICAgc3cuY2xhc3NMaXN0LnRvZ2ds
ZSgnb24nLCBzdGF0ZS5hdXRvRGlzYWJsZSk7CiAgICAgICAgc3cuc2V0QXR0cmlidXRlKCdhcmlh
LWNoZWNrZWQnLCBTdHJpbmcoc3RhdGUuYXV0b0Rpc2FibGUpKTsKICAgICAgfQogICAgICAkKCcj
c2V0LWF1dG8tZGlzYWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAg
ICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gIXN0YXRlLmF1dG9EaXNhYmxlOwogICAgICAgIHN0YXRl
LnNldHRpbmdzRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwog
ICAgICB9KTsKICAgICAgJCgnI3NldC1xdW90YS10YicpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0
JywgKCkgPT4geyBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7CiAgICAgICQoJyNzZXQt
cmVzZXQtZGF5JykuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7IHN0YXRlLnNldHRp
bmdzRGlydHkgPSB0cnVlOyB9KTsKCiAgICAgICQoJyNzZXR0aW5ncy1mb3JtJykuYWRkRXZlbnRM
aXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgp
OwogICAgICAgIGNvbnN0IHF1b3RhVGIgPSBOdW1iZXIoJCgnI3NldC1xdW90YS10YicpLnZhbHVl
KTsKICAgICAgICBjb25zdCByZXNldERheSA9IHBhcnNlSW50KCQoJyNzZXQtcmVzZXQtZGF5Jyku
dmFsdWUsIDEwKTsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShxdW90YVRiKSB8fCBxdW90
YVRiIDw9IDApIHsKICAgICAgICAgIHRvYXN0KCfmnI3liqHlmajmnIjmtYHph4/kuIrpmZDlv4Xp
obvlpKfkuo4gMCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBp
ZiAoIU51bWJlci5pc0ludGVnZXIocmVzZXREYXkpIHx8IHJlc2V0RGF5IDwgMSB8fCByZXNldERh
eSA+IDMxKSB7CiAgICAgICAgICB0b2FzdCgn6LSm5Y2V6YeN572u5pel5b+F6aG75Li6IDHigJMz
MSDkuYvpl7TnmoTmlbTmlbAnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
ICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy9zZXJ2ZXItcXVvdGEn
LAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsKICAgICAgICAgICAgcXVvdGFfdGI6IHF1
b3RhVGIsCiAgICAgICAgICAgIGJpbGxpbmdfcmVzZXRfZGF5OiByZXNldERheSwKICAgICAgICAg
ICAgYXV0b19kaXNhYmxlX292ZXJfcXVvdGE6IHN0YXRlLmF1dG9EaXNhYmxlCiAgICAgICAgICB9
LAogICAgICAgICAgJ+i0puWNleS4jumFjemineiuvue9ruW3suS/neWtmCcsCiAgICAgICAgICB7
CiAgICAgICAgICAgIGJ0bjogJCgnI3NldHRpbmdzLXN1Ym1pdCcpLAogICAgICAgICAgICBsb2Fk
aW5nVGV4dDogJ+S/neWtmOS4reKApicKICAgICAgICAgIH0KICAgICAgICApOwogICAgICAgIGlm
IChyZXMpIHN0YXRlLnNldHRpbmdzRGlydHkgPSBmYWxzZTsKICAgICAgfSk7CgogICAgICAvKiBT
ZXJ2ZXIgSGVhbHRoICg1cyBpbmRlcGVuZGVudCBwb2xsaW5nIHZpYSBHRVQgYXBpL3N5c3RlbSkg
Ki8KICAgICAgZnVuY3Rpb24gZm9ybWF0VXB0aW1lKHNlYykgewogICAgICAgIGlmIChzZWMgPT09
IG51bGwgfHwgc2VjID09PSB1bmRlZmluZWQgfHwgIU51bWJlci5pc0Zpbml0ZShOdW1iZXIoc2Vj
KSkgfHwgTnVtYmVyKHNlYykgPCAwKSByZXR1cm4gJ+KAlCc7CiAgICAgICAgY29uc3QgdG90YWwg
PSBNYXRoLmZsb29yKE51bWJlcihzZWMpKTsKICAgICAgICBjb25zdCBkID0gTWF0aC5mbG9vcih0
b3RhbCAvIDg2NDAwKTsKICAgICAgICBjb25zdCBoID0gTWF0aC5mbG9vcigodG90YWwgJSA4NjQw
MCkgLyAzNjAwKTsKICAgICAgICBjb25zdCBtID0gTWF0aC5mbG9vcigodG90YWwgJSAzNjAwKSAv
IDYwKTsKICAgICAgICBjb25zdCBzID0gdG90YWwgJSA2MDsKICAgICAgICBpZiAoZCA+IDApIHJl
dHVybiBg5bey6L+Q6KGMICR7ZH3lpKkgJHtofeWwj+aXtiAke2195YiGYDsKICAgICAgICBpZiAo
aCA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7aH3lsI/ml7YgJHttfeWIhmA7CiAgICAgICAgaWYg
KG0gPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2195YiGICR7c33np5JgOwogICAgICAgIHJldHVy
biBg5bey6L+Q6KGMICR7c33np5JgOwogICAgICB9CgogICAgICBmdW5jdGlvbiBzZXRTeXNCYXIo
dmFsSWQsIGJhcklkLCBwY3QpIHsKICAgICAgICBjb25zdCB2YWxFbCA9ICQodmFsSWQpOwogICAg
ICAgIGNvbnN0IGJhckVsID0gJChiYXJJZCk7CiAgICAgICAgaWYgKHBjdCA9PT0gbnVsbCB8fCBw
Y3QgPT09IHVuZGVmaW5lZCB8fCAhTnVtYmVyLmlzRmluaXRlKE51bWJlcihwY3QpKSkgewogICAg
ICAgICAgdmFsRWwudGV4dENvbnRlbnQgPSAn4oCUJzsKICAgICAgICAgIGJhckVsLnN0eWxlLndp
ZHRoID0gJzAlJzsKICAgICAgICAgIGJhckVsLmNsYXNzTmFtZSA9ICcnOwogICAgICAgICAgcmV0
dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBuID0gTWF0aC5tYXgoMCwgTWF0aC5taW4oMTAw
LCBOdW1iZXIocGN0KSkpOwogICAgICAgIHZhbEVsLnRleHRDb250ZW50ID0gYCR7bi50b0ZpeGVk
KDEpfSVgOwogICAgICAgIGJhckVsLnN0eWxlLndpZHRoID0gYCR7bi50b0ZpeGVkKDEpfSVgOwog
ICAgICAgIGJhckVsLmNsYXNzTmFtZSA9IG4gPj0gOTAgPyAnZGFuZ2VyJyA6IG4gPj0gNzUgPyAn
d2FybicgOiAnJzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyU3lzdGVtKGRhdGEpIHsK
ICAgICAgICBjb25zdCBzYiA9IGRhdGEuc2luZ19ib3ggfHwge307CiAgICAgICAgY29uc3QgYmFk
Z2UgPSAkKCcjc3lzLXN0YXR1cy1iYWRnZScpOwogICAgICAgIGNvbnN0IHN0ID0gU3RyaW5nKHNi
LmFjdGl2ZV9zdGF0ZSB8fCAndW5rbm93bicpOwogICAgICAgIGlmIChzdCA9PT0gJ2FjdGl2ZScp
IHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSBnb29kJzsKICAgICAgICAgIGJh
ZGdlLnRleHRDb250ZW50ID0gJ+i/kOihjOS4rSc7CiAgICAgICAgfSBlbHNlIGlmIChzdCA9PT0g
J2RyeS1ydW4nKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgYWNjZW50JzsK
ICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+aymeebkumihOiniCc7CiAgICAgICAgfSBl
bHNlIGlmIChzdCA9PT0gJ2luYWN0aXZlJyB8fCBzdCA9PT0gJ2ZhaWxlZCcgfHwgc3QgPT09ICdk
ZWFjdGl2YXRpbmcnKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZGFuZ2Vy
JzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+W3suWBnOatoic7CiAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSc7CiAgICAgICAgICBiYWRn
ZS50ZXh0Q29udGVudCA9IHN0ID09PSAndW5rbm93bicgPyAn54q25oCB5pyq55+lJyA6IHN0Owog
ICAgICAgIH0KICAgICAgICAkKCcjc3lzLXVwdGltZScpLnRleHRDb250ZW50ID0gZm9ybWF0VXB0
aW1lKHNiLnVwdGltZV9zZWNvbmRzKTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtY3B1LXZhbCcs
ICcjc3lzLWNwdS1iYXInLCBkYXRhLmNwdV9wZXJjZW50KTsKICAgICAgICBzZXRTeXNCYXIoJyNz
eXMtbWVtLXZhbCcsICcjc3lzLW1lbS1iYXInLCBkYXRhLm1lbW9yeSA/IGRhdGEubWVtb3J5LnBl
cmNlbnQgOiBudWxsKTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtZGlzay12YWwnLCAnI3N5cy1k
aXNrLWJhcicsIGRhdGEuZGlzayA/IGRhdGEuZGlzay5wZXJjZW50IDogbnVsbCk7CgogICAgICAg
IGNvbnN0IHBhcnRzID0gW107CiAgICAgICAgaWYgKGRhdGEubWVtb3J5ICYmIGRhdGEubWVtb3J5
LnRvdGFsX2J5dGVzKSB7CiAgICAgICAgICBwYXJ0cy5wdXNoKGDlhoXlrZggJHtmb3JtYXRCeXRl
cyhkYXRhLm1lbW9yeS51c2VkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRhdGEubWVtb3J5LnRv
dGFsX2J5dGVzKX1gKTsKICAgICAgICB9CiAgICAgICAgaWYgKGRhdGEuZGlzayAmJiBkYXRhLmRp
c2sudG90YWxfYnl0ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1c2goYOejgeebmCAke2Zvcm1hdEJ5
dGVzKGRhdGEuZGlzay51c2VkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlzay50b3Rh
bF9ieXRlcyl9YCk7CiAgICAgICAgfQogICAgICAgICQoJyNzeXMtZGV0YWlsJykudGV4dENvbnRl
bnQgPSBwYXJ0cy5sZW5ndGgKICAgICAgICAgID8gYCR7cGFydHMuam9pbignIMK3ICcpfSDCtyDm
r48gNSDnp5LliLfmlrBgCiAgICAgICAgICA6IChzdCA9PT0gJ2RyeS1ydW4nID8gJ+aymeebkumi
hOiniOaooeW8j++8iOaXoOWuv+S4u+acuui1hOa6kOaVsOaNru+8iScgOiAn5b2T5YmN546v5aKD
5pqC5LiN5pSv5oyB5Li75py66LWE5rqQ6YeH6ZuGJyk7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1
bmN0aW9uIGxvYWRTeXN0ZW0oKSB7CiAgICAgICAgaWYgKHN0YXRlLnN5c0xvYWRpbmcpIHJldHVy
bjsKICAgICAgICBzdGF0ZS5zeXNMb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAg
ICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9zeXN0ZW0nKTsKICAgICAgICAgIHJlbmRl
clN5c3RlbShkYXRhKTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICAkKCcjc3lzLWRl
dGFpbCcpLnRleHRDb250ZW50ID0gJ+WBpeW6t+ebkeaOp+aaguaXtuS4jeWPr+eUqO+8jOWwhuiH
quWKqOmHjeivleKApic7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLnN5c0xv
YWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIC8qIERpcmVjdCBSdWxlcyAo
TGVmdC1SaWdodCBTcGxpdCBQYW5lICsgZVRMRCsxIE5vcm1hbGl6YXRpb24pICovCiAgICAgIGNv
bnN0IE1VTFRJX1BBUlRfU1VGRklYRVMgPSBuZXcgU2V0KFsKICAgICAgICAnZWR1LmNuJywgJ2dv
di5jbicsICdjb20uY24nLCAnbmV0LmNuJywgJ29yZy5jbicsICdhYy5jbicsICdtaWwuY24nLAog
ICAgICAgICdjby51aycsICdhYy51aycsICdvcmcudWsnLCAnZ292LnVrJywKICAgICAgICAnY28u
anAnLCAnYWMuanAnLCAnbmUuanAnLCAnb3IuanAnLCAnZ28uanAnLAogICAgICAgICdjb20uaGsn
LCAnZWR1LmhrJywgJ2dvdi5oaycsICdvcmcuaGsnLAogICAgICAgICdjb20udHcnLCAnZWR1LnR3
JywgJ2dvdi50dycsICdvcmcudHcnLAogICAgICAgICdjb20uYXUnLCAnZWR1LmF1JywgJ2dvdi5h
dScsCiAgICAgICAgJ2NvbS5zZycsICdlZHUuc2cnLAogICAgICAgICdjby5rcicsICdhYy5rcicK
ICAgICAgXSk7CgogICAgICBjb25zdCBEUl9HUk9VUF9NRVRBID0gewogICAgICAgIGNuX3BhcGVy
czogeyB0aXRsZTogJ+S4reaWh+iuuuaWh+W6kycsIGRlc2M6ICfnn6XnvZEgLyDkuIfmlrkgLyDn
u7Tmma4gLyDotoXmmJ/nrYknIH0sCiAgICAgICAgZW5fcGFwZXJzOiB7IHRpdGxlOiAn6Iux5paH
6K665paH5bqTJywgZGVzYzogJ0lFRUUgLyBFbHNldmllciAvIFNwcmluZ2VyIC8gTmF0dXJlIOet
iScgfSwKICAgICAgICBjYW1wdXNfY29tbW9uOiB7IHRpdGxlOiAn5pWZ6IKy572RIGVkdS5jbics
IGRlc2M6ICflhajlm73pq5jmoKHlj4rnp5HnoJTpmaLmiYDln5/lkI0nIH0sCiAgICAgICAgY3Vz
dG9tOiB7IHRpdGxlOiAn6Ieq5a6a5LmJ55u06L+e572R56uZJywgZGVzYzogJ+aJi+WKqOa3u+WK
oOeahOWFtuS7luiuuuaWh+aIluagoeWbreermeeCuScgfQogICAgICB9OwoKICAgICAgZnVuY3Rp
b24gbm9ybWFsaXplUm9vdERvbWFpbihyYXcpIHsKICAgICAgICBsZXQgcyA9IFN0cmluZyhyYXcg
fHwgJycpLnRyaW0oKTsKICAgICAgICBpZiAoIXMpIHJldHVybiAnJzsKICAgICAgICBzID0gcy5y
ZXBsYWNlKC9eLVxzKi8sICcnKS50cmltKCk7CiAgICAgICAgY29uc3QgcnVsZU1hdGNoID0gL15E
T01BSU4oPzotU1VGRklYKT9ccyosXHMqKFteLFxzI10rKS9pLmV4ZWMocyk7CiAgICAgICAgaWYg
KHJ1bGVNYXRjaCkgcyA9IHJ1bGVNYXRjaFsxXS50cmltKCk7CiAgICAgICAgcyA9IHMucmVwbGFj
ZSgvXlthLXpBLVpdW2EtekEtWjAtOSsuLV0qOlwvXC8vLCAnJyk7CiAgICAgICAgcyA9IHMuc3Bs
aXQoL1svPyNdLylbMF07CiAgICAgICAgaWYgKHMuaW5jbHVkZXMoJ0AnKSkgcyA9IHMuc3BsaXQo
J0AnKS5wb3AoKTsKICAgICAgICBpZiAocy5zdGFydHNXaXRoKCdbJykpIHJldHVybiAnJzsKICAg
ICAgICBzID0gcy5zcGxpdCgnOicpWzBdLnRvTG93ZXJDYXNlKCkucmVwbGFjZSgvXlwuK3xcLisk
L2csICcnKTsKICAgICAgICBpZiAoIXMgfHwgcy5sZW5ndGggPiAyNTMgfHwgIXMuaW5jbHVkZXMo
Jy4nKSkgcmV0dXJuICcnOwogICAgICAgIGlmICgvXlxkKyg/OlwuXGQrKXszfSQvLnRlc3Qocykp
IHJldHVybiAnJzsKICAgICAgICBjb25zdCBsYWJlbHMgPSBzLnNwbGl0KCcuJyk7CiAgICAgICAg
Zm9yIChjb25zdCBsYmwgb2YgbGFiZWxzKSB7CiAgICAgICAgICBpZiAoIS9eW2EtejAtOV0oPzpb
YS16MC05LV17MCw2MX1bYS16MC05XSk/JC8udGVzdChsYmwpKSByZXR1cm4gJyc7CiAgICAgICAg
fQogICAgICAgIGlmICghL1thLXpdLy50ZXN0KGxhYmVsc1tsYWJlbHMubGVuZ3RoIC0gMV0pKSBy
ZXR1cm4gJyc7CiAgICAgICAgaWYgKE1VTFRJX1BBUlRfU1VGRklYRVMuaGFzKHMpKSByZXR1cm4g
czsKICAgICAgICBpZiAobGFiZWxzLmxlbmd0aCA+PSAzICYmIE1VTFRJX1BBUlRfU1VGRklYRVMu
aGFzKGxhYmVscy5zbGljZSgtMikuam9pbignLicpKSkgewogICAgICAgICAgcmV0dXJuIGxhYmVs
cy5zbGljZSgtMykuam9pbignLicpOwogICAgICAgIH0KICAgICAgICByZXR1cm4gbGFiZWxzLnNs
aWNlKC0yKS5qb2luKCcuJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldEdyb3VwSWRzKCkg
ewogICAgICAgIGNvbnN0IGlkcyA9IEFycmF5LmlzQXJyYXkoc3RhdGUuZHJEYXRhLmFsbF9ncm91
cHMpICYmIHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzLmxlbmd0aAogICAgICAgICAgPyBzdGF0ZS5k
ckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgOiBbJ2NuX3BhcGVycycsICdlbl9wYXBlcnMnLCAn
Y2FtcHVzX2NvbW1vbicsICdjdXN0b20nXTsKICAgICAgICByZXR1cm4gaWRzOwogICAgICB9Cgog
ICAgICBmdW5jdGlvbiBnZXRQcmVzZXRJbmZvKGdpZCkgewogICAgICAgIGNvbnN0IHByZXNldHMg
PSBzdGF0ZS5kckRhdGEucHJlc2V0cyB8fCB7fTsKICAgICAgICBsZXQgZW50cnkgPSBudWxsOwog
ICAgICAgIGlmIChBcnJheS5pc0FycmF5KHByZXNldHMpKSB7CiAgICAgICAgICBlbnRyeSA9IHBy
ZXNldHMuZmluZChwID0+IHAgJiYgcC5pZCA9PT0gZ2lkKSB8fCBudWxsOwogICAgICAgIH0gZWxz
ZSBpZiAocHJlc2V0cyAmJiB0eXBlb2YgcHJlc2V0cyA9PT0gJ29iamVjdCcpIHsKICAgICAgICAg
IGVudHJ5ID0gcHJlc2V0c1tnaWRdIHx8IG51bGw7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGZh
bGxiYWNrID0gRFJfR1JPVVBfTUVUQVtnaWRdIHx8IHsgdGl0bGU6IGdpZCwgZGVzYzogJycgfTsK
ICAgICAgICBsZXQgcmF3RG9tYWlucyA9IFtdOwogICAgICAgIGlmIChBcnJheS5pc0FycmF5KGVu
dHJ5KSkgcmF3RG9tYWlucyA9IGVudHJ5OwogICAgICAgIGVsc2UgaWYgKGVudHJ5ICYmIHR5cGVv
ZiBlbnRyeSA9PT0gJ29iamVjdCcpIHJhd0RvbWFpbnMgPSBlbnRyeS5kb21haW5zIHx8IGVudHJ5
LnNpdGVzIHx8IFtdOwogICAgICAgIGNvbnN0IGRvbWFpbnMgPSByYXdEb21haW5zLm1hcChpdGVt
ID0+IHsKICAgICAgICAgIGlmICh0eXBlb2YgaXRlbSA9PT0gJ3N0cmluZycpIHJldHVybiB7IGRv
bWFpbjogaXRlbSwgbGFiZWw6IGl0ZW0gfTsKICAgICAgICAgIHJldHVybiB7IGRvbWFpbjogU3Ry
aW5nKGl0ZW0uZG9tYWluIHx8ICcnKSwgbGFiZWw6IFN0cmluZyhpdGVtLmxhYmVsIHx8IGl0ZW0u
bmFtZSB8fCBpdGVtLmRvbWFpbiB8fCAnJykgfTsKICAgICAgICB9KS5maWx0ZXIoaXRlbSA9PiBp
dGVtLmRvbWFpbik7CiAgICAgICAgcmV0dXJuIHsKICAgICAgICAgIGlkOiBnaWQsCiAgICAgICAg
ICB0aXRsZTogKGVudHJ5ICYmICFBcnJheS5pc0FycmF5KGVudHJ5KSAmJiAoZW50cnkudGl0bGUg
fHwgZW50cnkubmFtZSkpIHx8IGZhbGxiYWNrLnRpdGxlLAogICAgICAgICAgZGVzYzogKGVudHJ5
ICYmICFBcnJheS5pc0FycmF5KGVudHJ5KSAmJiBlbnRyeS5kZXNjKSB8fCBmYWxsYmFjay5kZXNj
LAogICAgICAgICAgZG9tYWlucwogICAgICAgIH07CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0
aW9uIGxvYWREaXJlY3RSdWxlcygpIHsKICAgICAgICBpZiAoc3RhdGUuZHJMb2FkaW5nKSByZXR1
cm47CiAgICAgICAgc3RhdGUuZHJMb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAg
ICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnKTsKICAgICAgICAg
IHN0YXRlLmRyRGF0YSA9IHsKICAgICAgICAgICAgcHJlc2V0czogZGF0YS5wcmVzZXRzIHx8IHt9
LAogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmVuYWJsZWRf
Z3JvdXBzKSA/IGRhdGEuZW5hYmxlZF9ncm91cHMgOiBbJ2N1c3RvbSddLAogICAgICAgICAgICBk
aXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJsZWRfZG9tYWlucykgPyBk
YXRhLmRpc2FibGVkX2RvbWFpbnMgOiBbXSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IEFy
cmF5LmlzQXJyYXkoZGF0YS5jdXN0b21fZW50cmllcykgPyBkYXRhLmN1c3RvbV9lbnRyaWVzIDog
W10sCiAgICAgICAgICAgIGFsbF9ncm91cHM6IEFycmF5LmlzQXJyYXkoZGF0YS5hbGxfZ3JvdXBz
KSAmJiBkYXRhLmFsbF9ncm91cHMubGVuZ3RoCiAgICAgICAgICAgICAgPyBkYXRhLmFsbF9ncm91
cHMKICAgICAgICAgICAgICA6IFsnY25fcGFwZXJzJywgJ2VuX3BhcGVycycsICdjYW1wdXNfY29t
bW9uJywgJ2N1c3RvbSddCiAgICAgICAgICB9OwogICAgICAgICAgc3RhdGUuZHJMb2FkZWQgPSB0
cnVlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9IGNhdGNoIChlcnIp
IHsKICAgICAgICAgIHJ1bGVzTmF2LmlubmVySFRNTCA9IGA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5
bGU9InBhZGRpbmc6MTJweDtjb2xvcjp2YXIoLS1kYW5nZXIpIj7liqDovb3lpLHotKXvvJoke2Vz
Y2FwZUh0bWwoZXJyLm1lc3NhZ2UpfTwvZGl2PmA7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAg
ICAgIHN0YXRlLmRyTG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5
bmMgZnVuY3Rpb24gc2F2ZURpcmVjdFJ1bGVzKG5leHRQYXlsb2FkLCBzdWNjZXNzTXNnKSB7CiAg
ICAgICAgaWYgKHN0YXRlLmRyU2F2aW5nKSByZXR1cm4gZmFsc2U7CiAgICAgICAgc3RhdGUuZHJT
YXZpbmcgPSB0cnVlOwogICAgICAgIGNvbnN0IGFkZEJ0biA9ICQoJyNkci1hZGQtYnRuJyk7CiAg
ICAgICAgaWYgKGFkZEJ0bikgYWRkQnRuLmRpc2FibGVkID0gdHJ1ZTsKICAgICAgICB0cnkgewog
ICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnLCB7CiAg
ICAgICAgICAgIG1ldGhvZDogJ1BVVCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5
KHsKICAgICAgICAgICAgICBlbmFibGVkX2dyb3VwczogbmV4dFBheWxvYWQuZW5hYmxlZF9ncm91
cHMsCiAgICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogbmV4dFBheWxvYWQuZGlzYWJsZWRf
ZG9tYWlucywKICAgICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dFBheWxvYWQuY3VzdG9t
X2VudHJpZXMKICAgICAgICAgICAgfSkKICAgICAgICAgIH0pOwogICAgICAgICAgc3RhdGUuZHJE
YXRhID0gewogICAgICAgICAgICBwcmVzZXRzOiBkYXRhLnByZXNldHMgfHwgc3RhdGUuZHJEYXRh
LnByZXNldHMsCiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEu
ZW5hYmxlZF9ncm91cHMpID8gZGF0YS5lbmFibGVkX2dyb3VwcyA6IG5leHRQYXlsb2FkLmVuYWJs
ZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRh
dGEuZGlzYWJsZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMgOiBuZXh0UGF5bG9h
ZC5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXkuaXNB
cnJheShkYXRhLmN1c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3VzdG9tX2VudHJpZXMgOiBuZXh0UGF5
bG9hZC5jdXN0b21fZW50cmllcywKICAgICAgICAgICAgYWxsX2dyb3VwczogQXJyYXkuaXNBcnJh
eShkYXRhLmFsbF9ncm91cHMpICYmIGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGggPyBkYXRhLmFsbF9n
cm91cHMgOiBzdGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgfTsKICAgICAgICAgIHN0
YXRlLmRyTG9hZGVkID0gdHJ1ZTsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAg
ICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4g
dHJ1ZTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdl
LCB0cnVlKTsKICAgICAgICAgIHJldHVybiBmYWxzZTsKICAgICAgICB9IGZpbmFsbHkgewogICAg
ICAgICAgc3RhdGUuZHJTYXZpbmcgPSBmYWxzZTsKICAgICAgICAgIGNvbnN0IGJ0bkFmdGVyID0g
JCgnI2RyLWFkZC1idG4nKTsKICAgICAgICAgIGlmIChidG5BZnRlcikgYnRuQWZ0ZXIuZGlzYWJs
ZWQgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGxhdGVuY3lDbGFz
cyhtcykgewogICAgICAgIGlmIChtcyA9PT0gbnVsbCB8fCBtcyA9PT0gdW5kZWZpbmVkKSByZXR1
cm4gJ2Zhc3QnOwogICAgICAgIGlmIChtcyA8IDE1MCkgcmV0dXJuICdmYXN0JzsKICAgICAgICBp
ZiAobXMgPD0gNDAwKSByZXR1cm4gJ21pZCc7CiAgICAgICAgcmV0dXJuICdzbG93JzsKICAgICAg
fQoKICAgICAgZnVuY3Rpb24gcmVuZGVyRG9tYWluQ2hlY2tCYWRnZShkb21haW4pIHsKICAgICAg
ICBjb25zdCByZXMgPSBzdGF0ZS5kckNoZWNrc1tkb21haW5dOwogICAgICAgIGlmICghcmVzKSBy
ZXR1cm4gJyc7CiAgICAgICAgaWYgKHJlcy5vaykgewogICAgICAgICAgY29uc3QgbGF0SHRtbCA9
IHJlcy5zdGF0dXMgPT09ICdzdWZmaXgnCiAgICAgICAgICAgID8gJzxzcGFuIGNsYXNzPSJkci1s
YXQgZmFzdCI+5ZCO57yAPC9zcGFuPicKICAgICAgICAgICAgOiAodHlwZW9mIHJlcy5sYXRlbmN5
X21zID09PSAnbnVtYmVyJwogICAgICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1sYXQgJHts
YXRlbmN5Q2xhc3MocmVzLmxhdGVuY3lfbXMpfSI+JHtyZXMubGF0ZW5jeV9tc31tczwvc3Bhbj5g
CiAgICAgICAgICAgICAgOiAnJyk7CiAgICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJkci1z
dGF0dXMiIHRpdGxlPSIke2VzY2FwZUh0bWwocmVzLm1lc3NhZ2UgfHwgJ+WPr+ato+W4uOi/nuaO
pScpfSI+PHNwYW4gY2xhc3M9ImRyLW1hcmstb2siPuKckzwvc3Bhbj4ke2xhdEh0bWx9PC9zcGFu
PmA7CiAgICAgICAgfQogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImRyLXN0YXR1cyIgdGl0
bGU9IiR7ZXNjYXBlSHRtbChyZXMubWVzc2FnZSB8fCAn5peg5rOV6L+e5o6lJyl9Ij48c3BhbiBj
bGFzcz0iZHItbWFyay1mYWlsIj7inJU8L3NwYW4+PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1
bmN0aW9uIGNvbGxlY3RHcm91cERvbWFpbnMoZ2lkKSB7CiAgICAgICAgY29uc3QgaW5mbyA9IGdl
dFByZXNldEluZm8oZ2lkKTsKICAgICAgICBjb25zdCBsaXN0ID0gaW5mby5kb21haW5zLm1hcChk
ID0+IGQuZG9tYWluKTsKICAgICAgICAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtd
KS5mb3JFYWNoKGUgPT4gewogICAgICAgICAgaWYgKGUuZ3JvdXAgPT09IGdpZCAmJiAhbGlzdC5p
bmNsdWRlcyhlLmRvbWFpbikpIGxpc3QucHVzaChlLmRvbWFpbik7CiAgICAgICAgfSk7CiAgICAg
ICAgcmV0dXJuIGxpc3Q7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxlY3RBbGxEaXJlY3RE
b21haW5zKCkgewogICAgICAgIGNvbnN0IGFsbCA9IFtdOwogICAgICAgIGNvbnN0IHNlZW4gPSBu
ZXcgU2V0KCk7CiAgICAgICAgZ2V0R3JvdXBJZHMoKS5mb3JFYWNoKGdpZCA9PiB7CiAgICAgICAg
ICBjb2xsZWN0R3JvdXBEb21haW5zKGdpZCkuZm9yRWFjaChkID0+IHsKICAgICAgICAgICAgaWYg
KCFzZWVuLmhhcyhkKSkgeyBzZWVuLmFkZChkKTsgYWxsLnB1c2goZCk7IH0KICAgICAgICAgIH0p
OwogICAgICAgIH0pOwogICAgICAgIHJldHVybiBhbGw7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IHN1bW1hcml6ZUNoZWNrcyhkb21haW5zKSB7CiAgICAgICAgbGV0IGNoZWNrZWQgPSAwLCBvayA9
IDAsIGZhaWwgPSAwOwogICAgICAgIGNvbnN0IGxhdHMgPSBbXTsKICAgICAgICBkb21haW5zLmZv
ckVhY2goZCA9PiB7CiAgICAgICAgICBjb25zdCByID0gc3RhdGUuZHJDaGVja3NbZF07CiAgICAg
ICAgICBpZiAoIXIpIHJldHVybjsKICAgICAgICAgIGNoZWNrZWQgKz0gMTsKICAgICAgICAgIGlm
IChyLm9rKSB7CiAgICAgICAgICAgIG9rICs9IDE7CiAgICAgICAgICAgIGlmICh0eXBlb2Ygci5s
YXRlbmN5X21zID09PSAnbnVtYmVyJykgbGF0cy5wdXNoKHIubGF0ZW5jeV9tcyk7CiAgICAgICAg
ICB9IGVsc2UgewogICAgICAgICAgICBmYWlsICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgfSk7
CiAgICAgICAgY29uc3QgYXZnID0gbGF0cy5sZW5ndGggPyBNYXRoLnJvdW5kKGxhdHMucmVkdWNl
KChhLCBiKSA9PiBhICsgYiwgMCkgLyBsYXRzLmxlbmd0aCkgOiBudWxsOwogICAgICAgIHJldHVy
biB7IHRvdGFsOiBkb21haW5zLmxlbmd0aCwgY2hlY2tlZCwgb2ssIGZhaWwsIGF2ZyB9OwogICAg
ICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBydW5EaXJlY3REb21haW5DaGVjayhkb21haW5zLCBs
YWJlbCkgewogICAgICAgIGlmIChzdGF0ZS5kckNoZWNraW5nKSByZXR1cm47CiAgICAgICAgaWYg
KCFkb21haW5zLmxlbmd0aCkgewogICAgICAgICAgdG9hc3QoJ+W9k+WJjeayoeacieWPr+ajgOa1
i+eahOe9keermScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBz
dGF0ZS5kckNoZWNraW5nID0gdHJ1ZTsKICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAg
ICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2RpcmVjdC1y
dWxlcy9jaGVjaycsIHsKICAgICAgICAgICAgbWV0aG9kOiAnUE9TVCcsCiAgICAgICAgICAgIGJv
ZHk6IEpTT04uc3RyaW5naWZ5KHsgZG9tYWlucyB9KQogICAgICAgICAgfSk7CiAgICAgICAgICAo
ZGF0YS5yZXN1bHRzIHx8IFtdKS5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICBpZiAoaXRl
bSAmJiBpdGVtLmRvbWFpbikgc3RhdGUuZHJDaGVja3NbaXRlbS5kb21haW5dID0gaXRlbTsKICAg
ICAgICAgIH0pOwogICAgICAgICAgY29uc3QgcyA9IGRhdGEuc3VtbWFyeSB8fCB7IG9rOiAwLCBm
YWlsOiAwIH07CiAgICAgICAgICB0b2FzdChgJHtsYWJlbH3lrozmiJDvvJrov57pgJogJHtzLm9r
fe+8jOWksei0pSAke3MuZmFpbH1gKTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAg
IHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAg
c3RhdGUuZHJDaGVja2luZyA9IGZhbHNlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsK
ICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlckRpcmVjdFJ1bGVzKCkgewog
ICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICBjb25zdCBlbmFi
bGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAg
ICAgIGNvbnN0IGRpc2FibGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9t
YWlucyB8fCBbXSk7CiAgICAgICAgY29uc3QgY3VzdG9tRW50cmllcyA9IHN0YXRlLmRyRGF0YS5j
dXN0b21fZW50cmllcyB8fCBbXTsKICAgICAgICBjb25zdCBhY3RpdmVDYXQgPSBzdGF0ZS5kckFj
dGl2ZUNhdDsKCiAgICAgICAgY29uc3QgY29uZmlndXJlZFVzZXJzID0gc3RhdGUudXNlcnMuZmls
dGVyKHUgPT4gQXJyYXkuaXNBcnJheSh1LmRpcmVjdF9ydWxlX2dyb3VwcykgJiYgdS5kaXJlY3Rf
cnVsZV9ncm91cHMubGVuZ3RoID4gMCkubGVuZ3RoOwogICAgICAgIGNvbnN0IGdsb2JhbFN1bW1h
cnkgPSBzdW1tYXJpemVDaGVja3MoY29sbGVjdEFsbERpcmVjdERvbWFpbnMoKSk7CiAgICAgICAg
Y29uc3QgZ2xvYmFsQXZnSHRtbCA9IGdsb2JhbFN1bW1hcnkuYXZnICE9PSBudWxsCiAgICAgICAg
ICA/IGA8c3BhbiBjbGFzcz0iZHItbGF0ICR7bGF0ZW5jeUNsYXNzKGdsb2JhbFN1bW1hcnkuYXZn
KX0iPuWdhyAke2dsb2JhbFN1bW1hcnkuYXZnfW1zPC9zcGFuPmAKICAgICAgICAgIDogJyc7CiAg
ICAgICAgY29uc3QgZ2xvYmFsU3RhdHVzSHRtbCA9IHN0YXRlLmRyQ2hlY2tpbmcKICAgICAgICAg
ID8gJzxzcGFuIGNsYXNzPSJkci1taW5pLXNwaW4iPjwvc3Bhbj48c3BhbiBjbGFzcz0idi1zdWIi
IHN0eWxlPSJtYXJnaW46MCI+5qOA5rWL5Lit4oCmPC9zcGFuPicKICAgICAgICAgIDogKGdsb2Jh
bFN1bW1hcnkuY2hlY2tlZAogICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItc3RhdC1vayI+
4pyTICR7Z2xvYmFsU3VtbWFyeS5va308L3NwYW4+PHNwYW4gY2xhc3M9ImRyLXN0YXQtZmFpbCI+
4pyVICR7Z2xvYmFsU3VtbWFyeS5mYWlsfTwvc3Bhbj4ke2dsb2JhbEF2Z0h0bWx9YAogICAgICAg
ICAgICA6IGA8c3BhbiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW46MCI+5YWxICR7Z2xvYmFs
U3VtbWFyeS50b3RhbH0g56uZIMK3IOacquajgOa1izwvc3Bhbj5gKTsKCiAgICAgICAgcnVsZXNO
YXYuaW5uZXJIVE1MID0gZ3JvdXBJZHMubWFwKGdpZCA9PiB7CiAgICAgICAgICBjb25zdCBpbmZv
ID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5hYmxl
ZFNldC5oYXMoZ2lkKTsKICAgICAgICAgIGNvbnN0IGN1c3RvbUluR3JvdXAgPSBjdXN0b21FbnRy
aWVzLmZpbHRlcihlID0+IGUuZ3JvdXAgPT09IGdpZCk7CiAgICAgICAgICBjb25zdCB0b3RhbENv
dW50ID0gaW5mby5kb21haW5zLmxlbmd0aCArIGN1c3RvbUluR3JvdXAubGVuZ3RoOwogICAgICAg
ICAgY29uc3Qgb25Db3VudCA9IGluZm8uZG9tYWlucy5maWx0ZXIoZCA9PiAhZGlzYWJsZWRTZXQu
aGFzKGQuZG9tYWluKSkubGVuZ3RoCiAgICAgICAgICAgICsgY3VzdG9tSW5Hcm91cC5maWx0ZXIo
ZSA9PiBlLmVuYWJsZWQgIT09IGZhbHNlKS5sZW5ndGg7CiAgICAgICAgICByZXR1cm4gYDxkaXYg
Y2xhc3M9InJ1bGUtY2F0JHthY3RpdmVDYXQgPT09IGdpZCA/ICcgYWN0aXZlJyA6ICcnfSIgZGF0
YS1kci1jYXQ9IiR7ZXNjYXBlSHRtbChnaWQpfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1p
bi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+JHtl
c2NhcGVIdG1sKGluZm8udGl0bGUpfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1
bGUtY2F0LXN1YiI+JHtpc0dyb3VwT24gPyBg5bey5ZCv55SoICR7b25Db3VudH0vJHt0b3RhbENv
dW50fSDkuKrnvZHnq5lgIDogJ+aVtOe7hOW3suWFs+mXrSd9PC9kaXY+CiAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzR3JvdXBPbiA/ICcgb24n
IDogJyd9IiB0eXBlPSJidXR0b24iIHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSIke2lzR3Jv
dXBPbn0iIGRhdGEtZHItdG9nZ2xlLWdyb3VwPSIke2VzY2FwZUh0bWwoZ2lkKX0iIGFyaWEtbGFi
ZWw9IuWIh+aNoiAke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9IOWFqOWxgOW8gOWFsyI+PC9idXR0
b24+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpICsgYAogICAgICAgICAg
PGRpdiBjbGFzcz0icnVsZXMtZGl2aWRlciI+PC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJk
ci1nbG9iYWwtY2hlY2siPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtcm93Ij4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+5YWo5bGA6L+e6YCa5oCn
PC9kaXY+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24i
IGRhdGEtZHItY2hlY2stYWxsPSIxIiAke3N0YXRlLmRyQ2hlY2tpbmcgPyAnZGlzYWJsZWQnIDog
Jyd9PiR7c3RhdGUuZHJDaGVja2luZyA/ICfmo4DmtYvkuK3igKYnIDogJ+WFqOmDqOajgOa1iyd9
PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1n
bG9iYWwtc3RhdHMiPiR7Z2xvYmFsU3RhdHVzSHRtbH08L2Rpdj4KICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0gJ3VzZXJzJyA/ICcg
YWN0aXZlJyA6ICcnfSIgZGF0YS1kci1jYXQ9InVzZXJzIj4KICAgICAgICAgICAgPGRpdiBzdHls
ZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXRpdGxl
Ij7nlJ/mlYjnlKjmiLc8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC1z
dWIiPuW3sumFjee9riAke2NvbmZpZ3VyZWRVc2Vyc30vJHtzdGF0ZS51c2Vycy5sZW5ndGh9IOS6
ujwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdl
JHtjb25maWd1cmVkVXNlcnMgPyAnIGdvb2QnIDogJyd9Ij4ke2NvbmZpZ3VyZWRVc2Vyc33kuro8
L3NwYW4+CiAgICAgICAgICA8L2Rpdj5gOwoKICAgICAgICBpZiAoYWN0aXZlQ2F0ID09PSAndXNl
cnMnKSB7CiAgICAgICAgICBjb25zdCB1c2VyUm93cyA9IHN0YXRlLnVzZXJzLm1hcCh1ID0+IHsK
ICAgICAgICAgICAgY29uc3QgdUdyb3VwcyA9IEFycmF5LmlzQXJyYXkodS5kaXJlY3RfcnVsZV9n
cm91cHMpID8gdS5kaXJlY3RfcnVsZV9ncm91cHMgOiBbXTsKICAgICAgICAgICAgY29uc3QgdW5h
bWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgICBjb25zdCBhbGxPbiA9IGdy
b3VwSWRzLmV2ZXJ5KGdpZCA9PiB1R3JvdXBzLmluY2x1ZGVzKGdpZCkpOwogICAgICAgICAgICBj
b25zdCBwaWxscyA9IGdyb3VwSWRzLm1hcChnaWQgPT4gewogICAgICAgICAgICAgIGNvbnN0IGlu
Zm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICAgICAgY29uc3QgY2hlY2tlZCA9IHVH
cm91cHMuaW5jbHVkZXMoZ2lkKTsKICAgICAgICAgICAgICBjb25zdCBnT2ZmID0gIWVuYWJsZWRT
ZXQuaGFzKGdpZCk7CiAgICAgICAgICAgICAgcmV0dXJuIGA8YnV0dG9uIGNsYXNzPSJncnAtcGls
bCR7Y2hlY2tlZCA/ICcgb24nIDogJyd9JHtnT2ZmID8gJyBnbG9iYWwtb2ZmJyA6ICcnfSIgdHlw
ZT0iYnV0dG9uIgogICAgICAgICAgICAgICAgdGl0bGU9IiR7Z09mZiA/ICfor6XliIbnu4TlnKjl
t6bkvqflhajlsYDlt7LlhbPpl63vvIjlj5bkuqTpm4bmmoLkuI3nlJ/mlYjvvIknIDogJ+eCueWH
u+WIh+aNouivpeeUqOaIt+aYr+WQpuWQr+eUqOatpOWIhue7hCd9IgogICAgICAgICAgICAgICAg
ZGF0YS1kci11c2VyLXBpbGw9IiR7dW5hbWV9IiBkYXRhLWRyLWdpZD0iJHtlc2NhcGVIdG1sKGdp
ZCl9Ij4ke2NoZWNrZWQgPyAn4pyTICcgOiAnJ30ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9JHtn
T2ZmID8gJ++8iOWFqOWxgOWFs++8iScgOiAnJ308L2J1dHRvbj5gOwogICAgICAgICAgICB9KS5q
b2luKCcnKTsKICAgICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0iIHN0eWxl
PSJmbGV4LWRpcmVjdGlvbjpjb2x1bW47YWxpZ24taXRlbXM6c3RyZXRjaDtnYXA6NnB4Ij4KICAg
ICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2p1
c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2dhcDoxMHB4Ij4KICAgICAgICAgICAgICAgIDxk
aXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjEwcHg7bWluLXdp
ZHRoOjAiPgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIke3UuaXNfYWRtaW4g
PyAnIGFkbScgOiAnJ30iIHN0eWxlPSJ3aWR0aDozMHB4O2hlaWdodDozMHB4O2ZvbnQtc2l6ZTox
MnB4O2JvcmRlci1yYWRpdXM6OHB4Ij4ke2VzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5z
bGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKX08L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBz
dHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUt
bmFtZSI+JHt1bmFtZX0ke3Uubm90ZSA/IGAgPHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9u
dC13ZWlnaHQ6NDAwIj7CtyAke2VzY2FwZUh0bWwodS5ub3RlKX08L3NwYW4+YCA6ICcnfTwvZGl2
PgogICAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC1zaXpl
OjExcHgiPiR7dS5zdWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAn5bi46KeE5YiG5rWBJyA6ICfmoKHl
m63lhY3mtYEnfSDCtyDlt7LpgIkgJHt1R3JvdXBzLmxlbmd0aH0vJHtncm91cElkcy5sZW5ndGh9
IOe7hDwvZGl2PgogICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRh
dGEtZHItdXNlci1hbGw9IiR7dW5hbWV9Ij4ke2FsbE9uID8gJ+a4heepuicgOiAn5YWo6YCJJ308
L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJn
cnAtcGlsbHMiPiR7cGlsbHN9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgICB9
KS5qb2luKCcnKTsKCiAgICAgICAgICBydWxlc0RldGFpbC5pbm5lckhUTUwgPSBgCiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFpbC1oZWFkIj4KICAgICAgICAgICAgICA8ZGl2Pgog
ICAgICAgICAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE2cHgiPueUn+aViOeUqOaI
t+S4juWIhue7hOmFjee9rjwvc3Ryb25nPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1z
dWIiPuaMieeUqOaIt+WLvumAieimgeWQr+eUqOeahOebtOi/nuWIhue7hO+8m+S4juW3puS+p+WI
hue7hOeahOWFqOWxgOW8gOWFs+WPluS6pOmbhueUn+aViDwvZGl2PgogICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6OHB4Ij4KICAg
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRy
LWJ1bGstdXNlcnM9ImFsbCI+5YWo5ZGY5YWo6YCJPC9idXR0b24+CiAgICAgICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1idWxrLXVzZXJzPSJu
b25lIj7lhajlkZjmuIXnqbo8L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6MTBweCI+
JHt1c2VyUm93cyB8fCAnPGRpdiBjbGFzcz0idi1zdWIiPuaaguaXoOeUqOaItzwvZGl2Pid9PC9k
aXY+YDsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CgogICAgICAgIGNvbnN0IGluZm8gPSBn
ZXRQcmVzZXRJbmZvKGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5hYmxl
ZFNldC5oYXMoYWN0aXZlQ2F0KTsKICAgICAgICBjb25zdCBjdXN0b21Jbkdyb3VwID0gY3VzdG9t
RW50cmllcwogICAgICAgICAgLm1hcCgoZW50cnksIGlkeCkgPT4gKHsgZW50cnksIGlkeCB9KSkK
ICAgICAgICAgIC5maWx0ZXIoaXRlbSA9PiBpdGVtLmVudHJ5Lmdyb3VwID09PSBhY3RpdmVDYXQp
OwoKICAgICAgICBjb25zdCBjdXN0b21DYXJkcyA9IGN1c3RvbUluR3JvdXAubWFwKCh7IGVudHJ5
LCBpZHggfSkgPT4gewogICAgICAgICAgY29uc3QgaXNPbiA9IGVudHJ5LmVuYWJsZWQgIT09IGZh
bHNlOwogICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0keyFpc0dyb3VwT24g
fHwgIWlzT24gPyAnIG9mZicgOiAnJ30iPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lk
dGg6MCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1uYW1lIj4ke2VzY2FwZUh0bWwo
ZW50cnkubGFiZWwgfHwgZW50cnkuZG9tYWluKX0gPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCIg
c3R5bGU9ImZvbnQtc2l6ZToxMHB4O3BhZGRpbmc6MXB4IDZweDttYXJnaW4tbGVmdDo0cHgiPuaW
sOWinjwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiI+
RE9NQUlOLVNVRkZJWCwke2VzY2FwZUh0bWwoZW50cnkuZG9tYWluKX08L2Rpdj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVt
czpjZW50ZXI7Z2FwOjZweDtmbGV4OjAgMCBhdXRvIj4KICAgICAgICAgICAgICAke3JlbmRlckRv
bWFpbkNoZWNrQmFkZ2UoZW50cnkuZG9tYWluKX0KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJzd2l0Y2gke2lzT24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2gi
IGFyaWEtY2hlY2tlZD0iJHtpc09ufSIgZGF0YS1kci10b2dnbGUtY3VzdG9tPSIke2lkeH0iIGFy
aWEtbGFiZWw9IuW8gOWFsyAke2VzY2FwZUh0bWwoZW50cnkuZG9tYWluKX0iPjwvYnV0dG9uPgog
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1kci1kZWwtY3VzdG9tPSIke2lkeH0iPuWIoDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0
IHByZXNldENhcmRzID0gaW5mby5kb21haW5zLm1hcChpdGVtID0+IHsKICAgICAgICAgIGNvbnN0
IGlzT24gPSAhZGlzYWJsZWRTZXQuaGFzKGl0ZW0uZG9tYWluKTsKICAgICAgICAgIHJldHVybiBg
PGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8ICFpc09uID8gJyBvZmYnIDogJyd9
Ij4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InNpdGUtbmFtZSI+JHtlc2NhcGVIdG1sKGl0ZW0ubGFiZWwgfHwgaXRlbS5kb21h
aW4pfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIj5ET01BSU4t
U1VGRklYLCR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVy
O2dhcDo2cHg7ZmxleDowIDAgYXV0byI+CiAgICAgICAgICAgICAgJHtyZW5kZXJEb21haW5DaGVj
a0JhZGdlKGl0ZW0uZG9tYWluKX0KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gk
e2lzT24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hl
Y2tlZD0iJHtpc09ufSIgZGF0YS1kci10b2dnbGUtcHJlc2V0PSIke2VzY2FwZUh0bWwoaXRlbS5k
b21haW4pfSIgYXJpYS1sYWJlbD0i5byA5YWzICR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9Ij48
L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0p
LmpvaW4oJycpOwoKICAgICAgICBjb25zdCBncm91cERvbWFpbnMgPSBjb2xsZWN0R3JvdXBEb21h
aW5zKGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgZ3JvdXBTdW1tYXJ5ID0gc3VtbWFyaXplQ2hl
Y2tzKGdyb3VwRG9tYWlucyk7CiAgICAgICAgY29uc3QgZ3JvdXBBdmdIdG1sID0gZ3JvdXBTdW1t
YXJ5LmF2ZyAhPT0gbnVsbAogICAgICAgICAgPyBgPHNwYW4gY2xhc3M9ImRyLWxhdCAke2xhdGVu
Y3lDbGFzcyhncm91cFN1bW1hcnkuYXZnKX0iPuW5s+WdhyAke2dyb3VwU3VtbWFyeS5hdmd9bXM8
L3NwYW4+YAogICAgICAgICAgOiAnJzsKICAgICAgICBjb25zdCBiYXRjaFN1bW1hcnlIdG1sID0g
c3RhdGUuZHJDaGVja2luZwogICAgICAgICAgPyAnPHNwYW4gY2xhc3M9ImRyLW1pbmktc3BpbiI+
PC9zcGFuPjxzcGFuPuato+WcqOajgOa1i+e9keermei/numAmuaAp+S4juW7tui/n+KApjwvc3Bh
bj4nCiAgICAgICAgICA6IChncm91cFN1bW1hcnkuY2hlY2tlZAogICAgICAgICAgICA/IGA8c3Bh
biBjbGFzcz0iZHItc3RhdC1vayI+4pyTIOi/numAmiAke2dyb3VwU3VtbWFyeS5va308L3NwYW4+
PHNwYW4gY2xhc3M9ImRyLXN0YXQtZmFpbCI+4pyVIOWksei0pSAke2dyb3VwU3VtbWFyeS5mYWls
fTwvc3Bhbj4ke2dyb3VwQXZnSHRtbH1gCiAgICAgICAgICAgIDogYDxzcGFuIGNsYXNzPSJ2LXN1
YiIgc3R5bGU9Im1hcmdpbjowIj7mnKznu4TlhbEgJHtncm91cFN1bW1hcnkudG90YWx9IOS4que9
keermSDCtyDngrnlh7vlj7PkvqfmjInpkq7mibnph4/mo4DmtYvov57pgJrmgKfkuI7lu7bov588
L3NwYW4+YCk7CgogICAgICAgIHJ1bGVzRGV0YWlsLmlubmVySFRNTCA9IGAKICAgICAgICAgIDxk
aXYgY2xhc3M9InJ1bGVzLWRldGFpbC1oZWFkIj4KICAgICAgICAgICAgPGRpdj4KICAgICAgICAg
ICAgICA8c3Ryb25nIHN0eWxlPSJmb250LXNpemU6MTZweCI+JHtlc2NhcGVIdG1sKGluZm8udGl0
bGUpfTwvc3Ryb25nPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj4ke2VzY2FwZUh0
bWwoaW5mby5kZXNjKX0gwrcg5Y+v5Y2V54us5byA5YWz5Lu75oSP572R56uZ77yM5oiW55u05o6l
5ZCR5pys57uE5paw5aKe572R56uZPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICA8c3BhbiBjbGFzcz0iYmFkZ2Uke2lzR3JvdXBPbiA/ICcgZ29vZCcgOiAnJ30iPiR7aXNHcm91
cE9uID8gJ+acrOe7hOeUn+aViOS4rScgOiAn5pys57uE5bey5YWz6ZetJ308L3NwYW4+CiAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImFkZC1iYXIiPgogICAgICAgICAgICA8
aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZHItbmV3LWRvbWFpbiIgcGxhY2Vob2xkZXI9IueymOi0
tOe9keWdgOaIluWfn+WQjea3u+WKoOWIsOOAjCR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX3jgI3v
vIzlpoIgaHR0cHM6Ly9saWIubmV1LmVkdS5jbi9wYXRoIiBhdXRvY29tcGxldGU9Im9mZiI+CiAg
ICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkci1uZXctbGFiZWwiIG1heGxlbmd0
aD0iNjQiIHBsYWNlaG9sZGVyPSLlpIfms6jlkI3vvIjlj6/pgInvvIkiIGF1dG9jb21wbGV0ZT0i
b2ZmIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9ImJ1dHRv
biIgaWQ9ImRyLWFkZC1idG4iPu+8iyDmt7vliqDliLDmraTliIbnu4Q8L2J1dHRvbj4KICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iYWRkLXByZXZpZXciIGlkPSJkci1hZGQt
cHJldmlldyI+6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN77yI5aaCIGxpYi5uZXUuZWR1LmNuIOKGkiBu
ZXUuZWR1LmNu77yMZWR1LmNuIOS/neaMgeS4jeWPmO+8iTwvZGl2PgogICAgICAgICAgPGRpdiBj
bGFzcz0iZHItYmF0Y2gtYmFyIj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHItYmF0Y2gtc3Rh
dHMiPiR7YmF0Y2hTdW1tYXJ5SHRtbH08L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
YnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1jaGVjay1ncm91cC1idG4iICR7c3RhdGUuZHJD
aGVja2luZyB8fCAhZ3JvdXBEb21haW5zLmxlbmd0aCA/ICdkaXNhYmxlZCcgOiAnJ30+JHtzdGF0
ZS5kckNoZWNraW5nID8gJ+ajgOa1i+S4reKApicgOiAn5om56YeP5qOA5rWL5pys57uEJ308L2J1
dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1saXN0Ij4k
e2N1c3RvbUNhcmRzfSR7cHJlc2V0Q2FyZHMgfHwgKCFjdXN0b21DYXJkcyA/ICc8ZGl2IGNsYXNz
PSJ2LXN1YiIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5pqC5peg572R56uZ77yM5Zyo5LiK
5pa56L6T5YWl572R5Z2A5oiW5Z+f5ZCN5Y2z5Y+v5re75YqgPC9kaXY+JyA6ICcnKX08L2Rpdj5g
OwogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBhZGREaXJlY3RSdWxlRnJvbUJhcigpIHsK
ICAgICAgICBjb25zdCBkb21haW5JbnB1dCA9ICQoJyNkci1uZXctZG9tYWluJyk7CiAgICAgICAg
Y29uc3QgbGFiZWxJbnB1dCA9ICQoJyNkci1uZXctbGFiZWwnKTsKICAgICAgICBpZiAoIWRvbWFp
bklucHV0KSByZXR1cm47CiAgICAgICAgY29uc3QgZG9tYWluID0gbm9ybWFsaXplUm9vdERvbWFp
bihkb21haW5JbnB1dC52YWx1ZSk7CiAgICAgICAgaWYgKCFkb21haW4pIHsKICAgICAgICAgIHRv
YXN0KCfor7fovpPlhaXmnInmlYjnmoTln5/lkI3miJbnvZHlnYAnLCB0cnVlKTsKICAgICAgICAg
IGRvbWFpbklucHV0LmZvY3VzKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGNvbnN0IGdpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQ
cmVzZXRJbmZvKGdpZCk7CiAgICAgICAgaWYgKGluZm8uZG9tYWlucy5zb21lKGQgPT4gZC5kb21h
aW4gPT09IGRvbWFpbikpIHsKICAgICAgICAgIHRvYXN0KGAke2RvbWFpbn0g5bey5Zyo5pys57uE
5YaF572u5ZCN5Y2V5LitYCwgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAg
ICAgIGlmICgoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5zb21lKGUgPT4gZS5n
cm91cCA9PT0gZ2lkICYmIGUuZG9tYWluID09PSBkb21haW4pKSB7CiAgICAgICAgICB0b2FzdChg
JHtkb21haW59IOW3suWtmOWcqOS6juacrOe7hGAsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwog
ICAgICAgIH0KICAgICAgICBjb25zdCBsYWJlbCA9IChsYWJlbElucHV0ID8gbGFiZWxJbnB1dC52
YWx1ZS50cmltKCkgOiAnJykgfHwgZG9tYWluOwogICAgICAgIGNvbnN0IG5leHRFbnRyaWVzID0g
W3sgZ3JvdXA6IGdpZCwgZG9tYWluLCBsYWJlbCwgZW5hYmxlZDogdHJ1ZSB9LCAuLi4oc3RhdGUu
ZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKV07CiAgICAgICAgY29uc3Qgb2sgPSBhd2FpdCBz
YXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5l
bmFibGVkX2dyb3VwcywKICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5k
aXNhYmxlZF9kb21haW5zLAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHRFbnRyaWVzCiAg
ICAgICAgfSwgYOW3sua3u+WKoCBET01BSU4tU1VGRklYLCR7ZG9tYWlufWApOwogICAgICAgIGlm
IChvayAmJiAkKCcjZHItbmV3LWRvbWFpbicpKSB7CiAgICAgICAgICAkKCcjZHItbmV3LWRvbWFp
bicpLnZhbHVlID0gJyc7CiAgICAgICAgICBpZiAoJCgnI2RyLW5ldy1sYWJlbCcpKSAkKCcjZHIt
bmV3LWxhYmVsJykudmFsdWUgPSAnJzsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1
bmN0aW9uIHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1c2VybmFtZSwgZ3JvdXBzLCBtc2cpIHsKICAg
ICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2Rl
VVJJQ29tcG9uZW50KHVzZXJuYW1lKX0vZGlyZWN0LXJ1bGVzYCwKICAgICAgICAgICdQQVRDSCcs
CiAgICAgICAgICB7IGdyb3VwcyB9LAogICAgICAgICAgbXNnCiAgICAgICAgKTsKICAgICAgICBp
ZiAocmVzKSByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICB9CgogICAgICBydWxlc05hdi5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jIGUgPT4gewogICAgICAgIGNvbnN0IGNoZWNrQWxs
QnRuID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtZHItY2hlY2stYWxsXScpOwogICAgICAgIGlm
IChjaGVja0FsbEJ0bikgewogICAgICAgICAgZS5zdG9wUHJvcGFnYXRpb24oKTsKICAgICAgICAg
IGF3YWl0IHJ1bkRpcmVjdERvbWFpbkNoZWNrKGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCksICfl
hajpg6jnvZHnq5nmo4DmtYsnKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAg
Y29uc3Qgc3cgPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci10b2dnbGUtZ3JvdXBdJyk7CiAg
ICAgICAgaWYgKHN3KSB7CiAgICAgICAgICBlLnN0b3BQcm9wYWdhdGlvbigpOwogICAgICAgICAg
Y29uc3QgZ2lkID0gc3cuZGF0YXNldC5kclRvZ2dsZUdyb3VwOwogICAgICAgICAgY29uc3Qgc2V0
ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAgICAgICAg
Y29uc3QgdHVybmluZ09uID0gIXNldC5oYXMoZ2lkKTsKICAgICAgICAgIGlmICh0dXJuaW5nT24p
IHNldC5hZGQoZ2lkKTsgZWxzZSBzZXQuZGVsZXRlKGdpZCk7CiAgICAgICAgICBjb25zdCBpbmZv
ID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsK
ICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAgICAg
ZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAg
ICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMKICAgICAgICAg
IH0sIGDlt7Ike3R1cm5pbmdPbiA/ICflvIDlkK8nIDogJ+WFs+mXrSd944CMJHtpbmZvLnRpdGxl
feOAjWApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBjYXQgPSBl
LnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci1jYXRdJyk7CiAgICAgICAgaWYgKGNhdCkgewogICAg
ICAgICAgc3RhdGUuZHJBY3RpdmVDYXQgPSBjYXQuZGF0YXNldC5kckNhdDsKICAgICAgICAgIHJl
bmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1bGVzRGV0YWls
LmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgZSA9PiB7CiAgICAgICAgaWYgKGUudGFyZ2V0Lmlk
ICE9PSAnZHItbmV3LWRvbWFpbicpIHJldHVybjsKICAgICAgICBjb25zdCBwcmV2aWV3ID0gJCgn
I2RyLWFkZC1wcmV2aWV3Jyk7CiAgICAgICAgaWYgKCFwcmV2aWV3KSByZXR1cm47CiAgICAgICAg
Y29uc3QgcmF3ID0gZS50YXJnZXQudmFsdWUudHJpbSgpOwogICAgICAgIGlmICghcmF3KSB7CiAg
ICAgICAgICBwcmV2aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyc7CiAgICAgICAgICBwcmV2
aWV3LnRleHRDb250ZW50ID0gJ+iHquWKqOaPkOWPluagueWfn+WQje+8iOWmgiBsaWIubmV1LmVk
dS5jbiDihpIgbmV1LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHkuI3lj5jvvIknOwogICAgICAgICAg
cmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBkb20gPSBub3JtYWxpemVSb290RG9tYWlu
KHJhdyk7CiAgICAgICAgaWYgKGRvbSkgewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAn
YWRkLXByZXZpZXcgb2snOwogICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9IGDlsIbmt7vl
iqDvvJpET01BSU4tU1VGRklYLCR7ZG9tfWA7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIHBy
ZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3IGVycic7CiAgICAgICAgICBwcmV2aWV3LnRl
eHRDb250ZW50ID0gJ+ivt+i+k+WFpeacieaViOWfn+WQjeaIlue9keWdgO+8iOS4jeaUr+aMgee6
ryBJUCDmiJbpnZ7ms5XlrZfnrKbvvIknOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBydWxl
c0RldGFpbC5hZGRFdmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgaWYgKGUu
a2V5ID09PSAnRW50ZXInICYmIChlLnRhcmdldC5pZCA9PT0gJ2RyLW5ldy1kb21haW4nIHx8IGUu
dGFyZ2V0LmlkID09PSAnZHItbmV3LWxhYmVsJykpIHsKICAgICAgICAgIGUucHJldmVudERlZmF1
bHQoKTsKICAgICAgICAgIGFkZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgfQogICAgICB9
KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgZSA9
PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uJyk7CiAgICAg
ICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBpZiAoYnRuLmlkID09PSAnZHItYWRkLWJ0bicp
IHsKICAgICAgICAgIGF3YWl0IGFkZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgICByZXR1
cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uaWQgPT09ICdkci1jaGVjay1ncm91cC1idG4n
KSB7CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhzdGF0ZS5kckFjdGl2ZUNh
dCk7CiAgICAgICAgICBhd2FpdCBydW5EaXJlY3REb21haW5DaGVjayhjb2xsZWN0R3JvdXBEb21h
aW5zKHN0YXRlLmRyQWN0aXZlQ2F0KSwgYOOAjCR7aW5mby50aXRsZX3jgI3mo4DmtYtgKTsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyVG9nZ2xl
UHJlc2V0KSB7CiAgICAgICAgICBjb25zdCBkb20gPSBidG4uZGF0YXNldC5kclRvZ2dsZVByZXNl
dDsKICAgICAgICAgIGNvbnN0IHNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2Rv
bWFpbnMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmluZ09uID0gc2V0Lmhhcyhkb20pOwog
ICAgICAgICAgaWYgKHR1cm5pbmdPbikgc2V0LmRlbGV0ZShkb20pOyBlbHNlIHNldC5hZGQoZG9t
KTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRf
Z3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVk
X2RvbWFpbnM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0
YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcwogICAgICAgICAgfSwgYCR7ZG9tfSDlt7Ike3R1cm5p
bmdPbiA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAg
fQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclRvZ2dsZUN1c3RvbSAhPT0gdW5kZWZpbmVkKSB7
CiAgICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJUb2dnbGVDdXN0b20p
OwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwg
W10pLm1hcCgoaXRlbSwgaSkgPT4gKAogICAgICAgICAgICBpID09PSBpZHggPyB7IC4uLml0ZW0s
IGVuYWJsZWQ6IGl0ZW0uZW5hYmxlZCA9PT0gZmFsc2UgfSA6IGl0ZW0KICAgICAgICAgICkpOwog
ICAgICAgICAgY29uc3QgdGFyZ2V0ID0gbmV4dFtpZHhdOwogICAgICAgICAgYXdhaXQgc2F2ZURp
cmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFi
bGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRp
c2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAgICAgICAg
ICB9LCB0YXJnZXQgPyBgJHt0YXJnZXQuZG9tYWlufSDlt7Ike3RhcmdldC5lbmFibGVkID8gJ+WQ
r+eUqCcgOiAn5YGc55SoJ31gIDogJ+W3suabtOaWsCcpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJEZWxDdXN0b20gIT09IHVuZGVmaW5lZCkg
ewogICAgICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyRGVsQ3VzdG9tKTsK
ICAgICAgICAgIGNvbnN0IHJlbW92ZWQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8
IFtdKVtpZHhdOwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2Vu
dHJpZXMgfHwgW10pLmZpbHRlcigoXywgaSkgPT4gaSAhPT0gaWR4KTsKICAgICAgICAgIGF3YWl0
IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRh
dGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRy
RGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dAog
ICAgICAgICAgfSwgcmVtb3ZlZCA/IGDlt7LliKDpmaQgJHtyZW1vdmVkLmRvbWFpbn1gIDogJ+W3
suWIoOmZpCcpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRh
dGFzZXQuZHJVc2VyUGlsbCkgewogICAgICAgICAgY29uc3QgdW5hbWUgPSBidG4uZGF0YXNldC5k
clVzZXJQaWxsOwogICAgICAgICAgY29uc3QgZ2lkID0gYnRuLmRhdGFzZXQuZHJHaWQ7CiAgICAg
ICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHVu
YW1lKTsKICAgICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgICAgY29uc3Qgc2V0ID0g
bmV3IFNldChBcnJheS5pc0FycmF5KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVzZXIuZGly
ZWN0X3J1bGVfZ3JvdXBzIDogW10pOwogICAgICAgICAgaWYgKHNldC5oYXMoZ2lkKSkgc2V0LmRl
bGV0ZShnaWQpOyBlbHNlIHNldC5hZGQoZ2lkKTsKICAgICAgICAgIGF3YWl0IHBhdGNoVXNlckRp
cmVjdEdyb3Vwcyh1bmFtZSwgQXJyYXkuZnJvbShzZXQpLCBg5bey5pu05pawICR7dW5hbWV9IOea
hOebtOi/nuWIhue7hGApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAo
YnRuLmRhdGFzZXQuZHJVc2VyQWxsKSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0bi5kYXRh
c2V0LmRyVXNlckFsbDsKICAgICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUg
PT4gdS51c2VybmFtZSA9PT0gdW5hbWUpOwogICAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAg
ICAgICAgICBjb25zdCBhbGxJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgICAgY29uc3QgY3Vy
ID0gQXJyYXkuaXNBcnJheSh1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1c2VyLmRpcmVjdF9y
dWxlX2dyb3VwcyA6IFtdOwogICAgICAgICAgY29uc3QgbmV4dCA9IGFsbElkcy5ldmVyeShpZCA9
PiBjdXIuaW5jbHVkZXMoaWQpKSA/IFtdIDogWy4uLmFsbElkc107CiAgICAgICAgICBhd2FpdCBw
YXRjaFVzZXJEaXJlY3RHcm91cHModW5hbWUsIG5leHQsIGDlt7Ike25leHQubGVuZ3RoID8gJ+WF
qOmAiScgOiAn5riF56m6J30gJHt1bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kckJ1bGtVc2Vycykgewog
ICAgICAgICAgY29uc3Qgc2VsZWN0QWxsID0gYnRuLmRhdGFzZXQuZHJCdWxrVXNlcnMgPT09ICdh
bGwnOwogICAgICAgICAgY29uc3QgdGFyZ2V0R3JvdXBzID0gc2VsZWN0QWxsID8gWy4uLmdldEdy
b3VwSWRzKCldIDogW107CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuOwogICAgICAg
ICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBmb3IgKGNv
bnN0IHUgb2Ygc3RhdGUudXNlcnMpIHsKICAgICAgICAgICAgICBhd2FpdCByZXF1ZXN0KGAvdXNl
cnMvJHtlbmNvZGVVUklDb21wb25lbnQodS51c2VybmFtZSl9L2RpcmVjdC1ydWxlc2AsIHsKICAg
ICAgICAgICAgICAgIG1ldGhvZDogJ1BBVENIJywKICAgICAgICAgICAgICAgIGJvZHk6IEpTT04u
c3RyaW5naWZ5KHsgZ3JvdXBzOiB0YXJnZXRHcm91cHMgfSkKICAgICAgICAgICAgICB9KTsKICAg
ICAgICAgICAgfQogICAgICAgICAgICB0b2FzdChzZWxlY3RBbGwgPyAn5bey5Li65YWo6YOo55So
5oi35YWo6YCJ55u06L+e5YiG57uEJyA6ICflt7LkuLrlhajpg6jnlKjmiLfmuIXnqbrnm7Tov57l
iIbnu4QnKTsKICAgICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAgICAgICAgcmVuZGVy
RGlyZWN0UnVsZXMoKTsKICAgICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgICB0b2Fz
dChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgICBz
dGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICB9KTsKCiAgICAg
IC8qIERpcmVjdCBSdWxlcyBVbmlmaWVkIENyb3NzLUdyb3VwIEltcG9ydCAvIEV4cG9ydCAqLwog
ICAgICBjb25zdCBHUk9VUF9BTElBU19NQVAgPSB7CiAgICAgICAgY25fcGFwZXJzOiAnY25fcGFw
ZXJzJywgJ+S4reaWh+iuuuaWh+W6kyc6ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paHJzogJ2Nu
X3BhcGVycycsCiAgICAgICAgZW5fcGFwZXJzOiAnZW5fcGFwZXJzJywgJ+iLseaWh+iuuuaWh+W6
kyc6ICdlbl9wYXBlcnMnLCAn6Iux5paH6K665paHJzogJ2VuX3BhcGVycycsCiAgICAgICAgY2Ft
cHVzX2NvbW1vbjogJ2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RIGVkdS5jbic6ICdjYW1wdXNf
Y29tbW9uJywgJ+aVmeiCsue9kWVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kSc6
ICdjYW1wdXNfY29tbW9uJywgJ+agoeWbree9kSc6ICdjYW1wdXNfY29tbW9uJywKICAgICAgICBj
dXN0b206ICdjdXN0b20nLCAn6Ieq5a6a5LmJ55u06L+e572R56uZJzogJ2N1c3RvbScsICfoh6rl
rprkuYnnm7Tov54nOiAnY3VzdG9tJywgJ+iHquWumuS5iSc6ICdjdXN0b20nCiAgICAgIH07Cgog
ICAgICBmdW5jdGlvbiByZXNvbHZlR3JvdXBJZChyYXcpIHsKICAgICAgICBjb25zdCBrZXkgPSBT
dHJpbmcocmF3IHx8ICcnKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICByZXR1cm4gR1JP
VVBfQUxJQVNfTUFQW2tleV0gfHwgJyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlRW5h
YmxlZEZsYWcodmFsLCBmYWxsYmFjayA9IHRydWUpIHsKICAgICAgICBpZiAodmFsID09PSB1bmRl
ZmluZWQgfHwgdmFsID09PSBudWxsIHx8IHZhbCA9PT0gJycpIHJldHVybiBmYWxsYmFjazsKICAg
ICAgICBpZiAodHlwZW9mIHZhbCA9PT0gJ2Jvb2xlYW4nKSByZXR1cm4gdmFsOwogICAgICAgIGNv
bnN0IHMgPSBTdHJpbmcodmFsKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICBpZiAoWycw
JywgJ2ZhbHNlJywgJ25vJywgJ29mZicsICduJywgJ+WBnOeUqCcsICflhbPpl60nLCAn5YWzJ10u
aW5jbHVkZXMocykpIHJldHVybiBmYWxzZTsKICAgICAgICBpZiAoWycxJywgJ3RydWUnLCAneWVz
JywgJ29uJywgJ3knLCAn5ZCv55SoJywgJ+W8gOWQrycsICflvIAnXS5pbmNsdWRlcyhzKSkgcmV0
dXJuIHRydWU7CiAgICAgICAgcmV0dXJuIGZhbGxiYWNrOwogICAgICB9CgogICAgICBmdW5jdGlv
biBjc3ZFc2NhcGUodmFsKSB7CiAgICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwgPz8gJycpOwog
ICAgICAgIHJldHVybiAvWyIsXHJcbl0vLnRlc3QocykgPyBgIiR7cy5yZXBsYWNlKC8iL2csICci
IicpfSJgIDogczsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VDc3ZMaW5lKGxpbmUpIHsK
ICAgICAgICBjb25zdCBvdXQgPSBbXTsKICAgICAgICBsZXQgY3VyID0gJyc7CiAgICAgICAgbGV0
IGluUXVvdGVzID0gZmFsc2U7CiAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBsaW5lLmxlbmd0
aDsgaSsrKSB7CiAgICAgICAgICBjb25zdCBjaCA9IGxpbmVbaV07CiAgICAgICAgICBpZiAoaW5R
dW90ZXMpIHsKICAgICAgICAgICAgaWYgKGNoID09PSAnIicgJiYgbGluZVtpICsgMV0gPT09ICci
JykgeyBjdXIgKz0gJyInOyBpKys7IH0KICAgICAgICAgICAgZWxzZSBpZiAoY2ggPT09ICciJykg
aW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICAgICAgZWxzZSBjdXIgKz0gY2g7CiAgICAgICAgICB9
IGVsc2UgaWYgKGNoID09PSAnIicpIHsKICAgICAgICAgICAgaW5RdW90ZXMgPSB0cnVlOwogICAg
ICAgICAgfSBlbHNlIGlmIChjaCA9PT0gJywnKSB7CiAgICAgICAgICAgIG91dC5wdXNoKGN1ci50
cmltKCkpOwogICAgICAgICAgICBjdXIgPSAnJzsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAg
ICAgIGN1ciArPSBjaDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgb3V0LnB1c2goY3Vy
LnRyaW0oKSk7CiAgICAgICAgcmV0dXJuIG91dDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY29s
bGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9IGdldEdy
b3VwSWRzKCk7CiAgICAgICAgY29uc3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0
YS5kaXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICBjb25zdCBjdXN0b21FbnRyaWVzID0g
c3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGl0ZW1zID0g
W107CiAgICAgICAgZm9yIChjb25zdCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAgIGNvbnN0
IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBmb3IgKGNvbnN0IGQgb2YgaW5m
by5kb21haW5zKSB7CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3Vw
OiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAg
ICBkb21haW46IGQuZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBkLmxhYmVsIHx8IGQuZG9t
YWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6ICFkaXNhYmxlZFNldC5oYXMoZC5kb21haW4pCiAg
ICAgICAgICAgIH0pOwogICAgICAgICAgfQogICAgICAgICAgZm9yIChjb25zdCBjIG9mIGN1c3Rv
bUVudHJpZXMpIHsKICAgICAgICAgICAgaWYgKGMuZ3JvdXAgIT09IGdpZCkgY29udGludWU7CiAg
ICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAg
ICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGMuZG9t
YWluLAogICAgICAgICAgICAgIGxhYmVsOiBjLmxhYmVsIHx8IGMuZG9tYWluLAogICAgICAgICAg
ICAgIGVuYWJsZWQ6IGMuZW5hYmxlZCAhPT0gZmFsc2UKICAgICAgICAgICAgfSk7CiAgICAgICAg
ICB9CiAgICAgICAgfQogICAgICAgIHJldHVybiBpdGVtczsKICAgICAgfQoKICAgICAgJCgnI2Ry
LWltcG9ydC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBj
b25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3Rv
bScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5m
byhmYWxsYmFja0dpZCk7CiAgICAgICAgJCgnI2ltcC10aXRsZScpLnRleHRDb250ZW50ID0gJ+Wv
vOWFpeebtOi/nuinhOWIme+8iOaUr+aMgei3qOWIhue7hO+8iSc7CiAgICAgICAgJCgnI2ltcC1k
ZXNjJykudGV4dENvbnRlbnQgPSBg5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE
77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb55yB55Wl5YiG57uE5YiX5pe26buY6K6k
5b2S5YWl44CMJHtpbmZvLnRpdGxlfeOAjeOAgmA7CiAgICAgICAgJCgnI2ltcC1vdmVyd3JpdGUn
KS5jaGVja2VkID0gZmFsc2U7CiAgICAgICAgaW1wb3J0RGlhbG9nLnNob3dNb2RhbCgpOwogICAg
ICB9KTsKCiAgICAgICQoJyNpbXAtY3N2LXRwbC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGlj
aycsICgpID0+IHsKICAgICAgICBjb25zdCBsaW5lcyA9IFsKICAgICAgICAgICdncm91cCxkb21h
aW4sbGFiZWwsZW5hYmxlZCcsCiAgICAgICAgICAn5Lit5paH6K665paH5bqTLGh0dHBzOi8vd3d3
LmNua2kubmV0LOS4reWbveefpee9kSwxJywKICAgICAgICAgICfoi7HmloforrrmloflupMsaHR0
cHM6Ly9pZWVleHBsb3JlLmllZWUub3JnL2RvY3VtZW50LzEyMyxJRUVFIFhwbG9yZSwxJywKICAg
ICAgICAgICfmlZnogrLnvZEgZWR1LmNuLGVkdS5jbizkuK3lm73mlZnogrLnp5HnoJTnvZEsMScs
CiAgICAgICAgICAn6Ieq5a6a5LmJ55u06L+e572R56uZLGh0dHBzOi8vbGliLm5ldS5lZHUuY24s
5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDEnCiAgICAgICAgXTsKICAgICAgICBjb25zdCBjc3YgPSAn
XHVGRUZGJyArIGxpbmVzLmpvaW4oJ1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25zdCB1cmwg
PSBVUkwuY3JlYXRlT2JqZWN0VVJMKG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0L2Nzdjtj
aGFyc2V0PXV0Zi04JyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1l
bnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJl
Y3QtcnVsZXMtdGVtcGxhdGUuY3N2JzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0VGlt
ZW91dCgoKSA9PiBVUkwucmV2b2tlT2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICB9KTsKCiAg
ICAgICQoJyNpbXAtcGljay1maWxlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkg
PT4gewogICAgICAgIGltcG9ydERpYWxvZy5jbG9zZSgpOwogICAgICAgICQoJyNkci1maWxlLWlu
cHV0JykuY2xpY2soKTsKICAgICAgfSk7CgogICAgICAkKCcjZHItZmlsZS1pbnB1dCcpLmFkZEV2
ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAgIGNvbnN0IGlucHV0ID0gZS50YXJn
ZXQ7CiAgICAgICAgY29uc3QgZmlsZSA9IGlucHV0LmZpbGVzICYmIGlucHV0LmZpbGVzWzBdOwog
ICAgICAgIGlmICghZmlsZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IG92ZXJ3cml0ZSA9IEJvb2xl
YW4oJCgnI2ltcC1vdmVyd3JpdGUnKSAmJiAkKCcjaW1wLW92ZXJ3cml0ZScpLmNoZWNrZWQpOwog
ICAgICAgIGNvbnN0IHJlYWRlciA9IG5ldyBGaWxlUmVhZGVyKCk7CiAgICAgICAgcmVhZGVyLm9u
bG9hZCA9IGFzeW5jICgpID0+IHsKICAgICAgICAgIGNvbnN0IHRleHQgPSBTdHJpbmcocmVhZGVy
LnJlc3VsdCB8fCAnJyk7CiAgICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0
aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAg
ICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICAgIGNvbnN0IHZhbGlk
R3JvdXBTZXQgPSBuZXcgU2V0KGdyb3VwSWRzKTsKCiAgICAgICAgICBjb25zdCByYXdSZWNvcmRz
ID0gW107CiAgICAgICAgICBsZXQgZmlsZUVuYWJsZWRHcm91cHMgPSBudWxsOwogICAgICAgICAg
bGV0IGZpbGVEaXNhYmxlZERvbWFpbnMgPSBudWxsOwoKICAgICAgICAgIGNvbnN0IGZuYW1lID0g
ZmlsZS5uYW1lLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgICBpZiAoZm5hbWUuZW5kc1dpdGgoJy5q
c29uJykpIHsKICAgICAgICAgICAgdHJ5IHsKICAgICAgICAgICAgICBjb25zdCBvYmogPSBKU09O
LnBhcnNlKHRleHQpOwogICAgICAgICAgICAgIGlmIChvYmogJiYgIUFycmF5LmlzQXJyYXkob2Jq
KSkgewogICAgICAgICAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkob2JqLmVuYWJsZWRfZ3JvdXBz
KSkgewogICAgICAgICAgICAgICAgICBmaWxlRW5hYmxlZEdyb3VwcyA9IG9iai5lbmFibGVkX2dy
b3Vwcy5tYXAocmVzb2x2ZUdyb3VwSWQpLmZpbHRlcihnID0+IHZhbGlkR3JvdXBTZXQuaGFzKGcp
KTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0FycmF5KG9i
ai5kaXNhYmxlZF9kb21haW5zKSkgewogICAgICAgICAgICAgICAgICBmaWxlRGlzYWJsZWREb21h
aW5zID0gb2JqLmRpc2FibGVkX2RvbWFpbnMubWFwKG5vcm1hbGl6ZVJvb3REb21haW4pLmZpbHRl
cihCb29sZWFuKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9CiAgICAgICAgICAg
ICAgY29uc3QgbGlzdCA9IEFycmF5LmlzQXJyYXkob2JqKQogICAgICAgICAgICAgICAgPyBvYmoK
ICAgICAgICAgICAgICAgIDogKEFycmF5LmlzQXJyYXkob2JqLml0ZW1zKSA/IG9iai5pdGVtcyA6
IChvYmouY3VzdG9tX2VudHJpZXMgfHwgb2JqLnNpdGVzIHx8IG9iai5kb21haW5zIHx8IFtdKSk7
CiAgICAgICAgICAgICAgbGlzdC5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICAgICAgaWYg
KHR5cGVvZiBpdGVtID09PSAnc3RyaW5nJykgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRz
LnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogaXRlbSwgbGFiZWw6ICcnLCBlbmFi
bGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIGlmIChpdGVtICYmIHR5cGVvZiBp
dGVtID09PSAnb2JqZWN0JykgewogICAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVzb2x2ZUdy
b3VwSWQoaXRlbS5ncm91cCkgfHwgZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICAgIHJhd1Jl
Y29yZHMucHVzaCh7CiAgICAgICAgICAgICAgICAgICAgZ3JvdXA6IGcsCiAgICAgICAgICAgICAg
ICAgICAgZG9tYWluOiBpdGVtLmRvbWFpbiwKICAgICAgICAgICAgICAgICAgICBsYWJlbDogaXRl
bS5sYWJlbCB8fCBpdGVtLm5hbWUgfHwgJycsCiAgICAgICAgICAgICAgICAgICAgZW5hYmxlZDog
cGFyc2VFbmFibGVkRmxhZyhpdGVtLmVuYWJsZWQsIHRydWUpCiAgICAgICAgICAgICAgICAgIH0p
OwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9IGNhdGNo
IChfKSB7CiAgICAgICAgICAgICAgdG9hc3QoJ0pTT04g5paH5Lu26Kej5p6Q5aSx6LSlJywgdHJ1
ZSk7CiAgICAgICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgICByZXR1cm47
CiAgICAgICAgICAgIH0KICAgICAgICAgIH0gZWxzZSBpZiAoZm5hbWUuZW5kc1dpdGgoJy5jc3Yn
KSkgewogICAgICAgICAgICB0ZXh0LnJlcGxhY2UoL15cdUZFRkYvLCAnJykuc3BsaXQoL1xyP1xu
LykuZm9yRWFjaChsaW5lID0+IHsKICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0gbGluZS50
cmltKCk7CiAgICAgICAgICAgICAgaWYgKCF0cmltbWVkKSByZXR1cm47CiAgICAgICAgICAgICAg
Y29uc3QgY29scyA9IHBhcnNlQ3N2TGluZSh0cmltbWVkKTsKICAgICAgICAgICAgICBpZiAoIWNv
bHMubGVuZ3RoIHx8ICFjb2xzWzBdKSByZXR1cm47CiAgICAgICAgICAgICAgaWYgKC9eKGdyb3Vw
fOWIhue7hHznu4R8ZG9tYWlufOWfn+WQjXznvZHnq5kpJC9pLnRlc3QoY29sc1swXSkgJiYgKCFj
b2xzWzFdIHx8IC9eKGRvbWFpbnzln5/lkI18572R56uZfGxhYmVsfOWkh+azqCkkL2kudGVzdChj
b2xzWzFdKSkpIHsKICAgICAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgICAgICB9CiAgICAg
ICAgICAgICAgaWYgKGNvbHMubGVuZ3RoID49IDQpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcg
PSByZXNvbHZlR3JvdXBJZChjb2xzWzBdKSB8fCBmYWxsYmFja0dpZDsKICAgICAgICAgICAgICAg
IHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnLCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xz
WzJdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbM10sIHRydWUpIH0pOwog
ICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDMpIHsKICAgICAgICAgICAg
ICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAgICBp
ZiAoZzApIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcwLCBk
b21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0pOwog
ICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNo
KHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8
ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbMl0sIHRydWUpIH0pOwogICAgICAg
ICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDIpIHsK
ICAgICAgICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAg
ICAgICAgICAgICBpZiAoZzAgJiYgbm9ybWFsaXplUm9vdERvbWFpbihjb2xzWzFdKSkgewogICAg
ICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZzAsIGRvbWFpbjogY29sc1sx
XSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIHsK
ICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBk
b21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0pOwog
ICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICBy
YXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1swXSwgbGFi
ZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgfSk7
CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0ZXh0LnNwbGl0KC9ccj9cbi8pLmZvckVh
Y2gobGluZSA9PiB7CiAgICAgICAgICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJpbSgpOwog
ICAgICAgICAgICAgIGlmICghdHJpbW1lZCB8fCB0cmltbWVkLnN0YXJ0c1dpdGgoJyMnKSB8fCAv
XnBheWxvYWRccyo6L2kudGVzdCh0cmltbWVkKSkgcmV0dXJuOwogICAgICAgICAgICAgIGNvbnN0
IG0gPSAvRE9NQUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHRyaW1tZWQp
OwogICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9t
YWluOiBtID8gbVsxXSA6IHRyaW1tZWQsIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAg
ICAgICAgICAgfSk7CiAgICAgICAgICB9CgogICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsKCiAg
ICAgICAgICBjb25zdCBwcmVzZXRNYXAgPSB7fTsKICAgICAgICAgIGZvciAoY29uc3QgZ2lkIG9m
IGdyb3VwSWRzKSB7CiAgICAgICAgICAgIHByZXNldE1hcFtnaWRdID0gbmV3IFNldChnZXRQcmVz
ZXRJbmZvKGdpZCkuZG9tYWlucy5tYXAoZCA9PiBkLmRvbWFpbi50b0xvd2VyQ2FzZSgpKSk7CiAg
ICAgICAgICB9CgogICAgICAgICAgY29uc3QgbmV4dEVuYWJsZWRHcm91cHMgPSAob3ZlcndyaXRl
ICYmIGZpbGVFbmFibGVkR3JvdXBzICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVFbmFibGVk
R3JvdXBzCiAgICAgICAgICAgIDogWy4uLihzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwg
W10pXTsKICAgICAgICAgIGNvbnN0IG5leHREaXNhYmxlZFNldCA9IG5ldyBTZXQoKG92ZXJ3cml0
ZSAmJiBmaWxlRGlzYWJsZWREb21haW5zICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVEaXNh
YmxlZERvbWFpbnMKICAgICAgICAgICAgOiAoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMg
fHwgW10pKTsKCiAgICAgICAgICBjb25zdCBjdXN0b21NYXAgPSBuZXcgTWFwKCk7CiAgICAgICAg
ICBpZiAoIW92ZXJ3cml0ZSkgewogICAgICAgICAgICBmb3IgKGNvbnN0IGMgb2YgKHN0YXRlLmRy
RGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkpIHsKICAgICAgICAgICAgICBjdXN0b21NYXAuc2V0
KGAke2MuZ3JvdXB9Ojoke2MuZG9tYWlufWAsIHsgLi4uYyB9KTsKICAgICAgICAgICAgfQogICAg
ICAgICAgfQoKICAgICAgICAgIGxldCBhZGRlZENvdW50ID0gMDsKICAgICAgICAgIGxldCB1cGRh
dGVkQ291bnQgPSAwOwogICAgICAgICAgbGV0IHNraXBwZWRDb3VudCA9IDA7CiAgICAgICAgICBj
b25zdCB0b3VjaGVkR3JvdXBzID0gbmV3IFNldCgpOwoKICAgICAgICAgIGZvciAoY29uc3QgcmVj
IG9mIHJhd1JlY29yZHMpIHsKICAgICAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXplUm9vdERv
bWFpbihyZWMuZG9tYWluKTsKICAgICAgICAgICAgY29uc3QgZ2lkID0gdmFsaWRHcm91cFNldC5o
YXMocmVjLmdyb3VwKSA/IHJlYy5ncm91cCA6IGZhbGxiYWNrR2lkOwogICAgICAgICAgICBpZiAo
IWRvbSkgeyBza2lwcGVkQ291bnQrKzsgY29udGludWU7IH0KICAgICAgICAgICAgdG91Y2hlZEdy
b3Vwcy5hZGQoZ2lkKTsKICAgICAgICAgICAgaWYgKHByZXNldE1hcFtnaWRdICYmIHByZXNldE1h
cFtnaWRdLmhhcyhkb20pKSB7CiAgICAgICAgICAgICAgY29uc3Qgd2FzRGlzYWJsZWQgPSBuZXh0
RGlzYWJsZWRTZXQuaGFzKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHJlYy5lbmFibGVkKSBuZXh0
RGlzYWJsZWRTZXQuZGVsZXRlKGRvbSk7CiAgICAgICAgICAgICAgZWxzZSBuZXh0RGlzYWJsZWRT
ZXQuYWRkKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHdhc0Rpc2FibGVkID09PSByZWMuZW5hYmxl
ZCkgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgICAgIH0K
ICAgICAgICAgICAgY29uc3Qga2V5ID0gYCR7Z2lkfTo6JHtkb219YDsKICAgICAgICAgICAgY29u
c3QgbGFiZWwgPSBTdHJpbmcocmVjLmxhYmVsIHx8ICcnKS50cmltKCk7CiAgICAgICAgICAgIGlm
IChjdXN0b21NYXAuaGFzKGtleSkpIHsKICAgICAgICAgICAgICBjb25zdCBwcmV2ID0gY3VzdG9t
TWFwLmdldChrZXkpOwogICAgICAgICAgICAgIGNvbnN0IG5leHRMYWJlbCA9IGxhYmVsIHx8IHBy
ZXYubGFiZWwgfHwgZG9tOwogICAgICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0gcmVjLmVu
YWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgICAgIGlmIChwcmV2LmxhYmVsICE9PSBuZXh0TGFi
ZWwgfHwgKHByZXYuZW5hYmxlZCAhPT0gZmFsc2UpICE9PSBuZXh0RW5hYmxlZCkgewogICAgICAg
ICAgICAgICAgY3VzdG9tTWFwLnNldChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBkb20sIGxh
YmVsOiBuZXh0TGFiZWwsIGVuYWJsZWQ6IG5leHRFbmFibGVkIH0pOwogICAgICAgICAgICAgICAg
dXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2UgewogICAg
ICAgICAgICAgIGN1c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjogZG9tLCBs
YWJlbDogbGFiZWwgfHwgZG9tLCBlbmFibGVkOiByZWMuZW5hYmxlZCAhPT0gZmFsc2UgfSk7CiAg
ICAgICAgICAgICAgYWRkZWRDb3VudCsrOwogICAgICAgICAgICB9CiAgICAgICAgICB9CgogICAg
ICAgICAgaWYgKCFvdmVyd3JpdGUgJiYgYWRkZWRDb3VudCA9PT0gMCAmJiB1cGRhdGVkQ291bnQg
PT09IDApIHsKICAgICAgICAgICAgdG9hc3QoYOacquWPkeeOsOWPr+aWsOWinuaIluabtOaWsOea
hOacieaViOinhOWImSR7c2tpcHBlZENvdW50ID8gYO+8iOi3s+i/hyAke3NraXBwZWRDb3VudH0g
5p2h5peg5pWI77yJYCA6ICcnfWAsIHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAg
ICB9CgogICAgICAgICAgY29uc3Qgc3VtbWFyeSA9IG92ZXJ3cml0ZQogICAgICAgICAgICA/IGDl
t7LmlbTmnLrov5jljp/vvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRh
dGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJ
YAogICAgICAgICAgICA6IGDlt7Llr7zlhaXvvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHm
m7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g
5Liq5YiG57uE77yJYDsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAg
ICAgIGVuYWJsZWRfZ3JvdXBzOiBuZXh0RW5hYmxlZEdyb3VwcywKICAgICAgICAgICAgZGlzYWJs
ZWRfZG9tYWluczogQXJyYXkuZnJvbShuZXh0RGlzYWJsZWRTZXQpLAogICAgICAgICAgICBjdXN0
b21fZW50cmllczogQXJyYXkuZnJvbShjdXN0b21NYXAudmFsdWVzKCkpCiAgICAgICAgICB9LCBz
a2lwcGVkQ291bnQgPyBgJHtzdW1tYXJ5fe+8jOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg
5pWIYCA6IHN1bW1hcnkpOwogICAgICAgIH07CiAgICAgICAgcmVhZGVyLnJlYWRBc1RleHQoZmls
ZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1jc3YtYnRuJykuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0QWxsRGly
ZWN0UnVsZUl0ZW1zKCk7CiAgICAgICAgY29uc3Qgcm93cyA9IFsnZ3JvdXAsZG9tYWluLGxhYmVs
LGVuYWJsZWQnXTsKICAgICAgICBmb3IgKGNvbnN0IGl0IG9mIGl0ZW1zKSB7CiAgICAgICAgICBy
b3dzLnB1c2goWwogICAgICAgICAgICBjc3ZFc2NhcGUoaXQuZ3JvdXBUaXRsZSksCiAgICAgICAg
ICAgIGNzdkVzY2FwZShpdC5kb21haW4pLAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQubGFiZWwp
LAogICAgICAgICAgICBpdC5lbmFibGVkID8gJzEnIDogJzAnCiAgICAgICAgICBdLmpvaW4oJywn
KSk7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgcm93cy5qb2luKCdc
clxuJykgKyAnXHJcbic7CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChu
ZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwogICAg
ICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVm
ID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWFsbC5jc3YnOwogICAg
ICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RV
UkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7
hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yIQ1NW77yJYCk7CiAgICAgIH0pOwoKICAg
ICAgJCgnI2RyLWV4cG9ydC1qc29uLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkg
PT4gewogICAgICAgIGNvbnN0IGl0ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpOwog
ICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB2ZXJzaW9uOiAyLAogICAgICAgICAg
ZXhwb3J0ZWRfYXQ6IG5ldyBEYXRlKCkudG9JU09TdHJpbmcoKSwKICAgICAgICAgIGVuYWJsZWRf
Z3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10sCiAgICAgICAgICBkaXNh
YmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSwKICAgICAg
ICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10sCiAg
ICAgICAgICBpdGVtczogaXRlbXMubWFwKCh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVk
IH0pID0+ICh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pKQogICAgICAgIH07CiAg
ICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbSlNPTi5zdHJp
bmdpZnkocGF5bG9hZCwgbnVsbCwgMildLCB7IHR5cGU6ICdhcHBsaWNhdGlvbi9qc29uJyB9KSk7
CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBh
LmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYmFja3VwLmpz
b24nOwogICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZv
a2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0
IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yISlNPTu+8iWApOwogICAg
ICB9KTsKCiAgICAgIC8qIEluaXRpYWwgTG9hZCAmIEluZGVwZW5kZW50IFBvbGxpbmcgKDFzIHVz
ZXJzLCA1cyBzeXN0ZW0gaGVhbHRoLCA2MHMgaGlzdG9yeSkgKi8KICAgICAgbG9hZCh0cnVlKTsK
ICAgICAgbG9hZFN5c3RlbSgpOwogICAgICBsb2FkSGlzdG9yeSgpOwogICAgICBsb2FkRGlyZWN0
UnVsZXMoKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4gewogICAgICAgIGNvbnN0IG1vZGFsT3Bl
biA9IHN0YXRlLmRyYXdlclVzZXIgIT09IG51bGwgfHwgY3JlYXRlRGlhbG9nLm9wZW4gfHwgcmVz
ZXREaWFsb2cub3BlbiB8fCByZXNldFJlc3VsdERpYWxvZy5vcGVuIHx8IGRlbGV0ZURpYWxvZy5v
cGVuIHx8IGltcG9ydERpYWxvZy5vcGVuOwogICAgICAgIGlmICghc3RhdGUuYnVzeSAmJiAhbW9k
YWxPcGVuKSBsb2FkKGZhbHNlKTsKICAgICAgfSwgMTAwMCk7CiAgICAgIHNldEludGVydmFsKCgp
ID0+IHsgbG9hZFN5c3RlbSgpOyB9LCA1MDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4geyBs
b2FkSGlzdG9yeSgpOyB9LCA2MDAwMCk7CiAgICB9KSgpOwogIDwvc2NyaXB0Pgo8L2JvZHk+Cjwv
aHRtbD4K
SB_USER_ADMIN_PAGE_B64
  chmod 700 "${WORK_DIR}/sb-user.py"
  chmod 600 "${WORK_DIR}/admin-page.html"
  ln -sf "${WORK_DIR}/sb-user.py" /usr/bin/sb-user

  # 每次安装/升级均初始化：这会把旧的公共 Hysteria2/TUIC 入站收缩为仅本机可用的模板，
  # 使已缓存的旧公共节点不能绕过用户流量统计与额度。
  local SB_USER_INIT_STATUS=0
  if command -v timeout >/dev/null 2>&1; then
    timeout 60s /usr/bin/sb-user init >/dev/null 2>&1 || SB_USER_INIT_STATUS=$?
  else
    /usr/bin/sb-user init >/dev/null 2>&1 || SB_USER_INIT_STATUS=$?
  fi
  [ "$SB_USER_INIT_STATUS" -eq 0 ] || {
    warning " Failed to initialize Hysteria2/TUIC multi-user manager. Run [sb-user init] for details."
    return 1
  }

  if command -v systemctl >/dev/null 2>&1; then
    cat > /etc/systemd/system/sb-user-collect.service << EOF
[Unit]
Description=Sing-box per-user traffic accounting
After=network-online.target sing-box.service

[Service]
Type=oneshot
ExecStart=/usr/bin/sb-user collect
EOF

    cat > /etc/systemd/system/sb-user-collect.timer << EOF
[Unit]
Description=Collect Sing-box per-user traffic every 30 seconds

[Timer]
OnBootSec=30s
OnUnitActiveSec=30s
AccuracySec=5s
Persistent=true

[Install]
WantedBy=timers.target
EOF
    cat > /etc/systemd/system/sb-user-web.service << EOF
[Unit]
Description=Sing-box user subscriptions and administrator web console
After=network-online.target sing-box.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/bin/sb-user web --port 18081
Restart=on-failure
RestartSec=2s
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable --now sb-user-collect.timer >/dev/null 2>&1 || true
    systemctl enable --now sb-user-web.service >/dev/null 2>&1 || {
      warning " Failed to start user subscription and administrator web service. Check [systemctl status sb-user-web.service]."
    }
  fi
}

input_node_name() {
  # 输入节点名，以系统的 hostname 作为默认（新安装 / 无既有协议重新添加时询问）
  local NODE_NAME_INPUT=''
  if [ -z "$NODE_NAME_CONFIRM" ]; then
    local EMOJI="${EMOJI4:-$EMOJI6}"
    local EMOJI="${EMOJI}${EMOJI:+ }"
    if command -v hostname >/dev/null 2>&1; then
      local NODE_NAME_DEFAULT="${EMOJI}$(hostname)"
    elif [ -s /etc/hostname ]; then
      local NODE_NAME_DEFAULT="${EMOJI}$(cat /etc/hostname)"
    else
      local NODE_NAME_DEFAULT="${EMOJI}Sing-Box"
    fi
    [[ "$IS_FAST_INSTALL" = 'is_fast_install' || "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]] && NODE_NAME_CONFIRM="${NODE_NAME_DEFAULT}"
    if [ -z "$NODE_NAME_CONFIRM" ]; then
      (( STEP_NUM++ )) || true
      reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 13) " NODE_NAME_INPUT
    fi
    grep -q '^$' <<< "$NODE_NAME_INPUT" && NODE_NAME_CONFIRM="$NODE_NAME_DEFAULT" || NODE_NAME_CONFIRM="${EMOJI}${NODE_NAME_INPUT}"
  fi
}

# 更换优选域名 / reality SNI / 节点名 / UUID
change_config() {
  [ ! -d "${WORK_DIR}" ] && error " $(text 107) "

  local MENU_IDX=() MENU_KEY=() MENU_VAL=()

  # 优选 CDN
  ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1 && local CDN_NOW=$(awk -F '"' '/"CDN"/{print $4; exit}' ${WORK_DIR}/conf/*-ws*inbounds.json) && MENU_IDX+=(128) && MENU_KEY+=(cdn) && MENU_VAL+=("$CDN_NOW")

  # Reality SNI
  ls ${WORK_DIR}/conf/*reality_inbounds.json >/dev/null 2>&1 && local SNI_NOW=$(awk 'match($0, /"server_name"[[:space:]]*:[[:space:]]*"[^"]+"/){gsub(/.*: *"/,""); gsub(/".*/,""); print; exit}' ${WORK_DIR}/conf/*reality_inbounds.json) && MENU_IDX+=(129) && MENU_KEY+=(sni) && MENU_VAL+=("$SNI_NOW")

  # 监听端口
  local PORTS_NOW=$(awk -F ':|,' '/"listen_port"/{print $2}' ${WORK_DIR}/conf/*_inbounds.json 2>/dev/null)
  if [ -n "$PORTS_NOW" ]; then
    MENU_IDX+=(30) && MENU_KEY+=(ports) && MENU_VAL+=("$(format_ports_display ${PORTS_NOW})")
  fi

  # 节点名
  local NAME_NOW=$(awk '/"tag"/{gsub(/^.*"tag": *"/,""); gsub(/".*/,""); sub(/ [^ ]*$/,""); print; exit}' ${WORK_DIR}/conf/*_inbounds.json 2>/dev/null)
  [ -n "$NAME_NOW" ] && MENU_IDX+=(130) && MENU_KEY+=(name) && MENU_VAL+=("$NAME_NOW")

  # UUID / Password
  local UUID_NOW="$(awk -F'"' '/"uuid"[[:space:]]*:[[:space:]]*"/ || /"id"[[:space:]]*:[[:space:]]*"/ {print $4; exit}' ${WORK_DIR}/conf/*_inbounds.json 2>/dev/null)"
  [ -n "$UUID_NOW" ] && MENU_IDX+=(131) && MENU_KEY+=(uuid) && MENU_VAL+=("$UUID_NOW")

  # 服务器 IP
  ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1 && local SERVER_IP_NOW=$(awk -F '"' '/"WS_SERVER_IP_SHOW"/{print $4; exit}' ${WORK_DIR}/conf/*-ws*inbounds.json) || local SERVER_IP_NOW=$([ -s ${WORK_DIR}/list ] && grep -A1 '"tag"' ${WORK_DIR}/list | sed -E '/-ws(-tls)*",$/{N;d}' | awk -F '"' '/"server"/{count++; if (count == 1) {print $4; exit}}')
  [ -n "$SERVER_IP_NOW" ] && MENU_IDX+=(132) && MENU_KEY+=(serverip) && MENU_VAL+=("$SERVER_IP_NOW")

  # 从 sing-box 格式的 list 中提取 client-fingerprint，取第一个匹配值；无 list（未开启订阅）时默认 chrome
  local FP_NOW=chrome
  [ -s ${WORK_DIR}/list ] && FP_NOW=$(awk -F '"' '/"fingerprint"/{print $4; exit}' ${WORK_DIR}/list)
  [ -n "$FP_NOW" ] || FP_NOW=chrome
  [ -n "$FP_NOW" ] && MENU_IDX+=(48) && MENU_KEY+=(fingerprint) && MENU_VAL+=("$FP_NOW")

  # 指定网络出口
  local BIND_IFACE_NOW=$(awk -F '"' '/"bind_interface"[[:space:]]*:[[:space:]]*"/{print $4}' "${WORK_DIR}/conf/01_outbounds.json" 2>/dev/null)
  MENU_IDX+=(67) && MENU_KEY+=(bindinterface) && MENU_VAL+=("${BIND_IFACE_NOW:-default}")

  # 订阅开关（基于 nginx.conf 文件内容检测）
  if [ -s "${WORK_DIR}/nginx.conf" ] && \
     grep -qE 'location ~ \^/[^/]+/auto \{' "${WORK_DIR}/nginx.conf" 2>/dev/null; then
    MENU_IDX+=(109) && MENU_KEY+=(subscribe) && MENU_VAL+=("$(text 109)")
  else
    MENU_IDX+=(108) && MENU_KEY+=(subscribe) && MENU_VAL+=("$(text 108)")
  fi

  # Hysteria2 带宽和端口跳跃（仅在 Hysteria2 已安装时显示）
  if ls ${WORK_DIR}/conf/*_${NODE_TAG[1]}_inbounds.json >/dev/null 2>&1; then
    local HY2_LINE=''
    [ -s ${WORK_DIR}/subscribe/proxies ] && HY2_LINE=$(grep 'type: hysteria2' ${WORK_DIR}/subscribe/proxies)
    if [[ "$HY2_LINE" =~ up:[[:space:]]*\"([0-9]+)[[:space:]]*Mbps\".*down:[[:space:]]*\"([0-9]+)[[:space:]]*Mbps\" ]]; then
      HY2_UP_NOW="${BASH_REMATCH[1]}"
      HY2_DOWN_NOW="${BASH_REMATCH[2]}"
    elif [[ "$HY2_LINE" =~ down:[[:space:]]*\"([0-9]+)[[:space:]]*Mbps\".*up:[[:space:]]*\"([0-9]+)[[:space:]]*Mbps\" ]]; then
      HY2_DOWN_NOW="${BASH_REMATCH[1]}"
      HY2_UP_NOW="${BASH_REMATCH[2]}"
    fi
    HY2_UP_NOW=${HY2_UP_NOW:-200}
    HY2_DOWN_NOW=${HY2_DOWN_NOW:-1000}

    MENU_IDX+=(140) && MENU_KEY+=(hy2bw) && MENU_VAL+=("${HY2_UP_NOW}/${HY2_DOWN_NOW}")

    if grep -q 'realm-opts' <<< "$HY2_LINE"; then
      local HY2_REALM_ACTION="$(text 63)"
      MENU_IDX+=(63)
    else
      local HY2_REALM_ACTION="$(text 65)"
      MENU_IDX+=(65)
    fi
    MENU_KEY+=(hy2realm) && MENU_VAL+=("${HY2_REALM_ACTION}")

    check_port_hopping_nat
    MENU_IDX+=(139) && MENU_KEY+=(hy2hopping) && MENU_VAL+=("${HY2_PORT_HOPPING_RANGE}")
  fi

  # 自定义路由规则（仅在 warp-ep 存在时显示）
  grep -q '"warp-ep"' ${WORK_DIR}/conf/02_endpoints.json 2>/dev/null && {
    CUSTOM_ROUTE_COUNT=$(custom_route_count)
    MENU_IDX+=(150) && MENU_KEY+=(customroute) && MENU_VAL+=("${CUSTOM_ROUTE_COUNT}")
    MENU_IDX+=(174) && MENU_KEY+=(warpaccount) && MENU_VAL+=("")
  }

  [ "${#MENU_IDX[@]}" -eq 0 ] && error " $(text 107) "

  # 显示动态菜单
  hint "\n $(text 127)\n"
  for MENU_INDEX in "${!MENU_IDX[@]}"; do
    local VAL_ITEM="${MENU_VAL[MENU_INDEX]}"
    local RAW_ITEM
    eval "RAW_ITEM=\"\${${L}[${MENU_IDX[MENU_INDEX]}]}\""
    eval "hint \" $(printf '%2d' $(( MENU_INDEX+1 ))). ${RAW_ITEM}\""
  done
  hint ""
  reading " $(text 24) " CHOOSE_NODE_INFO

  if ! [[ "$CHOOSE_NODE_INFO" =~ ^[0-9]+$ ]] || \
     [ "$CHOOSE_NODE_INFO" -lt 1 ] || \
     [ "$CHOOSE_NODE_INFO" -gt "${#MENU_IDX[@]}" ]; then
    info " $(text 135) " && return
  fi

  local IDX=$(( CHOOSE_NODE_INFO - 1 ))
  local KEY="${MENU_KEY[IDX]}"
  local OLD="${MENU_VAL[IDX]}"

  # 特殊操作路由（不走通用替换逻辑）
  if  [ "$KEY" = "cdn" ]; then
    input_cdn
    ls ${WORK_DIR}/conf/*vmess-ws*inbounds.json >/dev/null 2>&1 && sed -i "s|CDN\": \".*\"|CDN\": \"${CDN}\"|g; s|CDN_PORT\": \".*\"|CDN_PORT\": \"${CDN_PORT[17]}\"|g" ${WORK_DIR}/conf/*vmess-ws*inbounds.json 2>/dev/null

    ls ${WORK_DIR}/conf/*vless-ws*inbounds.json >/dev/null 2>&1 && sed -i "s|CDN\": \".*\"|CDN\": \"${CDN}\"|g; s|CDN_PORT\": \".*\"|CDN_PORT\": \"${CDN_PORT[18]}\"|g" ${WORK_DIR}/conf/*vless-ws*inbounds.json 2>/dev/null

    export_list
    return
  elif [ "$KEY" = "serverip" ]; then
    # 重新检测并确认服务器所有 IP（多 IP 订阅）
    detect_all_ips
    confirm_server_ips
    [ "${#SERVER_IPS[@]}" -eq 0 ] && SERVER_IPS=("$OLD")
    SERVER_IP=${SERVER_IPS[0]} && WS_SERVER_IP_SHOW=$SERVER_IP
    find ${WORK_DIR} -type f | xargs -P 50 sed -i -e "s|\"server\": \"${OLD}\"|\"server\": \"${SERVER_IP}\"|g; s|\"WS_SERVER_IP_SHOW\": \"${OLD}\"|\"WS_SERVER_IP_SHOW\": \"${SERVER_IP}\"|g" 2>/dev/null
    export_list
    return
  elif [ "$KEY" = "ports" ]; then
    change_port_mode
    return
  elif [ "$KEY" = "hy2bw" ]; then
    # 修改 Hysteria2 带宽
    local HY2_UP HY2_DOWN
    while true; do
      reading " $(text 141) " HY2_UP
      [[ "$HY2_UP" =~ ^[1-9][0-9]*$ ]] && break
      warning " $(text 143) "
    done
    while true; do
      reading " $(text 142) " HY2_DOWN
      [[ "$HY2_DOWN" =~ ^[1-9][0-9]*$ ]] && break
      warning " $(text 143) "
    done
    [ -s ${WORK_DIR}/subscribe/proxies ] && sed -i -E "s/(up: \")([0-9]+)( Mbps\")/\1${HY2_UP}\3/g; s/(down: \")([0-9]+)( Mbps\")/\1${HY2_DOWN}\3/g" ${WORK_DIR}/subscribe/proxies
    hint " $(text 112) "
    export_list
    return
  elif [ "$KEY" = "hy2realm" ]; then
    # 添加 / 删除 Hysteria2 Realm；菜单已明确显示开启/关闭动作，这里不再二次确认 Realm 本身
    # 判断依据与菜单显示一致：检查 subscribe/proxies 中是否有 realm-opts
    local HY2_LINE=''
    [ -s ${WORK_DIR}/subscribe/proxies ] && HY2_LINE=$(grep 'type: hysteria2' ${WORK_DIR}/subscribe/proxies)
    if grep -q 'realm-opts' <<< "$HY2_LINE"; then
      # 已开启 → 直接关闭，不需要二次确认
      set_hy2_realm_config disable
      sync_hy2_warp_route disable
    else
      # 未开启 → 获取配置后开启，询问 WARP 辅助打洞
      fetch_nodes_value
      # Realm 与端口跳跃互斥：端口跳跃已开启时需确认，确认后先关闭端口跳跃
      check_port_hopping_nat
      if [ -n "$PORT_HOPPING_START" ] && [ -n "$PORT_HOPPING_END" ]; then
        local HY2_CONFIRM
        reading "\n $(text 110) " HY2_CONFIRM
        [[ "${HY2_CONFIRM,,}" =~ ^(y|yes)$ ]] || return
        del_port_hopping_nat
        unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE
      fi
      IS_HY2_REALM=is_hy2_realm
      HY2_REALM_ID="${HY2_REALM_ID:-${UUID[12]:-${UUID_CONFIRM}}}"
      input_hy2_warp
      set_hy2_realm_config enable
      [ "$IS_HY2_WARP" = 'is_hy2_warp' ] && sync_hy2_warp_route enable || sync_hy2_warp_route disable
    fi
    cmd_systemctl reload sing-box
    export_list
    return
  elif [ "$KEY" = "hy2hopping" ]; then
    # 修改 Hysteria2 端口跳跃
    check_port_hopping_nat
    local OLD_START="$PORT_HOPPING_START" OLD_END="$PORT_HOPPING_END"
    # Realm 与端口跳跃互斥：Realm 已开启时先确认，确认后才进入端口跳跃流程
    local HY2_LINE=''
    [ -s ${WORK_DIR}/subscribe/proxies ] && HY2_LINE=$(grep 'type: hysteria2' ${WORK_DIR}/subscribe/proxies)
    if grep -q 'realm-opts' <<< "$HY2_LINE"; then
      local HY2_CONFIRM
      reading "\n $(text 183) " HY2_CONFIRM
      [[ "${HY2_CONFIRM,,}" =~ ^(y|yes)$ ]] || return
      set_hy2_realm_config disable
      sync_hy2_warp_route disable
    fi
    hint "\n $(text 97) \n"

    local HOPPING_ERROR_TIME=6
    local NEW_RANGE=""
    until [ -n "$IS_HOPPING_SET" ]; do
      if [ -z "$NEW_RANGE" ]; then
        (( HOPPING_ERROR_TIME-- )) || true
        case "$HOPPING_ERROR_TIME" in
          0 ) error "\n $(text 3) \n" ;;
          5 ) reading " $(text 98) " NEW_RANGE ;;
          * ) reading " $(text 98) " NEW_RANGE ;;
        esac
      fi

      # 预处理：将所有分隔符统一为冒号，过滤非法字符
      NEW_RANGE=$(sed 's/[-－—：]/:/g' <<< "$NEW_RANGE" | tr -cd '0-9:')

      if [[ -z "$NEW_RANGE" || "${NEW_RANGE,,}" =~ ^(n|no)$ ]]; then
        # 禁用端口跳跃
        [ -n "$OLD_START" ] && [ -n "$OLD_END" ] && del_port_hopping_nat
        unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE
        IS_HOPPING_SET=true
      elif [[ "$NEW_RANGE" =~ ^[0-9]{4,5}:[0-9]{4,5}$ ]]; then
        local NEW_START=${NEW_RANGE%:*} NEW_END=${NEW_RANGE#*:}
        if [[ "$NEW_START" -lt "$NEW_END" && "$NEW_START" -ge "$MIN_HOPPING_PORT" && "$NEW_END" -le "$MAX_HOPPING_PORT" ]]; then
          # 删除旧规则，添加新规则
          [ -n "$OLD_START" ] && [ -n "$OLD_END" ] && del_port_hopping_nat
          PORT_HOPPING_START=$NEW_START
          PORT_HOPPING_END=$NEW_END
          HY2_PORT_HOPPING_RANGE="$NEW_RANGE"
          local HOPPING_TARGET="$PORT_HOPPING_TARGET"
          [ -z "$HOPPING_TARGET" ] && HOPPING_TARGET=$(awk -F '[:,]' '/"listen_port"/{print $2; exit}' ${WORK_DIR}/conf/*_${NODE_TAG[1]}_inbounds.json 2>/dev/null | tr -d ' ')
          # 静默添加端口跳跃规则，不显示 UFW 检测和成功提示
          (add_port_hopping_nat "$PORT_HOPPING_START" "$PORT_HOPPING_END" "$HOPPING_TARGET") >/dev/null 2>&1
          IS_HOPPING_SET=true
        else
          warning "\n $(text 36) " && unset NEW_RANGE
        fi
      else
        warning "\n $(text 36) " && unset NEW_RANGE
      fi
    done

    export_list
    return
  elif [ "$KEY" = "customroute" ]; then
    custom_route_menu
    return
  elif [ "$KEY" = "warpaccount" ]; then
    change_warp_account
    return
  elif [ "$KEY" = "fingerprint" ]; then
    # 修改客户端指纹
    hint "\n $(text 51) \n" && reading " $(text 24) " FP_CHOICE
    case "$FP_CHOICE" in
      ""|1) NEW_VAL="chrome" ;;
      2 ) NEW_VAL="firefox" ;;
      * ) NEW_VAL="$FP_CHOICE" ;;
    esac
    [[ ! "${NEW_VAL,,}" =~ ^[0-9a-z]+$ ]] && error " $(text 56) " || FINGER_PRINT="$NEW_VAL"
    export_list
    return
  elif [ "$KEY" = "bindinterface" ]; then
    # 指定网络出口 — 获取系统接口列表 + 选择 + 更新 JSON
    local IFACE_LIST=() CHOOSE_BIND IDX=2 TMP_FILE="${WORK_DIR}/conf/01_outbounds.json.tmp"

    if command -v ip >/dev/null 2>&1; then
      while read -r _ iface; do
        iface="${iface%%:*}"
        iface="${iface%%@*}"
        [ "$iface" != "lo" ] && IFACE_LIST+=("$iface")
      done < <(ip -o link show up 2>/dev/null)
    elif command -v ifconfig >/dev/null 2>&1; then
      while read -r iface _; do
        iface="${iface%%:}"
        [ "$iface" != "lo" ] && IFACE_LIST+=("$iface")
      done < <(ifconfig -a 2>/dev/null | awk '/^[a-zA-Z]/')
    else
      for IFACE_ITEM in /sys/class/net/*; do
        IFACE_ITEM="${IFACE_ITEM##*/}"
        [ "$IFACE_ITEM" != "lo" ] && IFACE_LIST+=("$IFACE_ITEM")
      done
    fi
    mapfile -t IFACE_LIST < <(printf '%s\n' "${IFACE_LIST[@]}" | sort -u)
    [ "${#IFACE_LIST[@]}" -eq 0 ] && warning " $(text 84) " && return

    hint "\n $(text 77) \n"
    hint " $(text 78) "
    for IFACE_ITEM in "${IFACE_LIST[@]}"; do
      hint " $IDX. $IFACE_ITEM"
      ((IDX++))
    done
    hint " 0. $(text 35)"
    hint ""
    reading " $(text 24) " CHOOSE_BIND

    if [[ "$CHOOSE_BIND" == "1" || "${CHOOSE_BIND,,}" == "default" ]]; then
      jq_exec '.outbounds |= map(if .tag == "direct" then del(.bind_interface) else . end)' \
        "${WORK_DIR}/conf/01_outbounds.json" > "$TMP_FILE" && mv "$TMP_FILE" "${WORK_DIR}/conf/01_outbounds.json"
      info " $(text 84) $(text 78 | sed 's/^1\. //')"
    elif [[ "$CHOOSE_BIND" =~ ^[0-9]+$ ]] && [ "$CHOOSE_BIND" -ge 2 ] && [ "$CHOOSE_BIND" -le "$((IDX - 1))" ]; then
      local SELECTED_IF="${IFACE_LIST[$((CHOOSE_BIND - 2))]}"
      jq_exec --arg iface "$SELECTED_IF" '.outbounds |= map(if .tag == "direct" then .bind_interface = $iface else . end)' \
        "${WORK_DIR}/conf/01_outbounds.json" > "$TMP_FILE" && mv "$TMP_FILE" "${WORK_DIR}/conf/01_outbounds.json"
      info " $(text 84) $SELECTED_IF"
    elif [ "$CHOOSE_BIND" == "0" ]; then
      return
    else
      warning " Invalid selection " && return
    fi

    cmd_systemctl reload sing-box
    export_list
    return
  elif [ "$KEY" = "subscribe" ]; then
    # 订阅开关 — 检测 nginx.conf 中是否存在订阅分发 location 块
    if grep -qE 'location ~ \^/[^/]+/auto \{' "${WORK_DIR}/nginx.conf" 2>/dev/null; then
      # 已开启 → 关闭订阅
      info "\n $(text 109) "
      # 检测 Argo 真实状态（Alpine 和 systemd 通用：检查守护进程文件是否存在）
      [ -s ${ARGO_DAEMON_FILE} ] && IS_ARGO=is_argo || IS_ARGO=no_argo
      # 从旧 nginx.conf 读取 PORT_NGINX（确定文件存在，无需条件判断）
      PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf)
      IS_SUB=no_sub
      fetch_nodes_value
      # 判断是否还需要 nginx：有 WS 协议且 Argo 反代
      if { [ -n "$PORT_VMESS_WS" ] || [ -n "$PORT_VLESS_WS" ]; } && [ "$IS_ARGO" = 'is_argo' ]; then
        export_nginx_conf_file
      else
        nginx_stop
        rm -f ${WORK_DIR}/nginx.conf
        unset PORT_NGINX
      fi
      # 重新生成守护文件并同步 nginx（systemd ExecStartPre / OpenRC start_pre 与最终状态一致）
      sing-box_systemd
      nginx_sync
      /bin/rm -f ${WORK_DIR}/subscribe/qr
      export_list
      info " $(text 112) "
    else
      # 未开启 → 开启订阅
      info "\n $(text 108) "
      IS_SUB=is_sub
      # 确保 nginx 已安装
      if ! command -v nginx >/dev/null 2>&1; then
        info "\n $(text 7) nginx"
        ${PACKAGE_INSTALL[int]} nginx >/dev/null 2>&1
      fi
      check_arch
      [ ! -e "${WORK_DIR}/qrencode" ] && \
        wget --no-check-certificate --continue -qO ${WORK_DIR}/qrencode \
          ${GH_PROXY}https://github.com/fscarmen/client_template/raw/main/qrencode-go/qrencode-go-linux-$QRENCODE_ARCH 2>/dev/null \
          && chmod +x ${WORK_DIR}/qrencode
      fetch_nodes_value
      [ -z "$PORT_NGINX" ] && input_nginx_port
      export_nginx_conf_file
      # 重新生成守护文件并同步 nginx（含 Alpine / CentOS7，重启后 nginx 随服务拉起）
      sing-box_systemd
      nginx_sync
      export_list
      info " $(text 112) "
    fi
    return
  fi

  hint ""
  [ -z "$NEW_VAL" ] && reading " $(text 134) " NEW_VAL
  [ -z "$NEW_VAL" ] && info " $(text 135) " && return

  # 各 key 的校验
  if [ "$KEY" = "uuid" ]; then
    [[ ! "${NEW_VAL,,}" =~ ^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$ ]] && error " $(text 4) "
  elif [ "$KEY" = "sni" ]; then
    ssl_certificate "$NEW_VAL"
  fi

  # 批量替换
  find ${WORK_DIR} -type f | xargs -P 50 sed -i "s|${OLD}|${NEW_VAL}|g" 2>/dev/null
  [[ ! "$KEY" =~ ^(fingerprint)$ ]] && cmd_systemctl reload sing-box
  export_list
}

# 创建 Argo Tunnel API
create_argo_tunnel() {
  local CLOUDFLARE_API_TOKEN="$1"
  local ARGO_DOMAIN="$2"
  local SERVICE_PORT="$3"
  local TUNNEL_NAME=${ARGO_DOMAIN%%.*}
  local ROOT_DOMAIN=${ARGO_DOMAIN#*.}

  api_error() {
    local RESPONSE="$1"
    local CHECK_ZONE_ID="$2"

    if grep -q '"code":9109,' <<< "$RESPONSE"; then
      warning " $(text 122) " && sleep 2 && return 2
    elif grep -q '"code":7003,' <<< "$RESPONSE"; then
      warning " $(text 126) " && sleep 2 && return 3
    elif grep -q 'check_zone_id' <<< "$CHECK_ZONE_ID" && grep -q '"count":0,' <<< "$RESPONSE"; then
      warning " $(text 123) " && sleep 2 && return 4
    elif grep -q '"code":10000,' <<< "$RESPONSE"; then
      warning " $(text 124) " && sleep 2 && return 1
    elif grep -q '"success":true' <<< "$RESPONSE"; then
      return 0
    else
      warning " $(text 125) " && sleep 2 && return 5
    fi
  }

  # 步骤 1: 获取 Zone ID 和 Account ID
  local ZONE_RESPONSE=$(wget --no-check-certificate -qO- --content-on-error \
    --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    --header="Content-Type: application/json" \
    "https://api.cloudflare.com/client/v4/zones?name=${ROOT_DOMAIN}")

  api_error "$ZONE_RESPONSE" 'check_zone_id' || return $?

  [[ "$ZONE_RESPONSE" =~ \"id\":\"([^\"]+)\".*\"account\":\{\"id\":\"([^\"]+)\" ]] && local ZONE_ID="${BASH_REMATCH[1]}" ACCOUNT_ID="${BASH_REMATCH[2]}" || \
  return 5

  # 步骤 2: 查询并处理现有 Tunnel
  local TUNNEL_LIST=$(wget --no-check-certificate -qO- --content-on-error \
    --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    --header="Content-Type: application/json" \
    "https://api.cloudflare.com/client/v4/accounts/${ACCOUNT_ID}/cfd_tunnel?is_deleted=false")

  api_error "$TUNNEL_LIST" || return $?

  local TUNNEL_LIST_SPLIT=$(awk 'BEGIN{RS="";FS=""}{s=substr($0,index($0,"\"result\":[")+10);d=0;b="";for(i=1;i<=length(s);i++){c=substr(s,i,1);if(c=="{")d++;if(d>0)b=b c;if(c=="}"){d--;if(d==0){print b;b=""}}}}' <<< "$TUNNEL_LIST")

  # 检查是否存在同名 Tunnel
  while true; do
    unset TUNNEL_CHECK EXISTING_TUNNEL_ID EXISTING_TUNNEL_STATUS
    local TUNNEL_CHECK=$(grep '\"name\":\"'$TUNNEL_NAME'\"' <<< "$TUNNEL_LIST_SPLIT")
    if [[ "$TUNNEL_CHECK" =~ \"id\":\"([^\"]+)\".*\"status\":\"([^\"]+)\" ]]; then
      local EXISTING_TUNNEL_ID=${BASH_REMATCH[1]} EXISTING_TUNNEL_STATUS=${BASH_REMATCH[2]}
      # 处理状态显示的本地化
      grep -qw 'C' <<< "$L" && EXISTING_TUNNEL_STATUS=$(sed 's/inactive/停用（未激活）/; s/down/离线/; s/healthy/连接中/; s/degraded/降级/ ' <<< "$EXISTING_TUNNEL_STATUS")
      reading "\n $(text 120) " OVERWRITE
      if grep -qw 'n' <<< "${OVERWRITE,,}"; then
        # 询问用户输入另一个域名前缀
        unset ARGO_DOMAIN
        reading "\n $(text 87) " ARGO_DOMAIN

        # 用户直接回车，使用临时域名，退出当前流程
        ! grep -q '\.' <<< "$ARGO_DOMAIN" && return 5

        # 更新TUNNEL_NAME和ROOT_DOMAIN，循环会自动检查新名称
        TUNNEL_NAME=${ARGO_DOMAIN%%.*}
        ROOT_DOMAIN=${ARGO_DOMAIN#*.}
      else
        # 用户选择覆盖，则跳出循环继续执行创建流程
        break
      fi
    else
      # 如果新域名不存在，则跳出循环继续执行创建流程
      unset TUNNEL_CHECK EXISTING_TUNNEL_ID EXISTING_TUNNEL_STATUS
      break
    fi
  done

  # 如果同名 Tunnel 不存在，则先创建
  if grep -q '^$' <<< "$EXISTING_TUNNEL_ID"; then
    # 生成 Tunnel Secret (至少 32 字节的 base64 编码)
    local TUNNEL_SECRET=$(openssl rand -base64 32)

    # 创建新 Tunnel
    local CREATE_RESPONSE=$(wget --no-check-certificate -qO- --content-on-error \
      --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
      --header="Content-Type: application/json" \
      --post-data="{
        \"name\": \"$TUNNEL_NAME\",
        \"config_src\": \"cloudflare\",
        \"tunnel_secret\": \"$TUNNEL_SECRET\"
      }" \
      "https://api.cloudflare.com/client/v4/accounts/${ACCOUNT_ID}/cfd_tunnel")

    api_error "$CREATE_RESPONSE" || return $?

    [[ $CREATE_RESPONSE =~ \"id\":\"([^\"]+)\".*\"token\":\"([^\"]+)\" ]] && \
    local TUNNEL_ID=${BASH_REMATCH[1]} TUNNEL_TOKEN=${BASH_REMATCH[2]} || \
    return 5
  else
    # 如果有同名 Tunnel (EXISTING_TUNNEL_ID 非空），则获取其 TOKEN
    local EXISTING_TUNNEL_TOKEN=$(wget -qO- --content-on-error \
      --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
      --header="Content-Type: application/json" \
      "https://api.cloudflare.com/client/v4/accounts/${ACCOUNT_ID}/cfd_tunnel/${EXISTING_TUNNEL_ID}/token")

    api_error "$EXISTING_TUNNEL_TOKEN" || return $?

    local TUNNEL_ID=$EXISTING_TUNNEL_ID \
    TUNNEL_TOKEN=$(sed -n 's/.*"result":"\([^"]\+\)".*/\1/p' <<< "$EXISTING_TUNNEL_TOKEN") && \
    TUNNEL_SECRET=$(base64 -d <<< "$TUNNEL_TOKEN" | sed 's/.*"s":"\([^"]\+\)".*/\1/') || \
    return 5
  fi

  # 步骤 3: 配置 Tunnel ingress 规则... 不管原来的规则，一率覆盖处理
 local CONFIG_RESPONSE=$(wget --no-check-certificate -qO- --content-on-error \
  --method=PUT \
  --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
  --header="Content-Type: application/json" \
  --body-data="{
    \"config\": {
      \"ingress\": [
        {
          \"service\": \"http://localhost:${SERVICE_PORT}\",
          \"hostname\": \"${ARGO_DOMAIN}\"
        },
        {
          \"service\": \"http_status:404\"
        }
      ],
      \"warp-routing\": {
        \"enabled\": false
      }
    }
  }" \
  "https://api.cloudflare.com/client/v4/accounts/${ACCOUNT_ID}/cfd_tunnel/${TUNNEL_ID}/configurations")

  api_error "$CONFIG_RESPONSE" || return $?

  # 步骤 4: 管理 DNS 记录
  local DNS_PAYLOAD="{
    \"name\": \"${ARGO_DOMAIN}\",
    \"type\": \"CNAME\",
    \"content\": \"${TUNNEL_ID}.cfargotunnel.com\",
    \"proxied\": true,
    \"settings\": {
      \"flatten_cname\": false
    }
  }"

  local DNS_LIST=$(wget --no-check-certificate -qO- --content-on-error \
    --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    --header="Content-Type: application/json" \
    "https://api.cloudflare.com/client/v4/zones/${ZONE_ID}/dns_records?type=CNAME&name=${ARGO_DOMAIN}")

  api_error "$DNS_LIST" || return $?

  # 如果已存在需要的 DNS 记录，就跳过
  if [[ "$DNS_LIST" =~ \"id\":\"([^\"]+)\".*\"$ARGO_DOMAIN\".*\"content\":\"([^\"]+)\" ]]; then
    local EXISTING_DNS_ID="${BASH_REMATCH[1]}" EXISTED_DNS_CONTENT="${BASH_REMATCH[2]}"

    # DNS 记录与隧道 ID 不匹配的话，覆盖原来的 CNAME 记录
    if ! grep -qw "$EXISTING_TUNNEL_ID" <<< "${EXISTED_DNS_CONTENT%%.*}"; then
      local DNS_RESPONSE=$(wget --no-check-certificate -qO- --content-on-error \
        --method=PATCH \
        --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        --header="Content-Type: application/json" \
        --body-data="$DNS_PAYLOAD" \
        "https://api.cloudflare.com/client/v4/zones/${ZONE_ID}/dns_records/${EXISTING_DNS_ID}")

      api_error "$DNS_RESPONSE" || return $?
    fi
  else
    # 未找到现有 DNS 记录，使用 POST 创建
    local DNS_RESPONSE=$(wget --no-check-certificate -qO- --content-on-error \
      --method=POST \
      --header="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
      --header="Content-Type: application/json" \
      --body-data="$DNS_PAYLOAD" \
      "https://api.cloudflare.com/client/v4/zones/${ZONE_ID}/dns_records")

    api_error "$DNS_RESPONSE" || return $?
  fi

  # 返回 Argo Tunnel Token 或者 Json
  ARGO_JSON="{\"AccountTag\":\"$ACCOUNT_ID\",\"TunnelSecret\":\"$TUNNEL_SECRET\",\"TunnelID\":\"$TUNNEL_ID\",\"Endpoint\":\"\"}"
  ARGO_TOKEN="$TUNNEL_TOKEN"
}

# 输入 Nginx 服务端口
input_nginx_port() {
  local NUM=$1
  local PORT_ERROR_TIME=6
  # 在脚本端口范围（MIN_PORT-MAX_PORT）内随机生成一个未被系统占用的默认端口（与 clash_api 共用 find_free_port）
  local PORT_NGINX_DEFAULT=$(find_free_port)
  [[ "$IS_FAST_INSTALL" = 'is_fast_install' && -z "$PORT_NGINX" ]] && PORT_NGINX="$PORT_NGINX_DEFAULT"
  while true; do
    [[ "$PORT_ERROR_TIME" > 1 && "$PORT_ERROR_TIME" < 6 ]] && unset IN_USED PORT_NGINX
    (( PORT_ERROR_TIME-- )) || true
    if [ "$PORT_ERROR_TIME" = 0 ]; then
      error "\n $(text 3) \n"
    else
      [ -z "$PORT_NGINX" ] && reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 79) " PORT_NGINX
    fi
    PORT_NGINX=${PORT_NGINX:-"$PORT_NGINX_DEFAULT"}
    if [[ "$PORT_NGINX" =~ ^[1-9][0-9]{1,4}$ && "$PORT_NGINX" -ge "$MIN_PORT" && "$PORT_NGINX" -le "$MAX_PORT" ]]; then
      is_port_in_use "$PORT_NGINX" && warning "\n $(text 44) \n" || break
    fi
  done
}

# 输入 hysteria2 跳跃端口
input_hopping_port() {
  local HOPPING_ERROR_TIME=6

  # 参数 / 快速安装模式：不交互。未指定端口跳跃时默认禁用。
  if [[ "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' || "$IS_FAST_INSTALL" = 'is_fast_install' ]]; then
    HY2_PORT_HOPPING_RANGE=$(sed 's/[-－—：]/:/g' <<< "$HY2_PORT_HOPPING_RANGE" | tr -cd '0-9:')
    if [[ "$HY2_PORT_HOPPING_RANGE" =~ ^[0-9]{4,5}:[0-9]{4,5}$ ]]; then
      PORT_HOPPING_START=${HY2_PORT_HOPPING_RANGE%:*}
      PORT_HOPPING_END=${HY2_PORT_HOPPING_RANGE#*:}
      if [[ "$PORT_HOPPING_START" -lt "$PORT_HOPPING_END" && "$PORT_HOPPING_START" -ge "$MIN_HOPPING_PORT" && "$PORT_HOPPING_END" -le "$MAX_HOPPING_PORT" ]]; then
        IS_HOPPING=is_hopping
      else
        unset HY2_PORT_HOPPING_RANGE PORT_HOPPING_START PORT_HOPPING_END
        IS_HOPPING=no_hopping
      fi
    else
      unset HY2_PORT_HOPPING_RANGE PORT_HOPPING_START PORT_HOPPING_END
      IS_HOPPING=no_hopping
    fi
    return
  fi

  until [ -n "$IS_HOPPING" ]; do
    if [ -z "$HY2_PORT_HOPPING_RANGE" ]; then
      (( HOPPING_ERROR_TIME-- )) || true
      case "$HOPPING_ERROR_TIME" in
        0 )
          error "\n $(text 3) \n"
          ;;
        5 )
          hint "\n $(text 97) \n" && reading " ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 98) " HY2_PORT_HOPPING_RANGE
          ;;
        * )
          reading " ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 98) " HY2_PORT_HOPPING_RANGE
      esac
    fi

    # 预处理：全角冒号/破折号统一换半角，过滤非法字符
    HY2_PORT_HOPPING_RANGE=$(sed 's/[-－—：]/:/g' <<< "$HY2_PORT_HOPPING_RANGE" | tr -cd '0-9:')

    if [[ "$HY2_PORT_HOPPING_RANGE" =~ ^[0-9]{4,5}:[0-9]{4,5}$ ]]; then
      PORT_HOPPING_START=${HY2_PORT_HOPPING_RANGE%:*}
      PORT_HOPPING_END=${HY2_PORT_HOPPING_RANGE#*:}
      if [[ "$PORT_HOPPING_START" -lt "$PORT_HOPPING_END" && \
            "$PORT_HOPPING_START" -ge "$MIN_HOPPING_PORT" && \
            "$PORT_HOPPING_END" -le "$MAX_HOPPING_PORT" ]]; then
        IS_HOPPING=is_hopping
      else
        warning "\n $(text 114) " && unset HY2_PORT_HOPPING_RANGE
      fi
    elif [[ -z "$HY2_PORT_HOPPING_RANGE" || "${HY2_PORT_HOPPING_RANGE,,}" =~ ^(n|no)$ ]]; then
      IS_HOPPING=no_hopping
    else
      warning "\n $(text 36) " && unset HY2_PORT_HOPPING_RANGE
    fi
  done
}


# 输入 Hysteria2 Realm 选项
input_hy2_realm() {
  HY2_REALM_ID="${HY2_REALM_ID:-${UUID[12]:-${UUID_CONFIRM}}}"

  # 参数 / 快速安装模式：不交互，尊重 --HY2_REALM 和 --HY2_WARP
  # --HY2_WARP=true 隐含启用 Realm，否则 route 规则没有意义。
  if [[ "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' || "$IS_FAST_INSTALL" = 'is_fast_install' ]]; then
    if [ "$IS_HY2_WARP" = 'is_hy2_warp' ]; then
      IS_HY2_REALM=is_hy2_realm
    fi
    if [ "$IS_HY2_REALM" = 'is_hy2_realm' ]; then
      HY2_REALM_ID="${HY2_REALM_ID:-${UUID_CONFIRM}}"
    else
      unset IS_HY2_REALM IS_HY2_WARP HY2_REALM_ID
    fi
    return
  fi

  unset IS_HY2_REALM IS_HY2_WARP
  local CHOOSE_REALM
  reading "\n $(text 147) " CHOOSE_REALM
  if [[ "${CHOOSE_REALM,,}" =~ ^(y|yes)$ ]]; then
    IS_HY2_REALM=is_hy2_realm
    HY2_REALM_ID="${HY2_REALM_ID:-${UUID_CONFIRM}}"
    input_hy2_warp
  fi
}

# 输入 Hysteria2 Realm 的 WARP 辅助打洞选项
input_hy2_warp() {
  local CHOOSE_WARP
  reading "\n $(text 148) " CHOOSE_WARP
  [[ "${CHOOSE_WARP,,}" =~ ^(y|yes)$ ]] && IS_HY2_WARP=is_hy2_warp || unset IS_HY2_WARP
}

# jq 入口，优先使用脚本自带 jq
jq_exec() {
  if [ -x "${WORK_DIR}/jq" ]; then
    "${WORK_DIR}/jq" "$@"
  elif [ -x "${TEMP_DIR}/jq" ]; then
    "${TEMP_DIR}/jq" "$@"
  else
    jq "$@"
  fi
}

# 更新 Hysteria2 服务端 Realm 模块
set_hy2_realm_config() {
  local ACTION=$1
  local HY2_CONF
  HY2_CONF=$(ls ${WORK_DIR}/conf/*_${NODE_TAG[1]}_inbounds.json 2>/dev/null | sed -n '1p') || true
  [ -z "$HY2_CONF" ] && return
  local TMP_FILE="${HY2_CONF}.tmp"
  HY2_REALM_ID="${HY2_REALM_ID:-${UUID[12]:-${UUID_CONFIRM}}}"

  if [ "$ACTION" = 'enable' ]; then
    jq_exec --arg rid "$HY2_REALM_ID" '.inbounds |= map(if .type == "hysteria2" then .realm = {"server_url":"https://realm.hy2.io","token":"public","realm_id":$rid,"stun_servers":["turn.cloudflare.com:3478","stun.nextcloud.com:3478","stun.sip.us:3478","global.stun.twilio.com:3478"]} else . end)' "$HY2_CONF" > "$TMP_FILE" && mv "$TMP_FILE" "$HY2_CONF"
    IS_HY2_REALM=is_hy2_realm
  else
    jq_exec '.inbounds |= map(if .type == "hysteria2" then del(.realm) else . end)' "$HY2_CONF" > "$TMP_FILE" && mv "$TMP_FILE" "$HY2_CONF"
    unset IS_HY2_REALM IS_HY2_WARP HY2_REALM_ID
  fi
}

# Hysteria2 Realm 的 WARP 辅助路由：添加或删除 inbound -> warp-ep
sync_hy2_warp_route() {
  local ACTION=$1
  local ROUTE_FILE="${WORK_DIR}/conf/03_route.json"
  [ ! -s "$ROUTE_FILE" ] && return
  local HY2_TAG="${NODE_NAME[12]} ${NODE_TAG[1]}"
  [ -z "${NODE_NAME[12]}" ] && HY2_TAG=$(awk -F'"' '/"tag"[[:space:]]*:[[:space:]]*".*hysteria2"/{print $4; exit}' ${WORK_DIR}/conf/*_${NODE_TAG[1]}_inbounds.json 2>/dev/null)
  [ -z "$HY2_TAG" ] && return
  local TMP_FILE="${ROUTE_FILE}.tmp"

  if [ "$ACTION" = 'enable' ]; then
    jq_exec --arg tag "$HY2_TAG" '
      .route.rules |= (
        map(select(.inbound != [$tag] or .outbound != "warp-ep")) as $rules |
        ($rules | map(.action == "resolve" and (.rule_set // []) == ["geosite-openai"]) | index(true)) as $idx |
        if $idx == null then
          $rules + [{"inbound":[$tag],"action":"route","outbound":"warp-ep"}]
        else
          $rules[0:$idx+1] + [{"inbound":[$tag],"action":"route","outbound":"warp-ep"}] + $rules[$idx+1:]
        end
      )' "$ROUTE_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$ROUTE_FILE"
    IS_HY2_WARP=is_hy2_warp
  else
    jq_exec --arg tag "$HY2_TAG" '.route.rules |= map(select(.inbound != [$tag] or .outbound != "warp-ep"))' "$ROUTE_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$ROUTE_FILE"
    unset IS_HY2_WARP
  fi
}

# ===================== 自定义路由规则 =====================

# 统计自定义路由规则数量（按数组里的单项统计，不按整条 route rule 统计）
custom_route_count() {
  local CUSTOM_FILE="${WORK_DIR}/conf/08_custom_route.json"
  if [ -s "$CUSTOM_FILE" ]; then
    jq_exec '[.route.rules[]? | ((.domain_suffix // []) | length) + ((.rule_set // []) | length)] | add // 0' "$CUSTOM_FILE" 2>/dev/null || echo 0
  else
    echo 0
  fi
}

# 将 warp-ep 的 domain_suffix / rule_set 合并到同一条 route rule，保持 08_custom_route.json 更简洁
custom_route_compact_rules() {
  local CUSTOM_FILE="${WORK_DIR}/conf/08_custom_route.json"
  local TMP_FILE="${CUSTOM_FILE}.tmp"
  [ ! -s "$CUSTOM_FILE" ] && return

  jq_exec '
    (.route.rules // []) as $rules |
    ($rules | map(select((.outbound // "warp-ep") == "warp-ep") | .domain_suffix // []) | add // [] | reduce .[] as $x ([]; if index($x) then . else . + [$x] end)) as $domains |
    ($rules | map(select((.outbound // "warp-ep") == "warp-ep") | .rule_set // []) | add // [] | reduce .[] as $x ([]; if index($x) then . else . + [$x] end)) as $sets |
    ($rules | map(select((.outbound // "warp-ep") != "warp-ep"))) as $others |
    .route.rules = (
      $others +
      (if (($domains | length) + ($sets | length)) > 0 then
        [((if ($sets | length) > 0 then {rule_set:$sets} else {} end)
          + (if ($domains | length) > 0 then {domain_suffix:$domains} else {} end)
          + {action:"route", outbound:"warp-ep"})]
      else [] end)
    )
  ' "$CUSTOM_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CUSTOM_FILE"
}

# 通过 GitHub API 校验 rule_set 是否存在，返回下载 URL
# 参数: $1 = rule_set 名称（不含 .srs）
# 输出: 下载 URL 或空字符串
check_rule_set_exists() {
  local NAME="$1"
  local SRS_NAME="${NAME}.srs"
  local CACHE_DIR="${TEMP_DIR}/ruleset_cache"
  mkdir -p "$CACHE_DIR"

  # SagerNet 源
  local SAGERNET_CACHE="${CACHE_DIR}/sagernet_tree.json"
  if [ ! -s "$SAGERNET_CACHE" ]; then
    curl -sL --connect-timeout 5 --max-time 15 "https://api.github.com/repos/SagerNet/sing-geosite/git/trees/rule-set?recursive=1" > "$SAGERNET_CACHE" 2>/dev/null || true
  fi

  if [ -s "$SAGERNET_CACHE" ] && jq_exec -e ".tree[]? | select(.path == \"${SRS_NAME}\")" "$SAGERNET_CACHE" >/dev/null 2>&1; then
    echo "https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/${SRS_NAME}"
    return 0
  fi

  # MetaCubeX 源
  local METACUBEX_CACHE="${CACHE_DIR}/metacubex_tree.json"
  if [ ! -s "$METACUBEX_CACHE" ]; then
    curl -sL --connect-timeout 5 --max-time 15 "https://api.github.com/repos/MetaCubeX/meta-rules-dat/git/trees/sing?recursive=1" > "$METACUBEX_CACHE" 2>/dev/null || true
  fi

  if [ -s "$METACUBEX_CACHE" ]; then
    local MATCH_PATH
    MATCH_PATH=$(jq_exec -r "[.tree[]? | select(.path | endswith(\"/${SRS_NAME}\") or . == \"${SRS_NAME}\") | .path] | first // empty" "$METACUBEX_CACHE" 2>/dev/null)
    if [ -n "$MATCH_PATH" ]; then
      echo "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/sing/${MATCH_PATH}"
      return 0
    fi
  fi

  # 两处 API 都没数据（可能是 rate limit 或网络问题）
  if [ ! -s "$SAGERNET_CACHE" ] && [ ! -s "$METACUBEX_CACHE" ]; then
    # API 不可用，降级使用默认 URL
    warning " $(text 14) "
    echo "https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/${SRS_NAME}"
    return 0
  fi

  # 确实在两处都没找到
  return 1
}

# 添加自定义路由规则
custom_route_add() {
  local CUSTOM_FILE="${WORK_DIR}/conf/08_custom_route.json"

  # 选择规则类型
  hint "\n $(text 152) "
  reading " $(text 24) " RULE_TYPE_CHOICE
  case "$RULE_TYPE_CHOICE" in
    1 ) local RULE_TYPE="domain_suffix" ;;
    2 ) local RULE_TYPE="rule_set" ;;
    * ) info " $(text 135) " && return ;;
  esac

  local VALIDATED_VALUES=()
  local RULE_SET_URLS=()

  if [ "$RULE_TYPE" = "domain_suffix" ]; then
    reading " $(text 153) " DOMAIN_INPUT
    [ -z "$DOMAIN_INPUT" ] && info " $(text 135) " && return

    local DOMAINS=()
    custom_route_csv_to_array "$DOMAIN_INPUT" DOMAINS
    local DOMAIN
    for DOMAIN in "${DOMAINS[@]}"; do
      DOMAIN=$(sed 's/。/./g' <<< "${DOMAIN,,}")
      if [[ "$DOMAIN" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?\.[a-z]{2,}$ ]]; then
        VALIDATED_VALUES+=("$DOMAIN")
      else
        warning " $(text 149) "
      fi
    done
    [ "${#VALIDATED_VALUES[@]}" -eq 0 ] && warning " $(text 135) " && return

  elif [ "$RULE_TYPE" = "rule_set" ]; then
    # 输入规则集名称
    reading " $(text 154) " RULESET_INPUT
    [ -z "$RULESET_INPUT" ] && info " $(text 135) " && return

    local RULESETS=()
    custom_route_csv_to_array "$RULESET_INPUT" RULESETS

    local RULE_NAME RETRY URL
    for RULE_NAME in "${RULESETS[@]}"; do
      RULE_NAME="${RULE_NAME,,}"
      RULE_NAME=$(sed -E 's#^.*/##; s/\.srs$//I' <<< "$RULE_NAME")
      [[ -n "$RULE_NAME" && ! "$RULE_NAME" =~ ^geo(site|ip)- ]] && RULE_NAME="geosite-${RULE_NAME}"
      [ -z "$RULE_NAME" ] && continue

      RETRY=3
      URL=""
      while [ $RETRY -gt 0 ]; do
        URL=$(check_rule_set_exists "$RULE_NAME")
        if [ -n "$URL" ]; then
          VALIDATED_VALUES+=("$RULE_NAME")
          RULE_SET_URLS+=("$URL")
          break
        else
          ((RETRY--))
          if [ $RETRY -gt 0 ]; then
            warning " $(text 156) "
            reading " " RULE_NAME
            RULE_NAME="${RULE_NAME,,}"
            RULE_NAME=$(sed -E 's#^.*/##; s/\.srs$//I' <<< "$RULE_NAME")
            [[ -n "$RULE_NAME" && ! "$RULE_NAME" =~ ^geo(site|ip)- ]] && RULE_NAME="geosite-${RULE_NAME}"
          else
            warning " $(text 156) "
          fi
        fi
      done
    done
    [ "${#VALIDATED_VALUES[@]}" -eq 0 ] && warning " $(text 135) " && return
  fi

  # 自定义路由固定使用 warp-ep 出站
  local OUTBOUND="warp-ep"
  hint " $(text 155) "

  # 初始化 JSON 文件（如果不存在）
  if [ ! -s "$CUSTOM_FILE" ]; then
    echo '{"route":{"rule_set":[],"rules":[]}}' | jq_exec '.' > "$CUSTOM_FILE"
  fi

  local TMP_FILE="${CUSTOM_FILE}.tmp"

  if [ "$RULE_TYPE" = "domain_suffix" ]; then
    # 构建 domain_suffix 数组 JSON，先对输入本身去重
    local DOMAINS_JSON
    DOMAINS_JSON=$(printf '%s\n' "${VALIDATED_VALUES[@]}" | jq_exec -R . | jq_exec -s 'reduce .[] as $x ([]; if index($x) then . else . + [$x] end)')

    # 合并到同一条 warp-ep route rule；rule_set 和 domain_suffix 共用一条规则
    jq_exec --argjson domains "$DOMAINS_JSON" --arg out "$OUTBOUND" '
      .route.rules = (.route.rules // []) |
      (.route.rules | map(select((.outbound // $out) == $out) | .domain_suffix // []) | add // []) as $old_domains |
      (.route.rules | map(select((.outbound // $out) == $out) | .rule_set // []) | add // []) as $old_sets |
      (.route.rules | map(select((.outbound // $out) != $out))) as $others |
      (($old_domains + $domains) | reduce .[] as $x ([]; if index($x) then . else . + [$x] end)) as $new_domains |
      ($old_sets | reduce .[] as $x ([]; if index($x) then . else . + [$x] end)) as $new_sets |
      .route.rules = (
        $others +
        (if (($new_domains | length) + ($new_sets | length)) > 0 then
          [((if ($new_sets | length) > 0 then {rule_set:$new_sets} else {} end)
            + (if ($new_domains | length) > 0 then {domain_suffix:$new_domains} else {} end)
            + {action:"route", outbound:$out})]
        else [] end)
      )
    ' "$CUSTOM_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CUSTOM_FILE"

  elif [ "$RULE_TYPE" = "rule_set" ]; then
    # 添加 rule_set 定义到 route.rule_set（去重）
    for i in "${!VALIDATED_VALUES[@]}"; do
      local RS_NAME="${VALIDATED_VALUES[$i]}"
      local RS_URL="${RULE_SET_URLS[$i]}"

      jq_exec --arg tag "$RS_NAME" --arg url "$RS_URL" '
        .route.rule_set = (.route.rule_set // []) |
        .route.rule_set |= (
          if any(.[]; .tag == $tag) then .
          else . + [{"tag": $tag, "type": "remote", "format": "binary", "url": $url}]
          end
        )
      ' "$CUSTOM_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CUSTOM_FILE"
    done

    # 构建 rule_set 名称数组，先对输入本身去重
    local RS_NAMES_JSON
    RS_NAMES_JSON=$(printf '%s\n' "${VALIDATED_VALUES[@]}" | jq_exec -R . | jq_exec -s 'reduce .[] as $x ([]; if index($x) then . else . + [$x] end)')

    # 合并到同一条 warp-ep route rule；rule_set 和 domain_suffix 共用一条规则
    jq_exec --argjson names "$RS_NAMES_JSON" --arg out "$OUTBOUND" '
      .route.rules = (.route.rules // []) |
      (.route.rules | map(select((.outbound // $out) == $out) | .domain_suffix // []) | add // []) as $old_domains |
      (.route.rules | map(select((.outbound // $out) == $out) | .rule_set // []) | add // []) as $old_sets |
      (.route.rules | map(select((.outbound // $out) != $out))) as $others |
      ($old_domains | reduce .[] as $x ([]; if index($x) then . else . + [$x] end)) as $new_domains |
      (($old_sets + $names) | reduce .[] as $x ([]; if index($x) then . else . + [$x] end)) as $new_sets |
      .route.rules = (
        $others +
        (if (($new_domains | length) + ($new_sets | length)) > 0 then
          [((if ($new_sets | length) > 0 then {rule_set:$new_sets} else {} end)
            + (if ($new_domains | length) > 0 then {domain_suffix:$new_domains} else {} end)
            + {action:"route", outbound:$out})]
        else [] end)
      )
    ' "$CUSTOM_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CUSTOM_FILE"
  fi

  custom_route_compact_rules

  info " $(text 157) "
  cmd_systemctl reload sing-box
  sleep 2
  cmd_systemctl status sing-box &>/dev/null && \
    info "\n Sing-box $(text 28) $(text 37) \n" || \
    warning "\n Sing-box $(text 27) $(text 38) \n"
}

# 将逗号分隔输入转为数组：支持半角/全角逗号、顿号、分号、竖线；不使用 IFS
custom_route_csv_to_array() {
  local INPUT_CSV="$1"
  local -n OUT_ARRAY="$2"
  OUT_ARRAY=()

  mapfile -t OUT_ARRAY < <(
    printf '%s\n' "$INPUT_CSV" |
      sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/\^\[\[[0-9;?]*[A-Za-z]//g; s/[，、；;|]/,/g; s/[[:space:]]//g; s/,/\n/g; /^$/d'
  )
}

# 输出展开后的自定义路由项，每个 domain_suffix / rule_set 数组元素单独一行
custom_route_items_json() {
  local CUSTOM_FILE="${WORK_DIR}/conf/08_custom_route.json"
  jq_exec -c '
    [.route.rules[]?] as $rules |
    reduce range(0; ($rules | length)) as $i ([];
      ($rules[$i]) as $r |
      .
      + [($r.rule_set[]? | {rule_index:$i,type:"rule_set",match:.,outbound:($r.outbound // "warp-ep")})]
      + [($r.domain_suffix[]? | {rule_index:$i,type:"domain_suffix",match:.,outbound:($r.outbound // "warp-ep")})]
      + (if (($r.rule_set? == null) and ($r.domain_suffix? == null)) then [{rule_index:$i,type:"unknown",match:"N/A",outbound:($r.outbound // "warp-ep")}] else [] end)
    ) | .[]
  ' "$CUSTOM_FILE" 2>/dev/null
}

# 查看自定义路由规则
custom_route_view() {
  local CUSTOM_FILE="${WORK_DIR}/conf/08_custom_route.json"

  if [ ! -s "$CUSTOM_FILE" ]; then
    hint " $(text 158) "
    return 1
  fi

  local ROUTE_ITEMS=()
  mapfile -t ROUTE_ITEMS < <(custom_route_items_json)

  if [ "${#ROUTE_ITEMS[@]}" -eq 0 ]; then
    hint " $(text 158) "
    return 1
  fi

  hint "\n $(text 45) \n"
  printf "  %-4s %-16s %s\n" "#" "Type" "Match"
  printf "  %-4s %-16s %s\n" "---" "---------------" "---------------------------------------"

  local IDX=0
  local ITEM TYPE MATCH
  for ITEM in "${ROUTE_ITEMS[@]}"; do
    ((IDX++)) || true
    TYPE=$(jq_exec -r '.type' <<< "$ITEM")
    MATCH=$(jq_exec -r '.match' <<< "$ITEM")
    printf "  %-4s %-16s %s\n" "$IDX" "$TYPE" "$MATCH"
  done

  echo ""
  return 0
}

# 删除自定义路由规则：按展开后的单项编号删除，支持删除数组里的某个元素
custom_route_delete() {
  local CUSTOM_FILE="${WORK_DIR}/conf/08_custom_route.json"

  custom_route_view || return

  local ROUTE_ITEMS=()
  mapfile -t ROUTE_ITEMS < <(custom_route_items_json)
  [ "${#ROUTE_ITEMS[@]}" -eq 0 ] && info " $(text 135) " && return

  reading " $(text 159) " DELETE_INPUT
  [ -z "$DELETE_INPUT" ] && info " $(text 135) " && return

  local DELETE_NUMS=()
  custom_route_csv_to_array "$DELETE_INPUT" DELETE_NUMS

  local DELETE_ITEM_LINES=()
  local NUM
  for NUM in "${DELETE_NUMS[@]}"; do
    NUM=$(sed 's/[^0-9]//g' <<< "$NUM")
    if [[ "$NUM" =~ ^[0-9]+$ ]] && [ "$NUM" -ge 1 ] && [ "$NUM" -le "${#ROUTE_ITEMS[@]}" ]; then
      DELETE_ITEM_LINES+=("${ROUTE_ITEMS[$((NUM - 1))]}")
    fi
  done

  [ "${#DELETE_ITEM_LINES[@]}" -eq 0 ] && info " $(text 135) " && return

  local DELETE_ITEMS_JSON TMP_FILE
  DELETE_ITEMS_JSON=$(printf '%s\n' "${DELETE_ITEM_LINES[@]}" | jq_exec -s 'unique_by(.rule_index, .type, .match)')
  TMP_FILE="${CUSTOM_FILE}.tmp"

  # 只删除被选中的数组元素；数组清空后才删除整条 route rule
  jq_exec --argjson del "$DELETE_ITEMS_JSON" '
    .route.rules |= (
      [.[]?] as $rules |
      reduce range(0; ($rules | length)) as $idx ([];
        ($rules[$idx]) as $rule |
        ($del | map(select(.rule_index == $idx and .type == "domain_suffix") | .match)) as $remove_domains |
        ($del | map(select(.rule_index == $idx and .type == "rule_set") | .match)) as $remove_sets |
        ($rule
          | if .domain_suffix? != null then .domain_suffix = ([.domain_suffix[]? as $v | select(($remove_domains | index($v)) | not) | $v]) else . end
          | if .rule_set? != null then .rule_set = ([.rule_set[]? as $v | select(($remove_sets | index($v)) | not) | $v]) else . end
          | if ((.domain_suffix // []) | length) == 0 then del(.domain_suffix) else . end
          | if ((.rule_set // []) | length) == 0 then del(.rule_set) else . end
        ) as $new_rule |
        if (($new_rule.domain_suffix? != null) or ($new_rule.rule_set? != null)) then
          . + [$new_rule]
        elif ($del | any(.rule_index == $idx and .type == "unknown")) then
          .
        else
          . + [$new_rule]
        end
      )
    )
  ' "$CUSTOM_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CUSTOM_FILE"

  custom_route_compact_rules

  # 清理孤立的 rule_set 定义：只保留仍被 rules 引用的 rule_set
  jq_exec '
    (.route.rules | [.[]? | .rule_set // [] | .[]] | unique) as $used |
    .route.rule_set |= [.[]? | select(.tag as $t | $used | index($t) | not | not)]
  ' "$CUSTOM_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CUSTOM_FILE"

  # 如果没有任何规则了，删除文件
  local REMAINING
  REMAINING=$(jq_exec '.route.rules | length' "$CUSTOM_FILE" 2>/dev/null)
  if [ "${REMAINING:-0}" -eq 0 ]; then
    rm -f "$CUSTOM_FILE"
  fi

  info " $(text 160) "
  cmd_systemctl reload sing-box
  sleep 2
  cmd_systemctl status sing-box &>/dev/null && \
    info "\n Sing-box $(text 28) $(text 37) \n" || \
    warning "\n Sing-box $(text 27) $(text 38) \n"
}

# 自定义路由规则子菜单
custom_route_menu() {
  while true; do
    CUSTOM_ROUTE_COUNT=$(custom_route_count)
    hint "\n $(text 150) \n"
    hint " $(text 151) "
    hint ""
    reading " $(text 24) " CUSTOM_ROUTE_CHOICE

    case "$CUSTOM_ROUTE_CHOICE" in
      1 ) custom_route_add ;;
      2 ) custom_route_view ;;
      3 ) custom_route_delete ;;
      0 ) return ;;
      * ) info " $(text 135) " && return ;;
    esac
  done
}

# ===================== 自定义路由规则 END =====================
# ===================== 更换 WARP 账户 START =====================

# 更换 WARP 账户：二级菜单（重新注册 / 手动输入）
change_warp_account() {
  local WARP_ACCOUNT_CHOICE
  while true; do
    hint "\n $(text 175) \n"
    reading " $(text 24) " WARP_ACCOUNT_CHOICE

    case "$WARP_ACCOUNT_CHOICE" in
      1 ) change_warp_account_register ;;
      2 ) change_warp_account_manual ;;
      0 ) return ;;
      * ) info " $(text 135) " ;;
    esac
  done
}

# 方式1：重新注册免费账户
change_warp_account_register() {
  local WARP_ACCOUNT PRIVATE_KEY ADDRESS6 R1 R2 R3
  WARP_ACCOUNT=$(wget -qO- --tries=10 --waitretry=1 --timeout=2 "https://warp.cloudflare.nyc.mn/?run=register")

  if ! grep -q '"id"' <<< "$WARP_ACCOUNT"; then
    warning "\n $(text 176) \n"
    return
  fi

  PRIVATE_KEY=$(awk -F'"' '/"private_key"/{print $4}' <<< "$WARP_ACCOUNT")
  ADDRESS6=$(awk -F'"' '/"v6":/ && $4 !~ /^\[/ {print $4}' <<< "$WARP_ACCOUNT")
  R1=$(awk '/"reserved":/ {getline; gsub(/[^0-9]/, ""); print}' <<< "$WARP_ACCOUNT")
  R2=$(awk '/"reserved":/ {getline; getline; gsub(/[^0-9]/, ""); print}' <<< "$WARP_ACCOUNT")
  R3=$(awk '/"reserved":/ {getline; getline; getline; gsub(/[^0-9]/, ""); print}' <<< "$WARP_ACCOUNT")

  # 兜底：接口返回格式异常导致提取为空时，按注册失败处理，保留原账户
  if [ -z "$PRIVATE_KEY" ] || [ -z "$ADDRESS6" ] || [ -z "$R1" ] || [ -z "$R2" ] || [ -z "$R3" ]; then
    warning "\n $(text 176) \n"
    return
  fi

  change_warp_account_apply "$ADDRESS6" "$PRIVATE_KEY" "$R1" "$R2" "$R3"
}

# 方式2：手动输入账户信息（IPv6 / Private Key / Reserved）
change_warp_account_manual() {
  local ADDRESS6 PRIVATE_KEY RESERVED_INPUT R1 R2 R3 RESERVED_ERROR_TIME=5

  # 第 1 步：IPv6 地址（校验含冒号）
  while true; do
    reading "\n $(text 177) " ADDRESS6
    [[ "$ADDRESS6" =~ : ]] && break
    warning " $(text 133) "
  done

  # 第 2 步：Private Key（43 位 base64 字符 + 结尾 =）
  while true; do
    reading " $(text 178) " PRIVATE_KEY
    [[ "$PRIVATE_KEY" =~ ^[A-Za-z0-9+/_-]{43}=$ ]] && break
    warning " $(text 184) "
  done

  # 第 3 步：Reserved（先读取一次，再进入校验循环；捕获组提取 3 组连续数字，错误计数复用 UUID_ERROR_TIME 风格）
  reading " $(text 179) " RESERVED_INPUT
  until [[ "$RESERVED_INPUT" =~ ([0-9]+)[^0-9]*([0-9]+)[^0-9]*([0-9]+) ]] || [ "$RESERVED_ERROR_TIME" = 0 ]; do
    (( RESERVED_ERROR_TIME-- )) || true
    [ "$RESERVED_ERROR_TIME" = 0 ] && { warning "\n $(text 180) \n"; return; }
    warning " $(text 180) "
    reading " $(text 179) " RESERVED_INPUT
  done
  R1="${BASH_REMATCH[1]}"; R2="${BASH_REMATCH[2]}"; R3="${BASH_REMATCH[3]}"

  change_warp_account_apply "$ADDRESS6" "$PRIVATE_KEY" "$R1" "$R2" "$R3"
}

# 替换 02_endpoints.json + sing-box check + SIGHUP 热更 + 结果提示
change_warp_account_apply() {
  local ADDRESS6="$1" PRIVATE_KEY="$2" R1="$3" R2="$4" R3="$5"
  local WARP_ENDPOINT_FILE="${WORK_DIR}/conf/02_endpoints.json"
  local SB_PID_BEFORE SB_PID_AFTER

  [ -s "$WARP_ENDPOINT_FILE" ] || return 1

  cp "$WARP_ENDPOINT_FILE" "$WARP_ENDPOINT_FILE.bak"

  sed -i "s|\"private_key\":[ ]*\".*\"|\"private_key\":\"${PRIVATE_KEY}\"|" "$WARP_ENDPOINT_FILE"
  sed -i -E "s|\"([0-9a-fA-F:]+)/128\"|\"${ADDRESS6}/128\"|" "$WARP_ENDPOINT_FILE"
  # reserved 为多行数组，sed 单行正则无法覆盖，用 jq 原子更新（失败不落盘）
  jq_exec --argjson res "[${R1},${R2},${R3}]" \
    '(.endpoints[] | select(.tag == "warp-ep") | .peers[].reserved) = $res' \
    "$WARP_ENDPOINT_FILE" > "${WARP_ENDPOINT_FILE}.tmp" 2>/dev/null && mv "${WARP_ENDPOINT_FILE}.tmp" "$WARP_ENDPOINT_FILE"

  hint "\n $(text 181) \n"

  if ${WORK_DIR}/sing-box check -C ${WORK_DIR}/conf >/dev/null 2>&1; then
    # 热更（SIGHUP，PID 不变）；记录热更前后 PID 判断服务是否存活
    if [ "$SYSTEM" = 'Alpine' ]; then
      SB_PID_BEFORE=$(cat /var/run/sing-box.pid 2>/dev/null)
    else
      SB_PID_BEFORE=$(systemctl show -p MainPID sing-box 2>/dev/null | awk -F= '{print $2}')
    fi
    cmd_systemctl reload sing-box >/dev/null 2>&1
    sleep 1
    if [ "$SYSTEM" = 'Alpine' ]; then
      SB_PID_AFTER=$(cat /var/run/sing-box.pid 2>/dev/null)
    else
      SB_PID_AFTER=$(systemctl show -p MainPID sing-box 2>/dev/null | awk -F= '{print $2}')
    fi
    if [ -n "$SB_PID_AFTER" ] && [ "$SB_PID_AFTER" != '0' ]; then
      rm -f "$WARP_ENDPOINT_FILE.bak"
      info "\n $(text 182) $(text 37) \n"
      info " $(text 185) "
      exit 0
    else
      mv -f "$WARP_ENDPOINT_FILE.bak" "$WARP_ENDPOINT_FILE"
      warning "\n $(text 182) $(text 38) \n"
    fi
  else
    mv -f "$WARP_ENDPOINT_FILE.bak" "$WARP_ENDPOINT_FILE"
    warning "\n $(text 182) $(text 38) \n"
  fi
}

# ===================== 更换 WARP 账户 END =====================


# 输入 Reality 密钥
input_reality_key() {
  [[ "$NONINTERACTIVE_INSTALL" != 'noninteractive_install' && "$IS_FAST_INSTALL" != 'is_fast_install' ]] && [ -z "$REALITY_PRIVATE" ] && reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 70) " REALITY_PRIVATE
  [ -z "$REALITY_PRIVATE" ] && unset REALITY_PRIVATE && return

  local PRIVATEKEY_ERROR_TIME=5
  until [[ "$REALITY_PRIVATE" =~ ^[A-Za-z0-9_-]{43}$ || -z "$REALITY_PRIVATE" ]]; do
    (( PRIVATEKEY_ERROR_TIME-- )) || true
    [ "$PRIVATEKEY_ERROR_TIME" = 0 ] && unset REALITY_PRIVATE && hint "\n $(text 113) \n" && break
    warning "\n $(text 114) "
    reading "\n $(text 70) " REALITY_PRIVATE
    # 即使 REALITY_PRIVATE 为空值，但 REALITY_PRIVATE 数组数量 ${REALITY_PRIVATE[@]} 为 1，影响后续的处理，所以要置空
    [ -z "$REALITY_PRIVATE" ] && unset REALITY_PRIVATE && break
  done
}

# 输入 Argo 域名和认证信息
input_argo_auth() {
  local IS_CHANGE_ARGO=$1
  [ -n "$IS_CHANGE_ARGO" ] && local EMPTY_ERROR_TIME=5
  local DOMAIN_ERROR_TIME=6

  # 处理可能输入的错误，去掉开头和结尾的空格，去掉最后的 :
  if [ "$IS_CHANGE_ARGO" = 'is_change_argo' ]; then
    until [ -n "$ARGO_DOMAIN" ]; do
      (( EMPTY_ERROR_TIME-- )) || true
      [ "$EMPTY_ERROR_TIME" = 0 ] && error "\n $(text 3) \n"
      reading "\n $(text 88) " ARGO_DOMAIN
      [ -n "$IS_CHANGE_ARGO" ] && ARGO_DOMAIN=$(sed 's/[ ]*//g; s/:[ ]*//' <<< "$ARGO_DOMAIN")
    done
  elif [[ "$NONINTERACTIVE_INSTALL" != 'noninteractive_install' && "$IS_FAST_INSTALL" != 'is_fast_install' ]]; then
    [ -z "$ARGO_DOMAIN" ] && reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 87) " ARGO_DOMAIN
    ARGO_DOMAIN=$(sed 's/[ ]*//g; s/:[ ]*//' <<< "$ARGO_DOMAIN")
  fi

  if [[ ( -z "$ARGO_DOMAIN" || "$ARGO_DOMAIN" =~ trycloudflare\.com$ ) && ( "$IS_CHANGE_ARGO" = 'is_add_protocols' || "$IS_CHANGE_ARGO" = 'is_install' || "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ) ]]; then
    ARGO_RUNS="${WORK_DIR}/cloudflared tunnel --edge-ip-version auto --no-autoupdate --url http://localhost:$PORT_NGINX"
  elif [ -n "${ARGO_DOMAIN}" ]; then
    if [ -z "${ARGO_AUTH}" ]; then
      until [[ "$ARGO_AUTH" =~ TunnelSecret || "$ARGO_AUTH" =~ [A-Z0-9a-z=]{120,250}$ || "${#ARGO_AUTH}" =~ ^[3-6][0-9]$ ]]; do
        [ "$DOMAIN_ERROR_TIME" != 6 ] && warning "\n $(text 86) \n"
      (( DOMAIN_ERROR_TIME-- )) || true
        [ "$DOMAIN_ERROR_TIME" != 0 ] && hint "\n $(text 85) \n " && reading "\n $(text 118) " ARGO_AUTH || error "\n $(text 3) \n"
      done
    fi

    # 根据 ARGO_AUTH 的内容，自行判断是 Json， Token 还是 API 申请
    if [[ "$ARGO_AUTH" =~ TunnelSecret ]]; then
      ARGO_TYPE=is_json_argo
      ARGO_JSON=${ARGO_AUTH//[ ]/}
      [ "$IS_CHANGE_ARGO" = 'is_install' ] && export_argo_json_file $TEMP_DIR || export_argo_json_file ${WORK_DIR}
      ARGO_RUNS="${WORK_DIR}/cloudflared tunnel --edge-ip-version auto --config ${WORK_DIR}/tunnel.yml run"
    elif [[ "${ARGO_AUTH}" =~ [A-Z0-9a-z=]{120,250}$ ]]; then
      ARGO_TYPE=is_token_argo
      ARGO_TOKEN=$(awk '{print $NF}' <<< "$ARGO_AUTH")
      ARGO_RUNS="${WORK_DIR}/cloudflared tunnel --edge-ip-version auto run --token ${ARGO_TOKEN}"
    elif [[ "${#ARGO_AUTH}" =~ ^[3-6][0-9]$ ]]; then
      hint "\n $(text 119) \n "
      create_argo_tunnel "${ARGO_AUTH}" "${ARGO_DOMAIN}" "${PORT_NGINX}"
      if [[ "$ARGO_JSON" =~ TunnelSecret ]]; then
        ARGO_TYPE=is_json_argo
        [ "$IS_CHANGE_ARGO" = 'is_install' ] && export_argo_json_file $TEMP_DIR || export_argo_json_file ${WORK_DIR}
        ARGO_RUNS="${WORK_DIR}/cloudflared tunnel --edge-ip-version auto --config ${WORK_DIR}/tunnel.yml run"
      elif [[ "${#ARGO_TOKEN}" =~ ^[0-9]+$ && "${#ARGO_TOKEN}" -ge 120 && "${#ARGO_TOKEN}" -le 250 ]]; then
        ARGO_TYPE=is_token_argo
        ARGO_RUNS="${WORK_DIR}/cloudflared tunnel --edge-ip-version auto run --token ${ARGO_TOKEN}"
      else
        # 创建隧道失败，回退到使用临时隧道
        hint "\n $(text 117) \n "
        unset ARGO_DOMAIN
        ARGO_RUNS="${WORK_DIR}/cloudflared tunnel --edge-ip-version auto --no-autoupdate --url http://localhost:$PORT_NGINX"
      fi
    fi
  fi
}

# 更换 Argo 隧道类型
change_argo() {
  check_install
  if [ "${STATUS[0]}" =  "$(text 26)" ]; then
    error "\n $(text 39) "
  elif [ "${STATUS[1]}" = "$(text 26)" ]; then
    error "\n $(text 61) "
  fi

  # 根据系统类型检查 Argo 服务配置
  local ARGO_CONFIG=$(grep -E '^(command_args=|ExecStart=)' ${ARGO_DAEMON_FILE})

  case "$ARGO_CONFIG" in
    *--config* )
      ARGO_TYPE='Json'
      ;;
    *--token* )
      ARGO_TYPE='Token'
      ;;
    * )
      ARGO_TYPE='Try'
      cmd_systemctl enable argo && sleep 2 && cmd_systemctl status argo &>/dev/null && fetch_quicktunnel_domain
  esac

  fetch_nodes_value
  hint "\n $(text 90) \n"
  unset ARGO_DOMAIN
  hint " $(text 91) \n" && reading " $(text 24) " CHANGE_TO

  case "$CHANGE_TO" in
    1 )
      cmd_systemctl disable argo
      [ -s ${WORK_DIR}/tunnel.json ] && rm -f ${WORK_DIR}/tunnel.{json,yml}

      # 根据系统类型修改配置文件
      [ "$SYSTEM" = 'Alpine' ] && sed -i "s@^command_args=.*@command_args=\"--edge-ip-version auto --no-autoupdate --url http://localhost:$PORT_NGINX\"@g" ${ARGO_DAEMON_FILE} || sed -i "s@ExecStart=.*@ExecStart=${WORK_DIR}/cloudflared tunnel --edge-ip-version auto --no-autoupdate --url http://localhost:$PORT_NGINX@g" ${ARGO_DAEMON_FILE}
      ;;
    2 )
      [ -s ${WORK_DIR}/tunnel.json ] && rm -f ${WORK_DIR}/tunnel.{json,yml}
      input_argo_auth is_change_argo
      cmd_systemctl disable argo

      if [ -n "$ARGO_TOKEN" ]; then
        [ "$SYSTEM" = 'Alpine' ] && sed -i "s@^command_args=.*@command_args=\"--edge-ip-version auto run --token ${ARGO_TOKEN}\"@g" ${ARGO_DAEMON_FILE} || sed -i "s@ExecStart=.*@ExecStart=${WORK_DIR}/cloudflared tunnel --edge-ip-version auto run --token ${ARGO_TOKEN}@g" ${ARGO_DAEMON_FILE}
      elif [ -n "$ARGO_JSON" ]; then
        [ "$SYSTEM" = 'Alpine' ] && sed -i "s@^command_args=.*@command_args=\"--edge-ip-version auto --config ${WORK_DIR}/tunnel.yml run\"@g" ${ARGO_DAEMON_FILE} || sed -i "s@ExecStart=.*@ExecStart=${WORK_DIR}/cloudflared tunnel --edge-ip-version auto --config ${WORK_DIR}/tunnel.yml run@g" ${ARGO_DAEMON_FILE}
      fi

      # 更新相关配置文件中的域名
      [ -s ${WORK_DIR}/conf/17_${NODE_TAG[6]}_inbounds.json ] && sed -i "s/VMESS_HOST_DOMAIN.*/VMESS_HOST_DOMAIN\": \"$ARGO_DOMAIN\"/" ${WORK_DIR}/conf/17_${NODE_TAG[6]}_inbounds.json
      [ -s ${WORK_DIR}/conf/18_${NODE_TAG[7]}_inbounds.json ] && sed -i "s/\"server_name\":.*/\"server_name\": \"$ARGO_DOMAIN\",/" ${WORK_DIR}/conf/18_${NODE_TAG[7]}_inbounds.json
      ;;
    * )
      exit 0
  esac

  # 启用 Argo 服务
  cmd_systemctl enable argo

  # 更新节点信息和配置
  fetch_nodes_value
  export_nginx_conf_file
  nginx_sync
  export_list
}

check_root() {
  [ "$(id -u)" != 0 ] && error "\n $(text 43) \n"
}

# 判断处理器架构
check_arch() {
  [ "$SYSTEM" = 'Alpine' ] && local IS_MUSL='-musl'

  case "$(uname -m)" in
    aarch64|arm64 )
      SING_BOX_ARCH=arm64${IS_MUSL}; JQ_ARCH=arm64; QRENCODE_ARCH=arm64; ARGO_ARCH=arm64
      ;;
    x86_64|amd64 )
      SING_BOX_ARCH=amd64${IS_MUSL}; JQ_ARCH=amd64; QRENCODE_ARCH=amd64; ARGO_ARCH=amd64
      ;;
    armv7l )
      SING_BOX_ARCH=armv7${IS_MUSL}; JQ_ARCH=armhf; QRENCODE_ARCH=arm; ARGO_ARCH=arm
      ;;
    * )
      error " $(text 25) "
  esac
}

# 检查系统是否已经安装 tcp-brutal
check_brutal() {
  IS_BRUTAL=false && command -v lsmod >/dev/null 2>&1 && lsmod 2>/dev/null | grep -q 'brutal' && IS_BRUTAL=true
  [ "$IS_BRUTAL" = 'false' ] && command -v modprobe >/dev/null 2>&1 && modprobe brutal 2>/dev/null && IS_BRUTAL=true
}

# 不在状态检测阶段直接退出：旧脚本或其他面板安装的 sing-box 要先给用户备份、卸载和重装的机会。
mark_foreign_singbox() {
  FOREIGN_SINGBOX_DETECTED=true
  FOREIGN_SINGBOX_REASON="$1"
  STATUS[0]=$(text 27)
}

# 查安装及运行状态，下标0: sing-box，下标1: argo，下标2: nginx；状态码: 26 未安装， 27 已安装未运行， 28 运行中
check_install() {
  local CHECK_MODE=$1
  local PS_LIST=$(ps -eo pid,args | grep -E "$WORK_DIR.*([s]ing-box|[c]loudflared|[n]ginx)" | sed 's/^[ ]\+//g')

  if [[ "$IS_SUB" = 'is_sub' ]] || has_subscription_artifacts; then
    IS_SUB=is_sub
  else
    IS_SUB=no_sub
  fi
  if ls ${WORK_DIR}/conf/*${NODE_TAG[1]}_inbounds.json >/dev/null 2>&1; then
    check_port_hopping_nat
    [ -n "$PORT_HOPPING_END" ] && IS_HOPPING=is_hopping || IS_HOPPING=no_hopping
  fi

  if [ "$SYSTEM" = 'Alpine' ]; then
    # Alpine 系统使用 OpenRC 检查服务
    if [ -s ${SINGBOX_DAEMON_FILE} ]; then
      local OPENRC_EXECSTART=$(grep '^command=' ${SINGBOX_DAEMON_FILE})
      case "$OPENRC_EXECSTART" in
        *"${WORK_DIR}/sing-box"* )
          if rc-service sing-box status &>/dev/null; then
            STATUS[0]=$(text 28)
          else
            STATUS[0]=$(text 27)
          fi
          ;;
        * )
          mark_foreign_singbox 'Unknown or customized sing-box (OpenRC)'
          ;;
      esac
    else
      STATUS[0]=$(text 26)
    fi
  else
    # 非 Alpine 系统使用 systemd 检查服务
    if [ -s ${SINGBOX_DAEMON_FILE} ]; then
      SYSTEMD_EXECSTART=$(grep '^ExecStart=' ${SINGBOX_DAEMON_FILE})
      case "$SYSTEMD_EXECSTART" in
        "ExecStart=${WORK_DIR}/sing-box run -C ${WORK_DIR}/conf/" | "ExecStart=${WORK_DIR}/sing-box run -C ${WORK_DIR}/conf" )
          [ "$(systemctl is-active sing-box)" = 'active' ] && STATUS[0]=$(text 28) || STATUS[0]=$(text 27)
          ;;
        'ExecStart=/etc/v2ray-agent/sing-box/sing-box run -c /etc/v2ray-agent/sing-box/conf/config.json' )
          mark_foreign_singbox 'mack-a/v2ray-agent'
          ;;
        'ExecStart=/etc/s-box/sing-box run -c /etc/s-box/sb.json' )
          mark_foreign_singbox 'yonggekkk/sing-box_hysteria2_tuic_argo_reality'
          ;;
        'ExecStart=/usr/local/s-ui/bin/runSingbox.sh' )
          mark_foreign_singbox 'alireza0/s-ui'
          ;;
        'ExecStart=/usr/local/bin/sing-box run -c /usr/local/etc/sing-box/config.json' )
          mark_foreign_singbox 'FranzKafkaYu/sing-box-yes'
          ;;
        * )
          # 检查是否是自己的脚本安装的，但路径略有不同
          if [[ "$SYSTEMD_EXECSTART" =~ "ExecStart=${WORK_DIR}/sing-box run" ]]; then
            [ "$(systemctl is-active sing-box)" = 'active' ] && STATUS[0]=$(text 28) || STATUS[0]=$(text 27)
          else
            mark_foreign_singbox 'Unknown or customized sing-box (systemd)'
          fi
          ;;
      esac
    elif [ -s /lib/systemd/system/sing-box.service ]; then
      SYSTEMD_EXECSTART=$(grep '^ExecStart=' /lib/systemd/system/sing-box.service)
      case "$SYSTEMD_EXECSTART" in
        'ExecStart=/etc/sing-box/bin/sing-box run -c /etc/sing-box/config.json -C /etc/sing-box/conf' )
          mark_foreign_singbox '233boy/sing-box'
          ;;
        * )
          # 检查是否是自己的脚本安装的，但路径略有不同
          if [[ "$SYSTEMD_EXECSTART" =~ "ExecStart=${WORK_DIR}/sing-box run" ]]; then
            [ "$(systemctl is-active sing-box)" = 'active' ] && STATUS[0]=$(text 28) || STATUS[0]=$(text 27)
          else
            mark_foreign_singbox 'Unknown or customized sing-box (/lib systemd unit)'
          fi
          ;;
      esac
    else
      STATUS[0]=$(text 26)
    fi
  fi

  # 并发下载订阅模板 (clash, clash2, sing-box-template)，在新安装和更换协议时会用到。
  # export_list 只做状态刷新，不能再次启动一批下载任务，否则会产生竞态并延迟收尾。
  if [ "$CHECK_MODE" != 'status_only' ] && [ "$IS_FAST_INSTALL" != 'is_fast_install' ]; then
    {
      wget --no-check-certificate --tries=3 --timeout=15 -qO $TEMP_DIR/clash ${GH_PROXY}${SUBSCRIBE_TEMPLATE}/clash 2>/dev/null &
      wget --no-check-certificate --tries=3 --timeout=15 -qO $TEMP_DIR/clash2 ${GH_PROXY}${SUBSCRIBE_TEMPLATE}/clash2 2>/dev/null &
      wget --no-check-certificate --tries=3 --timeout=15 -qO $TEMP_DIR/sing-box-template ${GH_PROXY}${SUBSCRIBE_TEMPLATE}/sing-box 2>/dev/null &
      wait
    } &
  fi

  # 如果有需要，后台静默下载 sing-box
  if [ "${STATUS[0]}" = "$(text 26)" ] && [ ! -s ${WORK_DIR}/sing-box ]; then
    # 任务 1: 下载 sing-box
    {
      local ONLINE=$(get_sing_box_version)
      local SB_DIR="$TEMP_DIR/sing-box-$ONLINE-linux-$SING_BOX_ARCH"
      local SB_BIN="$SB_DIR/sing-box"
      wget --no-check-certificate --tries=3 --timeout=15 \
        ${GH_PROXY}https://github.com/SagerNet/sing-box/releases/download/v$ONLINE/sing-box-$ONLINE-linux-$SING_BOX_ARCH.tar.gz \
        -qO- | tar xz -C $TEMP_DIR 2>/dev/null
      [ -s "$SB_BIN" ] && [ -x "$SB_BIN" ] && mv "$SB_BIN" "$TEMP_DIR/sing-box" && chmod +x "$TEMP_DIR/sing-box"
    } &

    # 任务 2: 下载 jq
    {
      wget --no-check-certificate --tries=3 --timeout=15 -qO $TEMP_DIR/jq \
        ${GH_PROXY}https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-$JQ_ARCH 2>/dev/null \
        && chmod +x $TEMP_DIR/jq
    } &

    # 任务 3: 下载 qrencode
    {
      if [ "$IS_FAST_INSTALL" != 'is_fast_install' ]; then
        wget --no-check-certificate --tries=3 --timeout=15 -qO $TEMP_DIR/qrencode \
          ${GH_PROXY}https://github.com/fscarmen/client_template/raw/main/qrencode-go/qrencode-go-linux-$QRENCODE_ARCH 2>/dev/null \
          && chmod +x $TEMP_DIR/qrencode
      fi
    } &

    # 任务 4: 注册 warp 账号
    {
      if [ "$IS_FAST_INSTALL" != 'is_fast_install' ]; then
        wget -qO- --tries=10 --waitretry=1 --timeout=2 "https://warp.cloudflare.nyc.mn/?run=register" > $TEMP_DIR/warp_account.json 2>/dev/null
      fi
    } &
  elif [ "${STATUS[0]}" != "$(text 26)" ] && [ -x "${WORK_DIR}/sing-box" ]; then
    # 查 sing-box 进程号，运行时长和内存占用，占用的端口
    SING_BOX_VERSION="Version: $(${WORK_DIR}/sing-box version | awk '/version/{print $NF}')"
    [ "${STATUS[0]}" = "$(text 28)" ] && SING_BOX_PID=$(awk '/sing-box run/{print $1}' <<< "$PS_LIST") && [[ "$SING_BOX_PID" =~ ^[0-9]+$ ]] && SING_BOX_MEMORY_USAGE="$(text 58): $(awk '/VmRSS/{printf "%.1f\n", $2/1024}' /proc/$SING_BOX_PID/status) MB"

    NOW_PORTS=$(awk -F ':|,' '/listen_port/{print $2}' ${WORK_DIR}/conf/*)
    NOW_START_PORT=$(awk 'NR == 1 { min = $0 } { if ($0 < min) min = $0; count++ } END {print min}' <<< "$NOW_PORTS")
    NOW_CONSECUTIVE_PORTS=$(awk 'END { print NR }' <<< "$NOW_PORTS")
  fi

  if [ "$NONINTERACTIVE_INSTALL" != 'noninteractive_install' ]; then
    # 检查 Argo 服务状态
    STATUS[1]=$(text 26) && IS_ARGO=no_argo
    [ -s ${ARGO_DAEMON_FILE} ] && IS_ARGO=is_argo && STATUS[1]=$(text 27)
    cmd_systemctl status argo &>/dev/null && STATUS[1]=$(text 28)
  fi

  # 检查 Argo 服务类型
  if [ "$SYSTEM" = 'Alpine' ]; then
    if [ -s ${ARGO_DAEMON_FILE} ]; then
      local ARGO_CONTENT=$(grep '^command_args=' ${ARGO_DAEMON_FILE})
      if grep -q '\--token' <<< "$ARGO_CONTENT"; then
        ARGO_TYPE=is_token_argo
      elif grep -q '\--config' <<< "$ARGO_CONTENT"; then
        ARGO_TYPE=is_json_argo
      elif grep -q '\--url' <<< "$ARGO_CONTENT"; then
        ARGO_TYPE=is_quicktunnel_argo
      fi
    fi
  else
    if [ -s ${ARGO_DAEMON_FILE} ]; then
      local ARGO_CONTENT=$(grep '^ExecStart' ${ARGO_DAEMON_FILE})
      if grep -q '\--token' <<< "$ARGO_CONTENT"; then
        ARGO_TYPE=is_token_argo
      elif grep -q '\--config' <<< "$ARGO_CONTENT"; then
        ARGO_TYPE=is_json_argo
      elif grep -q '\--url' <<< "$ARGO_CONTENT"; then
        ARGO_TYPE=is_quicktunnel_argo
      fi
    fi
  fi

  if [ "${STATUS[1]}" != "$(text 26)" ]; then
    # 查 Argo 进程号，运行时长和内存占用
    if [ -x "${WORK_DIR}/cloudflared" ]; then
      ARGO_VERSION=$(${WORK_DIR}/cloudflared -v | awk '{print $3}' | sed "s@^@Version: &@g")
    else
      ARGO_VERSION="Version: unavailable"
    fi
    [ "${STATUS[1]}" = "$(text 28)" ] && ARGO_PID=$(awk '/cloudflared/{print $1}' <<< "$PS_LIST") && [[ "$ARGO_PID" =~ ^[0-9]+$ ]] && ARGO_MEMORY_USAGE="$(text 58): $(awk '/VmRSS/{printf "%.1f\n", $2/1024}' /proc/$ARGO_PID/status) MB"
  fi

  # 检查 Nginx 状态
  if ! command -v nginx >/dev/null 2>&1; then
    STATUS[2]=$(text 26)
  elif [ -s ${WORK_DIR}/nginx.conf ]; then
    # 查 Nginx 进程号，运行时长和内存占用
    NGINX_VERSION=$(nginx -v 2>&1 | sed "s#.*/##; s/ ([^)]*)//" | sed "s@^@Version: &@g")
    NGINX_PID=$(awk '/nginx/{print $1}' <<< "${PS_LIST}")
    if [[ "$NGINX_PID" =~ ^[0-9]+$ ]]; then
      STATUS[2]=$(text 28)
      NGINX_MEMORY_USAGE="$(text 58): $(awk '/VmRSS/{printf "%.1f\n", $2/1024}' /proc/$NGINX_PID/status) MB"
    else
      STATUS[2]=$(text 27)
    fi
  else
    STATUS[2]=$(text 27)
  fi
}

# Nginx 启动/停止函数（全局定义，供 cmd_systemctl() 和 change_config() 共用）
nginx_run() {
  $(command -v nginx) -c $WORK_DIR/nginx.conf
}

nginx_stop() {
  local NGINX_PID=$(ps -eo pid,args | awk -v work_dir="$WORK_DIR" '$0~(work_dir"/nginx.conf"){print $1;exit}')
  ss -nltp | sed -n "/pid=$NGINX_PID,/ s/,/ /gp" | grep -oP 'pid=\K\S+' | sort -u | xargs kill -9 >/dev/null 2>&1
}

# 让 nginx 进程与最终配置状态保持一致：需要则启动/热重载，不需要则停止
nginx_sync() {
  if [ -s ${WORK_DIR}/nginx.conf ]; then
    if ps -eo pid,args | grep -qE "[n]ginx.*${WORK_DIR}/nginx.conf" 2>/dev/null; then
      nginx -s reload -c ${WORK_DIR}/nginx.conf 2>/dev/null || true
    else
      nginx_run
    fi
  else
    nginx_stop
  fi
}

# 判断是否有会与全新安装冲突的本机 Sing-box 服务、进程或配置目录。
# 这里不依赖 check_install()，因此可在下载任务启动前处理旧脚本和第三方面板。
has_existing_singbox_installation() {
  [ -d "$WORK_DIR" ] && return 0
  [ -x "$WORK_DIR/sing-box" ] && return 0
  [ -e "$SINGBOX_DAEMON_FILE" ] && return 0
  if [ "$SYSTEM" != 'Alpine' ]; then
    [ -e /lib/systemd/system/sing-box.service ] && return 0
    [ -e /usr/lib/systemd/system/sing-box.service ] && return 0
  fi
  pgrep -x sing-box >/dev/null 2>&1 && return 0
  return 1
}

# 只清理 Sing-box 自己的服务和 /etc/sing-box；Nginx 软件包及其他网站配置不会被卸载。
# 所有会删除的配置都会先复制到 root 专属的时间戳备份目录。
backup_and_remove_existing_singbox() {
  REINSTALL_BACKUP_DIR=${REINSTALL_BACKUP_DIR:-"/root/sing-box-pre-reinstall-$(date +%Y%m%d-%H%M%S)"}
  mkdir -p "$REINSTALL_BACKUP_DIR"
  chmod 700 "$REINSTALL_BACKUP_DIR"

  local LEGACY_PATH
  for LEGACY_PATH in \
    "$WORK_DIR" \
    "$SINGBOX_DAEMON_FILE" \
    "$ARGO_DAEMON_FILE" \
    /lib/systemd/system/sing-box.service \
    /usr/lib/systemd/system/sing-box.service \
    /etc/s-box \
    /etc/v2ray-agent/sing-box \
    /usr/local/etc/sing-box; do
    [ -e "$LEGACY_PATH" ] && cp -a "$LEGACY_PATH" "$REINSTALL_BACKUP_DIR/"
  done

  # 先停止旧的自管 Nginx，避免它继续占用旧订阅端口；不会卸载系统 Nginx。
  [ -s "$WORK_DIR/nginx.conf" ] && nginx_stop

  if command -v systemctl >/dev/null 2>&1; then
    systemctl disable --now sb-user-collect.timer >/dev/null 2>&1 || true
    systemctl disable --now sb-user-web.service >/dev/null 2>&1 || true
    systemctl disable --now sing-box >/dev/null 2>&1 || true
    systemctl stop sing-box >/dev/null 2>&1 || true
    systemctl disable --now argo >/dev/null 2>&1 || true
  elif [ "$SYSTEM" = 'Alpine' ]; then
    rc-service sing-box stop >/dev/null 2>&1 || true
    rc-update del sing-box default >/dev/null 2>&1 || true
    rc-service argo stop >/dev/null 2>&1 || true
    rc-update del argo default >/dev/null 2>&1 || true
  fi

  # 有些旧脚本没有留下可用的 service 文件，进程仍会占用 UDP 端口；统一结束它们。
  if command -v pkill >/dev/null 2>&1; then
    pkill -TERM -x sing-box >/dev/null 2>&1 || true
    sleep 1
    pkill -KILL -x sing-box >/dev/null 2>&1 || true
  fi

  purge_service_firewall_rules >/dev/null 2>&1 || true
  del_port_hopping_nat >/dev/null 2>&1 || true
  rm -f /etc/systemd/system/sb-user-collect.service \
        /etc/systemd/system/sb-user-collect.timer \
        /etc/systemd/system/sb-user-web.service \
        "$SINGBOX_DAEMON_FILE" \
        "$ARGO_DAEMON_FILE" \
        /usr/bin/sb-user \
        /usr/bin/sb
  [ "$SYSTEM" = 'Alpine' ] && rm -f /etc/init.d/sing-box /etc/init.d/argo
  rm -rf "$WORK_DIR"
  command -v systemctl >/dev/null 2>&1 && systemctl daemon-reload >/dev/null 2>&1 || true
  FOREIGN_SINGBOX_DETECTED=''
  FOREIGN_SINGBOX_REASON=''
  REINSTALL_PREPARED=true
  info "\n $(text 194)\n $(text 197) ${REINSTALL_BACKUP_DIR} \n"
}

# 升级前把用户库、订阅基地址、校园网域名和证书复制到 /root。
# 重装会删除 /etc/sing-box；这些文件在新管理器初始化前放回，订阅令牌和已用流量才不会变。
preserve_multi_user_state() {
  [ -s "${WORK_DIR}/users.db" ] || error "\n $(text 201) \n"
  UPGRADE_PRESERVE_DIR="/root/sing-box-user-preserve-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$UPGRADE_PRESERVE_DIR/users" "$UPGRADE_PRESERVE_DIR/cert"
  chmod 700 "$UPGRADE_PRESERVE_DIR" "$UPGRADE_PRESERVE_DIR/users" "$UPGRADE_PRESERVE_DIR/cert"

  if command -v systemctl >/dev/null 2>&1; then
    systemctl stop sb-user-collect.timer >/dev/null 2>&1 || true
    systemctl stop sb-user-web.service >/dev/null 2>&1 || true
  fi
  [ -x /usr/bin/sb-user ] && /usr/bin/sb-user collect >/dev/null 2>&1 || true
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$WORK_DIR/users.db" << 'PY' >/dev/null 2>&1 || true
import sqlite3, sys
conn = sqlite3.connect(sys.argv[1])
conn.execute("PRAGMA wal_checkpoint(TRUNCATE)")
conn.close()
PY
  fi

  cp -a "${WORK_DIR}/users.db" "$UPGRADE_PRESERVE_DIR/users.db"
  [ -s "${WORK_DIR}/users.db-wal" ] && cp -a "${WORK_DIR}/users.db-wal" "$UPGRADE_PRESERVE_DIR/users.db-wal"
  [ -s "${WORK_DIR}/users.db-shm" ] && cp -a "${WORK_DIR}/users.db-shm" "$UPGRADE_PRESERVE_DIR/users.db-shm"
  [ -s "${WORK_DIR}/users/subscription-base-url" ] && cp -a "${WORK_DIR}/users/subscription-base-url" "$UPGRADE_PRESERVE_DIR/users/subscription-base-url"
  [ -s "${WORK_DIR}/users/campus-direct-domains" ] && cp -a "${WORK_DIR}/users/campus-direct-domains" "$UPGRADE_PRESERVE_DIR/users/campus-direct-domains"
  [ -s "${WORK_DIR}/cert/cert.pem" ] && cp -a "${WORK_DIR}/cert/cert.pem" "$UPGRADE_PRESERVE_DIR/cert/cert.pem"
  [ -s "${WORK_DIR}/cert/private.key" ] && cp -a "${WORK_DIR}/cert/private.key" "$UPGRADE_PRESERVE_DIR/cert/private.key"
  [ -s "${WORK_DIR}/cert/cert_200.pem" ] && cp -a "${WORK_DIR}/cert/cert_200.pem" "$UPGRADE_PRESERVE_DIR/cert/cert_200.pem"
  if [ -s "${WORK_DIR}/subscribe/proxies" ]; then
    grep -oE 'server:[[:space:]]*[^,]+' "${WORK_DIR}/subscribe/proxies" | sed -E 's/server:[[:space:]]*//; s/["'\'']//g' | awk '!seen[$0]++' > "$UPGRADE_PRESERVE_DIR/server-ips"
  fi
  chmod 600 "$UPGRADE_PRESERVE_DIR/users.db" "$UPGRADE_PRESERVE_DIR/cert/private.key" 2>/dev/null || true
  info "\n $(text 202)\n $(text 204) ${UPGRADE_PRESERVE_DIR} \n"
}

# 用保留下来的订阅地址和节点 IP 继续安装，避免 Nginx 端口和订阅主机被重新随机分配。
apply_preserved_install_params() {
  [ -n "$UPGRADE_PRESERVE_DIR" ] || return 0
  local SAVED_URL="" SAVED_HOST="" SAVED_PORT="" LINE ORDERED=""
  if [ -s "$UPGRADE_PRESERVE_DIR/users/subscription-base-url" ]; then
    IFS= read -r SAVED_URL < "$UPGRADE_PRESERVE_DIR/users/subscription-base-url"
    SAVED_URL=${SAVED_URL%/}
  fi
  if [[ "$SAVED_URL" =~ ^https?://\[([^]]+)\]:([0-9]+)$ ]]; then
    SAVED_HOST="${BASH_REMATCH[1]}"
    SAVED_PORT="${BASH_REMATCH[2]}"
  elif [[ "$SAVED_URL" =~ ^https?://([^:/]+):([0-9]+)$ ]]; then
    SAVED_HOST="${BASH_REMATCH[1]}"
    SAVED_PORT="${BASH_REMATCH[2]}"
  fi
  [ -n "$SAVED_PORT" ] && PORT_NGINX="$SAVED_PORT"
  if [ -n "$SAVED_HOST" ]; then
    ORDERED="$SAVED_HOST"
  fi
  if [ -s "$UPGRADE_PRESERVE_DIR/server-ips" ]; then
    while IFS= read -r LINE; do
      [ -z "$LINE" ] && continue
      [ "$LINE" = "$SAVED_HOST" ] && continue
      ORDERED="${ORDERED:+$ORDERED,}$LINE"
    done < "$UPGRADE_PRESERVE_DIR/server-ips"
  fi
  [ -n "$ORDERED" ] && SERVER_IP="$ORDERED"
  if [ -s "$UPGRADE_PRESERVE_DIR/users/campus-direct-domains" ]; then
    IFS= read -r CAMPUS_DIRECT_DOMAINS < "$UPGRADE_PRESERVE_DIR/users/campus-direct-domains"
    CAMPUS_DIRECT_DOMAINS_EXPLICIT=true
  fi
}

restore_preserved_certificate() {
  [ -n "$UPGRADE_PRESERVE_DIR" ] || return 0
  [ -s "$UPGRADE_PRESERVE_DIR/cert/cert.pem" ] || return 0
  [ -s "$UPGRADE_PRESERVE_DIR/cert/private.key" ] || return 0
  mkdir -p "${WORK_DIR}/cert"
  cp -a "$UPGRADE_PRESERVE_DIR/cert/cert.pem" "${WORK_DIR}/cert/cert.pem"
  cp -a "$UPGRADE_PRESERVE_DIR/cert/private.key" "${WORK_DIR}/cert/private.key"
  [ -s "$UPGRADE_PRESERVE_DIR/cert/cert_200.pem" ] && cp -a "$UPGRADE_PRESERVE_DIR/cert/cert_200.pem" "${WORK_DIR}/cert/cert_200.pem"
  chmod 600 "${WORK_DIR}/cert/private.key" "${WORK_DIR}/cert/cert.pem" 2>/dev/null || true
}

restore_preserved_users() {
  [ -n "$UPGRADE_PRESERVE_DIR" ] || return 0
  [ -s "$UPGRADE_PRESERVE_DIR/users.db" ] || return 0
  cp -a "$UPGRADE_PRESERVE_DIR/users.db" "${WORK_DIR}/users.db"
  rm -f "${WORK_DIR}/users.db-wal" "${WORK_DIR}/users.db-shm"
  [ -s "$UPGRADE_PRESERVE_DIR/users.db-wal" ] && cp -a "$UPGRADE_PRESERVE_DIR/users.db-wal" "${WORK_DIR}/users.db-wal"
  [ -s "$UPGRADE_PRESERVE_DIR/users.db-shm" ] && cp -a "$UPGRADE_PRESERVE_DIR/users.db-shm" "${WORK_DIR}/users.db-shm"
  mkdir -p "${WORK_DIR}/users"
  chmod 700 "${WORK_DIR}/users"
  [ -s "$UPGRADE_PRESERVE_DIR/users/subscription-base-url" ] && cp -a "$UPGRADE_PRESERVE_DIR/users/subscription-base-url" "${WORK_DIR}/users/subscription-base-url"
  [ -s "$UPGRADE_PRESERVE_DIR/users/campus-direct-domains" ] && cp -a "$UPGRADE_PRESERVE_DIR/users/campus-direct-domains" "${WORK_DIR}/users/campus-direct-domains"
  chmod 600 "${WORK_DIR}/users.db" "${WORK_DIR}/users/subscription-base-url" "${WORK_DIR}/users/campus-direct-domains" 2>/dev/null || true
}

# 快装模式与第三方旧安装都必须经过此入口，避免旧二进制未下载、服务冲突或覆盖旧配置。
prepare_clean_reinstall() {
  [ "$REINSTALL_PREPARED" = true ] && return 0
  has_existing_singbox_installation || return 0

  REINSTALL_BACKUP_DIR="/root/sing-box-pre-reinstall-$(date +%Y%m%d-%H%M%S)"
  warning "\n $(text 191) "
  [ -n "$FOREIGN_SINGBOX_REASON" ] && warning " $(text 196) "
  info " $(text 197) ${REINSTALL_BACKUP_DIR} "

  if [ "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ] && [[ "${FORCE_REINSTALL,,}" != 'true' ]]; then
    error "\n $(text 195) \n"
  fi
  if [[ "${FORCE_REINSTALL,,}" != 'true' ]]; then
    reading "\n $(text 205) " REINSTALL_CHOICE
    case "${REINSTALL_CHOICE:-0}" in
      1 )
        ;;
      2 )
        # 必须在删除 /etc/sing-box 之前复制用户库，并记下订阅端口和地址。
        preserve_multi_user_state
        apply_preserved_install_params
        ;;
      * )
        error "\n $(text 193) \n"
        ;;
    esac
  fi
  backup_and_remove_existing_singbox
}

# 为了适配 alpine，定义 cmd_systemctl 的函数
cmd_systemctl() {

  if [ "$SYSTEM" = 'Alpine' ]; then
    case "$1" in
      enable )
        rc-update add "$2" default >/dev/null 2>&1
        rc-service "$2" start >/dev/null 2>&1
        ;;
      disable )
        rc-service "$2" stop >/dev/null 2>&1
        rc-update del "$2" default >/dev/null 2>&1
        ;;
      restart )
        rc-service "$2" restart >/dev/null 2>&1
        ;;
      reload )
        rc-service "$2" reload >/dev/null 2>&1 || rc-service "$2" restart >/dev/null 2>&1
        [ -s ${WORK_DIR}/nginx.conf ] && nginx_sync
        local MAINPID=$(cat /var/run/sing-box.pid 2>/dev/null)
        [ -n "$MAINPID" ] && info "\n $(text 95) \n"
        ;;
      status )
        rc-service "$2" status
        ;;
    esac
  else
    systemctl daemon-reload
    case "$1" in
      enable | disable )
        systemctl "$1" --now "$2" >/dev/null 2>&1
        ;;
      restart )
        systemctl restart "$2" >/dev/null 2>&1
        ;;
      reload )
        systemctl reload sing-box >/dev/null 2>&1 || systemctl restart sing-box >/dev/null 2>&1
        [ -s ${WORK_DIR}/nginx.conf ] && nginx_sync
        local MAINPID=$(systemctl show -p MainPID sing-box 2>/dev/null | awk -F= '{print $2}')
        [ -n "$MAINPID" ] && [ "$MAINPID" -gt 0 ] 2>/dev/null && info "\n $(text 95) \n"
        ;;
      status )
        systemctl is-active "$2"
        ;;
      * )
        systemctl "$@" >/dev/null 2>&1
        ;;
    esac
  fi
}

check_system_info() {
  [ -s /etc/os-release ] && SYS="$(awk -F '"' 'tolower($0) ~ /pretty_name/{print $2}' /etc/os-release)"
  [ -s /etc/os-release ] && OS_ID="$(awk -F '=' 'tolower($1) == "id" {gsub(/"/, "", $2); print tolower($2)}' /etc/os-release)"
  [ -s /etc/os-release ] && OS_LIKE="$(awk -F '=' 'tolower($1) == "id_like" {gsub(/"/, "", $2); print tolower($2)}' /etc/os-release)"
  [[ -z "$SYS" ]] && command -v hostnamectl >/dev/null 2>&1 && SYS="$(hostnamectl | awk -F ': ' 'tolower($0) ~ /operating system/{print $2}')"
  [[ -z "$SYS" ]] && command -v lsb_release >/dev/null 2>&1 && SYS="$(lsb_release -sd)"
  [[ -z "$SYS" && -s /etc/lsb-release ]] && SYS="$(awk -F '"' 'tolower($0) ~ /distrib_description/{print $2}' /etc/lsb-release)"
  [[ -z "$SYS" && -s /etc/redhat-release ]] && SYS="$(cat /etc/redhat-release)"
  [[ -z "$SYS" && -s /etc/issue ]] && SYS="$(sed -E '/^$|^\\/d' /etc/issue | awk -F '\\' '{print $1}' | sed 's/[ ]*$//g')"

  REGEX=("debian" "ubuntu" "centos|red hat|kernel|alma|rocky" "arch linux" "alpine" "fedora")
  RELEASE=("Debian" "Ubuntu" "CentOS" "Arch" "Alpine" "Fedora")
  EXCLUDE=("")
  MAJOR=("9" "16" "7" "3" "" "37")
  PACKAGE_UPDATE=("apt -y update" "apt -y update" "yum -y update --skip-broken" "pacman -Sy" "apk update -f" "dnf -y update")
  PACKAGE_INSTALL=("apt -y install" "apt -y install" "yum -y install" "pacman -S --noconfirm" "apk add --no-cache" "dnf -y install")
  PACKAGE_UNINSTALL=("apt -y autoremove" "apt -y autoremove" "yum -y autoremove" "pacman -Rcnsu --noconfirm" "apk del -f" "dnf -y autoremove")

  if [ "$OS_ID" = 'armbian' ]; then
    if [[ "$OS_LIKE" =~ ubuntu ]]; then
      SYSTEM='Ubuntu'
      int=1
    else
      SYSTEM='Debian'
      int=0
    fi
    SYS="${SYS:-Armbian}"
  else
    for int in "${!REGEX[@]}"; do
      [[ "${SYS,,}" =~ ${REGEX[int]} ]] && SYSTEM="${RELEASE[int]}" && break
    done
  fi

  # 针对各厂商的订制系统
  if [ -z "$SYSTEM" ]; then
    command -v yum >/dev/null 2>&1 && int=2 && SYSTEM='CentOS' || error " $(text 5) "
  fi

  # 先排除 EXCLUDE 里包括的特定系统，其他系统需要作大发行版本的比较
  for ex in "${EXCLUDE[@]}"; do [[ ! "{$SYS,,}"  =~ $ex ]]; done &&
  [[ "$(sed -E 's/[^0-9.]//g; s/\..*//' <<< "$SYS")" -lt "${MAJOR[int]}" ]] && error " $(text 6) "

  # 针对部分系统作特殊处理，CentOS7 使用 yum，以上使用 dnf
  ARGO_DAEMON_FILE='/etc/systemd/system/argo.service'; SINGBOX_DAEMON_FILE='/etc/systemd/system/sing-box.service'
  if [ "$SYSTEM" = 'CentOS' ]; then
    IS_CENTOS="CentOS$(sed -E 's/[^0-9.]//g; s/\..*//' <<< "$SYS")"
    [ "$IS_CENTOS" != 'CentOS7' ] && int=5
  elif [ "$SYSTEM" = 'Alpine' ]; then
    ARGO_DAEMON_FILE='/etc/init.d/argo'; SINGBOX_DAEMON_FILE='/etc/init.d/sing-box'
  fi

  # 判断虚拟化
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    VIRT=$(systemd-detect-virt)
  elif grep -qa container= /proc/1/environ 2>/dev/null; then
    VIRT=$(tr '\0' '\n' </proc/1/environ | awk -F= '/container=/{print $2; exit}')
  elif grep -Eq '(lxc|docker|kubepods|containerd)' /proc/1/cgroup 2>/dev/null; then
    VIRT=$(grep -Eo '(lxc|docker|kubepods|containerd)' /proc/1/cgroup | sed -n 1p)
  elif command -v hostnamectl >/dev/null 2>&1; then
    VIRT=$(hostnamectl | awk '/Virtualization/{print $NF}')
  else
    command -v virt-what >/dev/null 2>&1 && ${PACKAGE_INSTALL[int]} virt-what >/dev/null 2>&1
    command -v virt-what >/dev/null 2>&1 && VIRT=$(virt-what | sed -n 1p) || VIRT=unknown
  fi
}

# 获取 sing-box 最新版本
get_sing_box_version() {
  # FORCE_VERSION 用于在 sing-box 某个主程序出现 bug 时，强制为指定版本，以防止运行出错
  local FORCE_VERSION=$(wget --no-check-certificate --tries=2 --timeout=3 -qO- ${GH_PROXY}https://raw.githubusercontent.com/fscarmen/sing-box/refs/heads/main/force_version | sed 's/^[vV]//g; s/\r//g')
  if grep -q '.' <<< "$FORCE_VERSION"; then
    local RESULT_VERSION="$FORCE_VERSION"
  else
    # 先判断 github api 返回 http 状态码是否为 200，有时候 IP 会被限制，导致获取不到最新版本
    local API_RESPONSE=$(wget --no-check-certificate --server-response --tries=2 --timeout=3 -qO- "${GH_PROXY}https://api.github.com/repos/SagerNet/sing-box/releases" 2>&1 | grep -E '^[ ]+HTTP/|tag_name')
    if grep -q 'HTTP.* 200' <<< "$API_RESPONSE"; then
      local VERSION_LATEST=$(awk -F '["v-]' '/tag_name/{print $5}' <<< "$API_RESPONSE" | sort -Vr | sed -n '1p')
      local RESULT_VERSION=$(awk -F '["v]' -v var="tag_name.*$VERSION_LATEST" '$0 ~ var {print $5; exit}' <<< "$API_RESPONSE")
    else
      local RESULT_VERSION="$DEFAULT_NEWEST_VERSION"
    fi
  fi
  echo "$RESULT_VERSION"
}

# 添加端口跳跃
add_port_hopping_nat() {
  local PORT_HOPPING_START=$1
  local PORT_HOPPING_END=$2
  local PORT_HOPPING_TARGET=$3
  local COMMENT="NAT ${PORT_HOPPING_START}:${PORT_HOPPING_END} to ${PORT_HOPPING_TARGET} (Sing-box Family Bucket)"
  local FW_BACKEND
  local FW_CHECK=() FW_INSTALL=() FW_TO_INSTALL=()

  FW_BACKEND=$(check_port_hopping_firewall)

  case "$FW_BACKEND" in
    ufw )
      info "\n $(text 144) \n"
      ;;
    alpine-iptables )
      command -v iptables >/dev/null 2>&1 || FW_TO_INSTALL+=("iptables")
      ;;
    firewalld )
      command -v firewall-cmd >/dev/null 2>&1 || FW_TO_INSTALL+=("firewalld")
      ;;
    * )
      command -v iptables >/dev/null 2>&1 || FW_TO_INSTALL+=("iptables")
      if ! command -v netfilter-persistent >/dev/null 2>&1 ||
         ! dpkg -s iptables-persistent >/dev/null 2>&1; then
        FW_TO_INSTALL+=("iptables-persistent")
      fi
      ;;
  esac

  if [ "${#FW_TO_INSTALL[@]}" -gt 0 ]; then
    FW_TO_INSTALL=($(printf "%s\n" "${FW_TO_INSTALL[@]}" | sort -u))
    info "\n $(text 7) $(sed "s/ /,&/g" <<< "${FW_TO_INSTALL[*]}") \n"
    [ "$SYSTEM" != 'CentOS' ] && ${PACKAGE_UPDATE[int]} >/dev/null 2>&1
    ${PACKAGE_INSTALL[int]} "${FW_TO_INSTALL[@]}" >/dev/null 2>&1
  fi

  if [ "$FW_BACKEND" = 'firewalld' ]; then
    [ "$(systemctl is-active firewalld 2>/dev/null)" != 'active' ] && cmd_systemctl enable firewalld >/dev/null 2>&1
    [ "$(firewall-cmd --zone=public --get-target 2>/dev/null)" != 'ACCEPT' ] && firewall-cmd --zone=public --set-target=ACCEPT --permanent >/dev/null 2>&1
    firewall-cmd --reload >/dev/null 2>&1
  fi

  if [ "$FW_BACKEND" = 'ufw' ]; then
    add_port_hopping_ufw_rules "$PORT_HOPPING_START" "$PORT_HOPPING_END" "$PORT_HOPPING_TARGET" || warning "\n $(text 146) \n"

  elif [ "$SYSTEM" = 'Alpine' ]; then
    # 添加防火墙规则
    iptables  --table nat -A PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null
    ip6tables --table nat -A PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null

    # 将 iptables, ip6tables 添加到默认运行级别
    rc-update show default | grep -q 'iptables'  || rc-update add iptables  >/dev/null 2>&1
    rc-update show default | grep -q 'ip6tables' || rc-update add ip6tables >/dev/null 2>&1
    rc-update show default | grep -q 'iptables' && rc-update show default | grep -q 'ip6tables' || warning "\n $(text 96) \n"

    # 保存当前的 iptables, ip6tables 规则集，以便在开机时恢复
    rc-service iptables  save >/dev/null 2>&1
    rc-service ip6tables save >/dev/null 2>&1

  elif command -v firewall-cmd >/dev/null 2>&1 || [ "$SYSTEM" = 'CentOS' ]; then
    if [ "$(firewall-cmd --zone=public --query-masquerade --permanent 2>/dev/null)" != 'yes' ]; then
      firewall-cmd --zone=public --add-masquerade --permanent >/dev/null 2>&1
      firewall-cmd --reload >/dev/null 2>&1
      [ "$(firewall-cmd --zone=public --query-masquerade --permanent 2>/dev/null)" = 'yes' ] && info "\n firewalld masquerade $(text 28) $(text 37) \n" || warning "\n firewalld masquerade $(text 28) $(text 38) \n"
    fi

    # 添加防火墙规则
    firewall-cmd --zone=public --add-forward-port=port=${PORT_HOPPING_START}-${PORT_HOPPING_END}:proto=udp:toport=${PORT_HOPPING_TARGET} --permanent >/dev/null 2>&1
    firewall-cmd --reload >/dev/null 2>&1

  else
    # 添加防火墙规则
    iptables  --table nat -A PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null
    ip6tables --table nat -A PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null

    # 保存当前的 iptables, ip6tables 规则集，以便在开机时恢复
    [ "$(systemctl is-active netfilter-persistent)" != 'active' ] && warning "\n $(text 96) \n" || netfilter-persistent save 2>/dev/null
  fi
}

# 删除端口跳跃
del_port_hopping_nat() {
  local FW_BACKEND
  FW_BACKEND=$(check_port_hopping_firewall)

  check_port_hopping_nat
  [ -z "$PORT_HOPPING_START" ] && return

  if [ "$FW_BACKEND" = 'ufw' ]; then
    del_port_hopping_ufw_rules || warning "\n $(text 146) \n"

  elif [ "$SYSTEM" = 'Alpine' ]; then
    local COMMENT="NAT ${PORT_HOPPING_START}:${PORT_HOPPING_END} to ${PORT_HOPPING_TARGET} (Sing-box Family Bucket)"
    iptables  --table nat -D PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null
    ip6tables --table nat -D PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null
    rc-service iptables  save >/dev/null 2>&1
    rc-service ip6tables save >/dev/null 2>&1

  elif command -v firewall-cmd >/dev/null 2>&1 || [ "$SYSTEM" = 'CentOS' ]; then
    firewall-cmd --zone=public --permanent --remove-forward-port=port=${PORT_HOPPING_START}-${PORT_HOPPING_END}:proto=udp:toport=${PORT_HOPPING_TARGET} >/dev/null 2>&1
    firewall-cmd --reload >/dev/null 2>&1

  else
    local COMMENT="NAT ${PORT_HOPPING_START}:${PORT_HOPPING_END} to ${PORT_HOPPING_TARGET} (Sing-box Family Bucket)"
    iptables  --table nat -D PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null
    ip6tables --table nat -D PREROUTING -p udp --dport ${PORT_HOPPING_START}:${PORT_HOPPING_END} -m comment --comment "$COMMENT" -j DNAT --to-destination :${PORT_HOPPING_TARGET} 2>/dev/null
    [ "$(systemctl is-active netfilter-persistent)" = 'active' ] && netfilter-persistent save 2>/dev/null
  fi
}

# 查端口跳跃的 dnat 端口
check_port_hopping_nat() {
  local FW_BACKEND
  FW_BACKEND=$(check_port_hopping_firewall)

  unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE
  PORT_HOPPING_TARGET=$(awk -F '[:,]' '/"listen_port"/{print $2; exit}' ${WORK_DIR}/conf/*${NODE_TAG[1]}_inbounds.json 2>/dev/null | tr -d ' ')

  if [ "$FW_BACKEND" = 'ufw' ]; then
    check_port_hopping_ufw_rules

  elif [ "$SYSTEM" = 'Alpine' ]; then
    local IPTABLES_PREROUTING_LIST=$(iptables --table nat --list-rules PREROUTING 2>/dev/null | grep 'Sing-box Family Bucket')
    [ -n "$IPTABLES_PREROUTING_LIST" ] && \
      HY2_PORT_HOPPING_RANGE=$(awk '{for (i=1; i<=NF; i++) if ($i=="--dport") {print $(i+1); exit}}' <<< "$IPTABLES_PREROUTING_LIST") && \
      PORT_HOPPING_TARGET=$(awk '{for (i=1; i<=NF; i++) if ($i=="--to-destination") {gsub(/^:/,"",$(i+1)); print $(i+1); exit}}' <<< "$IPTABLES_PREROUTING_LIST")
    [ -n "$HY2_PORT_HOPPING_RANGE" ] && PORT_HOPPING_START=${HY2_PORT_HOPPING_RANGE%:*} && PORT_HOPPING_END=${HY2_PORT_HOPPING_RANGE#*:}

  elif command -v firewall-cmd >/dev/null 2>&1 || [ "$SYSTEM" = 'CentOS' ]; then
    local FIREWALL_LIST=$(firewall-cmd --zone=public --list-forward-ports --permanent 2>/dev/null | grep "toport=${PORT_HOPPING_TARGET}")
    [ -n "$FIREWALL_LIST" ] && \
      PORT_HOPPING_START=$(sed "s/.*port=\([0-9]\+\)-.*/\1/" <<< "$FIREWALL_LIST") && \
      PORT_HOPPING_END=$(sed "s/.*port=${PORT_HOPPING_START}-\([0-9]\+\):.*/\1/" <<< "$FIREWALL_LIST") && \
      PORT_HOPPING_TARGET=$(sed "s/.*toport=\([0-9]\+\).*/\1/" <<< "$FIREWALL_LIST")

  else
    local IPTABLES_PREROUTING_LIST=$(iptables --table nat --list-rules PREROUTING 2>/dev/null | grep 'Sing-box Family Bucket')
    [ -n "$IPTABLES_PREROUTING_LIST" ] && \
      HY2_PORT_HOPPING_RANGE=$(awk '{for (i=1; i<=NF; i++) if ($i=="--dport") {print $(i+1); exit}}' <<< "$IPTABLES_PREROUTING_LIST") && \
      PORT_HOPPING_TARGET=$(awk '{for (i=1; i<=NF; i++) if ($i=="--to-destination") {gsub(/^:/,"",$(i+1)); print $(i+1); exit}}' <<< "$IPTABLES_PREROUTING_LIST")
    [ -n "$HY2_PORT_HOPPING_RANGE" ] && PORT_HOPPING_START=${HY2_PORT_HOPPING_RANGE%:*} && PORT_HOPPING_END=${HY2_PORT_HOPPING_RANGE#*:}
  fi

  [ -n "$PORT_HOPPING_START" ] && [ -n "$PORT_HOPPING_END" ] && HY2_PORT_HOPPING_RANGE="${PORT_HOPPING_START}:${PORT_HOPPING_END}"
}

# 检测 IPv4 IPv6 信息
check_system_ip() {
  [ "$L" = 'C' ] && local IS_CHINESE='?lang=zh-CN'
  local DEFAULT_LOCAL_INTERFACE4=$(ip -4 route show default | awk '/default/ {for (i=0; i<NF; i++) if ($i=="dev") {print $(i+1); exit}}')
  local DEFAULT_LOCAL_INTERFACE6=$(ip -6 route show default | awk '/default/ {for (i=0; i<NF; i++) if ($i=="dev") {print $(i+1); exit}}')
  if [ -n ""${DEFAULT_LOCAL_INTERFACE4}${DEFAULT_LOCAL_INTERFACE6}"" ]; then
    local DEFAULT_LOCAL_IP4=$(ip -4 addr show $DEFAULT_LOCAL_INTERFACE4 | sed -n 's#.*inet \([^/]\+\)/[0-9]\+.*global.*#\1#gp')
    local DEFAULT_LOCAL_IP6=$(ip -6 addr show $DEFAULT_LOCAL_INTERFACE6 | sed -n 's#.*inet6 \([^/]\+\)/[0-9]\+.*global.*#\1#gp')
    [ -n "$DEFAULT_LOCAL_IP4" ] && local BIND_ADDRESS4="--bind-address=$DEFAULT_LOCAL_IP4"
    [ -n "$DEFAULT_LOCAL_IP6" ] && local BIND_ADDRESS6="--bind-address=$DEFAULT_LOCAL_IP6"
  fi

  # 并行检测 IPv4 和 IPv6 信息
  {
    local CHECK_IP4=$(wget $BIND_ADDRESS4 -4 -qO- --no-check-certificate --tries=2 --timeout=2 https://ip.cloudflare.now.cc${IS_CHINESE})
    grep -q '.' <<< "$CHECK_IP4" && echo "$CHECK_IP4" > $TEMP_DIR/ip4.json
  }&

  {
    local CHECK_IP6=$(wget $BIND_ADDRESS6 -6 -qO- --no-check-certificate --tries=2 --timeout=2 https://ip.cloudflare.now.cc${IS_CHINESE})
    grep -q '.' <<< "$CHECK_IP6" && echo "$CHECK_IP6" > $TEMP_DIR/ip6.json
  }&

  wait

  [ -s $TEMP_DIR/ip4.json ] &&
  local IP4_JSON=$(cat $TEMP_DIR/ip4.json) &&
  WAN4=$(awk -F '"' '/"ip"/{print $4}' <<< "$IP4_JSON") &&
  COUNTRY4=$(awk -F '"' '/"country"/{print $4}' <<< "$IP4_JSON") &&
  EMOJI4=$(awk -F '"' '/"emoji"/{print $4}' <<< "$IP4_JSON") &&
  ASNORG4=$(awk -F '"' '/"isp"/{print $4}' <<< "$IP4_JSON") &&
  rm -f $TEMP_DIR/ip4.json

  [ -s $TEMP_DIR/ip6.json ] &&
  local IP6_JSON=$(cat $TEMP_DIR/ip6.json) &&
  WAN6=$(awk -F '"' '/"ip"/{print $4}' <<< "$IP6_JSON") &&
  COUNTRY6=$(awk -F '"' '/"country"/{print $4}' <<< "$IP6_JSON") &&
  EMOJI6=$(awk -F '"' '/"emoji"/{print $4}' <<< "$IP6_JSON") &&
  ASNORG6=$(awk -F '"' '/"isp"/{print $4}' <<< "$IP6_JSON") &&
  rm -f $TEMP_DIR/ip6.json

  # 公网 IPv6 探测失败时，回退到网卡上的静态 IPv6 地址（供主菜单显示，排除 ULA 内网 fc00::/7）
  [ -z "$WAN6" ] && { detect_all_ips; STATIC_IPV6=$(printf '%s\n' "${DETECTED_IPS[@]}" | grep ':' | grep -vE '^f[cd]' | tr '\n' ' '); }
}

# 检测本机网卡上所有静态 IPv4 / IPv6 地址（含内网），供用户确认后作为连接目标
detect_all_ips() {
  DETECTED_IPS=()
  # 所有网卡 IPv4 global 地址（含内网 10/8、172.16/12、192.168/16），排除 loopback / link-local
  while IFS= read -r addr; do
    [[ "$addr" =~ ^127\. ]] && continue
    [[ "$addr" =~ ^169\.254\. ]] && continue
    DETECTED_IPS+=("$addr")
  done < <(ip -4 -o addr show scope global 2>/dev/null | awk '{print $4}' | sed 's#/.*##')

  # 所有网卡 IPv6 global 地址（含 ULA fc00::/7），排除 loopback / link-local / multicast / 动态临时地址(dynamic mngtmpaddr)
  while IFS= read -r addr; do
    [[ "$addr" =~ ^::1$ ]] && continue
    [[ "$addr" =~ ^fe80: ]] && continue
    [[ "$addr" =~ ^ff ]] && continue
    DETECTED_IPS+=("$addr")
  done < <(ip -6 -o addr show scope global 2>/dev/null | grep -v 'dynamic' | awk '{print $4}' | sed 's#/.*##')
}

# 交互确认：列出检测到的 IP，用户输入要去掉的编号，结果写入 SERVER_IPS 数组
confirm_server_ips() {
  hint "\n $(text 187) "
  for i in "${!DETECTED_IPS[@]}"; do
    hint " $((i+1)). ${DETECTED_IPS[i]}"
  done
  reading " $(text 188) " REMOVE_IDX
  if [ -z "$REMOVE_IDX" ]; then
    SERVER_IPS=("${DETECTED_IPS[@]}")
    return
  fi
  local -a DROP=($REMOVE_IDX)
  SERVER_IPS=()
  for i in "${!DETECTED_IPS[@]}"; do
    local keep=1
    for d in "${DROP[@]}"; do [ "$((i+1))" = "$d" ] && keep=0; done
    [ "$keep" = 1 ] && SERVER_IPS+=("${DETECTED_IPS[i]}")
  done
  if [ "${#SERVER_IPS[@]}" -eq 0 ]; then
    warning " $(text 189) "
    SERVER_IPS=("${DETECTED_IPS[@]}")
  fi
}

# 输入起始 port 函数
input_start_port() {
  local NUM=$1
  local PORT_ERROR_TIME=6
  while true; do
    [ "$PORT_ERROR_TIME" -lt 6 ] && unset IN_USED START_PORT
    (( PORT_ERROR_TIME-- )) || true
    if [ "$PORT_ERROR_TIME" = 0 ]; then
      error "\n $(text 3) \n"
    else
      [ -z "$START_PORT" ] && reading "\n ${TOTAL_STEPS:+(${STEP_NUM}/${TOTAL_STEPS}) }$(text 11) " START_PORT
    fi
    START_PORT=${START_PORT:-"$START_PORT_DEFAULT"}
    if [[ "$START_PORT" =~ ^[1-9][0-9]{2,4}$ && "$START_PORT" -ge "$MIN_PORT" && "$START_PORT" -le "$MAX_PORT" ]]; then
      for port in $(eval echo {$START_PORT..$[START_PORT+NUM-1]}); do
        is_port_in_use "$port" && IN_USED+=("$port")
      done
      [ "${#IN_USED[*]}" -eq 0 ] && break || warning "\n $(text 44) \n"
    fi
  done
}

# 段数 >4 时只显示前 4 段，末尾追加 "等 N 个"（N = 未显示的端口总数）
format_ports_display() {
  local -a PORTS=("$@") SEGS=()
  local -i TOTAL=0 i a b
  local PREV='' SEG_START='' OUT=''
  [ "${#PORTS[@]}" -eq 0 ] && { echo; return; }
  PORTS=($(printf '%s\n' "${PORTS[@]}" | sort -n | uniq))
  TOTAL=${#PORTS[@]}
  SEG_START=${PORTS[0]}
  PREV=${PORTS[0]}
  for ((i=1; i<TOTAL; i++)); do
    if [ $((PREV + 1)) -eq ${PORTS[i]} ]; then
      PREV=${PORTS[i]}
    else
      SEGS+=("$SEG_START $PREV")
      SEG_START=${PORTS[i]}
      PREV=${PORTS[i]}
    fi
  done
  SEGS+=("$SEG_START $PREV")
  if [ "${#SEGS[@]}" -eq 1 ]; then
    read -r a b <<< "${SEGS[0]}"
    [ "$a" -eq "$b" ] && OUT="$a" || OUT="${a} - ${b}"
    if [ "$TOTAL" -gt 6 ]; then
      [ "$L" = 'C' ] && OUT="${OUT}，共 ${TOTAL} 个" || OUT="${OUT}, ${TOTAL} in total"
    fi
  elif [ "${#SEGS[@]}" -le 4 ]; then
    local -a PARTS=()
    for s in "${SEGS[@]}"; do
      read -r a b <<< "$s"
      [ "$a" -eq "$b" ] && PARTS+=("$a") || PARTS+=("${a} - ${b}")
    done
    OUT="${PARTS[0]}"
    for s in "${PARTS[@]:1}"; do OUT="${OUT}, ${s}"; done
  else
    local -a PARTS=()
    local -i SHOWN=0
    for ((i=0; i<4; i++)); do
      read -r a b <<< "${SEGS[i]}"
      SHOWN=$(( SHOWN + b - a + 1 ))
      [ "$a" -eq "$b" ] && PARTS+=("$a") || PARTS+=("${a} - ${b}")
    done
    OUT="${PARTS[0]}"
    for s in "${PARTS[@]:1}"; do OUT="${OUT}, ${s}"; done
    if [ "$L" = 'C' ]; then
      OUT="${OUT} ... 等 $(( TOTAL - SHOWN )) 个"
    else
      OUT="${OUT} ... $(( TOTAL - SHOWN )) more"
    fi
  fi
  echo "$OUT"
}

# -d 菜单：监听端口 → 方式选择（1. 修改开始端口，默认 / 2. 各协议独立端口）
change_port_mode() {
  local PORTS_MODE='' MODE_ERROR=6
  while true; do
    hint "\n $(text 161) "
    reading "\n $(text 24) " PORTS_MODE
    case "${PORTS_MODE:-1}" in
      1 ) change_start_port; return ;;
      2 ) change_independent_port; return ;;
      * ) (( MODE_ERROR-- )) || true
          [ "$MODE_ERROR" = 0 ] && error "\n $(text 3) \n"
          warning " $(text 143) " ;;
    esac
  done
}

# 读取 hysteria2 当前监听端口（未安装时输出为空）
get_hy2_port() {
  ls ${WORK_DIR}/conf/*${NODE_TAG[1]}_inbounds.json >/dev/null 2>&1 || return
  awk -F '[:,]' '/"listen_port"/{gsub(/[[:space:]]/,"",$2); print $2; exit}' ${WORK_DIR}/conf/*${NODE_TAG[1]}_inbounds.json 2>/dev/null
}

# 端口应用后的通用后处理（方式 1 / 2 共用）：联动刷新 + 热加载 + hy2 端口跳跃目标重建
apply_ports_post() {
  local HY2_OLD="$1" HY2_NEW="$2"
  fetch_nodes_value
  # nginx 反代端口同步：nginx.conf 存在则重建并热加载（proxy_pass 必须跟随 WS 端口变化，
  # 不依赖 PORT_NGINX 是否已被 IS_SUB/IS_ARGO 分支读入）
  if [ -s "${WORK_DIR}/nginx.conf" ]; then
    [ -z "$PORT_NGINX" ] && PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf | tr -d ';')
    # 现有 nginx.conf 已含本地 WS 反代时强制按 is_argo 重建，
    # 避免 IS_ARGO 标志缺失/失效时导出配置丢失 WS 反代（端口变化后必须跟随）
    local _ARGO_BAK="${IS_ARGO-}"
    grep -q 'proxy_pass.*127.0.0.1' "${WORK_DIR}/nginx.conf" 2>/dev/null && IS_ARGO=is_argo
    export_nginx_conf_file
    IS_ARGO="$_ARGO_BAK"
  fi
  nginx_sync
  cmd_systemctl reload sing-box
  [ -n "$ARGO_DOMAIN" ] && export_argo_json_file
  # Hysteria2 端口跳跃目标同步（hy2 端口变化且跳跃已启用时，显式重建 dnat 目标）
  if [ -n "$HY2_OLD" ] && [ -n "$HY2_NEW" ] && [ "$HY2_OLD" != "$HY2_NEW" ]; then
    check_port_hopping_nat
    if [ -n "$PORT_HOPPING_START" ] && [ -n "$PORT_HOPPING_END" ]; then
      del_port_hopping_nat
      (add_port_hopping_nat "$PORT_HOPPING_START" "$PORT_HOPPING_END" "$HY2_NEW") >/dev/null 2>&1
    fi
  fi
  sync_firewall_rules
  sleep 2
  export_list
  # 显示新端口列表
  local PORTS=$(format_ports_display $(awk -F ':|,' '/"listen_port"/{print $2}' ${WORK_DIR}/conf/*_inbounds.json 2>/dev/null))
  [ -n "$PORTS" ] && hint " $(text 164) "
  info " $(text 170) "
}

# 方式 1：修改开始端口（各协议按顺序占用，现有逻辑 + 预览确认 + hy2 跳跃联动）
change_start_port() {
  local OLD_PORTS OLD_START_PORT OLD_CONSECUTIVE_PORTS
  local _STEP_NUM_BAK="${STEP_NUM-}" _TOTAL_STEPS_BAK="${TOTAL_STEPS-}"
  OLD_PORTS=$(awk -F ':|,' '/listen_port/{print $2}' ${WORK_DIR}/conf/*)
  OLD_START_PORT=$(awk 'NR == 1 { min = $0 } { if ($0 < min) min = $0; count++ } END {print min}' <<< "$OLD_PORTS")
  OLD_CONSECUTIVE_PORTS=$(awk 'END { print NR }' <<< "$OLD_PORTS")
  local HY2_OLD=$(get_hy2_port)
  unset STEP_NUM TOTAL_STEPS
  input_start_port $OLD_CONSECUTIVE_PORTS
  STEP_NUM="$_STEP_NUM_BAK"
  TOTAL_STEPS="$_TOTAL_STEPS_BAK"
  [ "$START_PORT" = "$OLD_START_PORT" ] && { info " $(text 135) "; return; }
  # 预览确认（方式 1 / 方式 2 同一套确认交互）
  local NUM="$OLD_CONSECUTIVE_PORTS" OLD_START="$OLD_START_PORT" NEW_START="$START_PORT" NEW_END=$((START_PORT + OLD_CONSECUTIVE_PORTS - 1))
  hint "\n $(text 173) "
  reading "\n $(text 168) " PORTS_CONFIRM
  [ "${PORTS_CONFIRM,,}" != 'y' ] && { info " $(text 135) "; return; }
  for ((a=0; a<$OLD_CONSECUTIVE_PORTS; a++)) do
    [ -s ${WORK_DIR}/conf/${CONF_FILES[a]} ] && sed -i "s/\(.*listen_port.*:\)$((OLD_START_PORT+a))/\1$((START_PORT+a))/" ${WORK_DIR}/conf/*
  done
  apply_ports_post "$HY2_OLD" "$(get_hy2_port)"
}

# 方式 2：各协议独立端口（多选协议 → 逐项询问端口 → 校验 → 预览确认 → 应用）
change_independent_port() {
  local -a LETTERS=() PROTOS=() PORTS=() PROTO_IDX=()
  local -A OWNER=()
  local -i i j
  local letter proto port
  for ((i=0; i<${#PROTOCOL_LIST[@]}; i++)); do
    local -a FILES=(${WORK_DIR}/conf/*${NODE_TAG[i]}_inbounds.json)
    [ -s "${FILES[0]}" ] || continue
    port=$(awk -F '[:,]' '/"listen_port"/{gsub(/[[:space:]]/,"",$2); print $2; exit}' "${FILES[0]}")
    [ -n "$port" ] || continue
    letter=$(asc $((i+98)))
    LETTERS+=("$letter"); PROTOS+=("${PROTOCOL_LIST[i]}"); PORTS+=("$port"); PROTO_IDX+=("$i")
    OWNER[$port]="${PROTOCOL_LIST[i]}"
  done
  [ "${#LETTERS[@]}" -eq 0 ] && { info " $(text 135) "; return; }

  # 多选需要修改端口的协议（a = 全部，b.. = 逐协议，留空 = 不修改，顺序 = 输入顺序）
  local MAX_LETTER=$(asc $(( ${#PROTOCOL_LIST[@]} + 97 )))
  local CHOOSE='' SELECTED=()
  hint "\n $(text 162) "
  for ((i=0; i<${#LETTERS[@]}; i++)); do
    local LETTER="${LETTERS[i]}" PROTO="${PROTOS[i]}" PORT="${PORTS[i]}"
    hint " $(text 172) "
  done
  reading "\n $(text 24) " CHOOSE
  if [ -z "$CHOOSE" ]; then
    info " $(text 135) "
    return
  fi
  if [[ "${CHOOSE,,}" =~ ^[aA]$ ]]; then
    SELECTED=("${LETTERS[@]}")
  else
    local FILTERED=$(grep -o . <<< "${CHOOSE,,}" | sed "/[^b-$MAX_LETTER]/d" | awk '!seen[$0]++' | tr -d '\n')
    local TMP=() ch
    while IFS= read -r -n1 ch; do
      [ -n "$ch" ] && [[ " ${LETTERS[*]} " =~ " $ch " ]] && TMP+=("$ch")
    done <<< "$FILTERED"
    SELECTED=("${TMP[@]}")
  fi
  [ "${#SELECTED[@]}" -eq 0 ] && { info " $(text 135) "; return; }

  # 逐协议询问新端口（留空 = 不变；校验：数字范围 / 与他协议重复 / 系统占用，错误即时提示，上限 6 次）
  local -a CHG_LETTERS=() CHG_OLDS=() CHG_NEWS=()
  local chg_letter proto oldport newport conflict new_port err_time
  for ((j=0; j<${#SELECTED[@]}; j++)); do
    chg_letter="${SELECTED[j]}"
    for ((i=0; i<${#LETTERS[@]}; i++)); do
      [ "${LETTERS[i]}" = "$chg_letter" ] && break
    done
    proto="${PROTOS[i]}"; oldport="${PORTS[i]}"
    new_port=''
    err_time=6
    while true; do
      local PROTO="$proto" PORT="$oldport"
      reading " $(text 163) " new_port
      if [ -z "$new_port" ]; then
        newport="$oldport"; break
      fi
      if [[ "$new_port" =~ ^[1-9][0-9]{2,4}$ && "$new_port" -ge "$MIN_PORT" && "$new_port" -le "$MAX_PORT" ]]; then
        conflict="${OWNER[$new_port]-}"
        if [ -n "$conflict" ] && [ "$conflict" != "$proto" ]; then
          local PORT="$new_port" PROTO="$conflict"
          warning " $(text 171) "
          (( err_time-- )) || true
          [ "$err_time" = 0 ] && error "\n $(text 3) \n"
          continue
        fi
        if [ "$new_port" != "$oldport" ] && is_port_in_use "$new_port"; then
          local PORT="$new_port"
          warning " $(text 166) "
          (( err_time-- )) || true
          [ "$err_time" = 0 ] && error "\n $(text 3) \n"
          continue
        fi
        newport="$new_port"; break
      else
        local PORT="$new_port"
        warning " $(text 166) "
        (( err_time-- )) || true
        [ "$err_time" = 0 ] && error "\n $(text 3) \n"
      fi
    done
    [ "$newport" != "$oldport" ] && { unset "OWNER[$oldport]"; OWNER[$newport]="$proto"; }
    [ "$newport" != "$oldport" ] && { CHG_LETTERS+=("$chg_letter"); CHG_OLDS+=("$oldport"); CHG_NEWS+=("$newport"); }
  done

  [ "${#CHG_LETTERS[@]}" -eq 0 ] && { info " $(text 165) "; return; }

  # 变更预览（只列变更项）与确认
  hint "\n $(text 167) "
  for ((j=0; j<${#CHG_LETTERS[@]}; j++)); do
    for ((i=0; i<${#LETTERS[@]}; i++)); do
      [ "${LETTERS[i]}" = "${CHG_LETTERS[j]}" ] && break
    done
    local PROTO="${PROTOS[i]}" OLD="${CHG_OLDS[j]}" NEW="${CHG_NEWS[j]}"
    hint " $(text 169) "
  done
  reading " $(text 168) " PORTS_CONFIRM
  [ "${PORTS_CONFIRM,,}" != 'y' ] && { info " $(text 135) "; return; }

  # 应用（按协议文件替换，避免端口号在其他字段重复出现时误伤）
  local HY2_OLD=$(get_hy2_port)
  for ((j=0; j<${#CHG_LETTERS[@]}; j++)); do
    for ((i=0; i<${#LETTERS[@]}; i++)); do
      [ "${LETTERS[i]}" = "${CHG_LETTERS[j]}" ] && break
    done
    sed -i "/\"listen_port\"/s/[0-9]\+/${CHG_NEWS[j]}/" ${WORK_DIR}/conf/*${NODE_TAG[PROTO_IDX[i]]}_inbounds.json
  done
  apply_ports_post "$HY2_OLD" "$(get_hy2_port)"
}

# 定义 Sing-box 变量
sing-box_variables() {
  STEP_NUM=0
  # 预先用全选协议计算最大总步骤数，用于协议选择提示时显示 (1/?)
  local SAVED_PROTOCOLS=("${INSTALL_PROTOCOLS[@]}")
  INSTALL_PROTOCOLS=(b c d e f g h i j k l m)
  calc_install_steps
  INSTALL_PROTOCOLS=("${SAVED_PROTOCOLS[@]}")

  if grep -qi 'cloudflare' <<< "$ASNORG4$ASNORG6"; then
    if grep -qi 'cloudflare' <<< "$ASNORG6" && [ -n "$WAN4" ] && ! grep -qi 'cloudflare' <<< "$ASNORG4"; then
      SERVER_IP_DEFAULT=$WAN4
    elif grep -qi 'cloudflare' <<< "$ASNORG4" && [ -n "$WAN6" ] && ! grep -qi 'cloudflare' <<< "$ASNORG6"; then
      SERVER_IP_DEFAULT=$WAN6
    else
      local a=6
      until [ -n "$SERVER_IP" ] && is_valid_server_addr "$SERVER_IP"; do
        ((a--)) || true
        [ "$a" = 0 ] && error "\n $(text 3) \n"
        reading "\n $(text 46) " SERVER_IP
      done
    fi
  elif [ -n "$WAN4" ]; then
    SERVER_IP_DEFAULT=$WAN4
  elif [ -n "$WAN6" ]; then
    SERVER_IP_DEFAULT=$WAN6
  fi

  # 选择安装的协议，由于选项 a 为全部协议，所以选项数不是从 a 开始，而是从 b 开始，处理输入：把大写全部变为小写，把不符合的选项去掉，把重复的选项合并
  MAX_CHOOSE_PROTOCOLS=$(asc $(( CONSECUTIVE_PORTS+96+1 )))
  (( STEP_NUM++ )) || true
  if [ -z "$CHOOSE_PROTOCOLS" ]; then
    hint "\n (${STEP_NUM}/${TOTAL_STEPS:-?}) $(text 49) "
    for e in "${!PROTOCOL_LIST[@]}"; do
      hint " $(asc $(( e+98 ))). ${PROTOCOL_LIST[e]} "
    done
    reading "\n $(text 24) " CHOOSE_PROTOCOLS
  fi

  # 对选择协议的输入处理逻辑：先把所有的大写转为小写，并把所有没有去选项剔除掉，最后按输入的次序排序。如果选项为 a(all) 和其他选项并存，将会忽略 a，如 abc 则会处理为 bc
  [[ ! "${CHOOSE_PROTOCOLS,,}" =~ [b-$MAX_CHOOSE_PROTOCOLS] ]] && INSTALL_PROTOCOLS=($(eval echo {b..$MAX_CHOOSE_PROTOCOLS})) || INSTALL_PROTOCOLS=($(grep -o . <<< "$CHOOSE_PROTOCOLS" | sed "/[^b-$MAX_CHOOSE_PROTOCOLS]/d" | awk '!seen[$0]++'))

  # 协议已确定，按实际选择重新计算总步骤数
  calc_install_steps

  # 显示选择协议及其次序，输入开始端口号
  if [ -z "$START_PORT" ]; then
    (( STEP_NUM++ )) || true
    hint "\n $(text 60) "
    for w in "${!INSTALL_PROTOCOLS[@]}"; do
      [ "$w" -ge 9 ] && hint " $(( w+1 )). ${PROTOCOL_LIST[$(($(asc ${INSTALL_PROTOCOLS[w]}) - 98))]} " || hint " $(( w+1 )) . ${PROTOCOL_LIST[$(($(asc ${INSTALL_PROTOCOLS[w]}) - 98))]} "
    done
    input_start_port ${#INSTALL_PROTOCOLS[@]}
  fi

  # 输出模式选择，输入用于订阅的 Nginx 服务端口号， 后台根据选择安装依赖
  if [[ "$IS_SUB" = 'is_sub' || "$IS_ARGO" = 'is_argo' ]]; then
    (( STEP_NUM++ )) || true
    input_nginx_port
  fi

  # 检测本机所有静态 IP 并确认，得到 SERVER_IPS 数组；SERVER_IP 取第一个作为主 IP
  if [ -n "$SERVER_IP" ]; then
    # 已通过 --SERVER_IP / -F 配置文件预设（支持逗号分隔多 IP）
    SERVER_IPS=(${SERVER_IP//,/ })
  else
    detect_all_ips
    # 网卡检测不到 IP 时，退回公网出口 IP
    [ "${#DETECTED_IPS[@]}" -eq 0 ] && [ -n "$WAN4" ] && DETECTED_IPS+=("$WAN4")
    [ "${#DETECTED_IPS[@]}" -eq 0 ] && [ -n "$WAN6" ] && DETECTED_IPS+=("$WAN6")
    if [[ "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' || "$IS_FAST_INSTALL" = 'is_fast_install' ]]; then
      SERVER_IPS=("${DETECTED_IPS[@]}")
    else
      (( STEP_NUM++ )) || true
      confirm_server_ips
    fi
  fi
  [ "${#SERVER_IPS[@]}" -eq 0 ] && error " $(text 47) "
  SERVER_IP=${SERVER_IPS[0]} && WS_SERVER_IP_SHOW=$SERVER_IP

  # 根据 IPv4 和 IPv6 的网络状态，使不同的 DNS 策略
  command -v ping >/dev/null 2>&1 && for i in {1..3}; do
    ping -c 1 -W 1 "151.101.1.91" &>/dev/null && local IS_IPV4=is_ipv4 && break
  done

  if command -v ping6 >/dev/null 2>&1; then
    for i in {1..3}; do
      ping6 -c 1 -W 1 "2a04:4e42:200::347" &>/dev/null && local IS_IPV6=is_ipv6 && break
    done
  elif command -v ping >/dev/null 2>&1; then
    for i in {1..3}; do
      ping -c 1 -W 1 "2a04:4e42:200::347" &>/dev/null && local IS_IPV6=is_ipv6 && break
    done
  fi

  case "${IS_IPV4}@${IS_IPV6}" in
    is_ipv4@is_ipv6)
      STRATEGY=prefer_ipv4
      ;;
    is_ipv4@)
      STRATEGY=ipv4_only
      ;;
    @is_ipv6)
      STRATEGY=ipv6_only
      ;;
    *)
      STRATEGY=prefer_ipv4
      ;;
  esac

  # 检测是否解锁 chatGPT：按服务器地址类型决定检测栈；域名（NAT 动态地址）交由 wget 按系统默认解析，避免域名被误判为 IPv6 栈
  CHATGPT_OUT=warp-ep
  if [[ "$SERVER_IP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    local CHATGPT_STACK='-4'
  elif [[ "$SERVER_IP" =~ ^[0-9a-fA-F:]+$ && "$SERVER_IP" =~ : ]]; then
    local CHATGPT_STACK='-6'
  else
    local CHATGPT_STACK=''
  fi
  [ "$(check_chatgpt $CHATGPT_STACK)" = 'unlock' ] && CHATGPT_OUT=direct

  # 如果选择有 b j k 这些 reality 协议，自定义 reality 公私钥，如果没有则自动生成
  if [ "$NONINTERACTIVE_INSTALL" != 'noninteractive_install' ] && [[ "${INSTALL_PROTOCOLS[@]}" =~ 'b'|'j'|'k' ]]; then
    (( STEP_NUM++ )) || true
    input_reality_key
  fi

  # 如选择有 c. hysteria2 时，先选择 Realm / WARP，再选择是否使用端口跳跃。
  # 这三项属于 Hysteria2 子选项，不计入安装总步骤，也不显示步骤编号。
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ 'c' ]]; then
    # Realm 与端口跳跃互斥：先提示；开启 Realm 后跳过端口跳跃交互
    hint "\n $(text 186) \n"
    input_hy2_realm
    local _SAVED_TOTAL_STEPS="$TOTAL_STEPS"
    TOTAL_STEPS=''
    [ "$IS_HY2_REALM" != 'is_hy2_realm' ] && input_hopping_port
    TOTAL_STEPS="$_SAVED_TOTAL_STEPS"
  fi

  # 如选择有 h. vmess + ws 或 i. vless + ws 时，先检测是否有支持的 http 端口可用，如有则要求输入域名和 cdn
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ 'h' ]]; then
    if [ "$IS_ARGO" = 'is_argo' ]; then
      if [ "$ARGO_READY" != 'argo_ready' ]; then
        (( STEP_NUM++ )) || true
        input_argo_auth is_install
      fi
      local ARGO_READY=argo_ready
    else
      local DOMAIN_ERROR_TIME=5
      until [ -n "$VMESS_HOST_DOMAIN" ]; do
        (( DOMAIN_ERROR_TIME-- )) || true
        [ "$DOMAIN_ERROR_TIME" != 0 ] && TYPE=VMESS && reading "\n $(text 50) " VMESS_HOST_DOMAIN || error "\n $(text 3) \n"
      done
    fi
  fi

  if [[ "${INSTALL_PROTOCOLS[@]}" =~ 'i' ]]; then
    if [ "$IS_ARGO" = 'is_argo' ]; then
      if [ "$ARGO_READY" != 'argo_ready' ]; then
        (( STEP_NUM++ )) || true
        input_argo_auth is_install
      fi
      local ARGO_READY=argo_ready
    else
      local DOMAIN_ERROR_TIME=5
      until [ -n "$VLESS_HOST_DOMAIN" ]; do
        (( DOMAIN_ERROR_TIME-- )) || true
        [ "$DOMAIN_ERROR_TIME" != 0 ] && TYPE=VLESS && reading "\n $(text 50) " VLESS_HOST_DOMAIN || error "\n $(text 3) \n"
      done
    fi
  fi

  # 选择或者输入 cdn
  if [[ -z "$CDN" && -n "${VMESS_HOST_DOMAIN}${VLESS_HOST_DOMAIN}${ARGO_READY}" ]]; then
    (( STEP_NUM++ )) || true
    input_cdn
  fi

  # 确认 UUID
  input_uuid

  # 输入节点名，以系统的 hostname 作为默认
  input_node_name
}

check_dependencies() {
  local DEPS=() DEPS_CHECK=() DEPS_INSTALL=()

  # 1. Alpine 特有处理：检查 BusyBox wget，设置 IS_PREFER_GO
  if [ "$SYSTEM" = 'Alpine' ]; then
    IS_PREFER_GO=true
    local CHECK_WGET=$(wget 2>&1 | sed -n 1p)
    grep -qi 'busybox' <<< "$CHECK_WGET" && DEPS+=("wget")

    DEPS_CHECK+=("bash" "rc-update")
    DEPS_INSTALL+=("bash" "openrc")
  else
    # 非 Alpine 系统，检查 systemd-resolved 状态，用于 DNS 配置里的 prefer_go 字段
    command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet systemd-resolved && IS_PREFER_GO=false || IS_PREFER_GO=true
  fi

  # 2. 基础通用依赖（不含防火墙，防火墙仅端口跳跃时按需安装）
  DEPS_CHECK+=("wget" "tar" "ss"  "ip"        "bash" "openssl" "ping")
  DEPS_INSTALL+=("wget" "tar" "iproute2" "iproute2" "bash" "openssl" "iputils-ping")

  [ "$SYSTEM" != 'Alpine' ] && DEPS_CHECK+=("systemctl") && DEPS_INSTALL+=("systemctl")

  # CentOS7 需要 epel-release
  [ "$SYSTEM" = 'CentOS' ] && [ "$IS_CENTOS" = 'CentOS7' ] && \
    yum repolist 2>/dev/null | grep -q epel || { [ "$SYSTEM" = 'CentOS' ] && [ "$IS_CENTOS" = 'CentOS7' ] && DEPS+=("epel-release"); }

  for g in "${!DEPS_CHECK[@]}"; do
    ! command -v "${DEPS_CHECK[g]}" >/dev/null 2>&1 && DEPS+=("${DEPS_INSTALL[g]}")
  done

  # 3. 去重并安装
  DEPS=($(printf "%s\n" "${DEPS[@]}" | sort -u))
  if [ "${#DEPS[@]}" -gt 0 ]; then
    info "\n $(text 7) $(sed "s/ /,&/g" <<< "${DEPS[*]}") \n"
    [[ ! "$SYSTEM" =~ Alpine|CentOS ]] && ${PACKAGE_UPDATE[int]} >/dev/null 2>&1
    ${PACKAGE_INSTALL[int]} "${DEPS[@]}" >/dev/null 2>&1
  else
    info "\n $(text 8) \n"
  fi

  # 4. 对于 Alpine 系统，确保 OpenRC 服务已启动
  if [ "$SYSTEM" = 'Alpine' ]; then
    if ! rc-service --list | grep -q "^openrc"; then
      rc-update add openrc boot >/dev/null 2>&1
      rc-service openrc start >/dev/null 2>&1
    fi
  fi
}

# 生成 UFW PortHopping 备注
add_port_hopping_ufw_rules() {
  local PORT_HOPPING_START=$1
  local PORT_HOPPING_END=$2
  local PORT_HOPPING_TARGET=$3
  local TARGET_PORT="$3"
  local COMMENT="Sing-box Family Bucket UFW NAT ${PORT_HOPPING_START}:${PORT_HOPPING_END} -> ${TARGET_PORT}"

  [ -z "$PORT_HOPPING_START" ] && return 1
  [ -z "$PORT_HOPPING_END" ] && return 1
  [ -z "$TARGET_PORT" ] && return 1

  local UFW_BEFORE_RULES='/etc/ufw/before.rules'
  local UFW_BEFORE6_RULES='/etc/ufw/before6.rules'
  local UFW_IPV4_BLOCK_BEGIN="# ${COMMENT} IPv4 BEGIN"
  local UFW_IPV4_BLOCK_END="# ${COMMENT} IPv4 END"
  local UFW_IPV6_BLOCK_BEGIN="# ${COMMENT} IPv6 BEGIN"
  local UFW_IPV6_BLOCK_END="# ${COMMENT} IPv6 END"

  # 先清理所有历史残留规则，确保文件和 numbered 规则都干净
  del_port_hopping_ufw_rules >/dev/null 2>&1

  # 注意：这里必须用 TARGET_PORT，不能再用可能被下游函数改掉的 PORT_HOPPING_TARGET
  add_port_hopping_ufw_block "$UFW_BEFORE_RULES"  "$UFW_IPV4_BLOCK_BEGIN" "$UFW_IPV4_BLOCK_END" "$PORT_HOPPING_START" "$PORT_HOPPING_END" "$TARGET_PORT" "$COMMENT" || return 1
  add_port_hopping_ufw_block "$UFW_BEFORE6_RULES" "$UFW_IPV6_BLOCK_BEGIN" "$UFW_IPV6_BLOCK_END" "$PORT_HOPPING_START" "$PORT_HOPPING_END" "$TARGET_PORT" "$COMMENT" || return 1

  ufw delete allow ${PORT_HOPPING_START}:${PORT_HOPPING_END}/udp >/dev/null 2>&1 || true
  ufw allow ${PORT_HOPPING_START}:${PORT_HOPPING_END}/udp comment "$COMMENT" >/dev/null 2>&1 || return 1
  ufw reload >/dev/null 2>&1 || return 1

  [ "$(ufw status 2>/dev/null | awk '/^Status/{print $NF; exit}')" != 'active' ] && warning "\n $(text 145) \n"

  return 0
}

# 向指定的 UFW 规则文件写入 PortHopping NAT 规则块
add_port_hopping_ufw_block() {
  local RULES_FILE=$1
  local BLOCK_BEGIN=$2
  local BLOCK_END=$3
  local PORT_HOPPING_START=$4
  local PORT_HOPPING_END=$5
  local PORT_HOPPING_TARGET=$6
  local COMMENT=$7

  [ ! -e "$RULES_FILE" ] && return 0
  [ -z "$PORT_HOPPING_START" ] && return 1
  [ -z "$PORT_HOPPING_END" ] && return 1
  [ -z "$PORT_HOPPING_TARGET" ] && return 1
  [ -z "$COMMENT" ] && return 1

  awk \
    -v begin="$BLOCK_BEGIN" \
    -v end="$BLOCK_END" \
    -v start="$PORT_HOPPING_START" \
    -v finish="$PORT_HOPPING_END" \
    -v target="$PORT_HOPPING_TARGET" \
    -v comment="$COMMENT" '
    BEGIN { inserted=0 }
    {
      if ($0 ~ /^\*filter/ && inserted==0) {
        print begin
        print "*nat"
        print ":PREROUTING ACCEPT [0:0]"
        print "-A PREROUTING -p udp --dport " start ":" finish " -m comment --comment \"" comment "\" -j DNAT --to-destination :" target
        print "COMMIT"
        print end
        inserted=1
      }
      print
    }
    END {
      if (inserted==0) {
        print begin
        print "*nat"
        print ":PREROUTING ACCEPT [0:0]"
        print "-A PREROUTING -p udp --dport " start ":" finish " -m comment --comment \"" comment "\" -j DNAT --to-destination :" target
        print "COMMIT"
        print end
      }
    }
  ' "$RULES_FILE" > "${TEMP_DIR}/$(basename "$RULES_FILE")" && mv "${TEMP_DIR}/$(basename "$RULES_FILE")" "$RULES_FILE"
}

# 删除指定 UFW 规则文件中的 PortHopping NAT 规则块
del_port_hopping_ufw_block() {
  local RULES_FILE=$1
  local IP_VERSION=$2
  local TEMP_RULES_FILE

  [ ! -e "$RULES_FILE" ] && return 0

  TEMP_RULES_FILE="${TEMP_DIR}/$(basename "$RULES_FILE")"

  awk -v ip_version="$IP_VERSION" '
    BEGIN { in_block=0 }
    {
      if ($0 ~ "^# Sing-box Family Bucket UFW NAT .* " ip_version " BEGIN$") {
        in_block=1
        next
      }
      if (in_block==1 && $0 ~ "^# Sing-box Family Bucket UFW NAT .* " ip_version " END$") {
        in_block=0
        next
      }
      if (in_block==0) print
    }
  ' "$RULES_FILE" > "$TEMP_RULES_FILE" && mv "$TEMP_RULES_FILE" "$RULES_FILE"
}

# 删除 UFW PortHopping NAT 规则
del_port_hopping_ufw_rules() {
  local UFW_BEFORE_RULES='/etc/ufw/before.rules'
  local UFW_BEFORE6_RULES='/etc/ufw/before6.rules'
  local COMMENT_PREFIX='Sing-box Family Bucket UFW NAT'
  local RULE_NUM
  local OLD_START OLD_END

  check_port_hopping_ufw_rules
  OLD_START="$PORT_HOPPING_START"
  OLD_END="$PORT_HOPPING_END"

  del_port_hopping_ufw_block "$UFW_BEFORE_RULES" "IPv4" >/dev/null 2>&1
  del_port_hopping_ufw_block "$UFW_BEFORE6_RULES" "IPv6" >/dev/null 2>&1

  if [ -n "$OLD_START" ] && [ -n "$OLD_END" ]; then
    ufw delete allow ${OLD_START}:${OLD_END}/udp >/dev/null 2>&1 || true
  fi

  while read -r RULE_NUM; do
    [ -n "$RULE_NUM" ] && ufw --force delete "$RULE_NUM" >/dev/null 2>&1 || true
  done < <(
    ufw status numbered 2>/dev/null | \
    grep "$COMMENT_PREFIX" | \
    awk -F'[][]' '{print $2}' | sort -rn
  )

  ufw reload >/dev/null 2>&1 || return 1

  unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE
  return 0
}

# 检查 UFW PortHopping NAT 规则
check_port_hopping_ufw_rules() {
  unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE
  local DETECTED_TARGET
  local UFW_BEFORE_RULES='/etc/ufw/before.rules'
  local UFW_BEFORE6_RULES='/etc/ufw/before6.rules'
  local UFW_RULE

  DETECTED_TARGET=$(awk -F '[:,]' '/"listen_port"/{gsub(/[[:space:]]/, "", $2); print $2; exit}' ${WORK_DIR}/conf/*${NODE_TAG[1]}_inbounds.json 2>/dev/null)

  if [ -s "$UFW_BEFORE_RULES" ]; then
    UFW_RULE=$(awk '
      /Sing-box Family Bucket UFW NAT .* IPv4 BEGIN/ { in_block=1; next }
      /Sing-box Family Bucket UFW NAT .* IPv4 END/   { in_block=0 }
      in_block && /-A PREROUTING -p udp/ { print; exit }
    ' "$UFW_BEFORE_RULES")
  fi

  if [ -z "$UFW_RULE" ] && [ -s "$UFW_BEFORE6_RULES" ]; then
    UFW_RULE=$(awk '
      /Sing-box Family Bucket UFW NAT .* IPv6 BEGIN/ { in_block=1; next }
      /Sing-box Family Bucket UFW NAT .* IPv6 END/   { in_block=0 }
      in_block && /-A PREROUTING -p udp/ { print; exit }
    ' "$UFW_BEFORE6_RULES")
  fi

  [ -z "$UFW_RULE" ] && {
    PORT_HOPPING_TARGET="$DETECTED_TARGET"
    return 0
  }

  if [[ "$UFW_RULE" =~ --dport[[:space:]]+([0-9]+):([0-9]+) ]]; then
    PORT_HOPPING_START="${BASH_REMATCH[1]}"
    PORT_HOPPING_END="${BASH_REMATCH[2]}"
    HY2_PORT_HOPPING_RANGE="${PORT_HOPPING_START}:${PORT_HOPPING_END}"
  fi

  if [[ "$UFW_RULE" =~ --to-destination[[:space:]]+:([0-9]+) ]]; then
    PORT_HOPPING_TARGET="${BASH_REMATCH[1]}"
  else
    PORT_HOPPING_TARGET="$DETECTED_TARGET"
  fi
}

# 检测防火墙后端
check_firewall_backend() {
  local UFW_STATUS

  if command -v ufw >/dev/null 2>&1; then
    UFW_STATUS=$(ufw status 2>/dev/null | awk '/^Status/{print $NF; exit}')
    [ "$UFW_STATUS" = 'active' ] && {
      echo 'ufw'
      return
    }
  fi

  if [ "$SYSTEM" = 'Alpine' ]; then
    echo 'alpine-iptables'
  elif command -v firewall-cmd >/dev/null 2>&1 || [ "$SYSTEM" = 'CentOS' ]; then
    echo 'firewalld'
  else
    echo 'iptables'
  fi
}

# 兼容旧调用
check_port_hopping_firewall() {
  check_firewall_backend
}

# 初始化防火墙状态目录
init_firewall_state_dir() {
  [ ! -d "$FIREWALL_STATE_DIR" ] && mkdir -p "$FIREWALL_STATE_DIR"
}

# 读取上一次由脚本管理的普通端口规则
append_unique_port() {
  local ARRAY_NAME=$1
  local PORT=$2
  local -n ARRAY_REF="$ARRAY_NAME"

  [ -z "$PORT" ] && return 0
  [[ ! "$PORT" =~ ^[0-9]+$ ]] && return 0

  local ITEM
  for ITEM in "${ARRAY_REF[@]}"; do
    [ "$ITEM" = "$PORT" ] && return 0
  done

  ARRAY_REF+=("$PORT")
}

# UFW 普通端口规则备注
service_port_ufw_comment() {
  local PROTO=$1
  local PORT=$2
  echo "Sing-box Family Bucket UFW PORT ${PROTO} ${PORT}"
}

# 添加 UFW 普通端口规则
add_service_port_rule_ufw() {
  local PROTO=$1
  local PORT=$2
  local COMMENT
  COMMENT=$(service_port_ufw_comment "$PROTO" "$PORT")

  [ -z "$PROTO" ] || [ -z "$PORT" ] && return 1
  ufw allow ${PORT}/${PROTO} comment "$COMMENT" >/dev/null 2>&1
}

# 清理所有由脚本管理的 UFW 普通端口规则
purge_service_port_rules_ufw() {
  local RULE_NUM
  local COMMENT_PREFIX='Sing-box Family Bucket UFW PORT'

  while read -r RULE_NUM; do
    [ -n "$RULE_NUM" ] && ufw --force delete "$RULE_NUM" >/dev/null 2>&1 || true
  done < <(
    ufw status numbered 2>/dev/null | \
    grep "$COMMENT_PREFIX" | \
    awk -F'[][]' '{print $2}' | sort -rn
  )

  ufw reload >/dev/null 2>&1 || true
}

# 添加 firewalld 普通端口规则
add_service_port_rule_firewalld() {
  local PROTO=$1
  local PORT=$2
  [ -z "$PROTO" ] || [ -z "$PORT" ] && return 1
  firewall-cmd --zone=public --add-port=${PORT}/${PROTO} --permanent >/dev/null 2>&1
}

# 删除 firewalld 普通端口规则
del_service_port_rule_firewalld() {
  local PROTO=$1
  local PORT=$2
  [ -z "$PROTO" ] || [ -z "$PORT" ] && return 0
  firewall-cmd --zone=public --remove-port=${PORT}/${PROTO} --permanent >/dev/null 2>&1
}

# iptables 普通端口规则备注
add_service_port_rule_iptables() {
  local PROTO=$1
  local PORT=$2
  local COMMENT="Sing-box Family Bucket PORT ${PROTO} ${PORT}"

  [ -z "$PROTO" ] || [ -z "$PORT" ] && return 1

  iptables -C INPUT -p ${PROTO} --dport ${PORT} -m comment --comment "$COMMENT" -j ACCEPT >/dev/null 2>&1 || \
  iptables -A INPUT -p ${PROTO} --dport ${PORT} -m comment --comment "$COMMENT" -j ACCEPT >/dev/null 2>&1

  ip6tables -C INPUT -p ${PROTO} --dport ${PORT} -m comment --comment "$COMMENT" -j ACCEPT >/dev/null 2>&1 || \
  ip6tables -A INPUT -p ${PROTO} --dport ${PORT} -m comment --comment "$COMMENT" -j ACCEPT >/dev/null 2>&1
}

# 删除 iptables 普通端口规则
del_service_port_rule_iptables() {
  local PROTO=$1
  local PORT=$2
  local COMMENT="Sing-box Family Bucket PORT ${PROTO} ${PORT}"

  [ -z "$PROTO" ] || [ -z "$PORT" ] && return 0

  iptables -D INPUT -p ${PROTO} --dport ${PORT} -m comment --comment "$COMMENT" -j ACCEPT >/dev/null 2>&1 || true
  ip6tables -D INPUT -p ${PROTO} --dport ${PORT} -m comment --comment "$COMMENT" -j ACCEPT >/dev/null 2>&1 || true
}

# 按后端保存 / 重载防火墙规则
reload_or_save_firewall_rules() {
  local FW_BACKEND
  FW_BACKEND=$(check_firewall_backend)

  case "$FW_BACKEND" in
    ufw )
      ufw reload >/dev/null 2>&1 || true
      ;;
    firewalld )
      firewall-cmd --reload >/dev/null 2>&1 || true
      ;;
    alpine-iptables )
      rc-service iptables save >/dev/null 2>&1 || true
      rc-service ip6tables save >/dev/null 2>&1 || true
      ;;
    * )
      [ "$(systemctl is-active netfilter-persistent 2>/dev/null)" = 'active' ] && netfilter-persistent save >/dev/null 2>&1 || true
      ;;
  esac
}

# 清理上一次由脚本管理的普通端口规则
purge_service_firewall_rules() {
  local FW_BACKEND
  FW_BACKEND=$(check_firewall_backend)

  init_firewall_state_dir
  MANAGED_TCP_PORTS=()
  MANAGED_UDP_PORTS=()

  [ ! -s "$SERVICE_FIREWALL_STATE_FILE" ] || while read -r PROTO PORT; do
    case "$PROTO" in
      tcp ) MANAGED_TCP_PORTS+=("$PORT") ;;
      udp ) MANAGED_UDP_PORTS+=("$PORT") ;;
    esac
  done < "$SERVICE_FIREWALL_STATE_FILE"

  case "$FW_BACKEND" in
    ufw )
      purge_service_port_rules_ufw
      ;;
    firewalld )
      local PORT
      for PORT in "${MANAGED_TCP_PORTS[@]}"; do
        del_service_port_rule_firewalld tcp "$PORT"
      done
      for PORT in "${MANAGED_UDP_PORTS[@]}"; do
        del_service_port_rule_firewalld udp "$PORT"
      done
      ;;
    alpine-iptables|iptables )
      local PORT
      for PORT in "${MANAGED_TCP_PORTS[@]}"; do
        del_service_port_rule_iptables tcp "$PORT"
      done
      for PORT in "${MANAGED_UDP_PORTS[@]}"; do
        del_service_port_rule_iptables udp "$PORT"
      done
      ;;
  esac

  : > "$SERVICE_FIREWALL_STATE_FILE"
  reload_or_save_firewall_rules
}

# 同步普通服务端口规则
# 同步所有防火墙规则
sync_firewall_rules() {
  local FW_BACKEND
  local PORT
  local HY2_FILE="${WORK_DIR}/conf/*${NODE_TAG[1]}_inbounds.json"
  local HY2_TARGET DESIRED_START DESIRED_END
  local EXISTING_START EXISTING_END EXISTING_TARGET
  local FILE BASENAME NGINX_PORT HAS_NGINX=false

  EXPOSED_TCP_PORTS=()
  EXPOSED_UDP_PORTS=()

  if [ -s "${WORK_DIR}/nginx.conf" ]; then
    HAS_NGINX=true
    NGINX_PORT=$(awk '
      /listen[[:space:]]+[0-9]+[[:space:]]*;/ && $2 !~ /^\[/ {
        gsub(/;/, "", $2)
        print $2
        exit
      }
    ' "${WORK_DIR}/nginx.conf")
    append_unique_port EXPOSED_TCP_PORTS "$NGINX_PORT"
  fi

  for FILE in ${WORK_DIR}/conf/*_inbounds.json; do
    [ ! -s "$FILE" ] && continue
    BASENAME=$(basename "$FILE")
    PORT=$(awk -F '[:,]' '/"listen_port"/{gsub(/[[:space:]]/, "", $2); print $2; exit}' "$FILE")
    [ -z "$PORT" ] && continue

    case "$BASENAME" in
      *hysteria2_inbounds.json|*tuic_inbounds.json )
        append_unique_port EXPOSED_UDP_PORTS "$PORT"
        ;;
      *naive_inbounds.json )
        append_unique_port EXPOSED_TCP_PORTS "$PORT"
        append_unique_port EXPOSED_UDP_PORTS "$PORT"
        ;;
      *vmess-ws_inbounds.json|*vless-ws-tls_inbounds.json )
        [ "$HAS_NGINX" = false ] && append_unique_port EXPOSED_TCP_PORTS "$PORT"
        ;;
      * )
        append_unique_port EXPOSED_TCP_PORTS "$PORT"
        ;;
    esac
  done

  FW_BACKEND=$(check_firewall_backend)

  init_firewall_state_dir
  MANAGED_TCP_PORTS=()
  MANAGED_UDP_PORTS=()
  if [ -s "$SERVICE_FIREWALL_STATE_FILE" ]; then
    while read -r PROTO PORT; do
      case "$PROTO" in
        tcp ) MANAGED_TCP_PORTS+=("$PORT") ;;
        udp ) MANAGED_UDP_PORTS+=("$PORT") ;;
      esac
    done < "$SERVICE_FIREWALL_STATE_FILE"
  fi

  case "$FW_BACKEND" in
    ufw )
      purge_service_port_rules_ufw
      ;;
    firewalld )
      for PORT in "${MANAGED_TCP_PORTS[@]}"; do
        del_service_port_rule_firewalld tcp "$PORT"
      done
      for PORT in "${MANAGED_UDP_PORTS[@]}"; do
        del_service_port_rule_firewalld udp "$PORT"
      done
      ;;
    alpine-iptables|iptables )
      for PORT in "${MANAGED_TCP_PORTS[@]}"; do
        del_service_port_rule_iptables tcp "$PORT"
      done
      for PORT in "${MANAGED_UDP_PORTS[@]}"; do
        del_service_port_rule_iptables udp "$PORT"
      done
      ;;
  esac

  : > "$SERVICE_FIREWALL_STATE_FILE"
  reload_or_save_firewall_rules

  case "$FW_BACKEND" in
    ufw )
      for PORT in "${EXPOSED_TCP_PORTS[@]}"; do
        add_service_port_rule_ufw tcp "$PORT"
      done
      for PORT in "${EXPOSED_UDP_PORTS[@]}"; do
        add_service_port_rule_ufw udp "$PORT"
      done
      ;;
    firewalld )
      for PORT in "${EXPOSED_TCP_PORTS[@]}"; do
        add_service_port_rule_firewalld tcp "$PORT"
      done
      for PORT in "${EXPOSED_UDP_PORTS[@]}"; do
        add_service_port_rule_firewalld udp "$PORT"
      done
      ;;
    alpine-iptables|iptables )
      for PORT in "${EXPOSED_TCP_PORTS[@]}"; do
        add_service_port_rule_iptables tcp "$PORT"
      done
      for PORT in "${EXPOSED_UDP_PORTS[@]}"; do
        add_service_port_rule_iptables udp "$PORT"
      done
      ;;
  esac

  : > "$SERVICE_FIREWALL_STATE_FILE"
  for PORT in "${EXPOSED_TCP_PORTS[@]}"; do
    [ -n "$PORT" ] && echo "tcp $PORT" >> "$SERVICE_FIREWALL_STATE_FILE"
  done
  for PORT in "${EXPOSED_UDP_PORTS[@]}"; do
    [ -n "$PORT" ] && echo "udp $PORT" >> "$SERVICE_FIREWALL_STATE_FILE"
  done
  reload_or_save_firewall_rules

  HY2_TARGET=$(awk -F '[:,]' '/"listen_port"/{gsub(/[[:space:]]/, "", $2); print $2; exit}' ${HY2_FILE} 2>/dev/null)

  check_port_hopping_nat
  EXISTING_START="$PORT_HOPPING_START"
  EXISTING_END="$PORT_HOPPING_END"
  EXISTING_TARGET="$PORT_HOPPING_TARGET"

  DESIRED_START="${PORT_HOPPING_START:-$EXISTING_START}"
  DESIRED_END="${PORT_HOPPING_END:-$EXISTING_END}"

  if [ -z "$HY2_TARGET" ]; then
    [ -n "$EXISTING_START" ] && [ -n "$EXISTING_END" ] && del_port_hopping_nat
    unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE PORT_HOPPING_TARGET
    return 0
  fi

  if [ -z "$DESIRED_START" ] || [ -z "$DESIRED_END" ]; then
    [ -n "$EXISTING_START" ] && [ -n "$EXISTING_END" ] && del_port_hopping_nat
    unset PORT_HOPPING_START PORT_HOPPING_END HY2_PORT_HOPPING_RANGE
    PORT_HOPPING_TARGET="$HY2_TARGET"
    return 0
  fi

  if [ "$EXISTING_START" != "$DESIRED_START" ] ||      [ "$EXISTING_END" != "$DESIRED_END" ] ||      [ "$EXISTING_TARGET" != "$HY2_TARGET" ]; then
    [ -n "$EXISTING_START" ] && [ -n "$EXISTING_END" ] && del_port_hopping_nat
    PORT_HOPPING_START="$DESIRED_START"
    PORT_HOPPING_END="$DESIRED_END"
    HY2_PORT_HOPPING_RANGE="${DESIRED_START}:${DESIRED_END}"
    PORT_HOPPING_TARGET="$HY2_TARGET"
    add_port_hopping_nat "$PORT_HOPPING_START" "$PORT_HOPPING_END" "$PORT_HOPPING_TARGET"
  fi
}
export_argo_json_file() {
  local FILE_PATH=$1
  [[ -z "$PORT_NGINX" && -s ${WORK_DIR}/nginx.conf ]] && local PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf)
  [ ! -s $FILE_PATH/tunnel.json ] && echo $ARGO_JSON > $FILE_PATH/tunnel.json
  [ ! -s $FILE_PATH/tunnel.yml ] && cat > $FILE_PATH/tunnel.yml << EOF
tunnel: $(awk -F '"' '{print $12}' <<< "$ARGO_JSON")
credentials-file: ${WORK_DIR}/tunnel.json

ingress:
  - hostname: ${ARGO_DOMAIN}
    service: http://localhost:${PORT_NGINX}
  - service: http_status:404
EOF
}

# 生成自签证书，区分使用 IPv4 / IPv6 / 域名
# 默认同时更新 cert.pem(36500天) 和 cert_200.pem(200天)
# 传参 naive_only 时，仅检测 cert_200.pem 是否缺失 / 过期 / SNI 不一致，符合条件才更新
ssl_certificate() {
  local TLS_SERVER="$1"
  local CERT_MODE="$2"
  local CERT_200_FILE="${WORK_DIR}/cert/cert_200.pem"
  local CERT_200_SNI

  [ ! -d ${WORK_DIR}/cert ] && mkdir -p ${WORK_DIR}/cert

  if [ "$CERT_MODE" != 'naive_only' ]; then
    openssl ecparam -genkey -name prime256v1 -out ${WORK_DIR}/cert/private.key
  elif [ ! -s ${WORK_DIR}/cert/private.key ] || [ ! -s ${WORK_DIR}/cert/cert.pem ]; then
    CERT_MODE=''
    openssl ecparam -genkey -name prime256v1 -out ${WORK_DIR}/cert/private.key
  fi

  cat > ${WORK_DIR}/cert/cert.conf << EOF
[req]
distinguished_name = req_distinguished_name
x509_extensions = v3_req
prompt = no

[req_distinguished_name]
CN = $(awk -F . '{print $(NF-1)"."$NF}' <<< "$TLS_SERVER")

[v3_req]
subjectAltName = @alt_names

[alt_names]
DNS = ${TLS_SERVER}
EOF

  if [ "$CERT_MODE" != 'naive_only' ]; then
    openssl req -new -x509 -days 36500 -key ${WORK_DIR}/cert/private.key -out ${WORK_DIR}/cert/cert.pem -config ${WORK_DIR}/cert/cert.conf -extensions v3_req
    openssl req -new -x509 -days 200 -key ${WORK_DIR}/cert/private.key -out ${WORK_DIR}/cert/cert_200.pem -config ${WORK_DIR}/cert/cert.conf -extensions v3_req
  else
    CERT_200_SNI=$(openssl x509 -noout -ext subjectAltName -in "$CERT_200_FILE" 2>/dev/null | awk -F 'DNS:' '/DNS:/{gsub(/,.*/, "", $2); print $2}')
    if [ ! -s "$CERT_200_FILE" ] || ! openssl x509 -checkend 0 -noout -in "$CERT_200_FILE" >/dev/null 2>&1 || [ "$CERT_200_SNI" != "$TLS_SERVER" ]; then
      openssl req -new -x509 -days 200 -key ${WORK_DIR}/cert/private.key -out ${WORK_DIR}/cert/cert_200.pem -config ${WORK_DIR}/cert/cert.conf -extensions v3_req
    fi
  fi

  rm -f ${WORK_DIR}/cert/cert.conf
}

# Nginx 配置文件
export_nginx_conf_file() {
  [ "$IS_SUB" = 'is_sub' ] && ensure_subscribe_token
  # 在添加协议，需要用到 nginx 的时候，先检测是否已经安装
  if ! command -v nginx >/dev/null 2>&1; then
    info "\n $(text 7) nginx"
    ${PACKAGE_INSTALL[int]} nginx >/dev/null 2>&1
  fi

  NGINX_CONF="user  root;
worker_processes  auto;

error_log  /dev/null;
pid        /var/run/nginx.pid;

events {
    worker_connections  1024;
}

http {
"
  [ "$IS_SUB" = 'is_sub' ] && ! is_strict_multi_user_mode && NGINX_CONF+="
  map \$http_user_agent \$path1 {
    default                    /;               # 默认路径
    ~*v2rayN                   /v2rayn;         # 匹配 V2rayN 客户端
    ~*clash                    /clash;          # 匹配 Clash 客户端
    ~*Throne|Neko              /throne;         # 匹配 Throne / Neko 客户端
    ~*ShadowRocket             /shadowrocket;   # 匹配 ShadowRocket 客户端
    ~*SFM|SFI|SFA              /sing-box;       # 匹配 Sing-box 官方客户端
#   ~*Chrome|Firefox|Mozilla   /;               # 添加更多的分流规则
  }
  map \$http_user_agent \$path2 {
    default                    /;               # 默认路径
    ~*v2rayN                   /v2rayn;         # 匹配 V2rayN 客户端
    ~*clash                    /clash2;         # 匹配 Clash 客户端
    ~*Throne|Neko              /throne;         # 匹配 Throne / Neko 客户端
    ~*ShadowRocket             /shadowrocket;   # 匹配 ShadowRocket 客户端
    ~*SFM|SFI|SFA              /sing-box;       # 匹配 Sing-box 官方客户端
#   ~*Chrome|Firefox|Mozilla   /;               # 添加更多的分流规则
  }"

  [ "$IS_SUB" = 'is_sub' ] && NGINX_CONF+="
    include       /etc/nginx/mime.types;
    default_type  application/octet-stream;

    log_format  main  '\$remote_addr - \$remote_user [\$time_local] "\$request" '
                      '\$status \$body_bytes_sent "\$http_referer" '
                      '"\$http_user_agent" "\$http_x_forwarded_for"';
"

  NGINX_CONF+="
    access_log  /dev/null;

    sendfile        on;
    #tcp_nopush     on;

    keepalive_timeout  65;

    #gzip  on;

    #include /etc/nginx/conf.d/*.conf;

  server {
    listen $PORT_NGINX ;  # ipv4
    listen [::]:$PORT_NGINX ;  # ipv6
    server_name localhost;
"

  [[ -n "$PORT_VMESS_WS" && "$IS_ARGO" = 'is_argo' ]] && NGINX_CONF+="
    # 反代 sing-box vmess websocket
    location /${UUID_CONFIRM}-vmess {
      if (\$http_upgrade != "websocket") {
         return 404;
      }
      proxy_pass                          http://127.0.0.1:${PORT_VMESS_WS};
      proxy_http_version                  1.1;
      proxy_set_header Upgrade            \$http_upgrade;
      proxy_set_header Connection         "upgrade";
      proxy_set_header X-Real-IP          \$remote_addr;
      proxy_set_header X-Forwarded-For    \$proxy_add_x_forwarded_for;
      proxy_set_header Host               \$host;
      proxy_redirect                      off;
    }
"

  [[ -n "$PORT_VLESS_WS" && "$IS_ARGO" = 'is_argo' ]] && NGINX_CONF+="
    # 反代 sing-box vless websocket
    location /${UUID_CONFIRM}-vless {
      if (\$http_upgrade != "websocket") {
         return 404;
      }
      proxy_http_version                  1.1;
      proxy_pass                          https://127.0.0.1:${PORT_VLESS_WS};
      proxy_ssl_protocols                 TLSv1.3;
      proxy_set_header Upgrade            \$http_upgrade;
      proxy_set_header Connection         "upgrade";
      proxy_set_header X-Real-IP          \$remote_addr;
      proxy_set_header X-Forwarded-For    \$proxy_add_x_forwarded_for;
      proxy_set_header Host               \$host;
      proxy_redirect                      off;
    }
"

  if [ "$IS_SUB" = 'is_sub' ] && ! is_strict_multi_user_mode; then
    NGINX_CONF+="
    # 来自 /auto2 的分流
    location ~ ^/${SUBSCRIBE_TOKEN}/auto2 {
      default_type 'text/plain; charset=utf-8';
      alias ${WORK_DIR}/subscribe/\$path2;
    }

    # 来自 /auto 的分流
    location ~ ^/${SUBSCRIBE_TOKEN}/auto {
      default_type 'text/plain; charset=utf-8';
      alias ${WORK_DIR}/subscribe/\$path1;
    }

    location ~ ^/${SUBSCRIBE_TOKEN}/(.*) {
      autoindex on;
      proxy_set_header X-Real-IP \$proxy_protocol_addr;
      default_type 'text/plain; charset=utf-8';
      alias ${WORK_DIR}/subscribe/\$1;
    }"
  fi

  if is_strict_multi_user_mode; then
    NGINX_CONF+="
    # 严格多用户订阅由本机 sb-user 后端处理并动态附加 Subscription-Userinfo；
    # 订阅令牌不再拥有后台权限，管理台通过 /admin（一次性登录链接换 30 天 HttpOnly Cookie 或本机 SSH 隧道）访问。
    # 花括号量词必须置于引号内，否则 Nginx 会把 } 误解析为 location 结束符。
    location ~ \"^/user/[a-f0-9]{64}/(clash-campus-free|proxies|direct-rules)$\" {
      access_log off;
      client_max_body_size 64k;
      proxy_pass http://127.0.0.1:18081;
      proxy_http_version 1.1;
      proxy_set_header Host \$host;
      proxy_set_header X-Real-IP \$remote_addr;
      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto \$scheme;
      proxy_redirect off;
    }
    location ~ \"^/admin(?:/(?:login/[a-f0-9]{64}|api(?:/.*)?))?/?$\" {
      access_log off;
      client_max_body_size 64k;
      proxy_pass http://127.0.0.1:18081;
      proxy_http_version 1.1;
      proxy_set_header Host \$host;
      proxy_set_header X-Real-IP \$remote_addr;
      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto \$scheme;
      proxy_redirect off;
    }"
  fi

  NGINX_CONF+="  }
}"

  echo "$NGINX_CONF" > ${WORK_DIR}/nginx.conf
}

# ==================== 流量统计 ====================
# 流量与单位换算：四舍五入保留 1 位小数
format_traffic() {
  local BYTES=$1
  [ "$BYTES" -lt 1024 ] && { echo "${BYTES} B"; return; }
  local DIV UNIT
  if [ "$BYTES" -lt $((1024 * 1024)) ]; then
    DIV=1024; UNIT=KB
  elif [ "$BYTES" -lt $((1024 * 1024 * 1024)) ]; then
    DIV=$((1024 * 1024)); UNIT=MB
  elif [ "$BYTES" -lt $((1024 * 1024 * 1024 * 1024)) ]; then
    DIV=$((1024 * 1024 * 1024)); UNIT=GB
  else
    DIV=$((1024 * 1024 * 1024 * 1024)); UNIT=TB
  fi
  local IDX=$((BYTES / DIV))
  local REM=$(( ((BYTES % DIV) * 10 + DIV / 2) / DIV ))
  [ "$REM" -ge 10 ] && { IDX=$((IDX + 1)); REM=0; }
  echo "${IDX}.${REM} ${UNIT}"
}

# 检测端口是否被系统占用（严格匹配端口号，避免 1111 误命中 11111）
is_port_in_use() {
  local _PORT="$1"
  ss -nltup 2>/dev/null | grep -qE "([[:space:]]|^)[^[:space:]]*:${_PORT}([[:space:]]|$)"
}

# 校验服务器地址：IPv4 / IPv6 / 域名（域名须含至少一个点，NAT 场景可用 DDNS 域名）
is_valid_server_addr() {
  local _ADDR="$1"
  [[ "$_ADDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] && return 0
  [[ "$_ADDR" =~ ^[0-9a-fA-F:]+$ && "$_ADDR" =~ : ]] && return 0
  [[ "$_ADDR" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$ ]] && return 0
  return 1
}

# 在脚本限制的端口范围内（MIN_PORT-MAX_PORT）随机找一个未被系统占用的端口。
# 逻辑统一为数组承载候选端口：一次性随机生成 16 个端口装入数组，
# 逐个用 ss -nltp 探测占用情况，返回第一个空闲端口；全部占用则返回 1。
# 用两次 RANDOM 组合成 0-65535 的随机值再取模，避免单次 RANDOM(0-32767) 无法覆盖完整范围。
# 供 nginx 默认端口（input_nginx_port）与 clash_api 端口（find_free_api_port）共用。
find_free_port() {
  local CAND=() SPAN=$((MAX_PORT - MIN_PORT + 1)) IDX PORT
  for IDX in $(seq 1 16); do
    CAND+=("$((MIN_PORT + ((RANDOM * 2) + (RANDOM % 2)) % SPAN))")
  done
  for PORT in "${CAND[@]}"; do
    if ! is_port_in_use "$PORT"; then
      echo "$PORT"; return 0
    fi
  done
  return 1
}

# 在脚本限制的端口范围内随机找一个未被占用的空闲端口，供 clash_api 监听（复用 find_free_port）。
find_free_api_port() {
  local PORT
  PORT=$(find_free_port) || PORT=10000   # 探测失败则回退默认值
  echo "$PORT"
}

# 获取 /connections 流量数据并缓存到全局变量 STATS_JSON（静默降级：任一前置不满足即返回 1）
# clash_api 由官方二进制默认编译（with_clash_api），无需版本门控；
# /connections 返回 { downloadTotal, uploadTotal, connections: [...] }，
# downloadTotal / uploadTotal 为进程生命周期累计值
ensure_stats_data() {
  [ -n "$STATS_JSON" ] && return 0
  [ "${STATUS[0]}" != "$(text 28)" ] && return 1   # Sing-box 未运行
  [ ! -x "$WORK_DIR/sing-box" ] && return 1

  local API_PORT
  # 从 04_experimental.json 解析 clash_api 监听端口（external_controller 形如 127.0.0.1:<port>）。
  # 单条 sed 正则提取（排除 // 注释行），不依赖 jq / 多段管道。
  API_PORT=$(sed -n '/^[[:space:]]*\/\//!s/.*"external_controller"[[:space:]]*:[[:space:]]*"127\.0\.0\.1:\([0-9][0-9]*\)".*/\1/p' "$WORK_DIR/conf/04_experimental.json" 2>/dev/null | head -1)
  [ -z "$API_PORT" ] && return 1

  # curl 优先，wget 兜底（脚本安装时已依赖 wget，必存在）
  if command -v curl >/dev/null 2>&1; then
    STATS_JSON=$(curl -fsS --max-time 3 "http://127.0.0.1:${API_PORT}/connections" 2>/dev/null) || return 1
  else
    STATS_JSON=$(wget -qO- --timeout=3 "http://127.0.0.1:${API_PORT}/connections" 2>/dev/null) || return 1
  fi
  [ -n "$STATS_JSON" ] || return 1
}

# 生成 sing-box 基础配置
generate_sing_box_base_conf() {
  # 生成 log 配置
  cat > ${WORK_DIR}/conf/00_log.json << EOF
{
    "log":{
        "disabled":false,
        "level":"error",
        "output":"${WORK_DIR}/logs/box.log",
        "timestamp":true
    }
}
EOF

  # 生成 outbound 配置
  cat > ${WORK_DIR}/conf/01_outbounds.json << EOF
{
    "outbounds":[
        {
            "type":"direct",
            "tag":"direct"${BIND_INTERFACE:+,
            "bind_interface":"${BIND_INTERFACE}"}
        }
    ]
}
EOF

  # 生成 endpoint 配置
  if [ -s $TEMP_DIR/warp_account.json ] && grep -q '"id"' $TEMP_DIR/warp_account.json; then
    local WARP_ACCOUNT=$(< "$TEMP_DIR/warp_account.json")
    rm -f "$TEMP_DIR/warp_account.json"
  else
    local WARP_ACCOUNT=$(wget -qO- --tries=10 --waitretry=1 --timeout=2 "https://warp.cloudflare.nyc.mn/?run=register")
  fi

  if grep -q '"id"' <<< "$WARP_ACCOUNT"; then
    local ADDRESS6=$(awk -F'"' '/"v6":/ && $4 !~ /^\[/ {print $4}' <<< "$WARP_ACCOUNT")
    local PRIVATE_KEY=$(awk -F'"' '/"private_key"/{print $4}' <<< "$WARP_ACCOUNT")
    local RESERVED[1]=$(awk '/"reserved":/ {getline; gsub(/[^0-9]/, ""); print}' <<< "$WARP_ACCOUNT")
    local RESERVED[2]=$(awk '/"reserved":/ {getline; getline; gsub(/[^0-9]/, ""); print}' <<< "$WARP_ACCOUNT")
    local RESERVED[3]=$(awk '/"reserved":/ {getline; getline; getline; gsub(/[^0-9]/, ""); print}' <<< "$WARP_ACCOUNT")
  else
    local ADDRESS6="2606:4700:110:8a36:df92:102a:9602:fa18"
    local PRIVATE_KEY="YFYOAdbw1bKTHlNNi+aEjBM3BO7unuFC5rOkMRAz9XY="
    local RESERVED[1]=78
    local RESERVED[2]=135
    local RESERVED[3]=76
  fi

  cat > ${WORK_DIR}/conf/02_endpoints.json << EOF
{
    "endpoints":[
        {
            "type":"wireguard",
            "tag":"warp-ep",
            "mtu":1400,
            "address":[
                "172.16.0.2/32",
                "${ADDRESS6}/128"
            ],
            "private_key":"${PRIVATE_KEY}",
            "peers": [
              {
                "address": "engage.cloudflareclient.com",
                "port":2408,
                "public_key":"bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo=",
                "allowed_ips": [
                  "0.0.0.0/0",
                  "::/0"
                ],
                "reserved":[
                    ${RESERVED[1]},
                    ${RESERVED[2]},
                    ${RESERVED[3]}
                ]
              }
            ]
        }
    ]
}
EOF

  # 生成 route 配置
  cat > ${WORK_DIR}/conf/03_route.json << EOF
{
    "route":{
        "default_http_client": "http-client-direct",
        "rule_set":[
            {
                "tag":"geosite-openai",
                "type":"remote",
                "format":"binary",
                "url":"https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/geosite-openai.srs"
            }
        ],
        "rules":[
            {
                "action": "sniff"
            },
            {
                "action": "resolve",
                "domain":[
                    "api.openai.com"
                ],
                "strategy": "prefer_ipv4"
            },
            {
                "action": "resolve",
                "rule_set":[
                    "geosite-openai"
                ],
                "strategy": "prefer_ipv6"
            },
            {
                "domain":[
                    "api.openai.com"
                ],
                "rule_set":[
                    "geosite-openai"
                ],
                "outbound":"${CHATGPT_OUT:-direct}"
            }
        ]
    }
}
EOF

  # 生成缓存文件 + clash_api 流量统计。clash_api 是官方二进制默认编译功能
  # （with_clash_api 在 DEFAULT_BUILD_TAGS 中），无版本门控；无需枚举
  # inbound/outbound tag（clash_api 默认统计所有流量）。
  # 新装场景（generate_sing_box_base_conf 由 sing-box_json 首次调用）inbound 尚未生成
  # 也不影响 clash_api 注入，此处统一直接写入。
  CLASH_API_PORT=$(find_free_api_port)
  cat > ${WORK_DIR}/conf/04_experimental.json << EOF
{
    "experimental": {
        "cache_file": {
            "enabled": true,
            "path": "${WORK_DIR}/cache.db"
        },
        "clash_api": {
            "external_controller": "127.0.0.1:${CLASH_API_PORT}"
        }
    }
}
EOF

  # 生成 dns 配置文件
  cat > ${WORK_DIR}/conf/05_dns.json << EOF
{
    "dns":{
        "servers":[
            {
                "type":"local",
                "prefer_go": ${IS_PREFER_GO}
            }
        ],
        "strategy": "${STRATEGY}"
    }
}
EOF

  # 内建的 NTP 客户端服务配置文件，这对于无法进行时间同步的环境很有用
  cat > ${WORK_DIR}/conf/06_ntp.json << EOF
{
    "ntp": {
        "enabled": true,
        "server": "time.apple.com",
        "server_port": 123,
        "interval": "60m"
    }
}
EOF

  # 专门给 sing-box 内部组件发 HTTP 请求用，比如这些场景会用到它：下载远程 rule_set：.srs 规则文件，ACME 申请证书，Cloudflare Origin CA 证书提供器，DERP / Tailscale 相关 HTTP 请求
  cat > ${WORK_DIR}/conf/07_http_clients.json << EOF
{
    "http_clients": [
        {
            "tag": "http-client-direct"
        }
    ]
}
EOF
}

# 生成 sing-box 配置文件
sing-box_json() {
  local IS_CHANGE=$1
  mkdir -p ${WORK_DIR}/conf ${WORK_DIR}/logs ${WORK_DIR}/subscribe

  # 判断是否为新安装，不为 change 就是新安装
  if [ "$IS_CHANGE" = 'change' ]; then
    # 判断 sing-box 主程序所在路径
    DIR=${WORK_DIR}
  else
    DIR=$TEMP_DIR
    generate_sing_box_base_conf
  fi

  # 生成 Reality 公私钥，第一次安装的时候，如有指定的私钥，则使用该私钥及生成对应的公钥；如没有指定私钥则使用新生成的；添加协议的时，使用相应数组里的第一个非空值，如全空则像第一次安装那样使用新生成的
  generate_reality_keypair() {
    [ "$1" = 'convert_error' ] && hint " $(text 116) "
    REALITY_KEYPAIR=$($DIR/sing-box generate reality-keypair) && REALITY_PRIVATE=$(awk '/PrivateKey/{print $NF}' <<< "$REALITY_KEYPAIR") && REALITY_PUBLIC=$(awk '/PublicKey/{print $NF}' <<< "$REALITY_KEYPAIR")
  }

  if [[ "${#REALITY_PRIVATE}" = 43 && "${#REALITY_PUBLIC}" = 0 ]]; then
    if command -v xxd >/dev/null 2>&1; then
      until [ -n "$REALITY_PUBLIC" ]; do
        # convert base64url -> base64 (standard), add padding
        local B64=$(printf '%s' "$REALITY_PRIVATE" | tr '_-' '/+')
        local MOD=$(( ${#B64} % 4 ))
        if [ $MOD -eq 2 ]; then
          B64="${B64}=="
        elif [ $MOD -eq 3 ]; then
          B64="${B64}="
        elif [ $MOD -eq 1 ]; then
          generate_reality_keypair convert_error
          continue
        fi

        # decode to raw 32 bytes
        echo "$B64" | base64 -d > $TEMP_DIR/_X25519_PRIV_RAW || { generate_reality_keypair convert_error; continue; }

        local PRIV_LEN=$(stat -c%s $TEMP_DIR/_X25519_PRIV_RAW 2>/dev/null || stat -f%z $TEMP_DIR/_X25519_PRIV_RAW)
        [ "$PRIV_LEN" -ne 32 ] && { generate_reality_keypair convert_error; continue; }

        # DER prefix for PKCS#8 private key with OID 1.3.101.110 (X25519)
        # Hex: 30 2e 02 01 00 30 05 06 03 2b 65 6e 04 22 04 20
        local PREFIX_HEX="302e020100300506032b656e04220420"

        # append raw private key hex and create DER
        local PRIV_HEX=$(xxd -p -c 256 $TEMP_DIR/_X25519_PRIV_RAW | tr -d '\n')
        printf "%s%s" "$PREFIX_HEX" "$PRIV_HEX" | xxd -r -p > $TEMP_DIR/_X25519_PRIV_DER

        # convert DER PKCS8 -> PEM private key
        openssl pkcs8 -inform DER -in $TEMP_DIR/_X25519_PRIV_DER -nocrypt -out $TEMP_DIR/_X25519_PRIV_PEM 2>/dev/null

        # extract public key in DER
        openssl pkey -in $TEMP_DIR/_X25519_PRIV_PEM -pubout -outform DER > $TEMP_DIR/_X25519_PUB_DER 2>/dev/null

        # last 32 bytes are the raw public key
        tail -c 32 $TEMP_DIR/_X25519_PUB_DER > $TEMP_DIR/_X25519_PUB_RAW

        # encode to base64url (no padding)
        REALITY_PUBLIC=$(base64 -w0 $TEMP_DIR/_X25519_PUB_RAW | tr '+/' '-_' | sed -E 's/=+$//')
      done
    else
      REALITY_PUBLIC=$(wget --no-check-certificate -qO- --tries=3 --timeout=2 https://realitykey.cloudflare.now.cc/?privateKey=$REALITY_PRIVATE | awk -F '"' '/publicKey/{print $4}')
    fi
  elif [[ "${#REALITY_PRIVATE[@]}" = 0 && "${#REALITY_PUBLIC[@]}" = 0 ]]; then
    generate_reality_keypair new_keypair
  else
    REALITY_PRIVATE=$(awk '{print $1}' <<< "${REALITY_PRIVATE[@]}") && REALITY_PUBLIC=$(awk '{print $1}' <<< "${REALITY_PUBLIC[@]}")
  fi

  # 获取自签名证书的域名
  TLS_SERVER=$(openssl x509 -noout -ext subjectAltName -in ${WORK_DIR}/cert/cert.pem 2>/dev/null | awk -F 'DNS:' '/DNS:/{gsub(/,.*/, "", $2); print $2}')

  # naive 在 -r 新增协议时，如 cert_200.pem 过期 / 缺失 / SNI 不一致则自动更新
  [[ "${INSTALL_PROTOCOLS[@]}" =~ 'm' ]] && ssl_certificate "$TLS_SERVER" naive_only

  # 生成 2022-blake3-aes-128-gcm 的 password
  local SIP022_PASSWORD=${SIP022_PASSWORD:-"$(openssl rand -base64 16)"}

  # 第1个协议为 b  (a为全部)，生成 XTLS + Reality 配置
  CHECK_PROTOCOLS=b
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_XTLS_REALITY" ] && PORT_XTLS_REALITY=$(( START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}") ))
    NODE_NAME[11]=${NODE_NAME[11]:-"$NODE_NAME_CONFIRM"} && UUID[11]=${UUID[11]:-"$UUID_CONFIRM"} && REALITY_PRIVATE[11]=${REALITY_PRIVATE[11]:-"$REALITY_PRIVATE"} && REALITY_PUBLIC[11]=${REALITY_PUBLIC[11]:-"$REALITY_PUBLIC"} &&
    cat > ${WORK_DIR}/conf/11_${NODE_TAG[0]}_inbounds.json << EOF
//  "public_key":"${REALITY_PUBLIC[11]}"
{
    "inbounds":[
        {
            "type":"vless",
            "tag":"${NODE_NAME[11]} ${NODE_TAG[0]}",
            "listen":"::",
            "listen_port":$PORT_XTLS_REALITY,
            "users":[
                {
                    "uuid":"${UUID[11]}",
                    "flow":"xtls-rprx-vision"
                }
            ],
            "tls":{
                "enabled":true,
                "server_name":"${TLS_SERVER}",
                "reality":{
                    "enabled":true,
                    "handshake":{
                        "server":"${TLS_SERVER}",
                        "server_port":443
                    },
                    "private_key":"${REALITY_PRIVATE[11]}",
                    "short_id":[
                        ""
                    ]
                }
            },
            "multiplex":{
                "enabled":false,
                "padding":false,
                "brutal":{
                    "enabled":false,
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 Hysteria2 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_HYSTERIA2" ] && PORT_HYSTERIA2=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    [ "$IS_HOPPING" = 'is_hopping' ] && add_port_hopping_nat $PORT_HOPPING_START $PORT_HOPPING_END $PORT_HYSTERIA2
    NODE_NAME[12]=${NODE_NAME[12]:-"$NODE_NAME_CONFIRM"} && UUID[12]=${UUID[12]:-"$UUID_CONFIRM"}
    HY2_REALM_ID="${HY2_REALM_ID:-${UUID[12]}}"
    local HY2_REALM_CONFIG=""
    if [ "$IS_HY2_REALM" = 'is_hy2_realm' ]; then
      HY2_REALM_CONFIG=$(cat <<EOF_REALM
,
            "realm":{
                "server_url":"https://realm.hy2.io",
                "token":"public",
                "realm_id":"${HY2_REALM_ID}",
                "stun_servers":[
                    "turn.cloudflare.com:3478",
                    "stun.nextcloud.com:3478",
                    "stun.sip.us:3478",
                    "global.stun.twilio.com:3478"
                ]
            }
EOF_REALM
)
    fi
    cat > ${WORK_DIR}/conf/12_${NODE_TAG[1]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"hysteria2",
            "tag":"${NODE_NAME[12]} ${NODE_TAG[1]}",
            "listen":"::",
            "listen_port":$PORT_HYSTERIA2,
            "users":[
                {
                    "password":"${UUID[12]}"
                }
            ],
            "ignore_client_bandwidth":false${HY2_REALM_CONFIG},
            "tls":{
                "enabled":true,
                "alpn":[
                    "h3"
                ],
                "min_version":"1.3",
                "max_version":"1.3",
                "certificate_path":"${WORK_DIR}/cert/cert.pem",
                "key_path":"${WORK_DIR}/cert/private.key"
            }
        }
    ]
}
EOF
    [ "$IS_HY2_WARP" = 'is_hy2_warp' ] && sync_hy2_warp_route enable || sync_hy2_warp_route disable
  fi

  # 生成 Tuic V5 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_TUIC" ] && PORT_TUIC=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[13]=${NODE_NAME[13]:-"$NODE_NAME_CONFIRM"} && UUID[13]=${UUID[13]:-"$UUID_CONFIRM"} && TUIC_PASSWORD=${TUIC_PASSWORD:-"$UUID_CONFIRM"} && TUIC_CONGESTION_CONTROL=${TUIC_CONGESTION_CONTROL:-"bbr"}
    cat > ${WORK_DIR}/conf/13_${NODE_TAG[2]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"tuic",
            "tag":"${NODE_NAME[13]} ${NODE_TAG[2]}",
            "listen":"::",
            "listen_port":$PORT_TUIC,
            "users":[
                {
                    "uuid":"${UUID[13]}",
                    "password":"$TUIC_PASSWORD"
                }
            ],
            "congestion_control": "$TUIC_CONGESTION_CONTROL",
            "zero_rtt_handshake": false,
            "tls":{
                "enabled":true,
                "alpn":[
                    "h3"
                ],
                "certificate_path":"${WORK_DIR}/cert/cert.pem",
                "key_path":"${WORK_DIR}/cert/private.key"
            }
        }
    ]
}
EOF
  fi

  # 生成 ShadowTLS V5 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_SHADOWTLS" ] && PORT_SHADOWTLS=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[14]=${NODE_NAME[14]:-"$NODE_NAME_CONFIRM"} && UUID[14]=${UUID[14]:-"$UUID_CONFIRM"} && SHADOWTLS_PASSWORD=${SHADOWTLS_PASSWORD:-"$SIP022_PASSWORD"} && SHADOWTLS_METHOD=${SHADOWTLS_METHOD:-"2022-blake3-aes-128-gcm"}

    cat > ${WORK_DIR}/conf/14_${NODE_TAG[3]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"shadowtls",
            "tag":"${NODE_NAME[14]} ${NODE_TAG[3]}",
            "listen":"::",
            "listen_port":$PORT_SHADOWTLS,
            "detour":"shadowtls-in",
            "version":3,
            "users":[
                {
                    "password":"${UUID[14]}"
                }
            ],
            "handshake":{
                "server":"${TLS_SERVER}",
                "server_port":443
            },
            "strict_mode":true
        },
        {
            "type":"shadowsocks",
            "tag":"shadowtls-in",
            "listen":"127.0.0.1",
            "network":"tcp",
            "method":"$SHADOWTLS_METHOD",
            "password":"$SHADOWTLS_PASSWORD",
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 Shadowsocks 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_SHADOWSOCKS" ] && PORT_SHADOWSOCKS=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[15]=${NODE_NAME[15]:-"$NODE_NAME_CONFIRM"} && SHADOWSOCKS_PASSWORD=${SHADOWSOCKS_PASSWORD:-"$SIP022_PASSWORD"} && SHADOWSOCKS_METHOD=${SHADOWSOCKS_METHOD:-"2022-blake3-aes-128-gcm"}
    cat > ${WORK_DIR}/conf/15_${NODE_TAG[4]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"shadowsocks",
            "tag":"${NODE_NAME[15]} ${NODE_TAG[4]}",
            "listen":"::",
            "listen_port":$PORT_SHADOWSOCKS,
            "method":"${SHADOWSOCKS_METHOD}",
            "password":"${SHADOWSOCKS_PASSWORD}",
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 Trojan 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_TROJAN" ] && PORT_TROJAN=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[16]=${NODE_NAME[16]:-"$NODE_NAME_CONFIRM"} && TROJAN_PASSWORD=${TROJAN_PASSWORD:-"$UUID_CONFIRM"}
    cat > ${WORK_DIR}/conf/16_${NODE_TAG[5]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"trojan",
            "tag":"${NODE_NAME[16]} ${NODE_TAG[5]}",
            "listen":"::",
            "listen_port":$PORT_TROJAN,
            "users":[
                {
                    "password":"$TROJAN_PASSWORD"
                }
            ],
            "tls":{
                "enabled":true,
                "certificate_path":"${WORK_DIR}/cert/cert.pem",
                "key_path":"${WORK_DIR}/cert/private.key"
            },
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 vmess + ws 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_VMESS_WS" ] && PORT_VMESS_WS=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[17]=${NODE_NAME[17]:-"$NODE_NAME_CONFIRM"} && UUID[17]=${UUID[17]:-"$UUID_CONFIRM"} && WS_SERVER_IP[17]=${WS_SERVER_IP[17]:-"$SERVER_IP"} && CDN[17]=${CDN[17]:-"$CDN"} && CDN_PORT[17]=${CDN_PORT[17]:-${CDN_PORT:-80}} && VMESS_WS_PATH=${VMESS_WS_PATH:-"${UUID[17]}-vmess"}
    cat > ${WORK_DIR}/conf/17_${NODE_TAG[6]}_inbounds.json << EOF
//  "WS_SERVER_IP_SHOW": "${WS_SERVER_IP[17]}"
//  "VMESS_HOST_DOMAIN": "${VMESS_HOST_DOMAIN}${ARGO_DOMAIN}"
//  "CDN": "${CDN[17]}"
//  "CDN_PORT": "${CDN_PORT[17]}"
{
    "inbounds":[
        {
            "type":"vmess",
            "tag":"${NODE_NAME[17]} ${NODE_TAG[6]}",
            "listen":"::",
            "listen_port":$PORT_VMESS_WS,
            "tcp_fast_open":false,
            "proxy_protocol":false,
            "users":[
                {
                    "uuid":"${UUID[17]}",
                    "alterId":0
                }
            ],
            "transport":{
                "type":"ws",
                "path":"/$VMESS_WS_PATH",
                "max_early_data":2560,
                "early_data_header_name":"Sec-WebSocket-Protocol"
            },
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 vless + ws + tls 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_VLESS_WS" ] && PORT_VLESS_WS=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[18]=${NODE_NAME[18]:-"$NODE_NAME_CONFIRM"} && UUID[18]=${UUID[18]:-"$UUID_CONFIRM"} && WS_SERVER_IP[18]=${WS_SERVER_IP[18]:-"$SERVER_IP"} && CDN[18]=${CDN[18]:-"$CDN"} && CDN_PORT[18]=${CDN_PORT[18]:-${CDN_PORT:-443}} && VLESS_WS_PATH=${VLESS_WS_PATH:-"${UUID[18]}-vless"}
    cat > ${WORK_DIR}/conf/18_${NODE_TAG[7]}_inbounds.json << EOF
//  "WS_SERVER_IP_SHOW": "${WS_SERVER_IP[18]}"
//  "CDN": "${CDN[18]}"
//  "CDN_PORT": "${CDN_PORT[18]}"
{
    "inbounds":[
        {
            "type":"vless",
            "tag":"${NODE_NAME[18]} ${NODE_TAG[7]}",
            "listen":"::",
            "listen_port":$PORT_VLESS_WS,
            "tcp_fast_open":false,
            "proxy_protocol":false,
            "users":[
                {
                    "name":"sing-box",
                    "uuid":"${UUID[18]}"
                }
            ],
            "transport":{
                "type":"ws",
                "path":"/$VLESS_WS_PATH",
                "max_early_data":2560,
                "early_data_header_name":"Sec-WebSocket-Protocol"
            },
            "tls":{
                "enabled":true,
                "server_name":"${VLESS_HOST_DOMAIN}${ARGO_DOMAIN}",
                "min_version":"1.3",
                "max_version":"1.3",
                "certificate_path":"${WORK_DIR}/cert/cert.pem",
                "key_path":"${WORK_DIR}/cert/private.key"
            },
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 H2 + Reality 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_H2_REALITY" ] && PORT_H2_REALITY=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[19]=${NODE_NAME[19]:-"$NODE_NAME_CONFIRM"} && UUID[19]=${UUID[19]:-"$UUID_CONFIRM"} && REALITY_PRIVATE[19]=${REALITY_PRIVATE[19]:-"$REALITY_PRIVATE"} && REALITY_PUBLIC[19]=${REALITY_PUBLIC[19]:-"$REALITY_PUBLIC"}
    cat > ${WORK_DIR}/conf/19_${NODE_TAG[8]}_inbounds.json << EOF
//  "public_key":"${REALITY_PUBLIC[19]}"
{
    "inbounds":[
        {
            "type":"vless",
            "tag":"${NODE_NAME[19]} ${NODE_TAG[8]}",
            "listen":"::",
            "listen_port":$PORT_H2_REALITY,
            "users":[
                {
                    "uuid":"${UUID[19]}"
                }
            ],
            "tls":{
                "enabled":true,
                "server_name":"${TLS_SERVER}",
                "reality":{
                    "enabled":true,
                    "handshake":{
                        "server":"${TLS_SERVER}",
                        "server_port":443
                    },
                    "private_key":"${REALITY_PRIVATE[19]}",
                    "short_id":[
                        ""
                    ]
                }
            },
            "transport":{
                "type": "http"
            },
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 gRPC + Reality 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_GRPC_REALITY" ] && PORT_GRPC_REALITY=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[20]=${NODE_NAME[20]:-"$NODE_NAME_CONFIRM"} && UUID[20]=${UUID[20]:-"$UUID_CONFIRM"} && REALITY_PRIVATE[20]=${REALITY_PRIVATE[20]:-"$REALITY_PRIVATE"} && REALITY_PUBLIC[20]=${REALITY_PUBLIC[20]:-"$REALITY_PUBLIC"}
    cat > ${WORK_DIR}/conf/20_${NODE_TAG[9]}_inbounds.json << EOF
//  "public_key":"${REALITY_PUBLIC[20]}"
{
    "inbounds":[
        {
            "type":"vless",
            "tag":"${NODE_NAME[20]} ${NODE_TAG[9]}",
            "listen":"::",
            "listen_port":$PORT_GRPC_REALITY,
            "users":[
                {
                    "uuid":"${UUID[20]}"
                }
            ],
            "tls":{
                "enabled":true,
                "server_name":"${TLS_SERVER}",
                "reality":{
                    "enabled":true,
                    "handshake":{
                        "server":"${TLS_SERVER}",
                        "server_port":443
                    },
                    "private_key":"${REALITY_PRIVATE[20]}",
                    "short_id":[
                        ""
                    ]
                }
            },
            "transport":{
                "type": "grpc",
                "service_name": "grpc"
            },
            "multiplex":{
                "enabled":true,
                "padding":true,
                "brutal":{
                    "enabled":${IS_BRUTAL},
                    "up_mbps":1000,
                    "down_mbps":1000
                }
            }
        }
    ]
}
EOF
  fi

  # 生成 anytls 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_ANYTLS" ] && PORT_ANYTLS=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[21]=${NODE_NAME[21]:-"$NODE_NAME_CONFIRM"} && UUID[21]=${UUID[21]:-"$UUID_CONFIRM"}

    cat > ${WORK_DIR}/conf/21_${NODE_TAG[10]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"anytls",
            "tag":"${NODE_NAME[21]} ${NODE_TAG[10]}",
            "listen":"::",
            "listen_port":$PORT_ANYTLS,
            "users":[
                {
                    "password":"${UUID[21]}"
                }
            ],
            "padding_scheme":[],
            "tls":{
                "enabled":true,
                "certificate_path":"${WORK_DIR}/cert/cert.pem",
                "key_path":"${WORK_DIR}/cert/private.key"
            }
        }
    ]
}
EOF
  fi

  # 生成 naive 配置
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    [ -z "$PORT_NAIVE" ] && PORT_NAIVE=$[START_PORT+$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")]
    NODE_NAME[22]=${NODE_NAME[22]:-"$NODE_NAME_CONFIRM"} && UUID[22]=${UUID[22]:-"$UUID_CONFIRM"}

    cat > ${WORK_DIR}/conf/22_${NODE_TAG[11]}_inbounds.json << EOF
{
    "inbounds":[
        {
            "type":"naive",
            "tag":"${NODE_NAME[22]} ${NODE_TAG[11]}",
            "listen":"::",
            "listen_port":$PORT_NAIVE,
            "users":[
                {
                    "username":"${UUID[22]}",
                    "password":"${UUID[22]}"
                }
            ],
            "tls":{
                "enabled":true,
                "certificate_path":"${WORK_DIR}/cert/cert_200.pem",
                "key_path":"${WORK_DIR}/cert/private.key"
            }
        }
    ]
}
EOF
  fi
}

# Sing-box 生成守护进程文件
sing-box_systemd() {
  if [ "$SYSTEM" = 'Alpine' ]; then
    local OPENRC_SERVICE="#!/sbin/openrc-run

name=\"sing-box\"
description=\"sing-box service\"
command=\"${WORK_DIR}/sing-box\"
command_args=\"run -C ${WORK_DIR}/conf\"
pidfile=\"/var/run/\${RC_SVCNAME}.pid\"
command_background=\"yes\"
output_log=\"${WORK_DIR}/logs/sing-box.log\"
error_log=\"${WORK_DIR}/logs/sing-box.log\"

depend() {
    need net
    after net"

    # 添加 reload 函数，支持 SIGHUP 热更
    OPENRC_SERVICE+="
}

reload() {
    ebegin \"Reloading \${RC_SVCNAME}\"
    start-stop-daemon --signal HUP --pidfile \$pidfile
    eend \$? \"Failed to reload \${RC_SVCNAME}\"
}

start_pre() {
    # 确保日志目录和PID目录存在并有正确权限
    mkdir -p ${WORK_DIR}/logs
    mkdir -p /var/run
    chmod 755 /var/run"

    # 存在 nginx.conf 时自管 nginx（与 xray 守护一致）：已运行则跳过，未运行才启动，失败不阻塞服务启动
    [ -s ${WORK_DIR}/nginx.conf ] && OPENRC_SERVICE+="
    if command -v /usr/sbin/nginx >/dev/null 2>&1 && ! pgrep -f \"nginx.*${WORK_DIR}/nginx.conf\" >/dev/null 2>&1; then
        /usr/sbin/nginx -c ${WORK_DIR}/nginx.conf
    fi"

    OPENRC_SERVICE+="
    # 确保 PID 文件不存在，避免启动失败
    rm -f \$pidfile
}"

    # 添加 stop_post 函数，用于在服务停止后清理 nginx 进程
    [ -s ${WORK_DIR}/nginx.conf ] && OPENRC_SERVICE+="

stop_post() {
    # 停止 nginx：优先用内置命令
    if command -v /usr/sbin/nginx >/dev/null 2>&1; then
        /usr/sbin/nginx -s quit -c ${WORK_DIR}/nginx.conf 2>/dev/null
        sleep 1 # 等待优雅关闭
        # 如果仍运行，用 SIGKILL
        local NGINX_MASTER=\$(pgrep -f \"nginx: master process /usr/sbin/nginx -c ${WORK_DIR}/nginx.conf\")
        if [ -n \"\$NGINX_MASTER\" ]; then
            kill -KILL \$NGINX_MASTER 2>/dev/null
        fi
    fi
}

stop() {
    ebegin \"Stopping \${RC_SVCNAME}\"
    # 先停止主进程（OpenRC 会调用）
    start-stop-daemon --stop --pidfile \$pidfile --retry 5
    eend \$? \"Failed to stop \${RC_SVCNAME}\"

    # 然后运行 post 清理
    stop_post
}"

    echo "$OPENRC_SERVICE" > ${SINGBOX_DAEMON_FILE}
    chmod +x ${SINGBOX_DAEMON_FILE}
  else
    # 原有的 systemd 服务创建代码
    SING_BOX_SERVICE="[Unit]
Description=sing-box service
Documentation=https://sing-box.sagernet.org
After=network.target nss-lookup.target

[Service]
User=root
Type=simple
NoNewPrivileges=yes
TimeoutStartSec=0
WorkingDirectory=${WORK_DIR}
"
    # 存在 nginx.conf 时用 ExecStartPre 管理 nginx（含 CentOS7）：已在运行则 reload 最新配置，未运行则启动
    [[ -s "${WORK_DIR}/nginx.conf" ]] && SING_BOX_SERVICE+="ExecStartPre=/bin/bash -c 'nginx -c ${WORK_DIR}/nginx.conf -s reload 2>/dev/null || nginx -c ${WORK_DIR}/nginx.conf'
"
    SING_BOX_SERVICE+="ExecStart=${WORK_DIR}/sing-box run -C ${WORK_DIR}/conf
ExecReload=/bin/kill -HUP \$MAINPID
Restart=on-failure
RestartSec=10
LimitNOFILE=infinity

[Install]
WantedBy=multi-user.target"

    echo "$SING_BOX_SERVICE" > ${SINGBOX_DAEMON_FILE}
    systemctl daemon-reload
  fi
}

# Argo 生成守护进程文件
argo_systemd() {
  if [ "$SYSTEM" = 'Alpine' ]; then
    # 分离命令和参数
    local COMMAND="${ARGO_RUNS%% --*}"   # 提取命令部分（包括 cloudflared tunnel）
    local ARGS="${ARGO_RUNS#$COMMAND }"  # 提取参数部分

    cat > ${ARGO_DAEMON_FILE} << EOF
#!/sbin/openrc-run

name="argo"
description="Cloudflare Tunnel service"
command="${COMMAND}"
command_args="${ARGS}"
pidfile="/var/run/\${RC_SVCNAME}.pid"
command_background="yes"
output_log="${WORK_DIR}/logs/argo.log"
error_log="${WORK_DIR}/logs/argo.log"

depend() {
    need net
    after net
}

start_pre() {
    # 确保日志目录和PID目录存在并有正确权限
    mkdir -p ${WORK_DIR}/logs
    mkdir -p /var/run
    chmod 755 /var/run

    # 确保 PID 文件不存在，避免启动失败
    rm -f \$pidfile
}
EOF
    chmod +x ${ARGO_DAEMON_FILE}
  else
    # 原有的 systemd 服务创建代码
    cat > ${ARGO_DAEMON_FILE} << EOF
[Unit]
Description=Cloudflare Tunnel
After=network.target

[Service]
Type=simple
WorkingDirectory=$WORK_DIR
NoNewPrivileges=yes
TimeoutStartSec=0
ExecStart=${ARGO_RUNS}
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
  fi
}

# 获取原有各协议的参数，先清空所有的 key-value
fetch_nodes_value() {
  unset NODE_NAME PORT_XTLS_REALITY UUID TLS_SERVER REALITY_PRIVATE REALITY_PUBLIC PORT_HYSTERIA2 HY2_REALM_ID IS_HY2_REALM IS_HY2_WARP PORT_TUIC TUIC_PASSWORD TUIC_CONGESTION_CONTROL PORT_SHADOWTLS SHADOWTLS_PASSWORD SHADOWSOCKS_METHOD PORT_SHADOWSOCKS PORT_TROJAN TROJAN_PASSWORD PORT_VMESS_WS VMESS_WS_PATH WS_SERVER_IP WS_SERVER_IP_SHOW VMESS_HOST_DOMAIN CDN CDN_PORT PORT_VLESS_WS VLESS_WS_PATH VLESS_HOST_DOMAIN PORT_H2_REALITY PORT_GRPC_REALITY ARGO_DOMAIN PORT_ANYTLS PORT_NAIVE SELF_SIGNED_FINGERPRINT_SHA256 SELF_SIGNED_FINGERPRINT_BASE64

  # 获取公共数据
  ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1 && SERVER_IP=$(awk -F '"' '/"WS_SERVER_IP_SHOW"/{print $4; exit}' ${WORK_DIR}/conf/*-ws*inbounds.json) || SERVER_IP=$([ -s ${WORK_DIR}/list ] && grep -A1 '"tag"' ${WORK_DIR}/list | sed -E '/-ws(-tls)*",$/{N;d}' | awk -F '"' '/"server"/{count++; if (count == 1) {print $4; exit}}')

  # 还原所有直连 IP 到 SERVER_IPS（多 IP 场景）；若已在内存中预设（如 sb -d 修改 IP）则跳过
  if [ "${#SERVER_IPS[@]}" -eq 0 ]; then
    if [ -s ${WORK_DIR}/list ]; then
      while IFS= read -r srv; do
        [[ "$srv" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ || "$srv" =~ ^[0-9a-fA-F:]+$ ]] && SERVER_IPS+=("$srv")
      done < <(awk -F '"' '/"server":/{print $4}' ${WORK_DIR}/list | awk '!seen[$0]++')
    fi
    [ "${#SERVER_IPS[@]}" -eq 0 ] && SERVER_IPS=("$SERVER_IP")
  fi
  EXISTED_PORTS=$(awk -F ':|,' '/listen_port/{print $2}' ${WORK_DIR}/conf/*_inbounds.json 2>/dev/null)
  START_PORT=$(awk 'NR == 1 { min = $0 } { if ($0 < min) min = $0; count++ } END {print min}' <<< "$EXISTED_PORTS")
  [[ -z "$NODE_NAME_CONFIRM" && -s ${WORK_DIR}/subscribe/clash ]] && NODE_NAME_CONFIRM=$(awk -F "'" '/u: &u/{print $2; exit}' ${WORK_DIR}/subscribe/clash)

  # 如有 Argo，获取 Argo Tunnel
  [[ ${STATUS[1]} =~ $(text 27)|$(text 28) ]] && grep -q '\--url' ${ARGO_DAEMON_FILE} && { cmd_systemctl enable argo; sleep 2 && cmd_systemctl status argo &>/dev/null && fetch_quicktunnel_domain; }

  # 获取 UUID_CONFIRM（从 JSON 配置文件读取，不依赖 nginx）
  # 如 UUID_CONFIRM 已有值（例如上层已交互输入），跳过 JSON 读取，避免重复弹窗
  [ -z "$UUID_CONFIRM" ] && UUID_CONFIRM=$(awk 'match($0, /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/) { print substr($0, RSTART, RLENGTH); exit }' ${WORK_DIR}/conf/1*.json 2>/dev/null)
  # JSON 中提取不到时，尝试从 nginx.conf 提取（订阅开启 / 关闭时 nginx.conf 一定含有 UUID）
  [ -z "$UUID_CONFIRM" ] && [ -s "${WORK_DIR}/nginx.conf" ] && \
    UUID_CONFIRM=$(awk 'match($0, /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/) { print substr($0, RSTART, RLENGTH); exit }' ${WORK_DIR}/nginx.conf 2>/dev/null)
  # 提取不到时，走交互式输入（与新安装一致：默认随机 UUID，回车使用默认值）
  [ -z "$UUID_CONFIRM" ] && input_uuid
  # 新版订阅路径为 64 位随机令牌；旧版路径仍使用 UUID，保留它以免升级后客户端失效。
  [ -z "$SUBSCRIBE_TOKEN" ] && [ -s "${WORK_DIR}/nginx.conf" ] && \
    SUBSCRIBE_TOKEN=$(grep -oE 'location ~ \^/[a-f0-9]{64}/' "${WORK_DIR}/nginx.conf" 2>/dev/null | sed -E 's#.*\^/([a-f0-9]{64})/#\1#' | head -n 1)
  [ -z "$SUBSCRIBE_TOKEN" ] && [ -s "${WORK_DIR}/nginx.conf" ] && SUBSCRIBE_TOKEN="$UUID_CONFIRM"
  # 获取 Nginx 端口（首次开启订阅时 nginx.conf 尚未创建，静默跳过）
  [[ "${IS_SUB}" = 'is_sub' || "${IS_ARGO}" = 'is_argo' ]] && [ -s "${WORK_DIR}/nginx.conf" ] &&
  PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf)

  # 获取 XTLS + Reality key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[0]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[0]}_inbounds.json) && NODE_NAME[11]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[0]}.*/\1/p" <<< "$JSON") && PORT_XTLS_REALITY=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[11]=$(awk -F '"' '/"uuid"/{print $4}' <<< "$JSON") && REALITY_PRIVATE[11]=$(awk -F '"' '/"private_key"/{print $4}' <<< "$JSON") && REALITY_PUBLIC[11]=$(awk -F '"' '/"public_key"/{print $4}' <<< "$JSON")

  # 获取 Hysteria2 key-value
  # 严格多用户模式会额外生成 30_sbuser_* 入站。只能读取基础入站，
  # 不能让通配符同时展开为多个文件，否则 [ -s ... ] 会报 binary operator expected。
  local HYSTERIA2_INBOUND_FILE
  HYSTERIA2_INBOUND_FILE=$(find "${WORK_DIR}/conf" -maxdepth 1 -type f -name "*_${NODE_TAG[1]}_inbounds.json" ! -name '30_sbuser_*' -print -quit 2>/dev/null)
  if [ -n "$HYSTERIA2_INBOUND_FILE" ] && [ -s "$HYSTERIA2_INBOUND_FILE" ]; then
    local JSON=$(cat "$HYSTERIA2_INBOUND_FILE")
    NODE_NAME[12]=$(awk -F '"' -v suffix=" ${NODE_TAG[1]}" '/"tag"[[:space:]]*:/ {v=$4; sub(suffix"$", "", v); print v; exit}' <<< "$JSON")
    PORT_HYSTERIA2=$(awk -F ':' '/"listen_port"[[:space:]]*:/ {gsub(/[[:space:],]/, "", $2); print $2; exit}' <<< "$JSON")
    UUID[12]=$(awk -F '"' '/"password"[[:space:]]*:/ {count++; if (count == 1) {print $4; exit}}' <<< "$JSON")
    HY2_UP=${HY2_UP:-"$([ -s $WORK_DIR/list ] && sed -n '/type: hysteria2/ s/.*,[ ]*up:[ ]*"\([0-9]\+\)[ ]*Mbps.*/\1/gp' $WORK_DIR/list)"}
    HY2_DOWN=${HY2_DOWN:-"$([ -s $WORK_DIR/list ] && sed -n '/type: hysteria2/ s/.*,[ ]*down:[ ]*"\([0-9]\+\)[ ]*Mbps.*/\1/gp' $WORK_DIR/list)"}
    if grep -q '"realm"[[:space:]]*:' <<< "$JSON"; then
      IS_HY2_REALM=is_hy2_realm
      HY2_REALM_ID=$(awk -F '"' '/"realm_id"[[:space:]]*:/{print $4; exit}' <<< "$JSON")
      HY2_REALM_ID=${HY2_REALM_ID:-${UUID[12]}}
    fi
    if [ -s ${WORK_DIR}/conf/03_route.json ] && [ -n "${NODE_NAME[12]}" ] && grep -q '"outbound"[[:space:]]*:[[:space:]]*"warp-ep"' ${WORK_DIR}/conf/03_route.json && grep -q "${NODE_NAME[12]} ${NODE_TAG[1]}" ${WORK_DIR}/conf/03_route.json; then
      IS_HY2_WARP=is_hy2_warp
    fi
    check_port_hopping_nat
  fi
  # 严格多用户模式没有公共订阅令牌；不要把旧 UUID 回退值带入后续校验。
  is_strict_multi_user_mode && SUBSCRIBE_TOKEN=''

  # 获取 Tuic V5 key-value；必须排除 sb-user 生成的用户入站，否则多文件会被拼成无效 JSON。
  local TUIC_INBOUND_FILE
  TUIC_INBOUND_FILE=$(find "${WORK_DIR}/conf" -maxdepth 1 -type f -name "*_${NODE_TAG[2]}_inbounds.json" ! -name '31_sbuser_*' -print -quit 2>/dev/null)
  if [ -n "$TUIC_INBOUND_FILE" ] && [ -s "$TUIC_INBOUND_FILE" ]; then
    local JSON=$(cat "$TUIC_INBOUND_FILE")
    NODE_NAME[13]=$(awk -F '"' '/"tag"[[:space:]]*:/ {print $4; exit}' <<< "$JSON" | sed "s/ ${NODE_TAG[2]}$//")
    PORT_TUIC=$(awk -F ':' '/"listen_port"[[:space:]]*:/ {gsub(/[[:space:],]/, "", $2); print $2; exit}' <<< "$JSON")
    UUID[13]=$(awk -F '"' '/"uuid"/{print $4; exit}' <<< "$JSON")
    TUIC_PASSWORD=$(awk -F '"' '/"password"/{print $4; exit}' <<< "$JSON")
    TUIC_CONGESTION_CONTROL=$(awk -F '"' '/"congestion_control"/{print $4; exit}' <<< "$JSON")
  fi

  # 获取 ShadowTLS key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[3]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[3]}_inbounds.json) && NODE_NAME[14]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[3]}.*/\1/p" <<< "$JSON") && PORT_SHADOWTLS=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[14]=$(awk -F '"' '/"password"/{count++; if (count == 1) {print $4; exit}}' <<< "$JSON") && SHADOWTLS_PASSWORD=$(awk -F '"' '/"password"/{count++; if (count == 2) {print $4; exit}}' <<< "$JSON") && SHADOWTLS_METHOD=$(awk -F '"' '/"method"/{print $4}' <<< "$JSON")

  # 获取 Shadowsocks key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[4]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[4]}_inbounds.json) && NODE_NAME[15]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[4]}.*/\1/p" <<< "$JSON") && PORT_SHADOWSOCKS=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && SHADOWSOCKS_PASSWORD=$(awk -F '"' '/"password"/{print $4}' <<< "$JSON") && SHADOWSOCKS_METHOD=$(awk -F '"' '/"method"/{print $4}' <<< "$JSON")

  # 获取 Trojan key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[5]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[5]}_inbounds.json) && NODE_NAME[16]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[5]}.*/\1/p" <<< "$JSON") && PORT_TROJAN=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && TROJAN_PASSWORD=$(awk -F '"' '/"password"/{print $4}' <<< "$JSON")

  # 获取 vmess + ws key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[6]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[6]}_inbounds.json) && NODE_NAME[17]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[6]}.*/\1/p" <<< "$JSON") && PORT_VMESS_WS=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[17]=$(awk -F '"' '/"uuid"/{print $4}' <<< "$JSON") && VMESS_WS_PATH=$(sed -n 's#.*"path":"/\(.*\)",#\1#p' <<< "$JSON") && WS_SERVER_IP[17]=$(awk  -F '"' '/"WS_SERVER_IP_SHOW"/{print $4}' <<< "$JSON") && CDN[17]=$(awk  -F '"' '/"CDN"/{print $4}' <<< "$JSON") && CDN_PORT[17]=$(awk  -F '"' '/"CDN_PORT"/{print $4}' <<< "$JSON") && [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] && ARGO_DOMAIN=$(awk  -F '"' '/"VMESS_HOST_DOMAIN"/{print $4}' <<< "$JSON") || VMESS_HOST_DOMAIN=$(awk  -F '"' '/"VMESS_HOST_DOMAIN"/{print $4}' <<< "$JSON")

  # 获取 vless + ws + tls key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[7]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[7]}_inbounds.json) && NODE_NAME[18]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[7]}.*/\1/p" <<< "$JSON") && PORT_VLESS_WS=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[18]=$(awk -F '"' '/"uuid"/{print $4}' <<< "$JSON") && VLESS_WS_PATH=$(sed -n 's#.*"path":"/\(.*\)",#\1#p' <<< "$JSON") && WS_SERVER_IP[18]=$(awk  -F '"' '/"WS_SERVER_IP_SHOW"/{print $4}' <<< "$JSON") && CDN[18]=$(awk  -F '"' '/"CDN"/{print $4}' <<< "$JSON") && [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] && CDN_PORT[18]=$(awk  -F '"' '/"CDN_PORT"/{print $4}' <<< "$JSON") && ARGO_DOMAIN=$(awk -F '"' '/"server_name"/{print $4}' <<< "$JSON") || VLESS_HOST_DOMAIN=$(awk -F '"' '/"server_name"/{print $4}' <<< "$JSON")

  # 获取 H2 + Reality key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[8]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[8]}_inbounds.json) && NODE_NAME[19]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[8]}.*/\1/p" <<< "$JSON") && PORT_H2_REALITY=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[19]=$(awk -F '"' '/"uuid"/{print $4}' <<< "$JSON") && REALITY_PRIVATE[19]=$(awk -F '"' '/"private_key"/{print $4}' <<< "$JSON") && REALITY_PUBLIC[19]=$(awk -F '"' '/"public_key"/{print $4}' <<< "$JSON")

  # 获取 gRPC + Reality key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[9]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[9]}_inbounds.json) && NODE_NAME[20]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[9]}.*/\1/p" <<< "$JSON") && PORT_GRPC_REALITY=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[20]=$(awk -F '"' '/"uuid"/{print $4}' <<< "$JSON") && REALITY_PRIVATE[20]=$(awk -F '"' '/"private_key"/{print $4}' <<< "$JSON") && REALITY_PUBLIC[20]=$(awk -F '"' '/"public_key"/{print $4}' <<< "$JSON")

  # 获取 anytls key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[10]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[10]}_inbounds.json) && NODE_NAME[21]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[10]}.*/\1/p" <<< "$JSON") && PORT_ANYTLS=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[21]=$(awk -F '"' '/"password"/{print $4}' <<< "$JSON")

  # 获取 naive key-value
  [ -s ${WORK_DIR}/conf/*_${NODE_TAG[11]}_inbounds.json ] && local JSON=$(cat ${WORK_DIR}/conf/*_${NODE_TAG[11]}_inbounds.json) && NODE_NAME[22]=$(sed -n "s/.*\"tag\":\"\(.*\) ${NODE_TAG[11]}.*/\1/p" <<< "$JSON") && PORT_NAIVE=$(sed -n 's/.*"listen_port":\([0-9]\+\),/\1/gp' <<< "$JSON") && UUID[22]=$(awk -F '"' '/"username"/{print $4; exit}' <<< "$JSON")

  # 兜底：极早期版本 04_experimental.json 无 clash_api（cache_file-only），补全注入。
  # 同时剥离可能残留的 v2ray_api（官方 release 二进制默认不编译该功能，
  # 若旧版脚本已注入会在启动时报 "v2ray api is not included in this build"）。
  # 升级/change 场景 generate_sing_box_base_conf 已统一写入 clash_api，这里无需重复。
  if ! grep -q 'clash_api' ${WORK_DIR}/conf/04_experimental.json 2>/dev/null; then
    CLASH_API_PORT=$(find_free_api_port)
    local EXP_JSON=$(cat ${WORK_DIR}/conf/04_experimental.json)
    printf '%s\n' "$EXP_JSON" | "$DIR/jq" 'del(.experimental.v2ray_api) | .experimental += {
      "clash_api": {
        "external_controller": "127.0.0.1:'"$CLASH_API_PORT"'"
      }
    }' > ${WORK_DIR}/conf/04_experimental.json
    # 补全后立即热加载（SIGHUP）使 clash_api 监听马上生效；
    # 前台同步执行确保信号送达（SIGHUP reload 不断连 SSH）；仅当 sing-box 运行中才 reload
    if pgrep -x sing-box >/dev/null 2>&1; then
      cmd_systemctl reload sing-box
    fi
  fi
}

# 获取 Argo 临时隧道域名
fetch_quicktunnel_domain() {
  unset CLOUDFLARED_PID METRICS_ADDRESS ARGO_DOMAIN
  local QUICKTUNNEL_ERROR_TIME=20
  until [ -n "$ARGO_DOMAIN" ]; do
    local CLOUDFLARED_PID=$(ps -eo pid,args | awk -v work_dir="$WORK_DIR" '$0~(work_dir"/cloudflared"){print $1;exit}')
    [[ -z "$METRICS_ADDRESS" && "$CLOUDFLARED_PID" =~ ^[0-9]+$ ]] && local METRICS_ADDRESS=$(ss -nltp | grep "pid=$CLOUDFLARED_PID" | awk '{print $4}')
    [ -n "$METRICS_ADDRESS" ] && ARGO_DOMAIN=$(wget -qO- http://$METRICS_ADDRESS/quicktunnel | awk -F '"' '{print $4}')
    if [[ ! "$ARGO_DOMAIN" =~ trycloudflare\.com$ ]]; then
      (( QUICKTUNNEL_ERROR_TIME-- )) || true
      [ "$QUICKTUNNEL_ERROR_TIME" = '0' ] && error " $(text 93) "
      sleep 2
    else
      break
    fi
  done

  # 把临时隧道写到 Sing-box 相应的 ws inbounds 文件
  [ -s ${WORK_DIR}/conf/17_${NODE_TAG[6]}_inbounds.json ] && sed -i "s/VMESS_HOST_DOMAIN.*/VMESS_HOST_DOMAIN\": \"$ARGO_DOMAIN\"/" ${WORK_DIR}/conf/17_${NODE_TAG[6]}_inbounds.json
  [ -s ${WORK_DIR}/conf/18_${NODE_TAG[7]}_inbounds.json ] && sed -i "s/\"server_name\":.*/\"server_name\": \"$ARGO_DOMAIN\",/" ${WORK_DIR}/conf/18_${NODE_TAG[7]}_inbounds.json
}

# 安装 sing-box 全家桶
install_sing-box() {
  sing-box_variables
  if [ -n "$PORT_NGINX" ] && ! command -v nginx >/dev/null 2>&1; then
    info "\n $(text 7) nginx \n"
    ${PACKAGE_UPDATE[int]} >/dev/null 2>&1
    ${PACKAGE_INSTALL[int]} nginx >/dev/null 2>&1
    cmd_systemctl disable nginx
  fi
  [ ! -d ${WORK_DIR}/logs ] && mkdir -p ${WORK_DIR}/logs
  [ ! -d ${TEMP_DIR} ] && mkdir -p $TEMP_DIR
  ssl_certificate $TLS_SERVER_DEFAULT
  # 升级时用原来的证书覆盖刚生成的证书，客户端里的证书指纹才不会变。
  restore_preserved_certificate
  hint "\n $(text 2) " && wait
  [ -x "$TEMP_DIR/sing-box" ] || error "\n $(text 42) \n"
  sing-box_json
  echo "${L^^}" > ${WORK_DIR}/language
  cp $TEMP_DIR/sing-box $TEMP_DIR/jq ${WORK_DIR}
  [ -x $TEMP_DIR/qrencode ] && cp $TEMP_DIR/qrencode ${WORK_DIR}

  # 只有确实选择 Argo 时才下载、复制并配置 cloudflared。Hysteria2/TUIC
  # 快装明确为 no_argo，不能因为缺少 cloudflared 输出无关错误。
  if [ "$IS_ARGO" = 'is_argo' ]; then
    if [ ! -x "${WORK_DIR}/cloudflared" ]; then
      if [ ! -x "$TEMP_DIR/cloudflared" ]; then
        wget --no-check-certificate --tries=3 --timeout=15 -qO "$TEMP_DIR/cloudflared" \
          "${GH_PROXY}https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$ARGO_ARCH" 2>/dev/null \
          && chmod +x "$TEMP_DIR/cloudflared"
      fi
      [ -x "$TEMP_DIR/cloudflared" ] || error "\n Cloudflared download failed. Please check the server network and try again. \n"
      cp "$TEMP_DIR/cloudflared" "${WORK_DIR}/cloudflared"
    fi
    [ -n "$ARGO_RUNS" ] && argo_systemd
  fi

  # 如果是 Json Argo，把配置文件复制到工作目录
  [ -n "$ARGO_JSON" ] && cp $TEMP_DIR/tunnel.* ${WORK_DIR}

  # 生成 Nginx 配置文件（先于守护文件，确保 ExecStartPre / start_pre 与最终状态一致）
  [ -n "$PORT_NGINX" ] && export_nginx_conf_file

  # 生成 sing-box systemd 配置文件
  sing-box_systemd

  # 系统启动 sing-box 服务
  cmd_systemctl enable sing-box

  # 等待服务启动
  sleep 2

  # 处理防火墙相关端口
  sync_firewall_rules

  # 检查服务是否成功启动
  if cmd_systemctl status sing-box &>/dev/null; then
    STATUS[0]=$(text 28)
    info "\n Sing-box $(text 28) $(text 37) \n"
  else
    STATUS[0]=$(text 27)
    error "\n Sing-box $(text 27) $(text 38) \n"
    # 如果启动失败，再尝试重启
    cmd_systemctl restart sing-box
  fi

  # 如果配置了 Argo，也启动 Argo 服务；双协议快装则关闭遗留的 Argo 服务。
  [ "$IS_ARGO" = 'no_argo' ] && [ -s ${ARGO_DAEMON_FILE} ] && cmd_systemctl disable argo
  if [ "$IS_ARGO" = 'is_argo' ] && [ -s ${ARGO_DAEMON_FILE} ]; then
    cmd_systemctl enable argo

    sleep 2

    # 检查 Argo 服务是否成功启动
    if cmd_systemctl status argo &>/dev/null; then
      STATUS[1]=$(text 28)
      info "\n Argo $(text 28) $(text 37) \n"
    else
      STATUS[1]=$(text 27)
      error "\n Argo $(text 27) $(text 38) \n"
      # 如果启动失败，再尝试重启
      cmd_systemctl restart argo
    fi
  fi
}

export_list() {
  IS_INSTALL=$1

  check_install status_only

  # 白名单是安装配置的一部分；升级或执行 -N 重新生成订阅时必须保留，
  # 否则未再次传参会意外清空用户已设置的直连域名。
  local CAMPUS_DIRECT_DOMAINS_FILE="${WORK_DIR}/users/campus-direct-domains"
  if [ "$CAMPUS_DIRECT_DOMAINS_EXPLICIT" = true ]; then
    mkdir -p "${WORK_DIR}/users"
    printf '%s\n' "$CAMPUS_DIRECT_DOMAINS" > "$CAMPUS_DIRECT_DOMAINS_FILE"
    chmod 600 "$CAMPUS_DIRECT_DOMAINS_FILE"
  elif [ -s "$CAMPUS_DIRECT_DOMAINS_FILE" ]; then
    IFS= read -r CAMPUS_DIRECT_DOMAINS < "$CAMPUS_DIRECT_DOMAINS_FILE"
  fi

  [ "$IS_INSTALL" != 'install' ] && fetch_nodes_value
  [ "$IS_SUB" = 'is_sub' ] && ensure_subscribe_token
  # 升级已有 Hysteria2 安装时，-N 同样要撤销旧的公共 Nginx 路由；
  # 否则旧令牌在下一次修改协议前仍会短暂可用。
  if [ "$IS_INSTALL" != 'install' ] && is_strict_multi_user_mode && [ -n "$PORT_NGINX" ]; then
    export_nginx_conf_file
    nginx_sync
  fi

  # IPv6 时的 IP 处理
  if [[ "$SERVER_IP" =~ : ]]; then
    SERVER_IP_1="[$SERVER_IP]"
    SERVER_IP_2="[[$SERVER_IP]]"
  else
    SERVER_IP_1="$SERVER_IP"
    SERVER_IP_2="$SERVER_IP"
  fi

  # 使用 Argo 时，获取临时隧道域名
  ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1 && [ "$IS_ARGO" = 'is_argo' ] && [ -z "$ARGO_DOMAIN" ] && [[ "${STATUS[1]}" = "$(text 28)" || "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]] && fetch_quicktunnel_domain

  # 严格模式的 list 不会保存公共节点地址。升级时若无法重新发现 IP，保留先前已验证的基地址，
  # 绝不能把它覆盖成 http://:PORT。
  local SAVED_SUBSCRIBE_ADDRESS=''
  [ -s "${WORK_DIR}/users/subscription-base-url" ] && IFS= read -r SAVED_SUBSCRIBE_ADDRESS < "${WORK_DIR}/users/subscription-base-url"
  if is_strict_multi_user_mode && [ -z "$SERVER_IP" ] && is_valid_subscription_base_url "$SAVED_SUBSCRIBE_ADDRESS"; then
    SUBSCRIBE_ADDRESS="${SAVED_SUBSCRIBE_ADDRESS%/}"
  elif [[ "$ARGO_TYPE" = 'is_token_argo' || "$ARGO_TYPE" = 'is_json_argo' ]]; then
    SUBSCRIBE_ADDRESS="https://$ARGO_DOMAIN"
  else
    SUBSCRIBE_ADDRESS="http://${SERVER_IP_1}:${PORT_NGINX}"
  fi
  if is_strict_multi_user_mode && ! is_valid_subscription_base_url "${SUBSCRIBE_ADDRESS%/}"; then
    warning " Cannot determine the subscription server address. Restore ${WORK_DIR}/users/subscription-base-url before running -N."
    return 1
  fi
  # 只作为 sb-user 渲染专属订阅时的内部占位地址，绝不由 Nginx 对外提供。
  local PROXY_PROVIDERS_URL="${SUBSCRIBE_ADDRESS}/${SUBSCRIBE_TOKEN}/proxies"
  is_strict_multi_user_mode && PROXY_PROVIDERS_URL='http://127.0.0.1/strict-internal/proxies'

  # v1.3.0 (2025.11.10)及之后 reality 使用 xtls-rprx-vision 流控替代多路复用 multiplex，但为了兼容旧版本已安装的客户端 URI，在这里作判断
  if [ -n "$PORT_XTLS_REALITY" ]; then
    local FLOW="$(awk -F '"' '/"flow"/{print $4}' ${WORK_DIR}/conf/*_${NODE_TAG[0]}_inbounds.json)"

    if [ "${FLOW}" = 'xtls-rprx-vision' ]; then
      local VISION_OR_MUX_SHADOWROCKET='xtls=2' && local VISION_FLOW='&flow=xtls-rprx-vision' && local VISION_OR_MUX_CLASH=', flow: xtls-rprx-vision' && local MULTIPLEX_PADDING_ENABLED='false' && local VISION_BRUTAL_ENABLED='false'
    else
      local VISION_OR_MUX_SHADOWROCKET='mux=1' && local MULTIPLEX_PADDING_ENABLED='true' && local VISION_BRUTAL_ENABLED="${IS_BRUTAL}"
    fi
  fi

  # 获取自签证书指纹。origin rules 或者 argo 回源的是由 Google Trust Services（谷歌信任服务）作为中间 CA（CN=WE1）签发，受信任的证书（非自签名）
  local SELF_SIGNED_FINGERPRINT_SHA256=$(openssl x509 -fingerprint -noout -sha256 -in ${WORK_DIR}/cert/cert.pem | awk -F '=' '{print $NF}')
  local SELF_SIGNED_FINGERPRINT_BASE64=$(openssl x509 -in ${WORK_DIR}/cert/cert.pem -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | openssl enc -base64)

  local CERT_URL_1=$(awk '{printf "%s,", $0}' ${WORK_DIR}/cert/cert.pem | sed 's/ /%20/g; s/,$//') &&
  local CERT_URL_2=$(awk '{printf "%s\\r\\n", $0}' ${WORK_DIR}/cert/cert.pem)
  [ -s ${WORK_DIR}/cert/cert_200.pem ] &&
  local CERT_200_URL_1=$(awk '{printf "%s,", $0}' ${WORK_DIR}/cert/cert_200.pem | sed 's/,$//') &&
  local CERT_200_URL_2=$(awk '{printf "%s\\r\\n", $0}' ${WORK_DIR}/cert/cert_200.pem)

  # 从自签证书的 SAN 中读取当前使用的 SNI，优先取 SAN，退回到 CN
  local TLS_SERVER=$(openssl x509 -noout -ext subjectAltName -in ${WORK_DIR}/cert/cert.pem 2>/dev/null | awk -F 'DNS:' '/DNS:/{gsub(/,.*/, "", $2); print $2}')

  # naive 协议的特殊处理
  if [ -n "$PORT_NAIVE" ]; then
    # 在 -n 查看节点时，如 cert_200.pem 过期 / 缺失 / SNI 不一致则自动更新
    ssl_certificate "$TLS_SERVER" naive_only

    # 读取 naive 自签证书并格式化为 JSON 字符串数组内容；多行/单行位置共用这一个变量
    local CERT200_JSON=$(awk 'BEGIN{sep=""} {gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); printf "%s\"%s\"", sep, $0; sep=",\n"}' "${WORK_DIR}/cert/cert_200.pem")

    # 获取 naive 自签名证书的指纹
    local SELF_SIGNED_200_FINGERPRINT_SHA256=$(openssl x509 -fingerprint -noout -sha256 -in ${WORK_DIR}/cert/cert_200.pem | awk -F '=' '{print $NF}')
  fi

  # 生成各订阅文件
  # 生成 Clash proxy providers 订阅文件
  local CLASH_SUBSCRIBE='proxies:'

  if [ -n "$PORT_XTLS_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_XTLS_REALITY="- {name: \"${NODE_NAME[11]} ${NODE_TAG[0]}${CLASH_SUF}\", type: vless, server: ${ip}, port: ${PORT_XTLS_REALITY}, uuid: ${UUID[11]}, network: tcp, udp: true, tls: true${VISION_OR_MUX_CLASH}, servername: ${TLS_SERVER}, client-fingerprint: ${FINGER_PRINT}, reality-opts: {public-key: ${REALITY_PUBLIC[11]}, short-id: \"\"}, smux: { enabled: ${MULTIPLEX_PADDING_ENABLED}, protocol: 'h2mux', padding: ${MULTIPLEX_PADDING_ENABLED}, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${VISION_BRUTAL_ENABLED}, up: '1000 Mbps', down: '1000 Mbps' } }"
      local CLASH_SUBSCRIBE+="
  $CLASH_XTLS_REALITY
"
    done
  fi
  if [ -n "$PORT_HYSTERIA2" ]; then
    [[ -n "$PORT_HOPPING_START" && -n "$PORT_HOPPING_END" ]] && local CLASH_HOPPING=" ports: ${PORT_HOPPING_START}-${PORT_HOPPING_END}, hop-interval: 30,"
    local HY2_UP=${HY2_UP:-200}
    local HY2_DOWN=${HY2_DOWN:-1000}
    local CLASH_REALM_OPTS=""
    if [ "$IS_HY2_REALM" = 'is_hy2_realm' ]; then
      HY2_REALM_ID="${HY2_REALM_ID:-${UUID[12]}}"
      CLASH_REALM_OPTS=", realm-opts: {enable: true, server-url: \"https://realm.hy2.io\", token: public, realm-id: \"${HY2_REALM_ID}\", stun-servers: [turn.cloudflare.com:3478, stun.nextcloud.com:3478, stun.sip.us:3478, global.stun.twilio.com:3478]}"
    fi
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_HYSTERIA2="- {name: \"${NODE_NAME[12]} ${NODE_TAG[1]}${CLASH_SUF}\", type: hysteria2, server: ${ip}, port: ${PORT_HYSTERIA2},${CLASH_HOPPING} up: \"${HY2_UP} Mbps\", down: \"${HY2_DOWN} Mbps\", password: ${UUID[12]}, sni: ${TLS_SERVER}, skip-cert-verify: false, fingerprint: ${SELF_SIGNED_FINGERPRINT_SHA256}${CLASH_REALM_OPTS}}"
      local CLASH_SUBSCRIBE+="
  $CLASH_HYSTERIA2
"
    done
  fi

  if [ -n "$PORT_TUIC" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_TUIC="- {name: \"${NODE_NAME[13]} ${NODE_TAG[2]}${CLASH_SUF}\", type: tuic, server: ${ip}, port: ${PORT_TUIC}, uuid: ${UUID[13]}, password: ${TUIC_PASSWORD}, alpn: [h3], reduce-rtt: true, request-timeout: 8000, udp-relay-mode: native, congestion-controller: $TUIC_CONGESTION_CONTROL, sni: ${TLS_SERVER}, skip-cert-verify: false, fingerprint: ${SELF_SIGNED_FINGERPRINT_SHA256}}"
      local CLASH_SUBSCRIBE+="
  $CLASH_TUIC
"
    done
  fi
  if [ -n "$PORT_SHADOWTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_SHADOWTLS="- {name: \"${NODE_NAME[14]} ${NODE_TAG[3]}${CLASH_SUF}\", type: ss, server: ${ip}, port: ${PORT_SHADOWTLS}, cipher: $SHADOWTLS_METHOD, password: $SHADOWTLS_PASSWORD, plugin: shadow-tls, client-fingerprint: ${FINGER_PRINT}, plugin-opts: {host: ${TLS_SERVER}, password: \"${UUID[14]}\", version: 3}, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }"
      local CLASH_SUBSCRIBE+="
  $CLASH_SHADOWTLS
"
    done
  fi

  if [ -n "$PORT_SHADOWSOCKS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_SHADOWSOCKS="- {name: \"${NODE_NAME[15]} ${NODE_TAG[4]}${CLASH_SUF}\", type: ss, server: ${ip}, port: $PORT_SHADOWSOCKS, cipher: ${SHADOWSOCKS_METHOD}, password: ${SHADOWSOCKS_PASSWORD}, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }"
      local CLASH_SUBSCRIBE+="
  $CLASH_SHADOWSOCKS
"
    done
  fi
  if [ -n "$PORT_TROJAN" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_TROJAN="- {name: \"${NODE_NAME[16]} ${NODE_TAG[5]}${CLASH_SUF}\", type: trojan, server: ${ip}, port: $PORT_TROJAN, password: $TROJAN_PASSWORD, client-fingerprint: ${FINGER_PRINT}, sni: ${TLS_SERVER}, skip-cert-verify: false, fingerprint: ${SELF_SIGNED_FINGERPRINT_SHA256}, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }"
      local CLASH_SUBSCRIBE+="
  $CLASH_TROJAN
"
    done
  fi
  if [ -n "$PORT_VMESS_WS" ]; then
    local VMESS_CDN_PORT=${CDN_PORT[17]:-80}
    local VMESS_CDN_SERVER=$(format_uri_host "${CDN[17]}")
    if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local CLASH_VMESS_WS="- {name: \"${NODE_NAME[17]} ${NODE_TAG[6]}\", type: vmess, server: ${VMESS_CDN_SERVER}, port: ${VMESS_CDN_PORT}, uuid: ${UUID[17]}, udp: true, tls: false, alterId: 0, cipher: auto, network: ws, ws-opts: { path: \"/$VMESS_WS_PATH\", headers: {Host: $ARGO_DOMAIN} }, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }" &&
      local CLASH_SUBSCRIBE+="
  $CLASH_VMESS_WS
"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && CLASH_SUBSCRIBE+="
  # $(text 94)
"
    else
      local CLASH_VMESS_WS="- {name: \"${NODE_NAME[17]} ${NODE_TAG[6]}\", type: vmess, server: ${VMESS_CDN_SERVER}, port: ${VMESS_CDN_PORT}, uuid: ${UUID[17]}, udp: true, tls: false, alterId: 0, cipher: auto, network: ws, ws-opts: { path: \"/$VMESS_WS_PATH\", headers: {Host: $VMESS_HOST_DOMAIN} }, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }" &&
      local WS_SERVER_IP_SHOW=${WS_SERVER_IP[17]} && local TYPE_HOST_DOMAIN=$VMESS_HOST_DOMAIN && local TYPE_PORT_WS=$PORT_VMESS_WS &&
      local CLASH_SUBSCRIBE+="
  $CLASH_VMESS_WS

  # $(text 52)
"
    fi
  fi

  if [ -n "$PORT_VLESS_WS" ]; then
    local VLESS_CDN_PORT=${CDN_PORT[18]:-443}
    local VLESS_CDN_SERVER=$(format_uri_host "${CDN[18]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local CLASH_VLESS_WS="- {name: \"${NODE_NAME[18]} ${NODE_TAG[7]}\", type: vless, server: ${VLESS_CDN_SERVER}, port: ${VLESS_CDN_PORT}, uuid: ${UUID[18]}, udp: true, tls: true, servername: $ARGO_DOMAIN, network: ws, skip-cert-verify: false, ws-opts: { path: \"/$VLESS_WS_PATH\", headers: {Host: $ARGO_DOMAIN}, max-early-data: 2560, early-data-header-name: Sec-WebSocket-Protocol }, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }" &&
      local CLASH_SUBSCRIBE+="
  $CLASH_VLESS_WS
"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && CLASH_SUBSCRIBE+="
  # $(text 94)
"
    else
      local CLASH_VLESS_WS="- {name: \"${NODE_NAME[18]} ${NODE_TAG[7]}\", type: vless, server: ${VLESS_CDN_SERVER}, port: ${VLESS_CDN_PORT}, uuid: ${UUID[18]}, udp: true, tls: true, servername: $VLESS_HOST_DOMAIN, network: ws, skip-cert-verify: false, ws-opts: { path: \"/$VLESS_WS_PATH\", headers: {Host: $VLESS_HOST_DOMAIN}, max-early-data: 2560, early-data-header-name: Sec-WebSocket-Protocol }, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }" &&
      local WS_SERVER_IP_SHOW=${WS_SERVER_IP[18]} && local TYPE_HOST_DOMAIN=$VLESS_HOST_DOMAIN && local TYPE_PORT_WS=$PORT_VLESS_WS &&
      local CLASH_SUBSCRIBE+="
  $CLASH_VLESS_WS

  # $(text 52)
"
    fi
  fi

  if [ -n "$PORT_H2_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_H2_REALITY="- {name: \"${NODE_NAME[19]} ${NODE_TAG[8]}${CLASH_SUF}\", type: vless, server: ${ip}, port: ${PORT_H2_REALITY}, uuid: ${UUID[19]}, network: http, tls: true, servername: ${TLS_SERVER}, client-fingerprint: ${FINGER_PRINT}, reality-opts: { public-key: ${REALITY_PUBLIC[19]}, short-id: \"\" }, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }"
      local CLASH_SUBSCRIBE+="
  $CLASH_H2_REALITY
"
    done
  fi

  if [ -n "$PORT_GRPC_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_GRPC_REALITY="- {name: \"${NODE_NAME[20]} ${NODE_TAG[9]}${CLASH_SUF}\", type: vless, server: ${ip}, port: ${PORT_GRPC_REALITY}, uuid: ${UUID[20]}, network: grpc, tls: true, udp: true, flow: , client-fingerprint: ${FINGER_PRINT}, servername: ${TLS_SERVER}, grpc-opts: {  grpc-service-name: \"grpc\" }, reality-opts: { public-key: ${REALITY_PUBLIC[20]}, short-id: \"\" }, smux: { enabled: true, protocol: 'h2mux', padding: true, max-connections: '8', min-streams: '16', statistic: true, only-tcp: false }, brutal-opts: { enabled: ${IS_BRUTAL}, up: '1000 Mbps', down: '1000 Mbps' } }"
      local CLASH_SUBSCRIBE+="
  $CLASH_GRPC_REALITY
"
    done
  fi

  if [ -n "$PORT_ANYTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local CLASH_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && CLASH_SUF=" [${ip}]"
      local CLASH_ANYTLS="- {name: \"${NODE_NAME[21]} ${NODE_TAG[10]}${CLASH_SUF}\", type: anytls, server: ${ip}, port: $PORT_ANYTLS, password: ${UUID[21]}, client-fingerprint: ${FINGER_PRINT}, udp: true, idle-session-check-interval: 30, idle-session-timeout: 30, sni: ${TLS_SERVER}, skip-cert-verify: false, fingerprint: ${SELF_SIGNED_FINGERPRINT_SHA256} }"
      local CLASH_SUBSCRIBE+="
  $CLASH_ANYTLS
"
    done
  fi

  echo -n "${CLASH_SUBSCRIBE}" | sed -E '/^[ ]*#|^--/d' | sed '/^$/d' > ${WORK_DIR}/subscribe/proxies

  # 后台生成 clash 订阅配置文件
  {
    # 模板1: 使用 proxy providers
    cat ${TEMP_DIR}/clash | sed "s#NODE_NAME#${NODE_NAME_CONFIRM}#g; s#PROXY_PROVIDERS_URL#$PROXY_PROVIDERS_URL#" > ${WORK_DIR}/subscribe/clash

    # 模板2: 不使用 proxy providers
    # 从已生成的多 IP Clash 订阅中抽取节点行（排除 h2-reality，与旧版 Clash2 行为一致）
    mapfile -t CLASH2_PROXY_INSERT < <(printf '%s\n' "$CLASH_SUBSCRIBE" | sed '1d' | sed -E '/^[ ]*#|^--/d' | sed '/^$/d' | grep -v 'network: http')
    mapfile -t CLASH2_PROXY_GROUPS_INSERT < <(printf '%s\n' "${CLASH2_PROXY_INSERT[@]}" | sed -E 's/.*name: "([^"]+)".*/- \1/')

    CLASH2_YAML=$(cat ${TEMP_DIR}/clash2)
    for x in ${!CLASH2_PROXY_INSERT[@]}; do
      CLASH2_YAML=$(sed "/proxy-groups:/i\${CLASH2_PROXY_INSERT[x]}" <<< "$CLASH2_YAML"); CLASH2_YAML=$(sed -E "/- name: (♻️ 自动选择|📲 电报消息|💬 OpenAi|📹 油管视频|🎥 奈飞视频|📺 巴哈姆特|📺 哔哩哔哩|🌍 国外媒体|🌏 国内媒体|📢 谷歌FCM|Ⓜ️ 微软Bing|Ⓜ️ 微软云盘|Ⓜ️ 微软服务|🍎 苹果服务|🎮 游戏平台|🎶 网易音乐|🎯 全球直连)|^rules:$/i\      ${CLASH2_PROXY_GROUPS_INSERT[x]}" <<< "$CLASH2_YAML")
    done
    echo "$CLASH2_YAML" > ${WORK_DIR}/subscribe/clash2

    rm -f ${TEMP_DIR}/clash{,2}
  } &>/dev/null

  # 生成校园网免流 Clash 订阅。
  # 公网地址不再按 DNS 返回的 A/AAAA 记录分流：除直连网段和域名白名单外，一律走免流节点。
  if [ "$IS_SUB" = 'is_sub' ]; then
    local CAMPUS_RULES="" CAMPUS_DOMAIN_RULES="" _cidr _domain _cidr_type
    for _cidr in ${CAMPUS_DIRECT_CIDR//,/ }; do
      # no-resolve：目标是域名时跳过，避免为判断是否校园网地址而查询 DNS。
      # 只有连接目标本身已是该网段内的 IP 时才直连。
      if [[ "$_cidr" == *:* ]]; then _cidr_type="IP-CIDR6"; else _cidr_type="IP-CIDR"; fi
      CAMPUS_RULES+="  - ${_cidr_type},${_cidr},DIRECT,no-resolve"$'\n'
    done
    # 仅接受域名，避免把用户传入的内容直接写进 YAML 规则。DOMAIN-SUFFIX 会匹配该域名及其全部子域名。
    for _domain in ${CAMPUS_DIRECT_DOMAINS//,/ }; do
      _domain=${_domain,,}
      # 允许用户传入域名，也允许误填完整 URL；路径和端口不参与 Clash 的域名匹配。
      _domain=${_domain#http://}
      _domain=${_domain#https://}
      _domain=${_domain%%/*}
      _domain=${_domain%%:*}
      _domain=${_domain#.}
      if [[ "$_domain" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$ ]]; then
        CAMPUS_DOMAIN_RULES+="  - DOMAIN-SUFFIX,${_domain},DIRECT"$'\n'
      else
        warning "忽略无效的校园网直连域名：${_domain}（请填写域名或 http(s) URL，例如 neu.edu.cn）"
      fi
    done
    cat > ${WORK_DIR}/subscribe/clash-campus-free << EOF
mixed-port: 7890
allow-lan: true
bind-address: '*'
mode: rule
find-process-mode: always
log-level: info
ipv6: true
external-controller: 127.0.0.1:10000
experimental:
  ignore-resolve-fail: true
sniffer:
  enable: true
  override-destination: true
  force-dns-mapping: true
  parse-pure-ip: true
  sniff:
    HTTP:
      ports: [80, 8080-8880]
      override-destination: true
    TLS:
      ports: [443, 8443]
      override-destination: true
    QUIC:
      ports: [443, 8443]
      override-destination: true

# 校园网免流：fake-ip 先按域名分流。免流和广告不在本机解析国外域名；
# 只有直连时才向国内 DNS 查询真实地址。校园网会丢弃国外域名的明文 DNS。
dns:
  enable: true
  ipv6: true
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  use-hosts: true
  default-nameserver:
    - 223.5.5.5
    - 119.29.29.29
  nameserver:
    - 223.5.5.5
    - 119.29.29.29

proxy-providers:
  所有节点:
    type: http
    url: ${PROXY_PROVIDERS_URL}
    interval: 3600
    # 同一条节点会同时出现在「所有节点」和「仅IPv6节点」里。
    # 新版 Clash 不允许不同分组使用相同节点名，否则会标成 ambiguous 且无法点选。
    override:
      additional-suffix: " |v4v6"
    health-check:
      enable: true
      url: https://www.gstatic.com/generate_204
      interval: 300

  仅IPv6节点:
    type: http
    url: ${PROXY_PROVIDERS_URL}
    interval: 3600
    # 节点名后缀是 [IP]，IPv6 地址含冒号，IPv4 不含 → 只留 IPv6。过滤发生在加后缀之前。
    filter: ".*:.*"
    override:
      additional-suffix: " |v6"
    health-check:
      enable: true
      url: https://www.gstatic.com/generate_204
      interval: 300

rule-providers:
  # GitHub 直连白名单，支持 DOMAIN / DOMAIN-SUFFIX / PROCESS-NAME 等 classical 规则。
  # 客户端首次加载时下载，此后每 300 秒更新；仅更新节点不保证同步规则集。
  direct-whitelist:
    type: http
    behavior: classical
    format: yaml
    url: "https://raw.githubusercontent.com/SkYFly2233/NEU-campus-free/main/rules/direct.yaml"
    path: ./ruleset/direct-whitelist.yaml
    interval: 300

  # 广告屏蔽规则集：Loyalsoldier 维护的广告/追踪域名列表。
  # RULE-SET 只能引用 rule-providers，不能放在 proxy-providers 中。
  reject:
    type: http
    behavior: domain
    url: "https://cdn.jsdelivr.net/gh/Loyalsoldier/clash-rules@release/reject.txt"
    path: ./ruleset/reject.yaml
    interval: 86400

proxies:

# 三个代理组
proxy-groups:
  # 1. 节点选择：直接手动选择真实节点，不再嵌套“自动选择”子组
  - name: 🚀 节点选择
    type: select
    use: ['所有节点']

  # 2. 自动选择：只测 IPv6 节点，自动选延迟最低的 IPv6
  - name: ♻️ 自动选择
    type: url-test
    url: http://www.gstatic.com/generate_204
    interval: 300
    tolerance: 50
    use: ['仅IPv6节点']

  # 3. 免流节点：自动选择优先，其次节点选择，再列出 IPv6/IPv4 真实节点
  - name: 🆓 免流节点
    type: select
    proxies: ['♻️ 自动选择', '🚀 节点选择']
    use: ['所有节点']

  # 4. 广告屏蔽：命中广告规则集的请求直接拒绝，默认 REJECT，可切 DIRECT 放行
  - name: 🛑 全球拦截
    type: select
    proxies: [REJECT, DIRECT]

# 规则顺序：域名/进程白名单 → 广告拦截 → 校园网域名 → 校园网与内网 IP（no-resolve）→ 其余免流。
# no-resolve 使域名请求跳过 IP 规则，不再为国外网站做本机 DNS。禁止 IP-CIDR6,::/0，否则全部 IPv6 会直连。
rules:
  - RULE-SET,direct-whitelist,DIRECT
  - PROCESS-NAME,GameViewer.exe,DIRECT
  - PROCESS-NAME,GameViewerServer.exe,DIRECT
  - PROCESS-NAME,Moonlight.exe,DIRECT
  - PROCESS-NAME,Sunshine.exe,DIRECT
  - PROCESS-NAME,ToDesk.exe,DIRECT
  - DOMAIN-SUFFIX,neu.edu.cn,DIRECT
  - RULE-SET,reject,🛑 全球拦截
${CAMPUS_DOMAIN_RULES}${CAMPUS_RULES}  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
  - IP-CIDR,100.64.0.0/10,DIRECT,no-resolve
  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,169.254.0.0/16,DIRECT,no-resolve
  - IP-CIDR,224.0.0.0/4,DIRECT,no-resolve
  # 其余所有公网地址（包括 IPv4 与 IPv6）→ 免流节点
  - MATCH,🆓 免流节点
EOF
  fi

  # 生成 ShadowRocket 订阅配置文件
  if [ -n "$PORT_XTLS_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
vless://$(echo -n "auto:${UUID[11]}@${ip2}:${PORT_XTLS_REALITY}" | base64 -w0)?remarks=${NODE_NAME[11]// /%20}%20${NODE_TAG[0]}${suf}&tls=1&peer=${TLS_SERVER}&${VISION_OR_MUX_SHADOWROCKET}&pbk=${REALITY_PUBLIC[11]}
"
    done
  fi
  if [ -n "$PORT_HYSTERIA2" ]; then
    local SHADOWROCKET_PARAMS="peer=${TLS_SERVER}&hpkp=${SELF_SIGNED_FINGERPRINT_SHA256}&obfs=none&upmbps=${HY2_UP}&downmbps=${HY2_DOWN}"
    [[ -n "$PORT_HOPPING_START" && -n "$PORT_HOPPING_END" ]] && SHADOWROCKET_PARAMS+="&keepalive=30&mport=${PORT_HYSTERIA2},${PORT_HOPPING_START}-${PORT_HOPPING_END}"
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
hysteria2://${UUID[12]}@${ip1}:${PORT_HYSTERIA2}?${SHADOWROCKET_PARAMS}#${NODE_NAME[12]// /%20}%20${NODE_TAG[1]}${suf}
"
    done
  fi
  if [ -n "$PORT_TUIC" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
tuic://${TUIC_PASSWORD}:${UUID[13]}@${ip2}:${PORT_TUIC}?peer=${TLS_SERVER}&congestion_control=$TUIC_CONGESTION_CONTROL&udp_relay_mode=native&alpn=h3&hpkp=${SELF_SIGNED_FINGERPRINT_SHA256}#${NODE_NAME[13]// /%20}%20${NODE_TAG[2]}${suf}
"
    done
  fi
  if [ -n "$PORT_SHADOWTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
ss://$(echo -n "$SHADOWTLS_METHOD:$SHADOWTLS_PASSWORD@${ip2}:${PORT_SHADOWTLS}" | base64 -w0)?shadow-tls=$(echo -n "{\"version\":\"3\",\"host\":\"${TLS_SERVER}\",\"password\":\"${UUID[14]}\"}" | base64 -w0)#${NODE_NAME[14]// /%20}%20${NODE_TAG[3]}${suf}
"
    done
  fi
  if [ -n "$PORT_SHADOWSOCKS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
ss://$(echo -n "${SHADOWSOCKS_METHOD}:${SHADOWSOCKS_PASSWORD}@${ip2}:$PORT_SHADOWSOCKS" | base64 -w0)#${NODE_NAME[15]// /%20}%20${NODE_TAG[4]}${suf}
"
    done
  fi
  if [ -n "$PORT_TROJAN" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
trojan://${TROJAN_PASSWORD}@${ip1}:$PORT_TROJAN?peer=${TLS_SERVER}&hpkp=${SELF_SIGNED_FINGERPRINT_SHA256}#${NODE_NAME[16]// /%20}%20${NODE_TAG[5]}${suf}
"
    done
  fi
  if [ -n "$PORT_VMESS_WS" ]; then
    local VMESS_CDN_PORT=${CDN_PORT[17]:-80}
    local VMESS_CDN_HOST=$(format_uri_host "${CDN[17]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local SHADOWROCKET_SUBSCRIBE+="
----------------------------
vmess://$(echo -n "auto:${UUID[17]}@${VMESS_CDN_HOST}:${VMESS_CDN_PORT}" | base64 -w0)?remarks=${NODE_NAME[17]// /%20}%20${NODE_TAG[6]}&obfsParam=$ARGO_DOMAIN&path=/$VMESS_WS_PATH&obfs=websocket&alterId=0
"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && SHADOWROCKET_SUBSCRIBE+="
  # $(text 94)
"
    else
      WS_SERVER_IP_SHOW=${WS_SERVER_IP[17]} && TYPE_HOST_DOMAIN=$VMESS_HOST_DOMAIN && TYPE_PORT_WS=$PORT_VMESS_WS && local SHADOWROCKET_SUBSCRIBE+="
----------------------------
vmess://$(echo -n "auto:${UUID[17]}@${VMESS_CDN_HOST}:${VMESS_CDN_PORT}" | base64 -w0)?remarks=${NODE_NAME[17]// /%20}%20${NODE_TAG[6]}&obfsParam=$VMESS_HOST_DOMAIN&path=/$VMESS_WS_PATH&obfs=websocket&alterId=0

# $(text 52)
"
    fi
  fi

  if [ -n "$PORT_VLESS_WS" ]; then
    local VLESS_CDN_PORT=${CDN_PORT[18]:-443}
    local VLESS_CDN_HOST=$(format_uri_host "${CDN[18]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local SHADOWROCKET_SUBSCRIBE+="
----------------------------
vless://$(echo -n "auto:${UUID[18]}@${VLESS_CDN_HOST}:${VLESS_CDN_PORT}" | base64 -w0)?remarks=${NODE_NAME[18]// /%20}%20${NODE_TAG[7]}&obfsParam=$ARGO_DOMAIN&path=/$VLESS_WS_PATH?ed=2560&obfs=websocket&tls=1&peer=$ARGO_DOMAIN
"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && SHADOWROCKET_SUBSCRIBE+="
  # $(text 94)
"
    else
      WS_SERVER_IP_SHOW=${WS_SERVER_IP[18]} && TYPE_HOST_DOMAIN=$VLESS_HOST_DOMAIN && TYPE_PORT_WS=$PORT_VLESS_WS && local SHADOWROCKET_SUBSCRIBE+="
----------------------------
vless://$(echo -n "auto:${UUID[18]}@${VLESS_CDN_HOST}:${VLESS_CDN_PORT}" | base64 -w0)?remarks=${NODE_NAME[18]// /%20}%20${NODE_TAG[7]}&obfsParam=$VLESS_HOST_DOMAIN&path=/$VLESS_WS_PATH?ed=2560&obfs=websocket&tls=1&peer=$VLESS_HOST_DOMAIN

# $(text 52)
"
    fi
  fi

  if [ -n "$PORT_H2_REALITY" ]; then
    local SHADOWROCKET_SUBSCRIBE+="
----------------------------"
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
vless://$(echo -n auto:${UUID[19]}@${ip2}:${PORT_H2_REALITY} | base64 -w0)?remarks=${NODE_NAME[19]// /%20}%20${NODE_TAG[8]}${suf}&path=/&obfs=h2&tls=1&peer=${TLS_SERVER}&alpn=h2&mux=1&pbk=${REALITY_PUBLIC[19]}
"
    done
  fi
  if [ -n "$PORT_GRPC_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
vless://$(echo -n "auto:${UUID[20]}@${ip2}:${PORT_GRPC_REALITY}" | base64 -w0)?remarks=${NODE_NAME[20]// /%20}%20${NODE_TAG[9]}${suf}&path=grpc&obfs=grpc&tls=1&peer=${TLS_SERVER}&pbk=${REALITY_PUBLIC[20]}
"
    done
  fi
  if [ -n "$PORT_ANYTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
anytls://${UUID[21]}@${ip1}:${PORT_ANYTLS}?peer=${TLS_SERVER}&udp=1&hpkp=${SELF_SIGNED_FINGERPRINT_SHA256}#${NODE_NAME[21]// /%20}%20${NODE_TAG[10]}${suf}
"
    done
  fi
  if [ -n "$PORT_NAIVE" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip2="[[$ip]]"; else local ip2="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local SHADOWROCKET_SUBSCRIBE+="
http2://$(echo -n "${UUID[22]}:${UUID[22]}@${ip2}:${PORT_NAIVE}" | base64 -w0)?peer=${TLS_SERVER}&alpn=h2,http/1.1&padding=1&uot=2&hpkp=${SELF_SIGNED_200_FINGERPRINT_SHA256}#${NODE_NAME[22]// /%20}%20${NODE_TAG[11]}%20http2${suf}

http3://$(echo -n "${UUID[22]}:${UUID[22]}@${ip2}:${PORT_NAIVE}" | base64 -w0)?peer=${TLS_SERVER}&alpn=h3&padding=1&hpkp=${SELF_SIGNED_200_FINGERPRINT_SHA256}#${NODE_NAME[22]// /%20}%20${NODE_TAG[11]}%20http3${suf}
"
    done
  fi
  echo -n "$SHADOWROCKET_SUBSCRIBE" | sed -E '/^[ ]*#|^--/d' | sed '/^$/d' | base64 -w0 > ${WORK_DIR}/subscribe/shadowrocket

  # 生成 V2rayN 订阅文件
  if [ -n "$PORT_XTLS_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
vless://${UUID[11]}@${ip1}:${PORT_XTLS_REALITY}?encryption=none${VISION_FLOW}&security=reality&sni=${TLS_SERVER}&fp=${FINGER_PRINT}&pbk=${REALITY_PUBLIC[11]}&type=tcp&headerType=none#${NODE_NAME[11]// /%20}%20${NODE_TAG[0]}${suf}"
    done
  fi

  if [ -n "$PORT_HYSTERIA2" ]; then
    [[ -n "$PORT_HOPPING_START" && -n "$PORT_HOPPING_END" ]] && local V2RAYN_PARAMS=",\"Ports\":\"${PORT_HOPPING_START}-${PORT_HOPPING_END}\",\"HopInterval\":\"30s\""
    local REALM_PARAMS=""
    [ "$IS_HY2_REALM" = 'is_hy2_realm' ] && REALM_PARAMS="\"Hy2RealmUrl\":\"realm://public@realm.hy2.io:443/${UUID[12]}?stun=stun.nextcloud.com:3478&stun=stun.sip.us:3478&stun=turn.cloudflare.com:3478&stun=global.stun.twilio.com:3478\","
    for ip in "${SERVER_IPS[@]}"; do
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf=" [${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
v2rayn://hysteria2/$(echo -n "{\"ConfigType\":7,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[12]} ${NODE_TAG[1]}${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_HYSTERIA2},\"Password\":\"${UUID[12]}\",\"StreamSecurity\":\"tls\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Cert\":\"${CERT_URL_2}\",\"ProtoExtraObj\":{"${REALM_PARAMS}"\"UpMbps\":${HY2_UP:-200},\"DownMbps\":${HY2_DOWN:-1000}}}" | base64 -w0 | tr '+/' '-_' | tr -d '=')"
    done
  fi

  if [ -n "$PORT_TUIC" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf=" [${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
v2rayn://tuic/$(echo -n "{\"ConfigType\":8,\"CoreType\":24,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[13]} ${NODE_TAG[2]}${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_TUIC},\"Password\":\"${TUIC_PASSWORD}\",\"Username\":\"${UUID[13]}\",\"StreamSecurity\":\"tls\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Alpn\":\"h3\",\"Cert\":\"${CERT_URL_2}\",\"ProtoExtraObj\":{\"CongestionControl\":\"bbr\"}}" | base64 -w0 | tr '+/' '-_' | tr -d '=')"
    done
  fi

  if [ -n "$PORT_SHADOWTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local V2RAYN_SUBSCRIBE+="
----------------------------
{
    \"log\": {
        \"level\": \"warn\"
    },
    \"inbounds\": [
        {
            \"listen\": \"127.0.0.1\",
            \"listen_port\": ${PORT_SHADOWTLS},
            \"tag\": \"${PROTOCOL_LIST[3]}\",
            \"type\": \"mixed\"
        }
    ],
    \"outbounds\": [
        {
            \"detour\": \"shadowtls-out\",
            \"method\": \"$SHADOWTLS_METHOD\",
            \"password\": \"$SHADOWTLS_PASSWORD\",
            \"type\": \"shadowsocks\",
            \"udp_over_tcp\": false,
            \"multiplex\": {
              \"enabled\": true,
              \"protocol\": \"h2mux\",
              \"max_connections\": 8,
              \"min_streams\": 16,
              \"padding\": true
            }
        },
        {
            \"password\": \"${UUID[14]}\",
            \"server\": \"${ip}\",
            \"server_port\": ${PORT_SHADOWTLS},
            \"tag\": \"shadowtls-out\",
            \"tls\": {
                \"enabled\": true,
                \"server_name\": \"${TLS_SERVER}\",
                \"utls\": {
                  \"enabled\": true,
                  \"fingerprint\": \"${FINGER_PRINT}\"
                }
            },
            \"type\": \"shadowtls\",
            \"version\": 3
        }
    ]
}"
    done
  fi
  if [ -n "$PORT_SHADOWSOCKS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
ss://$(echo -n "${SHADOWSOCKS_METHOD}:${SHADOWSOCKS_PASSWORD}@${ip1}:$PORT_SHADOWSOCKS" | base64 -w0)#${NODE_NAME[15]// /%20}%20${NODE_TAG[4]}${suf}"
    done
  fi

  if [ -n "$PORT_TROJAN" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf=" [${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
v2rayn://trojan/$(echo -n "{\"ConfigType\":6,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[16]} ${NODE_TAG[5]}${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_TROJAN},\"Password\":\"${TROJAN_PASSWORD}\",\"Network\":\"raw\",\"StreamSecurity\":\"tls\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Cert\":\"${CERT_URL_2}\"}" | base64 -w0 | tr '+/' '-_' | tr -d '=')"
    done
  fi

 if [ -n "$PORT_VMESS_WS" ]; then
    local VMESS_CDN_PORT=${CDN_PORT[17]:-80}
    local VMESS_CDN_HOST=$(format_uri_host "${CDN[17]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local V2RAYN_SUBSCRIBE+="
----------------------------
vmess://$(echo -n "{ \"v\": \"2\", \"ps\": \"${NODE_NAME[17]} ${NODE_TAG[6]}\", \"add\": \"${VMESS_CDN_HOST}\", \"port\": \"${VMESS_CDN_PORT}\", \"id\": \"${UUID[17]}\", \"aid\": \"0\", \"scy\": \"none\", \"net\": \"ws\", \"type\": \"auto\", \"host\": \"$ARGO_DOMAIN\", \"path\": \"/$VMESS_WS_PATH\", \"tls\": \"\", \"sni\": \"\", \"alpn\": \"\" }" | base64 -w0)"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && V2RAYN_SUBSCRIBE+="

  # $(text 94)
"
    else
      WS_SERVER_IP_SHOW=${WS_SERVER_IP[17]} && TYPE_HOST_DOMAIN=$VMESS_HOST_DOMAIN && TYPE_PORT_WS=$PORT_VMESS_WS && local V2RAYN_SUBSCRIBE+="
----------------------------
vmess://$(echo -n "{ \"v\": \"2\", \"ps\": \"${NODE_NAME[17]} ${NODE_TAG[6]}\", \"add\": \"${VMESS_CDN_HOST}\", \"port\": \"${VMESS_CDN_PORT}\", \"id\": \"${UUID[17]}\", \"aid\": \"0\", \"scy\": \"none\", \"net\": \"ws\", \"type\": \"auto\", \"host\": \"$VMESS_HOST_DOMAIN\", \"path\": \"/$VMESS_WS_PATH\", \"tls\": \"\", \"sni\": \"\", \"alpn\": \"\" }" | base64 -w0)

# $(text 52)"
    fi
  fi

  if [ -n "$PORT_VLESS_WS" ]; then
    local VLESS_CDN_PORT=${CDN_PORT[18]:-443}
    local VLESS_CDN_HOST=$(format_uri_host "${CDN[18]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local V2RAYN_SUBSCRIBE+="
----------------------------
vless://${UUID[18]}@${VLESS_CDN_HOST}:${VLESS_CDN_PORT}?encryption=none&security=tls&sni=$ARGO_DOMAIN&type=ws&host=$ARGO_DOMAIN&path=%2F$VLESS_WS_PATH%3Fed%3D2560#${NODE_NAME[18]// /%20}%20${NODE_TAG[7]}"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && V2RAYN_SUBSCRIBE+="

  # $(text 94)
"
    else
      WS_SERVER_IP_SHOW=${WS_SERVER_IP[18]} && TYPE_HOST_DOMAIN=$VLESS_HOST_DOMAIN && TYPE_PORT_WS=$PORT_VLESS_WS && local V2RAYN_SUBSCRIBE+="
----------------------------
vless://${UUID[18]}@${VLESS_CDN_HOST}:${VLESS_CDN_PORT}?encryption=none&security=tls&sni=$VLESS_HOST_DOMAIN&type=ws&host=$VLESS_HOST_DOMAIN&path=%2F$VLESS_WS_PATH%3Fed%3D2560#${NODE_NAME[18]// /%20}%20${NODE_TAG[7]}

# $(text 52)"
    fi
  fi

  if [ -n "$PORT_H2_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf=" [${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
v2rayn://vless/$(echo -n "{\"ConfigType\":5,\"CoreType\":24,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[19]} ${NODE_TAG[8]}${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_H2_REALITY},\"Password\":\"${UUID[19]}\",\"Network\":\"raw\",\"StreamSecurity\":\"reality\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Fingerprint\":\"${FINGER_PRINT}\",\"PublicKey\":\"${REALITY_PUBLIC[19]}\"}" | base64 -w0 | tr '+/' '-_' | tr -d '=')"
    done
  fi

  if [ -n "$PORT_GRPC_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
vless://${UUID[20]}@${ip1}:${PORT_GRPC_REALITY}?encryption=none&security=reality&sni=${TLS_SERVER}&fp=${FINGER_PRINT}&pbk=${REALITY_PUBLIC[20]}&type=grpc&serviceName=grpc&mode=gun#${NODE_NAME[20]// /%20}%20${NODE_TAG[9]}${suf}"
    done
  fi

  if [ -n "$PORT_ANYTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf=" [${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
v2rayn://anytls/$(echo -n "{\"ConfigType\":11,\"CoreType\":24,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[21]} ${NODE_TAG[10]}${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_ANYTLS},\"Password\":\"${UUID[21]}\",\"StreamSecurity\":\"tls\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Fingerprint\":\"${FINGER_PRINT}\",\"Cert\":\"${CERT_URL_2}\"}" | base64 -w0 | tr '+/' '-_' | tr -d '=')"
    done
  fi

  if [ -n "$PORT_NAIVE" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf=" [${ip}]"
      local V2RAYN_SUBSCRIBE+="
----------------------------
v2rayn://naive/$(echo -n "{\"ConfigType\":12,\"CoreType\":24,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[22]} ${NODE_TAG[11]} http2${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_NAIVE},\"Password\":\"${UUID[22]}\",\"Username\":\"${UUID[22]}\",\"StreamSecurity\":\"tls\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Cert\":\"${CERT_200_URL_2}\"}" | base64 -w0 | tr '+/' '-_' | tr -d '=')
----------------------------
v2rayn://naive/$(echo -n "{\"ConfigType\":12,\"CoreType\":24,\"ConfigVersion\":4,\"Remarks\":\"${NODE_NAME[22]} ${NODE_TAG[11]} quic${suf}\",\"Address\":\"${ip}\",\"Port\":${PORT_NAIVE},\"Password\":\"${UUID[22]}\",\"Username\":\"${UUID[22]}\",\"StreamSecurity\":\"tls\",\"AllowInsecure\":\"false\",\"Sni\":\"${TLS_SERVER}\",\"Cert\":\"${CERT_200_URL_2}\",\"ProtoExtraObj\":{\"CongestionControl\":\"bbr\",\"NaiveQuic\":true}}" | base64 -w0 | tr '+/' '-_' | tr -d '=')"
    done
  fi

  echo -n "$V2RAYN_SUBSCRIBE" | sed '/-----BEGIN CERTIFICATE-----/,/-----END CERTIFICATE-----/d' | sed -E '/^[ ]*#|^[ ]+|^\{|^\}/d' | sed '/^$/d' | base64 -w0 > ${WORK_DIR}/subscribe/v2rayn

  # 生成 Throne 订阅文件
  if [ -n "$PORT_XTLS_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
vless://${UUID[11]}@${ip1}:${PORT_XTLS_REALITY}?security=reality&sni=${TLS_SERVER}&fp=${FINGER_PRINT}&pbk=${REALITY_PUBLIC[11]}&type=tcp${VISION_FLOW}&encryption=none#${NODE_NAME[11]// /%20}%20${NODE_TAG[0]}${suf}"
    done
  fi

  if [ -n "$PORT_HYSTERIA2" ]; then
    local THRONE_PARAMS="allowInsecure=false&alpn&security=tls&sni=${TLS_SERVER}&upmbps=${HY2_UP}&downmbps=${HY2_DOWN}&security=tls&tls_certificate=${CERT_URL_1}"
    if [[ -n "$PORT_HOPPING_START" && -n "$PORT_HOPPING_END" ]]; then
      THRONE_PARAMS+="&mport=${PORT_HOPPING_START}-${PORT_HOPPING_END}&hop_interval=30s"
    fi
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
hysteria2://${UUID[12]}@${ip1}:${PORT_HYSTERIA2}?${THRONE_PARAMS}#${NODE_NAME[12]// /%20}%20${NODE_TAG[1]}${suf}"
    done
  fi

  if [ -n "$PORT_TUIC" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
tuic://${TUIC_PASSWORD}:${UUID[13]}@${ip1}:${PORT_TUIC}?congestion_control=$TUIC_CONGESTION_CONTROL&alpn=h3&sni=${TLS_SERVER}&udp_relay_mode=native&allow_insecure=0&security=tls&tls_certificate=${CERT_URL_1}#${NODE_NAME[13]// /%20}%20${NODE_TAG[2]}${suf}"
    done
  fi

  if [ -n "$PORT_SHADOWTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
shadowtls://:${UUID[14]}@${ip1}:${PORT_SHADOWTLS}?version=3&security=tls&sni=${TLS_SERVER}&fp=chrome#1-tls-not-use${suf}

ss://${SHADOWTLS_METHOD}:${SHADOWTLS_PASSWORD}@127.0.0.1:0#2-ss-not-use"
    done
  fi

  if [ -n "$PORT_SHADOWSOCKS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
ss://$(echo -n "${SHADOWSOCKS_METHOD}:${SHADOWSOCKS_PASSWORD}" | base64 -w0)@${ip1}:$PORT_SHADOWSOCKS#${NODE_NAME[15]// /%20}%20${NODE_TAG[4]}${suf}"
    done
  fi

  if [ -n "$PORT_TROJAN" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
trojan://${TROJAN_PASSWORD}@${ip1}:$PORT_TROJAN?security=tls&sni=${TLS_SERVER}&allowInsecure=0&tls_certificate=${CERT_URL_1}&fp=${FINGER_PRINT}&type=tcp#${NODE_NAME[16]// /%20}%20${NODE_TAG[5]}${suf}"
    done
  fi

  if [ -n "$PORT_VMESS_WS" ]; then
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      THRONE_SUBSCRIBE+="
----------------------------
vmess://$(echo -n "{\"add\":\"${CDN[17]}\",\"aid\":\"0\",\"host\":\"$ARGO_DOMAIN\",\"id\":\"${UUID[17]}\",\"net\":\"ws\",\"path\":\"/$VMESS_WS_PATH\",\"port\":\"80\",\"ps\":\"${NODE_NAME[17]} ${NODE_TAG[6]}\",\"scy\":\"auto\",\"sni\":\"\",\"tls\":\"\",\"type\":\"\",\"v\":\"2\"}" | base64 -w0)"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && THRONE_SUBSCRIBE+="

  # $(text 94)
"
    else
      WS_SERVER_IP_SHOW=${WS_SERVER_IP[17]} && TYPE_HOST_DOMAIN=$VMESS_HOST_DOMAIN && TYPE_PORT_WS=$PORT_VMESS_WS && local THRONE_SUBSCRIBE+="
----------------------------
vmess://$(echo -n "{\"add\":\"${CDN[17]}\",\"aid\":\"0\",\"host\":\"$VMESS_HOST_DOMAIN\",\"id\":\"${UUID[17]}\",\"net\":\"ws\",\"path\":\"/$VMESS_WS_PATH\",\"port\":\"80\",\"ps\":\"${NODE_NAME[17]} ${NODE_TAG[6]}\",\"scy\":\"auto\",\"sni\":\"\",\"tls\":\"\",\"type\":\"\",\"v\":\"2\"}" | base64 -w0)

# $(text 52)"
    fi
  fi

  if [ -n "$PORT_VLESS_WS" ]; then
    local VLESS_CDN_PORT=${CDN_PORT[18]:-443}
    local VLESS_CDN_HOST=$(format_uri_host "${CDN[18]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local THRONE_SUBSCRIBE+="
----------------------------
vless://${UUID[18]}@${VLESS_CDN_HOST}:${VLESS_CDN_PORT}?security=tls&sni=$ARGO_DOMAIN&type=ws&path=/$VLESS_WS_PATH?ed%3D2560&host=$ARGO_DOMAIN&encryption=none#${NODE_NAME[18]// /%20}%20${NODE_TAG[7]}"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && THRONE_SUBSCRIBE+="

  # $(text 94)
"
    else
      WS_SERVER_IP_SHOW=${WS_SERVER_IP[18]} && TYPE_HOST_DOMAIN=$VLESS_HOST_DOMAIN && TYPE_PORT_WS=$PORT_VLESS_WS && local THRONE_SUBSCRIBE+="
----------------------------
vless://${UUID[18]}@${VLESS_CDN_HOST}:${VLESS_CDN_PORT}?security=tls&sni=$VLESS_HOST_DOMAIN&type=ws&path=/$VLESS_WS_PATH?ed%3D2560&host=$VLESS_HOST_DOMAIN&encryption=none#${NODE_NAME[18]// /%20}%20${NODE_TAG[7]}

# $(text 52)"
    fi
  fi

  if [ -n "$PORT_H2_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
vless://${UUID[19]}@${ip1}:${PORT_H2_REALITY}?security=reality&sni=${TLS_SERVER}&alpn=h2&fp=${FINGER_PRINT}&pbk=${REALITY_PUBLIC[19]// /%20}&type=http&encryption=none#${NODE_NAME[19]// /%20}%20${NODE_TAG[8]}${suf}"
    done
  fi

  if [ -n "$PORT_GRPC_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
vless://${UUID[20]}@${ip1}:${PORT_GRPC_REALITY}?security=reality&sni=${TLS_SERVER}&fp=${FINGER_PRINT}&pbk=${REALITY_PUBLIC[20]// /%20}&type=grpc&serviceName=grpc&encryption=none#${NODE_NAME[20]// /%20}%20${NODE_TAG[9]}${suf}"
    done
  fi

  if [ -n "$PORT_ANYTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
anytls://${UUID[21]}@${ip1}:${PORT_ANYTLS}?idle_session_check_interval=30s&idle_session_timeout=30s&min_idle_session=5&insecure=0&security=tls&sni=${TLS_SERVER}&tls_certificate=${CERT_URL_1}&fp=${FINGER_PRINT}#${NODE_NAME[21]// /%20}%20${NODE_TAG[10]}${suf}"
    done
  fi

  if [ -n "$PORT_NAIVE" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      if [[ "$ip" =~ : ]]; then local ip1="[$ip]"; else local ip1="$ip"; fi
      local suf=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && suf="%20[${ip}]"
      local THRONE_SUBSCRIBE+="
----------------------------
naive+https://${UUID[22]}:${UUID[22]}@${ip1}:${PORT_NAIVE}?uot=1&security=tls&sni=${TLS_SERVER}&tls_certificate=${CERT_200_URL_1}#${NODE_NAME[22]// /%20}%20${NODE_TAG[11]}%20http2${suf}
----------------------------
naive+quic://${UUID[22]}:${UUID[22]}@${ip1}:${PORT_NAIVE}?congestion_control=bbr&security=tls&sni=${TLS_SERVER}&tls_certificate=${CERT_200_URL_1}#${NODE_NAME[22]// /%20}%20${NODE_TAG[11]}%20quic${suf}"
    done
  fi

  echo -n "$THRONE_SUBSCRIBE" | sed -E '/^[ ]*#|^--/d' | sed '/^$/d' | base64 -w0 > ${WORK_DIR}/subscribe/throne

  # 生成 Sing-box 订阅文件
  if [ -n "$PORT_XTLS_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"vless\", \"tag\": \"${NODE_NAME[11]} ${NODE_TAG[0]}${SB_SUF}\", \"server\":\"${ip}\", \"server_port\":${PORT_XTLS_REALITY}, \"uuid\":\"${UUID[11]}\", \"flow\":\"${FLOW}\", \"tls\":{ \"enabled\":true, \"server_name\":\"${TLS_SERVER}\", \"utls\":{ \"enabled\":true, \"fingerprint\":\"${FINGER_PRINT}\" }, \"reality\":{ \"enabled\":true, \"public_key\":\"${REALITY_PUBLIC[11]}\", \"short_id\":\"\" } }, \"multiplex\": { \"enabled\": ${MULTIPLEX_PADDING_ENABLED}, \"protocol\": \"h2mux\", \"max_connections\": 8, \"min_streams\": 16, \"padding\": ${MULTIPLEX_PADDING_ENABLED}, \"brutal\":{ \"enabled\":${VISION_BRUTAL_ENABLED}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
      local NODE_REPLACE+="\"${NODE_NAME[11]} ${NODE_TAG[0]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_HYSTERIA2" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local HYSTERIA2_CONFIG=" { \"type\": \"hysteria2\", \"tag\": \"${NODE_NAME[12]} ${NODE_TAG[1]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_HYSTERIA2}, \"up_mbps\": ${HY2_UP}, \"down_mbps\": ${HY2_DOWN}, \"password\": \"${UUID[12]}\", \"tls\": { \"enabled\": true, \"server_name\": \"${TLS_SERVER}\", \"certificate_public_key_sha256\": [\"$SELF_SIGNED_FINGERPRINT_BASE64\"], \"alpn\": [ \"h3\" ] }"
      if [ "$IS_HY2_REALM" = 'is_hy2_realm' ]; then
        HY2_REALM_ID="${HY2_REALM_ID:-${UUID[12]}}"
        HYSTERIA2_CONFIG+=", \"realm\": { \"server_url\": \"https://realm.hy2.io\", \"token\": \"public\", \"realm_id\": \"${HY2_REALM_ID}\", \"stun_servers\": [ \"turn.cloudflare.com:3478\", \"stun.nextcloud.com:3478\", \"stun.sip.us:3478\", \"global.stun.twilio.com:3478\" ] }"
      fi
      HYSTERIA2_CONFIG+=" },"
      if [[ -n "${PORT_HOPPING_START}" && -n "${PORT_HOPPING_END}" ]]; then
        HYSTERIA2_CONFIG="${HYSTERIA2_CONFIG/\"server_port\": ${PORT_HYSTERIA2},/\"server_port\": ${PORT_HYSTERIA2}, \"server_ports\": [ \"${PORT_HOPPING_START}:${PORT_HOPPING_END}\" ], \"hop_interval\": \"30s\", \"hop_interval_max\": \"60s\",}"
      fi
      local OUTBOUND_REPLACE+="${HYSTERIA2_CONFIG}"
      local NODE_REPLACE+="\"${NODE_NAME[12]} ${NODE_TAG[1]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_TUIC" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"tuic\", \"tag\": \"${NODE_NAME[13]} ${NODE_TAG[2]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_TUIC}, \"uuid\": \"${UUID[13]}\", \"password\": \"${TUIC_PASSWORD}\", \"congestion_control\": \"$TUIC_CONGESTION_CONTROL\", \"udp_relay_mode\": \"native\", \"zero_rtt_handshake\": false, \"heartbeat\": \"10s\", \"tls\": { \"enabled\": true, \"server_name\": \"${TLS_SERVER}\", \"certificate_public_key_sha256\": [\"$SELF_SIGNED_FINGERPRINT_BASE64\"], \"alpn\": [ \"h3\" ] } },"
      local NODE_REPLACE+="\"${NODE_NAME[13]} ${NODE_TAG[2]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_SHADOWTLS" ]; then
    local ST_IDX=0
    for ip in "${SERVER_IPS[@]}"; do
      ST_IDX=$((ST_IDX+1))
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local ST_TAG="shadowtls-out"; [ "${#SERVER_IPS[@]}" -gt 1 ] && ST_TAG="shadowtls-out-${ST_IDX}"
      local OUTBOUND_REPLACE+=" { \"type\": \"shadowsocks\", \"tag\": \"${NODE_NAME[14]} ${NODE_TAG[3]}${SB_SUF}\", \"method\": \"$SHADOWTLS_METHOD\", \"password\": \"$SHADOWTLS_PASSWORD\", \"detour\": \"${ST_TAG}\", \"udp_over_tcp\": false, \"multiplex\": { \"enabled\": true, \"protocol\": \"h2mux\", \"max_connections\": 8, \"min_streams\": 16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } }, { \"type\": \"shadowtls\", \"tag\": \"${ST_TAG}\", \"server\": \"${ip}\", \"server_port\": ${PORT_SHADOWTLS}, \"version\": 3, \"password\": \"${UUID[14]}\", \"tls\": { \"enabled\": true, \"server_name\": \"${TLS_SERVER}\", \"utls\": { \"enabled\": true, \"fingerprint\": \"${FINGER_PRINT}\" } } },"
      local NODE_REPLACE+="\"${NODE_NAME[14]} ${NODE_TAG[3]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_SHADOWSOCKS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"shadowsocks\", \"tag\": \"${NODE_NAME[15]} ${NODE_TAG[4]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": $PORT_SHADOWSOCKS, \"method\": \"${SHADOWSOCKS_METHOD}\", \"password\": \"${SHADOWSOCKS_PASSWORD}\", \"multiplex\": { \"enabled\": true, \"protocol\": \"h2mux\", \"max_connections\": 8, \"min_streams\": 16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
      local NODE_REPLACE+="\"${NODE_NAME[15]} ${NODE_TAG[4]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_TROJAN" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"trojan\", \"tag\": \"${NODE_NAME[16]} ${NODE_TAG[5]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": $PORT_TROJAN, \"password\": \"$TROJAN_PASSWORD\", \"tls\": { \"enabled\": true, \"certificate_public_key_sha256\": [\"$SELF_SIGNED_FINGERPRINT_BASE64\"], \"server_name\":\"${TLS_SERVER}\", \"utls\": { \"enabled\":true, \"fingerprint\":\"${FINGER_PRINT}\" } }, \"multiplex\": { \"enabled\":true, \"protocol\":\"h2mux\", \"max_connections\": 8, \"min_streams\": 16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
      local NODE_REPLACE+="\"${NODE_NAME[16]} ${NODE_TAG[5]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_VMESS_WS" ]; then
    local VMESS_CDN_PORT=${CDN_PORT[17]:-80}
    local VMESS_CDN_HOST=$(format_uri_host "${CDN[17]}")
     if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local OUTBOUND_REPLACE+=" { \"type\": \"vmess\", \"tag\": \"${NODE_NAME[17]} ${NODE_TAG[6]}\", \"server\":\"${VMESS_CDN_HOST}\", \"server_port\":${VMESS_CDN_PORT}, \"uuid\": \"${UUID[17]}\", \"security\": \"auto\", \"transport\": { \"type\":\"ws\", \"path\":\"/$VMESS_WS_PATH\", \"headers\": { \"Host\": \"$ARGO_DOMAIN\" } }, \"multiplex\": { \"enabled\":true, \"protocol\":\"h2mux\", \"max_streams\":16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && [ -z "$PROMPT" ] && local PROMPT="
  # $(text 94)"
    else
      local WS_SERVER_IP_SHOW=${WS_SERVER_IP[17]} &&
      local TYPE_HOST_DOMAIN=$VMESS_HOST_DOMAIN &&
      local TYPE_PORT_WS=$PORT_VMESS_WS &&
      local PROMPT+="
      # $(text 52)" &&
      local OUTBOUND_REPLACE+=" { \"type\": \"vmess\", \"tag\": \"${NODE_NAME[17]} ${NODE_TAG[6]}\", \"server\":\"${VMESS_CDN_HOST}\", \"server_port\":${VMESS_CDN_PORT}, \"uuid\":\"${UUID[17]}\", \"security\": \"auto\", \"transport\": { \"type\":\"ws\", \"path\":\"/$VMESS_WS_PATH\", \"headers\": { \"Host\": \"$VMESS_HOST_DOMAIN\" } }, \"multiplex\": { \"enabled\":true, \"protocol\":\"h2mux\", \"max_streams\":16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
    fi
    local NODE_REPLACE+="\"${NODE_NAME[17]} ${NODE_TAG[6]}\","
  fi

  if [ -n "$PORT_VLESS_WS" ]; then
    local VLESS_CDN_PORT=${CDN_PORT[18]:-443}
    local VLESS_CDN_HOST=$(format_uri_host "${CDN[18]}")
    if [[ "${STATUS[1]}" =~ $(text 27)|$(text 28) ]] || [[ "$IS_ARGO" = 'is_argo' && "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]]; then
      local OUTBOUND_REPLACE+=" { \"type\": \"vless\", \"tag\": \"${NODE_NAME[18]} ${NODE_TAG[7]}\", \"server\":\"${VLESS_CDN_HOST}\", \"server_port\":${VLESS_CDN_PORT}, \"uuid\": \"${UUID[18]}\", \"tls\": { \"enabled\":true, \"server_name\":\"$ARGO_DOMAIN\", \"insecure\": false, \"utls\": { \"enabled\":true, \"fingerprint\":\"${FINGER_PRINT}\" } }, \"transport\": { \"type\":\"ws\", \"path\":\"/$VLESS_WS_PATH\", \"headers\": { \"Host\": \"$ARGO_DOMAIN\" }, \"max_early_data\":2560, \"early_data_header_name\":\"Sec-WebSocket-Protocol\" }, \"multiplex\": { \"enabled\":true, \"protocol\":\"h2mux\", \"max_streams\":16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
      [ "$ARGO_TYPE" = 'is_token_argo' ] && [ -z "$PROMPT" ] && local PROMPT="
  # $(text 94)"
    else
      local WS_SERVER_IP_SHOW=${WS_SERVER_IP[18]} &&
      local TYPE_HOST_DOMAIN=$VLESS_HOST_DOMAIN &&
      local TYPE_PORT_WS=$PORT_VLESS_WS &&
      local PROMPT+="
      # $(text 52)" &&
      local OUTBOUND_REPLACE+=" { \"type\": \"vless\", \"tag\": \"${NODE_NAME[18]} ${NODE_TAG[7]}\", \"server\":\"${VLESS_CDN_HOST}\", \"server_port\":${VLESS_CDN_PORT}, \"uuid\": \"${UUID[18]}\",\"tls\": { \"enabled\":true, \"server_name\":\"$VLESS_HOST_DOMAIN\", \"insecure\": false, \"utls\": { \"enabled\":true, \"fingerprint\":\"${FINGER_PRINT}\" } }, \"transport\": { \"type\":\"ws\", \"path\":\"/$VLESS_WS_PATH\", \"headers\": { \"Host\": \"$VLESS_HOST_DOMAIN\" }, \"max_early_data\":2560, \"early_data_header_name\":\"Sec-WebSocket-Protocol\" }, \"multiplex\": { \"enabled\":true, \"protocol\":\"h2mux\", \"max_streams\":16, \"padding\": true, \"brutal\":{ \"enabled\":${IS_BRUTAL}, \"up_mbps\":1000, \"down_mbps\":1000 } } },"
    fi
    local NODE_REPLACE+="\"${NODE_NAME[18]} ${NODE_TAG[7]}\","
  fi

  if [ -n "$PORT_H2_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"vless\", \"tag\": \"${NODE_NAME[19]} ${NODE_TAG[8]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_H2_REALITY}, \"uuid\":\"${UUID[19]}\", \"tls\": { \"enabled\":true, \"server_name\":\"${TLS_SERVER}\", \"utls\": { \"enabled\":true, \"fingerprint\":\"${FINGER_PRINT}\" }, \"reality\":{ \"enabled\":true, \"public_key\":\"${REALITY_PUBLIC[19]}\", \"short_id\":\"\" } }, \"transport\": { \"type\": \"http\" } },"
      local NODE_REPLACE+="\"${NODE_NAME[19]} ${NODE_TAG[8]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_GRPC_REALITY" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"vless\", \"tag\": \"${NODE_NAME[20]} ${NODE_TAG[9]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_GRPC_REALITY}, \"uuid\":\"${UUID[20]}\", \"tls\": { \"enabled\":true, \"server_name\":\"${TLS_SERVER}\", \"utls\": { \"enabled\":true, \"fingerprint\":\"${FINGER_PRINT}\" }, \"reality\":{ \"enabled\":true, \"public_key\":\"${REALITY_PUBLIC[20]}\", \"short_id\":\"\" } }, \"transport\": { \"type\": \"grpc\", \"service_name\": \"grpc\" } },"
      local NODE_REPLACE+="\"${NODE_NAME[20]} ${NODE_TAG[9]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_ANYTLS" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"anytls\", \"tag\": \"${NODE_NAME[21]} ${NODE_TAG[10]}${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_ANYTLS}, \"password\": \"${UUID[21]}\", \"idle_session_check_interval\": \"30s\", \"idle_session_timeout\": \"30s\", \"min_idle_session\": 5, \"tls\": { \"enabled\": true, \"certificate_public_key_sha256\": [\"$SELF_SIGNED_FINGERPRINT_BASE64\"], \"server_name\": \"${TLS_SERVER}\", \"utls\": { \"enabled\": true, \"fingerprint\": \"${FINGER_PRINT}\" } } },"
      local NODE_REPLACE+="\"${NODE_NAME[21]} ${NODE_TAG[10]}${SB_SUF}\","
    done
  fi

  if [ -n "$PORT_NAIVE" ]; then
    for ip in "${SERVER_IPS[@]}"; do
      local SB_SUF=""; [ "${#SERVER_IPS[@]}" -gt 1 ] && SB_SUF=" [${ip}]"
      local OUTBOUND_REPLACE+=" { \"type\": \"naive\", \"tag\": \"${NODE_NAME[22]} ${NODE_TAG[11]} http2${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_NAIVE}, \"username\": \"${UUID[22]}\", \"password\": \"${UUID[22]}\", \"udp_over_tcp\": true, \"quic\": false, \"tls\": { \"enabled\": true, \"certificate\": [$(tr -d '\n' <<< "$CERT200_JSON")], \"server_name\": \"${TLS_SERVER}\" } }, { \"type\": \"naive\", \"tag\": \"${NODE_NAME[22]} ${NODE_TAG[11]} quic${SB_SUF}\", \"server\": \"${ip}\", \"server_port\": ${PORT_NAIVE}, \"username\": \"${UUID[22]}\", \"password\": \"${UUID[22]}\", \"udp_over_tcp\": false, \"quic\": true, \"quic_congestion_control\": \"bbr\", \"tls\": { \"enabled\": true, \"certificate\": [$(tr -d '\n' <<< "$CERT200_JSON")], \"server_name\": \"${TLS_SERVER}\" } },"
      local NODE_REPLACE+="\"${NODE_NAME[22]} ${NODE_TAG[11]} http2${SB_SUF}\",\"${NODE_NAME[22]} ${NODE_TAG[11]} quic${SB_SUF}\","
    done
  fi

  # 严格多用户入口只向 Clash 提供 clash-campus-free/proxies，不需要旧的
  # SFM/SFA/SFI 公共模板。跳过这项远程下载可避免 GitHub 不可达时无限等待。
  if ! is_strict_multi_user_mode; then
    {
      # 生成 sing-box SFM SFA SFI 订阅文件；兜底下载也必须有重试和超时。
      [ -s "$TEMP_DIR/sing-box-template" ] || wget --no-check-certificate --tries=3 --timeout=15 \
        -qO "$TEMP_DIR/sing-box-template" "${GH_PROXY}${SUBSCRIBE_TEMPLATE}/sing-box" 2>/dev/null
      if [ -s "$TEMP_DIR/sing-box-template" ]; then
        sed "s#\"<OUTBOUND_REPLACE>\",#$OUTBOUND_REPLACE#; s#\"<NODE_REPLACE>\"#${NODE_REPLACE%,}#g" \
          "$TEMP_DIR/sing-box-template" | ${WORK_DIR}/jq > ${WORK_DIR}/subscribe/sing-box
      fi
      rm -f "$TEMP_DIR/sing-box-template"
    } &>/dev/null
  else
    rm -f "${WORK_DIR}/subscribe/sing-box" "$TEMP_DIR/sing-box-template"
  fi

  # 生成二维码 url 文件。严格多用户模式没有公共订阅，因此清理旧的公共二维码文件。
  if [ "$IS_SUB" = 'is_sub' ] && ! is_strict_multi_user_mode; then
    cat > ${WORK_DIR}/subscribe/qr << EOF
$(text 81):
$(text 82) 1:
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto

$(text 82) 2:
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto2

$(text 80) QRcode:
$(text 82) 1:
# 本地生成，避免将含令牌的订阅 URL 发送给第三方二维码服务
$(${WORK_DIR}/qrencode "$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto")

$(text 82) 2:
$(${WORK_DIR}/qrencode "$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto2")
EOF
  elif is_strict_multi_user_mode; then
    rm -f "${WORK_DIR}/subscribe/qr"
  fi

  # 先完成关键管理组件，再处理展示用流量统计和终端输出。即使后面的
  # 非关键步骤异常，管理员命令也不会再处于 command not found 状态。
  if [ "$IS_SUB" = 'is_sub' ] && [ -n "$PORT_HYSTERIA2" ]; then
    info "\n $(text 198) "
    install_multi_user_manager || error "\n Failed to install the Hysteria2/TUIC multi-user manager. \n"
    info " $(text 199) \n"
  fi

  # 生成配置文件
  EXPORT_LIST_FILE="*******************************************
┌────────────────┐
│                │
│     $(warning "V2rayN")     │
│                │
└────────────────┘
$(info "${V2RAYN_SUBSCRIBE}")

*******************************************
┌────────────────┐
│                │
│  $(warning "ShadowRocket")  │
│                │
└────────────────┘
----------------------------
$(hint "${SHADOWROCKET_SUBSCRIBE}")

*******************************************
┌────────────────┐
│                │
│   $(warning "Clash Verge")  │
│                │
└────────────────┘
----------------------------

$(info "$(sed '1d' <<< "${CLASH_SUBSCRIBE}")")

*******************************************
┌────────────────┐
│                │
│     $(warning "Throne")     │
│                │
└────────────────┘
$(hint "${THRONE_SUBSCRIBE}")

*******************************************
┌────────────────┐
│                │
│    $(warning "Sing-box")    │
│                │
└────────────────┘
----------------------------

$(info "$(echo "{ \"outbounds\":[ ${OUTBOUND_REPLACE%,} ] }" | ${WORK_DIR}/jq)

${PROMPT}

 $(text 72)")
"

  [ "$IS_SUB" = 'is_sub' ] && ! is_strict_multi_user_mode && EXPORT_LIST_FILE+="

*******************************************

$(hint "Index:
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/

QR code:
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/qr

V2rayN $(text 80):
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/v2rayn")

$(hint "Throne $(text 80):
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/throne")

$(hint "Clash $(text 80):
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/clash
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/clash2
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/clash-campus-free

SFI / SFA / SFM $(text 80):
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/sing-box

ShadowRocket $(text 80):
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/shadowrocket")

*******************************************

$(info " $(text 81):
$(text 82) 1:
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto

$(text 82) 2:
$SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto2

 $(text 80) QRcode:")

$(hint "$(text 82) 1:")
$(${WORK_DIR}/qrencode $SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto)

$(hint "$(text 82) 2:")
$(${WORK_DIR}/qrencode $SUBSCRIBE_ADDRESS/${SUBSCRIBE_TOKEN}/auto2)
"

  if is_strict_multi_user_mode; then
    EXPORT_LIST_FILE="*******************************************
Hysteria2${PORT_TUIC:+/TUIC} 严格多用户模式已启用。

未创建、未显示公共订阅 URL；基础协议入站只作为本机模板，不能从互联网访问。
若尚未创建用户，请创建第一个用户（其自动成为管理员）：

  sb-user add admin 0

创建成功后，终端会只显示该管理员自己的订阅 URL。可用以下命令查看全部用户与流量：

  sb-user list
  sb-user show admin
*******************************************"
  fi

  # === 流量统计块（仅 clash_api 可用时显示；流量为 0 时显示 0 B） ===
  # downloadTotal / uploadTotal 为 clash_api 提供的进程生命周期累计值
  STATS_JSON=''   # 每次调用 export_list 都是独立的用户请求，强制刷新获取实时数据
  if ensure_stats_data; then
    local IN_SUM OUT_SUM
    IN_SUM=$(echo "$STATS_JSON" | $WORK_DIR/jq '.downloadTotal // 0' 2>/dev/null)
    OUT_SUM=$(echo "$STATS_JSON" | $WORK_DIR/jq '.uploadTotal // 0' 2>/dev/null)
    EXPORT_LIST_FILE="${EXPORT_LIST_FILE}

*******************************************
┌────────────────┐
│                │
│  $(warning "Traffic Stats") │
│                │
└────────────────┘
---------------------------

$(info "⬇ Inbound  (total):  $(format_traffic $IN_SUM)")
$(hint "⬆ Outbound (total):  $(format_traffic $OUT_SUM)")
"
  fi
  # === 结束 ===

  # 生成并显示节点信息
  echo "$EXPORT_LIST_FILE" > ${WORK_DIR}/list
  if is_strict_multi_user_mode; then
    # 模板仅供 root 的 sb-user 使用，Nginx 也不会再公开 /subscribe 路径。
    chmod 700 "${WORK_DIR}/subscribe"
    chmod 600 "${WORK_DIR}/subscribe/proxies" "${WORK_DIR}/subscribe/clash-campus-free" 2>/dev/null || true
  fi
  cat ${WORK_DIR}/list

  # 显示脚本使用情况数据
  statistics_of_run_times get
}

# 创建快捷方式
create_shortcut() {
  cat > ${WORK_DIR}/sb.sh << EOF
#!/usr/bin/env bash

bash <(wget --no-check-certificate -qO- ${SCRIPT_UPDATE_URL}) \$@
EOF
  chmod +x ${WORK_DIR}/sb.sh
  ln -sf ${WORK_DIR}/sb.sh /usr/bin/sb
  [ -s /usr/bin/sb ] && info "\n $(text 71) "
}

# 增加或删除协议
change_protocols() {
  check_install
  [ "${STATUS[0]}" = "$(text 26)" ] && error "\n Sing-box $(text 26) "

  # 检查服务器 IP
  check_system_ip

  # 查找已安装的协议，并遍历其在所有协议列表中的名称，获取协议名后存放在 EXISTED_PROTOCOLS; 没有的协议存放在 NOT_EXISTED_PROTOCOLS
  INSTALLED_PROTOCOLS_LIST=$(awk -F '"' '/"tag":/{print $4}' ${WORK_DIR}/conf/*_inbounds.json 2>/dev/null | grep -v 'shadowtls-in' | awk '{print $NF}')
  for f in ${!NODE_TAG[@]}; do [[ $INSTALLED_PROTOCOLS_LIST =~ "${NODE_TAG[f]}" ]] && EXISTED_PROTOCOLS+=("${PROTOCOL_LIST[f]}") || NOT_EXISTED_PROTOCOLS+=("${PROTOCOL_LIST[f]}"); done

  # 已安装协议为空时不交互删除，直接进入添加
  if [ "${#EXISTED_PROTOCOLS[@]}" -gt 0 ]; then
    # 列出已安装协议（保持原有样式，仅显示协议名；F2 流量显示已移除，见需求文档 3.3 节）
    hint "\n $(text 136) (${#EXISTED_PROTOCOLS[@]})"
    for h in "${!EXISTED_PROTOCOLS[@]}"; do
      hint " $(asc $(( h+97 ))). ${EXISTED_PROTOCOLS[h]} "
    done

    # 从已安装的协议中选择需要删除的协议名，并存放在 REMOVE_PROTOCOLS，把保存的协议的协议存放在 KEEP_PROTOCOLS
    reading "\n $(text 64) " REMOVE_SELECT
    # 统一为小写，去掉重复选项，处理不在可选列表里的选项，把特殊符号处理
    REMOVE_SELECT=$(sed "s/[^a-$(asc $(( ${#EXISTED_PROTOCOLS[@]} + 96 )))]//g" <<< "${REMOVE_SELECT,,}" | awk 'BEGIN{RS=""; FS=""}{delete seen; output=""; for(i=1; i<=NF; i++){ if(!seen[$i]++){ output=output $i } } print output}')

    for ((j=0; j<${#REMOVE_SELECT}; j++)); do
      REMOVE_PROTOCOLS+=("${EXISTED_PROTOCOLS[$(( $(asc "$(awk "NR==$[j+1] {print}" <<< "$(grep -o . <<< "$REMOVE_SELECT")")") - 97 ))]}")
    done

    for k in "${EXISTED_PROTOCOLS[@]}"; do
      [[ ! "${REMOVE_PROTOCOLS[@]}" =~ "$k" ]] && KEEP_PROTOCOLS+=("$k")
    done
  fi

  # 如有未安装的协议，列表显示并选择安装，把增加的协议存在放在 ADD_PROTOCOLS
  if [ "${#NOT_EXISTED_PROTOCOLS[@]}" -gt 0 ]; then
    hint "\n $(text 137) (${#NOT_EXISTED_PROTOCOLS[@]}) "
    for i in "${!NOT_EXISTED_PROTOCOLS[@]}"; do
      hint " $(asc $(( i+97 ))). ${NOT_EXISTED_PROTOCOLS[i]} "
    done
    reading "\n $(text 66) " ADD_SELECT
    # 统一为小写，去掉重复选项，处理不在可选列表里的选项，把特殊符号处理
    ADD_SELECT=$(sed "s/[^a-$(asc $(( ${#NOT_EXISTED_PROTOCOLS[@]} + 96 )))]//g" <<< "${ADD_SELECT,,}" | awk 'BEGIN{RS=""; FS=""}{delete seen; output=""; for(i=1; i<=NF; i++){ if(!seen[$i]++){ output=output $i } } print output}')

    for ((l=0; l<${#ADD_SELECT}; l++)); do
      ADD_PROTOCOLS+=("${NOT_EXISTED_PROTOCOLS[$(( $(asc "$(awk "NR==$[l+1] {print}" <<< "$(grep -o . <<< "$ADD_SELECT")")") - 97 ))]}")
    done
  fi

  # 重新安装 = 保留 + 新增；数量可为 0（协议全删后仅保留基础配置）
  REINSTALL_PROTOCOLS=("${KEEP_PROTOCOLS[@]}" "${ADD_PROTOCOLS[@]}")

  # 显示重新安装的协议列表，并确认是否正确
  hint "\n $(text 138) (${#REINSTALL_PROTOCOLS[@]}) "
  [ "${#KEEP_PROTOCOLS[@]}" -gt 0 ] && hint "\n $(text 74) (${#KEEP_PROTOCOLS[@]}) "
  for r in "${!KEEP_PROTOCOLS[@]}"; do
    hint " $[r+1]. ${KEEP_PROTOCOLS[r]} "
  done

  [ "${#ADD_PROTOCOLS[@]}" -gt 0 ] && hint "\n $(text 75) (${#ADD_PROTOCOLS[@]}) "
  for r in "${!ADD_PROTOCOLS[@]}"; do
    hint " $[r+1]. ${ADD_PROTOCOLS[r]} "
  done

  reading "\n $(text 68) " CONFIRM
  [ "${CONFIRM,,}" = 'n' ] && exit 0

  # 把确认安装的协议遍历所有协议列表的数组，找出其下标并变为英文小写的形式
  for m in "${!REINSTALL_PROTOCOLS[@]}"; do
    for n in "${!PROTOCOL_LIST[@]}"; do
      if [ "${REINSTALL_PROTOCOLS[m]}" = "${PROTOCOL_LIST[n]}" ]; then
        INSTALL_PROTOCOLS+=($(asc $[n+98]))
      fi
    done
  done

  # 获取各节点信息
  fetch_nodes_value

  for v in "${NODE_NAME[@]}"; do
    [ -n "$v" ] && NODE_NAME_CONFIRM="$v" && break
  done

  # 无既有协议（0 协议或全部删除后重新添加）时，像新安装一样询问节点名称；已有节点名称则沿用
  if [ "${#REINSTALL_PROTOCOLS[@]}" -gt 0 ] && [ "${#KEEP_PROTOCOLS[@]}" -eq 0 ]; then
    unset NODE_NAME_CONFIRM
    input_node_name
  fi

  [ "${#WS_SERVER_IP[@]}" -gt 0 ] && WS_SERVER_IP_SHOW=$(awk '{print $1}' <<< "${WS_SERVER_IP[@]}") && CDN=$(awk '{print $1}' <<< "${CDN[@]}")

  # 寻找待删除协议的 inbound 文件名
  for o in "${REMOVE_PROTOCOLS[@]}"; do
    for s in ${!PROTOCOL_LIST[@]}; do
      [ "$o" = "${PROTOCOL_LIST[s]}" ] && REMOVE_FILE+=("${NODE_TAG[s]}_inbounds.json")
    done
  done

  # 如有需要，删除 hysteria2 跳跃端口，待后面添加回来
  [ "$IS_HOPPING" = 'is_hopping' ] && del_port_hopping_nat

  # 删除不需要的协议配置文件
  [ "${#REMOVE_FILE[@]}" -gt 0 ] && for t in "${REMOVE_FILE[@]}"; do
    rm -f ${WORK_DIR}/conf/*${t}
  done

  # 寻找已存在协议中原有的端口号
  for p in "${KEEP_PROTOCOLS[@]}"; do
    for u in "${!PROTOCOL_LIST[@]}"; do
      if [ "$p" = "${PROTOCOL_LIST[u]}" ]; then
        local KEEP_INBOUND_FILE
        KEEP_INBOUND_FILE=$(find "${WORK_DIR}/conf" -maxdepth 1 -type f -name "*${NODE_TAG[u]}_inbounds.json" ! -name '30_sbuser_*' ! -name '31_sbuser_*' -print -quit 2>/dev/null)
        [ -n "$KEEP_INBOUND_FILE" ] && KEEP_PORTS+=("$(awk -F '[:,]' '/listen_port/{gsub(/[[:space:]]/, "", $2); print $2; exit}' "$KEEP_INBOUND_FILE")")
      fi
    done
  done

  # 根据全部协议，找到空余的端口号
  for q in "${!REINSTALL_PROTOCOLS[@]}"; do
    [[ ! ${KEEP_PORTS[@]} =~ $[START_PORT + q] ]] && ADD_PORTS+=($[START_PORT + q])
  done

  # 所有协议的端口号
  REINSTALL_PORTS=(${KEEP_PORTS[@]} ${ADD_PORTS[@]})

  CHECK_PROTOCOLS=b
  # 获取 Reality 端口
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_XTLS_REALITY=${REINSTALL_PORTS[POSITION]}
    NEED_PRIVATE_KEY='need_private_key'
  else
    unset PORT_XTLS_REALITY
  fi

  # 获取 Hysteria2 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_HYSTERIA2=${REINSTALL_PORTS[POSITION]}
    if [[ " ${ADD_PROTOCOLS[*]} " =~ " ${PROTOCOL_LIST[1]} " ]] && [ -z "$IS_HY2_REALM" ]; then
      input_hy2_realm
    fi
    [ -z "${PORT_HOPPING_START}${PORT_HOPPING_END}" ] && [ "$IS_HY2_REALM" != 'is_hy2_realm' ] && input_hopping_port
  else
    unset PORT_HYSTERIA2 IS_HY2_REALM IS_HY2_WARP HY2_REALM_ID
  fi

  # 获取 Tuic V5 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_TUIC=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_TUIC
  fi

  # 获取 ShadowTLS 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_SHADOWTLS=${REINSTALL_PORTS[POSITION]}
  fi

  # 获取 Shadowsocks 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_SHADOWSOCKS=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_SHADOWSOCKS
  fi

  # 获取 Trojan 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_TROJAN=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_TROJAN
  fi

  # 获取 ws 的 argo 或者 origin 状态
  if [ -s ${ARGO_DAEMON_FILE} ]; then
    local ARGO_ORIGIN_RULES_STATUS=is_argo
    [ "$SYSTEM" = 'Alpine' ] && ARGO_RUNS="$(sed -n 's/command="\(.*\)"/\1/gp' $ARGO_DAEMON_FILE) $(sed -n 's/command_args="\(.*\)"/\1/gp' $ARGO_DAEMON_FILE)" || ARGO_RUNS=$(sed -n "s/^ExecStart=\(.*\)/\1/gp" ${ARGO_DAEMON_FILE})
  elif ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1; then
    local ARGO_ORIGIN_RULES_STATUS=is_origin
  else
    local ARGO_ORIGIN_RULES_STATUS=no_argo_no_origin
  fi

  # 获取 vmess + ws 配置信息
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    local DOMAIN_ERROR_TIME=5
    if [[ "$ARGO_READY" != 'argo_ready' || "$ORIGIN_READY" != 'origin_ready' ]]; then
      if [ "$ARGO_ORIGIN_RULES_STATUS" = 'is_origin' ]; then
        until [ -n "$VMESS_HOST_DOMAIN" ]; do
          (( DOMAIN_ERROR_TIME-- )) || true
          [ "$DOMAIN_ERROR_TIME" != 0 ] && TYPE=VMESS && reading "\n $(text 50) " VMESS_HOST_DOMAIN || error "\n $(text 3) \n"
        done
      elif [ "$ARGO_ORIGIN_RULES_STATUS" = 'no_argo_no_origin' ]; then
        [ -z "$ARGO_OR_ORIGIN_RULES" ] && hint "\n $(text 57) " && reading "\n $(text 24) " ARGO_OR_ORIGIN_RULES
        [ "$ARGO_OR_ORIGIN_RULES" != '2' ] && ARGO_OR_ORIGIN_RULES=1 && IS_ARGO=is_argo || IS_ARGO=no_argo
        if [ "$IS_ARGO" = 'is_argo' ]; then
          # 如果原来没有 nginx 配置，需要获取 nginx 端口信息
          [ -z "$PORT_NGINX"  ] && input_nginx_port
          until [ -n "$ARGO_RUNS" ]; do
            input_argo_auth is_add_protocols
            [ -n "$ARGO_RUNS" ] && local ARGO_READY=argo_ready && break
          done
        else
          until [ -n "$VMESS_HOST_DOMAIN" ]; do
            (( DOMAIN_ERROR_TIME-- )) || true
            [ "$DOMAIN_ERROR_TIME" != 0 ] && TYPE=VMESS && reading "\n $(text 50) " VMESS_HOST_DOMAIN || error "\n $(text 3) \n"
          done
          local ORIGIN_READY=origin_ready
        fi
      fi
    fi
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_VMESS_WS=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_VMESS_WS
  fi

  # 获取 vless + ws + tls 配置信息
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    local DOMAIN_ERROR_TIME=5
    if [[ "$ARGO_READY" != 'argo_ready' || "$ORIGIN_READY" != 'origin_ready' ]]; then
      if [ "$ARGO_ORIGIN_RULES_STATUS" = 'is_origin' ]; then
        until [ -n "$VLESS_HOST_DOMAIN" ]; do
          (( DOMAIN_ERROR_TIME-- )) || true
          [ "$DOMAIN_ERROR_TIME" != 0 ] && TYPE=VLESS && reading "\n $(text 50) " VLESS_HOST_DOMAIN || error "\n $(text   3) \n"
        done
      elif [ "$ARGO_ORIGIN_RULES_STATUS" = 'no_argo_no_origin' ]; then
        [ -z "$ARGO_OR_ORIGIN_RULES" ] && hint "\n $(text 57) " && reading "\n $(text 24) " ARGO_OR_ORIGIN_RULES
        [ "$ARGO_OR_ORIGIN_RULES" != '2' ] && ARGO_OR_ORIGIN_RULES=1 && IS_ARGO=is_argo || IS_ARGO=no_argo
        if [ "$IS_ARGO" = 'is_argo' ]; then
           # 如果原来没有 nginx 配置，需要获取 nginx 端口信息
          [ -z "$PORT_NGINX"  ] && input_nginx_port
          until [ -n "$ARGO_RUNS" ]; do
            [ "$ARGO_READY" != 'argo_ready' ] && input_argo_auth is_add_protocols
            [ -n "$ARGO_RUNS" ] && local ARGO_READY=argo_ready && break
          done
        else
          until [ -n "$VLESS_HOST_DOMAIN" ]; do
            (( DOMAIN_ERROR_TIME-- )) || true
            [ "$DOMAIN_ERROR_TIME" != 0 ] && TYPE=VLESS && reading "\n $(text 50) " VLESS_HOST_DOMAIN || error "\n $(text   3) \n"
          done
          local ORIGIN_READY=origin_ready
        fi
      fi
    fi
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_VLESS_WS=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_VLESS_WS
  fi

  # 如之前没有 ws，现新增的 ws，则确认服务器 IP 和输入 cdn
  if [[ "${#CDN[@]}" = '0' && ( "$ARGO_READY" = 'argo_ready' || "$ORIGIN_READY" = 'origin_ready' ) ]]; then
    if grep -qi 'cloudflare' <<< "$ASNORG4$ASNORG6"; then
      if grep -qi 'cloudflare' <<< "$ASNORG6" && [ -n "$WAN4" ] && ! grep -qi 'cloudflare' <<< "$ASNORG4"; then
        SERVER_IP_DEFAULT=$WAN4
      elif grep -qi 'cloudflare' <<< "$ASNORG4" && [ -n "$WAN6" ] && ! grep -qi 'cloudflare' <<< "$ASNORG6"; then
        SERVER_IP_DEFAULT=$WAN6
      else
        local a=6
        until [ -n "$SERVER_IP" ]; do
          ((a--)) || true
          [ "$a" = 0 ] && error "\n $(text 3) \n"
          reading "\n $(text 46) " SERVER_IP
        done
      fi
    elif [ -n "$WAN4" ]; then
      SERVER_IP_DEFAULT=$WAN4
    elif [ -n "$WAN6" ]; then
      SERVER_IP_DEFAULT=$WAN6
    fi

    # 输入服务器 IP,默认为检测到的服务器 IP，如果全部为空，则提示并退出脚本
    [ -z "$SERVER_IP" ] && reading "\n $(text 10) " SERVER_IP
    SERVER_IP=${SERVER_IP:-"$SERVER_IP_DEFAULT"} && WS_SERVER_IP_SHOW=$SERVER_IP
    [ -z "$SERVER_IP" ] && error " $(text 47) "

    input_cdn
  fi

  # 获取 H2 + Reality 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_H2_REALITY=${REINSTALL_PORTS[POSITION]}
    NEED_PRIVATE_KEY='need_private_key'
  else
    unset PORT_H2_REALITY
  fi

  # 获取 gRPC + Reality 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_GRPC_REALITY=${REINSTALL_PORTS[POSITION]}
    NEED_PRIVATE_KEY='need_private_key'
  else
    unset PORT_GRPC_REALITY
  fi

  # 如之前没有 Reality，现新增的 reality，则确认 privateKey
  [[ "${#REALITY_PRIVATE[@]}" = 0 && "${NEED_PRIVATE_KEY}" = 'need_private_key' ]] && input_reality_key

  # 让 ShadowTLS 和 shadowsocks 密码相同
  if [[ -n "$SHADOWTLS_PASSWORD" && -z "$SHADOWSOCKS_PASSWORD" ]]; then
    SIP022_PASSWORD=$SHADOWTLS_PASSWORD
  elif [[ -z "$SHADOWTLS_PASSWORD" && -n "$SHADOWSOCKS_PASSWORD" ]]; then
    SIP022_PASSWORD=$SHADOWSOCKS_PASSWORD
  fi

  # 获取 anytls 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_ANYTLS=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_ANYTLS
  fi

  # 获取 naive 端口
  CHECK_PROTOCOLS=$(asc "$CHECK_PROTOCOLS" ++)
  if [[ "${INSTALL_PROTOCOLS[@]}" =~ "$CHECK_PROTOCOLS" ]]; then
    POSITION=$(awk -v target=$CHECK_PROTOCOLS '{ for(i=1; i<=NF; i++) if($i == target) { print i-1; break } }' <<< "${INSTALL_PROTOCOLS[*]}")
    PORT_NAIVE=${REINSTALL_PORTS[POSITION]}
  else
    unset PORT_NAIVE
  fi

  # 生成各协议的 json 文件
  sing-box_json change

  # 无 ws 协议且无订阅时清理 nginx：先于守护文件生成，确保 ExecStartPre / start_pre 与最终状态一致
  if ! ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1 && [[ -s ${WORK_DIR}/nginx.conf && "$IS_SUB" = 'no_sub' ]]; then
    nginx_stop
    rm -f ${WORK_DIR}/nginx.conf
    unset PORT_NGINX
  fi

  # 生成 Nginx 配置文件（按最终状态）
  [ -n "$PORT_NGINX" ] && export_nginx_conf_file

  # 重新生成 Sing-box 守护进程文件
  sing-box_systemd

  # 如有需要，安装和删除 Argo 服务
  if ls ${WORK_DIR}/conf/*-ws*inbounds.json >/dev/null 2>&1; then
    if [[ "$ARGO_OR_ORIGIN_RULES" != '2' && "$ARGO_ORIGIN_RULES_STATUS" != 'is_origin' && ! -s ${ARGO_DAEMON_FILE} ]]; then
      argo_systemd
      cmd_systemctl enable argo >/dev/null 2>&1
    fi
  elif [ -s ${ARGO_DAEMON_FILE} ]; then
    # 无 ws 协议：固定隧道（token/json）保留 argo；临时隧道删除
    if [[ "$ARGO_TYPE" != 'is_token_argo' && "$ARGO_TYPE" != 'is_json_argo' ]]; then
      cmd_systemctl disable argo >/dev/null 2>&1
      rm -f ${ARGO_DAEMON_FILE}
      [ -s ${WORK_DIR}/tunnel.json ] && rm -f ${WORK_DIR}/tunnel.*
    fi
  fi

  # 热更 sing-box（SIGHUP 重新加载配置，PID 不变）
  cmd_systemctl reload sing-box

  # 同步 nginx 进程：需要则启动/热重载，不需要则停止
  nginx_sync

  # 打开防火墙相关端口
  sync_firewall_rules

  # 等待服务启动
  sleep 3

  # 再次检测状态，运行 sing-box
  check_install

  # 导出节点和订阅服务信息
  export_list
}

# 卸载 sing-box 全家桶
uninstall() {
  if [ -d ${WORK_DIR} ]; then
    if command -v systemctl >/dev/null 2>&1; then
      systemctl disable --now sb-user-collect.timer >/dev/null 2>&1 || true
      systemctl disable --now sb-user-web.service >/dev/null 2>&1 || true
    fi
    [ -x /usr/bin/sb-user ] && /usr/bin/sb-user cleanup >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/sb-user-collect.service /etc/systemd/system/sb-user-collect.timer /etc/systemd/system/sb-user-web.service /usr/bin/sb-user
    command -v systemctl >/dev/null 2>&1 && systemctl daemon-reload >/dev/null 2>&1 || true
    [ -s ${ARGO_DAEMON_FILE} ] && cmd_systemctl disable argo &>/dev/null
    [ -s ${SINGBOX_DAEMON_FILE} ] && cmd_systemctl disable sing-box &>/dev/null
    nginx_stop
    sleep 1
    [[ -s ${WORK_DIR}/nginx.conf && "$(ps -ef | grep -c '[n]ginx')" = 0 ]] && reading "\n $(text 83) " REMOVE_NGINX
    [ "${REMOVE_NGINX,,}" = 'y' ] && ${PACKAGE_UNINSTALL[int]} nginx >/dev/null 2>&1
    purge_service_firewall_rules
    del_port_hopping_nat >/dev/null 2>&1 || true
    rm -rf ${WORK_DIR} ${TEMP_DIR} ${ARGO_DAEMON_FILE} ${SINGBOX_DAEMON_FILE} /usr/bin/sb
    info "\n $(text 16) \n"
  else
    error "\n $(text 15) \n"
  fi
}


# Sing-box 的最新版本
version() {
  # 获取需要下载的 sing-box 版本
  local ONLINE=$(get_sing_box_version)

  grep -q '.' <<< "$ONLINE" || error " $(text 100) \n"
  local LOCAL=$(${WORK_DIR}/sing-box version | awk '/version/{print $NF}')
  info "\n $(text 40) "
  [[ -n "$ONLINE" && "$ONLINE" != "$LOCAL" ]] && reading "\n $(text 9) " UPDATE || info " $(text 41) "

  if [ "${UPDATE,,}" = 'y' ]; then
    check_system_info
    wget --no-check-certificate --continue ${GH_PROXY}https://github.com/SagerNet/sing-box/releases/download/v$ONLINE/sing-box-$ONLINE-linux-$SING_BOX_ARCH.tar.gz -qO- | tar xz -C $TEMP_DIR sing-box-$ONLINE-linux-$SING_BOX_ARCH/sing-box

    [ -s $TEMP_DIR/sing-box-$ONLINE-linux-$SING_BOX_ARCH/sing-box ] || error "\n $(text 42) \n"
    if ! $TEMP_DIR/sing-box-$ONLINE-linux-$SING_BOX_ARCH/sing-box check -C ${WORK_DIR}/conf >/dev/null; then
      warning "\n $(text 54) " && reading "\n $(text 111) " UPDATE_CONFIG
      [ "${UPDATE_CONFIG,,}" = 'n' ] && exit 1

      # 设置基础配置参数 dns.servers.prefer_go 和 dns.strategy
      local STRATEGY=$(grep -E --exclude="03_route.json" 'ipv4_only|ipv6_only|prefer_ipv4|prefer_ipv6' ${WORK_DIR}/conf/0*.json | awk -F '"' '{print $(NF-1); exit}')
      STRATEGY=${STRATEGY:-prefer_ipv4}
      command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet systemd-resolved && local IS_PREFER_GO=false || local IS_PREFER_GO=true

      # 备份旧基础配置
      for i in $(ls ${WORK_DIR}/conf/0*); do
        cp $i ${i}.bak
      done
      generate_sing_box_base_conf

      if ! $TEMP_DIR/sing-box-$ONLINE-linux-$SING_BOX_ARCH/sing-box check -C ${WORK_DIR}/conf >/dev/null; then
        for i in $(ls ${WORK_DIR}/conf/0*.bak); do
          mv $i ${i%%.bak}
        done
        error "\n $(text 101) \n"
      fi
    fi

    cmd_systemctl disable sing-box

    # 备份旧版本
    cp ${WORK_DIR}/sing-box ${WORK_DIR}/sing-box.bak
    hint "\n $(text 102) \n"

    # 安装新版本
    chmod +x $TEMP_DIR/sing-box-$ONLINE-linux-$SING_BOX_ARCH/sing-box && mv $TEMP_DIR/sing-box-$ONLINE-linux-$SING_BOX_ARCH/sing-box ${WORK_DIR}/sing-box
    cmd_systemctl enable sing-box
    sleep 2

    # 检查新版本是否成功运行
    if cmd_systemctl status sing-box &>/dev/null; then
      # 新版本运行成功，删除备份
      rm -f ${WORK_DIR}/sing-box.bak ${WORK_DIR}/conf/*.bak
      info "\n $(text 103) \n"
    else
      # 新版本运行失败，恢复旧版本
      warning "\n $(text 104) \n"
      mv ${WORK_DIR}/sing-box.bak ${WORK_DIR}/sing-box
      rm -f ${WORK_DIR}/conf/*.bak
      cmd_systemctl enable sing-box
      sleep 2

      cmd_systemctl status sing-box &>/dev/null && info "\n $(text 105) \n" || error "\n $(text 106) \n"
    fi
  fi
}

# 判断当前 Sing-box 的运行状态，并对应的给菜单和动作赋值
# 双协议专用极速安装：只启用 Hysteria2 + TUIC 和严格多用户订阅。
# 为避免共享入站、端口冲突和额外依赖，快装模式不启用 Argo、Realm、WARP 打洞或端口跳跃。
quick_install_hy2_tuic() {
  IS_FAST_INSTALL='is_fast_install'
  CHOOSE_PROTOCOLS='cd'
  START_PORT=${START_PORT:-"$START_PORT_DEFAULT"}
  CDN=${CDN:-"${CDN_DOMAIN[0]}"}
  IS_SUB='is_sub'
  IS_ARGO='no_argo'
  IS_HOPPING='no_hopping'
  unset HY2_PORT_HOPPING_RANGE PORT_HOPPING_START PORT_HOPPING_END
  unset IS_HY2_REALM IS_HY2_WARP HY2_REALM_ID

  # 快装只用于全新部署。若调用路径绕过了入口检查，也必须先备份并移除旧安装，
  # 绝不在旧目录上局部覆盖配置，避免旧节点、旧服务和端口规则互相冲突。
  has_existing_singbox_installation && prepare_clean_reinstall

  install_sing-box
  export_list install
  create_shortcut
  if [ -n "$UPGRADE_PRESERVE_DIR" ]; then
    info "\n $(text 203)\n $(text 204) ${UPGRADE_PRESERVE_DIR} \n"
    [ -x /usr/bin/sb-user ] && /usr/bin/sb-user list || true
  fi
}


menu_setting() {
  if [[ "${STATUS[0]}" =~ $(text 27)|$(text 28) ]]; then
    OPTION[1]="1 .  $(text 29)"
    [ "${STATUS[0]}" = "$(text 28)" ] && OPTION[2]="2 .  $(text 27) Sing-box (sb -s)" || OPTION[2]="2 .  $(text 28) Sing-box (sb -s)"
    [ "${STATUS[1]}" = "$(text 28)" ] && OPTION[3]="3 .  $(text 27) Argo (sb -a)" || OPTION[3]="3 .  $(text 28) Argo (sb -a)"
    OPTION[4]="4 .  $(text 92)"
    OPTION[5]="5 .  $(text 121)"
    OPTION[6]="6 .  $(text 31)"
    OPTION[7]="7 .  $(text 32)"
    OPTION[8]="8 .  $(text 62)"
    OPTION[9]="9 .  $(text 33)"
    OPTION[10]="10.  $(text 59)"
    OPTION[11]="11.  $(text 69)"
    OPTION[12]="12.  $(text 76)"
    OPTION[13]="13.  $(text 200)"

    ACTION[1]() { export_list; exit 0; }

    [ "${STATUS[0]}" = "$(text 28)" ] &&
    ACTION[2]() {
      cmd_systemctl disable sing-box
      cmd_systemctl status sing-box &>/dev/null && error " Sing-box $(text 27) $(text 38) " || info " Sing-box $(text 27) $(text 37)"
    } ||
    ACTION[2]() {
      cmd_systemctl enable sing-box
      sleep 2
      cmd_systemctl status sing-box &>/dev/null && info " Sing-box $(text 28) $(text 37)" || error " Sing-box $(text 28) $(text 38) "
    }

    [ "${STATUS[1]}" = "$(text 28)" ] &&
    ACTION[3]() {
      cmd_systemctl disable argo
      cmd_systemctl status argo &>/dev/null && error " Argo $(text 27) $(text 38) " || info " Argo $(text 27) $(text 37)"
    } ||
    ACTION[3]() {
      cmd_systemctl enable argo
      sleep 2
      cmd_systemctl status argo &>/dev/null &&  info " Argo $(text 28) $(text 37)" || error " Argo $(text 28) $(text 38) "
      grep -qs '\--url' ${ARGO_DAEMON_FILE} && fetch_quicktunnel_domain && export_list
    }

    ACTION[4]() { change_argo; exit; }
    ACTION[5]() { change_config; exit; }
    ACTION[6]() { version; exit; }
    ACTION[7]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/ylx2016/Linux-NetSpeed/master/tcp.sh); exit; }
    ACTION[8]() { change_protocols; exit; }
    ACTION[9]() { uninstall; exit; }
    ACTION[10]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/fscarmen/argox/main/argox.sh) -$L; exit; }
    ACTION[11]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/fscarmen/sba/main/sba.sh) -$L; exit; }
    ACTION[12]() { bash <(wget --no-check-certificate -qO- https://tcp.hy2.sh/); exit; }
    ACTION[13]() { bash <(wget --no-check-certificate -qO- ${SCRIPT_UPDATE_URL}) --UPGRADE -$L; exit; }
  else
    OPTION[1]="1.  $(text 115)"
    OPTION[2]="2.  $(text 34) + Argo + $(text 80) $(text 89)"
    OPTION[3]="3.  $(text 34) + Argo $(text 89)"
    OPTION[4]="4.  $(text 34) + $(text 80) $(text 89)"
    OPTION[5]="5.  $(text 34)"
    OPTION[6]="6.  $(text 32)"
    OPTION[7]="7.  $(text 59)"
    OPTION[8]="8.  $(text 69)"
    OPTION[9]="9.  $(text 76)"

    ACTION[1]() { quick_install_hy2_tuic; exit; }
    ACTION[2]() { IS_SUB=is_sub; IS_ARGO=is_argo; install_sing-box; export_list install; create_shortcut; exit; }
    ACTION[3]() { IS_SUB=no_sub; IS_ARGO=is_argo; install_sing-box; export_list install; create_shortcut; exit; }
    ACTION[4]() { IS_SUB=is_sub; IS_ARGO=no_argo; install_sing-box; export_list install; create_shortcut; exit; }
    ACTION[5]() { install_sing-box; export_list install; create_shortcut; exit; }
    ACTION[6]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/ylx2016/Linux-NetSpeed/master/tcp.sh); exit; }
    ACTION[7]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/fscarmen/argox/main/argox.sh) -$L; exit; }
    ACTION[8]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/fscarmen/sba/main/sba.sh) -$L; exit; }
    ACTION[9]() { bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://tcp.hy2.sh/); exit; }
  fi

  [ "${#OPTION[@]}" -ge '10' ] && OPTION[0]="0 .  $(text 35)" || OPTION[0]="0.  $(text 35)"
  ACTION[0]() { exit; }
}

menu() {
  clear
  echo -e "======================================================================================================================\n"
  info " $(text 17): $VERSION\n $(text 18): $(text 1)\n $(text 19):\n\t $(text 20): $SYS\n\t $(text 21): $(uname -r)\n\t $(text 22): $SING_BOX_ARCH\n\t $(text 23): $VIRT "
  info "\t IPv4: $WAN4 $WARPSTATUS4 $COUNTRY4  $ASNORG4 "
  if [ -n "$WAN6" ]; then
    info "\t IPv6: $WAN6 $WARPSTATUS6 $COUNTRY6  $ASNORG6 "
  elif [ -n "$STATIC_IPV6" ]; then
    info "\t $(text 190) $STATIC_IPV6 "
  fi
  # 对齐显示：中文双宽字符按字符数补空格，英文按最长状态词 "Not install"(11字符) 定宽
  _sv() {
    local s="$1"
    if [ "$L" = 'C' ]; then
      [ "${#s}" -le 2 ] && printf '%s  ' "$s" || printf '%s' "$s"
    else
      printf '%-11s' "$s"
    fi
  }
  local SBV; printf -v SBV '%-26s' "$SING_BOX_VERSION"
  local AV;  printf -v AV  '%-26s' "$ARGO_VERSION"
  local NV;  printf -v NV  '%-26s' "$NGINX_VERSION"
  # === 计算 Sing-box 行流量（仅数据可用时显示；流量为 0 时显示 0 B） ===
  # downloadTotal / uploadTotal 为 clash_api 提供的进程生命周期累计值
  local SB_TRAFFIC=""
  if ensure_stats_data 2>/dev/null; then
    local IN_SUM OUT_SUM
    IN_SUM=$(echo "$STATS_JSON" | $WORK_DIR/jq '.downloadTotal // 0' 2>/dev/null)
    OUT_SUM=$(echo "$STATS_JSON" | $WORK_DIR/jq '.uploadTotal // 0' 2>/dev/null)
    SB_TRAFFIC="  ⬇$(format_traffic $IN_SUM) ⬆$(format_traffic $OUT_SUM)"
  fi
  # === 结束 ===
  info "\t Sing-box: $(_sv "${STATUS[0]}")  ${SBV}${SING_BOX_MEMORY_USAGE}${SB_TRAFFIC}"
  info "\t Argo:     $(_sv "${STATUS[1]}")  ${AV}${ARGO_MEMORY_USAGE}"
  info "\t Nginx:    $(_sv "${STATUS[2]}")  ${NV}${NGINX_MEMORY_USAGE}"
  echo -e "\n======================================================================================================================\n"
  for ((b=1;b<=${#OPTION[*]};b++)); do [ "$b" = "${#OPTION[*]}" ] && hint " ${OPTION[0]} " || hint " ${OPTION[b]} "; done
  reading "\n $(text 24) " CHOOSE

  # 输入必须是数字且少于等于最大可选项
  if grep -qE "^[0-9]{1,2}$" <<< "$CHOOSE" && [ "$CHOOSE" -lt "${#OPTION[*]}" ]; then
    ACTION[$CHOOSE]
  else
    warning " $(text 36) [0-$((${#OPTION[*]}-1))] " && sleep 1 && menu
  fi
}

check_cdn
statistics_of_run_times update sing-box.sh 2>/dev/null

###### 为了给旧版本 04_experimental.json 补全 clash_api 配置并剥离 v2ray_api，将于 2026年12月31日移除
if [ -x "$WORK_DIR/jq" ] && [ -s "$WORK_DIR/conf/04_experimental.json" ] && [ -x "$WORK_DIR/sing-box" ] && [[ "$(date +%Y%m%d)" < "20261231" ]]; then
  # 旧版本 04_experimental.json 可能缺 clash_api、或含 v2ray_api（旧版脚本注入的）。
  # clash_api 是官方 release 二进制默认编译功能（with_clash_api），直接补全；
  # v2ray_api 官方 release 二进制默认不编译，残留会导致启动失败，必须剥离。
  if ! grep -q 'clash_api' "$WORK_DIR/conf/04_experimental.json" || grep -q 'v2ray_api' "$WORK_DIR/conf/04_experimental.json"; then
    API_PORT=$(find_free_api_port)
    if grep -q 'clash_api' "$WORK_DIR/conf/04_experimental.json"; then
      # 已有 clash_api（可能由新版脚本生成），仅剥离残留的 v2ray_api
      grep -v '^//' "$WORK_DIR/conf/04_experimental.json" | $WORK_DIR/jq 'del(.experimental.v2ray_api)' > "$TEMP_DIR/exp_clash_api_tmp.json" 2>/dev/null
    else
      # 缺失 clash_api，剥离 v2ray_api 并补全 clash_api
      grep -v '^//' "$WORK_DIR/conf/04_experimental.json" | $WORK_DIR/jq --arg ec "127.0.0.1:${API_PORT}" '
        del(.experimental.v2ray_api) | .experimental += {
          "clash_api": { "external_controller": $ec }
        }
      ' > "$TEMP_DIR/exp_clash_api_tmp.json" 2>/dev/null
    fi
    [ -s "$TEMP_DIR/exp_clash_api_tmp.json" ] && mv "$TEMP_DIR/exp_clash_api_tmp.json" "$WORK_DIR/conf/04_experimental.json" && {
      # 修改了 experimental 配置，用 SIGHUP 热加载使 API 监听生效（PID 不变，SSH 连接不断）。
      # 此处在 check_system_info() 之前（SYSTEM 未设置）且 select_language() 之前（L 未设置），
      # 注意：不能调用 cmd_systemctl reload——其成功分支会调用 info/text（nameref 依赖 L），
      # 与 Alpine 分支直接 kill -HUP 对称。前台同步执行确保信号送达（SIGHUP 不断连 SSH）。
      if [ -d /run/openrc ] || command -v rc-service >/dev/null 2>&1; then
        # Alpine：kill -HUP 主进程（与 cmd_systemctl reload 的 Alpine 分支一致）；PID 不存在时降级 restart。
        SB_PID=$(cat /var/run/sing-box.pid 2>/dev/null)
        if [ -n "$SB_PID" ] && kill -0 "$SB_PID" 2>/dev/null; then
          kill -HUP "$SB_PID" 2>/dev/null
        else
          rc-service sing-box restart >/dev/null 2>&1
        fi
      else
        # systemd 等：复刻 cmd_systemctl reload 的 systemd 分支（SIGHUP 热加载）；PID 不存在时降级 restart。
        SB_MAINPID=$(systemctl show -p MainPID sing-box 2>/dev/null | awk -F= '{print $2}')
        if [ -n "$SB_MAINPID" ] && [ "$SB_MAINPID" -gt 0 ] 2>/dev/null; then
          systemctl kill -s HUP sing-box >/dev/null 2>&1
        else
          systemctl restart sing-box >/dev/null 2>&1
        fi
        unset SB_MAINPID
      fi
    }
  fi
fi

###### 为了把原来的 nekobox 换成 Throne 做的处理，将于 2026年9月30日移除
if [ -s $WORK_DIR/nginx.conf ] && grep -q 'Neko|Throne' $WORK_DIR/nginx.conf; then
  sed -i 's@~\*Neko|Throne.*@~*Throne|Neko              /throne;         # 匹配 Throne / Neko 客户端@g' "$WORK_DIR/nginx.conf"
  [ -s $WORK_DIR/subscribe/neko ] && rm -f $WORK_DIR/subscribe/neko
  cmd_systemctl restart sing-box
  export_list >/dev/null 2>&1
fi

# 传参
[[ "${*^^}" =~ '-E'|'-K' ]] && L=E
[[ "${*^^}" =~ '-C'|'-B'|'-L' ]] && L=C
# 支持在 select_language 前识别 --LANGUAGE，避免 KV 无交互安装仍弹出语言选择。
for ((PARAM_I=1; PARAM_I<=$#; PARAM_I++)); do
  eval "PARAM_V=\${${PARAM_I}}"
  case "${PARAM_V^^}" in
    --LANGUAGE )
      PARAM_N=$((PARAM_I+1))
      eval "PARAM_LANG=\${${PARAM_N}}"
      [[ "${PARAM_LANG^^}" =~ ^C ]] && L=C || L=E
      ;;
    --LANGUAGE=* )
      PARAM_LANG="${PARAM_V#*=}"
      [[ "${PARAM_LANG^^}" =~ ^C ]] && L=C || L=E
      ;;
  esac
done
unset PARAM_I PARAM_V PARAM_N PARAM_LANG

# 获取 -F 参数的值
CONFIG_FILE=$(awk '-F[ =]' 'tolower($1) ~ /^-f$/{print $2}' <<< "$*")
if [[ -n "$CONFIG_FILE" && -s "$CONFIG_FILE" ]]; then
  NONINTERACTIVE_INSTALL=noninteractive_install
  . $CONFIG_FILE
  L=${LANGUAGE^^}
  [ "$ARGO" = 'true' ] && IS_ARGO=is_argo || IS_ARGO=no_argo
  [ "$SUBSCRIBE" = 'true' ] && IS_SUB=is_sub || IS_SUB=no_sub
fi

check_root
select_language
check_system_info
check_brutal

# 可以是 Key Value 或者 Key=Value 的形式。传参时，
# 传参处理1: 把所有的 = 变为空格，但保留 =" ，因为 Json TunnelSecret 是 =" 结尾的，如 {"AccountTag":"9cc9e3e4d8f29d2a02e297f14f20513a","TunnelSecret":"6AYfKBOoNlPiTAuWg64ZwujsNuERpWLm6pPJ2qpN8PM=","TunnelID":"1ac55430-f4dc-47d5-a850-bdce824c4101"}
# 传参处理2: 去掉 sudo cloudflared service install ，以方便用户输入 Token 并能正确读取真正的以 ey 开头的 Value
ALL_PARAMETER=($(sed -E 's/(-c|-e|-f|-C|-E|-F) //; s/=([^"])/ \1/g; s/sudo cloudflared service install //' <<< $*))
# KV 参数安装：只要指定 --CHOOSE_PROTOCOLS，就认为用户要无交互安装。
# 其余参数允许缺省，脚本会按交互模式默认值自动补齐。
[[ "${ALL_PARAMETER[@]^^}" == *"--CHOOSE_PROTOCOLS"* ]] && NONINTERACTIVE_INSTALL=noninteractive_install

# 传参处理，无交互快速安装参数
for z in ${!ALL_PARAMETER[@]}; do
  case "${ALL_PARAMETER[z]^^}" in
    -K|-L )
      ((z++))
      IS_FAST_INSTALL=is_fast_install
      ;;
    -S )
      check_install
      if [ "${STATUS[0]}" = "$(text 26)" ]; then
        error "\n Sing-box $(text 26) "
      elif [ "${STATUS[0]}" = "$(text 28)" ]; then
        cmd_systemctl disable sing-box
        cmd_systemctl status sing-box &>/dev/null && error " Sing-box $(text 27) $(text 38) " || info "\n Sing-box $(text 27) $(text 37)"
      elif [ "${STATUS[0]}" = "$(text 27)" ]; then
        cmd_systemctl enable sing-box
        sleep 2
        cmd_systemctl status sing-box &>/dev/null && info "\n Sing-box $(text 28) $(text 37)" || error "\n Sing-box $(text 28) $(text 38)"
      fi
      exit 0
      ;;
    -A )
      check_install
      if [ "${STATUS[1]}" = "$(text 26)" ]; then
        error "\n Argo $(text 26) "
      elif [ "${STATUS[1]}" = "$(text 28)" ]; then
        cmd_systemctl disable argo
        cmd_systemctl status argo &>/dev/null && error " Argo $(text 27) $(text 38) " || info "\n Argo $(text 27) $(text 37)"
      elif [ "${STATUS[1]}" = "$(text 27)" ]; then
        cmd_systemctl enable argo
        sleep 2
        cmd_systemctl status argo &>/dev/null && info "\n Argo $(text 28) $(text 37)" || error "\n Argo $(text 28) $(text 38) "
        grep -qs '\--url' ${ARGO_DAEMON_FILE} && fetch_quicktunnel_domain && export_list
      fi
      exit 0
      ;;
    -T )
      change_argo; exit 0
      ;;
    -D )
      change_config; exit 0
      ;;
    -U )
      check_install; uninstall; exit 0
      ;;
    -N )
      [ ! -s ${WORK_DIR}/list ] && error " Sing-box $(text 26) "; export_list; exit 0
      ;;
    -V )
      check_system_info; check_arch; version; exit 0
      ;;
    -B )
      bash <(wget --no-check-certificate -qO- ${GH_PROXY}https://raw.githubusercontent.com/ylx2016/Linux-NetSpeed/master/tcp.sh); exit
      ;;
    -R )
      change_protocols; exit 0
      ;;
    --ROTATE_SUBSCRIBE_TOKEN )
      check_install
      fetch_nodes_value
      [ "$IS_SUB" = 'is_sub' ] || error " Subscription is not enabled."
      if is_strict_multi_user_mode; then
        info " Strict multi-user mode has no public subscription URL. Use: sb-user rotate-token <username>"
        exit 0
      fi
      SUBSCRIBE_TOKEN=$(generate_subscribe_token)
      export_nginx_conf_file
      nginx_sync
      export_list
      info " Subscription URL token rotated. Previous subscription URLs are no longer valid."
      exit 0
      ;;
    --LANGUAGE )
      ((z++)); [[ "${ALL_PARAMETER[z]^^}" =~ ^C ]] && LANGUAGE=C || LANGUAGE=E
      ;;
    --CHOOSE_PROTOCOLS )
      ((z++)); CHOOSE_PROTOCOLS=${ALL_PARAMETER[z]}
      ;;
    --START_PORT )
      ((z++)); START_PORT=${ALL_PARAMETER[z]}
      ;;
    --PORT_NGINX )
      ((z++)); PORT_NGINX=${ALL_PARAMETER[z]}
      ;;
    --SERVER_IP )
      ((z++)); SERVER_IP=${ALL_PARAMETER[z]}
      ;;
    --CAMPUS_DIRECT_CIDR )
      ((z++)); CAMPUS_DIRECT_CIDR=${ALL_PARAMETER[z]}
      ;;
    --CAMPUS_DIRECT_DOMAINS )
      ((z++)); CAMPUS_DIRECT_DOMAINS=${ALL_PARAMETER[z]}; CAMPUS_DIRECT_DOMAINS_EXPLICIT=true
      ;;
    --VMESS_HOST_DOMAIN )
      ((z++)); VMESS_HOST_DOMAIN=${ALL_PARAMETER[z]}
      ;;
    --VLESS_HOST_DOMAIN )
      ((z++)); VLESS_HOST_DOMAIN=${ALL_PARAMETER[z]}
      ;;
    --CDN )
      ((z++)); CDN=${ALL_PARAMETER[z]}
      ;;
    --UUID_CONFIRM )
      ((z++)); UUID_CONFIRM=${ALL_PARAMETER[z]}
      ;;
    --SUBSCRIBE_TOKEN )
      ((z++)); SUBSCRIBE_TOKEN=${ALL_PARAMETER[z]}
      ;;
    --NODE_NAME_CONFIRM )
      ((z++))
      for ((z=$z; z<${#ALL_PARAMETER[@]}; z++)); do
        [[ ! "${ALL_PARAMETER[z]}" =~ ^- ]] && NODE_NAME_ARRAY+=(${ALL_PARAMETER[z]}) || break
      done
      NODE_NAME_CONFIRM=${NODE_NAME_ARRAY[@]}
      ;;
    --SUBSCRIBE )
      ((z++)); [ "${ALL_PARAMETER[z]}" = 'true' ] && IS_SUB=is_sub
      ;;
    --ARGO )
      ((z++)); [ "${ALL_PARAMETER[z]}" = 'true' ] && IS_ARGO=is_argo
      ;;
    --ARGO_DOMAIN )
      ((z++)); ARGO_DOMAIN=${ALL_PARAMETER[z]}
      ;;
    --ARGO_AUTH )
      ((z++)); ARGO_AUTH=${ALL_PARAMETER[z]}
      ;;
    --HY2_PORT_HOPPING_RANGE )
      ((z++)); [[ "${ALL_PARAMETER[z]//:/-}" =~ ^[1-6][0-9]{4}-[1-6][0-9]{4}$ ]] && HY2_PORT_HOPPING_RANGE=${ALL_PARAMETER[z]//-/:} && PORT_HOPPING_START=${ALL_PARAMETER[z]%:*} && PORT_HOPPING_END=${ALL_PARAMETER[z]#*:}
      [[ "$PORT_HOPPING_START" < "$PORT_HOPPING_END" && "$PORT_HOPPING_START" -ge "$MIN_HOPPING_PORT" && "$PORT_HOPPING_END" -le "$MAX_HOPPING_PORT" ]] && IS_HOPPING=is_hopping
      ;;
    --HY2_REALM|--REALM )
      ((z++)); [[ "${ALL_PARAMETER[z],,}" =~ ^(true|1|y|yes)$ ]] && IS_HY2_REALM=is_hy2_realm
      ;;
    --HY2_WARP|--REALM_WARP|--WARP_REALM )
      ((z++)); [[ "${ALL_PARAMETER[z],,}" =~ ^(true|1|y|yes)$ ]] && IS_HY2_WARP=is_hy2_warp && IS_HY2_REALM=is_hy2_realm
      ;;
    --REINSTALL )
      ((z++)); [[ "${ALL_PARAMETER[z],,}" =~ ^(true|1|y|yes)$ ]] && FORCE_REINSTALL=true
      ;;
    --UPGRADE )
      UPGRADE_PRESERVE=true
      ;;
    --BIND_INTERFACE )
      ((z++)); BIND_INTERFACE=${ALL_PARAMETER[z]}
      [[ "${BIND_INTERFACE,,}" = "default" ]] && unset BIND_INTERFACE
      ;;
    --REALITY_PRIVATE )
      ((z++)); REALITY_PRIVATE=${ALL_PARAMETER[z]}
      ;;
  esac
done

check_arch
check_dependencies
check_system_ip

# 升级会重装当前脚本里的 Sing-box，但先把用户库、流量、证书和订阅地址复制出来。
# 必须在 prepare_clean_reinstall 删除 /etc/sing-box 之前完成。
if [ "$UPGRADE_PRESERVE" = true ]; then
  preserve_multi_user_state
  apply_preserved_install_params
  FORCE_REINSTALL=true
  IS_FAST_INSTALL=is_fast_install
fi

# -l 是“全新双协议安装”，不能复用任何旧二进制或配置；否则后台下载会被跳过，
# 随后可能出现等待下载、端口冲突或旧节点超时。先让用户确认备份和卸载。
if [ "$IS_FAST_INSTALL" = 'is_fast_install' ]; then
  prepare_clean_reinstall
elif { [ -d "$WORK_DIR" ] && [ ! -x "$WORK_DIR/sing-box" ]; } || pgrep -x sing-box >/dev/null 2>&1; then
  # 残留目录、损坏安装或没有 systemd/OpenRC 托管的旧进程，也要在下载开始前处理。
  prepare_clean_reinstall
fi
check_install

# 第三方脚本的 service 以前会在 check_install 中直接退出，既没有卸载入口也容易留下
# 运行中的旧进程。现在统一给出备份/卸载确认，清理后重新检测并开始下载任务。
if [ "$FOREIGN_SINGBOX_DETECTED" = true ]; then
  prepare_clean_reinstall
  check_install
elif [ "${STATUS[0]}" = "$(text 26)" ] && has_existing_singbox_installation; then
  # 目录或残留进程存在、但 service 已损坏时也必须先清理，避免覆盖残留配置。
  prepare_clean_reinstall
  check_install
fi
if [ "$NONINTERACTIVE_INSTALL" = 'noninteractive_install' ]; then
  # 预设默认值，允许只传 --CHOOSE_PROTOCOLS 进行最小无交互安装。
  CHOOSE_PROTOCOLS=${CHOOSE_PROTOCOLS:-'a'}
  START_PORT=${START_PORT:-"$START_PORT_DEFAULT"}
  CDN=${CDN:-"${CDN_DOMAIN[0]}"}
  IS_SUB=${IS_SUB:-'no_sub'}
  IS_ARGO=${IS_ARGO:-'no_argo'}
  IS_HOPPING=${IS_HOPPING:-'no_hopping'}

  install_sing-box
  export_list install
  create_shortcut
elif [ "$IS_FAST_INSTALL" = 'is_fast_install' ]; then
  quick_install_hy2_tuic
else
  menu_setting
  menu
fi
