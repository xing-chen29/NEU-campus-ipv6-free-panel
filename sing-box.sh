#!/usr/bin/env bash
# Based on SkYFly2233/NEU-campus-free and fscarmen/sing-box (GNU GPL v3.0).
# Modified by xing-chen29 (2026-12-06) for xing-chen29/VPS-management.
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
SCRIPT_UPDATE_URL="https://raw.githubusercontent.com/xing-chen29/VPS-management/main/sing-box.sh"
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
CmltcG9ydCBjYWxlbmRhcgppbXBvcnQgY29weQppbXBvcnQgY29udGV4dGxpYgppbXBvcnQgZGF0
ZXRpbWUgYXMgZHQKaW1wb3J0IGRlY2ltYWwKaW1wb3J0IGh0dHAuc2VydmVyCmltcG9ydCBpbwpp
bXBvcnQganNvbgppbXBvcnQgb3MKaW1wb3J0IHJlCmltcG9ydCBzZWNyZXRzCmltcG9ydCBzaHV0
aWwKaW1wb3J0IHNvY2tldAppbXBvcnQgc3FsaXRlMwppbXBvcnQgc3VicHJvY2VzcwppbXBvcnQg
c3lzCmltcG9ydCB0aW1lCmltcG9ydCB1cmxsaWIucGFyc2UKaW1wb3J0IHV1aWQKZnJvbSBwYXRo
bGliIGltcG9ydCBQYXRoCgp0cnk6CiAgICBpbXBvcnQgZmNudGwKZXhjZXB0IEltcG9ydEVycm9y
OiAgIyBXaW5kb3dzIHVuaXQgdGVzdHM7IGRlcGxveWVkIHRhcmdldHMgYXJlIExpbnV4LgogICAg
ZmNudGwgPSBOb25lCgoKV09SS19ESVIgPSBQYXRoKG9zLmVudmlyb24uZ2V0KCJTQl9XT1JLX0RJ
UiIsICIvZXRjL3NpbmctYm94IikpCkNPTkZfRElSID0gV09SS19ESVIgLyAiY29uZiIKU1VCU0NS
SUJFX0RJUiA9IFdPUktfRElSIC8gInN1YnNjcmliZSIKVVNFUlNfRElSID0gV09SS19ESVIgLyAi
dXNlcnMiCkRCX1BBVEggPSBXT1JLX0RJUiAvICJ1c2Vycy5kYiIKU0lOR19CT1ggPSBXT1JLX0RJ
UiAvICJzaW5nLWJveCIKQURNSU5fUEFHRV9QQVRIID0gV09SS19ESVIgLyAiYWRtaW4tcGFnZS5o
dG1sIgpXRUJfSE9TVCA9ICIxMjcuMC4wLjEiCldFQl9QT1JUID0gaW50KG9zLmVudmlyb24uZ2V0
KCJTQl9VU0VSX1dFQl9QT1JUIiwgIjE4MDgxIikpCkRSWV9SVU4gPSBvcy5lbnZpcm9uLmdldCgi
U0JfVVNFUl9EUllfUlVOIikgPT0gIjEiCkdJQiA9IDEwMjQgKiogMwpUSUIgPSAxMDI0ICoqIDQK
REVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQSA9IDQgKiBUSUIKU0VSVkVSX1FVT1RBX01FVEFf
S0VZID0gInNlcnZlcl9tb250aGx5X3F1b3RhX2J5dGVzIgpUUkFGRklDX01PTlRIX01FVEFfS0VZ
ID0gInRyYWZmaWNfY3ljbGVfbW9udGgiCkJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZID0gImJp
bGxpbmdfcmVzZXRfZGF5IgpBVVRPX0RJU0FCTEVfTUVUQV9LRVkgPSAiYXV0b19kaXNhYmxlX292
ZXJfcXVvdGEiCkRFRkFVTFRfQklMTElOR19SRVNFVF9EQVkgPSAxClRaX0NOID0gZHQudGltZXpv
bmUoZHQudGltZWRlbHRhKGhvdXJzPTgpKQpEQVRFX1JFID0gcmUuY29tcGlsZShyIl5cZHs0fS1c
ZHsyfS1cZHsyfSQiKQpMRUdBQ1lfTU9OVEhfUkUgPSByZS5jb21waWxlKHIiXlxkezR9LVxkezJ9
JCIpCk1BWF9OT1RFX0xFTkdUSCA9IDY0ClZBTElEX1NVQl9NT0RFUyA9ICgiY2FtcHVzIiwgIm5v
cm1hbCIpClBPUlRfTUlOID0gMzAwMDAKUE9SVF9NQVggPSAzOTk5OQpUVUlDX1BPUlRfTUlOID0g
NDAwMDAKVFVJQ19QT1JUX01BWCA9IDQ5OTk5CkNPVU5URVJfSU4gPSAiU0JVX0lOIgpDT1VOVEVS
X09VVCA9ICJTQlVfT1VUIgpDT1VOVEVSX1BSRUZJWCA9ICJTQlUiCk1BTkFHRURfQ09ORl9HTE9C
UyA9ICgKICAgICIzMF9zYnVzZXJfKl9oeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIsCiAgICAiMzFf
c2J1c2VyXypfdHVpY19pbmJvdW5kcy5qc29uIiwKKQpVU0VSTkFNRV9SRSA9IHJlLmNvbXBpbGUo
ciJeW0EtWmEtejAtOV8tXXsxLDMyfSQiKQpUT0tFTl9SRSA9IHJlLmNvbXBpbGUociJeW2EtZjAt
OV17NjR9JCIpCkFOU0lfUkUgPSByZS5jb21waWxlKHIiXHgxYlxbWzAtOTtdKm0iKQpESVJFQ1Rf
UlVMRVNfTUVUQV9LRVkgPSAiZGlyZWN0X3J1bGVzX2pzb24iCkRJUkVDVF9SVUxFX0dST1VQX0lE
UyA9ICgiY25fcGFwZXJzIiwgImVuX3BhcGVycyIsICJjYW1wdXNfY29tbW9uIiwgImN1c3RvbSIp
CkRFRkFVTFRfVVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTiA9IGpzb24uZHVtcHMoCiAgICBs
aXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUyksIHNlcGFyYXRvcnM9KCIsIiwgIjoiKQopCkRFRkFV
TFRfR0xPQkFMX0RJUkVDVF9SVUxFUzogZGljdFtzdHIsIG9iamVjdF0gPSB7CiAgICAiZW5hYmxl
ZF9ncm91cHMiOiBbImN1c3RvbSJdLAogICAgImRpc2FibGVkX2RvbWFpbnMiOiBbXSwKICAgICJj
dXN0b21fZW50cmllcyI6IFtdLAp9CkRJUkVDVF9SVUxFX1BSRVNFVFM6IGRpY3Rbc3RyLCBkaWN0
W3N0ciwgb2JqZWN0XV0gPSB7CiAgICAiY25fcGFwZXJzIjogewogICAgICAgICJpZCI6ICJjbl9w
YXBlcnMiLAogICAgICAgICJuYW1lIjogIuS4reaWh+iuuuaWh+W6kyIsCiAgICAgICAgImRvbWFp
bnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImNua2kubmV0IiwgImxhYmVsIjogIuS4reWb
veefpee9kSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJ3YW5mYW5nZGF0YS5jb20uY24iLCAi
bGFiZWwiOiAi5LiH5pa55pWw5o2uIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImNxdmlwLmNv
bSIsICJsYWJlbCI6ICLnu7Tmma7mnJ/liIoifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiY2hh
b3hpbmcuY29tIiwgImxhYmVsIjogIui2heaYn+WPkeeOsCJ9LAogICAgICAgICAgICB7ImRvbWFp
biI6ICJkdXhpdS5jb20iLCAibGFiZWwiOiAi6K+756eA5a2m5pyvIn0sCiAgICAgICAgICAgIHsi
ZG9tYWluIjogIm5zdGwuZ292LmNuIiwgImxhYmVsIjogIuWbveWutuenkeaKgOWbvuS5puaWh+eM
ruS4reW/gyJ9LAogICAgICAgIF0sCiAgICB9LAogICAgImVuX3BhcGVycyI6IHsKICAgICAgICAi
aWQiOiAiZW5fcGFwZXJzIiwKICAgICAgICAibmFtZSI6ICLoi7HmloforrrmloflupMiLAogICAg
ICAgICJkb21haW5zIjogWwogICAgICAgICAgICB7ImRvbWFpbiI6ICJpZWVlLm9yZyIsICJsYWJl
bCI6ICJJRUVFIFhwbG9yZSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJzY2llbmNlZGlyZWN0
LmNvbSIsICJsYWJlbCI6ICJTY2llbmNlRGlyZWN0In0sCiAgICAgICAgICAgIHsiZG9tYWluIjog
ImVsc2V2aWVyLmNvbSIsICJsYWJlbCI6ICJFbHNldmllciJ9LAogICAgICAgICAgICB7ImRvbWFp
biI6ICJzcHJpbmdlci5jb20iLCAibGFiZWwiOiAiU3ByaW5nZXIifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAic3ByaW5nZXJsaW5rLmNvbSIsICJsYWJlbCI6ICJTcHJpbmdlckxpbmsifSwKICAg
ICAgICAgICAgeyJkb21haW4iOiAid2Vib2ZzY2llbmNlLmNvbSIsICJsYWJlbCI6ICJXZWIgb2Yg
U2NpZW5jZSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJjbGFyaXZhdGUuY29tIiwgImxhYmVs
IjogIkNsYXJpdmF0ZSDnp5Hnnb/llK/lrokifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiYWNt
Lm9yZyIsICJsYWJlbCI6ICJBQ00gRGlnaXRhbCBMaWJyYXJ5In0sCiAgICAgICAgICAgIHsiZG9t
YWluIjogIm5hdHVyZS5jb20iLCAibGFiZWwiOiAiTmF0dXJlIn0sCiAgICAgICAgICAgIHsiZG9t
YWluIjogIndpbGV5LmNvbSIsICJsYWJlbCI6ICJXaWxleSJ9LAogICAgICAgICAgICB7ImRvbWFp
biI6ICJ0YW5kZm9ubGluZS5jb20iLCAibGFiZWwiOiAiVGF5bG9yICYgRnJhbmNpcyJ9LAogICAg
ICAgICAgICB7ImRvbWFpbiI6ICJtZHBpLmNvbSIsICJsYWJlbCI6ICJNRFBJIn0sCiAgICAgICAg
ICAgIHsiZG9tYWluIjogImFjcy5vcmciLCAibGFiZWwiOiAiQUNTIOe+juWbveWMluWtpuS8miJ9
LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJhcHMub3JnIiwgImxhYmVsIjogIkFQUyDnvo7lm73n
iannkIblrabkvJoifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiaW9wLm9yZyIsICJsYWJlbCI6
ICJJT1Ag6Iux5Zu954mp55CG5a2m5LyaIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm94Zm9y
ZGpvdXJuYWxzLm9yZyIsICJsYWJlbCI6ICJPeGZvcmQgSm91cm5hbHMifSwKICAgICAgICAgICAg
eyJkb21haW4iOiAib3VwLmNvbSIsICJsYWJlbCI6ICLniZvmtKXlpKflrablh7rniYjnpL4gT1VQ
In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImNhbWJyaWRnZS5vcmciLCAibGFiZWwiOiAi5YmR
5qGl5aSn5a2m5Ye654mI56S+In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInNhZ2VwdWIuY29t
IiwgImxhYmVsIjogIlNBR0UgUHVibGljYXRpb25zIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjog
InNjaWVuY2VkaXJlY3Rhc3NldHMuY29tIiwgImxhYmVsIjogIlNjaWVuY2VEaXJlY3Qg6Z2Z5oCB
6LWE5rqQIn0sCiAgICAgICAgXSwKICAgIH0sCiAgICAiY2FtcHVzX2NvbW1vbiI6IHsKICAgICAg
ICAiaWQiOiAiY2FtcHVzX2NvbW1vbiIsCiAgICAgICAgIm5hbWUiOiAi5pWZ6IKy572RIGVkdS5j
biIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImVkdS5jbiIs
ICJsYWJlbCI6ICLlhajlm73pq5jmoKHlj4rnp5HnoJTpmaLmiYDln5/lkI0ifSwKICAgICAgICBd
LAogICAgfSwKICAgICJjdXN0b20iOiB7CiAgICAgICAgImlkIjogImN1c3RvbSIsCiAgICAgICAg
Im5hbWUiOiAi6Ieq5a6a5LmJ55u06L+e572R56uZIiwKICAgICAgICAiZG9tYWlucyI6IFtdLAog
ICAgfSwKfQpNVUxUSV9QQVJUX1BVQkxJQ19TVUZGSVhFUyA9IGZyb3plbnNldCh7CiAgICAiZWR1
LmNuIiwgImdvdi5jbiIsICJjb20uY24iLCAibmV0LmNuIiwgIm9yZy5jbiIsICJhYy5jbiIsICJt
aWwuY24iLAogICAgImNvLnVrIiwgImFjLnVrIiwgIm9yZy51ayIsICJnb3YudWsiLAogICAgImNv
LmpwIiwgImFjLmpwIiwgIm5lLmpwIiwgIm9yLmpwIiwgImdvLmpwIiwKICAgICJjb20uaGsiLCAi
ZWR1LmhrIiwgImdvdi5oayIsICJvcmcuaGsiLAogICAgImNvbS50dyIsICJlZHUudHciLCAiZ292
LnR3IiwgIm9yZy50dyIsCiAgICAiY29tLmF1IiwgImVkdS5hdSIsICJnb3YuYXUiLAogICAgImNv
bS5zZyIsICJlZHUuc2ciLAogICAgImNvLmtyIiwgImFjLmtyIiwKfSkKRE9NQUlOX0xBQkVMX1JF
ID0gcmUuY29tcGlsZShyIl5bYS16MC05XSg/OlthLXowLTktXXswLDYxfVthLXowLTldKT8kIikK
U1RBQ0tfV0lORE9XX1NFQ09ORFMgPSA2MC4wCkRBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTID0g
MzUKIyB1c2VyIGlkIC0+IGNvbWJpbmVkIHVwbG9hZCtkb3dubG9hZCBieXRlcyBhdCB0aGUgcHJl
dmlvdXMgYWRtaW4gcG9sbApfc3BlZWRfc2FtcGxlOiB0dXBsZVtmbG9hdCwgZGljdFtpbnQsIGlu
dF1dIHwgTm9uZSA9IE5vbmUKIyAoaWRsZV90aWNrcywgdG90YWxfdGlja3MpIGZyb20gL3Byb2Mv
c3RhdApfY3B1X3NhbXBsZTogdHVwbGVbaW50LCBpbnRdIHwgTm9uZSA9IE5vbmUKIyBQZXItZmFt
aWx5IGJ5dGUgdG90YWxzIGNhcHR1cmVkIGR1cmluZyB0aGUgbGF0ZXN0IHJlYWRfY291bnRlcnMo
KSBjYWxsCl9sYXN0X2ZhbWlseV9jb3VudGVyczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSA9
IHt9CiMgNjAtc2Vjb25kIHNsaWRpbmcgd2luZG93IHN0YXRlIGZvciByZWFsLXRpbWUgYWNjZXNz
X3N0YWNrIHRyYWNraW5nCl9zdGFja19wcmV2X2NvdW50ZXJzOiBkaWN0W2ludCwgZGljdFtzdHIs
IGludF1dID0ge30KX3N0YWNrX3dpbmRvdzogZGljdFtpbnQsIGxpc3RbdHVwbGVbZmxvYXQsIGlu
dCwgaW50XV1dID0ge30KX2xhc3RfYWNjZXNzX3N0YWNrOiBkaWN0W2ludCwgc3RyXSA9IHt9CgoK
Y2xhc3MgTWFuYWdlckVycm9yKFJ1bnRpbWVFcnJvcik6CiAgICBwYXNzCgoKY2xhc3MgV2ViUmVx
dWVzdEVycm9yKE1hbmFnZXJFcnJvcik6CiAgICBkZWYgX19pbml0X18oc2VsZiwgc3RhdHVzOiBp
bnQsIG1lc3NhZ2U6IHN0cik6CiAgICAgICAgc3VwZXIoKS5fX2luaXRfXyhtZXNzYWdlKQogICAg
ICAgIHNlbGYuc3RhdHVzID0gc3RhdHVzCgoKZGVmIG5vd19pc28oKSAtPiBzdHI6CiAgICByZXR1
cm4gZHQuZGF0ZXRpbWUubm93KGR0LnRpbWV6b25lLnV0YykucmVwbGFjZShtaWNyb3NlY29uZD0w
KS5pc29mb3JtYXQoKQoKCmRlZiBydW4oY21kOiBsaXN0W3N0cl0sICosIGNoZWNrOiBib29sID0g
VHJ1ZSwgY2FwdHVyZTogYm9vbCA9IEZhbHNlKSAtPiBzdWJwcm9jZXNzLkNvbXBsZXRlZFByb2Nl
c3Nbc3RyXToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuIHN1YnByb2Nlc3MuQ29tcGxl
dGVkUHJvY2VzcyhjbWQsIDAsICIiLCAiIikKICAgIHJldHVybiBzdWJwcm9jZXNzLnJ1bigKICAg
ICAgICBjbWQsCiAgICAgICAgY2hlY2s9Y2hlY2ssCiAgICAgICAgdGV4dD1UcnVlLAogICAgICAg
IHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUgaWYgY2FwdHVyZSBlbHNlIHN1YnByb2Nlc3MuREVWTlVM
TCwKICAgICAgICBzdGRlcnI9c3VicHJvY2Vzcy5QSVBFIGlmIGNhcHR1cmUgZWxzZSBzdWJwcm9j
ZXNzLkRFVk5VTEwsCiAgICApCgoKZGVmIGNvbW1hbmRfZXhpc3RzKG5hbWU6IHN0cikgLT4gYm9v
bDoKICAgIHJldHVybiBzaHV0aWwud2hpY2gobmFtZSkgaXMgbm90IE5vbmUKCgpkZWYgY29ubmVj
dCgpIC0+IHNxbGl0ZTMuQ29ubmVjdGlvbjoKICAgIFdPUktfRElSLm1rZGlyKHBhcmVudHM9VHJ1
ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9kKFdPUktfRElSLCAwbzc1NSkKICAgIGNvbm4g
PSBzcWxpdGUzLmNvbm5lY3QoREJfUEFUSCwgdGltZW91dD0zMCkKICAgIGNvbm4ucm93X2ZhY3Rv
cnkgPSBzcWxpdGUzLlJvdwogICAgY29ubi5leGVjdXRlKCJQUkFHTUEgam91cm5hbF9tb2RlPVdB
TCIpCiAgICBjb25uLmV4ZWN1dGUoIlBSQUdNQSBmb3JlaWduX2tleXM9T04iKQogICAgY29ubi5l
eGVjdXRlc2NyaXB0KAogICAgICAgICIiIgogICAgICAgIENSRUFURSBUQUJMRSBJRiBOT1QgRVhJ
U1RTIHVzZXJzICgKICAgICAgICAgICAgaWQgSU5URUdFUiBQUklNQVJZIEtFWSBBVVRPSU5DUkVN
RU5ULAogICAgICAgICAgICB1c2VybmFtZSBURVhUIE5PVCBOVUxMIFVOSVFVRSwKICAgICAgICAg
ICAgaXNfYWRtaW4gSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGlzX2FkbWluIElO
ICgwLCAxKSksCiAgICAgICAgICAgIHRva2VuIFRFWFQgTk9UIE5VTEwgVU5JUVVFLAogICAgICAg
ICAgICBwYXNzd29yZCBURVhUIE5PVCBOVUxMLAogICAgICAgICAgICBwb3J0IElOVEVHRVIgTk9U
IE5VTEwgVU5JUVVFLAogICAgICAgICAgICBxdW90YV9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERF
RkFVTFQgMCBDSEVDSyAocXVvdGFfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIHVwbG9hZF9ieXRl
cyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodXBsb2FkX2J5dGVzID49IDApLAog
ICAgICAgICAgICBkb3dubG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVD
SyAoZG93bmxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXIg
SU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAsCiAgICAgICAgICAgIGxhc3RfZG93bmxvYWRfY291
bnRlciBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCwKICAgICAgICAgICAgZW5hYmxlZCBJTlRF
R0VSIE5PVCBOVUxMIERFRkFVTFQgMSBDSEVDSyAoZW5hYmxlZCBJTiAoMCwgMSkpLAogICAgICAg
ICAgICBkaXNhYmxlZF9yZWFzb24gVEVYVCBOT1QgTlVMTCBERUZBVUxUICcnLAogICAgICAgICAg
ICBub3RlIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJywKICAgICAgICAgICAgZXhwaXJlc19hdCBU
RVhUIE5PVCBOVUxMIERFRkFVTFQgJycsCiAgICAgICAgICAgIHN1Yl9tb2RlIFRFWFQgTk9UIE5V
TEwgREVGQVVMVCAnY2FtcHVzJyBDSEVDSyAoc3ViX21vZGUgSU4gKCdjYW1wdXMnLCAnbm9ybWFs
JykpLAogICAgICAgICAgICBkaXJlY3RfcnVsZV9ncm91cHMgVEVYVCBOT1QgTlVMTCBERUZBVUxU
ICdbImNuX3BhcGVycyIsImVuX3BhcGVycyIsImNhbXB1c19jb21tb24iLCJjdXN0b20iXScsCiAg
ICAgICAgICAgIGNyZWF0ZWRfYXQgVEVYVCBOT1QgTlVMTCwKICAgICAgICAgICAgdXBkYXRlZF9h
dCBURVhUIE5PVCBOVUxMCiAgICAgICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUgSUYgTk9UIEVY
SVNUUyBtZXRhICgKICAgICAgICAgICAga2V5IFRFWFQgUFJJTUFSWSBLRVksCiAgICAgICAgICAg
IHZhbHVlIFRFWFQgTk9UIE5VTEwKICAgICAgICApOwogICAgICAgIENSRUFURSBUQUJMRSBJRiBO
T1QgRVhJU1RTIGRhaWx5X3VzYWdlICgKICAgICAgICAgICAgZGF5IFRFWFQgTk9UIE5VTEwsCiAg
ICAgICAgICAgIHVzZXJfaWQgSU5URUdFUiBOT1QgTlVMTCwKICAgICAgICAgICAgdXBsb2FkX2J5
dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh1cGxvYWRfYnl0ZXMgPj0gMCks
CiAgICAgICAgICAgIGRvd25sb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENI
RUNLIChkb3dubG9hZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgUFJJTUFSWSBLRVkgKGRheSwg
dXNlcl9pZCkKICAgICAgICApOwogICAgICAgICIiIgogICAgKQogICAgY29sdW1ucyA9IHtyb3db
MV0gZm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlBSQUdNQSB0YWJsZV9pbmZvKHVzZXJzKSIpfQog
ICAgaWYgInR1aWNfcG9ydCIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAog
ICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiB0dWljX3BvcnQgSU5URUdF
UiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKHR1aWNfcG9ydCA+PSAwKSIKICAgICAgICApCiAg
ICBpZiAiZGlzYWJsZWRfcmVhc29uIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIGRpc2FibGVkX3Jl
YXNvbiBURVhUIE5PVCBOVUxMIERFRkFVTFQgJyciCiAgICAgICAgKQogICAgaWYgIm5vdGUiIG5v
dCBpbiBjb2x1bW5zOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRB
QkxFIHVzZXJzIEFERCBDT0xVTU4gbm90ZSBURVhUIE5PVCBOVUxMIERFRkFVTFQgJyciCiAgICAg
ICAgKQogICAgaWYgImV4cGlyZXNfYXQiIG5vdCBpbiBjb2x1bW5zOgogICAgICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFERCBDT0xVTU4gZXhwaXJlc19h
dCBURVhUIE5PVCBOVUxMIERFRkFVTFQgJyciCiAgICAgICAgKQogICAgaWYgInN1Yl9tb2RlIiBu
b3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBU
QUJMRSB1c2VycyBBREQgQ09MVU1OIHN1Yl9tb2RlIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnY2Ft
cHVzJyAiCiAgICAgICAgICAgICJDSEVDSyAoc3ViX21vZGUgSU4gKCdjYW1wdXMnLCAnbm9ybWFs
JykpIgogICAgICAgICkKICAgIGlmICJkaXJlY3RfcnVsZV9ncm91cHMiIG5vdCBpbiBjb2x1bW5z
OgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFE
RCBDT0xVTU4gZGlyZWN0X3J1bGVfZ3JvdXBzIFRFWFQgTk9UIE5VTEwgIgogICAgICAgICAgICBm
IkRFRkFVTFQgJ3tERUZBVUxUX1VTRVJfRElSRUNUX1JVTEVfR1JPVVBTX0pTT059JyIKICAgICAg
ICApCiAgICAgICAgaWYgImRpcmVjdF9ydWxlc19lbmFibGVkIiBpbiBjb2x1bW5zOgogICAgICAg
ICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBkaXJl
Y3RfcnVsZV9ncm91cHM9J1tdJyBXSEVSRSBkaXJlY3RfcnVsZXNfZW5hYmxlZD0wIgogICAgICAg
ICAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIkNSRUFURSBVTklRVUUgSU5ERVggSUYg
Tk9UIEVYSVNUUyBpZHhfdXNlcnNfdHVpY19wb3J0ICIKICAgICAgICAiT04gdXNlcnModHVpY19w
b3J0KSBXSEVSRSB0dWljX3BvcnQgPiAwIgogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAg
ICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAg
ICAgICAgKFNFUlZFUl9RVU9UQV9NRVRBX0tFWSwgc3RyKERFRkFVTFRfU0VSVkVSX01PTlRITFlf
UVVPVEEpKSwKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9S
RSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAgIChCSUxMSU5HX1JF
U0VUX0RBWV9NRVRBX0tFWSwgc3RyKERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkpKSwKICAgICkK
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5
LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAgIChBVVRPX0RJU0FCTEVfTUVUQV9LRVksICIw
IiksCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5U
TyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoCiAgICAgICAgICAgIERJ
UkVDVF9SVUxFU19NRVRBX0tFWSwKICAgICAgICAgICAganNvbi5kdW1wcyhERUZBVUxUX0dMT0JB
TF9ESVJFQ1RfUlVMRVMsIGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwiLCAiOiIp
KSwKICAgICAgICApLAogICAgKQogICAgY3ljbGVfaWQgPSBjdXJyZW50X2JpbGxpbmdfY3ljbGUo
Y29ubikKICAgIGV4aXN0aW5nX2N5Y2xlID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1Qg
dmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKFRSQUZGSUNfTU9OVEhfTUVUQV9LRVksKQog
ICAgKS5mZXRjaG9uZSgpCiAgICBpZiBleGlzdGluZ19jeWNsZSBpcyBOb25lOgogICAgICAgIGNv
bm4uZXhlY3V0ZSgKICAgICAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxV
RVMgKD8sPykiLAogICAgICAgICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgY3ljbGVfaWQp
LAogICAgICAgICkKICAgIGVsaWYgTEVHQUNZX01PTlRIX1JFLmZ1bGxtYXRjaChleGlzdGluZ19j
eWNsZVsidmFsdWUiXSk6CiAgICAgICAgIyBTbW9vdGggbWlncmF0aW9uIGZyb20gbGVnYWN5IFlZ
WVktTU0gdG8gWVlZWS1NTS1ERCB3aXRob3V0IHplcm9pbmcgdXNhZ2UuCiAgICAgICAgaWYgZXhp
c3RpbmdfY3ljbGVbInZhbHVlIl0gaW4ge25vd19jbigpLnN0cmZ0aW1lKCIlWS0lbSIpLCBjeWNs
ZV9pZFs6N119OgogICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBE
QVRFIG1ldGEgU0VUIHZhbHVlPT8gV0hFUkUga2V5PT8iLAogICAgICAgICAgICAgICAgKGN5Y2xl
X2lkLCBUUkFGRklDX01PTlRIX01FVEFfS0VZKSwKICAgICAgICAgICAgKQogICAgY29ubi5jb21t
aXQoKQogICAgdHJ5OgogICAgICAgIG9zLmNobW9kKERCX1BBVEgsIDBvNjAwKQogICAgZXhjZXB0
IEZpbGVOb3RGb3VuZEVycm9yOgogICAgICAgIHBhc3MKICAgIHJldHVybiBjb25uCgoKZGVmIGNv
bm5lY3RfcmVhZG9ubHkoKSAtPiBzcWxpdGUzLkNvbm5lY3Rpb246CiAgICAiIiJPcGVuIFNRTGl0
ZSBpbiByZWFkLW9ubHkgbW9kZSAoV0FMLXNhZmUsIG5ldmVyIGFjcXVpcmVzIGEgd3JpdGUgbG9j
aykuIiIiCiAgICBpZiBub3QgREJfUEFUSC5leGlzdHMoKToKICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNTAzLCAi5pWw5o2u5bqT5bCa5pyq5Yid5aeL5YyW44CCIikKICAgIGNvbm4gPSBz
cWxpdGUzLmNvbm5lY3QoZiJ7REJfUEFUSC5yZXNvbHZlKCkuYXNfdXJpKCl9P21vZGU9cm8iLCB1
cmk9VHJ1ZSwgdGltZW91dD0xMCkKICAgIGNvbm4ucm93X2ZhY3RvcnkgPSBzcWxpdGUzLlJvdwog
ICAgcmV0dXJuIGNvbm4KCgpAY29udGV4dGxpYi5jb250ZXh0bWFuYWdlcgpkZWYgcHJvY2Vzc19s
b2NrKCk6CiAgICBXT1JLX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAg
ICBsb2NrX3BhdGggPSBXT1JLX0RJUiAvICJzYi11c2VyLmxvY2siCiAgICB3aXRoIGxvY2tfcGF0
aC5vcGVuKCJhKyIsIGVuY29kaW5nPSJ1dGYtOCIpIGFzIGxvY2tfZmlsZToKICAgICAgICBvcy5j
aG1vZChsb2NrX3BhdGgsIDBvNjAwKQogICAgICAgIGlmIGZjbnRsIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICBmY250bC5mbG9jayhsb2NrX2ZpbGUuZmlsZW5vKCksIGZjbnRsLkxPQ0tfRVgpCiAg
ICAgICAgeWllbGQKCgpkZWYgcGFyc2VfcXVvdGFfZ2IodmFsdWU6IHN0cikgLT4gaW50OgogICAg
dHJ5OgogICAgICAgIGFtb3VudCA9IGRlY2ltYWwuRGVjaW1hbCh2YWx1ZSkKICAgIGV4Y2VwdCBk
ZWNpbWFsLkludmFsaWRPcGVyYXRpb24gYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC77ybMCDooajnpLrk
uI3pmZDph4/jgIIiKSBmcm9tIGV4YwogICAgaWYgbm90IGFtb3VudC5pc19maW5pdGUoKToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIua1gemHj+mineW6puW/hemhu+aYr+aciemZkOaVsOWt
l++8jOWNleS9jeS4uiBHQu+8mzAg6KGo56S65LiN6ZmQ6YeP44CCIikKICAgIGlmIGFtb3VudCA8
IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqbkuI3og73lsI/kuo4g
MOOAgiIpCiAgICBxdW90YV9ieXRlcyA9IGludChhbW91bnQgKiBHSUIpCiAgICBpZiBxdW90YV9i
eXRlcyA+IDIgKiogNjMgLSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5rWB6YeP6aKd
5bqm6L+H5aSn44CCIikKICAgIHJldHVybiBxdW90YV9ieXRlcwoKCmRlZiBwYXJzZV9zZXJ2ZXJf
cXVvdGFfdGIodmFsdWU6IHN0cikgLT4gaW50OgogICAgdHJ5OgogICAgICAgIGFtb3VudCA9IGRl
Y2ltYWwuRGVjaW1hbCh2YWx1ZSkKICAgIGV4Y2VwdCBkZWNpbWFsLkludmFsaWRPcGVyYXRpb24g
YXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP5b+F
6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IFRC44CCIikgZnJvbSBleGMKICAgIGlmIG5vdCBhbW91
bnQuaXNfZmluaXRlKCkgb3IgYW1vdW50IDw9IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/lpKfkuo4gMCDnmoTmnInpmZDmlbDlrZfvvIzl
jZXkvY3kuLogVELjgIIiKQogICAgcXVvdGFfYnl0ZXMgPSBpbnQoYW1vdW50ICogVElCKQogICAg
aWYgcXVvdGFfYnl0ZXMgPiAyICoqIDYzIC0gMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
IuacjeWKoeWZqOaciOa1gemHj+S4iumZkOi/h+Wkp+OAgiIpCiAgICByZXR1cm4gcXVvdGFfYnl0
ZXMKCgpkZWYgZm10X2diKHZhbHVlOiBpbnQpIC0+IHN0cjoKICAgIHJldHVybiBmInt2YWx1ZSAv
IEdJQjouMmZ9IEdCIgoKCmRlZiBmbXRfdHJhZmZpYyh2YWx1ZTogaW50KSAtPiBzdHI6CiAgICBp
ZiB2YWx1ZSA+PSBUSUI6CiAgICAgICAgcmV0dXJuIGYie3ZhbHVlIC8gVElCOi4yZn0gVEIiCiAg
ICByZXR1cm4gZm10X2diKHZhbHVlKQoKCmRlZiBub3dfY24oKSAtPiBkdC5kYXRldGltZToKICAg
IHJldHVybiBkdC5kYXRldGltZS5ub3coVFpfQ04pCgoKZGVmIHRvZGF5X2NuX3N0cigpIC0+IHN0
cjoKICAgIHJldHVybiBub3dfY24oKS5zdHJmdGltZSgiJVktJW0tJWQiKQoKCmRlZiBwYXJzZV9i
aWxsaW5nX3Jlc2V0X2RheSh2YWx1ZTogb2JqZWN0KSAtPiBpbnQ6CiAgICBpZiBpc2luc3RhbmNl
KHZhbHVlLCBib29sKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemHjee9ruaX
peW/hemhu+aYryAxIOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgaWYgaXNpbnN0YW5j
ZSh2YWx1ZSwgaW50KToKICAgICAgICBkYXkgPSB2YWx1ZQogICAgZWxpZiBpc2luc3RhbmNlKHZh
bHVlLCBzdHIpIGFuZCB2YWx1ZS5zdHJpcCgpLmlzZGlnaXQoKToKICAgICAgICBkYXkgPSBpbnQo
dmFsdWUuc3RyaXAoKSkKICAgIGVsc2U6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLotKbl
jZXph43nva7ml6Xlv4XpobvmmK8gMSDliLAgMzEg5LmL6Ze055qE5pW05pWw44CCIikKICAgIGlm
IG5vdCAxIDw9IGRheSA8PSAzMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemH
jee9ruaXpeW/hemhu+aYryAxIOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgcmV0dXJu
IGRheQoKCmRlZiBwYXJzZV9ub3RlKHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIHZhbHVl
IGlzIE5vbmU6CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwg
c3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWkh+azqOW/hemhu+aYr+Wtl+espuS4
suOAgiIpCiAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQogICAgaWYgbGVuKGNsZWFuZWQpID4g
TUFYX05PVEVfTEVOR1RIOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuWkh+azqOmVv+W6
puS4jeiDvei2hei/hyB7TUFYX05PVEVfTEVOR1RIfSDkuKrlrZfnrKbjgIIiKQogICAgcmV0dXJu
IGNsZWFuZWQKCgpkZWYgcGFyc2VfZXhwaXJlc19hdCh2YWx1ZTogb2JqZWN0KSAtPiBzdHI6CiAg
ICBpZiB2YWx1ZSBpcyBOb25lOgogICAgICAgIHJldHVybiAiIgogICAgaWYgbm90IGlzaW5zdGFu
Y2UodmFsdWUsIHN0cik6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6XmnJ/m
oLzlvI/ml6DmlYjvvIzlupTkuLogWVlZWS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAgY2xlYW5l
ZCA9IHZhbHVlLnN0cmlwKCkKICAgIGlmIG5vdCBjbGVhbmVkOgogICAgICAgIHJldHVybiAiIgog
ICAgaWYgbm90IERBVEVfUkUuZnVsbG1hdGNoKGNsZWFuZWQpOgogICAgICAgIHJhaXNlIE1hbmFn
ZXJFcnJvcigi5Yiw5pyf5pel5pyf5qC85byP5peg5pWI77yM5bqU5Li6IFlZWVktTU0tREQg5oiW
55WZ56m644CCIikKICAgIHRyeToKICAgICAgICBkdC5kYXRlLmZyb21pc29mb3JtYXQoY2xlYW5l
ZCkKICAgIGV4Y2VwdCBWYWx1ZUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoIuWIsOacn+aXpeacn+S4jeaYr+acieaViOeahOWFrOWOhuaXpeacn+OAgiIpIGZyb20gZXhj
CiAgICByZXR1cm4gY2xlYW5lZAoKCmRlZiBwYXJzZV9zdWJfbW9kZSh2YWx1ZTogb2JqZWN0KSAt
PiBzdHI6CiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKSBvciB2YWx1ZSBub3QgaW4g
VkFMSURfU1VCX01PREVTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5byP
5Y+q6IO95pivIGNhbXB1cyDmiJYgbm9ybWFs44CCIikKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBp
c191c2VyX2V4cGlyZWQocm93OiBzcWxpdGUzLlJvdywgdG9kYXk6IHN0ciB8IE5vbmUgPSBOb25l
KSAtPiBib29sOgogICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHJldHVybiBGYWxzZQog
ICAgZXhwaXJlc19hdCA9IHJvd1siZXhwaXJlc19hdCJdCiAgICBpZiBub3QgZXhwaXJlc19hdDoK
ICAgICAgICByZXR1cm4gRmFsc2UKICAgIHJlZiA9IHRvZGF5X2NuX3N0cigpIGlmIHRvZGF5IGlz
IE5vbmUgZWxzZSB0b2RheQogICAgcmV0dXJuIHJlZiA+IGV4cGlyZXNfYXQKCgpkZWYgZXhwaXJl
c19hdF91bml4X3RzKGV4cGlyZXNfYXQ6IHN0cikgLT4gaW50IHwgTm9uZToKICAgIGlmIG5vdCBl
eHBpcmVzX2F0OgogICAgICAgIHJldHVybiBOb25lCiAgICBkYXRlX29iaiA9IGR0LmRhdGUuZnJv
bWlzb2Zvcm1hdChleHBpcmVzX2F0KQogICAgZW5kX29mX2RheSA9IGR0LmRhdGV0aW1lKAogICAg
ICAgIGRhdGVfb2JqLnllYXIsIGRhdGVfb2JqLm1vbnRoLCBkYXRlX29iai5kYXksIDIzLCA1OSwg
NTksIHR6aW5mbz1UWl9DTgogICAgKQogICAgcmV0dXJuIGludChlbmRfb2ZfZGF5LnRpbWVzdGFt
cCgpKQoKCmRlZiBiaWxsaW5nX2N5Y2xlX3N0YXJ0KHJlc2V0X2RheTogaW50LCB0b2RheTogZHQu
ZGF0ZSB8IE5vbmUgPSBOb25lKSAtPiBzdHI6CiAgICByZWYgPSBub3dfY24oKS5kYXRlKCkgaWYg
dG9kYXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAgICBjbGFtcGVkID0gbWluKHJlc2V0X2RheSwgY2Fs
ZW5kYXIubW9udGhyYW5nZShyZWYueWVhciwgcmVmLm1vbnRoKVsxXSkKICAgIGlmIHJlZi5kYXkg
Pj0gY2xhbXBlZDoKICAgICAgICByZXR1cm4gZHQuZGF0ZShyZWYueWVhciwgcmVmLm1vbnRoLCBj
bGFtcGVkKS5pc29mb3JtYXQoKQogICAgaWYgcmVmLm1vbnRoID09IDE6CiAgICAgICAgcHJldl95
ZWFyLCBwcmV2X21vbnRoID0gcmVmLnllYXIgLSAxLCAxMgogICAgZWxzZToKICAgICAgICBwcmV2
X3llYXIsIHByZXZfbW9udGggPSByZWYueWVhciwgcmVmLm1vbnRoIC0gMQogICAgcHJldl9jbGFt
cGVkID0gbWluKHJlc2V0X2RheSwgY2FsZW5kYXIubW9udGhyYW5nZShwcmV2X3llYXIsIHByZXZf
bW9udGgpWzFdKQogICAgcmV0dXJuIGR0LmRhdGUocHJldl95ZWFyLCBwcmV2X21vbnRoLCBwcmV2
X2NsYW1wZWQpLmlzb2Zvcm1hdCgpCgoKZGVmIGN1cnJlbnRfdHJhZmZpY19tb250aChyZXNldF9k
YXk6IGludCB8IE5vbmUgPSBOb25lKSAtPiBzdHI6CiAgICBkYXkgPSBERUZBVUxUX0JJTExJTkdf
UkVTRVRfREFZIGlmIHJlc2V0X2RheSBpcyBOb25lIGVsc2UgcmVzZXRfZGF5CiAgICByZXR1cm4g
YmlsbGluZ19jeWNsZV9zdGFydChkYXkpCgoKZGVmIGJpbGxpbmdfcmVzZXRfZGF5KGNvbm46IHNx
bGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAg
ICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKEJJTExJTkdfUkVTRVRfREFZ
X01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgdHJ5OgogICAgICAgIHZhbHVlID0gaW50
KHJvd1sidmFsdWUiXSkgaWYgcm93IGlzIG5vdCBOb25lIGVsc2UgREVGQVVMVF9CSUxMSU5HX1JF
U0VUX0RBWQogICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgIHZhbHVl
ID0gREVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWQogICAgaWYgbm90IDEgPD0gdmFsdWUgPD0gMzE6
CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICByZXR1cm4gdmFs
dWUKCgpkZWYgY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikg
LT4gc3RyOgogICAgZGF5ID0gYmlsbGluZ19yZXNldF9kYXkoY29ubikKICAgIGlmIGRheSA9PSBE
RUZBVUxUX0JJTExJTkdfUkVTRVRfREFZOgogICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNf
bW9udGgoKQogICAgdHJ5OgogICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9udGgoZGF5
KQogICAgZXhjZXB0IFR5cGVFcnJvcjoKICAgICAgICByZXR1cm4gY3VycmVudF90cmFmZmljX21v
bnRoKCkKCgpkZWYgc2V0X2JpbGxpbmdfcmVzZXRfZGF5KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgZGF5OiBpbnQpIC0+IE5vbmU6CiAgICB2YWxpZF9kYXkgPSBwYXJzZV9iaWxsaW5nX3Jlc2V0
X2RheShkYXkpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5
LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFU
RSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChCSUxMSU5HX1JFU0VUX0RBWV9N
RVRBX0tFWSwgc3RyKHZhbGlkX2RheSkpLAogICAgKQogICAgIyBQcm90ZWN0IGN1cnJlbnQgbW9u
dGggdXNhZ2UgZnJvbSBhY2NpZGVudGFsIHJlc2V0IHdoZW4gY2hhbmdpbmcgYmlsbGluZyBkYXku
CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBW
QUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFs
dWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCBiaWxs
aW5nX2N5Y2xlX3N0YXJ0KHZhbGlkX2RheSkpLAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRl
ZiBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGJv
b2w6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1l
dGEgV0hFUkUga2V5PT8iLCAoQVVUT19ESVNBQkxFX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUo
KQogICAgcmV0dXJuIHJvdyBpcyBub3QgTm9uZSBhbmQgcm93WyJ2YWx1ZSJdID09ICIxIgoKCmRl
ZiBzZXRfYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBl
bmFibGVkOiBib29sKSAtPiBOb25lOgogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQg
SU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qo
a2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoQVVUT19E
SVNBQkxFX01FVEFfS0VZLCAiMSIgaWYgZW5hYmxlZCBlbHNlICIwIiksCiAgICApCiAgICBjb25u
LmNvbW1pdCgpCgoKZGVmIG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKHJhdzogb2JqZWN0KSAtPiBz
dHI6CiAgICAiIiJFeHRyYWN0IGFuZCBub3JtYWxpemUgYW4gZVRMRCsxIHJvb3QgZG9tYWluIGZy
b20gYSBVUkwsIHJ1bGUgbGluZSwgb3IgaG9zdC4iIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJh
dywgc3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfn+WQjeW/hemhu+aYr+Wtl+es
puS4suOAgiIpCiAgICB0ZXh0ID0gcmF3LnN0cmlwKCkKICAgIGlmIG5vdCB0ZXh0OgogICAgICAg
IHJhaXNlIE1hbmFnZXJFcnJvcigi5Z+f5ZCN5LiN6IO95Li656m644CCIikKICAgIGlmIHRleHQu
c3RhcnRzd2l0aCgiLSAiKToKICAgICAgICB0ZXh0ID0gdGV4dFsyOl0uc3RyaXAoKQogICAgdXBw
ZXIgPSB0ZXh0LnVwcGVyKCkKICAgIGlmIHVwcGVyLnN0YXJ0c3dpdGgoIkRPTUFJTi1TVUZGSVgs
Iikgb3IgdXBwZXIuc3RhcnRzd2l0aCgiRE9NQUlOLCIpOgogICAgICAgIHBhcnRzID0gdGV4dC5z
cGxpdCgiLCIsIDIpCiAgICAgICAgdGV4dCA9IHBhcnRzWzFdLnN0cmlwKCkuc3RyaXAoIlwiJyIp
IGlmIGxlbihwYXJ0cykgPj0gMiBlbHNlICIiCiAgICBpZiBub3QgdGV4dDoKICAgICAgICByYWlz
ZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTln5/lkI3miJbnvZHlnYDvvJp7cmF3fSIpCiAgICBp
ZiAiOi8vIiBpbiB0ZXh0OgogICAgICAgIHBhcnNlZCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdCh0
ZXh0KQogICAgZWxzZToKICAgICAgICBwYXJzZWQgPSB1cmxsaWIucGFyc2UudXJsc3BsaXQoImh0
dHA6Ly8iICsgdGV4dCkKICAgIGhvc3QgPSAocGFyc2VkLmhvc3RuYW1lIG9yICIiKS5zdHJpcCgp
Lmxvd2VyKCkucnN0cmlwKCIuIikKICAgIGlmIG5vdCBob3N0IG9yIGxlbihob3N0KSA+IDI1MyBv
ciAiLiIgbm90IGluIGhvc3Qgb3IgIjoiIGluIGhvc3Q6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKGYi5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A77yae3Jhd30iKQogICAgbGFiZWxzID0gaG9z
dC5zcGxpdCgiLiIpCiAgICBpZiBhbnkobm90IERPTUFJTl9MQUJFTF9SRS5mdWxsbWF0Y2gobGFi
ZWwpIGZvciBsYWJlbCBpbiBsYWJlbHMpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaX
oOaViOeahOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGlmIGxhYmVsc1stMV0uaXNkaWdp
dCgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuS7heaUr+aMgeWfn+WQje+8jOS4jeaU
r+aMgSBJUCDlnLDlnYDvvJp7cmF3fSIpCiAgICBpZiBob3N0IGluIE1VTFRJX1BBUlRfUFVCTElD
X1NVRkZJWEVTOgogICAgICAgIHJldHVybiBob3N0CiAgICBpZiBsZW4obGFiZWxzKSA+PSAzIGFu
ZCAiLiIuam9pbihsYWJlbHNbLTI6XSkgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAg
ICAgICAgcmV0dXJuICIuIi5qb2luKGxhYmVsc1stMzpdKQogICAgcmV0dXJuICIuIi5qb2luKGxh
YmVsc1stMjpdKQoKCmRlZiBwYXJzZV91c2VyX2RpcmVjdF9ydWxlX2dyb3VwcyhyYXc6IG9iamVj
dCkgLT4gbGlzdFtzdHJdOgogICAgaWYgaXNpbnN0YW5jZShyYXcsIGxpc3QpOgogICAgICAgIGl0
ZW1zID0gcmF3CiAgICBlbGlmIGlzaW5zdGFuY2UocmF3LCBzdHIpOgogICAgICAgIHRyeToKICAg
ICAgICAgICAgcGFyc2VkID0ganNvbi5sb2FkcyhyYXcpCiAgICAgICAgZXhjZXB0IGpzb24uSlNP
TkRlY29kZUVycm9yOgogICAgICAgICAgICByZXR1cm4gbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9J
RFMpCiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocGFyc2VkLCBsaXN0KToKICAgICAgICAgICAg
cmV0dXJuIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAgICAgIGl0ZW1zID0gcGFyc2Vk
CiAgICBlbHNlOgogICAgICAgIHJldHVybiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUykKICAg
IGFsbG93ZWQgPSB7aXRlbSBmb3IgaXRlbSBpbiBpdGVtcyBpZiBpc2luc3RhbmNlKGl0ZW0sIHN0
cikgYW5kIGl0ZW0gaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTfQogICAgcmV0dXJuIFtnaWQgZm9y
IGdpZCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGluIGFsbG93ZWRdCgoKZGVmIHZh
bGlkYXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChncm91cHM6IG9iamVjdCkgLT4gbGlzdFtz
dHJdOgogICAgaWYgbm90IGlzaW5zdGFuY2UoZ3JvdXBzLCBsaXN0KToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoImdyb3VwcyDlv4XpobvmmK/liIbnu4QgSUQg5pWw57uE44CCIikKICAgIHNl
ZW46IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBpdGVtIGluIGdyb3VwczoKICAgICAgICBpZiBu
b3QgaXNpbnN0YW5jZShpdGVtLCBzdHIpIG9yIGl0ZW0gbm90IGluIERJUkVDVF9SVUxFX0dST1VQ
X0lEUzoKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE55u06L+e6KeE
5YiZ5YiG57uE77yae2l0ZW19IikKICAgICAgICBzZWVuLmFkZChpdGVtKQogICAgcmV0dXJuIFtn
aWQgZm9yIGdpZCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGluIHNlZW5dCgoKZGVm
IGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGRp
Y3Rbc3RyLCBvYmplY3RdOgogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1Qg
dmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKERJUkVDVF9SVUxFU19NRVRBX0tFWSwpCiAg
ICApLmZldGNob25lKCkKICAgIHJhdzogZGljdFtzdHIsIG9iamVjdF0gPSB7fQogICAgaWYgcm93
IGlzIG5vdCBOb25lOgogICAgICAgIHRyeToKICAgICAgICAgICAgcGFyc2VkID0ganNvbi5sb2Fk
cyhyb3dbInZhbHVlIl0pCiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocGFyc2VkLCBkaWN0KToK
ICAgICAgICAgICAgICAgIHJhdyA9IHBhcnNlZAogICAgICAgIGV4Y2VwdCBqc29uLkpTT05EZWNv
ZGVFcnJvcjoKICAgICAgICAgICAgcmF3ID0ge30KICAgIHJhd19lbmFibGVkID0gcmF3LmdldCgi
ZW5hYmxlZF9ncm91cHMiLCBERUZBVUxUX0dMT0JBTF9ESVJFQ1RfUlVMRVNbImVuYWJsZWRfZ3Jv
dXBzIl0pCiAgICBpZiBpc2luc3RhbmNlKHJhd19lbmFibGVkLCBsaXN0KToKICAgICAgICBlbmFi
bGVkX3NldCA9IHtnIGZvciBnIGluIHJhd19lbmFibGVkIGlmIGlzaW5zdGFuY2UoZywgc3RyKSBh
bmQgZyBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFN9CiAgICAgICAgZW5hYmxlZF9ncm91cHMgPSBb
Z2lkIGZvciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTIGlmIGdpZCBpbiBlbmFibGVkX3Nl
dF0KICAgIGVsc2U6CiAgICAgICAgZW5hYmxlZF9ncm91cHMgPSBbImN1c3RvbSJdCiAgICByYXdf
ZGlzYWJsZWQgPSByYXcuZ2V0KCJkaXNhYmxlZF9kb21haW5zIiwgW10pCiAgICBkaXNhYmxlZF9k
b21haW5zOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgaXNpbnN0YW5jZShyYXdfZGlzYWJsZWQsIGxp
c3QpOgogICAgICAgIHNlZW5fZGlzYWJsZWQ6IHNldFtzdHJdID0gc2V0KCkKICAgICAgICBmb3Ig
aXRlbSBpbiByYXdfZGlzYWJsZWQ6CiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UoaXRlbSwgc3Ry
KToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBkb20gPSBub3JtYWxp
emVfZGlyZWN0X2RvbWFpbihpdGVtKQogICAgICAgICAgICAgICAgZXhjZXB0IE1hbmFnZXJFcnJv
cjoKICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAgaWYgZG9tIG5v
dCBpbiBzZWVuX2Rpc2FibGVkOgogICAgICAgICAgICAgICAgICAgIHNlZW5fZGlzYWJsZWQuYWRk
KGRvbSkKICAgICAgICAgICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zLmFwcGVuZChkb20pCiAg
ICAgICAgZGlzYWJsZWRfZG9tYWlucy5zb3J0KCkKICAgIHJhd19jdXN0b20gPSByYXcuZ2V0KCJj
dXN0b21fZW50cmllcyIsIFtdKQogICAgY3VzdG9tX2VudHJpZXM6IGxpc3RbZGljdFtzdHIsIG9i
amVjdF1dID0gW10KICAgIGlmIGlzaW5zdGFuY2UocmF3X2N1c3RvbSwgbGlzdCk6CiAgICAgICAg
c2Vlbl9wYWlyczogc2V0W3R1cGxlW3N0ciwgc3RyXV0gPSBzZXQoKQogICAgICAgIGZvciBlbnRy
eSBpbiByYXdfY3VzdG9tOgogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShlbnRyeSwgZGlj
dCk6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBncm91cCA9IGVudHJ5Lmdl
dCgiZ3JvdXAiKQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShncm91cCwgc3RyKSBvciBn
cm91cCBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAgICAgICAgICAgICAgY29udGlu
dWUKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgZG9tYWluID0gbm9ybWFsaXplX2Rp
cmVjdF9kb21haW4oZW50cnkuZ2V0KCJkb21haW4iKSkKICAgICAgICAgICAgZXhjZXB0IE1hbmFn
ZXJFcnJvcjoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIHBhaXIgPSAoZ3Jv
dXAsIGRvbWFpbikKICAgICAgICAgICAgaWYgcGFpciBpbiBzZWVuX3BhaXJzOgogICAgICAgICAg
ICAgICAgY29udGludWUKICAgICAgICAgICAgc2Vlbl9wYWlycy5hZGQocGFpcikKICAgICAgICAg
ICAgbGFiZWwgPSBlbnRyeS5nZXQoImxhYmVsIiwgIiIpCiAgICAgICAgICAgIGxhYmVsX3N0ciA9
IGxhYmVsLnN0cmlwKClbOk1BWF9OT1RFX0xFTkdUSF0gaWYgaXNpbnN0YW5jZShsYWJlbCwgc3Ry
KSBlbHNlICIiCiAgICAgICAgICAgIGVuYWJsZWRfdmFsID0gZW50cnkuZ2V0KCJlbmFibGVkIiwg
VHJ1ZSkKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgICAg
ICJncm91cCI6IGdyb3VwLAogICAgICAgICAgICAgICAgImRvbWFpbiI6IGRvbWFpbiwKICAgICAg
ICAgICAgICAgICJsYWJlbCI6IGxhYmVsX3N0ciwKICAgICAgICAgICAgICAgICJlbmFibGVkIjog
Ym9vbChlbmFibGVkX3ZhbCksCiAgICAgICAgICAgIH0pCiAgICByZXR1cm4gewogICAgICAgICJl
bmFibGVkX2dyb3VwcyI6IGVuYWJsZWRfZ3JvdXBzLAogICAgICAgICJkaXNhYmxlZF9kb21haW5z
IjogZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBjdXN0b21fZW50
cmllcywKICAgIH0KCgpkZWYgZGlyZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm46IHNxbGl0ZTMu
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
ZiB1c2FnZV9zdGF0dXMocm93OiBzcWxpdGUzLlJvdywgKiwgY29tcGFjdDogYm9vbCA9IEZhbHNl
KSAtPiBzdHI6CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRf
Ynl0ZXMiXQogICAgaWYgbm90IHJvd1siZW5hYmxlZCJdOgogICAgICAgIHJldHVybiBmIntyb3db
J3VzZXJuYW1lJ119IOW3suWBnOeUqCDlt7LnlKh7Zm10X2diKHVzZWQpfSIKICAgIHF1b3RhID0g
cm93WyJxdW90YV9ieXRlcyJdCiAgICBpZiBxdW90YSA9PSAwOgogICAgICAgIHJldHVybiBmInty
b3dbJ3VzZXJuYW1lJ119IOW3sueUqHtmbXRfZ2IodXNlZCl9IOWPr+eUqOS4jemZkOmHjyIKICAg
IHJlbWFpbmluZyA9IG1heChxdW90YSAtIHVzZWQsIDApCiAgICBwcmVmaXggPSAi4pqg77iP6LaF
6aKdICIgaWYgdXNlZCA+PSBxdW90YSBlbHNlICIiCiAgICBpZiBjb21wYWN0OgogICAgICAgIHJl
dHVybiBmIntwcmVmaXh9e3Jvd1sndXNlcm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Y+v
55Soe2ZtdF9nYihyZW1haW5pbmcpfSDpmZDpop17Zm10X2diKHF1b3RhKX0iCiAgICByZXR1cm4g
ZiJ7cHJlZml4fXtyb3dbJ3VzZXJuYW1lJ119IOW3sueUqHtmbXRfZ2IodXNlZCl9IOWJqeS9mXtm
bXRfZ2IocmVtYWluaW5nKX0g6ZmQ6aKde2ZtdF9nYihxdW90YSl9IgoKCmRlZiBhY3RpdmVfdXNl
cnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBsaXN0W3NxbGl0ZTMuUm93XToKICAgIHJl
dHVybiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgZW5hYmxlZD0xIE9S
REVSIEJZIGlkIikuZmV0Y2hhbGwoKQoKCmRlZiBhbGxfdXNlcnMoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uKSAtPiBsaXN0W3NxbGl0ZTMuUm93XToKICAgIHJldHVybiBjb25uLmV4ZWN1dGUoIlNF
TEVDVCAqIEZST00gdXNlcnMgT1JERVIgQlkgaWQiKS5mZXRjaGFsbCgpCgoKZGVmIGZpbmRfYmFz
ZV9oeTJfY29uZmlnKCkgLT4gdHVwbGVbUGF0aCwgZGljdF06CiAgICBwcmVmZXJyZWQgPSBDT05G
X0RJUiAvICIxMl9oeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIKICAgIGNhbmRpZGF0ZXMgPSBbcHJl
ZmVycmVkXSBpZiBwcmVmZXJyZWQuZXhpc3RzKCkgZWxzZSBbXQogICAgY2FuZGlkYXRlcy5leHRl
bmQoCiAgICAgICAgcCBmb3IgcCBpbiBzb3J0ZWQoQ09ORl9ESVIuZ2xvYigiKmh5c3RlcmlhMl9p
bmJvdW5kcy5qc29uIikpCiAgICAgICAgaWYgcCAhPSBwcmVmZXJyZWQgYW5kIG5vdCBwLm5hbWUu
c3RhcnRzd2l0aCgiMzBfc2J1c2VyXyIpCiAgICApCiAgICBmb3IgcGF0aCBpbiBjYW5kaWRhdGVz
OgogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMocGF0aC5yZWFkX3Rl
eHQoZW5jb2Rpbmc9InV0Zi04IikpCiAgICAgICAgICAgIGluYm91bmQgPSBkYXRhLmdldCgiaW5i
b3VuZHMiLCBbXSlbMF0KICAgICAgICAgICAgaWYgaW5ib3VuZC5nZXQoInR5cGUiKSA9PSAiaHlz
dGVyaWEyIjoKICAgICAgICAgICAgICAgIHJldHVybiBwYXRoLCBpbmJvdW5kCiAgICAgICAgZXhj
ZXB0IChPU0Vycm9yLCBqc29uLkpTT05EZWNvZGVFcnJvciwgSW5kZXhFcnJvciwgVHlwZUVycm9y
KToKICAgICAgICAgICAgY29udGludWUKICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5Yiw
5Z+656GAIEh5c3RlcmlhMiDlhaXnq5nphY3nva7vvIzor7flhYjnlKjkuLvohJrmnKzlronoo4Ug
SHlzdGVyaWEy44CCIikKCgpkZWYgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgLT4gdHVwbGVbUGF0
aCwgZGljdF0gfCBOb25lOgogICAgcHJlZmVycmVkID0gQ09ORl9ESVIgLyAiMTNfdHVpY19pbmJv
dW5kcy5qc29uIgogICAgY2FuZGlkYXRlcyA9IFtwcmVmZXJyZWRdIGlmIHByZWZlcnJlZC5leGlz
dHMoKSBlbHNlIFtdCiAgICBjYW5kaWRhdGVzLmV4dGVuZCgKICAgICAgICBwIGZvciBwIGluIHNv
cnRlZChDT05GX0RJUi5nbG9iKCIqdHVpY19pbmJvdW5kcy5qc29uIikpCiAgICAgICAgaWYgcCAh
PSBwcmVmZXJyZWQgYW5kIG5vdCBwLm5hbWUuc3RhcnRzd2l0aCgiMzFfc2J1c2VyXyIpCiAgICAp
CiAgICBmb3IgcGF0aCBpbiBjYW5kaWRhdGVzOgogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0
YSA9IGpzb24ubG9hZHMocGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikpCiAgICAgICAg
ICAgIGluYm91bmQgPSBkYXRhLmdldCgiaW5ib3VuZHMiLCBbXSlbMF0KICAgICAgICAgICAgaWYg
aW5ib3VuZC5nZXQoInR5cGUiKSA9PSAidHVpYyI6CiAgICAgICAgICAgICAgICByZXR1cm4gcGF0
aCwgaW5ib3VuZAogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwganNvbi5KU09ORGVjb2RlRXJyb3Is
IEluZGV4RXJyb3IsIFR5cGVFcnJvcik6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICByZXR1cm4g
Tm9uZQoKCmRlZiBiYXNlX3Byb3h5X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgogICAgcGF0aCA9IFNV
QlNDUklCRV9ESVIgLyAicHJveGllcyIKICAgIGlmIG5vdCBwYXRoLmV4aXN0cygpOgogICAgICAg
IHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5YiwIHN1YnNjcmliZS9wcm94aWVz77yM6K+35YWI
5ZCv55So6K6i6ZiF5bm255Sf5oiQ6IqC54K55L+h5oGv44CCIikKICAgIHJlc3VsdCA9IFsKICAg
ICAgICBsaW5lIGZvciBsaW5lIGluIHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpLnNw
bGl0bGluZXMoKQogICAgICAgIGlmICgidHlwZTogaHlzdGVyaWEyIiBpbiBsaW5lIG9yICJ0eXBl
OiB0dWljIiBpbiBsaW5lKQogICAgICAgIGFuZCBsaW5lLmxzdHJpcCgpLnN0YXJ0c3dpdGgoIi0i
KQogICAgXQogICAgaWYgbm90IGFueSgidHlwZTogaHlzdGVyaWEyIiBpbiBsaW5lIGZvciBsaW5l
IGluIHJlc3VsdCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLln7rnoYDorqLpmIXkuK3m
sqHmnIkgSHlzdGVyaWEyIOiKgueCueOAgiIpCiAgICBpZiBmaW5kX2Jhc2VfdHVpY19jb25maWco
KSBpcyBub3QgTm9uZSBhbmQgbm90IGFueSgidHlwZTogdHVpYyIgaW4gbGluZSBmb3IgbGluZSBp
biByZXN1bHQpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5bey5a6J6KOFIFRVSUPvvIzk
vYbln7rnoYDorqLpmIXkuK3msqHmnIkgVFVJQyDoioLngrnjgIIiKQoKICAgICMgQ2xhc2gg5Lya
6buY6K6k6YCJ5LitIHNlbGVjdCDnu4Tph4znmoTnrKzkuIDkuKroioLngrnjgILml6Dorrrlrono
o4Xml7bnvZHljaHlnLDlnYDnmoQKICAgICMg5Y6f5aeL6aG65bqP5aaC5L2V77yM6YO95oqK5Y+M
5Y2P6K6u55qEIElQdjYg6IqC54K55pS+5ZyoIElQdjQg6IqC54K55YmN6Z2i77yb5ZCM5LiACiAg
ICAjIOWcsOWdgOaXj+WGheS7jeS/neaMgSBIeXN0ZXJpYTIvVFVJQyDlkozlkITlnLDlnYDljp/m
nInnmoTnqLPlrprpobrluo/jgIIKICAgIGRlZiBpc19pcHY2X3Byb3h5KGxpbmU6IHN0cikgLT4g
Ym9vbDoKICAgICAgICBtYXRjaCA9IHJlLnNlYXJjaChyIig/Ol58LFxzKilzZXJ2ZXI6XHMqKFwi
W15cIl0qXCJ8J1teJ10qJ3xbXix9XHNdKykiLCBsaW5lKQogICAgICAgIGlmIG1hdGNoIGlzIE5v
bmU6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHNlcnZlciA9IG1hdGNoLmdyb3Vw
KDEpLnN0cmlwKCJcIidbXSIpCiAgICAgICAgcmV0dXJuICI6IiBpbiBzZXJ2ZXIKCiAgICByZXR1
cm4gKAogICAgICAgIFtsaW5lIGZvciBsaW5lIGluIHJlc3VsdCBpZiBpc19pcHY2X3Byb3h5KGxp
bmUpXQogICAgICAgICsgW2xpbmUgZm9yIGxpbmUgaW4gcmVzdWx0IGlmIG5vdCBpc19pcHY2X3By
b3h5KGxpbmUpXQogICAgKQoKCmRlZiBiYXNlX2h5Ml9wcm94eV9saW5lcygpIC0+IGxpc3Rbc3Ry
XToKICAgIHJldHVybiBbbGluZSBmb3IgbGluZSBpbiBiYXNlX3Byb3h5X2xpbmVzKCkgaWYgInR5
cGU6IGh5c3RlcmlhMiIgaW4gbGluZV0KCgpkZWYgc3Vic2NyaXB0aW9uX2Jhc2VfdXJsX3N0YXRl
X3BhdGgoKSAtPiBQYXRoOgogICAgIiIiUmV0dXJuIHRoZSByb290LW9ubHkgc3RhdGUgZmlsZSB3
cml0dGVuIGJ5IHRoZSBpbnN0YWxsZXIuCgogICAgU3RyaWN0IG11bHRpLXVzZXIgaW5zdGFsbGF0
aW9ucyBpbnRlbnRpb25hbGx5IGhhdmUgbm8gcHVibGljIHN1YnNjcmlwdGlvbgogICAgVVJMLCBz
byB0aGUgbWFuYWdlciBtdXN0IG5vdCB0cnkgdG8gcmVjb25zdHJ1Y3QgaXRzIG93biBhZGRyZXNz
IGZyb20gYW4KICAgIGV4dGVybmFsbHkgcmVhY2hhYmxlIHN1YnNjcmlwdGlvbiBwYXRoLgogICAg
IiIiCiAgICByZXR1cm4gVVNFUlNfRElSIC8gInN1YnNjcmlwdGlvbi1iYXNlLXVybCIKCgpkZWYg
c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkgLT4gc3RyOgogICAgc3RhdGVfcGF0aCA9IHN1YnNjcmlw
dGlvbl9iYXNlX3VybF9zdGF0ZV9wYXRoKCkKICAgIGlmIHN0YXRlX3BhdGguZXhpc3RzKCk6CiAg
ICAgICAgdmFsdWUgPSBzdGF0ZV9wYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiLCBlcnJv
cnM9InN0cmljdCIpLnN0cmlwKCkucnN0cmlwKCIvIikKICAgICAgICBpZiByZS5mdWxsbWF0Y2go
ciJodHRwcz86Ly8oPzpcW1teXS9cc10rXF18W0EtWmEtejAtOS4tXSspKD86OlswLTldezEsNX0p
PyIsIHZhbHVlKToKICAgICAgICAgICAgcmV0dXJuIHZhbHVlCiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKGYi6K6i6ZiF5pyN5Yqh5Zmo5Zyw5Z2A54q25oCB5paH5Lu25peg5pWI77yae3N0YXRl
X3BhdGh9IikKCiAgICAjIENvbXBhdGliaWxpdHkgd2l0aCBpbnN0YWxsYXRpb25zIGNyZWF0ZWQg
YmVmb3JlIHN0cmljdCBtdWx0aS11c2VyIG1vZGUuCiAgICBzb3VyY2VzID0gW1dPUktfRElSIC8g
Imxpc3QiLCBTVUJTQ1JJQkVfRElSIC8gImNsYXNoLWNhbXB1cy1mcmVlIiwgU1VCU0NSSUJFX0RJ
UiAvICJjbGFzaCJdCiAgICBwYXR0ZXJucyA9IFsKICAgICAgICByZS5jb21waWxlKHIiKGh0dHBz
PzovLyg/OlxbW15dXStcXXxbXi9cc10rPykoPzo6XGQrKT8pL1teL1xzXSsvY2xhc2gtY2FtcHVz
LWZyZWUiKSwKICAgICAgICByZS5jb21waWxlKHIidXJsOlxzKihodHRwcz86Ly8oPzpcW1teXV0r
XF18W14vXHNdKz8pKD86OlxkKyk/KS9bXi9cc10rL3Byb3hpZXMiKSwKICAgIF0KICAgIGZvciBw
YXRoIGluIHNvdXJjZXM6CiAgICAgICAgaWYgbm90IHBhdGguZXhpc3RzKCk6CiAgICAgICAgICAg
IGNvbnRpbnVlCiAgICAgICAgdGV4dCA9IEFOU0lfUkUuc3ViKCIiLCBwYXRoLnJlYWRfdGV4dChl
bmNvZGluZz0idXRmLTgiLCBlcnJvcnM9Imlnbm9yZSIpKQogICAgICAgIGZvciBwYXR0ZXJuIGlu
IHBhdHRlcm5zOgogICAgICAgICAgICBtYXRjaCA9IHBhdHRlcm4uc2VhcmNoKHRleHQpCiAgICAg
ICAgICAgIGlmIG1hdGNoOgogICAgICAgICAgICAgICAgcmV0dXJuIG1hdGNoLmdyb3VwKDEpLnJz
dHJpcCgiLyIpCiAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuaXoOazleS7jueOsOacieiuoumYheaW
h+S7tuehruWumuiuoumYheacjeWKoeWZqOWcsOWdgOOAguivt+WFiOi/kOihjOS4u+iEmuacrOaf
peeci+iKgueCueS/oeaBr+OAgiIpCgoKZGVmIGF0b21pY193cml0ZShwYXRoOiBQYXRoLCBjb250
ZW50OiBzdHIsIG1vZGU6IGludCA9IDBvNjAwKSAtPiBOb25lOgogICAgcGF0aC5wYXJlbnQubWtk
aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgdGVtcCA9IHBhdGgud2l0aF9uYW1l
KGYiLntwYXRoLm5hbWV9Lntvcy5nZXRwaWQoKX0udG1wIikKICAgIHRlbXAud3JpdGVfdGV4dChj
b250ZW50LCBlbmNvZGluZz0idXRmLTgiKQogICAgb3MuY2htb2QodGVtcCwgbW9kZSkKICAgIG9z
LnJlcGxhY2UodGVtcCwgcGF0aCkKCgpkZWYgeWFtbF9xdW90ZSh2YWx1ZTogc3RyKSAtPiBzdHI6
CiAgICByZXR1cm4ganNvbi5kdW1wcyh2YWx1ZSwgZW5zdXJlX2FzY2lpPUZhbHNlKQoKCmRlZiB0
dWljX3V1aWQocm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgIiIiRGVyaXZlIGEgc3RhYmxl
IG5vbi1zZWNyZXQgVFVJQyBVVUlEIGZyb20gdGhlIHJvdGF0YWJsZSB1c2VyIHBhc3N3b3JkLiIi
IgogICAgcmV0dXJuIHN0cih1dWlkLnV1aWQ1KHV1aWQuTkFNRVNQQUNFX1VSTCwgZiJzYi11c2Vy
LXR1aWM6e3Jvd1sncGFzc3dvcmQnXX0iKSkKCgpkZWYgY3VzdG9taXplX3Byb3h5X2xpbmUobGlu
ZTogc3RyLCByb3c6IHNxbGl0ZTMuUm93LCBuYW1lOiBzdHIpIC0+IHN0cjoKICAgIHVwZGF0ZWQg
PSByZS5zdWIociduYW1lOlxzKiJbXiJdKiInLCBmIm5hbWU6IHt5YW1sX3F1b3RlKG5hbWUpfSIs
IGxpbmUsIGNvdW50PTEpCiAgICBpZiAidHlwZTogdHVpYyIgaW4gbGluZToKICAgICAgICBpZiBu
b3Qgcm93WyJ0dWljX3BvcnQiXToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi55So
5oi3IHtyb3dbJ3VzZXJuYW1lJ119IOWwmuacquWIhumFjSBUVUlDIOerr+WPo+OAgiIpCiAgICAg
ICAgdXBkYXRlZCA9IHJlLnN1YihyInBvcnQ6XHMqWzAtOV0rIiwgZiJwb3J0OiB7cm93Wyd0dWlj
X3BvcnQnXX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJ1
dWlkOlxzKlteLH1dKyIsIGYidXVpZDoge3lhbWxfcXVvdGUodHVpY191dWlkKHJvdykpfSIsIHVw
ZGF0ZWQsIGNvdW50PTEpCiAgICBlbHNlOgogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJwb3J0
OlxzKlswLTldKyIsIGYicG9ydDoge3Jvd1sncG9ydCddfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAg
ICB1cGRhdGVkID0gcmUuc3ViKHIicGFzc3dvcmQ6XHMqW14sfV0rIiwgZiJwYXNzd29yZDoge3lh
bWxfcXVvdGUocm93WydwYXNzd29yZCddKX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgdXBkYXRl
ZCA9IHJlLnN1YihyIiw/XHMqcG9ydHM6XHMqW14sXSssXHMqaG9wLWludGVydmFsOlxzKlteLF0r
IiwgIiIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLFxzKnJlYWxt
LW9wdHM6XHMqXHsuKlx9KD89XH0pIiwgIiIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICByZXR1cm4g
dXBkYXRlZAoKCmRlZiB1c2VyX3Byb3h5X2xpbmVzKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25l
OiBsaXN0W3NxbGl0ZTMuUm93XSkgLT4gbGlzdFtzdHJdOgogICAgYmFzZV9saW5lcyA9IGJhc2Vf
cHJveHlfbGluZXMoKQogICAgcmVzdWx0ID0gW10KICAgIGZvciBpbmRleCwgbGluZSBpbiBlbnVt
ZXJhdGUoYmFzZV9saW5lcywgMSk6CiAgICAgICAgbWF0Y2ggPSByZS5zZWFyY2gociduYW1lOlxz
KiIoW14iXSopIicsIGxpbmUpCiAgICAgICAgcHJvdG9jb2wgPSAiVFVJQyIgaWYgInR5cGU6IHR1
aWMiIGluIGxpbmUgZWxzZSAiSHlzdGVyaWEyIgogICAgICAgIG9yaWdpbmFsX25hbWUgPSBtYXRj
aC5ncm91cCgxKSBpZiBtYXRjaCBlbHNlIGYie3Byb3RvY29sfSAje2luZGV4fSIKICAgICAgICAj
IOecn+WunuiKgueCueWPquS/neeVmeato+W4uOWQjeensOOAgua1gemHj+S/oeaBr+WNleeLrOaU
vuWFpeS4gOS4quS4jeWPguS4jua1i+mAn+aIluWIhua1geeahOS7o+eQhue7hOOAggogICAgICAg
IHJlc3VsdC5hcHBlbmQoY3VzdG9taXplX3Byb3h5X2xpbmUobGluZSwgcm93LCBvcmlnaW5hbF9u
YW1lKSkKICAgIHJldHVybiByZXN1bHQKCgpkZWYgdXNhZ2VfcHJveHlfbmFtZShyb3c6IHNxbGl0
ZTMuUm93LCBzZXJ2ZXJfcXVvdGE6IGludCwgc2VydmVyX3JlbWFpbmluZzogaW50KSAtPiBzdHI6
CiAgICAiIiJSZXR1cm4gb25lIGRpc3BsYXktb25seSBwcm94eSBuYW1lIGZvciBvbmUgdmlzaWJs
ZSB1c2VyJ3MgdXNhZ2UuIiIiCiAgICByb2xlID0gIueuoeeQhuWRmCIgaWYgcm93WyJpc19hZG1p
biJdIGVsc2UgIueUqOaItyIKICAgIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwOgogICAgICAg
IHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAg
ICAgc3RhdGUgPSAi5bey5YGc55SoICIgaWYgbm90IHJvd1siZW5hYmxlZCJdIGVsc2UgIiIKICAg
ICAgICByZXR1cm4gKAogICAgICAgICAgICBmIvCfk4oge3JvbGV9IHtyb3dbJ3VzZXJuYW1lJ119
IHtzdGF0ZX3lt7LnlKh7Zm10X3RyYWZmaWModXNlZCl9ICIKICAgICAgICAgICAgZiLlhbHkuqvl
j6/nlKh7Zm10X3RyYWZmaWMoc2VydmVyX3JlbWFpbmluZyl9IOaciOS4iumZkHtmbXRfdHJhZmZp
YyhzZXJ2ZXJfcXVvdGEpfSIKICAgICAgICApCiAgICByZXR1cm4gZiLwn5OKIHtyb2xlfSB7dXNh
Z2Vfc3RhdHVzKHJvdywgY29tcGFjdD1UcnVlKX0iCgoKZGVmIHN1YnNjcmlwdGlvbl9zdW1tYXJ5
X3Byb3h5X25hbWUoCiAgICByb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUz
LlJvd10sIHNlcnZlcl9xdW90YTogaW50CikgLT4gc3RyOgogICAgdXNhZ2UgPSBzdWJzY3JpcHRp
b25fdXNhZ2Uocm93LCBldmVyeW9uZSwgc2VydmVyX3F1b3RhKQogICAgaWYgdXNhZ2VbInVzZXNf
c2VydmVyX3F1b3RhIl06CiAgICAgICAgcmV0dXJuICgKICAgICAgICAgICAgZiLwn5OKIOaciOa1
gemHj+aAu+iuoSDlt7LnlKh7Zm10X3RyYWZmaWModXNhZ2VbJ3VzZWRfYnl0ZXMnXSl9ICIKICAg
ICAgICAgICAgZiLlj6/nlKh7Zm10X3RyYWZmaWModXNhZ2VbJ3JlbWFpbmluZ19ieXRlcyddKX0g
5LiK6ZmQe2ZtdF90cmFmZmljKHVzYWdlWyd0b3RhbF9ieXRlcyddKX0iCiAgICAgICAgKQogICAg
cmV0dXJuIHVzYWdlX3Byb3h5X25hbWUocm93LCBzZXJ2ZXJfcXVvdGEsIG1heChzZXJ2ZXJfcXVv
dGEgLSB1c2FnZVsidXNlZF9ieXRlcyJdLCAwKSkKCgpkZWYgYWRkX3VzYWdlX3Byb3h5X2dyb3Vw
KAogICAgY29uZmlnOiBzdHIsIHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0
ZTMuUm93XSwgc2VydmVyX3F1b3RhOiBpbnQKKSAtPiBzdHI6CiAgICAiIiJJbnNlcnQgb25lIGZp
eGVkIHVzYWdlIGdyb3VwIGJhY2tlZCBvbmx5IGJ5IGxvY2FsIGRpcmVjdCBkaXNwbGF5IGl0ZW1z
LiIiIgogICAgdXNhZ2UgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwgc2VydmVy
X3F1b3RhKQogICAgaWYgdXNhZ2VbInVzZXNfc2VydmVyX3F1b3RhIl06CiAgICAgICAgbmFtZXMg
PSBbc3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJveHlfbmFtZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJf
cXVvdGEpXQogICAgICAgIG5hbWVzLmV4dGVuZCgKICAgICAgICAgICAgdXNhZ2VfcHJveHlfbmFt
ZShpdGVtLCBzZXJ2ZXJfcXVvdGEsIHVzYWdlWyJyZW1haW5pbmdfYnl0ZXMiXSkKICAgICAgICAg
ICAgZm9yIGl0ZW0gaW4gZXZlcnlvbmUKICAgICAgICApCiAgICBlbHNlOgogICAgICAgIG5hbWVz
ID0gW3N1YnNjcmlwdGlvbl9zdW1tYXJ5X3Byb3h5X25hbWUocm93LCBldmVyeW9uZSwgc2VydmVy
X3F1b3RhKV0KICAgIGRpc3BsYXlfcHJveGllcyA9ICIiLmpvaW4oCiAgICAgICAgZiIgIC0gbmFt
ZToge3lhbWxfcXVvdGUobmFtZSl9XG4iCiAgICAgICAgIiAgICB0eXBlOiBkaXJlY3RcbiIKICAg
ICAgICAiICAgIHVkcDogdHJ1ZVxuIgogICAgICAgIGZvciBuYW1lIGluIG5hbWVzCiAgICApCiAg
ICBncm91cCA9ICgKICAgICAgICBmIiAgLSBuYW1lOiB7eWFtbF9xdW90ZSgn8J+TiiDmlbTkvZPm
tYHph4/mo4DmtYsnKX1cbiIKICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICIg
ICAgcHJveGllczpcbiIKICAgICAgICArICIiLmpvaW4oZiIgICAgICAtIHt5YW1sX3F1b3RlKG5h
bWUpfVxuIiBmb3IgbmFtZSBpbiBuYW1lcykKICAgICkKICAgIHVwZGF0ZWQsIHByb3hpZXNfY291
bnQgPSByZS5zdWJuKAogICAgICAgIHIiKD9tKV5wcm94aWVzOlsgXHRdKiQiLCBmInByb3hpZXM6
XG57ZGlzcGxheV9wcm94aWVzfSIsIGNvbmZpZywgY291bnQ9MQogICAgKQogICAgaWYgcHJveGll
c19jb3VudCAhPSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5p2/57y6
5bCRIHByb3hpZXPvvIzml6Dms5XliqDlhaXmtYHph4/kv6Hmga/lsZXnpLrpobnjgIIiKQogICAg
dXBkYXRlZCwgZ3JvdXBzX2NvdW50ID0gcmUuc3VibigKICAgICAgICByIig/bSlecHJveHktZ3Jv
dXBzOlsgXHRdKiQiLCBmInByb3h5LWdyb3Vwczpcbntncm91cH0iLCB1cGRhdGVkLCBjb3VudD0x
CiAgICApCiAgICBpZiBncm91cHNfY291bnQgIT0gMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoIuiuoumYheaooeadv+e8uuWwkSBwcm94eS1ncm91cHPvvIzml6Dms5XliqDlhaXmtYHph4/k
v6Hmga/ku6PnkIbnu4TjgIIiKQogICAgcmV0dXJuIHVwZGF0ZWQKCgpkZWYgYXBwbHlfY2FtcHVz
X21vZGUoY29uZmlnOiBzdHIpIC0+IHN0cjoKICAgICIiIklkZW1wb3RlbnRseSBpbmplY3QgUVEv
V2VDaGF0IHNwbGl0IGdyb3VwIGFuZCB0b3AgcHJvY2VzcyBydWxlcyBmb3IgY2FtcHVzIG1vZGUu
IiIiCiAgICBpZiBub3QgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqbmFtZTpccypbJ1wiXT/wn5Ks
IFFRL+W+ruS/oeWIhua1gVsnXCJdP1xzKiQiLCBjb25maWcpOgogICAgICAgIHFxX2dyb3VwID0g
KAogICAgICAgICAgICAiICAtIG5hbWU6IPCfkqwgUVEv5b6u5L+h5YiG5rWBXG4iCiAgICAgICAg
ICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgICAgICIgICAgcHJveGllczogWyfwn4aT
IOWFjea1geiKgueCuScsIERJUkVDVF1cbiIKICAgICAgICApCiAgICAgICAgY29uZmlnLCBfID0g
cmUuc3VibigKICAgICAgICAgICAgciIoP20pXnByb3h5LWdyb3VwczpbIFx0XSokIiwKICAgICAg
ICAgICAgZiJwcm94eS1ncm91cHM6XG57cXFfZ3JvdXAucnN0cmlwKCl9IiwKICAgICAgICAgICAg
Y29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHByZXBlbmRfcnVsZXM6
IGxpc3Rbc3RyXSA9IFtdCiAgICBpZiAiUFJPQ0VTUy1OQU1FLFFRLmV4ZSzwn5KsIFFRL+W+ruS/
oeWIhua1gSIgbm90IGluIGNvbmZpZzoKICAgICAgICBwcmVwZW5kX3J1bGVzLmFwcGVuZCgiICAt
IFBST0NFU1MtTkFNRSxRUS5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYEiKQogICAgaWYgIlBST0NF
U1MtTkFNRSxXZWl4aW4uZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIiBub3QgaW4gY29uZmlnOgog
ICAgICAgIHByZXBlbmRfcnVsZXMuYXBwZW5kKCIgIC0gUFJPQ0VTUy1OQU1FLFdlaXhpbi5leGUs
8J+SrCBRUS/lvq7kv6HliIbmtYEiKQogICAgaWYgcHJlcGVuZF9ydWxlczoKICAgICAgICBibG9j
ayA9ICJcbiIuam9pbihwcmVwZW5kX3J1bGVzKQogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4o
CiAgICAgICAgICAgIHIiKD9tKV5ydWxlczpbIFx0XSokIiwKICAgICAgICAgICAgZiJydWxlczpc
bntibG9ja30iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAg
ICAgKQogICAgcmV0dXJuIGNvbmZpZwoKCmRlZiBhcHBseV9ub3JtYWxfbW9kZShjb25maWc6IHN0
cikgLT4gc3RyOgogICAgIiIiUmVuZGVyIGR5bmFtaWMgbm9ybWFsIHNwbGl0LXJvdXRpbmcgY29u
ZmlnIGZyb20gdGhlIGJhc2UgdGVtcGxhdGUuIiIiCiAgICAjIEFsbG93IGF1dG8tc2VsZWN0IGdy
b3VwIHRvIHRlc3QgYm90aCBJUHY0IGFuZCBJUHY2IG5vZGVzLgogICAgY29uZmlnID0gcmUuc3Vi
KAogICAgICAgIHIiKD9tKSheXHMqLVxzKm5hbWU6XHMqWydcIl0/4pm777iPIOiHquWKqOmAieaL
qVsnXCJdPyg/OlxuKD8hXHMqLVxzKm5hbWU6KS4qKSo/XG5ccyp1c2U6XHMqKVxbJ+S7hUlQdjbo
ioLngrknXF0iLAogICAgICAgIHIiXDFbJ+aJgOacieiKgueCuSddIiwKICAgICAgICBjb25maWcs
CiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIG5vcm1hbF9ydWxlczogbGlzdFtzdHJdID0gW10K
ICAgIGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1kaXJlY3Qtd2hpdGVsaXN0OlxzKiQiLCBjb25m
aWcpOgogICAgICAgIG5vcm1hbF9ydWxlcy5hcHBlbmQoIiAgLSBSVUxFLVNFVCxkaXJlY3Qtd2hp
dGVsaXN0LERJUkVDVCIpCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzezJ9cmVqZWN0OlxzKiQi
LCBjb25maWcpOgogICAgICAgIHJlamVjdF90YXJnZXQgPSAoCiAgICAgICAgICAgICLwn5uRIOWF
qOeQg+aLpuaIqiIKICAgICAgICAgICAgaWYgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqbmFtZTpc
cypbJ1wiXT/wn5uRIOWFqOeQg+aLpuaIqlsnXCJdP1xzKiQiLCBjb25maWcpCiAgICAgICAgICAg
IGVsc2UgIlJFSkVDVCIKICAgICAgICApCiAgICAgICAgbm9ybWFsX3J1bGVzLmFwcGVuZChmIiAg
LSBSVUxFLVNFVCxyZWplY3Qse3JlamVjdF90YXJnZXR9IikKICAgIG5vcm1hbF9ydWxlcy5leHRl
bmQoWwogICAgICAgICIgIC0gSVAtQ0lEUiwxNzIuMTYuMC4wLzEyLERJUkVDVCxuby1yZXNvbHZl
IiwKICAgICAgICAiICAtIElQLUNJRFIsMTAwLjY0LjAuMC8xMCxESVJFQ1Qsbm8tcmVzb2x2ZSIs
CiAgICAgICAgIiAgLSBJUC1DSURSLDE5Mi4xNjguMC4wLzE2LERJUkVDVCxuby1yZXNvbHZlIiwK
ICAgICAgICAiICAtIElQLUNJRFIsMTAuMC4wLjAvOCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAg
ICAgIiAgLSBJUC1DSURSLDEyNy4wLjAuMC84LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAi
ICAtIElQLUNJRFIsMTY5LjI1NC4wLjAvMTYsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIg
IC0gSVAtQ0lEUiwyMjQuMC4wLjAvNCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBH
RU9TSVRFLGNuLERJUkVDVCIsCiAgICAgICAgIiAgLSBHRU9JUCxDTixESVJFQ1QiLAogICAgXSkK
ICAgIGlmIHJlLnNlYXJjaChyIig/bSleXHMqLVxzKm5hbWU6XHMqWydcIl0/8J+GkyDlhY3mtYHo
ioLngrlbJ1wiXT9ccyokIiwgY29uZmlnKToKICAgICAgICBtYXRjaF90YXJnZXQgPSAi8J+GkyDl
hY3mtYHoioLngrkiCiAgICBlbHNlOgogICAgICAgIGV4aXN0aW5nX21hdGNoID0gcmUuc2VhcmNo
KHIiKD9tKV5ccyotXHMqTUFUQ0gsKFteXHMjXSspIiwgY29uZmlnKQogICAgICAgIG1hdGNoX3Rh
cmdldCA9IGV4aXN0aW5nX21hdGNoLmdyb3VwKDEpIGlmIGV4aXN0aW5nX21hdGNoIGVsc2UgIvCf
hpMg5YWN5rWB6IqC54K5IgogICAgbm9ybWFsX3J1bGVzLmFwcGVuZChmIiAgLSBNQVRDSCx7bWF0
Y2hfdGFyZ2V0fSIpCiAgICBydWxlc19ibG9jayA9ICJydWxlczpcbiIgKyAiXG4iLmpvaW4obm9y
bWFsX3J1bGVzKSArICJcbiIKICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4ociIoP21zKV5ydWxlczpb
IFx0XSooPzpcbi4qKT8kIiwgcnVsZXNfYmxvY2ssIGNvbmZpZywgY291bnQ9MSkKICAgIHJldHVy
biBjb25maWcKCgpkZWYgaW5saW5lX2RpcmVjdF9ydWxlcyhjb25maWc6IHN0ciwgZG9tYWluczog
bGlzdFtzdHJdKSAtPiBzdHI6CiAgICAiIiJTdHJpcCBhbnkgbGVnYWN5IGN1c3RvbS1kaXJlY3Qg
cHJvdmlkZXIvcnVsZSBhbmQgaW5saW5lIERPTUFJTi1TVUZGSVggZGlyZWN0IHJ1bGVzLiIiIgog
ICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfWN1c3RvbS1kaXJlY3Q6
WyBcdF0qXG4oPzpbIFx0XXs0LH0uKlxuKSoiLAogICAgICAgICIiLAogICAgICAgIGNvbmZpZywK
ICAgICkKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBcdF0qLVsgXHRdKlJV
TEUtU0VULGN1c3RvbS1kaXJlY3QsRElSRUNUWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAg
ICBjb25maWcsCiAgICApCiAgICB0b19pbnNlcnQgPSBbCiAgICAgICAgZiIgIC0gRE9NQUlOLVNV
RkZJWCx7ZG9tfSxESVJFQ1QiCiAgICAgICAgZm9yIGRvbSBpbiBkb21haW5zCiAgICAgICAgaWYg
ZiJET01BSU4tU1VGRklYLHtkb219LERJUkVDVCIgbm90IGluIGNvbmZpZwogICAgXQogICAgaWYg
bm90IHRvX2luc2VydDoKICAgICAgICByZXR1cm4gY29uZmlnCiAgICBibG9jayA9ICJcbiIuam9p
bih0b19pbnNlcnQpCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzKi1ccypSVUxFLVNFVCxkaXJl
Y3Qtd2hpdGVsaXN0LERJUkVDVFxzKiQiLCBjb25maWcpOgogICAgICAgIGNvbmZpZyA9IHJlLnN1
YigKICAgICAgICAgICAgciIoP20pXihccyotXHMqUlVMRS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxE
SVJFQ1RbIFx0XSopJCIsCiAgICAgICAgICAgIGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAo
MSl9XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAog
ICAgICAgICkKICAgIGVsaWYgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqUFJPQ0VTUy1OQU1FLFdl
aXhpblwuZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBXHMqJCIsIGNvbmZpZyk6CiAgICAgICAgY29u
ZmlnID0gcmUuc3ViKAogICAgICAgICAgICByIig/bSleKFxzKi1ccypQUk9DRVNTLU5BTUUsV2Vp
eGluXC5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYFbIFx0XSopJCIsCiAgICAgICAgICAgIGxhbWJk
YSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmln
LAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIGVsc2U6CiAgICAgICAgY29uZmln
LCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIoP20pXnJ1bGVzOlsgXHRdKiQiLAogICAgICAg
ICAgICBsYW1iZGEgX21hdGNoOiBmInJ1bGVzOlxue2Jsb2NrfSIsCiAgICAgICAgICAgIGNvbmZp
ZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICByZXR1cm4gY29uZmlnCgoKZGVm
IHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gTm9uZToK
ICAgIHRlbXBsYXRlX3BhdGggPSBTVUJTQ1JJQkVfRElSIC8gImNsYXNoLWNhbXB1cy1mcmVlIgog
ICAgaWYgbm90IHRlbXBsYXRlX3BhdGguZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKCLmnKrmib7liLAgY2xhc2gtY2FtcHVzLWZyZWUg5qih5p2/77yM6K+35YWI5ZCv55So6K6i
6ZiF44CCIikKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICB0ZW1wbGF0ZSA9IHRlbXBs
YXRlX3BhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpCiAgICBiYXNlX3VybCA9IHN1YnNj
cmlwdGlvbl9iYXNlX3VybCgpCiAgICBldmVyeW9uZSA9IGFsbF91c2Vycyhjb25uKQogICAgbW9u
dGhseV9xdW90YSA9IHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm4pCiAgICBkaXJlY3RfcnVsZXNf
Y2ZnID0gbG9hZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4pCiAgICBVU0VSU19ESVIubWtkaXIo
cGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoVVNFUlNfRElSLCAwbzcw
MCkKICAgIHZhbGlkX3Rva2VucyA9IHtyb3dbInRva2VuIl0gZm9yIHJvdyBpbiBldmVyeW9uZX0K
CiAgICBmb3IgZW50cnkgaW4gVVNFUlNfRElSLml0ZXJkaXIoKToKICAgICAgICBpZiBlbnRyeS5p
c19kaXIoKSBhbmQgVE9LRU5fUkUuZnVsbG1hdGNoKGVudHJ5Lm5hbWUpIGFuZCBlbnRyeS5uYW1l
IG5vdCBpbiB2YWxpZF90b2tlbnM6CiAgICAgICAgICAgIHNodXRpbC5ybXRyZWUoZW50cnkpCgog
ICAgZm9yIHJvdyBpbiBldmVyeW9uZToKICAgICAgICB1c2VyX2RpciA9IFVTRVJTX0RJUiAvIHJv
d1sidG9rZW4iXQogICAgICAgIHVzZXJfZGlyLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9
VHJ1ZSkKICAgICAgICBvcy5jaG1vZCh1c2VyX2RpciwgMG83MDApCiAgICAgICAgcHJvdmlkZXJf
dXJsID0gZiJ7YmFzZV91cmx9L3VzZXIve3Jvd1sndG9rZW4nXX0vcHJveGllcyIKICAgICAgICBj
b25maWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMqdXJsOlxzKilcUysvcHJveGll
c1xzKiQiLAogICAgICAgICAgICBsYW1iZGEgbWF0Y2g6IGYie21hdGNoLmdyb3VwKDEpfXtwcm92
aWRlcl91cmx9IiwKICAgICAgICAgICAgdGVtcGxhdGUsCiAgICAgICAgKQogICAgICAgIGNvbmZp
ZyA9IHJlLnN1YihyIig/bSleKFxzKmludGVydmFsOilccyozNjAwXHMqJCIsIHIiXDEgMzAwIiwg
Y29uZmlnKQogICAgICAgIHN1Yl9tb2RlID0gcm93WyJzdWJfbW9kZSJdIGlmICJzdWJfbW9kZSIg
aW4gcm93LmtleXMoKSBlbHNlICJjYW1wdXMiCiAgICAgICAgaWYgc3ViX21vZGUgPT0gIm5vcm1h
bCI6CiAgICAgICAgICAgIGNvbmZpZyA9IGFwcGx5X25vcm1hbF9tb2RlKGNvbmZpZykKICAgICAg
ICBlbHNlOgogICAgICAgICAgICBjb25maWcgPSBhcHBseV9jYW1wdXNfbW9kZShjb25maWcpCiAg
ICAgICAgZGlyZWN0X2RvbWFpbnMgPSB1c2VyX2VmZmVjdGl2ZV9kaXJlY3RfZG9tYWlucyhjb25u
LCByb3csIGRpcmVjdF9ydWxlc19jZmcpCiAgICAgICAgY29uZmlnID0gaW5saW5lX2RpcmVjdF9y
dWxlcyhjb25maWcsIGRpcmVjdF9kb21haW5zKQogICAgICAgIGNvbmZpZyA9IGFkZF91c2FnZV9w
cm94eV9ncm91cChjb25maWcsIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEpCiAgICAgICAg
cHJveGllcyA9ICJwcm94aWVzOlxuIiArICJcbiIuam9pbih1c2VyX3Byb3h5X2xpbmVzKHJvdywg
ZXZlcnlvbmUpKSArICJcbiIKICAgICAgICBhdG9taWNfd3JpdGUodXNlcl9kaXIgLyAiY2xhc2gt
Y2FtcHVzLWZyZWUiLCBjb25maWcpCiAgICAgICAgYXRvbWljX3dyaXRlKHVzZXJfZGlyIC8gInBy
b3hpZXMiLCBwcm94aWVzKQoKCmRlZiByZW5kZXJfaW5ib3VuZHMoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uKSAtPiBOb25lOgogICAgXywgYmFzZSA9IGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAg
IHR1aWNfYmFzZV9yZXN1bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25maWcoKQogICAgdHVpY19iYXNl
ID0gdHVpY19iYXNlX3Jlc3VsdFsxXSBpZiB0dWljX2Jhc2VfcmVzdWx0IGlzIG5vdCBOb25lIGVs
c2UgTm9uZQogICAgZXhwZWN0ZWQ6IHNldFtQYXRoXSA9IHNldCgpCiAgICBmb3Igcm93IGluIGFj
dGl2ZV91c2Vycyhjb25uKToKICAgICAgICBpbmJvdW5kID0gY29weS5kZWVwY29weShiYXNlKQog
ICAgICAgIGluYm91bmRbInRhZyJdID0gZiJzYi11c2VyLXtyb3dbJ2lkJ119LXtyb3dbJ3VzZXJu
YW1lJ119IgogICAgICAgICMgVGhlIGJhc2UgaW5ib3VuZCBpcyBrZXB0IG9uIGxvb3BiYWNrIGFz
IGFuIGludGVybmFsIHRlbXBsYXRlIGluCiAgICAgICAgIyBzdHJpY3QgbW9kZS4gIE1hbmFnZWQg
dXNlcnMgbXVzdCBleHBsaWNpdGx5IGxpc3RlbiBvbiB0aGUgcHVibGljCiAgICAgICAgIyBkdWFs
LXN0YWNrIGFkZHJlc3M7IG9taXR0aW5nIGBsaXN0ZW5gIG1ha2VzIHNpbmctYm94IHVzZSBsb29w
YmFjay4KICAgICAgICBpbmJvdW5kWyJsaXN0ZW4iXSA9ICI6OiIKICAgICAgICBpbmJvdW5kWyJs
aXN0ZW5fcG9ydCJdID0gcm93WyJwb3J0Il0KICAgICAgICBpbmJvdW5kWyJ1c2VycyJdID0gW3si
bmFtZSI6IHJvd1sidXNlcm5hbWUiXSwgInBhc3N3b3JkIjogcm93WyJwYXNzd29yZCJdfV0KICAg
ICAgICBpbmJvdW5kLnBvcCgicmVhbG0iLCBOb25lKQogICAgICAgIHRhcmdldCA9IENPTkZfRElS
IC8gZiIzMF9zYnVzZXJfe3Jvd1snaWQnXX1faHlzdGVyaWEyX2luYm91bmRzLmpzb24iCiAgICAg
ICAgZXhwZWN0ZWQuYWRkKHRhcmdldCkKICAgICAgICBhdG9taWNfd3JpdGUodGFyZ2V0LCBqc29u
LmR1bXBzKHsiaW5ib3VuZHMiOiBbaW5ib3VuZF19LCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVu
dD0yKSArICJcbiIpCiAgICAgICAgaWYgdHVpY19iYXNlIGlzIG5vdCBOb25lOgogICAgICAgICAg
ICB0dWljX2luYm91bmQgPSBjb3B5LmRlZXBjb3B5KHR1aWNfYmFzZSkKICAgICAgICAgICAgdHVp
Y19pbmJvdW5kWyJ0YWciXSA9IGYic2ItdXNlci10dWljLXtyb3dbJ2lkJ119LXtyb3dbJ3VzZXJu
YW1lJ119IgogICAgICAgICAgICB0dWljX2luYm91bmRbImxpc3RlbiJdID0gIjo6IgogICAgICAg
ICAgICB0dWljX2luYm91bmRbImxpc3Rlbl9wb3J0Il0gPSByb3dbInR1aWNfcG9ydCJdCiAgICAg
ICAgICAgIHR1aWNfaW5ib3VuZFsidXNlcnMiXSA9IFt7CiAgICAgICAgICAgICAgICAibmFtZSI6
IHJvd1sidXNlcm5hbWUiXSwKICAgICAgICAgICAgICAgICJ1dWlkIjogdHVpY191dWlkKHJvdyks
CiAgICAgICAgICAgICAgICAicGFzc3dvcmQiOiByb3dbInBhc3N3b3JkIl0sCiAgICAgICAgICAg
IH1dCiAgICAgICAgICAgIHR1aWNfdGFyZ2V0ID0gQ09ORl9ESVIgLyBmIjMxX3NidXNlcl97cm93
WydpZCddfV90dWljX2luYm91bmRzLmpzb24iCiAgICAgICAgICAgIGV4cGVjdGVkLmFkZCh0dWlj
X3RhcmdldCkKICAgICAgICAgICAgYXRvbWljX3dyaXRlKAogICAgICAgICAgICAgICAgdHVpY190
YXJnZXQsCiAgICAgICAgICAgICAgICBqc29uLmR1bXBzKHsiaW5ib3VuZHMiOiBbdHVpY19pbmJv
dW5kXX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIiwKICAgICAgICAgICAg
KQogICAgZm9yIHBhdHRlcm4gaW4gTUFOQUdFRF9DT05GX0dMT0JTOgogICAgICAgIGZvciBwYXRo
IGluIENPTkZfRElSLmdsb2IocGF0dGVybik6CiAgICAgICAgICAgIGlmIHBhdGggbm90IGluIGV4
cGVjdGVkOgogICAgICAgICAgICAgICAgcGF0aC51bmxpbmsobWlzc2luZ19vaz1UcnVlKQoKCmRl
ZiBsb2NrX2Jhc2VfaW5ib3VuZChwcm90b2NvbDogc3RyKSAtPiBOb25lOgogICAgIiIiTWFrZSBh
biBvcmlnaW5hbCBwcm90b2NvbCBpbmJvdW5kIGFuIGludGVybmFsLW9ubHkgdGVtcGxhdGUuCgog
ICAgVGhpcyBpbnZhbGlkYXRlcyBjYWNoZWQgbGVnYWN5IHB1YmxpYyBub2RlczogdXNlci1zcGVj
aWZpYyBpbmJvdW5kcyBhcmUKICAgIHRoZSBvbmx5IG1hbmFnZWQgcHJvdG9jb2wgZW5kcG9pbnRz
IHJlYWNoYWJsZSBmcm9tIHRoZSBJbnRlcm5ldC4KICAgICIiIgogICAgaWYgcHJvdG9jb2wgPT0g
Imh5c3RlcmlhMiI6CiAgICAgICAgcGF0aCwgaW5ib3VuZCA9IGZpbmRfYmFzZV9oeTJfY29uZmln
KCkKICAgIGVsc2U6CiAgICAgICAgcmVzdWx0ID0gZmluZF9iYXNlX3R1aWNfY29uZmlnKCkKICAg
ICAgICBpZiByZXN1bHQgaXMgTm9uZToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgcGF0aCwg
aW5ib3VuZCA9IHJlc3VsdAogICAgaWYgaW5ib3VuZC5nZXQoImxpc3RlbiIpID09ICIxMjcuMC4w
LjEiOgogICAgICAgIHJldHVybgogICAgZGF0YSA9IGpzb24ubG9hZHMocGF0aC5yZWFkX3RleHQo
ZW5jb2Rpbmc9InV0Zi04IikpCiAgICBmb3IgY2FuZGlkYXRlIGluIGRhdGEuZ2V0KCJpbmJvdW5k
cyIsIFtdKToKICAgICAgICBpZiBjYW5kaWRhdGUuZ2V0KCJ0eXBlIikgPT0gcHJvdG9jb2wgYW5k
IGNhbmRpZGF0ZS5nZXQoInRhZyIpID09IGluYm91bmQuZ2V0KCJ0YWciKToKICAgICAgICAgICAg
Y2FuZGlkYXRlWyJsaXN0ZW4iXSA9ICIxMjcuMC4wLjEiCiAgICAgICAgICAgIGF0b21pY193cml0
ZShwYXRoLCBqc29uLmR1bXBzKGRhdGEsIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpICsg
IlxuIikKICAgICAgICAgICAgcmV0dXJuCiAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6Dms5Xp
lIHlrprln7rnoYAge3Byb3RvY29sfSDlhaXnq5nvvJp7cGF0aH0iKQoKCmRlZiBsb2NrX2Jhc2Vf
aHkyX2luYm91bmQoKSAtPiBOb25lOgogICAgbG9ja19iYXNlX2luYm91bmQoImh5c3RlcmlhMiIp
CgoKZGVmIGxvY2tfYmFzZV90dWljX2luYm91bmQoKSAtPiBOb25lOgogICAgbG9ja19iYXNlX2lu
Ym91bmQoInR1aWMiKQoKCmRlZiBpc19wb3J0X2F2YWlsYWJsZShwb3J0OiBpbnQpIC0+IGJvb2w6
CiAgICB3aXRoIHNvY2tldC5zb2NrZXQoc29ja2V0LkFGX0lORVQ2LCBzb2NrZXQuU09DS19ER1JB
TSkgYXMgc29jazoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHNvY2suc2V0c29ja29wdChzb2Nr
ZXQuSVBQUk9UT19JUFY2LCBzb2NrZXQuSVBWNl9WNk9OTFksIDApCiAgICAgICAgICAgIHNvY2su
YmluZCgoIjo6IiwgcG9ydCkpCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAgZXhjZXB0
IE9TRXJyb3I6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBhbGxvY2F0ZV9wb3J0KGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgdXNlZCA9IHsKICAgICAgICB2YWx1
ZQogICAgICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgcG9ydCx0dWljX3BvcnQg
RlJPTSB1c2VycyIpCiAgICAgICAgZm9yIHZhbHVlIGluIHJvdwogICAgICAgIGlmIHZhbHVlCiAg
ICB9CiAgICBmb3IgcG9ydCBpbiByYW5nZShQT1JUX01JTiwgUE9SVF9NQVggKyAxKToKICAgICAg
ICBpZiBwb3J0IG5vdCBpbiB1c2VkIGFuZCBpc19wb3J0X2F2YWlsYWJsZShwb3J0KToKICAgICAg
ICAgICAgcmV0dXJuIHBvcnQKICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntQT1JUX01JTn0te1BP
UlRfTUFYfSDojIPlm7TlhoXmsqHmnInlj6/nlKggVURQIOerr+WPo+OAgiIpCgoKZGVmIGFsbG9j
YXRlX3R1aWNfcG9ydChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHVzZWQg
PSB7CiAgICAgICAgdmFsdWUKICAgICAgICBmb3Igcm93IGluIGNvbm4uZXhlY3V0ZSgiU0VMRUNU
IHBvcnQsdHVpY19wb3J0IEZST00gdXNlcnMiKQogICAgICAgIGZvciB2YWx1ZSBpbiByb3cKICAg
ICAgICBpZiB2YWx1ZQogICAgfQogICAgZm9yIHBvcnQgaW4gcmFuZ2UoVFVJQ19QT1JUX01JTiwg
VFVJQ19QT1JUX01BWCArIDEpOgogICAgICAgIGlmIHBvcnQgbm90IGluIHVzZWQgYW5kIGlzX3Bv
cnRfYXZhaWxhYmxlKHBvcnQpOgogICAgICAgICAgICByZXR1cm4gcG9ydAogICAgcmFpc2UgTWFu
YWdlckVycm9yKGYie1RVSUNfUE9SVF9NSU59LXtUVUlDX1BPUlRfTUFYfSDojIPlm7TlhoXmsqHm
nInlj6/nlKggVFVJQyBVRFAg56uv5Y+j44CCIikKCgpkZWYgZW5zdXJlX3R1aWNfcG9ydHMoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBib29sOgogICAgIiIiQWxsb2NhdGUgVFVJQyBwb3J0
cyBsYXppbHkgc28gZXhpc3RpbmcgSHlzdGVyaWEyLW9ubHkgZGF0YWJhc2VzIG1pZ3JhdGUgc2Fm
ZWx5LiIiIgogICAgaWYgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgTm9uZToKICAgICAgICBy
ZXR1cm4gRmFsc2UKICAgIGNoYW5nZWQgPSBGYWxzZQogICAgZm9yIHJvdyBpbiBjb25uLmV4ZWN1
dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdHVpY19wb3J0PTAgT1JERVIgQlkgaWQiKS5m
ZXRjaGFsbCgpOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlVQREFURSB1c2Vy
cyBTRVQgdHVpY19wb3J0PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAo
YWxsb2NhdGVfdHVpY19wb3J0KGNvbm4pLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAg
KQogICAgICAgIGNoYW5nZWQgPSBUcnVlCiAgICBpZiBjaGFuZ2VkOgogICAgICAgIGNvbm4uY29t
bWl0KCkKICAgIHJldHVybiBUcnVlCgoKZGVmIHVzZXJfcG9ydHMocm93OiBzcWxpdGUzLlJvdywg
KiwgaW5jbHVkZV9zdGFsZV90dWljOiBib29sID0gRmFsc2UpIC0+IGxpc3RbaW50XToKICAgIHBv
cnRzID0gW3Jvd1sicG9ydCJdXQogICAgaWYgcm93WyJ0dWljX3BvcnQiXSBhbmQgKGluY2x1ZGVf
c3RhbGVfdHVpYyBvciBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZSk6CiAgICAg
ICAgcG9ydHMuYXBwZW5kKHJvd1sidHVpY19wb3J0Il0pCiAgICByZXR1cm4gcG9ydHMKCgpkZWYg
ZmlyZXdhbGxfYmFja2VuZCgpIC0+IHN0cjoKICAgIGlmIGNvbW1hbmRfZXhpc3RzKCJ1ZnciKToK
ICAgICAgICByZXN1bHQgPSBydW4oWyJ1ZnciLCAic3RhdHVzIl0sIGNoZWNrPUZhbHNlLCBjYXB0
dXJlPVRydWUpCiAgICAgICAgaWYgcmUuc2VhcmNoKHIiXlN0YXR1czpccythY3RpdmUiLCByZXN1
bHQuc3Rkb3V0LCByZS5NVUxUSUxJTkUgfCByZS5JR05PUkVDQVNFKToKICAgICAgICAgICAgcmV0
dXJuICJ1ZnciCiAgICBpZiBjb21tYW5kX2V4aXN0cygiZmlyZXdhbGwtY21kIik6CiAgICAgICAg
cmVzdWx0ID0gcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tc3RhdGUiXSwgY2hlY2s9RmFsc2UsIGNh
cHR1cmU9VHJ1ZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSA9PSAwOgogICAgICAgICAg
ICByZXR1cm4gImZpcmV3YWxsZCIKICAgIHJldHVybiAiaXB0YWJsZXMiCgoKZGVmIGZpcmV3YWxs
X29wZW4ocG9ydDogaW50KSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4K
ICAgIGJhY2tlbmQgPSBmaXJld2FsbF9iYWNrZW5kKCkKICAgIGlmIGJhY2tlbmQgPT0gInVmdyI6
CiAgICAgICAgcnVuKFsidWZ3IiwgImFsbG93IiwgZiJ7cG9ydH0vdWRwIiwgImNvbW1lbnQiLCBm
IlNpbmctYm94IG11bHRpLXVzZXIge3BvcnR9Il0sIGNoZWNrPUZhbHNlKQogICAgZWxpZiBiYWNr
ZW5kID09ICJmaXJld2FsbGQiOgogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXpvbmU9
cHVibGljIiwgZiItLWFkZC1wb3J0PXtwb3J0fS91ZHAiLCAiLS1wZXJtYW5lbnQiXSwgY2hlY2s9
RmFsc2UpCiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tcmVsb2FkIl0sIGNoZWNrPUZh
bHNlKQogICAgZWxzZToKICAgICAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxl
cyIpOgogICAgICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAg
ICAgICBjb250aW51ZQogICAgICAgICAgICBjb21tZW50ID0gZiJTaW5nLWJveCBtdWx0aS11c2Vy
IHtwb3J0fSIKICAgICAgICAgICAgcnVsZSA9IFsiSU5QVVQiLCAiLXAiLCAidWRwIiwgIi0tZHBv
cnQiLCBzdHIocG9ydCksICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGNvbW1lbnQsICIt
aiIsICJBQ0NFUFQiXQogICAgICAgICAgICBpZiBydW4oW3Rvb2wsICItQyIsICpydWxlXSwgY2hl
Y2s9RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1B
IiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkKCgpkZWYgZmlyZXdhbGxfY2xvc2UocG9ydDogaW50KSAt
PiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGJhY2tlbmQgPSBmaXJl
d2FsbF9iYWNrZW5kKCkKICAgIGlmIGJhY2tlbmQgPT0gInVmdyI6CiAgICAgICAgcnVuKFsidWZ3
IiwgIi0tZm9yY2UiLCAiZGVsZXRlIiwgImFsbG93IiwgZiJ7cG9ydH0vdWRwIl0sIGNoZWNrPUZh
bHNlKQogICAgZWxpZiBiYWNrZW5kID09ICJmaXJld2FsbGQiOgogICAgICAgIHJ1bihbImZpcmV3
YWxsLWNtZCIsICItLXpvbmU9cHVibGljIiwgZiItLXJlbW92ZS1wb3J0PXtwb3J0fS91ZHAiLCAi
LS1wZXJtYW5lbnQiXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwg
Ii0tcmVsb2FkIl0sIGNoZWNrPUZhbHNlKQogICAgZWxzZToKICAgICAgICBmb3IgdG9vbCBpbiAo
ImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgICAgICBpZiBub3QgY29tbWFuZF9leGlz
dHModG9vbCk6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBjb21tZW50ID0g
ZiJTaW5nLWJveCBtdWx0aS11c2VyIHtwb3J0fSIKICAgICAgICAgICAgcnVsZSA9IFsiSU5QVVQi
LCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBzdHIocG9ydCksICItbSIsICJjb21tZW50IiwgIi0t
Y29tbWVudCIsIGNvbW1lbnQsICItaiIsICJBQ0NFUFQiXQogICAgICAgICAgICB3aGlsZSBydW4o
W3Rvb2wsICItQyIsICpydWxlXSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgPT0gMDoKICAgICAg
ICAgICAgICAgIHJ1bihbdG9vbCwgIi1EIiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkKCgpkZWYgZW5z
dXJlX2NoYWluKHRvb2w6IHN0ciwgY2hhaW46IHN0ciwgaG9vazogc3RyKSAtPiBOb25lOgogICAg
aWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgIHJldHVybgogICAgaWYgcnVuKFt0
b29sLCAiLW5MIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAg
IHJ1bihbdG9vbCwgIi1OIiwgY2hhaW5dKQogICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAi
LWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcnVuKFt0
b29sLCAiLUkiLCBob29rLCAiMSIsICItaiIsIGNoYWluXSkKICAgIHJ1bihbdG9vbCwgIi1GIiwg
Y2hhaW5dKQoKCmRlZiBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
KSAtPiBOb25lOgogICAgdXNlcnMgPSBhY3RpdmVfdXNlcnMoY29ubikKICAgIGZvciB0b29sIGlu
ICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3Rz
KHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBD
T1VOVEVSX0lOLCAiSU5QVVQiKQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX09V
VCwgIk9VVFBVVCIpCiAgICAgICAgZm9yIHJvdyBpbiB1c2VyczoKICAgICAgICAgICAgZm9yIHBv
cnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAg
ICAgICAgICB0b29sLCAiLUEiLCBDT1VOVEVSX0lOLCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBz
dHIocG9ydCksCiAgICAgICAgICAgICAgICAgICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50
IiwgZiJ7Q09VTlRFUl9QUkVGSVh9Ontyb3dbJ2lkJ119OnVwIiwgIi1qIiwgIlJFVFVSTiIsCiAg
ICAgICAgICAgICAgICBdKQogICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAg
ICB0b29sLCAiLUEiLCBDT1VOVEVSX09VVCwgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHBv
cnQpLAogICAgICAgICAgICAgICAgICAgICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGYi
e0NPVU5URVJfUFJFRklYfTp7cm93WydpZCddfTpkb3duIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAg
ICAgICAgICAgICBdKQogICAgY29ubi5leGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIGxhc3RfdXBs
b2FkX2NvdW50ZXI9MCwgbGFzdF9kb3dubG9hZF9jb3VudGVyPTAgV0hFUkUgZW5hYmxlZD0xIikK
ICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgcmVtb3ZlX2NvdW50ZXJfcnVsZXMoKSAtPiBOb25lOgog
ICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3Qg
Y29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGhv
b2ssIGNoYWluIGluICgoIklOUFVUIiwgQ09VTlRFUl9JTiksICgiT1VUUFVUIiwgQ09VTlRFUl9P
VVQpKToKICAgICAgICAgICAgd2hpbGUgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoiLCBjaGFp
bl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlID09IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rv
b2wsICItRCIsIGhvb2ssICItaiIsIGNoYWluXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgICAgIHJ1
bihbdG9vbCwgIi1GIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVuKFt0b29s
LCAiLVgiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKQoKCmRlZiByZWFkX2NvdW50ZXJzKCkgLT4gdHVw
bGVbZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSwgc2V0W3R1cGxlW2ludCwgc3RyXV1dOgogICAg
Z2xvYmFsIF9sYXN0X2ZhbWlseV9jb3VudGVycwogICAgdG90YWxzOiBkaWN0W2ludCwgZGljdFtz
dHIsIGludF1dID0ge30KICAgIGZhbWlseV90b3RhbHM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50
XV0gPSB7fQogICAgc2Vlbjogc2V0W3R1cGxlW2ludCwgc3RyXV0gPSBzZXQoKQogICAgcGF0dGVy
biA9IHJlLmNvbXBpbGUociJeXFtbMC05XSs6KFswLTldKylcXS4qLS1jb21tZW50XHMrXCI/U0JV
OihbMC05XSspOih1cHxkb3duKVwiPyIpCiAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzLXNhdmUi
LCAiaXA2dGFibGVzLXNhdmUiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6
CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZmFtaWx5ID0gInY0IiBpZiB0b29sID09ICJp
cHRhYmxlcy1zYXZlIiBlbHNlICJ2NiIKICAgICAgICByZXN1bHQgPSBydW4oW3Rvb2wsICItYyIs
ICItdCIsICJmaWx0ZXIiXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgICAgICBmb3Ig
bGluZSBpbiByZXN1bHQuc3Rkb3V0LnNwbGl0bGluZXMoKToKICAgICAgICAgICAgbWF0Y2ggPSBw
YXR0ZXJuLnNlYXJjaChsaW5lKQogICAgICAgICAgICBpZiBub3QgbWF0Y2g6CiAgICAgICAgICAg
ICAgICBjb250aW51ZQogICAgICAgICAgICBjb3VudCwgdXNlcl9pZCwgZGlyZWN0aW9uID0gaW50
KG1hdGNoLmdyb3VwKDEpKSwgaW50KG1hdGNoLmdyb3VwKDIpKSwgbWF0Y2guZ3JvdXAoMykKICAg
ICAgICAgICAgdG90YWxzLnNldGRlZmF1bHQodXNlcl9pZCwgeyJ1cCI6IDAsICJkb3duIjogMH0p
W2RpcmVjdGlvbl0gKz0gY291bnQKICAgICAgICAgICAgZmFtaWx5X3RvdGFscy5zZXRkZWZhdWx0
KHVzZXJfaWQsIHsidjQiOiAwLCAidjYiOiAwfSlbZmFtaWx5XSArPSBjb3VudAogICAgICAgICAg
ICBzZWVuLmFkZCgodXNlcl9pZCwgZGlyZWN0aW9uKSkKICAgIF9sYXN0X2ZhbWlseV9jb3VudGVy
cyA9IGZhbWlseV90b3RhbHMKICAgIHJldHVybiB0b3RhbHMsIHNlZW4KCgpkZWYgdXBkYXRlX2Fj
Y2Vzc19zdGFja3MoCiAgICBmYW1pbHlfY291bnRlcnM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50
XV0sCiAgICB1c2VyX2lkczogbGlzdFtpbnRdLAogICAgbm93OiBmbG9hdCB8IE5vbmUgPSBOb25l
LAopIC0+IE5vbmU6CiAgICBtb21lbnQgPSB0aW1lLm1vbm90b25pYygpIGlmIG5vdyBpcyBOb25l
IGVsc2Ugbm93CiAgICBjdXRvZmYgPSBtb21lbnQgLSBTVEFDS19XSU5ET1dfU0VDT05EUwogICAg
Zm9yIHVpZCBpbiB1c2VyX2lkczoKICAgICAgICBjdXIgPSBmYW1pbHlfY291bnRlcnMuZ2V0KHVp
ZCwgeyJ2NCI6IDAsICJ2NiI6IDB9KQogICAgICAgIGN1cl92NCA9IGludChjdXIuZ2V0KCJ2NCIs
IDApKQogICAgICAgIGN1cl92NiA9IGludChjdXIuZ2V0KCJ2NiIsIDApKQogICAgICAgIHByZXYg
PSBfc3RhY2tfcHJldl9jb3VudGVycy5nZXQodWlkKQogICAgICAgIGlmIHByZXYgaXMgbm90IE5v
bmU6CiAgICAgICAgICAgIGR2NCA9IGN1cl92NCAtIHByZXZbInY0Il0gaWYgY3VyX3Y0ID49IHBy
ZXZbInY0Il0gZWxzZSBjdXJfdjQKICAgICAgICAgICAgZHY2ID0gY3VyX3Y2IC0gcHJldlsidjYi
XSBpZiBjdXJfdjYgPj0gcHJldlsidjYiXSBlbHNlIGN1cl92NgogICAgICAgIGVsc2U6CiAgICAg
ICAgICAgIGR2NCA9IGN1cl92NAogICAgICAgICAgICBkdjYgPSBjdXJfdjYKICAgICAgICBfc3Rh
Y2tfcHJldl9jb3VudGVyc1t1aWRdID0geyJ2NCI6IGN1cl92NCwgInY2IjogY3VyX3Y2fQogICAg
ICAgIGVudHJpZXMgPSBbaXRlbSBmb3IgaXRlbSBpbiBfc3RhY2tfd2luZG93LmdldCh1aWQsIFtd
KSBpZiBpdGVtWzBdID49IGN1dG9mZl0KICAgICAgICBpZiBkdjQgPiAwIG9yIGR2NiA+IDA6CiAg
ICAgICAgICAgIGVudHJpZXMuYXBwZW5kKChtb21lbnQsIGR2NCwgZHY2KSkKICAgICAgICBfc3Rh
Y2tfd2luZG93W3VpZF0gPSBlbnRyaWVzCiAgICAgICAgc3VtX3Y0ID0gc3VtKGl0ZW1bMV0gZm9y
IGl0ZW0gaW4gZW50cmllcykKICAgICAgICBzdW1fdjYgPSBzdW0oaXRlbVsyXSBmb3IgaXRlbSBp
biBlbnRyaWVzKQogICAgICAgIGlmIHN1bV92NCA+IDAgYW5kIHN1bV92NiA+IDA6CiAgICAgICAg
ICAgIF9sYXN0X2FjY2Vzc19zdGFja1t1aWRdID0gImR1YWwiCiAgICAgICAgZWxpZiBzdW1fdjYg
PiAwOgogICAgICAgICAgICBfbGFzdF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJpcHY2IgogICAgICAg
IGVsaWYgc3VtX3Y0ID4gMDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0gPSAi
aXB2NCIKCgpkZWYgZ2V0X3VzZXJfYWNjZXNzX3N0YWNrKHVzZXJfaWQ6IGludCwgbm93OiBmbG9h
dCB8IE5vbmUgPSBOb25lKSAtPiB0dXBsZVtzdHIsIHN0cl06CiAgICBtb21lbnQgPSB0aW1lLm1v
bm90b25pYygpIGlmIG5vdyBpcyBOb25lIGVsc2Ugbm93CiAgICBjdXRvZmYgPSBtb21lbnQgLSBT
VEFDS19XSU5ET1dfU0VDT05EUwogICAgZW50cmllcyA9IFtpdGVtIGZvciBpdGVtIGluIF9zdGFj
a193aW5kb3cuZ2V0KHVzZXJfaWQsIFtdKSBpZiBpdGVtWzBdID49IGN1dG9mZl0KICAgIGlmIHVz
ZXJfaWQgaW4gX3N0YWNrX3dpbmRvdzoKICAgICAgICBfc3RhY2tfd2luZG93W3VzZXJfaWRdID0g
ZW50cmllcwogICAgc3VtX3Y0ID0gc3VtKGl0ZW1bMV0gZm9yIGl0ZW0gaW4gZW50cmllcykKICAg
IHN1bV92NiA9IHN1bShpdGVtWzJdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICBpZiBzdW1fdjQg
PiAwIGFuZCBzdW1fdjYgPiAwOgogICAgICAgIHN0YWNrID0gImR1YWwiCiAgICBlbGlmIHN1bV92
NiA+IDA6CiAgICAgICAgc3RhY2sgPSAiaXB2NiIKICAgIGVsaWYgc3VtX3Y0ID4gMDoKICAgICAg
ICBzdGFjayA9ICJpcHY0IgogICAgZWxzZToKICAgICAgICBzdGFjayA9ICJpZGxlIgogICAgcmV0
dXJuIHN0YWNrLCBfbGFzdF9hY2Nlc3Nfc3RhY2suZ2V0KHVzZXJfaWQsICIiKQoKCmRlZiByb2xs
b3Zlcl9tb250aGx5X3VzYWdlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gdHVwbGVbYm9v
bCwgYm9vbF06CiAgICAiIiJSZXNldCBtb250aGx5IHVzYWdlIG9uY2Ugd2hlbiB0aGUgVVRDKzgg
YmlsbGluZyBjeWNsZSBjaGFuZ2VzLgoKICAgIFJldHVybnMgKHJvbGxlZF9vdmVyLCB1c2Vyc19z
dGF0ZV9jaGFuZ2VkKS4KICAgICIiIgogICAgY3VycmVudCA9IGN1cnJlbnRfYmlsbGluZ19jeWNs
ZShjb25uKQogICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdI
RVJFIGtleT0/IiwgKFRSQUZGSUNfTU9OVEhfTUVUQV9LRVksKSkuZmV0Y2hvbmUoKQogICAgcHJl
dmlvdXMgPSByb3dbInZhbHVlIl0gaWYgcm93IGlzIG5vdCBOb25lIGVsc2UgY3VycmVudAogICAg
aWYgcHJldmlvdXMgPT0gY3VycmVudDoKICAgICAgICByZXR1cm4gRmFsc2UsIEZhbHNlCiAgICBz
dGFtcCA9IG5vd19pc28oKQogICAgdG9kYXkgPSB0b2RheV9jbl9zdHIoKQogICAgY29ubi5leGVj
dXRlKAogICAgICAgICIiIlVQREFURSB1c2VycyBTRVQgdXBsb2FkX2J5dGVzPTAsZG93bmxvYWRf
Ynl0ZXM9MCwKICAgICAgICAgICBsYXN0X3VwbG9hZF9jb3VudGVyPTAsbGFzdF9kb3dubG9hZF9j
b3VudGVyPTAsdXBkYXRlZF9hdD0/IiIiLAogICAgICAgIChzdGFtcCwpLAogICAgKQogICAgIyBB
dXRvLXJlZW5hYmxlIE9OTFkgbm9uLWFkbWluIHVzZXJzIGRpc2FibGVkIGR1ZSB0byBxdW90YSB3
aG8gYXJlIG5vdCBleHBpcmVkLgogICAgY3Vyc29yID0gY29ubi5leGVjdXRlKAogICAgICAgICIi
IlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0xLCBkaXNhYmxlZF9yZWFzb249JycsIHVwZGF0ZWRf
YXQ9PwogICAgICAgICAgIFdIRVJFIGlzX2FkbWluPTAgQU5EIGVuYWJsZWQ9MCBBTkQgZGlzYWJs
ZWRfcmVhc29uPSdxdW90YScKICAgICAgICAgICAgIEFORCAoZXhwaXJlc19hdD0nJyBPUiBleHBp
cmVzX2F0Pj0/KSIiIiwKICAgICAgICAoc3RhbXAsIHRvZGF5KSwKICAgICkKICAgIHJlZW5hYmxl
ZCA9IGN1cnNvci5yb3djb3VudCA+IDAKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJU
IElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNU
KGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFRSQUZG
SUNfTU9OVEhfTUVUQV9LRVksIGN1cnJlbnQpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAg
c3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICByZXR1cm4gVHJ1ZSwgcmVlbmFibGVkCgoKZGVm
IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHR1cGxl
W2Jvb2wsIGxpc3RbaW50XV06CiAgICAiIiJFbmZvcmNlIGV4cGlyeSBhbmQgb3Zlci1xdW90YSBh
dXRvLWRpc2FibGUgcG9saWNpZXMgb24gbm9uLWFkbWluIHVzZXJzLiIiIgogICAgdG9kYXkgPSB0
b2RheV9jbl9zdHIoKQogICAgYXV0b19kaXNhYmxlID0gYXV0b19kaXNhYmxlX292ZXJfcXVvdGEo
Y29ubikKICAgIHN0YW1wID0gbm93X2lzbygpCiAgICBjaGFuZ2VkID0gRmFsc2UKICAgIHJlbW92
ZWRfcG9ydHM6IGxpc3RbaW50XSA9IFtdCiAgICBmb3Igcm93IGluIGFsbF91c2Vycyhjb25uKToK
ICAgICAgICBpZiByb3dbImlzX2FkbWluIl0gb3Igbm90IHJvd1siZW5hYmxlZCJdOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIGlmIGlzX3VzZXJfZXhwaXJlZChyb3csIHRvZGF5KToKICAg
ICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQg
ZW5hYmxlZD0wLCBkaXNhYmxlZF9yZWFzb249J2V4cGlyZWQnLCB1cGRhdGVkX2F0PT8gV0hFUkUg
aWQ9PyIsCiAgICAgICAgICAgICAgICAoc3RhbXAsIHJvd1siaWQiXSksCiAgICAgICAgICAgICkK
ICAgICAgICAgICAgY2hhbmdlZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5leHRl
bmQodXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkKICAgICAgICAgICAg
Y29udGludWUKICAgICAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxv
YWRfYnl0ZXMiXQogICAgICAgIGlmIGF1dG9fZGlzYWJsZSBhbmQgcm93WyJxdW90YV9ieXRlcyJd
ID4gMCBhbmQgdXNlZCA+PSByb3dbInF1b3RhX2J5dGVzIl06CiAgICAgICAgICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9MCwgZGlzYWJs
ZWRfcmVhc29uPSdxdW90YScsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAg
ICAgIChzdGFtcCwgcm93WyJpZCJdKSwKICAgICAgICAgICAgKQogICAgICAgICAgICBjaGFuZ2Vk
ID0gVHJ1ZQogICAgICAgICAgICByZW1vdmVkX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdywg
aW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgaWYgY2hhbmdlZDoKICAgICAgICBjb25uLmNv
bW1pdCgpCiAgICByZXR1cm4gY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cwoKCmRlZiBtYXliZV9yZWNv
dmVyX3VzZXIoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCByb3c6IHNxbGl0ZTMuUm93KSAtPiBi
b29sOgogICAgIiIiQXV0by1yZWVuYWJsZSBhIHVzZXIgZGlzYWJsZWQgYnkgcXVvdGEvZXhwaXJ5
IG9uY2UgdGhlIGJsb2NraW5nIGNvbmRpdGlvbiBpcyByZXNvbHZlZC4iIiIKICAgIGlmIHJvd1si
aXNfYWRtaW4iXSBvciByb3dbImVuYWJsZWQiXToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHJl
YXNvbiA9IHJvd1siZGlzYWJsZWRfcmVhc29uIl0KICAgIGlmIHJlYXNvbiBub3QgaW4geyJxdW90
YSIsICJleHBpcmVkIn06CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiBpc191c2VyX2V4cGly
ZWQocm93KToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRl
cyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBvdmVyX3F1b3RhID0gcm93WyJxdW90YV9i
eXRlcyJdID4gMCBhbmQgdXNlZCA+PSByb3dbInF1b3RhX2J5dGVzIl0KICAgIGlmIHJlYXNvbiA9
PSAicXVvdGEiIGFuZCBvdmVyX3F1b3RhOgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgcmVh
c29uID09ICJleHBpcmVkIiBhbmQgYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubikgYW5kIG92
ZXJfcXVvdGE6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiVVBEQVRFIHVzZXJz
IFNFVCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAog
ICAgICAgICAgICAobm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBjb25u
LmNvbW1pdCgpCiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
IlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0xLCBkaXNhYmxlZF9yZWFzb249JycsIHVwZGF0ZWRf
YXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAobm93X2lzbygpLCByb3dbImlkIl0pLAogICAgKQog
ICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIFRydWUKCgpkZWYgY29sbGVjdF91c2FnZSgKICAg
IGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgKiwgcmVuZGVyOiBib29sID0gVHJ1ZSwgZW5mb3Jj
ZV9wb2xpY3k6IGJvb2wgPSBUcnVlCikgLT4gTm9uZToKICAgIHN0YXRlX2NoYW5nZWQgPSBGYWxz
ZQogICAgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRdID0gW10KICAgIGlmIGVuZm9yY2VfcG9saWN5
OgogICAgICAgIF9yb2xsZWRfb3ZlciwgcmVlbmFibGVkID0gcm9sbG92ZXJfbW9udGhseV91c2Fn
ZShjb25uKQogICAgICAgIGlmIHJlZW5hYmxlZDoKICAgICAgICAgICAgc3RhdGVfY2hhbmdlZCA9
IFRydWUKICAgIGNvdW50ZXJzLCBzZWVuID0gcmVhZF9jb3VudGVycygpCiAgICB1c2VycyA9IGFj
dGl2ZV91c2Vycyhjb25uKQogICAgdXBkYXRlX2FjY2Vzc19zdGFja3MoX2xhc3RfZmFtaWx5X2Nv
dW50ZXJzLCBbaW50KHJvd1siaWQiXSkgZm9yIHJvdyBpbiB1c2Vyc10pCiAgICB3cm90ZV91c2Fn
ZSA9IEZhbHNlCiAgICB0b2RheV9jbiA9IHRvZGF5X2NuX3N0cigpCiAgICBmb3Igcm93IGluIHVz
ZXJzOgogICAgICAgIGN1cnJlbnQgPSBjb3VudGVycy5nZXQocm93WyJpZCJdLCB7InVwIjogMCwg
ImRvd24iOiAwfSkKICAgICAgICBvbGRfdXAgPSByb3dbImxhc3RfdXBsb2FkX2NvdW50ZXIiXQog
ICAgICAgIG9sZF9kb3duID0gcm93WyJsYXN0X2Rvd25sb2FkX2NvdW50ZXIiXQogICAgICAgIGRl
bHRhX3VwID0gY3VycmVudFsidXAiXSAtIG9sZF91cCBpZiBjdXJyZW50WyJ1cCJdID49IG9sZF91
cCBlbHNlIGN1cnJlbnRbInVwIl0KICAgICAgICBkZWx0YV9kb3duID0gY3VycmVudFsiZG93biJd
IC0gb2xkX2Rvd24gaWYgY3VycmVudFsiZG93biJdID49IG9sZF9kb3duIGVsc2UgY3VycmVudFsi
ZG93biJdCiAgICAgICAgaWYgZGVsdGFfdXAgPT0gMCBhbmQgZGVsdGFfZG93biA9PSAwIGFuZCBj
dXJyZW50WyJ1cCJdID09IG9sZF91cCBhbmQgY3VycmVudFsiZG93biJdID09IG9sZF9kb3duOgog
ICAgICAgICAgICBjb250aW51ZQogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIiIi
VVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9dXBsb2FkX2J5dGVzKz8sIGRvd25sb2FkX2J5
dGVzPWRvd25sb2FkX2J5dGVzKz8sCiAgICAgICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9
PywgbGFzdF9kb3dubG9hZF9jb3VudGVyPT8sIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiIiLAog
ICAgICAgICAgICAoZGVsdGFfdXAsIGRlbHRhX2Rvd24sIGN1cnJlbnRbInVwIl0sIGN1cnJlbnRb
ImRvd24iXSwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBpZiBkZWx0
YV91cCA+IDAgb3IgZGVsdGFfZG93biA+IDA6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAgICAgICAgICIiIklOU0VSVCBJTlRPIGRhaWx5X3VzYWdlKGRheSwgdXNlcl9pZCwgdXBs
b2FkX2J5dGVzLCBkb3dubG9hZF9ieXRlcykKICAgICAgICAgICAgICAgICAgIFZBTFVFUyAoPywg
PywgPywgPykKICAgICAgICAgICAgICAgICAgIE9OIENPTkZMSUNUKGRheSwgdXNlcl9pZCkgRE8g
VVBEQVRFIFNFVAogICAgICAgICAgICAgICAgICAgICAgIHVwbG9hZF9ieXRlcyA9IHVwbG9hZF9i
eXRlcyArIGV4Y2x1ZGVkLnVwbG9hZF9ieXRlcywKICAgICAgICAgICAgICAgICAgICAgICBkb3du
bG9hZF9ieXRlcyA9IGRvd25sb2FkX2J5dGVzICsgZXhjbHVkZWQuZG93bmxvYWRfYnl0ZXMiIiIs
CiAgICAgICAgICAgICAgICAodG9kYXlfY24sIHJvd1siaWQiXSwgZGVsdGFfdXAsIGRlbHRhX2Rv
d24pLAogICAgICAgICAgICApCiAgICAgICAgd3JvdGVfdXNhZ2UgPSBUcnVlCiAgICBpZiB3cm90
ZV91c2FnZToKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICBpZiBlbmZvcmNlX3BvbGljeToKICAg
ICAgICBjdXRvZmZfZGF5ID0gKAogICAgICAgICAgICBkdC5kYXRlLmZyb21pc29mb3JtYXQodG9k
YXlfY24pIC0gZHQudGltZWRlbHRhKGRheXM9REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVMpCiAg
ICAgICAgKS5pc29mb3JtYXQoKQogICAgICAgIHBydW5lZCA9IGNvbm4uZXhlY3V0ZSgiREVMRVRF
IEZST00gZGFpbHlfdXNhZ2UgV0hFUkUgZGF5IDwgPyIsIChjdXRvZmZfZGF5LCkpCiAgICAgICAg
aWYgcHJ1bmVkLnJvd2NvdW50ID4gMDoKICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAg
IGV4cGVjdGVkID0geyhyb3dbImlkIl0sIGRpcmVjdGlvbikgZm9yIHJvdyBpbiB1c2VycyBmb3Ig
ZGlyZWN0aW9uIGluICgidXAiLCAiZG93biIpfQogICAgICAgIGlmIG5vdCBleHBlY3RlZC5pc3N1
YnNldChzZWVuKToKICAgICAgICAgICAgZm9yIHJvdyBpbiB1c2VyczoKICAgICAgICAgICAgICAg
IGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAgICAgICAgICBmaXJld2Fs
bF9vcGVuKHBvcnQpCiAgICAgICAgICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAgICAg
IHBvbGljeV9jaGFuZ2VkLCBwb2xpY3lfcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xp
Y2llcyhjb25uKQogICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICBzdGF0ZV9j
aGFuZ2VkID0gVHJ1ZQogICAgICAgICAgICByZW1vdmVkX3BvcnRzLmV4dGVuZChwb2xpY3lfcmVt
b3ZlZF9wb3J0cykKICAgIGlmIHN0YXRlX2NoYW5nZWQ6CiAgICAgICAgYXBwbHlfcnVudGltZShj
b25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkKICAgIGVsaWYgcmVuZGVy
IGFuZCBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikK
CgpkZWYgdmFsaWRhdGVfYW5kX3JlbG9hZCgpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAg
ICAgIHJldHVybgogICAgcmVzdWx0ID0gcnVuKFtzdHIoU0lOR19CT1gpLCAiY2hlY2siLCAiLUMi
LCBzdHIoQ09ORl9ESVIpXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgIGlmIHJlc3Vs
dC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYic2luZy1ib3gg
6YWN572u5qOA5p+l5aSx6LSl77yaXG57cmVzdWx0LnN0ZGVyci5zdHJpcCgpfSIpCiAgICBpZiBj
b21tYW5kX2V4aXN0cygic3lzdGVtY3RsIik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsic3lzdGVt
Y3RsIiwgInJlbG9hZCIsICJzaW5nLWJveCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiByZXN1
bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oWyJzeXN0ZW1jdGwiLCAicmVzdGFy
dCIsICJzaW5nLWJveCJdKQogICAgZWxzZToKICAgICAgICByZXN1bHQgPSBydW4oWyJyYy1zZXJ2
aWNlIiwgInNpbmctYm94IiwgInJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiByZXN1
bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmct
Ym94IiwgInJlc3RhcnQiXSkKCgpkZWYgYXBwbHlfcnVudGltZShjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24sIHJlbW92ZWRfcG9ydHM6IGxpc3RbaW50XSB8IE5vbmUgPSBOb25lKSAtPiBOb25lOgog
ICAgZW5zdXJlX3R1aWNfcG9ydHMoY29ubikKICAgIHJlbmRlcl9pbmJvdW5kcyhjb25uKQogICAg
cmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIHZhbGlkYXRlX2FuZF9yZWxvYWQoKQogICAg
Zm9yIHBvcnQgaW4gcmVtb3ZlZF9wb3J0cyBvciBbXToKICAgICAgICBmaXJld2FsbF9jbG9zZShw
b3J0KQogICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQg
aW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICBmaXJld2FsbF9vcGVuKHBvcnQpCiAgICBz
eW5jX2NvdW50ZXJfcnVsZXMoY29ubikKCgpkZWYgZ2V0X3VzZXIoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCB1c2VybmFtZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgIHJvdyA9IGNvbm4uZXhl
Y3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkp
LmZldGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cihmIueUqOaIt+S4jeWtmOWcqO+8mnt1c2VybmFtZX0iKQogICAgcmV0dXJuIHJvdwoKCmRlZiB1
c2VyX2xpbmsocm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlw
dGlvbl9iYXNlX3VybCgpfS91c2VyL3tyb3dbJ3Rva2VuJ119L2NsYXNoLWNhbXB1cy1mcmVlIgoK
CmRlZiBhZG1pbl9wYWdlX2xpbmsoX3Jvdzogc3FsaXRlMy5Sb3cgfCBOb25lID0gTm9uZSkgLT4g
c3RyOgogICAgcmV0dXJuIGYiaHR0cDovL3tXRUJfSE9TVH06e1dFQl9QT1JUfS9hZG1pbiIKCgpk
ZWYgY21kX2luaXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFt
ZXNwYWNlKSAtPiBOb25lOgogICAgZmluZF9iYXNlX2h5Ml9jb25maWcoKQogICAgYmFzZV9wcm94
eV9saW5lcygpCiAgICBzdWJzY3JpcHRpb25fYmFzZV91cmwoKQogICAgZW5zdXJlX3R1aWNfcG9y
dHMoY29ubikKICAgIGxvY2tfYmFzZV9oeTJfaW5ib3VuZCgpCiAgICBsb2NrX2Jhc2VfdHVpY19p
bmJvdW5kKCkKICAgIGlmIG5vdCBEUllfUlVOIGFuZCBub3QgY29tbWFuZF9leGlzdHMoImlwdGFi
bGVzLXNhdmUiKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBpcHRhYmxl
cy1zYXZl77yM5peg5rOV6L+b6KGM5oyJ55So5oi35rWB6YeP57uf6K6h44CCIikKICAgIFVTRVJT
X0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvcy5jaG1vZChVU0VS
U19ESVIsIDBvNzAwKQogICAgaWYgYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRlcl9pbmJv
dW5kcyhjb25uKQogICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICBmb3Igcm93
IGluIGFjdGl2ZV91c2Vycyhjb25uKToKICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRzKHJv
dyk6CiAgICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgIHN5bmNfY291bnRlcl9ydWxl
cyhjb25uKQogICAgdmFsaWRhdGVfYW5kX3JlbG9hZCgpCiAgICBwcmludChmIuWkmueUqOaIt+aV
sOaNruW6k+W3suWwsee7qu+8mntEQl9QQVRIfSIpCgoKZGVmIGNtZF9hZGQoY29ubjogc3FsaXRl
My5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBu
b3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKGFyZ3MudXNlcm5hbWUpOgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcigi55So5oi35ZCN5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X44CB5LiL5YiS
57q/5ZKM6L+e5a2X56ym77yM6ZW/5bqmIDEtMzLjgIIiKQogICAgY29sbGVjdF91c2FnZShjb25u
KQogICAgaXNfYWRtaW4gPSAxIGlmIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIENPVU5UKCopIEZST00g
dXNlcnMiKS5mZXRjaG9uZSgpWzBdID09IDAgZWxzZSAwCiAgICBub3RlID0gcGFyc2Vfbm90ZShn
ZXRhdHRyKGFyZ3MsICJub3RlIiwgIiIpKQogICAgZXhwaXJlc19hdCA9ICIiIGlmIGlzX2FkbWlu
IGVsc2UgcGFyc2VfZXhwaXJlc19hdChnZXRhdHRyKGFyZ3MsICJleHBpcmVzX2F0IiwgIiIpKQog
ICAgc3ViX21vZGUgPSBwYXJzZV9zdWJfbW9kZShnZXRhdHRyKGFyZ3MsICJzdWJfbW9kZSIsICJj
YW1wdXMiKSkKICAgIGVuYWJsZWQgPSAwIGlmIChub3QgaXNfYWRtaW4gYW5kIGV4cGlyZXNfYXQg
YW5kIHRvZGF5X2NuX3N0cigpID4gZXhwaXJlc19hdCkgZWxzZSAxCiAgICBkaXNhYmxlZF9yZWFz
b24gPSAiZXhwaXJlZCIgaWYgZW5hYmxlZCA9PSAwIGVsc2UgIiIKICAgIHN0YW1wID0gbm93X2lz
bygpCiAgICB0cnk6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJJTlNFUlQg
SU5UTyB1c2VycwogICAgICAgICAgICAgICAodXNlcm5hbWUsaXNfYWRtaW4sdG9rZW4scGFzc3dv
cmQscG9ydCxxdW90YV9ieXRlcyxlbmFibGVkLGRpc2FibGVkX3JlYXNvbiwKICAgICAgICAgICAg
ICAgIG5vdGUsZXhwaXJlc19hdCxzdWJfbW9kZSxjcmVhdGVkX2F0LHVwZGF0ZWRfYXQpCiAgICAg
ICAgICAgICAgIFZBTFVFUyAoPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPykiIiIsCiAgICAgICAg
ICAgICgKICAgICAgICAgICAgICAgIGFyZ3MudXNlcm5hbWUsCiAgICAgICAgICAgICAgICBpc19h
ZG1pbiwKICAgICAgICAgICAgICAgIHNlY3JldHMudG9rZW5faGV4KDMyKSwKICAgICAgICAgICAg
ICAgIHNlY3JldHMudG9rZW5faGV4KDMyKSwKICAgICAgICAgICAgICAgIGFsbG9jYXRlX3BvcnQo
Y29ubiksCiAgICAgICAgICAgICAgICBwYXJzZV9xdW90YV9nYihhcmdzLnF1b3RhX2diKSwKICAg
ICAgICAgICAgICAgIGVuYWJsZWQsCiAgICAgICAgICAgICAgICBkaXNhYmxlZF9yZWFzb24sCiAg
ICAgICAgICAgICAgICBub3RlLAogICAgICAgICAgICAgICAgZXhwaXJlc19hdCwKICAgICAgICAg
ICAgICAgIHN1Yl9tb2RlLAogICAgICAgICAgICAgICAgc3RhbXAsCiAgICAgICAgICAgICAgICBz
dGFtcCwKICAgICAgICAgICAgKSwKICAgICAgICApCiAgICAgICAgY29ubi5jb21taXQoKQogICAg
ZXhjZXB0IHNxbGl0ZTMuSW50ZWdyaXR5RXJyb3IgYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFn
ZXJFcnJvcihmIueUqOaIt+W3suWtmOWcqOaIlumaj+acuuWHreaNruWPkeeUn+WGsueqge+8mnth
cmdzLnVzZXJuYW1lfSIpIGZyb20gZXhjCiAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICByb3cg
PSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgcHJpbnQoZiLnlKjmiLfvvJp7cm93
Wyd1c2VybmFtZSddfSAoeyfnrqHnkIblkZgnIGlmIHJvd1snaXNfYWRtaW4nXSBlbHNlICfmma7p
gJrnlKjmiLcnfSkiKQogICAgcHJpbnQoZiJIeXN0ZXJpYTIg56uv5Y+j77yae3Jvd1sncG9ydCdd
fS91ZHAiKQogICAgaWYgcm93WyJ0dWljX3BvcnQiXToKICAgICAgICBwcmludChmIlRVSUMg56uv
5Y+j77yae3Jvd1sndHVpY19wb3J0J119L3VkcCIpCiAgICAgICAgcHJpbnQoZiJUVUlDIFVVSUTv
vJp7dHVpY191dWlkKHJvdyl9IikKICAgIHByaW50KGYi5Y2P6K6u5a+G56CB77yae3Jvd1sncGFz
c3dvcmQnXX0iKQogICAgcHJpbnQoZiLpop3luqbvvJp7J+S4jemZkOmHjycgaWYgcm93WydxdW90
YV9ieXRlcyddID09IDAgZWxzZSBmbXRfZ2Iocm93WydxdW90YV9ieXRlcyddKX0iKQogICAgcHJp
bnQoZiLorqLpmIXvvJp7dXNlcl9saW5rKHJvdyl9IikKICAgIGlmIHJvd1siaXNfYWRtaW4iXToK
ICAgICAgICBwcmludChmIueuoeeQhue9kemhte+8iOS7hemZkOacrOacui9TU0jpmqfpgZPvvInv
vJp7YWRtaW5fcGFnZV9saW5rKHJvdyl9IikKICAgICAgICBwcmludChmIlNTSCDpmqfpgZPlkb3k
u6TvvJpzc2ggLU4gLUwge1dFQl9QT1JUfToxMjcuMC4wLjE6e1dFQl9QT1JUfSByb290QDzmnI3l
iqHlmahJUD4iKQoKCmRlZiBwcmludF91c2VyKHJvdzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVf
c2VjcmV0OiBib29sID0gRmFsc2UpIC0+IE5vbmU6CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0
ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEgPSAi5LiN6ZmQ6YePIiBpZiBy
b3dbInF1b3RhX2J5dGVzIl0gPT0gMCBlbHNlIGZtdF9nYihyb3dbInF1b3RhX2J5dGVzIl0pCiAg
ICByZW1haW5pbmcgPSAi5LiN6ZmQ6YePIiBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMCBlbHNl
IGZtdF9nYihtYXgocm93WyJxdW90YV9ieXRlcyJdIC0gdXNlZCwgMCkpCiAgICBzdGF0ZSA9ICLl
kK/nlKgiCiAgICBpZiBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgc3RhdGUgPSAi5YGc55So
IgogICAgZWxpZiByb3dbInF1b3RhX2J5dGVzIl0gYW5kIHVzZWQgPj0gcm93WyJxdW90YV9ieXRl
cyJdOgogICAgICAgIHN0YXRlID0gIuW3sui2hemine+8iOS7heaPkOekuu+8iSIKICAgIHByb3Rv
Y29sX3BvcnRzID0gZiJIeXN0ZXJpYTIge3Jvd1sncG9ydCddfSIKICAgIGlmIHJvd1sidHVpY19w
b3J0Il0gYW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lOgogICAgICAgIHBy
b3RvY29sX3BvcnRzICs9IGYiIC8gVFVJQyB7cm93Wyd0dWljX3BvcnQnXX0iCiAgICBwcmludCgK
ICAgICAgICBmIntyb3dbJ2lkJ106PjN9ICB7cm93Wyd1c2VybmFtZSddOjwxNn0gIHsn566h55CG
5ZGYJyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn55So5oi3Jzo8NH0gICIKICAgICAgICBmIntz
dGF0ZTo8MTJ9ICDnq6/lj6Mge3Byb3RvY29sX3BvcnRzfSAg5LiK5LygIHtmbXRfZ2Iocm93Wyd1
cGxvYWRfYnl0ZXMnXSl9ICAiCiAgICAgICAgZiLkuIvovb0ge2ZtdF9nYihyb3dbJ2Rvd25sb2Fk
X2J5dGVzJ10pfSAg5bey55SoIHtmbXRfZ2IodXNlZCl9ICDlj6/nlKgge3JlbWFpbmluZ30gIOmZ
kOminSB7cXVvdGF9IgogICAgKQogICAgaWYgaW5jbHVkZV9zZWNyZXQ6CiAgICAgICAgcHJpbnQo
ZiIgICAgIOWNj+iuruWvhuegge+8mntyb3dbJ3Bhc3N3b3JkJ119IikKICAgICAgICBpZiByb3db
InR1aWNfcG9ydCJdIGFuZCBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZToKICAg
ICAgICAgICAgcHJpbnQoZiIgICAgIFRVSUMgVVVJRO+8mnt0dWljX3V1aWQocm93KX0iKQogICAg
ICAgIHByaW50KGYiICAgICDorqLpmIXvvJp7dXNlcl9saW5rKHJvdyl9IikKICAgICAgICBpZiBy
b3dbImlzX2FkbWluIl06CiAgICAgICAgICAgIHByaW50KGYiICAgICDnrqHnkIbnvZHpobXvvIjk
u4XpmZDmnKzmnLovU1NI6Zqn6YGT77yJ77yae2FkbWluX3BhZ2VfbGluayhyb3cpfSIpCiAgICAg
ICAgICAgIHByaW50KGYiICAgICBTU0gg6Zqn6YGT5ZG95Luk77yac3NoIC1OIC1MIHtXRUJfUE9S
VH06MTI3LjAuMC4xOntXRUJfUE9SVH0gcm9vdEA85pyN5Yqh5ZmoSVA+IikKCgpkZWYgY21kX2xp
c3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAt
PiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uKQogICAgcm93cyA9IGFsbF91c2Vycyhjb25u
KQogICAgaWYgbm90IHJvd3M6CiAgICAgICAgcHJpbnQoIui/mOayoeacieeUqOaIt+OAguesrOS4
gOS4quWIm+W7uueahOeUqOaIt+WwhuaIkOS4uueuoeeQhuWRmOOAgiIpCiAgICAgICAgcmV0dXJu
CiAgICBmb3Igcm93IGluIHJvd3M6CiAgICAgICAgcHJpbnRfdXNlcihyb3cpCiAgICB0b3RhbF91
cCA9IHN1bShyb3dbInVwbG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykKICAgIHRvdGFsX2Rv
d24gPSBzdW0ocm93WyJkb3dubG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykKICAgIHByaW50
KGYi5oC76K6h77ya55So5oi3IHtsZW4ocm93cyl977yM5LiK5LygIHtmbXRfZ2IodG90YWxfdXAp
fe+8jOS4i+i9vSB7Zm10X2diKHRvdGFsX2Rvd24pfe+8jOW3sueUqCB7Zm10X2diKHRvdGFsX3Vw
ICsgdG90YWxfZG93bil9IikKCgpkZWYgY21kX3Nob3coY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNv
bm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpLCBpbmNsdWRl
X3NlY3JldD1UcnVlKQoKCmRlZiBjbWRfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBh
cmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4s
IHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAg
ICBxdW90YV9ieXRlcyA9IHBhcnNlX3F1b3RhX2diKGFyZ3MucXVvdGFfZ2IpCiAgICBjb25uLmV4
ZWN1dGUoIlVQREFURSB1c2VycyBTRVQgcXVvdGFfYnl0ZXM9Pyx1cGRhdGVkX2F0PT8gV0hFUkUg
aWQ9PyIsIChxdW90YV9ieXRlcywgbm93X2lzbygpLCByb3dbImlkIl0pKQogICAgY29ubi5jb21t
aXQoKQogICAgdXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiBt
YXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCk6CiAgICAgICAgYXBwbHlfcnVudGltZShj
b25uKQogICAgZWxzZToKICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVu
Zm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAg
ICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBv
ciBOb25lKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNv
bm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpKQoKCmRlZiBj
bWRfcmVzZXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3Bh
Y2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJv
dyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAg
ICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9MCxkb3dubG9hZF9ieXRlcz0wLAog
ICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0X2Rvd25sb2FkX2NvdW50ZXI9MCx1
cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIiIiwKICAgICAgICAobm93X2lzbygpLCByb3dbImlkIl0p
LAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIGFy
Z3MudXNlcm5hbWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCk6CiAg
ICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBzeW5jX2NvdW50ZXJf
cnVsZXMoY29ubikKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgcHJpbnQo
ZiLlt7LmuIXpm7bnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOeahOS4iuS8oOWSjOS4i+i9vee0r+iu
oea1gemHj+OAgiIpCgoKZGVmIGNtZF90b2dnbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBh
cmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAgICBjb2xs
ZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFy
Z3MudXNlcm5hbWUpCiAgICByZWFzb24gPSAiIiBpZiBlbmFibGVkIGVsc2UgIm1hbnVhbCIKICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPT8sZGlzYWJs
ZWRfcmVhc29uPT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICgxIGlmIGVuYWJs
ZWQgZWxzZSAwLCByZWFzb24sIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICkKICAgIGNvbm4u
Y29tbWl0KCkKICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1Ob25lIGlmIGVu
YWJsZWQgZWxzZSB1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQogICAg
cHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3snsn5ZCv55SoJyBpZiBlbmFibGVkIGVs
c2UgJ+WBnOeUqCd944CCIikKCgpkZWYgY21kX2RlbGV0ZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlmIG5vdCBhcmdzLnll
czoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIoOmZpOeUqOaIt+S8muS9v+WFtuWHreaN
ruWSjOiuoumYheWkseaViO+8m+ivt+i/veWKoCAtLXllcyDnoa7orqTjgIIiKQogICAgY29sbGVj
dF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdz
LnVzZXJuYW1lKQogICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHN1Y2Nlc3NvciA9IGNv
bm4uZXhlY3V0ZSgiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgaWQ8Pj8gT1JERVIgQlkgaWQg
TElNSVQgMSIsIChyb3dbImlkIl0sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHN1Y2Nlc3NvciBp
cyBub3QgTm9uZToKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQ
REFURSB1c2VycyBTRVQgaXNfYWRtaW49MSxleHBpcmVzX2F0PScnLHVwZGF0ZWRfYXQ9PyBXSEVS
RSBpZD0/IiwKICAgICAgICAgICAgICAgIChub3dfaXNvKCksIHN1Y2Nlc3NvclsiaWQiXSksCiAg
ICAgICAgICAgICkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gdXNlcnMgV0hFUkUgaWQ9
PyIsIChyb3dbImlkIl0sKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5X3J1bnRpbWUoY29u
biwgcmVtb3ZlZF9wb3J0cz11c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUp
KQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3suWIoOmZpOOAgiIpCgoKZGVm
IGNtZF9yb3RhdGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1l
c3BhY2UsIGZpZWxkOiBzdHIpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRl
cj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICB2YWx1
ZSA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5leGVjdXRlKGYiVVBEQVRFIHVzZXJz
IFNFVCB7ZmllbGR9PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLCAodmFsdWUsIG5vd19pc28o
KSwgcm93WyJpZCJdKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIGlmIGZpZWxkID09ICJwYXNzd29y
ZCI6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgIHByaW50KGYi55So5oi3IHth
cmdzLnVzZXJuYW1lfSDnmoQgSHlzdGVyaWEyL1RVSUMg5a+G56CB5bey6L2u5o2i77yM5pen6IqC
54K556uL5Y2z5aSx5pWI44CCIikKICAgIGVsc2U6CiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlv
bnMoY29ubikKICAgICAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFtZX0g55qE6K6i6ZiF
5Luk54mM5bey6L2u5o2i77yM5pen6K6i6ZiFIFVSTCDnq4vljbPlpLHmlYjjgIIiKQogICAgcHJp
bnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSwgaW5jbHVkZV9zZWNyZXQ9VHJ1
ZSkKCgpkZWYgY21kX2NvbGxlY3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJn
cGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uKQoKCmRlZiBj
bWRfcmVuZGVyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVz
cGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAg
YXBwbHlfcnVudGltZShjb25uKQogICAgcHJpbnQoIueUqOaIt+mFjee9ruOAgeiuoumYheOAgeer
r+WPo+WSjOiuoeaVsOinhOWImeW3sumHjeaWsOeUn+aIkOOAgiIpCgoKZGVmIGNtZF9jbGVhbnVw
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4g
Tm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgZm9yIHJvdyBp
biBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3csIGlu
Y2x1ZGVfc3RhbGVfdHVpYz1UcnVlKToKICAgICAgICAgICAgZmlyZXdhbGxfY2xvc2UocG9ydCkK
ICAgIHJlbW92ZV9jb3VudGVyX3J1bGVzKCkKCgpkZWYgbWVhc3VyZV9zcGVlZHMoCiAgICByb3dz
OiBsaXN0W3NxbGl0ZTMuUm93XSwgbm93OiBmbG9hdCB8IE5vbmUgPSBOb25lCikgLT4gdHVwbGVb
aW50IHwgTm9uZSwgZGljdFtpbnQsIGludCB8IE5vbmVdXToKICAgICIiIkJ5dGVzIHBlciBzZWNv
bmQgb2YgdXBsb2FkIHBsdXMgZG93bmxvYWQgc2luY2UgdGhlIHByZXZpb3VzIHNhbXBsZS4iIiIK
ICAgIGdsb2JhbCBfc3BlZWRfc2FtcGxlCiAgICBtb21lbnQgPSB0aW1lLm1vbm90b25pYygpIGlm
IG5vdyBpcyBOb25lIGVsc2Ugbm93CiAgICBjdXJyZW50ID0gewogICAgICAgIGludChyb3dbImlk
Il0pOiBpbnQocm93WyJ1cGxvYWRfYnl0ZXMiXSkgKyBpbnQocm93WyJkb3dubG9hZF9ieXRlcyJd
KSBmb3Igcm93IGluIHJvd3MKICAgIH0KICAgIHBlcl91c2VyOiBkaWN0W2ludCwgaW50IHwgTm9u
ZV0gPSB7dXNlcl9pZDogTm9uZSBmb3IgdXNlcl9pZCBpbiBjdXJyZW50fQogICAgdG90YWw6IGlu
dCB8IE5vbmUgPSBOb25lCiAgICBpZiBfc3BlZWRfc2FtcGxlIGlzIG5vdCBOb25lOgogICAgICAg
IHByZXZpb3VzX2F0LCBwcmV2aW91cyA9IF9zcGVlZF9zYW1wbGUKICAgICAgICBlbGFwc2VkID0g
bW9tZW50IC0gcHJldmlvdXNfYXQKICAgICAgICBjb21tb24gPSBbdXNlcl9pZCBmb3IgdXNlcl9p
ZCBpbiBjdXJyZW50IGlmIHVzZXJfaWQgaW4gcHJldmlvdXNdCiAgICAgICAgaWYgZWxhcHNlZCA+
PSAwLjIgYW5kIGNvbW1vbjoKICAgICAgICAgICAgZGVsdGFzID0gW21heCgwLCBjdXJyZW50W3Vz
ZXJfaWRdIC0gcHJldmlvdXNbdXNlcl9pZF0pIGZvciB1c2VyX2lkIGluIGNvbW1vbl0KICAgICAg
ICAgICAgdG90YWwgPSBpbnQoc3VtKGRlbHRhcykgLyBlbGFwc2VkKQogICAgICAgICAgICBmb3Ig
dXNlcl9pZCwgZGVsdGEgaW4gemlwKGNvbW1vbiwgZGVsdGFzKToKICAgICAgICAgICAgICAgIHBl
cl91c2VyW3VzZXJfaWRdID0gaW50KGRlbHRhIC8gZWxhcHNlZCkKICAgIF9zcGVlZF9zYW1wbGUg
PSAobW9tZW50LCBjdXJyZW50KQogICAgcmV0dXJuIHRvdGFsLCBwZXJfdXNlcgoKCmRlZiByZWFk
X3NpbmdfYm94X3N0YXR1cygpIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgaWYgRFJZX1JVTjoK
ICAgICAgICByZXR1cm4geyJhY3RpdmVfc3RhdGUiOiAiZHJ5LXJ1biIsICJ1cHRpbWVfc2Vjb25k
cyI6IE5vbmUsICJhdmFpbGFibGUiOiBGYWxzZX0KICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cygi
c3lzdGVtY3RsIik6CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogInVua25vd24iLCAi
dXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICByZXN1bHQgPSBy
dW4oCiAgICAgICAgWwogICAgICAgICAgICAic3lzdGVtY3RsIiwKICAgICAgICAgICAgInNob3ci
LAogICAgICAgICAgICAiLXAiLAogICAgICAgICAgICAiQWN0aXZlU3RhdGUiLAogICAgICAgICAg
ICAiLXAiLAogICAgICAgICAgICAiQWN0aXZlRW50ZXJUaW1lc3RhbXBNb25vdG9uaWMiLAogICAg
ICAgICAgICAic2luZy1ib3giLAogICAgICAgIF0sCiAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAg
ICAgY2FwdHVyZT1UcnVlLAogICAgKQogICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAg
ICAgICByZXR1cm4geyJhY3RpdmVfc3RhdGUiOiAidW5rbm93biIsICJ1cHRpbWVfc2Vjb25kcyI6
IE5vbmUsICJhdmFpbGFibGUiOiBGYWxzZX0KICAgIHByb3BzOiBkaWN0W3N0ciwgc3RyXSA9IHt9
CiAgICBmb3IgbGluZSBpbiByZXN1bHQuc3Rkb3V0LnNwbGl0bGluZXMoKToKICAgICAgICBpZiAi
PSIgaW4gbGluZToKICAgICAgICAgICAgaywgdiA9IGxpbmUuc3BsaXQoIj0iLCAxKQogICAgICAg
ICAgICBwcm9wc1trLnN0cmlwKCldID0gdi5zdHJpcCgpCiAgICBhY3RpdmVfc3RhdGUgPSBwcm9w
cy5nZXQoIkFjdGl2ZVN0YXRlIiwgInVua25vd24iKSBvciAidW5rbm93biIKICAgIHVwdGltZV9z
ZWNvbmRzOiBpbnQgfCBOb25lID0gTm9uZQogICAgdHJ5OgogICAgICAgIGVudGVyX21vbm9fdXMg
PSBpbnQocHJvcHMuZ2V0KCJBY3RpdmVFbnRlclRpbWVzdGFtcE1vbm90b25pYyIsICIwIikgb3Ig
IjAiKQogICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgZW50ZXJfbW9ub191cyA9IDAKICAg
IGlmIGFjdGl2ZV9zdGF0ZSA9PSAiYWN0aXZlIiBhbmQgZW50ZXJfbW9ub191cyA+IDA6CiAgICAg
ICAgdXB0aW1lX3NlY29uZHMgPSBtYXgoMCwgaW50KHRpbWUubW9ub3RvbmljKCkgLSBlbnRlcl9t
b25vX3VzIC8gMV8wMDBfMDAwKSkKICAgIHJldHVybiB7CiAgICAgICAgImFjdGl2ZV9zdGF0ZSI6
IGFjdGl2ZV9zdGF0ZSwKICAgICAgICAidXB0aW1lX3NlY29uZHMiOiB1cHRpbWVfc2Vjb25kcywK
ICAgICAgICAiYXZhaWxhYmxlIjogVHJ1ZSwKICAgIH0KCgpkZWYgcmVhZF9jcHVfcGVyY2VudCgp
IC0+IGZsb2F0IHwgTm9uZToKICAgIGdsb2JhbCBfY3B1X3NhbXBsZQogICAgdHJ5OgogICAgICAg
IHdpdGggb3BlbigiL3Byb2Mvc3RhdCIsIGVuY29kaW5nPSJ1dGYtOCIpIGFzIGZoOgogICAgICAg
ICAgICBmaXJzdF9saW5lID0gZmgucmVhZGxpbmUoKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAg
ICAgcmV0dXJuIE5vbmUKICAgIHBhcnRzID0gZmlyc3RfbGluZS5zcGxpdCgpCiAgICBpZiBsZW4o
cGFydHMpIDwgNSBvciBwYXJ0c1swXSAhPSAiY3B1IjoKICAgICAgICByZXR1cm4gTm9uZQogICAg
dHJ5OgogICAgICAgIGZpZWxkcyA9IFtpbnQoeCkgZm9yIHggaW4gcGFydHNbMTpdXQogICAgZXhj
ZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIGlkbGUgPSBmaWVsZHNbM10g
KyAoZmllbGRzWzRdIGlmIGxlbihmaWVsZHMpID4gNCBlbHNlIDApCiAgICB0b3RhbCA9IHN1bShm
aWVsZHMpCiAgICBpZiBfY3B1X3NhbXBsZSBpcyBOb25lOgogICAgICAgIF9jcHVfc2FtcGxlID0g
KGlkbGUsIHRvdGFsKQogICAgICAgIHJldHVybiBOb25lCiAgICBwcmV2X2lkbGUsIHByZXZfdG90
YWwgPSBfY3B1X3NhbXBsZQogICAgX2NwdV9zYW1wbGUgPSAoaWRsZSwgdG90YWwpCiAgICB0b3Rh
bF9kZWx0YSA9IHRvdGFsIC0gcHJldl90b3RhbAogICAgaWRsZV9kZWx0YSA9IGlkbGUgLSBwcmV2
X2lkbGUKICAgIGlmIHRvdGFsX2RlbHRhIDw9IDA6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHBj
dCA9IG1heCgwLjAsIG1pbigxMDAuMCwgKDEuMCAtIGlkbGVfZGVsdGEgLyB0b3RhbF9kZWx0YSkg
KiAxMDAuMCkpCiAgICByZXR1cm4gcm91bmQocGN0LCAxKQoKCmRlZiByZWFkX21lbW9yeV9pbmZv
KCkgLT4gZGljdFtzdHIsIG9iamVjdF0gfCBOb25lOgogICAgdHJ5OgogICAgICAgIHRleHQgPSBQ
YXRoKCIvcHJvYy9tZW1pbmZvIikucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpCiAgICBleGNl
cHQgT1NFcnJvcjoKICAgICAgICByZXR1cm4gTm9uZQogICAgdmFsdWVzOiBkaWN0W3N0ciwgaW50
XSA9IHt9CiAgICBmb3IgbGluZSBpbiB0ZXh0LnNwbGl0bGluZXMoKToKICAgICAgICBpZiAiOiIg
bm90IGluIGxpbmU6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAga2V5LCByZXN0ID0gbGlu
ZS5zcGxpdCgiOiIsIDEpCiAgICAgICAgdG9rZW5zID0gcmVzdC5zcGxpdCgpCiAgICAgICAgaWYg
bm90IHRva2VuczoKICAgICAgICAgICAgY29udGludWUKICAgICAgICB0cnk6CiAgICAgICAgICAg
IHZhbHVlc1trZXkuc3RyaXAoKV0gPSBpbnQodG9rZW5zWzBdKSAqIDEwMjQKICAgICAgICBleGNl
cHQgVmFsdWVFcnJvcjoKICAgICAgICAgICAgY29udGludWUKICAgIHRvdGFsID0gdmFsdWVzLmdl
dCgiTWVtVG90YWwiKQogICAgYXZhaWxhYmxlID0gdmFsdWVzLmdldCgiTWVtQXZhaWxhYmxlIikK
ICAgIGlmIG5vdCB0b3RhbCBvciBhdmFpbGFibGUgaXMgTm9uZSBvciB0b3RhbCA8PSAwOgogICAg
ICAgIHJldHVybiBOb25lCiAgICB1c2VkID0gbWF4KDAsIHRvdGFsIC0gYXZhaWxhYmxlKQogICAg
cmV0dXJuIHsKICAgICAgICAidG90YWxfYnl0ZXMiOiB0b3RhbCwKICAgICAgICAidXNlZF9ieXRl
cyI6IHVzZWQsCiAgICAgICAgImF2YWlsYWJsZV9ieXRlcyI6IGF2YWlsYWJsZSwKICAgICAgICAi
cGVyY2VudCI6IHJvdW5kKHVzZWQgLyB0b3RhbCAqIDEwMC4wLCAxKSwKICAgIH0KCgpkZWYgcmVh
ZF9kaXNrX2luZm8oKSAtPiBkaWN0W3N0ciwgb2JqZWN0XSB8IE5vbmU6CiAgICB0cnk6CiAgICAg
ICAgdXNhZ2UgPSBzaHV0aWwuZGlza191c2FnZSgiLyIpCiAgICBleGNlcHQgT1NFcnJvcjoKICAg
ICAgICByZXR1cm4gTm9uZQogICAgcGVyY2VudCA9IHJvdW5kKHVzYWdlLnVzZWQgLyB1c2FnZS50
b3RhbCAqIDEwMC4wLCAxKSBpZiB1c2FnZS50b3RhbCA+IDAgZWxzZSAwLjAKICAgIHJldHVybiB7
CiAgICAgICAgInRvdGFsX2J5dGVzIjogdXNhZ2UudG90YWwsCiAgICAgICAgInVzZWRfYnl0ZXMi
OiB1c2FnZS51c2VkLAogICAgICAgICJmcmVlX2J5dGVzIjogdXNhZ2UuZnJlZSwKICAgICAgICAi
cGVyY2VudCI6IHBlcmNlbnQsCiAgICB9CgoKZGVmIHdlYl9zeXN0ZW1fcGF5bG9hZCgpIC0+IGRp
Y3Rbc3RyLCBvYmplY3RdOgogICAgcmV0dXJuIHsKICAgICAgICAic2luZ19ib3giOiByZWFkX3Np
bmdfYm94X3N0YXR1cygpLAogICAgICAgICJjcHVfcGVyY2VudCI6IHJlYWRfY3B1X3BlcmNlbnQo
KSwKICAgICAgICAibWVtb3J5IjogcmVhZF9tZW1vcnlfaW5mbygpLAogICAgICAgICJkaXNrIjog
cmVhZF9kaXNrX2luZm8oKSwKICAgICAgICAicmVmcmVzaGVkX2F0Ijogbm93X2lzbygpLAogICAg
fQoKCmRlZiB3ZWJfaGlzdG9yeV9wYXlsb2FkKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCAqLCBkYXlzOiBpbnQgPSAzMCwgdXNlcm5hbWU6IHN0ciA9ICIiCikgLT4gZGljdFtzdHIsIG9i
amVjdF06CiAgICBpZiBub3QgMSA8PSBkYXlzIDw9IERBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlT
OgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGYiZGF5cyDlv4XpobvmmK8gMSDl
iLAge0RBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTfSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAg
dG9kYXlfY24gPSB0b2RheV9jbl9zdHIoKQogICAgZW5kX2RhdGUgPSBkdC5kYXRlLmZyb21pc29m
b3JtYXQodG9kYXlfY24pCiAgICBzdGFydF9kYXRlID0gZW5kX2RhdGUgLSBkdC50aW1lZGVsdGEo
ZGF5cz1kYXlzIC0gMSkKICAgIHN0YXJ0X3N0ciA9IHN0YXJ0X2RhdGUuaXNvZm9ybWF0KCkKICAg
IGNsZWFuZWRfdXNlciA9IHVzZXJuYW1lLnN0cmlwKCkKICAgIGJ5X2RheTogZGljdFtzdHIsIHR1
cGxlW2ludCwgaW50XV0gPSB7fQogICAgaWYgY2xlYW5lZF91c2VyOgogICAgICAgIGlmIG5vdCBV
U0VSTkFNRV9SRS5mdWxsbWF0Y2goY2xlYW5lZF91c2VyKToKICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMCwgIueUqOaIt+WQjeagvOW8j+aXoOaViOOAgiIpCiAgICAgICAgdXNl
cl9yb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJTRUxFQ1QgaWQgRlJPTSB1c2VycyBX
SEVSRSB1c2VybmFtZT0/IiwgKGNsZWFuZWRfdXNlciwpCiAgICAgICAgKS5mZXRjaG9uZSgpCiAg
ICAgICAgaWYgdXNlcl9yb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDQwNCwgIueUqOaIt+S4jeWtmOWcqOOAgiIpCiAgICAgICAgcm93cyA9IGNvbm4uZXhlY3V0
ZSgKICAgICAgICAgICAgIiIiU0VMRUNUIGRheSwgdXBsb2FkX2J5dGVzLCBkb3dubG9hZF9ieXRl
cyBGUk9NIGRhaWx5X3VzYWdlCiAgICAgICAgICAgICAgIFdIRVJFIHVzZXJfaWQ9PyBBTkQgZGF5
Pj0/IEFORCBkYXk8PT8iIiIsCiAgICAgICAgICAgICh1c2VyX3Jvd1siaWQiXSwgc3RhcnRfc3Ry
LCB0b2RheV9jbiksCiAgICAgICAgKS5mZXRjaGFsbCgpCiAgICBlbHNlOgogICAgICAgIHJvd3Mg
PSBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIlNFTEVDVCBkYXksIENPQUxFU0NFKFNVTSh1
cGxvYWRfYnl0ZXMpLCAwKSBBUyB1cGxvYWRfYnl0ZXMsCiAgICAgICAgICAgICAgICAgICAgICBD
T0FMRVNDRShTVU0oZG93bmxvYWRfYnl0ZXMpLCAwKSBBUyBkb3dubG9hZF9ieXRlcwogICAgICAg
ICAgICAgICBGUk9NIGRhaWx5X3VzYWdlCiAgICAgICAgICAgICAgIFdIRVJFIGRheT49PyBBTkQg
ZGF5PD0/CiAgICAgICAgICAgICAgIEdST1VQIEJZIGRheSIiIiwKICAgICAgICAgICAgKHN0YXJ0
X3N0ciwgdG9kYXlfY24pLAogICAgICAgICkuZmV0Y2hhbGwoKQogICAgZm9yIHJvdyBpbiByb3dz
OgogICAgICAgIGJ5X2RheVtyb3dbImRheSJdXSA9IChpbnQocm93WyJ1cGxvYWRfYnl0ZXMiXSks
IGludChyb3dbImRvd25sb2FkX2J5dGVzIl0pKQogICAgc2VyaWVzOiBsaXN0W2RpY3Rbc3RyLCBv
YmplY3RdXSA9IFtdCiAgICB0b3RhbF91cCA9IDAKICAgIHRvdGFsX2Rvd24gPSAwCiAgICBmb3Ig
b2Zmc2V0IGluIHJhbmdlKGRheXMpOgogICAgICAgIGRheV9zdHIgPSAoc3RhcnRfZGF0ZSArIGR0
LnRpbWVkZWx0YShkYXlzPW9mZnNldCkpLmlzb2Zvcm1hdCgpCiAgICAgICAgdXAsIGRvd24gPSBi
eV9kYXkuZ2V0KGRheV9zdHIsICgwLCAwKSkKICAgICAgICB0b3RhbF91cCArPSB1cAogICAgICAg
IHRvdGFsX2Rvd24gKz0gZG93bgogICAgICAgIHNlcmllcy5hcHBlbmQoewogICAgICAgICAgICAi
ZGF5IjogZGF5X3N0ciwKICAgICAgICAgICAgInVwbG9hZF9ieXRlcyI6IHVwLAogICAgICAgICAg
ICAiZG93bmxvYWRfYnl0ZXMiOiBkb3duLAogICAgICAgICAgICAidXNlZF9ieXRlcyI6IHVwICsg
ZG93biwKICAgICAgICB9KQogICAgcmV0dXJuIHsKICAgICAgICAiZGF5cyI6IGRheXMsCiAgICAg
ICAgInVzZXJuYW1lIjogY2xlYW5lZF91c2VyLAogICAgICAgICJ0b2RheV9jbiI6IHRvZGF5X2Nu
LAogICAgICAgICJ0b3RhbF91cGxvYWRfYnl0ZXMiOiB0b3RhbF91cCwKICAgICAgICAidG90YWxf
ZG93bmxvYWRfYnl0ZXMiOiB0b3RhbF9kb3duLAogICAgICAgICJ0b3RhbF91c2VkX2J5dGVzIjog
dG90YWxfdXAgKyB0b3RhbF9kb3duLAogICAgICAgICJzZXJpZXMiOiBzZXJpZXMsCiAgICB9CgoK
ZGVmIHdlYl91c2VyX3BheWxvYWQoCiAgICByb3c6IHNxbGl0ZTMuUm93LAogICAgZXZlcnlvbmU6
IGxpc3Rbc3FsaXRlMy5Sb3ddLAogICAgbW9udGhseV9xdW90YTogaW50LAogICAgc3BlZWRfYnBz
OiBpbnQgfCBOb25lID0gTm9uZSwKKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHVzZWQgPSBy
b3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBxdW90YSA9IHJv
d1sicXVvdGFfYnl0ZXMiXQogICAgZGlzcGxheSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2
ZXJ5b25lLCBtb250aGx5X3F1b3RhKQogICAgYWNjZXNzX3N0YWNrLCBsYXN0X2FjY2Vzc19zdGFj
ayA9IGdldF91c2VyX2FjY2Vzc19zdGFjayhpbnQocm93WyJpZCJdKSkKICAgIGRpcmVjdF9ncm91
cHNfcmF3ID0gKAogICAgICAgIHJvd1siZGlyZWN0X3J1bGVfZ3JvdXBzIl0KICAgICAgICBpZiAi
ZGlyZWN0X3J1bGVfZ3JvdXBzIiBpbiByb3cua2V5cygpCiAgICAgICAgZWxzZSBERUZBVUxUX1VT
RVJfRElSRUNUX1JVTEVfR1JPVVBTX0pTT04KICAgICkKICAgIHJldHVybiB7CiAgICAgICAgInVz
ZXJuYW1lIjogcm93WyJ1c2VybmFtZSJdLAogICAgICAgICJpc19hZG1pbiI6IGJvb2wocm93WyJp
c19hZG1pbiJdKSwKICAgICAgICAiZW5hYmxlZCI6IGJvb2wocm93WyJlbmFibGVkIl0pLAogICAg
ICAgICJkaXNhYmxlZF9yZWFzb24iOiByb3dbImRpc2FibGVkX3JlYXNvbiJdLAogICAgICAgICJu
b3RlIjogcm93WyJub3RlIl0sCiAgICAgICAgImV4cGlyZXNfYXQiOiAiIiBpZiByb3dbImlzX2Fk
bWluIl0gZWxzZSByb3dbImV4cGlyZXNfYXQiXSwKICAgICAgICAic3ViX21vZGUiOiByb3dbInN1
Yl9tb2RlIl0sCiAgICAgICAgImRpcmVjdF9ydWxlX2dyb3VwcyI6IHBhcnNlX3VzZXJfZGlyZWN0
X3J1bGVfZ3JvdXBzKGRpcmVjdF9ncm91cHNfcmF3KSwKICAgICAgICAiYWNjZXNzX3N0YWNrIjog
YWNjZXNzX3N0YWNrLAogICAgICAgICJsYXN0X2FjY2Vzc19zdGFjayI6IGxhc3RfYWNjZXNzX3N0
YWNrLAogICAgICAgICJoeXN0ZXJpYTJfcG9ydCI6IHJvd1sicG9ydCJdLAogICAgICAgICJ0dWlj
X3BvcnQiOiByb3dbInR1aWNfcG9ydCJdLAogICAgICAgICJ1cGxvYWRfYnl0ZXMiOiByb3dbInVw
bG9hZF9ieXRlcyJdLAogICAgICAgICJkb3dubG9hZF9ieXRlcyI6IHJvd1siZG93bmxvYWRfYnl0
ZXMiXSwKICAgICAgICAidXNlZF9ieXRlcyI6IHVzZWQsCiAgICAgICAgInF1b3RhX2J5dGVzIjog
cXVvdGEsCiAgICAgICAgInJlbWFpbmluZ19ieXRlcyI6IG1heChxdW90YSAtIHVzZWQsIDApIGlm
IHF1b3RhIGVsc2UgMCwKICAgICAgICAicXVvdGFfZ2IiOiByb3VuZChxdW90YSAvIEdJQiwgNiks
CiAgICAgICAgImRpc3BsYXlfdXNlZF9ieXRlcyI6IGRpc3BsYXlbInVzZWRfYnl0ZXMiXSwKICAg
ICAgICAiZGlzcGxheV90b3RhbF9ieXRlcyI6IGRpc3BsYXlbInRvdGFsX2J5dGVzIl0sCiAgICAg
ICAgImRpc3BsYXlfcmVtYWluaW5nX2J5dGVzIjogZGlzcGxheVsicmVtYWluaW5nX2J5dGVzIl0s
CiAgICAgICAgInVzZXNfc2VydmVyX3F1b3RhIjogZGlzcGxheVsidXNlc19zZXJ2ZXJfcXVvdGEi
XSwKICAgICAgICAic3BlZWRfYnBzIjogc3BlZWRfYnBzLAogICAgICAgICJzdWJzY3JpcHRpb24i
OiB1c2VyX2xpbmsocm93KSwKICAgIH0KCgpkZWYgd2ViX3VzZXJzX3BheWxvYWQoY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uLCBhZG1pbjogc3FsaXRlMy5Sb3cpIC0+IGRpY3Rbc3RyLCBvYmplY3Rd
OgogICAgIyBUaGUgcGFnZSBwb2xscyBvbmNlIGEgc2Vjb25kLiBLZWVwIGNvdW50ZXJzIGN1cnJl
bnQgd2l0aG91dCByZXdyaXRpbmcKICAgICMgZXZlcnkgc3Vic2NyaXB0aW9uIGZpbGUgb3IgcnVu
bmluZyBwb2xpY3kgcmVsb2Fkcy4KICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNl
LCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgIHJvd3MgPSBhbGxfdXNlcnMoY29ubikKICAgIHRv
dGFsX3NwZWVkLCBzcGVlZHMgPSBtZWFzdXJlX3NwZWVkcyhyb3dzKQogICAgbW9udGhseV9xdW90
YSA9IHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm4pCiAgICB0b3RhbF91cCA9IHN1bShyb3dbInVw
bG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykKICAgIHRvdGFsX2Rvd24gPSBzdW0ocm93WyJk
b3dubG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykKICAgIHRvdGFsX3VzZWQgPSB0b3RhbF91
cCArIHRvdGFsX2Rvd24KICAgIHJldHVybiB7CiAgICAgICAgImFkbWluIjogYWRtaW5bInVzZXJu
YW1lIl0sCiAgICAgICAgInJlZnJlc2hlZF9hdCI6IG5vd19pc28oKSwKICAgICAgICAidG9kYXlf
Y24iOiB0b2RheV9jbl9zdHIoKSwKICAgICAgICAidHJhZmZpY19tb250aCI6IGN1cnJlbnRfYmls
bGluZ19jeWNsZShjb25uKSwKICAgICAgICAiYmlsbGluZ19yZXNldF9kYXkiOiBiaWxsaW5nX3Jl
c2V0X2RheShjb25uKSwKICAgICAgICAiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEiOiBhdXRvX2Rp
c2FibGVfb3Zlcl9xdW90YShjb25uKSwKICAgICAgICAic2VydmVyX21vbnRobHlfcXVvdGFfYnl0
ZXMiOiBtb250aGx5X3F1b3RhLAogICAgICAgICJzZXJ2ZXJfbW9udGhseV9xdW90YV90YiI6IHJv
dW5kKG1vbnRobHlfcXVvdGEgLyBUSUIsIDYpLAogICAgICAgICJzZXJ2ZXJfbW9udGhseV9yZW1h
aW5pbmdfYnl0ZXMiOiBtYXgobW9udGhseV9xdW90YSAtIHRvdGFsX3VzZWQsIDApLAogICAgICAg
ICJ0b3RhbHMiOiB7CiAgICAgICAgICAgICJ1c2VyX2NvdW50IjogbGVuKHJvd3MpLAogICAgICAg
ICAgICAidXBsb2FkX2J5dGVzIjogdG90YWxfdXAsCiAgICAgICAgICAgICJkb3dubG9hZF9ieXRl
cyI6IHRvdGFsX2Rvd24sCiAgICAgICAgICAgICJ1c2VkX2J5dGVzIjogdG90YWxfdXNlZCwKICAg
ICAgICAgICAgInNwZWVkX2JwcyI6IHRvdGFsX3NwZWVkLAogICAgICAgIH0sCiAgICAgICAgInVz
ZXJzIjogWwogICAgICAgICAgICB3ZWJfdXNlcl9wYXlsb2FkKHJvdywgcm93cywgbW9udGhseV9x
dW90YSwgc3BlZWRzLmdldChpbnQocm93WyJpZCJdKSkpCiAgICAgICAgICAgIGZvciByb3cgaW4g
cm93cwogICAgICAgIF0sCiAgICB9CgoKY2xhc3MgU2JVc2VyV2ViU2VydmVyKGh0dHAuc2VydmVy
LlRocmVhZGluZ0hUVFBTZXJ2ZXIpOgogICAgYWxsb3dfcmV1c2VfYWRkcmVzcyA9IFRydWUKICAg
IGRhZW1vbl90aHJlYWRzID0gVHJ1ZQoKCmNsYXNzIEFkbWluV2ViSGFuZGxlcihodHRwLnNlcnZl
ci5CYXNlSFRUUFJlcXVlc3RIYW5kbGVyKToKICAgIHNlcnZlcl92ZXJzaW9uID0gInNiLXVzZXIt
YWRtaW4iCiAgICBzeXNfdmVyc2lvbiA9ICIiCiAgICBtYXhfYm9keV9ieXRlcyA9IDY1NTM2CiAg
ICBzdWJfcm91dGVfcmUgPSByZS5jb21waWxlKAogICAgICAgIHIiXi91c2VyLyhbYS1mMC05XXs2
NH0pLyhjbGFzaC1jYW1wdXMtZnJlZXxwcm94aWVzfGRpcmVjdC1ydWxlcykkIgogICAgKQogICAg
YWRtaW5fcm91dGVfcmUgPSByZS5jb21waWxlKAogICAgICAgIHIiXi9hZG1pbig/Oi8oYXBpKD86
Ly4qKT8pKT8vPyQiCiAgICApCiAgICBwcm94eV9oZWFkZXJzID0gKCJYLUZvcndhcmRlZC1Gb3Ii
LCAiWC1SZWFsLUlQIiwgIkZvcndhcmRlZCIpCgogICAgZGVmIGxvZ19tZXNzYWdlKHNlbGYsIF9m
b3JtYXQ6IHN0ciwgKl9hcmdzOiBvYmplY3QpIC0+IE5vbmU6CiAgICAgICAgIyBVUkwgcGF0aHMg
Y29udGFpbiBhZG1pbmlzdHJhdG9yIGNyZWRlbnRpYWxzLiBOZXZlciBjb3B5IHRoZW0gdG8gbG9n
cy4KICAgICAgICByZXR1cm4KCiAgICBkZWYgX3NlY3VyaXR5X2hlYWRlcnMoc2VsZikgLT4gTm9u
ZToKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJDYWNoZS1Db250cm9sIiwgIm5vLXN0b3JlLCBt
YXgtYWdlPTAiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlByYWdtYSIsICJuby1jYWNoZSIp
CiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiUmVmZXJyZXItUG9saWN5IiwgIm5vLXJlZmVycmVy
IikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJYLUNvbnRlbnQtVHlwZS1PcHRpb25zIiwgIm5v
c25pZmYiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlgtRnJhbWUtT3B0aW9ucyIsICJERU5Z
IikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKAogICAgICAgICAgICAiQ29udGVudC1TZWN1cml0
eS1Qb2xpY3kiLAogICAgICAgICAgICAiZGVmYXVsdC1zcmMgJ25vbmUnOyBzY3JpcHQtc3JjICd1
bnNhZmUtaW5saW5lJzsgc3R5bGUtc3JjICd1bnNhZmUtaW5saW5lJzsgIgogICAgICAgICAgICAi
Y29ubmVjdC1zcmMgJ3NlbGYnOyBpbWctc3JjICdzZWxmJyBkYXRhOjsgYmFzZS11cmkgJ25vbmUn
OyBmb3JtLWFjdGlvbiAnc2VsZic7ICIKICAgICAgICAgICAgImZyYW1lLWFuY2VzdG9ycyAnbm9u
ZSciLAogICAgICAgICkKCiAgICBkZWYgX3NlbmRfYnl0ZXMoCiAgICAgICAgc2VsZiwKICAgICAg
ICBzdGF0dXM6IGludCwKICAgICAgICBib2R5OiBieXRlcywKICAgICAgICBjb250ZW50X3R5cGU6
IHN0ciwKICAgICAgICBoZWFkZXJzOiBkaWN0W3N0ciwgc3RyXSB8IE5vbmUgPSBOb25lLAogICAg
KSAtPiBOb25lOgogICAgICAgIHNlbGYuc2VuZF9yZXNwb25zZShzdGF0dXMpCiAgICAgICAgc2Vs
Zi5fc2VjdXJpdHlfaGVhZGVycygpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ29udGVudC1U
eXBlIiwgY29udGVudF90eXBlKQogICAgICAgIGZvciBuYW1lLCB2YWx1ZSBpbiAoaGVhZGVycyBv
ciB7fSkuaXRlbXMoKToKICAgICAgICAgICAgc2VsZi5zZW5kX2hlYWRlcihuYW1lLCB2YWx1ZSkK
ICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJDb250ZW50LUxlbmd0aCIsIHN0cihsZW4oYm9keSkp
KQogICAgICAgIHNlbGYuZW5kX2hlYWRlcnMoKQogICAgICAgIHNlbGYud2ZpbGUud3JpdGUoYm9k
eSkKCiAgICBkZWYgX3NlbmRfanNvbihzZWxmLCBzdGF0dXM6IGludCwgcGF5bG9hZDogZGljdFtz
dHIsIG9iamVjdF0pIC0+IE5vbmU6CiAgICAgICAgYm9keSA9IGpzb24uZHVtcHMocGF5bG9hZCwg
ZW5zdXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLmVuY29kZSgidXRmLTgi
KQogICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoc3RhdHVzLCBib2R5LCAiYXBwbGljYXRpb24vanNv
bjsgY2hhcnNldD11dGYtOCIpCgogICAgZGVmIF9lcnJvcihzZWxmLCBzdGF0dXM6IGludCwgbWVz
c2FnZTogc3RyKSAtPiBOb25lOgogICAgICAgIHNlbGYuX3NlbmRfanNvbihzdGF0dXMsIHsiZXJy
b3IiOiBtZXNzYWdlfSkKCiAgICBkZWYgX3JvdXRlKHNlbGYpIC0+IHR1cGxlW3N0ciB8IE5vbmUs
IHN0cl06CiAgICAgICAgcGF0aCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnBh
dGgKICAgICAgICBzdWJfbWF0Y2ggPSBzZWxmLnN1Yl9yb3V0ZV9yZS5mdWxsbWF0Y2gocGF0aCkK
ICAgICAgICBpZiBzdWJfbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBzdWJf
bWF0Y2guZ3JvdXAoMSksIHN1Yl9tYXRjaC5ncm91cCgyKQogICAgICAgIGlmIHBhdGggPT0gIi8i
OgogICAgICAgICAgICByZXR1cm4gTm9uZSwgInJlZGlyZWN0X2FkbWluIgogICAgICAgIGFkbWlu
X21hdGNoID0gc2VsZi5hZG1pbl9yb3V0ZV9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBpZiBh
ZG1pbl9tYXRjaCBpcyBub3QgTm9uZToKICAgICAgICAgICAgcmV0dXJuIE5vbmUsIGFkbWluX21h
dGNoLmdyb3VwKDEpIG9yICJwYWdlIgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQs
ICLpobXpnaLmiJbmjqXlj6PkuI3lrZjlnKjjgIIiKQoKICAgIGRlZiBfcmVxdWlyZV9sb2NhbF90
dW5uZWwoc2VsZikgLT4gTm9uZToKICAgICAgICBjbGllbnRfaXAgPSAoc2VsZi5jbGllbnRfYWRk
cmVzc1swXSBvciAiIikgaWYgc2VsZi5jbGllbnRfYWRkcmVzcyBlbHNlICIiCiAgICAgICAgaWYg
Y2xpZW50X2lwIG5vdCBpbiB7IjEyNy4wLjAuMSIsICI6OjEiLCAiOjpmZmZmOjEyNy4wLjAuMSJ9
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi566h55CG5ZCO5Y+w5LuF
5YWB6K646YCa6L+H5pys5py65oiWIFNTSCDpmqfpgZPorr/pl67jgIIiKQogICAgICAgIGZvciBo
ZWFkZXIgaW4gc2VsZi5wcm94eV9oZWFkZXJzOgogICAgICAgICAgICBpZiBzZWxmLmhlYWRlcnMu
Z2V0KGhlYWRlcik6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi
56aB5q2i6YCa6L+H5YWs572R5Y+N5ZCR5Luj55CG6K6/6Zeu566h55CG5ZCO5Y+w77yM6K+35L2/
55SoIFNTSCDpmqfpgZPnm7Tov54gMTI3LjAuMC4xOjE4MDgxL2FkbWlu44CCIikKCiAgICBkZWYg
X2xvY2FsX2FkbWluKHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3FsaXRlMy5S
b3c6CiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJF
IGlzX2FkbWluPTEgT1JERVIgQlkgaWQgTElNSVQgMSIpLmZldGNob25lKCkKICAgICAgICBpZiBy
b3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDUwMywgIuWwmuac
quWIm+W7uueuoeeQhuWRmOi0puWPt++8jOivt+WFiOWcqOacjeWKoeWZqOi/kOihjCBzYi11c2Vy
IGFkZCBhZG1pbiAw44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAgZGVmIF9hdXRoZW50aWNh
dGVfc3Vic2NyaXB0aW9uKHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9rZW46IHN0
cikgLT4gc3FsaXRlMy5Sb3c6CiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBG
Uk9NIHVzZXJzIFdIRVJFIHRva2VuPT8iLCAodG9rZW4sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlm
IHJvdyBpcyBOb25lIG9yIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMywgIuiuoumYheS7pOeJjOaXoOaViOaIlueUqOaIt+W3suWBnOeUqOOA
giIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfanNvbl9ib2R5KHNlbGYpIC0+IGRpY3Rb
c3RyLCBvYmplY3RdOgogICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAg
ICAgcmF3X2xlbmd0aCA9IHNlbGYuaGVhZGVycy5nZXQoIkNvbnRlbnQtTGVuZ3RoIikKICAgICAg
ICB0cnk6CiAgICAgICAgICAgIGxlbmd0aCA9IGludChyYXdfbGVuZ3RoIG9yICIiKQogICAgICAg
IGV4Y2VwdCBWYWx1ZUVycm9yIGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDQwMCwgIuivt+axgumVv+W6puaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAgaWYgbGVu
Z3RoIDwgMCBvciBsZW5ndGggPiBzZWxmLm1heF9ib2R5X2J5dGVzOgogICAgICAgICAgICByYWlz
ZSBXZWJSZXF1ZXN0RXJyb3IoNDEzLCAi6K+35rGC5YaF5a656L+H5aSn44CCIikKICAgICAgICB0
cnk6CiAgICAgICAgICAgIGRhdGEgPSBqc29uLmxvYWRzKHNlbGYucmZpbGUucmVhZChsZW5ndGgp
KQogICAgICAgIGV4Y2VwdCAoanNvbi5KU09ORGVjb2RlRXJyb3IsIFVuaWNvZGVEZWNvZGVFcnJv
cikgYXMgZXhjOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNPTiDl
hoXlrrnml6DmlYjjgIIiKSBmcm9tIGV4YwogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGRhdGEs
IGRpY3QpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNPTiDpobbl
sYLlv4XpobvmmK/lr7nosaHjgIIiKQogICAgICAgIHJldHVybiBkYXRhCgogICAgZGVmIF9yZXF1
aXJlX3dyaXRlX2hlYWRlcnMoc2VsZikgLT4gTm9uZToKICAgICAgICBpZiBzZWxmLmhlYWRlcnMu
Z2V0KCJYLVNCLUFkbWluIikgIT0gIjEiOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNDAzLCAi57y65bCR566h55CG5pON5L2c56Gu6K6k5qCH5aS044CCIikKICAgICAgICBpZiBu
b3Qgc2VsZi5oZWFkZXJzLmdldCgiQ29udGVudC1UeXBlIiwgIiIpLmxvd2VyKCkuc3RhcnRzd2l0
aCgiYXBwbGljYXRpb24vanNvbiIpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDE1LCAi6K+35rGC5YaF5a655b+F6aG75pivIEpTT07jgIIiKQoKICAgIEBjb250ZXh0bGliLmNv
bnRleHRtYW5hZ2VyCiAgICBkZWYgX2FkbWluX2Nvbm5lY3Rpb24oc2VsZik6CiAgICAgICAgc2Vs
Zi5fcmVxdWlyZV9sb2NhbF90dW5uZWwoKQogICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAg
ICAgICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAg
ICAgICAgICAgICAgIHlpZWxkIGNvbm4sIHNlbGYuX2xvY2FsX2FkbWluKGNvbm4pCgogICAgQGNv
bnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5fcmVhZG9ubHlfY29ubmVjdGlv
bihzZWxmKToKICAgICAgICBzZWxmLl9yZXF1aXJlX2xvY2FsX3R1bm5lbCgpCiAgICAgICAgd2l0
aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdF9yZWFkb25seSgpKSBhcyBjb25uOgogICAgICAg
ICAgICB5aWVsZCBjb25uLCBzZWxmLl9sb2NhbF9hZG1pbihjb25uKQoKICAgIEBzdGF0aWNtZXRo
b2QKICAgIGRlZiBfcXVpZXRfY2FsbChmdW5jdGlvbiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsICpleHRyYTogb2JqZWN0KSAtPiBOb25lOgogICAg
ICAgIHdpdGggY29udGV4dGxpYi5yZWRpcmVjdF9zdGRvdXQoaW8uU3RyaW5nSU8oKSk6CiAgICAg
ICAgICAgIGZ1bmN0aW9uKGNvbm4sIGFyZ3MsICpleHRyYSkKCiAgICBAc3RhdGljbWV0aG9kCiAg
ICBkZWYgX3dlYl91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikg
LT4gc3FsaXRlMy5Sb3c6CiAgICAgICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaCh1c2Vy
bmFtZSk6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3m
oLzlvI/ml6DmlYjjgIIiKQogICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJP
TSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCkKICAgICAg
ICBpZiByb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwg
IueUqOaIt+S4jeWtmOWcqOOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfZGlzcGF0
Y2goc2VsZikgLT4gTm9uZToKICAgICAgICB0b2tlbiwgcmVzb3VyY2UgPSBzZWxmLl9yb3V0ZSgp
CiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSBpbiB7ImNsYXNo
LWNhbXB1cy1mcmVlIiwgInByb3hpZXMifToKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2so
KToKICAgICAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMg
Y29ubjoKICAgICAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl9hdXRoZW50aWNhdGVfc3Vic2Ny
aXB0aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29u
biwgcmVuZGVyPVRydWUsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgICAg
IHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBpZD0/IiwgKHJv
d1siaWQiXSwpKS5mZXRjaG9uZSgpCiAgICAgICAgICAgICAgICAgICAgZXZlcnlvbmUgPSBhbGxf
dXNlcnMoY29ubikKICAgICAgICAgICAgICAgICAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21v
bnRobHlfcXVvdGEoY29ubikKICAgICAgICAgICAgICAgICAgICB0YXJnZXQgPSBVU0VSU19ESVIg
LyB0b2tlbiAvIHJlc291cmNlCiAgICAgICAgICAgICAgICAgICAgaWYgbm90IHRhcmdldC5pc19m
aWxlKCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQs
ICLorqLpmIXmlofku7bkuI3lrZjlnKjvvIzor7fov5DooYwgc2ItdXNlciByZW5kZXLjgIIiKQog
ICAgICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoCiAgICAgICAgICAgICAgICAgICAg
ICAgIDIwMCwKICAgICAgICAgICAgICAgICAgICAgICAgdGFyZ2V0LnJlYWRfYnl0ZXMoKSwKICAg
ICAgICAgICAgICAgICAgICAgICAgInRleHQveWFtbDsgY2hhcnNldD11dGYtOCIsCiAgICAgICAg
ICAgICAgICAgICAgICAgIHsKICAgICAgICAgICAgICAgICAgICAgICAgICAgICJTdWJzY3JpcHRp
b24tVXNlcmluZm8iOiBzdWJzY3JpcHRpb25fdXNlcmluZm9faGVhZGVyKAogICAgICAgICAgICAg
ICAgICAgICAgICAgICAgICAgIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEKICAgICAgICAg
ICAgICAgICAgICAgICAgICAgICksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAiUHJvZmls
ZS1VcGRhdGUtSW50ZXJ2YWwiOiAiMSIsCiAgICAgICAgICAgICAgICAgICAgICAgIH0sCiAgICAg
ICAgICAgICAgICAgICAgKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21t
YW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAiZGlyZWN0LXJ1bGVzIjoKICAgICAgICAgICAg
d2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdF9yZWFkb25seSgpKSBhcyBjb25uOgogICAg
ICAgICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlwdGlvbihjb25uLCB0
b2tlbikKICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJlbmRlcl91c2VyX2RpcmVjdF9ydWxl
c195YW1sKGNvbm4sIHJvdykuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNlbGYuX3NlbmRf
Ynl0ZXMoMjAwLCB5YW1sX2JvZHksICJ0ZXh0L3lhbWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAg
ICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJj
ZSA9PSAicmVkaXJlY3RfYWRtaW4iOgogICAgICAgICAgICBzZWxmLl9yZXF1aXJlX2xvY2FsX3R1
bm5lbCgpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMzAyLCBiIiIsICJ0ZXh0L3BsYWlu
OyBjaGFyc2V0PXV0Zi04IiwgeyJMb2NhdGlvbiI6ICIvYWRtaW4ifSkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInBh
Z2UiOgogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKToKICAgICAgICAg
ICAgICAgIGlmIG5vdCBBRE1JTl9QQUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgICAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLnrqHnkIblkZjpobXpnaLlsJrmnKrlrono
o4XjgIIiKQogICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygyMDAsIEFETUlOX1BBR0Vf
UEFUSC5yZWFkX2J5dGVzKCksICJ0ZXh0L2h0bWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAg
ICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9zeXN0ZW0iIGFuZCBzZWxmLmNv
bW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29u
bmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IHdlYl9zeXN0ZW1fcGF5bG9hZCgp
CiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJl
dHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2hpc3RvcnkiIGFuZCBzZWxmLmNvbW1h
bmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHBhcmFtcyA9IHVybGxpYi5wYXJzZS5wYXJzZV9xcygK
ICAgICAgICAgICAgICAgIHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnF1ZXJ5LCBr
ZWVwX2JsYW5rX3ZhbHVlcz1UcnVlCiAgICAgICAgICAgICkKICAgICAgICAgICAgcmF3X2RheXMg
PSBwYXJhbXMuZ2V0KCJkYXlzIiwgWyIzMCJdKVswXS5zdHJpcCgpCiAgICAgICAgICAgIGlmIG5v
dCByYXdfZGF5czoKICAgICAgICAgICAgICAgIGRheXMgPSAzMAogICAgICAgICAgICBlbGlmIHJh
d19kYXlzLmlzZGlnaXQoKToKICAgICAgICAgICAgICAgIGRheXMgPSBpbnQocmF3X2RheXMpCiAg
ICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoCiAg
ICAgICAgICAgICAgICAgICAgNDAwLCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlMWV9VU0FH
RV9SRVRFTlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw44CCIgogICAgICAgICAgICAgICAgKQog
ICAgICAgICAgICB1c2VybmFtZSA9IHBhcmFtcy5nZXQoInVzZXJuYW1lIiwgWyIiXSlbMF0KICAg
ICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKCkgYXMgKGNvbm4s
IF9hZG1pbik6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gd2ViX2hpc3RvcnlfcGF5bG9hZChj
b25uLCBkYXlzPWRheXMsIHVzZXJuYW1lPXVzZXJuYW1lKQogICAgICAgICAgICBzZWxmLl9zZW5k
X2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3Vy
Y2UgPT0gImFwaS9kaXJlY3QtcnVsZXMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAg
ICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29ubmVjdGlvbigpIGFzIChjb25uLCBf
YWRtaW4pOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IGRpcmVjdF9ydWxlc19hcGlfcGF5bG9h
ZChjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAg
ICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9kaXJlY3QtcnVsZXMiIGFu
ZCBzZWxmLmNvbW1hbmQgPT0gIlBVVCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2Jv
ZHkoKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwg
X2FkbWluKToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSBzYXZlX2RpcmVjdF9ydWxlc19jb25m
aWcoY29ubiwgZGF0YSkKICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4p
CiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJl
dHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3VzZXJzIiBhbmQgc2VsZi5jb21tYW5k
ID09ICJHRVQiOgogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAo
Y29ubiwgYWRtaW4pOgogICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgd2ViX3Vz
ZXJzX3BheWxvYWQoY29ubiwgYWRtaW4pKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYg
cmVzb3VyY2UgPT0gImFwaS91c2VycyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAg
ICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICB1c2VybmFtZSA9IGRh
dGEuZ2V0KCJ1c2VybmFtZSIpCiAgICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3Rh
X2diIikKICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UodXNlcm5hbWUsIHN0cikgb3Igbm90
IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaCh1c2VybmFtZSk6CiAgICAgICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDAwLCAi55So5oi35ZCN5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X
44CB5LiL5YiS57q/5ZKM6L+e5a2X56ym77yM6ZW/5bqmIDEtMzLjgIIiKQogICAgICAgICAgICBp
ZiBpc2luc3RhbmNlKHF1b3RhX2diLCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV9nYiwg
KHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9y
KDQwMCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAg
ICAgICAgICAgIG5vdGUgPSBwYXJzZV9ub3RlKGRhdGEuZ2V0KCJub3RlIiwgIiIpKSBpZiAibm90
ZSIgaW4gZGF0YSBlbHNlICIiCiAgICAgICAgICAgIGV4cGlyZXNfYXQgPSBwYXJzZV9leHBpcmVz
X2F0KGRhdGEuZ2V0KCJleHBpcmVzX2F0IiwgIiIpKSBpZiAiZXhwaXJlc19hdCIgaW4gZGF0YSBl
bHNlICIiCiAgICAgICAgICAgIHN1Yl9tb2RlID0gcGFyc2Vfc3ViX21vZGUoZGF0YS5nZXQoInN1
Yl9tb2RlIiwgImNhbXB1cyIpKSBpZiAic3ViX21vZGUiIGluIGRhdGEgZWxzZSAiY2FtcHVzIgog
ICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWlu
KToKICAgICAgICAgICAgICAgIGlmIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIDEgRlJPTSB1c2VycyBX
SEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCk6CiAgICAgICAgICAgICAg
ICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwOSwgIueUqOaIt+W3suWtmOWcqOOAgiIpCiAg
ICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKAogICAgICAgICAgICAgICAgICAgIGNtZF9h
ZGQsCiAgICAgICAgICAgICAgICAgICAgY29ubiwKICAgICAgICAgICAgICAgICAgICBhcmdwYXJz
ZS5OYW1lc3BhY2UoCiAgICAgICAgICAgICAgICAgICAgICAgIHVzZXJuYW1lPXVzZXJuYW1lLAog
ICAgICAgICAgICAgICAgICAgICAgICBxdW90YV9nYj1zdHIocXVvdGFfZ2IpLAogICAgICAgICAg
ICAgICAgICAgICAgICBub3RlPW5vdGUsCiAgICAgICAgICAgICAgICAgICAgICAgIGV4cGlyZXNf
YXQ9ZXhwaXJlc19hdCwKICAgICAgICAgICAgICAgICAgICAgICAgc3ViX21vZGU9c3ViX21vZGUs
CiAgICAgICAgICAgICAgICAgICAgKSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9qc29uKDIwMSwgeyJvayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAg
ICAgaWYgcmVzb3VyY2UgPT0gImFwaS9zZXJ2ZXItcXVvdGEiIGFuZCBzZWxmLmNvbW1hbmQgPT0g
IlBBVENIIjoKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAg
IGhhc19xdW90YSA9ICJxdW90YV90YiIgaW4gZGF0YQogICAgICAgICAgICBoYXNfcmVzZXRfZGF5
ID0gImJpbGxpbmdfcmVzZXRfZGF5IiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19hdXRvX2Rpc2Fi
bGUgPSAiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEiIGluIGRhdGEKICAgICAgICAgICAgaWYgbm90
IChoYXNfcXVvdGEgb3IgaGFzX3Jlc2V0X2RheSBvciBoYXNfYXV0b19kaXNhYmxlKToKICAgICAg
ICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLor7foh7PlsJHmj5DkvpvkuIDk
uKrmnInmlYjnmoTmnI3liqHlmajphY3pop3miJbotKbljZXorr7nva7lrZfmrrXjgIIiKQogICAg
ICAgICAgICBxdW90YV9ieXRlczogaW50IHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFz
X3F1b3RhOgogICAgICAgICAgICAgICAgcXVvdGFfdGIgPSBkYXRhLmdldCgicXVvdGFfdGIiKQog
ICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV90YiwgYm9vbCkgb3Igbm90IGlzaW5z
dGFuY2UocXVvdGFfdGIsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5pyN5Yqh5Zmo5pyI5rWB6YeP5b+F6aG75piv5pWw
5a2X77yM5Y2V5L2N5Li6IFRC44CCIikKICAgICAgICAgICAgICAgIHF1b3RhX2J5dGVzID0gcGFy
c2Vfc2VydmVyX3F1b3RhX3RiKHN0cihxdW90YV90YikpCiAgICAgICAgICAgIHJlc2V0X2RheTog
aW50IHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Jlc2V0X2RheToKICAgICAgICAg
ICAgICAgIHJlc2V0X2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRhdGEuZ2V0KCJiaWxs
aW5nX3Jlc2V0X2RheSIpKQogICAgICAgICAgICBhdXRvX2Rpc2FibGU6IGJvb2wgfCBOb25lID0g
Tm9uZQogICAgICAgICAgICBpZiBoYXNfYXV0b19kaXNhYmxlOgogICAgICAgICAgICAgICAgcmF3
X2F1dG8gPSBkYXRhLmdldCgiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEiKQogICAgICAgICAgICAg
ICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2F1dG8sIGJvb2wpOgogICAgICAgICAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSDlv4Xp
obvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAgYXV0b19kaXNhYmxlID0gcmF3X2F1
dG8KICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9h
ZG1pbik6CiAgICAgICAgICAgICAgICBpZiBxdW90YV9ieXRlcyBpcyBub3QgTm9uZToKICAgICAg
ICAgICAgICAgICAgICBzZXRfc2VydmVyX21vbnRobHlfcXVvdGEoY29ubiwgcXVvdGFfYnl0ZXMp
CiAgICAgICAgICAgICAgICBpZiByZXNldF9kYXkgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAg
ICAgICAgc2V0X2JpbGxpbmdfcmVzZXRfZGF5KGNvbm4sIHJlc2V0X2RheSkKICAgICAgICAgICAg
ICAgIGlmIGF1dG9fZGlzYWJsZSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRf
YXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiwgYXV0b19kaXNhYmxlKQogICAgICAgICAgICAg
ICAgaWYgYXV0b19kaXNhYmxlIGlzIFRydWU6CiAgICAgICAgICAgICAgICAgICAgcG9saWN5X2No
YW5nZWQsIHJlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAg
ICAgICAgICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoKICAgICAgICAgICAgICAgICAgICAgICAg
YXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkK
ICAgICAgICAgICAgICAgICAgICBlbGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAgICAg
ICAgICAgICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICAg
ICAgZWxpZiBxdW90YV9ieXRlcyBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICByZW5k
ZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7
Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9IHJlLmZ1bGxt
YXRjaChyImFwaS91c2Vycy8oW14vXSspL3Jlc2V0LWNyZWRlbnRpYWxzIiwgcmVzb3VyY2UpCiAg
ICAgICAgaWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIHNl
bGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGli
LnBhcnNlLnVucXVvdGUobWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0g
c2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiByb3dbImlz
X2FkbWluIl06CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywg
IuS4jeiDveWcqOe9kemhteS4remHjee9rueuoeeQhuWRmOWHreaNruOAgiIpCiAgICAgICAgICAg
ICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFs
c2UpCiAgICAgICAgICAgICAgICBuZXdfdG9rZW4gPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAg
ICAgICAgICAgICAgIG5ld19wYXNzd29yZCA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgICAg
ICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMg
U0VUIHRva2VuPT8sIHBhc3N3b3JkPT8sIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAg
ICAgICAgICAgICAgICAobmV3X3Rva2VuLCBuZXdfcGFzc3dvcmQsIG5vd19pc28oKSwgcm93WyJp
ZCJdKSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAg
ICAgICAgICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgICAgICAgICAgICAgIHVwZGF0ZWRf
cm93ID0gZ2V0X3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBzdWJzY3JpcHRp
b24gPSB1c2VyX2xpbmsodXBkYXRlZF9yb3cpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigy
MDAsIHsib2siOiBUcnVlLCAidXNlcm5hbWUiOiB1c2VybmFtZSwgInN1YnNjcmlwdGlvbiI6IHN1
YnNjcmlwdGlvbn0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9IHJlLmZ1bGxt
YXRjaChyImFwaS91c2Vycy8oW14vXSspL2RpcmVjdC1ydWxlcyIsIHJlc291cmNlKQogICAgICAg
IGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBBVENIIjoKICAgICAgICAgICAgdXNlcm5h
bWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgZGF0
YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIGdyb3VwcyA9IHZhbGlkYXRlX2RpcmVj
dF9ydWxlX2dyb3Vwc19pbnB1dChkYXRhLmdldCgiZ3JvdXBzIikpCiAgICAgICAgICAgIHdpdGgg
c2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAg
ICAgcm93ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZGlyZWN0
X3J1bGVfZ3JvdXBzPT8sIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAg
ICAgICAoanNvbi5kdW1wcyhncm91cHMsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSksIG5vd19pc28o
KSwgcm93WyJpZCJdKSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgIGNvbm4uY29t
bWl0KCkKICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAg
ICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlLCAidXNlcm5hbWUiOiB1c2VybmFt
ZSwgImRpcmVjdF9ydWxlX2dyb3VwcyI6IGdyb3Vwc30pCiAgICAgICAgICAgIHJldHVybgoKICAg
ICAgICBtYXRjaCA9IHJlLmZ1bGxtYXRjaChyImFwaS91c2Vycy8oW14vXSspLyhxdW90YXxzdGF0
dXN8cHJvZmlsZSkiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5k
ID09ICJQQVRDSCI6CiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVvdGUo
bWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIG9wZXJhdGlvbiA9IG1hdGNoLmdyb3VwKDIpCiAg
ICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICB3aXRoIHNlbGYu
X2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIHJv
dyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgaWYgb3Bl
cmF0aW9uID09ICJxdW90YSI6CiAgICAgICAgICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdl
dCgicXVvdGFfZ2IiKQogICAgICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfZ2Is
IGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAg
ICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/p
op3luqblv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0LjgIIiKQogICAgICAgICAgICAgICAg
ICAgIHNlbGYuX3F1aWV0X2NhbGwoY21kX3F1b3RhLCBjb25uLCBhcmdwYXJzZS5OYW1lc3BhY2Uo
dXNlcm5hbWU9dXNlcm5hbWUsIHF1b3RhX2diPXN0cihxdW90YV9nYikpKQogICAgICAgICAgICAg
ICAgZWxpZiBvcGVyYXRpb24gPT0gInN0YXR1cyI6CiAgICAgICAgICAgICAgICAgICAgZW5hYmxl
ZCA9IGRhdGEuZ2V0KCJlbmFibGVkIikKICAgICAgICAgICAgICAgICAgICBpZiBub3QgaXNpbnN0
YW5jZShlbmFibGVkLCBib29sKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQwMCwgImVuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAgICAg
ICAgICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgICAgICAgICAgICAgICAgIHJh
aXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLkuI3og73lnKjnvZHpobXkuK3lgZznlKjnrqHnkIbl
kZjjgIIiKQogICAgICAgICAgICAgICAgICAgIHNlbGYuX3F1aWV0X2NhbGwoY21kX3RvZ2dsZSwg
Y29ubiwgYXJncGFyc2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1lKSwgZW5hYmxlZCkKICAg
ICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgdXBkYXRlczogZGljdFtzdHIs
IG9iamVjdF0gPSB7fQogICAgICAgICAgICAgICAgICAgIGlmICJxdW90YV9nYiIgaW4gZGF0YToK
ICAgICAgICAgICAgICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgicXVvdGFfZ2IiKQog
ICAgICAgICAgICAgICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX2diLCBib29sKSBvciBu
b3QgaXNpbnN0YW5jZShxdW90YV9nYiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAg
ICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/
hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAgICAg
IHVwZGF0ZXNbInF1b3RhX2J5dGVzIl0gPSBwYXJzZV9xdW90YV9nYihzdHIocXVvdGFfZ2IpKQog
ICAgICAgICAgICAgICAgICAgIGlmICJub3RlIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAg
ICAgICB1cGRhdGVzWyJub3RlIl0gPSBwYXJzZV9ub3RlKGRhdGEuZ2V0KCJub3RlIikpCiAgICAg
ICAgICAgICAgICAgICAgaWYgImV4cGlyZXNfYXQiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAg
ICAgICAgIHVwZGF0ZXNbImV4cGlyZXNfYXQiXSA9ICIiIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNl
IHBhcnNlX2V4cGlyZXNfYXQoZGF0YS5nZXQoImV4cGlyZXNfYXQiKSkKICAgICAgICAgICAgICAg
ICAgICBpZiAic3ViX21vZGUiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0
ZXNbInN1Yl9tb2RlIl0gPSBwYXJzZV9zdWJfbW9kZShkYXRhLmdldCgic3ViX21vZGUiKSkKICAg
ICAgICAgICAgICAgICAgICBpZiBub3QgdXBkYXRlczoKICAgICAgICAgICAgICAgICAgICAgICAg
cmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4quimgeS/ruaU
ueeahOeUqOaIt+WxnuaAp+OAgiIpCiAgICAgICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShj
b25uLCByZW5kZXI9RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAg
ICAgIHVwZGF0ZXNbInVwZGF0ZWRfYXQiXSA9IG5vd19pc28oKQogICAgICAgICAgICAgICAgICAg
IGFzc2lnbm1lbnRzID0gIiwgIi5qb2luKGYie2NvbH09PyIgZm9yIGNvbCBpbiB1cGRhdGVzKQog
ICAgICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICAgICAgICAg
ZiJVUERBVEUgdXNlcnMgU0VUIHthc3NpZ25tZW50c30gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAg
ICAgICAgICAgICAgICgqdXBkYXRlcy52YWx1ZXMoKSwgcm93WyJpZCJdKSwKICAgICAgICAgICAg
ICAgICAgICApCiAgICAgICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgICAgICAg
ICAgICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAg
ICAgICByZWNvdmVyZWQgPSBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCkKICAgICAg
ICAgICAgICAgICAgICBpZiByZWNvdmVyZWQ6CiAgICAgICAgICAgICAgICAgICAgICAgIGFwcGx5
X3J1bnRpbWUoY29ubikKICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAg
ICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xp
Y2llcyhjb25uKQogICAgICAgICAgICAgICAgICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoKICAg
ICAgICAgICAgICAgICAgICAgICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0
cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAgICAgICAgICAgICAgICAgICAgIGVsaWYgYW55
KGsgaW4gdXBkYXRlcyBmb3IgayBpbiAoInF1b3RhX2J5dGVzIiwgImV4cGlyZXNfYXQiLCAic3Vi
X21vZGUiKSk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9u
cyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZX0pCiAg
ICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9IHJlLmZ1bGxtYXRjaChyImFwaS91c2Vy
cy8oW14vXSspIiwgcmVzb3VyY2UpCiAgICAgICAgaWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9
PSAiREVMRVRFIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAg
ICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkK
ICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1p
bik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkK
ICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO95Yig6Zmk5b2T5YmN566h55CG5ZGY44CC
IikKICAgICAgICAgICAgICAgIHNlbGYuX3F1aWV0X2NhbGwoY21kX2RlbGV0ZSwgY29ubiwgYXJn
cGFyc2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1lLCB5ZXM9VHJ1ZSkpCiAgICAgICAgICAg
IHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLpobXpnaLmiJbmjqXlj6PkuI3lrZjl
nKjjgIIiKQoKICAgIGRlZiBfaGFuZGxlKHNlbGYpIC0+IE5vbmU6CiAgICAgICAgdHJ5OgogICAg
ICAgICAgICBzZWxmLl9kaXNwYXRjaCgpCiAgICAgICAgZXhjZXB0IFdlYlJlcXVlc3RFcnJvciBh
cyBleGM6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKGV4Yy5zdGF0dXMsIHN0cihleGMpKQogICAg
ICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBzZWxmLl9lcnJvcig0
MDAsIHN0cihleGMpKQogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwgc3FsaXRlMy5FcnJvciwgc3Vi
cHJvY2Vzcy5TdWJwcm9jZXNzRXJyb3IpOgogICAgICAgICAgICBzZWxmLl9lcnJvcig1MDAsICLm
nI3liqHlmajlpITnkIbor7fmsYLlpLHotKXjgILor7fmn6XnnIsgc2ItdXNlci13ZWIg5pyN5Yqh
5pel5b+X44CCIikKCiAgICBkb19HRVQgPSBfaGFuZGxlCiAgICBkb19QT1NUID0gX2hhbmRsZQog
ICAgZG9fUFVUID0gX2hhbmRsZQogICAgZG9fUEFUQ0ggPSBfaGFuZGxlCiAgICBkb19ERUxFVEUg
PSBfaGFuZGxlCgoKZGVmIGNyZWF0ZV93ZWJfc2VydmVyKHBvcnQ6IGludCA9IFdFQl9QT1JULCBo
b3N0OiBzdHIgPSBXRUJfSE9TVCkgLT4gU2JVc2VyV2ViU2VydmVyOgogICAgcmV0dXJuIFNiVXNl
cldlYlNlcnZlcigoaG9zdCwgcG9ydCksIEFkbWluV2ViSGFuZGxlcikKCgpkZWYgY21kX3dlYihh
cmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgMSA8PSBhcmdzLnBv
cnQgPD0gNjU1MzU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnvZHpobXmnI3liqHnq6/l
j6Plv4XpobvlnKggMS02NTUzNSDkuYvpl7TjgIIiKQogICAgaWYgbm90IEFETUlOX1BBR0VfUEFU
SC5pc19maWxlKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi566h55CG5ZGY6aG16Z2i
5paH5Lu25LiN5a2Y5Zyo77yae0FETUlOX1BBR0VfUEFUSH0iKQogICAgd2l0aCBjb250ZXh0bGli
LmNsb3NpbmcoY29ubmVjdCgpKToKICAgICAgICBwYXNzCiAgICBzZXJ2ZXIgPSBjcmVhdGVfd2Vi
X3NlcnZlcihhcmdzLnBvcnQpCiAgICBwcmludChmIueuoeeQhuWRmOe9kemhteacjeWKoeato+Wc
qOebkeWQrCB7V0VCX0hPU1R9OnthcmdzLnBvcnR9IiwgZmx1c2g9VHJ1ZSkKICAgIHRyeToKICAg
ICAgICBzZXJ2ZXIuc2VydmVfZm9yZXZlcihwb2xsX2ludGVydmFsPTAuNSkKICAgIGV4Y2VwdCBL
ZXlib2FyZEludGVycnVwdDoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAgICAgIHNlcnZl
ci5zZXJ2ZXJfY2xvc2UoKQoKCmRlZiBidWlsZF9wYXJzZXIoKSAtPiBhcmdwYXJzZS5Bcmd1bWVu
dFBhcnNlcjoKICAgIHBhcnNlciA9IGFyZ3BhcnNlLkFyZ3VtZW50UGFyc2VyKHByb2c9InNiLXVz
ZXIiLCBkZXNjcmlwdGlvbj0ic2luZy1ib3ggSHlzdGVyaWEyL1RVSUMg5aSa55So5oi35LiO5rWB
6YeP566h55CGIikKICAgIHN1YiA9IHBhcnNlci5hZGRfc3VicGFyc2VycyhkZXN0PSJjb21tYW5k
IiwgcmVxdWlyZWQ9VHJ1ZSkKICAgIHN1Yi5hZGRfcGFyc2VyKCJpbml0IiwgaGVscD0i5Yid5aeL
5YyW5pWw5o2u5bqT5LiO6K6h5pWw6KeE5YiZIikKICAgIGFkZCA9IHN1Yi5hZGRfcGFyc2VyKCJh
ZGQiLCBoZWxwPSLliJvlu7rnlKjmiLfvvJvnrKzkuIDkuKrnlKjmiLfoh6rliqjmiJDkuLrnrqHn
kIblkZgiKQogICAgYWRkLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgYWRkLmFkZF9hcmd1
bWVudCgicXVvdGFfZ2IiLCBoZWxwPSLmtYHph4/pop3luqbvvIzljZXkvY0gR0LvvJswIOihqOek
uuS4jemZkOmHjyIpCiAgICBzdWIuYWRkX3BhcnNlcigibGlzdCIsIGhlbHA9IuWIl+WHuuWFqOmD
qOeUqOaIt+WSjOaAu+a1gemHjyIpCiAgICBzaG93ID0gc3ViLmFkZF9wYXJzZXIoInNob3ciLCBo
ZWxwPSLmn6XnnIvnlKjmiLfjgIHlr4bnoIHlkozorqLpmIUgVVJMIikKICAgIHNob3cuYWRkX2Fy
Z3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YSA9IHN1Yi5hZGRfcGFyc2VyKCJxdW90YSIsIGhl
bHA9IuS/ruaUueeUqOaIt+a1gemHj+mineW6piIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQoInVz
ZXJuYW1lIikKICAgIHF1b3RhLmFkZF9hcmd1bWVudCgicXVvdGFfZ2IiKQogICAgcmVzZXQgPSBz
dWIuYWRkX3BhcnNlcigicmVzZXQiLCBoZWxwPSLmuIXpm7bnlKjmiLfntK/orqHmtYHph48iKQog
ICAgcmVzZXQuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBlbmFibGUgPSBzdWIuYWRkX3Bh
cnNlcigiZW5hYmxlIiwgaGVscD0i5ZCv55So55So5oi3IikKICAgIGVuYWJsZS5hZGRfYXJndW1l
bnQoInVzZXJuYW1lIikKICAgIGRpc2FibGUgPSBzdWIuYWRkX3BhcnNlcigiZGlzYWJsZSIsIGhl
bHA9IuWBnOeUqOeUqOaItyIpCiAgICBkaXNhYmxlLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQog
ICAgZGVsZXRlID0gc3ViLmFkZF9wYXJzZXIoImRlbGV0ZSIsIGhlbHA9IuWIoOmZpOeUqOaItyIp
CiAgICBkZWxldGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkZWxldGUuYWRkX2FyZ3Vt
ZW50KCItLXllcyIsIGFjdGlvbj0ic3RvcmVfdHJ1ZSIpCiAgICByb3RhdGVfdG9rZW4gPSBzdWIu
YWRkX3BhcnNlcigicm90YXRlLXRva2VuIiwgaGVscD0i6L2u5o2i6K6i6ZiFIFVSTCIpCiAgICBy
b3RhdGVfdG9rZW4uYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICByb3RhdGVfcGFzc3dvcmQg
PSBzdWIuYWRkX3BhcnNlcigicm90YXRlLXBhc3N3b3JkIiwgaGVscD0i6L2u5o2iIEh5c3Rlcmlh
Mi9UVUlDIOWvhueggSIpCiAgICByb3RhdGVfcGFzc3dvcmQuYWRkX2FyZ3VtZW50KCJ1c2VybmFt
ZSIpCiAgICBzdWIuYWRkX3BhcnNlcigiY29sbGVjdCIsIGhlbHA9YXJncGFyc2UuU1VQUFJFU1Mp
CiAgICBzdWIuYWRkX3BhcnNlcigiY2xlYW51cCIsIGhlbHA9YXJncGFyc2UuU1VQUFJFU1MpCiAg
ICBzdWIuYWRkX3BhcnNlcigicmVuZGVyIiwgaGVscD0i6YeN5bu65YWo6YOo55So5oi36YWN572u
IikKICAgIHdlYiA9IHN1Yi5hZGRfcGFyc2VyKCJ3ZWIiLCBoZWxwPSLov5DooYzku4XpmZDmnKzm
nLrorr/pl67nmoTnrqHnkIblkZjnvZHpobXlkI7nq68iKQogICAgd2ViLmFkZF9hcmd1bWVudCgi
LS1wb3J0IiwgdHlwZT1pbnQsIGRlZmF1bHQ9V0VCX1BPUlQpCiAgICByZXR1cm4gcGFyc2VyCgoK
ZGVmIG1haW4oKSAtPiBpbnQ6CiAgICBvcy51bWFzaygwbzA3NykKICAgIHBhcnNlciA9IGJ1aWxk
X3BhcnNlcigpCiAgICBhcmdzID0gcGFyc2VyLnBhcnNlX2FyZ3MoKQogICAgdHJ5OgogICAgICAg
IGlmIGFyZ3MuY29tbWFuZCA9PSAid2ViIjoKICAgICAgICAgICAgY21kX3dlYihhcmdzKQogICAg
ICAgICAgICByZXR1cm4gMAogICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAg
IHdpdGggY29ubmVjdCgpIGFzIGNvbm46CiAgICAgICAgICAgICAgICBoYW5kbGVycyA9IHsKICAg
ICAgICAgICAgICAgICAgICAiaW5pdCI6IGNtZF9pbml0LAogICAgICAgICAgICAgICAgICAgICJh
ZGQiOiBjbWRfYWRkLAogICAgICAgICAgICAgICAgICAgICJsaXN0IjogY21kX2xpc3QsCiAgICAg
ICAgICAgICAgICAgICAgInNob3ciOiBjbWRfc2hvdywKICAgICAgICAgICAgICAgICAgICAicXVv
dGEiOiBjbWRfcXVvdGEsCiAgICAgICAgICAgICAgICAgICAgInJlc2V0IjogY21kX3Jlc2V0LAog
ICAgICAgICAgICAgICAgICAgICJlbmFibGUiOiBsYW1iZGEgYywgYTogY21kX3RvZ2dsZShjLCBh
LCBUcnVlKSwKICAgICAgICAgICAgICAgICAgICAiZGlzYWJsZSI6IGxhbWJkYSBjLCBhOiBjbWRf
dG9nZ2xlKGMsIGEsIEZhbHNlKSwKICAgICAgICAgICAgICAgICAgICAiZGVsZXRlIjogY21kX2Rl
bGV0ZSwKICAgICAgICAgICAgICAgICAgICAicm90YXRlLXRva2VuIjogbGFtYmRhIGMsIGE6IGNt
ZF9yb3RhdGUoYywgYSwgInRva2VuIiksCiAgICAgICAgICAgICAgICAgICAgInJvdGF0ZS1wYXNz
d29yZCI6IGxhbWJkYSBjLCBhOiBjbWRfcm90YXRlKGMsIGEsICJwYXNzd29yZCIpLAogICAgICAg
ICAgICAgICAgICAgICJjb2xsZWN0IjogY21kX2NvbGxlY3QsCiAgICAgICAgICAgICAgICAgICAg
ImNsZWFudXAiOiBjbWRfY2xlYW51cCwKICAgICAgICAgICAgICAgICAgICAicmVuZGVyIjogY21k
X3JlbmRlciwKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGhhbmRsZXJzW2FyZ3Mu
Y29tbWFuZF0oY29ubiwgYXJncykKICAgICAgICByZXR1cm4gMAogICAgZXhjZXB0IChNYW5hZ2Vy
RXJyb3IsIE9TRXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vycm9y
KSBhcyBleGM6CiAgICAgICAgcHJpbnQoZiLplJnor6/vvJp7ZXhjfSIsIGZpbGU9c3lzLnN0ZGVy
cikKICAgICAgICByZXR1cm4gMQoKCmlmIF9fbmFtZV9fID09ICJfX21haW5fXyI6CiAgICByYWlz
ZSBTeXN0ZW1FeGl0KG1haW4oKSkK
SB_USER_MANAGER_B64
  python3 -c 'import base64, pathlib, sys; pathlib.Path(sys.argv[1]).write_bytes(base64.b64decode(sys.stdin.buffer.read()))' "${WORK_DIR}/admin-page.html" << 'SB_USER_ADMIN_PAGE_B64'
PCFkb2N0eXBlIGh0bWw+CjwhLS0gQmFzZWQgb24gU2tZRmx5MjIzMy9ORVUtY2FtcHVzLWZyZWUg
KEdOVSBHUEwgdjMuMCkuIE1vZGlmaWVkIGJ5IHhpbmctY2hlbjI5ICgyMDI2LTEyLTA2KSBmb3Ig
VlBTLW1hbmFnZW1lbnQgY29uc29sZSB1cGdyYWRlLiBMaWNlbnNlZCB1bmRlciBHTlUgR1BMIHYz
LjAuIC0tPgo8aHRtbCBsYW5nPSJ6aC1DTiI+CjxoZWFkPgogIDxtZXRhIGNoYXJzZXQ9InV0Zi04
Ij4KICA8bWV0YSBuYW1lPSJ2aWV3cG9ydCIgY29udGVudD0id2lkdGg9ZGV2aWNlLXdpZHRoLGlu
aXRpYWwtc2NhbGU9MSI+CiAgPG1ldGEgbmFtZT0icmVmZXJyZXIiIGNvbnRlbnQ9Im5vLXJlZmVy
cmVyIj4KICA8dGl0bGU+5rWB6YeP566h55CG5o6n5Yi25Y+wPC90aXRsZT4KICA8c3R5bGU+CiAg
ICA6cm9vdCB7CiAgICAgIC0tYmc6ICNmNmY2ZjM7CiAgICAgIC0tc3VyZmFjZTogI2ZmZmZmZjsK
ICAgICAgLS1zdXJmYWNlLTI6ICNmMGYwZWM7CiAgICAgIC0tdGV4dDogIzE4MTgxYjsKICAgICAg
LS1tdXRlZDogIzcxNzE3YTsKICAgICAgLS1saW5lOiAjZTRlNGUwOwogICAgICAtLWluazogIzE4
MTgxYjsKICAgICAgLS1pbmstZmc6ICNmZmZmZmY7CiAgICAgIC0tZ29vZDogIzA1OTY2OTsKICAg
ICAgLS1nb29kLXNvZnQ6ICNlOGY4ZjE7CiAgICAgIC0td2FybjogI2MyNmQwNjsKICAgICAgLS13
YXJuLXNvZnQ6ICNmZWY0ZTY7CiAgICAgIC0tZGFuZ2VyOiAjZGMyNjI2OwogICAgICAtLWRhbmdl
ci1zb2Z0OiAjZmVlY2VjOwogICAgICAtLWFjY2VudDogIzBmNzY2ZTsKICAgICAgLS1hY2NlbnQt
c29mdDogI2U2ZjRmMTsKICAgICAgLS1zaGFkb3ctc206IDAgMnB4IDEwcHggcmdiYSgwLDAsMCwu
MDQpOwogICAgICAtLXNoYWRvdy1tZDogMCA4cHggMjRweCByZ2JhKDAsMCwwLC4wNik7CiAgICAg
IC0tc2hhZG93LWxnOiAwIDI0cHggNjRweCByZ2JhKDAsMCwwLC4xOCk7CiAgICB9CiAgICBbZGF0
YS10aGVtZT0iZGFyayJdIHsKICAgICAgLS1iZzogIzExMTExMzsKICAgICAgLS1zdXJmYWNlOiAj
MTgxODFiOwogICAgICAtLXN1cmZhY2UtMjogIzIyMjIyNjsKICAgICAgLS10ZXh0OiAjZjRmNGY1
OwogICAgICAtLW11dGVkOiAjYTFhMWFhOwogICAgICAtLWxpbmU6ICMyYzJjMzE7CiAgICAgIC0t
aW5rOiAjZjRmNGY1OwogICAgICAtLWluay1mZzogIzExMTExMzsKICAgICAgLS1nb29kOiAjMzRk
Mzk5OwogICAgICAtLWdvb2Qtc29mdDogIzEwMmEyMTsKICAgICAgLS13YXJuOiAjZmJiZjI0Owog
ICAgICAtLXdhcm4tc29mdDogIzJlMjIwZTsKICAgICAgLS1kYW5nZXI6ICNmODcxNzE7CiAgICAg
IC0tZGFuZ2VyLXNvZnQ6ICMzMTE2MTg7CiAgICAgIC0tYWNjZW50OiAjMmRkNGJmOwogICAgICAt
LWFjY2VudC1zb2Z0OiAjMTIyZDJhOwogICAgICAtLXNoYWRvdy1zbTogMCAycHggMTBweCByZ2Jh
KDAsMCwwLC4yMik7CiAgICAgIC0tc2hhZG93LW1kOiAwIDEwcHggMjhweCByZ2JhKDAsMCwwLC4z
Mik7CiAgICAgIC0tc2hhZG93LWxnOiAwIDI0cHggNjRweCByZ2JhKDAsMCwwLC41NSk7CiAgICB9
CiAgICAqIHsgYm94LXNpemluZzogYm9yZGVyLWJveDsgfQogICAgOjpzZWxlY3Rpb24geyBiYWNr
Z3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICBi
b2R5IHsKICAgICAgbWFyZ2luOiAwOwogICAgICBtaW4td2lkdGg6IDMyMHB4OwogICAgICBiYWNr
Z3JvdW5kOiB2YXIoLS1iZyk7CiAgICAgIGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1m
YW1pbHk6IC1hcHBsZS1zeXN0ZW0sIEJsaW5rTWFjU3lzdGVtRm9udCwgIlNlZ29lIFVJIiwgIlBp
bmdGYW5nIFNDIiwgIk1pY3Jvc29mdCBZYUhlaSIsIHN5c3RlbS11aSwgc2Fucy1zZXJpZjsKICAg
ICAgZm9udC1zaXplOiAxNHB4OwogICAgICBsaW5lLWhlaWdodDogMS41OwogICAgICAtd2Via2l0
LWZvbnQtc21vb3RoaW5nOiBhbnRpYWxpYXNlZDsKICAgIH0KICAgIGJ1dHRvbiwgaW5wdXQsIHNl
bGVjdCB7IGZvbnQ6IGluaGVyaXQ7IH0KICAgIGJ1dHRvbiB7IGN1cnNvcjogcG9pbnRlcjsgfQog
ICAgYnV0dG9uOmRpc2FibGVkIHsgb3BhY2l0eTogLjQ1OyBjdXJzb3I6IG5vdC1hbGxvd2VkOyB9
CiAgICAuc2hlbGwgeyBtYXgtd2lkdGg6IDExODBweDsgbWFyZ2luOiAwIGF1dG87IHBhZGRpbmc6
IDIwcHggMjRweCA1NnB4OyB9CgogICAgLyogVG9wYmFyICYgRmxvYXRpbmcgUGlsbCBOYXYgKi8K
ICAgIC50b3BiYXIgewogICAgICBkaXNwbGF5OiBncmlkOwogICAgICBncmlkLXRlbXBsYXRlLWNv
bHVtbnM6IDFmciBhdXRvIDFmcjsKICAgICAgYWxpZ24taXRlbXM6IGNlbnRlcjsKICAgICAgZ2Fw
OiAxNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAyMnB4OwogICAgfQogICAgLmJyYW5kIHsgZGlz
cGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiAxMHB4OyBtaW4td2lkdGg6IDA7
IH0KICAgIC5icmFuZC1kb3QgewogICAgICB3aWR0aDogMTBweDsgaGVpZ2h0OiAxMHB4OyBib3Jk
ZXItcmFkaXVzOiA1MCU7IGZsZXg6IDAgMCBhdXRvOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1n
b29kKTsgYm94LXNoYWRvdzogMCAwIDAgNHB4IHZhcigtLWdvb2Qtc29mdCk7CiAgICB9CiAgICAu
YnJhbmQtZG90LmVycm9yIHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyKTsgYm94LXNoYWRvdzog
MCAwIDAgNHB4IHZhcigtLWRhbmdlci1zb2Z0KTsgfQogICAgLmJyYW5kLXRpdGxlIHsgZm9udC13
ZWlnaHQ6IDcwMDsgZm9udC1zaXplOiAxNnB4OyBsZXR0ZXItc3BhY2luZzogLTAuMDJlbTsgbGlu
ZS1oZWlnaHQ6IDEuMjsgfQogICAgLmJyYW5kLXN1YiB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6
IHZhcigtLW11dGVkKTsgd2hpdGUtc3BhY2U6IG5vd3JhcDsgb3ZlcmZsb3c6IGhpZGRlbjsgdGV4
dC1vdmVyZmxvdzogZWxsaXBzaXM7IH0KICAgIC5waWxsLW5hdiB7CiAgICAgIGRpc3BsYXk6IGlu
bGluZS1mbGV4OyBwYWRkaW5nOiA0cHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7CiAgICAgIGJhY2tn
cm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAg
ICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgIH0KICAgIC5waWxsLXRhYiB7CiAg
ICAgIGJvcmRlcjogMDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS1tdXRl
ZCk7CiAgICAgIHBhZGRpbmc6IDdweCAxNnB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNp
emU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246IGJhY2tncm91bmQg
LjE1cywgY29sb3IgLjE1czsgd2hpdGUtc3BhY2U6IG5vd3JhcDsKICAgIH0KICAgIC5waWxsLXRh
Yjpob3Zlcjpub3QoLmFjdGl2ZSkgeyBjb2xvcjogdmFyKC0tdGV4dCk7IH0KICAgIC5waWxsLXRh
Yi5hY3RpdmUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsg
fQogICAgLnRvcC1yaWdodCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1
c3RpZnktY29udGVudDogZmxleC1lbmQ7IGdhcDogOHB4OyB9CgogICAgLyogQnV0dG9ucyAmIElu
cHV0cyAqLwogICAgLmJ0biB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1mbGV4OyBhbGlnbi1pdGVt
czogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IGNlbnRlcjsgZ2FwOiA2cHg7CiAgICAgIGhlaWdo
dDogMzVweDsgcGFkZGluZzogMCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMHB4OwogICAgICBib3Jk
ZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNv
bG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNTAw
OyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgICB0cmFuc2l0aW9uOiBiYWNrZ3JvdW5kIC4xNXMs
IGJvcmRlci1jb2xvciAuMTVzLCB0cmFuc2Zvcm0gLjEyczsKICAgIH0KICAgIC5idG46aG92ZXI6
bm90KDpkaXNhYmxlZCkgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyB9CiAgICAuYnRu
OmFjdGl2ZTpub3QoOmRpc2FibGVkKSB7IHRyYW5zZm9ybTogdHJhbnNsYXRlWSgxcHgpOyB9CiAg
ICAuYnRuLnByaW1hcnkgeyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5r
LWZnKTsgYm9yZGVyLWNvbG9yOiB2YXIoLS1pbmspOyB9CiAgICAuYnRuLnByaW1hcnk6aG92ZXI6
bm90KDpkaXNhYmxlZCkgeyBvcGFjaXR5OiAuOTsgYmFja2dyb3VuZDogdmFyKC0taW5rKTsgfQog
ICAgLmJ0bi5kYW5nZXIgeyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgYm9yZGVyLWNvbG9yOiB2YXIo
LS1saW5lKTsgfQogICAgLmJ0bi5kYW5nZXI6aG92ZXI6bm90KDpkaXNhYmxlZCkgeyBiYWNrZ3Jv
dW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IGJvcmRlci1jb2xvcjogdmFyKC0tZGFuZ2VyKTsgfQog
ICAgLmJ0bi5zbSB7IGhlaWdodDogMjlweDsgcGFkZGluZzogMCAxMHB4OyBmb250LXNpemU6IDEy
cHg7IGJvcmRlci1yYWRpdXM6IDhweDsgfQogICAgLmJ0bi5saW5rLWJ0biB7CiAgICAgIGhlaWdo
dDogYXV0bzsgcGFkZGluZzogMnB4IDhweDsgYm9yZGVyLXJhZGl1czogN3B4OyBmb250LXNpemU6
IDExcHg7CiAgICAgIGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2Nl
bnQtc29mdCk7IGJvcmRlci1jb2xvcjogdHJhbnNwYXJlbnQ7CiAgICB9CiAgICAuYnRuLmxpbmst
YnRuOmhvdmVyOm5vdCg6ZGlzYWJsZWQpIHsgZmlsdGVyOiBicmlnaHRuZXNzKC45Nik7IGJhY2tn
cm91bmQ6IHZhcigtLWFjY2VudC1zb2Z0KTsgfQoKICAgIC5pbnB1dCB7CiAgICAgIHdpZHRoOiAx
MDAlOyBoZWlnaHQ6IDM2cHg7IHBhZGRpbmc6IDAgMTFweDsgYm9yZGVyLXJhZGl1czogOXB4Owog
ICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tYmcp
OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTNweDsgb3V0bGluZTogbm9u
ZTsgdHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4xNXMsIGJveC1zaGFkb3cgLjE1czsKICAgIH0K
ICAgIC5pbnB1dDpmb2N1cyB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgYm94LXNoYWRv
dzogMCAwIDAgM3B4IHZhcigtLWFjY2VudC1zb2Z0KTsgfQogICAgLmlucHV0LXJvdyB7IGRpc3Bs
YXk6IGZsZXg7IGdhcDogOHB4OyBhbGlnbi1pdGVtczogY2VudGVyOyB9CiAgICAuaW5wdXQtcm93
IC5pbnB1dCB7IGZsZXg6IDEgMSBhdXRvOyB9CgogICAgLyogQWxlcnRzICYgQmFkZ2VzICovCiAg
ICAuZXJyb3ItcGFuZWwgewogICAgICBkaXNwbGF5OiBub25lOyBwYWRkaW5nOiAxMXB4IDE1cHg7
IG1hcmdpbi1ib3R0b206IDE2cHg7IGJvcmRlci1yYWRpdXM6IDEycHg7CiAgICAgIGJvcmRlcjog
MXB4IHNvbGlkIHZhcigtLWRhbmdlcik7IGNvbG9yOiB2YXIoLS1kYW5nZXIpOyBiYWNrZ3JvdW5k
OiB2YXIoLS1kYW5nZXItc29mdCk7CiAgICAgIGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6
IDUwMDsKICAgIH0KICAgIC5iYWRnZSB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1mbGV4OyBhbGln
bi1pdGVtczogY2VudGVyOyBnYXA6IDRweDsKICAgICAgcGFkZGluZzogM3B4IDlweDsgYm9yZGVy
LXJhZGl1czogOTlweDsgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNjAwOwogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB3aGl0ZS1z
cGFjZTogbm93cmFwOwogICAgfQogICAgLmJhZGdlLmdvb2QgeyBiYWNrZ3JvdW5kOiB2YXIoLS1n
b29kLXNvZnQpOyBjb2xvcjogdmFyKC0tZ29vZCk7IH0KICAgIC5iYWRnZS53YXJuIHsgYmFja2dy
b3VuZDogdmFyKC0td2Fybi1zb2Z0KTsgY29sb3I6IHZhcigtLXdhcm4pOyB9CiAgICAuYmFkZ2Uu
ZGFuZ2VyIHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyLXNvZnQpOyBjb2xvcjogdmFyKC0tZGFu
Z2VyKTsgfQogICAgLmJhZGdlLmFjY2VudCB7IGJhY2tncm91bmQ6IHZhcigtLWFjY2VudC1zb2Z0
KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5uZXQtYmFkZ2UgewogICAgICBkaXNwbGF5
OiBpbmxpbmUtZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsKICAgICAgcGFkZGluZzogM3B4IDlw
eDsgYm9yZGVyLXJhZGl1czogOTlweDsgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNjUw
OwogICAgICBsZXR0ZXItc3BhY2luZzogMC4wMWVtOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAg
fQogICAgLm5ldC12NiB7IGJhY2tncm91bmQ6ICNkY2ZjZTc7IGNvbG9yOiAjMDQ3ODU3OyB9CiAg
ICAubmV0LXY0IHsgYmFja2dyb3VuZDogI2ZlZjNjNzsgY29sb3I6ICNiNDUzMDk7IH0KICAgIC5u
ZXQtZHVhbCB7IGJhY2tncm91bmQ6ICNkYmVhZmU7IGNvbG9yOiAjMWQ0ZWQ4OyB9CiAgICAubmV0
LWlkbGUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tbXV0ZWQp
OyBmb250LXdlaWdodDogNTAwOyB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJdIC5uZXQtdjYgeyBi
YWNrZ3JvdW5kOiAjMGYyZjIyOyBjb2xvcjogIzM0ZDM5OTsgfQogICAgW2RhdGEtdGhlbWU9ImRh
cmsiXSAubmV0LXY0IHsgYmFja2dyb3VuZDogIzM2MjUwYjsgY29sb3I6ICNmYmJmMjQ7IH0KICAg
IFtkYXRhLXRoZW1lPSJkYXJrIl0gLm5ldC1kdWFsIHsgYmFja2dyb3VuZDogIzE3Mjg0YTsgY29s
b3I6ICM2MGE1ZmE7IH0KCiAgICAvKiBWaWV3cyAqLwogICAgLnZpZXcgeyBkaXNwbGF5OiBub25l
OyB9CiAgICAudmlldy5hY3RpdmUgeyBkaXNwbGF5OiBibG9jazsgfQoKICAgIC8qIDJ4MiBPdmVy
dmlldyBHcmlkICovCiAgICAub3ZlcnZpZXctZ3JpZCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7CiAg
ICAgIGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsKICAg
ICAgZ3JpZC1hdXRvLXJvd3M6IDFmcjsKICAgICAgZ2FwOiAxNnB4OwogICAgICBtYXJnaW4tYm90
dG9tOiAyNHB4OwogICAgfQogICAgLm92LWNhcmQgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1z
dXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE2
cHg7CiAgICAgIHBhZGRpbmc6IDE4cHggMjBweDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rp
b246IGNvbHVtbjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOwogICAgICBtaW4taGVp
Z2h0OiAxODJweDsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgIH0KICAgIC52LWxh
YmVsIHsKICAgICAgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOwogICAgICBk
aXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1z
OiBjZW50ZXI7IGdhcDogOHB4OwogICAgfQogICAgLnYtYmlnIHsKICAgICAgZm9udC1zaXplOiAy
OHB4OyBmb250LXdlaWdodDogNzAwOyBsZXR0ZXItc3BhY2luZzogLTAuMDNlbTsKICAgICAgZm9u
dC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgbWFyZ2luOiA0cHggMCA0cHg7IGxpbmUt
aGVpZ2h0OiAxLjI7CiAgICB9CiAgICAudi1iaWcgLnYtdW5pdCB7IGZvbnQtc2l6ZTogMTRweDsg
Zm9udC13ZWlnaHQ6IDUwMDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLWxlZnQ6IDRweDsg
fQogICAgLnYtc3ViIHsgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250
LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAudHJhY2sgeyBoZWlnaHQ6IDdw
eDsgYm9yZGVyLXJhZGl1czogOTlweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgb3Zl
cmZsb3c6IGhpZGRlbjsgbWFyZ2luOiAxMHB4IDAgOHB4OyB9CiAgICAuYmFyIHsgaGVpZ2h0OiAx
MDAlOyBib3JkZXItcmFkaXVzOiBpbmhlcml0OyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQpOyB0
cmFuc2l0aW9uOiB3aWR0aCAuMjVzIGVhc2U7IH0KICAgIC5iYXIud2FybiB7IGJhY2tncm91bmQ6
IHZhcigtLXdhcm4pOyB9CiAgICAuYmFyLmRhbmdlciB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdl
cik7IH0KCiAgICAvKiAzMC1kYXkgSGlzdG9yeSBDaGFydCAqLwogICAgLmhpc3QtaGVhZC1yaWdo
dCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNnB4OyBtaW4td2lk
dGg6IDA7IH0KICAgIC5oaXN0LXNlbGVjdCB7CiAgICAgIGhlaWdodDogMjVweDsgbWF4LXdpZHRo
OiAxNDhweDsgcGFkZGluZzogMCA3cHg7IGJvcmRlci1yYWRpdXM6IDdweDsKICAgICAgYm9yZGVy
OiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLWJnKTsgY29sb3I6IHZh
cigtLXRleHQpOwogICAgICBmb250LXNpemU6IDExcHg7IG91dGxpbmU6IG5vbmU7CiAgICB9CiAg
ICAuaGlzdC1zZWxlY3Q6Zm9jdXMgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAg
IC5oaXN0LXdyYXAgeyBwb3NpdGlvbjogcmVsYXRpdmU7IG1hcmdpbi10b3A6IDZweDsgfQogICAg
Lmhpc3Qtc3ZnIHsgZGlzcGxheTogYmxvY2s7IHdpZHRoOiAxMDAlOyBoZWlnaHQ6IDExMnB4OyBv
dmVyZmxvdzogdmlzaWJsZTsgfQogICAgLmhpc3QtYmFyIHsgZmlsbDogdmFyKC0taW5rKTsgb3Bh
Y2l0eTogLjcyOyB0cmFuc2l0aW9uOiBvcGFjaXR5IC4xMnMsIGZpbGwgLjEyczsgfQogICAgLmhp
c3QtYmFyLnplcm8geyBmaWxsOiB2YXIoLS1saW5lKTsgb3BhY2l0eTogLjg7IH0KICAgIC5oaXN0
LWJhci5hY3RpdmUgeyBmaWxsOiB2YXIoLS1hY2NlbnQpOyBvcGFjaXR5OiAxOyB9CiAgICAuaGlz
dC1oaXQgeyBmaWxsOiB0cmFuc3BhcmVudDsgY3Vyc29yOiBwb2ludGVyOyB9CiAgICAuaGlzdC10
b29sdGlwIHsKICAgICAgcG9zaXRpb246IGFic29sdXRlOyB0b3A6IDRweDsgei1pbmRleDogMTA7
IHBvaW50ZXItZXZlbnRzOiBub25lOwogICAgICBwYWRkaW5nOiA3cHggMTBweDsgYm9yZGVyLXJh
ZGl1czogOXB4OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5r
LWZnKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9udC1zaXplOiAxMXB4
OyBsaW5lLWhlaWdodDogMS40NTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsK
ICAgICAgd2hpdGUtc3BhY2U6IG5vd3JhcDsgZGlzcGxheTogbm9uZTsKICAgIH0KICAgIC5oaXN0
LXRvb2x0aXAuc2hvdyB7IGRpc3BsYXk6IGJsb2NrOyB9CgogICAgLyogU2VydmVyIE1vbnRobHkg
UXVvdGEgRG9udXQgQ2FyZCAqLwogICAgLnF1b3RhLWJvZHkgewogICAgICBkaXNwbGF5OiBmbGV4
OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDIycHg7IG1hcmdpbi10b3A6IDEwcHg7IGZsZXg6
IDEgMSBhdXRvOwogICAgfQogICAgLmRvbnV0LXdyYXAgewogICAgICBwb3NpdGlvbjogcmVsYXRp
dmU7IHdpZHRoOiAxMThweDsgaGVpZ2h0OiAxMThweDsgZmxleDogMCAwIDExOHB4OwogICAgICBk
aXNwbGF5OiBncmlkOyBwbGFjZS1pdGVtczogY2VudGVyOwogICAgfQogICAgLmRvbnV0LXN2ZyB7
IHdpZHRoOiAxMThweDsgaGVpZ2h0OiAxMThweDsgZGlzcGxheTogYmxvY2s7IH0KICAgIC5kb251
dC10cmFjayB7IGZpbGw6IG5vbmU7IHN0cm9rZTogdmFyKC0tc3VyZmFjZS0yKTsgc3Ryb2tlLXdp
ZHRoOiAxMTsgfQogICAgLmRvbnV0LWFyYyB7CiAgICAgIGZpbGw6IG5vbmU7IHN0cm9rZTogdmFy
KC0tYWNjZW50KTsgc3Ryb2tlLXdpZHRoOiAxMTsgc3Ryb2tlLWxpbmVjYXA6IHJvdW5kOwogICAg
ICB0cmFuc2l0aW9uOiBzdHJva2UtZGFzaG9mZnNldCAuMzVzIGVhc2UsIHN0cm9rZSAuMnMgZWFz
ZSwgb3BhY2l0eSAuMnMgZWFzZTsKICAgIH0KICAgIC5kb251dC1hcmMud2FybiB7IHN0cm9rZTog
dmFyKC0td2Fybik7IH0KICAgIC5kb251dC1hcmMuZGFuZ2VyIHsgc3Ryb2tlOiB2YXIoLS1kYW5n
ZXIpOyB9CiAgICAuZG9udXQtY2VudGVyIHsKICAgICAgcG9zaXRpb246IGFic29sdXRlOyBpbnNl
dDogMDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsKICAgICAgYWxpZ24t
aXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBjZW50ZXI7IHRleHQtYWxpZ246IGNlbnRl
cjsgcG9pbnRlci1ldmVudHM6IG5vbmU7CiAgICB9CiAgICAuZG9udXQtcGN0IHsKICAgICAgZm9u
dC1zaXplOiAyMHB4OyBmb250LXdlaWdodDogNzUwOyBsZXR0ZXItc3BhY2luZzogLTAuMDNlbTsg
bGluZS1oZWlnaHQ6IDEuMTU7CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51
bXM7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgIH0KICAgIC5kb251dC1zdWIgeyBmb250LXNpemU6
IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgfQogICAgLnF1b3Rh
LWt2IHsKICAgICAgZmxleDogMSAxIGF1dG87IG1pbi13aWR0aDogMDsgZGlzcGxheTogZmxleDsg
ZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAucXVvdGEtcm93IHsK
ICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGJhc2VsaW5lOyBqdXN0aWZ5LWNvbnRl
bnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgZm9udC1zaXplOiAxMnB4OwogICAg
fQogICAgLnF1b3RhLXJvdyBzcGFuIHsgY29sb3I6IHZhcigtLW11dGVkKTsgd2hpdGUtc3BhY2U6
IG5vd3JhcDsgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcgewogICAgICBmb250LXdlaWdodDogNjUw
OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB0ZXh0LWFsaWduOiByaWdodDsK
ICAgICAgY29sb3I6IHZhcigtLXRleHQpOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAg
LnF1b3RhLXJvdyBzdHJvbmcuZ29vZCB7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAgLnF1b3Rh
LXJvdyBzdHJvbmcuZGFuZ2VyIHsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0KCiAgICAvKiBTeXN0
ZW0gSGVhbHRoIEdyaWQgKi8KICAgIC5zeXMtZ3JpZCB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVt
cGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7IGdhcDogMTBweDsgbWFyZ2luOiAxMHB4IDA7
IH0KICAgIC5zeXMtcGlsbCB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlci1y
YWRpdXM6IDEwcHg7IHBhZGRpbmc6IDEwcHggMTJweDsgfQogICAgLnN5cy1waWxsIHNwYW4geyBk
aXNwbGF5OiBibG9jazsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB9CiAg
ICAuc3lzLXBpbGwgc3Ryb25nIHsgZm9udC1zaXplOiAxNXB4OyBmb250LXZhcmlhbnQtbnVtZXJp
YzogdGFidWxhci1udW1zOyBkaXNwbGF5OiBibG9jazsgbWFyZ2luLXRvcDogMnB4OyBjb2xvcjog
dmFyKC0tdGV4dCk7IH0KICAgIC5zeXMtbWluaSB7IGhlaWdodDogNHB4OyBib3JkZXItcmFkaXVz
OiA5OXB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1saW5lKTsgb3ZlcmZsb3c6IGhpZGRlbjsgbWFyZ2lu
LXRvcDogOHB4OyB9CiAgICAuc3lzLW1pbmkgaSB7IGRpc3BsYXk6IGJsb2NrOyBoZWlnaHQ6IDEw
MCU7IGJhY2tncm91bmQ6IHZhcigtLWFjY2VudCk7IGJvcmRlci1yYWRpdXM6IGluaGVyaXQ7IHRy
YW5zaXRpb246IHdpZHRoIC4yNXMgZWFzZTsgfQogICAgLnN5cy1taW5pIGkud2FybiB7IGJhY2tn
cm91bmQ6IHZhcigtLXdhcm4pOyB9CiAgICAuc3lzLW1pbmkgaS5kYW5nZXIgeyBiYWNrZ3JvdW5k
OiB2YXIoLS1kYW5nZXIpOyB9CgogICAgLyogVXNlcnMgU2VjdGlvbiAqLwogICAgLnNlYy1oZWFk
IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250
ZW50OiBzcGFjZS1iZXR3ZWVuOwogICAgICBnYXA6IDEycHg7IGZsZXgtd3JhcDogd3JhcDsgbWFy
Z2luOiAyNHB4IDAgMTRweDsKICAgIH0KICAgIC5zZWMtaGVhZCBoMiB7IG1hcmdpbjogMDsgZm9u
dC1zaXplOiAxN3B4OyBmb250LXdlaWdodDogNzAwOyB9CiAgICAuc2VjLWFjdGlvbnMgeyBkaXNw
bGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDEwcHg7IGZsZXgtd3JhcDogd3Jh
cDsgfQogICAgLnNlZyB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1mbGV4OyBwYWRkaW5nOiAzcHg7
IGJvcmRlci1yYWRpdXM6IDEwcHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7
IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQogICAgLnNlZyBidXR0b24gewog
ICAgICBib3JkZXI6IDA7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjb2xvcjogdmFyKC0tbXV0
ZWQpOwogICAgICBwYWRkaW5nOiA0cHggMTFweDsgYm9yZGVyLXJhZGl1czogN3B4OyBmb250LXNp
emU6IDEycHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246IGJhY2tncm91bmQg
LjE1cywgY29sb3IgLjE1czsKICAgIH0KICAgIC5zZWcgYnV0dG9uLmFjdGl2ZSB7IGJhY2tncm91
bmQ6IHZhcigtLXN1cmZhY2UpOyBjb2xvcjogdmFyKC0tdGV4dCk7IGJveC1zaGFkb3c6IDAgMXB4
IDNweCByZ2JhKDAsMCwwLC4wNik7IH0KCiAgICAvKiBVc2VyIENhcmRzICovCiAgICAudXNlci1j
YXJkcyB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDIsIG1p
bm1heCgwLCAxZnIpKTsgZ2FwOiAxNnB4OyB9CiAgICAudS1jYXJkIHsKICAgICAgYmFja2dyb3Vu
ZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXIt
cmFkaXVzOiAxNnB4OwogICAgICBwYWRkaW5nOiAxOHB4IDIwcHg7IGRpc3BsYXk6IGZsZXg7IGZs
ZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTNweDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0t
c2hhZG93LXNtKTsKICAgICAgdHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4xNXMsIGJveC1zaGFk
b3cgLjE1czsKICAgIH0KICAgIC51LWNhcmQ6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLW11
dGVkKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsgfQogICAgLnUtY2FyZC5pcy1kaXNh
YmxlZCB7IG9wYWNpdHk6IC44ODsgfQogICAgLnUtdG9wIHsgZGlzcGxheTogZmxleDsgYWxpZ24t
aXRlbXM6IGZsZXgtc3RhcnQ7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAx
MnB4OyB9CiAgICAudS1pZCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdh
cDogMTJweDsgbWluLXdpZHRoOiAwOyB9CiAgICAuYXZhdGFyIHsKICAgICAgd2lkdGg6IDQwcHg7
IGhlaWdodDogNDBweDsgYm9yZGVyLXJhZGl1czogMTJweDsgZGlzcGxheTogZ3JpZDsgcGxhY2Ut
aXRlbXM6IGNlbnRlcjsgZmxleDogMCAwIGF1dG87CiAgICAgIGZvbnQtd2VpZ2h0OiA3MDA7IGZv
bnQtc2l6ZTogMTVweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigt
LXRleHQpOwogICAgfQogICAgLmF2YXRhci5hZG0geyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBj
b2xvcjogdmFyKC0taW5rLWZnKTsgfQogICAgLnUtbmFtZS1yb3cgeyBkaXNwbGF5OiBmbGV4OyBh
bGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDZweDsgZmxleC13cmFwOiB3cmFwOyB9CiAgICAudS1u
YW1lIHsgZm9udC1zaXplOiAxNXB4OyBmb250LXdlaWdodDogNzAwOyB3b3JkLWJyZWFrOiBicmVh
ay1hbGw7IH0KICAgIC51LXJvbGUgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRl
ZCk7IH0KICAgIC51LW5vdGUgeyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7
IG1hcmdpbi10b3A6IDFweDsgd29yZC1icmVhazogYnJlYWstd29yZDsgfQogICAgLnUtcG9ydHMg
eyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsg
Zm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQogICAgLnUtYmFkZ2VzIHsgZGlz
cGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVu
ZDsgZ2FwOiA2cHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLnUtc3RhdHMgewogICAgICBkaXNw
bGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg0LCBtaW5tYXgoMCwgMWZy
KSk7IGdhcDogOHB4OwogICAgICBwYWRkaW5nOiAxMHB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDEy
cHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7CiAgICB9CiAgICAudS1zdGF0cyBzcGFu
IHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsg
fQogICAgLnUtc3RhdHMgc3Ryb25nIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTogMTJweDsg
Zm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgbWFyZ2luLXRvcDogMnB4OyB9CiAg
ICAudS1mb290IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVz
dGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4cHg7CiAgICAgIHBhZGRpbmctdG9wOiAxMHB4
OyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CgogICAgLyogVGFibGUg
VmlldyAqLwogICAgLnRhYmxlLXdyYXAgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNl
KTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAg
ICAgIG92ZXJmbG93LXg6IGF1dG87IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9
CiAgICB0YWJsZSB7IHdpZHRoOiAxMDAlOyBtaW4td2lkdGg6IDk4MHB4OyBib3JkZXItY29sbGFw
c2U6IGNvbGxhcHNlOyB9CiAgICB0aCB7CiAgICAgIHBhZGRpbmc6IDExcHggMTRweDsgdGV4dC1h
bGlnbjogbGVmdDsgZm9udC1zaXplOiAxMnB4OyBmb250LXdlaWdodDogNjAwOwogICAgICBjb2xv
cjogdmFyKC0tbXV0ZWQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyB3aGl0ZS1zcGFj
ZTogbm93cmFwOwogICAgfQogICAgdGQgewogICAgICBwYWRkaW5nOiAxM3B4IDE0cHg7IGJvcmRl
ci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgICAgZm9udC1zaXplOiAxM3B4OyB2ZXJ0
aWNhbC1hbGlnbjogbWlkZGxlOyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOwog
ICAgfQogICAgdGJvZHkgdHI6Zmlyc3QtY2hpbGQgdGQgeyBib3JkZXItdG9wOiAwOyB9CiAgICAu
dC11c2VyIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiAxMHB4OyB9
CiAgICAudC11c2VyIC5hdmF0YXIgeyB3aWR0aDogMzJweDsgaGVpZ2h0OiAzMnB4OyBib3JkZXIt
cmFkaXVzOiA5cHg7IGZvbnQtc2l6ZTogMTNweDsgfQogICAgLnQtbWV0YS1jb2wgeyBkaXNwbGF5
OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDRweDsgYWxpZ24taXRlbXM6IGZs
ZXgtc3RhcnQ7IH0KICAgIC50LXF1b3RhIHsgbWluLXdpZHRoOiAxNzBweDsgfQogICAgLnQtcXVv
dGEtdG9wIHsgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBn
YXA6IDhweDsgZm9udC1zaXplOiAxMnB4OyB9CiAgICAudC1hY3Rpb25zIHsgZGlzcGxheTogZmxl
eDsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA2cHg7IHdoaXRlLXNwYWNlOiBub3dy
YXA7IH0KICAgIC5lbXB0eS1ib3ggewogICAgICBwYWRkaW5nOiA0OHB4IDIwcHg7IHRleHQtYWxp
Z246IGNlbnRlcjsgY29sb3I6IHZhcigtLW11dGVkKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0t
c3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAx
NnB4OwogICAgfQoKICAgIC8qIFBsYWNlaG9sZGVyICYgU2V0dGluZ3MgQ2FyZHMgKi8KICAgIC5j
YXJkLXBhbmVsIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4
IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAgICBwYWRkaW5nOiAy
MnB4IDI0cHg7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9CiAgICAucGxhY2Vo
b2xkZXItZ3JpZCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczog
cmVwZWF0KDMsIG1pbm1heCgwLCAxZnIpKTsgZ2FwOiAxNHB4OyBtYXJnaW4tdG9wOiAxOHB4Owog
ICAgfQogICAgLnBsYWNlaG9sZGVyLWl0ZW0gewogICAgICBwYWRkaW5nOiAxNHB4IDE2cHg7IGJv
cmRlci1yYWRpdXM6IDEycHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlcjog
MXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQogICAgLnBsYWNlaG9sZGVyLWl0ZW0gc3Ryb25n
IHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTogMTNweDsgbWFyZ2luLWJvdHRvbTogNHB4OyB9
CiAgICAucGxhY2Vob2xkZXItaXRlbSBwIHsgbWFyZ2luOiAwOyBmb250LXNpemU6IDEycHg7IGNv
bG9yOiB2YXIoLS1tdXRlZCk7IH0KCiAgICAvKiBTd2l0Y2ggKi8KICAgIC5zd2l0Y2gtcm93IHsK
ICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGln
bi1pdGVtczogY2VudGVyOyBnYXA6IDE0cHg7CiAgICAgIHBhZGRpbmc6IDEzcHggMTVweDsgYm9y
ZGVyLXJhZGl1czogMTJweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsKICAgIH0KICAg
IC5zd2l0Y2ggewogICAgICB3aWR0aDogMzZweDsgaGVpZ2h0OiAyMHB4OyBib3JkZXItcmFkaXVz
OiA5OXB4OyBib3JkZXI6IDA7IHBhZGRpbmc6IDJweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0t
bGluZSk7IGZsZXg6IDAgMCBhdXRvOyB0cmFuc2l0aW9uOiBiYWNrZ3JvdW5kIC4xNXM7CiAgICB9
CiAgICAuc3dpdGNoLm9uIHsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50KTsgfQogICAgLnN3aXRj
aDo6YWZ0ZXIgewogICAgICBjb250ZW50OiAiIjsgd2lkdGg6IDE2cHg7IGhlaWdodDogMTZweDsg
Ym9yZGVyLXJhZGl1czogNTAlOyBiYWNrZ3JvdW5kOiAjZmZmOwogICAgICBkaXNwbGF5OiBibG9j
azsgdHJhbnNpdGlvbjogdHJhbnNmb3JtIC4xNXM7IGJveC1zaGFkb3c6IDAgMXB4IDJweCByZ2Jh
KDAsMCwwLC4yKTsKICAgIH0KICAgIC5zd2l0Y2gub246OmFmdGVyIHsgdHJhbnNmb3JtOiB0cmFu
c2xhdGVYKDE2cHgpOyB9CgogICAgLyogRm9ybSBGaWVsZHMgKi8KICAgIC5maWVsZCB7IGRpc3Bs
YXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogNXB4OyB9CiAgICAuZmllbGQg
bGFiZWwgeyBmb250LXNpemU6IDEycHg7IGZvbnQtd2VpZ2h0OiA2MDA7IGNvbG9yOiB2YXIoLS1t
dXRlZCk7IH0KICAgIC5oZWxwIHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQp
OyBsaW5lLWhlaWdodDogMS40NTsgfQoKICAgIC8qIFJpZ2h0IFNsaWRlLW92ZXIgRHJhd2VyICov
CiAgICAuZHJhd2VyLW1hc2sgewogICAgICBwb3NpdGlvbjogZml4ZWQ7IGluc2V0OiAwOyBiYWNr
Z3JvdW5kOiByZ2JhKDAsMCwwLC4zMik7IHotaW5kZXg6IDQwOwogICAgICBvcGFjaXR5OiAwOyBw
b2ludGVyLWV2ZW50czogbm9uZTsgdHJhbnNpdGlvbjogb3BhY2l0eSAuMnM7CiAgICB9CiAgICAu
ZHJhd2VyLW1hc2sub3BlbiB7IG9wYWNpdHk6IDE7IHBvaW50ZXItZXZlbnRzOiBhdXRvOyB9CiAg
ICAuZHJhd2VyIHsKICAgICAgcG9zaXRpb246IGZpeGVkOyB0b3A6IDEycHg7IHJpZ2h0OiAxMnB4
OyBib3R0b206IDEycHg7IHdpZHRoOiA0MDBweDsgbWF4LXdpZHRoOiBjYWxjKDEwMHZ3IC0gMjRw
eCk7CiAgICAgIHotaW5kZXg6IDUwOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVy
OiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE4cHg7CiAgICAgIGJveC1z
aGFkb3c6IHZhcigtLXNoYWRvdy1sZyk7IHBhZGRpbmc6IDIycHg7CiAgICAgIHRyYW5zZm9ybTog
dHJhbnNsYXRlWCgxMTAlKTsgdHJhbnNpdGlvbjogdHJhbnNmb3JtIC4yMnMgY3ViaWMtYmV6aWVy
KC4xNiwxLC4zLDEpOwogICAgICBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1u
OyBnYXA6IDE0cHg7IG92ZXJmbG93LXk6IGF1dG87CiAgICB9CiAgICAuZHJhd2VyLm9wZW4geyB0
cmFuc2Zvcm06IHRyYW5zbGF0ZVgoMCk7IH0KICAgIC5kcmF3ZXItaGVhZCB7CiAgICAgIGRpc3Bs
YXk6IGZsZXg7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgYWxpZ24taXRlbXM6IGZs
ZXgtc3RhcnQ7IGdhcDogMTJweDsKICAgICAgcGFkZGluZy1ib3R0b206IDEycHg7IGJvcmRlci1i
b3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KICAgIC5kcmF3ZXItZm9ybSB7IGRp
c3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTRweDsgfQogICAgLmRh
bmdlci16b25lIHsKICAgICAgbWFyZ2luLXRvcDogNHB4OyBib3JkZXItdG9wOiAxcHggc29saWQg
dmFyKC0tbGluZSk7IHBhZGRpbmctdG9wOiAxNHB4OwogICAgICBkaXNwbGF5OiBncmlkOyBnYXA6
IDlweDsKICAgIH0KICAgIC5kYW5nZXItcm93IHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0
ZS1jb2x1bW5zOiAxZnIgMWZyOyBnYXA6IDhweDsgfQoKICAgIC8qIERpYWxvZ3MgKi8KICAgIGRp
YWxvZyB7CiAgICAgIHdpZHRoOiBtaW4oNDQwcHgsIGNhbGMoMTAwJSAtIDI4cHgpKTsgcGFkZGlu
ZzogMDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6
IDE4cHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBjb2xvcjogdmFyKC0tdGV4
dCk7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1sZyk7CiAgICB9CiAgICBkaWFsb2c6OmJhY2tk
cm9wIHsgYmFja2dyb3VuZDogcmdiYSgwLDAsMCwuMzYpOyBiYWNrZHJvcC1maWx0ZXI6IGJsdXIo
MnB4KTsgfQogICAgLmRpYWxvZy1ib2R5IHsgcGFkZGluZzogMjJweDsgZGlzcGxheTogZmxleDsg
ZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiAxNHB4OyB9CiAgICAuZGlhbG9nLXRpdGxlIHsg
bWFyZ2luOiAwOyBmb250LXNpemU6IDE3cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kaWFs
b2ctY29weSB7IG1hcmdpbjogMDsgZm9udC1zaXplOiAxM3B4OyBjb2xvcjogdmFyKC0tbXV0ZWQp
OyBsaW5lLWhlaWdodDogMS41NTsgfQogICAgLmRpYWxvZy1hY3Rpb25zIHsgZGlzcGxheTogZmxl
eDsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4cHg7IG1hcmdpbi10b3A6IDRweDsg
fQogICAgLm1vbm8tYm94IHsKICAgICAgd2lkdGg6IDEwMCU7IHBhZGRpbmc6IDlweCAxMXB4OyBi
b3JkZXItcmFkaXVzOiA5cHg7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBi
YWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZv
bnQtZmFtaWx5OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3Nw
YWNlOyBmb250LXNpemU6IDEycHg7CiAgICAgIHdvcmQtYnJlYWs6IGJyZWFrLWFsbDsKICAgIH0K
CiAgICAvKiBDdXN0b20gRGF0ZSBQaWNrZXIgKi8KICAgIC5kYXRlLXRyaWdnZXIgewogICAgICBj
dXJzb3I6IHBvaW50ZXI7IGNhcmV0LWNvbG9yOiB0cmFuc3BhcmVudDsgdXNlci1zZWxlY3Q6IG5v
bmU7CiAgICB9CiAgICAuZHAtbWFzayB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgaW5zZXQ6IDA7
IHotaW5kZXg6IDg5OyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgZGlzcGxheTogbm9uZTsKICAg
IH0KICAgIC5kcC1tYXNrLm9wZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLXBvcG92ZXIg
ewogICAgICBwb3NpdGlvbjogZml4ZWQ7IHotaW5kZXg6IDkwOyB3aWR0aDogMjk2cHg7CiAgICAg
IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5l
KTsgYm9yZGVyLXJhZGl1czogMTRweDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxn
KTsgcGFkZGluZzogMTJweDsgZGlzcGxheTogbm9uZTsgdXNlci1zZWxlY3Q6IG5vbmU7CiAgICB9
CiAgICAuZHAtcG9wb3Zlci5vcGVuIHsgZGlzcGxheTogYmxvY2s7IH0KICAgIC5kcC1oZWFkIHsK
ICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50
OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLWJvdHRvbTogMTBweDsKICAg
IH0KICAgIC5kcC1uYXYtZ3JvdXAgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBnYXA6IDRweDsgfQogICAgLmRwLWljb24tYnRuIHsKICAgICAgd2lkdGg6IDI4cHg7IGhlaWdo
dDogMjhweDsgcGFkZGluZzogMDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFw
eCBzb2xpZCB0cmFuc3BhcmVudDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6
IHZhcigtLXRleHQpOwogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNl
bnRlcjsgZm9udC1zaXplOiAxM3B4OyBsaW5lLWhlaWdodDogMTsKICAgICAgdHJhbnNpdGlvbjog
Ym9yZGVyLWNvbG9yIC4xNHMsIGJhY2tncm91bmQgLjE0czsKICAgIH0KICAgIC5kcC1pY29uLWJ0
bjpob3Zlcjpub3QoOmRpc2FibGVkKSB7IGJvcmRlci1jb2xvcjogdmFyKC0tbGluZSk7IGJhY2tn
cm91bmQ6IHZhcigtLWJnKTsgfQogICAgLmRwLWljb24tYnRuOmRpc2FibGVkIHsgb3BhY2l0eTog
LjMyOyBjdXJzb3I6IG5vdC1hbGxvd2VkOyB9CiAgICAuZHAtdGl0bGUtZ3JvdXAgeyBkaXNwbGF5
OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDRweDsgfQogICAgLmRwLXRpdGxlLWJ0
biB7CiAgICAgIGJvcmRlcjogMDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIo
LS10ZXh0KTsKICAgICAgcGFkZGluZzogNHB4IDhweDsgYm9yZGVyLXJhZGl1czogOHB4OyBmb250
LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmlj
OiB0YWJ1bGFyLW51bXM7IHRyYW5zaXRpb246IGJhY2tncm91bmQgLjE0cywgY29sb3IgLjE0czsK
ICAgIH0KICAgIC5kcC10aXRsZS1idG46aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNl
LTIpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgfQogICAgLmRwLXJhbmdlLWxhYmVsIHsKICAgICAg
Zm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xvcjogdmFyKC0tdGV4dCk7IGZv
bnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7CiAgICB9CiAgICAuZHAtd2Vla2RheXMg
ewogICAgICBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg3LCAx
ZnIpOyBnYXA6IDNweDsKICAgICAgbWFyZ2luLWJvdHRvbTogNXB4OyB0ZXh0LWFsaWduOiBjZW50
ZXI7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgZm9udC13ZWlnaHQ6IDYw
MDsKICAgIH0KICAgIC5kcC1kYXlzIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1
bW5zOiByZXBlYXQoNywgMWZyKTsgZ2FwOiAzcHg7IH0KICAgIC5kcC1ncmlkLTR4MyB7IGRpc3Bs
YXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7IGdhcDogNnB4
OyBwYWRkaW5nOiA0cHggMDsgfQogICAgLmRwLWNlbGwgewogICAgICBoZWlnaHQ6IDMycHg7IHBh
ZGRpbmc6IDA7IGJvcmRlci1yYWRpdXM6IDhweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdHJh
bnNwYXJlbnQ7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAg
ICAgIGZvbnQtc2l6ZTogMTJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsK
ICAgICAgdHJhbnNpdGlvbjogYmFja2dyb3VuZCAuMTJzLCBib3JkZXItY29sb3IgLjEycywgY29s
b3IgLjEyczsKICAgIH0KICAgIC5kcC1ncmlkLTR4MyAuZHAtY2VsbCB7IGhlaWdodDogMzhweDsg
Zm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNTAwOyB9CiAgICAuZHAtY2VsbDpob3Zlcjpu
b3QoOmRpc2FibGVkKSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IH0KICAgIC5kcC1j
ZWxsOmRpc2FibGVkIHsgY29sb3I6IHZhcigtLW11dGVkKTsgb3BhY2l0eTogLjM0OyBjdXJzb3I6
IG5vdC1hbGxvd2VkOyB9CiAgICAuZHAtY2VsbC5pcy10b2RheSB7IGJvcmRlci1jb2xvcjogdmFy
KC0tYWNjZW50KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAg
IC5kcC1jZWxsLmlzLXNlbGVjdGVkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0taW5rKSAhaW1w
b3J0YW50OyBjb2xvcjogdmFyKC0taW5rLWZnKSAhaW1wb3J0YW50OwogICAgICBib3JkZXItY29s
b3I6IHZhcigtLWluaykgIWltcG9ydGFudDsgZm9udC13ZWlnaHQ6IDcwMDsKICAgIH0KICAgIC5k
cC1mb290IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlm
eS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLXRvcDogMTBw
eDsgcGFkZGluZy10b3A6IDEwcHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsK
ICAgIH0KICAgIC5kcC1xdWljay1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBj
ZW50ZXI7IGdhcDogNXB4OyBmbGV4LXdyYXA6IHdyYXA7IH0KICAgIC5kcC1xdWljay1idG4gewog
ICAgICBoZWlnaHQ6IDI2cHg7IHBhZGRpbmc6IDAgOHB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAg
ICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJm
YWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgZm9udC13
ZWlnaHQ6IDUwMDsgdHJhbnNpdGlvbjogYWxsIC4xMnM7CiAgICB9CiAgICAuZHAtcXVpY2stYnRu
OmhvdmVyIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50
KTsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyB9CiAgICAuZHAtcXVpY2stYnRuLmNs
ZWFyIHsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAg
IC5kcC1xdWljay1idG4uY2xlYXI6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWRhbmdlcik7
IGNvbG9yOiB2YXIoLS1kYW5nZXIpOyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IH0K
CiAgICAvKiBUb2FzdCAqLwogICAgLnRvYXN0IHsKICAgICAgcG9zaXRpb246IGZpeGVkOyByaWdo
dDogMjJweDsgYm90dG9tOiAyMHB4OyB6LWluZGV4OiA4MDsKICAgICAgbWF4LXdpZHRoOiBtaW4o
NDIwcHgsIGNhbGMoMTAwJSAtIDQ0cHgpKTsgcGFkZGluZzogMTFweCAxNXB4OyBib3JkZXItcmFk
aXVzOiAxMXB4OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5r
LWZnKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9udC1zaXplOiAxM3B4
OyBmb250LXdlaWdodDogNTAwOwogICAgICBvcGFjaXR5OiAwOyB0cmFuc2Zvcm06IHRyYW5zbGF0
ZVkoOHB4KTsgcG9pbnRlci1ldmVudHM6IG5vbmU7IHRyYW5zaXRpb246IG9wYWNpdHkgLjJzLCB0
cmFuc2Zvcm0gLjJzOwogICAgfQogICAgLnRvYXN0LnNob3cgeyBvcGFjaXR5OiAxOyB0cmFuc2Zv
cm06IHRyYW5zbGF0ZVkoMCk7IH0KICAgIC50b2FzdC5lcnJvciB7IGJhY2tncm91bmQ6IHZhcigt
LWRhbmdlcik7IGNvbG9yOiAjZmZmOyB9CgogICAgLyogRGlyZWN0IFJ1bGVzIExlZnQtUmlnaHQg
U3BsaXQgKi8KICAgIC5ydWxlcy1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1j
b250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOwogICAgICBnYXA6IDEy
cHg7IGZsZXgtd3JhcDogd3JhcDsgbWFyZ2luLWJvdHRvbTogMTRweDsKICAgIH0KICAgIC5ydWxl
cy1zcGxpdCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMjc2
cHggbWlubWF4KDAsIDFmcik7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3Jk
ZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czogMThweDsKICAgICAgb3Zl
cmZsb3c6IGhpZGRlbjsgbWluLWhlaWdodDogNDYwcHg7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRv
dy1zbSk7CiAgICB9CiAgICAucnVsZXMtbmF2IHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3Vy
ZmFjZS0yKTsgYm9yZGVyLXJpZ2h0OiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICAgIHBhZGRp
bmc6IDE0cHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogOHB4
OwogICAgfQogICAgLnJ1bGUtY2F0IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6
IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7CiAgICAg
IHBhZGRpbmc6IDExcHggMTNweDsgYm9yZGVyLXJhZGl1czogMTJweDsgYm9yZGVyOiAxcHggc29s
aWQgdHJhbnNwYXJlbnQ7CiAgICAgIGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjdXJzb3I6IHBv
aW50ZXI7IHRleHQtYWxpZ246IGxlZnQ7IHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAg
LnJ1bGUtY2F0OmhvdmVyIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IH0KICAgIC5ydWxl
LWNhdC5hY3RpdmUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyLWNvbG9yOiB2
YXIoLS1saW5lKTsgYm94LXNoYWRvdzogMCAycHggOHB4IHJnYmEoMCwwLDAsLjA0KTsgfQogICAg
LnJ1bGUtY2F0LXRpdGxlIHsgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xv
cjogdmFyKC0tdGV4dCk7IH0KICAgIC5ydWxlLWNhdC1zdWIgeyBmb250LXNpemU6IDExcHg7IGNv
bG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVyaWM6
IHRhYnVsYXItbnVtczsgfQogICAgLnJ1bGVzLWRpdmlkZXIgeyBib3JkZXItdG9wOiAxcHggc29s
aWQgdmFyKC0tbGluZSk7IG1hcmdpbjogNHB4OyB9CiAgICAucnVsZXMtZGV0YWlsIHsgcGFkZGlu
ZzogMjBweCAyNHB4OyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6
IDE0cHg7IG1pbi13aWR0aDogMDsgfQogICAgLnJ1bGVzLWRldGFpbC1oZWFkIHsKICAgICAgZGlz
cGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczog
ZmxleC1zdGFydDsgZ2FwOiAxMnB4OyBmbGV4LXdyYXA6IHdyYXA7CiAgICAgIHBhZGRpbmctYm90
dG9tOiAxMnB4OyBib3JkZXItYm90dG9tOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAg
ICAuYWRkLWJhciB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyIDE2
MHB4IGF1dG87IGdhcDogOHB4OyB9CiAgICAuYWRkLXByZXZpZXcgeyBmb250LXNpemU6IDExcHg7
IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IC02cHg7IGZvbnQtZmFtaWx5OiB1aS1t
b25vc3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyB9CiAgICAuYWRk
LXByZXZpZXcub2sgeyBjb2xvcjogdmFyKC0tYWNjZW50KTsgfQogICAgLmFkZC1wcmV2aWV3LmVy
ciB7IGNvbG9yOiB2YXIoLS1kYW5nZXIpOyB9CiAgICAuc2l0ZS1saXN0IHsgZGlzcGxheTogZ3Jp
ZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikpOyBnYXA6
IDEwcHg7IH0KICAgIC5zaXRlLWl0ZW0gewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVt
czogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAg
ICAgcGFkZGluZzogMTBweCAxMnB4OyBib3JkZXItcmFkaXVzOiAxMXB4OyBib3JkZXI6IDFweCBz
b2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tYmcpOwogICAgICBtaW4td2lkdGg6
IDA7CiAgICB9CiAgICAuc2l0ZS1pdGVtLm9mZiB7IG9wYWNpdHk6IC41MjsgfQogICAgLnNpdGUt
bmFtZSB7IGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6IDYwMDsgd29yZC1icmVhazogYnJl
YWstd29yZDsgfQogICAgLnNpdGUtZG9tYWluIHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFy
KC0tbXV0ZWQpOyBmb250LWZhbWlseTogdWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwgQ29u
c29sYXMsIG1vbm9zcGFjZTsgd29yZC1icmVhazogYnJlYWstYWxsOyB9CiAgICAuZ3JwLXBpbGxz
IHsgZGlzcGxheTogZmxleDsgZmxleC13cmFwOiB3cmFwOyBnYXA6IDZweDsgbWFyZ2luLXRvcDog
NnB4OyB9CiAgICAuZ3JwLXBpbGwgewogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5l
KTsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS1tdXRlZCk7CiAgICAg
IHBhZGRpbmc6IDRweCAxMHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7
IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAg
LmdycC1waWxsOmhvdmVyIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFy
KC0tdGV4dCk7IH0KICAgIC5ncnAtcGlsbC5vbiB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50
KTsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsg
Zm9udC13ZWlnaHQ6IDYwMDsgfQogICAgLmdycC1waWxsLmdsb2JhbC1vZmYgeyBvcGFjaXR5OiAu
NTI7IGJvcmRlci1zdHlsZTogZGFzaGVkOyB9CiAgICAuaW1wLWJveCB7IHBhZGRpbmc6IDlweCAx
MXB4OyBib3JkZXItcmFkaXVzOiAxMHB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBm
b250LXNpemU6IDEycHg7IH0KCiAgICBAbWVkaWEgKG1heC13aWR0aDogOTIwcHgpIHsKICAgICAg
LnRvcGJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyBqdXN0aWZ5LWl0ZW1zOiBzdGFy
dDsgfQogICAgICAucGlsbC1uYXYgeyBvcmRlcjogMzsgfQogICAgICAudG9wLXJpZ2h0IHsgcG9z
aXRpb246IGFic29sdXRlOyB0b3A6IDIwcHg7IHJpZ2h0OiAyNHB4OyB9CiAgICAgIC5vdmVydmll
dy1ncmlkLCAudXNlci1jYXJkcywgLnBsYWNlaG9sZGVyLWdyaWQsIC5ydWxlcy1zcGxpdCwgLnNp
dGUtbGlzdCB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC5ydWxlcy1uYXYg
eyBib3JkZXItcmlnaHQ6IDA7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsg
fQogICAgICAuYWRkLWJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC51
LXN0YXRzIHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikp
OyB9CiAgICB9CiAgPC9zdHlsZT4KPC9oZWFkPgo8Ym9keT4KICA8ZGl2IGNsYXNzPSJzaGVsbCI+
CiAgICA8aGVhZGVyIGNsYXNzPSJ0b3BiYXIiPgogICAgICA8ZGl2IGNsYXNzPSJicmFuZCI+CiAg
ICAgICAgPHNwYW4gY2xhc3M9ImJyYW5kLWRvdCIgaWQ9ImNvbm4tZG90IiBhcmlhLWhpZGRlbj0i
dHJ1ZSI+PC9zcGFuPgogICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAg
IDxkaXYgY2xhc3M9ImJyYW5kLXRpdGxlIj7mtYHph4/nrqHnkIbmjqfliLblj7A8L2Rpdj4KICAg
ICAgICAgIDxkaXYgY2xhc3M9ImJyYW5kLXN1YiI+PHNwYW4gaWQ9ImFkbWluLW5hbWUiPueuoeeQ
huWRmOmqjOivgeS4rTwvc3Bhbj4gwrcgPHNwYW4gaWQ9InVwZGF0ZWQiPuato+WcqOi/nuaOpTwv
c3Bhbj48L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8bmF2IGNsYXNz
PSJwaWxsLW5hdiIgYXJpYS1sYWJlbD0i5Li75a+86IiqIj4KICAgICAgICA8YnV0dG9uIGNsYXNz
PSJwaWxsLXRhYiBhY3RpdmUiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9Im1haW4iPuaAu+iniOS4
jueUqOaItzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9InBpbGwtdGFiIiB0eXBlPSJi
dXR0b24iIGRhdGEtdGFiPSJydWxlcyI+55u06L+e6KeE5YiZPC9idXR0b24+CiAgICAgICAgPGJ1
dHRvbiBjbGFzcz0icGlsbC10YWIiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9InNldHRpbmdzIj7o
tKbljZXkuI7orr7nva48L2J1dHRvbj4KICAgICAgPC9uYXY+CgogICAgICA8ZGl2IGNsYXNzPSJ0
b3AtcmlnaHQiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBp
ZD0idGhlbWUtYnRuIiBhcmlhLWxhYmVsPSLliIfmjaLmt7HmtYXoibLkuLvpopgiPua3seiJsjwv
YnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvaGVhZGVyPgoKICAgIDxkaXYgY2xhc3M9ImVycm9y
LXBhbmVsIiBpZD0iZXJyb3ItcGFuZWwiIHJvbGU9ImFsZXJ0Ij48L2Rpdj4KCiAgICA8IS0tIFRB
QiAxOiBPVkVSVklFVyArIFVTRVJTIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXcgYWN0aXZl
IiBpZD0idGFiLW1haW4iPgogICAgICA8ZGl2IGNsYXNzPSJvdmVydmlldy1ncmlkIj4KICAgICAg
ICA8IS0tIFRvcC1MZWZ0OiBMaXZlIFNwZWVkICsgNjBzIFdhdmVmb3JtIC0tPgogICAgICAgIDxh
cnRpY2xlIGNsYXNzPSJvdi1jYXJkIiBhcmlhLWxhYmVsPSLlhajmnI3lrp7ml7bnvZHpgJ8iPgog
ICAgICAgICAgPGRpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAg
ICAgICAgPHNwYW4+5YWo5pyN5a6e5pe2572R6YCf77yI6L+RIDYwIOenku+8iTwvc3Bhbj4KICAg
ICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2UgZ29vZCIgaWQ9ImFjdGl2ZS11c2Vycy1iYWRn
ZSI+5Yqg6L295LitPC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0idi1iaWciIGlkPSJsaXZlLXNwZWVkIj7igJQ8L2Rpdj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0idi1zdWIiIGlkPSJ3YXZlLW1ldGEiPuWFqOS9k+eUqOaIt+S4iuS8oOS4juS4i+i9veWQ
iOiuoSDCtyDmr4/np5LliLfmlrA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPHN2
ZyBpZD0ibWluaS13YXZlIiB2aWV3Qm94PSIwIDAgNDgwIDU4IiB3aWR0aD0iMTAwJSIgaGVpZ2h0
PSI1OCIgcHJlc2VydmVBc3BlY3RSYXRpbz0ibm9uZSIgYXJpYS1sYWJlbD0i6L+RIDYwIOenkue9
kemAn+azouW9oiI+PC9zdmc+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIFRvcC1S
aWdodDogMzAtZGF5IERhaWx5IFRyYWZmaWMgVHJlbmQgKDYwcyBwb2xsaW5nIHZpYSBHRVQgYXBp
L2hpc3RvcnkpIC0tPgogICAgICAgIDxhcnRpY2xlIGNsYXNzPSJvdi1jYXJkIiBhcmlhLWxhYmVs
PSLov5EgMzAg5aSp5rWB6YeP6LaL5Yq/Ij4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwi
IHN0eWxlPSJmbGV4LXdyYXA6d3JhcCI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+CiAgICAgICAgICAgICAgPHNwYW4+6L+R
IDMwIOWkqea1gemHj+i2i+WKvzwvc3Bhbj4KICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFk
Z2UgYWNjZW50IiBpZD0iaGlzdC10b3RhbC1iYWRnZSI+5ZCI6K6hIOKAlDwvc3Bhbj4KICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9Imhpc3QtaGVhZC1yaWdodCI+CiAg
ICAgICAgICAgICAgPHNlbGVjdCBjbGFzcz0iaGlzdC1zZWxlY3QiIGlkPSJoaXN0LXVzZXItc2Vs
ZWN0IiBhcmlhLWxhYmVsPSLnrZvpgInljoblj7LmtYHph4/nlKjmiLciPgogICAgICAgICAgICAg
ICAgPG9wdGlvbiB2YWx1ZT0iIj7lhajmnI3mgLvorqE8L29wdGlvbj4KICAgICAgICAgICAgICA8
L3NlbGVjdD4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxk
aXYgY2xhc3M9Imhpc3Qtd3JhcCIgaWQ9Imhpc3Qtd3JhcCI+CiAgICAgICAgICAgIDxzdmcgY2xh
c3M9Imhpc3Qtc3ZnIiBpZD0iaGlzdC1zdmciIHZpZXdCb3g9IjAgMCA0ODAgMTEyIiBwcmVzZXJ2
ZUFzcGVjdFJhdGlvPSJub25lIiBhcmlhLWxhYmVsPSLov5EgMzAg5aSp5q+P5pel5rWB6YeP5p+x
54q25Zu+Ij48L3N2Zz4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC10b29sdGlwIiBpZD0i
aGlzdC10b29sdGlwIiByb2xlPSJ0b29sdGlwIj48L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAg
ICAgIDwvYXJ0aWNsZT4KCiAgICAgICAgPCEtLSBCb3R0b20tTGVmdDogU2VydmVyIE1vbnRobHkg
UXVvdGEgKERvbnV0IFJpbmcgKyA0LXJvdyBLVikgLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9
Im92LWNhcmQiIGFyaWEtbGFiZWw9IuacjeWKoeWZqOaciOa1gemHj+mFjeminSI+CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgPHNwYW4gaWQ9InNlcnZlci1xdW90
YS10aXRsZSIgc3R5bGU9ImZvbnQtd2VpZ2h0OjYwMDtjb2xvcjp2YXIoLS10ZXh0KSI+5pyN5Yqh
5Zmo5pyI5rWB6YeP6YWN6aKdPC9zcGFuPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4g
bGluay1idG4iIHR5cGU9ImJ1dHRvbiIgaWQ9ImdvdG8tc2V0dGluZ3MtYnRuIiB0aXRsZT0i54K5
5Ye75YmN5b6A6LSm5Y2V5LiO6K6+572uIj7liankvZkg4oCUIOWkqemHjee9rjwvYnV0dG9uPgog
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1ib2R5Ij4KICAgICAg
ICAgICAgPGRpdiBjbGFzcz0iZG9udXQtd3JhcCI+CiAgICAgICAgICAgICAgPHN2ZyBjbGFzcz0i
ZG9udXQtc3ZnIiB2aWV3Qm94PSIwIDAgMTIwIDEyMCIgYXJpYS1oaWRkZW49InRydWUiPgogICAg
ICAgICAgICAgICAgPGNpcmNsZSBjbGFzcz0iZG9udXQtdHJhY2siIGN4PSI2MCIgY3k9IjYwIiBy
PSI0OCIvPgogICAgICAgICAgICAgICAgPGNpcmNsZSBjbGFzcz0iZG9udXQtYXJjIiBpZD0ic2Vy
dmVyLXF1b3RhLXJpbmciIGN4PSI2MCIgY3k9IjYwIiByPSI0OCIgdHJhbnNmb3JtPSJyb3RhdGUo
LTkwIDYwIDYwKSIgc3Ryb2tlLWRhc2hhcnJheT0iMzAxLjU5IiBzdHJva2UtZGFzaG9mZnNldD0i
MzAxLjU5IiBzdHlsZT0ib3BhY2l0eTowIi8+CiAgICAgICAgICAgICAgPC9zdmc+CiAgICAgICAg
ICAgICAgPGRpdiBjbGFzcz0iZG9udXQtY2VudGVyIj4KICAgICAgICAgICAgICAgIDxzdHJvbmcg
Y2xhc3M9ImRvbnV0LXBjdCIgaWQ9InNlcnZlci1xdW90YS1wY3QiPuKAlDwvc3Ryb25nPgogICAg
ICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImRvbnV0LXN1YiI+5bey5raI6ICXPC9zcGFuPgogICAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFz
cz0icXVvdGEta3YiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLXJvdyI+PHNwYW4+
5pyI5oC76YeP5LiK6ZmQPC9zcGFuPjxzdHJvbmcgaWQ9InNlcnZlci1xdW90YSI+4oCUPC9zdHJv
bmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7mnKzm
nIjlt7LnlKg8L3NwYW4+PHN0cm9uZyBpZD0idG90YWwtdXNlZCI+4oCUPC9zdHJvbmc+PC9kaXY+
CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7kuIrkvKAgLyDkuIvo
vb08L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXVwZG93biI+4oCUPC9zdHJvbmc+PC9kaXY+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7lvZPliY3liankvZk8L3Nw
YW4+PHN0cm9uZyBpZD0ic2VydmVyLXJlbWFpbmluZyIgY2xhc3M9Imdvb2QiPuKAlDwvc3Ryb25n
PjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgIDwvYXJ0
aWNsZT4KCiAgICAgICAgPCEtLSBCb3R0b20tUmlnaHQ6IFNlcnZlciBIZWFsdGggLyBzaW5nLWJv
eCBTdGF0dXMgKDVzIGluZGVwZW5kZW50IHBvbGxpbmcpIC0tPgogICAgICAgIDxhcnRpY2xlIGNs
YXNzPSJvdi1jYXJkIiBhcmlhLWxhYmVsPSLmnI3liqHlmajlgaXlurfkuI4gc2luZy1ib3gg54q2
5oCBIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICA8ZGl2IHN0
eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo4cHgiPgogICAgICAgICAg
ICAgIDxzcGFuPnNpbmctYm94IOacjeWKoTwvc3Bhbj4KICAgICAgICAgICAgICA8c3BhbiBjbGFz
cz0iYmFkZ2UiIGlkPSJzeXMtc3RhdHVzLWJhZGdlIj7mo4DmtYvkuK08L3NwYW4+CiAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBpZD0ic3lzLXVwdGltZSI+4oCUPC9zcGFuPgog
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzeXMtZ3JpZCI+CiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InN5cy1waWxsIj48c3Bhbj5DUFU8L3NwYW4+PHN0cm9uZyBpZD0ic3lz
LWNwdS12YWwiPuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0ic3lzLWNw
dS1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJzeXMtcGlsbCI+PHNwYW4+5YaF5a2YPC9zcGFuPjxzdHJvbmcgaWQ9InN5cy1tZW0t
dmFsIj7igJQ8L3N0cm9uZz48ZGl2IGNsYXNzPSJzeXMtbWluaSI+PGkgaWQ9InN5cy1tZW0tYmFy
IiBzdHlsZT0id2lkdGg6MCUiPjwvaT48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFz
cz0ic3lzLXBpbGwiPjxzcGFuPuejgeebmDwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtZGlzay12YWwi
PuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0ic3lzLWRpc2stYmFyIiBz
dHlsZT0id2lkdGg6MCUiPjwvaT48L2Rpdj48L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPGRpdiBjbGFzcz0idi1zdWIiIGlkPSJzeXMtZGV0YWlsIj7mraPlnKjph4fpm4bmnI3liqHl
majlgaXlurfnirbmgIHvvIjmr48gNSDnp5LliLfmlrDvvInigKY8L2Rpdj4KICAgICAgICA8L2Fy
dGljbGU+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0ic2VjLWhlYWQiPgogICAgICAg
IDxkaXY+CiAgICAgICAgICA8aDIgaWQ9InVzZXJzLXRpdGxlIj7nlKjmiLfkuI7pop3luqbvvIji
gJTvvIk8L2gyPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPkh5c3RlcmlhMiDkuI4gVFVJ
QyDmtYHph4/lkIjlubbnu5/orqHvvJvpop3luqYgMCBHQiDooajnpLrkuI3pmZDph4/vvIjlhbHk
uqvmnI3liqHlmajmnIjmtYHph4/vvIk8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2
IGNsYXNzPSJzZWMtYWN0aW9ucyI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzZWciIHJvbGU9Imdy
b3VwIiBhcmlhLWxhYmVsPSLnlKjmiLfliJfooajop4blm77liIfmjaIiPgogICAgICAgICAgICA8
YnV0dG9uIHR5cGU9ImJ1dHRvbiIgY2xhc3M9ImFjdGl2ZSIgaWQ9Im1vZGUtY2FyZCI+5Y2h54mH
6KeG5Zu+PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gdHlwZT0iYnV0dG9uIiBpZD0ibW9k
ZS10YWJsZSI+6KGo5qC86KeG5Zu+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IHNtIiB0eXBlPSJidXR0b24iIGlkPSJhZGQtdXNl
ci1idG4iPu+8iyDmlrDlu7rnlKjmiLc8L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9k
aXY+CgogICAgICA8ZGl2IGNsYXNzPSJ1c2VyLWNhcmRzIiBpZD0iY2FyZHMtYm94Ij4KICAgICAg
ICA8ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuato+Wc
qOivu+WPlueUqOaIt+aVsOaNruKApjwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xh
c3M9InRhYmxlLXdyYXAiIGlkPSJ0YWJsZS1ib3giIHN0eWxlPSJkaXNwbGF5Om5vbmUiPgogICAg
ICAgIDx0YWJsZSBhcmlhLWxhYmVsPSLnlKjmiLfmtYHph4/lkozpmZDpop0iPgogICAgICAgICAg
PHRoZWFkPgogICAgICAgICAgICA8dHI+CiAgICAgICAgICAgICAgPHRoPueUqOaItzwvdGg+CiAg
ICAgICAgICAgICAgPHRoPueKtuaAgTwvdGg+CiAgICAgICAgICAgICAgPHRoPuaOpeWFpeaWueW8
jzwvdGg+CiAgICAgICAgICAgICAgPHRoPuWkh+azqC/liLDmnJ8v5qih5byPPC90aD4KICAgICAg
ICAgICAgICA8dGggdGl0bGU9IuivpeeUqOaIt+S4iuS8oOS4juS4i+i9veWQiOiuoSI+5a6e5pe2
6YCf5bqmPC90aD4KICAgICAgICAgICAgICA8dGg+5LiK5LygIC8g5LiL6L29PC90aD4KICAgICAg
ICAgICAgICA8dGggdGl0bGU9IuivpeeUqOaIt+acrOWRqOacn+S4iuS8oOS4juS4i+i9veS5i+WS
jCI+5Liq5Lq65bey55SoPC90aD4KICAgICAgICAgICAgICA8dGg+5oC75rWB6YePPC90aD4KICAg
ICAgICAgICAgICA8dGggc3R5bGU9InRleHQtYWxpZ246cmlnaHQiPueuoeeQhjwvdGg+CiAgICAg
ICAgICAgIDwvdHI+CiAgICAgICAgICA8L3RoZWFkPgogICAgICAgICAgPHRib2R5IGlkPSJ0YWJs
ZS1ib2R5Ij4KICAgICAgICAgICAgPHRyPjx0ZCBjb2xzcGFuPSI5IiBzdHlsZT0idGV4dC1hbGln
bjpjZW50ZXI7Y29sb3I6dmFyKC0tbXV0ZWQpO3BhZGRpbmc6NDBweCI+5q2j5Zyo6K+75Y+W55So
5oi35pWw5o2u4oCmPC90ZD48L3RyPgogICAgICAgICAgPC90Ym9keT4KICAgICAgICA8L3RhYmxl
PgogICAgICA8L2Rpdj4KICAgIDwvc2VjdGlvbj4KCiAgICA8IS0tIFRBQiAyOiBESVJFQ1QgUlVM
RVMgKExFRlQtUklHSFQgU1BMSVQpIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0
YWItcnVsZXMiPgogICAgICA8ZGl2IGNsYXNzPSJydWxlcy1oZWFkIj4KICAgICAgICA8ZGl2Pgog
ICAgICAgICAgPGgyIHN0eWxlPSJtYXJnaW46MDtmb250LXNpemU6MThweCI+6K665paH5bqT5LiO
5qCh5Zut572R55u06L+e6KeE5YiZPC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBz
dHlsZT0ibWFyZ2luLXRvcDozcHgiPuinhOWImeebtOaOpeWGheiBlOi/m+eUqOaIt+iuoumYhemF
jee9riDCtyDlrqLmiLfnq6/oh6rliqjmiJbmiYvliqjmm7TmlrDorqLpmIXml7blkIzmraXnlJ/m
lYjvvIzpm7bpop3lpJbova7or6LlvIDplIA8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8
ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2FwOjhweDthbGlnbi1pdGVtczpjZW50ZXI7ZmxleC13
cmFwOndyYXAiPgogICAgICAgICAgPGlucHV0IHR5cGU9ImZpbGUiIGlkPSJkci1maWxlLWlucHV0
IiBhY2NlcHQ9Ii55YW1sLC55bWwsLmNzdiwuanNvbiIgaGlkZGVuPgogICAgICAgICAgPGJ1dHRv
biBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1pbXBvcnQtYnRuIj7lr7zlhaXo
p4TliJk8L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBpZD0iZHItZXhwb3J0LWNzdi1idG4iPuWvvOWHuiBDU1Y8L2J1dHRvbj4KICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZHItZXhwb3J0LWpzb24t
YnRuIj7lr7zlh7ogSlNPTjwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAg
ICAgIDxkaXYgY2xhc3M9InJ1bGVzLXNwbGl0Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1u
YXYiIGlkPSJydWxlcy1uYXYiPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJw
YWRkaW5nOjEycHgiPuato+WcqOWKoOi9veebtOi/nuinhOWImeKApjwvZGl2PgogICAgICAgIDwv
ZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFpbCIgaWQ9InJ1bGVzLWRldGFpbCI+
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+6K+36YCJ5oup5bem5L6n5YiG57uE5p+l55yL
5piO57uGPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoK
ICAgIDwhLS0gVEFCIDM6IEJJTExJTkcgJiBTRVRUSU5HUyAtLT4KICAgIDxzZWN0aW9uIGNsYXNz
PSJ2aWV3IiBpZD0idGFiLXNldHRpbmdzIj4KICAgICAgPGZvcm0gY2xhc3M9ImNhcmQtcGFuZWwi
IGlkPSJzZXR0aW5ncy1mb3JtIiBzdHlsZT0ibWF4LXdpZHRoOjU2MHB4O2Rpc3BsYXk6Z3JpZDtn
YXA6MTZweCI+CiAgICAgICAgPGRpdj4KICAgICAgICAgIDxoMiBzdHlsZT0ibWFyZ2luOjA7Zm9u
dC1zaXplOjE3cHgiPui0puWNleWRqOacn+S4jui2hemineetlueVpTwvaDI+CiAgICAgICAgICA8
ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbi10b3A6NHB4Ij7nu5/kuIDmjInljJfkuqzm
l7bpl7TvvIhVVEMrOO+8ieaJp+ihjO+8m+S/ruaUuei0puWNleaXpeS4jeS8mua4hembtuW9k+WJ
jeWRqOacn+W3sueUqOa1gemHjzwvZGl2PgogICAgICAgIDwvZGl2PgoKICAgICAgICA8ZGl2IGNs
YXNzPSJmaWVsZCI+CiAgICAgICAgICA8bGFiZWwgZm9yPSJzZXQtcXVvdGEtdGIiPuacjeWKoeWZ
qOaciOa1gemHj+S4iumZkO+8iFRC77yJPC9sYWJlbD4KICAgICAgICAgIDxpbnB1dCBjbGFzcz0i
aW5wdXQiIGlkPSJzZXQtcXVvdGEtdGIiIHR5cGU9Im51bWJlciIgbWluPSIwLjAxIiBzdGVwPSIw
LjAxIiB2YWx1ZT0iNCIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICAgIDxk
aXYgY2xhc3M9ImhlbHAiPuaJgOacieS4jemZkOmineeUqOaIt+S4jueuoeeQhuWRmOWFseS6q+at
pOaciOa1gemHj+axoO+8jOS/ruaUueWQjueri+WNs+abtOaWsOaOp+WItuWPsOS4juiuoumYhei/
m+W6puadoeOAgjwvZGl2PgogICAgICAgIDwvZGl2PgoKICAgICAgICA8ZGl2IGNsYXNzPSJmaWVs
ZCI+CiAgICAgICAgICA8bGFiZWwgZm9yPSJzZXQtcmVzZXQtZGF5Ij7mr4/mnIjotKbljZXph43n
va7ml6XvvIgx4oCTMzHvvIzljJfkuqzml7bpl7QgVVRDKzjvvIk8L2xhYmVsPgogICAgICAgICAg
PGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1yZXNldC1kYXkiIHR5cGU9Im51bWJlciIgbWlu
PSIxIiBtYXg9IjMxIiBzdGVwPSIxIiB2YWx1ZT0iMSIgaW5wdXRtb2RlPSJudW1lcmljIiByZXF1
aXJlZD4KICAgICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPumBhyAyIOaciOaIluWwj+aciOiHquWK
qOaMieW9k+aciOacgOWQjuS4gOWkqeWkhOeQhu+8m+S/ruaUuei0puWNleaXpeS4jeS8mua4hemb
tuW9k+WJjeWRqOacn+W3sueUqOa1gemHj++8jOaWsOmHjee9ruaXpeS7juS4i+S4quWRqOacn+eU
n+aViOOAgjwvZGl2PgogICAgICAgIDwvZGl2PgoKICAgICAgICA8ZGl2IGNsYXNzPSJzd2l0Y2gt
cm93Ij4KICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImZvbnQtc2l6ZTox
M3B4O2ZvbnQtd2VpZ2h0OjYwMCI+6LaF6aKd6Ieq5Yqo5YGc55So5pmu6YCa55So5oi3PC9kaXY+
CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7mr48gMzAg56eS5qOA5p+l5LiA5qyh77yb
5byA5ZCv5ZCO5pmu6YCa55So5oi36LaF6aKd6Ieq5Yqo5YGc55So77yM5LiL5Liq6LSm5Y2V5pel
6Ieq5Yqo5oGi5aSN77yI566h55CG5ZGY5LiN5Y+X5b2x5ZON77yJPC9kaXY+CiAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9InN3aXRjaCIgdHlwZT0iYnV0dG9uIiBpZD0i
c2V0LWF1dG8tZGlzYWJsZSIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9ImZhbHNlIiBhcmlh
LWxhYmVsPSLotoXpop3oh6rliqjlgZznlKjmma7pgJrnlKjmiLciPjwvYnV0dG9uPgogICAgICAg
IDwvZGl2PgoKICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2Vu
dGVyO2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2dhcDoxMnB4Ij4KICAgICAgICAgIDxz
cGFuIGNsYXNzPSJ2LXN1YiIgaWQ9InNldHRpbmdzLWN5Y2xlLW5vdGUiPuW9k+WJjei0puWNleWR
qOacn++8muKAlDwvc3Bhbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0
eXBlPSJzdWJtaXQiIGlkPSJzZXR0aW5ncy1zdWJtaXQiPuS/neWtmOiuvue9rjwvYnV0dG9uPgog
ICAgICAgIDwvZGl2PgogICAgICA8L2Zvcm0+CiAgICA8L3NlY3Rpb24+CiAgPC9kaXY+CgogIDwh
LS0gUmlnaHQgU2xpZGUtb3ZlciBNYW5hZ2UgRHJhd2VyIC0tPgogIDxkaXYgY2xhc3M9ImRyYXdl
ci1tYXNrIiBpZD0iZHJhd2VyLW1hc2siPjwvZGl2PgogIDxhc2lkZSBjbGFzcz0iZHJhd2VyIiBp
ZD0iZHJhd2VyIiBhcmlhLWxhYmVsPSLnrqHnkIbnlKjmiLciIGFyaWEtaGlkZGVuPSJ0cnVlIj4K
ICAgIDxkaXYgY2xhc3M9ImRyYXdlci1oZWFkIj4KICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRo
OjAiPgogICAgICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxN3B4O3dvcmQtYnJlYWs6YnJl
YWstYWxsIiBpZD0iZC1uYW1lIj7igJQ8L3N0cm9uZz4KICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1
YiIgaWQ9ImQtcm9sZSI+4oCUPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8YnV0dG9uIGNsYXNz
PSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtY2xvc2UiPuWFs+mXrTwvYnV0dG9uPgogICAg
PC9kaXY+CgogICAgPGZvcm0gY2xhc3M9ImRyYXdlci1mb3JtIiBpZD0iZHJhd2VyLWZvcm0iPgog
ICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1ub3RlIj7lpIfm
s6jvvIjmnIDlpJogNjQg5a2X77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0
IiBpZD0iZC1ub3RlIiBtYXhsZW5ndGg9IjY0IiBwbGFjZWhvbGRlcj0i5L6L5aaC77ya6IiN5Y+L
5bCP5p2OIj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAg
PGxhYmVsIGZvcj0iZC1xdW90YSI+5rWB6YeP6ZmQ6aKd77yIR0LvvIwwIOihqOekuuS4jemZkOmH
j++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImQtcXVvdGEiIHR5
cGU9Im51bWJlciIgbWluPSIwIiBzdGVwPSIwLjEiIGlucHV0bW9kZT0iZGVjaW1hbCIgcmVxdWly
ZWQ+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5L+u5pS56aKd5bqm5LiN5Lya5riF6Zmk5bey
55So5rWB6YeP77yb6LCD6auY6aKd5bqm5ZCO5Zug6LaF6aKd5YGc55So55qE55So5oi35bCG6Ieq
5Yqo5oGi5aSN44CCPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQi
PgogICAgICAgIDxsYWJlbCBmb3I9ImQtbW9kZSI+6K6i6ZiF5qih5byP77yI5ZCM5LiA6ZO+5o6l
77yM5Yi35paw6K6i6ZiF5Y2z55Sf5pWI77yJPC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNz
PSJpbnB1dCIgaWQ9ImQtbW9kZSI+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJjYW1wdXMiPuag
oeWbreWFjea1ge+8iOS8mOWFiCBJUHY2ICsgUVEv5b6u5L+h5YiG5rWB77yJPC9vcHRpb24+CiAg
ICAgICAgICA8b3B0aW9uIHZhbHVlPSJub3JtYWwiPuW4uOinhOWIhua1ge+8iOWFqOiKgueCuSAr
IOWbveWGheebtOi/ni/lm73lpJbku6PnkIbvvIk8L29wdGlvbj4KICAgICAgICA8L3NlbGVjdD4K
ICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCIgaWQ9ImQtZXhwLWZpZWxkIj4K
ICAgICAgICA8bGFiZWwgZm9yPSJkLWV4cCI+5Yiw5pyf5pel5pyf77yI5YyX5Lqs5pe26Ze0IFVU
Qys477yM5ZCr5b2T5aSp77yJPC9sYWJlbD4KICAgICAgICA8ZGl2IGNsYXNzPSJpbnB1dC1yb3ci
PgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCBkYXRlLXRyaWdnZXIiIGlkPSJkLWV4cCIg
dHlwZT0idGV4dCIgcmVhZG9ubHkgcGxhY2Vob2xkZXI9IuawuOS4jei/h+acn++8iOeCueWHu+mA
ieaLqeaXpeacn++8iSIgYXV0b2NvbXBsZXRlPSJvZmYiPgogICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+
CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+55WZ56m66KGo56S65rC4
5LiN6L+H5pyf77yb5bu26ZW/5Yiw5pyf5pel5ZCO5Zug5Yiw5pyf5YGc55So55qE55So5oi35bCG
6Ieq5Yqo5oGi5aSN44CCPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGJ1dHRvbiBjbGFzcz0i
YnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9ImQtc2F2ZSI+5L+d5a2Y6LWE5paZ5L+u5pS5
PC9idXR0b24+CiAgICA8L2Zvcm0+CgogICAgPGRpdiBjbGFzcz0iZGFuZ2VyLXpvbmUiIGlkPSJk
LWRhbmdlci16b25lIj4KICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXdlaWdo
dDo2MDA7Y29sb3I6dmFyKC0tdGV4dCkiPui0puWPt+S4juWHreivgeaTjeS9nDwvZGl2PgogICAg
ICA8ZGl2IGNsYXNzPSJoZWxwIiBzdHlsZT0ibWFyZ2luLXRvcDotNHB4Ij7ph43nva7lkI7ml6fo
rqLpmIXpk77mjqXkuI7ml6foioLngrnlr4bnoIHlkIzml7bkvZzlup/vvIzlpJbkurrlsIbnq4vl
iLvmlq3nvZHjgII8L2Rpdj4KICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0
b24iIGlkPSJkLXJlc2V0LWJ0biI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9idXR0b24+CiAgICAg
IDxkaXYgY2xhc3M9ImRhbmdlci1yb3ciPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIg
dHlwZT0iYnV0dG9uIiBpZD0iZC10b2dnbGUtYnRuIj7lgZznlKjor6XnlKjmiLc8L2J1dHRvbj4K
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJk
LWRlbGV0ZS1idG4iPuWIoOmZpOivpeeUqOaItzwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwv
ZGl2PgogIDwvYXNpZGU+CgogIDwhLS0gQ3JlYXRlIFVzZXIgRGlhbG9nIC0tPgogIDxkaWFsb2cg
aWQ9ImNyZWF0ZS1kaWFsb2ciPgogICAgPGZvcm0gY2xhc3M9ImRpYWxvZy1ib2R5IiBpZD0iY3Jl
YXRlLWZvcm0iPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5paw5bu655So5oi3PC9o
Mj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5Ij7liJvlu7rmiJDlip/lkI7kvJroh6rliqjn
lJ/miJDni6znq4vorqLpmIXlnLDlnYDjgIFIeXN0ZXJpYTIg5LiOIFRVSUMg56uv5Y+j44CCPC9w
PgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy11c2VybmFt
ZSI+55So5oi35ZCNPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy11
c2VybmFtZSIgbWF4bGVuZ3RoPSIzMiIgcGF0dGVybj0iW0EtWmEtejAtOV8tXXsxLDMyfSIgYXV0
b2NvbXBsZXRlPSJvZmYiIHBsYWNlaG9sZGVyPSLkvovlpoIgYWxpY2UiIHJlcXVpcmVkPgogICAg
ICAgIDxkaXYgY2xhc3M9ImhlbHAiPuWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WI
kue6v+WSjOi/nuWtl+espu+8iDHigJMzMiDkvY3vvInjgII8L2Rpdj4KICAgICAgPC9kaXY+CiAg
ICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLXF1b3RhIj7mtYHp
h4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAgICA8aW5w
dXQgY2xhc3M9ImlucHV0IiBpZD0iYy1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9
IjAuMSIgdmFsdWU9IjEwMCIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgPC9k
aXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLW5vdGUi
PuWkh+azqO+8iOWPr+mAie+8jOacgOWkmiA2NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1
dCBjbGFzcz0iaW5wdXQiIGlkPSJjLW5vdGUiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLk
vovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmll
bGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtbW9kZSI+6K6i6ZiF5qih5byPPC9sYWJlbD4KICAg
ICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtbW9kZSI+CiAgICAgICAgICA8b3B0aW9u
IHZhbHVlPSJjYW1wdXMiPuagoeWbreWFjea1ge+8iOS8mOWFiCBJUHY2ICsgUVEv5b6u5L+h5YiG
5rWB77yJPC9vcHRpb24+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJub3JtYWwiPuW4uOinhOWI
hua1ge+8iOWFqOiKgueCuSArIOWbveWGheebtOi/ni/lm73lpJbku6PnkIbvvIk8L29wdGlvbj4K
ICAgICAgICA8L3NlbGVjdD4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4K
ICAgICAgICA8bGFiZWwgZm9yPSJjLWV4cCI+5Yiw5pyf5pel5pyf77yI5Y+v6YCJ77yM5YyX5Lqs
5pe26Ze0IFVUQys477yM5ZCr5b2T5aSp77yJPC9sYWJlbD4KICAgICAgICA8ZGl2IGNsYXNzPSJp
bnB1dC1yb3ciPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCBkYXRlLXRyaWdnZXIiIGlk
PSJjLWV4cCIgdHlwZT0idGV4dCIgcmVhZG9ubHkgcGxhY2Vob2xkZXI9IuawuOS4jei/h+acn++8
iOeCueWHu+mAieaLqeaXpeacn++8iSIgYXV0b2NvbXBsZXRlPSJvZmYiPgogICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJjLWV4cC1jbGVhciI+5riF6Zmk
PC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJk
aWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtY2xvc2U9ImNyZWF0ZS1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0
b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJjLXN1Ym1pdCI+5Yib5bu6
55So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9mb3JtPgogIDwvZGlhbG9nPgoKICA8
IS0tIFJlc2V0IENyZWRlbnRpYWxzIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRpYWxvZyBp
ZD0icmVzZXQtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgy
IGNsYXNzPSJkaWFsb2ctdGl0bGUiPumHjee9ruiuoumYheS4juWvhueggTwvaDI+CiAgICAgIDxw
IGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJlc2V0LWNvcHkiPjwvcD4KICAgICAgPGRpdiBjbGFz
cz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0
dG9uIiBkYXRhLWNsb3NlPSJyZXNldC1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxi
dXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LWNvbmZpcm0i
PuehruiupOmHjee9rjwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9n
PgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIFJlc3VsdCBEaWFsb2cgLS0+CiAgPGRpYWxvZyBp
ZD0icmVzZXQtcmVzdWx0LWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAg
ICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDorqLpmIXlt7LnlJ/miJA8L2gyPgogICAg
ICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJyZXNldC1yZXN1bHQtY29weSI+5pen6K6i6ZiF
5Zyw5Z2A5LiO6IqC54K55a+G56CB5bey56uL5Y2z5aSx5pWI77yM6K+35bCG5LiL5pa55paw6K6i
6ZiF5Zyw5Z2A5Y+R57uZ55So5oi344CCPC9wPgogICAgICA8ZGl2IGNsYXNzPSJtb25vLWJveCIg
aWQ9InJlc2V0LXJlc3VsdC11cmwiPjwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0
aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xv
c2U9InJlc2V0LXJlc3VsdC1kaWFsb2ciPuWFs+mXrTwvYnV0dG9uPgogICAgICAgIDxidXR0b24g
Y2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGlkPSJyZXNldC1yZXN1bHQtY29weS1i
dG4iPuWkjeWItuaWsOiuoumYhTwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwv
ZGlhbG9nPgoKICA8IS0tIERlbGV0ZSBDb25maXJtYXRpb24gRGlhbG9nIC0tPgogIDxkaWFsb2cg
aWQ9ImRlbGV0ZS1kaWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8
aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5Yig6Zmk55So5oi3PC9oMj4KICAgICAgPHAgY2xhc3M9
ImRpYWxvZy1jb3B5IiBpZD0iZGVsZXRlLWNvcHkiPjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZGlh
bG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBk
YXRhLWNsb3NlPSJkZWxldGUtZGlhbG9nIj7lj5bmtog8L2J1dHRvbj4KICAgICAgICA8YnV0dG9u
IGNsYXNzPSJidG4gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkZWxldGUtY29uZmlybSI+56Gu
6K6k5Yig6ZmkPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+Cgog
IDwhLS0gSW1wb3J0IERpcmVjdCBSdWxlcyBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iaW1wb3J0
LWRpYWxvZyIgc3R5bGU9IndpZHRoOm1pbig0ODBweCwgY2FsYygxMDAlIC0gMjhweCkpIj4KICAg
IDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4
O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4
Ij4KICAgICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSIgaWQ9ImltcC10aXRsZSI+5a+85YWl
55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo5YiG57uE77yJPC9oMj4KICAgICAgICA8YnV0dG9uIGNs
YXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iaW1wb3J0LWRpYWxvZyI+5YWz
6ZetPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlk
PSJpbXAtZGVzYyI+5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo
5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb5YiG57uE5ZCN5Y+v5aGr5Lit5paH5oiW6Iux5paHIElE
77yM55yB55Wl5YiG57uE5pe26buY6K6k5b2S5YWl5b2T5YmN5YiG57uE44CCPC9wPgogICAgICA8
ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjhweCI+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1w
LWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5jc3bvvIjmjqjojZAgwrcg6Leo5YiG57uE5YWo6YeP
5qC85byP77yJPC9zdHJvbmc+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiIgc3R5
bGU9Im1hcmdpbi10b3A6M3B4Ij5ncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZDxicj7kuK3mlofo
rrrmloflupMsaHR0cHM6Ly93d3cuY25raS5uZXQs5Lit5Zu955+l572RLDE8YnI+Y3VzdG9tLGxp
Yi5uZXUuZWR1LmNuLOS4nOWMl+Wkp+WtpuWbvuS5pummhiwxPC9kaXY+CiAgICAgICAgPC9kaXY+
CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5qc29u77yI
5pys5o6n5Yi25Y+w44CM5a+85Ye6IEpTT07jgI3lhajph4/lpIfku73vvIk8L3N0cm9uZz4KICAg
ICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPuWM
heWQqyA0IOS4quWIhue7hOeahOmihOiuvuW8gOWFs+eKtuaAgeS4juWFqOmDqOaWsOWinuinhOWI
me+8jOWPr+ebtOaOpeS4gOmUruWbnuWvvDwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxk
aXYgY2xhc3M9ImltcC1ib3giPgogICAgICAgICAgPHN0cm9uZz4ueWFtbCAvIC55bWzvvIhDbGFz
aCDop4TliJnmlofku7bvvIzlvZLlhaXlvZPliY3liIbnu4TvvIk8L3N0cm9uZz4KICAgICAgICAg
IDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPi0gRE9NQUlO
LVNVRkZJWCxjbmtpLm5ldDxicj4tIERPTUFJTixpZWVleHBsb3JlLmllZWUub3JnPC9kaXY+CiAg
ICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8bGFiZWwgc3R5bGU9ImRpc3BsYXk6Zmxl
eDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweDtmb250LXNpemU6MTJweDtjb2xvcjp2YXIoLS10
ZXh0KTtjdXJzb3I6cG9pbnRlcjtwYWRkaW5nOjhweCAxMHB4O2JvcmRlci1yYWRpdXM6MTBweDti
YWNrZ3JvdW5kOnZhcigtLXN1cmZhY2UtMikiPgogICAgICAgIDxpbnB1dCB0eXBlPSJjaGVja2Jv
eCIgaWQ9ImltcC1vdmVyd3JpdGUiIHN0eWxlPSJ3aWR0aDoxNXB4O2hlaWdodDoxNXB4O21hcmdp
bjowO2FjY2VudC1jb2xvcjp2YXIoLS1hY2NlbnQpIj4KICAgICAgICA8c3Bhbj48c3Ryb25nPuim
hueblueOsOacieaWsOWinuinhOWIme+8iOaVtOacuui/mOWOn++8iTwvc3Ryb25nPjxzcGFuIGNs
YXNzPSJ2LXN1YiIgc3R5bGU9ImRpc3BsYXk6YmxvY2s7Zm9udC1zaXplOjExcHgiPuS4jeWLvumA
ieWImeWinumHj+WQiOW5tuW5tuabtOaWsOWQjOWfn+WQjeadoeebru+8m+WLvumAieWwhua4heep
uuWOn+acieaWsOWinuinhOWImeW5tuaMieaWh+S7tui/mOWOnzwvc3Bhbj48L3NwYW4+CiAgICAg
IDwvbGFiZWw+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIiBzdHlsZT0ianVzdGlm
eS1jb250ZW50OnNwYWNlLWJldHdlZW4iPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIg
dHlwZT0iYnV0dG9uIiBpZD0iaW1wLWNzdi10cGwtYnRuIj7kuIvovb0gQ1NWIOaooeadvzwvYnV0
dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IHNtIiB0eXBlPSJidXR0b24i
IGlkPSJpbXAtcGljay1maWxlLWJ0biI+6YCJ5oup5paH5Lu25a+85YWlPC9idXR0b24+CiAgICAg
IDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDxkaXYgY2xhc3M9InRvYXN0IiBpZD0i
dG9hc3QiIGFyaWEtbGl2ZT0icG9saXRlIj48L2Rpdj4KCiAgPHNjcmlwdD4KICAgICgoKSA9PiB7
CiAgICAgICd1c2Ugc3RyaWN0JzsKCiAgICAgIGNvbnN0ICQgPSBzZWwgPT4gZG9jdW1lbnQucXVl
cnlTZWxlY3RvcihzZWwpOwogICAgICBjb25zdCAkJCA9IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNl
bGVjdG9yQWxsKHNlbCk7CgogICAgICBjb25zdCBjYXJkc0JveCA9ICQoJyNjYXJkcy1ib3gnKTsK
ICAgICAgY29uc3QgdGFibGVCb3ggPSAkKCcjdGFibGUtYm94Jyk7CiAgICAgIGNvbnN0IHRhYmxl
Qm9keSA9ICQoJyN0YWJsZS1ib2R5Jyk7CiAgICAgIGNvbnN0IGRyYXdlck1hc2sgPSAkKCcjZHJh
d2VyLW1hc2snKTsKICAgICAgY29uc3QgZHJhd2VyID0gJCgnI2RyYXdlcicpOwogICAgICBjb25z
dCBjcmVhdGVEaWFsb2cgPSAkKCcjY3JlYXRlLWRpYWxvZycpOwogICAgICBjb25zdCByZXNldERp
YWxvZyA9ICQoJyNyZXNldC1kaWFsb2cnKTsKICAgICAgY29uc3QgcmVzZXRSZXN1bHREaWFsb2cg
PSAkKCcjcmVzZXQtcmVzdWx0LWRpYWxvZycpOwogICAgICBjb25zdCBkZWxldGVEaWFsb2cgPSAk
KCcjZGVsZXRlLWRpYWxvZycpOwogICAgICBjb25zdCBpbXBvcnREaWFsb2cgPSAkKCcjaW1wb3J0
LWRpYWxvZycpOwogICAgICBjb25zdCBydWxlc05hdiA9ICQoJyNydWxlcy1uYXYnKTsKICAgICAg
Y29uc3QgcnVsZXNEZXRhaWwgPSAkKCcjcnVsZXMtZGV0YWlsJyk7CgogICAgICBjb25zdCBzdGF0
ZSA9IHsKICAgICAgICB1c2VyczogW10sCiAgICAgICAgdG9kYXlDbjogJycsCiAgICAgICAgYWN0
aXZlVGFiOiAnbWFpbicsCiAgICAgICAgdmlld01vZGU6ICdjYXJkJywKICAgICAgICBkcmF3ZXJV
c2VyOiBudWxsLAogICAgICAgIHJlc2V0UmVzdWx0VXJsOiAnJywKICAgICAgICBidXN5OiBmYWxz
ZSwKICAgICAgICBsb2FkaW5nOiBmYWxzZSwKICAgICAgICBzeXNMb2FkaW5nOiBmYWxzZSwKICAg
ICAgICBzaWduYXR1cmU6ICcnLAogICAgICAgIHVzZXJzRGlyZWN0U2lnOiAnJywKICAgICAgICBz
ZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwKICAgICAgICBzZXR0aW5nc0RpcnR5OiBmYWxzZSwKICAg
ICAgICBhdXRvRGlzYWJsZTogZmFsc2UsCiAgICAgICAgd2F2ZTogQXJyYXkoNjApLmZpbGwoMCks
CiAgICAgICAgaGlzdFVzZXI6ICcnLAogICAgICAgIGhpc3RVc2VyU2lnOiAnJywKICAgICAgICBo
aXN0TG9hZGluZzogZmFsc2UsCiAgICAgICAgaGlzdFNlcmllczogW10sCiAgICAgICAgZHJMb2Fk
ZWQ6IGZhbHNlLAogICAgICAgIGRyTG9hZGluZzogZmFsc2UsCiAgICAgICAgZHJTYXZpbmc6IGZh
bHNlLAogICAgICAgIGRyQWN0aXZlQ2F0OiAnY25fcGFwZXJzJywKICAgICAgICBkckRhdGE6IHsK
ICAgICAgICAgIHByZXNldHM6IHt9LAogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IFsnY3VzdG9t
J10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBbXSwKICAgICAgICAgIGN1c3RvbV9lbnRy
aWVzOiBbXSwKICAgICAgICAgIGFsbF9ncm91cHM6IFsnY25fcGFwZXJzJywgJ2VuX3BhcGVycycs
ICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddCiAgICAgICAgfQogICAgICB9OwoKICAgICAgbGV0
IHRvYXN0VGltZXIgPSBudWxsOwoKICAgICAgLyogVGhlbWUgcGVyc2lzdGVuY2UgKi8KICAgICAg
ZnVuY3Rpb24gYXBwbHlUaGVtZSh0aGVtZSkgewogICAgICAgIGNvbnN0IGlzRGFyayA9IHRoZW1l
ID09PSAnZGFyayc7CiAgICAgICAgaWYgKGlzRGFyaykgZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50
LnNldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScsICdkYXJrJyk7CiAgICAgICAgZWxzZSBkb2N1bWVu
dC5kb2N1bWVudEVsZW1lbnQucmVtb3ZlQXR0cmlidXRlKCdkYXRhLXRoZW1lJyk7CiAgICAgICAg
JCgnI3RoZW1lLWJ0bicpLnRleHRDb250ZW50ID0gaXNEYXJrID8gJ+a1heiJsicgOiAn5rex6Imy
JzsKICAgICAgICB0cnkgeyBsb2NhbFN0b3JhZ2Uuc2V0SXRlbSgnc2JfYWRtaW5fdGhlbWUnLCBp
c0RhcmsgPyAnZGFyaycgOiAnbGlnaHQnKTsgfSBjYXRjaCAoXykge30KICAgICAgfQogICAgICB0
cnkgewogICAgICAgIGFwcGx5VGhlbWUobG9jYWxTdG9yYWdlLmdldEl0ZW0oJ3NiX2FkbWluX3Ro
ZW1lJykgPT09ICdkYXJrJyA/ICdkYXJrJyA6ICdsaWdodCcpOwogICAgICB9IGNhdGNoIChfKSB7
CiAgICAgICAgYXBwbHlUaGVtZSgnbGlnaHQnKTsKICAgICAgfQogICAgICAkKCcjdGhlbWUtYnRu
JykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXNEYXJr
ID0gZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LmdldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScpID09
PSAnZGFyayc7CiAgICAgICAgYXBwbHlUaGVtZShpc0RhcmsgPyAnbGlnaHQnIDogJ2RhcmsnKTsK
ICAgICAgfSk7CgogICAgICAvKiBUYWIgbmF2aWdhdGlvbiAqLwogICAgICBmdW5jdGlvbiBzd2l0
Y2hUYWIodGFiSWQpIHsKICAgICAgICBzdGF0ZS5hY3RpdmVUYWIgPSB0YWJJZDsKICAgICAgICAk
JCgnLnBpbGwtdGFiJykuZm9yRWFjaChidG4gPT4gYnRuLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2
ZScsIGJ0bi5kYXRhc2V0LnRhYiA9PT0gdGFiSWQpKTsKICAgICAgICAkJCgnLnZpZXcnKS5mb3JF
YWNoKHZpZXcgPT4gdmlldy5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCB2aWV3LmlkID09PSBg
dGFiLSR7dGFiSWR9YCkpOwogICAgICAgIGlmICh0YWJJZCA9PT0gJ3J1bGVzJykgewogICAgICAg
ICAgaWYgKCFzdGF0ZS5kckxvYWRlZCkgbG9hZERpcmVjdFJ1bGVzKCk7CiAgICAgICAgICBlbHNl
IHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9CiAgICAgICQkKCcucGlsbC10
YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBz
d2l0Y2hUYWIoYnRuLmRhdGFzZXQudGFiKSkpOwogICAgICAkKCcjZ290by1zZXR0aW5ncy1idG4n
KS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHN3aXRjaFRhYignc2V0dGluZ3MnKSk7
CgogICAgICAvKiBIZWxwZXJzICovCiAgICAgIGNvbnN0IGVzY2FwZUh0bWwgPSB2YWwgPT4gU3Ry
aW5nKHZhbCA/PyAnJykucmVwbGFjZSgvWyY8PiInXS9nLCBjaCA9PiAoCiAgICAgICAgeyAnJic6
ICcmYW1wOycsICc8JzogJyZsdDsnLCAnPic6ICcmZ3Q7JywgJyInOiAnJnF1b3Q7JywgIiciOiAn
JiMzOTsnIH1bY2hdCiAgICAgICkpOwoKICAgICAgZnVuY3Rpb24gZm9ybWF0Qnl0ZXModmFsKSB7
CiAgICAgICAgY29uc3QgYnl0ZXMgPSBOdW1iZXIodmFsIHx8IDApOwogICAgICAgIGNvbnN0IHVu
aXRzID0gWydCJywgJ0tCJywgJ01CJywgJ0dCJywgJ1RCJ107CiAgICAgICAgaWYgKCFOdW1iZXIu
aXNGaW5pdGUoYnl0ZXMpIHx8IGJ5dGVzIDw9IDApIHJldHVybiAnMCBCJzsKICAgICAgICBjb25z
dCBpZHggPSBNYXRoLm1pbihNYXRoLmZsb29yKE1hdGgubG9nKGJ5dGVzKSAvIE1hdGgubG9nKDEw
MjQpKSwgdW5pdHMubGVuZ3RoIC0gMSk7CiAgICAgICAgcmV0dXJuIGAkeyhieXRlcyAvICgxMDI0
ICoqIGlkeCkpLnRvRml4ZWQoaWR4IDwgMyA/IDEgOiAyKX0gJHt1bml0c1tpZHhdfWA7CiAgICAg
IH0KCiAgICAgIGZ1bmN0aW9uIGZvcm1hdFNwZWVkKHZhbCkgewogICAgICAgIGlmICh2YWwgPT09
IG51bGwgfHwgdmFsID09PSB1bmRlZmluZWQpIHJldHVybiAn4oCUJzsKICAgICAgICBjb25zdCBi
cHMgPSBOdW1iZXIodmFsKTsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShicHMpIHx8IGJw
cyA8IDApIHJldHVybiAn4oCUJzsKICAgICAgICBpZiAoYnBzIDwgMTAyNCkgcmV0dXJuIGAke01h
dGgucm91bmQoYnBzKX0gQi9zYDsKICAgICAgICByZXR1cm4gYCR7Zm9ybWF0Qnl0ZXMoYnBzKX0v
c2A7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldFRvZGF5Q24oKSB7CiAgICAgICAgaWYgKHN0
YXRlLnRvZGF5Q24gJiYgL15cZHs0fS1cZHsyfS1cZHsyfSQvLnRlc3Qoc3RhdGUudG9kYXlDbikp
IHJldHVybiBzdGF0ZS50b2RheUNuOwogICAgICAgIHJldHVybiBuZXcgRGF0ZShEYXRlLm5vdygp
ICsgOCAqIDM2MDAgKiAxMDAwKS50b0lTT1N0cmluZygpLnNsaWNlKDAsIDEwKTsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcGFyc2VZbWRVdGMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxk
ezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSBy
ZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gRGF0ZS5VVEMoTnVtYmVyKG1bMV0pLCBOdW1iZXIo
bVsyXSkgLSAxLCBOdW1iZXIobVszXSkpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBleHBpcnlC
YWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1c2VyLmlzX2FkbWluIHx8ICF1c2VyLmV4cGly
ZXNfYXQpIHJldHVybiAnJzsKICAgICAgICBjb25zdCBleHBNcyA9IHBhcnNlWW1kVXRjKHVzZXIu
ZXhwaXJlc19hdCk7CiAgICAgICAgY29uc3QgdG9kYXlNcyA9IHBhcnNlWW1kVXRjKGdldFRvZGF5
Q24oKSk7CiAgICAgICAgaWYgKGV4cE1zID09PSBudWxsIHx8IHRvZGF5TXMgPT09IG51bGwpIHsK
ICAgICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVIdG1s
KHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRheXMg
PSBNYXRoLnJvdW5kKChleHBNcyAtIHRvZGF5TXMpIC8gODY0MDAwMDApOwogICAgICAgIGlmIChk
YXlzIDwgMCkgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UgZGFuZ2VyIj7lt7Lov4fmnJ8gJHtl
c2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgICAgaWYgKGRheXMgPT09
IDApIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIHdhcm4iPuS7iuaXpeWIsOacnyAke2VzY2Fw
ZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICBpZiAoZGF5cyA8PSA3KSBy
ZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3YXJuIj4ke2VzY2FwZUh0bWwodXNlci5leHBpcmVz
X2F0KX0gwrcg5YmpJHtkYXlzfeWkqTwvc3Bhbj5gOwogICAgICAgIHJldHVybiBgPHNwYW4gY2xh
c3M9ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN0YXR1c0JhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAg
aWYgKHVzZXIuZW5hYmxlZCkgcmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UgZ29vZCI+5ZCv55So
5LitPC9zcGFuPic7CiAgICAgICAgY29uc3QgcmVhc29uTWFwID0geyBtYW51YWw6ICfmiYvliqjl
gZznlKgnLCBxdW90YTogJ+i2hemineWBnOeUqCcsIGV4cGlyZWQ6ICfliLDmnJ/lgZznlKgnIH07
CiAgICAgICAgY29uc3QgbGFiZWwgPSByZWFzb25NYXBbdXNlci5kaXNhYmxlZF9yZWFzb25dIHx8
ICflt7LlgZznlKgnOwogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIGRhbmdlciI+
JHtsYWJlbH08L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gbW9kZUJhZGdlSHRtbCh1
c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnKSByZXR1cm4gJzxz
cGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiPuW4uOinhOWIhua1gTwvc3Bhbj4nOwogICAgICAgIHJl
dHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIj7moKHlm63lhY3mtYE8L3NwYW4+JzsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcG9ydHNUZXh0KHVzZXIpIHsKICAgICAgICBjb25zdCBwYXJ0cyA9IFtg
SHkyICR7dXNlci5oeXN0ZXJpYTJfcG9ydH1gXTsKICAgICAgICBpZiAodXNlci50dWljX3BvcnQp
IHBhcnRzLnB1c2goYFRVSUMgJHt1c2VyLnR1aWNfcG9ydH1gKTsKICAgICAgICByZXR1cm4gcGFy
dHMuam9pbignIMK3ICcpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBxdW90YVBhcnRzKHVzZXIp
IHsKICAgICAgICBjb25zdCB0b3RhbCA9IE51bWJlcih1c2VyLmRpc3BsYXlfdG90YWxfYnl0ZXMg
fHwgMCk7CiAgICAgICAgY29uc3QgdXNlZCA9IE51bWJlcih1c2VyLmRpc3BsYXlfdXNlZF9ieXRl
cyB8fCAwKTsKICAgICAgICBjb25zdCBwY3QgPSB0b3RhbCA+IDAgPyBNYXRoLm1pbigxMDAsICh1
c2VkIC8gdG90YWwpICogMTAwKSA6IDA7CiAgICAgICAgY29uc3QgbGV2ZWwgPSBwY3QgPj0gMTAw
ID8gJ2RhbmdlcicgOiBwY3QgPj0gODAgPyAnd2FybicgOiAnJzsKICAgICAgICByZXR1cm4geyB0
b3RhbCwgdXNlZCwgcGN0LCBsZXZlbCB9OwogICAgICB9CgogICAgICBmdW5jdGlvbiB0b2FzdCht
c2csIGlzRXJyb3IgPSBmYWxzZSkgewogICAgICAgIGNvbnN0IGVsID0gJCgnI3RvYXN0Jyk7CiAg
ICAgICAgZWwudGV4dENvbnRlbnQgPSBtc2c7CiAgICAgICAgZWwuY2xhc3NOYW1lID0gYHRvYXN0
IHNob3cke2lzRXJyb3IgPyAnIGVycm9yJyA6ICcnfWA7CiAgICAgICAgY2xlYXJUaW1lb3V0KHRv
YXN0VGltZXIpOwogICAgICAgIHRvYXN0VGltZXIgPSBzZXRUaW1lb3V0KCgpID0+IHsgZWwuY2xh
c3NOYW1lID0gJ3RvYXN0JzsgfSwgMjgwMCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNldEVy
cm9yKG1zZyA9ICcnKSB7CiAgICAgICAgY29uc3QgcGFuZWwgPSAkKCcjZXJyb3ItcGFuZWwnKTsK
ICAgICAgICBjb25zdCBkb3QgPSAkKCcjY29ubi1kb3QnKTsKICAgICAgICBwYW5lbC50ZXh0Q29u
dGVudCA9IG1zZzsKICAgICAgICBwYW5lbC5zdHlsZS5kaXNwbGF5ID0gbXNnID8gJ2Jsb2NrJyA6
ICdub25lJzsKICAgICAgICBkb3QuY2xhc3NMaXN0LnRvZ2dsZSgnZXJyb3InLCBCb29sZWFuKG1z
ZykpOwogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBjb3B5VGV4dCh0ZXh0LCBzdWNjZXNz
TXNnKSB7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGlmIChuYXZpZ2F0b3IuY2xpcGJvYXJkICYm
IG5hdmlnYXRvci5jbGlwYm9hcmQud3JpdGVUZXh0KSB7CiAgICAgICAgICAgIGF3YWl0IG5hdmln
YXRvci5jbGlwYm9hcmQud3JpdGVUZXh0KHRleHQpOwogICAgICAgICAgfSBlbHNlIHsKICAgICAg
ICAgICAgdGhyb3cgbmV3IEVycm9yKCdmYWxsYmFjaycpOwogICAgICAgICAgfQogICAgICAgICAg
aWYgKHN1Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgcmV0dXJuIHRydWU7
CiAgICAgICAgfSBjYXRjaCAoXykgewogICAgICAgICAgdHJ5IHsKICAgICAgICAgICAgY29uc3Qg
YXJlYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ3RleHRhcmVhJyk7CiAgICAgICAgICAgIGFy
ZWEudmFsdWUgPSB0ZXh0OwogICAgICAgICAgICBhcmVhLnN0eWxlLnBvc2l0aW9uID0gJ2ZpeGVk
JzsKICAgICAgICAgICAgYXJlYS5zdHlsZS5vcGFjaXR5ID0gJzAnOwogICAgICAgICAgICBkb2N1
bWVudC5ib2R5LmFwcGVuZENoaWxkKGFyZWEpOwogICAgICAgICAgICBhcmVhLnNlbGVjdCgpOwog
ICAgICAgICAgICBkb2N1bWVudC5leGVjQ29tbWFuZCgnY29weScpOwogICAgICAgICAgICBhcmVh
LnJlbW92ZSgpOwogICAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7
CiAgICAgICAgICAgIHJldHVybiB0cnVlOwogICAgICAgICAgfSBjYXRjaCAoX18pIHsKICAgICAg
ICAgICAgdG9hc3QoJ+WkjeWItuWksei0pe+8jOivt+aJi+WKqOWkjeWIticsIHRydWUpOwogICAg
ICAgICAgICByZXR1cm4gZmFsc2U7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICB9CgogICAg
ICBhc3luYyBmdW5jdGlvbiByZXF1ZXN0KHBhdGgsIG9wdGlvbnMgPSB7fSkgewogICAgICAgIGNv
bnN0IGhlYWRlcnMgPSB7IEFjY2VwdDogJ2FwcGxpY2F0aW9uL2pzb24nLCAuLi4ob3B0aW9ucy5o
ZWFkZXJzIHx8IHt9KSB9OwogICAgICAgIGlmIChvcHRpb25zLm1ldGhvZCAmJiBvcHRpb25zLm1l
dGhvZCAhPT0gJ0dFVCcpIHsKICAgICAgICAgIGhlYWRlcnNbJ1gtU0ItQWRtaW4nXSA9ICcxJzsK
ICAgICAgICAgIGhlYWRlcnNbJ0NvbnRlbnQtVHlwZSddID0gJ2FwcGxpY2F0aW9uL2pzb24nOwog
ICAgICAgIH0KICAgICAgICBjb25zdCByZXNwID0gYXdhaXQgZmV0Y2goYC9hZG1pbi9hcGkke3Bh
dGh9YCwgewogICAgICAgICAgY2FjaGU6ICduby1zdG9yZScsCiAgICAgICAgICBjcmVkZW50aWFs
czogJ3NhbWUtb3JpZ2luJywKICAgICAgICAgIC4uLm9wdGlvbnMsCiAgICAgICAgICBoZWFkZXJz
CiAgICAgICAgfSk7CiAgICAgICAgbGV0IGRhdGEgPSB7fTsKICAgICAgICB0cnkgeyBkYXRhID0g
YXdhaXQgcmVzcC5qc29uKCk7IH0gY2F0Y2ggKF8pIHt9CiAgICAgICAgaWYgKCFyZXNwLm9rKSB0
aHJvdyBuZXcgRXJyb3IoZGF0YS5lcnJvciB8fCBg6K+35rGC5aSx6LSl77yIJHtyZXNwLnN0YXR1
c33vvIlgKTsKICAgICAgICByZXR1cm4gZGF0YTsKICAgICAgfQoKICAgICAgLyogUmVuZGVyIDYw
LXNlY29uZCBXYXZlZm9ybSBTVkcgKi8KICAgICAgZnVuY3Rpb24gZHJhd1dhdmUoKSB7CiAgICAg
ICAgY29uc3Qgc3ZnID0gJCgnI21pbmktd2F2ZScpOwogICAgICAgIGNvbnN0IHcgPSA0ODAsIGgg
PSA1OCwgcGFkVG9wID0gNiwgcGFkQm90ID0gNDsKICAgICAgICBjb25zdCBwZWFrID0gTWF0aC5t
YXgoMTAyNCwgLi4uc3RhdGUud2F2ZSk7CiAgICAgICAgY29uc3QgcHRzID0gc3RhdGUud2F2ZS5t
YXAoKHYsIGkpID0+IHsKICAgICAgICAgIGNvbnN0IHggPSAoaSAqIHcgLyAoc3RhdGUud2F2ZS5s
ZW5ndGggLSAxKSkudG9GaXhlZCgxKTsKICAgICAgICAgIGNvbnN0IHkgPSAoaCAtIHBhZEJvdCAt
IChNYXRoLm1heCgwLCB2KSAvIHBlYWspICogKGggLSBwYWRUb3AgLSBwYWRCb3QpKS50b0ZpeGVk
KDEpOwogICAgICAgICAgcmV0dXJuIFt4LCB5XTsKICAgICAgICB9KTsKICAgICAgICBjb25zdCBk
ID0gcHRzLm1hcCgocCwgaSkgPT4gYCR7aSA/ICdMJyA6ICdNJ30ke3BbMF19LCR7cFsxXX1gKS5q
b2luKCcgJyk7CiAgICAgICAgY29uc3QgYXJlYSA9IGAke2R9IEwke3d9LCR7aH0gTDAsJHtofSBa
YDsKICAgICAgICBzdmcuaW5uZXJIVE1MID0gYDxwYXRoIGQ9IiR7YXJlYX0iIGZpbGw9InZhcigt
LWFjY2VudCkiIG9wYWNpdHk9IjAuMTIiLz48cGF0aCBkPSIke2R9IiBmaWxsPSJub25lIiBzdHJv
a2U9InZhcigtLWFjY2VudCkiIHN0cm9rZS13aWR0aD0iMiIgc3Ryb2tlLWxpbmVjYXA9InJvdW5k
IiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8+YDsKICAgICAgICBjb25zdCBtYXhPYnNlcnZlZCA9
IE1hdGgubWF4KC4uLnN0YXRlLndhdmUpOwogICAgICAgICQoJyN3YXZlLW1ldGEnKS50ZXh0Q29u
dGVudCA9IGDlhajkvZPnlKjmiLfkuIrkvKDkuI7kuIvovb3lkIjorqEgwrcgNjDnp5Lls7DlgLwg
JHtmb3JtYXRTcGVlZChtYXhPYnNlcnZlZCl9YDsKICAgICAgfQoKICAgICAgLyogMzAtZGF5IERh
aWx5IFRyYWZmaWMgSGlzdG9yeSBTVkcgQmFyIENoYXJ0ICg2MHMgcG9sbGluZykgKi8KICAgICAg
ZnVuY3Rpb24gc3luY0hpc3RvcnlVc2VyT3B0aW9ucygpIHsKICAgICAgICBjb25zdCBzZWxlY3Qg
PSAkKCcjaGlzdC11c2VyLXNlbGVjdCcpOwogICAgICAgIGNvbnN0IHNpZyA9IHN0YXRlLnVzZXJz
Lm1hcCh1ID0+IGAke3UudXNlcm5hbWV9OiR7dS5ub3RlIHx8ICcnfWApLmpvaW4oJ3wnKTsKICAg
ICAgICBpZiAoc2lnID09PSBzdGF0ZS5oaXN0VXNlclNpZykgcmV0dXJuOwogICAgICAgIHN0YXRl
Lmhpc3RVc2VyU2lnID0gc2lnOwogICAgICAgIGNvbnN0IHByZXYgPSBzdGF0ZS5oaXN0VXNlcjsK
ICAgICAgICBjb25zdCBzdGlsbEV4aXN0cyA9ICFwcmV2IHx8IHN0YXRlLnVzZXJzLnNvbWUodSA9
PiB1LnVzZXJuYW1lID09PSBwcmV2KTsKICAgICAgICBjb25zdCBuZXh0VmFsID0gc3RpbGxFeGlz
dHMgPyBwcmV2IDogJyc7CiAgICAgICAgc2VsZWN0LmlubmVySFRNTCA9ICc8b3B0aW9uIHZhbHVl
PSIiPuWFqOacjeaAu+iuoTwvb3B0aW9uPicgKyBzdGF0ZS51c2Vycy5tYXAodSA9PiB7CiAgICAg
ICAgICBjb25zdCBsYWJlbCA9IHUubm90ZSA/IGAke3UudXNlcm5hbWV977yIJHt1Lm5vdGV977yJ
YCA6IHUudXNlcm5hbWU7CiAgICAgICAgICByZXR1cm4gYDxvcHRpb24gdmFsdWU9IiR7ZXNjYXBl
SHRtbCh1LnVzZXJuYW1lKX0iPiR7ZXNjYXBlSHRtbChsYWJlbCl9PC9vcHRpb24+YDsKICAgICAg
ICB9KS5qb2luKCcnKTsKICAgICAgICBzdGF0ZS5oaXN0VXNlciA9IG5leHRWYWw7CiAgICAgICAg
c2VsZWN0LnZhbHVlID0gbmV4dFZhbDsKICAgICAgICBpZiAoIXN0aWxsRXhpc3RzKSBsb2FkSGlz
dG9yeSgpOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJIaXN0b3J5Q2hhcnQoZGF0YSkg
ewogICAgICAgIGNvbnN0IHNlcmllcyA9IEFycmF5LmlzQXJyYXkoZGF0YS5zZXJpZXMpID8gZGF0
YS5zZXJpZXMgOiBbXTsKICAgICAgICBzdGF0ZS5oaXN0U2VyaWVzID0gc2VyaWVzOwogICAgICAg
ICQoJyNoaXN0LXRvdGFsLWJhZGdlJykudGV4dENvbnRlbnQgPSBg5ZCI6K6hICR7Zm9ybWF0Qnl0
ZXMoZGF0YS50b3RhbF91c2VkX2J5dGVzIHx8IDApfWA7CiAgICAgICAgY29uc3Qgc3ZnID0gJCgn
I2hpc3Qtc3ZnJyk7CiAgICAgICAgY29uc3QgdGlwID0gJCgnI2hpc3QtdG9vbHRpcCcpOwogICAg
ICAgIHRpcC5jbGFzc0xpc3QucmVtb3ZlKCdzaG93Jyk7CgogICAgICAgIGNvbnN0IHcgPSA0ODAs
IGggPSAxMTIsIHBhZEwgPSA0NiwgcGFkUiA9IDYsIHBhZFQgPSAxMCwgcGFkQiA9IDE4OwogICAg
ICAgIGNvbnN0IHBsb3RXID0gdyAtIHBhZEwgLSBwYWRSOwogICAgICAgIGNvbnN0IHBsb3RIID0g
aCAtIHBhZFQgLSBwYWRCOwogICAgICAgIGNvbnN0IGJhc2VZID0gcGFkVCArIHBsb3RIOwoKICAg
ICAgICBpZiAoIXNlcmllcy5sZW5ndGgpIHsKICAgICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgPGxp
bmUgeDE9IiR7cGFkTH0iIHkxPSIke2Jhc2VZfSIgeDI9IiR7dyAtIHBhZFJ9IiB5Mj0iJHtiYXNl
WX0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS13aWR0aD0iMSIvPgogICAgICAgICAgICA8
dGV4dCB4PSIke3BhZEwgKyBwbG90VyAvIDJ9IiB5PSIke3BhZFQgKyBwbG90SCAvIDJ9IiB0ZXh0
LWFuY2hvcj0ibWlkZGxlIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTEiPui/kSAz
MCDlpKnmmoLml6DmtYHph4/orrDlvZU8L3RleHQ+YDsKICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CgogICAgICAgIGNvbnN0IG1heFZhbCA9IE1hdGgubWF4KDAsIC4uLnNlcmllcy5tYXAoZCA9
PiBOdW1iZXIoZC51c2VkX2J5dGVzIHx8IDApKSk7CiAgICAgICAgY29uc3QgYWxsWmVybyA9IG1h
eFZhbCA8PSAwOwogICAgICAgIGNvbnN0IG4gPSBzZXJpZXMubGVuZ3RoOwogICAgICAgIGNvbnN0
IHNsb3QgPSBwbG90VyAvIG47CiAgICAgICAgY29uc3QgYmFyVyA9IE1hdGgubWF4KDUsIE1hdGgu
bWluKDEwLCBzbG90IC0gNCkpOwoKICAgICAgICBjb25zdCBndWlkZXMgPSBbCiAgICAgICAgICBg
PGxpbmUgeDE9IiR7cGFkTH0iIHkxPSIke3BhZFR9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke3Bh
ZFR9IiBzdHJva2U9InZhcigtLWxpbmUpIiBzdHJva2UtZGFzaGFycmF5PSIzIDMiIHN0cm9rZS13
aWR0aD0iMSIvPmAsCiAgICAgICAgICBgPGxpbmUgeDE9IiR7cGFkTH0iIHkxPSIke3BhZFQgKyBw
bG90SCAvIDJ9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke3BhZFQgKyBwbG90SCAvIDJ9IiBzdHJv
a2U9InZhcigtLWxpbmUpIiBzdHJva2UtZGFzaGFycmF5PSIzIDMiIHN0cm9rZS13aWR0aD0iMSIv
PmAsCiAgICAgICAgICBgPGxpbmUgeDE9IiR7cGFkTH0iIHkxPSIke2Jhc2VZfSIgeDI9IiR7dyAt
IHBhZFJ9IiB5Mj0iJHtiYXNlWX0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS13aWR0aD0i
MSIvPmAKICAgICAgICBdOwoKICAgICAgICBjb25zdCB5TGFiZWxzID0gYWxsWmVybwogICAgICAg
ICAgPyBgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7YmFzZVkgKyAzfSIgdGV4dC1hbmNob3I9
ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4wIEI8L3RleHQ+YAogICAg
ICAgICAgOiBgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7cGFkVCArIDR9IiB0ZXh0LWFuY2hv
cj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPiR7ZXNjYXBlSHRtbChm
b3JtYXRCeXRlcyhtYXhWYWwpKX08L3RleHQ+CiAgICAgICAgICAgICA8dGV4dCB4PSIke3BhZEwg
LSA1fSIgeT0iJHtwYWRUICsgcGxvdEggLyAyICsgM30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9
InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKG1h
eFZhbCAvIDIpKX08L3RleHQ+CiAgICAgICAgICAgICA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0i
JHtiYXNlWSArIDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQt
c2l6ZT0iMTAiPjA8L3RleHQ+YDsKCiAgICAgICAgY29uc3QgeEluZGljZXMgPSBBcnJheS5mcm9t
KG5ldyBTZXQoWzAsIE1hdGguZmxvb3IoKG4gLSAxKSAvIDIpLCBuIC0gMV0pKTsKICAgICAgICBj
b25zdCB4TGFiZWxzID0geEluZGljZXMubWFwKGlkeCA9PiB7CiAgICAgICAgICBjb25zdCBjeCA9
IHBhZEwgKyBpZHggKiBzbG90ICsgc2xvdCAvIDI7CiAgICAgICAgICBjb25zdCBhbmNob3IgPSBp
ZHggPT09IDAgPyAnc3RhcnQnIDogaWR4ID09PSBuIC0gMSA/ICdlbmQnIDogJ21pZGRsZSc7CiAg
ICAgICAgICBjb25zdCB4UG9zID0gaWR4ID09PSAwID8gcGFkTCA6IGlkeCA9PT0gbiAtIDEgPyAo
dyAtIHBhZFIpIDogY3g7CiAgICAgICAgICBjb25zdCBsYWJlbCA9IFN0cmluZyhzZXJpZXNbaWR4
XS5kYXkgfHwgJycpLnNsaWNlKDUpOwogICAgICAgICAgcmV0dXJuIGA8dGV4dCB4PSIke3hQb3Mu
dG9GaXhlZCgxKX0iIHk9IiR7aCAtIDN9IiB0ZXh0LWFuY2hvcj0iJHthbmNob3J9IiBmaWxsPSJ2
YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPiR7ZXNjYXBlSHRtbChsYWJlbCl9PC90ZXh0PmA7
CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IGJhcnMgPSBzZXJpZXMubWFwKChp
dGVtLCBpKSA9PiB7CiAgICAgICAgICBjb25zdCB2YWwgPSBOdW1iZXIoaXRlbS51c2VkX2J5dGVz
IHx8IDApOwogICAgICAgICAgY29uc3QgeCA9IHBhZEwgKyBpICogc2xvdCArIChzbG90IC0gYmFy
VykgLyAyOwogICAgICAgICAgY29uc3QgYmggPSBhbGxaZXJvID8gMiA6ICh2YWwgPiAwID8gTWF0
aC5tYXgoMywgKHZhbCAvIG1heFZhbCkgKiAocGxvdEggLSAyKSkgOiAyKTsKICAgICAgICAgIGNv
bnN0IHkgPSBiYXNlWSAtIGJoOwogICAgICAgICAgY29uc3QgaXNaZXJvID0gdmFsIDw9IDA7CiAg
ICAgICAgICBjb25zdCByeCA9IGlzWmVybyA/IDEgOiAyLjU7CiAgICAgICAgICByZXR1cm4gYDxy
ZWN0IGNsYXNzPSJoaXN0LWJhciR7aXNaZXJvID8gJyB6ZXJvJyA6ICcnfSIgZGF0YS1oaXN0LWJh
cj0iJHtpfSIgeD0iJHt4LnRvRml4ZWQoMSl9IiB5PSIke3kudG9GaXhlZCgxKX0iIHdpZHRoPSIk
e2JhclcudG9GaXhlZCgxKX0iIGhlaWdodD0iJHtiaC50b0ZpeGVkKDEpfSIgcng9IiR7cnh9Ii8+
CiAgICAgICAgICAgIDxyZWN0IGNsYXNzPSJoaXN0LWhpdCIgZGF0YS1oaXN0LWlkeD0iJHtpfSIg
eD0iJHsocGFkTCArIGkgKiBzbG90KS50b0ZpeGVkKDEpfSIgeT0iJHtwYWRUfSIgd2lkdGg9IiR7
c2xvdC50b0ZpeGVkKDEpfSIgaGVpZ2h0PSIke3Bsb3RIfSIvPmA7CiAgICAgICAgfSkuam9pbign
Jyk7CgogICAgICAgIGNvbnN0IGVtcHR5SGludCA9IGFsbFplcm8KICAgICAgICAgID8gYDx0ZXh0
IHg9IiR7cGFkTCArIHBsb3RXIC8gMn0iIHk9IiR7cGFkVCArIHBsb3RIIC8gMiAtIDJ9IiB0ZXh0
LWFuY2hvcj0ibWlkZGxlIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTEiPui/kSAz
MCDlpKnmmoLml6DmtYHph4/orrDlvZU8L3RleHQ+YAogICAgICAgICAgOiAnJzsKCiAgICAgICAg
c3ZnLmlubmVySFRNTCA9IGAke2d1aWRlcy5qb2luKCcnKX0ke3lMYWJlbHN9JHt4TGFiZWxzfSR7
YmFyc30ke2VtcHR5SGludH1gOwogICAgICB9CgogICAgICBsZXQgaGlzdFJlcVNlcSA9IDA7CiAg
ICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWRIaXN0b3J5KGZvcmNlID0gZmFsc2UpIHsKICAgICAgICBp
ZiAoc3RhdGUuaGlzdExvYWRpbmcgJiYgIWZvcmNlKSByZXR1cm47CiAgICAgICAgY29uc3Qgc2Vx
ID0gKytoaXN0UmVxU2VxOwogICAgICAgIHN0YXRlLmhpc3RMb2FkaW5nID0gdHJ1ZTsKICAgICAg
ICB0cnkgewogICAgICAgICAgY29uc3QgcSA9IHN0YXRlLmhpc3RVc2VyID8gYCZ1c2VybmFtZT0k
e2VuY29kZVVSSUNvbXBvbmVudChzdGF0ZS5oaXN0VXNlcil9YCA6ICcnOwogICAgICAgICAgY29u
c3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoYC9oaXN0b3J5P2RheXM9MzAke3F9YCk7CiAgICAgICAg
ICBpZiAoc2VxID09PSBoaXN0UmVxU2VxKSByZW5kZXJIaXN0b3J5Q2hhcnQoZGF0YSk7CiAgICAg
ICAgfSBjYXRjaCAoXykgewogICAgICAgICAgaWYgKHNlcSA9PT0gaGlzdFJlcVNlcSkgJCgnI2hp
c3QtdG90YWwtYmFkZ2UnKS50ZXh0Q29udGVudCA9ICfliqDovb3lpLHotKUnOwogICAgICAgIH0g
ZmluYWxseSB7CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0UmVxU2VxKSBzdGF0ZS5oaXN0TG9h
ZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgJCgnI2hpc3QtdXNlci1zZWxl
Y3QnKS5hZGRFdmVudExpc3RlbmVyKCdjaGFuZ2UnLCBlID0+IHsKICAgICAgICBzdGF0ZS5oaXN0
VXNlciA9IGUudGFyZ2V0LnZhbHVlOwogICAgICAgIGxvYWRIaXN0b3J5KHRydWUpOwogICAgICB9
KTsKCiAgICAgICQoJyNoaXN0LXN2ZycpLmFkZEV2ZW50TGlzdGVuZXIoJ21vdXNlbW92ZScsIGUg
PT4gewogICAgICAgIGNvbnN0IGhpdCA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWhpc3QtaWR4
XScpOwogICAgICAgIGNvbnN0IHRpcCA9ICQoJyNoaXN0LXRvb2x0aXAnKTsKICAgICAgICBpZiAo
IWhpdCkgewogICAgICAgICAgdGlwLmNsYXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsKICAgICAgICAg
ICQkKCcjaGlzdC1zdmcgLmhpc3QtYmFyLmFjdGl2ZScpLmZvckVhY2goYiA9PiBiLmNsYXNzTGlz
dC5yZW1vdmUoJ2FjdGl2ZScpKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAg
Y29uc3QgaWR4ID0gTnVtYmVyKGhpdC5kYXRhc2V0Lmhpc3RJZHgpOwogICAgICAgIGNvbnN0IGl0
ZW0gPSBzdGF0ZS5oaXN0U2VyaWVzW2lkeF07CiAgICAgICAgaWYgKCFpdGVtKSByZXR1cm47CiAg
ICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIuY2xh
c3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICAgIGNvbnN0IGJhciA9ICQoYCNoaXN0LXN2
ZyBbZGF0YS1oaXN0LWJhcj0iJHtpZHh9Il1gKTsKICAgICAgICBpZiAoYmFyKSBiYXIuY2xhc3NM
aXN0LmFkZCgnYWN0aXZlJyk7CiAgICAgICAgdGlwLmlubmVySFRNTCA9IGA8ZGl2IHN0eWxlPSJm
b250LXdlaWdodDo3MDA7bWFyZ2luLWJvdHRvbToycHgiPiR7ZXNjYXBlSHRtbChpdGVtLmRheSl9
PC9kaXY+CiAgICAgICAgICA8ZGl2PuaAu+iuoe+8miR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhp
dGVtLnVzZWRfYnl0ZXMpKX08L2Rpdj4KICAgICAgICAgIDxkaXY+5LiK5Lyg77yaJHtlc2NhcGVI
dG1sKGZvcm1hdEJ5dGVzKGl0ZW0udXBsb2FkX2J5dGVzKSl9IMK3IOS4i+i9ve+8miR7ZXNjYXBl
SHRtbChmb3JtYXRCeXRlcyhpdGVtLmRvd25sb2FkX2J5dGVzKSl9PC9kaXY+YDsKICAgICAgICB0
aXAuY2xhc3NMaXN0LmFkZCgnc2hvdycpOwogICAgICAgIGNvbnN0IHdyYXBSZWN0ID0gJCgnI2hp
c3Qtd3JhcCcpLmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAgICAgIGNvbnN0IHRpcFcgPSB0
aXAub2Zmc2V0V2lkdGggfHwgMTYwOwogICAgICAgIGNvbnN0IHJhdGlvID0gKGlkeCArIDAuNSkg
LyBNYXRoLm1heCgxLCBzdGF0ZS5oaXN0U2VyaWVzLmxlbmd0aCk7CiAgICAgICAgY29uc3QgYXBw
cm94WCA9IDQ2ICsgcmF0aW8gKiAod3JhcFJlY3Qud2lkdGggLSA1Mik7CiAgICAgICAgY29uc3Qg
bGVmdCA9IHJhdGlvID4gMC41NQogICAgICAgICAgPyBNYXRoLm1heCg0LCBhcHByb3hYIC0gdGlw
VyAtIDEwKQogICAgICAgICAgOiBNYXRoLm1pbih3cmFwUmVjdC53aWR0aCAtIHRpcFcgLSA0LCBh
cHByb3hYICsgMTApOwogICAgICAgIHRpcC5zdHlsZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0
KX1weGA7CiAgICAgIH0pOwoKICAgICAgJCgnI2hpc3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcign
bW91c2VsZWF2ZScsICgpID0+IHsKICAgICAgICAkKCcjaGlzdC10b29sdGlwJykuY2xhc3NMaXN0
LnJlbW92ZSgnc2hvdycpOwogICAgICAgICQkKCcjaGlzdC1zdmcgLmhpc3QtYmFyLmFjdGl2ZScp
LmZvckVhY2goYiA9PiBiLmNsYXNzTGlzdC5yZW1vdmUoJ2FjdGl2ZScpKTsKICAgICAgfSk7Cgog
ICAgICBkcmF3V2F2ZSgpOwoKICAgICAgLyogVXBkYXRlIGR5bmFtaWMgbWV0cmljcyBpbnNpZGUg
ZXhpc3RpbmcgY2FyZC9yb3cgKi8KICAgICAgZnVuY3Rpb24gdXBkYXRlTmV0QmFkZ2UoY29udGFp
bmVyLCB1c2VyKSB7CiAgICAgICAgY29uc3QgZWwgPSBjb250YWluZXIucXVlcnlTZWxlY3Rvcign
W2RhdGEtZmllbGQ9Im5ldC1iYWRnZSJdJyk7CiAgICAgICAgaWYgKCFlbCkgcmV0dXJuOwogICAg
ICAgIGNvbnN0IHN0YWNrID0gdXNlci5hY2Nlc3Nfc3RhY2sgfHwgJ2lkbGUnOwogICAgICAgIGNv
bnN0IGxhc3QgPSB1c2VyLmxhc3RfYWNjZXNzX3N0YWNrIHx8ICcnOwogICAgICAgIGNvbnN0IGtl
eSA9IGAke3N0YWNrfToke2xhc3R9YDsKICAgICAgICBpZiAoZWwuZGF0YXNldC5uZXRLZXkgPT09
IGtleSkgcmV0dXJuOwogICAgICAgIGVsLmRhdGFzZXQubmV0S2V5ID0ga2V5OwogICAgICAgIGlm
IChzdGFjayA9PT0gJ2lwdjYnKSB7CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdl
IG5ldC12Nic7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICdJUHY2JzsKICAgICAgICAgIGVs
LnRpdGxlID0gJ+W9k+WJjemAmui/hyBJUHY2IOaOpeWFpSc7CiAgICAgICAgfSBlbHNlIGlmIChz
dGFjayA9PT0gJ2lwdjQnKSB7CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5l
dC12NCc7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICdJUHY0JzsKICAgICAgICAgIGVsLnRp
dGxlID0gJ+W9k+WJjemAmui/hyBJUHY0IOaOpeWFpSc7CiAgICAgICAgfSBlbHNlIGlmIChzdGFj
ayA9PT0gJ2R1YWwnKSB7CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC1k
dWFsJzsKICAgICAgICAgIGVsLnRleHRDb250ZW50ID0gJ+WPjOagiCB2NCt2Nic7CiAgICAgICAg
ICBlbC50aXRsZSA9ICflvZPliY3lkIzml7blrZjlnKggSVB2NCDkuI4gSVB2NiDmtYHph48nOwog
ICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBsYXN0TWFwID0geyBpcHY2OiAnSVB2Nics
IGlwdjQ6ICdJUHY0JywgZHVhbDogJ+WPjOagiCcgfTsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9
ICduZXQtYmFkZ2UgbmV0LWlkbGUnOwogICAgICAgICAgZWwudGV4dENvbnRlbnQgPSAn56m66Zey
JzsKICAgICAgICAgIGVsLnRpdGxlID0gYOi2hei/hyA2MCDnp5Lml6DmtYHph48gwrcg5LiK5qyh
5o6l5YWl77yaJHtsYXN0TWFwW2xhc3RdIHx8ICfmmoLml6DorrDlvZUnfWA7CiAgICAgICAgfQog
ICAgICB9CgogICAgICBmdW5jdGlvbiBmaWxsVXNlck5vZGUoY29udGFpbmVyLCB1c2VyKSB7CiAg
ICAgICAgY29uc3QgcSA9IHF1b3RhUGFydHModXNlcik7CiAgICAgICAgY29uc3Qgc2V0VHh0ID0g
KGZpZWxkLCB2YWwpID0+IHsKICAgICAgICAgIGNvbnN0IGVsID0gY29udGFpbmVyLnF1ZXJ5U2Vs
ZWN0b3IoYFtkYXRhLWZpZWxkPSIke2ZpZWxkfSJdYCk7CiAgICAgICAgICBpZiAoZWwpIGVsLnRl
eHRDb250ZW50ID0gdmFsOwogICAgICAgIH07CiAgICAgICAgdXBkYXRlTmV0QmFkZ2UoY29udGFp
bmVyLCB1c2VyKTsKICAgICAgICBzZXRUeHQoJ3NwZWVkJywgZm9ybWF0U3BlZWQodXNlci5zcGVl
ZF9icHMpKTsKICAgICAgICBzZXRUeHQoJ3VwbG9hZCcsIGZvcm1hdEJ5dGVzKHVzZXIudXBsb2Fk
X2J5dGVzKSk7CiAgICAgICAgc2V0VHh0KCdkb3dubG9hZCcsIGZvcm1hdEJ5dGVzKHVzZXIuZG93
bmxvYWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ3VwZG93bicsIGAke2Zvcm1hdEJ5dGVzKHVz
ZXIudXBsb2FkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKHVzZXIuZG93bmxvYWRfYnl0ZXMpfWAp
OwogICAgICAgIHNldFR4dCgndXNlZCcsIGZvcm1hdEJ5dGVzKHVzZXIudXNlZF9ieXRlcykpOwog
ICAgICAgIHNldFR4dCgncXVvdGEtbGVmdCcsIHVzZXIudXNlc19zZXJ2ZXJfcXVvdGEKICAgICAg
ICAgID8gYOWFseS6q+axoOW3sueUqCAke2Zvcm1hdEJ5dGVzKHEudXNlZCl9YAogICAgICAgICAg
OiBg5pys5pyI5bey55SoICR7Zm9ybWF0Qnl0ZXMocS51c2VkKX1gKTsKICAgICAgICBzZXRUeHQo
J3F1b3RhLXJpZ2h0JywgdXNlci51c2VzX3NlcnZlcl9xdW90YQogICAgICAgICAgPyBg5YWx5Lqr
ICR7Zm9ybWF0Qnl0ZXMocS50b3RhbCl9IMK3IOWJqeS9mSAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlz
cGxheV9yZW1haW5pbmdfYnl0ZXMpfWAKICAgICAgICAgIDogYOmZkOminSAke2Zvcm1hdEJ5dGVz
KHEudG90YWwpfSDCtyDliankvZkgJHtmb3JtYXRCeXRlcyh1c2VyLmRpc3BsYXlfcmVtYWluaW5n
X2J5dGVzKX1gKTsKICAgICAgICBzZXRUeHQoJ3QtcXVvdGEtdXNlZCcsIGZvcm1hdEJ5dGVzKHEu
dXNlZCkpOwogICAgICAgIHNldFR4dCgndC1xdW90YS10b3RhbCcsIGZvcm1hdEJ5dGVzKHEudG90
YWwpKTsKICAgICAgICBzZXRUeHQoJ3QtcXVvdGEtc3ViJywgYCR7dXNlci51c2VzX3NlcnZlcl9x
dW90YSA/ICflhbHkuqvmnI3liqHlmajmnIjmtYHph48nIDogJ+S4quS6uumZkOminSd9IMK3IOWP
r+eUqCAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWApOwogICAg
ICAgIGNvbnN0IGJhciA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCdbZGF0YS1maWVsZD0iYmFy
Il0nKTsKICAgICAgICBpZiAoYmFyKSB7CiAgICAgICAgICBiYXIuc3R5bGUud2lkdGggPSBgJHtx
LnBjdC50b0ZpeGVkKDIpfSVgOwogICAgICAgICAgYmFyLmNsYXNzTmFtZSA9IGBiYXIke3EubGV2
ZWwgPyAnICcgKyBxLmxldmVsIDogJyd9YDsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0
aW9uIHJlbmRlclVzZXJzKCkgewogICAgICAgIGNvbnN0IHVzZXJzID0gc3RhdGUudXNlcnM7CiAg
ICAgICAgaWYgKCF1c2Vycy5sZW5ndGgpIHsKICAgICAgICAgIGNhcmRzQm94LmlubmVySFRNTCA9
ICc8ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuaaguaX
oOeUqOaIt++8jOeCueWHu+WPs+S4iuinkuOAjO+8iyDmlrDlu7rnlKjmiLfjgI3lvIDlp4s8L2Rp
dj4nOwogICAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9ICc8dHI+PHRkIGNvbHNwYW49Ijki
IHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4
Ij7mmoLml6DnlKjmiLc8L3RkPjwvdHI+JzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9Cgog
ICAgICAgIGNhcmRzQm94LmlubmVySFRNTCA9IHVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgIGNv
bnN0IGluaXRpYWwgPSBlc2NhcGVIdG1sKCh1LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwgMSku
dG9VcHBlckNhc2UoKSk7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51c2Vy
bmFtZSk7CiAgICAgICAgICByZXR1cm4gYDxhcnRpY2xlIGNsYXNzPSJ1LWNhcmQke3UuZW5hYmxl
ZCA/ICcnIDogJyBpcy1kaXNhYmxlZCd9IiBkYXRhLWNhcmQtdXNlcj0iJHt1bmFtZX0iPgogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ1LXRvcCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1p
ZCI+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIke3UuaXNfYWRtaW4gPyAnIGFk
bScgOiAnJ30iPiR7aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1p
bi13aWR0aDowIj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1uYW1lLXJvdyI+CiAg
ICAgICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9InUtbmFtZSI+JHt1bmFtZX08L3NwYW4+CiAg
ICAgICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9InUtcm9sZSI+JHt1LmlzX2FkbWluID8gJ+eu
oeeQhuWRmCcgOiAn5pmu6YCa55So5oi3J308L3NwYW4+CiAgICAgICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgICAgICAke3Uubm90ZSA/IGA8ZGl2IGNsYXNzPSJ1LW5vdGUiPiR7ZXNj
YXBlSHRtbCh1Lm5vdGUpfTwvZGl2PmAgOiAnJ30KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFz
cz0idS1wb3J0cyI+JHtlc2NhcGVIdG1sKHBvcnRzVGV4dCh1KSl9PC9kaXY+CiAgICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJ1LWJhZGdlcyI+CiAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0ibmV0LWJhZGdlIG5ldC1p
ZGxlIiBkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiPuepuumXsjwvc3Bhbj4KICAgICAgICAgICAgICAg
ICR7c3RhdHVzQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHttb2RlQmFkZ2VIdG1sKHUp
fQogICAgICAgICAgICAgICAgJHtleHBpcnlCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8
ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgICAgIDxzcGFuIGRhdGEtZmllbGQ9InF1
b3RhLWxlZnQiPjwvc3Bhbj4KICAgICAgICAgICAgICAgIDxzcGFuIGRhdGEtZmllbGQ9InF1b3Rh
LXJpZ2h0Ij48L3NwYW4+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0idHJhY2siIHN0eWxlPSJtYXJnaW46NnB4IDAgMCI+PGRpdiBjbGFzcz0iYmFyIiBkYXRh
LWZpZWxkPSJiYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9kaXY+PC9kaXY+CiAgICAgICAgICAgIDwv
ZGl2PgoKICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1zdGF0cyI+CiAgICAgICAgICAgICAgPGRp
dj48c3Bhbj7lrp7ml7bpgJ/luqY8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJzcGVlZCI+4oCU
PC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuIrkvKA8L3NwYW4+PHN0
cm9uZyBkYXRhLWZpZWxkPSJ1cGxvYWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAg
IDxkaXY+PHNwYW4+5LiL6L29PC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0iZG93bmxvYWQiPuKA
lDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgIDxkaXY+PHNwYW4+5Liq5Lq65bey55SoPC9z
cGFuPjxzdHJvbmcgZGF0YS1maWVsZD0idXNlZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAg
ICAgIDwvZGl2PgoKICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1mb290Ij4KICAgICAgICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249ImNvcHki
IGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWItuiuoumYhTwvYnV0dG9uPgogICAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9u
PSJtYW5hZ2UiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPueuoeeQhjwvYnV0dG9uPgogICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgIDwvYXJ0aWNsZT5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAg
ICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gdXNlcnMubWFwKHUgPT4gewogICAgICAgICAgY29u
c3QgaW5pdGlhbCA9IGVzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50
b1VwcGVyQ2FzZSgpKTsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNjYXBlSHRtbCh1LnVzZXJu
YW1lKTsKICAgICAgICAgIHJldHVybiBgPHRyIGRhdGEtcm93LXVzZXI9IiR7dW5hbWV9Ij4KICAg
ICAgICAgICAgPHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtdXNlciI+CiAgICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIke3UuaXNfYWRtaW4gPyAnIGFkbScgOiAnJ30iPiR7
aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgICAgIDxk
aXYgc3R5bGU9ImZvbnQtd2VpZ2h0OjY1MCI+JHt1bmFtZX08L2Rpdj4KICAgICAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXNpemU6MTFweCI+JHt1LmlzX2FkbWlu
ID8gJ+euoeeQhuWRmCcgOiAn5pmu6YCa55So5oi3J30gwrcgJHtlc2NhcGVIdG1sKHBvcnRzVGV4
dCh1KSl9PC9kaXY+CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgPC90ZD4KICAgICAgICAgICAgPHRkPiR7c3RhdHVzQmFkZ2VIdG1sKHUpfTwv
dGQ+CiAgICAgICAgICAgIDx0ZD48c3BhbiBjbGFzcz0ibmV0LWJhZGdlIG5ldC1pZGxlIiBkYXRh
LWZpZWxkPSJuZXQtYmFkZ2UiPuepuumXsjwvc3Bhbj48L3RkPgogICAgICAgICAgICA8dGQ+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1tZXRhLWNvbCI+CiAgICAgICAgICAgICAgICAke3Uu
bm90ZSA/IGA8c3BhbiBzdHlsZT0iZm9udC1zaXplOjEycHgiPiR7ZXNjYXBlSHRtbCh1Lm5vdGUp
fTwvc3Bhbj5gIDogJyd9CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7
Z2FwOjVweDtmbGV4LXdyYXA6d3JhcCI+JHttb2RlQmFkZ2VIdG1sKHUpfSR7ZXhwaXJ5QmFkZ2VI
dG1sKHUpfTwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAg
ICAgICAgICA8dGQgZGF0YS1maWVsZD0ic3BlZWQiPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZCBk
YXRhLWZpZWxkPSJ1cGRvd24iPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJ1
c2VkIj7igJQ8L3RkPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
dC1xdW90YSI+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXF1b3RhLXRvcCI+PHNwYW4g
ZGF0YS1maWVsZD0idC1xdW90YS11c2VkIj7igJQ8L3NwYW4+PHNwYW4gZGF0YS1maWVsZD0idC1x
dW90YS10b3RhbCI+4oCUPC9zcGFuPjwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
dHJhY2siIHN0eWxlPSJtYXJnaW46NXB4IDAgNHB4Ij48ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmll
bGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiIGRhdGEtZmllbGQ9InQtcXVv
dGEtc3ViIj7igJQ8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4K
ICAgICAgICAgICAgPHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtYWN0aW9ucyI+CiAg
ICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1h
Y3Rpb249ImNvcHkiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWItuiuoumYhTwvYnV0dG9uPgog
ICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRv
biIgZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CGPC9idXR0
b24+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICA8L3Ry
PmA7CiAgICAgICAgfSkuam9pbignJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlcihk
YXRhKSB7CiAgICAgICAgc3RhdGUudXNlcnMgPSBkYXRhLnVzZXJzIHx8IFtdOwogICAgICAgIHN0
YXRlLnRvZGF5Q24gPSBkYXRhLnRvZGF5X2NuIHx8ICcnOwoKICAgICAgICBjb25zdCB0b3RhbHMg
PSBkYXRhLnRvdGFscyB8fCB7fTsKICAgICAgICBjb25zdCBlbmFibGVkQ291bnQgPSBzdGF0ZS51
c2Vycy5maWx0ZXIodSA9PiB1LmVuYWJsZWQpLmxlbmd0aDsKCiAgICAgICAgJCgnI2FkbWluLW5h
bWUnKS50ZXh0Q29udGVudCA9IGDnrqHnkIblkZggJHtkYXRhLmFkbWluIHx8ICdhZG1pbid9YDsK
ICAgICAgICAkKCcjdXBkYXRlZCcpLnRleHRDb250ZW50ID0gZGF0YS5yZWZyZXNoZWRfYXQKICAg
ICAgICAgID8gYOabtOaWsOS6jiAke25ldyBEYXRlKGRhdGEucmVmcmVzaGVkX2F0KS50b0xvY2Fs
ZVRpbWVTdHJpbmcoKX1gCiAgICAgICAgICA6ICflt7Lov57mjqUnOwoKICAgICAgICAvKiBUb3At
bGVmdDogbGl2ZSBzcGVlZCArIHdhdmVmb3JtICovCiAgICAgICAgY29uc3Qgc3BlZWRCcHMgPSBO
dW1iZXIodG90YWxzLnNwZWVkX2JwcyB8fCAwKTsKICAgICAgICAkKCcjbGl2ZS1zcGVlZCcpLnRl
eHRDb250ZW50ID0gZm9ybWF0U3BlZWQodG90YWxzLnNwZWVkX2Jwcyk7CiAgICAgICAgJCgnI2Fj
dGl2ZS11c2Vycy1iYWRnZScpLnRleHRDb250ZW50ID0gYOWQr+eUqCAke2VuYWJsZWRDb3VudH0g
LyAke3RvdGFscy51c2VyX2NvdW50ID8/IHN0YXRlLnVzZXJzLmxlbmd0aH0g5Lq6YDsKICAgICAg
ICBzdGF0ZS53YXZlLnNoaWZ0KCk7CiAgICAgICAgc3RhdGUud2F2ZS5wdXNoKE51bWJlci5pc0Zp
bml0ZShzcGVlZEJwcykgJiYgc3BlZWRCcHMgPj0gMCA/IHNwZWVkQnBzIDogMCk7CiAgICAgICAg
ZHJhd1dhdmUoKTsKCiAgICAgICAgLyogQm90dG9tLWxlZnQ6IHNlcnZlciBtb250aGx5IHF1b3Rh
IGRvbnV0ICsgNC1yb3cgS1YgKi8KICAgICAgICBjb25zdCBzcnZUb3RhbCA9IE51bWJlcihkYXRh
LnNlcnZlcl9tb250aGx5X3F1b3RhX2J5dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHNydlVzZWQg
PSBOdW1iZXIodG90YWxzLnVzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2UmVtID0g
TnVtYmVyKGRhdGEuc2VydmVyX21vbnRobHlfcmVtYWluaW5nX2J5dGVzIHx8IDApOwogICAgICAg
IGNvbnN0IHNydlBjdCA9IHNydlRvdGFsID4gMCA/IE1hdGgubWluKDEwMCwgKHNydlVzZWQgLyBz
cnZUb3RhbCkgKiAxMDApIDogMDsKICAgICAgICBjb25zdCByZXNldERheSA9IE1hdGgubWF4KDEs
IE1hdGgubWluKDMxLCBOdW1iZXIoZGF0YS5iaWxsaW5nX3Jlc2V0X2RheSB8fCAxKSkpOwogICAg
ICAgIGNvbnN0IHRyYWZmaWNNb250aCA9IGRhdGEudHJhZmZpY19tb250aCB8fCAn4oCUJzsKCiAg
ICAgICAgY29uc3QgdG9kYXlQYXJ0cyA9IHBhcnNlWW1kUGFydHMoZ2V0VG9kYXlDbigpKTsKICAg
ICAgICBsZXQgZGF5c1RvUmVzZXQgPSBudWxsOwogICAgICAgIGxldCBuZXh0UmVzZXRTdHIgPSAn
JzsKICAgICAgICBpZiAodG9kYXlQYXJ0cykgewogICAgICAgICAgY29uc3QgW3R5LCB0bSwgdGRd
ID0gdG9kYXlQYXJ0czsKICAgICAgICAgIGNvbnN0IGN1clJlc2V0ID0gTWF0aC5taW4ocmVzZXRE
YXksIGRheXNJbk1vbnRoKHR5LCB0bSkpOwogICAgICAgICAgbGV0IHJ5ID0gdHksIHJtID0gdG0s
IHJkID0gY3VyUmVzZXQ7CiAgICAgICAgICBpZiAodGQgPj0gY3VyUmVzZXQpIHsKICAgICAgICAg
ICAgaWYgKHRtID09PSAxMikgeyByeSA9IHR5ICsgMTsgcm0gPSAxOyB9IGVsc2UgeyBybSA9IHRt
ICsgMTsgfQogICAgICAgICAgICByZCA9IE1hdGgubWluKHJlc2V0RGF5LCBkYXlzSW5Nb250aChy
eSwgcm0pKTsKICAgICAgICAgIH0KICAgICAgICAgIGRheXNUb1Jlc2V0ID0gTWF0aC5yb3VuZCgo
RGF0ZS5VVEMocnksIHJtIC0gMSwgcmQpIC0gRGF0ZS5VVEModHksIHRtIC0gMSwgdGQpKSAvIDg2
NDAwMDAwKTsKICAgICAgICAgIG5leHRSZXNldFN0ciA9IGZtdFltZChyeSwgcm0sIHJkKTsKICAg
ICAgICB9CgogICAgICAgIGNvbnN0IHJlc2V0QnRuID0gJCgnI2dvdG8tc2V0dGluZ3MtYnRuJyk7
CiAgICAgICAgcmVzZXRCdG4udGV4dENvbnRlbnQgPSBkYXlzVG9SZXNldCAhPT0gbnVsbCA/IGDl
iankvZkgJHtkYXlzVG9SZXNldH0g5aSp6YeN572uYCA6ICfotKbljZXkuI7orr7nva4nOwogICAg
ICAgIHJlc2V0QnRuLnRpdGxlID0gbmV4dFJlc2V0U3RyCiAgICAgICAgICA/IGDkuIvmrKHph43n
va7vvJoke25leHRSZXNldFN0cn3vvIhVVEMrOO+8jOavj+aciCAke3Jlc2V0RGF5fSDml6XvvInC
tyDlvZPliY3lkajmnJ/vvJoke3RyYWZmaWNNb250aH0gwrcg54K55Ye75YmN5b6A6LSm5Y2V5LiO
6K6+572uYAogICAgICAgICAgOiBg5q+P5pyIICR7cmVzZXREYXl9IOaXpe+8iFVUQys477yJ6YeN
572uIMK3IOeCueWHu+WJjeW+gOi0puWNleS4juiuvue9rmA7CgogICAgICAgIGNvbnN0IHJpbmdD
aXJjID0gMiAqIE1hdGguUEkgKiA0ODsKICAgICAgICBjb25zdCByaW5nRWwgPSAkKCcjc2VydmVy
LXF1b3RhLXJpbmcnKTsKICAgICAgICByaW5nRWwuc2V0QXR0cmlidXRlKCdzdHJva2UtZGFzaGFy
cmF5JywgcmluZ0NpcmMudG9GaXhlZCgyKSk7CiAgICAgICAgaWYgKHNydlBjdCA8PSAwKSB7CiAg
ICAgICAgICByaW5nRWwuc2V0QXR0cmlidXRlKCdzdHJva2UtZGFzaG9mZnNldCcsIHJpbmdDaXJj
LnRvRml4ZWQoMikpOwogICAgICAgICAgcmluZ0VsLnN0eWxlLm9wYWNpdHkgPSAnMCc7CiAgICAg
ICAgfSBlbHNlIHsKICAgICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1kYXNob2Zm
c2V0JywgKHJpbmdDaXJjICogKDEgLSBzcnZQY3QgLyAxMDApKS50b0ZpeGVkKDIpKTsKICAgICAg
ICAgIHJpbmdFbC5zdHlsZS5vcGFjaXR5ID0gJzEnOwogICAgICAgIH0KICAgICAgICByaW5nRWwu
c2V0QXR0cmlidXRlKCdjbGFzcycsIGBkb251dC1hcmMke3NydlBjdCA+PSAxMDAgPyAnIGRhbmdl
cicgOiBzcnZQY3QgPj0gODAgPyAnIHdhcm4nIDogJyd9YCk7CgogICAgICAgICQoJyNzZXJ2ZXIt
cXVvdGEtcGN0JykudGV4dENvbnRlbnQgPSBgJHtzcnZQY3QudG9GaXhlZCgxKX0lYDsKICAgICAg
ICAkKCcjc2VydmVyLXF1b3RhJykudGV4dENvbnRlbnQgPSBmb3JtYXRCeXRlcyhzcnZUb3RhbCk7
CiAgICAgICAgJCgnI3RvdGFsLXVzZWQnKS50ZXh0Q29udGVudCA9IGZvcm1hdEJ5dGVzKHNydlVz
ZWQpOwogICAgICAgICQoJyNzZXJ2ZXItdXBkb3duJykudGV4dENvbnRlbnQgPSBgJHtmb3JtYXRC
eXRlcyh0b3RhbHMudXBsb2FkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKHRvdGFscy5kb3dubG9h
ZF9ieXRlcyl9YDsKICAgICAgICBjb25zdCByZW1FbCA9ICQoJyNzZXJ2ZXItcmVtYWluaW5nJyk7
CiAgICAgICAgcmVtRWwudGV4dENvbnRlbnQgPSBmb3JtYXRCeXRlcyhzcnZSZW0pOwogICAgICAg
IHJlbUVsLmNsYXNzTmFtZSA9IHNydlJlbSA8PSAwID8gJ2RhbmdlcicgOiAnZ29vZCc7CgogICAg
ICAgIC8qIFNldHRpbmdzIHRhYiBoeWRyYXRpb24gKG9ubHkgd2hlbiBub3QgZGlydHkpICovCiAg
ICAgICAgJCgnI3NldHRpbmdzLWN5Y2xlLW5vdGUnKS50ZXh0Q29udGVudCA9IGDlvZPliY3lkajm
nJ/vvJoke3RyYWZmaWNNb250aH3vvIhVVEMrOO+8iWA7CiAgICAgICAgaWYgKCFzdGF0ZS5zZXR0
aW5nc0RpcnR5KSB7CiAgICAgICAgICAkKCcjc2V0LXF1b3RhLXRiJykudmFsdWUgPSBkYXRhLnNl
cnZlcl9tb250aGx5X3F1b3RhX3RiID8/IDQ7CiAgICAgICAgICAkKCcjc2V0LXJlc2V0LWRheScp
LnZhbHVlID0gcmVzZXREYXk7CiAgICAgICAgICBzdGF0ZS5hdXRvRGlzYWJsZSA9IEJvb2xlYW4o
ZGF0YS5hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSk7CiAgICAgICAgICBzeW5jQXV0b0Rpc2FibGVT
d2l0Y2goKTsKICAgICAgICAgIHN0YXRlLnNldHRpbmdzSHlkcmF0ZWQgPSB0cnVlOwogICAgICAg
IH0KCiAgICAgICAgLyogVXNlcnMgc2VjdGlvbiAqLwogICAgICAgIHN5bmNIaXN0b3J5VXNlck9w
dGlvbnMoKTsKICAgICAgICAkKCcjdXNlcnMtdGl0bGUnKS50ZXh0Q29udGVudCA9IGDnlKjmiLfk
uI7pop3luqbvvIgke3RvdGFscy51c2VyX2NvdW50ID8/IHN0YXRlLnVzZXJzLmxlbmd0aH3vvIlg
OwogICAgICAgIGNvbnN0IHNpZyA9IGAke3N0YXRlLnRvZGF5Q259OjpgICsgc3RhdGUudXNlcnMu
bWFwKHUgPT4gWwogICAgICAgICAgdS51c2VybmFtZSwgdS5pc19hZG1pbiA/IDEgOiAwLCB1LmVu
YWJsZWQgPyAxIDogMCwgdS5kaXNhYmxlZF9yZWFzb24gfHwgJycsCiAgICAgICAgICB1Lm5vdGUg
fHwgJycsIHUuZXhwaXJlc19hdCB8fCAnJywgdS5zdWJfbW9kZSB8fCAnY2FtcHVzJywKICAgICAg
ICAgIHUuaHlzdGVyaWEyX3BvcnQsIHUudHVpY19wb3J0IHx8ICcnLCB1LnVzZXNfc2VydmVyX3F1
b3RhID8gMSA6IDAKICAgICAgICBdLmpvaW4oJzonKSkuam9pbignfCcpOwoKICAgICAgICBpZiAo
c2lnICE9PSBzdGF0ZS5zaWduYXR1cmUpIHsKICAgICAgICAgIHN0YXRlLnNpZ25hdHVyZSA9IHNp
ZzsKICAgICAgICAgIHJlbmRlclVzZXJzKCk7CiAgICAgICAgfQoKICAgICAgICBzdGF0ZS51c2Vy
cy5mb3JFYWNoKHUgPT4gewogICAgICAgICAgY29uc3QgY2FyZCA9IGNhcmRzQm94LnF1ZXJ5U2Vs
ZWN0b3IoYFtkYXRhLWNhcmQtdXNlcj0iJHtDU1MuZXNjYXBlKHUudXNlcm5hbWUpfSJdYCk7CiAg
ICAgICAgICBpZiAoY2FyZCkgZmlsbFVzZXJOb2RlKGNhcmQsIHUpOwogICAgICAgICAgY29uc3Qg
cm93ID0gdGFibGVCb2R5LnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLXJvdy11c2VyPSIke0NTUy5lc2Nh
cGUodS51c2VybmFtZSl9Il1gKTsKICAgICAgICAgIGlmIChyb3cpIGZpbGxVc2VyTm9kZShyb3cs
IHUpOwogICAgICAgIH0pOwoKICAgICAgICBjb25zdCBkclNpZyA9IHN0YXRlLnVzZXJzLm1hcCh1
ID0+IGAke3UudXNlcm5hbWV9OiR7KHUuZGlyZWN0X3J1bGVfZ3JvdXBzIHx8IFtdKS5qb2luKCcs
Jyl9YCkuam9pbignfCcpOwogICAgICAgIGlmIChkclNpZyAhPT0gc3RhdGUudXNlcnNEaXJlY3RT
aWcpIHsKICAgICAgICAgIHN0YXRlLnVzZXJzRGlyZWN0U2lnID0gZHJTaWc7CiAgICAgICAgICBp
ZiAoc3RhdGUuYWN0aXZlVGFiID09PSAncnVsZXMnICYmIHN0YXRlLmRyTG9hZGVkKSByZW5kZXJE
aXJlY3RSdWxlcygpOwogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gbG9h
ZChzaG93RXJyb3IgPSB0cnVlKSB7CiAgICAgICAgaWYgKHN0YXRlLmxvYWRpbmcpIHJldHVybjsK
ICAgICAgICBzdGF0ZS5sb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29u
c3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy91c2VycycpOwogICAgICAgICAgc2V0RXJyb3IoJycp
OwogICAgICAgICAgcmVuZGVyKGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAg
ICAgaWYgKHNob3dFcnJvcikgc2V0RXJyb3IoZXJyLm1lc3NhZ2UpOwogICAgICAgIH0gZmluYWxs
eSB7CiAgICAgICAgICBzdGF0ZS5sb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9Cgog
ICAgICBhc3luYyBmdW5jdGlvbiBtdXRhdGUocGF0aCwgbWV0aG9kLCBib2R5LCBzdWNjZXNzTXNn
KSB7CiAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHJldHVybiBudWxsOwogICAgICAgIHN0YXRlLmJ1
c3kgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCByZXMgPSBhd2FpdCByZXF1
ZXN0KHBhdGgsIHsKICAgICAgICAgICAgbWV0aG9kLAogICAgICAgICAgICBib2R5OiBib2R5ID09
PSB1bmRlZmluZWQgPyB1bmRlZmluZWQgOiBKU09OLnN0cmluZ2lmeShib2R5KQogICAgICAgICAg
fSk7CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAg
ICBhd2FpdCBsb2FkKHRydWUpOwogICAgICAgICAgcmV0dXJuIHJlcyB8fCB7IG9rOiB0cnVlIH07
CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1
ZSk7CiAgICAgICAgICByZXR1cm4gbnVsbDsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAg
c3RhdGUuYnVzeSA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgLyogVmlldyBNb2Rl
IFRvZ2dsZSAqLwogICAgICBmdW5jdGlvbiBzZXRWaWV3TW9kZShtb2RlKSB7CiAgICAgICAgc3Rh
dGUudmlld01vZGUgPSBtb2RlOwogICAgICAgIGNhcmRzQm94LnN0eWxlLmRpc3BsYXkgPSBtb2Rl
ID09PSAnY2FyZCcgPyAnZ3JpZCcgOiAnbm9uZSc7CiAgICAgICAgdGFibGVCb3guc3R5bGUuZGlz
cGxheSA9IG1vZGUgPT09ICd0YWJsZScgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgICQoJyNt
b2RlLWNhcmQnKS5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBtb2RlID09PSAnY2FyZCcpOwog
ICAgICAgICQoJyNtb2RlLXRhYmxlJykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgbW9kZSA9
PT0gJ3RhYmxlJyk7CiAgICAgIH0KICAgICAgJCgnI21vZGUtY2FyZCcpLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgKCkgPT4gc2V0Vmlld01vZGUoJ2NhcmQnKSk7CiAgICAgICQoJyNtb2RlLXRh
YmxlJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzZXRWaWV3TW9kZSgndGFibGUn
KSk7CgogICAgICAvKiBNYW5hZ2UgRHJhd2VyICovCiAgICAgIGZ1bmN0aW9uIG9wZW5EcmF3ZXIo
dXNlcikgewogICAgICAgIHN0YXRlLmRyYXdlclVzZXIgPSB1c2VyLnVzZXJuYW1lOwogICAgICAg
ICQoJyNkLW5hbWUnKS50ZXh0Q29udGVudCA9IHVzZXIudXNlcm5hbWU7CiAgICAgICAgJCgnI2Qt
cm9sZScpLnRleHRDb250ZW50ID0gYCR7dXNlci5pc19hZG1pbiA/ICfnrqHnkIblkZgnIDogJ+aZ
rumAmueUqOaItyd9IMK3ICR7cG9ydHNUZXh0KHVzZXIpfWA7CiAgICAgICAgJCgnI2Qtbm90ZScp
LnZhbHVlID0gdXNlci5ub3RlIHx8ICcnOwogICAgICAgICQoJyNkLXF1b3RhJykudmFsdWUgPSB1
c2VyLnF1b3RhX2diID8/IDA7CiAgICAgICAgJCgnI2QtbW9kZScpLnZhbHVlID0gdXNlci5zdWJf
bW9kZSA9PT0gJ25vcm1hbCcgPyAnbm9ybWFsJyA6ICdjYW1wdXMnOwogICAgICAgICQoJyNkLWV4
cCcpLnZhbHVlID0gdXNlci5pc19hZG1pbiA/ICcnIDogKHVzZXIuZXhwaXJlc19hdCB8fCAnJyk7
CgogICAgICAgICQoJyNkLWV4cC1maWVsZCcpLnN0eWxlLmRpc3BsYXkgPSB1c2VyLmlzX2FkbWlu
ID8gJ25vbmUnIDogJ2ZsZXgnOwogICAgICAgICQoJyNkLWRhbmdlci16b25lJykuc3R5bGUuZGlz
cGxheSA9IHVzZXIuaXNfYWRtaW4gPyAnbm9uZScgOiAnZ3JpZCc7CiAgICAgICAgJCgnI2QtdG9n
Z2xlLWJ0bicpLnRleHRDb250ZW50ID0gdXNlci5lbmFibGVkID8gJ+WBnOeUqOivpeeUqOaItycg
OiAn5ZCv55So6K+l55So5oi3JzsKCiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QuYWRkKCdv
cGVuJyk7CiAgICAgICAgZHJhd2VyLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcmF3
ZXIuc2V0QXR0cmlidXRlKCdhcmlhLWhpZGRlbicsICdmYWxzZScpOwogICAgICB9CgogICAgICBm
dW5jdGlvbiBjbG9zZURyYXdlcigpIHsKICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAg
ICBzdGF0ZS5kcmF3ZXJVc2VyID0gbnVsbDsKICAgICAgICBkcmF3ZXJNYXNrLmNsYXNzTGlzdC5y
ZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwog
ICAgICAgIGRyYXdlci5zZXRBdHRyaWJ1dGUoJ2FyaWEtaGlkZGVuJywgJ3RydWUnKTsKICAgICAg
fQoKICAgICAgLyogQ3VzdG9tIDMtU3RlcCBDYWxlbmRhciBQaWNrZXIgKFllYXIgMjAyNS05OTk5
IC0+IE1vbnRoIC0+IERheSkgKi8KICAgICAgY29uc3QgRFBfTUlOX1lFQVIgPSAyMDI1OwogICAg
ICBjb25zdCBEUF9NQVhfWUVBUiA9IDk5OTk7CiAgICAgIGNvbnN0IGRwTWFzayA9IGRvY3VtZW50
LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICBkcE1hc2suY2xhc3NOYW1lID0gJ2RwLW1hc2sn
OwogICAgICBjb25zdCBkcEVsID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAg
IGRwRWwuY2xhc3NOYW1lID0gJ2RwLXBvcG92ZXInOwogICAgICBkcEVsLnNldEF0dHJpYnV0ZSgn
cm9sZScsICdkaWFsb2cnKTsKICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGFiZWwnLCAn
6YCJ5oup5Yiw5pyf5pel5pyfJyk7CiAgICAgIGNvbnN0IGRwID0geyBvcGVuOiBmYWxzZSwgdGFy
Z2V0OiBudWxsLCBtb2RlOiAnZGF5Jywgdmlld1llYXI6IDIwMjUsIHZpZXdNb250aDogMSwgeWVh
clBhZ2VTdGFydDogMjAyNSB9OwoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRQYXJ0cyhzdHIpIHsK
ICAgICAgICBjb25zdCBtID0gL14oXGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8
ICcnKTsKICAgICAgICBpZiAoIW0pIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBbTnVtYmVy
KG1bMV0pLCBOdW1iZXIobVsyXSksIE51bWJlcihtWzNdKV07CiAgICAgIH0KICAgICAgZnVuY3Rp
b24gZm10WW1kKHksIG0sIGQpIHsKICAgICAgICByZXR1cm4gYCR7U3RyaW5nKHkpLnBhZFN0YXJ0
KDQsICcwJyl9LSR7U3RyaW5nKG0pLnBhZFN0YXJ0KDIsICcwJyl9LSR7U3RyaW5nKGQpLnBhZFN0
YXJ0KDIsICcwJyl9YDsKICAgICAgfQogICAgICBmdW5jdGlvbiBkYXlzSW5Nb250aCh5LCBtKSB7
CiAgICAgICAgcmV0dXJuIG5ldyBEYXRlKERhdGUuVVRDKHksIG0sIDApKS5nZXRVVENEYXRlKCk7
CiAgICAgIH0KICAgICAgZnVuY3Rpb24gYWRkRGF5c0NsYW1wZWQoeW1kLCBkZWx0YURheXMpIHsK
ICAgICAgICBjb25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBh
cnRzKSByZXR1cm4geW1kOwogICAgICAgIGNvbnN0IGR0ID0gbmV3IERhdGUoRGF0ZS5VVEMocGFy
dHNbMF0sIHBhcnRzWzFdIC0gMSwgcGFydHNbMl0gKyBkZWx0YURheXMpKTsKICAgICAgICBpZiAo
ZHQuZ2V0VVRDRnVsbFllYXIoKSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwog
ICAgICAgIHJldHVybiBmbXRZbWQoZHQuZ2V0VVRDRnVsbFllYXIoKSwgZHQuZ2V0VVRDTW9udGgo
KSArIDEsIGR0LmdldFVUQ0RhdGUoKSk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gYWRkWWVhcnND
bGFtcGVkKHltZCwgZGVsdGFZZWFycykgewogICAgICAgIGNvbnN0IHBhcnRzID0gcGFyc2VZbWRQ
YXJ0cyh5bWQpOwogICAgICAgIGlmICghcGFydHMpIHJldHVybiB5bWQ7CiAgICAgICAgY29uc3Qg
bnkgPSBwYXJ0c1swXSArIGRlbHRhWWVhcnM7CiAgICAgICAgaWYgKG55ID4gRFBfTUFYX1lFQVIp
IHJldHVybiAnOTk5OS0xMi0zMSc7CiAgICAgICAgY29uc3QgbmQgPSBNYXRoLm1pbihwYXJ0c1sy
XSwgZGF5c0luTW9udGgobnksIHBhcnRzWzFdKSk7CiAgICAgICAgcmV0dXJuIGZtdFltZChueSwg
cGFydHNbMV0sIG5kKTsKICAgICAgfQogICAgICBmdW5jdGlvbiB5ZWFyUGFnZVN0YXJ0Rm9yKHll
YXIpIHsKICAgICAgICBjb25zdCBjbGFtcGVkID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgu
bWluKERQX01BWF9ZRUFSLCB5ZWFyKSk7CiAgICAgICAgY29uc3Qgc3RhcnQgPSBEUF9NSU5fWUVB
UiArIE1hdGguZmxvb3IoKGNsYW1wZWQgLSBEUF9NSU5fWUVBUikgLyAxMikgKiAxMjsKICAgICAg
ICByZXR1cm4gTWF0aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgc3RhcnQpOwogICAgICB9CiAgICAg
IGZ1bmN0aW9uIHBvc2l0aW9uRGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4gfHwg
IWRwLnRhcmdldCkgcmV0dXJuOwogICAgICAgIGNvbnN0IHJlY3QgPSBkcC50YXJnZXQuZ2V0Qm91
bmRpbmdDbGllbnRSZWN0KCk7CiAgICAgICAgY29uc3QgcHcgPSAyOTY7CiAgICAgICAgY29uc3Qg
cGggPSBkcEVsLm9mZnNldEhlaWdodCB8fCAzMjA7CiAgICAgICAgY29uc3QgbGVmdCA9IE1hdGgu
bWF4KDEyLCBNYXRoLm1pbih3aW5kb3cuaW5uZXJXaWR0aCAtIHB3IC0gMTIsIHJlY3QubGVmdCkp
OwogICAgICAgIGNvbnN0IHNwYWNlQmVsb3cgPSB3aW5kb3cuaW5uZXJIZWlnaHQgLSByZWN0LmJv
dHRvbTsKICAgICAgICBjb25zdCB0b3AgPSBzcGFjZUJlbG93ID49IHBoICsgMTAKICAgICAgICAg
ID8gcmVjdC5ib3R0b20gKyA2CiAgICAgICAgICA6IE1hdGgubWF4KDEyLCByZWN0LnRvcCAtIHBo
IC0gNik7CiAgICAgICAgZHBFbC5zdHlsZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0KX1weGA7
CiAgICAgICAgZHBFbC5zdHlsZS50b3AgPSBgJHtNYXRoLnJvdW5kKHRvcCl9cHhgOwogICAgICB9
CiAgICAgIGZ1bmN0aW9uIHJlbmRlckRhdGVQaWNrZXIoKSB7CiAgICAgICAgY29uc3QgdG9kYXlD
biA9IGdldFRvZGF5Q24oKTsKICAgICAgICBjb25zdCB0UGFydHMgPSBwYXJzZVltZFBhcnRzKHRv
ZGF5Q24pIHx8IFsyMDI1LCAxLCAxXTsKICAgICAgICBjb25zdCBbdFksIHRNXSA9IHRQYXJ0czsK
ICAgICAgICBjb25zdCBtaW5BY3RpdmVZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIHRZKTsK
ICAgICAgICBjb25zdCBzZWxWYWwgPSBkcC50YXJnZXQgPyBkcC50YXJnZXQudmFsdWUudHJpbSgp
IDogJyc7CiAgICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKHNlbFZhbCk7CiAg
ICAgICAgbGV0IGhlYWRIdG1sID0gJyc7CiAgICAgICAgbGV0IGJvZHlIdG1sID0gJyc7CgogICAg
ICAgIGlmIChkcC5tb2RlID09PSAneWVhcicpIHsKICAgICAgICAgIGNvbnN0IHN0YXJ0ID0gTWF0
aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdl
U3RhcnQpKTsKICAgICAgICAgIGRwLnllYXJQYWdlU3RhcnQgPSBzdGFydDsKICAgICAgICAgIGNv
bnN0IGVuZCA9IHN0YXJ0ICsgMTE7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAg
PGRpdiBjbGFzcz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEwMCIgdGl0bGU9IuWJjSAxMDAg
5bm0IiAke3N0YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7CqzwvYnV0dG9u
PgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtZHA9InktMTIiIHRpdGxlPSLkuIrkuIDpobUiICR7c3RhcnQgPD0gRFBfTUlOX1lFQVIg
PyAnZGlzYWJsZWQnIDogJyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgPHNwYW4gY2xhc3M9ImRwLXJhbmdlLWxhYmVsIj4ke3N0YXJ0feKAkyR7ZW5kfTwvc3Bh
bj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5KzEyIiB0
aXRsZT0i5LiL5LiA6aG1IiAke2VuZCA+PSBEUF9NQVhfWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+
4oC6PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieSsxMDAiIHRpdGxlPSLlkI4gMTAwIOW5tCIgJHtlbmQgPj0g
RFBfTUFYX1lFQVIgPyAnZGlzYWJsZWQnIDogJyd9PsK7PC9idXR0b24+CiAgICAgICAgICAgIDwv
ZGl2PmA7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgeSA9
IHN0YXJ0OyB5IDw9IGVuZDsgeSsrKSB7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0geSA8
IHRZOwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBhcnRzWzBdID09
PSB5OwogICAgICAgICAgICBjb25zdCBpc1RvZGF5ID0geSA9PT0gdFk7CiAgICAgICAgICAgIGNl
bGxzLnB1c2goYDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6
ICcnfSR7aXNTZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRw
LXllYXI9IiR7eX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7eX08L2J1dHRvbj5g
KTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9ImRwLWdyaWQt
NHgzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIGlmIChkcC5tb2Rl
ID09PSAnbW9udGgnKSB7CiAgICAgICAgICBjb25zdCBjYW5QcmV2WWVhciA9IGRwLnZpZXdZZWFy
ID4gbWluQWN0aXZlWWVhcjsKICAgICAgICAgIGNvbnN0IGNhbk5leHRZZWFyID0gZHAudmlld1ll
YXIgPCBEUF9NQVhfWUVBUjsKICAgICAgICAgIGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0
dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1wcmV2IiB0
aXRsZT0i5LiK5LiA5bm0IiAke2NhblByZXZZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLk8L2J1
dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0
b24iIGRhdGEtZHA9InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ9
5bm0PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBl
PSJidXR0b24iIGRhdGEtZHA9Im15LW5leHQiIHRpdGxlPSLkuIvkuIDlubQiICR7Y2FuTmV4dFll
YXIgPyAnJyA6ICdkaXNhYmxlZCd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBjZWxs
cyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgbSA9IDE7IG0gPD0gMTI7IG0rKykgewogICAgICAg
ICAgICBjb25zdCBkaXNhYmxlZCA9IGRwLnZpZXdZZWFyIDwgdFkgfHwgKGRwLnZpZXdZZWFyID09
PSB0WSAmJiBtIDwgdE0pOwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNl
bFBhcnRzWzBdID09PSBkcC52aWV3WWVhciAmJiBzZWxQYXJ0c1sxXSA9PT0gbTsKICAgICAgICAg
ICAgY29uc3QgaXNUb2RheSA9IGRwLnZpZXdZZWFyID09PSB0WSAmJiBtID09PSB0TTsKICAgICAg
ICAgICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMt
dG9kYXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24i
IGRhdGEtZHAtbW9udGg9IiR7bX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7bX3m
nIg8L2J1dHRvbj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xh
c3M9ImRwLWdyaWQtNHgzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNl
IHsKICAgICAgICAgIGNvbnN0IGF0TWluTW9udGggPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52
aWV3WWVhciA9PT0gdFkgJiYgZHAudmlld01vbnRoIDw9IHRNKSB8fCAoZHAudmlld1llYXIgPD0g
RFBfTUlOX1lFQVIgJiYgZHAudmlld01vbnRoIDw9IDEpOwogICAgICAgICAgY29uc3QgYXRNYXhN
b250aCA9IGRwLnZpZXdZZWFyID49IERQX01BWF9ZRUFSICYmIGRwLnZpZXdNb250aCA+PSAxMjsK
ICAgICAgICAgIGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29u
LWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJtLXByZXYiIHRpdGxlPSLkuIrkuKrmnIgiICR7
YXRNaW5Nb250aCA/ICdkaXNhYmxlZCcgOiAnJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRwLXRpdGxlLWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC10aXRsZS1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8teWVhciIgdGl0bGU9IumAieaL
qeW5tOS7vSI+JHtkcC52aWV3WWVhcn3lubQ8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJkcC10aXRsZS1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8tbW9udGgiIHRp
dGxlPSLpgInmi6nmnIjku70iPiR7ZHAudmlld01vbnRofeaciDwvYnV0dG9uPgogICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1
dHRvbiIgZGF0YS1kcD0ibS1uZXh0IiB0aXRsZT0i5LiL5Liq5pyIIiAke2F0TWF4TW9udGggPyAn
ZGlzYWJsZWQnIDogJyd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBmaXJzdERheSA9
IG5ldyBEYXRlKERhdGUuVVRDKGRwLnZpZXdZZWFyLCBkcC52aWV3TW9udGggLSAxLCAxKSkuZ2V0
VVRDRGF5KCk7CiAgICAgICAgICBjb25zdCB0b3RhbERheXMgPSBkYXlzSW5Nb250aChkcC52aWV3
WWVhciwgZHAudmlld01vbnRoKTsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAg
ICBmb3IgKGxldCBpID0gMDsgaSA8IGZpcnN0RGF5OyBpKyspIGNlbGxzLnB1c2goJzxzcGFuPjwv
c3Bhbj4nKTsKICAgICAgICAgIGZvciAobGV0IGQgPSAxOyBkIDw9IHRvdGFsRGF5czsgZCsrKSB7
CiAgICAgICAgICAgIGNvbnN0IHltZCA9IGZtdFltZChkcC52aWV3WWVhciwgZHAudmlld01vbnRo
LCBkKTsKICAgICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSB5bWQgPCB0b2RheUNuOwogICAgICAg
ICAgICBjb25zdCBpc1RvZGF5ID0geW1kID09PSB0b2RheUNuOwogICAgICAgICAgICBjb25zdCBp
c1NlbCA9IHltZCA9PT0gc2VsVmFsOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNs
YXNzPSJkcC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1z
ZWxlY3RlZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1kYXk9IiR7eW1kfSIgJHtkaXNh
YmxlZCA/ICdkaXNhYmxlZCcgOiAnJ30+JHtkfTwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAg
ICAgICAgYm9keUh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXdlZWtkYXlzIj48
c3Bhbj7ml6U8L3NwYW4+PHNwYW4+5LiAPC9zcGFuPjxzcGFuPuS6jDwvc3Bhbj48c3Bhbj7kuIk8
L3NwYW4+PHNwYW4+5ZubPC9zcGFuPjxzcGFuPuS6lDwvc3Bhbj48c3Bhbj7lha08L3NwYW4+PC9k
aXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWRheXMiPiR7Y2VsbHMuam9pbignJyl9PC9k
aXY+YDsKICAgICAgICB9CgogICAgICAgIGRwRWwuaW5uZXJIVE1MID0gYAogICAgICAgICAgPGRp
diBjbGFzcz0iZHAtaGVhZCI+JHtoZWFkSHRtbH08L2Rpdj4KICAgICAgICAgICR7Ym9keUh0bWx9
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1mb290Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0i
ZHAtcXVpY2stZ3JvdXAiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0
biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNrPSIzMCI+KzMw5aSpPC9idXR0b24+CiAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHAtcXVpY2s9IjkwIj4rOTDlpKk8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJkcC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMXkiPisx5bm0PC9i
dXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1x
dWljay1idG4gY2xlYXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iY2xlYXIiPuawuOS4
jei/h+acnzwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICBwb3NpdGlvbkRhdGVQ
aWNrZXIoKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBvcGVuRGF0ZVBpY2tlcihpbnB1dEVsKSB7
CiAgICAgICAgY29uc3QgdG9kYXlQYXJ0cyA9IHBhcnNlWW1kUGFydHMoZ2V0VG9kYXlDbigpKSB8
fCBbMjAyNSwgMSwgMV07CiAgICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKGlu
cHV0RWwudmFsdWUudHJpbSgpKTsKICAgICAgICBjb25zdCBiYXNlID0gc2VsUGFydHMgfHwgdG9k
YXlQYXJ0czsKICAgICAgICBkcC50YXJnZXQgPSBpbnB1dEVsOwogICAgICAgIGRwLnZpZXdZZWFy
ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSLCBiYXNlWzBdKSk7
CiAgICAgICAgZHAudmlld01vbnRoID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMTIsIGJhc2VbMV0p
KTsKICAgICAgICBkcC55ZWFyUGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVh
cik7CiAgICAgICAgZHAubW9kZSA9ICdkYXknOwogICAgICAgIGRwLm9wZW4gPSB0cnVlOwoKICAg
ICAgICBjb25zdCBob3N0ID0gaW5wdXRFbC5jbG9zZXN0KCdkaWFsb2cnKSB8fCBkb2N1bWVudC5i
b2R5OwogICAgICAgIGlmIChkcE1hc2sucGFyZW50Tm9kZSAhPT0gaG9zdCkgaG9zdC5hcHBlbmRD
aGlsZChkcE1hc2spOwogICAgICAgIGlmIChkcEVsLnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3Qu
YXBwZW5kQ2hpbGQoZHBFbCk7CiAgICAgICAgZHBNYXNrLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsK
ICAgICAgICBkcEVsLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICByZW5kZXJEYXRlUGlj
a2VyKCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gY2xvc2VEYXRlUGlja2VyKCkgewogICAgICAg
IGlmICghZHAub3BlbikgcmV0dXJuOwogICAgICAgIGRwLm9wZW4gPSBmYWxzZTsKICAgICAgICBk
cC50YXJnZXQgPSBudWxsOwogICAgICAgIGRwTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7
CiAgICAgICAgZHBFbC5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgIH0KCiAgICAgIGRw
TWFzay5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGNsb3NlRGF0ZVBpY2tlcik7CiAgICAgIHdp
bmRvdy5hZGRFdmVudExpc3RlbmVyKCdyZXNpemUnLCBwb3NpdGlvbkRhdGVQaWNrZXIpOwogICAg
ICBkcEVsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgZSA9PiB7CiAgICAgICAgY29uc3QgYnRu
ID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4gfHwgYnRuLmRp
c2FibGVkKSByZXR1cm47CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwKSB7CiAgICAgICAgICBj
b25zdCBhY3QgPSBidG4uZGF0YXNldC5kcDsKICAgICAgICAgIGlmIChhY3QgPT09ICd0by15ZWFy
JykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7IGRw
Lm1vZGUgPSAneWVhcic7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3RvLW1vbnRoJykg
eyBkcC5tb2RlID0gJ21vbnRoJzsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneS0xMDAn
KSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VT
dGFydCAtIDEwMCk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTInKSB7IGRwLnll
YXJQYWdlU3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFydCAtIDEy
KTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneSsxMicpIHsgZHAueWVhclBhZ2VTdGFy
dCA9IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMik7IH0K
ICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3krMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0g
TWF0aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgZHAueWVhclBhZ2VTdGFydCArIDEwMCk7IH0KICAg
ICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ215LXByZXYnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5t
YXgoRFBfTUlOX1lFQVIsIGRwLnZpZXdZZWFyIC0gMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFj
dCA9PT0gJ215LW5leHQnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRw
LnZpZXdZZWFyICsgMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ20tcHJldicpIHsK
ICAgICAgICAgICAgaWYgKGRwLnZpZXdNb250aCA9PT0gMSkgeyBkcC52aWV3WWVhciA9IE1hdGgu
bWF4KERQX01JTl9ZRUFSLCBkcC52aWV3WWVhciAtIDEpOyBkcC52aWV3TW9udGggPSAxMjsgfQog
ICAgICAgICAgICBlbHNlIGRwLnZpZXdNb250aCAtPSAxOwogICAgICAgICAgfSBlbHNlIGlmIChh
Y3QgPT09ICdtLW5leHQnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEyKSB7
IGRwLnZpZXdZZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZpZXdZZWFyICsgMSk7IGRw
LnZpZXdNb250aCA9IDE7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggKz0gMTsKICAg
ICAgICAgIH0KICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsK
ICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwWWVhcikgewogICAgICAgICAgZHAu
dmlld1llYXIgPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHBZZWFyKTsKICAgICAgICAgIGRwLm1vZGUg
PSAnbW9udGgnOwogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBNb250aCkgewogICAgICAgICAg
ZHAudmlld01vbnRoID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRwTW9udGgpOwogICAgICAgICAgZHAu
bW9kZSA9ICdkYXknOwogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0
dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBEYXkpIHsKICAgICAgICAg
IGlmIChkcC50YXJnZXQpIGRwLnRhcmdldC52YWx1ZSA9IGJ0bi5kYXRhc2V0LmRwRGF5OwogICAg
ICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAg
ICAgIGlmIChidG4uZGF0YXNldC5kcFF1aWNrKSB7CiAgICAgICAgICBjb25zdCBxID0gYnRuLmRh
dGFzZXQuZHBRdWljazsKICAgICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAg
ICAgICAgICBpZiAoZHAudGFyZ2V0KSB7CiAgICAgICAgICAgIGlmIChxID09PSAnY2xlYXInKSBk
cC50YXJnZXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzMwJykgZHAu
dGFyZ2V0LnZhbHVlID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgMzApOwogICAgICAgICAgICBl
bHNlIGlmIChxID09PSAnOTAnKSBkcC50YXJnZXQudmFsdWUgPSBhZGREYXlzQ2xhbXBlZCh0b2Rh
eUNuLCA5MCk7CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICcxeScpIGRwLnRhcmdldC52YWx1
ZSA9IGFkZFllYXJzQ2xhbXBlZCh0b2RheUNuLCAxKTsKICAgICAgICAgIH0KICAgICAgICAgIGNs
b3NlRGF0ZVBpY2tlcigpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBbJyNkLWV4cCcsICcj
Yy1leHAnXS5mb3JFYWNoKHNlbCA9PiB7CiAgICAgICAgY29uc3QgZWwgPSAkKHNlbCk7CiAgICAg
ICAgZWwuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBvcGVuRGF0ZVBpY2tlcihlbCkp
OwogICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICAg
IGlmIChlLmtleSA9PT0gJ0VudGVyJyB8fCBlLmtleSA9PT0gJyAnKSB7CiAgICAgICAgICAgIGUu
cHJldmVudERlZmF1bHQoKTsKICAgICAgICAgICAgb3BlbkRhdGVQaWNrZXIoZWwpOwogICAgICAg
ICAgfQogICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgIGNyZWF0ZURpYWxvZy5hZGRFdmVudExp
c3RlbmVyKCdjYW5jZWwnLCBlID0+IHsKICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAgICAg
ZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAg
fQogICAgICB9KTsKICAgICAgY3JlYXRlRGlhbG9nLmFkZEV2ZW50TGlzdGVuZXIoJ2Nsb3NlJywg
Y2xvc2VEYXRlUGlja2VyKTsKCiAgICAgIGRyYXdlck1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCBjbG9zZURyYXdlcik7CiAgICAgICQoJyNkLWNsb3NlJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBjbG9zZURyYXdlcik7CiAgICAgICQoJyNkLWV4cC1jbGVhcicpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcjZC1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURhdGVQ
aWNrZXIoKTsgfSk7CiAgICAgIGRvY3VtZW50LmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBl
ID0+IHsKICAgICAgICBpZiAoZS5rZXkgPT09ICdFc2NhcGUnKSB7CiAgICAgICAgICBpZiAoZHAu
b3BlbikgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAgIGNsb3Nl
RGF0ZVBpY2tlcigpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CiAgICAgICAgICBp
ZiAoc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVsbCAmJiAhcmVzZXREaWFsb2cub3BlbiAmJiAhZGVs
ZXRlRGlhbG9nLm9wZW4gJiYgIXJlc2V0UmVzdWx0RGlhbG9nLm9wZW4pIHsKICAgICAgICAgICAg
Y2xvc2VEcmF3ZXIoKTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgJCgn
I2RyYXdlci1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAg
ICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vy
cy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYg
KCF1c2VyKSByZXR1cm47CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gdXNlci5pc19hZG1pbiA/
ICcnIDogJCgnI2QtZXhwJykudmFsdWUudHJpbSgpOwogICAgICAgIGlmIChleHBpcmVzQXQgJiYg
IS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0
KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZ
WVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICBxdW90YV9nYjogTnVtYmVyKCQoJyNkLXF1b3Rh
JykudmFsdWUpLAogICAgICAgICAgbm90ZTogJCgnI2Qtbm90ZScpLnZhbHVlLnRyaW0oKSwKICAg
ICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAgIHN1Yl9tb2RlOiAkKCcjZC1t
b2RlJykudmFsdWUKICAgICAgICB9OwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgK
ICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3By
b2ZpbGVgLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHBheWxvYWQsCiAgICAgICAgICBg
5bey5pu05pawICR7dXNlci51c2VybmFtZX0g55qE6LWE5paZYAogICAgICAgICk7CiAgICAgICAg
aWYgKHJlcykgY2xvc2VEcmF3ZXIoKTsKICAgICAgfSk7CgogICAgICAkKCcjZC10b2dnbGUtYnRu
JykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29uc3Qg
dXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJV
c2VyKTsKICAgICAgICBpZiAoIXVzZXIgfHwgdXNlci5pc19hZG1pbikgcmV0dXJuOwogICAgICAg
IGNvbnN0IG5leHRFbmFibGVkID0gIXVzZXIuZW5hYmxlZDsKICAgICAgICBjb25zdCByZXMgPSBh
d2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXIu
dXNlcm5hbWUpfS9zdGF0dXNgLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsgZW5hYmxl
ZDogbmV4dEVuYWJsZWQgfSwKICAgICAgICAgIGDnlKjmiLcgJHt1c2VyLnVzZXJuYW1lfSDlt7Ik
e25leHRFbmFibGVkID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gCiAgICAgICAgKTsKICAgICAgICBp
ZiAocmVzKSB7CiAgICAgICAgICBjb25zdCB1cGRhdGVkID0gc3RhdGUudXNlcnMuZmluZCh1ID0+
IHUudXNlcm5hbWUgPT09IHVzZXIudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHVwZGF0ZWQpICQo
JyNkLXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVwZGF0ZWQuZW5hYmxlZCA/ICflgZznlKjo
r6XnlKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAg
ICQoJyNkLXJlc2V0LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAg
ICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3Rh
dGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVy
bjsKICAgICAgICAkKCcjcmVzZXQtY29weScpLnRleHRDb250ZW50ID0gYOehruiupOmHjee9riAk
e3VzZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOS4juiKgueCueWvhueggeWQl++8n+mHjee9
ruWQjuaXp+iuoumYhemTvuaOpeWSjOaXp+WvhueggeWwhueri+WNs+WkseaViO+8jOW3sui/nuaO
peiuvuWkh+S8mumprOS4iuaWree9keOAgmA7CiAgICAgICAgcmVzZXREaWFsb2cuc2hvd01vZGFs
KCk7CiAgICAgIH0pOwoKICAgICAgJCgnI3Jlc2V0LWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRy
YXdlclVzZXI7CiAgICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IHJl
cyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQo
dXNlcm5hbWUpfS9yZXNldC1jcmVkZW50aWFsc2AsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAg
ICB7fSwKICAgICAgICAgICcnCiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSB7CiAgICAgICAg
ICByZXNldERpYWxvZy5jbG9zZSgpOwogICAgICAgICAgc3RhdGUucmVzZXRSZXN1bHRVcmwgPSBy
ZXMuc3Vic2NyaXB0aW9uIHx8ICcnOwogICAgICAgICAgJCgnI3Jlc2V0LXJlc3VsdC1jb3B5Jyku
dGV4dENvbnRlbnQgPSBg5bey6YeN572uICR7dXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOS4juiK
gueCueWvhuegge+8jOaXp+WHreivgeW3sueri+WNs+WkseaViOOAgmA7CiAgICAgICAgICAkKCcj
cmVzZXQtcmVzdWx0LXVybCcpLnRleHRDb250ZW50ID0gc3RhdGUucmVzZXRSZXN1bHRVcmw7CiAg
ICAgICAgICBpZiAoc3RhdGUucmVzZXRSZXN1bHRVcmwpIHsKICAgICAgICAgICAgYXdhaXQgY29w
eVRleHQoc3RhdGUucmVzZXRSZXN1bHRVcmwsIGAke3VzZXJuYW1lfSDnmoTmlrDorqLpmIXlnLDl
nYDlt7Loh6rliqjlpI3liLZgKTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHRvYXN0
KGAke3VzZXJuYW1lfSDnmoTorqLpmIXkuI7lr4bnoIHlt7Lph43nva5gKTsKICAgICAgICAgIH0K
ICAgICAgICAgIHJlc2V0UmVzdWx0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAgIH0KICAgICAg
fSk7CgogICAgICAkKCcjcmVzZXQtcmVzdWx0LWNvcHktYnRuJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCAoKSA9PiB7CiAgICAgICAgaWYgKHN0YXRlLnJlc2V0UmVzdWx0VXJsKSBjb3B5VGV4
dChzdGF0ZS5yZXNldFJlc3VsdFVybCwgJ+aWsOiuoumYheWcsOWdgOW3suWkjeWIticpOwogICAg
ICB9KTsKCiAgICAgICQoJyNkLWRlbGV0ZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
ICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNl
cm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2VyLmlz
X2FkbWluKSByZXR1cm47CiAgICAgICAgJCgnI2RlbGV0ZS1jb3B5JykudGV4dENvbnRlbnQgPSBg
5Yig6ZmkICR7dXNlci51c2VybmFtZX0g5ZCO77yM5YW26K6i6ZiF5Zyw5Z2A5ZKMIEh5c3Rlcmlh
MiAvIFRVSUMg5Yet5o2u5bCG56uL5Y2z5aSx5pWI77yM5q2k5pON5L2c5LiN5Y+v5pKk6ZSA44CC
YDsKICAgICAgICBkZWxldGVEaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgIH0pOwoKICAgICAgJCgn
I2RlbGV0ZS1jb25maXJtJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7
CiAgICAgICAgY29uc3QgdXNlcm5hbWUgPSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICgh
dXNlcm5hbWUpIHJldHVybjsKICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAg
ICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXJuYW1lKX1gLAogICAgICAgICAg
J0RFTEVURScsCiAgICAgICAgICB1bmRlZmluZWQsCiAgICAgICAgICBg55So5oi3ICR7dXNlcm5h
bWV9IOW3suWIoOmZpGAKICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHsKICAgICAgICAgIGRl
bGV0ZURpYWxvZy5jbG9zZSgpOwogICAgICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICB9CiAg
ICAgIH0pOwoKICAgICAgLyogQ2FyZCAmIFRhYmxlIENsaWNrIERlbGVnYXRpb24gKi8KICAgICAg
ZnVuY3Rpb24gaGFuZGxlVXNlckFjdGlvbihlKSB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJn
ZXQuY2xvc2VzdCgnW2RhdGEtYWN0aW9uXScpOwogICAgICAgIGlmICghYnRuKSByZXR1cm47CiAg
ICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBi
dG4uZGF0YXNldC51c2VyKTsKICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICBpZiAo
YnRuLmRhdGFzZXQuYWN0aW9uID09PSAnY29weScpIHsKICAgICAgICAgIGNvcHlUZXh0KHVzZXIu
c3Vic2NyaXB0aW9uLCBgJHt1c2VyLnVzZXJuYW1lfSDnmoTorqLpmIXlnLDlnYDlt7LlpI3liLZg
KTsKICAgICAgICB9IGVsc2UgaWYgKGJ0bi5kYXRhc2V0LmFjdGlvbiA9PT0gJ21hbmFnZScpIHsK
ICAgICAgICAgIG9wZW5EcmF3ZXIodXNlcik7CiAgICAgICAgfQogICAgICB9CiAgICAgIGNhcmRz
Qm94LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CiAgICAgIHRh
YmxlQm9keS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGhhbmRsZVVzZXJBY3Rpb24pOwoKICAg
ICAgLyogQ3JlYXRlIFVzZXIgRGlhbG9nICovCiAgICAgICQoJyNhZGQtdXNlci1idG4nKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICAkKCcjYy11c2VybmFtZScpLnZh
bHVlID0gJyc7CiAgICAgICAgJCgnI2MtcXVvdGEnKS52YWx1ZSA9ICcxMDAnOwogICAgICAgICQo
JyNjLW5vdGUnKS52YWx1ZSA9ICcnOwogICAgICAgICQoJyNjLW1vZGUnKS52YWx1ZSA9ICdjYW1w
dXMnOwogICAgICAgICQoJyNjLWV4cCcpLnZhbHVlID0gJyc7CiAgICAgICAgY3JlYXRlRGlhbG9n
LnNob3dNb2RhbCgpOwogICAgICAgICQoJyNjLXVzZXJuYW1lJykuZm9jdXMoKTsKICAgICAgfSk7
CiAgICAgICQoJyNjLWV4cC1jbGVhcicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4g
eyAkKCcjYy1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgICQo
JyNjcmVhdGUtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewog
ICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCB1c2VybmFtZSA9ICQoJyNj
LXVzZXJuYW1lJykudmFsdWUudHJpbSgpOwogICAgICAgIGNvbnN0IGV4cGlyZXNBdCA9ICQoJyNj
LWV4cCcpLnZhbHVlLnRyaW0oKTsKICAgICAgICBpZiAoZXhwaXJlc0F0ICYmICEvXlxkezR9LVxk
ezJ9LVxkezJ9JC8udGVzdChleHBpcmVzQXQpKSB7CiAgICAgICAgICB0b2FzdCgn5Yiw5pyf5pel
5pyf5qC85byP5LiN5q2j56Gu77yM6K+36L6T5YWlIDQg5L2N5bm05Lu977yIWVlZWS1NTS1ERO+8
iScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBwYXls
b2FkID0gewogICAgICAgICAgdXNlcm5hbWUsCiAgICAgICAgICBxdW90YV9nYjogTnVtYmVyKCQo
JyNjLXF1b3RhJykudmFsdWUpLAogICAgICAgICAgbm90ZTogJCgnI2Mtbm90ZScpLnZhbHVlLnRy
aW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAgIHN1Yl9tb2Rl
OiAkKCcjYy1tb2RlJykudmFsdWUKICAgICAgICB9OwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0
IG11dGF0ZSgnL3VzZXJzJywgJ1BPU1QnLCBwYXlsb2FkLCBg55So5oi3ICR7dXNlcm5hbWV9IOW3
suWIm+W7umApOwogICAgICAgIGlmIChyZXMpIGNyZWF0ZURpYWxvZy5jbG9zZSgpOwogICAgICB9
KTsKCiAgICAgIC8qIERpYWxvZyBjbG9zZSBidXR0b25zICovCiAgICAgICQkKCdbZGF0YS1jbG9z
ZV0nKS5mb3JFYWNoKGJ0biA9PiB7CiAgICAgICAgYnRuLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgKCkgPT4gewogICAgICAgICAgY29uc3QgZGxnID0gJChgIyR7YnRuLmRhdGFzZXQuY2xvc2V9
YCk7CiAgICAgICAgICBpZiAoZGxnICYmIGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsKICAgICAgICB9
KTsKICAgICAgfSk7CgogICAgICAvKiBTZXR0aW5ncyBGb3JtICovCiAgICAgIGZ1bmN0aW9uIHN5
bmNBdXRvRGlzYWJsZVN3aXRjaCgpIHsKICAgICAgICBjb25zdCBzdyA9ICQoJyNzZXQtYXV0by1k
aXNhYmxlJyk7CiAgICAgICAgc3cuY2xhc3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0ZS5hdXRvRGlz
YWJsZSk7CiAgICAgICAgc3cuc2V0QXR0cmlidXRlKCdhcmlhLWNoZWNrZWQnLCBTdHJpbmcoc3Rh
dGUuYXV0b0Rpc2FibGUpKTsKICAgICAgfQogICAgICAkKCcjc2V0LWF1dG8tZGlzYWJsZScpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLmF1dG9EaXNhYmxl
ID0gIXN0YXRlLmF1dG9EaXNhYmxlOwogICAgICAgIHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVl
OwogICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICB9KTsKICAgICAgJCgnI3Nl
dC1xdW90YS10YicpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4geyBzdGF0ZS5zZXR0
aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7CiAgICAgICQoJyNzZXQtcmVzZXQtZGF5JykuYWRkRXZlbnRM
aXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7IHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOyB9KTsK
CiAgICAgICQoJyNzZXR0aW5ncy1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5
bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHF1b3Rh
VGIgPSBOdW1iZXIoJCgnI3NldC1xdW90YS10YicpLnZhbHVlKTsKICAgICAgICBjb25zdCByZXNl
dERheSA9IHBhcnNlSW50KCQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUsIDEwKTsKICAgICAgICBp
ZiAoIU51bWJlci5pc0Zpbml0ZShxdW90YVRiKSB8fCBxdW90YVRiIDw9IDApIHsKICAgICAgICAg
IHRvYXN0KCfmnI3liqHlmajmnIjmtYHph4/kuIrpmZDlv4XpobvlpKfkuo4gMCcsIHRydWUpOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoIU51bWJlci5pc0ludGVnZXIo
cmVzZXREYXkpIHx8IHJlc2V0RGF5IDwgMSB8fCByZXNldERheSA+IDMxKSB7CiAgICAgICAgICB0
b2FzdCgn6LSm5Y2V6YeN572u5pel5b+F6aG75Li6IDHigJMzMSDkuYvpl7TnmoTmlbTmlbAnLCB0
cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcmVzID0gYXdh
aXQgbXV0YXRlKAogICAgICAgICAgJy9zZXJ2ZXItcXVvdGEnLAogICAgICAgICAgJ1BBVENIJywK
ICAgICAgICAgIHsKICAgICAgICAgICAgcXVvdGFfdGI6IHF1b3RhVGIsCiAgICAgICAgICAgIGJp
bGxpbmdfcmVzZXRfZGF5OiByZXNldERheSwKICAgICAgICAgICAgYXV0b19kaXNhYmxlX292ZXJf
cXVvdGE6IHN0YXRlLmF1dG9EaXNhYmxlCiAgICAgICAgICB9LAogICAgICAgICAgJ+i0puWNleS4
jumFjemineiuvue9ruW3suS/neWtmCcKICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHN0YXRl
LnNldHRpbmdzRGlydHkgPSBmYWxzZTsKICAgICAgfSk7CgogICAgICAvKiBTZXJ2ZXIgSGVhbHRo
ICg1cyBpbmRlcGVuZGVudCBwb2xsaW5nIHZpYSBHRVQgYXBpL3N5c3RlbSkgKi8KICAgICAgZnVu
Y3Rpb24gZm9ybWF0VXB0aW1lKHNlYykgewogICAgICAgIGlmIChzZWMgPT09IG51bGwgfHwgc2Vj
ID09PSB1bmRlZmluZWQgfHwgIU51bWJlci5pc0Zpbml0ZShOdW1iZXIoc2VjKSkgfHwgTnVtYmVy
KHNlYykgPCAwKSByZXR1cm4gJ+KAlCc7CiAgICAgICAgY29uc3QgdG90YWwgPSBNYXRoLmZsb29y
KE51bWJlcihzZWMpKTsKICAgICAgICBjb25zdCBkID0gTWF0aC5mbG9vcih0b3RhbCAvIDg2NDAw
KTsKICAgICAgICBjb25zdCBoID0gTWF0aC5mbG9vcigodG90YWwgJSA4NjQwMCkgLyAzNjAwKTsK
ICAgICAgICBjb25zdCBtID0gTWF0aC5mbG9vcigodG90YWwgJSAzNjAwKSAvIDYwKTsKICAgICAg
ICBjb25zdCBzID0gdG90YWwgJSA2MDsKICAgICAgICBpZiAoZCA+IDApIHJldHVybiBg5bey6L+Q
6KGMICR7ZH3lpKkgJHtofeWwj+aXtiAke2195YiGYDsKICAgICAgICBpZiAoaCA+IDApIHJldHVy
biBg5bey6L+Q6KGMICR7aH3lsI/ml7YgJHttfeWIhmA7CiAgICAgICAgaWYgKG0gPiAwKSByZXR1
cm4gYOW3sui/kOihjCAke2195YiGICR7c33np5JgOwogICAgICAgIHJldHVybiBg5bey6L+Q6KGM
ICR7c33np5JgOwogICAgICB9CgogICAgICBmdW5jdGlvbiBzZXRTeXNCYXIodmFsSWQsIGJhcklk
LCBwY3QpIHsKICAgICAgICBjb25zdCB2YWxFbCA9ICQodmFsSWQpOwogICAgICAgIGNvbnN0IGJh
ckVsID0gJChiYXJJZCk7CiAgICAgICAgaWYgKHBjdCA9PT0gbnVsbCB8fCBwY3QgPT09IHVuZGVm
aW5lZCB8fCAhTnVtYmVyLmlzRmluaXRlKE51bWJlcihwY3QpKSkgewogICAgICAgICAgdmFsRWwu
dGV4dENvbnRlbnQgPSAn4oCUJzsKICAgICAgICAgIGJhckVsLnN0eWxlLndpZHRoID0gJzAlJzsK
ICAgICAgICAgIGJhckVsLmNsYXNzTmFtZSA9ICcnOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KICAgICAgICBjb25zdCBuID0gTWF0aC5tYXgoMCwgTWF0aC5taW4oMTAwLCBOdW1iZXIocGN0
KSkpOwogICAgICAgIHZhbEVsLnRleHRDb250ZW50ID0gYCR7bi50b0ZpeGVkKDEpfSVgOwogICAg
ICAgIGJhckVsLnN0eWxlLndpZHRoID0gYCR7bi50b0ZpeGVkKDEpfSVgOwogICAgICAgIGJhckVs
LmNsYXNzTmFtZSA9IG4gPj0gOTAgPyAnZGFuZ2VyJyA6IG4gPj0gNzUgPyAnd2FybicgOiAnJzsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyU3lzdGVtKGRhdGEpIHsKICAgICAgICBjb25z
dCBzYiA9IGRhdGEuc2luZ19ib3ggfHwge307CiAgICAgICAgY29uc3QgYmFkZ2UgPSAkKCcjc3lz
LXN0YXR1cy1iYWRnZScpOwogICAgICAgIGNvbnN0IHN0ID0gU3RyaW5nKHNiLmFjdGl2ZV9zdGF0
ZSB8fCAndW5rbm93bicpOwogICAgICAgIGlmIChzdCA9PT0gJ2FjdGl2ZScpIHsKICAgICAgICAg
IGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSBnb29kJzsKICAgICAgICAgIGJhZGdlLnRleHRDb250
ZW50ID0gJ+i/kOihjOS4rSc7CiAgICAgICAgfSBlbHNlIGlmIChzdCA9PT0gJ2RyeS1ydW4nKSB7
CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgYWNjZW50JzsKICAgICAgICAgIGJh
ZGdlLnRleHRDb250ZW50ID0gJ+aymeebkumihOiniCc7CiAgICAgICAgfSBlbHNlIGlmIChzdCA9
PT0gJ2luYWN0aXZlJyB8fCBzdCA9PT0gJ2ZhaWxlZCcgfHwgc3QgPT09ICdkZWFjdGl2YXRpbmcn
KSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZGFuZ2VyJzsKICAgICAgICAg
IGJhZGdlLnRleHRDb250ZW50ID0gJ+W3suWBnOatoic7CiAgICAgICAgfSBlbHNlIHsKICAgICAg
ICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSc7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVu
dCA9IHN0ID09PSAndW5rbm93bicgPyAn54q25oCB5pyq55+lJyA6IHN0OwogICAgICAgIH0KICAg
ICAgICAkKCcjc3lzLXVwdGltZScpLnRleHRDb250ZW50ID0gZm9ybWF0VXB0aW1lKHNiLnVwdGlt
ZV9zZWNvbmRzKTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtY3B1LXZhbCcsICcjc3lzLWNwdS1i
YXInLCBkYXRhLmNwdV9wZXJjZW50KTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtbWVtLXZhbCcs
ICcjc3lzLW1lbS1iYXInLCBkYXRhLm1lbW9yeSA/IGRhdGEubWVtb3J5LnBlcmNlbnQgOiBudWxs
KTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtZGlzay12YWwnLCAnI3N5cy1kaXNrLWJhcicsIGRh
dGEuZGlzayA/IGRhdGEuZGlzay5wZXJjZW50IDogbnVsbCk7CgogICAgICAgIGNvbnN0IHBhcnRz
ID0gW107CiAgICAgICAgaWYgKGRhdGEubWVtb3J5ICYmIGRhdGEubWVtb3J5LnRvdGFsX2J5dGVz
KSB7CiAgICAgICAgICBwYXJ0cy5wdXNoKGDlhoXlrZggJHtmb3JtYXRCeXRlcyhkYXRhLm1lbW9y
eS51c2VkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRhdGEubWVtb3J5LnRvdGFsX2J5dGVzKX1g
KTsKICAgICAgICB9CiAgICAgICAgaWYgKGRhdGEuZGlzayAmJiBkYXRhLmRpc2sudG90YWxfYnl0
ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1c2goYOejgeebmCAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlz
ay51c2VkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlzay50b3RhbF9ieXRlcyl9YCk7
CiAgICAgICAgfQogICAgICAgICQoJyNzeXMtZGV0YWlsJykudGV4dENvbnRlbnQgPSBwYXJ0cy5s
ZW5ndGgKICAgICAgICAgID8gYCR7cGFydHMuam9pbignIMK3ICcpfSDCtyDmr48gNSDnp5LliLfm
lrBgCiAgICAgICAgICA6IChzdCA9PT0gJ2RyeS1ydW4nID8gJ+aymeebkumihOiniOaooeW8j++8
iOaXoOWuv+S4u+acuui1hOa6kOaVsOaNru+8iScgOiAn5b2T5YmN546v5aKD5pqC5LiN5pSv5oyB
5Li75py66LWE5rqQ6YeH6ZuGJyk7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWRT
eXN0ZW0oKSB7CiAgICAgICAgaWYgKHN0YXRlLnN5c0xvYWRpbmcpIHJldHVybjsKICAgICAgICBz
dGF0ZS5zeXNMb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0
YSA9IGF3YWl0IHJlcXVlc3QoJy9zeXN0ZW0nKTsKICAgICAgICAgIHJlbmRlclN5c3RlbShkYXRh
KTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICAkKCcjc3lzLWRldGFpbCcpLnRleHRD
b250ZW50ID0gJ+WBpeW6t+ebkeaOp+aaguaXtuS4jeWPr+eUqO+8jOWwhuiHquWKqOmHjeivleKA
pic7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLnN5c0xvYWRpbmcgPSBmYWxz
ZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIC8qIERpcmVjdCBSdWxlcyAoTGVmdC1SaWdodCBT
cGxpdCBQYW5lICsgZVRMRCsxIE5vcm1hbGl6YXRpb24pICovCiAgICAgIGNvbnN0IE1VTFRJX1BB
UlRfU1VGRklYRVMgPSBuZXcgU2V0KFsKICAgICAgICAnZWR1LmNuJywgJ2dvdi5jbicsICdjb20u
Y24nLCAnbmV0LmNuJywgJ29yZy5jbicsICdhYy5jbicsICdtaWwuY24nLAogICAgICAgICdjby51
aycsICdhYy51aycsICdvcmcudWsnLCAnZ292LnVrJywKICAgICAgICAnY28uanAnLCAnYWMuanAn
LCAnbmUuanAnLCAnb3IuanAnLCAnZ28uanAnLAogICAgICAgICdjb20uaGsnLCAnZWR1LmhrJywg
J2dvdi5oaycsICdvcmcuaGsnLAogICAgICAgICdjb20udHcnLCAnZWR1LnR3JywgJ2dvdi50dycs
ICdvcmcudHcnLAogICAgICAgICdjb20uYXUnLCAnZWR1LmF1JywgJ2dvdi5hdScsCiAgICAgICAg
J2NvbS5zZycsICdlZHUuc2cnLAogICAgICAgICdjby5rcicsICdhYy5rcicKICAgICAgXSk7Cgog
ICAgICBjb25zdCBEUl9HUk9VUF9NRVRBID0gewogICAgICAgIGNuX3BhcGVyczogeyB0aXRsZTog
J+S4reaWh+iuuuaWh+W6kycsIGRlc2M6ICfnn6XnvZEgLyDkuIfmlrkgLyDnu7Tmma4gLyDotoXm
mJ/nrYknIH0sCiAgICAgICAgZW5fcGFwZXJzOiB7IHRpdGxlOiAn6Iux5paH6K665paH5bqTJywg
ZGVzYzogJ0lFRUUgLyBFbHNldmllciAvIFNwcmluZ2VyIC8gTmF0dXJlIOetiScgfSwKICAgICAg
ICBjYW1wdXNfY29tbW9uOiB7IHRpdGxlOiAn5pWZ6IKy572RIGVkdS5jbicsIGRlc2M6ICflhajl
m73pq5jmoKHlj4rnp5HnoJTpmaLmiYDln5/lkI0nIH0sCiAgICAgICAgY3VzdG9tOiB7IHRpdGxl
OiAn6Ieq5a6a5LmJ55u06L+e572R56uZJywgZGVzYzogJ+aJi+WKqOa3u+WKoOeahOWFtuS7luiu
uuaWh+aIluagoeWbreermeeCuScgfQogICAgICB9OwoKICAgICAgZnVuY3Rpb24gbm9ybWFsaXpl
Um9vdERvbWFpbihyYXcpIHsKICAgICAgICBsZXQgcyA9IFN0cmluZyhyYXcgfHwgJycpLnRyaW0o
KTsKICAgICAgICBpZiAoIXMpIHJldHVybiAnJzsKICAgICAgICBzID0gcy5yZXBsYWNlKC9eLVxz
Ki8sICcnKS50cmltKCk7CiAgICAgICAgY29uc3QgcnVsZU1hdGNoID0gL15ET01BSU4oPzotU1VG
RklYKT9ccyosXHMqKFteLFxzI10rKS9pLmV4ZWMocyk7CiAgICAgICAgaWYgKHJ1bGVNYXRjaCkg
cyA9IHJ1bGVNYXRjaFsxXS50cmltKCk7CiAgICAgICAgcyA9IHMucmVwbGFjZSgvXlthLXpBLVpd
W2EtekEtWjAtOSsuLV0qOlwvXC8vLCAnJyk7CiAgICAgICAgcyA9IHMuc3BsaXQoL1svPyNdLylb
MF07CiAgICAgICAgaWYgKHMuaW5jbHVkZXMoJ0AnKSkgcyA9IHMuc3BsaXQoJ0AnKS5wb3AoKTsK
ICAgICAgICBpZiAocy5zdGFydHNXaXRoKCdbJykpIHJldHVybiAnJzsKICAgICAgICBzID0gcy5z
cGxpdCgnOicpWzBdLnRvTG93ZXJDYXNlKCkucmVwbGFjZSgvXlwuK3xcLiskL2csICcnKTsKICAg
ICAgICBpZiAoIXMgfHwgcy5sZW5ndGggPiAyNTMgfHwgIXMuaW5jbHVkZXMoJy4nKSkgcmV0dXJu
ICcnOwogICAgICAgIGlmICgvXlxkKyg/OlwuXGQrKXszfSQvLnRlc3QocykpIHJldHVybiAnJzsK
ICAgICAgICBjb25zdCBsYWJlbHMgPSBzLnNwbGl0KCcuJyk7CiAgICAgICAgZm9yIChjb25zdCBs
Ymwgb2YgbGFiZWxzKSB7CiAgICAgICAgICBpZiAoIS9eW2EtejAtOV0oPzpbYS16MC05LV17MCw2
MX1bYS16MC05XSk/JC8udGVzdChsYmwpKSByZXR1cm4gJyc7CiAgICAgICAgfQogICAgICAgIGlm
ICghL1thLXpdLy50ZXN0KGxhYmVsc1tsYWJlbHMubGVuZ3RoIC0gMV0pKSByZXR1cm4gJyc7CiAg
ICAgICAgaWYgKE1VTFRJX1BBUlRfU1VGRklYRVMuaGFzKHMpKSByZXR1cm4gczsKICAgICAgICBp
ZiAobGFiZWxzLmxlbmd0aCA+PSAzICYmIE1VTFRJX1BBUlRfU1VGRklYRVMuaGFzKGxhYmVscy5z
bGljZSgtMikuam9pbignLicpKSkgewogICAgICAgICAgcmV0dXJuIGxhYmVscy5zbGljZSgtMyku
am9pbignLicpOwogICAgICAgIH0KICAgICAgICByZXR1cm4gbGFiZWxzLnNsaWNlKC0yKS5qb2lu
KCcuJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldEdyb3VwSWRzKCkgewogICAgICAgIGNv
bnN0IGlkcyA9IEFycmF5LmlzQXJyYXkoc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMpICYmIHN0YXRl
LmRyRGF0YS5hbGxfZ3JvdXBzLmxlbmd0aAogICAgICAgICAgPyBzdGF0ZS5kckRhdGEuYWxsX2dy
b3VwcwogICAgICAgICAgOiBbJ2NuX3BhcGVycycsICdlbl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1v
bicsICdjdXN0b20nXTsKICAgICAgICByZXR1cm4gaWRzOwogICAgICB9CgogICAgICBmdW5jdGlv
biBnZXRQcmVzZXRJbmZvKGdpZCkgewogICAgICAgIGNvbnN0IHByZXNldHMgPSBzdGF0ZS5kckRh
dGEucHJlc2V0cyB8fCB7fTsKICAgICAgICBsZXQgZW50cnkgPSBudWxsOwogICAgICAgIGlmIChB
cnJheS5pc0FycmF5KHByZXNldHMpKSB7CiAgICAgICAgICBlbnRyeSA9IHByZXNldHMuZmluZChw
ID0+IHAgJiYgcC5pZCA9PT0gZ2lkKSB8fCBudWxsOwogICAgICAgIH0gZWxzZSBpZiAocHJlc2V0
cyAmJiB0eXBlb2YgcHJlc2V0cyA9PT0gJ29iamVjdCcpIHsKICAgICAgICAgIGVudHJ5ID0gcHJl
c2V0c1tnaWRdIHx8IG51bGw7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGZhbGxiYWNrID0gRFJf
R1JPVVBfTUVUQVtnaWRdIHx8IHsgdGl0bGU6IGdpZCwgZGVzYzogJycgfTsKICAgICAgICBsZXQg
cmF3RG9tYWlucyA9IFtdOwogICAgICAgIGlmIChBcnJheS5pc0FycmF5KGVudHJ5KSkgcmF3RG9t
YWlucyA9IGVudHJ5OwogICAgICAgIGVsc2UgaWYgKGVudHJ5ICYmIHR5cGVvZiBlbnRyeSA9PT0g
J29iamVjdCcpIHJhd0RvbWFpbnMgPSBlbnRyeS5kb21haW5zIHx8IGVudHJ5LnNpdGVzIHx8IFtd
OwogICAgICAgIGNvbnN0IGRvbWFpbnMgPSByYXdEb21haW5zLm1hcChpdGVtID0+IHsKICAgICAg
ICAgIGlmICh0eXBlb2YgaXRlbSA9PT0gJ3N0cmluZycpIHJldHVybiB7IGRvbWFpbjogaXRlbSwg
bGFiZWw6IGl0ZW0gfTsKICAgICAgICAgIHJldHVybiB7IGRvbWFpbjogU3RyaW5nKGl0ZW0uZG9t
YWluIHx8ICcnKSwgbGFiZWw6IFN0cmluZyhpdGVtLmxhYmVsIHx8IGl0ZW0ubmFtZSB8fCBpdGVt
LmRvbWFpbiB8fCAnJykgfTsKICAgICAgICB9KS5maWx0ZXIoaXRlbSA9PiBpdGVtLmRvbWFpbik7
CiAgICAgICAgcmV0dXJuIHsKICAgICAgICAgIGlkOiBnaWQsCiAgICAgICAgICB0aXRsZTogKGVu
dHJ5ICYmICFBcnJheS5pc0FycmF5KGVudHJ5KSAmJiAoZW50cnkudGl0bGUgfHwgZW50cnkubmFt
ZSkpIHx8IGZhbGxiYWNrLnRpdGxlLAogICAgICAgICAgZGVzYzogKGVudHJ5ICYmICFBcnJheS5p
c0FycmF5KGVudHJ5KSAmJiBlbnRyeS5kZXNjKSB8fCBmYWxsYmFjay5kZXNjLAogICAgICAgICAg
ZG9tYWlucwogICAgICAgIH07CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWREaXJl
Y3RSdWxlcygpIHsKICAgICAgICBpZiAoc3RhdGUuZHJMb2FkaW5nKSByZXR1cm47CiAgICAgICAg
c3RhdGUuZHJMb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0
YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnKTsKICAgICAgICAgIHN0YXRlLmRyRGF0
YSA9IHsKICAgICAgICAgICAgcHJlc2V0czogZGF0YS5wcmVzZXRzIHx8IHt9LAogICAgICAgICAg
ICBlbmFibGVkX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmVuYWJsZWRfZ3JvdXBzKSA/IGRh
dGEuZW5hYmxlZF9ncm91cHMgOiBbJ2N1c3RvbSddLAogICAgICAgICAgICBkaXNhYmxlZF9kb21h
aW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJsZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVk
X2RvbWFpbnMgOiBbXSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IEFycmF5LmlzQXJyYXko
ZGF0YS5jdXN0b21fZW50cmllcykgPyBkYXRhLmN1c3RvbV9lbnRyaWVzIDogW10sCiAgICAgICAg
ICAgIGFsbF9ncm91cHM6IEFycmF5LmlzQXJyYXkoZGF0YS5hbGxfZ3JvdXBzKSAmJiBkYXRhLmFs
bF9ncm91cHMubGVuZ3RoCiAgICAgICAgICAgICAgPyBkYXRhLmFsbF9ncm91cHMKICAgICAgICAg
ICAgICA6IFsnY25fcGFwZXJzJywgJ2VuX3BhcGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3Rv
bSddCiAgICAgICAgICB9OwogICAgICAgICAgc3RhdGUuZHJMb2FkZWQgPSB0cnVlOwogICAgICAg
ICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAg
IHJ1bGVzTmF2LmlubmVySFRNTCA9IGA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6
MTJweDtjb2xvcjp2YXIoLS1kYW5nZXIpIj7liqDovb3lpLHotKXvvJoke2VzY2FwZUh0bWwoZXJy
Lm1lc3NhZ2UpfTwvZGl2PmA7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmRy
TG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24g
c2F2ZURpcmVjdFJ1bGVzKG5leHRQYXlsb2FkLCBzdWNjZXNzTXNnKSB7CiAgICAgICAgaWYgKHN0
YXRlLmRyU2F2aW5nKSByZXR1cm4gZmFsc2U7CiAgICAgICAgc3RhdGUuZHJTYXZpbmcgPSB0cnVl
OwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2Rp
cmVjdC1ydWxlcycsIHsKICAgICAgICAgICAgbWV0aG9kOiAnUFVUJywKICAgICAgICAgICAgYm9k
eTogSlNPTi5zdHJpbmdpZnkoewogICAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBuZXh0UGF5
bG9hZC5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBuZXh0
UGF5bG9hZC5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBu
ZXh0UGF5bG9hZC5jdXN0b21fZW50cmllcwogICAgICAgICAgICB9KQogICAgICAgICAgfSk7CiAg
ICAgICAgICBzdGF0ZS5kckRhdGEgPSB7CiAgICAgICAgICAgIHByZXNldHM6IGRhdGEucHJlc2V0
cyB8fCBzdGF0ZS5kckRhdGEucHJlc2V0cywKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFy
cmF5LmlzQXJyYXkoZGF0YS5lbmFibGVkX2dyb3VwcykgPyBkYXRhLmVuYWJsZWRfZ3JvdXBzIDog
bmV4dFBheWxvYWQuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6
IEFycmF5LmlzQXJyYXkoZGF0YS5kaXNhYmxlZF9kb21haW5zKSA/IGRhdGEuZGlzYWJsZWRfZG9t
YWlucyA6IG5leHRQYXlsb2FkLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBBcnJheS5pc0FycmF5KGRhdGEuY3VzdG9tX2VudHJpZXMpID8gZGF0YS5jdXN0b21f
ZW50cmllcyA6IG5leHRQYXlsb2FkLmN1c3RvbV9lbnRyaWVzLAogICAgICAgICAgICBhbGxfZ3Jv
dXBzOiBBcnJheS5pc0FycmF5KGRhdGEuYWxsX2dyb3VwcykgJiYgZGF0YS5hbGxfZ3JvdXBzLmxl
bmd0aCA/IGRhdGEuYWxsX2dyb3VwcyA6IHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzCiAgICAgICAg
ICB9OwogICAgICAgICAgc3RhdGUuZHJMb2FkZWQgPSB0cnVlOwogICAgICAgICAgcmVuZGVyRGly
ZWN0UnVsZXMoKTsKICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsK
ICAgICAgICAgIHJldHVybiB0cnVlOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAg
dG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAgcmV0dXJuIGZhbHNlOwogICAgICAg
IH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5kclNhdmluZyA9IGZhbHNlOwogICAgICAgIH0K
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyRGlyZWN0UnVsZXMoKSB7CiAgICAgICAgY29u
c3QgZ3JvdXBJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgIGNvbnN0IGVuYWJsZWRTZXQgPSBu
ZXcgU2V0KHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8fCBbXSk7CiAgICAgICAgY29uc3Qg
ZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtd
KTsKICAgICAgICBjb25zdCBjdXN0b21FbnRyaWVzID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRy
aWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGFjdGl2ZUNhdCA9IHN0YXRlLmRyQWN0aXZlQ2F0OwoK
ICAgICAgICBjb25zdCBjb25maWd1cmVkVXNlcnMgPSBzdGF0ZS51c2Vycy5maWx0ZXIodSA9PiBB
cnJheS5pc0FycmF5KHUuZGlyZWN0X3J1bGVfZ3JvdXBzKSAmJiB1LmRpcmVjdF9ydWxlX2dyb3Vw
cy5sZW5ndGggPiAwKS5sZW5ndGg7CgogICAgICAgIHJ1bGVzTmF2LmlubmVySFRNTCA9IGdyb3Vw
SWRzLm1hcChnaWQgPT4gewogICAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lk
KTsKICAgICAgICAgIGNvbnN0IGlzR3JvdXBPbiA9IGVuYWJsZWRTZXQuaGFzKGdpZCk7CiAgICAg
ICAgICBjb25zdCBjdXN0b21Jbkdyb3VwID0gY3VzdG9tRW50cmllcy5maWx0ZXIoZSA9PiBlLmdy
b3VwID09PSBnaWQpOwogICAgICAgICAgY29uc3QgdG90YWxDb3VudCA9IGluZm8uZG9tYWlucy5s
ZW5ndGggKyBjdXN0b21Jbkdyb3VwLmxlbmd0aDsKICAgICAgICAgIGNvbnN0IG9uQ291bnQgPSBp
bmZvLmRvbWFpbnMuZmlsdGVyKGQgPT4gIWRpc2FibGVkU2V0LmhhcyhkLmRvbWFpbikpLmxlbmd0
aAogICAgICAgICAgICArIGN1c3RvbUluR3JvdXAuZmlsdGVyKGUgPT4gZS5lbmFibGVkICE9PSBm
YWxzZSkubGVuZ3RoOwogICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJydWxlLWNhdCR7YWN0
aXZlQ2F0ID09PSBnaWQgPyAnIGFjdGl2ZScgOiAnJ30iIGRhdGEtZHItY2F0PSIke2VzY2FwZUh0
bWwoZ2lkKX0iPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAg
ICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQtdGl0bGUiPiR7ZXNjYXBlSHRtbChpbmZvLnRpdGxl
KX08L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC1zdWIiPiR7aXNHcm91
cE9uID8gYOW3suWQr+eUqCAke29uQ291bnR9LyR7dG90YWxDb3VudH0g5Liq572R56uZYCA6ICfm
lbTnu4Tlt7LlhbPpl60nfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0ic3dpdGNoJHtpc0dyb3VwT24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9u
IiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc0dyb3VwT259IiBkYXRhLWRyLXRvZ2ds
ZS1ncm91cD0iJHtlc2NhcGVIdG1sKGdpZCl9IiBhcmlhLWxhYmVsPSLliIfmjaIgJHtlc2NhcGVI
dG1sKGluZm8udGl0bGUpfSDlhajlsYDlvIDlhbMiPjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+
YDsKICAgICAgICB9KS5qb2luKCcnKSArIGAKICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRp
dmlkZXIiPjwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9
PT0gJ3VzZXJzJyA/ICcgYWN0aXZlJyA6ICcnfSIgZGF0YS1kci1jYXQ9InVzZXJzIj4KICAgICAg
ICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InJ1bGUtY2F0LXRpdGxlIj7nlJ/mlYjnlKjmiLc8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJydWxlLWNhdC1zdWIiPuW3sumFjee9riAke2NvbmZpZ3VyZWRVc2Vyc30vJHtzdGF0ZS51
c2Vycy5sZW5ndGh9IOS6ujwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNw
YW4gY2xhc3M9ImJhZGdlJHtjb25maWd1cmVkVXNlcnMgPyAnIGdvb2QnIDogJyd9Ij4ke2NvbmZp
Z3VyZWRVc2Vyc33kuro8L3NwYW4+CiAgICAgICAgICA8L2Rpdj5gOwoKICAgICAgICBpZiAoYWN0
aXZlQ2F0ID09PSAndXNlcnMnKSB7CiAgICAgICAgICBjb25zdCB1c2VyUm93cyA9IHN0YXRlLnVz
ZXJzLm1hcCh1ID0+IHsKICAgICAgICAgICAgY29uc3QgdUdyb3VwcyA9IEFycmF5LmlzQXJyYXko
dS5kaXJlY3RfcnVsZV9ncm91cHMpID8gdS5kaXJlY3RfcnVsZV9ncm91cHMgOiBbXTsKICAgICAg
ICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgICBj
b25zdCBhbGxPbiA9IGdyb3VwSWRzLmV2ZXJ5KGdpZCA9PiB1R3JvdXBzLmluY2x1ZGVzKGdpZCkp
OwogICAgICAgICAgICBjb25zdCBwaWxscyA9IGdyb3VwSWRzLm1hcChnaWQgPT4gewogICAgICAg
ICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICAgICAgY29u
c3QgY2hlY2tlZCA9IHVHcm91cHMuaW5jbHVkZXMoZ2lkKTsKICAgICAgICAgICAgICBjb25zdCBn
T2ZmID0gIWVuYWJsZWRTZXQuaGFzKGdpZCk7CiAgICAgICAgICAgICAgcmV0dXJuIGA8YnV0dG9u
IGNsYXNzPSJncnAtcGlsbCR7Y2hlY2tlZCA/ICcgb24nIDogJyd9JHtnT2ZmID8gJyBnbG9iYWwt
b2ZmJyA6ICcnfSIgdHlwZT0iYnV0dG9uIgogICAgICAgICAgICAgICAgdGl0bGU9IiR7Z09mZiA/
ICfor6XliIbnu4TlnKjlt6bkvqflhajlsYDlt7LlhbPpl63vvIjlj5bkuqTpm4bmmoLkuI3nlJ/m
lYjvvIknIDogJ+eCueWHu+WIh+aNouivpeeUqOaIt+aYr+WQpuWQr+eUqOatpOWIhue7hCd9Igog
ICAgICAgICAgICAgICAgZGF0YS1kci11c2VyLXBpbGw9IiR7dW5hbWV9IiBkYXRhLWRyLWdpZD0i
JHtlc2NhcGVIdG1sKGdpZCl9Ij4ke2NoZWNrZWQgPyAn4pyTICcgOiAnJ30ke2VzY2FwZUh0bWwo
aW5mby50aXRsZSl9JHtnT2ZmID8gJ++8iOWFqOWxgOWFs++8iScgOiAnJ308L2J1dHRvbj5gOwog
ICAgICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJz
aXRlLWl0ZW0iIHN0eWxlPSJmbGV4LWRpcmVjdGlvbjpjb2x1bW47YWxpZ24taXRlbXM6c3RyZXRj
aDtnYXA6NnB4Ij4KICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24t
aXRlbXM6Y2VudGVyO2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2dhcDoxMHB4Ij4KICAg
ICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7
Z2FwOjEwcHg7bWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0
YXIke3UuaXNfYWRtaW4gPyAnIGFkbScgOiAnJ30iIHN0eWxlPSJ3aWR0aDozMHB4O2hlaWdodDoz
MHB4O2ZvbnQtc2l6ZToxMnB4O2JvcmRlci1yYWRpdXM6OHB4Ij4ke2VzY2FwZUh0bWwoKHUudXNl
cm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKX08L2Rpdj4KICAgICAgICAg
ICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InNpdGUtbmFtZSI+JHt1bmFtZX0ke3Uubm90ZSA/IGAgPHNwYW4gY2xhc3M9InYt
c3ViIiBzdHlsZT0iZm9udC13ZWlnaHQ6NDAwIj7CtyAke2VzY2FwZUh0bWwodS5ub3RlKX08L3Nw
YW4+YCA6ICcnfTwvZGl2PgogICAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBz
dHlsZT0iZm9udC1zaXplOjExcHgiPiR7dS5zdWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAn5bi46KeE
5YiG5rWBJyA6ICfmoKHlm63lhY3mtYEnfSDCtyDlt7LpgIkgJHt1R3JvdXBzLmxlbmd0aH0vJHtn
cm91cElkcy5sZW5ndGh9IOe7hDwvZGl2PgogICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0
eXBlPSJidXR0b24iIGRhdGEtZHItdXNlci1hbGw9IiR7dW5hbWV9Ij4ke2FsbE9uID8gJ+a4heep
uicgOiAn5YWo6YCJJ308L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJncnAtcGlsbHMiPiR7cGlsbHN9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2
PmA7CiAgICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgICBydWxlc0RldGFpbC5pbm5lckhU
TUwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFpbC1oZWFkIj4KICAgICAg
ICAgICAgICA8ZGl2PgogICAgICAgICAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE2
cHgiPueUn+aViOeUqOaIt+S4juWIhue7hOmFjee9rjwvc3Ryb25nPgogICAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0idi1zdWIiPuaMieeUqOaIt+WLvumAieimgeWQr+eUqOeahOebtOi/nuWIhue7
hO+8m+S4juW3puS+p+WIhue7hOeahOWFqOWxgOW8gOWFs+WPluS6pOmbhueUn+aViDwvZGl2Pgog
ICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Zmxl
eDtnYXA6OHB4Ij4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBkYXRhLWRyLWJ1bGstdXNlcnM9ImFsbCI+5YWo5ZGY5YWo6YCJPC9idXR0b24+CiAg
ICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1k
ci1idWxrLXVzZXJzPSJub25lIj7lhajlkZjmuIXnqbo8L2J1dHRvbj4KICAgICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
Z3JpZDtnYXA6MTBweCI+JHt1c2VyUm93cyB8fCAnPGRpdiBjbGFzcz0idi1zdWIiPuaaguaXoOeU
qOaItzwvZGl2Pid9PC9kaXY+YDsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CgogICAgICAg
IGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgaXNH
cm91cE9uID0gZW5hYmxlZFNldC5oYXMoYWN0aXZlQ2F0KTsKICAgICAgICBjb25zdCBjdXN0b21J
bkdyb3VwID0gY3VzdG9tRW50cmllcwogICAgICAgICAgLm1hcCgoZW50cnksIGlkeCkgPT4gKHsg
ZW50cnksIGlkeCB9KSkKICAgICAgICAgIC5maWx0ZXIoaXRlbSA9PiBpdGVtLmVudHJ5Lmdyb3Vw
ID09PSBhY3RpdmVDYXQpOwoKICAgICAgICBjb25zdCBjdXN0b21DYXJkcyA9IGN1c3RvbUluR3Jv
dXAubWFwKCh7IGVudHJ5LCBpZHggfSkgPT4gewogICAgICAgICAgY29uc3QgaXNPbiA9IGVudHJ5
LmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0
ZW0keyFpc0dyb3VwT24gfHwgIWlzT24gPyAnIG9mZicgOiAnJ30iPgogICAgICAgICAgICA8ZGl2
IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1uYW1l
Ij4ke2VzY2FwZUh0bWwoZW50cnkubGFiZWwgfHwgZW50cnkuZG9tYWluKX0gPHNwYW4gY2xhc3M9
ImJhZGdlIGFjY2VudCIgc3R5bGU9ImZvbnQtc2l6ZToxMHB4O3BhZGRpbmc6MXB4IDZweDttYXJn
aW4tbGVmdDo0cHgiPuaWsOWinjwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJzaXRlLWRvbWFpbiI+RE9NQUlOLVNVRkZJWCwke2VzY2FwZUh0bWwoZW50cnkuZG9tYWluKX08
L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjZweDtmbGV4OjAgMCBhdXRvIj4KICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0
dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09ufSIgZGF0YS1kci10b2dnbGUt
Y3VzdG9tPSIke2lkeH0iIGFyaWEtbGFiZWw9IuW8gOWFsyAke2VzY2FwZUh0bWwoZW50cnkuZG9t
YWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBkYW5n
ZXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1kZWwtY3VzdG9tPSIke2lkeH0iPuWIoDwvYnV0dG9u
PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9pbign
Jyk7CgogICAgICAgIGNvbnN0IHByZXNldENhcmRzID0gaW5mby5kb21haW5zLm1hcChpdGVtID0+
IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSAhZGlzYWJsZWRTZXQuaGFzKGl0ZW0uZG9tYWluKTsK
ICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8ICFp
c09uID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAi
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHtlc2NhcGVIdG1sKGl0ZW0u
bGFiZWwgfHwgaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNp
dGUtZG9tYWluIj5ET01BSU4tU1VGRklYLCR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9PC9kaXY+
CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lz
T24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tl
ZD0iJHtpc09ufSIgZGF0YS1kci10b2dnbGUtcHJlc2V0PSIke2VzY2FwZUh0bWwoaXRlbS5kb21h
aW4pfSIgYXJpYS1sYWJlbD0i5byA5YWzICR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9Ij48L2J1
dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIHJ1
bGVzRGV0YWlsLmlubmVySFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFp
bC1oZWFkIj4KICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8c3Ryb25nIHN0eWxlPSJm
b250LXNpemU6MTZweCI+JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfTwvc3Ryb25nPgogICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj4ke2VzY2FwZUh0bWwoaW5mby5kZXNjKX0gwrcg5Y+v
5Y2V54us5byA5YWz5Lu75oSP572R56uZ77yM5oiW55u05o6l5ZCR5pys57uE5paw5aKe572R56uZ
PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2Uk
e2lzR3JvdXBPbiA/ICcgZ29vZCcgOiAnJ30iPiR7aXNHcm91cE9uID8gJ+acrOe7hOeUn+aViOS4
rScgOiAn5pys57uE5bey5YWz6ZetJ308L3NwYW4+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
IDxkaXYgY2xhc3M9ImFkZC1iYXIiPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBp
ZD0iZHItbmV3LWRvbWFpbiIgcGxhY2Vob2xkZXI9IueymOi0tOe9keWdgOaIluWfn+WQjea3u+WK
oOWIsOOAjCR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX3jgI3vvIzlpoIgaHR0cHM6Ly9saWIubmV1
LmVkdS5jbi9wYXRoIiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICAgIDxpbnB1dCBjbGFz
cz0iaW5wdXQiIGlkPSJkci1uZXctbGFiZWwiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLl
pIfms6jlkI3vvIjlj6/pgInvvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWFkZC1idG4iPu+8
iyDmt7vliqDliLDmraTliIbnu4Q8L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
PGRpdiBjbGFzcz0iYWRkLXByZXZpZXciIGlkPSJkci1hZGQtcHJldmlldyI+6Ieq5Yqo5o+Q5Y+W
5qC55Z+f5ZCN77yI5aaCIGxpYi5uZXUuZWR1LmNuIOKGkiBuZXUuZWR1LmNu77yMZWR1LmNuIOS/
neaMgeS4jeWPmO+8iTwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1saXN0Ij4ke2N1
c3RvbUNhcmRzfSR7cHJlc2V0Q2FyZHMgfHwgKCFjdXN0b21DYXJkcyA/ICc8ZGl2IGNsYXNzPSJ2
LXN1YiIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5pqC5peg572R56uZ77yM5Zyo5LiK5pa5
6L6T5YWl572R5Z2A5oiW5Z+f5ZCN5Y2z5Y+v5re75YqgPC9kaXY+JyA6ICcnKX08L2Rpdj5gOwog
ICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBhZGREaXJlY3RSdWxlRnJvbUJhcigpIHsKICAg
ICAgICBjb25zdCBkb21haW5JbnB1dCA9ICQoJyNkci1uZXctZG9tYWluJyk7CiAgICAgICAgY29u
c3QgbGFiZWxJbnB1dCA9ICQoJyNkci1uZXctbGFiZWwnKTsKICAgICAgICBpZiAoIWRvbWFpbklu
cHV0KSByZXR1cm47CiAgICAgICAgY29uc3QgZG9tYWluID0gbm9ybWFsaXplUm9vdERvbWFpbihk
b21haW5JbnB1dC52YWx1ZSk7CiAgICAgICAgaWYgKCFkb21haW4pIHsKICAgICAgICAgIHRvYXN0
KCfor7fovpPlhaXmnInmlYjnmoTln5/lkI3miJbnvZHlnYAnLCB0cnVlKTsKICAgICAgICAgIGRv
bWFpbklucHV0LmZvY3VzKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNv
bnN0IGdpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVz
ZXRJbmZvKGdpZCk7CiAgICAgICAgaWYgKGluZm8uZG9tYWlucy5zb21lKGQgPT4gZC5kb21haW4g
PT09IGRvbWFpbikpIHsKICAgICAgICAgIHRvYXN0KGAke2RvbWFpbn0g5bey5Zyo5pys57uE5YaF
572u5ZCN5Y2V5LitYCwgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGlmICgoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5zb21lKGUgPT4gZS5ncm91
cCA9PT0gZ2lkICYmIGUuZG9tYWluID09PSBkb21haW4pKSB7CiAgICAgICAgICB0b2FzdChgJHtk
b21haW59IOW3suWtmOWcqOS6juacrOe7hGAsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBjb25zdCBsYWJlbCA9IChsYWJlbElucHV0ID8gbGFiZWxJbnB1dC52YWx1
ZS50cmltKCkgOiAnJykgfHwgZG9tYWluOwogICAgICAgIGNvbnN0IG5leHRFbnRyaWVzID0gW3sg
Z3JvdXA6IGdpZCwgZG9tYWluLCBsYWJlbCwgZW5hYmxlZDogdHJ1ZSB9LCAuLi4oc3RhdGUuZHJE
YXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKV07CiAgICAgICAgY29uc3Qgb2sgPSBhd2FpdCBzYXZl
RGlyZWN0UnVsZXMoewogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFi
bGVkX2dyb3VwcywKICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNh
YmxlZF9kb21haW5zLAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHRFbnRyaWVzCiAgICAg
ICAgfSwgYOW3sua3u+WKoCBET01BSU4tU1VGRklYLCR7ZG9tYWlufWApOwogICAgICAgIGlmIChv
ayAmJiAkKCcjZHItbmV3LWRvbWFpbicpKSB7CiAgICAgICAgICAkKCcjZHItbmV3LWRvbWFpbicp
LnZhbHVlID0gJyc7CiAgICAgICAgICBpZiAoJCgnI2RyLW5ldy1sYWJlbCcpKSAkKCcjZHItbmV3
LWxhYmVsJykudmFsdWUgPSAnJzsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0
aW9uIHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1c2VybmFtZSwgZ3JvdXBzLCBtc2cpIHsKICAgICAg
ICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJ
Q29tcG9uZW50KHVzZXJuYW1lKX0vZGlyZWN0LXJ1bGVzYCwKICAgICAgICAgICdQQVRDSCcsCiAg
ICAgICAgICB7IGdyb3VwcyB9LAogICAgICAgICAgbXNnCiAgICAgICAgKTsKICAgICAgICBpZiAo
cmVzKSByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICB9CgogICAgICBydWxlc05hdi5hZGRFdmVu
dExpc3RlbmVyKCdjbGljaycsIGFzeW5jIGUgPT4gewogICAgICAgIGNvbnN0IHN3ID0gZS50YXJn
ZXQuY2xvc2VzdCgnW2RhdGEtZHItdG9nZ2xlLWdyb3VwXScpOwogICAgICAgIGlmIChzdykgewog
ICAgICAgICAgZS5zdG9wUHJvcGFnYXRpb24oKTsKICAgICAgICAgIGNvbnN0IGdpZCA9IHN3LmRh
dGFzZXQuZHJUb2dnbGVHcm91cDsKICAgICAgICAgIGNvbnN0IHNldCA9IG5ldyBTZXQoc3RhdGUu
ZHJEYXRhLmVuYWJsZWRfZ3JvdXBzIHx8IFtdKTsKICAgICAgICAgIGNvbnN0IHR1cm5pbmdPbiA9
ICFzZXQuaGFzKGdpZCk7CiAgICAgICAgICBpZiAodHVybmluZ09uKSBzZXQuYWRkKGdpZCk7IGVs
c2Ugc2V0LmRlbGV0ZShnaWQpOwogICAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8o
Z2lkKTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJs
ZWRfZ3JvdXBzOiBBcnJheS5mcm9tKHNldCksCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6
IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmll
czogc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzCiAgICAgICAgICB9LCBg5beyJHt0dXJuaW5n
T24gPyAn5byA5ZCvJyA6ICflhbPpl60nfeOAjCR7aW5mby50aXRsZX3jgI1gKTsKICAgICAgICAg
IHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgY2F0ID0gZS50YXJnZXQuY2xvc2VzdCgn
W2RhdGEtZHItY2F0XScpOwogICAgICAgIGlmIChjYXQpIHsKICAgICAgICAgIHN0YXRlLmRyQWN0
aXZlQ2F0ID0gY2F0LmRhdGFzZXQuZHJDYXQ7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygp
OwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBydWxlc0RldGFpbC5hZGRFdmVudExpc3RlbmVy
KCdpbnB1dCcsIGUgPT4gewogICAgICAgIGlmIChlLnRhcmdldC5pZCAhPT0gJ2RyLW5ldy1kb21h
aW4nKSByZXR1cm47CiAgICAgICAgY29uc3QgcHJldmlldyA9ICQoJyNkci1hZGQtcHJldmlldycp
OwogICAgICAgIGlmICghcHJldmlldykgcmV0dXJuOwogICAgICAgIGNvbnN0IHJhdyA9IGUudGFy
Z2V0LnZhbHVlLnRyaW0oKTsKICAgICAgICBpZiAoIXJhdykgewogICAgICAgICAgcHJldmlldy5j
bGFzc05hbWUgPSAnYWRkLXByZXZpZXcnOwogICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9
ICfoh6rliqjmj5Dlj5bmoLnln5/lkI3vvIjlpoIgbGliLm5ldS5lZHUuY24g4oaSIG5ldS5lZHUu
Y27vvIxlZHUuY24g5L+d5oyB5LiN5Y+Y77yJJzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9
CiAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXplUm9vdERvbWFpbihyYXcpOwogICAgICAgIGlm
IChkb20pIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3IG9rJzsK
ICAgICAgICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSBg5bCG5re75Yqg77yaRE9NQUlOLVNVRkZJ
WCwke2RvbX1gOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBwcmV2aWV3LmNsYXNzTmFtZSA9
ICdhZGQtcHJldmlldyBlcnInOwogICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9ICfor7fo
vpPlhaXmnInmlYjln5/lkI3miJbnvZHlnYDvvIjkuI3mlK/mjIHnuq8gSVAg5oiW6Z2e5rOV5a2X
56ym77yJJzsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRM
aXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewogICAgICAgIGlmIChlLmtleSA9PT0gJ0VudGVyJyAm
JiAoZS50YXJnZXQuaWQgPT09ICdkci1uZXctZG9tYWluJyB8fCBlLnRhcmdldC5pZCA9PT0gJ2Ry
LW5ldy1sYWJlbCcpKSB7CiAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICBh
ZGREaXJlY3RSdWxlRnJvbUJhcigpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBydWxlc0Rl
dGFpbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jIGUgPT4gewogICAgICAgIGNvbnN0
IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbicpOwogICAgICAgIGlmICghYnRuKSByZXR1
cm47CiAgICAgICAgaWYgKGJ0bi5pZCA9PT0gJ2RyLWFkZC1idG4nKSB7CiAgICAgICAgICBhd2Fp
dCBhZGREaXJlY3RSdWxlRnJvbUJhcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBpZiAoYnRuLmRhdGFzZXQuZHJUb2dnbGVQcmVzZXQpIHsKICAgICAgICAgIGNvbnN0IGRv
bSA9IGJ0bi5kYXRhc2V0LmRyVG9nZ2xlUHJlc2V0OwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3
IFNldChzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgICBjb25z
dCB0dXJuaW5nT24gPSBzZXQuaGFzKGRvbSk7CiAgICAgICAgICBpZiAodHVybmluZ09uKSBzZXQu
ZGVsZXRlKGRvbSk7IGVsc2Ugc2V0LmFkZChkb20pOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVj
dFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVk
X2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXkuZnJvbShzZXQpLAog
ICAgICAgICAgICBjdXN0b21fZW50cmllczogc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzCiAg
ICAgICAgICB9LCBgJHtkb219IOW3siR7dHVybmluZ09uID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31g
KTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRy
VG9nZ2xlQ3VzdG9tICE9PSB1bmRlZmluZWQpIHsKICAgICAgICAgIGNvbnN0IGlkeCA9IE51bWJl
cihidG4uZGF0YXNldC5kclRvZ2dsZUN1c3RvbSk7CiAgICAgICAgICBjb25zdCBuZXh0ID0gKHN0
YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkubWFwKChpdGVtLCBpKSA9PiAoCiAgICAg
ICAgICAgIGkgPT09IGlkeCA/IHsgLi4uaXRlbSwgZW5hYmxlZDogaXRlbS5lbmFibGVkID09PSBm
YWxzZSB9IDogaXRlbQogICAgICAgICAgKSk7CiAgICAgICAgICBjb25zdCB0YXJnZXQgPSBuZXh0
W2lkeF07CiAgICAgICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFi
bGVkX2dyb3Vwczogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNh
YmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAg
Y3VzdG9tX2VudHJpZXM6IG5leHQKICAgICAgICAgIH0sIHRhcmdldCA/IGAke3RhcmdldC5kb21h
aW59IOW3siR7dGFyZ2V0LmVuYWJsZWQgPyAn5ZCv55SoJyA6ICflgZznlKgnfWAgOiAn5bey5pu0
5pawJyk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNl
dC5kckRlbEN1c3RvbSAhPT0gdW5kZWZpbmVkKSB7CiAgICAgICAgICBjb25zdCBpZHggPSBOdW1i
ZXIoYnRuLmRhdGFzZXQuZHJEZWxDdXN0b20pOwogICAgICAgICAgY29uc3QgcmVtb3ZlZCA9IChz
dGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pW2lkeF07CiAgICAgICAgICBjb25zdCBu
ZXh0ID0gKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkuZmlsdGVyKChfLCBpKSA9
PiBpICE9PSBpZHgpOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAg
ICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAg
ICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAg
ICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAgICAgICAgICB9LCByZW1vdmVkID8gYOW3suWI
oOmZpCAke3JlbW92ZWQuZG9tYWlufWAgOiAn5bey5Yig6ZmkJyk7CiAgICAgICAgICByZXR1cm47
CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclVzZXJQaWxsKSB7CiAgICAgICAg
ICBjb25zdCB1bmFtZSA9IGJ0bi5kYXRhc2V0LmRyVXNlclBpbGw7CiAgICAgICAgICBjb25zdCBn
aWQgPSBidG4uZGF0YXNldC5kckdpZDsKICAgICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vy
cy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdW5hbWUpOwogICAgICAgICAgaWYgKCF1c2VyKSBy
ZXR1cm47CiAgICAgICAgICBjb25zdCBzZXQgPSBuZXcgU2V0KEFycmF5LmlzQXJyYXkodXNlci5k
aXJlY3RfcnVsZV9ncm91cHMpID8gdXNlci5kaXJlY3RfcnVsZV9ncm91cHMgOiBbXSk7CiAgICAg
ICAgICBpZiAoc2V0LmhhcyhnaWQpKSBzZXQuZGVsZXRlKGdpZCk7IGVsc2Ugc2V0LmFkZChnaWQp
OwogICAgICAgICAgYXdhaXQgcGF0Y2hVc2VyRGlyZWN0R3JvdXBzKHVuYW1lLCBBcnJheS5mcm9t
KHNldCksIGDlt7Lmm7TmlrAgJHt1bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclVzZXJBbGwpIHsKICAg
ICAgICAgIGNvbnN0IHVuYW1lID0gYnRuLmRhdGFzZXQuZHJVc2VyQWxsOwogICAgICAgICAgY29u
c3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSB1bmFtZSk7CiAg
ICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICAgIGNvbnN0IGFsbElkcyA9IGdldEdy
b3VwSWRzKCk7CiAgICAgICAgICBjb25zdCBjdXIgPSBBcnJheS5pc0FycmF5KHVzZXIuZGlyZWN0
X3J1bGVfZ3JvdXBzKSA/IHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzIDogW107CiAgICAgICAgICBj
b25zdCBuZXh0ID0gYWxsSWRzLmV2ZXJ5KGlkID0+IGN1ci5pbmNsdWRlcyhpZCkpID8gW10gOiBb
Li4uYWxsSWRzXTsKICAgICAgICAgIGF3YWl0IHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1bmFtZSwg
bmV4dCwgYOW3siR7bmV4dC5sZW5ndGggPyAn5YWo6YCJJyA6ICfmuIXnqbonfSAke3VuYW1lfSDn
moTnm7Tov57liIbnu4RgKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYg
KGJ0bi5kYXRhc2V0LmRyQnVsa1VzZXJzKSB7CiAgICAgICAgICBjb25zdCBzZWxlY3RBbGwgPSBi
dG4uZGF0YXNldC5kckJ1bGtVc2VycyA9PT0gJ2FsbCc7CiAgICAgICAgICBjb25zdCB0YXJnZXRH
cm91cHMgPSBzZWxlY3RBbGwgPyBbLi4uZ2V0R3JvdXBJZHMoKV0gOiBbXTsKICAgICAgICAgIGlm
IChzdGF0ZS5idXN5KSByZXR1cm47CiAgICAgICAgICBzdGF0ZS5idXN5ID0gdHJ1ZTsKICAgICAg
ICAgIHRyeSB7CiAgICAgICAgICAgIGZvciAoY29uc3QgdSBvZiBzdGF0ZS51c2VycykgewogICAg
ICAgICAgICAgIGF3YWl0IHJlcXVlc3QoYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1LnVz
ZXJuYW1lKX0vZGlyZWN0LXJ1bGVzYCwgewogICAgICAgICAgICAgICAgbWV0aG9kOiAnUEFUQ0gn
LAogICAgICAgICAgICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoeyBncm91cHM6IHRhcmdldEdy
b3VwcyB9KQogICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9CiAgICAgICAgICAgIHRvYXN0
KHNlbGVjdEFsbCA/ICflt7LkuLrlhajpg6jnlKjmiLflhajpgInnm7Tov57liIbnu4QnIDogJ+W3
suS4uuWFqOmDqOeUqOaIt+a4heepuuebtOi/nuWIhue7hCcpOwogICAgICAgICAgICBhd2FpdCBs
b2FkKHRydWUpOwogICAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgICAgfSBj
YXRjaCAoZXJyKSB7CiAgICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAg
ICAgIH0gZmluYWxseSB7CiAgICAgICAgICAgIHN0YXRlLmJ1c3kgPSBmYWxzZTsKICAgICAgICAg
IH0KICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgLyogRGlyZWN0IFJ1bGVzIFVuaWZpZWQgQ3Jv
c3MtR3JvdXAgSW1wb3J0IC8gRXhwb3J0ICovCiAgICAgIGNvbnN0IEdST1VQX0FMSUFTX01BUCA9
IHsKICAgICAgICBjbl9wYXBlcnM6ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paH5bqTJzogJ2Nu
X3BhcGVycycsICfkuK3mloforrrmlocnOiAnY25fcGFwZXJzJywKICAgICAgICBlbl9wYXBlcnM6
ICdlbl9wYXBlcnMnLCAn6Iux5paH6K665paH5bqTJzogJ2VuX3BhcGVycycsICfoi7Hmloforrrm
locnOiAnZW5fcGFwZXJzJywKICAgICAgICBjYW1wdXNfY29tbW9uOiAnY2FtcHVzX2NvbW1vbics
ICfmlZnogrLnvZEgZWR1LmNuJzogJ2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RZWR1LmNuJzog
J2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RJzogJ2NhbXB1c19jb21tb24nLCAn5qCh5Zut572R
JzogJ2NhbXB1c19jb21tb24nLAogICAgICAgIGN1c3RvbTogJ2N1c3RvbScsICfoh6rlrprkuYnn
m7Tov57nvZHnq5knOiAnY3VzdG9tJywgJ+iHquWumuS5ieebtOi/nic6ICdjdXN0b20nLCAn6Ieq
5a6a5LmJJzogJ2N1c3RvbScKICAgICAgfTsKCiAgICAgIGZ1bmN0aW9uIHJlc29sdmVHcm91cElk
KHJhdykgewogICAgICAgIGNvbnN0IGtleSA9IFN0cmluZyhyYXcgfHwgJycpLnRyaW0oKS50b0xv
d2VyQ2FzZSgpOwogICAgICAgIHJldHVybiBHUk9VUF9BTElBU19NQVBba2V5XSB8fCAnJzsKICAg
ICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VFbmFibGVkRmxhZyh2YWwsIGZhbGxiYWNrID0gdHJ1
ZSkgewogICAgICAgIGlmICh2YWwgPT09IHVuZGVmaW5lZCB8fCB2YWwgPT09IG51bGwgfHwgdmFs
ID09PSAnJykgcmV0dXJuIGZhbGxiYWNrOwogICAgICAgIGlmICh0eXBlb2YgdmFsID09PSAnYm9v
bGVhbicpIHJldHVybiB2YWw7CiAgICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwpLnRyaW0oKS50
b0xvd2VyQ2FzZSgpOwogICAgICAgIGlmIChbJzAnLCAnZmFsc2UnLCAnbm8nLCAnb2ZmJywgJ24n
LCAn5YGc55SoJywgJ+WFs+mXrScsICflhbMnXS5pbmNsdWRlcyhzKSkgcmV0dXJuIGZhbHNlOwog
ICAgICAgIGlmIChbJzEnLCAndHJ1ZScsICd5ZXMnLCAnb24nLCAneScsICflkK/nlKgnLCAn5byA
5ZCvJywgJ+W8gCddLmluY2x1ZGVzKHMpKSByZXR1cm4gdHJ1ZTsKICAgICAgICByZXR1cm4gZmFs
bGJhY2s7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNzdkVzY2FwZSh2YWwpIHsKICAgICAgICBj
b25zdCBzID0gU3RyaW5nKHZhbCA/PyAnJyk7CiAgICAgICAgcmV0dXJuIC9bIixcclxuXS8udGVz
dChzKSA/IGAiJHtzLnJlcGxhY2UoLyIvZywgJyIiJyl9ImAgOiBzOwogICAgICB9CgogICAgICBm
dW5jdGlvbiBwYXJzZUNzdkxpbmUobGluZSkgewogICAgICAgIGNvbnN0IG91dCA9IFtdOwogICAg
ICAgIGxldCBjdXIgPSAnJzsKICAgICAgICBsZXQgaW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICBm
b3IgKGxldCBpID0gMDsgaSA8IGxpbmUubGVuZ3RoOyBpKyspIHsKICAgICAgICAgIGNvbnN0IGNo
ID0gbGluZVtpXTsKICAgICAgICAgIGlmIChpblF1b3RlcykgewogICAgICAgICAgICBpZiAoY2gg
PT09ICciJyAmJiBsaW5lW2kgKyAxXSA9PT0gJyInKSB7IGN1ciArPSAnIic7IGkrKzsgfQogICAg
ICAgICAgICBlbHNlIGlmIChjaCA9PT0gJyInKSBpblF1b3RlcyA9IGZhbHNlOwogICAgICAgICAg
ICBlbHNlIGN1ciArPSBjaDsKICAgICAgICAgIH0gZWxzZSBpZiAoY2ggPT09ICciJykgewogICAg
ICAgICAgICBpblF1b3RlcyA9IHRydWU7CiAgICAgICAgICB9IGVsc2UgaWYgKGNoID09PSAnLCcp
IHsKICAgICAgICAgICAgb3V0LnB1c2goY3VyLnRyaW0oKSk7CiAgICAgICAgICAgIGN1ciA9ICcn
OwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgY3VyICs9IGNoOwogICAgICAgICAgfQog
ICAgICAgIH0KICAgICAgICBvdXQucHVzaChjdXIudHJpbSgpKTsKICAgICAgICByZXR1cm4gb3V0
OwogICAgICB9CgogICAgICBmdW5jdGlvbiBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1zKCkgewog
ICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICBjb25zdCBkaXNh
YmxlZFNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pOwog
ICAgICAgIGNvbnN0IGN1c3RvbUVudHJpZXMgPSBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMg
fHwgW107CiAgICAgICAgY29uc3QgaXRlbXMgPSBbXTsKICAgICAgICBmb3IgKGNvbnN0IGdpZCBv
ZiBncm91cElkcykgewogICAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsK
ICAgICAgICAgIGZvciAoY29uc3QgZCBvZiBpbmZvLmRvbWFpbnMpIHsKICAgICAgICAgICAgaXRl
bXMucHVzaCh7CiAgICAgICAgICAgICAgZ3JvdXA6IGdpZCwKICAgICAgICAgICAgICBncm91cFRp
dGxlOiBpbmZvLnRpdGxlLAogICAgICAgICAgICAgIGRvbWFpbjogZC5kb21haW4sCiAgICAgICAg
ICAgICAgbGFiZWw6IGQubGFiZWwgfHwgZC5kb21haW4sCiAgICAgICAgICAgICAgZW5hYmxlZDog
IWRpc2FibGVkU2V0LmhhcyhkLmRvbWFpbikKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CiAg
ICAgICAgICBmb3IgKGNvbnN0IGMgb2YgY3VzdG9tRW50cmllcykgewogICAgICAgICAgICBpZiAo
Yy5ncm91cCAhPT0gZ2lkKSBjb250aW51ZTsKICAgICAgICAgICAgaXRlbXMucHVzaCh7CiAgICAg
ICAgICAgICAgZ3JvdXA6IGdpZCwKICAgICAgICAgICAgICBncm91cFRpdGxlOiBpbmZvLnRpdGxl
LAogICAgICAgICAgICAgIGRvbWFpbjogYy5kb21haW4sCiAgICAgICAgICAgICAgbGFiZWw6IGMu
bGFiZWwgfHwgYy5kb21haW4sCiAgICAgICAgICAgICAgZW5hYmxlZDogYy5lbmFibGVkICE9PSBm
YWxzZQogICAgICAgICAgICB9KTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgcmV0dXJu
IGl0ZW1zOwogICAgICB9CgogICAgICAkKCcjZHItaW1wb3J0LWJ0bicpLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGZhbGxiYWNrR2lkID0gc3RhdGUuZHJB
Y3RpdmVDYXQgPT09ICd1c2VycycgPyAnY3VzdG9tJyA6IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAg
ICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGZhbGxiYWNrR2lkKTsKICAgICAgICAkKCcj
aW1wLXRpdGxlJykudGV4dENvbnRlbnQgPSAn5a+85YWl55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo
5YiG57uE77yJJzsKICAgICAgICAkKCcjaW1wLWRlc2MnKS50ZXh0Q29udGVudCA9IGDmlK/mjIHk
uIDmrKHlr7zlhaXlhajpg6ggNCDkuKrliIbnu4TvvIzoh6rliqjmj5Dlj5bmoLnln5/lkI3ljrvp
h43vvJvnnIHnlaXliIbnu4TliJfml7bpu5jorqTlvZLlhaXjgIwke2luZm8udGl0bGV944CN44CC
YDsKICAgICAgICAkKCcjaW1wLW92ZXJ3cml0ZScpLmNoZWNrZWQgPSBmYWxzZTsKICAgICAgICBp
bXBvcnREaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2ltcC1jc3YtdHBs
LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGxp
bmVzID0gWwogICAgICAgICAgJ2dyb3VwLGRvbWFpbixsYWJlbCxlbmFibGVkJywKICAgICAgICAg
ICfkuK3mloforrrmloflupMsaHR0cHM6Ly93d3cuY25raS5uZXQs5Lit5Zu955+l572RLDEnLAog
ICAgICAgICAgJ+iLseaWh+iuuuaWh+W6kyxodHRwczovL2llZWV4cGxvcmUuaWVlZS5vcmcvZG9j
dW1lbnQvMTIzLElFRUUgWHBsb3JlLDEnLAogICAgICAgICAgJ+aVmeiCsue9kSBlZHUuY24sZWR1
LmNuLOS4reWbveaVmeiCsuenkeeglOe9kSwxJywKICAgICAgICAgICfoh6rlrprkuYnnm7Tov57n
vZHnq5ksaHR0cHM6Ly9saWIubmV1LmVkdS5jbizkuJzljJflpKflrablm77kuabppoYsMScKICAg
ICAgICBdOwogICAgICAgIGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgbGluZXMuam9pbignXHJcbicp
ICsgJ1xyXG4nOwogICAgICAgIGNvbnN0IHVybCA9IFVSTC5jcmVhdGVPYmplY3RVUkwobmV3IEJs
b2IoW2Nzdl0sIHsgdHlwZTogJ3RleHQvY3N2O2NoYXJzZXQ9dXRmLTgnIH0pKTsKICAgICAgICBj
b25zdCBhID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnYScpOwogICAgICAgIGEuaHJlZiA9IHVy
bDsKICAgICAgICBhLmRvd25sb2FkID0gJ2RpcmVjdC1ydWxlcy10ZW1wbGF0ZS5jc3YnOwogICAg
ICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RV
UkwodXJsKSwgMTAwMCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2ltcC1waWNrLWZpbGUtYnRuJyku
YWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgaW1wb3J0RGlhbG9nLmNs
b3NlKCk7CiAgICAgICAgJCgnI2RyLWZpbGUtaW5wdXQnKS5jbGljaygpOwogICAgICB9KTsKCiAg
ICAgICQoJyNkci1maWxlLWlucHV0JykuYWRkRXZlbnRMaXN0ZW5lcignY2hhbmdlJywgZSA9PiB7
CiAgICAgICAgY29uc3QgaW5wdXQgPSBlLnRhcmdldDsKICAgICAgICBjb25zdCBmaWxlID0gaW5w
dXQuZmlsZXMgJiYgaW5wdXQuZmlsZXNbMF07CiAgICAgICAgaWYgKCFmaWxlKSByZXR1cm47CiAg
ICAgICAgY29uc3Qgb3ZlcndyaXRlID0gQm9vbGVhbigkKCcjaW1wLW92ZXJ3cml0ZScpICYmICQo
JyNpbXAtb3ZlcndyaXRlJykuY2hlY2tlZCk7CiAgICAgICAgY29uc3QgcmVhZGVyID0gbmV3IEZp
bGVSZWFkZXIoKTsKICAgICAgICByZWFkZXIub25sb2FkID0gYXN5bmMgKCkgPT4gewogICAgICAg
ICAgY29uc3QgdGV4dCA9IFN0cmluZyhyZWFkZXIucmVzdWx0IHx8ICcnKTsKICAgICAgICAgIGNv
bnN0IGZhbGxiYWNrR2lkID0gc3RhdGUuZHJBY3RpdmVDYXQgPT09ICd1c2VycycgPyAnY3VzdG9t
JyA6IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAgICAgICAgY29uc3QgZ3JvdXBJZHMgPSBnZXRHcm91
cElkcygpOwogICAgICAgICAgY29uc3QgdmFsaWRHcm91cFNldCA9IG5ldyBTZXQoZ3JvdXBJZHMp
OwoKICAgICAgICAgIGNvbnN0IHJhd1JlY29yZHMgPSBbXTsKICAgICAgICAgIGxldCBmaWxlRW5h
YmxlZEdyb3VwcyA9IG51bGw7CiAgICAgICAgICBsZXQgZmlsZURpc2FibGVkRG9tYWlucyA9IG51
bGw7CgogICAgICAgICAgY29uc3QgZm5hbWUgPSBmaWxlLm5hbWUudG9Mb3dlckNhc2UoKTsKICAg
ICAgICAgIGlmIChmbmFtZS5lbmRzV2l0aCgnLmpzb24nKSkgewogICAgICAgICAgICB0cnkgewog
ICAgICAgICAgICAgIGNvbnN0IG9iaiA9IEpTT04ucGFyc2UodGV4dCk7CiAgICAgICAgICAgICAg
aWYgKG9iaiAmJiAhQXJyYXkuaXNBcnJheShvYmopKSB7CiAgICAgICAgICAgICAgICBpZiAoQXJy
YXkuaXNBcnJheShvYmouZW5hYmxlZF9ncm91cHMpKSB7CiAgICAgICAgICAgICAgICAgIGZpbGVF
bmFibGVkR3JvdXBzID0gb2JqLmVuYWJsZWRfZ3JvdXBzLm1hcChyZXNvbHZlR3JvdXBJZCkuZmls
dGVyKGcgPT4gdmFsaWRHcm91cFNldC5oYXMoZykpOwogICAgICAgICAgICAgICAgfQogICAgICAg
ICAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkob2JqLmRpc2FibGVkX2RvbWFpbnMpKSB7CiAgICAg
ICAgICAgICAgICAgIGZpbGVEaXNhYmxlZERvbWFpbnMgPSBvYmouZGlzYWJsZWRfZG9tYWlucy5t
YXAobm9ybWFsaXplUm9vdERvbWFpbikuZmlsdGVyKEJvb2xlYW4pOwogICAgICAgICAgICAgICAg
fQogICAgICAgICAgICAgIH0KICAgICAgICAgICAgICBjb25zdCBsaXN0ID0gQXJyYXkuaXNBcnJh
eShvYmopCiAgICAgICAgICAgICAgICA/IG9iagogICAgICAgICAgICAgICAgOiAoQXJyYXkuaXNB
cnJheShvYmouaXRlbXMpID8gb2JqLml0ZW1zIDogKG9iai5jdXN0b21fZW50cmllcyB8fCBvYmou
c2l0ZXMgfHwgb2JqLmRvbWFpbnMgfHwgW10pKTsKICAgICAgICAgICAgICBsaXN0LmZvckVhY2go
aXRlbSA9PiB7CiAgICAgICAgICAgICAgICBpZiAodHlwZW9mIGl0ZW0gPT09ICdzdHJpbmcnKSB7
CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwg
ZG9tYWluOiBpdGVtLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAg
ICB9IGVsc2UgaWYgKGl0ZW0gJiYgdHlwZW9mIGl0ZW0gPT09ICdvYmplY3QnKSB7CiAgICAgICAg
ICAgICAgICAgIGNvbnN0IGcgPSByZXNvbHZlR3JvdXBJZChpdGVtLmdyb3VwKSB8fCBmYWxsYmFj
a0dpZDsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsKICAgICAgICAgICAgICAg
ICAgICBncm91cDogZywKICAgICAgICAgICAgICAgICAgICBkb21haW46IGl0ZW0uZG9tYWluLAog
ICAgICAgICAgICAgICAgICAgIGxhYmVsOiBpdGVtLmxhYmVsIHx8IGl0ZW0ubmFtZSB8fCAnJywK
ICAgICAgICAgICAgICAgICAgICBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGl0ZW0uZW5hYmxl
ZCwgdHJ1ZSkKICAgICAgICAgICAgICAgICAgfSk7CiAgICAgICAgICAgICAgICB9CiAgICAgICAg
ICAgICAgfSk7CiAgICAgICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAgICAgICB0b2FzdCgn
SlNPTiDmlofku7bop6PmnpDlpLHotKUnLCB0cnVlKTsKICAgICAgICAgICAgICBpbnB1dC52YWx1
ZSA9ICcnOwogICAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgICAgfQogICAgICAgICAgfSBl
bHNlIGlmIChmbmFtZS5lbmRzV2l0aCgnLmNzdicpKSB7CiAgICAgICAgICAgIHRleHQucmVwbGFj
ZSgvXlx1RkVGRi8sICcnKS5zcGxpdCgvXHI/XG4vKS5mb3JFYWNoKGxpbmUgPT4gewogICAgICAg
ICAgICAgIGNvbnN0IHRyaW1tZWQgPSBsaW5lLnRyaW0oKTsKICAgICAgICAgICAgICBpZiAoIXRy
aW1tZWQpIHJldHVybjsKICAgICAgICAgICAgICBjb25zdCBjb2xzID0gcGFyc2VDc3ZMaW5lKHRy
aW1tZWQpOwogICAgICAgICAgICAgIGlmICghY29scy5sZW5ndGggfHwgIWNvbHNbMF0pIHJldHVy
bjsKICAgICAgICAgICAgICBpZiAoL14oZ3JvdXB85YiG57uEfOe7hHxkb21haW585Z+f5ZCNfOe9
keermSkkL2kudGVzdChjb2xzWzBdKSAmJiAoIWNvbHNbMV0gfHwgL14oZG9tYWlufOWfn+WQjXzn
vZHnq5l8bGFiZWx85aSH5rOoKSQvaS50ZXN0KGNvbHNbMV0pKSkgewogICAgICAgICAgICAgICAg
cmV0dXJuOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgICBpZiAoY29scy5sZW5ndGggPj0g
NCkgewogICAgICAgICAgICAgICAgY29uc3QgZyA9IHJlc29sdmVHcm91cElkKGNvbHNbMF0pIHx8
IGZhbGxiYWNrR2lkOwogICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcs
IGRvbWFpbjogY29sc1sxXSwgbGFiZWw6IGNvbHNbMl0gfHwgJycsIGVuYWJsZWQ6IHBhcnNlRW5h
YmxlZEZsYWcoY29sc1szXSwgdHJ1ZSkgfSk7CiAgICAgICAgICAgICAgfSBlbHNlIGlmIChjb2xz
Lmxlbmd0aCA9PT0gMykgewogICAgICAgICAgICAgICAgY29uc3QgZzAgPSByZXNvbHZlR3JvdXBJ
ZChjb2xzWzBdKTsKICAgICAgICAgICAgICAgIGlmIChnMCkgewogICAgICAgICAgICAgICAgICBy
YXdSZWNvcmRzLnB1c2goeyBncm91cDogZzAsIGRvbWFpbjogY29sc1sxXSwgbGFiZWw6IGNvbHNb
Ml0gfHwgJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgICB9IGVsc2UgewogICAg
ICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFp
bjogY29sc1swXSwgbGFiZWw6IGNvbHNbMV0gfHwgJycsIGVuYWJsZWQ6IHBhcnNlRW5hYmxlZEZs
YWcoY29sc1syXSwgdHJ1ZSkgfSk7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgfSBl
bHNlIGlmIChjb2xzLmxlbmd0aCA9PT0gMikgewogICAgICAgICAgICAgICAgY29uc3QgZzAgPSBy
ZXNvbHZlR3JvdXBJZChjb2xzWzBdKTsKICAgICAgICAgICAgICAgIGlmIChnMCAmJiBub3JtYWxp
emVSb290RG9tYWluKGNvbHNbMV0pKSB7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVz
aCh7IGdyb3VwOiBnMCwgZG9tYWluOiBjb2xzWzFdLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUg
fSk7CiAgICAgICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRz
LnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1swXSwgbGFiZWw6IGNvbHNb
MV0gfHwgJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAg
ICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxs
YmFja0dpZCwgZG9tYWluOiBjb2xzWzBdLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAg
ICAgICAgICAgICAgfQogICAgICAgICAgICB9KTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAg
ICAgIHRleHQuc3BsaXQoL1xyP1xuLykuZm9yRWFjaChsaW5lID0+IHsKICAgICAgICAgICAgICBj
b25zdCB0cmltbWVkID0gbGluZS50cmltKCk7CiAgICAgICAgICAgICAgaWYgKCF0cmltbWVkIHx8
IHRyaW1tZWQuc3RhcnRzV2l0aCgnIycpIHx8IC9ecGF5bG9hZFxzKjovaS50ZXN0KHRyaW1tZWQp
KSByZXR1cm47CiAgICAgICAgICAgICAgY29uc3QgbSA9IC9ET01BSU4oPzotU1VGRklYKT9ccyos
XHMqKFteLFxzI10rKS9pLmV4ZWModHJpbW1lZCk7CiAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5w
dXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IG0gPyBtWzFdIDogdHJpbW1lZCwgbGFi
ZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICB9KTsKICAgICAgICAgIH0KCiAg
ICAgICAgICBpbnB1dC52YWx1ZSA9ICcnOwoKICAgICAgICAgIGNvbnN0IHByZXNldE1hcCA9IHt9
OwogICAgICAgICAgZm9yIChjb25zdCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAgICAgcHJl
c2V0TWFwW2dpZF0gPSBuZXcgU2V0KGdldFByZXNldEluZm8oZ2lkKS5kb21haW5zLm1hcChkID0+
IGQuZG9tYWluLnRvTG93ZXJDYXNlKCkpKTsKICAgICAgICAgIH0KCiAgICAgICAgICBjb25zdCBu
ZXh0RW5hYmxlZEdyb3VwcyA9IChvdmVyd3JpdGUgJiYgZmlsZUVuYWJsZWRHcm91cHMgIT09IG51
bGwpCiAgICAgICAgICAgID8gZmlsZUVuYWJsZWRHcm91cHMKICAgICAgICAgICAgOiBbLi4uKHN0
YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8fCBbXSldOwogICAgICAgICAgY29uc3QgbmV4dERp
c2FibGVkU2V0ID0gbmV3IFNldCgob3ZlcndyaXRlICYmIGZpbGVEaXNhYmxlZERvbWFpbnMgIT09
IG51bGwpCiAgICAgICAgICAgID8gZmlsZURpc2FibGVkRG9tYWlucwogICAgICAgICAgICA6IChz
dGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSkpOwoKICAgICAgICAgIGNvbnN0IGN1
c3RvbU1hcCA9IG5ldyBNYXAoKTsKICAgICAgICAgIGlmICghb3ZlcndyaXRlKSB7CiAgICAgICAg
ICAgIGZvciAoY29uc3QgYyBvZiAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKSkg
ewogICAgICAgICAgICAgIGN1c3RvbU1hcC5zZXQoYCR7Yy5ncm91cH06OiR7Yy5kb21haW59YCwg
eyAuLi5jIH0pOwogICAgICAgICAgICB9CiAgICAgICAgICB9CgogICAgICAgICAgbGV0IGFkZGVk
Q291bnQgPSAwOwogICAgICAgICAgbGV0IHVwZGF0ZWRDb3VudCA9IDA7CiAgICAgICAgICBsZXQg
c2tpcHBlZENvdW50ID0gMDsKICAgICAgICAgIGNvbnN0IHRvdWNoZWRHcm91cHMgPSBuZXcgU2V0
KCk7CgogICAgICAgICAgZm9yIChjb25zdCByZWMgb2YgcmF3UmVjb3JkcykgewogICAgICAgICAg
ICBjb25zdCBkb20gPSBub3JtYWxpemVSb290RG9tYWluKHJlYy5kb21haW4pOwogICAgICAgICAg
ICBjb25zdCBnaWQgPSB2YWxpZEdyb3VwU2V0LmhhcyhyZWMuZ3JvdXApID8gcmVjLmdyb3VwIDog
ZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgIGlmICghZG9tKSB7IHNraXBwZWRDb3VudCsrOyBjb250
aW51ZTsgfQogICAgICAgICAgICB0b3VjaGVkR3JvdXBzLmFkZChnaWQpOwogICAgICAgICAgICBp
ZiAocHJlc2V0TWFwW2dpZF0gJiYgcHJlc2V0TWFwW2dpZF0uaGFzKGRvbSkpIHsKICAgICAgICAg
ICAgICBjb25zdCB3YXNEaXNhYmxlZCA9IG5leHREaXNhYmxlZFNldC5oYXMoZG9tKTsKICAgICAg
ICAgICAgICBpZiAocmVjLmVuYWJsZWQpIG5leHREaXNhYmxlZFNldC5kZWxldGUoZG9tKTsKICAg
ICAgICAgICAgICBlbHNlIG5leHREaXNhYmxlZFNldC5hZGQoZG9tKTsKICAgICAgICAgICAgICBp
ZiAod2FzRGlzYWJsZWQgPT09IHJlYy5lbmFibGVkKSB1cGRhdGVkQ291bnQrKzsKICAgICAgICAg
ICAgICBjb250aW51ZTsKICAgICAgICAgICAgfQogICAgICAgICAgICBjb25zdCBrZXkgPSBgJHtn
aWR9Ojoke2RvbX1gOwogICAgICAgICAgICBjb25zdCBsYWJlbCA9IFN0cmluZyhyZWMubGFiZWwg
fHwgJycpLnRyaW0oKTsKICAgICAgICAgICAgaWYgKGN1c3RvbU1hcC5oYXMoa2V5KSkgewogICAg
ICAgICAgICAgIGNvbnN0IHByZXYgPSBjdXN0b21NYXAuZ2V0KGtleSk7CiAgICAgICAgICAgICAg
Y29uc3QgbmV4dExhYmVsID0gbGFiZWwgfHwgcHJldi5sYWJlbCB8fCBkb207CiAgICAgICAgICAg
ICAgY29uc3QgbmV4dEVuYWJsZWQgPSByZWMuZW5hYmxlZCAhPT0gZmFsc2U7CiAgICAgICAgICAg
ICAgaWYgKHByZXYubGFiZWwgIT09IG5leHRMYWJlbCB8fCAocHJldi5lbmFibGVkICE9PSBmYWxz
ZSkgIT09IG5leHRFbmFibGVkKSB7CiAgICAgICAgICAgICAgICBjdXN0b21NYXAuc2V0KGtleSwg
eyBncm91cDogZ2lkLCBkb21haW46IGRvbSwgbGFiZWw6IG5leHRMYWJlbCwgZW5hYmxlZDogbmV4
dEVuYWJsZWQgfSk7CiAgICAgICAgICAgICAgICB1cGRhdGVkQ291bnQrKzsKICAgICAgICAgICAg
ICB9CiAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgY3VzdG9tTWFwLnNldChrZXks
IHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBkb20sIGxhYmVsOiBsYWJlbCB8fCBkb20sIGVuYWJsZWQ6
IHJlYy5lbmFibGVkICE9PSBmYWxzZSB9KTsKICAgICAgICAgICAgICBhZGRlZENvdW50Kys7CiAg
ICAgICAgICAgIH0KICAgICAgICAgIH0KCiAgICAgICAgICBpZiAoIW92ZXJ3cml0ZSAmJiBhZGRl
ZENvdW50ID09PSAwICYmIHVwZGF0ZWRDb3VudCA9PT0gMCkgewogICAgICAgICAgICB0b2FzdChg
5pyq5Y+R546w5Y+v5paw5aKe5oiW5pu05paw55qE5pyJ5pWI6KeE5YiZJHtza2lwcGVkQ291bnQg
PyBg77yI6Lez6L+HICR7c2tpcHBlZENvdW50fSDmnaHml6DmlYjvvIlgIDogJyd9YCwgdHJ1ZSk7
CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KCiAgICAgICAgICBjb25zdCBzdW1tYXJ5
ID0gb3ZlcndyaXRlCiAgICAgICAgICAgID8gYOW3suaVtOacuui/mOWOn++8muaWsOWiniAke2Fk
ZGVkQ291bnR9IOadoeOAgeabtOaWsCAke3VwZGF0ZWRDb3VudH0g5p2h77yI5raJ5Y+KICR7dG91
Y2hlZEdyb3Vwcy5zaXplfSDkuKrliIbnu4TvvIlgCiAgICAgICAgICAgIDogYOW3suWvvOWFpe+8
muaWsOWiniAke2FkZGVkQ291bnR9IOadoeOAgeabtOaWsCAke3VwZGF0ZWRDb3VudH0g5p2h77yI
5raJ5Y+KICR7dG91Y2hlZEdyb3Vwcy5zaXplfSDkuKrliIbnu4TvvIlgOwogICAgICAgICAgYXdh
aXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IG5leHRFbmFi
bGVkR3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5mcm9tKG5leHRE
aXNhYmxlZFNldCksCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBBcnJheS5mcm9tKGN1c3Rv
bU1hcC52YWx1ZXMoKSkKICAgICAgICAgIH0sIHNraXBwZWRDb3VudCA/IGAke3N1bW1hcnl977yM
6Lez6L+HICR7c2tpcHBlZENvdW50fSDmnaHml6DmlYhgIDogc3VtbWFyeSk7CiAgICAgICAgfTsK
ICAgICAgICByZWFkZXIucmVhZEFzVGV4dChmaWxlKTsKICAgICAgfSk7CgogICAgICAkKCcjZHIt
ZXhwb3J0LWNzdi1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAg
ICBjb25zdCBpdGVtcyA9IGNvbGxlY3RBbGxEaXJlY3RSdWxlSXRlbXMoKTsKICAgICAgICBjb25z
dCByb3dzID0gWydncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZCddOwogICAgICAgIGZvciAoY29u
c3QgaXQgb2YgaXRlbXMpIHsKICAgICAgICAgIHJvd3MucHVzaChbCiAgICAgICAgICAgIGNzdkVz
Y2FwZShpdC5ncm91cFRpdGxlKSwKICAgICAgICAgICAgY3N2RXNjYXBlKGl0LmRvbWFpbiksCiAg
ICAgICAgICAgIGNzdkVzY2FwZShpdC5sYWJlbCksCiAgICAgICAgICAgIGl0LmVuYWJsZWQgPyAn
MScgOiAnMCcKICAgICAgICAgIF0uam9pbignLCcpKTsKICAgICAgICB9CiAgICAgICAgY29uc3Qg
Y3N2ID0gJ1x1RkVGRicgKyByb3dzLmpvaW4oJ1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25z
dCB1cmwgPSBVUkwuY3JlYXRlT2JqZWN0VVJMKG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0
L2NzdjtjaGFyc2V0PXV0Zi04JyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0
ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9
ICdkaXJlY3QtcnVsZXMtYWxsLmNzdic7CiAgICAgICAgYS5jbGljaygpOwogICAgICAgIHNldFRp
bWVvdXQoKCkgPT4gVVJMLnJldm9rZU9iamVjdFVSTCh1cmwpLCAxMDAwKTsKICAgICAgICB0b2Fz
dChg5bey5a+85Ye65YWo6YOoIDQg5Liq5YiG57uE5YWxICR7aXRlbXMubGVuZ3RofSDmnaHop4Tl
iJnvvIhDU1bvvIlgKTsKICAgICAgfSk7CgogICAgICAkKCcjZHItZXhwb3J0LWpzb24tYnRuJyku
YWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBj
b2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1zKCk7CiAgICAgICAgY29uc3QgcGF5bG9hZCA9IHsKICAg
ICAgICAgIHZlcnNpb246IDIsCiAgICAgICAgICBleHBvcnRlZF9hdDogbmV3IERhdGUoKS50b0lT
T1N0cmluZygpLAogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVk
X2dyb3VwcyB8fCBbXSwKICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5k
aXNhYmxlZF9kb21haW5zIHx8IFtdLAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRy
RGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSwKICAgICAgICAgIGl0ZW1zOiBpdGVtcy5tYXAoKHsg
Z3JvdXAsIGRvbWFpbiwgbGFiZWwsIGVuYWJsZWQgfSkgPT4gKHsgZ3JvdXAsIGRvbWFpbiwgbGFi
ZWwsIGVuYWJsZWQgfSkpCiAgICAgICAgfTsKICAgICAgICBjb25zdCB1cmwgPSBVUkwuY3JlYXRl
T2JqZWN0VVJMKG5ldyBCbG9iKFtKU09OLnN0cmluZ2lmeShwYXlsb2FkLCBudWxsLCAyKV0sIHsg
dHlwZTogJ2FwcGxpY2F0aW9uL2pzb24nIH0pKTsKICAgICAgICBjb25zdCBhID0gZG9jdW1lbnQu
Y3JlYXRlRWxlbWVudCgnYScpOwogICAgICAgIGEuaHJlZiA9IHVybDsKICAgICAgICBhLmRvd25s
b2FkID0gJ2RpcmVjdC1ydWxlcy1iYWNrdXAuanNvbic7CiAgICAgICAgYS5jbGljaygpOwogICAg
ICAgIHNldFRpbWVvdXQoKCkgPT4gVVJMLnJldm9rZU9iamVjdFVSTCh1cmwpLCAxMDAwKTsKICAg
ICAgICB0b2FzdChg5bey5a+85Ye65YWo6YOoIDQg5Liq5YiG57uE5YWxICR7aXRlbXMubGVuZ3Ro
fSDmnaHop4TliJnvvIhKU09O77yJYCk7CiAgICAgIH0pOwoKICAgICAgLyogSW5pdGlhbCBMb2Fk
ICYgSW5kZXBlbmRlbnQgUG9sbGluZyAoMXMgdXNlcnMsIDVzIHN5c3RlbSBoZWFsdGgsIDYwcyBo
aXN0b3J5KSAqLwogICAgICBsb2FkKHRydWUpOwogICAgICBsb2FkU3lzdGVtKCk7CiAgICAgIGxv
YWRIaXN0b3J5KCk7CiAgICAgIGxvYWREaXJlY3RSdWxlcygpOwogICAgICBzZXRJbnRlcnZhbCgo
KSA9PiB7CiAgICAgICAgY29uc3QgbW9kYWxPcGVuID0gc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVs
bCB8fCBjcmVhdGVEaWFsb2cub3BlbiB8fCByZXNldERpYWxvZy5vcGVuIHx8IHJlc2V0UmVzdWx0
RGlhbG9nLm9wZW4gfHwgZGVsZXRlRGlhbG9nLm9wZW4gfHwgaW1wb3J0RGlhbG9nLm9wZW47CiAg
ICAgICAgaWYgKCFzdGF0ZS5idXN5ICYmICFtb2RhbE9wZW4pIGxvYWQoZmFsc2UpOwogICAgICB9
LCAxMDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4geyBsb2FkU3lzdGVtKCk7IH0sIDUwMDAp
OwogICAgICBzZXRJbnRlcnZhbCgoKSA9PiB7IGxvYWRIaXN0b3J5KCk7IH0sIDYwMDAwKTsKICAg
IH0pKCk7CiAgPC9zY3JpcHQ+CjwvYm9keT4KPC9odG1sPgo=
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
    # 管理控制台（/admin 与 /admin/api）彻底不对公网开放，仅允许通过本机 SSH 隧道访问 127.0.0.1:18081/admin。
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
