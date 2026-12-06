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
YXBpX3BheWxvYWQoY29ubikKCgpkZWYgcmVuZGVyX3VzZXJfZGlyZWN0X3J1bGVzX3lhbWwoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCByb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAgICBjZmcg
PSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubikKICAgIGdsb2JhbF9lbmFibGVkID0gc2V0
KGNmZ1siZW5hYmxlZF9ncm91cHMiXSkKICAgIHVzZXJfZ3JvdXBzX3JhdyA9IHJvd1siZGlyZWN0
X3J1bGVfZ3JvdXBzIl0gaWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKSBlbHNl
IERFRkFVTFRfVVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTgogICAgdXNlcl9lbmFibGVkID0g
c2V0KHBhcnNlX3VzZXJfZGlyZWN0X3J1bGVfZ3JvdXBzKHVzZXJfZ3JvdXBzX3JhdykpCiAgICBh
Y3RpdmVfZ3JvdXBzID0gZ2xvYmFsX2VuYWJsZWQgJiB1c2VyX2VuYWJsZWQKICAgIGRpc2FibGVk
X2RvbWFpbnMgPSBzZXQoY2ZnWyJkaXNhYmxlZF9kb21haW5zIl0pCiAgICBkb21haW5zOiBzZXRb
c3RyXSA9IHNldCgpCiAgICBmb3IgZ2lkIGluIGFjdGl2ZV9ncm91cHM6CiAgICAgICAgcHJlc2V0
ID0gRElSRUNUX1JVTEVfUFJFU0VUUy5nZXQoZ2lkKQogICAgICAgIGlmIG5vdCBwcmVzZXQ6CiAg
ICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGl0ZW0gaW4gcHJlc2V0WyJkb21haW5zIl06
CiAgICAgICAgICAgIGRvbSA9IGl0ZW1bImRvbWFpbiJdCiAgICAgICAgICAgIGlmIGRvbSBub3Qg
aW4gZGlzYWJsZWRfZG9tYWluczoKICAgICAgICAgICAgICAgIGRvbWFpbnMuYWRkKGRvbSkKICAg
IGZvciBlbnRyeSBpbiBjZmdbImN1c3RvbV9lbnRyaWVzIl06CiAgICAgICAgaWYgZW50cnlbImVu
YWJsZWQiXSBhbmQgZW50cnlbImdyb3VwIl0gaW4gYWN0aXZlX2dyb3VwczoKICAgICAgICAgICAg
ZG9tYWlucy5hZGQoZW50cnlbImRvbWFpbiJdKQogICAgaWYgbm90IGRvbWFpbnM6CiAgICAgICAg
cmV0dXJuICJwYXlsb2FkOiBbXVxuIgogICAgcmV0dXJuICJwYXlsb2FkOlxuIiArICJcbiIuam9p
bihmIiAgLSBET01BSU4tU1VGRklYLHtkfSIgZm9yIGQgaW4gc29ydGVkKGRvbWFpbnMpKSArICJc
biIKCgpkZWYgc2VydmVyX21vbnRobHlfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAt
PiBpbnQ6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hF
UkUga2V5PT8iLCAoU0VSVkVSX1FVT1RBX01FVEFfS0VZLCkpLmZldGNob25lKCkKICAgIHRyeToK
ICAgICAgICB2YWx1ZSA9IGludChyb3dbInZhbHVlIl0pIGlmIHJvdyBpcyBub3QgTm9uZSBlbHNl
IERFRkFVTFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1
ZUVycm9yKToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAg
IGlmIHZhbHVlIDw9IDAgb3IgdmFsdWUgPiAyICoqIDYzIC0gMToKICAgICAgICB2YWx1ZSA9IERF
RkFVTFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5T
RVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZM
SUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFNF
UlZFUl9RVU9UQV9NRVRBX0tFWSwgc3RyKHZhbHVlKSksCiAgICApCiAgICBjb25uLmNvbW1pdCgp
CiAgICByZXR1cm4gdmFsdWUKCgpkZWYgc2V0X3NlcnZlcl9tb250aGx5X3F1b3RhKGNvbm46IHNx
bGl0ZTMuQ29ubmVjdGlvbiwgcXVvdGFfYnl0ZXM6IGludCkgLT4gTm9uZToKICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAi
CiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52
YWx1ZSIsCiAgICAgICAgKFNFUlZFUl9RVU9UQV9NRVRBX0tFWSwgc3RyKHF1b3RhX2J5dGVzKSks
CiAgICApCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIHN1YnNjcmlwdGlvbl91c2FnZShyb3c6IHNx
bGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50
KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHNoYXJlZCA9IGJvb2wocm93WyJpc19hZG1pbiJd
KSBvciByb3dbInF1b3RhX2J5dGVzIl0gPT0gMAogICAgaWYgc2hhcmVkOgogICAgICAgIHVwbG9h
ZCA9IHN1bShpdGVtWyJ1cGxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgICAg
ICBkb3dubG9hZCA9IHN1bShpdGVtWyJkb3dubG9hZF9ieXRlcyJdIGZvciBpdGVtIGluIGV2ZXJ5
b25lKQogICAgICAgIHRvdGFsID0gc2VydmVyX3F1b3RhCiAgICBlbHNlOgogICAgICAgIHVwbG9h
ZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxvYWRf
Ynl0ZXMiXQogICAgICAgIHRvdGFsID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICB1c2VkID0gdXBs
b2FkICsgZG93bmxvYWQKICAgIHJldHVybiB7CiAgICAgICAgInVwbG9hZF9ieXRlcyI6IHVwbG9h
ZCwKICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiBkb3dubG9hZCwKICAgICAgICAidXNlZF9ieXRl
cyI6IHVzZWQsCiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInJlbWFpbmlu
Z19ieXRlcyI6IG1heCh0b3RhbCAtIHVzZWQsIDApLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90
YSI6IHNoYXJlZCwKICAgIH0KCgpkZWYgc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcihyb3c6
IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTog
aW50KSAtPiBzdHI6CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25l
LCBzZXJ2ZXJfcXVvdGEpCiAgICBoZWFkZXIgPSAoCiAgICAgICAgZiJ1cGxvYWQ9e3VzYWdlWyd1
cGxvYWRfYnl0ZXMnXX07IGRvd25sb2FkPXt1c2FnZVsnZG93bmxvYWRfYnl0ZXMnXX07ICIKICAg
ICAgICBmInRvdGFsPXt1c2FnZVsndG90YWxfYnl0ZXMnXX0iCiAgICApCiAgICBleHBpcmVfdHMg
PSBleHBpcmVzX2F0X3VuaXhfdHMocm93WyJleHBpcmVzX2F0Il0pIGlmIG5vdCByb3dbImlzX2Fk
bWluIl0gZWxzZSBOb25lCiAgICBpZiBleHBpcmVfdHMgaXMgbm90IE5vbmU6CiAgICAgICAgaGVh
ZGVyICs9IGYiOyBleHBpcmU9e2V4cGlyZV90c30iCiAgICByZXR1cm4gaGVhZGVyCgoKZGVmIHVz
YWdlX3N0YXR1cyhyb3c6IHNxbGl0ZTMuUm93LCAqLCBjb21wYWN0OiBib29sID0gRmFsc2UpIC0+
IHN0cjoKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRl
cyJdCiAgICBpZiBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNl
cm5hbWUnXX0g5bey5YGc55SoIOW3sueUqHtmbXRfZ2IodXNlZCl9IgogICAgcXVvdGEgPSByb3db
InF1b3RhX2J5dGVzIl0KICAgIGlmIHF1b3RhID09IDA6CiAgICAgICAgcmV0dXJuIGYie3Jvd1sn
dXNlcm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Y+v55So5LiN6ZmQ6YePIgogICAgcmVt
YWluaW5nID0gbWF4KHF1b3RhIC0gdXNlZCwgMCkKICAgIHByZWZpeCA9ICLimqDvuI/otoXpop0g
IiBpZiB1c2VkID49IHF1b3RhIGVsc2UgIiIKICAgIGlmIGNvbXBhY3Q6CiAgICAgICAgcmV0dXJu
IGYie3ByZWZpeH17cm93Wyd1c2VybmFtZSddfSDlt7LnlKh7Zm10X2diKHVzZWQpfSDlj6/nlKh7
Zm10X2diKHJlbWFpbmluZyl9IOmZkOminXtmbXRfZ2IocXVvdGEpfSIKICAgIHJldHVybiBmIntw
cmVmaXh9e3Jvd1sndXNlcm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Ymp5L2Ze2ZtdF9n
YihyZW1haW5pbmcpfSDpmZDpop17Zm10X2diKHF1b3RhKX0iCgoKZGVmIGFjdGl2ZV91c2Vycyhj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGxpc3Rbc3FsaXRlMy5Sb3ddOgogICAgcmV0dXJu
IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBlbmFibGVkPTEgT1JERVIg
QlkgaWQiKS5mZXRjaGFsbCgpCgoKZGVmIGFsbF91c2Vycyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24pIC0+IGxpc3Rbc3FsaXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgiU0VMRUNU
ICogRlJPTSB1c2VycyBPUkRFUiBCWSBpZCIpLmZldGNoYWxsKCkKCgpkZWYgZmluZF9iYXNlX2h5
Ml9jb25maWcoKSAtPiB0dXBsZVtQYXRoLCBkaWN0XToKICAgIHByZWZlcnJlZCA9IENPTkZfRElS
IC8gIjEyX2h5c3RlcmlhMl9pbmJvdW5kcy5qc29uIgogICAgY2FuZGlkYXRlcyA9IFtwcmVmZXJy
ZWRdIGlmIHByZWZlcnJlZC5leGlzdHMoKSBlbHNlIFtdCiAgICBjYW5kaWRhdGVzLmV4dGVuZCgK
ICAgICAgICBwIGZvciBwIGluIHNvcnRlZChDT05GX0RJUi5nbG9iKCIqaHlzdGVyaWEyX2luYm91
bmRzLmpzb24iKSkKICAgICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90IHAubmFtZS5zdGFy
dHN3aXRoKCIzMF9zYnVzZXJfIikKICAgICkKICAgIGZvciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAg
ICAgICAgdHJ5OgogICAgICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChl
bmNvZGluZz0idXRmLTgiKSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5k
cyIsIFtdKVswXQogICAgICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIpID09ICJoeXN0ZXJp
YTIiOgogICAgICAgICAgICAgICAgcmV0dXJuIHBhdGgsIGluYm91bmQKICAgICAgICBleGNlcHQg
KE9TRXJyb3IsIGpzb24uSlNPTkRlY29kZUVycm9yLCBJbmRleEVycm9yLCBUeXBlRXJyb3IpOgog
ICAgICAgICAgICBjb250aW51ZQogICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLDln7rn
oYAgSHlzdGVyaWEyIOWFpeermemFjee9ru+8jOivt+WFiOeUqOS4u+iEmuacrOWuieijhSBIeXN0
ZXJpYTLjgIIiKQoKCmRlZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSAtPiB0dXBsZVtQYXRoLCBk
aWN0XSB8IE5vbmU6CiAgICBwcmVmZXJyZWQgPSBDT05GX0RJUiAvICIxM190dWljX2luYm91bmRz
Lmpzb24iCiAgICBjYW5kaWRhdGVzID0gW3ByZWZlcnJlZF0gaWYgcHJlZmVycmVkLmV4aXN0cygp
IGVsc2UgW10KICAgIGNhbmRpZGF0ZXMuZXh0ZW5kKAogICAgICAgIHAgZm9yIHAgaW4gc29ydGVk
KENPTkZfRElSLmdsb2IoIip0dWljX2luYm91bmRzLmpzb24iKSkKICAgICAgICBpZiBwICE9IHBy
ZWZlcnJlZCBhbmQgbm90IHAubmFtZS5zdGFydHN3aXRoKCIzMV9zYnVzZXJfIikKICAgICkKICAg
IGZvciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBkYXRhID0g
anNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkKICAgICAgICAgICAg
aW5ib3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtdKVswXQogICAgICAgICAgICBpZiBpbmJv
dW5kLmdldCgidHlwZSIpID09ICJ0dWljIjoKICAgICAgICAgICAgICAgIHJldHVybiBwYXRoLCBp
bmJvdW5kCiAgICAgICAgZXhjZXB0IChPU0Vycm9yLCBqc29uLkpTT05EZWNvZGVFcnJvciwgSW5k
ZXhFcnJvciwgVHlwZUVycm9yKToKICAgICAgICAgICAgY29udGludWUKICAgIHJldHVybiBOb25l
CgoKZGVmIGJhc2VfcHJveHlfbGluZXMoKSAtPiBsaXN0W3N0cl06CiAgICBwYXRoID0gU1VCU0NS
SUJFX0RJUiAvICJwcm94aWVzIgogICAgaWYgbm90IHBhdGguZXhpc3RzKCk6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKCLmnKrmib7liLAgc3Vic2NyaWJlL3Byb3hpZXPvvIzor7flhYjlkK/n
lKjorqLpmIXlubbnlJ/miJDoioLngrnkv6Hmga/jgIIiKQogICAgcmVzdWx0ID0gWwogICAgICAg
IGxpbmUgZm9yIGxpbmUgaW4gcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04Iikuc3BsaXRs
aW5lcygpCiAgICAgICAgaWYgKCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgb3IgInR5cGU6IHR1
aWMiIGluIGxpbmUpCiAgICAgICAgYW5kIGxpbmUubHN0cmlwKCkuc3RhcnRzd2l0aCgiLSIpCiAg
ICBdCiAgICBpZiBub3QgYW55KCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgZm9yIGxpbmUgaW4g
cmVzdWx0KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfuuehgOiuoumYheS4reayoeac
iSBIeXN0ZXJpYTIg6IqC54K544CCIikKICAgIGlmIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlz
IG5vdCBOb25lIGFuZCBub3QgYW55KCJ0eXBlOiB0dWljIiBpbiBsaW5lIGZvciBsaW5lIGluIHJl
c3VsdCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLlt7Llronoo4UgVFVJQ++8jOS9huWf
uuehgOiuoumYheS4reayoeaciSBUVUlDIOiKgueCueOAgiIpCgogICAgIyBDbGFzaCDkvJrpu5jo
rqTpgInkuK0gc2VsZWN0IOe7hOmHjOeahOesrOS4gOS4quiKgueCueOAguaXoOiuuuWuieijheaX
tue9keWNoeWcsOWdgOeahAogICAgIyDljp/lp4vpobrluo/lpoLkvZXvvIzpg73miorlj4zljY/o
rq7nmoQgSVB2NiDoioLngrnmlL7lnKggSVB2NCDoioLngrnliY3pnaLvvJvlkIzkuIAKICAgICMg
5Zyw5Z2A5peP5YaF5LuN5L+d5oyBIEh5c3RlcmlhMi9UVUlDIOWSjOWQhOWcsOWdgOWOn+acieea
hOeos+WumumhuuW6j+OAggogICAgZGVmIGlzX2lwdjZfcHJveHkobGluZTogc3RyKSAtPiBib29s
OgogICAgICAgIG1hdGNoID0gcmUuc2VhcmNoKHIiKD86XnwsXHMqKXNlcnZlcjpccyooXCJbXlwi
XSpcInwnW14nXSonfFteLH1cc10rKSIsIGxpbmUpCiAgICAgICAgaWYgbWF0Y2ggaXMgTm9uZToK
ICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgc2VydmVyID0gbWF0Y2guZ3JvdXAoMSku
c3RyaXAoIlwiJ1tdIikKICAgICAgICByZXR1cm4gIjoiIGluIHNlcnZlcgoKICAgIHJldHVybiAo
CiAgICAgICAgW2xpbmUgZm9yIGxpbmUgaW4gcmVzdWx0IGlmIGlzX2lwdjZfcHJveHkobGluZSld
CiAgICAgICAgKyBbbGluZSBmb3IgbGluZSBpbiByZXN1bHQgaWYgbm90IGlzX2lwdjZfcHJveHko
bGluZSldCiAgICApCgoKZGVmIGJhc2VfaHkyX3Byb3h5X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgog
ICAgcmV0dXJuIFtsaW5lIGZvciBsaW5lIGluIGJhc2VfcHJveHlfbGluZXMoKSBpZiAidHlwZTog
aHlzdGVyaWEyIiBpbiBsaW5lXQoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91cmxfc3RhdGVfcGF0
aCgpIC0+IFBhdGg6CiAgICAiIiJSZXR1cm4gdGhlIHJvb3Qtb25seSBzdGF0ZSBmaWxlIHdyaXR0
ZW4gYnkgdGhlIGluc3RhbGxlci4KCiAgICBTdHJpY3QgbXVsdGktdXNlciBpbnN0YWxsYXRpb25z
IGludGVudGlvbmFsbHkgaGF2ZSBubyBwdWJsaWMgc3Vic2NyaXB0aW9uCiAgICBVUkwsIHNvIHRo
ZSBtYW5hZ2VyIG11c3Qgbm90IHRyeSB0byByZWNvbnN0cnVjdCBpdHMgb3duIGFkZHJlc3MgZnJv
bSBhbgogICAgZXh0ZXJuYWxseSByZWFjaGFibGUgc3Vic2NyaXB0aW9uIHBhdGguCiAgICAiIiIK
ICAgIHJldHVybiBVU0VSU19ESVIgLyAic3Vic2NyaXB0aW9uLWJhc2UtdXJsIgoKCmRlZiBzdWJz
Y3JpcHRpb25fYmFzZV91cmwoKSAtPiBzdHI6CiAgICBzdGF0ZV9wYXRoID0gc3Vic2NyaXB0aW9u
X2Jhc2VfdXJsX3N0YXRlX3BhdGgoKQogICAgaWYgc3RhdGVfcGF0aC5leGlzdHMoKToKICAgICAg
ICB2YWx1ZSA9IHN0YXRlX3BhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVycm9ycz0i
c3RyaWN0Iikuc3RyaXAoKS5yc3RyaXAoIi8iKQogICAgICAgIGlmIHJlLmZ1bGxtYXRjaChyImh0
dHBzPzovLyg/OlxbW15dL1xzXStcXXxbQS1aYS16MC05Li1dKykoPzo6WzAtOV17MSw1fSk/Iiwg
dmFsdWUpOgogICAgICAgICAgICByZXR1cm4gdmFsdWUKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoZiLorqLpmIXmnI3liqHlmajlnLDlnYDnirbmgIHmlofku7bml6DmlYjvvJp7c3RhdGVfcGF0
aH0iKQoKICAgICMgQ29tcGF0aWJpbGl0eSB3aXRoIGluc3RhbGxhdGlvbnMgY3JlYXRlZCBiZWZv
cmUgc3RyaWN0IG11bHRpLXVzZXIgbW9kZS4KICAgIHNvdXJjZXMgPSBbV09SS19ESVIgLyAibGlz
dCIsIFNVQlNDUklCRV9ESVIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBTVUJTQ1JJQkVfRElSIC8g
ImNsYXNoIl0KICAgIHBhdHRlcm5zID0gWwogICAgICAgIHJlLmNvbXBpbGUociIoaHR0cHM/Oi8v
KD86XFtbXl1dK1xdfFteL1xzXSs/KSg/OjpcZCspPykvW14vXHNdKy9jbGFzaC1jYW1wdXMtZnJl
ZSIpLAogICAgICAgIHJlLmNvbXBpbGUociJ1cmw6XHMqKGh0dHBzPzovLyg/OlxbW15dXStcXXxb
Xi9cc10rPykoPzo6XGQrKT8pL1teL1xzXSsvcHJveGllcyIpLAogICAgXQogICAgZm9yIHBhdGgg
aW4gc291cmNlczoKICAgICAgICBpZiBub3QgcGF0aC5leGlzdHMoKToKICAgICAgICAgICAgY29u
dGludWUKICAgICAgICB0ZXh0ID0gQU5TSV9SRS5zdWIoIiIsIHBhdGgucmVhZF90ZXh0KGVuY29k
aW5nPSJ1dGYtOCIsIGVycm9ycz0iaWdub3JlIikpCiAgICAgICAgZm9yIHBhdHRlcm4gaW4gcGF0
dGVybnM6CiAgICAgICAgICAgIG1hdGNoID0gcGF0dGVybi5zZWFyY2godGV4dCkKICAgICAgICAg
ICAgaWYgbWF0Y2g6CiAgICAgICAgICAgICAgICByZXR1cm4gbWF0Y2guZ3JvdXAoMSkucnN0cmlw
KCIvIikKICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5peg5rOV5LuO546w5pyJ6K6i6ZiF5paH5Lu2
56Gu5a6a6K6i6ZiF5pyN5Yqh5Zmo5Zyw5Z2A44CC6K+35YWI6L+Q6KGM5Li76ISa5pys5p+l55yL
6IqC54K55L+h5oGv44CCIikKCgpkZWYgYXRvbWljX3dyaXRlKHBhdGg6IFBhdGgsIGNvbnRlbnQ6
IHN0ciwgbW9kZTogaW50ID0gMG82MDApIC0+IE5vbmU6CiAgICBwYXRoLnBhcmVudC5ta2Rpcihw
YXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICB0ZW1wID0gcGF0aC53aXRoX25hbWUoZiIu
e3BhdGgubmFtZX0ue29zLmdldHBpZCgpfS50bXAiKQogICAgdGVtcC53cml0ZV90ZXh0KGNvbnRl
bnQsIGVuY29kaW5nPSJ1dGYtOCIpCiAgICBvcy5jaG1vZCh0ZW1wLCBtb2RlKQogICAgb3MucmVw
bGFjZSh0ZW1wLCBwYXRoKQoKCmRlZiB5YW1sX3F1b3RlKHZhbHVlOiBzdHIpIC0+IHN0cjoKICAg
IHJldHVybiBqc29uLmR1bXBzKHZhbHVlLCBlbnN1cmVfYXNjaWk9RmFsc2UpCgoKZGVmIHR1aWNf
dXVpZChyb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAgICAiIiJEZXJpdmUgYSBzdGFibGUgbm9u
LXNlY3JldCBUVUlDIFVVSUQgZnJvbSB0aGUgcm90YXRhYmxlIHVzZXIgcGFzc3dvcmQuIiIiCiAg
ICByZXR1cm4gc3RyKHV1aWQudXVpZDUodXVpZC5OQU1FU1BBQ0VfVVJMLCBmInNiLXVzZXItdHVp
Yzp7cm93WydwYXNzd29yZCddfSIpKQoKCmRlZiBjdXN0b21pemVfcHJveHlfbGluZShsaW5lOiBz
dHIsIHJvdzogc3FsaXRlMy5Sb3csIG5hbWU6IHN0cikgLT4gc3RyOgogICAgdXBkYXRlZCA9IHJl
LnN1YihyJ25hbWU6XHMqIlteIl0qIicsIGYibmFtZToge3lhbWxfcXVvdGUobmFtZSl9IiwgbGlu
ZSwgY291bnQ9MSkKICAgIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lOgogICAgICAgIGlmIG5vdCBy
b3dbInR1aWNfcG9ydCJdOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLcg
e3Jvd1sndXNlcm5hbWUnXX0g5bCa5pyq5YiG6YWNIFRVSUMg56uv5Y+j44CCIikKICAgICAgICB1
cGRhdGVkID0gcmUuc3ViKHIicG9ydDpccypbMC05XSsiLCBmInBvcnQ6IHtyb3dbJ3R1aWNfcG9y
dCddfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInV1aWQ6
XHMqW14sfV0rIiwgZiJ1dWlkOiB7eWFtbF9xdW90ZSh0dWljX3V1aWQocm93KSl9IiwgdXBkYXRl
ZCwgY291bnQ9MSkKICAgIGVsc2U6CiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInBvcnQ6XHMq
WzAtOV0rIiwgZiJwb3J0OiB7cm93Wydwb3J0J119IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHVw
ZGF0ZWQgPSByZS5zdWIociJwYXNzd29yZDpccypbXix9XSsiLCBmInBhc3N3b3JkOiB7eWFtbF9x
dW90ZShyb3dbJ3Bhc3N3b3JkJ10pfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0g
cmUuc3ViKHIiLD9ccypwb3J0czpccypbXixdKyxccypob3AtaW50ZXJ2YWw6XHMqW14sXSsiLCAi
IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociIsXHMqcmVhbG0tb3B0
czpccypcey4qXH0oPz1cfSkiLCAiIiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHJldHVybiB1cGRh
dGVkCgoKZGVmIHVzZXJfcHJveHlfbGluZXMocm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxp
c3Rbc3FsaXRlMy5Sb3ddKSAtPiBsaXN0W3N0cl06CiAgICBiYXNlX2xpbmVzID0gYmFzZV9wcm94
eV9saW5lcygpCiAgICByZXN1bHQgPSBbXQogICAgZm9yIGluZGV4LCBsaW5lIGluIGVudW1lcmF0
ZShiYXNlX2xpbmVzLCAxKToKICAgICAgICBtYXRjaCA9IHJlLnNlYXJjaChyJ25hbWU6XHMqIihb
XiJdKikiJywgbGluZSkKICAgICAgICBwcm90b2NvbCA9ICJUVUlDIiBpZiAidHlwZTogdHVpYyIg
aW4gbGluZSBlbHNlICJIeXN0ZXJpYTIiCiAgICAgICAgb3JpZ2luYWxfbmFtZSA9IG1hdGNoLmdy
b3VwKDEpIGlmIG1hdGNoIGVsc2UgZiJ7cHJvdG9jb2x9ICN7aW5kZXh9IgogICAgICAgICMg55yf
5a6e6IqC54K55Y+q5L+d55WZ5q2j5bi45ZCN56ew44CC5rWB6YeP5L+h5oGv5Y2V54us5pS+5YWl
5LiA5Liq5LiN5Y+C5LiO5rWL6YCf5oiW5YiG5rWB55qE5Luj55CG57uE44CCCiAgICAgICAgcmVz
dWx0LmFwcGVuZChjdXN0b21pemVfcHJveHlfbGluZShsaW5lLCByb3csIG9yaWdpbmFsX25hbWUp
KQogICAgcmV0dXJuIHJlc3VsdAoKCmRlZiB1c2FnZV9wcm94eV9uYW1lKHJvdzogc3FsaXRlMy5S
b3csIHNlcnZlcl9xdW90YTogaW50LCBzZXJ2ZXJfcmVtYWluaW5nOiBpbnQpIC0+IHN0cjoKICAg
ICIiIlJldHVybiBvbmUgZGlzcGxheS1vbmx5IHByb3h5IG5hbWUgZm9yIG9uZSB2aXNpYmxlIHVz
ZXIncyB1c2FnZS4iIiIKICAgIHJvbGUgPSAi566h55CG5ZGYIiBpZiByb3dbImlzX2FkbWluIl0g
ZWxzZSAi55So5oi3IgogICAgaWYgcm93WyJxdW90YV9ieXRlcyJdID09IDA6CiAgICAgICAgdXNl
ZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgICAgICBz
dGF0ZSA9ICLlt7LlgZznlKggIiBpZiBub3Qgcm93WyJlbmFibGVkIl0gZWxzZSAiIgogICAgICAg
IHJldHVybiAoCiAgICAgICAgICAgIGYi8J+TiiB7cm9sZX0ge3Jvd1sndXNlcm5hbWUnXX0ge3N0
YXRlfeW3sueUqHtmbXRfdHJhZmZpYyh1c2VkKX0gIgogICAgICAgICAgICBmIuWFseS6q+WPr+eU
qHtmbXRfdHJhZmZpYyhzZXJ2ZXJfcmVtYWluaW5nKX0g5pyI5LiK6ZmQe2ZtdF90cmFmZmljKHNl
cnZlcl9xdW90YSl9IgogICAgICAgICkKICAgIHJldHVybiBmIvCfk4oge3JvbGV9IHt1c2FnZV9z
dGF0dXMocm93LCBjb21wYWN0PVRydWUpfSIKCgpkZWYgc3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJv
eHlfbmFtZSgKICAgIHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93
XSwgc2VydmVyX3F1b3RhOiBpbnQKKSAtPiBzdHI6CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91
c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpCiAgICBpZiB1c2FnZVsidXNlc19zZXJ2
ZXJfcXVvdGEiXToKICAgICAgICByZXR1cm4gKAogICAgICAgICAgICBmIvCfk4og5pyI5rWB6YeP
5oC76K6hIOW3sueUqHtmbXRfdHJhZmZpYyh1c2FnZVsndXNlZF9ieXRlcyddKX0gIgogICAgICAg
ICAgICBmIuWPr+eUqHtmbXRfdHJhZmZpYyh1c2FnZVsncmVtYWluaW5nX2J5dGVzJ10pfSDkuIrp
mZB7Zm10X3RyYWZmaWModXNhZ2VbJ3RvdGFsX2J5dGVzJ10pfSIKICAgICAgICApCiAgICByZXR1
cm4gdXNhZ2VfcHJveHlfbmFtZShyb3csIHNlcnZlcl9xdW90YSwgbWF4KHNlcnZlcl9xdW90YSAt
IHVzYWdlWyJ1c2VkX2J5dGVzIl0sIDApKQoKCmRlZiBhZGRfdXNhZ2VfcHJveHlfZ3JvdXAoCiAg
ICBjb25maWc6IHN0ciwgcm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5S
b3ddLCBzZXJ2ZXJfcXVvdGE6IGludAopIC0+IHN0cjoKICAgICIiIkluc2VydCBvbmUgZml4ZWQg
dXNhZ2UgZ3JvdXAgYmFja2VkIG9ubHkgYnkgbG9jYWwgZGlyZWN0IGRpc3BsYXkgaXRlbXMuIiIi
CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVv
dGEpCiAgICBpZiB1c2FnZVsidXNlc19zZXJ2ZXJfcXVvdGEiXToKICAgICAgICBuYW1lcyA9IFtz
dWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9uYW1lKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90
YSldCiAgICAgICAgbmFtZXMuZXh0ZW5kKAogICAgICAgICAgICB1c2FnZV9wcm94eV9uYW1lKGl0
ZW0sIHNlcnZlcl9xdW90YSwgdXNhZ2VbInJlbWFpbmluZ19ieXRlcyJdKQogICAgICAgICAgICBm
b3IgaXRlbSBpbiBldmVyeW9uZQogICAgICAgICkKICAgIGVsc2U6CiAgICAgICAgbmFtZXMgPSBb
c3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJveHlfbmFtZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVv
dGEpXQogICAgZGlzcGxheV9wcm94aWVzID0gIiIuam9pbigKICAgICAgICBmIiAgLSBuYW1lOiB7
eWFtbF9xdW90ZShuYW1lKX1cbiIKICAgICAgICAiICAgIHR5cGU6IGRpcmVjdFxuIgogICAgICAg
ICIgICAgdWRwOiB0cnVlXG4iCiAgICAgICAgZm9yIG5hbWUgaW4gbmFtZXMKICAgICkKICAgIGdy
b3VwID0gKAogICAgICAgIGYiICAtIG5hbWU6IHt5YW1sX3F1b3RlKCfwn5OKIOaVtOS9k+a1gemH
j+ajgOa1iycpfVxuIgogICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgIiAgICBw
cm94aWVzOlxuIgogICAgICAgICsgIiIuam9pbihmIiAgICAgIC0ge3lhbWxfcXVvdGUobmFtZSl9
XG4iIGZvciBuYW1lIGluIG5hbWVzKQogICAgKQogICAgdXBkYXRlZCwgcHJveGllc19jb3VudCA9
IHJlLnN1Ym4oCiAgICAgICAgciIoP20pXnByb3hpZXM6WyBcdF0qJCIsIGYicHJveGllczpcbntk
aXNwbGF5X3Byb3hpZXN9IiwgY29uZmlnLCBjb3VudD0xCiAgICApCiAgICBpZiBwcm94aWVzX2Nv
dW50ICE9IDE6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLorqLpmIXmqKHmnb/nvLrlsJEg
cHJveGllc++8jOaXoOazleWKoOWFpea1gemHj+S/oeaBr+WxleekuumhueOAgiIpCiAgICB1cGRh
dGVkLCBncm91cHNfY291bnQgPSByZS5zdWJuKAogICAgICAgIHIiKD9tKV5wcm94eS1ncm91cHM6
WyBcdF0qJCIsIGYicHJveHktZ3JvdXBzOlxue2dyb3VwfSIsIHVwZGF0ZWQsIGNvdW50PTEKICAg
ICkKICAgIGlmIGdyb3Vwc19jb3VudCAhPSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi
6K6i6ZiF5qih5p2/57y65bCRIHByb3h5LWdyb3Vwc++8jOaXoOazleWKoOWFpea1gemHj+S/oeaB
r+S7o+eQhue7hOOAgiIpCiAgICByZXR1cm4gdXBkYXRlZAoKCmRlZiBhcHBseV9jYW1wdXNfbW9k
ZShjb25maWc6IHN0cikgLT4gc3RyOgogICAgIiIiSWRlbXBvdGVudGx5IGluamVjdCBRUS9XZUNo
YXQgc3BsaXQgZ3JvdXAgYW5kIHRvcCBwcm9jZXNzIHJ1bGVzIGZvciBjYW1wdXMgbW9kZS4iIiIK
ICAgIGlmIG5vdCByZS5zZWFyY2gociIoP20pXlxzKi1ccypuYW1lOlxzKlsnXCJdP/CfkqwgUVEv
5b6u5L+h5YiG5rWBWydcIl0/XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgcXFfZ3JvdXAgPSAoCiAg
ICAgICAgICAgICIgIC0gbmFtZTog8J+SrCBRUS/lvq7kv6HliIbmtYFcbiIKICAgICAgICAgICAg
IiAgICB0eXBlOiBzZWxlY3RcbiIKICAgICAgICAgICAgIiAgICBwcm94aWVzOiBbJ/CfhpMg5YWN
5rWB6IqC54K5JywgRElSRUNUXVxuIgogICAgICAgICkKICAgICAgICBjb25maWcsIF8gPSByZS5z
dWJuKAogICAgICAgICAgICByIig/bSlecHJveHktZ3JvdXBzOlsgXHRdKiQiLAogICAgICAgICAg
ICBmInByb3h5LWdyb3VwczpcbntxcV9ncm91cC5yc3RyaXAoKX0iLAogICAgICAgICAgICBjb25m
aWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgcHJlcGVuZF9ydWxlczogbGlz
dFtzdHJdID0gW10KICAgIGlmICJQUk9DRVNTLU5BTUUsUVEuZXhlLPCfkqwgUVEv5b6u5L+h5YiG
5rWBIiBub3QgaW4gY29uZmlnOgogICAgICAgIHByZXBlbmRfcnVsZXMuYXBwZW5kKCIgIC0gUFJP
Q0VTUy1OQU1FLFFRLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1gSIpCiAgICBpZiAiUFJPQ0VTUy1O
QU1FLFdlaXhpbi5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYEiIG5vdCBpbiBjb25maWc6CiAgICAg
ICAgcHJlcGVuZF9ydWxlcy5hcHBlbmQoIiAgLSBQUk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzwn5Ks
IFFRL+W+ruS/oeWIhua1gSIpCiAgICBpZiBwcmVwZW5kX3J1bGVzOgogICAgICAgIGJsb2NrID0g
IlxuIi5qb2luKHByZXBlbmRfcnVsZXMpCiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAg
ICAgICAgICAgciIoP20pXnJ1bGVzOlsgXHRdKiQiLAogICAgICAgICAgICBmInJ1bGVzOlxue2Js
b2NrfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAp
CiAgICByZXR1cm4gY29uZmlnCgoKZGVmIGFwcGx5X25vcm1hbF9tb2RlKGNvbmZpZzogc3RyKSAt
PiBzdHI6CiAgICAiIiJSZW5kZXIgZHluYW1pYyBub3JtYWwgc3BsaXQtcm91dGluZyBjb25maWcg
ZnJvbSB0aGUgYmFzZSB0ZW1wbGF0ZS4iIiIKICAgICMgQWxsb3cgYXV0by1zZWxlY3QgZ3JvdXAg
dG8gdGVzdCBib3RoIElQdjQgYW5kIElQdjYgbm9kZXMuCiAgICBjb25maWcgPSByZS5zdWIoCiAg
ICAgICAgciIoP20pKF5ccyotXHMqbmFtZTpccypbJ1wiXT/imbvvuI8g6Ieq5Yqo6YCJ5oupWydc
Il0/KD86XG4oPyFccyotXHMqbmFtZTopLiopKj9cblxzKnVzZTpccyopXFsn5LuFSVB2NuiKgueC
uSdcXSIsCiAgICAgICAgciJcMVsn5omA5pyJ6IqC54K5J10iLAogICAgICAgIGNvbmZpZywKICAg
ICAgICBjb3VudD0xLAogICAgKQogICAgbm9ybWFsX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAg
aWYgcmUuc2VhcmNoKHIiKD9tKV5cc3syfWRpcmVjdC13aGl0ZWxpc3Q6XHMqJCIsIGNvbmZpZyk6
CiAgICAgICAgbm9ybWFsX3J1bGVzLmFwcGVuZCgiICAtIFJVTEUtU0VULGRpcmVjdC13aGl0ZWxp
c3QsRElSRUNUIikKICAgIGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1yZWplY3Q6XHMqJCIsIGNv
bmZpZyk6CiAgICAgICAgcmVqZWN0X3RhcmdldCA9ICgKICAgICAgICAgICAgIvCfm5Eg5YWo55CD
5oum5oiqIgogICAgICAgICAgICBpZiByZS5zZWFyY2gociIoP20pXlxzKi1ccypuYW1lOlxzKlsn
XCJdP/Cfm5Eg5YWo55CD5oum5oiqWydcIl0/XHMqJCIsIGNvbmZpZykKICAgICAgICAgICAgZWxz
ZSAiUkVKRUNUIgogICAgICAgICkKICAgICAgICBub3JtYWxfcnVsZXMuYXBwZW5kKGYiICAtIFJV
TEUtU0VULHJlamVjdCx7cmVqZWN0X3RhcmdldH0iKQogICAgbm9ybWFsX3J1bGVzLmV4dGVuZChb
CiAgICAgICAgIiAgLSBJUC1DSURSLDE3Mi4xNi4wLjAvMTIsRElSRUNULG5vLXJlc29sdmUiLAog
ICAgICAgICIgIC0gSVAtQ0lEUiwxMDAuNjQuMC4wLzEwLERJUkVDVCxuby1yZXNvbHZlIiwKICAg
ICAgICAiICAtIElQLUNJRFIsMTkyLjE2OC4wLjAvMTYsRElSRUNULG5vLXJlc29sdmUiLAogICAg
ICAgICIgIC0gSVAtQ0lEUiwxMC4wLjAuMC84LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAi
ICAtIElQLUNJRFIsMTI3LjAuMC4wLzgsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0g
SVAtQ0lEUiwxNjkuMjU0LjAuMC8xNixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJ
UC1DSURSLDIyNC4wLjAuMC80LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIEdFT1NJ
VEUsY24sRElSRUNUIiwKICAgICAgICAiICAtIEdFT0lQLENOLERJUkVDVCIsCiAgICBdKQogICAg
aWYgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqbmFtZTpccypbJ1wiXT/wn4aTIOWFjea1geiKgueC
uVsnXCJdP1xzKiQiLCBjb25maWcpOgogICAgICAgIG1hdGNoX3RhcmdldCA9ICLwn4aTIOWFjea1
geiKgueCuSIKICAgIGVsc2U6CiAgICAgICAgZXhpc3RpbmdfbWF0Y2ggPSByZS5zZWFyY2gociIo
P20pXlxzKi1ccypNQVRDSCwoW15ccyNdKykiLCBjb25maWcpCiAgICAgICAgbWF0Y2hfdGFyZ2V0
ID0gZXhpc3RpbmdfbWF0Y2guZ3JvdXAoMSkgaWYgZXhpc3RpbmdfbWF0Y2ggZWxzZSAi8J+GkyDl
hY3mtYHoioLngrkiCiAgICBub3JtYWxfcnVsZXMuYXBwZW5kKGYiICAtIE1BVENILHttYXRjaF90
YXJnZXR9IikKICAgIHJ1bGVzX2Jsb2NrID0gInJ1bGVzOlxuIiArICJcbiIuam9pbihub3JtYWxf
cnVsZXMpICsgIlxuIgogICAgY29uZmlnLCBfID0gcmUuc3VibihyIig/bXMpXnJ1bGVzOlsgXHRd
Kig/OlxuLiopPyQiLCBydWxlc19ibG9jaywgY29uZmlnLCBjb3VudD0xKQogICAgcmV0dXJuIGNv
bmZpZwoKCmRlZiBpbmplY3RfY3VzdG9tX2RpcmVjdChjb25maWc6IHN0ciwgZGlyZWN0X3J1bGVz
X3VybDogc3RyKSAtPiBzdHI6CiAgICAiIiJJZGVtcG90ZW50bHkgaW5qZWN0IHNlbGYtaG9zdGVk
IGN1c3RvbS1kaXJlY3QgcnVsZS1wcm92aWRlciBhbmQgdG9wIHJ1bGUuIiIiCiAgICBpZiByZS5z
ZWFyY2gociIoP20pXlxzezJ9Y3VzdG9tLWRpcmVjdDpccyokIiwgY29uZmlnKToKICAgICAgICBj
b25maWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKSheXHN7Mn1jdXN0b20tZGlyZWN0Olxz
Kig/OlxuKD8hXHN7MCwyfVxTKS4qKSo/XG5cc3s0fXVybDpccyopLiokIiwKICAgICAgICAgICAg
bGFtYmRhIG1hdGNoOiBmInttYXRjaC5ncm91cCgxKX17eWFtbF9xdW90ZShkaXJlY3RfcnVsZXNf
dXJsKX0iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAg
KQogICAgZWxzZToKICAgICAgICBwcm92aWRlcl9ibG9jayA9ICgKICAgICAgICAgICAgIiAgY3Vz
dG9tLWRpcmVjdDpcbiIKICAgICAgICAgICAgIiAgICB0eXBlOiBodHRwXG4iCiAgICAgICAgICAg
ICIgICAgYmVoYXZpb3I6IGNsYXNzaWNhbFxuIgogICAgICAgICAgICAiICAgIGZvcm1hdDogeWFt
bFxuIgogICAgICAgICAgICBmIiAgICB1cmw6IHt5YW1sX3F1b3RlKGRpcmVjdF9ydWxlc191cmwp
fVxuIgogICAgICAgICAgICAiICAgIHBhdGg6IC4vcnVsZXNldC9jdXN0b20tZGlyZWN0LnlhbWxc
biIKICAgICAgICAgICAgIiAgICBpbnRlcnZhbDogMzAwIgogICAgICAgICkKICAgICAgICBpZiBy
ZS5zZWFyY2gociIoP20pXnJ1bGUtcHJvdmlkZXJzOlsgXHRdKiQiLCBjb25maWcpOgogICAgICAg
ICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAgICAgICAgciIoP20pXnByb3hpZXM6
WyBcdF0qJCIsCiAgICAgICAgICAgICAgICBmIntwcm92aWRlcl9ibG9ja31cbnByb3hpZXM6IiwK
ICAgICAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAg
ICAgICkKICAgICAgICBlbHNlOgogICAgICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAg
ICAgICAgICAgICAgciIoP20pXnByb3hpZXM6WyBcdF0qJCIsCiAgICAgICAgICAgICAgICBmInJ1
bGUtcHJvdmlkZXJzOlxue3Byb3ZpZGVyX2Jsb2NrfVxuXG5wcm94aWVzOiIsCiAgICAgICAgICAg
ICAgICBjb25maWcsCiAgICAgICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICApCgogICAg
aWYgIlJVTEUtU0VULGN1c3RvbS1kaXJlY3QsRElSRUNUIiBub3QgaW4gY29uZmlnOgogICAgICAg
IGlmIHJlLnNlYXJjaChyIig/bSleXHMqLVxzKlJVTEUtU0VULGRpcmVjdC13aGl0ZWxpc3QsRElS
RUNUXHMqJCIsIGNvbmZpZyk6CiAgICAgICAgICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICAg
ICAgICAgIHIiKD9tKV4oXHMqLVxzKlJVTEUtU0VULGRpcmVjdC13aGl0ZWxpc3QsRElSRUNUWyBc
dF0qKSQiLAogICAgICAgICAgICAgICAgciJcMVxuICAtIFJVTEUtU0VULGN1c3RvbS1kaXJlY3Qs
RElSRUNUIiwKICAgICAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgICAgIGNvdW50PTEs
CiAgICAgICAgICAgICkKICAgICAgICBlbHNlOgogICAgICAgICAgICBjb25maWcsIF8gPSByZS5z
dWJuKAogICAgICAgICAgICAgICAgciIoP20pXnJ1bGVzOlsgXHRdKiQiLAogICAgICAgICAgICAg
ICAgInJ1bGVzOlxuICAtIFJVTEUtU0VULGN1c3RvbS1kaXJlY3QsRElSRUNUIiwKICAgICAgICAg
ICAgICAgIGNvbmZpZywKICAgICAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgICAgICkKICAg
IHJldHVybiBjb25maWcKCgpkZWYgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uKSAtPiBOb25lOgogICAgdGVtcGxhdGVfcGF0aCA9IFNVQlNDUklCRV9ESVIgLyAi
Y2xhc2gtY2FtcHVzLWZyZWUiCiAgICBpZiBub3QgdGVtcGxhdGVfcGF0aC5leGlzdHMoKToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBjbGFzaC1jYW1wdXMtZnJlZSDmqKHm
nb/vvIzor7flhYjlkK/nlKjorqLpmIXjgIIiKQogICAgZW5zdXJlX3R1aWNfcG9ydHMoY29ubikK
ICAgIHRlbXBsYXRlID0gdGVtcGxhdGVfcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikK
ICAgIGJhc2VfdXJsID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkKICAgIGV2ZXJ5b25lID0gYWxs
X3VzZXJzKGNvbm4pCiAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29u
bikKICAgIFVTRVJTX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBv
cy5jaG1vZChVU0VSU19ESVIsIDBvNzAwKQogICAgdmFsaWRfdG9rZW5zID0ge3Jvd1sidG9rZW4i
XSBmb3Igcm93IGluIGV2ZXJ5b25lfQoKICAgIGZvciBlbnRyeSBpbiBVU0VSU19ESVIuaXRlcmRp
cigpOgogICAgICAgIGlmIGVudHJ5LmlzX2RpcigpIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goZW50
cnkubmFtZSkgYW5kIGVudHJ5Lm5hbWUgbm90IGluIHZhbGlkX3Rva2VuczoKICAgICAgICAgICAg
c2h1dGlsLnJtdHJlZShlbnRyeSkKCiAgICBmb3Igcm93IGluIGV2ZXJ5b25lOgogICAgICAgIHVz
ZXJfZGlyID0gVVNFUlNfRElSIC8gcm93WyJ0b2tlbiJdCiAgICAgICAgdXNlcl9kaXIubWtkaXIo
cGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgIG9zLmNobW9kKHVzZXJfZGlyLCAw
bzcwMCkKICAgICAgICBwcm92aWRlcl91cmwgPSBmIntiYXNlX3VybH0vdXNlci97cm93Wyd0b2tl
biddfS9wcm94aWVzIgogICAgICAgIGRpcmVjdF9ydWxlc191cmwgPSBmIntiYXNlX3VybH0vdXNl
ci97cm93Wyd0b2tlbiddfS9kaXJlY3QtcnVsZXMiCiAgICAgICAgY29uZmlnID0gcmUuc3ViKAog
ICAgICAgICAgICByIig/bSleKFxzKnVybDpccyopXFMrL3Byb3hpZXNccyokIiwKICAgICAgICAg
ICAgbGFtYmRhIG1hdGNoOiBmInttYXRjaC5ncm91cCgxKX17cHJvdmlkZXJfdXJsfSIsCiAgICAg
ICAgICAgIHRlbXBsYXRlLAogICAgICAgICkKICAgICAgICBjb25maWcgPSByZS5zdWIociIoP20p
XihccyppbnRlcnZhbDopXHMqMzYwMFxzKiQiLCByIlwxIDMwMCIsIGNvbmZpZykKICAgICAgICBz
dWJfbW9kZSA9IHJvd1sic3ViX21vZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5rZXlzKCkgZWxz
ZSAiY2FtcHVzIgogICAgICAgIGlmIHN1Yl9tb2RlID09ICJub3JtYWwiOgogICAgICAgICAgICBj
b25maWcgPSBhcHBseV9ub3JtYWxfbW9kZShjb25maWcpCiAgICAgICAgZWxzZToKICAgICAgICAg
ICAgY29uZmlnID0gYXBwbHlfY2FtcHVzX21vZGUoY29uZmlnKQogICAgICAgIGNvbmZpZyA9IGlu
amVjdF9jdXN0b21fZGlyZWN0KGNvbmZpZywgZGlyZWN0X3J1bGVzX3VybCkKICAgICAgICBjb25m
aWcgPSBhZGRfdXNhZ2VfcHJveHlfZ3JvdXAoY29uZmlnLCByb3csIGV2ZXJ5b25lLCBtb250aGx5
X3F1b3RhKQogICAgICAgIHByb3hpZXMgPSAicHJveGllczpcbiIgKyAiXG4iLmpvaW4odXNlcl9w
cm94eV9saW5lcyhyb3csIGV2ZXJ5b25lKSkgKyAiXG4iCiAgICAgICAgYXRvbWljX3dyaXRlKHVz
ZXJfZGlyIC8gImNsYXNoLWNhbXB1cy1mcmVlIiwgY29uZmlnKQogICAgICAgIGF0b21pY193cml0
ZSh1c2VyX2RpciAvICJwcm94aWVzIiwgcHJveGllcykKCgpkZWYgcmVuZGVyX2luYm91bmRzKGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gTm9uZToKICAgIF8sIGJhc2UgPSBmaW5kX2Jhc2Vf
aHkyX2NvbmZpZygpCiAgICB0dWljX2Jhc2VfcmVzdWx0ID0gZmluZF9iYXNlX3R1aWNfY29uZmln
KCkKICAgIHR1aWNfYmFzZSA9IHR1aWNfYmFzZV9yZXN1bHRbMV0gaWYgdHVpY19iYXNlX3Jlc3Vs
dCBpcyBub3QgTm9uZSBlbHNlIE5vbmUKICAgIGV4cGVjdGVkOiBzZXRbUGF0aF0gPSBzZXQoKQog
ICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNlcnMoY29ubik6CiAgICAgICAgaW5ib3VuZCA9IGNvcHku
ZGVlcGNvcHkoYmFzZSkKICAgICAgICBpbmJvdW5kWyJ0YWciXSA9IGYic2ItdXNlci17cm93Wydp
ZCddfS17cm93Wyd1c2VybmFtZSddfSIKICAgICAgICAjIFRoZSBiYXNlIGluYm91bmQgaXMga2Vw
dCBvbiBsb29wYmFjayBhcyBhbiBpbnRlcm5hbCB0ZW1wbGF0ZSBpbgogICAgICAgICMgc3RyaWN0
IG1vZGUuICBNYW5hZ2VkIHVzZXJzIG11c3QgZXhwbGljaXRseSBsaXN0ZW4gb24gdGhlIHB1Ymxp
YwogICAgICAgICMgZHVhbC1zdGFjayBhZGRyZXNzOyBvbWl0dGluZyBgbGlzdGVuYCBtYWtlcyBz
aW5nLWJveCB1c2UgbG9vcGJhY2suCiAgICAgICAgaW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAg
ICAgICAgaW5ib3VuZFsibGlzdGVuX3BvcnQiXSA9IHJvd1sicG9ydCJdCiAgICAgICAgaW5ib3Vu
ZFsidXNlcnMiXSA9IFt7Im5hbWUiOiByb3dbInVzZXJuYW1lIl0sICJwYXNzd29yZCI6IHJvd1si
cGFzc3dvcmQiXX1dCiAgICAgICAgaW5ib3VuZC5wb3AoInJlYWxtIiwgTm9uZSkKICAgICAgICB0
YXJnZXQgPSBDT05GX0RJUiAvIGYiMzBfc2J1c2VyX3tyb3dbJ2lkJ119X2h5c3RlcmlhMl9pbmJv
dW5kcy5qc29uIgogICAgICAgIGV4cGVjdGVkLmFkZCh0YXJnZXQpCiAgICAgICAgYXRvbWljX3dy
aXRlKHRhcmdldCwganNvbi5kdW1wcyh7ImluYm91bmRzIjogW2luYm91bmRdfSwgZW5zdXJlX2Fz
Y2lpPUZhbHNlLCBpbmRlbnQ9MikgKyAiXG4iKQogICAgICAgIGlmIHR1aWNfYmFzZSBpcyBub3Qg
Tm9uZToKICAgICAgICAgICAgdHVpY19pbmJvdW5kID0gY29weS5kZWVwY29weSh0dWljX2Jhc2Up
CiAgICAgICAgICAgIHR1aWNfaW5ib3VuZFsidGFnIl0gPSBmInNiLXVzZXItdHVpYy17cm93Wydp
ZCddfS17cm93Wyd1c2VybmFtZSddfSIKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJsaXN0ZW4i
XSA9ICI6OiIKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJsaXN0ZW5fcG9ydCJdID0gcm93WyJ0
dWljX3BvcnQiXQogICAgICAgICAgICB0dWljX2luYm91bmRbInVzZXJzIl0gPSBbewogICAgICAg
ICAgICAgICAgIm5hbWUiOiByb3dbInVzZXJuYW1lIl0sCiAgICAgICAgICAgICAgICAidXVpZCI6
IHR1aWNfdXVpZChyb3cpLAogICAgICAgICAgICAgICAgInBhc3N3b3JkIjogcm93WyJwYXNzd29y
ZCJdLAogICAgICAgICAgICB9XQogICAgICAgICAgICB0dWljX3RhcmdldCA9IENPTkZfRElSIC8g
ZiIzMV9zYnVzZXJfe3Jvd1snaWQnXX1fdHVpY19pbmJvdW5kcy5qc29uIgogICAgICAgICAgICBl
eHBlY3RlZC5hZGQodHVpY190YXJnZXQpCiAgICAgICAgICAgIGF0b21pY193cml0ZSgKICAgICAg
ICAgICAgICAgIHR1aWNfdGFyZ2V0LAogICAgICAgICAgICAgICAganNvbi5kdW1wcyh7ImluYm91
bmRzIjogW3R1aWNfaW5ib3VuZF19LCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJc
biIsCiAgICAgICAgICAgICkKICAgIGZvciBwYXR0ZXJuIGluIE1BTkFHRURfQ09ORl9HTE9CUzoK
ICAgICAgICBmb3IgcGF0aCBpbiBDT05GX0RJUi5nbG9iKHBhdHRlcm4pOgogICAgICAgICAgICBp
ZiBwYXRoIG5vdCBpbiBleHBlY3RlZDoKICAgICAgICAgICAgICAgIHBhdGgudW5saW5rKG1pc3Np
bmdfb2s9VHJ1ZSkKCgpkZWYgbG9ja19iYXNlX2luYm91bmQocHJvdG9jb2w6IHN0cikgLT4gTm9u
ZToKICAgICIiIk1ha2UgYW4gb3JpZ2luYWwgcHJvdG9jb2wgaW5ib3VuZCBhbiBpbnRlcm5hbC1v
bmx5IHRlbXBsYXRlLgoKICAgIFRoaXMgaW52YWxpZGF0ZXMgY2FjaGVkIGxlZ2FjeSBwdWJsaWMg
bm9kZXM6IHVzZXItc3BlY2lmaWMgaW5ib3VuZHMgYXJlCiAgICB0aGUgb25seSBtYW5hZ2VkIHBy
b3RvY29sIGVuZHBvaW50cyByZWFjaGFibGUgZnJvbSB0aGUgSW50ZXJuZXQuCiAgICAiIiIKICAg
IGlmIHByb3RvY29sID09ICJoeXN0ZXJpYTIiOgogICAgICAgIHBhdGgsIGluYm91bmQgPSBmaW5k
X2Jhc2VfaHkyX2NvbmZpZygpCiAgICBlbHNlOgogICAgICAgIHJlc3VsdCA9IGZpbmRfYmFzZV90
dWljX2NvbmZpZygpCiAgICAgICAgaWYgcmVzdWx0IGlzIE5vbmU6CiAgICAgICAgICAgIHJldHVy
bgogICAgICAgIHBhdGgsIGluYm91bmQgPSByZXN1bHQKICAgIGlmIGluYm91bmQuZ2V0KCJsaXN0
ZW4iKSA9PSAiMTI3LjAuMC4xIjoKICAgICAgICByZXR1cm4KICAgIGRhdGEgPSBqc29uLmxvYWRz
KHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpKQogICAgZm9yIGNhbmRpZGF0ZSBpbiBk
YXRhLmdldCgiaW5ib3VuZHMiLCBbXSk6CiAgICAgICAgaWYgY2FuZGlkYXRlLmdldCgidHlwZSIp
ID09IHByb3RvY29sIGFuZCBjYW5kaWRhdGUuZ2V0KCJ0YWciKSA9PSBpbmJvdW5kLmdldCgidGFn
Iik6CiAgICAgICAgICAgIGNhbmRpZGF0ZVsibGlzdGVuIl0gPSAiMTI3LjAuMC4xIgogICAgICAg
ICAgICBhdG9taWNfd3JpdGUocGF0aCwganNvbi5kdW1wcyhkYXRhLCBlbnN1cmVfYXNjaWk9RmFs
c2UsIGluZGVudD0yKSArICJcbiIpCiAgICAgICAgICAgIHJldHVybgogICAgcmFpc2UgTWFuYWdl
ckVycm9yKGYi5peg5rOV6ZSB5a6a5Z+656GAIHtwcm90b2NvbH0g5YWl56uZ77yae3BhdGh9IikK
CgpkZWYgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkgLT4gTm9uZToKICAgIGxvY2tfYmFzZV9pbmJv
dW5kKCJoeXN0ZXJpYTIiKQoKCmRlZiBsb2NrX2Jhc2VfdHVpY19pbmJvdW5kKCkgLT4gTm9uZToK
ICAgIGxvY2tfYmFzZV9pbmJvdW5kKCJ0dWljIikKCgpkZWYgaXNfcG9ydF9hdmFpbGFibGUocG9y
dDogaW50KSAtPiBib29sOgogICAgd2l0aCBzb2NrZXQuc29ja2V0KHNvY2tldC5BRl9JTkVUNiwg
c29ja2V0LlNPQ0tfREdSQU0pIGFzIHNvY2s6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBzb2Nr
LnNldHNvY2tvcHQoc29ja2V0LklQUFJPVE9fSVBWNiwgc29ja2V0LklQVjZfVjZPTkxZLCAwKQog
ICAgICAgICAgICBzb2NrLmJpbmQoKCI6OiIsIHBvcnQpKQogICAgICAgICAgICByZXR1cm4gVHJ1
ZQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYg
YWxsb2NhdGVfcG9ydChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHVzZWQg
PSB7CiAgICAgICAgdmFsdWUKICAgICAgICBmb3Igcm93IGluIGNvbm4uZXhlY3V0ZSgiU0VMRUNU
IHBvcnQsdHVpY19wb3J0IEZST00gdXNlcnMiKQogICAgICAgIGZvciB2YWx1ZSBpbiByb3cKICAg
ICAgICBpZiB2YWx1ZQogICAgfQogICAgZm9yIHBvcnQgaW4gcmFuZ2UoUE9SVF9NSU4sIFBPUlRf
TUFYICsgMSk6CiAgICAgICAgaWYgcG9ydCBub3QgaW4gdXNlZCBhbmQgaXNfcG9ydF9hdmFpbGFi
bGUocG9ydCk6CiAgICAgICAgICAgIHJldHVybiBwb3J0CiAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
ZiJ7UE9SVF9NSU59LXtQT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55SoIFVEUCDnq6/lj6Pj
gIIiKQoKCmRlZiBhbGxvY2F0ZV90dWljX3BvcnQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAt
PiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZhbHVlCiAgICAgICAgZm9yIHJvdyBpbiBjb25u
LmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9ydCBGUk9NIHVzZXJzIikKICAgICAgICBmb3Ig
dmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUKICAgIH0KICAgIGZvciBwb3J0IGluIHJhbmdl
KFRVSUNfUE9SVF9NSU4sIFRVSUNfUE9SVF9NQVggKyAxKToKICAgICAgICBpZiBwb3J0IG5vdCBp
biB1c2VkIGFuZCBpc19wb3J0X2F2YWlsYWJsZShwb3J0KToKICAgICAgICAgICAgcmV0dXJuIHBv
cnQKICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntUVUlDX1BPUlRfTUlOfS17VFVJQ19QT1JUX01B
WH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55SoIFRVSUMgVURQIOerr+WPo+OAgiIpCgoKZGVmIGVuc3Vy
ZV90dWljX3BvcnRzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9vbDoKICAgICIiIkFs
bG9jYXRlIFRVSUMgcG9ydHMgbGF6aWx5IHNvIGV4aXN0aW5nIEh5c3RlcmlhMi1vbmx5IGRhdGFi
YXNlcyBtaWdyYXRlIHNhZmVseS4iIiIKICAgIGlmIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlz
IE5vbmU6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBjaGFuZ2VkID0gRmFsc2UKICAgIGZvciBy
b3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIHR1aWNfcG9ydD0w
IE9SREVSIEJZIGlkIikuZmV0Y2hhbGwoKToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
ICAgICJVUERBVEUgdXNlcnMgU0VUIHR1aWNfcG9ydD0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/
IiwKICAgICAgICAgICAgKGFsbG9jYXRlX3R1aWNfcG9ydChjb25uKSwgbm93X2lzbygpLCByb3db
ImlkIl0pLAogICAgICAgICkKICAgICAgICBjaGFuZ2VkID0gVHJ1ZQogICAgaWYgY2hhbmdlZDoK
ICAgICAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiB1c2VyX3BvcnRzKHJv
dzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVfc3RhbGVfdHVpYzogYm9vbCA9IEZhbHNlKSAtPiBs
aXN0W2ludF06CiAgICBwb3J0cyA9IFtyb3dbInBvcnQiXV0KICAgIGlmIHJvd1sidHVpY19wb3J0
Il0gYW5kIChpbmNsdWRlX3N0YWxlX3R1aWMgb3IgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMg
bm90IE5vbmUpOgogICAgICAgIHBvcnRzLmFwcGVuZChyb3dbInR1aWNfcG9ydCJdKQogICAgcmV0
dXJuIHBvcnRzCgoKZGVmIGZpcmV3YWxsX2JhY2tlbmQoKSAtPiBzdHI6CiAgICBpZiBjb21tYW5k
X2V4aXN0cygidWZ3Iik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsidWZ3IiwgInN0YXR1cyJdLCBj
aGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmIHJlLnNlYXJjaChyIl5TdGF0dXM6
XHMrYWN0aXZlIiwgcmVzdWx0LnN0ZG91dCwgcmUuTVVMVElMSU5FIHwgcmUuSUdOT1JFQ0FTRSk6
CiAgICAgICAgICAgIHJldHVybiAidWZ3IgogICAgaWYgY29tbWFuZF9leGlzdHMoImZpcmV3YWxs
LWNtZCIpOgogICAgICAgIHJlc3VsdCA9IHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXN0YXRlIl0s
IGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNvZGUg
PT0gMDoKICAgICAgICAgICAgcmV0dXJuICJmaXJld2FsbGQiCiAgICByZXR1cm4gImlwdGFibGVz
IgoKCmRlZiBmaXJld2FsbF9vcGVuKHBvcnQ6IGludCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46
CiAgICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxfYmFja2VuZCgpCiAgICBpZiBi
YWNrZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICJhbGxvdyIsIGYie3BvcnR9L3Vk
cCIsICJjb21tZW50IiwgZiJTaW5nLWJveCBtdWx0aS11c2VyIHtwb3J0fSJdLCBjaGVjaz1GYWxz
ZSkKICAgIGVsaWYgYmFja2VuZCA9PSAiZmlyZXdhbGxkIjoKICAgICAgICBydW4oWyJmaXJld2Fs
bC1jbWQiLCAiLS16b25lPXB1YmxpYyIsIGYiLS1hZGQtcG9ydD17cG9ydH0vdWRwIiwgIi0tcGVy
bWFuZW50Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXJl
bG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsc2U6CiAgICAgICAgZm9yIHRvb2wgaW4gKCJpcHRh
YmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRv
b2wpOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgY29tbWVudCA9IGYiU2lu
Zy1ib3ggbXVsdGktdXNlciB7cG9ydH0iCiAgICAgICAgICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1w
IiwgInVkcCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLCAiLW0iLCAiY29tbWVudCIsICItLWNvbW1l
bnQiLCBjb21tZW50LCAiLWoiLCAiQUNDRVBUIl0KICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAi
LUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAg
ICBydW4oW3Rvb2wsICItQSIsICpydWxlXSwgY2hlY2s9RmFsc2UpCgoKZGVmIGZpcmV3YWxsX2Ns
b3NlKHBvcnQ6IGludCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAg
ICBiYWNrZW5kID0gZmlyZXdhbGxfYmFja2VuZCgpCiAgICBpZiBiYWNrZW5kID09ICJ1ZnciOgog
ICAgICAgIHJ1bihbInVmdyIsICItLWZvcmNlIiwgImRlbGV0ZSIsICJhbGxvdyIsIGYie3BvcnR9
L3VkcCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9PSAiZmlyZXdhbGxkIjoKICAg
ICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1YmxpYyIsIGYiLS1yZW1vdmUtcG9y
dD17cG9ydH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihb
ImZpcmV3YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsc2U6CiAgICAg
ICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICAgICAgaWYg
bm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAg
ICAgICAgY29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0iCiAgICAgICAgICAg
IHJ1bGUgPSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLCAiLW0i
LCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAiQUNDRVBUIl0KICAgICAg
ICAgICAgd2hpbGUgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5j
b2RlID09IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItRCIsICpydWxlXSwgY2hlY2s9
RmFsc2UpCgoKZGVmIGVuc3VyZV9jaGFpbih0b29sOiBzdHIsIGNoYWluOiBzdHIsIGhvb2s6IHN0
cikgLT4gTm9uZToKICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICByZXR1
cm4KICAgIGlmIHJ1bihbdG9vbCwgIi1uTCIsIGNoYWluXSwgY2hlY2s9RmFsc2UpLnJldHVybmNv
ZGUgIT0gMDoKICAgICAgICBydW4oW3Rvb2wsICItTiIsIGNoYWluXSkKICAgIGlmIHJ1bihbdG9v
bCwgIi1DIiwgaG9vaywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAw
OgogICAgICAgIHJ1bihbdG9vbCwgIi1JIiwgaG9vaywgIjEiLCAiLWoiLCBjaGFpbl0pCiAgICBy
dW4oW3Rvb2wsICItRiIsIGNoYWluXSkKCgpkZWYgc3luY19jb3VudGVyX3J1bGVzKGNvbm46IHNx
bGl0ZTMuQ29ubmVjdGlvbikgLT4gTm9uZToKICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4p
CiAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgIGlmIG5v
dCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBlbnN1
cmVfY2hhaW4odG9vbCwgQ09VTlRFUl9JTiwgIklOUFVUIikKICAgICAgICBlbnN1cmVfY2hhaW4o
dG9vbCwgQ09VTlRFUl9PVVQsICJPVVRQVVQiKQogICAgICAgIGZvciByb3cgaW4gdXNlcnM6CiAg
ICAgICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAgICAgIHJ1
bihbCiAgICAgICAgICAgICAgICAgICAgdG9vbCwgIi1BIiwgQ09VTlRFUl9JTiwgIi1wIiwgInVk
cCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLAogICAgICAgICAgICAgICAgICAgICItbSIsICJjb21t
ZW50IiwgIi0tY29tbWVudCIsIGYie0NPVU5URVJfUFJFRklYfTp7cm93WydpZCddfTp1cCIsICIt
aiIsICJSRVRVUk4iLAogICAgICAgICAgICAgICAgXSkKICAgICAgICAgICAgICAgIHJ1bihbCiAg
ICAgICAgICAgICAgICAgICAgdG9vbCwgIi1BIiwgQ09VTlRFUl9PVVQsICItcCIsICJ1ZHAiLCAi
LS1zcG9ydCIsIHN0cihwb3J0KSwKICAgICAgICAgICAgICAgICAgICAiLW0iLCAiY29tbWVudCIs
ICItLWNvbW1lbnQiLCBmIntDT1VOVEVSX1BSRUZJWH06e3Jvd1snaWQnXX06ZG93biIsICItaiIs
ICJSRVRVUk4iLAogICAgICAgICAgICAgICAgXSkKICAgIGNvbm4uZXhlY3V0ZSgiVVBEQVRFIHVz
ZXJzIFNFVCBsYXN0X3VwbG9hZF9jb3VudGVyPTAsIGxhc3RfZG93bmxvYWRfY291bnRlcj0wIFdI
RVJFIGVuYWJsZWQ9MSIpCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIHJlbW92ZV9jb3VudGVyX3J1
bGVzKCkgLT4gTm9uZToKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6
CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51
ZQogICAgICAgIGZvciBob29rLCBjaGFpbiBpbiAoKCJJTlBVVCIsIENPVU5URVJfSU4pLCAoIk9V
VFBVVCIsIENPVU5URVJfT1VUKSk6CiAgICAgICAgICAgIHdoaWxlIHJ1bihbdG9vbCwgIi1DIiwg
aG9vaywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSA9PSAwOgogICAgICAg
ICAgICAgICAgcnVuKFt0b29sLCAiLUQiLCBob29rLCAiLWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNl
KQogICAgICAgICAgICBydW4oW3Rvb2wsICItRiIsIGNoYWluXSwgY2hlY2s9RmFsc2UpCiAgICAg
ICAgICAgIHJ1bihbdG9vbCwgIi1YIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKCgpkZWYgcmVhZF9j
b3VudGVycygpIC0+IHR1cGxlW2RpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0sIHNldFt0dXBsZVtp
bnQsIHN0cl1dXToKICAgIGdsb2JhbCBfbGFzdF9mYW1pbHlfY291bnRlcnMKICAgIHRvdGFsczog
ZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSA9IHt9CiAgICBmYW1pbHlfdG90YWxzOiBkaWN0W2lu
dCwgZGljdFtzdHIsIGludF1dID0ge30KICAgIHNlZW46IHNldFt0dXBsZVtpbnQsIHN0cl1dID0g
c2V0KCkKICAgIHBhdHRlcm4gPSByZS5jb21waWxlKHIiXlxbWzAtOV0rOihbMC05XSspXF0uKi0t
Y29tbWVudFxzK1wiP1NCVTooWzAtOV0rKToodXB8ZG93bilcIj8iKQogICAgZm9yIHRvb2wgaW4g
KCJpcHRhYmxlcy1zYXZlIiwgImlwNnRhYmxlcy1zYXZlIik6CiAgICAgICAgaWYgbm90IGNvbW1h
bmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZhbWlseSA9ICJ2
NCIgaWYgdG9vbCA9PSAiaXB0YWJsZXMtc2F2ZSIgZWxzZSAidjYiCiAgICAgICAgcmVzdWx0ID0g
cnVuKFt0b29sLCAiLWMiLCAiLXQiLCAiZmlsdGVyIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRy
dWUpCiAgICAgICAgZm9yIGxpbmUgaW4gcmVzdWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAg
ICAgICAgIG1hdGNoID0gcGF0dGVybi5zZWFyY2gobGluZSkKICAgICAgICAgICAgaWYgbm90IG1h
dGNoOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgY291bnQsIHVzZXJfaWQs
IGRpcmVjdGlvbiA9IGludChtYXRjaC5ncm91cCgxKSksIGludChtYXRjaC5ncm91cCgyKSksIG1h
dGNoLmdyb3VwKDMpCiAgICAgICAgICAgIHRvdGFscy5zZXRkZWZhdWx0KHVzZXJfaWQsIHsidXAi
OiAwLCAiZG93biI6IDB9KVtkaXJlY3Rpb25dICs9IGNvdW50CiAgICAgICAgICAgIGZhbWlseV90
b3RhbHMuc2V0ZGVmYXVsdCh1c2VyX2lkLCB7InY0IjogMCwgInY2IjogMH0pW2ZhbWlseV0gKz0g
Y291bnQKICAgICAgICAgICAgc2Vlbi5hZGQoKHVzZXJfaWQsIGRpcmVjdGlvbikpCiAgICBfbGFz
dF9mYW1pbHlfY291bnRlcnMgPSBmYW1pbHlfdG90YWxzCiAgICByZXR1cm4gdG90YWxzLCBzZWVu
CgoKZGVmIHVwZGF0ZV9hY2Nlc3Nfc3RhY2tzKAogICAgZmFtaWx5X2NvdW50ZXJzOiBkaWN0W2lu
dCwgZGljdFtzdHIsIGludF1dLAogICAgdXNlcl9pZHM6IGxpc3RbaW50XSwKICAgIG5vdzogZmxv
YXQgfCBOb25lID0gTm9uZSwKKSAtPiBOb25lOgogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMo
KSBpZiBub3cgaXMgTm9uZSBlbHNlIG5vdwogICAgY3V0b2ZmID0gbW9tZW50IC0gU1RBQ0tfV0lO
RE9XX1NFQ09ORFMKICAgIGZvciB1aWQgaW4gdXNlcl9pZHM6CiAgICAgICAgY3VyID0gZmFtaWx5
X2NvdW50ZXJzLmdldCh1aWQsIHsidjQiOiAwLCAidjYiOiAwfSkKICAgICAgICBjdXJfdjQgPSBp
bnQoY3VyLmdldCgidjQiLCAwKSkKICAgICAgICBjdXJfdjYgPSBpbnQoY3VyLmdldCgidjYiLCAw
KSkKICAgICAgICBwcmV2ID0gX3N0YWNrX3ByZXZfY291bnRlcnMuZ2V0KHVpZCkKICAgICAgICBp
ZiBwcmV2IGlzIG5vdCBOb25lOgogICAgICAgICAgICBkdjQgPSBjdXJfdjQgLSBwcmV2WyJ2NCJd
IGlmIGN1cl92NCA+PSBwcmV2WyJ2NCJdIGVsc2UgY3VyX3Y0CiAgICAgICAgICAgIGR2NiA9IGN1
cl92NiAtIHByZXZbInY2Il0gaWYgY3VyX3Y2ID49IHByZXZbInY2Il0gZWxzZSBjdXJfdjYKICAg
ICAgICBlbHNlOgogICAgICAgICAgICBkdjQgPSBjdXJfdjQKICAgICAgICAgICAgZHY2ID0gY3Vy
X3Y2CiAgICAgICAgX3N0YWNrX3ByZXZfY291bnRlcnNbdWlkXSA9IHsidjQiOiBjdXJfdjQsICJ2
NiI6IGN1cl92Nn0KICAgICAgICBlbnRyaWVzID0gW2l0ZW0gZm9yIGl0ZW0gaW4gX3N0YWNrX3dp
bmRvdy5nZXQodWlkLCBbXSkgaWYgaXRlbVswXSA+PSBjdXRvZmZdCiAgICAgICAgaWYgZHY0ID4g
MCBvciBkdjYgPiAwOgogICAgICAgICAgICBlbnRyaWVzLmFwcGVuZCgobW9tZW50LCBkdjQsIGR2
NikpCiAgICAgICAgX3N0YWNrX3dpbmRvd1t1aWRdID0gZW50cmllcwogICAgICAgIHN1bV92NCA9
IHN1bShpdGVtWzFdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICAgICAgc3VtX3Y2ID0gc3VtKGl0
ZW1bMl0gZm9yIGl0ZW0gaW4gZW50cmllcykKICAgICAgICBpZiBzdW1fdjQgPiAwIGFuZCBzdW1f
djYgPiAwOgogICAgICAgICAgICBfbGFzdF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJkdWFsIgogICAg
ICAgIGVsaWYgc3VtX3Y2ID4gMDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0g
PSAiaXB2NiIKICAgICAgICBlbGlmIHN1bV92NCA+IDA6CiAgICAgICAgICAgIF9sYXN0X2FjY2Vz
c19zdGFja1t1aWRdID0gImlwdjQiCgoKZGVmIGdldF91c2VyX2FjY2Vzc19zdGFjayh1c2VyX2lk
OiBpbnQsIG5vdzogZmxvYXQgfCBOb25lID0gTm9uZSkgLT4gdHVwbGVbc3RyLCBzdHJdOgogICAg
bW9tZW50ID0gdGltZS5tb25vdG9uaWMoKSBpZiBub3cgaXMgTm9uZSBlbHNlIG5vdwogICAgY3V0
b2ZmID0gbW9tZW50IC0gU1RBQ0tfV0lORE9XX1NFQ09ORFMKICAgIGVudHJpZXMgPSBbaXRlbSBm
b3IgaXRlbSBpbiBfc3RhY2tfd2luZG93LmdldCh1c2VyX2lkLCBbXSkgaWYgaXRlbVswXSA+PSBj
dXRvZmZdCiAgICBpZiB1c2VyX2lkIGluIF9zdGFja193aW5kb3c6CiAgICAgICAgX3N0YWNrX3dp
bmRvd1t1c2VyX2lkXSA9IGVudHJpZXMKICAgIHN1bV92NCA9IHN1bShpdGVtWzFdIGZvciBpdGVt
IGluIGVudHJpZXMpCiAgICBzdW1fdjYgPSBzdW0oaXRlbVsyXSBmb3IgaXRlbSBpbiBlbnRyaWVz
KQogICAgaWYgc3VtX3Y0ID4gMCBhbmQgc3VtX3Y2ID4gMDoKICAgICAgICBzdGFjayA9ICJkdWFs
IgogICAgZWxpZiBzdW1fdjYgPiAwOgogICAgICAgIHN0YWNrID0gImlwdjYiCiAgICBlbGlmIHN1
bV92NCA+IDA6CiAgICAgICAgc3RhY2sgPSAiaXB2NCIKICAgIGVsc2U6CiAgICAgICAgc3RhY2sg
PSAiaWRsZSIKICAgIHJldHVybiBzdGFjaywgX2xhc3RfYWNjZXNzX3N0YWNrLmdldCh1c2VyX2lk
LCAiIikKCgpkZWYgcm9sbG92ZXJfbW9udGhseV91c2FnZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24pIC0+IHR1cGxlW2Jvb2wsIGJvb2xdOgogICAgIiIiUmVzZXQgbW9udGhseSB1c2FnZSBvbmNl
IHdoZW4gdGhlIFVUQys4IGJpbGxpbmcgY3ljbGUgY2hhbmdlcy4KCiAgICBSZXR1cm5zIChyb2xs
ZWRfb3ZlciwgdXNlcnNfc3RhdGVfY2hhbmdlZCkuCiAgICAiIiIKICAgIGN1cnJlbnQgPSBjdXJy
ZW50X2JpbGxpbmdfY3ljbGUoY29ubikKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHZh
bHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCkpLmZl
dGNob25lKCkKICAgIHByZXZpb3VzID0gcm93WyJ2YWx1ZSJdIGlmIHJvdyBpcyBub3QgTm9uZSBl
bHNlIGN1cnJlbnQKICAgIGlmIHByZXZpb3VzID09IGN1cnJlbnQ6CiAgICAgICAgcmV0dXJuIEZh
bHNlLCBGYWxzZQogICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIHRvZGF5ID0gdG9kYXlfY25fc3Ry
KCkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVwbG9hZF9i
eXRlcz0wLGRvd25sb2FkX2J5dGVzPTAsCiAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlcj0w
LGxhc3RfZG93bmxvYWRfY291bnRlcj0wLHVwZGF0ZWRfYXQ9PyIiIiwKICAgICAgICAoc3RhbXAs
KSwKICAgICkKICAgICMgQXV0by1yZWVuYWJsZSBPTkxZIG5vbi1hZG1pbiB1c2VycyBkaXNhYmxl
ZCBkdWUgdG8gcXVvdGEgd2hvIGFyZSBub3QgZXhwaXJlZC4KICAgIGN1cnNvciA9IGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9MSwgZGlzYWJsZWRfcmVh
c29uPScnLCB1cGRhdGVkX2F0PT8KICAgICAgICAgICBXSEVSRSBpc19hZG1pbj0wIEFORCBlbmFi
bGVkPTAgQU5EIGRpc2FibGVkX3JlYXNvbj0ncXVvdGEnCiAgICAgICAgICAgICBBTkQgKGV4cGly
ZXNfYXQ9JycgT1IgZXhwaXJlc19hdD49PykiIiIsCiAgICAgICAgKHN0YW1wLCB0b2RheSksCiAg
ICApCiAgICByZWVuYWJsZWQgPSBjdXJzb3Iucm93Y291bnQgPiAwCiAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAg
ICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUi
LAogICAgICAgIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCBjdXJyZW50KSwKICAgICkKICAgIGNv
bm4uY29tbWl0KCkKICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAgcmV0dXJuIFRydWUs
IHJlZW5hYmxlZAoKCmRlZiBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uKSAtPiB0dXBsZVtib29sLCBsaXN0W2ludF1dOgogICAgIiIiRW5mb3JjZSBleHBpcnkg
YW5kIG92ZXItcXVvdGEgYXV0by1kaXNhYmxlIHBvbGljaWVzIG9uIG5vbi1hZG1pbiB1c2Vycy4i
IiIKICAgIHRvZGF5ID0gdG9kYXlfY25fc3RyKCkKICAgIGF1dG9fZGlzYWJsZSA9IGF1dG9fZGlz
YWJsZV9vdmVyX3F1b3RhKGNvbm4pCiAgICBzdGFtcCA9IG5vd19pc28oKQogICAgY2hhbmdlZCA9
IEZhbHNlCiAgICByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gPSBbXQogICAgZm9yIHJvdyBpbiBh
bGxfdXNlcnMoY29ubik6CiAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdIG9yIG5vdCByb3dbImVu
YWJsZWQiXToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBpZiBpc191c2VyX2V4cGlyZWQo
cm93LCB0b2RheSk6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICJV
UERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9MCwgZGlzYWJsZWRfcmVhc29uPSdleHBpcmVkJywgdXBk
YXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgKHN0YW1wLCByb3dbImlkIl0p
LAogICAgICAgICAgICApCiAgICAgICAgICAgIGNoYW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJl
bW92ZWRfcG9ydHMuZXh0ZW5kKHVzZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1
ZSkpCiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVz
Il0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgICAgICBpZiBhdXRvX2Rpc2FibGUgYW5kIHJv
d1sicXVvdGFfYnl0ZXMiXSA+IDAgYW5kIHVzZWQgPj0gcm93WyJxdW90YV9ieXRlcyJdOgogICAg
ICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBl
bmFibGVkPTAsIGRpc2FibGVkX3JlYXNvbj0ncXVvdGEnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9
PyIsCiAgICAgICAgICAgICAgICAoc3RhbXAsIHJvd1siaWQiXSksCiAgICAgICAgICAgICkKICAg
ICAgICAgICAgY2hhbmdlZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5leHRlbmQo
dXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkKICAgIGlmIGNoYW5nZWQ6
CiAgICAgICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIGNoYW5nZWQsIHJlbW92ZWRfcG9ydHMK
CgpkZWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgcm93OiBz
cWxpdGUzLlJvdykgLT4gYm9vbDoKICAgICIiIkF1dG8tcmVlbmFibGUgYSB1c2VyIGRpc2FibGVk
IGJ5IHF1b3RhL2V4cGlyeSBvbmNlIHRoZSBibG9ja2luZyBjb25kaXRpb24gaXMgcmVzb2x2ZWQu
IiIiCiAgICBpZiByb3dbImlzX2FkbWluIl0gb3Igcm93WyJlbmFibGVkIl06CiAgICAgICAgcmV0
dXJuIEZhbHNlCiAgICByZWFzb24gPSByb3dbImRpc2FibGVkX3JlYXNvbiJdCiAgICBpZiByZWFz
b24gbm90IGluIHsicXVvdGEiLCAiZXhwaXJlZCJ9OgogICAgICAgIHJldHVybiBGYWxzZQogICAg
aWYgaXNfdXNlcl9leHBpcmVkKHJvdyk6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICB1c2VkID0g
cm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgb3Zlcl9xdW90
YSA9IHJvd1sicXVvdGFfYnl0ZXMiXSA+IDAgYW5kIHVzZWQgPj0gcm93WyJxdW90YV9ieXRlcyJd
CiAgICBpZiByZWFzb24gPT0gInF1b3RhIiBhbmQgb3Zlcl9xdW90YToKICAgICAgICByZXR1cm4g
RmFsc2UKICAgIGlmIHJlYXNvbiA9PSAiZXhwaXJlZCIgYW5kIGF1dG9fZGlzYWJsZV9vdmVyX3F1
b3RhKGNvbm4pIGFuZCBvdmVyX3F1b3RhOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAg
ICAgIlVQREFURSB1c2VycyBTRVQgZGlzYWJsZWRfcmVhc29uPSdxdW90YScsIHVwZGF0ZWRfYXQ9
PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgKG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAg
ICApCiAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgIHJldHVybiBGYWxzZQogICAgY29ubi5l
eGVjdXRlKAogICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9MSwgZGlzYWJsZWRfcmVh
c29uPScnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgKG5vd19pc28oKSwgcm93
WyJpZCJdKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiBUcnVlCgoKZGVmIGNv
bGxlY3RfdXNhZ2UoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sICosIHJlbmRlcjogYm9v
bCA9IFRydWUsIGVuZm9yY2VfcG9saWN5OiBib29sID0gVHJ1ZQopIC0+IE5vbmU6CiAgICBzdGF0
ZV9jaGFuZ2VkID0gRmFsc2UKICAgIHJlbW92ZWRfcG9ydHM6IGxpc3RbaW50XSA9IFtdCiAgICBp
ZiBlbmZvcmNlX3BvbGljeToKICAgICAgICBfcm9sbGVkX292ZXIsIHJlZW5hYmxlZCA9IHJvbGxv
dmVyX21vbnRobHlfdXNhZ2UoY29ubikKICAgICAgICBpZiByZWVuYWJsZWQ6CiAgICAgICAgICAg
IHN0YXRlX2NoYW5nZWQgPSBUcnVlCiAgICBjb3VudGVycywgc2VlbiA9IHJlYWRfY291bnRlcnMo
KQogICAgdXNlcnMgPSBhY3RpdmVfdXNlcnMoY29ubikKICAgIHVwZGF0ZV9hY2Nlc3Nfc3RhY2tz
KF9sYXN0X2ZhbWlseV9jb3VudGVycywgW2ludChyb3dbImlkIl0pIGZvciByb3cgaW4gdXNlcnNd
KQogICAgd3JvdGVfdXNhZ2UgPSBGYWxzZQogICAgdG9kYXlfY24gPSB0b2RheV9jbl9zdHIoKQog
ICAgZm9yIHJvdyBpbiB1c2VyczoKICAgICAgICBjdXJyZW50ID0gY291bnRlcnMuZ2V0KHJvd1si
aWQiXSwgeyJ1cCI6IDAsICJkb3duIjogMH0pCiAgICAgICAgb2xkX3VwID0gcm93WyJsYXN0X3Vw
bG9hZF9jb3VudGVyIl0KICAgICAgICBvbGRfZG93biA9IHJvd1sibGFzdF9kb3dubG9hZF9jb3Vu
dGVyIl0KICAgICAgICBkZWx0YV91cCA9IGN1cnJlbnRbInVwIl0gLSBvbGRfdXAgaWYgY3VycmVu
dFsidXAiXSA+PSBvbGRfdXAgZWxzZSBjdXJyZW50WyJ1cCJdCiAgICAgICAgZGVsdGFfZG93biA9
IGN1cnJlbnRbImRvd24iXSAtIG9sZF9kb3duIGlmIGN1cnJlbnRbImRvd24iXSA+PSBvbGRfZG93
biBlbHNlIGN1cnJlbnRbImRvd24iXQogICAgICAgIGlmIGRlbHRhX3VwID09IDAgYW5kIGRlbHRh
X2Rvd24gPT0gMCBhbmQgY3VycmVudFsidXAiXSA9PSBvbGRfdXAgYW5kIGN1cnJlbnRbImRvd24i
XSA9PSBvbGRfZG93bjoKICAgICAgICAgICAgY29udGludWUKICAgICAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgICAgICIiIlVQREFURSB1c2VycyBTRVQgdXBsb2FkX2J5dGVzPXVwbG9hZF9ieXRl
cys/LCBkb3dubG9hZF9ieXRlcz1kb3dubG9hZF9ieXRlcys/LAogICAgICAgICAgICAgICBsYXN0
X3VwbG9hZF9jb3VudGVyPT8sIGxhc3RfZG93bmxvYWRfY291bnRlcj0/LCB1cGRhdGVkX2F0PT8g
V0hFUkUgaWQ9PyIiIiwKICAgICAgICAgICAgKGRlbHRhX3VwLCBkZWx0YV9kb3duLCBjdXJyZW50
WyJ1cCJdLCBjdXJyZW50WyJkb3duIl0sIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAgICAp
CiAgICAgICAgaWYgZGVsdGFfdXAgPiAwIG9yIGRlbHRhX2Rvd24gPiAwOgogICAgICAgICAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiIiJJTlNFUlQgSU5UTyBkYWlseV91c2FnZShk
YXksIHVzZXJfaWQsIHVwbG9hZF9ieXRlcywgZG93bmxvYWRfYnl0ZXMpCiAgICAgICAgICAgICAg
ICAgICBWQUxVRVMgKD8sID8sID8sID8pCiAgICAgICAgICAgICAgICAgICBPTiBDT05GTElDVChk
YXksIHVzZXJfaWQpIERPIFVQREFURSBTRVQKICAgICAgICAgICAgICAgICAgICAgICB1cGxvYWRf
Ynl0ZXMgPSB1cGxvYWRfYnl0ZXMgKyBleGNsdWRlZC51cGxvYWRfYnl0ZXMsCiAgICAgICAgICAg
ICAgICAgICAgICAgZG93bmxvYWRfYnl0ZXMgPSBkb3dubG9hZF9ieXRlcyArIGV4Y2x1ZGVkLmRv
d25sb2FkX2J5dGVzIiIiLAogICAgICAgICAgICAgICAgKHRvZGF5X2NuLCByb3dbImlkIl0sIGRl
bHRhX3VwLCBkZWx0YV9kb3duKSwKICAgICAgICAgICAgKQogICAgICAgIHdyb3RlX3VzYWdlID0g
VHJ1ZQogICAgaWYgd3JvdGVfdXNhZ2U6CiAgICAgICAgY29ubi5jb21taXQoKQogICAgaWYgZW5m
b3JjZV9wb2xpY3k6CiAgICAgICAgY3V0b2ZmX2RheSA9ICgKICAgICAgICAgICAgZHQuZGF0ZS5m
cm9taXNvZm9ybWF0KHRvZGF5X2NuKSAtIGR0LnRpbWVkZWx0YShkYXlzPURBSUxZX1VTQUdFX1JF
VEVOVElPTl9EQVlTKQogICAgICAgICkuaXNvZm9ybWF0KCkKICAgICAgICBwcnVuZWQgPSBjb25u
LmV4ZWN1dGUoIkRFTEVURSBGUk9NIGRhaWx5X3VzYWdlIFdIRVJFIGRheSA8ID8iLCAoY3V0b2Zm
X2RheSwpKQogICAgICAgIGlmIHBydW5lZC5yb3djb3VudCA+IDA6CiAgICAgICAgICAgIGNvbm4u
Y29tbWl0KCkKICAgICAgICBleHBlY3RlZCA9IHsocm93WyJpZCJdLCBkaXJlY3Rpb24pIGZvciBy
b3cgaW4gdXNlcnMgZm9yIGRpcmVjdGlvbiBpbiAoInVwIiwgImRvd24iKX0KICAgICAgICBpZiBu
b3QgZXhwZWN0ZWQuaXNzdWJzZXQoc2Vlbik6CiAgICAgICAgICAgIGZvciByb3cgaW4gdXNlcnM6
CiAgICAgICAgICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRzKHJvdyk6CiAgICAgICAgICAg
ICAgICAgICAgZmlyZXdhbGxfb3Blbihwb3J0KQogICAgICAgICAgICBzeW5jX2NvdW50ZXJfcnVs
ZXMoY29ubikKICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcG9saWN5X3JlbW92ZWRfcG9ydHMgPSBl
bmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoKICAg
ICAgICAgICAgc3RhdGVfY2hhbmdlZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5l
eHRlbmQocG9saWN5X3JlbW92ZWRfcG9ydHMpCiAgICBpZiBzdGF0ZV9jaGFuZ2VkOgogICAgICAg
IGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUp
CiAgICBlbGlmIHJlbmRlciBhbmQgYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRlcl9zdWJz
Y3JpcHRpb25zKGNvbm4pCgoKZGVmIHZhbGlkYXRlX2FuZF9yZWxvYWQoKSAtPiBOb25lOgogICAg
aWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIHJlc3VsdCA9IHJ1bihbc3RyKFNJTkdfQk9Y
KSwgImNoZWNrIiwgIi1DIiwgc3RyKENPTkZfRElSKV0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRy
dWUpCiAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcihmInNpbmctYm94IOmFjee9ruajgOafpeWksei0pe+8mlxue3Jlc3VsdC5zdGRlcnIuc3Ry
aXAoKX0iKQogICAgaWYgY29tbWFuZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJlc3Vs
dCA9IHJ1bihbInN5c3RlbWN0bCIsICJyZWxvYWQiLCAic2luZy1ib3giXSwgY2hlY2s9RmFsc2Up
CiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsic3lz
dGVtY3RsIiwgInJlc3RhcnQiLCAic2luZy1ib3giXSkKICAgIGVsc2U6CiAgICAgICAgcmVzdWx0
ID0gcnVuKFsicmMtc2VydmljZSIsICJzaW5nLWJveCIsICJyZWxvYWQiXSwgY2hlY2s9RmFsc2Up
CiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsicmMt
c2VydmljZSIsICJzaW5nLWJveCIsICJyZXN0YXJ0Il0pCgoKZGVmIGFwcGx5X3J1bnRpbWUoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gfCBOb25lID0g
Tm9uZSkgLT4gTm9uZToKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICByZW5kZXJfaW5i
b3VuZHMoY29ubikKICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICB2YWxpZGF0ZV9h
bmRfcmVsb2FkKCkKICAgIGZvciBwb3J0IGluIHJlbW92ZWRfcG9ydHMgb3IgW106CiAgICAgICAg
ZmlyZXdhbGxfY2xvc2UocG9ydCkKICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgog
ICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAgZmlyZXdhbGxf
b3Blbihwb3J0KQogICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCgoKZGVmIGdldF91c2VyKGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikgLT4gc3FsaXRlMy5Sb3c6CiAg
ICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9
PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLfkuI3lrZjlnKjvvJp7dXNlcm5hbWV9IikKICAgIHJl
dHVybiByb3cKCgpkZWYgdXNlcl9saW5rKHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAgIHJl
dHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vdXNlci97cm93Wyd0b2tlbiddfS9jbGFz
aC1jYW1wdXMtZnJlZSIKCgpkZWYgYWRtaW5fcGFnZV9saW5rKHJvdzogc3FsaXRlMy5Sb3cpIC0+
IHN0cjoKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vdXNlci97cm93Wyd0
b2tlbiddfS9wYWdlIgoKCmRlZiBjbWRfaW5pdChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9h
cmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBmaW5kX2Jhc2VfaHkyX2NvbmZp
ZygpCiAgICBiYXNlX3Byb3h5X2xpbmVzKCkKICAgIHN1YnNjcmlwdGlvbl9iYXNlX3VybCgpCiAg
ICBlbnN1cmVfdHVpY19wb3J0cyhjb25uKQogICAgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkKICAg
IGxvY2tfYmFzZV90dWljX2luYm91bmQoKQogICAgaWYgbm90IERSWV9SVU4gYW5kIG5vdCBjb21t
YW5kX2V4aXN0cygiaXB0YWJsZXMtc2F2ZSIpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi
5pyq5om+5YiwIGlwdGFibGVzLXNhdmXvvIzml6Dms5Xov5vooYzmjInnlKjmiLfmtYHph4/nu5/o
rqHjgIIiKQogICAgVVNFUlNfRElSLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkK
ICAgIG9zLmNobW9kKFVTRVJTX0RJUiwgMG83MDApCiAgICBpZiBhbGxfdXNlcnMoY29ubik6CiAg
ICAgICAgcmVuZGVyX2luYm91bmRzKGNvbm4pCiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMo
Y29ubikKICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0
IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAgZmlyZXdhbGxfb3Blbihwb3J0KQogICAg
c3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICB2YWxpZGF0ZV9hbmRfcmVsb2FkKCkKICAgIHBy
aW50KGYi5aSa55So5oi35pWw5o2u5bqT5bey5bCx57uq77yae0RCX1BBVEh9IikKCgpkZWYgY21k
X2FkZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkg
LT4gTm9uZToKICAgIGlmIG5vdCBVU0VSTkFNRV9SRS5mdWxsbWF0Y2goYXJncy51c2VybmFtZSk6
CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnlKjmiLflkI3lj6rog73ljIXlkKvlrZfmr43j
gIHmlbDlrZfjgIHkuIvliJLnur/lkozov57lrZfnrKbvvIzplb/luqYgMS0zMuOAgiIpCiAgICBj
b2xsZWN0X3VzYWdlKGNvbm4pCiAgICBpc19hZG1pbiA9IDEgaWYgY29ubi5leGVjdXRlKCJTRUxF
Q1QgQ09VTlQoKikgRlJPTSB1c2VycyIpLmZldGNob25lKClbMF0gPT0gMCBlbHNlIDAKICAgIG5v
dGUgPSBwYXJzZV9ub3RlKGdldGF0dHIoYXJncywgIm5vdGUiLCAiIikpCiAgICBleHBpcmVzX2F0
ID0gIiIgaWYgaXNfYWRtaW4gZWxzZSBwYXJzZV9leHBpcmVzX2F0KGdldGF0dHIoYXJncywgImV4
cGlyZXNfYXQiLCAiIikpCiAgICBzdWJfbW9kZSA9IHBhcnNlX3N1Yl9tb2RlKGdldGF0dHIoYXJn
cywgInN1Yl9tb2RlIiwgImNhbXB1cyIpKQogICAgZW5hYmxlZCA9IDAgaWYgKG5vdCBpc19hZG1p
biBhbmQgZXhwaXJlc19hdCBhbmQgdG9kYXlfY25fc3RyKCkgPiBleHBpcmVzX2F0KSBlbHNlIDEK
ICAgIGRpc2FibGVkX3JlYXNvbiA9ICJleHBpcmVkIiBpZiBlbmFibGVkID09IDAgZWxzZSAiIgog
ICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIHRyeToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAg
ICAgICAgICIiIklOU0VSVCBJTlRPIHVzZXJzCiAgICAgICAgICAgICAgICh1c2VybmFtZSxpc19h
ZG1pbix0b2tlbixwYXNzd29yZCxwb3J0LHF1b3RhX2J5dGVzLGVuYWJsZWQsZGlzYWJsZWRfcmVh
c29uLAogICAgICAgICAgICAgICAgbm90ZSxleHBpcmVzX2F0LHN1Yl9tb2RlLGNyZWF0ZWRfYXQs
dXBkYXRlZF9hdCkKICAgICAgICAgICAgICAgVkFMVUVTICg/LD8sPyw/LD8sPyw/LD8sPyw/LD8s
Pyw/KSIiIiwKICAgICAgICAgICAgKAogICAgICAgICAgICAgICAgYXJncy51c2VybmFtZSwKICAg
ICAgICAgICAgICAgIGlzX2FkbWluLAogICAgICAgICAgICAgICAgc2VjcmV0cy50b2tlbl9oZXgo
MzIpLAogICAgICAgICAgICAgICAgc2VjcmV0cy50b2tlbl9oZXgoMzIpLAogICAgICAgICAgICAg
ICAgYWxsb2NhdGVfcG9ydChjb25uKSwKICAgICAgICAgICAgICAgIHBhcnNlX3F1b3RhX2diKGFy
Z3MucXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgZW5hYmxlZCwKICAgICAgICAgICAgICAgIGRp
c2FibGVkX3JlYXNvbiwKICAgICAgICAgICAgICAgIG5vdGUsCiAgICAgICAgICAgICAgICBleHBp
cmVzX2F0LAogICAgICAgICAgICAgICAgc3ViX21vZGUsCiAgICAgICAgICAgICAgICBzdGFtcCwK
ICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAgICApLAogICAgICAgICkKICAgICAgICBj
b25uLmNvbW1pdCgpCiAgICBleGNlcHQgc3FsaXRlMy5JbnRlZ3JpdHlFcnJvciBhcyBleGM6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi55So5oi35bey5a2Y5Zyo5oiW6ZqP5py65Yet5o2u
5Y+R55Sf5Yay56qB77yae2FyZ3MudXNlcm5hbWV9IikgZnJvbSBleGMKICAgIGFwcGx5X3J1bnRp
bWUoY29ubikKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBwcmlu
dChmIueUqOaIt++8mntyb3dbJ3VzZXJuYW1lJ119ICh7J+euoeeQhuWRmCcgaWYgcm93Wydpc19h
ZG1pbiddIGVsc2UgJ+aZrumAmueUqOaItyd9KSIpCiAgICBwcmludChmIkh5c3RlcmlhMiDnq6/l
j6PvvJp7cm93Wydwb3J0J119L3VkcCIpCiAgICBpZiByb3dbInR1aWNfcG9ydCJdOgogICAgICAg
IHByaW50KGYiVFVJQyDnq6/lj6PvvJp7cm93Wyd0dWljX3BvcnQnXX0vdWRwIikKICAgICAgICBw
cmludChmIlRVSUMgVVVJRO+8mnt0dWljX3V1aWQocm93KX0iKQogICAgcHJpbnQoZiLljY/orq7l
r4bnoIHvvJp7cm93WydwYXNzd29yZCddfSIpCiAgICBwcmludChmIumineW6pu+8mnsn5LiN6ZmQ
6YePJyBpZiByb3dbJ3F1b3RhX2J5dGVzJ10gPT0gMCBlbHNlIGZtdF9nYihyb3dbJ3F1b3RhX2J5
dGVzJ10pfSIpCiAgICBwcmludChmIuiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAgaWYg
cm93WyJpc19hZG1pbiJdOgogICAgICAgIHByaW50KGYi566h55CG572R6aG177yae2FkbWluX3Bh
Z2VfbGluayhyb3cpfSIpCgoKZGVmIHByaW50X3VzZXIocm93OiBzcWxpdGUzLlJvdywgKiwgaW5j
bHVkZV9zZWNyZXQ6IGJvb2wgPSBGYWxzZSkgLT4gTm9uZToKICAgIHVzZWQgPSByb3dbInVwbG9h
ZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBxdW90YSA9ICLkuI3pmZDph48i
IGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwIGVsc2UgZm10X2diKHJvd1sicXVvdGFfYnl0ZXMi
XSkKICAgIHJlbWFpbmluZyA9ICLkuI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAw
IGVsc2UgZm10X2diKG1heChyb3dbInF1b3RhX2J5dGVzIl0gLSB1c2VkLCAwKSkKICAgIHN0YXRl
ID0gIuWQr+eUqCIKICAgIGlmIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICBzdGF0ZSA9ICLl
gZznlKgiCiAgICBlbGlmIHJvd1sicXVvdGFfYnl0ZXMiXSBhbmQgdXNlZCA+PSByb3dbInF1b3Rh
X2J5dGVzIl06CiAgICAgICAgc3RhdGUgPSAi5bey6LaF6aKd77yI5LuF5o+Q56S677yJIgogICAg
cHJvdG9jb2xfcG9ydHMgPSBmIkh5c3RlcmlhMiB7cm93Wydwb3J0J119IgogICAgaWYgcm93WyJ0
dWljX3BvcnQiXSBhbmQgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAgICAg
ICAgcHJvdG9jb2xfcG9ydHMgKz0gZiIgLyBUVUlDIHtyb3dbJ3R1aWNfcG9ydCddfSIKICAgIHBy
aW50KAogICAgICAgIGYie3Jvd1snaWQnXTo+M30gIHtyb3dbJ3VzZXJuYW1lJ106PDE2fSAgeyfn
rqHnkIblkZgnIGlmIHJvd1snaXNfYWRtaW4nXSBlbHNlICfnlKjmiLcnOjw0fSAgIgogICAgICAg
IGYie3N0YXRlOjwxMn0gIOerr+WPoyB7cHJvdG9jb2xfcG9ydHN9ICDkuIrkvKAge2ZtdF9nYihy
b3dbJ3VwbG9hZF9ieXRlcyddKX0gICIKICAgICAgICBmIuS4i+i9vSB7Zm10X2diKHJvd1snZG93
bmxvYWRfYnl0ZXMnXSl9ICDlt7LnlKgge2ZtdF9nYih1c2VkKX0gIOWPr+eUqCB7cmVtYWluaW5n
fSAg6ZmQ6aKdIHtxdW90YX0iCiAgICApCiAgICBpZiBpbmNsdWRlX3NlY3JldDoKICAgICAgICBw
cmludChmIiAgICAg5Y2P6K6u5a+G56CB77yae3Jvd1sncGFzc3dvcmQnXX0iKQogICAgICAgIGlm
IHJvd1sidHVpY19wb3J0Il0gYW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25l
OgogICAgICAgICAgICBwcmludChmIiAgICAgVFVJQyBVVUlE77yae3R1aWNfdXVpZChyb3cpfSIp
CiAgICAgICAgcHJpbnQoZiIgICAgIOiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAgICAg
IGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgcHJpbnQoZiIgICAgIOeuoeeQhue9kemh
te+8mnthZG1pbl9wYWdlX2xpbmsocm93KX0iKQoKCmRlZiBjbWRfbGlzdChjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xs
ZWN0X3VzYWdlKGNvbm4pCiAgICByb3dzID0gYWxsX3VzZXJzKGNvbm4pCiAgICBpZiBub3Qgcm93
czoKICAgICAgICBwcmludCgi6L+Y5rKh5pyJ55So5oi344CC56ys5LiA5Liq5Yib5bu655qE55So
5oi35bCG5oiQ5Li6566h55CG5ZGY44CCIikKICAgICAgICByZXR1cm4KICAgIGZvciByb3cgaW4g
cm93czoKICAgICAgICBwcmludF91c2VyKHJvdykKICAgIHRvdGFsX3VwID0gc3VtKHJvd1sidXBs
b2FkX2J5dGVzIl0gZm9yIHJvdyBpbiByb3dzKQogICAgdG90YWxfZG93biA9IHN1bShyb3dbImRv
d25sb2FkX2J5dGVzIl0gZm9yIHJvdyBpbiByb3dzKQogICAgcHJpbnQoZiLmgLvorqHvvJrnlKjm
iLcge2xlbihyb3dzKX3vvIzkuIrkvKAge2ZtdF9nYih0b3RhbF91cCl977yM5LiL6L29IHtmbXRf
Z2IodG90YWxfZG93bil977yM5bey55SoIHtmbXRfZ2IodG90YWxfdXAgKyB0b3RhbF9kb3duKX0i
KQoKCmRlZiBjbWRfc2hvdyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNl
Lk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAgIHByaW50X3Vz
ZXIoZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSksIGluY2x1ZGVfc2VjcmV0PVRydWUpCgoK
ZGVmIGNtZF9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5h
bWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQog
ICAgcm93ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIHF1b3RhX2J5dGVzID0g
cGFyc2VfcXVvdGFfZ2IoYXJncy5xdW90YV9nYikKICAgIGNvbm4uZXhlY3V0ZSgiVVBEQVRFIHVz
ZXJzIFNFVCBxdW90YV9ieXRlcz0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwgKHF1b3RhX2J5
dGVzLCBub3dfaXNvKCksIHJvd1siaWQiXSkpCiAgICBjb25uLmNvbW1pdCgpCiAgICB1cGRhdGVk
ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIGlmIG1heWJlX3JlY292ZXJfdXNl
cihjb25uLCB1cGRhdGVkKToKICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICBlbHNlOgog
ICAgICAgIHBvbGljeV9jaGFuZ2VkLCByZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGlj
aWVzKGNvbm4pCiAgICAgICAgaWYgcG9saWN5X2NoYW5nZWQ6CiAgICAgICAgICAgIGFwcGx5X3J1
bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAgICAg
ZWxzZToKICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIHByaW50X3Vz
ZXIoZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkpCgoKZGVmIGNtZF9yZXNldChjb25uOiBz
cWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAg
IGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIoY29u
biwgYXJncy51c2VybmFtZSkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiIiJVUERBVEUgdXNl
cnMgU0VUIHVwbG9hZF9ieXRlcz0wLGRvd25sb2FkX2J5dGVzPTAsCiAgICAgICAgICAgbGFzdF91
cGxvYWRfY291bnRlcj0wLGxhc3RfZG93bmxvYWRfY291bnRlcj0wLHVwZGF0ZWRfYXQ9PyBXSEVS
RSBpZD0/IiIiLAogICAgICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAgICBjb25u
LmNvbW1pdCgpCiAgICB1cGRhdGVkID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAg
IGlmIG1heWJlX3JlY292ZXJfdXNlcihjb25uLCB1cGRhdGVkKToKICAgICAgICBhcHBseV9ydW50
aW1lKGNvbm4pCiAgICBlbHNlOgogICAgICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAg
ICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICBwcmludChmIuW3sua4hembtueUqOaI
tyB7YXJncy51c2VybmFtZX0g55qE5LiK5Lyg5ZKM5LiL6L2957Sv6K6h5rWB6YeP44CCIikKCgpk
ZWYgY21kX3RvZ2dsZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5h
bWVzcGFjZSwgZW5hYmxlZDogYm9vbCkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwg
cmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAg
IHJlYXNvbiA9ICIiIGlmIGVuYWJsZWQgZWxzZSAibWFudWFsIgogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9PyxkaXNhYmxlZF9yZWFzb249Pyx1cGRh
dGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgKDEgaWYgZW5hYmxlZCBlbHNlIDAsIHJlYXNv
biwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgYXBw
bHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPU5vbmUgaWYgZW5hYmxlZCBlbHNlIHVzZXJf
cG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBwcmludChmIueUqOaItyB7
YXJncy51c2VybmFtZX0g5beyeyflkK/nlKgnIGlmIGVuYWJsZWQgZWxzZSAn5YGc55SoJ33jgIIi
KQoKCmRlZiBjbWRfZGVsZXRlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFy
c2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgaWYgbm90IGFyZ3MueWVzOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5Yig6Zmk55So5oi35Lya5L2/5YW25Yet5o2u5ZKM6K6i6ZiF5aSx5pWI
77yb6K+36L+95YqgIC0teWVzIOehruiupOOAgiIpCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJl
bmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBp
ZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgc3VjY2Vzc29yID0gY29ubi5leGVjdXRlKCJTRUxF
Q1QgaWQgRlJPTSB1c2VycyBXSEVSRSBpZDw+PyBPUkRFUiBCWSBpZCBMSU1JVCAxIiwgKHJvd1si
aWQiXSwpKS5mZXRjaG9uZSgpCiAgICAgICAgaWYgc3VjY2Vzc29yIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBp
c19hZG1pbj0xLGV4cGlyZXNfYXQ9JycsdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAg
ICAgICAgICAgKG5vd19pc28oKSwgc3VjY2Vzc29yWyJpZCJdKSwKICAgICAgICAgICAgKQogICAg
Y29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSB1c2VycyBXSEVSRSBpZD0/IiwgKHJvd1siaWQiXSwp
KQogICAgY29ubi5jb21taXQoKQogICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRz
PXVzZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBwcmludChmIueU
qOaItyB7YXJncy51c2VybmFtZX0g5bey5Yig6Zmk44CCIikKCgpkZWYgY21kX3JvdGF0ZShjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSwgZmllbGQ6IHN0
cikgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93
ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIHZhbHVlID0gc2VjcmV0cy50b2tl
bl9oZXgoMzIpCiAgICBjb25uLmV4ZWN1dGUoZiJVUERBVEUgdXNlcnMgU0VUIHtmaWVsZH09Pyx1
cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsICh2YWx1ZSwgbm93X2lzbygpLCByb3dbImlkIl0pKQog
ICAgY29ubi5jb21taXQoKQogICAgaWYgZmllbGQgPT0gInBhc3N3b3JkIjoKICAgICAgICBhcHBs
eV9ydW50aW1lKGNvbm4pCiAgICAgICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOea
hCBIeXN0ZXJpYTIvVFVJQyDlr4bnoIHlt7Lova7mjaLvvIzml6foioLngrnnq4vljbPlpLHmlYjj
gIIiKQogICAgZWxzZToKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAg
IHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoTorqLpmIXku6TniYzlt7Lova7mjaLv
vIzml6forqLpmIUgVVJMIOeri+WNs+WkseaViOOAgiIpCiAgICBwcmludF91c2VyKGdldF91c2Vy
KGNvbm4sIGFyZ3MudXNlcm5hbWUpLCBpbmNsdWRlX3NlY3JldD1UcnVlKQoKCmRlZiBjbWRfY29s
bGVjdChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2Up
IC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4pCgoKZGVmIGNtZF9yZW5kZXIoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgog
ICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICBhcHBseV9ydW50aW1lKGNv
bm4pCiAgICBwcmludCgi55So5oi36YWN572u44CB6K6i6ZiF44CB56uv5Y+j5ZKM6K6h5pWw6KeE
5YiZ5bey6YeN5paw55Sf5oiQ44CCIikKCgpkZWYgY21kX2NsZWFudXAoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVj
dF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICBmb3Igcm93IGluIGFsbF91c2Vycyhjb25u
KToKICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWlj
PVRydWUpOgogICAgICAgICAgICBmaXJld2FsbF9jbG9zZShwb3J0KQogICAgcmVtb3ZlX2NvdW50
ZXJfcnVsZXMoKQoKCmRlZiBtZWFzdXJlX3NwZWVkcygKICAgIHJvd3M6IGxpc3Rbc3FsaXRlMy5S
b3ddLCBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUKKSAtPiB0dXBsZVtpbnQgfCBOb25lLCBkaWN0
W2ludCwgaW50IHwgTm9uZV1dOgogICAgIiIiQnl0ZXMgcGVyIHNlY29uZCBvZiB1cGxvYWQgcGx1
cyBkb3dubG9hZCBzaW5jZSB0aGUgcHJldmlvdXMgc2FtcGxlLiIiIgogICAgZ2xvYmFsIF9zcGVl
ZF9zYW1wbGUKICAgIG1vbWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxz
ZSBub3cKICAgIGN1cnJlbnQgPSB7CiAgICAgICAgaW50KHJvd1siaWQiXSk6IGludChyb3dbInVw
bG9hZF9ieXRlcyJdKSArIGludChyb3dbImRvd25sb2FkX2J5dGVzIl0pIGZvciByb3cgaW4gcm93
cwogICAgfQogICAgcGVyX3VzZXI6IGRpY3RbaW50LCBpbnQgfCBOb25lXSA9IHt1c2VyX2lkOiBO
b25lIGZvciB1c2VyX2lkIGluIGN1cnJlbnR9CiAgICB0b3RhbDogaW50IHwgTm9uZSA9IE5vbmUK
ICAgIGlmIF9zcGVlZF9zYW1wbGUgaXMgbm90IE5vbmU6CiAgICAgICAgcHJldmlvdXNfYXQsIHBy
ZXZpb3VzID0gX3NwZWVkX3NhbXBsZQogICAgICAgIGVsYXBzZWQgPSBtb21lbnQgLSBwcmV2aW91
c19hdAogICAgICAgIGNvbW1vbiA9IFt1c2VyX2lkIGZvciB1c2VyX2lkIGluIGN1cnJlbnQgaWYg
dXNlcl9pZCBpbiBwcmV2aW91c10KICAgICAgICBpZiBlbGFwc2VkID49IDAuMiBhbmQgY29tbW9u
OgogICAgICAgICAgICBkZWx0YXMgPSBbbWF4KDAsIGN1cnJlbnRbdXNlcl9pZF0gLSBwcmV2aW91
c1t1c2VyX2lkXSkgZm9yIHVzZXJfaWQgaW4gY29tbW9uXQogICAgICAgICAgICB0b3RhbCA9IGlu
dChzdW0oZGVsdGFzKSAvIGVsYXBzZWQpCiAgICAgICAgICAgIGZvciB1c2VyX2lkLCBkZWx0YSBp
biB6aXAoY29tbW9uLCBkZWx0YXMpOgogICAgICAgICAgICAgICAgcGVyX3VzZXJbdXNlcl9pZF0g
PSBpbnQoZGVsdGEgLyBlbGFwc2VkKQogICAgX3NwZWVkX3NhbXBsZSA9IChtb21lbnQsIGN1cnJl
bnQpCiAgICByZXR1cm4gdG90YWwsIHBlcl91c2VyCgoKZGVmIHJlYWRfc2luZ19ib3hfc3RhdHVz
KCkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybiB7
ImFjdGl2ZV9zdGF0ZSI6ICJkcnktcnVuIiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWls
YWJsZSI6IEZhbHNlfQogICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKCJzeXN0ZW1jdGwiKToKICAg
ICAgICByZXR1cm4geyJhY3RpdmVfc3RhdGUiOiAidW5rbm93biIsICJ1cHRpbWVfc2Vjb25kcyI6
IE5vbmUsICJhdmFpbGFibGUiOiBGYWxzZX0KICAgIHJlc3VsdCA9IHJ1bigKICAgICAgICBbCiAg
ICAgICAgICAgICJzeXN0ZW1jdGwiLAogICAgICAgICAgICAic2hvdyIsCiAgICAgICAgICAgICIt
cCIsCiAgICAgICAgICAgICJBY3RpdmVTdGF0ZSIsCiAgICAgICAgICAgICItcCIsCiAgICAgICAg
ICAgICJBY3RpdmVFbnRlclRpbWVzdGFtcE1vbm90b25pYyIsCiAgICAgICAgICAgICJzaW5nLWJv
eCIsCiAgICAgICAgXSwKICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICBjYXB0dXJlPVRydWUs
CiAgICApCiAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJldHVybiB7ImFj
dGl2ZV9zdGF0ZSI6ICJ1bmtub3duIiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJs
ZSI6IEZhbHNlfQogICAgcHJvcHM6IGRpY3Rbc3RyLCBzdHJdID0ge30KICAgIGZvciBsaW5lIGlu
IHJlc3VsdC5zdGRvdXQuc3BsaXRsaW5lcygpOgogICAgICAgIGlmICI9IiBpbiBsaW5lOgogICAg
ICAgICAgICBrLCB2ID0gbGluZS5zcGxpdCgiPSIsIDEpCiAgICAgICAgICAgIHByb3BzW2suc3Ry
aXAoKV0gPSB2LnN0cmlwKCkKICAgIGFjdGl2ZV9zdGF0ZSA9IHByb3BzLmdldCgiQWN0aXZlU3Rh
dGUiLCAidW5rbm93biIpIG9yICJ1bmtub3duIgogICAgdXB0aW1lX3NlY29uZHM6IGludCB8IE5v
bmUgPSBOb25lCiAgICB0cnk6CiAgICAgICAgZW50ZXJfbW9ub191cyA9IGludChwcm9wcy5nZXQo
IkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3RvbmljIiwgIjAiKSBvciAiMCIpCiAgICBleGNlcHQg
VmFsdWVFcnJvcjoKICAgICAgICBlbnRlcl9tb25vX3VzID0gMAogICAgaWYgYWN0aXZlX3N0YXRl
ID09ICJhY3RpdmUiIGFuZCBlbnRlcl9tb25vX3VzID4gMDoKICAgICAgICB1cHRpbWVfc2Vjb25k
cyA9IG1heCgwLCBpbnQodGltZS5tb25vdG9uaWMoKSAtIGVudGVyX21vbm9fdXMgLyAxXzAwMF8w
MDApKQogICAgcmV0dXJuIHsKICAgICAgICAiYWN0aXZlX3N0YXRlIjogYWN0aXZlX3N0YXRlLAog
ICAgICAgICJ1cHRpbWVfc2Vjb25kcyI6IHVwdGltZV9zZWNvbmRzLAogICAgICAgICJhdmFpbGFi
bGUiOiBUcnVlLAogICAgfQoKCmRlZiByZWFkX2NwdV9wZXJjZW50KCkgLT4gZmxvYXQgfCBOb25l
OgogICAgZ2xvYmFsIF9jcHVfc2FtcGxlCiAgICB0cnk6CiAgICAgICAgd2l0aCBvcGVuKCIvcHJv
Yy9zdGF0IiwgZW5jb2Rpbmc9InV0Zi04IikgYXMgZmg6CiAgICAgICAgICAgIGZpcnN0X2xpbmUg
PSBmaC5yZWFkbGluZSgpCiAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICByZXR1cm4gTm9uZQog
ICAgcGFydHMgPSBmaXJzdF9saW5lLnNwbGl0KCkKICAgIGlmIGxlbihwYXJ0cykgPCA1IG9yIHBh
cnRzWzBdICE9ICJjcHUiOgogICAgICAgIHJldHVybiBOb25lCiAgICB0cnk6CiAgICAgICAgZmll
bGRzID0gW2ludCh4KSBmb3IgeCBpbiBwYXJ0c1sxOl1dCiAgICBleGNlcHQgVmFsdWVFcnJvcjoK
ICAgICAgICByZXR1cm4gTm9uZQogICAgaWRsZSA9IGZpZWxkc1szXSArIChmaWVsZHNbNF0gaWYg
bGVuKGZpZWxkcykgPiA0IGVsc2UgMCkKICAgIHRvdGFsID0gc3VtKGZpZWxkcykKICAgIGlmIF9j
cHVfc2FtcGxlIGlzIE5vbmU6CiAgICAgICAgX2NwdV9zYW1wbGUgPSAoaWRsZSwgdG90YWwpCiAg
ICAgICAgcmV0dXJuIE5vbmUKICAgIHByZXZfaWRsZSwgcHJldl90b3RhbCA9IF9jcHVfc2FtcGxl
CiAgICBfY3B1X3NhbXBsZSA9IChpZGxlLCB0b3RhbCkKICAgIHRvdGFsX2RlbHRhID0gdG90YWwg
LSBwcmV2X3RvdGFsCiAgICBpZGxlX2RlbHRhID0gaWRsZSAtIHByZXZfaWRsZQogICAgaWYgdG90
YWxfZGVsdGEgPD0gMDoKICAgICAgICByZXR1cm4gTm9uZQogICAgcGN0ID0gbWF4KDAuMCwgbWlu
KDEwMC4wLCAoMS4wIC0gaWRsZV9kZWx0YSAvIHRvdGFsX2RlbHRhKSAqIDEwMC4wKSkKICAgIHJl
dHVybiByb3VuZChwY3QsIDEpCgoKZGVmIHJlYWRfbWVtb3J5X2luZm8oKSAtPiBkaWN0W3N0ciwg
b2JqZWN0XSB8IE5vbmU6CiAgICB0cnk6CiAgICAgICAgdGV4dCA9IFBhdGgoIi9wcm9jL21lbWlu
Zm8iKS5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAg
ICAgIHJldHVybiBOb25lCiAgICB2YWx1ZXM6IGRpY3Rbc3RyLCBpbnRdID0ge30KICAgIGZvciBs
aW5lIGluIHRleHQuc3BsaXRsaW5lcygpOgogICAgICAgIGlmICI6IiBub3QgaW4gbGluZToKICAg
ICAgICAgICAgY29udGludWUKICAgICAgICBrZXksIHJlc3QgPSBsaW5lLnNwbGl0KCI6IiwgMSkK
ICAgICAgICB0b2tlbnMgPSByZXN0LnNwbGl0KCkKICAgICAgICBpZiBub3QgdG9rZW5zOgogICAg
ICAgICAgICBjb250aW51ZQogICAgICAgIHRyeToKICAgICAgICAgICAgdmFsdWVzW2tleS5zdHJp
cCgpXSA9IGludCh0b2tlbnNbMF0pICogMTAyNAogICAgICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgog
ICAgICAgICAgICBjb250aW51ZQogICAgdG90YWwgPSB2YWx1ZXMuZ2V0KCJNZW1Ub3RhbCIpCiAg
ICBhdmFpbGFibGUgPSB2YWx1ZXMuZ2V0KCJNZW1BdmFpbGFibGUiKQogICAgaWYgbm90IHRvdGFs
IG9yIGF2YWlsYWJsZSBpcyBOb25lIG9yIHRvdGFsIDw9IDA6CiAgICAgICAgcmV0dXJuIE5vbmUK
ICAgIHVzZWQgPSBtYXgoMCwgdG90YWwgLSBhdmFpbGFibGUpCiAgICByZXR1cm4gewogICAgICAg
ICJ0b3RhbF9ieXRlcyI6IHRvdGFsLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNlZCwKICAgICAg
ICAiYXZhaWxhYmxlX2J5dGVzIjogYXZhaWxhYmxlLAogICAgICAgICJwZXJjZW50Ijogcm91bmQo
dXNlZCAvIHRvdGFsICogMTAwLjAsIDEpLAogICAgfQoKCmRlZiByZWFkX2Rpc2tfaW5mbygpIC0+
IGRpY3Rbc3RyLCBvYmplY3RdIHwgTm9uZToKICAgIHRyeToKICAgICAgICB1c2FnZSA9IHNodXRp
bC5kaXNrX3VzYWdlKCIvIikKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25l
CiAgICBwZXJjZW50ID0gcm91bmQodXNhZ2UudXNlZCAvIHVzYWdlLnRvdGFsICogMTAwLjAsIDEp
IGlmIHVzYWdlLnRvdGFsID4gMCBlbHNlIDAuMAogICAgcmV0dXJuIHsKICAgICAgICAidG90YWxf
Ynl0ZXMiOiB1c2FnZS50b3RhbCwKICAgICAgICAidXNlZF9ieXRlcyI6IHVzYWdlLnVzZWQsCiAg
ICAgICAgImZyZWVfYnl0ZXMiOiB1c2FnZS5mcmVlLAogICAgICAgICJwZXJjZW50IjogcGVyY2Vu
dCwKICAgIH0KCgpkZWYgd2ViX3N5c3RlbV9wYXlsb2FkKCkgLT4gZGljdFtzdHIsIG9iamVjdF06
CiAgICByZXR1cm4gewogICAgICAgICJzaW5nX2JveCI6IHJlYWRfc2luZ19ib3hfc3RhdHVzKCks
CiAgICAgICAgImNwdV9wZXJjZW50IjogcmVhZF9jcHVfcGVyY2VudCgpLAogICAgICAgICJtZW1v
cnkiOiByZWFkX21lbW9yeV9pbmZvKCksCiAgICAgICAgImRpc2siOiByZWFkX2Rpc2tfaW5mbygp
LAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3dfaXNvKCksCiAgICB9CgoKZGVmIHdlYl9oaXN0
b3J5X3BheWxvYWQoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sICosIGRheXM6IGludCA9
IDMwLCB1c2VybmFtZTogc3RyID0gIiIKKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIG5v
dCAxIDw9IGRheXMgPD0gREFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVM6CiAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMCwgZiJkYXlzIOW/hemhu+aYryAxIOWIsCB7REFJTFlfVVNBR0Vf
UkVURU5USU9OX0RBWVN9IOS5i+mXtOeahOaVtOaVsOOAgiIpCiAgICB0b2RheV9jbiA9IHRvZGF5
X2NuX3N0cigpCiAgICBlbmRfZGF0ZSA9IGR0LmRhdGUuZnJvbWlzb2Zvcm1hdCh0b2RheV9jbikK
ICAgIHN0YXJ0X2RhdGUgPSBlbmRfZGF0ZSAtIGR0LnRpbWVkZWx0YShkYXlzPWRheXMgLSAxKQog
ICAgc3RhcnRfc3RyID0gc3RhcnRfZGF0ZS5pc29mb3JtYXQoKQogICAgY2xlYW5lZF91c2VyID0g
dXNlcm5hbWUuc3RyaXAoKQogICAgYnlfZGF5OiBkaWN0W3N0ciwgdHVwbGVbaW50LCBpbnRdXSA9
IHt9CiAgICBpZiBjbGVhbmVkX3VzZXI6CiAgICAgICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxt
YXRjaChjbGVhbmVkX3VzZXIpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAw
LCAi55So5oi35ZCN5qC85byP5peg5pWI44CCIikKICAgICAgICB1c2VyX3JvdyA9IGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAgICAgIlNFTEVDVCBpZCBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8i
LCAoY2xlYW5lZF91c2VyLCkKICAgICAgICApLmZldGNob25lKCkKICAgICAgICBpZiB1c2VyX3Jv
dyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi55So5oi3
5LiN5a2Y5Zyo44CCIikKICAgICAgICByb3dzID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAi
IiJTRUxFQ1QgZGF5LCB1cGxvYWRfYnl0ZXMsIGRvd25sb2FkX2J5dGVzIEZST00gZGFpbHlfdXNh
Z2UKICAgICAgICAgICAgICAgV0hFUkUgdXNlcl9pZD0/IEFORCBkYXk+PT8gQU5EIGRheTw9PyIi
IiwKICAgICAgICAgICAgKHVzZXJfcm93WyJpZCJdLCBzdGFydF9zdHIsIHRvZGF5X2NuKSwKICAg
ICAgICApLmZldGNoYWxsKCkKICAgIGVsc2U6CiAgICAgICAgcm93cyA9IGNvbm4uZXhlY3V0ZSgK
ICAgICAgICAgICAgIiIiU0VMRUNUIGRheSwgQ09BTEVTQ0UoU1VNKHVwbG9hZF9ieXRlcyksIDAp
IEFTIHVwbG9hZF9ieXRlcywKICAgICAgICAgICAgICAgICAgICAgIENPQUxFU0NFKFNVTShkb3du
bG9hZF9ieXRlcyksIDApIEFTIGRvd25sb2FkX2J5dGVzCiAgICAgICAgICAgICAgIEZST00gZGFp
bHlfdXNhZ2UKICAgICAgICAgICAgICAgV0hFUkUgZGF5Pj0/IEFORCBkYXk8PT8KICAgICAgICAg
ICAgICAgR1JPVVAgQlkgZGF5IiIiLAogICAgICAgICAgICAoc3RhcnRfc3RyLCB0b2RheV9jbiks
CiAgICAgICAgKS5mZXRjaGFsbCgpCiAgICBmb3Igcm93IGluIHJvd3M6CiAgICAgICAgYnlfZGF5
W3Jvd1siZGF5Il1dID0gKGludChyb3dbInVwbG9hZF9ieXRlcyJdKSwgaW50KHJvd1siZG93bmxv
YWRfYnl0ZXMiXSkpCiAgICBzZXJpZXM6IGxpc3RbZGljdFtzdHIsIG9iamVjdF1dID0gW10KICAg
IHRvdGFsX3VwID0gMAogICAgdG90YWxfZG93biA9IDAKICAgIGZvciBvZmZzZXQgaW4gcmFuZ2Uo
ZGF5cyk6CiAgICAgICAgZGF5X3N0ciA9IChzdGFydF9kYXRlICsgZHQudGltZWRlbHRhKGRheXM9
b2Zmc2V0KSkuaXNvZm9ybWF0KCkKICAgICAgICB1cCwgZG93biA9IGJ5X2RheS5nZXQoZGF5X3N0
ciwgKDAsIDApKQogICAgICAgIHRvdGFsX3VwICs9IHVwCiAgICAgICAgdG90YWxfZG93biArPSBk
b3duCiAgICAgICAgc2VyaWVzLmFwcGVuZCh7CiAgICAgICAgICAgICJkYXkiOiBkYXlfc3RyLAog
ICAgICAgICAgICAidXBsb2FkX2J5dGVzIjogdXAsCiAgICAgICAgICAgICJkb3dubG9hZF9ieXRl
cyI6IGRvd24sCiAgICAgICAgICAgICJ1c2VkX2J5dGVzIjogdXAgKyBkb3duLAogICAgICAgIH0p
CiAgICByZXR1cm4gewogICAgICAgICJkYXlzIjogZGF5cywKICAgICAgICAidXNlcm5hbWUiOiBj
bGVhbmVkX3VzZXIsCiAgICAgICAgInRvZGF5X2NuIjogdG9kYXlfY24sCiAgICAgICAgInRvdGFs
X3VwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAgICAgICJ0b3RhbF9kb3dubG9hZF9ieXRlcyI6
IHRvdGFsX2Rvd24sCiAgICAgICAgInRvdGFsX3VzZWRfYnl0ZXMiOiB0b3RhbF91cCArIHRvdGFs
X2Rvd24sCiAgICAgICAgInNlcmllcyI6IHNlcmllcywKICAgIH0KCgpkZWYgd2ViX3VzZXJfcGF5
bG9hZCgKICAgIHJvdzogc3FsaXRlMy5Sb3csCiAgICBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJv
d10sCiAgICBtb250aGx5X3F1b3RhOiBpbnQsCiAgICBzcGVlZF9icHM6IGludCB8IE5vbmUgPSBO
b25lLAopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVz
Il0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIHF1b3RhID0gcm93WyJxdW90YV9ieXRlcyJd
CiAgICBkaXNwbGF5ID0gc3Vic2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIG1vbnRobHlf
cXVvdGEpCiAgICBhY2Nlc3Nfc3RhY2ssIGxhc3RfYWNjZXNzX3N0YWNrID0gZ2V0X3VzZXJfYWNj
ZXNzX3N0YWNrKGludChyb3dbImlkIl0pKQogICAgZGlyZWN0X2dyb3Vwc19yYXcgPSAoCiAgICAg
ICAgcm93WyJkaXJlY3RfcnVsZV9ncm91cHMiXQogICAgICAgIGlmICJkaXJlY3RfcnVsZV9ncm91
cHMiIGluIHJvdy5rZXlzKCkKICAgICAgICBlbHNlIERFRkFVTFRfVVNFUl9ESVJFQ1RfUlVMRV9H
Uk9VUFNfSlNPTgogICAgKQogICAgcmV0dXJuIHsKICAgICAgICAidXNlcm5hbWUiOiByb3dbInVz
ZXJuYW1lIl0sCiAgICAgICAgImlzX2FkbWluIjogYm9vbChyb3dbImlzX2FkbWluIl0pLAogICAg
ICAgICJlbmFibGVkIjogYm9vbChyb3dbImVuYWJsZWQiXSksCiAgICAgICAgImRpc2FibGVkX3Jl
YXNvbiI6IHJvd1siZGlzYWJsZWRfcmVhc29uIl0sCiAgICAgICAgIm5vdGUiOiByb3dbIm5vdGUi
XSwKICAgICAgICAiZXhwaXJlc19hdCI6ICIiIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlIHJvd1si
ZXhwaXJlc19hdCJdLAogICAgICAgICJzdWJfbW9kZSI6IHJvd1sic3ViX21vZGUiXSwKICAgICAg
ICAiZGlyZWN0X3J1bGVfZ3JvdXBzIjogcGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHMoZGly
ZWN0X2dyb3Vwc19yYXcpLAogICAgICAgICJhY2Nlc3Nfc3RhY2siOiBhY2Nlc3Nfc3RhY2ssCiAg
ICAgICAgImxhc3RfYWNjZXNzX3N0YWNrIjogbGFzdF9hY2Nlc3Nfc3RhY2ssCiAgICAgICAgImh5
c3RlcmlhMl9wb3J0Ijogcm93WyJwb3J0Il0sCiAgICAgICAgInR1aWNfcG9ydCI6IHJvd1sidHVp
Y19wb3J0Il0sCiAgICAgICAgInVwbG9hZF9ieXRlcyI6IHJvd1sidXBsb2FkX2J5dGVzIl0sCiAg
ICAgICAgImRvd25sb2FkX2J5dGVzIjogcm93WyJkb3dubG9hZF9ieXRlcyJdLAogICAgICAgICJ1
c2VkX2J5dGVzIjogdXNlZCwKICAgICAgICAicXVvdGFfYnl0ZXMiOiBxdW90YSwKICAgICAgICAi
cmVtYWluaW5nX2J5dGVzIjogbWF4KHF1b3RhIC0gdXNlZCwgMCkgaWYgcXVvdGEgZWxzZSAwLAog
ICAgICAgICJxdW90YV9nYiI6IHJvdW5kKHF1b3RhIC8gR0lCLCA2KSwKICAgICAgICAiZGlzcGxh
eV91c2VkX2J5dGVzIjogZGlzcGxheVsidXNlZF9ieXRlcyJdLAogICAgICAgICJkaXNwbGF5X3Rv
dGFsX2J5dGVzIjogZGlzcGxheVsidG90YWxfYnl0ZXMiXSwKICAgICAgICAiZGlzcGxheV9yZW1h
aW5pbmdfYnl0ZXMiOiBkaXNwbGF5WyJyZW1haW5pbmdfYnl0ZXMiXSwKICAgICAgICAidXNlc19z
ZXJ2ZXJfcXVvdGEiOiBkaXNwbGF5WyJ1c2VzX3NlcnZlcl9xdW90YSJdLAogICAgICAgICJzcGVl
ZF9icHMiOiBzcGVlZF9icHMsCiAgICAgICAgInN1YnNjcmlwdGlvbiI6IHVzZXJfbGluayhyb3cp
LAogICAgfQoKCmRlZiB3ZWJfdXNlcnNfcGF5bG9hZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24s
IGFkbWluOiBzcWxpdGUzLlJvdykgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICAjIFRoZSBwYWdl
IHBvbGxzIG9uY2UgYSBzZWNvbmQuIEtlZXAgY291bnRlcnMgY3VycmVudCB3aXRob3V0IHJld3Jp
dGluZwogICAgIyBldmVyeSBzdWJzY3JpcHRpb24gZmlsZSBvciBydW5uaW5nIHBvbGljeSByZWxv
YWRzLgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UsIGVuZm9yY2VfcG9saWN5
PUZhbHNlKQogICAgcm93cyA9IGFsbF91c2Vycyhjb25uKQogICAgdG90YWxfc3BlZWQsIHNwZWVk
cyA9IG1lYXN1cmVfc3BlZWRzKHJvd3MpCiAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRo
bHlfcXVvdGEoY29ubikKICAgIHRvdGFsX3VwID0gc3VtKHJvd1sidXBsb2FkX2J5dGVzIl0gZm9y
IHJvdyBpbiByb3dzKQogICAgdG90YWxfZG93biA9IHN1bShyb3dbImRvd25sb2FkX2J5dGVzIl0g
Zm9yIHJvdyBpbiByb3dzKQogICAgdG90YWxfdXNlZCA9IHRvdGFsX3VwICsgdG90YWxfZG93bgog
ICAgcmV0dXJuIHsKICAgICAgICAiYWRtaW4iOiBhZG1pblsidXNlcm5hbWUiXSwKICAgICAgICAi
cmVmcmVzaGVkX2F0Ijogbm93X2lzbygpLAogICAgICAgICJ0b2RheV9jbiI6IHRvZGF5X2NuX3N0
cigpLAogICAgICAgICJ0cmFmZmljX21vbnRoIjogY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm4p
LAogICAgICAgICJiaWxsaW5nX3Jlc2V0X2RheSI6IGJpbGxpbmdfcmVzZXRfZGF5KGNvbm4pLAog
ICAgICAgICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSI6IGF1dG9fZGlzYWJsZV9vdmVyX3F1b3Rh
KGNvbm4pLAogICAgICAgICJzZXJ2ZXJfbW9udGhseV9xdW90YV9ieXRlcyI6IG1vbnRobHlfcXVv
dGEsCiAgICAgICAgInNlcnZlcl9tb250aGx5X3F1b3RhX3RiIjogcm91bmQobW9udGhseV9xdW90
YSAvIFRJQiwgNiksCiAgICAgICAgInNlcnZlcl9tb250aGx5X3JlbWFpbmluZ19ieXRlcyI6IG1h
eChtb250aGx5X3F1b3RhIC0gdG90YWxfdXNlZCwgMCksCiAgICAgICAgInRvdGFscyI6IHsKICAg
ICAgICAgICAgInVzZXJfY291bnQiOiBsZW4ocm93cyksCiAgICAgICAgICAgICJ1cGxvYWRfYnl0
ZXMiOiB0b3RhbF91cCwKICAgICAgICAgICAgImRvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwK
ICAgICAgICAgICAgInVzZWRfYnl0ZXMiOiB0b3RhbF91c2VkLAogICAgICAgICAgICAic3BlZWRf
YnBzIjogdG90YWxfc3BlZWQsCiAgICAgICAgfSwKICAgICAgICAidXNlcnMiOiBbCiAgICAgICAg
ICAgIHdlYl91c2VyX3BheWxvYWQocm93LCByb3dzLCBtb250aGx5X3F1b3RhLCBzcGVlZHMuZ2V0
KGludChyb3dbImlkIl0pKSkKICAgICAgICAgICAgZm9yIHJvdyBpbiByb3dzCiAgICAgICAgXSwK
ICAgIH0KCgpjbGFzcyBTYlVzZXJXZWJTZXJ2ZXIoaHR0cC5zZXJ2ZXIuVGhyZWFkaW5nSFRUUFNl
cnZlcik6CiAgICBhbGxvd19yZXVzZV9hZGRyZXNzID0gVHJ1ZQogICAgZGFlbW9uX3RocmVhZHMg
PSBUcnVlCgoKY2xhc3MgQWRtaW5XZWJIYW5kbGVyKGh0dHAuc2VydmVyLkJhc2VIVFRQUmVxdWVz
dEhhbmRsZXIpOgogICAgc2VydmVyX3ZlcnNpb24gPSAic2ItdXNlci1hZG1pbiIKICAgIHN5c192
ZXJzaW9uID0gIiIKICAgIG1heF9ib2R5X2J5dGVzID0gNjU1MzYKICAgIHJvdXRlX3JlID0gcmUu
Y29tcGlsZSgKICAgICAgICByIl4vdXNlci8oW2EtZjAtOV17NjR9KS8ocGFnZXxjbGFzaC1jYW1w
dXMtZnJlZXxwcm94aWVzfGRpcmVjdC1ydWxlc3xhcGkoPzovLiopPykkIgogICAgKQoKICAgIGRl
ZiBsb2dfbWVzc2FnZShzZWxmLCBfZm9ybWF0OiBzdHIsICpfYXJnczogb2JqZWN0KSAtPiBOb25l
OgogICAgICAgICMgVVJMIHBhdGhzIGNvbnRhaW4gYWRtaW5pc3RyYXRvciBjcmVkZW50aWFscy4g
TmV2ZXIgY29weSB0aGVtIHRvIGxvZ3MuCiAgICAgICAgcmV0dXJuCgogICAgZGVmIF9zZWN1cml0
eV9oZWFkZXJzKHNlbGYpIC0+IE5vbmU6CiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ2FjaGUt
Q29udHJvbCIsICJuby1zdG9yZSwgbWF4LWFnZT0wIikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVy
KCJQcmFnbWEiLCAibm8tY2FjaGUiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlJlZmVycmVy
LVBvbGljeSIsICJuby1yZWZlcnJlciIpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiWC1Db250
ZW50LVR5cGUtT3B0aW9ucyIsICJub3NuaWZmIikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJY
LUZyYW1lLU9wdGlvbnMiLCAiREVOWSIpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigKICAgICAg
ICAgICAgIkNvbnRlbnQtU2VjdXJpdHktUG9saWN5IiwKICAgICAgICAgICAgImRlZmF1bHQtc3Jj
ICdub25lJzsgc2NyaXB0LXNyYyAndW5zYWZlLWlubGluZSc7IHN0eWxlLXNyYyAndW5zYWZlLWlu
bGluZSc7ICIKICAgICAgICAgICAgImNvbm5lY3Qtc3JjICdzZWxmJzsgaW1nLXNyYyAnc2VsZicg
ZGF0YTo7IGJhc2UtdXJpICdub25lJzsgZm9ybS1hY3Rpb24gJ3NlbGYnOyAiCiAgICAgICAgICAg
ICJmcmFtZS1hbmNlc3RvcnMgJ25vbmUnIiwKICAgICAgICApCgogICAgZGVmIF9zZW5kX2J5dGVz
KAogICAgICAgIHNlbGYsCiAgICAgICAgc3RhdHVzOiBpbnQsCiAgICAgICAgYm9keTogYnl0ZXMs
CiAgICAgICAgY29udGVudF90eXBlOiBzdHIsCiAgICAgICAgaGVhZGVyczogZGljdFtzdHIsIHN0
cl0gfCBOb25lID0gTm9uZSwKICAgICkgLT4gTm9uZToKICAgICAgICBzZWxmLnNlbmRfcmVzcG9u
c2Uoc3RhdHVzKQogICAgICAgIHNlbGYuX3NlY3VyaXR5X2hlYWRlcnMoKQogICAgICAgIHNlbGYu
c2VuZF9oZWFkZXIoIkNvbnRlbnQtVHlwZSIsIGNvbnRlbnRfdHlwZSkKICAgICAgICBmb3IgbmFt
ZSwgdmFsdWUgaW4gKGhlYWRlcnMgb3Ige30pLml0ZW1zKCk6CiAgICAgICAgICAgIHNlbGYuc2Vu
ZF9oZWFkZXIobmFtZSwgdmFsdWUpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ29udGVudC1M
ZW5ndGgiLCBzdHIobGVuKGJvZHkpKSkKICAgICAgICBzZWxmLmVuZF9oZWFkZXJzKCkKICAgICAg
ICBzZWxmLndmaWxlLndyaXRlKGJvZHkpCgogICAgZGVmIF9zZW5kX2pzb24oc2VsZiwgc3RhdHVz
OiBpbnQsIHBheWxvYWQ6IGRpY3Rbc3RyLCBvYmplY3RdKSAtPiBOb25lOgogICAgICAgIGJvZHkg
PSBqc29uLmR1bXBzKHBheWxvYWQsIGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwi
LCAiOiIpKS5lbmNvZGUoInV0Zi04IikKICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKHN0YXR1cywg
Ym9keSwgImFwcGxpY2F0aW9uL2pzb247IGNoYXJzZXQ9dXRmLTgiKQoKICAgIGRlZiBfZXJyb3Io
c2VsZiwgc3RhdHVzOiBpbnQsIG1lc3NhZ2U6IHN0cikgLT4gTm9uZToKICAgICAgICBzZWxmLl9z
ZW5kX2pzb24oc3RhdHVzLCB7ImVycm9yIjogbWVzc2FnZX0pCgogICAgZGVmIF9yb3V0ZShzZWxm
KSAtPiB0dXBsZVtzdHIsIHN0cl06CiAgICAgICAgcGF0aCA9IHVybGxpYi5wYXJzZS51cmxzcGxp
dChzZWxmLnBhdGgpLnBhdGgKICAgICAgICBtYXRjaCA9IHNlbGYucm91dGVfcmUuZnVsbG1hdGNo
KHBhdGgpCiAgICAgICAgaWYgbWF0Y2ggaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWcqOOAgiIpCiAgICAgICAgcmV0
dXJuIG1hdGNoLmdyb3VwKDEpLCBtYXRjaC5ncm91cCgyKQoKICAgIGRlZiBfYXV0aGVudGljYXRl
KHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9rZW46IHN0cikgLT4gc3FsaXRlMy5S
b3c6CiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJF
IHRva2VuPT8iLCAodG9rZW4sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHJvdyBpcyBOb25lIG9y
IG5vdCByb3dbImlzX2FkbWluIl06CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0
MDMsICLnrqHnkIblkZjku6TniYzml6DmlYjmiJbml6DmnYPorr/pl67jgIIiKQogICAgICAgIHJl
dHVybiByb3cKCiAgICBkZWYgX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oc2VsZiwgY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCB0b2tlbjogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICBy
b3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdG9rZW49PyIsICh0
b2tlbiwpKS5mZXRjaG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5vbmUgb3Igbm90IHJvd1siZW5h
YmxlZCJdOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi6K6i6ZiF5Luk
54mM5peg5pWI5oiW55So5oi35bey5YGc55So44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAg
ZGVmIF9qc29uX2JvZHkoc2VsZikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICAgICAgc2VsZi5f
cmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICByYXdfbGVuZ3RoID0gc2VsZi5oZWFkZXJz
LmdldCgiQ29udGVudC1MZW5ndGgiKQogICAgICAgIHRyeToKICAgICAgICAgICAgbGVuZ3RoID0g
aW50KHJhd19sZW5ndGggb3IgIiIpCiAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgog
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+35rGC6ZW/5bqm5peg5pWI
44CCIikgZnJvbSBleGMKICAgICAgICBpZiBsZW5ndGggPCAwIG9yIGxlbmd0aCA+IHNlbGYubWF4
X2JvZHlfYnl0ZXM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MTMsICLor7fm
sYLlhoXlrrnov4flpKfjgIIiKQogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24u
bG9hZHMoc2VsZi5yZmlsZS5yZWFkKGxlbmd0aCkpCiAgICAgICAgZXhjZXB0IChqc29uLkpTT05E
ZWNvZGVFcnJvciwgVW5pY29kZURlY29kZUVycm9yKSBhcyBleGM6CiAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MDAsICJKU09OIOWGheWuueaXoOaViOOAgiIpIGZyb20gZXhjCiAg
ICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZGF0YSwgZGljdCk6CiAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDAsICJKU09OIOmhtuWxguW/hemhu+aYr+WvueixoeOAgiIpCiAgICAg
ICAgcmV0dXJuIGRhdGEKCiAgICBkZWYgX3JlcXVpcmVfd3JpdGVfaGVhZGVycyhzZWxmKSAtPiBO
b25lOgogICAgICAgIGlmIHNlbGYuaGVhZGVycy5nZXQoIlgtU0ItQWRtaW4iKSAhPSAiMSI6CiAg
ICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLnvLrlsJHnrqHnkIbmk43kvZzn
oa7orqTmoIflpLTjgIIiKQogICAgICAgIGlmIG5vdCBzZWxmLmhlYWRlcnMuZ2V0KCJDb250ZW50
LVR5cGUiLCAiIikubG93ZXIoKS5zdGFydHN3aXRoKCJhcHBsaWNhdGlvbi9qc29uIik6CiAgICAg
ICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MTUsICLor7fmsYLlhoXlrrnlv4XpobvmmK8g
SlNPTuOAgiIpCgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5f
Y29ubmVjdGlvbihzZWxmLCB0b2tlbjogc3RyKToKICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygp
OgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNvbm46
CiAgICAgICAgICAgICAgICB5aWVsZCBjb25uLCBzZWxmLl9hdXRoZW50aWNhdGUoY29ubiwgdG9r
ZW4pCgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5fcmVhZG9u
bHlfY29ubmVjdGlvbihzZWxmLCB0b2tlbjogc3RyKToKICAgICAgICB3aXRoIGNvbnRleHRsaWIu
Y2xvc2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgIHlpZWxkIGNv
bm4sIHNlbGYuX2F1dGhlbnRpY2F0ZShjb25uLCB0b2tlbikKCiAgICBAc3RhdGljbWV0aG9kCiAg
ICBkZWYgX3F1aWV0X2NhbGwoZnVuY3Rpb24sIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJn
czogYXJncGFyc2UuTmFtZXNwYWNlLCAqZXh0cmE6IG9iamVjdCkgLT4gTm9uZToKICAgICAgICB3
aXRoIGNvbnRleHRsaWIucmVkaXJlY3Rfc3Rkb3V0KGlvLlN0cmluZ0lPKCkpOgogICAgICAgICAg
ICBmdW5jdGlvbihjb25uLCBhcmdzLCAqZXh0cmEpCgogICAgQHN0YXRpY21ldGhvZAogICAgZGVm
IF93ZWJfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHVzZXJuYW1lOiBzdHIpIC0+IHNx
bGl0ZTMuUm93OgogICAgICAgIGlmIG5vdCBVU0VSTkFNRV9SRS5mdWxsbWF0Y2godXNlcm5hbWUp
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi55So5oi35ZCN5qC85byP
5peg5pWI44CCIikKICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNl
cnMgV0hFUkUgdXNlcm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpCiAgICAgICAgaWYg
cm93IGlzIE5vbmU6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLnlKjm
iLfkuI3lrZjlnKjjgIIiKQogICAgICAgIHJldHVybiByb3cKCiAgICBkZWYgX2Rpc3BhdGNoKHNl
bGYpIC0+IE5vbmU6CiAgICAgICAgdG9rZW4sIHJlc291cmNlID0gc2VsZi5fcm91dGUoKQogICAg
ICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgaW4geyJjbGFzaC1jYW1w
dXMtZnJlZSIsICJwcm94aWVzIn06CiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAg
ICAgICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNvbm46
CiAgICAgICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlwdGlv
bihjb25uLCB0b2tlbikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJl
bmRlcj1UcnVlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAgICByb3cg
PSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgaWQ9PyIsIChyb3dbImlk
Il0sKSkuZmV0Y2hvbmUoKQogICAgICAgICAgICAgICAgICAgIGV2ZXJ5b25lID0gYWxsX3VzZXJz
KGNvbm4pCiAgICAgICAgICAgICAgICAgICAgbW9udGhseV9xdW90YSA9IHNlcnZlcl9tb250aGx5
X3F1b3RhKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgdGFyZ2V0ID0gVVNFUlNfRElSIC8gdG9r
ZW4gLyByZXNvdXJjZQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCB0YXJnZXQuaXNfZmlsZSgp
OgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi6K6i
6ZiF5paH5Lu25LiN5a2Y5Zyo77yM6K+36L+Q6KGMIHNiLXVzZXIgcmVuZGVy44CCIikKICAgICAg
ICAgICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKAogICAgICAgICAgICAgICAgICAgICAgICAy
MDAsCiAgICAgICAgICAgICAgICAgICAgICAgIHRhcmdldC5yZWFkX2J5dGVzKCksCiAgICAgICAg
ICAgICAgICAgICAgICAgICJ0ZXh0L3lhbWw7IGNoYXJzZXQ9dXRmLTgiLAogICAgICAgICAgICAg
ICAgICAgICAgICB7CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAiU3Vic2NyaXB0aW9uLVVz
ZXJpbmZvIjogc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcigKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICByb3csIGV2ZXJ5b25lLCBtb250aGx5X3F1b3RhCiAgICAgICAgICAgICAg
ICAgICAgICAgICAgICApLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIlByb2ZpbGUtVXBk
YXRlLUludGVydmFsIjogIjEiLAogICAgICAgICAgICAgICAgICAgICAgICB9LAogICAgICAgICAg
ICAgICAgICAgICkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9
PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gImRpcmVjdC1ydWxlcyI6CiAgICAgICAgICAgIHdpdGgg
Y29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3RfcmVhZG9ubHkoKSkgYXMgY29ubjoKICAgICAgICAg
ICAgICAgIHJvdyA9IHNlbGYuX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oY29ubiwgdG9rZW4p
CiAgICAgICAgICAgICAgICB5YW1sX2JvZHkgPSByZW5kZXJfdXNlcl9kaXJlY3RfcnVsZXNfeWFt
bChjb25uLCByb3cpLmVuY29kZSgidXRmLTgiKQogICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVz
KDIwMCwgeWFtbF9ib2R5LCAidGV4dC95YW1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAg
cmV0dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0g
InBhZ2UiOgogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24odG9rZW4pOgog
ICAgICAgICAgICAgICAgaWYgbm90IEFETUlOX1BBR0VfUEFUSC5pc19maWxlKCk6CiAgICAgICAg
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDUwMywgIueuoeeQhuWRmOmhtemdouWw
muacquWuieijheOAgiIpCiAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKDIwMCwgQURN
SU5fUEFHRV9QQVRILnJlYWRfYnl0ZXMoKSwgInRleHQvaHRtbDsgY2hhcnNldD11dGYtOCIpCiAg
ICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3N5c3RlbSIgYW5k
IHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFk
b25seV9jb25uZWN0aW9uKHRva2VuKToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSB3ZWJfc3lz
dGVtX3BheWxvYWQoKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQog
ICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9oaXN0b3J5IiBh
bmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAgICBwYXJhbXMgPSB1cmxsaWIucGFy
c2UucGFyc2VfcXMoCiAgICAgICAgICAgICAgICB1cmxsaWIucGFyc2UudXJsc3BsaXQoc2VsZi5w
YXRoKS5xdWVyeSwga2VlcF9ibGFua192YWx1ZXM9VHJ1ZQogICAgICAgICAgICApCiAgICAgICAg
ICAgIHJhd19kYXlzID0gcGFyYW1zLmdldCgiZGF5cyIsIFsiMzAiXSlbMF0uc3RyaXAoKQogICAg
ICAgICAgICBpZiBub3QgcmF3X2RheXM6CiAgICAgICAgICAgICAgICBkYXlzID0gMzAKICAgICAg
ICAgICAgZWxpZiByYXdfZGF5cy5pc2RpZ2l0KCk6CiAgICAgICAgICAgICAgICBkYXlzID0gaW50
KHJhd19kYXlzKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKAogICAgICAgICAgICAgICAgICAgIDQwMCwgZiJkYXlzIOW/hemhu+aYryAxIOWI
sCB7REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVN9IOS5i+mXtOeahOaVtOaVsOOAgiIKICAgICAg
ICAgICAgICAgICkKICAgICAgICAgICAgdXNlcm5hbWUgPSBwYXJhbXMuZ2V0KCJ1c2VybmFtZSIs
IFsiIl0pWzBdCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29ubmVjdGlv
bih0b2tlbikgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gd2Vi
X2hpc3RvcnlfcGF5bG9hZChjb25uLCBkYXlzPWRheXMsIHVzZXJuYW1lPXVzZXJuYW1lKQogICAg
ICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4K
CiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9kaXJlY3QtcnVsZXMiIGFuZCBzZWxmLmNvbW1h
bmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29ubmVj
dGlvbih0b2tlbikgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0g
ZGlyZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNv
bigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9
PSAiYXBpL2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUFVUIjoKICAgICAgICAg
ICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5f
Y29ubmVjdGlvbih0b2tlbikgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBwYXls
b2FkID0gc2F2ZV9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4sIGRhdGEpCiAgICAgICAgICAgIHNl
bGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBp
ZiByZXNvdXJjZSA9PSAiYXBpL3VzZXJzIiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAg
ICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24odG9rZW4pIGFzIChjb25uLCBhZG1p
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
IHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbih0b2tlbikgYXMgKGNvbm4sIF9hZG1pbik6CiAg
ICAgICAgICAgICAgICBpZiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAxIEZST00gdXNlcnMgV0hFUkUg
dXNlcm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpOgogICAgICAgICAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDksICLnlKjmiLflt7LlrZjlnKjjgIIiKQogICAgICAg
ICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbCgKICAgICAgICAgICAgICAgICAgICBjbWRfYWRkLAog
ICAgICAgICAgICAgICAgICAgIGNvbm4sCiAgICAgICAgICAgICAgICAgICAgYXJncGFyc2UuTmFt
ZXNwYWNlKAogICAgICAgICAgICAgICAgICAgICAgICB1c2VybmFtZT11c2VybmFtZSwKICAgICAg
ICAgICAgICAgICAgICAgICAgcXVvdGFfZ2I9c3RyKHF1b3RhX2diKSwKICAgICAgICAgICAgICAg
ICAgICAgICAgbm90ZT1ub3RlLAogICAgICAgICAgICAgICAgICAgICAgICBleHBpcmVzX2F0PWV4
cGlyZXNfYXQsCiAgICAgICAgICAgICAgICAgICAgICAgIHN1Yl9tb2RlPXN1Yl9tb2RlLAogICAg
ICAgICAgICAgICAgICAgICksCiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgIHNlbGYuX3Nl
bmRfanNvbigyMDEsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlm
IHJlc291cmNlID09ICJhcGkvc2VydmVyLXF1b3RhIiBhbmQgc2VsZi5jb21tYW5kID09ICJQQVRD
SCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICBoYXNf
cXVvdGEgPSAicXVvdGFfdGIiIGluIGRhdGEKICAgICAgICAgICAgaGFzX3Jlc2V0X2RheSA9ICJi
aWxsaW5nX3Jlc2V0X2RheSIgaW4gZGF0YQogICAgICAgICAgICBoYXNfYXV0b19kaXNhYmxlID0g
ImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIiBpbiBkYXRhCiAgICAgICAgICAgIGlmIG5vdCAoaGFz
X3F1b3RhIG9yIGhhc19yZXNldF9kYXkgb3IgaGFzX2F1dG9fZGlzYWJsZSk6CiAgICAgICAgICAg
ICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b5LiA5Liq5pyJ
5pWI55qE5pyN5Yqh5Zmo6YWN6aKd5oiW6LSm5Y2V6K6+572u5a2X5q6144CCIikKICAgICAgICAg
ICAgcXVvdGFfYnl0ZXM6IGludCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlmIGhhc19xdW90
YToKICAgICAgICAgICAgICAgIHF1b3RhX3RiID0gZGF0YS5nZXQoInF1b3RhX3RiIikKICAgICAg
ICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfdGIsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNl
KHF1b3RhX3RiLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMCwgIuacjeWKoeWZqOaciOa1gemHj+W/hemhu+aYr+aVsOWtl++8
jOWNleS9jeS4uiBUQuOAgiIpCiAgICAgICAgICAgICAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3Nl
cnZlcl9xdW90YV90YihzdHIocXVvdGFfdGIpKQogICAgICAgICAgICByZXNldF9kYXk6IGludCB8
IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlmIGhhc19yZXNldF9kYXk6CiAgICAgICAgICAgICAg
ICByZXNldF9kYXkgPSBwYXJzZV9iaWxsaW5nX3Jlc2V0X2RheShkYXRhLmdldCgiYmlsbGluZ19y
ZXNldF9kYXkiKSkKICAgICAgICAgICAgYXV0b19kaXNhYmxlOiBib29sIHwgTm9uZSA9IE5vbmUK
ICAgICAgICAgICAgaWYgaGFzX2F1dG9fZGlzYWJsZToKICAgICAgICAgICAgICAgIHJhd19hdXRv
ID0gZGF0YS5nZXQoImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIikKICAgICAgICAgICAgICAgIGlm
IG5vdCBpc2luc3RhbmNlKHJhd19hdXRvLCBib29sKToKICAgICAgICAgICAgICAgICAgICByYWlz
ZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEg5b+F6aG75piv
5biD5bCU5YC844CCIikKICAgICAgICAgICAgICAgIGF1dG9fZGlzYWJsZSA9IHJhd19hdXRvCiAg
ICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbih0b2tlbikgYXMgKGNvbm4sIF9h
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
aW5fY29ubmVjdGlvbih0b2tlbikgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBy
b3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIHJv
d1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAzLCAi5LiN6IO95Zyo572R6aG15Lit6YeN572u566h55CG5ZGY5Yet5o2u44CCIikKICAgICAg
ICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZvcmNlX3BvbGlj
eT1GYWxzZSkKICAgICAgICAgICAgICAgIG5ld190b2tlbiA9IHNlY3JldHMudG9rZW5faGV4KDMy
KQogICAgICAgICAgICAgICAgbmV3X3Bhc3N3b3JkID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAg
ICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgIlVQREFURSB1
c2VycyBTRVQgdG9rZW49PywgcGFzc3dvcmQ9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAog
ICAgICAgICAgICAgICAgICAgIChuZXdfdG9rZW4sIG5ld19wYXNzd29yZCwgbm93X2lzbygpLCBy
b3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQo
KQogICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgICAgICAgICAgdXBk
YXRlZF9yb3cgPSBnZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIHN1YnNj
cmlwdGlvbiA9IHVzZXJfbGluayh1cGRhdGVkX3JvdykKICAgICAgICAgICAgc2VsZi5fc2VuZF9q
c29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAic3Vic2NyaXB0aW9u
Ijogc3Vic2NyaXB0aW9ufSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUu
ZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvZGlyZWN0LXJ1bGVzIiwgcmVzb3VyY2UpCiAg
ICAgICAgaWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICB1
c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAg
ICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgZ3JvdXBzID0gdmFsaWRhdGVf
ZGlyZWN0X3J1bGVfZ3JvdXBzX2lucHV0KGRhdGEuZ2V0KCJncm91cHMiKSkKICAgICAgICAgICAg
d2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKHRva2VuKSBhcyAoY29ubiwgX2FkbWluKToKICAg
ICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAg
ICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMg
U0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0/LCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAg
ICAgICAgICAgICAgICAgKGpzb24uZHVtcHMoZ3JvdXBzLCBzZXBhcmF0b3JzPSgiLCIsICI6Iikp
LCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgICAg
ICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBU
cnVlLCAidXNlcm5hbWUiOiB1c2VybmFtZSwgImRpcmVjdF9ydWxlX2dyb3VwcyI6IGdyb3Vwc30p
CiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9IHJlLmZ1bGxtYXRjaChyImFwaS91
c2Vycy8oW14vXSspLyhxdW90YXxzdGF0dXN8cHJvZmlsZSkiLCByZXNvdXJjZSkKICAgICAgICBp
ZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQQVRDSCI6CiAgICAgICAgICAgIHVzZXJuYW1l
ID0gdXJsbGliLnBhcnNlLnVucXVvdGUobWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIG9wZXJh
dGlvbiA9IG1hdGNoLmdyb3VwKDIpCiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHko
KQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24odG9rZW4pIGFzIChjb25u
LCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNl
cm5hbWUpCiAgICAgICAgICAgICAgICBpZiBvcGVyYXRpb24gPT0gInF1b3RhIjoKICAgICAgICAg
ICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgICAg
ICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVv
dGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWNleS9
jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfcXVv
dGEsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFtZT11c2VybmFtZSwgcXVvdGFfZ2I9
c3RyKHF1b3RhX2diKSkpCiAgICAgICAgICAgICAgICBlbGlmIG9wZXJhdGlvbiA9PSAic3RhdHVz
IjoKICAgICAgICAgICAgICAgICAgICBlbmFibGVkID0gZGF0YS5nZXQoImVuYWJsZWQiKQogICAg
ICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVuYWJsZWQsIGJvb2wpOgogICAgICAg
ICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiZW5hYmxlZCDlv4Xp
obvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4i
XToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuS4
jeiDveWcqOe9kemhteS4reWBnOeUqOeuoeeQhuWRmOOAgiIpCiAgICAgICAgICAgICAgICAgICAg
c2VsZi5fcXVpZXRfY2FsbChjbWRfdG9nZ2xlLCBjb25uLCBhcmdwYXJzZS5OYW1lc3BhY2UodXNl
cm5hbWU9dXNlcm5hbWUpLCBlbmFibGVkKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAg
ICAgICAgICAgICB1cGRhdGVzOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHt9CiAgICAgICAgICAgICAg
ICAgICAgaWYgInF1b3RhX2diIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICBxdW90
YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIGlz
aW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3Ry
LCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC
44CCIikKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sicXVvdGFfYnl0ZXMiXSA9IHBh
cnNlX3F1b3RhX2diKHN0cihxdW90YV9nYikpCiAgICAgICAgICAgICAgICAgICAgaWYgIm5vdGUi
IGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbIm5vdGUiXSA9IHBhcnNl
X25vdGUoZGF0YS5nZXQoIm5vdGUiKSkKICAgICAgICAgICAgICAgICAgICBpZiAiZXhwaXJlc19h
dCIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1siZXhwaXJlc19hdCJd
ID0gIiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgcGFyc2VfZXhwaXJlc19hdChkYXRhLmdldCgi
ZXhwaXJlc19hdCIpKQogICAgICAgICAgICAgICAgICAgIGlmICJzdWJfbW9kZSIgaW4gZGF0YToK
ICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sic3ViX21vZGUiXSA9IHBhcnNlX3N1Yl9t
b2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIpKQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCB1cGRh
dGVzOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi
6K+36Iez5bCR5o+Q5L6b5LiA5Liq6KaB5L+u5pS555qE55So5oi35bGe5oCn44CCIikKICAgICAg
ICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwgZW5mb3JjZV9w
b2xpY3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sidXBkYXRlZF9hdCJdID0g
bm93X2lzbygpCiAgICAgICAgICAgICAgICAgICAgYXNzaWdubWVudHMgPSAiLCAiLmpvaW4oZiJ7
Y29sfT0/IiBmb3IgY29sIGluIHVwZGF0ZXMpCiAgICAgICAgICAgICAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAgICAgICAgICAgICBmIlVQREFURSB1c2VycyBTRVQge2Fzc2lnbm1l
bnRzfSBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAgICAgICAgKCp1cGRhdGVzLnZhbHVl
cygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgICAg
ICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCA9IGdldF91c2VyKGNv
bm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgICAgIHJlY292ZXJlZCA9IG1heWJlX3JlY292
ZXJfdXNlcihjb25uLCB1cGRhdGVkKQogICAgICAgICAgICAgICAgICAgIGlmIHJlY292ZXJlZDoK
ICAgICAgICAgICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgICAgICAg
ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAgIHBvbGljeV9jaGFuZ2VkLCByZW1v
dmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAgICAgICAgICAg
ICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgYXBw
bHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkKICAg
ICAgICAgICAgICAgICAgICAgICAgZWxpZiBhbnkoayBpbiB1cGRhdGVzIGZvciBrIGluICgicXVv
dGFfYnl0ZXMiLCAiZXhwaXJlc19hdCIsICJzdWJfbW9kZSIpKToKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3Nl
bmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1h
dGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykiLCByZXNvdXJjZSkKICAgICAg
ICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJERUxFVEUiOgogICAgICAgICAgICBzZWxm
Ll9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAgICAgICB1c2VybmFtZSA9IHVybGxpYi5w
YXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWlu
X2Nvbm5lY3Rpb24odG9rZW4pIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93
ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiByb3db
ImlzX2FkbWluIl06CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MywgIuS4jeiDveWIoOmZpOW9k+WJjeeuoeeQhuWRmOOAgiIpCiAgICAgICAgICAgICAgICBzZWxm
Ll9xdWlldF9jYWxsKGNtZF9kZWxldGUsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFt
ZT11c2VybmFtZSwgeWVzPVRydWUpKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7
Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDA0LCAi6aG16Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikKCiAgICBkZWYgX2hhbmRs
ZShzZWxmKSAtPiBOb25lOgogICAgICAgIHRyeToKICAgICAgICAgICAgc2VsZi5fZGlzcGF0Y2go
KQogICAgICAgIGV4Y2VwdCBXZWJSZXF1ZXN0RXJyb3IgYXMgZXhjOgogICAgICAgICAgICBzZWxm
Ll9lcnJvcihleGMuc3RhdHVzLCBzdHIoZXhjKSkKICAgICAgICBleGNlcHQgTWFuYWdlckVycm9y
IGFzIGV4YzoKICAgICAgICAgICAgc2VsZi5fZXJyb3IoNDAwLCBzdHIoZXhjKSkKICAgICAgICBl
eGNlcHQgKE9TRXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vycm9y
KToKICAgICAgICAgICAgc2VsZi5fZXJyb3IoNTAwLCAi5pyN5Yqh5Zmo5aSE55CG6K+35rGC5aSx
6LSl44CC6K+35p+l55yLIHNiLXVzZXItd2ViIOacjeWKoeaXpeW/l+OAgiIpCgogICAgZG9fR0VU
ID0gX2hhbmRsZQogICAgZG9fUE9TVCA9IF9oYW5kbGUKICAgIGRvX1BVVCA9IF9oYW5kbGUKICAg
IGRvX1BBVENIID0gX2hhbmRsZQogICAgZG9fREVMRVRFID0gX2hhbmRsZQoKCmRlZiBjcmVhdGVf
d2ViX3NlcnZlcihwb3J0OiBpbnQgPSBXRUJfUE9SVCwgaG9zdDogc3RyID0gV0VCX0hPU1QpIC0+
IFNiVXNlcldlYlNlcnZlcjoKICAgIHJldHVybiBTYlVzZXJXZWJTZXJ2ZXIoKGhvc3QsIHBvcnQp
LCBBZG1pbldlYkhhbmRsZXIpCgoKZGVmIGNtZF93ZWIoYXJnczogYXJncGFyc2UuTmFtZXNwYWNl
KSAtPiBOb25lOgogICAgaWYgbm90IDEgPD0gYXJncy5wb3J0IDw9IDY1NTM1OgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi572R6aG15pyN5Yqh56uv5Y+j5b+F6aG75ZyoIDEtNjU1MzUg5LmL
6Ze044CCIikKICAgIGlmIG5vdCBBRE1JTl9QQUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcihmIueuoeeQhuWRmOmhtemdouaWh+S7tuS4jeWtmOWcqO+8mntBRE1J
Tl9QQUdFX1BBVEh9IikKICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSk6CiAg
ICAgICAgcGFzcwogICAgc2VydmVyID0gY3JlYXRlX3dlYl9zZXJ2ZXIoYXJncy5wb3J0KQogICAg
cHJpbnQoZiLnrqHnkIblkZjnvZHpobXmnI3liqHmraPlnKjnm5HlkKwge1dFQl9IT1NUfTp7YXJn
cy5wb3J0fSIsIGZsdXNoPVRydWUpCiAgICB0cnk6CiAgICAgICAgc2VydmVyLnNlcnZlX2ZvcmV2
ZXIocG9sbF9pbnRlcnZhbD0wLjUpCiAgICBleGNlcHQgS2V5Ym9hcmRJbnRlcnJ1cHQ6CiAgICAg
ICAgcGFzcwogICAgZmluYWxseToKICAgICAgICBzZXJ2ZXIuc2VydmVyX2Nsb3NlKCkKCgpkZWYg
YnVpbGRfcGFyc2VyKCkgLT4gYXJncGFyc2UuQXJndW1lbnRQYXJzZXI6CiAgICBwYXJzZXIgPSBh
cmdwYXJzZS5Bcmd1bWVudFBhcnNlcihwcm9nPSJzYi11c2VyIiwgZGVzY3JpcHRpb249InNpbmct
Ym94IEh5c3RlcmlhMi9UVUlDIOWkmueUqOaIt+S4jua1gemHj+euoeeQhiIpCiAgICBzdWIgPSBw
YXJzZXIuYWRkX3N1YnBhcnNlcnMoZGVzdD0iY29tbWFuZCIsIHJlcXVpcmVkPVRydWUpCiAgICBz
dWIuYWRkX3BhcnNlcigiaW5pdCIsIGhlbHA9IuWIneWni+WMluaVsOaNruW6k+S4juiuoeaVsOin
hOWImSIpCiAgICBhZGQgPSBzdWIuYWRkX3BhcnNlcigiYWRkIiwgaGVscD0i5Yib5bu655So5oi3
77yb56ys5LiA5Liq55So5oi36Ieq5Yqo5oiQ5Li6566h55CG5ZGYIikKICAgIGFkZC5hZGRfYXJn
dW1lbnQoInVzZXJuYW1lIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInF1b3RhX2diIiwgaGVscD0i
5rWB6YeP6aKd5bqm77yM5Y2V5L2NIEdC77ybMCDooajnpLrkuI3pmZDph48iKQogICAgc3ViLmFk
ZF9wYXJzZXIoImxpc3QiLCBoZWxwPSLliJflh7rlhajpg6jnlKjmiLflkozmgLvmtYHph48iKQog
ICAgc2hvdyA9IHN1Yi5hZGRfcGFyc2VyKCJzaG93IiwgaGVscD0i5p+l55yL55So5oi344CB5a+G
56CB5ZKM6K6i6ZiFIFVSTCIpCiAgICBzaG93LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAg
cXVvdGEgPSBzdWIuYWRkX3BhcnNlcigicXVvdGEiLCBoZWxwPSLkv67mlLnnlKjmiLfmtYHph4/p
op3luqYiKQogICAgcXVvdGEuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YS5hZGRf
YXJndW1lbnQoInF1b3RhX2diIikKICAgIHJlc2V0ID0gc3ViLmFkZF9wYXJzZXIoInJlc2V0Iiwg
aGVscD0i5riF6Zu255So5oi357Sv6K6h5rWB6YePIikKICAgIHJlc2V0LmFkZF9hcmd1bWVudCgi
dXNlcm5hbWUiKQogICAgZW5hYmxlID0gc3ViLmFkZF9wYXJzZXIoImVuYWJsZSIsIGhlbHA9IuWQ
r+eUqOeUqOaItyIpCiAgICBlbmFibGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkaXNh
YmxlID0gc3ViLmFkZF9wYXJzZXIoImRpc2FibGUiLCBoZWxwPSLlgZznlKjnlKjmiLciKQogICAg
ZGlzYWJsZS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGRlbGV0ZSA9IHN1Yi5hZGRfcGFy
c2VyKCJkZWxldGUiLCBoZWxwPSLliKDpmaTnlKjmiLciKQogICAgZGVsZXRlLmFkZF9hcmd1bWVu
dCgidXNlcm5hbWUiKQogICAgZGVsZXRlLmFkZF9hcmd1bWVudCgiLS15ZXMiLCBhY3Rpb249InN0
b3JlX3RydWUiKQogICAgcm90YXRlX3Rva2VuID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS10b2tl
biIsIGhlbHA9Iui9ruaNouiuoumYhSBVUkwiKQogICAgcm90YXRlX3Rva2VuLmFkZF9hcmd1bWVu
dCgidXNlcm5hbWUiKQogICAgcm90YXRlX3Bhc3N3b3JkID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0
ZS1wYXNzd29yZCIsIGhlbHA9Iui9ruaNoiBIeXN0ZXJpYTIvVFVJQyDlr4bnoIEiKQogICAgcm90
YXRlX3Bhc3N3b3JkLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgc3ViLmFkZF9wYXJzZXIo
ImNvbGxlY3QiLCBoZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoImNs
ZWFudXAiLCBoZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoInJlbmRl
ciIsIGhlbHA9IumHjeW7uuWFqOmDqOeUqOaIt+mFjee9riIpCiAgICB3ZWIgPSBzdWIuYWRkX3Bh
cnNlcigid2ViIiwgaGVscD0i6L+Q6KGM5LuF6ZmQ5pys5py66K6/6Zeu55qE566h55CG5ZGY572R
6aG15ZCO56uvIikKICAgIHdlYi5hZGRfYXJndW1lbnQoIi0tcG9ydCIsIHR5cGU9aW50LCBkZWZh
dWx0PVdFQl9QT1JUKQogICAgcmV0dXJuIHBhcnNlcgoKCmRlZiBtYWluKCkgLT4gaW50OgogICAg
b3MudW1hc2soMG8wNzcpCiAgICBwYXJzZXIgPSBidWlsZF9wYXJzZXIoKQogICAgYXJncyA9IHBh
cnNlci5wYXJzZV9hcmdzKCkKICAgIHRyeToKICAgICAgICBpZiBhcmdzLmNvbW1hbmQgPT0gIndl
YiI6CiAgICAgICAgICAgIGNtZF93ZWIoYXJncykKICAgICAgICAgICAgcmV0dXJuIDAKICAgICAg
ICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICB3aXRoIGNvbm5lY3QoKSBhcyBjb25u
OgogICAgICAgICAgICAgICAgaGFuZGxlcnMgPSB7CiAgICAgICAgICAgICAgICAgICAgImluaXQi
OiBjbWRfaW5pdCwKICAgICAgICAgICAgICAgICAgICAiYWRkIjogY21kX2FkZCwKICAgICAgICAg
ICAgICAgICAgICAibGlzdCI6IGNtZF9saXN0LAogICAgICAgICAgICAgICAgICAgICJzaG93Ijog
Y21kX3Nob3csCiAgICAgICAgICAgICAgICAgICAgInF1b3RhIjogY21kX3F1b3RhLAogICAgICAg
ICAgICAgICAgICAgICJyZXNldCI6IGNtZF9yZXNldCwKICAgICAgICAgICAgICAgICAgICAiZW5h
YmxlIjogbGFtYmRhIGMsIGE6IGNtZF90b2dnbGUoYywgYSwgVHJ1ZSksCiAgICAgICAgICAgICAg
ICAgICAgImRpc2FibGUiOiBsYW1iZGEgYywgYTogY21kX3RvZ2dsZShjLCBhLCBGYWxzZSksCiAg
ICAgICAgICAgICAgICAgICAgImRlbGV0ZSI6IGNtZF9kZWxldGUsCiAgICAgICAgICAgICAgICAg
ICAgInJvdGF0ZS10b2tlbiI6IGxhbWJkYSBjLCBhOiBjbWRfcm90YXRlKGMsIGEsICJ0b2tlbiIp
LAogICAgICAgICAgICAgICAgICAgICJyb3RhdGUtcGFzc3dvcmQiOiBsYW1iZGEgYywgYTogY21k
X3JvdGF0ZShjLCBhLCAicGFzc3dvcmQiKSwKICAgICAgICAgICAgICAgICAgICAiY29sbGVjdCI6
IGNtZF9jb2xsZWN0LAogICAgICAgICAgICAgICAgICAgICJjbGVhbnVwIjogY21kX2NsZWFudXAs
CiAgICAgICAgICAgICAgICAgICAgInJlbmRlciI6IGNtZF9yZW5kZXIsCiAgICAgICAgICAgICAg
ICB9CiAgICAgICAgICAgICAgICBoYW5kbGVyc1thcmdzLmNvbW1hbmRdKGNvbm4sIGFyZ3MpCiAg
ICAgICAgcmV0dXJuIDAKICAgIGV4Y2VwdCAoTWFuYWdlckVycm9yLCBPU0Vycm9yLCBzcWxpdGUz
LkVycm9yLCBzdWJwcm9jZXNzLlN1YnByb2Nlc3NFcnJvcikgYXMgZXhjOgogICAgICAgIHByaW50
KGYi6ZSZ6K+v77yae2V4Y30iLCBmaWxlPXN5cy5zdGRlcnIpCiAgICAgICAgcmV0dXJuIDEKCgpp
ZiBfX25hbWVfXyA9PSAiX19tYWluX18iOgogICAgcmFpc2UgU3lzdGVtRXhpdChtYWluKCkpCg==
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
dHlsZT0ibWFyZ2luLXRvcDozcHgiPlZQUyDoh6rmiZjnrqEgcnVsZS1wcm92aWRlciDCtyBDbGFz
aCBWZXJnZSDmr48gNSDliIbpkp/oh6rliqjng63mm7TmlrDvvIzml6DpnIDph43lr7zorqLpmIU8
L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2Fw
OjhweDthbGlnbi1pdGVtczpjZW50ZXI7ZmxleC13cmFwOndyYXAiPgogICAgICAgICAgPGlucHV0
IHR5cGU9ImZpbGUiIGlkPSJkci1maWxlLWlucHV0IiBhY2NlcHQ9Ii55YW1sLC55bWwsLmNzdiwu
anNvbiIgaGlkZGVuPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0
b24iIGlkPSJkci1pbXBvcnQtYnRuIj7lr7zlhaXop4TliJk8L2J1dHRvbj4KICAgICAgICAgIDxi
dXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZHItZXhwb3J0LWNzdi1idG4i
PuWvvOWHuiBDU1Y8L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlw
ZT0iYnV0dG9uIiBpZD0iZHItZXhwb3J0LWpzb24tYnRuIj7lr7zlh7ogSlNPTjwvYnV0dG9uPgog
ICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLXNwbGl0
Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1uYXYiIGlkPSJydWxlcy1uYXYiPgogICAgICAg
ICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJwYWRkaW5nOjEycHgiPuato+WcqOWKoOi9veeb
tOi/nuinhOWImeKApjwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InJ1
bGVzLWRldGFpbCIgaWQ9InJ1bGVzLWRldGFpbCI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1
YiI+6K+36YCJ5oup5bem5L6n5YiG57uE5p+l55yL5piO57uGPC9kaXY+CiAgICAgICAgPC9kaXY+
CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDM6IEJJTExJTkcgJiBT
RVRUSU5HUyAtLT4KICAgIDxzZWN0aW9uIGNsYXNzPSJ2aWV3IiBpZD0idGFiLXNldHRpbmdzIj4K
ICAgICAgPGZvcm0gY2xhc3M9ImNhcmQtcGFuZWwiIGlkPSJzZXR0aW5ncy1mb3JtIiBzdHlsZT0i
bWF4LXdpZHRoOjU2MHB4O2Rpc3BsYXk6Z3JpZDtnYXA6MTZweCI+CiAgICAgICAgPGRpdj4KICAg
ICAgICAgIDxoMiBzdHlsZT0ibWFyZ2luOjA7Zm9udC1zaXplOjE3cHgiPui0puWNleWRqOacn+S4
jui2hemineetlueVpTwvaDI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1h
cmdpbi10b3A6NHB4Ij7nu5/kuIDmjInljJfkuqzml7bpl7TvvIhVVEMrOO+8ieaJp+ihjO+8m+S/
ruaUuei0puWNleaXpeS4jeS8mua4hembtuW9k+WJjeWRqOacn+W3sueUqOa1gemHjzwvZGl2Pgog
ICAgICAgIDwvZGl2PgoKICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICA8bGFi
ZWwgZm9yPSJzZXQtcXVvdGEtdGIiPuacjeWKoeWZqOaciOa1gemHj+S4iumZkO+8iFRC77yJPC9s
YWJlbD4KICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJzZXQtcXVvdGEtdGIiIHR5
cGU9Im51bWJlciIgbWluPSIwLjAxIiBzdGVwPSIwLjAxIiB2YWx1ZT0iNCIgaW5wdXRtb2RlPSJk
ZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPuaJgOacieS4jemZ
kOmineeUqOaIt+S4jueuoeeQhuWRmOWFseS6q+atpOaciOa1gemHj+axoO+8jOS/ruaUueWQjuer
i+WNs+abtOaWsOaOp+WItuWPsOS4juiuoumYhei/m+W6puadoeOAgjwvZGl2PgogICAgICAgIDwv
ZGl2PgoKICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICA8bGFiZWwgZm9yPSJz
ZXQtcmVzZXQtZGF5Ij7mr4/mnIjotKbljZXph43nva7ml6XvvIgx4oCTMzHvvIzljJfkuqzml7bp
l7QgVVRDKzjvvIk8L2xhYmVsPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNl
dC1yZXNldC1kYXkiIHR5cGU9Im51bWJlciIgbWluPSIxIiBtYXg9IjMxIiBzdGVwPSIxIiB2YWx1
ZT0iMSIgaW5wdXRtb2RlPSJudW1lcmljIiByZXF1aXJlZD4KICAgICAgICAgIDxkaXYgY2xhc3M9
ImhlbHAiPumBhyAyIOaciOaIluWwj+aciOiHquWKqOaMieW9k+aciOacgOWQjuS4gOWkqeWkhOeQ
hu+8m+S/ruaUuei0puWNleaXpeS4jeS8mua4hembtuW9k+WJjeWRqOacn+W3sueUqOa1gemHj++8
jOaWsOmHjee9ruaXpeS7juS4i+S4quWRqOacn+eUn+aViOOAgjwvZGl2PgogICAgICAgIDwvZGl2
PgoKICAgICAgICA8ZGl2IGNsYXNzPSJzd2l0Y2gtcm93Ij4KICAgICAgICAgIDxkaXY+CiAgICAg
ICAgICAgIDxkaXYgc3R5bGU9ImZvbnQtc2l6ZToxM3B4O2ZvbnQtd2VpZ2h0OjYwMCI+6LaF6aKd
6Ieq5Yqo5YGc55So5pmu6YCa55So5oi3PC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYt
c3ViIj7mr48gMzAg56eS5qOA5p+l5LiA5qyh77yb5byA5ZCv5ZCO5pmu6YCa55So5oi36LaF6aKd
6Ieq5Yqo5YGc55So77yM5LiL5Liq6LSm5Y2V5pel6Ieq5Yqo5oGi5aSN77yI566h55CG5ZGY5LiN
5Y+X5b2x5ZON77yJPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxidXR0b24gY2xh
c3M9InN3aXRjaCIgdHlwZT0iYnV0dG9uIiBpZD0ic2V0LWF1dG8tZGlzYWJsZSIgcm9sZT0ic3dp
dGNoIiBhcmlhLWNoZWNrZWQ9ImZhbHNlIiBhcmlhLWxhYmVsPSLotoXpop3oh6rliqjlgZznlKjm
ma7pgJrnlKjmiLciPjwvYnV0dG9uPgogICAgICAgIDwvZGl2PgoKICAgICAgICA8ZGl2IHN0eWxl
PSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2p1c3RpZnktY29udGVudDpzcGFjZS1i
ZXR3ZWVuO2dhcDoxMnB4Ij4KICAgICAgICAgIDxzcGFuIGNsYXNzPSJ2LXN1YiIgaWQ9InNldHRp
bmdzLWN5Y2xlLW5vdGUiPuW9k+WJjei0puWNleWRqOacn++8muKAlDwvc3Bhbj4KICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJzZXR0aW5ncy1z
dWJtaXQiPuS/neWtmOiuvue9rjwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Zvcm0+
CiAgICA8L3NlY3Rpb24+CiAgPC9kaXY+CgogIDwhLS0gUmlnaHQgU2xpZGUtb3ZlciBNYW5hZ2Ug
RHJhd2VyIC0tPgogIDxkaXYgY2xhc3M9ImRyYXdlci1tYXNrIiBpZD0iZHJhd2VyLW1hc2siPjwv
ZGl2PgogIDxhc2lkZSBjbGFzcz0iZHJhd2VyIiBpZD0iZHJhd2VyIiBhcmlhLWxhYmVsPSLnrqHn
kIbnlKjmiLciIGFyaWEtaGlkZGVuPSJ0cnVlIj4KICAgIDxkaXYgY2xhc3M9ImRyYXdlci1oZWFk
Ij4KICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgIDxzdHJvbmcgc3R5bGU9
ImZvbnQtc2l6ZToxN3B4O3dvcmQtYnJlYWs6YnJlYWstYWxsIiBpZD0iZC1uYW1lIj7igJQ8L3N0
cm9uZz4KICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9ImQtcm9sZSI+4oCUPC9kaXY+CiAg
ICAgIDwvZGl2PgogICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9
ImQtY2xvc2UiPuWFs+mXrTwvYnV0dG9uPgogICAgPC9kaXY+CgogICAgPGZvcm0gY2xhc3M9ImRy
YXdlci1mb3JtIiBpZD0iZHJhd2VyLWZvcm0iPgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAg
ICAgICAgPGxhYmVsIGZvcj0iZC1ub3RlIj7lpIfms6jvvIjmnIDlpJogNjQg5a2X77yJPC9sYWJl
bD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1ub3RlIiBtYXhsZW5ndGg9IjY0
IiBwbGFjZWhvbGRlcj0i5L6L5aaC77ya6IiN5Y+L5bCP5p2OIj4KICAgICAgPC9kaXY+CgogICAg
ICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1xdW90YSI+5rWB6YeP
6ZmQ6aKd77yIR0LvvIwwIOihqOekuuS4jemZkOmHj++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0
IGNsYXNzPSJpbnB1dCIgaWQ9ImQtcXVvdGEiIHR5cGU9Im51bWJlciIgbWluPSIwIiBzdGVwPSIw
LjEiIGlucHV0bW9kZT0iZGVjaW1hbCIgcmVxdWlyZWQ+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVs
cCI+5L+u5pS56aKd5bqm5LiN5Lya5riF6Zmk5bey55So5rWB6YeP77yb6LCD6auY6aKd5bqm5ZCO
5Zug6LaF6aKd5YGc55So55qE55So5oi35bCG6Ieq5Yqo5oGi5aSN44CCPC9kaXY+CiAgICAgIDwv
ZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtbW9k
ZSI+6K6i6ZiF5qih5byP77yI5ZCM5LiA6ZO+5o6l77yM5Yi35paw6K6i6ZiF5Y2z55Sf5pWI77yJ
PC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImQtbW9kZSI+CiAgICAg
ICAgICA8b3B0aW9uIHZhbHVlPSJjYW1wdXMiPuagoeWbreWFjea1ge+8iOS8mOWFiCBJUHY2ICsg
UVEv5b6u5L+h5YiG5rWB77yJPC9vcHRpb24+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJub3Jt
YWwiPuW4uOinhOWIhua1ge+8iOWFqOiKgueCuSArIOWbveWGheebtOi/ni/lm73lpJbku6PnkIbv
vIk8L29wdGlvbj4KICAgICAgICA8L3NlbGVjdD4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNs
YXNzPSJmaWVsZCIgaWQ9ImQtZXhwLWZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLWV4cCI+
5Yiw5pyf5pel5pyf77yI5YyX5Lqs5pe26Ze0IFVUQys477yM5ZCr5b2T5aSp77yJPC9sYWJlbD4K
ICAgICAgICA8ZGl2IGNsYXNzPSJpbnB1dC1yb3ciPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJp
bnB1dCBkYXRlLXRyaWdnZXIiIGlkPSJkLWV4cCIgdHlwZT0idGV4dCIgcmVhZG9ubHkgcGxhY2Vo
b2xkZXI9IuawuOS4jei/h+acn++8iOeCueWHu+mAieaLqeaXpeacn++8iSIgYXV0b2NvbXBsZXRl
PSJvZmYiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlk
PSJkLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRp
diBjbGFzcz0iaGVscCI+55WZ56m66KGo56S65rC45LiN6L+H5pyf77yb5bu26ZW/5Yiw5pyf5pel
5ZCO5Zug5Yiw5pyf5YGc55So55qE55So5oi35bCG6Ieq5Yqo5oGi5aSN44CCPC9kaXY+CiAgICAg
IDwvZGl2PgoKICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIg
aWQ9ImQtc2F2ZSI+5L+d5a2Y6LWE5paZ5L+u5pS5PC9idXR0b24+CiAgICA8L2Zvcm0+CgogICAg
PGRpdiBjbGFzcz0iZGFuZ2VyLXpvbmUiIGlkPSJkLWRhbmdlci16b25lIj4KICAgICAgPGRpdiBj
bGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXdlaWdodDo2MDA7Y29sb3I6dmFyKC0tdGV4dCkiPui0
puWPt+S4juWHreivgeaTjeS9nDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJoZWxwIiBzdHlsZT0i
bWFyZ2luLXRvcDotNHB4Ij7ph43nva7lkI7ml6forqLpmIXpk77mjqXkuI7ml6foioLngrnlr4bn
oIHlkIzml7bkvZzlup/vvIzlpJbkurrlsIbnq4vliLvmlq3nvZHjgII8L2Rpdj4KICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLXJlc2V0LWJ0biI+6YeN572u
6K6i6ZiF5LiO5a+G56CBPC9idXR0b24+CiAgICAgIDxkaXYgY2xhc3M9ImRhbmdlci1yb3ciPgog
ICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC10b2dnbGUt
YnRuIj7lgZznlKjor6XnlKjmiLc8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4g
c20gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkLWRlbGV0ZS1idG4iPuWIoOmZpOivpeeUqOaI
tzwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvYXNpZGU+CgogIDwhLS0gQ3Jl
YXRlIFVzZXIgRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImNyZWF0ZS1kaWFsb2ciPgogICAgPGZv
cm0gY2xhc3M9ImRpYWxvZy1ib2R5IiBpZD0iY3JlYXRlLWZvcm0iPgogICAgICA8aDIgY2xhc3M9
ImRpYWxvZy10aXRsZSI+5paw5bu655So5oi3PC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1j
b3B5Ij7liJvlu7rmiJDlip/lkI7kvJroh6rliqjnlJ/miJDni6znq4vorqLpmIXlnLDlnYDjgIFI
eXN0ZXJpYTIg5LiOIFRVSUMg56uv5Y+j44CCPC9wPgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+
CiAgICAgICAgPGxhYmVsIGZvcj0iYy11c2VybmFtZSI+55So5oi35ZCNPC9sYWJlbD4KICAgICAg
ICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy11c2VybmFtZSIgbWF4bGVuZ3RoPSIzMiIgcGF0
dGVybj0iW0EtWmEtejAtOV8tXXsxLDMyfSIgYXV0b2NvbXBsZXRlPSJvZmYiIHBsYWNlaG9sZGVy
PSLkvovlpoIgYWxpY2UiIHJlcXVpcmVkPgogICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPuWPquiD
veWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+espu+8iDHigJMzMiDk
vY3vvInjgII8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAg
ICAgICA8bGFiZWwgZm9yPSJjLXF1b3RhIj7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN
6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy1xdW90
YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9IjAuMSIgdmFsdWU9IjEwMCIgaW5wdXRtb2Rl
PSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxk
Ij4KICAgICAgICA8bGFiZWwgZm9yPSJjLW5vdGUiPuWkh+azqO+8iOWPr+mAie+8jOacgOWkmiA2
NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLW5vdGUi
IG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAg
ICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMt
bW9kZSI+6K6i6ZiF5qih5byPPC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIg
aWQ9ImMtbW9kZSI+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJjYW1wdXMiPuagoeWbreWFjea1
ge+8iOS8mOWFiCBJUHY2ICsgUVEv5b6u5L+h5YiG5rWB77yJPC9vcHRpb24+CiAgICAgICAgICA8
b3B0aW9uIHZhbHVlPSJub3JtYWwiPuW4uOinhOWIhua1ge+8iOWFqOiKgueCuSArIOWbveWGheeb
tOi/ni/lm73lpJbku6PnkIbvvIk8L29wdGlvbj4KICAgICAgICA8L3NlbGVjdD4KICAgICAgPC9k
aXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLWV4cCI+
5Yiw5pyf5pel5pyf77yI5Y+v6YCJ77yM5YyX5Lqs5pe26Ze0IFVUQys477yM5ZCr5b2T5aSp77yJ
PC9sYWJlbD4KICAgICAgICA8ZGl2IGNsYXNzPSJpbnB1dC1yb3ciPgogICAgICAgICAgPGlucHV0
IGNsYXNzPSJpbnB1dCBkYXRlLXRyaWdnZXIiIGlkPSJjLWV4cCIgdHlwZT0idGV4dCIgcmVhZG9u
bHkgcGxhY2Vob2xkZXI9IuawuOS4jei/h+acn++8iOeCueWHu+mAieaLqeaXpeacn++8iSIgYXV0
b2NvbXBsZXRlPSJvZmYiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJi
dXR0b24iIGlkPSJjLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAg
ICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9ImNyZWF0ZS1kaWFsb2ci
PuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBl
PSJzdWJtaXQiIGlkPSJjLXN1Ym1pdCI+5Yib5bu655So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2
PgogICAgPC9mb3JtPgogIDwvZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIENvbmZp
cm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0icmVzZXQtZGlhbG9nIj4KICAgIDxkaXYg
Y2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPumHjee9
ruiuoumYheS4juWvhueggTwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJl
c2V0LWNvcHkiPjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJyZXNldC1kaWFs
b2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5
cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LWNvbmZpcm0iPuehruiupOmHjee9rjwvYnV0dG9uPgogICAg
ICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxz
IFJlc3VsdCBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0icmVzZXQtcmVzdWx0LWRpYWxvZyI+CiAg
ICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxl
Ij7mlrDorqLpmIXlt7LnlJ/miJA8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlk
PSJyZXNldC1yZXN1bHQtY29weSI+5pen6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB5bey56uL
5Y2z5aSx5pWI77yM6K+35bCG5LiL5pa55paw6K6i6ZiF5Zyw5Z2A5Y+R57uZ55So5oi344CCPC9w
PgogICAgICA8ZGl2IGNsYXNzPSJtb25vLWJveCIgaWQ9InJlc2V0LXJlc3VsdC11cmwiPjwvZGl2
PgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9InJlc2V0LXJlc3VsdC1kaWFsb2ciPuWF
s+mXrTwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJi
dXR0b24iIGlkPSJyZXNldC1yZXN1bHQtY29weS1idG4iPuWkjeWItuaWsOiuoumYhTwvYnV0dG9u
PgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0tIERlbGV0ZSBDb25m
aXJtYXRpb24gRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImRlbGV0ZS1kaWFsb2ciPgogICAgPGRp
diBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5Yig
6Zmk55So5oi3PC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0iZGVsZXRlLWNv
cHkiPjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0
b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJkZWxldGUtZGlhbG9nIj7l
j5bmtog8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gZGFuZ2VyIiB0eXBlPSJi
dXR0b24iIGlkPSJkZWxldGUtY29uZmlybSI+56Gu6K6k5Yig6ZmkPC9idXR0b24+CiAgICAgIDwv
ZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gSW1wb3J0IERpcmVjdCBSdWxlcyBE
aWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iaW1wb3J0LWRpYWxvZyIgc3R5bGU9IndpZHRoOm1pbig0
ODBweCwgY2FsYygxMDAlIC0gMjhweCkpIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4K
ICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3
ZWVuO2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICA8aDIgY2xhc3M9ImRpYWxv
Zy10aXRsZSIgaWQ9ImltcC10aXRsZSI+5a+85YWl55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo5YiG
57uE77yJPC9oMj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1jbG9zZT0iaW1wb3J0LWRpYWxvZyI+5YWz6ZetPC9idXR0b24+CiAgICAgIDwvZGl2Pgog
ICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJpbXAtZGVzYyI+5pSv5oyB5LiA5qyh5a+8
5YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb5YiG
57uE5ZCN5Y+v5aGr5Lit5paH5oiW6Iux5paHIElE77yM55yB55Wl5YiG57uE5pe26buY6K6k5b2S
5YWl5b2T5YmN5YiG57uE44CCPC9wPgogICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2Fw
OjhweCI+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5j
c3bvvIjmjqjojZAgwrcg6Leo5YiG57uE5YWo6YeP5qC85byP77yJPC9zdHJvbmc+CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiIgc3R5bGU9Im1hcmdpbi10b3A6M3B4Ij5ncm91cCxk
b21haW4sbGFiZWwsZW5hYmxlZDxicj7kuK3mloforrrmloflupMsaHR0cHM6Ly93d3cuY25raS5u
ZXQs5Lit5Zu955+l572RLDE8YnI+Y3VzdG9tLGxpYi5uZXUuZWR1LmNuLOS4nOWMl+Wkp+WtpuWb
vuS5pummhiwxPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJv
eCI+CiAgICAgICAgICA8c3Ryb25nPi5qc29u77yI5pys5o6n5Yi25Y+w44CM5a+85Ye6IEpTT07j
gI3lhajph4/lpIfku73vvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9t
YWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPuWMheWQqyA0IOS4quWIhue7hOeahOmihOiuvuW8
gOWFs+eKtuaAgeS4juWFqOmDqOaWsOWinuinhOWIme+8jOWPr+ebtOaOpeS4gOmUruWbnuWvvDwv
ZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9ImltcC1ib3giPgogICAgICAg
ICAgPHN0cm9uZz4ueWFtbCAvIC55bWzvvIhDbGFzaCDop4TliJnmlofku7bvvIzlvZLlhaXlvZPl
iY3liIbnu4TvvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBz
dHlsZT0ibWFyZ2luLXRvcDozcHgiPi0gRE9NQUlOLVNVRkZJWCxjbmtpLm5ldDxicj4tIERPTUFJ
TixpZWVleHBsb3JlLmllZWUub3JnPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2Pgog
ICAgICA8bGFiZWwgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhw
eDtmb250LXNpemU6MTJweDtjb2xvcjp2YXIoLS10ZXh0KTtjdXJzb3I6cG9pbnRlcjtwYWRkaW5n
OjhweCAxMHB4O2JvcmRlci1yYWRpdXM6MTBweDtiYWNrZ3JvdW5kOnZhcigtLXN1cmZhY2UtMiki
PgogICAgICAgIDxpbnB1dCB0eXBlPSJjaGVja2JveCIgaWQ9ImltcC1vdmVyd3JpdGUiIHN0eWxl
PSJ3aWR0aDoxNXB4O2hlaWdodDoxNXB4O21hcmdpbjowO2FjY2VudC1jb2xvcjp2YXIoLS1hY2Nl
bnQpIj4KICAgICAgICA8c3Bhbj48c3Ryb25nPuimhueblueOsOacieaWsOWinuinhOWIme+8iOaV
tOacuui/mOWOn++8iTwvc3Ryb25nPjxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImRpc3BsYXk6
YmxvY2s7Zm9udC1zaXplOjExcHgiPuS4jeWLvumAieWImeWinumHj+WQiOW5tuW5tuabtOaWsOWQ
jOWfn+WQjeadoeebru+8m+WLvumAieWwhua4heepuuWOn+acieaWsOWinuinhOWImeW5tuaMieaW
h+S7tui/mOWOnzwvc3Bhbj48L3NwYW4+CiAgICAgIDwvbGFiZWw+CiAgICAgIDxkaXYgY2xhc3M9
ImRpYWxvZy1hY3Rpb25zIiBzdHlsZT0ianVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW4iPgog
ICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iaW1wLWNzdi10
cGwtYnRuIj7kuIvovb0gQ1NWIOaooeadvzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBwcmltYXJ5IHNtIiB0eXBlPSJidXR0b24iIGlkPSJpbXAtcGljay1maWxlLWJ0biI+6YCJ
5oup5paH5Lu25a+85YWlPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFs
b2c+CgogIDxkaXYgY2xhc3M9InRvYXN0IiBpZD0idG9hc3QiIGFyaWEtbGl2ZT0icG9saXRlIj48
L2Rpdj4KCiAgPHNjcmlwdD4KICAgICgoKSA9PiB7CiAgICAgICd1c2Ugc3RyaWN0JzsKCiAgICAg
IGNvbnN0ICQgPSBzZWwgPT4gZG9jdW1lbnQucXVlcnlTZWxlY3RvcihzZWwpOwogICAgICBjb25z
dCAkJCA9IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNlbGVjdG9yQWxsKHNlbCk7CgogICAgICBjb25z
dCBjYXJkc0JveCA9ICQoJyNjYXJkcy1ib3gnKTsKICAgICAgY29uc3QgdGFibGVCb3ggPSAkKCcj
dGFibGUtYm94Jyk7CiAgICAgIGNvbnN0IHRhYmxlQm9keSA9ICQoJyN0YWJsZS1ib2R5Jyk7CiAg
ICAgIGNvbnN0IGRyYXdlck1hc2sgPSAkKCcjZHJhd2VyLW1hc2snKTsKICAgICAgY29uc3QgZHJh
d2VyID0gJCgnI2RyYXdlcicpOwogICAgICBjb25zdCBjcmVhdGVEaWFsb2cgPSAkKCcjY3JlYXRl
LWRpYWxvZycpOwogICAgICBjb25zdCByZXNldERpYWxvZyA9ICQoJyNyZXNldC1kaWFsb2cnKTsK
ICAgICAgY29uc3QgcmVzZXRSZXN1bHREaWFsb2cgPSAkKCcjcmVzZXQtcmVzdWx0LWRpYWxvZycp
OwogICAgICBjb25zdCBkZWxldGVEaWFsb2cgPSAkKCcjZGVsZXRlLWRpYWxvZycpOwogICAgICBj
b25zdCBpbXBvcnREaWFsb2cgPSAkKCcjaW1wb3J0LWRpYWxvZycpOwogICAgICBjb25zdCBydWxl
c05hdiA9ICQoJyNydWxlcy1uYXYnKTsKICAgICAgY29uc3QgcnVsZXNEZXRhaWwgPSAkKCcjcnVs
ZXMtZGV0YWlsJyk7CgogICAgICBjb25zdCBzdGF0ZSA9IHsKICAgICAgICB1c2VyczogW10sCiAg
ICAgICAgdG9kYXlDbjogJycsCiAgICAgICAgYWN0aXZlVGFiOiAnbWFpbicsCiAgICAgICAgdmll
d01vZGU6ICdjYXJkJywKICAgICAgICBkcmF3ZXJVc2VyOiBudWxsLAogICAgICAgIHJlc2V0UmVz
dWx0VXJsOiAnJywKICAgICAgICBidXN5OiBmYWxzZSwKICAgICAgICBsb2FkaW5nOiBmYWxzZSwK
ICAgICAgICBzeXNMb2FkaW5nOiBmYWxzZSwKICAgICAgICBzaWduYXR1cmU6ICcnLAogICAgICAg
IHVzZXJzRGlyZWN0U2lnOiAnJywKICAgICAgICBzZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwKICAg
ICAgICBzZXR0aW5nc0RpcnR5OiBmYWxzZSwKICAgICAgICBhdXRvRGlzYWJsZTogZmFsc2UsCiAg
ICAgICAgd2F2ZTogQXJyYXkoNjApLmZpbGwoMCksCiAgICAgICAgaGlzdFVzZXI6ICcnLAogICAg
ICAgIGhpc3RVc2VyU2lnOiAnJywKICAgICAgICBoaXN0TG9hZGluZzogZmFsc2UsCiAgICAgICAg
aGlzdFNlcmllczogW10sCiAgICAgICAgZHJMb2FkZWQ6IGZhbHNlLAogICAgICAgIGRyTG9hZGlu
ZzogZmFsc2UsCiAgICAgICAgZHJTYXZpbmc6IGZhbHNlLAogICAgICAgIGRyQWN0aXZlQ2F0OiAn
Y25fcGFwZXJzJywKICAgICAgICBkckRhdGE6IHsKICAgICAgICAgIHByZXNldHM6IHt9LAogICAg
ICAgICAgZW5hYmxlZF9ncm91cHM6IFsnY3VzdG9tJ10sCiAgICAgICAgICBkaXNhYmxlZF9kb21h
aW5zOiBbXSwKICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBbXSwKICAgICAgICAgIGFsbF9ncm91
cHM6IFsnY25fcGFwZXJzJywgJ2VuX3BhcGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSdd
CiAgICAgICAgfQogICAgICB9OwoKICAgICAgbGV0IHRvYXN0VGltZXIgPSBudWxsOwoKICAgICAg
LyogVGhlbWUgcGVyc2lzdGVuY2UgKi8KICAgICAgZnVuY3Rpb24gYXBwbHlUaGVtZSh0aGVtZSkg
ewogICAgICAgIGNvbnN0IGlzRGFyayA9IHRoZW1lID09PSAnZGFyayc7CiAgICAgICAgaWYgKGlz
RGFyaykgZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LnNldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScs
ICdkYXJrJyk7CiAgICAgICAgZWxzZSBkb2N1bWVudC5kb2N1bWVudEVsZW1lbnQucmVtb3ZlQXR0
cmlidXRlKCdkYXRhLXRoZW1lJyk7CiAgICAgICAgJCgnI3RoZW1lLWJ0bicpLnRleHRDb250ZW50
ID0gaXNEYXJrID8gJ+a1heiJsicgOiAn5rex6ImyJzsKICAgICAgICB0cnkgeyBsb2NhbFN0b3Jh
Z2Uuc2V0SXRlbSgnc2JfYWRtaW5fdGhlbWUnLCBpc0RhcmsgPyAnZGFyaycgOiAnbGlnaHQnKTsg
fSBjYXRjaCAoXykge30KICAgICAgfQogICAgICB0cnkgewogICAgICAgIGFwcGx5VGhlbWUobG9j
YWxTdG9yYWdlLmdldEl0ZW0oJ3NiX2FkbWluX3RoZW1lJykgPT09ICdkYXJrJyA/ICdkYXJrJyA6
ICdsaWdodCcpOwogICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgYXBwbHlUaGVtZSgnbGlnaHQn
KTsKICAgICAgfQogICAgICAkKCcjdGhlbWUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXNEYXJrID0gZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50
LmdldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScpID09PSAnZGFyayc7CiAgICAgICAgYXBwbHlUaGVt
ZShpc0RhcmsgPyAnbGlnaHQnIDogJ2RhcmsnKTsKICAgICAgfSk7CgogICAgICAvKiBUYWIgbmF2
aWdhdGlvbiAqLwogICAgICBmdW5jdGlvbiBzd2l0Y2hUYWIodGFiSWQpIHsKICAgICAgICBzdGF0
ZS5hY3RpdmVUYWIgPSB0YWJJZDsKICAgICAgICAkJCgnLnBpbGwtdGFiJykuZm9yRWFjaChidG4g
PT4gYnRuLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIGJ0bi5kYXRhc2V0LnRhYiA9PT0gdGFi
SWQpKTsKICAgICAgICAkJCgnLnZpZXcnKS5mb3JFYWNoKHZpZXcgPT4gdmlldy5jbGFzc0xpc3Qu
dG9nZ2xlKCdhY3RpdmUnLCB2aWV3LmlkID09PSBgdGFiLSR7dGFiSWR9YCkpOwogICAgICAgIGlm
ICh0YWJJZCA9PT0gJ3J1bGVzJykgewogICAgICAgICAgaWYgKCFzdGF0ZS5kckxvYWRlZCkgbG9h
ZERpcmVjdFJ1bGVzKCk7CiAgICAgICAgICBlbHNlIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAg
ICAgfQogICAgICB9CiAgICAgICQkKCcucGlsbC10YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzd2l0Y2hUYWIoYnRuLmRhdGFzZXQudGFiKSkp
OwogICAgICAkKCcjZ290by1zZXR0aW5ncy1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
ICgpID0+IHN3aXRjaFRhYignc2V0dGluZ3MnKSk7CgogICAgICAvKiBIZWxwZXJzICovCiAgICAg
IGNvbnN0IGVzY2FwZUh0bWwgPSB2YWwgPT4gU3RyaW5nKHZhbCA/PyAnJykucmVwbGFjZSgvWyY8
PiInXS9nLCBjaCA9PiAoCiAgICAgICAgeyAnJic6ICcmYW1wOycsICc8JzogJyZsdDsnLCAnPic6
ICcmZ3Q7JywgJyInOiAnJnF1b3Q7JywgIiciOiAnJiMzOTsnIH1bY2hdCiAgICAgICkpOwoKICAg
ICAgZnVuY3Rpb24gZm9ybWF0Qnl0ZXModmFsKSB7CiAgICAgICAgY29uc3QgYnl0ZXMgPSBOdW1i
ZXIodmFsIHx8IDApOwogICAgICAgIGNvbnN0IHVuaXRzID0gWydCJywgJ0tCJywgJ01CJywgJ0dC
JywgJ1RCJ107CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUoYnl0ZXMpIHx8IGJ5dGVzIDw9
IDApIHJldHVybiAnMCBCJzsKICAgICAgICBjb25zdCBpZHggPSBNYXRoLm1pbihNYXRoLmZsb29y
KE1hdGgubG9nKGJ5dGVzKSAvIE1hdGgubG9nKDEwMjQpKSwgdW5pdHMubGVuZ3RoIC0gMSk7CiAg
ICAgICAgcmV0dXJuIGAkeyhieXRlcyAvICgxMDI0ICoqIGlkeCkpLnRvRml4ZWQoaWR4IDwgMyA/
IDEgOiAyKX0gJHt1bml0c1tpZHhdfWA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGZvcm1hdFNw
ZWVkKHZhbCkgewogICAgICAgIGlmICh2YWwgPT09IG51bGwgfHwgdmFsID09PSB1bmRlZmluZWQp
IHJldHVybiAn4oCUJzsKICAgICAgICBjb25zdCBicHMgPSBOdW1iZXIodmFsKTsKICAgICAgICBp
ZiAoIU51bWJlci5pc0Zpbml0ZShicHMpIHx8IGJwcyA8IDApIHJldHVybiAn4oCUJzsKICAgICAg
ICBpZiAoYnBzIDwgMTAyNCkgcmV0dXJuIGAke01hdGgucm91bmQoYnBzKX0gQi9zYDsKICAgICAg
ICByZXR1cm4gYCR7Zm9ybWF0Qnl0ZXMoYnBzKX0vc2A7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IGdldFRvZGF5Q24oKSB7CiAgICAgICAgaWYgKHN0YXRlLnRvZGF5Q24gJiYgL15cZHs0fS1cZHsy
fS1cZHsyfSQvLnRlc3Qoc3RhdGUudG9kYXlDbikpIHJldHVybiBzdGF0ZS50b2RheUNuOwogICAg
ICAgIHJldHVybiBuZXcgRGF0ZShEYXRlLm5vdygpICsgOCAqIDM2MDAgKiAxMDAwKS50b0lTT1N0
cmluZygpLnNsaWNlKDAsIDEwKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRVdGMo
c3RyKSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVj
KHN0ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4g
RGF0ZS5VVEMoTnVtYmVyKG1bMV0pLCBOdW1iZXIobVsyXSkgLSAxLCBOdW1iZXIobVszXSkpOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiBleHBpcnlCYWRnZUh0bWwodXNlcikgewogICAgICAgIGlm
ICh1c2VyLmlzX2FkbWluIHx8ICF1c2VyLmV4cGlyZXNfYXQpIHJldHVybiAnJzsKICAgICAgICBj
b25zdCBleHBNcyA9IHBhcnNlWW1kVXRjKHVzZXIuZXhwaXJlc19hdCk7CiAgICAgICAgY29uc3Qg
dG9kYXlNcyA9IHBhcnNlWW1kVXRjKGdldFRvZGF5Q24oKSk7CiAgICAgICAgaWYgKGV4cE1zID09
PSBudWxsIHx8IHRvZGF5TXMgPT09IG51bGwpIHsKICAgICAgICAgIHJldHVybiBgPHNwYW4gY2xh
c3M9ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7
CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRheXMgPSBNYXRoLnJvdW5kKChleHBNcyAtIHRvZGF5
TXMpIC8gODY0MDAwMDApOwogICAgICAgIGlmIChkYXlzIDwgMCkgcmV0dXJuIGA8c3BhbiBjbGFz
cz0iYmFkZ2UgZGFuZ2VyIj7lt7Lov4fmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9
PC9zcGFuPmA7CiAgICAgICAgaWYgKGRheXMgPT09IDApIHJldHVybiBgPHNwYW4gY2xhc3M9ImJh
ZGdlIHdhcm4iPuS7iuaXpeWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3Nw
YW4+YDsKICAgICAgICBpZiAoZGF5cyA8PSA3KSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3
YXJuIj4ke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX0gwrcg5YmpJHtkYXlzfeWkqTwvc3Bh
bj5gOwogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVI
dG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN0
YXR1c0JhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuZW5hYmxlZCkgcmV0dXJuICc8
c3BhbiBjbGFzcz0iYmFkZ2UgZ29vZCI+5ZCv55So5LitPC9zcGFuPic7CiAgICAgICAgY29uc3Qg
cmVhc29uTWFwID0geyBtYW51YWw6ICfmiYvliqjlgZznlKgnLCBxdW90YTogJ+i2hemineWBnOeU
qCcsIGV4cGlyZWQ6ICfliLDmnJ/lgZznlKgnIH07CiAgICAgICAgY29uc3QgbGFiZWwgPSByZWFz
b25NYXBbdXNlci5kaXNhYmxlZF9yZWFzb25dIHx8ICflt7LlgZznlKgnOwogICAgICAgIHJldHVy
biBgPHNwYW4gY2xhc3M9ImJhZGdlIGRhbmdlciI+JHtsYWJlbH08L3NwYW4+YDsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gbW9kZUJhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuc3Vi
X21vZGUgPT09ICdub3JtYWwnKSByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiPuW4
uOinhOWIhua1gTwvc3Bhbj4nOwogICAgICAgIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIj7m
oKHlm63lhY3mtYE8L3NwYW4+JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcG9ydHNUZXh0KHVz
ZXIpIHsKICAgICAgICBjb25zdCBwYXJ0cyA9IFtgSHkyICR7dXNlci5oeXN0ZXJpYTJfcG9ydH1g
XTsKICAgICAgICBpZiAodXNlci50dWljX3BvcnQpIHBhcnRzLnB1c2goYFRVSUMgJHt1c2VyLnR1
aWNfcG9ydH1gKTsKICAgICAgICByZXR1cm4gcGFydHMuam9pbignIMK3ICcpOwogICAgICB9Cgog
ICAgICBmdW5jdGlvbiBxdW90YVBhcnRzKHVzZXIpIHsKICAgICAgICBjb25zdCB0b3RhbCA9IE51
bWJlcih1c2VyLmRpc3BsYXlfdG90YWxfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3QgdXNlZCA9
IE51bWJlcih1c2VyLmRpc3BsYXlfdXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBwY3Qg
PSB0b3RhbCA+IDAgPyBNYXRoLm1pbigxMDAsICh1c2VkIC8gdG90YWwpICogMTAwKSA6IDA7CiAg
ICAgICAgY29uc3QgbGV2ZWwgPSBwY3QgPj0gMTAwID8gJ2RhbmdlcicgOiBwY3QgPj0gODAgPyAn
d2FybicgOiAnJzsKICAgICAgICByZXR1cm4geyB0b3RhbCwgdXNlZCwgcGN0LCBsZXZlbCB9Owog
ICAgICB9CgogICAgICBmdW5jdGlvbiB0b2FzdChtc2csIGlzRXJyb3IgPSBmYWxzZSkgewogICAg
ICAgIGNvbnN0IGVsID0gJCgnI3RvYXN0Jyk7CiAgICAgICAgZWwudGV4dENvbnRlbnQgPSBtc2c7
CiAgICAgICAgZWwuY2xhc3NOYW1lID0gYHRvYXN0IHNob3cke2lzRXJyb3IgPyAnIGVycm9yJyA6
ICcnfWA7CiAgICAgICAgY2xlYXJUaW1lb3V0KHRvYXN0VGltZXIpOwogICAgICAgIHRvYXN0VGlt
ZXIgPSBzZXRUaW1lb3V0KCgpID0+IHsgZWwuY2xhc3NOYW1lID0gJ3RvYXN0JzsgfSwgMjgwMCk7
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNldEVycm9yKG1zZyA9ICcnKSB7CiAgICAgICAgY29u
c3QgcGFuZWwgPSAkKCcjZXJyb3ItcGFuZWwnKTsKICAgICAgICBjb25zdCBkb3QgPSAkKCcjY29u
bi1kb3QnKTsKICAgICAgICBwYW5lbC50ZXh0Q29udGVudCA9IG1zZzsKICAgICAgICBwYW5lbC5z
dHlsZS5kaXNwbGF5ID0gbXNnID8gJ2Jsb2NrJyA6ICdub25lJzsKICAgICAgICBkb3QuY2xhc3NM
aXN0LnRvZ2dsZSgnZXJyb3InLCBCb29sZWFuKG1zZykpOwogICAgICB9CgogICAgICBhc3luYyBm
dW5jdGlvbiBjb3B5VGV4dCh0ZXh0LCBzdWNjZXNzTXNnKSB7CiAgICAgICAgdHJ5IHsKICAgICAg
ICAgIGlmIChuYXZpZ2F0b3IuY2xpcGJvYXJkICYmIG5hdmlnYXRvci5jbGlwYm9hcmQud3JpdGVU
ZXh0KSB7CiAgICAgICAgICAgIGF3YWl0IG5hdmlnYXRvci5jbGlwYm9hcmQud3JpdGVUZXh0KHRl
eHQpOwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgdGhyb3cgbmV3IEVycm9yKCdmYWxs
YmFjaycpOwogICAgICAgICAgfQogICAgICAgICAgaWYgKHN1Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nl
c3NNc2cpOwogICAgICAgICAgcmV0dXJuIHRydWU7CiAgICAgICAgfSBjYXRjaCAoXykgewogICAg
ICAgICAgdHJ5IHsKICAgICAgICAgICAgY29uc3QgYXJlYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1l
bnQoJ3RleHRhcmVhJyk7CiAgICAgICAgICAgIGFyZWEudmFsdWUgPSB0ZXh0OwogICAgICAgICAg
ICBhcmVhLnN0eWxlLnBvc2l0aW9uID0gJ2ZpeGVkJzsKICAgICAgICAgICAgYXJlYS5zdHlsZS5v
cGFjaXR5ID0gJzAnOwogICAgICAgICAgICBkb2N1bWVudC5ib2R5LmFwcGVuZENoaWxkKGFyZWEp
OwogICAgICAgICAgICBhcmVhLnNlbGVjdCgpOwogICAgICAgICAgICBkb2N1bWVudC5leGVjQ29t
bWFuZCgnY29weScpOwogICAgICAgICAgICBhcmVhLnJlbW92ZSgpOwogICAgICAgICAgICBpZiAo
c3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICAgIHJldHVybiB0cnVlOwog
ICAgICAgICAgfSBjYXRjaCAoX18pIHsKICAgICAgICAgICAgdG9hc3QoJ+WkjeWItuWksei0pe+8
jOivt+aJi+WKqOWkjeWIticsIHRydWUpOwogICAgICAgICAgICByZXR1cm4gZmFsc2U7CiAgICAg
ICAgICB9CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiByZXF1ZXN0KHBh
dGgsIG9wdGlvbnMgPSB7fSkgewogICAgICAgIGNvbnN0IGhlYWRlcnMgPSB7IEFjY2VwdDogJ2Fw
cGxpY2F0aW9uL2pzb24nLCAuLi4ob3B0aW9ucy5oZWFkZXJzIHx8IHt9KSB9OwogICAgICAgIGlm
IChvcHRpb25zLm1ldGhvZCAmJiBvcHRpb25zLm1ldGhvZCAhPT0gJ0dFVCcpIHsKICAgICAgICAg
IGhlYWRlcnNbJ1gtU0ItQWRtaW4nXSA9ICcxJzsKICAgICAgICAgIGhlYWRlcnNbJ0NvbnRlbnQt
VHlwZSddID0gJ2FwcGxpY2F0aW9uL2pzb24nOwogICAgICAgIH0KICAgICAgICBjb25zdCByZXNw
ID0gYXdhaXQgZmV0Y2goYGFwaSR7cGF0aH1gLCB7CiAgICAgICAgICBjYWNoZTogJ25vLXN0b3Jl
JywKICAgICAgICAgIGNyZWRlbnRpYWxzOiAnc2FtZS1vcmlnaW4nLAogICAgICAgICAgLi4ub3B0
aW9ucywKICAgICAgICAgIGhlYWRlcnMKICAgICAgICB9KTsKICAgICAgICBsZXQgZGF0YSA9IHt9
OwogICAgICAgIHRyeSB7IGRhdGEgPSBhd2FpdCByZXNwLmpzb24oKTsgfSBjYXRjaCAoXykge30K
ICAgICAgICBpZiAoIXJlc3Aub2spIHRocm93IG5ldyBFcnJvcihkYXRhLmVycm9yIHx8IGDor7fm
sYLlpLHotKXvvIgke3Jlc3Auc3RhdHVzfe+8iWApOwogICAgICAgIHJldHVybiBkYXRhOwogICAg
ICB9CgogICAgICAvKiBSZW5kZXIgNjAtc2Vjb25kIFdhdmVmb3JtIFNWRyAqLwogICAgICBmdW5j
dGlvbiBkcmF3V2F2ZSgpIHsKICAgICAgICBjb25zdCBzdmcgPSAkKCcjbWluaS13YXZlJyk7CiAg
ICAgICAgY29uc3QgdyA9IDQ4MCwgaCA9IDU4LCBwYWRUb3AgPSA2LCBwYWRCb3QgPSA0OwogICAg
ICAgIGNvbnN0IHBlYWsgPSBNYXRoLm1heCgxMDI0LCAuLi5zdGF0ZS53YXZlKTsKICAgICAgICBj
b25zdCBwdHMgPSBzdGF0ZS53YXZlLm1hcCgodiwgaSkgPT4gewogICAgICAgICAgY29uc3QgeCA9
IChpICogdyAvIChzdGF0ZS53YXZlLmxlbmd0aCAtIDEpKS50b0ZpeGVkKDEpOwogICAgICAgICAg
Y29uc3QgeSA9IChoIC0gcGFkQm90IC0gKE1hdGgubWF4KDAsIHYpIC8gcGVhaykgKiAoaCAtIHBh
ZFRvcCAtIHBhZEJvdCkpLnRvRml4ZWQoMSk7CiAgICAgICAgICByZXR1cm4gW3gsIHldOwogICAg
ICAgIH0pOwogICAgICAgIGNvbnN0IGQgPSBwdHMubWFwKChwLCBpKSA9PiBgJHtpID8gJ0wnIDog
J00nfSR7cFswXX0sJHtwWzFdfWApLmpvaW4oJyAnKTsKICAgICAgICBjb25zdCBhcmVhID0gYCR7
ZH0gTCR7d30sJHtofSBMMCwke2h9IFpgOwogICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgPHBhdGgg
ZD0iJHthcmVhfSIgZmlsbD0idmFyKC0tYWNjZW50KSIgb3BhY2l0eT0iMC4xMiIvPjxwYXRoIGQ9
IiR7ZH0iIGZpbGw9Im5vbmUiIHN0cm9rZT0idmFyKC0tYWNjZW50KSIgc3Ryb2tlLXdpZHRoPSIy
IiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiLz5gOwogICAg
ICAgIGNvbnN0IG1heE9ic2VydmVkID0gTWF0aC5tYXgoLi4uc3RhdGUud2F2ZSk7CiAgICAgICAg
JCgnI3dhdmUtbWV0YScpLnRleHRDb250ZW50ID0gYOWFqOS9k+eUqOaIt+S4iuS8oOS4juS4i+i9
veWQiOiuoSDCtyA2MOenkuWzsOWAvCAke2Zvcm1hdFNwZWVkKG1heE9ic2VydmVkKX1gOwogICAg
ICB9CgogICAgICAvKiAzMC1kYXkgRGFpbHkgVHJhZmZpYyBIaXN0b3J5IFNWRyBCYXIgQ2hhcnQg
KDYwcyBwb2xsaW5nKSAqLwogICAgICBmdW5jdGlvbiBzeW5jSGlzdG9yeVVzZXJPcHRpb25zKCkg
ewogICAgICAgIGNvbnN0IHNlbGVjdCA9ICQoJyNoaXN0LXVzZXItc2VsZWN0Jyk7CiAgICAgICAg
Y29uc3Qgc2lnID0gc3RhdGUudXNlcnMubWFwKHUgPT4gYCR7dS51c2VybmFtZX06JHt1Lm5vdGUg
fHwgJyd9YCkuam9pbignfCcpOwogICAgICAgIGlmIChzaWcgPT09IHN0YXRlLmhpc3RVc2VyU2ln
KSByZXR1cm47CiAgICAgICAgc3RhdGUuaGlzdFVzZXJTaWcgPSBzaWc7CiAgICAgICAgY29uc3Qg
cHJldiA9IHN0YXRlLmhpc3RVc2VyOwogICAgICAgIGNvbnN0IHN0aWxsRXhpc3RzID0gIXByZXYg
fHwgc3RhdGUudXNlcnMuc29tZSh1ID0+IHUudXNlcm5hbWUgPT09IHByZXYpOwogICAgICAgIGNv
bnN0IG5leHRWYWwgPSBzdGlsbEV4aXN0cyA/IHByZXYgOiAnJzsKICAgICAgICBzZWxlY3QuaW5u
ZXJIVE1MID0gJzxvcHRpb24gdmFsdWU9IiI+5YWo5pyN5oC76K6hPC9vcHRpb24+JyArIHN0YXRl
LnVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0IGxhYmVsID0gdS5ub3RlID8gYCR7dS51
c2VybmFtZX3vvIgke3Uubm90ZX3vvIlgIDogdS51c2VybmFtZTsKICAgICAgICAgIHJldHVybiBg
PG9wdGlvbiB2YWx1ZT0iJHtlc2NhcGVIdG1sKHUudXNlcm5hbWUpfSI+JHtlc2NhcGVIdG1sKGxh
YmVsKX08L29wdGlvbj5gOwogICAgICAgIH0pLmpvaW4oJycpOwogICAgICAgIHN0YXRlLmhpc3RV
c2VyID0gbmV4dFZhbDsKICAgICAgICBzZWxlY3QudmFsdWUgPSBuZXh0VmFsOwogICAgICAgIGlm
ICghc3RpbGxFeGlzdHMpIGxvYWRIaXN0b3J5KCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJl
bmRlckhpc3RvcnlDaGFydChkYXRhKSB7CiAgICAgICAgY29uc3Qgc2VyaWVzID0gQXJyYXkuaXNB
cnJheShkYXRhLnNlcmllcykgPyBkYXRhLnNlcmllcyA6IFtdOwogICAgICAgIHN0YXRlLmhpc3RT
ZXJpZXMgPSBzZXJpZXM7CiAgICAgICAgJCgnI2hpc3QtdG90YWwtYmFkZ2UnKS50ZXh0Q29udGVu
dCA9IGDlkIjorqEgJHtmb3JtYXRCeXRlcyhkYXRhLnRvdGFsX3VzZWRfYnl0ZXMgfHwgMCl9YDsK
ICAgICAgICBjb25zdCBzdmcgPSAkKCcjaGlzdC1zdmcnKTsKICAgICAgICBjb25zdCB0aXAgPSAk
KCcjaGlzdC10b29sdGlwJyk7CiAgICAgICAgdGlwLmNsYXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsK
CiAgICAgICAgY29uc3QgdyA9IDQ4MCwgaCA9IDExMiwgcGFkTCA9IDQ2LCBwYWRSID0gNiwgcGFk
VCA9IDEwLCBwYWRCID0gMTg7CiAgICAgICAgY29uc3QgcGxvdFcgPSB3IC0gcGFkTCAtIHBhZFI7
CiAgICAgICAgY29uc3QgcGxvdEggPSBoIC0gcGFkVCAtIHBhZEI7CiAgICAgICAgY29uc3QgYmFz
ZVkgPSBwYWRUICsgcGxvdEg7CgogICAgICAgIGlmICghc2VyaWVzLmxlbmd0aCkgewogICAgICAg
ICAgc3ZnLmlubmVySFRNTCA9IGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0i
JHt3IC0gcGFkUn0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdp
ZHRoPSIxIi8+CiAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCArIHBsb3RXIC8gMn0iIHk9IiR7
cGFkVCArIHBsb3RIIC8gMn0iIHRleHQtYW5jaG9yPSJtaWRkbGUiIGZpbGw9InZhcigtLW11dGVk
KSIgZm9udC1zaXplPSIxMSI+6L+RIDMwIOWkqeaaguaXoOa1gemHj+iusOW9lTwvdGV4dD5gOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgbWF4VmFsID0gTWF0aC5t
YXgoMCwgLi4uc2VyaWVzLm1hcChkID0+IE51bWJlcihkLnVzZWRfYnl0ZXMgfHwgMCkpKTsKICAg
ICAgICBjb25zdCBhbGxaZXJvID0gbWF4VmFsIDw9IDA7CiAgICAgICAgY29uc3QgbiA9IHNlcmll
cy5sZW5ndGg7CiAgICAgICAgY29uc3Qgc2xvdCA9IHBsb3RXIC8gbjsKICAgICAgICBjb25zdCBi
YXJXID0gTWF0aC5tYXgoNSwgTWF0aC5taW4oMTAsIHNsb3QgLSA0KSk7CgogICAgICAgIGNvbnN0
IGd1aWRlcyA9IFsKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7cGFkVH0iIHgy
PSIke3cgLSBwYWRSfSIgeTI9IiR7cGFkVH0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS1k
YXNoYXJyYXk9IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+YCwKICAgICAgICAgIGA8bGluZSB4MT0i
JHtwYWRMfSIgeTE9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7
cGFkVCArIHBsb3RIIC8gMn0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9
IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+YCwKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIg
eTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIo
LS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+YAogICAgICAgIF07CgogICAgICAgIGNvbnN0IHlM
YWJlbHMgPSBhbGxaZXJvCiAgICAgICAgICA/IGA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHti
YXNlWSArIDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6
ZT0iMTAiPjAgQjwvdGV4dD5gCiAgICAgICAgICA6IGA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0i
JHtwYWRUICsgNH0iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1z
aXplPSIxMCI+JHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKG1heFZhbCkpfTwvdGV4dD4KICAgICAg
ICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke3BhZFQgKyBwbG90SCAvIDIgKyAzfSIg
dGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4ke2Vz
Y2FwZUh0bWwoZm9ybWF0Qnl0ZXMobWF4VmFsIC8gMikpfTwvdGV4dD4KICAgICAgICAgICAgIDx0
ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke2Jhc2VZICsgM30iIHRleHQtYW5jaG9yPSJlbmQiIGZp
bGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+MDwvdGV4dD5gOwoKICAgICAgICBjb25z
dCB4SW5kaWNlcyA9IEFycmF5LmZyb20obmV3IFNldChbMCwgTWF0aC5mbG9vcigobiAtIDEpIC8g
MiksIG4gLSAxXSkpOwogICAgICAgIGNvbnN0IHhMYWJlbHMgPSB4SW5kaWNlcy5tYXAoaWR4ID0+
IHsKICAgICAgICAgIGNvbnN0IGN4ID0gcGFkTCArIGlkeCAqIHNsb3QgKyBzbG90IC8gMjsKICAg
ICAgICAgIGNvbnN0IGFuY2hvciA9IGlkeCA9PT0gMCA/ICdzdGFydCcgOiBpZHggPT09IG4gLSAx
ID8gJ2VuZCcgOiAnbWlkZGxlJzsKICAgICAgICAgIGNvbnN0IHhQb3MgPSBpZHggPT09IDAgPyBw
YWRMIDogaWR4ID09PSBuIC0gMSA/ICh3IC0gcGFkUikgOiBjeDsKICAgICAgICAgIGNvbnN0IGxh
YmVsID0gU3RyaW5nKHNlcmllc1tpZHhdLmRheSB8fCAnJykuc2xpY2UoNSk7CiAgICAgICAgICBy
ZXR1cm4gYDx0ZXh0IHg9IiR7eFBvcy50b0ZpeGVkKDEpfSIgeT0iJHtoIC0gM30iIHRleHQtYW5j
aG9yPSIke2FuY2hvcn0iIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2Nh
cGVIdG1sKGxhYmVsKX08L3RleHQ+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29u
c3QgYmFycyA9IHNlcmllcy5tYXAoKGl0ZW0sIGkpID0+IHsKICAgICAgICAgIGNvbnN0IHZhbCA9
IE51bWJlcihpdGVtLnVzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAgICBjb25zdCB4ID0gcGFkTCAr
IGkgKiBzbG90ICsgKHNsb3QgLSBiYXJXKSAvIDI7CiAgICAgICAgICBjb25zdCBiaCA9IGFsbFpl
cm8gPyAyIDogKHZhbCA+IDAgPyBNYXRoLm1heCgzLCAodmFsIC8gbWF4VmFsKSAqIChwbG90SCAt
IDIpKSA6IDIpOwogICAgICAgICAgY29uc3QgeSA9IGJhc2VZIC0gYmg7CiAgICAgICAgICBjb25z
dCBpc1plcm8gPSB2YWwgPD0gMDsKICAgICAgICAgIGNvbnN0IHJ4ID0gaXNaZXJvID8gMSA6IDIu
NTsKICAgICAgICAgIHJldHVybiBgPHJlY3QgY2xhc3M9Imhpc3QtYmFyJHtpc1plcm8gPyAnIHpl
cm8nIDogJyd9IiBkYXRhLWhpc3QtYmFyPSIke2l9IiB4PSIke3gudG9GaXhlZCgxKX0iIHk9IiR7
eS50b0ZpeGVkKDEpfSIgd2lkdGg9IiR7YmFyVy50b0ZpeGVkKDEpfSIgaGVpZ2h0PSIke2JoLnRv
Rml4ZWQoMSl9IiByeD0iJHtyeH0iLz4KICAgICAgICAgICAgPHJlY3QgY2xhc3M9Imhpc3QtaGl0
IiBkYXRhLWhpc3QtaWR4PSIke2l9IiB4PSIkeyhwYWRMICsgaSAqIHNsb3QpLnRvRml4ZWQoMSl9
IiB5PSIke3BhZFR9IiB3aWR0aD0iJHtzbG90LnRvRml4ZWQoMSl9IiBoZWlnaHQ9IiR7cGxvdEh9
Ii8+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgZW1wdHlIaW50ID0gYWxs
WmVybwogICAgICAgICAgPyBgPHRleHQgeD0iJHtwYWRMICsgcGxvdFcgLyAyfSIgeT0iJHtwYWRU
ICsgcGxvdEggLyAyIC0gMn0iIHRleHQtYW5jaG9yPSJtaWRkbGUiIGZpbGw9InZhcigtLW11dGVk
KSIgZm9udC1zaXplPSIxMSI+6L+RIDMwIOWkqeaaguaXoOa1gemHj+iusOW9lTwvdGV4dD5gCiAg
ICAgICAgICA6ICcnOwoKICAgICAgICBzdmcuaW5uZXJIVE1MID0gYCR7Z3VpZGVzLmpvaW4oJycp
fSR7eUxhYmVsc30ke3hMYWJlbHN9JHtiYXJzfSR7ZW1wdHlIaW50fWA7CiAgICAgIH0KCiAgICAg
IGxldCBoaXN0UmVxU2VxID0gMDsKICAgICAgYXN5bmMgZnVuY3Rpb24gbG9hZEhpc3RvcnkoZm9y
Y2UgPSBmYWxzZSkgewogICAgICAgIGlmIChzdGF0ZS5oaXN0TG9hZGluZyAmJiAhZm9yY2UpIHJl
dHVybjsKICAgICAgICBjb25zdCBzZXEgPSArK2hpc3RSZXFTZXE7CiAgICAgICAgc3RhdGUuaGlz
dExvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBxID0gc3RhdGUu
aGlzdFVzZXIgPyBgJnVzZXJuYW1lPSR7ZW5jb2RlVVJJQ29tcG9uZW50KHN0YXRlLmhpc3RVc2Vy
KX1gIDogJyc7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdChgL2hpc3Rvcnk/
ZGF5cz0zMCR7cX1gKTsKICAgICAgICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEpIHJlbmRlckhp
c3RvcnlDaGFydChkYXRhKTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICBpZiAoc2Vx
ID09PSBoaXN0UmVxU2VxKSAkKCcjaGlzdC10b3RhbC1iYWRnZScpLnRleHRDb250ZW50ID0gJ+WK
oOi9veWksei0pSc7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIGlmIChzZXEgPT09IGhp
c3RSZXFTZXEpIHN0YXRlLmhpc3RMb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9Cgog
ICAgICAkKCcjaGlzdC11c2VyLXNlbGVjdCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUg
PT4gewogICAgICAgIHN0YXRlLmhpc3RVc2VyID0gZS50YXJnZXQudmFsdWU7CiAgICAgICAgbG9h
ZEhpc3RvcnkodHJ1ZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2hpc3Qtc3ZnJykuYWRkRXZlbnRM
aXN0ZW5lcignbW91c2Vtb3ZlJywgZSA9PiB7CiAgICAgICAgY29uc3QgaGl0ID0gZS50YXJnZXQu
Y2xvc2VzdCgnW2RhdGEtaGlzdC1pZHhdJyk7CiAgICAgICAgY29uc3QgdGlwID0gJCgnI2hpc3Qt
dG9vbHRpcCcpOwogICAgICAgIGlmICghaGl0KSB7CiAgICAgICAgICB0aXAuY2xhc3NMaXN0LnJl
bW92ZSgnc2hvdycpOwogICAgICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJyku
Zm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICAgICAgcmV0
dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoaGl0LmRhdGFzZXQuaGlz
dElkeCk7CiAgICAgICAgY29uc3QgaXRlbSA9IHN0YXRlLmhpc3RTZXJpZXNbaWR4XTsKICAgICAg
ICBpZiAoIWl0ZW0pIHJldHVybjsKICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3Rp
dmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAgICAg
Y29uc3QgYmFyID0gJChgI2hpc3Qtc3ZnIFtkYXRhLWhpc3QtYmFyPSIke2lkeH0iXWApOwogICAg
ICAgIGlmIChiYXIpIGJhci5jbGFzc0xpc3QuYWRkKCdhY3RpdmUnKTsKICAgICAgICB0aXAuaW5u
ZXJIVE1MID0gYDxkaXYgc3R5bGU9ImZvbnQtd2VpZ2h0OjcwMDttYXJnaW4tYm90dG9tOjJweCI+
JHtlc2NhcGVIdG1sKGl0ZW0uZGF5KX08L2Rpdj4KICAgICAgICAgIDxkaXY+5oC76K6h77yaJHtl
c2NhcGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0udXNlZF9ieXRlcykpfTwvZGl2PgogICAgICAgICAg
PGRpdj7kuIrkvKDvvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS51cGxvYWRfYnl0ZXMp
KX0gwrcg5LiL6L2977yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0uZG93bmxvYWRfYnl0
ZXMpKX08L2Rpdj5gOwogICAgICAgIHRpcC5jbGFzc0xpc3QuYWRkKCdzaG93Jyk7CiAgICAgICAg
Y29uc3Qgd3JhcFJlY3QgPSAkKCcjaGlzdC13cmFwJykuZ2V0Qm91bmRpbmdDbGllbnRSZWN0KCk7
CiAgICAgICAgY29uc3QgdGlwVyA9IHRpcC5vZmZzZXRXaWR0aCB8fCAxNjA7CiAgICAgICAgY29u
c3QgcmF0aW8gPSAoaWR4ICsgMC41KSAvIE1hdGgubWF4KDEsIHN0YXRlLmhpc3RTZXJpZXMubGVu
Z3RoKTsKICAgICAgICBjb25zdCBhcHByb3hYID0gNDYgKyByYXRpbyAqICh3cmFwUmVjdC53aWR0
aCAtIDUyKTsKICAgICAgICBjb25zdCBsZWZ0ID0gcmF0aW8gPiAwLjU1CiAgICAgICAgICA/IE1h
dGgubWF4KDQsIGFwcHJveFggLSB0aXBXIC0gMTApCiAgICAgICAgICA6IE1hdGgubWluKHdyYXBS
ZWN0LndpZHRoIC0gdGlwVyAtIDQsIGFwcHJveFggKyAxMCk7CiAgICAgICAgdGlwLnN0eWxlLmxl
ZnQgPSBgJHtNYXRoLnJvdW5kKGxlZnQpfXB4YDsKICAgICAgfSk7CgogICAgICAkKCcjaGlzdC1z
dmcnKS5hZGRFdmVudExpc3RlbmVyKCdtb3VzZWxlYXZlJywgKCkgPT4gewogICAgICAgICQoJyNo
aXN0LXRvb2x0aXAnKS5jbGFzc0xpc3QucmVtb3ZlKCdzaG93Jyk7CiAgICAgICAgJCQoJyNoaXN0
LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgn
YWN0aXZlJykpOwogICAgICB9KTsKCiAgICAgIGRyYXdXYXZlKCk7CgogICAgICAvKiBVcGRhdGUg
ZHluYW1pYyBtZXRyaWNzIGluc2lkZSBleGlzdGluZyBjYXJkL3JvdyAqLwogICAgICBmdW5jdGlv
biB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25zdCBlbCA9IGNv
bnRhaW5lci5xdWVyeVNlbGVjdG9yKCdbZGF0YS1maWVsZD0ibmV0LWJhZGdlIl0nKTsKICAgICAg
ICBpZiAoIWVsKSByZXR1cm47CiAgICAgICAgY29uc3Qgc3RhY2sgPSB1c2VyLmFjY2Vzc19zdGFj
ayB8fCAnaWRsZSc7CiAgICAgICAgY29uc3QgbGFzdCA9IHVzZXIubGFzdF9hY2Nlc3Nfc3RhY2sg
fHwgJyc7CiAgICAgICAgY29uc3Qga2V5ID0gYCR7c3RhY2t9OiR7bGFzdH1gOwogICAgICAgIGlm
IChlbC5kYXRhc2V0Lm5ldEtleSA9PT0ga2V5KSByZXR1cm47CiAgICAgICAgZWwuZGF0YXNldC5u
ZXRLZXkgPSBrZXk7CiAgICAgICAgaWYgKHN0YWNrID09PSAnaXB2NicpIHsKICAgICAgICAgIGVs
LmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY2JzsKICAgICAgICAgIGVsLnRleHRDb250ZW50
ID0gJ0lQdjYnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN6YCa6L+HIElQdjYg5o6l5YWl
JzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnaXB2NCcpIHsKICAgICAgICAgIGVsLmNs
YXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY0JzsKICAgICAgICAgIGVsLnRleHRDb250ZW50ID0g
J0lQdjQnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN6YCa6L+HIElQdjQg5o6l5YWlJzsK
ICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnZHVhbCcpIHsKICAgICAgICAgIGVsLmNsYXNz
TmFtZSA9ICduZXQtYmFkZ2UgbmV0LWR1YWwnOwogICAgICAgICAgZWwudGV4dENvbnRlbnQgPSAn
5Y+M5qCIIHY0K3Y2JzsKICAgICAgICAgIGVsLnRpdGxlID0gJ+W9k+WJjeWQjOaXtuWtmOWcqCBJ
UHY0IOS4jiBJUHY2IOa1gemHjyc7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGNvbnN0IGxh
c3RNYXAgPSB7IGlwdjY6ICdJUHY2JywgaXB2NDogJ0lQdjQnLCBkdWFsOiAn5Y+M5qCIJyB9Owog
ICAgICAgICAgZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRnZSBuZXQtaWRsZSc7CiAgICAgICAgICBl
bC50ZXh0Q29udGVudCA9ICfnqbrpl7InOwogICAgICAgICAgZWwudGl0bGUgPSBg6LaF6L+HIDYw
IOenkuaXoOa1gemHjyDCtyDkuIrmrKHmjqXlhaXvvJoke2xhc3RNYXBbbGFzdF0gfHwgJ+aaguaX
oOiusOW9lSd9YDsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGZpbGxVc2VyTm9k
ZShjb250YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25zdCBxID0gcXVvdGFQYXJ0cyh1c2VyKTsK
ICAgICAgICBjb25zdCBzZXRUeHQgPSAoZmllbGQsIHZhbCkgPT4gewogICAgICAgICAgY29uc3Qg
ZWwgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcihgW2RhdGEtZmllbGQ9IiR7ZmllbGR9Il1gKTsK
ICAgICAgICAgIGlmIChlbCkgZWwudGV4dENvbnRlbnQgPSB2YWw7CiAgICAgICAgfTsKICAgICAg
ICB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIpOwogICAgICAgIHNldFR4dCgnc3BlZWQn
LCBmb3JtYXRTcGVlZCh1c2VyLnNwZWVkX2JwcykpOwogICAgICAgIHNldFR4dCgndXBsb2FkJywg
Zm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ2Rvd25sb2Fk
JywgZm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcykpOwogICAgICAgIHNldFR4dCgndXBk
b3duJywgYCR7Zm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMo
dXNlci5kb3dubG9hZF9ieXRlcyl9YCk7CiAgICAgICAgc2V0VHh0KCd1c2VkJywgZm9ybWF0Qnl0
ZXModXNlci51c2VkX2J5dGVzKSk7CiAgICAgICAgc2V0VHh0KCdxdW90YS1sZWZ0JywgdXNlci51
c2VzX3NlcnZlcl9xdW90YQogICAgICAgICAgPyBg5YWx5Lqr5rGg5bey55SoICR7Zm9ybWF0Qnl0
ZXMocS51c2VkKX1gCiAgICAgICAgICA6IGDmnKzmnIjlt7LnlKggJHtmb3JtYXRCeXRlcyhxLnVz
ZWQpfWApOwogICAgICAgIHNldFR4dCgncXVvdGEtcmlnaHQnLCB1c2VyLnVzZXNfc2VydmVyX3F1
b3RhCiAgICAgICAgICA/IGDlhbHkuqsgJHtmb3JtYXRCeXRlcyhxLnRvdGFsKX0gwrcg5Ymp5L2Z
ICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YAogICAgICAgICAg
OiBg6ZmQ6aKdICR7Zm9ybWF0Qnl0ZXMocS50b3RhbCl9IMK3IOWJqeS9mSAke2Zvcm1hdEJ5dGVz
KHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWApOwogICAgICAgIHNldFR4dCgndC1xdW90
YS11c2VkJywgZm9ybWF0Qnl0ZXMocS51c2VkKSk7CiAgICAgICAgc2V0VHh0KCd0LXF1b3RhLXRv
dGFsJywgZm9ybWF0Qnl0ZXMocS50b3RhbCkpOwogICAgICAgIHNldFR4dCgndC1xdW90YS1zdWIn
LCBgJHt1c2VyLnVzZXNfc2VydmVyX3F1b3RhID8gJ+WFseS6q+acjeWKoeWZqOaciOa1gemHjycg
OiAn5Liq5Lq66ZmQ6aKdJ30gwrcg5Y+v55SoICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNwbGF5X3Jl
bWFpbmluZ19ieXRlcyl9YCk7CiAgICAgICAgY29uc3QgYmFyID0gY29udGFpbmVyLnF1ZXJ5U2Vs
ZWN0b3IoJ1tkYXRhLWZpZWxkPSJiYXIiXScpOwogICAgICAgIGlmIChiYXIpIHsKICAgICAgICAg
IGJhci5zdHlsZS53aWR0aCA9IGAke3EucGN0LnRvRml4ZWQoMil9JWA7CiAgICAgICAgICBiYXIu
Y2xhc3NOYW1lID0gYGJhciR7cS5sZXZlbCA/ICcgJyArIHEubGV2ZWwgOiAnJ31gOwogICAgICAg
IH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyVXNlcnMoKSB7CiAgICAgICAgY29uc3Qg
dXNlcnMgPSBzdGF0ZS51c2VyczsKICAgICAgICBpZiAoIXVzZXJzLmxlbmd0aCkgewogICAgICAg
ICAgY2FyZHNCb3guaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9Imdy
aWQtY29sdW1uOjEgLyAtMSI+5pqC5peg55So5oi377yM54K55Ye75Y+z5LiK6KeS44CM77yLIOaW
sOW7uueUqOaIt+OAjeW8gOWnizwvZGl2Pic7CiAgICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1M
ID0gJzx0cj48dGQgY29sc3Bhbj0iOSIgc3R5bGU9InRleHQtYWxpZ246Y2VudGVyO2NvbG9yOnZh
cigtLW11dGVkKTtwYWRkaW5nOjQwcHgiPuaaguaXoOeUqOaItzwvdGQ+PC90cj4nOwogICAgICAg
ICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY2FyZHNCb3guaW5uZXJIVE1MID0gdXNlcnMu
bWFwKHUgPT4gewogICAgICAgICAgY29uc3QgaW5pdGlhbCA9IGVzY2FwZUh0bWwoKHUudXNlcm5h
bWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKTsKICAgICAgICAgIGNvbnN0IHVu
YW1lID0gZXNjYXBlSHRtbCh1LnVzZXJuYW1lKTsKICAgICAgICAgIHJldHVybiBgPGFydGljbGUg
Y2xhc3M9InUtY2FyZCR7dS5lbmFibGVkID8gJycgOiAnIGlzLWRpc2FibGVkJ30iIGRhdGEtY2Fy
ZC11c2VyPSIke3VuYW1lfSI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtdG9wIj4KICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ1LWlkIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2
YXRhciR7dS5pc19hZG1pbiA/ICcgYWRtJyA6ICcnfSI+JHtpbml0aWFsfTwvZGl2PgogICAgICAg
ICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJ1LW5hbWUtcm93Ij4KICAgICAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0idS1u
YW1lIj4ke3VuYW1lfTwvc3Bhbj4KICAgICAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0idS1y
b2xlIj4ke3UuaXNfYWRtaW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfTwvc3Bhbj4K
ICAgICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICAgICR7dS5ub3RlID8gYDxk
aXYgY2xhc3M9InUtbm90ZSI+JHtlc2NhcGVIdG1sKHUubm90ZSl9PC9kaXY+YCA6ICcnfQogICAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXBvcnRzIj4ke2VzY2FwZUh0bWwocG9ydHNUZXh0
KHUpKX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtYmFkZ2VzIj4KICAgICAgICAgICAgICAgIDxzcGFu
IGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66Zey
PC9zcGFuPgogICAgICAgICAgICAgICAgJHtzdGF0dXNCYWRnZUh0bWwodSl9CiAgICAgICAgICAg
ICAgICAke21vZGVCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke2V4cGlyeUJhZGdlSHRt
bCh1KX0KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAg
ICA8ZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICAg
ICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtbGVmdCI+PC9zcGFuPgogICAgICAgICAgICAgICAg
PHNwYW4gZGF0YS1maWVsZD0icXVvdGEtcmlnaHQiPjwvc3Bhbj4KICAgICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo2cHggMCAw
Ij48ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmllbGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rp
dj48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXN0
YXRzIj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuWunuaXtumAn+W6pjwvc3Bhbj48c3Ryb25n
IGRhdGEtZmllbGQ9InNwZWVkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2
PjxzcGFuPuS4iuS8oDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJv
bmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuIvovb08L3NwYW4+PHN0cm9uZyBk
YXRhLWZpZWxkPSJkb3dubG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRp
dj48c3Bhbj7kuKrkurrlt7LnlKg8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8
L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNz
PSJ1LWZvb3QiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiF
PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5
cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h
55CGPC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9hcnRpY2xlPmA7CiAg
ICAgICAgfSkuam9pbignJyk7CgogICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSB1c2Vycy5t
YXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgodS51c2VybmFt
ZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAgY29uc3QgdW5h
bWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgcmV0dXJuIGA8dHIgZGF0YS1y
b3ctdXNlcj0iJHt1bmFtZX0iPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0idC11c2VyIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5pc19h
ZG1pbiA/ICcgYWRtJyA6ICcnfSI+JHtpbml0aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRp
dj4KICAgICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NjUwIj4ke3VuYW1l
fTwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQt
c2l6ZToxMXB4Ij4ke3UuaXNfYWRtaW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDC
tyAke2VzY2FwZUh0bWwocG9ydHNUZXh0KHUpKX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+
JHtzdGF0dXNCYWRnZUh0bWwodSl9PC90ZD4KICAgICAgICAgICAgPHRkPjxzcGFuIGNsYXNzPSJu
ZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPjwv
dGQ+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LW1ldGEtY29s
Ij4KICAgICAgICAgICAgICAgICR7dS5ub3RlID8gYDxzcGFuIHN0eWxlPSJmb250LXNpemU6MTJw
eCI+JHtlc2NhcGVIdG1sKHUubm90ZSl9PC9zcGFuPmAgOiAnJ30KICAgICAgICAgICAgICAgIDxk
aXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6NXB4O2ZsZXgtd3JhcDp3cmFwIj4ke21vZGVCYWRn
ZUh0bWwodSl9JHtleHBpcnlCYWRnZUh0bWwodSl9PC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+
CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJzcGVlZCI+4oCU
PC90ZD4KICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9InVwZG93biI+4oCUPC90ZD4KICAgICAg
ICAgICAgPHRkIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZD4KICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXF1b3RhIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xh
c3M9InQtcXVvdGEtdG9wIj48c3BhbiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXVzZWQiPuKAlDwvc3Bh
bj48c3BhbiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXRvdGFsIj7igJQ8L3NwYW4+PC9kaXY+CiAgICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo1cHggMCA0cHgiPjxk
aXYgY2xhc3M9ImJhciIgZGF0YS1maWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvZGl2Pjwv
ZGl2PgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXNpemU6
MTFweCIgZGF0YS1maWVsZD0idC1xdW90YS1zdWIiPuKAlDwvZGl2PgogICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRp
diBjbGFzcz0idC1hY3Rpb25zIj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBz
bSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+
5aSN5Yi26K6i6ZiFPC9idXR0b24+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4g
c20gcHJpbWFyeSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9
IiR7dW5hbWV9Ij7nrqHnkIY8L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPC90ZD4KICAgICAgICAgIDwvdHI+YDsKICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcmVuZGVyKGRhdGEpIHsKICAgICAgICBzdGF0ZS51c2VycyA9IGRhdGEu
dXNlcnMgfHwgW107CiAgICAgICAgc3RhdGUudG9kYXlDbiA9IGRhdGEudG9kYXlfY24gfHwgJyc7
CgogICAgICAgIGNvbnN0IHRvdGFscyA9IGRhdGEudG90YWxzIHx8IHt9OwogICAgICAgIGNvbnN0
IGVuYWJsZWRDb3VudCA9IHN0YXRlLnVzZXJzLmZpbHRlcih1ID0+IHUuZW5hYmxlZCkubGVuZ3Ro
OwoKICAgICAgICAkKCcjYWRtaW4tbmFtZScpLnRleHRDb250ZW50ID0gYOeuoeeQhuWRmCAke2Rh
dGEuYWRtaW4gfHwgJ2FkbWluJ31gOwogICAgICAgICQoJyN1cGRhdGVkJykudGV4dENvbnRlbnQg
PSBkYXRhLnJlZnJlc2hlZF9hdAogICAgICAgICAgPyBg5pu05paw5LqOICR7bmV3IERhdGUoZGF0
YS5yZWZyZXNoZWRfYXQpLnRvTG9jYWxlVGltZVN0cmluZygpfWAKICAgICAgICAgIDogJ+W3sui/
nuaOpSc7CgogICAgICAgIC8qIFRvcC1sZWZ0OiBsaXZlIHNwZWVkICsgd2F2ZWZvcm0gKi8KICAg
ICAgICBjb25zdCBzcGVlZEJwcyA9IE51bWJlcih0b3RhbHMuc3BlZWRfYnBzIHx8IDApOwogICAg
ICAgICQoJyNsaXZlLXNwZWVkJykudGV4dENvbnRlbnQgPSBmb3JtYXRTcGVlZCh0b3RhbHMuc3Bl
ZWRfYnBzKTsKICAgICAgICAkKCcjYWN0aXZlLXVzZXJzLWJhZGdlJykudGV4dENvbnRlbnQgPSBg
5ZCv55SoICR7ZW5hYmxlZENvdW50fSAvICR7dG90YWxzLnVzZXJfY291bnQgPz8gc3RhdGUudXNl
cnMubGVuZ3RofSDkurpgOwogICAgICAgIHN0YXRlLndhdmUuc2hpZnQoKTsKICAgICAgICBzdGF0
ZS53YXZlLnB1c2goTnVtYmVyLmlzRmluaXRlKHNwZWVkQnBzKSAmJiBzcGVlZEJwcyA+PSAwID8g
c3BlZWRCcHMgOiAwKTsKICAgICAgICBkcmF3V2F2ZSgpOwoKICAgICAgICAvKiBCb3R0b20tbGVm
dDogc2VydmVyIG1vbnRobHkgcXVvdGEgZG9udXQgKyA0LXJvdyBLViAqLwogICAgICAgIGNvbnN0
IHNydlRvdGFsID0gTnVtYmVyKGRhdGEuc2VydmVyX21vbnRobHlfcXVvdGFfYnl0ZXMgfHwgMCk7
CiAgICAgICAgY29uc3Qgc3J2VXNlZCA9IE51bWJlcih0b3RhbHMudXNlZF9ieXRlcyB8fCAwKTsK
ICAgICAgICBjb25zdCBzcnZSZW0gPSBOdW1iZXIoZGF0YS5zZXJ2ZXJfbW9udGhseV9yZW1haW5p
bmdfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2UGN0ID0gc3J2VG90YWwgPiAwID8gTWF0
aC5taW4oMTAwLCAoc3J2VXNlZCAvIHNydlRvdGFsKSAqIDEwMCkgOiAwOwogICAgICAgIGNvbnN0
IHJlc2V0RGF5ID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMzEsIE51bWJlcihkYXRhLmJpbGxpbmdf
cmVzZXRfZGF5IHx8IDEpKSk7CiAgICAgICAgY29uc3QgdHJhZmZpY01vbnRoID0gZGF0YS50cmFm
ZmljX21vbnRoIHx8ICfigJQnOwoKICAgICAgICBjb25zdCB0b2RheVBhcnRzID0gcGFyc2VZbWRQ
YXJ0cyhnZXRUb2RheUNuKCkpOwogICAgICAgIGxldCBkYXlzVG9SZXNldCA9IG51bGw7CiAgICAg
ICAgbGV0IG5leHRSZXNldFN0ciA9ICcnOwogICAgICAgIGlmICh0b2RheVBhcnRzKSB7CiAgICAg
ICAgICBjb25zdCBbdHksIHRtLCB0ZF0gPSB0b2RheVBhcnRzOwogICAgICAgICAgY29uc3QgY3Vy
UmVzZXQgPSBNYXRoLm1pbihyZXNldERheSwgZGF5c0luTW9udGgodHksIHRtKSk7CiAgICAgICAg
ICBsZXQgcnkgPSB0eSwgcm0gPSB0bSwgcmQgPSBjdXJSZXNldDsKICAgICAgICAgIGlmICh0ZCA+
PSBjdXJSZXNldCkgewogICAgICAgICAgICBpZiAodG0gPT09IDEyKSB7IHJ5ID0gdHkgKyAxOyBy
bSA9IDE7IH0gZWxzZSB7IHJtID0gdG0gKyAxOyB9CiAgICAgICAgICAgIHJkID0gTWF0aC5taW4o
cmVzZXREYXksIGRheXNJbk1vbnRoKHJ5LCBybSkpOwogICAgICAgICAgfQogICAgICAgICAgZGF5
c1RvUmVzZXQgPSBNYXRoLnJvdW5kKChEYXRlLlVUQyhyeSwgcm0gLSAxLCByZCkgLSBEYXRlLlVU
Qyh0eSwgdG0gLSAxLCB0ZCkpIC8gODY0MDAwMDApOwogICAgICAgICAgbmV4dFJlc2V0U3RyID0g
Zm10WW1kKHJ5LCBybSwgcmQpOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgcmVzZXRCdG4gPSAk
KCcjZ290by1zZXR0aW5ncy1idG4nKTsKICAgICAgICByZXNldEJ0bi50ZXh0Q29udGVudCA9IGRh
eXNUb1Jlc2V0ICE9PSBudWxsID8gYOWJqeS9mSAke2RheXNUb1Jlc2V0fSDlpKnph43nva5gIDog
J+i0puWNleS4juiuvue9ric7CiAgICAgICAgcmVzZXRCdG4udGl0bGUgPSBuZXh0UmVzZXRTdHIK
ICAgICAgICAgID8gYOS4i+asoemHjee9ru+8miR7bmV4dFJlc2V0U3Ryfe+8iFVUQys477yM5q+P
5pyIICR7cmVzZXREYXl9IOaXpe+8icK3IOW9k+WJjeWRqOacn++8miR7dHJhZmZpY01vbnRofSDC
tyDngrnlh7vliY3lvoDotKbljZXkuI7orr7nva5gCiAgICAgICAgICA6IGDmr4/mnIggJHtyZXNl
dERheX0g5pel77yIVVRDKzjvvInph43nva4gwrcg54K55Ye75YmN5b6A6LSm5Y2V5LiO6K6+572u
YDsKCiAgICAgICAgY29uc3QgcmluZ0NpcmMgPSAyICogTWF0aC5QSSAqIDQ4OwogICAgICAgIGNv
bnN0IHJpbmdFbCA9ICQoJyNzZXJ2ZXItcXVvdGEtcmluZycpOwogICAgICAgIHJpbmdFbC5zZXRB
dHRyaWJ1dGUoJ3N0cm9rZS1kYXNoYXJyYXknLCByaW5nQ2lyYy50b0ZpeGVkKDIpKTsKICAgICAg
ICBpZiAoc3J2UGN0IDw9IDApIHsKICAgICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9r
ZS1kYXNob2Zmc2V0JywgcmluZ0NpcmMudG9GaXhlZCgyKSk7CiAgICAgICAgICByaW5nRWwuc3R5
bGUub3BhY2l0eSA9ICcwJzsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgcmluZ0VsLnNldEF0
dHJpYnV0ZSgnc3Ryb2tlLWRhc2hvZmZzZXQnLCAocmluZ0NpcmMgKiAoMSAtIHNydlBjdCAvIDEw
MCkpLnRvRml4ZWQoMikpOwogICAgICAgICAgcmluZ0VsLnN0eWxlLm9wYWNpdHkgPSAnMSc7CiAg
ICAgICAgfQogICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ2NsYXNzJywgYGRvbnV0LWFyYyR7
c3J2UGN0ID49IDEwMCA/ICcgZGFuZ2VyJyA6IHNydlBjdCA+PSA4MCA/ICcgd2FybicgOiAnJ31g
KTsKCiAgICAgICAgJCgnI3NlcnZlci1xdW90YS1wY3QnKS50ZXh0Q29udGVudCA9IGAke3NydlBj
dC50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNzZXJ2ZXItcXVvdGEnKS50ZXh0Q29udGVudCA9
IGZvcm1hdEJ5dGVzKHNydlRvdGFsKTsKICAgICAgICAkKCcjdG90YWwtdXNlZCcpLnRleHRDb250
ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2VXNlZCk7CiAgICAgICAgJCgnI3NlcnZlci11cGRvd24nKS50
ZXh0Q29udGVudCA9IGAke2Zvcm1hdEJ5dGVzKHRvdGFscy51cGxvYWRfYnl0ZXMpfSAvICR7Zm9y
bWF0Qnl0ZXModG90YWxzLmRvd25sb2FkX2J5dGVzKX1gOwogICAgICAgIGNvbnN0IHJlbUVsID0g
JCgnI3NlcnZlci1yZW1haW5pbmcnKTsKICAgICAgICByZW1FbC50ZXh0Q29udGVudCA9IGZvcm1h
dEJ5dGVzKHNydlJlbSk7CiAgICAgICAgcmVtRWwuY2xhc3NOYW1lID0gc3J2UmVtIDw9IDAgPyAn
ZGFuZ2VyJyA6ICdnb29kJzsKCiAgICAgICAgLyogU2V0dGluZ3MgdGFiIGh5ZHJhdGlvbiAob25s
eSB3aGVuIG5vdCBkaXJ0eSkgKi8KICAgICAgICAkKCcjc2V0dGluZ3MtY3ljbGUtbm90ZScpLnRl
eHRDb250ZW50ID0gYOW9k+WJjeWRqOacn++8miR7dHJhZmZpY01vbnRofe+8iFVUQys477yJYDsK
ICAgICAgICBpZiAoIXN0YXRlLnNldHRpbmdzRGlydHkpIHsKICAgICAgICAgICQoJyNzZXQtcXVv
dGEtdGInKS52YWx1ZSA9IGRhdGEuc2VydmVyX21vbnRobHlfcXVvdGFfdGIgPz8gNDsKICAgICAg
ICAgICQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUgPSByZXNldERheTsKICAgICAgICAgIHN0YXRl
LmF1dG9EaXNhYmxlID0gQm9vbGVhbihkYXRhLmF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKTsKICAg
ICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICAgICAgc3RhdGUuc2V0dGluZ3NI
eWRyYXRlZCA9IHRydWU7CiAgICAgICAgfQoKICAgICAgICAvKiBVc2VycyBzZWN0aW9uICovCiAg
ICAgICAgc3luY0hpc3RvcnlVc2VyT3B0aW9ucygpOwogICAgICAgICQoJyN1c2Vycy10aXRsZScp
LnRleHRDb250ZW50ID0gYOeUqOaIt+S4jumineW6pu+8iCR7dG90YWxzLnVzZXJfY291bnQgPz8g
c3RhdGUudXNlcnMubGVuZ3Rofe+8iWA7CiAgICAgICAgY29uc3Qgc2lnID0gYCR7c3RhdGUudG9k
YXlDbn06OmAgKyBzdGF0ZS51c2Vycy5tYXAodSA9PiBbCiAgICAgICAgICB1LnVzZXJuYW1lLCB1
LmlzX2FkbWluID8gMSA6IDAsIHUuZW5hYmxlZCA/IDEgOiAwLCB1LmRpc2FibGVkX3JlYXNvbiB8
fCAnJywKICAgICAgICAgIHUubm90ZSB8fCAnJywgdS5leHBpcmVzX2F0IHx8ICcnLCB1LnN1Yl9t
b2RlIHx8ICdjYW1wdXMnLAogICAgICAgICAgdS5oeXN0ZXJpYTJfcG9ydCwgdS50dWljX3BvcnQg
fHwgJycsIHUudXNlc19zZXJ2ZXJfcXVvdGEgPyAxIDogMAogICAgICAgIF0uam9pbignOicpKS5q
b2luKCd8Jyk7CgogICAgICAgIGlmIChzaWcgIT09IHN0YXRlLnNpZ25hdHVyZSkgewogICAgICAg
ICAgc3RhdGUuc2lnbmF0dXJlID0gc2lnOwogICAgICAgICAgcmVuZGVyVXNlcnMoKTsKICAgICAg
ICB9CgogICAgICAgIHN0YXRlLnVzZXJzLmZvckVhY2godSA9PiB7CiAgICAgICAgICBjb25zdCBj
YXJkID0gY2FyZHNCb3gucXVlcnlTZWxlY3RvcihgW2RhdGEtY2FyZC11c2VyPSIke0NTUy5lc2Nh
cGUodS51c2VybmFtZSl9Il1gKTsKICAgICAgICAgIGlmIChjYXJkKSBmaWxsVXNlck5vZGUoY2Fy
ZCwgdSk7CiAgICAgICAgICBjb25zdCByb3cgPSB0YWJsZUJvZHkucXVlcnlTZWxlY3RvcihgW2Rh
dGEtcm93LXVzZXI9IiR7Q1NTLmVzY2FwZSh1LnVzZXJuYW1lKX0iXWApOwogICAgICAgICAgaWYg
KHJvdykgZmlsbFVzZXJOb2RlKHJvdywgdSk7CiAgICAgICAgfSk7CgogICAgICAgIGNvbnN0IGRy
U2lnID0gc3RhdGUudXNlcnMubWFwKHUgPT4gYCR7dS51c2VybmFtZX06JHsodS5kaXJlY3RfcnVs
ZV9ncm91cHMgfHwgW10pLmpvaW4oJywnKX1gKS5qb2luKCd8Jyk7CiAgICAgICAgaWYgKGRyU2ln
ICE9PSBzdGF0ZS51c2Vyc0RpcmVjdFNpZykgewogICAgICAgICAgc3RhdGUudXNlcnNEaXJlY3RT
aWcgPSBkclNpZzsKICAgICAgICAgIGlmIChzdGF0ZS5hY3RpdmVUYWIgPT09ICdydWxlcycgJiYg
c3RhdGUuZHJMb2FkZWQpIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9Cgog
ICAgICBhc3luYyBmdW5jdGlvbiBsb2FkKHNob3dFcnJvciA9IHRydWUpIHsKICAgICAgICBpZiAo
c3RhdGUubG9hZGluZykgcmV0dXJuOwogICAgICAgIHN0YXRlLmxvYWRpbmcgPSB0cnVlOwogICAg
ICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL3VzZXJzJyk7
CiAgICAgICAgICBzZXRFcnJvcignJyk7CiAgICAgICAgICByZW5kZXIoZGF0YSk7CiAgICAgICAg
fSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICBpZiAoc2hvd0Vycm9yKSBzZXRFcnJvcihlcnIubWVz
c2FnZSk7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmxvYWRpbmcgPSBmYWxz
ZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIG11dGF0ZShwYXRoLCBt
ZXRob2QsIGJvZHksIHN1Y2Nlc3NNc2cpIHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJu
IG51bGw7CiAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAg
IGNvbnN0IHJlcyA9IGF3YWl0IHJlcXVlc3QocGF0aCwgewogICAgICAgICAgICBtZXRob2QsCiAg
ICAgICAgICAgIGJvZHk6IGJvZHkgPT09IHVuZGVmaW5lZCA/IHVuZGVmaW5lZCA6IEpTT04uc3Ry
aW5naWZ5KGJvZHkpCiAgICAgICAgICB9KTsKICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2Fz
dChzdWNjZXNzTXNnKTsKICAgICAgICAgIGF3YWl0IGxvYWQodHJ1ZSk7CiAgICAgICAgICByZXR1
cm4gcmVzIHx8IHsgb2s6IHRydWUgfTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAg
IHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJldHVybiBudWxsOwogICAgICAg
IH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAgfQogICAg
ICB9CgogICAgICAvKiBWaWV3IE1vZGUgVG9nZ2xlICovCiAgICAgIGZ1bmN0aW9uIHNldFZpZXdN
b2RlKG1vZGUpIHsKICAgICAgICBzdGF0ZS52aWV3TW9kZSA9IG1vZGU7CiAgICAgICAgY2FyZHNC
b3guc3R5bGUuZGlzcGxheSA9IG1vZGUgPT09ICdjYXJkJyA/ICdncmlkJyA6ICdub25lJzsKICAg
ICAgICB0YWJsZUJveC5zdHlsZS5kaXNwbGF5ID0gbW9kZSA9PT0gJ3RhYmxlJyA/ICdibG9jaycg
OiAnbm9uZSc7CiAgICAgICAgJCgnI21vZGUtY2FyZCcpLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2
ZScsIG1vZGUgPT09ICdjYXJkJyk7CiAgICAgICAgJCgnI21vZGUtdGFibGUnKS5jbGFzc0xpc3Qu
dG9nZ2xlKCdhY3RpdmUnLCBtb2RlID09PSAndGFibGUnKTsKICAgICAgfQogICAgICAkKCcjbW9k
ZS1jYXJkJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzZXRWaWV3TW9kZSgnY2Fy
ZCcpKTsKICAgICAgJCgnI21vZGUtdGFibGUnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgp
ID0+IHNldFZpZXdNb2RlKCd0YWJsZScpKTsKCiAgICAgIC8qIE1hbmFnZSBEcmF3ZXIgKi8KICAg
ICAgZnVuY3Rpb24gb3BlbkRyYXdlcih1c2VyKSB7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNlciA9
IHVzZXIudXNlcm5hbWU7CiAgICAgICAgJCgnI2QtbmFtZScpLnRleHRDb250ZW50ID0gdXNlci51
c2VybmFtZTsKICAgICAgICAkKCcjZC1yb2xlJykudGV4dENvbnRlbnQgPSBgJHt1c2VyLmlzX2Fk
bWluID8gJ+euoeeQhuWRmCcgOiAn5pmu6YCa55So5oi3J30gwrcgJHtwb3J0c1RleHQodXNlcil9
YDsKICAgICAgICAkKCcjZC1ub3RlJykudmFsdWUgPSB1c2VyLm5vdGUgfHwgJyc7CiAgICAgICAg
JCgnI2QtcXVvdGEnKS52YWx1ZSA9IHVzZXIucXVvdGFfZ2IgPz8gMDsKICAgICAgICAkKCcjZC1t
b2RlJykudmFsdWUgPSB1c2VyLnN1Yl9tb2RlID09PSAnbm9ybWFsJyA/ICdub3JtYWwnIDogJ2Nh
bXB1cyc7CiAgICAgICAgJCgnI2QtZXhwJykudmFsdWUgPSB1c2VyLmlzX2FkbWluID8gJycgOiAo
dXNlci5leHBpcmVzX2F0IHx8ICcnKTsKCiAgICAgICAgJCgnI2QtZXhwLWZpZWxkJykuc3R5bGUu
ZGlzcGxheSA9IHVzZXIuaXNfYWRtaW4gPyAnbm9uZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2Qt
ZGFuZ2VyLXpvbmUnKS5zdHlsZS5kaXNwbGF5ID0gdXNlci5pc19hZG1pbiA/ICdub25lJyA6ICdn
cmlkJzsKICAgICAgICAkKCcjZC10b2dnbGUtYnRuJykudGV4dENvbnRlbnQgPSB1c2VyLmVuYWJs
ZWQgPyAn5YGc55So6K+l55So5oi3JyA6ICflkK/nlKjor6XnlKjmiLcnOwoKICAgICAgICBkcmF3
ZXJNYXNrLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuY2xhc3NMaXN0LmFk
ZCgnb3BlbicpOwogICAgICAgIGRyYXdlci5zZXRBdHRyaWJ1dGUoJ2FyaWEtaGlkZGVuJywgJ2Zh
bHNlJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNsb3NlRHJhd2VyKCkgewogICAgICAgIGNs
b3NlRGF0ZVBpY2tlcigpOwogICAgICAgIHN0YXRlLmRyYXdlclVzZXIgPSBudWxsOwogICAgICAg
IGRyYXdlck1hc2suY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRyYXdlci5jbGFz
c0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1o
aWRkZW4nLCAndHJ1ZScpOwogICAgICB9CgogICAgICAvKiBDdXN0b20gMy1TdGVwIENhbGVuZGFy
IFBpY2tlciAoWWVhciAyMDI1LTk5OTkgLT4gTW9udGggLT4gRGF5KSAqLwogICAgICBjb25zdCBE
UF9NSU5fWUVBUiA9IDIwMjU7CiAgICAgIGNvbnN0IERQX01BWF9ZRUFSID0gOTk5OTsKICAgICAg
Y29uc3QgZHBNYXNrID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAgIGRwTWFz
ay5jbGFzc05hbWUgPSAnZHAtbWFzayc7CiAgICAgIGNvbnN0IGRwRWwgPSBkb2N1bWVudC5jcmVh
dGVFbGVtZW50KCdkaXYnKTsKICAgICAgZHBFbC5jbGFzc05hbWUgPSAnZHAtcG9wb3Zlcic7CiAg
ICAgIGRwRWwuc2V0QXR0cmlidXRlKCdyb2xlJywgJ2RpYWxvZycpOwogICAgICBkcEVsLnNldEF0
dHJpYnV0ZSgnYXJpYS1sYWJlbCcsICfpgInmi6nliLDmnJ/ml6XmnJ8nKTsKICAgICAgY29uc3Qg
ZHAgPSB7IG9wZW46IGZhbHNlLCB0YXJnZXQ6IG51bGwsIG1vZGU6ICdkYXknLCB2aWV3WWVhcjog
MjAyNSwgdmlld01vbnRoOiAxLCB5ZWFyUGFnZVN0YXJ0OiAyMDI1IH07CgogICAgICBmdW5jdGlv
biBwYXJzZVltZFBhcnRzKHN0cikgewogICAgICAgIGNvbnN0IG0gPSAvXihcZHs0fSktKFxkezJ9
KS0oXGR7Mn0pJC8uZXhlYyhzdHIgfHwgJycpOwogICAgICAgIGlmICghbSkgcmV0dXJuIG51bGw7
CiAgICAgICAgcmV0dXJuIFtOdW1iZXIobVsxXSksIE51bWJlcihtWzJdKSwgTnVtYmVyKG1bM10p
XTsKICAgICAgfQogICAgICBmdW5jdGlvbiBmbXRZbWQoeSwgbSwgZCkgewogICAgICAgIHJldHVy
biBgJHtTdHJpbmcoeSkucGFkU3RhcnQoNCwgJzAnKX0tJHtTdHJpbmcobSkucGFkU3RhcnQoMiwg
JzAnKX0tJHtTdHJpbmcoZCkucGFkU3RhcnQoMiwgJzAnKX1gOwogICAgICB9CiAgICAgIGZ1bmN0
aW9uIGRheXNJbk1vbnRoKHksIG0pIHsKICAgICAgICByZXR1cm4gbmV3IERhdGUoRGF0ZS5VVEMo
eSwgbSwgMCkpLmdldFVUQ0RhdGUoKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBhZGREYXlzQ2xh
bXBlZCh5bWQsIGRlbHRhRGF5cykgewogICAgICAgIGNvbnN0IHBhcnRzID0gcGFyc2VZbWRQYXJ0
cyh5bWQpOwogICAgICAgIGlmICghcGFydHMpIHJldHVybiB5bWQ7CiAgICAgICAgY29uc3QgZHQg
PSBuZXcgRGF0ZShEYXRlLlVUQyhwYXJ0c1swXSwgcGFydHNbMV0gLSAxLCBwYXJ0c1syXSArIGRl
bHRhRGF5cykpOwogICAgICAgIGlmIChkdC5nZXRVVENGdWxsWWVhcigpID4gRFBfTUFYX1lFQVIp
IHJldHVybiAnOTk5OS0xMi0zMSc7CiAgICAgICAgcmV0dXJuIGZtdFltZChkdC5nZXRVVENGdWxs
WWVhcigpLCBkdC5nZXRVVENNb250aCgpICsgMSwgZHQuZ2V0VVRDRGF0ZSgpKTsKICAgICAgfQog
ICAgICBmdW5jdGlvbiBhZGRZZWFyc0NsYW1wZWQoeW1kLCBkZWx0YVllYXJzKSB7CiAgICAgICAg
Y29uc3QgcGFydHMgPSBwYXJzZVltZFBhcnRzKHltZCk7CiAgICAgICAgaWYgKCFwYXJ0cykgcmV0
dXJuIHltZDsKICAgICAgICBjb25zdCBueSA9IHBhcnRzWzBdICsgZGVsdGFZZWFyczsKICAgICAg
ICBpZiAobnkgPiBEUF9NQVhfWUVBUikgcmV0dXJuICc5OTk5LTEyLTMxJzsKICAgICAgICBjb25z
dCBuZCA9IE1hdGgubWluKHBhcnRzWzJdLCBkYXlzSW5Nb250aChueSwgcGFydHNbMV0pKTsKICAg
ICAgICByZXR1cm4gZm10WW1kKG55LCBwYXJ0c1sxXSwgbmQpOwogICAgICB9CiAgICAgIGZ1bmN0
aW9uIHllYXJQYWdlU3RhcnRGb3IoeWVhcikgewogICAgICAgIGNvbnN0IGNsYW1wZWQgPSBNYXRo
Lm1heChEUF9NSU5fWUVBUiwgTWF0aC5taW4oRFBfTUFYX1lFQVIsIHllYXIpKTsKICAgICAgICBj
b25zdCBzdGFydCA9IERQX01JTl9ZRUFSICsgTWF0aC5mbG9vcigoY2xhbXBlZCAtIERQX01JTl9Z
RUFSKSAvIDEyKSAqIDEyOwogICAgICAgIHJldHVybiBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDEx
LCBzdGFydCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gcG9zaXRpb25EYXRlUGlja2VyKCkgewog
ICAgICAgIGlmICghZHAub3BlbiB8fCAhZHAudGFyZ2V0KSByZXR1cm47CiAgICAgICAgY29uc3Qg
cmVjdCA9IGRwLnRhcmdldC5nZXRCb3VuZGluZ0NsaWVudFJlY3QoKTsKICAgICAgICBjb25zdCBw
dyA9IDI5NjsKICAgICAgICBjb25zdCBwaCA9IGRwRWwub2Zmc2V0SGVpZ2h0IHx8IDMyMDsKICAg
ICAgICBjb25zdCBsZWZ0ID0gTWF0aC5tYXgoMTIsIE1hdGgubWluKHdpbmRvdy5pbm5lcldpZHRo
IC0gcHcgLSAxMiwgcmVjdC5sZWZ0KSk7CiAgICAgICAgY29uc3Qgc3BhY2VCZWxvdyA9IHdpbmRv
dy5pbm5lckhlaWdodCAtIHJlY3QuYm90dG9tOwogICAgICAgIGNvbnN0IHRvcCA9IHNwYWNlQmVs
b3cgPj0gcGggKyAxMAogICAgICAgICAgPyByZWN0LmJvdHRvbSArIDYKICAgICAgICAgIDogTWF0
aC5tYXgoMTIsIHJlY3QudG9wIC0gcGggLSA2KTsKICAgICAgICBkcEVsLnN0eWxlLmxlZnQgPSBg
JHtNYXRoLnJvdW5kKGxlZnQpfXB4YDsKICAgICAgICBkcEVsLnN0eWxlLnRvcCA9IGAke01hdGgu
cm91bmQodG9wKX1weGA7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gcmVuZGVyRGF0ZVBpY2tlcigp
IHsKICAgICAgICBjb25zdCB0b2RheUNuID0gZ2V0VG9kYXlDbigpOwogICAgICAgIGNvbnN0IHRQ
YXJ0cyA9IHBhcnNlWW1kUGFydHModG9kYXlDbikgfHwgWzIwMjUsIDEsIDFdOwogICAgICAgIGNv
bnN0IFt0WSwgdE1dID0gdFBhcnRzOwogICAgICAgIGNvbnN0IG1pbkFjdGl2ZVllYXIgPSBNYXRo
Lm1heChEUF9NSU5fWUVBUiwgdFkpOwogICAgICAgIGNvbnN0IHNlbFZhbCA9IGRwLnRhcmdldCA/
IGRwLnRhcmdldC52YWx1ZS50cmltKCkgOiAnJzsKICAgICAgICBjb25zdCBzZWxQYXJ0cyA9IHBh
cnNlWW1kUGFydHMoc2VsVmFsKTsKICAgICAgICBsZXQgaGVhZEh0bWwgPSAnJzsKICAgICAgICBs
ZXQgYm9keUh0bWwgPSAnJzsKCiAgICAgICAgaWYgKGRwLm1vZGUgPT09ICd5ZWFyJykgewogICAg
ICAgICAgY29uc3Qgc3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgTWF0aC5taW4oRFBfTUFY
X1lFQVIgLSAxMSwgZHAueWVhclBhZ2VTdGFydCkpOwogICAgICAgICAgZHAueWVhclBhZ2VTdGFy
dCA9IHN0YXJ0OwogICAgICAgICAgY29uc3QgZW5kID0gc3RhcnQgKyAxMTsKICAgICAgICAgIGhl
YWRIdG1sID0gYAogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1uYXYtZ3JvdXAiPgogICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9
InktMTAwIiB0aXRsZT0i5YmNIDEwMCDlubQiICR7c3RhcnQgPD0gRFBfTUlOX1lFQVIgPyAnZGlz
YWJsZWQnIDogJyd9PsKrPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAt
aWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieS0xMiIgdGl0bGU9IuS4iuS4gOmhtSIg
JHtzdGFydCA8PSBEUF9NSU5fWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+4oC5PC9idXR0b24+CiAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFzcz0iZHAtcmFuZ2UtbGFiZWwi
PiR7c3RhcnR94oCTJHtlbmR9PC9zcGFuPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1uYXYt
Z3JvdXAiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJi
dXR0b24iIGRhdGEtZHA9InkrMTIiIHRpdGxlPSLkuIvkuIDpobUiICR7ZW5kID49IERQX01BWF9Z
RUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7igLo8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5KzEwMCIgdGl0bGU9
IuWQjiAxMDAg5bm0IiAke2VuZCA+PSBEUF9NQVhfWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+wrs8
L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+YDsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107
CiAgICAgICAgICBmb3IgKGxldCB5ID0gc3RhcnQ7IHkgPD0gZW5kOyB5KyspIHsKICAgICAgICAg
ICAgY29uc3QgZGlzYWJsZWQgPSB5IDwgdFk7CiAgICAgICAgICAgIGNvbnN0IGlzU2VsID0gc2Vs
UGFydHMgJiYgc2VsUGFydHNbMF0gPT09IHk7CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSB5
ID09PSB0WTsKICAgICAgICAgICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7
aXNUb2RheSA/ICcgaXMtdG9kYXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9
IiB0eXBlPSJidXR0b24iIGRhdGEtZHAteWVhcj0iJHt5fSIgJHtkaXNhYmxlZCA/ICdkaXNhYmxl
ZCcgOiAnJ30+JHt5fTwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAgICAgYm9keUh0bWwg
PSBgPGRpdiBjbGFzcz0iZHAtZ3JpZC00eDMiPiR7Y2VsbHMuam9pbignJyl9PC9kaXY+YDsKICAg
ICAgICB9IGVsc2UgaWYgKGRwLm1vZGUgPT09ICdtb250aCcpIHsKICAgICAgICAgIGNvbnN0IGNh
blByZXZZZWFyID0gZHAudmlld1llYXIgPiBtaW5BY3RpdmVZZWFyOwogICAgICAgICAgY29uc3Qg
Y2FuTmV4dFllYXIgPSBkcC52aWV3WWVhciA8IERQX01BWF9ZRUFSOwogICAgICAgICAgaGVhZEh0
bWwgPSBgCiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0
b24iIGRhdGEtZHA9Im15LXByZXYiIHRpdGxlPSLkuIrkuIDlubQiICR7Y2FuUHJldlllYXIgPyAn
JyA6ICdkaXNhYmxlZCd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC10aXRsZS1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8teWVhciIgdGl0bGU9IumAieaL
qeW5tOS7vSI+JHtkcC52aWV3WWVhcn3lubQ8L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibXktbmV4dCIgdGl0bGU9
IuS4i+S4gOW5tCIgJHtjYW5OZXh0WWVhciA/ICcnIDogJ2Rpc2FibGVkJ30+4oC6PC9idXR0b24+
YDsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAgICBmb3IgKGxldCBtID0gMTsg
bSA8PSAxMjsgbSsrKSB7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0gZHAudmlld1llYXIg
PCB0WSB8fCAoZHAudmlld1llYXIgPT09IHRZICYmIG0gPCB0TSk7CiAgICAgICAgICAgIGNvbnN0
IGlzU2VsID0gc2VsUGFydHMgJiYgc2VsUGFydHNbMF0gPT09IGRwLnZpZXdZZWFyICYmIHNlbFBh
cnRzWzFdID09PSBtOwogICAgICAgICAgICBjb25zdCBpc1RvZGF5ID0gZHAudmlld1llYXIgPT09
IHRZICYmIG0gPT09IHRNOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJk
cC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3Rl
ZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1tb250aD0iJHttfSIgJHtkaXNhYmxlZCA/
ICdkaXNhYmxlZCcgOiAnJ30+JHttfeaciDwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAg
ICAgYm9keUh0bWwgPSBgPGRpdiBjbGFzcz0iZHAtZ3JpZC00eDMiPiR7Y2VsbHMuam9pbignJyl9
PC9kaXY+YDsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgY29uc3QgYXRNaW5Nb250aCA9IGRw
LnZpZXdZZWFyIDwgdFkgfHwgKGRwLnZpZXdZZWFyID09PSB0WSAmJiBkcC52aWV3TW9udGggPD0g
dE0pIHx8IChkcC52aWV3WWVhciA8PSBEUF9NSU5fWUVBUiAmJiBkcC52aWV3TW9udGggPD0gMSk7
CiAgICAgICAgICBjb25zdCBhdE1heE1vbnRoID0gZHAudmlld1llYXIgPj0gRFBfTUFYX1lFQVIg
JiYgZHAudmlld01vbnRoID49IDEyOwogICAgICAgICAgaGVhZEh0bWwgPSBgCiAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0tcHJl
diIgdGl0bGU9IuS4iuS4quaciCIgJHthdE1pbk1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8
L2J1dHRvbj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtdGl0bGUtZ3JvdXAiPgogICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRw
PSJ0by15ZWFyIiB0aXRsZT0i6YCJ5oup5bm05Lu9Ij4ke2RwLnZpZXdZZWFyfeW5tDwvYnV0dG9u
PgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9u
IiBkYXRhLWRwPSJ0by1tb250aCIgdGl0bGU9IumAieaLqeaciOS7vSI+JHtkcC52aWV3TW9udGh9
5pyIPC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJtLW5leHQiIHRpdGxlPSLkuIvk
uKrmnIgiICR7YXRNYXhNb250aCA/ICdkaXNhYmxlZCcgOiAnJ30+4oC6PC9idXR0b24+YDsKICAg
ICAgICAgIGNvbnN0IGZpcnN0RGF5ID0gbmV3IERhdGUoRGF0ZS5VVEMoZHAudmlld1llYXIsIGRw
LnZpZXdNb250aCAtIDEsIDEpKS5nZXRVVENEYXkoKTsKICAgICAgICAgIGNvbnN0IHRvdGFsRGF5
cyA9IGRheXNJbk1vbnRoKGRwLnZpZXdZZWFyLCBkcC52aWV3TW9udGgpOwogICAgICAgICAgY29u
c3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IGkgPSAwOyBpIDwgZmlyc3REYXk7IGkr
KykgY2VsbHMucHVzaCgnPHNwYW4+PC9zcGFuPicpOwogICAgICAgICAgZm9yIChsZXQgZCA9IDE7
IGQgPD0gdG90YWxEYXlzOyBkKyspIHsKICAgICAgICAgICAgY29uc3QgeW1kID0gZm10WW1kKGRw
LnZpZXdZZWFyLCBkcC52aWV3TW9udGgsIGQpOwogICAgICAgICAgICBjb25zdCBkaXNhYmxlZCA9
IHltZCA8IHRvZGF5Q247CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSB5bWQgPT09IHRvZGF5
Q247CiAgICAgICAgICAgIGNvbnN0IGlzU2VsID0geW1kID09PSBzZWxWYWw7CiAgICAgICAgICAg
IGNlbGxzLnB1c2goYDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5
JyA6ICcnfSR7aXNTZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRh
LWRwLWRheT0iJHt5bWR9IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke2R9PC9idXR0
b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9IGAKICAgICAgICAgICAgPGRp
diBjbGFzcz0iZHAtd2Vla2RheXMiPjxzcGFuPuaXpTwvc3Bhbj48c3Bhbj7kuIA8L3NwYW4+PHNw
YW4+5LqMPC9zcGFuPjxzcGFuPuS4iTwvc3Bhbj48c3Bhbj7lm5s8L3NwYW4+PHNwYW4+5LqUPC9z
cGFuPjxzcGFuPuWFrTwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtZGF5
cyI+JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0KCiAgICAgICAgZHBFbC5pbm5l
ckhUTUwgPSBgCiAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1oZWFkIj4ke2hlYWRIdG1sfTwvZGl2
PgogICAgICAgICAgJHtib2R5SHRtbH0KICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWZvb3QiPgog
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1xdWljay1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9IjMw
Ij4rMzDlpKk8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1i
dG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iOTAiPis5MOWkqTwvYnV0dG9uPgogICAg
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRh
LWRwLXF1aWNrPSIxeSI+KzHlubQ8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biBjbGVhciIgdHlwZT0iYnV0dG9uIiBkYXRh
LWRwLXF1aWNrPSJjbGVhciI+5rC45LiN6L+H5pyfPC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5g
OwogICAgICAgIHBvc2l0aW9uRGF0ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIG9w
ZW5EYXRlUGlja2VyKGlucHV0RWwpIHsKICAgICAgICBjb25zdCB0b2RheVBhcnRzID0gcGFyc2VZ
bWRQYXJ0cyhnZXRUb2RheUNuKCkpIHx8IFsyMDI1LCAxLCAxXTsKICAgICAgICBjb25zdCBzZWxQ
YXJ0cyA9IHBhcnNlWW1kUGFydHMoaW5wdXRFbC52YWx1ZS50cmltKCkpOwogICAgICAgIGNvbnN0
IGJhc2UgPSBzZWxQYXJ0cyB8fCB0b2RheVBhcnRzOwogICAgICAgIGRwLnRhcmdldCA9IGlucHV0
RWw7CiAgICAgICAgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgTWF0aC5taW4o
RFBfTUFYX1lFQVIsIGJhc2VbMF0pKTsKICAgICAgICBkcC52aWV3TW9udGggPSBNYXRoLm1heCgx
LCBNYXRoLm1pbigxMiwgYmFzZVsxXSkpOwogICAgICAgIGRwLnllYXJQYWdlU3RhcnQgPSB5ZWFy
UGFnZVN0YXJ0Rm9yKGRwLnZpZXdZZWFyKTsKICAgICAgICBkcC5tb2RlID0gJ2RheSc7CiAgICAg
ICAgZHAub3BlbiA9IHRydWU7CgogICAgICAgIGNvbnN0IGhvc3QgPSBpbnB1dEVsLmNsb3Nlc3Qo
J2RpYWxvZycpIHx8IGRvY3VtZW50LmJvZHk7CiAgICAgICAgaWYgKGRwTWFzay5wYXJlbnROb2Rl
ICE9PSBob3N0KSBob3N0LmFwcGVuZENoaWxkKGRwTWFzayk7CiAgICAgICAgaWYgKGRwRWwucGFy
ZW50Tm9kZSAhPT0gaG9zdCkgaG9zdC5hcHBlbmRDaGlsZChkcEVsKTsKICAgICAgICBkcE1hc2su
Y2xhc3NMaXN0LmFkZCgnb3BlbicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0LmFkZCgnb3Blbicp
OwogICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBjbG9z
ZURhdGVQaWNrZXIoKSB7CiAgICAgICAgaWYgKCFkcC5vcGVuKSByZXR1cm47CiAgICAgICAgZHAu
b3BlbiA9IGZhbHNlOwogICAgICAgIGRwLnRhcmdldCA9IG51bGw7CiAgICAgICAgZHBNYXNrLmNs
YXNzTGlzdC5yZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcEVsLmNsYXNzTGlzdC5yZW1vdmUoJ29w
ZW4nKTsKICAgICAgfQoKICAgICAgZHBNYXNrLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgY2xv
c2VEYXRlUGlja2VyKTsKICAgICAgd2luZG93LmFkZEV2ZW50TGlzdGVuZXIoJ3Jlc2l6ZScsIHBv
c2l0aW9uRGF0ZVBpY2tlcik7CiAgICAgIGRwRWwuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBl
ID0+IHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b24nKTsKICAg
ICAgICBpZiAoIWJ0biB8fCBidG4uZGlzYWJsZWQpIHJldHVybjsKICAgICAgICBpZiAoYnRuLmRh
dGFzZXQuZHApIHsKICAgICAgICAgIGNvbnN0IGFjdCA9IGJ0bi5kYXRhc2V0LmRwOwogICAgICAg
ICAgaWYgKGFjdCA9PT0gJ3RvLXllYXInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSB5ZWFyUGFnZVN0
YXJ0Rm9yKGRwLnZpZXdZZWFyKTsgZHAubW9kZSA9ICd5ZWFyJzsgfQogICAgICAgICAgZWxzZSBp
ZiAoYWN0ID09PSAndG8tbW9udGgnKSB7IGRwLm1vZGUgPSAnbW9udGgnOyB9CiAgICAgICAgICBl
bHNlIGlmIChhY3QgPT09ICd5LTEwMCcpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWF4KERQ
X01JTl9ZRUFSLCBkcC55ZWFyUGFnZVN0YXJ0IC0gMTAwKTsgfQogICAgICAgICAgZWxzZSBpZiAo
YWN0ID09PSAneS0xMicpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFS
LCBkcC55ZWFyUGFnZVN0YXJ0IC0gMTIpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5
KzEyJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgZHAu
eWVhclBhZ2VTdGFydCArIDEyKTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneSsxMDAn
KSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFy
UGFnZVN0YXJ0ICsgMTAwKTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAnbXktcHJldicp
IHsgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmlld1llYXIgLSAxKTsg
fQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAnbXktbmV4dCcpIHsgZHAudmlld1llYXIgPSBN
YXRoLm1pbihEUF9NQVhfWUVBUiwgZHAudmlld1llYXIgKyAxKTsgfQogICAgICAgICAgZWxzZSBp
ZiAoYWN0ID09PSAnbS1wcmV2JykgewogICAgICAgICAgICBpZiAoZHAudmlld01vbnRoID09PSAx
KSB7IGRwLnZpZXdZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnZpZXdZZWFyIC0gMSk7
IGRwLnZpZXdNb250aCA9IDEyOyB9CiAgICAgICAgICAgIGVsc2UgZHAudmlld01vbnRoIC09IDE7
CiAgICAgICAgICB9IGVsc2UgaWYgKGFjdCA9PT0gJ20tbmV4dCcpIHsKICAgICAgICAgICAgaWYg
KGRwLnZpZXdNb250aCA9PT0gMTIpIHsgZHAudmlld1llYXIgPSBNYXRoLm1pbihEUF9NQVhfWUVB
UiwgZHAudmlld1llYXIgKyAxKTsgZHAudmlld01vbnRoID0gMTsgfQogICAgICAgICAgICBlbHNl
IGRwLnZpZXdNb250aCArPSAxOwogICAgICAgICAgfQogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tl
cigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQu
ZHBZZWFyKSB7CiAgICAgICAgICBkcC52aWV3WWVhciA9IE51bWJlcihidG4uZGF0YXNldC5kcFll
YXIpOwogICAgICAgICAgZHAubW9kZSA9ICdtb250aCc7CiAgICAgICAgICByZW5kZXJEYXRlUGlj
a2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNl
dC5kcE1vbnRoKSB7CiAgICAgICAgICBkcC52aWV3TW9udGggPSBOdW1iZXIoYnRuLmRhdGFzZXQu
ZHBNb250aCk7CiAgICAgICAgICBkcC5tb2RlID0gJ2RheSc7CiAgICAgICAgICByZW5kZXJEYXRl
UGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0
YXNldC5kcERheSkgewogICAgICAgICAgaWYgKGRwLnRhcmdldCkgZHAudGFyZ2V0LnZhbHVlID0g
YnRuLmRhdGFzZXQuZHBEYXk7CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICAg
IHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwUXVpY2spIHsKICAg
ICAgICAgIGNvbnN0IHEgPSBidG4uZGF0YXNldC5kcFF1aWNrOwogICAgICAgICAgY29uc3QgdG9k
YXlDbiA9IGdldFRvZGF5Q24oKTsKICAgICAgICAgIGlmIChkcC50YXJnZXQpIHsKICAgICAgICAg
ICAgaWYgKHEgPT09ICdjbGVhcicpIGRwLnRhcmdldC52YWx1ZSA9ICcnOwogICAgICAgICAgICBl
bHNlIGlmIChxID09PSAnMzAnKSBkcC50YXJnZXQudmFsdWUgPSBhZGREYXlzQ2xhbXBlZCh0b2Rh
eUNuLCAzMCk7CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICc5MCcpIGRwLnRhcmdldC52YWx1
ZSA9IGFkZERheXNDbGFtcGVkKHRvZGF5Q24sIDkwKTsKICAgICAgICAgICAgZWxzZSBpZiAocSA9
PT0gJzF5JykgZHAudGFyZ2V0LnZhbHVlID0gYWRkWWVhcnNDbGFtcGVkKHRvZGF5Q24sIDEpOwog
ICAgICAgICAgfQogICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgfQogICAgICB9
KTsKCiAgICAgIFsnI2QtZXhwJywgJyNjLWV4cCddLmZvckVhY2goc2VsID0+IHsKICAgICAgICBj
b25zdCBlbCA9ICQoc2VsKTsKICAgICAgICBlbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgp
ID0+IG9wZW5EYXRlUGlja2VyKGVsKSk7CiAgICAgICAgZWwuYWRkRXZlbnRMaXN0ZW5lcigna2V5
ZG93bicsIGUgPT4gewogICAgICAgICAgaWYgKGUua2V5ID09PSAnRW50ZXInIHx8IGUua2V5ID09
PSAnICcpIHsKICAgICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgICBvcGVu
RGF0ZVBpY2tlcihlbCk7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAg
Y3JlYXRlRGlhbG9nLmFkZEV2ZW50TGlzdGVuZXIoJ2NhbmNlbCcsIGUgPT4gewogICAgICAgIGlm
IChkcC5vcGVuKSB7CiAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICBjbG9z
ZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAgICAgIH0pOwogICAgICBjcmVhdGVEaWFsb2cuYWRk
RXZlbnRMaXN0ZW5lcignY2xvc2UnLCBjbG9zZURhdGVQaWNrZXIpOwoKICAgICAgZHJhd2VyTWFz
ay5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGNsb3NlRHJhd2VyKTsKICAgICAgJCgnI2QtY2xv
c2UnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGNsb3NlRHJhd2VyKTsKICAgICAgJCgnI2Qt
ZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7ICQoJyNkLWV4cCcp
LnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAgZG9jdW1lbnQuYWRkRXZl
bnRMaXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewogICAgICAgIGlmIChlLmtleSA9PT0gJ0VzY2Fw
ZScpIHsKICAgICAgICAgIGlmIChkcC5vcGVuKSB7CiAgICAgICAgICAgIGUucHJldmVudERlZmF1
bHQoKTsKICAgICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgICAgIHJldHVybjsK
ICAgICAgICAgIH0KICAgICAgICAgIGlmIChzdGF0ZS5kcmF3ZXJVc2VyICE9PSBudWxsICYmICFy
ZXNldERpYWxvZy5vcGVuICYmICFkZWxldGVEaWFsb2cub3BlbiAmJiAhcmVzZXRSZXN1bHREaWFs
b2cub3BlbikgewogICAgICAgICAgICBjbG9zZURyYXdlcigpOwogICAgICAgICAgfQogICAgICAg
IH0KICAgICAgfSk7CgogICAgICAkKCcjZHJhd2VyLWZvcm0nKS5hZGRFdmVudExpc3RlbmVyKCdz
dWJtaXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAg
Y29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5k
cmF3ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICBjb25zdCBleHBp
cmVzQXQgPSB1c2VyLmlzX2FkbWluID8gJycgOiAkKCcjZC1leHAnKS52YWx1ZS50cmltKCk7CiAg
ICAgICAgaWYgKGV4cGlyZXNBdCAmJiAhL15cZHs0fS1cZHsyfS1cZHsyfSQvLnRlc3QoZXhwaXJl
c0F0KSkgewogICAgICAgICAgdG9hc3QoJ+WIsOacn+aXpeacn+agvOW8j+S4jeato+ehru+8jOiv
t+i+k+WFpSA0IOS9jeW5tOS7ve+8iFlZWVktTU0tRETvvIknLCB0cnVlKTsKICAgICAgICAgIHJl
dHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcGF5bG9hZCA9IHsKICAgICAgICAgIHF1b3Rh
X2diOiBOdW1iZXIoJCgnI2QtcXVvdGEnKS52YWx1ZSksCiAgICAgICAgICBub3RlOiAkKCcjZC1u
b3RlJykudmFsdWUudHJpbSgpLAogICAgICAgICAgZXhwaXJlc19hdDogZXhwaXJlc0F0LAogICAg
ICAgICAgc3ViX21vZGU6ICQoJyNkLW1vZGUnKS52YWx1ZQogICAgICAgIH07CiAgICAgICAgY29u
c3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBv
bmVudCh1c2VyLnVzZXJuYW1lKX0vcHJvZmlsZWAsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAg
ICAgcGF5bG9hZCwKICAgICAgICAgIGDlt7Lmm7TmlrAgJHt1c2VyLnVzZXJuYW1lfSDnmoTotYTm
lplgCiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSBjbG9zZURyYXdlcigpOwogICAgICB9KTsK
CiAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5j
ICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNl
cm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2VyLmlz
X2FkbWluKSByZXR1cm47CiAgICAgICAgY29uc3QgbmV4dEVuYWJsZWQgPSAhdXNlci5lbmFibGVk
OwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtl
bmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3N0YXR1c2AsCiAgICAgICAgICAnUEFU
Q0gnLAogICAgICAgICAgeyBlbmFibGVkOiBuZXh0RW5hYmxlZCB9LAogICAgICAgICAgYOeUqOaI
tyAke3VzZXIudXNlcm5hbWV9IOW3siR7bmV4dEVuYWJsZWQgPyAn5ZCv55SoJyA6ICflgZznlKgn
fWAKICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHsKICAgICAgICAgIGNvbnN0IHVwZGF0ZWQg
PSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdXNlci51c2VybmFtZSk7CiAg
ICAgICAgICBpZiAodXBkYXRlZCkgJCgnI2QtdG9nZ2xlLWJ0bicpLnRleHRDb250ZW50ID0gdXBk
YXRlZC5lbmFibGVkID8gJ+WBnOeUqOivpeeUqOaItycgOiAn5ZCv55So6K+l55So5oi3JzsKICAg
ICAgICB9CiAgICAgIH0pOwoKICAgICAgJCgnI2QtcmVzZXQtYnRuJykuYWRkRXZlbnRMaXN0ZW5l
cignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQo
dSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIg
fHwgdXNlci5pc19hZG1pbikgcmV0dXJuOwogICAgICAgICQoJyNyZXNldC1jb3B5JykudGV4dENv
bnRlbnQgPSBg56Gu6K6k6YeN572uICR7dXNlci51c2VybmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO
6IqC54K55a+G56CB5ZCX77yf6YeN572u5ZCO5pen6K6i6ZiF6ZO+5o6l5ZKM5pen5a+G56CB5bCG
56uL5Y2z5aSx5pWI77yM5bey6L+e5o6l6K6+5aSH5Lya6ams5LiK5pat572R44CCYDsKICAgICAg
ICByZXNldERpYWxvZy5zaG93TW9kYWwoKTsKICAgICAgfSk7CgogICAgICAkKCcjcmVzZXQtY29u
ZmlybScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIGNv
bnN0IHVzZXJuYW1lID0gc3RhdGUuZHJhd2VyVXNlcjsKICAgICAgICBpZiAoIXVzZXJuYW1lKSBy
ZXR1cm47CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vy
cy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9L3Jlc2V0LWNyZWRlbnRpYWxzYCwKICAg
ICAgICAgICdQT1NUJywKICAgICAgICAgIHt9LAogICAgICAgICAgJycKICAgICAgICApOwogICAg
ICAgIGlmIChyZXMpIHsKICAgICAgICAgIHJlc2V0RGlhbG9nLmNsb3NlKCk7CiAgICAgICAgICBz
dGF0ZS5yZXNldFJlc3VsdFVybCA9IHJlcy5zdWJzY3JpcHRpb24gfHwgJyc7CiAgICAgICAgICAk
KCcjcmVzZXQtcmVzdWx0LWNvcHknKS50ZXh0Q29udGVudCA9IGDlt7Lph43nva4gJHt1c2VybmFt
ZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB77yM5pen5Yet6K+B5bey56uL5Y2z5aSx
5pWI44CCYDsKICAgICAgICAgICQoJyNyZXNldC1yZXN1bHQtdXJsJykudGV4dENvbnRlbnQgPSBz
dGF0ZS5yZXNldFJlc3VsdFVybDsKICAgICAgICAgIGlmIChzdGF0ZS5yZXNldFJlc3VsdFVybCkg
ewogICAgICAgICAgICBhd2FpdCBjb3B5VGV4dChzdGF0ZS5yZXNldFJlc3VsdFVybCwgYCR7dXNl
cm5hbWV9IOeahOaWsOiuoumYheWcsOWdgOW3suiHquWKqOWkjeWItmApOwogICAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgICAgdG9hc3QoYCR7dXNlcm5hbWV9IOeahOiuoumYheS4juWvhueggeW3
sumHjee9rmApOwogICAgICAgICAgfQogICAgICAgICAgcmVzZXRSZXN1bHREaWFsb2cuc2hvd01v
ZGFsKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgICQoJyNyZXNldC1yZXN1bHQtY29weS1i
dG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBpZiAoc3RhdGUu
cmVzZXRSZXN1bHRVcmwpIGNvcHlUZXh0KHN0YXRlLnJlc2V0UmVzdWx0VXJsLCAn5paw6K6i6ZiF
5Zyw5Z2A5bey5aSN5Yi2Jyk7CiAgICAgIH0pOwoKICAgICAgJCgnI2QtZGVsZXRlLWJ0bicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0
ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAg
ICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVybjsKICAgICAgICAkKCcjZGVsZXRl
LWNvcHknKS50ZXh0Q29udGVudCA9IGDliKDpmaQgJHt1c2VyLnVzZXJuYW1lfSDlkI7vvIzlhbbo
rqLpmIXlnLDlnYDlkowgSHlzdGVyaWEyIC8gVFVJQyDlh63mja7lsIbnq4vljbPlpLHmlYjvvIzm
raTmk43kvZzkuI3lj6/mkqTplIDjgIJgOwogICAgICAgIGRlbGV0ZURpYWxvZy5zaG93TW9kYWwo
KTsKICAgICAgfSk7CgogICAgICAkKCcjZGVsZXRlLWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRy
YXdlclVzZXI7CiAgICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IHJl
cyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQo
dXNlcm5hbWUpfWAsCiAgICAgICAgICAnREVMRVRFJywKICAgICAgICAgIHVuZGVmaW5lZCwKICAg
ICAgICAgIGDnlKjmiLcgJHt1c2VybmFtZX0g5bey5Yig6ZmkYAogICAgICAgICk7CiAgICAgICAg
aWYgKHJlcykgewogICAgICAgICAgZGVsZXRlRGlhbG9nLmNsb3NlKCk7CiAgICAgICAgICBjbG9z
ZURyYXdlcigpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICAvKiBDYXJkICYgVGFibGUgQ2xp
Y2sgRGVsZWdhdGlvbiAqLwogICAgICBmdW5jdGlvbiBoYW5kbGVVc2VyQWN0aW9uKGUpIHsKICAg
ICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1hY3Rpb25dJyk7CiAgICAg
ICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmlu
ZCh1ID0+IHUudXNlcm5hbWUgPT09IGJ0bi5kYXRhc2V0LnVzZXIpOwogICAgICAgIGlmICghdXNl
cikgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0YXNldC5hY3Rpb24gPT09ICdjb3B5Jykgewog
ICAgICAgICAgY29weVRleHQodXNlci5zdWJzY3JpcHRpb24sIGAke3VzZXIudXNlcm5hbWV9IOea
hOiuoumYheWcsOWdgOW3suWkjeWItmApOwogICAgICAgIH0gZWxzZSBpZiAoYnRuLmRhdGFzZXQu
YWN0aW9uID09PSAnbWFuYWdlJykgewogICAgICAgICAgb3BlbkRyYXdlcih1c2VyKTsKICAgICAg
ICB9CiAgICAgIH0KICAgICAgY2FyZHNCb3guYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBoYW5k
bGVVc2VyQWN0aW9uKTsKICAgICAgdGFibGVCb2R5LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
aGFuZGxlVXNlckFjdGlvbik7CgogICAgICAvKiBDcmVhdGUgVXNlciBEaWFsb2cgKi8KICAgICAg
JCgnI2FkZC11c2VyLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAg
ICAgICQoJyNjLXVzZXJuYW1lJykudmFsdWUgPSAnJzsKICAgICAgICAkKCcjYy1xdW90YScpLnZh
bHVlID0gJzEwMCc7CiAgICAgICAgJCgnI2Mtbm90ZScpLnZhbHVlID0gJyc7CiAgICAgICAgJCgn
I2MtbW9kZScpLnZhbHVlID0gJ2NhbXB1cyc7CiAgICAgICAgJCgnI2MtZXhwJykudmFsdWUgPSAn
JzsKICAgICAgICBjcmVhdGVEaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgICAgJCgnI2MtdXNlcm5h
bWUnKS5mb2N1cygpOwogICAgICB9KTsKICAgICAgJCgnI2MtZXhwLWNsZWFyJykuYWRkRXZlbnRM
aXN0ZW5lcignY2xpY2snLCAoKSA9PiB7ICQoJyNjLWV4cCcpLnZhbHVlID0gJyc7IGNsb3NlRGF0
ZVBpY2tlcigpOyB9KTsKICAgICAgJCgnI2NyZWF0ZS1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcign
c3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAg
IGNvbnN0IHVzZXJuYW1lID0gJCgnI2MtdXNlcm5hbWUnKS52YWx1ZS50cmltKCk7CiAgICAgICAg
Y29uc3QgZXhwaXJlc0F0ID0gJCgnI2MtZXhwJykudmFsdWUudHJpbSgpOwogICAgICAgIGlmIChl
eHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAg
ICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDk
vY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAg
ICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB1c2VybmFtZSwKICAgICAg
ICAgIHF1b3RhX2diOiBOdW1iZXIoJCgnI2MtcXVvdGEnKS52YWx1ZSksCiAgICAgICAgICBub3Rl
OiAkKCcjYy1ub3RlJykudmFsdWUudHJpbSgpLAogICAgICAgICAgZXhwaXJlc19hdDogZXhwaXJl
c0F0LAogICAgICAgICAgc3ViX21vZGU6ICQoJyNjLW1vZGUnKS52YWx1ZQogICAgICAgIH07CiAg
ICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKCcvdXNlcnMnLCAnUE9TVCcsIHBheWxvYWQs
IGDnlKjmiLcgJHt1c2VybmFtZX0g5bey5Yib5bu6YCk7CiAgICAgICAgaWYgKHJlcykgY3JlYXRl
RGlhbG9nLmNsb3NlKCk7CiAgICAgIH0pOwoKICAgICAgLyogRGlhbG9nIGNsb3NlIGJ1dHRvbnMg
Ki8KICAgICAgJCQoJ1tkYXRhLWNsb3NlXScpLmZvckVhY2goYnRuID0+IHsKICAgICAgICBidG4u
YWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgICBjb25zdCBkbGcgPSAk
KGAjJHtidG4uZGF0YXNldC5jbG9zZX1gKTsKICAgICAgICAgIGlmIChkbGcgJiYgZGxnLm9wZW4p
IGRsZy5jbG9zZSgpOwogICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgIC8qIFNldHRpbmdzIEZv
cm0gKi8KICAgICAgZnVuY3Rpb24gc3luY0F1dG9EaXNhYmxlU3dpdGNoKCkgewogICAgICAgIGNv
bnN0IHN3ID0gJCgnI3NldC1hdXRvLWRpc2FibGUnKTsKICAgICAgICBzdy5jbGFzc0xpc3QudG9n
Z2xlKCdvbicsIHN0YXRlLmF1dG9EaXNhYmxlKTsKICAgICAgICBzdy5zZXRBdHRyaWJ1dGUoJ2Fy
aWEtY2hlY2tlZCcsIFN0cmluZyhzdGF0ZS5hdXRvRGlzYWJsZSkpOwogICAgICB9CiAgICAgICQo
JyNzZXQtYXV0by1kaXNhYmxlJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAg
ICAgICAgc3RhdGUuYXV0b0Rpc2FibGUgPSAhc3RhdGUuYXV0b0Rpc2FibGU7CiAgICAgICAgc3Rh
dGUuc2V0dGluZ3NEaXJ0eSA9IHRydWU7CiAgICAgICAgc3luY0F1dG9EaXNhYmxlU3dpdGNoKCk7
CiAgICAgIH0pOwogICAgICAkKCcjc2V0LXF1b3RhLXRiJykuYWRkRXZlbnRMaXN0ZW5lcignaW5w
dXQnLCAoKSA9PiB7IHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOyB9KTsKICAgICAgJCgnI3Nl
dC1yZXNldC1kYXknKS5hZGRFdmVudExpc3RlbmVyKCdpbnB1dCcsICgpID0+IHsgc3RhdGUuc2V0
dGluZ3NEaXJ0eSA9IHRydWU7IH0pOwoKICAgICAgJCgnI3NldHRpbmdzLWZvcm0nKS5hZGRFdmVu
dExpc3RlbmVyKCdzdWJtaXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0
KCk7CiAgICAgICAgY29uc3QgcXVvdGFUYiA9IE51bWJlcigkKCcjc2V0LXF1b3RhLXRiJykudmFs
dWUpOwogICAgICAgIGNvbnN0IHJlc2V0RGF5ID0gcGFyc2VJbnQoJCgnI3NldC1yZXNldC1kYXkn
KS52YWx1ZSwgMTApOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhVGIpIHx8IHF1
b3RhVGIgPD0gMCkgewogICAgICAgICAgdG9hc3QoJ+acjeWKoeWZqOaciOa1gemHj+S4iumZkOW/
hemhu+Wkp+S6jiAwJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGlmICghTnVtYmVyLmlzSW50ZWdlcihyZXNldERheSkgfHwgcmVzZXREYXkgPCAxIHx8IHJlc2V0
RGF5ID4gMzEpIHsKICAgICAgICAgIHRvYXN0KCfotKbljZXph43nva7ml6Xlv4XpobvkuLogMeKA
kzMxIOS5i+mXtOeahOaVtOaVsCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
ICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3NlcnZlci1xdW90
YScsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgewogICAgICAgICAgICBxdW90YV90Yjog
cXVvdGFUYiwKICAgICAgICAgICAgYmlsbGluZ19yZXNldF9kYXk6IHJlc2V0RGF5LAogICAgICAg
ICAgICBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YTogc3RhdGUuYXV0b0Rpc2FibGUKICAgICAgICAg
IH0sCiAgICAgICAgICAn6LSm5Y2V5LiO6YWN6aKd6K6+572u5bey5L+d5a2YJwogICAgICAgICk7
CiAgICAgICAgaWYgKHJlcykgc3RhdGUuc2V0dGluZ3NEaXJ0eSA9IGZhbHNlOwogICAgICB9KTsK
CiAgICAgIC8qIFNlcnZlciBIZWFsdGggKDVzIGluZGVwZW5kZW50IHBvbGxpbmcgdmlhIEdFVCBh
cGkvc3lzdGVtKSAqLwogICAgICBmdW5jdGlvbiBmb3JtYXRVcHRpbWUoc2VjKSB7CiAgICAgICAg
aWYgKHNlYyA9PT0gbnVsbCB8fCBzZWMgPT09IHVuZGVmaW5lZCB8fCAhTnVtYmVyLmlzRmluaXRl
KE51bWJlcihzZWMpKSB8fCBOdW1iZXIoc2VjKSA8IDApIHJldHVybiAn4oCUJzsKICAgICAgICBj
b25zdCB0b3RhbCA9IE1hdGguZmxvb3IoTnVtYmVyKHNlYykpOwogICAgICAgIGNvbnN0IGQgPSBN
YXRoLmZsb29yKHRvdGFsIC8gODY0MDApOwogICAgICAgIGNvbnN0IGggPSBNYXRoLmZsb29yKCh0
b3RhbCAlIDg2NDAwKSAvIDM2MDApOwogICAgICAgIGNvbnN0IG0gPSBNYXRoLmZsb29yKCh0b3Rh
bCAlIDM2MDApIC8gNjApOwogICAgICAgIGNvbnN0IHMgPSB0b3RhbCAlIDYwOwogICAgICAgIGlm
IChkID4gMCkgcmV0dXJuIGDlt7Lov5DooYwgJHtkfeWkqSAke2h95bCP5pe2ICR7bX3liIZgOwog
ICAgICAgIGlmIChoID4gMCkgcmV0dXJuIGDlt7Lov5DooYwgJHtofeWwj+aXtiAke2195YiGYDsK
ICAgICAgICBpZiAobSA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7bX3liIYgJHtzfeenkmA7CiAg
ICAgICAgcmV0dXJuIGDlt7Lov5DooYwgJHtzfeenkmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IHNldFN5c0Jhcih2YWxJZCwgYmFySWQsIHBjdCkgewogICAgICAgIGNvbnN0IHZhbEVsID0gJCh2
YWxJZCk7CiAgICAgICAgY29uc3QgYmFyRWwgPSAkKGJhcklkKTsKICAgICAgICBpZiAocGN0ID09
PSBudWxsIHx8IHBjdCA9PT0gdW5kZWZpbmVkIHx8ICFOdW1iZXIuaXNGaW5pdGUoTnVtYmVyKHBj
dCkpKSB7CiAgICAgICAgICB2YWxFbC50ZXh0Q29udGVudCA9ICfigJQnOwogICAgICAgICAgYmFy
RWwuc3R5bGUud2lkdGggPSAnMCUnOwogICAgICAgICAgYmFyRWwuY2xhc3NOYW1lID0gJyc7CiAg
ICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IG4gPSBNYXRoLm1heCgwLCBN
YXRoLm1pbigxMDAsIE51bWJlcihwY3QpKSk7CiAgICAgICAgdmFsRWwudGV4dENvbnRlbnQgPSBg
JHtuLnRvRml4ZWQoMSl9JWA7CiAgICAgICAgYmFyRWwuc3R5bGUud2lkdGggPSBgJHtuLnRvRml4
ZWQoMSl9JWA7CiAgICAgICAgYmFyRWwuY2xhc3NOYW1lID0gbiA+PSA5MCA/ICdkYW5nZXInIDog
biA+PSA3NSA/ICd3YXJuJyA6ICcnOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJTeXN0
ZW0oZGF0YSkgewogICAgICAgIGNvbnN0IHNiID0gZGF0YS5zaW5nX2JveCB8fCB7fTsKICAgICAg
ICBjb25zdCBiYWRnZSA9ICQoJyNzeXMtc3RhdHVzLWJhZGdlJyk7CiAgICAgICAgY29uc3Qgc3Qg
PSBTdHJpbmcoc2IuYWN0aXZlX3N0YXRlIHx8ICd1bmtub3duJyk7CiAgICAgICAgaWYgKHN0ID09
PSAnYWN0aXZlJykgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIGdvb2QnOwog
ICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn6L+Q6KGM5LitJzsKICAgICAgICB9IGVsc2Ug
aWYgKHN0ID09PSAnZHJ5LXJ1bicpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRn
ZSBhY2NlbnQnOwogICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5rKZ55uS6aKE6KeIJzsK
ICAgICAgICB9IGVsc2UgaWYgKHN0ID09PSAnaW5hY3RpdmUnIHx8IHN0ID09PSAnZmFpbGVkJyB8
fCBzdCA9PT0gJ2RlYWN0aXZhdGluZycpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdi
YWRnZSBkYW5nZXInOwogICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5bey5YGc5q2iJzsK
ICAgICAgICB9IGVsc2UgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlJzsKICAg
ICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gc3QgPT09ICd1bmtub3duJyA/ICfnirbmgIHmnKrn
n6UnIDogc3Q7CiAgICAgICAgfQogICAgICAgICQoJyNzeXMtdXB0aW1lJykudGV4dENvbnRlbnQg
PSBmb3JtYXRVcHRpbWUoc2IudXB0aW1lX3NlY29uZHMpOwogICAgICAgIHNldFN5c0JhcignI3N5
cy1jcHUtdmFsJywgJyNzeXMtY3B1LWJhcicsIGRhdGEuY3B1X3BlcmNlbnQpOwogICAgICAgIHNl
dFN5c0JhcignI3N5cy1tZW0tdmFsJywgJyNzeXMtbWVtLWJhcicsIGRhdGEubWVtb3J5ID8gZGF0
YS5tZW1vcnkucGVyY2VudCA6IG51bGwpOwogICAgICAgIHNldFN5c0JhcignI3N5cy1kaXNrLXZh
bCcsICcjc3lzLWRpc2stYmFyJywgZGF0YS5kaXNrID8gZGF0YS5kaXNrLnBlcmNlbnQgOiBudWxs
KTsKCiAgICAgICAgY29uc3QgcGFydHMgPSBbXTsKICAgICAgICBpZiAoZGF0YS5tZW1vcnkgJiYg
ZGF0YS5tZW1vcnkudG90YWxfYnl0ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1c2goYOWGheWtmCAk
e2Zvcm1hdEJ5dGVzKGRhdGEubWVtb3J5LnVzZWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMoZGF0
YS5tZW1vcnkudG90YWxfYnl0ZXMpfWApOwogICAgICAgIH0KICAgICAgICBpZiAoZGF0YS5kaXNr
ICYmIGRhdGEuZGlzay50b3RhbF9ieXRlcykgewogICAgICAgICAgcGFydHMucHVzaChg56OB55uY
ICR7Zm9ybWF0Qnl0ZXMoZGF0YS5kaXNrLnVzZWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMoZGF0
YS5kaXNrLnRvdGFsX2J5dGVzKX1gKTsKICAgICAgICB9CiAgICAgICAgJCgnI3N5cy1kZXRhaWwn
KS50ZXh0Q29udGVudCA9IHBhcnRzLmxlbmd0aAogICAgICAgICAgPyBgJHtwYXJ0cy5qb2luKCcg
wrcgJyl9IMK3IOavjyA1IOenkuWIt+aWsGAKICAgICAgICAgIDogKHN0ID09PSAnZHJ5LXJ1bicg
PyAn5rKZ55uS6aKE6KeI5qih5byP77yI5peg5a6/5Li75py66LWE5rqQ5pWw5o2u77yJJyA6ICfl
vZPliY3njq/looPmmoLkuI3mlK/mjIHkuLvmnLrotYTmupDph4fpm4YnKTsKICAgICAgfQoKICAg
ICAgYXN5bmMgZnVuY3Rpb24gbG9hZFN5c3RlbSgpIHsKICAgICAgICBpZiAoc3RhdGUuc3lzTG9h
ZGluZykgcmV0dXJuOwogICAgICAgIHN0YXRlLnN5c0xvYWRpbmcgPSB0cnVlOwogICAgICAgIHRy
eSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL3N5c3RlbScpOwogICAg
ICAgICAgcmVuZGVyU3lzdGVtKGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAg
ICQoJyNzeXMtZGV0YWlsJykudGV4dENvbnRlbnQgPSAn5YGl5bq355uR5o6n5pqC5pe25LiN5Y+v
55So77yM5bCG6Ieq5Yqo6YeN6K+V4oCmJzsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAg
c3RhdGUuc3lzTG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgLyogRGly
ZWN0IFJ1bGVzIChMZWZ0LVJpZ2h0IFNwbGl0IFBhbmUgKyBlVExEKzEgTm9ybWFsaXphdGlvbikg
Ki8KICAgICAgY29uc3QgTVVMVElfUEFSVF9TVUZGSVhFUyA9IG5ldyBTZXQoWwogICAgICAgICdl
ZHUuY24nLCAnZ292LmNuJywgJ2NvbS5jbicsICduZXQuY24nLCAnb3JnLmNuJywgJ2FjLmNuJywg
J21pbC5jbicsCiAgICAgICAgJ2NvLnVrJywgJ2FjLnVrJywgJ29yZy51aycsICdnb3YudWsnLAog
ICAgICAgICdjby5qcCcsICdhYy5qcCcsICduZS5qcCcsICdvci5qcCcsICdnby5qcCcsCiAgICAg
ICAgJ2NvbS5oaycsICdlZHUuaGsnLCAnZ292LmhrJywgJ29yZy5oaycsCiAgICAgICAgJ2NvbS50
dycsICdlZHUudHcnLCAnZ292LnR3JywgJ29yZy50dycsCiAgICAgICAgJ2NvbS5hdScsICdlZHUu
YXUnLCAnZ292LmF1JywKICAgICAgICAnY29tLnNnJywgJ2VkdS5zZycsCiAgICAgICAgJ2NvLmty
JywgJ2FjLmtyJwogICAgICBdKTsKCiAgICAgIGNvbnN0IERSX0dST1VQX01FVEEgPSB7CiAgICAg
ICAgY25fcGFwZXJzOiB7IHRpdGxlOiAn5Lit5paH6K665paH5bqTJywgZGVzYzogJ+efpee9kSAv
IOS4h+aWuSAvIOe7tOaZriAvIOi2heaYn+etiScgfSwKICAgICAgICBlbl9wYXBlcnM6IHsgdGl0
bGU6ICfoi7HmloforrrmloflupMnLCBkZXNjOiAnSUVFRSAvIEVsc2V2aWVyIC8gU3ByaW5nZXIg
LyBOYXR1cmUg562JJyB9LAogICAgICAgIGNhbXB1c19jb21tb246IHsgdGl0bGU6ICfmlZnogrLn
vZEgZWR1LmNuJywgZGVzYzogJ+WFqOWbvemrmOagoeWPiuenkeeglOmZouaJgOWfn+WQjScgfSwK
ICAgICAgICBjdXN0b206IHsgdGl0bGU6ICfoh6rlrprkuYnnm7Tov57nvZHnq5knLCBkZXNjOiAn
5omL5Yqo5re75Yqg55qE5YW25LuW6K665paH5oiW5qCh5Zut56uZ54K5JyB9CiAgICAgIH07Cgog
ICAgICBmdW5jdGlvbiBub3JtYWxpemVSb290RG9tYWluKHJhdykgewogICAgICAgIGxldCBzID0g
U3RyaW5nKHJhdyB8fCAnJykudHJpbSgpOwogICAgICAgIGlmICghcykgcmV0dXJuICcnOwogICAg
ICAgIHMgPSBzLnJlcGxhY2UoL14tXHMqLywgJycpLnRyaW0oKTsKICAgICAgICBjb25zdCBydWxl
TWF0Y2ggPSAvXkRPTUFJTig/Oi1TVUZGSVgpP1xzKixccyooW14sXHMjXSspL2kuZXhlYyhzKTsK
ICAgICAgICBpZiAocnVsZU1hdGNoKSBzID0gcnVsZU1hdGNoWzFdLnRyaW0oKTsKICAgICAgICBz
ID0gcy5yZXBsYWNlKC9eW2EtekEtWl1bYS16QS1aMC05Ky4tXSo6XC9cLy8sICcnKTsKICAgICAg
ICBzID0gcy5zcGxpdCgvWy8/I10vKVswXTsKICAgICAgICBpZiAocy5pbmNsdWRlcygnQCcpKSBz
ID0gcy5zcGxpdCgnQCcpLnBvcCgpOwogICAgICAgIGlmIChzLnN0YXJ0c1dpdGgoJ1snKSkgcmV0
dXJuICcnOwogICAgICAgIHMgPSBzLnNwbGl0KCc6JylbMF0udG9Mb3dlckNhc2UoKS5yZXBsYWNl
KC9eXC4rfFwuKyQvZywgJycpOwogICAgICAgIGlmICghcyB8fCBzLmxlbmd0aCA+IDI1MyB8fCAh
cy5pbmNsdWRlcygnLicpKSByZXR1cm4gJyc7CiAgICAgICAgaWYgKC9eXGQrKD86XC5cZCspezN9
JC8udGVzdChzKSkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IGxhYmVscyA9IHMuc3BsaXQoJy4n
KTsKICAgICAgICBmb3IgKGNvbnN0IGxibCBvZiBsYWJlbHMpIHsKICAgICAgICAgIGlmICghL15b
YS16MC05XSg/OlthLXowLTktXXswLDYxfVthLXowLTldKT8kLy50ZXN0KGxibCkpIHJldHVybiAn
JzsKICAgICAgICB9CiAgICAgICAgaWYgKCEvW2Etel0vLnRlc3QobGFiZWxzW2xhYmVscy5sZW5n
dGggLSAxXSkpIHJldHVybiAnJzsKICAgICAgICBpZiAoTVVMVElfUEFSVF9TVUZGSVhFUy5oYXMo
cykpIHJldHVybiBzOwogICAgICAgIGlmIChsYWJlbHMubGVuZ3RoID49IDMgJiYgTVVMVElfUEFS
VF9TVUZGSVhFUy5oYXMobGFiZWxzLnNsaWNlKC0yKS5qb2luKCcuJykpKSB7CiAgICAgICAgICBy
ZXR1cm4gbGFiZWxzLnNsaWNlKC0zKS5qb2luKCcuJyk7CiAgICAgICAgfQogICAgICAgIHJldHVy
biBsYWJlbHMuc2xpY2UoLTIpLmpvaW4oJy4nKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0
R3JvdXBJZHMoKSB7CiAgICAgICAgY29uc3QgaWRzID0gQXJyYXkuaXNBcnJheShzdGF0ZS5kckRh
dGEuYWxsX2dyb3VwcykgJiYgc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMubGVuZ3RoCiAgICAgICAg
ICA/IHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzCiAgICAgICAgICA6IFsnY25fcGFwZXJzJywgJ2Vu
X3BhcGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddOwogICAgICAgIHJldHVybiBpZHM7
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldFByZXNldEluZm8oZ2lkKSB7CiAgICAgICAgY29u
c3QgcHJlc2V0cyA9IHN0YXRlLmRyRGF0YS5wcmVzZXRzIHx8IHt9OwogICAgICAgIGxldCBlbnRy
eSA9IG51bGw7CiAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkocHJlc2V0cykpIHsKICAgICAgICAg
IGVudHJ5ID0gcHJlc2V0cy5maW5kKHAgPT4gcCAmJiBwLmlkID09PSBnaWQpIHx8IG51bGw7CiAg
ICAgICAgfSBlbHNlIGlmIChwcmVzZXRzICYmIHR5cGVvZiBwcmVzZXRzID09PSAnb2JqZWN0Jykg
ewogICAgICAgICAgZW50cnkgPSBwcmVzZXRzW2dpZF0gfHwgbnVsbDsKICAgICAgICB9CiAgICAg
ICAgY29uc3QgZmFsbGJhY2sgPSBEUl9HUk9VUF9NRVRBW2dpZF0gfHwgeyB0aXRsZTogZ2lkLCBk
ZXNjOiAnJyB9OwogICAgICAgIGxldCByYXdEb21haW5zID0gW107CiAgICAgICAgaWYgKEFycmF5
LmlzQXJyYXkoZW50cnkpKSByYXdEb21haW5zID0gZW50cnk7CiAgICAgICAgZWxzZSBpZiAoZW50
cnkgJiYgdHlwZW9mIGVudHJ5ID09PSAnb2JqZWN0JykgcmF3RG9tYWlucyA9IGVudHJ5LmRvbWFp
bnMgfHwgZW50cnkuc2l0ZXMgfHwgW107CiAgICAgICAgY29uc3QgZG9tYWlucyA9IHJhd0RvbWFp
bnMubWFwKGl0ZW0gPT4gewogICAgICAgICAgaWYgKHR5cGVvZiBpdGVtID09PSAnc3RyaW5nJykg
cmV0dXJuIHsgZG9tYWluOiBpdGVtLCBsYWJlbDogaXRlbSB9OwogICAgICAgICAgcmV0dXJuIHsg
ZG9tYWluOiBTdHJpbmcoaXRlbS5kb21haW4gfHwgJycpLCBsYWJlbDogU3RyaW5nKGl0ZW0ubGFi
ZWwgfHwgaXRlbS5uYW1lIHx8IGl0ZW0uZG9tYWluIHx8ICcnKSB9OwogICAgICAgIH0pLmZpbHRl
cihpdGVtID0+IGl0ZW0uZG9tYWluKTsKICAgICAgICByZXR1cm4gewogICAgICAgICAgaWQ6IGdp
ZCwKICAgICAgICAgIHRpdGxlOiAoZW50cnkgJiYgIUFycmF5LmlzQXJyYXkoZW50cnkpICYmIChl
bnRyeS50aXRsZSB8fCBlbnRyeS5uYW1lKSkgfHwgZmFsbGJhY2sudGl0bGUsCiAgICAgICAgICBk
ZXNjOiAoZW50cnkgJiYgIUFycmF5LmlzQXJyYXkoZW50cnkpICYmIGVudHJ5LmRlc2MpIHx8IGZh
bGxiYWNrLmRlc2MsCiAgICAgICAgICBkb21haW5zCiAgICAgICAgfTsKICAgICAgfQoKICAgICAg
YXN5bmMgZnVuY3Rpb24gbG9hZERpcmVjdFJ1bGVzKCkgewogICAgICAgIGlmIChzdGF0ZS5kckxv
YWRpbmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5kckxvYWRpbmcgPSB0cnVlOwogICAgICAgIHRy
eSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2RpcmVjdC1ydWxlcycp
OwogICAgICAgICAgc3RhdGUuZHJEYXRhID0gewogICAgICAgICAgICBwcmVzZXRzOiBkYXRhLnBy
ZXNldHMgfHwge30sCiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRh
dGEuZW5hYmxlZF9ncm91cHMpID8gZGF0YS5lbmFibGVkX2dyb3VwcyA6IFsnY3VzdG9tJ10sCiAg
ICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IEFycmF5LmlzQXJyYXkoZGF0YS5kaXNhYmxlZF9k
b21haW5zKSA/IGRhdGEuZGlzYWJsZWRfZG9tYWlucyA6IFtdLAogICAgICAgICAgICBjdXN0b21f
ZW50cmllczogQXJyYXkuaXNBcnJheShkYXRhLmN1c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3VzdG9t
X2VudHJpZXMgOiBbXSwKICAgICAgICAgICAgYWxsX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRh
LmFsbF9ncm91cHMpICYmIGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGgKICAgICAgICAgICAgICA/IGRh
dGEuYWxsX2dyb3VwcwogICAgICAgICAgICAgIDogWydjbl9wYXBlcnMnLCAnZW5fcGFwZXJzJywg
J2NhbXB1c19jb21tb24nLCAnY3VzdG9tJ10KICAgICAgICAgIH07CiAgICAgICAgICBzdGF0ZS5k
ckxvYWRlZCA9IHRydWU7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIH0g
Y2F0Y2ggKGVycikgewogICAgICAgICAgcnVsZXNOYXYuaW5uZXJIVE1MID0gYDxkaXYgY2xhc3M9
InYtc3ViIiBzdHlsZT0icGFkZGluZzoxMnB4O2NvbG9yOnZhcigtLWRhbmdlcikiPuWKoOi9veWk
sei0pe+8miR7ZXNjYXBlSHRtbChlcnIubWVzc2FnZSl9PC9kaXY+YDsKICAgICAgICB9IGZpbmFs
bHkgewogICAgICAgICAgc3RhdGUuZHJMb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9
CgogICAgICBhc3luYyBmdW5jdGlvbiBzYXZlRGlyZWN0UnVsZXMobmV4dFBheWxvYWQsIHN1Y2Nl
c3NNc2cpIHsKICAgICAgICBpZiAoc3RhdGUuZHJTYXZpbmcpIHJldHVybiBmYWxzZTsKICAgICAg
ICBzdGF0ZS5kclNhdmluZyA9IHRydWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRh
dGEgPSBhd2FpdCByZXF1ZXN0KCcvZGlyZWN0LXJ1bGVzJywgewogICAgICAgICAgICBtZXRob2Q6
ICdQVVQnLAogICAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7CiAgICAgICAgICAgICAg
ZW5hYmxlZF9ncm91cHM6IG5leHRQYXlsb2FkLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICAg
IGRpc2FibGVkX2RvbWFpbnM6IG5leHRQYXlsb2FkLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAg
ICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHRQYXlsb2FkLmN1c3RvbV9lbnRyaWVzCiAgICAgICAg
ICAgIH0pCiAgICAgICAgICB9KTsKICAgICAgICAgIHN0YXRlLmRyRGF0YSA9IHsKICAgICAgICAg
ICAgcHJlc2V0czogZGF0YS5wcmVzZXRzIHx8IHN0YXRlLmRyRGF0YS5wcmVzZXRzLAogICAgICAg
ICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmVuYWJsZWRfZ3JvdXBzKSA/
IGRhdGEuZW5hYmxlZF9ncm91cHMgOiBuZXh0UGF5bG9hZC5lbmFibGVkX2dyb3VwcywKICAgICAg
ICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXkuaXNBcnJheShkYXRhLmRpc2FibGVkX2RvbWFp
bnMpID8gZGF0YS5kaXNhYmxlZF9kb21haW5zIDogbmV4dFBheWxvYWQuZGlzYWJsZWRfZG9tYWlu
cywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IEFycmF5LmlzQXJyYXkoZGF0YS5jdXN0b21f
ZW50cmllcykgPyBkYXRhLmN1c3RvbV9lbnRyaWVzIDogbmV4dFBheWxvYWQuY3VzdG9tX2VudHJp
ZXMsCiAgICAgICAgICAgIGFsbF9ncm91cHM6IEFycmF5LmlzQXJyYXkoZGF0YS5hbGxfZ3JvdXBz
KSAmJiBkYXRhLmFsbF9ncm91cHMubGVuZ3RoID8gZGF0YS5hbGxfZ3JvdXBzIDogc3RhdGUuZHJE
YXRhLmFsbF9ncm91cHMKICAgICAgICAgIH07CiAgICAgICAgICBzdGF0ZS5kckxvYWRlZCA9IHRy
dWU7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgICAgaWYgKHN1Y2Nlc3NN
c2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgcmV0dXJuIHRydWU7CiAgICAgICAgfSBj
YXRjaCAoZXJyKSB7CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAg
ICByZXR1cm4gZmFsc2U7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmRyU2F2
aW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJEaXJl
Y3RSdWxlcygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAg
ICAgY29uc3QgZW5hYmxlZFNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBz
IHx8IFtdKTsKICAgICAgICBjb25zdCBkaXNhYmxlZFNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRh
LmRpc2FibGVkX2RvbWFpbnMgfHwgW10pOwogICAgICAgIGNvbnN0IGN1c3RvbUVudHJpZXMgPSBz
dGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW107CiAgICAgICAgY29uc3QgYWN0aXZlQ2F0
ID0gc3RhdGUuZHJBY3RpdmVDYXQ7CgogICAgICAgIGNvbnN0IGNvbmZpZ3VyZWRVc2VycyA9IHN0
YXRlLnVzZXJzLmZpbHRlcih1ID0+IEFycmF5LmlzQXJyYXkodS5kaXJlY3RfcnVsZV9ncm91cHMp
ICYmIHUuZGlyZWN0X3J1bGVfZ3JvdXBzLmxlbmd0aCA+IDApLmxlbmd0aDsKCiAgICAgICAgcnVs
ZXNOYXYuaW5uZXJIVE1MID0gZ3JvdXBJZHMubWFwKGdpZCA9PiB7CiAgICAgICAgICBjb25zdCBp
bmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5h
YmxlZFNldC5oYXMoZ2lkKTsKICAgICAgICAgIGNvbnN0IGN1c3RvbUluR3JvdXAgPSBjdXN0b21F
bnRyaWVzLmZpbHRlcihlID0+IGUuZ3JvdXAgPT09IGdpZCk7CiAgICAgICAgICBjb25zdCB0b3Rh
bENvdW50ID0gaW5mby5kb21haW5zLmxlbmd0aCArIGN1c3RvbUluR3JvdXAubGVuZ3RoOwogICAg
ICAgICAgY29uc3Qgb25Db3VudCA9IGluZm8uZG9tYWlucy5maWx0ZXIoZCA9PiAhZGlzYWJsZWRT
ZXQuaGFzKGQuZG9tYWluKSkubGVuZ3RoCiAgICAgICAgICAgICsgY3VzdG9tSW5Hcm91cC5maWx0
ZXIoZSA9PiBlLmVuYWJsZWQgIT09IGZhbHNlKS5sZW5ndGg7CiAgICAgICAgICByZXR1cm4gYDxk
aXYgY2xhc3M9InJ1bGUtY2F0JHthY3RpdmVDYXQgPT09IGdpZCA/ICcgYWN0aXZlJyA6ICcnfSIg
ZGF0YS1kci1jYXQ9IiR7ZXNjYXBlSHRtbChnaWQpfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9
Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+
JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InJ1bGUtY2F0LXN1YiI+JHtpc0dyb3VwT24gPyBg5bey5ZCv55SoICR7b25Db3VudH0vJHt0b3Rh
bENvdW50fSDkuKrnvZHnq5lgIDogJ+aVtOe7hOW3suWFs+mXrSd9PC9kaXY+CiAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzR3JvdXBPbiA/ICcg
b24nIDogJyd9IiB0eXBlPSJidXR0b24iIHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSIke2lz
R3JvdXBPbn0iIGRhdGEtZHItdG9nZ2xlLWdyb3VwPSIke2VzY2FwZUh0bWwoZ2lkKX0iIGFyaWEt
bGFiZWw9IuWIh+aNoiAke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9IOWFqOWxgOW8gOWFsyI+PC9i
dXR0b24+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpICsgYAogICAgICAg
ICAgPGRpdiBjbGFzcz0icnVsZXMtZGl2aWRlciI+PC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNz
PSJydWxlLWNhdCR7YWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJyBhY3RpdmUnIDogJyd9IiBkYXRh
LWRyLWNhdD0idXNlcnMiPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQtdGl0bGUiPueUn+aViOeUqOaItzwvZGl2
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXN1YiI+5bey6YWN572uICR7Y29u
ZmlndXJlZFVzZXJzfS8ke3N0YXRlLnVzZXJzLmxlbmd0aH0g5Lq6PC9kaXY+CiAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2Uke2NvbmZpZ3VyZWRVc2VycyA/
ICcgZ29vZCcgOiAnJ30iPiR7Y29uZmlndXJlZFVzZXJzfeS6ujwvc3Bhbj4KICAgICAgICAgIDwv
ZGl2PmA7CgogICAgICAgIGlmIChhY3RpdmVDYXQgPT09ICd1c2VycycpIHsKICAgICAgICAgIGNv
bnN0IHVzZXJSb3dzID0gc3RhdGUudXNlcnMubWFwKHUgPT4gewogICAgICAgICAgICBjb25zdCB1
R3JvdXBzID0gQXJyYXkuaXNBcnJheSh1LmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1LmRpcmVjdF9y
dWxlX2dyb3VwcyA6IFtdOwogICAgICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51
c2VybmFtZSk7CiAgICAgICAgICAgIGNvbnN0IGFsbE9uID0gZ3JvdXBJZHMuZXZlcnkoZ2lkID0+
IHVHcm91cHMuaW5jbHVkZXMoZ2lkKSk7CiAgICAgICAgICAgIGNvbnN0IHBpbGxzID0gZ3JvdXBJ
ZHMubWFwKGdpZCA9PiB7CiAgICAgICAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8o
Z2lkKTsKICAgICAgICAgICAgICBjb25zdCBjaGVja2VkID0gdUdyb3Vwcy5pbmNsdWRlcyhnaWQp
OwogICAgICAgICAgICAgIGNvbnN0IGdPZmYgPSAhZW5hYmxlZFNldC5oYXMoZ2lkKTsKICAgICAg
ICAgICAgICByZXR1cm4gYDxidXR0b24gY2xhc3M9ImdycC1waWxsJHtjaGVja2VkID8gJyBvbicg
OiAnJ30ke2dPZmYgPyAnIGdsb2JhbC1vZmYnIDogJyd9IiB0eXBlPSJidXR0b24iCiAgICAgICAg
ICAgICAgICB0aXRsZT0iJHtnT2ZmID8gJ+ivpeWIhue7hOWcqOW3puS+p+WFqOWxgOW3suWFs+mX
re+8iOWPluS6pOmbhuaaguS4jeeUn+aViO+8iScgOiAn54K55Ye75YiH5o2i6K+l55So5oi35piv
5ZCm5ZCv55So5q2k5YiG57uEJ30iCiAgICAgICAgICAgICAgICBkYXRhLWRyLXVzZXItcGlsbD0i
JHt1bmFtZX0iIGRhdGEtZHItZ2lkPSIke2VzY2FwZUh0bWwoZ2lkKX0iPiR7Y2hlY2tlZCA/ICfi
nJMgJyA6ICcnfSR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX0ke2dPZmYgPyAn77yI5YWo5bGA5YWz
77yJJyA6ICcnfTwvYnV0dG9uPmA7CiAgICAgICAgICAgIH0pLmpvaW4oJycpOwogICAgICAgICAg
ICByZXR1cm4gYDxkaXYgY2xhc3M9InNpdGUtaXRlbSIgc3R5bGU9ImZsZXgtZGlyZWN0aW9uOmNv
bHVtbjthbGlnbi1pdGVtczpzdHJldGNoO2dhcDo2cHgiPgogICAgICAgICAgICAgIDxkaXYgc3R5
bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OnNwYWNl
LWJldHdlZW47Z2FwOjEwcHgiPgogICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpm
bGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6MTBweDttaW4td2lkdGg6MCI+CiAgICAgICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcgYWRtJyA6ICcnfSIgc3R5
bGU9IndpZHRoOjMwcHg7aGVpZ2h0OjMwcHg7Zm9udC1zaXplOjEycHg7Ym9yZGVyLXJhZGl1czo4
cHgiPiR7ZXNjYXBlSHRtbCgodS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJD
YXNlKCkpfTwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+
CiAgICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1uYW1lIj4ke3VuYW1lfSR7dS5u
b3RlID8gYCA8c3BhbiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXdlaWdodDo0MDAiPsK3ICR7
ZXNjYXBlSHRtbCh1Lm5vdGUpfTwvc3Bhbj5gIDogJyd9PC9kaXY+CiAgICAgICAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXNpemU6MTFweCI+JHt1LnN1Yl9tb2Rl
ID09PSAnbm9ybWFsJyA/ICfluLjop4TliIbmtYEnIDogJ+agoeWbreWFjea1gSd9IMK3IOW3sumA
iSAke3VHcm91cHMubGVuZ3RofS8ke2dyb3VwSWRzLmxlbmd0aH0g57uEPC9kaXY+CiAgICAgICAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci11c2VyLWFsbD0iJHt1
bmFtZX0iPiR7YWxsT24gPyAn5riF56m6JyA6ICflhajpgIknfTwvYnV0dG9uPgogICAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImdycC1waWxscyI+JHtwaWxsc308
L2Rpdj4KICAgICAgICAgICAgPC9kaXY+YDsKICAgICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAg
ICAgIHJ1bGVzRGV0YWlsLmlubmVySFRNTCA9IGAKICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVs
ZXMtZGV0YWlsLWhlYWQiPgogICAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgICA8c3Ry
b25nIHN0eWxlPSJmb250LXNpemU6MTZweCI+55Sf5pWI55So5oi35LiO5YiG57uE6YWN572uPC9z
dHJvbmc+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+5oyJ55So5oi35Yu+6YCJ
6KaB5ZCv55So55qE55u06L+e5YiG57uE77yb5LiO5bem5L6n5YiG57uE55qE5YWo5bGA5byA5YWz
5Y+W5Lqk6ZuG55Sf5pWIPC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAg
PGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2dhcDo4cHgiPgogICAgICAgICAgICAgICAgPGJ1dHRv
biBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItYnVsay11c2Vycz0iYWxsIj7l
hajlkZjlhajpgIk8L2J1dHRvbj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBz
bSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLWJ1bGstdXNlcnM9Im5vbmUiPuWFqOWRmOa4heepujwv
YnV0dG9uPgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPGRpdiBzdHlsZT0iZGlzcGxheTpncmlkO2dhcDoxMHB4Ij4ke3VzZXJSb3dzIHx8ICc8ZGl2
IGNsYXNzPSJ2LXN1YiI+5pqC5peg55So5oi3PC9kaXY+J308L2Rpdj5gOwogICAgICAgICAgcmV0
dXJuOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oYWN0aXZl
Q2F0KTsKICAgICAgICBjb25zdCBpc0dyb3VwT24gPSBlbmFibGVkU2V0LmhhcyhhY3RpdmVDYXQp
OwogICAgICAgIGNvbnN0IGN1c3RvbUluR3JvdXAgPSBjdXN0b21FbnRyaWVzCiAgICAgICAgICAu
bWFwKChlbnRyeSwgaWR4KSA9PiAoeyBlbnRyeSwgaWR4IH0pKQogICAgICAgICAgLmZpbHRlcihp
dGVtID0+IGl0ZW0uZW50cnkuZ3JvdXAgPT09IGFjdGl2ZUNhdCk7CgogICAgICAgIGNvbnN0IGN1
c3RvbUNhcmRzID0gY3VzdG9tSW5Hcm91cC5tYXAoKHsgZW50cnksIGlkeCB9KSA9PiB7CiAgICAg
ICAgICBjb25zdCBpc09uID0gZW50cnkuZW5hYmxlZCAhPT0gZmFsc2U7CiAgICAgICAgICByZXR1
cm4gYDxkaXYgY2xhc3M9InNpdGUtaXRlbSR7IWlzR3JvdXBPbiB8fCAhaXNPbiA/ICcgb2ZmJyA6
ICcnfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzaXRlLW5hbWUiPiR7ZXNjYXBlSHRtbChlbnRyeS5sYWJlbCB8fCBlbnRy
eS5kb21haW4pfSA8c3BhbiBjbGFzcz0iYmFkZ2UgYWNjZW50IiBzdHlsZT0iZm9udC1zaXplOjEw
cHg7cGFkZGluZzoxcHggNnB4O21hcmdpbi1sZWZ0OjRweCI+5paw5aKePC9zcGFuPjwvZGl2Pgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIj5ET01BSU4tU1VGRklYLCR7ZXNj
YXBlSHRtbChlbnRyeS5kb21haW4pfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6NnB4O2Zs
ZXg6MCAwIGF1dG8iPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InN3aXRjaCR7aXNPbiA/
ICcgb24nIDogJyd9IiB0eXBlPSJidXR0b24iIHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSIk
e2lzT259IiBkYXRhLWRyLXRvZ2dsZS1jdXN0b209IiR7aWR4fSIgYXJpYS1sYWJlbD0i5byA5YWz
ICR7ZXNjYXBlSHRtbChlbnRyeS5kb21haW4pfSI+PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIHNtIGRhbmdlciIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLWRlbC1jdXN0
b209IiR7aWR4fSI+5YigPC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9k
aXY+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgcHJlc2V0Q2FyZHMgPSBp
bmZvLmRvbWFpbnMubWFwKGl0ZW0gPT4gewogICAgICAgICAgY29uc3QgaXNPbiA9ICFkaXNhYmxl
ZFNldC5oYXMoaXRlbS5kb21haW4pOwogICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRl
LWl0ZW0keyFpc0dyb3VwT24gfHwgIWlzT24gPyAnIG9mZicgOiAnJ30iPgogICAgICAgICAgICA8
ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1u
YW1lIj4ke2VzY2FwZUh0bWwoaXRlbS5sYWJlbCB8fCBpdGVtLmRvbWFpbil9PC9kaXY+CiAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iPkRPTUFJTi1TVUZGSVgsJHtlc2NhcGVI
dG1sKGl0ZW0uZG9tYWluKX08L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxi
dXR0b24gY2xhc3M9InN3aXRjaCR7aXNPbiA/ICcgb24nIDogJyd9IiB0eXBlPSJidXR0b24iIHJv
bGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSIke2lzT259IiBkYXRhLWRyLXRvZ2dsZS1wcmVzZXQ9
IiR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9IiBhcmlhLWxhYmVsPSLlvIDlhbMgJHtlc2NhcGVI
dG1sKGl0ZW0uZG9tYWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICB9
KS5qb2luKCcnKTsKCiAgICAgICAgcnVsZXNEZXRhaWwuaW5uZXJIVE1MID0gYAogICAgICAgICAg
PGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsLWhlYWQiPgogICAgICAgICAgICA8ZGl2PgogICAgICAg
ICAgICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxNnB4Ij4ke2VzY2FwZUh0bWwoaW5mby50
aXRsZSl9PC9zdHJvbmc+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPiR7ZXNjYXBl
SHRtbChpbmZvLmRlc2MpfSDCtyDlj6/ljZXni6zlvIDlhbPku7vmhI/nvZHnq5nvvIzmiJbnm7Tm
jqXlkJHmnKznu4TmlrDlop7nvZHnq5k8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICAgIDxzcGFuIGNsYXNzPSJiYWRnZSR7aXNHcm91cE9uID8gJyBnb29kJyA6ICcnfSI+JHtpc0dy
b3VwT24gPyAn5pys57uE55Sf5pWI5LitJyA6ICfmnKznu4Tlt7LlhbPpl60nfTwvc3Bhbj4KICAg
ICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iYWRkLWJhciI+CiAgICAgICAgICAg
IDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkci1uZXctZG9tYWluIiBwbGFjZWhvbGRlcj0i57KY
6LS0572R5Z2A5oiW5Z+f5ZCN5re75Yqg5Yiw44CMJHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfeOA
je+8jOWmgiBodHRwczovL2xpYi5uZXUuZWR1LmNuL3BhdGgiIGF1dG9jb21wbGV0ZT0ib2ZmIj4K
ICAgICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImRyLW5ldy1sYWJlbCIgbWF4bGVu
Z3RoPSI2NCIgcGxhY2Vob2xkZXI9IuWkh+azqOWQje+8iOWPr+mAie+8iSIgYXV0b2NvbXBsZXRl
PSJvZmYiPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIgdHlwZT0iYnV0
dG9uIiBpZD0iZHItYWRkLWJ0biI+77yLIOa3u+WKoOWIsOatpOWIhue7hDwvYnV0dG9uPgogICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJhZGQtcHJldmlldyIgaWQ9ImRyLWFk
ZC1wcmV2aWV3Ij7oh6rliqjmj5Dlj5bmoLnln5/lkI3vvIjlpoIgbGliLm5ldS5lZHUuY24g4oaS
IG5ldS5lZHUuY27vvIxlZHUuY24g5L+d5oyB5LiN5Y+Y77yJPC9kaXY+CiAgICAgICAgICA8ZGl2
IGNsYXNzPSJzaXRlLWxpc3QiPiR7Y3VzdG9tQ2FyZHN9JHtwcmVzZXRDYXJkcyB8fCAoIWN1c3Rv
bUNhcmRzID8gJzxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZ3JpZC1jb2x1bW46MSAvIC0xIj7m
moLml6DnvZHnq5nvvIzlnKjkuIrmlrnovpPlhaXnvZHlnYDmiJbln5/lkI3ljbPlj6/mt7vliqA8
L2Rpdj4nIDogJycpfTwvZGl2PmA7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGFkZERp
cmVjdFJ1bGVGcm9tQmFyKCkgewogICAgICAgIGNvbnN0IGRvbWFpbklucHV0ID0gJCgnI2RyLW5l
dy1kb21haW4nKTsKICAgICAgICBjb25zdCBsYWJlbElucHV0ID0gJCgnI2RyLW5ldy1sYWJlbCcp
OwogICAgICAgIGlmICghZG9tYWluSW5wdXQpIHJldHVybjsKICAgICAgICBjb25zdCBkb21haW4g
PSBub3JtYWxpemVSb290RG9tYWluKGRvbWFpbklucHV0LnZhbHVlKTsKICAgICAgICBpZiAoIWRv
bWFpbikgewogICAgICAgICAgdG9hc3QoJ+ivt+i+k+WFpeacieaViOeahOWfn+WQjeaIlue9keWd
gCcsIHRydWUpOwogICAgICAgICAgZG9tYWluSW5wdXQuZm9jdXMoKTsKICAgICAgICAgIHJldHVy
bjsKICAgICAgICB9CiAgICAgICAgY29uc3QgZ2lkID0gc3RhdGUuZHJBY3RpdmVDYXQ7CiAgICAg
ICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICBpZiAoaW5mby5kb21h
aW5zLnNvbWUoZCA9PiBkLmRvbWFpbiA9PT0gZG9tYWluKSkgewogICAgICAgICAgdG9hc3QoYCR7
ZG9tYWlufSDlt7LlnKjmnKznu4TlhoXnva7lkI3ljZXkuK1gLCB0cnVlKTsKICAgICAgICAgIHJl
dHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMg
fHwgW10pLnNvbWUoZSA9PiBlLmdyb3VwID09PSBnaWQgJiYgZS5kb21haW4gPT09IGRvbWFpbikp
IHsKICAgICAgICAgIHRvYXN0KGAke2RvbWFpbn0g5bey5a2Y5Zyo5LqO5pys57uEYCwgdHJ1ZSk7
CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGxhYmVsID0gKGxhYmVs
SW5wdXQgPyBsYWJlbElucHV0LnZhbHVlLnRyaW0oKSA6ICcnKSB8fCBkb21haW47CiAgICAgICAg
Y29uc3QgbmV4dEVudHJpZXMgPSBbeyBncm91cDogZ2lkLCBkb21haW4sIGxhYmVsLCBlbmFibGVk
OiB0cnVlIH0sIC4uLihzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pXTsKICAgICAg
ICBjb25zdCBvayA9IGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICBlbmFibGVkX2dy
b3Vwczogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgZGlzYWJsZWRfZG9t
YWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICBjdXN0b21fZW50
cmllczogbmV4dEVudHJpZXMKICAgICAgICB9LCBg5bey5re75YqgIERPTUFJTi1TVUZGSVgsJHtk
b21haW59YCk7CiAgICAgICAgaWYgKG9rICYmICQoJyNkci1uZXctZG9tYWluJykpIHsKICAgICAg
ICAgICQoJyNkci1uZXctZG9tYWluJykudmFsdWUgPSAnJzsKICAgICAgICAgIGlmICgkKCcjZHIt
bmV3LWxhYmVsJykpICQoJyNkci1uZXctbGFiZWwnKS52YWx1ZSA9ICcnOwogICAgICAgIH0KICAg
ICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gcGF0Y2hVc2VyRGlyZWN0R3JvdXBzKHVzZXJuYW1l
LCBncm91cHMsIG1zZykgewogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAg
ICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfS9kaXJlY3QtcnVsZXNg
LAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsgZ3JvdXBzIH0sCiAgICAgICAgICBtc2cK
ICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgIH0K
CiAgICAgIHJ1bGVzTmF2LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgZSA9PiB7CiAg
ICAgICAgY29uc3Qgc3cgPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci10b2dnbGUtZ3JvdXBd
Jyk7CiAgICAgICAgaWYgKHN3KSB7CiAgICAgICAgICBlLnN0b3BQcm9wYWdhdGlvbigpOwogICAg
ICAgICAgY29uc3QgZ2lkID0gc3cuZGF0YXNldC5kclRvZ2dsZUdyb3VwOwogICAgICAgICAgY29u
c3Qgc2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAg
ICAgICAgY29uc3QgdHVybmluZ09uID0gIXNldC5oYXMoZ2lkKTsKICAgICAgICAgIGlmICh0dXJu
aW5nT24pIHNldC5hZGQoZ2lkKTsgZWxzZSBzZXQuZGVsZXRlKGdpZCk7CiAgICAgICAgICBjb25z
dCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1
bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFycmF5LmZyb20oc2V0KSwKICAgICAg
ICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAg
ICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMKICAg
ICAgICAgIH0sIGDlt7Ike3R1cm5pbmdPbiA/ICflvIDlkK8nIDogJ+WFs+mXrSd944CMJHtpbmZv
LnRpdGxlfeOAjWApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBj
YXQgPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci1jYXRdJyk7CiAgICAgICAgaWYgKGNhdCkg
ewogICAgICAgICAgc3RhdGUuZHJBY3RpdmVDYXQgPSBjYXQuZGF0YXNldC5kckNhdDsKICAgICAg
ICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1bGVz
RGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgZSA9PiB7CiAgICAgICAgaWYgKGUudGFy
Z2V0LmlkICE9PSAnZHItbmV3LWRvbWFpbicpIHJldHVybjsKICAgICAgICBjb25zdCBwcmV2aWV3
ID0gJCgnI2RyLWFkZC1wcmV2aWV3Jyk7CiAgICAgICAgaWYgKCFwcmV2aWV3KSByZXR1cm47CiAg
ICAgICAgY29uc3QgcmF3ID0gZS50YXJnZXQudmFsdWUudHJpbSgpOwogICAgICAgIGlmICghcmF3
KSB7CiAgICAgICAgICBwcmV2aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyc7CiAgICAgICAg
ICBwcmV2aWV3LnRleHRDb250ZW50ID0gJ+iHquWKqOaPkOWPluagueWfn+WQje+8iOWmgiBsaWIu
bmV1LmVkdS5jbiDihpIgbmV1LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHkuI3lj5jvvIknOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBkb20gPSBub3JtYWxpemVSb290
RG9tYWluKHJhdyk7CiAgICAgICAgaWYgKGRvbSkgewogICAgICAgICAgcHJldmlldy5jbGFzc05h
bWUgPSAnYWRkLXByZXZpZXcgb2snOwogICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9IGDl
sIbmt7vliqDvvJpET01BSU4tU1VGRklYLCR7ZG9tfWA7CiAgICAgICAgfSBlbHNlIHsKICAgICAg
ICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3IGVycic7CiAgICAgICAgICBwcmV2
aWV3LnRleHRDb250ZW50ID0gJ+ivt+i+k+WFpeacieaViOWfn+WQjeaIlue9keWdgO+8iOS4jeaU
r+aMgee6ryBJUCDmiJbpnZ7ms5XlrZfnrKbvvIknOwogICAgICAgIH0KICAgICAgfSk7CgogICAg
ICBydWxlc0RldGFpbC5hZGRFdmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAg
aWYgKGUua2V5ID09PSAnRW50ZXInICYmIChlLnRhcmdldC5pZCA9PT0gJ2RyLW5ldy1kb21haW4n
IHx8IGUudGFyZ2V0LmlkID09PSAnZHItbmV3LWxhYmVsJykpIHsKICAgICAgICAgIGUucHJldmVu
dERlZmF1bHQoKTsKICAgICAgICAgIGFkZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgfQog
ICAgICB9KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5
bmMgZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uJyk7
CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBpZiAoYnRuLmlkID09PSAnZHItYWRk
LWJ0bicpIHsKICAgICAgICAgIGF3YWl0IGFkZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclRvZ2dsZVByZXNl
dCkgewogICAgICAgICAgY29uc3QgZG9tID0gYnRuLmRhdGFzZXQuZHJUb2dnbGVQcmVzZXQ7CiAg
ICAgICAgICBjb25zdCBzZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5z
IHx8IFtdKTsKICAgICAgICAgIGNvbnN0IHR1cm5pbmdPbiA9IHNldC5oYXMoZG9tKTsKICAgICAg
ICAgIGlmICh0dXJuaW5nT24pIHNldC5kZWxldGUoZG9tKTsgZWxzZSBzZXQuYWRkKGRvbSk7CiAg
ICAgICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3Vw
czogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21h
aW5zOiBBcnJheS5mcm9tKHNldCksCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5k
ckRhdGEuY3VzdG9tX2VudHJpZXMKICAgICAgICAgIH0sIGAke2RvbX0g5beyJHt0dXJuaW5nT24g
PyAn5ZCv55SoJyA6ICflgZznlKgnfWApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBpZiAoYnRuLmRhdGFzZXQuZHJUb2dnbGVDdXN0b20gIT09IHVuZGVmaW5lZCkgewogICAg
ICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyVG9nZ2xlQ3VzdG9tKTsKICAg
ICAgICAgIGNvbnN0IG5leHQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5t
YXAoKGl0ZW0sIGkpID0+ICgKICAgICAgICAgICAgaSA9PT0gaWR4ID8geyAuLi5pdGVtLCBlbmFi
bGVkOiBpdGVtLmVuYWJsZWQgPT09IGZhbHNlIH0gOiBpdGVtCiAgICAgICAgICApKTsKICAgICAg
ICAgIGNvbnN0IHRhcmdldCA9IG5leHRbaWR4XTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RS
dWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9n
cm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxl
ZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dAogICAgICAgICAgfSwg
dGFyZ2V0ID8gYCR7dGFyZ2V0LmRvbWFpbn0g5beyJHt0YXJnZXQuZW5hYmxlZCA/ICflkK/nlKgn
IDogJ+WBnOeUqCd9YCA6ICflt7Lmm7TmlrAnKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9
CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyRGVsQ3VzdG9tICE9PSB1bmRlZmluZWQpIHsKICAg
ICAgICAgIGNvbnN0IGlkeCA9IE51bWJlcihidG4uZGF0YXNldC5kckRlbEN1c3RvbSk7CiAgICAg
ICAgICBjb25zdCByZW1vdmVkID0gKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSlb
aWR4XTsKICAgICAgICAgIGNvbnN0IG5leHQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVz
IHx8IFtdKS5maWx0ZXIoKF8sIGkpID0+IGkgIT09IGlkeCk7CiAgICAgICAgICBhd2FpdCBzYXZl
RGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3Vwczogc3RhdGUuZHJEYXRhLmVu
YWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEu
ZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHQKICAgICAg
ICAgIH0sIHJlbW92ZWQgPyBg5bey5Yig6ZmkICR7cmVtb3ZlZC5kb21haW59YCA6ICflt7LliKDp
maQnKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0
LmRyVXNlclBpbGwpIHsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gYnRuLmRhdGFzZXQuZHJVc2Vy
UGlsbDsKICAgICAgICAgIGNvbnN0IGdpZCA9IGJ0bi5kYXRhc2V0LmRyR2lkOwogICAgICAgICAg
Y29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSB1bmFtZSk7
CiAgICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICAgIGNvbnN0IHNldCA9IG5ldyBT
ZXQoQXJyYXkuaXNBcnJheSh1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1c2VyLmRpcmVjdF9y
dWxlX2dyb3VwcyA6IFtdKTsKICAgICAgICAgIGlmIChzZXQuaGFzKGdpZCkpIHNldC5kZWxldGUo
Z2lkKTsgZWxzZSBzZXQuYWRkKGdpZCk7CiAgICAgICAgICBhd2FpdCBwYXRjaFVzZXJEaXJlY3RH
cm91cHModW5hbWUsIEFycmF5LmZyb20oc2V0KSwgYOW3suabtOaWsCAke3VuYW1lfSDnmoTnm7To
v57liIbnu4RgKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5k
YXRhc2V0LmRyVXNlckFsbCkgewogICAgICAgICAgY29uc3QgdW5hbWUgPSBidG4uZGF0YXNldC5k
clVzZXJBbGw7CiAgICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUu
dXNlcm5hbWUgPT09IHVuYW1lKTsKICAgICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAg
ICAgY29uc3QgYWxsSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICAgIGNvbnN0IGN1ciA9IEFy
cmF5LmlzQXJyYXkodXNlci5kaXJlY3RfcnVsZV9ncm91cHMpID8gdXNlci5kaXJlY3RfcnVsZV9n
cm91cHMgOiBbXTsKICAgICAgICAgIGNvbnN0IG5leHQgPSBhbGxJZHMuZXZlcnkoaWQgPT4gY3Vy
LmluY2x1ZGVzKGlkKSkgPyBbXSA6IFsuLi5hbGxJZHNdOwogICAgICAgICAgYXdhaXQgcGF0Y2hV
c2VyRGlyZWN0R3JvdXBzKHVuYW1lLCBuZXh0LCBg5beyJHtuZXh0Lmxlbmd0aCA/ICflhajpgIkn
IDogJ+a4heepuid9ICR7dW5hbWV9IOeahOebtOi/nuWIhue7hGApOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJCdWxrVXNlcnMpIHsKICAgICAg
ICAgIGNvbnN0IHNlbGVjdEFsbCA9IGJ0bi5kYXRhc2V0LmRyQnVsa1VzZXJzID09PSAnYWxsJzsK
ICAgICAgICAgIGNvbnN0IHRhcmdldEdyb3VwcyA9IHNlbGVjdEFsbCA/IFsuLi5nZXRHcm91cElk
cygpXSA6IFtdOwogICAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHJldHVybjsKICAgICAgICAgIHN0
YXRlLmJ1c3kgPSB0cnVlOwogICAgICAgICAgdHJ5IHsKICAgICAgICAgICAgZm9yIChjb25zdCB1
IG9mIHN0YXRlLnVzZXJzKSB7CiAgICAgICAgICAgICAgYXdhaXQgcmVxdWVzdChgL3VzZXJzLyR7
ZW5jb2RlVVJJQ29tcG9uZW50KHUudXNlcm5hbWUpfS9kaXJlY3QtcnVsZXNgLCB7CiAgICAgICAg
ICAgICAgICBtZXRob2Q6ICdQQVRDSCcsCiAgICAgICAgICAgICAgICBib2R5OiBKU09OLnN0cmlu
Z2lmeSh7IGdyb3VwczogdGFyZ2V0R3JvdXBzIH0pCiAgICAgICAgICAgICAgfSk7CiAgICAgICAg
ICAgIH0KICAgICAgICAgICAgdG9hc3Qoc2VsZWN0QWxsID8gJ+W3suS4uuWFqOmDqOeUqOaIt+WF
qOmAieebtOi/nuWIhue7hCcgOiAn5bey5Li65YWo6YOo55So5oi35riF56m655u06L+e5YiG57uE
Jyk7CiAgICAgICAgICAgIGF3YWl0IGxvYWQodHJ1ZSk7CiAgICAgICAgICAgIHJlbmRlckRpcmVj
dFJ1bGVzKCk7CiAgICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgICAgdG9hc3QoZXJy
Lm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgICAgc3RhdGUu
YnVzeSA9IGZhbHNlOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgfSk7CgogICAgICAvKiBE
aXJlY3QgUnVsZXMgVW5pZmllZCBDcm9zcy1Hcm91cCBJbXBvcnQgLyBFeHBvcnQgKi8KICAgICAg
Y29uc3QgR1JPVVBfQUxJQVNfTUFQID0gewogICAgICAgIGNuX3BhcGVyczogJ2NuX3BhcGVycycs
ICfkuK3mloforrrmloflupMnOiAnY25fcGFwZXJzJywgJ+S4reaWh+iuuuaWhyc6ICdjbl9wYXBl
cnMnLAogICAgICAgIGVuX3BhcGVyczogJ2VuX3BhcGVycycsICfoi7HmloforrrmloflupMnOiAn
ZW5fcGFwZXJzJywgJ+iLseaWh+iuuuaWhyc6ICdlbl9wYXBlcnMnLAogICAgICAgIGNhbXB1c19j
b21tb246ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kSBlZHUuY24nOiAnY2FtcHVzX2NvbW1v
bicsICfmlZnogrLnvZFlZHUuY24nOiAnY2FtcHVzX2NvbW1vbicsICfmlZnogrLnvZEnOiAnY2Ft
cHVzX2NvbW1vbicsICfmoKHlm63nvZEnOiAnY2FtcHVzX2NvbW1vbicsCiAgICAgICAgY3VzdG9t
OiAnY3VzdG9tJywgJ+iHquWumuS5ieebtOi/nue9keermSc6ICdjdXN0b20nLCAn6Ieq5a6a5LmJ
55u06L+eJzogJ2N1c3RvbScsICfoh6rlrprkuYknOiAnY3VzdG9tJwogICAgICB9OwoKICAgICAg
ZnVuY3Rpb24gcmVzb2x2ZUdyb3VwSWQocmF3KSB7CiAgICAgICAgY29uc3Qga2V5ID0gU3RyaW5n
KHJhdyB8fCAnJykudHJpbSgpLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgcmV0dXJuIEdST1VQX0FM
SUFTX01BUFtrZXldIHx8ICcnOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwYXJzZUVuYWJsZWRG
bGFnKHZhbCwgZmFsbGJhY2sgPSB0cnVlKSB7CiAgICAgICAgaWYgKHZhbCA9PT0gdW5kZWZpbmVk
IHx8IHZhbCA9PT0gbnVsbCB8fCB2YWwgPT09ICcnKSByZXR1cm4gZmFsbGJhY2s7CiAgICAgICAg
aWYgKHR5cGVvZiB2YWwgPT09ICdib29sZWFuJykgcmV0dXJuIHZhbDsKICAgICAgICBjb25zdCBz
ID0gU3RyaW5nKHZhbCkudHJpbSgpLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgaWYgKFsnMCcsICdm
YWxzZScsICdubycsICdvZmYnLCAnbicsICflgZznlKgnLCAn5YWz6ZetJywgJ+WFsyddLmluY2x1
ZGVzKHMpKSByZXR1cm4gZmFsc2U7CiAgICAgICAgaWYgKFsnMScsICd0cnVlJywgJ3llcycsICdv
bicsICd5JywgJ+WQr+eUqCcsICflvIDlkK8nLCAn5byAJ10uaW5jbHVkZXMocykpIHJldHVybiB0
cnVlOwogICAgICAgIHJldHVybiBmYWxsYmFjazsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY3N2
RXNjYXBlKHZhbCkgewogICAgICAgIGNvbnN0IHMgPSBTdHJpbmcodmFsID8/ICcnKTsKICAgICAg
ICByZXR1cm4gL1siLFxyXG5dLy50ZXN0KHMpID8gYCIke3MucmVwbGFjZSgvIi9nLCAnIiInKX0i
YCA6IHM7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlQ3N2TGluZShsaW5lKSB7CiAgICAg
ICAgY29uc3Qgb3V0ID0gW107CiAgICAgICAgbGV0IGN1ciA9ICcnOwogICAgICAgIGxldCBpblF1
b3RlcyA9IGZhbHNlOwogICAgICAgIGZvciAobGV0IGkgPSAwOyBpIDwgbGluZS5sZW5ndGg7IGkr
KykgewogICAgICAgICAgY29uc3QgY2ggPSBsaW5lW2ldOwogICAgICAgICAgaWYgKGluUXVvdGVz
KSB7CiAgICAgICAgICAgIGlmIChjaCA9PT0gJyInICYmIGxpbmVbaSArIDFdID09PSAnIicpIHsg
Y3VyICs9ICciJzsgaSsrOyB9CiAgICAgICAgICAgIGVsc2UgaWYgKGNoID09PSAnIicpIGluUXVv
dGVzID0gZmFsc2U7CiAgICAgICAgICAgIGVsc2UgY3VyICs9IGNoOwogICAgICAgICAgfSBlbHNl
IGlmIChjaCA9PT0gJyInKSB7CiAgICAgICAgICAgIGluUXVvdGVzID0gdHJ1ZTsKICAgICAgICAg
IH0gZWxzZSBpZiAoY2ggPT09ICcsJykgewogICAgICAgICAgICBvdXQucHVzaChjdXIudHJpbSgp
KTsKICAgICAgICAgICAgY3VyID0gJyc7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBj
dXIgKz0gY2g7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIG91dC5wdXNoKGN1ci50cmlt
KCkpOwogICAgICAgIHJldHVybiBvdXQ7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxlY3RB
bGxEaXJlY3RSdWxlSXRlbXMoKSB7CiAgICAgICAgY29uc3QgZ3JvdXBJZHMgPSBnZXRHcm91cElk
cygpOwogICAgICAgIGNvbnN0IGRpc2FibGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZGlz
YWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgY29uc3QgY3VzdG9tRW50cmllcyA9IHN0YXRl
LmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXTsKICAgICAgICBjb25zdCBpdGVtcyA9IFtdOwog
ICAgICAgIGZvciAoY29uc3QgZ2lkIG9mIGdyb3VwSWRzKSB7CiAgICAgICAgICBjb25zdCBpbmZv
ID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgZm9yIChjb25zdCBkIG9mIGluZm8uZG9t
YWlucykgewogICAgICAgICAgICBpdGVtcy5wdXNoKHsKICAgICAgICAgICAgICBncm91cDogZ2lk
LAogICAgICAgICAgICAgIGdyb3VwVGl0bGU6IGluZm8udGl0bGUsCiAgICAgICAgICAgICAgZG9t
YWluOiBkLmRvbWFpbiwKICAgICAgICAgICAgICBsYWJlbDogZC5sYWJlbCB8fCBkLmRvbWFpbiwK
ICAgICAgICAgICAgICBlbmFibGVkOiAhZGlzYWJsZWRTZXQuaGFzKGQuZG9tYWluKQogICAgICAg
ICAgICB9KTsKICAgICAgICAgIH0KICAgICAgICAgIGZvciAoY29uc3QgYyBvZiBjdXN0b21FbnRy
aWVzKSB7CiAgICAgICAgICAgIGlmIChjLmdyb3VwICE9PSBnaWQpIGNvbnRpbnVlOwogICAgICAg
ICAgICBpdGVtcy5wdXNoKHsKICAgICAgICAgICAgICBncm91cDogZ2lkLAogICAgICAgICAgICAg
IGdyb3VwVGl0bGU6IGluZm8udGl0bGUsCiAgICAgICAgICAgICAgZG9tYWluOiBjLmRvbWFpbiwK
ICAgICAgICAgICAgICBsYWJlbDogYy5sYWJlbCB8fCBjLmRvbWFpbiwKICAgICAgICAgICAgICBl
bmFibGVkOiBjLmVuYWJsZWQgIT09IGZhbHNlCiAgICAgICAgICAgIH0pOwogICAgICAgICAgfQog
ICAgICAgIH0KICAgICAgICByZXR1cm4gaXRlbXM7CiAgICAgIH0KCiAgICAgICQoJyNkci1pbXBv
cnQtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3Qg
ZmFsbGJhY2tHaWQgPSBzdGF0ZS5kckFjdGl2ZUNhdCA9PT0gJ3VzZXJzJyA/ICdjdXN0b20nIDog
c3RhdGUuZHJBY3RpdmVDYXQ7CiAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZmFs
bGJhY2tHaWQpOwogICAgICAgICQoJyNpbXAtdGl0bGUnKS50ZXh0Q29udGVudCA9ICflr7zlhaXn
m7Tov57op4TliJnvvIjmlK/mjIHot6jliIbnu4TvvIknOwogICAgICAgICQoJyNpbXAtZGVzYycp
LnRleHRDb250ZW50ID0gYOaUr+aMgeS4gOasoeWvvOWFpeWFqOmDqCA0IOS4quWIhue7hO+8jOiH
quWKqOaPkOWPluagueWfn+WQjeWOu+mHje+8m+ecgeeVpeWIhue7hOWIl+aXtum7mOiupOW9kuWF
peOAjCR7aW5mby50aXRsZX3jgI3jgIJgOwogICAgICAgICQoJyNpbXAtb3ZlcndyaXRlJykuY2hl
Y2tlZCA9IGZhbHNlOwogICAgICAgIGltcG9ydERpYWxvZy5zaG93TW9kYWwoKTsKICAgICAgfSk7
CgogICAgICAkKCcjaW1wLWNzdi10cGwtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAo
KSA9PiB7CiAgICAgICAgY29uc3QgbGluZXMgPSBbCiAgICAgICAgICAnZ3JvdXAsZG9tYWluLGxh
YmVsLGVuYWJsZWQnLAogICAgICAgICAgJ+S4reaWh+iuuuaWh+W6kyxodHRwczovL3d3dy5jbmtp
Lm5ldCzkuK3lm73nn6XnvZEsMScsCiAgICAgICAgICAn6Iux5paH6K665paH5bqTLGh0dHBzOi8v
aWVlZXhwbG9yZS5pZWVlLm9yZy9kb2N1bWVudC8xMjMsSUVFRSBYcGxvcmUsMScsCiAgICAgICAg
ICAn5pWZ6IKy572RIGVkdS5jbixlZHUuY24s5Lit5Zu95pWZ6IKy56eR56CU572RLDEnLAogICAg
ICAgICAgJ+iHquWumuS5ieebtOi/nue9keermSxodHRwczovL2xpYi5uZXUuZWR1LmNuLOS4nOWM
l+Wkp+WtpuWbvuS5pummhiwxJwogICAgICAgIF07CiAgICAgICAgY29uc3QgY3N2ID0gJ1x1RkVG
RicgKyBsaW5lcy5qb2luKCdcclxuJykgKyAnXHJcbic7CiAgICAgICAgY29uc3QgdXJsID0gVVJM
LmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hhcnNl
dD11dGYtOCcgfSkpOwogICAgICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdh
Jyk7CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1
bGVzLXRlbXBsYXRlLmNzdic7CiAgICAgICAgYS5jbGljaygpOwogICAgICAgIHNldFRpbWVvdXQo
KCkgPT4gVVJMLnJldm9rZU9iamVjdFVSTCh1cmwpLCAxMDAwKTsKICAgICAgfSk7CgogICAgICAk
KCcjaW1wLXBpY2stZmlsZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsK
ICAgICAgICBpbXBvcnREaWFsb2cuY2xvc2UoKTsKICAgICAgICAkKCcjZHItZmlsZS1pbnB1dCcp
LmNsaWNrKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWZpbGUtaW5wdXQnKS5hZGRFdmVudExp
c3RlbmVyKCdjaGFuZ2UnLCBlID0+IHsKICAgICAgICBjb25zdCBpbnB1dCA9IGUudGFyZ2V0Owog
ICAgICAgIGNvbnN0IGZpbGUgPSBpbnB1dC5maWxlcyAmJiBpbnB1dC5maWxlc1swXTsKICAgICAg
ICBpZiAoIWZpbGUpIHJldHVybjsKICAgICAgICBjb25zdCBvdmVyd3JpdGUgPSBCb29sZWFuKCQo
JyNpbXAtb3ZlcndyaXRlJykgJiYgJCgnI2ltcC1vdmVyd3JpdGUnKS5jaGVja2VkKTsKICAgICAg
ICBjb25zdCByZWFkZXIgPSBuZXcgRmlsZVJlYWRlcigpOwogICAgICAgIHJlYWRlci5vbmxvYWQg
PSBhc3luYyAoKSA9PiB7CiAgICAgICAgICBjb25zdCB0ZXh0ID0gU3RyaW5nKHJlYWRlci5yZXN1
bHQgfHwgJycpOwogICAgICAgICAgY29uc3QgZmFsbGJhY2tHaWQgPSBzdGF0ZS5kckFjdGl2ZUNh
dCA9PT0gJ3VzZXJzJyA/ICdjdXN0b20nIDogc3RhdGUuZHJBY3RpdmVDYXQ7CiAgICAgICAgICBj
b25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgICBjb25zdCB2YWxpZEdyb3Vw
U2V0ID0gbmV3IFNldChncm91cElkcyk7CgogICAgICAgICAgY29uc3QgcmF3UmVjb3JkcyA9IFtd
OwogICAgICAgICAgbGV0IGZpbGVFbmFibGVkR3JvdXBzID0gbnVsbDsKICAgICAgICAgIGxldCBm
aWxlRGlzYWJsZWREb21haW5zID0gbnVsbDsKCiAgICAgICAgICBjb25zdCBmbmFtZSA9IGZpbGUu
bmFtZS50b0xvd2VyQ2FzZSgpOwogICAgICAgICAgaWYgKGZuYW1lLmVuZHNXaXRoKCcuanNvbicp
KSB7CiAgICAgICAgICAgIHRyeSB7CiAgICAgICAgICAgICAgY29uc3Qgb2JqID0gSlNPTi5wYXJz
ZSh0ZXh0KTsKICAgICAgICAgICAgICBpZiAob2JqICYmICFBcnJheS5pc0FycmF5KG9iaikpIHsK
ICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0FycmF5KG9iai5lbmFibGVkX2dyb3VwcykpIHsK
ICAgICAgICAgICAgICAgICAgZmlsZUVuYWJsZWRHcm91cHMgPSBvYmouZW5hYmxlZF9ncm91cHMu
bWFwKHJlc29sdmVHcm91cElkKS5maWx0ZXIoZyA9PiB2YWxpZEdyb3VwU2V0LmhhcyhnKSk7CiAg
ICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICBpZiAoQXJyYXkuaXNBcnJheShvYmouZGlz
YWJsZWRfZG9tYWlucykpIHsKICAgICAgICAgICAgICAgICAgZmlsZURpc2FibGVkRG9tYWlucyA9
IG9iai5kaXNhYmxlZF9kb21haW5zLm1hcChub3JtYWxpemVSb290RG9tYWluKS5maWx0ZXIoQm9v
bGVhbik7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIGNv
bnN0IGxpc3QgPSBBcnJheS5pc0FycmF5KG9iaikKICAgICAgICAgICAgICAgID8gb2JqCiAgICAg
ICAgICAgICAgICA6IChBcnJheS5pc0FycmF5KG9iai5pdGVtcykgPyBvYmouaXRlbXMgOiAob2Jq
LmN1c3RvbV9lbnRyaWVzIHx8IG9iai5zaXRlcyB8fCBvYmouZG9tYWlucyB8fCBbXSkpOwogICAg
ICAgICAgICAgIGxpc3QuZm9yRWFjaChpdGVtID0+IHsKICAgICAgICAgICAgICAgIGlmICh0eXBl
b2YgaXRlbSA9PT0gJ3N0cmluZycpIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNo
KHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGl0ZW0sIGxhYmVsOiAnJywgZW5hYmxlZDog
dHJ1ZSB9KTsKICAgICAgICAgICAgICAgIH0gZWxzZSBpZiAoaXRlbSAmJiB0eXBlb2YgaXRlbSA9
PT0gJ29iamVjdCcpIHsKICAgICAgICAgICAgICAgICAgY29uc3QgZyA9IHJlc29sdmVHcm91cElk
KGl0ZW0uZ3JvdXApIHx8IGZhbGxiYWNrR2lkOwogICAgICAgICAgICAgICAgICByYXdSZWNvcmRz
LnB1c2goewogICAgICAgICAgICAgICAgICAgIGdyb3VwOiBnLAogICAgICAgICAgICAgICAgICAg
IGRvbWFpbjogaXRlbS5kb21haW4sCiAgICAgICAgICAgICAgICAgICAgbGFiZWw6IGl0ZW0ubGFi
ZWwgfHwgaXRlbS5uYW1lIHx8ICcnLAogICAgICAgICAgICAgICAgICAgIGVuYWJsZWQ6IHBhcnNl
RW5hYmxlZEZsYWcoaXRlbS5lbmFibGVkLCB0cnVlKQogICAgICAgICAgICAgICAgICB9KTsKICAg
ICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9KTsKICAgICAgICAgICAgfSBjYXRjaCAoXykg
ewogICAgICAgICAgICAgIHRvYXN0KCdKU09OIOaWh+S7tuino+aekOWksei0pScsIHRydWUpOwog
ICAgICAgICAgICAgIGlucHV0LnZhbHVlID0gJyc7CiAgICAgICAgICAgICAgcmV0dXJuOwogICAg
ICAgICAgICB9CiAgICAgICAgICB9IGVsc2UgaWYgKGZuYW1lLmVuZHNXaXRoKCcuY3N2JykpIHsK
ICAgICAgICAgICAgdGV4dC5yZXBsYWNlKC9eXHVGRUZGLywgJycpLnNwbGl0KC9ccj9cbi8pLmZv
ckVhY2gobGluZSA9PiB7CiAgICAgICAgICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJpbSgp
OwogICAgICAgICAgICAgIGlmICghdHJpbW1lZCkgcmV0dXJuOwogICAgICAgICAgICAgIGNvbnN0
IGNvbHMgPSBwYXJzZUNzdkxpbmUodHJpbW1lZCk7CiAgICAgICAgICAgICAgaWYgKCFjb2xzLmxl
bmd0aCB8fCAhY29sc1swXSkgcmV0dXJuOwogICAgICAgICAgICAgIGlmICgvXihncm91cHzliIbn
u4R857uEfGRvbWFpbnzln5/lkI18572R56uZKSQvaS50ZXN0KGNvbHNbMF0pICYmICghY29sc1sx
XSB8fCAvXihkb21haW585Z+f5ZCNfOe9keermXxsYWJlbHzlpIfms6gpJC9pLnRlc3QoY29sc1sx
XSkpKSB7CiAgICAgICAgICAgICAgICByZXR1cm47CiAgICAgICAgICAgICAgfQogICAgICAgICAg
ICAgIGlmIChjb2xzLmxlbmd0aCA+PSA0KSB7CiAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVz
b2x2ZUdyb3VwSWQoY29sc1swXSkgfHwgZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICByYXdS
ZWNvcmRzLnB1c2goeyBncm91cDogZywgZG9tYWluOiBjb2xzWzFdLCBsYWJlbDogY29sc1syXSB8
fCAnJywgZW5hYmxlZDogcGFyc2VFbmFibGVkRmxhZyhjb2xzWzNdLCB0cnVlKSB9KTsKICAgICAg
ICAgICAgICB9IGVsc2UgaWYgKGNvbHMubGVuZ3RoID09PSAzKSB7CiAgICAgICAgICAgICAgICBj
b25zdCBnMCA9IHJlc29sdmVHcm91cElkKGNvbHNbMF0pOwogICAgICAgICAgICAgICAgaWYgKGcw
KSB7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnMCwgZG9tYWlu
OiBjb2xzWzFdLCBsYWJlbDogY29sc1syXSB8fCAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAg
ICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdy
b3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBjb2xzWzBdLCBsYWJlbDogY29sc1sxXSB8fCAnJywg
ZW5hYmxlZDogcGFyc2VFbmFibGVkRmxhZyhjb2xzWzJdLCB0cnVlKSB9KTsKICAgICAgICAgICAg
ICAgIH0KICAgICAgICAgICAgICB9IGVsc2UgaWYgKGNvbHMubGVuZ3RoID09PSAyKSB7CiAgICAg
ICAgICAgICAgICBjb25zdCBnMCA9IHJlc29sdmVHcm91cElkKGNvbHNbMF0pOwogICAgICAgICAg
ICAgICAgaWYgKGcwICYmIG5vcm1hbGl6ZVJvb3REb21haW4oY29sc1sxXSkpIHsKICAgICAgICAg
ICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcwLCBkb21haW46IGNvbHNbMV0sIGxh
YmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAg
ICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWlu
OiBjb2xzWzBdLCBsYWJlbDogY29sc1sxXSB8fCAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAg
ICAgICAgICAgIH0KICAgICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgICAgcmF3UmVj
b3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiAn
JywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgICB9CiAgICAgICAgICAgIH0pOwogICAg
ICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgdGV4dC5zcGxpdCgvXHI/XG4vKS5mb3JFYWNoKGxp
bmUgPT4gewogICAgICAgICAgICAgIGNvbnN0IHRyaW1tZWQgPSBsaW5lLnRyaW0oKTsKICAgICAg
ICAgICAgICBpZiAoIXRyaW1tZWQgfHwgdHJpbW1lZC5zdGFydHNXaXRoKCcjJykgfHwgL15wYXls
b2FkXHMqOi9pLnRlc3QodHJpbW1lZCkpIHJldHVybjsKICAgICAgICAgICAgICBjb25zdCBtID0g
L0RPTUFJTig/Oi1TVUZGSVgpP1xzKixccyooW14sXHMjXSspL2kuZXhlYyh0cmltbWVkKTsKICAg
ICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjog
bSA/IG1bMV0gOiB0cmltbWVkLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAg
ICAgIH0pOwogICAgICAgICAgfQoKICAgICAgICAgIGlucHV0LnZhbHVlID0gJyc7CgogICAgICAg
ICAgY29uc3QgcHJlc2V0TWFwID0ge307CiAgICAgICAgICBmb3IgKGNvbnN0IGdpZCBvZiBncm91
cElkcykgewogICAgICAgICAgICBwcmVzZXRNYXBbZ2lkXSA9IG5ldyBTZXQoZ2V0UHJlc2V0SW5m
byhnaWQpLmRvbWFpbnMubWFwKGQgPT4gZC5kb21haW4udG9Mb3dlckNhc2UoKSkpOwogICAgICAg
ICAgfQoKICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkR3JvdXBzID0gKG92ZXJ3cml0ZSAmJiBm
aWxlRW5hYmxlZEdyb3VwcyAhPT0gbnVsbCkKICAgICAgICAgICAgPyBmaWxlRW5hYmxlZEdyb3Vw
cwogICAgICAgICAgICA6IFsuLi4oc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzIHx8IFtdKV07
CiAgICAgICAgICBjb25zdCBuZXh0RGlzYWJsZWRTZXQgPSBuZXcgU2V0KChvdmVyd3JpdGUgJiYg
ZmlsZURpc2FibGVkRG9tYWlucyAhPT0gbnVsbCkKICAgICAgICAgICAgPyBmaWxlRGlzYWJsZWRE
b21haW5zCiAgICAgICAgICAgIDogKHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtd
KSk7CgogICAgICAgICAgY29uc3QgY3VzdG9tTWFwID0gbmV3IE1hcCgpOwogICAgICAgICAgaWYg
KCFvdmVyd3JpdGUpIHsKICAgICAgICAgICAgZm9yIChjb25zdCBjIG9mIChzdGF0ZS5kckRhdGEu
Y3VzdG9tX2VudHJpZXMgfHwgW10pKSB7CiAgICAgICAgICAgICAgY3VzdG9tTWFwLnNldChgJHtj
Lmdyb3VwfTo6JHtjLmRvbWFpbn1gLCB7IC4uLmMgfSk7CiAgICAgICAgICAgIH0KICAgICAgICAg
IH0KCiAgICAgICAgICBsZXQgYWRkZWRDb3VudCA9IDA7CiAgICAgICAgICBsZXQgdXBkYXRlZENv
dW50ID0gMDsKICAgICAgICAgIGxldCBza2lwcGVkQ291bnQgPSAwOwogICAgICAgICAgY29uc3Qg
dG91Y2hlZEdyb3VwcyA9IG5ldyBTZXQoKTsKCiAgICAgICAgICBmb3IgKGNvbnN0IHJlYyBvZiBy
YXdSZWNvcmRzKSB7CiAgICAgICAgICAgIGNvbnN0IGRvbSA9IG5vcm1hbGl6ZVJvb3REb21haW4o
cmVjLmRvbWFpbik7CiAgICAgICAgICAgIGNvbnN0IGdpZCA9IHZhbGlkR3JvdXBTZXQuaGFzKHJl
Yy5ncm91cCkgPyByZWMuZ3JvdXAgOiBmYWxsYmFja0dpZDsKICAgICAgICAgICAgaWYgKCFkb20p
IHsgc2tpcHBlZENvdW50Kys7IGNvbnRpbnVlOyB9CiAgICAgICAgICAgIHRvdWNoZWRHcm91cHMu
YWRkKGdpZCk7CiAgICAgICAgICAgIGlmIChwcmVzZXRNYXBbZ2lkXSAmJiBwcmVzZXRNYXBbZ2lk
XS5oYXMoZG9tKSkgewogICAgICAgICAgICAgIGNvbnN0IHdhc0Rpc2FibGVkID0gbmV4dERpc2Fi
bGVkU2V0Lmhhcyhkb20pOwogICAgICAgICAgICAgIGlmIChyZWMuZW5hYmxlZCkgbmV4dERpc2Fi
bGVkU2V0LmRlbGV0ZShkb20pOwogICAgICAgICAgICAgIGVsc2UgbmV4dERpc2FibGVkU2V0LmFk
ZChkb20pOwogICAgICAgICAgICAgIGlmICh3YXNEaXNhYmxlZCA9PT0gcmVjLmVuYWJsZWQpIHVw
ZGF0ZWRDb3VudCsrOwogICAgICAgICAgICAgIGNvbnRpbnVlOwogICAgICAgICAgICB9CiAgICAg
ICAgICAgIGNvbnN0IGtleSA9IGAke2dpZH06OiR7ZG9tfWA7CiAgICAgICAgICAgIGNvbnN0IGxh
YmVsID0gU3RyaW5nKHJlYy5sYWJlbCB8fCAnJykudHJpbSgpOwogICAgICAgICAgICBpZiAoY3Vz
dG9tTWFwLmhhcyhrZXkpKSB7CiAgICAgICAgICAgICAgY29uc3QgcHJldiA9IGN1c3RvbU1hcC5n
ZXQoa2V5KTsKICAgICAgICAgICAgICBjb25zdCBuZXh0TGFiZWwgPSBsYWJlbCB8fCBwcmV2Lmxh
YmVsIHx8IGRvbTsKICAgICAgICAgICAgICBjb25zdCBuZXh0RW5hYmxlZCA9IHJlYy5lbmFibGVk
ICE9PSBmYWxzZTsKICAgICAgICAgICAgICBpZiAocHJldi5sYWJlbCAhPT0gbmV4dExhYmVsIHx8
IChwcmV2LmVuYWJsZWQgIT09IGZhbHNlKSAhPT0gbmV4dEVuYWJsZWQpIHsKICAgICAgICAgICAg
ICAgIGN1c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjogZG9tLCBsYWJlbDog
bmV4dExhYmVsLCBlbmFibGVkOiBuZXh0RW5hYmxlZCB9KTsKICAgICAgICAgICAgICAgIHVwZGF0
ZWRDb3VudCsrOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAg
ICAgICBjdXN0b21NYXAuc2V0KGtleSwgeyBncm91cDogZ2lkLCBkb21haW46IGRvbSwgbGFiZWw6
IGxhYmVsIHx8IGRvbSwgZW5hYmxlZDogcmVjLmVuYWJsZWQgIT09IGZhbHNlIH0pOwogICAgICAg
ICAgICAgIGFkZGVkQ291bnQrKzsKICAgICAgICAgICAgfQogICAgICAgICAgfQoKICAgICAgICAg
IGlmICghb3ZlcndyaXRlICYmIGFkZGVkQ291bnQgPT09IDAgJiYgdXBkYXRlZENvdW50ID09PSAw
KSB7CiAgICAgICAgICAgIHRvYXN0KGDmnKrlj5HnjrDlj6/mlrDlop7miJbmm7TmlrDnmoTmnInm
lYjop4TliJkke3NraXBwZWRDb3VudCA/IGDvvIjot7Pov4cgJHtza2lwcGVkQ291bnR9IOadoeaX
oOaViO+8iWAgOiAnJ31gLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgfQoK
ICAgICAgICAgIGNvbnN0IHN1bW1hcnkgPSBvdmVyd3JpdGUKICAgICAgICAgICAgPyBg5bey5pW0
5py66L+Y5Y6f77ya5paw5aKeICR7YWRkZWRDb3VudH0g5p2h44CB5pu05pawICR7dXBkYXRlZENv
dW50fSDmnaHvvIjmtonlj4ogJHt0b3VjaGVkR3JvdXBzLnNpemV9IOS4quWIhue7hO+8iWAKICAg
ICAgICAgICAgOiBg5bey5a+85YWl77ya5paw5aKeICR7YWRkZWRDb3VudH0g5p2h44CB5pu05paw
ICR7dXBkYXRlZENvdW50fSDmnaHvvIjmtonlj4ogJHt0b3VjaGVkR3JvdXBzLnNpemV9IOS4quWI
hue7hO+8iWA7CiAgICAgICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgICBl
bmFibGVkX2dyb3VwczogbmV4dEVuYWJsZWRHcm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2Rv
bWFpbnM6IEFycmF5LmZyb20obmV4dERpc2FibGVkU2V0KSwKICAgICAgICAgICAgY3VzdG9tX2Vu
dHJpZXM6IEFycmF5LmZyb20oY3VzdG9tTWFwLnZhbHVlcygpKQogICAgICAgICAgfSwgc2tpcHBl
ZENvdW50ID8gYCR7c3VtbWFyeX3vvIzot7Pov4cgJHtza2lwcGVkQ291bnR9IOadoeaXoOaViGAg
OiBzdW1tYXJ5KTsKICAgICAgICB9OwogICAgICAgIHJlYWRlci5yZWFkQXNUZXh0KGZpbGUpOwog
ICAgICB9KTsKCiAgICAgICQoJyNkci1leHBvcnQtY3N2LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGl0ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1
bGVJdGVtcygpOwogICAgICAgIGNvbnN0IHJvd3MgPSBbJ2dyb3VwLGRvbWFpbixsYWJlbCxlbmFi
bGVkJ107CiAgICAgICAgZm9yIChjb25zdCBpdCBvZiBpdGVtcykgewogICAgICAgICAgcm93cy5w
dXNoKFsKICAgICAgICAgICAgY3N2RXNjYXBlKGl0Lmdyb3VwVGl0bGUpLAogICAgICAgICAgICBj
c3ZFc2NhcGUoaXQuZG9tYWluKSwKICAgICAgICAgICAgY3N2RXNjYXBlKGl0LmxhYmVsKSwKICAg
ICAgICAgICAgaXQuZW5hYmxlZCA/ICcxJyA6ICcwJwogICAgICAgICAgXS5qb2luKCcsJykpOwog
ICAgICAgIH0KICAgICAgICBjb25zdCBjc3YgPSAnXHVGRUZGJyArIHJvd3Muam9pbignXHJcbicp
ICsgJ1xyXG4nOwogICAgICAgIGNvbnN0IHVybCA9IFVSTC5jcmVhdGVPYmplY3RVUkwobmV3IEJs
b2IoW2Nzdl0sIHsgdHlwZTogJ3RleHQvY3N2O2NoYXJzZXQ9dXRmLTgnIH0pKTsKICAgICAgICBj
b25zdCBhID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnYScpOwogICAgICAgIGEuaHJlZiA9IHVy
bDsKICAgICAgICBhLmRvd25sb2FkID0gJ2RpcmVjdC1ydWxlcy1hbGwuY3N2JzsKICAgICAgICBh
LmNsaWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9PiBVUkwucmV2b2tlT2JqZWN0VVJMKHVy
bCksIDEwMDApOwogICAgICAgIHRvYXN0KGDlt7Llr7zlh7rlhajpg6ggNCDkuKrliIbnu4TlhbEg
JHtpdGVtcy5sZW5ndGh9IOadoeinhOWIme+8iENTVu+8iWApOwogICAgICB9KTsKCiAgICAgICQo
JyNkci1leHBvcnQtanNvbi1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsK
ICAgICAgICBjb25zdCBpdGVtcyA9IGNvbGxlY3RBbGxEaXJlY3RSdWxlSXRlbXMoKTsKICAgICAg
ICBjb25zdCBwYXlsb2FkID0gewogICAgICAgICAgdmVyc2lvbjogMiwKICAgICAgICAgIGV4cG9y
dGVkX2F0OiBuZXcgRGF0ZSgpLnRvSVNPU3RyaW5nKCksCiAgICAgICAgICBlbmFibGVkX2dyb3Vw
czogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzIHx8IFtdLAogICAgICAgICAgZGlzYWJsZWRf
ZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10sCiAgICAgICAgICBj
dXN0b21fZW50cmllczogc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdLAogICAgICAg
ICAgaXRlbXM6IGl0ZW1zLm1hcCgoeyBncm91cCwgZG9tYWluLCBsYWJlbCwgZW5hYmxlZCB9KSA9
PiAoeyBncm91cCwgZG9tYWluLCBsYWJlbCwgZW5hYmxlZCB9KSkKICAgICAgICB9OwogICAgICAg
IGNvbnN0IHVybCA9IFVSTC5jcmVhdGVPYmplY3RVUkwobmV3IEJsb2IoW0pTT04uc3RyaW5naWZ5
KHBheWxvYWQsIG51bGwsIDIpXSwgeyB0eXBlOiAnYXBwbGljYXRpb24vanNvbicgfSkpOwogICAg
ICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVm
ID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWJhY2t1cC5qc29uJzsK
ICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9PiBVUkwucmV2b2tlT2Jq
ZWN0VVJMKHVybCksIDEwMDApOwogICAgICAgIHRvYXN0KGDlt7Llr7zlh7rlhajpg6ggNCDkuKrl
iIbnu4TlhbEgJHtpdGVtcy5sZW5ndGh9IOadoeinhOWIme+8iEpTT07vvIlgKTsKICAgICAgfSk7
CgogICAgICAvKiBJbml0aWFsIExvYWQgJiBJbmRlcGVuZGVudCBQb2xsaW5nICgxcyB1c2Vycywg
NXMgc3lzdGVtIGhlYWx0aCwgNjBzIGhpc3RvcnkpICovCiAgICAgIGxvYWQodHJ1ZSk7CiAgICAg
IGxvYWRTeXN0ZW0oKTsKICAgICAgbG9hZEhpc3RvcnkoKTsKICAgICAgbG9hZERpcmVjdFJ1bGVz
KCk7CiAgICAgIHNldEludGVydmFsKCgpID0+IHsKICAgICAgICBjb25zdCBtb2RhbE9wZW4gPSBz
dGF0ZS5kcmF3ZXJVc2VyICE9PSBudWxsIHx8IGNyZWF0ZURpYWxvZy5vcGVuIHx8IHJlc2V0RGlh
bG9nLm9wZW4gfHwgcmVzZXRSZXN1bHREaWFsb2cub3BlbiB8fCBkZWxldGVEaWFsb2cub3BlbiB8
fCBpbXBvcnREaWFsb2cub3BlbjsKICAgICAgICBpZiAoIXN0YXRlLmJ1c3kgJiYgIW1vZGFsT3Bl
bikgbG9hZChmYWxzZSk7CiAgICAgIH0sIDEwMDApOwogICAgICBzZXRJbnRlcnZhbCgoKSA9PiB7
IGxvYWRTeXN0ZW0oKTsgfSwgNTAwMCk7CiAgICAgIHNldEludGVydmFsKCgpID0+IHsgbG9hZEhp
c3RvcnkoKTsgfSwgNjAwMDApOwogICAgfSkoKTsKICA8L3NjcmlwdD4KPC9ib2R5Pgo8L2h0bWw+
Cg==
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
    # 严格多用户订阅、管理员网页和 API 全部由本机 sb-user 后端处理。
    # 订阅响应会动态附加 Subscription-Userinfo，让 Clash 显示已用/总量进度条；
    # 后端同时验证用户令牌，page/api 仍只允许管理员访问。
    # 花括号量词必须置于引号内，否则 Nginx 会把 } 误解析为 location 结束符。
    location ~ \"^/user/[a-f0-9]{64}/(clash-campus-free|proxies|direct-rules|page|api(?:/.*)?)$\" {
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

  # VPS 自托管论文库/校园网自定义直连规则，每 300 秒热更新。
  custom-direct:
    type: http
    behavior: classical
    format: yaml
    url: "http://127.0.0.1:18081/user/placeholder/direct-rules"
    path: ./ruleset/custom-direct.yaml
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
  - RULE-SET,custom-direct,DIRECT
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
