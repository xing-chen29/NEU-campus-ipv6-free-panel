#!/usr/bin/env bash
# Based on SkYFly2233/NEU-campus-free and fscarmen/sing-box (GNU GPL v3.0).
# Modified by xing-chen29 (2026-12-06) for xing-chen29/NEU-campus-ipv6-free-panel.
# Licensed under GNU GPL v3.0 (see LICENSE and NOTICE).

# 当前脚本版本号
VERSION='v2.0.0-panel (2026.12.07)'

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
E[5]="The script supports Debian, Ubuntu, CentOS, Alpine, Armbian, Fedora or Arch systems only. Feedback: [https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[5]="本脚本只支持 Debian、Ubuntu、CentOS、Alpine、Armbian、Fedora 或 Arch 系统,问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
E[6]="Curren operating system is \$SYS.\\\n The system lower than \$SYSTEM \${MAJOR[int]} is not supported. Feedback: [https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[6]="当前操作是 \$SYS\\\n 不支持 \$SYSTEM \${MAJOR[int]} 以下系统,问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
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
E[25]="Curren architecture \$(uname -m) is not supported. Feedback: [https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[25]="当前架构 \$(uname -m) 暂不支持,问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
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
E[42]="Downloading the latest version Sing-box failed, script exits. Feedback:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[42]="下载最新版本 Sing-box 失败，脚本退出，问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
E[43]="The script must be run as root, you can enter sudo -i and then download and run again. Feedback:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[43]="必须以root方式运行脚本，可以输入 sudo -i 后重新下载运行，问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
E[44]="Ports are in used:  \${IN_USED[*]}"
C[44]="正在使用中的端口: \${IN_USED[*]}"
E[45]="Current custom route rules:"
C[45]="当前自定义路由规则:"
E[46]="Warp / warp-go was detected to be running. Please enter the correct server address (IP or domain):"
C[46]="检测到 warp / warp-go 正在运行，请输入确认的服务器地址（IP 或域名）:"
E[47]="No server ip, script exits. Feedback:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[47]="没有 server ip，脚本退出，问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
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
E[93]="Can't get the temporary tunnel domain, script exits. Feedback:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
C[93]="获取不到临时隧道的域名，脚本退出，问题反馈:[https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues]"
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
cnQgaHRtbAppbXBvcnQgaHR0cC5zZXJ2ZXIKaW1wb3J0IGlvCmltcG9ydCBpcGFkZHJlc3MKaW1w
b3J0IGpzb24KaW1wb3J0IG9zCmltcG9ydCByZQppbXBvcnQgc2VjcmV0cwppbXBvcnQgc2h1dGls
CmltcG9ydCBzb2NrZXQKaW1wb3J0IHNxbGl0ZTMKaW1wb3J0IHNzbAppbXBvcnQgc3VicHJvY2Vz
cwppbXBvcnQgc3lzCmltcG9ydCB0aHJlYWRpbmcKaW1wb3J0IHRpbWUKaW1wb3J0IHVybGxpYi5w
YXJzZQppbXBvcnQgdXVpZApmcm9tIHBhdGhsaWIgaW1wb3J0IFBhdGgKCnRyeToKICAgIGltcG9y
dCBmY250bApleGNlcHQgSW1wb3J0RXJyb3I6ICAjIFdpbmRvd3MgdW5pdCB0ZXN0czsgZGVwbG95
ZWQgdGFyZ2V0cyBhcmUgTGludXguCiAgICBmY250bCA9IE5vbmUKCgpXT1JLX0RJUiA9IFBhdGgo
b3MuZW52aXJvbi5nZXQoIlNCX1dPUktfRElSIiwgIi9ldGMvc2luZy1ib3giKSkKQ09ORl9ESVIg
PSBXT1JLX0RJUiAvICJjb25mIgpTVUJTQ1JJQkVfRElSID0gV09SS19ESVIgLyAic3Vic2NyaWJl
IgpVU0VSU19ESVIgPSBXT1JLX0RJUiAvICJ1c2VycyIKREJfUEFUSCA9IFdPUktfRElSIC8gInVz
ZXJzLmRiIgpTSU5HX0JPWCA9IFdPUktfRElSIC8gInNpbmctYm94IgpBRE1JTl9QQUdFX1BBVEgg
PSBXT1JLX0RJUiAvICJhZG1pbi1wYWdlLmh0bWwiCldFQl9IT1NUID0gIjEyNy4wLjAuMSIKV0VC
X1BPUlQgPSBpbnQob3MuZW52aXJvbi5nZXQoIlNCX1VTRVJfV0VCX1BPUlQiLCAiMTgwODEiKSkK
RFJZX1JVTiA9IG9zLmVudmlyb24uZ2V0KCJTQl9VU0VSX0RSWV9SVU4iKSA9PSAiMSIKR0lCID0g
MTAyNCAqKiAzClRJQiA9IDEwMjQgKiogNApERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBID0g
NCAqIFRJQgpTRVJWRVJfUVVPVEFfTUVUQV9LRVkgPSAic2VydmVyX21vbnRobHlfcXVvdGFfYnl0
ZXMiClRSQUZGSUNfTU9OVEhfTUVUQV9LRVkgPSAidHJhZmZpY19jeWNsZV9tb250aCIKQklMTElO
R19SRVNFVF9EQVlfTUVUQV9LRVkgPSAiYmlsbGluZ19yZXNldF9kYXkiCkFVVE9fRElTQUJMRV9N
RVRBX0tFWSA9ICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIKREVGQVVMVF9CSUxMSU5HX1JFU0VU
X0RBWSA9IDEKVFpfQ04gPSBkdC50aW1lem9uZShkdC50aW1lZGVsdGEoaG91cnM9OCkpCkRBVEVf
UkUgPSByZS5jb21waWxlKHIiXlxkezR9LVxkezJ9LVxkezJ9JCIpCkxFR0FDWV9NT05USF9SRSA9
IHJlLmNvbXBpbGUociJeXGR7NH0tXGR7Mn0kIikKTUFYX05PVEVfTEVOR1RIID0gNjQKTUFYX1NQ
RUVEX01CUFMgPSAxMDAwMDAKVkFMSURfU1VCX01PREVTID0gKCJjYW1wdXMiLCAibm9ybWFsIikK
UE9SVF9NSU4gPSAzMDAwMApQT1JUX01BWCA9IDM5OTk5ClRVSUNfUE9SVF9NSU4gPSA0MDAwMApU
VUlDX1BPUlRfTUFYID0gNDk5OTkKQ09VTlRFUl9JTiA9ICJTQlVfSU4iCkNPVU5URVJfT1VUID0g
IlNCVV9PVVQiCkNPVU5URVJfUFJFRklYID0gIlNCVSIKVENfTUFOR0xFX0NIQUlOID0gIlNCVV9U
QyIKVENfTUFSS19CQVNFID0gMTAwMDAKT1VUQk9VTkRfUk9VVEVTX0NPTkZfTkFNRSA9ICIzNV9z
YnVzZXJfb3V0Ym91bmRfcm91dGVzLmpzb24iCk1BTkFHRURfQ09ORl9HTE9CUyA9ICgKICAgICIz
MF9zYnVzZXJfKl9oeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIsCiAgICAiMzFfc2J1c2VyXypfdHVp
Y19pbmJvdW5kcy5qc29uIiwKICAgIE9VVEJPVU5EX1JPVVRFU19DT05GX05BTUUsCikKVVNFUk5B
TUVfUkUgPSByZS5jb21waWxlKHIiXltBLVphLXowLTlfLV17MSwzMn0kIikKVE9LRU5fUkUgPSBy
ZS5jb21waWxlKHIiXlthLWYwLTldezY0fSQiKQpJRkFDRV9SRSA9IHJlLmNvbXBpbGUociJeW0Et
WmEtejAtOV8uOi1dezEsMzJ9JCIpCkFOU0lfUkUgPSByZS5jb21waWxlKHIiXHgxYlxbWzAtOTtd
Km0iKQpESVJFQ1RfUlVMRVNfTUVUQV9LRVkgPSAiZGlyZWN0X3J1bGVzX2pzb24iCkRJUkVDVF9S
VUxFX0dST1VQX0lEUyA9ICgiY25fcGFwZXJzIiwgImVuX3BhcGVycyIsICJjYW1wdXNfY29tbW9u
IiwgImN1c3RvbSIpCkRFRkFVTFRfVVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTiA9IGpzb24u
ZHVtcHMoCiAgICBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUyksIHNlcGFyYXRvcnM9KCIsIiwg
IjoiKQopCkRFRkFVTFRfR0xPQkFMX0RJUkVDVF9SVUxFUzogZGljdFtzdHIsIG9iamVjdF0gPSB7
CiAgICAiZW5hYmxlZF9ncm91cHMiOiBbImN1c3RvbSJdLAogICAgImRpc2FibGVkX2RvbWFpbnMi
OiBbXSwKICAgICJjdXN0b21fZW50cmllcyI6IFtdLAp9CkRJUkVDVF9SVUxFX1BSRVNFVFM6IGRp
Y3Rbc3RyLCBkaWN0W3N0ciwgb2JqZWN0XV0gPSB7CiAgICAiY25fcGFwZXJzIjogewogICAgICAg
ICJpZCI6ICJjbl9wYXBlcnMiLAogICAgICAgICJuYW1lIjogIuS4reaWh+iuuuaWh+W6kyIsCiAg
ICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImNua2kubmV0IiwgImxh
YmVsIjogIuS4reWbveefpee9kSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJ3YW5mYW5nZGF0
YS5jb20uY24iLCAibGFiZWwiOiAi5LiH5pa55pWw5o2uIn0sCiAgICAgICAgICAgIHsiZG9tYWlu
IjogImNxdmlwLmNvbSIsICJsYWJlbCI6ICLnu7Tmma7mnJ/liIoifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAiY2hhb3hpbmcuY29tIiwgImxhYmVsIjogIui2heaYn+WPkeeOsCJ9LAogICAgICAg
ICAgICB7ImRvbWFpbiI6ICJkdXhpdS5jb20iLCAibGFiZWwiOiAi6K+756eA5a2m5pyvIn0sCiAg
ICAgICAgICAgIHsiZG9tYWluIjogIm5zdGwuZ292LmNuIiwgImxhYmVsIjogIuWbveWutuenkeaK
gOWbvuS5puaWh+eMruS4reW/gyJ9LAogICAgICAgIF0sCiAgICB9LAogICAgImVuX3BhcGVycyI6
IHsKICAgICAgICAiaWQiOiAiZW5fcGFwZXJzIiwKICAgICAgICAibmFtZSI6ICLoi7Hmloforrrm
loflupMiLAogICAgICAgICJkb21haW5zIjogWwogICAgICAgICAgICB7ImRvbWFpbiI6ICJpZWVl
Lm9yZyIsICJsYWJlbCI6ICJJRUVFIFhwbG9yZSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJz
Y2llbmNlZGlyZWN0LmNvbSIsICJsYWJlbCI6ICJTY2llbmNlRGlyZWN0In0sCiAgICAgICAgICAg
IHsiZG9tYWluIjogImVsc2V2aWVyLmNvbSIsICJsYWJlbCI6ICJFbHNldmllciJ9LAogICAgICAg
ICAgICB7ImRvbWFpbiI6ICJzcHJpbmdlci5jb20iLCAibGFiZWwiOiAiU3ByaW5nZXIifSwKICAg
ICAgICAgICAgeyJkb21haW4iOiAic3ByaW5nZXJsaW5rLmNvbSIsICJsYWJlbCI6ICJTcHJpbmdl
ckxpbmsifSwKICAgICAgICAgICAgeyJkb21haW4iOiAid2Vib2ZzY2llbmNlLmNvbSIsICJsYWJl
bCI6ICJXZWIgb2YgU2NpZW5jZSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJjbGFyaXZhdGUu
Y29tIiwgImxhYmVsIjogIkNsYXJpdmF0ZSDnp5Hnnb/llK/lrokifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAiYWNtLm9yZyIsICJsYWJlbCI6ICJBQ00gRGlnaXRhbCBMaWJyYXJ5In0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogIm5hdHVyZS5jb20iLCAibGFiZWwiOiAiTmF0dXJlIn0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogIndpbGV5LmNvbSIsICJsYWJlbCI6ICJXaWxleSJ9LAogICAgICAg
ICAgICB7ImRvbWFpbiI6ICJ0YW5kZm9ubGluZS5jb20iLCAibGFiZWwiOiAiVGF5bG9yICYgRnJh
bmNpcyJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJtZHBpLmNvbSIsICJsYWJlbCI6ICJNRFBJ
In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImFjcy5vcmciLCAibGFiZWwiOiAiQUNTIOe+juWb
veWMluWtpuS8miJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJhcHMub3JnIiwgImxhYmVsIjog
IkFQUyDnvo7lm73niannkIblrabkvJoifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiaW9wLm9y
ZyIsICJsYWJlbCI6ICJJT1Ag6Iux5Zu954mp55CG5a2m5LyaIn0sCiAgICAgICAgICAgIHsiZG9t
YWluIjogIm94Zm9yZGpvdXJuYWxzLm9yZyIsICJsYWJlbCI6ICJPeGZvcmQgSm91cm5hbHMifSwK
ICAgICAgICAgICAgeyJkb21haW4iOiAib3VwLmNvbSIsICJsYWJlbCI6ICLniZvmtKXlpKflrabl
h7rniYjnpL4gT1VQIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImNhbWJyaWRnZS5vcmciLCAi
bGFiZWwiOiAi5YmR5qGl5aSn5a2m5Ye654mI56S+In0sCiAgICAgICAgICAgIHsiZG9tYWluIjog
InNhZ2VwdWIuY29tIiwgImxhYmVsIjogIlNBR0UgUHVibGljYXRpb25zIn0sCiAgICAgICAgICAg
IHsiZG9tYWluIjogInNjaWVuY2VkaXJlY3Rhc3NldHMuY29tIiwgImxhYmVsIjogIlNjaWVuY2VE
aXJlY3Qg6Z2Z5oCB6LWE5rqQIn0sCiAgICAgICAgXSwKICAgIH0sCiAgICAiY2FtcHVzX2NvbW1v
biI6IHsKICAgICAgICAiaWQiOiAiY2FtcHVzX2NvbW1vbiIsCiAgICAgICAgIm5hbWUiOiAi5pWZ
6IKy572RIGVkdS5jbiIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWlu
IjogImVkdS5jbiIsICJsYWJlbCI6ICLlhajlm73pq5jmoKHlj4rnp5HnoJTpmaLmiYDln5/lkI0i
fSwKICAgICAgICBdLAogICAgfSwKICAgICJjdXN0b20iOiB7CiAgICAgICAgImlkIjogImN1c3Rv
bSIsCiAgICAgICAgIm5hbWUiOiAi6Ieq5a6a5LmJ55u06L+e572R56uZIiwKICAgICAgICAiZG9t
YWlucyI6IFtdLAogICAgfSwKfQpNVUxUSV9QQVJUX1BVQkxJQ19TVUZGSVhFUyA9IGZyb3plbnNl
dCh7CiAgICAiZWR1LmNuIiwgImdvdi5jbiIsICJjb20uY24iLCAibmV0LmNuIiwgIm9yZy5jbiIs
ICJhYy5jbiIsICJtaWwuY24iLAogICAgImNvLnVrIiwgImFjLnVrIiwgIm9yZy51ayIsICJnb3Yu
dWsiLAogICAgImNvLmpwIiwgImFjLmpwIiwgIm5lLmpwIiwgIm9yLmpwIiwgImdvLmpwIiwKICAg
ICJjb20uaGsiLCAiZWR1LmhrIiwgImdvdi5oayIsICJvcmcuaGsiLAogICAgImNvbS50dyIsICJl
ZHUudHciLCAiZ292LnR3IiwgIm9yZy50dyIsCiAgICAiY29tLmF1IiwgImVkdS5hdSIsICJnb3Yu
YXUiLAogICAgImNvbS5zZyIsICJlZHUuc2ciLAogICAgImNvLmtyIiwgImFjLmtyIiwKfSkKRE9N
QUlOX0xBQkVMX1JFID0gcmUuY29tcGlsZShyIl5bYS16MC05XSg/OlthLXowLTktXXswLDYxfVth
LXowLTldKT8kIikKU1RBQ0tfV0lORE9XX1NFQ09ORFMgPSA2MC4wCkRBSUxZX1VTQUdFX1JFVEVO
VElPTl9EQVlTID0gMzUKIyB1c2VyIGlkIC0+IGNvbWJpbmVkIHVwbG9hZCtkb3dubG9hZCBieXRl
cyBhdCB0aGUgcHJldmlvdXMgYWRtaW4gcG9sbApfc3BlZWRfc2FtcGxlOiB0dXBsZVtmbG9hdCwg
ZGljdFtpbnQsIGludF1dIHwgTm9uZSA9IE5vbmUKIyAoaWRsZV90aWNrcywgdG90YWxfdGlja3Mp
IGZyb20gL3Byb2Mvc3RhdApfY3B1X3NhbXBsZTogdHVwbGVbaW50LCBpbnRdIHwgTm9uZSA9IE5v
bmUKIyBQZXItZmFtaWx5IGJ5dGUgdG90YWxzIGNhcHR1cmVkIGR1cmluZyB0aGUgbGF0ZXN0IHJl
YWRfY291bnRlcnMoKSBjYWxsCl9sYXN0X2ZhbWlseV9jb3VudGVyczogZGljdFtpbnQsIGRpY3Rb
c3RyLCBpbnRdXSA9IHt9CiMgNjAtc2Vjb25kIHNsaWRpbmcgd2luZG93IHN0YXRlIGZvciByZWFs
LXRpbWUgYWNjZXNzX3N0YWNrIHRyYWNraW5nCl9zdGFja19wcmV2X2NvdW50ZXJzOiBkaWN0W2lu
dCwgZGljdFtzdHIsIGludF1dID0ge30KX3N0YWNrX3dpbmRvdzogZGljdFtpbnQsIGxpc3RbdHVw
bGVbZmxvYXQsIGludCwgaW50XV1dID0ge30KX2xhc3RfYWNjZXNzX3N0YWNrOiBkaWN0W2ludCwg
c3RyXSA9IHt9CgoKY2xhc3MgTWFuYWdlckVycm9yKFJ1bnRpbWVFcnJvcik6CiAgICBwYXNzCgoK
Y2xhc3MgV2ViUmVxdWVzdEVycm9yKE1hbmFnZXJFcnJvcik6CiAgICBkZWYgX19pbml0X18oc2Vs
Ziwgc3RhdHVzOiBpbnQsIG1lc3NhZ2U6IHN0cik6CiAgICAgICAgc3VwZXIoKS5fX2luaXRfXyht
ZXNzYWdlKQogICAgICAgIHNlbGYuc3RhdHVzID0gc3RhdHVzCgoKZGVmIG5vd19pc28oKSAtPiBz
dHI6CiAgICByZXR1cm4gZHQuZGF0ZXRpbWUubm93KGR0LnRpbWV6b25lLnV0YykucmVwbGFjZSht
aWNyb3NlY29uZD0wKS5pc29mb3JtYXQoKQoKCmRlZiBydW4oY21kOiBsaXN0W3N0cl0sICosIGNo
ZWNrOiBib29sID0gVHJ1ZSwgY2FwdHVyZTogYm9vbCA9IEZhbHNlKSAtPiBzdWJwcm9jZXNzLkNv
bXBsZXRlZFByb2Nlc3Nbc3RyXToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuIHN1YnBy
b2Nlc3MuQ29tcGxldGVkUHJvY2VzcyhjbWQsIDAsICIiLCAiIikKICAgIHJldHVybiBzdWJwcm9j
ZXNzLnJ1bigKICAgICAgICBjbWQsCiAgICAgICAgY2hlY2s9Y2hlY2ssCiAgICAgICAgdGV4dD1U
cnVlLAogICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUgaWYgY2FwdHVyZSBlbHNlIHN1YnBy
b2Nlc3MuREVWTlVMTCwKICAgICAgICBzdGRlcnI9c3VicHJvY2Vzcy5QSVBFIGlmIGNhcHR1cmUg
ZWxzZSBzdWJwcm9jZXNzLkRFVk5VTEwsCiAgICApCgoKZGVmIGNvbW1hbmRfZXhpc3RzKG5hbWU6
IHN0cikgLT4gYm9vbDoKICAgIHJldHVybiBzaHV0aWwud2hpY2gobmFtZSkgaXMgbm90IE5vbmUK
CgpkZWYgY29ubmVjdCgpIC0+IHNxbGl0ZTMuQ29ubmVjdGlvbjoKICAgIFdPUktfRElSLm1rZGly
KHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9kKFdPUktfRElSLCAwbzc1
NSkKICAgIGNvbm4gPSBzcWxpdGUzLmNvbm5lY3QoREJfUEFUSCwgdGltZW91dD0zMCkKICAgIGNv
bm4ucm93X2ZhY3RvcnkgPSBzcWxpdGUzLlJvdwogICAgY29ubi5leGVjdXRlKCJQUkFHTUEgam91
cm5hbF9tb2RlPVdBTCIpCiAgICBjb25uLmV4ZWN1dGUoIlBSQUdNQSBmb3JlaWduX2tleXM9T04i
KQogICAgY29ubi5leGVjdXRlc2NyaXB0KAogICAgICAgICIiIgogICAgICAgIENSRUFURSBUQUJM
RSBJRiBOT1QgRVhJU1RTIHVzZXJzICgKICAgICAgICAgICAgaWQgSU5URUdFUiBQUklNQVJZIEtF
WSBBVVRPSU5DUkVNRU5ULAogICAgICAgICAgICB1c2VybmFtZSBURVhUIE5PVCBOVUxMIFVOSVFV
RSwKICAgICAgICAgICAgaXNfYWRtaW4gSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sg
KGlzX2FkbWluIElOICgwLCAxKSksCiAgICAgICAgICAgIHRva2VuIFRFWFQgTk9UIE5VTEwgVU5J
UVVFLAogICAgICAgICAgICBwYXNzd29yZCBURVhUIE5PVCBOVUxMLAogICAgICAgICAgICBwb3J0
IElOVEVHRVIgTk9UIE5VTEwgVU5JUVVFLAogICAgICAgICAgICBxdW90YV9ieXRlcyBJTlRFR0VS
IE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAocXVvdGFfYnl0ZXMgPj0gMCksCiAgICAgICAgICAg
IHVwbG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodXBsb2FkX2J5
dGVzID49IDApLAogICAgICAgICAgICBkb3dubG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERF
RkFVTFQgMCBDSEVDSyAoZG93bmxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIGxhc3RfdXBs
b2FkX2NvdW50ZXIgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAsCiAgICAgICAgICAgIGxhc3Rf
ZG93bmxvYWRfY291bnRlciBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCwKICAgICAgICAgICAg
ZW5hYmxlZCBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMSBDSEVDSyAoZW5hYmxlZCBJTiAoMCwg
MSkpLAogICAgICAgICAgICBkaXNhYmxlZF9yZWFzb24gVEVYVCBOT1QgTlVMTCBERUZBVUxUICcn
LAogICAgICAgICAgICBub3RlIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJywKICAgICAgICAgICAg
ZXhwaXJlc19hdCBURVhUIE5PVCBOVUxMIERFRkFVTFQgJycsCiAgICAgICAgICAgIHN1Yl9tb2Rl
IFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnY2FtcHVzJyBDSEVDSyAoc3ViX21vZGUgSU4gKCdjYW1w
dXMnLCAnbm9ybWFsJykpLAogICAgICAgICAgICBkaXJlY3RfcnVsZV9ncm91cHMgVEVYVCBOT1Qg
TlVMTCBERUZBVUxUICdbImNuX3BhcGVycyIsImVuX3BhcGVycyIsImNhbXB1c19jb21tb24iLCJj
dXN0b20iXScsCiAgICAgICAgICAgIGFzc2lnbmVkX2lwcyBURVhUIE5PVCBOVUxMIERFRkFVTFQg
J1tdJywKICAgICAgICAgICAgZG93bl9tYnBzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENI
RUNLIChkb3duX21icHMgPj0gMCksCiAgICAgICAgICAgIHVwX21icHMgSU5URUdFUiBOT1QgTlVM
TCBERUZBVUxUIDAgQ0hFQ0sgKHVwX21icHMgPj0gMCksCiAgICAgICAgICAgIGNyZWF0ZWRfYXQg
VEVYVCBOT1QgTlVMTCwKICAgICAgICAgICAgdXBkYXRlZF9hdCBURVhUIE5PVCBOVUxMCiAgICAg
ICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUgSUYgTk9UIEVYSVNUUyBtZXRhICgKICAgICAgICAg
ICAga2V5IFRFWFQgUFJJTUFSWSBLRVksCiAgICAgICAgICAgIHZhbHVlIFRFWFQgTk9UIE5VTEwK
ICAgICAgICApOwogICAgICAgIENSRUFURSBUQUJMRSBJRiBOT1QgRVhJU1RTIGRhaWx5X3VzYWdl
ICgKICAgICAgICAgICAgZGF5IFRFWFQgTk9UIE5VTEwsCiAgICAgICAgICAgIHVzZXJfaWQgSU5U
RUdFUiBOT1QgTlVMTCwKICAgICAgICAgICAgdXBsb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwg
REVGQVVMVCAwIENIRUNLICh1cGxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIGRvd25sb2Fk
X2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLIChkb3dubG9hZF9ieXRlcyA+
PSAwKSwKICAgICAgICAgICAgUFJJTUFSWSBLRVkgKGRheSwgdXNlcl9pZCkKICAgICAgICApOwog
ICAgICAgIENSRUFURSBUQUJMRSBJRiBOT1QgRVhJU1RTIGFkbWluX2xvZ2luX3Rva2VucyAoCiAg
ICAgICAgICAgIHRva2VuIFRFWFQgUFJJTUFSWSBLRVksCiAgICAgICAgICAgIGV4cGlyZXNfYXQg
SU5URUdFUiBOT1QgTlVMTCwKICAgICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBOVUxMCiAg
ICAgICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUgSUYgTk9UIEVYSVNUUyBhZG1pbl9zZXNzaW9u
cyAoCiAgICAgICAgICAgIHNlc3Npb25faWQgVEVYVCBQUklNQVJZIEtFWSwKICAgICAgICAgICAg
ZXhwaXJlc19hdCBJTlRFR0VSIE5PVCBOVUxMLAogICAgICAgICAgICBjcmVhdGVkX2F0IFRFWFQg
Tk9UIE5VTEwKICAgICAgICApOwogICAgICAgICIiIgogICAgKQogICAgY29sdW1ucyA9IHtyb3db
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
ICAgICApCiAgICBpZiAiYXNzaWduZWRfaXBzIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25u
LmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIGFzc2ln
bmVkX2lwcyBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ1tdJyIKICAgICAgICApCiAgICBpZiAiZG93
bl9tYnBzIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAg
ICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIGRvd25fbWJwcyBJTlRFR0VSIE5PVCBOVUxM
IERFRkFVTFQgMCBDSEVDSyAoZG93bl9tYnBzID49IDApIgogICAgICAgICkKICAgIGlmICJ1cF9t
YnBzIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJB
TFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIHVwX21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZB
VUxUIDAgQ0hFQ0sgKHVwX21icHMgPj0gMCkiCiAgICAgICAgKQogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJDUkVBVEUgVU5JUVVFIElOREVYIElGIE5PVCBFWElTVFMgaWR4X3VzZXJzX3R1aWNf
cG9ydCAiCiAgICAgICAgIk9OIHVzZXJzKHR1aWNfcG9ydCkgV0hFUkUgdHVpY19wb3J0ID4gMCIK
ICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1l
dGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAgIChTRVJWRVJfUVVPVEFfTUVUQV9L
RVksIHN0cihERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBKSksCiAgICApCiAgICBjb25uLmV4
ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFM
VUVTICg/LD8pIiwKICAgICAgICAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksIHN0cihERUZB
VUxUX0JJTExJTkdfUkVTRVRfREFZKSksCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
IklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAg
ICAgICAoQVVUT19ESVNBQkxFX01FVEFfS0VZLCAiMCIpLAogICAgKQogICAgY29ubi5leGVjdXRl
KAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAo
Pyw/KSIsCiAgICAgICAgKAogICAgICAgICAgICBESVJFQ1RfUlVMRVNfTUVUQV9LRVksCiAgICAg
ICAgICAgIGpzb24uZHVtcHMoREVGQVVMVF9HTE9CQUxfRElSRUNUX1JVTEVTLCBlbnN1cmVfYXNj
aWk9RmFsc2UsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSksCiAgICAgICAgKSwKICAgICkKICAgIGN5
Y2xlX2lkID0gY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm4pCiAgICBleGlzdGluZ19jeWNsZSA9
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9
PyIsIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgaWYgZXhp
c3RpbmdfY3ljbGUgaXMgTm9uZToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJJ
TlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAgICAgKFRS
QUZGSUNfTU9OVEhfTUVUQV9LRVksIGN5Y2xlX2lkKSwKICAgICAgICApCiAgICBlbGlmIExFR0FD
WV9NT05USF9SRS5mdWxsbWF0Y2goZXhpc3RpbmdfY3ljbGVbInZhbHVlIl0pOgogICAgICAgICMg
U21vb3RoIG1pZ3JhdGlvbiBmcm9tIGxlZ2FjeSBZWVlZLU1NIHRvIFlZWVktTU0tREQgd2l0aG91
dCB6ZXJvaW5nIHVzYWdlLgogICAgICAgIGlmIGV4aXN0aW5nX2N5Y2xlWyJ2YWx1ZSJdIGluIHtu
b3dfY24oKS5zdHJmdGltZSgiJVktJW0iKSwgY3ljbGVfaWRbOjddfToKICAgICAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSBtZXRhIFNFVCB2YWx1ZT0/IFdIRVJF
IGtleT0/IiwKICAgICAgICAgICAgICAgIChjeWNsZV9pZCwgVFJBRkZJQ19NT05USF9NRVRBX0tF
WSksCiAgICAgICAgICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHRyeToKICAgICAgICBvcy5j
aG1vZChEQl9QQVRILCAwbzYwMCkKICAgIGV4Y2VwdCBGaWxlTm90Rm91bmRFcnJvcjoKICAgICAg
ICBwYXNzCiAgICByZXR1cm4gY29ubgoKCmRlZiBjb25uZWN0X3JlYWRvbmx5KCkgLT4gc3FsaXRl
My5Db25uZWN0aW9uOgogICAgIiIiT3BlbiBTUUxpdGUgaW4gcmVhZC1vbmx5IG1vZGUgKFdBTC1z
YWZlLCBuZXZlciBhY3F1aXJlcyBhIHdyaXRlIGxvY2spLiIiIgogICAgaWYgbm90IERCX1BBVEgu
ZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDUwMywgIuaVsOaNruW6k+Ww
muacquWIneWni+WMluOAgiIpCiAgICBjb25uID0gc3FsaXRlMy5jb25uZWN0KGYie0RCX1BBVEgu
cmVzb2x2ZSgpLmFzX3VyaSgpfT9tb2RlPXJvIiwgdXJpPVRydWUsIHRpbWVvdXQ9MTApCiAgICBj
b25uLnJvd19mYWN0b3J5ID0gc3FsaXRlMy5Sb3cKICAgIHJldHVybiBjb25uCgoKQGNvbnRleHRs
aWIuY29udGV4dG1hbmFnZXIKZGVmIHByb2Nlc3NfbG9jaygpOgogICAgV09SS19ESVIubWtkaXIo
cGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgbG9ja19wYXRoID0gV09SS19ESVIgLyAi
c2ItdXNlci5sb2NrIgogICAgd2l0aCBsb2NrX3BhdGgub3BlbigiYSsiLCBlbmNvZGluZz0idXRm
LTgiKSBhcyBsb2NrX2ZpbGU6CiAgICAgICAgb3MuY2htb2QobG9ja19wYXRoLCAwbzYwMCkKICAg
ICAgICBpZiBmY250bCBpcyBub3QgTm9uZToKICAgICAgICAgICAgZmNudGwuZmxvY2sobG9ja19m
aWxlLmZpbGVubygpLCBmY250bC5MT0NLX0VYKQogICAgICAgIHlpZWxkCgoKZGVmIHBhcnNlX3F1
b3RhX2diKHZhbHVlOiBzdHIpIC0+IGludDoKICAgIHRyeToKICAgICAgICBhbW91bnQgPSBkZWNp
bWFsLkRlY2ltYWwodmFsdWUpCiAgICBleGNlcHQgZGVjaW1hbC5JbnZhbGlkT3BlcmF0aW9uIGFz
IGV4YzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIua1gemHj+mineW6puW/hemhu+aYr+aV
sOWtl++8jOWNleS9jeS4uiBHQu+8mzAg6KGo56S65LiN6ZmQ6YeP44CCIikgZnJvbSBleGMKICAg
IGlmIG5vdCBhbW91bnQuaXNfZmluaXRlKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLm
tYHph4/pop3luqblv4XpobvmmK/mnInpmZDmlbDlrZfvvIzljZXkvY3kuLogR0LvvJswIOihqOek
uuS4jemZkOmHj+OAgiIpCiAgICBpZiBhbW91bnQgPCAwOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi5rWB6YeP6aKd5bqm5LiN6IO95bCP5LqOIDDjgIIiKQogICAgcXVvdGFfYnl0ZXMgPSBp
bnQoYW1vdW50ICogR0lCKQogICAgaWYgcXVvdGFfYnl0ZXMgPiAyICoqIDYzIC0gMToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIua1gemHj+mineW6pui/h+Wkp+OAgiIpCiAgICByZXR1cm4g
cXVvdGFfYnl0ZXMKCgpkZWYgcGFyc2Vfc2VydmVyX3F1b3RhX3RiKHZhbHVlOiBzdHIpIC0+IGlu
dDoKICAgIHRyeToKICAgICAgICBhbW91bnQgPSBkZWNpbWFsLkRlY2ltYWwodmFsdWUpCiAgICBl
eGNlcHQgZGVjaW1hbC5JbnZhbGlkT3BlcmF0aW9uIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoIuacjeWKoeWZqOaciOa1gemHj+W/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBU
QuOAgiIpIGZyb20gZXhjCiAgICBpZiBub3QgYW1vdW50LmlzX2Zpbml0ZSgpIG9yIGFtb3VudCA8
PSAwOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP5b+F6aG7
5piv5aSn5LqOIDAg55qE5pyJ6ZmQ5pWw5a2X77yM5Y2V5L2N5Li6IFRC44CCIikKICAgIHF1b3Rh
X2J5dGVzID0gaW50KGFtb3VudCAqIFRJQikKICAgIGlmIHF1b3RhX2J5dGVzID4gMiAqKiA2MyAt
IDE6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnI3liqHlmajmnIjmtYHph4/kuIrpmZDo
v4flpKfjgIIiKQogICAgcmV0dXJuIHF1b3RhX2J5dGVzCgoKZGVmIGZtdF9nYih2YWx1ZTogaW50
KSAtPiBzdHI6CiAgICByZXR1cm4gZiJ7dmFsdWUgLyBHSUI6LjJmfSBHQiIKCgpkZWYgZm10X3Ry
YWZmaWModmFsdWU6IGludCkgLT4gc3RyOgogICAgaWYgdmFsdWUgPj0gVElCOgogICAgICAgIHJl
dHVybiBmInt2YWx1ZSAvIFRJQjouMmZ9IFRCIgogICAgcmV0dXJuIGZtdF9nYih2YWx1ZSkKCgpk
ZWYgbm93X2NuKCkgLT4gZHQuZGF0ZXRpbWU6CiAgICByZXR1cm4gZHQuZGF0ZXRpbWUubm93KFRa
X0NOKQoKCmRlZiB0b2RheV9jbl9zdHIoKSAtPiBzdHI6CiAgICByZXR1cm4gbm93X2NuKCkuc3Ry
ZnRpbWUoIiVZLSVtLSVkIikKCgpkZWYgcGFyc2VfYmlsbGluZ19yZXNldF9kYXkodmFsdWU6IG9i
amVjdCkgLT4gaW50OgogICAgaWYgaXNpbnN0YW5jZSh2YWx1ZSwgYm9vbCk6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKCLotKbljZXph43nva7ml6Xlv4XpobvmmK8gMSDliLAgMzEg5LmL6Ze0
55qE5pW05pWw44CCIikKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGludCk6CiAgICAgICAgZGF5
ID0gdmFsdWUKICAgIGVsaWYgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKSBhbmQgdmFsdWUuc3RyaXAo
KS5pc2RpZ2l0KCk6CiAgICAgICAgZGF5ID0gaW50KHZhbHVlLnN0cmlwKCkpCiAgICBlbHNlOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5Yiw
IDMxIOS5i+mXtOeahOaVtOaVsOOAgiIpCiAgICBpZiBub3QgMSA8PSBkYXkgPD0gMzE6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKCLotKbljZXph43nva7ml6Xlv4XpobvmmK8gMSDliLAgMzEg
5LmL6Ze055qE5pW05pWw44CCIikKICAgIHJldHVybiBkYXkKCgpkZWYgcGFyc2Vfbm90ZSh2YWx1
ZTogb2JqZWN0KSAtPiBzdHI6CiAgICBpZiB2YWx1ZSBpcyBOb25lOgogICAgICAgIHJldHVybiAi
IgogICAgaWYgbm90IGlzaW5zdGFuY2UodmFsdWUsIHN0cik6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLlpIfms6jlv4XpobvmmK/lrZfnrKbkuLLjgIIiKQogICAgY2xlYW5lZCA9IHZhbHVl
LnN0cmlwKCkKICAgIGlmIGxlbihjbGVhbmVkKSA+IE1BWF9OT1RFX0xFTkdUSDoKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoZiLlpIfms6jplb/luqbkuI3og73otoXov4cge01BWF9OT1RFX0xF
TkdUSH0g5Liq5a2X56ym44CCIikKICAgIHJldHVybiBjbGVhbmVkCgoKZGVmIHBhcnNlX2V4cGly
ZXNfYXQodmFsdWU6IG9iamVjdCkgLT4gc3RyOgogICAgaWYgdmFsdWUgaXMgTm9uZToKICAgICAg
ICByZXR1cm4gIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHZhbHVlLCBzdHIpOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel5pyf5qC85byP5peg5pWI77yM5bqU5Li6IFlZWVkt
TU0tREQg5oiW55WZ56m644CCIikKICAgIGNsZWFuZWQgPSB2YWx1ZS5zdHJpcCgpCiAgICBpZiBu
b3QgY2xlYW5lZDoKICAgICAgICByZXR1cm4gIiIKICAgIGlmIG5vdCBEQVRFX1JFLmZ1bGxtYXRj
aChjbGVhbmVkKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIsOacn+aXpeacn+agvOW8
j+aXoOaViO+8jOW6lOS4uiBZWVlZLU1NLUREIOaIlueVmeepuuOAgiIpCiAgICB0cnk6CiAgICAg
ICAgZHQuZGF0ZS5mcm9taXNvZm9ybWF0KGNsZWFuZWQpCiAgICBleGNlcHQgVmFsdWVFcnJvciBh
cyBleGM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6XmnJ/kuI3mmK/mnInm
lYjnmoTlhazljobml6XmnJ/jgIIiKSBmcm9tIGV4YwogICAgcmV0dXJuIGNsZWFuZWQKCgpkZWYg
cGFyc2Vfc3ViX21vZGUodmFsdWU6IG9iamVjdCkgLT4gc3RyOgogICAgaWYgbm90IGlzaW5zdGFu
Y2UodmFsdWUsIHN0cikgb3IgdmFsdWUgbm90IGluIFZBTElEX1NVQl9NT0RFUzoKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoIuiuoumYheaooeW8j+WPquiDveaYryBjYW1wdXMg5oiWIG5vcm1h
bOOAgiIpCiAgICByZXR1cm4gdmFsdWUKCgpkZWYgcGFyc2Vfc3BlZWRfbWJwcyh2YWx1ZTogb2Jq
ZWN0LCBsYWJlbDogc3RyID0gIue9kemAn+S4iumZkCIpIC0+IGludDoKICAgIGlmIHZhbHVlIGlz
IE5vbmUgb3IgdmFsdWUgPT0gIiI6CiAgICAgICAgcmV0dXJuIDAKICAgIGlmIGlzaW5zdGFuY2Uo
dmFsdWUsIGJvb2wpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3lv4Xpobvm
mK/pnZ7otJ/mlbTmlbDvvIhNYnBz77yJ44CCIikKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGlu
dCk6CiAgICAgICAgbWJwcyA9IHZhbHVlCiAgICBlbGlmIGlzaW5zdGFuY2UodmFsdWUsIGZsb2F0
KToKICAgICAgICBpZiBub3QgdmFsdWUuaXNfaW50ZWdlcigpOgogICAgICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoZiJ7bGFiZWx95b+F6aG75piv5pW05pWw77yITWJwc++8ieOAgiIpCiAgICAg
ICAgbWJwcyA9IGludCh2YWx1ZSkKICAgIGVsaWYgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKToKICAg
ICAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQogICAgICAgIGlmIG5vdCBjbGVhbmVkOgogICAg
ICAgICAgICByZXR1cm4gMAogICAgICAgIGlmIG5vdCByZS5mdWxsbWF0Y2gociJcZCsiLCBjbGVh
bmVkKToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYie2xhYmVsfeW/hemhu+aYr+md
nui0n+aVtOaVsO+8iE1icHPvvInjgIIiKQogICAgICAgIG1icHMgPSBpbnQoY2xlYW5lZCkKICAg
IGVsc2U6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYie2xhYmVsfeW/hemhu+aYr+mdnui0
n+aVtOaVsO+8iE1icHPvvInjgIIiKQogICAgaWYgbWJwcyA8IDAgb3IgbWJwcyA+IE1BWF9TUEVF
RF9NQlBTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3ojIPlm7Tlv4Xpobvl
nKggMCDliLAge01BWF9TUEVFRF9NQlBTfSBNYnBzIOS5i+mXtOOAgiIpCiAgICByZXR1cm4gbWJw
cwoKCmRlZiBleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lOiBzdHIpIC0+IHN0ciB8IE5vbmU6
CiAgICBtYXRjaCA9IHJlLnNlYXJjaChyInNlcnZlcjpccyooW14sXH1dKykiLCBsaW5lKQogICAg
aWYgbm90IG1hdGNoOgogICAgICAgIHJldHVybiBOb25lCiAgICByYXcgPSBtYXRjaC5ncm91cCgx
KS5zdHJpcCgpLnN0cmlwKCInXCIiKS5zdHJpcCgiW10iKQogICAgdHJ5OgogICAgICAgIHJldHVy
biBzdHIoaXBhZGRyZXNzLmlwX2FkZHJlc3MocmF3KSkKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgog
ICAgICAgIHJldHVybiBOb25lCgoKX2F2YWlsYWJsZV9pcHNfY2FjaGU6IHR1cGxlW2Zsb2F0LCBz
dHIsIGxpc3RbZGljdFtzdHIsIHN0cl1dXSB8IE5vbmUgPSBOb25lCgoKZGVmIGF2YWlsYWJsZV9z
ZXJ2ZXJfaXBzKCkgLT4gbGlzdFtkaWN0W3N0ciwgc3RyXV06CiAgICAiIiJEaXNjb3ZlciBwdWJs
aWMgc2VydmVyIElQdjQvSVB2NiBhZGRyZXNzZXMgZnJvbSBwcm94eSB0ZW1wbGF0ZSBhbmQgbGl2
ZSBOSUNzLiIiIgogICAgZ2xvYmFsIF9hdmFpbGFibGVfaXBzX2NhY2hlCiAgICBub3dfbW9ubyA9
IHRpbWUubW9ub3RvbmljKCkKICAgIGNhY2hlX2tleSA9IHN0cihTVUJTQ1JJQkVfRElSKQogICAg
aWYgKAogICAgICAgIG5vdCBEUllfUlVOCiAgICAgICAgYW5kIF9hdmFpbGFibGVfaXBzX2NhY2hl
IGlzIG5vdCBOb25lCiAgICAgICAgYW5kIF9hdmFpbGFibGVfaXBzX2NhY2hlWzFdID09IGNhY2hl
X2tleQogICAgICAgIGFuZCAobm93X21vbm8gLSBfYXZhaWxhYmxlX2lwc19jYWNoZVswXSkgPCAx
MC4wCiAgICApOgogICAgICAgIHJldHVybiBjb3B5LmRlZXBjb3B5KF9hdmFpbGFibGVfaXBzX2Nh
Y2hlWzJdKQoKICAgIHNlZW46IHNldFtzdHJdID0gc2V0KCkKICAgIGl0ZW1zOiBsaXN0W2RpY3Rb
c3RyLCBzdHJdXSA9IFtdCgogICAgZGVmIF9hZGQocmF3X2lwOiBzdHIpIC0+IE5vbmU6CiAgICAg
ICAgdHJ5OgogICAgICAgICAgICBhZGRyID0gaXBhZGRyZXNzLmlwX2FkZHJlc3MocmF3X2lwLnN0
cmlwKCJbXSAiKSkKICAgICAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICAgICAgcmV0dXJu
CiAgICAgICAgaWYgYWRkci5pc19sb29wYmFjayBvciBhZGRyLmlzX2xpbmtfbG9jYWwgb3IgYWRk
ci5pc19tdWx0aWNhc3Qgb3IgYWRkci5pc191bnNwZWNpZmllZDoKICAgICAgICAgICAgcmV0dXJu
CiAgICAgICAgbm9ybSA9IHN0cihhZGRyKQogICAgICAgIGlmIG5vcm0gaW4gc2VlbjoKICAgICAg
ICAgICAgcmV0dXJuCiAgICAgICAgc2Vlbi5hZGQobm9ybSkKICAgICAgICBpdGVtcy5hcHBlbmQo
eyJpcCI6IG5vcm0sICJmYW1pbHkiOiAiaXB2NiIgaWYgYWRkci52ZXJzaW9uID09IDYgZWxzZSAi
aXB2NCJ9KQoKICAgIHRyeToKICAgICAgICBmb3IgbGluZSBpbiBiYXNlX3Byb3h5X2xpbmVzKCk6
CiAgICAgICAgICAgIGlwX3ZhbCA9IGV4dHJhY3RfcHJveHlfc2VydmVyX2lwKGxpbmUpCiAgICAg
ICAgICAgIGlmIGlwX3ZhbDoKICAgICAgICAgICAgICAgIF9hZGQoaXBfdmFsKQogICAgZXhjZXB0
IE1hbmFnZXJFcnJvcjoKICAgICAgICBwYXNzCgogICAgaWYgbm90IERSWV9SVU4gYW5kIGNvbW1h
bmRfZXhpc3RzKCJpcCIpOgogICAgICAgIHJlcyA9IHJ1bihbImlwIiwgIi1vIiwgImFkZHIiLCAi
c2hvdyIsICJzY29wZSIsICJnbG9iYWwiXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAg
ICAgICBmb3IgbGluZSBpbiByZXMuc3Rkb3V0LnNwbGl0bGluZXMoKToKICAgICAgICAgICAgaWYg
cmUuc2VhcmNoKHIiXGIoPzp0ZW50YXRpdmV8ZGFkZmFpbGVkKVxiIiwgbGluZSk6CiAgICAgICAg
ICAgICAgICBjb250aW51ZQogICAgICAgICAgICBtID0gcmUuc2VhcmNoKHIiXGJpbmV0Nj9ccyso
WzAtOWEtZkEtRjouXSspL1xkKyIsIGxpbmUpCiAgICAgICAgICAgIGlmIG5vdCBtOgogICAgICAg
ICAgICAgICAgY29udGludWUKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgYWRkciA9
IGlwYWRkcmVzcy5pcF9hZGRyZXNzKG0uZ3JvdXAoMSkpCiAgICAgICAgICAgIGV4Y2VwdCBWYWx1
ZUVycm9yOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgaWYgYWRkci5pc19w
cml2YXRlIG9yIG5vdCBhZGRyLmlzX2dsb2JhbDoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAg
ICAgICAgICAgIF9hZGQoc3RyKGFkZHIpKQoKICAgIGlmIG5vdCBEUllfUlVOOgogICAgICAgIF9h
dmFpbGFibGVfaXBzX2NhY2hlID0gKG5vd19tb25vLCBjYWNoZV9rZXksIGNvcHkuZGVlcGNvcHko
aXRlbXMpKQogICAgcmV0dXJuIGl0ZW1zCgoKZGVmIHBhcnNlX2Fzc2lnbmVkX2lwcyh2YWx1ZTog
b2JqZWN0LCAqLCB2YWxpZGF0ZV9hdmFpbGFibGU6IGJvb2wgPSBGYWxzZSkgLT4gbGlzdFtzdHJd
OgogICAgaWYgdmFsdWUgaXMgTm9uZSBvciB2YWx1ZSA9PSAiIjoKICAgICAgICByZXR1cm4gW10K
ICAgIHJhd19saXN0OiBvYmplY3QgPSB2YWx1ZQogICAgaWYgaXNpbnN0YW5jZSh2YWx1ZSwgc3Ry
KToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHJhd19saXN0ID0ganNvbi5sb2Fkcyh2YWx1ZSkK
ICAgICAgICBleGNlcHQganNvbi5KU09ORGVjb2RlRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoImFzc2lnbmVkX2lwcyDlv4XpobvmmK8gSVAg5Zyw5Z2A5pWw57uE
44CCIikgZnJvbSBleGMKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhd19saXN0LCBsaXN0KToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImFzc2lnbmVkX2lwcyDlv4XpobvmmK8gSVAg5Zyw5Z2A
5pWw57uE44CCIikKICAgIG5vcm1hbGl6ZWQ6IGxpc3Rbc3RyXSA9IFtdCiAgICBzZWVuOiBzZXRb
c3RyXSA9IHNldCgpCiAgICBmb3IgaXRlbSBpbiByYXdfbGlzdDoKICAgICAgICBpZiBub3QgaXNp
bnN0YW5jZShpdGVtLCBzdHIpOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImFzc2ln
bmVkX2lwcyDkuK3nmoTmr4/kuIDpobnpg73lv4XpobvmmK/lrZfnrKbkuLLlvaLlvI/nmoQgSVAg
5Zyw5Z2A44CCIikKICAgICAgICBjbGVhbmVkID0gaXRlbS5zdHJpcCgpLnN0cmlwKCJbXSIpCiAg
ICAgICAgaWYgbm90IGNsZWFuZWQ6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICBpcF9zdHIgPSBzdHIoaXBhZGRyZXNzLmlwX2FkZHJlc3MoY2xlYW5lZCkpCiAg
ICAgICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgogICAgICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoZiLml6DmlYjnmoQgSVAg5Zyw5Z2A77yae2l0ZW19IikgZnJvbSBleGMKICAgICAgICBp
ZiBpcF9zdHIgbm90IGluIHNlZW46CiAgICAgICAgICAgIHNlZW4uYWRkKGlwX3N0cikKICAgICAg
ICAgICAgbm9ybWFsaXplZC5hcHBlbmQoaXBfc3RyKQogICAgaWYgdmFsaWRhdGVfYXZhaWxhYmxl
IGFuZCBub3JtYWxpemVkOgogICAgICAgIGF2YWlsID0ge2VudHJ5WyJpcCJdIGZvciBlbnRyeSBp
biBhdmFpbGFibGVfc2VydmVyX2lwcygpfQogICAgICAgIGlmIGF2YWlsOgogICAgICAgICAgICB1
bmtub3duID0gW2lwIGZvciBpcCBpbiBub3JtYWxpemVkIGlmIGlwIG5vdCBpbiBhdmFpbF0KICAg
ICAgICAgICAgaWYgdW5rbm93bjoKICAgICAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihm
IuaJgOmAiSBJUCDkuI3lnKjlvZPliY3mnI3liqHlmajlj6/nlKjlnLDlnYDliJfooajkuK3vvJp7
JywgJy5qb2luKHVua25vd24pfSIpCiAgICByZXR1cm4gbm9ybWFsaXplZAoKCmRlZiBwYXJzZV91
c2VyX2Fzc2lnbmVkX2lwcyhyYXc6IG9iamVjdCkgLT4gbGlzdFtzdHJdOgogICAgdHJ5OgogICAg
ICAgIHJldHVybiBwYXJzZV9hc3NpZ25lZF9pcHMocmF3LCB2YWxpZGF0ZV9hdmFpbGFibGU9RmFs
c2UpCiAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgIHJldHVybiBbXQoKCmRlZiBpc191
c2VyX2V4cGlyZWQocm93OiBzcWxpdGUzLlJvdywgdG9kYXk6IHN0ciB8IE5vbmUgPSBOb25lKSAt
PiBib29sOgogICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHJldHVybiBGYWxzZQogICAg
ZXhwaXJlc19hdCA9IHJvd1siZXhwaXJlc19hdCJdCiAgICBpZiBub3QgZXhwaXJlc19hdDoKICAg
ICAgICByZXR1cm4gRmFsc2UKICAgIHJlZiA9IHRvZGF5X2NuX3N0cigpIGlmIHRvZGF5IGlzIE5v
bmUgZWxzZSB0b2RheQogICAgcmV0dXJuIHJlZiA+IGV4cGlyZXNfYXQKCgpkZWYgZXhwaXJlc19h
dF91bml4X3RzKGV4cGlyZXNfYXQ6IHN0cikgLT4gaW50IHwgTm9uZToKICAgIGlmIG5vdCBleHBp
cmVzX2F0OgogICAgICAgIHJldHVybiBOb25lCiAgICBkYXRlX29iaiA9IGR0LmRhdGUuZnJvbWlz
b2Zvcm1hdChleHBpcmVzX2F0KQogICAgZW5kX29mX2RheSA9IGR0LmRhdGV0aW1lKAogICAgICAg
IGRhdGVfb2JqLnllYXIsIGRhdGVfb2JqLm1vbnRoLCBkYXRlX29iai5kYXksIDIzLCA1OSwgNTks
IHR6aW5mbz1UWl9DTgogICAgKQogICAgcmV0dXJuIGludChlbmRfb2ZfZGF5LnRpbWVzdGFtcCgp
KQoKCmRlZiBiaWxsaW5nX2N5Y2xlX3N0YXJ0KHJlc2V0X2RheTogaW50LCB0b2RheTogZHQuZGF0
ZSB8IE5vbmUgPSBOb25lKSAtPiBzdHI6CiAgICByZWYgPSBub3dfY24oKS5kYXRlKCkgaWYgdG9k
YXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAgICBjbGFtcGVkID0gbWluKHJlc2V0X2RheSwgY2FsZW5k
YXIubW9udGhyYW5nZShyZWYueWVhciwgcmVmLm1vbnRoKVsxXSkKICAgIGlmIHJlZi5kYXkgPj0g
Y2xhbXBlZDoKICAgICAgICByZXR1cm4gZHQuZGF0ZShyZWYueWVhciwgcmVmLm1vbnRoLCBjbGFt
cGVkKS5pc29mb3JtYXQoKQogICAgaWYgcmVmLm1vbnRoID09IDE6CiAgICAgICAgcHJldl95ZWFy
LCBwcmV2X21vbnRoID0gcmVmLnllYXIgLSAxLCAxMgogICAgZWxzZToKICAgICAgICBwcmV2X3ll
YXIsIHByZXZfbW9udGggPSByZWYueWVhciwgcmVmLm1vbnRoIC0gMQogICAgcHJldl9jbGFtcGVk
ID0gbWluKHJlc2V0X2RheSwgY2FsZW5kYXIubW9udGhyYW5nZShwcmV2X3llYXIsIHByZXZfbW9u
dGgpWzFdKQogICAgcmV0dXJuIGR0LmRhdGUocHJldl95ZWFyLCBwcmV2X21vbnRoLCBwcmV2X2Ns
YW1wZWQpLmlzb2Zvcm1hdCgpCgoKZGVmIGN1cnJlbnRfdHJhZmZpY19tb250aChyZXNldF9kYXk6
IGludCB8IE5vbmUgPSBOb25lKSAtPiBzdHI6CiAgICBkYXkgPSBERUZBVUxUX0JJTExJTkdfUkVT
RVRfREFZIGlmIHJlc2V0X2RheSBpcyBOb25lIGVsc2UgcmVzZXRfZGF5CiAgICByZXR1cm4gYmls
bGluZ19jeWNsZV9zdGFydChkYXkpCgoKZGVmIGJpbGxpbmdfcmVzZXRfZGF5KGNvbm46IHNxbGl0
ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJT
RUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKEJJTExJTkdfUkVTRVRfREFZX01F
VEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgdHJ5OgogICAgICAgIHZhbHVlID0gaW50KHJv
d1sidmFsdWUiXSkgaWYgcm93IGlzIG5vdCBOb25lIGVsc2UgREVGQVVMVF9CSUxMSU5HX1JFU0VU
X0RBWQogICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgIHZhbHVlID0g
REVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWQogICAgaWYgbm90IDEgPD0gdmFsdWUgPD0gMzE6CiAg
ICAgICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICByZXR1cm4gdmFsdWUK
CgpkZWYgY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4g
c3RyOgogICAgZGF5ID0gYmlsbGluZ19yZXNldF9kYXkoY29ubikKICAgIGlmIGRheSA9PSBERUZB
VUxUX0JJTExJTkdfUkVTRVRfREFZOgogICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9u
dGgoKQogICAgdHJ5OgogICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9udGgoZGF5KQog
ICAgZXhjZXB0IFR5cGVFcnJvcjoKICAgICAgICByZXR1cm4gY3VycmVudF90cmFmZmljX21vbnRo
KCkKCgpkZWYgc2V0X2JpbGxpbmdfcmVzZXRfZGF5KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwg
ZGF5OiBpbnQpIC0+IE5vbmU6CiAgICB2YWxpZF9kYXkgPSBwYXJzZV9iaWxsaW5nX3Jlc2V0X2Rh
eShkYXkpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZh
bHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBT
RVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChCSUxMSU5HX1JFU0VUX0RBWV9NRVRB
X0tFWSwgc3RyKHZhbGlkX2RheSkpLAogICAgKQogICAgIyBQcm90ZWN0IGN1cnJlbnQgbW9udGgg
dXNhZ2UgZnJvbSBhY2NpZGVudGFsIHJlc2V0IHdoZW4gY2hhbmdpbmcgYmlsbGluZyBkYXkuCiAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxV
RVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9
ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCBiaWxsaW5n
X2N5Y2xlX3N0YXJ0KHZhbGlkX2RheSkpLAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBh
dXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGJvb2w6
CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEg
V0hFUkUga2V5PT8iLCAoQVVUT19ESVNBQkxFX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQog
ICAgcmV0dXJuIHJvdyBpcyBub3QgTm9uZSBhbmQgcm93WyJ2YWx1ZSJdID09ICIxIgoKCmRlZiBz
ZXRfYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBlbmFi
bGVkOiBib29sKSAtPiBOb25lOgogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5U
TyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5
KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoQVVUT19ESVNB
QkxFX01FVEFfS0VZLCAiMSIgaWYgZW5hYmxlZCBlbHNlICIwIiksCiAgICApCiAgICBjb25uLmNv
bW1pdCgpCgoKZGVmIG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKHJhdzogb2JqZWN0KSAtPiBzdHI6
CiAgICAiIiJFeHRyYWN0IGFuZCBub3JtYWxpemUgYW4gZVRMRCsxIHJvb3QgZG9tYWluIGZyb20g
YSBVUkwsIHJ1bGUgbGluZSwgb3IgaG9zdC4iIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhdywg
c3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfn+WQjeW/hemhu+aYr+Wtl+espuS4
suOAgiIpCiAgICB0ZXh0ID0gcmF3LnN0cmlwKCkKICAgIGlmIG5vdCB0ZXh0OgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi5Z+f5ZCN5LiN6IO95Li656m644CCIikKICAgIGlmIHRleHQuc3Rh
cnRzd2l0aCgiLSAiKToKICAgICAgICB0ZXh0ID0gdGV4dFsyOl0uc3RyaXAoKQogICAgdXBwZXIg
PSB0ZXh0LnVwcGVyKCkKICAgIGlmIHVwcGVyLnN0YXJ0c3dpdGgoIkRPTUFJTi1TVUZGSVgsIikg
b3IgdXBwZXIuc3RhcnRzd2l0aCgiRE9NQUlOLCIpOgogICAgICAgIHBhcnRzID0gdGV4dC5zcGxp
dCgiLCIsIDIpCiAgICAgICAgdGV4dCA9IHBhcnRzWzFdLnN0cmlwKCkuc3RyaXAoIlwiJyIpIGlm
IGxlbihwYXJ0cykgPj0gMiBlbHNlICIiCiAgICBpZiBub3QgdGV4dDoKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTln5/lkI3miJbnvZHlnYDvvJp7cmF3fSIpCiAgICBpZiAi
Oi8vIiBpbiB0ZXh0OgogICAgICAgIHBhcnNlZCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdCh0ZXh0
KQogICAgZWxzZToKICAgICAgICBwYXJzZWQgPSB1cmxsaWIucGFyc2UudXJsc3BsaXQoImh0dHA6
Ly8iICsgdGV4dCkKICAgIGhvc3QgPSAocGFyc2VkLmhvc3RuYW1lIG9yICIiKS5zdHJpcCgpLmxv
d2VyKCkucnN0cmlwKCIuIikKICAgIGlmIG5vdCBob3N0IG9yIGxlbihob3N0KSA+IDI1MyBvciAi
LiIgbm90IGluIGhvc3Qgb3IgIjoiIGluIGhvc3Q6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KGYi5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A77yae3Jhd30iKQogICAgbGFiZWxzID0gaG9zdC5z
cGxpdCgiLiIpCiAgICBpZiBhbnkobm90IERPTUFJTl9MQUJFTF9SRS5mdWxsbWF0Y2gobGFiZWwp
IGZvciBsYWJlbCBpbiBsYWJlbHMpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaV
iOeahOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGlmIGxhYmVsc1stMV0uaXNkaWdpdCgp
OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuS7heaUr+aMgeWfn+WQje+8jOS4jeaUr+aM
gSBJUCDlnLDlnYDvvJp7cmF3fSIpCiAgICBpZiBob3N0IGluIE1VTFRJX1BBUlRfUFVCTElDX1NV
RkZJWEVTOgogICAgICAgIHJldHVybiBob3N0CiAgICBpZiBsZW4obGFiZWxzKSA+PSAzIGFuZCAi
LiIuam9pbihsYWJlbHNbLTI6XSkgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAg
ICAgcmV0dXJuICIuIi5qb2luKGxhYmVsc1stMzpdKQogICAgcmV0dXJuICIuIi5qb2luKGxhYmVs
c1stMjpdKQoKCmRlZiBwYXJzZV91c2VyX2RpcmVjdF9ydWxlX2dyb3VwcyhyYXc6IG9iamVjdCkg
LT4gbGlzdFtzdHJdOgogICAgaWYgaXNpbnN0YW5jZShyYXcsIGxpc3QpOgogICAgICAgIGl0ZW1z
ID0gcmF3CiAgICBlbGlmIGlzaW5zdGFuY2UocmF3LCBzdHIpOgogICAgICAgIHRyeToKICAgICAg
ICAgICAgcGFyc2VkID0ganNvbi5sb2FkcyhyYXcpCiAgICAgICAgZXhjZXB0IGpzb24uSlNPTkRl
Y29kZUVycm9yOgogICAgICAgICAgICByZXR1cm4gbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9JRFMp
CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocGFyc2VkLCBsaXN0KToKICAgICAgICAgICAgcmV0
dXJuIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAgICAgIGl0ZW1zID0gcGFyc2VkCiAg
ICBlbHNlOgogICAgICAgIHJldHVybiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUykKICAgIGFs
bG93ZWQgPSB7aXRlbSBmb3IgaXRlbSBpbiBpdGVtcyBpZiBpc2luc3RhbmNlKGl0ZW0sIHN0cikg
YW5kIGl0ZW0gaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTfQogICAgcmV0dXJuIFtnaWQgZm9yIGdp
ZCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGluIGFsbG93ZWRdCgoKZGVmIHZhbGlk
YXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChncm91cHM6IG9iamVjdCkgLT4gbGlzdFtzdHJd
OgogICAgaWYgbm90IGlzaW5zdGFuY2UoZ3JvdXBzLCBsaXN0KToKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoImdyb3VwcyDlv4XpobvmmK/liIbnu4QgSUQg5pWw57uE44CCIikKICAgIHNlZW46
IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBpdGVtIGluIGdyb3VwczoKICAgICAgICBpZiBub3Qg
aXNpbnN0YW5jZShpdGVtLCBzdHIpIG9yIGl0ZW0gbm90IGluIERJUkVDVF9SVUxFX0dST1VQX0lE
UzoKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE55u06L+e6KeE5YiZ
5YiG57uE77yae2l0ZW19IikKICAgICAgICBzZWVuLmFkZChpdGVtKQogICAgcmV0dXJuIFtnaWQg
Zm9yIGdpZCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGluIHNlZW5dCgoKZGVmIGxv
YWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGRpY3Rb
c3RyLCBvYmplY3RdOgogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgdmFs
dWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKERJUkVDVF9SVUxFU19NRVRBX0tFWSwpCiAgICAp
LmZldGNob25lKCkKICAgIHJhdzogZGljdFtzdHIsIG9iamVjdF0gPSB7fQogICAgaWYgcm93IGlz
IG5vdCBOb25lOgogICAgICAgIHRyeToKICAgICAgICAgICAgcGFyc2VkID0ganNvbi5sb2Fkcyhy
b3dbInZhbHVlIl0pCiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocGFyc2VkLCBkaWN0KToKICAg
ICAgICAgICAgICAgIHJhdyA9IHBhcnNlZAogICAgICAgIGV4Y2VwdCBqc29uLkpTT05EZWNvZGVF
cnJvcjoKICAgICAgICAgICAgcmF3ID0ge30KICAgIHJhd19lbmFibGVkID0gcmF3LmdldCgiZW5h
YmxlZF9ncm91cHMiLCBERUZBVUxUX0dMT0JBTF9ESVJFQ1RfUlVMRVNbImVuYWJsZWRfZ3JvdXBz
Il0pCiAgICBpZiBpc2luc3RhbmNlKHJhd19lbmFibGVkLCBsaXN0KToKICAgICAgICBlbmFibGVk
X3NldCA9IHtnIGZvciBnIGluIHJhd19lbmFibGVkIGlmIGlzaW5zdGFuY2UoZywgc3RyKSBhbmQg
ZyBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFN9CiAgICAgICAgZW5hYmxlZF9ncm91cHMgPSBbZ2lk
IGZvciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTIGlmIGdpZCBpbiBlbmFibGVkX3NldF0K
ICAgIGVsc2U6CiAgICAgICAgZW5hYmxlZF9ncm91cHMgPSBbImN1c3RvbSJdCiAgICByYXdfZGlz
YWJsZWQgPSByYXcuZ2V0KCJkaXNhYmxlZF9kb21haW5zIiwgW10pCiAgICBkaXNhYmxlZF9kb21h
aW5zOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgaXNpbnN0YW5jZShyYXdfZGlzYWJsZWQsIGxpc3Qp
OgogICAgICAgIHNlZW5fZGlzYWJsZWQ6IHNldFtzdHJdID0gc2V0KCkKICAgICAgICBmb3IgaXRl
bSBpbiByYXdfZGlzYWJsZWQ6CiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UoaXRlbSwgc3RyKToK
ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBkb20gPSBub3JtYWxpemVf
ZGlyZWN0X2RvbWFpbihpdGVtKQogICAgICAgICAgICAgICAgZXhjZXB0IE1hbmFnZXJFcnJvcjoK
ICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAgaWYgZG9tIG5vdCBp
biBzZWVuX2Rpc2FibGVkOgogICAgICAgICAgICAgICAgICAgIHNlZW5fZGlzYWJsZWQuYWRkKGRv
bSkKICAgICAgICAgICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zLmFwcGVuZChkb20pCiAgICAg
ICAgZGlzYWJsZWRfZG9tYWlucy5zb3J0KCkKICAgIHJhd19jdXN0b20gPSByYXcuZ2V0KCJjdXN0
b21fZW50cmllcyIsIFtdKQogICAgY3VzdG9tX2VudHJpZXM6IGxpc3RbZGljdFtzdHIsIG9iamVj
dF1dID0gW10KICAgIGlmIGlzaW5zdGFuY2UocmF3X2N1c3RvbSwgbGlzdCk6CiAgICAgICAgc2Vl
bl9wYWlyczogc2V0W3R1cGxlW3N0ciwgc3RyXV0gPSBzZXQoKQogICAgICAgIGZvciBlbnRyeSBp
biByYXdfY3VzdG9tOgogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShlbnRyeSwgZGljdCk6
CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBncm91cCA9IGVudHJ5LmdldCgi
Z3JvdXAiKQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShncm91cCwgc3RyKSBvciBncm91
cCBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAgICAgICAgICAgICAgY29udGludWUK
ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgZG9tYWluID0gbm9ybWFsaXplX2RpcmVj
dF9kb21haW4oZW50cnkuZ2V0KCJkb21haW4iKSkKICAgICAgICAgICAgZXhjZXB0IE1hbmFnZXJF
cnJvcjoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIHBhaXIgPSAoZ3JvdXAs
IGRvbWFpbikKICAgICAgICAgICAgaWYgcGFpciBpbiBzZWVuX3BhaXJzOgogICAgICAgICAgICAg
ICAgY29udGludWUKICAgICAgICAgICAgc2Vlbl9wYWlycy5hZGQocGFpcikKICAgICAgICAgICAg
bGFiZWwgPSBlbnRyeS5nZXQoImxhYmVsIiwgIiIpCiAgICAgICAgICAgIGxhYmVsX3N0ciA9IGxh
YmVsLnN0cmlwKClbOk1BWF9OT1RFX0xFTkdUSF0gaWYgaXNpbnN0YW5jZShsYWJlbCwgc3RyKSBl
bHNlICIiCiAgICAgICAgICAgIGVuYWJsZWRfdmFsID0gZW50cnkuZ2V0KCJlbmFibGVkIiwgVHJ1
ZSkKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgICAgICJn
cm91cCI6IGdyb3VwLAogICAgICAgICAgICAgICAgImRvbWFpbiI6IGRvbWFpbiwKICAgICAgICAg
ICAgICAgICJsYWJlbCI6IGxhYmVsX3N0ciwKICAgICAgICAgICAgICAgICJlbmFibGVkIjogYm9v
bChlbmFibGVkX3ZhbCksCiAgICAgICAgICAgIH0pCiAgICByZXR1cm4gewogICAgICAgICJlbmFi
bGVkX2dyb3VwcyI6IGVuYWJsZWRfZ3JvdXBzLAogICAgICAgICJkaXNhYmxlZF9kb21haW5zIjog
ZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBjdXN0b21fZW50cmll
cywKICAgIH0KCgpESVJFQ1RfQ0hFQ0tfTUFYX0RPTUFJTlMgPSAxNTAKCgpkZWYgX2lzX3B1Ymxp
Y19pcChpcF9zdHI6IHN0cikgLT4gYm9vbDoKICAgIHRyeToKICAgICAgICBpcF9vYmogPSBpcGFk
ZHJlc3MuaXBfYWRkcmVzcyhpcF9zdHIpCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICBy
ZXR1cm4gRmFsc2UKICAgIGlmIGlzaW5zdGFuY2UoaXBfb2JqLCBpcGFkZHJlc3MuSVB2NkFkZHJl
c3MpIGFuZCBpcF9vYmouaXB2NF9tYXBwZWQgaXMgbm90IE5vbmU6CiAgICAgICAgaXBfb2JqID0g
aXBfb2JqLmlwdjRfbWFwcGVkCiAgICByZXR1cm4gYm9vbCgKICAgICAgICBpcF9vYmouaXNfZ2xv
YmFsCiAgICAgICAgYW5kIG5vdCAoCiAgICAgICAgICAgIGlwX29iai5pc19wcml2YXRlCiAgICAg
ICAgICAgIG9yIGlwX29iai5pc19sb29wYmFjawogICAgICAgICAgICBvciBpcF9vYmouaXNfbGlu
a19sb2NhbAogICAgICAgICAgICBvciBpcF9vYmouaXNfbXVsdGljYXN0CiAgICAgICAgICAgIG9y
IGlwX29iai5pc19yZXNlcnZlZAogICAgICAgICAgICBvciBpcF9vYmouaXNfdW5zcGVjaWZpZWQK
ICAgICAgICApCiAgICApCgoKZGVmIF9wcm9iZV9ob3N0X3RjcF90bHMoaG9zdDogc3RyLCB0aW1l
b3V0OiBmbG9hdCA9IDIuNSkgLT4gdHVwbGVbYm9vbCwgaW50IHwgTm9uZSwgc3RyXToKICAgIHRy
eToKICAgICAgICBhZGRyX2luZm9zID0gc29ja2V0LmdldGFkZHJpbmZvKGhvc3QsIE5vbmUsIHBy
b3RvPXNvY2tldC5JUFBST1RPX1RDUCkKICAgIGV4Y2VwdCAoc29ja2V0LmdhaWVycm9yLCBPU0Vy
cm9yKToKICAgICAgICByZXR1cm4gRmFsc2UsIE5vbmUsICJETlMg6Kej5p6Q5aSx6LSlIgoKICAg
IHRhcmdldHM6IGxpc3RbdHVwbGVbaW50LCBzdHJdXSA9IFtdCiAgICBzZWVuX2lwczogc2V0W3N0
cl0gPSBzZXQoKQogICAgZm9yIGZhbWlseSwgX3NvY2t0eXBlLCBfcHJvdG8sIF9jYW5vbiwgc29j
a2FkZHIgaW4gYWRkcl9pbmZvczoKICAgICAgICBpcF9zdHIgPSBzb2NrYWRkclswXQogICAgICAg
IGlmIGlwX3N0ciBpbiBzZWVuX2lwczoKICAgICAgICAgICAgY29udGludWUKICAgICAgICBzZWVu
X2lwcy5hZGQoaXBfc3RyKQogICAgICAgIGlmIF9pc19wdWJsaWNfaXAoaXBfc3RyKToKICAgICAg
ICAgICAgdGFyZ2V0cy5hcHBlbmQoKGZhbWlseSwgaXBfc3RyKSkKCiAgICBpZiBub3QgdGFyZ2V0
czoKICAgICAgICByZXR1cm4gRmFsc2UsIE5vbmUsICLlt7Lmi6bmiKrpnZ7lhaznvZEgSVAiCgog
ICAgc3NsX2N0eCA9IHNzbC5jcmVhdGVfZGVmYXVsdF9jb250ZXh0KCkKICAgIGxhc3RfZXJyID0g
Iui/nuaOpei2heaXtuaIluiiq+aLkue7nSIKICAgIGZvciBwb3J0LCB1c2VfdGxzIGluICgoNDQz
LCBUcnVlKSwgKDgwLCBGYWxzZSkpOgogICAgICAgIGZvciBmYW1pbHksIGlwX3N0ciBpbiB0YXJn
ZXRzWzoyXToKICAgICAgICAgICAgc29jazogc29ja2V0LnNvY2tldCB8IE5vbmUgPSBOb25lCiAg
ICAgICAgICAgIHQwID0gdGltZS5tb25vdG9uaWMoKQogICAgICAgICAgICB0cnk6CiAgICAgICAg
ICAgICAgICBzb2NrID0gc29ja2V0LnNvY2tldChmYW1pbHksIHNvY2tldC5TT0NLX1NUUkVBTSkK
ICAgICAgICAgICAgICAgIHNvY2suc2V0dGltZW91dCh0aW1lb3V0KQogICAgICAgICAgICAgICAg
c29jay5jb25uZWN0KChpcF9zdHIsIHBvcnQpKQogICAgICAgICAgICAgICAgaWYgdXNlX3RsczoK
ICAgICAgICAgICAgICAgICAgICB3aXRoIHNzbF9jdHgud3JhcF9zb2NrZXQoc29jaywgc2VydmVy
X2hvc3RuYW1lPWhvc3QpIGFzIHRsc19zb2NrOgogICAgICAgICAgICAgICAgICAgICAgICB0bHNf
c29jay5nZXRwZWVyY2VydChiaW5hcnlfZm9ybT1UcnVlKQogICAgICAgICAgICAgICAgZWxhcHNl
ZF9tcyA9IG1heCgxLCBpbnQoKHRpbWUubW9ub3RvbmljKCkgLSB0MCkgKiAxMDAwKSkKICAgICAg
ICAgICAgICAgIHJldHVybiBUcnVlLCBlbGFwc2VkX21zLCAiIgogICAgICAgICAgICBleGNlcHQg
c3NsLlNTTEVycm9yOgogICAgICAgICAgICAgICAgIyBUTFMgcmVhY2hlZCB0aGUgcGVlciBzZXJ2
ZXIgZXZlbiBpZiBjZXJ0IGRpZmZlcnMgb24gYXBleCBkb21haW4KICAgICAgICAgICAgICAgIGVs
YXBzZWRfbXMgPSBtYXgoMSwgaW50KCh0aW1lLm1vbm90b25pYygpIC0gdDApICogMTAwMCkpCiAg
ICAgICAgICAgICAgICByZXR1cm4gVHJ1ZSwgZWxhcHNlZF9tcywgIiIKICAgICAgICAgICAgZXhj
ZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBsYXN0X2VyciA9ICLov57mjqXotoXml7bmiJbo
oqvmi5Lnu50iCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAgICBpZiBzb2NrIGlz
IG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAg
ICAgc29jay5jbG9zZSgpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAg
ICAgICAgICAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBGYWxzZSwgTm9uZSwgbGFzdF9lcnIK
CgpkZWYgY2hlY2tfZGlyZWN0X2RvbWFpbihkb21haW46IHN0ciwgdGltZW91dDogZmxvYXQgPSAy
LjUpIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgbm9ybWFsaXplZCA9IG5vcm1hbGl6ZV9kaXJl
Y3RfZG9tYWluKGRvbWFpbikKICAgIGlmIG5vcm1hbGl6ZWQgaW4gTVVMVElfUEFSVF9QVUJMSUNf
U1VGRklYRVM6CiAgICAgICAgcmV0dXJuIHsKICAgICAgICAgICAgImRvbWFpbiI6IG5vcm1hbGl6
ZWQsCiAgICAgICAgICAgICJvayI6IFRydWUsCiAgICAgICAgICAgICJsYXRlbmN5X21zIjogTm9u
ZSwKICAgICAgICAgICAgInN0YXR1cyI6ICJzdWZmaXgiLAogICAgICAgICAgICAibWVzc2FnZSI6
ICLlhazlhbHlkI7nvIDop4TliJkiLAogICAgICAgIH0KICAgIG9rLCBsYXRlbmN5X21zLCBlcnIg
PSBfcHJvYmVfaG9zdF90Y3BfdGxzKG5vcm1hbGl6ZWQsIHRpbWVvdXQ9dGltZW91dCkKICAgIGlm
IG9rOgogICAgICAgIHJldHVybiB7CiAgICAgICAgICAgICJkb21haW4iOiBub3JtYWxpemVkLAog
ICAgICAgICAgICAib2siOiBUcnVlLAogICAgICAgICAgICAibGF0ZW5jeV9tcyI6IGxhdGVuY3lf
bXMsCiAgICAgICAgICAgICJzdGF0dXMiOiAib2siLAogICAgICAgICAgICAibWVzc2FnZSI6ICIi
LAogICAgICAgIH0KICAgIGlmIG5vdCBub3JtYWxpemVkLnN0YXJ0c3dpdGgoInd3dy4iKToKICAg
ICAgICBvazIsIGxhdGVuY3kyLCBlcnIyID0gX3Byb2JlX2hvc3RfdGNwX3RscyhmInd3dy57bm9y
bWFsaXplZH0iLCB0aW1lb3V0PXRpbWVvdXQpCiAgICAgICAgaWYgb2syOgogICAgICAgICAgICBy
ZXR1cm4gewogICAgICAgICAgICAgICAgImRvbWFpbiI6IG5vcm1hbGl6ZWQsCiAgICAgICAgICAg
ICAgICAib2siOiBUcnVlLAogICAgICAgICAgICAgICAgImxhdGVuY3lfbXMiOiBsYXRlbmN5MiwK
ICAgICAgICAgICAgICAgICJzdGF0dXMiOiAib2siLAogICAgICAgICAgICAgICAgIm1lc3NhZ2Ui
OiAiIiwKICAgICAgICAgICAgfQogICAgICAgIGVyciA9IGVycjIgb3IgZXJyCiAgICByZXR1cm4g
ewogICAgICAgICJkb21haW4iOiBub3JtYWxpemVkLAogICAgICAgICJvayI6IEZhbHNlLAogICAg
ICAgICJsYXRlbmN5X21zIjogTm9uZSwKICAgICAgICAic3RhdHVzIjogImZhaWwiLAogICAgICAg
ICJtZXNzYWdlIjogZXJyIG9yICLml6Dms5Xov57mjqUiLAogICAgfQoKCmRlZiBjaGVja19kaXJl
Y3RfZG9tYWlucyhkb21haW5zOiBsaXN0W3N0cl0sIHRpbWVvdXQ6IGZsb2F0ID0gMi41KSAtPiBk
aWN0W3N0ciwgb2JqZWN0XToKICAgIHVuaXF1ZV9kb21haW5zOiBsaXN0W3N0cl0gPSBbXQogICAg
c2Vlbjogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIHJhdyBpbiBkb21haW5zOgogICAgICAgIGlm
IG5vdCBpc2luc3RhbmNlKHJhdywgc3RyKSBvciBub3QgcmF3LnN0cmlwKCk6CiAgICAgICAgICAg
IGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICBkID0gbm9ybWFsaXplX2RpcmVjdF9k
b21haW4ocmF3KQogICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3I6CiAgICAgICAgICAgIGNvbnRp
bnVlCiAgICAgICAgaWYgZCBub3QgaW4gc2VlbjoKICAgICAgICAgICAgc2Vlbi5hZGQoZCkKICAg
ICAgICAgICAgdW5pcXVlX2RvbWFpbnMuYXBwZW5kKGQpCiAgICBpZiBub3QgdW5pcXVlX2RvbWFp
bnM6CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4
gOS4quWQiOazleWfn+WQjeOAgiIpCiAgICBpZiBsZW4odW5pcXVlX2RvbWFpbnMpID4gRElSRUNU
X0NIRUNLX01BWF9ET01BSU5TOgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGYi
5Y2V5qyh5pyA5aSa5qOA5rWLIHtESVJFQ1RfQ0hFQ0tfTUFYX0RPTUFJTlN9IOS4quWfn+WQjeOA
giIpCgogICAgcmVzdWx0c19tYXA6IGRpY3Rbc3RyLCBkaWN0W3N0ciwgb2JqZWN0XV0gPSB7fQog
ICAgd29ya2VycyA9IG1pbigxMCwgbGVuKHVuaXF1ZV9kb21haW5zKSkKICAgIHdpdGggY29uY3Vy
cmVudC5mdXR1cmVzLlRocmVhZFBvb2xFeGVjdXRvcihtYXhfd29ya2Vycz13b3JrZXJzKSBhcyBw
b29sOgogICAgICAgIGZ1dHVyZXMgPSB7cG9vbC5zdWJtaXQoY2hlY2tfZGlyZWN0X2RvbWFpbiwg
ZCwgdGltZW91dCk6IGQgZm9yIGQgaW4gdW5pcXVlX2RvbWFpbnN9CiAgICAgICAgZm9yIGZ1dCBp
biBjb25jdXJyZW50LmZ1dHVyZXMuYXNfY29tcGxldGVkKGZ1dHVyZXMpOgogICAgICAgICAgICBk
ID0gZnV0dXJlc1tmdXRdCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHJlc3VsdHNf
bWFwW2RdID0gZnV0LnJlc3VsdCgpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
ICAgICAgICAgICByZXN1bHRzX21hcFtkXSA9IHsKICAgICAgICAgICAgICAgICAgICAiZG9tYWlu
IjogZCwKICAgICAgICAgICAgICAgICAgICAib2siOiBGYWxzZSwKICAgICAgICAgICAgICAgICAg
ICAibGF0ZW5jeV9tcyI6IE5vbmUsCiAgICAgICAgICAgICAgICAgICAgInN0YXR1cyI6ICJmYWls
IiwKICAgICAgICAgICAgICAgICAgICAibWVzc2FnZSI6ICLmo4DmtYvlvILluLgiLAogICAgICAg
ICAgICAgICAgfQoKICAgIG9yZGVyZWQgPSBbcmVzdWx0c19tYXBbZF0gZm9yIGQgaW4gdW5pcXVl
X2RvbWFpbnNdCiAgICBva19jb3VudCA9IHN1bSgxIGZvciBpdGVtIGluIG9yZGVyZWQgaWYgaXRl
bVsib2siXSkKICAgIGZhaWxfY291bnQgPSBsZW4ob3JkZXJlZCkgLSBva19jb3VudAogICAgbGF0
ZW5jaWVzID0gW2ludChpdGVtWyJsYXRlbmN5X21zIl0pIGZvciBpdGVtIGluIG9yZGVyZWQgaWYg
aXNpbnN0YW5jZShpdGVtLmdldCgibGF0ZW5jeV9tcyIpLCBpbnQpXQogICAgYXZnX2xhdGVuY3kg
PSBpbnQocm91bmQoc3VtKGxhdGVuY2llcykgLyBsZW4obGF0ZW5jaWVzKSkpIGlmIGxhdGVuY2ll
cyBlbHNlIE5vbmUKICAgIHJldHVybiB7CiAgICAgICAgInJlc3VsdHMiOiBvcmRlcmVkLAogICAg
ICAgICJzdW1tYXJ5IjogewogICAgICAgICAgICAidG90YWwiOiBsZW4ob3JkZXJlZCksCiAgICAg
ICAgICAgICJvayI6IG9rX2NvdW50LAogICAgICAgICAgICAiZmFpbCI6IGZhaWxfY291bnQsCiAg
ICAgICAgICAgICJhdmdfbGF0ZW5jeV9tcyI6IGF2Z19sYXRlbmN5LAogICAgICAgIH0sCiAgICB9
CgoKZGVmIGRpcmVjdF9ydWxlc19hcGlfcGF5bG9hZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24p
IC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgY2ZnID0gbG9hZF9kaXJlY3RfcnVsZXNfY29uZmln
KGNvbm4pCiAgICByZXR1cm4gewogICAgICAgICJwcmVzZXRzIjogY29weS5kZWVwY29weShESVJF
Q1RfUlVMRV9QUkVTRVRTKSwKICAgICAgICAiZW5hYmxlZF9ncm91cHMiOiBjZmdbImVuYWJsZWRf
Z3JvdXBzIl0sCiAgICAgICAgImRpc2FibGVkX2RvbWFpbnMiOiBjZmdbImRpc2FibGVkX2RvbWFp
bnMiXSwKICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBjZmdbImN1c3RvbV9lbnRyaWVzIl0sCiAg
ICAgICAgImFsbF9ncm91cHMiOiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUyksCiAgICB9CgoK
ZGVmIHNhdmVfZGlyZWN0X3J1bGVzX2NvbmZpZygKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgZGF0YTogZGljdFtzdHIsIG9iamVjdF0KKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGVu
YWJsZWRfZ3JvdXBzID0gdmFsaWRhdGVfZGlyZWN0X3J1bGVfZ3JvdXBzX2lucHV0KGRhdGEuZ2V0
KCJlbmFibGVkX2dyb3VwcyIsIFtdKSkKICAgIHJhd19kaXNhYmxlZCA9IGRhdGEuZ2V0KCJkaXNh
YmxlZF9kb21haW5zIiwgW10pCiAgICBpZiBub3QgaXNpbnN0YW5jZShyYXdfZGlzYWJsZWQsIGxp
c3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiZGlzYWJsZWRfZG9tYWlucyDlv4Xpobvm
mK/ln5/lkI3mlbDnu4TjgIIiKQogICAgZGlzYWJsZWRfc2V0OiBzZXRbc3RyXSA9IHNldCgpCiAg
ICBmb3IgaXRlbSBpbiByYXdfZGlzYWJsZWQ6CiAgICAgICAgZGlzYWJsZWRfc2V0LmFkZChub3Jt
YWxpemVfZGlyZWN0X2RvbWFpbihpdGVtKSkKICAgIGRpc2FibGVkX2RvbWFpbnMgPSBzb3J0ZWQo
ZGlzYWJsZWRfc2V0KQoKICAgIHJhd19jdXN0b20gPSBkYXRhLmdldCgiY3VzdG9tX2VudHJpZXMi
LCBbXSkKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhd19jdXN0b20sIGxpc3QpOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigiY3VzdG9tX2VudHJpZXMg5b+F6aG75piv5p2h55uu5pWw57uE44CC
IikKICAgIGN1c3RvbV9lbnRyaWVzOiBsaXN0W2RpY3Rbc3RyLCBvYmplY3RdXSA9IFtdCiAgICBz
ZWVuX3BhaXJzOiBzZXRbdHVwbGVbc3RyLCBzdHJdXSA9IHNldCgpCiAgICBmb3IgZW50cnkgaW4g
cmF3X2N1c3RvbToKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShlbnRyeSwgZGljdCk6CiAgICAg
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiY3VzdG9tX2VudHJpZXMg5Lit55qE5q+P5LiA6aG5
5b+F6aG75piv5a+56LGh44CCIikKICAgICAgICBncm91cCA9IGVudHJ5LmdldCgiZ3JvdXAiKQog
ICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGdyb3VwLCBzdHIpIG9yIGdyb3VwIG5vdCBpbiBESVJF
Q1RfUlVMRV9HUk9VUF9JRFM6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaV
iOeahOebtOi/nuinhOWImeWIhue7hO+8mntncm91cH0iKQogICAgICAgIGRvbWFpbiA9IG5vcm1h
bGl6ZV9kaXJlY3RfZG9tYWluKGVudHJ5LmdldCgiZG9tYWluIikpCiAgICAgICAgbGFiZWwgPSBw
YXJzZV9ub3RlKGVudHJ5LmdldCgibGFiZWwiLCAiIikpCiAgICAgICAgZW5hYmxlZF92YWwgPSBl
bnRyeS5nZXQoImVuYWJsZWQiLCBUcnVlKQogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVuYWJs
ZWRfdmFsLCBib29sKToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJjdXN0b21fZW50
cmllc1tdLmVuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAgICBwYWlyID0gKGdy
b3VwLCBkb21haW4pCiAgICAgICAgaWYgcGFpciBpbiBzZWVuX3BhaXJzOgogICAgICAgICAgICBj
b250aW51ZQogICAgICAgIHNlZW5fcGFpcnMuYWRkKHBhaXIpCiAgICAgICAgY3VzdG9tX2VudHJp
ZXMuYXBwZW5kKHsKICAgICAgICAgICAgImdyb3VwIjogZ3JvdXAsCiAgICAgICAgICAgICJkb21h
aW4iOiBkb21haW4sCiAgICAgICAgICAgICJsYWJlbCI6IGxhYmVsLAogICAgICAgICAgICAiZW5h
YmxlZCI6IGVuYWJsZWRfdmFsLAogICAgICAgIH0pCiAgICBub3JtYWxpemVkID0gewogICAgICAg
ICJlbmFibGVkX2dyb3VwcyI6IGVuYWJsZWRfZ3JvdXBzLAogICAgICAgICJkaXNhYmxlZF9kb21h
aW5zIjogZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBjdXN0b21f
ZW50cmllcywKICAgIH0KICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0
YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8g
VVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKAogICAgICAgICAgICBE
SVJFQ1RfUlVMRVNfTUVUQV9LRVksCiAgICAgICAgICAgIGpzb24uZHVtcHMobm9ybWFsaXplZCwg
ZW5zdXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLAogICAgICAgICksCiAg
ICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gZGlyZWN0X3J1bGVzX2FwaV9wYXlsb2Fk
KGNvbm4pCgoKZGVmIHVzZXJfZWZmZWN0aXZlX2RpcmVjdF9kb21haW5zKAogICAgY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uLAogICAgcm93OiBzcWxpdGUzLlJvdywKICAgIGNmZzogZGljdFtzdHIs
IG9iamVjdF0gfCBOb25lID0gTm9uZSwKKSAtPiBsaXN0W3N0cl06CiAgICBjb25maWcgPSBsb2Fk
X2RpcmVjdF9ydWxlc19jb25maWcoY29ubikgaWYgY2ZnIGlzIE5vbmUgZWxzZSBjZmcKICAgIGds
b2JhbF9lbmFibGVkID0gc2V0KGNvbmZpZ1siZW5hYmxlZF9ncm91cHMiXSkKICAgIHVzZXJfZ3Jv
dXBzX3JhdyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAgICAgaWYg
ImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVGQVVMVF9V
U0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAgICB1c2VyX2VuYWJsZWQgPSBzZXQo
cGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHModXNlcl9ncm91cHNfcmF3KSkKICAgIGFjdGl2
ZV9ncm91cHMgPSBnbG9iYWxfZW5hYmxlZCAmIHVzZXJfZW5hYmxlZAogICAgZGlzYWJsZWRfZG9t
YWlucyA9IHNldChjb25maWdbImRpc2FibGVkX2RvbWFpbnMiXSkKICAgIGRvbWFpbnM6IHNldFtz
dHJdID0gc2V0KCkKICAgIGZvciBnaWQgaW4gYWN0aXZlX2dyb3VwczoKICAgICAgICBwcmVzZXQg
PSBESVJFQ1RfUlVMRV9QUkVTRVRTLmdldChnaWQpCiAgICAgICAgaWYgbm90IHByZXNldDoKICAg
ICAgICAgICAgY29udGludWUKICAgICAgICBmb3IgaXRlbSBpbiBwcmVzZXRbImRvbWFpbnMiXToK
ICAgICAgICAgICAgZG9tID0gaXRlbVsiZG9tYWluIl0KICAgICAgICAgICAgaWYgZG9tIG5vdCBp
biBkaXNhYmxlZF9kb21haW5zOgogICAgICAgICAgICAgICAgZG9tYWlucy5hZGQoZG9tKQogICAg
Zm9yIGVudHJ5IGluIGNvbmZpZ1siY3VzdG9tX2VudHJpZXMiXToKICAgICAgICBpZiBlbnRyeVsi
ZW5hYmxlZCJdIGFuZCBlbnRyeVsiZ3JvdXAiXSBpbiBhY3RpdmVfZ3JvdXBzOgogICAgICAgICAg
ICBkb21haW5zLmFkZChlbnRyeVsiZG9tYWluIl0pCiAgICByZXR1cm4gc29ydGVkKGRvbWFpbnMp
CgoKZGVmIHJlbmRlcl91c2VyX2RpcmVjdF9ydWxlc195YW1sKGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbiwgcm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgZG9tYWlucyA9IHVzZXJfZWZmZWN0
aXZlX2RpcmVjdF9kb21haW5zKGNvbm4sIHJvdykKICAgIGlmIG5vdCBkb21haW5zOgogICAgICAg
IHJldHVybiAicGF5bG9hZDogW11cbiIKICAgIHJldHVybiAicGF5bG9hZDpcbiIgKyAiXG4iLmpv
aW4oZiIgIC0gRE9NQUlOLVNVRkZJWCx7ZH0iIGZvciBkIGluIGRvbWFpbnMpICsgIlxuIgoKCmRl
ZiBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoK
ICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9
PyIsIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksKSkuZmV0Y2hvbmUoKQogICAgdHJ5OgogICAgICAg
IHZhbHVlID0gaW50KHJvd1sidmFsdWUiXSkgaWYgcm93IGlzIG5vdCBOb25lIGVsc2UgREVGQVVM
VF9TRVJWRVJfTU9OVEhMWV9RVU9UQQogICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3Ip
OgogICAgICAgIHZhbHVlID0gREVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQQogICAgaWYgdmFs
dWUgPD0gMCBvciB2YWx1ZSA+IDIgKiogNjMgLSAxOgogICAgICAgIHZhbHVlID0gREVGQVVMVF9T
RVJWRVJfTU9OVEhMWV9RVU9UQQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5U
TyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5
KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoU0VSVkVSX1FV
T1RBX01FVEFfS0VZLCBzdHIodmFsdWUpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHJl
dHVybiB2YWx1ZQoKCmRlZiBzZXRfc2VydmVyX21vbnRobHlfcXVvdGEoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBxdW90YV9ieXRlczogaW50KSAtPiBOb25lOgogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAg
ICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwK
ICAgICAgICAoU0VSVkVSX1FVT1RBX01FVEFfS0VZLCBzdHIocXVvdGFfYnl0ZXMpKSwKICAgICkK
ICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgc3Vic2NyaXB0aW9uX3VzYWdlKHJvdzogc3FsaXRlMy5S
b3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwgc2VydmVyX3F1b3RhOiBpbnQpIC0+IGRp
Y3Rbc3RyLCBvYmplY3RdOgogICAgc2hhcmVkID0gYm9vbChyb3dbImlzX2FkbWluIl0pIG9yIHJv
d1sicXVvdGFfYnl0ZXMiXSA9PSAwCiAgICBpZiBzaGFyZWQ6CiAgICAgICAgdXBsb2FkID0gc3Vt
KGl0ZW1bInVwbG9hZF9ieXRlcyJdIGZvciBpdGVtIGluIGV2ZXJ5b25lKQogICAgICAgIGRvd25s
b2FkID0gc3VtKGl0ZW1bImRvd25sb2FkX2J5dGVzIl0gZm9yIGl0ZW0gaW4gZXZlcnlvbmUpCiAg
ICAgICAgdG90YWwgPSBzZXJ2ZXJfcXVvdGEKICAgIGVsc2U6CiAgICAgICAgdXBsb2FkID0gcm93
WyJ1cGxvYWRfYnl0ZXMiXQogICAgICAgIGRvd25sb2FkID0gcm93WyJkb3dubG9hZF9ieXRlcyJd
CiAgICAgICAgdG90YWwgPSByb3dbInF1b3RhX2J5dGVzIl0KICAgIHVzZWQgPSB1cGxvYWQgKyBk
b3dubG9hZAogICAgcmV0dXJuIHsKICAgICAgICAidXBsb2FkX2J5dGVzIjogdXBsb2FkLAogICAg
ICAgICJkb3dubG9hZF9ieXRlcyI6IGRvd25sb2FkLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNl
ZCwKICAgICAgICAidG90YWxfYnl0ZXMiOiB0b3RhbCwKICAgICAgICAicmVtYWluaW5nX2J5dGVz
IjogbWF4KHRvdGFsIC0gdXNlZCwgMCksCiAgICAgICAgInVzZXNfc2VydmVyX3F1b3RhIjogc2hh
cmVkLAogICAgfQoKCmRlZiBzdWJzY3JpcHRpb25fdXNlcmluZm9faGVhZGVyKHJvdzogc3FsaXRl
My5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwgc2VydmVyX3F1b3RhOiBpbnQpIC0+
IHN0cjoKICAgIHVzYWdlID0gc3Vic2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIHNlcnZl
cl9xdW90YSkKICAgIGhlYWRlciA9ICgKICAgICAgICBmInVwbG9hZD17dXNhZ2VbJ3VwbG9hZF9i
eXRlcyddfTsgZG93bmxvYWQ9e3VzYWdlWydkb3dubG9hZF9ieXRlcyddfTsgIgogICAgICAgIGYi
dG90YWw9e3VzYWdlWyd0b3RhbF9ieXRlcyddfSIKICAgICkKICAgIGV4cGlyZV90cyA9IGV4cGly
ZXNfYXRfdW5peF90cyhyb3dbImV4cGlyZXNfYXQiXSkgaWYgbm90IHJvd1siaXNfYWRtaW4iXSBl
bHNlIE5vbmUKICAgIGlmIGV4cGlyZV90cyBpcyBub3QgTm9uZToKICAgICAgICBoZWFkZXIgKz0g
ZiI7IGV4cGlyZT17ZXhwaXJlX3RzfSIKICAgIHJldHVybiBoZWFkZXIKCgpkZWYgc3Vic2NyaXB0
aW9uX2NvbnRlbnRfZGlzcG9zaXRpb24ocm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgIiIi
UmV0dXJuIFJGQyA1OTg3IENvbnRlbnQtRGlzcG9zaXRpb24gZmlsZW5hbWUgc28gQ2xhc2ggY2xp
ZW50cyBzaG93IGNsZWFuIG1vZGUtc3BlY2lmaWMgbmFtZXMuIiIiCiAgICBzdWJfbW9kZSA9IHJv
d1sic3ViX21vZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5rZXlzKCkgZWxzZSAiY2FtcHVzIgog
ICAgaWYgc3ViX21vZGUgPT0gIm5vcm1hbCI6CiAgICAgICAgYXNjaWlfbmFtZSA9ICJub3JtYWwt
cHJveHkiCiAgICAgICAgdXRmOF9uYW1lID0gIuW4uOinhOS7o+eQhiIKICAgIGVsc2U6CiAgICAg
ICAgYXNjaWlfbmFtZSA9ICJjYW1wdXMtZnJlZSIKICAgICAgICB1dGY4X25hbWUgPSAi5qCh5Zut
5YWN5rWBIgogICAgZW5jb2RlZCA9IHVybGxpYi5wYXJzZS5xdW90ZSh1dGY4X25hbWUsIHNhZmU9
IiIpCiAgICByZXR1cm4gZidhdHRhY2htZW50OyBmaWxlbmFtZT0ie2FzY2lpX25hbWV9IjsgZmls
ZW5hbWUqPVVURi04XCdcJ3tlbmNvZGVkfScKCgpkZWYgdXNhZ2Vfc3RhdHVzKHJvdzogc3FsaXRl
My5Sb3csICosIGNvbXBhY3Q6IGJvb2wgPSBGYWxzZSkgLT4gc3RyOgogICAgdXNlZCA9IHJvd1si
dXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIGlmIG5vdCByb3dbImVu
YWJsZWQiXToKICAgICAgICByZXR1cm4gZiJ7cm93Wyd1c2VybmFtZSddfSDlt7LlgZznlKgg5bey
55Soe2ZtdF9nYih1c2VkKX0iCiAgICBxdW90YSA9IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgaWYg
cXVvdGEgPT0gMDoKICAgICAgICByZXR1cm4gZiJ7cm93Wyd1c2VybmFtZSddfSDlt7LnlKh7Zm10
X2diKHVzZWQpfSDlj6/nlKjkuI3pmZDph48iCiAgICByZW1haW5pbmcgPSBtYXgocXVvdGEgLSB1
c2VkLCAwKQogICAgcHJlZml4ID0gIuKaoO+4j+i2heminSAiIGlmIHVzZWQgPj0gcXVvdGEgZWxz
ZSAiIgogICAgaWYgY29tcGFjdDoKICAgICAgICByZXR1cm4gZiJ7cHJlZml4fXtyb3dbJ3VzZXJu
YW1lJ119IOW3sueUqHtmbXRfZ2IodXNlZCl9IOWPr+eUqHtmbXRfZ2IocmVtYWluaW5nKX0g6ZmQ
6aKde2ZtdF9nYihxdW90YSl9IgogICAgcmV0dXJuIGYie3ByZWZpeH17cm93Wyd1c2VybmFtZSdd
fSDlt7LnlKh7Zm10X2diKHVzZWQpfSDliankvZl7Zm10X2diKHJlbWFpbmluZyl9IOmZkOminXtm
bXRfZ2IocXVvdGEpfSIKCgpkZWYgYWN0aXZlX3VzZXJzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
bikgLT4gbGlzdFtzcWxpdGUzLlJvd106CiAgICByZXR1cm4gY29ubi5leGVjdXRlKCJTRUxFQ1Qg
KiBGUk9NIHVzZXJzIFdIRVJFIGVuYWJsZWQ9MSBPUkRFUiBCWSBpZCIpLmZldGNoYWxsKCkKCgpk
ZWYgYWxsX3VzZXJzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gbGlzdFtzcWxpdGUzLlJv
d106CiAgICByZXR1cm4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIE9SREVSIEJZ
IGlkIikuZmV0Y2hhbGwoKQoKCmRlZiBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpIC0+IHR1cGxlW1Bh
dGgsIGRpY3RdOgogICAgcHJlZmVycmVkID0gQ09ORl9ESVIgLyAiMTJfaHlzdGVyaWEyX2luYm91
bmRzLmpzb24iCiAgICBjYW5kaWRhdGVzID0gW3ByZWZlcnJlZF0gaWYgcHJlZmVycmVkLmV4aXN0
cygpIGVsc2UgW10KICAgIGNhbmRpZGF0ZXMuZXh0ZW5kKAogICAgICAgIHAgZm9yIHAgaW4gc29y
dGVkKENPTkZfRElSLmdsb2IoIipoeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIpKQogICAgICAgIGlm
IHAgIT0gcHJlZmVycmVkIGFuZCBub3QgcC5uYW1lLnN0YXJ0c3dpdGgoIjMwX3NidXNlcl8iKQog
ICAgKQogICAgZm9yIHBhdGggaW4gY2FuZGlkYXRlczoKICAgICAgICB0cnk6CiAgICAgICAgICAg
IGRhdGEgPSBqc29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpKQogICAg
ICAgICAgICBpbmJvdW5kID0gZGF0YS5nZXQoImluYm91bmRzIiwgW10pWzBdCiAgICAgICAgICAg
IGlmIGluYm91bmQuZ2V0KCJ0eXBlIikgPT0gImh5c3RlcmlhMiI6CiAgICAgICAgICAgICAgICBy
ZXR1cm4gcGF0aCwgaW5ib3VuZAogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwganNvbi5KU09ORGVj
b2RlRXJyb3IsIEluZGV4RXJyb3IsIFR5cGVFcnJvcik6CiAgICAgICAgICAgIGNvbnRpbnVlCiAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsOWfuuehgCBIeXN0ZXJpYTIg5YWl56uZ6YWN
572u77yM6K+35YWI55So5Li76ISa5pys5a6J6KOFIEh5c3RlcmlhMuOAgiIpCgoKZGVmIGZpbmRf
YmFzZV90dWljX2NvbmZpZygpIC0+IHR1cGxlW1BhdGgsIGRpY3RdIHwgTm9uZToKICAgIHByZWZl
cnJlZCA9IENPTkZfRElSIC8gIjEzX3R1aWNfaW5ib3VuZHMuanNvbiIKICAgIGNhbmRpZGF0ZXMg
PSBbcHJlZmVycmVkXSBpZiBwcmVmZXJyZWQuZXhpc3RzKCkgZWxzZSBbXQogICAgY2FuZGlkYXRl
cy5leHRlbmQoCiAgICAgICAgcCBmb3IgcCBpbiBzb3J0ZWQoQ09ORl9ESVIuZ2xvYigiKnR1aWNf
aW5ib3VuZHMuanNvbiIpKQogICAgICAgIGlmIHAgIT0gcHJlZmVycmVkIGFuZCBub3QgcC5uYW1l
LnN0YXJ0c3dpdGgoIjMxX3NidXNlcl8iKQogICAgKQogICAgZm9yIHBhdGggaW4gY2FuZGlkYXRl
czoKICAgICAgICB0cnk6CiAgICAgICAgICAgIGRhdGEgPSBqc29uLmxvYWRzKHBhdGgucmVhZF90
ZXh0KGVuY29kaW5nPSJ1dGYtOCIpKQogICAgICAgICAgICBpbmJvdW5kID0gZGF0YS5nZXQoImlu
Ym91bmRzIiwgW10pWzBdCiAgICAgICAgICAgIGlmIGluYm91bmQuZ2V0KCJ0eXBlIikgPT0gInR1
aWMiOgogICAgICAgICAgICAgICAgcmV0dXJuIHBhdGgsIGluYm91bmQKICAgICAgICBleGNlcHQg
KE9TRXJyb3IsIGpzb24uSlNPTkRlY29kZUVycm9yLCBJbmRleEVycm9yLCBUeXBlRXJyb3IpOgog
ICAgICAgICAgICBjb250aW51ZQogICAgcmV0dXJuIE5vbmUKCgpkZWYgYmFzZV9wcm94eV9saW5l
cygpIC0+IGxpc3Rbc3RyXToKICAgIHBhdGggPSBTVUJTQ1JJQkVfRElSIC8gInByb3hpZXMiCiAg
ICBpZiBub3QgcGF0aC5leGlzdHMoKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJ
vuWIsCBzdWJzY3JpYmUvcHJveGllc++8jOivt+WFiOWQr+eUqOiuoumYheW5tueUn+aIkOiKgueC
ueS/oeaBr+OAgiIpCiAgICByZXN1bHQgPSBbCiAgICAgICAgbGluZSBmb3IgbGluZSBpbiBwYXRo
LnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKS5zcGxpdGxpbmVzKCkKICAgICAgICBpZiAoInR5
cGU6IGh5c3RlcmlhMiIgaW4gbGluZSBvciAidHlwZTogdHVpYyIgaW4gbGluZSkKICAgICAgICBh
bmQgbGluZS5sc3RyaXAoKS5zdGFydHN3aXRoKCItIikKICAgIF0KICAgIGlmIG5vdCBhbnkoInR5
cGU6IGh5c3RlcmlhMiIgaW4gbGluZSBmb3IgbGluZSBpbiByZXN1bHQpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5Z+656GA6K6i6ZiF5Lit5rKh5pyJIEh5c3RlcmlhMiDoioLngrnjgIIi
KQogICAgaWYgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmUgYW5kIG5vdCBhbnko
InR5cGU6IHR1aWMiIGluIGxpbmUgZm9yIGxpbmUgaW4gcmVzdWx0KToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoIuW3suWuieijhSBUVUlD77yM5L2G5Z+656GA6K6i6ZiF5Lit5rKh5pyJIFRV
SUMg6IqC54K544CCIikKCiAgICAjIENsYXNoIOS8mum7mOiupOmAieS4rSBzZWxlY3Qg57uE6YeM
55qE56ys5LiA5Liq6IqC54K544CC5peg6K665a6J6KOF5pe2572R5Y2h5Zyw5Z2A55qECiAgICAj
IOWOn+Wni+mhuuW6j+WmguS9le+8jOmDveaKiuWPjOWNj+iurueahCBJUHY2IOiKgueCueaUvuWc
qCBJUHY0IOiKgueCueWJjemdou+8m+WQjOS4gAogICAgIyDlnLDlnYDml4/lhoXku43kv53mjIEg
SHlzdGVyaWEyL1RVSUMg5ZKM5ZCE5Zyw5Z2A5Y6f5pyJ55qE56iz5a6a6aG65bqP44CCCiAgICBk
ZWYgaXNfaXB2Nl9wcm94eShsaW5lOiBzdHIpIC0+IGJvb2w6CiAgICAgICAgbWF0Y2ggPSByZS5z
ZWFyY2gociIoPzpefCxccyopc2VydmVyOlxzKihcIlteXCJdKlwifCdbXiddKid8W14sfVxzXSsp
IiwgbGluZSkKICAgICAgICBpZiBtYXRjaCBpcyBOb25lOgogICAgICAgICAgICByZXR1cm4gRmFs
c2UKICAgICAgICBzZXJ2ZXIgPSBtYXRjaC5ncm91cCgxKS5zdHJpcCgiXCInW10iKQogICAgICAg
IHJldHVybiAiOiIgaW4gc2VydmVyCgogICAgcmV0dXJuICgKICAgICAgICBbbGluZSBmb3IgbGlu
ZSBpbiByZXN1bHQgaWYgaXNfaXB2Nl9wcm94eShsaW5lKV0KICAgICAgICArIFtsaW5lIGZvciBs
aW5lIGluIHJlc3VsdCBpZiBub3QgaXNfaXB2Nl9wcm94eShsaW5lKV0KICAgICkKCgpkZWYgYmFz
ZV9oeTJfcHJveHlfbGluZXMoKSAtPiBsaXN0W3N0cl06CiAgICByZXR1cm4gW2xpbmUgZm9yIGxp
bmUgaW4gYmFzZV9wcm94eV9saW5lcygpIGlmICJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmVdCgoK
ZGVmIHN1YnNjcmlwdGlvbl9iYXNlX3VybF9zdGF0ZV9wYXRoKCkgLT4gUGF0aDoKICAgICIiIlJl
dHVybiB0aGUgcm9vdC1vbmx5IHN0YXRlIGZpbGUgd3JpdHRlbiBieSB0aGUgaW5zdGFsbGVyLgoK
ICAgIFN0cmljdCBtdWx0aS11c2VyIGluc3RhbGxhdGlvbnMgaW50ZW50aW9uYWxseSBoYXZlIG5v
IHB1YmxpYyBzdWJzY3JpcHRpb24KICAgIFVSTCwgc28gdGhlIG1hbmFnZXIgbXVzdCBub3QgdHJ5
IHRvIHJlY29uc3RydWN0IGl0cyBvd24gYWRkcmVzcyBmcm9tIGFuCiAgICBleHRlcm5hbGx5IHJl
YWNoYWJsZSBzdWJzY3JpcHRpb24gcGF0aC4KICAgICIiIgogICAgcmV0dXJuIFVTRVJTX0RJUiAv
ICJzdWJzY3JpcHRpb24tYmFzZS11cmwiCgoKZGVmIHN1YnNjcmlwdGlvbl9iYXNlX3VybCgpIC0+
IHN0cjoKICAgIHN0YXRlX3BhdGggPSBzdWJzY3JpcHRpb25fYmFzZV91cmxfc3RhdGVfcGF0aCgp
CiAgICBpZiBzdGF0ZV9wYXRoLmV4aXN0cygpOgogICAgICAgIHZhbHVlID0gc3RhdGVfcGF0aC5y
ZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IiwgZXJyb3JzPSJzdHJpY3QiKS5zdHJpcCgpLnJzdHJp
cCgiLyIpCiAgICAgICAgaWYgcmUuZnVsbG1hdGNoKHIiaHR0cHM/Oi8vKD86XFtbXl0vXHNdK1xd
fFtBLVphLXowLTkuLV0rKSg/OjpbMC05XXsxLDV9KT8iLCB2YWx1ZSk6CiAgICAgICAgICAgIHJl
dHVybiB2YWx1ZQogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuiuoumYheacjeWKoeWZqOWc
sOWdgOeKtuaAgeaWh+S7tuaXoOaViO+8mntzdGF0ZV9wYXRofSIpCgogICAgIyBDb21wYXRpYmls
aXR5IHdpdGggaW5zdGFsbGF0aW9ucyBjcmVhdGVkIGJlZm9yZSBzdHJpY3QgbXVsdGktdXNlciBt
b2RlLgogICAgc291cmNlcyA9IFtXT1JLX0RJUiAvICJsaXN0IiwgU1VCU0NSSUJFX0RJUiAvICJj
bGFzaC1jYW1wdXMtZnJlZSIsIFNVQlNDUklCRV9ESVIgLyAiY2xhc2giXQogICAgcGF0dGVybnMg
PSBbCiAgICAgICAgcmUuY29tcGlsZShyIihodHRwcz86Ly8oPzpcW1teXV0rXF18W14vXHNdKz8p
KD86OlxkKyk/KS9bXi9cc10rL2NsYXNoLWNhbXB1cy1mcmVlIiksCiAgICAgICAgcmUuY29tcGls
ZShyInVybDpccyooaHR0cHM/Oi8vKD86XFtbXl1dK1xdfFteL1xzXSs/KSg/OjpcZCspPykvW14v
XHNdKy9wcm94aWVzIiksCiAgICBdCiAgICBmb3IgcGF0aCBpbiBzb3VyY2VzOgogICAgICAgIGlm
IG5vdCBwYXRoLmV4aXN0cygpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHRleHQgPSBB
TlNJX1JFLnN1YigiIiwgcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IiwgZXJyb3JzPSJp
Z25vcmUiKSkKICAgICAgICBmb3IgcGF0dGVybiBpbiBwYXR0ZXJuczoKICAgICAgICAgICAgbWF0
Y2ggPSBwYXR0ZXJuLnNlYXJjaCh0ZXh0KQogICAgICAgICAgICBpZiBtYXRjaDoKICAgICAgICAg
ICAgICAgIHJldHVybiBtYXRjaC5ncm91cCgxKS5yc3RyaXAoIi8iKQogICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLml6Dms5Xku47njrDmnInorqLpmIXmlofku7bnoa7lrprorqLpmIXmnI3liqHlmajl
nLDlnYDjgILor7flhYjov5DooYzkuLvohJrmnKzmn6XnnIvoioLngrnkv6Hmga/jgIIiKQoKCmRl
ZiBhdG9taWNfd3JpdGUocGF0aDogUGF0aCwgY29udGVudDogc3RyLCBtb2RlOiBpbnQgPSAwbzYw
MCkgLT4gTm9uZToKICAgIHBhdGgucGFyZW50Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9
VHJ1ZSkKICAgIHRlbXAgPSBwYXRoLndpdGhfbmFtZShmIi57cGF0aC5uYW1lfS57b3MuZ2V0cGlk
KCl9LnRtcCIpCiAgICB0ZW1wLndyaXRlX3RleHQoY29udGVudCwgZW5jb2Rpbmc9InV0Zi04IikK
ICAgIG9zLmNobW9kKHRlbXAsIG1vZGUpCiAgICBvcy5yZXBsYWNlKHRlbXAsIHBhdGgpCgoKZGVm
IHlhbWxfcXVvdGUodmFsdWU6IHN0cikgLT4gc3RyOgogICAgcmV0dXJuIGpzb24uZHVtcHModmFs
dWUsIGVuc3VyZV9hc2NpaT1GYWxzZSkKCgpkZWYgdHVpY191dWlkKHJvdzogc3FsaXRlMy5Sb3cp
IC0+IHN0cjoKICAgICIiIkRlcml2ZSBhIHN0YWJsZSBub24tc2VjcmV0IFRVSUMgVVVJRCBmcm9t
IHRoZSByb3RhdGFibGUgdXNlciBwYXNzd29yZC4iIiIKICAgIHJldHVybiBzdHIodXVpZC51dWlk
NSh1dWlkLk5BTUVTUEFDRV9VUkwsIGYic2ItdXNlci10dWljOntyb3dbJ3Bhc3N3b3JkJ119Iikp
CgoKZGVmIGN1c3RvbWl6ZV9wcm94eV9saW5lKGxpbmU6IHN0ciwgcm93OiBzcWxpdGUzLlJvdywg
bmFtZTogc3RyKSAtPiBzdHI6CiAgICB1cGRhdGVkID0gcmUuc3ViKHInbmFtZTpccyoiW14iXSoi
JywgZiJuYW1lOiB7eWFtbF9xdW90ZShuYW1lKX0iLCBsaW5lLCBjb3VudD0xKQogICAgaWYgInR5
cGU6IHR1aWMiIGluIGxpbmU6CiAgICAgICAgaWYgbm90IHJvd1sidHVpY19wb3J0Il06CiAgICAg
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIueUqOaItyB7cm93Wyd1c2VybmFtZSddfSDlsJrm
nKrliIbphY0gVFVJQyDnq6/lj6PjgIIiKQogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJwb3J0
OlxzKlswLTldKyIsIGYicG9ydDoge3Jvd1sndHVpY19wb3J0J119IiwgdXBkYXRlZCwgY291bnQ9
MSkKICAgICAgICB1cGRhdGVkID0gcmUuc3ViKHIidXVpZDpccypbXix9XSsiLCBmInV1aWQ6IHt5
YW1sX3F1b3RlKHR1aWNfdXVpZChyb3cpKX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgZWxzZToK
ICAgICAgICB1cGRhdGVkID0gcmUuc3ViKHIicG9ydDpccypbMC05XSsiLCBmInBvcnQ6IHtyb3db
J3BvcnQnXX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgICAgIHVzZXJfdXAgPSBpbnQocm93WyJ1
cF9tYnBzIl0pIGlmICJ1cF9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMAogICAgICAgIHVzZXJf
ZG93biA9IGludChyb3dbImRvd25fbWJwcyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygp
IGVsc2UgMAogICAgICAgIGlmIHVzZXJfdXAgPiAwOgogICAgICAgICAgICB1cGRhdGVkLCB1cF9u
ID0gcmUuc3VibigKICAgICAgICAgICAgICAgIHIndXA6XHMqKD86IlteIl0qInxcJ1teXCddKlwn
fFteLH1dKyknLAogICAgICAgICAgICAgICAgZid1cDogInt1c2VyX3VwfSBNYnBzIicsCiAgICAg
ICAgICAgICAgICB1cGRhdGVkLAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAg
KQogICAgICAgICAgICBpZiB1cF9uID09IDAgYW5kIHVwZGF0ZWQucnN0cmlwKCkuZW5kc3dpdGgo
In0iKToKICAgICAgICAgICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJcfVxzKiQiLCBmJywgdXA6
ICJ7dXNlcl91cH0gTWJwcyJ9fScsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICAgICAgaWYgdXNlcl9k
b3duID4gMDoKICAgICAgICAgICAgdXBkYXRlZCwgZG93bl9uID0gcmUuc3VibigKICAgICAgICAg
ICAgICAgIHInZG93bjpccyooPzoiW14iXSoifFwnW15cJ10qXCd8W14sfV0rKScsCiAgICAgICAg
ICAgICAgICBmJ2Rvd246ICJ7dXNlcl9kb3dufSBNYnBzIicsCiAgICAgICAgICAgICAgICB1cGRh
dGVkLAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQogICAgICAgICAgICBp
ZiBkb3duX24gPT0gMCBhbmQgdXBkYXRlZC5yc3RyaXAoKS5lbmRzd2l0aCgifSIpOgogICAgICAg
ICAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyIlx9XHMqJCIsIGYnLCBkb3duOiAie3VzZXJfZG93
bn0gTWJwcyJ9fScsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIicGFz
c3dvcmQ6XHMqW14sfV0rIiwgZiJwYXNzd29yZDoge3lhbWxfcXVvdGUocm93WydwYXNzd29yZCdd
KX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgdXBkYXRlZCA9IHJlLnN1YihyIiw/XHMqcG9ydHM6
XHMqW14sXSssXHMqaG9wLWludGVydmFsOlxzKlteLF0rIiwgIiIsIHVwZGF0ZWQsIGNvdW50PTEp
CiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLFxzKnJlYWxtLW9wdHM6XHMqXHsuKlx9KD89XH0pIiwg
IiIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICByZXR1cm4gdXBkYXRlZAoKCmRlZiBfc3ludGhlc2l6
ZV9wcm94eV9saW5lX2Zvcl9pcCh0ZW1wbGF0ZV9saW5lOiBzdHIsIGlwX3N0cjogc3RyKSAtPiBz
dHI6CiAgICAiIiJDbG9uZSBhIGJhc2UgcHJveHkgbGluZSBmb3IgYW4gYXNzaWduZWQgTklDIElQ
IHRoYXQgaXNuJ3QgbGlzdGVkIGluIHN1YnNjcmliZS9wcm94aWVzLiIiIgogICAgdXBkYXRlZCA9
IHJlLnN1YigKICAgICAgICByIihzZXJ2ZXI6XHMqKSg/OlwiW15cIl0qXCJ8J1teJ10qJ3xbXix9
XHNdKykiLAogICAgICAgIGxhbWJkYSBtOiBmInttLmdyb3VwKDEpfXtpcF9zdHJ9IiwKICAgICAg
ICB0ZW1wbGF0ZV9saW5lLAogICAgICAgIGNvdW50PTEsCiAgICApCiAgICBuYW1lX21hdGNoID0g
cmUuc2VhcmNoKHInbmFtZTpccyoiKFteIl0qKSInLCB1cGRhdGVkKQogICAgaWYgbmFtZV9tYXRj
aDoKICAgICAgICBvbGRfbmFtZSA9IG5hbWVfbWF0Y2guZ3JvdXAoMSkKICAgICAgICBpZiByZS5z
ZWFyY2gociJcW1teXF1dK1xdIiwgb2xkX25hbWUpOgogICAgICAgICAgICBuZXdfbmFtZSA9IHJl
LnN1YihyIlxbW15cXV0rXF0iLCBmIlt7aXBfc3RyfV0iLCBvbGRfbmFtZSwgY291bnQ9MSkKICAg
ICAgICBlbHNlOgogICAgICAgICAgICBuZXdfbmFtZSA9IGYie29sZF9uYW1lfSBbe2lwX3N0cn1d
IgogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociduYW1lOlxzKiJbXiJdKiInLCBmIm5hbWU6IHt5
YW1sX3F1b3RlKG5ld19uYW1lKX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgcmV0dXJuIHVwZGF0
ZWQKCgpkZWYgdXNlcl9wcm94eV9saW5lcyhyb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlz
dFtzcWxpdGUzLlJvd10pIC0+IGxpc3Rbc3RyXToKICAgIGJhc2VfbGluZXMgPSBiYXNlX3Byb3h5
X2xpbmVzKCkKICAgIGFzc2lnbmVkX3JhdyA9IHJvd1siYXNzaWduZWRfaXBzIl0gaWYgImFzc2ln
bmVkX2lwcyIgaW4gcm93LmtleXMoKSBlbHNlICJbXSIKICAgIGFzc2lnbmVkX2xpc3QgPSBwYXJz
ZV91c2VyX2Fzc2lnbmVkX2lwcyhhc3NpZ25lZF9yYXcpCiAgICBpZiBhc3NpZ25lZF9saXN0Ogog
ICAgICAgIGFzc2lnbmVkX3NldCA9IHNldChhc3NpZ25lZF9saXN0KQogICAgICAgIGZpbHRlcmVk
ID0gW2xpbmUgZm9yIGxpbmUgaW4gYmFzZV9saW5lcyBpZiBleHRyYWN0X3Byb3h5X3NlcnZlcl9p
cChsaW5lKSBpbiBhc3NpZ25lZF9zZXRdCiAgICAgICAgY292ZXJlZF9pcHMgPSB7CiAgICAgICAg
ICAgIGlwIGZvciBsaW5lIGluIGZpbHRlcmVkIGZvciBpcCBpbiAoZXh0cmFjdF9wcm94eV9zZXJ2
ZXJfaXAobGluZSksKSBpZiBpcCBpcyBub3QgTm9uZQogICAgICAgIH0KICAgICAgICBtaXNzaW5n
X2lwcyA9IFtpcCBmb3IgaXAgaW4gYXNzaWduZWRfbGlzdCBpZiBpcCBub3QgaW4gY292ZXJlZF9p
cHNdCiAgICAgICAgaWYgbWlzc2luZ19pcHM6CiAgICAgICAgICAgIGh5Ml90cGwgPSBuZXh0KChs
aW5lIGZvciBsaW5lIGluIGJhc2VfbGluZXMgaWYgInR5cGU6IGh5c3RlcmlhMiIgaW4gbGluZSks
IE5vbmUpCiAgICAgICAgICAgIHR1aWNfdHBsID0gbmV4dCgobGluZSBmb3IgbGluZSBpbiBiYXNl
X2xpbmVzIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lKSwgTm9uZSkKICAgICAgICAgICAgZm9yIGlw
X3N0ciBpbiBtaXNzaW5nX2lwczoKICAgICAgICAgICAgICAgIGlmIGh5Ml90cGwgaXMgbm90IE5v
bmU6CiAgICAgICAgICAgICAgICAgICAgZmlsdGVyZWQuYXBwZW5kKF9zeW50aGVzaXplX3Byb3h5
X2xpbmVfZm9yX2lwKGh5Ml90cGwsIGlwX3N0cikpCiAgICAgICAgICAgICAgICBpZiB0dWljX3Rw
bCBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBmaWx0ZXJlZC5hcHBlbmQoX3N5bnRo
ZXNpemVfcHJveHlfbGluZV9mb3JfaXAodHVpY190cGwsIGlwX3N0cikpCiAgICAgICAgaWYgZmls
dGVyZWQ6CiAgICAgICAgICAgIHY2X2xpbmVzID0gWwogICAgICAgICAgICAgICAgbGluZSBmb3Ig
bGluZSBpbiBmaWx0ZXJlZAogICAgICAgICAgICAgICAgaWYgKGV4dHJhY3RfcHJveHlfc2VydmVy
X2lwKGxpbmUpIG9yICIiKS5maW5kKCI6IikgIT0gLTEKICAgICAgICAgICAgXQogICAgICAgICAg
ICB2NF9saW5lcyA9IFsKICAgICAgICAgICAgICAgIGxpbmUgZm9yIGxpbmUgaW4gZmlsdGVyZWQK
ICAgICAgICAgICAgICAgIGlmIChleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBvciAiIiku
ZmluZCgiOiIpID09IC0xCiAgICAgICAgICAgIF0KICAgICAgICAgICAgYmFzZV9saW5lcyA9IHY2
X2xpbmVzICsgdjRfbGluZXMKICAgIHJlc3VsdCA9IFtdCiAgICBmb3IgaW5kZXgsIGxpbmUgaW4g
ZW51bWVyYXRlKGJhc2VfbGluZXMsIDEpOgogICAgICAgIG1hdGNoID0gcmUuc2VhcmNoKHInbmFt
ZTpccyoiKFteIl0qKSInLCBsaW5lKQogICAgICAgIHByb3RvY29sID0gIlRVSUMiIGlmICJ0eXBl
OiB0dWljIiBpbiBsaW5lIGVsc2UgIkh5c3RlcmlhMiIKICAgICAgICBvcmlnaW5hbF9uYW1lID0g
bWF0Y2guZ3JvdXAoMSkgaWYgbWF0Y2ggZWxzZSBmIntwcm90b2NvbH0gI3tpbmRleH0iCiAgICAg
ICAgIyDnnJ/lrp7oioLngrnlj6rkv53nlZnmraPluLjlkI3np7DjgILmtYHph4/kv6Hmga/ljZXn
i6zmlL7lhaXkuIDkuKrkuI3lj4LkuI7mtYvpgJ/miJbliIbmtYHnmoTku6PnkIbnu4TjgIIKICAg
ICAgICByZXN1bHQuYXBwZW5kKGN1c3RvbWl6ZV9wcm94eV9saW5lKGxpbmUsIHJvdywgb3JpZ2lu
YWxfbmFtZSkpCiAgICByZXR1cm4gcmVzdWx0CgoKZGVmIHVzYWdlX3Byb3h5X25hbWUocm93OiBz
cWxpdGUzLlJvdywgc2VydmVyX3F1b3RhOiBpbnQsIHNlcnZlcl9yZW1haW5pbmc6IGludCkgLT4g
c3RyOgogICAgIiIiUmV0dXJuIG9uZSBkaXNwbGF5LW9ubHkgcHJveHkgbmFtZSBmb3Igb25lIHZp
c2libGUgdXNlcidzIHVzYWdlLiIiIgogICAgcm9sZSA9ICLnrqHnkIblkZgiIGlmIHJvd1siaXNf
YWRtaW4iXSBlbHNlICLnlKjmiLciCiAgICBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMDoKICAg
ICAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQog
ICAgICAgIHN0YXRlID0gIuW3suWBnOeUqCAiIGlmIG5vdCByb3dbImVuYWJsZWQiXSBlbHNlICIi
CiAgICAgICAgcmV0dXJuICgKICAgICAgICAgICAgZiLwn5OKIHtyb2xlfSB7cm93Wyd1c2VybmFt
ZSddfSB7c3RhdGV95bey55Soe2ZtdF90cmFmZmljKHVzZWQpfSAiCiAgICAgICAgICAgIGYi5YWx
5Lqr5Y+v55Soe2ZtdF90cmFmZmljKHNlcnZlcl9yZW1haW5pbmcpfSDmnIjkuIrpmZB7Zm10X3Ry
YWZmaWMoc2VydmVyX3F1b3RhKX0iCiAgICAgICAgKQogICAgcmV0dXJuIGYi8J+TiiB7cm9sZX0g
e3VzYWdlX3N0YXR1cyhyb3csIGNvbXBhY3Q9VHJ1ZSl9IgoKCmRlZiBzdWJzY3JpcHRpb25fc3Vt
bWFyeV9wcm94eV9uYW1lKAogICAgcm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3Fs
aXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6IGludAopIC0+IHN0cjoKICAgIHVzYWdlID0gc3Vic2Ny
aXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSkKICAgIGlmIHVzYWdlWyJ1
c2VzX3NlcnZlcl9xdW90YSJdOgogICAgICAgIHJldHVybiAoCiAgICAgICAgICAgIGYi8J+TiiDm
nIjmtYHph4/mgLvorqEg5bey55Soe2ZtdF90cmFmZmljKHVzYWdlWyd1c2VkX2J5dGVzJ10pfSAi
CiAgICAgICAgICAgIGYi5Y+v55Soe2ZtdF90cmFmZmljKHVzYWdlWydyZW1haW5pbmdfYnl0ZXMn
XSl9IOS4iumZkHtmbXRfdHJhZmZpYyh1c2FnZVsndG90YWxfYnl0ZXMnXSl9IgogICAgICAgICkK
ICAgIHJldHVybiB1c2FnZV9wcm94eV9uYW1lKHJvdywgc2VydmVyX3F1b3RhLCBtYXgoc2VydmVy
X3F1b3RhIC0gdXNhZ2VbInVzZWRfYnl0ZXMiXSwgMCkpCgoKZGVmIGFkZF91c2FnZV9wcm94eV9n
cm91cCgKICAgIGNvbmZpZzogc3RyLCByb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtz
cWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50CikgLT4gc3RyOgogICAgIiIiSW5zZXJ0IG9u
ZSBmaXhlZCB1c2FnZSBncm91cCBiYWNrZWQgb25seSBieSBsb2NhbCBkaXJlY3QgZGlzcGxheSBp
dGVtcy4iIiIKICAgIHVzYWdlID0gc3Vic2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIHNl
cnZlcl9xdW90YSkKICAgIGlmIHVzYWdlWyJ1c2VzX3NlcnZlcl9xdW90YSJdOgogICAgICAgIG5h
bWVzID0gW3N1YnNjcmlwdGlvbl9zdW1tYXJ5X3Byb3h5X25hbWUocm93LCBldmVyeW9uZSwgc2Vy
dmVyX3F1b3RhKV0KICAgICAgICBuYW1lcy5leHRlbmQoCiAgICAgICAgICAgIHVzYWdlX3Byb3h5
X25hbWUoaXRlbSwgc2VydmVyX3F1b3RhLCB1c2FnZVsicmVtYWluaW5nX2J5dGVzIl0pCiAgICAg
ICAgICAgIGZvciBpdGVtIGluIGV2ZXJ5b25lCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBu
YW1lcyA9IFtzdWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9uYW1lKHJvdywgZXZlcnlvbmUsIHNl
cnZlcl9xdW90YSldCiAgICBkaXNwbGF5X3Byb3hpZXMgPSAiIi5qb2luKAogICAgICAgIGYiICAt
IG5hbWU6IHt5YW1sX3F1b3RlKG5hbWUpfVxuIgogICAgICAgICIgICAgdHlwZTogZGlyZWN0XG4i
CiAgICAgICAgIiAgICB1ZHA6IHRydWVcbiIKICAgICAgICBmb3IgbmFtZSBpbiBuYW1lcwogICAg
KQogICAgZ3JvdXAgPSAoCiAgICAgICAgZiIgIC0gbmFtZToge3lhbWxfcXVvdGUoJ/Cfk4og5pW0
5L2T5rWB6YeP5qOA5rWLJyl9XG4iCiAgICAgICAgIiAgICB0eXBlOiBzZWxlY3RcbiIKICAgICAg
ICAiICAgIHByb3hpZXM6XG4iCiAgICAgICAgKyAiIi5qb2luKGYiICAgICAgLSB7eWFtbF9xdW90
ZShuYW1lKX1cbiIgZm9yIG5hbWUgaW4gbmFtZXMpCiAgICApCiAgICB1cGRhdGVkLCBwcm94aWVz
X2NvdW50ID0gcmUuc3VibigKICAgICAgICByIig/bSlecHJveGllczpbIFx0XSokIiwgZiJwcm94
aWVzOlxue2Rpc3BsYXlfcHJveGllc30iLCBjb25maWcsIGNvdW50PTEKICAgICkKICAgIGlmIHBy
b3hpZXNfY291bnQgIT0gMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuiuoumYheaooead
v+e8uuWwkSBwcm94aWVz77yM5peg5rOV5Yqg5YWl5rWB6YeP5L+h5oGv5bGV56S66aG544CCIikK
ICAgIHVwZGF0ZWQsIGdyb3Vwc19jb3VudCA9IHJlLnN1Ym4oCiAgICAgICAgciIoP20pXnByb3h5
LWdyb3VwczpbIFx0XSokIiwgZiJwcm94eS1ncm91cHM6XG57Z3JvdXB9IiwgdXBkYXRlZCwgY291
bnQ9MQogICAgKQogICAgaWYgZ3JvdXBzX2NvdW50ICE9IDE6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLorqLpmIXmqKHmnb/nvLrlsJEgcHJveHktZ3JvdXBz77yM5peg5rOV5Yqg5YWl5rWB
6YeP5L+h5oGv5Luj55CG57uE44CCIikKICAgIHJldHVybiB1cGRhdGVkCgoKZGVmIGFwcGx5X2Nh
bXB1c19tb2RlKGNvbmZpZzogc3RyKSAtPiBzdHI6CiAgICAiIiJJZGVtcG90ZW50bHkgaW5qZWN0
IFFRL1dlQ2hhdCBzcGxpdCBncm91cCBhbmQgdG9wIHByb2Nlc3MgcnVsZXMgZm9yIGNhbXB1cyBt
b2RlLiIiIgogICAgaWYgbm90IHJlLnNlYXJjaChyIig/bSleXHMqLVxzKm5hbWU6XHMqWydcIl0/
8J+SrCBRUS/lvq7kv6HliIbmtYFbJ1wiXT9ccyokIiwgY29uZmlnKToKICAgICAgICBxcV9ncm91
cCA9ICgKICAgICAgICAgICAgIiAgLSBuYW1lOiDwn5KsIFFRL+W+ruS/oeWIhua1gVxuIgogICAg
ICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICAgICAiICAgIHByb3hpZXM6IFsn
8J+GkyDlhY3mtYHoioLngrknLCBESVJFQ1RdXG4iCiAgICAgICAgKQogICAgICAgIGNvbmZpZywg
XyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV5wcm94eS1ncm91cHM6WyBcdF0qJCIsCiAg
ICAgICAgICAgIGYicHJveHktZ3JvdXBzOlxue3FxX2dyb3VwLnJzdHJpcCgpfSIsCiAgICAgICAg
ICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICBwcmVwZW5kX3J1
bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgIlBST0NFU1MtTkFNRSxRUS5leGUs8J+SrCBRUS/l
vq7kv6HliIbmtYEiIG5vdCBpbiBjb25maWc6CiAgICAgICAgcHJlcGVuZF9ydWxlcy5hcHBlbmQo
IiAgLSBQUk9DRVNTLU5BTUUsUVEuZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIikKICAgIGlmICJQ
Uk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1gSIgbm90IGluIGNvbmZp
ZzoKICAgICAgICBwcmVwZW5kX3J1bGVzLmFwcGVuZCgiICAtIFBST0NFU1MtTkFNRSxXZWl4aW4u
ZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIikKICAgIGlmIHByZXBlbmRfcnVsZXM6CiAgICAgICAg
YmxvY2sgPSAiXG4iLmpvaW4ocHJlcGVuZF9ydWxlcykKICAgICAgICBjb25maWcsIF8gPSByZS5z
dWJuKAogICAgICAgICAgICByIig/bSlecnVsZXM6WyBcdF0qJCIsCiAgICAgICAgICAgIGYicnVs
ZXM6XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAog
ICAgICAgICkKICAgIHJldHVybiBjb25maWcKCgpkZWYgYXBwbHlfbm9ybWFsX21vZGUoY29uZmln
OiBzdHIpIC0+IHN0cjoKICAgICIiIlJlbmRlciBkeW5hbWljIG5vcm1hbCBzcGxpdC1yb3V0aW5n
IGNvbmZpZyB3aXRoIHNpbXBsaWZpZWQgNC1ncm91cCBsYXlvdXQuIiIiCiAgICAjIFJlbW92ZSB1
bnVzZWQgSVB2Ni1vbmx5IHByb3h5IHByb3ZpZGVyIGluIG5vcm1hbCBtb2RlLgogICAgY29uZmln
ID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfeS7hUlQdjboioLngrk6WyBcdF0qXG4o
PzooPzpbIFx0XXs0LH0uKnxbIFx0XSopXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmln
LAogICAgKQogICAgbm9ybWFsX2dyb3VwcyA9ICgKICAgICAgICAicHJveHktZ3JvdXBzOlxuIgog
ICAgICAgICIgIC0gbmFtZTog8J+agCDoioLngrnpgInmi6lcbiIKICAgICAgICAiICAgIHR5cGU6
IHNlbGVjdFxuIgogICAgICAgICIgICAgcHJveGllczogWyfimbvvuI8g6Ieq5Yqo6YCJ5oupJywg
RElSRUNUXVxuIgogICAgICAgICIgICAgdXNlOiBbJ+aJgOacieiKgueCuSddXG4iCiAgICAgICAg
IlxuIgogICAgICAgICIgIC0gbmFtZTog4pm777iPIOiHquWKqOmAieaLqVxuIgogICAgICAgICIg
ICAgdHlwZTogdXJsLXRlc3RcbiIKICAgICAgICAiICAgIHVybDogaHR0cDovL3d3dy5nc3RhdGlj
LmNvbS9nZW5lcmF0ZV8yMDRcbiIKICAgICAgICAiICAgIGludGVydmFsOiAzMDBcbiIKICAgICAg
ICAiICAgIHRvbGVyYW5jZTogNTBcbiIKICAgICAgICAiICAgIGxhenk6IGZhbHNlXG4iCiAgICAg
ICAgIiAgICB1c2U6IFsn5omA5pyJ6IqC54K5J11cbiIKICAgICAgICAiXG4iCiAgICAgICAgIiAg
LSBuYW1lOiDwn5uRIOWFqOeQg+aLpuaIqlxuIgogICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4i
CiAgICAgICAgIiAgICBwcm94aWVzOiBbUkVKRUNULCBESVJFQ1RdXG4iCiAgICAgICAgIlxuIgog
ICAgKQogICAgY29uZmlnLCByZXBsYWNlZF9ncm91cHMgPSByZS5zdWJuKAogICAgICAgIHIiKD9t
cylecHJveHktZ3JvdXBzOlsgXHRdKlxuLio/KD89XltBLVphLXowLTlfLV0rOlsgXHRdKig/Olxu
fCQpKSIsCiAgICAgICAgbm9ybWFsX2dyb3VwcywKICAgICAgICBjb25maWcsCiAgICAgICAgY291
bnQ9MSwKICAgICkKICAgIGlmIHJlcGxhY2VkX2dyb3VwcyA9PSAwOgogICAgICAgIGNvbmZpZywg
XyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tcylecHJveHktZ3JvdXBzOlsgXHRdKig/Olxu
LiopPyQiLAogICAgICAgICAgICBub3JtYWxfZ3JvdXBzLAogICAgICAgICAgICBjb25maWcsCiAg
ICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgbm9ybWFsX3J1bGVzOiBsaXN0W3N0cl0g
PSBbXQogICAgaWYgcmUuc2VhcmNoKHIiKD9tKV5cc3syfWRpcmVjdC13aGl0ZWxpc3Q6XHMqJCIs
IGNvbmZpZyk6CiAgICAgICAgbm9ybWFsX3J1bGVzLmFwcGVuZCgiICAtIFJVTEUtU0VULGRpcmVj
dC13aGl0ZWxpc3QsRElSRUNUIikKICAgIGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1yZWplY3Q6
XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgbm9ybWFsX3J1bGVzLmFwcGVuZCgiICAtIFJVTEUtU0VU
LHJlamVjdCzwn5uRIOWFqOeQg+aLpuaIqiIpCiAgICBub3JtYWxfcnVsZXMuZXh0ZW5kKFsKICAg
ICAgICAiICAtIElQLUNJRFIsMTcyLjE2LjAuMC8xMixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAg
ICAgIiAgLSBJUC1DSURSLDEwMC42NC4wLjAvMTAsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAg
ICIgIC0gSVAtQ0lEUiwxOTIuMTY4LjAuMC8xNixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAg
IiAgLSBJUC1DSURSLDEwLjAuMC4wLzgsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0g
SVAtQ0lEUiwxMjcuMC4wLjAvOCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1D
SURSLDE2OS4yNTQuMC4wLzE2LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJ
RFIsMjI0LjAuMC4wLzQsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gR0VPU0lURSxj
bixESVJFQ1QiLAogICAgICAgICIgIC0gR0VPSVAsQ04sRElSRUNUIiwKICAgICAgICAiICAtIE1B
VENILPCfmoAg6IqC54K56YCJ5oupIiwKICAgIF0pCiAgICBydWxlc19ibG9jayA9ICJydWxlczpc
biIgKyAiXG4iLmpvaW4obm9ybWFsX3J1bGVzKSArICJcbiIKICAgIGNvbmZpZywgXyA9IHJlLnN1
Ym4ociIoP21zKV5ydWxlczpbIFx0XSooPzpcbi4qKT8kIiwgcnVsZXNfYmxvY2ssIGNvbmZpZywg
Y291bnQ9MSkKICAgIHJldHVybiBjb25maWcKCgpkZWYgaW5saW5lX2RpcmVjdF9ydWxlcyhjb25m
aWc6IHN0ciwgZG9tYWluczogbGlzdFtzdHJdKSAtPiBzdHI6CiAgICAiIiJTdHJpcCBhbnkgbGVn
YWN5IGN1c3RvbS1kaXJlY3QgcHJvdmlkZXIvcnVsZSBhbmQgaW5saW5lIERPTUFJTi1TVUZGSVgg
ZGlyZWN0IHJ1bGVzLiIiIgogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0
XXsyfWN1c3RvbS1kaXJlY3Q6WyBcdF0qXG4oPzpbIFx0XXs0LH0uKlxuKSoiLAogICAgICAgICIi
LAogICAgICAgIGNvbmZpZywKICAgICkKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/
bSleWyBcdF0qLVsgXHRdKlJVTEUtU0VULGN1c3RvbS1kaXJlY3QsRElSRUNUWyBcdF0qXG4/IiwK
ICAgICAgICAiIiwKICAgICAgICBjb25maWcsCiAgICApCiAgICB0b19pbnNlcnQgPSBbCiAgICAg
ICAgZiIgIC0gRE9NQUlOLVNVRkZJWCx7ZG9tfSxESVJFQ1QiCiAgICAgICAgZm9yIGRvbSBpbiBk
b21haW5zCiAgICAgICAgaWYgZiJET01BSU4tU1VGRklYLHtkb219LERJUkVDVCIgbm90IGluIGNv
bmZpZwogICAgXQogICAgaWYgbm90IHRvX2luc2VydDoKICAgICAgICByZXR1cm4gY29uZmlnCiAg
ICBibG9jayA9ICJcbiIuam9pbih0b19pbnNlcnQpCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxz
Ki1ccypSVUxFLVNFVCxkaXJlY3Qtd2hpdGVsaXN0LERJUkVDVFxzKiQiLCBjb25maWcpOgogICAg
ICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICAgICAgciIoP20pXihccyotXHMqUlVMRS1TRVQs
ZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1RbIFx0XSopJCIsCiAgICAgICAgICAgIGxhbWJkYSBtYXRj
aDogZiJ7bWF0Y2guZ3JvdXAoMSl9XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAg
ICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIGVsaWYgcmUuc2VhcmNoKHIiKD9tKV5ccyot
XHMqUFJPQ0VTUy1OQU1FLFdlaXhpblwuZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBXHMqJCIsIGNv
bmZpZyk6CiAgICAgICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgICAgICByIig/bSleKFxzKi1c
cypQUk9DRVNTLU5BTUUsV2VpeGluXC5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYFbIFx0XSopJCIs
CiAgICAgICAgICAgIGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9XG57YmxvY2t9IiwK
ICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIGVs
c2U6CiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIoP20pXnJ1bGVz
OlsgXHRdKiQiLAogICAgICAgICAgICBsYW1iZGEgX21hdGNoOiBmInJ1bGVzOlxue2Jsb2NrfSIs
CiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICBy
ZXR1cm4gY29uZmlnCgoKZGVmIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbikgLT4gTm9uZToKICAgIHRlbXBsYXRlX3BhdGggPSBTVUJTQ1JJQkVfRElSIC8gImNs
YXNoLWNhbXB1cy1mcmVlIgogICAgaWYgbm90IHRlbXBsYXRlX3BhdGguZXhpc3RzKCk6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLAgY2xhc2gtY2FtcHVzLWZyZWUg5qih5p2/
77yM6K+35YWI5ZCv55So6K6i6ZiF44CCIikKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAg
ICB0ZW1wbGF0ZSA9IHRlbXBsYXRlX3BhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpCiAg
ICBiYXNlX3VybCA9IHN1YnNjcmlwdGlvbl9iYXNlX3VybCgpCiAgICBldmVyeW9uZSA9IGFsbF91
c2Vycyhjb25uKQogICAgbW9udGhseV9xdW90YSA9IHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm4p
CiAgICBkaXJlY3RfcnVsZXNfY2ZnID0gbG9hZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4pCiAg
ICBVU0VSU19ESVIubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2ht
b2QoVVNFUlNfRElSLCAwbzcwMCkKICAgIHZhbGlkX3Rva2VucyA9IHtyb3dbInRva2VuIl0gZm9y
IHJvdyBpbiBldmVyeW9uZX0KCiAgICBmb3IgZW50cnkgaW4gVVNFUlNfRElSLml0ZXJkaXIoKToK
ICAgICAgICBpZiBlbnRyeS5pc19kaXIoKSBhbmQgVE9LRU5fUkUuZnVsbG1hdGNoKGVudHJ5Lm5h
bWUpIGFuZCBlbnRyeS5uYW1lIG5vdCBpbiB2YWxpZF90b2tlbnM6CiAgICAgICAgICAgIHNodXRp
bC5ybXRyZWUoZW50cnkpCgogICAgZm9yIHJvdyBpbiBldmVyeW9uZToKICAgICAgICB1c2VyX2Rp
ciA9IFVTRVJTX0RJUiAvIHJvd1sidG9rZW4iXQogICAgICAgIHVzZXJfZGlyLm1rZGlyKHBhcmVu
dHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICBvcy5jaG1vZCh1c2VyX2RpciwgMG83MDAp
CiAgICAgICAgcHJvdmlkZXJfdXJsID0gZiJ7YmFzZV91cmx9L3VzZXIve3Jvd1sndG9rZW4nXX0v
cHJveGllcyIKICAgICAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMq
dXJsOlxzKilcUysvcHJveGllc1xzKiQiLAogICAgICAgICAgICBsYW1iZGEgbWF0Y2g6IGYie21h
dGNoLmdyb3VwKDEpfXtwcm92aWRlcl91cmx9IiwKICAgICAgICAgICAgdGVtcGxhdGUsCiAgICAg
ICAgKQogICAgICAgIGNvbmZpZyA9IHJlLnN1YihyIig/bSleKFxzKmludGVydmFsOilccyozNjAw
XHMqJCIsIHIiXDEgMzAwIiwgY29uZmlnKQogICAgICAgIHN1Yl9tb2RlID0gcm93WyJzdWJfbW9k
ZSJdIGlmICJzdWJfbW9kZSIgaW4gcm93LmtleXMoKSBlbHNlICJjYW1wdXMiCiAgICAgICAgaWYg
c3ViX21vZGUgPT0gIm5vcm1hbCI6CiAgICAgICAgICAgIGNvbmZpZyA9IGFwcGx5X25vcm1hbF9t
b2RlKGNvbmZpZykKICAgICAgICBlbHNlOgogICAgICAgICAgICBjb25maWcgPSBhcHBseV9jYW1w
dXNfbW9kZShjb25maWcpCiAgICAgICAgZGlyZWN0X2RvbWFpbnMgPSB1c2VyX2VmZmVjdGl2ZV9k
aXJlY3RfZG9tYWlucyhjb25uLCByb3csIGRpcmVjdF9ydWxlc19jZmcpCiAgICAgICAgY29uZmln
ID0gaW5saW5lX2RpcmVjdF9ydWxlcyhjb25maWcsIGRpcmVjdF9kb21haW5zKQogICAgICAgIGNv
bmZpZyA9IGFkZF91c2FnZV9wcm94eV9ncm91cChjb25maWcsIHJvdywgZXZlcnlvbmUsIG1vbnRo
bHlfcXVvdGEpCiAgICAgICAgcHJveGllcyA9ICJwcm94aWVzOlxuIiArICJcbiIuam9pbih1c2Vy
X3Byb3h5X2xpbmVzKHJvdywgZXZlcnlvbmUpKSArICJcbiIKICAgICAgICBhdG9taWNfd3JpdGUo
dXNlcl9kaXIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBjb25maWcpCiAgICAgICAgYXRvbWljX3dy
aXRlKHVzZXJfZGlyIC8gInByb3hpZXMiLCBwcm94aWVzKQoKCmRlZiByZW5kZXJfaW5ib3VuZHMo
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgXywgYmFzZSA9IGZpbmRfYmFz
ZV9oeTJfY29uZmlnKCkKICAgIHR1aWNfYmFzZV9yZXN1bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25m
aWcoKQogICAgdHVpY19iYXNlID0gdHVpY19iYXNlX3Jlc3VsdFsxXSBpZiB0dWljX2Jhc2VfcmVz
dWx0IGlzIG5vdCBOb25lIGVsc2UgTm9uZQogICAgZXhwZWN0ZWQ6IHNldFtQYXRoXSA9IHNldCgp
CiAgICBjdXN0b21fb3V0Ym91bmRzOiBsaXN0W2RpY3Rbc3RyLCBvYmplY3RdXSA9IFtdCiAgICBj
dXN0b21fcm91dGVfcnVsZXM6IGxpc3RbZGljdFtzdHIsIG9iamVjdF1dID0gW10KICAgIGZvciBy
b3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGh5Ml90YWcgPSBmInNiLXVzZXIte3Jv
d1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgaW5ib3VuZCA9IGNvcHkuZGVlcGNv
cHkoYmFzZSkKICAgICAgICBpbmJvdW5kWyJ0YWciXSA9IGh5Ml90YWcKICAgICAgICAjIFRoZSBi
YXNlIGluYm91bmQgaXMga2VwdCBvbiBsb29wYmFjayBhcyBhbiBpbnRlcm5hbCB0ZW1wbGF0ZSBp
bgogICAgICAgICMgc3RyaWN0IG1vZGUuICBNYW5hZ2VkIHVzZXJzIG11c3QgZXhwbGljaXRseSBs
aXN0ZW4gb24gdGhlIHB1YmxpYwogICAgICAgICMgZHVhbC1zdGFjayBhZGRyZXNzOyBvbWl0dGlu
ZyBgbGlzdGVuYCBtYWtlcyBzaW5nLWJveCB1c2UgbG9vcGJhY2suCiAgICAgICAgaW5ib3VuZFsi
bGlzdGVuIl0gPSAiOjoiCiAgICAgICAgaW5ib3VuZFsibGlzdGVuX3BvcnQiXSA9IHJvd1sicG9y
dCJdCiAgICAgICAgaW5ib3VuZFsidXNlcnMiXSA9IFt7Im5hbWUiOiByb3dbInVzZXJuYW1lIl0s
ICJwYXNzd29yZCI6IHJvd1sicGFzc3dvcmQiXX1dCiAgICAgICAgaW5ib3VuZC5wb3AoInJlYWxt
IiwgTm9uZSkKICAgICAgICAjIEh5c3RlcmlhMiBzZXJ2ZXIgYmFuZHdpZHRoIGRpcmVjdGlvbjoK
ICAgICAgICAjIHNlcnZlciB1cF9tYnBzIGNhcHMgY2xpZW50IGRvd25sb2FkOyBzZXJ2ZXIgZG93
bl9tYnBzIGNhcHMgY2xpZW50IHVwbG9hZC4KICAgICAgICB1c2VyX2Rvd24gPSBpbnQocm93WyJk
b3duX21icHMiXSkgaWYgImRvd25fbWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDAKICAgICAgICB1
c2VyX3VwID0gaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBfbWJwcyIgaW4gcm93LmtleXMoKSBl
bHNlIDAKICAgICAgICBpZiB1c2VyX2Rvd24gPiAwIG9yIHVzZXJfdXAgPiAwOgogICAgICAgICAg
ICBpbmJvdW5kWyJpZ25vcmVfY2xpZW50X2JhbmR3aWR0aCJdID0gRmFsc2UKICAgICAgICAgICAg
aWYgdXNlcl9kb3duID4gMDoKICAgICAgICAgICAgICAgIGluYm91bmRbInVwX21icHMiXSA9IHVz
ZXJfZG93bgogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgaW5ib3VuZC5wb3AoInVw
X21icHMiLCBOb25lKQogICAgICAgICAgICBpZiB1c2VyX3VwID4gMDoKICAgICAgICAgICAgICAg
IGluYm91bmRbImRvd25fbWJwcyJdID0gdXNlcl91cAogICAgICAgICAgICBlbHNlOgogICAgICAg
ICAgICAgICAgaW5ib3VuZC5wb3AoImRvd25fbWJwcyIsIE5vbmUpCiAgICAgICAgZWxzZToKICAg
ICAgICAgICAgaW5ib3VuZC5wb3AoInVwX21icHMiLCBOb25lKQogICAgICAgICAgICBpbmJvdW5k
LnBvcCgiZG93bl9tYnBzIiwgTm9uZSkKICAgICAgICB0YXJnZXQgPSBDT05GX0RJUiAvIGYiMzBf
c2J1c2VyX3tyb3dbJ2lkJ119X2h5c3RlcmlhMl9pbmJvdW5kcy5qc29uIgogICAgICAgIGV4cGVj
dGVkLmFkZCh0YXJnZXQpCiAgICAgICAgYXRvbWljX3dyaXRlKHRhcmdldCwganNvbi5kdW1wcyh7
ImluYm91bmRzIjogW2luYm91bmRdfSwgZW5zdXJlX2FzY2lpPUZhbHNlLCBpbmRlbnQ9MikgKyAi
XG4iKQogICAgICAgIGluYm91bmRfdGFncyA9IFtoeTJfdGFnXQogICAgICAgIGlmIHR1aWNfYmFz
ZSBpcyBub3QgTm9uZToKICAgICAgICAgICAgdHVpY190YWcgPSBmInNiLXVzZXItdHVpYy17cm93
WydpZCddfS17cm93Wyd1c2VybmFtZSddfSIKICAgICAgICAgICAgdHVpY19pbmJvdW5kID0gY29w
eS5kZWVwY29weSh0dWljX2Jhc2UpCiAgICAgICAgICAgIHR1aWNfaW5ib3VuZFsidGFnIl0gPSB0
dWljX3RhZwogICAgICAgICAgICB0dWljX2luYm91bmRbImxpc3RlbiJdID0gIjo6IgogICAgICAg
ICAgICB0dWljX2luYm91bmRbImxpc3Rlbl9wb3J0Il0gPSByb3dbInR1aWNfcG9ydCJdCiAgICAg
ICAgICAgIHR1aWNfaW5ib3VuZFsidXNlcnMiXSA9IFt7CiAgICAgICAgICAgICAgICAibmFtZSI6
IHJvd1sidXNlcm5hbWUiXSwKICAgICAgICAgICAgICAgICJ1dWlkIjogdHVpY191dWlkKHJvdyks
CiAgICAgICAgICAgICAgICAicGFzc3dvcmQiOiByb3dbInBhc3N3b3JkIl0sCiAgICAgICAgICAg
IH1dCiAgICAgICAgICAgIHR1aWNfdGFyZ2V0ID0gQ09ORl9ESVIgLyBmIjMxX3NidXNlcl97cm93
WydpZCddfV90dWljX2luYm91bmRzLmpzb24iCiAgICAgICAgICAgIGV4cGVjdGVkLmFkZCh0dWlj
X3RhcmdldCkKICAgICAgICAgICAgYXRvbWljX3dyaXRlKAogICAgICAgICAgICAgICAgdHVpY190
YXJnZXQsCiAgICAgICAgICAgICAgICBqc29uLmR1bXBzKHsiaW5ib3VuZHMiOiBbdHVpY19pbmJv
dW5kXX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIiwKICAgICAgICAgICAg
KQogICAgICAgICAgICBpbmJvdW5kX3RhZ3MuYXBwZW5kKHR1aWNfdGFnKQogICAgICAgIGFzc2ln
bmVkX2lwcyA9IHBhcnNlX3VzZXJfYXNzaWduZWRfaXBzKAogICAgICAgICAgICByb3dbImFzc2ln
bmVkX2lwcyJdIGlmICJhc3NpZ25lZF9pcHMiIGluIHJvdy5rZXlzKCkgZWxzZSAiW10iCiAgICAg
ICAgKQogICAgICAgIGlmIGFzc2lnbmVkX2lwczoKICAgICAgICAgICAgdjRfYmluZCA9IG5leHQo
KGlwIGZvciBpcCBpbiBhc3NpZ25lZF9pcHMgaWYgaXBhZGRyZXNzLmlwX2FkZHJlc3MoaXApLnZl
cnNpb24gPT0gNCksIE5vbmUpCiAgICAgICAgICAgIHY2X2JpbmQgPSBuZXh0KChpcCBmb3IgaXAg
aW4gYXNzaWduZWRfaXBzIGlmIGlwYWRkcmVzcy5pcF9hZGRyZXNzKGlwKS52ZXJzaW9uID09IDYp
LCBOb25lKQogICAgICAgICAgICBpZiB2NF9iaW5kIG9yIHY2X2JpbmQ6CiAgICAgICAgICAgICAg
ICBvdXRfdGFnID0gZiJzYi1vdXQte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAg
ICAgICAgICAgICBvdXRfb2JqOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHsidHlwZSI6ICJkaXJlY3Qi
LCAidGFnIjogb3V0X3RhZ30KICAgICAgICAgICAgICAgIGlmIHY0X2JpbmQ6CiAgICAgICAgICAg
ICAgICAgICAgb3V0X29ialsiaW5ldDRfYmluZF9hZGRyZXNzIl0gPSB2NF9iaW5kCiAgICAgICAg
ICAgICAgICBpZiB2Nl9iaW5kOgogICAgICAgICAgICAgICAgICAgIG91dF9vYmpbImluZXQ2X2Jp
bmRfYWRkcmVzcyJdID0gdjZfYmluZAogICAgICAgICAgICAgICAgY3VzdG9tX291dGJvdW5kcy5h
cHBlbmQob3V0X29iaikKICAgICAgICAgICAgICAgIGN1c3RvbV9yb3V0ZV9ydWxlcy5hcHBlbmQo
eyJpbmJvdW5kIjogaW5ib3VuZF90YWdzLCAib3V0Ym91bmQiOiBvdXRfdGFnfSkKICAgIG91dF9y
b3V0ZXNfcGF0aCA9IENPTkZfRElSIC8gT1VUQk9VTkRfUk9VVEVTX0NPTkZfTkFNRQogICAgaWYg
Y3VzdG9tX291dGJvdW5kczoKICAgICAgICBleHBlY3RlZC5hZGQob3V0X3JvdXRlc19wYXRoKQog
ICAgICAgIGF0b21pY193cml0ZSgKICAgICAgICAgICAgb3V0X3JvdXRlc19wYXRoLAogICAgICAg
ICAgICBqc29uLmR1bXBzKAogICAgICAgICAgICAgICAgeyJvdXRib3VuZHMiOiBjdXN0b21fb3V0
Ym91bmRzLCAicm91dGUiOiB7InJ1bGVzIjogY3VzdG9tX3JvdXRlX3J1bGVzfX0sCiAgICAgICAg
ICAgICAgICBlbnN1cmVfYXNjaWk9RmFsc2UsCiAgICAgICAgICAgICAgICBpbmRlbnQ9MiwKICAg
ICAgICAgICAgKQogICAgICAgICAgICArICJcbiIsCiAgICAgICAgKQogICAgZWxzZToKICAgICAg
ICBvdXRfcm91dGVzX3BhdGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKICAgIGZvciBwYXR0ZXJu
IGluIE1BTkFHRURfQ09ORl9HTE9CUzoKICAgICAgICBmb3IgcGF0aCBpbiBDT05GX0RJUi5nbG9i
KHBhdHRlcm4pOgogICAgICAgICAgICBpZiBwYXRoIG5vdCBpbiBleHBlY3RlZDoKICAgICAgICAg
ICAgICAgIHBhdGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKCgpkZWYgbG9ja19iYXNlX2luYm91
bmQocHJvdG9jb2w6IHN0cikgLT4gTm9uZToKICAgICIiIk1ha2UgYW4gb3JpZ2luYWwgcHJvdG9j
b2wgaW5ib3VuZCBhbiBpbnRlcm5hbC1vbmx5IHRlbXBsYXRlLgoKICAgIFRoaXMgaW52YWxpZGF0
ZXMgY2FjaGVkIGxlZ2FjeSBwdWJsaWMgbm9kZXM6IHVzZXItc3BlY2lmaWMgaW5ib3VuZHMgYXJl
CiAgICB0aGUgb25seSBtYW5hZ2VkIHByb3RvY29sIGVuZHBvaW50cyByZWFjaGFibGUgZnJvbSB0
aGUgSW50ZXJuZXQuCiAgICAiIiIKICAgIGlmIHByb3RvY29sID09ICJoeXN0ZXJpYTIiOgogICAg
ICAgIHBhdGgsIGluYm91bmQgPSBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAgICBlbHNlOgogICAg
ICAgIHJlc3VsdCA9IGZpbmRfYmFzZV90dWljX2NvbmZpZygpCiAgICAgICAgaWYgcmVzdWx0IGlz
IE5vbmU6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIHBhdGgsIGluYm91bmQgPSByZXN1bHQK
ICAgIGlmIGluYm91bmQuZ2V0KCJsaXN0ZW4iKSA9PSAiMTI3LjAuMC4xIjoKICAgICAgICByZXR1
cm4KICAgIGRhdGEgPSBqc29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIp
KQogICAgZm9yIGNhbmRpZGF0ZSBpbiBkYXRhLmdldCgiaW5ib3VuZHMiLCBbXSk6CiAgICAgICAg
aWYgY2FuZGlkYXRlLmdldCgidHlwZSIpID09IHByb3RvY29sIGFuZCBjYW5kaWRhdGUuZ2V0KCJ0
YWciKSA9PSBpbmJvdW5kLmdldCgidGFnIik6CiAgICAgICAgICAgIGNhbmRpZGF0ZVsibGlzdGVu
Il0gPSAiMTI3LjAuMC4xIgogICAgICAgICAgICBhdG9taWNfd3JpdGUocGF0aCwganNvbi5kdW1w
cyhkYXRhLCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIpCiAgICAgICAgICAg
IHJldHVybgogICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5rOV6ZSB5a6a5Z+656GAIHtwcm90
b2NvbH0g5YWl56uZ77yae3BhdGh9IikKCgpkZWYgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkgLT4g
Tm9uZToKICAgIGxvY2tfYmFzZV9pbmJvdW5kKCJoeXN0ZXJpYTIiKQoKCmRlZiBsb2NrX2Jhc2Vf
dHVpY19pbmJvdW5kKCkgLT4gTm9uZToKICAgIGxvY2tfYmFzZV9pbmJvdW5kKCJ0dWljIikKCgpk
ZWYgaXNfcG9ydF9hdmFpbGFibGUocG9ydDogaW50KSAtPiBib29sOgogICAgd2l0aCBzb2NrZXQu
c29ja2V0KHNvY2tldC5BRl9JTkVUNiwgc29ja2V0LlNPQ0tfREdSQU0pIGFzIHNvY2s6CiAgICAg
ICAgdHJ5OgogICAgICAgICAgICBzb2NrLnNldHNvY2tvcHQoc29ja2V0LklQUFJPVE9fSVBWNiwg
c29ja2V0LklQVjZfVjZPTkxZLCAwKQogICAgICAgICAgICBzb2NrLmJpbmQoKCI6OiIsIHBvcnQp
KQogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAg
ICAgICByZXR1cm4gRmFsc2UKCgpkZWYgYWxsb2NhdGVfcG9ydChjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24pIC0+IGludDoKICAgIHVzZWQgPSB7CiAgICAgICAgdmFsdWUKICAgICAgICBmb3Igcm93
IGluIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHBvcnQsdHVpY19wb3J0IEZST00gdXNlcnMiKQogICAg
ICAgIGZvciB2YWx1ZSBpbiByb3cKICAgICAgICBpZiB2YWx1ZQogICAgfQogICAgZm9yIHBvcnQg
aW4gcmFuZ2UoUE9SVF9NSU4sIFBPUlRfTUFYICsgMSk6CiAgICAgICAgaWYgcG9ydCBub3QgaW4g
dXNlZCBhbmQgaXNfcG9ydF9hdmFpbGFibGUocG9ydCk6CiAgICAgICAgICAgIHJldHVybiBwb3J0
CiAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJ7UE9SVF9NSU59LXtQT1JUX01BWH0g6IyD5Zu05YaF
5rKh5pyJ5Y+v55SoIFVEUCDnq6/lj6PjgIIiKQoKCmRlZiBhbGxvY2F0ZV90dWljX3BvcnQoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZhbHVl
CiAgICAgICAgZm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9ydCBG
Uk9NIHVzZXJzIikKICAgICAgICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUKICAg
IH0KICAgIGZvciBwb3J0IGluIHJhbmdlKFRVSUNfUE9SVF9NSU4sIFRVSUNfUE9SVF9NQVggKyAx
KToKICAgICAgICBpZiBwb3J0IG5vdCBpbiB1c2VkIGFuZCBpc19wb3J0X2F2YWlsYWJsZShwb3J0
KToKICAgICAgICAgICAgcmV0dXJuIHBvcnQKICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntUVUlD
X1BPUlRfTUlOfS17VFVJQ19QT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55SoIFRVSUMgVURQ
IOerr+WPo+OAgiIpCgoKZGVmIGVuc3VyZV90dWljX3BvcnRzKGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbikgLT4gYm9vbDoKICAgICIiIkFsbG9jYXRlIFRVSUMgcG9ydHMgbGF6aWx5IHNvIGV4aXN0
aW5nIEh5c3RlcmlhMi1vbmx5IGRhdGFiYXNlcyBtaWdyYXRlIHNhZmVseS4iIiIKICAgIGlmIGZp
bmRfYmFzZV90dWljX2NvbmZpZygpIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBj
aGFuZ2VkID0gRmFsc2UKICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9N
IHVzZXJzIFdIRVJFIHR1aWNfcG9ydD0wIE9SREVSIEJZIGlkIikuZmV0Y2hhbGwoKToKICAgICAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIHR1aWNfcG9ydD0/
LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgKGFsbG9jYXRlX3R1aWNfcG9y
dChjb25uKSwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBjaGFuZ2Vk
ID0gVHJ1ZQogICAgaWYgY2hhbmdlZDoKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4g
VHJ1ZQoKCmRlZiB1c2VyX3BvcnRzKHJvdzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVfc3RhbGVf
dHVpYzogYm9vbCA9IEZhbHNlKSAtPiBsaXN0W2ludF06CiAgICBwb3J0cyA9IFtyb3dbInBvcnQi
XV0KICAgIGlmIHJvd1sidHVpY19wb3J0Il0gYW5kIChpbmNsdWRlX3N0YWxlX3R1aWMgb3IgZmlu
ZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmUpOgogICAgICAgIHBvcnRzLmFwcGVuZChy
b3dbInR1aWNfcG9ydCJdKQogICAgcmV0dXJuIHBvcnRzCgoKZGVmIGZpcmV3YWxsX2JhY2tlbmQo
KSAtPiBzdHI6CiAgICBpZiBjb21tYW5kX2V4aXN0cygidWZ3Iik6CiAgICAgICAgcmVzdWx0ID0g
cnVuKFsidWZ3IiwgInN0YXR1cyJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAg
IGlmIHJlLnNlYXJjaChyIl5TdGF0dXM6XHMrYWN0aXZlIiwgcmVzdWx0LnN0ZG91dCwgcmUuTVVM
VElMSU5FIHwgcmUuSUdOT1JFQ0FTRSk6CiAgICAgICAgICAgIHJldHVybiAidWZ3IgogICAgaWYg
Y29tbWFuZF9leGlzdHMoImZpcmV3YWxsLWNtZCIpOgogICAgICAgIHJlc3VsdCA9IHJ1bihbImZp
cmV3YWxsLWNtZCIsICItLXN0YXRlIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAg
ICAgaWYgcmVzdWx0LnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgcmV0dXJuICJmaXJld2Fs
bGQiCiAgICByZXR1cm4gImlwdGFibGVzIgoKCmRlZiBmaXJld2FsbF9vcGVuKHBvcnQ6IGludCkg
LT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmly
ZXdhbGxfYmFja2VuZCgpCiAgICBpZiBiYWNrZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVm
dyIsICJhbGxvdyIsIGYie3BvcnR9L3VkcCIsICJjb21tZW50IiwgZiJTaW5nLWJveCBtdWx0aS11
c2VyIHtwb3J0fSJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9PSAiZmlyZXdhbGxk
IjoKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1YmxpYyIsIGYiLS1hZGQt
cG9ydD17cG9ydH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1
bihbImZpcmV3YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsc2U6CiAg
ICAgICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICAgICAg
aWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAgY29udGludWUKICAg
ICAgICAgICAgY29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0iCiAgICAgICAg
ICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLCAi
LW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAiQUNDRVBUIl0KICAg
ICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5j
b2RlICE9IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItQSIsICpydWxlXSwgY2hlY2s9
RmFsc2UpCgoKZGVmIGZpcmV3YWxsX2Nsb3NlKHBvcnQ6IGludCkgLT4gTm9uZToKICAgIGlmIERS
WV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxfYmFja2VuZCgpCiAg
ICBpZiBiYWNrZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICItLWZvcmNlIiwgImRl
bGV0ZSIsICJhbGxvdyIsIGYie3BvcnR9L3VkcCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFj
a2VuZCA9PSAiZmlyZXdhbGxkIjoKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25l
PXB1YmxpYyIsIGYiLS1yZW1vdmUtcG9ydD17cG9ydH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNo
ZWNrPUZhbHNlKQogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVj
az1GYWxzZSkKICAgIGVsc2U6CiAgICAgICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0
YWJsZXMiKToKICAgICAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAg
ICAgICAgICAgY29udGludWUKICAgICAgICAgICAgY29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGkt
dXNlciB7cG9ydH0iCiAgICAgICAgICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICIt
LWRwb3J0Iiwgc3RyKHBvcnQpLCAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50
LCAiLWoiLCAiQUNDRVBUIl0KICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoNjQpOgogICAgICAg
ICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5j
b2RlICE9IDA6CiAgICAgICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihb
dG9vbCwgIi1EIiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkKCgpkZWYgZW5zdXJlX2NoYWluKHRvb2w6
IHN0ciwgY2hhaW46IHN0ciwgaG9vazogc3RyKSAtPiBOb25lOgogICAgaWYgbm90IGNvbW1hbmRf
ZXhpc3RzKHRvb2wpOgogICAgICAgIHJldHVybgogICAgaWYgcnVuKFt0b29sLCAiLW5MIiwgY2hh
aW5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJ1bihbdG9vbCwgIi1O
IiwgY2hhaW5dKQogICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoiLCBjaGFpbl0sIGNo
ZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcnVuKFt0b29sLCAiLUkiLCBob29r
LCAiMSIsICItaiIsIGNoYWluXSkKICAgIHJ1bihbdG9vbCwgIi1GIiwgY2hhaW5dKQoKCmRlZiBz
eW5jX2NvdW50ZXJfcnVsZXMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAg
dXNlcnMgPSBhY3RpdmVfdXNlcnMoY29ubikKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAi
aXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX0lOLCAiSU5Q
VVQiKQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX09VVCwgIk9VVFBVVCIpCiAg
ICAgICAgZm9yIHJvdyBpbiB1c2VyczoKICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0
cyhyb3cpOgogICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAi
LUEiLCBDT1VOVEVSX0lOLCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBzdHIocG9ydCksCiAgICAg
ICAgICAgICAgICAgICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgZiJ7Q09VTlRFUl9Q
UkVGSVh9Ontyb3dbJ2lkJ119OnVwIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAgICAgICAgICBd
KQogICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAiLUEiLCBD
T1VOVEVSX09VVCwgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHBvcnQpLAogICAgICAgICAg
ICAgICAgICAgICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGYie0NPVU5URVJfUFJFRklY
fTp7cm93WydpZCddfTpkb3duIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAgICAgICAgICBdKQog
ICAgY29ubi5leGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCwg
bGFzdF9kb3dubG9hZF9jb3VudGVyPTAgV0hFUkUgZW5hYmxlZD0xIikKICAgIGNvbm4uY29tbWl0
KCkKCgpkZWYgcmVtb3ZlX2NvdW50ZXJfcnVsZXMoKSAtPiBOb25lOgogICAgZm9yIHRvb2wgaW4g
KCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHMo
dG9vbCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGhvb2ssIGNoYWluIGluICgo
IklOUFVUIiwgQ09VTlRFUl9JTiksICgiT1VUUFVUIiwgQ09VTlRFUl9PVVQpKToKICAgICAgICAg
ICAgZm9yIF8gaW4gcmFuZ2UoNjQpOgogICAgICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMi
LCBob29rLCAiLWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAg
ICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1EIiwgaG9v
aywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVuKFt0b29sLCAiLUYi
LCBjaGFpbl0sIGNoZWNrPUZhbHNlKQogICAgICAgICAgICBydW4oW3Rvb2wsICItWCIsIGNoYWlu
XSwgY2hlY2s9RmFsc2UpCgoKZGVmIGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKSAtPiBzdHIg
fCBOb25lOgogICAgaWYgRFJZX1JVTiBvciBub3QgY29tbWFuZF9leGlzdHMoImlwIik6CiAgICAg
ICAgcmV0dXJuIE5vbmUKICAgIGZvciBjbWQgaW4gKFsiaXAiLCAicm91dGUiLCAic2hvdyIsICJk
ZWZhdWx0Il0sIFsiaXAiLCAiLTYiLCAicm91dGUiLCAic2hvdyIsICJkZWZhdWx0Il0pOgogICAg
ICAgIHJlcyA9IHJ1bihjbWQsIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgbWF0
Y2ggPSByZS5zZWFyY2gociJcYmRldlxzKyhbXlxzXSspIiwgcmVzLnN0ZG91dCkKICAgICAgICBp
ZiBtYXRjaCBhbmQgSUZBQ0VfUkUuZnVsbG1hdGNoKG1hdGNoLmdyb3VwKDEpKToKICAgICAgICAg
ICAgcmV0dXJuIG1hdGNoLmdyb3VwKDEpCiAgICByZXR1cm4gTm9uZQoKCmRlZiB0Y19zdXBwb3J0
ZWQoKSAtPiBib29sOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHJl
dHVybiBjb21tYW5kX2V4aXN0cygidGMiKSBhbmQgY29tbWFuZF9leGlzdHMoImlwIikgYW5kIGRl
ZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKSBpcyBub3QgTm9uZQoKCmRlZiByZW1vdmVfdHVpY190
Y19saW1pdHMoKSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGZv
ciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1h
bmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZvciBfIGluIHJh
bmdlKDY0KToKICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1DIiwg
Ik9VVFBVVCIsICItaiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2Rl
ICE9IDA6CiAgICAgICAgICAgICAgICBicmVhawogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIs
ICJtYW5nbGUiLCAiLUQiLCAiT1VUUFVUIiwgIi1qIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9
RmFsc2UpCiAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1GIiwgVENfTUFOR0xF
X0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwg
Ii1YIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICBpZmFjZSA9IGRlZmF1bHRf
bmV0d29ya19pbnRlcmZhY2UoKQogICAgaWYgaWZhY2UgYW5kIGNvbW1hbmRfZXhpc3RzKCJ0YyIp
OgogICAgICAgIGN1ciA9IHJ1bihbInRjIiwgInFkaXNjIiwgInNob3ciLCAiZGV2IiwgaWZhY2Vd
LCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmICJxZGlzYyBodGIgMToiIGlu
IGN1ci5zdGRvdXQ6CiAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImRlbCIsICJkZXYi
LCBpZmFjZSwgInJvb3QiXSwgY2hlY2s9RmFsc2UpCgoKZGVmIHN5bmNfdHVpY190Y19saW1pdHMo
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgIiIiQXBwbHkgTGludXggdGMg
SFRCIGVncmVzcyBzaGFwaW5nIChjbGllbnQgZG93bmxvYWQgY2FwKSBmb3IgVFVJQyBwb3J0cyB2
aWEgZncgbWFya3MuIiIiCiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgbGltaXRl
ZCA9IFsKICAgICAgICByb3cKICAgICAgICBmb3Igcm93IGluIGFjdGl2ZV91c2Vycyhjb25uKQog
ICAgICAgIGlmIHJvd1sidHVpY19wb3J0Il0gYW5kICgiZG93bl9tYnBzIiBpbiByb3cua2V5cygp
IGFuZCBpbnQocm93WyJkb3duX21icHMiXSkgPiAwKQogICAgXQogICAgaWYgbm90IGxpbWl0ZWQ6
CiAgICAgICAgcmVtb3ZlX3R1aWNfdGNfbGltaXRzKCkKICAgICAgICByZXR1cm4KICAgIGlmYWNl
ID0gZGVmYXVsdF9uZXR3b3JrX2ludGVyZmFjZSgpCiAgICBpZiBub3QgaWZhY2Ugb3Igbm90IGNv
bW1hbmRfZXhpc3RzKCJ0YyIpOgogICAgICAgIHJldHVybgogICAgZm9yIHRvb2wgaW4gKCJpcHRh
YmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6
CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xl
IiwgIi1OIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgIT0gMDoK
ICAgICAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1GIiwgVENfTUFOR0xFX0NI
QUlOXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwg
Ii1DIiwgIk9VVFBVVCIsICItaiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1
cm5jb2RlICE9IDA6CiAgICAgICAgICAgIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItSSIs
ICJPVVRQVVQiLCAiMSIsICItaiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKQogICAg
ICAgIGZvciBpZHgsIHJvdyBpbiBlbnVtZXJhdGUobGltaXRlZCk6CiAgICAgICAgICAgIG1hcmtf
aGV4ID0gZiIweHtUQ19NQVJLX0JBU0UgKyBpZHg6eH0iCiAgICAgICAgICAgIHJ1bigKICAgICAg
ICAgICAgICAgIFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1B
IiwgVENfTUFOR0xFX0NIQUlOLAogICAgICAgICAgICAgICAgICAgICItcCIsICJ1ZHAiLCAiLS1z
cG9ydCIsIHN0cihyb3dbInR1aWNfcG9ydCJdKSwKICAgICAgICAgICAgICAgICAgICAiLWoiLCAi
TUFSSyIsICItLXNldC1tYXJrIiwgbWFya19oZXgsCiAgICAgICAgICAgICAgICBdLAogICAgICAg
ICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgICAgICkKICAgIHJ1bihbInRjIiwgInFkaXNj
IiwgImRlbCIsICJkZXYiLCBpZmFjZSwgInJvb3QiXSwgY2hlY2s9RmFsc2UpCiAgICBpZiBydW4o
WyJ0YyIsICJxZGlzYyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJyb290IiwgImhhbmRsZSIsICIx
OiIsICJodGIiLCAiZGVmYXVsdCIsICIxIl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6
CiAgICAgICAgcmVtb3ZlX3R1aWNfdGNfbGltaXRzKCkKICAgICAgICByZXR1cm4KICAgIHJ1bihb
InRjIiwgImNsYXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJjbGFz
c2lkIiwgIjE6MSIsICJodGIiLCAicmF0ZSIsICIxMGdiaXQiLCAiY2VpbCIsICIxMGdiaXQiXSwg
Y2hlY2s9RmFsc2UpCiAgICBmb3IgaWR4LCByb3cgaW4gZW51bWVyYXRlKGxpbWl0ZWQpOgogICAg
ICAgIGRvd25fbWJwcyA9IGludChyb3dbImRvd25fbWJwcyJdKQogICAgICAgICMgTGludXggdGMg
Y2xhc3NpZCBtaW5vciBudW1iZXJzIGFyZSAxNi1iaXQgaGV4ICgweDAwMDEuLjB4ZmZmZikuCiAg
ICAgICAgY2xhc3NfaWQgPSBmIjE6ezB4MTAgKyBpZHg6eH0iCiAgICAgICAgbWFya19oZXggPSBm
IjB4e1RDX01BUktfQkFTRSArIGlkeDp4fSIKICAgICAgICByYXRlID0gZiJ7ZG93bl9tYnBzfW1i
aXQiCiAgICAgICAgcnVuKAogICAgICAgICAgICBbCiAgICAgICAgICAgICAgICAidGMiLCAiY2xh
c3MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6IiwKICAgICAgICAgICAgICAg
ICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAicmF0ZSIsIHJhdGUsICJjZWlsIiwgcmF0ZSwK
ICAgICAgICAgICAgXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQogICAgICAg
IHJ1bigKICAgICAgICAgICAgWwogICAgICAgICAgICAgICAgInRjIiwgImZpbHRlciIsICJhZGQi
LCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToiLAogICAgICAgICAgICAgICAgInByb3RvY29s
IiwgImFsbCIsICJwcmlvIiwgIjEiLCAiaGFuZGxlIiwgbWFya19oZXgsCiAgICAgICAgICAgICAg
ICAiZnciLCAiZmxvd2lkIiwgY2xhc3NfaWQsCiAgICAgICAgICAgIF0sCiAgICAgICAgICAgIGNo
ZWNrPUZhbHNlLAogICAgICAgICkKCgpkZWYgcmVhZF9jb3VudGVycygpIC0+IHR1cGxlW2RpY3Rb
aW50LCBkaWN0W3N0ciwgaW50XV0sIHNldFt0dXBsZVtpbnQsIHN0cl1dXToKICAgIGdsb2JhbCBf
bGFzdF9mYW1pbHlfY291bnRlcnMKICAgIHRvdGFsczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRd
XSA9IHt9CiAgICBmYW1pbHlfdG90YWxzOiBkaWN0W2ludCwgZGljdFtzdHIsIGludF1dID0ge30K
ICAgIHNlZW46IHNldFt0dXBsZVtpbnQsIHN0cl1dID0gc2V0KCkKICAgIHBhdHRlcm4gPSByZS5j
b21waWxlKHIiXlxbWzAtOV0rOihbMC05XSspXF0uKi0tY29tbWVudFxzK1wiP1NCVTooWzAtOV0r
KToodXB8ZG93bilcIj8iKQogICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcy1zYXZlIiwgImlwNnRh
Ymxlcy1zYXZlIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIGZhbWlseSA9ICJ2NCIgaWYgdG9vbCA9PSAiaXB0YWJsZXMt
c2F2ZSIgZWxzZSAidjYiCiAgICAgICAgcmVzdWx0ID0gcnVuKFt0b29sLCAiLWMiLCAiLXQiLCAi
ZmlsdGVyIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgZm9yIGxpbmUgaW4g
cmVzdWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgICAgIG1hdGNoID0gcGF0dGVybi5z
ZWFyY2gobGluZSkKICAgICAgICAgICAgaWYgbm90IG1hdGNoOgogICAgICAgICAgICAgICAgY29u
dGludWUKICAgICAgICAgICAgY291bnQsIHVzZXJfaWQsIGRpcmVjdGlvbiA9IGludChtYXRjaC5n
cm91cCgxKSksIGludChtYXRjaC5ncm91cCgyKSksIG1hdGNoLmdyb3VwKDMpCiAgICAgICAgICAg
IHRvdGFscy5zZXRkZWZhdWx0KHVzZXJfaWQsIHsidXAiOiAwLCAiZG93biI6IDB9KVtkaXJlY3Rp
b25dICs9IGNvdW50CiAgICAgICAgICAgIGZhbWlseV90b3RhbHMuc2V0ZGVmYXVsdCh1c2VyX2lk
LCB7InY0IjogMCwgInY2IjogMH0pW2ZhbWlseV0gKz0gY291bnQKICAgICAgICAgICAgc2Vlbi5h
ZGQoKHVzZXJfaWQsIGRpcmVjdGlvbikpCiAgICBfbGFzdF9mYW1pbHlfY291bnRlcnMgPSBmYW1p
bHlfdG90YWxzCiAgICByZXR1cm4gdG90YWxzLCBzZWVuCgoKZGVmIHVwZGF0ZV9hY2Nlc3Nfc3Rh
Y2tzKAogICAgZmFtaWx5X2NvdW50ZXJzOiBkaWN0W2ludCwgZGljdFtzdHIsIGludF1dLAogICAg
dXNlcl9pZHM6IGxpc3RbaW50XSwKICAgIG5vdzogZmxvYXQgfCBOb25lID0gTm9uZSwKKSAtPiBO
b25lOgogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMoKSBpZiBub3cgaXMgTm9uZSBlbHNlIG5v
dwogICAgY3V0b2ZmID0gbW9tZW50IC0gU1RBQ0tfV0lORE9XX1NFQ09ORFMKICAgIGZvciB1aWQg
aW4gdXNlcl9pZHM6CiAgICAgICAgY3VyID0gZmFtaWx5X2NvdW50ZXJzLmdldCh1aWQsIHsidjQi
OiAwLCAidjYiOiAwfSkKICAgICAgICBjdXJfdjQgPSBpbnQoY3VyLmdldCgidjQiLCAwKSkKICAg
ICAgICBjdXJfdjYgPSBpbnQoY3VyLmdldCgidjYiLCAwKSkKICAgICAgICBwcmV2ID0gX3N0YWNr
X3ByZXZfY291bnRlcnMuZ2V0KHVpZCkKICAgICAgICBpZiBwcmV2IGlzIG5vdCBOb25lOgogICAg
ICAgICAgICBkdjQgPSBjdXJfdjQgLSBwcmV2WyJ2NCJdIGlmIGN1cl92NCA+PSBwcmV2WyJ2NCJd
IGVsc2UgY3VyX3Y0CiAgICAgICAgICAgIGR2NiA9IGN1cl92NiAtIHByZXZbInY2Il0gaWYgY3Vy
X3Y2ID49IHByZXZbInY2Il0gZWxzZSBjdXJfdjYKICAgICAgICBlbHNlOgogICAgICAgICAgICBk
djQgPSBjdXJfdjQKICAgICAgICAgICAgZHY2ID0gY3VyX3Y2CiAgICAgICAgX3N0YWNrX3ByZXZf
Y291bnRlcnNbdWlkXSA9IHsidjQiOiBjdXJfdjQsICJ2NiI6IGN1cl92Nn0KICAgICAgICBlbnRy
aWVzID0gW2l0ZW0gZm9yIGl0ZW0gaW4gX3N0YWNrX3dpbmRvdy5nZXQodWlkLCBbXSkgaWYgaXRl
bVswXSA+PSBjdXRvZmZdCiAgICAgICAgaWYgZHY0ID4gMCBvciBkdjYgPiAwOgogICAgICAgICAg
ICBlbnRyaWVzLmFwcGVuZCgobW9tZW50LCBkdjQsIGR2NikpCiAgICAgICAgX3N0YWNrX3dpbmRv
d1t1aWRdID0gZW50cmllcwogICAgICAgIHN1bV92NCA9IHN1bShpdGVtWzFdIGZvciBpdGVtIGlu
IGVudHJpZXMpCiAgICAgICAgc3VtX3Y2ID0gc3VtKGl0ZW1bMl0gZm9yIGl0ZW0gaW4gZW50cmll
cykKICAgICAgICBpZiBzdW1fdjQgPiAwIGFuZCBzdW1fdjYgPiAwOgogICAgICAgICAgICBfbGFz
dF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJkdWFsIgogICAgICAgIGVsaWYgc3VtX3Y2ID4gMDoKICAg
ICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0gPSAiaXB2NiIKICAgICAgICBlbGlmIHN1
bV92NCA+IDA6CiAgICAgICAgICAgIF9sYXN0X2FjY2Vzc19zdGFja1t1aWRdID0gImlwdjQiCgoK
ZGVmIGdldF91c2VyX2FjY2Vzc19zdGFjayh1c2VyX2lkOiBpbnQsIG5vdzogZmxvYXQgfCBOb25l
ID0gTm9uZSkgLT4gdHVwbGVbc3RyLCBzdHJdOgogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMo
KSBpZiBub3cgaXMgTm9uZSBlbHNlIG5vdwogICAgY3V0b2ZmID0gbW9tZW50IC0gU1RBQ0tfV0lO
RE9XX1NFQ09ORFMKICAgIGVudHJpZXMgPSBbaXRlbSBmb3IgaXRlbSBpbiBfc3RhY2tfd2luZG93
LmdldCh1c2VyX2lkLCBbXSkgaWYgaXRlbVswXSA+PSBjdXRvZmZdCiAgICBpZiB1c2VyX2lkIGlu
IF9zdGFja193aW5kb3c6CiAgICAgICAgX3N0YWNrX3dpbmRvd1t1c2VyX2lkXSA9IGVudHJpZXMK
ICAgIHN1bV92NCA9IHN1bShpdGVtWzFdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICBzdW1fdjYg
PSBzdW0oaXRlbVsyXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAgaWYgc3VtX3Y0ID4gMCBhbmQg
c3VtX3Y2ID4gMDoKICAgICAgICBzdGFjayA9ICJkdWFsIgogICAgZWxpZiBzdW1fdjYgPiAwOgog
ICAgICAgIHN0YWNrID0gImlwdjYiCiAgICBlbGlmIHN1bV92NCA+IDA6CiAgICAgICAgc3RhY2sg
PSAiaXB2NCIKICAgIGVsc2U6CiAgICAgICAgc3RhY2sgPSAiaWRsZSIKICAgIHJldHVybiBzdGFj
aywgX2xhc3RfYWNjZXNzX3N0YWNrLmdldCh1c2VyX2lkLCAiIikKCgpkZWYgcm9sbG92ZXJfbW9u
dGhseV91c2FnZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHR1cGxlW2Jvb2wsIGJvb2xd
OgogICAgIiIiUmVzZXQgbW9udGhseSB1c2FnZSBvbmNlIHdoZW4gdGhlIFVUQys4IGJpbGxpbmcg
Y3ljbGUgY2hhbmdlcy4KCiAgICBSZXR1cm5zIChyb2xsZWRfb3ZlciwgdXNlcnNfc3RhdGVfY2hh
bmdlZCkuCiAgICAiIiIKICAgIGN1cnJlbnQgPSBjdXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubikK
ICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9
PyIsIChUUkFGRklDX01PTlRIX01FVEFfS0VZLCkpLmZldGNob25lKCkKICAgIHByZXZpb3VzID0g
cm93WyJ2YWx1ZSJdIGlmIHJvdyBpcyBub3QgTm9uZSBlbHNlIGN1cnJlbnQKICAgIGlmIHByZXZp
b3VzID09IGN1cnJlbnQ6CiAgICAgICAgcmV0dXJuIEZhbHNlLCBGYWxzZQogICAgc3RhbXAgPSBu
b3dfaXNvKCkKICAgIHRvZGF5ID0gdG9kYXlfY25fc3RyKCkKICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVwbG9hZF9ieXRlcz0wLGRvd25sb2FkX2J5dGVzPTAs
CiAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlcj0wLGxhc3RfZG93bmxvYWRfY291bnRlcj0w
LHVwZGF0ZWRfYXQ9PyIiIiwKICAgICAgICAoc3RhbXAsKSwKICAgICkKICAgICMgQXV0by1yZWVu
YWJsZSBPTkxZIG5vbi1hZG1pbiB1c2VycyBkaXNhYmxlZCBkdWUgdG8gcXVvdGEgd2hvIGFyZSBu
b3QgZXhwaXJlZC4KICAgIGN1cnNvciA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiIiJVUERBVEUg
dXNlcnMgU0VUIGVuYWJsZWQ9MSwgZGlzYWJsZWRfcmVhc29uPScnLCB1cGRhdGVkX2F0PT8KICAg
ICAgICAgICBXSEVSRSBpc19hZG1pbj0wIEFORCBlbmFibGVkPTAgQU5EIGRpc2FibGVkX3JlYXNv
bj0ncXVvdGEnCiAgICAgICAgICAgICBBTkQgKGV4cGlyZXNfYXQ9JycgT1IgZXhwaXJlc19hdD49
PykiIiIsCiAgICAgICAgKHN0YW1wLCB0b2RheSksCiAgICApCiAgICByZWVuYWJsZWQgPSBjdXJz
b3Iucm93Y291bnQgPiAwCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1l
dGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERP
IFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChUUkFGRklDX01PTlRI
X01FVEFfS0VZLCBjdXJyZW50KSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHN5bmNfY291
bnRlcl9ydWxlcyhjb25uKQogICAgcmV0dXJuIFRydWUsIHJlZW5hYmxlZAoKCmRlZiBlbmZvcmNl
X3VzZXJfcG9saWNpZXMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiB0dXBsZVtib29sLCBs
aXN0W2ludF1dOgogICAgIiIiRW5mb3JjZSBleHBpcnkgYW5kIG92ZXItcXVvdGEgYXV0by1kaXNh
YmxlIHBvbGljaWVzIG9uIG5vbi1hZG1pbiB1c2Vycy4iIiIKICAgIHRvZGF5ID0gdG9kYXlfY25f
c3RyKCkKICAgIGF1dG9fZGlzYWJsZSA9IGF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKGNvbm4pCiAg
ICBzdGFtcCA9IG5vd19pc28oKQogICAgY2hhbmdlZCA9IEZhbHNlCiAgICByZW1vdmVkX3BvcnRz
OiBsaXN0W2ludF0gPSBbXQogICAgZm9yIHJvdyBpbiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAg
aWYgcm93WyJpc19hZG1pbiJdIG9yIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICAgICAgY29u
dGludWUKICAgICAgICBpZiBpc191c2VyX2V4cGlyZWQocm93LCB0b2RheSk6CiAgICAgICAgICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9
MCwgZGlzYWJsZWRfcmVhc29uPSdleHBpcmVkJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAog
ICAgICAgICAgICAgICAgKHN0YW1wLCByb3dbImlkIl0pLAogICAgICAgICAgICApCiAgICAgICAg
ICAgIGNoYW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHVzZXJf
cG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICAgICAgICAgIGNvbnRpbnVl
CiAgICAgICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVz
Il0KICAgICAgICBpZiBhdXRvX2Rpc2FibGUgYW5kIHJvd1sicXVvdGFfYnl0ZXMiXSA+IDAgYW5k
IHVzZWQgPj0gcm93WyJxdW90YV9ieXRlcyJdOgogICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAg
ICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTAsIGRpc2FibGVkX3JlYXNv
bj0ncXVvdGEnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAoc3Rh
bXAsIHJvd1siaWQiXSksCiAgICAgICAgICAgICkKICAgICAgICAgICAgY2hhbmdlZCA9IFRydWUK
ICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5leHRlbmQodXNlcl9wb3J0cyhyb3csIGluY2x1ZGVf
c3RhbGVfdHVpYz1UcnVlKSkKICAgIGlmIGNoYW5nZWQ6CiAgICAgICAgY29ubi5jb21taXQoKQog
ICAgcmV0dXJuIGNoYW5nZWQsIHJlbW92ZWRfcG9ydHMKCgpkZWYgbWF5YmVfcmVjb3Zlcl91c2Vy
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgcm93OiBzcWxpdGUzLlJvdykgLT4gYm9vbDoKICAg
ICIiIkF1dG8tcmVlbmFibGUgYSB1c2VyIGRpc2FibGVkIGJ5IHF1b3RhL2V4cGlyeSBvbmNlIHRo
ZSBibG9ja2luZyBjb25kaXRpb24gaXMgcmVzb2x2ZWQuIiIiCiAgICBpZiByb3dbImlzX2FkbWlu
Il0gb3Igcm93WyJlbmFibGVkIl06CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICByZWFzb24gPSBy
b3dbImRpc2FibGVkX3JlYXNvbiJdCiAgICBpZiByZWFzb24gbm90IGluIHsicXVvdGEiLCAiZXhw
aXJlZCJ9OgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgaXNfdXNlcl9leHBpcmVkKHJvdyk6
CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJv
d1siZG93bmxvYWRfYnl0ZXMiXQogICAgb3Zlcl9xdW90YSA9IHJvd1sicXVvdGFfYnl0ZXMiXSA+
IDAgYW5kIHVzZWQgPj0gcm93WyJxdW90YV9ieXRlcyJdCiAgICBpZiByZWFzb24gPT0gInF1b3Rh
IiBhbmQgb3Zlcl9xdW90YToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlmIHJlYXNvbiA9PSAi
ZXhwaXJlZCIgYW5kIGF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKGNvbm4pIGFuZCBvdmVyX3F1b3Rh
OgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZGlz
YWJsZWRfcmVhc29uPSdxdW90YScsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAg
ICAgKG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAgICApCiAgICAgICAgY29ubi5jb21taXQo
KQogICAgICAgIHJldHVybiBGYWxzZQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJVUERBVEUg
dXNlcnMgU0VUIGVuYWJsZWQ9MSwgZGlzYWJsZWRfcmVhc29uPScnLCB1cGRhdGVkX2F0PT8gV0hF
UkUgaWQ9PyIsCiAgICAgICAgKG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICkKICAgIGNvbm4u
Y29tbWl0KCkKICAgIHJldHVybiBUcnVlCgoKZGVmIGNvbGxlY3RfdXNhZ2UoCiAgICBjb25uOiBz
cWxpdGUzLkNvbm5lY3Rpb24sICosIHJlbmRlcjogYm9vbCA9IFRydWUsIGVuZm9yY2VfcG9saWN5
OiBib29sID0gVHJ1ZQopIC0+IE5vbmU6CiAgICBzdGF0ZV9jaGFuZ2VkID0gRmFsc2UKICAgIHJl
bW92ZWRfcG9ydHM6IGxpc3RbaW50XSA9IFtdCiAgICBpZiBlbmZvcmNlX3BvbGljeToKICAgICAg
ICBfcm9sbGVkX292ZXIsIHJlZW5hYmxlZCA9IHJvbGxvdmVyX21vbnRobHlfdXNhZ2UoY29ubikK
ICAgICAgICBpZiByZWVuYWJsZWQ6CiAgICAgICAgICAgIHN0YXRlX2NoYW5nZWQgPSBUcnVlCiAg
ICBjb3VudGVycywgc2VlbiA9IHJlYWRfY291bnRlcnMoKQogICAgdXNlcnMgPSBhY3RpdmVfdXNl
cnMoY29ubikKICAgIHVwZGF0ZV9hY2Nlc3Nfc3RhY2tzKF9sYXN0X2ZhbWlseV9jb3VudGVycywg
W2ludChyb3dbImlkIl0pIGZvciByb3cgaW4gdXNlcnNdKQogICAgd3JvdGVfdXNhZ2UgPSBGYWxz
ZQogICAgdG9kYXlfY24gPSB0b2RheV9jbl9zdHIoKQogICAgZm9yIHJvdyBpbiB1c2VyczoKICAg
ICAgICBjdXJyZW50ID0gY291bnRlcnMuZ2V0KHJvd1siaWQiXSwgeyJ1cCI6IDAsICJkb3duIjog
MH0pCiAgICAgICAgb2xkX3VwID0gcm93WyJsYXN0X3VwbG9hZF9jb3VudGVyIl0KICAgICAgICBv
bGRfZG93biA9IHJvd1sibGFzdF9kb3dubG9hZF9jb3VudGVyIl0KICAgICAgICBkZWx0YV91cCA9
IGN1cnJlbnRbInVwIl0gLSBvbGRfdXAgaWYgY3VycmVudFsidXAiXSA+PSBvbGRfdXAgZWxzZSBj
dXJyZW50WyJ1cCJdCiAgICAgICAgZGVsdGFfZG93biA9IGN1cnJlbnRbImRvd24iXSAtIG9sZF9k
b3duIGlmIGN1cnJlbnRbImRvd24iXSA+PSBvbGRfZG93biBlbHNlIGN1cnJlbnRbImRvd24iXQog
ICAgICAgIGlmIGRlbHRhX3VwID09IDAgYW5kIGRlbHRhX2Rvd24gPT0gMCBhbmQgY3VycmVudFsi
dXAiXSA9PSBvbGRfdXAgYW5kIGN1cnJlbnRbImRvd24iXSA9PSBvbGRfZG93bjoKICAgICAgICAg
ICAgY29udGludWUKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIlVQREFURSB1
c2VycyBTRVQgdXBsb2FkX2J5dGVzPXVwbG9hZF9ieXRlcys/LCBkb3dubG9hZF9ieXRlcz1kb3du
bG9hZF9ieXRlcys/LAogICAgICAgICAgICAgICBsYXN0X3VwbG9hZF9jb3VudGVyPT8sIGxhc3Rf
ZG93bmxvYWRfY291bnRlcj0/LCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIiIiwKICAgICAgICAg
ICAgKGRlbHRhX3VwLCBkZWx0YV9kb3duLCBjdXJyZW50WyJ1cCJdLCBjdXJyZW50WyJkb3duIl0s
IG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAgICApCiAgICAgICAgaWYgZGVsdGFfdXAgPiAw
IG9yIGRlbHRhX2Rvd24gPiAwOgogICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAg
ICAgICAiIiJJTlNFUlQgSU5UTyBkYWlseV91c2FnZShkYXksIHVzZXJfaWQsIHVwbG9hZF9ieXRl
cywgZG93bmxvYWRfYnl0ZXMpCiAgICAgICAgICAgICAgICAgICBWQUxVRVMgKD8sID8sID8sID8p
CiAgICAgICAgICAgICAgICAgICBPTiBDT05GTElDVChkYXksIHVzZXJfaWQpIERPIFVQREFURSBT
RVQKICAgICAgICAgICAgICAgICAgICAgICB1cGxvYWRfYnl0ZXMgPSB1cGxvYWRfYnl0ZXMgKyBl
eGNsdWRlZC51cGxvYWRfYnl0ZXMsCiAgICAgICAgICAgICAgICAgICAgICAgZG93bmxvYWRfYnl0
ZXMgPSBkb3dubG9hZF9ieXRlcyArIGV4Y2x1ZGVkLmRvd25sb2FkX2J5dGVzIiIiLAogICAgICAg
ICAgICAgICAgKHRvZGF5X2NuLCByb3dbImlkIl0sIGRlbHRhX3VwLCBkZWx0YV9kb3duKSwKICAg
ICAgICAgICAgKQogICAgICAgIHdyb3RlX3VzYWdlID0gVHJ1ZQogICAgaWYgd3JvdGVfdXNhZ2U6
CiAgICAgICAgY29ubi5jb21taXQoKQogICAgaWYgZW5mb3JjZV9wb2xpY3k6CiAgICAgICAgY3V0
b2ZmX2RheSA9ICgKICAgICAgICAgICAgZHQuZGF0ZS5mcm9taXNvZm9ybWF0KHRvZGF5X2NuKSAt
IGR0LnRpbWVkZWx0YShkYXlzPURBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTKQogICAgICAgICku
aXNvZm9ybWF0KCkKICAgICAgICBwcnVuZWQgPSBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGRh
aWx5X3VzYWdlIFdIRVJFIGRheSA8ID8iLCAoY3V0b2ZmX2RheSwpKQogICAgICAgIGlmIHBydW5l
ZC5yb3djb3VudCA+IDA6CiAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICBleHBlY3Rl
ZCA9IHsocm93WyJpZCJdLCBkaXJlY3Rpb24pIGZvciByb3cgaW4gdXNlcnMgZm9yIGRpcmVjdGlv
biBpbiAoInVwIiwgImRvd24iKX0KICAgICAgICBpZiBub3QgZXhwZWN0ZWQuaXNzdWJzZXQoc2Vl
bik6CiAgICAgICAgICAgIGZvciByb3cgaW4gdXNlcnM6CiAgICAgICAgICAgICAgICBmb3IgcG9y
dCBpbiB1c2VyX3BvcnRzKHJvdyk6CiAgICAgICAgICAgICAgICAgICAgZmlyZXdhbGxfb3Blbihw
b3J0KQogICAgICAgICAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgICAgICAgICAgc3lu
Y190dWljX3RjX2xpbWl0cyhjb25uKQogICAgICAgIHBvbGljeV9jaGFuZ2VkLCBwb2xpY3lfcmVt
b3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgIGlmIHBvbGlj
eV9jaGFuZ2VkOgogICAgICAgICAgICBzdGF0ZV9jaGFuZ2VkID0gVHJ1ZQogICAgICAgICAgICBy
ZW1vdmVkX3BvcnRzLmV4dGVuZChwb2xpY3lfcmVtb3ZlZF9wb3J0cykKICAgIGlmIHN0YXRlX2No
YW5nZWQ6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRf
cG9ydHMgb3IgTm9uZSkKICAgIGVsaWYgcmVuZGVyIGFuZCBhbGxfdXNlcnMoY29ubik6CiAgICAg
ICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKCgpfcmVsb2FkX2xvY2FsID0gdGhyZWFkaW5n
LmxvY2FsKCkKX3JlbG9hZF90aW1lcl9sb2NrID0gdGhyZWFkaW5nLkxvY2soKQpfcmVsb2FkX3Rp
bWVyOiB0aHJlYWRpbmcuVGltZXIgfCBOb25lID0gTm9uZQoKCmRlZiByZWxvYWRfc2luZ19ib3go
KSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGlmIGNvbW1hbmRf
ZXhpc3RzKCJzeXN0ZW1jdGwiKToKICAgICAgICByZXN1bHQgPSBydW4oWyJzeXN0ZW1jdGwiLCAi
cmVsb2FkIiwgInNpbmctYm94Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIGlmIHJlc3VsdC5yZXR1
cm5jb2RlICE9IDA6CiAgICAgICAgICAgIHJ1bihbInN5c3RlbWN0bCIsICJyZXN0YXJ0IiwgInNp
bmctYm94Il0pCiAgICBlbHNlOgogICAgICAgIHJlc3VsdCA9IHJ1bihbInJjLXNlcnZpY2UiLCAi
c2luZy1ib3giLCAicmVsb2FkIl0sIGNoZWNrPUZhbHNlKQogICAgICAgIGlmIHJlc3VsdC5yZXR1
cm5jb2RlICE9IDA6CiAgICAgICAgICAgIHJ1bihbInJjLXNlcnZpY2UiLCAic2luZy1ib3giLCAi
cmVzdGFydCJdKQoKCmRlZiBzY2hlZHVsZV9kZWZlcnJlZF9zaW5nX2JveF9yZWxvYWQoZGVsYXlf
c2Vjb25kczogZmxvYXQgPSAwLjM1KSAtPiBOb25lOgogICAgIiIiUmVsb2FkIHNpbmctYm94IHNo
b3J0bHkgYWZ0ZXIgSFRUUCByZXNwb25zZSBmaW5pc2hlcyBmbHVzaGluZy4KCiAgICBXaGVuIGFu
IGFkbWluaXN0cmF0b3IgYWNjZXNzZXMgdGhlIHdlYiBjb25zb2xlIHRocm91Z2ggdGhlIFZQUydz
IG93biBwcm94eSwKICAgIHJlbG9hZGluZyBzaW5nLWJveCBzeW5jaHJvbm91c2x5IGluc2lkZSBh
IHdyaXRlIGhhbmRsZXIgZHJvcHMgdGhlIGluLWZsaWdodAogICAgSFRUUCByZXNwb25zZSBhbmQg
Y2F1c2VzIHRoZSBicm93c2VyL3Byb3h5IHRvIHRyYW5zcGFyZW50bHkgcmVwbGF5IFBPU1QvREVM
RVRFCiAgICByZXF1ZXN0cyAobWFuaWZlc3RpbmcgYXMgc3B1cmlvdXMgNDA5LzQwNCBlcnJvcnMp
LgogICAgIiIiCiAgICBnbG9iYWwgX3JlbG9hZF90aW1lcgogICAgaWYgRFJZX1JVTjoKICAgICAg
ICByZXR1cm4KCiAgICBkZWYgX3J1bl9yZWxvYWQoKSAtPiBOb25lOgogICAgICAgIGdsb2JhbCBf
cmVsb2FkX3RpbWVyCiAgICAgICAgd2l0aCBfcmVsb2FkX3RpbWVyX2xvY2s6CiAgICAgICAgICAg
IF9yZWxvYWRfdGltZXIgPSBOb25lCiAgICAgICAgdHJ5OgogICAgICAgICAgICB3aXRoIHByb2Nl
c3NfbG9jaygpOgogICAgICAgICAgICAgICAgcmVsb2FkX3NpbmdfYm94KCkKICAgICAgICBleGNl
cHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCgogICAgd2l0aCBfcmVsb2FkX3RpbWVyX2xv
Y2s6CiAgICAgICAgaWYgX3JlbG9hZF90aW1lciBpcyBub3QgTm9uZToKICAgICAgICAgICAgX3Jl
bG9hZF90aW1lci5jYW5jZWwoKQogICAgICAgIHRpbWVyID0gdGhyZWFkaW5nLlRpbWVyKGRlbGF5
X3NlY29uZHMsIF9ydW5fcmVsb2FkKQogICAgICAgIHRpbWVyLmRhZW1vbiA9IFRydWUKICAgICAg
ICBfcmVsb2FkX3RpbWVyID0gdGltZXIKICAgICAgICB0aW1lci5zdGFydCgpCgoKZGVmIHZhbGlk
YXRlX2FuZF9yZWxvYWQoKSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4K
ICAgIHJlc3VsdCA9IHJ1bihbc3RyKFNJTkdfQk9YKSwgImNoZWNrIiwgIi1DIiwgc3RyKENPTkZf
RElSKV0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICBpZiByZXN1bHQucmV0dXJuY29k
ZSAhPSAwOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmInNpbmctYm94IOmFjee9ruajgOaf
peWksei0pe+8mlxue3Jlc3VsdC5zdGRlcnIuc3RyaXAoKX0iKQogICAgaWYgZ2V0YXR0cihfcmVs
b2FkX2xvY2FsLCAiZGVmZXIiLCBGYWxzZSk6CiAgICAgICAgX3JlbG9hZF9sb2NhbC5wZW5kaW5n
ID0gVHJ1ZQogICAgICAgIHJldHVybgogICAgcmVsb2FkX3NpbmdfYm94KCkKCgpkZWYgYXBwbHlf
cnVudGltZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJlbW92ZWRfcG9ydHM6IGxpc3RbaW50
XSB8IE5vbmUgPSBOb25lKSAtPiBOb25lOgogICAgZW5zdXJlX3R1aWNfcG9ydHMoY29ubikKICAg
IHJlbmRlcl9pbmJvdW5kcyhjb25uKQogICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAg
IHZhbGlkYXRlX2FuZF9yZWxvYWQoKQogICAgZm9yIHBvcnQgaW4gcmVtb3ZlZF9wb3J0cyBvciBb
XToKICAgICAgICBmaXJld2FsbF9jbG9zZShwb3J0KQogICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNl
cnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAg
ICBmaXJld2FsbF9vcGVuKHBvcnQpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHN5
bmNfdHVpY190Y19saW1pdHMoY29ubikKCgpkZWYgZ2V0X3VzZXIoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCB1c2VybmFtZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgIHJvdyA9IGNvbm4uZXhl
Y3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkp
LmZldGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cihmIueUqOaIt+S4jeWtmOWcqO+8mnt1c2VybmFtZX0iKQogICAgcmV0dXJuIHJvdwoKCmRlZiB1
c2VyX2xpbmsocm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlw
dGlvbl9iYXNlX3VybCgpfS91c2VyL3tyb3dbJ3Rva2VuJ119L2NsYXNoLWNhbXB1cy1mcmVlIgoK
CkFETUlOX0xPR0lOX1RUTF9TRUNPTkRTID0gMzAwCkFETUlOX1NFU1NJT05fVFRMX1NFQ09ORFMg
PSAzMCAqIDg2NDAwCkFETUlOX1NFU1NJT05fQ09PS0lFID0gInNiX2FkbWluX3Nlc3Npb24iCgoK
ZGVmIGFkbWluX3BhZ2VfbGluayhfcm93OiBzcWxpdGUzLlJvdyB8IE5vbmUgPSBOb25lKSAtPiBz
dHI6CiAgICByZXR1cm4gZiJ7c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCl9L2FkbWluIgoKCmRlZiBj
cmVhdGVfYWRtaW5fbG9naW5fdG9rZW4oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0dGxfc2Vj
b25kczogaW50ID0gQURNSU5fTE9HSU5fVFRMX1NFQ09ORFMpIC0+IHN0cjoKICAgIG5vd190cyA9
IGludCh0aW1lLnRpbWUoKSkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9n
aW5fdG9rZW5zIFdIRVJFIGV4cGlyZXNfYXQgPD0gPyIsIChub3dfdHMsKSkKICAgIHRva2VuID0g
c2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJ
TlRPIGFkbWluX2xvZ2luX3Rva2Vucyh0b2tlbiwgZXhwaXJlc19hdCwgY3JlYXRlZF9hdCkgVkFM
VUVTICg/LCA/LCA/KSIsCiAgICAgICAgKHRva2VuLCBub3dfdHMgKyB0dGxfc2Vjb25kcywgbm93
X2lzbygpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiB0b2tlbgoKCmRlZiBj
b25zdW1lX2FkbWluX2xvZ2luX3Rva2VuKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9rZW46
IHN0cikgLT4gc3RyIHwgTm9uZToKICAgIGlmIG5vdCBUT0tFTl9SRS5mdWxsbWF0Y2godG9rZW4p
OgogICAgICAgIHJldHVybiBOb25lCiAgICBub3dfdHMgPSBpbnQodGltZS50aW1lKCkpCiAgICBj
b25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSBleHBpcmVz
X2F0IDw9ID8iLCAobm93X3RzLCkpCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWlu
X3Nlc3Npb25zIFdIRVJFIGV4cGlyZXNfYXQgPD0gPyIsIChub3dfdHMsKSkKICAgIHJvdyA9IGNv
bm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHRva2VuIEZST00gYWRtaW5fbG9naW5fdG9rZW5z
IFdIRVJFIHRva2VuPT8gQU5EIGV4cGlyZXNfYXQgPiA/IiwKICAgICAgICAodG9rZW4sIG5vd190
cyksCiAgICApLmZldGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgIGNvbm4uY29t
bWl0KCkKICAgICAgICByZXR1cm4gTm9uZQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBh
ZG1pbl9sb2dpbl90b2tlbnMgV0hFUkUgdG9rZW49PyIsICh0b2tlbiwpKQogICAgc2Vzc2lvbl9p
ZCA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNF
UlQgSU5UTyBhZG1pbl9zZXNzaW9ucyhzZXNzaW9uX2lkLCBleHBpcmVzX2F0LCBjcmVhdGVkX2F0
KSBWQUxVRVMgKD8sID8sID8pIiwKICAgICAgICAoc2Vzc2lvbl9pZCwgbm93X3RzICsgQURNSU5f
U0VTU0lPTl9UVExfU0VDT05EUywgbm93X2lzbygpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkK
ICAgIHJldHVybiBzZXNzaW9uX2lkCgoKZGVmIGlzX3ZhbGlkX2FkbWluX3Nlc3Npb24oY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCBzZXNzaW9uX2lkOiBzdHIpIC0+IGJvb2w6CiAgICBpZiBub3Qg
c2Vzc2lvbl9pZCBvciBub3QgVE9LRU5fUkUuZnVsbG1hdGNoKHNlc3Npb25faWQpOgogICAgICAg
IHJldHVybiBGYWxzZQogICAgbm93X3RzID0gaW50KHRpbWUudGltZSgpKQogICAgcm93ID0gY29u
bi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgMSBGUk9NIGFkbWluX3Nlc3Npb25zIFdIRVJFIHNl
c3Npb25faWQ9PyBBTkQgZXhwaXJlc19hdCA+ID8iLAogICAgICAgIChzZXNzaW9uX2lkLCBub3df
dHMpLAogICAgKS5mZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlzIG5vdCBOb25lCgoKZGVmIHJl
dm9rZV9hZG1pbl9zZXNzaW9uKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgc2Vzc2lvbl9pZDog
c3RyKSAtPiBOb25lOgogICAgaWYgc2Vzc2lvbl9pZCBhbmQgVE9LRU5fUkUuZnVsbG1hdGNoKHNl
c3Npb25faWQpOgogICAgICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fc2Vzc2lv
bnMgV0hFUkUgc2Vzc2lvbl9pZD0/IiwgKHNlc3Npb25faWQsKSkKICAgICAgICBjb25uLmNvbW1p
dCgpCgoKZGVmIGFkbWluX2xvZ2luX2xpbmsoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBz
dHI6CiAgICB0b2tlbiA9IGNyZWF0ZV9hZG1pbl9sb2dpbl90b2tlbihjb25uKQogICAgcmV0dXJu
IGYie3N1YnNjcmlwdGlvbl9iYXNlX3VybCgpfS9hZG1pbi9sb2dpbi97dG9rZW59IgoKCmRlZiBj
bWRfbG9naW5fdXJsKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5h
bWVzcGFjZSkgLT4gTm9uZToKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHVzZXJuYW1l
IEZST00gdXNlcnMgV0hFUkUgaXNfYWRtaW49MSBPUkRFUiBCWSBpZCBMSU1JVCAxIikuZmV0Y2hv
bmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLlsJrm
nKrliJvlu7rnrqHnkIblkZjotKblj7fvvIzor7flhYjov5DooYwgc2ItdXNlciBhZGQgYWRtaW4g
MOOAgiIpCiAgICBsb2dpbl91cmwgPSBhZG1pbl9sb2dpbl9saW5rKGNvbm4pCiAgICBwcmludChm
IuS4gOasoeaAp+eZu+W9lemTvuaOpe+8iDUg5YiG6ZKf5YaF5pyJ5pWI77yM54K55Ye75LiA5qyh
5Y2z5L2c5bqf77yJ77yae2xvZ2luX3VybH0iKQogICAgcHJpbnQoZiLnmbvlvZXmiJDlip/lkI7l
m7rlrprorr/pl67lnLDlnYDvvIgzMCDlpKnlhY3lr4bvvInvvJp7YWRtaW5fcGFnZV9saW5rKCl9
IikKCgpkZWYgY21kX2luaXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFy
c2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgZmluZF9iYXNlX2h5Ml9jb25maWcoKQogICAgYmFz
ZV9wcm94eV9saW5lcygpCiAgICBzdWJzY3JpcHRpb25fYmFzZV91cmwoKQogICAgZW5zdXJlX3R1
aWNfcG9ydHMoY29ubikKICAgIGxvY2tfYmFzZV9oeTJfaW5ib3VuZCgpCiAgICBsb2NrX2Jhc2Vf
dHVpY19pbmJvdW5kKCkKICAgIGlmIG5vdCBEUllfUlVOIGFuZCBub3QgY29tbWFuZF9leGlzdHMo
ImlwdGFibGVzLXNhdmUiKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBp
cHRhYmxlcy1zYXZl77yM5peg5rOV6L+b6KGM5oyJ55So5oi35rWB6YeP57uf6K6h44CCIikKICAg
IFVTRVJTX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvcy5jaG1v
ZChVU0VSU19ESVIsIDBvNzAwKQogICAgaWYgYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRl
cl9pbmJvdW5kcyhjb25uKQogICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICBm
b3Igcm93IGluIGFjdGl2ZV91c2Vycyhjb25uKToKICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3Bv
cnRzKHJvdyk6CiAgICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgIHN5bmNfY291bnRl
cl9ydWxlcyhjb25uKQogICAgc3luY190dWljX3RjX2xpbWl0cyhjb25uKQogICAgdmFsaWRhdGVf
YW5kX3JlbG9hZCgpCiAgICBwcmludChmIuWkmueUqOaIt+aVsOaNruW6k+W3suWwsee7qu+8mntE
Ql9QQVRIfSIpCgoKZGVmIGNtZF9hZGQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBh
cmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1h
dGNoKGFyZ3MudXNlcm5hbWUpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi55So5oi35ZCN
5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X44CB5LiL5YiS57q/5ZKM6L+e5a2X56ym77yM6ZW/
5bqmIDEtMzLjgIIiKQogICAgY29sbGVjdF91c2FnZShjb25uKQogICAgaXNfYWRtaW4gPSAxIGlm
IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIENPVU5UKCopIEZST00gdXNlcnMiKS5mZXRjaG9uZSgpWzBd
ID09IDAgZWxzZSAwCiAgICBub3RlID0gcGFyc2Vfbm90ZShnZXRhdHRyKGFyZ3MsICJub3RlIiwg
IiIpKQogICAgZXhwaXJlc19hdCA9ICIiIGlmIGlzX2FkbWluIGVsc2UgcGFyc2VfZXhwaXJlc19h
dChnZXRhdHRyKGFyZ3MsICJleHBpcmVzX2F0IiwgIiIpKQogICAgc3ViX21vZGUgPSBwYXJzZV9z
dWJfbW9kZShnZXRhdHRyKGFyZ3MsICJzdWJfbW9kZSIsICJjYW1wdXMiKSkKICAgIGFzc2lnbmVk
X2lwcyA9IHBhcnNlX2Fzc2lnbmVkX2lwcygKICAgICAgICBnZXRhdHRyKGFyZ3MsICJhc3NpZ25l
ZF9pcHMiLCBbXSksCiAgICAgICAgdmFsaWRhdGVfYXZhaWxhYmxlPWJvb2woZ2V0YXR0cihhcmdz
LCAidmFsaWRhdGVfYXNzaWduZWRfaXBzIiwgRmFsc2UpKSwKICAgICkKICAgIGRvd25fbWJwcyA9
IHBhcnNlX3NwZWVkX21icHMoZ2V0YXR0cihhcmdzLCAiZG93bl9tYnBzIiwgMCksICLkuIvovb3k
uIrpmZAiKQogICAgdXBfbWJwcyA9IHBhcnNlX3NwZWVkX21icHMoZ2V0YXR0cihhcmdzLCAidXBf
bWJwcyIsIDApLCAi5LiK5Lyg5LiK6ZmQIikKICAgIGVuYWJsZWQgPSAwIGlmIChub3QgaXNfYWRt
aW4gYW5kIGV4cGlyZXNfYXQgYW5kIHRvZGF5X2NuX3N0cigpID4gZXhwaXJlc19hdCkgZWxzZSAx
CiAgICBkaXNhYmxlZF9yZWFzb24gPSAiZXhwaXJlZCIgaWYgZW5hYmxlZCA9PSAwIGVsc2UgIiIK
ICAgIHN0YW1wID0gbm93X2lzbygpCiAgICB0cnk6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAg
ICAgICAgICAiIiJJTlNFUlQgSU5UTyB1c2VycwogICAgICAgICAgICAgICAodXNlcm5hbWUsaXNf
YWRtaW4sdG9rZW4scGFzc3dvcmQscG9ydCxxdW90YV9ieXRlcyxlbmFibGVkLGRpc2FibGVkX3Jl
YXNvbiwKICAgICAgICAgICAgICAgIG5vdGUsZXhwaXJlc19hdCxzdWJfbW9kZSxhc3NpZ25lZF9p
cHMsZG93bl9tYnBzLHVwX21icHMsY3JlYXRlZF9hdCx1cGRhdGVkX2F0KQogICAgICAgICAgICAg
ICBWQUxVRVMgKD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8pIiIiLAogICAgICAgICAg
ICAoCiAgICAgICAgICAgICAgICBhcmdzLnVzZXJuYW1lLAogICAgICAgICAgICAgICAgaXNfYWRt
aW4sCiAgICAgICAgICAgICAgICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAgICAg
ICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAgICAgICBhbGxvY2F0ZV9wb3J0KGNv
bm4pLAogICAgICAgICAgICAgICAgcGFyc2VfcXVvdGFfZ2IoYXJncy5xdW90YV9nYiksCiAgICAg
ICAgICAgICAgICBlbmFibGVkLAogICAgICAgICAgICAgICAgZGlzYWJsZWRfcmVhc29uLAogICAg
ICAgICAgICAgICAgbm90ZSwKICAgICAgICAgICAgICAgIGV4cGlyZXNfYXQsCiAgICAgICAgICAg
ICAgICBzdWJfbW9kZSwKICAgICAgICAgICAgICAgIGpzb24uZHVtcHMoYXNzaWduZWRfaXBzLCBz
ZXBhcmF0b3JzPSgiLCIsICI6IikpLAogICAgICAgICAgICAgICAgZG93bl9tYnBzLAogICAgICAg
ICAgICAgICAgdXBfbWJwcywKICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAgICAgICAg
c3RhbXAsCiAgICAgICAgICAgICksCiAgICAgICAgKQogICAgICAgIGNvbm4uY29tbWl0KCkKICAg
IGV4Y2VwdCBzcWxpdGUzLkludGVncml0eUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoZiLnlKjmiLflt7LlrZjlnKjmiJbpmo/mnLrlh63mja7lj5HnlJ/lhrLnqoHvvJp7
YXJncy51c2VybmFtZX0iKSBmcm9tIGV4YwogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcm93
ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIHByaW50KGYi55So5oi377yae3Jv
d1sndXNlcm5hbWUnXX0gKHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn5pmu
6YCa55So5oi3J30pIikKICAgIHByaW50KGYiSHlzdGVyaWEyIOerr+WPo++8mntyb3dbJ3BvcnQn
XX0vdWRwIikKICAgIGlmIHJvd1sidHVpY19wb3J0Il06CiAgICAgICAgcHJpbnQoZiJUVUlDIOer
r+WPo++8mntyb3dbJ3R1aWNfcG9ydCddfS91ZHAiKQogICAgICAgIHByaW50KGYiVFVJQyBVVUlE
77yae3R1aWNfdXVpZChyb3cpfSIpCiAgICBwcmludChmIuWNj+iuruWvhuegge+8mntyb3dbJ3Bh
c3N3b3JkJ119IikKICAgIHByaW50KGYi6aKd5bqm77yaeyfkuI3pmZDph48nIGlmIHJvd1sncXVv
dGFfYnl0ZXMnXSA9PSAwIGVsc2UgZm10X2diKHJvd1sncXVvdGFfYnl0ZXMnXSl9IikKICAgIHBy
aW50KGYi6K6i6ZiF77yae3VzZXJfbGluayhyb3cpfSIpCiAgICBpZiByb3dbImlzX2FkbWluIl06
CiAgICAgICAgcHJpbnQoZiLnrqHnkIbnvZHpobXvvIgzMOWkqeWFjeWvhuWbuuWumuWcsOWdgO+8
ie+8mnthZG1pbl9wYWdlX2xpbmsocm93KX0iKQogICAgICAgIHByaW50KGYi6aaW5qyh5LiA5qyh
5oCn55m75b2V6ZO+5o6l77yINeWIhumSn+acieaViO+8ie+8mnthZG1pbl9sb2dpbl9saW5rKGNv
bm4pfSIpCgoKZGVmIHByaW50X3VzZXIocm93OiBzcWxpdGUzLlJvdywgKiwgaW5jbHVkZV9zZWNy
ZXQ6IGJvb2wgPSBGYWxzZSkgLT4gTm9uZToKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJd
ICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBxdW90YSA9ICLkuI3pmZDph48iIGlmIHJvd1si
cXVvdGFfYnl0ZXMiXSA9PSAwIGVsc2UgZm10X2diKHJvd1sicXVvdGFfYnl0ZXMiXSkKICAgIHJl
bWFpbmluZyA9ICLkuI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwIGVsc2UgZm10
X2diKG1heChyb3dbInF1b3RhX2J5dGVzIl0gLSB1c2VkLCAwKSkKICAgIHN0YXRlID0gIuWQr+eU
qCIKICAgIGlmIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICBzdGF0ZSA9ICLlgZznlKgiCiAg
ICBlbGlmIHJvd1sicXVvdGFfYnl0ZXMiXSBhbmQgdXNlZCA+PSByb3dbInF1b3RhX2J5dGVzIl06
CiAgICAgICAgc3RhdGUgPSAi5bey6LaF6aKd77yI5LuF5o+Q56S677yJIgogICAgcHJvdG9jb2xf
cG9ydHMgPSBmIkh5c3RlcmlhMiB7cm93Wydwb3J0J119IgogICAgaWYgcm93WyJ0dWljX3BvcnQi
XSBhbmQgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAgICAgICAgcHJvdG9j
b2xfcG9ydHMgKz0gZiIgLyBUVUlDIHtyb3dbJ3R1aWNfcG9ydCddfSIKICAgIHByaW50KAogICAg
ICAgIGYie3Jvd1snaWQnXTo+M30gIHtyb3dbJ3VzZXJuYW1lJ106PDE2fSAgeyfnrqHnkIblkZgn
IGlmIHJvd1snaXNfYWRtaW4nXSBlbHNlICfnlKjmiLcnOjw0fSAgIgogICAgICAgIGYie3N0YXRl
OjwxMn0gIOerr+WPoyB7cHJvdG9jb2xfcG9ydHN9ICDkuIrkvKAge2ZtdF9nYihyb3dbJ3VwbG9h
ZF9ieXRlcyddKX0gICIKICAgICAgICBmIuS4i+i9vSB7Zm10X2diKHJvd1snZG93bmxvYWRfYnl0
ZXMnXSl9ICDlt7LnlKgge2ZtdF9nYih1c2VkKX0gIOWPr+eUqCB7cmVtYWluaW5nfSAg6ZmQ6aKd
IHtxdW90YX0iCiAgICApCiAgICBpZiBpbmNsdWRlX3NlY3JldDoKICAgICAgICBwcmludChmIiAg
ICAg5Y2P6K6u5a+G56CB77yae3Jvd1sncGFzc3dvcmQnXX0iKQogICAgICAgIGlmIHJvd1sidHVp
Y19wb3J0Il0gYW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lOgogICAgICAg
ICAgICBwcmludChmIiAgICAgVFVJQyBVVUlE77yae3R1aWNfdXVpZChyb3cpfSIpCiAgICAgICAg
cHJpbnQoZiIgICAgIOiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAgICAgIGlmIHJvd1si
aXNfYWRtaW4iXToKICAgICAgICAgICAgcHJpbnQoZiIgICAgIOeuoeeQhue9kemhte+8iDMw5aSp
5YWN5a+G5Zu65a6a5Zyw5Z2A77yJ77yae2FkbWluX3BhZ2VfbGluayhyb3cpfSIpCiAgICAgICAg
ICAgIHByaW50KCIgICAgIOiOt+WPluS4gOasoeaAp+eZu+W9lemTvuaOpe+8mnNiLXVzZXIgbG9n
aW4tdXJsIikKCgpkZWYgY21kX2xpc3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczog
YXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uKQogICAg
cm93cyA9IGFsbF91c2Vycyhjb25uKQogICAgaWYgbm90IHJvd3M6CiAgICAgICAgcHJpbnQoIui/
mOayoeacieeUqOaIt+OAguesrOS4gOS4quWIm+W7uueahOeUqOaIt+WwhuaIkOS4uueuoeeQhuWR
mOOAgiIpCiAgICAgICAgcmV0dXJuCiAgICBmb3Igcm93IGluIHJvd3M6CiAgICAgICAgcHJpbnRf
dXNlcihyb3cpCiAgICB0b3RhbF91cCA9IHN1bShyb3dbInVwbG9hZF9ieXRlcyJdIGZvciByb3cg
aW4gcm93cykKICAgIHRvdGFsX2Rvd24gPSBzdW0ocm93WyJkb3dubG9hZF9ieXRlcyJdIGZvciBy
b3cgaW4gcm93cykKICAgIHByaW50KGYi5oC76K6h77ya55So5oi3IHtsZW4ocm93cyl977yM5LiK
5LygIHtmbXRfZ2IodG90YWxfdXApfe+8jOS4i+i9vSB7Zm10X2diKHRvdGFsX2Rvd24pfe+8jOW3
sueUqCB7Zm10X2diKHRvdGFsX3VwICsgdG90YWxfZG93bil9IikKCgpkZWYgY21kX3Nob3coY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6
CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFy
Z3MudXNlcm5hbWUpLCBpbmNsdWRlX3NlY3JldD1UcnVlKQoKCmRlZiBjbWRfcXVvdGEoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAg
ICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNv
bm4sIGFyZ3MudXNlcm5hbWUpCiAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3F1b3RhX2diKGFyZ3Mu
cXVvdGFfZ2IpCiAgICBjb25uLmV4ZWN1dGUoIlVQREFURSB1c2VycyBTRVQgcXVvdGFfYnl0ZXM9
Pyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsIChxdW90YV9ieXRlcywgbm93X2lzbygpLCByb3db
ImlkIl0pKQogICAgY29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIGFy
Z3MudXNlcm5hbWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCk6CiAg
ICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBwb2xpY3lfY2hhbmdl
ZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgIGlm
IHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRf
cG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIHJl
bmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFy
Z3MudXNlcm5hbWUpKQoKCmRlZiBjbWRfcmVzZXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBh
cmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4s
IHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9
MCxkb3dubG9hZF9ieXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0
X2Rvd25sb2FkX2NvdW50ZXI9MCx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIiIiwKICAgICAgICAo
bm93X2lzbygpLCByb3dbImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgdXBkYXRl
ZCA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3Vz
ZXIoY29ubiwgdXBkYXRlZCk6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgZWxzZToK
ICAgICAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgICAgICByZW5kZXJfc3Vic2NyaXB0
aW9ucyhjb25uKQogICAgcHJpbnQoZiLlt7LmuIXpm7bnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOea
hOS4iuS8oOWSjOS4i+i9vee0r+iuoea1gemHj+OAgiIpCgoKZGVmIGNtZF90b2dnbGUoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsIGVuYWJsZWQ6IGJv
b2wpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJv
dyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICByZWFzb24gPSAiIiBpZiBlbmFi
bGVkIGVsc2UgIm1hbnVhbCIKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJz
IFNFVCBlbmFibGVkPT8sZGlzYWJsZWRfcmVhc29uPT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8i
LAogICAgICAgICgxIGlmIGVuYWJsZWQgZWxzZSAwLCByZWFzb24sIG5vd19pc28oKSwgcm93WyJp
ZCJdKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVt
b3ZlZF9wb3J0cz1Ob25lIGlmIGVuYWJsZWQgZWxzZSB1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9z
dGFsZV90dWljPVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3snsn
5ZCv55SoJyBpZiBlbmFibGVkIGVsc2UgJ+WBnOeUqCd944CCIikKCgpkZWYgY21kX2RlbGV0ZShj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9u
ZToKICAgIGlmIG5vdCBhcmdzLnllczoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIoOmZ
pOeUqOaIt+S8muS9v+WFtuWHreaNruWSjOiuoumYheWkseaViO+8m+ivt+i/veWKoCAtLXllcyDn
oa7orqTjgIIiKQogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cg
PSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgcm93WyJpc19hZG1pbiJdOgog
ICAgICAgIHN1Y2Nlc3NvciA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hF
UkUgaWQ8Pj8gT1JERVIgQlkgaWQgTElNSVQgMSIsIChyb3dbImlkIl0sKSkuZmV0Y2hvbmUoKQog
ICAgICAgIGlmIHN1Y2Nlc3NvciBpcyBub3QgTm9uZToKICAgICAgICAgICAgY29ubi5leGVjdXRl
KAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgaXNfYWRtaW49MSxleHBpcmVzX2F0
PScnLHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgIChub3dfaXNvKCks
IHN1Y2Nlc3NvclsiaWQiXSksCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRF
IEZST00gdXNlcnMgV0hFUkUgaWQ9PyIsIChyb3dbImlkIl0sKSkKICAgIGNvbm4uY29tbWl0KCkK
ICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz11c2VyX3BvcnRzKHJvdywgaW5j
bHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9
IOW3suWIoOmZpOOAgiIpCgoKZGVmIGNtZF9yb3RhdGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsIGZpZWxkOiBzdHIpIC0+IE5vbmU6CiAgICBjb2xs
ZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFy
Z3MudXNlcm5hbWUpCiAgICB2YWx1ZSA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5l
eGVjdXRlKGYiVVBEQVRFIHVzZXJzIFNFVCB7ZmllbGR9PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlk
PT8iLCAodmFsdWUsIG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAgIGNvbm4uY29tbWl0KCkKICAg
IGlmIGZpZWxkID09ICJwYXNzd29yZCI6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAg
ICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoQgSHlzdGVyaWEyL1RVSUMg5a+G
56CB5bey6L2u5o2i77yM5pen6IqC54K556uL5Y2z5aSx5pWI44CCIikKICAgIGVsc2U6CiAgICAg
ICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICBwcmludChmIueUqOaItyB7YXJn
cy51c2VybmFtZX0g55qE6K6i6ZiF5Luk54mM5bey6L2u5o2i77yM5pen6K6i6ZiFIFVSTCDnq4vl
jbPlpLHmlYjjgIIiKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1l
KSwgaW5jbHVkZV9zZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX2NvbGxlY3QoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVj
dF91c2FnZShjb25uKQoKCmRlZiBjbWRfcmVuZGVyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwg
X2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29u
biwgcmVuZGVyPUZhbHNlKQogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcHJpbnQoIueUqOaI
t+mFjee9ruOAgeiuoumYheOAgeerr+WPo+WSjOiuoeaVsOinhOWImeW3sumHjeaWsOeUn+aIkOOA
giIpCgoKZGVmIGNtZF9jbGVhbnVwKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFy
Z3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVy
PUZhbHNlKQogICAgZm9yIHJvdyBpbiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQg
aW4gdXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKToKICAgICAgICAgICAg
ZmlyZXdhbGxfY2xvc2UocG9ydCkKICAgIHJlbW92ZV9jb3VudGVyX3J1bGVzKCkKICAgIHJlbW92
ZV90dWljX3RjX2xpbWl0cygpCgoKZGVmIG1lYXN1cmVfc3BlZWRzKAogICAgcm93czogbGlzdFtz
cWxpdGUzLlJvd10sIG5vdzogZmxvYXQgfCBOb25lID0gTm9uZQopIC0+IHR1cGxlW2ludCB8IE5v
bmUsIGRpY3RbaW50LCBpbnQgfCBOb25lXV06CiAgICAiIiJCeXRlcyBwZXIgc2Vjb25kIG9mIHVw
bG9hZCBwbHVzIGRvd25sb2FkIHNpbmNlIHRoZSBwcmV2aW91cyBzYW1wbGUuIiIiCiAgICBnbG9i
YWwgX3NwZWVkX3NhbXBsZQogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMoKSBpZiBub3cgaXMg
Tm9uZSBlbHNlIG5vdwogICAgY3VycmVudCA9IHsKICAgICAgICBpbnQocm93WyJpZCJdKTogaW50
KHJvd1sidXBsb2FkX2J5dGVzIl0pICsgaW50KHJvd1siZG93bmxvYWRfYnl0ZXMiXSkgZm9yIHJv
dyBpbiByb3dzCiAgICB9CiAgICBwZXJfdXNlcjogZGljdFtpbnQsIGludCB8IE5vbmVdID0ge3Vz
ZXJfaWQ6IE5vbmUgZm9yIHVzZXJfaWQgaW4gY3VycmVudH0KICAgIHRvdGFsOiBpbnQgfCBOb25l
ID0gTm9uZQogICAgaWYgX3NwZWVkX3NhbXBsZSBpcyBub3QgTm9uZToKICAgICAgICBwcmV2aW91
c19hdCwgcHJldmlvdXMgPSBfc3BlZWRfc2FtcGxlCiAgICAgICAgZWxhcHNlZCA9IG1vbWVudCAt
IHByZXZpb3VzX2F0CiAgICAgICAgY29tbW9uID0gW3VzZXJfaWQgZm9yIHVzZXJfaWQgaW4gY3Vy
cmVudCBpZiB1c2VyX2lkIGluIHByZXZpb3VzXQogICAgICAgIGlmIGVsYXBzZWQgPj0gMC4yIGFu
ZCBjb21tb246CiAgICAgICAgICAgIGRlbHRhcyA9IFttYXgoMCwgY3VycmVudFt1c2VyX2lkXSAt
IHByZXZpb3VzW3VzZXJfaWRdKSBmb3IgdXNlcl9pZCBpbiBjb21tb25dCiAgICAgICAgICAgIHRv
dGFsID0gaW50KHN1bShkZWx0YXMpIC8gZWxhcHNlZCkKICAgICAgICAgICAgZm9yIHVzZXJfaWQs
IGRlbHRhIGluIHppcChjb21tb24sIGRlbHRhcyk6CiAgICAgICAgICAgICAgICBwZXJfdXNlclt1
c2VyX2lkXSA9IGludChkZWx0YSAvIGVsYXBzZWQpCiAgICBfc3BlZWRfc2FtcGxlID0gKG1vbWVu
dCwgY3VycmVudCkKICAgIHJldHVybiB0b3RhbCwgcGVyX3VzZXIKCgpkZWYgcmVhZF9zaW5nX2Jv
eF9zdGF0dXMoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIERSWV9SVU46CiAgICAgICAg
cmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogImRyeS1ydW4iLCAidXB0aW1lX3NlY29uZHMiOiBOb25l
LCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBpZiBub3QgY29tbWFuZF9leGlzdHMoInN5c3RlbWN0
bCIpOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1bmtub3duIiwgInVwdGltZV9z
ZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgcmVzdWx0ID0gcnVuKAogICAg
ICAgIFsKICAgICAgICAgICAgInN5c3RlbWN0bCIsCiAgICAgICAgICAgICJzaG93IiwKICAgICAg
ICAgICAgIi1wIiwKICAgICAgICAgICAgIkFjdGl2ZVN0YXRlIiwKICAgICAgICAgICAgIi1wIiwK
ICAgICAgICAgICAgIkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3RvbmljIiwKICAgICAgICAgICAg
InNpbmctYm94IiwKICAgICAgICBdLAogICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgIGNhcHR1
cmU9VHJ1ZSwKICAgICkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmV0
dXJuIHsiYWN0aXZlX3N0YXRlIjogInVua25vd24iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAi
YXZhaWxhYmxlIjogRmFsc2V9CiAgICBwcm9wczogZGljdFtzdHIsIHN0cl0gPSB7fQogICAgZm9y
IGxpbmUgaW4gcmVzdWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYgIj0iIGluIGxp
bmU6CiAgICAgICAgICAgIGssIHYgPSBsaW5lLnNwbGl0KCI9IiwgMSkKICAgICAgICAgICAgcHJv
cHNbay5zdHJpcCgpXSA9IHYuc3RyaXAoKQogICAgYWN0aXZlX3N0YXRlID0gcHJvcHMuZ2V0KCJB
Y3RpdmVTdGF0ZSIsICJ1bmtub3duIikgb3IgInVua25vd24iCiAgICB1cHRpbWVfc2Vjb25kczog
aW50IHwgTm9uZSA9IE5vbmUKICAgIHRyeToKICAgICAgICBlbnRlcl9tb25vX3VzID0gaW50KHBy
b3BzLmdldCgiQWN0aXZlRW50ZXJUaW1lc3RhbXBNb25vdG9uaWMiLCAiMCIpIG9yICIwIikKICAg
IGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIGVudGVyX21vbm9fdXMgPSAwCiAgICBpZiBhY3Rp
dmVfc3RhdGUgPT0gImFjdGl2ZSIgYW5kIGVudGVyX21vbm9fdXMgPiAwOgogICAgICAgIHVwdGlt
ZV9zZWNvbmRzID0gbWF4KDAsIGludCh0aW1lLm1vbm90b25pYygpIC0gZW50ZXJfbW9ub191cyAv
IDFfMDAwXzAwMCkpCiAgICByZXR1cm4gewogICAgICAgICJhY3RpdmVfc3RhdGUiOiBhY3RpdmVf
c3RhdGUsCiAgICAgICAgInVwdGltZV9zZWNvbmRzIjogdXB0aW1lX3NlY29uZHMsCiAgICAgICAg
ImF2YWlsYWJsZSI6IFRydWUsCiAgICB9CgoKZGVmIHJlYWRfY3B1X3BlcmNlbnQoKSAtPiBmbG9h
dCB8IE5vbmU6CiAgICBnbG9iYWwgX2NwdV9zYW1wbGUKICAgIHRyeToKICAgICAgICB3aXRoIG9w
ZW4oIi9wcm9jL3N0YXQiLCBlbmNvZGluZz0idXRmLTgiKSBhcyBmaDoKICAgICAgICAgICAgZmly
c3RfbGluZSA9IGZoLnJlYWRsaW5lKCkKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVy
biBOb25lCiAgICBwYXJ0cyA9IGZpcnN0X2xpbmUuc3BsaXQoKQogICAgaWYgbGVuKHBhcnRzKSA8
IDUgb3IgcGFydHNbMF0gIT0gImNwdSI6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHRyeToKICAg
ICAgICBmaWVsZHMgPSBbaW50KHgpIGZvciB4IGluIHBhcnRzWzE6XV0KICAgIGV4Y2VwdCBWYWx1
ZUVycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBpZGxlID0gZmllbGRzWzNdICsgKGZpZWxk
c1s0XSBpZiBsZW4oZmllbGRzKSA+IDQgZWxzZSAwKQogICAgdG90YWwgPSBzdW0oZmllbGRzKQog
ICAgaWYgX2NwdV9zYW1wbGUgaXMgTm9uZToKICAgICAgICBfY3B1X3NhbXBsZSA9IChpZGxlLCB0
b3RhbCkKICAgICAgICByZXR1cm4gTm9uZQogICAgcHJldl9pZGxlLCBwcmV2X3RvdGFsID0gX2Nw
dV9zYW1wbGUKICAgIF9jcHVfc2FtcGxlID0gKGlkbGUsIHRvdGFsKQogICAgdG90YWxfZGVsdGEg
PSB0b3RhbCAtIHByZXZfdG90YWwKICAgIGlkbGVfZGVsdGEgPSBpZGxlIC0gcHJldl9pZGxlCiAg
ICBpZiB0b3RhbF9kZWx0YSA8PSAwOgogICAgICAgIHJldHVybiBOb25lCiAgICBwY3QgPSBtYXgo
MC4wLCBtaW4oMTAwLjAsICgxLjAgLSBpZGxlX2RlbHRhIC8gdG90YWxfZGVsdGEpICogMTAwLjAp
KQogICAgcmV0dXJuIHJvdW5kKHBjdCwgMSkKCgpkZWYgcmVhZF9tZW1vcnlfaW5mbygpIC0+IGRp
Y3Rbc3RyLCBvYmplY3RdIHwgTm9uZToKICAgIHRyeToKICAgICAgICB0ZXh0ID0gUGF0aCgiL3By
b2MvbWVtaW5mbyIpLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKQogICAgZXhjZXB0IE9TRXJy
b3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHZhbHVlczogZGljdFtzdHIsIGludF0gPSB7fQog
ICAgZm9yIGxpbmUgaW4gdGV4dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYgIjoiIG5vdCBpbiBs
aW5lOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGtleSwgcmVzdCA9IGxpbmUuc3BsaXQo
IjoiLCAxKQogICAgICAgIHRva2VucyA9IHJlc3Quc3BsaXQoKQogICAgICAgIGlmIG5vdCB0b2tl
bnM6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICB2YWx1ZXNb
a2V5LnN0cmlwKCldID0gaW50KHRva2Vuc1swXSkgKiAxMDI0CiAgICAgICAgZXhjZXB0IFZhbHVl
RXJyb3I6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICB0b3RhbCA9IHZhbHVlcy5nZXQoIk1lbVRv
dGFsIikKICAgIGF2YWlsYWJsZSA9IHZhbHVlcy5nZXQoIk1lbUF2YWlsYWJsZSIpCiAgICBpZiBu
b3QgdG90YWwgb3IgYXZhaWxhYmxlIGlzIE5vbmUgb3IgdG90YWwgPD0gMDoKICAgICAgICByZXR1
cm4gTm9uZQogICAgdXNlZCA9IG1heCgwLCB0b3RhbCAtIGF2YWlsYWJsZSkKICAgIHJldHVybiB7
CiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2Vk
LAogICAgICAgICJhdmFpbGFibGVfYnl0ZXMiOiBhdmFpbGFibGUsCiAgICAgICAgInBlcmNlbnQi
OiByb3VuZCh1c2VkIC8gdG90YWwgKiAxMDAuMCwgMSksCiAgICB9CgoKZGVmIHJlYWRfZGlza19p
bmZvKCkgLT4gZGljdFtzdHIsIG9iamVjdF0gfCBOb25lOgogICAgdHJ5OgogICAgICAgIHVzYWdl
ID0gc2h1dGlsLmRpc2tfdXNhZ2UoIi8iKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0
dXJuIE5vbmUKICAgIHBlcmNlbnQgPSByb3VuZCh1c2FnZS51c2VkIC8gdXNhZ2UudG90YWwgKiAx
MDAuMCwgMSkgaWYgdXNhZ2UudG90YWwgPiAwIGVsc2UgMC4wCiAgICByZXR1cm4gewogICAgICAg
ICJ0b3RhbF9ieXRlcyI6IHVzYWdlLnRvdGFsLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNhZ2Uu
dXNlZCwKICAgICAgICAiZnJlZV9ieXRlcyI6IHVzYWdlLmZyZWUsCiAgICAgICAgInBlcmNlbnQi
OiBwZXJjZW50LAogICAgfQoKCmRlZiB3ZWJfc3lzdGVtX3BheWxvYWQoKSAtPiBkaWN0W3N0ciwg
b2JqZWN0XToKICAgIHJldHVybiB7CiAgICAgICAgInNpbmdfYm94IjogcmVhZF9zaW5nX2JveF9z
dGF0dXMoKSwKICAgICAgICAiY3B1X3BlcmNlbnQiOiByZWFkX2NwdV9wZXJjZW50KCksCiAgICAg
ICAgIm1lbW9yeSI6IHJlYWRfbWVtb3J5X2luZm8oKSwKICAgICAgICAiZGlzayI6IHJlYWRfZGlz
a19pbmZvKCksCiAgICAgICAgInJlZnJlc2hlZF9hdCI6IG5vd19pc28oKSwKICAgIH0KCgpkZWYg
d2ViX2hpc3RvcnlfcGF5bG9hZCgKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgKiwgZGF5
czogaW50ID0gMzAsIHVzZXJuYW1lOiBzdHIgPSAiIgopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgog
ICAgaWYgbm90IDEgPD0gZGF5cyA8PSBEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZUzoKICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlM
WV9VU0FHRV9SRVRFTlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw44CCIikKICAgIHRvZGF5X2Nu
ID0gdG9kYXlfY25fc3RyKCkKICAgIGVuZF9kYXRlID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KHRv
ZGF5X2NuKQogICAgc3RhcnRfZGF0ZSA9IGVuZF9kYXRlIC0gZHQudGltZWRlbHRhKGRheXM9ZGF5
cyAtIDEpCiAgICBzdGFydF9zdHIgPSBzdGFydF9kYXRlLmlzb2Zvcm1hdCgpCiAgICBjbGVhbmVk
X3VzZXIgPSB1c2VybmFtZS5zdHJpcCgpCiAgICBieV9kYXk6IGRpY3Rbc3RyLCB0dXBsZVtpbnQs
IGludF1dID0ge30KICAgIGlmIGNsZWFuZWRfdXNlcjoKICAgICAgICBpZiBub3QgVVNFUk5BTUVf
UkUuZnVsbG1hdGNoKGNsZWFuZWRfdXNlcik6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQogICAgICAgIHVzZXJfcm93ID0g
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgdXNl
cm5hbWU9PyIsIChjbGVhbmVkX3VzZXIsKQogICAgICAgICkuZmV0Y2hvbmUoKQogICAgICAgIGlm
IHVzZXJfcm93IGlzIE5vbmU6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQs
ICLnlKjmiLfkuI3lrZjlnKjjgIIiKQogICAgICAgIHJvd3MgPSBjb25uLmV4ZWN1dGUoCiAgICAg
ICAgICAgICIiIlNFTEVDVCBkYXksIHVwbG9hZF9ieXRlcywgZG93bmxvYWRfYnl0ZXMgRlJPTSBk
YWlseV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSB1c2VyX2lkPT8gQU5EIGRheT49PyBBTkQg
ZGF5PD0/IiIiLAogICAgICAgICAgICAodXNlcl9yb3dbImlkIl0sIHN0YXJ0X3N0ciwgdG9kYXlf
Y24pLAogICAgICAgICkuZmV0Y2hhbGwoKQogICAgZWxzZToKICAgICAgICByb3dzID0gY29ubi5l
eGVjdXRlKAogICAgICAgICAgICAiIiJTRUxFQ1QgZGF5LCBDT0FMRVNDRShTVU0odXBsb2FkX2J5
dGVzKSwgMCkgQVMgdXBsb2FkX2J5dGVzLAogICAgICAgICAgICAgICAgICAgICAgQ09BTEVTQ0Uo
U1VNKGRvd25sb2FkX2J5dGVzKSwgMCkgQVMgZG93bmxvYWRfYnl0ZXMKICAgICAgICAgICAgICAg
RlJPTSBkYWlseV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSBkYXk+PT8gQU5EIGRheTw9Pwog
ICAgICAgICAgICAgICBHUk9VUCBCWSBkYXkiIiIsCiAgICAgICAgICAgIChzdGFydF9zdHIsIHRv
ZGF5X2NuKSwKICAgICAgICApLmZldGNoYWxsKCkKICAgIGZvciByb3cgaW4gcm93czoKICAgICAg
ICBieV9kYXlbcm93WyJkYXkiXV0gPSAoaW50KHJvd1sidXBsb2FkX2J5dGVzIl0pLCBpbnQocm93
WyJkb3dubG9hZF9ieXRlcyJdKSkKICAgIHNlcmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0g
PSBbXQogICAgdG90YWxfdXAgPSAwCiAgICB0b3RhbF9kb3duID0gMAogICAgZm9yIG9mZnNldCBp
biByYW5nZShkYXlzKToKICAgICAgICBkYXlfc3RyID0gKHN0YXJ0X2RhdGUgKyBkdC50aW1lZGVs
dGEoZGF5cz1vZmZzZXQpKS5pc29mb3JtYXQoKQogICAgICAgIHVwLCBkb3duID0gYnlfZGF5Lmdl
dChkYXlfc3RyLCAoMCwgMCkpCiAgICAgICAgdG90YWxfdXAgKz0gdXAKICAgICAgICB0b3RhbF9k
b3duICs9IGRvd24KICAgICAgICBzZXJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgImRheSI6IGRh
eV9zdHIsCiAgICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1cCwKICAgICAgICAgICAgImRvd25s
b2FkX2J5dGVzIjogZG93biwKICAgICAgICAgICAgInVzZWRfYnl0ZXMiOiB1cCArIGRvd24sCiAg
ICAgICAgfSkKICAgIHJldHVybiB7CiAgICAgICAgImRheXMiOiBkYXlzLAogICAgICAgICJ1c2Vy
bmFtZSI6IGNsZWFuZWRfdXNlciwKICAgICAgICAidG9kYXlfY24iOiB0b2RheV9jbiwKICAgICAg
ICAidG90YWxfdXBsb2FkX2J5dGVzIjogdG90YWxfdXAsCiAgICAgICAgInRvdGFsX2Rvd25sb2Fk
X2J5dGVzIjogdG90YWxfZG93biwKICAgICAgICAidG90YWxfdXNlZF9ieXRlcyI6IHRvdGFsX3Vw
ICsgdG90YWxfZG93biwKICAgICAgICAic2VyaWVzIjogc2VyaWVzLAogICAgfQoKCmRlZiB3ZWJf
dXNlcl9wYXlsb2FkKAogICAgcm93OiBzcWxpdGUzLlJvdywKICAgIGV2ZXJ5b25lOiBsaXN0W3Nx
bGl0ZTMuUm93XSwKICAgIG1vbnRobHlfcXVvdGE6IGludCwKICAgIHNwZWVkX2JwczogaW50IHwg
Tm9uZSA9IE5vbmUsCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICB1c2VkID0gcm93WyJ1cGxv
YWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEgPSByb3dbInF1b3Rh
X2J5dGVzIl0KICAgIGRpc3BsYXkgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwg
bW9udGhseV9xdW90YSkKICAgIGFjY2Vzc19zdGFjaywgbGFzdF9hY2Nlc3Nfc3RhY2sgPSBnZXRf
dXNlcl9hY2Nlc3Nfc3RhY2soaW50KHJvd1siaWQiXSkpCiAgICBkaXJlY3RfZ3JvdXBzX3JhdyA9
ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAgICAgaWYgImRpcmVjdF9y
dWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVGQVVMVF9VU0VSX0RJUkVD
VF9SVUxFX0dST1VQU19KU09OCiAgICApCiAgICByZXR1cm4gewogICAgICAgICJ1c2VybmFtZSI6
IHJvd1sidXNlcm5hbWUiXSwKICAgICAgICAiaXNfYWRtaW4iOiBib29sKHJvd1siaXNfYWRtaW4i
XSksCiAgICAgICAgImVuYWJsZWQiOiBib29sKHJvd1siZW5hYmxlZCJdKSwKICAgICAgICAiZGlz
YWJsZWRfcmVhc29uIjogcm93WyJkaXNhYmxlZF9yZWFzb24iXSwKICAgICAgICAibm90ZSI6IHJv
d1sibm90ZSJdLAogICAgICAgICJleHBpcmVzX2F0IjogIiIgaWYgcm93WyJpc19hZG1pbiJdIGVs
c2Ugcm93WyJleHBpcmVzX2F0Il0sCiAgICAgICAgInN1Yl9tb2RlIjogcm93WyJzdWJfbW9kZSJd
LAogICAgICAgICJkaXJlY3RfcnVsZV9ncm91cHMiOiBwYXJzZV91c2VyX2RpcmVjdF9ydWxlX2dy
b3VwcyhkaXJlY3RfZ3JvdXBzX3JhdyksCiAgICAgICAgImFzc2lnbmVkX2lwcyI6IHBhcnNlX3Vz
ZXJfYXNzaWduZWRfaXBzKAogICAgICAgICAgICByb3dbImFzc2lnbmVkX2lwcyJdIGlmICJhc3Np
Z25lZF9pcHMiIGluIHJvdy5rZXlzKCkgZWxzZSAiW10iCiAgICAgICAgKSwKICAgICAgICAiZG93
bl9tYnBzIjogaW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGluIHJvdy5rZXlz
KCkgZWxzZSAwLAogICAgICAgICJ1cF9tYnBzIjogaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBf
bWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDAsCiAgICAgICAgImFjY2Vzc19zdGFjayI6IGFjY2Vz
c19zdGFjaywKICAgICAgICAibGFzdF9hY2Nlc3Nfc3RhY2siOiBsYXN0X2FjY2Vzc19zdGFjaywK
ICAgICAgICAiaHlzdGVyaWEyX3BvcnQiOiByb3dbInBvcnQiXSwKICAgICAgICAidHVpY19wb3J0
Ijogcm93WyJ0dWljX3BvcnQiXSwKICAgICAgICAidXBsb2FkX2J5dGVzIjogcm93WyJ1cGxvYWRf
Ynl0ZXMiXSwKICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiByb3dbImRvd25sb2FkX2J5dGVzIl0s
CiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJxdW90YV9ieXRlcyI6IHF1b3Rh
LAogICAgICAgICJyZW1haW5pbmdfYnl0ZXMiOiBtYXgocXVvdGEgLSB1c2VkLCAwKSBpZiBxdW90
YSBlbHNlIDAsCiAgICAgICAgInF1b3RhX2diIjogcm91bmQocXVvdGEgLyBHSUIsIDYpLAogICAg
ICAgICJkaXNwbGF5X3VzZWRfYnl0ZXMiOiBkaXNwbGF5WyJ1c2VkX2J5dGVzIl0sCiAgICAgICAg
ImRpc3BsYXlfdG90YWxfYnl0ZXMiOiBkaXNwbGF5WyJ0b3RhbF9ieXRlcyJdLAogICAgICAgICJk
aXNwbGF5X3JlbWFpbmluZ19ieXRlcyI6IGRpc3BsYXlbInJlbWFpbmluZ19ieXRlcyJdLAogICAg
ICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IGRpc3BsYXlbInVzZXNfc2VydmVyX3F1b3RhIl0sCiAg
ICAgICAgInNwZWVkX2JwcyI6IHNwZWVkX2JwcywKICAgICAgICAic3Vic2NyaXB0aW9uIjogdXNl
cl9saW5rKHJvdyksCiAgICB9CgoKZGVmIHdlYl91c2Vyc19wYXlsb2FkKGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgYWRtaW46IHNxbGl0ZTMuUm93KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAg
ICMgVGhlIHBhZ2UgcG9sbHMgb25jZSBhIHNlY29uZC4gS2VlcCBjb3VudGVycyBjdXJyZW50IHdp
dGhvdXQgcmV3cml0aW5nCiAgICAjIGV2ZXJ5IHN1YnNjcmlwdGlvbiBmaWxlIG9yIHJ1bm5pbmcg
cG9saWN5IHJlbG9hZHMuCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwgZW5m
b3JjZV9wb2xpY3k9RmFsc2UpCiAgICByb3dzID0gYWxsX3VzZXJzKGNvbm4pCiAgICB0b3RhbF9z
cGVlZCwgc3BlZWRzID0gbWVhc3VyZV9zcGVlZHMocm93cykKICAgIG1vbnRobHlfcXVvdGEgPSBz
ZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgdG90YWxfdXAgPSBzdW0ocm93WyJ1cGxvYWRf
Ynl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF9kb3duID0gc3VtKHJvd1siZG93bmxv
YWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF91c2VkID0gdG90YWxfdXAgKyB0
b3RhbF9kb3duCiAgICByZXR1cm4gewogICAgICAgICJhZG1pbiI6IGFkbWluWyJ1c2VybmFtZSJd
LAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3dfaXNvKCksCiAgICAgICAgInRvZGF5X2NuIjog
dG9kYXlfY25fc3RyKCksCiAgICAgICAgInRyYWZmaWNfbW9udGgiOiBjdXJyZW50X2JpbGxpbmdf
Y3ljbGUoY29ubiksCiAgICAgICAgImJpbGxpbmdfcmVzZXRfZGF5IjogYmlsbGluZ19yZXNldF9k
YXkoY29ubiksCiAgICAgICAgImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIjogYXV0b19kaXNhYmxl
X292ZXJfcXVvdGEoY29ubiksCiAgICAgICAgInNlcnZlcl9tb250aGx5X3F1b3RhX2J5dGVzIjog
bW9udGhseV9xdW90YSwKICAgICAgICAic2VydmVyX21vbnRobHlfcXVvdGFfdGIiOiByb3VuZCht
b250aGx5X3F1b3RhIC8gVElCLCA2KSwKICAgICAgICAic2VydmVyX21vbnRobHlfcmVtYWluaW5n
X2J5dGVzIjogbWF4KG1vbnRobHlfcXVvdGEgLSB0b3RhbF91c2VkLCAwKSwKICAgICAgICAiYXZh
aWxhYmxlX2lwcyI6IGF2YWlsYWJsZV9zZXJ2ZXJfaXBzKCksCiAgICAgICAgInRjX3N1cHBvcnRl
ZCI6IHRjX3N1cHBvcnRlZCgpLAogICAgICAgICJ0b3RhbHMiOiB7CiAgICAgICAgICAgICJ1c2Vy
X2NvdW50IjogbGVuKHJvd3MpLAogICAgICAgICAgICAidXBsb2FkX2J5dGVzIjogdG90YWxfdXAs
CiAgICAgICAgICAgICJkb3dubG9hZF9ieXRlcyI6IHRvdGFsX2Rvd24sCiAgICAgICAgICAgICJ1
c2VkX2J5dGVzIjogdG90YWxfdXNlZCwKICAgICAgICAgICAgInNwZWVkX2JwcyI6IHRvdGFsX3Nw
ZWVkLAogICAgICAgIH0sCiAgICAgICAgInVzZXJzIjogWwogICAgICAgICAgICB3ZWJfdXNlcl9w
YXlsb2FkKHJvdywgcm93cywgbW9udGhseV9xdW90YSwgc3BlZWRzLmdldChpbnQocm93WyJpZCJd
KSkpCiAgICAgICAgICAgIGZvciByb3cgaW4gcm93cwogICAgICAgIF0sCiAgICB9CgoKY2xhc3Mg
U2JVc2VyV2ViU2VydmVyKGh0dHAuc2VydmVyLlRocmVhZGluZ0hUVFBTZXJ2ZXIpOgogICAgYWxs
b3dfcmV1c2VfYWRkcmVzcyA9IFRydWUKICAgIGRhZW1vbl90aHJlYWRzID0gVHJ1ZQoKCmNsYXNz
IEFkbWluV2ViSGFuZGxlcihodHRwLnNlcnZlci5CYXNlSFRUUFJlcXVlc3RIYW5kbGVyKToKICAg
IHNlcnZlcl92ZXJzaW9uID0gInNiLXVzZXItYWRtaW4iCiAgICBzeXNfdmVyc2lvbiA9ICIiCiAg
ICBtYXhfYm9keV9ieXRlcyA9IDY1NTM2CiAgICBzdWJfcm91dGVfcmUgPSByZS5jb21waWxlKAog
ICAgICAgIHIiXi91c2VyLyhbYS1mMC05XXs2NH0pLyhjbGFzaC1jYW1wdXMtZnJlZXxwcm94aWVz
fGRpcmVjdC1ydWxlcykkIgogICAgKQogICAgYWRtaW5fbG9naW5fcmUgPSByZS5jb21waWxlKAog
ICAgICAgIHIiXi9hZG1pbi9sb2dpbi8oW2EtZjAtOV17NjR9KS8/JCIKICAgICkKICAgIGFkbWlu
X3JvdXRlX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vYWRtaW4oPzovKGFwaSg/Oi8uKik/
KSk/Lz8kIgogICAgKQogICAgcHJveHlfaGVhZGVycyA9ICgiWC1Gb3J3YXJkZWQtRm9yIiwgIlgt
UmVhbC1JUCIsICJGb3J3YXJkZWQiKQoKICAgIGRlZiBsb2dfbWVzc2FnZShzZWxmLCBfZm9ybWF0
OiBzdHIsICpfYXJnczogb2JqZWN0KSAtPiBOb25lOgogICAgICAgICMgVVJMIHBhdGhzIGNvbnRh
aW4gYWRtaW5pc3RyYXRvciBjcmVkZW50aWFscy4gTmV2ZXIgY29weSB0aGVtIHRvIGxvZ3MuCiAg
ICAgICAgcmV0dXJuCgogICAgZGVmIF9zZWN1cml0eV9oZWFkZXJzKHNlbGYpIC0+IE5vbmU6CiAg
ICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ2FjaGUtQ29udHJvbCIsICJuby1zdG9yZSwgbWF4LWFn
ZT0wIikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJQcmFnbWEiLCAibm8tY2FjaGUiKQogICAg
ICAgIHNlbGYuc2VuZF9oZWFkZXIoIlJlZmVycmVyLVBvbGljeSIsICJuby1yZWZlcnJlciIpCiAg
ICAgICAgc2VsZi5zZW5kX2hlYWRlcigiWC1Db250ZW50LVR5cGUtT3B0aW9ucyIsICJub3NuaWZm
IikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJYLUZyYW1lLU9wdGlvbnMiLCAiREVOWSIpCiAg
ICAgICAgc2VsZi5zZW5kX2hlYWRlcigKICAgICAgICAgICAgIkNvbnRlbnQtU2VjdXJpdHktUG9s
aWN5IiwKICAgICAgICAgICAgImRlZmF1bHQtc3JjICdub25lJzsgc2NyaXB0LXNyYyAndW5zYWZl
LWlubGluZSc7IHN0eWxlLXNyYyAndW5zYWZlLWlubGluZSc7ICIKICAgICAgICAgICAgImNvbm5l
Y3Qtc3JjICdzZWxmJzsgaW1nLXNyYyAnc2VsZicgZGF0YTo7IGJhc2UtdXJpICdub25lJzsgZm9y
bS1hY3Rpb24gJ3NlbGYnOyAiCiAgICAgICAgICAgICJmcmFtZS1hbmNlc3RvcnMgJ25vbmUnIiwK
ICAgICAgICApCgogICAgZGVmIF9zZW5kX2J5dGVzKAogICAgICAgIHNlbGYsCiAgICAgICAgc3Rh
dHVzOiBpbnQsCiAgICAgICAgYm9keTogYnl0ZXMsCiAgICAgICAgY29udGVudF90eXBlOiBzdHIs
CiAgICAgICAgaGVhZGVyczogZGljdFtzdHIsIHN0cl0gfCBOb25lID0gTm9uZSwKICAgICkgLT4g
Tm9uZToKICAgICAgICBzZWxmLnNlbmRfcmVzcG9uc2Uoc3RhdHVzKQogICAgICAgIHNlbGYuX3Nl
Y3VyaXR5X2hlYWRlcnMoKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIkNvbnRlbnQtVHlwZSIs
IGNvbnRlbnRfdHlwZSkKICAgICAgICBmb3IgbmFtZSwgdmFsdWUgaW4gKGhlYWRlcnMgb3Ige30p
Lml0ZW1zKCk6CiAgICAgICAgICAgIHNlbGYuc2VuZF9oZWFkZXIobmFtZSwgdmFsdWUpCiAgICAg
ICAgc2VsZi5zZW5kX2hlYWRlcigiQ29udGVudC1MZW5ndGgiLCBzdHIobGVuKGJvZHkpKSkKICAg
ICAgICBzZWxmLmVuZF9oZWFkZXJzKCkKICAgICAgICBzZWxmLndmaWxlLndyaXRlKGJvZHkpCgog
ICAgZGVmIF9zZW5kX2pzb24oc2VsZiwgc3RhdHVzOiBpbnQsIHBheWxvYWQ6IGRpY3Rbc3RyLCBv
YmplY3RdKSAtPiBOb25lOgogICAgICAgIGJvZHkgPSBqc29uLmR1bXBzKHBheWxvYWQsIGVuc3Vy
ZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKS5lbmNvZGUoInV0Zi04IikKICAg
ICAgICBzZWxmLl9zZW5kX2J5dGVzKHN0YXR1cywgYm9keSwgImFwcGxpY2F0aW9uL2pzb247IGNo
YXJzZXQ9dXRmLTgiKQoKICAgIGRlZiBfZXJyb3Ioc2VsZiwgc3RhdHVzOiBpbnQsIG1lc3NhZ2U6
IHN0cikgLT4gTm9uZToKICAgICAgICBzZWxmLl9zZW5kX2pzb24oc3RhdHVzLCB7ImVycm9yIjog
bWVzc2FnZX0pCgogICAgZGVmIF9yb3V0ZShzZWxmKSAtPiB0dXBsZVtzdHIgfCBOb25lLCBzdHJd
OgogICAgICAgIHBhdGggPSB1cmxsaWIucGFyc2UudXJsc3BsaXQoc2VsZi5wYXRoKS5wYXRoCiAg
ICAgICAgc3ViX21hdGNoID0gc2VsZi5zdWJfcm91dGVfcmUuZnVsbG1hdGNoKHBhdGgpCiAgICAg
ICAgaWYgc3ViX21hdGNoIGlzIG5vdCBOb25lOgogICAgICAgICAgICByZXR1cm4gc3ViX21hdGNo
Lmdyb3VwKDEpLCBzdWJfbWF0Y2guZ3JvdXAoMikKICAgICAgICBsb2dpbl9tYXRjaCA9IHNlbGYu
YWRtaW5fbG9naW5fcmUuZnVsbG1hdGNoKHBhdGgpCiAgICAgICAgaWYgbG9naW5fbWF0Y2ggaXMg
bm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBsb2dpbl9tYXRjaC5ncm91cCgxKSwgImFkbWlu
X2xvZ2luIgogICAgICAgIGlmIHBhdGggPT0gIi8iOgogICAgICAgICAgICByZXR1cm4gTm9uZSwg
InJlZGlyZWN0X2FkbWluIgogICAgICAgIGFkbWluX21hdGNoID0gc2VsZi5hZG1pbl9yb3V0ZV9y
ZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBpZiBhZG1pbl9tYXRjaCBpcyBub3QgTm9uZToKICAg
ICAgICAgICAgcmV0dXJuIE5vbmUsIGFkbWluX21hdGNoLmdyb3VwKDEpIG9yICJwYWdlIgogICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLpobXpnaLmiJbmjqXlj6PkuI3lrZjlnKjj
gIIiKQoKICAgIGRlZiBfaXNfZGlyZWN0X2xvY2FsX3R1bm5lbChzZWxmKSAtPiBib29sOgogICAg
ICAgIGNsaWVudF9pcCA9IChzZWxmLmNsaWVudF9hZGRyZXNzWzBdIG9yICIiKSBpZiBzZWxmLmNs
aWVudF9hZGRyZXNzIGVsc2UgIiIKICAgICAgICBpZiBjbGllbnRfaXAgbm90IGluIHsiMTI3LjAu
MC4xIiwgIjo6MSIsICI6OmZmZmY6MTI3LjAuMC4xIn06CiAgICAgICAgICAgIHJldHVybiBGYWxz
ZQogICAgICAgIHJldHVybiBub3QgYW55KHNlbGYuaGVhZGVycy5nZXQoaGVhZGVyKSBmb3IgaGVh
ZGVyIGluIHNlbGYucHJveHlfaGVhZGVycykKCiAgICBkZWYgX2lzX2h0dHBzX3JlcXVlc3Qoc2Vs
ZikgLT4gYm9vbDoKICAgICAgICByZXR1cm4gKHNlbGYuaGVhZGVycy5nZXQoIlgtRm9yd2FyZGVk
LVByb3RvIikgb3IgIiIpLnN0cmlwKCkubG93ZXIoKSA9PSAiaHR0cHMiCgogICAgZGVmIF9zZXNz
aW9uX2Nvb2tpZShzZWxmKSAtPiBzdHI6CiAgICAgICAgcmF3X2Nvb2tpZSA9IHNlbGYuaGVhZGVy
cy5nZXQoIkNvb2tpZSIpIG9yICIiCiAgICAgICAgZm9yIHBhcnQgaW4gcmF3X2Nvb2tpZS5zcGxp
dCgiOyIpOgogICAgICAgICAgICBuYW1lLCBzZXAsIHZhbHVlID0gcGFydC5zdHJpcCgpLnBhcnRp
dGlvbigiPSIpCiAgICAgICAgICAgIGlmIHNlcCBhbmQgbmFtZSA9PSBBRE1JTl9TRVNTSU9OX0NP
T0tJRToKICAgICAgICAgICAgICAgIHJldHVybiB2YWx1ZS5zdHJpcCgpCiAgICAgICAgcmV0dXJu
ICIiCgogICAgZGVmIF9hdXRob3JpemVfYWRtaW4oc2VsZiwgY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICBpZiBub3Qgc2VsZi5faXNfZGlyZWN0X2xvY2Fs
X3R1bm5lbCgpOgogICAgICAgICAgICBpZiBub3QgaXNfdmFsaWRfYWRtaW5fc2Vzc2lvbihjb25u
LCBzZWxmLl9zZXNzaW9uX2Nvb2tpZSgpKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDMsICLnmbvlvZXlt7LlpLHmlYjmiJbmnKrmjojmnYPvvIzor7flnKjmnI3liqHl
majov5DooYwgc2ItdXNlciBsb2dpbi11cmwg6I635Y+W55m75b2V6ZO+5o6l44CCIikKICAgICAg
ICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgaXNfYWRtaW49
MSBPUkRFUiBCWSBpZCBMSU1JVCAxIikuZmV0Y2hvbmUoKQogICAgICAgIGlmIHJvdyBpcyBOb25l
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNTAzLCAi5bCa5pyq5Yib5bu6566h
55CG5ZGY6LSm5Y+377yM6K+35YWI5Zyo5pyN5Yqh5Zmo6L+Q6KGMIHNiLXVzZXIgYWRkIGFkbWlu
IDDjgIIiKQogICAgICAgIHJldHVybiByb3cKCiAgICBkZWYgX3NlbmRfbG9naW5fcmVxdWlyZWRf
cGFnZShzZWxmLCBtZXNzYWdlOiBzdHIpIC0+IE5vbmU6CiAgICAgICAgcGFnZV9odG1sID0gKAog
ICAgICAgICAgICAiPCFkb2N0eXBlIGh0bWw+PGh0bWwgbGFuZz0nemgtQ04nPjxoZWFkPjxtZXRh
IGNoYXJzZXQ9J3V0Zi04Jz4iCiAgICAgICAgICAgICI8bWV0YSBuYW1lPSd2aWV3cG9ydCcgY29u
dGVudD0nd2lkdGg9ZGV2aWNlLXdpZHRoLGluaXRpYWwtc2NhbGU9MSc+IgogICAgICAgICAgICAi
PHRpdGxlPumcgOimgeeuoeeQhuWRmOaOiOadgzwvdGl0bGU+PHN0eWxlPiIKICAgICAgICAgICAg
ImJvZHl7bWFyZ2luOjA7bWluLWhlaWdodDoxMDB2aDtkaXNwbGF5OmdyaWQ7cGxhY2UtaXRlbXM6
Y2VudGVyO2JhY2tncm91bmQ6I0Y2RjZGMztjb2xvcjojMTgxODFCOyIKICAgICAgICAgICAgImZv
bnQtZmFtaWx5OkludGVyLCdQaW5nRmFuZyBTQycsJ01pY3Jvc29mdCBZYUhlaScsc3lzdGVtLXVp
LHNhbnMtc2VyaWY7cGFkZGluZzoyMHB4O30iCiAgICAgICAgICAgICIuY2FyZHttYXgtd2lkdGg6
NDYwcHg7d2lkdGg6MTAwJTtiYWNrZ3JvdW5kOiNmZmY7Ym9yZGVyOjFweCBzb2xpZCAjRTRFNEUw
O2JvcmRlci1yYWRpdXM6MTZweDsiCiAgICAgICAgICAgICJwYWRkaW5nOjI4cHg7Ym94LXNoYWRv
dzowIDhweCAyNHB4IHJnYmEoMjQsMjQsMjcsLjA2KTt9IgogICAgICAgICAgICAiaDF7bWFyZ2lu
OjAgMCAxMHB4O2ZvbnQtc2l6ZToyMHB4O31we21hcmdpbjowIDAgMTRweDtjb2xvcjojNTI1MjVC
O2ZvbnQtc2l6ZToxNHB4O2xpbmUtaGVpZ2h0OjEuNjt9IgogICAgICAgICAgICAiY29kZXtkaXNw
bGF5OmJsb2NrO3BhZGRpbmc6MTBweCAxMnB4O2JvcmRlci1yYWRpdXM6MTBweDtiYWNrZ3JvdW5k
OiNGNEY0RjA7Y29sb3I6IzBGNzY2RTsiCiAgICAgICAgICAgICJmb250LWZhbWlseTp1aS1tb25v
c3BhY2UsU0ZNb25vLVJlZ3VsYXIsQ29uc29sYXMsbW9ub3NwYWNlO2ZvbnQtc2l6ZToxM3B4O30i
CiAgICAgICAgICAgICI8L3N0eWxlPjwvaGVhZD48Ym9keT48ZGl2IGNsYXNzPSdjYXJkJz4iCiAg
ICAgICAgICAgICI8aDE+566h55CG5o6n5Yi25Y+w5pyq55m75b2VPC9oMT4iCiAgICAgICAgICAg
IGYiPHA+e2h0bWwuZXNjYXBlKG1lc3NhZ2UpfTwvcD4iCiAgICAgICAgICAgICI8cD7or7flnKgg
VlBTIOe7iOerr+aJp+ihjOS7peS4i+WRveS7pOiOt+WPluS4gOasoeaAp+eZu+W9lemTvuaOpe+8
iOeCueWHu+WQjuacrOa1j+iniOWZqOWwhuS/neaMgSAzMCDlpKnlhY3lr4borr/pl64gPGNvZGU+
L2FkbWluPC9jb2RlPu+8ie+8mjwvcD4iCiAgICAgICAgICAgICI8Y29kZT5zYi11c2VyIGxvZ2lu
LXVybDwvY29kZT4iCiAgICAgICAgICAgICI8L2Rpdj48L2JvZHk+PC9odG1sPiIKICAgICAgICAp
LmVuY29kZSgidXRmLTgiKQogICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoNDAzLCBwYWdlX2h0bWws
ICJ0ZXh0L2h0bWw7IGNoYXJzZXQ9dXRmLTgiKQoKICAgIGRlZiBfYXV0aGVudGljYXRlX3N1YnNj
cmlwdGlvbihzZWxmLCBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHRva2VuOiBzdHIpIC0+IHNx
bGl0ZTMuUm93OgogICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2Vy
cyBXSEVSRSB0b2tlbj0/IiwgKHRva2VuLCkpLmZldGNob25lKCkKICAgICAgICBpZiByb3cgaXMg
Tm9uZSBvciBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDMsICLorqLpmIXku6TniYzml6DmlYjmiJbnlKjmiLflt7LlgZznlKjjgIIiKQogICAg
ICAgIHJldHVybiByb3cKCiAgICBkZWYgX2pzb25fYm9keShzZWxmKSAtPiBkaWN0W3N0ciwgb2Jq
ZWN0XToKICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAgIHJhd19s
ZW5ndGggPSBzZWxmLmhlYWRlcnMuZ2V0KCJDb250ZW50LUxlbmd0aCIpCiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICBsZW5ndGggPSBpbnQocmF3X2xlbmd0aCBvciAiIikKICAgICAgICBleGNlcHQg
VmFsdWVFcnJvciBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAs
ICLor7fmsYLplb/luqbml6DmlYjjgIIiKSBmcm9tIGV4YwogICAgICAgIGlmIGxlbmd0aCA8IDAg
b3IgbGVuZ3RoID4gc2VsZi5tYXhfYm9keV9ieXRlczoKICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQxMywgIuivt+axguWGheWuuei/h+Wkp+OAgiIpCiAgICAgICAgdHJ5OgogICAg
ICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhzZWxmLnJmaWxlLnJlYWQobGVuZ3RoKSkKICAgICAg
ICBleGNlcHQgKGpzb24uSlNPTkRlY29kZUVycm9yLCBVbmljb2RlRGVjb2RlRXJyb3IpIGFzIGV4
YzoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIkpTT04g5YaF5a655peg
5pWI44CCIikgZnJvbSBleGMKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShkYXRhLCBkaWN0KToK
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIkpTT04g6aG25bGC5b+F6aG7
5piv5a+56LGh44CCIikKICAgICAgICByZXR1cm4gZGF0YQoKICAgIGRlZiBfcmVxdWlyZV93cml0
ZV9oZWFkZXJzKHNlbGYpIC0+IE5vbmU6CiAgICAgICAgaWYgc2VsZi5oZWFkZXJzLmdldCgiWC1T
Qi1BZG1pbiIpICE9ICIxIjoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywg
Iue8uuWwkeeuoeeQhuaTjeS9nOehruiupOagh+WktOOAgiIpCiAgICAgICAgaWYgbm90IHNlbGYu
aGVhZGVycy5nZXQoIkNvbnRlbnQtVHlwZSIsICIiKS5sb3dlcigpLnN0YXJ0c3dpdGgoImFwcGxp
Y2F0aW9uL2pzb24iKToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQxNSwgIuiv
t+axguWGheWuueW/hemhu+aYryBKU09O44CCIikKCiAgICBAY29udGV4dGxpYi5jb250ZXh0bWFu
YWdlcgogICAgZGVmIF9hZG1pbl9jb25uZWN0aW9uKHNlbGYpOgogICAgICAgIHdpdGggcHJvY2Vz
c19sb2NrKCk6CiAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkg
YXMgY29ubjoKICAgICAgICAgICAgICAgIHlpZWxkIGNvbm4sIHNlbGYuX2F1dGhvcml6ZV9hZG1p
bihjb25uKQoKICAgIEBjb250ZXh0bGliLmNvbnRleHRtYW5hZ2VyCiAgICBkZWYgX2FkbWluX3Jl
YWRvbmx5X2Nvbm5lY3Rpb24oc2VsZik6CiAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3Npbmco
Y29ubmVjdF9yZWFkb25seSgpKSBhcyBjb25uOgogICAgICAgICAgICB5aWVsZCBjb25uLCBzZWxm
Ll9hdXRob3JpemVfYWRtaW4oY29ubikKCiAgICBAc3RhdGljbWV0aG9kCiAgICBkZWYgX3F1aWV0
X2NhbGwoZnVuY3Rpb24sIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2Uu
TmFtZXNwYWNlLCAqZXh0cmE6IG9iamVjdCkgLT4gTm9uZToKICAgICAgICB3aXRoIGNvbnRleHRs
aWIucmVkaXJlY3Rfc3Rkb3V0KGlvLlN0cmluZ0lPKCkpOgogICAgICAgICAgICBmdW5jdGlvbihj
b25uLCBhcmdzLCAqZXh0cmEpCgogICAgQHN0YXRpY21ldGhvZAogICAgZGVmIF93ZWJfdXNlcihj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHVzZXJuYW1lOiBzdHIpIC0+IHNxbGl0ZTMuUm93Ogog
ICAgICAgIGlmIG5vdCBVU0VSTkFNRV9SRS5mdWxsbWF0Y2godXNlcm5hbWUpOgogICAgICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi55So5oi35ZCN5qC85byP5peg5pWI44CCIikK
ICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdXNl
cm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5vbmU6
CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLnlKjmiLfkuI3lrZjlnKjj
gIIiKQogICAgICAgIHJldHVybiByb3cKCiAgICBkZWYgX2Rpc3BhdGNoKHNlbGYpIC0+IE5vbmU6
CiAgICAgICAgdG9rZW4sIHJlc291cmNlID0gc2VsZi5fcm91dGUoKQogICAgICAgIGlmIHNlbGYu
Y29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgaW4geyJjbGFzaC1jYW1wdXMtZnJlZSIsICJw
cm94aWVzIn06CiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgICAg
ICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNvbm46CiAgICAgICAgICAg
ICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlwdGlvbihjb25uLCB0b2tl
bikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1UcnVlLCBl
bmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAgICByb3cgPSBjb25uLmV4ZWN1
dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgaWQ9PyIsIChyb3dbImlkIl0sKSkuZmV0Y2hv
bmUoKQogICAgICAgICAgICAgICAgICAgIGV2ZXJ5b25lID0gYWxsX3VzZXJzKGNvbm4pCiAgICAg
ICAgICAgICAgICAgICAgbW9udGhseV9xdW90YSA9IHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm4p
CiAgICAgICAgICAgICAgICAgICAgdGFyZ2V0ID0gVVNFUlNfRElSIC8gdG9rZW4gLyByZXNvdXJj
ZQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCB0YXJnZXQuaXNfZmlsZSgpOgogICAgICAgICAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi6K6i6ZiF5paH5Lu25LiN
5a2Y5Zyo77yM6K+36L+Q6KGMIHNiLXVzZXIgcmVuZGVy44CCIikKICAgICAgICAgICAgICAgICAg
ICBoZWFkZXJzID0gewogICAgICAgICAgICAgICAgICAgICAgICAiU3Vic2NyaXB0aW9uLVVzZXJp
bmZvIjogc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcigKICAgICAgICAgICAgICAgICAgICAg
ICAgICAgIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEKICAgICAgICAgICAgICAgICAgICAg
ICAgKSwKICAgICAgICAgICAgICAgICAgICAgICAgIlByb2ZpbGUtVXBkYXRlLUludGVydmFsIjog
IjEiLAogICAgICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgICAgICBpZiByZXNvdXJj
ZSA9PSAiY2xhc2gtY2FtcHVzLWZyZWUiOgogICAgICAgICAgICAgICAgICAgICAgICBoZWFkZXJz
WyJDb250ZW50LURpc3Bvc2l0aW9uIl0gPSBzdWJzY3JpcHRpb25fY29udGVudF9kaXNwb3NpdGlv
bihyb3cpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygKICAgICAgICAgICAg
ICAgICAgICAgICAgMjAwLAogICAgICAgICAgICAgICAgICAgICAgICB0YXJnZXQucmVhZF9ieXRl
cygpLAogICAgICAgICAgICAgICAgICAgICAgICAidGV4dC95YW1sOyBjaGFyc2V0PXV0Zi04IiwK
ICAgICAgICAgICAgICAgICAgICAgICAgaGVhZGVycywKICAgICAgICAgICAgICAgICAgICApCiAg
ICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJl
c291cmNlID09ICJkaXJlY3QtcnVsZXMiOgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xv
c2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICByb3cgPSBz
ZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAgICAg
ICAgeWFtbF9ib2R5ID0gcmVuZGVyX3VzZXJfZGlyZWN0X3J1bGVzX3lhbWwoY29ubiwgcm93KS5l
bmNvZGUoInV0Zi04IikKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygyMDAsIHlhbWxfYm9k
eSwgInRleHQveWFtbDsgY2hhcnNldD11dGYtOCIpCiAgICAgICAgICAgIHJldHVybgoKICAgICAg
ICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJhZG1pbl9sb2dpbiI6
CiAgICAgICAgICAgIGFzc2VydCB0b2tlbiBpcyBub3QgTm9uZQogICAgICAgICAgICB3aXRoIHBy
b2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29u
bmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHNlc3Npb25faWQgPSBjb25zdW1l
X2FkbWluX2xvZ2luX3Rva2VuKGNvbm4sIHRva2VuKQogICAgICAgICAgICBpZiBub3Qgc2Vzc2lv
bl9pZDoKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVxdWlyZWRfcGFnZSgi6K+l
5LiA5qyh5oCn55m75b2V6ZO+5o6l5bey6L+H5pyf5oiW5bey6KKr5L2/55So77yM6K+36YeN5paw
55Sf5oiQ44CCIikKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWN1cmVfYXR0
ciA9ICI7IFNlY3VyZSIgaWYgc2VsZi5faXNfaHR0cHNfcmVxdWVzdCgpIGVsc2UgIiIKICAgICAg
ICAgICAgY29va2llX3ZhbCA9ICgKICAgICAgICAgICAgICAgIGYie0FETUlOX1NFU1NJT05fQ09P
S0lFfT17c2Vzc2lvbl9pZH07IFBhdGg9L2FkbWluOyAiCiAgICAgICAgICAgICAgICBmIkh0dHBP
bmx5OyBTYW1lU2l0ZT1MYXh7c2VjdXJlX2F0dHJ9OyBNYXgtQWdlPXtBRE1JTl9TRVNTSU9OX1RU
TF9TRUNPTkRTfSIKICAgICAgICAgICAgKQogICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKAog
ICAgICAgICAgICAgICAgMzAyLAogICAgICAgICAgICAgICAgYiIiLAogICAgICAgICAgICAgICAg
InRleHQvcGxhaW47IGNoYXJzZXQ9dXRmLTgiLAogICAgICAgICAgICAgICAgeyJMb2NhdGlvbiI6
ICIvYWRtaW4iLCAiU2V0LUNvb2tpZSI6IGNvb2tpZV92YWx9LAogICAgICAgICAgICApCiAgICAg
ICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2xvZ291dCIgYW5kIHNl
bGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVh
ZGVycygpCiAgICAgICAgICAgIHNpZCA9IHNlbGYuX3Nlc3Npb25fY29va2llKCkKICAgICAgICAg
ICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5j
bG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgICAgICByZXZva2VfYWRt
aW5fc2Vzc2lvbihjb25uLCBzaWQpCiAgICAgICAgICAgIHNlY3VyZV9hdHRyID0gIjsgU2VjdXJl
IiBpZiBzZWxmLl9pc19odHRwc19yZXF1ZXN0KCkgZWxzZSAiIgogICAgICAgICAgICBjbGVhcl9j
b29raWUgPSBmIntBRE1JTl9TRVNTSU9OX0NPT0tJRX09OyBQYXRoPS9hZG1pbjsgSHR0cE9ubHk7
IFNhbWVTaXRlPUxheHtzZWN1cmVfYXR0cn07IE1heC1BZ2U9MCIKICAgICAgICAgICAgYm9keSA9
IGpzb24uZHVtcHMoeyJvayI6IFRydWV9LCBlbnN1cmVfYXNjaWk9RmFsc2UsIHNlcGFyYXRvcnM9
KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMo
MjAwLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hhcnNldD11dGYtOCIsIHsiU2V0LUNvb2tp
ZSI6IGNsZWFyX2Nvb2tpZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNv
bW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJyZWRpcmVjdF9hZG1pbiI6CiAgICAgICAg
ICAgIHNlbGYuX3NlbmRfYnl0ZXMoMzAyLCBiIiIsICJ0ZXh0L3BsYWluOyBjaGFyc2V0PXV0Zi04
IiwgeyJMb2NhdGlvbiI6ICIvYWRtaW4ifSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlm
IHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInBhZ2UiOgogICAgICAgICAg
ICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rp
b24oKToKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgICAgICBpZiBub3QgQURN
SU5fUEFHRV9QQVRILmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNTAzLCAi566h55CG5ZGY6aG16Z2i5bCa5pyq5a6J6KOF44CCIikKICAgICAgICAg
ICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMjAwLCBBRE1JTl9QQUdFX1BBVEgucmVhZF9ieXRlcygp
LCAidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAgZXhjZXB0IFdlYlJlcXVl
c3RFcnJvciBhcyBleGM6CiAgICAgICAgICAgICAgICBpZiBleGMuc3RhdHVzID09IDQwMzoKICAg
ICAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2xvZ2luX3JlcXVpcmVkX3BhZ2Uoc3RyKGV4Yykp
CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICByYWlzZQogICAgICAg
ICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9zeXN0ZW0iIGFuZCBzZWxm
LmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlf
Y29ubmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBwYXlsb2FkID0g
d2ViX3N5c3RlbV9wYXlsb2FkKCkKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5
bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvaGlz
dG9yeSIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAgcGFyYW1zID0gdXJs
bGliLnBhcnNlLnBhcnNlX3FzKAogICAgICAgICAgICAgICAgdXJsbGliLnBhcnNlLnVybHNwbGl0
KHNlbGYucGF0aCkucXVlcnksIGtlZXBfYmxhbmtfdmFsdWVzPVRydWUKICAgICAgICAgICAgKQog
ICAgICAgICAgICByYXdfZGF5cyA9IHBhcmFtcy5nZXQoImRheXMiLCBbIjMwIl0pWzBdLnN0cmlw
KCkKICAgICAgICAgICAgaWYgbm90IHJhd19kYXlzOgogICAgICAgICAgICAgICAgZGF5cyA9IDMw
CiAgICAgICAgICAgIGVsaWYgcmF3X2RheXMuaXNkaWdpdCgpOgogICAgICAgICAgICAgICAgZGF5
cyA9IGludChyYXdfZGF5cykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcigKICAgICAgICAgICAgICAgICAgICA0MDAsIGYiZGF5cyDlv4Xpobvm
mK8gMSDliLAge0RBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTfSDkuYvpl7TnmoTmlbTmlbDjgIIi
CiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgIHVzZXJuYW1lID0gcGFyYW1zLmdldCgidXNl
cm5hbWUiLCBbIiJdKVswXQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nv
bm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSB3
ZWJfaGlzdG9yeV9wYXlsb2FkKGNvbm4sIGRheXM9ZGF5cywgdXNlcm5hbWU9dXNlcm5hbWUpCiAg
ICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVy
bgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2RpcmVjdC1ydWxlcy9jaGVjayIgYW5kIHNl
bGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHko
KQogICAgICAgICAgICBkb21haW5zID0gZGF0YS5nZXQoImRvbWFpbnMiKQogICAgICAgICAgICBp
ZiBub3QgaXNpbnN0YW5jZShkb21haW5zLCBsaXN0KToKICAgICAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDAsICJkb21haW5zIOW/hemhu+aYr+Wtl+espuS4suWIl+ihqOOAgiIp
CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29ubmVjdGlvbigpOgogICAg
ICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBwYXlsb2FkID0gY2hlY2tfZGlyZWN0X2RvbWFp
bnMoZG9tYWlucykKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAg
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
InN1Yl9tb2RlIiBpbiBkYXRhIGVsc2UgImNhbXB1cyIKICAgICAgICAgICAgYXNzaWduZWRfaXBz
ID0gKAogICAgICAgICAgICAgICAgcGFyc2VfYXNzaWduZWRfaXBzKGRhdGEuZ2V0KCJhc3NpZ25l
ZF9pcHMiLCBbXSksIHZhbGlkYXRlX2F2YWlsYWJsZT1UcnVlKQogICAgICAgICAgICAgICAgaWYg
ImFzc2lnbmVkX2lwcyIgaW4gZGF0YQogICAgICAgICAgICAgICAgZWxzZSBbXQogICAgICAgICAg
ICApCiAgICAgICAgICAgIGRvd25fbWJwcyA9IHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoImRv
d25fbWJwcyIsIDApLCAi5LiL6L295LiK6ZmQIikgaWYgImRvd25fbWJwcyIgaW4gZGF0YSBlbHNl
IDAKICAgICAgICAgICAgdXBfbWJwcyA9IHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoInVwX21i
cHMiLCAwKSwgIuS4iuS8oOS4iumZkCIpIGlmICJ1cF9tYnBzIiBpbiBkYXRhIGVsc2UgMAogICAg
ICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToK
ICAgICAgICAgICAgICAgIGlmIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIDEgRlJPTSB1c2VycyBXSEVS
RSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCk6CiAgICAgICAgICAgICAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwOSwgIueUqOaIt+W3suWtmOWcqOOAgiIpCiAgICAg
ICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKAogICAgICAgICAgICAgICAgICAgIGNtZF9hZGQs
CiAgICAgICAgICAgICAgICAgICAgY29ubiwKICAgICAgICAgICAgICAgICAgICBhcmdwYXJzZS5O
YW1lc3BhY2UoCiAgICAgICAgICAgICAgICAgICAgICAgIHVzZXJuYW1lPXVzZXJuYW1lLAogICAg
ICAgICAgICAgICAgICAgICAgICBxdW90YV9nYj1zdHIocXVvdGFfZ2IpLAogICAgICAgICAgICAg
ICAgICAgICAgICBub3RlPW5vdGUsCiAgICAgICAgICAgICAgICAgICAgICAgIGV4cGlyZXNfYXQ9
ZXhwaXJlc19hdCwKICAgICAgICAgICAgICAgICAgICAgICAgc3ViX21vZGU9c3ViX21vZGUsCiAg
ICAgICAgICAgICAgICAgICAgICAgIGFzc2lnbmVkX2lwcz1hc3NpZ25lZF9pcHMsCiAgICAgICAg
ICAgICAgICAgICAgICAgIGRvd25fbWJwcz1kb3duX21icHMsCiAgICAgICAgICAgICAgICAgICAg
ICAgIHVwX21icHM9dXBfbWJwcywKICAgICAgICAgICAgICAgICAgICApLAogICAgICAgICAgICAg
ICAgKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAxLCB7Im9rIjogVHJ1ZX0pCiAgICAg
ICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3NlcnZlci1xdW90YSIg
YW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNv
bl9ib2R5KCkKICAgICAgICAgICAgaGFzX3F1b3RhID0gInF1b3RhX3RiIiBpbiBkYXRhCiAgICAg
ICAgICAgIGhhc19yZXNldF9kYXkgPSAiYmlsbGluZ19yZXNldF9kYXkiIGluIGRhdGEKICAgICAg
ICAgICAgaGFzX2F1dG9fZGlzYWJsZSA9ICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIgaW4gZGF0
YQogICAgICAgICAgICBpZiBub3QgKGhhc19xdW90YSBvciBoYXNfcmVzZXRfZGF5IG9yIGhhc19h
dXRvX2Rpc2FibGUpOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwg
Iuivt+iHs+WwkeaPkOS+m+S4gOS4quacieaViOeahOacjeWKoeWZqOmFjemineaIlui0puWNleiu
vue9ruWtl+auteOAgiIpCiAgICAgICAgICAgIHF1b3RhX2J5dGVzOiBpbnQgfCBOb25lID0gTm9u
ZQogICAgICAgICAgICBpZiBoYXNfcXVvdGE6CiAgICAgICAgICAgICAgICBxdW90YV90YiA9IGRh
dGEuZ2V0KCJxdW90YV90YiIpCiAgICAgICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX3Ri
LCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV90YiwgKHN0ciwgaW50LCBmbG9hdCkpOgog
ICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLmnI3liqHlmajm
nIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogVELjgIIiKQogICAgICAgICAgICAg
ICAgcXVvdGFfYnl0ZXMgPSBwYXJzZV9zZXJ2ZXJfcXVvdGFfdGIoc3RyKHF1b3RhX3RiKSkKICAg
ICAgICAgICAgcmVzZXRfZGF5OiBpbnQgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNf
cmVzZXRfZGF5OgogICAgICAgICAgICAgICAgcmVzZXRfZGF5ID0gcGFyc2VfYmlsbGluZ19yZXNl
dF9kYXkoZGF0YS5nZXQoImJpbGxpbmdfcmVzZXRfZGF5IikpCiAgICAgICAgICAgIGF1dG9fZGlz
YWJsZTogYm9vbCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlmIGhhc19hdXRvX2Rpc2FibGU6
CiAgICAgICAgICAgICAgICByYXdfYXV0byA9IGRhdGEuZ2V0KCJhdXRvX2Rpc2FibGVfb3Zlcl9x
dW90YSIpCiAgICAgICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShyYXdfYXV0bywgYm9vbCk6
CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgImF1dG9fZGlz
YWJsZV9vdmVyX3F1b3RhIOW/hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgICAgICAgICBh
dXRvX2Rpc2FibGUgPSByYXdfYXV0bwogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5l
Y3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIGlmIHF1b3RhX2J5dGVz
IGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90
YShjb25uLCBxdW90YV9ieXRlcykKICAgICAgICAgICAgICAgIGlmIHJlc2V0X2RheSBpcyBub3Qg
Tm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRfYmlsbGluZ19yZXNldF9kYXkoY29ubiwgcmVz
ZXRfZGF5KQogICAgICAgICAgICAgICAgaWYgYXV0b19kaXNhYmxlIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICAgICAgICAgIHNldF9hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uLCBhdXRvX2Rp
c2FibGUpCiAgICAgICAgICAgICAgICBpZiBhdXRvX2Rpc2FibGUgaXMgVHJ1ZToKICAgICAgICAg
ICAgICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9w
b2xpY2llcyhjb25uKQogICAgICAgICAgICAgICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAg
ICAgICAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVt
b3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgICAgICAgICAgICAgIGVsaWYgcXVvdGFfYnl0ZXMg
aXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25z
KGNvbm4pCiAgICAgICAgICAgICAgICBlbGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNl
bGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAg
ICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvcmVzZXQtY3JlZGVu
dGlhbHMiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQ
T1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAg
ICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAg
ICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAg
ICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAg
ICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO95Zyo572R6aG15Lit6YeN572u566h55CG5ZGY5Yet
5o2u44CCIikKICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNl
LCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgIG5ld190b2tlbiA9IHNlY3Jl
dHMudG9rZW5faGV4KDMyKQogICAgICAgICAgICAgICAgbmV3X3Bhc3N3b3JkID0gc2VjcmV0cy50
b2tlbl9oZXgoMzIpCiAgICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAg
ICAgICAgIlVQREFURSB1c2VycyBTRVQgdG9rZW49PywgcGFzc3dvcmQ9PywgdXBkYXRlZF9hdD0/
IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAgIChuZXdfdG9rZW4sIG5ld19wYXNzd29y
ZCwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAg
ICAgY29ubi5jb21taXQoKQogICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAg
ICAgICAgICAgICAgdXBkYXRlZF9yb3cgPSBnZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAg
ICAgICAgICAgIHN1YnNjcmlwdGlvbiA9IHVzZXJfbGluayh1cGRhdGVkX3JvdykKICAgICAgICAg
ICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1l
LCAic3Vic2NyaXB0aW9uIjogc3Vic2NyaXB0aW9ufSkKICAgICAgICAgICAgcmV0dXJuCgogICAg
ICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvZGlyZWN0LXJ1bGVz
IiwgcmVzb3VyY2UpCiAgICAgICAgaWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0gi
OgogICAgICAgICAgICB1c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3Vw
KDEpKQogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgZ3Jv
dXBzID0gdmFsaWRhdGVfZGlyZWN0X3J1bGVfZ3JvdXBzX2lucHV0KGRhdGEuZ2V0KCJncm91cHMi
KSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9h
ZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFt
ZSkKICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICAgICAiVVBE
QVRFIHVzZXJzIFNFVCBkaXJlY3RfcnVsZV9ncm91cHM9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlk
PT8iLAogICAgICAgICAgICAgICAgICAgIChqc29uLmR1bXBzKGdyb3Vwcywgc2VwYXJhdG9ycz0o
IiwiLCAiOiIpKSwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAg
ICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlw
dGlvbnMoY29ubikKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUs
ICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAiZGlyZWN0X3J1bGVfZ3JvdXBzIjogZ3JvdXBzfSkKICAg
ICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJz
LyhbXi9dKykvKHF1b3RhfHN0YXR1c3xwcm9maWxlKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1h
dGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBBVENIIjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1
cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgb3BlcmF0aW9u
ID0gbWF0Y2guZ3JvdXAoMikKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAg
ICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4p
OgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAg
ICAgICAgICAgICAgICBpZiBvcGVyYXRpb24gPT0gInF1b3RhIjoKICAgICAgICAgICAgICAgICAg
ICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgaWYg
aXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChz
dHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVz
dEVycm9yKDQwMCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOA
giIpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfcXVvdGEsIGNvbm4s
IGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFtZT11c2VybmFtZSwgcXVvdGFfZ2I9c3RyKHF1b3Rh
X2diKSkpCiAgICAgICAgICAgICAgICBlbGlmIG9wZXJhdGlvbiA9PSAic3RhdHVzIjoKICAgICAg
ICAgICAgICAgICAgICBlbmFibGVkID0gZGF0YS5nZXQoImVuYWJsZWQiKQogICAgICAgICAgICAg
ICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGVuYWJsZWQsIGJvb2wpOgogICAgICAgICAgICAgICAg
ICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiZW5hYmxlZCDlv4XpobvmmK/luIPl
sJTlgLzjgIIiKQogICAgICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAg
ICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWcqOe9
kemhteS4reWBnOeUqOeuoeeQhuWRmOOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fcXVp
ZXRfY2FsbChjbWRfdG9nZ2xlLCBjb25uLCBhcmdwYXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9dXNl
cm5hbWUpLCBlbmFibGVkKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAg
ICB1cGRhdGVzOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHt9CiAgICAgICAgICAgICAgICAgICAgaWYg
InF1b3RhX2diIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICBxdW90YV9nYiA9IGRh
dGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2Uo
cXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZs
b2F0KSk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAg
ICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sicXVvdGFfYnl0ZXMiXSA9IHBhcnNlX3F1b3Rh
X2diKHN0cihxdW90YV9nYikpCiAgICAgICAgICAgICAgICAgICAgaWYgIm5vdGUiIGluIGRhdGE6
CiAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbIm5vdGUiXSA9IHBhcnNlX25vdGUoZGF0
YS5nZXQoIm5vdGUiKSkKICAgICAgICAgICAgICAgICAgICBpZiAiZXhwaXJlc19hdCIgaW4gZGF0
YToKICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1siZXhwaXJlc19hdCJdID0gIiIgaWYg
cm93WyJpc19hZG1pbiJdIGVsc2UgcGFyc2VfZXhwaXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19h
dCIpKQogICAgICAgICAgICAgICAgICAgIGlmICJzdWJfbW9kZSIgaW4gZGF0YToKICAgICAgICAg
ICAgICAgICAgICAgICAgdXBkYXRlc1sic3ViX21vZGUiXSA9IHBhcnNlX3N1Yl9tb2RlKGRhdGEu
Z2V0KCJzdWJfbW9kZSIpKQogICAgICAgICAgICAgICAgICAgIGlmICJhc3NpZ25lZF9pcHMiIGlu
IGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgIHBhcnNlZF9pcHMgPSBwYXJzZV9hc3NpZ25l
ZF9pcHMoZGF0YS5nZXQoImFzc2lnbmVkX2lwcyIpLCB2YWxpZGF0ZV9hdmFpbGFibGU9VHJ1ZSkK
ICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1siYXNzaWduZWRfaXBzIl0gPSBqc29uLmR1
bXBzKHBhcnNlZF9pcHMsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkKICAgICAgICAgICAgICAgICAg
ICBpZiAiZG93bl9tYnBzIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJkb3duX21icHMiXSA9IHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoImRvd25fbWJwcyIpLCAi
5LiL6L295LiK6ZmQIikKICAgICAgICAgICAgICAgICAgICBpZiAidXBfbWJwcyIgaW4gZGF0YToK
ICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sidXBfbWJwcyJdID0gcGFyc2Vfc3BlZWRf
bWJwcyhkYXRhLmdldCgidXBfbWJwcyIpLCAi5LiK5Lyg5LiK6ZmQIikKICAgICAgICAgICAgICAg
ICAgICBpZiBub3QgdXBkYXRlczoKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4quimgeS/ruaUueeahOeUqOaIt+Wx
nuaAp+OAgiIpCiAgICAgICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9
RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNb
InVwZGF0ZWRfYXQiXSA9IG5vd19pc28oKQogICAgICAgICAgICAgICAgICAgIGFzc2lnbm1lbnRz
ID0gIiwgIi5qb2luKGYie2NvbH09PyIgZm9yIGNvbCBpbiB1cGRhdGVzKQogICAgICAgICAgICAg
ICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICAgICAgICAgZiJVUERBVEUgdXNl
cnMgU0VUIHthc3NpZ25tZW50c30gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgICAg
ICgqdXBkYXRlcy52YWx1ZXMoKSwgcm93WyJpZCJdKSwKICAgICAgICAgICAgICAgICAgICApCiAg
ICAgICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgICAgICAgICAgICAgIHVwZGF0
ZWQgPSBnZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgICAgICByZWNvdmVy
ZWQgPSBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCkKICAgICAgICAgICAgICAgICAg
ICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9ICgKICAgICAgICAgICAgICAgICAgICAg
ICAgKEZhbHNlLCBbXSkgaWYgcmVjb3ZlcmVkIGVsc2UgZW5mb3JjZV91c2VyX3BvbGljaWVzKGNv
bm4pCiAgICAgICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgICAgIG5lZWRzX3J1bnRp
bWUgPSBhbnkoayBpbiB1cGRhdGVzIGZvciBrIGluICgiYXNzaWduZWRfaXBzIiwgImRvd25fbWJw
cyIsICJ1cF9tYnBzIikpCiAgICAgICAgICAgICAgICAgICAgaWYgcmVjb3ZlcmVkIG9yIHBvbGlj
eV9jaGFuZ2VkIG9yIG5lZWRzX3J1bnRpbWU6CiAgICAgICAgICAgICAgICAgICAgICAgIGFwcGx5
X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAg
ICAgICAgICAgICAgICAgZWxpZiBhbnkoayBpbiB1cGRhdGVzIGZvciBrIGluICgicXVvdGFfYnl0
ZXMiLCAiZXhwaXJlc19hdCIsICJzdWJfbW9kZSIpKToKICAgICAgICAgICAgICAgICAgICAgICAg
cmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIw
MCwgeyJvayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5m
dWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10rKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNo
IGFuZCBzZWxmLmNvbW1hbmQgPT0gIkRFTEVURSI6CiAgICAgICAgICAgIHNlbGYuX3JlcXVpcmVf
d3JpdGVfaGVhZGVycygpCiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVv
dGUobWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlv
bigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3Vz
ZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAg
ICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWIoOmZ
pOW9k+WJjeeuoeeQhuWRmOOAgiIpCiAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKGNt
ZF9kZWxldGUsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFtZT11c2VybmFtZSwgeWVz
PVRydWUpKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZX0pCiAg
ICAgICAgICAgIHJldHVybgoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi6aG1
6Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikKCiAgICBkZWYgX2hhbmRsZShzZWxmKSAtPiBOb25l
OgogICAgICAgIF9yZWxvYWRfbG9jYWwuZGVmZXIgPSBUcnVlCiAgICAgICAgX3JlbG9hZF9sb2Nh
bC5wZW5kaW5nID0gRmFsc2UKICAgICAgICB0cnk6CiAgICAgICAgICAgIHNlbGYuX2Rpc3BhdGNo
KCkKICAgICAgICBleGNlcHQgV2ViUmVxdWVzdEVycm9yIGFzIGV4YzoKICAgICAgICAgICAgc2Vs
Zi5fZXJyb3IoZXhjLnN0YXR1cywgc3RyKGV4YykpCiAgICAgICAgZXhjZXB0IE1hbmFnZXJFcnJv
ciBhcyBleGM6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKDQwMCwgc3RyKGV4YykpCiAgICAgICAg
ZXhjZXB0IChPU0Vycm9yLCBzcWxpdGUzLkVycm9yLCBzdWJwcm9jZXNzLlN1YnByb2Nlc3NFcnJv
cik6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKDUwMCwgIuacjeWKoeWZqOWkhOeQhuivt+axguWk
sei0peOAguivt+afpeeciyBzYi11c2VyLXdlYiDmnI3liqHml6Xlv5fjgIIiKQogICAgICAgIGZp
bmFsbHk6CiAgICAgICAgICAgIHBlbmRpbmcgPSBib29sKGdldGF0dHIoX3JlbG9hZF9sb2NhbCwg
InBlbmRpbmciLCBGYWxzZSkpCiAgICAgICAgICAgIF9yZWxvYWRfbG9jYWwuZGVmZXIgPSBGYWxz
ZQogICAgICAgICAgICBfcmVsb2FkX2xvY2FsLnBlbmRpbmcgPSBGYWxzZQogICAgICAgICAgICBp
ZiBwZW5kaW5nOgogICAgICAgICAgICAgICAgc2NoZWR1bGVfZGVmZXJyZWRfc2luZ19ib3hfcmVs
b2FkKCkKCiAgICBkb19HRVQgPSBfaGFuZGxlCiAgICBkb19QT1NUID0gX2hhbmRsZQogICAgZG9f
UFVUID0gX2hhbmRsZQogICAgZG9fUEFUQ0ggPSBfaGFuZGxlCiAgICBkb19ERUxFVEUgPSBfaGFu
ZGxlCgoKZGVmIGNyZWF0ZV93ZWJfc2VydmVyKHBvcnQ6IGludCA9IFdFQl9QT1JULCBob3N0OiBz
dHIgPSBXRUJfSE9TVCkgLT4gU2JVc2VyV2ViU2VydmVyOgogICAgcmV0dXJuIFNiVXNlcldlYlNl
cnZlcigoaG9zdCwgcG9ydCksIEFkbWluV2ViSGFuZGxlcikKCgpkZWYgY21kX3dlYihhcmdzOiBh
cmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgMSA8PSBhcmdzLnBvcnQgPD0g
NjU1MzU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnvZHpobXmnI3liqHnq6/lj6Plv4Xp
obvlnKggMS02NTUzNSDkuYvpl7TjgIIiKQogICAgaWYgbm90IEFETUlOX1BBR0VfUEFUSC5pc19m
aWxlKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi566h55CG5ZGY6aG16Z2i5paH5Lu2
5LiN5a2Y5Zyo77yae0FETUlOX1BBR0VfUEFUSH0iKQogICAgd2l0aCBjb250ZXh0bGliLmNsb3Np
bmcoY29ubmVjdCgpKToKICAgICAgICBwYXNzCiAgICBzZXJ2ZXIgPSBjcmVhdGVfd2ViX3NlcnZl
cihhcmdzLnBvcnQpCiAgICBwcmludChmIueuoeeQhuWRmOe9kemhteacjeWKoeato+WcqOebkeWQ
rCB7V0VCX0hPU1R9OnthcmdzLnBvcnR9IiwgZmx1c2g9VHJ1ZSkKICAgIHRyeToKICAgICAgICBz
ZXJ2ZXIuc2VydmVfZm9yZXZlcihwb2xsX2ludGVydmFsPTAuNSkKICAgIGV4Y2VwdCBLZXlib2Fy
ZEludGVycnVwdDoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAgICAgIHNlcnZlci5zZXJ2
ZXJfY2xvc2UoKQogICAgICAgIHBlbmRpbmdfdGltZXI6IHRocmVhZGluZy5UaW1lciB8IE5vbmUg
PSBOb25lCiAgICAgICAgd2l0aCBfcmVsb2FkX3RpbWVyX2xvY2s6CiAgICAgICAgICAgIGlmIF9y
ZWxvYWRfdGltZXIgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICBwZW5kaW5nX3RpbWVyID0g
X3JlbG9hZF90aW1lcgogICAgICAgICAgICAgICAgX3JlbG9hZF90aW1lciA9IE5vbmUKICAgICAg
ICAgICAgICAgIHBlbmRpbmdfdGltZXIuY2FuY2VsKCkKICAgICAgICBpZiBwZW5kaW5nX3RpbWVy
IGlzIG5vdCBOb25lIGFuZCBub3QgRFJZX1JVTjoKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
ICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgICAgICByZWxvYWRfc2lu
Z19ib3goKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcGFz
cwoKCmRlZiBidWlsZF9wYXJzZXIoKSAtPiBhcmdwYXJzZS5Bcmd1bWVudFBhcnNlcjoKICAgIHBh
cnNlciA9IGFyZ3BhcnNlLkFyZ3VtZW50UGFyc2VyKHByb2c9InNiLXVzZXIiLCBkZXNjcmlwdGlv
bj0ic2luZy1ib3ggSHlzdGVyaWEyL1RVSUMg5aSa55So5oi35LiO5rWB6YeP566h55CGIikKICAg
IHN1YiA9IHBhcnNlci5hZGRfc3VicGFyc2VycyhkZXN0PSJjb21tYW5kIiwgcmVxdWlyZWQ9VHJ1
ZSkKICAgIHN1Yi5hZGRfcGFyc2VyKCJpbml0IiwgaGVscD0i5Yid5aeL5YyW5pWw5o2u5bqT5LiO
6K6h5pWw6KeE5YiZIikKICAgIGFkZCA9IHN1Yi5hZGRfcGFyc2VyKCJhZGQiLCBoZWxwPSLliJvl
u7rnlKjmiLfvvJvnrKzkuIDkuKrnlKjmiLfoh6rliqjmiJDkuLrnrqHnkIblkZgiKQogICAgYWRk
LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgYWRkLmFkZF9hcmd1bWVudCgicXVvdGFfZ2Ii
LCBoZWxwPSLmtYHph4/pop3luqbvvIzljZXkvY0gR0LvvJswIOihqOekuuS4jemZkOmHjyIpCiAg
ICBzdWIuYWRkX3BhcnNlcigibGlzdCIsIGhlbHA9IuWIl+WHuuWFqOmDqOeUqOaIt+WSjOaAu+a1
gemHjyIpCiAgICBzaG93ID0gc3ViLmFkZF9wYXJzZXIoInNob3ciLCBoZWxwPSLmn6XnnIvnlKjm
iLfjgIHlr4bnoIHlkozorqLpmIUgVVJMIikKICAgIHNob3cuYWRkX2FyZ3VtZW50KCJ1c2VybmFt
ZSIpCiAgICBxdW90YSA9IHN1Yi5hZGRfcGFyc2VyKCJxdW90YSIsIGhlbHA9IuS/ruaUueeUqOaI
t+a1gemHj+mineW6piIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIHF1
b3RhLmFkZF9hcmd1bWVudCgicXVvdGFfZ2IiKQogICAgcmVzZXQgPSBzdWIuYWRkX3BhcnNlcigi
cmVzZXQiLCBoZWxwPSLmuIXpm7bnlKjmiLfntK/orqHmtYHph48iKQogICAgcmVzZXQuYWRkX2Fy
Z3VtZW50KCJ1c2VybmFtZSIpCiAgICBlbmFibGUgPSBzdWIuYWRkX3BhcnNlcigiZW5hYmxlIiwg
aGVscD0i5ZCv55So55So5oi3IikKICAgIGVuYWJsZS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikK
ICAgIGRpc2FibGUgPSBzdWIuYWRkX3BhcnNlcigiZGlzYWJsZSIsIGhlbHA9IuWBnOeUqOeUqOaI
tyIpCiAgICBkaXNhYmxlLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgZGVsZXRlID0gc3Vi
LmFkZF9wYXJzZXIoImRlbGV0ZSIsIGhlbHA9IuWIoOmZpOeUqOaItyIpCiAgICBkZWxldGUuYWRk
X2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkZWxldGUuYWRkX2FyZ3VtZW50KCItLXllcyIsIGFj
dGlvbj0ic3RvcmVfdHJ1ZSIpCiAgICByb3RhdGVfdG9rZW4gPSBzdWIuYWRkX3BhcnNlcigicm90
YXRlLXRva2VuIiwgaGVscD0i6L2u5o2i6K6i6ZiFIFVSTCIpCiAgICByb3RhdGVfdG9rZW4uYWRk
X2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICByb3RhdGVfcGFzc3dvcmQgPSBzdWIuYWRkX3BhcnNl
cigicm90YXRlLXBhc3N3b3JkIiwgaGVscD0i6L2u5o2iIEh5c3RlcmlhMi9UVUlDIOWvhueggSIp
CiAgICByb3RhdGVfcGFzc3dvcmQuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBzdWIuYWRk
X3BhcnNlcigiY29sbGVjdCIsIGhlbHA9YXJncGFyc2UuU1VQUFJFU1MpCiAgICBzdWIuYWRkX3Bh
cnNlcigiY2xlYW51cCIsIGhlbHA9YXJncGFyc2UuU1VQUFJFU1MpCiAgICBzdWIuYWRkX3BhcnNl
cigicmVuZGVyIiwgaGVscD0i6YeN5bu65YWo6YOo55So5oi36YWN572uIikKICAgIHN1Yi5hZGRf
cGFyc2VyKCJsb2dpbi11cmwiLCBoZWxwPSLnlJ/miJAgNSDliIbpkp/mnInmlYjnmoTkuIDmrKHm
gKfnrqHnkIblkZjnvZHpobXnmbvlvZXpk77mjqUiKQogICAgd2ViID0gc3ViLmFkZF9wYXJzZXIo
IndlYiIsIGhlbHA9Iui/kOihjOS7hemZkOacrOacuuiuv+mXrueahOeuoeeQhuWRmOe9kemhteWQ
juerryIpCiAgICB3ZWIuYWRkX2FyZ3VtZW50KCItLXBvcnQiLCB0eXBlPWludCwgZGVmYXVsdD1X
RUJfUE9SVCkKICAgIHJldHVybiBwYXJzZXIKCgpkZWYgbWFpbigpIC0+IGludDoKICAgIG9zLnVt
YXNrKDBvMDc3KQogICAgcGFyc2VyID0gYnVpbGRfcGFyc2VyKCkKICAgIGFyZ3MgPSBwYXJzZXIu
cGFyc2VfYXJncygpCiAgICB0cnk6CiAgICAgICAgaWYgYXJncy5jb21tYW5kID09ICJ3ZWIiOgog
ICAgICAgICAgICBjbWRfd2ViKGFyZ3MpCiAgICAgICAgICAgIHJldHVybiAwCiAgICAgICAgd2l0
aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgd2l0aCBjb25uZWN0KCkgYXMgY29ubjoKICAg
ICAgICAgICAgICAgIGhhbmRsZXJzID0gewogICAgICAgICAgICAgICAgICAgICJpbml0IjogY21k
X2luaXQsCiAgICAgICAgICAgICAgICAgICAgImFkZCI6IGNtZF9hZGQsCiAgICAgICAgICAgICAg
ICAgICAgImxpc3QiOiBjbWRfbGlzdCwKICAgICAgICAgICAgICAgICAgICAic2hvdyI6IGNtZF9z
aG93LAogICAgICAgICAgICAgICAgICAgICJxdW90YSI6IGNtZF9xdW90YSwKICAgICAgICAgICAg
ICAgICAgICAicmVzZXQiOiBjbWRfcmVzZXQsCiAgICAgICAgICAgICAgICAgICAgImVuYWJsZSI6
IGxhbWJkYSBjLCBhOiBjbWRfdG9nZ2xlKGMsIGEsIFRydWUpLAogICAgICAgICAgICAgICAgICAg
ICJkaXNhYmxlIjogbGFtYmRhIGMsIGE6IGNtZF90b2dnbGUoYywgYSwgRmFsc2UpLAogICAgICAg
ICAgICAgICAgICAgICJkZWxldGUiOiBjbWRfZGVsZXRlLAogICAgICAgICAgICAgICAgICAgICJy
b3RhdGUtdG9rZW4iOiBsYW1iZGEgYywgYTogY21kX3JvdGF0ZShjLCBhLCAidG9rZW4iKSwKICAg
ICAgICAgICAgICAgICAgICAicm90YXRlLXBhc3N3b3JkIjogbGFtYmRhIGMsIGE6IGNtZF9yb3Rh
dGUoYywgYSwgInBhc3N3b3JkIiksCiAgICAgICAgICAgICAgICAgICAgImNvbGxlY3QiOiBjbWRf
Y29sbGVjdCwKICAgICAgICAgICAgICAgICAgICAiY2xlYW51cCI6IGNtZF9jbGVhbnVwLAogICAg
ICAgICAgICAgICAgICAgICJyZW5kZXIiOiBjbWRfcmVuZGVyLAogICAgICAgICAgICAgICAgICAg
ICJsb2dpbi11cmwiOiBjbWRfbG9naW5fdXJsLAogICAgICAgICAgICAgICAgfQogICAgICAgICAg
ICAgICAgaGFuZGxlcnNbYXJncy5jb21tYW5kXShjb25uLCBhcmdzKQogICAgICAgIHJldHVybiAw
CiAgICBleGNlcHQgKE1hbmFnZXJFcnJvciwgT1NFcnJvciwgc3FsaXRlMy5FcnJvciwgc3VicHJv
Y2Vzcy5TdWJwcm9jZXNzRXJyb3IpIGFzIGV4YzoKICAgICAgICBwcmludChmIumUmeivr++8mntl
eGN9IiwgZmlsZT1zeXMuc3RkZXJyKQogICAgICAgIHJldHVybiAxCgoKaWYgX19uYW1lX18gPT0g
Il9fbWFpbl9fIjoKICAgIHJhaXNlIFN5c3RlbUV4aXQobWFpbigpKQo=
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
cHgpKTsgbWF4LWhlaWdodDogY2FsYygxMDB2aCAtIDI4cHgpOyBwYWRkaW5nOiAwOwogICAgICBi
b3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czogMThweDsKICAgICAg
YmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS10ZXh0KTsgYm94LXNoYWRv
dzogdmFyKC0tc2hhZG93LWxnKTsKICAgICAgcG9zaXRpb246IGZpeGVkOyBvdmVyZmxvdzogaGlk
ZGVuOwogICAgICB0cmFuc2l0aW9uOiBvcGFjaXR5IC4ycyBlYXNlLCB0cmFuc2Zvcm0gLjJzIGVh
c2U7CiAgICB9CiAgICBkaWFsb2cuZGxnLWNsb3NpbmcgeyBvcGFjaXR5OiAwOyB0cmFuc2Zvcm06
IHNjYWxlKC45Nik7IHBvaW50ZXItZXZlbnRzOiBub25lOyB9CiAgICBkaWFsb2cuZGxnLXNoYWtl
LCAuZHJhd2VyLmRsZy1zaGFrZSB7IGFuaW1hdGlvbjogZGxnU2hha2UgLjMycyBlYXNlOyB9CiAg
ICBAa2V5ZnJhbWVzIGRsZ1NoYWtlIHsKICAgICAgMCUsMTAwJSB7IHRyYW5zZm9ybTogdHJhbnNs
YXRlWCgwKTsgfQogICAgICAyMCUsNjAlIHsgdHJhbnNmb3JtOiB0cmFuc2xhdGVYKC02cHgpOyB9
CiAgICAgIDQwJSw4MCUgeyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVgoNnB4KTsgfQogICAgfQogICAg
ZGlhbG9nOjpiYWNrZHJvcCB7IGJhY2tncm91bmQ6IHJnYmEoMCwwLDAsLjM2KTsgYmFja2Ryb3At
ZmlsdGVyOiBibHVyKDJweCk7IHRyYW5zaXRpb246IG9wYWNpdHkgLjJzIGVhc2U7IH0KICAgIGRp
YWxvZy5kbGctY2xvc2luZzo6YmFja2Ryb3AgeyBvcGFjaXR5OiAwOyB9CgogICAgLyogRnJvc3Rl
ZCBBc3luYyBBY3Rpb24gT3ZlcmxheSBpbnNpZGUgRGlhbG9ncyAvIERyYXdlciAqLwogICAgLmFz
eW5jLW92ZXJsYXkgewogICAgICBwb3NpdGlvbjogYWJzb2x1dGU7IGluc2V0OiAwOyB6LWluZGV4
OiAzMDsKICAgICAgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgYWxpZ24t
aXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBjZW50ZXI7IGdhcDogMTJweDsKICAgICAg
cGFkZGluZzogMjRweDsgdGV4dC1hbGlnbjogY2VudGVyOwogICAgICBiYWNrZ3JvdW5kOiByZ2Jh
KDI1NSwgMjU1LCAyNTUsIC44Nik7CiAgICAgIGJhY2tkcm9wLWZpbHRlcjogYmx1cig2cHgpOwog
ICAgICAtd2Via2l0LWJhY2tkcm9wLWZpbHRlcjogYmx1cig2cHgpOwogICAgICBib3JkZXItcmFk
aXVzOiBpbmhlcml0OwogICAgICBvcGFjaXR5OiAwOyB0cmFuc2l0aW9uOiBvcGFjaXR5IC4xOHMg
ZWFzZTsKICAgIH0KICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0gLmFzeW5jLW92ZXJsYXkgeyBiYWNr
Z3JvdW5kOiByZ2JhKDI0LCAyNCwgMjcsIC44Nik7IH0KICAgIC5hc3luYy1vdmVybGF5LnNob3cg
eyBvcGFjaXR5OiAxOyB9CiAgICAuYXN5bmMtc3Bpbm5lciB7CiAgICAgIHdpZHRoOiAzOHB4OyBo
ZWlnaHQ6IDM4cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgYm9yZGVyOiAzcHggc29saWQg
dmFyKC0tbGluZSk7IGJvcmRlci10b3AtY29sb3I6IHZhcigtLWFjY2VudCk7CiAgICAgIGFuaW1h
dGlvbjogYXN5bmNTcGluIC43NXMgbGluZWFyIGluZmluaXRlOwogICAgfQogICAgQGtleWZyYW1l
cyBhc3luY1NwaW4geyB0byB7IHRyYW5zZm9ybTogcm90YXRlKDM2MGRlZyk7IH0gfQogICAgLmFz
eW5jLWNoZWNrIHsKICAgICAgd2lkdGg6IDQ0cHg7IGhlaWdodDogNDRweDsgYm9yZGVyLXJhZGl1
czogNTAlOwogICAgICBkaXNwbGF5OiBncmlkOyBwbGFjZS1pdGVtczogY2VudGVyOwogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1nb29kLXNvZnQpOyBjb2xvcjogdmFyKC0tZ29vZCk7CiAgICAgIGFu
aW1hdGlvbjogYXN5bmNQb3AgLjI0cyBjdWJpYy1iZXppZXIoLjIyLCAxLCAuMzYsIDEpOwogICAg
fQogICAgQGtleWZyYW1lcyBhc3luY1BvcCB7IDAlIHsgdHJhbnNmb3JtOiBzY2FsZSguNjUpOyBv
cGFjaXR5OiAwOyB9IDEwMCUgeyB0cmFuc2Zvcm06IHNjYWxlKDEpOyBvcGFjaXR5OiAxOyB9IH0K
ICAgIC5hc3luYy1jaGVjayBzdmcgeyB3aWR0aDogMjRweDsgaGVpZ2h0OiAyNHB4OyB9CiAgICAu
YXN5bmMtY2hlY2sgcGF0aCB7CiAgICAgIHN0cm9rZS1kYXNoYXJyYXk6IDM2OyBzdHJva2UtZGFz
aG9mZnNldDogMzY7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNEcmF3IC4yOHMgLjA2cyBlYXNlIGZv
cndhcmRzOwogICAgfQogICAgQGtleWZyYW1lcyBhc3luY0RyYXcgeyB0byB7IHN0cm9rZS1kYXNo
b2Zmc2V0OiAwOyB9IH0KICAgIC5hc3luYy10aXRsZSB7IGZvbnQtc2l6ZTogMTVweDsgZm9udC13
ZWlnaHQ6IDY1MDsgY29sb3I6IHZhcigtLXRleHQpOyB9CiAgICAuYXN5bmMtc3ViIHsgZm9udC1z
aXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB9CiAgICAuZGlhbG9nLWJvZHkgewogICAg
ICBwYWRkaW5nOiAyMnB4OyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBn
YXA6IDE0cHg7CiAgICAgIG1heC1oZWlnaHQ6IGNhbGMoMTAwdmggLSAzMHB4KTsgb3ZlcmZsb3ct
eTogYXV0bzsKICAgIH0KICAgIC5kaWFsb2ctdGl0bGUgeyBtYXJnaW46IDA7IGZvbnQtc2l6ZTog
MTdweDsgZm9udC13ZWlnaHQ6IDcwMDsgfQogICAgLmRpYWxvZy1jb3B5IHsgbWFyZ2luOiAwOyBm
b250LXNpemU6IDEzcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IGxpbmUtaGVpZ2h0OiAxLjU1OyB9
CiAgICAuZGlhbG9nLWFjdGlvbnMgeyBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IGZs
ZXgtZW5kOyBnYXA6IDhweDsgbWFyZ2luLXRvcDogNHB4OyB9CiAgICAubW9uby1ib3ggewogICAg
ICB3aWR0aDogMTAwJTsgcGFkZGluZzogOXB4IDExcHg7IGJvcmRlci1yYWRpdXM6IDlweDsKICAg
ICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZh
Y2UtMik7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1mYW1pbHk6IHVpLW1vbm9zcGFj
ZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFzLCBtb25vc3BhY2U7IGZvbnQtc2l6ZTogMTJweDsK
ICAgICAgd29yZC1icmVhazogYnJlYWstYWxsOwogICAgfQoKICAgIC8qIEN1c3RvbSBEYXRlIFBp
Y2tlciAqLwogICAgLmRhdGUtdHJpZ2dlciB7CiAgICAgIGN1cnNvcjogcG9pbnRlcjsgY2FyZXQt
Y29sb3I6IHRyYW5zcGFyZW50OyB1c2VyLXNlbGVjdDogbm9uZTsKICAgIH0KICAgIC5kcC1tYXNr
IHsKICAgICAgcG9zaXRpb246IGZpeGVkOyBpbnNldDogMDsgei1pbmRleDogODk7IGJhY2tncm91
bmQ6IHRyYW5zcGFyZW50OyBkaXNwbGF5OiBub25lOwogICAgfQogICAgLmRwLW1hc2sub3BlbiB7
IGRpc3BsYXk6IGJsb2NrOyB9CiAgICAuZHAtcG9wb3ZlciB7CiAgICAgIHBvc2l0aW9uOiBmaXhl
ZDsgei1pbmRleDogOTA7IHdpZHRoOiAyOTZweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3Vy
ZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNHB4
OwogICAgICBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbGcpOyBwYWRkaW5nOiAxMnB4OyBkaXNw
bGF5OiBub25lOyB1c2VyLXNlbGVjdDogbm9uZTsKICAgIH0KICAgIC5kcC1wb3BvdmVyLm9wZW4g
eyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBh
bGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDog
NnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAxMHB4OwogICAgfQogICAgLmRwLW5hdi1ncm91cCB7
IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAt
aWNvbi1idG4gewogICAgICB3aWR0aDogMjhweDsgaGVpZ2h0OiAyOHB4OyBwYWRkaW5nOiAwOyBi
b3JkZXItcmFkaXVzOiA4cHg7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHRyYW5zcGFyZW50OyBi
YWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGRp
c3BsYXk6IGlubGluZS1ncmlkOyBwbGFjZS1pdGVtczogY2VudGVyOyBmb250LXNpemU6IDEzcHg7
IGxpbmUtaGVpZ2h0OiAxOwogICAgICB0cmFuc2l0aW9uOiBib3JkZXItY29sb3IgLjE0cywgYmFj
a2dyb3VuZCAuMTRzOwogICAgfQogICAgLmRwLWljb24tYnRuOmhvdmVyOm5vdCg6ZGlzYWJsZWQp
IHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tYmcpOyB9CiAg
ICAuZHAtaWNvbi1idG46ZGlzYWJsZWQgeyBvcGFjaXR5OiAuMzI7IGN1cnNvcjogbm90LWFsbG93
ZWQ7IH0KICAgIC5kcC10aXRsZS1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBj
ZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAtdGl0bGUtYnRuIHsKICAgICAgYm9yZGVyOiAwOyBi
YWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6IHZhcigtLXRleHQpOwogICAgICBwYWRkaW5n
OiA0cHggOHB4OyBib3JkZXItcmFkaXVzOiA4cHg7IGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWln
aHQ6IDY1MDsKICAgICAgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgdHJhbnNp
dGlvbjogYmFja2dyb3VuZCAuMTRzLCBjb2xvciAuMTRzOwogICAgfQogICAgLmRwLXRpdGxlLWJ0
bjpob3ZlciB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS1hY2Nl
bnQpOyB9CiAgICAuZHAtcmFuZ2UtbGFiZWwgewogICAgICBmb250LXNpemU6IDEzcHg7IGZvbnQt
d2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10ZXh0KTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRh
YnVsYXItbnVtczsKICAgIH0KICAgIC5kcC13ZWVrZGF5cyB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7
IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDcsIDFmcik7IGdhcDogM3B4OwogICAgICBt
YXJnaW4tYm90dG9tOiA1cHg7IHRleHQtYWxpZ246IGNlbnRlcjsgZm9udC1zaXplOiAxMXB4OyBj
b2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXdlaWdodDogNjAwOwogICAgfQogICAgLmRwLWRheXMg
eyBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg3LCAxZnIpOyBn
YXA6IDNweDsgfQogICAgLmRwLWdyaWQtNHgzIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0
ZS1jb2x1bW5zOiByZXBlYXQoMywgMWZyKTsgZ2FwOiA2cHg7IHBhZGRpbmc6IDRweCAwOyB9CiAg
ICAuZHAtY2VsbCB7CiAgICAgIGhlaWdodDogMzJweDsgcGFkZGluZzogMDsgYm9yZGVyLXJhZGl1
czogOHB4OwogICAgICBib3JkZXI6IDFweCBzb2xpZCB0cmFuc3BhcmVudDsgYmFja2dyb3VuZDog
dHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxMnB4OyBm
b250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOwogICAgICB0cmFuc2l0aW9uOiBiYWNr
Z3JvdW5kIC4xMnMsIGJvcmRlci1jb2xvciAuMTJzLCBjb2xvciAuMTJzOwogICAgfQogICAgLmRw
LWdyaWQtNHgzIC5kcC1jZWxsIHsgaGVpZ2h0OiAzOHB4OyBmb250LXNpemU6IDEzcHg7IGZvbnQt
d2VpZ2h0OiA1MDA7IH0KICAgIC5kcC1jZWxsOmhvdmVyOm5vdCg6ZGlzYWJsZWQpIHsgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgfQogICAgLmRwLWNlbGw6ZGlzYWJsZWQgeyBjb2xvcjog
dmFyKC0tbXV0ZWQpOyBvcGFjaXR5OiAuMzQ7IGN1cnNvcjogbm90LWFsbG93ZWQ7IH0KICAgIC5k
cC1jZWxsLmlzLXRvZGF5IHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFy
KC0tYWNjZW50KTsgZm9udC13ZWlnaHQ6IDcwMDsgfQogICAgLmRwLWNlbGwuaXMtc2VsZWN0ZWQg
ewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspICFpbXBvcnRhbnQ7IGNvbG9yOiB2YXIoLS1p
bmstZmcpICFpbXBvcnRhbnQ7CiAgICAgIGJvcmRlci1jb2xvcjogdmFyKC0taW5rKSAhaW1wb3J0
YW50OyBmb250LXdlaWdodDogNzAwOwogICAgfQogICAgLmRwLWZvb3QgewogICAgICBkaXNwbGF5
OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdl
ZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4tdG9wOiAxMHB4OyBwYWRkaW5nLXRvcDogMTBweDsg
Ym9yZGVyLXRvcDogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQogICAgLmRwLXF1aWNrLWdy
b3VwIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA1cHg7IGZsZXgt
d3JhcDogd3JhcDsgfQogICAgLmRwLXF1aWNrLWJ0biB7CiAgICAgIGhlaWdodDogMjZweDsgcGFk
ZGluZzogMCA4cHg7IGJvcmRlci1yYWRpdXM6IDdweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQg
dmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS10
ZXh0KTsKICAgICAgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNTAwOyB0cmFuc2l0aW9u
OiBhbGwgLjEyczsKICAgIH0KICAgIC5kcC1xdWljay1idG46aG92ZXIgeyBib3JkZXItY29sb3I6
IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1h
Y2NlbnQtc29mdCk7IH0KICAgIC5kcC1xdWljay1idG4uY2xlYXIgeyBiYWNrZ3JvdW5kOiB0cmFu
c3BhcmVudDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLmRwLXF1aWNrLWJ0bi5jbGVhcjpo
b3ZlciB7IGJvcmRlci1jb2xvcjogdmFyKC0tZGFuZ2VyKTsgY29sb3I6IHZhcigtLWRhbmdlcik7
IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0KTsgfQoKICAgIC8qIFRvYXN0ICovCiAgICAu
dG9hc3QgewogICAgICBwb3NpdGlvbjogZml4ZWQ7IHJpZ2h0OiAyMnB4OyBib3R0b206IDIwcHg7
IHotaW5kZXg6IDgwOwogICAgICBtYXgtd2lkdGg6IG1pbig0MjBweCwgY2FsYygxMDAlIC0gNDRw
eCkpOyBwYWRkaW5nOiAxMXB4IDE1cHg7IGJvcmRlci1yYWRpdXM6IDExcHg7CiAgICAgIGJhY2tn
cm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2YXIoLS1pbmstZmcpOyBib3gtc2hhZG93OiB2YXIo
LS1zaGFkb3ctbWQpOwogICAgICBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAg
ICAgIG9wYWNpdHk6IDA7IHRyYW5zZm9ybTogdHJhbnNsYXRlWSg4cHgpOyBwb2ludGVyLWV2ZW50
czogbm9uZTsgdHJhbnNpdGlvbjogb3BhY2l0eSAuMnMsIHRyYW5zZm9ybSAuMnM7CiAgICB9CiAg
ICAudG9hc3Quc2hvdyB7IG9wYWNpdHk6IDE7IHRyYW5zZm9ybTogdHJhbnNsYXRlWSgwKTsgfQog
ICAgLnRvYXN0LmVycm9yIHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyKTsgY29sb3I6ICNmZmY7
IH0KCiAgICAvKiBEaXJlY3QgUnVsZXMgTGVmdC1SaWdodCBTcGxpdCAqLwogICAgLnJ1bGVzLWhl
YWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47
IGFsaWduLWl0ZW1zOiBjZW50ZXI7CiAgICAgIGdhcDogMTJweDsgZmxleC13cmFwOiB3cmFwOyBt
YXJnaW4tYm90dG9tOiAxNHB4OwogICAgfQogICAgLnJ1bGVzLXNwbGl0IHsKICAgICAgZGlzcGxh
eTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAyNzZweCBtaW5tYXgoMCwgMWZyKTsKICAg
ICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOyBib3JkZXItcmFkaXVzOiAxOHB4OwogICAgICBvdmVyZmxvdzogaGlkZGVuOyBtaW4taGVp
Z2h0OiA0NjBweDsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgIH0KICAgIC5ydWxl
cy1uYXYgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBib3JkZXItcmlnaHQ6
IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgICAgcGFkZGluZzogMTRweDsgZGlzcGxheTogZmxl
eDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAucnVsZS1jYXQg
ewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRl
bnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgcGFkZGluZzogMTFweCAxM3B4OyBi
b3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6IDFweCBzb2xpZCB0cmFuc3BhcmVudDsKICAgICAg
YmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGN1cnNvcjogcG9pbnRlcjsgdGV4dC1hbGlnbjogbGVm
dDsgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAgICB9CiAgICAucnVsZS1jYXQ6aG92ZXIgeyBiYWNr
Z3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgfQogICAgLnJ1bGUtY2F0LmFjdGl2ZSB7IGJhY2tncm91
bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXItY29sb3I6IHZhcigtLWxpbmUpOyBib3gtc2hhZG93
OiAwIDJweCA4cHggcmdiYSgwLDAsMCwuMDQpOyB9CiAgICAucnVsZS1jYXQtdGl0bGUgeyBmb250
LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAg
LnJ1bGUtY2F0LXN1YiB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFy
Z2luLXRvcDogMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAu
cnVsZXMtZGl2aWRlciB7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgbWFyZ2lu
OiA0cHg7IH0KICAgIC5ydWxlcy1kZXRhaWwgeyBwYWRkaW5nOiAyMHB4IDI0cHg7IGRpc3BsYXk6
IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTRweDsgbWluLXdpZHRoOiAwOyB9
CiAgICAucnVsZXMtZGV0YWlsLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNv
bnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBmbGV4LXN0YXJ0OyBnYXA6IDEycHg7
IGZsZXgtd3JhcDogd3JhcDsKICAgICAgcGFkZGluZy1ib3R0b206IDEycHg7IGJvcmRlci1ib3R0
b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KICAgIC5hZGQtYmFyIHsgZGlzcGxheTog
Z3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnIgMTYwcHggYXV0bzsgZ2FwOiA4cHg7IH0K
ICAgIC5hZGQtcHJldmlldyB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsg
bWFyZ2luLXRvcDogLTZweDsgZm9udC1mYW1pbHk6IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3Vs
YXIsIENvbnNvbGFzLCBtb25vc3BhY2U7IH0KICAgIC5hZGQtcHJldmlldy5vayB7IGNvbG9yOiB2
YXIoLS1hY2NlbnQpOyB9CiAgICAuYWRkLXByZXZpZXcuZXJyIHsgY29sb3I6IHZhcigtLWRhbmdl
cik7IH0KICAgIC5zaXRlLWxpc3QgeyBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVt
bnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IGdhcDogMTBweDsgfQogICAgLnNpdGUtaXRl
bSB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29u
dGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMHB4OwogICAgICBwYWRkaW5nOiAxMHB4IDEycHg7
IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNr
Z3JvdW5kOiB2YXIoLS1iZyk7CiAgICAgIG1pbi13aWR0aDogMDsKICAgIH0KICAgIC5zaXRlLWl0
ZW0ub2ZmIHsgb3BhY2l0eTogLjUyOyB9CiAgICAuc2l0ZS1uYW1lIHsgZm9udC1zaXplOiAxM3B4
OyBmb250LXdlaWdodDogNjAwOyB3b3JkLWJyZWFrOiBicmVhay13b3JkOyB9CiAgICAuc2l0ZS1k
b21haW4geyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IGZvbnQtZmFtaWx5
OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyB3b3Jk
LWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC5ncnAtcGlsbHMgeyBkaXNwbGF5OiBmbGV4OyBmbGV4
LXdyYXA6IHdyYXA7IGdhcDogNnB4OyBtYXJnaW4tdG9wOiA2cHg7IH0KICAgIC5ncnAtcGlsbCB7
CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1z
dXJmYWNlKTsgY29sb3I6IHZhcigtLW11dGVkKTsKICAgICAgcGFkZGluZzogNHB4IDEwcHg7IGJv
cmRlci1yYWRpdXM6IDk5cHg7IGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDUwMDsKICAg
ICAgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAgICB9CiAgICAuZ3JwLXBpbGw6aG92ZXIgeyBib3Jk
ZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLmdycC1w
aWxsLm9uIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1h
Y2NlbnQtc29mdCk7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBmb250LXdlaWdodDogNjAwOyB9CiAg
ICAuZ3JwLXBpbGwuZ2xvYmFsLW9mZiB7IG9wYWNpdHk6IC41MjsgYm9yZGVyLXN0eWxlOiBkYXNo
ZWQ7IH0KICAgIC5kci1nbG9iYWwtY2hlY2sgewogICAgICBwYWRkaW5nOiAxMXB4IDEzcHg7IGJv
cmRlci1yYWRpdXM6IDEycHg7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246
IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAuZHItZ2xvYmFsLXJvdyB7IGRpc3BsYXk6IGZs
ZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2Vlbjsg
Z2FwOiA4cHg7IH0KICAgIC5kci1nbG9iYWwtc3RhdHMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1p
dGVtczogY2VudGVyOyBnYXA6IDZweDsgZmxleC13cmFwOiB3cmFwOyBmb250LXNpemU6IDExcHg7
IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC5kci1iYXRjaC1iYXIg
ewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRl
bnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsgZmxleC13cmFwOiB3cmFwOwogICAgICBwYWRk
aW5nOiA5cHggMTJweDsgYm9yZGVyLXJhZGl1czogMTFweDsgYm9yZGVyOiAxcHggc29saWQgdmFy
KC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7CiAgICB9CiAgICAuZHItYmF0
Y2gtc3RhdHMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDhweDsg
ZmxleC13cmFwOiB3cmFwOyBmb250LXNpemU6IDEycHg7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0
YWJ1bGFyLW51bXM7IH0KICAgIC5kci1zdGF0LW9rIHsgY29sb3I6IHZhcigtLWdvb2QpOyBmb250
LXdlaWdodDogNjUwOyB9CiAgICAuZHItc3RhdC1mYWlsIHsgY29sb3I6IHZhcigtLWRhbmdlcik7
IGZvbnQtd2VpZ2h0OiA2NTA7IH0KICAgIC5kci1zdGF0dXMgewogICAgICBkaXNwbGF5OiBpbmxp
bmUtZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA0cHg7IGZsZXg6IDAgMCBhdXRvOwog
ICAgICBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGZvbnQtdmFyaWFudC1udW1l
cmljOiB0YWJ1bGFyLW51bXM7IHdoaXRlLXNwYWNlOiBub3dyYXA7CiAgICB9CiAgICAuZHItbWFy
ay1vayB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1ncmlkOyBwbGFjZS1pdGVtczogY2VudGVyOyB3
aWR0aDogMTdweDsgaGVpZ2h0OiAxN3B4OyBib3JkZXItcmFkaXVzOiA1MCU7CiAgICAgIGJhY2tn
cm91bmQ6IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgZm9udC1zaXplOiAx
MXB4OyBsaW5lLWhlaWdodDogMTsKICAgIH0KICAgIC5kci1tYXJrLWZhaWwgewogICAgICBkaXNw
bGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgd2lkdGg6IDE3cHg7IGhlaWdo
dDogMTdweDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5n
ZXItc29mdCk7IGNvbG9yOiB2YXIoLS1kYW5nZXIpOyBmb250LXNpemU6IDExcHg7IGxpbmUtaGVp
Z2h0OiAxOwogICAgfQogICAgLmRyLWxhdCB7IHBhZGRpbmc6IDFweCA2cHg7IGJvcmRlci1yYWRp
dXM6IDk5cHg7IGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDYwMDsgZm9udC12YXJpYW50
LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQogICAgLmRyLWxhdC5mYXN0IHsgYmFja2dyb3VuZDog
dmFyKC0tZ29vZC1zb2Z0KTsgY29sb3I6IHZhcigtLWdvb2QpOyB9CiAgICAuZHItbGF0Lm1pZCB7
IGJhY2tncm91bmQ6IHZhcigtLXdhcm4tc29mdCk7IGNvbG9yOiB2YXIoLS13YXJuKTsgfQogICAg
LmRyLWxhdC5zbG93IHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyLXNvZnQpOyBjb2xvcjogdmFy
KC0tZGFuZ2VyKTsgfQogICAgLmRyLW1pbmktc3BpbiB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1i
bG9jazsgd2lkdGg6IDEzcHg7IGhlaWdodDogMTNweDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAg
ICBib3JkZXI6IDJweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXRvcC1jb2xvcjogdmFyKC0t
YWNjZW50KTsKICAgICAgYW5pbWF0aW9uOiBhc3luY1NwaW4gLjdzIGxpbmVhciBpbmZpbml0ZTsg
dmVydGljYWwtYWxpZ246IG1pZGRsZTsKICAgIH0KICAgIC5pbXAtYm94IHsgcGFkZGluZzogOXB4
IDExcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7
IGZvbnQtc2l6ZTogMTJweDsgfQogICAgLnNwZWVkLWdyaWQgeyBkaXNwbGF5OiBncmlkOyBncmlk
LXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IGdhcDogOHB4OyB9
CiAgICAuc3BlZWQtc3ViIHsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsg
Z2FwOiA0cHg7IH0KICAgIC5zcGVlZC1zdWIgc3BhbiB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6
IHZhcigtLW11dGVkKTsgfQogICAgLnByZXNldC1yb3cgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LXdy
YXA6IHdyYXA7IGdhcDogNnB4OyBtYXJnaW4tdG9wOiAycHg7IH0KICAgIC5wcmVzZXQtY2hpcCB7
CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1z
dXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgZm9u
dC13ZWlnaHQ6IDU1MDsgcGFkZGluZzogM3B4IDlweDsgYm9yZGVyLXJhZGl1czogOTk5cHg7CiAg
ICAgIGN1cnNvcjogcG9pbnRlcjsgdHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4xNXMsIGJhY2tn
cm91bmQgLjE1cywgY29sb3IgLjE1czsKICAgIH0KICAgIC5wcmVzZXQtY2hpcDpob3ZlciB7IGJv
cmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5p
cC1waWNrLWxpc3QgewogICAgICBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1u
OyBnYXA6IDZweDsKICAgICAgbWF4LWhlaWdodDogMTQ4cHg7IG92ZXJmbG93LXk6IGF1dG87CiAg
ICAgIHBhZGRpbmc6IDhweDsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1y
YWRpdXM6IDEwcHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7CiAgICB9CiAgICAuaXAt
cGljay1pdGVtIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2Fw
OiA4cHg7CiAgICAgIGZvbnQtc2l6ZTogMTJweDsgY3Vyc29yOiBwb2ludGVyOyBwYWRkaW5nOiA0
cHggNnB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAgICAgIHRyYW5zaXRpb246IGJhY2tncm91bmQg
LjEyczsKICAgIH0KICAgIC5pcC1waWNrLWl0ZW06aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1z
dXJmYWNlKTsgfQogICAgLmlwLXBpY2staXRlbSBpbnB1dFt0eXBlPSJjaGVja2JveCJdIHsgYWNj
ZW50LWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjdXJzb3I6IHBvaW50ZXI7IGZsZXg6IDAgMCBhdXRv
OyB9CiAgICAuaXAtZmFtIHsKICAgICAgZm9udC1zaXplOiAxMHB4OyBmb250LXdlaWdodDogNjUw
OyBwYWRkaW5nOiAxcHggNnB4OyBib3JkZXItcmFkaXVzOiA5OTlweDsgZmxleDogMCAwIGF1dG87
CiAgICAgIGJhY2tncm91bmQ6IGNvbG9yLW1peChpbiBzcmdiLCB2YXIoLS1hY2NlbnQpIDE0JSwg
dHJhbnNwYXJlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsKICAgIH0KICAgIC5pcC1mYW0udjYg
eyBiYWNrZ3JvdW5kOiBjb2xvci1taXgoaW4gc3JnYiwgdmFyKC0tZ29vZCkgMTQlLCB0cmFuc3Bh
cmVudCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAgLmlwLWFkZHIgeyBmb250LWZhbWlseTog
dWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwgTWVubG8sIENvbnNvbGFzLCBtb25vc3BhY2U7
IGZvbnQtc2l6ZTogMTJweDsgd29yZC1icmVhazogYnJlYWstYWxsOyB9CiAgICAuaXAtZW1wdHkg
eyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IHBhZGRpbmc6IDRweCAycHg7
IH0KCiAgICBAbWVkaWEgKG1heC13aWR0aDogOTIwcHgpIHsKICAgICAgLnRvcGJhciB7IGdyaWQt
dGVtcGxhdGUtY29sdW1uczogMWZyOyBqdXN0aWZ5LWl0ZW1zOiBzdGFydDsgfQogICAgICAucGls
bC1uYXYgeyBvcmRlcjogMzsgfQogICAgICAudG9wLXJpZ2h0IHsgcG9zaXRpb246IGFic29sdXRl
OyB0b3A6IDIwcHg7IHJpZ2h0OiAyNHB4OyB9CiAgICAgIC5vdmVydmlldy1ncmlkLCAudXNlci1j
YXJkcywgLnBsYWNlaG9sZGVyLWdyaWQsIC5ydWxlcy1zcGxpdCwgLnNpdGUtbGlzdCB7IGdyaWQt
dGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC5ydWxlcy1uYXYgeyBib3JkZXItcmlnaHQ6
IDA7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgfQogICAgICAuYWRkLWJh
ciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC51LXN0YXRzIHsgZ3JpZC10
ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikpOyB9CiAgICB9CiAgPC9z
dHlsZT4KPC9oZWFkPgo8Ym9keT4KICA8ZGl2IGNsYXNzPSJzaGVsbCI+CiAgICA8aGVhZGVyIGNs
YXNzPSJ0b3BiYXIiPgogICAgICA8ZGl2IGNsYXNzPSJicmFuZCI+CiAgICAgICAgPHNwYW4gY2xh
c3M9ImJyYW5kLWRvdCIgaWQ9ImNvbm4tZG90IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PC9zcGFuPgog
ICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImJy
YW5kLXRpdGxlIj7mtYHph4/nrqHnkIbmjqfliLblj7A8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xh
c3M9ImJyYW5kLXN1YiI+PHNwYW4gaWQ9ImFkbWluLW5hbWUiPueuoeeQhuWRmOmqjOivgeS4rTwv
c3Bhbj4gwrcgPHNwYW4gaWQ9InVwZGF0ZWQiPuato+WcqOi/nuaOpTwvc3Bhbj48L2Rpdj4KICAg
ICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8bmF2IGNsYXNzPSJwaWxsLW5hdiIgYXJp
YS1sYWJlbD0i5Li75a+86IiqIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJwaWxsLXRhYiBhY3Rp
dmUiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9Im1haW4iPuaAu+iniOS4jueUqOaItzwvYnV0dG9u
PgogICAgICAgIDxidXR0b24gY2xhc3M9InBpbGwtdGFiIiB0eXBlPSJidXR0b24iIGRhdGEtdGFi
PSJydWxlcyI+55u06L+e6KeE5YiZPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0icGls
bC10YWIiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9InNldHRpbmdzIj7otKbljZXkuI7orr7nva48
L2J1dHRvbj4KICAgICAgPC9uYXY+CgogICAgICA8ZGl2IGNsYXNzPSJ0b3AtcmlnaHQiPgogICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0idGhlbWUtYnRuIiBh
cmlhLWxhYmVsPSLliIfmjaLmt7HmtYXoibLkuLvpopgiPua3seiJsjwvYnV0dG9uPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0ibG9nb3V0LWJ0biIgdGl0
bGU9IumAgOWHuuW9k+WJjea1j+iniOWZqOeZu+W9leS8muivnSI+6YCA5Ye6PC9idXR0b24+CiAg
ICAgIDwvZGl2PgogICAgPC9oZWFkZXI+CgogICAgPGRpdiBjbGFzcz0iZXJyb3ItcGFuZWwiIGlk
PSJlcnJvci1wYW5lbCIgcm9sZT0iYWxlcnQiPjwvZGl2PgoKICAgIDwhLS0gVEFCIDE6IE9WRVJW
SUVXICsgVVNFUlMgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmlldyBhY3RpdmUiIGlkPSJ0YWIt
bWFpbiI+CiAgICAgIDxkaXYgY2xhc3M9Im92ZXJ2aWV3LWdyaWQiPgogICAgICAgIDwhLS0gVG9w
LUxlZnQ6IExpdmUgU3BlZWQgKyA2MHMgV2F2ZWZvcm0gLS0+CiAgICAgICAgPGFydGljbGUgY2xh
c3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuWFqOacjeWunuaXtue9kemAnyI+CiAgICAgICAgICA8
ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgICA8c3Bh
bj7lhajmnI3lrp7ml7bnvZHpgJ/vvIjov5EgNjAg56eS77yJPC9zcGFuPgogICAgICAgICAgICAg
IDxzcGFuIGNsYXNzPSJiYWRnZSBnb29kIiBpZD0iYWN0aXZlLXVzZXJzLWJhZGdlIj7liqDovb3k
uK08L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWJp
ZyIgaWQ9ImxpdmUtc3BlZWQiPuKAlDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1
YiIgaWQ9IndhdmUtbWV0YSI+5YWo5L2T55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6hIMK3IOav
j+enkuWIt+aWsDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8c3ZnIGlkPSJtaW5p
LXdhdmUiIHZpZXdCb3g9IjAgMCA0ODAgNTgiIHdpZHRoPSIxMDAlIiBoZWlnaHQ9IjU4IiBwcmVz
ZXJ2ZUFzcGVjdFJhdGlvPSJub25lIiBhcmlhLWxhYmVsPSLov5EgNjAg56eS572R6YCf5rOi5b2i
Ij48L3N2Zz4KICAgICAgICA8L2FydGljbGU+CgogICAgICAgIDwhLS0gVG9wLVJpZ2h0OiAzMC1k
YXkgRGFpbHkgVHJhZmZpYyBUcmVuZCAoNjBzIHBvbGxpbmcgdmlhIEdFVCBhcGkvaGlzdG9yeSkg
LS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9Iui/kSAzMCDl
pKnmtYHph4/otovlir8iPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCIgc3R5bGU9ImZs
ZXgtd3JhcDp3cmFwIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWdu
LWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICAgICAgICA8c3Bhbj7ov5EgMzAg5aSp5rWB
6YeP6LaL5Yq/PC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQi
IGlkPSJoaXN0LXRvdGFsLWJhZGdlIj7lkIjorqEg4oCUPC9zcGFuPgogICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC1oZWFkLXJpZ2h0Ij4KICAgICAgICAgICAg
ICA8c2VsZWN0IGNsYXNzPSJoaXN0LXNlbGVjdCIgaWQ9Imhpc3QtdXNlci1zZWxlY3QiIGFyaWEt
bGFiZWw9Iuetm+mAieWOhuWPsua1gemHj+eUqOaItyI+CiAgICAgICAgICAgICAgICA8b3B0aW9u
IHZhbHVlPSIiPuWFqOacjeaAu+iuoTwvb3B0aW9uPgogICAgICAgICAgICAgIDwvc2VsZWN0Pgog
ICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0i
aGlzdC13cmFwIiBpZD0iaGlzdC13cmFwIj4KICAgICAgICAgICAgPHN2ZyBjbGFzcz0iaGlzdC1z
dmciIGlkPSJoaXN0LXN2ZyIgdmlld0JveD0iMCAwIDQ4MCAxMTIiIHByZXNlcnZlQXNwZWN0UmF0
aW89Im5vbmUiIGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnmr4/ml6XmtYHph4/mn7Hnirblm74iPjwv
c3ZnPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJoaXN0LXRvb2x0aXAiIGlkPSJoaXN0LXRvb2x0
aXAiIHJvbGU9InRvb2x0aXAiPjwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9hcnRp
Y2xlPgoKICAgICAgICA8IS0tIEJvdHRvbS1MZWZ0OiBTZXJ2ZXIgTW9udGhseSBRdW90YSAoRG9u
dXQgUmluZyArIDQtcm93IEtWKSAtLT4KICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIg
YXJpYS1sYWJlbD0i5pyN5Yqh5Zmo5pyI5rWB6YeP6YWN6aKdIj4KICAgICAgICAgIDxkaXYgY2xh
c3M9InYtbGFiZWwiPgogICAgICAgICAgICA8c3BhbiBpZD0ic2VydmVyLXF1b3RhLXRpdGxlIiBz
dHlsZT0iZm9udC13ZWlnaHQ6NjAwO2NvbG9yOnZhcigtLXRleHQpIj7mnI3liqHlmajmnIjmtYHp
h4/phY3pop08L3NwYW4+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBsaW5rLWJ0biIg
dHlwZT0iYnV0dG9uIiBpZD0iZ290by1zZXR0aW5ncy1idG4iIHRpdGxlPSLngrnlh7vliY3lvoDo
tKbljZXkuI7orr7nva4iPuWJqeS9mSDigJQg5aSp6YeN572uPC9idXR0b24+CiAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLWJvZHkiPgogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJkb251dC13cmFwIj4KICAgICAgICAgICAgICA8c3ZnIGNsYXNzPSJkb251dC1zdmci
IHZpZXdCb3g9IjAgMCAxMjAgMTIwIiBhcmlhLWhpZGRlbj0idHJ1ZSI+CiAgICAgICAgICAgICAg
ICA8Y2lyY2xlIGNsYXNzPSJkb251dC10cmFjayIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4Ii8+CiAg
ICAgICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC1hcmMiIGlkPSJzZXJ2ZXItcXVvdGEt
cmluZyIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4IiB0cmFuc2Zvcm09InJvdGF0ZSgtOTAgNjAgNjAp
IiBzdHJva2UtZGFzaGFycmF5PSIzMDEuNTkiIHN0cm9rZS1kYXNob2Zmc2V0PSIzMDEuNTkiIHN0
eWxlPSJvcGFjaXR5OjAiLz4KICAgICAgICAgICAgICA8L3N2Zz4KICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJkb251dC1jZW50ZXIiPgogICAgICAgICAgICAgICAgPHN0cm9uZyBjbGFzcz0iZG9u
dXQtcGN0IiBpZD0ic2VydmVyLXF1b3RhLXBjdCI+4oCUPC9zdHJvbmc+CiAgICAgICAgICAgICAg
ICA8c3BhbiBjbGFzcz0iZG9udXQtc3ViIj7lt7LmtojogJc8L3NwYW4+CiAgICAgICAgICAgICAg
PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1r
diI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7mnIjmgLvph4/k
uIrpmZA8L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXF1b3RhIj7igJQ8L3N0cm9uZz48L2Rpdj4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuacrOaciOW3sueUqDwv
c3Bhbj48c3Ryb25nIGlkPSJ0b3RhbC11c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuS4iuS8oCAvIOS4i+i9vTwvc3Bhbj48
c3Ryb25nIGlkPSJzZXJ2ZXItdXBkb3duIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuW9k+WJjeWJqeS9mTwvc3Bhbj48c3Ryb25n
IGlkPSJzZXJ2ZXItcmVtYWluaW5nIiBjbGFzcz0iZ29vZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgoKICAg
ICAgICA8IS0tIEJvdHRvbS1SaWdodDogU2VydmVyIEhlYWx0aCAvIHNpbmctYm94IFN0YXR1cyAo
NXMgaW5kZXBlbmRlbnQgcG9sbGluZykgLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNh
cmQiIGFyaWEtbGFiZWw9IuacjeWKoeWZqOWBpeW6t+S4jiBzaW5nLWJveCDnirbmgIEiPgogICAg
ICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3Bs
YXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+CiAgICAgICAgICAgICAgPHNwYW4+
c2luZy1ib3gg5pyN5YqhPC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSIg
aWQ9InN5cy1zdGF0dXMtYmFkZ2UiPuajgOa1i+S4rTwvc3Bhbj4KICAgICAgICAgICAgPC9kaXY+
CiAgICAgICAgICAgIDxzcGFuIGlkPSJzeXMtdXB0aW1lIj7igJQ8L3NwYW4+CiAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1ncmlkIj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0ic3lzLXBpbGwiPjxzcGFuPkNQVTwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtY3B1LXZhbCI+
4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtY3B1LWJhciIgc3R5
bGU9IndpZHRoOjAlIj48L2k+PC9kaXY+PC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InN5
cy1waWxsIj48c3Bhbj7lhoXlrZg8L3NwYW4+PHN0cm9uZyBpZD0ic3lzLW1lbS12YWwiPuKAlDwv
c3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0ic3lzLW1lbS1iYXIiIHN0eWxlPSJ3
aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJzeXMtcGls
bCI+PHNwYW4+56OB55uYPC9zcGFuPjxzdHJvbmcgaWQ9InN5cy1kaXNrLXZhbCI+4oCUPC9zdHJv
bmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtZGlzay1iYXIiIHN0eWxlPSJ3aWR0
aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LXN1YiIgaWQ9InN5cy1kZXRhaWwiPuato+WcqOmHh+mbhuacjeWKoeWZqOWBpeW6t+eK
tuaAge+8iOavjyA1IOenkuWIt+aWsO+8ieKApjwvZGl2PgogICAgICAgIDwvYXJ0aWNsZT4KICAg
ICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJzZWMtaGVhZCI+CiAgICAgICAgPGRpdj4KICAg
ICAgICAgIDxoMiBpZD0idXNlcnMtdGl0bGUiPueUqOaIt+S4jumineW6pu+8iOKAlO+8iTwvaDI+
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+SHlzdGVyaWEyIOS4jiBUVUlDIOa1gemHj+WQ
iOW5tue7n+iuoe+8m+mineW6piAwIEdCIOihqOekuuS4jemZkOmHj++8iOWFseS6q+acjeWKoeWZ
qOaciOa1gemHj++8iTwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InNl
Yy1hY3Rpb25zIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNlZyIgcm9sZT0iZ3JvdXAiIGFyaWEt
bGFiZWw9IueUqOaIt+WIl+ihqOinhuWbvuWIh+aNoiI+CiAgICAgICAgICAgIDxidXR0b24gdHlw
ZT0iYnV0dG9uIiBjbGFzcz0iYWN0aXZlIiBpZD0ibW9kZS1jYXJkIj7ljaHniYfop4blm748L2J1
dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBlPSJidXR0b24iIGlkPSJtb2RlLXRhYmxlIj7o
oajmoLzop4blm748L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImFkZC11c2VyLWJ0biI+77yL
IOaWsOW7uueUqOaItzwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAg
IDxkaXYgY2xhc3M9InVzZXItY2FyZHMiIGlkPSJjYXJkcy1ib3giPgogICAgICAgIDxkaXYgY2xh
c3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5q2j5Zyo6K+75Y+W55So
5oi35pWw5o2u4oCmPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0idGFibGUt
d3JhcCIgaWQ9InRhYmxlLWJveCIgc3R5bGU9ImRpc3BsYXk6bm9uZSI+CiAgICAgICAgPHRhYmxl
IGFyaWEtbGFiZWw9IueUqOaIt+a1gemHj+WSjOmZkOminSI+CiAgICAgICAgICA8dGhlYWQ+CiAg
ICAgICAgICAgIDx0cj4KICAgICAgICAgICAgICA8dGg+55So5oi3PC90aD4KICAgICAgICAgICAg
ICA8dGg+54q25oCBPC90aD4KICAgICAgICAgICAgICA8dGg+5o6l5YWl5pa55byPPC90aD4KICAg
ICAgICAgICAgICA8dGg+5aSH5rOoL+WIsOacny/mqKHlvI88L3RoPgogICAgICAgICAgICAgIDx0
aCB0aXRsZT0i6K+l55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6hIj7lrp7ml7bpgJ/luqY8L3Ro
PgogICAgICAgICAgICAgIDx0aD7kuIrkvKAgLyDkuIvovb08L3RoPgogICAgICAgICAgICAgIDx0
aCB0aXRsZT0i6K+l55So5oi35pys5ZGo5pyf5LiK5Lyg5LiO5LiL6L295LmL5ZKMIj7kuKrkurrl
t7LnlKg8L3RoPgogICAgICAgICAgICAgIDx0aD7mgLvmtYHph488L3RoPgogICAgICAgICAgICAg
IDx0aCBzdHlsZT0idGV4dC1hbGlnbjpyaWdodCI+566h55CGPC90aD4KICAgICAgICAgICAgPC90
cj4KICAgICAgICAgIDwvdGhlYWQ+CiAgICAgICAgICA8dGJvZHkgaWQ9InRhYmxlLWJvZHkiPgog
ICAgICAgICAgICA8dHI+PHRkIGNvbHNwYW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtj
b2xvcjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7mraPlnKjor7vlj5bnlKjmiLfmlbDmja7i
gKY8L3RkPjwvdHI+CiAgICAgICAgICA8L3Rib2R5PgogICAgICAgIDwvdGFibGU+CiAgICAgIDwv
ZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDI6IERJUkVDVCBSVUxFUyAoTEVGVC1S
SUdIVCBTUExJVCkgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmlldyIgaWQ9InRhYi1ydWxlcyI+
CiAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWhlYWQiPgogICAgICAgIDxkaXY+CiAgICAgICAgICA8
aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxOHB4Ij7orrrmloflupPkuI7moKHlm63nvZHn
m7Tov57op4TliJk8L2gyPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJn
aW4tdG9wOjNweCI+6KeE5YiZ55u05o6l5YaF6IGU6L+b55So5oi36K6i6ZiF6YWN572uIMK3IOWu
ouaIt+err+iHquWKqOaIluaJi+WKqOabtOaWsOiuoumYheaXtuWQjOatpeeUn+aViO+8jOmbtumi
neWklui9ruivouW8gOmUgDwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgc3R5bGU9
ImRpc3BsYXk6ZmxleDtnYXA6OHB4O2FsaWduLWl0ZW1zOmNlbnRlcjtmbGV4LXdyYXA6d3JhcCI+
CiAgICAgICAgICA8aW5wdXQgdHlwZT0iZmlsZSIgaWQ9ImRyLWZpbGUtaW5wdXQiIGFjY2VwdD0i
LnlhbWwsLnltbCwuY3N2LC5qc29uIiBoaWRkZW4+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJi
dG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWltcG9ydC1idG4iPuWvvOWFpeinhOWImTwvYnV0
dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJk
ci1leHBvcnQtY3N2LWJ0biI+5a+85Ye6IENTVjwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQtanNvbi1idG4iPuWvvOWH
uiBKU09OPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBj
bGFzcz0icnVsZXMtc3BsaXQiPgogICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLW5hdiIgaWQ9InJ1
bGVzLW5hdiI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJw
eCI+5q2j5Zyo5Yqg6L2955u06L+e6KeE5YiZ4oCmPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAg
ICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsIiBpZD0icnVsZXMtZGV0YWlsIj4KICAgICAgICAg
IDxkaXYgY2xhc3M9InYtc3ViIj7or7fpgInmi6nlt6bkvqfliIbnu4Tmn6XnnIvmmI7nu4Y8L2Rp
dj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICA8L3NlY3Rpb24+CgogICAgPCEtLSBU
QUIgMzogQklMTElORyAmIFNFVFRJTkdTIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXciIGlk
PSJ0YWItc2V0dGluZ3MiPgogICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9InNldHRp
bmdzLWZvcm0iIHN0eWxlPSJtYXgtd2lkdGg6NTYwcHg7ZGlzcGxheTpncmlkO2dhcDoxNnB4Ij4K
ICAgICAgICA8ZGl2PgogICAgICAgICAgPGgyIHN0eWxlPSJtYXJnaW46MDtmb250LXNpemU6MTdw
eCI+6LSm5Y2V5ZGo5pyf5LiO6LaF6aKd562W55WlPC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9
InYtc3ViIiBzdHlsZT0ibWFyZ2luLXRvcDo0cHgiPue7n+S4gOaMieWMl+S6rOaXtumXtO+8iFVU
Qys477yJ5omn6KGM77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey
55So5rWB6YePPC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxk
Ij4KICAgICAgICAgIDxsYWJlbCBmb3I9InNldC1xdW90YS10YiI+5pyN5Yqh5Zmo5pyI5rWB6YeP
5LiK6ZmQ77yIVELvvIk8L2xhYmVsPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9
InNldC1xdW90YS10YiIgdHlwZT0ibnVtYmVyIiBtaW49IjAuMDEiIHN0ZXA9IjAuMDEiIHZhbHVl
PSI0IiBpbnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAgICAgICAgPGRpdiBjbGFzcz0i
aGVscCI+5omA5pyJ5LiN6ZmQ6aKd55So5oi35LiO566h55CG5ZGY5YWx5Lqr5q2k5pyI5rWB6YeP
5rGg77yM5L+u5pS55ZCO56uL5Y2z5pu05paw5o6n5Yi25Y+w5LiO6K6i6ZiF6L+b5bqm5p2h44CC
PC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAg
ICAgIDxsYWJlbCBmb3I9InNldC1yZXNldC1kYXkiPuavj+aciOi0puWNlemHjee9ruaXpe+8iDHi
gJMzMe+8jOWMl+S6rOaXtumXtCBVVEMrOO+8iTwvbGFiZWw+CiAgICAgICAgICA8aW5wdXQgY2xh
c3M9ImlucHV0IiBpZD0ic2V0LXJlc2V0LWRheSIgdHlwZT0ibnVtYmVyIiBtaW49IjEiIG1heD0i
MzEiIHN0ZXA9IjEiIHZhbHVlPSIxIiBpbnB1dG1vZGU9Im51bWVyaWMiIHJlcXVpcmVkPgogICAg
ICAgICAgPGRpdiBjbGFzcz0iaGVscCI+6YGHIDIg5pyI5oiW5bCP5pyI6Ieq5Yqo5oyJ5b2T5pyI
5pyA5ZCO5LiA5aSp5aSE55CG77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo
5pyf5bey55So5rWB6YeP77yM5paw6YeN572u5pel5LuO5LiL5Liq5ZGo5pyf55Sf5pWI44CCPC9k
aXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9InN3aXRjaC1yb3ciPgogICAg
ICAgICAgPGRpdj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC1zaXplOjEzcHg7Zm9udC13
ZWlnaHQ6NjAwIj7otoXpop3oh6rliqjlgZznlKjmma7pgJrnlKjmiLc8L2Rpdj4KICAgICAgICAg
ICAgPGRpdiBjbGFzcz0idi1zdWIiPuavjyAzMCDnp5Lmo4Dmn6XkuIDmrKHvvJvlvIDlkK/lkI7m
ma7pgJrnlKjmiLfotoXpop3oh6rliqjlgZznlKjvvIzkuIvkuKrotKbljZXml6Xoh6rliqjmgaLl
pI3vvIjnrqHnkIblkZjkuI3lj5flvbHlk43vvIk8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoIiB0eXBlPSJidXR0b24iIGlkPSJzZXQtYXV0by1k
aXNhYmxlIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iZmFsc2UiIGFyaWEtbGFiZWw9Iui2
hemineiHquWKqOWBnOeUqOaZrumAmueUqOaItyI+PC9idXR0b24+CiAgICAgICAgPC9kaXY+Cgog
ICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlm
eS1jb250ZW50OnNwYWNlLWJldHdlZW47Z2FwOjEycHgiPgogICAgICAgICAgPHNwYW4gY2xhc3M9
InYtc3ViIiBpZD0ic2V0dGluZ3MtY3ljbGUtbm90ZSI+5b2T5YmN6LSm5Y2V5ZGo5pyf77ya4oCU
PC9zcGFuPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1p
dCIgaWQ9InNldHRpbmdzLXN1Ym1pdCI+5L+d5a2Y6K6+572uPC9idXR0b24+CiAgICAgICAgPC9k
aXY+CiAgICAgIDwvZm9ybT4KICAgIDwvc2VjdGlvbj4KICA8L2Rpdj4KCiAgPCEtLSBSaWdodCBT
bGlkZS1vdmVyIE1hbmFnZSBEcmF3ZXIgLS0+CiAgPGRpdiBjbGFzcz0iZHJhd2VyLW1hc2siIGlk
PSJkcmF3ZXItbWFzayI+PC9kaXY+CiAgPGFzaWRlIGNsYXNzPSJkcmF3ZXIiIGlkPSJkcmF3ZXIi
IGFyaWEtbGFiZWw9IueuoeeQhueUqOaItyIgYXJpYS1oaWRkZW49InRydWUiPgogICAgPGRpdiBj
bGFzcz0iZHJhd2VyLWhlYWQiPgogICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAg
ICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE3cHg7d29yZC1icmVhazpicmVhay1hbGwiIGlk
PSJkLW5hbWUiPuKAlDwvc3Ryb25nPgogICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBpZD0iZC1y
b2xlIj7igJQ8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIg
dHlwZT0iYnV0dG9uIiBpZD0iZC1jbG9zZSI+5YWz6ZetPC9idXR0b24+CiAgICA8L2Rpdj4KCiAg
ICA8Zm9ybSBjbGFzcz0iZHJhd2VyLWZvcm0iIGlkPSJkcmF3ZXItZm9ybSI+CiAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLW5vdGUiPuWkh+azqO+8iOacgOWk
miA2NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkLW5v
dGUiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgog
ICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9y
PSJkLXF1b3RhIj7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJl
bD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1xdW90YSIgdHlwZT0ibnVtYmVy
IiBtaW49IjAiIHN0ZXA9IjAuMSIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAg
ICA8ZGl2IGNsYXNzPSJoZWxwIj7kv67mlLnpop3luqbkuI3kvJrmuIXpmaTlt7LnlKjmtYHph4/v
vJvosIPpq5jpop3luqblkI7lm6DotoXpop3lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3j
gII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAg
PGxhYmVsIGZvcj0iZC1tb2RlIj7orqLpmIXmqKHlvI/vvIjlkIzkuIDpk77mjqXvvIzliLfmlrDo
rqLpmIXljbPnlJ/mlYjvvIk8L2xhYmVsPgogICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBp
ZD0iZC1tb2RlIj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh5Zut5YWN5rWB
77yI5LyY5YWIIElQdjYgKyBRUS/lvq7kv6HliIbmtYHvvIk8L29wdGlvbj4KICAgICAgICAgIDxv
cHRpb24gdmFsdWU9Im5vcm1hbCI+5bi46KeE5YiG5rWB77yI5YWo6IqC54K5ICsg5Zu95YaF55u0
6L+eL+WbveWkluS7o+eQhu+8iTwvb3B0aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rp
dj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1leHAtZmllbGQiPgogICAgICAgIDxs
YWJlbCBmb3I9ImQtZXhwIj7liLDmnJ/ml6XmnJ/vvIjljJfkuqzml7bpl7QgVVRDKzjvvIzlkKvl
vZPlpKnvvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAg
ICA8aW5wdXQgY2xhc3M9ImlucHV0IGRhdGUtdHJpZ2dlciIgaWQ9ImQtZXhwIiB0eXBlPSJ0ZXh0
IiByZWFkb25seSBwbGFjZWhvbGRlcj0i5rC45LiN6L+H5pyf77yI54K55Ye76YCJ5oup5pel5pyf
77yJIiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20i
IHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZXhwLWNsZWFyIj7muIXpmaQ8L2J1dHRvbj4KICAgICAgICA8
L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7nlZnnqbrooajnpLrmsLjkuI3ov4fmnJ/v
vJvlu7bplb/liLDmnJ/ml6XlkI7lm6DliLDmnJ/lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLl
pI3jgII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAg
ICAgPGxhYmVsPue9kemAn+S4iumZkO+8iE1icHPvvIwwIOihqOekuuS4jemZkOmAn++8iTwvbGFi
ZWw+CiAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtZ3JpZCI+CiAgICAgICAgICA8ZGl2IGNsYXNz
PSJzcGVlZC1zdWIiPgogICAgICAgICAgICA8c3Bhbj7kuIvovb3kuIrpmZDvvIhNYnBz77yJPC9z
cGFuPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1kb3duLW1icHMiIHR5
cGU9Im51bWJlciIgbWluPSIwIiBtYXg9IjEwMDAwMCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0
bW9kZT0ibnVtZXJpYyI+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNw
ZWVkLXN1YiI+CiAgICAgICAgICAgIDxzcGFuPuS4iuS8oOS4iumZkO+8iE1icHPvvIk8L3NwYW4+
CiAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkLXVwLW1icHMiIHR5cGU9Im51
bWJlciIgbWluPSIwIiBtYXg9IjEwMDAwMCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0i
bnVtZXJpYyI+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNs
YXNzPSJwcmVzZXQtcm93IiBkYXRhLXNwZWVkLXRhcmdldD0iZCI+CiAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjAiIGRhdGEtdXA9
IjAiPuS4jemZkOmAnzwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNo
aXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MCIgZGF0YS11cD0iMjAiPjUwTSAvIDIwTTwv
YnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRv
biIgZGF0YS1kb3duPSIxMDAiIGRhdGEtdXA9IjUwIj4xMDBNIC8gNTBNPC9idXR0b24+CiAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249
IjIwMCIgZGF0YS11cD0iMTAwIj4yMDBNIC8gMTAwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRv
biBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MDAiIGRhdGEt
dXA9IjIwMCI+NTAwTSAvIDIwME08L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2
IGNsYXNzPSJoZWxwIiBpZD0iZC1zcGVlZC1oZWxwIj5IeXN0ZXJpYTIg5pyN5Yqh56uv5Y6f55Sf
56Gs6ZmQ6YCf77ybVFVJQyDkuIvovb3mlrnlkJHpgJrov4cgTGludXggdGMg6ZmQ6YCf44CCPC9k
aXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJl
bD7liIbphY0gSVDvvIjlpJrpgInvvIzlhajkuI3pgIkgPSDkvb/nlKjlhajpg6ggSVDvvIk8L2xh
YmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlwLXBpY2stbGlzdCIgaWQ9ImQtaXAtbGlzdCI+PC9k
aXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5Yu+6YCJ5ZCO5LuF5ZCR6K+l55So5oi35LiL
5Y+R5omA6YCJIElQIOiKgueCue+8jOW5tuiHquWKqOWwhummluS4qiBJUHY0IC8gSVB2NiDnu5Hl
rprkuLrni6znq4vlh7rnq5nlnLDlnYDjgII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8YnV0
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
ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsPue9kemAn+S4iumZkO+8iOWPr+mAie+8
jE1icHPvvIwwIOihqOekuuS4jemZkOmAn++8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0i
c3BlZWQtZ3JpZCI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAgICAgICAg
ICA8c3Bhbj7kuIvovb3kuIrpmZDvvIhNYnBz77yJPC9zcGFuPgogICAgICAgICAgICA8aW5wdXQg
Y2xhc3M9ImlucHV0IiBpZD0iYy1kb3duLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIwIiBtYXg9
IjEwMDAwMCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyI+CiAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1YiI+CiAgICAgICAgICAgIDxz
cGFuPuS4iuS8oOS4iumZkO+8iE1icHPvvIk8L3NwYW4+CiAgICAgICAgICAgIDxpbnB1dCBjbGFz
cz0iaW5wdXQiIGlkPSJjLXVwLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIwIiBtYXg9IjEwMDAw
MCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyI+CiAgICAgICAgICA8L2Rp
dj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJwcmVzZXQtcm93IiBkYXRhLXNw
ZWVkLXRhcmdldD0iYyI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWRvd249IjAiIGRhdGEtdXA9IjAiPuS4jemZkOmAnzwvYnV0dG9uPgog
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1k
b3duPSI1MCIgZGF0YS11cD0iMjAiPjUwTSAvIDIwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRv
biBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIxMDAiIGRhdGEt
dXA9IjUwIj4xMDBNIC8gNTBNPC9idXR0b24+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVz
ZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjIwMCIgZGF0YS11cD0iMTAwIj4yMDBN
IC8gMTAwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MDAiIGRhdGEtdXA9IjIwMCI+NTAwTSAvIDIwME08L2J1
dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxk
Ij4KICAgICAgICA8bGFiZWw+5YiG6YWNIElQ77yI5Y+v6YCJ77yM5YWo5LiN6YCJID0g5L2/55So
5YWo6YOoIElQ77yJPC9sYWJlbD4KICAgICAgICA8ZGl2IGNsYXNzPSJpcC1waWNrLWxpc3QiIGlk
PSJjLWlwLWxpc3QiPjwvZGl2PgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9n
LWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRh
LWNsb3NlPSJjcmVhdGUtZGlhbG9nIj7lj5bmtog8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNs
YXNzPSJidG4gcHJpbWFyeSIgdHlwZT0ic3VibWl0IiBpZD0iYy1zdWJtaXQiPuWIm+W7uueUqOaI
tzwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZm9ybT4KICA8L2RpYWxvZz4KCiAgPCEtLSBS
ZXNldCBDcmVkZW50aWFscyBDb25maXJtYXRpb24gRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9InJl
c2V0LWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBjbGFz
cz0iZGlhbG9nLXRpdGxlIj7ph43nva7orqLpmIXkuI7lr4bnoIE8L2gyPgogICAgICA8cCBjbGFz
cz0iZGlhbG9nLWNvcHkiIGlkPSJyZXNldC1jb3B5Ij48L3A+CiAgICAgIDxkaXYgY2xhc3M9ImRp
YWxvZy1hY3Rpb25zIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1jbG9zZT0icmVzZXQtZGlhbG9nIj7lj5bmtog8L2J1dHRvbj4KICAgICAgICA8YnV0dG9u
IGNsYXNzPSJidG4gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJyZXNldC1jb25maXJtIj7noa7o
rqTph43nva48L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8L2RpYWxvZz4KCiAg
PCEtLSBSZXNldCBDcmVkZW50aWFscyBSZXN1bHQgRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9InJl
c2V0LXJlc3VsdC1kaWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8
aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5paw6K6i6ZiF5bey55Sf5oiQPC9oMj4KICAgICAgPHAg
Y2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0icmVzZXQtcmVzdWx0LWNvcHkiPuaXp+iuoumYheWcsOWd
gOS4juiKgueCueWvhueggeW3sueri+WNs+WkseaViO+8jOivt+WwhuS4i+aWueaWsOiuoumYheWc
sOWdgOWPkee7meeUqOaIt+OAgjwvcD4KICAgICAgPGRpdiBjbGFzcz0ibW9uby1ib3giIGlkPSJy
ZXNldC1yZXN1bHQtdXJsIj48L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMi
PgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJy
ZXNldC1yZXN1bHQtZGlhbG9nIj7lhbPpl608L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNz
PSJidG4gcHJpbWFyeSIgdHlwZT0iYnV0dG9uIiBpZD0icmVzZXQtcmVzdWx0LWNvcHktYnRuIj7l
pI3liLbmlrDorqLpmIU8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8L2RpYWxv
Zz4KCiAgPCEtLSBEZWxldGUgQ29uZmlybWF0aW9uIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJk
ZWxldGUtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgyIGNs
YXNzPSJkaWFsb2ctdGl0bGUiPuWIoOmZpOeUqOaItzwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFs
b2ctY29weSIgaWQ9ImRlbGV0ZS1jb3B5Ij48L3A+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1h
Y3Rpb25zIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1j
bG9zZT0iZGVsZXRlLWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIGRhbmdlciIgdHlwZT0iYnV0dG9uIiBpZD0iZGVsZXRlLWNvbmZpcm0iPuehruiupOWI
oOmZpDwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8IS0t
IEltcG9ydCBEaXJlY3QgUnVsZXMgRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImltcG9ydC1kaWFs
b2ciIHN0eWxlPSJ3aWR0aDptaW4oNDgwcHgsIGNhbGMoMTAwJSAtIDI4cHgpKSI+CiAgICA8ZGl2
IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtqdXN0
aWZ5LWNvbnRlbnQ6c3BhY2UtYmV0d2VlbjthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+CiAg
ICAgICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiIGlkPSJpbXAtdGl0bGUiPuWvvOWFpeebtOi/
nuinhOWIme+8iOaUr+aMgei3qOWIhue7hO+8iTwvaDI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
YnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9ImltcG9ydC1kaWFsb2ciPuWFs+mXrTwv
YnV0dG9uPgogICAgICA8L2Rpdj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0iaW1w
LWRlc2MiPuaUr+aMgeS4gOasoeWvvOWFpeWFqOmDqCA0IOS4quWIhue7hO+8jOiHquWKqOaPkOWP
luagueWfn+WQjeWOu+mHje+8m+WIhue7hOWQjeWPr+Whq+S4reaWh+aIluiLseaWhyBJRO+8jOec
geeVpeWIhue7hOaXtum7mOiupOW9kuWFpeW9k+WJjeWIhue7hOOAgjwvcD4KICAgICAgPGRpdiBz
dHlsZT0iZGlzcGxheTpncmlkO2dhcDo4cHgiPgogICAgICAgIDxkaXYgY2xhc3M9ImltcC1ib3gi
PgogICAgICAgICAgPHN0cm9uZz4uY3N277yI5o6o6I2QIMK3IOi3qOWIhue7hOWFqOmHj+agvOW8
j++8iTwvc3Ryb25nPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iIHN0eWxlPSJt
YXJnaW4tdG9wOjNweCI+Z3JvdXAsZG9tYWluLGxhYmVsLGVuYWJsZWQ8YnI+5Lit5paH6K665paH
5bqTLGh0dHBzOi8vd3d3LmNua2kubmV0LOS4reWbveefpee9kSwxPGJyPmN1c3RvbSxsaWIubmV1
LmVkdS5jbizkuJzljJflpKflrablm77kuabppoYsMTwvZGl2PgogICAgICAgIDwvZGl2PgogICAg
ICAgIDxkaXYgY2xhc3M9ImltcC1ib3giPgogICAgICAgICAgPHN0cm9uZz4uanNvbu+8iOacrOaO
p+WItuWPsOOAjOWvvOWHuiBKU09O44CN5YWo6YeP5aSH5Lu977yJPC9zdHJvbmc+CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiIgc3R5bGU9Im1hcmdpbi10b3A6M3B4Ij7ljIXlkKsg
NCDkuKrliIbnu4TnmoTpooTorr7lvIDlhbPnirbmgIHkuI7lhajpg6jmlrDlop7op4TliJnvvIzl
j6/nm7TmjqXkuIDplK7lm57lr7w8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNs
YXNzPSJpbXAtYm94Ij4KICAgICAgICAgIDxzdHJvbmc+LnlhbWwgLyAueW1s77yIQ2xhc2gg6KeE
5YiZ5paH5Lu277yM5b2S5YWl5b2T5YmN5YiG57uE77yJPC9zdHJvbmc+CiAgICAgICAgICA8ZGl2
IGNsYXNzPSJzaXRlLWRvbWFpbiIgc3R5bGU9Im1hcmdpbi10b3A6M3B4Ij4tIERPTUFJTi1TVUZG
SVgsY25raS5uZXQ8YnI+LSBET01BSU4saWVlZXhwbG9yZS5pZWVlLm9yZzwvZGl2PgogICAgICAg
IDwvZGl2PgogICAgICA8L2Rpdj4KICAgICAgPGxhYmVsIHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxp
Z24taXRlbXM6Y2VudGVyO2dhcDo4cHg7Zm9udC1zaXplOjEycHg7Y29sb3I6dmFyKC0tdGV4dCk7
Y3Vyc29yOnBvaW50ZXI7cGFkZGluZzo4cHggMTBweDtib3JkZXItcmFkaXVzOjEwcHg7YmFja2dy
b3VuZDp2YXIoLS1zdXJmYWNlLTIpIj4KICAgICAgICA8aW5wdXQgdHlwZT0iY2hlY2tib3giIGlk
PSJpbXAtb3ZlcndyaXRlIiBzdHlsZT0id2lkdGg6MTVweDtoZWlnaHQ6MTVweDttYXJnaW46MDth
Y2NlbnQtY29sb3I6dmFyKC0tYWNjZW50KSI+CiAgICAgICAgPHNwYW4+PHN0cm9uZz7opobnm5bn
jrDmnInmlrDlop7op4TliJnvvIjmlbTmnLrov5jljp/vvIk8L3N0cm9uZz48c3BhbiBjbGFzcz0i
di1zdWIiIHN0eWxlPSJkaXNwbGF5OmJsb2NrO2ZvbnQtc2l6ZToxMXB4Ij7kuI3li77pgInliJnl
op7ph4/lkIjlubblubbmm7TmlrDlkIzln5/lkI3mnaHnm67vvJvli77pgInlsIbmuIXnqbrljp/m
nInmlrDlop7op4TliJnlubbmjInmlofku7bov5jljp88L3NwYW4+PC9zcGFuPgogICAgICA8L2xh
YmVsPgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyIgc3R5bGU9Imp1c3RpZnktY29u
dGVudDpzcGFjZS1iZXR3ZWVuIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9
ImJ1dHRvbiIgaWQ9ImltcC1jc3YtdHBsLWJ0biI+5LiL6L29IENTViDmqKHmnb88L2J1dHRvbj4K
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSBzbSIgdHlwZT0iYnV0dG9uIiBpZD0i
aW1wLXBpY2stZmlsZS1idG4iPumAieaLqeaWh+S7tuWvvOWFpTwvYnV0dG9uPgogICAgICA8L2Rp
dj4KICAgIDwvZGl2PgogIDwvZGlhbG9nPgoKICA8ZGl2IGNsYXNzPSJ0b2FzdCIgaWQ9InRvYXN0
IiBhcmlhLWxpdmU9InBvbGl0ZSI+PC9kaXY+CgogIDxzY3JpcHQ+CiAgICAoKCkgPT4gewogICAg
ICAndXNlIHN0cmljdCc7CgogICAgICBjb25zdCAkID0gc2VsID0+IGRvY3VtZW50LnF1ZXJ5U2Vs
ZWN0b3Ioc2VsKTsKICAgICAgY29uc3QgJCQgPSBzZWwgPT4gZG9jdW1lbnQucXVlcnlTZWxlY3Rv
ckFsbChzZWwpOwoKICAgICAgY29uc3QgY2FyZHNCb3ggPSAkKCcjY2FyZHMtYm94Jyk7CiAgICAg
IGNvbnN0IHRhYmxlQm94ID0gJCgnI3RhYmxlLWJveCcpOwogICAgICBjb25zdCB0YWJsZUJvZHkg
PSAkKCcjdGFibGUtYm9keScpOwogICAgICBjb25zdCBkcmF3ZXJNYXNrID0gJCgnI2RyYXdlci1t
YXNrJyk7CiAgICAgIGNvbnN0IGRyYXdlciA9ICQoJyNkcmF3ZXInKTsKICAgICAgY29uc3QgY3Jl
YXRlRGlhbG9nID0gJCgnI2NyZWF0ZS1kaWFsb2cnKTsKICAgICAgY29uc3QgcmVzZXREaWFsb2cg
PSAkKCcjcmVzZXQtZGlhbG9nJyk7CiAgICAgIGNvbnN0IHJlc2V0UmVzdWx0RGlhbG9nID0gJCgn
I3Jlc2V0LXJlc3VsdC1kaWFsb2cnKTsKICAgICAgY29uc3QgZGVsZXRlRGlhbG9nID0gJCgnI2Rl
bGV0ZS1kaWFsb2cnKTsKICAgICAgY29uc3QgaW1wb3J0RGlhbG9nID0gJCgnI2ltcG9ydC1kaWFs
b2cnKTsKICAgICAgY29uc3QgcnVsZXNOYXYgPSAkKCcjcnVsZXMtbmF2Jyk7CiAgICAgIGNvbnN0
IHJ1bGVzRGV0YWlsID0gJCgnI3J1bGVzLWRldGFpbCcpOwoKICAgICAgY29uc3Qgc3RhdGUgPSB7
CiAgICAgICAgdXNlcnM6IFtdLAogICAgICAgIGF2YWlsYWJsZUlwczogW10sCiAgICAgICAgdGNT
dXBwb3J0ZWQ6IGZhbHNlLAogICAgICAgIHRvZGF5Q246ICcnLAogICAgICAgIGFjdGl2ZVRhYjog
J21haW4nLAogICAgICAgIHZpZXdNb2RlOiAnY2FyZCcsCiAgICAgICAgZHJhd2VyVXNlcjogbnVs
bCwKICAgICAgICByZXNldFJlc3VsdFVybDogJycsCiAgICAgICAgYnVzeTogZmFsc2UsCiAgICAg
ICAgbG9hZGluZzogZmFsc2UsCiAgICAgICAgc3lzTG9hZGluZzogZmFsc2UsCiAgICAgICAgc2ln
bmF0dXJlOiAnJywKICAgICAgICB1c2Vyc0RpcmVjdFNpZzogJycsCiAgICAgICAgc2V0dGluZ3NI
eWRyYXRlZDogZmFsc2UsCiAgICAgICAgc2V0dGluZ3NEaXJ0eTogZmFsc2UsCiAgICAgICAgYXV0
b0Rpc2FibGU6IGZhbHNlLAogICAgICAgIHdhdmU6IEFycmF5KDYwKS5maWxsKDApLAogICAgICAg
IGhpc3RVc2VyOiAnJywKICAgICAgICBoaXN0VXNlclNpZzogJycsCiAgICAgICAgaGlzdExvYWRp
bmc6IGZhbHNlLAogICAgICAgIGhpc3RTZXJpZXM6IFtdLAogICAgICAgIGRyTG9hZGVkOiBmYWxz
ZSwKICAgICAgICBkckxvYWRpbmc6IGZhbHNlLAogICAgICAgIGRyU2F2aW5nOiBmYWxzZSwKICAg
ICAgICBkckNoZWNraW5nOiBmYWxzZSwKICAgICAgICBkckNoZWNrczoge30sCiAgICAgICAgZHJB
Y3RpdmVDYXQ6ICdjbl9wYXBlcnMnLAogICAgICAgIGRyRGF0YTogewogICAgICAgICAgcHJlc2V0
czoge30sCiAgICAgICAgICBlbmFibGVkX2dyb3VwczogWydjdXN0b20nXSwKICAgICAgICAgIGRp
c2FibGVkX2RvbWFpbnM6IFtdLAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IFtdLAogICAgICAg
ICAgYWxsX2dyb3VwczogWydjbl9wYXBlcnMnLCAnZW5fcGFwZXJzJywgJ2NhbXB1c19jb21tb24n
LCAnY3VzdG9tJ10KICAgICAgICB9CiAgICAgIH07CgogICAgICBsZXQgdG9hc3RUaW1lciA9IG51
bGw7CgogICAgICAvKiBUaGVtZSBwZXJzaXN0ZW5jZSAqLwogICAgICBmdW5jdGlvbiBhcHBseVRo
ZW1lKHRoZW1lKSB7CiAgICAgICAgY29uc3QgaXNEYXJrID0gdGhlbWUgPT09ICdkYXJrJzsKICAg
ICAgICBpZiAoaXNEYXJrKSBkb2N1bWVudC5kb2N1bWVudEVsZW1lbnQuc2V0QXR0cmlidXRlKCdk
YXRhLXRoZW1lJywgJ2RhcmsnKTsKICAgICAgICBlbHNlIGRvY3VtZW50LmRvY3VtZW50RWxlbWVu
dC5yZW1vdmVBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUnKTsKICAgICAgICAkKCcjdGhlbWUtYnRuJyku
dGV4dENvbnRlbnQgPSBpc0RhcmsgPyAn5rWF6ImyJyA6ICfmt7HoibInOwogICAgICAgIHRyeSB7
IGxvY2FsU3RvcmFnZS5zZXRJdGVtKCdzYl9hZG1pbl90aGVtZScsIGlzRGFyayA/ICdkYXJrJyA6
ICdsaWdodCcpOyB9IGNhdGNoIChfKSB7fQogICAgICB9CiAgICAgIHRyeSB7CiAgICAgICAgYXBw
bHlUaGVtZShsb2NhbFN0b3JhZ2UuZ2V0SXRlbSgnc2JfYWRtaW5fdGhlbWUnKSA9PT0gJ2Rhcmsn
ID8gJ2RhcmsnIDogJ2xpZ2h0Jyk7CiAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICBhcHBseVRo
ZW1lKCdsaWdodCcpOwogICAgICB9CiAgICAgICQoJyN0aGVtZS1idG4nKS5hZGRFdmVudExpc3Rl
bmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBpc0RhcmsgPSBkb2N1bWVudC5kb2N1
bWVudEVsZW1lbnQuZ2V0QXR0cmlidXRlKCdkYXRhLXRoZW1lJykgPT09ICdkYXJrJzsKICAgICAg
ICBhcHBseVRoZW1lKGlzRGFyayA/ICdsaWdodCcgOiAnZGFyaycpOwogICAgICB9KTsKICAgICAg
JCgnI2xvZ291dC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jICgpID0+IHsK
ICAgICAgICB0cnkgewogICAgICAgICAgYXdhaXQgcmVxdWVzdCgnL2xvZ291dCcsIHsgbWV0aG9k
OiAnUE9TVCcsIGJvZHk6ICd7fScgfSk7CiAgICAgICAgICB0b2FzdCgn5bey6YCA5Ye65b2T5YmN
5rWP6KeI5Zmo5Lya6K+dJyk7CiAgICAgICAgICBzZXRUaW1lb3V0KCgpID0+IGxvY2F0aW9uLnJl
bG9hZCgpLCA0MDApOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgdG9hc3QoZXJy
Lm1lc3NhZ2UsIHRydWUpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICAvKiBUYWIgbmF2aWdh
dGlvbiAqLwogICAgICBmdW5jdGlvbiBzd2l0Y2hUYWIodGFiSWQpIHsKICAgICAgICBzdGF0ZS5h
Y3RpdmVUYWIgPSB0YWJJZDsKICAgICAgICAkJCgnLnBpbGwtdGFiJykuZm9yRWFjaChidG4gPT4g
YnRuLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIGJ0bi5kYXRhc2V0LnRhYiA9PT0gdGFiSWQp
KTsKICAgICAgICAkJCgnLnZpZXcnKS5mb3JFYWNoKHZpZXcgPT4gdmlldy5jbGFzc0xpc3QudG9n
Z2xlKCdhY3RpdmUnLCB2aWV3LmlkID09PSBgdGFiLSR7dGFiSWR9YCkpOwogICAgICAgIGlmICh0
YWJJZCA9PT0gJ3J1bGVzJykgewogICAgICAgICAgaWYgKCFzdGF0ZS5kckxvYWRlZCkgbG9hZERp
cmVjdFJ1bGVzKCk7CiAgICAgICAgICBlbHNlIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAg
fQogICAgICB9CiAgICAgICQkKCcucGlsbC10YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzd2l0Y2hUYWIoYnRuLmRhdGFzZXQudGFiKSkpOwog
ICAgICAkKCcjZ290by1zZXR0aW5ncy1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgp
ID0+IHN3aXRjaFRhYignc2V0dGluZ3MnKSk7CgogICAgICAvKiBIZWxwZXJzICovCiAgICAgIGNv
bnN0IGVzY2FwZUh0bWwgPSB2YWwgPT4gU3RyaW5nKHZhbCA/PyAnJykucmVwbGFjZSgvWyY8PiIn
XS9nLCBjaCA9PiAoCiAgICAgICAgeyAnJic6ICcmYW1wOycsICc8JzogJyZsdDsnLCAnPic6ICcm
Z3Q7JywgJyInOiAnJnF1b3Q7JywgIiciOiAnJiMzOTsnIH1bY2hdCiAgICAgICkpOwoKICAgICAg
ZnVuY3Rpb24gZm9ybWF0Qnl0ZXModmFsKSB7CiAgICAgICAgY29uc3QgYnl0ZXMgPSBOdW1iZXIo
dmFsIHx8IDApOwogICAgICAgIGNvbnN0IHVuaXRzID0gWydCJywgJ0tCJywgJ01CJywgJ0dCJywg
J1RCJ107CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUoYnl0ZXMpIHx8IGJ5dGVzIDw9IDAp
IHJldHVybiAnMCBCJzsKICAgICAgICBjb25zdCBpZHggPSBNYXRoLm1pbihNYXRoLmZsb29yKE1h
dGgubG9nKGJ5dGVzKSAvIE1hdGgubG9nKDEwMjQpKSwgdW5pdHMubGVuZ3RoIC0gMSk7CiAgICAg
ICAgcmV0dXJuIGAkeyhieXRlcyAvICgxMDI0ICoqIGlkeCkpLnRvRml4ZWQoaWR4IDwgMyA/IDEg
OiAyKX0gJHt1bml0c1tpZHhdfWA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGZvcm1hdFNwZWVk
KHZhbCkgewogICAgICAgIGlmICh2YWwgPT09IG51bGwgfHwgdmFsID09PSB1bmRlZmluZWQpIHJl
dHVybiAn4oCUJzsKICAgICAgICBjb25zdCBicHMgPSBOdW1iZXIodmFsKTsKICAgICAgICBpZiAo
IU51bWJlci5pc0Zpbml0ZShicHMpIHx8IGJwcyA8IDApIHJldHVybiAn4oCUJzsKICAgICAgICBp
ZiAoYnBzIDwgMTAyNCkgcmV0dXJuIGAke01hdGgucm91bmQoYnBzKX0gQi9zYDsKICAgICAgICBy
ZXR1cm4gYCR7Zm9ybWF0Qnl0ZXMoYnBzKX0vc2A7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdl
dFRvZGF5Q24oKSB7CiAgICAgICAgaWYgKHN0YXRlLnRvZGF5Q24gJiYgL15cZHs0fS1cZHsyfS1c
ZHsyfSQvLnRlc3Qoc3RhdGUudG9kYXlDbikpIHJldHVybiBzdGF0ZS50b2RheUNuOwogICAgICAg
IHJldHVybiBuZXcgRGF0ZShEYXRlLm5vdygpICsgOCAqIDM2MDAgKiAxMDAwKS50b0lTT1N0cmlu
ZygpLnNsaWNlKDAsIDEwKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRVdGMoc3Ry
KSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0
ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gRGF0
ZS5VVEMoTnVtYmVyKG1bMV0pLCBOdW1iZXIobVsyXSkgLSAxLCBOdW1iZXIobVszXSkpOwogICAg
ICB9CgogICAgICBmdW5jdGlvbiBleHBpcnlCYWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1
c2VyLmlzX2FkbWluIHx8ICF1c2VyLmV4cGlyZXNfYXQpIHJldHVybiAnJzsKICAgICAgICBjb25z
dCBleHBNcyA9IHBhcnNlWW1kVXRjKHVzZXIuZXhwaXJlc19hdCk7CiAgICAgICAgY29uc3QgdG9k
YXlNcyA9IHBhcnNlWW1kVXRjKGdldFRvZGF5Q24oKSk7CiAgICAgICAgaWYgKGV4cE1zID09PSBu
dWxsIHx8IHRvZGF5TXMgPT09IG51bGwpIHsKICAgICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9
ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAg
ICAgICAgfQogICAgICAgIGNvbnN0IGRheXMgPSBNYXRoLnJvdW5kKChleHBNcyAtIHRvZGF5TXMp
IC8gODY0MDAwMDApOwogICAgICAgIGlmIChkYXlzIDwgMCkgcmV0dXJuIGA8c3BhbiBjbGFzcz0i
YmFkZ2UgZGFuZ2VyIj7lt7Lov4fmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9z
cGFuPmA7CiAgICAgICAgaWYgKGRheXMgPT09IDApIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdl
IHdhcm4iPuS7iuaXpeWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+
YDsKICAgICAgICBpZiAoZGF5cyA8PSA3KSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3YXJu
Ij4ke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX0gwrcg5YmpJHtkYXlzfeWkqTwvc3Bhbj5g
OwogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVIdG1s
KHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN0YXR1
c0JhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuZW5hYmxlZCkgcmV0dXJuICc8c3Bh
biBjbGFzcz0iYmFkZ2UgZ29vZCI+5ZCv55So5LitPC9zcGFuPic7CiAgICAgICAgY29uc3QgcmVh
c29uTWFwID0geyBtYW51YWw6ICfmiYvliqjlgZznlKgnLCBxdW90YTogJ+i2hemineWBnOeUqCcs
IGV4cGlyZWQ6ICfliLDmnJ/lgZznlKgnIH07CiAgICAgICAgY29uc3QgbGFiZWwgPSByZWFzb25N
YXBbdXNlci5kaXNhYmxlZF9yZWFzb25dIHx8ICflt7LlgZznlKgnOwogICAgICAgIHJldHVybiBg
PHNwYW4gY2xhc3M9ImJhZGdlIGRhbmdlciI+JHtsYWJlbH08L3NwYW4+YDsKICAgICAgfQoKICAg
ICAgZnVuY3Rpb24gbW9kZUJhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuc3ViX21v
ZGUgPT09ICdub3JtYWwnKSByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiPuW4uOin
hOWIhua1gTwvc3Bhbj4nOwogICAgICAgIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIj7moKHl
m63lhY3mtYE8L3NwYW4+JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc3BlZWRCYWRnZUh0bWwo
dXNlcikgewogICAgICAgIGNvbnN0IGRvd24gPSBOdW1iZXIodXNlci5kb3duX21icHMgfHwgMCk7
CiAgICAgICAgY29uc3QgdXAgPSBOdW1iZXIodXNlci51cF9tYnBzIHx8IDApOwogICAgICAgIGlm
IChkb3duIDw9IDAgJiYgdXAgPD0gMCkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IHBhcnRzID0g
W107CiAgICAgICAgaWYgKGRvd24gPiAwKSBwYXJ0cy5wdXNoKGDihpMke2Rvd259TWApOwogICAg
ICAgIGlmICh1cCA+IDApIHBhcnRzLnB1c2goYOKGkSR7dXB9TWApOwogICAgICAgIHJldHVybiBg
PHNwYW4gY2xhc3M9ImJhZGdlIHdhcm4iIHRpdGxlPSLnvZHpgJ/kuIrpmZDvvIhNYnBz77yJIj7p
mZDpgJ8gJHtwYXJ0cy5qb2luKCcgJyl9PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IGlwQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBjb25zdCBpcHMgPSBBcnJheS5pc0FycmF5KHVz
ZXIuYXNzaWduZWRfaXBzKSA/IHVzZXIuYXNzaWduZWRfaXBzIDogW107CiAgICAgICAgaWYgKCFp
cHMubGVuZ3RoKSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgdGl0bGUgPSBlc2NhcGVIdG1sKGDl
t7Lnu5HlrpogSVDvvJoke2lwcy5qb2luKCcsICcpfWApOwogICAgICAgIHJldHVybiBgPHNwYW4g
Y2xhc3M9ImJhZGdlIGFjY2VudCIgdGl0bGU9IiR7dGl0bGV9Ij7kuJPlsZ4gSVAgw5cke2lwcy5s
ZW5ndGh9PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlcklwUGlja2VyKGNv
bnRhaW5lciwgc2VsZWN0ZWRJcHMpIHsKICAgICAgICBpZiAoIWNvbnRhaW5lcikgcmV0dXJuOwog
ICAgICAgIGNvbnN0IHNlbGVjdGVkU2V0ID0gbmV3IFNldChBcnJheS5pc0FycmF5KHNlbGVjdGVk
SXBzKSA/IHNlbGVjdGVkSXBzIDogW10pOwogICAgICAgIGNvbnN0IGxpc3QgPSBbXTsKICAgICAg
ICBjb25zdCBzZWVuID0gbmV3IFNldCgpOwogICAgICAgIChzdGF0ZS5hdmFpbGFibGVJcHMgfHwg
W10pLmZvckVhY2goaXRlbSA9PiB7CiAgICAgICAgICBpZiAoaXRlbSAmJiBpdGVtLmlwICYmICFz
ZWVuLmhhcyhpdGVtLmlwKSkgewogICAgICAgICAgICBzZWVuLmFkZChpdGVtLmlwKTsKICAgICAg
ICAgICAgbGlzdC5wdXNoKHsgaXA6IGl0ZW0uaXAsIGZhbWlseTogaXRlbS5mYW1pbHkgPT09ICdp
cHY2JyA/ICdpcHY2JyA6ICdpcHY0JyB9KTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAg
ICBzZWxlY3RlZFNldC5mb3JFYWNoKGlwID0+IHsKICAgICAgICAgIGlmICghc2Vlbi5oYXMoaXAp
KSB7CiAgICAgICAgICAgIHNlZW4uYWRkKGlwKTsKICAgICAgICAgICAgbGlzdC5wdXNoKHsgaXAs
IGZhbWlseTogaXAuaW5jbHVkZXMoJzonKSA/ICdpcHY2JyA6ICdpcHY0JyB9KTsKICAgICAgICAg
IH0KICAgICAgICB9KTsKICAgICAgICBpZiAoIWxpc3QubGVuZ3RoKSB7CiAgICAgICAgICBjb250
YWluZXIuaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImlwLWVtcHR5Ij7mnKrmo4DmtYvliLDlj6/n
lKjlhaznvZEgSVDvvIzlsIbkvb/nlKjpu5jorqTlhajpg6joioLngrk8L2Rpdj4nOwogICAgICAg
ICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb250YWluZXIuaW5uZXJIVE1MID0gbGlzdC5t
YXAoaXRlbSA9PiB7CiAgICAgICAgICBjb25zdCBjaGVja2VkID0gc2VsZWN0ZWRTZXQuaGFzKGl0
ZW0uaXApID8gJyBjaGVja2VkJyA6ICcnOwogICAgICAgICAgY29uc3QgZmFtQ2xhc3MgPSBpdGVt
LmZhbWlseSA9PT0gJ2lwdjYnID8gJ2lwLWZhbSB2NicgOiAnaXAtZmFtJzsKICAgICAgICAgIGNv
bnN0IGZhbUxhYmVsID0gaXRlbS5mYW1pbHkgPT09ICdpcHY2JyA/ICdJUHY2JyA6ICdJUHY0JzsK
ICAgICAgICAgIHJldHVybiBgPGxhYmVsIGNsYXNzPSJpcC1waWNrLWl0ZW0iPjxpbnB1dCB0eXBl
PSJjaGVja2JveCIgdmFsdWU9IiR7ZXNjYXBlSHRtbChpdGVtLmlwKX0iJHtjaGVja2VkfT48c3Bh
biBjbGFzcz0iJHtmYW1DbGFzc30iPiR7ZmFtTGFiZWx9PC9zcGFuPjxzcGFuIGNsYXNzPSJpcC1h
ZGRyIj4ke2VzY2FwZUh0bWwoaXRlbS5pcCl9PC9zcGFuPjwvbGFiZWw+YDsKICAgICAgICB9KS5q
b2luKCcnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVhZElwUGlja2VyKGNvbnRhaW5lcikg
ewogICAgICAgIGlmICghY29udGFpbmVyKSByZXR1cm4gW107CiAgICAgICAgcmV0dXJuIEFycmF5
LmZyb20oY29udGFpbmVyLnF1ZXJ5U2VsZWN0b3JBbGwoJ2lucHV0W3R5cGU9ImNoZWNrYm94Il06
Y2hlY2tlZCcpKS5tYXAoZWwgPT4gZWwudmFsdWUpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBw
b3J0c1RleHQodXNlcikgewogICAgICAgIGNvbnN0IHBhcnRzID0gW2BIeTIgJHt1c2VyLmh5c3Rl
cmlhMl9wb3J0fWBdOwogICAgICAgIGlmICh1c2VyLnR1aWNfcG9ydCkgcGFydHMucHVzaChgVFVJ
QyAke3VzZXIudHVpY19wb3J0fWApOwogICAgICAgIHJldHVybiBwYXJ0cy5qb2luKCcgwrcgJyk7
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHF1b3RhUGFydHModXNlcikgewogICAgICAgIGNvbnN0
IHRvdGFsID0gTnVtYmVyKHVzZXIuZGlzcGxheV90b3RhbF9ieXRlcyB8fCAwKTsKICAgICAgICBj
b25zdCB1c2VkID0gTnVtYmVyKHVzZXIuZGlzcGxheV91c2VkX2J5dGVzIHx8IDApOwogICAgICAg
IGNvbnN0IHBjdCA9IHRvdGFsID4gMCA/IE1hdGgubWluKDEwMCwgKHVzZWQgLyB0b3RhbCkgKiAx
MDApIDogMDsKICAgICAgICBjb25zdCBsZXZlbCA9IHBjdCA+PSAxMDAgPyAnZGFuZ2VyJyA6IHBj
dCA+PSA4MCA/ICd3YXJuJyA6ICcnOwogICAgICAgIHJldHVybiB7IHRvdGFsLCB1c2VkLCBwY3Qs
IGxldmVsIH07CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHRvYXN0KG1zZywgaXNFcnJvciA9IGZh
bHNlKSB7CiAgICAgICAgY29uc3QgZWwgPSAkKCcjdG9hc3QnKTsKICAgICAgICBlbC50ZXh0Q29u
dGVudCA9IG1zZzsKICAgICAgICBlbC5jbGFzc05hbWUgPSBgdG9hc3Qgc2hvdyR7aXNFcnJvciA/
ICcgZXJyb3InIDogJyd9YDsKICAgICAgICBjbGVhclRpbWVvdXQodG9hc3RUaW1lcik7CiAgICAg
ICAgdG9hc3RUaW1lciA9IHNldFRpbWVvdXQoKCkgPT4geyBlbC5jbGFzc05hbWUgPSAndG9hc3Qn
OyB9LCAyODAwKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc2V0RXJyb3IobXNnID0gJycpIHsK
ICAgICAgICBjb25zdCBwYW5lbCA9ICQoJyNlcnJvci1wYW5lbCcpOwogICAgICAgIGNvbnN0IGRv
dCA9ICQoJyNjb25uLWRvdCcpOwogICAgICAgIHBhbmVsLnRleHRDb250ZW50ID0gbXNnOwogICAg
ICAgIHBhbmVsLnN0eWxlLmRpc3BsYXkgPSBtc2cgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAg
IGRvdC5jbGFzc0xpc3QudG9nZ2xlKCdlcnJvcicsIEJvb2xlYW4obXNnKSk7CiAgICAgIH0KCiAg
ICAgIGFzeW5jIGZ1bmN0aW9uIGNvcHlUZXh0KHRleHQsIHN1Y2Nlc3NNc2cpIHsKICAgICAgICB0
cnkgewogICAgICAgICAgaWYgKG5hdmlnYXRvci5jbGlwYm9hcmQgJiYgbmF2aWdhdG9yLmNsaXBi
b2FyZC53cml0ZVRleHQpIHsKICAgICAgICAgICAgYXdhaXQgbmF2aWdhdG9yLmNsaXBib2FyZC53
cml0ZVRleHQodGV4dCk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0aHJvdyBuZXcg
RXJyb3IoJ2ZhbGxiYWNrJyk7CiAgICAgICAgICB9CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykg
dG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICB9IGNhdGNo
IChfKSB7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBjb25zdCBhcmVhID0gZG9jdW1lbnQu
Y3JlYXRlRWxlbWVudCgndGV4dGFyZWEnKTsKICAgICAgICAgICAgYXJlYS52YWx1ZSA9IHRleHQ7
CiAgICAgICAgICAgIGFyZWEuc3R5bGUucG9zaXRpb24gPSAnZml4ZWQnOwogICAgICAgICAgICBh
cmVhLnN0eWxlLm9wYWNpdHkgPSAnMCc7CiAgICAgICAgICAgIGRvY3VtZW50LmJvZHkuYXBwZW5k
Q2hpbGQoYXJlYSk7CiAgICAgICAgICAgIGFyZWEuc2VsZWN0KCk7CiAgICAgICAgICAgIGRvY3Vt
ZW50LmV4ZWNDb21tYW5kKCdjb3B5Jyk7CiAgICAgICAgICAgIGFyZWEucmVtb3ZlKCk7CiAgICAg
ICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAgICAgICAgcmV0
dXJuIHRydWU7CiAgICAgICAgICB9IGNhdGNoIChfXykgewogICAgICAgICAgICB0b2FzdCgn5aSN
5Yi25aSx6LSl77yM6K+35omL5Yqo5aSN5Yi2JywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybiBm
YWxzZTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9u
IHJlcXVlc3QocGF0aCwgb3B0aW9ucyA9IHt9KSB7CiAgICAgICAgY29uc3QgaGVhZGVycyA9IHsg
QWNjZXB0OiAnYXBwbGljYXRpb24vanNvbicsIC4uLihvcHRpb25zLmhlYWRlcnMgfHwge30pIH07
CiAgICAgICAgaWYgKG9wdGlvbnMubWV0aG9kICYmIG9wdGlvbnMubWV0aG9kICE9PSAnR0VUJykg
ewogICAgICAgICAgaGVhZGVyc1snWC1TQi1BZG1pbiddID0gJzEnOwogICAgICAgICAgaGVhZGVy
c1snQ29udGVudC1UeXBlJ10gPSAnYXBwbGljYXRpb24vanNvbic7CiAgICAgICAgfQogICAgICAg
IGNvbnN0IHJlc3AgPSBhd2FpdCBmZXRjaChgL2FkbWluL2FwaSR7cGF0aH1gLCB7CiAgICAgICAg
ICBjYWNoZTogJ25vLXN0b3JlJywKICAgICAgICAgIGNyZWRlbnRpYWxzOiAnc2FtZS1vcmlnaW4n
LAogICAgICAgICAgLi4ub3B0aW9ucywKICAgICAgICAgIGhlYWRlcnMKICAgICAgICB9KTsKICAg
ICAgICBsZXQgZGF0YSA9IHt9OwogICAgICAgIHRyeSB7IGRhdGEgPSBhd2FpdCByZXNwLmpzb24o
KTsgfSBjYXRjaCAoXykge30KICAgICAgICBpZiAoIXJlc3Aub2spIHRocm93IG5ldyBFcnJvcihk
YXRhLmVycm9yIHx8IGDor7fmsYLlpLHotKXvvIgke3Jlc3Auc3RhdHVzfe+8iWApOwogICAgICAg
IHJldHVybiBkYXRhOwogICAgICB9CgogICAgICAvKiBSZW5kZXIgNjAtc2Vjb25kIFdhdmVmb3Jt
IFNWRyAqLwogICAgICBmdW5jdGlvbiBkcmF3V2F2ZSgpIHsKICAgICAgICBjb25zdCBzdmcgPSAk
KCcjbWluaS13YXZlJyk7CiAgICAgICAgY29uc3QgdyA9IDQ4MCwgaCA9IDU4LCBwYWRUb3AgPSA2
LCBwYWRCb3QgPSA0OwogICAgICAgIGNvbnN0IHBlYWsgPSBNYXRoLm1heCgxMDI0LCAuLi5zdGF0
ZS53YXZlKTsKICAgICAgICBjb25zdCBwdHMgPSBzdGF0ZS53YXZlLm1hcCgodiwgaSkgPT4gewog
ICAgICAgICAgY29uc3QgeCA9IChpICogdyAvIChzdGF0ZS53YXZlLmxlbmd0aCAtIDEpKS50b0Zp
eGVkKDEpOwogICAgICAgICAgY29uc3QgeSA9IChoIC0gcGFkQm90IC0gKE1hdGgubWF4KDAsIHYp
IC8gcGVhaykgKiAoaCAtIHBhZFRvcCAtIHBhZEJvdCkpLnRvRml4ZWQoMSk7CiAgICAgICAgICBy
ZXR1cm4gW3gsIHldOwogICAgICAgIH0pOwogICAgICAgIGNvbnN0IGQgPSBwdHMubWFwKChwLCBp
KSA9PiBgJHtpID8gJ0wnIDogJ00nfSR7cFswXX0sJHtwWzFdfWApLmpvaW4oJyAnKTsKICAgICAg
ICBjb25zdCBhcmVhID0gYCR7ZH0gTCR7d30sJHtofSBMMCwke2h9IFpgOwogICAgICAgIHN2Zy5p
bm5lckhUTUwgPSBgPHBhdGggZD0iJHthcmVhfSIgZmlsbD0idmFyKC0tYWNjZW50KSIgb3BhY2l0
eT0iMC4xMiIvPjxwYXRoIGQ9IiR7ZH0iIGZpbGw9Im5vbmUiIHN0cm9rZT0idmFyKC0tYWNjZW50
KSIgc3Ryb2tlLXdpZHRoPSIyIiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9p
bj0icm91bmQiLz5gOwogICAgICAgIGNvbnN0IG1heE9ic2VydmVkID0gTWF0aC5tYXgoLi4uc3Rh
dGUud2F2ZSk7CiAgICAgICAgJCgnI3dhdmUtbWV0YScpLnRleHRDb250ZW50ID0gYOWFqOS9k+eU
qOaIt+S4iuS8oOS4juS4i+i9veWQiOiuoSDCtyA2MOenkuWzsOWAvCAke2Zvcm1hdFNwZWVkKG1h
eE9ic2VydmVkKX1gOwogICAgICB9CgogICAgICAvKiAzMC1kYXkgRGFpbHkgVHJhZmZpYyBIaXN0
b3J5IFNWRyBCYXIgQ2hhcnQgKDYwcyBwb2xsaW5nKSAqLwogICAgICBmdW5jdGlvbiBzeW5jSGlz
dG9yeVVzZXJPcHRpb25zKCkgewogICAgICAgIGNvbnN0IHNlbGVjdCA9ICQoJyNoaXN0LXVzZXIt
c2VsZWN0Jyk7CiAgICAgICAgY29uc3Qgc2lnID0gc3RhdGUudXNlcnMubWFwKHUgPT4gYCR7dS51
c2VybmFtZX06JHt1Lm5vdGUgfHwgJyd9YCkuam9pbignfCcpOwogICAgICAgIGlmIChzaWcgPT09
IHN0YXRlLmhpc3RVc2VyU2lnKSByZXR1cm47CiAgICAgICAgc3RhdGUuaGlzdFVzZXJTaWcgPSBz
aWc7CiAgICAgICAgY29uc3QgcHJldiA9IHN0YXRlLmhpc3RVc2VyOwogICAgICAgIGNvbnN0IHN0
aWxsRXhpc3RzID0gIXByZXYgfHwgc3RhdGUudXNlcnMuc29tZSh1ID0+IHUudXNlcm5hbWUgPT09
IHByZXYpOwogICAgICAgIGNvbnN0IG5leHRWYWwgPSBzdGlsbEV4aXN0cyA/IHByZXYgOiAnJzsK
ICAgICAgICBzZWxlY3QuaW5uZXJIVE1MID0gJzxvcHRpb24gdmFsdWU9IiI+5YWo5pyN5oC76K6h
PC9vcHRpb24+JyArIHN0YXRlLnVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0IGxhYmVs
ID0gdS5ub3RlID8gYCR7dS51c2VybmFtZX3vvIgke3Uubm90ZX3vvIlgIDogdS51c2VybmFtZTsK
ICAgICAgICAgIHJldHVybiBgPG9wdGlvbiB2YWx1ZT0iJHtlc2NhcGVIdG1sKHUudXNlcm5hbWUp
fSI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L29wdGlvbj5gOwogICAgICAgIH0pLmpvaW4oJycpOwog
ICAgICAgIHN0YXRlLmhpc3RVc2VyID0gbmV4dFZhbDsKICAgICAgICBzZWxlY3QudmFsdWUgPSBu
ZXh0VmFsOwogICAgICAgIGlmICghc3RpbGxFeGlzdHMpIGxvYWRIaXN0b3J5KCk7CiAgICAgIH0K
CiAgICAgIGZ1bmN0aW9uIHJlbmRlckhpc3RvcnlDaGFydChkYXRhKSB7CiAgICAgICAgY29uc3Qg
c2VyaWVzID0gQXJyYXkuaXNBcnJheShkYXRhLnNlcmllcykgPyBkYXRhLnNlcmllcyA6IFtdOwog
ICAgICAgIHN0YXRlLmhpc3RTZXJpZXMgPSBzZXJpZXM7CiAgICAgICAgJCgnI2hpc3QtdG90YWwt
YmFkZ2UnKS50ZXh0Q29udGVudCA9IGDlkIjorqEgJHtmb3JtYXRCeXRlcyhkYXRhLnRvdGFsX3Vz
ZWRfYnl0ZXMgfHwgMCl9YDsKICAgICAgICBjb25zdCBzdmcgPSAkKCcjaGlzdC1zdmcnKTsKICAg
ICAgICBjb25zdCB0aXAgPSAkKCcjaGlzdC10b29sdGlwJyk7CiAgICAgICAgdGlwLmNsYXNzTGlz
dC5yZW1vdmUoJ3Nob3cnKTsKCiAgICAgICAgY29uc3QgdyA9IDQ4MCwgaCA9IDExMiwgcGFkTCA9
IDQ2LCBwYWRSID0gNiwgcGFkVCA9IDEwLCBwYWRCID0gMTg7CiAgICAgICAgY29uc3QgcGxvdFcg
PSB3IC0gcGFkTCAtIHBhZFI7CiAgICAgICAgY29uc3QgcGxvdEggPSBoIC0gcGFkVCAtIHBhZEI7
CiAgICAgICAgY29uc3QgYmFzZVkgPSBwYWRUICsgcGxvdEg7CgogICAgICAgIGlmICghc2VyaWVz
Lmxlbmd0aCkgewogICAgICAgICAgc3ZnLmlubmVySFRNTCA9IGA8bGluZSB4MT0iJHtwYWRMfSIg
eTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIo
LS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+CiAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAr
IHBsb3RXIC8gMn0iIHk9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHRleHQtYW5jaG9yPSJtaWRkbGUi
IGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMSI+6L+RIDMwIOWkqeaaguaXoOa1gemH
j+iusOW9lTwvdGV4dD5gOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY29u
c3QgbWF4VmFsID0gTWF0aC5tYXgoMCwgLi4uc2VyaWVzLm1hcChkID0+IE51bWJlcihkLnVzZWRf
Ynl0ZXMgfHwgMCkpKTsKICAgICAgICBjb25zdCBhbGxaZXJvID0gbWF4VmFsIDw9IDA7CiAgICAg
ICAgY29uc3QgbiA9IHNlcmllcy5sZW5ndGg7CiAgICAgICAgY29uc3Qgc2xvdCA9IHBsb3RXIC8g
bjsKICAgICAgICBjb25zdCBiYXJXID0gTWF0aC5tYXgoNSwgTWF0aC5taW4oMTAsIHNsb3QgLSA0
KSk7CgogICAgICAgIGNvbnN0IGd1aWRlcyA9IFsKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRM
fSIgeTE9IiR7cGFkVH0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7cGFkVH0iIHN0cm9rZT0idmFy
KC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+YCwKICAg
ICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHgyPSIk
e3cgLSBwYWRSfSIgeTI9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHN0cm9rZT0idmFyKC0tbGluZSki
IHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+YCwKICAgICAgICAgIGA8
bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke2Jh
c2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+YAogICAgICAgIF07
CgogICAgICAgIGNvbnN0IHlMYWJlbHMgPSBhbGxaZXJvCiAgICAgICAgICA/IGA8dGV4dCB4PSIk
e3BhZEwgLSA1fSIgeT0iJHtiYXNlWSArIDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIo
LS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPjAgQjwvdGV4dD5gCiAgICAgICAgICA6IGA8dGV4dCB4
PSIke3BhZEwgLSA1fSIgeT0iJHtwYWRUICsgNH0iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZh
cigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKG1heFZh
bCkpfTwvdGV4dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke3BhZFQg
KyBwbG90SCAvIDIgKyAzfSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBm
b250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMobWF4VmFsIC8gMikpfTwvdGV4
dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke2Jhc2VZICsgM30iIHRl
eHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+MDwvdGV4
dD5gOwoKICAgICAgICBjb25zdCB4SW5kaWNlcyA9IEFycmF5LmZyb20obmV3IFNldChbMCwgTWF0
aC5mbG9vcigobiAtIDEpIC8gMiksIG4gLSAxXSkpOwogICAgICAgIGNvbnN0IHhMYWJlbHMgPSB4
SW5kaWNlcy5tYXAoaWR4ID0+IHsKICAgICAgICAgIGNvbnN0IGN4ID0gcGFkTCArIGlkeCAqIHNs
b3QgKyBzbG90IC8gMjsKICAgICAgICAgIGNvbnN0IGFuY2hvciA9IGlkeCA9PT0gMCA/ICdzdGFy
dCcgOiBpZHggPT09IG4gLSAxID8gJ2VuZCcgOiAnbWlkZGxlJzsKICAgICAgICAgIGNvbnN0IHhQ
b3MgPSBpZHggPT09IDAgPyBwYWRMIDogaWR4ID09PSBuIC0gMSA/ICh3IC0gcGFkUikgOiBjeDsK
ICAgICAgICAgIGNvbnN0IGxhYmVsID0gU3RyaW5nKHNlcmllc1tpZHhdLmRheSB8fCAnJykuc2xp
Y2UoNSk7CiAgICAgICAgICByZXR1cm4gYDx0ZXh0IHg9IiR7eFBvcy50b0ZpeGVkKDEpfSIgeT0i
JHtoIC0gM30iIHRleHQtYW5jaG9yPSIke2FuY2hvcn0iIGZpbGw9InZhcigtLW11dGVkKSIgZm9u
dC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L3RleHQ+YDsKICAgICAgICB9KS5qb2lu
KCcnKTsKCiAgICAgICAgY29uc3QgYmFycyA9IHNlcmllcy5tYXAoKGl0ZW0sIGkpID0+IHsKICAg
ICAgICAgIGNvbnN0IHZhbCA9IE51bWJlcihpdGVtLnVzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAg
ICBjb25zdCB4ID0gcGFkTCArIGkgKiBzbG90ICsgKHNsb3QgLSBiYXJXKSAvIDI7CiAgICAgICAg
ICBjb25zdCBiaCA9IGFsbFplcm8gPyAyIDogKHZhbCA+IDAgPyBNYXRoLm1heCgzLCAodmFsIC8g
bWF4VmFsKSAqIChwbG90SCAtIDIpKSA6IDIpOwogICAgICAgICAgY29uc3QgeSA9IGJhc2VZIC0g
Ymg7CiAgICAgICAgICBjb25zdCBpc1plcm8gPSB2YWwgPD0gMDsKICAgICAgICAgIGNvbnN0IHJ4
ID0gaXNaZXJvID8gMSA6IDIuNTsKICAgICAgICAgIHJldHVybiBgPHJlY3QgY2xhc3M9Imhpc3Qt
YmFyJHtpc1plcm8gPyAnIHplcm8nIDogJyd9IiBkYXRhLWhpc3QtYmFyPSIke2l9IiB4PSIke3gu
dG9GaXhlZCgxKX0iIHk9IiR7eS50b0ZpeGVkKDEpfSIgd2lkdGg9IiR7YmFyVy50b0ZpeGVkKDEp
fSIgaGVpZ2h0PSIke2JoLnRvRml4ZWQoMSl9IiByeD0iJHtyeH0iLz4KICAgICAgICAgICAgPHJl
Y3QgY2xhc3M9Imhpc3QtaGl0IiBkYXRhLWhpc3QtaWR4PSIke2l9IiB4PSIkeyhwYWRMICsgaSAq
IHNsb3QpLnRvRml4ZWQoMSl9IiB5PSIke3BhZFR9IiB3aWR0aD0iJHtzbG90LnRvRml4ZWQoMSl9
IiBoZWlnaHQ9IiR7cGxvdEh9Ii8+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29u
c3QgZW1wdHlIaW50ID0gYWxsWmVybwogICAgICAgICAgPyBgPHRleHQgeD0iJHtwYWRMICsgcGxv
dFcgLyAyfSIgeT0iJHtwYWRUICsgcGxvdEggLyAyIC0gMn0iIHRleHQtYW5jaG9yPSJtaWRkbGUi
IGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMSI+6L+RIDMwIOWkqeaaguaXoOa1gemH
j+iusOW9lTwvdGV4dD5gCiAgICAgICAgICA6ICcnOwoKICAgICAgICBzdmcuaW5uZXJIVE1MID0g
YCR7Z3VpZGVzLmpvaW4oJycpfSR7eUxhYmVsc30ke3hMYWJlbHN9JHtiYXJzfSR7ZW1wdHlIaW50
fWA7CiAgICAgIH0KCiAgICAgIGxldCBoaXN0UmVxU2VxID0gMDsKICAgICAgYXN5bmMgZnVuY3Rp
b24gbG9hZEhpc3RvcnkoZm9yY2UgPSBmYWxzZSkgewogICAgICAgIGlmIChzdGF0ZS5oaXN0TG9h
ZGluZyAmJiAhZm9yY2UpIHJldHVybjsKICAgICAgICBjb25zdCBzZXEgPSArK2hpc3RSZXFTZXE7
CiAgICAgICAgc3RhdGUuaGlzdExvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAg
ICBjb25zdCBxID0gc3RhdGUuaGlzdFVzZXIgPyBgJnVzZXJuYW1lPSR7ZW5jb2RlVVJJQ29tcG9u
ZW50KHN0YXRlLmhpc3RVc2VyKX1gIDogJyc7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQg
cmVxdWVzdChgL2hpc3Rvcnk/ZGF5cz0zMCR7cX1gKTsKICAgICAgICAgIGlmIChzZXEgPT09IGhp
c3RSZXFTZXEpIHJlbmRlckhpc3RvcnlDaGFydChkYXRhKTsKICAgICAgICB9IGNhdGNoIChfKSB7
CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0UmVxU2VxKSAkKCcjaGlzdC10b3RhbC1iYWRnZScp
LnRleHRDb250ZW50ID0gJ+WKoOi9veWksei0pSc7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAg
ICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEpIHN0YXRlLmhpc3RMb2FkaW5nID0gZmFsc2U7CiAg
ICAgICAgfQogICAgICB9CgogICAgICAkKCcjaGlzdC11c2VyLXNlbGVjdCcpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAgIHN0YXRlLmhpc3RVc2VyID0gZS50YXJnZXQu
dmFsdWU7CiAgICAgICAgbG9hZEhpc3RvcnkodHJ1ZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2hp
c3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcignbW91c2Vtb3ZlJywgZSA9PiB7CiAgICAgICAgY29u
c3QgaGl0ID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtaGlzdC1pZHhdJyk7CiAgICAgICAgY29u
c3QgdGlwID0gJCgnI2hpc3QtdG9vbHRpcCcpOwogICAgICAgIGlmICghaGl0KSB7CiAgICAgICAg
ICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgnc2hvdycpOwogICAgICAgICAgJCQoJyNoaXN0LXN2ZyAu
aGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZl
JykpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBpZHggPSBOdW1i
ZXIoaGl0LmRhdGFzZXQuaGlzdElkeCk7CiAgICAgICAgY29uc3QgaXRlbSA9IHN0YXRlLmhpc3RT
ZXJpZXNbaWR4XTsKICAgICAgICBpZiAoIWl0ZW0pIHJldHVybjsKICAgICAgICAkJCgnI2hpc3Qt
c3ZnIC5oaXN0LWJhci5hY3RpdmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdh
Y3RpdmUnKSk7CiAgICAgICAgY29uc3QgYmFyID0gJChgI2hpc3Qtc3ZnIFtkYXRhLWhpc3QtYmFy
PSIke2lkeH0iXWApOwogICAgICAgIGlmIChiYXIpIGJhci5jbGFzc0xpc3QuYWRkKCdhY3RpdmUn
KTsKICAgICAgICB0aXAuaW5uZXJIVE1MID0gYDxkaXYgc3R5bGU9ImZvbnQtd2VpZ2h0OjcwMDtt
YXJnaW4tYm90dG9tOjJweCI+JHtlc2NhcGVIdG1sKGl0ZW0uZGF5KX08L2Rpdj4KICAgICAgICAg
IDxkaXY+5oC76K6h77yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0udXNlZF9ieXRlcykp
fTwvZGl2PgogICAgICAgICAgPGRpdj7kuIrkvKDvvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMo
aXRlbS51cGxvYWRfYnl0ZXMpKX0gwrcg5LiL6L2977yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVz
KGl0ZW0uZG93bmxvYWRfYnl0ZXMpKX08L2Rpdj5gOwogICAgICAgIHRpcC5jbGFzc0xpc3QuYWRk
KCdzaG93Jyk7CiAgICAgICAgY29uc3Qgd3JhcFJlY3QgPSAkKCcjaGlzdC13cmFwJykuZ2V0Qm91
bmRpbmdDbGllbnRSZWN0KCk7CiAgICAgICAgY29uc3QgdGlwVyA9IHRpcC5vZmZzZXRXaWR0aCB8
fCAxNjA7CiAgICAgICAgY29uc3QgcmF0aW8gPSAoaWR4ICsgMC41KSAvIE1hdGgubWF4KDEsIHN0
YXRlLmhpc3RTZXJpZXMubGVuZ3RoKTsKICAgICAgICBjb25zdCBhcHByb3hYID0gNDYgKyByYXRp
byAqICh3cmFwUmVjdC53aWR0aCAtIDUyKTsKICAgICAgICBjb25zdCBsZWZ0ID0gcmF0aW8gPiAw
LjU1CiAgICAgICAgICA/IE1hdGgubWF4KDQsIGFwcHJveFggLSB0aXBXIC0gMTApCiAgICAgICAg
ICA6IE1hdGgubWF4KDQsIE1hdGgubWluKHdyYXBSZWN0LndpZHRoIC0gdGlwVyAtIDQsIGFwcHJv
eFggKyAxMCkpOwogICAgICAgIHRpcC5zdHlsZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0KX1w
eGA7CiAgICAgIH0pOwoKICAgICAgJCgnI2hpc3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcignbW91
c2VsZWF2ZScsICgpID0+IHsKICAgICAgICAkKCcjaGlzdC10b29sdGlwJykuY2xhc3NMaXN0LnJl
bW92ZSgnc2hvdycpOwogICAgICAgICQkKCcjaGlzdC1zdmcgLmhpc3QtYmFyLmFjdGl2ZScpLmZv
ckVhY2goYiA9PiBiLmNsYXNzTGlzdC5yZW1vdmUoJ2FjdGl2ZScpKTsKICAgICAgfSk7CgogICAg
ICBkcmF3V2F2ZSgpOwoKICAgICAgLyogVXBkYXRlIGR5bmFtaWMgbWV0cmljcyBpbnNpZGUgZXhp
c3RpbmcgY2FyZC9yb3cgKi8KICAgICAgZnVuY3Rpb24gdXBkYXRlTmV0QmFkZ2UoY29udGFpbmVy
LCB1c2VyKSB7CiAgICAgICAgY29uc3QgZWwgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcignW2Rh
dGEtZmllbGQ9Im5ldC1iYWRnZSJdJyk7CiAgICAgICAgaWYgKCFlbCkgcmV0dXJuOwogICAgICAg
IGNvbnN0IHN0YWNrID0gdXNlci5hY2Nlc3Nfc3RhY2sgfHwgJ2lkbGUnOwogICAgICAgIGNvbnN0
IGxhc3QgPSB1c2VyLmxhc3RfYWNjZXNzX3N0YWNrIHx8ICcnOwogICAgICAgIGNvbnN0IGtleSA9
IGAke3N0YWNrfToke2xhc3R9YDsKICAgICAgICBpZiAoZWwuZGF0YXNldC5uZXRLZXkgPT09IGtl
eSkgcmV0dXJuOwogICAgICAgIGVsLmRhdGFzZXQubmV0S2V5ID0ga2V5OwogICAgICAgIGlmIChz
dGFjayA9PT0gJ2lwdjYnKSB7CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5l
dC12Nic7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICdJUHY2JzsKICAgICAgICAgIGVsLnRp
dGxlID0gJ+W9k+WJjemAmui/hyBJUHY2IOaOpeWFpSc7CiAgICAgICAgfSBlbHNlIGlmIChzdGFj
ayA9PT0gJ2lwdjQnKSB7CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC12
NCc7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICdJUHY0JzsKICAgICAgICAgIGVsLnRpdGxl
ID0gJ+W9k+WJjemAmui/hyBJUHY0IOaOpeWFpSc7CiAgICAgICAgfSBlbHNlIGlmIChzdGFjayA9
PT0gJ2R1YWwnKSB7CiAgICAgICAgICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC1kdWFs
JzsKICAgICAgICAgIGVsLnRleHRDb250ZW50ID0gJ+WPjOagiCB2NCt2Nic7CiAgICAgICAgICBl
bC50aXRsZSA9ICflvZPliY3lkIzml7blrZjlnKggSVB2NCDkuI4gSVB2NiDmtYHph48nOwogICAg
ICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBsYXN0TWFwID0geyBpcHY2OiAnSVB2NicsIGlw
djQ6ICdJUHY0JywgZHVhbDogJ+WPjOagiCcgfTsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICdu
ZXQtYmFkZ2UgbmV0LWlkbGUnOwogICAgICAgICAgZWwudGV4dENvbnRlbnQgPSAn56m66ZeyJzsK
ICAgICAgICAgIGVsLnRpdGxlID0gYOi2hei/hyA2MCDnp5Lml6DmtYHph48gwrcg5LiK5qyh5o6l
5YWl77yaJHtsYXN0TWFwW2xhc3RdIHx8ICfmmoLml6DorrDlvZUnfWA7CiAgICAgICAgfQogICAg
ICB9CgogICAgICBmdW5jdGlvbiBmaWxsVXNlck5vZGUoY29udGFpbmVyLCB1c2VyKSB7CiAgICAg
ICAgY29uc3QgcSA9IHF1b3RhUGFydHModXNlcik7CiAgICAgICAgY29uc3Qgc2V0VHh0ID0gKGZp
ZWxkLCB2YWwpID0+IHsKICAgICAgICAgIGNvbnN0IGVsID0gY29udGFpbmVyLnF1ZXJ5U2VsZWN0
b3IoYFtkYXRhLWZpZWxkPSIke2ZpZWxkfSJdYCk7CiAgICAgICAgICBpZiAoZWwpIGVsLnRleHRD
b250ZW50ID0gdmFsOwogICAgICAgIH07CiAgICAgICAgdXBkYXRlTmV0QmFkZ2UoY29udGFpbmVy
LCB1c2VyKTsKICAgICAgICBzZXRUeHQoJ3NwZWVkJywgZm9ybWF0U3BlZWQodXNlci5zcGVlZF9i
cHMpKTsKICAgICAgICBzZXRUeHQoJ3VwbG9hZCcsIGZvcm1hdEJ5dGVzKHVzZXIudXBsb2FkX2J5
dGVzKSk7CiAgICAgICAgc2V0VHh0KCdkb3dubG9hZCcsIGZvcm1hdEJ5dGVzKHVzZXIuZG93bmxv
YWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ3VwZG93bicsIGAke2Zvcm1hdEJ5dGVzKHVzZXIu
dXBsb2FkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKHVzZXIuZG93bmxvYWRfYnl0ZXMpfWApOwog
ICAgICAgIHNldFR4dCgndXNlZCcsIGZvcm1hdEJ5dGVzKHVzZXIudXNlZF9ieXRlcykpOwogICAg
ICAgIHNldFR4dCgncXVvdGEtbGVmdCcsIHVzZXIudXNlc19zZXJ2ZXJfcXVvdGEKICAgICAgICAg
ID8gYOWFseS6q+axoOW3sueUqCAke2Zvcm1hdEJ5dGVzKHEudXNlZCl9YAogICAgICAgICAgOiBg
5pys5pyI5bey55SoICR7Zm9ybWF0Qnl0ZXMocS51c2VkKX1gKTsKICAgICAgICBzZXRUeHQoJ3F1
b3RhLXJpZ2h0JywgdXNlci51c2VzX3NlcnZlcl9xdW90YQogICAgICAgICAgPyBg5YWx5LqrICR7
Zm9ybWF0Qnl0ZXMocS50b3RhbCl9IMK3IOWJqeS9mSAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxh
eV9yZW1haW5pbmdfYnl0ZXMpfWAKICAgICAgICAgIDogYOmZkOminSAke2Zvcm1hdEJ5dGVzKHEu
dG90YWwpfSDCtyDliankvZkgJHtmb3JtYXRCeXRlcyh1c2VyLmRpc3BsYXlfcmVtYWluaW5nX2J5
dGVzKX1gKTsKICAgICAgICBzZXRUeHQoJ3QtcXVvdGEtdXNlZCcsIGZvcm1hdEJ5dGVzKHEudXNl
ZCkpOwogICAgICAgIHNldFR4dCgndC1xdW90YS10b3RhbCcsIGZvcm1hdEJ5dGVzKHEudG90YWwp
KTsKICAgICAgICBzZXRUeHQoJ3QtcXVvdGEtc3ViJywgYCR7dXNlci51c2VzX3NlcnZlcl9xdW90
YSA/ICflhbHkuqvmnI3liqHlmajmnIjmtYHph48nIDogJ+S4quS6uumZkOminSd9IMK3IOWPr+eU
qCAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWApOwogICAgICAg
IGNvbnN0IGJhciA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCdbZGF0YS1maWVsZD0iYmFyIl0n
KTsKICAgICAgICBpZiAoYmFyKSB7CiAgICAgICAgICBiYXIuc3R5bGUud2lkdGggPSBgJHtxLnBj
dC50b0ZpeGVkKDIpfSVgOwogICAgICAgICAgYmFyLmNsYXNzTmFtZSA9IGBiYXIke3EubGV2ZWwg
PyAnICcgKyBxLmxldmVsIDogJyd9YDsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IHJlbmRlclVzZXJzKCkgewogICAgICAgIGNvbnN0IHVzZXJzID0gc3RhdGUudXNlcnM7CiAgICAg
ICAgaWYgKCF1c2Vycy5sZW5ndGgpIHsKICAgICAgICAgIGNhcmRzQm94LmlubmVySFRNTCA9ICc8
ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuaaguaXoOeU
qOaIt++8jOeCueWHu+WPs+S4iuinkuOAjO+8iyDmlrDlu7rnlKjmiLfjgI3lvIDlp4s8L2Rpdj4n
OwogICAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9ICc8dHI+PHRkIGNvbHNwYW49IjkiIHN0
eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7m
moLml6DnlKjmiLc8L3RkPjwvdHI+JzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CgogICAg
ICAgIGNhcmRzQm94LmlubmVySFRNTCA9IHVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0
IGluaXRpYWwgPSBlc2NhcGVIdG1sKCh1LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwgMSkudG9V
cHBlckNhc2UoKSk7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51c2VybmFt
ZSk7CiAgICAgICAgICByZXR1cm4gYDxhcnRpY2xlIGNsYXNzPSJ1LWNhcmQke3UuZW5hYmxlZCA/
ICcnIDogJyBpcy1kaXNhYmxlZCd9IiBkYXRhLWNhcmQtdXNlcj0iJHt1bmFtZX0iPgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ1LXRvcCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1pZCI+
CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIke3UuaXNfYWRtaW4gPyAnIGFkbScg
OiAnJ30iPiR7aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13
aWR0aDowIj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1uYW1lLXJvdyI+CiAgICAg
ICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9InUtbmFtZSI+JHt1bmFtZX08L3NwYW4+CiAgICAg
ICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9InUtcm9sZSI+JHt1LmlzX2FkbWluID8gJ+euoeeQ
huWRmCcgOiAn5pmu6YCa55So5oi3J308L3NwYW4+CiAgICAgICAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICAgICAgICAke3Uubm90ZSA/IGA8ZGl2IGNsYXNzPSJ1LW5vdGUiPiR7ZXNjYXBl
SHRtbCh1Lm5vdGUpfTwvZGl2PmAgOiAnJ30KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
dS1wb3J0cyI+JHtlc2NhcGVIdG1sKHBvcnRzVGV4dCh1KSl9PC9kaXY+CiAgICAgICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1
LWJhZGdlcyI+CiAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0ibmV0LWJhZGdlIG5ldC1pZGxl
IiBkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiPuepuumXsjwvc3Bhbj4KICAgICAgICAgICAgICAgICR7
c3RhdHVzQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHttb2RlQmFkZ2VIdG1sKHUpfQog
ICAgICAgICAgICAgICAgJHtzcGVlZEJhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICAgICR7aXBC
YWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke2V4cGlyeUJhZGdlSHRtbCh1KX0KICAgICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2PgogICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICAgICAgPHNwYW4gZGF0
YS1maWVsZD0icXVvdGEtbGVmdCI+PC9zcGFuPgogICAgICAgICAgICAgICAgPHNwYW4gZGF0YS1m
aWVsZD0icXVvdGEtcmlnaHQiPjwvc3Bhbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo2cHggMCAwIj48ZGl2IGNsYXNz
PSJiYXIiIGRhdGEtZmllbGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAg
ICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXN0YXRzIj4KICAgICAg
ICAgICAgICA8ZGl2PjxzcGFuPuWunuaXtumAn+W6pjwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9
InNwZWVkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4iuS8
oDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAg
ICAgICAgICAgICAgPGRpdj48c3Bhbj7kuIvovb08L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJk
b3dubG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuKrk
urrlt7LnlKg8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8L3N0cm9uZz48L2Rp
dj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LWZvb3QiPgog
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFj
dGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiFPC9idXR0b24+CiAg
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CGPC9idXR0b24+
CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9hcnRpY2xlPmA7CiAgICAgICAgfSkuam9p
bignJyk7CgogICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSB1c2Vycy5tYXAodSA9PiB7CiAg
ICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgodS51c2VybmFtZSB8fCAnPycpLnNs
aWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVI
dG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgcmV0dXJuIGA8dHIgZGF0YS1yb3ctdXNlcj0iJHt1
bmFtZX0iPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC11c2Vy
Ij4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcgYWRt
JyA6ICcnfSI+JHtpbml0aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRpdj4KICAgICAgICAg
ICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NjUwIj4ke3VuYW1lfTwvZGl2PgogICAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4k
e3UuaXNfYWRtaW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke2VzY2FwZUh0
bWwocG9ydHNUZXh0KHUpKX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+JHtzdGF0dXNCYWRn
ZUh0bWwodSl9PC90ZD4KICAgICAgICAgICAgPHRkPjxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0
LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPjwvdGQ+CiAgICAgICAg
ICAgIDx0ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LW1ldGEtY29sIj4KICAgICAgICAg
ICAgICAgICR7dS5ub3RlID8gYDxzcGFuIHN0eWxlPSJmb250LXNpemU6MTJweCI+JHtlc2NhcGVI
dG1sKHUubm90ZSl9PC9zcGFuPmAgOiAnJ30KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRp
c3BsYXk6ZmxleDtnYXA6NXB4O2ZsZXgtd3JhcDp3cmFwIj4ke21vZGVCYWRnZUh0bWwodSl9JHtz
cGVlZEJhZGdlSHRtbCh1KX0ke2lwQmFkZ2VIdG1sKHUpfSR7ZXhwaXJ5QmFkZ2VIdG1sKHUpfTwv
ZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8
dGQgZGF0YS1maWVsZD0ic3BlZWQiPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxk
PSJ1cGRvd24iPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8
L3RkPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1xdW90YSI+
CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXF1b3RhLXRvcCI+PHNwYW4gZGF0YS1maWVs
ZD0idC1xdW90YS11c2VkIj7igJQ8L3NwYW4+PHNwYW4gZGF0YS1maWVsZD0idC1xdW90YS10b3Rh
bCI+4oCUPC9zcGFuPjwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idHJhY2siIHN0
eWxlPSJtYXJnaW46NXB4IDAgNHB4Ij48ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmllbGQ9ImJhciIg
c3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InYtc3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiIGRhdGEtZmllbGQ9InQtcXVvdGEtc3ViIj7i
gJQ8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAg
ICAgPHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtYWN0aW9ucyI+CiAgICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249ImNv
cHkiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWItuiuoumYhTwvYnV0dG9uPgogICAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgZGF0YS1h
Y3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CGPC9idXR0b24+CiAgICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICA8L3RyPmA7CiAgICAg
ICAgfSkuam9pbignJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlcihkYXRhKSB7CiAg
ICAgICAgc3RhdGUudXNlcnMgPSBkYXRhLnVzZXJzIHx8IFtdOwogICAgICAgIHN0YXRlLmF2YWls
YWJsZUlwcyA9IEFycmF5LmlzQXJyYXkoZGF0YS5hdmFpbGFibGVfaXBzKSA/IGRhdGEuYXZhaWxh
YmxlX2lwcyA6IFtdOwogICAgICAgIHN0YXRlLnRjU3VwcG9ydGVkID0gQm9vbGVhbihkYXRhLnRj
X3N1cHBvcnRlZCk7CiAgICAgICAgc3RhdGUudG9kYXlDbiA9IGRhdGEudG9kYXlfY24gfHwgJyc7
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
b2RlIHx8ICdjYW1wdXMnLAogICAgICAgICAgKHUuYXNzaWduZWRfaXBzIHx8IFtdKS5qb2luKCcs
JyksIHUuZG93bl9tYnBzIHx8IDAsIHUudXBfbWJwcyB8fCAwLAogICAgICAgICAgdS5oeXN0ZXJp
YTJfcG9ydCwgdS50dWljX3BvcnQgfHwgJycsIHUudXNlc19zZXJ2ZXJfcXVvdGEgPyAxIDogMAog
ICAgICAgIF0uam9pbignOicpKS5qb2luKCd8Jyk7CgogICAgICAgIGlmIChzaWcgIT09IHN0YXRl
LnNpZ25hdHVyZSkgewogICAgICAgICAgc3RhdGUuc2lnbmF0dXJlID0gc2lnOwogICAgICAgICAg
cmVuZGVyVXNlcnMoKTsKICAgICAgICB9CgogICAgICAgIHN0YXRlLnVzZXJzLmZvckVhY2godSA9
PiB7CiAgICAgICAgICBjb25zdCBjYXJkID0gY2FyZHNCb3gucXVlcnlTZWxlY3RvcihgW2RhdGEt
Y2FyZC11c2VyPSIke0NTUy5lc2NhcGUodS51c2VybmFtZSl9Il1gKTsKICAgICAgICAgIGlmIChj
YXJkKSBmaWxsVXNlck5vZGUoY2FyZCwgdSk7CiAgICAgICAgICBjb25zdCByb3cgPSB0YWJsZUJv
ZHkucXVlcnlTZWxlY3RvcihgW2RhdGEtcm93LXVzZXI9IiR7Q1NTLmVzY2FwZSh1LnVzZXJuYW1l
KX0iXWApOwogICAgICAgICAgaWYgKHJvdykgZmlsbFVzZXJOb2RlKHJvdywgdSk7CiAgICAgICAg
fSk7CgogICAgICAgIGNvbnN0IGRyU2lnID0gc3RhdGUudXNlcnMubWFwKHUgPT4gYCR7dS51c2Vy
bmFtZX06JHsodS5kaXJlY3RfcnVsZV9ncm91cHMgfHwgW10pLmpvaW4oJywnKX1gKS5qb2luKCd8
Jyk7CiAgICAgICAgaWYgKGRyU2lnICE9PSBzdGF0ZS51c2Vyc0RpcmVjdFNpZykgewogICAgICAg
ICAgc3RhdGUudXNlcnNEaXJlY3RTaWcgPSBkclNpZzsKICAgICAgICAgIGlmIChzdGF0ZS5hY3Rp
dmVUYWIgPT09ICdydWxlcycgJiYgc3RhdGUuZHJMb2FkZWQpIHJlbmRlckRpcmVjdFJ1bGVzKCk7
CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkKHNob3dFcnJvciA9
IHRydWUpIHsKICAgICAgICBpZiAoc3RhdGUubG9hZGluZykgcmV0dXJuOwogICAgICAgIHN0YXRl
LmxvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdh
aXQgcmVxdWVzdCgnL3VzZXJzJyk7CiAgICAgICAgICBzZXRFcnJvcignJyk7CiAgICAgICAgICBy
ZW5kZXIoZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICBpZiAoc2hvd0Vy
cm9yKSBzZXRFcnJvcihlcnIubWVzc2FnZSk7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAg
IHN0YXRlLmxvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGNvbnN0IHNs
ZWVwID0gbXMgPT4gbmV3IFByb21pc2UocmVzb2x2ZSA9PiBzZXRUaW1lb3V0KHJlc29sdmUsIG1z
KSk7CgogICAgICBhc3luYyBmdW5jdGlvbiBzbW9vdGhDbG9zZURpYWxvZyhkbGcpIHsKICAgICAg
ICBpZiAoIWRsZyB8fCAhZGxnLm9wZW4pIHJldHVybjsKICAgICAgICBkbGcuY2xhc3NMaXN0LmFk
ZCgnZGxnLWNsb3NpbmcnKTsKICAgICAgICBhd2FpdCBzbGVlcCgxOTApOwogICAgICAgIGRsZy5j
bGFzc0xpc3QucmVtb3ZlKCdkbGctY2xvc2luZycpOwogICAgICAgIGlmIChkbGcub3BlbikgZGxn
LmNsb3NlKCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNob3dBc3luY092ZXJsYXkoY29udGFp
bmVyKSB7CiAgICAgICAgaWYgKCFjb250YWluZXIpIHJldHVybiBudWxsOwogICAgICAgIGNvbnN0
IG9sZCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCc6c2NvcGUgPiAuYXN5bmMtb3ZlcmxheScp
OwogICAgICAgIGlmIChvbGQpIG9sZC5yZW1vdmUoKTsKICAgICAgICBjb25zdCBlbCA9IGRvY3Vt
ZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICAgIGVsLmNsYXNzTmFtZSA9ICdhc3luYy1v
dmVybGF5JzsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGl2ZScsICdwb2xpdGUnKTsK
ICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtYnVzeScsICd0cnVlJyk7CiAgICAgICAgZWwu
aW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImFzeW5jLXNwaW5uZXIiIGFyaWEtbGFiZWw9IuWkhOeQ
huS4rSI+PC9kaXY+JzsKICAgICAgICBpZiAoY29udGFpbmVyLnNjcm9sbEhlaWdodCA+IGNvbnRh
aW5lci5jbGllbnRIZWlnaHQpIHsKICAgICAgICAgIGVsLnN0eWxlLnRvcCA9IGAke2NvbnRhaW5l
ci5zY3JvbGxUb3B9cHhgOwogICAgICAgICAgZWwuc3R5bGUuaGVpZ2h0ID0gYCR7Y29udGFpbmVy
LmNsaWVudEhlaWdodH1weGA7CiAgICAgICAgICBlbC5zdHlsZS5ib3R0b20gPSAnYXV0byc7CiAg
ICAgICAgICBjb250YWluZXIuZGF0YXNldC5wcmV2T3ZlcmZsb3dZID0gY29udGFpbmVyLnN0eWxl
Lm92ZXJmbG93WSB8fCAnJzsKICAgICAgICAgIGNvbnRhaW5lci5zdHlsZS5vdmVyZmxvd1kgPSAn
aGlkZGVuJzsKICAgICAgICB9CiAgICAgICAgY29udGFpbmVyLmFwcGVuZENoaWxkKGVsKTsKICAg
ICAgICByZXF1ZXN0QW5pbWF0aW9uRnJhbWUoKCkgPT4gZWwuY2xhc3NMaXN0LmFkZCgnc2hvdycp
KTsKICAgICAgICByZXR1cm4gZWw7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIG1hcmtPdmVybGF5
U3VjY2VzcyhvdmVybGF5RWwpIHsKICAgICAgICBpZiAoIW92ZXJsYXlFbCkgcmV0dXJuOwogICAg
ICAgIG92ZXJsYXlFbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtYnVzeScsICdmYWxzZScpOwogICAgICAg
IG92ZXJsYXlFbC5pbm5lckhUTUwgPSAnPGRpdiBjbGFzcz0iYXN5bmMtY2hlY2siIGFyaWEtbGFi
ZWw9IuW3suWujOaIkCI+PHN2ZyB2aWV3Qm94PSIwIDAgMjQgMjQiIGZpbGw9Im5vbmUiIHN0cm9r
ZT0iY3VycmVudENvbG9yIiBzdHJva2Utd2lkdGg9IjIuOCIgc3Ryb2tlLWxpbmVjYXA9InJvdW5k
IiBzdHJva2UtbGluZWpvaW49InJvdW5kIj48cGF0aCBkPSJNNSAxM2w0IDRMMTkgNyIvPjwvc3Zn
PjwvZGl2Pic7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbW92ZUFzeW5jT3ZlcmxheShvdmVy
bGF5RWwsIGNvbnRhaW5lciwgc2hha2UgPSBmYWxzZSkgewogICAgICAgIGlmIChvdmVybGF5RWwp
IG92ZXJsYXlFbC5yZW1vdmUoKTsKICAgICAgICBpZiAoY29udGFpbmVyICYmICdwcmV2T3ZlcmZs
b3dZJyBpbiBjb250YWluZXIuZGF0YXNldCkgewogICAgICAgICAgY29udGFpbmVyLnN0eWxlLm92
ZXJmbG93WSA9IGNvbnRhaW5lci5kYXRhc2V0LnByZXZPdmVyZmxvd1k7CiAgICAgICAgICBkZWxl
dGUgY29udGFpbmVyLmRhdGFzZXQucHJldk92ZXJmbG93WTsKICAgICAgICB9CiAgICAgICAgaWYg
KHNoYWtlICYmIGNvbnRhaW5lcikgewogICAgICAgICAgY29udGFpbmVyLmNsYXNzTGlzdC5yZW1v
dmUoJ2RsZy1zaGFrZScpOwogICAgICAgICAgdm9pZCBjb250YWluZXIub2Zmc2V0V2lkdGg7CiAg
ICAgICAgICBjb250YWluZXIuY2xhc3NMaXN0LmFkZCgnZGxnLXNoYWtlJyk7CiAgICAgICAgICBz
ZXRUaW1lb3V0KCgpID0+IGNvbnRhaW5lci5jbGFzc0xpc3QucmVtb3ZlKCdkbGctc2hha2UnKSwg
MzUwKTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIG11dGF0ZShwYXRo
LCBtZXRob2QsIGJvZHksIHN1Y2Nlc3NNc2csIG9wdHMgPSB7fSkgewogICAgICAgIGlmIChzdGF0
ZS5idXN5KSByZXR1cm4gbnVsbDsKICAgICAgICBzdGF0ZS5idXN5ID0gdHJ1ZTsKICAgICAgICBj
b25zdCBidG4gPSBvcHRzLmJ0biB8fCBudWxsOwogICAgICAgIGNvbnN0IHByZXZUZXh0ID0gYnRu
ID8gYnRuLnRleHRDb250ZW50IDogJyc7CiAgICAgICAgaWYgKGJ0bikgewogICAgICAgICAgYnRu
LmRpc2FibGVkID0gdHJ1ZTsKICAgICAgICAgIGlmIChvcHRzLmxvYWRpbmdUZXh0KSBidG4udGV4
dENvbnRlbnQgPSBvcHRzLmxvYWRpbmdUZXh0OwogICAgICAgIH0KICAgICAgICBjb25zdCBvdmVy
bGF5ID0gb3B0cy5vdmVybGF5Q29udGFpbmVyCiAgICAgICAgICA/IHNob3dBc3luY092ZXJsYXko
b3B0cy5vdmVybGF5Q29udGFpbmVyLCBvcHRzLmxvYWRpbmdUaXRsZSB8fCBvcHRzLmxvYWRpbmdU
ZXh0IHx8ICflpITnkIbkuK3igKYnLCBvcHRzLmxvYWRpbmdTdWIgfHwgJycpCiAgICAgICAgICA6
IG51bGw7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IHJlcXVlc3Qo
cGF0aCwgewogICAgICAgICAgICBtZXRob2QsCiAgICAgICAgICAgIGJvZHk6IGJvZHkgPT09IHVu
ZGVmaW5lZCA/IHVuZGVmaW5lZCA6IEpTT04uc3RyaW5naWZ5KGJvZHkpCiAgICAgICAgICB9KTsK
ICAgICAgICAgIGNvbnN0IHJlc3VsdCA9IHJlcyB8fCB7IG9rOiB0cnVlIH07CiAgICAgICAgICBp
ZiAob3ZlcmxheSkgewogICAgICAgICAgICBtYXJrT3ZlcmxheVN1Y2Nlc3Mob3ZlcmxheSwgb3B0
cy5zdWNjZXNzVGl0bGUgfHwgJ+aTjeS9nOWujOaIkCcsIG9wdHMuc3VjY2Vzc1N1YiB8fCAnJyk7
CiAgICAgICAgICAgIGF3YWl0IHNsZWVwKDQ1MCk7CiAgICAgICAgICB9CiAgICAgICAgICBpZiAo
dHlwZW9mIG9wdHMub25TdWNjZXNzID09PSAnZnVuY3Rpb24nKSB7CiAgICAgICAgICAgIGF3YWl0
IG9wdHMub25TdWNjZXNzKHJlc3VsdCk7CiAgICAgICAgICB9CiAgICAgICAgICByZW1vdmVBc3lu
Y092ZXJsYXkob3ZlcmxheSwgb3B0cy5vdmVybGF5Q29udGFpbmVyLCBmYWxzZSk7CiAgICAgICAg
ICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICBhd2FpdCBsb2Fk
KHRydWUpOwogICAgICAgICAgcmV0dXJuIHJlc3VsdDsKICAgICAgICB9IGNhdGNoIChlcnIpIHsK
ICAgICAgICAgIHJlbW92ZUFzeW5jT3ZlcmxheShvdmVybGF5LCBvcHRzLm92ZXJsYXlDb250YWlu
ZXIsIHRydWUpOwogICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAg
cmV0dXJuIG51bGw7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmJ1c3kgPSBm
YWxzZTsKICAgICAgICAgIGlmIChidG4pIHsKICAgICAgICAgICAgYnRuLmRpc2FibGVkID0gZmFs
c2U7CiAgICAgICAgICAgIGJ0bi50ZXh0Q29udGVudCA9IHByZXZUZXh0OwogICAgICAgICAgfQog
ICAgICAgIH0KICAgICAgfQoKICAgICAgLyogVmlldyBNb2RlIFRvZ2dsZSAqLwogICAgICBmdW5j
dGlvbiBzZXRWaWV3TW9kZShtb2RlKSB7CiAgICAgICAgc3RhdGUudmlld01vZGUgPSBtb2RlOwog
ICAgICAgIGNhcmRzQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAnY2FyZCcgPyAnZ3JpZCcg
OiAnbm9uZSc7CiAgICAgICAgdGFibGVCb3guc3R5bGUuZGlzcGxheSA9IG1vZGUgPT09ICd0YWJs
ZScgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgICQoJyNtb2RlLWNhcmQnKS5jbGFzc0xpc3Qu
dG9nZ2xlKCdhY3RpdmUnLCBtb2RlID09PSAnY2FyZCcpOwogICAgICAgICQoJyNtb2RlLXRhYmxl
JykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgbW9kZSA9PT0gJ3RhYmxlJyk7CiAgICAgIH0K
ICAgICAgJCgnI21vZGUtY2FyZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc2V0
Vmlld01vZGUoJ2NhcmQnKSk7CiAgICAgICQoJyNtb2RlLXRhYmxlJykuYWRkRXZlbnRMaXN0ZW5l
cignY2xpY2snLCAoKSA9PiBzZXRWaWV3TW9kZSgndGFibGUnKSk7CgogICAgICAvKiBNYW5hZ2Ug
RHJhd2VyICovCiAgICAgIGZ1bmN0aW9uIG9wZW5EcmF3ZXIodXNlcikgewogICAgICAgIHN0YXRl
LmRyYXdlclVzZXIgPSB1c2VyLnVzZXJuYW1lOwogICAgICAgICQoJyNkLW5hbWUnKS50ZXh0Q29u
dGVudCA9IHVzZXIudXNlcm5hbWU7CiAgICAgICAgJCgnI2Qtcm9sZScpLnRleHRDb250ZW50ID0g
YCR7dXNlci5pc19hZG1pbiA/ICfnrqHnkIblkZgnIDogJ+aZrumAmueUqOaItyd9IMK3ICR7cG9y
dHNUZXh0KHVzZXIpfWA7CiAgICAgICAgJCgnI2Qtbm90ZScpLnZhbHVlID0gdXNlci5ub3RlIHx8
ICcnOwogICAgICAgICQoJyNkLXF1b3RhJykudmFsdWUgPSB1c2VyLnF1b3RhX2diID8/IDA7CiAg
ICAgICAgJCgnI2QtbW9kZScpLnZhbHVlID0gdXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAn
bm9ybWFsJyA6ICdjYW1wdXMnOwogICAgICAgICQoJyNkLWV4cCcpLnZhbHVlID0gdXNlci5pc19h
ZG1pbiA/ICcnIDogKHVzZXIuZXhwaXJlc19hdCB8fCAnJyk7CiAgICAgICAgJCgnI2QtZG93bi1t
YnBzJykudmFsdWUgPSBOdW1iZXIodXNlci5kb3duX21icHMgfHwgMCk7CiAgICAgICAgJCgnI2Qt
dXAtbWJwcycpLnZhbHVlID0gTnVtYmVyKHVzZXIudXBfbWJwcyB8fCAwKTsKICAgICAgICAkKCcj
ZC1zcGVlZC1oZWxwJykudGV4dENvbnRlbnQgPSBzdGF0ZS50Y1N1cHBvcnRlZAogICAgICAgICAg
PyAnSHlzdGVyaWEyIOS4iuS4i+ihjOWOn+eUn+ehrOmZkOmAn++8m1RVSUMg5LiL6L295pa55ZCR
5bey5ZCv55SoIExpbnV4IHRjIOe9keWNoemZkOmAn+OAgicKICAgICAgICAgIDogJ0h5c3Rlcmlh
MiDkuIrkuIvooYzljp/nlJ/noazpmZDpgJ/vvJvlvZPliY3njq/looPmnKrmo4DmtYvliLAgTGlu
dXggdGPvvIxUVUlDIOaaguS4jemZkOmAn+OAgic7CiAgICAgICAgcmVuZGVySXBQaWNrZXIoJCgn
I2QtaXAtbGlzdCcpLCB1c2VyLmFzc2lnbmVkX2lwcyB8fCBbXSk7CgogICAgICAgICQoJyNkLWV4
cC1maWVsZCcpLnN0eWxlLmRpc3BsYXkgPSB1c2VyLmlzX2FkbWluID8gJ25vbmUnIDogJ2ZsZXgn
OwogICAgICAgICQoJyNkLWRhbmdlci16b25lJykuc3R5bGUuZGlzcGxheSA9IHVzZXIuaXNfYWRt
aW4gPyAnbm9uZScgOiAnZ3JpZCc7CiAgICAgICAgJCgnI2QtdG9nZ2xlLWJ0bicpLnRleHRDb250
ZW50ID0gdXNlci5lbmFibGVkID8gJ+WBnOeUqOivpeeUqOaItycgOiAn5ZCv55So6K+l55So5oi3
JzsKCiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHJh
d2VyLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0QXR0cmlidXRlKCdh
cmlhLWhpZGRlbicsICdmYWxzZScpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBjbG9zZURyYXdl
cigpIHsKICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICBzdGF0ZS5kcmF3ZXJVc2Vy
ID0gbnVsbDsKICAgICAgICBkcmF3ZXJNYXNrLmNsYXNzTGlzdC5yZW1vdmUoJ29wZW4nKTsKICAg
ICAgICBkcmF3ZXIuY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRyYXdlci5zZXRB
dHRyaWJ1dGUoJ2FyaWEtaGlkZGVuJywgJ3RydWUnKTsKICAgICAgfQoKICAgICAgLyogQ3VzdG9t
IDMtU3RlcCBDYWxlbmRhciBQaWNrZXIgKFllYXIgMjAyNS05OTk5IC0+IE1vbnRoIC0+IERheSkg
Ki8KICAgICAgY29uc3QgRFBfTUlOX1lFQVIgPSAyMDI1OwogICAgICBjb25zdCBEUF9NQVhfWUVB
UiA9IDk5OTk7CiAgICAgIGNvbnN0IGRwTWFzayA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2Rp
dicpOwogICAgICBkcE1hc2suY2xhc3NOYW1lID0gJ2RwLW1hc2snOwogICAgICBjb25zdCBkcEVs
ID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAgIGRwRWwuY2xhc3NOYW1lID0g
J2RwLXBvcG92ZXInOwogICAgICBkcEVsLnNldEF0dHJpYnV0ZSgncm9sZScsICdkaWFsb2cnKTsK
ICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGFiZWwnLCAn6YCJ5oup5Yiw5pyf5pel5pyf
Jyk7CiAgICAgIGNvbnN0IGRwID0geyBvcGVuOiBmYWxzZSwgdGFyZ2V0OiBudWxsLCBtb2RlOiAn
ZGF5Jywgdmlld1llYXI6IDIwMjUsIHZpZXdNb250aDogMSwgeWVhclBhZ2VTdGFydDogMjAyNSB9
OwoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRQYXJ0cyhzdHIpIHsKICAgICAgICBjb25zdCBtID0g
L14oXGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcnKTsKICAgICAgICBpZiAo
IW0pIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBbTnVtYmVyKG1bMV0pLCBOdW1iZXIobVsy
XSksIE51bWJlcihtWzNdKV07CiAgICAgIH0KICAgICAgZnVuY3Rpb24gZm10WW1kKHksIG0sIGQp
IHsKICAgICAgICByZXR1cm4gYCR7U3RyaW5nKHkpLnBhZFN0YXJ0KDQsICcwJyl9LSR7U3RyaW5n
KG0pLnBhZFN0YXJ0KDIsICcwJyl9LSR7U3RyaW5nKGQpLnBhZFN0YXJ0KDIsICcwJyl9YDsKICAg
ICAgfQogICAgICBmdW5jdGlvbiBkYXlzSW5Nb250aCh5LCBtKSB7CiAgICAgICAgcmV0dXJuIG5l
dyBEYXRlKERhdGUuVVRDKHksIG0sIDApKS5nZXRVVENEYXRlKCk7CiAgICAgIH0KICAgICAgZnVu
Y3Rpb24gYWRkRGF5c0NsYW1wZWQoeW1kLCBkZWx0YURheXMpIHsKICAgICAgICBjb25zdCBwYXJ0
cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBhcnRzKSByZXR1cm4geW1kOwog
ICAgICAgIGNvbnN0IGR0ID0gbmV3IERhdGUoRGF0ZS5VVEMocGFydHNbMF0sIHBhcnRzWzFdIC0g
MSwgcGFydHNbMl0gKyBkZWx0YURheXMpKTsKICAgICAgICBpZiAoZHQuZ2V0VVRDRnVsbFllYXIo
KSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAgICAgIHJldHVybiBmbXRZ
bWQoZHQuZ2V0VVRDRnVsbFllYXIoKSwgZHQuZ2V0VVRDTW9udGgoKSArIDEsIGR0LmdldFVUQ0Rh
dGUoKSk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gYWRkWWVhcnNDbGFtcGVkKHltZCwgZGVsdGFZ
ZWFycykgewogICAgICAgIGNvbnN0IHBhcnRzID0gcGFyc2VZbWRQYXJ0cyh5bWQpOwogICAgICAg
IGlmICghcGFydHMpIHJldHVybiB5bWQ7CiAgICAgICAgY29uc3QgbnkgPSBwYXJ0c1swXSArIGRl
bHRhWWVhcnM7CiAgICAgICAgaWYgKG55ID4gRFBfTUFYX1lFQVIpIHJldHVybiAnOTk5OS0xMi0z
MSc7CiAgICAgICAgY29uc3QgbmQgPSBNYXRoLm1pbihwYXJ0c1syXSwgZGF5c0luTW9udGgobnks
IHBhcnRzWzFdKSk7CiAgICAgICAgcmV0dXJuIGZtdFltZChueSwgcGFydHNbMV0sIG5kKTsKICAg
ICAgfQogICAgICBmdW5jdGlvbiB5ZWFyUGFnZVN0YXJ0Rm9yKHllYXIpIHsKICAgICAgICBjb25z
dCBjbGFtcGVkID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSLCB5
ZWFyKSk7CiAgICAgICAgY29uc3Qgc3RhcnQgPSBEUF9NSU5fWUVBUiArIE1hdGguZmxvb3IoKGNs
YW1wZWQgLSBEUF9NSU5fWUVBUikgLyAxMikgKiAxMjsKICAgICAgICByZXR1cm4gTWF0aC5taW4o
RFBfTUFYX1lFQVIgLSAxMSwgc3RhcnQpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIHBvc2l0aW9u
RGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4gfHwgIWRwLnRhcmdldCkgcmV0dXJu
OwogICAgICAgIGNvbnN0IHJlY3QgPSBkcC50YXJnZXQuZ2V0Qm91bmRpbmdDbGllbnRSZWN0KCk7
CiAgICAgICAgY29uc3QgcHcgPSAyOTY7CiAgICAgICAgY29uc3QgcGggPSBkcEVsLm9mZnNldEhl
aWdodCB8fCAzMjA7CiAgICAgICAgY29uc3QgbGVmdCA9IE1hdGgubWF4KDEyLCBNYXRoLm1pbih3
aW5kb3cuaW5uZXJXaWR0aCAtIHB3IC0gMTIsIHJlY3QubGVmdCkpOwogICAgICAgIGNvbnN0IHNw
YWNlQmVsb3cgPSB3aW5kb3cuaW5uZXJIZWlnaHQgLSByZWN0LmJvdHRvbTsKICAgICAgICBjb25z
dCB0b3AgPSBzcGFjZUJlbG93ID49IHBoICsgMTAKICAgICAgICAgID8gcmVjdC5ib3R0b20gKyA2
CiAgICAgICAgICA6IE1hdGgubWF4KDEyLCByZWN0LnRvcCAtIHBoIC0gNik7CiAgICAgICAgZHBF
bC5zdHlsZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0KX1weGA7CiAgICAgICAgZHBFbC5zdHls
ZS50b3AgPSBgJHtNYXRoLnJvdW5kKHRvcCl9cHhgOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIHJl
bmRlckRhdGVQaWNrZXIoKSB7CiAgICAgICAgY29uc3QgdG9kYXlDbiA9IGdldFRvZGF5Q24oKTsK
ICAgICAgICBjb25zdCB0UGFydHMgPSBwYXJzZVltZFBhcnRzKHRvZGF5Q24pIHx8IFsyMDI1LCAx
LCAxXTsKICAgICAgICBjb25zdCBbdFksIHRNXSA9IHRQYXJ0czsKICAgICAgICBjb25zdCBtaW5B
Y3RpdmVZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIHRZKTsKICAgICAgICBjb25zdCBzZWxW
YWwgPSBkcC50YXJnZXQgPyBkcC50YXJnZXQudmFsdWUudHJpbSgpIDogJyc7CiAgICAgICAgY29u
c3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKHNlbFZhbCk7CiAgICAgICAgbGV0IGhlYWRIdG1s
ID0gJyc7CiAgICAgICAgbGV0IGJvZHlIdG1sID0gJyc7CgogICAgICAgIGlmIChkcC5tb2RlID09
PSAneWVhcicpIHsKICAgICAgICAgIGNvbnN0IHN0YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIs
IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQpKTsKICAgICAgICAg
IGRwLnllYXJQYWdlU3RhcnQgPSBzdGFydDsKICAgICAgICAgIGNvbnN0IGVuZCA9IHN0YXJ0ICsg
MTE7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtbmF2
LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0i
YnV0dG9uIiBkYXRhLWRwPSJ5LTEwMCIgdGl0bGU9IuWJjSAxMDAg5bm0IiAke3N0YXJ0IDw9IERQ
X01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7CqzwvYnV0dG9uPgogICAgICAgICAgICAgIDxi
dXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InktMTIiIHRp
dGxlPSLkuIrkuIDpobUiICR7c3RhcnQgPD0gRFBfTUlOX1lFQVIgPyAnZGlzYWJsZWQnIDogJyd9
PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNwYW4gY2xhc3M9
ImRwLXJhbmdlLWxhYmVsIj4ke3N0YXJ0feKAkyR7ZW5kfTwvc3Bhbj4KICAgICAgICAgICAgPGRp
diBjbGFzcz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1p
Y29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5KzEyIiB0aXRsZT0i5LiL5LiA6aG1IiAk
e2VuZCA+PSBEUF9NQVhfWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+4oC6PC9idXR0b24+CiAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1k
cD0ieSsxMDAiIHRpdGxlPSLlkI4gMTAwIOW5tCIgJHtlbmQgPj0gRFBfTUFYX1lFQVIgPyAnZGlz
YWJsZWQnIDogJyd9PsK7PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgICBj
b25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgeSA9IHN0YXJ0OyB5IDw9IGVuZDsg
eSsrKSB7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0geSA8IHRZOwogICAgICAgICAgICBj
b25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBhcnRzWzBdID09PSB5OwogICAgICAgICAgICBj
b25zdCBpc1RvZGF5ID0geSA9PT0gdFk7CiAgICAgICAgICAgIGNlbGxzLnB1c2goYDxidXR0b24g
Y2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNTZWwgPyAnIGlz
LXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXllYXI9IiR7eX0iICR7ZGlz
YWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7eX08L2J1dHRvbj5gKTsKICAgICAgICAgIH0KICAg
ICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9ImRwLWdyaWQtNHgzIj4ke2NlbGxzLmpvaW4o
JycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIGlmIChkcC5tb2RlID09PSAnbW9udGgnKSB7CiAg
ICAgICAgICBjb25zdCBjYW5QcmV2WWVhciA9IGRwLnZpZXdZZWFyID4gbWluQWN0aXZlWWVhcjsK
ICAgICAgICAgIGNvbnN0IGNhbk5leHRZZWFyID0gZHAudmlld1llYXIgPCBEUF9NQVhfWUVBUjsK
ICAgICAgICAgIGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29u
LWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1wcmV2IiB0aXRsZT0i5LiK5LiA5bm0IiAk
e2NhblByZXZZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLk8L2J1dHRvbj4KICAgICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InRvLXll
YXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0PC9idXR0b24+CiAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9
Im15LW5leHQiIHRpdGxlPSLkuIvkuIDlubQiICR7Y2FuTmV4dFllYXIgPyAnJyA6ICdkaXNhYmxl
ZCd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAg
Zm9yIChsZXQgbSA9IDE7IG0gPD0gMTI7IG0rKykgewogICAgICAgICAgICBjb25zdCBkaXNhYmxl
ZCA9IGRwLnZpZXdZZWFyIDwgdFkgfHwgKGRwLnZpZXdZZWFyID09PSB0WSAmJiBtIDwgdE0pOwog
ICAgICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBhcnRzWzBdID09PSBkcC52
aWV3WWVhciAmJiBzZWxQYXJ0c1sxXSA9PT0gbTsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9
IGRwLnZpZXdZZWFyID09PSB0WSAmJiBtID09PSB0TTsKICAgICAgICAgICAgY2VsbHMucHVzaChg
PGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMtdG9kYXknIDogJyd9JHtpc1Nl
bCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24iIGRhdGEtZHAtbW9udGg9IiR7
bX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7bX3mnIg8L2J1dHRvbj5gKTsKICAg
ICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9ImRwLWdyaWQtNHgzIj4k
e2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGNvbnN0
IGF0TWluTW9udGggPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52aWV3WWVhciA9PT0gdFkgJiYg
ZHAudmlld01vbnRoIDw9IHRNKSB8fCAoZHAudmlld1llYXIgPD0gRFBfTUlOX1lFQVIgJiYgZHAu
dmlld01vbnRoIDw9IDEpOwogICAgICAgICAgY29uc3QgYXRNYXhNb250aCA9IGRwLnZpZXdZZWFy
ID49IERQX01BWF9ZRUFSICYmIGRwLnZpZXdNb250aCA+PSAxMjsKICAgICAgICAgIGhlYWRIdG1s
ID0gYAogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9u
IiBkYXRhLWRwPSJtLXByZXYiIHRpdGxlPSLkuIrkuKrmnIgiICR7YXRNaW5Nb250aCA/ICdkaXNh
YmxlZCcgOiAnJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXRpdGxl
LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC10aXRsZS1idG4iIHR5cGU9
ImJ1dHRvbiIgZGF0YS1kcD0idG8teWVhciIgdGl0bGU9IumAieaLqeW5tOS7vSI+JHtkcC52aWV3
WWVhcn3lubQ8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC10aXRsZS1i
dG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8tbW9udGgiIHRpdGxlPSLpgInmi6nmnIjku70i
PiR7ZHAudmlld01vbnRofeaciDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibS1u
ZXh0IiB0aXRsZT0i5LiL5Liq5pyIIiAke2F0TWF4TW9udGggPyAnZGlzYWJsZWQnIDogJyd9PuKA
ujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBmaXJzdERheSA9IG5ldyBEYXRlKERhdGUuVVRD
KGRwLnZpZXdZZWFyLCBkcC52aWV3TW9udGggLSAxLCAxKSkuZ2V0VVRDRGF5KCk7CiAgICAgICAg
ICBjb25zdCB0b3RhbERheXMgPSBkYXlzSW5Nb250aChkcC52aWV3WWVhciwgZHAudmlld01vbnRo
KTsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAgICBmb3IgKGxldCBpID0gMDsg
aSA8IGZpcnN0RGF5OyBpKyspIGNlbGxzLnB1c2goJzxzcGFuPjwvc3Bhbj4nKTsKICAgICAgICAg
IGZvciAobGV0IGQgPSAxOyBkIDw9IHRvdGFsRGF5czsgZCsrKSB7CiAgICAgICAgICAgIGNvbnN0
IHltZCA9IGZtdFltZChkcC52aWV3WWVhciwgZHAudmlld01vbnRoLCBkKTsKICAgICAgICAgICAg
Y29uc3QgZGlzYWJsZWQgPSB5bWQgPCB0b2RheUNuOwogICAgICAgICAgICBjb25zdCBpc1RvZGF5
ID0geW1kID09PSB0b2RheUNuOwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHltZCA9PT0gc2Vs
VmFsOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJkcC1jZWxsJHtpc1Rv
ZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3RlZCcgOiAnJ30iIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kcC1kYXk9IiR7eW1kfSIgJHtkaXNhYmxlZCA/ICdkaXNhYmxlZCcg
OiAnJ30+JHtkfTwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAgICAgYm9keUh0bWwgPSBg
CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXdlZWtkYXlzIj48c3Bhbj7ml6U8L3NwYW4+PHNw
YW4+5LiAPC9zcGFuPjxzcGFuPuS6jDwvc3Bhbj48c3Bhbj7kuIk8L3NwYW4+PHNwYW4+5ZubPC9z
cGFuPjxzcGFuPuS6lDwvc3Bhbj48c3Bhbj7lha08L3NwYW4+PC9kaXY+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRwLWRheXMiPiR7Y2VsbHMuam9pbignJyl9PC9kaXY+YDsKICAgICAgICB9Cgog
ICAgICAgIGRwRWwuaW5uZXJIVE1MID0gYAogICAgICAgICAgPGRpdiBjbGFzcz0iZHAtaGVhZCI+
JHtoZWFkSHRtbH08L2Rpdj4KICAgICAgICAgICR7Ym9keUh0bWx9CiAgICAgICAgICA8ZGl2IGNs
YXNzPSJkcC1mb290Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtcXVpY2stZ3JvdXAiPgog
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBk
YXRhLWRwLXF1aWNrPSIzMCI+KzMw5aSpPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9IjkwIj4rOTDl
pKk8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4iIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMXkiPisx5bm0PC9idXR0b24+CiAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4gY2xlYXIiIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iY2xlYXIiPuawuOS4jei/h+acnzwvYnV0dG9uPgog
ICAgICAgICAgPC9kaXY+YDsKICAgICAgICBwb3NpdGlvbkRhdGVQaWNrZXIoKTsKICAgICAgfQog
ICAgICBmdW5jdGlvbiBvcGVuRGF0ZVBpY2tlcihpbnB1dEVsKSB7CiAgICAgICAgY29uc3QgdG9k
YXlQYXJ0cyA9IHBhcnNlWW1kUGFydHMoZ2V0VG9kYXlDbigpKSB8fCBbMjAyNSwgMSwgMV07CiAg
ICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKGlucHV0RWwudmFsdWUudHJpbSgp
KTsKICAgICAgICBjb25zdCBiYXNlID0gc2VsUGFydHMgfHwgdG9kYXlQYXJ0czsKICAgICAgICBk
cC50YXJnZXQgPSBpbnB1dEVsOwogICAgICAgIGRwLnZpZXdZZWFyID0gTWF0aC5tYXgoRFBfTUlO
X1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSLCBiYXNlWzBdKSk7CiAgICAgICAgZHAudmlld01v
bnRoID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMTIsIGJhc2VbMV0pKTsKICAgICAgICBkcC55ZWFy
UGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7CiAgICAgICAgZHAubW9k
ZSA9ICdkYXknOwogICAgICAgIGRwLm9wZW4gPSB0cnVlOwoKICAgICAgICBjb25zdCBob3N0ID0g
aW5wdXRFbC5jbG9zZXN0KCdkaWFsb2cnKSB8fCBkb2N1bWVudC5ib2R5OwogICAgICAgIGlmIChk
cE1hc2sucGFyZW50Tm9kZSAhPT0gaG9zdCkgaG9zdC5hcHBlbmRDaGlsZChkcE1hc2spOwogICAg
ICAgIGlmIChkcEVsLnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBwZW5kQ2hpbGQoZHBFbCk7
CiAgICAgICAgZHBNYXNrLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcEVsLmNsYXNz
TGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICByZW5kZXJEYXRlUGlja2VyKCk7CiAgICAgIH0KICAg
ICAgZnVuY3Rpb24gY2xvc2VEYXRlUGlja2VyKCkgewogICAgICAgIGlmICghZHAub3BlbikgcmV0
dXJuOwogICAgICAgIGRwLm9wZW4gPSBmYWxzZTsKICAgICAgICBkcC50YXJnZXQgPSBudWxsOwog
ICAgICAgIGRwTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAgZHBFbC5jbGFz
c0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgIH0KCiAgICAgIGRwTWFzay5hZGRFdmVudExpc3Rl
bmVyKCdjbGljaycsIGNsb3NlRGF0ZVBpY2tlcik7CiAgICAgIHdpbmRvdy5hZGRFdmVudExpc3Rl
bmVyKCdyZXNpemUnLCBwb3NpdGlvbkRhdGVQaWNrZXIpOwogICAgICBkcEVsLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2Vz
dCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4gfHwgYnRuLmRpc2FibGVkKSByZXR1cm47CiAg
ICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwKSB7CiAgICAgICAgICBjb25zdCBhY3QgPSBidG4uZGF0
YXNldC5kcDsKICAgICAgICAgIGlmIChhY3QgPT09ICd0by15ZWFyJykgeyBkcC55ZWFyUGFnZVN0
YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7IGRwLm1vZGUgPSAneWVhcic7IH0K
ICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3RvLW1vbnRoJykgeyBkcC5tb2RlID0gJ21vbnRo
JzsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneS0xMDAnKSB7IGRwLnllYXJQYWdlU3Rh
cnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFydCAtIDEwMCk7IH0KICAg
ICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRo
Lm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFydCAtIDEyKTsgfQogICAgICAgICAgZWxz
ZSBpZiAoYWN0ID09PSAneSsxMicpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWluKERQX01B
WF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMik7IH0KICAgICAgICAgIGVsc2UgaWYg
KGFjdCA9PT0gJ3krMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5taW4oRFBfTUFYX1lF
QVIgLSAxMSwgZHAueWVhclBhZ2VTdGFydCArIDEwMCk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFj
dCA9PT0gJ215LXByZXYnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRw
LnZpZXdZZWFyIC0gMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ215LW5leHQnKSB7
IGRwLnZpZXdZZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZpZXdZZWFyICsgMSk7IH0K
ICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ20tcHJldicpIHsKICAgICAgICAgICAgaWYgKGRw
LnZpZXdNb250aCA9PT0gMSkgeyBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBk
cC52aWV3WWVhciAtIDEpOyBkcC52aWV3TW9udGggPSAxMjsgfQogICAgICAgICAgICBlbHNlIGRw
LnZpZXdNb250aCAtPSAxOwogICAgICAgICAgfSBlbHNlIGlmIChhY3QgPT09ICdtLW5leHQnKSB7
CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEyKSB7IGRwLnZpZXdZZWFyID0gTWF0
aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZpZXdZZWFyICsgMSk7IGRwLnZpZXdNb250aCA9IDE7IH0K
ICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggKz0gMTsKICAgICAgICAgIH0KICAgICAgICAg
IHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAg
aWYgKGJ0bi5kYXRhc2V0LmRwWWVhcikgewogICAgICAgICAgZHAudmlld1llYXIgPSBOdW1iZXIo
YnRuLmRhdGFzZXQuZHBZZWFyKTsKICAgICAgICAgIGRwLm1vZGUgPSAnbW9udGgnOwogICAgICAg
ICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBpZiAoYnRuLmRhdGFzZXQuZHBNb250aCkgewogICAgICAgICAgZHAudmlld01vbnRoID0gTnVt
YmVyKGJ0bi5kYXRhc2V0LmRwTW9udGgpOwogICAgICAgICAgZHAubW9kZSA9ICdkYXknOwogICAg
ICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBpZiAoYnRuLmRhdGFzZXQuZHBEYXkpIHsKICAgICAgICAgIGlmIChkcC50YXJnZXQpIGRw
LnRhcmdldC52YWx1ZSA9IGJ0bi5kYXRhc2V0LmRwRGF5OwogICAgICAgICAgY2xvc2VEYXRlUGlj
a2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNl
dC5kcFF1aWNrKSB7CiAgICAgICAgICBjb25zdCBxID0gYnRuLmRhdGFzZXQuZHBRdWljazsKICAg
ICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAgICAgICBpZiAoZHAudGFy
Z2V0KSB7CiAgICAgICAgICAgIGlmIChxID09PSAnY2xlYXInKSBkcC50YXJnZXQudmFsdWUgPSAn
JzsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzMwJykgZHAudGFyZ2V0LnZhbHVlID0gYWRk
RGF5c0NsYW1wZWQodG9kYXlDbiwgMzApOwogICAgICAgICAgICBlbHNlIGlmIChxID09PSAnOTAn
KSBkcC50YXJnZXQudmFsdWUgPSBhZGREYXlzQ2xhbXBlZCh0b2RheUNuLCA5MCk7CiAgICAgICAg
ICAgIGVsc2UgaWYgKHEgPT09ICcxeScpIGRwLnRhcmdldC52YWx1ZSA9IGFkZFllYXJzQ2xhbXBl
ZCh0b2RheUNuLCAxKTsKICAgICAgICAgIH0KICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwog
ICAgICAgIH0KICAgICAgfSk7CgogICAgICBbJyNkLWV4cCcsICcjYy1leHAnXS5mb3JFYWNoKHNl
bCA9PiB7CiAgICAgICAgY29uc3QgZWwgPSAkKHNlbCk7CiAgICAgICAgZWwuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCAoKSA9PiBvcGVuRGF0ZVBpY2tlcihlbCkpOwogICAgICAgIGVsLmFkZEV2
ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICAgIGlmIChlLmtleSA9PT0gJ0Vu
dGVyJyB8fCBlLmtleSA9PT0gJyAnKSB7CiAgICAgICAgICAgIGUucHJldmVudERlZmF1bHQoKTsK
ICAgICAgICAgICAgb3BlbkRhdGVQaWNrZXIoZWwpOwogICAgICAgICAgfQogICAgICAgIH0pOwog
ICAgICB9KTsKCiAgICAgIGNyZWF0ZURpYWxvZy5hZGRFdmVudExpc3RlbmVyKCdjYW5jZWwnLCBl
ID0+IHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgeyBlLnByZXZlbnREZWZhdWx0KCk7IHJldHVy
bjsgfQogICAgICAgIGlmIChkcC5vcGVuKSB7CiAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7
CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAgICAgIH0pOwogICAgICBb
ZGVsZXRlRGlhbG9nLCByZXNldERpYWxvZ10uZm9yRWFjaChkbGcgPT4gewogICAgICAgIGRsZy5h
ZGRFdmVudExpc3RlbmVyKCdjYW5jZWwnLCBlID0+IHsKICAgICAgICAgIGlmIChzdGF0ZS5idXN5
KSBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgfSk7CiAgICAgIH0pOwogICAgICBjcmVhdGVE
aWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2xvc2UnLCBjbG9zZURhdGVQaWNrZXIpOwoKICAgICAg
ZHJhd2VyTWFzay5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgaWYgKCFzdGF0ZS5i
dXN5KSBjbG9zZURyYXdlcigpOyB9KTsKICAgICAgJCgnI2QtY2xvc2UnKS5hZGRFdmVudExpc3Rl
bmVyKCdjbGljaycsICgpID0+IHsgaWYgKCFzdGF0ZS5idXN5KSBjbG9zZURyYXdlcigpOyB9KTsK
ICAgICAgJCgnI2QtZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7
ICQoJyNkLWV4cCcpLnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAgZG9j
dW1lbnQuYWRkRXZlbnRMaXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewogICAgICAgIGlmIChlLmtl
eSA9PT0gJ0VzY2FwZScpIHsKICAgICAgICAgIGlmIChkcC5vcGVuKSB7CiAgICAgICAgICAgIGUu
cHJldmVudERlZmF1bHQoKTsKICAgICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAg
ICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIGlmICghc3RhdGUuYnVzeSAmJiBzdGF0
ZS5kcmF3ZXJVc2VyICE9PSBudWxsICYmICFyZXNldERpYWxvZy5vcGVuICYmICFkZWxldGVEaWFs
b2cub3BlbiAmJiAhcmVzZXRSZXN1bHREaWFsb2cub3BlbikgewogICAgICAgICAgICBjbG9zZURy
YXdlcigpOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgfSk7CgogICAgICBmdW5jdGlvbiBw
YXJzZU1icHNJbnB1dChyYXcpIHsKICAgICAgICBjb25zdCBzID0gU3RyaW5nKHJhdyA/PyAnJyku
dHJpbSgpOwogICAgICAgIGlmICghcykgcmV0dXJuIDA7CiAgICAgICAgaWYgKCEvXlxkKyQvLnRl
c3QocykpIHJldHVybiBudWxsOwogICAgICAgIGNvbnN0IG4gPSBOdW1iZXIocyk7CiAgICAgICAg
aWYgKCFOdW1iZXIuaXNTYWZlSW50ZWdlcihuKSB8fCBuIDwgMCB8fCBuID4gMTAwMDAwKSByZXR1
cm4gbnVsbDsKICAgICAgICByZXR1cm4gbjsKICAgICAgfQoKICAgICAgJCgnI2RyYXdlci1mb3Jt
JykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2
ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4g
dS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyKSByZXR1
cm47CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gdXNlci5pc19hZG1pbiA/ICcnIDogJCgnI2Qt
ZXhwJykudmFsdWUudHJpbSgpOwogICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7
Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6Xm
nJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJ
JywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHF1b3Rh
R2IgPSBOdW1iZXIoJCgnI2QtcXVvdGEnKS52YWx1ZSk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNG
aW5pdGUocXVvdGFHYikgfHwgcXVvdGFHYiA8IDApIHsKICAgICAgICAgIHRvYXN0KCfmtYHph4/p
mZDpop3lv4XpobvkuLrkuI3lsI/kuo4gMCDnmoTmlbDlrZcnLCB0cnVlKTsKICAgICAgICAgIHJl
dHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgZG93bk1icHMgPSBwYXJzZU1icHNJbnB1dCgk
KCcjZC1kb3duLW1icHMnKS52YWx1ZSk7CiAgICAgICAgY29uc3QgdXBNYnBzID0gcGFyc2VNYnBz
SW5wdXQoJCgnI2QtdXAtbWJwcycpLnZhbHVlKTsKICAgICAgICBpZiAoZG93bk1icHMgPT09IG51
bGwgfHwgdXBNYnBzID09PSBudWxsKSB7CiAgICAgICAgICB0b2FzdCgn572R6YCf5LiK6ZmQ6K+3
5aGr5YaZIDDigJMxMDAwMDAg5LmL6Ze055qE5pW05pWw77yIMCDooajnpLrkuI3pmZDpgJ/vvIkn
LCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcGF5bG9h
ZCA9IHsKICAgICAgICAgIHF1b3RhX2diOiBxdW90YUdiLAogICAgICAgICAgbm90ZTogJCgnI2Qt
bm90ZScpLnZhbHVlLnRyaW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAg
ICAgICAgIHN1Yl9tb2RlOiAkKCcjZC1tb2RlJykudmFsdWUsCiAgICAgICAgICBkb3duX21icHM6
IGRvd25NYnBzLAogICAgICAgICAgdXBfbWJwczogdXBNYnBzLAogICAgICAgICAgYXNzaWduZWRf
aXBzOiByZWFkSXBQaWNrZXIoJCgnI2QtaXAtbGlzdCcpKQogICAgICAgIH07CiAgICAgICAgYXdh
aXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VyLnVz
ZXJuYW1lKX0vcHJvZmlsZWAsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgcGF5bG9hZCwK
ICAgICAgICAgIGDlt7Lmm7TmlrAgJHt1c2VyLnVzZXJuYW1lfSDnmoTotYTmlplgLAogICAgICAg
ICAgewogICAgICAgICAgICBidG46ICQoJyNkLXNhdmUnKSwKICAgICAgICAgICAgbG9hZGluZ1Rl
eHQ6ICfkv53lrZjkuK3igKYnLAogICAgICAgICAgICBvdmVybGF5Q29udGFpbmVyOiBkcmF3ZXIs
CiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+ato+WcqOS/neWtmOi1hOaWmeKApicsCiAgICAg
ICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjlhpnlhaXmlbDmja7lupPlubbmm7TmlrDnlKjmiLfo
rqLpmIUnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICfotYTmlpnlt7Lkv53lrZgnLAogICAg
ICAgICAgICBvblN1Y2Nlc3M6ICgpID0+IGNsb3NlRHJhd2VyKCkKICAgICAgICAgIH0KICAgICAg
ICApOwogICAgICB9KTsKCiAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMu
ZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICgh
dXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgY29uc3QgbmV4dEVuYWJsZWQg
PSAhdXNlci5lbmFibGVkOwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAg
ICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3N0YXR1c2As
CiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgeyBlbmFibGVkOiBuZXh0RW5hYmxlZCB9LAog
ICAgICAgICAgYOeUqOaItyAke3VzZXIudXNlcm5hbWV9IOW3siR7bmV4dEVuYWJsZWQgPyAn5ZCv
55SoJyA6ICflgZznlKgnfWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2QtdG9n
Z2xlLWJ0bicpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogbmV4dEVuYWJsZWQgPyAn5ZCv55So
5Lit4oCmJyA6ICflgZznlKjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBp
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
YXdlclVzZXI7CiAgICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGF3YWl0IG11
dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfS9y
ZXNldC1jcmVkZW50aWFsc2AsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICB7fSwKICAgICAg
ICAgICcnLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNyZXNldC1jb25maXJtJyks
CiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn6YeN572u5Lit4oCmJywKICAgICAgICAgICAgb3Zl
cmxheUNvbnRhaW5lcjogcmVzZXREaWFsb2csCiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+at
o+WcqOmHjee9ruWHreaNruKApicsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjova7m
jaLorqLpmIXku6TniYzkuI7oioLngrnlr4bnoIEnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6
ICflh63mja7lt7Lph43nva4nLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5jIHJlcyA9PiB7
CiAgICAgICAgICAgICAgYXdhaXQgc21vb3RoQ2xvc2VEaWFsb2cocmVzZXREaWFsb2cpOwogICAg
ICAgICAgICAgIHN0YXRlLnJlc2V0UmVzdWx0VXJsID0gcmVzLnN1YnNjcmlwdGlvbiB8fCAnJzsK
ICAgICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LWNvcHknKS50ZXh0Q29udGVudCA9IGDlt7Lp
h43nva4gJHt1c2VybmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB77yM5pen5Yet
6K+B5bey56uL5Y2z5aSx5pWI44CCYDsKICAgICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LXVy
bCcpLnRleHRDb250ZW50ID0gc3RhdGUucmVzZXRSZXN1bHRVcmw7CiAgICAgICAgICAgICAgaWYg
KHN0YXRlLnJlc2V0UmVzdWx0VXJsKSB7CiAgICAgICAgICAgICAgICBhd2FpdCBjb3B5VGV4dChz
dGF0ZS5yZXNldFJlc3VsdFVybCwgYCR7dXNlcm5hbWV9IOeahOaWsOiuoumYheWcsOWdgOW3suiH
quWKqOWkjeWItmApOwogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICB0b2Fz
dChgJHt1c2VybmFtZX0g55qE6K6i6ZiF5LiO5a+G56CB5bey6YeN572uYCk7CiAgICAgICAgICAg
ICAgfQogICAgICAgICAgICAgIHJlc2V0UmVzdWx0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAg
ICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAkKCcjcmVzZXQt
cmVzdWx0LWNvcHktYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAg
ICAgaWYgKHN0YXRlLnJlc2V0UmVzdWx0VXJsKSBjb3B5VGV4dChzdGF0ZS5yZXNldFJlc3VsdFVy
bCwgJ+aWsOiuoumYheWcsOWdgOW3suWkjeWIticpOwogICAgICB9KTsKCiAgICAgICQoJyNkLWRl
bGV0ZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25z
dCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdl
clVzZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAg
ICAgJCgnI2RlbGV0ZS1jb3B5JykudGV4dENvbnRlbnQgPSBg5Yig6ZmkICR7dXNlci51c2VybmFt
ZX0g5ZCO77yM5YW26K6i6ZiF5Zyw5Z2A5ZKMIEh5c3RlcmlhMiAvIFRVSUMg5Yet5o2u5bCG56uL
5Y2z5aSx5pWI77yM5q2k5pON5L2c5LiN5Y+v5pKk6ZSA44CCYDsKICAgICAgICBkZWxldGVEaWFs
b2cuc2hvd01vZGFsKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RlbGV0ZS1jb25maXJtJykuYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlcm5h
bWUgPSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5hbWUpIHJldHVybjsKICAg
ICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50
KHVzZXJuYW1lKX1gLAogICAgICAgICAgJ0RFTEVURScsCiAgICAgICAgICB1bmRlZmluZWQsCiAg
ICAgICAgICBg55So5oi3ICR7dXNlcm5hbWV9IOW3suWIoOmZpGAsCiAgICAgICAgICB7CiAgICAg
ICAgICAgIGJ0bjogJCgnI2RlbGV0ZS1jb25maXJtJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0
OiAn5Yig6Zmk5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjogZGVsZXRlRGlh
bG9nLAogICAgICAgICAgICBsb2FkaW5nVGl0bGU6IGDmraPlnKjliKDpmaQgJHt1c2VybmFtZX3i
gKZgLAogICAgICAgICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo5riF55CG5pWw5o2u5bqT6K6w5b2V
5bm25Zue5pS256uv5Y+jJywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So5oi35bey5Yig
6ZmkJywKICAgICAgICAgICAgb25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAgICAgICAgICAg
YXdhaXQgc21vb3RoQ2xvc2VEaWFsb2coZGVsZXRlRGlhbG9nKTsKICAgICAgICAgICAgICBjbG9z
ZURyYXdlcigpOwogICAgICAgICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7
CgogICAgICAvKiBDYXJkICYgVGFibGUgQ2xpY2sgRGVsZWdhdGlvbiAqLwogICAgICBmdW5jdGlv
biBoYW5kbGVVc2VyQWN0aW9uKGUpIHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9z
ZXN0KCdbZGF0YS1hY3Rpb25dJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBj
b25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IGJ0bi5kYXRh
c2V0LnVzZXIpOwogICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0
YXNldC5hY3Rpb24gPT09ICdjb3B5JykgewogICAgICAgICAgY29weVRleHQodXNlci5zdWJzY3Jp
cHRpb24sIGAke3VzZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOW3suWkjeWItmApOwogICAg
ICAgIH0gZWxzZSBpZiAoYnRuLmRhdGFzZXQuYWN0aW9uID09PSAnbWFuYWdlJykgewogICAgICAg
ICAgb3BlbkRyYXdlcih1c2VyKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgY2FyZHNCb3guYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCBoYW5kbGVVc2VyQWN0aW9uKTsKICAgICAgdGFibGVCb2R5
LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CgogICAgICAvKiBD
cmVhdGUgVXNlciBEaWFsb2cgKi8KICAgICAgJCQoJy5wcmVzZXQtcm93W2RhdGEtc3BlZWQtdGFy
Z2V0XScpLmZvckVhY2gocm93ID0+IHsKICAgICAgICByb3cuYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCBlID0+IHsKICAgICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJy5wcmVz
ZXQtY2hpcCcpOwogICAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICAgIGNvbnN0IHBy
ZWZpeCA9IHJvdy5kYXRhc2V0LnNwZWVkVGFyZ2V0OwogICAgICAgICAgY29uc3QgZG93bkVsID0g
JChgIyR7cHJlZml4fS1kb3duLW1icHNgKTsKICAgICAgICAgIGNvbnN0IHVwRWwgPSAkKGAjJHtw
cmVmaXh9LXVwLW1icHNgKTsKICAgICAgICAgIGlmIChkb3duRWwpIGRvd25FbC52YWx1ZSA9IGJ0
bi5kYXRhc2V0LmRvd24gfHwgJzAnOwogICAgICAgICAgaWYgKHVwRWwpIHVwRWwudmFsdWUgPSBi
dG4uZGF0YXNldC51cCB8fCAnMCc7CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2Fk
ZC11c2VyLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICQo
JyNjLXVzZXJuYW1lJykudmFsdWUgPSAnJzsKICAgICAgICAkKCcjYy1xdW90YScpLnZhbHVlID0g
JzEwMCc7CiAgICAgICAgJCgnI2Mtbm90ZScpLnZhbHVlID0gJyc7CiAgICAgICAgJCgnI2MtbW9k
ZScpLnZhbHVlID0gJ2NhbXB1cyc7CiAgICAgICAgJCgnI2MtZXhwJykudmFsdWUgPSAnJzsKICAg
ICAgICAkKCcjYy1kb3duLW1icHMnKS52YWx1ZSA9ICcwJzsKICAgICAgICAkKCcjYy11cC1tYnBz
JykudmFsdWUgPSAnMCc7CiAgICAgICAgcmVuZGVySXBQaWNrZXIoJCgnI2MtaXAtbGlzdCcpLCBb
XSk7CiAgICAgICAgY3JlYXRlRGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAgICQoJyNjLXVzZXJu
YW1lJykuZm9jdXMoKTsKICAgICAgfSk7CiAgICAgICQoJyNjLWV4cC1jbGVhcicpLmFkZEV2ZW50
TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcjYy1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURh
dGVQaWNrZXIoKTsgfSk7CiAgICAgICQoJyNjcmVhdGUtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIo
J3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAg
ICBjb25zdCB1c2VybmFtZSA9ICQoJyNjLXVzZXJuYW1lJykudmFsdWUudHJpbSgpOwogICAgICAg
IGNvbnN0IGV4cGlyZXNBdCA9ICQoJyNjLWV4cCcpLnZhbHVlLnRyaW0oKTsKICAgICAgICBpZiAo
ZXhwaXJlc0F0ICYmICEvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVzdChleHBpcmVzQXQpKSB7CiAg
ICAgICAgICB0b2FzdCgn5Yiw5pyf5pel5pyf5qC85byP5LiN5q2j56Gu77yM6K+36L6T5YWlIDQg
5L2N5bm05Lu977yIWVlZWS1NTS1ERO+8iScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBjb25zdCBxdW90YUdiID0gTnVtYmVyKCQoJyNjLXF1b3RhJykudmFsdWUp
OwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhR2IpIHx8IHF1b3RhR2IgPCAwKSB7
CiAgICAgICAgICB0b2FzdCgn5rWB6YeP6ZmQ6aKd5b+F6aG75Li65LiN5bCP5LqOIDAg55qE5pWw
5a2XJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRv
d25NYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2MtZG93bi1tYnBzJykudmFsdWUpOwogICAgICAg
IGNvbnN0IHVwTWJwcyA9IHBhcnNlTWJwc0lucHV0KCQoJyNjLXVwLW1icHMnKS52YWx1ZSk7CiAg
ICAgICAgaWYgKGRvd25NYnBzID09PSBudWxsIHx8IHVwTWJwcyA9PT0gbnVsbCkgewogICAgICAg
ICAgdG9hc3QoJ+e9kemAn+S4iumZkOivt+Whq+WGmSAw4oCTMTAwMDAwIOS5i+mXtOeahOaVtOaV
sO+8iDAg6KGo56S65LiN6ZmQ6YCf77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAg
ICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB1c2VybmFtZSwKICAgICAg
ICAgIHF1b3RhX2diOiBxdW90YUdiLAogICAgICAgICAgbm90ZTogJCgnI2Mtbm90ZScpLnZhbHVl
LnRyaW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAgIHN1Yl9t
b2RlOiAkKCcjYy1tb2RlJykudmFsdWUsCiAgICAgICAgICBkb3duX21icHM6IGRvd25NYnBzLAog
ICAgICAgICAgdXBfbWJwczogdXBNYnBzLAogICAgICAgICAgYXNzaWduZWRfaXBzOiByZWFkSXBQ
aWNrZXIoJCgnI2MtaXAtbGlzdCcpKQogICAgICAgIH07CiAgICAgICAgYXdhaXQgbXV0YXRlKAog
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
ICAgICAgYnRuLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICAgaWYg
KHN0YXRlLmJ1c3kpIHJldHVybjsKICAgICAgICAgIGNvbnN0IGRsZyA9ICQoYCMke2J0bi5kYXRh
c2V0LmNsb3NlfWApOwogICAgICAgICAgaWYgKGRsZyAmJiBkbGcub3BlbikgZGxnLmNsb3NlKCk7
CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgLyogU2V0dGluZ3MgRm9ybSAqLwogICAgICBm
dW5jdGlvbiBzeW5jQXV0b0Rpc2FibGVTd2l0Y2goKSB7CiAgICAgICAgY29uc3Qgc3cgPSAkKCcj
c2V0LWF1dG8tZGlzYWJsZScpOwogICAgICAgIHN3LmNsYXNzTGlzdC50b2dnbGUoJ29uJywgc3Rh
dGUuYXV0b0Rpc2FibGUpOwogICAgICAgIHN3LnNldEF0dHJpYnV0ZSgnYXJpYS1jaGVja2VkJywg
U3RyaW5nKHN0YXRlLmF1dG9EaXNhYmxlKSk7CiAgICAgIH0KICAgICAgJCgnI3NldC1hdXRvLWRp
c2FibGUnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBzdGF0ZS5h
dXRvRGlzYWJsZSA9ICFzdGF0ZS5hdXRvRGlzYWJsZTsKICAgICAgICBzdGF0ZS5zZXR0aW5nc0Rp
cnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jQXV0b0Rpc2FibGVTd2l0Y2goKTsKICAgICAgfSk7CiAg
ICAgICQoJyNzZXQtcXVvdGEtdGInKS5hZGRFdmVudExpc3RlbmVyKCdpbnB1dCcsICgpID0+IHsg
c3RhdGUuc2V0dGluZ3NEaXJ0eSA9IHRydWU7IH0pOwogICAgICAkKCcjc2V0LXJlc2V0LWRheScp
LmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4geyBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0g
dHJ1ZTsgfSk7CgogICAgICAkKCcjc2V0dGluZ3MtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1
Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICBj
b25zdCBxdW90YVRiID0gTnVtYmVyKCQoJyNzZXQtcXVvdGEtdGInKS52YWx1ZSk7CiAgICAgICAg
Y29uc3QgcmVzZXREYXlSYXcgPSAkKCcjc2V0LXJlc2V0LWRheScpLnZhbHVlLnRyaW0oKTsKICAg
ICAgICBjb25zdCByZXNldERheSA9IC9eXGQrJC8udGVzdChyZXNldERheVJhdykgPyBOdW1iZXIo
cmVzZXREYXlSYXcpIDogTmFOOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhVGIp
IHx8IHF1b3RhVGIgPD0gMCkgewogICAgICAgICAgdG9hc3QoJ+acjeWKoeWZqOaciOa1gemHj+S4
iumZkOW/hemhu+Wkp+S6jiAwJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQog
ICAgICAgIGlmICghTnVtYmVyLmlzSW50ZWdlcihyZXNldERheSkgfHwgcmVzZXREYXkgPCAxIHx8
IHJlc2V0RGF5ID4gMzEpIHsKICAgICAgICAgIHRvYXN0KCfotKbljZXph43nva7ml6Xlv4Xpobvk
uLogMeKAkzMxIOS5i+mXtOeahOaVtOaVsCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3NlcnZl
ci1xdW90YScsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgewogICAgICAgICAgICBxdW90
YV90YjogcXVvdGFUYiwKICAgICAgICAgICAgYmlsbGluZ19yZXNldF9kYXk6IHJlc2V0RGF5LAog
ICAgICAgICAgICBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YTogc3RhdGUuYXV0b0Rpc2FibGUKICAg
ICAgICAgIH0sCiAgICAgICAgICAn6LSm5Y2V5LiO6YWN6aKd6K6+572u5bey5L+d5a2YJywKICAg
ICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjc2V0dGluZ3Mtc3VibWl0JyksCiAgICAgICAg
ICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJwogICAgICAgICAgfQogICAgICAgICk7CiAg
ICAgICAgaWYgKHJlcykgc3RhdGUuc2V0dGluZ3NEaXJ0eSA9IGZhbHNlOwogICAgICB9KTsKCiAg
ICAgIC8qIFNlcnZlciBIZWFsdGggKDVzIGluZGVwZW5kZW50IHBvbGxpbmcgdmlhIEdFVCBhcGkv
c3lzdGVtKSAqLwogICAgICBmdW5jdGlvbiBmb3JtYXRVcHRpbWUoc2VjKSB7CiAgICAgICAgaWYg
KHNlYyA9PT0gbnVsbCB8fCBzZWMgPT09IHVuZGVmaW5lZCB8fCAhTnVtYmVyLmlzRmluaXRlKE51
bWJlcihzZWMpKSB8fCBOdW1iZXIoc2VjKSA8IDApIHJldHVybiAn4oCUJzsKICAgICAgICBjb25z
dCB0b3RhbCA9IE1hdGguZmxvb3IoTnVtYmVyKHNlYykpOwogICAgICAgIGNvbnN0IGQgPSBNYXRo
LmZsb29yKHRvdGFsIC8gODY0MDApOwogICAgICAgIGNvbnN0IGggPSBNYXRoLmZsb29yKCh0b3Rh
bCAlIDg2NDAwKSAvIDM2MDApOwogICAgICAgIGNvbnN0IG0gPSBNYXRoLmZsb29yKCh0b3RhbCAl
IDM2MDApIC8gNjApOwogICAgICAgIGNvbnN0IHMgPSB0b3RhbCAlIDYwOwogICAgICAgIGlmIChk
ID4gMCkgcmV0dXJuIGDlt7Lov5DooYwgJHtkfeWkqSAke2h95bCP5pe2ICR7bX3liIZgOwogICAg
ICAgIGlmIChoID4gMCkgcmV0dXJuIGDlt7Lov5DooYwgJHtofeWwj+aXtiAke2195YiGYDsKICAg
ICAgICBpZiAobSA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7bX3liIYgJHtzfeenkmA7CiAgICAg
ICAgcmV0dXJuIGDlt7Lov5DooYwgJHtzfeenkmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNl
dFN5c0Jhcih2YWxJZCwgYmFySWQsIHBjdCkgewogICAgICAgIGNvbnN0IHZhbEVsID0gJCh2YWxJ
ZCk7CiAgICAgICAgY29uc3QgYmFyRWwgPSAkKGJhcklkKTsKICAgICAgICBpZiAocGN0ID09PSBu
dWxsIHx8IHBjdCA9PT0gdW5kZWZpbmVkIHx8ICFOdW1iZXIuaXNGaW5pdGUoTnVtYmVyKHBjdCkp
KSB7CiAgICAgICAgICB2YWxFbC50ZXh0Q29udGVudCA9ICfigJQnOwogICAgICAgICAgYmFyRWwu
c3R5bGUud2lkdGggPSAnMCUnOwogICAgICAgICAgYmFyRWwuY2xhc3NOYW1lID0gJyc7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IG4gPSBNYXRoLm1heCgwLCBNYXRo
Lm1pbigxMDAsIE51bWJlcihwY3QpKSk7CiAgICAgICAgdmFsRWwudGV4dENvbnRlbnQgPSBgJHtu
LnRvRml4ZWQoMSl9JWA7CiAgICAgICAgYmFyRWwuc3R5bGUud2lkdGggPSBgJHtuLnRvRml4ZWQo
MSl9JWA7CiAgICAgICAgYmFyRWwuY2xhc3NOYW1lID0gbiA+PSA5MCA/ICdkYW5nZXInIDogbiA+
PSA3NSA/ICd3YXJuJyA6ICcnOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJTeXN0ZW0o
ZGF0YSkgewogICAgICAgIGNvbnN0IHNiID0gZGF0YS5zaW5nX2JveCB8fCB7fTsKICAgICAgICBj
b25zdCBiYWRnZSA9ICQoJyNzeXMtc3RhdHVzLWJhZGdlJyk7CiAgICAgICAgY29uc3Qgc3QgPSBT
dHJpbmcoc2IuYWN0aXZlX3N0YXRlIHx8ICd1bmtub3duJyk7CiAgICAgICAgaWYgKHN0ID09PSAn
YWN0aXZlJykgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIGdvb2QnOwogICAg
ICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn6L+Q6KGM5LitJzsKICAgICAgICB9IGVsc2UgaWYg
KHN0ID09PSAnZHJ5LXJ1bicpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSBh
Y2NlbnQnOwogICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5rKZ55uS6aKE6KeIJzsKICAg
ICAgICB9IGVsc2UgaWYgKHN0ID09PSAnaW5hY3RpdmUnIHx8IHN0ID09PSAnZmFpbGVkJyB8fCBz
dCA9PT0gJ2RlYWN0aXZhdGluZycpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRn
ZSBkYW5nZXInOwogICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5bey5YGc5q2iJzsKICAg
ICAgICB9IGVsc2UgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlJzsKICAgICAg
ICAgIGJhZGdlLnRleHRDb250ZW50ID0gc3QgPT09ICd1bmtub3duJyA/ICfnirbmgIHmnKrnn6Un
IDogc3Q7CiAgICAgICAgfQogICAgICAgICQoJyNzeXMtdXB0aW1lJykudGV4dENvbnRlbnQgPSBm
b3JtYXRVcHRpbWUoc2IudXB0aW1lX3NlY29uZHMpOwogICAgICAgIHNldFN5c0JhcignI3N5cy1j
cHUtdmFsJywgJyNzeXMtY3B1LWJhcicsIGRhdGEuY3B1X3BlcmNlbnQpOwogICAgICAgIHNldFN5
c0JhcignI3N5cy1tZW0tdmFsJywgJyNzeXMtbWVtLWJhcicsIGRhdGEubWVtb3J5ID8gZGF0YS5t
ZW1vcnkucGVyY2VudCA6IG51bGwpOwogICAgICAgIHNldFN5c0JhcignI3N5cy1kaXNrLXZhbCcs
ICcjc3lzLWRpc2stYmFyJywgZGF0YS5kaXNrID8gZGF0YS5kaXNrLnBlcmNlbnQgOiBudWxsKTsK
CiAgICAgICAgY29uc3QgcGFydHMgPSBbXTsKICAgICAgICBpZiAoZGF0YS5tZW1vcnkgJiYgZGF0
YS5tZW1vcnkudG90YWxfYnl0ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1c2goYOWGheWtmCAke2Zv
cm1hdEJ5dGVzKGRhdGEubWVtb3J5LnVzZWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMoZGF0YS5t
ZW1vcnkudG90YWxfYnl0ZXMpfWApOwogICAgICAgIH0KICAgICAgICBpZiAoZGF0YS5kaXNrICYm
IGRhdGEuZGlzay50b3RhbF9ieXRlcykgewogICAgICAgICAgcGFydHMucHVzaChg56OB55uYICR7
Zm9ybWF0Qnl0ZXMoZGF0YS5kaXNrLnVzZWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMoZGF0YS5k
aXNrLnRvdGFsX2J5dGVzKX1gKTsKICAgICAgICB9CiAgICAgICAgJCgnI3N5cy1kZXRhaWwnKS50
ZXh0Q29udGVudCA9IHBhcnRzLmxlbmd0aAogICAgICAgICAgPyBgJHtwYXJ0cy5qb2luKCcgwrcg
Jyl9IMK3IOavjyA1IOenkuWIt+aWsGAKICAgICAgICAgIDogKHN0ID09PSAnZHJ5LXJ1bicgPyAn
5rKZ55uS6aKE6KeI5qih5byP77yI5peg5a6/5Li75py66LWE5rqQ5pWw5o2u77yJJyA6ICflvZPl
iY3njq/looPmmoLkuI3mlK/mjIHkuLvmnLrotYTmupDph4fpm4YnKTsKICAgICAgfQoKICAgICAg
YXN5bmMgZnVuY3Rpb24gbG9hZFN5c3RlbSgpIHsKICAgICAgICBpZiAoc3RhdGUuc3lzTG9hZGlu
ZykgcmV0dXJuOwogICAgICAgIHN0YXRlLnN5c0xvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7
CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL3N5c3RlbScpOwogICAgICAg
ICAgcmVuZGVyU3lzdGVtKGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAgICQo
JyNzeXMtZGV0YWlsJykudGV4dENvbnRlbnQgPSAn5YGl5bq355uR5o6n5pqC5pe25LiN5Y+v55So
77yM5bCG6Ieq5Yqo6YeN6K+V4oCmJzsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3Rh
dGUuc3lzTG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgLyogRGlyZWN0
IFJ1bGVzIChMZWZ0LVJpZ2h0IFNwbGl0IFBhbmUgKyBlVExEKzEgTm9ybWFsaXphdGlvbikgKi8K
ICAgICAgY29uc3QgTVVMVElfUEFSVF9TVUZGSVhFUyA9IG5ldyBTZXQoWwogICAgICAgICdlZHUu
Y24nLCAnZ292LmNuJywgJ2NvbS5jbicsICduZXQuY24nLCAnb3JnLmNuJywgJ2FjLmNuJywgJ21p
bC5jbicsCiAgICAgICAgJ2NvLnVrJywgJ2FjLnVrJywgJ29yZy51aycsICdnb3YudWsnLAogICAg
ICAgICdjby5qcCcsICdhYy5qcCcsICduZS5qcCcsICdvci5qcCcsICdnby5qcCcsCiAgICAgICAg
J2NvbS5oaycsICdlZHUuaGsnLCAnZ292LmhrJywgJ29yZy5oaycsCiAgICAgICAgJ2NvbS50dycs
ICdlZHUudHcnLCAnZ292LnR3JywgJ29yZy50dycsCiAgICAgICAgJ2NvbS5hdScsICdlZHUuYXUn
LCAnZ292LmF1JywKICAgICAgICAnY29tLnNnJywgJ2VkdS5zZycsCiAgICAgICAgJ2NvLmtyJywg
J2FjLmtyJwogICAgICBdKTsKCiAgICAgIGNvbnN0IERSX0dST1VQX01FVEEgPSB7CiAgICAgICAg
Y25fcGFwZXJzOiB7IHRpdGxlOiAn5Lit5paH6K665paH5bqTJywgZGVzYzogJ+efpee9kSAvIOS4
h+aWuSAvIOe7tOaZriAvIOi2heaYn+etiScgfSwKICAgICAgICBlbl9wYXBlcnM6IHsgdGl0bGU6
ICfoi7HmloforrrmloflupMnLCBkZXNjOiAnSUVFRSAvIEVsc2V2aWVyIC8gU3ByaW5nZXIgLyBO
YXR1cmUg562JJyB9LAogICAgICAgIGNhbXB1c19jb21tb246IHsgdGl0bGU6ICfmlZnogrLnvZEg
ZWR1LmNuJywgZGVzYzogJ+WFqOWbvemrmOagoeWPiuenkeeglOmZouaJgOWfn+WQjScgfSwKICAg
ICAgICBjdXN0b206IHsgdGl0bGU6ICfoh6rlrprkuYnnm7Tov57nvZHnq5knLCBkZXNjOiAn5omL
5Yqo5re75Yqg55qE5YW25LuW6K665paH5oiW5qCh5Zut56uZ54K5JyB9CiAgICAgIH07CgogICAg
ICBmdW5jdGlvbiBub3JtYWxpemVSb290RG9tYWluKHJhdykgewogICAgICAgIGxldCBzID0gU3Ry
aW5nKHJhdyB8fCAnJykudHJpbSgpOwogICAgICAgIGlmICghcykgcmV0dXJuICcnOwogICAgICAg
IHMgPSBzLnJlcGxhY2UoL14tXHMqLywgJycpLnRyaW0oKTsKICAgICAgICBjb25zdCBydWxlTWF0
Y2ggPSAvXkRPTUFJTig/Oi1TVUZGSVgpP1xzKixccyooW14sXHMjXSspL2kuZXhlYyhzKTsKICAg
ICAgICBpZiAocnVsZU1hdGNoKSBzID0gcnVsZU1hdGNoWzFdLnRyaW0oKTsKICAgICAgICBzID0g
cy5yZXBsYWNlKC9eW2EtekEtWl1bYS16QS1aMC05Ky4tXSo6XC9cLy8sICcnKTsKICAgICAgICBz
ID0gcy5zcGxpdCgvWy8/I10vKVswXTsKICAgICAgICBpZiAocy5pbmNsdWRlcygnQCcpKSBzID0g
cy5zcGxpdCgnQCcpLnBvcCgpOwogICAgICAgIGlmIChzLnN0YXJ0c1dpdGgoJ1snKSkgcmV0dXJu
ICcnOwogICAgICAgIHMgPSBzLnNwbGl0KCc6JylbMF0udG9Mb3dlckNhc2UoKS5yZXBsYWNlKC9e
XC4rfFwuKyQvZywgJycpOwogICAgICAgIGlmICghcyB8fCBzLmxlbmd0aCA+IDI1MyB8fCAhcy5p
bmNsdWRlcygnLicpKSByZXR1cm4gJyc7CiAgICAgICAgaWYgKC9eXGQrKD86XC5cZCspezN9JC8u
dGVzdChzKSkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IGxhYmVscyA9IHMuc3BsaXQoJy4nKTsK
ICAgICAgICBmb3IgKGNvbnN0IGxibCBvZiBsYWJlbHMpIHsKICAgICAgICAgIGlmICghL15bYS16
MC05XSg/OlthLXowLTktXXswLDYxfVthLXowLTldKT8kLy50ZXN0KGxibCkpIHJldHVybiAnJzsK
ICAgICAgICB9CiAgICAgICAgaWYgKCEvW2Etel0vLnRlc3QobGFiZWxzW2xhYmVscy5sZW5ndGgg
LSAxXSkpIHJldHVybiAnJzsKICAgICAgICBpZiAoTVVMVElfUEFSVF9TVUZGSVhFUy5oYXMocykp
IHJldHVybiBzOwogICAgICAgIGlmIChsYWJlbHMubGVuZ3RoID49IDMgJiYgTVVMVElfUEFSVF9T
VUZGSVhFUy5oYXMobGFiZWxzLnNsaWNlKC0yKS5qb2luKCcuJykpKSB7CiAgICAgICAgICByZXR1
cm4gbGFiZWxzLnNsaWNlKC0zKS5qb2luKCcuJyk7CiAgICAgICAgfQogICAgICAgIHJldHVybiBs
YWJlbHMuc2xpY2UoLTIpLmpvaW4oJy4nKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0R3Jv
dXBJZHMoKSB7CiAgICAgICAgY29uc3QgaWRzID0gQXJyYXkuaXNBcnJheShzdGF0ZS5kckRhdGEu
YWxsX2dyb3VwcykgJiYgc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMubGVuZ3RoCiAgICAgICAgICA/
IHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzCiAgICAgICAgICA6IFsnY25fcGFwZXJzJywgJ2VuX3Bh
cGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddOwogICAgICAgIHJldHVybiBpZHM7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldFByZXNldEluZm8oZ2lkKSB7CiAgICAgICAgY29uc3Qg
cHJlc2V0cyA9IHN0YXRlLmRyRGF0YS5wcmVzZXRzIHx8IHt9OwogICAgICAgIGxldCBlbnRyeSA9
IG51bGw7CiAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkocHJlc2V0cykpIHsKICAgICAgICAgIGVu
dHJ5ID0gcHJlc2V0cy5maW5kKHAgPT4gcCAmJiBwLmlkID09PSBnaWQpIHx8IG51bGw7CiAgICAg
ICAgfSBlbHNlIGlmIChwcmVzZXRzICYmIHR5cGVvZiBwcmVzZXRzID09PSAnb2JqZWN0Jykgewog
ICAgICAgICAgZW50cnkgPSBwcmVzZXRzW2dpZF0gfHwgbnVsbDsKICAgICAgICB9CiAgICAgICAg
Y29uc3QgZmFsbGJhY2sgPSBEUl9HUk9VUF9NRVRBW2dpZF0gfHwgeyB0aXRsZTogZ2lkLCBkZXNj
OiAnJyB9OwogICAgICAgIGxldCByYXdEb21haW5zID0gW107CiAgICAgICAgaWYgKEFycmF5Lmlz
QXJyYXkoZW50cnkpKSByYXdEb21haW5zID0gZW50cnk7CiAgICAgICAgZWxzZSBpZiAoZW50cnkg
JiYgdHlwZW9mIGVudHJ5ID09PSAnb2JqZWN0JykgcmF3RG9tYWlucyA9IGVudHJ5LmRvbWFpbnMg
fHwgZW50cnkuc2l0ZXMgfHwgW107CiAgICAgICAgY29uc3QgZG9tYWlucyA9IHJhd0RvbWFpbnMu
bWFwKGl0ZW0gPT4gewogICAgICAgICAgaWYgKHR5cGVvZiBpdGVtID09PSAnc3RyaW5nJykgcmV0
dXJuIHsgZG9tYWluOiBpdGVtLCBsYWJlbDogaXRlbSB9OwogICAgICAgICAgcmV0dXJuIHsgZG9t
YWluOiBTdHJpbmcoaXRlbS5kb21haW4gfHwgJycpLCBsYWJlbDogU3RyaW5nKGl0ZW0ubGFiZWwg
fHwgaXRlbS5uYW1lIHx8IGl0ZW0uZG9tYWluIHx8ICcnKSB9OwogICAgICAgIH0pLmZpbHRlcihp
dGVtID0+IGl0ZW0uZG9tYWluKTsKICAgICAgICByZXR1cm4gewogICAgICAgICAgaWQ6IGdpZCwK
ICAgICAgICAgIHRpdGxlOiAoZW50cnkgJiYgIUFycmF5LmlzQXJyYXkoZW50cnkpICYmIChlbnRy
eS50aXRsZSB8fCBlbnRyeS5uYW1lKSkgfHwgZmFsbGJhY2sudGl0bGUsCiAgICAgICAgICBkZXNj
OiAoZW50cnkgJiYgIUFycmF5LmlzQXJyYXkoZW50cnkpICYmIGVudHJ5LmRlc2MpIHx8IGZhbGxi
YWNrLmRlc2MsCiAgICAgICAgICBkb21haW5zCiAgICAgICAgfTsKICAgICAgfQoKICAgICAgYXN5
bmMgZnVuY3Rpb24gbG9hZERpcmVjdFJ1bGVzKCkgewogICAgICAgIGlmIChzdGF0ZS5kckxvYWRp
bmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5kckxvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7
CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2RpcmVjdC1ydWxlcycpOwog
ICAgICAgICAgc3RhdGUuZHJEYXRhID0gewogICAgICAgICAgICBwcmVzZXRzOiBkYXRhLnByZXNl
dHMgfHwge30sCiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEu
ZW5hYmxlZF9ncm91cHMpID8gZGF0YS5lbmFibGVkX2dyb3VwcyA6IFsnY3VzdG9tJ10sCiAgICAg
ICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IEFycmF5LmlzQXJyYXkoZGF0YS5kaXNhYmxlZF9kb21h
aW5zKSA/IGRhdGEuZGlzYWJsZWRfZG9tYWlucyA6IFtdLAogICAgICAgICAgICBjdXN0b21fZW50
cmllczogQXJyYXkuaXNBcnJheShkYXRhLmN1c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3VzdG9tX2Vu
dHJpZXMgOiBbXSwKICAgICAgICAgICAgYWxsX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmFs
bF9ncm91cHMpICYmIGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGgKICAgICAgICAgICAgICA/IGRhdGEu
YWxsX2dyb3VwcwogICAgICAgICAgICAgIDogWydjbl9wYXBlcnMnLCAnZW5fcGFwZXJzJywgJ2Nh
bXB1c19jb21tb24nLCAnY3VzdG9tJ10KICAgICAgICAgIH07CiAgICAgICAgICBzdGF0ZS5kckxv
YWRlZCA9IHRydWU7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIH0gY2F0
Y2ggKGVycikgewogICAgICAgICAgcnVsZXNOYXYuaW5uZXJIVE1MID0gYDxkaXYgY2xhc3M9InYt
c3ViIiBzdHlsZT0icGFkZGluZzoxMnB4O2NvbG9yOnZhcigtLWRhbmdlcikiPuWKoOi9veWksei0
pe+8miR7ZXNjYXBlSHRtbChlcnIubWVzc2FnZSl9PC9kaXY+YDsKICAgICAgICB9IGZpbmFsbHkg
ewogICAgICAgICAgc3RhdGUuZHJMb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9Cgog
ICAgICBhc3luYyBmdW5jdGlvbiBzYXZlRGlyZWN0UnVsZXMobmV4dFBheWxvYWQsIHN1Y2Nlc3NN
c2cpIHsKICAgICAgICBpZiAoc3RhdGUuZHJTYXZpbmcpIHJldHVybiBmYWxzZTsKICAgICAgICBz
dGF0ZS5kclNhdmluZyA9IHRydWU7CiAgICAgICAgY29uc3QgYWRkQnRuID0gJCgnI2RyLWFkZC1i
dG4nKTsKICAgICAgICBpZiAoYWRkQnRuKSBhZGRCdG4uZGlzYWJsZWQgPSB0cnVlOwogICAgICAg
IHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2RpcmVjdC1ydWxl
cycsIHsKICAgICAgICAgICAgbWV0aG9kOiAnUFVUJywKICAgICAgICAgICAgYm9keTogSlNPTi5z
dHJpbmdpZnkoewogICAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBuZXh0UGF5bG9hZC5lbmFi
bGVkX2dyb3VwcywKICAgICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBuZXh0UGF5bG9hZC5k
aXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0UGF5bG9h
ZC5jdXN0b21fZW50cmllcwogICAgICAgICAgICB9KQogICAgICAgICAgfSk7CiAgICAgICAgICBz
dGF0ZS5kckRhdGEgPSB7CiAgICAgICAgICAgIHByZXNldHM6IGRhdGEucHJlc2V0cyB8fCBzdGF0
ZS5kckRhdGEucHJlc2V0cywKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFycmF5LmlzQXJy
YXkoZGF0YS5lbmFibGVkX2dyb3VwcykgPyBkYXRhLmVuYWJsZWRfZ3JvdXBzIDogbmV4dFBheWxv
YWQuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IEFycmF5Lmlz
QXJyYXkoZGF0YS5kaXNhYmxlZF9kb21haW5zKSA/IGRhdGEuZGlzYWJsZWRfZG9tYWlucyA6IG5l
eHRQYXlsb2FkLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBB
cnJheS5pc0FycmF5KGRhdGEuY3VzdG9tX2VudHJpZXMpID8gZGF0YS5jdXN0b21fZW50cmllcyA6
IG5leHRQYXlsb2FkLmN1c3RvbV9lbnRyaWVzLAogICAgICAgICAgICBhbGxfZ3JvdXBzOiBBcnJh
eS5pc0FycmF5KGRhdGEuYWxsX2dyb3VwcykgJiYgZGF0YS5hbGxfZ3JvdXBzLmxlbmd0aCA/IGRh
dGEuYWxsX2dyb3VwcyA6IHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzCiAgICAgICAgICB9OwogICAg
ICAgICAgc3RhdGUuZHJMb2FkZWQgPSB0cnVlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMo
KTsKICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAgICAg
IHJldHVybiB0cnVlOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgdG9hc3QoZXJy
Lm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAgcmV0dXJuIGZhbHNlOwogICAgICAgIH0gZmluYWxs
eSB7CiAgICAgICAgICBzdGF0ZS5kclNhdmluZyA9IGZhbHNlOwogICAgICAgICAgY29uc3QgYnRu
QWZ0ZXIgPSAkKCcjZHItYWRkLWJ0bicpOwogICAgICAgICAgaWYgKGJ0bkFmdGVyKSBidG5BZnRl
ci5kaXNhYmxlZCA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gbGF0
ZW5jeUNsYXNzKG1zKSB7CiAgICAgICAgaWYgKG1zID09PSBudWxsIHx8IG1zID09PSB1bmRlZmlu
ZWQpIHJldHVybiAnZmFzdCc7CiAgICAgICAgaWYgKG1zIDwgMTUwKSByZXR1cm4gJ2Zhc3QnOwog
ICAgICAgIGlmIChtcyA8PSA0MDApIHJldHVybiAnbWlkJzsKICAgICAgICByZXR1cm4gJ3Nsb3cn
OwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJEb21haW5DaGVja0JhZGdlKGRvbWFpbikg
ewogICAgICAgIGNvbnN0IHJlcyA9IHN0YXRlLmRyQ2hlY2tzW2RvbWFpbl07CiAgICAgICAgaWYg
KCFyZXMpIHJldHVybiAnJzsKICAgICAgICBpZiAocmVzLm9rKSB7CiAgICAgICAgICBjb25zdCBs
YXRIdG1sID0gcmVzLnN0YXR1cyA9PT0gJ3N1ZmZpeCcKICAgICAgICAgICAgPyAnPHNwYW4gY2xh
c3M9ImRyLWxhdCBmYXN0Ij7lkI7nvIA8L3NwYW4+JwogICAgICAgICAgICA6ICh0eXBlb2YgcmVz
LmxhdGVuY3lfbXMgPT09ICdudW1iZXInCiAgICAgICAgICAgICAgPyBgPHNwYW4gY2xhc3M9ImRy
LWxhdCAke2xhdGVuY3lDbGFzcyhyZXMubGF0ZW5jeV9tcyl9Ij4ke3Jlcy5sYXRlbmN5X21zfW1z
PC9zcGFuPmAKICAgICAgICAgICAgICA6ICcnKTsKICAgICAgICAgIHJldHVybiBgPHNwYW4gY2xh
c3M9ImRyLXN0YXR1cyIgdGl0bGU9IiR7ZXNjYXBlSHRtbChyZXMubWVzc2FnZSB8fCAn5Y+v5q2j
5bi46L+e5o6lJyl9Ij48c3BhbiBjbGFzcz0iZHItbWFyay1vayI+4pyTPC9zcGFuPiR7bGF0SHRt
bH08L3NwYW4+YDsKICAgICAgICB9CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iZHItc3Rh
dHVzIiB0aXRsZT0iJHtlc2NhcGVIdG1sKHJlcy5tZXNzYWdlIHx8ICfml6Dms5Xov57mjqUnKX0i
PjxzcGFuIGNsYXNzPSJkci1tYXJrLWZhaWwiPuKclTwvc3Bhbj48L3NwYW4+YDsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gY29sbGVjdEdyb3VwRG9tYWlucyhnaWQpIHsKICAgICAgICBjb25zdCBp
bmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgIGNvbnN0IGxpc3QgPSBpbmZvLmRvbWFp
bnMubWFwKGQgPT4gZC5kb21haW4pOwogICAgICAgIChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJp
ZXMgfHwgW10pLmZvckVhY2goZSA9PiB7CiAgICAgICAgICBpZiAoZS5ncm91cCA9PT0gZ2lkICYm
ICFsaXN0LmluY2x1ZGVzKGUuZG9tYWluKSkgbGlzdC5wdXNoKGUuZG9tYWluKTsKICAgICAgICB9
KTsKICAgICAgICByZXR1cm4gbGlzdDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY29sbGVjdEFs
bERpcmVjdERvbWFpbnMoKSB7CiAgICAgICAgY29uc3QgYWxsID0gW107CiAgICAgICAgY29uc3Qg
c2VlbiA9IG5ldyBTZXQoKTsKICAgICAgICBnZXRHcm91cElkcygpLmZvckVhY2goZ2lkID0+IHsK
ICAgICAgICAgIGNvbGxlY3RHcm91cERvbWFpbnMoZ2lkKS5mb3JFYWNoKGQgPT4gewogICAgICAg
ICAgICBpZiAoIXNlZW4uaGFzKGQpKSB7IHNlZW4uYWRkKGQpOyBhbGwucHVzaChkKTsgfQogICAg
ICAgICAgfSk7CiAgICAgICAgfSk7CiAgICAgICAgcmV0dXJuIGFsbDsKICAgICAgfQoKICAgICAg
ZnVuY3Rpb24gc3VtbWFyaXplQ2hlY2tzKGRvbWFpbnMpIHsKICAgICAgICBsZXQgY2hlY2tlZCA9
IDAsIG9rID0gMCwgZmFpbCA9IDA7CiAgICAgICAgY29uc3QgbGF0cyA9IFtdOwogICAgICAgIGRv
bWFpbnMuZm9yRWFjaChkID0+IHsKICAgICAgICAgIGNvbnN0IHIgPSBzdGF0ZS5kckNoZWNrc1tk
XTsKICAgICAgICAgIGlmICghcikgcmV0dXJuOwogICAgICAgICAgY2hlY2tlZCArPSAxOwogICAg
ICAgICAgaWYgKHIub2spIHsKICAgICAgICAgICAgb2sgKz0gMTsKICAgICAgICAgICAgaWYgKHR5
cGVvZiByLmxhdGVuY3lfbXMgPT09ICdudW1iZXInKSBsYXRzLnB1c2goci5sYXRlbmN5X21zKTsK
ICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGZhaWwgKz0gMTsKICAgICAgICAgIH0KICAg
ICAgICB9KTsKICAgICAgICBjb25zdCBhdmcgPSBsYXRzLmxlbmd0aCA/IE1hdGgucm91bmQobGF0
cy5yZWR1Y2UoKGEsIGIpID0+IGEgKyBiLCAwKSAvIGxhdHMubGVuZ3RoKSA6IG51bGw7CiAgICAg
ICAgcmV0dXJuIHsgdG90YWw6IGRvbWFpbnMubGVuZ3RoLCBjaGVja2VkLCBvaywgZmFpbCwgYXZn
IH07CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHJ1bkRpcmVjdERvbWFpbkNoZWNrKGRv
bWFpbnMsIGxhYmVsKSB7CiAgICAgICAgaWYgKHN0YXRlLmRyQ2hlY2tpbmcpIHJldHVybjsKICAg
ICAgICBpZiAoIWRvbWFpbnMubGVuZ3RoKSB7CiAgICAgICAgICB0b2FzdCgn5b2T5YmN5rKh5pyJ
5Y+v5qOA5rWL55qE572R56uZJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQog
ICAgICAgIHN0YXRlLmRyQ2hlY2tpbmcgPSB0cnVlOwogICAgICAgIHJlbmRlckRpcmVjdFJ1bGVz
KCk7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcv
ZGlyZWN0LXJ1bGVzL2NoZWNrJywgewogICAgICAgICAgICBtZXRob2Q6ICdQT1NUJywKICAgICAg
ICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoeyBkb21haW5zIH0pCiAgICAgICAgICB9KTsKICAg
ICAgICAgIChkYXRhLnJlc3VsdHMgfHwgW10pLmZvckVhY2goaXRlbSA9PiB7CiAgICAgICAgICAg
IGlmIChpdGVtICYmIGl0ZW0uZG9tYWluKSBzdGF0ZS5kckNoZWNrc1tpdGVtLmRvbWFpbl0gPSBp
dGVtOwogICAgICAgICAgfSk7CiAgICAgICAgICBjb25zdCBzID0gZGF0YS5zdW1tYXJ5IHx8IHsg
b2s6IDAsIGZhaWw6IDAgfTsKICAgICAgICAgIHRvYXN0KGAke2xhYmVsfeWujOaIkO+8mui/numA
miAke3Mub2t977yM5aSx6LSlICR7cy5mYWlsfWApOwogICAgICAgIH0gY2F0Y2ggKGVycikgewog
ICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgIH0gZmluYWxseSB7CiAg
ICAgICAgICBzdGF0ZS5kckNoZWNraW5nID0gZmFsc2U7CiAgICAgICAgICByZW5kZXJEaXJlY3RS
dWxlcygpOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyRGlyZWN0UnVs
ZXMoKSB7CiAgICAgICAgY29uc3QgZ3JvdXBJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgIGNv
bnN0IGVuYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8fCBb
XSk7CiAgICAgICAgY29uc3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNh
YmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICBjb25zdCBjdXN0b21FbnRyaWVzID0gc3RhdGUu
ZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGFjdGl2ZUNhdCA9IHN0
YXRlLmRyQWN0aXZlQ2F0OwoKICAgICAgICBjb25zdCBjb25maWd1cmVkVXNlcnMgPSBzdGF0ZS51
c2Vycy5maWx0ZXIodSA9PiBBcnJheS5pc0FycmF5KHUuZGlyZWN0X3J1bGVfZ3JvdXBzKSAmJiB1
LmRpcmVjdF9ydWxlX2dyb3Vwcy5sZW5ndGggPiAwKS5sZW5ndGg7CiAgICAgICAgY29uc3QgZ2xv
YmFsU3VtbWFyeSA9IHN1bW1hcml6ZUNoZWNrcyhjb2xsZWN0QWxsRGlyZWN0RG9tYWlucygpKTsK
ICAgICAgICBjb25zdCBnbG9iYWxBdmdIdG1sID0gZ2xvYmFsU3VtbWFyeS5hdmcgIT09IG51bGwK
ICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1sYXQgJHtsYXRlbmN5Q2xhc3MoZ2xvYmFsU3Vt
bWFyeS5hdmcpfSI+5Z2HICR7Z2xvYmFsU3VtbWFyeS5hdmd9bXM8L3NwYW4+YAogICAgICAgICAg
OiAnJzsKICAgICAgICBjb25zdCBnbG9iYWxTdGF0dXNIdG1sID0gc3RhdGUuZHJDaGVja2luZwog
ICAgICAgICAgPyAnPHNwYW4gY2xhc3M9ImRyLW1pbmktc3BpbiI+PC9zcGFuPjxzcGFuIGNsYXNz
PSJ2LXN1YiIgc3R5bGU9Im1hcmdpbjowIj7mo4DmtYvkuK3igKY8L3NwYW4+JwogICAgICAgICAg
OiAoZ2xvYmFsU3VtbWFyeS5jaGVja2VkCiAgICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1z
dGF0LW9rIj7inJMgJHtnbG9iYWxTdW1tYXJ5Lm9rfTwvc3Bhbj48c3BhbiBjbGFzcz0iZHItc3Rh
dC1mYWlsIj7inJUgJHtnbG9iYWxTdW1tYXJ5LmZhaWx9PC9zcGFuPiR7Z2xvYmFsQXZnSHRtbH1g
CiAgICAgICAgICAgIDogYDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbjowIj7lhbEg
JHtnbG9iYWxTdW1tYXJ5LnRvdGFsfSDnq5kgwrcg5pyq5qOA5rWLPC9zcGFuPmApOwoKICAgICAg
ICBydWxlc05hdi5pbm5lckhUTUwgPSBncm91cElkcy5tYXAoZ2lkID0+IHsKICAgICAgICAgIGNv
bnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBjb25zdCBpc0dyb3VwT24g
PSBlbmFibGVkU2V0LmhhcyhnaWQpOwogICAgICAgICAgY29uc3QgY3VzdG9tSW5Hcm91cCA9IGN1
c3RvbUVudHJpZXMuZmlsdGVyKGUgPT4gZS5ncm91cCA9PT0gZ2lkKTsKICAgICAgICAgIGNvbnN0
IHRvdGFsQ291bnQgPSBpbmZvLmRvbWFpbnMubGVuZ3RoICsgY3VzdG9tSW5Hcm91cC5sZW5ndGg7
CiAgICAgICAgICBjb25zdCBvbkNvdW50ID0gaW5mby5kb21haW5zLmZpbHRlcihkID0+ICFkaXNh
YmxlZFNldC5oYXMoZC5kb21haW4pKS5sZW5ndGgKICAgICAgICAgICAgKyBjdXN0b21Jbkdyb3Vw
LmZpbHRlcihlID0+IGUuZW5hYmxlZCAhPT0gZmFsc2UpLmxlbmd0aDsKICAgICAgICAgIHJldHVy
biBgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0gZ2lkID8gJyBhY3RpdmUnIDog
Jyd9IiBkYXRhLWRyLWNhdD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4KICAgICAgICAgICAgPGRpdiBz
dHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXRp
dGxlIj4ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0icnVsZS1jYXQtc3ViIj4ke2lzR3JvdXBPbiA/IGDlt7LlkK/nlKggJHtvbkNvdW50fS8k
e3RvdGFsQ291bnR9IOS4que9keermWAgOiAn5pW057uE5bey5YWz6ZetJ308L2Rpdj4KICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InN3aXRjaCR7aXNHcm91cE9u
ID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9
IiR7aXNHcm91cE9ufSIgZGF0YS1kci10b2dnbGUtZ3JvdXA9IiR7ZXNjYXBlSHRtbChnaWQpfSIg
YXJpYS1sYWJlbD0i5YiH5o2iICR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX0g5YWo5bGA5byA5YWz
Ij48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9pbignJykgKyBgCiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kaXZpZGVyIj48L2Rpdj4KICAgICAgICAgIDxkaXYg
Y2xhc3M9ImRyLWdsb2JhbC1jaGVjayI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRyLWdsb2Jh
bC1yb3ciPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXRpdGxlIj7lhajlsYDo
v57pgJrmgKc8L2Rpdj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9
ImJ1dHRvbiIgZGF0YS1kci1jaGVjay1hbGw9IjEiICR7c3RhdGUuZHJDaGVja2luZyA/ICdkaXNh
YmxlZCcgOiAnJ30+JHtzdGF0ZS5kckNoZWNraW5nID8gJ+ajgOa1i+S4reKApicgOiAn5YWo6YOo
5qOA5rWLJ308L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xh
c3M9ImRyLWdsb2JhbC1zdGF0cyI+JHtnbG9iYWxTdGF0dXNIdG1sfTwvZGl2PgogICAgICAgICAg
PC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdCR7YWN0aXZlQ2F0ID09PSAndXNl
cnMnID8gJyBhY3RpdmUnIDogJyd9IiBkYXRhLWRyLWNhdD0idXNlcnMiPgogICAgICAgICAgICA8
ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1j
YXQtdGl0bGUiPueUn+aViOeUqOaItzwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1
bGUtY2F0LXN1YiI+5bey6YWN572uICR7Y29uZmlndXJlZFVzZXJzfS8ke3N0YXRlLnVzZXJzLmxl
bmd0aH0g5Lq6PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFz
cz0iYmFkZ2Uke2NvbmZpZ3VyZWRVc2VycyA/ICcgZ29vZCcgOiAnJ30iPiR7Y29uZmlndXJlZFVz
ZXJzfeS6ujwvc3Bhbj4KICAgICAgICAgIDwvZGl2PmA7CgogICAgICAgIGlmIChhY3RpdmVDYXQg
PT09ICd1c2VycycpIHsKICAgICAgICAgIGNvbnN0IHVzZXJSb3dzID0gc3RhdGUudXNlcnMubWFw
KHUgPT4gewogICAgICAgICAgICBjb25zdCB1R3JvdXBzID0gQXJyYXkuaXNBcnJheSh1LmRpcmVj
dF9ydWxlX2dyb3VwcykgPyB1LmRpcmVjdF9ydWxlX2dyb3VwcyA6IFtdOwogICAgICAgICAgICBj
b25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51c2VybmFtZSk7CiAgICAgICAgICAgIGNvbnN0IGFs
bE9uID0gZ3JvdXBJZHMuZXZlcnkoZ2lkID0+IHVHcm91cHMuaW5jbHVkZXMoZ2lkKSk7CiAgICAg
ICAgICAgIGNvbnN0IHBpbGxzID0gZ3JvdXBJZHMubWFwKGdpZCA9PiB7CiAgICAgICAgICAgICAg
Y29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICAgICAgICBjb25zdCBjaGVj
a2VkID0gdUdyb3Vwcy5pbmNsdWRlcyhnaWQpOwogICAgICAgICAgICAgIGNvbnN0IGdPZmYgPSAh
ZW5hYmxlZFNldC5oYXMoZ2lkKTsKICAgICAgICAgICAgICByZXR1cm4gYDxidXR0b24gY2xhc3M9
ImdycC1waWxsJHtjaGVja2VkID8gJyBvbicgOiAnJ30ke2dPZmYgPyAnIGdsb2JhbC1vZmYnIDog
Jyd9IiB0eXBlPSJidXR0b24iCiAgICAgICAgICAgICAgICB0aXRsZT0iJHtnT2ZmID8gJ+ivpeWI
hue7hOWcqOW3puS+p+WFqOWxgOW3suWFs+mXre+8iOWPluS6pOmbhuaaguS4jeeUn+aViO+8iScg
OiAn54K55Ye75YiH5o2i6K+l55So5oi35piv5ZCm5ZCv55So5q2k5YiG57uEJ30iCiAgICAgICAg
ICAgICAgICBkYXRhLWRyLXVzZXItcGlsbD0iJHt1bmFtZX0iIGRhdGEtZHItZ2lkPSIke2VzY2Fw
ZUh0bWwoZ2lkKX0iPiR7Y2hlY2tlZCA/ICfinJMgJyA6ICcnfSR7ZXNjYXBlSHRtbChpbmZvLnRp
dGxlKX0ke2dPZmYgPyAn77yI5YWo5bGA5YWz77yJJyA6ICcnfTwvYnV0dG9uPmA7CiAgICAgICAg
ICAgIH0pLmpvaW4oJycpOwogICAgICAgICAgICByZXR1cm4gYDxkaXYgY2xhc3M9InNpdGUtaXRl
bSIgc3R5bGU9ImZsZXgtZGlyZWN0aW9uOmNvbHVtbjthbGlnbi1pdGVtczpzdHJldGNoO2dhcDo2
cHgiPgogICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpj
ZW50ZXI7anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47Z2FwOjEwcHgiPgogICAgICAgICAg
ICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6MTBw
eDttaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciR7dS5p
c19hZG1pbiA/ICcgYWRtJyA6ICcnfSIgc3R5bGU9IndpZHRoOjMwcHg7aGVpZ2h0OjMwcHg7Zm9u
dC1zaXplOjEycHg7Ym9yZGVyLXJhZGl1czo4cHgiPiR7ZXNjYXBlSHRtbCgodS51c2VybmFtZSB8
fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpfTwvZGl2PgogICAgICAgICAgICAgICAg
ICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgICAgICAgPGRpdiBjbGFz
cz0ic2l0ZS1uYW1lIj4ke3VuYW1lfSR7dS5ub3RlID8gYCA8c3BhbiBjbGFzcz0idi1zdWIiIHN0
eWxlPSJmb250LXdlaWdodDo0MDAiPsK3ICR7ZXNjYXBlSHRtbCh1Lm5vdGUpfTwvc3Bhbj5gIDog
Jyd9PC9kaXY+CiAgICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJm
b250LXNpemU6MTFweCI+JHt1LnN1Yl9tb2RlID09PSAnbm9ybWFsJyA/ICfluLjop4TliIbmtYEn
IDogJ+agoeWbreWFjea1gSd9IMK3IOW3sumAiSAke3VHcm91cHMubGVuZ3RofS8ke2dyb3VwSWRz
Lmxlbmd0aH0g57uEPC9kaXY+CiAgICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1
dHRvbiIgZGF0YS1kci11c2VyLWFsbD0iJHt1bmFtZX0iPiR7YWxsT24gPyAn5riF56m6JyA6ICfl
hajpgIknfTwvYnV0dG9uPgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9ImdycC1waWxscyI+JHtwaWxsc308L2Rpdj4KICAgICAgICAgICAgPC9kaXY+YDsKICAg
ICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICAgIHJ1bGVzRGV0YWlsLmlubmVySFRNTCA9IGAK
ICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsLWhlYWQiPgogICAgICAgICAgICAg
IDxkaXY+CiAgICAgICAgICAgICAgICA8c3Ryb25nIHN0eWxlPSJmb250LXNpemU6MTZweCI+55Sf
5pWI55So5oi35LiO5YiG57uE6YWN572uPC9zdHJvbmc+CiAgICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LXN1YiI+5oyJ55So5oi35Yu+6YCJ6KaB5ZCv55So55qE55u06L+e5YiG57uE77yb5LiO
5bem5L6n5YiG57uE55qE5YWo5bGA5byA5YWz5Y+W5Lqk6ZuG55Sf5pWIPC9kaXY+CiAgICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2dhcDo4
cHgiPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24i
IGRhdGEtZHItYnVsay11c2Vycz0iYWxsIj7lhajlkZjlhajpgIk8L2J1dHRvbj4KICAgICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLWJ1bGst
dXNlcnM9Im5vbmUiPuWFqOWRmOa4heepujwvYnV0dG9uPgogICAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpncmlkO2dh
cDoxMHB4Ij4ke3VzZXJSb3dzIHx8ICc8ZGl2IGNsYXNzPSJ2LXN1YiI+5pqC5peg55So5oi3PC9k
aXY+J308L2Rpdj5gOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY29uc3Qg
aW5mbyA9IGdldFByZXNldEluZm8oYWN0aXZlQ2F0KTsKICAgICAgICBjb25zdCBpc0dyb3VwT24g
PSBlbmFibGVkU2V0LmhhcyhhY3RpdmVDYXQpOwogICAgICAgIGNvbnN0IGN1c3RvbUluR3JvdXAg
PSBjdXN0b21FbnRyaWVzCiAgICAgICAgICAubWFwKChlbnRyeSwgaWR4KSA9PiAoeyBlbnRyeSwg
aWR4IH0pKQogICAgICAgICAgLmZpbHRlcihpdGVtID0+IGl0ZW0uZW50cnkuZ3JvdXAgPT09IGFj
dGl2ZUNhdCk7CgogICAgICAgIGNvbnN0IGN1c3RvbUNhcmRzID0gY3VzdG9tSW5Hcm91cC5tYXAo
KHsgZW50cnksIGlkeCB9KSA9PiB7CiAgICAgICAgICBjb25zdCBpc09uID0gZW50cnkuZW5hYmxl
ZCAhPT0gZmFsc2U7CiAgICAgICAgICByZXR1cm4gYDxkaXYgY2xhc3M9InNpdGUtaXRlbSR7IWlz
R3JvdXBPbiB8fCAhaXNPbiA/ICcgb2ZmJyA6ICcnfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9
Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLW5hbWUiPiR7ZXNj
YXBlSHRtbChlbnRyeS5sYWJlbCB8fCBlbnRyeS5kb21haW4pfSA8c3BhbiBjbGFzcz0iYmFkZ2Ug
YWNjZW50IiBzdHlsZT0iZm9udC1zaXplOjEwcHg7cGFkZGluZzoxcHggNnB4O21hcmdpbi1sZWZ0
OjRweCI+5paw5aKePC9zcGFuPjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUt
ZG9tYWluIj5ET01BSU4tU1VGRklYLCR7ZXNjYXBlSHRtbChlbnRyeS5kb21haW4pfTwvZGl2Pgog
ICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2Fs
aWduLWl0ZW1zOmNlbnRlcjtnYXA6NnB4O2ZsZXg6MCAwIGF1dG8iPgogICAgICAgICAgICAgICR7
cmVuZGVyRG9tYWluQ2hlY2tCYWRnZShlbnRyeS5kb21haW4pfQogICAgICAgICAgICAgIDxidXR0
b24gY2xhc3M9InN3aXRjaCR7aXNPbiA/ICcgb24nIDogJyd9IiB0eXBlPSJidXR0b24iIHJvbGU9
InN3aXRjaCIgYXJpYS1jaGVja2VkPSIke2lzT259IiBkYXRhLWRyLXRvZ2dsZS1jdXN0b209IiR7
aWR4fSIgYXJpYS1sYWJlbD0i5byA5YWzICR7ZXNjYXBlSHRtbChlbnRyeS5kb21haW4pfSI+PC9i
dXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIGRhbmdlciIgdHlwZT0i
YnV0dG9uIiBkYXRhLWRyLWRlbC1jdXN0b209IiR7aWR4fSI+5YigPC9idXR0b24+CiAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAg
ICAgY29uc3QgcHJlc2V0Q2FyZHMgPSBpbmZvLmRvbWFpbnMubWFwKGl0ZW0gPT4gewogICAgICAg
ICAgY29uc3QgaXNPbiA9ICFkaXNhYmxlZFNldC5oYXMoaXRlbS5kb21haW4pOwogICAgICAgICAg
cmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0keyFpc0dyb3VwT24gfHwgIWlzT24gPyAnIG9m
ZicgOiAnJ30iPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAg
ICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1uYW1lIj4ke2VzY2FwZUh0bWwoaXRlbS5sYWJlbCB8fCBp
dGVtLmRvbWFpbil9PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4i
PkRPTUFJTi1TVUZGSVgsJHtlc2NhcGVIdG1sKGl0ZW0uZG9tYWluKX08L2Rpdj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVt
czpjZW50ZXI7Z2FwOjZweDtmbGV4OjAgMCBhdXRvIj4KICAgICAgICAgICAgICAke3JlbmRlckRv
bWFpbkNoZWNrQmFkZ2UoaXRlbS5kb21haW4pfQogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
InN3aXRjaCR7aXNPbiA/ICcgb24nIDogJyd9IiB0eXBlPSJidXR0b24iIHJvbGU9InN3aXRjaCIg
YXJpYS1jaGVja2VkPSIke2lzT259IiBkYXRhLWRyLXRvZ2dsZS1wcmVzZXQ9IiR7ZXNjYXBlSHRt
bChpdGVtLmRvbWFpbil9IiBhcmlhLWxhYmVsPSLlvIDlhbMgJHtlc2NhcGVIdG1sKGl0ZW0uZG9t
YWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PmA7CiAg
ICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IGdyb3VwRG9tYWlucyA9IGNvbGxlY3RH
cm91cERvbWFpbnMoYWN0aXZlQ2F0KTsKICAgICAgICBjb25zdCBncm91cFN1bW1hcnkgPSBzdW1t
YXJpemVDaGVja3MoZ3JvdXBEb21haW5zKTsKICAgICAgICBjb25zdCBncm91cEF2Z0h0bWwgPSBn
cm91cFN1bW1hcnkuYXZnICE9PSBudWxsCiAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItbGF0
ICR7bGF0ZW5jeUNsYXNzKGdyb3VwU3VtbWFyeS5hdmcpfSI+5bmz5Z2HICR7Z3JvdXBTdW1tYXJ5
LmF2Z31tczwvc3Bhbj5gCiAgICAgICAgICA6ICcnOwogICAgICAgIGNvbnN0IGJhdGNoU3VtbWFy
eUh0bWwgPSBzdGF0ZS5kckNoZWNraW5nCiAgICAgICAgICA/ICc8c3BhbiBjbGFzcz0iZHItbWlu
aS1zcGluIj48L3NwYW4+PHNwYW4+5q2j5Zyo5qOA5rWL572R56uZ6L+e6YCa5oCn5LiO5bu26L+f
4oCmPC9zcGFuPicKICAgICAgICAgIDogKGdyb3VwU3VtbWFyeS5jaGVja2VkCiAgICAgICAgICAg
ID8gYDxzcGFuIGNsYXNzPSJkci1zdGF0LW9rIj7inJMg6L+e6YCaICR7Z3JvdXBTdW1tYXJ5Lm9r
fTwvc3Bhbj48c3BhbiBjbGFzcz0iZHItc3RhdC1mYWlsIj7inJUg5aSx6LSlICR7Z3JvdXBTdW1t
YXJ5LmZhaWx9PC9zcGFuPiR7Z3JvdXBBdmdIdG1sfWAKICAgICAgICAgICAgOiBgPHNwYW4gY2xh
c3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luOjAiPuacrOe7hOWFsSAke2dyb3VwU3VtbWFyeS50b3Rh
bH0g5Liq572R56uZIMK3IOeCueWHu+WPs+S+p+aMiemSruaJuemHj+ajgOa1i+i/numAmuaAp+S4
juW7tui/nzwvc3Bhbj5gKTsKCiAgICAgICAgcnVsZXNEZXRhaWwuaW5uZXJIVE1MID0gYAogICAg
ICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsLWhlYWQiPgogICAgICAgICAgICA8ZGl2Pgog
ICAgICAgICAgICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxNnB4Ij4ke2VzY2FwZUh0bWwo
aW5mby50aXRsZSl9PC9zdHJvbmc+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPiR7
ZXNjYXBlSHRtbChpbmZvLmRlc2MpfSDCtyDlj6/ljZXni6zlvIDlhbPku7vmhI/nvZHnq5nvvIzm
iJbnm7TmjqXlkJHmnKznu4TmlrDlop7nvZHnq5k8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSR7aXNHcm91cE9uID8gJyBnb29kJyA6ICcnfSI+
JHtpc0dyb3VwT24gPyAn5pys57uE55Sf5pWI5LitJyA6ICfmnKznu4Tlt7LlhbPpl60nfTwvc3Bh
bj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iYWRkLWJhciI+CiAgICAg
ICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkci1uZXctZG9tYWluIiBwbGFjZWhvbGRl
cj0i57KY6LS0572R5Z2A5oiW5Z+f5ZCN5re75Yqg5Yiw44CMJHtlc2NhcGVIdG1sKGluZm8udGl0
bGUpfeOAje+8jOWmgiBodHRwczovL2xpYi5uZXUuZWR1LmNuL3BhdGgiIGF1dG9jb21wbGV0ZT0i
b2ZmIj4KICAgICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImRyLW5ldy1sYWJlbCIg
bWF4bGVuZ3RoPSI2NCIgcGxhY2Vob2xkZXI9IuWkh+azqOWQje+8iOWPr+mAie+8iSIgYXV0b2Nv
bXBsZXRlPSJvZmYiPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIgdHlw
ZT0iYnV0dG9uIiBpZD0iZHItYWRkLWJ0biI+77yLIOa3u+WKoOWIsOatpOWIhue7hDwvYnV0dG9u
PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJhZGQtcHJldmlldyIgaWQ9
ImRyLWFkZC1wcmV2aWV3Ij7oh6rliqjmj5Dlj5bmoLnln5/lkI3vvIjlpoIgbGliLm5ldS5lZHUu
Y24g4oaSIG5ldS5lZHUuY27vvIxlZHUuY24g5L+d5oyB5LiN5Y+Y77yJPC9kaXY+CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJkci1iYXRjaC1iYXIiPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1i
YXRjaC1zdGF0cyI+JHtiYXRjaFN1bW1hcnlIdG1sfTwvZGl2PgogICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWNoZWNrLWdyb3VwLWJ0biIgJHtz
dGF0ZS5kckNoZWNraW5nIHx8ICFncm91cERvbWFpbnMubGVuZ3RoID8gJ2Rpc2FibGVkJyA6ICcn
fT4ke3N0YXRlLmRyQ2hlY2tpbmcgPyAn5qOA5rWL5Lit4oCmJyA6ICfmibnph4/mo4DmtYvmnKzn
u4QnfTwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRl
LWxpc3QiPiR7Y3VzdG9tQ2FyZHN9JHtwcmVzZXRDYXJkcyB8fCAoIWN1c3RvbUNhcmRzID8gJzxk
aXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZ3JpZC1jb2x1bW46MSAvIC0xIj7mmoLml6DnvZHnq5nv
vIzlnKjkuIrmlrnovpPlhaXnvZHlnYDmiJbln5/lkI3ljbPlj6/mt7vliqA8L2Rpdj4nIDogJycp
fTwvZGl2PmA7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGFkZERpcmVjdFJ1bGVGcm9t
QmFyKCkgewogICAgICAgIGNvbnN0IGRvbWFpbklucHV0ID0gJCgnI2RyLW5ldy1kb21haW4nKTsK
ICAgICAgICBjb25zdCBsYWJlbElucHV0ID0gJCgnI2RyLW5ldy1sYWJlbCcpOwogICAgICAgIGlm
ICghZG9tYWluSW5wdXQpIHJldHVybjsKICAgICAgICBjb25zdCBkb21haW4gPSBub3JtYWxpemVS
b290RG9tYWluKGRvbWFpbklucHV0LnZhbHVlKTsKICAgICAgICBpZiAoIWRvbWFpbikgewogICAg
ICAgICAgdG9hc3QoJ+ivt+i+k+WFpeacieaViOeahOWfn+WQjeaIlue9keWdgCcsIHRydWUpOwog
ICAgICAgICAgZG9tYWluSW5wdXQuZm9jdXMoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9
CiAgICAgICAgY29uc3QgZ2lkID0gc3RhdGUuZHJBY3RpdmVDYXQ7CiAgICAgICAgY29uc3QgaW5m
byA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICBpZiAoaW5mby5kb21haW5zLnNvbWUoZCA9
PiBkLmRvbWFpbiA9PT0gZG9tYWluKSkgewogICAgICAgICAgdG9hc3QoYCR7ZG9tYWlufSDlt7Ll
nKjmnKznu4TlhoXnva7lkI3ljZXkuK1gLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CiAgICAgICAgaWYgKChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLnNvbWUo
ZSA9PiBlLmdyb3VwID09PSBnaWQgJiYgZS5kb21haW4gPT09IGRvbWFpbikpIHsKICAgICAgICAg
IHRvYXN0KGAke2RvbWFpbn0g5bey5a2Y5Zyo5LqO5pys57uEYCwgdHJ1ZSk7CiAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGxhYmVsID0gKGxhYmVsSW5wdXQgPyBsYWJl
bElucHV0LnZhbHVlLnRyaW0oKSA6ICcnKSB8fCBkb21haW47CiAgICAgICAgY29uc3QgbmV4dEVu
dHJpZXMgPSBbeyBncm91cDogZ2lkLCBkb21haW4sIGxhYmVsLCBlbmFibGVkOiB0cnVlIH0sIC4u
LihzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pXTsKICAgICAgICBjb25zdCBvayA9
IGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICBlbmFibGVkX2dyb3Vwczogc3RhdGUu
ZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUu
ZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dEVu
dHJpZXMKICAgICAgICB9LCBg5bey5re75YqgIERPTUFJTi1TVUZGSVgsJHtkb21haW59YCk7CiAg
ICAgICAgaWYgKG9rICYmICQoJyNkci1uZXctZG9tYWluJykpIHsKICAgICAgICAgICQoJyNkci1u
ZXctZG9tYWluJykudmFsdWUgPSAnJzsKICAgICAgICAgIGlmICgkKCcjZHItbmV3LWxhYmVsJykp
ICQoJyNkci1uZXctbGFiZWwnKS52YWx1ZSA9ICcnOwogICAgICAgIH0KICAgICAgfQoKICAgICAg
YXN5bmMgZnVuY3Rpb24gcGF0Y2hVc2VyRGlyZWN0R3JvdXBzKHVzZXJuYW1lLCBncm91cHMsIG1z
ZykgewogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMv
JHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfS9kaXJlY3QtcnVsZXNgLAogICAgICAgICAg
J1BBVENIJywKICAgICAgICAgIHsgZ3JvdXBzIH0sCiAgICAgICAgICBtc2cKICAgICAgICApOwog
ICAgICAgIGlmIChyZXMpIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgIH0KCiAgICAgIHJ1bGVz
TmF2LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgZSA9PiB7CiAgICAgICAgY29uc3Qg
Y2hlY2tBbGxCdG4gPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci1jaGVjay1hbGxdJyk7CiAg
ICAgICAgaWYgKGNoZWNrQWxsQnRuKSB7CiAgICAgICAgICBlLnN0b3BQcm9wYWdhdGlvbigpOwog
ICAgICAgICAgYXdhaXQgcnVuRGlyZWN0RG9tYWluQ2hlY2soY29sbGVjdEFsbERpcmVjdERvbWFp
bnMoKSwgJ+WFqOmDqOe9keermeajgOa1iycpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
ICAgICAgICBjb25zdCBzdyA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLXRvZ2dsZS1ncm91
cF0nKTsKICAgICAgICBpZiAoc3cpIHsKICAgICAgICAgIGUuc3RvcFByb3BhZ2F0aW9uKCk7CiAg
ICAgICAgICBjb25zdCBnaWQgPSBzdy5kYXRhc2V0LmRyVG9nZ2xlR3JvdXA7CiAgICAgICAgICBj
b25zdCBzZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8fCBbXSk7CiAg
ICAgICAgICBjb25zdCB0dXJuaW5nT24gPSAhc2V0LmhhcyhnaWQpOwogICAgICAgICAgaWYgKHR1
cm5pbmdPbikgc2V0LmFkZChnaWQpOyBlbHNlIHNldC5kZWxldGUoZ2lkKTsKICAgICAgICAgIGNv
bnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBhd2FpdCBzYXZlRGlyZWN0
UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuZnJvbShzZXQpLAogICAg
ICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywK
ICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcwog
ICAgICAgICAgfSwgYOW3siR7dHVybmluZ09uID8gJ+W8gOWQrycgOiAn5YWz6ZetJ33jgIwke2lu
Zm8udGl0bGV944CNYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0
IGNhdCA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLWNhdF0nKTsKICAgICAgICBpZiAoY2F0
KSB7CiAgICAgICAgICBzdGF0ZS5kckFjdGl2ZUNhdCA9IGNhdC5kYXRhc2V0LmRyQ2F0OwogICAg
ICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgcnVs
ZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCBlID0+IHsKICAgICAgICBpZiAoZS50
YXJnZXQuaWQgIT09ICdkci1uZXctZG9tYWluJykgcmV0dXJuOwogICAgICAgIGNvbnN0IHByZXZp
ZXcgPSAkKCcjZHItYWRkLXByZXZpZXcnKTsKICAgICAgICBpZiAoIXByZXZpZXcpIHJldHVybjsK
ICAgICAgICBjb25zdCByYXcgPSBlLnRhcmdldC52YWx1ZS50cmltKCk7CiAgICAgICAgaWYgKCFy
YXcpIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3JzsKICAgICAg
ICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSAn6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN77yI5aaCIGxp
Yi5uZXUuZWR1LmNuIOKGkiBuZXUuZWR1LmNu77yMZWR1LmNuIOS/neaMgeS4jeWPmO+8iSc7CiAg
ICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRvbSA9IG5vcm1hbGl6ZVJv
b3REb21haW4ocmF3KTsKICAgICAgICBpZiAoZG9tKSB7CiAgICAgICAgICBwcmV2aWV3LmNsYXNz
TmFtZSA9ICdhZGQtcHJldmlldyBvayc7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250ZW50ID0g
YOWwhua3u+WKoO+8mkRPTUFJTi1TVUZGSVgsJHtkb219YDsKICAgICAgICB9IGVsc2UgewogICAg
ICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcgZXJyJzsKICAgICAgICAgIHBy
ZXZpZXcudGV4dENvbnRlbnQgPSAn6K+36L6T5YWl5pyJ5pWI5Z+f5ZCN5oiW572R5Z2A77yI5LiN
5pSv5oyB57qvIElQIOaIlumdnuazleWtl+espu+8iSc7CiAgICAgICAgfQogICAgICB9KTsKCiAg
ICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAg
ICBpZiAoZS5rZXkgPT09ICdFbnRlcicgJiYgKGUudGFyZ2V0LmlkID09PSAnZHItbmV3LWRvbWFp
bicgfHwgZS50YXJnZXQuaWQgPT09ICdkci1uZXctbGFiZWwnKSkgewogICAgICAgICAgZS5wcmV2
ZW50RGVmYXVsdCgpOwogICAgICAgICAgYWRkRGlyZWN0UnVsZUZyb21CYXIoKTsKICAgICAgICB9
CiAgICAgIH0pOwoKICAgICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBh
c3luYyBlID0+IHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b24n
KTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGlmIChidG4uaWQgPT09ICdkci1h
ZGQtYnRuJykgewogICAgICAgICAgYXdhaXQgYWRkRGlyZWN0UnVsZUZyb21CYXIoKTsKICAgICAg
ICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5pZCA9PT0gJ2RyLWNoZWNrLWdy
b3VwLWJ0bicpIHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKHN0YXRlLmRy
QWN0aXZlQ2F0KTsKICAgICAgICAgIGF3YWl0IHJ1bkRpcmVjdERvbWFpbkNoZWNrKGNvbGxlY3RH
cm91cERvbWFpbnMoc3RhdGUuZHJBY3RpdmVDYXQpLCBg44CMJHtpbmZvLnRpdGxlfeOAjeajgOa1
i2ApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQu
ZHJUb2dnbGVQcmVzZXQpIHsKICAgICAgICAgIGNvbnN0IGRvbSA9IGJ0bi5kYXRhc2V0LmRyVG9n
Z2xlUHJlc2V0OwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZGlz
YWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgICBjb25zdCB0dXJuaW5nT24gPSBzZXQuaGFz
KGRvbSk7CiAgICAgICAgICBpZiAodHVybmluZ09uKSBzZXQuZGVsZXRlKGRvbSk7IGVsc2Ugc2V0
LmFkZChkb20pOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAg
ZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAg
ZGlzYWJsZWRfZG9tYWluczogQXJyYXkuZnJvbShzZXQpLAogICAgICAgICAgICBjdXN0b21fZW50
cmllczogc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzCiAgICAgICAgICB9LCBgJHtkb219IOW3
siR7dHVybmluZ09uID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gKTsKICAgICAgICAgIHJldHVybjsK
ICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyVG9nZ2xlQ3VzdG9tICE9PSB1bmRl
ZmluZWQpIHsKICAgICAgICAgIGNvbnN0IGlkeCA9IE51bWJlcihidG4uZGF0YXNldC5kclRvZ2ds
ZUN1c3RvbSk7CiAgICAgICAgICBjb25zdCBuZXh0ID0gKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50
cmllcyB8fCBbXSkubWFwKChpdGVtLCBpKSA9PiAoCiAgICAgICAgICAgIGkgPT09IGlkeCA/IHsg
Li4uaXRlbSwgZW5hYmxlZDogaXRlbS5lbmFibGVkID09PSBmYWxzZSB9IDogaXRlbQogICAgICAg
ICAgKSk7CiAgICAgICAgICBjb25zdCB0YXJnZXQgPSBuZXh0W2lkeF07CiAgICAgICAgICBhd2Fp
dCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3Vwczogc3RhdGUuZHJE
YXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5k
ckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHQK
ICAgICAgICAgIH0sIHRhcmdldCA/IGAke3RhcmdldC5kb21haW59IOW3siR7dGFyZ2V0LmVuYWJs
ZWQgPyAn5ZCv55SoJyA6ICflgZznlKgnfWAgOiAn5bey5pu05pawJyk7CiAgICAgICAgICByZXR1
cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kckRlbEN1c3RvbSAhPT0gdW5k
ZWZpbmVkKSB7CiAgICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJEZWxD
dXN0b20pOwogICAgICAgICAgY29uc3QgcmVtb3ZlZCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2Vu
dHJpZXMgfHwgW10pW2lkeF07CiAgICAgICAgICBjb25zdCBuZXh0ID0gKHN0YXRlLmRyRGF0YS5j
dXN0b21fZW50cmllcyB8fCBbXSkuZmlsdGVyKChfLCBpKSA9PiBpICE9PSBpZHgpOwogICAgICAg
ICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0
YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczog
c3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVz
OiBuZXh0CiAgICAgICAgICB9LCByZW1vdmVkID8gYOW3suWIoOmZpCAke3JlbW92ZWQuZG9tYWlu
fWAgOiAn5bey5Yig6ZmkJyk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlm
IChidG4uZGF0YXNldC5kclVzZXJQaWxsKSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0bi5k
YXRhc2V0LmRyVXNlclBpbGw7CiAgICAgICAgICBjb25zdCBnaWQgPSBidG4uZGF0YXNldC5kckdp
ZDsKICAgICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFt
ZSA9PT0gdW5hbWUpOwogICAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgICBjb25z
dCBzZXQgPSBuZXcgU2V0KEFycmF5LmlzQXJyYXkodXNlci5kaXJlY3RfcnVsZV9ncm91cHMpID8g
dXNlci5kaXJlY3RfcnVsZV9ncm91cHMgOiBbXSk7CiAgICAgICAgICBpZiAoc2V0LmhhcyhnaWQp
KSBzZXQuZGVsZXRlKGdpZCk7IGVsc2Ugc2V0LmFkZChnaWQpOwogICAgICAgICAgYXdhaXQgcGF0
Y2hVc2VyRGlyZWN0R3JvdXBzKHVuYW1lLCBBcnJheS5mcm9tKHNldCksIGDlt7Lmm7TmlrAgJHt1
bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAg
ICAgIGlmIChidG4uZGF0YXNldC5kclVzZXJBbGwpIHsKICAgICAgICAgIGNvbnN0IHVuYW1lID0g
YnRuLmRhdGFzZXQuZHJVc2VyQWxsOwogICAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJz
LmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSB1bmFtZSk7CiAgICAgICAgICBpZiAoIXVzZXIpIHJl
dHVybjsKICAgICAgICAgIGNvbnN0IGFsbElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgICBj
b25zdCBjdXIgPSBBcnJheS5pc0FycmF5KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVzZXIu
ZGlyZWN0X3J1bGVfZ3JvdXBzIDogW107CiAgICAgICAgICBjb25zdCBuZXh0ID0gYWxsSWRzLmV2
ZXJ5KGlkID0+IGN1ci5pbmNsdWRlcyhpZCkpID8gW10gOiBbLi4uYWxsSWRzXTsKICAgICAgICAg
IGF3YWl0IHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1bmFtZSwgbmV4dCwgYOW3siR7bmV4dC5sZW5n
dGggPyAn5YWo6YCJJyA6ICfmuIXnqbonfSAke3VuYW1lfSDnmoTnm7Tov57liIbnu4RgKTsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyQnVsa1Vz
ZXJzKSB7CiAgICAgICAgICBjb25zdCBzZWxlY3RBbGwgPSBidG4uZGF0YXNldC5kckJ1bGtVc2Vy
cyA9PT0gJ2FsbCc7CiAgICAgICAgICBjb25zdCB0YXJnZXRHcm91cHMgPSBzZWxlY3RBbGwgPyBb
Li4uZ2V0R3JvdXBJZHMoKV0gOiBbXTsKICAgICAgICAgIGlmIChzdGF0ZS5idXN5KSByZXR1cm47
CiAgICAgICAgICBzdGF0ZS5idXN5ID0gdHJ1ZTsKICAgICAgICAgIHRyeSB7CiAgICAgICAgICAg
IGZvciAoY29uc3QgdSBvZiBzdGF0ZS51c2VycykgewogICAgICAgICAgICAgIGF3YWl0IHJlcXVl
c3QoYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1LnVzZXJuYW1lKX0vZGlyZWN0LXJ1bGVz
YCwgewogICAgICAgICAgICAgICAgbWV0aG9kOiAnUEFUQ0gnLAogICAgICAgICAgICAgICAgYm9k
eTogSlNPTi5zdHJpbmdpZnkoeyBncm91cHM6IHRhcmdldEdyb3VwcyB9KQogICAgICAgICAgICAg
IH0pOwogICAgICAgICAgICB9CiAgICAgICAgICAgIHRvYXN0KHNlbGVjdEFsbCA/ICflt7LkuLrl
hajpg6jnlKjmiLflhajpgInnm7Tov57liIbnu4QnIDogJ+W3suS4uuWFqOmDqOeUqOaIt+a4heep
uuebtOi/nuWIhue7hCcpOwogICAgICAgICAgICBhd2FpdCBsb2FkKHRydWUpOwogICAgICAgICAg
ICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAg
ICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIH0gZmluYWxseSB7CiAgICAg
ICAgICAgIHN0YXRlLmJ1c3kgPSBmYWxzZTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0p
OwoKICAgICAgLyogRGlyZWN0IFJ1bGVzIFVuaWZpZWQgQ3Jvc3MtR3JvdXAgSW1wb3J0IC8gRXhw
b3J0ICovCiAgICAgIGNvbnN0IEdST1VQX0FMSUFTX01BUCA9IHsKICAgICAgICBjbl9wYXBlcnM6
ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paH5bqTJzogJ2NuX3BhcGVycycsICfkuK3mloforrrm
locnOiAnY25fcGFwZXJzJywKICAgICAgICBlbl9wYXBlcnM6ICdlbl9wYXBlcnMnLCAn6Iux5paH
6K665paH5bqTJzogJ2VuX3BhcGVycycsICfoi7HmloforrrmlocnOiAnZW5fcGFwZXJzJywKICAg
ICAgICBjYW1wdXNfY29tbW9uOiAnY2FtcHVzX2NvbW1vbicsICfmlZnogrLnvZEgZWR1LmNuJzog
J2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RZWR1LmNuJzogJ2NhbXB1c19jb21tb24nLCAn5pWZ
6IKy572RJzogJ2NhbXB1c19jb21tb24nLCAn5qCh5Zut572RJzogJ2NhbXB1c19jb21tb24nLAog
ICAgICAgIGN1c3RvbTogJ2N1c3RvbScsICfoh6rlrprkuYnnm7Tov57nvZHnq5knOiAnY3VzdG9t
JywgJ+iHquWumuS5ieebtOi/nic6ICdjdXN0b20nLCAn6Ieq5a6a5LmJJzogJ2N1c3RvbScKICAg
ICAgfTsKCiAgICAgIGZ1bmN0aW9uIHJlc29sdmVHcm91cElkKHJhdykgewogICAgICAgIGNvbnN0
IGtleSA9IFN0cmluZyhyYXcgfHwgJycpLnRyaW0oKS50b0xvd2VyQ2FzZSgpOwogICAgICAgIHJl
dHVybiBHUk9VUF9BTElBU19NQVBba2V5XSB8fCAnJzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
cGFyc2VFbmFibGVkRmxhZyh2YWwsIGZhbGxiYWNrID0gdHJ1ZSkgewogICAgICAgIGlmICh2YWwg
PT09IHVuZGVmaW5lZCB8fCB2YWwgPT09IG51bGwgfHwgdmFsID09PSAnJykgcmV0dXJuIGZhbGxi
YWNrOwogICAgICAgIGlmICh0eXBlb2YgdmFsID09PSAnYm9vbGVhbicpIHJldHVybiB2YWw7CiAg
ICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwpLnRyaW0oKS50b0xvd2VyQ2FzZSgpOwogICAgICAg
IGlmIChbJzAnLCAnZmFsc2UnLCAnbm8nLCAnb2ZmJywgJ24nLCAn5YGc55SoJywgJ+WFs+mXrScs
ICflhbMnXS5pbmNsdWRlcyhzKSkgcmV0dXJuIGZhbHNlOwogICAgICAgIGlmIChbJzEnLCAndHJ1
ZScsICd5ZXMnLCAnb24nLCAneScsICflkK/nlKgnLCAn5byA5ZCvJywgJ+W8gCddLmluY2x1ZGVz
KHMpKSByZXR1cm4gdHJ1ZTsKICAgICAgICByZXR1cm4gZmFsbGJhY2s7CiAgICAgIH0KCiAgICAg
IGZ1bmN0aW9uIGNzdkVzY2FwZSh2YWwpIHsKICAgICAgICBjb25zdCBzID0gU3RyaW5nKHZhbCA/
PyAnJyk7CiAgICAgICAgcmV0dXJuIC9bIixcclxuXS8udGVzdChzKSA/IGAiJHtzLnJlcGxhY2Uo
LyIvZywgJyIiJyl9ImAgOiBzOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwYXJzZUNzdkxpbmUo
bGluZSkgewogICAgICAgIGNvbnN0IG91dCA9IFtdOwogICAgICAgIGxldCBjdXIgPSAnJzsKICAg
ICAgICBsZXQgaW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICBmb3IgKGxldCBpID0gMDsgaSA8IGxp
bmUubGVuZ3RoOyBpKyspIHsKICAgICAgICAgIGNvbnN0IGNoID0gbGluZVtpXTsKICAgICAgICAg
IGlmIChpblF1b3RlcykgewogICAgICAgICAgICBpZiAoY2ggPT09ICciJyAmJiBsaW5lW2kgKyAx
XSA9PT0gJyInKSB7IGN1ciArPSAnIic7IGkrKzsgfQogICAgICAgICAgICBlbHNlIGlmIChjaCA9
PT0gJyInKSBpblF1b3RlcyA9IGZhbHNlOwogICAgICAgICAgICBlbHNlIGN1ciArPSBjaDsKICAg
ICAgICAgIH0gZWxzZSBpZiAoY2ggPT09ICciJykgewogICAgICAgICAgICBpblF1b3RlcyA9IHRy
dWU7CiAgICAgICAgICB9IGVsc2UgaWYgKGNoID09PSAnLCcpIHsKICAgICAgICAgICAgb3V0LnB1
c2goY3VyLnRyaW0oKSk7CiAgICAgICAgICAgIGN1ciA9ICcnOwogICAgICAgICAgfSBlbHNlIHsK
ICAgICAgICAgICAgY3VyICs9IGNoOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBvdXQu
cHVzaChjdXIudHJpbSgpKTsKICAgICAgICByZXR1cm4gb3V0OwogICAgICB9CgogICAgICBmdW5j
dGlvbiBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1zKCkgewogICAgICAgIGNvbnN0IGdyb3VwSWRz
ID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICBjb25zdCBkaXNhYmxlZFNldCA9IG5ldyBTZXQoc3Rh
dGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pOwogICAgICAgIGNvbnN0IGN1c3RvbUVu
dHJpZXMgPSBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW107CiAgICAgICAgY29uc3Qg
aXRlbXMgPSBbXTsKICAgICAgICBmb3IgKGNvbnN0IGdpZCBvZiBncm91cElkcykgewogICAgICAg
ICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICAgIGZvciAoY29uc3Qg
ZCBvZiBpbmZvLmRvbWFpbnMpIHsKICAgICAgICAgICAgaXRlbXMucHVzaCh7CiAgICAgICAgICAg
ICAgZ3JvdXA6IGdpZCwKICAgICAgICAgICAgICBncm91cFRpdGxlOiBpbmZvLnRpdGxlLAogICAg
ICAgICAgICAgIGRvbWFpbjogZC5kb21haW4sCiAgICAgICAgICAgICAgbGFiZWw6IGQubGFiZWwg
fHwgZC5kb21haW4sCiAgICAgICAgICAgICAgZW5hYmxlZDogIWRpc2FibGVkU2V0LmhhcyhkLmRv
bWFpbikKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CiAgICAgICAgICBmb3IgKGNvbnN0IGMg
b2YgY3VzdG9tRW50cmllcykgewogICAgICAgICAgICBpZiAoYy5ncm91cCAhPT0gZ2lkKSBjb250
aW51ZTsKICAgICAgICAgICAgaXRlbXMucHVzaCh7CiAgICAgICAgICAgICAgZ3JvdXA6IGdpZCwK
ICAgICAgICAgICAgICBncm91cFRpdGxlOiBpbmZvLnRpdGxlLAogICAgICAgICAgICAgIGRvbWFp
bjogYy5kb21haW4sCiAgICAgICAgICAgICAgbGFiZWw6IGMubGFiZWwgfHwgYy5kb21haW4sCiAg
ICAgICAgICAgICAgZW5hYmxlZDogYy5lbmFibGVkICE9PSBmYWxzZQogICAgICAgICAgICB9KTsK
ICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgcmV0dXJuIGl0ZW1zOwogICAgICB9CgogICAg
ICAkKCcjZHItaW1wb3J0LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewog
ICAgICAgIGNvbnN0IGZhbGxiYWNrR2lkID0gc3RhdGUuZHJBY3RpdmVDYXQgPT09ICd1c2Vycycg
PyAnY3VzdG9tJyA6IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQ
cmVzZXRJbmZvKGZhbGxiYWNrR2lkKTsKICAgICAgICAkKCcjaW1wLXRpdGxlJykudGV4dENvbnRl
bnQgPSAn5a+85YWl55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo5YiG57uE77yJJzsKICAgICAgICAk
KCcjaW1wLWRlc2MnKS50ZXh0Q29udGVudCA9IGDmlK/mjIHkuIDmrKHlr7zlhaXlhajpg6ggNCDk
uKrliIbnu4TvvIzoh6rliqjmj5Dlj5bmoLnln5/lkI3ljrvph43vvJvnnIHnlaXliIbnu4TliJfm
l7bpu5jorqTlvZLlhaXjgIwke2luZm8udGl0bGV944CN44CCYDsKICAgICAgICAkKCcjaW1wLW92
ZXJ3cml0ZScpLmNoZWNrZWQgPSBmYWxzZTsKICAgICAgICBpbXBvcnREaWFsb2cuc2hvd01vZGFs
KCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2ltcC1jc3YtdHBsLWJ0bicpLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGxpbmVzID0gWwogICAgICAgICAgJ2dy
b3VwLGRvbWFpbixsYWJlbCxlbmFibGVkJywKICAgICAgICAgICfkuK3mloforrrmloflupMsaHR0
cHM6Ly93d3cuY25raS5uZXQs5Lit5Zu955+l572RLDEnLAogICAgICAgICAgJ+iLseaWh+iuuuaW
h+W6kyxodHRwczovL2llZWV4cGxvcmUuaWVlZS5vcmcvZG9jdW1lbnQvMTIzLElFRUUgWHBsb3Jl
LDEnLAogICAgICAgICAgJ+aVmeiCsue9kSBlZHUuY24sZWR1LmNuLOS4reWbveaVmeiCsuenkeeg
lOe9kSwxJywKICAgICAgICAgICfoh6rlrprkuYnnm7Tov57nvZHnq5ksaHR0cHM6Ly9saWIubmV1
LmVkdS5jbizkuJzljJflpKflrablm77kuabppoYsMScKICAgICAgICBdOwogICAgICAgIGNvbnN0
IGNzdiA9ICdcdUZFRkYnICsgbGluZXMuam9pbignXHJcbicpICsgJ1xyXG4nOwogICAgICAgIGNv
bnN0IHVybCA9IFVSTC5jcmVhdGVPYmplY3RVUkwobmV3IEJsb2IoW2Nzdl0sIHsgdHlwZTogJ3Rl
eHQvY3N2O2NoYXJzZXQ9dXRmLTgnIH0pKTsKICAgICAgICBjb25zdCBhID0gZG9jdW1lbnQuY3Jl
YXRlRWxlbWVudCgnYScpOwogICAgICAgIGEuaHJlZiA9IHVybDsKICAgICAgICBhLmRvd25sb2Fk
ID0gJ2RpcmVjdC1ydWxlcy10ZW1wbGF0ZS5jc3YnOwogICAgICAgIGEuY2xpY2soKTsKICAgICAg
ICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAg
IH0pOwoKICAgICAgJCgnI2ltcC1waWNrLWZpbGUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCAoKSA9PiB7CiAgICAgICAgaW1wb3J0RGlhbG9nLmNsb3NlKCk7CiAgICAgICAgJCgnI2Ry
LWZpbGUtaW5wdXQnKS5jbGljaygpOwogICAgICB9KTsKCiAgICAgICQoJyNkci1maWxlLWlucHV0
JykuYWRkRXZlbnRMaXN0ZW5lcignY2hhbmdlJywgZSA9PiB7CiAgICAgICAgY29uc3QgaW5wdXQg
PSBlLnRhcmdldDsKICAgICAgICBjb25zdCBmaWxlID0gaW5wdXQuZmlsZXMgJiYgaW5wdXQuZmls
ZXNbMF07CiAgICAgICAgaWYgKCFmaWxlKSByZXR1cm47CiAgICAgICAgY29uc3Qgb3ZlcndyaXRl
ID0gQm9vbGVhbigkKCcjaW1wLW92ZXJ3cml0ZScpICYmICQoJyNpbXAtb3ZlcndyaXRlJykuY2hl
Y2tlZCk7CiAgICAgICAgY29uc3QgcmVhZGVyID0gbmV3IEZpbGVSZWFkZXIoKTsKICAgICAgICBy
ZWFkZXIub25sb2FkID0gYXN5bmMgKCkgPT4gewogICAgICAgICAgY29uc3QgdGV4dCA9IFN0cmlu
ZyhyZWFkZXIucmVzdWx0IHx8ICcnKTsKICAgICAgICAgIGNvbnN0IGZhbGxiYWNrR2lkID0gc3Rh
dGUuZHJBY3RpdmVDYXQgPT09ICd1c2VycycgPyAnY3VzdG9tJyA6IHN0YXRlLmRyQWN0aXZlQ2F0
OwogICAgICAgICAgY29uc3QgZ3JvdXBJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgICAgY29u
c3QgdmFsaWRHcm91cFNldCA9IG5ldyBTZXQoZ3JvdXBJZHMpOwoKICAgICAgICAgIGNvbnN0IHJh
d1JlY29yZHMgPSBbXTsKICAgICAgICAgIGxldCBmaWxlRW5hYmxlZEdyb3VwcyA9IG51bGw7CiAg
ICAgICAgICBsZXQgZmlsZURpc2FibGVkRG9tYWlucyA9IG51bGw7CgogICAgICAgICAgY29uc3Qg
Zm5hbWUgPSBmaWxlLm5hbWUudG9Mb3dlckNhc2UoKTsKICAgICAgICAgIGlmIChmbmFtZS5lbmRz
V2l0aCgnLmpzb24nKSkgewogICAgICAgICAgICB0cnkgewogICAgICAgICAgICAgIGNvbnN0IG9i
aiA9IEpTT04ucGFyc2UodGV4dCk7CiAgICAgICAgICAgICAgaWYgKG9iaiAmJiAhQXJyYXkuaXNB
cnJheShvYmopKSB7CiAgICAgICAgICAgICAgICBpZiAoQXJyYXkuaXNBcnJheShvYmouZW5hYmxl
ZF9ncm91cHMpKSB7CiAgICAgICAgICAgICAgICAgIGZpbGVFbmFibGVkR3JvdXBzID0gb2JqLmVu
YWJsZWRfZ3JvdXBzLm1hcChyZXNvbHZlR3JvdXBJZCkuZmlsdGVyKGcgPT4gdmFsaWRHcm91cFNl
dC5oYXMoZykpOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgaWYgKEFycmF5Lmlz
QXJyYXkob2JqLmRpc2FibGVkX2RvbWFpbnMpKSB7CiAgICAgICAgICAgICAgICAgIGZpbGVEaXNh
YmxlZERvbWFpbnMgPSBvYmouZGlzYWJsZWRfZG9tYWlucy5tYXAobm9ybWFsaXplUm9vdERvbWFp
bikuZmlsdGVyKEJvb2xlYW4pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0KICAg
ICAgICAgICAgICBjb25zdCBsaXN0ID0gQXJyYXkuaXNBcnJheShvYmopCiAgICAgICAgICAgICAg
ICA/IG9iagogICAgICAgICAgICAgICAgOiAoQXJyYXkuaXNBcnJheShvYmouaXRlbXMpID8gb2Jq
Lml0ZW1zIDogKG9iai5jdXN0b21fZW50cmllcyB8fCBvYmouc2l0ZXMgfHwgb2JqLmRvbWFpbnMg
fHwgW10pKTsKICAgICAgICAgICAgICBsaXN0LmZvckVhY2goaXRlbSA9PiB7CiAgICAgICAgICAg
ICAgICBpZiAodHlwZW9mIGl0ZW0gPT09ICdzdHJpbmcnKSB7CiAgICAgICAgICAgICAgICAgIHJh
d1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBpdGVtLCBsYWJlbDog
JycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgICB9IGVsc2UgaWYgKGl0ZW0gJiYg
dHlwZW9mIGl0ZW0gPT09ICdvYmplY3QnKSB7CiAgICAgICAgICAgICAgICAgIGNvbnN0IGcgPSBy
ZXNvbHZlR3JvdXBJZChpdGVtLmdyb3VwKSB8fCBmYWxsYmFja0dpZDsKICAgICAgICAgICAgICAg
ICAgcmF3UmVjb3Jkcy5wdXNoKHsKICAgICAgICAgICAgICAgICAgICBncm91cDogZywKICAgICAg
ICAgICAgICAgICAgICBkb21haW46IGl0ZW0uZG9tYWluLAogICAgICAgICAgICAgICAgICAgIGxh
YmVsOiBpdGVtLmxhYmVsIHx8IGl0ZW0ubmFtZSB8fCAnJywKICAgICAgICAgICAgICAgICAgICBl
bmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGl0ZW0uZW5hYmxlZCwgdHJ1ZSkKICAgICAgICAgICAg
ICAgICAgfSk7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgfSk7CiAgICAgICAgICAg
IH0gY2F0Y2ggKF8pIHsKICAgICAgICAgICAgICB0b2FzdCgnSlNPTiDmlofku7bop6PmnpDlpLHo
tKUnLCB0cnVlKTsKICAgICAgICAgICAgICBpbnB1dC52YWx1ZSA9ICcnOwogICAgICAgICAgICAg
IHJldHVybjsKICAgICAgICAgICAgfQogICAgICAgICAgfSBlbHNlIGlmIChmbmFtZS5lbmRzV2l0
aCgnLmNzdicpKSB7CiAgICAgICAgICAgIHRleHQucmVwbGFjZSgvXlx1RkVGRi8sICcnKS5zcGxp
dCgvXHI/XG4vKS5mb3JFYWNoKGxpbmUgPT4gewogICAgICAgICAgICAgIGNvbnN0IHRyaW1tZWQg
PSBsaW5lLnRyaW0oKTsKICAgICAgICAgICAgICBpZiAoIXRyaW1tZWQpIHJldHVybjsKICAgICAg
ICAgICAgICBjb25zdCBjb2xzID0gcGFyc2VDc3ZMaW5lKHRyaW1tZWQpOwogICAgICAgICAgICAg
IGlmICghY29scy5sZW5ndGggfHwgIWNvbHNbMF0pIHJldHVybjsKICAgICAgICAgICAgICBpZiAo
L14oZ3JvdXB85YiG57uEfOe7hHxkb21haW585Z+f5ZCNfOe9keermSkkL2kudGVzdChjb2xzWzBd
KSAmJiAoIWNvbHNbMV0gfHwgL14oZG9tYWlufOWfn+WQjXznvZHnq5l8bGFiZWx85aSH5rOoKSQv
aS50ZXN0KGNvbHNbMV0pKSkgewogICAgICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgICAg
IH0KICAgICAgICAgICAgICBpZiAoY29scy5sZW5ndGggPj0gNCkgewogICAgICAgICAgICAgICAg
Y29uc3QgZyA9IHJlc29sdmVHcm91cElkKGNvbHNbMF0pIHx8IGZhbGxiYWNrR2lkOwogICAgICAg
ICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcsIGRvbWFpbjogY29sc1sxXSwgbGFi
ZWw6IGNvbHNbMl0gfHwgJycsIGVuYWJsZWQ6IHBhcnNlRW5hYmxlZEZsYWcoY29sc1szXSwgdHJ1
ZSkgfSk7CiAgICAgICAgICAgICAgfSBlbHNlIGlmIChjb2xzLmxlbmd0aCA9PT0gMykgewogICAg
ICAgICAgICAgICAgY29uc3QgZzAgPSByZXNvbHZlR3JvdXBJZChjb2xzWzBdKTsKICAgICAgICAg
ICAgICAgIGlmIChnMCkgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91
cDogZzAsIGRvbWFpbjogY29sc1sxXSwgbGFiZWw6IGNvbHNbMl0gfHwgJycsIGVuYWJsZWQ6IHRy
dWUgfSk7CiAgICAgICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgICAgICByYXdSZWNv
cmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1swXSwgbGFiZWw6IGNv
bHNbMV0gfHwgJycsIGVuYWJsZWQ6IHBhcnNlRW5hYmxlZEZsYWcoY29sc1syXSwgdHJ1ZSkgfSk7
CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgfSBlbHNlIGlmIChjb2xzLmxlbmd0aCA9
PT0gMikgewogICAgICAgICAgICAgICAgY29uc3QgZzAgPSByZXNvbHZlR3JvdXBJZChjb2xzWzBd
KTsKICAgICAgICAgICAgICAgIGlmIChnMCAmJiBub3JtYWxpemVSb290RG9tYWluKGNvbHNbMV0p
KSB7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnMCwgZG9tYWlu
OiBjb2xzWzFdLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgICB9
IGVsc2UgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJh
Y2tHaWQsIGRvbWFpbjogY29sc1swXSwgbGFiZWw6IGNvbHNbMV0gfHwgJycsIGVuYWJsZWQ6IHRy
dWUgfSk7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAg
ICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBjb2xz
WzBdLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgfQogICAgICAg
ICAgICB9KTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHRleHQuc3BsaXQoL1xyP1xu
LykuZm9yRWFjaChsaW5lID0+IHsKICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0gbGluZS50
cmltKCk7CiAgICAgICAgICAgICAgaWYgKCF0cmltbWVkIHx8IHRyaW1tZWQuc3RhcnRzV2l0aCgn
IycpIHx8IC9ecGF5bG9hZFxzKjovaS50ZXN0KHRyaW1tZWQpKSByZXR1cm47CiAgICAgICAgICAg
ICAgY29uc3QgbSA9IC9ET01BSU4oPzotU1VGRklYKT9ccyosXHMqKFteLFxzI10rKS9pLmV4ZWMo
dHJpbW1lZCk7CiAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNr
R2lkLCBkb21haW46IG0gPyBtWzFdIDogdHJpbW1lZCwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVl
IH0pOwogICAgICAgICAgICB9KTsKICAgICAgICAgIH0KCiAgICAgICAgICBpbnB1dC52YWx1ZSA9
ICcnOwoKICAgICAgICAgIGNvbnN0IHByZXNldE1hcCA9IHt9OwogICAgICAgICAgZm9yIChjb25z
dCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAgICAgcHJlc2V0TWFwW2dpZF0gPSBuZXcgU2V0
KGdldFByZXNldEluZm8oZ2lkKS5kb21haW5zLm1hcChkID0+IGQuZG9tYWluLnRvTG93ZXJDYXNl
KCkpKTsKICAgICAgICAgIH0KCiAgICAgICAgICBjb25zdCBuZXh0RW5hYmxlZEdyb3VwcyA9IChv
dmVyd3JpdGUgJiYgZmlsZUVuYWJsZWRHcm91cHMgIT09IG51bGwpCiAgICAgICAgICAgID8gZmls
ZUVuYWJsZWRHcm91cHMKICAgICAgICAgICAgOiBbLi4uKHN0YXRlLmRyRGF0YS5lbmFibGVkX2dy
b3VwcyB8fCBbXSldOwogICAgICAgICAgY29uc3QgbmV4dERpc2FibGVkU2V0ID0gbmV3IFNldCgo
b3ZlcndyaXRlICYmIGZpbGVEaXNhYmxlZERvbWFpbnMgIT09IG51bGwpCiAgICAgICAgICAgID8g
ZmlsZURpc2FibGVkRG9tYWlucwogICAgICAgICAgICA6IChzdGF0ZS5kckRhdGEuZGlzYWJsZWRf
ZG9tYWlucyB8fCBbXSkpOwoKICAgICAgICAgIGNvbnN0IGN1c3RvbU1hcCA9IG5ldyBNYXAoKTsK
ICAgICAgICAgIGlmICghb3ZlcndyaXRlKSB7CiAgICAgICAgICAgIGZvciAoY29uc3QgYyBvZiAo
c3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKSkgewogICAgICAgICAgICAgIGN1c3Rv
bU1hcC5zZXQoYCR7Yy5ncm91cH06OiR7Yy5kb21haW59YCwgeyAuLi5jIH0pOwogICAgICAgICAg
ICB9CiAgICAgICAgICB9CgogICAgICAgICAgbGV0IGFkZGVkQ291bnQgPSAwOwogICAgICAgICAg
bGV0IHVwZGF0ZWRDb3VudCA9IDA7CiAgICAgICAgICBsZXQgc2tpcHBlZENvdW50ID0gMDsKICAg
ICAgICAgIGNvbnN0IHRvdWNoZWRHcm91cHMgPSBuZXcgU2V0KCk7CgogICAgICAgICAgZm9yIChj
b25zdCByZWMgb2YgcmF3UmVjb3JkcykgewogICAgICAgICAgICBjb25zdCBkb20gPSBub3JtYWxp
emVSb290RG9tYWluKHJlYy5kb21haW4pOwogICAgICAgICAgICBjb25zdCBnaWQgPSB2YWxpZEdy
b3VwU2V0LmhhcyhyZWMuZ3JvdXApID8gcmVjLmdyb3VwIDogZmFsbGJhY2tHaWQ7CiAgICAgICAg
ICAgIGlmICghZG9tKSB7IHNraXBwZWRDb3VudCsrOyBjb250aW51ZTsgfQogICAgICAgICAgICB0
b3VjaGVkR3JvdXBzLmFkZChnaWQpOwogICAgICAgICAgICBpZiAocHJlc2V0TWFwW2dpZF0gJiYg
cHJlc2V0TWFwW2dpZF0uaGFzKGRvbSkpIHsKICAgICAgICAgICAgICBjb25zdCB3YXNEaXNhYmxl
ZCA9IG5leHREaXNhYmxlZFNldC5oYXMoZG9tKTsKICAgICAgICAgICAgICBpZiAocmVjLmVuYWJs
ZWQpIG5leHREaXNhYmxlZFNldC5kZWxldGUoZG9tKTsKICAgICAgICAgICAgICBlbHNlIG5leHRE
aXNhYmxlZFNldC5hZGQoZG9tKTsKICAgICAgICAgICAgICBpZiAod2FzRGlzYWJsZWQgPT09IHJl
Yy5lbmFibGVkKSB1cGRhdGVkQ291bnQrKzsKICAgICAgICAgICAgICBjb250aW51ZTsKICAgICAg
ICAgICAgfQogICAgICAgICAgICBjb25zdCBrZXkgPSBgJHtnaWR9Ojoke2RvbX1gOwogICAgICAg
ICAgICBjb25zdCBsYWJlbCA9IFN0cmluZyhyZWMubGFiZWwgfHwgJycpLnRyaW0oKTsKICAgICAg
ICAgICAgaWYgKGN1c3RvbU1hcC5oYXMoa2V5KSkgewogICAgICAgICAgICAgIGNvbnN0IHByZXYg
PSBjdXN0b21NYXAuZ2V0KGtleSk7CiAgICAgICAgICAgICAgY29uc3QgbmV4dExhYmVsID0gbGFi
ZWwgfHwgcHJldi5sYWJlbCB8fCBkb207CiAgICAgICAgICAgICAgY29uc3QgbmV4dEVuYWJsZWQg
PSByZWMuZW5hYmxlZCAhPT0gZmFsc2U7CiAgICAgICAgICAgICAgaWYgKHByZXYubGFiZWwgIT09
IG5leHRMYWJlbCB8fCAocHJldi5lbmFibGVkICE9PSBmYWxzZSkgIT09IG5leHRFbmFibGVkKSB7
CiAgICAgICAgICAgICAgICBjdXN0b21NYXAuc2V0KGtleSwgeyBncm91cDogZ2lkLCBkb21haW46
IGRvbSwgbGFiZWw6IG5leHRMYWJlbCwgZW5hYmxlZDogbmV4dEVuYWJsZWQgfSk7CiAgICAgICAg
ICAgICAgICB1cGRhdGVkQ291bnQrKzsKICAgICAgICAgICAgICB9CiAgICAgICAgICAgIH0gZWxz
ZSB7CiAgICAgICAgICAgICAgY3VzdG9tTWFwLnNldChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWlu
OiBkb20sIGxhYmVsOiBsYWJlbCB8fCBkb20sIGVuYWJsZWQ6IHJlYy5lbmFibGVkICE9PSBmYWxz
ZSB9KTsKICAgICAgICAgICAgICBhZGRlZENvdW50Kys7CiAgICAgICAgICAgIH0KICAgICAgICAg
IH0KCiAgICAgICAgICBpZiAoIW92ZXJ3cml0ZSAmJiBhZGRlZENvdW50ID09PSAwICYmIHVwZGF0
ZWRDb3VudCA9PT0gMCkgewogICAgICAgICAgICB0b2FzdChg5pyq5Y+R546w5Y+v5paw5aKe5oiW
5pu05paw55qE5pyJ5pWI6KeE5YiZJHtza2lwcGVkQ291bnQgPyBg77yI6Lez6L+HICR7c2tpcHBl
ZENvdW50fSDmnaHml6DmlYjvvIlgIDogJyd9YCwgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybjsK
ICAgICAgICAgIH0KCiAgICAgICAgICBjb25zdCBzdW1tYXJ5ID0gb3ZlcndyaXRlCiAgICAgICAg
ICAgID8gYOW3suaVtOacuui/mOWOn++8muaWsOWiniAke2FkZGVkQ291bnR9IOadoeOAgeabtOaW
sCAke3VwZGF0ZWRDb3VudH0g5p2h77yI5raJ5Y+KICR7dG91Y2hlZEdyb3Vwcy5zaXplfSDkuKrl
iIbnu4TvvIlgCiAgICAgICAgICAgIDogYOW3suWvvOWFpe+8muaWsOWiniAke2FkZGVkQ291bnR9
IOadoeOAgeabtOaWsCAke3VwZGF0ZWRDb3VudH0g5p2h77yI5raJ5Y+KICR7dG91Y2hlZEdyb3Vw
cy5zaXplfSDkuKrliIbnu4TvvIlgOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsK
ICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IG5leHRFbmFibGVkR3JvdXBzLAogICAgICAgICAg
ICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5mcm9tKG5leHREaXNhYmxlZFNldCksCiAgICAgICAg
ICAgIGN1c3RvbV9lbnRyaWVzOiBBcnJheS5mcm9tKGN1c3RvbU1hcC52YWx1ZXMoKSkKICAgICAg
ICAgIH0sIHNraXBwZWRDb3VudCA/IGAke3N1bW1hcnl977yM6Lez6L+HICR7c2tpcHBlZENvdW50
fSDmnaHml6DmlYhgIDogc3VtbWFyeSk7CiAgICAgICAgfTsKICAgICAgICByZWFkZXIucmVhZEFz
VGV4dChmaWxlKTsKICAgICAgfSk7CgogICAgICAkKCcjZHItZXhwb3J0LWNzdi1idG4nKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBpdGVtcyA9IGNvbGxl
Y3RBbGxEaXJlY3RSdWxlSXRlbXMoKTsKICAgICAgICBjb25zdCByb3dzID0gWydncm91cCxkb21h
aW4sbGFiZWwsZW5hYmxlZCddOwogICAgICAgIGZvciAoY29uc3QgaXQgb2YgaXRlbXMpIHsKICAg
ICAgICAgIHJvd3MucHVzaChbCiAgICAgICAgICAgIGNzdkVzY2FwZShpdC5ncm91cFRpdGxlKSwK
ICAgICAgICAgICAgY3N2RXNjYXBlKGl0LmRvbWFpbiksCiAgICAgICAgICAgIGNzdkVzY2FwZShp
dC5sYWJlbCksCiAgICAgICAgICAgIGl0LmVuYWJsZWQgPyAnMScgOiAnMCcKICAgICAgICAgIF0u
am9pbignLCcpKTsKICAgICAgICB9CiAgICAgICAgY29uc3QgY3N2ID0gJ1x1RkVGRicgKyByb3dz
LmpvaW4oJ1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25zdCB1cmwgPSBVUkwuY3JlYXRlT2Jq
ZWN0VVJMKG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0L2NzdjtjaGFyc2V0PXV0Zi04JyB9
KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAg
ICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYWxsLmNz
dic7CiAgICAgICAgYS5jbGljaygpOwogICAgICAgIHNldFRpbWVvdXQoKCkgPT4gVVJMLnJldm9r
ZU9iamVjdFVSTCh1cmwpLCAxMDAwKTsKICAgICAgICB0b2FzdChg5bey5a+85Ye65YWo6YOoIDQg
5Liq5YiG57uE5YWxICR7aXRlbXMubGVuZ3RofSDmnaHop4TliJnvvIhDU1bvvIlgKTsKICAgICAg
fSk7CgogICAgICAkKCcjZHItZXhwb3J0LWpzb24tYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0
ZW1zKCk7CiAgICAgICAgY29uc3QgcGF5bG9hZCA9IHsKICAgICAgICAgIHZlcnNpb246IDIsCiAg
ICAgICAgICBleHBvcnRlZF9hdDogbmV3IERhdGUoKS50b0lTT1N0cmluZygpLAogICAgICAgICAg
ZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8fCBbXSwKICAgICAg
ICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtd
LAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8
fCBbXSwKICAgICAgICAgIGl0ZW1zOiBpdGVtcy5tYXAoKHsgZ3JvdXAsIGRvbWFpbiwgbGFiZWws
IGVuYWJsZWQgfSkgPT4gKHsgZ3JvdXAsIGRvbWFpbiwgbGFiZWwsIGVuYWJsZWQgfSkpCiAgICAg
ICAgfTsKICAgICAgICBjb25zdCB1cmwgPSBVUkwuY3JlYXRlT2JqZWN0VVJMKG5ldyBCbG9iKFtK
U09OLnN0cmluZ2lmeShwYXlsb2FkLCBudWxsLCAyKV0sIHsgdHlwZTogJ2FwcGxpY2F0aW9uL2pz
b24nIH0pKTsKICAgICAgICBjb25zdCBhID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnYScpOwog
ICAgICAgIGEuaHJlZiA9IHVybDsKICAgICAgICBhLmRvd25sb2FkID0gJ2RpcmVjdC1ydWxlcy1i
YWNrdXAuanNvbic7CiAgICAgICAgYS5jbGljaygpOwogICAgICAgIHNldFRpbWVvdXQoKCkgPT4g
VVJMLnJldm9rZU9iamVjdFVSTCh1cmwpLCAxMDAwKTsKICAgICAgICB0b2FzdChg5bey5a+85Ye6
5YWo6YOoIDQg5Liq5YiG57uE5YWxICR7aXRlbXMubGVuZ3RofSDmnaHop4TliJnvvIhKU09O77yJ
YCk7CiAgICAgIH0pOwoKICAgICAgLyogSW5pdGlhbCBMb2FkICYgSW5kZXBlbmRlbnQgUG9sbGlu
ZyAoMXMgdXNlcnMsIDVzIHN5c3RlbSBoZWFsdGgsIDYwcyBoaXN0b3J5KSAqLwogICAgICBsb2Fk
KHRydWUpOwogICAgICBsb2FkU3lzdGVtKCk7CiAgICAgIGxvYWRIaXN0b3J5KCk7CiAgICAgIGxv
YWREaXJlY3RSdWxlcygpOwogICAgICBzZXRJbnRlcnZhbCgoKSA9PiB7CiAgICAgICAgY29uc3Qg
bW9kYWxPcGVuID0gc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVsbCB8fCBjcmVhdGVEaWFsb2cub3Bl
biB8fCByZXNldERpYWxvZy5vcGVuIHx8IHJlc2V0UmVzdWx0RGlhbG9nLm9wZW4gfHwgZGVsZXRl
RGlhbG9nLm9wZW4gfHwgaW1wb3J0RGlhbG9nLm9wZW47CiAgICAgICAgaWYgKCFzdGF0ZS5idXN5
ICYmICFtb2RhbE9wZW4pIGxvYWQoZmFsc2UpOwogICAgICB9LCAxMDAwKTsKICAgICAgc2V0SW50
ZXJ2YWwoKCkgPT4geyBsb2FkU3lzdGVtKCk7IH0sIDUwMDApOwogICAgICBzZXRJbnRlcnZhbCgo
KSA9PiB7IGxvYWRIaXN0b3J5KCk7IH0sIDYwMDAwKTsKICAgIH0pKCk7CiAgPC9zY3JpcHQ+Cjwv
Ym9keT4KPC9odG1sPgo=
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
    systemctl enable sb-user-web.service >/dev/null 2>&1 || true
    systemctl restart sb-user-web.service >/dev/null 2>&1 || {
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
    for _cfg_f in "${WORK_DIR}/conf/"*.json "${WORK_DIR}/subscribe/"* "${WORK_DIR}/list"; do
      [ -f "$_cfg_f" ] && sed -i -e "s|\"server\": \"${OLD}\"|\"server\": \"${SERVER_IP}\"|g; s|\"WS_SERVER_IP_SHOW\": \"${OLD}\"|\"WS_SERVER_IP_SHOW\": \"${SERVER_IP}\"|g" "$_cfg_f" 2>/dev/null
    done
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
      PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf | tr -d ';')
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

  # 批量替换（仅限配置、订阅与节点列表文本文件，严禁触碰 users.db 或二进制文件）
  for _cfg_f in "${WORK_DIR}/conf/"*.json "${WORK_DIR}/subscribe/"* "${WORK_DIR}/list"; do
    [ -f "$_cfg_f" ] && sed -i "s|${OLD}|${NEW_VAL}|g" "$_cfg_f" 2>/dev/null
  done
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
  if [ -s "${WORK_DIR}/nginx.conf" ] && command -v nginx >/dev/null 2>&1; then
    nginx -s quit -c "${WORK_DIR}/nginx.conf" >/dev/null 2>&1 || true
    sleep 0.3
  fi
  local NGINX_PIDS
  NGINX_PIDS=$(ps -eo pid,args | awk -v work_dir="$WORK_DIR" '$0 ~ (work_dir "/nginx.conf") && $0 !~ /awk/ {print $1}')
  if [ -n "$NGINX_PIDS" ]; then
    kill -TERM $NGINX_PIDS >/dev/null 2>&1 || true
    sleep 0.2
    kill -KILL $NGINX_PIDS >/dev/null 2>&1 || true
  fi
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
    systemctl stop sb-user-collect.service >/dev/null 2>&1 || true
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

  [ -x /usr/bin/sb-user ] && /usr/bin/sb-user cleanup >/dev/null 2>&1 || true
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
    systemctl stop sb-user-collect.service >/dev/null 2>&1 || true
    systemctl stop sb-user-web.service >/dev/null 2>&1 || true
  fi
  [ -x /usr/bin/sb-user ] && /usr/bin/sb-user collect >/dev/null 2>&1 || true
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$WORK_DIR/users.db" << 'PY' >/dev/null 2>&1 || true
import sqlite3, sys
conn = sqlite3.connect(sys.argv[1], timeout=30)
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
  chmod 600 "$UPGRADE_PRESERVE_DIR/users.db" "$UPGRADE_PRESERVE_DIR/users.db-wal" "$UPGRADE_PRESERVE_DIR/users.db-shm" "$UPGRADE_PRESERVE_DIR/cert/private.key" 2>/dev/null || true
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
  chmod 600 "${WORK_DIR}/users.db" "${WORK_DIR}/users.db-wal" "${WORK_DIR}/users.db-shm" "${WORK_DIR}/users/subscription-base-url" "${WORK_DIR}/users/campus-direct-domains" 2>/dev/null || true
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
  [[ -z "$PORT_NGINX" && -s ${WORK_DIR}/nginx.conf ]] && local PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf | tr -d ';')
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
    chmod 600 ${WORK_DIR}/cert/private.key 2>/dev/null || true
  elif [ ! -s ${WORK_DIR}/cert/private.key ] || [ ! -s ${WORK_DIR}/cert/cert.pem ]; then
    CERT_MODE=''
    openssl ecparam -genkey -name prime256v1 -out ${WORK_DIR}/cert/private.key
    chmod 600 ${WORK_DIR}/cert/private.key 2>/dev/null || true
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
pid        ${WORK_DIR}/nginx.pid;

events {
    worker_connections  1024;
}

http {
    server_tokens off;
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
      proxy_connect_timeout 10s;
      proxy_read_timeout 180s;
      proxy_send_timeout 180s;
      proxy_set_header Host \$host;
      proxy_set_header X-Real-IP \$remote_addr;
      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto \$scheme;
      proxy_redirect off;
    }
    location / {
      return 404;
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
            }$(if [ "${CHATGPT_OUT:-direct}" = "warp-ep" ]; then cat << 'WARP_RULE'
,
            {
                "domain":[
                    "api.openai.com"
                ],
                "rule_set":[
                    "geosite-openai"
                ],
                "outbound":"warp-ep"
            }
WARP_RULE
fi)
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
  PORT_NGINX=$(awk '/listen/{print $2; exit}' ${WORK_DIR}/nginx.conf | tr -d ';')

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
    url: "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/main/rules/direct.yaml"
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
elif { [ -d "$WORK_DIR" ] && [ ! -x "$WORK_DIR/sing-box" ]; } || { [ ! -e "$SINGBOX_DAEMON_FILE" ] && [ ! -e /lib/systemd/system/sing-box.service ] && [ ! -e /usr/lib/systemd/system/sing-box.service ] && pgrep -x sing-box >/dev/null 2>&1; }; then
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
