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
c3lzCmltcG9ydCB0aHJlYWRpbmcKaW1wb3J0IHRpbWUKaW1wb3J0IHVybGxpYi5wYXJzZQppbXBv
cnQgdXVpZApmcm9tIHBhdGhsaWIgaW1wb3J0IFBhdGgKCnRyeToKICAgIGltcG9ydCBmY250bApl
eGNlcHQgSW1wb3J0RXJyb3I6ICAjIFdpbmRvd3MgdW5pdCB0ZXN0czsgZGVwbG95ZWQgdGFyZ2V0
cyBhcmUgTGludXguCiAgICBmY250bCA9IE5vbmUKCgpXT1JLX0RJUiA9IFBhdGgob3MuZW52aXJv
bi5nZXQoIlNCX1dPUktfRElSIiwgIi9ldGMvc2luZy1ib3giKSkKQ09ORl9ESVIgPSBXT1JLX0RJ
UiAvICJjb25mIgpTVUJTQ1JJQkVfRElSID0gV09SS19ESVIgLyAic3Vic2NyaWJlIgpVU0VSU19E
SVIgPSBXT1JLX0RJUiAvICJ1c2VycyIKREJfUEFUSCA9IFdPUktfRElSIC8gInVzZXJzLmRiIgpT
SU5HX0JPWCA9IFdPUktfRElSIC8gInNpbmctYm94IgpBRE1JTl9QQUdFX1BBVEggPSBXT1JLX0RJ
UiAvICJhZG1pbi1wYWdlLmh0bWwiCldFQl9IT1NUID0gIjEyNy4wLjAuMSIKV0VCX1BPUlQgPSBp
bnQob3MuZW52aXJvbi5nZXQoIlNCX1VTRVJfV0VCX1BPUlQiLCAiMTgwODEiKSkKRFJZX1JVTiA9
IG9zLmVudmlyb24uZ2V0KCJTQl9VU0VSX0RSWV9SVU4iKSA9PSAiMSIKR0lCID0gMTAyNCAqKiAz
ClRJQiA9IDEwMjQgKiogNApERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBID0gNCAqIFRJQgpT
RVJWRVJfUVVPVEFfTUVUQV9LRVkgPSAic2VydmVyX21vbnRobHlfcXVvdGFfYnl0ZXMiClRSQUZG
SUNfTU9OVEhfTUVUQV9LRVkgPSAidHJhZmZpY19jeWNsZV9tb250aCIKQklMTElOR19SRVNFVF9E
QVlfTUVUQV9LRVkgPSAiYmlsbGluZ19yZXNldF9kYXkiCkFVVE9fRElTQUJMRV9NRVRBX0tFWSA9
ICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIKREVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWSA9IDEK
VFpfQ04gPSBkdC50aW1lem9uZShkdC50aW1lZGVsdGEoaG91cnM9OCkpCkRBVEVfUkUgPSByZS5j
b21waWxlKHIiXlxkezR9LVxkezJ9LVxkezJ9JCIpCkxFR0FDWV9NT05USF9SRSA9IHJlLmNvbXBp
bGUociJeXGR7NH0tXGR7Mn0kIikKTUFYX05PVEVfTEVOR1RIID0gNjQKVkFMSURfU1VCX01PREVT
ID0gKCJjYW1wdXMiLCAibm9ybWFsIikKUE9SVF9NSU4gPSAzMDAwMApQT1JUX01BWCA9IDM5OTk5
ClRVSUNfUE9SVF9NSU4gPSA0MDAwMApUVUlDX1BPUlRfTUFYID0gNDk5OTkKQ09VTlRFUl9JTiA9
ICJTQlVfSU4iCkNPVU5URVJfT1VUID0gIlNCVV9PVVQiCkNPVU5URVJfUFJFRklYID0gIlNCVSIK
TUFOQUdFRF9DT05GX0dMT0JTID0gKAogICAgIjMwX3NidXNlcl8qX2h5c3RlcmlhMl9pbmJvdW5k
cy5qc29uIiwKICAgICIzMV9zYnVzZXJfKl90dWljX2luYm91bmRzLmpzb24iLAopClVTRVJOQU1F
X1JFID0gcmUuY29tcGlsZShyIl5bQS1aYS16MC05Xy1dezEsMzJ9JCIpClRPS0VOX1JFID0gcmUu
Y29tcGlsZShyIl5bYS1mMC05XXs2NH0kIikKQU5TSV9SRSA9IHJlLmNvbXBpbGUociJceDFiXFtb
MC05O10qbSIpCkRJUkVDVF9SVUxFU19NRVRBX0tFWSA9ICJkaXJlY3RfcnVsZXNfanNvbiIKRElS
RUNUX1JVTEVfR1JPVVBfSURTID0gKCJjbl9wYXBlcnMiLCAiZW5fcGFwZXJzIiwgImNhbXB1c19j
b21tb24iLCAiY3VzdG9tIikKREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OID0g
anNvbi5kdW1wcygKICAgIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKSwgc2VwYXJhdG9ycz0o
IiwiLCAiOiIpCikKREVGQVVMVF9HTE9CQUxfRElSRUNUX1JVTEVTOiBkaWN0W3N0ciwgb2JqZWN0
XSA9IHsKICAgICJlbmFibGVkX2dyb3VwcyI6IFsiY3VzdG9tIl0sCiAgICAiZGlzYWJsZWRfZG9t
YWlucyI6IFtdLAogICAgImN1c3RvbV9lbnRyaWVzIjogW10sCn0KRElSRUNUX1JVTEVfUFJFU0VU
UzogZGljdFtzdHIsIGRpY3Rbc3RyLCBvYmplY3RdXSA9IHsKICAgICJjbl9wYXBlcnMiOiB7CiAg
ICAgICAgImlkIjogImNuX3BhcGVycyIsCiAgICAgICAgIm5hbWUiOiAi5Lit5paH6K665paH5bqT
IiwKICAgICAgICAiZG9tYWlucyI6IFsKICAgICAgICAgICAgeyJkb21haW4iOiAiY25raS5uZXQi
LCAibGFiZWwiOiAi5Lit5Zu955+l572RIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIndhbmZh
bmdkYXRhLmNvbS5jbiIsICJsYWJlbCI6ICLkuIfmlrnmlbDmja4ifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAiY3F2aXAuY29tIiwgImxhYmVsIjogIue7tOaZruacn+WIiiJ9LAogICAgICAgICAg
ICB7ImRvbWFpbiI6ICJjaGFveGluZy5jb20iLCAibGFiZWwiOiAi6LaF5pif5Y+R546wIn0sCiAg
ICAgICAgICAgIHsiZG9tYWluIjogImR1eGl1LmNvbSIsICJsYWJlbCI6ICLor7vnp4DlrabmnK8i
fSwKICAgICAgICAgICAgeyJkb21haW4iOiAibnN0bC5nb3YuY24iLCAibGFiZWwiOiAi5Zu95a62
56eR5oqA5Zu+5Lmm5paH54yu5Lit5b+DIn0sCiAgICAgICAgXSwKICAgIH0sCiAgICAiZW5fcGFw
ZXJzIjogewogICAgICAgICJpZCI6ICJlbl9wYXBlcnMiLAogICAgICAgICJuYW1lIjogIuiLseaW
h+iuuuaWh+W6kyIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjog
ImllZWUub3JnIiwgImxhYmVsIjogIklFRUUgWHBsb3JlIn0sCiAgICAgICAgICAgIHsiZG9tYWlu
IjogInNjaWVuY2VkaXJlY3QuY29tIiwgImxhYmVsIjogIlNjaWVuY2VEaXJlY3QifSwKICAgICAg
ICAgICAgeyJkb21haW4iOiAiZWxzZXZpZXIuY29tIiwgImxhYmVsIjogIkVsc2V2aWVyIn0sCiAg
ICAgICAgICAgIHsiZG9tYWluIjogInNwcmluZ2VyLmNvbSIsICJsYWJlbCI6ICJTcHJpbmdlciJ9
LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJzcHJpbmdlcmxpbmsuY29tIiwgImxhYmVsIjogIlNw
cmluZ2VyTGluayJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJ3ZWJvZnNjaWVuY2UuY29tIiwg
ImxhYmVsIjogIldlYiBvZiBTY2llbmNlIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImNsYXJp
dmF0ZS5jb20iLCAibGFiZWwiOiAiQ2xhcml2YXRlIOenkeedv+WUr+WuiSJ9LAogICAgICAgICAg
ICB7ImRvbWFpbiI6ICJhY20ub3JnIiwgImxhYmVsIjogIkFDTSBEaWdpdGFsIExpYnJhcnkifSwK
ICAgICAgICAgICAgeyJkb21haW4iOiAibmF0dXJlLmNvbSIsICJsYWJlbCI6ICJOYXR1cmUifSwK
ICAgICAgICAgICAgeyJkb21haW4iOiAid2lsZXkuY29tIiwgImxhYmVsIjogIldpbGV5In0sCiAg
ICAgICAgICAgIHsiZG9tYWluIjogInRhbmRmb25saW5lLmNvbSIsICJsYWJlbCI6ICJUYXlsb3Ig
JiBGcmFuY2lzIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm1kcGkuY29tIiwgImxhYmVsIjog
Ik1EUEkifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiYWNzLm9yZyIsICJsYWJlbCI6ICJBQ1Mg
576O5Zu95YyW5a2m5LyaIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImFwcy5vcmciLCAibGFi
ZWwiOiAiQVBTIOe+juWbveeJqeeQhuWtpuS8miJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJp
b3Aub3JnIiwgImxhYmVsIjogIklPUCDoi7Hlm73niannkIblrabkvJoifSwKICAgICAgICAgICAg
eyJkb21haW4iOiAib3hmb3Jkam91cm5hbHMub3JnIiwgImxhYmVsIjogIk94Zm9yZCBKb3VybmFs
cyJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJvdXAuY29tIiwgImxhYmVsIjogIueJm+a0peWk
p+WtpuWHuueJiOekviBPVVAifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiY2FtYnJpZGdlLm9y
ZyIsICJsYWJlbCI6ICLliZHmoaXlpKflrablh7rniYjnpL4ifSwKICAgICAgICAgICAgeyJkb21h
aW4iOiAic2FnZXB1Yi5jb20iLCAibGFiZWwiOiAiU0FHRSBQdWJsaWNhdGlvbnMifSwKICAgICAg
ICAgICAgeyJkb21haW4iOiAic2NpZW5jZWRpcmVjdGFzc2V0cy5jb20iLCAibGFiZWwiOiAiU2Np
ZW5jZURpcmVjdCDpnZnmgIHotYTmupAifSwKICAgICAgICBdLAogICAgfSwKICAgICJjYW1wdXNf
Y29tbW9uIjogewogICAgICAgICJpZCI6ICJjYW1wdXNfY29tbW9uIiwKICAgICAgICAibmFtZSI6
ICLmlZnogrLnvZEgZWR1LmNuIiwKICAgICAgICAiZG9tYWlucyI6IFsKICAgICAgICAgICAgeyJk
b21haW4iOiAiZWR1LmNuIiwgImxhYmVsIjogIuWFqOWbvemrmOagoeWPiuenkeeglOmZouaJgOWf
n+WQjSJ9LAogICAgICAgIF0sCiAgICB9LAogICAgImN1c3RvbSI6IHsKICAgICAgICAiaWQiOiAi
Y3VzdG9tIiwKICAgICAgICAibmFtZSI6ICLoh6rlrprkuYnnm7Tov57nvZHnq5kiLAogICAgICAg
ICJkb21haW5zIjogW10sCiAgICB9LAp9Ck1VTFRJX1BBUlRfUFVCTElDX1NVRkZJWEVTID0gZnJv
emVuc2V0KHsKICAgICJlZHUuY24iLCAiZ292LmNuIiwgImNvbS5jbiIsICJuZXQuY24iLCAib3Jn
LmNuIiwgImFjLmNuIiwgIm1pbC5jbiIsCiAgICAiY28udWsiLCAiYWMudWsiLCAib3JnLnVrIiwg
Imdvdi51ayIsCiAgICAiY28uanAiLCAiYWMuanAiLCAibmUuanAiLCAib3IuanAiLCAiZ28uanAi
LAogICAgImNvbS5oayIsICJlZHUuaGsiLCAiZ292LmhrIiwgIm9yZy5oayIsCiAgICAiY29tLnR3
IiwgImVkdS50dyIsICJnb3YudHciLCAib3JnLnR3IiwKICAgICJjb20uYXUiLCAiZWR1LmF1Iiwg
Imdvdi5hdSIsCiAgICAiY29tLnNnIiwgImVkdS5zZyIsCiAgICAiY28ua3IiLCAiYWMua3IiLAp9
KQpET01BSU5fTEFCRUxfUkUgPSByZS5jb21waWxlKHIiXlthLXowLTldKD86W2EtejAtOS1dezAs
NjF9W2EtejAtOV0pPyQiKQpTVEFDS19XSU5ET1dfU0VDT05EUyA9IDYwLjAKREFJTFlfVVNBR0Vf
UkVURU5USU9OX0RBWVMgPSAzNQojIHVzZXIgaWQgLT4gY29tYmluZWQgdXBsb2FkK2Rvd25sb2Fk
IGJ5dGVzIGF0IHRoZSBwcmV2aW91cyBhZG1pbiBwb2xsCl9zcGVlZF9zYW1wbGU6IHR1cGxlW2Zs
b2F0LCBkaWN0W2ludCwgaW50XV0gfCBOb25lID0gTm9uZQojIChpZGxlX3RpY2tzLCB0b3RhbF90
aWNrcykgZnJvbSAvcHJvYy9zdGF0Cl9jcHVfc2FtcGxlOiB0dXBsZVtpbnQsIGludF0gfCBOb25l
ID0gTm9uZQojIFBlci1mYW1pbHkgYnl0ZSB0b3RhbHMgY2FwdHVyZWQgZHVyaW5nIHRoZSBsYXRl
c3QgcmVhZF9jb3VudGVycygpIGNhbGwKX2xhc3RfZmFtaWx5X2NvdW50ZXJzOiBkaWN0W2ludCwg
ZGljdFtzdHIsIGludF1dID0ge30KIyA2MC1zZWNvbmQgc2xpZGluZyB3aW5kb3cgc3RhdGUgZm9y
IHJlYWwtdGltZSBhY2Nlc3Nfc3RhY2sgdHJhY2tpbmcKX3N0YWNrX3ByZXZfY291bnRlcnM6IGRp
Y3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQpfc3RhY2tfd2luZG93OiBkaWN0W2ludCwgbGlz
dFt0dXBsZVtmbG9hdCwgaW50LCBpbnRdXV0gPSB7fQpfbGFzdF9hY2Nlc3Nfc3RhY2s6IGRpY3Rb
aW50LCBzdHJdID0ge30KCgpjbGFzcyBNYW5hZ2VyRXJyb3IoUnVudGltZUVycm9yKToKICAgIHBh
c3MKCgpjbGFzcyBXZWJSZXF1ZXN0RXJyb3IoTWFuYWdlckVycm9yKToKICAgIGRlZiBfX2luaXRf
XyhzZWxmLCBzdGF0dXM6IGludCwgbWVzc2FnZTogc3RyKToKICAgICAgICBzdXBlcigpLl9faW5p
dF9fKG1lc3NhZ2UpCiAgICAgICAgc2VsZi5zdGF0dXMgPSBzdGF0dXMKCgpkZWYgbm93X2lzbygp
IC0+IHN0cjoKICAgIHJldHVybiBkdC5kYXRldGltZS5ub3coZHQudGltZXpvbmUudXRjKS5yZXBs
YWNlKG1pY3Jvc2Vjb25kPTApLmlzb2Zvcm1hdCgpCgoKZGVmIHJ1bihjbWQ6IGxpc3Rbc3RyXSwg
KiwgY2hlY2s6IGJvb2wgPSBUcnVlLCBjYXB0dXJlOiBib29sID0gRmFsc2UpIC0+IHN1YnByb2Nl
c3MuQ29tcGxldGVkUHJvY2Vzc1tzdHJdOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4g
c3VicHJvY2Vzcy5Db21wbGV0ZWRQcm9jZXNzKGNtZCwgMCwgIiIsICIiKQogICAgcmV0dXJuIHN1
YnByb2Nlc3MucnVuKAogICAgICAgIGNtZCwKICAgICAgICBjaGVjaz1jaGVjaywKICAgICAgICB0
ZXh0PVRydWUsCiAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSBpZiBjYXB0dXJlIGVsc2Ug
c3VicHJvY2Vzcy5ERVZOVUxMLAogICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUgaWYgY2Fw
dHVyZSBlbHNlIHN1YnByb2Nlc3MuREVWTlVMTCwKICAgICkKCgpkZWYgY29tbWFuZF9leGlzdHMo
bmFtZTogc3RyKSAtPiBib29sOgogICAgcmV0dXJuIHNodXRpbC53aGljaChuYW1lKSBpcyBub3Qg
Tm9uZQoKCmRlZiBjb25uZWN0KCkgLT4gc3FsaXRlMy5Db25uZWN0aW9uOgogICAgV09SS19ESVIu
bWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoV09SS19ESVIs
IDBvNzU1KQogICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChEQl9QQVRILCB0aW1lb3V0PTMwKQog
ICAgY29ubi5yb3dfZmFjdG9yeSA9IHNxbGl0ZTMuUm93CiAgICBjb25uLmV4ZWN1dGUoIlBSQUdN
QSBqb3VybmFsX21vZGU9V0FMIikKICAgIGNvbm4uZXhlY3V0ZSgiUFJBR01BIGZvcmVpZ25fa2V5
cz1PTiIpCiAgICBjb25uLmV4ZWN1dGVzY3JpcHQoCiAgICAgICAgIiIiCiAgICAgICAgQ1JFQVRF
IFRBQkxFIElGIE5PVCBFWElTVFMgdXNlcnMgKAogICAgICAgICAgICBpZCBJTlRFR0VSIFBSSU1B
UlkgS0VZIEFVVE9JTkNSRU1FTlQsCiAgICAgICAgICAgIHVzZXJuYW1lIFRFWFQgTk9UIE5VTEwg
VU5JUVVFLAogICAgICAgICAgICBpc19hZG1pbiBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBD
SEVDSyAoaXNfYWRtaW4gSU4gKDAsIDEpKSwKICAgICAgICAgICAgdG9rZW4gVEVYVCBOT1QgTlVM
TCBVTklRVUUsCiAgICAgICAgICAgIHBhc3N3b3JkIFRFWFQgTk9UIE5VTEwsCiAgICAgICAgICAg
IHBvcnQgSU5URUdFUiBOT1QgTlVMTCBVTklRVUUsCiAgICAgICAgICAgIHF1b3RhX2J5dGVzIElO
VEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLIChxdW90YV9ieXRlcyA+PSAwKSwKICAgICAg
ICAgICAgdXBsb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh1cGxv
YWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIGRvd25sb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5V
TEwgREVGQVVMVCAwIENIRUNLIChkb3dubG9hZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgbGFz
dF91cGxvYWRfY291bnRlciBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCwKICAgICAgICAgICAg
bGFzdF9kb3dubG9hZF9jb3VudGVyIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwLAogICAgICAg
ICAgICBlbmFibGVkIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAxIENIRUNLIChlbmFibGVkIElO
ICgwLCAxKSksCiAgICAgICAgICAgIGRpc2FibGVkX3JlYXNvbiBURVhUIE5PVCBOVUxMIERFRkFV
TFQgJycsCiAgICAgICAgICAgIG5vdGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICcnLAogICAgICAg
ICAgICBleHBpcmVzX2F0IFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJywKICAgICAgICAgICAgc3Vi
X21vZGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdjYW1wdXMnIENIRUNLIChzdWJfbW9kZSBJTiAo
J2NhbXB1cycsICdub3JtYWwnKSksCiAgICAgICAgICAgIGRpcmVjdF9ydWxlX2dyb3VwcyBURVhU
IE5PVCBOVUxMIERFRkFVTFQgJ1siY25fcGFwZXJzIiwiZW5fcGFwZXJzIiwiY2FtcHVzX2NvbW1v
biIsImN1c3RvbSJdJywKICAgICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBOVUxMLAogICAg
ICAgICAgICB1cGRhdGVkX2F0IFRFWFQgTk9UIE5VTEwKICAgICAgICApOwogICAgICAgIENSRUFU
RSBUQUJMRSBJRiBOT1QgRVhJU1RTIG1ldGEgKAogICAgICAgICAgICBrZXkgVEVYVCBQUklNQVJZ
IEtFWSwKICAgICAgICAgICAgdmFsdWUgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAgICAgICAg
Q1JFQVRFIFRBQkxFIElGIE5PVCBFWElTVFMgZGFpbHlfdXNhZ2UgKAogICAgICAgICAgICBkYXkg
VEVYVCBOT1QgTlVMTCwKICAgICAgICAgICAgdXNlcl9pZCBJTlRFR0VSIE5PVCBOVUxMLAogICAg
ICAgICAgICB1cGxvYWRfYnl0ZXMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKHVw
bG9hZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgZG93bmxvYWRfYnl0ZXMgSU5URUdFUiBOT1Qg
TlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25sb2FkX2J5dGVzID49IDApLAogICAgICAgICAgICBQ
UklNQVJZIEtFWSAoZGF5LCB1c2VyX2lkKQogICAgICAgICk7CiAgICAgICAgQ1JFQVRFIFRBQkxF
IElGIE5PVCBFWElTVFMgYWRtaW5fbG9naW5fdG9rZW5zICgKICAgICAgICAgICAgdG9rZW4gVEVY
VCBQUklNQVJZIEtFWSwKICAgICAgICAgICAgZXhwaXJlc19hdCBJTlRFR0VSIE5PVCBOVUxMLAog
ICAgICAgICAgICBjcmVhdGVkX2F0IFRFWFQgTk9UIE5VTEwKICAgICAgICApOwogICAgICAgIENS
RUFURSBUQUJMRSBJRiBOT1QgRVhJU1RTIGFkbWluX3Nlc3Npb25zICgKICAgICAgICAgICAgc2Vz
c2lvbl9pZCBURVhUIFBSSU1BUlkgS0VZLAogICAgICAgICAgICBleHBpcmVzX2F0IElOVEVHRVIg
Tk9UIE5VTEwsCiAgICAgICAgICAgIGNyZWF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7
CiAgICAgICAgIiIiCiAgICApCiAgICBjb2x1bW5zID0ge3Jvd1sxXSBmb3Igcm93IGluIGNvbm4u
ZXhlY3V0ZSgiUFJBR01BIHRhYmxlX2luZm8odXNlcnMpIil9CiAgICBpZiAidHVpY19wb3J0IiBu
b3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBU
QUJMRSB1c2VycyBBREQgQ09MVU1OIHR1aWNfcG9ydCBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQg
MCBDSEVDSyAodHVpY19wb3J0ID49IDApIgogICAgICAgICkKICAgIGlmICJkaXNhYmxlZF9yZWFz
b24iIG5vdCBpbiBjb2x1bW5zOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFM
VEVSIFRBQkxFIHVzZXJzIEFERCBDT0xVTU4gZGlzYWJsZWRfcmVhc29uIFRFWFQgTk9UIE5VTEwg
REVGQVVMVCAnJyIKICAgICAgICApCiAgICBpZiAibm90ZSIgbm90IGluIGNvbHVtbnM6CiAgICAg
ICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVN
TiBub3RlIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJyIKICAgICAgICApCiAgICBpZiAiZXhwaXJl
c19hdCIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAi
QUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBleHBpcmVzX2F0IFRFWFQgTk9UIE5VTEwgREVG
QVVMVCAnJyIKICAgICAgICApCiAgICBpZiAic3ViX21vZGUiIG5vdCBpbiBjb2x1bW5zOgogICAg
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFERCBDT0xV
TU4gc3ViX21vZGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdjYW1wdXMnICIKICAgICAgICAgICAg
IkNIRUNLIChzdWJfbW9kZSBJTiAoJ2NhbXB1cycsICdub3JtYWwnKSkiCiAgICAgICAgKQogICAg
aWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBkaXJlY3RfcnVs
ZV9ncm91cHMgVEVYVCBOT1QgTlVMTCAiCiAgICAgICAgICAgIGYiREVGQVVMVCAne0RFRkFVTFRf
VVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTn0nIgogICAgICAgICkKICAgICAgICBpZiAiZGly
ZWN0X3J1bGVzX2VuYWJsZWQiIGluIGNvbHVtbnM6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgK
ICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0nW10n
IFdIRVJFIGRpcmVjdF9ydWxlc19lbmFibGVkPTAiCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiQ1JFQVRFIFVOSVFVRSBJTkRFWCBJRiBOT1QgRVhJU1RTIGlkeF91c2Vy
c190dWljX3BvcnQgIgogICAgICAgICJPTiB1c2Vycyh0dWljX3BvcnQpIFdIRVJFIHR1aWNfcG9y
dCA+IDAiCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUg
SU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoU0VSVkVSX1FVT1RB
X01FVEFfS0VZLCBzdHIoREVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQSkpLAogICAgKQogICAg
Y29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFs
dWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBz
dHIoREVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWSkpLAogICAgKQogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/
KSIsCiAgICAgICAgKEFVVE9fRElTQUJMRV9NRVRBX0tFWSwgIjAiKSwKICAgICkKICAgIGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBW
QUxVRVMgKD8sPykiLAogICAgICAgICgKICAgICAgICAgICAgRElSRUNUX1JVTEVTX01FVEFfS0VZ
LAogICAgICAgICAgICBqc29uLmR1bXBzKERFRkFVTFRfR0xPQkFMX0RJUkVDVF9SVUxFUywgZW5z
dXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLAogICAgICAgICksCiAgICAp
CiAgICBjeWNsZV9pZCA9IGN1cnJlbnRfYmlsbGluZ19jeWNsZShjb25uKQogICAgZXhpc3Rpbmdf
Y3ljbGUgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hF
UkUga2V5PT8iLCAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAg
IGlmIGV4aXN0aW5nX2N5Y2xlIGlzIE5vbmU6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAg
ICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAg
ICAgIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCBjeWNsZV9pZCksCiAgICAgICAgKQogICAgZWxp
ZiBMRUdBQ1lfTU9OVEhfUkUuZnVsbG1hdGNoKGV4aXN0aW5nX2N5Y2xlWyJ2YWx1ZSJdKToKICAg
ICAgICAjIFNtb290aCBtaWdyYXRpb24gZnJvbSBsZWdhY3kgWVlZWS1NTSB0byBZWVlZLU1NLURE
IHdpdGhvdXQgemVyb2luZyB1c2FnZS4KICAgICAgICBpZiBleGlzdGluZ19jeWNsZVsidmFsdWUi
XSBpbiB7bm93X2NuKCkuc3RyZnRpbWUoIiVZLSVtIiksIGN5Y2xlX2lkWzo3XX06CiAgICAgICAg
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgbWV0YSBTRVQgdmFsdWU9
PyBXSEVSRSBrZXk9PyIsCiAgICAgICAgICAgICAgICAoY3ljbGVfaWQsIFRSQUZGSUNfTU9OVEhf
TUVUQV9LRVkpLAogICAgICAgICAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICB0cnk6CiAgICAg
ICAgb3MuY2htb2QoREJfUEFUSCwgMG82MDApCiAgICBleGNlcHQgRmlsZU5vdEZvdW5kRXJyb3I6
CiAgICAgICAgcGFzcwogICAgcmV0dXJuIGNvbm4KCgpkZWYgY29ubmVjdF9yZWFkb25seSgpIC0+
IHNxbGl0ZTMuQ29ubmVjdGlvbjoKICAgICIiIk9wZW4gU1FMaXRlIGluIHJlYWQtb25seSBtb2Rl
IChXQUwtc2FmZSwgbmV2ZXIgYWNxdWlyZXMgYSB3cml0ZSBsb2NrKS4iIiIKICAgIGlmIG5vdCBE
Ql9QQVRILmV4aXN0cygpOgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLmlbDm
ja7lupPlsJrmnKrliJ3lp4vljJbjgIIiKQogICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChmIntE
Ql9QQVRILnJlc29sdmUoKS5hc191cmkoKX0/bW9kZT1ybyIsIHVyaT1UcnVlLCB0aW1lb3V0PTEw
KQogICAgY29ubi5yb3dfZmFjdG9yeSA9IHNxbGl0ZTMuUm93CiAgICByZXR1cm4gY29ubgoKCkBj
b250ZXh0bGliLmNvbnRleHRtYW5hZ2VyCmRlZiBwcm9jZXNzX2xvY2soKToKICAgIFdPUktfRElS
Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIGxvY2tfcGF0aCA9IFdPUktf
RElSIC8gInNiLXVzZXIubG9jayIKICAgIHdpdGggbG9ja19wYXRoLm9wZW4oImErIiwgZW5jb2Rp
bmc9InV0Zi04IikgYXMgbG9ja19maWxlOgogICAgICAgIG9zLmNobW9kKGxvY2tfcGF0aCwgMG82
MDApCiAgICAgICAgaWYgZmNudGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGZjbnRsLmZsb2Nr
KGxvY2tfZmlsZS5maWxlbm8oKSwgZmNudGwuTE9DS19FWCkKICAgICAgICB5aWVsZAoKCmRlZiBw
YXJzZV9xdW90YV9nYih2YWx1ZTogc3RyKSAtPiBpbnQ6CiAgICB0cnk6CiAgICAgICAgYW1vdW50
ID0gZGVjaW1hbC5EZWNpbWFsKHZhbHVlKQogICAgZXhjZXB0IGRlY2ltYWwuSW52YWxpZE9wZXJh
dGlvbiBhcyBleGM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqblv4Xp
obvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0LvvJswIOihqOekuuS4jemZkOmHj+OAgiIpIGZyb20g
ZXhjCiAgICBpZiBub3QgYW1vdW50LmlzX2Zpbml0ZSgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi5rWB6YeP6aKd5bqm5b+F6aG75piv5pyJ6ZmQ5pWw5a2X77yM5Y2V5L2N5Li6IEdC77yb
MCDooajnpLrkuI3pmZDph4/jgIIiKQogICAgaWYgYW1vdW50IDwgMDoKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoIua1gemHj+mineW6puS4jeiDveWwj+S6jiAw44CCIikKICAgIHF1b3RhX2J5
dGVzID0gaW50KGFtb3VudCAqIEdJQikKICAgIGlmIHF1b3RhX2J5dGVzID4gMiAqKiA2MyAtIDE6
CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqbov4flpKfjgIIiKQogICAg
cmV0dXJuIHF1b3RhX2J5dGVzCgoKZGVmIHBhcnNlX3NlcnZlcl9xdW90YV90Yih2YWx1ZTogc3Ry
KSAtPiBpbnQ6CiAgICB0cnk6CiAgICAgICAgYW1vdW50ID0gZGVjaW1hbC5EZWNpbWFsKHZhbHVl
KQogICAgZXhjZXB0IGRlY2ltYWwuSW52YWxpZE9wZXJhdGlvbiBhcyBleGM6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKCLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzljZXk
vY3kuLogVELjgIIiKSBmcm9tIGV4YwogICAgaWYgbm90IGFtb3VudC5pc19maW5pdGUoKSBvciBh
bW91bnQgPD0gMDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacjeWKoeWZqOaciOa1gemH
j+W/hemhu+aYr+Wkp+S6jiAwIOeahOaciemZkOaVsOWtl++8jOWNleS9jeS4uiBUQuOAgiIpCiAg
ICBxdW90YV9ieXRlcyA9IGludChhbW91bnQgKiBUSUIpCiAgICBpZiBxdW90YV9ieXRlcyA+IDIg
KiogNjMgLSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP
5LiK6ZmQ6L+H5aSn44CCIikKICAgIHJldHVybiBxdW90YV9ieXRlcwoKCmRlZiBmbXRfZ2IodmFs
dWU6IGludCkgLT4gc3RyOgogICAgcmV0dXJuIGYie3ZhbHVlIC8gR0lCOi4yZn0gR0IiCgoKZGVm
IGZtdF90cmFmZmljKHZhbHVlOiBpbnQpIC0+IHN0cjoKICAgIGlmIHZhbHVlID49IFRJQjoKICAg
ICAgICByZXR1cm4gZiJ7dmFsdWUgLyBUSUI6LjJmfSBUQiIKICAgIHJldHVybiBmbXRfZ2IodmFs
dWUpCgoKZGVmIG5vd19jbigpIC0+IGR0LmRhdGV0aW1lOgogICAgcmV0dXJuIGR0LmRhdGV0aW1l
Lm5vdyhUWl9DTikKCgpkZWYgdG9kYXlfY25fc3RyKCkgLT4gc3RyOgogICAgcmV0dXJuIG5vd19j
bigpLnN0cmZ0aW1lKCIlWS0lbS0lZCIpCgoKZGVmIHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KHZh
bHVlOiBvYmplY3QpIC0+IGludDoKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGJvb2wpOgogICAg
ICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5YiwIDMx
IOS5i+mXtOeahOaVtOaVsOOAgiIpCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAg
ICAgIGRheSA9IHZhbHVlCiAgICBlbGlmIGlzaW5zdGFuY2UodmFsdWUsIHN0cikgYW5kIHZhbHVl
LnN0cmlwKCkuaXNkaWdpdCgpOgogICAgICAgIGRheSA9IGludCh2YWx1ZS5zdHJpcCgpKQogICAg
ZWxzZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemHjee9ruaXpeW/hemhu+aY
ryAxIOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgaWYgbm90IDEgPD0gZGF5IDw9IDMx
OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg
5YiwIDMxIOS5i+mXtOeahOaVtOaVsOOAgiIpCiAgICByZXR1cm4gZGF5CgoKZGVmIHBhcnNlX25v
dGUodmFsdWU6IG9iamVjdCkgLT4gc3RyOgogICAgaWYgdmFsdWUgaXMgTm9uZToKICAgICAgICBy
ZXR1cm4gIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHZhbHVlLCBzdHIpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5aSH5rOo5b+F6aG75piv5a2X56ym5Liy44CCIikKICAgIGNsZWFuZWQg
PSB2YWx1ZS5zdHJpcCgpCiAgICBpZiBsZW4oY2xlYW5lZCkgPiBNQVhfTk9URV9MRU5HVEg6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5aSH5rOo6ZW/5bqm5LiN6IO96LaF6L+HIHtNQVhf
Tk9URV9MRU5HVEh9IOS4quWtl+espuOAgiIpCiAgICByZXR1cm4gY2xlYW5lZAoKCmRlZiBwYXJz
ZV9leHBpcmVzX2F0KHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIHZhbHVlIGlzIE5vbmU6
CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIsOacn+aXpeacn+agvOW8j+aXoOaViO+8jOW6lOS4
uiBZWVlZLU1NLUREIOaIlueVmeepuuOAgiIpCiAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQog
ICAgaWYgbm90IGNsZWFuZWQ6CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgREFURV9SRS5m
dWxsbWF0Y2goY2xlYW5lZCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6Xm
nJ/moLzlvI/ml6DmlYjvvIzlupTkuLogWVlZWS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAgdHJ5
OgogICAgICAgIGR0LmRhdGUuZnJvbWlzb2Zvcm1hdChjbGVhbmVkKQogICAgZXhjZXB0IFZhbHVl
RXJyb3IgYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel5pyf5LiN
5piv5pyJ5pWI55qE5YWs5Y6G5pel5pyf44CCIikgZnJvbSBleGMKICAgIHJldHVybiBjbGVhbmVk
CgoKZGVmIHBhcnNlX3N1Yl9tb2RlKHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIG5vdCBp
c2luc3RhbmNlKHZhbHVlLCBzdHIpIG9yIHZhbHVlIG5vdCBpbiBWQUxJRF9TVUJfTU9ERVM6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLorqLpmIXmqKHlvI/lj6rog73mmK8gY2FtcHVzIOaI
liBub3JtYWzjgIIiKQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIGlzX3VzZXJfZXhwaXJlZChyb3c6
IHNxbGl0ZTMuUm93LCB0b2RheTogc3RyIHwgTm9uZSA9IE5vbmUpIC0+IGJvb2w6CiAgICBpZiBy
b3dbImlzX2FkbWluIl06CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBleHBpcmVzX2F0ID0gcm93
WyJleHBpcmVzX2F0Il0KICAgIGlmIG5vdCBleHBpcmVzX2F0OgogICAgICAgIHJldHVybiBGYWxz
ZQogICAgcmVmID0gdG9kYXlfY25fc3RyKCkgaWYgdG9kYXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAg
ICByZXR1cm4gcmVmID4gZXhwaXJlc19hdAoKCmRlZiBleHBpcmVzX2F0X3VuaXhfdHMoZXhwaXJl
c19hdDogc3RyKSAtPiBpbnQgfCBOb25lOgogICAgaWYgbm90IGV4cGlyZXNfYXQ6CiAgICAgICAg
cmV0dXJuIE5vbmUKICAgIGRhdGVfb2JqID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KGV4cGlyZXNf
YXQpCiAgICBlbmRfb2ZfZGF5ID0gZHQuZGF0ZXRpbWUoCiAgICAgICAgZGF0ZV9vYmoueWVhciwg
ZGF0ZV9vYmoubW9udGgsIGRhdGVfb2JqLmRheSwgMjMsIDU5LCA1OSwgdHppbmZvPVRaX0NOCiAg
ICApCiAgICByZXR1cm4gaW50KGVuZF9vZl9kYXkudGltZXN0YW1wKCkpCgoKZGVmIGJpbGxpbmdf
Y3ljbGVfc3RhcnQocmVzZXRfZGF5OiBpbnQsIHRvZGF5OiBkdC5kYXRlIHwgTm9uZSA9IE5vbmUp
IC0+IHN0cjoKICAgIHJlZiA9IG5vd19jbigpLmRhdGUoKSBpZiB0b2RheSBpcyBOb25lIGVsc2Ug
dG9kYXkKICAgIGNsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxlbmRhci5tb250aHJhbmdlKHJl
Zi55ZWFyLCByZWYubW9udGgpWzFdKQogICAgaWYgcmVmLmRheSA+PSBjbGFtcGVkOgogICAgICAg
IHJldHVybiBkdC5kYXRlKHJlZi55ZWFyLCByZWYubW9udGgsIGNsYW1wZWQpLmlzb2Zvcm1hdCgp
CiAgICBpZiByZWYubW9udGggPT0gMToKICAgICAgICBwcmV2X3llYXIsIHByZXZfbW9udGggPSBy
ZWYueWVhciAtIDEsIDEyCiAgICBlbHNlOgogICAgICAgIHByZXZfeWVhciwgcHJldl9tb250aCA9
IHJlZi55ZWFyLCByZWYubW9udGggLSAxCiAgICBwcmV2X2NsYW1wZWQgPSBtaW4ocmVzZXRfZGF5
LCBjYWxlbmRhci5tb250aHJhbmdlKHByZXZfeWVhciwgcHJldl9tb250aClbMV0pCiAgICByZXR1
cm4gZHQuZGF0ZShwcmV2X3llYXIsIHByZXZfbW9udGgsIHByZXZfY2xhbXBlZCkuaXNvZm9ybWF0
KCkKCgpkZWYgY3VycmVudF90cmFmZmljX21vbnRoKHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5v
bmUpIC0+IHN0cjoKICAgIGRheSA9IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkgaWYgcmVzZXRf
ZGF5IGlzIE5vbmUgZWxzZSByZXNldF9kYXkKICAgIHJldHVybiBiaWxsaW5nX2N5Y2xlX3N0YXJ0
KGRheSkKCgpkZWYgYmlsbGluZ19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAt
PiBpbnQ6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9N
IG1ldGEgV0hFUkUga2V5PT8iLCAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksKQogICAgKS5m
ZXRjaG9uZSgpCiAgICB0cnk6CiAgICAgICAgdmFsdWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiBy
b3cgaXMgbm90IE5vbmUgZWxzZSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICBleGNlcHQg
KFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdf
UkVTRVRfREFZCiAgICBpZiBub3QgMSA8PSB2YWx1ZSA8PSAzMToKICAgICAgICB2YWx1ZSA9IERF
RkFVTFRfQklMTElOR19SRVNFVF9EQVkKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBjdXJyZW50X2Jp
bGxpbmdfY3ljbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzdHI6CiAgICBkYXkgPSBi
aWxsaW5nX3Jlc2V0X2RheShjb25uKQogICAgaWYgZGF5ID09IERFRkFVTFRfQklMTElOR19SRVNF
VF9EQVk6CiAgICAgICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aCgpCiAgICB0cnk6CiAg
ICAgICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aChkYXkpCiAgICBleGNlcHQgVHlwZUVy
cm9yOgogICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9udGgoKQoKCmRlZiBzZXRfYmls
bGluZ19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBkYXk6IGludCkgLT4gTm9u
ZToKICAgIHZhbGlkX2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRheSkKICAgIGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/
KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRl
ZC52YWx1ZSIsCiAgICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBzdHIodmFsaWRf
ZGF5KSksCiAgICApCiAgICAjIFByb3RlY3QgY3VycmVudCBtb250aCB1c2FnZSBmcm9tIGFjY2lk
ZW50YWwgcmVzZXQgd2hlbiBjaGFuZ2luZyBiaWxsaW5nIGRheS4KICAgIGNvbm4uZXhlY3V0ZSgK
ICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAg
ICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIs
CiAgICAgICAgKFRSQUZGSUNfTU9OVEhfTUVUQV9LRVksIGJpbGxpbmdfY3ljbGVfc3RhcnQodmFs
aWRfZGF5KSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIGF1dG9fZGlzYWJsZV9vdmVy
X3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9vbDoKICAgIHJvdyA9IGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChB
VVRPX0RJU0FCTEVfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlz
IG5vdCBOb25lIGFuZCByb3dbInZhbHVlIl0gPT0gIjEiCgoKZGVmIHNldF9hdXRvX2Rpc2FibGVf
b3Zlcl9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5v
bmU6CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVl
KSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQg
dmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChBVVRPX0RJU0FCTEVfTUVUQV9LRVksICIx
IiBpZiBlbmFibGVkIGVsc2UgIjAiKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgbm9y
bWFsaXplX2RpcmVjdF9kb21haW4ocmF3OiBvYmplY3QpIC0+IHN0cjoKICAgICIiIkV4dHJhY3Qg
YW5kIG5vcm1hbGl6ZSBhbiBlVExEKzEgcm9vdCBkb21haW4gZnJvbSBhIFVSTCwgcnVsZSBsaW5l
LCBvciBob3N0LiIiIgogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3LCBzdHIpOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi5Z+f5ZCN5b+F6aG75piv5a2X56ym5Liy44CCIikKICAgIHRleHQg
PSByYXcuc3RyaXAoKQogICAgaWYgbm90IHRleHQ6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCLln5/lkI3kuI3og73kuLrnqbrjgIIiKQogICAgaWYgdGV4dC5zdGFydHN3aXRoKCItICIpOgog
ICAgICAgIHRleHQgPSB0ZXh0WzI6XS5zdHJpcCgpCiAgICB1cHBlciA9IHRleHQudXBwZXIoKQog
ICAgaWYgdXBwZXIuc3RhcnRzd2l0aCgiRE9NQUlOLVNVRkZJWCwiKSBvciB1cHBlci5zdGFydHN3
aXRoKCJET01BSU4sIik6CiAgICAgICAgcGFydHMgPSB0ZXh0LnNwbGl0KCIsIiwgMikKICAgICAg
ICB0ZXh0ID0gcGFydHNbMV0uc3RyaXAoKS5zdHJpcCgiXCInIikgaWYgbGVuKHBhcnRzKSA+PSAy
IGVsc2UgIiIKICAgIGlmIG5vdCB0ZXh0OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaX
oOaViOeahOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGlmICI6Ly8iIGluIHRleHQ6CiAg
ICAgICAgcGFyc2VkID0gdXJsbGliLnBhcnNlLnVybHNwbGl0KHRleHQpCiAgICBlbHNlOgogICAg
ICAgIHBhcnNlZCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdCgiaHR0cDovLyIgKyB0ZXh0KQogICAg
aG9zdCA9IChwYXJzZWQuaG9zdG5hbWUgb3IgIiIpLnN0cmlwKCkubG93ZXIoKS5yc3RyaXAoIi4i
KQogICAgaWYgbm90IGhvc3Qgb3IgbGVuKGhvc3QpID4gMjUzIG9yICIuIiBub3QgaW4gaG9zdCBv
ciAiOiIgaW4gaG9zdDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTln5/l
kI3miJbnvZHlnYDvvJp7cmF3fSIpCiAgICBsYWJlbHMgPSBob3N0LnNwbGl0KCIuIikKICAgIGlm
IGFueShub3QgRE9NQUlOX0xBQkVMX1JFLmZ1bGxtYXRjaChsYWJlbCkgZm9yIGxhYmVsIGluIGxh
YmVscyk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE5Z+f5ZCN5oiW572R
5Z2A77yae3Jhd30iKQogICAgaWYgbGFiZWxzWy0xXS5pc2RpZ2l0KCk6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKGYi5LuF5pSv5oyB5Z+f5ZCN77yM5LiN5pSv5oyBIElQIOWcsOWdgO+8mnty
YXd9IikKICAgIGlmIGhvc3QgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAgICAg
cmV0dXJuIGhvc3QKICAgIGlmIGxlbihsYWJlbHMpID49IDMgYW5kICIuIi5qb2luKGxhYmVsc1st
MjpdKSBpbiBNVUxUSV9QQVJUX1BVQkxJQ19TVUZGSVhFUzoKICAgICAgICByZXR1cm4gIi4iLmpv
aW4obGFiZWxzWy0zOl0pCiAgICByZXR1cm4gIi4iLmpvaW4obGFiZWxzWy0yOl0pCgoKZGVmIHBh
cnNlX3VzZXJfZGlyZWN0X3J1bGVfZ3JvdXBzKHJhdzogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAg
ICBpZiBpc2luc3RhbmNlKHJhdywgbGlzdCk6CiAgICAgICAgaXRlbXMgPSByYXcKICAgIGVsaWYg
aXNpbnN0YW5jZShyYXcsIHN0cik6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBwYXJzZWQgPSBq
c29uLmxvYWRzKHJhdykKICAgICAgICBleGNlcHQganNvbi5KU09ORGVjb2RlRXJyb3I6CiAgICAg
ICAgICAgIHJldHVybiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUykKICAgICAgICBpZiBub3Qg
aXNpbnN0YW5jZShwYXJzZWQsIGxpc3QpOgogICAgICAgICAgICByZXR1cm4gbGlzdChESVJFQ1Rf
UlVMRV9HUk9VUF9JRFMpCiAgICAgICAgaXRlbXMgPSBwYXJzZWQKICAgIGVsc2U6CiAgICAgICAg
cmV0dXJuIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAgYWxsb3dlZCA9IHtpdGVtIGZv
ciBpdGVtIGluIGl0ZW1zIGlmIGlzaW5zdGFuY2UoaXRlbSwgc3RyKSBhbmQgaXRlbSBpbiBESVJF
Q1RfUlVMRV9HUk9VUF9JRFN9CiAgICByZXR1cm4gW2dpZCBmb3IgZ2lkIGluIERJUkVDVF9SVUxF
X0dST1VQX0lEUyBpZiBnaWQgaW4gYWxsb3dlZF0KCgpkZWYgdmFsaWRhdGVfZGlyZWN0X3J1bGVf
Z3JvdXBzX2lucHV0KGdyb3Vwczogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAgICBpZiBub3QgaXNp
bnN0YW5jZShncm91cHMsIGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiZ3JvdXBz
IOW/hemhu+aYr+WIhue7hCBJRCDmlbDnu4TjgIIiKQogICAgc2Vlbjogc2V0W3N0cl0gPSBzZXQo
KQogICAgZm9yIGl0ZW0gaW4gZ3JvdXBzOgogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGl0ZW0s
IHN0cikgb3IgaXRlbSBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAgICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTnm7Tov57op4TliJnliIbnu4TvvJp7aXRlbX0i
KQogICAgICAgIHNlZW4uYWRkKGl0ZW0pCiAgICByZXR1cm4gW2dpZCBmb3IgZ2lkIGluIERJUkVD
VF9SVUxFX0dST1VQX0lEUyBpZiBnaWQgaW4gc2Vlbl0KCgpkZWYgbG9hZF9kaXJlY3RfcnVsZXNf
Y29uZmlnKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAg
ICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hF
UkUga2V5PT8iLCAoRElSRUNUX1JVTEVTX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAg
cmF3OiBkaWN0W3N0ciwgb2JqZWN0XSA9IHt9CiAgICBpZiByb3cgaXMgbm90IE5vbmU6CiAgICAg
ICAgdHJ5OgogICAgICAgICAgICBwYXJzZWQgPSBqc29uLmxvYWRzKHJvd1sidmFsdWUiXSkKICAg
ICAgICAgICAgaWYgaXNpbnN0YW5jZShwYXJzZWQsIGRpY3QpOgogICAgICAgICAgICAgICAgcmF3
ID0gcGFyc2VkCiAgICAgICAgZXhjZXB0IGpzb24uSlNPTkRlY29kZUVycm9yOgogICAgICAgICAg
ICByYXcgPSB7fQogICAgcmF3X2VuYWJsZWQgPSByYXcuZ2V0KCJlbmFibGVkX2dyb3VwcyIsIERF
RkFVTFRfR0xPQkFMX0RJUkVDVF9SVUxFU1siZW5hYmxlZF9ncm91cHMiXSkKICAgIGlmIGlzaW5z
dGFuY2UocmF3X2VuYWJsZWQsIGxpc3QpOgogICAgICAgIGVuYWJsZWRfc2V0ID0ge2cgZm9yIGcg
aW4gcmF3X2VuYWJsZWQgaWYgaXNpbnN0YW5jZShnLCBzdHIpIGFuZCBnIGluIERJUkVDVF9SVUxF
X0dST1VQX0lEU30KICAgICAgICBlbmFibGVkX2dyb3VwcyA9IFtnaWQgZm9yIGdpZCBpbiBESVJF
Q1RfUlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGluIGVuYWJsZWRfc2V0XQogICAgZWxzZToKICAgICAg
ICBlbmFibGVkX2dyb3VwcyA9IFsiY3VzdG9tIl0KICAgIHJhd19kaXNhYmxlZCA9IHJhdy5nZXQo
ImRpc2FibGVkX2RvbWFpbnMiLCBbXSkKICAgIGRpc2FibGVkX2RvbWFpbnM6IGxpc3Rbc3RyXSA9
IFtdCiAgICBpZiBpc2luc3RhbmNlKHJhd19kaXNhYmxlZCwgbGlzdCk6CiAgICAgICAgc2Vlbl9k
aXNhYmxlZDogc2V0W3N0cl0gPSBzZXQoKQogICAgICAgIGZvciBpdGVtIGluIHJhd19kaXNhYmxl
ZDoKICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShpdGVtLCBzdHIpOgogICAgICAgICAgICAgICAg
dHJ5OgogICAgICAgICAgICAgICAgICAgIGRvbSA9IG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGl0
ZW0pCiAgICAgICAgICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICBpZiBkb20gbm90IGluIHNlZW5fZGlzYWJsZWQ6
CiAgICAgICAgICAgICAgICAgICAgc2Vlbl9kaXNhYmxlZC5hZGQoZG9tKQogICAgICAgICAgICAg
ICAgICAgIGRpc2FibGVkX2RvbWFpbnMuYXBwZW5kKGRvbSkKICAgICAgICBkaXNhYmxlZF9kb21h
aW5zLnNvcnQoKQogICAgcmF3X2N1c3RvbSA9IHJhdy5nZXQoImN1c3RvbV9lbnRyaWVzIiwgW10p
CiAgICBjdXN0b21fZW50cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgaWYg
aXNpbnN0YW5jZShyYXdfY3VzdG9tLCBsaXN0KToKICAgICAgICBzZWVuX3BhaXJzOiBzZXRbdHVw
bGVbc3RyLCBzdHJdXSA9IHNldCgpCiAgICAgICAgZm9yIGVudHJ5IGluIHJhd19jdXN0b206CiAg
ICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVudHJ5LCBkaWN0KToKICAgICAgICAgICAgICAg
IGNvbnRpbnVlCiAgICAgICAgICAgIGdyb3VwID0gZW50cnkuZ2V0KCJncm91cCIpCiAgICAgICAg
ICAgIGlmIG5vdCBpc2luc3RhbmNlKGdyb3VwLCBzdHIpIG9yIGdyb3VwIG5vdCBpbiBESVJFQ1Rf
UlVMRV9HUk9VUF9JRFM6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICB0cnk6
CiAgICAgICAgICAgICAgICBkb21haW4gPSBub3JtYWxpemVfZGlyZWN0X2RvbWFpbihlbnRyeS5n
ZXQoImRvbWFpbiIpKQogICAgICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAg
ICAgICAgY29udGludWUKICAgICAgICAgICAgcGFpciA9IChncm91cCwgZG9tYWluKQogICAgICAg
ICAgICBpZiBwYWlyIGluIHNlZW5fcGFpcnM6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAg
ICAgICAgICBzZWVuX3BhaXJzLmFkZChwYWlyKQogICAgICAgICAgICBsYWJlbCA9IGVudHJ5Lmdl
dCgibGFiZWwiLCAiIikKICAgICAgICAgICAgbGFiZWxfc3RyID0gbGFiZWwuc3RyaXAoKVs6TUFY
X05PVEVfTEVOR1RIXSBpZiBpc2luc3RhbmNlKGxhYmVsLCBzdHIpIGVsc2UgIiIKICAgICAgICAg
ICAgZW5hYmxlZF92YWwgPSBlbnRyeS5nZXQoImVuYWJsZWQiLCBUcnVlKQogICAgICAgICAgICBj
dXN0b21fZW50cmllcy5hcHBlbmQoewogICAgICAgICAgICAgICAgImdyb3VwIjogZ3JvdXAsCiAg
ICAgICAgICAgICAgICAiZG9tYWluIjogZG9tYWluLAogICAgICAgICAgICAgICAgImxhYmVsIjog
bGFiZWxfc3RyLAogICAgICAgICAgICAgICAgImVuYWJsZWQiOiBib29sKGVuYWJsZWRfdmFsKSwK
ICAgICAgICAgICAgfSkKICAgIHJldHVybiB7CiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogZW5h
YmxlZF9ncm91cHMsCiAgICAgICAgImRpc2FibGVkX2RvbWFpbnMiOiBkaXNhYmxlZF9kb21haW5z
LAogICAgICAgICJjdXN0b21fZW50cmllcyI6IGN1c3RvbV9lbnRyaWVzLAogICAgfQoKCmRlZiBk
aXJlY3RfcnVsZXNfYXBpX3BheWxvYWQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBkaWN0
W3N0ciwgb2JqZWN0XToKICAgIGNmZyA9IGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uKQog
ICAgcmV0dXJuIHsKICAgICAgICAicHJlc2V0cyI6IGNvcHkuZGVlcGNvcHkoRElSRUNUX1JVTEVf
UFJFU0VUUyksCiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogY2ZnWyJlbmFibGVkX2dyb3VwcyJd
LAogICAgICAgICJkaXNhYmxlZF9kb21haW5zIjogY2ZnWyJkaXNhYmxlZF9kb21haW5zIl0sCiAg
ICAgICAgImN1c3RvbV9lbnRyaWVzIjogY2ZnWyJjdXN0b21fZW50cmllcyJdLAogICAgICAgICJh
bGxfZ3JvdXBzIjogbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9JRFMpLAogICAgfQoKCmRlZiBzYXZl
X2RpcmVjdF9ydWxlc19jb25maWcoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGRhdGE6
IGRpY3Rbc3RyLCBvYmplY3RdCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBlbmFibGVkX2dy
b3VwcyA9IHZhbGlkYXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChkYXRhLmdldCgiZW5hYmxl
ZF9ncm91cHMiLCBbXSkpCiAgICByYXdfZGlzYWJsZWQgPSBkYXRhLmdldCgiZGlzYWJsZWRfZG9t
YWlucyIsIFtdKQogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2Rpc2FibGVkLCBsaXN0KToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImRpc2FibGVkX2RvbWFpbnMg5b+F6aG75piv5Z+f5ZCN
5pWw57uE44CCIikKICAgIGRpc2FibGVkX3NldDogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIGl0
ZW0gaW4gcmF3X2Rpc2FibGVkOgogICAgICAgIGRpc2FibGVkX3NldC5hZGQobm9ybWFsaXplX2Rp
cmVjdF9kb21haW4oaXRlbSkpCiAgICBkaXNhYmxlZF9kb21haW5zID0gc29ydGVkKGRpc2FibGVk
X3NldCkKCiAgICByYXdfY3VzdG9tID0gZGF0YS5nZXQoImN1c3RvbV9lbnRyaWVzIiwgW10pCiAg
ICBpZiBub3QgaXNpbnN0YW5jZShyYXdfY3VzdG9tLCBsaXN0KToKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoImN1c3RvbV9lbnRyaWVzIOW/hemhu+aYr+adoeebruaVsOe7hOOAgiIpCiAgICBj
dXN0b21fZW50cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgc2Vlbl9wYWly
czogc2V0W3R1cGxlW3N0ciwgc3RyXV0gPSBzZXQoKQogICAgZm9yIGVudHJ5IGluIHJhd19jdXN0
b206CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZW50cnksIGRpY3QpOgogICAgICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoImN1c3RvbV9lbnRyaWVzIOS4reeahOavj+S4gOmhueW/hemhu+aY
r+WvueixoeOAgiIpCiAgICAgICAgZ3JvdXAgPSBlbnRyeS5nZXQoImdyb3VwIikKICAgICAgICBp
ZiBub3QgaXNpbnN0YW5jZShncm91cCwgc3RyKSBvciBncm91cCBub3QgaW4gRElSRUNUX1JVTEVf
R1JPVVBfSURTOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTnm7To
v57op4TliJnliIbnu4TvvJp7Z3JvdXB9IikKICAgICAgICBkb21haW4gPSBub3JtYWxpemVfZGly
ZWN0X2RvbWFpbihlbnRyeS5nZXQoImRvbWFpbiIpKQogICAgICAgIGxhYmVsID0gcGFyc2Vfbm90
ZShlbnRyeS5nZXQoImxhYmVsIiwgIiIpKQogICAgICAgIGVuYWJsZWRfdmFsID0gZW50cnkuZ2V0
KCJlbmFibGVkIiwgVHJ1ZSkKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShlbmFibGVkX3ZhbCwg
Ym9vbCk6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiY3VzdG9tX2VudHJpZXNbXS5l
bmFibGVkIOW/hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgcGFpciA9IChncm91cCwgZG9t
YWluKQogICAgICAgIGlmIHBhaXIgaW4gc2Vlbl9wYWlyczoKICAgICAgICAgICAgY29udGludWUK
ICAgICAgICBzZWVuX3BhaXJzLmFkZChwYWlyKQogICAgICAgIGN1c3RvbV9lbnRyaWVzLmFwcGVu
ZCh7CiAgICAgICAgICAgICJncm91cCI6IGdyb3VwLAogICAgICAgICAgICAiZG9tYWluIjogZG9t
YWluLAogICAgICAgICAgICAibGFiZWwiOiBsYWJlbCwKICAgICAgICAgICAgImVuYWJsZWQiOiBl
bmFibGVkX3ZhbCwKICAgICAgICB9KQogICAgbm9ybWFsaXplZCA9IHsKICAgICAgICAiZW5hYmxl
ZF9ncm91cHMiOiBlbmFibGVkX2dyb3VwcywKICAgICAgICAiZGlzYWJsZWRfZG9tYWlucyI6IGRp
c2FibGVkX2RvbWFpbnMsCiAgICAgICAgImN1c3RvbV9lbnRyaWVzIjogY3VzdG9tX2VudHJpZXMs
CiAgICB9CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZh
bHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBT
RVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgICgKICAgICAgICAgICAgRElSRUNUX1JV
TEVTX01FVEFfS0VZLAogICAgICAgICAgICBqc29uLmR1bXBzKG5vcm1hbGl6ZWQsIGVuc3VyZV9h
c2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwKICAgICAgICApLAogICAgKQogICAg
Y29ubi5jb21taXQoKQogICAgcmV0dXJuIGRpcmVjdF9ydWxlc19hcGlfcGF5bG9hZChjb25uKQoK
CmRlZiB1c2VyX2VmZmVjdGl2ZV9kaXJlY3RfZG9tYWlucygKICAgIGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbiwKICAgIHJvdzogc3FsaXRlMy5Sb3csCiAgICBjZmc6IGRpY3Rbc3RyLCBvYmplY3Rd
IHwgTm9uZSA9IE5vbmUsCikgLT4gbGlzdFtzdHJdOgogICAgY29uZmlnID0gbG9hZF9kaXJlY3Rf
cnVsZXNfY29uZmlnKGNvbm4pIGlmIGNmZyBpcyBOb25lIGVsc2UgY2ZnCiAgICBnbG9iYWxfZW5h
YmxlZCA9IHNldChjb25maWdbImVuYWJsZWRfZ3JvdXBzIl0pCiAgICB1c2VyX2dyb3Vwc19yYXcg
PSAoCiAgICAgICAgcm93WyJkaXJlY3RfcnVsZV9ncm91cHMiXQogICAgICAgIGlmICJkaXJlY3Rf
cnVsZV9ncm91cHMiIGluIHJvdy5rZXlzKCkKICAgICAgICBlbHNlIERFRkFVTFRfVVNFUl9ESVJF
Q1RfUlVMRV9HUk9VUFNfSlNPTgogICAgKQogICAgdXNlcl9lbmFibGVkID0gc2V0KHBhcnNlX3Vz
ZXJfZGlyZWN0X3J1bGVfZ3JvdXBzKHVzZXJfZ3JvdXBzX3JhdykpCiAgICBhY3RpdmVfZ3JvdXBz
ID0gZ2xvYmFsX2VuYWJsZWQgJiB1c2VyX2VuYWJsZWQKICAgIGRpc2FibGVkX2RvbWFpbnMgPSBz
ZXQoY29uZmlnWyJkaXNhYmxlZF9kb21haW5zIl0pCiAgICBkb21haW5zOiBzZXRbc3RyXSA9IHNl
dCgpCiAgICBmb3IgZ2lkIGluIGFjdGl2ZV9ncm91cHM6CiAgICAgICAgcHJlc2V0ID0gRElSRUNU
X1JVTEVfUFJFU0VUUy5nZXQoZ2lkKQogICAgICAgIGlmIG5vdCBwcmVzZXQ6CiAgICAgICAgICAg
IGNvbnRpbnVlCiAgICAgICAgZm9yIGl0ZW0gaW4gcHJlc2V0WyJkb21haW5zIl06CiAgICAgICAg
ICAgIGRvbSA9IGl0ZW1bImRvbWFpbiJdCiAgICAgICAgICAgIGlmIGRvbSBub3QgaW4gZGlzYWJs
ZWRfZG9tYWluczoKICAgICAgICAgICAgICAgIGRvbWFpbnMuYWRkKGRvbSkKICAgIGZvciBlbnRy
eSBpbiBjb25maWdbImN1c3RvbV9lbnRyaWVzIl06CiAgICAgICAgaWYgZW50cnlbImVuYWJsZWQi
XSBhbmQgZW50cnlbImdyb3VwIl0gaW4gYWN0aXZlX2dyb3VwczoKICAgICAgICAgICAgZG9tYWlu
cy5hZGQoZW50cnlbImRvbWFpbiJdKQogICAgcmV0dXJuIHNvcnRlZChkb21haW5zKQoKCmRlZiBy
ZW5kZXJfdXNlcl9kaXJlY3RfcnVsZXNfeWFtbChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJv
dzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAgIGRvbWFpbnMgPSB1c2VyX2VmZmVjdGl2ZV9kaXJl
Y3RfZG9tYWlucyhjb25uLCByb3cpCiAgICBpZiBub3QgZG9tYWluczoKICAgICAgICByZXR1cm4g
InBheWxvYWQ6IFtdXG4iCiAgICByZXR1cm4gInBheWxvYWQ6XG4iICsgIlxuIi5qb2luKGYiICAt
IERPTUFJTi1TVUZGSVgse2R9IiBmb3IgZCBpbiBkb21haW5zKSArICJcbiIKCgpkZWYgc2VydmVy
X21vbnRobHlfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICByb3cg
PSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoU0VS
VkVSX1FVT1RBX01FVEFfS0VZLCkpLmZldGNob25lKCkKICAgIHRyeToKICAgICAgICB2YWx1ZSA9
IGludChyb3dbInZhbHVlIl0pIGlmIHJvdyBpcyBub3QgTm9uZSBlbHNlIERFRkFVTFRfU0VSVkVS
X01PTlRITFlfUVVPVEEKICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9yKToKICAgICAg
ICB2YWx1ZSA9IERFRkFVTFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAgIGlmIHZhbHVlIDw9IDAg
b3IgdmFsdWUgPiAyICoqIDYzIC0gMToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfU0VSVkVSX01P
TlRITFlfUVVPVEEKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShr
ZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBE
QVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFNFUlZFUl9RVU9UQV9NRVRB
X0tFWSwgc3RyKHZhbHVlKSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gdmFs
dWUKCgpkZWYgc2V0X3NlcnZlcl9tb250aGx5X3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgcXVvdGFfYnl0ZXM6IGludCkgLT4gTm9uZToKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAi
SU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENP
TkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAg
KFNFUlZFUl9RVU9UQV9NRVRBX0tFWSwgc3RyKHF1b3RhX2J5dGVzKSksCiAgICApCiAgICBjb25u
LmNvbW1pdCgpCgoKZGVmIHN1YnNjcmlwdGlvbl91c2FnZShyb3c6IHNxbGl0ZTMuUm93LCBldmVy
eW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50KSAtPiBkaWN0W3N0ciwg
b2JqZWN0XToKICAgIHNoYXJlZCA9IGJvb2wocm93WyJpc19hZG1pbiJdKSBvciByb3dbInF1b3Rh
X2J5dGVzIl0gPT0gMAogICAgaWYgc2hhcmVkOgogICAgICAgIHVwbG9hZCA9IHN1bShpdGVtWyJ1
cGxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgICAgICBkb3dubG9hZCA9IHN1
bShpdGVtWyJkb3dubG9hZF9ieXRlcyJdIGZvciBpdGVtIGluIGV2ZXJ5b25lKQogICAgICAgIHRv
dGFsID0gc2VydmVyX3F1b3RhCiAgICBlbHNlOgogICAgICAgIHVwbG9hZCA9IHJvd1sidXBsb2Fk
X2J5dGVzIl0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgICAg
IHRvdGFsID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICB1c2VkID0gdXBsb2FkICsgZG93bmxvYWQK
ICAgIHJldHVybiB7CiAgICAgICAgInVwbG9hZF9ieXRlcyI6IHVwbG9hZCwKICAgICAgICAiZG93
bmxvYWRfYnl0ZXMiOiBkb3dubG9hZCwKICAgICAgICAidXNlZF9ieXRlcyI6IHVzZWQsCiAgICAg
ICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInJlbWFpbmluZ19ieXRlcyI6IG1heCh0
b3RhbCAtIHVzZWQsIDApLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IHNoYXJlZCwKICAg
IH0KCgpkZWYgc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcihyb3c6IHNxbGl0ZTMuUm93LCBl
dmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50KSAtPiBzdHI6CiAg
ICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEp
CiAgICBoZWFkZXIgPSAoCiAgICAgICAgZiJ1cGxvYWQ9e3VzYWdlWyd1cGxvYWRfYnl0ZXMnXX07
IGRvd25sb2FkPXt1c2FnZVsnZG93bmxvYWRfYnl0ZXMnXX07ICIKICAgICAgICBmInRvdGFsPXt1
c2FnZVsndG90YWxfYnl0ZXMnXX0iCiAgICApCiAgICBleHBpcmVfdHMgPSBleHBpcmVzX2F0X3Vu
aXhfdHMocm93WyJleHBpcmVzX2F0Il0pIGlmIG5vdCByb3dbImlzX2FkbWluIl0gZWxzZSBOb25l
CiAgICBpZiBleHBpcmVfdHMgaXMgbm90IE5vbmU6CiAgICAgICAgaGVhZGVyICs9IGYiOyBleHBp
cmU9e2V4cGlyZV90c30iCiAgICByZXR1cm4gaGVhZGVyCgoKZGVmIHVzYWdlX3N0YXR1cyhyb3c6
IHNxbGl0ZTMuUm93LCAqLCBjb21wYWN0OiBib29sID0gRmFsc2UpIC0+IHN0cjoKICAgIHVzZWQg
PSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBpZiBub3Qg
cm93WyJlbmFibGVkIl06CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey5YGc
55SoIOW3sueUqHtmbXRfZ2IodXNlZCl9IgogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0K
ICAgIGlmIHF1b3RhID09IDA6CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey
55Soe2ZtdF9nYih1c2VkKX0g5Y+v55So5LiN6ZmQ6YePIgogICAgcmVtYWluaW5nID0gbWF4KHF1
b3RhIC0gdXNlZCwgMCkKICAgIHByZWZpeCA9ICLimqDvuI/otoXpop0gIiBpZiB1c2VkID49IHF1
b3RhIGVsc2UgIiIKICAgIGlmIGNvbXBhY3Q6CiAgICAgICAgcmV0dXJuIGYie3ByZWZpeH17cm93
Wyd1c2VybmFtZSddfSDlt7LnlKh7Zm10X2diKHVzZWQpfSDlj6/nlKh7Zm10X2diKHJlbWFpbmlu
Zyl9IOmZkOminXtmbXRfZ2IocXVvdGEpfSIKICAgIHJldHVybiBmIntwcmVmaXh9e3Jvd1sndXNl
cm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Ymp5L2Ze2ZtdF9nYihyZW1haW5pbmcpfSDp
mZDpop17Zm10X2diKHF1b3RhKX0iCgoKZGVmIGFjdGl2ZV91c2Vycyhjb25uOiBzcWxpdGUzLkNv
bm5lY3Rpb24pIC0+IGxpc3Rbc3FsaXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgi
U0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBlbmFibGVkPTEgT1JERVIgQlkgaWQiKS5mZXRjaGFs
bCgpCgoKZGVmIGFsbF91c2Vycyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGxpc3Rbc3Fs
aXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBP
UkRFUiBCWSBpZCIpLmZldGNoYWxsKCkKCgpkZWYgZmluZF9iYXNlX2h5Ml9jb25maWcoKSAtPiB0
dXBsZVtQYXRoLCBkaWN0XToKICAgIHByZWZlcnJlZCA9IENPTkZfRElSIC8gIjEyX2h5c3Rlcmlh
Ml9pbmJvdW5kcy5qc29uIgogICAgY2FuZGlkYXRlcyA9IFtwcmVmZXJyZWRdIGlmIHByZWZlcnJl
ZC5leGlzdHMoKSBlbHNlIFtdCiAgICBjYW5kaWRhdGVzLmV4dGVuZCgKICAgICAgICBwIGZvciBw
IGluIHNvcnRlZChDT05GX0RJUi5nbG9iKCIqaHlzdGVyaWEyX2luYm91bmRzLmpzb24iKSkKICAg
ICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90IHAubmFtZS5zdGFydHN3aXRoKCIzMF9zYnVz
ZXJfIikKICAgICkKICAgIGZvciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAgICAgICAgdHJ5OgogICAg
ICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgi
KSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtdKVswXQogICAg
ICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIpID09ICJoeXN0ZXJpYTIiOgogICAgICAgICAg
ICAgICAgcmV0dXJuIHBhdGgsIGluYm91bmQKICAgICAgICBleGNlcHQgKE9TRXJyb3IsIGpzb24u
SlNPTkRlY29kZUVycm9yLCBJbmRleEVycm9yLCBUeXBlRXJyb3IpOgogICAgICAgICAgICBjb250
aW51ZQogICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLDln7rnoYAgSHlzdGVyaWEyIOWF
peermemFjee9ru+8jOivt+WFiOeUqOS4u+iEmuacrOWuieijhSBIeXN0ZXJpYTLjgIIiKQoKCmRl
ZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSAtPiB0dXBsZVtQYXRoLCBkaWN0XSB8IE5vbmU6CiAg
ICBwcmVmZXJyZWQgPSBDT05GX0RJUiAvICIxM190dWljX2luYm91bmRzLmpzb24iCiAgICBjYW5k
aWRhdGVzID0gW3ByZWZlcnJlZF0gaWYgcHJlZmVycmVkLmV4aXN0cygpIGVsc2UgW10KICAgIGNh
bmRpZGF0ZXMuZXh0ZW5kKAogICAgICAgIHAgZm9yIHAgaW4gc29ydGVkKENPTkZfRElSLmdsb2Io
Iip0dWljX2luYm91bmRzLmpzb24iKSkKICAgICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90
IHAubmFtZS5zdGFydHN3aXRoKCIzMV9zYnVzZXJfIikKICAgICkKICAgIGZvciBwYXRoIGluIGNh
bmRpZGF0ZXM6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRo
LnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEu
Z2V0KCJpbmJvdW5kcyIsIFtdKVswXQogICAgICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIp
ID09ICJ0dWljIjoKICAgICAgICAgICAgICAgIHJldHVybiBwYXRoLCBpbmJvdW5kCiAgICAgICAg
ZXhjZXB0IChPU0Vycm9yLCBqc29uLkpTT05EZWNvZGVFcnJvciwgSW5kZXhFcnJvciwgVHlwZUVy
cm9yKToKICAgICAgICAgICAgY29udGludWUKICAgIHJldHVybiBOb25lCgoKZGVmIGJhc2VfcHJv
eHlfbGluZXMoKSAtPiBsaXN0W3N0cl06CiAgICBwYXRoID0gU1VCU0NSSUJFX0RJUiAvICJwcm94
aWVzIgogICAgaWYgbm90IHBhdGguZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCLmnKrmib7liLAgc3Vic2NyaWJlL3Byb3hpZXPvvIzor7flhYjlkK/nlKjorqLpmIXlubbnlJ/m
iJDoioLngrnkv6Hmga/jgIIiKQogICAgcmVzdWx0ID0gWwogICAgICAgIGxpbmUgZm9yIGxpbmUg
aW4gcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04Iikuc3BsaXRsaW5lcygpCiAgICAgICAg
aWYgKCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgb3IgInR5cGU6IHR1aWMiIGluIGxpbmUpCiAg
ICAgICAgYW5kIGxpbmUubHN0cmlwKCkuc3RhcnRzd2l0aCgiLSIpCiAgICBdCiAgICBpZiBub3Qg
YW55KCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgZm9yIGxpbmUgaW4gcmVzdWx0KToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfuuehgOiuoumYheS4reayoeaciSBIeXN0ZXJpYTIg6IqC
54K544CCIikKICAgIGlmIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lIGFuZCBu
b3QgYW55KCJ0eXBlOiB0dWljIiBpbiBsaW5lIGZvciBsaW5lIGluIHJlc3VsdCk6CiAgICAgICAg
cmFpc2UgTWFuYWdlckVycm9yKCLlt7Llronoo4UgVFVJQ++8jOS9huWfuuehgOiuoumYheS4reay
oeaciSBUVUlDIOiKgueCueOAgiIpCgogICAgIyBDbGFzaCDkvJrpu5jorqTpgInkuK0gc2VsZWN0
IOe7hOmHjOeahOesrOS4gOS4quiKgueCueOAguaXoOiuuuWuieijheaXtue9keWNoeWcsOWdgOea
hAogICAgIyDljp/lp4vpobrluo/lpoLkvZXvvIzpg73miorlj4zljY/orq7nmoQgSVB2NiDoioLn
grnmlL7lnKggSVB2NCDoioLngrnliY3pnaLvvJvlkIzkuIAKICAgICMg5Zyw5Z2A5peP5YaF5LuN
5L+d5oyBIEh5c3RlcmlhMi9UVUlDIOWSjOWQhOWcsOWdgOWOn+acieeahOeos+WumumhuuW6j+OA
ggogICAgZGVmIGlzX2lwdjZfcHJveHkobGluZTogc3RyKSAtPiBib29sOgogICAgICAgIG1hdGNo
ID0gcmUuc2VhcmNoKHIiKD86XnwsXHMqKXNlcnZlcjpccyooXCJbXlwiXSpcInwnW14nXSonfFte
LH1cc10rKSIsIGxpbmUpCiAgICAgICAgaWYgbWF0Y2ggaXMgTm9uZToKICAgICAgICAgICAgcmV0
dXJuIEZhbHNlCiAgICAgICAgc2VydmVyID0gbWF0Y2guZ3JvdXAoMSkuc3RyaXAoIlwiJ1tdIikK
ICAgICAgICByZXR1cm4gIjoiIGluIHNlcnZlcgoKICAgIHJldHVybiAoCiAgICAgICAgW2xpbmUg
Zm9yIGxpbmUgaW4gcmVzdWx0IGlmIGlzX2lwdjZfcHJveHkobGluZSldCiAgICAgICAgKyBbbGlu
ZSBmb3IgbGluZSBpbiByZXN1bHQgaWYgbm90IGlzX2lwdjZfcHJveHkobGluZSldCiAgICApCgoK
ZGVmIGJhc2VfaHkyX3Byb3h5X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgogICAgcmV0dXJuIFtsaW5l
IGZvciBsaW5lIGluIGJhc2VfcHJveHlfbGluZXMoKSBpZiAidHlwZTogaHlzdGVyaWEyIiBpbiBs
aW5lXQoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91cmxfc3RhdGVfcGF0aCgpIC0+IFBhdGg6CiAg
ICAiIiJSZXR1cm4gdGhlIHJvb3Qtb25seSBzdGF0ZSBmaWxlIHdyaXR0ZW4gYnkgdGhlIGluc3Rh
bGxlci4KCiAgICBTdHJpY3QgbXVsdGktdXNlciBpbnN0YWxsYXRpb25zIGludGVudGlvbmFsbHkg
aGF2ZSBubyBwdWJsaWMgc3Vic2NyaXB0aW9uCiAgICBVUkwsIHNvIHRoZSBtYW5hZ2VyIG11c3Qg
bm90IHRyeSB0byByZWNvbnN0cnVjdCBpdHMgb3duIGFkZHJlc3MgZnJvbSBhbgogICAgZXh0ZXJu
YWxseSByZWFjaGFibGUgc3Vic2NyaXB0aW9uIHBhdGguCiAgICAiIiIKICAgIHJldHVybiBVU0VS
U19ESVIgLyAic3Vic2NyaXB0aW9uLWJhc2UtdXJsIgoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91
cmwoKSAtPiBzdHI6CiAgICBzdGF0ZV9wYXRoID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsX3N0YXRl
X3BhdGgoKQogICAgaWYgc3RhdGVfcGF0aC5leGlzdHMoKToKICAgICAgICB2YWx1ZSA9IHN0YXRl
X3BhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVycm9ycz0ic3RyaWN0Iikuc3RyaXAo
KS5yc3RyaXAoIi8iKQogICAgICAgIGlmIHJlLmZ1bGxtYXRjaChyImh0dHBzPzovLyg/OlxbW15d
L1xzXStcXXxbQS1aYS16MC05Li1dKykoPzo6WzAtOV17MSw1fSk/IiwgdmFsdWUpOgogICAgICAg
ICAgICByZXR1cm4gdmFsdWUKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLorqLpmIXmnI3l
iqHlmajlnLDlnYDnirbmgIHmlofku7bml6DmlYjvvJp7c3RhdGVfcGF0aH0iKQoKICAgICMgQ29t
cGF0aWJpbGl0eSB3aXRoIGluc3RhbGxhdGlvbnMgY3JlYXRlZCBiZWZvcmUgc3RyaWN0IG11bHRp
LXVzZXIgbW9kZS4KICAgIHNvdXJjZXMgPSBbV09SS19ESVIgLyAibGlzdCIsIFNVQlNDUklCRV9E
SVIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBTVUJTQ1JJQkVfRElSIC8gImNsYXNoIl0KICAgIHBh
dHRlcm5zID0gWwogICAgICAgIHJlLmNvbXBpbGUociIoaHR0cHM/Oi8vKD86XFtbXl1dK1xdfFte
L1xzXSs/KSg/OjpcZCspPykvW14vXHNdKy9jbGFzaC1jYW1wdXMtZnJlZSIpLAogICAgICAgIHJl
LmNvbXBpbGUociJ1cmw6XHMqKGh0dHBzPzovLyg/OlxbW15dXStcXXxbXi9cc10rPykoPzo6XGQr
KT8pL1teL1xzXSsvcHJveGllcyIpLAogICAgXQogICAgZm9yIHBhdGggaW4gc291cmNlczoKICAg
ICAgICBpZiBub3QgcGF0aC5leGlzdHMoKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICB0
ZXh0ID0gQU5TSV9SRS5zdWIoIiIsIHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVy
cm9ycz0iaWdub3JlIikpCiAgICAgICAgZm9yIHBhdHRlcm4gaW4gcGF0dGVybnM6CiAgICAgICAg
ICAgIG1hdGNoID0gcGF0dGVybi5zZWFyY2godGV4dCkKICAgICAgICAgICAgaWYgbWF0Y2g6CiAg
ICAgICAgICAgICAgICByZXR1cm4gbWF0Y2guZ3JvdXAoMSkucnN0cmlwKCIvIikKICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5peg5rOV5LuO546w5pyJ6K6i6ZiF5paH5Lu256Gu5a6a6K6i6ZiF5pyN
5Yqh5Zmo5Zyw5Z2A44CC6K+35YWI6L+Q6KGM5Li76ISa5pys5p+l55yL6IqC54K55L+h5oGv44CC
IikKCgpkZWYgYXRvbWljX3dyaXRlKHBhdGg6IFBhdGgsIGNvbnRlbnQ6IHN0ciwgbW9kZTogaW50
ID0gMG82MDApIC0+IE5vbmU6CiAgICBwYXRoLnBhcmVudC5ta2RpcihwYXJlbnRzPVRydWUsIGV4
aXN0X29rPVRydWUpCiAgICB0ZW1wID0gcGF0aC53aXRoX25hbWUoZiIue3BhdGgubmFtZX0ue29z
LmdldHBpZCgpfS50bXAiKQogICAgdGVtcC53cml0ZV90ZXh0KGNvbnRlbnQsIGVuY29kaW5nPSJ1
dGYtOCIpCiAgICBvcy5jaG1vZCh0ZW1wLCBtb2RlKQogICAgb3MucmVwbGFjZSh0ZW1wLCBwYXRo
KQoKCmRlZiB5YW1sX3F1b3RlKHZhbHVlOiBzdHIpIC0+IHN0cjoKICAgIHJldHVybiBqc29uLmR1
bXBzKHZhbHVlLCBlbnN1cmVfYXNjaWk9RmFsc2UpCgoKZGVmIHR1aWNfdXVpZChyb3c6IHNxbGl0
ZTMuUm93KSAtPiBzdHI6CiAgICAiIiJEZXJpdmUgYSBzdGFibGUgbm9uLXNlY3JldCBUVUlDIFVV
SUQgZnJvbSB0aGUgcm90YXRhYmxlIHVzZXIgcGFzc3dvcmQuIiIiCiAgICByZXR1cm4gc3RyKHV1
aWQudXVpZDUodXVpZC5OQU1FU1BBQ0VfVVJMLCBmInNiLXVzZXItdHVpYzp7cm93WydwYXNzd29y
ZCddfSIpKQoKCmRlZiBjdXN0b21pemVfcHJveHlfbGluZShsaW5lOiBzdHIsIHJvdzogc3FsaXRl
My5Sb3csIG5hbWU6IHN0cikgLT4gc3RyOgogICAgdXBkYXRlZCA9IHJlLnN1YihyJ25hbWU6XHMq
IlteIl0qIicsIGYibmFtZToge3lhbWxfcXVvdGUobmFtZSl9IiwgbGluZSwgY291bnQ9MSkKICAg
IGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lOgogICAgICAgIGlmIG5vdCByb3dbInR1aWNfcG9ydCJd
OgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLcge3Jvd1sndXNlcm5hbWUn
XX0g5bCa5pyq5YiG6YWNIFRVSUMg56uv5Y+j44CCIikKICAgICAgICB1cGRhdGVkID0gcmUuc3Vi
KHIicG9ydDpccypbMC05XSsiLCBmInBvcnQ6IHtyb3dbJ3R1aWNfcG9ydCddfSIsIHVwZGF0ZWQs
IGNvdW50PTEpCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInV1aWQ6XHMqW14sfV0rIiwgZiJ1
dWlkOiB7eWFtbF9xdW90ZSh0dWljX3V1aWQocm93KSl9IiwgdXBkYXRlZCwgY291bnQ9MSkKICAg
IGVsc2U6CiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInBvcnQ6XHMqWzAtOV0rIiwgZiJwb3J0
OiB7cm93Wydwb3J0J119IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIo
ciJwYXNzd29yZDpccypbXix9XSsiLCBmInBhc3N3b3JkOiB7eWFtbF9xdW90ZShyb3dbJ3Bhc3N3
b3JkJ10pfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLD9ccypw
b3J0czpccypbXixdKyxccypob3AtaW50ZXJ2YWw6XHMqW14sXSsiLCAiIiwgdXBkYXRlZCwgY291
bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociIsXHMqcmVhbG0tb3B0czpccypcey4qXH0oPz1c
fSkiLCAiIiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHJldHVybiB1cGRhdGVkCgoKZGVmIHVzZXJf
cHJveHlfbGluZXMocm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3dd
KSAtPiBsaXN0W3N0cl06CiAgICBiYXNlX2xpbmVzID0gYmFzZV9wcm94eV9saW5lcygpCiAgICBy
ZXN1bHQgPSBbXQogICAgZm9yIGluZGV4LCBsaW5lIGluIGVudW1lcmF0ZShiYXNlX2xpbmVzLCAx
KToKICAgICAgICBtYXRjaCA9IHJlLnNlYXJjaChyJ25hbWU6XHMqIihbXiJdKikiJywgbGluZSkK
ICAgICAgICBwcm90b2NvbCA9ICJUVUlDIiBpZiAidHlwZTogdHVpYyIgaW4gbGluZSBlbHNlICJI
eXN0ZXJpYTIiCiAgICAgICAgb3JpZ2luYWxfbmFtZSA9IG1hdGNoLmdyb3VwKDEpIGlmIG1hdGNo
IGVsc2UgZiJ7cHJvdG9jb2x9ICN7aW5kZXh9IgogICAgICAgICMg55yf5a6e6IqC54K55Y+q5L+d
55WZ5q2j5bi45ZCN56ew44CC5rWB6YeP5L+h5oGv5Y2V54us5pS+5YWl5LiA5Liq5LiN5Y+C5LiO
5rWL6YCf5oiW5YiG5rWB55qE5Luj55CG57uE44CCCiAgICAgICAgcmVzdWx0LmFwcGVuZChjdXN0
b21pemVfcHJveHlfbGluZShsaW5lLCByb3csIG9yaWdpbmFsX25hbWUpKQogICAgcmV0dXJuIHJl
c3VsdAoKCmRlZiB1c2FnZV9wcm94eV9uYW1lKHJvdzogc3FsaXRlMy5Sb3csIHNlcnZlcl9xdW90
YTogaW50LCBzZXJ2ZXJfcmVtYWluaW5nOiBpbnQpIC0+IHN0cjoKICAgICIiIlJldHVybiBvbmUg
ZGlzcGxheS1vbmx5IHByb3h5IG5hbWUgZm9yIG9uZSB2aXNpYmxlIHVzZXIncyB1c2FnZS4iIiIK
ICAgIHJvbGUgPSAi566h55CG5ZGYIiBpZiByb3dbImlzX2FkbWluIl0gZWxzZSAi55So5oi3Igog
ICAgaWYgcm93WyJxdW90YV9ieXRlcyJdID09IDA6CiAgICAgICAgdXNlZCA9IHJvd1sidXBsb2Fk
X2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgICAgICBzdGF0ZSA9ICLlt7LlgZzn
lKggIiBpZiBub3Qgcm93WyJlbmFibGVkIl0gZWxzZSAiIgogICAgICAgIHJldHVybiAoCiAgICAg
ICAgICAgIGYi8J+TiiB7cm9sZX0ge3Jvd1sndXNlcm5hbWUnXX0ge3N0YXRlfeW3sueUqHtmbXRf
dHJhZmZpYyh1c2VkKX0gIgogICAgICAgICAgICBmIuWFseS6q+WPr+eUqHtmbXRfdHJhZmZpYyhz
ZXJ2ZXJfcmVtYWluaW5nKX0g5pyI5LiK6ZmQe2ZtdF90cmFmZmljKHNlcnZlcl9xdW90YSl9Igog
ICAgICAgICkKICAgIHJldHVybiBmIvCfk4oge3JvbGV9IHt1c2FnZV9zdGF0dXMocm93LCBjb21w
YWN0PVRydWUpfSIKCgpkZWYgc3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJveHlfbmFtZSgKICAgIHJv
dzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwgc2VydmVyX3F1b3Rh
OiBpbnQKKSAtPiBzdHI6CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5
b25lLCBzZXJ2ZXJfcXVvdGEpCiAgICBpZiB1c2FnZVsidXNlc19zZXJ2ZXJfcXVvdGEiXToKICAg
ICAgICByZXR1cm4gKAogICAgICAgICAgICBmIvCfk4og5pyI5rWB6YeP5oC76K6hIOW3sueUqHtm
bXRfdHJhZmZpYyh1c2FnZVsndXNlZF9ieXRlcyddKX0gIgogICAgICAgICAgICBmIuWPr+eUqHtm
bXRfdHJhZmZpYyh1c2FnZVsncmVtYWluaW5nX2J5dGVzJ10pfSDkuIrpmZB7Zm10X3RyYWZmaWMo
dXNhZ2VbJ3RvdGFsX2J5dGVzJ10pfSIKICAgICAgICApCiAgICByZXR1cm4gdXNhZ2VfcHJveHlf
bmFtZShyb3csIHNlcnZlcl9xdW90YSwgbWF4KHNlcnZlcl9xdW90YSAtIHVzYWdlWyJ1c2VkX2J5
dGVzIl0sIDApKQoKCmRlZiBhZGRfdXNhZ2VfcHJveHlfZ3JvdXAoCiAgICBjb25maWc6IHN0ciwg
cm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVv
dGE6IGludAopIC0+IHN0cjoKICAgICIiIkluc2VydCBvbmUgZml4ZWQgdXNhZ2UgZ3JvdXAgYmFj
a2VkIG9ubHkgYnkgbG9jYWwgZGlyZWN0IGRpc3BsYXkgaXRlbXMuIiIiCiAgICB1c2FnZSA9IHN1
YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpCiAgICBpZiB1c2Fn
ZVsidXNlc19zZXJ2ZXJfcXVvdGEiXToKICAgICAgICBuYW1lcyA9IFtzdWJzY3JpcHRpb25fc3Vt
bWFyeV9wcm94eV9uYW1lKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSldCiAgICAgICAgbmFt
ZXMuZXh0ZW5kKAogICAgICAgICAgICB1c2FnZV9wcm94eV9uYW1lKGl0ZW0sIHNlcnZlcl9xdW90
YSwgdXNhZ2VbInJlbWFpbmluZ19ieXRlcyJdKQogICAgICAgICAgICBmb3IgaXRlbSBpbiBldmVy
eW9uZQogICAgICAgICkKICAgIGVsc2U6CiAgICAgICAgbmFtZXMgPSBbc3Vic2NyaXB0aW9uX3N1
bW1hcnlfcHJveHlfbmFtZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpXQogICAgZGlzcGxh
eV9wcm94aWVzID0gIiIuam9pbigKICAgICAgICBmIiAgLSBuYW1lOiB7eWFtbF9xdW90ZShuYW1l
KX1cbiIKICAgICAgICAiICAgIHR5cGU6IGRpcmVjdFxuIgogICAgICAgICIgICAgdWRwOiB0cnVl
XG4iCiAgICAgICAgZm9yIG5hbWUgaW4gbmFtZXMKICAgICkKICAgIGdyb3VwID0gKAogICAgICAg
IGYiICAtIG5hbWU6IHt5YW1sX3F1b3RlKCfwn5OKIOaVtOS9k+a1gemHj+ajgOa1iycpfVxuIgog
ICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgIiAgICBwcm94aWVzOlxuIgogICAg
ICAgICsgIiIuam9pbihmIiAgICAgIC0ge3lhbWxfcXVvdGUobmFtZSl9XG4iIGZvciBuYW1lIGlu
IG5hbWVzKQogICAgKQogICAgdXBkYXRlZCwgcHJveGllc19jb3VudCA9IHJlLnN1Ym4oCiAgICAg
ICAgciIoP20pXnByb3hpZXM6WyBcdF0qJCIsIGYicHJveGllczpcbntkaXNwbGF5X3Byb3hpZXN9
IiwgY29uZmlnLCBjb3VudD0xCiAgICApCiAgICBpZiBwcm94aWVzX2NvdW50ICE9IDE6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKCLorqLpmIXmqKHmnb/nvLrlsJEgcHJveGllc++8jOaXoOaz
leWKoOWFpea1gemHj+S/oeaBr+WxleekuumhueOAgiIpCiAgICB1cGRhdGVkLCBncm91cHNfY291
bnQgPSByZS5zdWJuKAogICAgICAgIHIiKD9tKV5wcm94eS1ncm91cHM6WyBcdF0qJCIsIGYicHJv
eHktZ3JvdXBzOlxue2dyb3VwfSIsIHVwZGF0ZWQsIGNvdW50PTEKICAgICkKICAgIGlmIGdyb3Vw
c19jb3VudCAhPSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5p2/57y6
5bCRIHByb3h5LWdyb3Vwc++8jOaXoOazleWKoOWFpea1gemHj+S/oeaBr+S7o+eQhue7hOOAgiIp
CiAgICByZXR1cm4gdXBkYXRlZAoKCmRlZiBhcHBseV9jYW1wdXNfbW9kZShjb25maWc6IHN0cikg
LT4gc3RyOgogICAgIiIiSWRlbXBvdGVudGx5IGluamVjdCBRUS9XZUNoYXQgc3BsaXQgZ3JvdXAg
YW5kIHRvcCBwcm9jZXNzIHJ1bGVzIGZvciBjYW1wdXMgbW9kZS4iIiIKICAgIGlmIG5vdCByZS5z
ZWFyY2gociIoP20pXlxzKi1ccypuYW1lOlxzKlsnXCJdP/CfkqwgUVEv5b6u5L+h5YiG5rWBWydc
Il0/XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgcXFfZ3JvdXAgPSAoCiAgICAgICAgICAgICIgIC0g
bmFtZTog8J+SrCBRUS/lvq7kv6HliIbmtYFcbiIKICAgICAgICAgICAgIiAgICB0eXBlOiBzZWxl
Y3RcbiIKICAgICAgICAgICAgIiAgICBwcm94aWVzOiBbJ/CfhpMg5YWN5rWB6IqC54K5JywgRElS
RUNUXVxuIgogICAgICAgICkKICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAg
ICByIig/bSlecHJveHktZ3JvdXBzOlsgXHRdKiQiLAogICAgICAgICAgICBmInByb3h5LWdyb3Vw
czpcbntxcV9ncm91cC5yc3RyaXAoKX0iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAg
IGNvdW50PTEsCiAgICAgICAgKQogICAgcHJlcGVuZF9ydWxlczogbGlzdFtzdHJdID0gW10KICAg
IGlmICJQUk9DRVNTLU5BTUUsUVEuZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIiBub3QgaW4gY29u
ZmlnOgogICAgICAgIHByZXBlbmRfcnVsZXMuYXBwZW5kKCIgIC0gUFJPQ0VTUy1OQU1FLFFRLmV4
ZSzwn5KsIFFRL+W+ruS/oeWIhua1gSIpCiAgICBpZiAiUFJPQ0VTUy1OQU1FLFdlaXhpbi5leGUs
8J+SrCBRUS/lvq7kv6HliIbmtYEiIG5vdCBpbiBjb25maWc6CiAgICAgICAgcHJlcGVuZF9ydWxl
cy5hcHBlbmQoIiAgLSBQUk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1
gSIpCiAgICBpZiBwcmVwZW5kX3J1bGVzOgogICAgICAgIGJsb2NrID0gIlxuIi5qb2luKHByZXBl
bmRfcnVsZXMpCiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIoP20p
XnJ1bGVzOlsgXHRdKiQiLAogICAgICAgICAgICBmInJ1bGVzOlxue2Jsb2NrfSIsCiAgICAgICAg
ICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICByZXR1cm4gY29u
ZmlnCgoKZGVmIGFwcGx5X25vcm1hbF9tb2RlKGNvbmZpZzogc3RyKSAtPiBzdHI6CiAgICAiIiJS
ZW5kZXIgZHluYW1pYyBub3JtYWwgc3BsaXQtcm91dGluZyBjb25maWcgZnJvbSB0aGUgYmFzZSB0
ZW1wbGF0ZS4iIiIKICAgICMgQWxsb3cgYXV0by1zZWxlY3QgZ3JvdXAgdG8gdGVzdCBib3RoIElQ
djQgYW5kIElQdjYgbm9kZXMuCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pKF5c
cyotXHMqbmFtZTpccypbJ1wiXT/imbvvuI8g6Ieq5Yqo6YCJ5oupWydcIl0/KD86XG4oPyFccyot
XHMqbmFtZTopLiopKj9cblxzKnVzZTpccyopXFsn5LuFSVB2NuiKgueCuSdcXSIsCiAgICAgICAg
ciJcMVsn5omA5pyJ6IqC54K5J10iLAogICAgICAgIGNvbmZpZywKICAgICAgICBjb3VudD0xLAog
ICAgKQogICAgbm9ybWFsX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgcmUuc2VhcmNoKHIi
KD9tKV5cc3syfWRpcmVjdC13aGl0ZWxpc3Q6XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgbm9ybWFs
X3J1bGVzLmFwcGVuZCgiICAtIFJVTEUtU0VULGRpcmVjdC13aGl0ZWxpc3QsRElSRUNUIikKICAg
IGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1yZWplY3Q6XHMqJCIsIGNvbmZpZyk6CiAgICAgICAg
cmVqZWN0X3RhcmdldCA9ICgKICAgICAgICAgICAgIvCfm5Eg5YWo55CD5oum5oiqIgogICAgICAg
ICAgICBpZiByZS5zZWFyY2gociIoP20pXlxzKi1ccypuYW1lOlxzKlsnXCJdP/Cfm5Eg5YWo55CD
5oum5oiqWydcIl0/XHMqJCIsIGNvbmZpZykKICAgICAgICAgICAgZWxzZSAiUkVKRUNUIgogICAg
ICAgICkKICAgICAgICBub3JtYWxfcnVsZXMuYXBwZW5kKGYiICAtIFJVTEUtU0VULHJlamVjdCx7
cmVqZWN0X3RhcmdldH0iKQogICAgbm9ybWFsX3J1bGVzLmV4dGVuZChbCiAgICAgICAgIiAgLSBJ
UC1DSURSLDE3Mi4xNi4wLjAvMTIsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAt
Q0lEUiwxMDAuNjQuMC4wLzEwLERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJ
RFIsMTkyLjE2OC4wLjAvMTYsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lE
UiwxMC4wLjAuMC84LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMTI3
LjAuMC4wLzgsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwxNjkuMjU0
LjAuMC8xNixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDIyNC4wLjAu
MC80LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIEdFT1NJVEUsY24sRElSRUNUIiwK
ICAgICAgICAiICAtIEdFT0lQLENOLERJUkVDVCIsCiAgICBdKQogICAgaWYgcmUuc2VhcmNoKHIi
KD9tKV5ccyotXHMqbmFtZTpccypbJ1wiXT/wn4aTIOWFjea1geiKgueCuVsnXCJdP1xzKiQiLCBj
b25maWcpOgogICAgICAgIG1hdGNoX3RhcmdldCA9ICLwn4aTIOWFjea1geiKgueCuSIKICAgIGVs
c2U6CiAgICAgICAgZXhpc3RpbmdfbWF0Y2ggPSByZS5zZWFyY2gociIoP20pXlxzKi1ccypNQVRD
SCwoW15ccyNdKykiLCBjb25maWcpCiAgICAgICAgbWF0Y2hfdGFyZ2V0ID0gZXhpc3RpbmdfbWF0
Y2guZ3JvdXAoMSkgaWYgZXhpc3RpbmdfbWF0Y2ggZWxzZSAi8J+GkyDlhY3mtYHoioLngrkiCiAg
ICBub3JtYWxfcnVsZXMuYXBwZW5kKGYiICAtIE1BVENILHttYXRjaF90YXJnZXR9IikKICAgIHJ1
bGVzX2Jsb2NrID0gInJ1bGVzOlxuIiArICJcbiIuam9pbihub3JtYWxfcnVsZXMpICsgIlxuIgog
ICAgY29uZmlnLCBfID0gcmUuc3VibihyIig/bXMpXnJ1bGVzOlsgXHRdKig/OlxuLiopPyQiLCBy
dWxlc19ibG9jaywgY29uZmlnLCBjb3VudD0xKQogICAgcmV0dXJuIGNvbmZpZwoKCmRlZiBpbmxp
bmVfZGlyZWN0X3J1bGVzKGNvbmZpZzogc3RyLCBkb21haW5zOiBsaXN0W3N0cl0pIC0+IHN0cjoK
ICAgICIiIlN0cmlwIGFueSBsZWdhY3kgY3VzdG9tLWRpcmVjdCBwcm92aWRlci9ydWxlIGFuZCBp
bmxpbmUgRE9NQUlOLVNVRkZJWCBkaXJlY3QgcnVsZXMuIiIiCiAgICBjb25maWcgPSByZS5zdWIo
CiAgICAgICAgciIoP20pXlsgXHRdezJ9Y3VzdG9tLWRpcmVjdDpbIFx0XSpcbig/OlsgXHRdezQs
fS4qXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgY29uZmlnID0g
cmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XSotWyBcdF0qUlVMRS1TRVQsY3VzdG9tLWRpcmVj
dCxESVJFQ1RbIFx0XSpcbj8iLAogICAgICAgICIiLAogICAgICAgIGNvbmZpZywKICAgICkKICAg
IHRvX2luc2VydCA9IFsKICAgICAgICBmIiAgLSBET01BSU4tU1VGRklYLHtkb219LERJUkVDVCIK
ICAgICAgICBmb3IgZG9tIGluIGRvbWFpbnMKICAgICAgICBpZiBmIkRPTUFJTi1TVUZGSVgse2Rv
bX0sRElSRUNUIiBub3QgaW4gY29uZmlnCiAgICBdCiAgICBpZiBub3QgdG9faW5zZXJ0OgogICAg
ICAgIHJldHVybiBjb25maWcKICAgIGJsb2NrID0gIlxuIi5qb2luKHRvX2luc2VydCkKICAgIGlm
IHJlLnNlYXJjaChyIig/bSleXHMqLVxzKlJVTEUtU0VULGRpcmVjdC13aGl0ZWxpc3QsRElSRUNU
XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgICAgICByIig/
bSleKFxzKi1ccypSVUxFLVNFVCxkaXJlY3Qtd2hpdGVsaXN0LERJUkVDVFsgXHRdKikkIiwKICAg
ICAgICAgICAgbGFtYmRhIG1hdGNoOiBmInttYXRjaC5ncm91cCgxKX1cbntibG9ja30iLAogICAg
ICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgZWxpZiBy
ZS5zZWFyY2gociIoP20pXlxzKi1ccypQUk9DRVNTLU5BTUUsV2VpeGluXC5leGUs8J+SrCBRUS/l
vq7kv6HliIbmtYFccyokIiwgY29uZmlnKToKICAgICAgICBjb25maWcgPSByZS5zdWIoCiAgICAg
ICAgICAgIHIiKD9tKV4oXHMqLVxzKlBST0NFU1MtTkFNRSxXZWl4aW5cLmV4ZSzwn5KsIFFRL+W+
ruS/oeWIhua1gVsgXHRdKikkIiwKICAgICAgICAgICAgbGFtYmRhIG1hdGNoOiBmInttYXRjaC5n
cm91cCgxKX1cbntibG9ja30iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50
PTEsCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAg
ICAgICAgICByIig/bSlecnVsZXM6WyBcdF0qJCIsCiAgICAgICAgICAgIGxhbWJkYSBfbWF0Y2g6
IGYicnVsZXM6XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3Vu
dD0xLAogICAgICAgICkKICAgIHJldHVybiBjb25maWcKCgpkZWYgcmVuZGVyX3N1YnNjcmlwdGlv
bnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgdGVtcGxhdGVfcGF0aCA9
IFNVQlNDUklCRV9ESVIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiCiAgICBpZiBub3QgdGVtcGxhdGVf
cGF0aC5leGlzdHMoKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBjbGFz
aC1jYW1wdXMtZnJlZSDmqKHmnb/vvIzor7flhYjlkK/nlKjorqLpmIXjgIIiKQogICAgZW5zdXJl
X3R1aWNfcG9ydHMoY29ubikKICAgIHRlbXBsYXRlID0gdGVtcGxhdGVfcGF0aC5yZWFkX3RleHQo
ZW5jb2Rpbmc9InV0Zi04IikKICAgIGJhc2VfdXJsID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkK
ICAgIGV2ZXJ5b25lID0gYWxsX3VzZXJzKGNvbm4pCiAgICBtb250aGx5X3F1b3RhID0gc2VydmVy
X21vbnRobHlfcXVvdGEoY29ubikKICAgIGRpcmVjdF9ydWxlc19jZmcgPSBsb2FkX2RpcmVjdF9y
dWxlc19jb25maWcoY29ubikKICAgIFVTRVJTX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0
X29rPVRydWUpCiAgICBvcy5jaG1vZChVU0VSU19ESVIsIDBvNzAwKQogICAgdmFsaWRfdG9rZW5z
ID0ge3Jvd1sidG9rZW4iXSBmb3Igcm93IGluIGV2ZXJ5b25lfQoKICAgIGZvciBlbnRyeSBpbiBV
U0VSU19ESVIuaXRlcmRpcigpOgogICAgICAgIGlmIGVudHJ5LmlzX2RpcigpIGFuZCBUT0tFTl9S
RS5mdWxsbWF0Y2goZW50cnkubmFtZSkgYW5kIGVudHJ5Lm5hbWUgbm90IGluIHZhbGlkX3Rva2Vu
czoKICAgICAgICAgICAgc2h1dGlsLnJtdHJlZShlbnRyeSkKCiAgICBmb3Igcm93IGluIGV2ZXJ5
b25lOgogICAgICAgIHVzZXJfZGlyID0gVVNFUlNfRElSIC8gcm93WyJ0b2tlbiJdCiAgICAgICAg
dXNlcl9kaXIubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgIG9zLmNo
bW9kKHVzZXJfZGlyLCAwbzcwMCkKICAgICAgICBwcm92aWRlcl91cmwgPSBmIntiYXNlX3VybH0v
dXNlci97cm93Wyd0b2tlbiddfS9wcm94aWVzIgogICAgICAgIGNvbmZpZyA9IHJlLnN1YigKICAg
ICAgICAgICAgciIoP20pXihccyp1cmw6XHMqKVxTKy9wcm94aWVzXHMqJCIsCiAgICAgICAgICAg
IGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9e3Byb3ZpZGVyX3VybH0iLAogICAgICAg
ICAgICB0ZW1wbGF0ZSwKICAgICAgICApCiAgICAgICAgY29uZmlnID0gcmUuc3ViKHIiKD9tKV4o
XHMqaW50ZXJ2YWw6KVxzKjM2MDBccyokIiwgciJcMSAzMDAiLCBjb25maWcpCiAgICAgICAgc3Vi
X21vZGUgPSByb3dbInN1Yl9tb2RlIl0gaWYgInN1Yl9tb2RlIiBpbiByb3cua2V5cygpIGVsc2Ug
ImNhbXB1cyIKICAgICAgICBpZiBzdWJfbW9kZSA9PSAibm9ybWFsIjoKICAgICAgICAgICAgY29u
ZmlnID0gYXBwbHlfbm9ybWFsX21vZGUoY29uZmlnKQogICAgICAgIGVsc2U6CiAgICAgICAgICAg
IGNvbmZpZyA9IGFwcGx5X2NhbXB1c19tb2RlKGNvbmZpZykKICAgICAgICBkaXJlY3RfZG9tYWlu
cyA9IHVzZXJfZWZmZWN0aXZlX2RpcmVjdF9kb21haW5zKGNvbm4sIHJvdywgZGlyZWN0X3J1bGVz
X2NmZykKICAgICAgICBjb25maWcgPSBpbmxpbmVfZGlyZWN0X3J1bGVzKGNvbmZpZywgZGlyZWN0
X2RvbWFpbnMpCiAgICAgICAgY29uZmlnID0gYWRkX3VzYWdlX3Byb3h5X2dyb3VwKGNvbmZpZywg
cm93LCBldmVyeW9uZSwgbW9udGhseV9xdW90YSkKICAgICAgICBwcm94aWVzID0gInByb3hpZXM6
XG4iICsgIlxuIi5qb2luKHVzZXJfcHJveHlfbGluZXMocm93LCBldmVyeW9uZSkpICsgIlxuIgog
ICAgICAgIGF0b21pY193cml0ZSh1c2VyX2RpciAvICJjbGFzaC1jYW1wdXMtZnJlZSIsIGNvbmZp
ZykKICAgICAgICBhdG9taWNfd3JpdGUodXNlcl9kaXIgLyAicHJveGllcyIsIHByb3hpZXMpCgoK
ZGVmIHJlbmRlcl9pbmJvdW5kcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IE5vbmU6CiAg
ICBfLCBiYXNlID0gZmluZF9iYXNlX2h5Ml9jb25maWcoKQogICAgdHVpY19iYXNlX3Jlc3VsdCA9
IGZpbmRfYmFzZV90dWljX2NvbmZpZygpCiAgICB0dWljX2Jhc2UgPSB0dWljX2Jhc2VfcmVzdWx0
WzFdIGlmIHR1aWNfYmFzZV9yZXN1bHQgaXMgbm90IE5vbmUgZWxzZSBOb25lCiAgICBleHBlY3Rl
ZDogc2V0W1BhdGhdID0gc2V0KCkKICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgog
ICAgICAgIGluYm91bmQgPSBjb3B5LmRlZXBjb3B5KGJhc2UpCiAgICAgICAgaW5ib3VuZFsidGFn
Il0gPSBmInNiLXVzZXIte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgIyBU
aGUgYmFzZSBpbmJvdW5kIGlzIGtlcHQgb24gbG9vcGJhY2sgYXMgYW4gaW50ZXJuYWwgdGVtcGxh
dGUgaW4KICAgICAgICAjIHN0cmljdCBtb2RlLiAgTWFuYWdlZCB1c2VycyBtdXN0IGV4cGxpY2l0
bHkgbGlzdGVuIG9uIHRoZSBwdWJsaWMKICAgICAgICAjIGR1YWwtc3RhY2sgYWRkcmVzczsgb21p
dHRpbmcgYGxpc3RlbmAgbWFrZXMgc2luZy1ib3ggdXNlIGxvb3BiYWNrLgogICAgICAgIGluYm91
bmRbImxpc3RlbiJdID0gIjo6IgogICAgICAgIGluYm91bmRbImxpc3Rlbl9wb3J0Il0gPSByb3db
InBvcnQiXQogICAgICAgIGluYm91bmRbInVzZXJzIl0gPSBbeyJuYW1lIjogcm93WyJ1c2VybmFt
ZSJdLCAicGFzc3dvcmQiOiByb3dbInBhc3N3b3JkIl19XQogICAgICAgIGluYm91bmQucG9wKCJy
ZWFsbSIsIE5vbmUpCiAgICAgICAgdGFyZ2V0ID0gQ09ORl9ESVIgLyBmIjMwX3NidXNlcl97cm93
WydpZCddfV9oeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIKICAgICAgICBleHBlY3RlZC5hZGQodGFy
Z2V0KQogICAgICAgIGF0b21pY193cml0ZSh0YXJnZXQsIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6
IFtpbmJvdW5kXX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIikKICAgICAg
ICBpZiB0dWljX2Jhc2UgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHR1aWNfaW5ib3VuZCA9IGNv
cHkuZGVlcGNvcHkodHVpY19iYXNlKQogICAgICAgICAgICB0dWljX2luYm91bmRbInRhZyJdID0g
ZiJzYi11c2VyLXR1aWMte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgICAg
IHR1aWNfaW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAgICAgICAgICAgIHR1aWNfaW5ib3VuZFsi
bGlzdGVuX3BvcnQiXSA9IHJvd1sidHVpY19wb3J0Il0KICAgICAgICAgICAgdHVpY19pbmJvdW5k
WyJ1c2VycyJdID0gW3sKICAgICAgICAgICAgICAgICJuYW1lIjogcm93WyJ1c2VybmFtZSJdLAog
ICAgICAgICAgICAgICAgInV1aWQiOiB0dWljX3V1aWQocm93KSwKICAgICAgICAgICAgICAgICJw
YXNzd29yZCI6IHJvd1sicGFzc3dvcmQiXSwKICAgICAgICAgICAgfV0KICAgICAgICAgICAgdHVp
Y190YXJnZXQgPSBDT05GX0RJUiAvIGYiMzFfc2J1c2VyX3tyb3dbJ2lkJ119X3R1aWNfaW5ib3Vu
ZHMuanNvbiIKICAgICAgICAgICAgZXhwZWN0ZWQuYWRkKHR1aWNfdGFyZ2V0KQogICAgICAgICAg
ICBhdG9taWNfd3JpdGUoCiAgICAgICAgICAgICAgICB0dWljX3RhcmdldCwKICAgICAgICAgICAg
ICAgIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6IFt0dWljX2luYm91bmRdfSwgZW5zdXJlX2FzY2lp
PUZhbHNlLCBpbmRlbnQ9MikgKyAiXG4iLAogICAgICAgICAgICApCiAgICBmb3IgcGF0dGVybiBp
biBNQU5BR0VEX0NPTkZfR0xPQlM6CiAgICAgICAgZm9yIHBhdGggaW4gQ09ORl9ESVIuZ2xvYihw
YXR0ZXJuKToKICAgICAgICAgICAgaWYgcGF0aCBub3QgaW4gZXhwZWN0ZWQ6CiAgICAgICAgICAg
ICAgICBwYXRoLnVubGluayhtaXNzaW5nX29rPVRydWUpCgoKZGVmIGxvY2tfYmFzZV9pbmJvdW5k
KHByb3RvY29sOiBzdHIpIC0+IE5vbmU6CiAgICAiIiJNYWtlIGFuIG9yaWdpbmFsIHByb3RvY29s
IGluYm91bmQgYW4gaW50ZXJuYWwtb25seSB0ZW1wbGF0ZS4KCiAgICBUaGlzIGludmFsaWRhdGVz
IGNhY2hlZCBsZWdhY3kgcHVibGljIG5vZGVzOiB1c2VyLXNwZWNpZmljIGluYm91bmRzIGFyZQog
ICAgdGhlIG9ubHkgbWFuYWdlZCBwcm90b2NvbCBlbmRwb2ludHMgcmVhY2hhYmxlIGZyb20gdGhl
IEludGVybmV0LgogICAgIiIiCiAgICBpZiBwcm90b2NvbCA9PSAiaHlzdGVyaWEyIjoKICAgICAg
ICBwYXRoLCBpbmJvdW5kID0gZmluZF9iYXNlX2h5Ml9jb25maWcoKQogICAgZWxzZToKICAgICAg
ICByZXN1bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25maWcoKQogICAgICAgIGlmIHJlc3VsdCBpcyBO
b25lOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBwYXRoLCBpbmJvdW5kID0gcmVzdWx0CiAg
ICBpZiBpbmJvdW5kLmdldCgibGlzdGVuIikgPT0gIjEyNy4wLjAuMSI6CiAgICAgICAgcmV0dXJu
CiAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkK
ICAgIGZvciBjYW5kaWRhdGUgaW4gZGF0YS5nZXQoImluYm91bmRzIiwgW10pOgogICAgICAgIGlm
IGNhbmRpZGF0ZS5nZXQoInR5cGUiKSA9PSBwcm90b2NvbCBhbmQgY2FuZGlkYXRlLmdldCgidGFn
IikgPT0gaW5ib3VuZC5nZXQoInRhZyIpOgogICAgICAgICAgICBjYW5kaWRhdGVbImxpc3RlbiJd
ID0gIjEyNy4wLjAuMSIKICAgICAgICAgICAgYXRvbWljX3dyaXRlKHBhdGgsIGpzb24uZHVtcHMo
ZGF0YSwgZW5zdXJlX2FzY2lpPUZhbHNlLCBpbmRlbnQ9MikgKyAiXG4iKQogICAgICAgICAgICBy
ZXR1cm4KICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOazlemUgeWumuWfuuehgCB7cHJvdG9j
b2x9IOWFpeerme+8mntwYXRofSIpCgoKZGVmIGxvY2tfYmFzZV9oeTJfaW5ib3VuZCgpIC0+IE5v
bmU6CiAgICBsb2NrX2Jhc2VfaW5ib3VuZCgiaHlzdGVyaWEyIikKCgpkZWYgbG9ja19iYXNlX3R1
aWNfaW5ib3VuZCgpIC0+IE5vbmU6CiAgICBsb2NrX2Jhc2VfaW5ib3VuZCgidHVpYyIpCgoKZGVm
IGlzX3BvcnRfYXZhaWxhYmxlKHBvcnQ6IGludCkgLT4gYm9vbDoKICAgIHdpdGggc29ja2V0LnNv
Y2tldChzb2NrZXQuQUZfSU5FVDYsIHNvY2tldC5TT0NLX0RHUkFNKSBhcyBzb2NrOgogICAgICAg
IHRyeToKICAgICAgICAgICAgc29jay5zZXRzb2Nrb3B0KHNvY2tldC5JUFBST1RPX0lQVjYsIHNv
Y2tldC5JUFY2X1Y2T05MWSwgMCkKICAgICAgICAgICAgc29jay5iaW5kKCgiOjoiLCBwb3J0KSkK
ICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAg
ICAgcmV0dXJuIEZhbHNlCgoKZGVmIGFsbG9jYXRlX3BvcnQoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZhbHVlCiAgICAgICAgZm9yIHJvdyBp
biBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9ydCBGUk9NIHVzZXJzIikKICAgICAg
ICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUKICAgIH0KICAgIGZvciBwb3J0IGlu
IHJhbmdlKFBPUlRfTUlOLCBQT1JUX01BWCArIDEpOgogICAgICAgIGlmIHBvcnQgbm90IGluIHVz
ZWQgYW5kIGlzX3BvcnRfYXZhaWxhYmxlKHBvcnQpOgogICAgICAgICAgICByZXR1cm4gcG9ydAog
ICAgcmFpc2UgTWFuYWdlckVycm9yKGYie1BPUlRfTUlOfS17UE9SVF9NQVh9IOiMg+WbtOWGheay
oeacieWPr+eUqCBVRFAg56uv5Y+j44CCIikKCgpkZWYgYWxsb2NhdGVfdHVpY19wb3J0KGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgdXNlZCA9IHsKICAgICAgICB2YWx1ZQog
ICAgICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgcG9ydCx0dWljX3BvcnQgRlJP
TSB1c2VycyIpCiAgICAgICAgZm9yIHZhbHVlIGluIHJvdwogICAgICAgIGlmIHZhbHVlCiAgICB9
CiAgICBmb3IgcG9ydCBpbiByYW5nZShUVUlDX1BPUlRfTUlOLCBUVUlDX1BPUlRfTUFYICsgMSk6
CiAgICAgICAgaWYgcG9ydCBub3QgaW4gdXNlZCBhbmQgaXNfcG9ydF9hdmFpbGFibGUocG9ydCk6
CiAgICAgICAgICAgIHJldHVybiBwb3J0CiAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJ7VFVJQ19Q
T1JUX01JTn0te1RVSUNfUE9SVF9NQVh9IOiMg+WbtOWGheayoeacieWPr+eUqCBUVUlDIFVEUCDn
q6/lj6PjgIIiKQoKCmRlZiBlbnN1cmVfdHVpY19wb3J0cyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24pIC0+IGJvb2w6CiAgICAiIiJBbGxvY2F0ZSBUVUlDIHBvcnRzIGxhemlseSBzbyBleGlzdGlu
ZyBIeXN0ZXJpYTItb25seSBkYXRhYmFzZXMgbWlncmF0ZSBzYWZlbHkuIiIiCiAgICBpZiBmaW5k
X2Jhc2VfdHVpY19jb25maWcoKSBpcyBOb25lOgogICAgICAgIHJldHVybiBGYWxzZQogICAgY2hh
bmdlZCA9IEZhbHNlCiAgICBmb3Igcm93IGluIGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1
c2VycyBXSEVSRSB0dWljX3BvcnQ9MCBPUkRFUiBCWSBpZCIpLmZldGNoYWxsKCk6CiAgICAgICAg
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCB0dWljX3BvcnQ9Pyx1
cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgIChhbGxvY2F0ZV90dWljX3BvcnQo
Y29ubiksIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAgICApCiAgICAgICAgY2hhbmdlZCA9
IFRydWUKICAgIGlmIGNoYW5nZWQ6CiAgICAgICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIFRy
dWUKCgpkZWYgdXNlcl9wb3J0cyhyb3c6IHNxbGl0ZTMuUm93LCAqLCBpbmNsdWRlX3N0YWxlX3R1
aWM6IGJvb2wgPSBGYWxzZSkgLT4gbGlzdFtpbnRdOgogICAgcG9ydHMgPSBbcm93WyJwb3J0Il1d
CiAgICBpZiByb3dbInR1aWNfcG9ydCJdIGFuZCAoaW5jbHVkZV9zdGFsZV90dWljIG9yIGZpbmRf
YmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lKToKICAgICAgICBwb3J0cy5hcHBlbmQocm93
WyJ0dWljX3BvcnQiXSkKICAgIHJldHVybiBwb3J0cwoKCmRlZiBmaXJld2FsbF9iYWNrZW5kKCkg
LT4gc3RyOgogICAgaWYgY29tbWFuZF9leGlzdHMoInVmdyIpOgogICAgICAgIHJlc3VsdCA9IHJ1
bihbInVmdyIsICJzdGF0dXMiXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgICAgICBp
ZiByZS5zZWFyY2gociJeU3RhdHVzOlxzK2FjdGl2ZSIsIHJlc3VsdC5zdGRvdXQsIHJlLk1VTFRJ
TElORSB8IHJlLklHTk9SRUNBU0UpOgogICAgICAgICAgICByZXR1cm4gInVmdyIKICAgIGlmIGNv
bW1hbmRfZXhpc3RzKCJmaXJld2FsbC1jbWQiKToKICAgICAgICByZXN1bHQgPSBydW4oWyJmaXJl
d2FsbC1jbWQiLCAiLS1zdGF0ZSJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAg
IGlmIHJlc3VsdC5yZXR1cm5jb2RlID09IDA6CiAgICAgICAgICAgIHJldHVybiAiZmlyZXdhbGxk
IgogICAgcmV0dXJuICJpcHRhYmxlcyIKCgpkZWYgZmlyZXdhbGxfb3Blbihwb3J0OiBpbnQpIC0+
IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgYmFja2VuZCA9IGZpcmV3
YWxsX2JhY2tlbmQoKQogICAgaWYgYmFja2VuZCA9PSAidWZ3IjoKICAgICAgICBydW4oWyJ1Znci
LCAiYWxsb3ciLCBmIntwb3J0fS91ZHAiLCAiY29tbWVudCIsIGYiU2luZy1ib3ggbXVsdGktdXNl
ciB7cG9ydH0iXSwgY2hlY2s9RmFsc2UpCiAgICBlbGlmIGJhY2tlbmQgPT0gImZpcmV3YWxsZCI6
CiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tem9uZT1wdWJsaWMiLCBmIi0tYWRkLXBv
cnQ9e3BvcnR9L3VkcCIsICItLXBlcm1hbmVudCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBydW4o
WyJmaXJld2FsbC1jbWQiLCAiLS1yZWxvYWQiXSwgY2hlY2s9RmFsc2UpCiAgICBlbHNlOgogICAg
ICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgICAgIGlm
IG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
ICAgICAgIGNvbW1lbnQgPSBmIlNpbmctYm94IG11bHRpLXVzZXIge3BvcnR9IgogICAgICAgICAg
ICBydWxlID0gWyJJTlBVVCIsICItcCIsICJ1ZHAiLCAiLS1kcG9ydCIsIHN0cihwb3J0KSwgIi1t
IiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgY29tbWVudCwgIi1qIiwgIkFDQ0VQVCJdCiAgICAg
ICAgICAgIGlmIHJ1bihbdG9vbCwgIi1DIiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkucmV0dXJuY29k
ZSAhPSAwOgogICAgICAgICAgICAgICAgcnVuKFt0b29sLCAiLUEiLCAqcnVsZV0sIGNoZWNrPUZh
bHNlKQoKCmRlZiBmaXJld2FsbF9jbG9zZShwb3J0OiBpbnQpIC0+IE5vbmU6CiAgICBpZiBEUllf
UlVOOgogICAgICAgIHJldHVybgogICAgYmFja2VuZCA9IGZpcmV3YWxsX2JhY2tlbmQoKQogICAg
aWYgYmFja2VuZCA9PSAidWZ3IjoKICAgICAgICBydW4oWyJ1ZnciLCAiLS1mb3JjZSIsICJkZWxl
dGUiLCAiYWxsb3ciLCBmIntwb3J0fS91ZHAiXSwgY2hlY2s9RmFsc2UpCiAgICBlbGlmIGJhY2tl
bmQgPT0gImZpcmV3YWxsZCI6CiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tem9uZT1w
dWJsaWMiLCBmIi0tcmVtb3ZlLXBvcnQ9e3BvcnR9L3VkcCIsICItLXBlcm1hbmVudCJdLCBjaGVj
az1GYWxzZSkKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS1yZWxvYWQiXSwgY2hlY2s9
RmFsc2UpCiAgICBlbHNlOgogICAgICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFi
bGVzIik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvbW1lbnQgPSBmIlNpbmctYm94IG11bHRpLXVz
ZXIge3BvcnR9IgogICAgICAgICAgICBydWxlID0gWyJJTlBVVCIsICItcCIsICJ1ZHAiLCAiLS1k
cG9ydCIsIHN0cihwb3J0KSwgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgY29tbWVudCwg
Ii1qIiwgIkFDQ0VQVCJdCiAgICAgICAgICAgIHdoaWxlIHJ1bihbdG9vbCwgIi1DIiwgKnJ1bGVd
LCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSA9PSAwOgogICAgICAgICAgICAgICAgcnVuKFt0b29s
LCAiLUQiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKQoKCmRlZiBlbnN1cmVfY2hhaW4odG9vbDogc3Ry
LCBjaGFpbjogc3RyLCBob29rOiBzdHIpIC0+IE5vbmU6CiAgICBpZiBub3QgY29tbWFuZF9leGlz
dHModG9vbCk6CiAgICAgICAgcmV0dXJuCiAgICBpZiBydW4oW3Rvb2wsICItbkwiLCBjaGFpbl0s
IGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcnVuKFt0b29sLCAiLU4iLCBj
aGFpbl0pCiAgICBpZiBydW4oW3Rvb2wsICItQyIsIGhvb2ssICItaiIsIGNoYWluXSwgY2hlY2s9
RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICBydW4oW3Rvb2wsICItSSIsIGhvb2ssICIx
IiwgIi1qIiwgY2hhaW5dKQogICAgcnVuKFt0b29sLCAiLUYiLCBjaGFpbl0pCgoKZGVmIHN5bmNf
Y291bnRlcl9ydWxlcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IE5vbmU6CiAgICB1c2Vy
cyA9IGFjdGl2ZV91c2Vycyhjb25uKQogICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0
YWJsZXMiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAg
IGNvbnRpbnVlCiAgICAgICAgZW5zdXJlX2NoYWluKHRvb2wsIENPVU5URVJfSU4sICJJTlBVVCIp
CiAgICAgICAgZW5zdXJlX2NoYWluKHRvb2wsIENPVU5URVJfT1VULCAiT1VUUFVUIikKICAgICAg
ICBmb3Igcm93IGluIHVzZXJzOgogICAgICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRzKHJv
dyk6CiAgICAgICAgICAgICAgICBydW4oWwogICAgICAgICAgICAgICAgICAgIHRvb2wsICItQSIs
IENPVU5URVJfSU4sICItcCIsICJ1ZHAiLCAiLS1kcG9ydCIsIHN0cihwb3J0KSwKICAgICAgICAg
ICAgICAgICAgICAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBmIntDT1VOVEVSX1BSRUZJ
WH06e3Jvd1snaWQnXX06dXAiLCAiLWoiLCAiUkVUVVJOIiwKICAgICAgICAgICAgICAgIF0pCiAg
ICAgICAgICAgICAgICBydW4oWwogICAgICAgICAgICAgICAgICAgIHRvb2wsICItQSIsIENPVU5U
RVJfT1VULCAiLXAiLCAidWRwIiwgIi0tc3BvcnQiLCBzdHIocG9ydCksCiAgICAgICAgICAgICAg
ICAgICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgZiJ7Q09VTlRFUl9QUkVGSVh9Onty
b3dbJ2lkJ119OmRvd24iLCAiLWoiLCAiUkVUVVJOIiwKICAgICAgICAgICAgICAgIF0pCiAgICBj
b25uLmV4ZWN1dGUoIlVQREFURSB1c2VycyBTRVQgbGFzdF91cGxvYWRfY291bnRlcj0wLCBsYXN0
X2Rvd25sb2FkX2NvdW50ZXI9MCBXSEVSRSBlbmFibGVkPTEiKQogICAgY29ubi5jb21taXQoKQoK
CmRlZiByZW1vdmVfY291bnRlcl9ydWxlcygpIC0+IE5vbmU6CiAgICBmb3IgdG9vbCBpbiAoImlw
dGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29s
KToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBmb3IgaG9vaywgY2hhaW4gaW4gKCgiSU5Q
VVQiLCBDT1VOVEVSX0lOKSwgKCJPVVRQVVQiLCBDT1VOVEVSX09VVCkpOgogICAgICAgICAgICB3
aGlsZSBydW4oW3Rvb2wsICItQyIsIGhvb2ssICItaiIsIGNoYWluXSwgY2hlY2s9RmFsc2UpLnJl
dHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1EIiwgaG9vaywgIi1q
IiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVuKFt0b29sLCAiLUYiLCBjaGFp
bl0sIGNoZWNrPUZhbHNlKQogICAgICAgICAgICBydW4oW3Rvb2wsICItWCIsIGNoYWluXSwgY2hl
Y2s9RmFsc2UpCgoKZGVmIHJlYWRfY291bnRlcnMoKSAtPiB0dXBsZVtkaWN0W2ludCwgZGljdFtz
dHIsIGludF1dLCBzZXRbdHVwbGVbaW50LCBzdHJdXV06CiAgICBnbG9iYWwgX2xhc3RfZmFtaWx5
X2NvdW50ZXJzCiAgICB0b3RhbHM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQogICAg
ZmFtaWx5X3RvdGFsczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSA9IHt9CiAgICBzZWVuOiBz
ZXRbdHVwbGVbaW50LCBzdHJdXSA9IHNldCgpCiAgICBwYXR0ZXJuID0gcmUuY29tcGlsZShyIl5c
W1swLTldKzooWzAtOV0rKVxdLiotLWNvbW1lbnRccytcIj9TQlU6KFswLTldKyk6KHVwfGRvd24p
XCI/IikKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMtc2F2ZSIsICJpcDZ0YWJsZXMtc2F2ZSIp
OgogICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGlu
dWUKICAgICAgICBmYW1pbHkgPSAidjQiIGlmIHRvb2wgPT0gImlwdGFibGVzLXNhdmUiIGVsc2Ug
InY2IgogICAgICAgIHJlc3VsdCA9IHJ1bihbdG9vbCwgIi1jIiwgIi10IiwgImZpbHRlciJdLCBj
aGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGZvciBsaW5lIGluIHJlc3VsdC5zdGRv
dXQuc3BsaXRsaW5lcygpOgogICAgICAgICAgICBtYXRjaCA9IHBhdHRlcm4uc2VhcmNoKGxpbmUp
CiAgICAgICAgICAgIGlmIG5vdCBtYXRjaDoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
ICAgICAgIGNvdW50LCB1c2VyX2lkLCBkaXJlY3Rpb24gPSBpbnQobWF0Y2guZ3JvdXAoMSkpLCBp
bnQobWF0Y2guZ3JvdXAoMikpLCBtYXRjaC5ncm91cCgzKQogICAgICAgICAgICB0b3RhbHMuc2V0
ZGVmYXVsdCh1c2VyX2lkLCB7InVwIjogMCwgImRvd24iOiAwfSlbZGlyZWN0aW9uXSArPSBjb3Vu
dAogICAgICAgICAgICBmYW1pbHlfdG90YWxzLnNldGRlZmF1bHQodXNlcl9pZCwgeyJ2NCI6IDAs
ICJ2NiI6IDB9KVtmYW1pbHldICs9IGNvdW50CiAgICAgICAgICAgIHNlZW4uYWRkKCh1c2VyX2lk
LCBkaXJlY3Rpb24pKQogICAgX2xhc3RfZmFtaWx5X2NvdW50ZXJzID0gZmFtaWx5X3RvdGFscwog
ICAgcmV0dXJuIHRvdGFscywgc2VlbgoKCmRlZiB1cGRhdGVfYWNjZXNzX3N0YWNrcygKICAgIGZh
bWlseV9jb3VudGVyczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSwKICAgIHVzZXJfaWRzOiBs
aXN0W2ludF0sCiAgICBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUsCikgLT4gTm9uZToKICAgIG1v
bWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9m
ZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRTCiAgICBmb3IgdWlkIGluIHVzZXJfaWRz
OgogICAgICAgIGN1ciA9IGZhbWlseV9jb3VudGVycy5nZXQodWlkLCB7InY0IjogMCwgInY2Ijog
MH0pCiAgICAgICAgY3VyX3Y0ID0gaW50KGN1ci5nZXQoInY0IiwgMCkpCiAgICAgICAgY3VyX3Y2
ID0gaW50KGN1ci5nZXQoInY2IiwgMCkpCiAgICAgICAgcHJldiA9IF9zdGFja19wcmV2X2NvdW50
ZXJzLmdldCh1aWQpCiAgICAgICAgaWYgcHJldiBpcyBub3QgTm9uZToKICAgICAgICAgICAgZHY0
ID0gY3VyX3Y0IC0gcHJldlsidjQiXSBpZiBjdXJfdjQgPj0gcHJldlsidjQiXSBlbHNlIGN1cl92
NAogICAgICAgICAgICBkdjYgPSBjdXJfdjYgLSBwcmV2WyJ2NiJdIGlmIGN1cl92NiA+PSBwcmV2
WyJ2NiJdIGVsc2UgY3VyX3Y2CiAgICAgICAgZWxzZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0
CiAgICAgICAgICAgIGR2NiA9IGN1cl92NgogICAgICAgIF9zdGFja19wcmV2X2NvdW50ZXJzW3Vp
ZF0gPSB7InY0IjogY3VyX3Y0LCAidjYiOiBjdXJfdjZ9CiAgICAgICAgZW50cmllcyA9IFtpdGVt
IGZvciBpdGVtIGluIF9zdGFja193aW5kb3cuZ2V0KHVpZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0
b2ZmXQogICAgICAgIGlmIGR2NCA+IDAgb3IgZHY2ID4gMDoKICAgICAgICAgICAgZW50cmllcy5h
cHBlbmQoKG1vbWVudCwgZHY0LCBkdjYpKQogICAgICAgIF9zdGFja193aW5kb3dbdWlkXSA9IGVu
dHJpZXMKICAgICAgICBzdW1fdjQgPSBzdW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQog
ICAgICAgIHN1bV92NiA9IHN1bShpdGVtWzJdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICAgICAg
aWYgc3VtX3Y0ID4gMCBhbmQgc3VtX3Y2ID4gMDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0
YWNrW3VpZF0gPSAiZHVhbCIKICAgICAgICBlbGlmIHN1bV92NiA+IDA6CiAgICAgICAgICAgIF9s
YXN0X2FjY2Vzc19zdGFja1t1aWRdID0gImlwdjYiCiAgICAgICAgZWxpZiBzdW1fdjQgPiAwOgog
ICAgICAgICAgICBfbGFzdF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJpcHY0IgoKCmRlZiBnZXRfdXNl
cl9hY2Nlc3Nfc3RhY2sodXNlcl9pZDogaW50LCBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUpIC0+
IHR1cGxlW3N0ciwgc3RyXToKICAgIG1vbWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlz
IE5vbmUgZWxzZSBub3cKICAgIGN1dG9mZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRT
CiAgICBlbnRyaWVzID0gW2l0ZW0gZm9yIGl0ZW0gaW4gX3N0YWNrX3dpbmRvdy5nZXQodXNlcl9p
ZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0b2ZmXQogICAgaWYgdXNlcl9pZCBpbiBfc3RhY2tfd2lu
ZG93OgogICAgICAgIF9zdGFja193aW5kb3dbdXNlcl9pZF0gPSBlbnRyaWVzCiAgICBzdW1fdjQg
PSBzdW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAgc3VtX3Y2ID0gc3VtKGl0ZW1b
Ml0gZm9yIGl0ZW0gaW4gZW50cmllcykKICAgIGlmIHN1bV92NCA+IDAgYW5kIHN1bV92NiA+IDA6
CiAgICAgICAgc3RhY2sgPSAiZHVhbCIKICAgIGVsaWYgc3VtX3Y2ID4gMDoKICAgICAgICBzdGFj
ayA9ICJpcHY2IgogICAgZWxpZiBzdW1fdjQgPiAwOgogICAgICAgIHN0YWNrID0gImlwdjQiCiAg
ICBlbHNlOgogICAgICAgIHN0YWNrID0gImlkbGUiCiAgICByZXR1cm4gc3RhY2ssIF9sYXN0X2Fj
Y2Vzc19zdGFjay5nZXQodXNlcl9pZCwgIiIpCgoKZGVmIHJvbGxvdmVyX21vbnRobHlfdXNhZ2Uo
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiB0dXBsZVtib29sLCBib29sXToKICAgICIiIlJl
c2V0IG1vbnRobHkgdXNhZ2Ugb25jZSB3aGVuIHRoZSBVVEMrOCBiaWxsaW5nIGN5Y2xlIGNoYW5n
ZXMuCgogICAgUmV0dXJucyAocm9sbGVkX292ZXIsIHVzZXJzX3N0YXRlX2NoYW5nZWQpLgogICAg
IiIiCiAgICBjdXJyZW50ID0gY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm4pCiAgICByb3cgPSBj
b25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoVFJBRkZJ
Q19NT05USF9NRVRBX0tFWSwpKS5mZXRjaG9uZSgpCiAgICBwcmV2aW91cyA9IHJvd1sidmFsdWUi
XSBpZiByb3cgaXMgbm90IE5vbmUgZWxzZSBjdXJyZW50CiAgICBpZiBwcmV2aW91cyA9PSBjdXJy
ZW50OgogICAgICAgIHJldHVybiBGYWxzZSwgRmFsc2UKICAgIHN0YW1wID0gbm93X2lzbygpCiAg
ICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBE
QVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9MCxkb3dubG9hZF9ieXRlcz0wLAogICAgICAgICAg
IGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0X2Rvd25sb2FkX2NvdW50ZXI9MCx1cGRhdGVkX2F0
PT8iIiIsCiAgICAgICAgKHN0YW1wLCksCiAgICApCiAgICAjIEF1dG8tcmVlbmFibGUgT05MWSBu
b24tYWRtaW4gdXNlcnMgZGlzYWJsZWQgZHVlIHRvIHF1b3RhIHdobyBhcmUgbm90IGV4cGlyZWQu
CiAgICBjdXJzb3IgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCBl
bmFibGVkPTEsIGRpc2FibGVkX3JlYXNvbj0nJywgdXBkYXRlZF9hdD0/CiAgICAgICAgICAgV0hF
UkUgaXNfYWRtaW49MCBBTkQgZW5hYmxlZD0wIEFORCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJwog
ICAgICAgICAgICAgQU5EIChleHBpcmVzX2F0PScnIE9SIGV4cGlyZXNfYXQ+PT8pIiIiLAogICAg
ICAgIChzdGFtcCwgdG9kYXkpLAogICAgKQogICAgcmVlbmFibGVkID0gY3Vyc29yLnJvd2NvdW50
ID4gMAogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1
ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VU
IHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwg
Y3VycmVudCksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMo
Y29ubikKICAgIHJldHVybiBUcnVlLCByZWVuYWJsZWQKCgpkZWYgZW5mb3JjZV91c2VyX3BvbGlj
aWVzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gdHVwbGVbYm9vbCwgbGlzdFtpbnRdXToK
ICAgICIiIkVuZm9yY2UgZXhwaXJ5IGFuZCBvdmVyLXF1b3RhIGF1dG8tZGlzYWJsZSBwb2xpY2ll
cyBvbiBub24tYWRtaW4gdXNlcnMuIiIiCiAgICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBh
dXRvX2Rpc2FibGUgPSBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uKQogICAgc3RhbXAgPSBu
b3dfaXNvKCkKICAgIGNoYW5nZWQgPSBGYWxzZQogICAgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRd
ID0gW10KICAgIGZvciByb3cgaW4gYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIGlmIHJvd1siaXNf
YWRtaW4iXSBvciBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
ICAgaWYgaXNfdXNlcl9leHBpcmVkKHJvdywgdG9kYXkpOgogICAgICAgICAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTAsIGRpc2FibGVk
X3JlYXNvbj0nZXhwaXJlZCcsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAg
ICAgIChzdGFtcCwgcm93WyJpZCJdKSwKICAgICAgICAgICAgKQogICAgICAgICAgICBjaGFuZ2Vk
ID0gVHJ1ZQogICAgICAgICAgICByZW1vdmVkX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdywg
aW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHVz
ZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAgICAg
aWYgYXV0b19kaXNhYmxlIGFuZCByb3dbInF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49IHJv
d1sicXVvdGFfYnl0ZXMiXToKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAg
ICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0wLCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJywg
dXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgKHN0YW1wLCByb3dbImlk
Il0pLAogICAgICAgICAgICApCiAgICAgICAgICAgIGNoYW5nZWQgPSBUcnVlCiAgICAgICAgICAg
IHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHVzZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9
VHJ1ZSkpCiAgICBpZiBjaGFuZ2VkOgogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiBj
aGFuZ2VkLCByZW1vdmVkX3BvcnRzCgoKZGVmIG1heWJlX3JlY292ZXJfdXNlcihjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIHJvdzogc3FsaXRlMy5Sb3cpIC0+IGJvb2w6CiAgICAiIiJBdXRvLXJl
ZW5hYmxlIGEgdXNlciBkaXNhYmxlZCBieSBxdW90YS9leHBpcnkgb25jZSB0aGUgYmxvY2tpbmcg
Y29uZGl0aW9uIGlzIHJlc29sdmVkLiIiIgogICAgaWYgcm93WyJpc19hZG1pbiJdIG9yIHJvd1si
ZW5hYmxlZCJdOgogICAgICAgIHJldHVybiBGYWxzZQogICAgcmVhc29uID0gcm93WyJkaXNhYmxl
ZF9yZWFzb24iXQogICAgaWYgcmVhc29uIG5vdCBpbiB7InF1b3RhIiwgImV4cGlyZWQifToKICAg
ICAgICByZXR1cm4gRmFsc2UKICAgIGlmIGlzX3VzZXJfZXhwaXJlZChyb3cpOgogICAgICAgIHJl
dHVybiBGYWxzZQogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2Fk
X2J5dGVzIl0KICAgIG92ZXJfcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2Vk
ID49IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgaWYgcmVhc29uID09ICJxdW90YSIgYW5kIG92ZXJf
cXVvdGE6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiByZWFzb24gPT0gImV4cGlyZWQiIGFu
ZCBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uKSBhbmQgb3Zlcl9xdW90YToKICAgICAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRpc2FibGVkX3JlYXNv
bj0ncXVvdGEnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgIChub3dfaXNv
KCksIHJvd1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICBy
ZXR1cm4gRmFsc2UKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBl
bmFibGVkPTEsIGRpc2FibGVkX3JlYXNvbj0nJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAog
ICAgICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAg
ICByZXR1cm4gVHJ1ZQoKCmRlZiBjb2xsZWN0X3VzYWdlKAogICAgY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCAqLCByZW5kZXI6IGJvb2wgPSBUcnVlLCBlbmZvcmNlX3BvbGljeTogYm9vbCA9IFRy
dWUKKSAtPiBOb25lOgogICAgc3RhdGVfY2hhbmdlZCA9IEZhbHNlCiAgICByZW1vdmVkX3BvcnRz
OiBsaXN0W2ludF0gPSBbXQogICAgaWYgZW5mb3JjZV9wb2xpY3k6CiAgICAgICAgX3JvbGxlZF9v
dmVyLCByZWVuYWJsZWQgPSByb2xsb3Zlcl9tb250aGx5X3VzYWdlKGNvbm4pCiAgICAgICAgaWYg
cmVlbmFibGVkOgogICAgICAgICAgICBzdGF0ZV9jaGFuZ2VkID0gVHJ1ZQogICAgY291bnRlcnMs
IHNlZW4gPSByZWFkX2NvdW50ZXJzKCkKICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAg
ICB1cGRhdGVfYWNjZXNzX3N0YWNrcyhfbGFzdF9mYW1pbHlfY291bnRlcnMsIFtpbnQocm93WyJp
ZCJdKSBmb3Igcm93IGluIHVzZXJzXSkKICAgIHdyb3RlX3VzYWdlID0gRmFsc2UKICAgIHRvZGF5
X2NuID0gdG9kYXlfY25fc3RyKCkKICAgIGZvciByb3cgaW4gdXNlcnM6CiAgICAgICAgY3VycmVu
dCA9IGNvdW50ZXJzLmdldChyb3dbImlkIl0sIHsidXAiOiAwLCAiZG93biI6IDB9KQogICAgICAg
IG9sZF91cCA9IHJvd1sibGFzdF91cGxvYWRfY291bnRlciJdCiAgICAgICAgb2xkX2Rvd24gPSBy
b3dbImxhc3RfZG93bmxvYWRfY291bnRlciJdCiAgICAgICAgZGVsdGFfdXAgPSBjdXJyZW50WyJ1
cCJdIC0gb2xkX3VwIGlmIGN1cnJlbnRbInVwIl0gPj0gb2xkX3VwIGVsc2UgY3VycmVudFsidXAi
XQogICAgICAgIGRlbHRhX2Rvd24gPSBjdXJyZW50WyJkb3duIl0gLSBvbGRfZG93biBpZiBjdXJy
ZW50WyJkb3duIl0gPj0gb2xkX2Rvd24gZWxzZSBjdXJyZW50WyJkb3duIl0KICAgICAgICBpZiBk
ZWx0YV91cCA9PSAwIGFuZCBkZWx0YV9kb3duID09IDAgYW5kIGN1cnJlbnRbInVwIl0gPT0gb2xk
X3VwIGFuZCBjdXJyZW50WyJkb3duIl0gPT0gb2xkX2Rvd246CiAgICAgICAgICAgIGNvbnRpbnVl
CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVw
bG9hZF9ieXRlcz11cGxvYWRfYnl0ZXMrPywgZG93bmxvYWRfYnl0ZXM9ZG93bmxvYWRfYnl0ZXMr
PywKICAgICAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlcj0/LCBsYXN0X2Rvd25sb2FkX2Nv
dW50ZXI9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iIiIsCiAgICAgICAgICAgIChkZWx0YV91
cCwgZGVsdGFfZG93biwgY3VycmVudFsidXAiXSwgY3VycmVudFsiZG93biJdLCBub3dfaXNvKCks
IHJvd1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGlmIGRlbHRhX3VwID4gMCBvciBkZWx0YV9k
b3duID4gMDoKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIiIiSU5T
RVJUIElOVE8gZGFpbHlfdXNhZ2UoZGF5LCB1c2VyX2lkLCB1cGxvYWRfYnl0ZXMsIGRvd25sb2Fk
X2J5dGVzKQogICAgICAgICAgICAgICAgICAgVkFMVUVTICg/LCA/LCA/LCA/KQogICAgICAgICAg
ICAgICAgICAgT04gQ09ORkxJQ1QoZGF5LCB1c2VyX2lkKSBETyBVUERBVEUgU0VUCiAgICAgICAg
ICAgICAgICAgICAgICAgdXBsb2FkX2J5dGVzID0gdXBsb2FkX2J5dGVzICsgZXhjbHVkZWQudXBs
b2FkX2J5dGVzLAogICAgICAgICAgICAgICAgICAgICAgIGRvd25sb2FkX2J5dGVzID0gZG93bmxv
YWRfYnl0ZXMgKyBleGNsdWRlZC5kb3dubG9hZF9ieXRlcyIiIiwKICAgICAgICAgICAgICAgICh0
b2RheV9jbiwgcm93WyJpZCJdLCBkZWx0YV91cCwgZGVsdGFfZG93biksCiAgICAgICAgICAgICkK
ICAgICAgICB3cm90ZV91c2FnZSA9IFRydWUKICAgIGlmIHdyb3RlX3VzYWdlOgogICAgICAgIGNv
bm4uY29tbWl0KCkKICAgIGlmIGVuZm9yY2VfcG9saWN5OgogICAgICAgIGN1dG9mZl9kYXkgPSAo
CiAgICAgICAgICAgIGR0LmRhdGUuZnJvbWlzb2Zvcm1hdCh0b2RheV9jbikgLSBkdC50aW1lZGVs
dGEoZGF5cz1EQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZUykKICAgICAgICApLmlzb2Zvcm1hdCgp
CiAgICAgICAgcHJ1bmVkID0gY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBkYWlseV91c2FnZSBX
SEVSRSBkYXkgPCA/IiwgKGN1dG9mZl9kYXksKSkKICAgICAgICBpZiBwcnVuZWQucm93Y291bnQg
PiAwOgogICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgZXhwZWN0ZWQgPSB7KHJvd1si
aWQiXSwgZGlyZWN0aW9uKSBmb3Igcm93IGluIHVzZXJzIGZvciBkaXJlY3Rpb24gaW4gKCJ1cCIs
ICJkb3duIil9CiAgICAgICAgaWYgbm90IGV4cGVjdGVkLmlzc3Vic2V0KHNlZW4pOgogICAgICAg
ICAgICBmb3Igcm93IGluIHVzZXJzOgogICAgICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9w
b3J0cyhyb3cpOgogICAgICAgICAgICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgICAg
ICAgICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICAgICAgcG9saWN5X2NoYW5nZWQsIHBv
bGljeV9yZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAg
aWYgcG9saWN5X2NoYW5nZWQ6CiAgICAgICAgICAgIHN0YXRlX2NoYW5nZWQgPSBUcnVlCiAgICAg
ICAgICAgIHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHBvbGljeV9yZW1vdmVkX3BvcnRzKQogICAgaWYg
c3RhdGVfY2hhbmdlZDoKICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9
cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgZWxpZiByZW5kZXIgYW5kIGFsbF91c2Vycyhjb25u
KToKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQoKCl9yZWxvYWRfbG9jYWwgPSB0
aHJlYWRpbmcubG9jYWwoKQpfcmVsb2FkX3RpbWVyX2xvY2sgPSB0aHJlYWRpbmcuTG9jaygpCl9y
ZWxvYWRfdGltZXI6IHRocmVhZGluZy5UaW1lciB8IE5vbmUgPSBOb25lCgoKZGVmIHJlbG9hZF9z
aW5nX2JveCgpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgaWYg
Y29tbWFuZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJlc3VsdCA9IHJ1bihbInN5c3Rl
bWN0bCIsICJyZWxvYWQiLCAic2luZy1ib3giXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgaWYgcmVz
dWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsic3lzdGVtY3RsIiwgInJlc3Rh
cnQiLCAic2luZy1ib3giXSkKICAgIGVsc2U6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsicmMtc2Vy
dmljZSIsICJzaW5nLWJveCIsICJyZWxvYWQiXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgaWYgcmVz
dWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsicmMtc2VydmljZSIsICJzaW5n
LWJveCIsICJyZXN0YXJ0Il0pCgoKZGVmIHNjaGVkdWxlX2RlZmVycmVkX3NpbmdfYm94X3JlbG9h
ZChkZWxheV9zZWNvbmRzOiBmbG9hdCA9IDAuMzUpIC0+IE5vbmU6CiAgICAiIiJSZWxvYWQgc2lu
Zy1ib3ggc2hvcnRseSBhZnRlciBIVFRQIHJlc3BvbnNlIGZpbmlzaGVzIGZsdXNoaW5nLgoKICAg
IFdoZW4gYW4gYWRtaW5pc3RyYXRvciBhY2Nlc3NlcyB0aGUgd2ViIGNvbnNvbGUgdGhyb3VnaCB0
aGUgVlBTJ3Mgb3duIHByb3h5LAogICAgcmVsb2FkaW5nIHNpbmctYm94IHN5bmNocm9ub3VzbHkg
aW5zaWRlIGEgd3JpdGUgaGFuZGxlciBkcm9wcyB0aGUgaW4tZmxpZ2h0CiAgICBIVFRQIHJlc3Bv
bnNlIGFuZCBjYXVzZXMgdGhlIGJyb3dzZXIvcHJveHkgdG8gdHJhbnNwYXJlbnRseSByZXBsYXkg
UE9TVC9ERUxFVEUKICAgIHJlcXVlc3RzIChtYW5pZmVzdGluZyBhcyBzcHVyaW91cyA0MDkvNDA0
IGVycm9ycykuCiAgICAiIiIKICAgIGdsb2JhbCBfcmVsb2FkX3RpbWVyCiAgICBpZiBEUllfUlVO
OgogICAgICAgIHJldHVybgoKICAgIGRlZiBfcnVuX3JlbG9hZCgpIC0+IE5vbmU6CiAgICAgICAg
Z2xvYmFsIF9yZWxvYWRfdGltZXIKICAgICAgICB3aXRoIF9yZWxvYWRfdGltZXJfbG9jazoKICAg
ICAgICAgICAgX3JlbG9hZF90aW1lciA9IE5vbmUKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdp
dGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgICAgICByZWxvYWRfc2luZ19ib3goKQogICAg
ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKCiAgICB3aXRoIF9yZWxvYWRf
dGltZXJfbG9jazoKICAgICAgICBpZiBfcmVsb2FkX3RpbWVyIGlzIG5vdCBOb25lOgogICAgICAg
ICAgICBfcmVsb2FkX3RpbWVyLmNhbmNlbCgpCiAgICAgICAgdGltZXIgPSB0aHJlYWRpbmcuVGlt
ZXIoZGVsYXlfc2Vjb25kcywgX3J1bl9yZWxvYWQpCiAgICAgICAgdGltZXIuZGFlbW9uID0gVHJ1
ZQogICAgICAgIF9yZWxvYWRfdGltZXIgPSB0aW1lcgogICAgICAgIHRpbWVyLnN0YXJ0KCkKCgpk
ZWYgdmFsaWRhdGVfYW5kX3JlbG9hZCgpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAg
IHJldHVybgogICAgcmVzdWx0ID0gcnVuKFtzdHIoU0lOR19CT1gpLCAiY2hlY2siLCAiLUMiLCBz
dHIoQ09ORl9ESVIpXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgIGlmIHJlc3VsdC5y
ZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYic2luZy1ib3gg6YWN
572u5qOA5p+l5aSx6LSl77yaXG57cmVzdWx0LnN0ZGVyci5zdHJpcCgpfSIpCiAgICBpZiBnZXRh
dHRyKF9yZWxvYWRfbG9jYWwsICJkZWZlciIsIEZhbHNlKToKICAgICAgICBfcmVsb2FkX2xvY2Fs
LnBlbmRpbmcgPSBUcnVlCiAgICAgICAgcmV0dXJuCiAgICByZWxvYWRfc2luZ19ib3goKQoKCmRl
ZiBhcHBseV9ydW50aW1lKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgcmVtb3ZlZF9wb3J0czog
bGlzdFtpbnRdIHwgTm9uZSA9IE5vbmUpIC0+IE5vbmU6CiAgICBlbnN1cmVfdHVpY19wb3J0cyhj
b25uKQogICAgcmVuZGVyX2luYm91bmRzKGNvbm4pCiAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhj
b25uKQogICAgdmFsaWRhdGVfYW5kX3JlbG9hZCgpCiAgICBmb3IgcG9ydCBpbiByZW1vdmVkX3Bv
cnRzIG9yIFtdOgogICAgICAgIGZpcmV3YWxsX2Nsb3NlKHBvcnQpCiAgICBmb3Igcm93IGluIGFj
dGl2ZV91c2Vycyhjb25uKToKICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRzKHJvdyk6CiAg
ICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25u
KQoKCmRlZiBnZXRfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHVzZXJuYW1lOiBzdHIp
IC0+IHNxbGl0ZTMuUm93OgogICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVz
ZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKQogICAgaWYgcm93
IGlzIE5vbmU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi55So5oi35LiN5a2Y5Zyo77ya
e3VzZXJuYW1lfSIpCiAgICByZXR1cm4gcm93CgoKZGVmIHVzZXJfbGluayhyb3c6IHNxbGl0ZTMu
Um93KSAtPiBzdHI6CiAgICByZXR1cm4gZiJ7c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCl9L3VzZXIv
e3Jvd1sndG9rZW4nXX0vY2xhc2gtY2FtcHVzLWZyZWUiCgoKQURNSU5fTE9HSU5fVFRMX1NFQ09O
RFMgPSAzMDAKQURNSU5fU0VTU0lPTl9UVExfU0VDT05EUyA9IDMwICogODY0MDAKQURNSU5fU0VT
U0lPTl9DT09LSUUgPSAic2JfYWRtaW5fc2Vzc2lvbiIKCgpkZWYgYWRtaW5fcGFnZV9saW5rKF9y
b3c6IHNxbGl0ZTMuUm93IHwgTm9uZSA9IE5vbmUpIC0+IHN0cjoKICAgIHJldHVybiBmIntzdWJz
Y3JpcHRpb25fYmFzZV91cmwoKX0vYWRtaW4iCgoKZGVmIGNyZWF0ZV9hZG1pbl9sb2dpbl90b2tl
bihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHR0bF9zZWNvbmRzOiBpbnQgPSBBRE1JTl9MT0dJ
Tl9UVExfU0VDT05EUykgLT4gc3RyOgogICAgbm93X3RzID0gaW50KHRpbWUudGltZSgpKQogICAg
Y29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9sb2dpbl90b2tlbnMgV0hFUkUgZXhwaXJl
c19hdCA8PSA/IiwgKG5vd190cywpKQogICAgdG9rZW4gPSBzZWNyZXRzLnRva2VuX2hleCgzMikK
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gYWRtaW5fbG9naW5fdG9rZW5z
KHRva2VuLCBleHBpcmVzX2F0LCBjcmVhdGVkX2F0KSBWQUxVRVMgKD8sID8sID8pIiwKICAgICAg
ICAodG9rZW4sIG5vd190cyArIHR0bF9zZWNvbmRzLCBub3dfaXNvKCkpLAogICAgKQogICAgY29u
bi5jb21taXQoKQogICAgcmV0dXJuIHRva2VuCgoKZGVmIGNvbnN1bWVfYWRtaW5fbG9naW5fdG9r
ZW4oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0b2tlbjogc3RyKSAtPiBzdHIgfCBOb25lOgog
ICAgaWYgbm90IFRPS0VOX1JFLmZ1bGxtYXRjaCh0b2tlbik6CiAgICAgICAgcmV0dXJuIE5vbmUK
ICAgIG5vd190cyA9IGludCh0aW1lLnRpbWUoKSkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZS
T00gYWRtaW5fbG9naW5fdG9rZW5zIFdIRVJFIGV4cGlyZXNfYXQgPD0gPyIsIChub3dfdHMsKSkK
ICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fc2Vzc2lvbnMgV0hFUkUgZXhwaXJl
c19hdCA8PSA/IiwgKG5vd190cywpKQogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJT
RUxFQ1QgdG9rZW4gRlJPTSBhZG1pbl9sb2dpbl90b2tlbnMgV0hFUkUgdG9rZW49PyBBTkQgZXhw
aXJlc19hdCA+ID8iLAogICAgICAgICh0b2tlbiwgbm93X3RzKSwKICAgICkuZmV0Y2hvbmUoKQog
ICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgIHJldHVybiBO
b25lCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVS
RSB0b2tlbj0/IiwgKHRva2VuLCkpCiAgICBzZXNzaW9uX2lkID0gc2VjcmV0cy50b2tlbl9oZXgo
MzIpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIGFkbWluX3Nlc3Npb25z
KHNlc3Npb25faWQsIGV4cGlyZXNfYXQsIGNyZWF0ZWRfYXQpIFZBTFVFUyAoPywgPywgPykiLAog
ICAgICAgIChzZXNzaW9uX2lkLCBub3dfdHMgKyBBRE1JTl9TRVNTSU9OX1RUTF9TRUNPTkRTLCBu
b3dfaXNvKCkpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIHNlc3Npb25faWQK
CgpkZWYgaXNfdmFsaWRfYWRtaW5fc2Vzc2lvbihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHNl
c3Npb25faWQ6IHN0cikgLT4gYm9vbDoKICAgIGlmIG5vdCBzZXNzaW9uX2lkIG9yIG5vdCBUT0tF
Tl9SRS5mdWxsbWF0Y2goc2Vzc2lvbl9pZCk6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBub3df
dHMgPSBpbnQodGltZS50aW1lKCkpCiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNF
TEVDVCAxIEZST00gYWRtaW5fc2Vzc2lvbnMgV0hFUkUgc2Vzc2lvbl9pZD0/IEFORCBleHBpcmVz
X2F0ID4gPyIsCiAgICAgICAgKHNlc3Npb25faWQsIG5vd190cyksCiAgICApLmZldGNob25lKCkK
ICAgIHJldHVybiByb3cgaXMgbm90IE5vbmUKCgpkZWYgcmV2b2tlX2FkbWluX3Nlc3Npb24oY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCBzZXNzaW9uX2lkOiBzdHIpIC0+IE5vbmU6CiAgICBpZiBz
ZXNzaW9uX2lkIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goc2Vzc2lvbl9pZCk6CiAgICAgICAgY29u
bi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9zZXNzaW9ucyBXSEVSRSBzZXNzaW9uX2lkPT8i
LCAoc2Vzc2lvbl9pZCwpKQogICAgICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgYWRtaW5fbG9naW5f
bGluayhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHN0cjoKICAgIHRva2VuID0gY3JlYXRl
X2FkbWluX2xvZ2luX3Rva2VuKGNvbm4pCiAgICByZXR1cm4gZiJ7c3Vic2NyaXB0aW9uX2Jhc2Vf
dXJsKCl9L2FkbWluL2xvZ2luL3t0b2tlbn0iCgoKZGVmIGNtZF9sb2dpbl91cmwoY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAg
cm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdXNlcm5hbWUgRlJPTSB1c2VycyBXSEVSRSBpc19h
ZG1pbj0xIE9SREVSIEJZIGlkIExJTUlUIDEiKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgTm9u
ZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWwmuacquWIm+W7uueuoeeQhuWRmOi0puWP
t++8jOivt+WFiOi/kOihjCBzYi11c2VyIGFkZCBhZG1pbiAw44CCIikKICAgIGxvZ2luX3VybCA9
IGFkbWluX2xvZ2luX2xpbmsoY29ubikKICAgIHByaW50KGYi5LiA5qyh5oCn55m75b2V6ZO+5o6l
77yINSDliIbpkp/lhoXmnInmlYjvvIzngrnlh7vkuIDmrKHljbPkvZzlup/vvInvvJp7bG9naW5f
dXJsfSIpCiAgICBwcmludChmIueZu+W9leaIkOWKn+WQjuWbuuWumuiuv+mXruWcsOWdgO+8iDMw
IOWkqeWFjeWvhu+8ie+8mnthZG1pbl9wYWdlX2xpbmsoKX0iKQoKCmRlZiBjbWRfaW5pdChjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6
CiAgICBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAgICBiYXNlX3Byb3h5X2xpbmVzKCkKICAgIHN1
YnNjcmlwdGlvbl9iYXNlX3VybCgpCiAgICBlbnN1cmVfdHVpY19wb3J0cyhjb25uKQogICAgbG9j
a19iYXNlX2h5Ml9pbmJvdW5kKCkKICAgIGxvY2tfYmFzZV90dWljX2luYm91bmQoKQogICAgaWYg
bm90IERSWV9SVU4gYW5kIG5vdCBjb21tYW5kX2V4aXN0cygiaXB0YWJsZXMtc2F2ZSIpOgogICAg
ICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5YiwIGlwdGFibGVzLXNhdmXvvIzml6Dms5Xo
v5vooYzmjInnlKjmiLfmtYHph4/nu5/orqHjgIIiKQogICAgVVNFUlNfRElSLm1rZGlyKHBhcmVu
dHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9kKFVTRVJTX0RJUiwgMG83MDApCiAg
ICBpZiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgcmVuZGVyX2luYm91bmRzKGNvbm4pCiAgICAg
ICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJz
KGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAg
ZmlyZXdhbGxfb3Blbihwb3J0KQogICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICB2YWxp
ZGF0ZV9hbmRfcmVsb2FkKCkKICAgIHByaW50KGYi5aSa55So5oi35pWw5o2u5bqT5bey5bCx57uq
77yae0RCX1BBVEh9IikKCgpkZWYgY21kX2FkZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFy
Z3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlmIG5vdCBVU0VSTkFNRV9SRS5m
dWxsbWF0Y2goYXJncy51c2VybmFtZSk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnlKjm
iLflkI3lj6rog73ljIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvliJLnur/lkozov57lrZfnrKbv
vIzplb/luqYgMS0zMuOAgiIpCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4pCiAgICBpc19hZG1pbiA9
IDEgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgQ09VTlQoKikgRlJPTSB1c2VycyIpLmZldGNob25l
KClbMF0gPT0gMCBlbHNlIDAKICAgIG5vdGUgPSBwYXJzZV9ub3RlKGdldGF0dHIoYXJncywgIm5v
dGUiLCAiIikpCiAgICBleHBpcmVzX2F0ID0gIiIgaWYgaXNfYWRtaW4gZWxzZSBwYXJzZV9leHBp
cmVzX2F0KGdldGF0dHIoYXJncywgImV4cGlyZXNfYXQiLCAiIikpCiAgICBzdWJfbW9kZSA9IHBh
cnNlX3N1Yl9tb2RlKGdldGF0dHIoYXJncywgInN1Yl9tb2RlIiwgImNhbXB1cyIpKQogICAgZW5h
YmxlZCA9IDAgaWYgKG5vdCBpc19hZG1pbiBhbmQgZXhwaXJlc19hdCBhbmQgdG9kYXlfY25fc3Ry
KCkgPiBleHBpcmVzX2F0KSBlbHNlIDEKICAgIGRpc2FibGVkX3JlYXNvbiA9ICJleHBpcmVkIiBp
ZiBlbmFibGVkID09IDAgZWxzZSAiIgogICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIHRyeToKICAg
ICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIklOU0VSVCBJTlRPIHVzZXJzCiAgICAg
ICAgICAgICAgICh1c2VybmFtZSxpc19hZG1pbix0b2tlbixwYXNzd29yZCxwb3J0LHF1b3RhX2J5
dGVzLGVuYWJsZWQsZGlzYWJsZWRfcmVhc29uLAogICAgICAgICAgICAgICAgbm90ZSxleHBpcmVz
X2F0LHN1Yl9tb2RlLGNyZWF0ZWRfYXQsdXBkYXRlZF9hdCkKICAgICAgICAgICAgICAgVkFMVUVT
ICg/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/KSIiIiwKICAgICAgICAgICAgKAogICAgICAgICAg
ICAgICAgYXJncy51c2VybmFtZSwKICAgICAgICAgICAgICAgIGlzX2FkbWluLAogICAgICAgICAg
ICAgICAgc2VjcmV0cy50b2tlbl9oZXgoMzIpLAogICAgICAgICAgICAgICAgc2VjcmV0cy50b2tl
bl9oZXgoMzIpLAogICAgICAgICAgICAgICAgYWxsb2NhdGVfcG9ydChjb25uKSwKICAgICAgICAg
ICAgICAgIHBhcnNlX3F1b3RhX2diKGFyZ3MucXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgZW5h
YmxlZCwKICAgICAgICAgICAgICAgIGRpc2FibGVkX3JlYXNvbiwKICAgICAgICAgICAgICAgIG5v
dGUsCiAgICAgICAgICAgICAgICBleHBpcmVzX2F0LAogICAgICAgICAgICAgICAgc3ViX21vZGUs
CiAgICAgICAgICAgICAgICBzdGFtcCwKICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAg
ICApLAogICAgICAgICkKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICBleGNlcHQgc3FsaXRlMy5J
bnRlZ3JpdHlFcnJvciBhcyBleGM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi55So5oi3
5bey5a2Y5Zyo5oiW6ZqP5py65Yet5o2u5Y+R55Sf5Yay56qB77yae2FyZ3MudXNlcm5hbWV9Iikg
ZnJvbSBleGMKICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIHJvdyA9IGdldF91c2VyKGNvbm4s
IGFyZ3MudXNlcm5hbWUpCiAgICBwcmludChmIueUqOaIt++8mntyb3dbJ3VzZXJuYW1lJ119ICh7
J+euoeeQhuWRmCcgaWYgcm93Wydpc19hZG1pbiddIGVsc2UgJ+aZrumAmueUqOaItyd9KSIpCiAg
ICBwcmludChmIkh5c3RlcmlhMiDnq6/lj6PvvJp7cm93Wydwb3J0J119L3VkcCIpCiAgICBpZiBy
b3dbInR1aWNfcG9ydCJdOgogICAgICAgIHByaW50KGYiVFVJQyDnq6/lj6PvvJp7cm93Wyd0dWlj
X3BvcnQnXX0vdWRwIikKICAgICAgICBwcmludChmIlRVSUMgVVVJRO+8mnt0dWljX3V1aWQocm93
KX0iKQogICAgcHJpbnQoZiLljY/orq7lr4bnoIHvvJp7cm93WydwYXNzd29yZCddfSIpCiAgICBw
cmludChmIumineW6pu+8mnsn5LiN6ZmQ6YePJyBpZiByb3dbJ3F1b3RhX2J5dGVzJ10gPT0gMCBl
bHNlIGZtdF9nYihyb3dbJ3F1b3RhX2J5dGVzJ10pfSIpCiAgICBwcmludChmIuiuoumYhe+8mnt1
c2VyX2xpbmsocm93KX0iKQogICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHByaW50KGYi
566h55CG572R6aG177yIMzDlpKnlhY3lr4blm7rlrprlnLDlnYDvvInvvJp7YWRtaW5fcGFnZV9s
aW5rKHJvdyl9IikKICAgICAgICBwcmludChmIummluasoeS4gOasoeaAp+eZu+W9lemTvuaOpe+8
iDXliIbpkp/mnInmlYjvvInvvJp7YWRtaW5fbG9naW5fbGluayhjb25uKX0iKQoKCmRlZiBwcmlu
dF91c2VyKHJvdzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVfc2VjcmV0OiBib29sID0gRmFsc2Up
IC0+IE5vbmU6CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRf
Ynl0ZXMiXQogICAgcXVvdGEgPSAi5LiN6ZmQ6YePIiBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0g
MCBlbHNlIGZtdF9nYihyb3dbInF1b3RhX2J5dGVzIl0pCiAgICByZW1haW5pbmcgPSAi5LiN6ZmQ
6YePIiBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMCBlbHNlIGZtdF9nYihtYXgocm93WyJxdW90
YV9ieXRlcyJdIC0gdXNlZCwgMCkpCiAgICBzdGF0ZSA9ICLlkK/nlKgiCiAgICBpZiBub3Qgcm93
WyJlbmFibGVkIl06CiAgICAgICAgc3RhdGUgPSAi5YGc55SoIgogICAgZWxpZiByb3dbInF1b3Rh
X2J5dGVzIl0gYW5kIHVzZWQgPj0gcm93WyJxdW90YV9ieXRlcyJdOgogICAgICAgIHN0YXRlID0g
IuW3sui2hemine+8iOS7heaPkOekuu+8iSIKICAgIHByb3RvY29sX3BvcnRzID0gZiJIeXN0ZXJp
YTIge3Jvd1sncG9ydCddfSIKICAgIGlmIHJvd1sidHVpY19wb3J0Il0gYW5kIGZpbmRfYmFzZV90
dWljX2NvbmZpZygpIGlzIG5vdCBOb25lOgogICAgICAgIHByb3RvY29sX3BvcnRzICs9IGYiIC8g
VFVJQyB7cm93Wyd0dWljX3BvcnQnXX0iCiAgICBwcmludCgKICAgICAgICBmIntyb3dbJ2lkJ106
PjN9ICB7cm93Wyd1c2VybmFtZSddOjwxNn0gIHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWlu
J10gZWxzZSAn55So5oi3Jzo8NH0gICIKICAgICAgICBmIntzdGF0ZTo8MTJ9ICDnq6/lj6Mge3By
b3RvY29sX3BvcnRzfSAg5LiK5LygIHtmbXRfZ2Iocm93Wyd1cGxvYWRfYnl0ZXMnXSl9ICAiCiAg
ICAgICAgZiLkuIvovb0ge2ZtdF9nYihyb3dbJ2Rvd25sb2FkX2J5dGVzJ10pfSAg5bey55SoIHtm
bXRfZ2IodXNlZCl9ICDlj6/nlKgge3JlbWFpbmluZ30gIOmZkOminSB7cXVvdGF9IgogICAgKQog
ICAgaWYgaW5jbHVkZV9zZWNyZXQ6CiAgICAgICAgcHJpbnQoZiIgICAgIOWNj+iuruWvhuegge+8
mntyb3dbJ3Bhc3N3b3JkJ119IikKICAgICAgICBpZiByb3dbInR1aWNfcG9ydCJdIGFuZCBmaW5k
X2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZToKICAgICAgICAgICAgcHJpbnQoZiIgICAg
IFRVSUMgVVVJRO+8mnt0dWljX3V1aWQocm93KX0iKQogICAgICAgIHByaW50KGYiICAgICDorqLp
mIXvvJp7dXNlcl9saW5rKHJvdyl9IikKICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAg
ICAgICAgIHByaW50KGYiICAgICDnrqHnkIbnvZHpobXvvIgzMOWkqeWFjeWvhuWbuuWumuWcsOWd
gO+8ie+8mnthZG1pbl9wYWdlX2xpbmsocm93KX0iKQogICAgICAgICAgICBwcmludCgiICAgICDo
jrflj5bkuIDmrKHmgKfnmbvlvZXpk77mjqXvvJpzYi11c2VyIGxvZ2luLXVybCIpCgoKZGVmIGNt
ZF9saXN0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFj
ZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAgIHJvd3MgPSBhbGxfdXNlcnMo
Y29ubikKICAgIGlmIG5vdCByb3dzOgogICAgICAgIHByaW50KCLov5jmsqHmnInnlKjmiLfjgILn
rKzkuIDkuKrliJvlu7rnmoTnlKjmiLflsIbmiJDkuLrnrqHnkIblkZjjgIIiKQogICAgICAgIHJl
dHVybgogICAgZm9yIHJvdyBpbiByb3dzOgogICAgICAgIHByaW50X3VzZXIocm93KQogICAgdG90
YWxfdXAgPSBzdW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3Rh
bF9kb3duID0gc3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICBw
cmludChmIuaAu+iuoe+8mueUqOaItyB7bGVuKHJvd3Mpfe+8jOS4iuS8oCB7Zm10X2diKHRvdGFs
X3VwKX3vvIzkuIvovb0ge2ZtdF9nYih0b3RhbF9kb3duKX3vvIzlt7LnlKgge2ZtdF9nYih0b3Rh
bF91cCArIHRvdGFsX2Rvd24pfSIpCgoKZGVmIGNtZF9zaG93KGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2Fn
ZShjb25uKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSwgaW5j
bHVkZV9zZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShj
b25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1l
KQogICAgcXVvdGFfYnl0ZXMgPSBwYXJzZV9xdW90YV9nYihhcmdzLnF1b3RhX2diKQogICAgY29u
bi5leGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIHF1b3RhX2J5dGVzPT8sdXBkYXRlZF9hdD0/IFdI
RVJFIGlkPT8iLCAocXVvdGFfYnl0ZXMsIG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAgIGNvbm4u
Y29tbWl0KCkKICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAg
aWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpOgogICAgICAgIGFwcGx5X3J1bnRp
bWUoY29ubikKICAgIGVsc2U6CiAgICAgICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRfcG9ydHMg
PSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoK
ICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRfcG9y
dHMgb3IgTm9uZSkKICAgICAgICBlbHNlOgogICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9u
cyhjb25uKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSkKCgpk
ZWYgY21kX3Jlc2V0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFt
ZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAg
ICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICIiIlVQREFURSB1c2VycyBTRVQgdXBsb2FkX2J5dGVzPTAsZG93bmxvYWRfYnl0ZXM9
MCwKICAgICAgICAgICBsYXN0X3VwbG9hZF9jb3VudGVyPTAsbGFzdF9kb3dubG9hZF9jb3VudGVy
PTAsdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iIiIsCiAgICAgICAgKG5vd19pc28oKSwgcm93WyJp
ZCJdKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25u
LCBhcmdzLnVzZXJuYW1lKQogICAgaWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQp
OgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIGVsc2U6CiAgICAgICAgc3luY19jb3Vu
dGVyX3J1bGVzKGNvbm4pCiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIHBy
aW50KGYi5bey5riF6Zu255So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoTkuIrkvKDlkozkuIvovb3n
tK/orqHmtYHph4/jgIIiKQoKCmRlZiBjbWRfdG9nZ2xlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlLCBlbmFibGVkOiBib29sKSAtPiBOb25lOgogICAg
Y29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25u
LCBhcmdzLnVzZXJuYW1lKQogICAgcmVhc29uID0gIiIgaWYgZW5hYmxlZCBlbHNlICJtYW51YWwi
CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0/LGRp
c2FibGVkX3JlYXNvbj0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAoMSBpZiBl
bmFibGVkIGVsc2UgMCwgcmVhc29uLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAgICBj
b25uLmNvbW1pdCgpCiAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9Tm9uZSBp
ZiBlbmFibGVkIGVsc2UgdXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkK
ICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDlt7J7J+WQr+eUqCcgaWYgZW5hYmxl
ZCBlbHNlICflgZznlKgnfeOAgiIpCgoKZGVmIGNtZF9kZWxldGUoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgYXJn
cy55ZXM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliKDpmaTnlKjmiLfkvJrkvb/lhbbl
h63mja7lkozorqLpmIXlpLHmlYjvvJvor7fov73liqAgLS15ZXMg56Gu6K6k44CCIikKICAgIGNv
bGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIoY29ubiwg
YXJncy51c2VybmFtZSkKICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICBzdWNjZXNzb3Ig
PSBjb25uLmV4ZWN1dGUoIlNFTEVDVCBpZCBGUk9NIHVzZXJzIFdIRVJFIGlkPD4/IE9SREVSIEJZ
IGlkIExJTUlUIDEiLCAocm93WyJpZCJdLCkpLmZldGNob25lKCkKICAgICAgICBpZiBzdWNjZXNz
b3IgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAg
ICJVUERBVEUgdXNlcnMgU0VUIGlzX2FkbWluPTEsZXhwaXJlc19hdD0nJyx1cGRhdGVkX2F0PT8g
V0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAobm93X2lzbygpLCBzdWNjZXNzb3JbImlkIl0p
LAogICAgICAgICAgICApCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIHVzZXJzIFdIRVJF
IGlkPT8iLCAocm93WyJpZCJdLCkpCiAgICBjb25uLmNvbW1pdCgpCiAgICBhcHBseV9ydW50aW1l
KGNvbm4sIHJlbW92ZWRfcG9ydHM9dXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1U
cnVlKSkKICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDlt7LliKDpmaTjgIIiKQoK
CmRlZiBjbWRfcm90YXRlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2Uu
TmFtZXNwYWNlLCBmaWVsZDogc3RyKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCBy
ZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAg
dmFsdWUgPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgIGNvbm4uZXhlY3V0ZShmIlVQREFURSB1
c2VycyBTRVQge2ZpZWxkfT0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwgKHZhbHVlLCBub3df
aXNvKCksIHJvd1siaWQiXSkpCiAgICBjb25uLmNvbW1pdCgpCiAgICBpZiBmaWVsZCA9PSAicGFz
c3dvcmQiOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgICAgICBwcmludChmIueUqOaI
tyB7YXJncy51c2VybmFtZX0g55qEIEh5c3RlcmlhMi9UVUlDIOWvhueggeW3sui9ruaNou+8jOaX
p+iKgueCueeri+WNs+WkseaViOOAgiIpCiAgICBlbHNlOgogICAgICAgIHJlbmRlcl9zdWJzY3Jp
cHRpb25zKGNvbm4pCiAgICAgICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOeahOiu
oumYheS7pOeJjOW3sui9ruaNou+8jOaXp+iuoumYhSBVUkwg56uL5Y2z5aSx5pWI44CCIikKICAg
IHByaW50X3VzZXIoZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSksIGluY2x1ZGVfc2VjcmV0
PVRydWUpCgoKZGVmIGNtZF9jb2xsZWN0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6
IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKCgpk
ZWYgY21kX3JlbmRlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5O
YW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkK
ICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIHByaW50KCLnlKjmiLfphY3nva7jgIHorqLpmIXj
gIHnq6/lj6PlkozorqHmlbDop4TliJnlt7Lph43mlrDnlJ/miJDjgIIiKQoKCmRlZiBjbWRfY2xl
YW51cChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2Up
IC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIGZvciBy
b3cgaW4gYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93
LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSk6CiAgICAgICAgICAgIGZpcmV3YWxsX2Nsb3NlKHBv
cnQpCiAgICByZW1vdmVfY291bnRlcl9ydWxlcygpCgoKZGVmIG1lYXN1cmVfc3BlZWRzKAogICAg
cm93czogbGlzdFtzcWxpdGUzLlJvd10sIG5vdzogZmxvYXQgfCBOb25lID0gTm9uZQopIC0+IHR1
cGxlW2ludCB8IE5vbmUsIGRpY3RbaW50LCBpbnQgfCBOb25lXV06CiAgICAiIiJCeXRlcyBwZXIg
c2Vjb25kIG9mIHVwbG9hZCBwbHVzIGRvd25sb2FkIHNpbmNlIHRoZSBwcmV2aW91cyBzYW1wbGUu
IiIiCiAgICBnbG9iYWwgX3NwZWVkX3NhbXBsZQogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMo
KSBpZiBub3cgaXMgTm9uZSBlbHNlIG5vdwogICAgY3VycmVudCA9IHsKICAgICAgICBpbnQocm93
WyJpZCJdKTogaW50KHJvd1sidXBsb2FkX2J5dGVzIl0pICsgaW50KHJvd1siZG93bmxvYWRfYnl0
ZXMiXSkgZm9yIHJvdyBpbiByb3dzCiAgICB9CiAgICBwZXJfdXNlcjogZGljdFtpbnQsIGludCB8
IE5vbmVdID0ge3VzZXJfaWQ6IE5vbmUgZm9yIHVzZXJfaWQgaW4gY3VycmVudH0KICAgIHRvdGFs
OiBpbnQgfCBOb25lID0gTm9uZQogICAgaWYgX3NwZWVkX3NhbXBsZSBpcyBub3QgTm9uZToKICAg
ICAgICBwcmV2aW91c19hdCwgcHJldmlvdXMgPSBfc3BlZWRfc2FtcGxlCiAgICAgICAgZWxhcHNl
ZCA9IG1vbWVudCAtIHByZXZpb3VzX2F0CiAgICAgICAgY29tbW9uID0gW3VzZXJfaWQgZm9yIHVz
ZXJfaWQgaW4gY3VycmVudCBpZiB1c2VyX2lkIGluIHByZXZpb3VzXQogICAgICAgIGlmIGVsYXBz
ZWQgPj0gMC4yIGFuZCBjb21tb246CiAgICAgICAgICAgIGRlbHRhcyA9IFttYXgoMCwgY3VycmVu
dFt1c2VyX2lkXSAtIHByZXZpb3VzW3VzZXJfaWRdKSBmb3IgdXNlcl9pZCBpbiBjb21tb25dCiAg
ICAgICAgICAgIHRvdGFsID0gaW50KHN1bShkZWx0YXMpIC8gZWxhcHNlZCkKICAgICAgICAgICAg
Zm9yIHVzZXJfaWQsIGRlbHRhIGluIHppcChjb21tb24sIGRlbHRhcyk6CiAgICAgICAgICAgICAg
ICBwZXJfdXNlclt1c2VyX2lkXSA9IGludChkZWx0YSAvIGVsYXBzZWQpCiAgICBfc3BlZWRfc2Ft
cGxlID0gKG1vbWVudCwgY3VycmVudCkKICAgIHJldHVybiB0b3RhbCwgcGVyX3VzZXIKCgpkZWYg
cmVhZF9zaW5nX2JveF9zdGF0dXMoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIERSWV9S
VU46CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogImRyeS1ydW4iLCAidXB0aW1lX3Nl
Y29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBpZiBub3QgY29tbWFuZF9leGlz
dHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1bmtub3du
IiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgcmVzdWx0
ID0gcnVuKAogICAgICAgIFsKICAgICAgICAgICAgInN5c3RlbWN0bCIsCiAgICAgICAgICAgICJz
aG93IiwKICAgICAgICAgICAgIi1wIiwKICAgICAgICAgICAgIkFjdGl2ZVN0YXRlIiwKICAgICAg
ICAgICAgIi1wIiwKICAgICAgICAgICAgIkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3RvbmljIiwK
ICAgICAgICAgICAgInNpbmctYm94IiwKICAgICAgICBdLAogICAgICAgIGNoZWNrPUZhbHNlLAog
ICAgICAgIGNhcHR1cmU9VHJ1ZSwKICAgICkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6
CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogInVua25vd24iLCAidXB0aW1lX3NlY29u
ZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBwcm9wczogZGljdFtzdHIsIHN0cl0g
PSB7fQogICAgZm9yIGxpbmUgaW4gcmVzdWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAgICAg
aWYgIj0iIGluIGxpbmU6CiAgICAgICAgICAgIGssIHYgPSBsaW5lLnNwbGl0KCI9IiwgMSkKICAg
ICAgICAgICAgcHJvcHNbay5zdHJpcCgpXSA9IHYuc3RyaXAoKQogICAgYWN0aXZlX3N0YXRlID0g
cHJvcHMuZ2V0KCJBY3RpdmVTdGF0ZSIsICJ1bmtub3duIikgb3IgInVua25vd24iCiAgICB1cHRp
bWVfc2Vjb25kczogaW50IHwgTm9uZSA9IE5vbmUKICAgIHRyeToKICAgICAgICBlbnRlcl9tb25v
X3VzID0gaW50KHByb3BzLmdldCgiQWN0aXZlRW50ZXJUaW1lc3RhbXBNb25vdG9uaWMiLCAiMCIp
IG9yICIwIikKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIGVudGVyX21vbm9fdXMgPSAw
CiAgICBpZiBhY3RpdmVfc3RhdGUgPT0gImFjdGl2ZSIgYW5kIGVudGVyX21vbm9fdXMgPiAwOgog
ICAgICAgIHVwdGltZV9zZWNvbmRzID0gbWF4KDAsIGludCh0aW1lLm1vbm90b25pYygpIC0gZW50
ZXJfbW9ub191cyAvIDFfMDAwXzAwMCkpCiAgICByZXR1cm4gewogICAgICAgICJhY3RpdmVfc3Rh
dGUiOiBhY3RpdmVfc3RhdGUsCiAgICAgICAgInVwdGltZV9zZWNvbmRzIjogdXB0aW1lX3NlY29u
ZHMsCiAgICAgICAgImF2YWlsYWJsZSI6IFRydWUsCiAgICB9CgoKZGVmIHJlYWRfY3B1X3BlcmNl
bnQoKSAtPiBmbG9hdCB8IE5vbmU6CiAgICBnbG9iYWwgX2NwdV9zYW1wbGUKICAgIHRyeToKICAg
ICAgICB3aXRoIG9wZW4oIi9wcm9jL3N0YXQiLCBlbmNvZGluZz0idXRmLTgiKSBhcyBmaDoKICAg
ICAgICAgICAgZmlyc3RfbGluZSA9IGZoLnJlYWRsaW5lKCkKICAgIGV4Y2VwdCBPU0Vycm9yOgog
ICAgICAgIHJldHVybiBOb25lCiAgICBwYXJ0cyA9IGZpcnN0X2xpbmUuc3BsaXQoKQogICAgaWYg
bGVuKHBhcnRzKSA8IDUgb3IgcGFydHNbMF0gIT0gImNwdSI6CiAgICAgICAgcmV0dXJuIE5vbmUK
ICAgIHRyeToKICAgICAgICBmaWVsZHMgPSBbaW50KHgpIGZvciB4IGluIHBhcnRzWzE6XV0KICAg
IGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBpZGxlID0gZmllbGRz
WzNdICsgKGZpZWxkc1s0XSBpZiBsZW4oZmllbGRzKSA+IDQgZWxzZSAwKQogICAgdG90YWwgPSBz
dW0oZmllbGRzKQogICAgaWYgX2NwdV9zYW1wbGUgaXMgTm9uZToKICAgICAgICBfY3B1X3NhbXBs
ZSA9IChpZGxlLCB0b3RhbCkKICAgICAgICByZXR1cm4gTm9uZQogICAgcHJldl9pZGxlLCBwcmV2
X3RvdGFsID0gX2NwdV9zYW1wbGUKICAgIF9jcHVfc2FtcGxlID0gKGlkbGUsIHRvdGFsKQogICAg
dG90YWxfZGVsdGEgPSB0b3RhbCAtIHByZXZfdG90YWwKICAgIGlkbGVfZGVsdGEgPSBpZGxlIC0g
cHJldl9pZGxlCiAgICBpZiB0b3RhbF9kZWx0YSA8PSAwOgogICAgICAgIHJldHVybiBOb25lCiAg
ICBwY3QgPSBtYXgoMC4wLCBtaW4oMTAwLjAsICgxLjAgLSBpZGxlX2RlbHRhIC8gdG90YWxfZGVs
dGEpICogMTAwLjApKQogICAgcmV0dXJuIHJvdW5kKHBjdCwgMSkKCgpkZWYgcmVhZF9tZW1vcnlf
aW5mbygpIC0+IGRpY3Rbc3RyLCBvYmplY3RdIHwgTm9uZToKICAgIHRyeToKICAgICAgICB0ZXh0
ID0gUGF0aCgiL3Byb2MvbWVtaW5mbyIpLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKQogICAg
ZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHZhbHVlczogZGljdFtzdHIs
IGludF0gPSB7fQogICAgZm9yIGxpbmUgaW4gdGV4dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYg
IjoiIG5vdCBpbiBsaW5lOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGtleSwgcmVzdCA9
IGxpbmUuc3BsaXQoIjoiLCAxKQogICAgICAgIHRva2VucyA9IHJlc3Quc3BsaXQoKQogICAgICAg
IGlmIG5vdCB0b2tlbnM6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAg
ICAgICB2YWx1ZXNba2V5LnN0cmlwKCldID0gaW50KHRva2Vuc1swXSkgKiAxMDI0CiAgICAgICAg
ZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICB0b3RhbCA9IHZhbHVl
cy5nZXQoIk1lbVRvdGFsIikKICAgIGF2YWlsYWJsZSA9IHZhbHVlcy5nZXQoIk1lbUF2YWlsYWJs
ZSIpCiAgICBpZiBub3QgdG90YWwgb3IgYXZhaWxhYmxlIGlzIE5vbmUgb3IgdG90YWwgPD0gMDoK
ICAgICAgICByZXR1cm4gTm9uZQogICAgdXNlZCA9IG1heCgwLCB0b3RhbCAtIGF2YWlsYWJsZSkK
ICAgIHJldHVybiB7CiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInVzZWRf
Ynl0ZXMiOiB1c2VkLAogICAgICAgICJhdmFpbGFibGVfYnl0ZXMiOiBhdmFpbGFibGUsCiAgICAg
ICAgInBlcmNlbnQiOiByb3VuZCh1c2VkIC8gdG90YWwgKiAxMDAuMCwgMSksCiAgICB9CgoKZGVm
IHJlYWRfZGlza19pbmZvKCkgLT4gZGljdFtzdHIsIG9iamVjdF0gfCBOb25lOgogICAgdHJ5Ogog
ICAgICAgIHVzYWdlID0gc2h1dGlsLmRpc2tfdXNhZ2UoIi8iKQogICAgZXhjZXB0IE9TRXJyb3I6
CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHBlcmNlbnQgPSByb3VuZCh1c2FnZS51c2VkIC8gdXNh
Z2UudG90YWwgKiAxMDAuMCwgMSkgaWYgdXNhZ2UudG90YWwgPiAwIGVsc2UgMC4wCiAgICByZXR1
cm4gewogICAgICAgICJ0b3RhbF9ieXRlcyI6IHVzYWdlLnRvdGFsLAogICAgICAgICJ1c2VkX2J5
dGVzIjogdXNhZ2UudXNlZCwKICAgICAgICAiZnJlZV9ieXRlcyI6IHVzYWdlLmZyZWUsCiAgICAg
ICAgInBlcmNlbnQiOiBwZXJjZW50LAogICAgfQoKCmRlZiB3ZWJfc3lzdGVtX3BheWxvYWQoKSAt
PiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHJldHVybiB7CiAgICAgICAgInNpbmdfYm94IjogcmVh
ZF9zaW5nX2JveF9zdGF0dXMoKSwKICAgICAgICAiY3B1X3BlcmNlbnQiOiByZWFkX2NwdV9wZXJj
ZW50KCksCiAgICAgICAgIm1lbW9yeSI6IHJlYWRfbWVtb3J5X2luZm8oKSwKICAgICAgICAiZGlz
ayI6IHJlYWRfZGlza19pbmZvKCksCiAgICAgICAgInJlZnJlc2hlZF9hdCI6IG5vd19pc28oKSwK
ICAgIH0KCgpkZWYgd2ViX2hpc3RvcnlfcGF5bG9hZCgKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbiwgKiwgZGF5czogaW50ID0gMzAsIHVzZXJuYW1lOiBzdHIgPSAiIgopIC0+IGRpY3Rbc3Ry
LCBvYmplY3RdOgogICAgaWYgbm90IDEgPD0gZGF5cyA8PSBEQUlMWV9VU0FHRV9SRVRFTlRJT05f
REFZUzoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBmImRheXMg5b+F6aG75piv
IDEg5YiwIHtEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw44CCIikK
ICAgIHRvZGF5X2NuID0gdG9kYXlfY25fc3RyKCkKICAgIGVuZF9kYXRlID0gZHQuZGF0ZS5mcm9t
aXNvZm9ybWF0KHRvZGF5X2NuKQogICAgc3RhcnRfZGF0ZSA9IGVuZF9kYXRlIC0gZHQudGltZWRl
bHRhKGRheXM9ZGF5cyAtIDEpCiAgICBzdGFydF9zdHIgPSBzdGFydF9kYXRlLmlzb2Zvcm1hdCgp
CiAgICBjbGVhbmVkX3VzZXIgPSB1c2VybmFtZS5zdHJpcCgpCiAgICBieV9kYXk6IGRpY3Rbc3Ry
LCB0dXBsZVtpbnQsIGludF1dID0ge30KICAgIGlmIGNsZWFuZWRfdXNlcjoKICAgICAgICBpZiBu
b3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKGNsZWFuZWRfdXNlcik6CiAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQogICAgICAg
IHVzZXJfcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAiU0VMRUNUIGlkIEZST00gdXNl
cnMgV0hFUkUgdXNlcm5hbWU9PyIsIChjbGVhbmVkX3VzZXIsKQogICAgICAgICkuZmV0Y2hvbmUo
KQogICAgICAgIGlmIHVzZXJfcm93IGlzIE5vbmU6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDQsICLnlKjmiLfkuI3lrZjlnKjjgIIiKQogICAgICAgIHJvd3MgPSBjb25uLmV4
ZWN1dGUoCiAgICAgICAgICAgICIiIlNFTEVDVCBkYXksIHVwbG9hZF9ieXRlcywgZG93bmxvYWRf
Ynl0ZXMgRlJPTSBkYWlseV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSB1c2VyX2lkPT8gQU5E
IGRheT49PyBBTkQgZGF5PD0/IiIiLAogICAgICAgICAgICAodXNlcl9yb3dbImlkIl0sIHN0YXJ0
X3N0ciwgdG9kYXlfY24pLAogICAgICAgICkuZmV0Y2hhbGwoKQogICAgZWxzZToKICAgICAgICBy
b3dzID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJTRUxFQ1QgZGF5LCBDT0FMRVNDRShT
VU0odXBsb2FkX2J5dGVzKSwgMCkgQVMgdXBsb2FkX2J5dGVzLAogICAgICAgICAgICAgICAgICAg
ICAgQ09BTEVTQ0UoU1VNKGRvd25sb2FkX2J5dGVzKSwgMCkgQVMgZG93bmxvYWRfYnl0ZXMKICAg
ICAgICAgICAgICAgRlJPTSBkYWlseV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSBkYXk+PT8g
QU5EIGRheTw9PwogICAgICAgICAgICAgICBHUk9VUCBCWSBkYXkiIiIsCiAgICAgICAgICAgIChz
dGFydF9zdHIsIHRvZGF5X2NuKSwKICAgICAgICApLmZldGNoYWxsKCkKICAgIGZvciByb3cgaW4g
cm93czoKICAgICAgICBieV9kYXlbcm93WyJkYXkiXV0gPSAoaW50KHJvd1sidXBsb2FkX2J5dGVz
Il0pLCBpbnQocm93WyJkb3dubG9hZF9ieXRlcyJdKSkKICAgIHNlcmllczogbGlzdFtkaWN0W3N0
ciwgb2JqZWN0XV0gPSBbXQogICAgdG90YWxfdXAgPSAwCiAgICB0b3RhbF9kb3duID0gMAogICAg
Zm9yIG9mZnNldCBpbiByYW5nZShkYXlzKToKICAgICAgICBkYXlfc3RyID0gKHN0YXJ0X2RhdGUg
KyBkdC50aW1lZGVsdGEoZGF5cz1vZmZzZXQpKS5pc29mb3JtYXQoKQogICAgICAgIHVwLCBkb3du
ID0gYnlfZGF5LmdldChkYXlfc3RyLCAoMCwgMCkpCiAgICAgICAgdG90YWxfdXAgKz0gdXAKICAg
ICAgICB0b3RhbF9kb3duICs9IGRvd24KICAgICAgICBzZXJpZXMuYXBwZW5kKHsKICAgICAgICAg
ICAgImRheSI6IGRheV9zdHIsCiAgICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1cCwKICAgICAg
ICAgICAgImRvd25sb2FkX2J5dGVzIjogZG93biwKICAgICAgICAgICAgInVzZWRfYnl0ZXMiOiB1
cCArIGRvd24sCiAgICAgICAgfSkKICAgIHJldHVybiB7CiAgICAgICAgImRheXMiOiBkYXlzLAog
ICAgICAgICJ1c2VybmFtZSI6IGNsZWFuZWRfdXNlciwKICAgICAgICAidG9kYXlfY24iOiB0b2Rh
eV9jbiwKICAgICAgICAidG90YWxfdXBsb2FkX2J5dGVzIjogdG90YWxfdXAsCiAgICAgICAgInRv
dGFsX2Rvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwKICAgICAgICAidG90YWxfdXNlZF9ieXRl
cyI6IHRvdGFsX3VwICsgdG90YWxfZG93biwKICAgICAgICAic2VyaWVzIjogc2VyaWVzLAogICAg
fQoKCmRlZiB3ZWJfdXNlcl9wYXlsb2FkKAogICAgcm93OiBzcWxpdGUzLlJvdywKICAgIGV2ZXJ5
b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwKICAgIG1vbnRobHlfcXVvdGE6IGludCwKICAgIHNwZWVk
X2JwczogaW50IHwgTm9uZSA9IE5vbmUsCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICB1c2Vk
ID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEg
PSByb3dbInF1b3RhX2J5dGVzIl0KICAgIGRpc3BsYXkgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93
LCBldmVyeW9uZSwgbW9udGhseV9xdW90YSkKICAgIGFjY2Vzc19zdGFjaywgbGFzdF9hY2Nlc3Nf
c3RhY2sgPSBnZXRfdXNlcl9hY2Nlc3Nfc3RhY2soaW50KHJvd1siaWQiXSkpCiAgICBkaXJlY3Rf
Z3JvdXBzX3JhdyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAgICAg
aWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVGQVVM
VF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAgICByZXR1cm4gewogICAgICAg
ICJ1c2VybmFtZSI6IHJvd1sidXNlcm5hbWUiXSwKICAgICAgICAiaXNfYWRtaW4iOiBib29sKHJv
d1siaXNfYWRtaW4iXSksCiAgICAgICAgImVuYWJsZWQiOiBib29sKHJvd1siZW5hYmxlZCJdKSwK
ICAgICAgICAiZGlzYWJsZWRfcmVhc29uIjogcm93WyJkaXNhYmxlZF9yZWFzb24iXSwKICAgICAg
ICAibm90ZSI6IHJvd1sibm90ZSJdLAogICAgICAgICJleHBpcmVzX2F0IjogIiIgaWYgcm93WyJp
c19hZG1pbiJdIGVsc2Ugcm93WyJleHBpcmVzX2F0Il0sCiAgICAgICAgInN1Yl9tb2RlIjogcm93
WyJzdWJfbW9kZSJdLAogICAgICAgICJkaXJlY3RfcnVsZV9ncm91cHMiOiBwYXJzZV91c2VyX2Rp
cmVjdF9ydWxlX2dyb3VwcyhkaXJlY3RfZ3JvdXBzX3JhdyksCiAgICAgICAgImFjY2Vzc19zdGFj
ayI6IGFjY2Vzc19zdGFjaywKICAgICAgICAibGFzdF9hY2Nlc3Nfc3RhY2siOiBsYXN0X2FjY2Vz
c19zdGFjaywKICAgICAgICAiaHlzdGVyaWEyX3BvcnQiOiByb3dbInBvcnQiXSwKICAgICAgICAi
dHVpY19wb3J0Ijogcm93WyJ0dWljX3BvcnQiXSwKICAgICAgICAidXBsb2FkX2J5dGVzIjogcm93
WyJ1cGxvYWRfYnl0ZXMiXSwKICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiByb3dbImRvd25sb2Fk
X2J5dGVzIl0sCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJxdW90YV9ieXRl
cyI6IHF1b3RhLAogICAgICAgICJyZW1haW5pbmdfYnl0ZXMiOiBtYXgocXVvdGEgLSB1c2VkLCAw
KSBpZiBxdW90YSBlbHNlIDAsCiAgICAgICAgInF1b3RhX2diIjogcm91bmQocXVvdGEgLyBHSUIs
IDYpLAogICAgICAgICJkaXNwbGF5X3VzZWRfYnl0ZXMiOiBkaXNwbGF5WyJ1c2VkX2J5dGVzIl0s
CiAgICAgICAgImRpc3BsYXlfdG90YWxfYnl0ZXMiOiBkaXNwbGF5WyJ0b3RhbF9ieXRlcyJdLAog
ICAgICAgICJkaXNwbGF5X3JlbWFpbmluZ19ieXRlcyI6IGRpc3BsYXlbInJlbWFpbmluZ19ieXRl
cyJdLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IGRpc3BsYXlbInVzZXNfc2VydmVyX3F1
b3RhIl0sCiAgICAgICAgInNwZWVkX2JwcyI6IHNwZWVkX2JwcywKICAgICAgICAic3Vic2NyaXB0
aW9uIjogdXNlcl9saW5rKHJvdyksCiAgICB9CgoKZGVmIHdlYl91c2Vyc19wYXlsb2FkKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYWRtaW46IHNxbGl0ZTMuUm93KSAtPiBkaWN0W3N0ciwgb2Jq
ZWN0XToKICAgICMgVGhlIHBhZ2UgcG9sbHMgb25jZSBhIHNlY29uZC4gS2VlcCBjb3VudGVycyBj
dXJyZW50IHdpdGhvdXQgcmV3cml0aW5nCiAgICAjIGV2ZXJ5IHN1YnNjcmlwdGlvbiBmaWxlIG9y
IHJ1bm5pbmcgcG9saWN5IHJlbG9hZHMuCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1G
YWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICByb3dzID0gYWxsX3VzZXJzKGNvbm4pCiAg
ICB0b3RhbF9zcGVlZCwgc3BlZWRzID0gbWVhc3VyZV9zcGVlZHMocm93cykKICAgIG1vbnRobHlf
cXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgdG90YWxfdXAgPSBzdW0ocm93
WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF9kb3duID0gc3VtKHJv
d1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF91c2VkID0gdG90
YWxfdXAgKyB0b3RhbF9kb3duCiAgICByZXR1cm4gewogICAgICAgICJhZG1pbiI6IGFkbWluWyJ1
c2VybmFtZSJdLAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3dfaXNvKCksCiAgICAgICAgInRv
ZGF5X2NuIjogdG9kYXlfY25fc3RyKCksCiAgICAgICAgInRyYWZmaWNfbW9udGgiOiBjdXJyZW50
X2JpbGxpbmdfY3ljbGUoY29ubiksCiAgICAgICAgImJpbGxpbmdfcmVzZXRfZGF5IjogYmlsbGlu
Z19yZXNldF9kYXkoY29ubiksCiAgICAgICAgImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIjogYXV0
b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiksCiAgICAgICAgInNlcnZlcl9tb250aGx5X3F1b3Rh
X2J5dGVzIjogbW9udGhseV9xdW90YSwKICAgICAgICAic2VydmVyX21vbnRobHlfcXVvdGFfdGIi
OiByb3VuZChtb250aGx5X3F1b3RhIC8gVElCLCA2KSwKICAgICAgICAic2VydmVyX21vbnRobHlf
cmVtYWluaW5nX2J5dGVzIjogbWF4KG1vbnRobHlfcXVvdGEgLSB0b3RhbF91c2VkLCAwKSwKICAg
ICAgICAidG90YWxzIjogewogICAgICAgICAgICAidXNlcl9jb3VudCI6IGxlbihyb3dzKSwKICAg
ICAgICAgICAgInVwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAgICAgICAgICAiZG93bmxvYWRf
Ynl0ZXMiOiB0b3RhbF9kb3duLAogICAgICAgICAgICAidXNlZF9ieXRlcyI6IHRvdGFsX3VzZWQs
CiAgICAgICAgICAgICJzcGVlZF9icHMiOiB0b3RhbF9zcGVlZCwKICAgICAgICB9LAogICAgICAg
ICJ1c2VycyI6IFsKICAgICAgICAgICAgd2ViX3VzZXJfcGF5bG9hZChyb3csIHJvd3MsIG1vbnRo
bHlfcXVvdGEsIHNwZWVkcy5nZXQoaW50KHJvd1siaWQiXSkpKQogICAgICAgICAgICBmb3Igcm93
IGluIHJvd3MKICAgICAgICBdLAogICAgfQoKCmNsYXNzIFNiVXNlcldlYlNlcnZlcihodHRwLnNl
cnZlci5UaHJlYWRpbmdIVFRQU2VydmVyKToKICAgIGFsbG93X3JldXNlX2FkZHJlc3MgPSBUcnVl
CiAgICBkYWVtb25fdGhyZWFkcyA9IFRydWUKCgpjbGFzcyBBZG1pbldlYkhhbmRsZXIoaHR0cC5z
ZXJ2ZXIuQmFzZUhUVFBSZXF1ZXN0SGFuZGxlcik6CiAgICBzZXJ2ZXJfdmVyc2lvbiA9ICJzYi11
c2VyLWFkbWluIgogICAgc3lzX3ZlcnNpb24gPSAiIgogICAgbWF4X2JvZHlfYnl0ZXMgPSA2NTUz
NgogICAgc3ViX3JvdXRlX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vdXNlci8oW2EtZjAt
OV17NjR9KS8oY2xhc2gtY2FtcHVzLWZyZWV8cHJveGllc3xkaXJlY3QtcnVsZXMpJCIKICAgICkK
ICAgIGFkbWluX2xvZ2luX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vYWRtaW4vbG9naW4v
KFthLWYwLTldezY0fSkvPyQiCiAgICApCiAgICBhZG1pbl9yb3V0ZV9yZSA9IHJlLmNvbXBpbGUo
CiAgICAgICAgciJeL2FkbWluKD86LyhhcGkoPzovLiopPykpPy8/JCIKICAgICkKICAgIHByb3h5
X2hlYWRlcnMgPSAoIlgtRm9yd2FyZGVkLUZvciIsICJYLVJlYWwtSVAiLCAiRm9yd2FyZGVkIikK
CiAgICBkZWYgbG9nX21lc3NhZ2Uoc2VsZiwgX2Zvcm1hdDogc3RyLCAqX2FyZ3M6IG9iamVjdCkg
LT4gTm9uZToKICAgICAgICAjIFVSTCBwYXRocyBjb250YWluIGFkbWluaXN0cmF0b3IgY3JlZGVu
dGlhbHMuIE5ldmVyIGNvcHkgdGhlbSB0byBsb2dzLgogICAgICAgIHJldHVybgoKICAgIGRlZiBf
c2VjdXJpdHlfaGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIo
IkNhY2hlLUNvbnRyb2wiLCAibm8tc3RvcmUsIG1heC1hZ2U9MCIpCiAgICAgICAgc2VsZi5zZW5k
X2hlYWRlcigiUHJhZ21hIiwgIm5vLWNhY2hlIikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJS
ZWZlcnJlci1Qb2xpY3kiLCAibm8tcmVmZXJyZXIiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIo
IlgtQ29udGVudC1UeXBlLU9wdGlvbnMiLCAibm9zbmlmZiIpCiAgICAgICAgc2VsZi5zZW5kX2hl
YWRlcigiWC1GcmFtZS1PcHRpb25zIiwgIkRFTlkiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIo
CiAgICAgICAgICAgICJDb250ZW50LVNlY3VyaXR5LVBvbGljeSIsCiAgICAgICAgICAgICJkZWZh
dWx0LXNyYyAnbm9uZSc7IHNjcmlwdC1zcmMgJ3Vuc2FmZS1pbmxpbmUnOyBzdHlsZS1zcmMgJ3Vu
c2FmZS1pbmxpbmUnOyAiCiAgICAgICAgICAgICJjb25uZWN0LXNyYyAnc2VsZic7IGltZy1zcmMg
J3NlbGYnIGRhdGE6OyBiYXNlLXVyaSAnbm9uZSc7IGZvcm0tYWN0aW9uICdzZWxmJzsgIgogICAg
ICAgICAgICAiZnJhbWUtYW5jZXN0b3JzICdub25lJyIsCiAgICAgICAgKQoKICAgIGRlZiBfc2Vu
ZF9ieXRlcygKICAgICAgICBzZWxmLAogICAgICAgIHN0YXR1czogaW50LAogICAgICAgIGJvZHk6
IGJ5dGVzLAogICAgICAgIGNvbnRlbnRfdHlwZTogc3RyLAogICAgICAgIGhlYWRlcnM6IGRpY3Rb
c3RyLCBzdHJdIHwgTm9uZSA9IE5vbmUsCiAgICApIC0+IE5vbmU6CiAgICAgICAgc2VsZi5zZW5k
X3Jlc3BvbnNlKHN0YXR1cykKICAgICAgICBzZWxmLl9zZWN1cml0eV9oZWFkZXJzKCkKICAgICAg
ICBzZWxmLnNlbmRfaGVhZGVyKCJDb250ZW50LVR5cGUiLCBjb250ZW50X3R5cGUpCiAgICAgICAg
Zm9yIG5hbWUsIHZhbHVlIGluIChoZWFkZXJzIG9yIHt9KS5pdGVtcygpOgogICAgICAgICAgICBz
ZWxmLnNlbmRfaGVhZGVyKG5hbWUsIHZhbHVlKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIkNv
bnRlbnQtTGVuZ3RoIiwgc3RyKGxlbihib2R5KSkpCiAgICAgICAgc2VsZi5lbmRfaGVhZGVycygp
CiAgICAgICAgc2VsZi53ZmlsZS53cml0ZShib2R5KQoKICAgIGRlZiBfc2VuZF9qc29uKHNlbGYs
IHN0YXR1czogaW50LCBwYXlsb2FkOiBkaWN0W3N0ciwgb2JqZWN0XSkgLT4gTm9uZToKICAgICAg
ICBib2R5ID0ganNvbi5kdW1wcyhwYXlsb2FkLCBlbnN1cmVfYXNjaWk9RmFsc2UsIHNlcGFyYXRv
cnM9KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgc2VsZi5fc2VuZF9ieXRlcyhz
dGF0dXMsIGJvZHksICJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0PXV0Zi04IikKCiAgICBkZWYg
X2Vycm9yKHNlbGYsIHN0YXR1czogaW50LCBtZXNzYWdlOiBzdHIpIC0+IE5vbmU6CiAgICAgICAg
c2VsZi5fc2VuZF9qc29uKHN0YXR1cywgeyJlcnJvciI6IG1lc3NhZ2V9KQoKICAgIGRlZiBfcm91
dGUoc2VsZikgLT4gdHVwbGVbc3RyIHwgTm9uZSwgc3RyXToKICAgICAgICBwYXRoID0gdXJsbGli
LnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucGF0aAogICAgICAgIHN1Yl9tYXRjaCA9IHNlbGYu
c3ViX3JvdXRlX3JlLmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlmIHN1Yl9tYXRjaCBpcyBub3Qg
Tm9uZToKICAgICAgICAgICAgcmV0dXJuIHN1Yl9tYXRjaC5ncm91cCgxKSwgc3ViX21hdGNoLmdy
b3VwKDIpCiAgICAgICAgbG9naW5fbWF0Y2ggPSBzZWxmLmFkbWluX2xvZ2luX3JlLmZ1bGxtYXRj
aChwYXRoKQogICAgICAgIGlmIGxvZ2luX21hdGNoIGlzIG5vdCBOb25lOgogICAgICAgICAgICBy
ZXR1cm4gbG9naW5fbWF0Y2guZ3JvdXAoMSksICJhZG1pbl9sb2dpbiIKICAgICAgICBpZiBwYXRo
ID09ICIvIjoKICAgICAgICAgICAgcmV0dXJuIE5vbmUsICJyZWRpcmVjdF9hZG1pbiIKICAgICAg
ICBhZG1pbl9tYXRjaCA9IHNlbGYuYWRtaW5fcm91dGVfcmUuZnVsbG1hdGNoKHBhdGgpCiAgICAg
ICAgaWYgYWRtaW5fbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBOb25lLCBh
ZG1pbl9tYXRjaC5ncm91cCgxKSBvciAicGFnZSIKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNDA0LCAi6aG16Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikKCiAgICBkZWYgX2lzX2RpcmVj
dF9sb2NhbF90dW5uZWwoc2VsZikgLT4gYm9vbDoKICAgICAgICBjbGllbnRfaXAgPSAoc2VsZi5j
bGllbnRfYWRkcmVzc1swXSBvciAiIikgaWYgc2VsZi5jbGllbnRfYWRkcmVzcyBlbHNlICIiCiAg
ICAgICAgaWYgY2xpZW50X2lwIG5vdCBpbiB7IjEyNy4wLjAuMSIsICI6OjEiLCAiOjpmZmZmOjEy
Ny4wLjAuMSJ9OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICByZXR1cm4gbm90IGFu
eShzZWxmLmhlYWRlcnMuZ2V0KGhlYWRlcikgZm9yIGhlYWRlciBpbiBzZWxmLnByb3h5X2hlYWRl
cnMpCgogICAgZGVmIF9zZXNzaW9uX2Nvb2tpZShzZWxmKSAtPiBzdHI6CiAgICAgICAgcmF3X2Nv
b2tpZSA9IHNlbGYuaGVhZGVycy5nZXQoIkNvb2tpZSIpIG9yICIiCiAgICAgICAgZm9yIHBhcnQg
aW4gcmF3X2Nvb2tpZS5zcGxpdCgiOyIpOgogICAgICAgICAgICBuYW1lLCBzZXAsIHZhbHVlID0g
cGFydC5zdHJpcCgpLnBhcnRpdGlvbigiPSIpCiAgICAgICAgICAgIGlmIHNlcCBhbmQgbmFtZSA9
PSBBRE1JTl9TRVNTSU9OX0NPT0tJRToKICAgICAgICAgICAgICAgIHJldHVybiB2YWx1ZS5zdHJp
cCgpCiAgICAgICAgcmV0dXJuICIiCgogICAgZGVmIF9hdXRob3JpemVfYWRtaW4oc2VsZiwgY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICBpZiBub3Qgc2Vs
Zi5faXNfZGlyZWN0X2xvY2FsX3R1bm5lbCgpOgogICAgICAgICAgICBpZiBub3QgaXNfdmFsaWRf
YWRtaW5fc2Vzc2lvbihjb25uLCBzZWxmLl9zZXNzaW9uX2Nvb2tpZSgpKToKICAgICAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLnmbvlvZXlt7LlpLHmlYjmiJbmnKrmjojm
nYPvvIzor7flnKjmnI3liqHlmajov5DooYwgc2ItdXNlciBsb2dpbi11cmwg6I635Y+W55m75b2V
6ZO+5o6l44CCIikKICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNl
cnMgV0hFUkUgaXNfYWRtaW49MSBPUkRFUiBCWSBpZCBMSU1JVCAxIikuZmV0Y2hvbmUoKQogICAg
ICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNTAz
LCAi5bCa5pyq5Yib5bu6566h55CG5ZGY6LSm5Y+377yM6K+35YWI5Zyo5pyN5Yqh5Zmo6L+Q6KGM
IHNiLXVzZXIgYWRkIGFkbWluIDDjgIIiKQogICAgICAgIHJldHVybiByb3cKCiAgICBkZWYgX3Nl
bmRfbG9naW5fcmVxdWlyZWRfcGFnZShzZWxmLCBtZXNzYWdlOiBzdHIpIC0+IE5vbmU6CiAgICAg
ICAgaHRtbCA9ICgKICAgICAgICAgICAgIjwhZG9jdHlwZSBodG1sPjxodG1sIGxhbmc9J3poLUNO
Jz48aGVhZD48bWV0YSBjaGFyc2V0PSd1dGYtOCc+IgogICAgICAgICAgICAiPG1ldGEgbmFtZT0n
dmlld3BvcnQnIGNvbnRlbnQ9J3dpZHRoPWRldmljZS13aWR0aCxpbml0aWFsLXNjYWxlPTEnPiIK
ICAgICAgICAgICAgIjx0aXRsZT7pnIDopoHnrqHnkIblkZjmjojmnYM8L3RpdGxlPjxzdHlsZT4i
CiAgICAgICAgICAgICJib2R5e21hcmdpbjowO21pbi1oZWlnaHQ6MTAwdmg7ZGlzcGxheTpncmlk
O3BsYWNlLWl0ZW1zOmNlbnRlcjtiYWNrZ3JvdW5kOiNGNkY2RjM7Y29sb3I6IzE4MTgxQjsiCiAg
ICAgICAgICAgICJmb250LWZhbWlseTpJbnRlciwnUGluZ0ZhbmcgU0MnLCdNaWNyb3NvZnQgWWFI
ZWknLHN5c3RlbS11aSxzYW5zLXNlcmlmO3BhZGRpbmc6MjBweDt9IgogICAgICAgICAgICAiLmNh
cmR7bWF4LXdpZHRoOjQ2MHB4O3dpZHRoOjEwMCU7YmFja2dyb3VuZDojZmZmO2JvcmRlcjoxcHgg
c29saWQgI0U0RTRFMDtib3JkZXItcmFkaXVzOjE2cHg7IgogICAgICAgICAgICAicGFkZGluZzoy
OHB4O2JveC1zaGFkb3c6MCA4cHggMjRweCByZ2JhKDI0LDI0LDI3LC4wNik7fSIKICAgICAgICAg
ICAgImgxe21hcmdpbjowIDAgMTBweDtmb250LXNpemU6MjBweDt9cHttYXJnaW46MCAwIDE0cHg7
Y29sb3I6IzUyNTI1Qjtmb250LXNpemU6MTRweDtsaW5lLWhlaWdodDoxLjY7fSIKICAgICAgICAg
ICAgImNvZGV7ZGlzcGxheTpibG9jaztwYWRkaW5nOjEwcHggMTJweDtib3JkZXItcmFkaXVzOjEw
cHg7YmFja2dyb3VuZDojRjRGNEYwO2NvbG9yOiMwRjc2NkU7IgogICAgICAgICAgICAiZm9udC1m
YW1pbHk6dWktbW9ub3NwYWNlLFNGTW9uby1SZWd1bGFyLENvbnNvbGFzLG1vbm9zcGFjZTtmb250
LXNpemU6MTNweDt9IgogICAgICAgICAgICAiPC9zdHlsZT48L2hlYWQ+PGJvZHk+PGRpdiBjbGFz
cz0nY2FyZCc+IgogICAgICAgICAgICAiPGgxPueuoeeQhuaOp+WItuWPsOacqueZu+W9lTwvaDE+
IgogICAgICAgICAgICBmIjxwPnttZXNzYWdlfTwvcD4iCiAgICAgICAgICAgICI8cD7or7flnKgg
VlBTIOe7iOerr+aJp+ihjOS7peS4i+WRveS7pOiOt+WPluS4gOasoeaAp+eZu+W9lemTvuaOpe+8
iOeCueWHu+WQjuacrOa1j+iniOWZqOWwhuS/neaMgSAzMCDlpKnlhY3lr4borr/pl64gPGNvZGU+
L2FkbWluPC9jb2RlPu+8ie+8mjwvcD4iCiAgICAgICAgICAgICI8Y29kZT5zYi11c2VyIGxvZ2lu
LXVybDwvY29kZT4iCiAgICAgICAgICAgICI8L2Rpdj48L2JvZHk+PC9odG1sPiIKICAgICAgICAp
LmVuY29kZSgidXRmLTgiKQogICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoNDAzLCBodG1sLCAidGV4
dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKCiAgICBkZWYgX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRp
b24oc2VsZiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0b2tlbjogc3RyKSAtPiBzcWxpdGUz
LlJvdzoKICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hF
UkUgdG9rZW49PyIsICh0b2tlbiwpKS5mZXRjaG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5vbmUg
b3Igbm90IHJvd1siZW5hYmxlZCJdOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAzLCAi6K6i6ZiF5Luk54mM5peg5pWI5oiW55So5oi35bey5YGc55So44CCIikKICAgICAgICBy
ZXR1cm4gcm93CgogICAgZGVmIF9qc29uX2JvZHkoc2VsZikgLT4gZGljdFtzdHIsIG9iamVjdF06
CiAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICByYXdfbGVuZ3Ro
ID0gc2VsZi5oZWFkZXJzLmdldCgiQ29udGVudC1MZW5ndGgiKQogICAgICAgIHRyeToKICAgICAg
ICAgICAgbGVuZ3RoID0gaW50KHJhd19sZW5ndGggb3IgIiIpCiAgICAgICAgZXhjZXB0IFZhbHVl
RXJyb3IgYXMgZXhjOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+3
5rGC6ZW/5bqm5peg5pWI44CCIikgZnJvbSBleGMKICAgICAgICBpZiBsZW5ndGggPCAwIG9yIGxl
bmd0aCA+IHNlbGYubWF4X2JvZHlfYnl0ZXM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MTMsICLor7fmsYLlhoXlrrnov4flpKfjgIIiKQogICAgICAgIHRyeToKICAgICAgICAg
ICAgZGF0YSA9IGpzb24ubG9hZHMoc2VsZi5yZmlsZS5yZWFkKGxlbmd0aCkpCiAgICAgICAgZXhj
ZXB0IChqc29uLkpTT05EZWNvZGVFcnJvciwgVW5pY29kZURlY29kZUVycm9yKSBhcyBleGM6CiAg
ICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJKU09OIOWGheWuueaXoOaViOOA
giIpIGZyb20gZXhjCiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZGF0YSwgZGljdCk6CiAgICAg
ICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJKU09OIOmhtuWxguW/hemhu+aYr+Wv
ueixoeOAgiIpCiAgICAgICAgcmV0dXJuIGRhdGEKCiAgICBkZWYgX3JlcXVpcmVfd3JpdGVfaGVh
ZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAgIGlmIHNlbGYuaGVhZGVycy5nZXQoIlgtU0ItQWRt
aW4iKSAhPSAiMSI6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLnvLrl
sJHnrqHnkIbmk43kvZznoa7orqTmoIflpLTjgIIiKQogICAgICAgIGlmIG5vdCBzZWxmLmhlYWRl
cnMuZ2V0KCJDb250ZW50LVR5cGUiLCAiIikubG93ZXIoKS5zdGFydHN3aXRoKCJhcHBsaWNhdGlv
bi9qc29uIik6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MTUsICLor7fmsYLl
hoXlrrnlv4XpobvmmK8gSlNPTuOAgiIpCgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIK
ICAgIGRlZiBfYWRtaW5fY29ubmVjdGlvbihzZWxmKToKICAgICAgICB3aXRoIHByb2Nlc3NfbG9j
aygpOgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNv
bm46CiAgICAgICAgICAgICAgICB5aWVsZCBjb25uLCBzZWxmLl9hdXRob3JpemVfYWRtaW4oY29u
bikKCiAgICBAY29udGV4dGxpYi5jb250ZXh0bWFuYWdlcgogICAgZGVmIF9hZG1pbl9yZWFkb25s
eV9jb25uZWN0aW9uKHNlbGYpOgogICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5l
Y3RfcmVhZG9ubHkoKSkgYXMgY29ubjoKICAgICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5fYXV0
aG9yaXplX2FkbWluKGNvbm4pCgogICAgQHN0YXRpY21ldGhvZAogICAgZGVmIF9xdWlldF9jYWxs
KGZ1bmN0aW9uLCBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVz
cGFjZSwgKmV4dHJhOiBvYmplY3QpIC0+IE5vbmU6CiAgICAgICAgd2l0aCBjb250ZXh0bGliLnJl
ZGlyZWN0X3N0ZG91dChpby5TdHJpbmdJTygpKToKICAgICAgICAgICAgZnVuY3Rpb24oY29ubiwg
YXJncywgKmV4dHJhKQoKICAgIEBzdGF0aWNtZXRob2QKICAgIGRlZiBfd2ViX3VzZXIoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCB1c2VybmFtZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAg
ICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKHVzZXJuYW1lKToKICAgICAgICAgICAgcmFp
c2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIueUqOaIt+WQjeagvOW8j+aXoOaViOOAgiIpCiAgICAg
ICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1l
PT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHJvdyBpcyBOb25lOgogICAg
ICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi55So5oi35LiN5a2Y5Zyo44CCIikK
ICAgICAgICByZXR1cm4gcm93CgogICAgZGVmIF9kaXNwYXRjaChzZWxmKSAtPiBOb25lOgogICAg
ICAgIHRva2VuLCByZXNvdXJjZSA9IHNlbGYuX3JvdXRlKCkKICAgICAgICBpZiBzZWxmLmNvbW1h
bmQgPT0gIkdFVCIgYW5kIHJlc291cmNlIGluIHsiY2xhc2gtY2FtcHVzLWZyZWUiLCAicHJveGll
cyJ9OgogICAgICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0
aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAg
ICAgIHJvdyA9IHNlbGYuX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oY29ubiwgdG9rZW4pCiAg
ICAgICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9VHJ1ZSwgZW5mb3Jj
ZV9wb2xpY3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJT
RUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIGlkPT8iLCAocm93WyJpZCJdLCkpLmZldGNob25lKCkK
ICAgICAgICAgICAgICAgICAgICBldmVyeW9uZSA9IGFsbF91c2Vycyhjb25uKQogICAgICAgICAg
ICAgICAgICAgIG1vbnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAg
ICAgICAgICAgICAgICAgIHRhcmdldCA9IFVTRVJTX0RJUiAvIHRva2VuIC8gcmVzb3VyY2UKICAg
ICAgICAgICAgICAgICAgICBpZiBub3QgdGFyZ2V0LmlzX2ZpbGUoKToKICAgICAgICAgICAgICAg
ICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIuiuoumYheaWh+S7tuS4jeWtmOWc
qO+8jOivt+i/kOihjCBzYi11c2VyIHJlbmRlcuOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9ieXRlcygKICAgICAgICAgICAgICAgICAgICAgICAgMjAwLAogICAgICAgICAgICAg
ICAgICAgICAgICB0YXJnZXQucmVhZF9ieXRlcygpLAogICAgICAgICAgICAgICAgICAgICAgICAi
dGV4dC95YW1sOyBjaGFyc2V0PXV0Zi04IiwKICAgICAgICAgICAgICAgICAgICAgICAgewogICAg
ICAgICAgICAgICAgICAgICAgICAgICAgIlN1YnNjcmlwdGlvbi1Vc2VyaW5mbyI6IHN1YnNjcmlw
dGlvbl91c2VyaW5mb19oZWFkZXIoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcm93
LCBldmVyeW9uZSwgbW9udGhseV9xdW90YQogICAgICAgICAgICAgICAgICAgICAgICAgICAgKSwK
ICAgICAgICAgICAgICAgICAgICAgICAgICAgICJQcm9maWxlLVVwZGF0ZS1JbnRlcnZhbCI6ICIx
IiwKICAgICAgICAgICAgICAgICAgICAgICAgfSwKICAgICAgICAgICAgICAgICAgICApCiAgICAg
ICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291
cmNlID09ICJkaXJlY3QtcnVsZXMiOgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2lu
Zyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICByb3cgPSBzZWxm
Ll9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAgICAgICAg
eWFtbF9ib2R5ID0gcmVuZGVyX3VzZXJfZGlyZWN0X3J1bGVzX3lhbWwoY29ubiwgcm93KS5lbmNv
ZGUoInV0Zi04IikKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygyMDAsIHlhbWxfYm9keSwg
InRleHQveWFtbDsgY2hhcnNldD11dGYtOCIpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBp
ZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJhZG1pbl9sb2dpbiI6CiAg
ICAgICAgICAgIGFzc2VydCB0b2tlbiBpcyBub3QgTm9uZQogICAgICAgICAgICB3aXRoIHByb2Nl
c3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVj
dCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHNlc3Npb25faWQgPSBjb25zdW1lX2Fk
bWluX2xvZ2luX3Rva2VuKGNvbm4sIHRva2VuKQogICAgICAgICAgICBpZiBub3Qgc2Vzc2lvbl9p
ZDoKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVxdWlyZWRfcGFnZSgi6K+l5LiA
5qyh5oCn55m75b2V6ZO+5o6l5bey6L+H5pyf5oiW5bey6KKr5L2/55So77yM6K+36YeN5paw55Sf
5oiQ44CCIikKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBjb29raWVfdmFsID0g
KAogICAgICAgICAgICAgICAgZiJ7QURNSU5fU0VTU0lPTl9DT09LSUV9PXtzZXNzaW9uX2lkfTsg
UGF0aD0vYWRtaW47ICIKICAgICAgICAgICAgICAgIGYiSHR0cE9ubHk7IFNhbWVTaXRlPUxheDsg
TWF4LUFnZT17QURNSU5fU0VTU0lPTl9UVExfU0VDT05EU30iCiAgICAgICAgICAgICkKICAgICAg
ICAgICAgc2VsZi5fc2VuZF9ieXRlcygKICAgICAgICAgICAgICAgIDMwMiwKICAgICAgICAgICAg
ICAgIGIiIiwKICAgICAgICAgICAgICAgICJ0ZXh0L3BsYWluOyBjaGFyc2V0PXV0Zi04IiwKICAg
ICAgICAgICAgICAgIHsiTG9jYXRpb24iOiAiL2FkbWluIiwgIlNldC1Db29raWUiOiBjb29raWVf
dmFsfSwKICAgICAgICAgICAgKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3Vy
Y2UgPT0gImFwaS9sb2dvdXQiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBPU1QiOgogICAgICAgICAg
ICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAgICAgICBzaWQgPSBzZWxmLl9z
ZXNzaW9uX2Nvb2tpZSgpCiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAg
ICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNvbm46CiAgICAg
ICAgICAgICAgICAgICAgcmV2b2tlX2FkbWluX3Nlc3Npb24oY29ubiwgc2lkKQogICAgICAgICAg
ICBjbGVhcl9jb29raWUgPSBmIntBRE1JTl9TRVNTSU9OX0NPT0tJRX09OyBQYXRoPS9hZG1pbjsg
SHR0cE9ubHk7IFNhbWVTaXRlPUxheDsgTWF4LUFnZT0wIgogICAgICAgICAgICBib2R5ID0ganNv
bi5kdW1wcyh7Im9rIjogVHJ1ZX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwi
LCAiOiIpKS5lbmNvZGUoInV0Zi04IikKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygyMDAs
IGJvZHksICJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0PXV0Zi04IiwgeyJTZXQtQ29va2llIjog
Y2xlYXJfY29va2llfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFu
ZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInJlZGlyZWN0X2FkbWluIjoKICAgICAgICAgICAg
c2VsZi5fc2VuZF9ieXRlcygzMDIsIGIiIiwgInRleHQvcGxhaW47IGNoYXJzZXQ9dXRmLTgiLCB7
IkxvY2F0aW9uIjogIi9hZG1pbiJ9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2Vs
Zi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAicGFnZSI6CiAgICAgICAgICAgIHRy
eToKICAgICAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpOgogICAgICAg
ICAgICAgICAgICAgIGlmIG5vdCBBRE1JTl9QQUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgICAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNTAzLCAi566h55CG5ZGY6aG16Z2i
5bCa5pyq5a6J6KOF44CCIikKICAgICAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKDIw
MCwgQURNSU5fUEFHRV9QQVRILnJlYWRfYnl0ZXMoKSwgInRleHQvaHRtbDsgY2hhcnNldD11dGYt
OCIpCiAgICAgICAgICAgIGV4Y2VwdCBXZWJSZXF1ZXN0RXJyb3IgYXMgZXhjOgogICAgICAgICAg
ICAgICAgaWYgZXhjLnN0YXR1cyA9PSA0MDM6CiAgICAgICAgICAgICAgICAgICAgc2VsZi5fc2Vu
ZF9sb2dpbl9yZXF1aXJlZF9wYWdlKHN0cihleGMpKQogICAgICAgICAgICAgICAgICAgIHJldHVy
bgogICAgICAgICAgICAgICAgcmFpc2UKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJl
c291cmNlID09ICJhcGkvc3lzdGVtIiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAg
ICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKToKICAgICAgICAgICAg
ICAgIHBheWxvYWQgPSB3ZWJfc3lzdGVtX3BheWxvYWQoKQogICAgICAgICAgICBzZWxmLl9zZW5k
X2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3Vy
Y2UgPT0gImFwaS9oaXN0b3J5IiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAg
ICBwYXJhbXMgPSB1cmxsaWIucGFyc2UucGFyc2VfcXMoCiAgICAgICAgICAgICAgICB1cmxsaWIu
cGFyc2UudXJsc3BsaXQoc2VsZi5wYXRoKS5xdWVyeSwga2VlcF9ibGFua192YWx1ZXM9VHJ1ZQog
ICAgICAgICAgICApCiAgICAgICAgICAgIHJhd19kYXlzID0gcGFyYW1zLmdldCgiZGF5cyIsIFsi
MzAiXSlbMF0uc3RyaXAoKQogICAgICAgICAgICBpZiBub3QgcmF3X2RheXM6CiAgICAgICAgICAg
ICAgICBkYXlzID0gMzAKICAgICAgICAgICAgZWxpZiByYXdfZGF5cy5pc2RpZ2l0KCk6CiAgICAg
ICAgICAgICAgICBkYXlzID0gaW50KHJhd19kYXlzKQogICAgICAgICAgICBlbHNlOgogICAgICAg
ICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKAogICAgICAgICAgICAgICAgICAgIDQwMCwg
ZiJkYXlzIOW/hemhu+aYryAxIOWIsCB7REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVN9IOS5i+mX
tOeahOaVtOaVsOOAgiIKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgdXNlcm5hbWUgPSBw
YXJhbXMuZ2V0KCJ1c2VybmFtZSIsIFsiIl0pWzBdCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fcmVhZG9ubHlfY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAg
ICAgcGF5bG9hZCA9IHdlYl9oaXN0b3J5X3BheWxvYWQoY29ubiwgZGF5cz1kYXlzLCB1c2VybmFt
ZT11c2VybmFtZSkKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAg
ICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvZGlyZWN0LXJ1bGVz
IiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWlu
X3JlYWRvbmx5X2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAg
IHBheWxvYWQgPSBkaXJlY3RfcnVsZXNfYXBpX3BheWxvYWQoY29ubikKICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlm
IHJlc291cmNlID09ICJhcGkvZGlyZWN0LXJ1bGVzIiBhbmQgc2VsZi5jb21tYW5kID09ICJQVVQi
OgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgd2l0aCBz
ZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAg
ICBwYXlsb2FkID0gc2F2ZV9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4sIGRhdGEpCiAgICAgICAg
ICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5k
X2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3Vy
Y2UgPT0gImFwaS91c2VycyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAg
d2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIGFkbWluKToKICAgICAgICAg
ICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHdlYl91c2Vyc19wYXlsb2FkKGNvbm4sIGFkbWlu
KSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvdXNlcnMi
IGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBPU1QiOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNv
bl9ib2R5KCkKICAgICAgICAgICAgdXNlcm5hbWUgPSBkYXRhLmdldCgidXNlcm5hbWUiKQogICAg
ICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgIGlmIG5v
dCBpc2luc3RhbmNlKHVzZXJuYW1lLCBzdHIpIG9yIG5vdCBVU0VSTkFNRV9SRS5mdWxsbWF0Y2go
dXNlcm5hbWUpOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIueU
qOaIt+WQjeWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+es
pu+8jOmVv+W6piAxLTMy44CCIikKICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwg
Ym9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAg
ICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/pop3luqblv4Xp
obvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0LjgIIiKQogICAgICAgICAgICBub3RlID0gcGFyc2Vf
bm90ZShkYXRhLmdldCgibm90ZSIsICIiKSkgaWYgIm5vdGUiIGluIGRhdGEgZWxzZSAiIgogICAg
ICAgICAgICBleHBpcmVzX2F0ID0gcGFyc2VfZXhwaXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19h
dCIsICIiKSkgaWYgImV4cGlyZXNfYXQiIGluIGRhdGEgZWxzZSAiIgogICAgICAgICAgICBzdWJf
bW9kZSA9IHBhcnNlX3N1Yl9tb2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIsICJjYW1wdXMiKSkgaWYg
InN1Yl9tb2RlIiBpbiBkYXRhIGVsc2UgImNhbXB1cyIKICAgICAgICAgICAgd2l0aCBzZWxmLl9h
ZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBpZiBj
b25uLmV4ZWN1dGUoIlNFTEVDVCAxIEZST00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9PyIsICh1c2Vy
bmFtZSwpKS5mZXRjaG9uZSgpOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDksICLnlKjmiLflt7LlrZjlnKjjgIIiKQogICAgICAgICAgICAgICAgc2VsZi5fcXVp
ZXRfY2FsbCgKICAgICAgICAgICAgICAgICAgICBjbWRfYWRkLAogICAgICAgICAgICAgICAgICAg
IGNvbm4sCiAgICAgICAgICAgICAgICAgICAgYXJncGFyc2UuTmFtZXNwYWNlKAogICAgICAgICAg
ICAgICAgICAgICAgICB1c2VybmFtZT11c2VybmFtZSwKICAgICAgICAgICAgICAgICAgICAgICAg
cXVvdGFfZ2I9c3RyKHF1b3RhX2diKSwKICAgICAgICAgICAgICAgICAgICAgICAgbm90ZT1ub3Rl
LAogICAgICAgICAgICAgICAgICAgICAgICBleHBpcmVzX2F0PWV4cGlyZXNfYXQsCiAgICAgICAg
ICAgICAgICAgICAgICAgIHN1Yl9tb2RlPXN1Yl9tb2RlLAogICAgICAgICAgICAgICAgICAgICks
CiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDEsIHsib2si
OiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkv
c2VydmVyLXF1b3RhIiBhbmQgc2VsZi5jb21tYW5kID09ICJQQVRDSCI6CiAgICAgICAgICAgIGRh
dGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICBoYXNfcXVvdGEgPSAicXVvdGFfdGIi
IGluIGRhdGEKICAgICAgICAgICAgaGFzX3Jlc2V0X2RheSA9ICJiaWxsaW5nX3Jlc2V0X2RheSIg
aW4gZGF0YQogICAgICAgICAgICBoYXNfYXV0b19kaXNhYmxlID0gImF1dG9fZGlzYWJsZV9vdmVy
X3F1b3RhIiBpbiBkYXRhCiAgICAgICAgICAgIGlmIG5vdCAoaGFzX3F1b3RhIG9yIGhhc19yZXNl
dF9kYXkgb3IgaGFzX2F1dG9fZGlzYWJsZSk6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b5LiA5Liq5pyJ5pWI55qE5pyN5Yqh5Zmo6YWN
6aKd5oiW6LSm5Y2V6K6+572u5a2X5q6144CCIikKICAgICAgICAgICAgcXVvdGFfYnl0ZXM6IGlu
dCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlmIGhhc19xdW90YToKICAgICAgICAgICAgICAg
IHF1b3RhX3RiID0gZGF0YS5nZXQoInF1b3RhX3RiIikKICAgICAgICAgICAgICAgIGlmIGlzaW5z
dGFuY2UocXVvdGFfdGIsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX3RiLCAoc3RyLCBp
bnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgIuacjeWKoeWZqOaciOa1gemHj+W/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBUQuOAgiIp
CiAgICAgICAgICAgICAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3NlcnZlcl9xdW90YV90YihzdHIo
cXVvdGFfdGIpKQogICAgICAgICAgICByZXNldF9kYXk6IGludCB8IE5vbmUgPSBOb25lCiAgICAg
ICAgICAgIGlmIGhhc19yZXNldF9kYXk6CiAgICAgICAgICAgICAgICByZXNldF9kYXkgPSBwYXJz
ZV9iaWxsaW5nX3Jlc2V0X2RheShkYXRhLmdldCgiYmlsbGluZ19yZXNldF9kYXkiKSkKICAgICAg
ICAgICAgYXV0b19kaXNhYmxlOiBib29sIHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFz
X2F1dG9fZGlzYWJsZToKICAgICAgICAgICAgICAgIHJhd19hdXRvID0gZGF0YS5nZXQoImF1dG9f
ZGlzYWJsZV9vdmVyX3F1b3RhIikKICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHJh
d19hdXRvLCBib29sKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAwLCAiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEg5b+F6aG75piv5biD5bCU5YC844CCIikKICAg
ICAgICAgICAgICAgIGF1dG9fZGlzYWJsZSA9IHJhd19hdXRvCiAgICAgICAgICAgIHdpdGggc2Vs
Zi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAg
aWYgcXVvdGFfYnl0ZXMgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0X3NlcnZl
cl9tb250aGx5X3F1b3RhKGNvbm4sIHF1b3RhX2J5dGVzKQogICAgICAgICAgICAgICAgaWYgcmVz
ZXRfZGF5IGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9iaWxsaW5nX3Jlc2V0
X2RheShjb25uLCByZXNldF9kYXkpCiAgICAgICAgICAgICAgICBpZiBhdXRvX2Rpc2FibGUgaXMg
bm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0X2F1dG9fZGlzYWJsZV9vdmVyX3F1b3Rh
KGNvbm4sIGF1dG9fZGlzYWJsZSkKICAgICAgICAgICAgICAgIGlmIGF1dG9fZGlzYWJsZSBpcyBU
cnVlOgogICAgICAgICAgICAgICAgICAgIHBvbGljeV9jaGFuZ2VkLCByZW1vdmVkX3BvcnRzID0g
ZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgaWYgcG9saWN5
X2NoYW5nZWQ6CiAgICAgICAgICAgICAgICAgICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVt
b3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAgICAgICAgICAgICAgICAgZWxp
ZiBxdW90YV9ieXRlcyBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICAgICAgcmVuZGVy
X3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAgICAgIGVsaWYgcXVvdGFfYnl0ZXMgaXMg
bm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikK
ICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9KQogICAgICAgICAg
ICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10r
KS9yZXNldC1jcmVkZW50aWFscyIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxm
LmNvbW1hbmQgPT0gIlBPU1QiOgogICAgICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRl
cnMoKQogICAgICAgICAgICB1c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdy
b3VwKDEpKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29u
biwgX2FkbWluKToKICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVz
ZXJuYW1lKQogICAgICAgICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAgICAg
ICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLkuI3og73lnKjnvZHpobXkuK3ph43n
va7nrqHnkIblkZjlh63mja7jgIIiKQogICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25u
LCByZW5kZXI9RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgbmV3
X3Rva2VuID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICAgICAgICAgICAgICBuZXdfcGFzc3dv
cmQgPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgK
ICAgICAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCB0b2tlbj0/LCBwYXNzd29yZD0/
LCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgKG5ld190b2tl
biwgbmV3X3Bhc3N3b3JkLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICAp
CiAgICAgICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICBhcHBseV9ydW50
aW1lKGNvbm4pCiAgICAgICAgICAgICAgICB1cGRhdGVkX3JvdyA9IGdldF91c2VyKGNvbm4sIHVz
ZXJuYW1lKQogICAgICAgICAgICAgICAgc3Vic2NyaXB0aW9uID0gdXNlcl9saW5rKHVwZGF0ZWRf
cm93KQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZSwgInVzZXJu
YW1lIjogdXNlcm5hbWUsICJzdWJzY3JpcHRpb24iOiBzdWJzY3JpcHRpb259KQogICAgICAgICAg
ICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10r
KS9kaXJlY3QtcnVsZXMiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21t
YW5kID09ICJQQVRDSCI6CiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVv
dGUobWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQog
ICAgICAgICAgICBncm91cHMgPSB2YWxpZGF0ZV9kaXJlY3RfcnVsZV9ncm91cHNfaW5wdXQoZGF0
YS5nZXQoImdyb3VwcyIpKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24o
KSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2Vy
KGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAg
ICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0/LCB1cGRhdGVk
X2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgKGpzb24uZHVtcHMoZ3JvdXBz
LCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAg
ICAgICAgICApCiAgICAgICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICBy
ZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAw
LCB7Im9rIjogVHJ1ZSwgInVzZXJuYW1lIjogdXNlcm5hbWUsICJkaXJlY3RfcnVsZV9ncm91cHMi
OiBncm91cHN9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0
Y2gociJhcGkvdXNlcnMvKFteL10rKS8ocXVvdGF8c3RhdHVzfHByb2ZpbGUpIiwgcmVzb3VyY2Up
CiAgICAgICAgaWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAg
ICB1c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAg
ICAgICBvcGVyYXRpb24gPSBtYXRjaC5ncm91cCgyKQogICAgICAgICAgICBkYXRhID0gc2VsZi5f
anNvbl9ib2R5KCkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMg
KGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25u
LCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIG9wZXJhdGlvbiA9PSAicXVvdGEiOgogICAg
ICAgICAgICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAgICAgICAg
ICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX2diLCBib29sKSBvciBub3QgaXNpbnN0YW5j
ZShxdW90YV9nYiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM
5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKGNt
ZF9xdW90YSwgY29ubiwgYXJncGFyc2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1lLCBxdW90
YV9nYj1zdHIocXVvdGFfZ2IpKSkKICAgICAgICAgICAgICAgIGVsaWYgb3BlcmF0aW9uID09ICJz
dGF0dXMiOgogICAgICAgICAgICAgICAgICAgIGVuYWJsZWQgPSBkYXRhLmdldCgiZW5hYmxlZCIp
CiAgICAgICAgICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZW5hYmxlZCwgYm9vbCk6CiAg
ICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJlbmFibGVk
IOW/hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgICAgICAgICAgICAgaWYgcm93WyJpc19h
ZG1pbiJdOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAz
LCAi5LiN6IO95Zyo572R6aG15Lit5YGc55So566h55CG5ZGY44CCIikKICAgICAgICAgICAgICAg
ICAgICBzZWxmLl9xdWlldF9jYWxsKGNtZF90b2dnbGUsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFj
ZSh1c2VybmFtZT11c2VybmFtZSksIGVuYWJsZWQpCiAgICAgICAgICAgICAgICBlbHNlOgogICAg
ICAgICAgICAgICAgICAgIHVwZGF0ZXM6IGRpY3Rbc3RyLCBvYmplY3RdID0ge30KICAgICAgICAg
ICAgICAgICAgICBpZiAicXVvdGFfZ2IiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAg
IHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAgICAgICAgICAgICAgICAgICAgICAg
aWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2Is
IChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/pop3luqblv4XpobvmmK/mlbDlrZfvvIzljZXkvY3k
uLogR0LjgIIiKQogICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJxdW90YV9ieXRlcyJd
ID0gcGFyc2VfcXVvdGFfZ2Ioc3RyKHF1b3RhX2diKSkKICAgICAgICAgICAgICAgICAgICBpZiAi
bm90ZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sibm90ZSJdID0g
cGFyc2Vfbm90ZShkYXRhLmdldCgibm90ZSIpKQogICAgICAgICAgICAgICAgICAgIGlmICJleHBp
cmVzX2F0IiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJleHBpcmVz
X2F0Il0gPSAiIiBpZiByb3dbImlzX2FkbWluIl0gZWxzZSBwYXJzZV9leHBpcmVzX2F0KGRhdGEu
Z2V0KCJleHBpcmVzX2F0IikpCiAgICAgICAgICAgICAgICAgICAgaWYgInN1Yl9tb2RlIiBpbiBk
YXRhOgogICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJzdWJfbW9kZSJdID0gcGFyc2Vf
c3ViX21vZGUoZGF0YS5nZXQoInN1Yl9tb2RlIikpCiAgICAgICAgICAgICAgICAgICAgaWYgbm90
IHVwZGF0ZXM6CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0
MDAsICLor7foh7PlsJHmj5DkvpvkuIDkuKropoHkv67mlLnnmoTnlKjmiLflsZ7mgKfjgIIiKQog
ICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZv
cmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJ1cGRhdGVkX2F0
Il0gPSBub3dfaXNvKCkKICAgICAgICAgICAgICAgICAgICBhc3NpZ25tZW50cyA9ICIsICIuam9p
bihmIntjb2x9PT8iIGZvciBjb2wgaW4gdXBkYXRlcykKICAgICAgICAgICAgICAgICAgICBjb25u
LmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgICAgIGYiVVBEQVRFIHVzZXJzIFNFVCB7YXNz
aWdubWVudHN9IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAgICAgICAoKnVwZGF0ZXMu
dmFsdWVzKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICAgICAgKQogICAgICAgICAgICAg
ICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICAgICAgICAgICAgICB1cGRhdGVkID0gZ2V0X3Vz
ZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICAgICAgcmVjb3ZlcmVkID0gbWF5YmVf
cmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpCiAgICAgICAgICAgICAgICAgICAgaWYgcmVjb3Zl
cmVkOgogICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICAgICAg
ICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAgcG9saWN5X2NoYW5nZWQs
IHJlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICAgICAg
ICAgICAgICAgICAgaWYgcG9saWN5X2NoYW5nZWQ6CiAgICAgICAgICAgICAgICAgICAgICAgICAg
ICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBOb25l
KQogICAgICAgICAgICAgICAgICAgICAgICBlbGlmIGFueShrIGluIHVwZGF0ZXMgZm9yIGsgaW4g
KCJxdW90YV9ieXRlcyIsICJleHBpcmVzX2F0IiwgInN1Yl9tb2RlIikpOgogICAgICAgICAgICAg
ICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAg
ICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10rKSIsIHJlc291cmNlKQog
ICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkRFTEVURSI6CiAgICAgICAgICAg
IHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJs
bGliLnBhcnNlLnVucXVvdGUobWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIHdpdGggc2VsZi5f
YWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93
ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiByb3db
ImlzX2FkbWluIl06CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MywgIuS4jeiDveWIoOmZpOW9k+WJjeeuoeeQhuWRmOOAgiIpCiAgICAgICAgICAgICAgICBzZWxm
Ll9xdWlldF9jYWxsKGNtZF9kZWxldGUsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFt
ZT11c2VybmFtZSwgeWVzPVRydWUpKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7
Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDA0LCAi6aG16Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikKCiAgICBkZWYgX2hhbmRs
ZShzZWxmKSAtPiBOb25lOgogICAgICAgIF9yZWxvYWRfbG9jYWwuZGVmZXIgPSBUcnVlCiAgICAg
ICAgX3JlbG9hZF9sb2NhbC5wZW5kaW5nID0gRmFsc2UKICAgICAgICB0cnk6CiAgICAgICAgICAg
IHNlbGYuX2Rpc3BhdGNoKCkKICAgICAgICBleGNlcHQgV2ViUmVxdWVzdEVycm9yIGFzIGV4YzoK
ICAgICAgICAgICAgc2VsZi5fZXJyb3IoZXhjLnN0YXR1cywgc3RyKGV4YykpCiAgICAgICAgZXhj
ZXB0IE1hbmFnZXJFcnJvciBhcyBleGM6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKDQwMCwgc3Ry
KGV4YykpCiAgICAgICAgZXhjZXB0IChPU0Vycm9yLCBzcWxpdGUzLkVycm9yLCBzdWJwcm9jZXNz
LlN1YnByb2Nlc3NFcnJvcik6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKDUwMCwgIuacjeWKoeWZ
qOWkhOeQhuivt+axguWksei0peOAguivt+afpeeciyBzYi11c2VyLXdlYiDmnI3liqHml6Xlv5fj
gIIiKQogICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgIHBlbmRpbmcgPSBib29sKGdldGF0dHIo
X3JlbG9hZF9sb2NhbCwgInBlbmRpbmciLCBGYWxzZSkpCiAgICAgICAgICAgIF9yZWxvYWRfbG9j
YWwuZGVmZXIgPSBGYWxzZQogICAgICAgICAgICBfcmVsb2FkX2xvY2FsLnBlbmRpbmcgPSBGYWxz
ZQogICAgICAgICAgICBpZiBwZW5kaW5nOgogICAgICAgICAgICAgICAgc2NoZWR1bGVfZGVmZXJy
ZWRfc2luZ19ib3hfcmVsb2FkKCkKCiAgICBkb19HRVQgPSBfaGFuZGxlCiAgICBkb19QT1NUID0g
X2hhbmRsZQogICAgZG9fUFVUID0gX2hhbmRsZQogICAgZG9fUEFUQ0ggPSBfaGFuZGxlCiAgICBk
b19ERUxFVEUgPSBfaGFuZGxlCgoKZGVmIGNyZWF0ZV93ZWJfc2VydmVyKHBvcnQ6IGludCA9IFdF
Ql9QT1JULCBob3N0OiBzdHIgPSBXRUJfSE9TVCkgLT4gU2JVc2VyV2ViU2VydmVyOgogICAgcmV0
dXJuIFNiVXNlcldlYlNlcnZlcigoaG9zdCwgcG9ydCksIEFkbWluV2ViSGFuZGxlcikKCgpkZWYg
Y21kX3dlYihhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgMSA8
PSBhcmdzLnBvcnQgPD0gNjU1MzU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnvZHpobXm
nI3liqHnq6/lj6Plv4XpobvlnKggMS02NTUzNSDkuYvpl7TjgIIiKQogICAgaWYgbm90IEFETUlO
X1BBR0VfUEFUSC5pc19maWxlKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi566h55CG
5ZGY6aG16Z2i5paH5Lu25LiN5a2Y5Zyo77yae0FETUlOX1BBR0VfUEFUSH0iKQogICAgd2l0aCBj
b250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgpKToKICAgICAgICBwYXNzCiAgICBzZXJ2ZXIgPSBj
cmVhdGVfd2ViX3NlcnZlcihhcmdzLnBvcnQpCiAgICBwcmludChmIueuoeeQhuWRmOe9kemhteac
jeWKoeato+WcqOebkeWQrCB7V0VCX0hPU1R9OnthcmdzLnBvcnR9IiwgZmx1c2g9VHJ1ZSkKICAg
IHRyeToKICAgICAgICBzZXJ2ZXIuc2VydmVfZm9yZXZlcihwb2xsX2ludGVydmFsPTAuNSkKICAg
IGV4Y2VwdCBLZXlib2FyZEludGVycnVwdDoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAg
ICAgIHNlcnZlci5zZXJ2ZXJfY2xvc2UoKQoKCmRlZiBidWlsZF9wYXJzZXIoKSAtPiBhcmdwYXJz
ZS5Bcmd1bWVudFBhcnNlcjoKICAgIHBhcnNlciA9IGFyZ3BhcnNlLkFyZ3VtZW50UGFyc2VyKHBy
b2c9InNiLXVzZXIiLCBkZXNjcmlwdGlvbj0ic2luZy1ib3ggSHlzdGVyaWEyL1RVSUMg5aSa55So
5oi35LiO5rWB6YeP566h55CGIikKICAgIHN1YiA9IHBhcnNlci5hZGRfc3VicGFyc2VycyhkZXN0
PSJjb21tYW5kIiwgcmVxdWlyZWQ9VHJ1ZSkKICAgIHN1Yi5hZGRfcGFyc2VyKCJpbml0IiwgaGVs
cD0i5Yid5aeL5YyW5pWw5o2u5bqT5LiO6K6h5pWw6KeE5YiZIikKICAgIGFkZCA9IHN1Yi5hZGRf
cGFyc2VyKCJhZGQiLCBoZWxwPSLliJvlu7rnlKjmiLfvvJvnrKzkuIDkuKrnlKjmiLfoh6rliqjm
iJDkuLrnrqHnkIblkZgiKQogICAgYWRkLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgYWRk
LmFkZF9hcmd1bWVudCgicXVvdGFfZ2IiLCBoZWxwPSLmtYHph4/pop3luqbvvIzljZXkvY0gR0Lv
vJswIOihqOekuuS4jemZkOmHjyIpCiAgICBzdWIuYWRkX3BhcnNlcigibGlzdCIsIGhlbHA9IuWI
l+WHuuWFqOmDqOeUqOaIt+WSjOaAu+a1gemHjyIpCiAgICBzaG93ID0gc3ViLmFkZF9wYXJzZXIo
InNob3ciLCBoZWxwPSLmn6XnnIvnlKjmiLfjgIHlr4bnoIHlkozorqLpmIUgVVJMIikKICAgIHNo
b3cuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YSA9IHN1Yi5hZGRfcGFyc2VyKCJx
dW90YSIsIGhlbHA9IuS/ruaUueeUqOaIt+a1gemHj+mineW6piIpCiAgICBxdW90YS5hZGRfYXJn
dW1lbnQoInVzZXJuYW1lIikKICAgIHF1b3RhLmFkZF9hcmd1bWVudCgicXVvdGFfZ2IiKQogICAg
cmVzZXQgPSBzdWIuYWRkX3BhcnNlcigicmVzZXQiLCBoZWxwPSLmuIXpm7bnlKjmiLfntK/orqHm
tYHph48iKQogICAgcmVzZXQuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBlbmFibGUgPSBz
dWIuYWRkX3BhcnNlcigiZW5hYmxlIiwgaGVscD0i5ZCv55So55So5oi3IikKICAgIGVuYWJsZS5h
ZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGRpc2FibGUgPSBzdWIuYWRkX3BhcnNlcigiZGlz
YWJsZSIsIGhlbHA9IuWBnOeUqOeUqOaItyIpCiAgICBkaXNhYmxlLmFkZF9hcmd1bWVudCgidXNl
cm5hbWUiKQogICAgZGVsZXRlID0gc3ViLmFkZF9wYXJzZXIoImRlbGV0ZSIsIGhlbHA9IuWIoOmZ
pOeUqOaItyIpCiAgICBkZWxldGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkZWxldGUu
YWRkX2FyZ3VtZW50KCItLXllcyIsIGFjdGlvbj0ic3RvcmVfdHJ1ZSIpCiAgICByb3RhdGVfdG9r
ZW4gPSBzdWIuYWRkX3BhcnNlcigicm90YXRlLXRva2VuIiwgaGVscD0i6L2u5o2i6K6i6ZiFIFVS
TCIpCiAgICByb3RhdGVfdG9rZW4uYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICByb3RhdGVf
cGFzc3dvcmQgPSBzdWIuYWRkX3BhcnNlcigicm90YXRlLXBhc3N3b3JkIiwgaGVscD0i6L2u5o2i
IEh5c3RlcmlhMi9UVUlDIOWvhueggSIpCiAgICByb3RhdGVfcGFzc3dvcmQuYWRkX2FyZ3VtZW50
KCJ1c2VybmFtZSIpCiAgICBzdWIuYWRkX3BhcnNlcigiY29sbGVjdCIsIGhlbHA9YXJncGFyc2Uu
U1VQUFJFU1MpCiAgICBzdWIuYWRkX3BhcnNlcigiY2xlYW51cCIsIGhlbHA9YXJncGFyc2UuU1VQ
UFJFU1MpCiAgICBzdWIuYWRkX3BhcnNlcigicmVuZGVyIiwgaGVscD0i6YeN5bu65YWo6YOo55So
5oi36YWN572uIikKICAgIHN1Yi5hZGRfcGFyc2VyKCJsb2dpbi11cmwiLCBoZWxwPSLnlJ/miJAg
NSDliIbpkp/mnInmlYjnmoTkuIDmrKHmgKfnrqHnkIblkZjnvZHpobXnmbvlvZXpk77mjqUiKQog
ICAgd2ViID0gc3ViLmFkZF9wYXJzZXIoIndlYiIsIGhlbHA9Iui/kOihjOS7hemZkOacrOacuuiu
v+mXrueahOeuoeeQhuWRmOe9kemhteWQjuerryIpCiAgICB3ZWIuYWRkX2FyZ3VtZW50KCItLXBv
cnQiLCB0eXBlPWludCwgZGVmYXVsdD1XRUJfUE9SVCkKICAgIHJldHVybiBwYXJzZXIKCgpkZWYg
bWFpbigpIC0+IGludDoKICAgIG9zLnVtYXNrKDBvMDc3KQogICAgcGFyc2VyID0gYnVpbGRfcGFy
c2VyKCkKICAgIGFyZ3MgPSBwYXJzZXIucGFyc2VfYXJncygpCiAgICB0cnk6CiAgICAgICAgaWYg
YXJncy5jb21tYW5kID09ICJ3ZWIiOgogICAgICAgICAgICBjbWRfd2ViKGFyZ3MpCiAgICAgICAg
ICAgIHJldHVybiAwCiAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgd2l0
aCBjb25uZWN0KCkgYXMgY29ubjoKICAgICAgICAgICAgICAgIGhhbmRsZXJzID0gewogICAgICAg
ICAgICAgICAgICAgICJpbml0IjogY21kX2luaXQsCiAgICAgICAgICAgICAgICAgICAgImFkZCI6
IGNtZF9hZGQsCiAgICAgICAgICAgICAgICAgICAgImxpc3QiOiBjbWRfbGlzdCwKICAgICAgICAg
ICAgICAgICAgICAic2hvdyI6IGNtZF9zaG93LAogICAgICAgICAgICAgICAgICAgICJxdW90YSI6
IGNtZF9xdW90YSwKICAgICAgICAgICAgICAgICAgICAicmVzZXQiOiBjbWRfcmVzZXQsCiAgICAg
ICAgICAgICAgICAgICAgImVuYWJsZSI6IGxhbWJkYSBjLCBhOiBjbWRfdG9nZ2xlKGMsIGEsIFRy
dWUpLAogICAgICAgICAgICAgICAgICAgICJkaXNhYmxlIjogbGFtYmRhIGMsIGE6IGNtZF90b2dn
bGUoYywgYSwgRmFsc2UpLAogICAgICAgICAgICAgICAgICAgICJkZWxldGUiOiBjbWRfZGVsZXRl
LAogICAgICAgICAgICAgICAgICAgICJyb3RhdGUtdG9rZW4iOiBsYW1iZGEgYywgYTogY21kX3Jv
dGF0ZShjLCBhLCAidG9rZW4iKSwKICAgICAgICAgICAgICAgICAgICAicm90YXRlLXBhc3N3b3Jk
IjogbGFtYmRhIGMsIGE6IGNtZF9yb3RhdGUoYywgYSwgInBhc3N3b3JkIiksCiAgICAgICAgICAg
ICAgICAgICAgImNvbGxlY3QiOiBjbWRfY29sbGVjdCwKICAgICAgICAgICAgICAgICAgICAiY2xl
YW51cCI6IGNtZF9jbGVhbnVwLAogICAgICAgICAgICAgICAgICAgICJyZW5kZXIiOiBjbWRfcmVu
ZGVyLAogICAgICAgICAgICAgICAgICAgICJsb2dpbi11cmwiOiBjbWRfbG9naW5fdXJsLAogICAg
ICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgaGFuZGxlcnNbYXJncy5jb21tYW5kXShjb25u
LCBhcmdzKQogICAgICAgIHJldHVybiAwCiAgICBleGNlcHQgKE1hbmFnZXJFcnJvciwgT1NFcnJv
ciwgc3FsaXRlMy5FcnJvciwgc3VicHJvY2Vzcy5TdWJwcm9jZXNzRXJyb3IpIGFzIGV4YzoKICAg
ICAgICBwcmludChmIumUmeivr++8mntleGN9IiwgZmlsZT1zeXMuc3RkZXJyKQogICAgICAgIHJl
dHVybiAxCgoKaWYgX19uYW1lX18gPT0gIl9fbWFpbl9fIjoKICAgIHJhaXNlIFN5c3RlbUV4aXQo
bWFpbigpKQo=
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
dCk7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1sZyk7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsg
b3ZlcmZsb3c6IGhpZGRlbjsKICAgICAgdHJhbnNpdGlvbjogb3BhY2l0eSAuMnMgZWFzZSwgdHJh
bnNmb3JtIC4ycyBlYXNlOwogICAgfQogICAgZGlhbG9nLmRsZy1jbG9zaW5nIHsgb3BhY2l0eTog
MDsgdHJhbnNmb3JtOiBzY2FsZSguOTYpOyBwb2ludGVyLWV2ZW50czogbm9uZTsgfQogICAgZGlh
bG9nLmRsZy1zaGFrZSwgLmRyYXdlci5kbGctc2hha2UgeyBhbmltYXRpb246IGRsZ1NoYWtlIC4z
MnMgZWFzZTsgfQogICAgQGtleWZyYW1lcyBkbGdTaGFrZSB7CiAgICAgIDAlLDEwMCUgeyB0cmFu
c2Zvcm06IHRyYW5zbGF0ZVgoMCk7IH0KICAgICAgMjAlLDYwJSB7IHRyYW5zZm9ybTogdHJhbnNs
YXRlWCgtNnB4KTsgfQogICAgICA0MCUsODAlIHsgdHJhbnNmb3JtOiB0cmFuc2xhdGVYKDZweCk7
IH0KICAgIH0KICAgIGRpYWxvZzo6YmFja2Ryb3AgeyBiYWNrZ3JvdW5kOiByZ2JhKDAsMCwwLC4z
Nik7IGJhY2tkcm9wLWZpbHRlcjogYmx1cigycHgpOyB0cmFuc2l0aW9uOiBvcGFjaXR5IC4ycyBl
YXNlOyB9CiAgICBkaWFsb2cuZGxnLWNsb3Npbmc6OmJhY2tkcm9wIHsgb3BhY2l0eTogMDsgfQoK
ICAgIC8qIEZyb3N0ZWQgQXN5bmMgQWN0aW9uIE92ZXJsYXkgaW5zaWRlIERpYWxvZ3MgLyBEcmF3
ZXIgKi8KICAgIC5hc3luYy1vdmVybGF5IHsKICAgICAgcG9zaXRpb246IGFic29sdXRlOyBpbnNl
dDogMDsgei1pbmRleDogMzA7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBj
b2x1bW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogY2VudGVyOyBnYXA6
IDEycHg7CiAgICAgIHBhZGRpbmc6IDI0cHg7IHRleHQtYWxpZ246IGNlbnRlcjsKICAgICAgYmFj
a2dyb3VuZDogcmdiYSgyNTUsIDI1NSwgMjU1LCAuODYpOwogICAgICBiYWNrZHJvcC1maWx0ZXI6
IGJsdXIoNnB4KTsKICAgICAgLXdlYmtpdC1iYWNrZHJvcC1maWx0ZXI6IGJsdXIoNnB4KTsKICAg
ICAgYm9yZGVyLXJhZGl1czogaW5oZXJpdDsKICAgICAgb3BhY2l0eTogMDsgdHJhbnNpdGlvbjog
b3BhY2l0eSAuMThzIGVhc2U7CiAgICB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJdIC5hc3luYy1v
dmVybGF5IHsgYmFja2dyb3VuZDogcmdiYSgyNCwgMjQsIDI3LCAuODYpOyB9CiAgICAuYXN5bmMt
b3ZlcmxheS5zaG93IHsgb3BhY2l0eTogMTsgfQogICAgLmFzeW5jLXNwaW5uZXIgewogICAgICB3
aWR0aDogMzhweDsgaGVpZ2h0OiAzOHB4OyBib3JkZXItcmFkaXVzOiA1MCU7CiAgICAgIGJvcmRl
cjogM3B4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItdG9wLWNvbG9yOiB2YXIoLS1hY2NlbnQp
OwogICAgICBhbmltYXRpb246IGFzeW5jU3BpbiAuNzVzIGxpbmVhciBpbmZpbml0ZTsKICAgIH0K
ICAgIEBrZXlmcmFtZXMgYXN5bmNTcGluIHsgdG8geyB0cmFuc2Zvcm06IHJvdGF0ZSgzNjBkZWcp
OyB9IH0KICAgIC5hc3luYy1jaGVjayB7CiAgICAgIHdpZHRoOiA0NHB4OyBoZWlnaHQ6IDQ0cHg7
IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgZGlzcGxheTogZ3JpZDsgcGxhY2UtaXRlbXM6IGNl
bnRlcjsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tZ29vZC1zb2Z0KTsgY29sb3I6IHZhcigtLWdv
b2QpOwogICAgICBhbmltYXRpb246IGFzeW5jUG9wIC4yNHMgY3ViaWMtYmV6aWVyKC4yMiwgMSwg
LjM2LCAxKTsKICAgIH0KICAgIEBrZXlmcmFtZXMgYXN5bmNQb3AgeyAwJSB7IHRyYW5zZm9ybTog
c2NhbGUoLjY1KTsgb3BhY2l0eTogMDsgfSAxMDAlIHsgdHJhbnNmb3JtOiBzY2FsZSgxKTsgb3Bh
Y2l0eTogMTsgfSB9CiAgICAuYXN5bmMtY2hlY2sgc3ZnIHsgd2lkdGg6IDI0cHg7IGhlaWdodDog
MjRweDsgfQogICAgLmFzeW5jLWNoZWNrIHBhdGggewogICAgICBzdHJva2UtZGFzaGFycmF5OiAz
Njsgc3Ryb2tlLWRhc2hvZmZzZXQ6IDM2OwogICAgICBhbmltYXRpb246IGFzeW5jRHJhdyAuMjhz
IC4wNnMgZWFzZSBmb3J3YXJkczsKICAgIH0KICAgIEBrZXlmcmFtZXMgYXN5bmNEcmF3IHsgdG8g
eyBzdHJva2UtZGFzaG9mZnNldDogMDsgfSB9CiAgICAuYXN5bmMtdGl0bGUgeyBmb250LXNpemU6
IDE1cHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLmFzeW5j
LXN1YiB7IGZvbnQtc2l6ZTogMTJweDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLmRpYWxv
Zy1ib2R5IHsgcGFkZGluZzogMjJweDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNv
bHVtbjsgZ2FwOiAxNHB4OyB9CiAgICAuZGlhbG9nLXRpdGxlIHsgbWFyZ2luOiAwOyBmb250LXNp
emU6IDE3cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kaWFsb2ctY29weSB7IG1hcmdpbjog
MDsgZm9udC1zaXplOiAxM3B4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBsaW5lLWhlaWdodDogMS41
NTsgfQogICAgLmRpYWxvZy1hY3Rpb25zIHsgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50
OiBmbGV4LWVuZDsgZ2FwOiA4cHg7IG1hcmdpbi10b3A6IDRweDsgfQogICAgLm1vbm8tYm94IHsK
ICAgICAgd2lkdGg6IDEwMCU7IHBhZGRpbmc6IDlweCAxMXB4OyBib3JkZXItcmFkaXVzOiA5cHg7
CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1z
dXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtZmFtaWx5OiB1aS1tb25v
c3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyBmb250LXNpemU6IDEy
cHg7CiAgICAgIHdvcmQtYnJlYWs6IGJyZWFrLWFsbDsKICAgIH0KCiAgICAvKiBDdXN0b20gRGF0
ZSBQaWNrZXIgKi8KICAgIC5kYXRlLXRyaWdnZXIgewogICAgICBjdXJzb3I6IHBvaW50ZXI7IGNh
cmV0LWNvbG9yOiB0cmFuc3BhcmVudDsgdXNlci1zZWxlY3Q6IG5vbmU7CiAgICB9CiAgICAuZHAt
bWFzayB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgaW5zZXQ6IDA7IHotaW5kZXg6IDg5OyBiYWNr
Z3JvdW5kOiB0cmFuc3BhcmVudDsgZGlzcGxheTogbm9uZTsKICAgIH0KICAgIC5kcC1tYXNrLm9w
ZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLXBvcG92ZXIgewogICAgICBwb3NpdGlvbjog
Zml4ZWQ7IHotaW5kZXg6IDkwOyB3aWR0aDogMjk2cHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigt
LXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czog
MTRweDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsgcGFkZGluZzogMTJweDsg
ZGlzcGxheTogbm9uZTsgdXNlci1zZWxlY3Q6IG5vbmU7CiAgICB9CiAgICAuZHAtcG9wb3Zlci5v
cGVuIHsgZGlzcGxheTogYmxvY2s7IH0KICAgIC5kcC1oZWFkIHsKICAgICAgZGlzcGxheTogZmxl
eDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBn
YXA6IDZweDsKICAgICAgbWFyZ2luLWJvdHRvbTogMTBweDsKICAgIH0KICAgIC5kcC1uYXYtZ3Jv
dXAgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDRweDsgfQogICAg
LmRwLWljb24tYnRuIHsKICAgICAgd2lkdGg6IDI4cHg7IGhlaWdodDogMjhweDsgcGFkZGluZzog
MDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFweCBzb2xpZCB0cmFuc3BhcmVu
dDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAg
ICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgZm9udC1zaXplOiAx
M3B4OyBsaW5lLWhlaWdodDogMTsKICAgICAgdHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4xNHMs
IGJhY2tncm91bmQgLjE0czsKICAgIH0KICAgIC5kcC1pY29uLWJ0bjpob3Zlcjpub3QoOmRpc2Fi
bGVkKSB7IGJvcmRlci1jb2xvcjogdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLWJnKTsg
fQogICAgLmRwLWljb24tYnRuOmRpc2FibGVkIHsgb3BhY2l0eTogLjMyOyBjdXJzb3I6IG5vdC1h
bGxvd2VkOyB9CiAgICAuZHAtdGl0bGUtZ3JvdXAgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVt
czogY2VudGVyOyBnYXA6IDRweDsgfQogICAgLmRwLXRpdGxlLWJ0biB7CiAgICAgIGJvcmRlcjog
MDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgcGFk
ZGluZzogNHB4IDhweDsgYm9yZGVyLXJhZGl1czogOHB4OyBmb250LXNpemU6IDEzcHg7IGZvbnQt
d2VpZ2h0OiA2NTA7CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IHRy
YW5zaXRpb246IGJhY2tncm91bmQgLjE0cywgY29sb3IgLjE0czsKICAgIH0KICAgIC5kcC10aXRs
ZS1idG46aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0t
YWNjZW50KTsgfQogICAgLmRwLXJhbmdlLWxhYmVsIHsKICAgICAgZm9udC1zaXplOiAxM3B4OyBm
b250LXdlaWdodDogNjUwOyBjb2xvcjogdmFyKC0tdGV4dCk7IGZvbnQtdmFyaWFudC1udW1lcmlj
OiB0YWJ1bGFyLW51bXM7CiAgICB9CiAgICAuZHAtd2Vla2RheXMgewogICAgICBkaXNwbGF5OiBn
cmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg3LCAxZnIpOyBnYXA6IDNweDsKICAg
ICAgbWFyZ2luLWJvdHRvbTogNXB4OyB0ZXh0LWFsaWduOiBjZW50ZXI7IGZvbnQtc2l6ZTogMTFw
eDsgY29sb3I6IHZhcigtLW11dGVkKTsgZm9udC13ZWlnaHQ6IDYwMDsKICAgIH0KICAgIC5kcC1k
YXlzIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoNywgMWZy
KTsgZ2FwOiAzcHg7IH0KICAgIC5kcC1ncmlkLTR4MyB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVt
cGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7IGdhcDogNnB4OyBwYWRkaW5nOiA0cHggMDsg
fQogICAgLmRwLWNlbGwgewogICAgICBoZWlnaHQ6IDMycHg7IHBhZGRpbmc6IDA7IGJvcmRlci1y
YWRpdXM6IDhweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdHJhbnNwYXJlbnQ7IGJhY2tncm91
bmQ6IHRyYW5zcGFyZW50OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTJw
eDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgICAgdHJhbnNpdGlvbjog
YmFja2dyb3VuZCAuMTJzLCBib3JkZXItY29sb3IgLjEycywgY29sb3IgLjEyczsKICAgIH0KICAg
IC5kcC1ncmlkLTR4MyAuZHAtY2VsbCB7IGhlaWdodDogMzhweDsgZm9udC1zaXplOiAxM3B4OyBm
b250LXdlaWdodDogNTAwOyB9CiAgICAuZHAtY2VsbDpob3Zlcjpub3QoOmRpc2FibGVkKSB7IGJh
Y2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IH0KICAgIC5kcC1jZWxsOmRpc2FibGVkIHsgY29s
b3I6IHZhcigtLW11dGVkKTsgb3BhY2l0eTogLjM0OyBjdXJzb3I6IG5vdC1hbGxvd2VkOyB9CiAg
ICAuZHAtY2VsbC5pcy10b2RheSB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgY29sb3I6
IHZhcigtLWFjY2VudCk7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kcC1jZWxsLmlzLXNlbGVj
dGVkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0taW5rKSAhaW1wb3J0YW50OyBjb2xvcjogdmFy
KC0taW5rLWZnKSAhaW1wb3J0YW50OwogICAgICBib3JkZXItY29sb3I6IHZhcigtLWluaykgIWlt
cG9ydGFudDsgZm9udC13ZWlnaHQ6IDcwMDsKICAgIH0KICAgIC5kcC1mb290IHsKICAgICAgZGlz
cGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1i
ZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLXRvcDogMTBweDsgcGFkZGluZy10b3A6IDEw
cHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KICAgIC5kcC1xdWlj
ay1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNXB4OyBm
bGV4LXdyYXA6IHdyYXA7IH0KICAgIC5kcC1xdWljay1idG4gewogICAgICBoZWlnaHQ6IDI2cHg7
IHBhZGRpbmc6IDAgOHB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAgICAgIGJvcmRlcjogMXB4IHNv
bGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFy
KC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDUwMDsgdHJhbnNp
dGlvbjogYWxsIC4xMnM7CiAgICB9CiAgICAuZHAtcXVpY2stYnRuOmhvdmVyIHsgYm9yZGVyLWNv
bG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgYmFja2dyb3VuZDogdmFy
KC0tYWNjZW50LXNvZnQpOyB9CiAgICAuZHAtcXVpY2stYnRuLmNsZWFyIHsgYmFja2dyb3VuZDog
dHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5kcC1xdWljay1idG4uY2xl
YXI6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWRhbmdlcik7IGNvbG9yOiB2YXIoLS1kYW5n
ZXIpOyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IH0KCiAgICAvKiBUb2FzdCAqLwog
ICAgLnRvYXN0IHsKICAgICAgcG9zaXRpb246IGZpeGVkOyByaWdodDogMjJweDsgYm90dG9tOiAy
MHB4OyB6LWluZGV4OiA4MDsKICAgICAgbWF4LXdpZHRoOiBtaW4oNDIwcHgsIGNhbGMoMTAwJSAt
IDQ0cHgpKTsgcGFkZGluZzogMTFweCAxNXB4OyBib3JkZXItcmFkaXVzOiAxMXB4OwogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsgYm94LXNoYWRvdzog
dmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNTAw
OwogICAgICBvcGFjaXR5OiAwOyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVkoOHB4KTsgcG9pbnRlci1l
dmVudHM6IG5vbmU7IHRyYW5zaXRpb246IG9wYWNpdHkgLjJzLCB0cmFuc2Zvcm0gLjJzOwogICAg
fQogICAgLnRvYXN0LnNob3cgeyBvcGFjaXR5OiAxOyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVkoMCk7
IH0KICAgIC50b2FzdC5lcnJvciB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlcik7IGNvbG9yOiAj
ZmZmOyB9CgogICAgLyogRGlyZWN0IFJ1bGVzIExlZnQtUmlnaHQgU3BsaXQgKi8KICAgIC5ydWxl
cy1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3
ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOwogICAgICBnYXA6IDEycHg7IGZsZXgtd3JhcDogd3Jh
cDsgbWFyZ2luLWJvdHRvbTogMTRweDsKICAgIH0KICAgIC5ydWxlcy1zcGxpdCB7CiAgICAgIGRp
c3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMjc2cHggbWlubWF4KDAsIDFmcik7
CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIo
LS1saW5lKTsgYm9yZGVyLXJhZGl1czogMThweDsKICAgICAgb3ZlcmZsb3c6IGhpZGRlbjsgbWlu
LWhlaWdodDogNDYwcHg7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9CiAgICAu
cnVsZXMtbmF2IHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgYm9yZGVyLXJp
Z2h0OiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICAgIHBhZGRpbmc6IDE0cHg7IGRpc3BsYXk6
IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogOHB4OwogICAgfQogICAgLnJ1bGUt
Y2F0IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1j
b250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7CiAgICAgIHBhZGRpbmc6IDExcHggMTNw
eDsgYm9yZGVyLXJhZGl1czogMTJweDsgYm9yZGVyOiAxcHggc29saWQgdHJhbnNwYXJlbnQ7CiAg
ICAgIGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjdXJzb3I6IHBvaW50ZXI7IHRleHQtYWxpZ246
IGxlZnQ7IHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAgLnJ1bGUtY2F0OmhvdmVyIHsg
YmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IH0KICAgIC5ydWxlLWNhdC5hY3RpdmUgeyBiYWNr
Z3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyLWNvbG9yOiB2YXIoLS1saW5lKTsgYm94LXNo
YWRvdzogMCAycHggOHB4IHJnYmEoMCwwLDAsLjA0KTsgfQogICAgLnJ1bGUtY2F0LXRpdGxlIHsg
Zm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xvcjogdmFyKC0tdGV4dCk7IH0K
ICAgIC5ydWxlLWNhdC1zdWIgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7
IG1hcmdpbi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQog
ICAgLnJ1bGVzLWRpdmlkZXIgeyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0tbGluZSk7IG1h
cmdpbjogNHB4OyB9CiAgICAucnVsZXMtZGV0YWlsIHsgcGFkZGluZzogMjBweCAyNHB4OyBkaXNw
bGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7IG1pbi13aWR0aDog
MDsgfQogICAgLnJ1bGVzLWRldGFpbC1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlm
eS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogZmxleC1zdGFydDsgZ2FwOiAx
MnB4OyBmbGV4LXdyYXA6IHdyYXA7CiAgICAgIHBhZGRpbmctYm90dG9tOiAxMnB4OyBib3JkZXIt
Ym90dG9tOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAgICAuYWRkLWJhciB7IGRpc3Bs
YXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyIDE2MHB4IGF1dG87IGdhcDogOHB4
OyB9CiAgICAuYWRkLXByZXZpZXcgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRl
ZCk7IG1hcmdpbi10b3A6IC02cHg7IGZvbnQtZmFtaWx5OiB1aS1tb25vc3BhY2UsIFNGTW9uby1S
ZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyB9CiAgICAuYWRkLXByZXZpZXcub2sgeyBjb2xv
cjogdmFyKC0tYWNjZW50KTsgfQogICAgLmFkZC1wcmV2aWV3LmVyciB7IGNvbG9yOiB2YXIoLS1k
YW5nZXIpOyB9CiAgICAuc2l0ZS1saXN0IHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1j
b2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikpOyBnYXA6IDEwcHg7IH0KICAgIC5zaXRl
LWl0ZW0gewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5
LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgcGFkZGluZzogMTBweCAx
MnB4OyBib3JkZXItcmFkaXVzOiAxMXB4OyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsg
YmFja2dyb3VuZDogdmFyKC0tYmcpOwogICAgICBtaW4td2lkdGg6IDA7CiAgICB9CiAgICAuc2l0
ZS1pdGVtLm9mZiB7IG9wYWNpdHk6IC41MjsgfQogICAgLnNpdGUtbmFtZSB7IGZvbnQtc2l6ZTog
MTNweDsgZm9udC13ZWlnaHQ6IDYwMDsgd29yZC1icmVhazogYnJlYWstd29yZDsgfQogICAgLnNp
dGUtZG9tYWluIHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LWZh
bWlseTogdWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwgQ29uc29sYXMsIG1vbm9zcGFjZTsg
d29yZC1icmVhazogYnJlYWstYWxsOyB9CiAgICAuZ3JwLXBpbGxzIHsgZGlzcGxheTogZmxleDsg
ZmxleC13cmFwOiB3cmFwOyBnYXA6IDZweDsgbWFyZ2luLXRvcDogNnB4OyB9CiAgICAuZ3JwLXBp
bGwgewogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFy
KC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS1tdXRlZCk7CiAgICAgIHBhZGRpbmc6IDRweCAxMHB4
OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA1MDA7
CiAgICAgIHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAgLmdycC1waWxsOmhvdmVyIHsg
Ym9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tdGV4dCk7IH0KICAgIC5n
cnAtcGlsbC5vbiB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgYmFja2dyb3VuZDogdmFy
KC0tYWNjZW50LXNvZnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgZm9udC13ZWlnaHQ6IDYwMDsg
fQogICAgLmdycC1waWxsLmdsb2JhbC1vZmYgeyBvcGFjaXR5OiAuNTI7IGJvcmRlci1zdHlsZTog
ZGFzaGVkOyB9CiAgICAuaW1wLWJveCB7IHBhZGRpbmc6IDlweCAxMXB4OyBib3JkZXItcmFkaXVz
OiAxMHB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBmb250LXNpemU6IDEycHg7IH0K
CiAgICBAbWVkaWEgKG1heC13aWR0aDogOTIwcHgpIHsKICAgICAgLnRvcGJhciB7IGdyaWQtdGVt
cGxhdGUtY29sdW1uczogMWZyOyBqdXN0aWZ5LWl0ZW1zOiBzdGFydDsgfQogICAgICAucGlsbC1u
YXYgeyBvcmRlcjogMzsgfQogICAgICAudG9wLXJpZ2h0IHsgcG9zaXRpb246IGFic29sdXRlOyB0
b3A6IDIwcHg7IHJpZ2h0OiAyNHB4OyB9CiAgICAgIC5vdmVydmlldy1ncmlkLCAudXNlci1jYXJk
cywgLnBsYWNlaG9sZGVyLWdyaWQsIC5ydWxlcy1zcGxpdCwgLnNpdGUtbGlzdCB7IGdyaWQtdGVt
cGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC5ydWxlcy1uYXYgeyBib3JkZXItcmlnaHQ6IDA7
IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgfQogICAgICAuYWRkLWJhciB7
IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC51LXN0YXRzIHsgZ3JpZC10ZW1w
bGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikpOyB9CiAgICB9CiAgPC9zdHls
ZT4KPC9oZWFkPgo8Ym9keT4KICA8ZGl2IGNsYXNzPSJzaGVsbCI+CiAgICA8aGVhZGVyIGNsYXNz
PSJ0b3BiYXIiPgogICAgICA8ZGl2IGNsYXNzPSJicmFuZCI+CiAgICAgICAgPHNwYW4gY2xhc3M9
ImJyYW5kLWRvdCIgaWQ9ImNvbm4tZG90IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PC9zcGFuPgogICAg
ICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImJyYW5k
LXRpdGxlIj7mtYHph4/nrqHnkIbmjqfliLblj7A8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9
ImJyYW5kLXN1YiI+PHNwYW4gaWQ9ImFkbWluLW5hbWUiPueuoeeQhuWRmOmqjOivgeS4rTwvc3Bh
bj4gwrcgPHNwYW4gaWQ9InVwZGF0ZWQiPuato+WcqOi/nuaOpTwvc3Bhbj48L2Rpdj4KICAgICAg
ICA8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8bmF2IGNsYXNzPSJwaWxsLW5hdiIgYXJpYS1s
YWJlbD0i5Li75a+86IiqIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJwaWxsLXRhYiBhY3RpdmUi
IHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9Im1haW4iPuaAu+iniOS4jueUqOaItzwvYnV0dG9uPgog
ICAgICAgIDxidXR0b24gY2xhc3M9InBpbGwtdGFiIiB0eXBlPSJidXR0b24iIGRhdGEtdGFiPSJy
dWxlcyI+55u06L+e6KeE5YiZPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0icGlsbC10
YWIiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9InNldHRpbmdzIj7otKbljZXkuI7orr7nva48L2J1
dHRvbj4KICAgICAgPC9uYXY+CgogICAgICA8ZGl2IGNsYXNzPSJ0b3AtcmlnaHQiPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0idGhlbWUtYnRuIiBhcmlh
LWxhYmVsPSLliIfmjaLmt7HmtYXoibLkuLvpopgiPua3seiJsjwvYnV0dG9uPgogICAgICAgIDxi
dXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0ibG9nb3V0LWJ0biIgdGl0bGU9
IumAgOWHuuW9k+WJjea1j+iniOWZqOeZu+W9leS8muivnSI+6YCA5Ye6PC9idXR0b24+CiAgICAg
IDwvZGl2PgogICAgPC9oZWFkZXI+CgogICAgPGRpdiBjbGFzcz0iZXJyb3ItcGFuZWwiIGlkPSJl
cnJvci1wYW5lbCIgcm9sZT0iYWxlcnQiPjwvZGl2PgoKICAgIDwhLS0gVEFCIDE6IE9WRVJWSUVX
ICsgVVNFUlMgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmlldyBhY3RpdmUiIGlkPSJ0YWItbWFp
biI+CiAgICAgIDxkaXYgY2xhc3M9Im92ZXJ2aWV3LWdyaWQiPgogICAgICAgIDwhLS0gVG9wLUxl
ZnQ6IExpdmUgU3BlZWQgKyA2MHMgV2F2ZWZvcm0gLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9
Im92LWNhcmQiIGFyaWEtbGFiZWw9IuWFqOacjeWunuaXtue9kemAnyI+CiAgICAgICAgICA8ZGl2
PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgICA8c3Bhbj7l
hajmnI3lrp7ml7bnvZHpgJ/vvIjov5EgNjAg56eS77yJPC9zcGFuPgogICAgICAgICAgICAgIDxz
cGFuIGNsYXNzPSJiYWRnZSBnb29kIiBpZD0iYWN0aXZlLXVzZXJzLWJhZGdlIj7liqDovb3kuK08
L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWJpZyIg
aWQ9ImxpdmUtc3BlZWQiPuKAlDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIg
aWQ9IndhdmUtbWV0YSI+5YWo5L2T55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6hIMK3IOavj+en
kuWIt+aWsDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8c3ZnIGlkPSJtaW5pLXdh
dmUiIHZpZXdCb3g9IjAgMCA0ODAgNTgiIHdpZHRoPSIxMDAlIiBoZWlnaHQ9IjU4IiBwcmVzZXJ2
ZUFzcGVjdFJhdGlvPSJub25lIiBhcmlhLWxhYmVsPSLov5EgNjAg56eS572R6YCf5rOi5b2iIj48
L3N2Zz4KICAgICAgICA8L2FydGljbGU+CgogICAgICAgIDwhLS0gVG9wLVJpZ2h0OiAzMC1kYXkg
RGFpbHkgVHJhZmZpYyBUcmVuZCAoNjBzIHBvbGxpbmcgdmlhIEdFVCBhcGkvaGlzdG9yeSkgLS0+
CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnm
tYHph4/otovlir8iPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCIgc3R5bGU9ImZsZXgt
d3JhcDp3cmFwIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0
ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICAgICAgICA8c3Bhbj7ov5EgMzAg5aSp5rWB6YeP
6LaL5Yq/PC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiIGlk
PSJoaXN0LXRvdGFsLWJhZGdlIj7lkIjorqEg4oCUPC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC1oZWFkLXJpZ2h0Ij4KICAgICAgICAgICAgICA8
c2VsZWN0IGNsYXNzPSJoaXN0LXNlbGVjdCIgaWQ9Imhpc3QtdXNlci1zZWxlY3QiIGFyaWEtbGFi
ZWw9Iuetm+mAieWOhuWPsua1gemHj+eUqOaItyI+CiAgICAgICAgICAgICAgICA8b3B0aW9uIHZh
bHVlPSIiPuWFqOacjeaAu+iuoTwvb3B0aW9uPgogICAgICAgICAgICAgIDwvc2VsZWN0PgogICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iaGlz
dC13cmFwIiBpZD0iaGlzdC13cmFwIj4KICAgICAgICAgICAgPHN2ZyBjbGFzcz0iaGlzdC1zdmci
IGlkPSJoaXN0LXN2ZyIgdmlld0JveD0iMCAwIDQ4MCAxMTIiIHByZXNlcnZlQXNwZWN0UmF0aW89
Im5vbmUiIGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnmr4/ml6XmtYHph4/mn7Hnirblm74iPjwvc3Zn
PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJoaXN0LXRvb2x0aXAiIGlkPSJoaXN0LXRvb2x0aXAi
IHJvbGU9InRvb2x0aXAiPjwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9hcnRpY2xl
PgoKICAgICAgICA8IS0tIEJvdHRvbS1MZWZ0OiBTZXJ2ZXIgTW9udGhseSBRdW90YSAoRG9udXQg
UmluZyArIDQtcm93IEtWKSAtLT4KICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIgYXJp
YS1sYWJlbD0i5pyN5Yqh5Zmo5pyI5rWB6YeP6YWN6aKdIj4KICAgICAgICAgIDxkaXYgY2xhc3M9
InYtbGFiZWwiPgogICAgICAgICAgICA8c3BhbiBpZD0ic2VydmVyLXF1b3RhLXRpdGxlIiBzdHls
ZT0iZm9udC13ZWlnaHQ6NjAwO2NvbG9yOnZhcigtLXRleHQpIj7mnI3liqHlmajmnIjmtYHph4/p
hY3pop08L3NwYW4+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBsaW5rLWJ0biIgdHlw
ZT0iYnV0dG9uIiBpZD0iZ290by1zZXR0aW5ncy1idG4iIHRpdGxlPSLngrnlh7vliY3lvoDotKbl
jZXkuI7orr7nva4iPuWJqeS9mSDigJQg5aSp6YeN572uPC9idXR0b24+CiAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLWJvZHkiPgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJkb251dC13cmFwIj4KICAgICAgICAgICAgICA8c3ZnIGNsYXNzPSJkb251dC1zdmciIHZp
ZXdCb3g9IjAgMCAxMjAgMTIwIiBhcmlhLWhpZGRlbj0idHJ1ZSI+CiAgICAgICAgICAgICAgICA8
Y2lyY2xlIGNsYXNzPSJkb251dC10cmFjayIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4Ii8+CiAgICAg
ICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC1hcmMiIGlkPSJzZXJ2ZXItcXVvdGEtcmlu
ZyIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4IiB0cmFuc2Zvcm09InJvdGF0ZSgtOTAgNjAgNjApIiBz
dHJva2UtZGFzaGFycmF5PSIzMDEuNTkiIHN0cm9rZS1kYXNob2Zmc2V0PSIzMDEuNTkiIHN0eWxl
PSJvcGFjaXR5OjAiLz4KICAgICAgICAgICAgICA8L3N2Zz4KICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJkb251dC1jZW50ZXIiPgogICAgICAgICAgICAgICAgPHN0cm9uZyBjbGFzcz0iZG9udXQt
cGN0IiBpZD0ic2VydmVyLXF1b3RhLXBjdCI+4oCUPC9zdHJvbmc+CiAgICAgICAgICAgICAgICA8
c3BhbiBjbGFzcz0iZG9udXQtc3ViIj7lt7LmtojogJc8L3NwYW4+CiAgICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1rdiI+
CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7mnIjmgLvph4/kuIrp
mZA8L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXF1b3RhIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuacrOaciOW3sueUqDwvc3Bh
bj48c3Ryb25nIGlkPSJ0b3RhbC11c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuS4iuS8oCAvIOS4i+i9vTwvc3Bhbj48c3Ry
b25nIGlkPSJzZXJ2ZXItdXBkb3duIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8
ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuW9k+WJjeWJqeS9mTwvc3Bhbj48c3Ryb25nIGlk
PSJzZXJ2ZXItcmVtYWluaW5nIiBjbGFzcz0iZ29vZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAg
ICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAg
ICA8IS0tIEJvdHRvbS1SaWdodDogU2VydmVyIEhlYWx0aCAvIHNpbmctYm94IFN0YXR1cyAoNXMg
aW5kZXBlbmRlbnQgcG9sbGluZykgLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQi
IGFyaWEtbGFiZWw9IuacjeWKoeWZqOWBpeW6t+S4jiBzaW5nLWJveCDnirbmgIEiPgogICAgICAg
ICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+CiAgICAgICAgICAgICAgPHNwYW4+c2lu
Zy1ib3gg5pyN5YqhPC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSIgaWQ9
InN5cy1zdGF0dXMtYmFkZ2UiPuajgOa1i+S4rTwvc3Bhbj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxzcGFuIGlkPSJzeXMtdXB0aW1lIj7igJQ8L3NwYW4+CiAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1ncmlkIj4KICAgICAgICAgICAgPGRpdiBjbGFz
cz0ic3lzLXBpbGwiPjxzcGFuPkNQVTwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtY3B1LXZhbCI+4oCU
PC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtY3B1LWJhciIgc3R5bGU9
IndpZHRoOjAlIj48L2k+PC9kaXY+PC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1w
aWxsIj48c3Bhbj7lhoXlrZg8L3NwYW4+PHN0cm9uZyBpZD0ic3lzLW1lbS12YWwiPuKAlDwvc3Ry
b25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0ic3lzLW1lbS1iYXIiIHN0eWxlPSJ3aWR0
aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJzeXMtcGlsbCI+
PHNwYW4+56OB55uYPC9zcGFuPjxzdHJvbmcgaWQ9InN5cy1kaXNrLXZhbCI+4oCUPC9zdHJvbmc+
PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtZGlzay1iYXIiIHN0eWxlPSJ3aWR0aDow
JSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNz
PSJ2LXN1YiIgaWQ9InN5cy1kZXRhaWwiPuato+WcqOmHh+mbhuacjeWKoeWZqOWBpeW6t+eKtuaA
ge+8iOavjyA1IOenkuWIt+aWsO+8ieKApjwvZGl2PgogICAgICAgIDwvYXJ0aWNsZT4KICAgICAg
PC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJzZWMtaGVhZCI+CiAgICAgICAgPGRpdj4KICAgICAg
ICAgIDxoMiBpZD0idXNlcnMtdGl0bGUiPueUqOaIt+S4jumineW6pu+8iOKAlO+8iTwvaDI+CiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+SHlzdGVyaWEyIOS4jiBUVUlDIOa1gemHj+WQiOW5
tue7n+iuoe+8m+mineW6piAwIEdCIOihqOekuuS4jemZkOmHj++8iOWFseS6q+acjeWKoeWZqOac
iOa1gemHj++8iTwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InNlYy1h
Y3Rpb25zIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNlZyIgcm9sZT0iZ3JvdXAiIGFyaWEtbGFi
ZWw9IueUqOaIt+WIl+ihqOinhuWbvuWIh+aNoiI+CiAgICAgICAgICAgIDxidXR0b24gdHlwZT0i
YnV0dG9uIiBjbGFzcz0iYWN0aXZlIiBpZD0ibW9kZS1jYXJkIj7ljaHniYfop4blm748L2J1dHRv
bj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBlPSJidXR0b24iIGlkPSJtb2RlLXRhYmxlIj7ooajm
oLzop4blm748L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImFkZC11c2VyLWJ0biI+77yLIOaW
sOW7uueUqOaItzwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxk
aXYgY2xhc3M9InVzZXItY2FyZHMiIGlkPSJjYXJkcy1ib3giPgogICAgICAgIDxkaXYgY2xhc3M9
ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5q2j5Zyo6K+75Y+W55So5oi3
5pWw5o2u4oCmPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0idGFibGUtd3Jh
cCIgaWQ9InRhYmxlLWJveCIgc3R5bGU9ImRpc3BsYXk6bm9uZSI+CiAgICAgICAgPHRhYmxlIGFy
aWEtbGFiZWw9IueUqOaIt+a1gemHj+WSjOmZkOminSI+CiAgICAgICAgICA8dGhlYWQ+CiAgICAg
ICAgICAgIDx0cj4KICAgICAgICAgICAgICA8dGg+55So5oi3PC90aD4KICAgICAgICAgICAgICA8
dGg+54q25oCBPC90aD4KICAgICAgICAgICAgICA8dGg+5o6l5YWl5pa55byPPC90aD4KICAgICAg
ICAgICAgICA8dGg+5aSH5rOoL+WIsOacny/mqKHlvI88L3RoPgogICAgICAgICAgICAgIDx0aCB0
aXRsZT0i6K+l55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6hIj7lrp7ml7bpgJ/luqY8L3RoPgog
ICAgICAgICAgICAgIDx0aD7kuIrkvKAgLyDkuIvovb08L3RoPgogICAgICAgICAgICAgIDx0aCB0
aXRsZT0i6K+l55So5oi35pys5ZGo5pyf5LiK5Lyg5LiO5LiL6L295LmL5ZKMIj7kuKrkurrlt7Ln
lKg8L3RoPgogICAgICAgICAgICAgIDx0aD7mgLvmtYHph488L3RoPgogICAgICAgICAgICAgIDx0
aCBzdHlsZT0idGV4dC1hbGlnbjpyaWdodCI+566h55CGPC90aD4KICAgICAgICAgICAgPC90cj4K
ICAgICAgICAgIDwvdGhlYWQ+CiAgICAgICAgICA8dGJvZHkgaWQ9InRhYmxlLWJvZHkiPgogICAg
ICAgICAgICA8dHI+PHRkIGNvbHNwYW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xv
cjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7mraPlnKjor7vlj5bnlKjmiLfmlbDmja7igKY8
L3RkPjwvdHI+CiAgICAgICAgICA8L3Rib2R5PgogICAgICAgIDwvdGFibGU+CiAgICAgIDwvZGl2
PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDI6IERJUkVDVCBSVUxFUyAoTEVGVC1SSUdI
VCBTUExJVCkgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmlldyIgaWQ9InRhYi1ydWxlcyI+CiAg
ICAgIDxkaXYgY2xhc3M9InJ1bGVzLWhlYWQiPgogICAgICAgIDxkaXY+CiAgICAgICAgICA8aDIg
c3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxOHB4Ij7orrrmloflupPkuI7moKHlm63nvZHnm7To
v57op4TliJk8L2gyPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW4t
dG9wOjNweCI+6KeE5YiZ55u05o6l5YaF6IGU6L+b55So5oi36K6i6ZiF6YWN572uIMK3IOWuouaI
t+err+iHquWKqOaIluaJi+WKqOabtOaWsOiuoumYheaXtuWQjOatpeeUn+aViO+8jOmbtumineWk
lui9ruivouW8gOmUgDwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgc3R5bGU9ImRp
c3BsYXk6ZmxleDtnYXA6OHB4O2FsaWduLWl0ZW1zOmNlbnRlcjtmbGV4LXdyYXA6d3JhcCI+CiAg
ICAgICAgICA8aW5wdXQgdHlwZT0iZmlsZSIgaWQ9ImRyLWZpbGUtaW5wdXQiIGFjY2VwdD0iLnlh
bWwsLnltbCwuY3N2LC5qc29uIiBoaWRkZW4+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4g
c20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWltcG9ydC1idG4iPuWvvOWFpeinhOWImTwvYnV0dG9u
PgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1l
eHBvcnQtY3N2LWJ0biI+5a+85Ye6IENTVjwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQtanNvbi1idG4iPuWvvOWHuiBK
U09OPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFz
cz0icnVsZXMtc3BsaXQiPgogICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLW5hdiIgaWQ9InJ1bGVz
LW5hdiI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJweCI+
5q2j5Zyo5Yqg6L2955u06L+e6KeE5YiZ4oCmPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAg
PGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsIiBpZD0icnVsZXMtZGV0YWlsIj4KICAgICAgICAgIDxk
aXYgY2xhc3M9InYtc3ViIj7or7fpgInmi6nlt6bkvqfliIbnu4Tmn6XnnIvmmI7nu4Y8L2Rpdj4K
ICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICA8L3NlY3Rpb24+CgogICAgPCEtLSBUQUIg
MzogQklMTElORyAmIFNFVFRJTkdTIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0
YWItc2V0dGluZ3MiPgogICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9InNldHRpbmdz
LWZvcm0iIHN0eWxlPSJtYXgtd2lkdGg6NTYwcHg7ZGlzcGxheTpncmlkO2dhcDoxNnB4Ij4KICAg
ICAgICA8ZGl2PgogICAgICAgICAgPGgyIHN0eWxlPSJtYXJnaW46MDtmb250LXNpemU6MTdweCI+
6LSm5Y2V5ZGo5pyf5LiO6LaF6aKd562W55WlPC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYt
c3ViIiBzdHlsZT0ibWFyZ2luLXRvcDo0cHgiPue7n+S4gOaMieWMl+S6rOaXtumXtO+8iFVUQys4
77yJ5omn6KGM77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So
5rWB6YePPC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4K
ICAgICAgICAgIDxsYWJlbCBmb3I9InNldC1xdW90YS10YiI+5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK
6ZmQ77yIVELvvIk8L2xhYmVsPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNl
dC1xdW90YS10YiIgdHlwZT0ibnVtYmVyIiBtaW49IjAuMDEiIHN0ZXA9IjAuMDEiIHZhbHVlPSI0
IiBpbnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAgICAgICAgPGRpdiBjbGFzcz0iaGVs
cCI+5omA5pyJ5LiN6ZmQ6aKd55So5oi35LiO566h55CG5ZGY5YWx5Lqr5q2k5pyI5rWB6YeP5rGg
77yM5L+u5pS55ZCO56uL5Y2z5pu05paw5o6n5Yi25Y+w5LiO6K6i6ZiF6L+b5bqm5p2h44CCPC9k
aXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAg
IDxsYWJlbCBmb3I9InNldC1yZXNldC1kYXkiPuavj+aciOi0puWNlemHjee9ruaXpe+8iDHigJMz
Me+8jOWMl+S6rOaXtumXtCBVVEMrOO+8iTwvbGFiZWw+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9
ImlucHV0IiBpZD0ic2V0LXJlc2V0LWRheSIgdHlwZT0ibnVtYmVyIiBtaW49IjEiIG1heD0iMzEi
IHN0ZXA9IjEiIHZhbHVlPSIxIiBpbnB1dG1vZGU9Im51bWVyaWMiIHJlcXVpcmVkPgogICAgICAg
ICAgPGRpdiBjbGFzcz0iaGVscCI+6YGHIDIg5pyI5oiW5bCP5pyI6Ieq5Yqo5oyJ5b2T5pyI5pyA
5ZCO5LiA5aSp5aSE55CG77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf
5bey55So5rWB6YeP77yM5paw6YeN572u5pel5LuO5LiL5Liq5ZGo5pyf55Sf5pWI44CCPC9kaXY+
CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9InN3aXRjaC1yb3ciPgogICAgICAg
ICAgPGRpdj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC1zaXplOjEzcHg7Zm9udC13ZWln
aHQ6NjAwIj7otoXpop3oh6rliqjlgZznlKjmma7pgJrnlKjmiLc8L2Rpdj4KICAgICAgICAgICAg
PGRpdiBjbGFzcz0idi1zdWIiPuavjyAzMCDnp5Lmo4Dmn6XkuIDmrKHvvJvlvIDlkK/lkI7mma7p
gJrnlKjmiLfotoXpop3oh6rliqjlgZznlKjvvIzkuIvkuKrotKbljZXml6Xoh6rliqjmgaLlpI3v
vIjnrqHnkIblkZjkuI3lj5flvbHlk43vvIk8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoIiB0eXBlPSJidXR0b24iIGlkPSJzZXQtYXV0by1kaXNh
YmxlIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iZmFsc2UiIGFyaWEtbGFiZWw9Iui2hemi
neiHquWKqOWBnOeUqOaZrumAmueUqOaItyI+PC9idXR0b24+CiAgICAgICAgPC9kaXY+CgogICAg
ICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1j
b250ZW50OnNwYWNlLWJldHdlZW47Z2FwOjEycHgiPgogICAgICAgICAgPHNwYW4gY2xhc3M9InYt
c3ViIiBpZD0ic2V0dGluZ3MtY3ljbGUtbm90ZSI+5b2T5YmN6LSm5Y2V5ZGo5pyf77ya4oCUPC9z
cGFuPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIg
aWQ9InNldHRpbmdzLXN1Ym1pdCI+5L+d5a2Y6K6+572uPC9idXR0b24+CiAgICAgICAgPC9kaXY+
CiAgICAgIDwvZm9ybT4KICAgIDwvc2VjdGlvbj4KICA8L2Rpdj4KCiAgPCEtLSBSaWdodCBTbGlk
ZS1vdmVyIE1hbmFnZSBEcmF3ZXIgLS0+CiAgPGRpdiBjbGFzcz0iZHJhd2VyLW1hc2siIGlkPSJk
cmF3ZXItbWFzayI+PC9kaXY+CiAgPGFzaWRlIGNsYXNzPSJkcmF3ZXIiIGlkPSJkcmF3ZXIiIGFy
aWEtbGFiZWw9IueuoeeQhueUqOaItyIgYXJpYS1oaWRkZW49InRydWUiPgogICAgPGRpdiBjbGFz
cz0iZHJhd2VyLWhlYWQiPgogICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAg
PHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE3cHg7d29yZC1icmVhazpicmVhay1hbGwiIGlkPSJk
LW5hbWUiPuKAlDwvc3Ryb25nPgogICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBpZD0iZC1yb2xl
Ij7igJQ8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlw
ZT0iYnV0dG9uIiBpZD0iZC1jbG9zZSI+5YWz6ZetPC9idXR0b24+CiAgICA8L2Rpdj4KCiAgICA8
Zm9ybSBjbGFzcz0iZHJhd2VyLWZvcm0iIGlkPSJkcmF3ZXItZm9ybSI+CiAgICAgIDxkaXYgY2xh
c3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLW5vdGUiPuWkh+azqO+8iOacgOWkmiA2
NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkLW5vdGUi
IG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAg
ICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJk
LXF1b3RhIj7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4K
ICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1xdW90YSIgdHlwZT0ibnVtYmVyIiBt
aW49IjAiIHN0ZXA9IjAuMSIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICA8
ZGl2IGNsYXNzPSJoZWxwIj7kv67mlLnpop3luqbkuI3kvJrmuIXpmaTlt7LnlKjmtYHph4/vvJvo
sIPpq5jpop3luqblkI7lm6DotoXpop3lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8
L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxh
YmVsIGZvcj0iZC1tb2RlIj7orqLpmIXmqKHlvI/vvIjlkIzkuIDpk77mjqXvvIzliLfmlrDorqLp
mIXljbPnlJ/mlYjvvIk8L2xhYmVsPgogICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0i
ZC1tb2RlIj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh5Zut5YWN5rWB77yI
5LyY5YWIIElQdjYgKyBRUS/lvq7kv6HliIbmtYHvvIk8L29wdGlvbj4KICAgICAgICAgIDxvcHRp
b24gdmFsdWU9Im5vcm1hbCI+5bi46KeE5YiG5rWB77yI5YWo6IqC54K5ICsg5Zu95YaF55u06L+e
L+WbveWkluS7o+eQhu+8iTwvb3B0aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rpdj4K
CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1leHAtZmllbGQiPgogICAgICAgIDxsYWJl
bCBmb3I9ImQtZXhwIj7liLDmnJ/ml6XmnJ/vvIjljJfkuqzml7bpl7QgVVRDKzjvvIzlkKvlvZPl
pKnvvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAgICA8
aW5wdXQgY2xhc3M9ImlucHV0IGRhdGUtdHJpZ2dlciIgaWQ9ImQtZXhwIiB0eXBlPSJ0ZXh0IiBy
ZWFkb25seSBwbGFjZWhvbGRlcj0i5rC45LiN6L+H5pyf77yI54K55Ye76YCJ5oup5pel5pyf77yJ
IiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5
cGU9ImJ1dHRvbiIgaWQ9ImQtZXhwLWNsZWFyIj7muIXpmaQ8L2J1dHRvbj4KICAgICAgICA8L2Rp
dj4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7nlZnnqbrooajnpLrmsLjkuI3ov4fmnJ/vvJvl
u7bplb/liLDmnJ/ml6XlkI7lm6DliLDmnJ/lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3j
gII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIg
dHlwZT0ic3VibWl0IiBpZD0iZC1zYXZlIj7kv53lrZjotYTmlpnkv67mlLk8L2J1dHRvbj4KICAg
IDwvZm9ybT4KCiAgICA8ZGl2IGNsYXNzPSJkYW5nZXItem9uZSIgaWQ9ImQtZGFuZ2VyLXpvbmUi
PgogICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtd2VpZ2h0OjYwMDtjb2xvcjp2
YXIoLS10ZXh0KSI+6LSm5Y+35LiO5Yet6K+B5pON5L2cPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9
ImhlbHAiIHN0eWxlPSJtYXJnaW4tdG9wOi00cHgiPumHjee9ruWQjuaXp+iuoumYhemTvuaOpeS4
juaXp+iKgueCueWvhueggeWQjOaXtuS9nOW6n++8jOWkluS6uuWwhueri+WIu+aWree9keOAgjwv
ZGl2PgogICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtcmVz
ZXQtYnRuIj7ph43nva7orqLpmIXkuI7lr4bnoIE8L2J1dHRvbj4KICAgICAgPGRpdiBjbGFzcz0i
ZGFuZ2VyLXJvdyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24i
IGlkPSJkLXRvZ2dsZS1idG4iPuWBnOeUqOivpeeUqOaItzwvYnV0dG9uPgogICAgICAgIDxidXR0
b24gY2xhc3M9ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZGVsZXRlLWJ0biI+
5Yig6Zmk6K+l55So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9hc2lk
ZT4KCiAgPCEtLSBDcmVhdGUgVXNlciBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iY3JlYXRlLWRp
YWxvZyI+CiAgICA8Zm9ybSBjbGFzcz0iZGlhbG9nLWJvZHkiIGlkPSJjcmVhdGUtZm9ybSI+CiAg
ICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDlu7rnlKjmiLc8L2gyPgogICAgICA8cCBj
bGFzcz0iZGlhbG9nLWNvcHkiPuWIm+W7uuaIkOWKn+WQjuS8muiHquWKqOeUn+aIkOeLrOeri+iu
oumYheWcsOWdgOOAgUh5c3RlcmlhMiDkuI4gVFVJQyDnq6/lj6PjgII8L3A+CiAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLXVzZXJuYW1lIj7nlKjmiLflkI08
L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLXVzZXJuYW1lIiBtYXhs
ZW5ndGg9IjMyIiBwYXR0ZXJuPSJbQS1aYS16MC05X1wtXXsxLDMyfSIgYXV0b2NvbXBsZXRlPSJv
ZmYiIHBsYWNlaG9sZGVyPSLkvovlpoIgYWxpY2UiIHJlcXVpcmVkPgogICAgICAgIDxkaXYgY2xh
c3M9ImhlbHAiPuWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWt
l+espu+8iDHigJMzMiDkvY3vvInjgII8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xh
c3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLXF1b3RhIj7mtYHph4/pmZDpop3vvIhH
Qu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9Imlu
cHV0IiBpZD0iYy1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9IjAuMSIgdmFsdWU9
IjEwMCIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgPC9kaXY+CiAgICAgIDxk
aXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLW5vdGUiPuWkh+azqO+8iOWP
r+mAie+8jOacgOWkmiA2NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5w
dXQiIGlkPSJjLW5vdGUiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3l
j4vlsI/mnY4iPgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAg
IDxsYWJlbCBmb3I9ImMtbW9kZSI+6K6i6ZiF5qih5byPPC9sYWJlbD4KICAgICAgICA8c2VsZWN0
IGNsYXNzPSJpbnB1dCIgaWQ9ImMtbW9kZSI+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJjYW1w
dXMiPuagoeWbreWFjea1ge+8iOS8mOWFiCBJUHY2ICsgUVEv5b6u5L+h5YiG5rWB77yJPC9vcHRp
b24+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJub3JtYWwiPuW4uOinhOWIhua1ge+8iOWFqOiK
gueCuSArIOWbveWGheebtOi/ni/lm73lpJbku6PnkIbvvIk8L29wdGlvbj4KICAgICAgICA8L3Nl
bGVjdD4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFi
ZWwgZm9yPSJjLWV4cCI+5Yiw5pyf5pel5pyf77yI5Y+v6YCJ77yM5YyX5Lqs5pe26Ze0IFVUQys4
77yM5ZCr5b2T5aSp77yJPC9sYWJlbD4KICAgICAgICA8ZGl2IGNsYXNzPSJpbnB1dC1yb3ciPgog
ICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCBkYXRlLXRyaWdnZXIiIGlkPSJjLWV4cCIgdHlw
ZT0idGV4dCIgcmVhZG9ubHkgcGxhY2Vob2xkZXI9IuawuOS4jei/h+acn++8iOeCueWHu+mAieaL
qeaXpeacn++8iSIgYXV0b2NvbXBsZXRlPSJvZmYiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
YnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJjLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+CiAg
ICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9u
cyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9
ImNyZWF0ZS1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0
biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJjLXN1Ym1pdCI+5Yib5bu655So5oi3PC9idXR0
b24+CiAgICAgIDwvZGl2PgogICAgPC9mb3JtPgogIDwvZGlhbG9nPgoKICA8IS0tIFJlc2V0IENy
ZWRlbnRpYWxzIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0icmVzZXQtZGlh
bG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFs
b2ctdGl0bGUiPumHjee9ruiuoumYheS4juWvhueggTwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFs
b2ctY29weSIgaWQ9InJlc2V0LWNvcHkiPjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFj
dGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNs
b3NlPSJyZXNldC1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LWNvbmZpcm0iPuehruiupOmHjee9
rjwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0tIFJl
c2V0IENyZWRlbnRpYWxzIFJlc3VsdCBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0icmVzZXQtcmVz
dWx0LWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBjbGFz
cz0iZGlhbG9nLXRpdGxlIj7mlrDorqLpmIXlt7LnlJ/miJA8L2gyPgogICAgICA8cCBjbGFzcz0i
ZGlhbG9nLWNvcHkiIGlkPSJyZXNldC1yZXN1bHQtY29weSI+5pen6K6i6ZiF5Zyw5Z2A5LiO6IqC
54K55a+G56CB5bey56uL5Y2z5aSx5pWI77yM6K+35bCG5LiL5pa55paw6K6i6ZiF5Zyw5Z2A5Y+R
57uZ55So5oi344CCPC9wPgogICAgICA8ZGl2IGNsYXNzPSJtb25vLWJveCIgaWQ9InJlc2V0LXJl
c3VsdC11cmwiPjwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9InJlc2V0LXJl
c3VsdC1kaWFsb2ciPuWFs+mXrTwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBw
cmltYXJ5IiB0eXBlPSJidXR0b24iIGlkPSJyZXNldC1yZXN1bHQtY29weS1idG4iPuWkjeWItuaW
sOiuoumYhTwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8
IS0tIERlbGV0ZSBDb25maXJtYXRpb24gRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImRlbGV0ZS1k
aWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8aDIgY2xhc3M9ImRp
YWxvZy10aXRsZSI+5Yig6Zmk55So5oi3PC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5
IiBpZD0iZGVsZXRlLWNvcHkiPjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMi
PgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJk
ZWxldGUtZGlhbG9nIj7lj5bmtog8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4g
ZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkZWxldGUtY29uZmlybSI+56Gu6K6k5Yig6ZmkPC9i
dXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gSW1wb3J0
IERpcmVjdCBSdWxlcyBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iaW1wb3J0LWRpYWxvZyIgc3R5
bGU9IndpZHRoOm1pbig0ODBweCwgY2FsYygxMDAlIC0gMjhweCkpIj4KICAgIDxkaXYgY2xhc3M9
ImRpYWxvZy1ib2R5Ij4KICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2p1c3RpZnktY29u
dGVudDpzcGFjZS1iZXR3ZWVuO2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICA8
aDIgY2xhc3M9ImRpYWxvZy10aXRsZSIgaWQ9ImltcC10aXRsZSI+5a+85YWl55u06L+e6KeE5YiZ
77yI5pSv5oyB6Leo5YiG57uE77yJPC9oMj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iaW1wb3J0LWRpYWxvZyI+5YWz6ZetPC9idXR0b24+
CiAgICAgIDwvZGl2PgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJpbXAtZGVzYyI+
5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f
5ZCN5Y676YeN77yb5YiG57uE5ZCN5Y+v5aGr5Lit5paH5oiW6Iux5paHIElE77yM55yB55Wl5YiG
57uE5pe26buY6K6k5b2S5YWl5b2T5YmN5YiG57uE44CCPC9wPgogICAgICA8ZGl2IHN0eWxlPSJk
aXNwbGF5OmdyaWQ7Z2FwOjhweCI+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAg
ICAgICA8c3Ryb25nPi5jc3bvvIjmjqjojZAgwrcg6Leo5YiG57uE5YWo6YeP5qC85byP77yJPC9z
dHJvbmc+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiIgc3R5bGU9Im1hcmdpbi10
b3A6M3B4Ij5ncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZDxicj7kuK3mloforrrmloflupMsaHR0
cHM6Ly93d3cuY25raS5uZXQs5Lit5Zu955+l572RLDE8YnI+Y3VzdG9tLGxpYi5uZXUuZWR1LmNu
LOS4nOWMl+Wkp+WtpuWbvuS5pummhiwxPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRp
diBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5qc29u77yI5pys5o6n5Yi25Y+w
44CM5a+85Ye6IEpTT07jgI3lhajph4/lpIfku73vvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYg
Y2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPuWMheWQqyA0IOS4quWI
hue7hOeahOmihOiuvuW8gOWFs+eKtuaAgeS4juWFqOmDqOaWsOWinuinhOWIme+8jOWPr+ebtOaO
peS4gOmUruWbnuWvvDwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9Imlt
cC1ib3giPgogICAgICAgICAgPHN0cm9uZz4ueWFtbCAvIC55bWzvvIhDbGFzaCDop4TliJnmlofk
u7bvvIzlvZLlhaXlvZPliY3liIbnu4TvvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9
InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPi0gRE9NQUlOLVNVRkZJWCxjbmtp
Lm5ldDxicj4tIERPTUFJTixpZWVleHBsb3JlLmllZWUub3JnPC9kaXY+CiAgICAgICAgPC9kaXY+
CiAgICAgIDwvZGl2PgogICAgICA8bGFiZWwgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVt
czpjZW50ZXI7Z2FwOjhweDtmb250LXNpemU6MTJweDtjb2xvcjp2YXIoLS10ZXh0KTtjdXJzb3I6
cG9pbnRlcjtwYWRkaW5nOjhweCAxMHB4O2JvcmRlci1yYWRpdXM6MTBweDtiYWNrZ3JvdW5kOnZh
cigtLXN1cmZhY2UtMikiPgogICAgICAgIDxpbnB1dCB0eXBlPSJjaGVja2JveCIgaWQ9ImltcC1v
dmVyd3JpdGUiIHN0eWxlPSJ3aWR0aDoxNXB4O2hlaWdodDoxNXB4O21hcmdpbjowO2FjY2VudC1j
b2xvcjp2YXIoLS1hY2NlbnQpIj4KICAgICAgICA8c3Bhbj48c3Ryb25nPuimhueblueOsOacieaW
sOWinuinhOWIme+8iOaVtOacuui/mOWOn++8iTwvc3Ryb25nPjxzcGFuIGNsYXNzPSJ2LXN1YiIg
c3R5bGU9ImRpc3BsYXk6YmxvY2s7Zm9udC1zaXplOjExcHgiPuS4jeWLvumAieWImeWinumHj+WQ
iOW5tuW5tuabtOaWsOWQjOWfn+WQjeadoeebru+8m+WLvumAieWwhua4heepuuWOn+acieaWsOWi
nuinhOWImeW5tuaMieaWh+S7tui/mOWOnzwvc3Bhbj48L3NwYW4+CiAgICAgIDwvbGFiZWw+CiAg
ICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIiBzdHlsZT0ianVzdGlmeS1jb250ZW50OnNw
YWNlLWJldHdlZW4iPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9u
IiBpZD0iaW1wLWNzdi10cGwtYnRuIj7kuIvovb0gQ1NWIOaooeadvzwvYnV0dG9uPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IHNtIiB0eXBlPSJidXR0b24iIGlkPSJpbXAtcGlj
ay1maWxlLWJ0biI+6YCJ5oup5paH5Lu25a+85YWlPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAg
PC9kaXY+CiAgPC9kaWFsb2c+CgogIDxkaXYgY2xhc3M9InRvYXN0IiBpZD0idG9hc3QiIGFyaWEt
bGl2ZT0icG9saXRlIj48L2Rpdj4KCiAgPHNjcmlwdD4KICAgICgoKSA9PiB7CiAgICAgICd1c2Ug
c3RyaWN0JzsKCiAgICAgIGNvbnN0ICQgPSBzZWwgPT4gZG9jdW1lbnQucXVlcnlTZWxlY3Rvcihz
ZWwpOwogICAgICBjb25zdCAkJCA9IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNlbGVjdG9yQWxsKHNl
bCk7CgogICAgICBjb25zdCBjYXJkc0JveCA9ICQoJyNjYXJkcy1ib3gnKTsKICAgICAgY29uc3Qg
dGFibGVCb3ggPSAkKCcjdGFibGUtYm94Jyk7CiAgICAgIGNvbnN0IHRhYmxlQm9keSA9ICQoJyN0
YWJsZS1ib2R5Jyk7CiAgICAgIGNvbnN0IGRyYXdlck1hc2sgPSAkKCcjZHJhd2VyLW1hc2snKTsK
ICAgICAgY29uc3QgZHJhd2VyID0gJCgnI2RyYXdlcicpOwogICAgICBjb25zdCBjcmVhdGVEaWFs
b2cgPSAkKCcjY3JlYXRlLWRpYWxvZycpOwogICAgICBjb25zdCByZXNldERpYWxvZyA9ICQoJyNy
ZXNldC1kaWFsb2cnKTsKICAgICAgY29uc3QgcmVzZXRSZXN1bHREaWFsb2cgPSAkKCcjcmVzZXQt
cmVzdWx0LWRpYWxvZycpOwogICAgICBjb25zdCBkZWxldGVEaWFsb2cgPSAkKCcjZGVsZXRlLWRp
YWxvZycpOwogICAgICBjb25zdCBpbXBvcnREaWFsb2cgPSAkKCcjaW1wb3J0LWRpYWxvZycpOwog
ICAgICBjb25zdCBydWxlc05hdiA9ICQoJyNydWxlcy1uYXYnKTsKICAgICAgY29uc3QgcnVsZXNE
ZXRhaWwgPSAkKCcjcnVsZXMtZGV0YWlsJyk7CgogICAgICBjb25zdCBzdGF0ZSA9IHsKICAgICAg
ICB1c2VyczogW10sCiAgICAgICAgdG9kYXlDbjogJycsCiAgICAgICAgYWN0aXZlVGFiOiAnbWFp
bicsCiAgICAgICAgdmlld01vZGU6ICdjYXJkJywKICAgICAgICBkcmF3ZXJVc2VyOiBudWxsLAog
ICAgICAgIHJlc2V0UmVzdWx0VXJsOiAnJywKICAgICAgICBidXN5OiBmYWxzZSwKICAgICAgICBs
b2FkaW5nOiBmYWxzZSwKICAgICAgICBzeXNMb2FkaW5nOiBmYWxzZSwKICAgICAgICBzaWduYXR1
cmU6ICcnLAogICAgICAgIHVzZXJzRGlyZWN0U2lnOiAnJywKICAgICAgICBzZXR0aW5nc0h5ZHJh
dGVkOiBmYWxzZSwKICAgICAgICBzZXR0aW5nc0RpcnR5OiBmYWxzZSwKICAgICAgICBhdXRvRGlz
YWJsZTogZmFsc2UsCiAgICAgICAgd2F2ZTogQXJyYXkoNjApLmZpbGwoMCksCiAgICAgICAgaGlz
dFVzZXI6ICcnLAogICAgICAgIGhpc3RVc2VyU2lnOiAnJywKICAgICAgICBoaXN0TG9hZGluZzog
ZmFsc2UsCiAgICAgICAgaGlzdFNlcmllczogW10sCiAgICAgICAgZHJMb2FkZWQ6IGZhbHNlLAog
ICAgICAgIGRyTG9hZGluZzogZmFsc2UsCiAgICAgICAgZHJTYXZpbmc6IGZhbHNlLAogICAgICAg
IGRyQWN0aXZlQ2F0OiAnY25fcGFwZXJzJywKICAgICAgICBkckRhdGE6IHsKICAgICAgICAgIHBy
ZXNldHM6IHt9LAogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IFsnY3VzdG9tJ10sCiAgICAgICAg
ICBkaXNhYmxlZF9kb21haW5zOiBbXSwKICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBbXSwKICAg
ICAgICAgIGFsbF9ncm91cHM6IFsnY25fcGFwZXJzJywgJ2VuX3BhcGVycycsICdjYW1wdXNfY29t
bW9uJywgJ2N1c3RvbSddCiAgICAgICAgfQogICAgICB9OwoKICAgICAgbGV0IHRvYXN0VGltZXIg
PSBudWxsOwoKICAgICAgLyogVGhlbWUgcGVyc2lzdGVuY2UgKi8KICAgICAgZnVuY3Rpb24gYXBw
bHlUaGVtZSh0aGVtZSkgewogICAgICAgIGNvbnN0IGlzRGFyayA9IHRoZW1lID09PSAnZGFyayc7
CiAgICAgICAgaWYgKGlzRGFyaykgZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LnNldEF0dHJpYnV0
ZSgnZGF0YS10aGVtZScsICdkYXJrJyk7CiAgICAgICAgZWxzZSBkb2N1bWVudC5kb2N1bWVudEVs
ZW1lbnQucmVtb3ZlQXR0cmlidXRlKCdkYXRhLXRoZW1lJyk7CiAgICAgICAgJCgnI3RoZW1lLWJ0
bicpLnRleHRDb250ZW50ID0gaXNEYXJrID8gJ+a1heiJsicgOiAn5rex6ImyJzsKICAgICAgICB0
cnkgeyBsb2NhbFN0b3JhZ2Uuc2V0SXRlbSgnc2JfYWRtaW5fdGhlbWUnLCBpc0RhcmsgPyAnZGFy
aycgOiAnbGlnaHQnKTsgfSBjYXRjaCAoXykge30KICAgICAgfQogICAgICB0cnkgewogICAgICAg
IGFwcGx5VGhlbWUobG9jYWxTdG9yYWdlLmdldEl0ZW0oJ3NiX2FkbWluX3RoZW1lJykgPT09ICdk
YXJrJyA/ICdkYXJrJyA6ICdsaWdodCcpOwogICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgYXBw
bHlUaGVtZSgnbGlnaHQnKTsKICAgICAgfQogICAgICAkKCcjdGhlbWUtYnRuJykuYWRkRXZlbnRM
aXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXNEYXJrID0gZG9jdW1lbnQu
ZG9jdW1lbnRFbGVtZW50LmdldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScpID09PSAnZGFyayc7CiAg
ICAgICAgYXBwbHlUaGVtZShpc0RhcmsgPyAnbGlnaHQnIDogJ2RhcmsnKTsKICAgICAgfSk7CiAg
ICAgICQoJyNsb2dvdXQtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9
PiB7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGF3YWl0IHJlcXVlc3QoJy9sb2dvdXQnLCB7IG1l
dGhvZDogJ1BPU1QnLCBib2R5OiAne30nIH0pOwogICAgICAgICAgdG9hc3QoJ+W3sumAgOWHuuW9
k+WJjea1j+iniOWZqOS8muivnScpOwogICAgICAgICAgc2V0VGltZW91dCgoKSA9PiBsb2NhdGlv
bi5yZWxvYWQoKSwgNDAwKTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0
KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgLyogVGFiIG5h
dmlnYXRpb24gKi8KICAgICAgZnVuY3Rpb24gc3dpdGNoVGFiKHRhYklkKSB7CiAgICAgICAgc3Rh
dGUuYWN0aXZlVGFiID0gdGFiSWQ7CiAgICAgICAgJCQoJy5waWxsLXRhYicpLmZvckVhY2goYnRu
ID0+IGJ0bi5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBidG4uZGF0YXNldC50YWIgPT09IHRh
YklkKSk7CiAgICAgICAgJCQoJy52aWV3JykuZm9yRWFjaCh2aWV3ID0+IHZpZXcuY2xhc3NMaXN0
LnRvZ2dsZSgnYWN0aXZlJywgdmlldy5pZCA9PT0gYHRhYi0ke3RhYklkfWApKTsKICAgICAgICBp
ZiAodGFiSWQgPT09ICdydWxlcycpIHsKICAgICAgICAgIGlmICghc3RhdGUuZHJMb2FkZWQpIGxv
YWREaXJlY3RSdWxlcygpOwogICAgICAgICAgZWxzZSByZW5kZXJEaXJlY3RSdWxlcygpOwogICAg
ICAgIH0KICAgICAgfQogICAgICAkJCgnLnBpbGwtdGFiJykuZm9yRWFjaChidG4gPT4gYnRuLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc3dpdGNoVGFiKGJ0bi5kYXRhc2V0LnRhYikp
KTsKICAgICAgJCgnI2dvdG8tc2V0dGluZ3MtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiBzd2l0Y2hUYWIoJ3NldHRpbmdzJykpOwoKICAgICAgLyogSGVscGVycyAqLwogICAg
ICBjb25zdCBlc2NhcGVIdG1sID0gdmFsID0+IFN0cmluZyh2YWwgPz8gJycpLnJlcGxhY2UoL1sm
PD4iJ10vZywgY2ggPT4gKAogICAgICAgIHsgJyYnOiAnJmFtcDsnLCAnPCc6ICcmbHQ7JywgJz4n
OiAnJmd0OycsICciJzogJyZxdW90OycsICInIjogJyYjMzk7JyB9W2NoXQogICAgICApKTsKCiAg
ICAgIGZ1bmN0aW9uIGZvcm1hdEJ5dGVzKHZhbCkgewogICAgICAgIGNvbnN0IGJ5dGVzID0gTnVt
YmVyKHZhbCB8fCAwKTsKICAgICAgICBjb25zdCB1bml0cyA9IFsnQicsICdLQicsICdNQicsICdH
QicsICdUQiddOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKGJ5dGVzKSB8fCBieXRlcyA8
PSAwKSByZXR1cm4gJzAgQic7CiAgICAgICAgY29uc3QgaWR4ID0gTWF0aC5taW4oTWF0aC5mbG9v
cihNYXRoLmxvZyhieXRlcykgLyBNYXRoLmxvZygxMDI0KSksIHVuaXRzLmxlbmd0aCAtIDEpOwog
ICAgICAgIHJldHVybiBgJHsoYnl0ZXMgLyAoMTAyNCAqKiBpZHgpKS50b0ZpeGVkKGlkeCA8IDMg
PyAxIDogMil9ICR7dW5pdHNbaWR4XX1gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBmb3JtYXRT
cGVlZCh2YWwpIHsKICAgICAgICBpZiAodmFsID09PSBudWxsIHx8IHZhbCA9PT0gdW5kZWZpbmVk
KSByZXR1cm4gJ+KAlCc7CiAgICAgICAgY29uc3QgYnBzID0gTnVtYmVyKHZhbCk7CiAgICAgICAg
aWYgKCFOdW1iZXIuaXNGaW5pdGUoYnBzKSB8fCBicHMgPCAwKSByZXR1cm4gJ+KAlCc7CiAgICAg
ICAgaWYgKGJwcyA8IDEwMjQpIHJldHVybiBgJHtNYXRoLnJvdW5kKGJwcyl9IEIvc2A7CiAgICAg
ICAgcmV0dXJuIGAke2Zvcm1hdEJ5dGVzKGJwcyl9L3NgOwogICAgICB9CgogICAgICBmdW5jdGlv
biBnZXRUb2RheUNuKCkgewogICAgICAgIGlmIChzdGF0ZS50b2RheUNuICYmIC9eXGR7NH0tXGR7
Mn0tXGR7Mn0kLy50ZXN0KHN0YXRlLnRvZGF5Q24pKSByZXR1cm4gc3RhdGUudG9kYXlDbjsKICAg
ICAgICByZXR1cm4gbmV3IERhdGUoRGF0ZS5ub3coKSArIDggKiAzNjAwICogMTAwMCkudG9JU09T
dHJpbmcoKS5zbGljZSgwLCAxMCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlWW1kVXRj
KHN0cikgewogICAgICAgIGNvbnN0IG0gPSAvXihcZHs0fSktKFxkezJ9KS0oXGR7Mn0pJC8uZXhl
YyhzdHIgfHwgJycpOwogICAgICAgIGlmICghbSkgcmV0dXJuIG51bGw7CiAgICAgICAgcmV0dXJu
IERhdGUuVVRDKE51bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pIC0gMSwgTnVtYmVyKG1bM10pKTsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gZXhwaXJ5QmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBp
ZiAodXNlci5pc19hZG1pbiB8fCAhdXNlci5leHBpcmVzX2F0KSByZXR1cm4gJyc7CiAgICAgICAg
Y29uc3QgZXhwTXMgPSBwYXJzZVltZFV0Yyh1c2VyLmV4cGlyZXNfYXQpOwogICAgICAgIGNvbnN0
IHRvZGF5TXMgPSBwYXJzZVltZFV0YyhnZXRUb2RheUNuKCkpOwogICAgICAgIGlmIChleHBNcyA9
PT0gbnVsbCB8fCB0b2RheU1zID09PSBudWxsKSB7CiAgICAgICAgICByZXR1cm4gYDxzcGFuIGNs
YXNzPSJiYWRnZSI+5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5g
OwogICAgICAgIH0KICAgICAgICBjb25zdCBkYXlzID0gTWF0aC5yb3VuZCgoZXhwTXMgLSB0b2Rh
eU1zKSAvIDg2NDAwMDAwKTsKICAgICAgICBpZiAoZGF5cyA8IDApIHJldHVybiBgPHNwYW4gY2xh
c3M9ImJhZGdlIGRhbmdlciI+5bey6L+H5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQp
fTwvc3Bhbj5gOwogICAgICAgIGlmIChkYXlzID09PSAwKSByZXR1cm4gYDxzcGFuIGNsYXNzPSJi
YWRnZSB3YXJuIj7ku4rml6XliLDmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9z
cGFuPmA7CiAgICAgICAgaWYgKGRheXMgPD0gNykgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ug
d2FybiI+JHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9IMK3IOWJqSR7ZGF5c33lpKk8L3Nw
YW4+YDsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSI+5Yiw5pyfICR7ZXNjYXBl
SHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBz
dGF0dXNCYWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1c2VyLmVuYWJsZWQpIHJldHVybiAn
PHNwYW4gY2xhc3M9ImJhZGdlIGdvb2QiPuWQr+eUqOS4rTwvc3Bhbj4nOwogICAgICAgIGNvbnN0
IHJlYXNvbk1hcCA9IHsgbWFudWFsOiAn5omL5Yqo5YGc55SoJywgcXVvdGE6ICfotoXpop3lgZzn
lKgnLCBleHBpcmVkOiAn5Yiw5pyf5YGc55SoJyB9OwogICAgICAgIGNvbnN0IGxhYmVsID0gcmVh
c29uTWFwW3VzZXIuZGlzYWJsZWRfcmVhc29uXSB8fCAn5bey5YGc55SoJzsKICAgICAgICByZXR1
cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBkYW5nZXIiPiR7bGFiZWx9PC9zcGFuPmA7CiAgICAgIH0K
CiAgICAgIGZ1bmN0aW9uIG1vZGVCYWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1c2VyLnN1
Yl9tb2RlID09PSAnbm9ybWFsJykgcmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UgYWNjZW50Ij7l
uLjop4TliIbmtYE8L3NwYW4+JzsKICAgICAgICByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSI+
5qCh5Zut5YWN5rWBPC9zcGFuPic7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBvcnRzVGV4dCh1
c2VyKSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBbYEh5MiAke3VzZXIuaHlzdGVyaWEyX3BvcnR9
YF07CiAgICAgICAgaWYgKHVzZXIudHVpY19wb3J0KSBwYXJ0cy5wdXNoKGBUVUlDICR7dXNlci50
dWljX3BvcnR9YCk7CiAgICAgICAgcmV0dXJuIHBhcnRzLmpvaW4oJyDCtyAnKTsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcXVvdGFQYXJ0cyh1c2VyKSB7CiAgICAgICAgY29uc3QgdG90YWwgPSBO
dW1iZXIodXNlci5kaXNwbGF5X3RvdGFsX2J5dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHVzZWQg
PSBOdW1iZXIodXNlci5kaXNwbGF5X3VzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3QgcGN0
ID0gdG90YWwgPiAwID8gTWF0aC5taW4oMTAwLCAodXNlZCAvIHRvdGFsKSAqIDEwMCkgOiAwOwog
ICAgICAgIGNvbnN0IGxldmVsID0gcGN0ID49IDEwMCA/ICdkYW5nZXInIDogcGN0ID49IDgwID8g
J3dhcm4nIDogJyc7CiAgICAgICAgcmV0dXJuIHsgdG90YWwsIHVzZWQsIHBjdCwgbGV2ZWwgfTsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gdG9hc3QobXNnLCBpc0Vycm9yID0gZmFsc2UpIHsKICAg
ICAgICBjb25zdCBlbCA9ICQoJyN0b2FzdCcpOwogICAgICAgIGVsLnRleHRDb250ZW50ID0gbXNn
OwogICAgICAgIGVsLmNsYXNzTmFtZSA9IGB0b2FzdCBzaG93JHtpc0Vycm9yID8gJyBlcnJvcicg
OiAnJ31gOwogICAgICAgIGNsZWFyVGltZW91dCh0b2FzdFRpbWVyKTsKICAgICAgICB0b2FzdFRp
bWVyID0gc2V0VGltZW91dCgoKSA9PiB7IGVsLmNsYXNzTmFtZSA9ICd0b2FzdCc7IH0sIDI4MDAp
OwogICAgICB9CgogICAgICBmdW5jdGlvbiBzZXRFcnJvcihtc2cgPSAnJykgewogICAgICAgIGNv
bnN0IHBhbmVsID0gJCgnI2Vycm9yLXBhbmVsJyk7CiAgICAgICAgY29uc3QgZG90ID0gJCgnI2Nv
bm4tZG90Jyk7CiAgICAgICAgcGFuZWwudGV4dENvbnRlbnQgPSBtc2c7CiAgICAgICAgcGFuZWwu
c3R5bGUuZGlzcGxheSA9IG1zZyA/ICdibG9jaycgOiAnbm9uZSc7CiAgICAgICAgZG90LmNsYXNz
TGlzdC50b2dnbGUoJ2Vycm9yJywgQm9vbGVhbihtc2cpKTsKICAgICAgfQoKICAgICAgYXN5bmMg
ZnVuY3Rpb24gY29weVRleHQodGV4dCwgc3VjY2Vzc01zZykgewogICAgICAgIHRyeSB7CiAgICAg
ICAgICBpZiAobmF2aWdhdG9yLmNsaXBib2FyZCAmJiBuYXZpZ2F0b3IuY2xpcGJvYXJkLndyaXRl
VGV4dCkgewogICAgICAgICAgICBhd2FpdCBuYXZpZ2F0b3IuY2xpcGJvYXJkLndyaXRlVGV4dCh0
ZXh0KTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHRocm93IG5ldyBFcnJvcignZmFs
bGJhY2snKTsKICAgICAgICAgIH0KICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNj
ZXNzTXNnKTsKICAgICAgICAgIHJldHVybiB0cnVlOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAg
ICAgICAgIHRyeSB7CiAgICAgICAgICAgIGNvbnN0IGFyZWEgPSBkb2N1bWVudC5jcmVhdGVFbGVt
ZW50KCd0ZXh0YXJlYScpOwogICAgICAgICAgICBhcmVhLnZhbHVlID0gdGV4dDsKICAgICAgICAg
ICAgYXJlYS5zdHlsZS5wb3NpdGlvbiA9ICdmaXhlZCc7CiAgICAgICAgICAgIGFyZWEuc3R5bGUu
b3BhY2l0eSA9ICcwJzsKICAgICAgICAgICAgZG9jdW1lbnQuYm9keS5hcHBlbmRDaGlsZChhcmVh
KTsKICAgICAgICAgICAgYXJlYS5zZWxlY3QoKTsKICAgICAgICAgICAgZG9jdW1lbnQuZXhlY0Nv
bW1hbmQoJ2NvcHknKTsKICAgICAgICAgICAgYXJlYS5yZW1vdmUoKTsKICAgICAgICAgICAgaWYg
KHN1Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgICByZXR1cm4gdHJ1ZTsK
ICAgICAgICAgIH0gY2F0Y2ggKF9fKSB7CiAgICAgICAgICAgIHRvYXN0KCflpI3liLblpLHotKXv
vIzor7fmiYvliqjlpI3liLYnLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuIGZhbHNlOwogICAg
ICAgICAgfQogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gcmVxdWVzdChw
YXRoLCBvcHRpb25zID0ge30pIHsKICAgICAgICBjb25zdCBoZWFkZXJzID0geyBBY2NlcHQ6ICdh
cHBsaWNhdGlvbi9qc29uJywgLi4uKG9wdGlvbnMuaGVhZGVycyB8fCB7fSkgfTsKICAgICAgICBp
ZiAob3B0aW9ucy5tZXRob2QgJiYgb3B0aW9ucy5tZXRob2QgIT09ICdHRVQnKSB7CiAgICAgICAg
ICBoZWFkZXJzWydYLVNCLUFkbWluJ10gPSAnMSc7CiAgICAgICAgICBoZWFkZXJzWydDb250ZW50
LVR5cGUnXSA9ICdhcHBsaWNhdGlvbi9qc29uJzsKICAgICAgICB9CiAgICAgICAgY29uc3QgcmVz
cCA9IGF3YWl0IGZldGNoKGAvYWRtaW4vYXBpJHtwYXRofWAsIHsKICAgICAgICAgIGNhY2hlOiAn
bm8tc3RvcmUnLAogICAgICAgICAgY3JlZGVudGlhbHM6ICdzYW1lLW9yaWdpbicsCiAgICAgICAg
ICAuLi5vcHRpb25zLAogICAgICAgICAgaGVhZGVycwogICAgICAgIH0pOwogICAgICAgIGxldCBk
YXRhID0ge307CiAgICAgICAgdHJ5IHsgZGF0YSA9IGF3YWl0IHJlc3AuanNvbigpOyB9IGNhdGNo
IChfKSB7fQogICAgICAgIGlmICghcmVzcC5vaykgdGhyb3cgbmV3IEVycm9yKGRhdGEuZXJyb3Ig
fHwgYOivt+axguWksei0pe+8iCR7cmVzcC5zdGF0dXN977yJYCk7CiAgICAgICAgcmV0dXJuIGRh
dGE7CiAgICAgIH0KCiAgICAgIC8qIFJlbmRlciA2MC1zZWNvbmQgV2F2ZWZvcm0gU1ZHICovCiAg
ICAgIGZ1bmN0aW9uIGRyYXdXYXZlKCkgewogICAgICAgIGNvbnN0IHN2ZyA9ICQoJyNtaW5pLXdh
dmUnKTsKICAgICAgICBjb25zdCB3ID0gNDgwLCBoID0gNTgsIHBhZFRvcCA9IDYsIHBhZEJvdCA9
IDQ7CiAgICAgICAgY29uc3QgcGVhayA9IE1hdGgubWF4KDEwMjQsIC4uLnN0YXRlLndhdmUpOwog
ICAgICAgIGNvbnN0IHB0cyA9IHN0YXRlLndhdmUubWFwKCh2LCBpKSA9PiB7CiAgICAgICAgICBj
b25zdCB4ID0gKGkgKiB3IC8gKHN0YXRlLndhdmUubGVuZ3RoIC0gMSkpLnRvRml4ZWQoMSk7CiAg
ICAgICAgICBjb25zdCB5ID0gKGggLSBwYWRCb3QgLSAoTWF0aC5tYXgoMCwgdikgLyBwZWFrKSAq
IChoIC0gcGFkVG9wIC0gcGFkQm90KSkudG9GaXhlZCgxKTsKICAgICAgICAgIHJldHVybiBbeCwg
eV07CiAgICAgICAgfSk7CiAgICAgICAgY29uc3QgZCA9IHB0cy5tYXAoKHAsIGkpID0+IGAke2kg
PyAnTCcgOiAnTSd9JHtwWzBdfSwke3BbMV19YCkuam9pbignICcpOwogICAgICAgIGNvbnN0IGFy
ZWEgPSBgJHtkfSBMJHt3fSwke2h9IEwwLCR7aH0gWmA7CiAgICAgICAgc3ZnLmlubmVySFRNTCA9
IGA8cGF0aCBkPSIke2FyZWF9IiBmaWxsPSJ2YXIoLS1hY2NlbnQpIiBvcGFjaXR5PSIwLjEyIi8+
PHBhdGggZD0iJHtkfSIgZmlsbD0ibm9uZSIgc3Ryb2tlPSJ2YXIoLS1hY2NlbnQpIiBzdHJva2Ut
d2lkdGg9IjIiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIgc3Ryb2tlLWxpbmVqb2luPSJyb3VuZCIv
PmA7CiAgICAgICAgY29uc3QgbWF4T2JzZXJ2ZWQgPSBNYXRoLm1heCguLi5zdGF0ZS53YXZlKTsK
ICAgICAgICAkKCcjd2F2ZS1tZXRhJykudGV4dENvbnRlbnQgPSBg5YWo5L2T55So5oi35LiK5Lyg
5LiO5LiL6L295ZCI6K6hIMK3IDYw56eS5bOw5YC8ICR7Zm9ybWF0U3BlZWQobWF4T2JzZXJ2ZWQp
fWA7CiAgICAgIH0KCiAgICAgIC8qIDMwLWRheSBEYWlseSBUcmFmZmljIEhpc3RvcnkgU1ZHIEJh
ciBDaGFydCAoNjBzIHBvbGxpbmcpICovCiAgICAgIGZ1bmN0aW9uIHN5bmNIaXN0b3J5VXNlck9w
dGlvbnMoKSB7CiAgICAgICAgY29uc3Qgc2VsZWN0ID0gJCgnI2hpc3QtdXNlci1zZWxlY3QnKTsK
ICAgICAgICBjb25zdCBzaWcgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiBgJHt1LnVzZXJuYW1lfTok
e3Uubm90ZSB8fCAnJ31gKS5qb2luKCd8Jyk7CiAgICAgICAgaWYgKHNpZyA9PT0gc3RhdGUuaGlz
dFVzZXJTaWcpIHJldHVybjsKICAgICAgICBzdGF0ZS5oaXN0VXNlclNpZyA9IHNpZzsKICAgICAg
ICBjb25zdCBwcmV2ID0gc3RhdGUuaGlzdFVzZXI7CiAgICAgICAgY29uc3Qgc3RpbGxFeGlzdHMg
PSAhcHJldiB8fCBzdGF0ZS51c2Vycy5zb21lKHUgPT4gdS51c2VybmFtZSA9PT0gcHJldik7CiAg
ICAgICAgY29uc3QgbmV4dFZhbCA9IHN0aWxsRXhpc3RzID8gcHJldiA6ICcnOwogICAgICAgIHNl
bGVjdC5pbm5lckhUTUwgPSAnPG9wdGlvbiB2YWx1ZT0iIj7lhajmnI3mgLvorqE8L29wdGlvbj4n
ICsgc3RhdGUudXNlcnMubWFwKHUgPT4gewogICAgICAgICAgY29uc3QgbGFiZWwgPSB1Lm5vdGUg
PyBgJHt1LnVzZXJuYW1lfe+8iCR7dS5ub3Rlfe+8iWAgOiB1LnVzZXJuYW1lOwogICAgICAgICAg
cmV0dXJuIGA8b3B0aW9uIHZhbHVlPSIke2VzY2FwZUh0bWwodS51c2VybmFtZSl9Ij4ke2VzY2Fw
ZUh0bWwobGFiZWwpfTwvb3B0aW9uPmA7CiAgICAgICAgfSkuam9pbignJyk7CiAgICAgICAgc3Rh
dGUuaGlzdFVzZXIgPSBuZXh0VmFsOwogICAgICAgIHNlbGVjdC52YWx1ZSA9IG5leHRWYWw7CiAg
ICAgICAgaWYgKCFzdGlsbEV4aXN0cykgbG9hZEhpc3RvcnkoKTsKICAgICAgfQoKICAgICAgZnVu
Y3Rpb24gcmVuZGVySGlzdG9yeUNoYXJ0KGRhdGEpIHsKICAgICAgICBjb25zdCBzZXJpZXMgPSBB
cnJheS5pc0FycmF5KGRhdGEuc2VyaWVzKSA/IGRhdGEuc2VyaWVzIDogW107CiAgICAgICAgc3Rh
dGUuaGlzdFNlcmllcyA9IHNlcmllczsKICAgICAgICAkKCcjaGlzdC10b3RhbC1iYWRnZScpLnRl
eHRDb250ZW50ID0gYOWQiOiuoSAke2Zvcm1hdEJ5dGVzKGRhdGEudG90YWxfdXNlZF9ieXRlcyB8
fCAwKX1gOwogICAgICAgIGNvbnN0IHN2ZyA9ICQoJyNoaXN0LXN2ZycpOwogICAgICAgIGNvbnN0
IHRpcCA9ICQoJyNoaXN0LXRvb2x0aXAnKTsKICAgICAgICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgn
c2hvdycpOwoKICAgICAgICBjb25zdCB3ID0gNDgwLCBoID0gMTEyLCBwYWRMID0gNDYsIHBhZFIg
PSA2LCBwYWRUID0gMTAsIHBhZEIgPSAxODsKICAgICAgICBjb25zdCBwbG90VyA9IHcgLSBwYWRM
IC0gcGFkUjsKICAgICAgICBjb25zdCBwbG90SCA9IGggLSBwYWRUIC0gcGFkQjsKICAgICAgICBj
b25zdCBiYXNlWSA9IHBhZFQgKyBwbG90SDsKCiAgICAgICAgaWYgKCFzZXJpZXMubGVuZ3RoKSB7
CiAgICAgICAgICBzdmcuaW5uZXJIVE1MID0gYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHtiYXNl
WX0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7YmFzZVl9IiBzdHJva2U9InZhcigtLWxpbmUpIiBz
dHJva2Utd2lkdGg9IjEiLz4KICAgICAgICAgICAgPHRleHQgeD0iJHtwYWRMICsgcGxvdFcgLyAy
fSIgeT0iJHtwYWRUICsgcGxvdEggLyAyfSIgdGV4dC1hbmNob3I9Im1pZGRsZSIgZmlsbD0idmFy
KC0tbXV0ZWQpIiBmb250LXNpemU9IjExIj7ov5EgMzAg5aSp5pqC5peg5rWB6YeP6K6w5b2VPC90
ZXh0PmA7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjb25zdCBtYXhWYWwg
PSBNYXRoLm1heCgwLCAuLi5zZXJpZXMubWFwKGQgPT4gTnVtYmVyKGQudXNlZF9ieXRlcyB8fCAw
KSkpOwogICAgICAgIGNvbnN0IGFsbFplcm8gPSBtYXhWYWwgPD0gMDsKICAgICAgICBjb25zdCBu
ID0gc2VyaWVzLmxlbmd0aDsKICAgICAgICBjb25zdCBzbG90ID0gcGxvdFcgLyBuOwogICAgICAg
IGNvbnN0IGJhclcgPSBNYXRoLm1heCg1LCBNYXRoLm1pbigxMCwgc2xvdCAtIDQpKTsKCiAgICAg
ICAgY29uc3QgZ3VpZGVzID0gWwogICAgICAgICAgYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHtw
YWRUfSIgeDI9IiR7dyAtIHBhZFJ9IiB5Mj0iJHtwYWRUfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIg
c3Ryb2tlLWRhc2hhcnJheT0iMyAzIiBzdHJva2Utd2lkdGg9IjEiLz5gLAogICAgICAgICAgYDxs
aW5lIHgxPSIke3BhZEx9IiB5MT0iJHtwYWRUICsgcGxvdEggLyAyfSIgeDI9IiR7dyAtIHBhZFJ9
IiB5Mj0iJHtwYWRUICsgcGxvdEggLyAyfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLWRh
c2hhcnJheT0iMyAzIiBzdHJva2Utd2lkdGg9IjEiLz5gLAogICAgICAgICAgYDxsaW5lIHgxPSIk
e3BhZEx9IiB5MT0iJHtiYXNlWX0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7YmFzZVl9IiBzdHJv
a2U9InZhcigtLWxpbmUpIiBzdHJva2Utd2lkdGg9IjEiLz5gCiAgICAgICAgXTsKCiAgICAgICAg
Y29uc3QgeUxhYmVscyA9IGFsbFplcm8KICAgICAgICAgID8gYDx0ZXh0IHg9IiR7cGFkTCAtIDV9
IiB5PSIke2Jhc2VZICsgM30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIg
Zm9udC1zaXplPSIxMCI+MCBCPC90ZXh0PmAKICAgICAgICAgIDogYDx0ZXh0IHg9IiR7cGFkTCAt
IDV9IiB5PSIke3BhZFQgKyA0fSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQp
IiBmb250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMobWF4VmFsKSl9PC90ZXh0
PgogICAgICAgICAgICAgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7cGFkVCArIHBsb3RIIC8g
MiArIDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0i
MTAiPiR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhtYXhWYWwgLyAyKSl9PC90ZXh0PgogICAgICAg
ICAgICAgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7YmFzZVkgKyAzfSIgdGV4dC1hbmNob3I9
ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4wPC90ZXh0PmA7CgogICAg
ICAgIGNvbnN0IHhJbmRpY2VzID0gQXJyYXkuZnJvbShuZXcgU2V0KFswLCBNYXRoLmZsb29yKChu
IC0gMSkgLyAyKSwgbiAtIDFdKSk7CiAgICAgICAgY29uc3QgeExhYmVscyA9IHhJbmRpY2VzLm1h
cChpZHggPT4gewogICAgICAgICAgY29uc3QgY3ggPSBwYWRMICsgaWR4ICogc2xvdCArIHNsb3Qg
LyAyOwogICAgICAgICAgY29uc3QgYW5jaG9yID0gaWR4ID09PSAwID8gJ3N0YXJ0JyA6IGlkeCA9
PT0gbiAtIDEgPyAnZW5kJyA6ICdtaWRkbGUnOwogICAgICAgICAgY29uc3QgeFBvcyA9IGlkeCA9
PT0gMCA/IHBhZEwgOiBpZHggPT09IG4gLSAxID8gKHcgLSBwYWRSKSA6IGN4OwogICAgICAgICAg
Y29uc3QgbGFiZWwgPSBTdHJpbmcoc2VyaWVzW2lkeF0uZGF5IHx8ICcnKS5zbGljZSg1KTsKICAg
ICAgICAgIHJldHVybiBgPHRleHQgeD0iJHt4UG9zLnRvRml4ZWQoMSl9IiB5PSIke2ggLSAzfSIg
dGV4dC1hbmNob3I9IiR7YW5jaG9yfSIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEw
Ij4ke2VzY2FwZUh0bWwobGFiZWwpfTwvdGV4dD5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAg
ICAgICBjb25zdCBiYXJzID0gc2VyaWVzLm1hcCgoaXRlbSwgaSkgPT4gewogICAgICAgICAgY29u
c3QgdmFsID0gTnVtYmVyKGl0ZW0udXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICAgIGNvbnN0IHgg
PSBwYWRMICsgaSAqIHNsb3QgKyAoc2xvdCAtIGJhclcpIC8gMjsKICAgICAgICAgIGNvbnN0IGJo
ID0gYWxsWmVybyA/IDIgOiAodmFsID4gMCA/IE1hdGgubWF4KDMsICh2YWwgLyBtYXhWYWwpICog
KHBsb3RIIC0gMikpIDogMik7CiAgICAgICAgICBjb25zdCB5ID0gYmFzZVkgLSBiaDsKICAgICAg
ICAgIGNvbnN0IGlzWmVybyA9IHZhbCA8PSAwOwogICAgICAgICAgY29uc3QgcnggPSBpc1plcm8g
PyAxIDogMi41OwogICAgICAgICAgcmV0dXJuIGA8cmVjdCBjbGFzcz0iaGlzdC1iYXIke2lzWmVy
byA/ICcgemVybycgOiAnJ30iIGRhdGEtaGlzdC1iYXI9IiR7aX0iIHg9IiR7eC50b0ZpeGVkKDEp
fSIgeT0iJHt5LnRvRml4ZWQoMSl9IiB3aWR0aD0iJHtiYXJXLnRvRml4ZWQoMSl9IiBoZWlnaHQ9
IiR7YmgudG9GaXhlZCgxKX0iIHJ4PSIke3J4fSIvPgogICAgICAgICAgICA8cmVjdCBjbGFzcz0i
aGlzdC1oaXQiIGRhdGEtaGlzdC1pZHg9IiR7aX0iIHg9IiR7KHBhZEwgKyBpICogc2xvdCkudG9G
aXhlZCgxKX0iIHk9IiR7cGFkVH0iIHdpZHRoPSIke3Nsb3QudG9GaXhlZCgxKX0iIGhlaWdodD0i
JHtwbG90SH0iLz5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBlbXB0eUhp
bnQgPSBhbGxaZXJvCiAgICAgICAgICA/IGA8dGV4dCB4PSIke3BhZEwgKyBwbG90VyAvIDJ9IiB5
PSIke3BhZFQgKyBwbG90SCAvIDIgLSAyfSIgdGV4dC1hbmNob3I9Im1pZGRsZSIgZmlsbD0idmFy
KC0tbXV0ZWQpIiBmb250LXNpemU9IjExIj7ov5EgMzAg5aSp5pqC5peg5rWB6YeP6K6w5b2VPC90
ZXh0PmAKICAgICAgICAgIDogJyc7CgogICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgJHtndWlkZXMu
am9pbignJyl9JHt5TGFiZWxzfSR7eExhYmVsc30ke2JhcnN9JHtlbXB0eUhpbnR9YDsKICAgICAg
fQoKICAgICAgbGV0IGhpc3RSZXFTZXEgPSAwOwogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkSGlz
dG9yeShmb3JjZSA9IGZhbHNlKSB7CiAgICAgICAgaWYgKHN0YXRlLmhpc3RMb2FkaW5nICYmICFm
b3JjZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IHNlcSA9ICsraGlzdFJlcVNlcTsKICAgICAgICBz
dGF0ZS5oaXN0TG9hZGluZyA9IHRydWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IHEg
PSBzdGF0ZS5oaXN0VXNlciA/IGAmdXNlcm5hbWU9JHtlbmNvZGVVUklDb21wb25lbnQoc3RhdGUu
aGlzdFVzZXIpfWAgOiAnJzsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KGAv
aGlzdG9yeT9kYXlzPTMwJHtxfWApOwogICAgICAgICAgaWYgKHNlcSA9PT0gaGlzdFJlcVNlcSkg
cmVuZGVySGlzdG9yeUNoYXJ0KGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAg
IGlmIChzZXEgPT09IGhpc3RSZXFTZXEpICQoJyNoaXN0LXRvdGFsLWJhZGdlJykudGV4dENvbnRl
bnQgPSAn5Yqg6L295aSx6LSlJzsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgaWYgKHNl
cSA9PT0gaGlzdFJlcVNlcSkgc3RhdGUuaGlzdExvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAg
ICAgIH0KCiAgICAgICQoJyNoaXN0LXVzZXItc2VsZWN0JykuYWRkRXZlbnRMaXN0ZW5lcignY2hh
bmdlJywgZSA9PiB7CiAgICAgICAgc3RhdGUuaGlzdFVzZXIgPSBlLnRhcmdldC52YWx1ZTsKICAg
ICAgICBsb2FkSGlzdG9yeSh0cnVlKTsKICAgICAgfSk7CgogICAgICAkKCcjaGlzdC1zdmcnKS5h
ZGRFdmVudExpc3RlbmVyKCdtb3VzZW1vdmUnLCBlID0+IHsKICAgICAgICBjb25zdCBoaXQgPSBl
LnRhcmdldC5jbG9zZXN0KCdbZGF0YS1oaXN0LWlkeF0nKTsKICAgICAgICBjb25zdCB0aXAgPSAk
KCcjaGlzdC10b29sdGlwJyk7CiAgICAgICAgaWYgKCFoaXQpIHsKICAgICAgICAgIHRpcC5jbGFz
c0xpc3QucmVtb3ZlKCdzaG93Jyk7CiAgICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5h
Y3RpdmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGlkeCA9IE51bWJlcihoaXQuZGF0
YXNldC5oaXN0SWR4KTsKICAgICAgICBjb25zdCBpdGVtID0gc3RhdGUuaGlzdFNlcmllc1tpZHhd
OwogICAgICAgIGlmICghaXRlbSkgcmV0dXJuOwogICAgICAgICQkKCcjaGlzdC1zdmcgLmhpc3Qt
YmFyLmFjdGl2ZScpLmZvckVhY2goYiA9PiBiLmNsYXNzTGlzdC5yZW1vdmUoJ2FjdGl2ZScpKTsK
ICAgICAgICBjb25zdCBiYXIgPSAkKGAjaGlzdC1zdmcgW2RhdGEtaGlzdC1iYXI9IiR7aWR4fSJd
YCk7CiAgICAgICAgaWYgKGJhcikgYmFyLmNsYXNzTGlzdC5hZGQoJ2FjdGl2ZScpOwogICAgICAg
IHRpcC5pbm5lckhUTUwgPSBgPGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NzAwO21hcmdpbi1ib3R0
b206MnB4Ij4ke2VzY2FwZUh0bWwoaXRlbS5kYXkpfTwvZGl2PgogICAgICAgICAgPGRpdj7mgLvo
rqHvvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS51c2VkX2J5dGVzKSl9PC9kaXY+CiAg
ICAgICAgICA8ZGl2PuS4iuS8oO+8miR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhpdGVtLnVwbG9h
ZF9ieXRlcykpfSDCtyDkuIvovb3vvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS5kb3du
bG9hZF9ieXRlcykpfTwvZGl2PmA7CiAgICAgICAgdGlwLmNsYXNzTGlzdC5hZGQoJ3Nob3cnKTsK
ICAgICAgICBjb25zdCB3cmFwUmVjdCA9ICQoJyNoaXN0LXdyYXAnKS5nZXRCb3VuZGluZ0NsaWVu
dFJlY3QoKTsKICAgICAgICBjb25zdCB0aXBXID0gdGlwLm9mZnNldFdpZHRoIHx8IDE2MDsKICAg
ICAgICBjb25zdCByYXRpbyA9IChpZHggKyAwLjUpIC8gTWF0aC5tYXgoMSwgc3RhdGUuaGlzdFNl
cmllcy5sZW5ndGgpOwogICAgICAgIGNvbnN0IGFwcHJveFggPSA0NiArIHJhdGlvICogKHdyYXBS
ZWN0LndpZHRoIC0gNTIpOwogICAgICAgIGNvbnN0IGxlZnQgPSByYXRpbyA+IDAuNTUKICAgICAg
ICAgID8gTWF0aC5tYXgoNCwgYXBwcm94WCAtIHRpcFcgLSAxMCkKICAgICAgICAgIDogTWF0aC5t
aW4od3JhcFJlY3Qud2lkdGggLSB0aXBXIC0gNCwgYXBwcm94WCArIDEwKTsKICAgICAgICB0aXAu
c3R5bGUubGVmdCA9IGAke01hdGgucm91bmQobGVmdCl9cHhgOwogICAgICB9KTsKCiAgICAgICQo
JyNoaXN0LXN2ZycpLmFkZEV2ZW50TGlzdGVuZXIoJ21vdXNlbGVhdmUnLCAoKSA9PiB7CiAgICAg
ICAgJCgnI2hpc3QtdG9vbHRpcCcpLmNsYXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsKICAgICAgICAk
JCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3RpdmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3Qu
cmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAgIH0pOwoKICAgICAgZHJhd1dhdmUoKTsKCiAgICAgIC8q
IFVwZGF0ZSBkeW5hbWljIG1ldHJpY3MgaW5zaWRlIGV4aXN0aW5nIGNhcmQvcm93ICovCiAgICAg
IGZ1bmN0aW9uIHVwZGF0ZU5ldEJhZGdlKGNvbnRhaW5lciwgdXNlcikgewogICAgICAgIGNvbnN0
IGVsID0gY29udGFpbmVyLnF1ZXJ5U2VsZWN0b3IoJ1tkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiXScp
OwogICAgICAgIGlmICghZWwpIHJldHVybjsKICAgICAgICBjb25zdCBzdGFjayA9IHVzZXIuYWNj
ZXNzX3N0YWNrIHx8ICdpZGxlJzsKICAgICAgICBjb25zdCBsYXN0ID0gdXNlci5sYXN0X2FjY2Vz
c19zdGFjayB8fCAnJzsKICAgICAgICBjb25zdCBrZXkgPSBgJHtzdGFja306JHtsYXN0fWA7CiAg
ICAgICAgaWYgKGVsLmRhdGFzZXQubmV0S2V5ID09PSBrZXkpIHJldHVybjsKICAgICAgICBlbC5k
YXRhc2V0Lm5ldEtleSA9IGtleTsKICAgICAgICBpZiAoc3RhY2sgPT09ICdpcHY2JykgewogICAg
ICAgICAgZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRnZSBuZXQtdjYnOwogICAgICAgICAgZWwudGV4
dENvbnRlbnQgPSAnSVB2Nic7CiAgICAgICAgICBlbC50aXRsZSA9ICflvZPliY3pgJrov4cgSVB2
NiDmjqXlhaUnOwogICAgICAgIH0gZWxzZSBpZiAoc3RhY2sgPT09ICdpcHY0JykgewogICAgICAg
ICAgZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRnZSBuZXQtdjQnOwogICAgICAgICAgZWwudGV4dENv
bnRlbnQgPSAnSVB2NCc7CiAgICAgICAgICBlbC50aXRsZSA9ICflvZPliY3pgJrov4cgSVB2NCDm
jqXlhaUnOwogICAgICAgIH0gZWxzZSBpZiAoc3RhY2sgPT09ICdkdWFsJykgewogICAgICAgICAg
ZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRnZSBuZXQtZHVhbCc7CiAgICAgICAgICBlbC50ZXh0Q29u
dGVudCA9ICflj4zmoIggdjQrdjYnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN5ZCM5pe2
5a2Y5ZyoIElQdjQg5LiOIElQdjYg5rWB6YePJzsKICAgICAgICB9IGVsc2UgewogICAgICAgICAg
Y29uc3QgbGFzdE1hcCA9IHsgaXB2NjogJ0lQdjYnLCBpcHY0OiAnSVB2NCcsIGR1YWw6ICflj4zm
oIgnIH07CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC1pZGxlJzsKICAg
ICAgICAgIGVsLnRleHRDb250ZW50ID0gJ+epuumXsic7CiAgICAgICAgICBlbC50aXRsZSA9IGDo
toXov4cgNjAg56eS5peg5rWB6YePIMK3IOS4iuasoeaOpeWFpe+8miR7bGFzdE1hcFtsYXN0XSB8
fCAn5pqC5peg6K6w5b2VJ31gOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gZmls
bFVzZXJOb2RlKGNvbnRhaW5lciwgdXNlcikgewogICAgICAgIGNvbnN0IHEgPSBxdW90YVBhcnRz
KHVzZXIpOwogICAgICAgIGNvbnN0IHNldFR4dCA9IChmaWVsZCwgdmFsKSA9PiB7CiAgICAgICAg
ICBjb25zdCBlbCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKGBbZGF0YS1maWVsZD0iJHtmaWVs
ZH0iXWApOwogICAgICAgICAgaWYgKGVsKSBlbC50ZXh0Q29udGVudCA9IHZhbDsKICAgICAgICB9
OwogICAgICAgIHVwZGF0ZU5ldEJhZGdlKGNvbnRhaW5lciwgdXNlcik7CiAgICAgICAgc2V0VHh0
KCdzcGVlZCcsIGZvcm1hdFNwZWVkKHVzZXIuc3BlZWRfYnBzKSk7CiAgICAgICAgc2V0VHh0KCd1
cGxvYWQnLCBmb3JtYXRCeXRlcyh1c2VyLnVwbG9hZF9ieXRlcykpOwogICAgICAgIHNldFR4dCgn
ZG93bmxvYWQnLCBmb3JtYXRCeXRlcyh1c2VyLmRvd25sb2FkX2J5dGVzKSk7CiAgICAgICAgc2V0
VHh0KCd1cGRvd24nLCBgJHtmb3JtYXRCeXRlcyh1c2VyLnVwbG9hZF9ieXRlcyl9IC8gJHtmb3Jt
YXRCeXRlcyh1c2VyLmRvd25sb2FkX2J5dGVzKX1gKTsKICAgICAgICBzZXRUeHQoJ3VzZWQnLCBm
b3JtYXRCeXRlcyh1c2VyLnVzZWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ3F1b3RhLWxlZnQn
LCB1c2VyLnVzZXNfc2VydmVyX3F1b3RhCiAgICAgICAgICA/IGDlhbHkuqvmsaDlt7LnlKggJHtm
b3JtYXRCeXRlcyhxLnVzZWQpfWAKICAgICAgICAgIDogYOacrOaciOW3sueUqCAke2Zvcm1hdEJ5
dGVzKHEudXNlZCl9YCk7CiAgICAgICAgc2V0VHh0KCdxdW90YS1yaWdodCcsIHVzZXIudXNlc19z
ZXJ2ZXJfcXVvdGEKICAgICAgICAgID8gYOWFseS6qyAke2Zvcm1hdEJ5dGVzKHEudG90YWwpfSDC
tyDliankvZkgJHtmb3JtYXRCeXRlcyh1c2VyLmRpc3BsYXlfcmVtYWluaW5nX2J5dGVzKX1gCiAg
ICAgICAgICA6IGDpmZDpop0gJHtmb3JtYXRCeXRlcyhxLnRvdGFsKX0gwrcg5Ymp5L2ZICR7Zm9y
bWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YCk7CiAgICAgICAgc2V0VHh0
KCd0LXF1b3RhLXVzZWQnLCBmb3JtYXRCeXRlcyhxLnVzZWQpKTsKICAgICAgICBzZXRUeHQoJ3Qt
cXVvdGEtdG90YWwnLCBmb3JtYXRCeXRlcyhxLnRvdGFsKSk7CiAgICAgICAgc2V0VHh0KCd0LXF1
b3RhLXN1YicsIGAke3VzZXIudXNlc19zZXJ2ZXJfcXVvdGEgPyAn5YWx5Lqr5pyN5Yqh5Zmo5pyI
5rWB6YePJyA6ICfkuKrkurrpmZDpop0nfSDCtyDlj6/nlKggJHtmb3JtYXRCeXRlcyh1c2VyLmRp
c3BsYXlfcmVtYWluaW5nX2J5dGVzKX1gKTsKICAgICAgICBjb25zdCBiYXIgPSBjb250YWluZXIu
cXVlcnlTZWxlY3RvcignW2RhdGEtZmllbGQ9ImJhciJdJyk7CiAgICAgICAgaWYgKGJhcikgewog
ICAgICAgICAgYmFyLnN0eWxlLndpZHRoID0gYCR7cS5wY3QudG9GaXhlZCgyKX0lYDsKICAgICAg
ICAgIGJhci5jbGFzc05hbWUgPSBgYmFyJHtxLmxldmVsID8gJyAnICsgcS5sZXZlbCA6ICcnfWA7
CiAgICAgICAgfQogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJVc2VycygpIHsKICAgICAg
ICBjb25zdCB1c2VycyA9IHN0YXRlLnVzZXJzOwogICAgICAgIGlmICghdXNlcnMubGVuZ3RoKSB7
CiAgICAgICAgICBjYXJkc0JveC5pbm5lckhUTUwgPSAnPGRpdiBjbGFzcz0iZW1wdHktYm94IiBz
dHlsZT0iZ3JpZC1jb2x1bW46MSAvIC0xIj7mmoLml6DnlKjmiLfvvIzngrnlh7vlj7PkuIrop5Lj
gIzvvIsg5paw5bu655So5oi344CN5byA5aeLPC9kaXY+JzsKICAgICAgICAgIHRhYmxlQm9keS5p
bm5lckhUTUwgPSAnPHRyPjx0ZCBjb2xzcGFuPSI5IiBzdHlsZT0idGV4dC1hbGlnbjpjZW50ZXI7
Y29sb3I6dmFyKC0tbXV0ZWQpO3BhZGRpbmc6NDBweCI+5pqC5peg55So5oi3PC90ZD48L3RyPic7
CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjYXJkc0JveC5pbm5lckhUTUwg
PSB1c2Vycy5tYXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgo
dS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAg
Y29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgcmV0dXJuIGA8
YXJ0aWNsZSBjbGFzcz0idS1jYXJkJHt1LmVuYWJsZWQgPyAnJyA6ICcgaXMtZGlzYWJsZWQnfSIg
ZGF0YS1jYXJkLXVzZXI9IiR7dW5hbWV9Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idS10b3Ai
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtaWQiPgogICAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0iYXZhdGFyJHt1LmlzX2FkbWluID8gJyBhZG0nIDogJyd9Ij4ke2luaXRpYWx9PC9kaXY+
CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InUtbmFtZS1yb3ciPgogICAgICAgICAgICAgICAgICAgIDxzcGFuIGNs
YXNzPSJ1LW5hbWUiPiR7dW5hbWV9PC9zcGFuPgogICAgICAgICAgICAgICAgICAgIDxzcGFuIGNs
YXNzPSJ1LXJvbGUiPiR7dS5pc19hZG1pbiA/ICfnrqHnkIblkZgnIDogJ+aZrumAmueUqOaItyd9
PC9zcGFuPgogICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgICAgJHt1Lm5v
dGUgPyBgPGRpdiBjbGFzcz0idS1ub3RlIj4ke2VzY2FwZUh0bWwodS5ub3RlKX08L2Rpdj5gIDog
Jyd9CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtcG9ydHMiPiR7ZXNjYXBlSHRtbChw
b3J0c1RleHQodSkpfTwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAg
PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1iYWRnZXMiPgogICAgICAgICAgICAg
ICAgPHNwYW4gY2xhc3M9Im5ldC1iYWRnZSBuZXQtaWRsZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdl
Ij7nqbrpl7I8L3NwYW4+CiAgICAgICAgICAgICAgICAke3N0YXR1c0JhZGdlSHRtbCh1KX0KICAg
ICAgICAgICAgICAgICR7bW9kZUJhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICAgICR7ZXhwaXJ5
QmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAg
ICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAg
ICAgICAgICAgICA8c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1sZWZ0Ij48L3NwYW4+CiAgICAgICAg
ICAgICAgICA8c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1yaWdodCI+PC9zcGFuPgogICAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InRyYWNrIiBzdHlsZT0ibWFyZ2lu
OjZweCAwIDAiPjxkaXYgY2xhc3M9ImJhciIgZGF0YS1maWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6
MCUiPjwvZGl2PjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAgIDxkaXYgY2xh
c3M9InUtc3RhdHMiPgogICAgICAgICAgICAgIDxkaXY+PHNwYW4+5a6e5pe26YCf5bqmPC9zcGFu
PjxzdHJvbmcgZGF0YS1maWVsZD0ic3BlZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAg
ICAgIDxkaXY+PHNwYW4+5LiK5LygPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0idXBsb2FkIj7i
gJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4i+i9vTwvc3Bhbj48
c3Ryb25nIGRhdGEtZmllbGQ9ImRvd25sb2FkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAg
ICAgICA8ZGl2PjxzcGFuPuS4quS6uuW3sueUqDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVz
ZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAgIDxk
aXYgY2xhc3M9InUtZm9vdCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0
eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJjb3B5IiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7lpI3l
iLborqLpmIU8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gcHJp
bWFyeSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9IiR7dW5h
bWV9Ij7nrqHnkIY8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2FydGlj
bGU+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9
IHVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0IGluaXRpYWwgPSBlc2NhcGVIdG1sKCh1
LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwgMSkudG9VcHBlckNhc2UoKSk7CiAgICAgICAgICBj
b25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51c2VybmFtZSk7CiAgICAgICAgICByZXR1cm4gYDx0
ciBkYXRhLXJvdy11c2VyPSIke3VuYW1lfSI+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJ0LXVzZXIiPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFy
JHt1LmlzX2FkbWluID8gJyBhZG0nIDogJyd9Ij4ke2luaXRpYWx9PC9kaXY+CiAgICAgICAgICAg
ICAgICA8ZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJmb250LXdlaWdodDo2NTAi
PiR7dW5hbWV9PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHls
ZT0iZm9udC1zaXplOjExcHgiPiR7dS5pc19hZG1pbiA/ICfnrqHnkIblkZgnIDogJ+aZrumAmueU
qOaItyd9IMK3ICR7ZXNjYXBlSHRtbChwb3J0c1RleHQodSkpfTwvZGl2PgogICAgICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAg
ICAgIDx0ZD4ke3N0YXR1c0JhZGdlSHRtbCh1KX08L3RkPgogICAgICAgICAgICA8dGQ+PHNwYW4g
Y2xhc3M9Im5ldC1iYWRnZSBuZXQtaWRsZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdlIj7nqbrpl7I8
L3NwYW4+PC90ZD4KICAgICAgICAgICAgPHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQt
bWV0YS1jb2wiPgogICAgICAgICAgICAgICAgJHt1Lm5vdGUgPyBgPHNwYW4gc3R5bGU9ImZvbnQt
c2l6ZToxMnB4Ij4ke2VzY2FwZUh0bWwodS5ub3RlKX08L3NwYW4+YCA6ICcnfQogICAgICAgICAg
ICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2dhcDo1cHg7ZmxleC13cmFwOndyYXAiPiR7
bW9kZUJhZGdlSHRtbCh1KX0ke2V4cGlyeUJhZGdlSHRtbCh1KX08L2Rpdj4KICAgICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9InNw
ZWVkIj7igJQ8L3RkPgogICAgICAgICAgICA8dGQgZGF0YS1maWVsZD0idXBkb3duIj7igJQ8L3Rk
PgogICAgICAgICAgICA8dGQgZGF0YS1maWVsZD0idXNlZCI+4oCUPC90ZD4KICAgICAgICAgICAg
PHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtcXVvdGEiPgogICAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0idC1xdW90YS10b3AiPjxzcGFuIGRhdGEtZmllbGQ9InQtcXVvdGEtdXNlZCI+
4oCUPC9zcGFuPjxzcGFuIGRhdGEtZmllbGQ9InQtcXVvdGEtdG90YWwiPuKAlDwvc3Bhbj48L2Rp
dj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InRyYWNrIiBzdHlsZT0ibWFyZ2luOjVweCAw
IDRweCI+PGRpdiBjbGFzcz0iYmFyIiBkYXRhLWZpZWxkPSJiYXIiIHN0eWxlPSJ3aWR0aDowJSI+
PC9kaXY+PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZv
bnQtc2l6ZToxMXB4IiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXN1YiI+4oCUPC9kaXY+CiAgICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ0LWFjdGlvbnMiPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJjb3B5IiBkYXRhLXVzZXI9IiR7
dW5hbWV9Ij7lpI3liLborqLpmIU8L2J1dHRvbj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBzbSBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJtYW5hZ2UiIGRh
dGEtdXNlcj0iJHt1bmFtZX0iPueuoeeQhjwvYnV0dG9uPgogICAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICA8L3RkPgogICAgICAgICAgPC90cj5gOwogICAgICAgIH0pLmpvaW4oJycpOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXIoZGF0YSkgewogICAgICAgIHN0YXRlLnVzZXJz
ID0gZGF0YS51c2VycyB8fCBbXTsKICAgICAgICBzdGF0ZS50b2RheUNuID0gZGF0YS50b2RheV9j
biB8fCAnJzsKCiAgICAgICAgY29uc3QgdG90YWxzID0gZGF0YS50b3RhbHMgfHwge307CiAgICAg
ICAgY29uc3QgZW5hYmxlZENvdW50ID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gdS5lbmFibGVk
KS5sZW5ndGg7CgogICAgICAgICQoJyNhZG1pbi1uYW1lJykudGV4dENvbnRlbnQgPSBg566h55CG
5ZGYICR7ZGF0YS5hZG1pbiB8fCAnYWRtaW4nfWA7CiAgICAgICAgJCgnI3VwZGF0ZWQnKS50ZXh0
Q29udGVudCA9IGRhdGEucmVmcmVzaGVkX2F0CiAgICAgICAgICA/IGDmm7TmlrDkuo4gJHtuZXcg
RGF0ZShkYXRhLnJlZnJlc2hlZF9hdCkudG9Mb2NhbGVUaW1lU3RyaW5nKCl9YAogICAgICAgICAg
OiAn5bey6L+e5o6lJzsKCiAgICAgICAgLyogVG9wLWxlZnQ6IGxpdmUgc3BlZWQgKyB3YXZlZm9y
bSAqLwogICAgICAgIGNvbnN0IHNwZWVkQnBzID0gTnVtYmVyKHRvdGFscy5zcGVlZF9icHMgfHwg
MCk7CiAgICAgICAgJCgnI2xpdmUtc3BlZWQnKS50ZXh0Q29udGVudCA9IGZvcm1hdFNwZWVkKHRv
dGFscy5zcGVlZF9icHMpOwogICAgICAgICQoJyNhY3RpdmUtdXNlcnMtYmFkZ2UnKS50ZXh0Q29u
dGVudCA9IGDlkK/nlKggJHtlbmFibGVkQ291bnR9IC8gJHt0b3RhbHMudXNlcl9jb3VudCA/PyBz
dGF0ZS51c2Vycy5sZW5ndGh9IOS6umA7CiAgICAgICAgc3RhdGUud2F2ZS5zaGlmdCgpOwogICAg
ICAgIHN0YXRlLndhdmUucHVzaChOdW1iZXIuaXNGaW5pdGUoc3BlZWRCcHMpICYmIHNwZWVkQnBz
ID49IDAgPyBzcGVlZEJwcyA6IDApOwogICAgICAgIGRyYXdXYXZlKCk7CgogICAgICAgIC8qIEJv
dHRvbS1sZWZ0OiBzZXJ2ZXIgbW9udGhseSBxdW90YSBkb251dCArIDQtcm93IEtWICovCiAgICAg
ICAgY29uc3Qgc3J2VG90YWwgPSBOdW1iZXIoZGF0YS5zZXJ2ZXJfbW9udGhseV9xdW90YV9ieXRl
cyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZVc2VkID0gTnVtYmVyKHRvdGFscy51c2VkX2J5dGVz
IHx8IDApOwogICAgICAgIGNvbnN0IHNydlJlbSA9IE51bWJlcihkYXRhLnNlcnZlcl9tb250aGx5
X3JlbWFpbmluZ19ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZQY3QgPSBzcnZUb3RhbCA+
IDAgPyBNYXRoLm1pbigxMDAsIChzcnZVc2VkIC8gc3J2VG90YWwpICogMTAwKSA6IDA7CiAgICAg
ICAgY29uc3QgcmVzZXREYXkgPSBNYXRoLm1heCgxLCBNYXRoLm1pbigzMSwgTnVtYmVyKGRhdGEu
YmlsbGluZ19yZXNldF9kYXkgfHwgMSkpKTsKICAgICAgICBjb25zdCB0cmFmZmljTW9udGggPSBk
YXRhLnRyYWZmaWNfbW9udGggfHwgJ+KAlCc7CgogICAgICAgIGNvbnN0IHRvZGF5UGFydHMgPSBw
YXJzZVltZFBhcnRzKGdldFRvZGF5Q24oKSk7CiAgICAgICAgbGV0IGRheXNUb1Jlc2V0ID0gbnVs
bDsKICAgICAgICBsZXQgbmV4dFJlc2V0U3RyID0gJyc7CiAgICAgICAgaWYgKHRvZGF5UGFydHMp
IHsKICAgICAgICAgIGNvbnN0IFt0eSwgdG0sIHRkXSA9IHRvZGF5UGFydHM7CiAgICAgICAgICBj
b25zdCBjdXJSZXNldCA9IE1hdGgubWluKHJlc2V0RGF5LCBkYXlzSW5Nb250aCh0eSwgdG0pKTsK
ICAgICAgICAgIGxldCByeSA9IHR5LCBybSA9IHRtLCByZCA9IGN1clJlc2V0OwogICAgICAgICAg
aWYgKHRkID49IGN1clJlc2V0KSB7CiAgICAgICAgICAgIGlmICh0bSA9PT0gMTIpIHsgcnkgPSB0
eSArIDE7IHJtID0gMTsgfSBlbHNlIHsgcm0gPSB0bSArIDE7IH0KICAgICAgICAgICAgcmQgPSBN
YXRoLm1pbihyZXNldERheSwgZGF5c0luTW9udGgocnksIHJtKSk7CiAgICAgICAgICB9CiAgICAg
ICAgICBkYXlzVG9SZXNldCA9IE1hdGgucm91bmQoKERhdGUuVVRDKHJ5LCBybSAtIDEsIHJkKSAt
IERhdGUuVVRDKHR5LCB0bSAtIDEsIHRkKSkgLyA4NjQwMDAwMCk7CiAgICAgICAgICBuZXh0UmVz
ZXRTdHIgPSBmbXRZbWQocnksIHJtLCByZCk7CiAgICAgICAgfQoKICAgICAgICBjb25zdCByZXNl
dEJ0biA9ICQoJyNnb3RvLXNldHRpbmdzLWJ0bicpOwogICAgICAgIHJlc2V0QnRuLnRleHRDb250
ZW50ID0gZGF5c1RvUmVzZXQgIT09IG51bGwgPyBg5Ymp5L2ZICR7ZGF5c1RvUmVzZXR9IOWkqemH
jee9rmAgOiAn6LSm5Y2V5LiO6K6+572uJzsKICAgICAgICByZXNldEJ0bi50aXRsZSA9IG5leHRS
ZXNldFN0cgogICAgICAgICAgPyBg5LiL5qyh6YeN572u77yaJHtuZXh0UmVzZXRTdHJ977yIVVRD
KzjvvIzmr4/mnIggJHtyZXNldERheX0g5pel77yJwrcg5b2T5YmN5ZGo5pyf77yaJHt0cmFmZmlj
TW9udGh9IMK3IOeCueWHu+WJjeW+gOi0puWNleS4juiuvue9rmAKICAgICAgICAgIDogYOavj+ac
iCAke3Jlc2V0RGF5fSDml6XvvIhVVEMrOO+8iemHjee9riDCtyDngrnlh7vliY3lvoDotKbljZXk
uI7orr7nva5gOwoKICAgICAgICBjb25zdCByaW5nQ2lyYyA9IDIgKiBNYXRoLlBJICogNDg7CiAg
ICAgICAgY29uc3QgcmluZ0VsID0gJCgnI3NlcnZlci1xdW90YS1yaW5nJyk7CiAgICAgICAgcmlu
Z0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tlLWRhc2hhcnJheScsIHJpbmdDaXJjLnRvRml4ZWQoMikp
OwogICAgICAgIGlmIChzcnZQY3QgPD0gMCkgewogICAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0
ZSgnc3Ryb2tlLWRhc2hvZmZzZXQnLCByaW5nQ2lyYy50b0ZpeGVkKDIpKTsKICAgICAgICAgIHJp
bmdFbC5zdHlsZS5vcGFjaXR5ID0gJzAnOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICByaW5n
RWwuc2V0QXR0cmlidXRlKCdzdHJva2UtZGFzaG9mZnNldCcsIChyaW5nQ2lyYyAqICgxIC0gc3J2
UGN0IC8gMTAwKSkudG9GaXhlZCgyKSk7CiAgICAgICAgICByaW5nRWwuc3R5bGUub3BhY2l0eSA9
ICcxJzsKICAgICAgICB9CiAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnY2xhc3MnLCBgZG9u
dXQtYXJjJHtzcnZQY3QgPj0gMTAwID8gJyBkYW5nZXInIDogc3J2UGN0ID49IDgwID8gJyB3YXJu
JyA6ICcnfWApOwoKICAgICAgICAkKCcjc2VydmVyLXF1b3RhLXBjdCcpLnRleHRDb250ZW50ID0g
YCR7c3J2UGN0LnRvRml4ZWQoMSl9JWA7CiAgICAgICAgJCgnI3NlcnZlci1xdW90YScpLnRleHRD
b250ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2VG90YWwpOwogICAgICAgICQoJyN0b3RhbC11c2VkJyku
dGV4dENvbnRlbnQgPSBmb3JtYXRCeXRlcyhzcnZVc2VkKTsKICAgICAgICAkKCcjc2VydmVyLXVw
ZG93bicpLnRleHRDb250ZW50ID0gYCR7Zm9ybWF0Qnl0ZXModG90YWxzLnVwbG9hZF9ieXRlcyl9
IC8gJHtmb3JtYXRCeXRlcyh0b3RhbHMuZG93bmxvYWRfYnl0ZXMpfWA7CiAgICAgICAgY29uc3Qg
cmVtRWwgPSAkKCcjc2VydmVyLXJlbWFpbmluZycpOwogICAgICAgIHJlbUVsLnRleHRDb250ZW50
ID0gZm9ybWF0Qnl0ZXMoc3J2UmVtKTsKICAgICAgICByZW1FbC5jbGFzc05hbWUgPSBzcnZSZW0g
PD0gMCA/ICdkYW5nZXInIDogJ2dvb2QnOwoKICAgICAgICAvKiBTZXR0aW5ncyB0YWIgaHlkcmF0
aW9uIChvbmx5IHdoZW4gbm90IGRpcnR5KSAqLwogICAgICAgICQoJyNzZXR0aW5ncy1jeWNsZS1u
b3RlJykudGV4dENvbnRlbnQgPSBg5b2T5YmN5ZGo5pyf77yaJHt0cmFmZmljTW9udGh977yIVVRD
KzjvvIlgOwogICAgICAgIGlmICghc3RhdGUuc2V0dGluZ3NEaXJ0eSkgewogICAgICAgICAgJCgn
I3NldC1xdW90YS10YicpLnZhbHVlID0gZGF0YS5zZXJ2ZXJfbW9udGhseV9xdW90YV90YiA/PyA0
OwogICAgICAgICAgJCgnI3NldC1yZXNldC1kYXknKS52YWx1ZSA9IHJlc2V0RGF5OwogICAgICAg
ICAgc3RhdGUuYXV0b0Rpc2FibGUgPSBCb29sZWFuKGRhdGEuYXV0b19kaXNhYmxlX292ZXJfcXVv
dGEpOwogICAgICAgICAgc3luY0F1dG9EaXNhYmxlU3dpdGNoKCk7CiAgICAgICAgICBzdGF0ZS5z
ZXR0aW5nc0h5ZHJhdGVkID0gdHJ1ZTsKICAgICAgICB9CgogICAgICAgIC8qIFVzZXJzIHNlY3Rp
b24gKi8KICAgICAgICBzeW5jSGlzdG9yeVVzZXJPcHRpb25zKCk7CiAgICAgICAgJCgnI3VzZXJz
LXRpdGxlJykudGV4dENvbnRlbnQgPSBg55So5oi35LiO6aKd5bqm77yIJHt0b3RhbHMudXNlcl9j
b3VudCA/PyBzdGF0ZS51c2Vycy5sZW5ndGh977yJYDsKICAgICAgICBjb25zdCBzaWcgPSBgJHtz
dGF0ZS50b2RheUNufTo6YCArIHN0YXRlLnVzZXJzLm1hcCh1ID0+IFsKICAgICAgICAgIHUudXNl
cm5hbWUsIHUuaXNfYWRtaW4gPyAxIDogMCwgdS5lbmFibGVkID8gMSA6IDAsIHUuZGlzYWJsZWRf
cmVhc29uIHx8ICcnLAogICAgICAgICAgdS5ub3RlIHx8ICcnLCB1LmV4cGlyZXNfYXQgfHwgJycs
IHUuc3ViX21vZGUgfHwgJ2NhbXB1cycsCiAgICAgICAgICB1Lmh5c3RlcmlhMl9wb3J0LCB1LnR1
aWNfcG9ydCB8fCAnJywgdS51c2VzX3NlcnZlcl9xdW90YSA/IDEgOiAwCiAgICAgICAgXS5qb2lu
KCc6JykpLmpvaW4oJ3wnKTsKCiAgICAgICAgaWYgKHNpZyAhPT0gc3RhdGUuc2lnbmF0dXJlKSB7
CiAgICAgICAgICBzdGF0ZS5zaWduYXR1cmUgPSBzaWc7CiAgICAgICAgICByZW5kZXJVc2Vycygp
OwogICAgICAgIH0KCiAgICAgICAgc3RhdGUudXNlcnMuZm9yRWFjaCh1ID0+IHsKICAgICAgICAg
IGNvbnN0IGNhcmQgPSBjYXJkc0JveC5xdWVyeVNlbGVjdG9yKGBbZGF0YS1jYXJkLXVzZXI9IiR7
Q1NTLmVzY2FwZSh1LnVzZXJuYW1lKX0iXWApOwogICAgICAgICAgaWYgKGNhcmQpIGZpbGxVc2Vy
Tm9kZShjYXJkLCB1KTsKICAgICAgICAgIGNvbnN0IHJvdyA9IHRhYmxlQm9keS5xdWVyeVNlbGVj
dG9yKGBbZGF0YS1yb3ctdXNlcj0iJHtDU1MuZXNjYXBlKHUudXNlcm5hbWUpfSJdYCk7CiAgICAg
ICAgICBpZiAocm93KSBmaWxsVXNlck5vZGUocm93LCB1KTsKICAgICAgICB9KTsKCiAgICAgICAg
Y29uc3QgZHJTaWcgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiBgJHt1LnVzZXJuYW1lfTokeyh1LmRp
cmVjdF9ydWxlX2dyb3VwcyB8fCBbXSkuam9pbignLCcpfWApLmpvaW4oJ3wnKTsKICAgICAgICBp
ZiAoZHJTaWcgIT09IHN0YXRlLnVzZXJzRGlyZWN0U2lnKSB7CiAgICAgICAgICBzdGF0ZS51c2Vy
c0RpcmVjdFNpZyA9IGRyU2lnOwogICAgICAgICAgaWYgKHN0YXRlLmFjdGl2ZVRhYiA9PT0gJ3J1
bGVzJyAmJiBzdGF0ZS5kckxvYWRlZCkgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAg
ICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWQoc2hvd0Vycm9yID0gdHJ1ZSkgewogICAg
ICAgIGlmIChzdGF0ZS5sb2FkaW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUubG9hZGluZyA9IHRy
dWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcv
dXNlcnMnKTsKICAgICAgICAgIHNldEVycm9yKCcnKTsKICAgICAgICAgIHJlbmRlcihkYXRhKTsK
ICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIGlmIChzaG93RXJyb3IpIHNldEVycm9y
KGVyci5tZXNzYWdlKTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUubG9hZGlu
ZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgY29uc3Qgc2xlZXAgPSBtcyA9PiBu
ZXcgUHJvbWlzZShyZXNvbHZlID0+IHNldFRpbWVvdXQocmVzb2x2ZSwgbXMpKTsKCiAgICAgIGFz
eW5jIGZ1bmN0aW9uIHNtb290aENsb3NlRGlhbG9nKGRsZykgewogICAgICAgIGlmICghZGxnIHx8
ICFkbGcub3BlbikgcmV0dXJuOwogICAgICAgIGRsZy5jbGFzc0xpc3QuYWRkKCdkbGctY2xvc2lu
ZycpOwogICAgICAgIGF3YWl0IHNsZWVwKDE5MCk7CiAgICAgICAgZGxnLmNsYXNzTGlzdC5yZW1v
dmUoJ2RsZy1jbG9zaW5nJyk7CiAgICAgICAgaWYgKGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsKICAg
ICAgfQoKICAgICAgZnVuY3Rpb24gc2hvd0FzeW5jT3ZlcmxheShjb250YWluZXIsIHRpdGxlLCBz
dWIgPSAnJykgewogICAgICAgIGlmICghY29udGFpbmVyKSByZXR1cm4gbnVsbDsKICAgICAgICBj
b25zdCBvbGQgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcignOnNjb3BlID4gLmFzeW5jLW92ZXJs
YXknKTsKICAgICAgICBpZiAob2xkKSBvbGQucmVtb3ZlKCk7CiAgICAgICAgY29uc3QgZWwgPSBk
b2N1bWVudC5jcmVhdGVFbGVtZW50KCdkaXYnKTsKICAgICAgICBlbC5jbGFzc05hbWUgPSAnYXN5
bmMtb3ZlcmxheSc7CiAgICAgICAgZWwuc2V0QXR0cmlidXRlKCdhcmlhLWxpdmUnLCAncG9saXRl
Jyk7CiAgICAgICAgZWwuaW5uZXJIVE1MID0gYDxkaXYgY2xhc3M9ImFzeW5jLXNwaW5uZXIiIGFy
aWEtaGlkZGVuPSJ0cnVlIj48L2Rpdj48ZGl2IGNsYXNzPSJhc3luYy10aXRsZSI+JHtlc2NhcGVI
dG1sKHRpdGxlKX08L2Rpdj4ke3N1YiA/IGA8ZGl2IGNsYXNzPSJhc3luYy1zdWIiPiR7ZXNjYXBl
SHRtbChzdWIpfTwvZGl2PmAgOiAnJ31gOwogICAgICAgIGNvbnRhaW5lci5hcHBlbmRDaGlsZChl
bCk7CiAgICAgICAgcmVxdWVzdEFuaW1hdGlvbkZyYW1lKCgpID0+IGVsLmNsYXNzTGlzdC5hZGQo
J3Nob3cnKSk7CiAgICAgICAgcmV0dXJuIGVsOwogICAgICB9CgogICAgICBmdW5jdGlvbiBtYXJr
T3ZlcmxheVN1Y2Nlc3Mob3ZlcmxheUVsLCB0aXRsZSwgc3ViID0gJycpIHsKICAgICAgICBpZiAo
IW92ZXJsYXlFbCkgcmV0dXJuOwogICAgICAgIG92ZXJsYXlFbC5pbm5lckhUTUwgPSBgPGRpdiBj
bGFzcz0iYXN5bmMtY2hlY2siIGFyaWEtaGlkZGVuPSJ0cnVlIj48c3ZnIHZpZXdCb3g9IjAgMCAy
NCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMi44
IiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiPjxwYXRoIGQ9
Ik01IDEzbDQgNEwxOSA3Ii8+PC9zdmc+PC9kaXY+PGRpdiBjbGFzcz0iYXN5bmMtdGl0bGUiPiR7
ZXNjYXBlSHRtbCh0aXRsZSl9PC9kaXY+JHtzdWIgPyBgPGRpdiBjbGFzcz0iYXN5bmMtc3ViIj4k
e2VzY2FwZUh0bWwoc3ViKX08L2Rpdj5gIDogJyd9YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
cmVtb3ZlQXN5bmNPdmVybGF5KG92ZXJsYXlFbCwgY29udGFpbmVyLCBzaGFrZSA9IGZhbHNlKSB7
CiAgICAgICAgaWYgKG92ZXJsYXlFbCkgb3ZlcmxheUVsLnJlbW92ZSgpOwogICAgICAgIGlmIChz
aGFrZSAmJiBjb250YWluZXIpIHsKICAgICAgICAgIGNvbnRhaW5lci5jbGFzc0xpc3QucmVtb3Zl
KCdkbGctc2hha2UnKTsKICAgICAgICAgIHZvaWQgY29udGFpbmVyLm9mZnNldFdpZHRoOwogICAg
ICAgICAgY29udGFpbmVyLmNsYXNzTGlzdC5hZGQoJ2RsZy1zaGFrZScpOwogICAgICAgICAgc2V0
VGltZW91dCgoKSA9PiBjb250YWluZXIuY2xhc3NMaXN0LnJlbW92ZSgnZGxnLXNoYWtlJyksIDM1
MCk7CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBtdXRhdGUocGF0aCwg
bWV0aG9kLCBib2R5LCBzdWNjZXNzTXNnLCBvcHRzID0ge30pIHsKICAgICAgICBpZiAoc3RhdGUu
YnVzeSkgcmV0dXJuIG51bGw7CiAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgY29u
c3QgYnRuID0gb3B0cy5idG4gfHwgbnVsbDsKICAgICAgICBjb25zdCBwcmV2VGV4dCA9IGJ0biA/
IGJ0bi50ZXh0Q29udGVudCA6ICcnOwogICAgICAgIGlmIChidG4pIHsKICAgICAgICAgIGJ0bi5k
aXNhYmxlZCA9IHRydWU7CiAgICAgICAgICBpZiAob3B0cy5sb2FkaW5nVGV4dCkgYnRuLnRleHRD
b250ZW50ID0gb3B0cy5sb2FkaW5nVGV4dDsKICAgICAgICB9CiAgICAgICAgY29uc3Qgb3Zlcmxh
eSA9IG9wdHMub3ZlcmxheUNvbnRhaW5lcgogICAgICAgICAgPyBzaG93QXN5bmNPdmVybGF5KG9w
dHMub3ZlcmxheUNvbnRhaW5lciwgb3B0cy5sb2FkaW5nVGl0bGUgfHwgb3B0cy5sb2FkaW5nVGV4
dCB8fCAn5aSE55CG5Lit4oCmJywgb3B0cy5sb2FkaW5nU3ViIHx8ICcnKQogICAgICAgICAgOiBu
dWxsOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCByZXMgPSBhd2FpdCByZXF1ZXN0KHBh
dGgsIHsKICAgICAgICAgICAgbWV0aG9kLAogICAgICAgICAgICBib2R5OiBib2R5ID09PSB1bmRl
ZmluZWQgPyB1bmRlZmluZWQgOiBKU09OLnN0cmluZ2lmeShib2R5KQogICAgICAgICAgfSk7CiAg
ICAgICAgICBjb25zdCByZXN1bHQgPSByZXMgfHwgeyBvazogdHJ1ZSB9OwogICAgICAgICAgaWYg
KG92ZXJsYXkpIHsKICAgICAgICAgICAgbWFya092ZXJsYXlTdWNjZXNzKG92ZXJsYXksIG9wdHMu
c3VjY2Vzc1RpdGxlIHx8ICfmk43kvZzlrozmiJAnLCBvcHRzLnN1Y2Nlc3NTdWIgfHwgJycpOwog
ICAgICAgICAgICBhd2FpdCBzbGVlcCg0NTApOwogICAgICAgICAgfQogICAgICAgICAgaWYgKHR5
cGVvZiBvcHRzLm9uU3VjY2VzcyA9PT0gJ2Z1bmN0aW9uJykgewogICAgICAgICAgICBhd2FpdCBv
cHRzLm9uU3VjY2VzcyhyZXN1bHQpOwogICAgICAgICAgfQogICAgICAgICAgcmVtb3ZlQXN5bmNP
dmVybGF5KG92ZXJsYXksIG9wdHMub3ZlcmxheUNvbnRhaW5lciwgZmFsc2UpOwogICAgICAgICAg
aWYgKHN1Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgYXdhaXQgbG9hZCh0
cnVlKTsKICAgICAgICAgIHJldHVybiByZXN1bHQ7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAg
ICAgICAgICByZW1vdmVBc3luY092ZXJsYXkob3ZlcmxheSwgb3B0cy5vdmVybGF5Q29udGFpbmVy
LCB0cnVlKTsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJl
dHVybiBudWxsOwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFs
c2U7CiAgICAgICAgICBpZiAoYnRuKSB7CiAgICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9IGZhbHNl
OwogICAgICAgICAgICBidG4udGV4dENvbnRlbnQgPSBwcmV2VGV4dDsKICAgICAgICAgIH0KICAg
ICAgICB9CiAgICAgIH0KCiAgICAgIC8qIFZpZXcgTW9kZSBUb2dnbGUgKi8KICAgICAgZnVuY3Rp
b24gc2V0Vmlld01vZGUobW9kZSkgewogICAgICAgIHN0YXRlLnZpZXdNb2RlID0gbW9kZTsKICAg
ICAgICBjYXJkc0JveC5zdHlsZS5kaXNwbGF5ID0gbW9kZSA9PT0gJ2NhcmQnID8gJ2dyaWQnIDog
J25vbmUnOwogICAgICAgIHRhYmxlQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAndGFibGUn
ID8gJ2Jsb2NrJyA6ICdub25lJzsKICAgICAgICAkKCcjbW9kZS1jYXJkJykuY2xhc3NMaXN0LnRv
Z2dsZSgnYWN0aXZlJywgbW9kZSA9PT0gJ2NhcmQnKTsKICAgICAgICAkKCcjbW9kZS10YWJsZScp
LmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIG1vZGUgPT09ICd0YWJsZScpOwogICAgICB9CiAg
ICAgICQoJyNtb2RlLWNhcmQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHNldFZp
ZXdNb2RlKCdjYXJkJykpOwogICAgICAkKCcjbW9kZS10YWJsZScpLmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgKCkgPT4gc2V0Vmlld01vZGUoJ3RhYmxlJykpOwoKICAgICAgLyogTWFuYWdlIERy
YXdlciAqLwogICAgICBmdW5jdGlvbiBvcGVuRHJhd2VyKHVzZXIpIHsKICAgICAgICBzdGF0ZS5k
cmF3ZXJVc2VyID0gdXNlci51c2VybmFtZTsKICAgICAgICAkKCcjZC1uYW1lJykudGV4dENvbnRl
bnQgPSB1c2VyLnVzZXJuYW1lOwogICAgICAgICQoJyNkLXJvbGUnKS50ZXh0Q29udGVudCA9IGAk
e3VzZXIuaXNfYWRtaW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke3BvcnRz
VGV4dCh1c2VyKX1gOwogICAgICAgICQoJyNkLW5vdGUnKS52YWx1ZSA9IHVzZXIubm90ZSB8fCAn
JzsKICAgICAgICAkKCcjZC1xdW90YScpLnZhbHVlID0gdXNlci5xdW90YV9nYiA/PyAwOwogICAg
ICAgICQoJyNkLW1vZGUnKS52YWx1ZSA9IHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ25v
cm1hbCcgOiAnY2FtcHVzJzsKICAgICAgICAkKCcjZC1leHAnKS52YWx1ZSA9IHVzZXIuaXNfYWRt
aW4gPyAnJyA6ICh1c2VyLmV4cGlyZXNfYXQgfHwgJycpOwoKICAgICAgICAkKCcjZC1leHAtZmll
bGQnKS5zdHlsZS5kaXNwbGF5ID0gdXNlci5pc19hZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAg
ICAgICAkKCcjZC1kYW5nZXItem9uZScpLnN0eWxlLmRpc3BsYXkgPSB1c2VyLmlzX2FkbWluID8g
J25vbmUnIDogJ2dyaWQnOwogICAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9
IHVzZXIuZW5hYmxlZCA/ICflgZznlKjor6XnlKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7Cgog
ICAgICAgIGRyYXdlck1hc2suY2xhc3NMaXN0LmFkZCgnb3BlbicpOwogICAgICAgIGRyYXdlci5j
bGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1o
aWRkZW4nLCAnZmFsc2UnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY2xvc2VEcmF3ZXIoKSB7
CiAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNlciA9IG51
bGw7CiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAg
ZHJhd2VyLmNsYXNzTGlzdC5yZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0QXR0cmli
dXRlKCdhcmlhLWhpZGRlbicsICd0cnVlJyk7CiAgICAgIH0KCiAgICAgIC8qIEN1c3RvbSAzLVN0
ZXAgQ2FsZW5kYXIgUGlja2VyIChZZWFyIDIwMjUtOTk5OSAtPiBNb250aCAtPiBEYXkpICovCiAg
ICAgIGNvbnN0IERQX01JTl9ZRUFSID0gMjAyNTsKICAgICAgY29uc3QgRFBfTUFYX1lFQVIgPSA5
OTk5OwogICAgICBjb25zdCBkcE1hc2sgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdkaXYnKTsK
ICAgICAgZHBNYXNrLmNsYXNzTmFtZSA9ICdkcC1tYXNrJzsKICAgICAgY29uc3QgZHBFbCA9IGRv
Y3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICBkcEVsLmNsYXNzTmFtZSA9ICdkcC1w
b3BvdmVyJzsKICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ3JvbGUnLCAnZGlhbG9nJyk7CiAgICAg
IGRwRWwuc2V0QXR0cmlidXRlKCdhcmlhLWxhYmVsJywgJ+mAieaLqeWIsOacn+aXpeacnycpOwog
ICAgICBjb25zdCBkcCA9IHsgb3BlbjogZmFsc2UsIHRhcmdldDogbnVsbCwgbW9kZTogJ2RheScs
IHZpZXdZZWFyOiAyMDI1LCB2aWV3TW9udGg6IDEsIHllYXJQYWdlU3RhcnQ6IDIwMjUgfTsKCiAg
ICAgIGZ1bmN0aW9uIHBhcnNlWW1kUGFydHMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxk
ezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSBy
ZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gW051bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pLCBO
dW1iZXIobVszXSldOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGZtdFltZCh5LCBtLCBkKSB7CiAg
ICAgICAgcmV0dXJuIGAke1N0cmluZyh5KS5wYWRTdGFydCg0LCAnMCcpfS0ke1N0cmluZyhtKS5w
YWRTdGFydCgyLCAnMCcpfS0ke1N0cmluZyhkKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAgICAgIH0K
ICAgICAgZnVuY3Rpb24gZGF5c0luTW9udGgoeSwgbSkgewogICAgICAgIHJldHVybiBuZXcgRGF0
ZShEYXRlLlVUQyh5LCBtLCAwKSkuZ2V0VVRDRGF0ZSgpOwogICAgICB9CiAgICAgIGZ1bmN0aW9u
IGFkZERheXNDbGFtcGVkKHltZCwgZGVsdGFEYXlzKSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBw
YXJzZVltZFBhcnRzKHltZCk7CiAgICAgICAgaWYgKCFwYXJ0cykgcmV0dXJuIHltZDsKICAgICAg
ICBjb25zdCBkdCA9IG5ldyBEYXRlKERhdGUuVVRDKHBhcnRzWzBdLCBwYXJ0c1sxXSAtIDEsIHBh
cnRzWzJdICsgZGVsdGFEYXlzKSk7CiAgICAgICAgaWYgKGR0LmdldFVUQ0Z1bGxZZWFyKCkgPiBE
UF9NQVhfWUVBUikgcmV0dXJuICc5OTk5LTEyLTMxJzsKICAgICAgICByZXR1cm4gZm10WW1kKGR0
LmdldFVUQ0Z1bGxZZWFyKCksIGR0LmdldFVUQ01vbnRoKCkgKyAxLCBkdC5nZXRVVENEYXRlKCkp
OwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZFllYXJzQ2xhbXBlZCh5bWQsIGRlbHRhWWVhcnMp
IHsKICAgICAgICBjb25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAo
IXBhcnRzKSByZXR1cm4geW1kOwogICAgICAgIGNvbnN0IG55ID0gcGFydHNbMF0gKyBkZWx0YVll
YXJzOwogICAgICAgIGlmIChueSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwog
ICAgICAgIGNvbnN0IG5kID0gTWF0aC5taW4ocGFydHNbMl0sIGRheXNJbk1vbnRoKG55LCBwYXJ0
c1sxXSkpOwogICAgICAgIHJldHVybiBmbXRZbWQobnksIHBhcnRzWzFdLCBuZCk7CiAgICAgIH0K
ICAgICAgZnVuY3Rpb24geWVhclBhZ2VTdGFydEZvcih5ZWFyKSB7CiAgICAgICAgY29uc3QgY2xh
bXBlZCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgeWVhcikp
OwogICAgICAgIGNvbnN0IHN0YXJ0ID0gRFBfTUlOX1lFQVIgKyBNYXRoLmZsb29yKChjbGFtcGVk
IC0gRFBfTUlOX1lFQVIpIC8gMTIpICogMTI7CiAgICAgICAgcmV0dXJuIE1hdGgubWluKERQX01B
WF9ZRUFSIC0gMTEsIHN0YXJ0KTsKICAgICAgfQogICAgICBmdW5jdGlvbiBwb3NpdGlvbkRhdGVQ
aWNrZXIoKSB7CiAgICAgICAgaWYgKCFkcC5vcGVuIHx8ICFkcC50YXJnZXQpIHJldHVybjsKICAg
ICAgICBjb25zdCByZWN0ID0gZHAudGFyZ2V0LmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAg
ICAgIGNvbnN0IHB3ID0gMjk2OwogICAgICAgIGNvbnN0IHBoID0gZHBFbC5vZmZzZXRIZWlnaHQg
fHwgMzIwOwogICAgICAgIGNvbnN0IGxlZnQgPSBNYXRoLm1heCgxMiwgTWF0aC5taW4od2luZG93
LmlubmVyV2lkdGggLSBwdyAtIDEyLCByZWN0LmxlZnQpKTsKICAgICAgICBjb25zdCBzcGFjZUJl
bG93ID0gd2luZG93LmlubmVySGVpZ2h0IC0gcmVjdC5ib3R0b207CiAgICAgICAgY29uc3QgdG9w
ID0gc3BhY2VCZWxvdyA+PSBwaCArIDEwCiAgICAgICAgICA/IHJlY3QuYm90dG9tICsgNgogICAg
ICAgICAgOiBNYXRoLm1heCgxMiwgcmVjdC50b3AgLSBwaCAtIDYpOwogICAgICAgIGRwRWwuc3R5
bGUubGVmdCA9IGAke01hdGgucm91bmQobGVmdCl9cHhgOwogICAgICAgIGRwRWwuc3R5bGUudG9w
ID0gYCR7TWF0aC5yb3VuZCh0b3ApfXB4YDsKICAgICAgfQogICAgICBmdW5jdGlvbiByZW5kZXJE
YXRlUGlja2VyKCkgewogICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAg
ICAgY29uc3QgdFBhcnRzID0gcGFyc2VZbWRQYXJ0cyh0b2RheUNuKSB8fCBbMjAyNSwgMSwgMV07
CiAgICAgICAgY29uc3QgW3RZLCB0TV0gPSB0UGFydHM7CiAgICAgICAgY29uc3QgbWluQWN0aXZl
WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCB0WSk7CiAgICAgICAgY29uc3Qgc2VsVmFsID0g
ZHAudGFyZ2V0ID8gZHAudGFyZ2V0LnZhbHVlLnRyaW0oKSA6ICcnOwogICAgICAgIGNvbnN0IHNl
bFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhzZWxWYWwpOwogICAgICAgIGxldCBoZWFkSHRtbCA9ICcn
OwogICAgICAgIGxldCBib2R5SHRtbCA9ICcnOwoKICAgICAgICBpZiAoZHAubW9kZSA9PT0gJ3ll
YXInKSB7CiAgICAgICAgICBjb25zdCBzdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRo
Lm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0KSk7CiAgICAgICAgICBkcC55
ZWFyUGFnZVN0YXJ0ID0gc3RhcnQ7CiAgICAgICAgICBjb25zdCBlbmQgPSBzdGFydCArIDExOwog
ICAgICAgICAgaGVhZEh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91
cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kcD0ieS0xMDAiIHRpdGxlPSLliY0gMTAwIOW5tCIgJHtzdGFydCA8PSBEUF9NSU5f
WUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+wqs8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEyIiB0aXRsZT0i
5LiK5LiA6aG1IiAke3N0YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8
L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJkcC1y
YW5nZS1sYWJlbCI+JHtzdGFydH3igJMke2VuZH08L3NwYW4+CiAgICAgICAgICAgIDxkaXYgY2xh
c3M9ImRwLW5hdi1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1i
dG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieSsxMiIgdGl0bGU9IuS4i+S4gOmhtSIgJHtlbmQg
Pj0gRFBfTUFYX1lFQVIgPyAnZGlzYWJsZWQnIDogJyd9PuKAujwvYnV0dG9uPgogICAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Inkr
MTAwIiB0aXRsZT0i5ZCOIDEwMCDlubQiICR7ZW5kID49IERQX01BWF9ZRUFSID8gJ2Rpc2FibGVk
JyA6ICcnfT7CuzwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj5gOwogICAgICAgICAgY29uc3Qg
Y2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IHkgPSBzdGFydDsgeSA8PSBlbmQ7IHkrKykg
ewogICAgICAgICAgICBjb25zdCBkaXNhYmxlZCA9IHkgPCB0WTsKICAgICAgICAgICAgY29uc3Qg
aXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0geTsKICAgICAgICAgICAgY29uc3Qg
aXNUb2RheSA9IHkgPT09IHRZOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNz
PSJkcC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxl
Y3RlZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC15ZWFyPSIke3l9IiAke2Rpc2FibGVk
ID8gJ2Rpc2FibGVkJyA6ICcnfT4ke3l9PC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAg
ICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08
L2Rpdj5gOwogICAgICAgIH0gZWxzZSBpZiAoZHAubW9kZSA9PT0gJ21vbnRoJykgewogICAgICAg
ICAgY29uc3QgY2FuUHJldlllYXIgPSBkcC52aWV3WWVhciA+IG1pbkFjdGl2ZVllYXI7CiAgICAg
ICAgICBjb25zdCBjYW5OZXh0WWVhciA9IGRwLnZpZXdZZWFyIDwgRFBfTUFYX1lFQVI7CiAgICAg
ICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibXktcHJldiIgdGl0bGU9IuS4iuS4gOW5tCIgJHtjYW5Q
cmV2WWVhciA/ICcnIDogJ2Rpc2FibGVkJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0
b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ0by15ZWFyIiB0
aXRsZT0i6YCJ5oup5bm05Lu9Ij4ke2RwLnZpZXdZZWFyfeW5tDwvYnV0dG9uPgogICAgICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1u
ZXh0IiB0aXRsZT0i5LiL5LiA5bm0IiAke2Nhbk5leHRZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7i
gLo8L2J1dHRvbj5gOwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAo
bGV0IG0gPSAxOyBtIDw9IDEyOyBtKyspIHsKICAgICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSBk
cC52aWV3WWVhciA8IHRZIHx8IChkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA8IHRNKTsKICAgICAg
ICAgICAgY29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0gZHAudmlld1ll
YXIgJiYgc2VsUGFydHNbMV0gPT09IG07CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSBkcC52
aWV3WWVhciA9PT0gdFkgJiYgbSA9PT0gdE07CiAgICAgICAgICAgIGNlbGxzLnB1c2goYDxidXR0
b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNTZWwgPyAn
IGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLW1vbnRoPSIke219IiAk
e2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke2195pyIPC9idXR0b24+YCk7CiAgICAgICAg
ICB9CiAgICAgICAgICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxs
cy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBhdE1p
bk1vbnRoID0gZHAudmlld1llYXIgPCB0WSB8fCAoZHAudmlld1llYXIgPT09IHRZICYmIGRwLnZp
ZXdNb250aCA8PSB0TSkgfHwgKGRwLnZpZXdZZWFyIDw9IERQX01JTl9ZRUFSICYmIGRwLnZpZXdN
b250aCA8PSAxKTsKICAgICAgICAgIGNvbnN0IGF0TWF4TW9udGggPSBkcC52aWV3WWVhciA+PSBE
UF9NQVhfWUVBUiAmJiBkcC52aWV3TW9udGggPj0gMTI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAK
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0
YS1kcD0ibS1wcmV2IiB0aXRsZT0i5LiK5Liq5pyIIiAke2F0TWluTW9udGggPyAnZGlzYWJsZWQn
IDogJyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC10aXRsZS1ncm91
cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0
b24iIGRhdGEtZHA9InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ9
5bm0PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0
eXBlPSJidXR0b24iIGRhdGEtZHA9InRvLW1vbnRoIiB0aXRsZT0i6YCJ5oup5pyI5Lu9Ij4ke2Rw
LnZpZXdNb250aH3mnIg8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxi
dXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0tbmV4dCIg
dGl0bGU9IuS4i+S4quaciCIgJHthdE1heE1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7igLo8L2J1
dHRvbj5gOwogICAgICAgICAgY29uc3QgZmlyc3REYXkgPSBuZXcgRGF0ZShEYXRlLlVUQyhkcC52
aWV3WWVhciwgZHAudmlld01vbnRoIC0gMSwgMSkpLmdldFVUQ0RheSgpOwogICAgICAgICAgY29u
c3QgdG90YWxEYXlzID0gZGF5c0luTW9udGgoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCk7CiAg
ICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBm
aXJzdERheTsgaSsrKSBjZWxscy5wdXNoKCc8c3Bhbj48L3NwYW4+Jyk7CiAgICAgICAgICBmb3Ig
KGxldCBkID0gMTsgZCA8PSB0b3RhbERheXM7IGQrKykgewogICAgICAgICAgICBjb25zdCB5bWQg
PSBmbXRZbWQoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCwgZCk7CiAgICAgICAgICAgIGNvbnN0
IGRpc2FibGVkID0geW1kIDwgdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHlt
ZCA9PT0gdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSB5bWQgPT09IHNlbFZhbDsK
ICAgICAgICAgICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/
ICcgaXMtdG9kYXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJi
dXR0b24iIGRhdGEtZHAtZGF5PSIke3ltZH0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9
PiR7ZH08L2J1dHRvbj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYAogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJkcC13ZWVrZGF5cyI+PHNwYW4+5pelPC9zcGFuPjxzcGFuPuS4
gDwvc3Bhbj48c3Bhbj7kuow8L3NwYW4+PHNwYW4+5LiJPC9zcGFuPjxzcGFuPuWbmzwvc3Bhbj48
c3Bhbj7kupQ8L3NwYW4+PHNwYW4+5YWtPC9zcGFuPjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJkcC1kYXlzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfQoKICAgICAg
ICBkcEVsLmlubmVySFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWhlYWQiPiR7aGVh
ZEh0bWx9PC9kaXY+CiAgICAgICAgICAke2JvZHlIdG1sfQogICAgICAgICAgPGRpdiBjbGFzcz0i
ZHAtZm9vdCI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXF1aWNrLWdyb3VwIj4KICAgICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1k
cC1xdWljaz0iMzAiPiszMOWkqTwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNrPSI5MCI+Kzkw5aSpPC9i
dXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJi
dXR0b24iIGRhdGEtZHAtcXVpY2s9IjF5Ij4rMeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIGNsZWFyIiB0eXBlPSJi
dXR0b24iIGRhdGEtZHAtcXVpY2s9ImNsZWFyIj7msLjkuI3ov4fmnJ88L2J1dHRvbj4KICAgICAg
ICAgIDwvZGl2PmA7CiAgICAgICAgcG9zaXRpb25EYXRlUGlja2VyKCk7CiAgICAgIH0KICAgICAg
ZnVuY3Rpb24gb3BlbkRhdGVQaWNrZXIoaW5wdXRFbCkgewogICAgICAgIGNvbnN0IHRvZGF5UGFy
dHMgPSBwYXJzZVltZFBhcnRzKGdldFRvZGF5Q24oKSkgfHwgWzIwMjUsIDEsIDFdOwogICAgICAg
IGNvbnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhpbnB1dEVsLnZhbHVlLnRyaW0oKSk7CiAg
ICAgICAgY29uc3QgYmFzZSA9IHNlbFBhcnRzIHx8IHRvZGF5UGFydHM7CiAgICAgICAgZHAudGFy
Z2V0ID0gaW5wdXRFbDsKICAgICAgICBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFS
LCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgYmFzZVswXSkpOwogICAgICAgIGRwLnZpZXdNb250aCA9
IE1hdGgubWF4KDEsIE1hdGgubWluKDEyLCBiYXNlWzFdKSk7CiAgICAgICAgZHAueWVhclBhZ2VT
dGFydCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIpOwogICAgICAgIGRwLm1vZGUgPSAn
ZGF5JzsKICAgICAgICBkcC5vcGVuID0gdHJ1ZTsKCiAgICAgICAgY29uc3QgaG9zdCA9IGlucHV0
RWwuY2xvc2VzdCgnZGlhbG9nJykgfHwgZG9jdW1lbnQuYm9keTsKICAgICAgICBpZiAoZHBNYXNr
LnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBwZW5kQ2hpbGQoZHBNYXNrKTsKICAgICAgICBp
ZiAoZHBFbC5wYXJlbnROb2RlICE9PSBob3N0KSBob3N0LmFwcGVuZENoaWxkKGRwRWwpOwogICAg
ICAgIGRwTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHBFbC5jbGFzc0xpc3Qu
YWRkKCdvcGVuJyk7CiAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1
bmN0aW9uIGNsb3NlRGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4pIHJldHVybjsK
ICAgICAgICBkcC5vcGVuID0gZmFsc2U7CiAgICAgICAgZHAudGFyZ2V0ID0gbnVsbDsKICAgICAg
ICBkcE1hc2suY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0
LnJlbW92ZSgnb3BlbicpOwogICAgICB9CgogICAgICBkcE1hc2suYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBjbG9zZURhdGVQaWNrZXIpOwogICAgICB3aW5kb3cuYWRkRXZlbnRMaXN0ZW5lcign
cmVzaXplJywgcG9zaXRpb25EYXRlUGlja2VyKTsKICAgICAgZHBFbC5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1
dHRvbicpOwogICAgICAgIGlmICghYnRuIHx8IGJ0bi5kaXNhYmxlZCkgcmV0dXJuOwogICAgICAg
IGlmIChidG4uZGF0YXNldC5kcCkgewogICAgICAgICAgY29uc3QgYWN0ID0gYnRuLmRhdGFzZXQu
ZHA7CiAgICAgICAgICBpZiAoYWN0ID09PSAndG8teWVhcicpIHsgZHAueWVhclBhZ2VTdGFydCA9
IHllYXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIpOyBkcC5tb2RlID0gJ3llYXInOyB9CiAgICAg
ICAgICBlbHNlIGlmIChhY3QgPT09ICd0by1tb250aCcpIHsgZHAubW9kZSA9ICdtb250aCc7IH0K
ICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0g
TWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMDApOyB9CiAgICAgICAg
ICBlbHNlIGlmIChhY3QgPT09ICd5LTEyJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgo
RFBfTUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMik7IH0KICAgICAgICAgIGVsc2UgaWYg
KGFjdCA9PT0gJ3krMTInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVB
UiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0ICsgMTIpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3Qg
PT09ICd5KzEwMCcpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWluKERQX01BWF9ZRUFSIC0g
MTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09
ICdteS1wcmV2JykgeyBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBkcC52aWV3
WWVhciAtIDEpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1uZXh0JykgeyBkcC52
aWV3WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyB9CiAgICAg
ICAgICBlbHNlIGlmIChhY3QgPT09ICdtLXByZXYnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3
TW9udGggPT09IDEpIHsgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmll
d1llYXIgLSAxKTsgZHAudmlld01vbnRoID0gMTI7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3
TW9udGggLT0gMTsKICAgICAgICAgIH0gZWxzZSBpZiAoYWN0ID09PSAnbS1uZXh0JykgewogICAg
ICAgICAgICBpZiAoZHAudmlld01vbnRoID09PSAxMikgeyBkcC52aWV3WWVhciA9IE1hdGgubWlu
KERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyBkcC52aWV3TW9udGggPSAxOyB9CiAgICAg
ICAgICAgIGVsc2UgZHAudmlld01vbnRoICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgICByZW5k
ZXJEYXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChi
dG4uZGF0YXNldC5kcFllYXIpIHsKICAgICAgICAgIGRwLnZpZXdZZWFyID0gTnVtYmVyKGJ0bi5k
YXRhc2V0LmRwWWVhcik7CiAgICAgICAgICBkcC5tb2RlID0gJ21vbnRoJzsKICAgICAgICAgIHJl
bmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYg
KGJ0bi5kYXRhc2V0LmRwTW9udGgpIHsKICAgICAgICAgIGRwLnZpZXdNb250aCA9IE51bWJlcihi
dG4uZGF0YXNldC5kcE1vbnRoKTsKICAgICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICAg
IHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAg
aWYgKGJ0bi5kYXRhc2V0LmRwRGF5KSB7CiAgICAgICAgICBpZiAoZHAudGFyZ2V0KSBkcC50YXJn
ZXQudmFsdWUgPSBidG4uZGF0YXNldC5kcERheTsKICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigp
OwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBR
dWljaykgewogICAgICAgICAgY29uc3QgcSA9IGJ0bi5kYXRhc2V0LmRwUXVpY2s7CiAgICAgICAg
ICBjb25zdCB0b2RheUNuID0gZ2V0VG9kYXlDbigpOwogICAgICAgICAgaWYgKGRwLnRhcmdldCkg
ewogICAgICAgICAgICBpZiAocSA9PT0gJ2NsZWFyJykgZHAudGFyZ2V0LnZhbHVlID0gJyc7CiAg
ICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICczMCcpIGRwLnRhcmdldC52YWx1ZSA9IGFkZERheXND
bGFtcGVkKHRvZGF5Q24sIDMwKTsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzkwJykgZHAu
dGFyZ2V0LnZhbHVlID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgOTApOwogICAgICAgICAgICBl
bHNlIGlmIChxID09PSAnMXknKSBkcC50YXJnZXQudmFsdWUgPSBhZGRZZWFyc0NsYW1wZWQodG9k
YXlDbiwgMSk7CiAgICAgICAgICB9CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAg
ICB9CiAgICAgIH0pOwoKICAgICAgWycjZC1leHAnLCAnI2MtZXhwJ10uZm9yRWFjaChzZWwgPT4g
ewogICAgICAgIGNvbnN0IGVsID0gJChzZWwpOwogICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgKCkgPT4gb3BlbkRhdGVQaWNrZXIoZWwpKTsKICAgICAgICBlbC5hZGRFdmVudExp
c3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicg
fHwgZS5rZXkgPT09ICcgJykgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAg
ICAgICAgIG9wZW5EYXRlUGlja2VyKGVsKTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAg
fSk7CgogICAgICBjcmVhdGVEaWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7
CiAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHsgZS5wcmV2ZW50RGVmYXVsdCgpOyByZXR1cm47IH0K
ICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAg
ICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgfQogICAgICB9KTsKICAgICAgW2RlbGV0
ZURpYWxvZywgcmVzZXREaWFsb2ddLmZvckVhY2goZGxnID0+IHsKICAgICAgICBkbGcuYWRkRXZl
bnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgZS5w
cmV2ZW50RGVmYXVsdCgpOwogICAgICAgIH0pOwogICAgICB9KTsKICAgICAgY3JlYXRlRGlhbG9n
LmFkZEV2ZW50TGlzdGVuZXIoJ2Nsb3NlJywgY2xvc2VEYXRlUGlja2VyKTsKCiAgICAgIGRyYXdl
ck1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUuYnVzeSkg
Y2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAgICQoJyNkLWNsb3NlJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUuYnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAg
ICQoJyNkLWV4cC1jbGVhcicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcj
ZC1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgIGRvY3VtZW50
LmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICBpZiAoZS5rZXkgPT09
ICdFc2NhcGUnKSB7CiAgICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAgICAgICBlLnByZXZl
bnREZWZhdWx0KCk7CiAgICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgICB9CiAgICAgICAgICBpZiAoc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVs
bCAmJiAhcmVzZXREaWFsb2cub3BlbiAmJiAhZGVsZXRlRGlhbG9nLm9wZW4gJiYgIXJlc2V0UmVz
dWx0RGlhbG9nLm9wZW4pIHsKICAgICAgICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICAgIH0K
ICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgJCgnI2RyYXdlci1mb3JtJykuYWRkRXZlbnRMaXN0
ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwog
ICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0g
c3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgY29u
c3QgZXhwaXJlc0F0ID0gdXNlci5pc19hZG1pbiA/ICcnIDogJCgnI2QtZXhwJykudmFsdWUudHJp
bSgpOwogICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0
KGV4cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPn
oa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAg
ICBxdW90YV9nYjogTnVtYmVyKCQoJyNkLXF1b3RhJykudmFsdWUpLAogICAgICAgICAgbm90ZTog
JCgnI2Qtbm90ZScpLnZhbHVlLnRyaW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNB
dCwKICAgICAgICAgIHN1Yl9tb2RlOiAkKCcjZC1tb2RlJykudmFsdWUKICAgICAgICB9OwogICAg
ICAgIGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQo
dXNlci51c2VybmFtZSl9L3Byb2ZpbGVgLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHBh
eWxvYWQsCiAgICAgICAgICBg5bey5pu05pawICR7dXNlci51c2VybmFtZX0g55qE6LWE5paZYCwK
ICAgICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjZC1zYXZlJyksCiAgICAgICAgICAgIGxv
YWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjog
ZHJhd2VyRWwsCiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+ato+WcqOS/neWtmOi1hOaWmeKA
picsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjlhpnlhaXmlbDmja7lupPlubbmm7Tm
lrDnlKjmiLforqLpmIUnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICfotYTmlpnlt7Lkv53l
rZgnLAogICAgICAgICAgICBvblN1Y2Nlc3M6ICgpID0+IGNsb3NlRHJhd2VyKCkKICAgICAgICAg
IH0KICAgICAgICApOwogICAgICB9KTsKCiAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS5hZGRFdmVu
dExpc3RlbmVyKCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3Rh
dGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAg
ICAgIGlmICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgY29uc3QgbmV4
dEVuYWJsZWQgPSAhdXNlci5lbmFibGVkOwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0
ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9
L3N0YXR1c2AsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgeyBlbmFibGVkOiBuZXh0RW5h
YmxlZCB9LAogICAgICAgICAgYOeUqOaItyAke3VzZXIudXNlcm5hbWV9IOW3siR7bmV4dEVuYWJs
ZWQgPyAn5ZCv55SoJyA6ICflgZznlKgnfWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjog
JCgnI2QtdG9nZ2xlLWJ0bicpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogbmV4dEVuYWJsZWQg
PyAn5ZCv55So5Lit4oCmJyA6ICflgZznlKjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsK
ICAgICAgICBpZiAocmVzKSB7CiAgICAgICAgICBjb25zdCB1cGRhdGVkID0gc3RhdGUudXNlcnMu
ZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHVzZXIudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHVw
ZGF0ZWQpICQoJyNkLXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVwZGF0ZWQuZW5hYmxlZCA/
ICflgZznlKjor6XnlKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CiAgICAgICAgfQogICAgICB9
KTsKCiAgICAgICQoJyNkLXJlc2V0LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkg
PT4gewogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFt
ZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRt
aW4pIHJldHVybjsKICAgICAgICAkKCcjcmVzZXQtY29weScpLnRleHRDb250ZW50ID0gYOehruiu
pOmHjee9riAke3VzZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOS4juiKgueCueWvhueggeWQ
l++8n+mHjee9ruWQjuaXp+iuoumYhemTvuaOpeWSjOaXp+WvhueggeWwhueri+WNs+WkseaViO+8
jOW3sui/nuaOpeiuvuWkh+S8mumprOS4iuaWree9keOAgmA7CiAgICAgICAgcmVzZXREaWFsb2cu
c2hvd01vZGFsKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI3Jlc2V0LWNvbmZpcm0nKS5hZGRFdmVu
dExpc3RlbmVyKCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9
IHN0YXRlLmRyYXdlclVzZXI7CiAgICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAg
IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNl
cm5hbWUpfS9yZXNldC1jcmVkZW50aWFsc2AsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICB7
fSwKICAgICAgICAgICcnLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNyZXNldC1j
b25maXJtJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn6YeN572u5Lit4oCmJywKICAgICAg
ICAgICAgb3ZlcmxheUNvbnRhaW5lcjogcmVzZXREaWFsb2csCiAgICAgICAgICAgIGxvYWRpbmdU
aXRsZTogJ+ato+WcqOmHjee9ruWHreaNruKApicsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfm
raPlnKjova7mjaLorqLpmIXku6TniYzkuI7oioLngrnlr4bnoIEnLAogICAgICAgICAgICBzdWNj
ZXNzVGl0bGU6ICflh63mja7lt7Lph43nva4nLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5j
IHJlcyA9PiB7CiAgICAgICAgICAgICAgYXdhaXQgc21vb3RoQ2xvc2VEaWFsb2cocmVzZXREaWFs
b2cpOwogICAgICAgICAgICAgIHN0YXRlLnJlc2V0UmVzdWx0VXJsID0gcmVzLnN1YnNjcmlwdGlv
biB8fCAnJzsKICAgICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LWNvcHknKS50ZXh0Q29udGVu
dCA9IGDlt7Lph43nva4gJHt1c2VybmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB
77yM5pen5Yet6K+B5bey56uL5Y2z5aSx5pWI44CCYDsKICAgICAgICAgICAgICAkKCcjcmVzZXQt
cmVzdWx0LXVybCcpLnRleHRDb250ZW50ID0gc3RhdGUucmVzZXRSZXN1bHRVcmw7CiAgICAgICAg
ICAgICAgaWYgKHN0YXRlLnJlc2V0UmVzdWx0VXJsKSB7CiAgICAgICAgICAgICAgICBhd2FpdCBj
b3B5VGV4dChzdGF0ZS5yZXNldFJlc3VsdFVybCwgYCR7dXNlcm5hbWV9IOeahOaWsOiuoumYheWc
sOWdgOW3suiHquWKqOWkjeWItmApOwogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAg
ICAgICB0b2FzdChgJHt1c2VybmFtZX0g55qE6K6i6ZiF5LiO5a+G56CB5bey6YeN572uYCk7CiAg
ICAgICAgICAgICAgfQogICAgICAgICAgICAgIHJlc2V0UmVzdWx0RGlhbG9nLnNob3dNb2RhbCgp
OwogICAgICAgICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAk
KCcjcmVzZXQtcmVzdWx0LWNvcHktYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9
PiB7CiAgICAgICAgaWYgKHN0YXRlLnJlc2V0UmVzdWx0VXJsKSBjb3B5VGV4dChzdGF0ZS5yZXNl
dFJlc3VsdFVybCwgJ+aWsOiuoumYheWcsOWdgOW3suWkjeWIticpOwogICAgICB9KTsKCiAgICAg
ICQoJyNkLWRlbGV0ZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAg
ICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0
YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1
cm47CiAgICAgICAgJCgnI2RlbGV0ZS1jb3B5JykudGV4dENvbnRlbnQgPSBg5Yig6ZmkICR7dXNl
ci51c2VybmFtZX0g5ZCO77yM5YW26K6i6ZiF5Zyw5Z2A5ZKMIEh5c3RlcmlhMiAvIFRVSUMg5Yet
5o2u5bCG56uL5Y2z5aSx5pWI77yM5q2k5pON5L2c5LiN5Y+v5pKk6ZSA44CCYDsKICAgICAgICBk
ZWxldGVEaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RlbGV0ZS1jb25m
aXJtJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29u
c3QgdXNlcm5hbWUgPSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5hbWUpIHJl
dHVybjsKICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJ
Q29tcG9uZW50KHVzZXJuYW1lKX1gLAogICAgICAgICAgJ0RFTEVURScsCiAgICAgICAgICB1bmRl
ZmluZWQsCiAgICAgICAgICBg55So5oi3ICR7dXNlcm5hbWV9IOW3suWIoOmZpGAsCiAgICAgICAg
ICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2RlbGV0ZS1jb25maXJtJyksCiAgICAgICAgICAgIGxv
YWRpbmdUZXh0OiAn5Yig6Zmk5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjog
ZGVsZXRlRGlhbG9nLAogICAgICAgICAgICBsb2FkaW5nVGl0bGU6IGDmraPlnKjliKDpmaQgJHt1
c2VybmFtZX3igKZgLAogICAgICAgICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo5riF55CG5pWw5o2u
5bqT6K6w5b2V5bm25Zue5pS256uv5Y+jJywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So
5oi35bey5Yig6ZmkJywKICAgICAgICAgICAgb25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAg
ICAgICAgICAgYXdhaXQgc21vb3RoQ2xvc2VEaWFsb2coZGVsZXRlRGlhbG9nKTsKICAgICAgICAg
ICAgICBjbG9zZURyYXdlcigpOwogICAgICAgICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsK
ICAgICAgfSk7CgogICAgICAvKiBDYXJkICYgVGFibGUgQ2xpY2sgRGVsZWdhdGlvbiAqLwogICAg
ICBmdW5jdGlvbiBoYW5kbGVVc2VyQWN0aW9uKGUpIHsKICAgICAgICBjb25zdCBidG4gPSBlLnRh
cmdldC5jbG9zZXN0KCdbZGF0YS1hY3Rpb25dJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsK
ICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09
IGJ0bi5kYXRhc2V0LnVzZXIpOwogICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGlm
IChidG4uZGF0YXNldC5hY3Rpb24gPT09ICdjb3B5JykgewogICAgICAgICAgY29weVRleHQodXNl
ci5zdWJzY3JpcHRpb24sIGAke3VzZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOW3suWkjeWI
tmApOwogICAgICAgIH0gZWxzZSBpZiAoYnRuLmRhdGFzZXQuYWN0aW9uID09PSAnbWFuYWdlJykg
ewogICAgICAgICAgb3BlbkRyYXdlcih1c2VyKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgY2Fy
ZHNCb3guYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBoYW5kbGVVc2VyQWN0aW9uKTsKICAgICAg
dGFibGVCb2R5LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7Cgog
ICAgICAvKiBDcmVhdGUgVXNlciBEaWFsb2cgKi8KICAgICAgJCgnI2FkZC11c2VyLWJ0bicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICQoJyNjLXVzZXJuYW1lJyku
dmFsdWUgPSAnJzsKICAgICAgICAkKCcjYy1xdW90YScpLnZhbHVlID0gJzEwMCc7CiAgICAgICAg
JCgnI2Mtbm90ZScpLnZhbHVlID0gJyc7CiAgICAgICAgJCgnI2MtbW9kZScpLnZhbHVlID0gJ2Nh
bXB1cyc7CiAgICAgICAgJCgnI2MtZXhwJykudmFsdWUgPSAnJzsKICAgICAgICBjcmVhdGVEaWFs
b2cuc2hvd01vZGFsKCk7CiAgICAgICAgJCgnI2MtdXNlcm5hbWUnKS5mb2N1cygpOwogICAgICB9
KTsKICAgICAgJCgnI2MtZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9
PiB7ICQoJyNjLWV4cCcpLnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAg
JCgnI2NyZWF0ZS1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7
CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gJCgn
I2MtdXNlcm5hbWUnKS52YWx1ZS50cmltKCk7CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gJCgn
I2MtZXhwJykudmFsdWUudHJpbSgpOwogICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0t
XGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/m
l6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE
77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBh
eWxvYWQgPSB7CiAgICAgICAgICB1c2VybmFtZSwKICAgICAgICAgIHF1b3RhX2diOiBOdW1iZXIo
JCgnI2MtcXVvdGEnKS52YWx1ZSksCiAgICAgICAgICBub3RlOiAkKCcjYy1ub3RlJykudmFsdWUu
dHJpbSgpLAogICAgICAgICAgZXhwaXJlc19hdDogZXhwaXJlc0F0LAogICAgICAgICAgc3ViX21v
ZGU6ICQoJyNjLW1vZGUnKS52YWx1ZQogICAgICAgIH07CiAgICAgICAgYXdhaXQgbXV0YXRlKAog
ICAgICAgICAgJy91c2VycycsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICBwYXlsb2FkLAog
ICAgICAgICAgYOeUqOaItyAke3VzZXJuYW1lfSDlt7LliJvlu7pgLAogICAgICAgICAgewogICAg
ICAgICAgICBidG46ICQoJyNjLXN1Ym1pdCcpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+WI
m+W7uuS4reKApicsCiAgICAgICAgICAgIG92ZXJsYXlDb250YWluZXI6IGNyZWF0ZURpYWxvZywK
ICAgICAgICAgICAgbG9hZGluZ1RpdGxlOiBg5q2j5Zyo5Yib5bu6ICR7dXNlcm5hbWV94oCmYCwK
ICAgICAgICAgICAgbG9hZGluZ1N1YjogJ+ato+WcqOWGmeWFpeaVsOaNruW6k+W5tueUn+aIkOWP
jOWNj+iuruiKgueCueS4juiuoumYhScsCiAgICAgICAgICAgIHN1Y2Nlc3NUaXRsZTogJ+eUqOaI
t+W3suWIm+W7uicsCiAgICAgICAgICAgIG9uU3VjY2VzczogYXN5bmMgKCkgPT4gewogICAgICAg
ICAgICAgIGF3YWl0IHNtb290aENsb3NlRGlhbG9nKGNyZWF0ZURpYWxvZyk7CiAgICAgICAgICAg
IH0KICAgICAgICAgIH0KICAgICAgICApOwogICAgICB9KTsKCiAgICAgIC8qIERpYWxvZyBjbG9z
ZSBidXR0b25zICovCiAgICAgICQkKCdbZGF0YS1jbG9zZV0nKS5mb3JFYWNoKGJ0biA9PiB7CiAg
ICAgICAgYnRuLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICAgY29u
c3QgZGxnID0gJChgIyR7YnRuLmRhdGFzZXQuY2xvc2V9YCk7CiAgICAgICAgICBpZiAoZGxnICYm
IGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsKICAgICAgICB9KTsKICAgICAgfSk7CgogICAgICAvKiBT
ZXR0aW5ncyBGb3JtICovCiAgICAgIGZ1bmN0aW9uIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpIHsK
ICAgICAgICBjb25zdCBzdyA9ICQoJyNzZXQtYXV0by1kaXNhYmxlJyk7CiAgICAgICAgc3cuY2xh
c3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0ZS5hdXRvRGlzYWJsZSk7CiAgICAgICAgc3cuc2V0QXR0
cmlidXRlKCdhcmlhLWNoZWNrZWQnLCBTdHJpbmcoc3RhdGUuYXV0b0Rpc2FibGUpKTsKICAgICAg
fQogICAgICAkKCcjc2V0LWF1dG8tZGlzYWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gewogICAgICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gIXN0YXRlLmF1dG9EaXNhYmxlOwog
ICAgICAgIHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNBdXRvRGlzYWJs
ZVN3aXRjaCgpOwogICAgICB9KTsKICAgICAgJCgnI3NldC1xdW90YS10YicpLmFkZEV2ZW50TGlz
dGVuZXIoJ2lucHV0JywgKCkgPT4geyBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7CiAg
ICAgICQoJyNzZXQtcmVzZXQtZGF5JykuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7
IHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOyB9KTsKCiAgICAgICQoJyNzZXR0aW5ncy1mb3Jt
JykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2
ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHF1b3RhVGIgPSBOdW1iZXIoJCgnI3NldC1xdW90
YS10YicpLnZhbHVlKTsKICAgICAgICBjb25zdCByZXNldERheSA9IHBhcnNlSW50KCQoJyNzZXQt
cmVzZXQtZGF5JykudmFsdWUsIDEwKTsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShxdW90
YVRiKSB8fCBxdW90YVRiIDw9IDApIHsKICAgICAgICAgIHRvYXN0KCfmnI3liqHlmajmnIjmtYHp
h4/kuIrpmZDlv4XpobvlpKfkuo4gMCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KICAgICAgICBpZiAoIU51bWJlci5pc0ludGVnZXIocmVzZXREYXkpIHx8IHJlc2V0RGF5IDwg
MSB8fCByZXNldERheSA+IDMxKSB7CiAgICAgICAgICB0b2FzdCgn6LSm5Y2V6YeN572u5pel5b+F
6aG75Li6IDHigJMzMSDkuYvpl7TnmoTmlbTmlbAnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsK
ICAgICAgICB9CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy9z
ZXJ2ZXItcXVvdGEnLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsKICAgICAgICAgICAg
cXVvdGFfdGI6IHF1b3RhVGIsCiAgICAgICAgICAgIGJpbGxpbmdfcmVzZXRfZGF5OiByZXNldERh
eSwKICAgICAgICAgICAgYXV0b19kaXNhYmxlX292ZXJfcXVvdGE6IHN0YXRlLmF1dG9EaXNhYmxl
CiAgICAgICAgICB9LAogICAgICAgICAgJ+i0puWNleS4jumFjemineiuvue9ruW3suS/neWtmCcs
CiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI3NldHRpbmdzLXN1Ym1pdCcpLAogICAg
ICAgICAgICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4reKApicKICAgICAgICAgIH0KICAgICAgICAp
OwogICAgICAgIGlmIChyZXMpIHN0YXRlLnNldHRpbmdzRGlydHkgPSBmYWxzZTsKICAgICAgfSk7
CgogICAgICAvKiBTZXJ2ZXIgSGVhbHRoICg1cyBpbmRlcGVuZGVudCBwb2xsaW5nIHZpYSBHRVQg
YXBpL3N5c3RlbSkgKi8KICAgICAgZnVuY3Rpb24gZm9ybWF0VXB0aW1lKHNlYykgewogICAgICAg
IGlmIChzZWMgPT09IG51bGwgfHwgc2VjID09PSB1bmRlZmluZWQgfHwgIU51bWJlci5pc0Zpbml0
ZShOdW1iZXIoc2VjKSkgfHwgTnVtYmVyKHNlYykgPCAwKSByZXR1cm4gJ+KAlCc7CiAgICAgICAg
Y29uc3QgdG90YWwgPSBNYXRoLmZsb29yKE51bWJlcihzZWMpKTsKICAgICAgICBjb25zdCBkID0g
TWF0aC5mbG9vcih0b3RhbCAvIDg2NDAwKTsKICAgICAgICBjb25zdCBoID0gTWF0aC5mbG9vcigo
dG90YWwgJSA4NjQwMCkgLyAzNjAwKTsKICAgICAgICBjb25zdCBtID0gTWF0aC5mbG9vcigodG90
YWwgJSAzNjAwKSAvIDYwKTsKICAgICAgICBjb25zdCBzID0gdG90YWwgJSA2MDsKICAgICAgICBp
ZiAoZCA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7ZH3lpKkgJHtofeWwj+aXtiAke2195YiGYDsK
ICAgICAgICBpZiAoaCA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7aH3lsI/ml7YgJHttfeWIhmA7
CiAgICAgICAgaWYgKG0gPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2195YiGICR7c33np5JgOwog
ICAgICAgIHJldHVybiBg5bey6L+Q6KGMICR7c33np5JgOwogICAgICB9CgogICAgICBmdW5jdGlv
biBzZXRTeXNCYXIodmFsSWQsIGJhcklkLCBwY3QpIHsKICAgICAgICBjb25zdCB2YWxFbCA9ICQo
dmFsSWQpOwogICAgICAgIGNvbnN0IGJhckVsID0gJChiYXJJZCk7CiAgICAgICAgaWYgKHBjdCA9
PT0gbnVsbCB8fCBwY3QgPT09IHVuZGVmaW5lZCB8fCAhTnVtYmVyLmlzRmluaXRlKE51bWJlcihw
Y3QpKSkgewogICAgICAgICAgdmFsRWwudGV4dENvbnRlbnQgPSAn4oCUJzsKICAgICAgICAgIGJh
ckVsLnN0eWxlLndpZHRoID0gJzAlJzsKICAgICAgICAgIGJhckVsLmNsYXNzTmFtZSA9ICcnOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBuID0gTWF0aC5tYXgoMCwg
TWF0aC5taW4oMTAwLCBOdW1iZXIocGN0KSkpOwogICAgICAgIHZhbEVsLnRleHRDb250ZW50ID0g
YCR7bi50b0ZpeGVkKDEpfSVgOwogICAgICAgIGJhckVsLnN0eWxlLndpZHRoID0gYCR7bi50b0Zp
eGVkKDEpfSVgOwogICAgICAgIGJhckVsLmNsYXNzTmFtZSA9IG4gPj0gOTAgPyAnZGFuZ2VyJyA6
IG4gPj0gNzUgPyAnd2FybicgOiAnJzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyU3lz
dGVtKGRhdGEpIHsKICAgICAgICBjb25zdCBzYiA9IGRhdGEuc2luZ19ib3ggfHwge307CiAgICAg
ICAgY29uc3QgYmFkZ2UgPSAkKCcjc3lzLXN0YXR1cy1iYWRnZScpOwogICAgICAgIGNvbnN0IHN0
ID0gU3RyaW5nKHNiLmFjdGl2ZV9zdGF0ZSB8fCAndW5rbm93bicpOwogICAgICAgIGlmIChzdCA9
PT0gJ2FjdGl2ZScpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSBnb29kJzsK
ICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+i/kOihjOS4rSc7CiAgICAgICAgfSBlbHNl
IGlmIChzdCA9PT0gJ2RyeS1ydW4nKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFk
Z2UgYWNjZW50JzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+aymeebkumihOiniCc7
CiAgICAgICAgfSBlbHNlIGlmIChzdCA9PT0gJ2luYWN0aXZlJyB8fCBzdCA9PT0gJ2ZhaWxlZCcg
fHwgc3QgPT09ICdkZWFjdGl2YXRpbmcnKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAn
YmFkZ2UgZGFuZ2VyJzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+W3suWBnOatoic7
CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSc7CiAg
ICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9IHN0ID09PSAndW5rbm93bicgPyAn54q25oCB5pyq
55+lJyA6IHN0OwogICAgICAgIH0KICAgICAgICAkKCcjc3lzLXVwdGltZScpLnRleHRDb250ZW50
ID0gZm9ybWF0VXB0aW1lKHNiLnVwdGltZV9zZWNvbmRzKTsKICAgICAgICBzZXRTeXNCYXIoJyNz
eXMtY3B1LXZhbCcsICcjc3lzLWNwdS1iYXInLCBkYXRhLmNwdV9wZXJjZW50KTsKICAgICAgICBz
ZXRTeXNCYXIoJyNzeXMtbWVtLXZhbCcsICcjc3lzLW1lbS1iYXInLCBkYXRhLm1lbW9yeSA/IGRh
dGEubWVtb3J5LnBlcmNlbnQgOiBudWxsKTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtZGlzay12
YWwnLCAnI3N5cy1kaXNrLWJhcicsIGRhdGEuZGlzayA/IGRhdGEuZGlzay5wZXJjZW50IDogbnVs
bCk7CgogICAgICAgIGNvbnN0IHBhcnRzID0gW107CiAgICAgICAgaWYgKGRhdGEubWVtb3J5ICYm
IGRhdGEubWVtb3J5LnRvdGFsX2J5dGVzKSB7CiAgICAgICAgICBwYXJ0cy5wdXNoKGDlhoXlrZgg
JHtmb3JtYXRCeXRlcyhkYXRhLm1lbW9yeS51c2VkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRh
dGEubWVtb3J5LnRvdGFsX2J5dGVzKX1gKTsKICAgICAgICB9CiAgICAgICAgaWYgKGRhdGEuZGlz
ayAmJiBkYXRhLmRpc2sudG90YWxfYnl0ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1c2goYOejgeeb
mCAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlzay51c2VkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRh
dGEuZGlzay50b3RhbF9ieXRlcyl9YCk7CiAgICAgICAgfQogICAgICAgICQoJyNzeXMtZGV0YWls
JykudGV4dENvbnRlbnQgPSBwYXJ0cy5sZW5ndGgKICAgICAgICAgID8gYCR7cGFydHMuam9pbign
IMK3ICcpfSDCtyDmr48gNSDnp5LliLfmlrBgCiAgICAgICAgICA6IChzdCA9PT0gJ2RyeS1ydW4n
ID8gJ+aymeebkumihOiniOaooeW8j++8iOaXoOWuv+S4u+acuui1hOa6kOaVsOaNru+8iScgOiAn
5b2T5YmN546v5aKD5pqC5LiN5pSv5oyB5Li75py66LWE5rqQ6YeH6ZuGJyk7CiAgICAgIH0KCiAg
ICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWRTeXN0ZW0oKSB7CiAgICAgICAgaWYgKHN0YXRlLnN5c0xv
YWRpbmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5zeXNMb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0
cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9zeXN0ZW0nKTsKICAg
ICAgICAgIHJlbmRlclN5c3RlbShkYXRhKTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAg
ICAkKCcjc3lzLWRldGFpbCcpLnRleHRDb250ZW50ID0gJ+WBpeW6t+ebkeaOp+aaguaXtuS4jeWP
r+eUqO+8jOWwhuiHquWKqOmHjeivleKApic7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAg
IHN0YXRlLnN5c0xvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIC8qIERp
cmVjdCBSdWxlcyAoTGVmdC1SaWdodCBTcGxpdCBQYW5lICsgZVRMRCsxIE5vcm1hbGl6YXRpb24p
ICovCiAgICAgIGNvbnN0IE1VTFRJX1BBUlRfU1VGRklYRVMgPSBuZXcgU2V0KFsKICAgICAgICAn
ZWR1LmNuJywgJ2dvdi5jbicsICdjb20uY24nLCAnbmV0LmNuJywgJ29yZy5jbicsICdhYy5jbics
ICdtaWwuY24nLAogICAgICAgICdjby51aycsICdhYy51aycsICdvcmcudWsnLCAnZ292LnVrJywK
ICAgICAgICAnY28uanAnLCAnYWMuanAnLCAnbmUuanAnLCAnb3IuanAnLCAnZ28uanAnLAogICAg
ICAgICdjb20uaGsnLCAnZWR1LmhrJywgJ2dvdi5oaycsICdvcmcuaGsnLAogICAgICAgICdjb20u
dHcnLCAnZWR1LnR3JywgJ2dvdi50dycsICdvcmcudHcnLAogICAgICAgICdjb20uYXUnLCAnZWR1
LmF1JywgJ2dvdi5hdScsCiAgICAgICAgJ2NvbS5zZycsICdlZHUuc2cnLAogICAgICAgICdjby5r
cicsICdhYy5rcicKICAgICAgXSk7CgogICAgICBjb25zdCBEUl9HUk9VUF9NRVRBID0gewogICAg
ICAgIGNuX3BhcGVyczogeyB0aXRsZTogJ+S4reaWh+iuuuaWh+W6kycsIGRlc2M6ICfnn6XnvZEg
LyDkuIfmlrkgLyDnu7Tmma4gLyDotoXmmJ/nrYknIH0sCiAgICAgICAgZW5fcGFwZXJzOiB7IHRp
dGxlOiAn6Iux5paH6K665paH5bqTJywgZGVzYzogJ0lFRUUgLyBFbHNldmllciAvIFNwcmluZ2Vy
IC8gTmF0dXJlIOetiScgfSwKICAgICAgICBjYW1wdXNfY29tbW9uOiB7IHRpdGxlOiAn5pWZ6IKy
572RIGVkdS5jbicsIGRlc2M6ICflhajlm73pq5jmoKHlj4rnp5HnoJTpmaLmiYDln5/lkI0nIH0s
CiAgICAgICAgY3VzdG9tOiB7IHRpdGxlOiAn6Ieq5a6a5LmJ55u06L+e572R56uZJywgZGVzYzog
J+aJi+WKqOa3u+WKoOeahOWFtuS7luiuuuaWh+aIluagoeWbreermeeCuScgfQogICAgICB9OwoK
ICAgICAgZnVuY3Rpb24gbm9ybWFsaXplUm9vdERvbWFpbihyYXcpIHsKICAgICAgICBsZXQgcyA9
IFN0cmluZyhyYXcgfHwgJycpLnRyaW0oKTsKICAgICAgICBpZiAoIXMpIHJldHVybiAnJzsKICAg
ICAgICBzID0gcy5yZXBsYWNlKC9eLVxzKi8sICcnKS50cmltKCk7CiAgICAgICAgY29uc3QgcnVs
ZU1hdGNoID0gL15ET01BSU4oPzotU1VGRklYKT9ccyosXHMqKFteLFxzI10rKS9pLmV4ZWMocyk7
CiAgICAgICAgaWYgKHJ1bGVNYXRjaCkgcyA9IHJ1bGVNYXRjaFsxXS50cmltKCk7CiAgICAgICAg
cyA9IHMucmVwbGFjZSgvXlthLXpBLVpdW2EtekEtWjAtOSsuLV0qOlwvXC8vLCAnJyk7CiAgICAg
ICAgcyA9IHMuc3BsaXQoL1svPyNdLylbMF07CiAgICAgICAgaWYgKHMuaW5jbHVkZXMoJ0AnKSkg
cyA9IHMuc3BsaXQoJ0AnKS5wb3AoKTsKICAgICAgICBpZiAocy5zdGFydHNXaXRoKCdbJykpIHJl
dHVybiAnJzsKICAgICAgICBzID0gcy5zcGxpdCgnOicpWzBdLnRvTG93ZXJDYXNlKCkucmVwbGFj
ZSgvXlwuK3xcLiskL2csICcnKTsKICAgICAgICBpZiAoIXMgfHwgcy5sZW5ndGggPiAyNTMgfHwg
IXMuaW5jbHVkZXMoJy4nKSkgcmV0dXJuICcnOwogICAgICAgIGlmICgvXlxkKyg/OlwuXGQrKXsz
fSQvLnRlc3QocykpIHJldHVybiAnJzsKICAgICAgICBjb25zdCBsYWJlbHMgPSBzLnNwbGl0KCcu
Jyk7CiAgICAgICAgZm9yIChjb25zdCBsYmwgb2YgbGFiZWxzKSB7CiAgICAgICAgICBpZiAoIS9e
W2EtejAtOV0oPzpbYS16MC05LV17MCw2MX1bYS16MC05XSk/JC8udGVzdChsYmwpKSByZXR1cm4g
Jyc7CiAgICAgICAgfQogICAgICAgIGlmICghL1thLXpdLy50ZXN0KGxhYmVsc1tsYWJlbHMubGVu
Z3RoIC0gMV0pKSByZXR1cm4gJyc7CiAgICAgICAgaWYgKE1VTFRJX1BBUlRfU1VGRklYRVMuaGFz
KHMpKSByZXR1cm4gczsKICAgICAgICBpZiAobGFiZWxzLmxlbmd0aCA+PSAzICYmIE1VTFRJX1BB
UlRfU1VGRklYRVMuaGFzKGxhYmVscy5zbGljZSgtMikuam9pbignLicpKSkgewogICAgICAgICAg
cmV0dXJuIGxhYmVscy5zbGljZSgtMykuam9pbignLicpOwogICAgICAgIH0KICAgICAgICByZXR1
cm4gbGFiZWxzLnNsaWNlKC0yKS5qb2luKCcuJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdl
dEdyb3VwSWRzKCkgewogICAgICAgIGNvbnN0IGlkcyA9IEFycmF5LmlzQXJyYXkoc3RhdGUuZHJE
YXRhLmFsbF9ncm91cHMpICYmIHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzLmxlbmd0aAogICAgICAg
ICAgPyBzdGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgOiBbJ2NuX3BhcGVycycsICdl
bl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0b20nXTsKICAgICAgICByZXR1cm4gaWRz
OwogICAgICB9CgogICAgICBmdW5jdGlvbiBnZXRQcmVzZXRJbmZvKGdpZCkgewogICAgICAgIGNv
bnN0IHByZXNldHMgPSBzdGF0ZS5kckRhdGEucHJlc2V0cyB8fCB7fTsKICAgICAgICBsZXQgZW50
cnkgPSBudWxsOwogICAgICAgIGlmIChBcnJheS5pc0FycmF5KHByZXNldHMpKSB7CiAgICAgICAg
ICBlbnRyeSA9IHByZXNldHMuZmluZChwID0+IHAgJiYgcC5pZCA9PT0gZ2lkKSB8fCBudWxsOwog
ICAgICAgIH0gZWxzZSBpZiAocHJlc2V0cyAmJiB0eXBlb2YgcHJlc2V0cyA9PT0gJ29iamVjdCcp
IHsKICAgICAgICAgIGVudHJ5ID0gcHJlc2V0c1tnaWRdIHx8IG51bGw7CiAgICAgICAgfQogICAg
ICAgIGNvbnN0IGZhbGxiYWNrID0gRFJfR1JPVVBfTUVUQVtnaWRdIHx8IHsgdGl0bGU6IGdpZCwg
ZGVzYzogJycgfTsKICAgICAgICBsZXQgcmF3RG9tYWlucyA9IFtdOwogICAgICAgIGlmIChBcnJh
eS5pc0FycmF5KGVudHJ5KSkgcmF3RG9tYWlucyA9IGVudHJ5OwogICAgICAgIGVsc2UgaWYgKGVu
dHJ5ICYmIHR5cGVvZiBlbnRyeSA9PT0gJ29iamVjdCcpIHJhd0RvbWFpbnMgPSBlbnRyeS5kb21h
aW5zIHx8IGVudHJ5LnNpdGVzIHx8IFtdOwogICAgICAgIGNvbnN0IGRvbWFpbnMgPSByYXdEb21h
aW5zLm1hcChpdGVtID0+IHsKICAgICAgICAgIGlmICh0eXBlb2YgaXRlbSA9PT0gJ3N0cmluZycp
IHJldHVybiB7IGRvbWFpbjogaXRlbSwgbGFiZWw6IGl0ZW0gfTsKICAgICAgICAgIHJldHVybiB7
IGRvbWFpbjogU3RyaW5nKGl0ZW0uZG9tYWluIHx8ICcnKSwgbGFiZWw6IFN0cmluZyhpdGVtLmxh
YmVsIHx8IGl0ZW0ubmFtZSB8fCBpdGVtLmRvbWFpbiB8fCAnJykgfTsKICAgICAgICB9KS5maWx0
ZXIoaXRlbSA9PiBpdGVtLmRvbWFpbik7CiAgICAgICAgcmV0dXJuIHsKICAgICAgICAgIGlkOiBn
aWQsCiAgICAgICAgICB0aXRsZTogKGVudHJ5ICYmICFBcnJheS5pc0FycmF5KGVudHJ5KSAmJiAo
ZW50cnkudGl0bGUgfHwgZW50cnkubmFtZSkpIHx8IGZhbGxiYWNrLnRpdGxlLAogICAgICAgICAg
ZGVzYzogKGVudHJ5ICYmICFBcnJheS5pc0FycmF5KGVudHJ5KSAmJiBlbnRyeS5kZXNjKSB8fCBm
YWxsYmFjay5kZXNjLAogICAgICAgICAgZG9tYWlucwogICAgICAgIH07CiAgICAgIH0KCiAgICAg
IGFzeW5jIGZ1bmN0aW9uIGxvYWREaXJlY3RSdWxlcygpIHsKICAgICAgICBpZiAoc3RhdGUuZHJM
b2FkaW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUuZHJMb2FkaW5nID0gdHJ1ZTsKICAgICAgICB0
cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMn
KTsKICAgICAgICAgIHN0YXRlLmRyRGF0YSA9IHsKICAgICAgICAgICAgcHJlc2V0czogZGF0YS5w
cmVzZXRzIHx8IHt9LAogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuaXNBcnJheShk
YXRhLmVuYWJsZWRfZ3JvdXBzKSA/IGRhdGEuZW5hYmxlZF9ncm91cHMgOiBbJ2N1c3RvbSddLAog
ICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJsZWRf
ZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMgOiBbXSwKICAgICAgICAgICAgY3VzdG9t
X2VudHJpZXM6IEFycmF5LmlzQXJyYXkoZGF0YS5jdXN0b21fZW50cmllcykgPyBkYXRhLmN1c3Rv
bV9lbnRyaWVzIDogW10sCiAgICAgICAgICAgIGFsbF9ncm91cHM6IEFycmF5LmlzQXJyYXkoZGF0
YS5hbGxfZ3JvdXBzKSAmJiBkYXRhLmFsbF9ncm91cHMubGVuZ3RoCiAgICAgICAgICAgICAgPyBk
YXRhLmFsbF9ncm91cHMKICAgICAgICAgICAgICA6IFsnY25fcGFwZXJzJywgJ2VuX3BhcGVycycs
ICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddCiAgICAgICAgICB9OwogICAgICAgICAgc3RhdGUu
ZHJMb2FkZWQgPSB0cnVlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9
IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHJ1bGVzTmF2LmlubmVySFRNTCA9IGA8ZGl2IGNsYXNz
PSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJweDtjb2xvcjp2YXIoLS1kYW5nZXIpIj7liqDovb3l
pLHotKXvvJoke2VzY2FwZUh0bWwoZXJyLm1lc3NhZ2UpfTwvZGl2PmA7CiAgICAgICAgfSBmaW5h
bGx5IHsKICAgICAgICAgIHN0YXRlLmRyTG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAg
fQoKICAgICAgYXN5bmMgZnVuY3Rpb24gc2F2ZURpcmVjdFJ1bGVzKG5leHRQYXlsb2FkLCBzdWNj
ZXNzTXNnKSB7CiAgICAgICAgaWYgKHN0YXRlLmRyU2F2aW5nKSByZXR1cm4gZmFsc2U7CiAgICAg
ICAgc3RhdGUuZHJTYXZpbmcgPSB0cnVlOwogICAgICAgIGNvbnN0IGFkZEJ0biA9ICQoJyNkci1h
ZGQtYnRuJyk7CiAgICAgICAgaWYgKGFkZEJ0bikgYWRkQnRuLmRpc2FibGVkID0gdHJ1ZTsKICAg
ICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3Qt
cnVsZXMnLCB7CiAgICAgICAgICAgIG1ldGhvZDogJ1BVVCcsCiAgICAgICAgICAgIGJvZHk6IEpT
T04uc3RyaW5naWZ5KHsKICAgICAgICAgICAgICBlbmFibGVkX2dyb3VwczogbmV4dFBheWxvYWQu
ZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogbmV4dFBheWxv
YWQuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dFBh
eWxvYWQuY3VzdG9tX2VudHJpZXMKICAgICAgICAgICAgfSkKICAgICAgICAgIH0pOwogICAgICAg
ICAgc3RhdGUuZHJEYXRhID0gewogICAgICAgICAgICBwcmVzZXRzOiBkYXRhLnByZXNldHMgfHwg
c3RhdGUuZHJEYXRhLnByZXNldHMsCiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5p
c0FycmF5KGRhdGEuZW5hYmxlZF9ncm91cHMpID8gZGF0YS5lbmFibGVkX2dyb3VwcyA6IG5leHRQ
YXlsb2FkLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJh
eS5pc0FycmF5KGRhdGEuZGlzYWJsZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMg
OiBuZXh0UGF5bG9hZC5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmll
czogQXJyYXkuaXNBcnJheShkYXRhLmN1c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3VzdG9tX2VudHJp
ZXMgOiBuZXh0UGF5bG9hZC5jdXN0b21fZW50cmllcywKICAgICAgICAgICAgYWxsX2dyb3Vwczog
QXJyYXkuaXNBcnJheShkYXRhLmFsbF9ncm91cHMpICYmIGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGgg
PyBkYXRhLmFsbF9ncm91cHMgOiBzdGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgfTsK
ICAgICAgICAgIHN0YXRlLmRyTG9hZGVkID0gdHJ1ZTsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1
bGVzKCk7CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAg
ICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0
KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJldHVybiBmYWxzZTsKICAgICAgICB9IGZp
bmFsbHkgewogICAgICAgICAgc3RhdGUuZHJTYXZpbmcgPSBmYWxzZTsKICAgICAgICAgIGNvbnN0
IGJ0bkFmdGVyID0gJCgnI2RyLWFkZC1idG4nKTsKICAgICAgICAgIGlmIChidG5BZnRlcikgYnRu
QWZ0ZXIuZGlzYWJsZWQgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IHJlbmRlckRpcmVjdFJ1bGVzKCkgewogICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJ
ZHMoKTsKICAgICAgICBjb25zdCBlbmFibGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5h
YmxlZF9ncm91cHMgfHwgW10pOwogICAgICAgIGNvbnN0IGRpc2FibGVkU2V0ID0gbmV3IFNldChz
dGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgY29uc3QgY3VzdG9t
RW50cmllcyA9IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXTsKICAgICAgICBjb25z
dCBhY3RpdmVDYXQgPSBzdGF0ZS5kckFjdGl2ZUNhdDsKCiAgICAgICAgY29uc3QgY29uZmlndXJl
ZFVzZXJzID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gQXJyYXkuaXNBcnJheSh1LmRpcmVjdF9y
dWxlX2dyb3VwcykgJiYgdS5kaXJlY3RfcnVsZV9ncm91cHMubGVuZ3RoID4gMCkubGVuZ3RoOwoK
ICAgICAgICBydWxlc05hdi5pbm5lckhUTUwgPSBncm91cElkcy5tYXAoZ2lkID0+IHsKICAgICAg
ICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBjb25zdCBpc0dy
b3VwT24gPSBlbmFibGVkU2V0LmhhcyhnaWQpOwogICAgICAgICAgY29uc3QgY3VzdG9tSW5Hcm91
cCA9IGN1c3RvbUVudHJpZXMuZmlsdGVyKGUgPT4gZS5ncm91cCA9PT0gZ2lkKTsKICAgICAgICAg
IGNvbnN0IHRvdGFsQ291bnQgPSBpbmZvLmRvbWFpbnMubGVuZ3RoICsgY3VzdG9tSW5Hcm91cC5s
ZW5ndGg7CiAgICAgICAgICBjb25zdCBvbkNvdW50ID0gaW5mby5kb21haW5zLmZpbHRlcihkID0+
ICFkaXNhYmxlZFNldC5oYXMoZC5kb21haW4pKS5sZW5ndGgKICAgICAgICAgICAgKyBjdXN0b21J
bkdyb3VwLmZpbHRlcihlID0+IGUuZW5hYmxlZCAhPT0gZmFsc2UpLmxlbmd0aDsKICAgICAgICAg
IHJldHVybiBgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0gZ2lkID8gJyBhY3Rp
dmUnIDogJyd9IiBkYXRhLWRyLWNhdD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4KICAgICAgICAgICAg
PGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUt
Y2F0LXRpdGxlIj4ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9PC9kaXY+CiAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0icnVsZS1jYXQtc3ViIj4ke2lzR3JvdXBPbiA/IGDlt7LlkK/nlKggJHtvbkNv
dW50fS8ke3RvdGFsQ291bnR9IOS4que9keermWAgOiAn5pW057uE5bey5YWz6ZetJ308L2Rpdj4K
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InN3aXRjaCR7aXNH
cm91cE9uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNo
ZWNrZWQ9IiR7aXNHcm91cE9ufSIgZGF0YS1kci10b2dnbGUtZ3JvdXA9IiR7ZXNjYXBlSHRtbChn
aWQpfSIgYXJpYS1sYWJlbD0i5YiH5o2iICR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX0g5YWo5bGA
5byA5YWzIj48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9pbignJykg
KyBgCiAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kaXZpZGVyIj48L2Rpdj4KICAgICAgICAg
IDxkaXYgY2xhc3M9InJ1bGUtY2F0JHthY3RpdmVDYXQgPT09ICd1c2VycycgPyAnIGFjdGl2ZScg
OiAnJ30iIGRhdGEtZHItY2F0PSJ1c2VycyI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13
aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+55Sf5pWI
55So5oi3PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQtc3ViIj7lt7Lp
hY3nva4gJHtjb25maWd1cmVkVXNlcnN9LyR7c3RhdGUudXNlcnMubGVuZ3RofSDkuro8L2Rpdj4K
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSR7Y29uZmln
dXJlZFVzZXJzID8gJyBnb29kJyA6ICcnfSI+JHtjb25maWd1cmVkVXNlcnN95Lq6PC9zcGFuPgog
ICAgICAgICAgPC9kaXY+YDsKCiAgICAgICAgaWYgKGFjdGl2ZUNhdCA9PT0gJ3VzZXJzJykgewog
ICAgICAgICAgY29uc3QgdXNlclJvd3MgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiB7CiAgICAgICAg
ICAgIGNvbnN0IHVHcm91cHMgPSBBcnJheS5pc0FycmF5KHUuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/
IHUuZGlyZWN0X3J1bGVfZ3JvdXBzIDogW107CiAgICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNj
YXBlSHRtbCh1LnVzZXJuYW1lKTsKICAgICAgICAgICAgY29uc3QgYWxsT24gPSBncm91cElkcy5l
dmVyeShnaWQgPT4gdUdyb3Vwcy5pbmNsdWRlcyhnaWQpKTsKICAgICAgICAgICAgY29uc3QgcGls
bHMgPSBncm91cElkcy5tYXAoZ2lkID0+IHsKICAgICAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0
UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgICAgIGNvbnN0IGNoZWNrZWQgPSB1R3JvdXBzLmlu
Y2x1ZGVzKGdpZCk7CiAgICAgICAgICAgICAgY29uc3QgZ09mZiA9ICFlbmFibGVkU2V0Lmhhcyhn
aWQpOwogICAgICAgICAgICAgIHJldHVybiBgPGJ1dHRvbiBjbGFzcz0iZ3JwLXBpbGwke2NoZWNr
ZWQgPyAnIG9uJyA6ICcnfSR7Z09mZiA/ICcgZ2xvYmFsLW9mZicgOiAnJ30iIHR5cGU9ImJ1dHRv
biIKICAgICAgICAgICAgICAgIHRpdGxlPSIke2dPZmYgPyAn6K+l5YiG57uE5Zyo5bem5L6n5YWo
5bGA5bey5YWz6Zet77yI5Y+W5Lqk6ZuG5pqC5LiN55Sf5pWI77yJJyA6ICfngrnlh7vliIfmjaLo
r6XnlKjmiLfmmK/lkKblkK/nlKjmraTliIbnu4QnfSIKICAgICAgICAgICAgICAgIGRhdGEtZHIt
dXNlci1waWxsPSIke3VuYW1lfSIgZGF0YS1kci1naWQ9IiR7ZXNjYXBlSHRtbChnaWQpfSI+JHtj
aGVja2VkID8gJ+KckyAnIDogJyd9JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfSR7Z09mZiA/ICfv
vIjlhajlsYDlhbPvvIknIDogJyd9PC9idXR0b24+YDsKICAgICAgICAgICAgfSkuam9pbignJyk7
CiAgICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtIiBzdHlsZT0iZmxleC1k
aXJlY3Rpb246Y29sdW1uO2FsaWduLWl0ZW1zOnN0cmV0Y2g7Z2FwOjZweCI+CiAgICAgICAgICAg
ICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtqdXN0aWZ5LWNv
bnRlbnQ6c3BhY2UtYmV0d2VlbjtnYXA6MTBweCI+CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxl
PSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDoxMHB4O21pbi13aWR0aDowIj4K
ICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyJHt1LmlzX2FkbWluID8gJyBhZG0n
IDogJyd9IiBzdHlsZT0id2lkdGg6MzBweDtoZWlnaHQ6MzBweDtmb250LXNpemU6MTJweDtib3Jk
ZXItcmFkaXVzOjhweCI+JHtlc2NhcGVIdG1sKCh1LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwg
MSkudG9VcHBlckNhc2UoKSl9PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1p
bi13aWR0aDowIj4KICAgICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLW5hbWUiPiR7
dW5hbWV9JHt1Lm5vdGUgPyBgIDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtd2VpZ2h0
OjQwMCI+wrcgJHtlc2NhcGVIdG1sKHUubm90ZSl9PC9zcGFuPmAgOiAnJ308L2Rpdj4KICAgICAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4k
e3Uuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ+W4uOinhOWIhua1gScgOiAn5qCh5Zut5YWN5rWB
J30gwrcg5bey6YCJICR7dUdyb3Vwcy5sZW5ndGh9LyR7Z3JvdXBJZHMubGVuZ3RofSDnu4Q8L2Rp
dj4KICAgICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLXVz
ZXItYWxsPSIke3VuYW1lfSI+JHthbGxPbiA/ICfmuIXnqbonIDogJ+WFqOmAiSd9PC9idXR0b24+
CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iZ3JwLXBpbGxz
Ij4ke3BpbGxzfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj5gOwogICAgICAgICAgfSkuam9pbign
Jyk7CgogICAgICAgICAgcnVsZXNEZXRhaWwuaW5uZXJIVE1MID0gYAogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJydWxlcy1kZXRhaWwtaGVhZCI+CiAgICAgICAgICAgICAgPGRpdj4KICAgICAgICAg
ICAgICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxNnB4Ij7nlJ/mlYjnlKjmiLfkuI7liIbn
u4TphY3nva48L3N0cm9uZz4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7mjInn
lKjmiLfli77pgInopoHlkK/nlKjnmoTnm7Tov57liIbnu4TvvJvkuI7lt6bkvqfliIbnu4TnmoTl
hajlsYDlvIDlhbPlj5bkuqTpm4bnlJ/mlYg8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAg
ICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2FwOjhweCI+CiAgICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1idWxrLXVz
ZXJzPSJhbGwiPuWFqOWRmOWFqOmAiTwvYnV0dG9uPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItYnVsay11c2Vycz0ibm9uZSI+5YWo
5ZGY5riF56m6PC9idXR0b24+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjEwcHgiPiR7dXNlclJv
d3MgfHwgJzxkaXYgY2xhc3M9InYtc3ViIj7mmoLml6DnlKjmiLc8L2Rpdj4nfTwvZGl2PmA7CiAg
ICAgICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0
SW5mbyhhY3RpdmVDYXQpOwogICAgICAgIGNvbnN0IGlzR3JvdXBPbiA9IGVuYWJsZWRTZXQuaGFz
KGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgY3VzdG9tSW5Hcm91cCA9IGN1c3RvbUVudHJpZXMK
ICAgICAgICAgIC5tYXAoKGVudHJ5LCBpZHgpID0+ICh7IGVudHJ5LCBpZHggfSkpCiAgICAgICAg
ICAuZmlsdGVyKGl0ZW0gPT4gaXRlbS5lbnRyeS5ncm91cCA9PT0gYWN0aXZlQ2F0KTsKCiAgICAg
ICAgY29uc3QgY3VzdG9tQ2FyZHMgPSBjdXN0b21Jbkdyb3VwLm1hcCgoeyBlbnRyeSwgaWR4IH0p
ID0+IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSBlbnRyeS5lbmFibGVkICE9PSBmYWxzZTsKICAg
ICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8ICFpc09u
ID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHtlc2NhcGVIdG1sKGVudHJ5Lmxh
YmVsIHx8IGVudHJ5LmRvbWFpbil9IDxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiIHN0eWxlPSJm
b250LXNpemU6MTBweDtwYWRkaW5nOjFweCA2cHg7bWFyZ2luLWxlZnQ6NHB4Ij7mlrDlop48L3Nw
YW4+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iPkRPTUFJTi1T
VUZGSVgsJHtlc2NhcGVIdG1sKGVudHJ5LmRvbWFpbil9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVy
O2dhcDo2cHg7ZmxleDowIDAgYXV0byI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dp
dGNoJHtpc09uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlh
LWNoZWNrZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9nZ2xlLWN1c3RvbT0iJHtpZHh9IiBhcmlhLWxh
YmVsPSLlvIDlhbMgJHtlc2NhcGVIdG1sKGVudHJ5LmRvbWFpbil9Ij48L2J1dHRvbj4KICAgICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHItZGVsLWN1c3RvbT0iJHtpZHh9Ij7liKA8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBwcmVz
ZXRDYXJkcyA9IGluZm8uZG9tYWlucy5tYXAoaXRlbSA9PiB7CiAgICAgICAgICBjb25zdCBpc09u
ID0gIWRpc2FibGVkU2V0LmhhcyhpdGVtLmRvbWFpbik7CiAgICAgICAgICByZXR1cm4gYDxkaXYg
Y2xhc3M9InNpdGUtaXRlbSR7IWlzR3JvdXBPbiB8fCAhaXNPbiA/ICcgb2ZmJyA6ICcnfSI+CiAg
ICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJzaXRlLW5hbWUiPiR7ZXNjYXBlSHRtbChpdGVtLmxhYmVsIHx8IGl0ZW0uZG9tYWluKX08
L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiI+RE9NQUlOLVNVRkZJ
WCwke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoJHtpc09uID8gJyBvbicgOiAnJ30iIHR5cGU9
ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9n
Z2xlLXByZXNldD0iJHtlc2NhcGVIdG1sKGl0ZW0uZG9tYWluKX0iIGFyaWEtbGFiZWw9IuW8gOWF
syAke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfSI+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5g
OwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBydWxlc0RldGFpbC5pbm5lckhUTUwgPSBg
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kZXRhaWwtaGVhZCI+CiAgICAgICAgICAgIDxk
aXY+CiAgICAgICAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE2cHgiPiR7ZXNjYXBl
SHRtbChpbmZvLnRpdGxlKX08L3N0cm9uZz4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1
YiI+JHtlc2NhcGVIdG1sKGluZm8uZGVzYyl9IMK3IOWPr+WNleeLrOW8gOWFs+S7u+aEj+e9keer
me+8jOaIluebtOaOpeWQkeacrOe7hOaWsOWinue9keermTwvZGl2PgogICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlJHtpc0dyb3VwT24gPyAnIGdvb2QnIDog
Jyd9Ij4ke2lzR3JvdXBPbiA/ICfmnKznu4TnlJ/mlYjkuK0nIDogJ+acrOe7hOW3suWFs+mXrSd9
PC9zcGFuPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJhZGQtYmFyIj4K
ICAgICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImRyLW5ldy1kb21haW4iIHBsYWNl
aG9sZGVyPSLnspjotLTnvZHlnYDmiJbln5/lkI3mt7vliqDliLDjgIwke2VzY2FwZUh0bWwoaW5m
by50aXRsZSl944CN77yM5aaCIGh0dHBzOi8vbGliLm5ldS5lZHUuY24vcGF0aCIgYXV0b2NvbXBs
ZXRlPSJvZmYiPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZHItbmV3LWxh
YmVsIiBtYXhsZW5ndGg9IjY0IiBwbGFjZWhvbGRlcj0i5aSH5rOo5ZCN77yI5Y+v6YCJ77yJIiBh
dXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5
IiB0eXBlPSJidXR0b24iIGlkPSJkci1hZGQtYnRuIj7vvIsg5re75Yqg5Yiw5q2k5YiG57uEPC9i
dXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImFkZC1wcmV2aWV3
IiBpZD0iZHItYWRkLXByZXZpZXciPuiHquWKqOaPkOWPluagueWfn+WQje+8iOWmgiBsaWIubmV1
LmVkdS5jbiDihpIgbmV1LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHkuI3lj5jvvIk8L2Rpdj4KICAg
ICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbGlzdCI+JHtjdXN0b21DYXJkc30ke3ByZXNldENhcmRz
IHx8ICghY3VzdG9tQ2FyZHMgPyAnPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJncmlkLWNvbHVt
bjoxIC8gLTEiPuaaguaXoOe9keerme+8jOWcqOS4iuaWuei+k+WFpee9keWdgOaIluWfn+WQjeWN
s+WPr+a3u+WKoDwvZGl2PicgOiAnJyl9PC9kaXY+YDsKICAgICAgfQoKICAgICAgYXN5bmMgZnVu
Y3Rpb24gYWRkRGlyZWN0UnVsZUZyb21CYXIoKSB7CiAgICAgICAgY29uc3QgZG9tYWluSW5wdXQg
PSAkKCcjZHItbmV3LWRvbWFpbicpOwogICAgICAgIGNvbnN0IGxhYmVsSW5wdXQgPSAkKCcjZHIt
bmV3LWxhYmVsJyk7CiAgICAgICAgaWYgKCFkb21haW5JbnB1dCkgcmV0dXJuOwogICAgICAgIGNv
bnN0IGRvbWFpbiA9IG5vcm1hbGl6ZVJvb3REb21haW4oZG9tYWluSW5wdXQudmFsdWUpOwogICAg
ICAgIGlmICghZG9tYWluKSB7CiAgICAgICAgICB0b2FzdCgn6K+36L6T5YWl5pyJ5pWI55qE5Z+f
5ZCN5oiW572R5Z2AJywgdHJ1ZSk7CiAgICAgICAgICBkb21haW5JbnB1dC5mb2N1cygpOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBnaWQgPSBzdGF0ZS5kckFjdGl2
ZUNhdDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgIGlm
IChpbmZvLmRvbWFpbnMuc29tZShkID0+IGQuZG9tYWluID09PSBkb21haW4pKSB7CiAgICAgICAg
ICB0b2FzdChgJHtkb21haW59IOW3suWcqOacrOe7hOWGhee9ruWQjeWNleS4rWAsIHRydWUpOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoKHN0YXRlLmRyRGF0YS5jdXN0
b21fZW50cmllcyB8fCBbXSkuc29tZShlID0+IGUuZ3JvdXAgPT09IGdpZCAmJiBlLmRvbWFpbiA9
PT0gZG9tYWluKSkgewogICAgICAgICAgdG9hc3QoYCR7ZG9tYWlufSDlt7LlrZjlnKjkuo7mnKzn
u4RgLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgbGFi
ZWwgPSAobGFiZWxJbnB1dCA/IGxhYmVsSW5wdXQudmFsdWUudHJpbSgpIDogJycpIHx8IGRvbWFp
bjsKICAgICAgICBjb25zdCBuZXh0RW50cmllcyA9IFt7IGdyb3VwOiBnaWQsIGRvbWFpbiwgbGFi
ZWwsIGVuYWJsZWQ6IHRydWUgfSwgLi4uKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBb
XSldOwogICAgICAgIGNvbnN0IG9rID0gYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAg
IGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICBk
aXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAg
IGN1c3RvbV9lbnRyaWVzOiBuZXh0RW50cmllcwogICAgICAgIH0sIGDlt7Lmt7vliqAgRE9NQUlO
LVNVRkZJWCwke2RvbWFpbn1gKTsKICAgICAgICBpZiAob2sgJiYgJCgnI2RyLW5ldy1kb21haW4n
KSkgewogICAgICAgICAgJCgnI2RyLW5ldy1kb21haW4nKS52YWx1ZSA9ICcnOwogICAgICAgICAg
aWYgKCQoJyNkci1uZXctbGFiZWwnKSkgJCgnI2RyLW5ldy1sYWJlbCcpLnZhbHVlID0gJyc7CiAg
ICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBwYXRjaFVzZXJEaXJlY3RHcm91
cHModXNlcm5hbWUsIGdyb3VwcywgbXNnKSB7CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0
YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9L2Rp
cmVjdC1ydWxlc2AsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgeyBncm91cHMgfSwKICAg
ICAgICAgIG1zZwogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgcmVuZGVyRGlyZWN0UnVsZXMo
KTsKICAgICAgfQoKICAgICAgcnVsZXNOYXYuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3lu
YyBlID0+IHsKICAgICAgICBjb25zdCBzdyA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLXRv
Z2dsZS1ncm91cF0nKTsKICAgICAgICBpZiAoc3cpIHsKICAgICAgICAgIGUuc3RvcFByb3BhZ2F0
aW9uKCk7CiAgICAgICAgICBjb25zdCBnaWQgPSBzdy5kYXRhc2V0LmRyVG9nZ2xlR3JvdXA7CiAg
ICAgICAgICBjb25zdCBzZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8
fCBbXSk7CiAgICAgICAgICBjb25zdCB0dXJuaW5nT24gPSAhc2V0LmhhcyhnaWQpOwogICAgICAg
ICAgaWYgKHR1cm5pbmdPbikgc2V0LmFkZChnaWQpOyBlbHNlIHNldC5kZWxldGUoZ2lkKTsKICAg
ICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBhd2FpdCBz
YXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuZnJvbShz
ZXQpLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRf
ZG9tYWlucywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21f
ZW50cmllcwogICAgICAgICAgfSwgYOW3siR7dHVybmluZ09uID8gJ+W8gOWQrycgOiAn5YWz6Zet
J33jgIwke2luZm8udGl0bGV944CNYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAg
ICAgIGNvbnN0IGNhdCA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLWNhdF0nKTsKICAgICAg
ICBpZiAoY2F0KSB7CiAgICAgICAgICBzdGF0ZS5kckFjdGl2ZUNhdCA9IGNhdC5kYXRhc2V0LmRy
Q2F0OwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0pOwoK
ICAgICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCBlID0+IHsKICAgICAg
ICBpZiAoZS50YXJnZXQuaWQgIT09ICdkci1uZXctZG9tYWluJykgcmV0dXJuOwogICAgICAgIGNv
bnN0IHByZXZpZXcgPSAkKCcjZHItYWRkLXByZXZpZXcnKTsKICAgICAgICBpZiAoIXByZXZpZXcp
IHJldHVybjsKICAgICAgICBjb25zdCByYXcgPSBlLnRhcmdldC52YWx1ZS50cmltKCk7CiAgICAg
ICAgaWYgKCFyYXcpIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3
JzsKICAgICAgICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSAn6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN
77yI5aaCIGxpYi5uZXUuZWR1LmNuIOKGkiBuZXUuZWR1LmNu77yMZWR1LmNuIOS/neaMgeS4jeWP
mO+8iSc7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRvbSA9IG5v
cm1hbGl6ZVJvb3REb21haW4ocmF3KTsKICAgICAgICBpZiAoZG9tKSB7CiAgICAgICAgICBwcmV2
aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyBvayc7CiAgICAgICAgICBwcmV2aWV3LnRleHRD
b250ZW50ID0gYOWwhua3u+WKoO+8mkRPTUFJTi1TVUZGSVgsJHtkb219YDsKICAgICAgICB9IGVs
c2UgewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcgZXJyJzsKICAg
ICAgICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSAn6K+36L6T5YWl5pyJ5pWI5Z+f5ZCN5oiW572R
5Z2A77yI5LiN5pSv5oyB57qvIElQIOaIlumdnuazleWtl+espu+8iSc7CiAgICAgICAgfQogICAg
ICB9KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+
IHsKICAgICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicgJiYgKGUudGFyZ2V0LmlkID09PSAnZHIt
bmV3LWRvbWFpbicgfHwgZS50YXJnZXQuaWQgPT09ICdkci1uZXctbGFiZWwnKSkgewogICAgICAg
ICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgYWRkRGlyZWN0UnVsZUZyb21CYXIoKTsK
ICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBhc3luYyBlID0+IHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0
KCdidXR0b24nKTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGlmIChidG4uaWQg
PT09ICdkci1hZGQtYnRuJykgewogICAgICAgICAgYXdhaXQgYWRkRGlyZWN0UnVsZUZyb21CYXIo
KTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRy
VG9nZ2xlUHJlc2V0KSB7CiAgICAgICAgICBjb25zdCBkb20gPSBidG4uZGF0YXNldC5kclRvZ2ds
ZVByZXNldDsKICAgICAgICAgIGNvbnN0IHNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRpc2Fi
bGVkX2RvbWFpbnMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmluZ09uID0gc2V0Lmhhcyhk
b20pOwogICAgICAgICAgaWYgKHR1cm5pbmdPbikgc2V0LmRlbGV0ZShkb20pOyBlbHNlIHNldC5h
ZGQoZG9tKTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVu
YWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRp
c2FibGVkX2RvbWFpbnM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAgICAgY3VzdG9tX2VudHJp
ZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcwogICAgICAgICAgfSwgYCR7ZG9tfSDlt7Ik
e3R1cm5pbmdPbiA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCk7CiAgICAgICAgICByZXR1cm47CiAg
ICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclRvZ2dsZUN1c3RvbSAhPT0gdW5kZWZp
bmVkKSB7CiAgICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJUb2dnbGVD
dXN0b20pOwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJp
ZXMgfHwgW10pLm1hcCgoaXRlbSwgaSkgPT4gKAogICAgICAgICAgICBpID09PSBpZHggPyB7IC4u
Lml0ZW0sIGVuYWJsZWQ6IGl0ZW0uZW5hYmxlZCA9PT0gZmFsc2UgfSA6IGl0ZW0KICAgICAgICAg
ICkpOwogICAgICAgICAgY29uc3QgdGFyZ2V0ID0gbmV4dFtpZHhdOwogICAgICAgICAgYXdhaXQg
c2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0
YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJE
YXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAg
ICAgICAgICB9LCB0YXJnZXQgPyBgJHt0YXJnZXQuZG9tYWlufSDlt7Ike3RhcmdldC5lbmFibGVk
ID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gIDogJ+W3suabtOaWsCcpOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJEZWxDdXN0b20gIT09IHVuZGVm
aW5lZCkgewogICAgICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyRGVsQ3Vz
dG9tKTsKICAgICAgICAgIGNvbnN0IHJlbW92ZWQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRy
aWVzIHx8IFtdKVtpZHhdOwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3Vz
dG9tX2VudHJpZXMgfHwgW10pLmZpbHRlcigoXywgaSkgPT4gaSAhPT0gaWR4KTsKICAgICAgICAg
IGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0
ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0
YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczog
bmV4dAogICAgICAgICAgfSwgcmVtb3ZlZCA/IGDlt7LliKDpmaQgJHtyZW1vdmVkLmRvbWFpbn1g
IDogJ+W3suWIoOmZpCcpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAo
YnRuLmRhdGFzZXQuZHJVc2VyUGlsbCkgewogICAgICAgICAgY29uc3QgdW5hbWUgPSBidG4uZGF0
YXNldC5kclVzZXJQaWxsOwogICAgICAgICAgY29uc3QgZ2lkID0gYnRuLmRhdGFzZXQuZHJHaWQ7
CiAgICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUg
PT09IHVuYW1lKTsKICAgICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgICAgY29uc3Qg
c2V0ID0gbmV3IFNldChBcnJheS5pc0FycmF5KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVz
ZXIuZGlyZWN0X3J1bGVfZ3JvdXBzIDogW10pOwogICAgICAgICAgaWYgKHNldC5oYXMoZ2lkKSkg
c2V0LmRlbGV0ZShnaWQpOyBlbHNlIHNldC5hZGQoZ2lkKTsKICAgICAgICAgIGF3YWl0IHBhdGNo
VXNlckRpcmVjdEdyb3Vwcyh1bmFtZSwgQXJyYXkuZnJvbShzZXQpLCBg5bey5pu05pawICR7dW5h
bWV9IOeahOebtOi/nuWIhue7hGApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBpZiAoYnRuLmRhdGFzZXQuZHJVc2VyQWxsKSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0
bi5kYXRhc2V0LmRyVXNlckFsbDsKICAgICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5m
aW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdW5hbWUpOwogICAgICAgICAgaWYgKCF1c2VyKSByZXR1
cm47CiAgICAgICAgICBjb25zdCBhbGxJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgICAgY29u
c3QgY3VyID0gQXJyYXkuaXNBcnJheSh1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1c2VyLmRp
cmVjdF9ydWxlX2dyb3VwcyA6IFtdOwogICAgICAgICAgY29uc3QgbmV4dCA9IGFsbElkcy5ldmVy
eShpZCA9PiBjdXIuaW5jbHVkZXMoaWQpKSA/IFtdIDogWy4uLmFsbElkc107CiAgICAgICAgICBh
d2FpdCBwYXRjaFVzZXJEaXJlY3RHcm91cHModW5hbWUsIG5leHQsIGDlt7Ike25leHQubGVuZ3Ro
ID8gJ+WFqOmAiScgOiAn5riF56m6J30gJHt1bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kckJ1bGtVc2Vy
cykgewogICAgICAgICAgY29uc3Qgc2VsZWN0QWxsID0gYnRuLmRhdGFzZXQuZHJCdWxrVXNlcnMg
PT09ICdhbGwnOwogICAgICAgICAgY29uc3QgdGFyZ2V0R3JvdXBzID0gc2VsZWN0QWxsID8gWy4u
LmdldEdyb3VwSWRzKCldIDogW107CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuOwog
ICAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBm
b3IgKGNvbnN0IHUgb2Ygc3RhdGUudXNlcnMpIHsKICAgICAgICAgICAgICBhd2FpdCByZXF1ZXN0
KGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodS51c2VybmFtZSl9L2RpcmVjdC1ydWxlc2As
IHsKICAgICAgICAgICAgICAgIG1ldGhvZDogJ1BBVENIJywKICAgICAgICAgICAgICAgIGJvZHk6
IEpTT04uc3RyaW5naWZ5KHsgZ3JvdXBzOiB0YXJnZXRHcm91cHMgfSkKICAgICAgICAgICAgICB9
KTsKICAgICAgICAgICAgfQogICAgICAgICAgICB0b2FzdChzZWxlY3RBbGwgPyAn5bey5Li65YWo
6YOo55So5oi35YWo6YCJ55u06L+e5YiG57uEJyA6ICflt7LkuLrlhajpg6jnlKjmiLfmuIXnqbrn
m7Tov57liIbnu4QnKTsKICAgICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAgICAgICAg
cmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAg
ICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgICB9IGZpbmFsbHkgewogICAgICAg
ICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICB9KTsK
CiAgICAgIC8qIERpcmVjdCBSdWxlcyBVbmlmaWVkIENyb3NzLUdyb3VwIEltcG9ydCAvIEV4cG9y
dCAqLwogICAgICBjb25zdCBHUk9VUF9BTElBU19NQVAgPSB7CiAgICAgICAgY25fcGFwZXJzOiAn
Y25fcGFwZXJzJywgJ+S4reaWh+iuuuaWh+W6kyc6ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paH
JzogJ2NuX3BhcGVycycsCiAgICAgICAgZW5fcGFwZXJzOiAnZW5fcGFwZXJzJywgJ+iLseaWh+iu
uuaWh+W6kyc6ICdlbl9wYXBlcnMnLCAn6Iux5paH6K665paHJzogJ2VuX3BhcGVycycsCiAgICAg
ICAgY2FtcHVzX2NvbW1vbjogJ2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RIGVkdS5jbic6ICdj
YW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kWVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiC
sue9kSc6ICdjYW1wdXNfY29tbW9uJywgJ+agoeWbree9kSc6ICdjYW1wdXNfY29tbW9uJywKICAg
ICAgICBjdXN0b206ICdjdXN0b20nLCAn6Ieq5a6a5LmJ55u06L+e572R56uZJzogJ2N1c3RvbScs
ICfoh6rlrprkuYnnm7Tov54nOiAnY3VzdG9tJywgJ+iHquWumuS5iSc6ICdjdXN0b20nCiAgICAg
IH07CgogICAgICBmdW5jdGlvbiByZXNvbHZlR3JvdXBJZChyYXcpIHsKICAgICAgICBjb25zdCBr
ZXkgPSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICByZXR1
cm4gR1JPVVBfQUxJQVNfTUFQW2tleV0gfHwgJyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBh
cnNlRW5hYmxlZEZsYWcodmFsLCBmYWxsYmFjayA9IHRydWUpIHsKICAgICAgICBpZiAodmFsID09
PSB1bmRlZmluZWQgfHwgdmFsID09PSBudWxsIHx8IHZhbCA9PT0gJycpIHJldHVybiBmYWxsYmFj
azsKICAgICAgICBpZiAodHlwZW9mIHZhbCA9PT0gJ2Jvb2xlYW4nKSByZXR1cm4gdmFsOwogICAg
ICAgIGNvbnN0IHMgPSBTdHJpbmcodmFsKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICBp
ZiAoWycwJywgJ2ZhbHNlJywgJ25vJywgJ29mZicsICduJywgJ+WBnOeUqCcsICflhbPpl60nLCAn
5YWzJ10uaW5jbHVkZXMocykpIHJldHVybiBmYWxzZTsKICAgICAgICBpZiAoWycxJywgJ3RydWUn
LCAneWVzJywgJ29uJywgJ3knLCAn5ZCv55SoJywgJ+W8gOWQrycsICflvIAnXS5pbmNsdWRlcyhz
KSkgcmV0dXJuIHRydWU7CiAgICAgICAgcmV0dXJuIGZhbGxiYWNrOwogICAgICB9CgogICAgICBm
dW5jdGlvbiBjc3ZFc2NhcGUodmFsKSB7CiAgICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwgPz8g
JycpOwogICAgICAgIHJldHVybiAvWyIsXHJcbl0vLnRlc3QocykgPyBgIiR7cy5yZXBsYWNlKC8i
L2csICciIicpfSJgIDogczsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VDc3ZMaW5lKGxp
bmUpIHsKICAgICAgICBjb25zdCBvdXQgPSBbXTsKICAgICAgICBsZXQgY3VyID0gJyc7CiAgICAg
ICAgbGV0IGluUXVvdGVzID0gZmFsc2U7CiAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBsaW5l
Lmxlbmd0aDsgaSsrKSB7CiAgICAgICAgICBjb25zdCBjaCA9IGxpbmVbaV07CiAgICAgICAgICBp
ZiAoaW5RdW90ZXMpIHsKICAgICAgICAgICAgaWYgKGNoID09PSAnIicgJiYgbGluZVtpICsgMV0g
PT09ICciJykgeyBjdXIgKz0gJyInOyBpKys7IH0KICAgICAgICAgICAgZWxzZSBpZiAoY2ggPT09
ICciJykgaW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICAgICAgZWxzZSBjdXIgKz0gY2g7CiAgICAg
ICAgICB9IGVsc2UgaWYgKGNoID09PSAnIicpIHsKICAgICAgICAgICAgaW5RdW90ZXMgPSB0cnVl
OwogICAgICAgICAgfSBlbHNlIGlmIChjaCA9PT0gJywnKSB7CiAgICAgICAgICAgIG91dC5wdXNo
KGN1ci50cmltKCkpOwogICAgICAgICAgICBjdXIgPSAnJzsKICAgICAgICAgIH0gZWxzZSB7CiAg
ICAgICAgICAgIGN1ciArPSBjaDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgb3V0LnB1
c2goY3VyLnRyaW0oKSk7CiAgICAgICAgcmV0dXJuIG91dDsKICAgICAgfQoKICAgICAgZnVuY3Rp
b24gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9
IGdldEdyb3VwSWRzKCk7CiAgICAgICAgY29uc3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRl
LmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICBjb25zdCBjdXN0b21FbnRy
aWVzID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGl0
ZW1zID0gW107CiAgICAgICAgZm9yIChjb25zdCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAg
IGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBmb3IgKGNvbnN0IGQg
b2YgaW5mby5kb21haW5zKSB7CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAg
IGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAg
ICAgICAgICBkb21haW46IGQuZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBkLmxhYmVsIHx8
IGQuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6ICFkaXNhYmxlZFNldC5oYXMoZC5kb21h
aW4pCiAgICAgICAgICAgIH0pOwogICAgICAgICAgfQogICAgICAgICAgZm9yIChjb25zdCBjIG9m
IGN1c3RvbUVudHJpZXMpIHsKICAgICAgICAgICAgaWYgKGMuZ3JvdXAgIT09IGdpZCkgY29udGlu
dWU7CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAg
ICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46
IGMuZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBjLmxhYmVsIHx8IGMuZG9tYWluLAogICAg
ICAgICAgICAgIGVuYWJsZWQ6IGMuZW5hYmxlZCAhPT0gZmFsc2UKICAgICAgICAgICAgfSk7CiAg
ICAgICAgICB9CiAgICAgICAgfQogICAgICAgIHJldHVybiBpdGVtczsKICAgICAgfQoKICAgICAg
JCgnI2RyLWltcG9ydC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAg
ICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8g
J2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJl
c2V0SW5mbyhmYWxsYmFja0dpZCk7CiAgICAgICAgJCgnI2ltcC10aXRsZScpLnRleHRDb250ZW50
ID0gJ+WvvOWFpeebtOi/nuinhOWIme+8iOaUr+aMgei3qOWIhue7hO+8iSc7CiAgICAgICAgJCgn
I2ltcC1kZXNjJykudGV4dENvbnRlbnQgPSBg5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq
5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb55yB55Wl5YiG57uE5YiX5pe2
6buY6K6k5b2S5YWl44CMJHtpbmZvLnRpdGxlfeOAjeOAgmA7CiAgICAgICAgJCgnI2ltcC1vdmVy
d3JpdGUnKS5jaGVja2VkID0gZmFsc2U7CiAgICAgICAgaW1wb3J0RGlhbG9nLnNob3dNb2RhbCgp
OwogICAgICB9KTsKCiAgICAgICQoJyNpbXAtY3N2LXRwbC1idG4nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBsaW5lcyA9IFsKICAgICAgICAgICdncm91
cCxkb21haW4sbGFiZWwsZW5hYmxlZCcsCiAgICAgICAgICAn5Lit5paH6K665paH5bqTLGh0dHBz
Oi8vd3d3LmNua2kubmV0LOS4reWbveefpee9kSwxJywKICAgICAgICAgICfoi7Hmloforrrmlofl
upMsaHR0cHM6Ly9pZWVleHBsb3JlLmllZWUub3JnL2RvY3VtZW50LzEyMyxJRUVFIFhwbG9yZSwx
JywKICAgICAgICAgICfmlZnogrLnvZEgZWR1LmNuLGVkdS5jbizkuK3lm73mlZnogrLnp5HnoJTn
vZEsMScsCiAgICAgICAgICAn6Ieq5a6a5LmJ55u06L+e572R56uZLGh0dHBzOi8vbGliLm5ldS5l
ZHUuY24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDEnCiAgICAgICAgXTsKICAgICAgICBjb25zdCBj
c3YgPSAnXHVGRUZGJyArIGxpbmVzLmpvaW4oJ1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25z
dCB1cmwgPSBVUkwuY3JlYXRlT2JqZWN0VVJMKG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0
L2NzdjtjaGFyc2V0PXV0Zi04JyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0
ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9
ICdkaXJlY3QtcnVsZXMtdGVtcGxhdGUuY3N2JzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAg
c2V0VGltZW91dCgoKSA9PiBVUkwucmV2b2tlT2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICB9
KTsKCiAgICAgICQoJyNpbXAtcGljay1maWxlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgKCkgPT4gewogICAgICAgIGltcG9ydERpYWxvZy5jbG9zZSgpOwogICAgICAgICQoJyNkci1m
aWxlLWlucHV0JykuY2xpY2soKTsKICAgICAgfSk7CgogICAgICAkKCcjZHItZmlsZS1pbnB1dCcp
LmFkZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAgIGNvbnN0IGlucHV0ID0g
ZS50YXJnZXQ7CiAgICAgICAgY29uc3QgZmlsZSA9IGlucHV0LmZpbGVzICYmIGlucHV0LmZpbGVz
WzBdOwogICAgICAgIGlmICghZmlsZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IG92ZXJ3cml0ZSA9
IEJvb2xlYW4oJCgnI2ltcC1vdmVyd3JpdGUnKSAmJiAkKCcjaW1wLW92ZXJ3cml0ZScpLmNoZWNr
ZWQpOwogICAgICAgIGNvbnN0IHJlYWRlciA9IG5ldyBGaWxlUmVhZGVyKCk7CiAgICAgICAgcmVh
ZGVyLm9ubG9hZCA9IGFzeW5jICgpID0+IHsKICAgICAgICAgIGNvbnN0IHRleHQgPSBTdHJpbmco
cmVhZGVyLnJlc3VsdCB8fCAnJyk7CiAgICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRl
LmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsK
ICAgICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICAgIGNvbnN0
IHZhbGlkR3JvdXBTZXQgPSBuZXcgU2V0KGdyb3VwSWRzKTsKCiAgICAgICAgICBjb25zdCByYXdS
ZWNvcmRzID0gW107CiAgICAgICAgICBsZXQgZmlsZUVuYWJsZWRHcm91cHMgPSBudWxsOwogICAg
ICAgICAgbGV0IGZpbGVEaXNhYmxlZERvbWFpbnMgPSBudWxsOwoKICAgICAgICAgIGNvbnN0IGZu
YW1lID0gZmlsZS5uYW1lLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgICBpZiAoZm5hbWUuZW5kc1dp
dGgoJy5qc29uJykpIHsKICAgICAgICAgICAgdHJ5IHsKICAgICAgICAgICAgICBjb25zdCBvYmog
PSBKU09OLnBhcnNlKHRleHQpOwogICAgICAgICAgICAgIGlmIChvYmogJiYgIUFycmF5LmlzQXJy
YXkob2JqKSkgewogICAgICAgICAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkob2JqLmVuYWJsZWRf
Z3JvdXBzKSkgewogICAgICAgICAgICAgICAgICBmaWxlRW5hYmxlZEdyb3VwcyA9IG9iai5lbmFi
bGVkX2dyb3Vwcy5tYXAocmVzb2x2ZUdyb3VwSWQpLmZpbHRlcihnID0+IHZhbGlkR3JvdXBTZXQu
aGFzKGcpKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0Fy
cmF5KG9iai5kaXNhYmxlZF9kb21haW5zKSkgewogICAgICAgICAgICAgICAgICBmaWxlRGlzYWJs
ZWREb21haW5zID0gb2JqLmRpc2FibGVkX2RvbWFpbnMubWFwKG5vcm1hbGl6ZVJvb3REb21haW4p
LmZpbHRlcihCb29sZWFuKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9CiAgICAg
ICAgICAgICAgY29uc3QgbGlzdCA9IEFycmF5LmlzQXJyYXkob2JqKQogICAgICAgICAgICAgICAg
PyBvYmoKICAgICAgICAgICAgICAgIDogKEFycmF5LmlzQXJyYXkob2JqLml0ZW1zKSA/IG9iai5p
dGVtcyA6IChvYmouY3VzdG9tX2VudHJpZXMgfHwgb2JqLnNpdGVzIHx8IG9iai5kb21haW5zIHx8
IFtdKSk7CiAgICAgICAgICAgICAgbGlzdC5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICAg
ICAgaWYgKHR5cGVvZiBpdGVtID09PSAnc3RyaW5nJykgewogICAgICAgICAgICAgICAgICByYXdS
ZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogaXRlbSwgbGFiZWw6ICcn
LCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIGlmIChpdGVtICYmIHR5
cGVvZiBpdGVtID09PSAnb2JqZWN0JykgewogICAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVz
b2x2ZUdyb3VwSWQoaXRlbS5ncm91cCkgfHwgZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICAg
IHJhd1JlY29yZHMucHVzaCh7CiAgICAgICAgICAgICAgICAgICAgZ3JvdXA6IGcsCiAgICAgICAg
ICAgICAgICAgICAgZG9tYWluOiBpdGVtLmRvbWFpbiwKICAgICAgICAgICAgICAgICAgICBsYWJl
bDogaXRlbS5sYWJlbCB8fCBpdGVtLm5hbWUgfHwgJycsCiAgICAgICAgICAgICAgICAgICAgZW5h
YmxlZDogcGFyc2VFbmFibGVkRmxhZyhpdGVtLmVuYWJsZWQsIHRydWUpCiAgICAgICAgICAgICAg
ICAgIH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9
IGNhdGNoIChfKSB7CiAgICAgICAgICAgICAgdG9hc3QoJ0pTT04g5paH5Lu26Kej5p6Q5aSx6LSl
JywgdHJ1ZSk7CiAgICAgICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgICAgIH0KICAgICAgICAgIH0gZWxzZSBpZiAoZm5hbWUuZW5kc1dpdGgo
Jy5jc3YnKSkgewogICAgICAgICAgICB0ZXh0LnJlcGxhY2UoL15cdUZFRkYvLCAnJykuc3BsaXQo
L1xyP1xuLykuZm9yRWFjaChsaW5lID0+IHsKICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0g
bGluZS50cmltKCk7CiAgICAgICAgICAgICAgaWYgKCF0cmltbWVkKSByZXR1cm47CiAgICAgICAg
ICAgICAgY29uc3QgY29scyA9IHBhcnNlQ3N2TGluZSh0cmltbWVkKTsKICAgICAgICAgICAgICBp
ZiAoIWNvbHMubGVuZ3RoIHx8ICFjb2xzWzBdKSByZXR1cm47CiAgICAgICAgICAgICAgaWYgKC9e
KGdyb3VwfOWIhue7hHznu4R8ZG9tYWlufOWfn+WQjXznvZHnq5kpJC9pLnRlc3QoY29sc1swXSkg
JiYgKCFjb2xzWzFdIHx8IC9eKGRvbWFpbnzln5/lkI18572R56uZfGxhYmVsfOWkh+azqCkkL2ku
dGVzdChjb2xzWzFdKSkpIHsKICAgICAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgICAgICB9
CiAgICAgICAgICAgICAgaWYgKGNvbHMubGVuZ3RoID49IDQpIHsKICAgICAgICAgICAgICAgIGNv
bnN0IGcgPSByZXNvbHZlR3JvdXBJZChjb2xzWzBdKSB8fCBmYWxsYmFja0dpZDsKICAgICAgICAg
ICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnLCBkb21haW46IGNvbHNbMV0sIGxhYmVs
OiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbM10sIHRydWUp
IH0pOwogICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDMpIHsKICAgICAg
ICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAg
ICAgICBpZiAoZzApIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6
IGcwLCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiB0cnVl
IH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jk
cy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xz
WzFdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbMl0sIHRydWUpIH0pOwog
ICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09
IDIpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7
CiAgICAgICAgICAgICAgICBpZiAoZzAgJiYgbm9ybWFsaXplUm9vdERvbWFpbihjb2xzWzFdKSkg
ewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZzAsIGRvbWFpbjog
Y29sc1sxXSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNr
R2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiB0cnVl
IH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAg
ICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1sw
XSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgIH0KICAgICAgICAg
ICAgfSk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0ZXh0LnNwbGl0KC9ccj9cbi8p
LmZvckVhY2gobGluZSA9PiB7CiAgICAgICAgICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJp
bSgpOwogICAgICAgICAgICAgIGlmICghdHJpbW1lZCB8fCB0cmltbWVkLnN0YXJ0c1dpdGgoJyMn
KSB8fCAvXnBheWxvYWRccyo6L2kudGVzdCh0cmltbWVkKSkgcmV0dXJuOwogICAgICAgICAgICAg
IGNvbnN0IG0gPSAvRE9NQUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHRy
aW1tZWQpOwogICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dp
ZCwgZG9tYWluOiBtID8gbVsxXSA6IHRyaW1tZWQsIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9
KTsKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CgogICAgICAgICAgaW5wdXQudmFsdWUgPSAn
JzsKCiAgICAgICAgICBjb25zdCBwcmVzZXRNYXAgPSB7fTsKICAgICAgICAgIGZvciAoY29uc3Qg
Z2lkIG9mIGdyb3VwSWRzKSB7CiAgICAgICAgICAgIHByZXNldE1hcFtnaWRdID0gbmV3IFNldChn
ZXRQcmVzZXRJbmZvKGdpZCkuZG9tYWlucy5tYXAoZCA9PiBkLmRvbWFpbi50b0xvd2VyQ2FzZSgp
KSk7CiAgICAgICAgICB9CgogICAgICAgICAgY29uc3QgbmV4dEVuYWJsZWRHcm91cHMgPSAob3Zl
cndyaXRlICYmIGZpbGVFbmFibGVkR3JvdXBzICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVF
bmFibGVkR3JvdXBzCiAgICAgICAgICAgIDogWy4uLihzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91
cHMgfHwgW10pXTsKICAgICAgICAgIGNvbnN0IG5leHREaXNhYmxlZFNldCA9IG5ldyBTZXQoKG92
ZXJ3cml0ZSAmJiBmaWxlRGlzYWJsZWREb21haW5zICE9PSBudWxsKQogICAgICAgICAgICA/IGZp
bGVEaXNhYmxlZERvbWFpbnMKICAgICAgICAgICAgOiAoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2Rv
bWFpbnMgfHwgW10pKTsKCiAgICAgICAgICBjb25zdCBjdXN0b21NYXAgPSBuZXcgTWFwKCk7CiAg
ICAgICAgICBpZiAoIW92ZXJ3cml0ZSkgewogICAgICAgICAgICBmb3IgKGNvbnN0IGMgb2YgKHN0
YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkpIHsKICAgICAgICAgICAgICBjdXN0b21N
YXAuc2V0KGAke2MuZ3JvdXB9Ojoke2MuZG9tYWlufWAsIHsgLi4uYyB9KTsKICAgICAgICAgICAg
fQogICAgICAgICAgfQoKICAgICAgICAgIGxldCBhZGRlZENvdW50ID0gMDsKICAgICAgICAgIGxl
dCB1cGRhdGVkQ291bnQgPSAwOwogICAgICAgICAgbGV0IHNraXBwZWRDb3VudCA9IDA7CiAgICAg
ICAgICBjb25zdCB0b3VjaGVkR3JvdXBzID0gbmV3IFNldCgpOwoKICAgICAgICAgIGZvciAoY29u
c3QgcmVjIG9mIHJhd1JlY29yZHMpIHsKICAgICAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXpl
Um9vdERvbWFpbihyZWMuZG9tYWluKTsKICAgICAgICAgICAgY29uc3QgZ2lkID0gdmFsaWRHcm91
cFNldC5oYXMocmVjLmdyb3VwKSA/IHJlYy5ncm91cCA6IGZhbGxiYWNrR2lkOwogICAgICAgICAg
ICBpZiAoIWRvbSkgeyBza2lwcGVkQ291bnQrKzsgY29udGludWU7IH0KICAgICAgICAgICAgdG91
Y2hlZEdyb3Vwcy5hZGQoZ2lkKTsKICAgICAgICAgICAgaWYgKHByZXNldE1hcFtnaWRdICYmIHBy
ZXNldE1hcFtnaWRdLmhhcyhkb20pKSB7CiAgICAgICAgICAgICAgY29uc3Qgd2FzRGlzYWJsZWQg
PSBuZXh0RGlzYWJsZWRTZXQuaGFzKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHJlYy5lbmFibGVk
KSBuZXh0RGlzYWJsZWRTZXQuZGVsZXRlKGRvbSk7CiAgICAgICAgICAgICAgZWxzZSBuZXh0RGlz
YWJsZWRTZXQuYWRkKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHdhc0Rpc2FibGVkID09PSByZWMu
ZW5hYmxlZCkgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgY29udGludWU7CiAgICAgICAg
ICAgIH0KICAgICAgICAgICAgY29uc3Qga2V5ID0gYCR7Z2lkfTo6JHtkb219YDsKICAgICAgICAg
ICAgY29uc3QgbGFiZWwgPSBTdHJpbmcocmVjLmxhYmVsIHx8ICcnKS50cmltKCk7CiAgICAgICAg
ICAgIGlmIChjdXN0b21NYXAuaGFzKGtleSkpIHsKICAgICAgICAgICAgICBjb25zdCBwcmV2ID0g
Y3VzdG9tTWFwLmdldChrZXkpOwogICAgICAgICAgICAgIGNvbnN0IG5leHRMYWJlbCA9IGxhYmVs
IHx8IHByZXYubGFiZWwgfHwgZG9tOwogICAgICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0g
cmVjLmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgICAgIGlmIChwcmV2LmxhYmVsICE9PSBu
ZXh0TGFiZWwgfHwgKHByZXYuZW5hYmxlZCAhPT0gZmFsc2UpICE9PSBuZXh0RW5hYmxlZCkgewog
ICAgICAgICAgICAgICAgY3VzdG9tTWFwLnNldChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBk
b20sIGxhYmVsOiBuZXh0TGFiZWwsIGVuYWJsZWQ6IG5leHRFbmFibGVkIH0pOwogICAgICAgICAg
ICAgICAgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2Ug
ewogICAgICAgICAgICAgIGN1c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjog
ZG9tLCBsYWJlbDogbGFiZWwgfHwgZG9tLCBlbmFibGVkOiByZWMuZW5hYmxlZCAhPT0gZmFsc2Ug
fSk7CiAgICAgICAgICAgICAgYWRkZWRDb3VudCsrOwogICAgICAgICAgICB9CiAgICAgICAgICB9
CgogICAgICAgICAgaWYgKCFvdmVyd3JpdGUgJiYgYWRkZWRDb3VudCA9PT0gMCAmJiB1cGRhdGVk
Q291bnQgPT09IDApIHsKICAgICAgICAgICAgdG9hc3QoYOacquWPkeeOsOWPr+aWsOWinuaIluab
tOaWsOeahOacieaViOinhOWImSR7c2tpcHBlZENvdW50ID8gYO+8iOi3s+i/hyAke3NraXBwZWRD
b3VudH0g5p2h5peg5pWI77yJYCA6ICcnfWAsIHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAg
ICAgICAgICB9CgogICAgICAgICAgY29uc3Qgc3VtbWFyeSA9IG92ZXJ3cml0ZQogICAgICAgICAg
ICA/IGDlt7LmlbTmnLrov5jljp/vvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAg
JHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG
57uE77yJYAogICAgICAgICAgICA6IGDlt7Llr7zlhaXvvJrmlrDlop4gJHthZGRlZENvdW50fSDm
naHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMu
c2l6ZX0g5Liq5YiG57uE77yJYDsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAg
ICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBuZXh0RW5hYmxlZEdyb3VwcywKICAgICAgICAgICAg
ZGlzYWJsZWRfZG9tYWluczogQXJyYXkuZnJvbShuZXh0RGlzYWJsZWRTZXQpLAogICAgICAgICAg
ICBjdXN0b21fZW50cmllczogQXJyYXkuZnJvbShjdXN0b21NYXAudmFsdWVzKCkpCiAgICAgICAg
ICB9LCBza2lwcGVkQ291bnQgPyBgJHtzdW1tYXJ5fe+8jOi3s+i/hyAke3NraXBwZWRDb3VudH0g
5p2h5peg5pWIYCA6IHN1bW1hcnkpOwogICAgICAgIH07CiAgICAgICAgcmVhZGVyLnJlYWRBc1Rl
eHQoZmlsZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1jc3YtYnRuJykuYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0
QWxsRGlyZWN0UnVsZUl0ZW1zKCk7CiAgICAgICAgY29uc3Qgcm93cyA9IFsnZ3JvdXAsZG9tYWlu
LGxhYmVsLGVuYWJsZWQnXTsKICAgICAgICBmb3IgKGNvbnN0IGl0IG9mIGl0ZW1zKSB7CiAgICAg
ICAgICByb3dzLnB1c2goWwogICAgICAgICAgICBjc3ZFc2NhcGUoaXQuZ3JvdXBUaXRsZSksCiAg
ICAgICAgICAgIGNzdkVzY2FwZShpdC5kb21haW4pLAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQu
bGFiZWwpLAogICAgICAgICAgICBpdC5lbmFibGVkID8gJzEnIDogJzAnCiAgICAgICAgICBdLmpv
aW4oJywnKSk7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgcm93cy5q
b2luKCdcclxuJykgKyAnXHJcbic7CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVj
dFVSTChuZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkp
OwogICAgICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAg
YS5ocmVmID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWFsbC5jc3Yn
OwogICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VP
YmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4
quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yIQ1NW77yJYCk7CiAgICAgIH0p
OwoKICAgICAgJCgnI2RyLWV4cG9ydC1qc29uLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgKCkgPT4gewogICAgICAgIGNvbnN0IGl0ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVt
cygpOwogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB2ZXJzaW9uOiAyLAogICAg
ICAgICAgZXhwb3J0ZWRfYXQ6IG5ldyBEYXRlKCkudG9JU09TdHJpbmcoKSwKICAgICAgICAgIGVu
YWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10sCiAgICAgICAg
ICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSwK
ICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwg
W10sCiAgICAgICAgICBpdGVtczogaXRlbXMubWFwKCh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBl
bmFibGVkIH0pID0+ICh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pKQogICAgICAg
IH07CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbSlNP
Ti5zdHJpbmdpZnkocGF5bG9hZCwgbnVsbCwgMildLCB7IHR5cGU6ICdhcHBsaWNhdGlvbi9qc29u
JyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAg
ICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYmFj
a3VwLmpzb24nOwogICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVS
TC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWF
qOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yISlNPTu+8iWAp
OwogICAgICB9KTsKCiAgICAgIC8qIEluaXRpYWwgTG9hZCAmIEluZGVwZW5kZW50IFBvbGxpbmcg
KDFzIHVzZXJzLCA1cyBzeXN0ZW0gaGVhbHRoLCA2MHMgaGlzdG9yeSkgKi8KICAgICAgbG9hZCh0
cnVlKTsKICAgICAgbG9hZFN5c3RlbSgpOwogICAgICBsb2FkSGlzdG9yeSgpOwogICAgICBsb2Fk
RGlyZWN0UnVsZXMoKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4gewogICAgICAgIGNvbnN0IG1v
ZGFsT3BlbiA9IHN0YXRlLmRyYXdlclVzZXIgIT09IG51bGwgfHwgY3JlYXRlRGlhbG9nLm9wZW4g
fHwgcmVzZXREaWFsb2cub3BlbiB8fCByZXNldFJlc3VsdERpYWxvZy5vcGVuIHx8IGRlbGV0ZURp
YWxvZy5vcGVuIHx8IGltcG9ydERpYWxvZy5vcGVuOwogICAgICAgIGlmICghc3RhdGUuYnVzeSAm
JiAhbW9kYWxPcGVuKSBsb2FkKGZhbHNlKTsKICAgICAgfSwgMTAwMCk7CiAgICAgIHNldEludGVy
dmFsKCgpID0+IHsgbG9hZFN5c3RlbSgpOyB9LCA1MDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkg
PT4geyBsb2FkSGlzdG9yeSgpOyB9LCA2MDAwMCk7CiAgICB9KSgpOwogIDwvc2NyaXB0Pgo8L2Jv
ZHk+CjwvaHRtbD4K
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
