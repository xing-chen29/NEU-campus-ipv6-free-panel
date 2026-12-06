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
CgpfcmVsb2FkX2xvY2FsID0gdGhyZWFkaW5nLmxvY2FsKCkKX3JlbG9hZF90aW1lcl9sb2NrID0g
dGhyZWFkaW5nLkxvY2soKQpfcmVsb2FkX3RpbWVyOiB0aHJlYWRpbmcuVGltZXIgfCBOb25lID0g
Tm9uZQoKCmRlZiByZWxvYWRfc2luZ19ib3goKSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAg
ICAgICByZXR1cm4KICAgIGlmIGNvbW1hbmRfZXhpc3RzKCJzeXN0ZW1jdGwiKToKICAgICAgICBy
ZXN1bHQgPSBydW4oWyJzeXN0ZW1jdGwiLCAicmVsb2FkIiwgInNpbmctYm94Il0sIGNoZWNrPUZh
bHNlKQogICAgICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgIHJ1bihb
InN5c3RlbWN0bCIsICJyZXN0YXJ0IiwgInNpbmctYm94Il0pCiAgICBlbHNlOgogICAgICAgIHJl
c3VsdCA9IHJ1bihbInJjLXNlcnZpY2UiLCAic2luZy1ib3giLCAicmVsb2FkIl0sIGNoZWNrPUZh
bHNlKQogICAgICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgIHJ1bihb
InJjLXNlcnZpY2UiLCAic2luZy1ib3giLCAicmVzdGFydCJdKQoKCmRlZiBzY2hlZHVsZV9kZWZl
cnJlZF9zaW5nX2JveF9yZWxvYWQoZGVsYXlfc2Vjb25kczogZmxvYXQgPSAwLjM1KSAtPiBOb25l
OgogICAgIiIiUmVsb2FkIHNpbmctYm94IHNob3J0bHkgYWZ0ZXIgSFRUUCByZXNwb25zZSBmaW5p
c2hlcyBmbHVzaGluZy4KCiAgICBXaGVuIGFuIGFkbWluaXN0cmF0b3IgYWNjZXNzZXMgdGhlIHdl
YiBjb25zb2xlIHRocm91Z2ggdGhlIFZQUydzIG93biBwcm94eSwKICAgIHJlbG9hZGluZyBzaW5n
LWJveCBzeW5jaHJvbm91c2x5IGluc2lkZSBhIHdyaXRlIGhhbmRsZXIgZHJvcHMgdGhlIGluLWZs
aWdodAogICAgSFRUUCByZXNwb25zZSBhbmQgY2F1c2VzIHRoZSBicm93c2VyL3Byb3h5IHRvIHRy
YW5zcGFyZW50bHkgcmVwbGF5IFBPU1QvREVMRVRFCiAgICByZXF1ZXN0cyAobWFuaWZlc3Rpbmcg
YXMgc3B1cmlvdXMgNDA5LzQwNCBlcnJvcnMpLgogICAgIiIiCiAgICBnbG9iYWwgX3JlbG9hZF90
aW1lcgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KCiAgICBkZWYgX3J1bl9yZWxvYWQo
KSAtPiBOb25lOgogICAgICAgIGdsb2JhbCBfcmVsb2FkX3RpbWVyCiAgICAgICAgd2l0aCBfcmVs
b2FkX3RpbWVyX2xvY2s6CiAgICAgICAgICAgIF9yZWxvYWRfdGltZXIgPSBOb25lCiAgICAgICAg
dHJ5OgogICAgICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgcmVs
b2FkX3NpbmdfYm94KCkKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNz
CgogICAgd2l0aCBfcmVsb2FkX3RpbWVyX2xvY2s6CiAgICAgICAgaWYgX3JlbG9hZF90aW1lciBp
cyBub3QgTm9uZToKICAgICAgICAgICAgX3JlbG9hZF90aW1lci5jYW5jZWwoKQogICAgICAgIHRp
bWVyID0gdGhyZWFkaW5nLlRpbWVyKGRlbGF5X3NlY29uZHMsIF9ydW5fcmVsb2FkKQogICAgICAg
IHRpbWVyLmRhZW1vbiA9IFRydWUKICAgICAgICBfcmVsb2FkX3RpbWVyID0gdGltZXIKICAgICAg
ICB0aW1lci5zdGFydCgpCgoKZGVmIHZhbGlkYXRlX2FuZF9yZWxvYWQoKSAtPiBOb25lOgogICAg
aWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIHJlc3VsdCA9IHJ1bihbc3RyKFNJTkdfQk9Y
KSwgImNoZWNrIiwgIi1DIiwgc3RyKENPTkZfRElSKV0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRy
dWUpCiAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcihmInNpbmctYm94IOmFjee9ruajgOafpeWksei0pe+8mlxue3Jlc3VsdC5zdGRlcnIuc3Ry
aXAoKX0iKQogICAgaWYgZ2V0YXR0cihfcmVsb2FkX2xvY2FsLCAiZGVmZXIiLCBGYWxzZSk6CiAg
ICAgICAgX3JlbG9hZF9sb2NhbC5wZW5kaW5nID0gVHJ1ZQogICAgICAgIHJldHVybgogICAgcmVs
b2FkX3NpbmdfYm94KCkKCgpkZWYgYXBwbHlfcnVudGltZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24sIHJlbW92ZWRfcG9ydHM6IGxpc3RbaW50XSB8IE5vbmUgPSBOb25lKSAtPiBOb25lOgogICAg
ZW5zdXJlX3R1aWNfcG9ydHMoY29ubikKICAgIHJlbmRlcl9pbmJvdW5kcyhjb25uKQogICAgcmVu
ZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIHZhbGlkYXRlX2FuZF9yZWxvYWQoKQogICAgZm9y
IHBvcnQgaW4gcmVtb3ZlZF9wb3J0cyBvciBbXToKICAgICAgICBmaXJld2FsbF9jbG9zZShwb3J0
KQogICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4g
dXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICBmaXJld2FsbF9vcGVuKHBvcnQpCiAgICBzeW5j
X2NvdW50ZXJfcnVsZXMoY29ubikKCgpkZWYgZ2V0X3VzZXIoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uLCB1c2VybmFtZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgIHJvdyA9IGNvbm4uZXhlY3V0
ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZl
dGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihm
IueUqOaIt+S4jeWtmOWcqO+8mnt1c2VybmFtZX0iKQogICAgcmV0dXJuIHJvdwoKCmRlZiB1c2Vy
X2xpbmsocm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlwdGlv
bl9iYXNlX3VybCgpfS91c2VyL3tyb3dbJ3Rva2VuJ119L2NsYXNoLWNhbXB1cy1mcmVlIgoKCkFE
TUlOX0xPR0lOX1RUTF9TRUNPTkRTID0gMzAwCkFETUlOX1NFU1NJT05fVFRMX1NFQ09ORFMgPSAz
MCAqIDg2NDAwCkFETUlOX1NFU1NJT05fQ09PS0lFID0gInNiX2FkbWluX3Nlc3Npb24iCgoKZGVm
IGFkbWluX3BhZ2VfbGluayhfcm93OiBzcWxpdGUzLlJvdyB8IE5vbmUgPSBOb25lKSAtPiBzdHI6
CiAgICByZXR1cm4gZiJ7c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCl9L2FkbWluIgoKCmRlZiBjcmVh
dGVfYWRtaW5fbG9naW5fdG9rZW4oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0dGxfc2Vjb25k
czogaW50ID0gQURNSU5fTE9HSU5fVFRMX1NFQ09ORFMpIC0+IHN0cjoKICAgIG5vd190cyA9IGlu
dCh0aW1lLnRpbWUoKSkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9naW5f
dG9rZW5zIFdIRVJFIGV4cGlyZXNfYXQgPD0gPyIsIChub3dfdHMsKSkKICAgIHRva2VuID0gc2Vj
cmV0cy50b2tlbl9oZXgoMzIpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRP
IGFkbWluX2xvZ2luX3Rva2Vucyh0b2tlbiwgZXhwaXJlc19hdCwgY3JlYXRlZF9hdCkgVkFMVUVT
ICg/LCA/LCA/KSIsCiAgICAgICAgKHRva2VuLCBub3dfdHMgKyB0dGxfc2Vjb25kcywgbm93X2lz
bygpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiB0b2tlbgoKCmRlZiBjb25z
dW1lX2FkbWluX2xvZ2luX3Rva2VuKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9rZW46IHN0
cikgLT4gc3RyIHwgTm9uZToKICAgIGlmIG5vdCBUT0tFTl9SRS5mdWxsbWF0Y2godG9rZW4pOgog
ICAgICAgIHJldHVybiBOb25lCiAgICBub3dfdHMgPSBpbnQodGltZS50aW1lKCkpCiAgICBjb25u
LmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSBleHBpcmVzX2F0
IDw9ID8iLCAobm93X3RzLCkpCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX3Nl
c3Npb25zIFdIRVJFIGV4cGlyZXNfYXQgPD0gPyIsIChub3dfdHMsKSkKICAgIHJvdyA9IGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHRva2VuIEZST00gYWRtaW5fbG9naW5fdG9rZW5zIFdI
RVJFIHRva2VuPT8gQU5EIGV4cGlyZXNfYXQgPiA/IiwKICAgICAgICAodG9rZW4sIG5vd190cyks
CiAgICApLmZldGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgIGNvbm4uY29tbWl0
KCkKICAgICAgICByZXR1cm4gTm9uZQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1p
bl9sb2dpbl90b2tlbnMgV0hFUkUgdG9rZW49PyIsICh0b2tlbiwpKQogICAgc2Vzc2lvbl9pZCA9
IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQg
SU5UTyBhZG1pbl9zZXNzaW9ucyhzZXNzaW9uX2lkLCBleHBpcmVzX2F0LCBjcmVhdGVkX2F0KSBW
QUxVRVMgKD8sID8sID8pIiwKICAgICAgICAoc2Vzc2lvbl9pZCwgbm93X3RzICsgQURNSU5fU0VT
U0lPTl9UVExfU0VDT05EUywgbm93X2lzbygpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAg
IHJldHVybiBzZXNzaW9uX2lkCgoKZGVmIGlzX3ZhbGlkX2FkbWluX3Nlc3Npb24oY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uLCBzZXNzaW9uX2lkOiBzdHIpIC0+IGJvb2w6CiAgICBpZiBub3Qgc2Vz
c2lvbl9pZCBvciBub3QgVE9LRU5fUkUuZnVsbG1hdGNoKHNlc3Npb25faWQpOgogICAgICAgIHJl
dHVybiBGYWxzZQogICAgbm93X3RzID0gaW50KHRpbWUudGltZSgpKQogICAgcm93ID0gY29ubi5l
eGVjdXRlKAogICAgICAgICJTRUxFQ1QgMSBGUk9NIGFkbWluX3Nlc3Npb25zIFdIRVJFIHNlc3Np
b25faWQ9PyBBTkQgZXhwaXJlc19hdCA+ID8iLAogICAgICAgIChzZXNzaW9uX2lkLCBub3dfdHMp
LAogICAgKS5mZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlzIG5vdCBOb25lCgoKZGVmIHJldm9r
ZV9hZG1pbl9zZXNzaW9uKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgc2Vzc2lvbl9pZDogc3Ry
KSAtPiBOb25lOgogICAgaWYgc2Vzc2lvbl9pZCBhbmQgVE9LRU5fUkUuZnVsbG1hdGNoKHNlc3Np
b25faWQpOgogICAgICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fc2Vzc2lvbnMg
V0hFUkUgc2Vzc2lvbl9pZD0/IiwgKHNlc3Npb25faWQsKSkKICAgICAgICBjb25uLmNvbW1pdCgp
CgoKZGVmIGFkbWluX2xvZ2luX2xpbmsoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzdHI6
CiAgICB0b2tlbiA9IGNyZWF0ZV9hZG1pbl9sb2dpbl90b2tlbihjb25uKQogICAgcmV0dXJuIGYi
e3N1YnNjcmlwdGlvbl9iYXNlX3VybCgpfS9hZG1pbi9sb2dpbi97dG9rZW59IgoKCmRlZiBjbWRf
bG9naW5fdXJsKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVz
cGFjZSkgLT4gTm9uZToKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHVzZXJuYW1lIEZS
T00gdXNlcnMgV0hFUkUgaXNfYWRtaW49MSBPUkRFUiBCWSBpZCBMSU1JVCAxIikuZmV0Y2hvbmUo
KQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLlsJrmnKrl
iJvlu7rnrqHnkIblkZjotKblj7fvvIzor7flhYjov5DooYwgc2ItdXNlciBhZGQgYWRtaW4gMOOA
giIpCiAgICBsb2dpbl91cmwgPSBhZG1pbl9sb2dpbl9saW5rKGNvbm4pCiAgICBwcmludChmIuS4
gOasoeaAp+eZu+W9lemTvuaOpe+8iDUg5YiG6ZKf5YaF5pyJ5pWI77yM54K55Ye75LiA5qyh5Y2z
5L2c5bqf77yJ77yae2xvZ2luX3VybH0iKQogICAgcHJpbnQoZiLnmbvlvZXmiJDlip/lkI7lm7rl
rprorr/pl67lnLDlnYDvvIgzMCDlpKnlhY3lr4bvvInvvJp7YWRtaW5fcGFnZV9saW5rKCl9IikK
CgpkZWYgY21kX2luaXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2Uu
TmFtZXNwYWNlKSAtPiBOb25lOgogICAgZmluZF9iYXNlX2h5Ml9jb25maWcoKQogICAgYmFzZV9w
cm94eV9saW5lcygpCiAgICBzdWJzY3JpcHRpb25fYmFzZV91cmwoKQogICAgZW5zdXJlX3R1aWNf
cG9ydHMoY29ubikKICAgIGxvY2tfYmFzZV9oeTJfaW5ib3VuZCgpCiAgICBsb2NrX2Jhc2VfdHVp
Y19pbmJvdW5kKCkKICAgIGlmIG5vdCBEUllfUlVOIGFuZCBub3QgY29tbWFuZF9leGlzdHMoImlw
dGFibGVzLXNhdmUiKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBpcHRh
Ymxlcy1zYXZl77yM5peg5rOV6L+b6KGM5oyJ55So5oi35rWB6YeP57uf6K6h44CCIikKICAgIFVT
RVJTX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvcy5jaG1vZChV
U0VSU19ESVIsIDBvNzAwKQogICAgaWYgYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRlcl9p
bmJvdW5kcyhjb25uKQogICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICBmb3Ig
cm93IGluIGFjdGl2ZV91c2Vycyhjb25uKToKICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRz
KHJvdyk6CiAgICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgIHN5bmNfY291bnRlcl9y
dWxlcyhjb25uKQogICAgdmFsaWRhdGVfYW5kX3JlbG9hZCgpCiAgICBwcmludChmIuWkmueUqOaI
t+aVsOaNruW6k+W3suWwsee7qu+8mntEQl9QQVRIfSIpCgoKZGVmIGNtZF9hZGQoY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBp
ZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKGFyZ3MudXNlcm5hbWUpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi55So5oi35ZCN5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X44CB5LiL
5YiS57q/5ZKM6L+e5a2X56ym77yM6ZW/5bqmIDEtMzLjgIIiKQogICAgY29sbGVjdF91c2FnZShj
b25uKQogICAgaXNfYWRtaW4gPSAxIGlmIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIENPVU5UKCopIEZS
T00gdXNlcnMiKS5mZXRjaG9uZSgpWzBdID09IDAgZWxzZSAwCiAgICBub3RlID0gcGFyc2Vfbm90
ZShnZXRhdHRyKGFyZ3MsICJub3RlIiwgIiIpKQogICAgZXhwaXJlc19hdCA9ICIiIGlmIGlzX2Fk
bWluIGVsc2UgcGFyc2VfZXhwaXJlc19hdChnZXRhdHRyKGFyZ3MsICJleHBpcmVzX2F0IiwgIiIp
KQogICAgc3ViX21vZGUgPSBwYXJzZV9zdWJfbW9kZShnZXRhdHRyKGFyZ3MsICJzdWJfbW9kZSIs
ICJjYW1wdXMiKSkKICAgIGVuYWJsZWQgPSAwIGlmIChub3QgaXNfYWRtaW4gYW5kIGV4cGlyZXNf
YXQgYW5kIHRvZGF5X2NuX3N0cigpID4gZXhwaXJlc19hdCkgZWxzZSAxCiAgICBkaXNhYmxlZF9y
ZWFzb24gPSAiZXhwaXJlZCIgaWYgZW5hYmxlZCA9PSAwIGVsc2UgIiIKICAgIHN0YW1wID0gbm93
X2lzbygpCiAgICB0cnk6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJJTlNF
UlQgSU5UTyB1c2VycwogICAgICAgICAgICAgICAodXNlcm5hbWUsaXNfYWRtaW4sdG9rZW4scGFz
c3dvcmQscG9ydCxxdW90YV9ieXRlcyxlbmFibGVkLGRpc2FibGVkX3JlYXNvbiwKICAgICAgICAg
ICAgICAgIG5vdGUsZXhwaXJlc19hdCxzdWJfbW9kZSxjcmVhdGVkX2F0LHVwZGF0ZWRfYXQpCiAg
ICAgICAgICAgICAgIFZBTFVFUyAoPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPykiIiIsCiAgICAg
ICAgICAgICgKICAgICAgICAgICAgICAgIGFyZ3MudXNlcm5hbWUsCiAgICAgICAgICAgICAgICBp
c19hZG1pbiwKICAgICAgICAgICAgICAgIHNlY3JldHMudG9rZW5faGV4KDMyKSwKICAgICAgICAg
ICAgICAgIHNlY3JldHMudG9rZW5faGV4KDMyKSwKICAgICAgICAgICAgICAgIGFsbG9jYXRlX3Bv
cnQoY29ubiksCiAgICAgICAgICAgICAgICBwYXJzZV9xdW90YV9nYihhcmdzLnF1b3RhX2diKSwK
ICAgICAgICAgICAgICAgIGVuYWJsZWQsCiAgICAgICAgICAgICAgICBkaXNhYmxlZF9yZWFzb24s
CiAgICAgICAgICAgICAgICBub3RlLAogICAgICAgICAgICAgICAgZXhwaXJlc19hdCwKICAgICAg
ICAgICAgICAgIHN1Yl9tb2RlLAogICAgICAgICAgICAgICAgc3RhbXAsCiAgICAgICAgICAgICAg
ICBzdGFtcCwKICAgICAgICAgICAgKSwKICAgICAgICApCiAgICAgICAgY29ubi5jb21taXQoKQog
ICAgZXhjZXB0IHNxbGl0ZTMuSW50ZWdyaXR5RXJyb3IgYXMgZXhjOgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcihmIueUqOaIt+W3suWtmOWcqOaIlumaj+acuuWHreaNruWPkeeUn+WGsueqge+8
mnthcmdzLnVzZXJuYW1lfSIpIGZyb20gZXhjCiAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICBy
b3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgcHJpbnQoZiLnlKjmiLfvvJp7
cm93Wyd1c2VybmFtZSddfSAoeyfnrqHnkIblkZgnIGlmIHJvd1snaXNfYWRtaW4nXSBlbHNlICfm
ma7pgJrnlKjmiLcnfSkiKQogICAgcHJpbnQoZiJIeXN0ZXJpYTIg56uv5Y+j77yae3Jvd1sncG9y
dCddfS91ZHAiKQogICAgaWYgcm93WyJ0dWljX3BvcnQiXToKICAgICAgICBwcmludChmIlRVSUMg
56uv5Y+j77yae3Jvd1sndHVpY19wb3J0J119L3VkcCIpCiAgICAgICAgcHJpbnQoZiJUVUlDIFVV
SUTvvJp7dHVpY191dWlkKHJvdyl9IikKICAgIHByaW50KGYi5Y2P6K6u5a+G56CB77yae3Jvd1sn
cGFzc3dvcmQnXX0iKQogICAgcHJpbnQoZiLpop3luqbvvJp7J+S4jemZkOmHjycgaWYgcm93Wydx
dW90YV9ieXRlcyddID09IDAgZWxzZSBmbXRfZ2Iocm93WydxdW90YV9ieXRlcyddKX0iKQogICAg
cHJpbnQoZiLorqLpmIXvvJp7dXNlcl9saW5rKHJvdyl9IikKICAgIGlmIHJvd1siaXNfYWRtaW4i
XToKICAgICAgICBwcmludChmIueuoeeQhue9kemhte+8iDMw5aSp5YWN5a+G5Zu65a6a5Zyw5Z2A
77yJ77yae2FkbWluX3BhZ2VfbGluayhyb3cpfSIpCiAgICAgICAgcHJpbnQoZiLpppbmrKHkuIDm
rKHmgKfnmbvlvZXpk77mjqXvvIg15YiG6ZKf5pyJ5pWI77yJ77yae2FkbWluX2xvZ2luX2xpbmso
Y29ubil9IikKCgpkZWYgcHJpbnRfdXNlcihyb3c6IHNxbGl0ZTMuUm93LCAqLCBpbmNsdWRlX3Nl
Y3JldDogYm9vbCA9IEZhbHNlKSAtPiBOb25lOgogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVz
Il0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIHF1b3RhID0gIuS4jemZkOmHjyIgaWYgcm93
WyJxdW90YV9ieXRlcyJdID09IDAgZWxzZSBmbXRfZ2Iocm93WyJxdW90YV9ieXRlcyJdKQogICAg
cmVtYWluaW5nID0gIuS4jemZkOmHjyIgaWYgcm93WyJxdW90YV9ieXRlcyJdID09IDAgZWxzZSBm
bXRfZ2IobWF4KHJvd1sicXVvdGFfYnl0ZXMiXSAtIHVzZWQsIDApKQogICAgc3RhdGUgPSAi5ZCv
55SoIgogICAgaWYgbm90IHJvd1siZW5hYmxlZCJdOgogICAgICAgIHN0YXRlID0gIuWBnOeUqCIK
ICAgIGVsaWYgcm93WyJxdW90YV9ieXRlcyJdIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMi
XToKICAgICAgICBzdGF0ZSA9ICLlt7LotoXpop3vvIjku4Xmj5DnpLrvvIkiCiAgICBwcm90b2Nv
bF9wb3J0cyA9IGYiSHlzdGVyaWEyIHtyb3dbJ3BvcnQnXX0iCiAgICBpZiByb3dbInR1aWNfcG9y
dCJdIGFuZCBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZToKICAgICAgICBwcm90
b2NvbF9wb3J0cyArPSBmIiAvIFRVSUMge3Jvd1sndHVpY19wb3J0J119IgogICAgcHJpbnQoCiAg
ICAgICAgZiJ7cm93WydpZCddOj4zfSAge3Jvd1sndXNlcm5hbWUnXTo8MTZ9ICB7J+euoeeQhuWR
mCcgaWYgcm93Wydpc19hZG1pbiddIGVsc2UgJ+eUqOaItyc6PDR9ICAiCiAgICAgICAgZiJ7c3Rh
dGU6PDEyfSAg56uv5Y+jIHtwcm90b2NvbF9wb3J0c30gIOS4iuS8oCB7Zm10X2diKHJvd1sndXBs
b2FkX2J5dGVzJ10pfSAgIgogICAgICAgIGYi5LiL6L29IHtmbXRfZ2Iocm93Wydkb3dubG9hZF9i
eXRlcyddKX0gIOW3sueUqCB7Zm10X2diKHVzZWQpfSAg5Y+v55SoIHtyZW1haW5pbmd9ICDpmZDp
op0ge3F1b3RhfSIKICAgICkKICAgIGlmIGluY2x1ZGVfc2VjcmV0OgogICAgICAgIHByaW50KGYi
ICAgICDljY/orq7lr4bnoIHvvJp7cm93WydwYXNzd29yZCddfSIpCiAgICAgICAgaWYgcm93WyJ0
dWljX3BvcnQiXSBhbmQgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAgICAg
ICAgICAgIHByaW50KGYiICAgICBUVUlDIFVVSUTvvJp7dHVpY191dWlkKHJvdyl9IikKICAgICAg
ICBwcmludChmIiAgICAg6K6i6ZiF77yae3VzZXJfbGluayhyb3cpfSIpCiAgICAgICAgaWYgcm93
WyJpc19hZG1pbiJdOgogICAgICAgICAgICBwcmludChmIiAgICAg566h55CG572R6aG177yIMzDl
pKnlhY3lr4blm7rlrprlnLDlnYDvvInvvJp7YWRtaW5fcGFnZV9saW5rKHJvdyl9IikKICAgICAg
ICAgICAgcHJpbnQoIiAgICAg6I635Y+W5LiA5qyh5oCn55m75b2V6ZO+5o6l77yac2ItdXNlciBs
b2dpbi11cmwiKQoKCmRlZiBjbWRfbGlzdChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdz
OiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4pCiAg
ICByb3dzID0gYWxsX3VzZXJzKGNvbm4pCiAgICBpZiBub3Qgcm93czoKICAgICAgICBwcmludCgi
6L+Y5rKh5pyJ55So5oi344CC56ys5LiA5Liq5Yib5bu655qE55So5oi35bCG5oiQ5Li6566h55CG
5ZGY44CCIikKICAgICAgICByZXR1cm4KICAgIGZvciByb3cgaW4gcm93czoKICAgICAgICBwcmlu
dF91c2VyKHJvdykKICAgIHRvdGFsX3VwID0gc3VtKHJvd1sidXBsb2FkX2J5dGVzIl0gZm9yIHJv
dyBpbiByb3dzKQogICAgdG90YWxfZG93biA9IHN1bShyb3dbImRvd25sb2FkX2J5dGVzIl0gZm9y
IHJvdyBpbiByb3dzKQogICAgcHJpbnQoZiLmgLvorqHvvJrnlKjmiLcge2xlbihyb3dzKX3vvIzk
uIrkvKAge2ZtdF9nYih0b3RhbF91cCl977yM5LiL6L29IHtmbXRfZ2IodG90YWxfZG93bil977yM
5bey55SoIHtmbXRfZ2IodG90YWxfdXAgKyB0b3RhbF9kb3duKX0iKQoKCmRlZiBjbWRfc2hvdyhj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9u
ZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAgIHByaW50X3VzZXIoZ2V0X3VzZXIoY29ubiwg
YXJncy51c2VybmFtZSksIGluY2x1ZGVfc2VjcmV0PVRydWUpCgoKZGVmIGNtZF9xdW90YShjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToK
ICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIo
Y29ubiwgYXJncy51c2VybmFtZSkKICAgIHF1b3RhX2J5dGVzID0gcGFyc2VfcXVvdGFfZ2IoYXJn
cy5xdW90YV9nYikKICAgIGNvbm4uZXhlY3V0ZSgiVVBEQVRFIHVzZXJzIFNFVCBxdW90YV9ieXRl
cz0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwgKHF1b3RhX2J5dGVzLCBub3dfaXNvKCksIHJv
d1siaWQiXSkpCiAgICBjb25uLmNvbW1pdCgpCiAgICB1cGRhdGVkID0gZ2V0X3VzZXIoY29ubiwg
YXJncy51c2VybmFtZSkKICAgIGlmIG1heWJlX3JlY292ZXJfdXNlcihjb25uLCB1cGRhdGVkKToK
ICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICBlbHNlOgogICAgICAgIHBvbGljeV9jaGFu
Z2VkLCByZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAg
aWYgcG9saWN5X2NoYW5nZWQ6CiAgICAgICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3Zl
ZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAgICAgZWxzZToKICAgICAgICAgICAg
cmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIHByaW50X3VzZXIoZ2V0X3VzZXIoY29ubiwg
YXJncy51c2VybmFtZSkpCgoKZGVmIGNtZF9yZXNldChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24s
IGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29u
biwgcmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkK
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVwbG9hZF9ieXRl
cz0wLGRvd25sb2FkX2J5dGVzPTAsCiAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlcj0wLGxh
c3RfZG93bmxvYWRfY291bnRlcj0wLHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiIiLAogICAgICAg
IChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICB1cGRh
dGVkID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIGlmIG1heWJlX3JlY292ZXJf
dXNlcihjb25uLCB1cGRhdGVkKToKICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICBlbHNl
OgogICAgICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAgICAgIHJlbmRlcl9zdWJzY3Jp
cHRpb25zKGNvbm4pCiAgICBwcmludChmIuW3sua4hembtueUqOaItyB7YXJncy51c2VybmFtZX0g
55qE5LiK5Lyg5ZKM5LiL6L2957Sv6K6h5rWB6YeP44CCIikKCgpkZWYgY21kX3RvZ2dsZShjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSwgZW5hYmxlZDog
Ym9vbCkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAg
cm93ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIHJlYXNvbiA9ICIiIGlmIGVu
YWJsZWQgZWxzZSAibWFudWFsIgogICAgY29ubi5leGVjdXRlKAogICAgICAgICJVUERBVEUgdXNl
cnMgU0VUIGVuYWJsZWQ9PyxkaXNhYmxlZF9yZWFzb249Pyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9
PyIsCiAgICAgICAgKDEgaWYgZW5hYmxlZCBlbHNlIDAsIHJlYXNvbiwgbm93X2lzbygpLCByb3db
ImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgYXBwbHlfcnVudGltZShjb25uLCBy
ZW1vdmVkX3BvcnRzPU5vbmUgaWYgZW5hYmxlZCBlbHNlIHVzZXJfcG9ydHMocm93LCBpbmNsdWRl
X3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFtZX0g5bey
eyflkK/nlKgnIGlmIGVuYWJsZWQgZWxzZSAn5YGc55SoJ33jgIIiKQoKCmRlZiBjbWRfZGVsZXRl
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBO
b25lOgogICAgaWYgbm90IGFyZ3MueWVzOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5Yig
6Zmk55So5oi35Lya5L2/5YW25Yet5o2u5ZKM6K6i6ZiF5aSx5pWI77yb6K+36L+95YqgIC0teWVz
IOehruiupOOAgiIpCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJv
dyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiByb3dbImlzX2FkbWluIl06
CiAgICAgICAgc3VjY2Vzc29yID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgaWQgRlJPTSB1c2VycyBX
SEVSRSBpZDw+PyBPUkRFUiBCWSBpZCBMSU1JVCAxIiwgKHJvd1siaWQiXSwpKS5mZXRjaG9uZSgp
CiAgICAgICAgaWYgc3VjY2Vzc29yIGlzIG5vdCBOb25lOgogICAgICAgICAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBpc19hZG1pbj0xLGV4cGlyZXNf
YXQ9JycsdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgKG5vd19pc28o
KSwgc3VjY2Vzc29yWyJpZCJdKSwKICAgICAgICAgICAgKQogICAgY29ubi5leGVjdXRlKCJERUxF
VEUgRlJPTSB1c2VycyBXSEVSRSBpZD0/IiwgKHJvd1siaWQiXSwpKQogICAgY29ubi5jb21taXQo
KQogICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXVzZXJfcG9ydHMocm93LCBp
bmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFt
ZX0g5bey5Yig6Zmk44CCIikKCgpkZWYgY21kX3JvdGF0ZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSwgZmllbGQ6IHN0cikgLT4gTm9uZToKICAgIGNv
bGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIoY29ubiwg
YXJncy51c2VybmFtZSkKICAgIHZhbHVlID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICBjb25u
LmV4ZWN1dGUoZiJVUERBVEUgdXNlcnMgU0VUIHtmaWVsZH09Pyx1cGRhdGVkX2F0PT8gV0hFUkUg
aWQ9PyIsICh2YWx1ZSwgbm93X2lzbygpLCByb3dbImlkIl0pKQogICAgY29ubi5jb21taXQoKQog
ICAgaWYgZmllbGQgPT0gInBhc3N3b3JkIjoKICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAg
ICAgICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOeahCBIeXN0ZXJpYTIvVFVJQyDl
r4bnoIHlt7Lova7mjaLvvIzml6foioLngrnnq4vljbPlpLHmlYjjgIIiKQogICAgZWxzZToKICAg
ICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgIHByaW50KGYi55So5oi3IHth
cmdzLnVzZXJuYW1lfSDnmoTorqLpmIXku6TniYzlt7Lova7mjaLvvIzml6forqLpmIUgVVJMIOer
i+WNs+WkseaViOOAgiIpCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5h
bWUpLCBpbmNsdWRlX3NlY3JldD1UcnVlKQoKCmRlZiBjbWRfY29sbGVjdChjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xs
ZWN0X3VzYWdlKGNvbm4pCgoKZGVmIGNtZF9yZW5kZXIoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShj
b25uLCByZW5kZXI9RmFsc2UpCiAgICBhcHBseV9ydW50aW1lKGNvbm4pCiAgICBwcmludCgi55So
5oi36YWN572u44CB6K6i6ZiF44CB56uv5Y+j5ZKM6K6h5pWw6KeE5YiZ5bey6YeN5paw55Sf5oiQ
44CCIikKCgpkZWYgY21kX2NsZWFudXAoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczog
YXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5k
ZXI9RmFsc2UpCiAgICBmb3Igcm93IGluIGFsbF91c2Vycyhjb25uKToKICAgICAgICBmb3IgcG9y
dCBpbiB1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUpOgogICAgICAgICAg
ICBmaXJld2FsbF9jbG9zZShwb3J0KQogICAgcmVtb3ZlX2NvdW50ZXJfcnVsZXMoKQoKCmRlZiBt
ZWFzdXJlX3NwZWVkcygKICAgIHJvd3M6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBub3c6IGZsb2F0IHwg
Tm9uZSA9IE5vbmUKKSAtPiB0dXBsZVtpbnQgfCBOb25lLCBkaWN0W2ludCwgaW50IHwgTm9uZV1d
OgogICAgIiIiQnl0ZXMgcGVyIHNlY29uZCBvZiB1cGxvYWQgcGx1cyBkb3dubG9hZCBzaW5jZSB0
aGUgcHJldmlvdXMgc2FtcGxlLiIiIgogICAgZ2xvYmFsIF9zcGVlZF9zYW1wbGUKICAgIG1vbWVu
dCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1cnJlbnQg
PSB7CiAgICAgICAgaW50KHJvd1siaWQiXSk6IGludChyb3dbInVwbG9hZF9ieXRlcyJdKSArIGlu
dChyb3dbImRvd25sb2FkX2J5dGVzIl0pIGZvciByb3cgaW4gcm93cwogICAgfQogICAgcGVyX3Vz
ZXI6IGRpY3RbaW50LCBpbnQgfCBOb25lXSA9IHt1c2VyX2lkOiBOb25lIGZvciB1c2VyX2lkIGlu
IGN1cnJlbnR9CiAgICB0b3RhbDogaW50IHwgTm9uZSA9IE5vbmUKICAgIGlmIF9zcGVlZF9zYW1w
bGUgaXMgbm90IE5vbmU6CiAgICAgICAgcHJldmlvdXNfYXQsIHByZXZpb3VzID0gX3NwZWVkX3Nh
bXBsZQogICAgICAgIGVsYXBzZWQgPSBtb21lbnQgLSBwcmV2aW91c19hdAogICAgICAgIGNvbW1v
biA9IFt1c2VyX2lkIGZvciB1c2VyX2lkIGluIGN1cnJlbnQgaWYgdXNlcl9pZCBpbiBwcmV2aW91
c10KICAgICAgICBpZiBlbGFwc2VkID49IDAuMiBhbmQgY29tbW9uOgogICAgICAgICAgICBkZWx0
YXMgPSBbbWF4KDAsIGN1cnJlbnRbdXNlcl9pZF0gLSBwcmV2aW91c1t1c2VyX2lkXSkgZm9yIHVz
ZXJfaWQgaW4gY29tbW9uXQogICAgICAgICAgICB0b3RhbCA9IGludChzdW0oZGVsdGFzKSAvIGVs
YXBzZWQpCiAgICAgICAgICAgIGZvciB1c2VyX2lkLCBkZWx0YSBpbiB6aXAoY29tbW9uLCBkZWx0
YXMpOgogICAgICAgICAgICAgICAgcGVyX3VzZXJbdXNlcl9pZF0gPSBpbnQoZGVsdGEgLyBlbGFw
c2VkKQogICAgX3NwZWVkX3NhbXBsZSA9IChtb21lbnQsIGN1cnJlbnQpCiAgICByZXR1cm4gdG90
YWwsIHBlcl91c2VyCgoKZGVmIHJlYWRfc2luZ19ib3hfc3RhdHVzKCkgLT4gZGljdFtzdHIsIG9i
amVjdF06CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJk
cnktcnVuIiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAg
aWYgbm90IGNvbW1hbmRfZXhpc3RzKCJzeXN0ZW1jdGwiKToKICAgICAgICByZXR1cm4geyJhY3Rp
dmVfc3RhdGUiOiAidW5rbm93biIsICJ1cHRpbWVfc2Vjb25kcyI6IE5vbmUsICJhdmFpbGFibGUi
OiBGYWxzZX0KICAgIHJlc3VsdCA9IHJ1bigKICAgICAgICBbCiAgICAgICAgICAgICJzeXN0ZW1j
dGwiLAogICAgICAgICAgICAic2hvdyIsCiAgICAgICAgICAgICItcCIsCiAgICAgICAgICAgICJB
Y3RpdmVTdGF0ZSIsCiAgICAgICAgICAgICItcCIsCiAgICAgICAgICAgICJBY3RpdmVFbnRlclRp
bWVzdGFtcE1vbm90b25pYyIsCiAgICAgICAgICAgICJzaW5nLWJveCIsCiAgICAgICAgXSwKICAg
ICAgICBjaGVjaz1GYWxzZSwKICAgICAgICBjYXB0dXJlPVRydWUsCiAgICApCiAgICBpZiByZXN1
bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1bmtu
b3duIiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgcHJv
cHM6IGRpY3Rbc3RyLCBzdHJdID0ge30KICAgIGZvciBsaW5lIGluIHJlc3VsdC5zdGRvdXQuc3Bs
aXRsaW5lcygpOgogICAgICAgIGlmICI9IiBpbiBsaW5lOgogICAgICAgICAgICBrLCB2ID0gbGlu
ZS5zcGxpdCgiPSIsIDEpCiAgICAgICAgICAgIHByb3BzW2suc3RyaXAoKV0gPSB2LnN0cmlwKCkK
ICAgIGFjdGl2ZV9zdGF0ZSA9IHByb3BzLmdldCgiQWN0aXZlU3RhdGUiLCAidW5rbm93biIpIG9y
ICJ1bmtub3duIgogICAgdXB0aW1lX3NlY29uZHM6IGludCB8IE5vbmUgPSBOb25lCiAgICB0cnk6
CiAgICAgICAgZW50ZXJfbW9ub191cyA9IGludChwcm9wcy5nZXQoIkFjdGl2ZUVudGVyVGltZXN0
YW1wTW9ub3RvbmljIiwgIjAiKSBvciAiMCIpCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAg
ICBlbnRlcl9tb25vX3VzID0gMAogICAgaWYgYWN0aXZlX3N0YXRlID09ICJhY3RpdmUiIGFuZCBl
bnRlcl9tb25vX3VzID4gMDoKICAgICAgICB1cHRpbWVfc2Vjb25kcyA9IG1heCgwLCBpbnQodGlt
ZS5tb25vdG9uaWMoKSAtIGVudGVyX21vbm9fdXMgLyAxXzAwMF8wMDApKQogICAgcmV0dXJuIHsK
ICAgICAgICAiYWN0aXZlX3N0YXRlIjogYWN0aXZlX3N0YXRlLAogICAgICAgICJ1cHRpbWVfc2Vj
b25kcyI6IHVwdGltZV9zZWNvbmRzLAogICAgICAgICJhdmFpbGFibGUiOiBUcnVlLAogICAgfQoK
CmRlZiByZWFkX2NwdV9wZXJjZW50KCkgLT4gZmxvYXQgfCBOb25lOgogICAgZ2xvYmFsIF9jcHVf
c2FtcGxlCiAgICB0cnk6CiAgICAgICAgd2l0aCBvcGVuKCIvcHJvYy9zdGF0IiwgZW5jb2Rpbmc9
InV0Zi04IikgYXMgZmg6CiAgICAgICAgICAgIGZpcnN0X2xpbmUgPSBmaC5yZWFkbGluZSgpCiAg
ICBleGNlcHQgT1NFcnJvcjoKICAgICAgICByZXR1cm4gTm9uZQogICAgcGFydHMgPSBmaXJzdF9s
aW5lLnNwbGl0KCkKICAgIGlmIGxlbihwYXJ0cykgPCA1IG9yIHBhcnRzWzBdICE9ICJjcHUiOgog
ICAgICAgIHJldHVybiBOb25lCiAgICB0cnk6CiAgICAgICAgZmllbGRzID0gW2ludCh4KSBmb3Ig
eCBpbiBwYXJ0c1sxOl1dCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICByZXR1cm4gTm9u
ZQogICAgaWRsZSA9IGZpZWxkc1szXSArIChmaWVsZHNbNF0gaWYgbGVuKGZpZWxkcykgPiA0IGVs
c2UgMCkKICAgIHRvdGFsID0gc3VtKGZpZWxkcykKICAgIGlmIF9jcHVfc2FtcGxlIGlzIE5vbmU6
CiAgICAgICAgX2NwdV9zYW1wbGUgPSAoaWRsZSwgdG90YWwpCiAgICAgICAgcmV0dXJuIE5vbmUK
ICAgIHByZXZfaWRsZSwgcHJldl90b3RhbCA9IF9jcHVfc2FtcGxlCiAgICBfY3B1X3NhbXBsZSA9
IChpZGxlLCB0b3RhbCkKICAgIHRvdGFsX2RlbHRhID0gdG90YWwgLSBwcmV2X3RvdGFsCiAgICBp
ZGxlX2RlbHRhID0gaWRsZSAtIHByZXZfaWRsZQogICAgaWYgdG90YWxfZGVsdGEgPD0gMDoKICAg
ICAgICByZXR1cm4gTm9uZQogICAgcGN0ID0gbWF4KDAuMCwgbWluKDEwMC4wLCAoMS4wIC0gaWRs
ZV9kZWx0YSAvIHRvdGFsX2RlbHRhKSAqIDEwMC4wKSkKICAgIHJldHVybiByb3VuZChwY3QsIDEp
CgoKZGVmIHJlYWRfbWVtb3J5X2luZm8oKSAtPiBkaWN0W3N0ciwgb2JqZWN0XSB8IE5vbmU6CiAg
ICB0cnk6CiAgICAgICAgdGV4dCA9IFBhdGgoIi9wcm9jL21lbWluZm8iKS5yZWFkX3RleHQoZW5j
b2Rpbmc9InV0Zi04IikKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAg
ICB2YWx1ZXM6IGRpY3Rbc3RyLCBpbnRdID0ge30KICAgIGZvciBsaW5lIGluIHRleHQuc3BsaXRs
aW5lcygpOgogICAgICAgIGlmICI6IiBub3QgaW4gbGluZToKICAgICAgICAgICAgY29udGludWUK
ICAgICAgICBrZXksIHJlc3QgPSBsaW5lLnNwbGl0KCI6IiwgMSkKICAgICAgICB0b2tlbnMgPSBy
ZXN0LnNwbGl0KCkKICAgICAgICBpZiBub3QgdG9rZW5zOgogICAgICAgICAgICBjb250aW51ZQog
ICAgICAgIHRyeToKICAgICAgICAgICAgdmFsdWVzW2tleS5zdHJpcCgpXSA9IGludCh0b2tlbnNb
MF0pICogMTAyNAogICAgICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgICAgICBjb250aW51
ZQogICAgdG90YWwgPSB2YWx1ZXMuZ2V0KCJNZW1Ub3RhbCIpCiAgICBhdmFpbGFibGUgPSB2YWx1
ZXMuZ2V0KCJNZW1BdmFpbGFibGUiKQogICAgaWYgbm90IHRvdGFsIG9yIGF2YWlsYWJsZSBpcyBO
b25lIG9yIHRvdGFsIDw9IDA6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHVzZWQgPSBtYXgoMCwg
dG90YWwgLSBhdmFpbGFibGUpCiAgICByZXR1cm4gewogICAgICAgICJ0b3RhbF9ieXRlcyI6IHRv
dGFsLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNlZCwKICAgICAgICAiYXZhaWxhYmxlX2J5dGVz
IjogYXZhaWxhYmxlLAogICAgICAgICJwZXJjZW50Ijogcm91bmQodXNlZCAvIHRvdGFsICogMTAw
LjAsIDEpLAogICAgfQoKCmRlZiByZWFkX2Rpc2tfaW5mbygpIC0+IGRpY3Rbc3RyLCBvYmplY3Rd
IHwgTm9uZToKICAgIHRyeToKICAgICAgICB1c2FnZSA9IHNodXRpbC5kaXNrX3VzYWdlKCIvIikK
ICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBwZXJjZW50ID0gcm91
bmQodXNhZ2UudXNlZCAvIHVzYWdlLnRvdGFsICogMTAwLjAsIDEpIGlmIHVzYWdlLnRvdGFsID4g
MCBlbHNlIDAuMAogICAgcmV0dXJuIHsKICAgICAgICAidG90YWxfYnl0ZXMiOiB1c2FnZS50b3Rh
bCwKICAgICAgICAidXNlZF9ieXRlcyI6IHVzYWdlLnVzZWQsCiAgICAgICAgImZyZWVfYnl0ZXMi
OiB1c2FnZS5mcmVlLAogICAgICAgICJwZXJjZW50IjogcGVyY2VudCwKICAgIH0KCgpkZWYgd2Vi
X3N5c3RlbV9wYXlsb2FkKCkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICByZXR1cm4gewogICAg
ICAgICJzaW5nX2JveCI6IHJlYWRfc2luZ19ib3hfc3RhdHVzKCksCiAgICAgICAgImNwdV9wZXJj
ZW50IjogcmVhZF9jcHVfcGVyY2VudCgpLAogICAgICAgICJtZW1vcnkiOiByZWFkX21lbW9yeV9p
bmZvKCksCiAgICAgICAgImRpc2siOiByZWFkX2Rpc2tfaW5mbygpLAogICAgICAgICJyZWZyZXNo
ZWRfYXQiOiBub3dfaXNvKCksCiAgICB9CgoKZGVmIHdlYl9oaXN0b3J5X3BheWxvYWQoCiAgICBj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sICosIGRheXM6IGludCA9IDMwLCB1c2VybmFtZTogc3Ry
ID0gIiIKKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIG5vdCAxIDw9IGRheXMgPD0gREFJ
TFlfVVNBR0VfUkVURU5USU9OX0RBWVM6CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgZiJkYXlzIOW/hemhu+aYryAxIOWIsCB7REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVN9IOS5
i+mXtOeahOaVtOaVsOOAgiIpCiAgICB0b2RheV9jbiA9IHRvZGF5X2NuX3N0cigpCiAgICBlbmRf
ZGF0ZSA9IGR0LmRhdGUuZnJvbWlzb2Zvcm1hdCh0b2RheV9jbikKICAgIHN0YXJ0X2RhdGUgPSBl
bmRfZGF0ZSAtIGR0LnRpbWVkZWx0YShkYXlzPWRheXMgLSAxKQogICAgc3RhcnRfc3RyID0gc3Rh
cnRfZGF0ZS5pc29mb3JtYXQoKQogICAgY2xlYW5lZF91c2VyID0gdXNlcm5hbWUuc3RyaXAoKQog
ICAgYnlfZGF5OiBkaWN0W3N0ciwgdHVwbGVbaW50LCBpbnRdXSA9IHt9CiAgICBpZiBjbGVhbmVk
X3VzZXI6CiAgICAgICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaChjbGVhbmVkX3VzZXIp
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi55So5oi35ZCN5qC85byP
5peg5pWI44CCIikKICAgICAgICB1c2VyX3JvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAg
IlNFTEVDVCBpZCBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAoY2xlYW5lZF91c2VyLCkK
ICAgICAgICApLmZldGNob25lKCkKICAgICAgICBpZiB1c2VyX3JvdyBpcyBOb25lOgogICAgICAg
ICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi55So5oi35LiN5a2Y5Zyo44CCIikKICAg
ICAgICByb3dzID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJTRUxFQ1QgZGF5LCB1cGxv
YWRfYnl0ZXMsIGRvd25sb2FkX2J5dGVzIEZST00gZGFpbHlfdXNhZ2UKICAgICAgICAgICAgICAg
V0hFUkUgdXNlcl9pZD0/IEFORCBkYXk+PT8gQU5EIGRheTw9PyIiIiwKICAgICAgICAgICAgKHVz
ZXJfcm93WyJpZCJdLCBzdGFydF9zdHIsIHRvZGF5X2NuKSwKICAgICAgICApLmZldGNoYWxsKCkK
ICAgIGVsc2U6CiAgICAgICAgcm93cyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIiIiU0VM
RUNUIGRheSwgQ09BTEVTQ0UoU1VNKHVwbG9hZF9ieXRlcyksIDApIEFTIHVwbG9hZF9ieXRlcywK
ICAgICAgICAgICAgICAgICAgICAgIENPQUxFU0NFKFNVTShkb3dubG9hZF9ieXRlcyksIDApIEFT
IGRvd25sb2FkX2J5dGVzCiAgICAgICAgICAgICAgIEZST00gZGFpbHlfdXNhZ2UKICAgICAgICAg
ICAgICAgV0hFUkUgZGF5Pj0/IEFORCBkYXk8PT8KICAgICAgICAgICAgICAgR1JPVVAgQlkgZGF5
IiIiLAogICAgICAgICAgICAoc3RhcnRfc3RyLCB0b2RheV9jbiksCiAgICAgICAgKS5mZXRjaGFs
bCgpCiAgICBmb3Igcm93IGluIHJvd3M6CiAgICAgICAgYnlfZGF5W3Jvd1siZGF5Il1dID0gKGlu
dChyb3dbInVwbG9hZF9ieXRlcyJdKSwgaW50KHJvd1siZG93bmxvYWRfYnl0ZXMiXSkpCiAgICBz
ZXJpZXM6IGxpc3RbZGljdFtzdHIsIG9iamVjdF1dID0gW10KICAgIHRvdGFsX3VwID0gMAogICAg
dG90YWxfZG93biA9IDAKICAgIGZvciBvZmZzZXQgaW4gcmFuZ2UoZGF5cyk6CiAgICAgICAgZGF5
X3N0ciA9IChzdGFydF9kYXRlICsgZHQudGltZWRlbHRhKGRheXM9b2Zmc2V0KSkuaXNvZm9ybWF0
KCkKICAgICAgICB1cCwgZG93biA9IGJ5X2RheS5nZXQoZGF5X3N0ciwgKDAsIDApKQogICAgICAg
IHRvdGFsX3VwICs9IHVwCiAgICAgICAgdG90YWxfZG93biArPSBkb3duCiAgICAgICAgc2VyaWVz
LmFwcGVuZCh7CiAgICAgICAgICAgICJkYXkiOiBkYXlfc3RyLAogICAgICAgICAgICAidXBsb2Fk
X2J5dGVzIjogdXAsCiAgICAgICAgICAgICJkb3dubG9hZF9ieXRlcyI6IGRvd24sCiAgICAgICAg
ICAgICJ1c2VkX2J5dGVzIjogdXAgKyBkb3duLAogICAgICAgIH0pCiAgICByZXR1cm4gewogICAg
ICAgICJkYXlzIjogZGF5cywKICAgICAgICAidXNlcm5hbWUiOiBjbGVhbmVkX3VzZXIsCiAgICAg
ICAgInRvZGF5X2NuIjogdG9kYXlfY24sCiAgICAgICAgInRvdGFsX3VwbG9hZF9ieXRlcyI6IHRv
dGFsX3VwLAogICAgICAgICJ0b3RhbF9kb3dubG9hZF9ieXRlcyI6IHRvdGFsX2Rvd24sCiAgICAg
ICAgInRvdGFsX3VzZWRfYnl0ZXMiOiB0b3RhbF91cCArIHRvdGFsX2Rvd24sCiAgICAgICAgInNl
cmllcyI6IHNlcmllcywKICAgIH0KCgpkZWYgd2ViX3VzZXJfcGF5bG9hZCgKICAgIHJvdzogc3Fs
aXRlMy5Sb3csCiAgICBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sCiAgICBtb250aGx5X3F1
b3RhOiBpbnQsCiAgICBzcGVlZF9icHM6IGludCB8IE5vbmUgPSBOb25lLAopIC0+IGRpY3Rbc3Ry
LCBvYmplY3RdOgogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2Fk
X2J5dGVzIl0KICAgIHF1b3RhID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICBkaXNwbGF5ID0gc3Vi
c2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEpCiAgICBhY2Nlc3Nf
c3RhY2ssIGxhc3RfYWNjZXNzX3N0YWNrID0gZ2V0X3VzZXJfYWNjZXNzX3N0YWNrKGludChyb3db
ImlkIl0pKQogICAgZGlyZWN0X2dyb3Vwc19yYXcgPSAoCiAgICAgICAgcm93WyJkaXJlY3RfcnVs
ZV9ncm91cHMiXQogICAgICAgIGlmICJkaXJlY3RfcnVsZV9ncm91cHMiIGluIHJvdy5rZXlzKCkK
ICAgICAgICBlbHNlIERFRkFVTFRfVVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTgogICAgKQog
ICAgcmV0dXJuIHsKICAgICAgICAidXNlcm5hbWUiOiByb3dbInVzZXJuYW1lIl0sCiAgICAgICAg
ImlzX2FkbWluIjogYm9vbChyb3dbImlzX2FkbWluIl0pLAogICAgICAgICJlbmFibGVkIjogYm9v
bChyb3dbImVuYWJsZWQiXSksCiAgICAgICAgImRpc2FibGVkX3JlYXNvbiI6IHJvd1siZGlzYWJs
ZWRfcmVhc29uIl0sCiAgICAgICAgIm5vdGUiOiByb3dbIm5vdGUiXSwKICAgICAgICAiZXhwaXJl
c19hdCI6ICIiIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlIHJvd1siZXhwaXJlc19hdCJdLAogICAg
ICAgICJzdWJfbW9kZSI6IHJvd1sic3ViX21vZGUiXSwKICAgICAgICAiZGlyZWN0X3J1bGVfZ3Jv
dXBzIjogcGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHMoZGlyZWN0X2dyb3Vwc19yYXcpLAog
ICAgICAgICJhY2Nlc3Nfc3RhY2siOiBhY2Nlc3Nfc3RhY2ssCiAgICAgICAgImxhc3RfYWNjZXNz
X3N0YWNrIjogbGFzdF9hY2Nlc3Nfc3RhY2ssCiAgICAgICAgImh5c3RlcmlhMl9wb3J0Ijogcm93
WyJwb3J0Il0sCiAgICAgICAgInR1aWNfcG9ydCI6IHJvd1sidHVpY19wb3J0Il0sCiAgICAgICAg
InVwbG9hZF9ieXRlcyI6IHJvd1sidXBsb2FkX2J5dGVzIl0sCiAgICAgICAgImRvd25sb2FkX2J5
dGVzIjogcm93WyJkb3dubG9hZF9ieXRlcyJdLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNlZCwK
ICAgICAgICAicXVvdGFfYnl0ZXMiOiBxdW90YSwKICAgICAgICAicmVtYWluaW5nX2J5dGVzIjog
bWF4KHF1b3RhIC0gdXNlZCwgMCkgaWYgcXVvdGEgZWxzZSAwLAogICAgICAgICJxdW90YV9nYiI6
IHJvdW5kKHF1b3RhIC8gR0lCLCA2KSwKICAgICAgICAiZGlzcGxheV91c2VkX2J5dGVzIjogZGlz
cGxheVsidXNlZF9ieXRlcyJdLAogICAgICAgICJkaXNwbGF5X3RvdGFsX2J5dGVzIjogZGlzcGxh
eVsidG90YWxfYnl0ZXMiXSwKICAgICAgICAiZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMiOiBkaXNw
bGF5WyJyZW1haW5pbmdfYnl0ZXMiXSwKICAgICAgICAidXNlc19zZXJ2ZXJfcXVvdGEiOiBkaXNw
bGF5WyJ1c2VzX3NlcnZlcl9xdW90YSJdLAogICAgICAgICJzcGVlZF9icHMiOiBzcGVlZF9icHMs
CiAgICAgICAgInN1YnNjcmlwdGlvbiI6IHVzZXJfbGluayhyb3cpLAogICAgfQoKCmRlZiB3ZWJf
dXNlcnNfcGF5bG9hZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFkbWluOiBzcWxpdGUzLlJv
dykgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICAjIFRoZSBwYWdlIHBvbGxzIG9uY2UgYSBzZWNv
bmQuIEtlZXAgY291bnRlcnMgY3VycmVudCB3aXRob3V0IHJld3JpdGluZwogICAgIyBldmVyeSBz
dWJzY3JpcHRpb24gZmlsZSBvciBydW5uaW5nIHBvbGljeSByZWxvYWRzLgogICAgY29sbGVjdF91
c2FnZShjb25uLCByZW5kZXI9RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgcm93cyA9
IGFsbF91c2Vycyhjb25uKQogICAgdG90YWxfc3BlZWQsIHNwZWVkcyA9IG1lYXN1cmVfc3BlZWRz
KHJvd3MpCiAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29ubikKICAg
IHRvdGFsX3VwID0gc3VtKHJvd1sidXBsb2FkX2J5dGVzIl0gZm9yIHJvdyBpbiByb3dzKQogICAg
dG90YWxfZG93biA9IHN1bShyb3dbImRvd25sb2FkX2J5dGVzIl0gZm9yIHJvdyBpbiByb3dzKQog
ICAgdG90YWxfdXNlZCA9IHRvdGFsX3VwICsgdG90YWxfZG93bgogICAgcmV0dXJuIHsKICAgICAg
ICAiYWRtaW4iOiBhZG1pblsidXNlcm5hbWUiXSwKICAgICAgICAicmVmcmVzaGVkX2F0Ijogbm93
X2lzbygpLAogICAgICAgICJ0b2RheV9jbiI6IHRvZGF5X2NuX3N0cigpLAogICAgICAgICJ0cmFm
ZmljX21vbnRoIjogY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm4pLAogICAgICAgICJiaWxsaW5n
X3Jlc2V0X2RheSI6IGJpbGxpbmdfcmVzZXRfZGF5KGNvbm4pLAogICAgICAgICJhdXRvX2Rpc2Fi
bGVfb3Zlcl9xdW90YSI6IGF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKGNvbm4pLAogICAgICAgICJz
ZXJ2ZXJfbW9udGhseV9xdW90YV9ieXRlcyI6IG1vbnRobHlfcXVvdGEsCiAgICAgICAgInNlcnZl
cl9tb250aGx5X3F1b3RhX3RiIjogcm91bmQobW9udGhseV9xdW90YSAvIFRJQiwgNiksCiAgICAg
ICAgInNlcnZlcl9tb250aGx5X3JlbWFpbmluZ19ieXRlcyI6IG1heChtb250aGx5X3F1b3RhIC0g
dG90YWxfdXNlZCwgMCksCiAgICAgICAgInRvdGFscyI6IHsKICAgICAgICAgICAgInVzZXJfY291
bnQiOiBsZW4ocm93cyksCiAgICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB0b3RhbF91cCwKICAg
ICAgICAgICAgImRvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwKICAgICAgICAgICAgInVzZWRf
Ynl0ZXMiOiB0b3RhbF91c2VkLAogICAgICAgICAgICAic3BlZWRfYnBzIjogdG90YWxfc3BlZWQs
CiAgICAgICAgfSwKICAgICAgICAidXNlcnMiOiBbCiAgICAgICAgICAgIHdlYl91c2VyX3BheWxv
YWQocm93LCByb3dzLCBtb250aGx5X3F1b3RhLCBzcGVlZHMuZ2V0KGludChyb3dbImlkIl0pKSkK
ICAgICAgICAgICAgZm9yIHJvdyBpbiByb3dzCiAgICAgICAgXSwKICAgIH0KCgpjbGFzcyBTYlVz
ZXJXZWJTZXJ2ZXIoaHR0cC5zZXJ2ZXIuVGhyZWFkaW5nSFRUUFNlcnZlcik6CiAgICBhbGxvd19y
ZXVzZV9hZGRyZXNzID0gVHJ1ZQogICAgZGFlbW9uX3RocmVhZHMgPSBUcnVlCgoKY2xhc3MgQWRt
aW5XZWJIYW5kbGVyKGh0dHAuc2VydmVyLkJhc2VIVFRQUmVxdWVzdEhhbmRsZXIpOgogICAgc2Vy
dmVyX3ZlcnNpb24gPSAic2ItdXNlci1hZG1pbiIKICAgIHN5c192ZXJzaW9uID0gIiIKICAgIG1h
eF9ib2R5X2J5dGVzID0gNjU1MzYKICAgIHN1Yl9yb3V0ZV9yZSA9IHJlLmNvbXBpbGUoCiAgICAg
ICAgciJeL3VzZXIvKFthLWYwLTldezY0fSkvKGNsYXNoLWNhbXB1cy1mcmVlfHByb3hpZXN8ZGly
ZWN0LXJ1bGVzKSQiCiAgICApCiAgICBhZG1pbl9sb2dpbl9yZSA9IHJlLmNvbXBpbGUoCiAgICAg
ICAgciJeL2FkbWluL2xvZ2luLyhbYS1mMC05XXs2NH0pLz8kIgogICAgKQogICAgYWRtaW5fcm91
dGVfcmUgPSByZS5jb21waWxlKAogICAgICAgIHIiXi9hZG1pbig/Oi8oYXBpKD86Ly4qKT8pKT8v
PyQiCiAgICApCiAgICBwcm94eV9oZWFkZXJzID0gKCJYLUZvcndhcmRlZC1Gb3IiLCAiWC1SZWFs
LUlQIiwgIkZvcndhcmRlZCIpCgogICAgZGVmIGxvZ19tZXNzYWdlKHNlbGYsIF9mb3JtYXQ6IHN0
ciwgKl9hcmdzOiBvYmplY3QpIC0+IE5vbmU6CiAgICAgICAgIyBVUkwgcGF0aHMgY29udGFpbiBh
ZG1pbmlzdHJhdG9yIGNyZWRlbnRpYWxzLiBOZXZlciBjb3B5IHRoZW0gdG8gbG9ncy4KICAgICAg
ICByZXR1cm4KCiAgICBkZWYgX3NlY3VyaXR5X2hlYWRlcnMoc2VsZikgLT4gTm9uZToKICAgICAg
ICBzZWxmLnNlbmRfaGVhZGVyKCJDYWNoZS1Db250cm9sIiwgIm5vLXN0b3JlLCBtYXgtYWdlPTAi
KQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlByYWdtYSIsICJuby1jYWNoZSIpCiAgICAgICAg
c2VsZi5zZW5kX2hlYWRlcigiUmVmZXJyZXItUG9saWN5IiwgIm5vLXJlZmVycmVyIikKICAgICAg
ICBzZWxmLnNlbmRfaGVhZGVyKCJYLUNvbnRlbnQtVHlwZS1PcHRpb25zIiwgIm5vc25pZmYiKQog
ICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlgtRnJhbWUtT3B0aW9ucyIsICJERU5ZIikKICAgICAg
ICBzZWxmLnNlbmRfaGVhZGVyKAogICAgICAgICAgICAiQ29udGVudC1TZWN1cml0eS1Qb2xpY3ki
LAogICAgICAgICAgICAiZGVmYXVsdC1zcmMgJ25vbmUnOyBzY3JpcHQtc3JjICd1bnNhZmUtaW5s
aW5lJzsgc3R5bGUtc3JjICd1bnNhZmUtaW5saW5lJzsgIgogICAgICAgICAgICAiY29ubmVjdC1z
cmMgJ3NlbGYnOyBpbWctc3JjICdzZWxmJyBkYXRhOjsgYmFzZS11cmkgJ25vbmUnOyBmb3JtLWFj
dGlvbiAnc2VsZic7ICIKICAgICAgICAgICAgImZyYW1lLWFuY2VzdG9ycyAnbm9uZSciLAogICAg
ICAgICkKCiAgICBkZWYgX3NlbmRfYnl0ZXMoCiAgICAgICAgc2VsZiwKICAgICAgICBzdGF0dXM6
IGludCwKICAgICAgICBib2R5OiBieXRlcywKICAgICAgICBjb250ZW50X3R5cGU6IHN0ciwKICAg
ICAgICBoZWFkZXJzOiBkaWN0W3N0ciwgc3RyXSB8IE5vbmUgPSBOb25lLAogICAgKSAtPiBOb25l
OgogICAgICAgIHNlbGYuc2VuZF9yZXNwb25zZShzdGF0dXMpCiAgICAgICAgc2VsZi5fc2VjdXJp
dHlfaGVhZGVycygpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ29udGVudC1UeXBlIiwgY29u
dGVudF90eXBlKQogICAgICAgIGZvciBuYW1lLCB2YWx1ZSBpbiAoaGVhZGVycyBvciB7fSkuaXRl
bXMoKToKICAgICAgICAgICAgc2VsZi5zZW5kX2hlYWRlcihuYW1lLCB2YWx1ZSkKICAgICAgICBz
ZWxmLnNlbmRfaGVhZGVyKCJDb250ZW50LUxlbmd0aCIsIHN0cihsZW4oYm9keSkpKQogICAgICAg
IHNlbGYuZW5kX2hlYWRlcnMoKQogICAgICAgIHNlbGYud2ZpbGUud3JpdGUoYm9keSkKCiAgICBk
ZWYgX3NlbmRfanNvbihzZWxmLCBzdGF0dXM6IGludCwgcGF5bG9hZDogZGljdFtzdHIsIG9iamVj
dF0pIC0+IE5vbmU6CiAgICAgICAgYm9keSA9IGpzb24uZHVtcHMocGF5bG9hZCwgZW5zdXJlX2Fz
Y2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLmVuY29kZSgidXRmLTgiKQogICAgICAg
IHNlbGYuX3NlbmRfYnl0ZXMoc3RhdHVzLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hhcnNl
dD11dGYtOCIpCgogICAgZGVmIF9lcnJvcihzZWxmLCBzdGF0dXM6IGludCwgbWVzc2FnZTogc3Ry
KSAtPiBOb25lOgogICAgICAgIHNlbGYuX3NlbmRfanNvbihzdGF0dXMsIHsiZXJyb3IiOiBtZXNz
YWdlfSkKCiAgICBkZWYgX3JvdXRlKHNlbGYpIC0+IHR1cGxlW3N0ciB8IE5vbmUsIHN0cl06CiAg
ICAgICAgcGF0aCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnBhdGgKICAgICAg
ICBzdWJfbWF0Y2ggPSBzZWxmLnN1Yl9yb3V0ZV9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBp
ZiBzdWJfbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBzdWJfbWF0Y2guZ3Jv
dXAoMSksIHN1Yl9tYXRjaC5ncm91cCgyKQogICAgICAgIGxvZ2luX21hdGNoID0gc2VsZi5hZG1p
bl9sb2dpbl9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBpZiBsb2dpbl9tYXRjaCBpcyBub3Qg
Tm9uZToKICAgICAgICAgICAgcmV0dXJuIGxvZ2luX21hdGNoLmdyb3VwKDEpLCAiYWRtaW5fbG9n
aW4iCiAgICAgICAgaWYgcGF0aCA9PSAiLyI6CiAgICAgICAgICAgIHJldHVybiBOb25lLCAicmVk
aXJlY3RfYWRtaW4iCiAgICAgICAgYWRtaW5fbWF0Y2ggPSBzZWxmLmFkbWluX3JvdXRlX3JlLmZ1
bGxtYXRjaChwYXRoKQogICAgICAgIGlmIGFkbWluX21hdGNoIGlzIG5vdCBOb25lOgogICAgICAg
ICAgICByZXR1cm4gTm9uZSwgYWRtaW5fbWF0Y2guZ3JvdXAoMSkgb3IgInBhZ2UiCiAgICAgICAg
cmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWcqOOAgiIp
CgogICAgZGVmIF9pc19kaXJlY3RfbG9jYWxfdHVubmVsKHNlbGYpIC0+IGJvb2w6CiAgICAgICAg
Y2xpZW50X2lwID0gKHNlbGYuY2xpZW50X2FkZHJlc3NbMF0gb3IgIiIpIGlmIHNlbGYuY2xpZW50
X2FkZHJlc3MgZWxzZSAiIgogICAgICAgIGlmIGNsaWVudF9pcCBub3QgaW4geyIxMjcuMC4wLjEi
LCAiOjoxIiwgIjo6ZmZmZjoxMjcuMC4wLjEifToKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAg
ICAgICAgcmV0dXJuIG5vdCBhbnkoc2VsZi5oZWFkZXJzLmdldChoZWFkZXIpIGZvciBoZWFkZXIg
aW4gc2VsZi5wcm94eV9oZWFkZXJzKQoKICAgIGRlZiBfc2Vzc2lvbl9jb29raWUoc2VsZikgLT4g
c3RyOgogICAgICAgIHJhd19jb29raWUgPSBzZWxmLmhlYWRlcnMuZ2V0KCJDb29raWUiKSBvciAi
IgogICAgICAgIGZvciBwYXJ0IGluIHJhd19jb29raWUuc3BsaXQoIjsiKToKICAgICAgICAgICAg
bmFtZSwgc2VwLCB2YWx1ZSA9IHBhcnQuc3RyaXAoKS5wYXJ0aXRpb24oIj0iKQogICAgICAgICAg
ICBpZiBzZXAgYW5kIG5hbWUgPT0gQURNSU5fU0VTU0lPTl9DT09LSUU6CiAgICAgICAgICAgICAg
ICByZXR1cm4gdmFsdWUuc3RyaXAoKQogICAgICAgIHJldHVybiAiIgoKICAgIGRlZiBfYXV0aG9y
aXplX2FkbWluKHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3FsaXRlMy5Sb3c6
CiAgICAgICAgaWYgbm90IHNlbGYuX2lzX2RpcmVjdF9sb2NhbF90dW5uZWwoKToKICAgICAgICAg
ICAgaWYgbm90IGlzX3ZhbGlkX2FkbWluX3Nlc3Npb24oY29ubiwgc2VsZi5fc2Vzc2lvbl9jb29r
aWUoKSk6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi55m75b2V
5bey5aSx5pWI5oiW5pyq5o6I5p2D77yM6K+35Zyo5pyN5Yqh5Zmo6L+Q6KGMIHNiLXVzZXIgbG9n
aW4tdXJsIOiOt+WPlueZu+W9lemTvuaOpeOAgiIpCiAgICAgICAgcm93ID0gY29ubi5leGVjdXRl
KCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIGlzX2FkbWluPTEgT1JERVIgQlkgaWQgTElNSVQg
MSIpLmZldGNob25lKCkKICAgICAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDUwMywgIuWwmuacquWIm+W7uueuoeeQhuWRmOi0puWPt++8jOivt+WF
iOWcqOacjeWKoeWZqOi/kOihjCBzYi11c2VyIGFkZCBhZG1pbiAw44CCIikKICAgICAgICByZXR1
cm4gcm93CgogICAgZGVmIF9zZW5kX2xvZ2luX3JlcXVpcmVkX3BhZ2Uoc2VsZiwgbWVzc2FnZTog
c3RyKSAtPiBOb25lOgogICAgICAgIGh0bWwgPSAoCiAgICAgICAgICAgICI8IWRvY3R5cGUgaHRt
bD48aHRtbCBsYW5nPSd6aC1DTic+PGhlYWQ+PG1ldGEgY2hhcnNldD0ndXRmLTgnPiIKICAgICAg
ICAgICAgIjxtZXRhIG5hbWU9J3ZpZXdwb3J0JyBjb250ZW50PSd3aWR0aD1kZXZpY2Utd2lkdGgs
aW5pdGlhbC1zY2FsZT0xJz4iCiAgICAgICAgICAgICI8dGl0bGU+6ZyA6KaB566h55CG5ZGY5o6I
5p2DPC90aXRsZT48c3R5bGU+IgogICAgICAgICAgICAiYm9keXttYXJnaW46MDttaW4taGVpZ2h0
OjEwMHZoO2Rpc3BsYXk6Z3JpZDtwbGFjZS1pdGVtczpjZW50ZXI7YmFja2dyb3VuZDojRjZGNkYz
O2NvbG9yOiMxODE4MUI7IgogICAgICAgICAgICAiZm9udC1mYW1pbHk6SW50ZXIsJ1BpbmdGYW5n
IFNDJywnTWljcm9zb2Z0IFlhSGVpJyxzeXN0ZW0tdWksc2Fucy1zZXJpZjtwYWRkaW5nOjIwcHg7
fSIKICAgICAgICAgICAgIi5jYXJke21heC13aWR0aDo0NjBweDt3aWR0aDoxMDAlO2JhY2tncm91
bmQ6I2ZmZjtib3JkZXI6MXB4IHNvbGlkICNFNEU0RTA7Ym9yZGVyLXJhZGl1czoxNnB4OyIKICAg
ICAgICAgICAgInBhZGRpbmc6MjhweDtib3gtc2hhZG93OjAgOHB4IDI0cHggcmdiYSgyNCwyNCwy
NywuMDYpO30iCiAgICAgICAgICAgICJoMXttYXJnaW46MCAwIDEwcHg7Zm9udC1zaXplOjIwcHg7
fXB7bWFyZ2luOjAgMCAxNHB4O2NvbG9yOiM1MjUyNUI7Zm9udC1zaXplOjE0cHg7bGluZS1oZWln
aHQ6MS42O30iCiAgICAgICAgICAgICJjb2Rle2Rpc3BsYXk6YmxvY2s7cGFkZGluZzoxMHB4IDEy
cHg7Ym9yZGVyLXJhZGl1czoxMHB4O2JhY2tncm91bmQ6I0Y0RjRGMDtjb2xvcjojMEY3NjZFOyIK
ICAgICAgICAgICAgImZvbnQtZmFtaWx5OnVpLW1vbm9zcGFjZSxTRk1vbm8tUmVndWxhcixDb25z
b2xhcyxtb25vc3BhY2U7Zm9udC1zaXplOjEzcHg7fSIKICAgICAgICAgICAgIjwvc3R5bGU+PC9o
ZWFkPjxib2R5PjxkaXYgY2xhc3M9J2NhcmQnPiIKICAgICAgICAgICAgIjxoMT7nrqHnkIbmjqfl
iLblj7DmnKrnmbvlvZU8L2gxPiIKICAgICAgICAgICAgZiI8cD57bWVzc2FnZX08L3A+IgogICAg
ICAgICAgICAiPHA+6K+35ZyoIFZQUyDnu4jnq6/miafooYzku6XkuIvlkb3ku6Tojrflj5bkuIDm
rKHmgKfnmbvlvZXpk77mjqXvvIjngrnlh7vlkI7mnKzmtY/op4jlmajlsIbkv53mjIEgMzAg5aSp
5YWN5a+G6K6/6ZeuIDxjb2RlPi9hZG1pbjwvY29kZT7vvInvvJo8L3A+IgogICAgICAgICAgICAi
PGNvZGU+c2ItdXNlciBsb2dpbi11cmw8L2NvZGU+IgogICAgICAgICAgICAiPC9kaXY+PC9ib2R5
PjwvaHRtbD4iCiAgICAgICAgKS5lbmNvZGUoInV0Zi04IikKICAgICAgICBzZWxmLl9zZW5kX2J5
dGVzKDQwMywgaHRtbCwgInRleHQvaHRtbDsgY2hhcnNldD11dGYtOCIpCgogICAgZGVmIF9hdXRo
ZW50aWNhdGVfc3Vic2NyaXB0aW9uKHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9r
ZW46IHN0cikgLT4gc3FsaXRlMy5Sb3c6CiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxF
Q1QgKiBGUk9NIHVzZXJzIFdIRVJFIHRva2VuPT8iLCAodG9rZW4sKSkuZmV0Y2hvbmUoKQogICAg
ICAgIGlmIHJvdyBpcyBOb25lIG9yIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICAgICAgcmFp
c2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuiuoumYheS7pOeJjOaXoOaViOaIlueUqOaIt+W3suWB
nOeUqOOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfanNvbl9ib2R5KHNlbGYpIC0+
IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygp
CiAgICAgICAgcmF3X2xlbmd0aCA9IHNlbGYuaGVhZGVycy5nZXQoIkNvbnRlbnQtTGVuZ3RoIikK
ICAgICAgICB0cnk6CiAgICAgICAgICAgIGxlbmd0aCA9IGludChyYXdfbGVuZ3RoIG9yICIiKQog
ICAgICAgIGV4Y2VwdCBWYWx1ZUVycm9yIGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQwMCwgIuivt+axgumVv+W6puaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAg
aWYgbGVuZ3RoIDwgMCBvciBsZW5ndGggPiBzZWxmLm1heF9ib2R5X2J5dGVzOgogICAgICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDEzLCAi6K+35rGC5YaF5a656L+H5aSn44CCIikKICAg
ICAgICB0cnk6CiAgICAgICAgICAgIGRhdGEgPSBqc29uLmxvYWRzKHNlbGYucmZpbGUucmVhZChs
ZW5ndGgpKQogICAgICAgIGV4Y2VwdCAoanNvbi5KU09ORGVjb2RlRXJyb3IsIFVuaWNvZGVEZWNv
ZGVFcnJvcikgYXMgZXhjOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi
SlNPTiDlhoXlrrnml6DmlYjjgIIiKSBmcm9tIGV4YwogICAgICAgIGlmIG5vdCBpc2luc3RhbmNl
KGRhdGEsIGRpY3QpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNP
TiDpobblsYLlv4XpobvmmK/lr7nosaHjgIIiKQogICAgICAgIHJldHVybiBkYXRhCgogICAgZGVm
IF9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoc2VsZikgLT4gTm9uZToKICAgICAgICBpZiBzZWxmLmhl
YWRlcnMuZ2V0KCJYLVNCLUFkbWluIikgIT0gIjEiOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNDAzLCAi57y65bCR566h55CG5pON5L2c56Gu6K6k5qCH5aS044CCIikKICAgICAg
ICBpZiBub3Qgc2VsZi5oZWFkZXJzLmdldCgiQ29udGVudC1UeXBlIiwgIiIpLmxvd2VyKCkuc3Rh
cnRzd2l0aCgiYXBwbGljYXRpb24vanNvbiIpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDE1LCAi6K+35rGC5YaF5a655b+F6aG75pivIEpTT07jgIIiKQoKICAgIEBjb250ZXh0
bGliLmNvbnRleHRtYW5hZ2VyCiAgICBkZWYgX2FkbWluX2Nvbm5lY3Rpb24oc2VsZik6CiAgICAg
ICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3Np
bmcoY29ubmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5f
YXV0aG9yaXplX2FkbWluKGNvbm4pCgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAg
IGRlZiBfYWRtaW5fcmVhZG9ubHlfY29ubmVjdGlvbihzZWxmKToKICAgICAgICB3aXRoIGNvbnRl
eHRsaWIuY2xvc2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgIHlp
ZWxkIGNvbm4sIHNlbGYuX2F1dGhvcml6ZV9hZG1pbihjb25uKQoKICAgIEBzdGF0aWNtZXRob2QK
ICAgIGRlZiBfcXVpZXRfY2FsbChmdW5jdGlvbiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBh
cmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsICpleHRyYTogb2JqZWN0KSAtPiBOb25lOgogICAgICAg
IHdpdGggY29udGV4dGxpYi5yZWRpcmVjdF9zdGRvdXQoaW8uU3RyaW5nSU8oKSk6CiAgICAgICAg
ICAgIGZ1bmN0aW9uKGNvbm4sIGFyZ3MsICpleHRyYSkKCiAgICBAc3RhdGljbWV0aG9kCiAgICBk
ZWYgX3dlYl91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikgLT4g
c3FsaXRlMy5Sb3c6CiAgICAgICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaCh1c2VybmFt
ZSk6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3moLzl
vI/ml6DmlYjjgIIiKQogICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1
c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCkKICAgICAgICBp
ZiByb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIueU
qOaIt+S4jeWtmOWcqOOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfZGlzcGF0Y2go
c2VsZikgLT4gTm9uZToKICAgICAgICB0b2tlbiwgcmVzb3VyY2UgPSBzZWxmLl9yb3V0ZSgpCiAg
ICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSBpbiB7ImNsYXNoLWNh
bXB1cy1mcmVlIiwgInByb3hpZXMifToKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToK
ICAgICAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29u
bjoKICAgICAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0
aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwg
cmVuZGVyPVRydWUsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgICAgIHJv
dyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBpZD0/IiwgKHJvd1si
aWQiXSwpKS5mZXRjaG9uZSgpCiAgICAgICAgICAgICAgICAgICAgZXZlcnlvbmUgPSBhbGxfdXNl
cnMoY29ubikKICAgICAgICAgICAgICAgICAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRo
bHlfcXVvdGEoY29ubikKICAgICAgICAgICAgICAgICAgICB0YXJnZXQgPSBVU0VSU19ESVIgLyB0
b2tlbiAvIHJlc291cmNlCiAgICAgICAgICAgICAgICAgICAgaWYgbm90IHRhcmdldC5pc19maWxl
KCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLo
rqLpmIXmlofku7bkuI3lrZjlnKjvvIzor7fov5DooYwgc2ItdXNlciByZW5kZXLjgIIiKQogICAg
ICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoCiAgICAgICAgICAgICAgICAgICAgICAg
IDIwMCwKICAgICAgICAgICAgICAgICAgICAgICAgdGFyZ2V0LnJlYWRfYnl0ZXMoKSwKICAgICAg
ICAgICAgICAgICAgICAgICAgInRleHQveWFtbDsgY2hhcnNldD11dGYtOCIsCiAgICAgICAgICAg
ICAgICAgICAgICAgIHsKICAgICAgICAgICAgICAgICAgICAgICAgICAgICJTdWJzY3JpcHRpb24t
VXNlcmluZm8iOiBzdWJzY3JpcHRpb25fdXNlcmluZm9faGVhZGVyKAogICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICAgIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEKICAgICAgICAgICAg
ICAgICAgICAgICAgICAgICksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAiUHJvZmlsZS1V
cGRhdGUtSW50ZXJ2YWwiOiAiMSIsCiAgICAgICAgICAgICAgICAgICAgICAgIH0sCiAgICAgICAg
ICAgICAgICAgICAgKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5k
ID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAiZGlyZWN0LXJ1bGVzIjoKICAgICAgICAgICAgd2l0
aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdF9yZWFkb25seSgpKSBhcyBjb25uOgogICAgICAg
ICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlwdGlvbihjb25uLCB0b2tl
bikKICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJlbmRlcl91c2VyX2RpcmVjdF9ydWxlc195
YW1sKGNvbm4sIHJvdykuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0
ZXMoMjAwLCB5YW1sX2JvZHksICJ0ZXh0L3lhbWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAg
ICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9
PSAiYWRtaW5fbG9naW4iOgogICAgICAgICAgICBhc3NlcnQgdG9rZW4gaXMgbm90IE5vbmUKICAg
ICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHdpdGggY29udGV4
dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgICAgICBzZXNz
aW9uX2lkID0gY29uc3VtZV9hZG1pbl9sb2dpbl90b2tlbihjb25uLCB0b2tlbikKICAgICAgICAg
ICAgaWYgbm90IHNlc3Npb25faWQ6CiAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2xvZ2luX3Jl
cXVpcmVkX3BhZ2UoIuivpeS4gOasoeaAp+eZu+W9lemTvuaOpeW3sui/h+acn+aIluW3suiiq+S9
v+eUqO+8jOivt+mHjeaWsOeUn+aIkOOAgiIpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
ICAgICAgY29va2llX3ZhbCA9ICgKICAgICAgICAgICAgICAgIGYie0FETUlOX1NFU1NJT05fQ09P
S0lFfT17c2Vzc2lvbl9pZH07IFBhdGg9L2FkbWluOyAiCiAgICAgICAgICAgICAgICBmIkh0dHBP
bmx5OyBTYW1lU2l0ZT1MYXg7IE1heC1BZ2U9e0FETUlOX1NFU1NJT05fVFRMX1NFQ09ORFN9Igog
ICAgICAgICAgICApCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoCiAgICAgICAgICAgICAg
ICAzMDIsCiAgICAgICAgICAgICAgICBiIiIsCiAgICAgICAgICAgICAgICAidGV4dC9wbGFpbjsg
Y2hhcnNldD11dGYtOCIsCiAgICAgICAgICAgICAgICB7IkxvY2F0aW9uIjogIi9hZG1pbiIsICJT
ZXQtQ29va2llIjogY29va2llX3ZhbH0sCiAgICAgICAgICAgICkKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvbG9nb3V0IiBhbmQgc2VsZi5jb21tYW5kID09
ICJQT1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAg
ICAgICAgc2lkID0gc2VsZi5fc2Vzc2lvbl9jb29raWUoKQogICAgICAgICAgICB3aXRoIHByb2Nl
c3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVj
dCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHJldm9rZV9hZG1pbl9zZXNzaW9uKGNv
bm4sIHNpZCkKICAgICAgICAgICAgY2xlYXJfY29va2llID0gZiJ7QURNSU5fU0VTU0lPTl9DT09L
SUV9PTsgUGF0aD0vYWRtaW47IEh0dHBPbmx5OyBTYW1lU2l0ZT1MYXg7IE1heC1BZ2U9MCIKICAg
ICAgICAgICAgYm9keSA9IGpzb24uZHVtcHMoeyJvayI6IFRydWV9LCBlbnN1cmVfYXNjaWk9RmFs
c2UsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNl
bGYuX3NlbmRfYnl0ZXMoMjAwLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hhcnNldD11dGYt
OCIsIHsiU2V0LUNvb2tpZSI6IGNsZWFyX2Nvb2tpZX0pCiAgICAgICAgICAgIHJldHVybgoKICAg
ICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJyZWRpcmVjdF9h
ZG1pbiI6CiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMzAyLCBiIiIsICJ0ZXh0L3BsYWlu
OyBjaGFyc2V0PXV0Zi04IiwgeyJMb2NhdGlvbiI6ICIvYWRtaW4ifSkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInBh
Z2UiOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nv
bm5lY3Rpb24oKToKICAgICAgICAgICAgICAgICAgICBpZiBub3QgQURNSU5fUEFHRV9QQVRILmlz
X2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDUw
MywgIueuoeeQhuWRmOmhtemdouWwmuacquWuieijheOAgiIpCiAgICAgICAgICAgICAgICAgICAg
c2VsZi5fc2VuZF9ieXRlcygyMDAsIEFETUlOX1BBR0VfUEFUSC5yZWFkX2J5dGVzKCksICJ0ZXh0
L2h0bWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAgICBleGNlcHQgV2ViUmVxdWVzdEVycm9y
IGFzIGV4YzoKICAgICAgICAgICAgICAgIGlmIGV4Yy5zdGF0dXMgPT0gNDAzOgogICAgICAgICAg
ICAgICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVxdWlyZWRfcGFnZShzdHIoZXhjKSkKICAgICAg
ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgIHJl
dHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3N5c3RlbSIgYW5kIHNlbGYuY29tbWFu
ZCA9PSAiR0VUIjoKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0
aW9uKCk6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gd2ViX3N5c3RlbV9wYXlsb2FkKCkKICAg
ICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvaGlzdG9yeSIgYW5kIHNlbGYuY29tbWFuZCA9
PSAiR0VUIjoKICAgICAgICAgICAgcGFyYW1zID0gdXJsbGliLnBhcnNlLnBhcnNlX3FzKAogICAg
ICAgICAgICAgICAgdXJsbGliLnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucXVlcnksIGtlZXBf
YmxhbmtfdmFsdWVzPVRydWUKICAgICAgICAgICAgKQogICAgICAgICAgICByYXdfZGF5cyA9IHBh
cmFtcy5nZXQoImRheXMiLCBbIjMwIl0pWzBdLnN0cmlwKCkKICAgICAgICAgICAgaWYgbm90IHJh
d19kYXlzOgogICAgICAgICAgICAgICAgZGF5cyA9IDMwCiAgICAgICAgICAgIGVsaWYgcmF3X2Rh
eXMuaXNkaWdpdCgpOgogICAgICAgICAgICAgICAgZGF5cyA9IGludChyYXdfZGF5cykKICAgICAg
ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcigKICAgICAg
ICAgICAgICAgICAgICA0MDAsIGYiZGF5cyDlv4XpobvmmK8gMSDliLAge0RBSUxZX1VTQUdFX1JF
VEVOVElPTl9EQVlTfSDkuYvpl7TnmoTmlbTmlbDjgIIiCiAgICAgICAgICAgICAgICApCiAgICAg
ICAgICAgIHVzZXJuYW1lID0gcGFyYW1zLmdldCgidXNlcm5hbWUiLCBbIiJdKVswXQogICAgICAg
ICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2Fk
bWluKToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSB3ZWJfaGlzdG9yeV9wYXlsb2FkKGNvbm4s
IGRheXM9ZGF5cywgdXNlcm5hbWU9dXNlcm5hbWUpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNv
bigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9
PSAiYXBpL2RpcmVjdC1ydWxlcy9jaGVjayIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAg
ICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICBkb21haW5zID0g
ZGF0YS5nZXQoImRvbWFpbnMiKQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShkb21haW5z
LCBsaXN0KToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJkb21h
aW5zIOW/hemhu+aYr+Wtl+espuS4suWIl+ihqOOAgiIpCiAgICAgICAgICAgIHdpdGggc2VsZi5f
YWRtaW5fcmVhZG9ubHlfY29ubmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IGNo
ZWNrX2RpcmVjdF9kb21haW5zKGRvbWFpbnMpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigy
MDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAi
YXBpL2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAg
d2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6
CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gZGlyZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm4p
CiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJl
dHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYu
Y29tbWFuZCA9PSAiUFVUIjoKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAg
ICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4p
OgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IHNhdmVfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25u
LCBkYXRhKQogICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAg
ICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvdXNlcnMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdF
VCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBh
ZG1pbik6CiAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB3ZWJfdXNlcnNfcGF5
bG9hZChjb25uLCBhZG1pbikpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJj
ZSA9PSAiYXBpL3VzZXJzIiBhbmQgc2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAg
ZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHVzZXJuYW1lID0gZGF0YS5nZXQo
InVzZXJuYW1lIikKICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgicXVvdGFfZ2IiKQog
ICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZSh1c2VybmFtZSwgc3RyKSBvciBub3QgVVNFUk5B
TUVfUkUuZnVsbG1hdGNoKHVzZXJuYW1lKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDAsICLnlKjmiLflkI3lj6rog73ljIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvl
iJLnur/lkozov57lrZfnrKbvvIzplb/luqYgMS0zMuOAgiIpCiAgICAgICAgICAgIGlmIGlzaW5z
dGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBp
bnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi
5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAg
ICAgbm90ZSA9IHBhcnNlX25vdGUoZGF0YS5nZXQoIm5vdGUiLCAiIikpIGlmICJub3RlIiBpbiBk
YXRhIGVsc2UgIiIKICAgICAgICAgICAgZXhwaXJlc19hdCA9IHBhcnNlX2V4cGlyZXNfYXQoZGF0
YS5nZXQoImV4cGlyZXNfYXQiLCAiIikpIGlmICJleHBpcmVzX2F0IiBpbiBkYXRhIGVsc2UgIiIK
ICAgICAgICAgICAgc3ViX21vZGUgPSBwYXJzZV9zdWJfbW9kZShkYXRhLmdldCgic3ViX21vZGUi
LCAiY2FtcHVzIikpIGlmICJzdWJfbW9kZSIgaW4gZGF0YSBlbHNlICJjYW1wdXMiCiAgICAgICAg
ICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAg
ICAgICAgICAgICAgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgMSBGUk9NIHVzZXJzIFdIRVJFIHVz
ZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKToKICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA5LCAi55So5oi35bey5a2Y5Zyo44CCIikKICAgICAgICAg
ICAgICAgIHNlbGYuX3F1aWV0X2NhbGwoCiAgICAgICAgICAgICAgICAgICAgY21kX2FkZCwKICAg
ICAgICAgICAgICAgICAgICBjb25uLAogICAgICAgICAgICAgICAgICAgIGFyZ3BhcnNlLk5hbWVz
cGFjZSgKICAgICAgICAgICAgICAgICAgICAgICAgdXNlcm5hbWU9dXNlcm5hbWUsCiAgICAgICAg
ICAgICAgICAgICAgICAgIHF1b3RhX2diPXN0cihxdW90YV9nYiksCiAgICAgICAgICAgICAgICAg
ICAgICAgIG5vdGU9bm90ZSwKICAgICAgICAgICAgICAgICAgICAgICAgZXhwaXJlc19hdD1leHBp
cmVzX2F0LAogICAgICAgICAgICAgICAgICAgICAgICBzdWJfbW9kZT1zdWJfbW9kZSwKICAgICAg
ICAgICAgICAgICAgICApLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICBzZWxmLl9zZW5k
X2pzb24oMjAxLCB7Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBy
ZXNvdXJjZSA9PSAiYXBpL3NlcnZlci1xdW90YSIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0gi
OgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgaGFzX3F1
b3RhID0gInF1b3RhX3RiIiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19yZXNldF9kYXkgPSAiYmls
bGluZ19yZXNldF9kYXkiIGluIGRhdGEKICAgICAgICAgICAgaGFzX2F1dG9fZGlzYWJsZSA9ICJh
dXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIgaW4gZGF0YQogICAgICAgICAgICBpZiBub3QgKGhhc19x
dW90YSBvciBoYXNfcmVzZXRfZGF5IG9yIGhhc19hdXRvX2Rpc2FibGUpOgogICAgICAgICAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4quacieaV
iOeahOacjeWKoeWZqOmFjemineaIlui0puWNleiuvue9ruWtl+auteOAgiIpCiAgICAgICAgICAg
IHF1b3RhX2J5dGVzOiBpbnQgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcXVvdGE6
CiAgICAgICAgICAgICAgICBxdW90YV90YiA9IGRhdGEuZ2V0KCJxdW90YV90YiIpCiAgICAgICAg
ICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX3RiLCBib29sKSBvciBub3QgaXNpbnN0YW5jZShx
dW90YV90YiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDAsICLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzl
jZXkvY3kuLogVELjgIIiKQogICAgICAgICAgICAgICAgcXVvdGFfYnl0ZXMgPSBwYXJzZV9zZXJ2
ZXJfcXVvdGFfdGIoc3RyKHF1b3RhX3RiKSkKICAgICAgICAgICAgcmVzZXRfZGF5OiBpbnQgfCBO
b25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcmVzZXRfZGF5OgogICAgICAgICAgICAgICAg
cmVzZXRfZGF5ID0gcGFyc2VfYmlsbGluZ19yZXNldF9kYXkoZGF0YS5nZXQoImJpbGxpbmdfcmVz
ZXRfZGF5IikpCiAgICAgICAgICAgIGF1dG9fZGlzYWJsZTogYm9vbCB8IE5vbmUgPSBOb25lCiAg
ICAgICAgICAgIGlmIGhhc19hdXRvX2Rpc2FibGU6CiAgICAgICAgICAgICAgICByYXdfYXV0byA9
IGRhdGEuZ2V0KCJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIpCiAgICAgICAgICAgICAgICBpZiBu
b3QgaXNpbnN0YW5jZShyYXdfYXV0bywgYm9vbCk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMCwgImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIOW/hemhu+aYr+W4
g+WwlOWAvOOAgiIpCiAgICAgICAgICAgICAgICBhdXRvX2Rpc2FibGUgPSByYXdfYXV0bwogICAg
ICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToK
ICAgICAgICAgICAgICAgIGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAgICAgICAgICAg
ICAgICAgIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90YShjb25uLCBxdW90YV9ieXRlcykKICAgICAg
ICAgICAgICAgIGlmIHJlc2V0X2RheSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBz
ZXRfYmlsbGluZ19yZXNldF9kYXkoY29ubiwgcmVzZXRfZGF5KQogICAgICAgICAgICAgICAgaWYg
YXV0b19kaXNhYmxlIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9hdXRvX2Rp
c2FibGVfb3Zlcl9xdW90YShjb25uLCBhdXRvX2Rpc2FibGUpCiAgICAgICAgICAgICAgICBpZiBh
dXRvX2Rpc2FibGUgaXMgVHJ1ZToKICAgICAgICAgICAgICAgICAgICBwb2xpY3lfY2hhbmdlZCwg
cmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgICAgICAg
ICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9y
dW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAg
ICAgICAgICAgICAgIGVsaWYgcXVvdGFfYnl0ZXMgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAg
ICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgICAgICBlbGlm
IHF1b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJz
Y3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBU
cnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIi
YXBpL3VzZXJzLyhbXi9dKykvcmVzZXQtY3JlZGVudGlhbHMiLCByZXNvdXJjZSkKICAgICAgICBp
ZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVx
dWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2Uu
dW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25u
ZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93
ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4i
XToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO9
5Zyo572R6aG15Lit6YeN572u566h55CG5ZGY5Yet5o2u44CCIikKICAgICAgICAgICAgICAgIGNv
bGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAg
ICAgICAgICAgICAgIG5ld190b2tlbiA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgICAgICAg
ICAgICAgbmV3X3Bhc3N3b3JkID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICAgICAgICAgICAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgdG9r
ZW49PywgcGFzc3dvcmQ9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAg
ICAgICAgIChuZXdfdG9rZW4sIG5ld19wYXNzd29yZCwgbm93X2lzbygpLCByb3dbImlkIl0pLAog
ICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgICAg
ICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgICAgICAgICAgdXBkYXRlZF9yb3cgPSBn
ZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIHN1YnNjcmlwdGlvbiA9IHVz
ZXJfbGluayh1cGRhdGVkX3JvdykKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJv
ayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAic3Vic2NyaXB0aW9uIjogc3Vic2NyaXB0
aW9ufSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIi
YXBpL3VzZXJzLyhbXi9dKykvZGlyZWN0LXJ1bGVzIiwgcmVzb3VyY2UpCiAgICAgICAgaWYgbWF0
Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICB1c2VybmFtZSA9IHVy
bGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAgICBkYXRhID0gc2Vs
Zi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgZ3JvdXBzID0gdmFsaWRhdGVfZGlyZWN0X3J1bGVf
Z3JvdXBzX2lucHV0KGRhdGEuZ2V0KCJncm91cHMiKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9h
ZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cg
PSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBkaXJlY3RfcnVsZV9n
cm91cHM9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAgIChq
c29uLmR1bXBzKGdyb3Vwcywgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwgbm93X2lzbygpLCByb3db
ImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQog
ICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAiZGly
ZWN0X3J1bGVfZ3JvdXBzIjogZ3JvdXBzfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1h
dGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvKHF1b3RhfHN0YXR1c3xwcm9m
aWxlKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBB
VENIIjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5n
cm91cCgxKSkKICAgICAgICAgICAgb3BlcmF0aW9uID0gbWF0Y2guZ3JvdXAoMikKICAgICAgICAg
ICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5f
Y29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2Vs
Zi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiBvcGVyYXRpb24g
PT0gInF1b3RhIjoKICAgICAgICAgICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90
YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkg
b3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAg
ICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/
hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2Vs
Zi5fcXVpZXRfY2FsbChjbWRfcXVvdGEsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFt
ZT11c2VybmFtZSwgcXVvdGFfZ2I9c3RyKHF1b3RhX2diKSkpCiAgICAgICAgICAgICAgICBlbGlm
IG9wZXJhdGlvbiA9PSAic3RhdHVzIjoKICAgICAgICAgICAgICAgICAgICBlbmFibGVkID0gZGF0
YS5nZXQoImVuYWJsZWQiKQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVu
YWJsZWQsIGJvb2wpOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNDAwLCAiZW5hYmxlZCDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAg
ICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWcqOe9kemhteS4reWBnOeUqOeuoeeQhuWRmOOAgiIp
CiAgICAgICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfdG9nZ2xlLCBjb25uLCBh
cmdwYXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9dXNlcm5hbWUpLCBlbmFibGVkKQogICAgICAgICAg
ICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICB1cGRhdGVzOiBkaWN0W3N0ciwgb2JqZWN0
XSA9IHt9CiAgICAgICAgICAgICAgICAgICAgaWYgInF1b3RhX2diIiBpbiBkYXRhOgogICAgICAg
ICAgICAgICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAg
ICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2lu
c3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAg
ICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv
5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRl
c1sicXVvdGFfYnl0ZXMiXSA9IHBhcnNlX3F1b3RhX2diKHN0cihxdW90YV9nYikpCiAgICAgICAg
ICAgICAgICAgICAgaWYgIm5vdGUiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgIHVw
ZGF0ZXNbIm5vdGUiXSA9IHBhcnNlX25vdGUoZGF0YS5nZXQoIm5vdGUiKSkKICAgICAgICAgICAg
ICAgICAgICBpZiAiZXhwaXJlc19hdCIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAg
dXBkYXRlc1siZXhwaXJlc19hdCJdID0gIiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgcGFyc2Vf
ZXhwaXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19hdCIpKQogICAgICAgICAgICAgICAgICAgIGlm
ICJzdWJfbW9kZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sic3Vi
X21vZGUiXSA9IHBhcnNlX3N1Yl9tb2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIpKQogICAgICAgICAg
ICAgICAgICAgIGlmIG5vdCB1cGRhdGVzOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b5LiA5Liq6KaB5L+u5pS555qE55So
5oi35bGe5oCn44CCIikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJl
bmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgdXBk
YXRlc1sidXBkYXRlZF9hdCJdID0gbm93X2lzbygpCiAgICAgICAgICAgICAgICAgICAgYXNzaWdu
bWVudHMgPSAiLCAiLmpvaW4oZiJ7Y29sfT0/IiBmb3IgY29sIGluIHVwZGF0ZXMpCiAgICAgICAg
ICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICAgICBmIlVQREFU
RSB1c2VycyBTRVQge2Fzc2lnbm1lbnRzfSBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAg
ICAgICAgKCp1cGRhdGVzLnZhbHVlcygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgICAg
ICkKICAgICAgICAgICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICAgICAg
dXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgICAgIHJl
Y292ZXJlZCA9IG1heWJlX3JlY292ZXJfdXNlcihjb25uLCB1cGRhdGVkKQogICAgICAgICAgICAg
ICAgICAgIGlmIHJlY292ZXJlZDoKICAgICAgICAgICAgICAgICAgICAgICAgYXBwbHlfcnVudGlt
ZShjb25uKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAg
IHBvbGljeV9jaGFuZ2VkLCByZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGljaWVzKGNv
bm4pCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAg
ICAgICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92
ZWRfcG9ydHMgb3IgTm9uZSkKICAgICAgICAgICAgICAgICAgICAgICAgZWxpZiBhbnkoayBpbiB1
cGRhdGVzIGZvciBrIGluICgicXVvdGFfYnl0ZXMiLCAiZXhwaXJlc19hdCIsICJzdWJfbW9kZSIp
KToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4p
CiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAg
ICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9d
KykiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJERUxF
VEUiOgogICAgICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAgICAg
ICB1c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAg
ICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAg
ICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAg
ICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDMsICLkuI3og73liKDpmaTlvZPliY3nrqHnkIblkZjjgIIiKQogICAg
ICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfZGVsZXRlLCBjb25uLCBhcmdwYXJzZS5O
YW1lc3BhY2UodXNlcm5hbWU9dXNlcm5hbWUsIHllcz1UcnVlKSkKICAgICAgICAgICAgc2VsZi5f
c2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAg
cmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWcqOOAgiIp
CgogICAgZGVmIF9oYW5kbGUoc2VsZikgLT4gTm9uZToKICAgICAgICBfcmVsb2FkX2xvY2FsLmRl
ZmVyID0gVHJ1ZQogICAgICAgIF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IEZhbHNlCiAgICAgICAg
dHJ5OgogICAgICAgICAgICBzZWxmLl9kaXNwYXRjaCgpCiAgICAgICAgZXhjZXB0IFdlYlJlcXVl
c3RFcnJvciBhcyBleGM6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKGV4Yy5zdGF0dXMsIHN0cihl
eGMpKQogICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBzZWxm
Ll9lcnJvcig0MDAsIHN0cihleGMpKQogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwgc3FsaXRlMy5F
cnJvciwgc3VicHJvY2Vzcy5TdWJwcm9jZXNzRXJyb3IpOgogICAgICAgICAgICBzZWxmLl9lcnJv
cig1MDAsICLmnI3liqHlmajlpITnkIbor7fmsYLlpLHotKXjgILor7fmn6XnnIsgc2ItdXNlci13
ZWIg5pyN5Yqh5pel5b+X44CCIikKICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICBwZW5kaW5n
ID0gYm9vbChnZXRhdHRyKF9yZWxvYWRfbG9jYWwsICJwZW5kaW5nIiwgRmFsc2UpKQogICAgICAg
ICAgICBfcmVsb2FkX2xvY2FsLmRlZmVyID0gRmFsc2UKICAgICAgICAgICAgX3JlbG9hZF9sb2Nh
bC5wZW5kaW5nID0gRmFsc2UKICAgICAgICAgICAgaWYgcGVuZGluZzoKICAgICAgICAgICAgICAg
IHNjaGVkdWxlX2RlZmVycmVkX3NpbmdfYm94X3JlbG9hZCgpCgogICAgZG9fR0VUID0gX2hhbmRs
ZQogICAgZG9fUE9TVCA9IF9oYW5kbGUKICAgIGRvX1BVVCA9IF9oYW5kbGUKICAgIGRvX1BBVENI
ID0gX2hhbmRsZQogICAgZG9fREVMRVRFID0gX2hhbmRsZQoKCmRlZiBjcmVhdGVfd2ViX3NlcnZl
cihwb3J0OiBpbnQgPSBXRUJfUE9SVCwgaG9zdDogc3RyID0gV0VCX0hPU1QpIC0+IFNiVXNlcldl
YlNlcnZlcjoKICAgIHJldHVybiBTYlVzZXJXZWJTZXJ2ZXIoKGhvc3QsIHBvcnQpLCBBZG1pbldl
YkhhbmRsZXIpCgoKZGVmIGNtZF93ZWIoYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25l
OgogICAgaWYgbm90IDEgPD0gYXJncy5wb3J0IDw9IDY1NTM1OgogICAgICAgIHJhaXNlIE1hbmFn
ZXJFcnJvcigi572R6aG15pyN5Yqh56uv5Y+j5b+F6aG75ZyoIDEtNjU1MzUg5LmL6Ze044CCIikK
ICAgIGlmIG5vdCBBRE1JTl9QQUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgIHJhaXNlIE1hbmFn
ZXJFcnJvcihmIueuoeeQhuWRmOmhtemdouaWh+S7tuS4jeWtmOWcqO+8mntBRE1JTl9QQUdFX1BB
VEh9IikKICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSk6CiAgICAgICAgcGFz
cwogICAgc2VydmVyID0gY3JlYXRlX3dlYl9zZXJ2ZXIoYXJncy5wb3J0KQogICAgcHJpbnQoZiLn
rqHnkIblkZjnvZHpobXmnI3liqHmraPlnKjnm5HlkKwge1dFQl9IT1NUfTp7YXJncy5wb3J0fSIs
IGZsdXNoPVRydWUpCiAgICB0cnk6CiAgICAgICAgc2VydmVyLnNlcnZlX2ZvcmV2ZXIocG9sbF9p
bnRlcnZhbD0wLjUpCiAgICBleGNlcHQgS2V5Ym9hcmRJbnRlcnJ1cHQ6CiAgICAgICAgcGFzcwog
ICAgZmluYWxseToKICAgICAgICBzZXJ2ZXIuc2VydmVyX2Nsb3NlKCkKCgpkZWYgYnVpbGRfcGFy
c2VyKCkgLT4gYXJncGFyc2UuQXJndW1lbnRQYXJzZXI6CiAgICBwYXJzZXIgPSBhcmdwYXJzZS5B
cmd1bWVudFBhcnNlcihwcm9nPSJzYi11c2VyIiwgZGVzY3JpcHRpb249InNpbmctYm94IEh5c3Rl
cmlhMi9UVUlDIOWkmueUqOaIt+S4jua1gemHj+euoeeQhiIpCiAgICBzdWIgPSBwYXJzZXIuYWRk
X3N1YnBhcnNlcnMoZGVzdD0iY29tbWFuZCIsIHJlcXVpcmVkPVRydWUpCiAgICBzdWIuYWRkX3Bh
cnNlcigiaW5pdCIsIGhlbHA9IuWIneWni+WMluaVsOaNruW6k+S4juiuoeaVsOinhOWImSIpCiAg
ICBhZGQgPSBzdWIuYWRkX3BhcnNlcigiYWRkIiwgaGVscD0i5Yib5bu655So5oi377yb56ys5LiA
5Liq55So5oi36Ieq5Yqo5oiQ5Li6566h55CG5ZGYIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInVz
ZXJuYW1lIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInF1b3RhX2diIiwgaGVscD0i5rWB6YeP6aKd
5bqm77yM5Y2V5L2NIEdC77ybMCDooajnpLrkuI3pmZDph48iKQogICAgc3ViLmFkZF9wYXJzZXIo
Imxpc3QiLCBoZWxwPSLliJflh7rlhajpg6jnlKjmiLflkozmgLvmtYHph48iKQogICAgc2hvdyA9
IHN1Yi5hZGRfcGFyc2VyKCJzaG93IiwgaGVscD0i5p+l55yL55So5oi344CB5a+G56CB5ZKM6K6i
6ZiFIFVSTCIpCiAgICBzaG93LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgcXVvdGEgPSBz
dWIuYWRkX3BhcnNlcigicXVvdGEiLCBoZWxwPSLkv67mlLnnlKjmiLfmtYHph4/pop3luqYiKQog
ICAgcXVvdGEuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQo
InF1b3RhX2diIikKICAgIHJlc2V0ID0gc3ViLmFkZF9wYXJzZXIoInJlc2V0IiwgaGVscD0i5riF
6Zu255So5oi357Sv6K6h5rWB6YePIikKICAgIHJlc2V0LmFkZF9hcmd1bWVudCgidXNlcm5hbWUi
KQogICAgZW5hYmxlID0gc3ViLmFkZF9wYXJzZXIoImVuYWJsZSIsIGhlbHA9IuWQr+eUqOeUqOaI
tyIpCiAgICBlbmFibGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkaXNhYmxlID0gc3Vi
LmFkZF9wYXJzZXIoImRpc2FibGUiLCBoZWxwPSLlgZznlKjnlKjmiLciKQogICAgZGlzYWJsZS5h
ZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGRlbGV0ZSA9IHN1Yi5hZGRfcGFyc2VyKCJkZWxl
dGUiLCBoZWxwPSLliKDpmaTnlKjmiLciKQogICAgZGVsZXRlLmFkZF9hcmd1bWVudCgidXNlcm5h
bWUiKQogICAgZGVsZXRlLmFkZF9hcmd1bWVudCgiLS15ZXMiLCBhY3Rpb249InN0b3JlX3RydWUi
KQogICAgcm90YXRlX3Rva2VuID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS10b2tlbiIsIGhlbHA9
Iui9ruaNouiuoumYhSBVUkwiKQogICAgcm90YXRlX3Rva2VuLmFkZF9hcmd1bWVudCgidXNlcm5h
bWUiKQogICAgcm90YXRlX3Bhc3N3b3JkID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS1wYXNzd29y
ZCIsIGhlbHA9Iui9ruaNoiBIeXN0ZXJpYTIvVFVJQyDlr4bnoIEiKQogICAgcm90YXRlX3Bhc3N3
b3JkLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgc3ViLmFkZF9wYXJzZXIoImNvbGxlY3Qi
LCBoZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoImNsZWFudXAiLCBo
ZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoInJlbmRlciIsIGhlbHA9
IumHjeW7uuWFqOmDqOeUqOaIt+mFjee9riIpCiAgICBzdWIuYWRkX3BhcnNlcigibG9naW4tdXJs
IiwgaGVscD0i55Sf5oiQIDUg5YiG6ZKf5pyJ5pWI55qE5LiA5qyh5oCn566h55CG5ZGY572R6aG1
55m75b2V6ZO+5o6lIikKICAgIHdlYiA9IHN1Yi5hZGRfcGFyc2VyKCJ3ZWIiLCBoZWxwPSLov5Do
oYzku4XpmZDmnKzmnLrorr/pl67nmoTnrqHnkIblkZjnvZHpobXlkI7nq68iKQogICAgd2ViLmFk
ZF9hcmd1bWVudCgiLS1wb3J0IiwgdHlwZT1pbnQsIGRlZmF1bHQ9V0VCX1BPUlQpCiAgICByZXR1
cm4gcGFyc2VyCgoKZGVmIG1haW4oKSAtPiBpbnQ6CiAgICBvcy51bWFzaygwbzA3NykKICAgIHBh
cnNlciA9IGJ1aWxkX3BhcnNlcigpCiAgICBhcmdzID0gcGFyc2VyLnBhcnNlX2FyZ3MoKQogICAg
dHJ5OgogICAgICAgIGlmIGFyZ3MuY29tbWFuZCA9PSAid2ViIjoKICAgICAgICAgICAgY21kX3dl
YihhcmdzKQogICAgICAgICAgICByZXR1cm4gMAogICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6
CiAgICAgICAgICAgIHdpdGggY29ubmVjdCgpIGFzIGNvbm46CiAgICAgICAgICAgICAgICBoYW5k
bGVycyA9IHsKICAgICAgICAgICAgICAgICAgICAiaW5pdCI6IGNtZF9pbml0LAogICAgICAgICAg
ICAgICAgICAgICJhZGQiOiBjbWRfYWRkLAogICAgICAgICAgICAgICAgICAgICJsaXN0IjogY21k
X2xpc3QsCiAgICAgICAgICAgICAgICAgICAgInNob3ciOiBjbWRfc2hvdywKICAgICAgICAgICAg
ICAgICAgICAicXVvdGEiOiBjbWRfcXVvdGEsCiAgICAgICAgICAgICAgICAgICAgInJlc2V0Ijog
Y21kX3Jlc2V0LAogICAgICAgICAgICAgICAgICAgICJlbmFibGUiOiBsYW1iZGEgYywgYTogY21k
X3RvZ2dsZShjLCBhLCBUcnVlKSwKICAgICAgICAgICAgICAgICAgICAiZGlzYWJsZSI6IGxhbWJk
YSBjLCBhOiBjbWRfdG9nZ2xlKGMsIGEsIEZhbHNlKSwKICAgICAgICAgICAgICAgICAgICAiZGVs
ZXRlIjogY21kX2RlbGV0ZSwKICAgICAgICAgICAgICAgICAgICAicm90YXRlLXRva2VuIjogbGFt
YmRhIGMsIGE6IGNtZF9yb3RhdGUoYywgYSwgInRva2VuIiksCiAgICAgICAgICAgICAgICAgICAg
InJvdGF0ZS1wYXNzd29yZCI6IGxhbWJkYSBjLCBhOiBjbWRfcm90YXRlKGMsIGEsICJwYXNzd29y
ZCIpLAogICAgICAgICAgICAgICAgICAgICJjb2xsZWN0IjogY21kX2NvbGxlY3QsCiAgICAgICAg
ICAgICAgICAgICAgImNsZWFudXAiOiBjbWRfY2xlYW51cCwKICAgICAgICAgICAgICAgICAgICAi
cmVuZGVyIjogY21kX3JlbmRlciwKICAgICAgICAgICAgICAgICAgICAibG9naW4tdXJsIjogY21k
X2xvZ2luX3VybCwKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGhhbmRsZXJzW2Fy
Z3MuY29tbWFuZF0oY29ubiwgYXJncykKICAgICAgICByZXR1cm4gMAogICAgZXhjZXB0IChNYW5h
Z2VyRXJyb3IsIE9TRXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vy
cm9yKSBhcyBleGM6CiAgICAgICAgcHJpbnQoZiLplJnor6/vvJp7ZXhjfSIsIGZpbGU9c3lzLnN0
ZGVycikKICAgICAgICByZXR1cm4gMQoKCmlmIF9fbmFtZV9fID09ICJfX21haW5fXyI6CiAgICBy
YWlzZSBTeXN0ZW1FeGl0KG1haW4oKSkK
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
ZGFzaGVkOyB9CiAgICAuZHItZ2xvYmFsLWNoZWNrIHsKICAgICAgcGFkZGluZzogMTFweCAxM3B4
OyBib3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAg
ICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0
aW9uOiBjb2x1bW47IGdhcDogOHB4OwogICAgfQogICAgLmRyLWdsb2JhbC1yb3cgeyBkaXNwbGF5
OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdl
ZW47IGdhcDogOHB4OyB9CiAgICAuZHItZ2xvYmFsLXN0YXRzIHsgZGlzcGxheTogZmxleDsgYWxp
Z24taXRlbXM6IGNlbnRlcjsgZ2FwOiA2cHg7IGZsZXgtd3JhcDogd3JhcDsgZm9udC1zaXplOiAx
MXB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAuZHItYmF0Y2gt
YmFyIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1j
b250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7IGZsZXgtd3JhcDogd3JhcDsKICAgICAg
cGFkZGluZzogOXB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRlcjogMXB4IHNvbGlk
IHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOwogICAgfQogICAgLmRy
LWJhdGNoLXN0YXRzIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA4
cHg7IGZsZXgtd3JhcDogd3JhcDsgZm9udC1zaXplOiAxMnB4OyBmb250LXZhcmlhbnQtbnVtZXJp
YzogdGFidWxhci1udW1zOyB9CiAgICAuZHItc3RhdC1vayB7IGNvbG9yOiB2YXIoLS1nb29kKTsg
Zm9udC13ZWlnaHQ6IDY1MDsgfQogICAgLmRyLXN0YXQtZmFpbCB7IGNvbG9yOiB2YXIoLS1kYW5n
ZXIpOyBmb250LXdlaWdodDogNjUwOyB9CiAgICAuZHItc3RhdHVzIHsKICAgICAgZGlzcGxheTog
aW5saW5lLWZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyBmbGV4OiAwIDAgYXV0
bzsKICAgICAgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNjUwOyBmb250LXZhcmlhbnQt
bnVtZXJpYzogdGFidWxhci1udW1zOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgLmRy
LW1hcmstb2sgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRl
cjsgd2lkdGg6IDE3cHg7IGhlaWdodDogMTdweDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1nb29kLXNvZnQpOyBjb2xvcjogdmFyKC0tZ29vZCk7IGZvbnQtc2l6
ZTogMTFweDsgbGluZS1oZWlnaHQ6IDE7CiAgICB9CiAgICAuZHItbWFyay1mYWlsIHsKICAgICAg
ZGlzcGxheTogaW5saW5lLWdyaWQ7IHBsYWNlLWl0ZW1zOiBjZW50ZXI7IHdpZHRoOiAxN3B4OyBo
ZWlnaHQ6IDE3cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0t
ZGFuZ2VyLXNvZnQpOyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgZm9udC1zaXplOiAxMXB4OyBsaW5l
LWhlaWdodDogMTsKICAgIH0KICAgIC5kci1sYXQgeyBwYWRkaW5nOiAxcHggNnB4OyBib3JkZXIt
cmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA2MDA7IGZvbnQtdmFy
aWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC5kci1sYXQuZmFzdCB7IGJhY2tncm91
bmQ6IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAgLmRyLWxhdC5t
aWQgeyBiYWNrZ3JvdW5kOiB2YXIoLS13YXJuLXNvZnQpOyBjb2xvcjogdmFyKC0td2Fybik7IH0K
ICAgIC5kci1sYXQuc2xvdyB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0KTsgY29sb3I6
IHZhcigtLWRhbmdlcik7IH0KICAgIC5kci1taW5pLXNwaW4gewogICAgICBkaXNwbGF5OiBpbmxp
bmUtYmxvY2s7IHdpZHRoOiAxM3B4OyBoZWlnaHQ6IDEzcHg7IGJvcmRlci1yYWRpdXM6IDUwJTsK
ICAgICAgYm9yZGVyOiAycHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci10b3AtY29sb3I6IHZh
cigtLWFjY2VudCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNTcGluIC43cyBsaW5lYXIgaW5maW5p
dGU7IHZlcnRpY2FsLWFsaWduOiBtaWRkbGU7CiAgICB9CiAgICAuaW1wLWJveCB7IHBhZGRpbmc6
IDlweCAxMXB4OyBib3JkZXItcmFkaXVzOiAxMHB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNl
LTIpOyBmb250LXNpemU6IDEycHg7IH0KCiAgICBAbWVkaWEgKG1heC13aWR0aDogOTIwcHgpIHsK
ICAgICAgLnRvcGJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyBqdXN0aWZ5LWl0ZW1z
OiBzdGFydDsgfQogICAgICAucGlsbC1uYXYgeyBvcmRlcjogMzsgfQogICAgICAudG9wLXJpZ2h0
IHsgcG9zaXRpb246IGFic29sdXRlOyB0b3A6IDIwcHg7IHJpZ2h0OiAyNHB4OyB9CiAgICAgIC5v
dmVydmlldy1ncmlkLCAudXNlci1jYXJkcywgLnBsYWNlaG9sZGVyLWdyaWQsIC5ydWxlcy1zcGxp
dCwgLnNpdGUtbGlzdCB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC5ydWxl
cy1uYXYgeyBib3JkZXItcmlnaHQ6IDA7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1s
aW5lKTsgfQogICAgICAuYWRkLWJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAg
ICAgIC51LXN0YXRzIHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAs
IDFmcikpOyB9CiAgICB9CiAgPC9zdHlsZT4KPC9oZWFkPgo8Ym9keT4KICA8ZGl2IGNsYXNzPSJz
aGVsbCI+CiAgICA8aGVhZGVyIGNsYXNzPSJ0b3BiYXIiPgogICAgICA8ZGl2IGNsYXNzPSJicmFu
ZCI+CiAgICAgICAgPHNwYW4gY2xhc3M9ImJyYW5kLWRvdCIgaWQ9ImNvbm4tZG90IiBhcmlhLWhp
ZGRlbj0idHJ1ZSI+PC9zcGFuPgogICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAg
ICAgICAgIDxkaXYgY2xhc3M9ImJyYW5kLXRpdGxlIj7mtYHph4/nrqHnkIbmjqfliLblj7A8L2Rp
dj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImJyYW5kLXN1YiI+PHNwYW4gaWQ9ImFkbWluLW5hbWUi
PueuoeeQhuWRmOmqjOivgeS4rTwvc3Bhbj4gwrcgPHNwYW4gaWQ9InVwZGF0ZWQiPuato+WcqOi/
nuaOpTwvc3Bhbj48L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8bmF2
IGNsYXNzPSJwaWxsLW5hdiIgYXJpYS1sYWJlbD0i5Li75a+86IiqIj4KICAgICAgICA8YnV0dG9u
IGNsYXNzPSJwaWxsLXRhYiBhY3RpdmUiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9Im1haW4iPuaA
u+iniOS4jueUqOaItzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9InBpbGwtdGFiIiB0
eXBlPSJidXR0b24iIGRhdGEtdGFiPSJydWxlcyI+55u06L+e6KeE5YiZPC9idXR0b24+CiAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0icGlsbC10YWIiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9InNldHRp
bmdzIj7otKbljZXkuI7orr7nva48L2J1dHRvbj4KICAgICAgPC9uYXY+CgogICAgICA8ZGl2IGNs
YXNzPSJ0b3AtcmlnaHQiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBpZD0idGhlbWUtYnRuIiBhcmlhLWxhYmVsPSLliIfmjaLmt7HmtYXoibLkuLvpopgiPua3
seiJsjwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9u
IiBpZD0ibG9nb3V0LWJ0biIgdGl0bGU9IumAgOWHuuW9k+WJjea1j+iniOWZqOeZu+W9leS8muiv
nSI+6YCA5Ye6PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9oZWFkZXI+CgogICAgPGRpdiBj
bGFzcz0iZXJyb3ItcGFuZWwiIGlkPSJlcnJvci1wYW5lbCIgcm9sZT0iYWxlcnQiPjwvZGl2PgoK
ICAgIDwhLS0gVEFCIDE6IE9WRVJWSUVXICsgVVNFUlMgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0i
dmlldyBhY3RpdmUiIGlkPSJ0YWItbWFpbiI+CiAgICAgIDxkaXYgY2xhc3M9Im92ZXJ2aWV3LWdy
aWQiPgogICAgICAgIDwhLS0gVG9wLUxlZnQ6IExpdmUgU3BlZWQgKyA2MHMgV2F2ZWZvcm0gLS0+
CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuWFqOacjeWunuaX
tue9kemAnyI+CiAgICAgICAgICA8ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVs
Ij4KICAgICAgICAgICAgICA8c3Bhbj7lhajmnI3lrp7ml7bnvZHpgJ/vvIjov5EgNjAg56eS77yJ
PC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSBnb29kIiBpZD0iYWN0aXZl
LXVzZXJzLWJhZGdlIj7liqDovb3kuK08L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ2LWJpZyIgaWQ9ImxpdmUtc3BlZWQiPuKAlDwvZGl2PgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9IndhdmUtbWV0YSI+5YWo5L2T55So5oi35LiK5Lyg
5LiO5LiL6L295ZCI6K6hIMK3IOavj+enkuWIt+aWsDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICA8c3ZnIGlkPSJtaW5pLXdhdmUiIHZpZXdCb3g9IjAgMCA0ODAgNTgiIHdpZHRoPSIx
MDAlIiBoZWlnaHQ9IjU4IiBwcmVzZXJ2ZUFzcGVjdFJhdGlvPSJub25lIiBhcmlhLWxhYmVsPSLo
v5EgNjAg56eS572R6YCf5rOi5b2iIj48L3N2Zz4KICAgICAgICA8L2FydGljbGU+CgogICAgICAg
IDwhLS0gVG9wLVJpZ2h0OiAzMC1kYXkgRGFpbHkgVHJhZmZpYyBUcmVuZCAoNjBzIHBvbGxpbmcg
dmlhIEdFVCBhcGkvaGlzdG9yeSkgLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQi
IGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnmtYHph4/otovlir8iPgogICAgICAgICAgPGRpdiBjbGFz
cz0idi1sYWJlbCIgc3R5bGU9ImZsZXgtd3JhcDp3cmFwIj4KICAgICAgICAgICAgPGRpdiBzdHls
ZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICAgICAg
ICA8c3Bhbj7ov5EgMzAg5aSp5rWB6YeP6LaL5Yq/PC9zcGFuPgogICAgICAgICAgICAgIDxzcGFu
IGNsYXNzPSJiYWRnZSBhY2NlbnQiIGlkPSJoaXN0LXRvdGFsLWJhZGdlIj7lkIjorqEg4oCUPC9z
cGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC1oZWFk
LXJpZ2h0Ij4KICAgICAgICAgICAgICA8c2VsZWN0IGNsYXNzPSJoaXN0LXNlbGVjdCIgaWQ9Imhp
c3QtdXNlci1zZWxlY3QiIGFyaWEtbGFiZWw9Iuetm+mAieWOhuWPsua1gemHj+eUqOaItyI+CiAg
ICAgICAgICAgICAgICA8b3B0aW9uIHZhbHVlPSIiPuWFqOacjeaAu+iuoTwvb3B0aW9uPgogICAg
ICAgICAgICAgIDwvc2VsZWN0PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC13cmFwIiBpZD0iaGlzdC13cmFwIj4KICAgICAgICAg
ICAgPHN2ZyBjbGFzcz0iaGlzdC1zdmciIGlkPSJoaXN0LXN2ZyIgdmlld0JveD0iMCAwIDQ4MCAx
MTIiIHByZXNlcnZlQXNwZWN0UmF0aW89Im5vbmUiIGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnmr4/m
l6XmtYHph4/mn7Hnirblm74iPjwvc3ZnPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJoaXN0LXRv
b2x0aXAiIGlkPSJoaXN0LXRvb2x0aXAiIHJvbGU9InRvb2x0aXAiPjwvZGl2PgogICAgICAgICAg
PC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIEJvdHRvbS1MZWZ0OiBTZXJ2
ZXIgTW9udGhseSBRdW90YSAoRG9udXQgUmluZyArIDQtcm93IEtWKSAtLT4KICAgICAgICA8YXJ0
aWNsZSBjbGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJlbD0i5pyN5Yqh5Zmo5pyI5rWB6YeP6YWN6aKd
Ij4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICA8c3BhbiBpZD0i
c2VydmVyLXF1b3RhLXRpdGxlIiBzdHlsZT0iZm9udC13ZWlnaHQ6NjAwO2NvbG9yOnZhcigtLXRl
eHQpIj7mnI3liqHlmajmnIjmtYHph4/phY3pop08L3NwYW4+CiAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImJ0biBsaW5rLWJ0biIgdHlwZT0iYnV0dG9uIiBpZD0iZ290by1zZXR0aW5ncy1idG4i
IHRpdGxlPSLngrnlh7vliY3lvoDotKbljZXkuI7orr7nva4iPuWJqeS9mSDigJQg5aSp6YeN572u
PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLWJv
ZHkiPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkb251dC13cmFwIj4KICAgICAgICAgICAgICA8
c3ZnIGNsYXNzPSJkb251dC1zdmciIHZpZXdCb3g9IjAgMCAxMjAgMTIwIiBhcmlhLWhpZGRlbj0i
dHJ1ZSI+CiAgICAgICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC10cmFjayIgY3g9IjYw
IiBjeT0iNjAiIHI9IjQ4Ii8+CiAgICAgICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC1h
cmMiIGlkPSJzZXJ2ZXItcXVvdGEtcmluZyIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4IiB0cmFuc2Zv
cm09InJvdGF0ZSgtOTAgNjAgNjApIiBzdHJva2UtZGFzaGFycmF5PSIzMDEuNTkiIHN0cm9rZS1k
YXNob2Zmc2V0PSIzMDEuNTkiIHN0eWxlPSJvcGFjaXR5OjAiLz4KICAgICAgICAgICAgICA8L3N2
Zz4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJkb251dC1jZW50ZXIiPgogICAgICAgICAgICAg
ICAgPHN0cm9uZyBjbGFzcz0iZG9udXQtcGN0IiBpZD0ic2VydmVyLXF1b3RhLXBjdCI+4oCUPC9z
dHJvbmc+CiAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0iZG9udXQtc3ViIj7lt7LmtojogJc8
L3NwYW4+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJxdW90YS1rdiI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEt
cm93Ij48c3Bhbj7mnIjmgLvph4/kuIrpmZA8L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXF1b3Rh
Ij7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ci
PjxzcGFuPuacrOaciOW3sueUqDwvc3Bhbj48c3Ryb25nIGlkPSJ0b3RhbC11c2VkIj7igJQ8L3N0
cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuS4
iuS8oCAvIOS4i+i9vTwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItdXBkb3duIj7igJQ8L3N0cm9u
Zz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuW9k+WJ
jeWJqeS9mTwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItcmVtYWluaW5nIiBjbGFzcz0iZ29vZCI+
4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAg
ICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIEJvdHRvbS1SaWdodDogU2VydmVyIEhlYWx0
aCAvIHNpbmctYm94IFN0YXR1cyAoNXMgaW5kZXBlbmRlbnQgcG9sbGluZykgLS0+CiAgICAgICAg
PGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuacjeWKoeWZqOWBpeW6t+S4jiBz
aW5nLWJveCDnirbmgIEiPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAg
ICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+
CiAgICAgICAgICAgICAgPHNwYW4+c2luZy1ib3gg5pyN5YqhPC9zcGFuPgogICAgICAgICAgICAg
IDxzcGFuIGNsYXNzPSJiYWRnZSIgaWQ9InN5cy1zdGF0dXMtYmFkZ2UiPuajgOa1i+S4rTwvc3Bh
bj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGlkPSJzeXMtdXB0aW1lIj7i
gJQ8L3NwYW4+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1ncmlk
Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3lzLXBpbGwiPjxzcGFuPkNQVTwvc3Bhbj48c3Ry
b25nIGlkPSJzeXMtY3B1LXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxp
IGlkPSJzeXMtY3B1LWJhciIgc3R5bGU9IndpZHRoOjAlIj48L2k+PC9kaXY+PC9kaXY+CiAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InN5cy1waWxsIj48c3Bhbj7lhoXlrZg8L3NwYW4+PHN0cm9uZyBp
ZD0ic3lzLW1lbS12YWwiPuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0i
c3lzLW1lbS1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzeXMtcGlsbCI+PHNwYW4+56OB55uYPC9zcGFuPjxzdHJvbmcgaWQ9InN5
cy1kaXNrLXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMt
ZGlzay1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgPC9k
aXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9InN5cy1kZXRhaWwiPuato+WcqOmH
h+mbhuacjeWKoeWZqOWBpeW6t+eKtuaAge+8iOavjyA1IOenkuWIt+aWsO+8ieKApjwvZGl2Pgog
ICAgICAgIDwvYXJ0aWNsZT4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJzZWMtaGVh
ZCI+CiAgICAgICAgPGRpdj4KICAgICAgICAgIDxoMiBpZD0idXNlcnMtdGl0bGUiPueUqOaIt+S4
jumineW6pu+8iOKAlO+8iTwvaDI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+SHlzdGVy
aWEyIOS4jiBUVUlDIOa1gemHj+WQiOW5tue7n+iuoe+8m+mineW6piAwIEdCIOihqOekuuS4jemZ
kOmHj++8iOWFseS6q+acjeWKoeWZqOaciOa1gemHj++8iTwvZGl2PgogICAgICAgIDwvZGl2Pgog
ICAgICAgIDxkaXYgY2xhc3M9InNlYy1hY3Rpb25zIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNl
ZyIgcm9sZT0iZ3JvdXAiIGFyaWEtbGFiZWw9IueUqOaIt+WIl+ihqOinhuWbvuWIh+aNoiI+CiAg
ICAgICAgICAgIDxidXR0b24gdHlwZT0iYnV0dG9uIiBjbGFzcz0iYWN0aXZlIiBpZD0ibW9kZS1j
YXJkIj7ljaHniYfop4blm748L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBlPSJidXR0
b24iIGlkPSJtb2RlLXRhYmxlIj7ooajmoLzop4blm748L2J1dHRvbj4KICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIg
aWQ9ImFkZC11c2VyLWJ0biI+77yLIOaWsOW7uueUqOaItzwvYnV0dG9uPgogICAgICAgIDwvZGl2
PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InVzZXItY2FyZHMiIGlkPSJjYXJkcy1i
b3giPgogICAgICAgIDxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEg
LyAtMSI+5q2j5Zyo6K+75Y+W55So5oi35pWw5o2u4oCmPC9kaXY+CiAgICAgIDwvZGl2PgoKICAg
ICAgPGRpdiBjbGFzcz0idGFibGUtd3JhcCIgaWQ9InRhYmxlLWJveCIgc3R5bGU9ImRpc3BsYXk6
bm9uZSI+CiAgICAgICAgPHRhYmxlIGFyaWEtbGFiZWw9IueUqOaIt+a1gemHj+WSjOmZkOminSI+
CiAgICAgICAgICA8dGhlYWQ+CiAgICAgICAgICAgIDx0cj4KICAgICAgICAgICAgICA8dGg+55So
5oi3PC90aD4KICAgICAgICAgICAgICA8dGg+54q25oCBPC90aD4KICAgICAgICAgICAgICA8dGg+
5o6l5YWl5pa55byPPC90aD4KICAgICAgICAgICAgICA8dGg+5aSH5rOoL+WIsOacny/mqKHlvI88
L3RoPgogICAgICAgICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35LiK5Lyg5LiO5LiL6L295ZCI
6K6hIj7lrp7ml7bpgJ/luqY8L3RoPgogICAgICAgICAgICAgIDx0aD7kuIrkvKAgLyDkuIvovb08
L3RoPgogICAgICAgICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35pys5ZGo5pyf5LiK5Lyg5LiO
5LiL6L295LmL5ZKMIj7kuKrkurrlt7LnlKg8L3RoPgogICAgICAgICAgICAgIDx0aD7mgLvmtYHp
h488L3RoPgogICAgICAgICAgICAgIDx0aCBzdHlsZT0idGV4dC1hbGlnbjpyaWdodCI+566h55CG
PC90aD4KICAgICAgICAgICAgPC90cj4KICAgICAgICAgIDwvdGhlYWQ+CiAgICAgICAgICA8dGJv
ZHkgaWQ9InRhYmxlLWJvZHkiPgogICAgICAgICAgICA8dHI+PHRkIGNvbHNwYW49IjkiIHN0eWxl
PSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7mraPl
nKjor7vlj5bnlKjmiLfmlbDmja7igKY8L3RkPjwvdHI+CiAgICAgICAgICA8L3Rib2R5PgogICAg
ICAgIDwvdGFibGU+CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDI6
IERJUkVDVCBSVUxFUyAoTEVGVC1SSUdIVCBTUExJVCkgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0i
dmlldyIgaWQ9InRhYi1ydWxlcyI+CiAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWhlYWQiPgogICAg
ICAgIDxkaXY+CiAgICAgICAgICA8aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxOHB4Ij7o
rrrmloflupPkuI7moKHlm63nvZHnm7Tov57op4TliJk8L2gyPgogICAgICAgICAgPGRpdiBjbGFz
cz0idi1zdWIiIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+6KeE5YiZ55u05o6l5YaF6IGU6L+b55So
5oi36K6i6ZiF6YWN572uIMK3IOWuouaIt+err+iHquWKqOaIluaJi+WKqOabtOaWsOiuoumYheaX
tuWQjOatpeeUn+aViO+8jOmbtumineWklui9ruivouW8gOmUgDwvZGl2PgogICAgICAgIDwvZGl2
PgogICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6OHB4O2FsaWduLWl0ZW1zOmNl
bnRlcjtmbGV4LXdyYXA6d3JhcCI+CiAgICAgICAgICA8aW5wdXQgdHlwZT0iZmlsZSIgaWQ9ImRy
LWZpbGUtaW5wdXQiIGFjY2VwdD0iLnlhbWwsLnltbCwuY3N2LC5qc29uIiBoaWRkZW4+CiAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWltcG9ydC1i
dG4iPuWvvOWFpeinhOWImTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNt
IiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQtY3N2LWJ0biI+5a+85Ye6IENTVjwvYnV0dG9u
PgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1l
eHBvcnQtanNvbi1idG4iPuWvvOWHuiBKU09OPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAg
IDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0icnVsZXMtc3BsaXQiPgogICAgICAgIDxkaXYgY2xh
c3M9InJ1bGVzLW5hdiIgaWQ9InJ1bGVzLW5hdiI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1
YiIgc3R5bGU9InBhZGRpbmc6MTJweCI+5q2j5Zyo5Yqg6L2955u06L+e6KeE5YiZ4oCmPC9kaXY+
CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsIiBpZD0icnVs
ZXMtZGV0YWlsIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7or7fpgInmi6nlt6bkvqfl
iIbnu4Tmn6XnnIvmmI7nu4Y8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICA8
L3NlY3Rpb24+CgogICAgPCEtLSBUQUIgMzogQklMTElORyAmIFNFVFRJTkdTIC0tPgogICAgPHNl
Y3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0YWItc2V0dGluZ3MiPgogICAgICA8Zm9ybSBjbGFzcz0i
Y2FyZC1wYW5lbCIgaWQ9InNldHRpbmdzLWZvcm0iIHN0eWxlPSJtYXgtd2lkdGg6NTYwcHg7ZGlz
cGxheTpncmlkO2dhcDoxNnB4Ij4KICAgICAgICA8ZGl2PgogICAgICAgICAgPGgyIHN0eWxlPSJt
YXJnaW46MDtmb250LXNpemU6MTdweCI+6LSm5Y2V5ZGo5pyf5LiO6LaF6aKd562W55WlPC9oMj4K
ICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luLXRvcDo0cHgiPue7n+S4
gOaMieWMl+S6rOaXtumXtO+8iFVUQys477yJ5omn6KGM77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya
5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YePPC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAg
ICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9InNldC1xdW90YS10
YiI+5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ77yIVELvvIk8L2xhYmVsPgogICAgICAgICAgPGlu
cHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1xdW90YS10YiIgdHlwZT0ibnVtYmVyIiBtaW49IjAu
MDEiIHN0ZXA9IjAuMDEiIHZhbHVlPSI0IiBpbnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgog
ICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5omA5pyJ5LiN6ZmQ6aKd55So5oi35LiO566h55CG
5ZGY5YWx5Lqr5q2k5pyI5rWB6YeP5rGg77yM5L+u5pS55ZCO56uL5Y2z5pu05paw5o6n5Yi25Y+w
5LiO6K6i6ZiF6L+b5bqm5p2h44CCPC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9InNldC1yZXNldC1kYXkiPuavj+ac
iOi0puWNlemHjee9ruaXpe+8iDHigJMzMe+8jOWMl+S6rOaXtumXtCBVVEMrOO+8iTwvbGFiZWw+
CiAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0ic2V0LXJlc2V0LWRheSIgdHlwZT0i
bnVtYmVyIiBtaW49IjEiIG1heD0iMzEiIHN0ZXA9IjEiIHZhbHVlPSIxIiBpbnB1dG1vZGU9Im51
bWVyaWMiIHJlcXVpcmVkPgogICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+6YGHIDIg5pyI5oiW
5bCP5pyI6Ieq5Yqo5oyJ5b2T5pyI5pyA5ZCO5LiA5aSp5aSE55CG77yb5L+u5pS56LSm5Y2V5pel
5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YeP77yM5paw6YeN572u5pel5LuO5LiL
5Liq5ZGo5pyf55Sf5pWI44CCPC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xh
c3M9InN3aXRjaC1yb3ciPgogICAgICAgICAgPGRpdj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0i
Zm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NjAwIj7otoXpop3oh6rliqjlgZznlKjmma7pgJrn
lKjmiLc8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuavjyAzMCDnp5Lmo4Dm
n6XkuIDmrKHvvJvlvIDlkK/lkI7mma7pgJrnlKjmiLfotoXpop3oh6rliqjlgZznlKjvvIzkuIvk
uKrotKbljZXml6Xoh6rliqjmgaLlpI3vvIjnrqHnkIblkZjkuI3lj5flvbHlk43vvIk8L2Rpdj4K
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoIiB0eXBlPSJi
dXR0b24iIGlkPSJzZXQtYXV0by1kaXNhYmxlIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0i
ZmFsc2UiIGFyaWEtbGFiZWw9Iui2hemineiHquWKqOWBnOeUqOaZrumAmueUqOaItyI+PC9idXR0
b24+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGln
bi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47Z2FwOjEycHgiPgog
ICAgICAgICAgPHNwYW4gY2xhc3M9InYtc3ViIiBpZD0ic2V0dGluZ3MtY3ljbGUtbm90ZSI+5b2T
5YmN6LSm5Y2V5ZGo5pyf77ya4oCUPC9zcGFuPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9InNldHRpbmdzLXN1Ym1pdCI+5L+d5a2Y6K6+572u
PC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZm9ybT4KICAgIDwvc2VjdGlvbj4KICA8
L2Rpdj4KCiAgPCEtLSBSaWdodCBTbGlkZS1vdmVyIE1hbmFnZSBEcmF3ZXIgLS0+CiAgPGRpdiBj
bGFzcz0iZHJhd2VyLW1hc2siIGlkPSJkcmF3ZXItbWFzayI+PC9kaXY+CiAgPGFzaWRlIGNsYXNz
PSJkcmF3ZXIiIGlkPSJkcmF3ZXIiIGFyaWEtbGFiZWw9IueuoeeQhueUqOaItyIgYXJpYS1oaWRk
ZW49InRydWUiPgogICAgPGRpdiBjbGFzcz0iZHJhd2VyLWhlYWQiPgogICAgICA8ZGl2IHN0eWxl
PSJtaW4td2lkdGg6MCI+CiAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE3cHg7d29y
ZC1icmVhazpicmVhay1hbGwiIGlkPSJkLW5hbWUiPuKAlDwvc3Ryb25nPgogICAgICAgIDxkaXYg
Y2xhc3M9InYtc3ViIiBpZD0iZC1yb2xlIj7igJQ8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxi
dXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC1jbG9zZSI+5YWz6ZetPC9i
dXR0b24+CiAgICA8L2Rpdj4KCiAgICA8Zm9ybSBjbGFzcz0iZHJhd2VyLWZvcm0iIGlkPSJkcmF3
ZXItZm9ybSI+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJk
LW5vdGUiPuWkh+azqO+8iOacgOWkmiA2NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBj
bGFzcz0iaW5wdXQiIGlkPSJkLW5vdGUiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovl
poLvvJroiI3lj4vlsI/mnY4iPgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxk
Ij4KICAgICAgICA8bGFiZWwgZm9yPSJkLXF1b3RhIj7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo
56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0i
ZC1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9IjAuMSIgaW5wdXRtb2RlPSJkZWNp
bWFsIiByZXF1aXJlZD4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7kv67mlLnpop3luqbkuI3k
vJrmuIXpmaTlt7LnlKjmtYHph4/vvJvosIPpq5jpop3luqblkI7lm6DotoXpop3lgZznlKjnmoTn
lKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNs
YXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1tb2RlIj7orqLpmIXmqKHlvI/vvIjl
kIzkuIDpk77mjqXvvIzliLfmlrDorqLpmIXljbPnlJ/mlYjvvIk8L2xhYmVsPgogICAgICAgIDxz
ZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0iZC1tb2RlIj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9
ImNhbXB1cyI+5qCh5Zut5YWN5rWB77yI5LyY5YWIIElQdjYgKyBRUS/lvq7kv6HliIbmtYHvvIk8
L29wdGlvbj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9Im5vcm1hbCI+5bi46KeE5YiG5rWB77yI
5YWo6IqC54K5ICsg5Zu95YaF55u06L+eL+WbveWkluS7o+eQhu+8iTwvb3B0aW9uPgogICAgICAg
IDwvc2VsZWN0PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1l
eHAtZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtZXhwIj7liLDmnJ/ml6XmnJ/vvIjljJfk
uqzml7bpl7QgVVRDKzjvvIzlkKvlvZPlpKnvvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9
ImlucHV0LXJvdyI+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IGRhdGUtdHJpZ2dlciIg
aWQ9ImQtZXhwIiB0eXBlPSJ0ZXh0IiByZWFkb25seSBwbGFjZWhvbGRlcj0i5rC45LiN6L+H5pyf
77yI54K55Ye76YCJ5oup5pel5pyf77yJIiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZXhwLWNsZWFyIj7muIXp
maQ8L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7nlZnn
qbrooajnpLrmsLjkuI3ov4fmnJ/vvJvlu7bplb/liLDmnJ/ml6XlkI7lm6DliLDmnJ/lgZznlKjn
moTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8YnV0
dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIgdHlwZT0ic3VibWl0IiBpZD0iZC1zYXZlIj7kv53lrZjo
tYTmlpnkv67mlLk8L2J1dHRvbj4KICAgIDwvZm9ybT4KCiAgICA8ZGl2IGNsYXNzPSJkYW5nZXIt
em9uZSIgaWQ9ImQtZGFuZ2VyLXpvbmUiPgogICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9
ImZvbnQtd2VpZ2h0OjYwMDtjb2xvcjp2YXIoLS10ZXh0KSI+6LSm5Y+35LiO5Yet6K+B5pON5L2c
PC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImhlbHAiIHN0eWxlPSJtYXJnaW4tdG9wOi00cHgiPumH
jee9ruWQjuaXp+iuoumYhemTvuaOpeS4juaXp+iKgueCueWvhueggeWQjOaXtuS9nOW6n++8jOWk
luS6uuWwhueri+WIu+aWree9keOAgjwvZGl2PgogICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20i
IHR5cGU9ImJ1dHRvbiIgaWQ9ImQtcmVzZXQtYnRuIj7ph43nva7orqLpmIXkuI7lr4bnoIE8L2J1
dHRvbj4KICAgICAgPGRpdiBjbGFzcz0iZGFuZ2VyLXJvdyI+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLXRvZ2dsZS1idG4iPuWBnOeUqOivpeeUqOaI
tzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1
dHRvbiIgaWQ9ImQtZGVsZXRlLWJ0biI+5Yig6Zmk6K+l55So5oi3PC9idXR0b24+CiAgICAgIDwv
ZGl2PgogICAgPC9kaXY+CiAgPC9hc2lkZT4KCiAgPCEtLSBDcmVhdGUgVXNlciBEaWFsb2cgLS0+
CiAgPGRpYWxvZyBpZD0iY3JlYXRlLWRpYWxvZyI+CiAgICA8Zm9ybSBjbGFzcz0iZGlhbG9nLWJv
ZHkiIGlkPSJjcmVhdGUtZm9ybSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDl
u7rnlKjmiLc8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiPuWIm+W7uuaIkOWKn+WQ
juS8muiHquWKqOeUn+aIkOeLrOeri+iuoumYheWcsOWdgOOAgUh5c3RlcmlhMiDkuI4gVFVJQyDn
q6/lj6PjgII8L3A+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9y
PSJjLXVzZXJuYW1lIj7nlKjmiLflkI08L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5w
dXQiIGlkPSJjLXVzZXJuYW1lIiBtYXhsZW5ndGg9IjMyIiBwYXR0ZXJuPSJbQS1aYS16MC05X1wt
XXsxLDMyfSIgYXV0b2NvbXBsZXRlPSJvZmYiIHBsYWNlaG9sZGVyPSLkvovlpoIgYWxpY2UiIHJl
cXVpcmVkPgogICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPuWPquiDveWMheWQq+Wtl+avjeOAgeaV
sOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+espu+8iDHigJMzMiDkvY3vvInjgII8L2Rpdj4KICAg
ICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJj
LXF1b3RhIj7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4K
ICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy1xdW90YSIgdHlwZT0ibnVtYmVyIiBt
aW49IjAiIHN0ZXA9IjAuMSIgdmFsdWU9IjEwMCIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJl
ZD4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwg
Zm9yPSJjLW5vdGUiPuWkh+azqO+8iOWPr+mAie+8jOacgOWkmiA2NCDlrZfvvIk8L2xhYmVsPgog
ICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLW5vdGUiIG1heGxlbmd0aD0iNjQiIHBs
YWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAgICA8L2Rpdj4KICAgICAgPGRp
diBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtbW9kZSI+6K6i6ZiF5qih5byP
PC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtbW9kZSI+CiAgICAg
ICAgICA8b3B0aW9uIHZhbHVlPSJjYW1wdXMiPuagoeWbreWFjea1ge+8iOS8mOWFiCBJUHY2ICsg
UVEv5b6u5L+h5YiG5rWB77yJPC9vcHRpb24+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJub3Jt
YWwiPuW4uOinhOWIhua1ge+8iOWFqOiKgueCuSArIOWbveWGheebtOi/ni/lm73lpJbku6PnkIbv
vIk8L29wdGlvbj4KICAgICAgICA8L3NlbGVjdD4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xh
c3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLWV4cCI+5Yiw5pyf5pel5pyf77yI5Y+v
6YCJ77yM5YyX5Lqs5pe26Ze0IFVUQys477yM5ZCr5b2T5aSp77yJPC9sYWJlbD4KICAgICAgICA8
ZGl2IGNsYXNzPSJpbnB1dC1yb3ciPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCBkYXRl
LXRyaWdnZXIiIGlkPSJjLWV4cCIgdHlwZT0idGV4dCIgcmVhZG9ubHkgcGxhY2Vob2xkZXI9Iuaw
uOS4jei/h+acn++8iOeCueWHu+mAieaLqeaXpeacn++8iSIgYXV0b2NvbXBsZXRlPSJvZmYiPgog
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJjLWV4cC1j
bGVhciI+5riF6ZmkPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8
ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0
eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9ImNyZWF0ZS1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgog
ICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJjLXN1
Ym1pdCI+5Yib5bu655So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9mb3JtPgogIDwv
ZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+
CiAgPGRpYWxvZyBpZD0icmVzZXQtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5
Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPumHjee9ruiuoumYheS4juWvhueggTwv
aDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJlc2V0LWNvcHkiPjwvcD4KICAg
ICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0
biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJyZXNldC1kaWFsb2ciPuWPlua2iDwvYnV0dG9u
PgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9InJl
c2V0LWNvbmZpcm0iPuehruiupOmHjee9rjwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2
PgogIDwvZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIFJlc3VsdCBEaWFsb2cgLS0+
CiAgPGRpYWxvZyBpZD0icmVzZXQtcmVzdWx0LWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFs
b2ctYm9keSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDorqLpmIXlt7LnlJ/m
iJA8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJyZXNldC1yZXN1bHQtY29w
eSI+5pen6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB5bey56uL5Y2z5aSx5pWI77yM6K+35bCG
5LiL5pa55paw6K6i6ZiF5Zyw5Z2A5Y+R57uZ55So5oi344CCPC9wPgogICAgICA8ZGl2IGNsYXNz
PSJtb25vLWJveCIgaWQ9InJlc2V0LXJlc3VsdC11cmwiPjwvZGl2PgogICAgICA8ZGl2IGNsYXNz
PSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0
b24iIGRhdGEtY2xvc2U9InJlc2V0LXJlc3VsdC1kaWFsb2ciPuWFs+mXrTwvYnV0dG9uPgogICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGlkPSJyZXNldC1y
ZXN1bHQtY29weS1idG4iPuWkjeWItuaWsOiuoumYhTwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAg
IDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0tIERlbGV0ZSBDb25maXJtYXRpb24gRGlhbG9nIC0t
PgogIDxkaWFsb2cgaWQ9ImRlbGV0ZS1kaWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJv
ZHkiPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5Yig6Zmk55So5oi3PC9oMj4KICAg
ICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0iZGVsZXRlLWNvcHkiPjwvcD4KICAgICAgPGRp
diBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJkZWxldGUtZGlhbG9nIj7lj5bmtog8L2J1dHRvbj4KICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkZWxldGUt
Y29uZmlybSI+56Gu6K6k5Yig6ZmkPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAg
PC9kaWFsb2c+CgogIDwhLS0gSW1wb3J0IERpcmVjdCBSdWxlcyBEaWFsb2cgLS0+CiAgPGRpYWxv
ZyBpZD0iaW1wb3J0LWRpYWxvZyIgc3R5bGU9IndpZHRoOm1pbig0ODBweCwgY2FsYygxMDAlIC0g
MjhweCkpIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGRpdiBzdHlsZT0i
ZGlzcGxheTpmbGV4O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2FsaWduLWl0ZW1zOmNl
bnRlcjtnYXA6OHB4Ij4KICAgICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSIgaWQ9ImltcC10
aXRsZSI+5a+85YWl55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo5YiG57uE77yJPC9oMj4KICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iaW1wb3J0
LWRpYWxvZyI+5YWz6ZetPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgICA8cCBjbGFzcz0iZGlh
bG9nLWNvcHkiIGlkPSJpbXAtZGVzYyI+5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG
57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb5YiG57uE5ZCN5Y+v5aGr5Lit5paH
5oiW6Iux5paHIElE77yM55yB55Wl5YiG57uE5pe26buY6K6k5b2S5YWl5b2T5YmN5YiG57uE44CC
PC9wPgogICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjhweCI+CiAgICAgICAgPGRp
diBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5jc3bvvIjmjqjojZAgwrcg6Leo
5YiG57uE5YWo6YeP5qC85byP77yJPC9zdHJvbmc+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRl
LWRvbWFpbiIgc3R5bGU9Im1hcmdpbi10b3A6M3B4Ij5ncm91cCxkb21haW4sbGFiZWwsZW5hYmxl
ZDxicj7kuK3mloforrrmloflupMsaHR0cHM6Ly93d3cuY25raS5uZXQs5Lit5Zu955+l572RLDE8
YnI+Y3VzdG9tLGxpYi5uZXUuZWR1LmNuLOS4nOWMl+Wkp+WtpuWbvuS5pummhiwxPC9kaXY+CiAg
ICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ry
b25nPi5qc29u77yI5pys5o6n5Yi25Y+w44CM5a+85Ye6IEpTT07jgI3lhajph4/lpIfku73vvIk8
L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2lu
LXRvcDozcHgiPuWMheWQqyA0IOS4quWIhue7hOeahOmihOiuvuW8gOWFs+eKtuaAgeS4juWFqOmD
qOaWsOWinuinhOWIme+8jOWPr+ebtOaOpeS4gOmUruWbnuWvvDwvZGl2PgogICAgICAgIDwvZGl2
PgogICAgICAgIDxkaXYgY2xhc3M9ImltcC1ib3giPgogICAgICAgICAgPHN0cm9uZz4ueWFtbCAv
IC55bWzvvIhDbGFzaCDop4TliJnmlofku7bvvIzlvZLlhaXlvZPliY3liIbnu4TvvIk8L3N0cm9u
Zz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDoz
cHgiPi0gRE9NQUlOLVNVRkZJWCxjbmtpLm5ldDxicj4tIERPTUFJTixpZWVleHBsb3JlLmllZWUu
b3JnPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8bGFiZWwgc3R5bGU9
ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweDtmb250LXNpemU6MTJweDtj
b2xvcjp2YXIoLS10ZXh0KTtjdXJzb3I6cG9pbnRlcjtwYWRkaW5nOjhweCAxMHB4O2JvcmRlci1y
YWRpdXM6MTBweDtiYWNrZ3JvdW5kOnZhcigtLXN1cmZhY2UtMikiPgogICAgICAgIDxpbnB1dCB0
eXBlPSJjaGVja2JveCIgaWQ9ImltcC1vdmVyd3JpdGUiIHN0eWxlPSJ3aWR0aDoxNXB4O2hlaWdo
dDoxNXB4O21hcmdpbjowO2FjY2VudC1jb2xvcjp2YXIoLS1hY2NlbnQpIj4KICAgICAgICA8c3Bh
bj48c3Ryb25nPuimhueblueOsOacieaWsOWinuinhOWIme+8iOaVtOacuui/mOWOn++8iTwvc3Ry
b25nPjxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImRpc3BsYXk6YmxvY2s7Zm9udC1zaXplOjEx
cHgiPuS4jeWLvumAieWImeWinumHj+WQiOW5tuW5tuabtOaWsOWQjOWfn+WQjeadoeebru+8m+WL
vumAieWwhua4heepuuWOn+acieaWsOWinuinhOWImeW5tuaMieaWh+S7tui/mOWOnzwvc3Bhbj48
L3NwYW4+CiAgICAgIDwvbGFiZWw+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIiBz
dHlsZT0ianVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW4iPgogICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iaW1wLWNzdi10cGwtYnRuIj7kuIvovb0gQ1NW
IOaooeadvzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IHNtIiB0
eXBlPSJidXR0b24iIGlkPSJpbXAtcGljay1maWxlLWJ0biI+6YCJ5oup5paH5Lu25a+85YWlPC9i
dXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDxkaXYgY2xhc3M9
InRvYXN0IiBpZD0idG9hc3QiIGFyaWEtbGl2ZT0icG9saXRlIj48L2Rpdj4KCiAgPHNjcmlwdD4K
ICAgICgoKSA9PiB7CiAgICAgICd1c2Ugc3RyaWN0JzsKCiAgICAgIGNvbnN0ICQgPSBzZWwgPT4g
ZG9jdW1lbnQucXVlcnlTZWxlY3RvcihzZWwpOwogICAgICBjb25zdCAkJCA9IHNlbCA9PiBkb2N1
bWVudC5xdWVyeVNlbGVjdG9yQWxsKHNlbCk7CgogICAgICBjb25zdCBjYXJkc0JveCA9ICQoJyNj
YXJkcy1ib3gnKTsKICAgICAgY29uc3QgdGFibGVCb3ggPSAkKCcjdGFibGUtYm94Jyk7CiAgICAg
IGNvbnN0IHRhYmxlQm9keSA9ICQoJyN0YWJsZS1ib2R5Jyk7CiAgICAgIGNvbnN0IGRyYXdlck1h
c2sgPSAkKCcjZHJhd2VyLW1hc2snKTsKICAgICAgY29uc3QgZHJhd2VyID0gJCgnI2RyYXdlcicp
OwogICAgICBjb25zdCBjcmVhdGVEaWFsb2cgPSAkKCcjY3JlYXRlLWRpYWxvZycpOwogICAgICBj
b25zdCByZXNldERpYWxvZyA9ICQoJyNyZXNldC1kaWFsb2cnKTsKICAgICAgY29uc3QgcmVzZXRS
ZXN1bHREaWFsb2cgPSAkKCcjcmVzZXQtcmVzdWx0LWRpYWxvZycpOwogICAgICBjb25zdCBkZWxl
dGVEaWFsb2cgPSAkKCcjZGVsZXRlLWRpYWxvZycpOwogICAgICBjb25zdCBpbXBvcnREaWFsb2cg
PSAkKCcjaW1wb3J0LWRpYWxvZycpOwogICAgICBjb25zdCBydWxlc05hdiA9ICQoJyNydWxlcy1u
YXYnKTsKICAgICAgY29uc3QgcnVsZXNEZXRhaWwgPSAkKCcjcnVsZXMtZGV0YWlsJyk7CgogICAg
ICBjb25zdCBzdGF0ZSA9IHsKICAgICAgICB1c2VyczogW10sCiAgICAgICAgdG9kYXlDbjogJycs
CiAgICAgICAgYWN0aXZlVGFiOiAnbWFpbicsCiAgICAgICAgdmlld01vZGU6ICdjYXJkJywKICAg
ICAgICBkcmF3ZXJVc2VyOiBudWxsLAogICAgICAgIHJlc2V0UmVzdWx0VXJsOiAnJywKICAgICAg
ICBidXN5OiBmYWxzZSwKICAgICAgICBsb2FkaW5nOiBmYWxzZSwKICAgICAgICBzeXNMb2FkaW5n
OiBmYWxzZSwKICAgICAgICBzaWduYXR1cmU6ICcnLAogICAgICAgIHVzZXJzRGlyZWN0U2lnOiAn
JywKICAgICAgICBzZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwKICAgICAgICBzZXR0aW5nc0RpcnR5
OiBmYWxzZSwKICAgICAgICBhdXRvRGlzYWJsZTogZmFsc2UsCiAgICAgICAgd2F2ZTogQXJyYXko
NjApLmZpbGwoMCksCiAgICAgICAgaGlzdFVzZXI6ICcnLAogICAgICAgIGhpc3RVc2VyU2lnOiAn
JywKICAgICAgICBoaXN0TG9hZGluZzogZmFsc2UsCiAgICAgICAgaGlzdFNlcmllczogW10sCiAg
ICAgICAgZHJMb2FkZWQ6IGZhbHNlLAogICAgICAgIGRyTG9hZGluZzogZmFsc2UsCiAgICAgICAg
ZHJTYXZpbmc6IGZhbHNlLAogICAgICAgIGRyQ2hlY2tpbmc6IGZhbHNlLAogICAgICAgIGRyQ2hl
Y2tzOiB7fSwKICAgICAgICBkckFjdGl2ZUNhdDogJ2NuX3BhcGVycycsCiAgICAgICAgZHJEYXRh
OiB7CiAgICAgICAgICBwcmVzZXRzOiB7fSwKICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBbJ2N1
c3RvbSddLAogICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogW10sCiAgICAgICAgICBjdXN0b21f
ZW50cmllczogW10sCiAgICAgICAgICBhbGxfZ3JvdXBzOiBbJ2NuX3BhcGVycycsICdlbl9wYXBl
cnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0b20nXQogICAgICAgIH0KICAgICAgfTsKCiAgICAg
IGxldCB0b2FzdFRpbWVyID0gbnVsbDsKCiAgICAgIC8qIFRoZW1lIHBlcnNpc3RlbmNlICovCiAg
ICAgIGZ1bmN0aW9uIGFwcGx5VGhlbWUodGhlbWUpIHsKICAgICAgICBjb25zdCBpc0RhcmsgPSB0
aGVtZSA9PT0gJ2RhcmsnOwogICAgICAgIGlmIChpc0RhcmspIGRvY3VtZW50LmRvY3VtZW50RWxl
bWVudC5zZXRBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUnLCAnZGFyaycpOwogICAgICAgIGVsc2UgZG9j
dW1lbnQuZG9jdW1lbnRFbGVtZW50LnJlbW92ZUF0dHJpYnV0ZSgnZGF0YS10aGVtZScpOwogICAg
ICAgICQoJyN0aGVtZS1idG4nKS50ZXh0Q29udGVudCA9IGlzRGFyayA/ICfmtYXoibInIDogJ+a3
seiJsic7CiAgICAgICAgdHJ5IHsgbG9jYWxTdG9yYWdlLnNldEl0ZW0oJ3NiX2FkbWluX3RoZW1l
JywgaXNEYXJrID8gJ2RhcmsnIDogJ2xpZ2h0Jyk7IH0gY2F0Y2ggKF8pIHt9CiAgICAgIH0KICAg
ICAgdHJ5IHsKICAgICAgICBhcHBseVRoZW1lKGxvY2FsU3RvcmFnZS5nZXRJdGVtKCdzYl9hZG1p
bl90aGVtZScpID09PSAnZGFyaycgPyAnZGFyaycgOiAnbGlnaHQnKTsKICAgICAgfSBjYXRjaCAo
XykgewogICAgICAgIGFwcGx5VGhlbWUoJ2xpZ2h0Jyk7CiAgICAgIH0KICAgICAgJCgnI3RoZW1l
LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGlz
RGFyayA9IGRvY3VtZW50LmRvY3VtZW50RWxlbWVudC5nZXRBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUn
KSA9PT0gJ2RhcmsnOwogICAgICAgIGFwcGx5VGhlbWUoaXNEYXJrID8gJ2xpZ2h0JyA6ICdkYXJr
Jyk7CiAgICAgIH0pOwogICAgICAkKCcjbG9nb3V0LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIHRyeSB7CiAgICAgICAgICBhd2FpdCByZXF1ZXN0
KCcvbG9nb3V0JywgeyBtZXRob2Q6ICdQT1NUJywgYm9keTogJ3t9JyB9KTsKICAgICAgICAgIHRv
YXN0KCflt7LpgIDlh7rlvZPliY3mtY/op4jlmajkvJror50nKTsKICAgICAgICAgIHNldFRpbWVv
dXQoKCkgPT4gbG9jYXRpb24ucmVsb2FkKCksIDQwMCk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7
CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgfQogICAgICB9KTsK
CiAgICAgIC8qIFRhYiBuYXZpZ2F0aW9uICovCiAgICAgIGZ1bmN0aW9uIHN3aXRjaFRhYih0YWJJ
ZCkgewogICAgICAgIHN0YXRlLmFjdGl2ZVRhYiA9IHRhYklkOwogICAgICAgICQkKCcucGlsbC10
YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYnRuLmRh
dGFzZXQudGFiID09PSB0YWJJZCkpOwogICAgICAgICQkKCcudmlldycpLmZvckVhY2godmlldyA9
PiB2aWV3LmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIHZpZXcuaWQgPT09IGB0YWItJHt0YWJJ
ZH1gKSk7CiAgICAgICAgaWYgKHRhYklkID09PSAncnVsZXMnKSB7CiAgICAgICAgICBpZiAoIXN0
YXRlLmRyTG9hZGVkKSBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIGVsc2UgcmVuZGVyRGly
ZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgJCQoJy5waWxsLXRhYicpLmZvckVh
Y2goYnRuID0+IGJ0bi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHN3aXRjaFRhYihi
dG4uZGF0YXNldC50YWIpKSk7CiAgICAgICQoJyNnb3RvLXNldHRpbmdzLWJ0bicpLmFkZEV2ZW50
TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc3dpdGNoVGFiKCdzZXR0aW5ncycpKTsKCiAgICAgIC8q
IEhlbHBlcnMgKi8KICAgICAgY29uc3QgZXNjYXBlSHRtbCA9IHZhbCA9PiBTdHJpbmcodmFsID8/
ICcnKS5yZXBsYWNlKC9bJjw+IiddL2csIGNoID0+ICgKICAgICAgICB7ICcmJzogJyZhbXA7Jywg
JzwnOiAnJmx0OycsICc+JzogJyZndDsnLCAnIic6ICcmcXVvdDsnLCAiJyI6ICcmIzM5OycgfVtj
aF0KICAgICAgKSk7CgogICAgICBmdW5jdGlvbiBmb3JtYXRCeXRlcyh2YWwpIHsKICAgICAgICBj
b25zdCBieXRlcyA9IE51bWJlcih2YWwgfHwgMCk7CiAgICAgICAgY29uc3QgdW5pdHMgPSBbJ0In
LCAnS0InLCAnTUInLCAnR0InLCAnVEInXTsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShi
eXRlcykgfHwgYnl0ZXMgPD0gMCkgcmV0dXJuICcwIEInOwogICAgICAgIGNvbnN0IGlkeCA9IE1h
dGgubWluKE1hdGguZmxvb3IoTWF0aC5sb2coYnl0ZXMpIC8gTWF0aC5sb2coMTAyNCkpLCB1bml0
cy5sZW5ndGggLSAxKTsKICAgICAgICByZXR1cm4gYCR7KGJ5dGVzIC8gKDEwMjQgKiogaWR4KSku
dG9GaXhlZChpZHggPCAzID8gMSA6IDIpfSAke3VuaXRzW2lkeF19YDsKICAgICAgfQoKICAgICAg
ZnVuY3Rpb24gZm9ybWF0U3BlZWQodmFsKSB7CiAgICAgICAgaWYgKHZhbCA9PT0gbnVsbCB8fCB2
YWwgPT09IHVuZGVmaW5lZCkgcmV0dXJuICfigJQnOwogICAgICAgIGNvbnN0IGJwcyA9IE51bWJl
cih2YWwpOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKGJwcykgfHwgYnBzIDwgMCkgcmV0
dXJuICfigJQnOwogICAgICAgIGlmIChicHMgPCAxMDI0KSByZXR1cm4gYCR7TWF0aC5yb3VuZChi
cHMpfSBCL3NgOwogICAgICAgIHJldHVybiBgJHtmb3JtYXRCeXRlcyhicHMpfS9zYDsKICAgICAg
fQoKICAgICAgZnVuY3Rpb24gZ2V0VG9kYXlDbigpIHsKICAgICAgICBpZiAoc3RhdGUudG9kYXlD
biAmJiAvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVzdChzdGF0ZS50b2RheUNuKSkgcmV0dXJuIHN0
YXRlLnRvZGF5Q247CiAgICAgICAgcmV0dXJuIG5ldyBEYXRlKERhdGUubm93KCkgKyA4ICogMzYw
MCAqIDEwMDApLnRvSVNPU3RyaW5nKCkuc2xpY2UoMCwgMTApOwogICAgICB9CgogICAgICBmdW5j
dGlvbiBwYXJzZVltZFV0YyhzdHIpIHsKICAgICAgICBjb25zdCBtID0gL14oXGR7NH0pLShcZHsy
fSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcnKTsKICAgICAgICBpZiAoIW0pIHJldHVybiBudWxs
OwogICAgICAgIHJldHVybiBEYXRlLlVUQyhOdW1iZXIobVsxXSksIE51bWJlcihtWzJdKSAtIDEs
IE51bWJlcihtWzNdKSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGV4cGlyeUJhZGdlSHRtbCh1
c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuaXNfYWRtaW4gfHwgIXVzZXIuZXhwaXJlc19hdCkgcmV0
dXJuICcnOwogICAgICAgIGNvbnN0IGV4cE1zID0gcGFyc2VZbWRVdGModXNlci5leHBpcmVzX2F0
KTsKICAgICAgICBjb25zdCB0b2RheU1zID0gcGFyc2VZbWRVdGMoZ2V0VG9kYXlDbigpKTsKICAg
ICAgICBpZiAoZXhwTXMgPT09IG51bGwgfHwgdG9kYXlNcyA9PT0gbnVsbCkgewogICAgICAgICAg
cmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBp
cmVzX2F0KX08L3NwYW4+YDsKICAgICAgICB9CiAgICAgICAgY29uc3QgZGF5cyA9IE1hdGgucm91
bmQoKGV4cE1zIC0gdG9kYXlNcykgLyA4NjQwMDAwMCk7CiAgICAgICAgaWYgKGRheXMgPCAwKSBy
ZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBkYW5nZXIiPuW3sui/h+acnyAke2VzY2FwZUh0bWwo
dXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICBpZiAoZGF5cyA9PT0gMCkgcmV0dXJu
IGA8c3BhbiBjbGFzcz0iYmFkZ2Ugd2FybiI+5LuK5pel5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2Vy
LmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIGlmIChkYXlzIDw9IDcpIHJldHVybiBgPHNw
YW4gY2xhc3M9ImJhZGdlIHdhcm4iPiR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfSDCtyDl
iakke2RheXN95aSpPC9zcGFuPmA7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ui
PuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gc3RhdHVzQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5l
bmFibGVkKSByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBnb29kIj7lkK/nlKjkuK08L3NwYW4+
JzsKICAgICAgICBjb25zdCByZWFzb25NYXAgPSB7IG1hbnVhbDogJ+aJi+WKqOWBnOeUqCcsIHF1
b3RhOiAn6LaF6aKd5YGc55SoJywgZXhwaXJlZDogJ+WIsOacn+WBnOeUqCcgfTsKICAgICAgICBj
b25zdCBsYWJlbCA9IHJlYXNvbk1hcFt1c2VyLmRpc2FibGVkX3JlYXNvbl0gfHwgJ+W3suWBnOeU
qCc7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UgZGFuZ2VyIj4ke2xhYmVsfTwv
c3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBtb2RlQmFkZ2VIdG1sKHVzZXIpIHsKICAg
ICAgICBpZiAodXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcpIHJldHVybiAnPHNwYW4gY2xhc3M9
ImJhZGdlIGFjY2VudCI+5bi46KeE5YiG5rWBPC9zcGFuPic7CiAgICAgICAgcmV0dXJuICc8c3Bh
biBjbGFzcz0iYmFkZ2UiPuagoeWbreWFjea1gTwvc3Bhbj4nOwogICAgICB9CgogICAgICBmdW5j
dGlvbiBwb3J0c1RleHQodXNlcikgewogICAgICAgIGNvbnN0IHBhcnRzID0gW2BIeTIgJHt1c2Vy
Lmh5c3RlcmlhMl9wb3J0fWBdOwogICAgICAgIGlmICh1c2VyLnR1aWNfcG9ydCkgcGFydHMucHVz
aChgVFVJQyAke3VzZXIudHVpY19wb3J0fWApOwogICAgICAgIHJldHVybiBwYXJ0cy5qb2luKCcg
wrcgJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHF1b3RhUGFydHModXNlcikgewogICAgICAg
IGNvbnN0IHRvdGFsID0gTnVtYmVyKHVzZXIuZGlzcGxheV90b3RhbF9ieXRlcyB8fCAwKTsKICAg
ICAgICBjb25zdCB1c2VkID0gTnVtYmVyKHVzZXIuZGlzcGxheV91c2VkX2J5dGVzIHx8IDApOwog
ICAgICAgIGNvbnN0IHBjdCA9IHRvdGFsID4gMCA/IE1hdGgubWluKDEwMCwgKHVzZWQgLyB0b3Rh
bCkgKiAxMDApIDogMDsKICAgICAgICBjb25zdCBsZXZlbCA9IHBjdCA+PSAxMDAgPyAnZGFuZ2Vy
JyA6IHBjdCA+PSA4MCA/ICd3YXJuJyA6ICcnOwogICAgICAgIHJldHVybiB7IHRvdGFsLCB1c2Vk
LCBwY3QsIGxldmVsIH07CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHRvYXN0KG1zZywgaXNFcnJv
ciA9IGZhbHNlKSB7CiAgICAgICAgY29uc3QgZWwgPSAkKCcjdG9hc3QnKTsKICAgICAgICBlbC50
ZXh0Q29udGVudCA9IG1zZzsKICAgICAgICBlbC5jbGFzc05hbWUgPSBgdG9hc3Qgc2hvdyR7aXNF
cnJvciA/ICcgZXJyb3InIDogJyd9YDsKICAgICAgICBjbGVhclRpbWVvdXQodG9hc3RUaW1lcik7
CiAgICAgICAgdG9hc3RUaW1lciA9IHNldFRpbWVvdXQoKCkgPT4geyBlbC5jbGFzc05hbWUgPSAn
dG9hc3QnOyB9LCAyODAwKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc2V0RXJyb3IobXNnID0g
JycpIHsKICAgICAgICBjb25zdCBwYW5lbCA9ICQoJyNlcnJvci1wYW5lbCcpOwogICAgICAgIGNv
bnN0IGRvdCA9ICQoJyNjb25uLWRvdCcpOwogICAgICAgIHBhbmVsLnRleHRDb250ZW50ID0gbXNn
OwogICAgICAgIHBhbmVsLnN0eWxlLmRpc3BsYXkgPSBtc2cgPyAnYmxvY2snIDogJ25vbmUnOwog
ICAgICAgIGRvdC5jbGFzc0xpc3QudG9nZ2xlKCdlcnJvcicsIEJvb2xlYW4obXNnKSk7CiAgICAg
IH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGNvcHlUZXh0KHRleHQsIHN1Y2Nlc3NNc2cpIHsKICAg
ICAgICB0cnkgewogICAgICAgICAgaWYgKG5hdmlnYXRvci5jbGlwYm9hcmQgJiYgbmF2aWdhdG9y
LmNsaXBib2FyZC53cml0ZVRleHQpIHsKICAgICAgICAgICAgYXdhaXQgbmF2aWdhdG9yLmNsaXBi
b2FyZC53cml0ZVRleHQodGV4dCk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0aHJv
dyBuZXcgRXJyb3IoJ2ZhbGxiYWNrJyk7CiAgICAgICAgICB9CiAgICAgICAgICBpZiAoc3VjY2Vz
c01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICB9
IGNhdGNoIChfKSB7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBjb25zdCBhcmVhID0gZG9j
dW1lbnQuY3JlYXRlRWxlbWVudCgndGV4dGFyZWEnKTsKICAgICAgICAgICAgYXJlYS52YWx1ZSA9
IHRleHQ7CiAgICAgICAgICAgIGFyZWEuc3R5bGUucG9zaXRpb24gPSAnZml4ZWQnOwogICAgICAg
ICAgICBhcmVhLnN0eWxlLm9wYWNpdHkgPSAnMCc7CiAgICAgICAgICAgIGRvY3VtZW50LmJvZHku
YXBwZW5kQ2hpbGQoYXJlYSk7CiAgICAgICAgICAgIGFyZWEuc2VsZWN0KCk7CiAgICAgICAgICAg
IGRvY3VtZW50LmV4ZWNDb21tYW5kKCdjb3B5Jyk7CiAgICAgICAgICAgIGFyZWEucmVtb3ZlKCk7
CiAgICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAgICAg
ICAgcmV0dXJuIHRydWU7CiAgICAgICAgICB9IGNhdGNoIChfXykgewogICAgICAgICAgICB0b2Fz
dCgn5aSN5Yi25aSx6LSl77yM6K+35omL5Yqo5aSN5Yi2JywgdHJ1ZSk7CiAgICAgICAgICAgIHJl
dHVybiBmYWxzZTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1
bmN0aW9uIHJlcXVlc3QocGF0aCwgb3B0aW9ucyA9IHt9KSB7CiAgICAgICAgY29uc3QgaGVhZGVy
cyA9IHsgQWNjZXB0OiAnYXBwbGljYXRpb24vanNvbicsIC4uLihvcHRpb25zLmhlYWRlcnMgfHwg
e30pIH07CiAgICAgICAgaWYgKG9wdGlvbnMubWV0aG9kICYmIG9wdGlvbnMubWV0aG9kICE9PSAn
R0VUJykgewogICAgICAgICAgaGVhZGVyc1snWC1TQi1BZG1pbiddID0gJzEnOwogICAgICAgICAg
aGVhZGVyc1snQ29udGVudC1UeXBlJ10gPSAnYXBwbGljYXRpb24vanNvbic7CiAgICAgICAgfQog
ICAgICAgIGNvbnN0IHJlc3AgPSBhd2FpdCBmZXRjaChgL2FkbWluL2FwaSR7cGF0aH1gLCB7CiAg
ICAgICAgICBjYWNoZTogJ25vLXN0b3JlJywKICAgICAgICAgIGNyZWRlbnRpYWxzOiAnc2FtZS1v
cmlnaW4nLAogICAgICAgICAgLi4ub3B0aW9ucywKICAgICAgICAgIGhlYWRlcnMKICAgICAgICB9
KTsKICAgICAgICBsZXQgZGF0YSA9IHt9OwogICAgICAgIHRyeSB7IGRhdGEgPSBhd2FpdCByZXNw
Lmpzb24oKTsgfSBjYXRjaCAoXykge30KICAgICAgICBpZiAoIXJlc3Aub2spIHRocm93IG5ldyBF
cnJvcihkYXRhLmVycm9yIHx8IGDor7fmsYLlpLHotKXvvIgke3Jlc3Auc3RhdHVzfe+8iWApOwog
ICAgICAgIHJldHVybiBkYXRhOwogICAgICB9CgogICAgICAvKiBSZW5kZXIgNjAtc2Vjb25kIFdh
dmVmb3JtIFNWRyAqLwogICAgICBmdW5jdGlvbiBkcmF3V2F2ZSgpIHsKICAgICAgICBjb25zdCBz
dmcgPSAkKCcjbWluaS13YXZlJyk7CiAgICAgICAgY29uc3QgdyA9IDQ4MCwgaCA9IDU4LCBwYWRU
b3AgPSA2LCBwYWRCb3QgPSA0OwogICAgICAgIGNvbnN0IHBlYWsgPSBNYXRoLm1heCgxMDI0LCAu
Li5zdGF0ZS53YXZlKTsKICAgICAgICBjb25zdCBwdHMgPSBzdGF0ZS53YXZlLm1hcCgodiwgaSkg
PT4gewogICAgICAgICAgY29uc3QgeCA9IChpICogdyAvIChzdGF0ZS53YXZlLmxlbmd0aCAtIDEp
KS50b0ZpeGVkKDEpOwogICAgICAgICAgY29uc3QgeSA9IChoIC0gcGFkQm90IC0gKE1hdGgubWF4
KDAsIHYpIC8gcGVhaykgKiAoaCAtIHBhZFRvcCAtIHBhZEJvdCkpLnRvRml4ZWQoMSk7CiAgICAg
ICAgICByZXR1cm4gW3gsIHldOwogICAgICAgIH0pOwogICAgICAgIGNvbnN0IGQgPSBwdHMubWFw
KChwLCBpKSA9PiBgJHtpID8gJ0wnIDogJ00nfSR7cFswXX0sJHtwWzFdfWApLmpvaW4oJyAnKTsK
ICAgICAgICBjb25zdCBhcmVhID0gYCR7ZH0gTCR7d30sJHtofSBMMCwke2h9IFpgOwogICAgICAg
IHN2Zy5pbm5lckhUTUwgPSBgPHBhdGggZD0iJHthcmVhfSIgZmlsbD0idmFyKC0tYWNjZW50KSIg
b3BhY2l0eT0iMC4xMiIvPjxwYXRoIGQ9IiR7ZH0iIGZpbGw9Im5vbmUiIHN0cm9rZT0idmFyKC0t
YWNjZW50KSIgc3Ryb2tlLXdpZHRoPSIyIiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1s
aW5lam9pbj0icm91bmQiLz5gOwogICAgICAgIGNvbnN0IG1heE9ic2VydmVkID0gTWF0aC5tYXgo
Li4uc3RhdGUud2F2ZSk7CiAgICAgICAgJCgnI3dhdmUtbWV0YScpLnRleHRDb250ZW50ID0gYOWF
qOS9k+eUqOaIt+S4iuS8oOS4juS4i+i9veWQiOiuoSDCtyA2MOenkuWzsOWAvCAke2Zvcm1hdFNw
ZWVkKG1heE9ic2VydmVkKX1gOwogICAgICB9CgogICAgICAvKiAzMC1kYXkgRGFpbHkgVHJhZmZp
YyBIaXN0b3J5IFNWRyBCYXIgQ2hhcnQgKDYwcyBwb2xsaW5nKSAqLwogICAgICBmdW5jdGlvbiBz
eW5jSGlzdG9yeVVzZXJPcHRpb25zKCkgewogICAgICAgIGNvbnN0IHNlbGVjdCA9ICQoJyNoaXN0
LXVzZXItc2VsZWN0Jyk7CiAgICAgICAgY29uc3Qgc2lnID0gc3RhdGUudXNlcnMubWFwKHUgPT4g
YCR7dS51c2VybmFtZX06JHt1Lm5vdGUgfHwgJyd9YCkuam9pbignfCcpOwogICAgICAgIGlmIChz
aWcgPT09IHN0YXRlLmhpc3RVc2VyU2lnKSByZXR1cm47CiAgICAgICAgc3RhdGUuaGlzdFVzZXJT
aWcgPSBzaWc7CiAgICAgICAgY29uc3QgcHJldiA9IHN0YXRlLmhpc3RVc2VyOwogICAgICAgIGNv
bnN0IHN0aWxsRXhpc3RzID0gIXByZXYgfHwgc3RhdGUudXNlcnMuc29tZSh1ID0+IHUudXNlcm5h
bWUgPT09IHByZXYpOwogICAgICAgIGNvbnN0IG5leHRWYWwgPSBzdGlsbEV4aXN0cyA/IHByZXYg
OiAnJzsKICAgICAgICBzZWxlY3QuaW5uZXJIVE1MID0gJzxvcHRpb24gdmFsdWU9IiI+5YWo5pyN
5oC76K6hPC9vcHRpb24+JyArIHN0YXRlLnVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0
IGxhYmVsID0gdS5ub3RlID8gYCR7dS51c2VybmFtZX3vvIgke3Uubm90ZX3vvIlgIDogdS51c2Vy
bmFtZTsKICAgICAgICAgIHJldHVybiBgPG9wdGlvbiB2YWx1ZT0iJHtlc2NhcGVIdG1sKHUudXNl
cm5hbWUpfSI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L29wdGlvbj5gOwogICAgICAgIH0pLmpvaW4o
JycpOwogICAgICAgIHN0YXRlLmhpc3RVc2VyID0gbmV4dFZhbDsKICAgICAgICBzZWxlY3QudmFs
dWUgPSBuZXh0VmFsOwogICAgICAgIGlmICghc3RpbGxFeGlzdHMpIGxvYWRIaXN0b3J5KCk7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlckhpc3RvcnlDaGFydChkYXRhKSB7CiAgICAgICAg
Y29uc3Qgc2VyaWVzID0gQXJyYXkuaXNBcnJheShkYXRhLnNlcmllcykgPyBkYXRhLnNlcmllcyA6
IFtdOwogICAgICAgIHN0YXRlLmhpc3RTZXJpZXMgPSBzZXJpZXM7CiAgICAgICAgJCgnI2hpc3Qt
dG90YWwtYmFkZ2UnKS50ZXh0Q29udGVudCA9IGDlkIjorqEgJHtmb3JtYXRCeXRlcyhkYXRhLnRv
dGFsX3VzZWRfYnl0ZXMgfHwgMCl9YDsKICAgICAgICBjb25zdCBzdmcgPSAkKCcjaGlzdC1zdmcn
KTsKICAgICAgICBjb25zdCB0aXAgPSAkKCcjaGlzdC10b29sdGlwJyk7CiAgICAgICAgdGlwLmNs
YXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsKCiAgICAgICAgY29uc3QgdyA9IDQ4MCwgaCA9IDExMiwg
cGFkTCA9IDQ2LCBwYWRSID0gNiwgcGFkVCA9IDEwLCBwYWRCID0gMTg7CiAgICAgICAgY29uc3Qg
cGxvdFcgPSB3IC0gcGFkTCAtIHBhZFI7CiAgICAgICAgY29uc3QgcGxvdEggPSBoIC0gcGFkVCAt
IHBhZEI7CiAgICAgICAgY29uc3QgYmFzZVkgPSBwYWRUICsgcGxvdEg7CgogICAgICAgIGlmICgh
c2VyaWVzLmxlbmd0aCkgewogICAgICAgICAgc3ZnLmlubmVySFRNTCA9IGA8bGluZSB4MT0iJHtw
YWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tl
PSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+CiAgICAgICAgICAgIDx0ZXh0IHg9IiR7
cGFkTCArIHBsb3RXIC8gMn0iIHk9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHRleHQtYW5jaG9yPSJt
aWRkbGUiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMSI+6L+RIDMwIOWkqeaaguaX
oOa1gemHj+iusOW9lTwvdGV4dD5gOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAg
ICAgY29uc3QgbWF4VmFsID0gTWF0aC5tYXgoMCwgLi4uc2VyaWVzLm1hcChkID0+IE51bWJlcihk
LnVzZWRfYnl0ZXMgfHwgMCkpKTsKICAgICAgICBjb25zdCBhbGxaZXJvID0gbWF4VmFsIDw9IDA7
CiAgICAgICAgY29uc3QgbiA9IHNlcmllcy5sZW5ndGg7CiAgICAgICAgY29uc3Qgc2xvdCA9IHBs
b3RXIC8gbjsKICAgICAgICBjb25zdCBiYXJXID0gTWF0aC5tYXgoNSwgTWF0aC5taW4oMTAsIHNs
b3QgLSA0KSk7CgogICAgICAgIGNvbnN0IGd1aWRlcyA9IFsKICAgICAgICAgIGA8bGluZSB4MT0i
JHtwYWRMfSIgeTE9IiR7cGFkVH0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7cGFkVH0iIHN0cm9r
ZT0idmFyKC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+
YCwKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7cGFkVCArIHBsb3RIIC8gMn0i
IHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHN0cm9rZT0idmFyKC0t
bGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+YCwKICAgICAg
ICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHky
PSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+YAogICAg
ICAgIF07CgogICAgICAgIGNvbnN0IHlMYWJlbHMgPSBhbGxaZXJvCiAgICAgICAgICA/IGA8dGV4
dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtiYXNlWSArIDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxs
PSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPjAgQjwvdGV4dD5gCiAgICAgICAgICA6IGA8
dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtwYWRUICsgNH0iIHRleHQtYW5jaG9yPSJlbmQiIGZp
bGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVz
KG1heFZhbCkpfTwvdGV4dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIk
e3BhZFQgKyBwbG90SCAvIDIgKyAzfSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0
ZWQpIiBmb250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMobWF4VmFsIC8gMikp
fTwvdGV4dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke2Jhc2VZICsg
M30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+
MDwvdGV4dD5gOwoKICAgICAgICBjb25zdCB4SW5kaWNlcyA9IEFycmF5LmZyb20obmV3IFNldChb
MCwgTWF0aC5mbG9vcigobiAtIDEpIC8gMiksIG4gLSAxXSkpOwogICAgICAgIGNvbnN0IHhMYWJl
bHMgPSB4SW5kaWNlcy5tYXAoaWR4ID0+IHsKICAgICAgICAgIGNvbnN0IGN4ID0gcGFkTCArIGlk
eCAqIHNsb3QgKyBzbG90IC8gMjsKICAgICAgICAgIGNvbnN0IGFuY2hvciA9IGlkeCA9PT0gMCA/
ICdzdGFydCcgOiBpZHggPT09IG4gLSAxID8gJ2VuZCcgOiAnbWlkZGxlJzsKICAgICAgICAgIGNv
bnN0IHhQb3MgPSBpZHggPT09IDAgPyBwYWRMIDogaWR4ID09PSBuIC0gMSA/ICh3IC0gcGFkUikg
OiBjeDsKICAgICAgICAgIGNvbnN0IGxhYmVsID0gU3RyaW5nKHNlcmllc1tpZHhdLmRheSB8fCAn
Jykuc2xpY2UoNSk7CiAgICAgICAgICByZXR1cm4gYDx0ZXh0IHg9IiR7eFBvcy50b0ZpeGVkKDEp
fSIgeT0iJHtoIC0gM30iIHRleHQtYW5jaG9yPSIke2FuY2hvcn0iIGZpbGw9InZhcigtLW11dGVk
KSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L3RleHQ+YDsKICAgICAgICB9
KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgYmFycyA9IHNlcmllcy5tYXAoKGl0ZW0sIGkpID0+
IHsKICAgICAgICAgIGNvbnN0IHZhbCA9IE51bWJlcihpdGVtLnVzZWRfYnl0ZXMgfHwgMCk7CiAg
ICAgICAgICBjb25zdCB4ID0gcGFkTCArIGkgKiBzbG90ICsgKHNsb3QgLSBiYXJXKSAvIDI7CiAg
ICAgICAgICBjb25zdCBiaCA9IGFsbFplcm8gPyAyIDogKHZhbCA+IDAgPyBNYXRoLm1heCgzLCAo
dmFsIC8gbWF4VmFsKSAqIChwbG90SCAtIDIpKSA6IDIpOwogICAgICAgICAgY29uc3QgeSA9IGJh
c2VZIC0gYmg7CiAgICAgICAgICBjb25zdCBpc1plcm8gPSB2YWwgPD0gMDsKICAgICAgICAgIGNv
bnN0IHJ4ID0gaXNaZXJvID8gMSA6IDIuNTsKICAgICAgICAgIHJldHVybiBgPHJlY3QgY2xhc3M9
Imhpc3QtYmFyJHtpc1plcm8gPyAnIHplcm8nIDogJyd9IiBkYXRhLWhpc3QtYmFyPSIke2l9IiB4
PSIke3gudG9GaXhlZCgxKX0iIHk9IiR7eS50b0ZpeGVkKDEpfSIgd2lkdGg9IiR7YmFyVy50b0Zp
eGVkKDEpfSIgaGVpZ2h0PSIke2JoLnRvRml4ZWQoMSl9IiByeD0iJHtyeH0iLz4KICAgICAgICAg
ICAgPHJlY3QgY2xhc3M9Imhpc3QtaGl0IiBkYXRhLWhpc3QtaWR4PSIke2l9IiB4PSIkeyhwYWRM
ICsgaSAqIHNsb3QpLnRvRml4ZWQoMSl9IiB5PSIke3BhZFR9IiB3aWR0aD0iJHtzbG90LnRvRml4
ZWQoMSl9IiBoZWlnaHQ9IiR7cGxvdEh9Ii8+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAg
ICAgY29uc3QgZW1wdHlIaW50ID0gYWxsWmVybwogICAgICAgICAgPyBgPHRleHQgeD0iJHtwYWRM
ICsgcGxvdFcgLyAyfSIgeT0iJHtwYWRUICsgcGxvdEggLyAyIC0gMn0iIHRleHQtYW5jaG9yPSJt
aWRkbGUiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMSI+6L+RIDMwIOWkqeaaguaX
oOa1gemHj+iusOW9lTwvdGV4dD5gCiAgICAgICAgICA6ICcnOwoKICAgICAgICBzdmcuaW5uZXJI
VE1MID0gYCR7Z3VpZGVzLmpvaW4oJycpfSR7eUxhYmVsc30ke3hMYWJlbHN9JHtiYXJzfSR7ZW1w
dHlIaW50fWA7CiAgICAgIH0KCiAgICAgIGxldCBoaXN0UmVxU2VxID0gMDsKICAgICAgYXN5bmMg
ZnVuY3Rpb24gbG9hZEhpc3RvcnkoZm9yY2UgPSBmYWxzZSkgewogICAgICAgIGlmIChzdGF0ZS5o
aXN0TG9hZGluZyAmJiAhZm9yY2UpIHJldHVybjsKICAgICAgICBjb25zdCBzZXEgPSArK2hpc3RS
ZXFTZXE7CiAgICAgICAgc3RhdGUuaGlzdExvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAg
ICAgICAgICBjb25zdCBxID0gc3RhdGUuaGlzdFVzZXIgPyBgJnVzZXJuYW1lPSR7ZW5jb2RlVVJJ
Q29tcG9uZW50KHN0YXRlLmhpc3RVc2VyKX1gIDogJyc7CiAgICAgICAgICBjb25zdCBkYXRhID0g
YXdhaXQgcmVxdWVzdChgL2hpc3Rvcnk/ZGF5cz0zMCR7cX1gKTsKICAgICAgICAgIGlmIChzZXEg
PT09IGhpc3RSZXFTZXEpIHJlbmRlckhpc3RvcnlDaGFydChkYXRhKTsKICAgICAgICB9IGNhdGNo
IChfKSB7CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0UmVxU2VxKSAkKCcjaGlzdC10b3RhbC1i
YWRnZScpLnRleHRDb250ZW50ID0gJ+WKoOi9veWksei0pSc7CiAgICAgICAgfSBmaW5hbGx5IHsK
ICAgICAgICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEpIHN0YXRlLmhpc3RMb2FkaW5nID0gZmFs
c2U7CiAgICAgICAgfQogICAgICB9CgogICAgICAkKCcjaGlzdC11c2VyLXNlbGVjdCcpLmFkZEV2
ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAgIHN0YXRlLmhpc3RVc2VyID0gZS50
YXJnZXQudmFsdWU7CiAgICAgICAgbG9hZEhpc3RvcnkodHJ1ZSk7CiAgICAgIH0pOwoKICAgICAg
JCgnI2hpc3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcignbW91c2Vtb3ZlJywgZSA9PiB7CiAgICAg
ICAgY29uc3QgaGl0ID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtaGlzdC1pZHhdJyk7CiAgICAg
ICAgY29uc3QgdGlwID0gJCgnI2hpc3QtdG9vbHRpcCcpOwogICAgICAgIGlmICghaGl0KSB7CiAg
ICAgICAgICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgnc2hvdycpOwogICAgICAgICAgJCQoJyNoaXN0
LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgn
YWN0aXZlJykpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBpZHgg
PSBOdW1iZXIoaGl0LmRhdGFzZXQuaGlzdElkeCk7CiAgICAgICAgY29uc3QgaXRlbSA9IHN0YXRl
Lmhpc3RTZXJpZXNbaWR4XTsKICAgICAgICBpZiAoIWl0ZW0pIHJldHVybjsKICAgICAgICAkJCgn
I2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3RpdmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QucmVt
b3ZlKCdhY3RpdmUnKSk7CiAgICAgICAgY29uc3QgYmFyID0gJChgI2hpc3Qtc3ZnIFtkYXRhLWhp
c3QtYmFyPSIke2lkeH0iXWApOwogICAgICAgIGlmIChiYXIpIGJhci5jbGFzc0xpc3QuYWRkKCdh
Y3RpdmUnKTsKICAgICAgICB0aXAuaW5uZXJIVE1MID0gYDxkaXYgc3R5bGU9ImZvbnQtd2VpZ2h0
OjcwMDttYXJnaW4tYm90dG9tOjJweCI+JHtlc2NhcGVIdG1sKGl0ZW0uZGF5KX08L2Rpdj4KICAg
ICAgICAgIDxkaXY+5oC76K6h77yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0udXNlZF9i
eXRlcykpfTwvZGl2PgogICAgICAgICAgPGRpdj7kuIrkvKDvvJoke2VzY2FwZUh0bWwoZm9ybWF0
Qnl0ZXMoaXRlbS51cGxvYWRfYnl0ZXMpKX0gwrcg5LiL6L2977yaJHtlc2NhcGVIdG1sKGZvcm1h
dEJ5dGVzKGl0ZW0uZG93bmxvYWRfYnl0ZXMpKX08L2Rpdj5gOwogICAgICAgIHRpcC5jbGFzc0xp
c3QuYWRkKCdzaG93Jyk7CiAgICAgICAgY29uc3Qgd3JhcFJlY3QgPSAkKCcjaGlzdC13cmFwJyku
Z2V0Qm91bmRpbmdDbGllbnRSZWN0KCk7CiAgICAgICAgY29uc3QgdGlwVyA9IHRpcC5vZmZzZXRX
aWR0aCB8fCAxNjA7CiAgICAgICAgY29uc3QgcmF0aW8gPSAoaWR4ICsgMC41KSAvIE1hdGgubWF4
KDEsIHN0YXRlLmhpc3RTZXJpZXMubGVuZ3RoKTsKICAgICAgICBjb25zdCBhcHByb3hYID0gNDYg
KyByYXRpbyAqICh3cmFwUmVjdC53aWR0aCAtIDUyKTsKICAgICAgICBjb25zdCBsZWZ0ID0gcmF0
aW8gPiAwLjU1CiAgICAgICAgICA/IE1hdGgubWF4KDQsIGFwcHJveFggLSB0aXBXIC0gMTApCiAg
ICAgICAgICA6IE1hdGgubWluKHdyYXBSZWN0LndpZHRoIC0gdGlwVyAtIDQsIGFwcHJveFggKyAx
MCk7CiAgICAgICAgdGlwLnN0eWxlLmxlZnQgPSBgJHtNYXRoLnJvdW5kKGxlZnQpfXB4YDsKICAg
ICAgfSk7CgogICAgICAkKCcjaGlzdC1zdmcnKS5hZGRFdmVudExpc3RlbmVyKCdtb3VzZWxlYXZl
JywgKCkgPT4gewogICAgICAgICQoJyNoaXN0LXRvb2x0aXAnKS5jbGFzc0xpc3QucmVtb3ZlKCdz
aG93Jyk7CiAgICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChi
ID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICB9KTsKCiAgICAgIGRyYXdX
YXZlKCk7CgogICAgICAvKiBVcGRhdGUgZHluYW1pYyBtZXRyaWNzIGluc2lkZSBleGlzdGluZyBj
YXJkL3JvdyAqLwogICAgICBmdW5jdGlvbiB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIp
IHsKICAgICAgICBjb25zdCBlbCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCdbZGF0YS1maWVs
ZD0ibmV0LWJhZGdlIl0nKTsKICAgICAgICBpZiAoIWVsKSByZXR1cm47CiAgICAgICAgY29uc3Qg
c3RhY2sgPSB1c2VyLmFjY2Vzc19zdGFjayB8fCAnaWRsZSc7CiAgICAgICAgY29uc3QgbGFzdCA9
IHVzZXIubGFzdF9hY2Nlc3Nfc3RhY2sgfHwgJyc7CiAgICAgICAgY29uc3Qga2V5ID0gYCR7c3Rh
Y2t9OiR7bGFzdH1gOwogICAgICAgIGlmIChlbC5kYXRhc2V0Lm5ldEtleSA9PT0ga2V5KSByZXR1
cm47CiAgICAgICAgZWwuZGF0YXNldC5uZXRLZXkgPSBrZXk7CiAgICAgICAgaWYgKHN0YWNrID09
PSAnaXB2NicpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY2JzsK
ICAgICAgICAgIGVsLnRleHRDb250ZW50ID0gJ0lQdjYnOwogICAgICAgICAgZWwudGl0bGUgPSAn
5b2T5YmN6YCa6L+HIElQdjYg5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAn
aXB2NCcpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY0JzsKICAg
ICAgICAgIGVsLnRleHRDb250ZW50ID0gJ0lQdjQnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T
5YmN6YCa6L+HIElQdjQg5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnZHVh
bCcpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LWR1YWwnOwogICAg
ICAgICAgZWwudGV4dENvbnRlbnQgPSAn5Y+M5qCIIHY0K3Y2JzsKICAgICAgICAgIGVsLnRpdGxl
ID0gJ+W9k+WJjeWQjOaXtuWtmOWcqCBJUHY0IOS4jiBJUHY2IOa1gemHjyc7CiAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgIGNvbnN0IGxhc3RNYXAgPSB7IGlwdjY6ICdJUHY2JywgaXB2NDogJ0lQ
djQnLCBkdWFsOiAn5Y+M5qCIJyB9OwogICAgICAgICAgZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRn
ZSBuZXQtaWRsZSc7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICfnqbrpl7InOwogICAgICAg
ICAgZWwudGl0bGUgPSBg6LaF6L+HIDYwIOenkuaXoOa1gemHjyDCtyDkuIrmrKHmjqXlhaXvvJok
e2xhc3RNYXBbbGFzdF0gfHwgJ+aaguaXoOiusOW9lSd9YDsKICAgICAgICB9CiAgICAgIH0KCiAg
ICAgIGZ1bmN0aW9uIGZpbGxVc2VyTm9kZShjb250YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25z
dCBxID0gcXVvdGFQYXJ0cyh1c2VyKTsKICAgICAgICBjb25zdCBzZXRUeHQgPSAoZmllbGQsIHZh
bCkgPT4gewogICAgICAgICAgY29uc3QgZWwgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcihgW2Rh
dGEtZmllbGQ9IiR7ZmllbGR9Il1gKTsKICAgICAgICAgIGlmIChlbCkgZWwudGV4dENvbnRlbnQg
PSB2YWw7CiAgICAgICAgfTsKICAgICAgICB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIp
OwogICAgICAgIHNldFR4dCgnc3BlZWQnLCBmb3JtYXRTcGVlZCh1c2VyLnNwZWVkX2JwcykpOwog
ICAgICAgIHNldFR4dCgndXBsb2FkJywgZm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMpKTsK
ICAgICAgICBzZXRUeHQoJ2Rvd25sb2FkJywgZm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRl
cykpOwogICAgICAgIHNldFR4dCgndXBkb3duJywgYCR7Zm9ybWF0Qnl0ZXModXNlci51cGxvYWRf
Ynl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcyl9YCk7CiAgICAgICAg
c2V0VHh0KCd1c2VkJywgZm9ybWF0Qnl0ZXModXNlci51c2VkX2J5dGVzKSk7CiAgICAgICAgc2V0
VHh0KCdxdW90YS1sZWZ0JywgdXNlci51c2VzX3NlcnZlcl9xdW90YQogICAgICAgICAgPyBg5YWx
5Lqr5rGg5bey55SoICR7Zm9ybWF0Qnl0ZXMocS51c2VkKX1gCiAgICAgICAgICA6IGDmnKzmnIjl
t7LnlKggJHtmb3JtYXRCeXRlcyhxLnVzZWQpfWApOwogICAgICAgIHNldFR4dCgncXVvdGEtcmln
aHQnLCB1c2VyLnVzZXNfc2VydmVyX3F1b3RhCiAgICAgICAgICA/IGDlhbHkuqsgJHtmb3JtYXRC
eXRlcyhxLnRvdGFsKX0gwrcg5Ymp5L2ZICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFp
bmluZ19ieXRlcyl9YAogICAgICAgICAgOiBg6ZmQ6aKdICR7Zm9ybWF0Qnl0ZXMocS50b3RhbCl9
IMK3IOWJqeS9mSAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWAp
OwogICAgICAgIHNldFR4dCgndC1xdW90YS11c2VkJywgZm9ybWF0Qnl0ZXMocS51c2VkKSk7CiAg
ICAgICAgc2V0VHh0KCd0LXF1b3RhLXRvdGFsJywgZm9ybWF0Qnl0ZXMocS50b3RhbCkpOwogICAg
ICAgIHNldFR4dCgndC1xdW90YS1zdWInLCBgJHt1c2VyLnVzZXNfc2VydmVyX3F1b3RhID8gJ+WF
seS6q+acjeWKoeWZqOaciOa1gemHjycgOiAn5Liq5Lq66ZmQ6aKdJ30gwrcg5Y+v55SoICR7Zm9y
bWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YCk7CiAgICAgICAgY29uc3Qg
YmFyID0gY29udGFpbmVyLnF1ZXJ5U2VsZWN0b3IoJ1tkYXRhLWZpZWxkPSJiYXIiXScpOwogICAg
ICAgIGlmIChiYXIpIHsKICAgICAgICAgIGJhci5zdHlsZS53aWR0aCA9IGAke3EucGN0LnRvRml4
ZWQoMil9JWA7CiAgICAgICAgICBiYXIuY2xhc3NOYW1lID0gYGJhciR7cS5sZXZlbCA/ICcgJyAr
IHEubGV2ZWwgOiAnJ31gOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVy
VXNlcnMoKSB7CiAgICAgICAgY29uc3QgdXNlcnMgPSBzdGF0ZS51c2VyczsKICAgICAgICBpZiAo
IXVzZXJzLmxlbmd0aCkgewogICAgICAgICAgY2FyZHNCb3guaW5uZXJIVE1MID0gJzxkaXYgY2xh
c3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5pqC5peg55So5oi377yM
54K55Ye75Y+z5LiK6KeS44CM77yLIOaWsOW7uueUqOaIt+OAjeW8gOWnizwvZGl2Pic7CiAgICAg
ICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gJzx0cj48dGQgY29sc3Bhbj0iOSIgc3R5bGU9InRl
eHQtYWxpZ246Y2VudGVyO2NvbG9yOnZhcigtLW11dGVkKTtwYWRkaW5nOjQwcHgiPuaaguaXoOeU
qOaItzwvdGQ+PC90cj4nOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY2Fy
ZHNCb3guaW5uZXJIVE1MID0gdXNlcnMubWFwKHUgPT4gewogICAgICAgICAgY29uc3QgaW5pdGlh
bCA9IGVzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2Fz
ZSgpKTsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNjYXBlSHRtbCh1LnVzZXJuYW1lKTsKICAg
ICAgICAgIHJldHVybiBgPGFydGljbGUgY2xhc3M9InUtY2FyZCR7dS5lbmFibGVkID8gJycgOiAn
IGlzLWRpc2FibGVkJ30iIGRhdGEtY2FyZC11c2VyPSIke3VuYW1lfSI+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9InUtdG9wIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LWlkIj4KICAgICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcgYWRtJyA6ICcnfSI+
JHtpbml0aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAi
PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LW5hbWUtcm93Ij4KICAgICAgICAgICAg
ICAgICAgICA8c3BhbiBjbGFzcz0idS1uYW1lIj4ke3VuYW1lfTwvc3Bhbj4KICAgICAgICAgICAg
ICAgICAgICA8c3BhbiBjbGFzcz0idS1yb2xlIj4ke3UuaXNfYWRtaW4gPyAn566h55CG5ZGYJyA6
ICfmma7pgJrnlKjmiLcnfTwvc3Bhbj4KICAgICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICAgICAgICAgICR7dS5ub3RlID8gYDxkaXYgY2xhc3M9InUtbm90ZSI+JHtlc2NhcGVIdG1sKHUu
bm90ZSl9PC9kaXY+YCA6ICcnfQogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXBvcnRz
Ij4ke2VzY2FwZUh0bWwocG9ydHNUZXh0KHUpKX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtYmFkZ2Vz
Ij4KICAgICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEt
ZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPgogICAgICAgICAgICAgICAgJHtzdGF0dXNC
YWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke21vZGVCYWRnZUh0bWwodSl9CiAgICAgICAg
ICAgICAgICAke2V4cGlyeUJhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InYtbGFiZWwiPgogICAgICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtbGVmdCI+
PC9zcGFuPgogICAgICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtcmlnaHQiPjwv
c3Bhbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFj
ayIgc3R5bGU9Im1hcmdpbjo2cHggMCAwIj48ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmllbGQ9ImJh
ciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ1LXN0YXRzIj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuWu
nuaXtumAn+W6pjwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InNwZWVkIj7igJQ8L3N0cm9uZz48
L2Rpdj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4iuS8oDwvc3Bhbj48c3Ryb25nIGRhdGEt
ZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bh
bj7kuIvovb08L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJkb3dubG9hZCI+4oCUPC9zdHJvbmc+
PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuKrkurrlt7LnlKg8L3NwYW4+PHN0cm9u
ZyBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+
CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LWZvb3QiPgogICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2Vy
PSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiFPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249Im1hbmFnZSIg
ZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CGPC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgPC9hcnRpY2xlPmA7CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIHRhYmxl
Qm9keS5pbm5lckhUTUwgPSB1c2Vycy5tYXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFs
ID0gZXNjYXBlSHRtbCgodS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNl
KCkpOwogICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAg
ICAgICAgcmV0dXJuIGA8dHIgZGF0YS1yb3ctdXNlcj0iJHt1bmFtZX0iPgogICAgICAgICAgICA8
dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC11c2VyIj4KICAgICAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcgYWRtJyA6ICcnfSI+JHtpbml0aWFsfTwv
ZGl2PgogICAgICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0i
Zm9udC13ZWlnaHQ6NjUwIj4ke3VuYW1lfTwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4ke3UuaXNfYWRtaW4gPyAn566h55CG
5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke2VzY2FwZUh0bWwocG9ydHNUZXh0KHUpKX08L2Rp
dj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICA8L3RkPgogICAgICAgICAgICA8dGQ+JHtzdGF0dXNCYWRnZUh0bWwodSl9PC90ZD4KICAgICAg
ICAgICAgPHRkPjxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEtZmllbGQ9Im5l
dC1iYWRnZSI+56m66ZeyPC9zcGFuPjwvdGQ+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJ0LW1ldGEtY29sIj4KICAgICAgICAgICAgICAgICR7dS5ub3RlID8gYDxz
cGFuIHN0eWxlPSJmb250LXNpemU6MTJweCI+JHtlc2NhcGVIdG1sKHUubm90ZSl9PC9zcGFuPmAg
OiAnJ30KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6NXB4O2Zs
ZXgtd3JhcDp3cmFwIj4ke21vZGVCYWRnZUh0bWwodSl9JHtleHBpcnlCYWRnZUh0bWwodSl9PC9k
aXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICAgIDx0
ZCBkYXRhLWZpZWxkPSJzcGVlZCI+4oCUPC90ZD4KICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9
InVwZG93biI+4oCUPC90ZD4KICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwv
dGQ+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXF1b3RhIj4K
ICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtcXVvdGEtdG9wIj48c3BhbiBkYXRhLWZpZWxk
PSJ0LXF1b3RhLXVzZWQiPuKAlDwvc3Bhbj48c3BhbiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXRvdGFs
Ij7igJQ8L3NwYW4+PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5
bGU9Im1hcmdpbjo1cHggMCA0cHgiPjxkaXYgY2xhc3M9ImJhciIgZGF0YS1maWVsZD0iYmFyIiBz
dHlsZT0id2lkdGg6MCUiPjwvZGl2PjwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
di1zdWIiIHN0eWxlPSJmb250LXNpemU6MTFweCIgZGF0YS1maWVsZD0idC1xdW90YS1zdWIiPuKA
lDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAg
ICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1hY3Rpb25zIj4KICAgICAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0iY29w
eSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiFPC9idXR0b24+CiAgICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gcHJpbWFyeSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFj
dGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7nrqHnkIY8L2J1dHRvbj4KICAgICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAgIDwvdHI+YDsKICAgICAg
ICB9KS5qb2luKCcnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyKGRhdGEpIHsKICAg
ICAgICBzdGF0ZS51c2VycyA9IGRhdGEudXNlcnMgfHwgW107CiAgICAgICAgc3RhdGUudG9kYXlD
biA9IGRhdGEudG9kYXlfY24gfHwgJyc7CgogICAgICAgIGNvbnN0IHRvdGFscyA9IGRhdGEudG90
YWxzIHx8IHt9OwogICAgICAgIGNvbnN0IGVuYWJsZWRDb3VudCA9IHN0YXRlLnVzZXJzLmZpbHRl
cih1ID0+IHUuZW5hYmxlZCkubGVuZ3RoOwoKICAgICAgICAkKCcjYWRtaW4tbmFtZScpLnRleHRD
b250ZW50ID0gYOeuoeeQhuWRmCAke2RhdGEuYWRtaW4gfHwgJ2FkbWluJ31gOwogICAgICAgICQo
JyN1cGRhdGVkJykudGV4dENvbnRlbnQgPSBkYXRhLnJlZnJlc2hlZF9hdAogICAgICAgICAgPyBg
5pu05paw5LqOICR7bmV3IERhdGUoZGF0YS5yZWZyZXNoZWRfYXQpLnRvTG9jYWxlVGltZVN0cmlu
ZygpfWAKICAgICAgICAgIDogJ+W3sui/nuaOpSc7CgogICAgICAgIC8qIFRvcC1sZWZ0OiBsaXZl
IHNwZWVkICsgd2F2ZWZvcm0gKi8KICAgICAgICBjb25zdCBzcGVlZEJwcyA9IE51bWJlcih0b3Rh
bHMuc3BlZWRfYnBzIHx8IDApOwogICAgICAgICQoJyNsaXZlLXNwZWVkJykudGV4dENvbnRlbnQg
PSBmb3JtYXRTcGVlZCh0b3RhbHMuc3BlZWRfYnBzKTsKICAgICAgICAkKCcjYWN0aXZlLXVzZXJz
LWJhZGdlJykudGV4dENvbnRlbnQgPSBg5ZCv55SoICR7ZW5hYmxlZENvdW50fSAvICR7dG90YWxz
LnVzZXJfY291bnQgPz8gc3RhdGUudXNlcnMubGVuZ3RofSDkurpgOwogICAgICAgIHN0YXRlLndh
dmUuc2hpZnQoKTsKICAgICAgICBzdGF0ZS53YXZlLnB1c2goTnVtYmVyLmlzRmluaXRlKHNwZWVk
QnBzKSAmJiBzcGVlZEJwcyA+PSAwID8gc3BlZWRCcHMgOiAwKTsKICAgICAgICBkcmF3V2F2ZSgp
OwoKICAgICAgICAvKiBCb3R0b20tbGVmdDogc2VydmVyIG1vbnRobHkgcXVvdGEgZG9udXQgKyA0
LXJvdyBLViAqLwogICAgICAgIGNvbnN0IHNydlRvdGFsID0gTnVtYmVyKGRhdGEuc2VydmVyX21v
bnRobHlfcXVvdGFfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2VXNlZCA9IE51bWJlcih0
b3RhbHMudXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZSZW0gPSBOdW1iZXIoZGF0
YS5zZXJ2ZXJfbW9udGhseV9yZW1haW5pbmdfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2
UGN0ID0gc3J2VG90YWwgPiAwID8gTWF0aC5taW4oMTAwLCAoc3J2VXNlZCAvIHNydlRvdGFsKSAq
IDEwMCkgOiAwOwogICAgICAgIGNvbnN0IHJlc2V0RGF5ID0gTWF0aC5tYXgoMSwgTWF0aC5taW4o
MzEsIE51bWJlcihkYXRhLmJpbGxpbmdfcmVzZXRfZGF5IHx8IDEpKSk7CiAgICAgICAgY29uc3Qg
dHJhZmZpY01vbnRoID0gZGF0YS50cmFmZmljX21vbnRoIHx8ICfigJQnOwoKICAgICAgICBjb25z
dCB0b2RheVBhcnRzID0gcGFyc2VZbWRQYXJ0cyhnZXRUb2RheUNuKCkpOwogICAgICAgIGxldCBk
YXlzVG9SZXNldCA9IG51bGw7CiAgICAgICAgbGV0IG5leHRSZXNldFN0ciA9ICcnOwogICAgICAg
IGlmICh0b2RheVBhcnRzKSB7CiAgICAgICAgICBjb25zdCBbdHksIHRtLCB0ZF0gPSB0b2RheVBh
cnRzOwogICAgICAgICAgY29uc3QgY3VyUmVzZXQgPSBNYXRoLm1pbihyZXNldERheSwgZGF5c0lu
TW9udGgodHksIHRtKSk7CiAgICAgICAgICBsZXQgcnkgPSB0eSwgcm0gPSB0bSwgcmQgPSBjdXJS
ZXNldDsKICAgICAgICAgIGlmICh0ZCA+PSBjdXJSZXNldCkgewogICAgICAgICAgICBpZiAodG0g
PT09IDEyKSB7IHJ5ID0gdHkgKyAxOyBybSA9IDE7IH0gZWxzZSB7IHJtID0gdG0gKyAxOyB9CiAg
ICAgICAgICAgIHJkID0gTWF0aC5taW4ocmVzZXREYXksIGRheXNJbk1vbnRoKHJ5LCBybSkpOwog
ICAgICAgICAgfQogICAgICAgICAgZGF5c1RvUmVzZXQgPSBNYXRoLnJvdW5kKChEYXRlLlVUQyhy
eSwgcm0gLSAxLCByZCkgLSBEYXRlLlVUQyh0eSwgdG0gLSAxLCB0ZCkpIC8gODY0MDAwMDApOwog
ICAgICAgICAgbmV4dFJlc2V0U3RyID0gZm10WW1kKHJ5LCBybSwgcmQpOwogICAgICAgIH0KCiAg
ICAgICAgY29uc3QgcmVzZXRCdG4gPSAkKCcjZ290by1zZXR0aW5ncy1idG4nKTsKICAgICAgICBy
ZXNldEJ0bi50ZXh0Q29udGVudCA9IGRheXNUb1Jlc2V0ICE9PSBudWxsID8gYOWJqeS9mSAke2Rh
eXNUb1Jlc2V0fSDlpKnph43nva5gIDogJ+i0puWNleS4juiuvue9ric7CiAgICAgICAgcmVzZXRC
dG4udGl0bGUgPSBuZXh0UmVzZXRTdHIKICAgICAgICAgID8gYOS4i+asoemHjee9ru+8miR7bmV4
dFJlc2V0U3Ryfe+8iFVUQys477yM5q+P5pyIICR7cmVzZXREYXl9IOaXpe+8icK3IOW9k+WJjeWR
qOacn++8miR7dHJhZmZpY01vbnRofSDCtyDngrnlh7vliY3lvoDotKbljZXkuI7orr7nva5gCiAg
ICAgICAgICA6IGDmr4/mnIggJHtyZXNldERheX0g5pel77yIVVRDKzjvvInph43nva4gwrcg54K5
5Ye75YmN5b6A6LSm5Y2V5LiO6K6+572uYDsKCiAgICAgICAgY29uc3QgcmluZ0NpcmMgPSAyICog
TWF0aC5QSSAqIDQ4OwogICAgICAgIGNvbnN0IHJpbmdFbCA9ICQoJyNzZXJ2ZXItcXVvdGEtcmlu
ZycpOwogICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1kYXNoYXJyYXknLCByaW5n
Q2lyYy50b0ZpeGVkKDIpKTsKICAgICAgICBpZiAoc3J2UGN0IDw9IDApIHsKICAgICAgICAgIHJp
bmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1kYXNob2Zmc2V0JywgcmluZ0NpcmMudG9GaXhlZCgy
KSk7CiAgICAgICAgICByaW5nRWwuc3R5bGUub3BhY2l0eSA9ICcwJzsKICAgICAgICB9IGVsc2Ug
ewogICAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tlLWRhc2hvZmZzZXQnLCAocmlu
Z0NpcmMgKiAoMSAtIHNydlBjdCAvIDEwMCkpLnRvRml4ZWQoMikpOwogICAgICAgICAgcmluZ0Vs
LnN0eWxlLm9wYWNpdHkgPSAnMSc7CiAgICAgICAgfQogICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1
dGUoJ2NsYXNzJywgYGRvbnV0LWFyYyR7c3J2UGN0ID49IDEwMCA/ICcgZGFuZ2VyJyA6IHNydlBj
dCA+PSA4MCA/ICcgd2FybicgOiAnJ31gKTsKCiAgICAgICAgJCgnI3NlcnZlci1xdW90YS1wY3Qn
KS50ZXh0Q29udGVudCA9IGAke3NydlBjdC50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNzZXJ2
ZXItcXVvdGEnKS50ZXh0Q29udGVudCA9IGZvcm1hdEJ5dGVzKHNydlRvdGFsKTsKICAgICAgICAk
KCcjdG90YWwtdXNlZCcpLnRleHRDb250ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2VXNlZCk7CiAgICAg
ICAgJCgnI3NlcnZlci11cGRvd24nKS50ZXh0Q29udGVudCA9IGAke2Zvcm1hdEJ5dGVzKHRvdGFs
cy51cGxvYWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXModG90YWxzLmRvd25sb2FkX2J5dGVzKX1g
OwogICAgICAgIGNvbnN0IHJlbUVsID0gJCgnI3NlcnZlci1yZW1haW5pbmcnKTsKICAgICAgICBy
ZW1FbC50ZXh0Q29udGVudCA9IGZvcm1hdEJ5dGVzKHNydlJlbSk7CiAgICAgICAgcmVtRWwuY2xh
c3NOYW1lID0gc3J2UmVtIDw9IDAgPyAnZGFuZ2VyJyA6ICdnb29kJzsKCiAgICAgICAgLyogU2V0
dGluZ3MgdGFiIGh5ZHJhdGlvbiAob25seSB3aGVuIG5vdCBkaXJ0eSkgKi8KICAgICAgICAkKCcj
c2V0dGluZ3MtY3ljbGUtbm90ZScpLnRleHRDb250ZW50ID0gYOW9k+WJjeWRqOacn++8miR7dHJh
ZmZpY01vbnRofe+8iFVUQys477yJYDsKICAgICAgICBpZiAoIXN0YXRlLnNldHRpbmdzRGlydHkp
IHsKICAgICAgICAgICQoJyNzZXQtcXVvdGEtdGInKS52YWx1ZSA9IGRhdGEuc2VydmVyX21vbnRo
bHlfcXVvdGFfdGIgPz8gNDsKICAgICAgICAgICQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUgPSBy
ZXNldERheTsKICAgICAgICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gQm9vbGVhbihkYXRhLmF1dG9f
ZGlzYWJsZV9vdmVyX3F1b3RhKTsKICAgICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwog
ICAgICAgICAgc3RhdGUuc2V0dGluZ3NIeWRyYXRlZCA9IHRydWU7CiAgICAgICAgfQoKICAgICAg
ICAvKiBVc2VycyBzZWN0aW9uICovCiAgICAgICAgc3luY0hpc3RvcnlVc2VyT3B0aW9ucygpOwog
ICAgICAgICQoJyN1c2Vycy10aXRsZScpLnRleHRDb250ZW50ID0gYOeUqOaIt+S4jumineW6pu+8
iCR7dG90YWxzLnVzZXJfY291bnQgPz8gc3RhdGUudXNlcnMubGVuZ3Rofe+8iWA7CiAgICAgICAg
Y29uc3Qgc2lnID0gYCR7c3RhdGUudG9kYXlDbn06OmAgKyBzdGF0ZS51c2Vycy5tYXAodSA9PiBb
CiAgICAgICAgICB1LnVzZXJuYW1lLCB1LmlzX2FkbWluID8gMSA6IDAsIHUuZW5hYmxlZCA/IDEg
OiAwLCB1LmRpc2FibGVkX3JlYXNvbiB8fCAnJywKICAgICAgICAgIHUubm90ZSB8fCAnJywgdS5l
eHBpcmVzX2F0IHx8ICcnLCB1LnN1Yl9tb2RlIHx8ICdjYW1wdXMnLAogICAgICAgICAgdS5oeXN0
ZXJpYTJfcG9ydCwgdS50dWljX3BvcnQgfHwgJycsIHUudXNlc19zZXJ2ZXJfcXVvdGEgPyAxIDog
MAogICAgICAgIF0uam9pbignOicpKS5qb2luKCd8Jyk7CgogICAgICAgIGlmIChzaWcgIT09IHN0
YXRlLnNpZ25hdHVyZSkgewogICAgICAgICAgc3RhdGUuc2lnbmF0dXJlID0gc2lnOwogICAgICAg
ICAgcmVuZGVyVXNlcnMoKTsKICAgICAgICB9CgogICAgICAgIHN0YXRlLnVzZXJzLmZvckVhY2go
dSA9PiB7CiAgICAgICAgICBjb25zdCBjYXJkID0gY2FyZHNCb3gucXVlcnlTZWxlY3RvcihgW2Rh
dGEtY2FyZC11c2VyPSIke0NTUy5lc2NhcGUodS51c2VybmFtZSl9Il1gKTsKICAgICAgICAgIGlm
IChjYXJkKSBmaWxsVXNlck5vZGUoY2FyZCwgdSk7CiAgICAgICAgICBjb25zdCByb3cgPSB0YWJs
ZUJvZHkucXVlcnlTZWxlY3RvcihgW2RhdGEtcm93LXVzZXI9IiR7Q1NTLmVzY2FwZSh1LnVzZXJu
YW1lKX0iXWApOwogICAgICAgICAgaWYgKHJvdykgZmlsbFVzZXJOb2RlKHJvdywgdSk7CiAgICAg
ICAgfSk7CgogICAgICAgIGNvbnN0IGRyU2lnID0gc3RhdGUudXNlcnMubWFwKHUgPT4gYCR7dS51
c2VybmFtZX06JHsodS5kaXJlY3RfcnVsZV9ncm91cHMgfHwgW10pLmpvaW4oJywnKX1gKS5qb2lu
KCd8Jyk7CiAgICAgICAgaWYgKGRyU2lnICE9PSBzdGF0ZS51c2Vyc0RpcmVjdFNpZykgewogICAg
ICAgICAgc3RhdGUudXNlcnNEaXJlY3RTaWcgPSBkclNpZzsKICAgICAgICAgIGlmIChzdGF0ZS5h
Y3RpdmVUYWIgPT09ICdydWxlcycgJiYgc3RhdGUuZHJMb2FkZWQpIHJlbmRlckRpcmVjdFJ1bGVz
KCk7CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkKHNob3dFcnJv
ciA9IHRydWUpIHsKICAgICAgICBpZiAoc3RhdGUubG9hZGluZykgcmV0dXJuOwogICAgICAgIHN0
YXRlLmxvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0g
YXdhaXQgcmVxdWVzdCgnL3VzZXJzJyk7CiAgICAgICAgICBzZXRFcnJvcignJyk7CiAgICAgICAg
ICByZW5kZXIoZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICBpZiAoc2hv
d0Vycm9yKSBzZXRFcnJvcihlcnIubWVzc2FnZSk7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAg
ICAgIHN0YXRlLmxvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGNvbnN0
IHNsZWVwID0gbXMgPT4gbmV3IFByb21pc2UocmVzb2x2ZSA9PiBzZXRUaW1lb3V0KHJlc29sdmUs
IG1zKSk7CgogICAgICBhc3luYyBmdW5jdGlvbiBzbW9vdGhDbG9zZURpYWxvZyhkbGcpIHsKICAg
ICAgICBpZiAoIWRsZyB8fCAhZGxnLm9wZW4pIHJldHVybjsKICAgICAgICBkbGcuY2xhc3NMaXN0
LmFkZCgnZGxnLWNsb3NpbmcnKTsKICAgICAgICBhd2FpdCBzbGVlcCgxOTApOwogICAgICAgIGRs
Zy5jbGFzc0xpc3QucmVtb3ZlKCdkbGctY2xvc2luZycpOwogICAgICAgIGlmIChkbGcub3Blbikg
ZGxnLmNsb3NlKCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNob3dBc3luY092ZXJsYXkoY29u
dGFpbmVyKSB7CiAgICAgICAgaWYgKCFjb250YWluZXIpIHJldHVybiBudWxsOwogICAgICAgIGNv
bnN0IG9sZCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCc6c2NvcGUgPiAuYXN5bmMtb3Zlcmxh
eScpOwogICAgICAgIGlmIChvbGQpIG9sZC5yZW1vdmUoKTsKICAgICAgICBjb25zdCBlbCA9IGRv
Y3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICAgIGVsLmNsYXNzTmFtZSA9ICdhc3lu
Yy1vdmVybGF5JzsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGl2ZScsICdwb2xpdGUn
KTsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtYnVzeScsICd0cnVlJyk7CiAgICAgICAg
ZWwuaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImFzeW5jLXNwaW5uZXIiIGFyaWEtbGFiZWw9IuWk
hOeQhuS4rSI+PC9kaXY+JzsKICAgICAgICBjb250YWluZXIuYXBwZW5kQ2hpbGQoZWwpOwogICAg
ICAgIHJlcXVlc3RBbmltYXRpb25GcmFtZSgoKSA9PiBlbC5jbGFzc0xpc3QuYWRkKCdzaG93Jykp
OwogICAgICAgIHJldHVybiBlbDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gbWFya092ZXJsYXlT
dWNjZXNzKG92ZXJsYXlFbCkgewogICAgICAgIGlmICghb3ZlcmxheUVsKSByZXR1cm47CiAgICAg
ICAgb3ZlcmxheUVsLnNldEF0dHJpYnV0ZSgnYXJpYS1idXN5JywgJ2ZhbHNlJyk7CiAgICAgICAg
b3ZlcmxheUVsLmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJhc3luYy1jaGVjayIgYXJpYS1sYWJl
bD0i5bey5a6M5oiQIj48c3ZnIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tl
PSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMi44IiBzdHJva2UtbGluZWNhcD0icm91bmQi
IHN0cm9rZS1saW5lam9pbj0icm91bmQiPjxwYXRoIGQ9Ik01IDEzbDQgNEwxOSA3Ii8+PC9zdmc+
PC9kaXY+JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVtb3ZlQXN5bmNPdmVybGF5KG92ZXJs
YXlFbCwgY29udGFpbmVyLCBzaGFrZSA9IGZhbHNlKSB7CiAgICAgICAgaWYgKG92ZXJsYXlFbCkg
b3ZlcmxheUVsLnJlbW92ZSgpOwogICAgICAgIGlmIChzaGFrZSAmJiBjb250YWluZXIpIHsKICAg
ICAgICAgIGNvbnRhaW5lci5jbGFzc0xpc3QucmVtb3ZlKCdkbGctc2hha2UnKTsKICAgICAgICAg
IHZvaWQgY29udGFpbmVyLm9mZnNldFdpZHRoOwogICAgICAgICAgY29udGFpbmVyLmNsYXNzTGlz
dC5hZGQoJ2RsZy1zaGFrZScpOwogICAgICAgICAgc2V0VGltZW91dCgoKSA9PiBjb250YWluZXIu
Y2xhc3NMaXN0LnJlbW92ZSgnZGxnLXNoYWtlJyksIDM1MCk7CiAgICAgICAgfQogICAgICB9Cgog
ICAgICBhc3luYyBmdW5jdGlvbiBtdXRhdGUocGF0aCwgbWV0aG9kLCBib2R5LCBzdWNjZXNzTXNn
LCBvcHRzID0ge30pIHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuIG51bGw7CiAgICAg
ICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgY29uc3QgYnRuID0gb3B0cy5idG4gfHwgbnVs
bDsKICAgICAgICBjb25zdCBwcmV2VGV4dCA9IGJ0biA/IGJ0bi50ZXh0Q29udGVudCA6ICcnOwog
ICAgICAgIGlmIChidG4pIHsKICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9IHRydWU7CiAgICAgICAg
ICBpZiAob3B0cy5sb2FkaW5nVGV4dCkgYnRuLnRleHRDb250ZW50ID0gb3B0cy5sb2FkaW5nVGV4
dDsKICAgICAgICB9CiAgICAgICAgY29uc3Qgb3ZlcmxheSA9IG9wdHMub3ZlcmxheUNvbnRhaW5l
cgogICAgICAgICAgPyBzaG93QXN5bmNPdmVybGF5KG9wdHMub3ZlcmxheUNvbnRhaW5lciwgb3B0
cy5sb2FkaW5nVGl0bGUgfHwgb3B0cy5sb2FkaW5nVGV4dCB8fCAn5aSE55CG5Lit4oCmJywgb3B0
cy5sb2FkaW5nU3ViIHx8ICcnKQogICAgICAgICAgOiBudWxsOwogICAgICAgIHRyeSB7CiAgICAg
ICAgICBjb25zdCByZXMgPSBhd2FpdCByZXF1ZXN0KHBhdGgsIHsKICAgICAgICAgICAgbWV0aG9k
LAogICAgICAgICAgICBib2R5OiBib2R5ID09PSB1bmRlZmluZWQgPyB1bmRlZmluZWQgOiBKU09O
LnN0cmluZ2lmeShib2R5KQogICAgICAgICAgfSk7CiAgICAgICAgICBjb25zdCByZXN1bHQgPSBy
ZXMgfHwgeyBvazogdHJ1ZSB9OwogICAgICAgICAgaWYgKG92ZXJsYXkpIHsKICAgICAgICAgICAg
bWFya092ZXJsYXlTdWNjZXNzKG92ZXJsYXksIG9wdHMuc3VjY2Vzc1RpdGxlIHx8ICfmk43kvZzl
rozmiJAnLCBvcHRzLnN1Y2Nlc3NTdWIgfHwgJycpOwogICAgICAgICAgICBhd2FpdCBzbGVlcCg0
NTApOwogICAgICAgICAgfQogICAgICAgICAgaWYgKHR5cGVvZiBvcHRzLm9uU3VjY2VzcyA9PT0g
J2Z1bmN0aW9uJykgewogICAgICAgICAgICBhd2FpdCBvcHRzLm9uU3VjY2VzcyhyZXN1bHQpOwog
ICAgICAgICAgfQogICAgICAgICAgcmVtb3ZlQXN5bmNPdmVybGF5KG92ZXJsYXksIG9wdHMub3Zl
cmxheUNvbnRhaW5lciwgZmFsc2UpOwogICAgICAgICAgaWYgKHN1Y2Nlc3NNc2cpIHRvYXN0KHN1
Y2Nlc3NNc2cpOwogICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAgICAgIHJldHVybiBy
ZXN1bHQ7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICByZW1vdmVBc3luY092ZXJs
YXkob3ZlcmxheSwgb3B0cy5vdmVybGF5Q29udGFpbmVyLCB0cnVlKTsKICAgICAgICAgIHRvYXN0
KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJldHVybiBudWxsOwogICAgICAgIH0gZmlu
YWxseSB7CiAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAgICBpZiAoYnRuKSB7
CiAgICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9IGZhbHNlOwogICAgICAgICAgICBidG4udGV4dENv
bnRlbnQgPSBwcmV2VGV4dDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0KCiAgICAgIC8q
IFZpZXcgTW9kZSBUb2dnbGUgKi8KICAgICAgZnVuY3Rpb24gc2V0Vmlld01vZGUobW9kZSkgewog
ICAgICAgIHN0YXRlLnZpZXdNb2RlID0gbW9kZTsKICAgICAgICBjYXJkc0JveC5zdHlsZS5kaXNw
bGF5ID0gbW9kZSA9PT0gJ2NhcmQnID8gJ2dyaWQnIDogJ25vbmUnOwogICAgICAgIHRhYmxlQm94
LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAndGFibGUnID8gJ2Jsb2NrJyA6ICdub25lJzsKICAg
ICAgICAkKCcjbW9kZS1jYXJkJykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgbW9kZSA9PT0g
J2NhcmQnKTsKICAgICAgICAkKCcjbW9kZS10YWJsZScpLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2
ZScsIG1vZGUgPT09ICd0YWJsZScpOwogICAgICB9CiAgICAgICQoJyNtb2RlLWNhcmQnKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHNldFZpZXdNb2RlKCdjYXJkJykpOwogICAgICAk
KCcjbW9kZS10YWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc2V0Vmlld01v
ZGUoJ3RhYmxlJykpOwoKICAgICAgLyogTWFuYWdlIERyYXdlciAqLwogICAgICBmdW5jdGlvbiBv
cGVuRHJhd2VyKHVzZXIpIHsKICAgICAgICBzdGF0ZS5kcmF3ZXJVc2VyID0gdXNlci51c2VybmFt
ZTsKICAgICAgICAkKCcjZC1uYW1lJykudGV4dENvbnRlbnQgPSB1c2VyLnVzZXJuYW1lOwogICAg
ICAgICQoJyNkLXJvbGUnKS50ZXh0Q29udGVudCA9IGAke3VzZXIuaXNfYWRtaW4gPyAn566h55CG
5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke3BvcnRzVGV4dCh1c2VyKX1gOwogICAgICAgICQo
JyNkLW5vdGUnKS52YWx1ZSA9IHVzZXIubm90ZSB8fCAnJzsKICAgICAgICAkKCcjZC1xdW90YScp
LnZhbHVlID0gdXNlci5xdW90YV9nYiA/PyAwOwogICAgICAgICQoJyNkLW1vZGUnKS52YWx1ZSA9
IHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ25vcm1hbCcgOiAnY2FtcHVzJzsKICAgICAg
ICAkKCcjZC1leHAnKS52YWx1ZSA9IHVzZXIuaXNfYWRtaW4gPyAnJyA6ICh1c2VyLmV4cGlyZXNf
YXQgfHwgJycpOwoKICAgICAgICAkKCcjZC1leHAtZmllbGQnKS5zdHlsZS5kaXNwbGF5ID0gdXNl
ci5pc19hZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1kYW5nZXItem9uZScp
LnN0eWxlLmRpc3BsYXkgPSB1c2VyLmlzX2FkbWluID8gJ25vbmUnIDogJ2dyaWQnOwogICAgICAg
ICQoJyNkLXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVzZXIuZW5hYmxlZCA/ICflgZznlKjo
r6XnlKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CgogICAgICAgIGRyYXdlck1hc2suY2xhc3NM
aXN0LmFkZCgnb3BlbicpOwogICAgICAgIGRyYXdlci5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAg
ICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1oaWRkZW4nLCAnZmFsc2UnKTsKICAgICAg
fQoKICAgICAgZnVuY3Rpb24gY2xvc2VEcmF3ZXIoKSB7CiAgICAgICAgY2xvc2VEYXRlUGlja2Vy
KCk7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNlciA9IG51bGw7CiAgICAgICAgZHJhd2VyTWFzay5j
bGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLmNsYXNzTGlzdC5yZW1vdmUo
J29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0QXR0cmlidXRlKCdhcmlhLWhpZGRlbicsICd0cnVl
Jyk7CiAgICAgIH0KCiAgICAgIC8qIEN1c3RvbSAzLVN0ZXAgQ2FsZW5kYXIgUGlja2VyIChZZWFy
IDIwMjUtOTk5OSAtPiBNb250aCAtPiBEYXkpICovCiAgICAgIGNvbnN0IERQX01JTl9ZRUFSID0g
MjAyNTsKICAgICAgY29uc3QgRFBfTUFYX1lFQVIgPSA5OTk5OwogICAgICBjb25zdCBkcE1hc2sg
PSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdkaXYnKTsKICAgICAgZHBNYXNrLmNsYXNzTmFtZSA9
ICdkcC1tYXNrJzsKICAgICAgY29uc3QgZHBFbCA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2Rp
dicpOwogICAgICBkcEVsLmNsYXNzTmFtZSA9ICdkcC1wb3BvdmVyJzsKICAgICAgZHBFbC5zZXRB
dHRyaWJ1dGUoJ3JvbGUnLCAnZGlhbG9nJyk7CiAgICAgIGRwRWwuc2V0QXR0cmlidXRlKCdhcmlh
LWxhYmVsJywgJ+mAieaLqeWIsOacn+aXpeacnycpOwogICAgICBjb25zdCBkcCA9IHsgb3Blbjog
ZmFsc2UsIHRhcmdldDogbnVsbCwgbW9kZTogJ2RheScsIHZpZXdZZWFyOiAyMDI1LCB2aWV3TW9u
dGg6IDEsIHllYXJQYWdlU3RhcnQ6IDIwMjUgfTsKCiAgICAgIGZ1bmN0aW9uIHBhcnNlWW1kUGFy
dHMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5l
eGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1
cm4gW051bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pLCBOdW1iZXIobVszXSldOwogICAgICB9CiAg
ICAgIGZ1bmN0aW9uIGZtdFltZCh5LCBtLCBkKSB7CiAgICAgICAgcmV0dXJuIGAke1N0cmluZyh5
KS5wYWRTdGFydCg0LCAnMCcpfS0ke1N0cmluZyhtKS5wYWRTdGFydCgyLCAnMCcpfS0ke1N0cmlu
ZyhkKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gZGF5c0luTW9u
dGgoeSwgbSkgewogICAgICAgIHJldHVybiBuZXcgRGF0ZShEYXRlLlVUQyh5LCBtLCAwKSkuZ2V0
VVRDRGF0ZSgpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZERheXNDbGFtcGVkKHltZCwgZGVs
dGFEYXlzKSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBwYXJzZVltZFBhcnRzKHltZCk7CiAgICAg
ICAgaWYgKCFwYXJ0cykgcmV0dXJuIHltZDsKICAgICAgICBjb25zdCBkdCA9IG5ldyBEYXRlKERh
dGUuVVRDKHBhcnRzWzBdLCBwYXJ0c1sxXSAtIDEsIHBhcnRzWzJdICsgZGVsdGFEYXlzKSk7CiAg
ICAgICAgaWYgKGR0LmdldFVUQ0Z1bGxZZWFyKCkgPiBEUF9NQVhfWUVBUikgcmV0dXJuICc5OTk5
LTEyLTMxJzsKICAgICAgICByZXR1cm4gZm10WW1kKGR0LmdldFVUQ0Z1bGxZZWFyKCksIGR0Lmdl
dFVUQ01vbnRoKCkgKyAxLCBkdC5nZXRVVENEYXRlKCkpOwogICAgICB9CiAgICAgIGZ1bmN0aW9u
IGFkZFllYXJzQ2xhbXBlZCh5bWQsIGRlbHRhWWVhcnMpIHsKICAgICAgICBjb25zdCBwYXJ0cyA9
IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBhcnRzKSByZXR1cm4geW1kOwogICAg
ICAgIGNvbnN0IG55ID0gcGFydHNbMF0gKyBkZWx0YVllYXJzOwogICAgICAgIGlmIChueSA+IERQ
X01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAgICAgIGNvbnN0IG5kID0gTWF0aC5t
aW4ocGFydHNbMl0sIGRheXNJbk1vbnRoKG55LCBwYXJ0c1sxXSkpOwogICAgICAgIHJldHVybiBm
bXRZbWQobnksIHBhcnRzWzFdLCBuZCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24geWVhclBhZ2VT
dGFydEZvcih5ZWFyKSB7CiAgICAgICAgY29uc3QgY2xhbXBlZCA9IE1hdGgubWF4KERQX01JTl9Z
RUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgeWVhcikpOwogICAgICAgIGNvbnN0IHN0YXJ0ID0g
RFBfTUlOX1lFQVIgKyBNYXRoLmZsb29yKChjbGFtcGVkIC0gRFBfTUlOX1lFQVIpIC8gMTIpICog
MTI7CiAgICAgICAgcmV0dXJuIE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIHN0YXJ0KTsKICAg
ICAgfQogICAgICBmdW5jdGlvbiBwb3NpdGlvbkRhdGVQaWNrZXIoKSB7CiAgICAgICAgaWYgKCFk
cC5vcGVuIHx8ICFkcC50YXJnZXQpIHJldHVybjsKICAgICAgICBjb25zdCByZWN0ID0gZHAudGFy
Z2V0LmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAgICAgIGNvbnN0IHB3ID0gMjk2OwogICAg
ICAgIGNvbnN0IHBoID0gZHBFbC5vZmZzZXRIZWlnaHQgfHwgMzIwOwogICAgICAgIGNvbnN0IGxl
ZnQgPSBNYXRoLm1heCgxMiwgTWF0aC5taW4od2luZG93LmlubmVyV2lkdGggLSBwdyAtIDEyLCBy
ZWN0LmxlZnQpKTsKICAgICAgICBjb25zdCBzcGFjZUJlbG93ID0gd2luZG93LmlubmVySGVpZ2h0
IC0gcmVjdC5ib3R0b207CiAgICAgICAgY29uc3QgdG9wID0gc3BhY2VCZWxvdyA+PSBwaCArIDEw
CiAgICAgICAgICA/IHJlY3QuYm90dG9tICsgNgogICAgICAgICAgOiBNYXRoLm1heCgxMiwgcmVj
dC50b3AgLSBwaCAtIDYpOwogICAgICAgIGRwRWwuc3R5bGUubGVmdCA9IGAke01hdGgucm91bmQo
bGVmdCl9cHhgOwogICAgICAgIGRwRWwuc3R5bGUudG9wID0gYCR7TWF0aC5yb3VuZCh0b3ApfXB4
YDsKICAgICAgfQogICAgICBmdW5jdGlvbiByZW5kZXJEYXRlUGlja2VyKCkgewogICAgICAgIGNv
bnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAgICAgY29uc3QgdFBhcnRzID0gcGFyc2VZ
bWRQYXJ0cyh0b2RheUNuKSB8fCBbMjAyNSwgMSwgMV07CiAgICAgICAgY29uc3QgW3RZLCB0TV0g
PSB0UGFydHM7CiAgICAgICAgY29uc3QgbWluQWN0aXZlWWVhciA9IE1hdGgubWF4KERQX01JTl9Z
RUFSLCB0WSk7CiAgICAgICAgY29uc3Qgc2VsVmFsID0gZHAudGFyZ2V0ID8gZHAudGFyZ2V0LnZh
bHVlLnRyaW0oKSA6ICcnOwogICAgICAgIGNvbnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhz
ZWxWYWwpOwogICAgICAgIGxldCBoZWFkSHRtbCA9ICcnOwogICAgICAgIGxldCBib2R5SHRtbCA9
ICcnOwoKICAgICAgICBpZiAoZHAubW9kZSA9PT0gJ3llYXInKSB7CiAgICAgICAgICBjb25zdCBz
dGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBk
cC55ZWFyUGFnZVN0YXJ0KSk7CiAgICAgICAgICBkcC55ZWFyUGFnZVN0YXJ0ID0gc3RhcnQ7CiAg
ICAgICAgICBjb25zdCBlbmQgPSBzdGFydCArIDExOwogICAgICAgICAgaGVhZEh0bWwgPSBgCiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRv
biBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieS0xMDAiIHRpdGxl
PSLliY0gMTAwIOW5tCIgJHtzdGFydCA8PSBEUF9NSU5fWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+
wqs8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEyIiB0aXRsZT0i5LiK5LiA6aG1IiAke3N0YXJ0IDw9IERQ
X01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8L2J1dHRvbj4KICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJkcC1yYW5nZS1sYWJlbCI+JHtzdGFydH3igJMk
e2VuZH08L3NwYW4+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+CiAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1k
cD0ieSsxMiIgdGl0bGU9IuS4i+S4gOmhtSIgJHtlbmQgPj0gRFBfTUFYX1lFQVIgPyAnZGlzYWJs
ZWQnIDogJyd9PuKAujwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWlj
b24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InkrMTAwIiB0aXRsZT0i5ZCOIDEwMCDlubQi
ICR7ZW5kID49IERQX01BWF9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7CuzwvYnV0dG9uPgogICAg
ICAgICAgICA8L2Rpdj5gOwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZv
ciAobGV0IHkgPSBzdGFydDsgeSA8PSBlbmQ7IHkrKykgewogICAgICAgICAgICBjb25zdCBkaXNh
YmxlZCA9IHkgPCB0WTsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQ
YXJ0c1swXSA9PT0geTsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHkgPT09IHRZOwogICAg
ICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJkcC1jZWxsJHtpc1RvZGF5ID8gJyBp
cy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3RlZCcgOiAnJ30iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kcC15ZWFyPSIke3l9IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke3l9
PC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNz
PSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0gZWxzZSBp
ZiAoZHAubW9kZSA9PT0gJ21vbnRoJykgewogICAgICAgICAgY29uc3QgY2FuUHJldlllYXIgPSBk
cC52aWV3WWVhciA+IG1pbkFjdGl2ZVllYXI7CiAgICAgICAgICBjb25zdCBjYW5OZXh0WWVhciA9
IGRwLnZpZXdZZWFyIDwgRFBfTUFYX1lFQVI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0i
bXktcHJldiIgdGl0bGU9IuS4iuS4gOW5tCIgJHtjYW5QcmV2WWVhciA/ICcnIDogJ2Rpc2FibGVk
J30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIg
dHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ0by15ZWFyIiB0aXRsZT0i6YCJ5oup5bm05Lu9Ij4ke2Rw
LnZpZXdZZWFyfeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29u
LWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1uZXh0IiB0aXRsZT0i5LiL5LiA5bm0IiAk
e2Nhbk5leHRZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLo8L2J1dHRvbj5gOwogICAgICAgICAg
Y29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IG0gPSAxOyBtIDw9IDEyOyBtKysp
IHsKICAgICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52
aWV3WWVhciA9PT0gdFkgJiYgbSA8IHRNKTsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSBzZWxQ
YXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0gZHAudmlld1llYXIgJiYgc2VsUGFydHNbMV0gPT09IG07
CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSBkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA9PT0g
dE07CiAgICAgICAgICAgIGNlbGxzLnB1c2goYDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9k
YXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNTZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWRwLW1vbnRoPSIke219IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6
ICcnfT4ke2195pyIPC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9
IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAg
ICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBhdE1pbk1vbnRoID0gZHAudmlld1llYXIgPCB0
WSB8fCAoZHAudmlld1llYXIgPT09IHRZICYmIGRwLnZpZXdNb250aCA8PSB0TSkgfHwgKGRwLnZp
ZXdZZWFyIDw9IERQX01JTl9ZRUFSICYmIGRwLnZpZXdNb250aCA8PSAxKTsKICAgICAgICAgIGNv
bnN0IGF0TWF4TW9udGggPSBkcC52aWV3WWVhciA+PSBEUF9NQVhfWUVBUiAmJiBkcC52aWV3TW9u
dGggPj0gMTI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibS1wcmV2IiB0aXRsZT0i5LiK
5Liq5pyIIiAke2F0TWluTW9udGggPyAnZGlzYWJsZWQnIDogJyd9PuKAuTwvYnV0dG9uPgogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJkcC10aXRsZS1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRv
biBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InRvLXllYXIiIHRp
dGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0PC9idXR0b24+CiAgICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InRv
LW1vbnRoIiB0aXRsZT0i6YCJ5oup5pyI5Lu9Ij4ke2RwLnZpZXdNb250aH3mnIg8L2J1dHRvbj4K
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRu
IiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0tbmV4dCIgdGl0bGU9IuS4i+S4quaciCIgJHthdE1h
eE1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7igLo8L2J1dHRvbj5gOwogICAgICAgICAgY29uc3Qg
Zmlyc3REYXkgPSBuZXcgRGF0ZShEYXRlLlVUQyhkcC52aWV3WWVhciwgZHAudmlld01vbnRoIC0g
MSwgMSkpLmdldFVUQ0RheSgpOwogICAgICAgICAgY29uc3QgdG90YWxEYXlzID0gZGF5c0luTW9u
dGgoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCk7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtd
OwogICAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBmaXJzdERheTsgaSsrKSBjZWxscy5wdXNo
KCc8c3Bhbj48L3NwYW4+Jyk7CiAgICAgICAgICBmb3IgKGxldCBkID0gMTsgZCA8PSB0b3RhbERh
eXM7IGQrKykgewogICAgICAgICAgICBjb25zdCB5bWQgPSBmbXRZbWQoZHAudmlld1llYXIsIGRw
LnZpZXdNb250aCwgZCk7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0geW1kIDwgdG9kYXlD
bjsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHltZCA9PT0gdG9kYXlDbjsKICAgICAgICAg
ICAgY29uc3QgaXNTZWwgPSB5bWQgPT09IHNlbFZhbDsKICAgICAgICAgICAgY2VsbHMucHVzaChg
PGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMtdG9kYXknIDogJyd9JHtpc1Nl
bCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24iIGRhdGEtZHAtZGF5PSIke3lt
ZH0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7ZH08L2J1dHRvbj5gKTsKICAgICAg
ICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYAogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC13
ZWVrZGF5cyI+PHNwYW4+5pelPC9zcGFuPjxzcGFuPuS4gDwvc3Bhbj48c3Bhbj7kuow8L3NwYW4+
PHNwYW4+5LiJPC9zcGFuPjxzcGFuPuWbmzwvc3Bhbj48c3Bhbj7kupQ8L3NwYW4+PHNwYW4+5YWt
PC9zcGFuPjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1kYXlzIj4ke2NlbGxzLmpv
aW4oJycpfTwvZGl2PmA7CiAgICAgICAgfQoKICAgICAgICBkcEVsLmlubmVySFRNTCA9IGAKICAg
ICAgICAgIDxkaXYgY2xhc3M9ImRwLWhlYWQiPiR7aGVhZEh0bWx9PC9kaXY+CiAgICAgICAgICAk
e2JvZHlIdG1sfQogICAgICAgICAgPGRpdiBjbGFzcz0iZHAtZm9vdCI+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRwLXF1aWNrLWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMzAiPiszMOWkqTwvYnV0
dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0
dG9uIiBkYXRhLWRwLXF1aWNrPSI5MCI+Kzkw5aSpPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9IjF5
Ij4rMeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iZHAtcXVpY2stYnRuIGNsZWFyIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9ImNs
ZWFyIj7msLjkuI3ov4fmnJ88L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgcG9z
aXRpb25EYXRlUGlja2VyKCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gb3BlbkRhdGVQaWNrZXIo
aW5wdXRFbCkgewogICAgICAgIGNvbnN0IHRvZGF5UGFydHMgPSBwYXJzZVltZFBhcnRzKGdldFRv
ZGF5Q24oKSkgfHwgWzIwMjUsIDEsIDFdOwogICAgICAgIGNvbnN0IHNlbFBhcnRzID0gcGFyc2VZ
bWRQYXJ0cyhpbnB1dEVsLnZhbHVlLnRyaW0oKSk7CiAgICAgICAgY29uc3QgYmFzZSA9IHNlbFBh
cnRzIHx8IHRvZGF5UGFydHM7CiAgICAgICAgZHAudGFyZ2V0ID0gaW5wdXRFbDsKICAgICAgICBk
cC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwg
YmFzZVswXSkpOwogICAgICAgIGRwLnZpZXdNb250aCA9IE1hdGgubWF4KDEsIE1hdGgubWluKDEy
LCBiYXNlWzFdKSk7CiAgICAgICAgZHAueWVhclBhZ2VTdGFydCA9IHllYXJQYWdlU3RhcnRGb3Io
ZHAudmlld1llYXIpOwogICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICBkcC5vcGVuID0g
dHJ1ZTsKCiAgICAgICAgY29uc3QgaG9zdCA9IGlucHV0RWwuY2xvc2VzdCgnZGlhbG9nJykgfHwg
ZG9jdW1lbnQuYm9keTsKICAgICAgICBpZiAoZHBNYXNrLnBhcmVudE5vZGUgIT09IGhvc3QpIGhv
c3QuYXBwZW5kQ2hpbGQoZHBNYXNrKTsKICAgICAgICBpZiAoZHBFbC5wYXJlbnROb2RlICE9PSBo
b3N0KSBob3N0LmFwcGVuZENoaWxkKGRwRWwpOwogICAgICAgIGRwTWFzay5jbGFzc0xpc3QuYWRk
KCdvcGVuJyk7CiAgICAgICAgZHBFbC5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgcmVu
ZGVyRGF0ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGNsb3NlRGF0ZVBpY2tlcigp
IHsKICAgICAgICBpZiAoIWRwLm9wZW4pIHJldHVybjsKICAgICAgICBkcC5vcGVuID0gZmFsc2U7
CiAgICAgICAgZHAudGFyZ2V0ID0gbnVsbDsKICAgICAgICBkcE1hc2suY2xhc3NMaXN0LnJlbW92
ZSgnb3BlbicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICB9
CgogICAgICBkcE1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBjbG9zZURhdGVQaWNrZXIp
OwogICAgICB3aW5kb3cuYWRkRXZlbnRMaXN0ZW5lcigncmVzaXplJywgcG9zaXRpb25EYXRlUGlj
a2VyKTsKICAgICAgZHBFbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAg
IGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbicpOwogICAgICAgIGlmICghYnRu
IHx8IGJ0bi5kaXNhYmxlZCkgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0YXNldC5kcCkgewog
ICAgICAgICAgY29uc3QgYWN0ID0gYnRuLmRhdGFzZXQuZHA7CiAgICAgICAgICBpZiAoYWN0ID09
PSAndG8teWVhcicpIHsgZHAueWVhclBhZ2VTdGFydCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmll
d1llYXIpOyBkcC5tb2RlID0gJ3llYXInOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd0
by1tb250aCcpIHsgZHAubW9kZSA9ICdtb250aCc7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9
PT0gJ3ktMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRw
LnllYXJQYWdlU3RhcnQgLSAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5LTEy
JykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQYWdl
U3RhcnQgLSAxMik7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3krMTInKSB7IGRwLnll
YXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0
ICsgMTIpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5KzEwMCcpIHsgZHAueWVhclBh
Z2VTdGFydCA9IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAx
MDApOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1wcmV2JykgeyBkcC52aWV3WWVh
ciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBkcC52aWV3WWVhciAtIDEpOyB9CiAgICAgICAgICBl
bHNlIGlmIChhY3QgPT09ICdteS1uZXh0JykgeyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQX01B
WF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdt
LXByZXYnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEpIHsgZHAudmlld1ll
YXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmlld1llYXIgLSAxKTsgZHAudmlld01vbnRo
ID0gMTI7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggLT0gMTsKICAgICAgICAgIH0g
ZWxzZSBpZiAoYWN0ID09PSAnbS1uZXh0JykgewogICAgICAgICAgICBpZiAoZHAudmlld01vbnRo
ID09PSAxMikgeyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVh
ciArIDEpOyBkcC52aWV3TW9udGggPSAxOyB9CiAgICAgICAgICAgIGVsc2UgZHAudmlld01vbnRo
ICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgICByZW5kZXJEYXRlUGlja2VyKCk7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kcFllYXIpIHsKICAg
ICAgICAgIGRwLnZpZXdZZWFyID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRwWWVhcik7CiAgICAgICAg
ICBkcC5tb2RlID0gJ21vbnRoJzsKICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAg
ICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwTW9udGgpIHsK
ICAgICAgICAgIGRwLnZpZXdNb250aCA9IE51bWJlcihidG4uZGF0YXNldC5kcE1vbnRoKTsKICAg
ICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwRGF5KSB7
CiAgICAgICAgICBpZiAoZHAudGFyZ2V0KSBkcC50YXJnZXQudmFsdWUgPSBidG4uZGF0YXNldC5k
cERheTsKICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBRdWljaykgewogICAgICAgICAgY29uc3Qg
cSA9IGJ0bi5kYXRhc2V0LmRwUXVpY2s7CiAgICAgICAgICBjb25zdCB0b2RheUNuID0gZ2V0VG9k
YXlDbigpOwogICAgICAgICAgaWYgKGRwLnRhcmdldCkgewogICAgICAgICAgICBpZiAocSA9PT0g
J2NsZWFyJykgZHAudGFyZ2V0LnZhbHVlID0gJyc7CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09
ICczMCcpIGRwLnRhcmdldC52YWx1ZSA9IGFkZERheXNDbGFtcGVkKHRvZGF5Q24sIDMwKTsKICAg
ICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzkwJykgZHAudGFyZ2V0LnZhbHVlID0gYWRkRGF5c0Ns
YW1wZWQodG9kYXlDbiwgOTApOwogICAgICAgICAgICBlbHNlIGlmIChxID09PSAnMXknKSBkcC50
YXJnZXQudmFsdWUgPSBhZGRZZWFyc0NsYW1wZWQodG9kYXlDbiwgMSk7CiAgICAgICAgICB9CiAg
ICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgWycj
ZC1leHAnLCAnI2MtZXhwJ10uZm9yRWFjaChzZWwgPT4gewogICAgICAgIGNvbnN0IGVsID0gJChz
ZWwpOwogICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gb3BlbkRhdGVQ
aWNrZXIoZWwpKTsKICAgICAgICBlbC5hZGRFdmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7
CiAgICAgICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicgfHwgZS5rZXkgPT09ICcgJykgewogICAg
ICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAgIG9wZW5EYXRlUGlja2VyKGVs
KTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgfSk7CgogICAgICBjcmVhdGVEaWFsb2cu
YWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAgICAgICAgaWYgKHN0YXRlLmJ1c3kp
IHsgZS5wcmV2ZW50RGVmYXVsdCgpOyByZXR1cm47IH0KICAgICAgICBpZiAoZHAub3Blbikgewog
ICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7
CiAgICAgICAgfQogICAgICB9KTsKICAgICAgW2RlbGV0ZURpYWxvZywgcmVzZXREaWFsb2ddLmZv
ckVhY2goZGxnID0+IHsKICAgICAgICBkbGcuYWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9
PiB7CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAg
IH0pOwogICAgICB9KTsKICAgICAgY3JlYXRlRGlhbG9nLmFkZEV2ZW50TGlzdGVuZXIoJ2Nsb3Nl
JywgY2xvc2VEYXRlUGlja2VyKTsKCiAgICAgIGRyYXdlck1hc2suYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUuYnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAg
ICQoJyNkLWNsb3NlJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7IGlmICghc3Rh
dGUuYnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAgICQoJyNkLWV4cC1jbGVhcicpLmFkZEV2
ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcjZC1leHAnKS52YWx1ZSA9ICcnOyBjbG9z
ZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgIGRvY3VtZW50LmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRv
d24nLCBlID0+IHsKICAgICAgICBpZiAoZS5rZXkgPT09ICdFc2NhcGUnKSB7CiAgICAgICAgICBp
ZiAoZHAub3BlbikgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAg
IGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CiAgICAg
ICAgICBpZiAoc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVsbCAmJiAhcmVzZXREaWFsb2cub3BlbiAm
JiAhZGVsZXRlRGlhbG9nLm9wZW4gJiYgIXJlc2V0UmVzdWx0RGlhbG9nLm9wZW4pIHsKICAgICAg
ICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0pOwoKICAg
ICAgJCgnI2RyYXdlci1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9
PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0
ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAg
ICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gdXNlci5pc19h
ZG1pbiA/ICcnIDogJCgnI2QtZXhwJykudmFsdWUudHJpbSgpOwogICAgICAgIGlmIChleHBpcmVz
QXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAg
IHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTk
u73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQog
ICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICBxdW90YV9nYjogTnVtYmVyKCQoJyNk
LXF1b3RhJykudmFsdWUpLAogICAgICAgICAgbm90ZTogJCgnI2Qtbm90ZScpLnZhbHVlLnRyaW0o
KSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAgIHN1Yl9tb2RlOiAk
KCcjZC1tb2RlJykudmFsdWUKICAgICAgICB9OwogICAgICAgIGF3YWl0IG11dGF0ZSgKICAgICAg
ICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3Byb2ZpbGVg
LAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHBheWxvYWQsCiAgICAgICAgICBg5bey5pu0
5pawICR7dXNlci51c2VybmFtZX0g55qE6LWE5paZYCwKICAgICAgICAgIHsKICAgICAgICAgICAg
YnRuOiAkKCcjZC1zYXZlJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCm
JywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjogZHJhd2VyRWwsCiAgICAgICAgICAgIGxv
YWRpbmdUaXRsZTogJ+ato+WcqOS/neWtmOi1hOaWmeKApicsCiAgICAgICAgICAgIGxvYWRpbmdT
dWI6ICfmraPlnKjlhpnlhaXmlbDmja7lupPlubbmm7TmlrDnlKjmiLforqLpmIUnLAogICAgICAg
ICAgICBzdWNjZXNzVGl0bGU6ICfotYTmlpnlt7Lkv53lrZgnLAogICAgICAgICAgICBvblN1Y2Nl
c3M6ICgpID0+IGNsb3NlRHJhd2VyKCkKICAgICAgICAgIH0KICAgICAgICApOwogICAgICB9KTsK
CiAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5j
ICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNl
cm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2VyLmlz
X2FkbWluKSByZXR1cm47CiAgICAgICAgY29uc3QgbmV4dEVuYWJsZWQgPSAhdXNlci5lbmFibGVk
OwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtl
bmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3N0YXR1c2AsCiAgICAgICAgICAnUEFU
Q0gnLAogICAgICAgICAgeyBlbmFibGVkOiBuZXh0RW5hYmxlZCB9LAogICAgICAgICAgYOeUqOaI
tyAke3VzZXIudXNlcm5hbWV9IOW3siR7bmV4dEVuYWJsZWQgPyAn5ZCv55SoJyA6ICflgZznlKgn
fWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2QtdG9nZ2xlLWJ0bicpLAogICAg
ICAgICAgICBsb2FkaW5nVGV4dDogbmV4dEVuYWJsZWQgPyAn5ZCv55So5Lit4oCmJyA6ICflgZzn
lKjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSB7CiAgICAg
ICAgICBjb25zdCB1cGRhdGVkID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09
IHVzZXIudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHVwZGF0ZWQpICQoJyNkLXRvZ2dsZS1idG4n
KS50ZXh0Q29udGVudCA9IHVwZGF0ZWQuZW5hYmxlZCA/ICflgZznlKjor6XnlKjmiLcnIDogJ+WQ
r+eUqOivpeeUqOaItyc7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgICQoJyNkLXJlc2V0LWJ0
bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXIg
PSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7
CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVybjsKICAgICAgICAkKCcj
cmVzZXQtY29weScpLnRleHRDb250ZW50ID0gYOehruiupOmHjee9riAke3VzZXIudXNlcm5hbWV9
IOeahOiuoumYheWcsOWdgOS4juiKgueCueWvhueggeWQl++8n+mHjee9ruWQjuaXp+iuoumYhemT
vuaOpeWSjOaXp+WvhueggeWwhueri+WNs+WkseaViO+8jOW3sui/nuaOpeiuvuWkh+S8mumprOS4
iuaWree9keOAgmA7CiAgICAgICAgcmVzZXREaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgIH0pOwoK
ICAgICAgJCgnI3Jlc2V0LWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5j
ICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRyYXdlclVzZXI7CiAgICAg
ICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGF3YWl0IG11dGF0ZSgKICAgICAgICAg
IGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfS9yZXNldC1jcmVkZW50aWFs
c2AsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICB7fSwKICAgICAgICAgICcnLAogICAgICAg
ICAgewogICAgICAgICAgICBidG46ICQoJyNyZXNldC1jb25maXJtJyksCiAgICAgICAgICAgIGxv
YWRpbmdUZXh0OiAn6YeN572u5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjog
cmVzZXREaWFsb2csCiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+ato+WcqOmHjee9ruWHreaN
ruKApicsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjova7mjaLorqLpmIXku6TniYzk
uI7oioLngrnlr4bnoIEnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICflh63mja7lt7Lph43n
va4nLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5jIHJlcyA9PiB7CiAgICAgICAgICAgICAg
YXdhaXQgc21vb3RoQ2xvc2VEaWFsb2cocmVzZXREaWFsb2cpOwogICAgICAgICAgICAgIHN0YXRl
LnJlc2V0UmVzdWx0VXJsID0gcmVzLnN1YnNjcmlwdGlvbiB8fCAnJzsKICAgICAgICAgICAgICAk
KCcjcmVzZXQtcmVzdWx0LWNvcHknKS50ZXh0Q29udGVudCA9IGDlt7Lph43nva4gJHt1c2VybmFt
ZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB77yM5pen5Yet6K+B5bey56uL5Y2z5aSx
5pWI44CCYDsKICAgICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LXVybCcpLnRleHRDb250ZW50
ID0gc3RhdGUucmVzZXRSZXN1bHRVcmw7CiAgICAgICAgICAgICAgaWYgKHN0YXRlLnJlc2V0UmVz
dWx0VXJsKSB7CiAgICAgICAgICAgICAgICBhd2FpdCBjb3B5VGV4dChzdGF0ZS5yZXNldFJlc3Vs
dFVybCwgYCR7dXNlcm5hbWV9IOeahOaWsOiuoumYheWcsOWdgOW3suiHquWKqOWkjeWItmApOwog
ICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICB0b2FzdChgJHt1c2VybmFtZX0g
55qE6K6i6ZiF5LiO5a+G56CB5bey6YeN572uYCk7CiAgICAgICAgICAgICAgfQogICAgICAgICAg
ICAgIHJlc2V0UmVzdWx0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAgICAgICB9CiAgICAgICAg
ICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAkKCcjcmVzZXQtcmVzdWx0LWNvcHktYnRu
JykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgaWYgKHN0YXRlLnJl
c2V0UmVzdWx0VXJsKSBjb3B5VGV4dChzdGF0ZS5yZXNldFJlc3VsdFVybCwgJ+aWsOiuoumYheWc
sOWdgOW3suWkjeWIticpOwogICAgICB9KTsKCiAgICAgICQoJyNkLWRlbGV0ZS1idG4nKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUu
dXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAg
IGlmICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgJCgnI2RlbGV0ZS1j
b3B5JykudGV4dENvbnRlbnQgPSBg5Yig6ZmkICR7dXNlci51c2VybmFtZX0g5ZCO77yM5YW26K6i
6ZiF5Zyw5Z2A5ZKMIEh5c3RlcmlhMiAvIFRVSUMg5Yet5o2u5bCG56uL5Y2z5aSx5pWI77yM5q2k
5pON5L2c5LiN5Y+v5pKk6ZSA44CCYDsKICAgICAgICBkZWxldGVEaWFsb2cuc2hvd01vZGFsKCk7
CiAgICAgIH0pOwoKICAgICAgJCgnI2RlbGV0ZS1jb25maXJtJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlcm5hbWUgPSBzdGF0ZS5kcmF3
ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5hbWUpIHJldHVybjsKICAgICAgICBhd2FpdCBtdXRh
dGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXJuYW1lKX1gLAog
ICAgICAgICAgJ0RFTEVURScsCiAgICAgICAgICB1bmRlZmluZWQsCiAgICAgICAgICBg55So5oi3
ICR7dXNlcm5hbWV9IOW3suWIoOmZpGAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgn
I2RlbGV0ZS1jb25maXJtJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5Yig6Zmk5Lit4oCm
JywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjogZGVsZXRlRGlhbG9nLAogICAgICAgICAg
ICBsb2FkaW5nVGl0bGU6IGDmraPlnKjliKDpmaQgJHt1c2VybmFtZX3igKZgLAogICAgICAgICAg
ICBsb2FkaW5nU3ViOiAn5q2j5Zyo5riF55CG5pWw5o2u5bqT6K6w5b2V5bm25Zue5pS256uv5Y+j
JywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So5oi35bey5Yig6ZmkJywKICAgICAgICAg
ICAgb25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAgICAgICAgICAgYXdhaXQgc21vb3RoQ2xv
c2VEaWFsb2coZGVsZXRlRGlhbG9nKTsKICAgICAgICAgICAgICBjbG9zZURyYXdlcigpOwogICAg
ICAgICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAvKiBDYXJk
ICYgVGFibGUgQ2xpY2sgRGVsZWdhdGlvbiAqLwogICAgICBmdW5jdGlvbiBoYW5kbGVVc2VyQWN0
aW9uKGUpIHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1hY3Rp
b25dJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBjb25zdCB1c2VyID0gc3Rh
dGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IGJ0bi5kYXRhc2V0LnVzZXIpOwogICAg
ICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0YXNldC5hY3Rpb24gPT09
ICdjb3B5JykgewogICAgICAgICAgY29weVRleHQodXNlci5zdWJzY3JpcHRpb24sIGAke3VzZXIu
dXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOW3suWkjeWItmApOwogICAgICAgIH0gZWxzZSBpZiAo
YnRuLmRhdGFzZXQuYWN0aW9uID09PSAnbWFuYWdlJykgewogICAgICAgICAgb3BlbkRyYXdlcih1
c2VyKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgY2FyZHNCb3guYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBoYW5kbGVVc2VyQWN0aW9uKTsKICAgICAgdGFibGVCb2R5LmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CgogICAgICAvKiBDcmVhdGUgVXNlciBEaWFs
b2cgKi8KICAgICAgJCgnI2FkZC11c2VyLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gewogICAgICAgICQoJyNjLXVzZXJuYW1lJykudmFsdWUgPSAnJzsKICAgICAgICAkKCcj
Yy1xdW90YScpLnZhbHVlID0gJzEwMCc7CiAgICAgICAgJCgnI2Mtbm90ZScpLnZhbHVlID0gJyc7
CiAgICAgICAgJCgnI2MtbW9kZScpLnZhbHVlID0gJ2NhbXB1cyc7CiAgICAgICAgJCgnI2MtZXhw
JykudmFsdWUgPSAnJzsKICAgICAgICBjcmVhdGVEaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgICAg
JCgnI2MtdXNlcm5hbWUnKS5mb2N1cygpOwogICAgICB9KTsKICAgICAgJCgnI2MtZXhwLWNsZWFy
JykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7ICQoJyNjLWV4cCcpLnZhbHVlID0g
Jyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAgJCgnI2NyZWF0ZS1mb3JtJykuYWRkRXZl
bnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVs
dCgpOwogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gJCgnI2MtdXNlcm5hbWUnKS52YWx1ZS50cmlt
KCk7CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gJCgnI2MtZXhwJykudmFsdWUudHJpbSgpOwog
ICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGly
ZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7vvIzo
r7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB1c2Vy
bmFtZSwKICAgICAgICAgIHF1b3RhX2diOiBOdW1iZXIoJCgnI2MtcXVvdGEnKS52YWx1ZSksCiAg
ICAgICAgICBub3RlOiAkKCcjYy1ub3RlJykudmFsdWUudHJpbSgpLAogICAgICAgICAgZXhwaXJl
c19hdDogZXhwaXJlc0F0LAogICAgICAgICAgc3ViX21vZGU6ICQoJyNjLW1vZGUnKS52YWx1ZQog
ICAgICAgIH07CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy91c2VycycsCiAgICAg
ICAgICAnUE9TVCcsCiAgICAgICAgICBwYXlsb2FkLAogICAgICAgICAgYOeUqOaItyAke3VzZXJu
YW1lfSDlt7LliJvlu7pgLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNjLXN1Ym1p
dCcpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+WIm+W7uuS4reKApicsCiAgICAgICAgICAg
IG92ZXJsYXlDb250YWluZXI6IGNyZWF0ZURpYWxvZywKICAgICAgICAgICAgbG9hZGluZ1RpdGxl
OiBg5q2j5Zyo5Yib5bu6ICR7dXNlcm5hbWV94oCmYCwKICAgICAgICAgICAgbG9hZGluZ1N1Yjog
J+ato+WcqOWGmeWFpeaVsOaNruW6k+W5tueUn+aIkOWPjOWNj+iuruiKgueCueS4juiuoumYhScs
CiAgICAgICAgICAgIHN1Y2Nlc3NUaXRsZTogJ+eUqOaIt+W3suWIm+W7uicsCiAgICAgICAgICAg
IG9uU3VjY2VzczogYXN5bmMgKCkgPT4gewogICAgICAgICAgICAgIGF3YWl0IHNtb290aENsb3Nl
RGlhbG9nKGNyZWF0ZURpYWxvZyk7CiAgICAgICAgICAgIH0KICAgICAgICAgIH0KICAgICAgICAp
OwogICAgICB9KTsKCiAgICAgIC8qIERpYWxvZyBjbG9zZSBidXR0b25zICovCiAgICAgICQkKCdb
ZGF0YS1jbG9zZV0nKS5mb3JFYWNoKGJ0biA9PiB7CiAgICAgICAgYnRuLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICAgY29uc3QgZGxnID0gJChgIyR7YnRuLmRhdGFz
ZXQuY2xvc2V9YCk7CiAgICAgICAgICBpZiAoZGxnICYmIGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsK
ICAgICAgICB9KTsKICAgICAgfSk7CgogICAgICAvKiBTZXR0aW5ncyBGb3JtICovCiAgICAgIGZ1
bmN0aW9uIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpIHsKICAgICAgICBjb25zdCBzdyA9ICQoJyNz
ZXQtYXV0by1kaXNhYmxlJyk7CiAgICAgICAgc3cuY2xhc3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0
ZS5hdXRvRGlzYWJsZSk7CiAgICAgICAgc3cuc2V0QXR0cmlidXRlKCdhcmlhLWNoZWNrZWQnLCBT
dHJpbmcoc3RhdGUuYXV0b0Rpc2FibGUpKTsKICAgICAgfQogICAgICAkKCcjc2V0LWF1dG8tZGlz
YWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLmF1
dG9EaXNhYmxlID0gIXN0YXRlLmF1dG9EaXNhYmxlOwogICAgICAgIHN0YXRlLnNldHRpbmdzRGly
dHkgPSB0cnVlOwogICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICB9KTsKICAg
ICAgJCgnI3NldC1xdW90YS10YicpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4geyBz
dGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7CiAgICAgICQoJyNzZXQtcmVzZXQtZGF5Jyku
YWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7IHN0YXRlLnNldHRpbmdzRGlydHkgPSB0
cnVlOyB9KTsKCiAgICAgICQoJyNzZXR0aW5ncy1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3Vi
bWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNv
bnN0IHF1b3RhVGIgPSBOdW1iZXIoJCgnI3NldC1xdW90YS10YicpLnZhbHVlKTsKICAgICAgICBj
b25zdCByZXNldERheSA9IHBhcnNlSW50KCQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUsIDEwKTsK
ICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShxdW90YVRiKSB8fCBxdW90YVRiIDw9IDApIHsK
ICAgICAgICAgIHRvYXN0KCfmnI3liqHlmajmnIjmtYHph4/kuIrpmZDlv4XpobvlpKfkuo4gMCcs
IHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoIU51bWJlci5p
c0ludGVnZXIocmVzZXREYXkpIHx8IHJlc2V0RGF5IDwgMSB8fCByZXNldERheSA+IDMxKSB7CiAg
ICAgICAgICB0b2FzdCgn6LSm5Y2V6YeN572u5pel5b+F6aG75Li6IDHigJMzMSDkuYvpl7TnmoTm
lbTmlbAnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3Qg
cmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy9zZXJ2ZXItcXVvdGEnLAogICAgICAgICAg
J1BBVENIJywKICAgICAgICAgIHsKICAgICAgICAgICAgcXVvdGFfdGI6IHF1b3RhVGIsCiAgICAg
ICAgICAgIGJpbGxpbmdfcmVzZXRfZGF5OiByZXNldERheSwKICAgICAgICAgICAgYXV0b19kaXNh
YmxlX292ZXJfcXVvdGE6IHN0YXRlLmF1dG9EaXNhYmxlCiAgICAgICAgICB9LAogICAgICAgICAg
J+i0puWNleS4jumFjemineiuvue9ruW3suS/neWtmCcsCiAgICAgICAgICB7CiAgICAgICAgICAg
IGJ0bjogJCgnI3NldHRpbmdzLXN1Ym1pdCcpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+S/
neWtmOS4reKApicKICAgICAgICAgIH0KICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHN0YXRl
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
OwogICAgICAgIGNvbnN0IGFkZEJ0biA9ICQoJyNkci1hZGQtYnRuJyk7CiAgICAgICAgaWYgKGFk
ZEJ0bikgYWRkQnRuLmRpc2FibGVkID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29u
c3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnLCB7CiAgICAgICAgICAgIG1l
dGhvZDogJ1BVVCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsKICAgICAgICAg
ICAgICBlbmFibGVkX2dyb3VwczogbmV4dFBheWxvYWQuZW5hYmxlZF9ncm91cHMsCiAgICAgICAg
ICAgICAgZGlzYWJsZWRfZG9tYWluczogbmV4dFBheWxvYWQuZGlzYWJsZWRfZG9tYWlucywKICAg
ICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dFBheWxvYWQuY3VzdG9tX2VudHJpZXMKICAg
ICAgICAgICAgfSkKICAgICAgICAgIH0pOwogICAgICAgICAgc3RhdGUuZHJEYXRhID0gewogICAg
ICAgICAgICBwcmVzZXRzOiBkYXRhLnByZXNldHMgfHwgc3RhdGUuZHJEYXRhLnByZXNldHMsCiAg
ICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEuZW5hYmxlZF9ncm91
cHMpID8gZGF0YS5lbmFibGVkX2dyb3VwcyA6IG5leHRQYXlsb2FkLmVuYWJsZWRfZ3JvdXBzLAog
ICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJsZWRf
ZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMgOiBuZXh0UGF5bG9hZC5kaXNhYmxlZF9k
b21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXkuaXNBcnJheShkYXRhLmN1
c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3VzdG9tX2VudHJpZXMgOiBuZXh0UGF5bG9hZC5jdXN0b21f
ZW50cmllcywKICAgICAgICAgICAgYWxsX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmFsbF9n
cm91cHMpICYmIGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGggPyBkYXRhLmFsbF9ncm91cHMgOiBzdGF0
ZS5kckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgfTsKICAgICAgICAgIHN0YXRlLmRyTG9hZGVk
ID0gdHJ1ZTsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgICBpZiAoc3Vj
Y2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAg
ICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAg
ICAgICAgIHJldHVybiBmYWxzZTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUu
ZHJTYXZpbmcgPSBmYWxzZTsKICAgICAgICAgIGNvbnN0IGJ0bkFmdGVyID0gJCgnI2RyLWFkZC1i
dG4nKTsKICAgICAgICAgIGlmIChidG5BZnRlcikgYnRuQWZ0ZXIuZGlzYWJsZWQgPSBmYWxzZTsK
ICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGxhdGVuY3lDbGFzcyhtcykgewogICAg
ICAgIGlmIChtcyA9PT0gbnVsbCB8fCBtcyA9PT0gdW5kZWZpbmVkKSByZXR1cm4gJ2Zhc3QnOwog
ICAgICAgIGlmIChtcyA8IDE1MCkgcmV0dXJuICdmYXN0JzsKICAgICAgICBpZiAobXMgPD0gNDAw
KSByZXR1cm4gJ21pZCc7CiAgICAgICAgcmV0dXJuICdzbG93JzsKICAgICAgfQoKICAgICAgZnVu
Y3Rpb24gcmVuZGVyRG9tYWluQ2hlY2tCYWRnZShkb21haW4pIHsKICAgICAgICBjb25zdCByZXMg
PSBzdGF0ZS5kckNoZWNrc1tkb21haW5dOwogICAgICAgIGlmICghcmVzKSByZXR1cm4gJyc7CiAg
ICAgICAgaWYgKHJlcy5vaykgewogICAgICAgICAgY29uc3QgbGF0SHRtbCA9IHJlcy5zdGF0dXMg
PT09ICdzdWZmaXgnCiAgICAgICAgICAgID8gJzxzcGFuIGNsYXNzPSJkci1sYXQgZmFzdCI+5ZCO
57yAPC9zcGFuPicKICAgICAgICAgICAgOiAodHlwZW9mIHJlcy5sYXRlbmN5X21zID09PSAnbnVt
YmVyJwogICAgICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1sYXQgJHtsYXRlbmN5Q2xhc3Mo
cmVzLmxhdGVuY3lfbXMpfSI+JHtyZXMubGF0ZW5jeV9tc31tczwvc3Bhbj5gCiAgICAgICAgICAg
ICAgOiAnJyk7CiAgICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJkci1zdGF0dXMiIHRpdGxl
PSIke2VzY2FwZUh0bWwocmVzLm1lc3NhZ2UgfHwgJ+WPr+ato+W4uOi/nuaOpScpfSI+PHNwYW4g
Y2xhc3M9ImRyLW1hcmstb2siPuKckzwvc3Bhbj4ke2xhdEh0bWx9PC9zcGFuPmA7CiAgICAgICAg
fQogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImRyLXN0YXR1cyIgdGl0bGU9IiR7ZXNjYXBl
SHRtbChyZXMubWVzc2FnZSB8fCAn5peg5rOV6L+e5o6lJyl9Ij48c3BhbiBjbGFzcz0iZHItbWFy
ay1mYWlsIj7inJU8L3NwYW4+PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxl
Y3RHcm91cERvbWFpbnMoZ2lkKSB7CiAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8o
Z2lkKTsKICAgICAgICBjb25zdCBsaXN0ID0gaW5mby5kb21haW5zLm1hcChkID0+IGQuZG9tYWlu
KTsKICAgICAgICAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5mb3JFYWNoKGUg
PT4gewogICAgICAgICAgaWYgKGUuZ3JvdXAgPT09IGdpZCAmJiAhbGlzdC5pbmNsdWRlcyhlLmRv
bWFpbikpIGxpc3QucHVzaChlLmRvbWFpbik7CiAgICAgICAgfSk7CiAgICAgICAgcmV0dXJuIGxp
c3Q7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCkgewog
ICAgICAgIGNvbnN0IGFsbCA9IFtdOwogICAgICAgIGNvbnN0IHNlZW4gPSBuZXcgU2V0KCk7CiAg
ICAgICAgZ2V0R3JvdXBJZHMoKS5mb3JFYWNoKGdpZCA9PiB7CiAgICAgICAgICBjb2xsZWN0R3Jv
dXBEb21haW5zKGdpZCkuZm9yRWFjaChkID0+IHsKICAgICAgICAgICAgaWYgKCFzZWVuLmhhcyhk
KSkgeyBzZWVuLmFkZChkKTsgYWxsLnB1c2goZCk7IH0KICAgICAgICAgIH0pOwogICAgICAgIH0p
OwogICAgICAgIHJldHVybiBhbGw7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN1bW1hcml6ZUNo
ZWNrcyhkb21haW5zKSB7CiAgICAgICAgbGV0IGNoZWNrZWQgPSAwLCBvayA9IDAsIGZhaWwgPSAw
OwogICAgICAgIGNvbnN0IGxhdHMgPSBbXTsKICAgICAgICBkb21haW5zLmZvckVhY2goZCA9PiB7
CiAgICAgICAgICBjb25zdCByID0gc3RhdGUuZHJDaGVja3NbZF07CiAgICAgICAgICBpZiAoIXIp
IHJldHVybjsKICAgICAgICAgIGNoZWNrZWQgKz0gMTsKICAgICAgICAgIGlmIChyLm9rKSB7CiAg
ICAgICAgICAgIG9rICs9IDE7CiAgICAgICAgICAgIGlmICh0eXBlb2Ygci5sYXRlbmN5X21zID09
PSAnbnVtYmVyJykgbGF0cy5wdXNoKHIubGF0ZW5jeV9tcyk7CiAgICAgICAgICB9IGVsc2Ugewog
ICAgICAgICAgICBmYWlsICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgICAgY29u
c3QgYXZnID0gbGF0cy5sZW5ndGggPyBNYXRoLnJvdW5kKGxhdHMucmVkdWNlKChhLCBiKSA9PiBh
ICsgYiwgMCkgLyBsYXRzLmxlbmd0aCkgOiBudWxsOwogICAgICAgIHJldHVybiB7IHRvdGFsOiBk
b21haW5zLmxlbmd0aCwgY2hlY2tlZCwgb2ssIGZhaWwsIGF2ZyB9OwogICAgICB9CgogICAgICBh
c3luYyBmdW5jdGlvbiBydW5EaXJlY3REb21haW5DaGVjayhkb21haW5zLCBsYWJlbCkgewogICAg
ICAgIGlmIChzdGF0ZS5kckNoZWNraW5nKSByZXR1cm47CiAgICAgICAgaWYgKCFkb21haW5zLmxl
bmd0aCkgewogICAgICAgICAgdG9hc3QoJ+W9k+WJjeayoeacieWPr+ajgOa1i+eahOe9keermScs
IHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBzdGF0ZS5kckNoZWNr
aW5nID0gdHJ1ZTsKICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIHRyeSB7CiAg
ICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2RpcmVjdC1ydWxlcy9jaGVjaycs
IHsKICAgICAgICAgICAgbWV0aG9kOiAnUE9TVCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3Ry
aW5naWZ5KHsgZG9tYWlucyB9KQogICAgICAgICAgfSk7CiAgICAgICAgICAoZGF0YS5yZXN1bHRz
IHx8IFtdKS5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICBpZiAoaXRlbSAmJiBpdGVtLmRv
bWFpbikgc3RhdGUuZHJDaGVja3NbaXRlbS5kb21haW5dID0gaXRlbTsKICAgICAgICAgIH0pOwog
ICAgICAgICAgY29uc3QgcyA9IGRhdGEuc3VtbWFyeSB8fCB7IG9rOiAwLCBmYWlsOiAwIH07CiAg
ICAgICAgICB0b2FzdChgJHtsYWJlbH3lrozmiJDvvJrov57pgJogJHtzLm9rfe+8jOWksei0pSAk
e3MuZmFpbH1gKTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5t
ZXNzYWdlLCB0cnVlKTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuZHJDaGVj
a2luZyA9IGZhbHNlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlckRpcmVjdFJ1bGVzKCkgewogICAgICAgIGNvbnN0
IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICBjb25zdCBlbmFibGVkU2V0ID0gbmV3
IFNldChzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAgICAgIGNvbnN0IGRp
c2FibGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7
CiAgICAgICAgY29uc3QgY3VzdG9tRW50cmllcyA9IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmll
cyB8fCBbXTsKICAgICAgICBjb25zdCBhY3RpdmVDYXQgPSBzdGF0ZS5kckFjdGl2ZUNhdDsKCiAg
ICAgICAgY29uc3QgY29uZmlndXJlZFVzZXJzID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gQXJy
YXkuaXNBcnJheSh1LmRpcmVjdF9ydWxlX2dyb3VwcykgJiYgdS5kaXJlY3RfcnVsZV9ncm91cHMu
bGVuZ3RoID4gMCkubGVuZ3RoOwogICAgICAgIGNvbnN0IGdsb2JhbFN1bW1hcnkgPSBzdW1tYXJp
emVDaGVja3MoY29sbGVjdEFsbERpcmVjdERvbWFpbnMoKSk7CiAgICAgICAgY29uc3QgZ2xvYmFs
QXZnSHRtbCA9IGdsb2JhbFN1bW1hcnkuYXZnICE9PSBudWxsCiAgICAgICAgICA/IGA8c3BhbiBj
bGFzcz0iZHItbGF0ICR7bGF0ZW5jeUNsYXNzKGdsb2JhbFN1bW1hcnkuYXZnKX0iPuWdhyAke2ds
b2JhbFN1bW1hcnkuYXZnfW1zPC9zcGFuPmAKICAgICAgICAgIDogJyc7CiAgICAgICAgY29uc3Qg
Z2xvYmFsU3RhdHVzSHRtbCA9IHN0YXRlLmRyQ2hlY2tpbmcKICAgICAgICAgID8gJzxzcGFuIGNs
YXNzPSJkci1taW5pLXNwaW4iPjwvc3Bhbj48c3BhbiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJn
aW46MCI+5qOA5rWL5Lit4oCmPC9zcGFuPicKICAgICAgICAgIDogKGdsb2JhbFN1bW1hcnkuY2hl
Y2tlZAogICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItc3RhdC1vayI+4pyTICR7Z2xvYmFs
U3VtbWFyeS5va308L3NwYW4+PHNwYW4gY2xhc3M9ImRyLXN0YXQtZmFpbCI+4pyVICR7Z2xvYmFs
U3VtbWFyeS5mYWlsfTwvc3Bhbj4ke2dsb2JhbEF2Z0h0bWx9YAogICAgICAgICAgICA6IGA8c3Bh
biBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW46MCI+5YWxICR7Z2xvYmFsU3VtbWFyeS50b3Rh
bH0g56uZIMK3IOacquajgOa1izwvc3Bhbj5gKTsKCiAgICAgICAgcnVsZXNOYXYuaW5uZXJIVE1M
ID0gZ3JvdXBJZHMubWFwKGdpZCA9PiB7CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0
SW5mbyhnaWQpOwogICAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5hYmxlZFNldC5oYXMoZ2lk
KTsKICAgICAgICAgIGNvbnN0IGN1c3RvbUluR3JvdXAgPSBjdXN0b21FbnRyaWVzLmZpbHRlcihl
ID0+IGUuZ3JvdXAgPT09IGdpZCk7CiAgICAgICAgICBjb25zdCB0b3RhbENvdW50ID0gaW5mby5k
b21haW5zLmxlbmd0aCArIGN1c3RvbUluR3JvdXAubGVuZ3RoOwogICAgICAgICAgY29uc3Qgb25D
b3VudCA9IGluZm8uZG9tYWlucy5maWx0ZXIoZCA9PiAhZGlzYWJsZWRTZXQuaGFzKGQuZG9tYWlu
KSkubGVuZ3RoCiAgICAgICAgICAgICsgY3VzdG9tSW5Hcm91cC5maWx0ZXIoZSA9PiBlLmVuYWJs
ZWQgIT09IGZhbHNlKS5sZW5ndGg7CiAgICAgICAgICByZXR1cm4gYDxkaXYgY2xhc3M9InJ1bGUt
Y2F0JHthY3RpdmVDYXQgPT09IGdpZCA/ICcgYWN0aXZlJyA6ICcnfSIgZGF0YS1kci1jYXQ9IiR7
ZXNjYXBlSHRtbChnaWQpfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+JHtlc2NhcGVIdG1sKGlu
Zm8udGl0bGUpfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXN1YiI+
JHtpc0dyb3VwT24gPyBg5bey5ZCv55SoICR7b25Db3VudH0vJHt0b3RhbENvdW50fSDkuKrnvZHn
q5lgIDogJ+aVtOe7hOW3suWFs+mXrSd9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzR3JvdXBPbiA/ICcgb24nIDogJyd9IiB0eXBl
PSJidXR0b24iIHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSIke2lzR3JvdXBPbn0iIGRhdGEt
ZHItdG9nZ2xlLWdyb3VwPSIke2VzY2FwZUh0bWwoZ2lkKX0iIGFyaWEtbGFiZWw9IuWIh+aNoiAk
e2VzY2FwZUh0bWwoaW5mby50aXRsZSl9IOWFqOWxgOW8gOWFsyI+PC9idXR0b24+CiAgICAgICAg
ICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpICsgYAogICAgICAgICAgPGRpdiBjbGFzcz0i
cnVsZXMtZGl2aWRlciI+PC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtY2hl
Y2siPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtcm93Ij4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+5YWo5bGA6L+e6YCa5oCnPC9kaXY+CiAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItY2hl
Y2stYWxsPSIxIiAke3N0YXRlLmRyQ2hlY2tpbmcgPyAnZGlzYWJsZWQnIDogJyd9PiR7c3RhdGUu
ZHJDaGVja2luZyA/ICfmo4DmtYvkuK3igKYnIDogJ+WFqOmDqOajgOa1iyd9PC9idXR0b24+CiAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtc3RhdHMi
PiR7Z2xvYmFsU3RhdHVzSHRtbH08L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRp
diBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0gJ3VzZXJzJyA/ICcgYWN0aXZlJyA6ICcn
fSIgZGF0YS1kci1jYXQ9InVzZXJzIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRo
OjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXRpdGxlIj7nlJ/mlYjnlKjm
iLc8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC1zdWIiPuW3sumFjee9
riAke2NvbmZpZ3VyZWRVc2Vyc30vJHtzdGF0ZS51c2Vycy5sZW5ndGh9IOS6ujwvZGl2PgogICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlJHtjb25maWd1cmVk
VXNlcnMgPyAnIGdvb2QnIDogJyd9Ij4ke2NvbmZpZ3VyZWRVc2Vyc33kuro8L3NwYW4+CiAgICAg
ICAgICA8L2Rpdj5gOwoKICAgICAgICBpZiAoYWN0aXZlQ2F0ID09PSAndXNlcnMnKSB7CiAgICAg
ICAgICBjb25zdCB1c2VyUm93cyA9IHN0YXRlLnVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgICAg
Y29uc3QgdUdyb3VwcyA9IEFycmF5LmlzQXJyYXkodS5kaXJlY3RfcnVsZV9ncm91cHMpID8gdS5k
aXJlY3RfcnVsZV9ncm91cHMgOiBbXTsKICAgICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVI
dG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgICBjb25zdCBhbGxPbiA9IGdyb3VwSWRzLmV2ZXJ5
KGdpZCA9PiB1R3JvdXBzLmluY2x1ZGVzKGdpZCkpOwogICAgICAgICAgICBjb25zdCBwaWxscyA9
IGdyb3VwSWRzLm1hcChnaWQgPT4gewogICAgICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVz
ZXRJbmZvKGdpZCk7CiAgICAgICAgICAgICAgY29uc3QgY2hlY2tlZCA9IHVHcm91cHMuaW5jbHVk
ZXMoZ2lkKTsKICAgICAgICAgICAgICBjb25zdCBnT2ZmID0gIWVuYWJsZWRTZXQuaGFzKGdpZCk7
CiAgICAgICAgICAgICAgcmV0dXJuIGA8YnV0dG9uIGNsYXNzPSJncnAtcGlsbCR7Y2hlY2tlZCA/
ICcgb24nIDogJyd9JHtnT2ZmID8gJyBnbG9iYWwtb2ZmJyA6ICcnfSIgdHlwZT0iYnV0dG9uIgog
ICAgICAgICAgICAgICAgdGl0bGU9IiR7Z09mZiA/ICfor6XliIbnu4TlnKjlt6bkvqflhajlsYDl
t7LlhbPpl63vvIjlj5bkuqTpm4bmmoLkuI3nlJ/mlYjvvIknIDogJ+eCueWHu+WIh+aNouivpeeU
qOaIt+aYr+WQpuWQr+eUqOatpOWIhue7hCd9IgogICAgICAgICAgICAgICAgZGF0YS1kci11c2Vy
LXBpbGw9IiR7dW5hbWV9IiBkYXRhLWRyLWdpZD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4ke2NoZWNr
ZWQgPyAn4pyTICcgOiAnJ30ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9JHtnT2ZmID8gJ++8iOWF
qOWxgOWFs++8iScgOiAnJ308L2J1dHRvbj5gOwogICAgICAgICAgICB9KS5qb2luKCcnKTsKICAg
ICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0iIHN0eWxlPSJmbGV4LWRpcmVj
dGlvbjpjb2x1bW47YWxpZ24taXRlbXM6c3RyZXRjaDtnYXA6NnB4Ij4KICAgICAgICAgICAgICA8
ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2p1c3RpZnktY29udGVu
dDpzcGFjZS1iZXR3ZWVuO2dhcDoxMHB4Ij4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRp
c3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjEwcHg7bWluLXdpZHRoOjAiPgogICAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIke3UuaXNfYWRtaW4gPyAnIGFkbScgOiAn
J30iIHN0eWxlPSJ3aWR0aDozMHB4O2hlaWdodDozMHB4O2ZvbnQtc2l6ZToxMnB4O2JvcmRlci1y
YWRpdXM6OHB4Ij4ke2VzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50
b1VwcGVyQ2FzZSgpKX08L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdp
ZHRoOjAiPgogICAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHt1bmFt
ZX0ke3Uubm90ZSA/IGAgPHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC13ZWlnaHQ6NDAw
Ij7CtyAke2VzY2FwZUh0bWwodS5ub3RlKX08L3NwYW4+YCA6ICcnfTwvZGl2PgogICAgICAgICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiPiR7dS5z
dWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAn5bi46KeE5YiG5rWBJyA6ICfmoKHlm63lhY3mtYEnfSDC
tyDlt7LpgIkgJHt1R3JvdXBzLmxlbmd0aH0vJHtncm91cElkcy5sZW5ndGh9IOe7hDwvZGl2Pgog
ICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItdXNlci1h
bGw9IiR7dW5hbWV9Ij4ke2FsbE9uID8gJ+a4heepuicgOiAn5YWo6YCJJ308L2J1dHRvbj4KICAg
ICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJncnAtcGlsbHMiPiR7
cGlsbHN9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgICB9KS5qb2luKCcnKTsK
CiAgICAgICAgICBydWxlc0RldGFpbC5pbm5lckhUTUwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xh
c3M9InJ1bGVzLWRldGFpbC1oZWFkIj4KICAgICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAg
ICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE2cHgiPueUn+aViOeUqOaIt+S4juWIhue7hOmF
jee9rjwvc3Ryb25nPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuaMieeUqOaI
t+WLvumAieimgeWQr+eUqOeahOebtOi/nuWIhue7hO+8m+S4juW3puS+p+WIhue7hOeahOWFqOWx
gOW8gOWFs+WPluS6pOmbhueUn+aViDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6OHB4Ij4KICAgICAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLWJ1bGstdXNlcnM9
ImFsbCI+5YWo5ZGY5YWo6YCJPC9idXR0b24+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1idWxrLXVzZXJzPSJub25lIj7lhajlkZjm
uIXnqbo8L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6MTBweCI+JHt1c2VyUm93cyB8
fCAnPGRpdiBjbGFzcz0idi1zdWIiPuaaguaXoOeUqOaItzwvZGl2Pid9PC9kaXY+YDsKICAgICAg
ICAgIHJldHVybjsKICAgICAgICB9CgogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZv
KGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5hYmxlZFNldC5oYXMoYWN0
aXZlQ2F0KTsKICAgICAgICBjb25zdCBjdXN0b21Jbkdyb3VwID0gY3VzdG9tRW50cmllcwogICAg
ICAgICAgLm1hcCgoZW50cnksIGlkeCkgPT4gKHsgZW50cnksIGlkeCB9KSkKICAgICAgICAgIC5m
aWx0ZXIoaXRlbSA9PiBpdGVtLmVudHJ5Lmdyb3VwID09PSBhY3RpdmVDYXQpOwoKICAgICAgICBj
b25zdCBjdXN0b21DYXJkcyA9IGN1c3RvbUluR3JvdXAubWFwKCh7IGVudHJ5LCBpZHggfSkgPT4g
ewogICAgICAgICAgY29uc3QgaXNPbiA9IGVudHJ5LmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAg
ICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0keyFpc0dyb3VwT24gfHwgIWlzT24gPyAn
IG9mZicgOiAnJ30iPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1uYW1lIj4ke2VzY2FwZUh0bWwoZW50cnkubGFiZWwg
fHwgZW50cnkuZG9tYWluKX0gPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCIgc3R5bGU9ImZvbnQt
c2l6ZToxMHB4O3BhZGRpbmc6MXB4IDZweDttYXJnaW4tbGVmdDo0cHgiPuaWsOWinjwvc3Bhbj48
L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiI+RE9NQUlOLVNVRkZJ
WCwke2VzY2FwZUh0bWwoZW50cnkuZG9tYWluKX08L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2Fw
OjZweDtmbGV4OjAgMCBhdXRvIj4KICAgICAgICAgICAgICAke3JlbmRlckRvbWFpbkNoZWNrQmFk
Z2UoZW50cnkuZG9tYWluKX0KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lz
T24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tl
ZD0iJHtpc09ufSIgZGF0YS1kci10b2dnbGUtY3VzdG9tPSIke2lkeH0iIGFyaWEtbGFiZWw9IuW8
gOWFsyAke2VzY2FwZUh0bWwoZW50cnkuZG9tYWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1kZWwt
Y3VzdG9tPSIke2lkeH0iPuWIoDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
IDwvZGl2PmA7CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IHByZXNldENhcmRz
ID0gaW5mby5kb21haW5zLm1hcChpdGVtID0+IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSAhZGlz
YWJsZWRTZXQuaGFzKGl0ZW0uZG9tYWluKTsKICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0i
c2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8ICFpc09uID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAg
ICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNp
dGUtbmFtZSI+JHtlc2NhcGVIdG1sKGl0ZW0ubGFiZWwgfHwgaXRlbS5kb21haW4pfTwvZGl2Pgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIj5ET01BSU4tU1VGRklYLCR7ZXNj
YXBlSHRtbChpdGVtLmRvbWFpbil9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo2cHg7Zmxl
eDowIDAgYXV0byI+CiAgICAgICAgICAgICAgJHtyZW5kZXJEb21haW5DaGVja0JhZGdlKGl0ZW0u
ZG9tYWluKX0KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9u
JyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09u
fSIgZGF0YS1kci10b2dnbGUtcHJlc2V0PSIke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfSIgYXJp
YS1sYWJlbD0i5byA5YWzICR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9Ij48L2J1dHRvbj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpOwoK
ICAgICAgICBjb25zdCBncm91cERvbWFpbnMgPSBjb2xsZWN0R3JvdXBEb21haW5zKGFjdGl2ZUNh
dCk7CiAgICAgICAgY29uc3QgZ3JvdXBTdW1tYXJ5ID0gc3VtbWFyaXplQ2hlY2tzKGdyb3VwRG9t
YWlucyk7CiAgICAgICAgY29uc3QgZ3JvdXBBdmdIdG1sID0gZ3JvdXBTdW1tYXJ5LmF2ZyAhPT0g
bnVsbAogICAgICAgICAgPyBgPHNwYW4gY2xhc3M9ImRyLWxhdCAke2xhdGVuY3lDbGFzcyhncm91
cFN1bW1hcnkuYXZnKX0iPuW5s+WdhyAke2dyb3VwU3VtbWFyeS5hdmd9bXM8L3NwYW4+YAogICAg
ICAgICAgOiAnJzsKICAgICAgICBjb25zdCBiYXRjaFN1bW1hcnlIdG1sID0gc3RhdGUuZHJDaGVj
a2luZwogICAgICAgICAgPyAnPHNwYW4gY2xhc3M9ImRyLW1pbmktc3BpbiI+PC9zcGFuPjxzcGFu
Puato+WcqOajgOa1i+e9keermei/numAmuaAp+S4juW7tui/n+KApjwvc3Bhbj4nCiAgICAgICAg
ICA6IChncm91cFN1bW1hcnkuY2hlY2tlZAogICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHIt
c3RhdC1vayI+4pyTIOi/numAmiAke2dyb3VwU3VtbWFyeS5va308L3NwYW4+PHNwYW4gY2xhc3M9
ImRyLXN0YXQtZmFpbCI+4pyVIOWksei0pSAke2dyb3VwU3VtbWFyeS5mYWlsfTwvc3Bhbj4ke2dy
b3VwQXZnSHRtbH1gCiAgICAgICAgICAgIDogYDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1h
cmdpbjowIj7mnKznu4TlhbEgJHtncm91cFN1bW1hcnkudG90YWx9IOS4que9keermSDCtyDngrnl
h7vlj7PkvqfmjInpkq7mibnph4/mo4DmtYvov57pgJrmgKfkuI7lu7bov588L3NwYW4+YCk7Cgog
ICAgICAgIHJ1bGVzRGV0YWlsLmlubmVySFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9InJ1
bGVzLWRldGFpbC1oZWFkIj4KICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8c3Ryb25n
IHN0eWxlPSJmb250LXNpemU6MTZweCI+JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfTwvc3Ryb25n
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj4ke2VzY2FwZUh0bWwoaW5mby5kZXNj
KX0gwrcg5Y+v5Y2V54us5byA5YWz5Lu75oSP572R56uZ77yM5oiW55u05o6l5ZCR5pys57uE5paw
5aKe572R56uZPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFz
cz0iYmFkZ2Uke2lzR3JvdXBPbiA/ICcgZ29vZCcgOiAnJ30iPiR7aXNHcm91cE9uID8gJ+acrOe7
hOeUn+aViOS4rScgOiAn5pys57uE5bey5YWz6ZetJ308L3NwYW4+CiAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgIDxkaXYgY2xhc3M9ImFkZC1iYXIiPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9
ImlucHV0IiBpZD0iZHItbmV3LWRvbWFpbiIgcGxhY2Vob2xkZXI9IueymOi0tOe9keWdgOaIluWf
n+WQjea3u+WKoOWIsOOAjCR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX3jgI3vvIzlpoIgaHR0cHM6
Ly9saWIubmV1LmVkdS5jbi9wYXRoIiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICAgIDxp
bnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkci1uZXctbGFiZWwiIG1heGxlbmd0aD0iNjQiIHBsYWNl
aG9sZGVyPSLlpIfms6jlkI3vvIjlj6/pgInvvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWFk
ZC1idG4iPu+8iyDmt7vliqDliLDmraTliIbnu4Q8L2J1dHRvbj4KICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgPGRpdiBjbGFzcz0iYWRkLXByZXZpZXciIGlkPSJkci1hZGQtcHJldmlldyI+6Ieq
5Yqo5o+Q5Y+W5qC55Z+f5ZCN77yI5aaCIGxpYi5uZXUuZWR1LmNuIOKGkiBuZXUuZWR1LmNu77yM
ZWR1LmNuIOS/neaMgeS4jeWPmO+8iTwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iZHItYmF0
Y2gtYmFyIj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHItYmF0Y2gtc3RhdHMiPiR7YmF0Y2hT
dW1tYXJ5SHRtbH08L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBl
PSJidXR0b24iIGlkPSJkci1jaGVjay1ncm91cC1idG4iICR7c3RhdGUuZHJDaGVja2luZyB8fCAh
Z3JvdXBEb21haW5zLmxlbmd0aCA/ICdkaXNhYmxlZCcgOiAnJ30+JHtzdGF0ZS5kckNoZWNraW5n
ID8gJ+ajgOa1i+S4reKApicgOiAn5om56YeP5qOA5rWL5pys57uEJ308L2J1dHRvbj4KICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1saXN0Ij4ke2N1c3RvbUNhcmRz
fSR7cHJlc2V0Q2FyZHMgfHwgKCFjdXN0b21DYXJkcyA/ICc8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5
bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5pqC5peg572R56uZ77yM5Zyo5LiK5pa56L6T5YWl572R
5Z2A5oiW5Z+f5ZCN5Y2z5Y+v5re75YqgPC9kaXY+JyA6ICcnKX08L2Rpdj5gOwogICAgICB9Cgog
ICAgICBhc3luYyBmdW5jdGlvbiBhZGREaXJlY3RSdWxlRnJvbUJhcigpIHsKICAgICAgICBjb25z
dCBkb21haW5JbnB1dCA9ICQoJyNkci1uZXctZG9tYWluJyk7CiAgICAgICAgY29uc3QgbGFiZWxJ
bnB1dCA9ICQoJyNkci1uZXctbGFiZWwnKTsKICAgICAgICBpZiAoIWRvbWFpbklucHV0KSByZXR1
cm47CiAgICAgICAgY29uc3QgZG9tYWluID0gbm9ybWFsaXplUm9vdERvbWFpbihkb21haW5JbnB1
dC52YWx1ZSk7CiAgICAgICAgaWYgKCFkb21haW4pIHsKICAgICAgICAgIHRvYXN0KCfor7fovpPl
haXmnInmlYjnmoTln5/lkI3miJbnvZHlnYAnLCB0cnVlKTsKICAgICAgICAgIGRvbWFpbklucHV0
LmZvY3VzKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGdpZCA9
IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdp
ZCk7CiAgICAgICAgaWYgKGluZm8uZG9tYWlucy5zb21lKGQgPT4gZC5kb21haW4gPT09IGRvbWFp
bikpIHsKICAgICAgICAgIHRvYXN0KGAke2RvbWFpbn0g5bey5Zyo5pys57uE5YaF572u5ZCN5Y2V
5LitYCwgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmICgoc3Rh
dGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5zb21lKGUgPT4gZS5ncm91cCA9PT0gZ2lk
ICYmIGUuZG9tYWluID09PSBkb21haW4pKSB7CiAgICAgICAgICB0b2FzdChgJHtkb21haW59IOW3
suWtmOWcqOS6juacrOe7hGAsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBjb25zdCBsYWJlbCA9IChsYWJlbElucHV0ID8gbGFiZWxJbnB1dC52YWx1ZS50cmltKCkg
OiAnJykgfHwgZG9tYWluOwogICAgICAgIGNvbnN0IG5leHRFbnRyaWVzID0gW3sgZ3JvdXA6IGdp
ZCwgZG9tYWluLCBsYWJlbCwgZW5hYmxlZDogdHJ1ZSB9LCAuLi4oc3RhdGUuZHJEYXRhLmN1c3Rv
bV9lbnRyaWVzIHx8IFtdKV07CiAgICAgICAgY29uc3Qgb2sgPSBhd2FpdCBzYXZlRGlyZWN0UnVs
ZXMoewogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3Vw
cywKICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21h
aW5zLAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHRFbnRyaWVzCiAgICAgICAgfSwgYOW3
sua3u+WKoCBET01BSU4tU1VGRklYLCR7ZG9tYWlufWApOwogICAgICAgIGlmIChvayAmJiAkKCcj
ZHItbmV3LWRvbWFpbicpKSB7CiAgICAgICAgICAkKCcjZHItbmV3LWRvbWFpbicpLnZhbHVlID0g
Jyc7CiAgICAgICAgICBpZiAoJCgnI2RyLW5ldy1sYWJlbCcpKSAkKCcjZHItbmV3LWxhYmVsJyku
dmFsdWUgPSAnJzsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHBhdGNo
VXNlckRpcmVjdEdyb3Vwcyh1c2VybmFtZSwgZ3JvdXBzLCBtc2cpIHsKICAgICAgICBjb25zdCBy
ZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50
KHVzZXJuYW1lKX0vZGlyZWN0LXJ1bGVzYCwKICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7
IGdyb3VwcyB9LAogICAgICAgICAgbXNnCiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSByZW5k
ZXJEaXJlY3RSdWxlcygpOwogICAgICB9CgogICAgICBydWxlc05hdi5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsIGFzeW5jIGUgPT4gewogICAgICAgIGNvbnN0IGNoZWNrQWxsQnRuID0gZS50YXJn
ZXQuY2xvc2VzdCgnW2RhdGEtZHItY2hlY2stYWxsXScpOwogICAgICAgIGlmIChjaGVja0FsbEJ0
bikgewogICAgICAgICAgZS5zdG9wUHJvcGFnYXRpb24oKTsKICAgICAgICAgIGF3YWl0IHJ1bkRp
cmVjdERvbWFpbkNoZWNrKGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCksICflhajpg6jnvZHnq5nm
o4DmtYsnKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3Qgc3cgPSBl
LnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci10b2dnbGUtZ3JvdXBdJyk7CiAgICAgICAgaWYgKHN3
KSB7CiAgICAgICAgICBlLnN0b3BQcm9wYWdhdGlvbigpOwogICAgICAgICAgY29uc3QgZ2lkID0g
c3cuZGF0YXNldC5kclRvZ2dsZUdyb3VwOwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChz
dGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmlu
Z09uID0gIXNldC5oYXMoZ2lkKTsKICAgICAgICAgIGlmICh0dXJuaW5nT24pIHNldC5hZGQoZ2lk
KTsgZWxzZSBzZXQuZGVsZXRlKGdpZCk7CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0
SW5mbyhnaWQpOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAg
ZW5hYmxlZF9ncm91cHM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAgICAgZGlzYWJsZWRfZG9t
YWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMKICAgICAgICAgIH0sIGDlt7Ike3R1
cm5pbmdPbiA/ICflvIDlkK8nIDogJ+WFs+mXrSd944CMJHtpbmZvLnRpdGxlfeOAjWApOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBjYXQgPSBlLnRhcmdldC5jbG9z
ZXN0KCdbZGF0YS1kci1jYXRdJyk7CiAgICAgICAgaWYgKGNhdCkgewogICAgICAgICAgc3RhdGUu
ZHJBY3RpdmVDYXQgPSBjYXQuZGF0YXNldC5kckNhdDsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1
bGVzKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlz
dGVuZXIoJ2lucHV0JywgZSA9PiB7CiAgICAgICAgaWYgKGUudGFyZ2V0LmlkICE9PSAnZHItbmV3
LWRvbWFpbicpIHJldHVybjsKICAgICAgICBjb25zdCBwcmV2aWV3ID0gJCgnI2RyLWFkZC1wcmV2
aWV3Jyk7CiAgICAgICAgaWYgKCFwcmV2aWV3KSByZXR1cm47CiAgICAgICAgY29uc3QgcmF3ID0g
ZS50YXJnZXQudmFsdWUudHJpbSgpOwogICAgICAgIGlmICghcmF3KSB7CiAgICAgICAgICBwcmV2
aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyc7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250
ZW50ID0gJ+iHquWKqOaPkOWPluagueWfn+WQje+8iOWmgiBsaWIubmV1LmVkdS5jbiDihpIgbmV1
LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHkuI3lj5jvvIknOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBjb25zdCBkb20gPSBub3JtYWxpemVSb290RG9tYWluKHJhdyk7CiAgICAg
ICAgaWYgKGRvbSkgewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcg
b2snOwogICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9IGDlsIbmt7vliqDvvJpET01BSU4t
U1VGRklYLCR7ZG9tfWA7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NO
YW1lID0gJ2FkZC1wcmV2aWV3IGVycic7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250ZW50ID0g
J+ivt+i+k+WFpeacieaViOWfn+WQjeaIlue9keWdgO+8iOS4jeaUr+aMgee6ryBJUCDmiJbpnZ7m
s5XlrZfnrKbvvIknOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBydWxlc0RldGFpbC5hZGRF
dmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgaWYgKGUua2V5ID09PSAnRW50
ZXInICYmIChlLnRhcmdldC5pZCA9PT0gJ2RyLW5ldy1kb21haW4nIHx8IGUudGFyZ2V0LmlkID09
PSAnZHItbmV3LWxhYmVsJykpIHsKICAgICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAg
ICAgIGFkZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1
bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgZSA9PiB7CiAgICAgICAg
Y29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4p
IHJldHVybjsKICAgICAgICBpZiAoYnRuLmlkID09PSAnZHItYWRkLWJ0bicpIHsKICAgICAgICAg
IGF3YWl0IGFkZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAg
fQogICAgICAgIGlmIChidG4uaWQgPT09ICdkci1jaGVjay1ncm91cC1idG4nKSB7CiAgICAgICAg
ICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhzdGF0ZS5kckFjdGl2ZUNhdCk7CiAgICAgICAg
ICBhd2FpdCBydW5EaXJlY3REb21haW5DaGVjayhjb2xsZWN0R3JvdXBEb21haW5zKHN0YXRlLmRy
QWN0aXZlQ2F0KSwgYOOAjCR7aW5mby50aXRsZX3jgI3mo4DmtYtgKTsKICAgICAgICAgIHJldHVy
bjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyVG9nZ2xlUHJlc2V0KSB7CiAg
ICAgICAgICBjb25zdCBkb20gPSBidG4uZGF0YXNldC5kclRvZ2dsZVByZXNldDsKICAgICAgICAg
IGNvbnN0IHNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10p
OwogICAgICAgICAgY29uc3QgdHVybmluZ09uID0gc2V0Lmhhcyhkb20pOwogICAgICAgICAgaWYg
KHR1cm5pbmdPbikgc2V0LmRlbGV0ZShkb20pOyBlbHNlIHNldC5hZGQoZG9tKTsKICAgICAgICAg
IGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0
ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IEFy
cmF5LmZyb20oc2V0KSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5j
dXN0b21fZW50cmllcwogICAgICAgICAgfSwgYCR7ZG9tfSDlt7Ike3R1cm5pbmdPbiA/ICflkK/n
lKgnIDogJ+WBnOeUqCd9YCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlm
IChidG4uZGF0YXNldC5kclRvZ2dsZUN1c3RvbSAhPT0gdW5kZWZpbmVkKSB7CiAgICAgICAgICBj
b25zdCBpZHggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJUb2dnbGVDdXN0b20pOwogICAgICAgICAg
Y29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLm1hcCgoaXRl
bSwgaSkgPT4gKAogICAgICAgICAgICBpID09PSBpZHggPyB7IC4uLml0ZW0sIGVuYWJsZWQ6IGl0
ZW0uZW5hYmxlZCA9PT0gZmFsc2UgfSA6IGl0ZW0KICAgICAgICAgICkpOwogICAgICAgICAgY29u
c3QgdGFyZ2V0ID0gbmV4dFtpZHhdOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsK
ICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywK
ICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFp
bnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAgICAgICAgICB9LCB0YXJnZXQg
PyBgJHt0YXJnZXQuZG9tYWlufSDlt7Ike3RhcmdldC5lbmFibGVkID8gJ+WQr+eUqCcgOiAn5YGc
55SoJ31gIDogJ+W3suabtOaWsCcpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBpZiAoYnRuLmRhdGFzZXQuZHJEZWxDdXN0b20gIT09IHVuZGVmaW5lZCkgewogICAgICAgICAg
Y29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyRGVsQ3VzdG9tKTsKICAgICAgICAgIGNv
bnN0IHJlbW92ZWQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKVtpZHhdOwog
ICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10p
LmZpbHRlcigoXywgaSkgPT4gaSAhPT0gaWR4KTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RS
dWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9n
cm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxl
ZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dAogICAgICAgICAgfSwg
cmVtb3ZlZCA/IGDlt7LliKDpmaQgJHtyZW1vdmVkLmRvbWFpbn1gIDogJ+W3suWIoOmZpCcpOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJVc2Vy
UGlsbCkgewogICAgICAgICAgY29uc3QgdW5hbWUgPSBidG4uZGF0YXNldC5kclVzZXJQaWxsOwog
ICAgICAgICAgY29uc3QgZ2lkID0gYnRuLmRhdGFzZXQuZHJHaWQ7CiAgICAgICAgICBjb25zdCB1
c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHVuYW1lKTsKICAgICAg
ICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChBcnJh
eS5pc0FycmF5KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVzZXIuZGlyZWN0X3J1bGVfZ3Jv
dXBzIDogW10pOwogICAgICAgICAgaWYgKHNldC5oYXMoZ2lkKSkgc2V0LmRlbGV0ZShnaWQpOyBl
bHNlIHNldC5hZGQoZ2lkKTsKICAgICAgICAgIGF3YWl0IHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1
bmFtZSwgQXJyYXkuZnJvbShzZXQpLCBg5bey5pu05pawICR7dW5hbWV9IOeahOebtOi/nuWIhue7
hGApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQu
ZHJVc2VyQWxsKSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0bi5kYXRhc2V0LmRyVXNlckFs
bDsKICAgICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFt
ZSA9PT0gdW5hbWUpOwogICAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgICBjb25z
dCBhbGxJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgICAgY29uc3QgY3VyID0gQXJyYXkuaXNB
cnJheSh1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcyA6
IFtdOwogICAgICAgICAgY29uc3QgbmV4dCA9IGFsbElkcy5ldmVyeShpZCA9PiBjdXIuaW5jbHVk
ZXMoaWQpKSA/IFtdIDogWy4uLmFsbElkc107CiAgICAgICAgICBhd2FpdCBwYXRjaFVzZXJEaXJl
Y3RHcm91cHModW5hbWUsIG5leHQsIGDlt7Ike25leHQubGVuZ3RoID8gJ+WFqOmAiScgOiAn5riF
56m6J30gJHt1bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAgICAgICByZXR1cm47CiAgICAg
ICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kckJ1bGtVc2VycykgewogICAgICAgICAgY29u
c3Qgc2VsZWN0QWxsID0gYnRuLmRhdGFzZXQuZHJCdWxrVXNlcnMgPT09ICdhbGwnOwogICAgICAg
ICAgY29uc3QgdGFyZ2V0R3JvdXBzID0gc2VsZWN0QWxsID8gWy4uLmdldEdyb3VwSWRzKCldIDog
W107CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuOwogICAgICAgICAgc3RhdGUuYnVz
eSA9IHRydWU7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBmb3IgKGNvbnN0IHUgb2Ygc3Rh
dGUudXNlcnMpIHsKICAgICAgICAgICAgICBhd2FpdCByZXF1ZXN0KGAvdXNlcnMvJHtlbmNvZGVV
UklDb21wb25lbnQodS51c2VybmFtZSl9L2RpcmVjdC1ydWxlc2AsIHsKICAgICAgICAgICAgICAg
IG1ldGhvZDogJ1BBVENIJywKICAgICAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsg
Z3JvdXBzOiB0YXJnZXRHcm91cHMgfSkKICAgICAgICAgICAgICB9KTsKICAgICAgICAgICAgfQog
ICAgICAgICAgICB0b2FzdChzZWxlY3RBbGwgPyAn5bey5Li65YWo6YOo55So5oi35YWo6YCJ55u0
6L+e5YiG57uEJyA6ICflt7LkuLrlhajpg6jnlKjmiLfmuIXnqbrnm7Tov57liIbnu4QnKTsKICAg
ICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMo
KTsKICAgICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgICB0b2FzdChlcnIubWVzc2Fn
ZSwgdHJ1ZSk7CiAgICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgICBzdGF0ZS5idXN5ID0g
ZmFsc2U7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIC8qIERpcmVjdCBS
dWxlcyBVbmlmaWVkIENyb3NzLUdyb3VwIEltcG9ydCAvIEV4cG9ydCAqLwogICAgICBjb25zdCBH
Uk9VUF9BTElBU19NQVAgPSB7CiAgICAgICAgY25fcGFwZXJzOiAnY25fcGFwZXJzJywgJ+S4reaW
h+iuuuaWh+W6kyc6ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paHJzogJ2NuX3BhcGVycycsCiAg
ICAgICAgZW5fcGFwZXJzOiAnZW5fcGFwZXJzJywgJ+iLseaWh+iuuuaWh+W6kyc6ICdlbl9wYXBl
cnMnLCAn6Iux5paH6K665paHJzogJ2VuX3BhcGVycycsCiAgICAgICAgY2FtcHVzX2NvbW1vbjog
J2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RIGVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aV
meiCsue9kWVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kSc6ICdjYW1wdXNfY29t
bW9uJywgJ+agoeWbree9kSc6ICdjYW1wdXNfY29tbW9uJywKICAgICAgICBjdXN0b206ICdjdXN0
b20nLCAn6Ieq5a6a5LmJ55u06L+e572R56uZJzogJ2N1c3RvbScsICfoh6rlrprkuYnnm7Tov54n
OiAnY3VzdG9tJywgJ+iHquWumuS5iSc6ICdjdXN0b20nCiAgICAgIH07CgogICAgICBmdW5jdGlv
biByZXNvbHZlR3JvdXBJZChyYXcpIHsKICAgICAgICBjb25zdCBrZXkgPSBTdHJpbmcocmF3IHx8
ICcnKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICByZXR1cm4gR1JPVVBfQUxJQVNfTUFQ
W2tleV0gfHwgJyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlRW5hYmxlZEZsYWcodmFs
LCBmYWxsYmFjayA9IHRydWUpIHsKICAgICAgICBpZiAodmFsID09PSB1bmRlZmluZWQgfHwgdmFs
ID09PSBudWxsIHx8IHZhbCA9PT0gJycpIHJldHVybiBmYWxsYmFjazsKICAgICAgICBpZiAodHlw
ZW9mIHZhbCA9PT0gJ2Jvb2xlYW4nKSByZXR1cm4gdmFsOwogICAgICAgIGNvbnN0IHMgPSBTdHJp
bmcodmFsKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICBpZiAoWycwJywgJ2ZhbHNlJywg
J25vJywgJ29mZicsICduJywgJ+WBnOeUqCcsICflhbPpl60nLCAn5YWzJ10uaW5jbHVkZXMocykp
IHJldHVybiBmYWxzZTsKICAgICAgICBpZiAoWycxJywgJ3RydWUnLCAneWVzJywgJ29uJywgJ3kn
LCAn5ZCv55SoJywgJ+W8gOWQrycsICflvIAnXS5pbmNsdWRlcyhzKSkgcmV0dXJuIHRydWU7CiAg
ICAgICAgcmV0dXJuIGZhbGxiYWNrOwogICAgICB9CgogICAgICBmdW5jdGlvbiBjc3ZFc2NhcGUo
dmFsKSB7CiAgICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwgPz8gJycpOwogICAgICAgIHJldHVy
biAvWyIsXHJcbl0vLnRlc3QocykgPyBgIiR7cy5yZXBsYWNlKC8iL2csICciIicpfSJgIDogczsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VDc3ZMaW5lKGxpbmUpIHsKICAgICAgICBjb25z
dCBvdXQgPSBbXTsKICAgICAgICBsZXQgY3VyID0gJyc7CiAgICAgICAgbGV0IGluUXVvdGVzID0g
ZmFsc2U7CiAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBsaW5lLmxlbmd0aDsgaSsrKSB7CiAg
ICAgICAgICBjb25zdCBjaCA9IGxpbmVbaV07CiAgICAgICAgICBpZiAoaW5RdW90ZXMpIHsKICAg
ICAgICAgICAgaWYgKGNoID09PSAnIicgJiYgbGluZVtpICsgMV0gPT09ICciJykgeyBjdXIgKz0g
JyInOyBpKys7IH0KICAgICAgICAgICAgZWxzZSBpZiAoY2ggPT09ICciJykgaW5RdW90ZXMgPSBm
YWxzZTsKICAgICAgICAgICAgZWxzZSBjdXIgKz0gY2g7CiAgICAgICAgICB9IGVsc2UgaWYgKGNo
ID09PSAnIicpIHsKICAgICAgICAgICAgaW5RdW90ZXMgPSB0cnVlOwogICAgICAgICAgfSBlbHNl
IGlmIChjaCA9PT0gJywnKSB7CiAgICAgICAgICAgIG91dC5wdXNoKGN1ci50cmltKCkpOwogICAg
ICAgICAgICBjdXIgPSAnJzsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGN1ciArPSBj
aDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgb3V0LnB1c2goY3VyLnRyaW0oKSk7CiAg
ICAgICAgcmV0dXJuIG91dDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY29sbGVjdEFsbERpcmVj
dFJ1bGVJdGVtcygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAg
ICAgICAgY29uc3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9k
b21haW5zIHx8IFtdKTsKICAgICAgICBjb25zdCBjdXN0b21FbnRyaWVzID0gc3RhdGUuZHJEYXRh
LmN1c3RvbV9lbnRyaWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGl0ZW1zID0gW107CiAgICAgICAg
Zm9yIChjb25zdCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQ
cmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBmb3IgKGNvbnN0IGQgb2YgaW5mby5kb21haW5zKSB7
CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAg
ICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGQu
ZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBkLmxhYmVsIHx8IGQuZG9tYWluLAogICAgICAg
ICAgICAgIGVuYWJsZWQ6ICFkaXNhYmxlZFNldC5oYXMoZC5kb21haW4pCiAgICAgICAgICAgIH0p
OwogICAgICAgICAgfQogICAgICAgICAgZm9yIChjb25zdCBjIG9mIGN1c3RvbUVudHJpZXMpIHsK
ICAgICAgICAgICAgaWYgKGMuZ3JvdXAgIT09IGdpZCkgY29udGludWU7CiAgICAgICAgICAgIGl0
ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBU
aXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGMuZG9tYWluLAogICAgICAg
ICAgICAgIGxhYmVsOiBjLmxhYmVsIHx8IGMuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6
IGMuZW5hYmxlZCAhPT0gZmFsc2UKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CiAgICAgICAg
fQogICAgICAgIHJldHVybiBpdGVtczsKICAgICAgfQoKICAgICAgJCgnI2RyLWltcG9ydC1idG4n
KS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBmYWxsYmFj
a0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5k
ckFjdGl2ZUNhdDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhmYWxsYmFja0dp
ZCk7CiAgICAgICAgJCgnI2ltcC10aXRsZScpLnRleHRDb250ZW50ID0gJ+WvvOWFpeebtOi/nuin
hOWIme+8iOaUr+aMgei3qOWIhue7hO+8iSc7CiAgICAgICAgJCgnI2ltcC1kZXNjJykudGV4dENv
bnRlbnQgPSBg5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q
5Y+W5qC55Z+f5ZCN5Y676YeN77yb55yB55Wl5YiG57uE5YiX5pe26buY6K6k5b2S5YWl44CMJHtp
bmZvLnRpdGxlfeOAjeOAgmA7CiAgICAgICAgJCgnI2ltcC1vdmVyd3JpdGUnKS5jaGVja2VkID0g
ZmFsc2U7CiAgICAgICAgaW1wb3J0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAg
ICQoJyNpbXAtY3N2LXRwbC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsK
ICAgICAgICBjb25zdCBsaW5lcyA9IFsKICAgICAgICAgICdncm91cCxkb21haW4sbGFiZWwsZW5h
YmxlZCcsCiAgICAgICAgICAn5Lit5paH6K665paH5bqTLGh0dHBzOi8vd3d3LmNua2kubmV0LOS4
reWbveefpee9kSwxJywKICAgICAgICAgICfoi7HmloforrrmloflupMsaHR0cHM6Ly9pZWVleHBs
b3JlLmllZWUub3JnL2RvY3VtZW50LzEyMyxJRUVFIFhwbG9yZSwxJywKICAgICAgICAgICfmlZno
grLnvZEgZWR1LmNuLGVkdS5jbizkuK3lm73mlZnogrLnp5HnoJTnvZEsMScsCiAgICAgICAgICAn
6Ieq5a6a5LmJ55u06L+e572R56uZLGh0dHBzOi8vbGliLm5ldS5lZHUuY24s5Lic5YyX5aSn5a2m
5Zu+5Lmm6aaGLDEnCiAgICAgICAgXTsKICAgICAgICBjb25zdCBjc3YgPSAnXHVGRUZGJyArIGxp
bmVzLmpvaW4oJ1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25zdCB1cmwgPSBVUkwuY3JlYXRl
T2JqZWN0VVJMKG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0L2NzdjtjaGFyc2V0PXV0Zi04
JyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAg
ICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtdGVt
cGxhdGUuY3N2JzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9PiBV
UkwucmV2b2tlT2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICB9KTsKCiAgICAgICQoJyNpbXAt
cGljay1maWxlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAg
IGltcG9ydERpYWxvZy5jbG9zZSgpOwogICAgICAgICQoJyNkci1maWxlLWlucHV0JykuY2xpY2so
KTsKICAgICAgfSk7CgogICAgICAkKCcjZHItZmlsZS1pbnB1dCcpLmFkZEV2ZW50TGlzdGVuZXIo
J2NoYW5nZScsIGUgPT4gewogICAgICAgIGNvbnN0IGlucHV0ID0gZS50YXJnZXQ7CiAgICAgICAg
Y29uc3QgZmlsZSA9IGlucHV0LmZpbGVzICYmIGlucHV0LmZpbGVzWzBdOwogICAgICAgIGlmICgh
ZmlsZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IG92ZXJ3cml0ZSA9IEJvb2xlYW4oJCgnI2ltcC1v
dmVyd3JpdGUnKSAmJiAkKCcjaW1wLW92ZXJ3cml0ZScpLmNoZWNrZWQpOwogICAgICAgIGNvbnN0
IHJlYWRlciA9IG5ldyBGaWxlUmVhZGVyKCk7CiAgICAgICAgcmVhZGVyLm9ubG9hZCA9IGFzeW5j
ICgpID0+IHsKICAgICAgICAgIGNvbnN0IHRleHQgPSBTdHJpbmcocmVhZGVyLnJlc3VsdCB8fCAn
Jyk7CiAgICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAn
dXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICAgIGNvbnN0IGdy
b3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICAgIGNvbnN0IHZhbGlkR3JvdXBTZXQgPSBu
ZXcgU2V0KGdyb3VwSWRzKTsKCiAgICAgICAgICBjb25zdCByYXdSZWNvcmRzID0gW107CiAgICAg
ICAgICBsZXQgZmlsZUVuYWJsZWRHcm91cHMgPSBudWxsOwogICAgICAgICAgbGV0IGZpbGVEaXNh
YmxlZERvbWFpbnMgPSBudWxsOwoKICAgICAgICAgIGNvbnN0IGZuYW1lID0gZmlsZS5uYW1lLnRv
TG93ZXJDYXNlKCk7CiAgICAgICAgICBpZiAoZm5hbWUuZW5kc1dpdGgoJy5qc29uJykpIHsKICAg
ICAgICAgICAgdHJ5IHsKICAgICAgICAgICAgICBjb25zdCBvYmogPSBKU09OLnBhcnNlKHRleHQp
OwogICAgICAgICAgICAgIGlmIChvYmogJiYgIUFycmF5LmlzQXJyYXkob2JqKSkgewogICAgICAg
ICAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkob2JqLmVuYWJsZWRfZ3JvdXBzKSkgewogICAgICAg
ICAgICAgICAgICBmaWxlRW5hYmxlZEdyb3VwcyA9IG9iai5lbmFibGVkX2dyb3Vwcy5tYXAocmVz
b2x2ZUdyb3VwSWQpLmZpbHRlcihnID0+IHZhbGlkR3JvdXBTZXQuaGFzKGcpKTsKICAgICAgICAg
ICAgICAgIH0KICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0FycmF5KG9iai5kaXNhYmxlZF9k
b21haW5zKSkgewogICAgICAgICAgICAgICAgICBmaWxlRGlzYWJsZWREb21haW5zID0gb2JqLmRp
c2FibGVkX2RvbWFpbnMubWFwKG5vcm1hbGl6ZVJvb3REb21haW4pLmZpbHRlcihCb29sZWFuKTsK
ICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgY29uc3QgbGlz
dCA9IEFycmF5LmlzQXJyYXkob2JqKQogICAgICAgICAgICAgICAgPyBvYmoKICAgICAgICAgICAg
ICAgIDogKEFycmF5LmlzQXJyYXkob2JqLml0ZW1zKSA/IG9iai5pdGVtcyA6IChvYmouY3VzdG9t
X2VudHJpZXMgfHwgb2JqLnNpdGVzIHx8IG9iai5kb21haW5zIHx8IFtdKSk7CiAgICAgICAgICAg
ICAgbGlzdC5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICAgICAgaWYgKHR5cGVvZiBpdGVt
ID09PSAnc3RyaW5nJykgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91
cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogaXRlbSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0p
OwogICAgICAgICAgICAgICAgfSBlbHNlIGlmIChpdGVtICYmIHR5cGVvZiBpdGVtID09PSAnb2Jq
ZWN0JykgewogICAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVzb2x2ZUdyb3VwSWQoaXRlbS5n
cm91cCkgfHwgZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7
CiAgICAgICAgICAgICAgICAgICAgZ3JvdXA6IGcsCiAgICAgICAgICAgICAgICAgICAgZG9tYWlu
OiBpdGVtLmRvbWFpbiwKICAgICAgICAgICAgICAgICAgICBsYWJlbDogaXRlbS5sYWJlbCB8fCBp
dGVtLm5hbWUgfHwgJycsCiAgICAgICAgICAgICAgICAgICAgZW5hYmxlZDogcGFyc2VFbmFibGVk
RmxhZyhpdGVtLmVuYWJsZWQsIHRydWUpCiAgICAgICAgICAgICAgICAgIH0pOwogICAgICAgICAg
ICAgICAgfQogICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAg
ICAgICAgICAgdG9hc3QoJ0pTT04g5paH5Lu26Kej5p6Q5aSx6LSlJywgdHJ1ZSk7CiAgICAgICAg
ICAgICAgaW5wdXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgICByZXR1cm47CiAgICAgICAgICAg
IH0KICAgICAgICAgIH0gZWxzZSBpZiAoZm5hbWUuZW5kc1dpdGgoJy5jc3YnKSkgewogICAgICAg
ICAgICB0ZXh0LnJlcGxhY2UoL15cdUZFRkYvLCAnJykuc3BsaXQoL1xyP1xuLykuZm9yRWFjaChs
aW5lID0+IHsKICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0gbGluZS50cmltKCk7CiAgICAg
ICAgICAgICAgaWYgKCF0cmltbWVkKSByZXR1cm47CiAgICAgICAgICAgICAgY29uc3QgY29scyA9
IHBhcnNlQ3N2TGluZSh0cmltbWVkKTsKICAgICAgICAgICAgICBpZiAoIWNvbHMubGVuZ3RoIHx8
ICFjb2xzWzBdKSByZXR1cm47CiAgICAgICAgICAgICAgaWYgKC9eKGdyb3VwfOWIhue7hHznu4R8
ZG9tYWlufOWfn+WQjXznvZHnq5kpJC9pLnRlc3QoY29sc1swXSkgJiYgKCFjb2xzWzFdIHx8IC9e
KGRvbWFpbnzln5/lkI18572R56uZfGxhYmVsfOWkh+azqCkkL2kudGVzdChjb2xzWzFdKSkpIHsK
ICAgICAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgaWYg
KGNvbHMubGVuZ3RoID49IDQpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcgPSByZXNvbHZlR3Jv
dXBJZChjb2xzWzBdKSB8fCBmYWxsYmFja0dpZDsKICAgICAgICAgICAgICAgIHJhd1JlY29yZHMu
cHVzaCh7IGdyb3VwOiBnLCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBl
bmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbM10sIHRydWUpIH0pOwogICAgICAgICAgICAg
IH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDMpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcw
ID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAgICBpZiAoZzApIHsKICAg
ICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcwLCBkb21haW46IGNvbHNb
MV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAg
ICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZh
bGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVk
OiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbMl0sIHRydWUpIH0pOwogICAgICAgICAgICAgICAgfQog
ICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDIpIHsKICAgICAgICAgICAg
ICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAgICBp
ZiAoZzAgJiYgbm9ybWFsaXplUm9vdERvbWFpbihjb2xzWzFdKSkgewogICAgICAgICAgICAgICAg
ICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZzAsIGRvbWFpbjogY29sc1sxXSwgbGFiZWw6ICcn
LCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAg
ICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNb
MF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAg
ICAgfQogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1
c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1swXSwgbGFiZWw6ICcnLCBlbmFi
bGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgfSk7CiAgICAgICAgICB9
IGVsc2UgewogICAgICAgICAgICB0ZXh0LnNwbGl0KC9ccj9cbi8pLmZvckVhY2gobGluZSA9PiB7
CiAgICAgICAgICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJpbSgpOwogICAgICAgICAgICAg
IGlmICghdHJpbW1lZCB8fCB0cmltbWVkLnN0YXJ0c1dpdGgoJyMnKSB8fCAvXnBheWxvYWRccyo6
L2kudGVzdCh0cmltbWVkKSkgcmV0dXJuOwogICAgICAgICAgICAgIGNvbnN0IG0gPSAvRE9NQUlO
KD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHRyaW1tZWQpOwogICAgICAgICAg
ICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBtID8gbVsx
XSA6IHRyaW1tZWQsIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgfSk7
CiAgICAgICAgICB9CgogICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsKCiAgICAgICAgICBjb25z
dCBwcmVzZXRNYXAgPSB7fTsKICAgICAgICAgIGZvciAoY29uc3QgZ2lkIG9mIGdyb3VwSWRzKSB7
CiAgICAgICAgICAgIHByZXNldE1hcFtnaWRdID0gbmV3IFNldChnZXRQcmVzZXRJbmZvKGdpZCku
ZG9tYWlucy5tYXAoZCA9PiBkLmRvbWFpbi50b0xvd2VyQ2FzZSgpKSk7CiAgICAgICAgICB9Cgog
ICAgICAgICAgY29uc3QgbmV4dEVuYWJsZWRHcm91cHMgPSAob3ZlcndyaXRlICYmIGZpbGVFbmFi
bGVkR3JvdXBzICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVFbmFibGVkR3JvdXBzCiAgICAg
ICAgICAgIDogWy4uLihzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pXTsKICAgICAg
ICAgIGNvbnN0IG5leHREaXNhYmxlZFNldCA9IG5ldyBTZXQoKG92ZXJ3cml0ZSAmJiBmaWxlRGlz
YWJsZWREb21haW5zICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVEaXNhYmxlZERvbWFpbnMK
ICAgICAgICAgICAgOiAoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pKTsKCiAg
ICAgICAgICBjb25zdCBjdXN0b21NYXAgPSBuZXcgTWFwKCk7CiAgICAgICAgICBpZiAoIW92ZXJ3
cml0ZSkgewogICAgICAgICAgICBmb3IgKGNvbnN0IGMgb2YgKHN0YXRlLmRyRGF0YS5jdXN0b21f
ZW50cmllcyB8fCBbXSkpIHsKICAgICAgICAgICAgICBjdXN0b21NYXAuc2V0KGAke2MuZ3JvdXB9
Ojoke2MuZG9tYWlufWAsIHsgLi4uYyB9KTsKICAgICAgICAgICAgfQogICAgICAgICAgfQoKICAg
ICAgICAgIGxldCBhZGRlZENvdW50ID0gMDsKICAgICAgICAgIGxldCB1cGRhdGVkQ291bnQgPSAw
OwogICAgICAgICAgbGV0IHNraXBwZWRDb3VudCA9IDA7CiAgICAgICAgICBjb25zdCB0b3VjaGVk
R3JvdXBzID0gbmV3IFNldCgpOwoKICAgICAgICAgIGZvciAoY29uc3QgcmVjIG9mIHJhd1JlY29y
ZHMpIHsKICAgICAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXplUm9vdERvbWFpbihyZWMuZG9t
YWluKTsKICAgICAgICAgICAgY29uc3QgZ2lkID0gdmFsaWRHcm91cFNldC5oYXMocmVjLmdyb3Vw
KSA/IHJlYy5ncm91cCA6IGZhbGxiYWNrR2lkOwogICAgICAgICAgICBpZiAoIWRvbSkgeyBza2lw
cGVkQ291bnQrKzsgY29udGludWU7IH0KICAgICAgICAgICAgdG91Y2hlZEdyb3Vwcy5hZGQoZ2lk
KTsKICAgICAgICAgICAgaWYgKHByZXNldE1hcFtnaWRdICYmIHByZXNldE1hcFtnaWRdLmhhcyhk
b20pKSB7CiAgICAgICAgICAgICAgY29uc3Qgd2FzRGlzYWJsZWQgPSBuZXh0RGlzYWJsZWRTZXQu
aGFzKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHJlYy5lbmFibGVkKSBuZXh0RGlzYWJsZWRTZXQu
ZGVsZXRlKGRvbSk7CiAgICAgICAgICAgICAgZWxzZSBuZXh0RGlzYWJsZWRTZXQuYWRkKGRvbSk7
CiAgICAgICAgICAgICAgaWYgKHdhc0Rpc2FibGVkID09PSByZWMuZW5hYmxlZCkgdXBkYXRlZENv
dW50Kys7CiAgICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgICAgIH0KICAgICAgICAgICAg
Y29uc3Qga2V5ID0gYCR7Z2lkfTo6JHtkb219YDsKICAgICAgICAgICAgY29uc3QgbGFiZWwgPSBT
dHJpbmcocmVjLmxhYmVsIHx8ICcnKS50cmltKCk7CiAgICAgICAgICAgIGlmIChjdXN0b21NYXAu
aGFzKGtleSkpIHsKICAgICAgICAgICAgICBjb25zdCBwcmV2ID0gY3VzdG9tTWFwLmdldChrZXkp
OwogICAgICAgICAgICAgIGNvbnN0IG5leHRMYWJlbCA9IGxhYmVsIHx8IHByZXYubGFiZWwgfHwg
ZG9tOwogICAgICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0gcmVjLmVuYWJsZWQgIT09IGZh
bHNlOwogICAgICAgICAgICAgIGlmIChwcmV2LmxhYmVsICE9PSBuZXh0TGFiZWwgfHwgKHByZXYu
ZW5hYmxlZCAhPT0gZmFsc2UpICE9PSBuZXh0RW5hYmxlZCkgewogICAgICAgICAgICAgICAgY3Vz
dG9tTWFwLnNldChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBkb20sIGxhYmVsOiBuZXh0TGFi
ZWwsIGVuYWJsZWQ6IG5leHRFbmFibGVkIH0pOwogICAgICAgICAgICAgICAgdXBkYXRlZENvdW50
Kys7CiAgICAgICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgIGN1
c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjogZG9tLCBsYWJlbDogbGFiZWwg
fHwgZG9tLCBlbmFibGVkOiByZWMuZW5hYmxlZCAhPT0gZmFsc2UgfSk7CiAgICAgICAgICAgICAg
YWRkZWRDb3VudCsrOwogICAgICAgICAgICB9CiAgICAgICAgICB9CgogICAgICAgICAgaWYgKCFv
dmVyd3JpdGUgJiYgYWRkZWRDb3VudCA9PT0gMCAmJiB1cGRhdGVkQ291bnQgPT09IDApIHsKICAg
ICAgICAgICAgdG9hc3QoYOacquWPkeeOsOWPr+aWsOWinuaIluabtOaWsOeahOacieaViOinhOWI
mSR7c2tpcHBlZENvdW50ID8gYO+8iOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWI77yJ
YCA6ICcnfWAsIHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CgogICAgICAg
ICAgY29uc3Qgc3VtbWFyeSA9IG92ZXJ3cml0ZQogICAgICAgICAgICA/IGDlt7LmlbTmnLrov5jl
jp/vvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOad
oe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJYAogICAgICAgICAg
ICA6IGDlt7Llr7zlhaXvvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRh
dGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJ
YDsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRf
Z3JvdXBzOiBuZXh0RW5hYmxlZEdyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczog
QXJyYXkuZnJvbShuZXh0RGlzYWJsZWRTZXQpLAogICAgICAgICAgICBjdXN0b21fZW50cmllczog
QXJyYXkuZnJvbShjdXN0b21NYXAudmFsdWVzKCkpCiAgICAgICAgICB9LCBza2lwcGVkQ291bnQg
PyBgJHtzdW1tYXJ5fe+8jOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWIYCA6IHN1bW1h
cnkpOwogICAgICAgIH07CiAgICAgICAgcmVhZGVyLnJlYWRBc1RleHQoZmlsZSk7CiAgICAgIH0p
OwoKICAgICAgJCgnI2RyLWV4cG9ydC1jc3YtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1z
KCk7CiAgICAgICAgY29uc3Qgcm93cyA9IFsnZ3JvdXAsZG9tYWluLGxhYmVsLGVuYWJsZWQnXTsK
ICAgICAgICBmb3IgKGNvbnN0IGl0IG9mIGl0ZW1zKSB7CiAgICAgICAgICByb3dzLnB1c2goWwog
ICAgICAgICAgICBjc3ZFc2NhcGUoaXQuZ3JvdXBUaXRsZSksCiAgICAgICAgICAgIGNzdkVzY2Fw
ZShpdC5kb21haW4pLAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQubGFiZWwpLAogICAgICAgICAg
ICBpdC5lbmFibGVkID8gJzEnIDogJzAnCiAgICAgICAgICBdLmpvaW4oJywnKSk7CiAgICAgICAg
fQogICAgICAgIGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgcm93cy5qb2luKCdcclxuJykgKyAnXHJc
bic7CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbY3N2
XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwogICAgICAgIGNvbnN0IGEg
PSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAg
ICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWFsbC5jc3YnOwogICAgICAgIGEuY2xpY2so
KTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAw
MCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1z
Lmxlbmd0aH0g5p2h6KeE5YiZ77yIQ1NW77yJYCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4
cG9ydC1qc29uLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAg
IGNvbnN0IGl0ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpOwogICAgICAgIGNvbnN0
IHBheWxvYWQgPSB7CiAgICAgICAgICB2ZXJzaW9uOiAyLAogICAgICAgICAgZXhwb3J0ZWRfYXQ6
IG5ldyBEYXRlKCkudG9JU09TdHJpbmcoKSwKICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0
ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5z
OiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSwKICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10sCiAgICAgICAgICBpdGVt
czogaXRlbXMubWFwKCh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pID0+ICh7IGdy
b3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pKQogICAgICAgIH07CiAgICAgICAgY29uc3Qg
dXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbSlNPTi5zdHJpbmdpZnkocGF5bG9h
ZCwgbnVsbCwgMildLCB7IHR5cGU6ICdhcHBsaWNhdGlvbi9qc29uJyB9KSk7CiAgICAgICAgY29u
c3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7
CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYmFja3VwLmpzb24nOwogICAgICAg
IGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwo
dXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWF
sSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yISlNPTu+8iWApOwogICAgICB9KTsKCiAgICAg
IC8qIEluaXRpYWwgTG9hZCAmIEluZGVwZW5kZW50IFBvbGxpbmcgKDFzIHVzZXJzLCA1cyBzeXN0
ZW0gaGVhbHRoLCA2MHMgaGlzdG9yeSkgKi8KICAgICAgbG9hZCh0cnVlKTsKICAgICAgbG9hZFN5
c3RlbSgpOwogICAgICBsb2FkSGlzdG9yeSgpOwogICAgICBsb2FkRGlyZWN0UnVsZXMoKTsKICAg
ICAgc2V0SW50ZXJ2YWwoKCkgPT4gewogICAgICAgIGNvbnN0IG1vZGFsT3BlbiA9IHN0YXRlLmRy
YXdlclVzZXIgIT09IG51bGwgfHwgY3JlYXRlRGlhbG9nLm9wZW4gfHwgcmVzZXREaWFsb2cub3Bl
biB8fCByZXNldFJlc3VsdERpYWxvZy5vcGVuIHx8IGRlbGV0ZURpYWxvZy5vcGVuIHx8IGltcG9y
dERpYWxvZy5vcGVuOwogICAgICAgIGlmICghc3RhdGUuYnVzeSAmJiAhbW9kYWxPcGVuKSBsb2Fk
KGZhbHNlKTsKICAgICAgfSwgMTAwMCk7CiAgICAgIHNldEludGVydmFsKCgpID0+IHsgbG9hZFN5
c3RlbSgpOyB9LCA1MDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4geyBsb2FkSGlzdG9yeSgp
OyB9LCA2MDAwMCk7CiAgICB9KSgpOwogIDwvc2NyaXB0Pgo8L2JvZHk+CjwvaHRtbD4K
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
