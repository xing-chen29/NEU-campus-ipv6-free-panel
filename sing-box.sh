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
RVRBX0tFWSA9ICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIKUU9TX0VOQUJMRURfTUVUQV9LRVkg
PSAicW9zX2VuYWJsZWQiClFPU19UT1RBTF9NQlBTX01FVEFfS0VZID0gInFvc190b3RhbF9tYnBz
IgpRT1NfUFJPRklMRV9NRVRBX0tFWSA9ICJxb3NfcHJvZmlsZSIKREVGQVVMVF9CSUxMSU5HX1JF
U0VUX0RBWSA9IDEKREVGQVVMVF9RT1NfVE9UQUxfTUJQUyA9IDUwMApNSU5fUU9TX1RPVEFMX01C
UFMgPSAxMApNQVhfUU9TX1RPVEFMX01CUFMgPSAxMDAwMApERUZBVUxUX1FPU19QUk9GSUxFID0g
ImJhbGFuY2VkIgpRT1NfUFJPRklMRVM6IGRpY3Rbc3RyLCBkaWN0W3N0ciwgb2JqZWN0XV0gPSB7
CiAgICAiYmFsYW5jZWQiOiB7ImxhYmVsIjogIuWdh+ihoSIsICJhZG1pbiI6IDQ1LCAidmlwIjog
MzUsICJzdGFuZGFyZCI6IDIwfSwKICAgICJhZG1pbl9maXJzdCI6IHsibGFiZWwiOiAi566h55CG
5ZGY5LyY5YWIIiwgImFkbWluIjogNjAsICJ2aXAiOiAyNSwgInN0YW5kYXJkIjogMTV9LAogICAg
ImR1YWxfaGlnaCI6IHsibGFiZWwiOiAi6auY5LyY5Y+M5L+dIiwgImFkbWluIjogNDAsICJ2aXAi
OiA0NSwgInN0YW5kYXJkIjogMTV9LAogICAgImZhaXIiOiB7ImxhYmVsIjogIuWkmuS6uuW5s+WI
hiIsICJhZG1pbiI6IDM0LCAidmlwIjogMzMsICJzdGFuZGFyZCI6IDMzfSwKfQpRT1NfV0VJR0hU
UzogZGljdFtzdHIsIGludF0gPSB7ImFkbWluIjogNDUsICJ2aXAiOiAzNSwgInN0YW5kYXJkIjog
MjB9ClZBTElEX1BSSU9SSVRJRVMgPSAoImFkbWluIiwgInZpcCIsICJzdGFuZGFyZCIpClZBTElE
X05PTl9BRE1JTl9QUklPUklUSUVTID0gKCJ2aXAiLCAic3RhbmRhcmQiKQpUWl9DTiA9IGR0LnRp
bWV6b25lKGR0LnRpbWVkZWx0YShob3Vycz04KSkKREFURV9SRSA9IHJlLmNvbXBpbGUociJeXGR7
NH0tXGR7Mn0tXGR7Mn0kIikKTEVHQUNZX01PTlRIX1JFID0gcmUuY29tcGlsZShyIl5cZHs0fS1c
ZHsyfSQiKQpNQVhfTk9URV9MRU5HVEggPSA2NApNQVhfU1BFRURfTUJQUyA9IDEwMDAwMApWQUxJ
RF9TVUJfTU9ERVMgPSAoImNhbXB1cyIsICJub3JtYWwiKQpQT1JUX01JTiA9IDMwMDAwClBPUlRf
TUFYID0gMzk5OTkKVFVJQ19QT1JUX01JTiA9IDQwMDAwClRVSUNfUE9SVF9NQVggPSA0OTk5OQpD
T1VOVEVSX0lOID0gIlNCVV9JTiIKQ09VTlRFUl9PVVQgPSAiU0JVX09VVCIKQ09VTlRFUl9QUkVG
SVggPSAiU0JVIgpUQ19NQU5HTEVfQ0hBSU4gPSAiU0JVX1RDIgpUQ19NQVJLX0JBU0UgPSAxMDAw
MApPVVRCT1VORF9ST1VURVNfQ09ORl9OQU1FID0gIjM1X3NidXNlcl9vdXRib3VuZF9yb3V0ZXMu
anNvbiIKTUFOQUdFRF9DT05GX0dMT0JTID0gKAogICAgIjMwX3NidXNlcl8qX2h5c3RlcmlhMl9p
bmJvdW5kcy5qc29uIiwKICAgICIzMV9zYnVzZXJfKl90dWljX2luYm91bmRzLmpzb24iLAogICAg
T1VUQk9VTkRfUk9VVEVTX0NPTkZfTkFNRSwKKQpVU0VSTkFNRV9SRSA9IHJlLmNvbXBpbGUociJe
W0EtWmEtejAtOV8tXXsxLDMyfSQiKQpUT0tFTl9SRSA9IHJlLmNvbXBpbGUociJeW2EtZjAtOV17
NjR9JCIpCklGQUNFX1JFID0gcmUuY29tcGlsZShyIl5bQS1aYS16MC05Xy46LV17MSwzMn0kIikK
QU5TSV9SRSA9IHJlLmNvbXBpbGUociJceDFiXFtbMC05O10qbSIpCkRJUkVDVF9SVUxFU19NRVRB
X0tFWSA9ICJkaXJlY3RfcnVsZXNfanNvbiIKRElSRUNUX1JVTEVfR1JPVVBfSURTID0gKCJjbl9w
YXBlcnMiLCAiZW5fcGFwZXJzIiwgImNhbXB1c19jb21tb24iLCAiY3VzdG9tIikKREVGQVVMVF9V
U0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OID0ganNvbi5kdW1wcygKICAgIGxpc3QoRElSRUNU
X1JVTEVfR1JPVVBfSURTKSwgc2VwYXJhdG9ycz0oIiwiLCAiOiIpCikKREVGQVVMVF9HTE9CQUxf
RElSRUNUX1JVTEVTOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHsKICAgICJlbmFibGVkX2dyb3VwcyI6
IFsiY3VzdG9tIl0sCiAgICAiZGlzYWJsZWRfZG9tYWlucyI6IFtdLAogICAgImN1c3RvbV9lbnRy
aWVzIjogW10sCn0KRElSRUNUX1JVTEVfUFJFU0VUUzogZGljdFtzdHIsIGRpY3Rbc3RyLCBvYmpl
Y3RdXSA9IHsKICAgICJjbl9wYXBlcnMiOiB7CiAgICAgICAgImlkIjogImNuX3BhcGVycyIsCiAg
ICAgICAgIm5hbWUiOiAi5Lit5paH6K665paH5bqTIiwKICAgICAgICAiZG9tYWlucyI6IFsKICAg
ICAgICAgICAgeyJkb21haW4iOiAiY25raS5uZXQiLCAibGFiZWwiOiAi5Lit5Zu955+l572RIn0s
CiAgICAgICAgICAgIHsiZG9tYWluIjogIndhbmZhbmdkYXRhLmNvbS5jbiIsICJsYWJlbCI6ICLk
uIfmlrnmlbDmja4ifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiY3F2aXAuY29tIiwgImxhYmVs
IjogIue7tOaZruacn+WIiiJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJjaGFveGluZy5jb20i
LCAibGFiZWwiOiAi6LaF5pif5Y+R546wIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImR1eGl1
LmNvbSIsICJsYWJlbCI6ICLor7vnp4DlrabmnK8ifSwKICAgICAgICAgICAgeyJkb21haW4iOiAi
bnN0bC5nb3YuY24iLCAibGFiZWwiOiAi5Zu95a6256eR5oqA5Zu+5Lmm5paH54yu5Lit5b+DIn0s
CiAgICAgICAgXSwKICAgIH0sCiAgICAiZW5fcGFwZXJzIjogewogICAgICAgICJpZCI6ICJlbl9w
YXBlcnMiLAogICAgICAgICJuYW1lIjogIuiLseaWh+iuuuaWh+W6kyIsCiAgICAgICAgImRvbWFp
bnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImllZWUub3JnIiwgImxhYmVsIjogIklFRUUg
WHBsb3JlIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInNjaWVuY2VkaXJlY3QuY29tIiwgImxh
YmVsIjogIlNjaWVuY2VEaXJlY3QifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiZWxzZXZpZXIu
Y29tIiwgImxhYmVsIjogIkVsc2V2aWVyIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInNwcmlu
Z2VyLmNvbSIsICJsYWJlbCI6ICJTcHJpbmdlciJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJz
cHJpbmdlcmxpbmsuY29tIiwgImxhYmVsIjogIlNwcmluZ2VyTGluayJ9LAogICAgICAgICAgICB7
ImRvbWFpbiI6ICJ3ZWJvZnNjaWVuY2UuY29tIiwgImxhYmVsIjogIldlYiBvZiBTY2llbmNlIn0s
CiAgICAgICAgICAgIHsiZG9tYWluIjogImNsYXJpdmF0ZS5jb20iLCAibGFiZWwiOiAiQ2xhcml2
YXRlIOenkeedv+WUr+WuiSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJhY20ub3JnIiwgImxh
YmVsIjogIkFDTSBEaWdpdGFsIExpYnJhcnkifSwKICAgICAgICAgICAgeyJkb21haW4iOiAibmF0
dXJlLmNvbSIsICJsYWJlbCI6ICJOYXR1cmUifSwKICAgICAgICAgICAgeyJkb21haW4iOiAid2ls
ZXkuY29tIiwgImxhYmVsIjogIldpbGV5In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInRhbmRm
b25saW5lLmNvbSIsICJsYWJlbCI6ICJUYXlsb3IgJiBGcmFuY2lzIn0sCiAgICAgICAgICAgIHsi
ZG9tYWluIjogIm1kcGkuY29tIiwgImxhYmVsIjogIk1EUEkifSwKICAgICAgICAgICAgeyJkb21h
aW4iOiAiYWNzLm9yZyIsICJsYWJlbCI6ICJBQ1Mg576O5Zu95YyW5a2m5LyaIn0sCiAgICAgICAg
ICAgIHsiZG9tYWluIjogImFwcy5vcmciLCAibGFiZWwiOiAiQVBTIOe+juWbveeJqeeQhuWtpuS8
miJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJpb3Aub3JnIiwgImxhYmVsIjogIklPUCDoi7Hl
m73niannkIblrabkvJoifSwKICAgICAgICAgICAgeyJkb21haW4iOiAib3hmb3Jkam91cm5hbHMu
b3JnIiwgImxhYmVsIjogIk94Zm9yZCBKb3VybmFscyJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6
ICJvdXAuY29tIiwgImxhYmVsIjogIueJm+a0peWkp+WtpuWHuueJiOekviBPVVAifSwKICAgICAg
ICAgICAgeyJkb21haW4iOiAiY2FtYnJpZGdlLm9yZyIsICJsYWJlbCI6ICLliZHmoaXlpKflrabl
h7rniYjnpL4ifSwKICAgICAgICAgICAgeyJkb21haW4iOiAic2FnZXB1Yi5jb20iLCAibGFiZWwi
OiAiU0FHRSBQdWJsaWNhdGlvbnMifSwKICAgICAgICAgICAgeyJkb21haW4iOiAic2NpZW5jZWRp
cmVjdGFzc2V0cy5jb20iLCAibGFiZWwiOiAiU2NpZW5jZURpcmVjdCDpnZnmgIHotYTmupAifSwK
ICAgICAgICBdLAogICAgfSwKICAgICJjYW1wdXNfY29tbW9uIjogewogICAgICAgICJpZCI6ICJj
YW1wdXNfY29tbW9uIiwKICAgICAgICAibmFtZSI6ICLmlZnogrLnvZEgZWR1LmNuIiwKICAgICAg
ICAiZG9tYWlucyI6IFsKICAgICAgICAgICAgeyJkb21haW4iOiAiZWR1LmNuIiwgImxhYmVsIjog
IuWFqOWbvemrmOagoeWPiuenkeeglOmZouaJgOWfn+WQjSJ9LAogICAgICAgIF0sCiAgICB9LAog
ICAgImN1c3RvbSI6IHsKICAgICAgICAiaWQiOiAiY3VzdG9tIiwKICAgICAgICAibmFtZSI6ICLo
h6rlrprkuYnnm7Tov57nvZHnq5kiLAogICAgICAgICJkb21haW5zIjogW10sCiAgICB9LAp9Ck1V
TFRJX1BBUlRfUFVCTElDX1NVRkZJWEVTID0gZnJvemVuc2V0KHsKICAgICJlZHUuY24iLCAiZ292
LmNuIiwgImNvbS5jbiIsICJuZXQuY24iLCAib3JnLmNuIiwgImFjLmNuIiwgIm1pbC5jbiIsCiAg
ICAiY28udWsiLCAiYWMudWsiLCAib3JnLnVrIiwgImdvdi51ayIsCiAgICAiY28uanAiLCAiYWMu
anAiLCAibmUuanAiLCAib3IuanAiLCAiZ28uanAiLAogICAgImNvbS5oayIsICJlZHUuaGsiLCAi
Z292LmhrIiwgIm9yZy5oayIsCiAgICAiY29tLnR3IiwgImVkdS50dyIsICJnb3YudHciLCAib3Jn
LnR3IiwKICAgICJjb20uYXUiLCAiZWR1LmF1IiwgImdvdi5hdSIsCiAgICAiY29tLnNnIiwgImVk
dS5zZyIsCiAgICAiY28ua3IiLCAiYWMua3IiLAp9KQpET01BSU5fTEFCRUxfUkUgPSByZS5jb21w
aWxlKHIiXlthLXowLTldKD86W2EtejAtOS1dezAsNjF9W2EtejAtOV0pPyQiKQpTVEFDS19XSU5E
T1dfU0VDT05EUyA9IDYwLjAKREFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVMgPSAzNQojIHVzZXIg
aWQgLT4gY29tYmluZWQgdXBsb2FkK2Rvd25sb2FkIGJ5dGVzIGF0IHRoZSBwcmV2aW91cyBhZG1p
biBwb2xsCl9zcGVlZF9zYW1wbGU6IHR1cGxlW2Zsb2F0LCBkaWN0W2ludCwgaW50XV0gfCBOb25l
ID0gTm9uZQojIChpZGxlX3RpY2tzLCB0b3RhbF90aWNrcykgZnJvbSAvcHJvYy9zdGF0Cl9jcHVf
c2FtcGxlOiB0dXBsZVtpbnQsIGludF0gfCBOb25lID0gTm9uZQojIFBlci1mYW1pbHkgYnl0ZSB0
b3RhbHMgY2FwdHVyZWQgZHVyaW5nIHRoZSBsYXRlc3QgcmVhZF9jb3VudGVycygpIGNhbGwKX2xh
c3RfZmFtaWx5X2NvdW50ZXJzOiBkaWN0W2ludCwgZGljdFtzdHIsIGludF1dID0ge30KIyA2MC1z
ZWNvbmQgc2xpZGluZyB3aW5kb3cgc3RhdGUgZm9yIHJlYWwtdGltZSBhY2Nlc3Nfc3RhY2sgdHJh
Y2tpbmcKX3N0YWNrX3ByZXZfY291bnRlcnM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7
fQpfc3RhY2tfd2luZG93OiBkaWN0W2ludCwgbGlzdFt0dXBsZVtmbG9hdCwgaW50LCBpbnRdXV0g
PSB7fQpfbGFzdF9hY2Nlc3Nfc3RhY2s6IGRpY3RbaW50LCBzdHJdID0ge30KCgpjbGFzcyBNYW5h
Z2VyRXJyb3IoUnVudGltZUVycm9yKToKICAgIHBhc3MKCgpjbGFzcyBXZWJSZXF1ZXN0RXJyb3Io
TWFuYWdlckVycm9yKToKICAgIGRlZiBfX2luaXRfXyhzZWxmLCBzdGF0dXM6IGludCwgbWVzc2Fn
ZTogc3RyKToKICAgICAgICBzdXBlcigpLl9faW5pdF9fKG1lc3NhZ2UpCiAgICAgICAgc2VsZi5z
dGF0dXMgPSBzdGF0dXMKCgpkZWYgbm93X2lzbygpIC0+IHN0cjoKICAgIHJldHVybiBkdC5kYXRl
dGltZS5ub3coZHQudGltZXpvbmUudXRjKS5yZXBsYWNlKG1pY3Jvc2Vjb25kPTApLmlzb2Zvcm1h
dCgpCgoKZGVmIHJ1bihjbWQ6IGxpc3Rbc3RyXSwgKiwgY2hlY2s6IGJvb2wgPSBUcnVlLCBjYXB0
dXJlOiBib29sID0gRmFsc2UpIC0+IHN1YnByb2Nlc3MuQ29tcGxldGVkUHJvY2Vzc1tzdHJdOgog
ICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4gc3VicHJvY2Vzcy5Db21wbGV0ZWRQcm9jZXNz
KGNtZCwgMCwgIiIsICIiKQogICAgcmV0dXJuIHN1YnByb2Nlc3MucnVuKAogICAgICAgIGNtZCwK
ICAgICAgICBjaGVjaz1jaGVjaywKICAgICAgICB0ZXh0PVRydWUsCiAgICAgICAgc3Rkb3V0PXN1
YnByb2Nlc3MuUElQRSBpZiBjYXB0dXJlIGVsc2Ugc3VicHJvY2Vzcy5ERVZOVUxMLAogICAgICAg
IHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUgaWYgY2FwdHVyZSBlbHNlIHN1YnByb2Nlc3MuREVWTlVM
TCwKICAgICkKCgpkZWYgY29tbWFuZF9leGlzdHMobmFtZTogc3RyKSAtPiBib29sOgogICAgcmV0
dXJuIHNodXRpbC53aGljaChuYW1lKSBpcyBub3QgTm9uZQoKCmRlZiBjb25uZWN0KCkgLT4gc3Fs
aXRlMy5Db25uZWN0aW9uOgogICAgV09SS19ESVIubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9v
az1UcnVlKQogICAgb3MuY2htb2QoV09SS19ESVIsIDBvNzU1KQogICAgY29ubiA9IHNxbGl0ZTMu
Y29ubmVjdChEQl9QQVRILCB0aW1lb3V0PTMwKQogICAgY29ubi5yb3dfZmFjdG9yeSA9IHNxbGl0
ZTMuUm93CiAgICBjb25uLmV4ZWN1dGUoIlBSQUdNQSBqb3VybmFsX21vZGU9V0FMIikKICAgIGNv
bm4uZXhlY3V0ZSgiUFJBR01BIGZvcmVpZ25fa2V5cz1PTiIpCiAgICBjb25uLmV4ZWN1dGVzY3Jp
cHQoCiAgICAgICAgIiIiCiAgICAgICAgQ1JFQVRFIFRBQkxFIElGIE5PVCBFWElTVFMgdXNlcnMg
KAogICAgICAgICAgICBpZCBJTlRFR0VSIFBSSU1BUlkgS0VZIEFVVE9JTkNSRU1FTlQsCiAgICAg
ICAgICAgIHVzZXJuYW1lIFRFWFQgTk9UIE5VTEwgVU5JUVVFLAogICAgICAgICAgICBpc19hZG1p
biBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAoaXNfYWRtaW4gSU4gKDAsIDEpKSwK
ICAgICAgICAgICAgdG9rZW4gVEVYVCBOT1QgTlVMTCBVTklRVUUsCiAgICAgICAgICAgIHBhc3N3
b3JkIFRFWFQgTk9UIE5VTEwsCiAgICAgICAgICAgIHBvcnQgSU5URUdFUiBOT1QgTlVMTCBVTklR
VUUsCiAgICAgICAgICAgIHF1b3RhX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENI
RUNLIChxdW90YV9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgdXBsb2FkX2J5dGVzIElOVEVHRVIg
Tk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh1cGxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAg
IGRvd25sb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLIChkb3dubG9h
ZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlciBJTlRFR0VSIE5P
VCBOVUxMIERFRkFVTFQgMCwKICAgICAgICAgICAgbGFzdF9kb3dubG9hZF9jb3VudGVyIElOVEVH
RVIgTk9UIE5VTEwgREVGQVVMVCAwLAogICAgICAgICAgICBlbmFibGVkIElOVEVHRVIgTk9UIE5V
TEwgREVGQVVMVCAxIENIRUNLIChlbmFibGVkIElOICgwLCAxKSksCiAgICAgICAgICAgIGRpc2Fi
bGVkX3JlYXNvbiBURVhUIE5PVCBOVUxMIERFRkFVTFQgJycsCiAgICAgICAgICAgIG5vdGUgVEVY
VCBOT1QgTlVMTCBERUZBVUxUICcnLAogICAgICAgICAgICBleHBpcmVzX2F0IFRFWFQgTk9UIE5V
TEwgREVGQVVMVCAnJywKICAgICAgICAgICAgc3ViX21vZGUgVEVYVCBOT1QgTlVMTCBERUZBVUxU
ICdjYW1wdXMnIENIRUNLIChzdWJfbW9kZSBJTiAoJ2NhbXB1cycsICdub3JtYWwnKSksCiAgICAg
ICAgICAgIGRpcmVjdF9ydWxlX2dyb3VwcyBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ1siY25fcGFw
ZXJzIiwiZW5fcGFwZXJzIiwiY2FtcHVzX2NvbW1vbiIsImN1c3RvbSJdJywKICAgICAgICAgICAg
YXNzaWduZWRfaXBzIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnW10nLAogICAgICAgICAgICBkb3du
X21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25fbWJwcyA+PSAwKSwK
ICAgICAgICAgICAgdXBfbWJwcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodXBf
bWJwcyA+PSAwKSwKICAgICAgICAgICAgcHJpb3JpdHkgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdz
dGFuZGFyZCcgQ0hFQ0sgKHByaW9yaXR5IElOICgnYWRtaW4nLCAndmlwJywgJ3N0YW5kYXJkJykp
LAogICAgICAgICAgICBjcmVhdGVkX2F0IFRFWFQgTk9UIE5VTEwsCiAgICAgICAgICAgIHVwZGF0
ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAgICAgICAgQ1JFQVRFIFRBQkxFIElGIE5P
VCBFWElTVFMgbWV0YSAoCiAgICAgICAgICAgIGtleSBURVhUIFBSSU1BUlkgS0VZLAogICAgICAg
ICAgICB2YWx1ZSBURVhUIE5PVCBOVUxMCiAgICAgICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUg
SUYgTk9UIEVYSVNUUyBkYWlseV91c2FnZSAoCiAgICAgICAgICAgIGRheSBURVhUIE5PVCBOVUxM
LAogICAgICAgICAgICB1c2VyX2lkIElOVEVHRVIgTk9UIE5VTEwsCiAgICAgICAgICAgIHVwbG9h
ZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodXBsb2FkX2J5dGVzID49
IDApLAogICAgICAgICAgICBkb3dubG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQg
MCBDSEVDSyAoZG93bmxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIFBSSU1BUlkgS0VZIChk
YXksIHVzZXJfaWQpCiAgICAgICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUgSUYgTk9UIEVYSVNU
UyBhZG1pbl9sb2dpbl90b2tlbnMgKAogICAgICAgICAgICB0b2tlbiBURVhUIFBSSU1BUlkgS0VZ
LAogICAgICAgICAgICBleHBpcmVzX2F0IElOVEVHRVIgTk9UIE5VTEwsCiAgICAgICAgICAgIGNy
ZWF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAgICAgICAgQ1JFQVRFIFRBQkxFIElG
IE5PVCBFWElTVFMgYWRtaW5fc2Vzc2lvbnMgKAogICAgICAgICAgICBzZXNzaW9uX2lkIFRFWFQg
UFJJTUFSWSBLRVksCiAgICAgICAgICAgIGV4cGlyZXNfYXQgSU5URUdFUiBOT1QgTlVMTCwKICAg
ICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBOVUxMCiAgICAgICAgKTsKICAgICAgICAiIiIK
ICAgICkKICAgIGNvbHVtbnMgPSB7cm93WzFdIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJQUkFH
TUEgdGFibGVfaW5mbyh1c2VycykiKX0KICAgIGlmICJ0dWljX3BvcnQiIG5vdCBpbiBjb2x1bW5z
OgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFE
RCBDT0xVTU4gdHVpY19wb3J0IElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh0dWlj
X3BvcnQgPj0gMCkiCiAgICAgICAgKQogICAgaWYgImRpc2FibGVkX3JlYXNvbiIgbm90IGluIGNv
bHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNl
cnMgQUREIENPTFVNTiBkaXNhYmxlZF9yZWFzb24gVEVYVCBOT1QgTlVMTCBERUZBVUxUICcnIgog
ICAgICAgICkKICAgIGlmICJub3RlIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIG5vdGUgVEVYVCBO
T1QgTlVMTCBERUZBVUxUICcnIgogICAgICAgICkKICAgIGlmICJleHBpcmVzX2F0IiBub3QgaW4g
Y29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1
c2VycyBBREQgQ09MVU1OIGV4cGlyZXNfYXQgVEVYVCBOT1QgTlVMTCBERUZBVUxUICcnIgogICAg
ICAgICkKICAgIGlmICJzdWJfbW9kZSIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBzdWJfbW9kZSBU
RVhUIE5PVCBOVUxMIERFRkFVTFQgJ2NhbXB1cycgIgogICAgICAgICAgICAiQ0hFQ0sgKHN1Yl9t
b2RlIElOICgnY2FtcHVzJywgJ25vcm1hbCcpKSIKICAgICAgICApCiAgICBpZiAiZGlyZWN0X3J1
bGVfZ3JvdXBzIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
ICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIGRpcmVjdF9ydWxlX2dyb3VwcyBURVhU
IE5PVCBOVUxMICIKICAgICAgICAgICAgZiJERUZBVUxUICd7REVGQVVMVF9VU0VSX0RJUkVDVF9S
VUxFX0dST1VQU19KU09OfSciCiAgICAgICAgKQogICAgICAgIGlmICJkaXJlY3RfcnVsZXNfZW5h
YmxlZCIgaW4gY29sdW1uczoKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAg
ICAgIlVQREFURSB1c2VycyBTRVQgZGlyZWN0X3J1bGVfZ3JvdXBzPSdbXScgV0hFUkUgZGlyZWN0
X3J1bGVzX2VuYWJsZWQ9MCIKICAgICAgICAgICAgKQogICAgaWYgImFzc2lnbmVkX2lwcyIgbm90
IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFC
TEUgdXNlcnMgQUREIENPTFVNTiBhc3NpZ25lZF9pcHMgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdb
XSciCiAgICAgICAgKQogICAgaWYgImRvd25fbWJwcyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAg
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBk
b3duX21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25fbWJwcyA+PSAw
KSIKICAgICAgICApCiAgICBpZiAidXBfbWJwcyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiB1cF9t
YnBzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh1cF9tYnBzID49IDApIgogICAg
ICAgICkKICAgIGlmICJwcmlvcml0eSIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBwcmlvcml0eSBU
RVhUIE5PVCBOVUxMIERFRkFVTFQgJ3N0YW5kYXJkJyAiCiAgICAgICAgICAgICJDSEVDSyAocHJp
b3JpdHkgSU4gKCdhZG1pbicsICd2aXAnLCAnc3RhbmRhcmQnKSkiCiAgICAgICAgKQogICAgICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgcHJpb3JpdHk9J2Fk
bWluJywgZG93bl9tYnBzPTAsIHVwX21icHM9MCwgYXNzaWduZWRfaXBzPSdbXScgV0hFUkUgaXNf
YWRtaW49MSIKICAgICAgICApCiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiVVBE
QVRFIHVzZXJzIFNFVCBwcmlvcml0eT0nc3RhbmRhcmQnIFdIRVJFIGlzX2FkbWluPTAiCiAgICAg
ICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJDUkVBVEUgVU5JUVVFIElOREVYIElGIE5P
VCBFWElTVFMgaWR4X3VzZXJzX3R1aWNfcG9ydCAiCiAgICAgICAgIk9OIHVzZXJzKHR1aWNfcG9y
dCkgV0hFUkUgdHVpY19wb3J0ID4gMCIKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAi
SU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAg
ICAgIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cihERUZBVUxUX1NFUlZFUl9NT05USExZX1FV
T1RBKSksCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUg
SU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoQklMTElOR19SRVNF
VF9EQVlfTUVUQV9LRVksIHN0cihERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZKSksCiAgICApCiAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2
YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoQVVUT19ESVNBQkxFX01FVEFfS0VZLCAiMCIp
LAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8g
bWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFPU19FTkFCTEVEX01FVEFf
S0VZLCAiMSIpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdO
T1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFPU19UT1RB
TF9NQlBTX01FVEFfS0VZLCBzdHIoREVGQVVMVF9RT1NfVE9UQUxfTUJQUykpLAogICAgKQogICAg
Y29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFs
dWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFPU19QUk9GSUxFX01FVEFfS0VZLCBERUZBVUxU
X1FPU19QUk9GSUxFKSwKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9S
IElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAgICgKICAg
ICAgICAgICAgRElSRUNUX1JVTEVTX01FVEFfS0VZLAogICAgICAgICAgICBqc29uLmR1bXBzKERF
RkFVTFRfR0xPQkFMX0RJUkVDVF9SVUxFUywgZW5zdXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3Jz
PSgiLCIsICI6IikpLAogICAgICAgICksCiAgICApCiAgICBjeWNsZV9pZCA9IGN1cnJlbnRfYmls
bGluZ19jeWNsZShjb25uKQogICAgZXhpc3RpbmdfY3ljbGUgPSBjb25uLmV4ZWN1dGUoCiAgICAg
ICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoVFJBRkZJQ19NT05USF9N
RVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIGlmIGV4aXN0aW5nX2N5Y2xlIGlzIE5vbmU6
CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXks
dmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgICAgIChUUkFGRklDX01PTlRIX01FVEFfS0VZ
LCBjeWNsZV9pZCksCiAgICAgICAgKQogICAgZWxpZiBMRUdBQ1lfTU9OVEhfUkUuZnVsbG1hdGNo
KGV4aXN0aW5nX2N5Y2xlWyJ2YWx1ZSJdKToKICAgICAgICAjIFNtb290aCBtaWdyYXRpb24gZnJv
bSBsZWdhY3kgWVlZWS1NTSB0byBZWVlZLU1NLUREIHdpdGhvdXQgemVyb2luZyB1c2FnZS4KICAg
ICAgICBpZiBleGlzdGluZ19jeWNsZVsidmFsdWUiXSBpbiB7bm93X2NuKCkuc3RyZnRpbWUoIiVZ
LSVtIiksIGN5Y2xlX2lkWzo3XX06CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAg
ICAgICAgICJVUERBVEUgbWV0YSBTRVQgdmFsdWU9PyBXSEVSRSBrZXk9PyIsCiAgICAgICAgICAg
ICAgICAoY3ljbGVfaWQsIFRSQUZGSUNfTU9OVEhfTUVUQV9LRVkpLAogICAgICAgICAgICApCiAg
ICBjb25uLmNvbW1pdCgpCiAgICB0cnk6CiAgICAgICAgb3MuY2htb2QoREJfUEFUSCwgMG82MDAp
CiAgICBleGNlcHQgRmlsZU5vdEZvdW5kRXJyb3I6CiAgICAgICAgcGFzcwogICAgcmV0dXJuIGNv
bm4KCgpkZWYgY29ubmVjdF9yZWFkb25seSgpIC0+IHNxbGl0ZTMuQ29ubmVjdGlvbjoKICAgICIi
Ik9wZW4gU1FMaXRlIGluIHJlYWQtb25seSBtb2RlIChXQUwtc2FmZSwgbmV2ZXIgYWNxdWlyZXMg
YSB3cml0ZSBsb2NrKS4iIiIKICAgIGlmIG5vdCBEQl9QQVRILmV4aXN0cygpOgogICAgICAgIHJh
aXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLmlbDmja7lupPlsJrmnKrliJ3lp4vljJbjgIIiKQog
ICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChmIntEQl9QQVRILnJlc29sdmUoKS5hc191cmkoKX0/
bW9kZT1ybyIsIHVyaT1UcnVlLCB0aW1lb3V0PTEwKQogICAgY29ubi5yb3dfZmFjdG9yeSA9IHNx
bGl0ZTMuUm93CiAgICByZXR1cm4gY29ubgoKCkBjb250ZXh0bGliLmNvbnRleHRtYW5hZ2VyCmRl
ZiBwcm9jZXNzX2xvY2soKToKICAgIFdPUktfRElSLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rf
b2s9VHJ1ZSkKICAgIGxvY2tfcGF0aCA9IFdPUktfRElSIC8gInNiLXVzZXIubG9jayIKICAgIHdp
dGggbG9ja19wYXRoLm9wZW4oImErIiwgZW5jb2Rpbmc9InV0Zi04IikgYXMgbG9ja19maWxlOgog
ICAgICAgIG9zLmNobW9kKGxvY2tfcGF0aCwgMG82MDApCiAgICAgICAgaWYgZmNudGwgaXMgbm90
IE5vbmU6CiAgICAgICAgICAgIGZjbnRsLmZsb2NrKGxvY2tfZmlsZS5maWxlbm8oKSwgZmNudGwu
TE9DS19FWCkKICAgICAgICB5aWVsZAoKCmRlZiBwYXJzZV9xdW90YV9nYih2YWx1ZTogc3RyKSAt
PiBpbnQ6CiAgICB0cnk6CiAgICAgICAgYW1vdW50ID0gZGVjaW1hbC5EZWNpbWFsKHZhbHVlKQog
ICAgZXhjZXB0IGRlY2ltYWwuSW52YWxpZE9wZXJhdGlvbiBhcyBleGM6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLmtYHph4/pop3luqblv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0Lv
vJswIOihqOekuuS4jemZkOmHj+OAgiIpIGZyb20gZXhjCiAgICBpZiBub3QgYW1vdW50LmlzX2Zp
bml0ZSgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5rWB6YeP6aKd5bqm5b+F6aG75piv
5pyJ6ZmQ5pWw5a2X77yM5Y2V5L2N5Li6IEdC77ybMCDooajnpLrkuI3pmZDph4/jgIIiKQogICAg
aWYgYW1vdW50IDwgMDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIua1gemHj+mineW6puS4
jeiDveWwj+S6jiAw44CCIikKICAgIHF1b3RhX2J5dGVzID0gaW50KGFtb3VudCAqIEdJQikKICAg
IGlmIHF1b3RhX2J5dGVzID4gMiAqKiA2MyAtIDE6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCLmtYHph4/pop3luqbov4flpKfjgIIiKQogICAgcmV0dXJuIHF1b3RhX2J5dGVzCgoKZGVmIHBh
cnNlX3NlcnZlcl9xdW90YV90Yih2YWx1ZTogc3RyKSAtPiBpbnQ6CiAgICB0cnk6CiAgICAgICAg
YW1vdW50ID0gZGVjaW1hbC5EZWNpbWFsKHZhbHVlKQogICAgZXhjZXB0IGRlY2ltYWwuSW52YWxp
ZE9wZXJhdGlvbiBhcyBleGM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnI3liqHlmajm
nIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogVELjgIIiKSBmcm9tIGV4YwogICAg
aWYgbm90IGFtb3VudC5pc19maW5pdGUoKSBvciBhbW91bnQgPD0gMDoKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoIuacjeWKoeWZqOaciOa1gemHj+W/hemhu+aYr+Wkp+S6jiAwIOeahOaciemZ
kOaVsOWtl++8jOWNleS9jeS4uiBUQuOAgiIpCiAgICBxdW90YV9ieXRlcyA9IGludChhbW91bnQg
KiBUSUIpCiAgICBpZiBxdW90YV9ieXRlcyA+IDIgKiogNjMgLSAxOgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ6L+H5aSn44CCIikKICAgIHJldHVy
biBxdW90YV9ieXRlcwoKCmRlZiBmbXRfZ2IodmFsdWU6IGludCkgLT4gc3RyOgogICAgcmV0dXJu
IGYie3ZhbHVlIC8gR0lCOi4yZn0gR0IiCgoKZGVmIGZtdF90cmFmZmljKHZhbHVlOiBpbnQpIC0+
IHN0cjoKICAgIGlmIHZhbHVlID49IFRJQjoKICAgICAgICByZXR1cm4gZiJ7dmFsdWUgLyBUSUI6
LjJmfSBUQiIKICAgIHJldHVybiBmbXRfZ2IodmFsdWUpCgoKZGVmIG5vd19jbigpIC0+IGR0LmRh
dGV0aW1lOgogICAgcmV0dXJuIGR0LmRhdGV0aW1lLm5vdyhUWl9DTikKCgpkZWYgdG9kYXlfY25f
c3RyKCkgLT4gc3RyOgogICAgcmV0dXJuIG5vd19jbigpLnN0cmZ0aW1lKCIlWS0lbS0lZCIpCgoK
ZGVmIHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KHZhbHVlOiBvYmplY3QpIC0+IGludDoKICAgIGlm
IGlzaW5zdGFuY2UodmFsdWUsIGJvb2wpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6LSm
5Y2V6YeN572u5pel5b+F6aG75pivIDEg5YiwIDMxIOS5i+mXtOeahOaVtOaVsOOAgiIpCiAgICBp
ZiBpc2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAgICAgIGRheSA9IHZhbHVlCiAgICBlbGlmIGlz
aW5zdGFuY2UodmFsdWUsIHN0cikgYW5kIHZhbHVlLnN0cmlwKCkuaXNkaWdpdCgpOgogICAgICAg
IGRheSA9IGludCh2YWx1ZS5zdHJpcCgpKQogICAgZWxzZToKICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoIui0puWNlemHjee9ruaXpeW/hemhu+aYryAxIOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDj
gIIiKQogICAgaWYgbm90IDEgPD0gZGF5IDw9IDMxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5YiwIDMxIOS5i+mXtOeahOaVtOaVsOOAgiIp
CiAgICByZXR1cm4gZGF5CgoKZGVmIHBhcnNlX25vdGUodmFsdWU6IG9iamVjdCkgLT4gc3RyOgog
ICAgaWYgdmFsdWUgaXMgTm9uZToKICAgICAgICByZXR1cm4gIiIKICAgIGlmIG5vdCBpc2luc3Rh
bmNlKHZhbHVlLCBzdHIpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5aSH5rOo5b+F6aG7
5piv5a2X56ym5Liy44CCIikKICAgIGNsZWFuZWQgPSB2YWx1ZS5zdHJpcCgpCiAgICBpZiBsZW4o
Y2xlYW5lZCkgPiBNQVhfTk9URV9MRU5HVEg6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi
5aSH5rOo6ZW/5bqm5LiN6IO96LaF6L+HIHtNQVhfTk9URV9MRU5HVEh9IOS4quWtl+espuOAgiIp
CiAgICByZXR1cm4gY2xlYW5lZAoKCmRlZiBwYXJzZV9leHBpcmVzX2F0KHZhbHVlOiBvYmplY3Qp
IC0+IHN0cjoKICAgIGlmIHZhbHVlIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBu
b3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWI
sOacn+aXpeacn+agvOW8j+aXoOaViO+8jOW6lOS4uiBZWVlZLU1NLUREIOaIlueVmeepuuOAgiIp
CiAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQogICAgaWYgbm90IGNsZWFuZWQ6CiAgICAgICAg
cmV0dXJuICIiCiAgICBpZiBub3QgREFURV9SRS5mdWxsbWF0Y2goY2xlYW5lZCk6CiAgICAgICAg
cmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6XmnJ/moLzlvI/ml6DmlYjvvIzlupTkuLogWVlZ
WS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAgdHJ5OgogICAgICAgIGR0LmRhdGUuZnJvbWlzb2Zv
cm1hdChjbGVhbmVkKQogICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel5pyf5LiN5piv5pyJ5pWI55qE5YWs5Y6G5pel5pyf44CC
IikgZnJvbSBleGMKICAgIHJldHVybiBjbGVhbmVkCgoKZGVmIHBhcnNlX3N1Yl9tb2RlKHZhbHVl
OiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIG5vdCBpc2luc3RhbmNlKHZhbHVlLCBzdHIpIG9yIHZh
bHVlIG5vdCBpbiBWQUxJRF9TVUJfTU9ERVM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLo
rqLpmIXmqKHlvI/lj6rog73mmK8gY2FtcHVzIOaIliBub3JtYWzjgIIiKQogICAgcmV0dXJuIHZh
bHVlCgoKZGVmIHBhcnNlX3ByaW9yaXR5KHZhbHVlOiBvYmplY3QsICosIGlzX2FkbWluOiBib29s
ID0gRmFsc2UpIC0+IHN0cjoKICAgIGlmIGlzX2FkbWluOgogICAgICAgIGlmIHZhbHVlIGlzIE5v
bmUgb3IgdmFsdWUgPT0gIiIgb3IgdmFsdWUgPT0gImFkbWluIjoKICAgICAgICAgICAgcmV0dXJu
ICJhZG1pbiIKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIueuoeeQhuWRmOS6q+acieacgOmr
mOS8mOWFiOe6p++8jOS4jeWPl+mZkOmAn+OAgUlQIOWIhumFjeOAgeWIhue6p+aIluWIsOacn+mZ
kOWItuOAgiIpCiAgICBpZiB2YWx1ZSBpcyBOb25lIG9yIHZhbHVlID09ICIiOgogICAgICAgIHJl
dHVybiAic3RhbmRhcmQiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKSBvciB2YWx1
ZSBub3QgaW4gVkFMSURfTk9OX0FETUlOX1BSSU9SSVRJRVM6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLmma7pgJrnlKjmiLfkvJjlhYjnuqflj6rog73mmK8gdmlwIOaIliBzdGFuZGFyZOOA
giIpCiAgICByZXR1cm4gdmFsdWUKCgpkZWYgcGFyc2VfcW9zX3RvdGFsX21icHModmFsdWU6IG9i
amVjdCkgLT4gaW50OgogICAgaWYgaXNpbnN0YW5jZSh2YWx1ZSwgYm9vbCk6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKGYi5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a695Z+65YeG5b+F6aG75piv
IHtNSU5fUU9TX1RPVEFMX01CUFN9IOWIsCB7TUFYX1FPU19UT1RBTF9NQlBTfSDkuYvpl7TnmoTm
lbTmlbDvvIhNYnBz77yJ44CCIikKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGludCk6CiAgICAg
ICAgbWJwcyA9IHZhbHVlCiAgICBlbGlmIGlzaW5zdGFuY2UodmFsdWUsIGZsb2F0KToKICAgICAg
ICBpZiBub3QgdmFsdWUuaXNfaW50ZWdlcigpOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoZiLmnI3liqHlmajlh7rnq5nmgLvluKblrr3ln7rlh4blv4XpobvmmK8ge01JTl9RT1NfVE9U
QUxfTUJQU30g5YiwIHtNQVhfUU9TX1RPVEFMX01CUFN9IOS5i+mXtOeahOaVtOaVsO+8iE1icHPv
vInjgIIiKQogICAgICAgIG1icHMgPSBpbnQodmFsdWUpCiAgICBlbGlmIGlzaW5zdGFuY2UodmFs
dWUsIHN0cikgYW5kIHJlLmZ1bGxtYXRjaChyIlxkKyIsIHZhbHVlLnN0cmlwKCkpOgogICAgICAg
IG1icHMgPSBpbnQodmFsdWUuc3RyaXAoKSkKICAgIGVsc2U6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKGYi5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a695Z+65YeG5b+F6aG75pivIHtNSU5fUU9T
X1RPVEFMX01CUFN9IOWIsCB7TUFYX1FPU19UT1RBTF9NQlBTfSDkuYvpl7TnmoTmlbTmlbDvvIhN
YnBz77yJ44CCIikKICAgIGlmIG5vdCBNSU5fUU9TX1RPVEFMX01CUFMgPD0gbWJwcyA8PSBNQVhf
UU9TX1RPVEFMX01CUFM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5pyN5Yqh5Zmo5Ye6
56uZ5oC75bim5a695Z+65YeG5b+F6aG75pivIHtNSU5fUU9TX1RPVEFMX01CUFN9IOWIsCB7TUFY
X1FPU19UT1RBTF9NQlBTfSDkuYvpl7TnmoTmlbTmlbDvvIhNYnBz77yJ44CCIikKICAgIHJldHVy
biBtYnBzCgoKZGVmIHBhcnNlX3NwZWVkX21icHModmFsdWU6IG9iamVjdCwgbGFiZWw6IHN0ciA9
ICLnvZHpgJ/kuIrpmZAiKSAtPiBpbnQ6CiAgICBpZiB2YWx1ZSBpcyBOb25lIG9yIHZhbHVlID09
ICIiOgogICAgICAgIHJldHVybiAwCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBib29sKToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJ7bGFiZWx95b+F6aG75piv6Z2e6LSf5pW05pWw77yI
TWJwc++8ieOAgiIpCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAgICAgIG1icHMg
PSB2YWx1ZQogICAgZWxpZiBpc2luc3RhbmNlKHZhbHVlLCBmbG9hdCk6CiAgICAgICAgaWYgbm90
IHZhbHVlLmlzX2ludGVnZXIoKToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYie2xh
YmVsfeW/hemhu+aYr+aVtOaVsO+8iE1icHPvvInjgIIiKQogICAgICAgIG1icHMgPSBpbnQodmFs
dWUpCiAgICBlbGlmIGlzaW5zdGFuY2UodmFsdWUsIHN0cik6CiAgICAgICAgY2xlYW5lZCA9IHZh
bHVlLnN0cmlwKCkKICAgICAgICBpZiBub3QgY2xlYW5lZDoKICAgICAgICAgICAgcmV0dXJuIDAK
ICAgICAgICBpZiBub3QgcmUuZnVsbG1hdGNoKHIiXGQrIiwgY2xlYW5lZCk6CiAgICAgICAgICAg
IHJhaXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3lv4XpobvmmK/pnZ7otJ/mlbTmlbDvvIhNYnBz
77yJ44CCIikKICAgICAgICBtYnBzID0gaW50KGNsZWFuZWQpCiAgICBlbHNlOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3lv4XpobvmmK/pnZ7otJ/mlbTmlbDvvIhNYnBz77yJ
44CCIikKICAgIGlmIG1icHMgPCAwIG9yIG1icHMgPiBNQVhfU1BFRURfTUJQUzoKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoZiJ7bGFiZWx96IyD5Zu05b+F6aG75ZyoIDAg5YiwIHtNQVhfU1BF
RURfTUJQU30gTWJwcyDkuYvpl7TjgIIiKQogICAgcmV0dXJuIG1icHMKCgpkZWYgZXh0cmFjdF9w
cm94eV9zZXJ2ZXJfaXAobGluZTogc3RyKSAtPiBzdHIgfCBOb25lOgogICAgbWF0Y2ggPSByZS5z
ZWFyY2gociJzZXJ2ZXI6XHMqKFteLFx9XSspIiwgbGluZSkKICAgIGlmIG5vdCBtYXRjaDoKICAg
ICAgICByZXR1cm4gTm9uZQogICAgcmF3ID0gbWF0Y2guZ3JvdXAoMSkuc3RyaXAoKS5zdHJpcCgi
J1wiIikuc3RyaXAoIltdIikKICAgIHRyeToKICAgICAgICByZXR1cm4gc3RyKGlwYWRkcmVzcy5p
cF9hZGRyZXNzKHJhdykpCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICByZXR1cm4gTm9u
ZQoKCl9hdmFpbGFibGVfaXBzX2NhY2hlOiB0dXBsZVtmbG9hdCwgc3RyLCBsaXN0W2RpY3Rbc3Ry
LCBzdHJdXV0gfCBOb25lID0gTm9uZQoKCmRlZiBhdmFpbGFibGVfc2VydmVyX2lwcygpIC0+IGxp
c3RbZGljdFtzdHIsIHN0cl1dOgogICAgIiIiRGlzY292ZXIgcHVibGljIHNlcnZlciBJUHY0L0lQ
djYgYWRkcmVzc2VzIGZyb20gcHJveHkgdGVtcGxhdGUgYW5kIGxpdmUgTklDcy4iIiIKICAgIGds
b2JhbCBfYXZhaWxhYmxlX2lwc19jYWNoZQogICAgbm93X21vbm8gPSB0aW1lLm1vbm90b25pYygp
CiAgICBjYWNoZV9rZXkgPSBzdHIoU1VCU0NSSUJFX0RJUikKICAgIGlmICgKICAgICAgICBub3Qg
RFJZX1JVTgogICAgICAgIGFuZCBfYXZhaWxhYmxlX2lwc19jYWNoZSBpcyBub3QgTm9uZQogICAg
ICAgIGFuZCBfYXZhaWxhYmxlX2lwc19jYWNoZVsxXSA9PSBjYWNoZV9rZXkKICAgICAgICBhbmQg
KG5vd19tb25vIC0gX2F2YWlsYWJsZV9pcHNfY2FjaGVbMF0pIDwgMTAuMAogICAgKToKICAgICAg
ICByZXR1cm4gY29weS5kZWVwY29weShfYXZhaWxhYmxlX2lwc19jYWNoZVsyXSkKCiAgICBzZWVu
OiBzZXRbc3RyXSA9IHNldCgpCiAgICBpdGVtczogbGlzdFtkaWN0W3N0ciwgc3RyXV0gPSBbXQoK
ICAgIGRlZiBfYWRkKHJhd19pcDogc3RyKSAtPiBOb25lOgogICAgICAgIHRyeToKICAgICAgICAg
ICAgYWRkciA9IGlwYWRkcmVzcy5pcF9hZGRyZXNzKHJhd19pcC5zdHJpcCgiW10gIikpCiAgICAg
ICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIGlmIGFkZHIu
aXNfbG9vcGJhY2sgb3IgYWRkci5pc19saW5rX2xvY2FsIG9yIGFkZHIuaXNfbXVsdGljYXN0IG9y
IGFkZHIuaXNfdW5zcGVjaWZpZWQ6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIG5vcm0gPSBz
dHIoYWRkcikKICAgICAgICBpZiBub3JtIGluIHNlZW46CiAgICAgICAgICAgIHJldHVybgogICAg
ICAgIHNlZW4uYWRkKG5vcm0pCiAgICAgICAgaXRlbXMuYXBwZW5kKHsiaXAiOiBub3JtLCAiZmFt
aWx5IjogImlwdjYiIGlmIGFkZHIudmVyc2lvbiA9PSA2IGVsc2UgImlwdjQifSkKCiAgICB0cnk6
CiAgICAgICAgZm9yIGxpbmUgaW4gYmFzZV9wcm94eV9saW5lcygpOgogICAgICAgICAgICBpcF92
YWwgPSBleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKQogICAgICAgICAgICBpZiBpcF92YWw6
CiAgICAgICAgICAgICAgICBfYWRkKGlwX3ZhbCkKICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3I6CiAg
ICAgICAgcGFzcwoKICAgIGlmIG5vdCBEUllfUlVOIGFuZCBjb21tYW5kX2V4aXN0cygiaXAiKToK
ICAgICAgICByZXMgPSBydW4oWyJpcCIsICItbyIsICJhZGRyIiwgInNob3ciLCAic2NvcGUiLCAi
Z2xvYmFsIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgZm9yIGxpbmUgaW4g
cmVzLnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgICAgIGlmIHJlLnNlYXJjaChyIlxiKD86
dGVudGF0aXZlfGRhZGZhaWxlZClcYiIsIGxpbmUpOgogICAgICAgICAgICAgICAgY29udGludWUK
ICAgICAgICAgICAgbSA9IHJlLnNlYXJjaChyIlxiaW5ldDY/XHMrKFswLTlhLWZBLUY6Ll0rKS9c
ZCsiLCBsaW5lKQogICAgICAgICAgICBpZiBub3QgbToKICAgICAgICAgICAgICAgIGNvbnRpbnVl
CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGFkZHIgPSBpcGFkZHJlc3MuaXBfYWRk
cmVzcyhtLmdyb3VwKDEpKQogICAgICAgICAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGlmIGFkZHIuaXNfcHJpdmF0ZSBvciBub3QgYWRk
ci5pc19nbG9iYWw6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBfYWRkKHN0
cihhZGRyKSkKCiAgICBpZiBub3QgRFJZX1JVTjoKICAgICAgICBfYXZhaWxhYmxlX2lwc19jYWNo
ZSA9IChub3dfbW9ubywgY2FjaGVfa2V5LCBjb3B5LmRlZXBjb3B5KGl0ZW1zKSkKICAgIHJldHVy
biBpdGVtcwoKCmRlZiBwYXJzZV9hc3NpZ25lZF9pcHModmFsdWU6IG9iamVjdCwgKiwgdmFsaWRh
dGVfYXZhaWxhYmxlOiBib29sID0gRmFsc2UpIC0+IGxpc3Rbc3RyXToKICAgIGlmIHZhbHVlIGlz
IE5vbmUgb3IgdmFsdWUgPT0gIiI6CiAgICAgICAgcmV0dXJuIFtdCiAgICByYXdfbGlzdDogb2Jq
ZWN0ID0gdmFsdWUKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIHN0cik6CiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICByYXdfbGlzdCA9IGpzb24ubG9hZHModmFsdWUpCiAgICAgICAgZXhjZXB0IGpz
b24uSlNPTkRlY29kZUVycm9yIGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCJhc3NpZ25lZF9pcHMg5b+F6aG75pivIElQIOWcsOWdgOaVsOe7hOOAgiIpIGZyb20gZXhjCiAg
ICBpZiBub3QgaXNpbnN0YW5jZShyYXdfbGlzdCwgbGlzdCk6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCJhc3NpZ25lZF9pcHMg5b+F6aG75pivIElQIOWcsOWdgOaVsOe7hOOAgiIpCiAgICBu
b3JtYWxpemVkOiBsaXN0W3N0cl0gPSBbXQogICAgc2Vlbjogc2V0W3N0cl0gPSBzZXQoKQogICAg
Zm9yIGl0ZW0gaW4gcmF3X2xpc3Q6CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoaXRlbSwgc3Ry
KToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJhc3NpZ25lZF9pcHMg5Lit55qE5q+P
5LiA6aG56YO95b+F6aG75piv5a2X56ym5Liy5b2i5byP55qEIElQIOWcsOWdgOOAgiIpCiAgICAg
ICAgY2xlYW5lZCA9IGl0ZW0uc3RyaXAoKS5zdHJpcCgiW10iKQogICAgICAgIGlmIG5vdCBjbGVh
bmVkOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHRyeToKICAgICAgICAgICAgaXBfc3Ry
ID0gc3RyKGlwYWRkcmVzcy5pcF9hZGRyZXNzKGNsZWFuZWQpKQogICAgICAgIGV4Y2VwdCBWYWx1
ZUVycm9yIGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE
IElQIOWcsOWdgO+8mntpdGVtfSIpIGZyb20gZXhjCiAgICAgICAgaWYgaXBfc3RyIG5vdCBpbiBz
ZWVuOgogICAgICAgICAgICBzZWVuLmFkZChpcF9zdHIpCiAgICAgICAgICAgIG5vcm1hbGl6ZWQu
YXBwZW5kKGlwX3N0cikKICAgIGlmIHZhbGlkYXRlX2F2YWlsYWJsZSBhbmQgbm9ybWFsaXplZDoK
ICAgICAgICBhdmFpbCA9IHtlbnRyeVsiaXAiXSBmb3IgZW50cnkgaW4gYXZhaWxhYmxlX3NlcnZl
cl9pcHMoKX0KICAgICAgICBpZiBhdmFpbDoKICAgICAgICAgICAgdW5rbm93biA9IFtpcCBmb3Ig
aXAgaW4gbm9ybWFsaXplZCBpZiBpcCBub3QgaW4gYXZhaWxdCiAgICAgICAgICAgIGlmIHVua25v
d246CiAgICAgICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLmiYDpgIkgSVAg5LiN5Zyo
5b2T5YmN5pyN5Yqh5Zmo5Y+v55So5Zyw5Z2A5YiX6KGo5Lit77yaeycsICcuam9pbih1bmtub3du
KX0iKQogICAgcmV0dXJuIG5vcm1hbGl6ZWQKCgpkZWYgcGFyc2VfdXNlcl9hc3NpZ25lZF9pcHMo
cmF3OiBvYmplY3QpIC0+IGxpc3Rbc3RyXToKICAgIHRyeToKICAgICAgICByZXR1cm4gcGFyc2Vf
YXNzaWduZWRfaXBzKHJhdywgdmFsaWRhdGVfYXZhaWxhYmxlPUZhbHNlKQogICAgZXhjZXB0IE1h
bmFnZXJFcnJvcjoKICAgICAgICByZXR1cm4gW10KCgpkZWYgaXNfdXNlcl9leHBpcmVkKHJvdzog
c3FsaXRlMy5Sb3csIHRvZGF5OiBzdHIgfCBOb25lID0gTm9uZSkgLT4gYm9vbDoKICAgIGlmIHJv
d1siaXNfYWRtaW4iXToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGV4cGlyZXNfYXQgPSByb3db
ImV4cGlyZXNfYXQiXQogICAgaWYgbm90IGV4cGlyZXNfYXQ6CiAgICAgICAgcmV0dXJuIEZhbHNl
CiAgICByZWYgPSB0b2RheV9jbl9zdHIoKSBpZiB0b2RheSBpcyBOb25lIGVsc2UgdG9kYXkKICAg
IHJldHVybiByZWYgPiBleHBpcmVzX2F0CgoKZGVmIGV4cGlyZXNfYXRfdW5peF90cyhleHBpcmVz
X2F0OiBzdHIpIC0+IGludCB8IE5vbmU6CiAgICBpZiBub3QgZXhwaXJlc19hdDoKICAgICAgICBy
ZXR1cm4gTm9uZQogICAgZGF0ZV9vYmogPSBkdC5kYXRlLmZyb21pc29mb3JtYXQoZXhwaXJlc19h
dCkKICAgIGVuZF9vZl9kYXkgPSBkdC5kYXRldGltZSgKICAgICAgICBkYXRlX29iai55ZWFyLCBk
YXRlX29iai5tb250aCwgZGF0ZV9vYmouZGF5LCAyMywgNTksIDU5LCB0emluZm89VFpfQ04KICAg
ICkKICAgIHJldHVybiBpbnQoZW5kX29mX2RheS50aW1lc3RhbXAoKSkKCgpkZWYgYmlsbGluZ19j
eWNsZV9zdGFydChyZXNldF9kYXk6IGludCwgdG9kYXk6IGR0LmRhdGUgfCBOb25lID0gTm9uZSkg
LT4gc3RyOgogICAgcmVmID0gbm93X2NuKCkuZGF0ZSgpIGlmIHRvZGF5IGlzIE5vbmUgZWxzZSB0
b2RheQogICAgY2xhbXBlZCA9IG1pbihyZXNldF9kYXksIGNhbGVuZGFyLm1vbnRocmFuZ2UocmVm
LnllYXIsIHJlZi5tb250aClbMV0pCiAgICBpZiByZWYuZGF5ID49IGNsYW1wZWQ6CiAgICAgICAg
cmV0dXJuIGR0LmRhdGUocmVmLnllYXIsIHJlZi5tb250aCwgY2xhbXBlZCkuaXNvZm9ybWF0KCkK
ICAgIGlmIHJlZi5tb250aCA9PSAxOgogICAgICAgIHByZXZfeWVhciwgcHJldl9tb250aCA9IHJl
Zi55ZWFyIC0gMSwgMTIKICAgIGVsc2U6CiAgICAgICAgcHJldl95ZWFyLCBwcmV2X21vbnRoID0g
cmVmLnllYXIsIHJlZi5tb250aCAtIDEKICAgIHByZXZfY2xhbXBlZCA9IG1pbihyZXNldF9kYXks
IGNhbGVuZGFyLm1vbnRocmFuZ2UocHJldl95ZWFyLCBwcmV2X21vbnRoKVsxXSkKICAgIHJldHVy
biBkdC5kYXRlKHByZXZfeWVhciwgcHJldl9tb250aCwgcHJldl9jbGFtcGVkKS5pc29mb3JtYXQo
KQoKCmRlZiBjdXJyZW50X3RyYWZmaWNfbW9udGgocmVzZXRfZGF5OiBpbnQgfCBOb25lID0gTm9u
ZSkgLT4gc3RyOgogICAgZGF5ID0gREVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWSBpZiByZXNldF9k
YXkgaXMgTm9uZSBlbHNlIHJlc2V0X2RheQogICAgcmV0dXJuIGJpbGxpbmdfY3ljbGVfc3RhcnQo
ZGF5KQoKCmRlZiBiaWxsaW5nX3Jlc2V0X2RheShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+
IGludDoKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00g
bWV0YSBXSEVSRSBrZXk9PyIsIChCSUxMSU5HX1JFU0VUX0RBWV9NRVRBX0tFWSwpCiAgICApLmZl
dGNob25lKCkKICAgIHRyeToKICAgICAgICB2YWx1ZSA9IGludChyb3dbInZhbHVlIl0pIGlmIHJv
dyBpcyBub3QgTm9uZSBlbHNlIERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkKICAgIGV4Y2VwdCAo
VHlwZUVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfQklMTElOR19S
RVNFVF9EQVkKICAgIGlmIG5vdCAxIDw9IHZhbHVlIDw9IDMxOgogICAgICAgIHZhbHVlID0gREVG
QVVMVF9CSUxMSU5HX1JFU0VUX0RBWQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIGN1cnJlbnRfYmls
bGluZ19jeWNsZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHN0cjoKICAgIGRheSA9IGJp
bGxpbmdfcmVzZXRfZGF5KGNvbm4pCiAgICBpZiBkYXkgPT0gREVGQVVMVF9CSUxMSU5HX1JFU0VU
X0RBWToKICAgICAgICByZXR1cm4gY3VycmVudF90cmFmZmljX21vbnRoKCkKICAgIHRyeToKICAg
ICAgICByZXR1cm4gY3VycmVudF90cmFmZmljX21vbnRoKGRheSkKICAgIGV4Y2VwdCBUeXBlRXJy
b3I6CiAgICAgICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aCgpCgoKZGVmIHNldF9iaWxs
aW5nX3Jlc2V0X2RheShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGRheTogaW50KSAtPiBOb25l
OgogICAgdmFsaWRfZGF5ID0gcGFyc2VfYmlsbGluZ19yZXNldF9kYXkoZGF5KQogICAgY29ubi5l
eGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8p
ICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVk
LnZhbHVlIiwKICAgICAgICAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksIHN0cih2YWxpZF9k
YXkpKSwKICAgICkKICAgICMgUHJvdGVjdCBjdXJyZW50IG1vbnRoIHVzYWdlIGZyb20gYWNjaWRl
bnRhbCByZXNldCB3aGVuIGNoYW5naW5nIGJpbGxpbmcgZGF5LgogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAg
ICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwK
ICAgICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgYmlsbGluZ19jeWNsZV9zdGFydCh2YWxp
ZF9kYXkpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgYXV0b19kaXNhYmxlX292ZXJf
cXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBib29sOgogICAgcm93ID0gY29ubi5l
eGVjdXRlKAogICAgICAgICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKEFV
VE9fRElTQUJMRV9NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIHJldHVybiByb3cgaXMg
bm90IE5vbmUgYW5kIHJvd1sidmFsdWUiXSA9PSAiMSIKCgpkZWYgc2V0X2F1dG9fZGlzYWJsZV9v
dmVyX3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgZW5hYmxlZDogYm9vbCkgLT4gTm9u
ZToKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUp
IFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2
YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKEFVVE9fRElTQUJMRV9NRVRBX0tFWSwgIjEi
IGlmIGVuYWJsZWQgZWxzZSAiMCIpLAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBxb3Nf
ZW5hYmxlZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGJvb2w6CiAgICByb3cgPSBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAo
UU9TX0VOQUJMRURfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgTm9u
ZToKICAgICAgICByZXR1cm4gVHJ1ZQogICAgcmV0dXJuIHJvd1sidmFsdWUiXSA9PSAiMSIKCgpk
ZWYgc2V0X3Fvc19lbmFibGVkKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgZW5hYmxlZDogYm9v
bCkgLT4gTm9uZToKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShr
ZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBE
QVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFFPU19FTkFCTEVEX01FVEFf
S0VZLCAiMSIgaWYgZW5hYmxlZCBlbHNlICIwIiksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCgoK
ZGVmIHFvc190b3RhbF9tYnBzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAg
cm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJF
IGtleT0/IiwgKFFPU19UT1RBTF9NQlBTX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAg
dHJ5OgogICAgICAgIHZhbHVlID0gaW50KHJvd1sidmFsdWUiXSkgaWYgcm93IGlzIG5vdCBOb25l
IGVsc2UgREVGQVVMVF9RT1NfVE9UQUxfTUJQUwogICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVl
RXJyb3IpOgogICAgICAgIHZhbHVlID0gREVGQVVMVF9RT1NfVE9UQUxfTUJQUwogICAgaWYgbm90
IE1JTl9RT1NfVE9UQUxfTUJQUyA8PSB2YWx1ZSA8PSBNQVhfUU9TX1RPVEFMX01CUFM6CiAgICAg
ICAgdmFsdWUgPSBERUZBVUxUX1FPU19UT1RBTF9NQlBTCiAgICByZXR1cm4gdmFsdWUKCgpkZWYg
c2V0X3Fvc190b3RhbF9tYnBzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgbWJwczogaW50KSAt
PiBOb25lOgogICAgdmFsaWQgPSBwYXJzZV9xb3NfdG90YWxfbWJwcyhtYnBzKQogICAgY29ubi5l
eGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8p
ICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVk
LnZhbHVlIiwKICAgICAgICAoUU9TX1RPVEFMX01CUFNfTUVUQV9LRVksIHN0cih2YWxpZCkpLAog
ICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBwYXJzZV9xb3NfcHJvZmlsZSh2YWx1ZTogb2Jq
ZWN0KSAtPiBzdHI6CiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKSBvciB2YWx1ZSBu
b3QgaW4gUU9TX1BST0ZJTEVTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigicW9zX3Byb2Zp
bGUg5b+F6aG75pivIGJhbGFuY2Vk44CBYWRtaW5fZmlyc3TjgIFkdWFsX2hpZ2gg5oiWIGZhaXLj
gIIiKQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIHFvc193ZWlnaHRzX2Zvcihwcm9maWxlOiBzdHIp
IC0+IGRpY3Rbc3RyLCBpbnRdOgogICAgc3BlYyA9IFFPU19QUk9GSUxFUy5nZXQocHJvZmlsZSwg
UU9TX1BST0ZJTEVTW0RFRkFVTFRfUU9TX1BST0ZJTEVdKQogICAgcmV0dXJuIHsKICAgICAgICAi
YWRtaW4iOiBpbnQoc3BlY1siYWRtaW4iXSksCiAgICAgICAgInZpcCI6IGludChzcGVjWyJ2aXAi
XSksCiAgICAgICAgInN0YW5kYXJkIjogaW50KHNwZWNbInN0YW5kYXJkIl0pLAogICAgfQoKCmRl
ZiBxb3NfcHJvZmlsZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHN0cjoKICAgIHJvdyA9
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9
PyIsIChRT1NfUFJPRklMRV9NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIGlmIHJvdyBp
cyBub3QgTm9uZSBhbmQgcm93WyJ2YWx1ZSJdIGluIFFPU19QUk9GSUxFUzoKICAgICAgICByZXR1
cm4gcm93WyJ2YWx1ZSJdCiAgICByZXR1cm4gREVGQVVMVF9RT1NfUFJPRklMRQoKCmRlZiBzZXRf
cW9zX3Byb2ZpbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBwcm9maWxlOiBzdHIpIC0+IE5v
bmU6CiAgICB2YWxpZCA9IHBhcnNlX3Fvc19wcm9maWxlKHByb2ZpbGUpCiAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgog
ICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFs
dWUiLAogICAgICAgIChRT1NfUFJPRklMRV9NRVRBX0tFWSwgdmFsaWQpLAogICAgKQogICAgY29u
bi5jb21taXQoKQoKCmRlZiBub3JtYWxpemVfZGlyZWN0X2RvbWFpbihyYXc6IG9iamVjdCkgLT4g
c3RyOgogICAgIiIiRXh0cmFjdCBhbmQgbm9ybWFsaXplIGFuIGVUTEQrMSByb290IGRvbWFpbiBm
cm9tIGEgVVJMLCBydWxlIGxpbmUsIG9yIGhvc3QuIiIiCiAgICBpZiBub3QgaXNpbnN0YW5jZShy
YXcsIHN0cik6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLln5/lkI3lv4XpobvmmK/lrZfn
rKbkuLLjgIIiKQogICAgdGV4dCA9IHJhdy5zdHJpcCgpCiAgICBpZiBub3QgdGV4dDoKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfn+WQjeS4jeiDveS4uuepuuOAgiIpCiAgICBpZiB0ZXh0
LnN0YXJ0c3dpdGgoIi0gIik6CiAgICAgICAgdGV4dCA9IHRleHRbMjpdLnN0cmlwKCkKICAgIHVw
cGVyID0gdGV4dC51cHBlcigpCiAgICBpZiB1cHBlci5zdGFydHN3aXRoKCJET01BSU4tU1VGRklY
LCIpIG9yIHVwcGVyLnN0YXJ0c3dpdGgoIkRPTUFJTiwiKToKICAgICAgICBwYXJ0cyA9IHRleHQu
c3BsaXQoIiwiLCAyKQogICAgICAgIHRleHQgPSBwYXJ0c1sxXS5zdHJpcCgpLnN0cmlwKCJcIici
KSBpZiBsZW4ocGFydHMpID49IDIgZWxzZSAiIgogICAgaWYgbm90IHRleHQ6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A77yae3Jhd30iKQogICAg
aWYgIjovLyIgaW4gdGV4dDoKICAgICAgICBwYXJzZWQgPSB1cmxsaWIucGFyc2UudXJsc3BsaXQo
dGV4dCkKICAgIGVsc2U6CiAgICAgICAgcGFyc2VkID0gdXJsbGliLnBhcnNlLnVybHNwbGl0KCJo
dHRwOi8vIiArIHRleHQpCiAgICBob3N0ID0gKHBhcnNlZC5ob3N0bmFtZSBvciAiIikuc3RyaXAo
KS5sb3dlcigpLnJzdHJpcCgiLiIpCiAgICBpZiBub3QgaG9zdCBvciBsZW4oaG9zdCkgPiAyNTMg
b3IgIi4iIG5vdCBpbiBob3N0IG9yICI6IiBpbiBob3N0OgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcihmIuaXoOaViOeahOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGxhYmVscyA9IGhv
c3Quc3BsaXQoIi4iKQogICAgaWYgYW55KG5vdCBET01BSU5fTEFCRUxfUkUuZnVsbG1hdGNoKGxh
YmVsKSBmb3IgbGFiZWwgaW4gbGFiZWxzKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLm
l6DmlYjnmoTln5/lkI3miJbnvZHlnYDvvJp7cmF3fSIpCiAgICBpZiBsYWJlbHNbLTFdLmlzZGln
aXQoKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLku4XmlK/mjIHln5/lkI3vvIzkuI3m
lK/mjIEgSVAg5Zyw5Z2A77yae3Jhd30iKQogICAgaWYgaG9zdCBpbiBNVUxUSV9QQVJUX1BVQkxJ
Q19TVUZGSVhFUzoKICAgICAgICByZXR1cm4gaG9zdAogICAgaWYgbGVuKGxhYmVscykgPj0gMyBh
bmQgIi4iLmpvaW4obGFiZWxzWy0yOl0pIGluIE1VTFRJX1BBUlRfUFVCTElDX1NVRkZJWEVTOgog
ICAgICAgIHJldHVybiAiLiIuam9pbihsYWJlbHNbLTM6XSkKICAgIHJldHVybiAiLiIuam9pbihs
YWJlbHNbLTI6XSkKCgpkZWYgcGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHMocmF3OiBvYmpl
Y3QpIC0+IGxpc3Rbc3RyXToKICAgIGlmIGlzaW5zdGFuY2UocmF3LCBsaXN0KToKICAgICAgICBp
dGVtcyA9IHJhdwogICAgZWxpZiBpc2luc3RhbmNlKHJhdywgc3RyKToKICAgICAgICB0cnk6CiAg
ICAgICAgICAgIHBhcnNlZCA9IGpzb24ubG9hZHMocmF3KQogICAgICAgIGV4Y2VwdCBqc29uLkpT
T05EZWNvZGVFcnJvcjoKICAgICAgICAgICAgcmV0dXJuIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBf
SURTKQogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHBhcnNlZCwgbGlzdCk6CiAgICAgICAgICAg
IHJldHVybiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUykKICAgICAgICBpdGVtcyA9IHBhcnNl
ZAogICAgZWxzZToKICAgICAgICByZXR1cm4gbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9JRFMpCiAg
ICBhbGxvd2VkID0ge2l0ZW0gZm9yIGl0ZW0gaW4gaXRlbXMgaWYgaXNpbnN0YW5jZShpdGVtLCBz
dHIpIGFuZCBpdGVtIGluIERJUkVDVF9SVUxFX0dST1VQX0lEU30KICAgIHJldHVybiBbZ2lkIGZv
ciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTIGlmIGdpZCBpbiBhbGxvd2VkXQoKCmRlZiB2
YWxpZGF0ZV9kaXJlY3RfcnVsZV9ncm91cHNfaW5wdXQoZ3JvdXBzOiBvYmplY3QpIC0+IGxpc3Rb
c3RyXToKICAgIGlmIG5vdCBpc2luc3RhbmNlKGdyb3VwcywgbGlzdCk6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCJncm91cHMg5b+F6aG75piv5YiG57uEIElEIOaVsOe7hOOAgiIpCiAgICBz
ZWVuOiBzZXRbc3RyXSA9IHNldCgpCiAgICBmb3IgaXRlbSBpbiBncm91cHM6CiAgICAgICAgaWYg
bm90IGlzaW5zdGFuY2UoaXRlbSwgc3RyKSBvciBpdGVtIG5vdCBpbiBESVJFQ1RfUlVMRV9HUk9V
UF9JRFM6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaViOeahOebtOi/nuin
hOWImeWIhue7hO+8mntpdGVtfSIpCiAgICAgICAgc2Vlbi5hZGQoaXRlbSkKICAgIHJldHVybiBb
Z2lkIGZvciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTIGlmIGdpZCBpbiBzZWVuXQoKCmRl
ZiBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBk
aWN0W3N0ciwgb2JqZWN0XToKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNU
IHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChESVJFQ1RfUlVMRVNfTUVUQV9LRVksKQog
ICAgKS5mZXRjaG9uZSgpCiAgICByYXc6IGRpY3Rbc3RyLCBvYmplY3RdID0ge30KICAgIGlmIHJv
dyBpcyBub3QgTm9uZToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHBhcnNlZCA9IGpzb24ubG9h
ZHMocm93WyJ2YWx1ZSJdKQogICAgICAgICAgICBpZiBpc2luc3RhbmNlKHBhcnNlZCwgZGljdCk6
CiAgICAgICAgICAgICAgICByYXcgPSBwYXJzZWQKICAgICAgICBleGNlcHQganNvbi5KU09ORGVj
b2RlRXJyb3I6CiAgICAgICAgICAgIHJhdyA9IHt9CiAgICByYXdfZW5hYmxlZCA9IHJhdy5nZXQo
ImVuYWJsZWRfZ3JvdXBzIiwgREVGQVVMVF9HTE9CQUxfRElSRUNUX1JVTEVTWyJlbmFibGVkX2dy
b3VwcyJdKQogICAgaWYgaXNpbnN0YW5jZShyYXdfZW5hYmxlZCwgbGlzdCk6CiAgICAgICAgZW5h
YmxlZF9zZXQgPSB7ZyBmb3IgZyBpbiByYXdfZW5hYmxlZCBpZiBpc2luc3RhbmNlKGcsIHN0cikg
YW5kIGcgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTfQogICAgICAgIGVuYWJsZWRfZ3JvdXBzID0g
W2dpZCBmb3IgZ2lkIGluIERJUkVDVF9SVUxFX0dST1VQX0lEUyBpZiBnaWQgaW4gZW5hYmxlZF9z
ZXRdCiAgICBlbHNlOgogICAgICAgIGVuYWJsZWRfZ3JvdXBzID0gWyJjdXN0b20iXQogICAgcmF3
X2Rpc2FibGVkID0gcmF3LmdldCgiZGlzYWJsZWRfZG9tYWlucyIsIFtdKQogICAgZGlzYWJsZWRf
ZG9tYWluczogbGlzdFtzdHJdID0gW10KICAgIGlmIGlzaW5zdGFuY2UocmF3X2Rpc2FibGVkLCBs
aXN0KToKICAgICAgICBzZWVuX2Rpc2FibGVkOiBzZXRbc3RyXSA9IHNldCgpCiAgICAgICAgZm9y
IGl0ZW0gaW4gcmF3X2Rpc2FibGVkOgogICAgICAgICAgICBpZiBpc2luc3RhbmNlKGl0ZW0sIHN0
cik6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgZG9tID0gbm9ybWFs
aXplX2RpcmVjdF9kb21haW4oaXRlbSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJy
b3I6CiAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIGlmIGRvbSBu
b3QgaW4gc2Vlbl9kaXNhYmxlZDoKICAgICAgICAgICAgICAgICAgICBzZWVuX2Rpc2FibGVkLmFk
ZChkb20pCiAgICAgICAgICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWlucy5hcHBlbmQoZG9tKQog
ICAgICAgIGRpc2FibGVkX2RvbWFpbnMuc29ydCgpCiAgICByYXdfY3VzdG9tID0gcmF3LmdldCgi
Y3VzdG9tX2VudHJpZXMiLCBbXSkKICAgIGN1c3RvbV9lbnRyaWVzOiBsaXN0W2RpY3Rbc3RyLCBv
YmplY3RdXSA9IFtdCiAgICBpZiBpc2luc3RhbmNlKHJhd19jdXN0b20sIGxpc3QpOgogICAgICAg
IHNlZW5fcGFpcnM6IHNldFt0dXBsZVtzdHIsIHN0cl1dID0gc2V0KCkKICAgICAgICBmb3IgZW50
cnkgaW4gcmF3X2N1c3RvbToKICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZW50cnksIGRp
Y3QpOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgZ3JvdXAgPSBlbnRyeS5n
ZXQoImdyb3VwIikKICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZ3JvdXAsIHN0cikgb3Ig
Z3JvdXAgbm90IGluIERJUkVDVF9SVUxFX0dST1VQX0lEUzoKICAgICAgICAgICAgICAgIGNvbnRp
bnVlCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGRvbWFpbiA9IG5vcm1hbGl6ZV9k
aXJlY3RfZG9tYWluKGVudHJ5LmdldCgiZG9tYWluIikpCiAgICAgICAgICAgIGV4Y2VwdCBNYW5h
Z2VyRXJyb3I6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBwYWlyID0gKGdy
b3VwLCBkb21haW4pCiAgICAgICAgICAgIGlmIHBhaXIgaW4gc2Vlbl9wYWlyczoKICAgICAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIHNlZW5fcGFpcnMuYWRkKHBhaXIpCiAgICAgICAg
ICAgIGxhYmVsID0gZW50cnkuZ2V0KCJsYWJlbCIsICIiKQogICAgICAgICAgICBsYWJlbF9zdHIg
PSBsYWJlbC5zdHJpcCgpWzpNQVhfTk9URV9MRU5HVEhdIGlmIGlzaW5zdGFuY2UobGFiZWwsIHN0
cikgZWxzZSAiIgogICAgICAgICAgICBlbmFibGVkX3ZhbCA9IGVudHJ5LmdldCgiZW5hYmxlZCIs
IFRydWUpCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzLmFwcGVuZCh7CiAgICAgICAgICAgICAg
ICAiZ3JvdXAiOiBncm91cCwKICAgICAgICAgICAgICAgICJkb21haW4iOiBkb21haW4sCiAgICAg
ICAgICAgICAgICAibGFiZWwiOiBsYWJlbF9zdHIsCiAgICAgICAgICAgICAgICAiZW5hYmxlZCI6
IGJvb2woZW5hYmxlZF92YWwpLAogICAgICAgICAgICB9KQogICAgcmV0dXJuIHsKICAgICAgICAi
ZW5hYmxlZF9ncm91cHMiOiBlbmFibGVkX2dyb3VwcywKICAgICAgICAiZGlzYWJsZWRfZG9tYWlu
cyI6IGRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgImN1c3RvbV9lbnRyaWVzIjogY3VzdG9tX2Vu
dHJpZXMsCiAgICB9CgoKRElSRUNUX0NIRUNLX01BWF9ET01BSU5TID0gMTUwCgoKZGVmIF9pc19w
dWJsaWNfaXAoaXBfc3RyOiBzdHIpIC0+IGJvb2w6CiAgICB0cnk6CiAgICAgICAgaXBfb2JqID0g
aXBhZGRyZXNzLmlwX2FkZHJlc3MoaXBfc3RyKQogICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAg
ICAgcmV0dXJuIEZhbHNlCiAgICBpZiBpc2luc3RhbmNlKGlwX29iaiwgaXBhZGRyZXNzLklQdjZB
ZGRyZXNzKSBhbmQgaXBfb2JqLmlwdjRfbWFwcGVkIGlzIG5vdCBOb25lOgogICAgICAgIGlwX29i
aiA9IGlwX29iai5pcHY0X21hcHBlZAogICAgcmV0dXJuIGJvb2woCiAgICAgICAgaXBfb2JqLmlz
X2dsb2JhbAogICAgICAgIGFuZCBub3QgKAogICAgICAgICAgICBpcF9vYmouaXNfcHJpdmF0ZQog
ICAgICAgICAgICBvciBpcF9vYmouaXNfbG9vcGJhY2sKICAgICAgICAgICAgb3IgaXBfb2JqLmlz
X2xpbmtfbG9jYWwKICAgICAgICAgICAgb3IgaXBfb2JqLmlzX211bHRpY2FzdAogICAgICAgICAg
ICBvciBpcF9vYmouaXNfcmVzZXJ2ZWQKICAgICAgICAgICAgb3IgaXBfb2JqLmlzX3Vuc3BlY2lm
aWVkCiAgICAgICAgKQogICAgKQoKCmRlZiBfcHJvYmVfaG9zdF90Y3BfdGxzKGhvc3Q6IHN0ciwg
dGltZW91dDogZmxvYXQgPSAyLjUpIC0+IHR1cGxlW2Jvb2wsIGludCB8IE5vbmUsIHN0cl06CiAg
ICB0cnk6CiAgICAgICAgYWRkcl9pbmZvcyA9IHNvY2tldC5nZXRhZGRyaW5mbyhob3N0LCBOb25l
LCBwcm90bz1zb2NrZXQuSVBQUk9UT19UQ1ApCiAgICBleGNlcHQgKHNvY2tldC5nYWllcnJvciwg
T1NFcnJvcik6CiAgICAgICAgcmV0dXJuIEZhbHNlLCBOb25lLCAiRE5TIOino+aekOWksei0pSIK
CiAgICB0YXJnZXRzOiBsaXN0W3R1cGxlW2ludCwgc3RyXV0gPSBbXQogICAgc2Vlbl9pcHM6IHNl
dFtzdHJdID0gc2V0KCkKICAgIGZvciBmYW1pbHksIF9zb2NrdHlwZSwgX3Byb3RvLCBfY2Fub24s
IHNvY2thZGRyIGluIGFkZHJfaW5mb3M6CiAgICAgICAgaXBfc3RyID0gc29ja2FkZHJbMF0KICAg
ICAgICBpZiBpcF9zdHIgaW4gc2Vlbl9pcHM6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAg
c2Vlbl9pcHMuYWRkKGlwX3N0cikKICAgICAgICBpZiBfaXNfcHVibGljX2lwKGlwX3N0cik6CiAg
ICAgICAgICAgIHRhcmdldHMuYXBwZW5kKChmYW1pbHksIGlwX3N0cikpCgogICAgaWYgbm90IHRh
cmdldHM6CiAgICAgICAgcmV0dXJuIEZhbHNlLCBOb25lLCAi5bey5oum5oiq6Z2e5YWs572RIElQ
IgoKICAgIHNzbF9jdHggPSBzc2wuY3JlYXRlX2RlZmF1bHRfY29udGV4dCgpCiAgICBsYXN0X2Vy
ciA9ICLov57mjqXotoXml7bmiJbooqvmi5Lnu50iCiAgICBmb3IgcG9ydCwgdXNlX3RscyBpbiAo
KDQ0MywgVHJ1ZSksICg4MCwgRmFsc2UpKToKICAgICAgICBmb3IgZmFtaWx5LCBpcF9zdHIgaW4g
dGFyZ2V0c1s6Ml06CiAgICAgICAgICAgIHNvY2s6IHNvY2tldC5zb2NrZXQgfCBOb25lID0gTm9u
ZQogICAgICAgICAgICB0MCA9IHRpbWUubW9ub3RvbmljKCkKICAgICAgICAgICAgdHJ5OgogICAg
ICAgICAgICAgICAgc29jayA9IHNvY2tldC5zb2NrZXQoZmFtaWx5LCBzb2NrZXQuU09DS19TVFJF
QU0pCiAgICAgICAgICAgICAgICBzb2NrLnNldHRpbWVvdXQodGltZW91dCkKICAgICAgICAgICAg
ICAgIHNvY2suY29ubmVjdCgoaXBfc3RyLCBwb3J0KSkKICAgICAgICAgICAgICAgIGlmIHVzZV90
bHM6CiAgICAgICAgICAgICAgICAgICAgd2l0aCBzc2xfY3R4LndyYXBfc29ja2V0KHNvY2ssIHNl
cnZlcl9ob3N0bmFtZT1ob3N0KSBhcyB0bHNfc29jazoKICAgICAgICAgICAgICAgICAgICAgICAg
dGxzX3NvY2suZ2V0cGVlcmNlcnQoYmluYXJ5X2Zvcm09VHJ1ZSkKICAgICAgICAgICAgICAgIGVs
YXBzZWRfbXMgPSBtYXgoMSwgaW50KCh0aW1lLm1vbm90b25pYygpIC0gdDApICogMTAwMCkpCiAg
ICAgICAgICAgICAgICByZXR1cm4gVHJ1ZSwgZWxhcHNlZF9tcywgIiIKICAgICAgICAgICAgZXhj
ZXB0IHNzbC5TU0xFcnJvcjoKICAgICAgICAgICAgICAgICMgVExTIHJlYWNoZWQgdGhlIHBlZXIg
c2VydmVyIGV2ZW4gaWYgY2VydCBkaWZmZXJzIG9uIGFwZXggZG9tYWluCiAgICAgICAgICAgICAg
ICBlbGFwc2VkX21zID0gbWF4KDEsIGludCgodGltZS5tb25vdG9uaWMoKSAtIHQwKSAqIDEwMDAp
KQogICAgICAgICAgICAgICAgcmV0dXJuIFRydWUsIGVsYXBzZWRfbXMsICIiCiAgICAgICAgICAg
IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgbGFzdF9lcnIgPSAi6L+e5o6l6LaF5pe2
5oiW6KKr5ouS57udIgogICAgICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICAgICAgaWYgc29j
ayBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAg
ICAgICAgIHNvY2suY2xvc2UoKQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgog
ICAgICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gRmFsc2UsIE5vbmUsIGxhc3Rf
ZXJyCgoKZGVmIGNoZWNrX2RpcmVjdF9kb21haW4oZG9tYWluOiBzdHIsIHRpbWVvdXQ6IGZsb2F0
ID0gMi41KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIG5vcm1hbGl6ZWQgPSBub3JtYWxpemVf
ZGlyZWN0X2RvbWFpbihkb21haW4pCiAgICBpZiBub3JtYWxpemVkIGluIE1VTFRJX1BBUlRfUFVC
TElDX1NVRkZJWEVTOgogICAgICAgIHJldHVybiB7CiAgICAgICAgICAgICJkb21haW4iOiBub3Jt
YWxpemVkLAogICAgICAgICAgICAib2siOiBUcnVlLAogICAgICAgICAgICAibGF0ZW5jeV9tcyI6
IE5vbmUsCiAgICAgICAgICAgICJzdGF0dXMiOiAic3VmZml4IiwKICAgICAgICAgICAgIm1lc3Nh
Z2UiOiAi5YWs5YWx5ZCO57yA6KeE5YiZIiwKICAgICAgICB9CiAgICBvaywgbGF0ZW5jeV9tcywg
ZXJyID0gX3Byb2JlX2hvc3RfdGNwX3Rscyhub3JtYWxpemVkLCB0aW1lb3V0PXRpbWVvdXQpCiAg
ICBpZiBvazoKICAgICAgICByZXR1cm4gewogICAgICAgICAgICAiZG9tYWluIjogbm9ybWFsaXpl
ZCwKICAgICAgICAgICAgIm9rIjogVHJ1ZSwKICAgICAgICAgICAgImxhdGVuY3lfbXMiOiBsYXRl
bmN5X21zLAogICAgICAgICAgICAic3RhdHVzIjogIm9rIiwKICAgICAgICAgICAgIm1lc3NhZ2Ui
OiAiIiwKICAgICAgICB9CiAgICBpZiBub3Qgbm9ybWFsaXplZC5zdGFydHN3aXRoKCJ3d3cuIik6
CiAgICAgICAgb2syLCBsYXRlbmN5MiwgZXJyMiA9IF9wcm9iZV9ob3N0X3RjcF90bHMoZiJ3d3cu
e25vcm1hbGl6ZWR9IiwgdGltZW91dD10aW1lb3V0KQogICAgICAgIGlmIG9rMjoKICAgICAgICAg
ICAgcmV0dXJuIHsKICAgICAgICAgICAgICAgICJkb21haW4iOiBub3JtYWxpemVkLAogICAgICAg
ICAgICAgICAgIm9rIjogVHJ1ZSwKICAgICAgICAgICAgICAgICJsYXRlbmN5X21zIjogbGF0ZW5j
eTIsCiAgICAgICAgICAgICAgICAic3RhdHVzIjogIm9rIiwKICAgICAgICAgICAgICAgICJtZXNz
YWdlIjogIiIsCiAgICAgICAgICAgIH0KICAgICAgICBlcnIgPSBlcnIyIG9yIGVycgogICAgcmV0
dXJuIHsKICAgICAgICAiZG9tYWluIjogbm9ybWFsaXplZCwKICAgICAgICAib2siOiBGYWxzZSwK
ICAgICAgICAibGF0ZW5jeV9tcyI6IE5vbmUsCiAgICAgICAgInN0YXR1cyI6ICJmYWlsIiwKICAg
ICAgICAibWVzc2FnZSI6IGVyciBvciAi5peg5rOV6L+e5o6lIiwKICAgIH0KCgpkZWYgY2hlY2tf
ZGlyZWN0X2RvbWFpbnMoZG9tYWluczogbGlzdFtzdHJdLCB0aW1lb3V0OiBmbG9hdCA9IDIuNSkg
LT4gZGljdFtzdHIsIG9iamVjdF06CiAgICB1bmlxdWVfZG9tYWluczogbGlzdFtzdHJdID0gW10K
ICAgIHNlZW46IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciByYXcgaW4gZG9tYWluczoKICAgICAg
ICBpZiBub3QgaXNpbnN0YW5jZShyYXcsIHN0cikgb3Igbm90IHJhdy5zdHJpcCgpOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIHRyeToKICAgICAgICAgICAgZCA9IG5vcm1hbGl6ZV9kaXJl
Y3RfZG9tYWluKHJhdykKICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAgICBj
b250aW51ZQogICAgICAgIGlmIGQgbm90IGluIHNlZW46CiAgICAgICAgICAgIHNlZW4uYWRkKGQp
CiAgICAgICAgICAgIHVuaXF1ZV9kb21haW5zLmFwcGVuZChkKQogICAgaWYgbm90IHVuaXF1ZV9k
b21haW5zOgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLor7foh7PlsJHmj5Dk
vpvkuIDkuKrlkIjms5Xln5/lkI3jgIIiKQogICAgaWYgbGVuKHVuaXF1ZV9kb21haW5zKSA+IERJ
UkVDVF9DSEVDS19NQVhfRE9NQUlOUzoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAw
LCBmIuWNleasoeacgOWkmuajgOa1iyB7RElSRUNUX0NIRUNLX01BWF9ET01BSU5TfSDkuKrln5/l
kI3jgIIiKQoKICAgIHJlc3VsdHNfbWFwOiBkaWN0W3N0ciwgZGljdFtzdHIsIG9iamVjdF1dID0g
e30KICAgIHdvcmtlcnMgPSBtaW4oMTAsIGxlbih1bmlxdWVfZG9tYWlucykpCiAgICB3aXRoIGNv
bmN1cnJlbnQuZnV0dXJlcy5UaHJlYWRQb29sRXhlY3V0b3IobWF4X3dvcmtlcnM9d29ya2Vycykg
YXMgcG9vbDoKICAgICAgICBmdXR1cmVzID0ge3Bvb2wuc3VibWl0KGNoZWNrX2RpcmVjdF9kb21h
aW4sIGQsIHRpbWVvdXQpOiBkIGZvciBkIGluIHVuaXF1ZV9kb21haW5zfQogICAgICAgIGZvciBm
dXQgaW4gY29uY3VycmVudC5mdXR1cmVzLmFzX2NvbXBsZXRlZChmdXR1cmVzKToKICAgICAgICAg
ICAgZCA9IGZ1dHVyZXNbZnV0XQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICByZXN1
bHRzX21hcFtkXSA9IGZ1dC5yZXN1bHQoKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgog
ICAgICAgICAgICAgICAgcmVzdWx0c19tYXBbZF0gPSB7CiAgICAgICAgICAgICAgICAgICAgImRv
bWFpbiI6IGQsCiAgICAgICAgICAgICAgICAgICAgIm9rIjogRmFsc2UsCiAgICAgICAgICAgICAg
ICAgICAgImxhdGVuY3lfbXMiOiBOb25lLAogICAgICAgICAgICAgICAgICAgICJzdGF0dXMiOiAi
ZmFpbCIsCiAgICAgICAgICAgICAgICAgICAgIm1lc3NhZ2UiOiAi5qOA5rWL5byC5bi4IiwKICAg
ICAgICAgICAgICAgIH0KCiAgICBvcmRlcmVkID0gW3Jlc3VsdHNfbWFwW2RdIGZvciBkIGluIHVu
aXF1ZV9kb21haW5zXQogICAgb2tfY291bnQgPSBzdW0oMSBmb3IgaXRlbSBpbiBvcmRlcmVkIGlm
IGl0ZW1bIm9rIl0pCiAgICBmYWlsX2NvdW50ID0gbGVuKG9yZGVyZWQpIC0gb2tfY291bnQKICAg
IGxhdGVuY2llcyA9IFtpbnQoaXRlbVsibGF0ZW5jeV9tcyJdKSBmb3IgaXRlbSBpbiBvcmRlcmVk
IGlmIGlzaW5zdGFuY2UoaXRlbS5nZXQoImxhdGVuY3lfbXMiKSwgaW50KV0KICAgIGF2Z19sYXRl
bmN5ID0gaW50KHJvdW5kKHN1bShsYXRlbmNpZXMpIC8gbGVuKGxhdGVuY2llcykpKSBpZiBsYXRl
bmNpZXMgZWxzZSBOb25lCiAgICByZXR1cm4gewogICAgICAgICJyZXN1bHRzIjogb3JkZXJlZCwK
ICAgICAgICAic3VtbWFyeSI6IHsKICAgICAgICAgICAgInRvdGFsIjogbGVuKG9yZGVyZWQpLAog
ICAgICAgICAgICAib2siOiBva19jb3VudCwKICAgICAgICAgICAgImZhaWwiOiBmYWlsX2NvdW50
LAogICAgICAgICAgICAiYXZnX2xhdGVuY3lfbXMiOiBhdmdfbGF0ZW5jeSwKICAgICAgICB9LAog
ICAgfQoKCmRlZiBkaXJlY3RfcnVsZXNfYXBpX3BheWxvYWQoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGNmZyA9IGxvYWRfZGlyZWN0X3J1bGVzX2Nv
bmZpZyhjb25uKQogICAgcmV0dXJuIHsKICAgICAgICAicHJlc2V0cyI6IGNvcHkuZGVlcGNvcHko
RElSRUNUX1JVTEVfUFJFU0VUUyksCiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogY2ZnWyJlbmFi
bGVkX2dyb3VwcyJdLAogICAgICAgICJkaXNhYmxlZF9kb21haW5zIjogY2ZnWyJkaXNhYmxlZF9k
b21haW5zIl0sCiAgICAgICAgImN1c3RvbV9lbnRyaWVzIjogY2ZnWyJjdXN0b21fZW50cmllcyJd
LAogICAgICAgICJhbGxfZ3JvdXBzIjogbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9JRFMpLAogICAg
fQoKCmRlZiBzYXZlX2RpcmVjdF9ydWxlc19jb25maWcoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24sIGRhdGE6IGRpY3Rbc3RyLCBvYmplY3RdCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAg
ICBlbmFibGVkX2dyb3VwcyA9IHZhbGlkYXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChkYXRh
LmdldCgiZW5hYmxlZF9ncm91cHMiLCBbXSkpCiAgICByYXdfZGlzYWJsZWQgPSBkYXRhLmdldCgi
ZGlzYWJsZWRfZG9tYWlucyIsIFtdKQogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2Rpc2FibGVk
LCBsaXN0KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImRpc2FibGVkX2RvbWFpbnMg5b+F
6aG75piv5Z+f5ZCN5pWw57uE44CCIikKICAgIGRpc2FibGVkX3NldDogc2V0W3N0cl0gPSBzZXQo
KQogICAgZm9yIGl0ZW0gaW4gcmF3X2Rpc2FibGVkOgogICAgICAgIGRpc2FibGVkX3NldC5hZGQo
bm9ybWFsaXplX2RpcmVjdF9kb21haW4oaXRlbSkpCiAgICBkaXNhYmxlZF9kb21haW5zID0gc29y
dGVkKGRpc2FibGVkX3NldCkKCiAgICByYXdfY3VzdG9tID0gZGF0YS5nZXQoImN1c3RvbV9lbnRy
aWVzIiwgW10pCiAgICBpZiBub3QgaXNpbnN0YW5jZShyYXdfY3VzdG9tLCBsaXN0KToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoImN1c3RvbV9lbnRyaWVzIOW/hemhu+aYr+adoeebruaVsOe7
hOOAgiIpCiAgICBjdXN0b21fZW50cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQog
ICAgc2Vlbl9wYWlyczogc2V0W3R1cGxlW3N0ciwgc3RyXV0gPSBzZXQoKQogICAgZm9yIGVudHJ5
IGluIHJhd19jdXN0b206CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZW50cnksIGRpY3QpOgog
ICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImN1c3RvbV9lbnRyaWVzIOS4reeahOavj+S4
gOmhueW/hemhu+aYr+WvueixoeOAgiIpCiAgICAgICAgZ3JvdXAgPSBlbnRyeS5nZXQoImdyb3Vw
IikKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShncm91cCwgc3RyKSBvciBncm91cCBub3QgaW4g
RElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLm
l6DmlYjnmoTnm7Tov57op4TliJnliIbnu4TvvJp7Z3JvdXB9IikKICAgICAgICBkb21haW4gPSBu
b3JtYWxpemVfZGlyZWN0X2RvbWFpbihlbnRyeS5nZXQoImRvbWFpbiIpKQogICAgICAgIGxhYmVs
ID0gcGFyc2Vfbm90ZShlbnRyeS5nZXQoImxhYmVsIiwgIiIpKQogICAgICAgIGVuYWJsZWRfdmFs
ID0gZW50cnkuZ2V0KCJlbmFibGVkIiwgVHJ1ZSkKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShl
bmFibGVkX3ZhbCwgYm9vbCk6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiY3VzdG9t
X2VudHJpZXNbXS5lbmFibGVkIOW/hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgcGFpciA9
IChncm91cCwgZG9tYWluKQogICAgICAgIGlmIHBhaXIgaW4gc2Vlbl9wYWlyczoKICAgICAgICAg
ICAgY29udGludWUKICAgICAgICBzZWVuX3BhaXJzLmFkZChwYWlyKQogICAgICAgIGN1c3RvbV9l
bnRyaWVzLmFwcGVuZCh7CiAgICAgICAgICAgICJncm91cCI6IGdyb3VwLAogICAgICAgICAgICAi
ZG9tYWluIjogZG9tYWluLAogICAgICAgICAgICAibGFiZWwiOiBsYWJlbCwKICAgICAgICAgICAg
ImVuYWJsZWQiOiBlbmFibGVkX3ZhbCwKICAgICAgICB9KQogICAgbm9ybWFsaXplZCA9IHsKICAg
ICAgICAiZW5hYmxlZF9ncm91cHMiOiBlbmFibGVkX2dyb3VwcywKICAgICAgICAiZGlzYWJsZWRf
ZG9tYWlucyI6IGRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgImN1c3RvbV9lbnRyaWVzIjogY3Vz
dG9tX2VudHJpZXMsCiAgICB9CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRP
IG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkp
IERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgICgKICAgICAgICAg
ICAgRElSRUNUX1JVTEVTX01FVEFfS0VZLAogICAgICAgICAgICBqc29uLmR1bXBzKG5vcm1hbGl6
ZWQsIGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwKICAgICAgICAp
LAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIGRpcmVjdF9ydWxlc19hcGlfcGF5
bG9hZChjb25uKQoKCmRlZiB1c2VyX2VmZmVjdGl2ZV9kaXJlY3RfZG9tYWlucygKICAgIGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwKICAgIHJvdzogc3FsaXRlMy5Sb3csCiAgICBjZmc6IGRpY3Rb
c3RyLCBvYmplY3RdIHwgTm9uZSA9IE5vbmUsCikgLT4gbGlzdFtzdHJdOgogICAgY29uZmlnID0g
bG9hZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4pIGlmIGNmZyBpcyBOb25lIGVsc2UgY2ZnCiAg
ICBnbG9iYWxfZW5hYmxlZCA9IHNldChjb25maWdbImVuYWJsZWRfZ3JvdXBzIl0pCiAgICB1c2Vy
X2dyb3Vwc19yYXcgPSAoCiAgICAgICAgcm93WyJkaXJlY3RfcnVsZV9ncm91cHMiXQogICAgICAg
IGlmICJkaXJlY3RfcnVsZV9ncm91cHMiIGluIHJvdy5rZXlzKCkKICAgICAgICBlbHNlIERFRkFV
TFRfVVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTgogICAgKQogICAgdXNlcl9lbmFibGVkID0g
c2V0KHBhcnNlX3VzZXJfZGlyZWN0X3J1bGVfZ3JvdXBzKHVzZXJfZ3JvdXBzX3JhdykpCiAgICBh
Y3RpdmVfZ3JvdXBzID0gZ2xvYmFsX2VuYWJsZWQgJiB1c2VyX2VuYWJsZWQKICAgIGRpc2FibGVk
X2RvbWFpbnMgPSBzZXQoY29uZmlnWyJkaXNhYmxlZF9kb21haW5zIl0pCiAgICBkb21haW5zOiBz
ZXRbc3RyXSA9IHNldCgpCiAgICBmb3IgZ2lkIGluIGFjdGl2ZV9ncm91cHM6CiAgICAgICAgcHJl
c2V0ID0gRElSRUNUX1JVTEVfUFJFU0VUUy5nZXQoZ2lkKQogICAgICAgIGlmIG5vdCBwcmVzZXQ6
CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGl0ZW0gaW4gcHJlc2V0WyJkb21haW5z
Il06CiAgICAgICAgICAgIGRvbSA9IGl0ZW1bImRvbWFpbiJdCiAgICAgICAgICAgIGlmIGRvbSBu
b3QgaW4gZGlzYWJsZWRfZG9tYWluczoKICAgICAgICAgICAgICAgIGRvbWFpbnMuYWRkKGRvbSkK
ICAgIGZvciBlbnRyeSBpbiBjb25maWdbImN1c3RvbV9lbnRyaWVzIl06CiAgICAgICAgaWYgZW50
cnlbImVuYWJsZWQiXSBhbmQgZW50cnlbImdyb3VwIl0gaW4gYWN0aXZlX2dyb3VwczoKICAgICAg
ICAgICAgZG9tYWlucy5hZGQoZW50cnlbImRvbWFpbiJdKQogICAgcmV0dXJuIHNvcnRlZChkb21h
aW5zKQoKCmRlZiByZW5kZXJfdXNlcl9kaXJlY3RfcnVsZXNfeWFtbChjb25uOiBzcWxpdGUzLkNv
bm5lY3Rpb24sIHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAgIGRvbWFpbnMgPSB1c2VyX2Vm
ZmVjdGl2ZV9kaXJlY3RfZG9tYWlucyhjb25uLCByb3cpCiAgICBpZiBub3QgZG9tYWluczoKICAg
ICAgICByZXR1cm4gInBheWxvYWQ6IFtdXG4iCiAgICByZXR1cm4gInBheWxvYWQ6XG4iICsgIlxu
Ii5qb2luKGYiICAtIERPTUFJTi1TVUZGSVgse2R9IiBmb3IgZCBpbiBkb21haW5zKSArICJcbiIK
CgpkZWYgc2VydmVyX21vbnRobHlfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBp
bnQ6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUg
a2V5PT8iLCAoU0VSVkVSX1FVT1RBX01FVEFfS0VZLCkpLmZldGNob25lKCkKICAgIHRyeToKICAg
ICAgICB2YWx1ZSA9IGludChyb3dbInZhbHVlIl0pIGlmIHJvdyBpcyBub3QgTm9uZSBlbHNlIERF
RkFVTFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVy
cm9yKToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAgIGlm
IHZhbHVlIDw9IDAgb3IgdmFsdWUgPiAyICoqIDYzIC0gMToKICAgICAgICB2YWx1ZSA9IERFRkFV
TFRfU0VSVkVSX01PTlRITFlfUVVPVEEKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJU
IElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNU
KGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFNFUlZF
Ul9RVU9UQV9NRVRBX0tFWSwgc3RyKHZhbHVlKSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAg
ICByZXR1cm4gdmFsdWUKCgpkZWYgc2V0X3NlcnZlcl9tb250aGx5X3F1b3RhKGNvbm46IHNxbGl0
ZTMuQ29ubmVjdGlvbiwgcXVvdGFfYnl0ZXM6IGludCkgLT4gTm9uZToKICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAg
ICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1
ZSIsCiAgICAgICAgKFNFUlZFUl9RVU9UQV9NRVRBX0tFWSwgc3RyKHF1b3RhX2J5dGVzKSksCiAg
ICApCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIHN1YnNjcmlwdGlvbl91c2FnZShyb3c6IHNxbGl0
ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50KSAt
PiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHNoYXJlZCA9IGJvb2wocm93WyJpc19hZG1pbiJdKSBv
ciByb3dbInF1b3RhX2J5dGVzIl0gPT0gMAogICAgaWYgc2hhcmVkOgogICAgICAgIHVwbG9hZCA9
IHN1bShpdGVtWyJ1cGxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgICAgICBk
b3dubG9hZCA9IHN1bShpdGVtWyJkb3dubG9hZF9ieXRlcyJdIGZvciBpdGVtIGluIGV2ZXJ5b25l
KQogICAgICAgIHRvdGFsID0gc2VydmVyX3F1b3RhCiAgICBlbHNlOgogICAgICAgIHVwbG9hZCA9
IHJvd1sidXBsb2FkX2J5dGVzIl0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxvYWRfYnl0
ZXMiXQogICAgICAgIHRvdGFsID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICB1c2VkID0gdXBsb2Fk
ICsgZG93bmxvYWQKICAgIHJldHVybiB7CiAgICAgICAgInVwbG9hZF9ieXRlcyI6IHVwbG9hZCwK
ICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiBkb3dubG9hZCwKICAgICAgICAidXNlZF9ieXRlcyI6
IHVzZWQsCiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInJlbWFpbmluZ19i
eXRlcyI6IG1heCh0b3RhbCAtIHVzZWQsIDApLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6
IHNoYXJlZCwKICAgIH0KCgpkZWYgc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcihyb3c6IHNx
bGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50
KSAtPiBzdHI6CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25lLCBz
ZXJ2ZXJfcXVvdGEpCiAgICBoZWFkZXIgPSAoCiAgICAgICAgZiJ1cGxvYWQ9e3VzYWdlWyd1cGxv
YWRfYnl0ZXMnXX07IGRvd25sb2FkPXt1c2FnZVsnZG93bmxvYWRfYnl0ZXMnXX07ICIKICAgICAg
ICBmInRvdGFsPXt1c2FnZVsndG90YWxfYnl0ZXMnXX0iCiAgICApCiAgICBleHBpcmVfdHMgPSBl
eHBpcmVzX2F0X3VuaXhfdHMocm93WyJleHBpcmVzX2F0Il0pIGlmIG5vdCByb3dbImlzX2FkbWlu
Il0gZWxzZSBOb25lCiAgICBpZiBleHBpcmVfdHMgaXMgbm90IE5vbmU6CiAgICAgICAgaGVhZGVy
ICs9IGYiOyBleHBpcmU9e2V4cGlyZV90c30iCiAgICByZXR1cm4gaGVhZGVyCgoKZGVmIHN1YnNj
cmlwdGlvbl9jb250ZW50X2Rpc3Bvc2l0aW9uKHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAg
ICIiIlJldHVybiBSRkMgNTk4NyBDb250ZW50LURpc3Bvc2l0aW9uIGZpbGVuYW1lIHNvIENsYXNo
IGNsaWVudHMgc2hvdyBjbGVhbiBtb2RlLXNwZWNpZmljIG5hbWVzLiIiIgogICAgc3ViX21vZGUg
PSByb3dbInN1Yl9tb2RlIl0gaWYgInN1Yl9tb2RlIiBpbiByb3cua2V5cygpIGVsc2UgImNhbXB1
cyIKICAgIGlmIHN1Yl9tb2RlID09ICJub3JtYWwiOgogICAgICAgIGFzY2lpX25hbWUgPSAibm9y
bWFsLXByb3h5IgogICAgICAgIHV0ZjhfbmFtZSA9ICLluLjop4Tku6PnkIYiCiAgICBlbHNlOgog
ICAgICAgIGFzY2lpX25hbWUgPSAiY2FtcHVzLWZyZWUiCiAgICAgICAgdXRmOF9uYW1lID0gIuag
oeWbreWFjea1gSIKICAgIGVuY29kZWQgPSB1cmxsaWIucGFyc2UucXVvdGUodXRmOF9uYW1lLCBz
YWZlPSIiKQogICAgcmV0dXJuIGYnYXR0YWNobWVudDsgZmlsZW5hbWU9Inthc2NpaV9uYW1lfSI7
IGZpbGVuYW1lKj1VVEYtOFwnXCd7ZW5jb2RlZH0nCgoKZGVmIHVzYWdlX3N0YXR1cyhyb3c6IHNx
bGl0ZTMuUm93LCAqLCBjb21wYWN0OiBib29sID0gRmFsc2UpIC0+IHN0cjoKICAgIHVzZWQgPSBy
b3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBpZiBub3Qgcm93
WyJlbmFibGVkIl06CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey5YGc55So
IOW3sueUqHtmbXRfZ2IodXNlZCl9IgogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0KICAg
IGlmIHF1b3RhID09IDA6CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey55So
e2ZtdF9nYih1c2VkKX0g5Y+v55So5LiN6ZmQ6YePIgogICAgcmVtYWluaW5nID0gbWF4KHF1b3Rh
IC0gdXNlZCwgMCkKICAgIHByZWZpeCA9ICLimqDvuI/otoXpop0gIiBpZiB1c2VkID49IHF1b3Rh
IGVsc2UgIiIKICAgIGlmIGNvbXBhY3Q6CiAgICAgICAgcmV0dXJuIGYie3ByZWZpeH17cm93Wyd1
c2VybmFtZSddfSDlt7LnlKh7Zm10X2diKHVzZWQpfSDlj6/nlKh7Zm10X2diKHJlbWFpbmluZyl9
IOmZkOminXtmbXRfZ2IocXVvdGEpfSIKICAgIHJldHVybiBmIntwcmVmaXh9e3Jvd1sndXNlcm5h
bWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Ymp5L2Ze2ZtdF9nYihyZW1haW5pbmcpfSDpmZDp
op17Zm10X2diKHF1b3RhKX0iCgoKZGVmIGFjdGl2ZV91c2Vycyhjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24pIC0+IGxpc3Rbc3FsaXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgiU0VM
RUNUICogRlJPTSB1c2VycyBXSEVSRSBlbmFibGVkPTEgT1JERVIgQlkgaWQiKS5mZXRjaGFsbCgp
CgoKZGVmIGFsbF91c2Vycyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGxpc3Rbc3FsaXRl
My5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBPUkRF
UiBCWSBpZCIpLmZldGNoYWxsKCkKCgpkZWYgZmluZF9iYXNlX2h5Ml9jb25maWcoKSAtPiB0dXBs
ZVtQYXRoLCBkaWN0XToKICAgIHByZWZlcnJlZCA9IENPTkZfRElSIC8gIjEyX2h5c3RlcmlhMl9p
bmJvdW5kcy5qc29uIgogICAgY2FuZGlkYXRlcyA9IFtwcmVmZXJyZWRdIGlmIHByZWZlcnJlZC5l
eGlzdHMoKSBlbHNlIFtdCiAgICBjYW5kaWRhdGVzLmV4dGVuZCgKICAgICAgICBwIGZvciBwIGlu
IHNvcnRlZChDT05GX0RJUi5nbG9iKCIqaHlzdGVyaWEyX2luYm91bmRzLmpzb24iKSkKICAgICAg
ICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90IHAubmFtZS5zdGFydHN3aXRoKCIzMF9zYnVzZXJf
IikKICAgICkKICAgIGZvciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAgICAgICAgdHJ5OgogICAgICAg
ICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkK
ICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtdKVswXQogICAgICAg
ICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIpID09ICJoeXN0ZXJpYTIiOgogICAgICAgICAgICAg
ICAgcmV0dXJuIHBhdGgsIGluYm91bmQKICAgICAgICBleGNlcHQgKE9TRXJyb3IsIGpzb24uSlNP
TkRlY29kZUVycm9yLCBJbmRleEVycm9yLCBUeXBlRXJyb3IpOgogICAgICAgICAgICBjb250aW51
ZQogICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLDln7rnoYAgSHlzdGVyaWEyIOWFpeer
memFjee9ru+8jOivt+WFiOeUqOS4u+iEmuacrOWuieijhSBIeXN0ZXJpYTLjgIIiKQoKCmRlZiBm
aW5kX2Jhc2VfdHVpY19jb25maWcoKSAtPiB0dXBsZVtQYXRoLCBkaWN0XSB8IE5vbmU6CiAgICBw
cmVmZXJyZWQgPSBDT05GX0RJUiAvICIxM190dWljX2luYm91bmRzLmpzb24iCiAgICBjYW5kaWRh
dGVzID0gW3ByZWZlcnJlZF0gaWYgcHJlZmVycmVkLmV4aXN0cygpIGVsc2UgW10KICAgIGNhbmRp
ZGF0ZXMuZXh0ZW5kKAogICAgICAgIHAgZm9yIHAgaW4gc29ydGVkKENPTkZfRElSLmdsb2IoIip0
dWljX2luYm91bmRzLmpzb24iKSkKICAgICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90IHAu
bmFtZS5zdGFydHN3aXRoKCIzMV9zYnVzZXJfIikKICAgICkKICAgIGZvciBwYXRoIGluIGNhbmRp
ZGF0ZXM6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJl
YWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEuZ2V0
KCJpbmJvdW5kcyIsIFtdKVswXQogICAgICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIpID09
ICJ0dWljIjoKICAgICAgICAgICAgICAgIHJldHVybiBwYXRoLCBpbmJvdW5kCiAgICAgICAgZXhj
ZXB0IChPU0Vycm9yLCBqc29uLkpTT05EZWNvZGVFcnJvciwgSW5kZXhFcnJvciwgVHlwZUVycm9y
KToKICAgICAgICAgICAgY29udGludWUKICAgIHJldHVybiBOb25lCgoKZGVmIGJhc2VfcHJveHlf
bGluZXMoKSAtPiBsaXN0W3N0cl06CiAgICBwYXRoID0gU1VCU0NSSUJFX0RJUiAvICJwcm94aWVz
IgogICAgaWYgbm90IHBhdGguZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLm
nKrmib7liLAgc3Vic2NyaWJlL3Byb3hpZXPvvIzor7flhYjlkK/nlKjorqLpmIXlubbnlJ/miJDo
ioLngrnkv6Hmga/jgIIiKQogICAgcmVzdWx0ID0gWwogICAgICAgIGxpbmUgZm9yIGxpbmUgaW4g
cGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04Iikuc3BsaXRsaW5lcygpCiAgICAgICAgaWYg
KCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgb3IgInR5cGU6IHR1aWMiIGluIGxpbmUpCiAgICAg
ICAgYW5kIGxpbmUubHN0cmlwKCkuc3RhcnRzd2l0aCgiLSIpCiAgICBdCiAgICBpZiBub3QgYW55
KCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgZm9yIGxpbmUgaW4gcmVzdWx0KToKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoIuWfuuehgOiuoumYheS4reayoeaciSBIeXN0ZXJpYTIg6IqC54K5
44CCIikKICAgIGlmIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lIGFuZCBub3Qg
YW55KCJ0eXBlOiB0dWljIiBpbiBsaW5lIGZvciBsaW5lIGluIHJlc3VsdCk6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKCLlt7Llronoo4UgVFVJQ++8jOS9huWfuuehgOiuoumYheS4reayoeac
iSBUVUlDIOiKgueCueOAgiIpCgogICAgIyBDbGFzaCDkvJrpu5jorqTpgInkuK0gc2VsZWN0IOe7
hOmHjOeahOesrOS4gOS4quiKgueCueOAguaXoOiuuuWuieijheaXtue9keWNoeWcsOWdgOeahAog
ICAgIyDljp/lp4vpobrluo/lpoLkvZXvvIzpg73miorlj4zljY/orq7nmoQgSVB2NiDoioLngrnm
lL7lnKggSVB2NCDoioLngrnliY3pnaLvvJvlkIzkuIAKICAgICMg5Zyw5Z2A5peP5YaF5LuN5L+d
5oyBIEh5c3RlcmlhMi9UVUlDIOWSjOWQhOWcsOWdgOWOn+acieeahOeos+WumumhuuW6j+OAggog
ICAgZGVmIGlzX2lwdjZfcHJveHkobGluZTogc3RyKSAtPiBib29sOgogICAgICAgIG1hdGNoID0g
cmUuc2VhcmNoKHIiKD86XnwsXHMqKXNlcnZlcjpccyooXCJbXlwiXSpcInwnW14nXSonfFteLH1c
c10rKSIsIGxpbmUpCiAgICAgICAgaWYgbWF0Y2ggaXMgTm9uZToKICAgICAgICAgICAgcmV0dXJu
IEZhbHNlCiAgICAgICAgc2VydmVyID0gbWF0Y2guZ3JvdXAoMSkuc3RyaXAoIlwiJ1tdIikKICAg
ICAgICByZXR1cm4gIjoiIGluIHNlcnZlcgoKICAgIHJldHVybiAoCiAgICAgICAgW2xpbmUgZm9y
IGxpbmUgaW4gcmVzdWx0IGlmIGlzX2lwdjZfcHJveHkobGluZSldCiAgICAgICAgKyBbbGluZSBm
b3IgbGluZSBpbiByZXN1bHQgaWYgbm90IGlzX2lwdjZfcHJveHkobGluZSldCiAgICApCgoKZGVm
IGJhc2VfaHkyX3Byb3h5X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgogICAgcmV0dXJuIFtsaW5lIGZv
ciBsaW5lIGluIGJhc2VfcHJveHlfbGluZXMoKSBpZiAidHlwZTogaHlzdGVyaWEyIiBpbiBsaW5l
XQoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91cmxfc3RhdGVfcGF0aCgpIC0+IFBhdGg6CiAgICAi
IiJSZXR1cm4gdGhlIHJvb3Qtb25seSBzdGF0ZSBmaWxlIHdyaXR0ZW4gYnkgdGhlIGluc3RhbGxl
ci4KCiAgICBTdHJpY3QgbXVsdGktdXNlciBpbnN0YWxsYXRpb25zIGludGVudGlvbmFsbHkgaGF2
ZSBubyBwdWJsaWMgc3Vic2NyaXB0aW9uCiAgICBVUkwsIHNvIHRoZSBtYW5hZ2VyIG11c3Qgbm90
IHRyeSB0byByZWNvbnN0cnVjdCBpdHMgb3duIGFkZHJlc3MgZnJvbSBhbgogICAgZXh0ZXJuYWxs
eSByZWFjaGFibGUgc3Vic2NyaXB0aW9uIHBhdGguCiAgICAiIiIKICAgIHJldHVybiBVU0VSU19E
SVIgLyAic3Vic2NyaXB0aW9uLWJhc2UtdXJsIgoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91cmwo
KSAtPiBzdHI6CiAgICBzdGF0ZV9wYXRoID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsX3N0YXRlX3Bh
dGgoKQogICAgaWYgc3RhdGVfcGF0aC5leGlzdHMoKToKICAgICAgICB2YWx1ZSA9IHN0YXRlX3Bh
dGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVycm9ycz0ic3RyaWN0Iikuc3RyaXAoKS5y
c3RyaXAoIi8iKQogICAgICAgIGlmIHJlLmZ1bGxtYXRjaChyImh0dHBzPzovLyg/OlxbW15dL1xz
XStcXXxbQS1aYS16MC05Li1dKykoPzo6WzAtOV17MSw1fSk/IiwgdmFsdWUpOgogICAgICAgICAg
ICByZXR1cm4gdmFsdWUKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLorqLpmIXmnI3liqHl
majlnLDlnYDnirbmgIHmlofku7bml6DmlYjvvJp7c3RhdGVfcGF0aH0iKQoKICAgICMgQ29tcGF0
aWJpbGl0eSB3aXRoIGluc3RhbGxhdGlvbnMgY3JlYXRlZCBiZWZvcmUgc3RyaWN0IG11bHRpLXVz
ZXIgbW9kZS4KICAgIHNvdXJjZXMgPSBbV09SS19ESVIgLyAibGlzdCIsIFNVQlNDUklCRV9ESVIg
LyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBTVUJTQ1JJQkVfRElSIC8gImNsYXNoIl0KICAgIHBhdHRl
cm5zID0gWwogICAgICAgIHJlLmNvbXBpbGUociIoaHR0cHM/Oi8vKD86XFtbXl1dK1xdfFteL1xz
XSs/KSg/OjpcZCspPykvW14vXHNdKy9jbGFzaC1jYW1wdXMtZnJlZSIpLAogICAgICAgIHJlLmNv
bXBpbGUociJ1cmw6XHMqKGh0dHBzPzovLyg/OlxbW15dXStcXXxbXi9cc10rPykoPzo6XGQrKT8p
L1teL1xzXSsvcHJveGllcyIpLAogICAgXQogICAgZm9yIHBhdGggaW4gc291cmNlczoKICAgICAg
ICBpZiBub3QgcGF0aC5leGlzdHMoKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICB0ZXh0
ID0gQU5TSV9SRS5zdWIoIiIsIHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVycm9y
cz0iaWdub3JlIikpCiAgICAgICAgZm9yIHBhdHRlcm4gaW4gcGF0dGVybnM6CiAgICAgICAgICAg
IG1hdGNoID0gcGF0dGVybi5zZWFyY2godGV4dCkKICAgICAgICAgICAgaWYgbWF0Y2g6CiAgICAg
ICAgICAgICAgICByZXR1cm4gbWF0Y2guZ3JvdXAoMSkucnN0cmlwKCIvIikKICAgIHJhaXNlIE1h
bmFnZXJFcnJvcigi5peg5rOV5LuO546w5pyJ6K6i6ZiF5paH5Lu256Gu5a6a6K6i6ZiF5pyN5Yqh
5Zmo5Zyw5Z2A44CC6K+35YWI6L+Q6KGM5Li76ISa5pys5p+l55yL6IqC54K55L+h5oGv44CCIikK
CgpkZWYgYXRvbWljX3dyaXRlKHBhdGg6IFBhdGgsIGNvbnRlbnQ6IHN0ciwgbW9kZTogaW50ID0g
MG82MDApIC0+IE5vbmU6CiAgICBwYXRoLnBhcmVudC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0
X29rPVRydWUpCiAgICB0ZW1wID0gcGF0aC53aXRoX25hbWUoZiIue3BhdGgubmFtZX0ue29zLmdl
dHBpZCgpfS50bXAiKQogICAgdGVtcC53cml0ZV90ZXh0KGNvbnRlbnQsIGVuY29kaW5nPSJ1dGYt
OCIpCiAgICBvcy5jaG1vZCh0ZW1wLCBtb2RlKQogICAgb3MucmVwbGFjZSh0ZW1wLCBwYXRoKQoK
CmRlZiB5YW1sX3F1b3RlKHZhbHVlOiBzdHIpIC0+IHN0cjoKICAgIHJldHVybiBqc29uLmR1bXBz
KHZhbHVlLCBlbnN1cmVfYXNjaWk9RmFsc2UpCgoKZGVmIHR1aWNfdXVpZChyb3c6IHNxbGl0ZTMu
Um93KSAtPiBzdHI6CiAgICAiIiJEZXJpdmUgYSBzdGFibGUgbm9uLXNlY3JldCBUVUlDIFVVSUQg
ZnJvbSB0aGUgcm90YXRhYmxlIHVzZXIgcGFzc3dvcmQuIiIiCiAgICByZXR1cm4gc3RyKHV1aWQu
dXVpZDUodXVpZC5OQU1FU1BBQ0VfVVJMLCBmInNiLXVzZXItdHVpYzp7cm93WydwYXNzd29yZCdd
fSIpKQoKCmRlZiBjdXN0b21pemVfcHJveHlfbGluZShsaW5lOiBzdHIsIHJvdzogc3FsaXRlMy5S
b3csIG5hbWU6IHN0cikgLT4gc3RyOgogICAgdXBkYXRlZCA9IHJlLnN1YihyJ25hbWU6XHMqIlte
Il0qIicsIGYibmFtZToge3lhbWxfcXVvdGUobmFtZSl9IiwgbGluZSwgY291bnQ9MSkKICAgIGlm
ICJ0eXBlOiB0dWljIiBpbiBsaW5lOgogICAgICAgIGlmIG5vdCByb3dbInR1aWNfcG9ydCJdOgog
ICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLcge3Jvd1sndXNlcm5hbWUnXX0g
5bCa5pyq5YiG6YWNIFRVSUMg56uv5Y+j44CCIikKICAgICAgICB1cGRhdGVkID0gcmUuc3ViKHIi
cG9ydDpccypbMC05XSsiLCBmInBvcnQ6IHtyb3dbJ3R1aWNfcG9ydCddfSIsIHVwZGF0ZWQsIGNv
dW50PTEpCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInV1aWQ6XHMqW14sfV0rIiwgZiJ1dWlk
OiB7eWFtbF9xdW90ZSh0dWljX3V1aWQocm93KSl9IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIGVs
c2U6CiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInBvcnQ6XHMqWzAtOV0rIiwgZiJwb3J0OiB7
cm93Wydwb3J0J119IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgICAgICBpZiBub3Qgcm93WyJpc19h
ZG1pbiJdOgogICAgICAgICAgICB1c2VyX3VwID0gaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBf
bWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDAKICAgICAgICAgICAgdXNlcl9kb3duID0gaW50KHJv
d1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGluIHJvdy5rZXlzKCkgZWxzZSAwCiAgICAg
ICAgICAgIGlmIHVzZXJfdXAgPiAwOgogICAgICAgICAgICAgICAgdXBkYXRlZCwgdXBfbiA9IHJl
LnN1Ym4oCiAgICAgICAgICAgICAgICAgICAgcid1cDpccyooPzoiW14iXSoifFwnW15cJ10qXCd8
W14sfV0rKScsCiAgICAgICAgICAgICAgICAgICAgZid1cDogInt1c2VyX3VwfSBNYnBzIicsCiAg
ICAgICAgICAgICAgICAgICAgdXBkYXRlZCwKICAgICAgICAgICAgICAgICAgICBjb3VudD0xLAog
ICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgaWYgdXBfbiA9PSAwIGFuZCB1cGRhdGVk
LnJzdHJpcCgpLmVuZHN3aXRoKCJ9Iik6CiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCA9IHJl
LnN1YihyIlx9XHMqJCIsIGYnLCB1cDogInt1c2VyX3VwfSBNYnBzIn19JywgdXBkYXRlZCwgY291
bnQ9MSkKICAgICAgICAgICAgaWYgdXNlcl9kb3duID4gMDoKICAgICAgICAgICAgICAgIHVwZGF0
ZWQsIGRvd25fbiA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICAgICAgcidkb3duOlxzKig/OiJb
XiJdKiJ8XCdbXlwnXSpcJ3xbXix9XSspJywKICAgICAgICAgICAgICAgICAgICBmJ2Rvd246ICJ7
dXNlcl9kb3dufSBNYnBzIicsCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCwKICAgICAgICAg
ICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgaWYg
ZG93bl9uID09IDAgYW5kIHVwZGF0ZWQucnN0cmlwKCkuZW5kc3dpdGgoIn0iKToKICAgICAgICAg
ICAgICAgICAgICB1cGRhdGVkID0gcmUuc3ViKHIiXH1ccyokIiwgZicsIGRvd246ICJ7dXNlcl9k
b3dufSBNYnBzIn19JywgdXBkYXRlZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociJw
YXNzd29yZDpccypbXix9XSsiLCBmInBhc3N3b3JkOiB7eWFtbF9xdW90ZShyb3dbJ3Bhc3N3b3Jk
J10pfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLD9ccypwb3J0
czpccypbXixdKyxccypob3AtaW50ZXJ2YWw6XHMqW14sXSsiLCAiIiwgdXBkYXRlZCwgY291bnQ9
MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociIsXHMqcmVhbG0tb3B0czpccypcey4qXH0oPz1cfSki
LCAiIiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHJldHVybiB1cGRhdGVkCgoKZGVmIF9zeW50aGVz
aXplX3Byb3h5X2xpbmVfZm9yX2lwKHRlbXBsYXRlX2xpbmU6IHN0ciwgaXBfc3RyOiBzdHIpIC0+
IHN0cjoKICAgICIiIkNsb25lIGEgYmFzZSBwcm94eSBsaW5lIGZvciBhbiBhc3NpZ25lZCBOSUMg
SVAgdGhhdCBpc24ndCBsaXN0ZWQgaW4gc3Vic2NyaWJlL3Byb3hpZXMuIiIiCiAgICB1cGRhdGVk
ID0gcmUuc3ViKAogICAgICAgIHIiKHNlcnZlcjpccyopKD86XCJbXlwiXSpcInwnW14nXSonfFte
LH1cc10rKSIsCiAgICAgICAgbGFtYmRhIG06IGYie20uZ3JvdXAoMSl9e2lwX3N0cn0iLAogICAg
ICAgIHRlbXBsYXRlX2xpbmUsCiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIG5hbWVfbWF0Y2gg
PSByZS5zZWFyY2gociduYW1lOlxzKiIoW14iXSopIicsIHVwZGF0ZWQpCiAgICBpZiBuYW1lX21h
dGNoOgogICAgICAgIG9sZF9uYW1lID0gbmFtZV9tYXRjaC5ncm91cCgxKQogICAgICAgIGlmIHJl
LnNlYXJjaChyIlxbW15cXV0rXF0iLCBvbGRfbmFtZSk6CiAgICAgICAgICAgIG5ld19uYW1lID0g
cmUuc3ViKHIiXFtbXlxdXStcXSIsIGYiW3tpcF9zdHJ9XSIsIG9sZF9uYW1lLCBjb3VudD0xKQog
ICAgICAgIGVsc2U6CiAgICAgICAgICAgIG5ld19uYW1lID0gZiJ7b2xkX25hbWV9IFt7aXBfc3Ry
fV0iCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyJ25hbWU6XHMqIlteIl0qIicsIGYibmFtZTog
e3lhbWxfcXVvdGUobmV3X25hbWUpfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICByZXR1cm4gdXBk
YXRlZAoKCmRlZiB1c2VyX3Byb3h5X2xpbmVzKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBs
aXN0W3NxbGl0ZTMuUm93XSkgLT4gbGlzdFtzdHJdOgogICAgYmFzZV9saW5lcyA9IGJhc2VfcHJv
eHlfbGluZXMoKQogICAgYXNzaWduZWRfcmF3ID0gIltdIiBpZiByb3dbImlzX2FkbWluIl0gZWxz
ZSAocm93WyJhc3NpZ25lZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cua2V5cygpIGVs
c2UgIltdIikKICAgIGFzc2lnbmVkX2xpc3QgPSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lwcyhhc3Np
Z25lZF9yYXcpCiAgICBpZiBhc3NpZ25lZF9saXN0OgogICAgICAgIGFzc2lnbmVkX3NldCA9IHNl
dChhc3NpZ25lZF9saXN0KQogICAgICAgIGZpbHRlcmVkID0gW2xpbmUgZm9yIGxpbmUgaW4gYmFz
ZV9saW5lcyBpZiBleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBpbiBhc3NpZ25lZF9zZXRd
CiAgICAgICAgY292ZXJlZF9pcHMgPSB7CiAgICAgICAgICAgIGlwIGZvciBsaW5lIGluIGZpbHRl
cmVkIGZvciBpcCBpbiAoZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGluZSksKSBpZiBpcCBpcyBu
b3QgTm9uZQogICAgICAgIH0KICAgICAgICBtaXNzaW5nX2lwcyA9IFtpcCBmb3IgaXAgaW4gYXNz
aWduZWRfbGlzdCBpZiBpcCBub3QgaW4gY292ZXJlZF9pcHNdCiAgICAgICAgaWYgbWlzc2luZ19p
cHM6CiAgICAgICAgICAgIGh5Ml90cGwgPSBuZXh0KChsaW5lIGZvciBsaW5lIGluIGJhc2VfbGlu
ZXMgaWYgInR5cGU6IGh5c3RlcmlhMiIgaW4gbGluZSksIE5vbmUpCiAgICAgICAgICAgIHR1aWNf
dHBsID0gbmV4dCgobGluZSBmb3IgbGluZSBpbiBiYXNlX2xpbmVzIGlmICJ0eXBlOiB0dWljIiBp
biBsaW5lKSwgTm9uZSkKICAgICAgICAgICAgZm9yIGlwX3N0ciBpbiBtaXNzaW5nX2lwczoKICAg
ICAgICAgICAgICAgIGlmIGh5Ml90cGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAg
ZmlsdGVyZWQuYXBwZW5kKF9zeW50aGVzaXplX3Byb3h5X2xpbmVfZm9yX2lwKGh5Ml90cGwsIGlw
X3N0cikpCiAgICAgICAgICAgICAgICBpZiB0dWljX3RwbCBpcyBub3QgTm9uZToKICAgICAgICAg
ICAgICAgICAgICBmaWx0ZXJlZC5hcHBlbmQoX3N5bnRoZXNpemVfcHJveHlfbGluZV9mb3JfaXAo
dHVpY190cGwsIGlwX3N0cikpCiAgICAgICAgaWYgZmlsdGVyZWQ6CiAgICAgICAgICAgIHY2X2xp
bmVzID0gWwogICAgICAgICAgICAgICAgbGluZSBmb3IgbGluZSBpbiBmaWx0ZXJlZAogICAgICAg
ICAgICAgICAgaWYgKGV4dHJhY3RfcHJveHlfc2VydmVyX2lwKGxpbmUpIG9yICIiKS5maW5kKCI6
IikgIT0gLTEKICAgICAgICAgICAgXQogICAgICAgICAgICB2NF9saW5lcyA9IFsKICAgICAgICAg
ICAgICAgIGxpbmUgZm9yIGxpbmUgaW4gZmlsdGVyZWQKICAgICAgICAgICAgICAgIGlmIChleHRy
YWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBvciAiIikuZmluZCgiOiIpID09IC0xCiAgICAgICAg
ICAgIF0KICAgICAgICAgICAgYmFzZV9saW5lcyA9IHY2X2xpbmVzICsgdjRfbGluZXMKICAgIHJl
c3VsdCA9IFtdCiAgICBmb3IgaW5kZXgsIGxpbmUgaW4gZW51bWVyYXRlKGJhc2VfbGluZXMsIDEp
OgogICAgICAgIG1hdGNoID0gcmUuc2VhcmNoKHInbmFtZTpccyoiKFteIl0qKSInLCBsaW5lKQog
ICAgICAgIHByb3RvY29sID0gIlRVSUMiIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lIGVsc2UgIkh5
c3RlcmlhMiIKICAgICAgICBvcmlnaW5hbF9uYW1lID0gbWF0Y2guZ3JvdXAoMSkgaWYgbWF0Y2gg
ZWxzZSBmIntwcm90b2NvbH0gI3tpbmRleH0iCiAgICAgICAgIyDnnJ/lrp7oioLngrnlj6rkv53n
lZnmraPluLjlkI3np7DjgILmtYHph4/kv6Hmga/ljZXni6zmlL7lhaXkuIDkuKrkuI3lj4LkuI7m
tYvpgJ/miJbliIbmtYHnmoTku6PnkIbnu4TjgIIKICAgICAgICByZXN1bHQuYXBwZW5kKGN1c3Rv
bWl6ZV9wcm94eV9saW5lKGxpbmUsIHJvdywgb3JpZ2luYWxfbmFtZSkpCiAgICByZXR1cm4gcmVz
dWx0CgoKZGVmIHVzYWdlX3Byb3h5X25hbWUocm93OiBzcWxpdGUzLlJvdywgc2VydmVyX3F1b3Rh
OiBpbnQsIHNlcnZlcl9yZW1haW5pbmc6IGludCkgLT4gc3RyOgogICAgIiIiUmV0dXJuIG9uZSBk
aXNwbGF5LW9ubHkgcHJveHkgbmFtZSBmb3Igb25lIHZpc2libGUgdXNlcidzIHVzYWdlLiIiIgog
ICAgcm9sZSA9ICLnrqHnkIblkZgiIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlICLnlKjmiLciCiAg
ICBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMDoKICAgICAgICB1c2VkID0gcm93WyJ1cGxvYWRf
Ynl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgICAgIHN0YXRlID0gIuW3suWBnOeU
qCAiIGlmIG5vdCByb3dbImVuYWJsZWQiXSBlbHNlICIiCiAgICAgICAgcmV0dXJuICgKICAgICAg
ICAgICAgZiLwn5OKIHtyb2xlfSB7cm93Wyd1c2VybmFtZSddfSB7c3RhdGV95bey55Soe2ZtdF90
cmFmZmljKHVzZWQpfSAiCiAgICAgICAgICAgIGYi5YWx5Lqr5Y+v55Soe2ZtdF90cmFmZmljKHNl
cnZlcl9yZW1haW5pbmcpfSDmnIjkuIrpmZB7Zm10X3RyYWZmaWMoc2VydmVyX3F1b3RhKX0iCiAg
ICAgICAgKQogICAgcmV0dXJuIGYi8J+TiiB7cm9sZX0ge3VzYWdlX3N0YXR1cyhyb3csIGNvbXBh
Y3Q9VHJ1ZSl9IgoKCmRlZiBzdWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9uYW1lKAogICAgcm93
OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6
IGludAopIC0+IHN0cjoKICAgIHVzYWdlID0gc3Vic2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlv
bmUsIHNlcnZlcl9xdW90YSkKICAgIGlmIHVzYWdlWyJ1c2VzX3NlcnZlcl9xdW90YSJdOgogICAg
ICAgIHJldHVybiAoCiAgICAgICAgICAgIGYi8J+TiiDmnIjmtYHph4/mgLvorqEg5bey55Soe2Zt
dF90cmFmZmljKHVzYWdlWyd1c2VkX2J5dGVzJ10pfSAiCiAgICAgICAgICAgIGYi5Y+v55Soe2Zt
dF90cmFmZmljKHVzYWdlWydyZW1haW5pbmdfYnl0ZXMnXSl9IOS4iumZkHtmbXRfdHJhZmZpYyh1
c2FnZVsndG90YWxfYnl0ZXMnXSl9IgogICAgICAgICkKICAgIHJldHVybiB1c2FnZV9wcm94eV9u
YW1lKHJvdywgc2VydmVyX3F1b3RhLCBtYXgoc2VydmVyX3F1b3RhIC0gdXNhZ2VbInVzZWRfYnl0
ZXMiXSwgMCkpCgoKZGVmIGFkZF91c2FnZV9wcm94eV9ncm91cCgKICAgIGNvbmZpZzogc3RyLCBy
b3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90
YTogaW50CikgLT4gc3RyOgogICAgIiIiSW5zZXJ0IG9uZSBmaXhlZCB1c2FnZSBncm91cCBiYWNr
ZWQgb25seSBieSBsb2NhbCBkaXJlY3QgZGlzcGxheSBpdGVtcy4iIiIKICAgIHVzYWdlID0gc3Vi
c2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSkKICAgIGlmIHVzYWdl
WyJ1c2VzX3NlcnZlcl9xdW90YSJdOgogICAgICAgIG5hbWVzID0gW3N1YnNjcmlwdGlvbl9zdW1t
YXJ5X3Byb3h5X25hbWUocm93LCBldmVyeW9uZSwgc2VydmVyX3F1b3RhKV0KICAgICAgICBuYW1l
cy5leHRlbmQoCiAgICAgICAgICAgIHVzYWdlX3Byb3h5X25hbWUoaXRlbSwgc2VydmVyX3F1b3Rh
LCB1c2FnZVsicmVtYWluaW5nX2J5dGVzIl0pCiAgICAgICAgICAgIGZvciBpdGVtIGluIGV2ZXJ5
b25lCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBuYW1lcyA9IFtzdWJzY3JpcHRpb25fc3Vt
bWFyeV9wcm94eV9uYW1lKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSldCiAgICBkaXNwbGF5
X3Byb3hpZXMgPSAiIi5qb2luKAogICAgICAgIGYiICAtIG5hbWU6IHt5YW1sX3F1b3RlKG5hbWUp
fVxuIgogICAgICAgICIgICAgdHlwZTogZGlyZWN0XG4iCiAgICAgICAgIiAgICB1ZHA6IHRydWVc
biIKICAgICAgICBmb3IgbmFtZSBpbiBuYW1lcwogICAgKQogICAgZ3JvdXAgPSAoCiAgICAgICAg
ZiIgIC0gbmFtZToge3lhbWxfcXVvdGUoJ/Cfk4og5pW05L2T5rWB6YeP5qOA5rWLJyl9XG4iCiAg
ICAgICAgIiAgICB0eXBlOiBzZWxlY3RcbiIKICAgICAgICAiICAgIHByb3hpZXM6XG4iCiAgICAg
ICAgKyAiIi5qb2luKGYiICAgICAgLSB7eWFtbF9xdW90ZShuYW1lKX1cbiIgZm9yIG5hbWUgaW4g
bmFtZXMpCiAgICApCiAgICB1cGRhdGVkLCBwcm94aWVzX2NvdW50ID0gcmUuc3VibigKICAgICAg
ICByIig/bSlecHJveGllczpbIFx0XSokIiwgZiJwcm94aWVzOlxue2Rpc3BsYXlfcHJveGllc30i
LCBjb25maWcsIGNvdW50PTEKICAgICkKICAgIGlmIHByb3hpZXNfY291bnQgIT0gMToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIuiuoumYheaooeadv+e8uuWwkSBwcm94aWVz77yM5peg5rOV
5Yqg5YWl5rWB6YeP5L+h5oGv5bGV56S66aG544CCIikKICAgIHVwZGF0ZWQsIGdyb3Vwc19jb3Vu
dCA9IHJlLnN1Ym4oCiAgICAgICAgciIoP20pXnByb3h5LWdyb3VwczpbIFx0XSokIiwgZiJwcm94
eS1ncm91cHM6XG57Z3JvdXB9IiwgdXBkYXRlZCwgY291bnQ9MQogICAgKQogICAgaWYgZ3JvdXBz
X2NvdW50ICE9IDE6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLorqLpmIXmqKHmnb/nvLrl
sJEgcHJveHktZ3JvdXBz77yM5peg5rOV5Yqg5YWl5rWB6YeP5L+h5oGv5Luj55CG57uE44CCIikK
ICAgIHJldHVybiB1cGRhdGVkCgoKZGVmIGFwcGx5X2NhbXB1c19tb2RlKGNvbmZpZzogc3RyKSAt
PiBzdHI6CiAgICAiIiJJZGVtcG90ZW50bHkgaW5qZWN0IFFRL1dlQ2hhdCBzcGxpdCBncm91cCBh
bmQgdG9wIHByb2Nlc3MgcnVsZXMgZm9yIGNhbXB1cyBtb2RlLiIiIgogICAgaWYgbm90IHJlLnNl
YXJjaChyIig/bSleXHMqLVxzKm5hbWU6XHMqWydcIl0/8J+SrCBRUS/lvq7kv6HliIbmtYFbJ1wi
XT9ccyokIiwgY29uZmlnKToKICAgICAgICBxcV9ncm91cCA9ICgKICAgICAgICAgICAgIiAgLSBu
YW1lOiDwn5KsIFFRL+W+ruS/oeWIhua1gVxuIgogICAgICAgICAgICAiICAgIHR5cGU6IHNlbGVj
dFxuIgogICAgICAgICAgICAiICAgIHByb3hpZXM6IFsn8J+GkyDlhY3mtYHoioLngrknLCBESVJF
Q1RdXG4iCiAgICAgICAgKQogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAg
IHIiKD9tKV5wcm94eS1ncm91cHM6WyBcdF0qJCIsCiAgICAgICAgICAgIGYicHJveHktZ3JvdXBz
Olxue3FxX2dyb3VwLnJzdHJpcCgpfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAg
Y291bnQ9MSwKICAgICAgICApCiAgICBwcmVwZW5kX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAg
aWYgIlBST0NFU1MtTkFNRSxRUS5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYEiIG5vdCBpbiBjb25m
aWc6CiAgICAgICAgcHJlcGVuZF9ydWxlcy5hcHBlbmQoIiAgLSBQUk9DRVNTLU5BTUUsUVEuZXhl
LPCfkqwgUVEv5b6u5L+h5YiG5rWBIikKICAgIGlmICJQUk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzw
n5KsIFFRL+W+ruS/oeWIhua1gSIgbm90IGluIGNvbmZpZzoKICAgICAgICBwcmVwZW5kX3J1bGVz
LmFwcGVuZCgiICAtIFBST0NFU1MtTkFNRSxXZWl4aW4uZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWB
IikKICAgIGlmIHByZXBlbmRfcnVsZXM6CiAgICAgICAgYmxvY2sgPSAiXG4iLmpvaW4ocHJlcGVu
ZF9ydWxlcykKICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAgICByIig/bSle
cnVsZXM6WyBcdF0qJCIsCiAgICAgICAgICAgIGYicnVsZXM6XG57YmxvY2t9IiwKICAgICAgICAg
ICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHJldHVybiBjb25m
aWcKCgpkZWYgYXBwbHlfbm9ybWFsX21vZGUoY29uZmlnOiBzdHIpIC0+IHN0cjoKICAgICIiIlJl
bmRlciBkeW5hbWljIG5vcm1hbCBzcGxpdC1yb3V0aW5nIGNvbmZpZyB3aXRoIHNpbXBsaWZpZWQg
NC1ncm91cCBsYXlvdXQuIiIiCiAgICAjIFJlbW92ZSB1bnVzZWQgSVB2Ni1vbmx5IHByb3h5IHBy
b3ZpZGVyIGluIG5vcm1hbCBtb2RlLgogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9t
KV5bIFx0XXsyfeS7hUlQdjboioLngrk6WyBcdF0qXG4oPzooPzpbIFx0XXs0LH0uKnxbIFx0XSop
XG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgbm9ybWFsX2dyb3Vw
cyA9ICgKICAgICAgICAicHJveHktZ3JvdXBzOlxuIgogICAgICAgICIgIC0gbmFtZTog8J+agCDo
ioLngrnpgInmi6lcbiIKICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICIgICAg
cHJveGllczogWyfimbvvuI8g6Ieq5Yqo6YCJ5oupJywgRElSRUNUXVxuIgogICAgICAgICIgICAg
dXNlOiBbJ+aJgOacieiKgueCuSddXG4iCiAgICAgICAgIlxuIgogICAgICAgICIgIC0gbmFtZTog
4pm777iPIOiHquWKqOmAieaLqVxuIgogICAgICAgICIgICAgdHlwZTogdXJsLXRlc3RcbiIKICAg
ICAgICAiICAgIHVybDogaHR0cDovL3d3dy5nc3RhdGljLmNvbS9nZW5lcmF0ZV8yMDRcbiIKICAg
ICAgICAiICAgIGludGVydmFsOiAzMDBcbiIKICAgICAgICAiICAgIHRvbGVyYW5jZTogNTBcbiIK
ICAgICAgICAiICAgIGxhenk6IGZhbHNlXG4iCiAgICAgICAgIiAgICB1c2U6IFsn5omA5pyJ6IqC
54K5J11cbiIKICAgICAgICAiXG4iCiAgICAgICAgIiAgLSBuYW1lOiDwn5uRIOWFqOeQg+aLpuaI
qlxuIgogICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgIiAgICBwcm94aWVzOiBb
UkVKRUNULCBESVJFQ1RdXG4iCiAgICAgICAgIlxuIgogICAgKQogICAgY29uZmlnLCByZXBsYWNl
ZF9ncm91cHMgPSByZS5zdWJuKAogICAgICAgIHIiKD9tcylecHJveHktZ3JvdXBzOlsgXHRdKlxu
Lio/KD89XltBLVphLXowLTlfLV0rOlsgXHRdKig/OlxufCQpKSIsCiAgICAgICAgbm9ybWFsX2dy
b3VwcywKICAgICAgICBjb25maWcsCiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIGlmIHJlcGxh
Y2VkX2dyb3VwcyA9PSAwOgogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAg
IHIiKD9tcylecHJveHktZ3JvdXBzOlsgXHRdKig/OlxuLiopPyQiLAogICAgICAgICAgICBub3Jt
YWxfZ3JvdXBzLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAg
ICAgKQogICAgbm9ybWFsX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgcmUuc2VhcmNoKHIi
KD9tKV5cc3syfWRpcmVjdC13aGl0ZWxpc3Q6XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgbm9ybWFs
X3J1bGVzLmFwcGVuZCgiICAtIFJVTEUtU0VULGRpcmVjdC13aGl0ZWxpc3QsRElSRUNUIikKICAg
IGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1yZWplY3Q6XHMqJCIsIGNvbmZpZyk6CiAgICAgICAg
bm9ybWFsX3J1bGVzLmFwcGVuZCgiICAtIFJVTEUtU0VULHJlamVjdCzwn5uRIOWFqOeQg+aLpuaI
qiIpCiAgICBub3JtYWxfcnVsZXMuZXh0ZW5kKFsKICAgICAgICAiICAtIElQLUNJRFIsMTcyLjE2
LjAuMC8xMixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDEwMC42NC4w
LjAvMTAsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwxOTIuMTY4LjAu
MC8xNixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDEwLjAuMC4wLzgs
RElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwxMjcuMC4wLjAvOCxESVJF
Q1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDE2OS4yNTQuMC4wLzE2LERJUkVD
VCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMjI0LjAuMC4wLzQsRElSRUNULG5v
LXJlc29sdmUiLAogICAgICAgICIgIC0gR0VPU0lURSxjbixESVJFQ1QiLAogICAgICAgICIgIC0g
R0VPSVAsQ04sRElSRUNUIiwKICAgICAgICAiICAtIE1BVENILPCfmoAg6IqC54K56YCJ5oupIiwK
ICAgIF0pCiAgICBydWxlc19ibG9jayA9ICJydWxlczpcbiIgKyAiXG4iLmpvaW4obm9ybWFsX3J1
bGVzKSArICJcbiIKICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4ociIoP21zKV5ydWxlczpbIFx0XSoo
Pzpcbi4qKT8kIiwgcnVsZXNfYmxvY2ssIGNvbmZpZywgY291bnQ9MSkKICAgIHJldHVybiBjb25m
aWcKCgpkZWYgaW5saW5lX2RpcmVjdF9ydWxlcyhjb25maWc6IHN0ciwgZG9tYWluczogbGlzdFtz
dHJdKSAtPiBzdHI6CiAgICAiIiJTdHJpcCBhbnkgbGVnYWN5IGN1c3RvbS1kaXJlY3QgcHJvdmlk
ZXIvcnVsZSBhbmQgaW5saW5lIERPTUFJTi1TVUZGSVggZGlyZWN0IHJ1bGVzLiIiIgogICAgY29u
ZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfWN1c3RvbS1kaXJlY3Q6WyBcdF0q
XG4oPzpbIFx0XXs0LH0uKlxuKSoiLAogICAgICAgICIiLAogICAgICAgIGNvbmZpZywKICAgICkK
ICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBcdF0qLVsgXHRdKlJVTEUtU0VU
LGN1c3RvbS1kaXJlY3QsRElSRUNUWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAgICBjb25m
aWcsCiAgICApCiAgICB0b19pbnNlcnQgPSBbCiAgICAgICAgZiIgIC0gRE9NQUlOLVNVRkZJWCx7
ZG9tfSxESVJFQ1QiCiAgICAgICAgZm9yIGRvbSBpbiBkb21haW5zCiAgICAgICAgaWYgZiJET01B
SU4tU1VGRklYLHtkb219LERJUkVDVCIgbm90IGluIGNvbmZpZwogICAgXQogICAgaWYgbm90IHRv
X2luc2VydDoKICAgICAgICByZXR1cm4gY29uZmlnCiAgICBibG9jayA9ICJcbiIuam9pbih0b19p
bnNlcnQpCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzKi1ccypSVUxFLVNFVCxkaXJlY3Qtd2hp
dGVsaXN0LERJUkVDVFxzKiQiLCBjb25maWcpOgogICAgICAgIGNvbmZpZyA9IHJlLnN1YigKICAg
ICAgICAgICAgciIoP20pXihccyotXHMqUlVMRS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1Rb
IFx0XSopJCIsCiAgICAgICAgICAgIGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9XG57
YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAg
ICkKICAgIGVsaWYgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqUFJPQ0VTUy1OQU1FLFdlaXhpblwu
ZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBXHMqJCIsIGNvbmZpZyk6CiAgICAgICAgY29uZmlnID0g
cmUuc3ViKAogICAgICAgICAgICByIig/bSleKFxzKi1ccypQUk9DRVNTLU5BTUUsV2VpeGluXC5l
eGUs8J+SrCBRUS/lvq7kv6HliIbmtYFbIFx0XSopJCIsCiAgICAgICAgICAgIGxhbWJkYSBtYXRj
aDogZiJ7bWF0Y2guZ3JvdXAoMSl9XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAg
ICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIGVsc2U6CiAgICAgICAgY29uZmlnLCBfID0g
cmUuc3VibigKICAgICAgICAgICAgciIoP20pXnJ1bGVzOlsgXHRdKiQiLAogICAgICAgICAgICBs
YW1iZGEgX21hdGNoOiBmInJ1bGVzOlxue2Jsb2NrfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAg
ICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICByZXR1cm4gY29uZmlnCgoKZGVmIHJlbmRl
cl9zdWJzY3JpcHRpb25zKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gTm9uZToKICAgIHRl
bXBsYXRlX3BhdGggPSBTVUJTQ1JJQkVfRElSIC8gImNsYXNoLWNhbXB1cy1mcmVlIgogICAgaWYg
bm90IHRlbXBsYXRlX3BhdGguZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLm
nKrmib7liLAgY2xhc2gtY2FtcHVzLWZyZWUg5qih5p2/77yM6K+35YWI5ZCv55So6K6i6ZiF44CC
IikKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICB0ZW1wbGF0ZSA9IHRlbXBsYXRlX3Bh
dGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpCiAgICBiYXNlX3VybCA9IHN1YnNjcmlwdGlv
bl9iYXNlX3VybCgpCiAgICBldmVyeW9uZSA9IGFsbF91c2Vycyhjb25uKQogICAgbW9udGhseV9x
dW90YSA9IHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm4pCiAgICBkaXJlY3RfcnVsZXNfY2ZnID0g
bG9hZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4pCiAgICBVU0VSU19ESVIubWtkaXIocGFyZW50
cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoVVNFUlNfRElSLCAwbzcwMCkKICAg
IHZhbGlkX3Rva2VucyA9IHtyb3dbInRva2VuIl0gZm9yIHJvdyBpbiBldmVyeW9uZX0KCiAgICBm
b3IgZW50cnkgaW4gVVNFUlNfRElSLml0ZXJkaXIoKToKICAgICAgICBpZiBlbnRyeS5pc19kaXIo
KSBhbmQgVE9LRU5fUkUuZnVsbG1hdGNoKGVudHJ5Lm5hbWUpIGFuZCBlbnRyeS5uYW1lIG5vdCBp
biB2YWxpZF90b2tlbnM6CiAgICAgICAgICAgIHNodXRpbC5ybXRyZWUoZW50cnkpCgogICAgZm9y
IHJvdyBpbiBldmVyeW9uZToKICAgICAgICB1c2VyX2RpciA9IFVTRVJTX0RJUiAvIHJvd1sidG9r
ZW4iXQogICAgICAgIHVzZXJfZGlyLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkK
ICAgICAgICBvcy5jaG1vZCh1c2VyX2RpciwgMG83MDApCiAgICAgICAgcHJvdmlkZXJfdXJsID0g
ZiJ7YmFzZV91cmx9L3VzZXIve3Jvd1sndG9rZW4nXX0vcHJveGllcyIKICAgICAgICBjb25maWcg
PSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMqdXJsOlxzKilcUysvcHJveGllc1xzKiQi
LAogICAgICAgICAgICBsYW1iZGEgbWF0Y2g6IGYie21hdGNoLmdyb3VwKDEpfXtwcm92aWRlcl91
cmx9IiwKICAgICAgICAgICAgdGVtcGxhdGUsCiAgICAgICAgKQogICAgICAgIGNvbmZpZyA9IHJl
LnN1YihyIig/bSleKFxzKmludGVydmFsOilccyozNjAwXHMqJCIsIHIiXDEgMzAwIiwgY29uZmln
KQogICAgICAgIHN1Yl9tb2RlID0gcm93WyJzdWJfbW9kZSJdIGlmICJzdWJfbW9kZSIgaW4gcm93
LmtleXMoKSBlbHNlICJjYW1wdXMiCiAgICAgICAgaWYgc3ViX21vZGUgPT0gIm5vcm1hbCI6CiAg
ICAgICAgICAgIGNvbmZpZyA9IGFwcGx5X25vcm1hbF9tb2RlKGNvbmZpZykKICAgICAgICBlbHNl
OgogICAgICAgICAgICBjb25maWcgPSBhcHBseV9jYW1wdXNfbW9kZShjb25maWcpCiAgICAgICAg
ZGlyZWN0X2RvbWFpbnMgPSB1c2VyX2VmZmVjdGl2ZV9kaXJlY3RfZG9tYWlucyhjb25uLCByb3cs
IGRpcmVjdF9ydWxlc19jZmcpCiAgICAgICAgY29uZmlnID0gaW5saW5lX2RpcmVjdF9ydWxlcyhj
b25maWcsIGRpcmVjdF9kb21haW5zKQogICAgICAgIGNvbmZpZyA9IGFkZF91c2FnZV9wcm94eV9n
cm91cChjb25maWcsIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEpCiAgICAgICAgcHJveGll
cyA9ICJwcm94aWVzOlxuIiArICJcbiIuam9pbih1c2VyX3Byb3h5X2xpbmVzKHJvdywgZXZlcnlv
bmUpKSArICJcbiIKICAgICAgICBhdG9taWNfd3JpdGUodXNlcl9kaXIgLyAiY2xhc2gtY2FtcHVz
LWZyZWUiLCBjb25maWcpCiAgICAgICAgYXRvbWljX3dyaXRlKHVzZXJfZGlyIC8gInByb3hpZXMi
LCBwcm94aWVzKQoKCmRlZiByZW5kZXJfaW5ib3VuZHMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
KSAtPiBOb25lOgogICAgXywgYmFzZSA9IGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIHR1aWNf
YmFzZV9yZXN1bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25maWcoKQogICAgdHVpY19iYXNlID0gdHVp
Y19iYXNlX3Jlc3VsdFsxXSBpZiB0dWljX2Jhc2VfcmVzdWx0IGlzIG5vdCBOb25lIGVsc2UgTm9u
ZQogICAgZXhwZWN0ZWQ6IHNldFtQYXRoXSA9IHNldCgpCiAgICBjdXN0b21fb3V0Ym91bmRzOiBs
aXN0W2RpY3Rbc3RyLCBvYmplY3RdXSA9IFtdCiAgICBjdXN0b21fcm91dGVfcnVsZXM6IGxpc3Rb
ZGljdFtzdHIsIG9iamVjdF1dID0gW10KICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4p
OgogICAgICAgIGh5Ml90YWcgPSBmInNiLXVzZXIte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUn
XX0iCiAgICAgICAgaW5ib3VuZCA9IGNvcHkuZGVlcGNvcHkoYmFzZSkKICAgICAgICBpbmJvdW5k
WyJ0YWciXSA9IGh5Ml90YWcKICAgICAgICAjIFRoZSBiYXNlIGluYm91bmQgaXMga2VwdCBvbiBs
b29wYmFjayBhcyBhbiBpbnRlcm5hbCB0ZW1wbGF0ZSBpbgogICAgICAgICMgc3RyaWN0IG1vZGUu
ICBNYW5hZ2VkIHVzZXJzIG11c3QgZXhwbGljaXRseSBsaXN0ZW4gb24gdGhlIHB1YmxpYwogICAg
ICAgICMgZHVhbC1zdGFjayBhZGRyZXNzOyBvbWl0dGluZyBgbGlzdGVuYCBtYWtlcyBzaW5nLWJv
eCB1c2UgbG9vcGJhY2suCiAgICAgICAgaW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAgICAgICAg
aW5ib3VuZFsibGlzdGVuX3BvcnQiXSA9IHJvd1sicG9ydCJdCiAgICAgICAgaW5ib3VuZFsidXNl
cnMiXSA9IFt7Im5hbWUiOiByb3dbInVzZXJuYW1lIl0sICJwYXNzd29yZCI6IHJvd1sicGFzc3dv
cmQiXX1dCiAgICAgICAgaW5ib3VuZC5wb3AoInJlYWxtIiwgTm9uZSkKICAgICAgICAjIEh5c3Rl
cmlhMiBzZXJ2ZXIgYmFuZHdpZHRoIGRpcmVjdGlvbjoKICAgICAgICAjIHNlcnZlciB1cF9tYnBz
IGNhcHMgY2xpZW50IGRvd25sb2FkOyBzZXJ2ZXIgZG93bl9tYnBzIGNhcHMgY2xpZW50IHVwbG9h
ZC4KICAgICAgICAjIEFkbWluIGFsd2F5cyBlbmpveXMgdW5saW1pdGVkIHNwZWVkIGFuZCB1bnJl
c3RyaWN0ZWQgSVBzLgogICAgICAgIHVzZXJfZG93biA9IDAgaWYgcm93WyJpc19hZG1pbiJdIGVs
c2UgKGludChyb3dbImRvd25fbWJwcyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVs
c2UgMCkKICAgICAgICB1c2VyX3VwID0gMCBpZiByb3dbImlzX2FkbWluIl0gZWxzZSAoaW50KHJv
d1sidXBfbWJwcyJdKSBpZiAidXBfbWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDApCiAgICAgICAg
aWYgdXNlcl9kb3duID4gMCBvciB1c2VyX3VwID4gMDoKICAgICAgICAgICAgaW5ib3VuZFsiaWdu
b3JlX2NsaWVudF9iYW5kd2lkdGgiXSA9IEZhbHNlCiAgICAgICAgICAgIGlmIHVzZXJfZG93biA+
IDA6CiAgICAgICAgICAgICAgICBpbmJvdW5kWyJ1cF9tYnBzIl0gPSB1c2VyX2Rvd24KICAgICAg
ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGluYm91bmQucG9wKCJ1cF9tYnBzIiwgTm9uZSkK
ICAgICAgICAgICAgaWYgdXNlcl91cCA+IDA6CiAgICAgICAgICAgICAgICBpbmJvdW5kWyJkb3du
X21icHMiXSA9IHVzZXJfdXAKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGluYm91
bmQucG9wKCJkb3duX21icHMiLCBOb25lKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIGluYm91
bmQucG9wKCJ1cF9tYnBzIiwgTm9uZSkKICAgICAgICAgICAgaW5ib3VuZC5wb3AoImRvd25fbWJw
cyIsIE5vbmUpCiAgICAgICAgdGFyZ2V0ID0gQ09ORl9ESVIgLyBmIjMwX3NidXNlcl97cm93Wydp
ZCddfV9oeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIKICAgICAgICBleHBlY3RlZC5hZGQodGFyZ2V0
KQogICAgICAgIGF0b21pY193cml0ZSh0YXJnZXQsIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6IFtp
bmJvdW5kXX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIikKICAgICAgICBp
bmJvdW5kX3RhZ3MgPSBbaHkyX3RhZ10KICAgICAgICBpZiB0dWljX2Jhc2UgaXMgbm90IE5vbmU6
CiAgICAgICAgICAgIHR1aWNfdGFnID0gZiJzYi11c2VyLXR1aWMte3Jvd1snaWQnXX0te3Jvd1sn
dXNlcm5hbWUnXX0iCiAgICAgICAgICAgIHR1aWNfaW5ib3VuZCA9IGNvcHkuZGVlcGNvcHkodHVp
Y19iYXNlKQogICAgICAgICAgICB0dWljX2luYm91bmRbInRhZyJdID0gdHVpY190YWcKICAgICAg
ICAgICAgdHVpY19pbmJvdW5kWyJsaXN0ZW4iXSA9ICI6OiIKICAgICAgICAgICAgdHVpY19pbmJv
dW5kWyJsaXN0ZW5fcG9ydCJdID0gcm93WyJ0dWljX3BvcnQiXQogICAgICAgICAgICB0dWljX2lu
Ym91bmRbInVzZXJzIl0gPSBbewogICAgICAgICAgICAgICAgIm5hbWUiOiByb3dbInVzZXJuYW1l
Il0sCiAgICAgICAgICAgICAgICAidXVpZCI6IHR1aWNfdXVpZChyb3cpLAogICAgICAgICAgICAg
ICAgInBhc3N3b3JkIjogcm93WyJwYXNzd29yZCJdLAogICAgICAgICAgICB9XQogICAgICAgICAg
ICB0dWljX3RhcmdldCA9IENPTkZfRElSIC8gZiIzMV9zYnVzZXJfe3Jvd1snaWQnXX1fdHVpY19p
bmJvdW5kcy5qc29uIgogICAgICAgICAgICBleHBlY3RlZC5hZGQodHVpY190YXJnZXQpCiAgICAg
ICAgICAgIGF0b21pY193cml0ZSgKICAgICAgICAgICAgICAgIHR1aWNfdGFyZ2V0LAogICAgICAg
ICAgICAgICAganNvbi5kdW1wcyh7ImluYm91bmRzIjogW3R1aWNfaW5ib3VuZF19LCBlbnN1cmVf
YXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIsCiAgICAgICAgICAgICkKICAgICAgICAgICAg
aW5ib3VuZF90YWdzLmFwcGVuZCh0dWljX3RhZykKICAgICAgICBhc3NpZ25lZF9pcHMgPSAoCiAg
ICAgICAgICAgIFtdCiAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXQogICAgICAgICAgICBl
bHNlIHBhcnNlX3VzZXJfYXNzaWduZWRfaXBzKAogICAgICAgICAgICAgICAgcm93WyJhc3NpZ25l
ZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cua2V5cygpIGVsc2UgIltdIgogICAgICAg
ICAgICApCiAgICAgICAgKQogICAgICAgIGlmIGFzc2lnbmVkX2lwczoKICAgICAgICAgICAgdjRf
YmluZCA9IG5leHQoKGlwIGZvciBpcCBpbiBhc3NpZ25lZF9pcHMgaWYgaXBhZGRyZXNzLmlwX2Fk
ZHJlc3MoaXApLnZlcnNpb24gPT0gNCksIE5vbmUpCiAgICAgICAgICAgIHY2X2JpbmQgPSBuZXh0
KChpcCBmb3IgaXAgaW4gYXNzaWduZWRfaXBzIGlmIGlwYWRkcmVzcy5pcF9hZGRyZXNzKGlwKS52
ZXJzaW9uID09IDYpLCBOb25lKQogICAgICAgICAgICBpZiB2NF9iaW5kIG9yIHY2X2JpbmQ6CiAg
ICAgICAgICAgICAgICBvdXRfdGFnID0gZiJzYi1vdXQte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5h
bWUnXX0iCiAgICAgICAgICAgICAgICBvdXRfb2JqOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHsidHlw
ZSI6ICJkaXJlY3QiLCAidGFnIjogb3V0X3RhZ30KICAgICAgICAgICAgICAgIGlmIHY0X2JpbmQ6
CiAgICAgICAgICAgICAgICAgICAgb3V0X29ialsiaW5ldDRfYmluZF9hZGRyZXNzIl0gPSB2NF9i
aW5kCiAgICAgICAgICAgICAgICBpZiB2Nl9iaW5kOgogICAgICAgICAgICAgICAgICAgIG91dF9v
YmpbImluZXQ2X2JpbmRfYWRkcmVzcyJdID0gdjZfYmluZAogICAgICAgICAgICAgICAgY3VzdG9t
X291dGJvdW5kcy5hcHBlbmQob3V0X29iaikKICAgICAgICAgICAgICAgIGN1c3RvbV9yb3V0ZV9y
dWxlcy5hcHBlbmQoeyJpbmJvdW5kIjogaW5ib3VuZF90YWdzLCAib3V0Ym91bmQiOiBvdXRfdGFn
fSkKICAgIG91dF9yb3V0ZXNfcGF0aCA9IENPTkZfRElSIC8gT1VUQk9VTkRfUk9VVEVTX0NPTkZf
TkFNRQogICAgaWYgY3VzdG9tX291dGJvdW5kczoKICAgICAgICBleHBlY3RlZC5hZGQob3V0X3Jv
dXRlc19wYXRoKQogICAgICAgIGF0b21pY193cml0ZSgKICAgICAgICAgICAgb3V0X3JvdXRlc19w
YXRoLAogICAgICAgICAgICBqc29uLmR1bXBzKAogICAgICAgICAgICAgICAgeyJvdXRib3VuZHMi
OiBjdXN0b21fb3V0Ym91bmRzLCAicm91dGUiOiB7InJ1bGVzIjogY3VzdG9tX3JvdXRlX3J1bGVz
fX0sCiAgICAgICAgICAgICAgICBlbnN1cmVfYXNjaWk9RmFsc2UsCiAgICAgICAgICAgICAgICBp
bmRlbnQ9MiwKICAgICAgICAgICAgKQogICAgICAgICAgICArICJcbiIsCiAgICAgICAgKQogICAg
ZWxzZToKICAgICAgICBvdXRfcm91dGVzX3BhdGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKICAg
IGZvciBwYXR0ZXJuIGluIE1BTkFHRURfQ09ORl9HTE9CUzoKICAgICAgICBmb3IgcGF0aCBpbiBD
T05GX0RJUi5nbG9iKHBhdHRlcm4pOgogICAgICAgICAgICBpZiBwYXRoIG5vdCBpbiBleHBlY3Rl
ZDoKICAgICAgICAgICAgICAgIHBhdGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKCgpkZWYgbG9j
a19iYXNlX2luYm91bmQocHJvdG9jb2w6IHN0cikgLT4gTm9uZToKICAgICIiIk1ha2UgYW4gb3Jp
Z2luYWwgcHJvdG9jb2wgaW5ib3VuZCBhbiBpbnRlcm5hbC1vbmx5IHRlbXBsYXRlLgoKICAgIFRo
aXMgaW52YWxpZGF0ZXMgY2FjaGVkIGxlZ2FjeSBwdWJsaWMgbm9kZXM6IHVzZXItc3BlY2lmaWMg
aW5ib3VuZHMgYXJlCiAgICB0aGUgb25seSBtYW5hZ2VkIHByb3RvY29sIGVuZHBvaW50cyByZWFj
aGFibGUgZnJvbSB0aGUgSW50ZXJuZXQuCiAgICAiIiIKICAgIGlmIHByb3RvY29sID09ICJoeXN0
ZXJpYTIiOgogICAgICAgIHBhdGgsIGluYm91bmQgPSBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAg
ICBlbHNlOgogICAgICAgIHJlc3VsdCA9IGZpbmRfYmFzZV90dWljX2NvbmZpZygpCiAgICAgICAg
aWYgcmVzdWx0IGlzIE5vbmU6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIHBhdGgsIGluYm91
bmQgPSByZXN1bHQKICAgIGlmIGluYm91bmQuZ2V0KCJsaXN0ZW4iKSA9PSAiMTI3LjAuMC4xIjoK
ICAgICAgICByZXR1cm4KICAgIGRhdGEgPSBqc29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29k
aW5nPSJ1dGYtOCIpKQogICAgZm9yIGNhbmRpZGF0ZSBpbiBkYXRhLmdldCgiaW5ib3VuZHMiLCBb
XSk6CiAgICAgICAgaWYgY2FuZGlkYXRlLmdldCgidHlwZSIpID09IHByb3RvY29sIGFuZCBjYW5k
aWRhdGUuZ2V0KCJ0YWciKSA9PSBpbmJvdW5kLmdldCgidGFnIik6CiAgICAgICAgICAgIGNhbmRp
ZGF0ZVsibGlzdGVuIl0gPSAiMTI3LjAuMC4xIgogICAgICAgICAgICBhdG9taWNfd3JpdGUocGF0
aCwganNvbi5kdW1wcyhkYXRhLCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIp
CiAgICAgICAgICAgIHJldHVybgogICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5rOV6ZSB5a6a
5Z+656GAIHtwcm90b2NvbH0g5YWl56uZ77yae3BhdGh9IikKCgpkZWYgbG9ja19iYXNlX2h5Ml9p
bmJvdW5kKCkgLT4gTm9uZToKICAgIGxvY2tfYmFzZV9pbmJvdW5kKCJoeXN0ZXJpYTIiKQoKCmRl
ZiBsb2NrX2Jhc2VfdHVpY19pbmJvdW5kKCkgLT4gTm9uZToKICAgIGxvY2tfYmFzZV9pbmJvdW5k
KCJ0dWljIikKCgpkZWYgaXNfcG9ydF9hdmFpbGFibGUocG9ydDogaW50KSAtPiBib29sOgogICAg
d2l0aCBzb2NrZXQuc29ja2V0KHNvY2tldC5BRl9JTkVUNiwgc29ja2V0LlNPQ0tfREdSQU0pIGFz
IHNvY2s6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBzb2NrLnNldHNvY2tvcHQoc29ja2V0LklQ
UFJPVE9fSVBWNiwgc29ja2V0LklQVjZfVjZPTkxZLCAwKQogICAgICAgICAgICBzb2NrLmJpbmQo
KCI6OiIsIHBvcnQpKQogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBPU0Vy
cm9yOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYgYWxsb2NhdGVfcG9ydChjb25uOiBz
cWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHVzZWQgPSB7CiAgICAgICAgdmFsdWUKICAg
ICAgICBmb3Igcm93IGluIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHBvcnQsdHVpY19wb3J0IEZST00g
dXNlcnMiKQogICAgICAgIGZvciB2YWx1ZSBpbiByb3cKICAgICAgICBpZiB2YWx1ZQogICAgfQog
ICAgZm9yIHBvcnQgaW4gcmFuZ2UoUE9SVF9NSU4sIFBPUlRfTUFYICsgMSk6CiAgICAgICAgaWYg
cG9ydCBub3QgaW4gdXNlZCBhbmQgaXNfcG9ydF9hdmFpbGFibGUocG9ydCk6CiAgICAgICAgICAg
IHJldHVybiBwb3J0CiAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJ7UE9SVF9NSU59LXtQT1JUX01B
WH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55SoIFVEUCDnq6/lj6PjgIIiKQoKCmRlZiBhbGxvY2F0ZV90
dWljX3BvcnQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewog
ICAgICAgIHZhbHVlCiAgICAgICAgZm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0
LHR1aWNfcG9ydCBGUk9NIHVzZXJzIikKICAgICAgICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAg
aWYgdmFsdWUKICAgIH0KICAgIGZvciBwb3J0IGluIHJhbmdlKFRVSUNfUE9SVF9NSU4sIFRVSUNf
UE9SVF9NQVggKyAxKToKICAgICAgICBpZiBwb3J0IG5vdCBpbiB1c2VkIGFuZCBpc19wb3J0X2F2
YWlsYWJsZShwb3J0KToKICAgICAgICAgICAgcmV0dXJuIHBvcnQKICAgIHJhaXNlIE1hbmFnZXJF
cnJvcihmIntUVUlDX1BPUlRfTUlOfS17VFVJQ19QT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v
55SoIFRVSUMgVURQIOerr+WPo+OAgiIpCgoKZGVmIGVuc3VyZV90dWljX3BvcnRzKGNvbm46IHNx
bGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9vbDoKICAgICIiIkFsbG9jYXRlIFRVSUMgcG9ydHMgbGF6
aWx5IHNvIGV4aXN0aW5nIEh5c3RlcmlhMi1vbmx5IGRhdGFiYXNlcyBtaWdyYXRlIHNhZmVseS4i
IiIKICAgIGlmIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIE5vbmU6CiAgICAgICAgcmV0dXJu
IEZhbHNlCiAgICBjaGFuZ2VkID0gRmFsc2UKICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJT
RUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIHR1aWNfcG9ydD0wIE9SREVSIEJZIGlkIikuZmV0Y2hh
bGwoKToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VU
IHR1aWNfcG9ydD0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgKGFsbG9j
YXRlX3R1aWNfcG9ydChjb25uKSwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAg
ICAgICBjaGFuZ2VkID0gVHJ1ZQogICAgaWYgY2hhbmdlZDoKICAgICAgICBjb25uLmNvbW1pdCgp
CiAgICByZXR1cm4gVHJ1ZQoKCmRlZiB1c2VyX3BvcnRzKHJvdzogc3FsaXRlMy5Sb3csICosIGlu
Y2x1ZGVfc3RhbGVfdHVpYzogYm9vbCA9IEZhbHNlKSAtPiBsaXN0W2ludF06CiAgICBwb3J0cyA9
IFtyb3dbInBvcnQiXV0KICAgIGlmIHJvd1sidHVpY19wb3J0Il0gYW5kIChpbmNsdWRlX3N0YWxl
X3R1aWMgb3IgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmUpOgogICAgICAgIHBv
cnRzLmFwcGVuZChyb3dbInR1aWNfcG9ydCJdKQogICAgcmV0dXJuIHBvcnRzCgoKZGVmIGZpcmV3
YWxsX2JhY2tlbmQoKSAtPiBzdHI6CiAgICBpZiBjb21tYW5kX2V4aXN0cygidWZ3Iik6CiAgICAg
ICAgcmVzdWx0ID0gcnVuKFsidWZ3IiwgInN0YXR1cyJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1U
cnVlKQogICAgICAgIGlmIHJlLnNlYXJjaChyIl5TdGF0dXM6XHMrYWN0aXZlIiwgcmVzdWx0LnN0
ZG91dCwgcmUuTVVMVElMSU5FIHwgcmUuSUdOT1JFQ0FTRSk6CiAgICAgICAgICAgIHJldHVybiAi
dWZ3IgogICAgaWYgY29tbWFuZF9leGlzdHMoImZpcmV3YWxsLWNtZCIpOgogICAgICAgIHJlc3Vs
dCA9IHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXN0YXRlIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJl
PVRydWUpCiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgcmV0
dXJuICJmaXJld2FsbGQiCiAgICByZXR1cm4gImlwdGFibGVzIgoKCmRlZiBmaXJld2FsbF9vcGVu
KHBvcnQ6IGludCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBi
YWNrZW5kID0gZmlyZXdhbGxfYmFja2VuZCgpCiAgICBpZiBiYWNrZW5kID09ICJ1ZnciOgogICAg
ICAgIHJ1bihbInVmdyIsICJhbGxvdyIsIGYie3BvcnR9L3VkcCIsICJjb21tZW50IiwgZiJTaW5n
LWJveCBtdWx0aS11c2VyIHtwb3J0fSJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9
PSAiZmlyZXdhbGxkIjoKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1Ymxp
YyIsIGYiLS1hZGQtcG9ydD17cG9ydH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNl
KQogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkK
ICAgIGVsc2U6CiAgICAgICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToK
ICAgICAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAg
Y29udGludWUKICAgICAgICAgICAgY29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9y
dH0iCiAgICAgICAgICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwg
c3RyKHBvcnQpLCAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAi
QUNDRVBUIl0KICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZh
bHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItQSIsICpy
dWxlXSwgY2hlY2s9RmFsc2UpCgoKZGVmIGZpcmV3YWxsX2Nsb3NlKHBvcnQ6IGludCkgLT4gTm9u
ZToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxf
YmFja2VuZCgpCiAgICBpZiBiYWNrZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICIt
LWZvcmNlIiwgImRlbGV0ZSIsICJhbGxvdyIsIGYie3BvcnR9L3VkcCJdLCBjaGVjaz1GYWxzZSkK
ICAgIGVsaWYgYmFja2VuZCA9PSAiZmlyZXdhbGxkIjoKICAgICAgICBydW4oWyJmaXJld2FsbC1j
bWQiLCAiLS16b25lPXB1YmxpYyIsIGYiLS1yZW1vdmUtcG9ydD17cG9ydH0vdWRwIiwgIi0tcGVy
bWFuZW50Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXJl
bG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsc2U6CiAgICAgICAgZm9yIHRvb2wgaW4gKCJpcHRh
YmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRv
b2wpOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgY29tbWVudCA9IGYiU2lu
Zy1ib3ggbXVsdGktdXNlciB7cG9ydH0iCiAgICAgICAgICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1w
IiwgInVkcCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLCAiLW0iLCAiY29tbWVudCIsICItLWNvbW1l
bnQiLCBjb21tZW50LCAiLWoiLCAiQUNDRVBUIl0KICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2Uo
NjQpOgogICAgICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZh
bHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAg
ICAgICAgIHJ1bihbdG9vbCwgIi1EIiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkKCgpkZWYgZW5zdXJl
X2NoYWluKHRvb2w6IHN0ciwgY2hhaW46IHN0ciwgaG9vazogc3RyKSAtPiBOb25lOgogICAgaWYg
bm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgIHJldHVybgogICAgaWYgcnVuKFt0b29s
LCAiLW5MIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJ1
bihbdG9vbCwgIi1OIiwgY2hhaW5dKQogICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoi
LCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcnVuKFt0b29s
LCAiLUkiLCBob29rLCAiMSIsICItaiIsIGNoYWluXSkKICAgIHJ1bihbdG9vbCwgIi1GIiwgY2hh
aW5dKQoKCmRlZiBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAt
PiBOb25lOgogICAgdXNlcnMgPSBhY3RpdmVfdXNlcnMoY29ubikKICAgIGZvciB0b29sIGluICgi
aXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRv
b2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VO
VEVSX0lOLCAiSU5QVVQiKQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX09VVCwg
Ik9VVFBVVCIpCiAgICAgICAgZm9yIHJvdyBpbiB1c2VyczoKICAgICAgICAgICAgZm9yIHBvcnQg
aW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAg
ICAgICB0b29sLCAiLUEiLCBDT1VOVEVSX0lOLCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBzdHIo
cG9ydCksCiAgICAgICAgICAgICAgICAgICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50Iiwg
ZiJ7Q09VTlRFUl9QUkVGSVh9Ontyb3dbJ2lkJ119OnVwIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAg
ICAgICAgICAgICBdKQogICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0
b29sLCAiLUEiLCBDT1VOVEVSX09VVCwgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHBvcnQp
LAogICAgICAgICAgICAgICAgICAgICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGYie0NP
VU5URVJfUFJFRklYfTp7cm93WydpZCddfTpkb3duIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAg
ICAgICAgICBdKQogICAgY29ubi5leGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIGxhc3RfdXBsb2Fk
X2NvdW50ZXI9MCwgbGFzdF9kb3dubG9hZF9jb3VudGVyPTAgV0hFUkUgZW5hYmxlZD0xIikKICAg
IGNvbm4uY29tbWl0KCkKCgpkZWYgcmVtb3ZlX2NvdW50ZXJfcnVsZXMoKSAtPiBOb25lOgogICAg
Zm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3QgY29t
bWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGhvb2ss
IGNoYWluIGluICgoIklOUFVUIiwgQ09VTlRFUl9JTiksICgiT1VUUFVUIiwgQ09VTlRFUl9PVVQp
KToKICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoNjQpOgogICAgICAgICAgICAgICAgaWYgcnVu
KFt0b29sLCAiLUMiLCBob29rLCAiLWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2Rl
ICE9IDA6CiAgICAgICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihbdG9v
bCwgIi1EIiwgaG9vaywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVu
KFt0b29sLCAiLUYiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKQogICAgICAgICAgICBydW4oW3Rvb2ws
ICItWCIsIGNoYWluXSwgY2hlY2s9RmFsc2UpCgoKZGVmIGRlZmF1bHRfbmV0d29ya19pbnRlcmZh
Y2UoKSAtPiBzdHIgfCBOb25lOgogICAgaWYgRFJZX1JVTiBvciBub3QgY29tbWFuZF9leGlzdHMo
ImlwIik6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIGZvciBjbWQgaW4gKFsiaXAiLCAicm91dGUi
LCAic2hvdyIsICJkZWZhdWx0Il0sIFsiaXAiLCAiLTYiLCAicm91dGUiLCAic2hvdyIsICJkZWZh
dWx0Il0pOgogICAgICAgIHJlcyA9IHJ1bihjbWQsIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUp
CiAgICAgICAgbWF0Y2ggPSByZS5zZWFyY2gociJcYmRldlxzKyhbXlxzXSspIiwgcmVzLnN0ZG91
dCkKICAgICAgICBpZiBtYXRjaCBhbmQgSUZBQ0VfUkUuZnVsbG1hdGNoKG1hdGNoLmdyb3VwKDEp
KToKICAgICAgICAgICAgcmV0dXJuIG1hdGNoLmdyb3VwKDEpCiAgICByZXR1cm4gTm9uZQoKCmRl
ZiB0Y19zdXBwb3J0ZWQoKSAtPiBib29sOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4g
RmFsc2UKICAgIHJldHVybiBjb21tYW5kX2V4aXN0cygidGMiKSBhbmQgY29tbWFuZF9leGlzdHMo
ImlwIikgYW5kIGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKSBpcyBub3QgTm9uZQoKCmRlZiBy
ZW1vdmVfdHVpY190Y19saW1pdHMoKSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICBy
ZXR1cm4KICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAg
aWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAg
IGZvciBfIGluIHJhbmdlKDY0KToKICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFu
Z2xlIiwgIi1DIiwgIk9VVFBVVCIsICItaiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNl
KS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBicmVhawogICAgICAgICAgICBydW4o
W3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUQiLCAiT1VUUFVUIiwgIi1qIiwgVENfTUFOR0xFX0NI
QUlOXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1G
IiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgcnVuKFt0b29sLCAiLXQi
LCAibWFuZ2xlIiwgIi1YIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICBpZmFj
ZSA9IGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKQogICAgaWYgaWZhY2UgYW5kIGNvbW1hbmRf
ZXhpc3RzKCJ0YyIpOgogICAgICAgIGN1ciA9IHJ1bihbInRjIiwgInFkaXNjIiwgInNob3ciLCAi
ZGV2IiwgaWZhY2VdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmICJxZGlz
YyBodGIgMToiIGluIGN1ci5zdGRvdXQ6CiAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwg
ImRlbCIsICJkZXYiLCBpZmFjZSwgInJvb3QiXSwgY2hlY2s9RmFsc2UpCgoKZGVmIHN5bmNfcW9z
X2FuZF90Y19saW1pdHMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgIiIi
QXBwbHkgMy10aWVyIEhUQiArIHByaW8gMC8xLzIgKyBmcV9jb2RlbCBRb1MgYWNyb3NzIEh5Mi9U
VUlDIHBvcnRzIChvciBUVUlDLW9ubHkgY2FwcyB3aGVuIFFvUyBpcyBvZmYpLiIiIgogICAgaWYg
RFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAg
ICBpZiBxb3NfZW5hYmxlZChjb25uKToKICAgICAgICBpZmFjZSA9IGRlZmF1bHRfbmV0d29ya19p
bnRlcmZhY2UoKQogICAgICAgIGlmIG5vdCBpZmFjZSBvciBub3QgY29tbWFuZF9leGlzdHMoInRj
Iik6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIHRvdGFsID0gcW9zX3RvdGFsX21icHMoY29u
bikKICAgICAgICBhZG1pbl91c2VycyA9IFtyb3cgZm9yIHJvdyBpbiB1c2VycyBpZiByb3dbImlz
X2FkbWluIl1dCiAgICAgICAgdmlwX3VzZXJzID0gWwogICAgICAgICAgICByb3cgZm9yIHJvdyBp
biB1c2VycwogICAgICAgICAgICBpZiBub3Qgcm93WyJpc19hZG1pbiJdCiAgICAgICAgICAgIGFu
ZCAocm93WyJwcmlvcml0eSJdIGlmICJwcmlvcml0eSIgaW4gcm93LmtleXMoKSBlbHNlICJzdGFu
ZGFyZCIpID09ICJ2aXAiCiAgICAgICAgXQogICAgICAgIHN0ZF91c2VycyA9IFsKICAgICAgICAg
ICAgcm93IGZvciByb3cgaW4gdXNlcnMKICAgICAgICAgICAgaWYgbm90IHJvd1siaXNfYWRtaW4i
XQogICAgICAgICAgICBhbmQgKHJvd1sicHJpb3JpdHkiXSBpZiAicHJpb3JpdHkiIGluIHJvdy5r
ZXlzKCkgZWxzZSAic3RhbmRhcmQiKSAhPSAidmlwIgogICAgICAgIF0KICAgICAgICB3ZWlnaHRz
ID0gcW9zX3dlaWdodHNfZm9yKHFvc19wcm9maWxlKGNvbm4pKQogICAgICAgIHN5c19yYXRlID0g
bWF4KDEwLCB0b3RhbCAvLyAxMCkKICAgICAgICBhZG1pbl9yYXRlID0gbWF4KDEsICh0b3RhbCAq
IHdlaWdodHNbImFkbWluIl0pIC8vIDEwMCkKICAgICAgICB2aXBfcmF0ZSA9IG1heCgxLCAodG90
YWwgKiB3ZWlnaHRzWyJ2aXAiXSkgLy8gMTAwKQogICAgICAgIHN0ZF9yYXRlID0gbWF4KDEsIHRv
dGFsIC0gYWRtaW5fcmF0ZSAtIHZpcF9yYXRlKQoKICAgICAgICBtYXJrX3J1bGVzOiBsaXN0W3R1
cGxlW2xpc3RbaW50XSwgc3RyXV0gPSBbXQogICAgICAgIGFkbWluX3BvcnRzOiBsaXN0W2ludF0g
PSBbXQogICAgICAgIGZvciByb3cgaW4gYWRtaW5fdXNlcnM6CiAgICAgICAgICAgIGFkbWluX3Bv
cnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdykpCiAgICAgICAgaWYgYWRtaW5fcG9ydHM6CiAgICAg
ICAgICAgIG1hcmtfcnVsZXMuYXBwZW5kKChhZG1pbl9wb3J0cywgIjB4MjAwMCIpKQogICAgICAg
IGZvciBpZHgsIHJvdyBpbiBlbnVtZXJhdGUodmlwX3VzZXJzKToKICAgICAgICAgICAgbWFya19y
dWxlcy5hcHBlbmQoKHVzZXJfcG9ydHMocm93KSwgZiIweHsweDIxMDAgKyBpZHg6eH0iKSkKICAg
ICAgICBmb3IgaWR4LCByb3cgaW4gZW51bWVyYXRlKHN0ZF91c2Vycyk6CiAgICAgICAgICAgIG1h
cmtfcnVsZXMuYXBwZW5kKCh1c2VyX3BvcnRzKHJvdyksIGYiMHh7MHgyMjAwICsgaWR4Onh9Iikp
CgogICAgICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAg
ICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgICAgIGNvbnRpbnVl
CiAgICAgICAgICAgIGlmIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItTiIsIFRDX01BTkdM
RV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBy
dW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUYiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1G
YWxzZSkKICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1DIiwgIk9V
VFBVVCIsICItaiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9
IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUkiLCAiT1VU
UFVUIiwgIjEiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAg
ICAgZm9yIHBvcnRzLCBtYXJrX2hleCBpbiBtYXJrX3J1bGVzOgogICAgICAgICAgICAgICAgZm9y
IHBvcnQgaW4gcG9ydHM6CiAgICAgICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAg
ICAgICAgICBbCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0b29sLCAiLXQiLCAibWFuZ2xl
IiwgIi1BIiwgVENfTUFOR0xFX0NIQUlOLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIi1w
IiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHBvcnQpLAogICAgICAgICAgICAgICAgICAgICAgICAg
ICAgIi1qIiwgIk1BUksiLCAiLS1zZXQtbWFyayIsIG1hcmtfaGV4LAogICAgICAgICAgICAgICAg
ICAgICAgICBdLAogICAgICAgICAgICAgICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAg
ICAgICAgICAgICApCgogICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImRlbCIsICJkZXYiLCBp
ZmFjZSwgInJvb3QiXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgaWYgcnVuKFsidGMiLCAicWRpc2Mi
LCAiYWRkIiwgImRldiIsIGlmYWNlLCAicm9vdCIsICJoYW5kbGUiLCAiMToiLCAiaHRiIiwgImRl
ZmF1bHQiLCAiOTkiXSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAg
cmVtb3ZlX3R1aWNfdGNfbGltaXRzKCkKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgcnVuKAog
ICAgICAgICAgICBbInRjIiwgImNsYXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIs
ICIxOiIsICJjbGFzc2lkIiwgIjE6MSIsICJodGIiLCAicmF0ZSIsIGYie3RvdGFsfW1iaXQiLCAi
Y2VpbCIsIGYie3RvdGFsfW1iaXQiXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAg
KQogICAgICAgIHJ1bigKICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2Iiwg
aWZhY2UsICJwYXJlbnQiLCAiMToxIiwgImNsYXNzaWQiLCAiMTo5OSIsICJodGIiLCAicHJpbyIs
ICIwIiwgInJhdGUiLCBmIntzeXNfcmF0ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0s
CiAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICkKICAgICAgICAjIFRpZXIgMDogQWRt
aW4gKHByaW8gMCkKICAgICAgICBydW4oCiAgICAgICAgICAgIFsidGMiLCAiY2xhc3MiLCAiYWRk
IiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6MSIsICJjbGFzc2lkIiwgIjE6MTAiLCAiaHRi
IiwgInByaW8iLCAiMCIsICJyYXRlIiwgZiJ7YWRtaW5fcmF0ZX1tYml0IiwgImNlaWwiLCBmInt0
b3RhbH1tYml0Il0sCiAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICkKICAgICAgICBy
dW4oWyJ0YyIsICJxZGlzYyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToxMCIs
ICJoYW5kbGUiLCAiMTA6IiwgImZxX2NvZGVsIl0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bigK
ICAgICAgICAgICAgWyJ0YyIsICJmaWx0ZXIiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50
IiwgIjE6IiwgInByb3RvY29sIiwgImFsbCIsICJwcmlvIiwgIjEiLCAiaGFuZGxlIiwgIjB4MjAw
MCIsICJmdyIsICJmbG93aWQiLCAiMToxMCJdLAogICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAg
ICAgICApCiAgICAgICAgIyBUaWVyIDE6IFZJUCBwb29sIChwcmlvIDEpCiAgICAgICAgcnVuKAog
ICAgICAgICAgICBbInRjIiwgImNsYXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIs
ICIxOjEiLCAiY2xhc3NpZCIsICIxOjIwIiwgImh0YiIsICJwcmlvIiwgIjEiLCAicmF0ZSIsIGYi
e3ZpcF9yYXRlfW1iaXQiLCAiY2VpbCIsIGYie3RvdGFsfW1iaXQiXSwKICAgICAgICAgICAgY2hl
Y2s9RmFsc2UsCiAgICAgICAgKQogICAgICAgIGlmIHZpcF91c2VyczoKICAgICAgICAgICAgcGVy
X3ZpcF9yYXRlID0gbWF4KDEsIHZpcF9yYXRlIC8vIGxlbih2aXBfdXNlcnMpKQogICAgICAgICAg
ICBmb3IgaWR4LCByb3cgaW4gZW51bWVyYXRlKHZpcF91c2Vycyk6CiAgICAgICAgICAgICAgICBt
aW5vciA9IDB4MTAwICsgaWR4CiAgICAgICAgICAgICAgICBjbGFzc19pZCA9IGYiMTp7bWlub3I6
eH0iCiAgICAgICAgICAgICAgICBtYXJrX2hleCA9IGYiMHh7MHgyMTAwICsgaWR4Onh9IgogICAg
ICAgICAgICAgICAgZG93bl9tYnBzID0gaW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21i
cHMiIGluIHJvdy5rZXlzKCkgZWxzZSAwCiAgICAgICAgICAgICAgICBjZWlsX21icHMgPSBtaW4o
ZG93bl9tYnBzLCB0b3RhbCkgaWYgZG93bl9tYnBzID4gMCBlbHNlIHRvdGFsCiAgICAgICAgICAg
ICAgICB1c2VyX3JhdGUgPSBtaW4ocGVyX3ZpcF9yYXRlLCBjZWlsX21icHMpCiAgICAgICAgICAg
ICAgICBydW4oCiAgICAgICAgICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2
IiwgaWZhY2UsICJwYXJlbnQiLCAiMToyMCIsICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAi
cHJpbyIsICIxIiwgInJhdGUiLCBmInt1c2VyX3JhdGV9bWJpdCIsICJjZWlsIiwgZiJ7Y2VpbF9t
YnBzfW1iaXQiXSwKICAgICAgICAgICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAg
ICAgICkKICAgICAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImFkZCIsICJkZXYiLCBp
ZmFjZSwgInBhcmVudCIsIGNsYXNzX2lkLCAiaGFuZGxlIiwgZiJ7bWlub3I6eH06IiwgImZxX2Nv
ZGVsIl0sIGNoZWNrPUZhbHNlKQogICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAg
ICAgIFsidGMiLCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIs
ICJwcm90b2NvbCIsICJhbGwiLCAicHJpbyIsICIxIiwgImhhbmRsZSIsIG1hcmtfaGV4LCAiZnci
LCAiZmxvd2lkIiwgY2xhc3NfaWRdLAogICAgICAgICAgICAgICAgICAgIGNoZWNrPUZhbHNlLAog
ICAgICAgICAgICAgICAgKQogICAgICAgICMgVGllciAyOiBTdGFuZGFyZCBwb29sIChwcmlvIDIp
CiAgICAgICAgcnVuKAogICAgICAgICAgICBbInRjIiwgImNsYXNzIiwgImFkZCIsICJkZXYiLCBp
ZmFjZSwgInBhcmVudCIsICIxOjEiLCAiY2xhc3NpZCIsICIxOjMwIiwgImh0YiIsICJwcmlvIiwg
IjIiLCAicmF0ZSIsIGYie3N0ZF9yYXRlfW1iaXQiLCAiY2VpbCIsIGYie3RvdGFsfW1iaXQiXSwK
ICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQogICAgICAgIGlmIHN0ZF91c2VyczoK
ICAgICAgICAgICAgcGVyX3N0ZF9yYXRlID0gbWF4KDEsIHN0ZF9yYXRlIC8vIGxlbihzdGRfdXNl
cnMpKQogICAgICAgICAgICBmb3IgaWR4LCByb3cgaW4gZW51bWVyYXRlKHN0ZF91c2Vycyk6CiAg
ICAgICAgICAgICAgICBtaW5vciA9IDB4MjAwICsgaWR4CiAgICAgICAgICAgICAgICBjbGFzc19p
ZCA9IGYiMTp7bWlub3I6eH0iCiAgICAgICAgICAgICAgICBtYXJrX2hleCA9IGYiMHh7MHgyMjAw
ICsgaWR4Onh9IgogICAgICAgICAgICAgICAgZG93bl9tYnBzID0gaW50KHJvd1siZG93bl9tYnBz
Il0pIGlmICJkb3duX21icHMiIGluIHJvdy5rZXlzKCkgZWxzZSAwCiAgICAgICAgICAgICAgICBj
ZWlsX21icHMgPSBtaW4oZG93bl9tYnBzLCB0b3RhbCkgaWYgZG93bl9tYnBzID4gMCBlbHNlIHRv
dGFsCiAgICAgICAgICAgICAgICB1c2VyX3JhdGUgPSBtaW4ocGVyX3N0ZF9yYXRlLCBjZWlsX21i
cHMpCiAgICAgICAgICAgICAgICBydW4oCiAgICAgICAgICAgICAgICAgICAgWyJ0YyIsICJjbGFz
cyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMTozMCIsICJjbGFzc2lkIiwgY2xh
c3NfaWQsICJodGIiLCAicHJpbyIsICIyIiwgInJhdGUiLCBmInt1c2VyX3JhdGV9bWJpdCIsICJj
ZWlsIiwgZiJ7Y2VpbF9tYnBzfW1iaXQiXSwKICAgICAgICAgICAgICAgICAgICBjaGVjaz1GYWxz
ZSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwg
ImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsIGNsYXNzX2lkLCAiaGFuZGxlIiwgZiJ7bWlu
b3I6eH06IiwgImZxX2NvZGVsIl0sIGNoZWNrPUZhbHNlKQogICAgICAgICAgICAgICAgcnVuKAog
ICAgICAgICAgICAgICAgICAgIFsidGMiLCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwg
InBhcmVudCIsICIxOiIsICJwcm90b2NvbCIsICJhbGwiLCAicHJpbyIsICIxIiwgImhhbmRsZSIs
IG1hcmtfaGV4LCAiZnciLCAiZmxvd2lkIiwgY2xhc3NfaWRdLAogICAgICAgICAgICAgICAgICAg
IGNoZWNrPUZhbHNlLAogICAgICAgICAgICAgICAgKQogICAgICAgIHJldHVybgoKICAgICMgUW9T
IGRpc2FibGVkOiBkZWdyYWRlIHRvIHBlci11c2VyIFRVSUMgSFRCIGNhcHMgb25seSBmb3Igbm9u
LWFkbWluIHVzZXJzIHdpdGggZG93bl9tYnBzID4gMC4KICAgIGxpbWl0ZWQgPSBbCiAgICAgICAg
cm93CiAgICAgICAgZm9yIHJvdyBpbiB1c2VycwogICAgICAgIGlmIG5vdCByb3dbImlzX2FkbWlu
Il0KICAgICAgICBhbmQgcm93WyJ0dWljX3BvcnQiXQogICAgICAgIGFuZCAoImRvd25fbWJwcyIg
aW4gcm93LmtleXMoKSBhbmQgaW50KHJvd1siZG93bl9tYnBzIl0pID4gMCkKICAgIF0KICAgIGlm
IG5vdCBsaW1pdGVkOgogICAgICAgIHJlbW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgcmV0
dXJuCiAgICBpZmFjZSA9IGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKQogICAgaWYgbm90IGlm
YWNlIG9yIG5vdCBjb21tYW5kX2V4aXN0cygidGMiKToKICAgICAgICByZXR1cm4KICAgIGZvciB0
b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRf
ZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGlmIHJ1bihbdG9vbCwg
Ii10IiwgIm1hbmdsZSIsICItTiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1
cm5jb2RlICE9IDA6CiAgICAgICAgICAgIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItRiIs
IFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKQogICAgICAgIGlmIHJ1bihbdG9vbCwgIi10
IiwgIm1hbmdsZSIsICItQyIsICJPVVRQVVQiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVj
az1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJt
YW5nbGUiLCAiLUkiLCAiT1VUUFVUIiwgIjEiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVj
az1GYWxzZSkKICAgICAgICBmb3IgaWR4LCByb3cgaW4gZW51bWVyYXRlKGxpbWl0ZWQpOgogICAg
ICAgICAgICBtYXJrX2hleCA9IGYiMHh7VENfTUFSS19CQVNFICsgaWR4Onh9IgogICAgICAgICAg
ICBydW4oCiAgICAgICAgICAgICAgICBbCiAgICAgICAgICAgICAgICAgICAgdG9vbCwgIi10Iiwg
Im1hbmdsZSIsICItQSIsIFRDX01BTkdMRV9DSEFJTiwKICAgICAgICAgICAgICAgICAgICAiLXAi
LCAidWRwIiwgIi0tc3BvcnQiLCBzdHIocm93WyJ0dWljX3BvcnQiXSksCiAgICAgICAgICAgICAg
ICAgICAgIi1qIiwgIk1BUksiLCAiLS1zZXQtbWFyayIsIG1hcmtfaGV4LAogICAgICAgICAgICAg
ICAgXSwKICAgICAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICAgICApCiAgICBydW4o
WyJ0YyIsICJxZGlzYyIsICJkZWwiLCAiZGV2IiwgaWZhY2UsICJyb290Il0sIGNoZWNrPUZhbHNl
KQogICAgaWYgcnVuKFsidGMiLCAicWRpc2MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicm9vdCIs
ICJoYW5kbGUiLCAiMToiLCAiaHRiIiwgImRlZmF1bHQiLCAiMSJdLCBjaGVjaz1GYWxzZSkucmV0
dXJuY29kZSAhPSAwOgogICAgICAgIHJlbW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgcmV0
dXJuCiAgICBydW4oWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQi
LCAiMToiLCAiY2xhc3NpZCIsICIxOjEiLCAiaHRiIiwgInJhdGUiLCAiMTBnYml0IiwgImNlaWwi
LCAiMTBnYml0Il0sIGNoZWNrPUZhbHNlKQogICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZShs
aW1pdGVkKToKICAgICAgICBkb3duX21icHMgPSBpbnQocm93WyJkb3duX21icHMiXSkKICAgICAg
ICBjbGFzc19pZCA9IGYiMTp7MHgxMCArIGlkeDp4fSIKICAgICAgICBtYXJrX2hleCA9IGYiMHh7
VENfTUFSS19CQVNFICsgaWR4Onh9IgogICAgICAgIHJhdGUgPSBmIntkb3duX21icHN9bWJpdCIK
ICAgICAgICBydW4oCiAgICAgICAgICAgIFsKICAgICAgICAgICAgICAgICJ0YyIsICJjbGFzcyIs
ICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToiLAogICAgICAgICAgICAgICAgImNs
YXNzaWQiLCBjbGFzc19pZCwgImh0YiIsICJyYXRlIiwgcmF0ZSwgImNlaWwiLCByYXRlLAogICAg
ICAgICAgICBdLAogICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICApCiAgICAgICAgcnVu
KAogICAgICAgICAgICBbCiAgICAgICAgICAgICAgICAidGMiLCAiZmlsdGVyIiwgImFkZCIsICJk
ZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsCiAgICAgICAgICAgICAgICAicHJvdG9jb2wiLCAi
YWxsIiwgInByaW8iLCAiMSIsICJoYW5kbGUiLCBtYXJrX2hleCwKICAgICAgICAgICAgICAgICJm
dyIsICJmbG93aWQiLCBjbGFzc19pZCwKICAgICAgICAgICAgXSwKICAgICAgICAgICAgY2hlY2s9
RmFsc2UsCiAgICAgICAgKQoKCnN5bmNfdHVpY190Y19saW1pdHMgPSBzeW5jX3Fvc19hbmRfdGNf
bGltaXRzCgoKZGVmIHJlYWRfY291bnRlcnMoKSAtPiB0dXBsZVtkaWN0W2ludCwgZGljdFtzdHIs
IGludF1dLCBzZXRbdHVwbGVbaW50LCBzdHJdXV06CiAgICBnbG9iYWwgX2xhc3RfZmFtaWx5X2Nv
dW50ZXJzCiAgICB0b3RhbHM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQogICAgZmFt
aWx5X3RvdGFsczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSA9IHt9CiAgICBzZWVuOiBzZXRb
dHVwbGVbaW50LCBzdHJdXSA9IHNldCgpCiAgICBwYXR0ZXJuID0gcmUuY29tcGlsZShyIl5cW1sw
LTldKzooWzAtOV0rKVxdLiotLWNvbW1lbnRccytcIj9TQlU6KFswLTldKyk6KHVwfGRvd24pXCI/
IikKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMtc2F2ZSIsICJpcDZ0YWJsZXMtc2F2ZSIpOgog
ICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUK
ICAgICAgICBmYW1pbHkgPSAidjQiIGlmIHRvb2wgPT0gImlwdGFibGVzLXNhdmUiIGVsc2UgInY2
IgogICAgICAgIHJlc3VsdCA9IHJ1bihbdG9vbCwgIi1jIiwgIi10IiwgImZpbHRlciJdLCBjaGVj
az1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGZvciBsaW5lIGluIHJlc3VsdC5zdGRvdXQu
c3BsaXRsaW5lcygpOgogICAgICAgICAgICBtYXRjaCA9IHBhdHRlcm4uc2VhcmNoKGxpbmUpCiAg
ICAgICAgICAgIGlmIG5vdCBtYXRjaDoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAg
ICAgIGNvdW50LCB1c2VyX2lkLCBkaXJlY3Rpb24gPSBpbnQobWF0Y2guZ3JvdXAoMSkpLCBpbnQo
bWF0Y2guZ3JvdXAoMikpLCBtYXRjaC5ncm91cCgzKQogICAgICAgICAgICB0b3RhbHMuc2V0ZGVm
YXVsdCh1c2VyX2lkLCB7InVwIjogMCwgImRvd24iOiAwfSlbZGlyZWN0aW9uXSArPSBjb3VudAog
ICAgICAgICAgICBmYW1pbHlfdG90YWxzLnNldGRlZmF1bHQodXNlcl9pZCwgeyJ2NCI6IDAsICJ2
NiI6IDB9KVtmYW1pbHldICs9IGNvdW50CiAgICAgICAgICAgIHNlZW4uYWRkKCh1c2VyX2lkLCBk
aXJlY3Rpb24pKQogICAgX2xhc3RfZmFtaWx5X2NvdW50ZXJzID0gZmFtaWx5X3RvdGFscwogICAg
cmV0dXJuIHRvdGFscywgc2VlbgoKCmRlZiB1cGRhdGVfYWNjZXNzX3N0YWNrcygKICAgIGZhbWls
eV9jb3VudGVyczogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSwKICAgIHVzZXJfaWRzOiBsaXN0
W2ludF0sCiAgICBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUsCikgLT4gTm9uZToKICAgIG1vbWVu
dCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9mZiA9
IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRTCiAgICBmb3IgdWlkIGluIHVzZXJfaWRzOgog
ICAgICAgIGN1ciA9IGZhbWlseV9jb3VudGVycy5nZXQodWlkLCB7InY0IjogMCwgInY2IjogMH0p
CiAgICAgICAgY3VyX3Y0ID0gaW50KGN1ci5nZXQoInY0IiwgMCkpCiAgICAgICAgY3VyX3Y2ID0g
aW50KGN1ci5nZXQoInY2IiwgMCkpCiAgICAgICAgcHJldiA9IF9zdGFja19wcmV2X2NvdW50ZXJz
LmdldCh1aWQpCiAgICAgICAgaWYgcHJldiBpcyBub3QgTm9uZToKICAgICAgICAgICAgZHY0ID0g
Y3VyX3Y0IC0gcHJldlsidjQiXSBpZiBjdXJfdjQgPj0gcHJldlsidjQiXSBlbHNlIGN1cl92NAog
ICAgICAgICAgICBkdjYgPSBjdXJfdjYgLSBwcmV2WyJ2NiJdIGlmIGN1cl92NiA+PSBwcmV2WyJ2
NiJdIGVsc2UgY3VyX3Y2CiAgICAgICAgZWxzZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0CiAg
ICAgICAgICAgIGR2NiA9IGN1cl92NgogICAgICAgIF9zdGFja19wcmV2X2NvdW50ZXJzW3VpZF0g
PSB7InY0IjogY3VyX3Y0LCAidjYiOiBjdXJfdjZ9CiAgICAgICAgZW50cmllcyA9IFtpdGVtIGZv
ciBpdGVtIGluIF9zdGFja193aW5kb3cuZ2V0KHVpZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0b2Zm
XQogICAgICAgIGlmIGR2NCA+IDAgb3IgZHY2ID4gMDoKICAgICAgICAgICAgZW50cmllcy5hcHBl
bmQoKG1vbWVudCwgZHY0LCBkdjYpKQogICAgICAgIF9zdGFja193aW5kb3dbdWlkXSA9IGVudHJp
ZXMKICAgICAgICBzdW1fdjQgPSBzdW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAg
ICAgIHN1bV92NiA9IHN1bShpdGVtWzJdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICAgICAgaWYg
c3VtX3Y0ID4gMCBhbmQgc3VtX3Y2ID4gMDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNr
W3VpZF0gPSAiZHVhbCIKICAgICAgICBlbGlmIHN1bV92NiA+IDA6CiAgICAgICAgICAgIF9sYXN0
X2FjY2Vzc19zdGFja1t1aWRdID0gImlwdjYiCiAgICAgICAgZWxpZiBzdW1fdjQgPiAwOgogICAg
ICAgICAgICBfbGFzdF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJpcHY0IgoKCmRlZiBnZXRfdXNlcl9h
Y2Nlc3Nfc3RhY2sodXNlcl9pZDogaW50LCBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUpIC0+IHR1
cGxlW3N0ciwgc3RyXToKICAgIG1vbWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5v
bmUgZWxzZSBub3cKICAgIGN1dG9mZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRTCiAg
ICBlbnRyaWVzID0gW2l0ZW0gZm9yIGl0ZW0gaW4gX3N0YWNrX3dpbmRvdy5nZXQodXNlcl9pZCwg
W10pIGlmIGl0ZW1bMF0gPj0gY3V0b2ZmXQogICAgaWYgdXNlcl9pZCBpbiBfc3RhY2tfd2luZG93
OgogICAgICAgIF9zdGFja193aW5kb3dbdXNlcl9pZF0gPSBlbnRyaWVzCiAgICBzdW1fdjQgPSBz
dW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAgc3VtX3Y2ID0gc3VtKGl0ZW1bMl0g
Zm9yIGl0ZW0gaW4gZW50cmllcykKICAgIGlmIHN1bV92NCA+IDAgYW5kIHN1bV92NiA+IDA6CiAg
ICAgICAgc3RhY2sgPSAiZHVhbCIKICAgIGVsaWYgc3VtX3Y2ID4gMDoKICAgICAgICBzdGFjayA9
ICJpcHY2IgogICAgZWxpZiBzdW1fdjQgPiAwOgogICAgICAgIHN0YWNrID0gImlwdjQiCiAgICBl
bHNlOgogICAgICAgIHN0YWNrID0gImlkbGUiCiAgICByZXR1cm4gc3RhY2ssIF9sYXN0X2FjY2Vz
c19zdGFjay5nZXQodXNlcl9pZCwgIiIpCgoKZGVmIHJvbGxvdmVyX21vbnRobHlfdXNhZ2UoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiB0dXBsZVtib29sLCBib29sXToKICAgICIiIlJlc2V0
IG1vbnRobHkgdXNhZ2Ugb25jZSB3aGVuIHRoZSBVVEMrOCBiaWxsaW5nIGN5Y2xlIGNoYW5nZXMu
CgogICAgUmV0dXJucyAocm9sbGVkX292ZXIsIHVzZXJzX3N0YXRlX2NoYW5nZWQpLgogICAgIiIi
CiAgICBjdXJyZW50ID0gY3VycmVudF9iaWxsaW5nX2N5Y2xlKGNvbm4pCiAgICByb3cgPSBjb25u
LmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoVFJBRkZJQ19N
T05USF9NRVRBX0tFWSwpKS5mZXRjaG9uZSgpCiAgICBwcmV2aW91cyA9IHJvd1sidmFsdWUiXSBp
ZiByb3cgaXMgbm90IE5vbmUgZWxzZSBjdXJyZW50CiAgICBpZiBwcmV2aW91cyA9PSBjdXJyZW50
OgogICAgICAgIHJldHVybiBGYWxzZSwgRmFsc2UKICAgIHN0YW1wID0gbm93X2lzbygpCiAgICB0
b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRF
IHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9MCxkb3dubG9hZF9ieXRlcz0wLAogICAgICAgICAgIGxh
c3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0X2Rvd25sb2FkX2NvdW50ZXI9MCx1cGRhdGVkX2F0PT8i
IiIsCiAgICAgICAgKHN0YW1wLCksCiAgICApCiAgICAjIEF1dG8tcmVlbmFibGUgT05MWSBub24t
YWRtaW4gdXNlcnMgZGlzYWJsZWQgZHVlIHRvIHF1b3RhIHdobyBhcmUgbm90IGV4cGlyZWQuCiAg
ICBjdXJzb3IgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCBlbmFi
bGVkPTEsIGRpc2FibGVkX3JlYXNvbj0nJywgdXBkYXRlZF9hdD0/CiAgICAgICAgICAgV0hFUkUg
aXNfYWRtaW49MCBBTkQgZW5hYmxlZD0wIEFORCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJwogICAg
ICAgICAgICAgQU5EIChleHBpcmVzX2F0PScnIE9SIGV4cGlyZXNfYXQ+PT8pIiIiLAogICAgICAg
IChzdGFtcCwgdG9kYXkpLAogICAgKQogICAgcmVlbmFibGVkID0gY3Vyc29yLnJvd2NvdW50ID4g
MAogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkg
VkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZh
bHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgY3Vy
cmVudCksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29u
bikKICAgIHJldHVybiBUcnVlLCByZWVuYWJsZWQKCgpkZWYgZW5mb3JjZV91c2VyX3BvbGljaWVz
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gdHVwbGVbYm9vbCwgbGlzdFtpbnRdXToKICAg
ICIiIkVuZm9yY2UgZXhwaXJ5IGFuZCBvdmVyLXF1b3RhIGF1dG8tZGlzYWJsZSBwb2xpY2llcyBv
biBub24tYWRtaW4gdXNlcnMuIiIiCiAgICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBhdXRv
X2Rpc2FibGUgPSBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uKQogICAgc3RhbXAgPSBub3df
aXNvKCkKICAgIGNoYW5nZWQgPSBGYWxzZQogICAgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRdID0g
W10KICAgIGZvciByb3cgaW4gYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIGlmIHJvd1siaXNfYWRt
aW4iXSBvciBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAg
aWYgaXNfdXNlcl9leHBpcmVkKHJvdywgdG9kYXkpOgogICAgICAgICAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTAsIGRpc2FibGVkX3Jl
YXNvbj0nZXhwaXJlZCcsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAg
IChzdGFtcCwgcm93WyJpZCJdKSwKICAgICAgICAgICAgKQogICAgICAgICAgICBjaGFuZ2VkID0g
VHJ1ZQogICAgICAgICAgICByZW1vdmVkX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdywgaW5j
bHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHVzZWQg
PSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAgICAgaWYg
YXV0b19kaXNhYmxlIGFuZCByb3dbInF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49IHJvd1si
cXVvdGFfYnl0ZXMiXToKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAg
IlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0wLCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJywgdXBk
YXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgKHN0YW1wLCByb3dbImlkIl0p
LAogICAgICAgICAgICApCiAgICAgICAgICAgIGNoYW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJl
bW92ZWRfcG9ydHMuZXh0ZW5kKHVzZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1
ZSkpCiAgICBpZiBjaGFuZ2VkOgogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiBjaGFu
Z2VkLCByZW1vdmVkX3BvcnRzCgoKZGVmIG1heWJlX3JlY292ZXJfdXNlcihjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIHJvdzogc3FsaXRlMy5Sb3cpIC0+IGJvb2w6CiAgICAiIiJBdXRvLXJlZW5h
YmxlIGEgdXNlciBkaXNhYmxlZCBieSBxdW90YS9leHBpcnkgb25jZSB0aGUgYmxvY2tpbmcgY29u
ZGl0aW9uIGlzIHJlc29sdmVkLiIiIgogICAgaWYgcm93WyJpc19hZG1pbiJdIG9yIHJvd1siZW5h
YmxlZCJdOgogICAgICAgIHJldHVybiBGYWxzZQogICAgcmVhc29uID0gcm93WyJkaXNhYmxlZF9y
ZWFzb24iXQogICAgaWYgcmVhc29uIG5vdCBpbiB7InF1b3RhIiwgImV4cGlyZWQifToKICAgICAg
ICByZXR1cm4gRmFsc2UKICAgIGlmIGlzX3VzZXJfZXhwaXJlZChyb3cpOgogICAgICAgIHJldHVy
biBGYWxzZQogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5
dGVzIl0KICAgIG92ZXJfcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49
IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgaWYgcmVhc29uID09ICJxdW90YSIgYW5kIG92ZXJfcXVv
dGE6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiByZWFzb24gPT0gImV4cGlyZWQiIGFuZCBh
dXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uKSBhbmQgb3Zlcl9xdW90YToKICAgICAgICBjb25u
LmV4ZWN1dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRpc2FibGVkX3JlYXNvbj0n
cXVvdGEnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgIChub3dfaXNvKCks
IHJvd1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICByZXR1
cm4gRmFsc2UKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFi
bGVkPTEsIGRpc2FibGVkX3JlYXNvbj0nJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAg
ICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBy
ZXR1cm4gVHJ1ZQoKCmRlZiBjb2xsZWN0X3VzYWdlKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uLCAqLCByZW5kZXI6IGJvb2wgPSBUcnVlLCBlbmZvcmNlX3BvbGljeTogYm9vbCA9IFRydWUK
KSAtPiBOb25lOgogICAgc3RhdGVfY2hhbmdlZCA9IEZhbHNlCiAgICByZW1vdmVkX3BvcnRzOiBs
aXN0W2ludF0gPSBbXQogICAgaWYgZW5mb3JjZV9wb2xpY3k6CiAgICAgICAgX3JvbGxlZF9vdmVy
LCByZWVuYWJsZWQgPSByb2xsb3Zlcl9tb250aGx5X3VzYWdlKGNvbm4pCiAgICAgICAgaWYgcmVl
bmFibGVkOgogICAgICAgICAgICBzdGF0ZV9jaGFuZ2VkID0gVHJ1ZQogICAgY291bnRlcnMsIHNl
ZW4gPSByZWFkX2NvdW50ZXJzKCkKICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAgICB1
cGRhdGVfYWNjZXNzX3N0YWNrcyhfbGFzdF9mYW1pbHlfY291bnRlcnMsIFtpbnQocm93WyJpZCJd
KSBmb3Igcm93IGluIHVzZXJzXSkKICAgIHdyb3RlX3VzYWdlID0gRmFsc2UKICAgIHRvZGF5X2Nu
ID0gdG9kYXlfY25fc3RyKCkKICAgIGZvciByb3cgaW4gdXNlcnM6CiAgICAgICAgY3VycmVudCA9
IGNvdW50ZXJzLmdldChyb3dbImlkIl0sIHsidXAiOiAwLCAiZG93biI6IDB9KQogICAgICAgIG9s
ZF91cCA9IHJvd1sibGFzdF91cGxvYWRfY291bnRlciJdCiAgICAgICAgb2xkX2Rvd24gPSByb3db
Imxhc3RfZG93bmxvYWRfY291bnRlciJdCiAgICAgICAgZGVsdGFfdXAgPSBjdXJyZW50WyJ1cCJd
IC0gb2xkX3VwIGlmIGN1cnJlbnRbInVwIl0gPj0gb2xkX3VwIGVsc2UgY3VycmVudFsidXAiXQog
ICAgICAgIGRlbHRhX2Rvd24gPSBjdXJyZW50WyJkb3duIl0gLSBvbGRfZG93biBpZiBjdXJyZW50
WyJkb3duIl0gPj0gb2xkX2Rvd24gZWxzZSBjdXJyZW50WyJkb3duIl0KICAgICAgICBpZiBkZWx0
YV91cCA9PSAwIGFuZCBkZWx0YV9kb3duID09IDAgYW5kIGN1cnJlbnRbInVwIl0gPT0gb2xkX3Vw
IGFuZCBjdXJyZW50WyJkb3duIl0gPT0gb2xkX2Rvd246CiAgICAgICAgICAgIGNvbnRpbnVlCiAg
ICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVwbG9h
ZF9ieXRlcz11cGxvYWRfYnl0ZXMrPywgZG93bmxvYWRfYnl0ZXM9ZG93bmxvYWRfYnl0ZXMrPywK
ICAgICAgICAgICAgICAgbGFzdF91cGxvYWRfY291bnRlcj0/LCBsYXN0X2Rvd25sb2FkX2NvdW50
ZXI9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iIiIsCiAgICAgICAgICAgIChkZWx0YV91cCwg
ZGVsdGFfZG93biwgY3VycmVudFsidXAiXSwgY3VycmVudFsiZG93biJdLCBub3dfaXNvKCksIHJv
d1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGlmIGRlbHRhX3VwID4gMCBvciBkZWx0YV9kb3du
ID4gMDoKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIiIiSU5TRVJU
IElOVE8gZGFpbHlfdXNhZ2UoZGF5LCB1c2VyX2lkLCB1cGxvYWRfYnl0ZXMsIGRvd25sb2FkX2J5
dGVzKQogICAgICAgICAgICAgICAgICAgVkFMVUVTICg/LCA/LCA/LCA/KQogICAgICAgICAgICAg
ICAgICAgT04gQ09ORkxJQ1QoZGF5LCB1c2VyX2lkKSBETyBVUERBVEUgU0VUCiAgICAgICAgICAg
ICAgICAgICAgICAgdXBsb2FkX2J5dGVzID0gdXBsb2FkX2J5dGVzICsgZXhjbHVkZWQudXBsb2Fk
X2J5dGVzLAogICAgICAgICAgICAgICAgICAgICAgIGRvd25sb2FkX2J5dGVzID0gZG93bmxvYWRf
Ynl0ZXMgKyBleGNsdWRlZC5kb3dubG9hZF9ieXRlcyIiIiwKICAgICAgICAgICAgICAgICh0b2Rh
eV9jbiwgcm93WyJpZCJdLCBkZWx0YV91cCwgZGVsdGFfZG93biksCiAgICAgICAgICAgICkKICAg
ICAgICB3cm90ZV91c2FnZSA9IFRydWUKICAgIGlmIHdyb3RlX3VzYWdlOgogICAgICAgIGNvbm4u
Y29tbWl0KCkKICAgIGlmIGVuZm9yY2VfcG9saWN5OgogICAgICAgIGN1dG9mZl9kYXkgPSAoCiAg
ICAgICAgICAgIGR0LmRhdGUuZnJvbWlzb2Zvcm1hdCh0b2RheV9jbikgLSBkdC50aW1lZGVsdGEo
ZGF5cz1EQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZUykKICAgICAgICApLmlzb2Zvcm1hdCgpCiAg
ICAgICAgcHJ1bmVkID0gY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBkYWlseV91c2FnZSBXSEVS
RSBkYXkgPCA/IiwgKGN1dG9mZl9kYXksKSkKICAgICAgICBpZiBwcnVuZWQucm93Y291bnQgPiAw
OgogICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgZXhwZWN0ZWQgPSB7KHJvd1siaWQi
XSwgZGlyZWN0aW9uKSBmb3Igcm93IGluIHVzZXJzIGZvciBkaXJlY3Rpb24gaW4gKCJ1cCIsICJk
b3duIil9CiAgICAgICAgaWYgbm90IGV4cGVjdGVkLmlzc3Vic2V0KHNlZW4pOgogICAgICAgICAg
ICBmb3Igcm93IGluIHVzZXJzOgogICAgICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0
cyhyb3cpOgogICAgICAgICAgICAgICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgICAgICAg
ICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICAgICAgICAgIHN5bmNfcW9zX2FuZF90Y19s
aW1pdHMoY29ubikKICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcG9saWN5X3JlbW92ZWRfcG9ydHMg
PSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoK
ICAgICAgICAgICAgc3RhdGVfY2hhbmdlZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0
cy5leHRlbmQocG9saWN5X3JlbW92ZWRfcG9ydHMpCiAgICBpZiBzdGF0ZV9jaGFuZ2VkOgogICAg
ICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5v
bmUpCiAgICBlbGlmIHJlbmRlciBhbmQgYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRlcl9z
dWJzY3JpcHRpb25zKGNvbm4pCgoKX3JlbG9hZF9sb2NhbCA9IHRocmVhZGluZy5sb2NhbCgpCl9y
ZWxvYWRfdGltZXJfbG9jayA9IHRocmVhZGluZy5Mb2NrKCkKX3JlbG9hZF90aW1lcjogdGhyZWFk
aW5nLlRpbWVyIHwgTm9uZSA9IE5vbmUKCgpkZWYgcmVsb2FkX3NpbmdfYm94KCkgLT4gTm9uZToK
ICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBpZiBjb21tYW5kX2V4aXN0cygic3lz
dGVtY3RsIik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsic3lzdGVtY3RsIiwgInJlbG9hZCIsICJz
aW5nLWJveCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAw
OgogICAgICAgICAgICBydW4oWyJzeXN0ZW1jdGwiLCAicmVzdGFydCIsICJzaW5nLWJveCJdKQog
ICAgZWxzZToKICAgICAgICByZXN1bHQgPSBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmctYm94Iiwg
InJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAw
OgogICAgICAgICAgICBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmctYm94IiwgInJlc3RhcnQiXSkK
CgpkZWYgc2NoZWR1bGVfZGVmZXJyZWRfc2luZ19ib3hfcmVsb2FkKGRlbGF5X3NlY29uZHM6IGZs
b2F0ID0gMC4zNSkgLT4gTm9uZToKICAgICIiIlJlbG9hZCBzaW5nLWJveCBzaG9ydGx5IGFmdGVy
IEhUVFAgcmVzcG9uc2UgZmluaXNoZXMgZmx1c2hpbmcuCgogICAgV2hlbiBhbiBhZG1pbmlzdHJh
dG9yIGFjY2Vzc2VzIHRoZSB3ZWIgY29uc29sZSB0aHJvdWdoIHRoZSBWUFMncyBvd24gcHJveHks
CiAgICByZWxvYWRpbmcgc2luZy1ib3ggc3luY2hyb25vdXNseSBpbnNpZGUgYSB3cml0ZSBoYW5k
bGVyIGRyb3BzIHRoZSBpbi1mbGlnaHQKICAgIEhUVFAgcmVzcG9uc2UgYW5kIGNhdXNlcyB0aGUg
YnJvd3Nlci9wcm94eSB0byB0cmFuc3BhcmVudGx5IHJlcGxheSBQT1NUL0RFTEVURQogICAgcmVx
dWVzdHMgKG1hbmlmZXN0aW5nIGFzIHNwdXJpb3VzIDQwOS80MDQgZXJyb3JzKS4KICAgICIiIgog
ICAgZ2xvYmFsIF9yZWxvYWRfdGltZXIKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCgog
ICAgZGVmIF9ydW5fcmVsb2FkKCkgLT4gTm9uZToKICAgICAgICBnbG9iYWwgX3JlbG9hZF90aW1l
cgogICAgICAgIHdpdGggX3JlbG9hZF90aW1lcl9sb2NrOgogICAgICAgICAgICBfcmVsb2FkX3Rp
bWVyID0gTm9uZQogICAgICAgIHRyeToKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToK
ICAgICAgICAgICAgICAgIHJlbG9hZF9zaW5nX2JveCgpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
bjoKICAgICAgICAgICAgcGFzcwoKICAgIHdpdGggX3JlbG9hZF90aW1lcl9sb2NrOgogICAgICAg
IGlmIF9yZWxvYWRfdGltZXIgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIF9yZWxvYWRfdGltZXIu
Y2FuY2VsKCkKICAgICAgICB0aW1lciA9IHRocmVhZGluZy5UaW1lcihkZWxheV9zZWNvbmRzLCBf
cnVuX3JlbG9hZCkKICAgICAgICB0aW1lci5kYWVtb24gPSBUcnVlCiAgICAgICAgX3JlbG9hZF90
aW1lciA9IHRpbWVyCiAgICAgICAgdGltZXIuc3RhcnQoKQoKCmRlZiB2YWxpZGF0ZV9hbmRfcmVs
b2FkKCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICByZXN1bHQg
PSBydW4oW3N0cihTSU5HX0JPWCksICJjaGVjayIsICItQyIsIHN0cihDT05GX0RJUildLCBjaGVj
az1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJzaW5nLWJveCDphY3nva7mo4Dmn6XlpLHotKXvvJpc
bntyZXN1bHQuc3RkZXJyLnN0cmlwKCl9IikKICAgIGlmIGdldGF0dHIoX3JlbG9hZF9sb2NhbCwg
ImRlZmVyIiwgRmFsc2UpOgogICAgICAgIF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IFRydWUKICAg
ICAgICByZXR1cm4KICAgIHJlbG9hZF9zaW5nX2JveCgpCgoKZGVmIGFwcGx5X3J1bnRpbWUoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gfCBOb25lID0g
Tm9uZSkgLT4gTm9uZToKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICByZW5kZXJfaW5i
b3VuZHMoY29ubikKICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICB2YWxpZGF0ZV9h
bmRfcmVsb2FkKCkKICAgIGZvciBwb3J0IGluIHJlbW92ZWRfcG9ydHMgb3IgW106CiAgICAgICAg
ZmlyZXdhbGxfY2xvc2UocG9ydCkKICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgog
ICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAgZmlyZXdhbGxf
b3Blbihwb3J0KQogICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICBzeW5jX3Fvc19hbmRf
dGNfbGltaXRzKGNvbm4pCgoKZGVmIGdldF91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwg
dXNlcm5hbWU6IHN0cikgLT4gc3FsaXRlMy5Sb3c6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNF
TEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9u
ZSgpCiAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjm
iLfkuI3lrZjlnKjvvJp7dXNlcm5hbWV9IikKICAgIHJldHVybiByb3cKCgpkZWYgdXNlcl9saW5r
KHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFz
ZV91cmwoKX0vdXNlci97cm93Wyd0b2tlbiddfS9jbGFzaC1jYW1wdXMtZnJlZSIKCgpBRE1JTl9M
T0dJTl9UVExfU0VDT05EUyA9IDMwMApBRE1JTl9TRVNTSU9OX1RUTF9TRUNPTkRTID0gMzAgKiA4
NjQwMApBRE1JTl9TRVNTSU9OX0NPT0tJRSA9ICJzYl9hZG1pbl9zZXNzaW9uIgoKCmRlZiBhZG1p
bl9wYWdlX2xpbmsoX3Jvdzogc3FsaXRlMy5Sb3cgfCBOb25lID0gTm9uZSkgLT4gc3RyOgogICAg
cmV0dXJuIGYie3N1YnNjcmlwdGlvbl9iYXNlX3VybCgpfS9hZG1pbiIKCgpkZWYgY3JlYXRlX2Fk
bWluX2xvZ2luX3Rva2VuKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdHRsX3NlY29uZHM6IGlu
dCA9IEFETUlOX0xPR0lOX1RUTF9TRUNPTkRTKSAtPiBzdHI6CiAgICBub3dfdHMgPSBpbnQodGlt
ZS50aW1lKCkpCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX2xvZ2luX3Rva2Vu
cyBXSEVSRSBleHBpcmVzX2F0IDw9ID8iLCAobm93X3RzLCkpCiAgICB0b2tlbiA9IHNlY3JldHMu
dG9rZW5faGV4KDMyKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBhZG1p
bl9sb2dpbl90b2tlbnModG9rZW4sIGV4cGlyZXNfYXQsIGNyZWF0ZWRfYXQpIFZBTFVFUyAoPywg
PywgPykiLAogICAgICAgICh0b2tlbiwgbm93X3RzICsgdHRsX3NlY29uZHMsIG5vd19pc28oKSks
CiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gdG9rZW4KCgpkZWYgY29uc3VtZV9h
ZG1pbl9sb2dpbl90b2tlbihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHRva2VuOiBzdHIpIC0+
IHN0ciB8IE5vbmU6CiAgICBpZiBub3QgVE9LRU5fUkUuZnVsbG1hdGNoKHRva2VuKToKICAgICAg
ICByZXR1cm4gTm9uZQogICAgbm93X3RzID0gaW50KHRpbWUudGltZSgpKQogICAgY29ubi5leGVj
dXRlKCJERUxFVEUgRlJPTSBhZG1pbl9sb2dpbl90b2tlbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/
IiwgKG5vd190cywpKQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9zZXNzaW9u
cyBXSEVSRSBleHBpcmVzX2F0IDw9ID8iLCAobm93X3RzLCkpCiAgICByb3cgPSBjb25uLmV4ZWN1
dGUoCiAgICAgICAgIlNFTEVDVCB0b2tlbiBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSB0
b2tlbj0/IEFORCBleHBpcmVzX2F0ID4gPyIsCiAgICAgICAgKHRva2VuLCBub3dfdHMpLAogICAg
KS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICBjb25uLmNvbW1pdCgpCiAg
ICAgICAgcmV0dXJuIE5vbmUKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9n
aW5fdG9rZW5zIFdIRVJFIHRva2VuPT8iLCAodG9rZW4sKSkKICAgIHNlc3Npb25faWQgPSBzZWNy
ZXRzLnRva2VuX2hleCgzMikKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8g
YWRtaW5fc2Vzc2lvbnMoc2Vzc2lvbl9pZCwgZXhwaXJlc19hdCwgY3JlYXRlZF9hdCkgVkFMVUVT
ICg/LCA/LCA/KSIsCiAgICAgICAgKHNlc3Npb25faWQsIG5vd190cyArIEFETUlOX1NFU1NJT05f
VFRMX1NFQ09ORFMsIG5vd19pc28oKSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1
cm4gc2Vzc2lvbl9pZAoKCmRlZiBpc192YWxpZF9hZG1pbl9zZXNzaW9uKGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgc2Vzc2lvbl9pZDogc3RyKSAtPiBib29sOgogICAgaWYgbm90IHNlc3Npb25f
aWQgb3Igbm90IFRPS0VOX1JFLmZ1bGxtYXRjaChzZXNzaW9uX2lkKToKICAgICAgICByZXR1cm4g
RmFsc2UKICAgIG5vd190cyA9IGludCh0aW1lLnRpbWUoKSkKICAgIHJvdyA9IGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiU0VMRUNUIDEgRlJPTSBhZG1pbl9zZXNzaW9ucyBXSEVSRSBzZXNzaW9uX2lk
PT8gQU5EIGV4cGlyZXNfYXQgPiA/IiwKICAgICAgICAoc2Vzc2lvbl9pZCwgbm93X3RzKSwKICAg
ICkuZmV0Y2hvbmUoKQogICAgcmV0dXJuIHJvdyBpcyBub3QgTm9uZQoKCmRlZiByZXZva2VfYWRt
aW5fc2Vzc2lvbihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHNlc3Npb25faWQ6IHN0cikgLT4g
Tm9uZToKICAgIGlmIHNlc3Npb25faWQgYW5kIFRPS0VOX1JFLmZ1bGxtYXRjaChzZXNzaW9uX2lk
KToKICAgICAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX3Nlc3Npb25zIFdIRVJF
IHNlc3Npb25faWQ9PyIsIChzZXNzaW9uX2lkLCkpCiAgICAgICAgY29ubi5jb21taXQoKQoKCmRl
ZiBhZG1pbl9sb2dpbl9saW5rKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3RyOgogICAg
dG9rZW4gPSBjcmVhdGVfYWRtaW5fbG9naW5fdG9rZW4oY29ubikKICAgIHJldHVybiBmIntzdWJz
Y3JpcHRpb25fYmFzZV91cmwoKX0vYWRtaW4vbG9naW4ve3Rva2VufSIKCgpkZWYgY21kX2xvZ2lu
X3VybChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2Up
IC0+IE5vbmU6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB1c2VybmFtZSBGUk9NIHVz
ZXJzIFdIRVJFIGlzX2FkbWluPTEgT1JERVIgQlkgaWQgTElNSVQgMSIpLmZldGNob25lKCkKICAg
IGlmIHJvdyBpcyBOb25lOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5bCa5pyq5Yib5bu6
566h55CG5ZGY6LSm5Y+377yM6K+35YWI6L+Q6KGMIHNiLXVzZXIgYWRkIGFkbWluIDDjgIIiKQog
ICAgbG9naW5fdXJsID0gYWRtaW5fbG9naW5fbGluayhjb25uKQogICAgcHJpbnQoZiLkuIDmrKHm
gKfnmbvlvZXpk77mjqXvvIg1IOWIhumSn+WGheacieaViO+8jOeCueWHu+S4gOasoeWNs+S9nOW6
n++8ie+8mntsb2dpbl91cmx9IikKICAgIHByaW50KGYi55m75b2V5oiQ5Yqf5ZCO5Zu65a6a6K6/
6Zeu5Zyw5Z2A77yIMzAg5aSp5YWN5a+G77yJ77yae2FkbWluX3BhZ2VfbGluaygpfSIpCgoKZGVm
IGNtZF9pbml0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVz
cGFjZSkgLT4gTm9uZToKICAgIGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIGJhc2VfcHJveHlf
bGluZXMoKQogICAgc3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkKICAgIGVuc3VyZV90dWljX3BvcnRz
KGNvbm4pCiAgICBsb2NrX2Jhc2VfaHkyX2luYm91bmQoKQogICAgbG9ja19iYXNlX3R1aWNfaW5i
b3VuZCgpCiAgICBpZiBub3QgRFJZX1JVTiBhbmQgbm90IGNvbW1hbmRfZXhpc3RzKCJpcHRhYmxl
cy1zYXZlIik6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLAgaXB0YWJsZXMt
c2F2Ze+8jOaXoOazlei/m+ihjOaMieeUqOaIt+a1gemHj+e7n+iuoeOAgiIpCiAgICBVU0VSU19E
SVIubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoVVNFUlNf
RElSLCAwbzcwMCkKICAgIGlmIGFsbF91c2Vycyhjb25uKToKICAgICAgICByZW5kZXJfaW5ib3Vu
ZHMoY29ubikKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgZm9yIHJvdyBp
biBhY3RpdmVfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cp
OgogICAgICAgICAgICBmaXJld2FsbF9vcGVuKHBvcnQpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMo
Y29ubikKICAgIHN5bmNfcW9zX2FuZF90Y19saW1pdHMoY29ubikKICAgIHZhbGlkYXRlX2FuZF9y
ZWxvYWQoKQogICAgcHJpbnQoZiLlpJrnlKjmiLfmlbDmja7lupPlt7LlsLHnu6rvvJp7REJfUEFU
SH0iKQoKCmRlZiBjbWRfYWRkKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFy
c2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaChh
cmdzLnVzZXJuYW1lKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIueUqOaIt+WQjeWPquiD
veWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+espu+8jOmVv+W6piAx
LTMy44CCIikKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAgIGlzX2FkbWluID0gMSBpZiBjb25u
LmV4ZWN1dGUoIlNFTEVDVCBDT1VOVCgqKSBGUk9NIHVzZXJzIikuZmV0Y2hvbmUoKVswXSA9PSAw
IGVsc2UgMAogICAgbm90ZSA9IHBhcnNlX25vdGUoZ2V0YXR0cihhcmdzLCAibm90ZSIsICIiKSkK
ICAgIGlmIGlzX2FkbWluIGFuZCBub3Qgbm90ZToKICAgICAgICBub3RlID0gIueuoeeQhuWRmCIK
ICAgIGV4cGlyZXNfYXQgPSAiIiBpZiBpc19hZG1pbiBlbHNlIHBhcnNlX2V4cGlyZXNfYXQoZ2V0
YXR0cihhcmdzLCAiZXhwaXJlc19hdCIsICIiKSkKICAgIHN1Yl9tb2RlID0gcGFyc2Vfc3ViX21v
ZGUoZ2V0YXR0cihhcmdzLCAic3ViX21vZGUiLCAiY2FtcHVzIikpCiAgICBpZiBpc19hZG1pbjoK
ICAgICAgICBwcmlvcml0eSA9ICJhZG1pbiIKICAgICAgICBhc3NpZ25lZF9pcHM6IGxpc3Rbc3Ry
XSA9IFtdCiAgICAgICAgZG93bl9tYnBzID0gMAogICAgICAgIHVwX21icHMgPSAwCiAgICBlbHNl
OgogICAgICAgIHByaW9yaXR5ID0gcGFyc2VfcHJpb3JpdHkoZ2V0YXR0cihhcmdzLCAicHJpb3Jp
dHkiLCAic3RhbmRhcmQiKSwgaXNfYWRtaW49RmFsc2UpCiAgICAgICAgYXNzaWduZWRfaXBzID0g
cGFyc2VfYXNzaWduZWRfaXBzKAogICAgICAgICAgICBnZXRhdHRyKGFyZ3MsICJhc3NpZ25lZF9p
cHMiLCBbXSksCiAgICAgICAgICAgIHZhbGlkYXRlX2F2YWlsYWJsZT1ib29sKGdldGF0dHIoYXJn
cywgInZhbGlkYXRlX2Fzc2lnbmVkX2lwcyIsIEZhbHNlKSksCiAgICAgICAgKQogICAgICAgIGRv
d25fbWJwcyA9IHBhcnNlX3NwZWVkX21icHMoZ2V0YXR0cihhcmdzLCAiZG93bl9tYnBzIiwgMCks
ICLkuIvovb3kuIrpmZAiKQogICAgICAgIHVwX21icHMgPSBwYXJzZV9zcGVlZF9tYnBzKGdldGF0
dHIoYXJncywgInVwX21icHMiLCAwKSwgIuS4iuS8oOS4iumZkCIpCiAgICBlbmFibGVkID0gMCBp
ZiAobm90IGlzX2FkbWluIGFuZCBleHBpcmVzX2F0IGFuZCB0b2RheV9jbl9zdHIoKSA+IGV4cGly
ZXNfYXQpIGVsc2UgMQogICAgZGlzYWJsZWRfcmVhc29uID0gImV4cGlyZWQiIGlmIGVuYWJsZWQg
PT0gMCBlbHNlICIiCiAgICBzdGFtcCA9IG5vd19pc28oKQogICAgdHJ5OgogICAgICAgIGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAgICAgIiIiSU5TRVJUIElOVE8gdXNlcnMKICAgICAgICAgICAgICAg
KHVzZXJuYW1lLGlzX2FkbWluLHRva2VuLHBhc3N3b3JkLHBvcnQscXVvdGFfYnl0ZXMsZW5hYmxl
ZCxkaXNhYmxlZF9yZWFzb24sCiAgICAgICAgICAgICAgICBub3RlLGV4cGlyZXNfYXQsc3ViX21v
ZGUsYXNzaWduZWRfaXBzLGRvd25fbWJwcyx1cF9tYnBzLHByaW9yaXR5LGNyZWF0ZWRfYXQsdXBk
YXRlZF9hdCkKICAgICAgICAgICAgICAgVkFMVUVTICg/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/
LD8sPyw/LD8pIiIiLAogICAgICAgICAgICAoCiAgICAgICAgICAgICAgICBhcmdzLnVzZXJuYW1l
LAogICAgICAgICAgICAgICAgaXNfYWRtaW4sCiAgICAgICAgICAgICAgICBzZWNyZXRzLnRva2Vu
X2hleCgzMiksCiAgICAgICAgICAgICAgICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAg
ICAgICAgICBhbGxvY2F0ZV9wb3J0KGNvbm4pLAogICAgICAgICAgICAgICAgMCBpZiBpc19hZG1p
biBlbHNlIHBhcnNlX3F1b3RhX2diKGFyZ3MucXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgZW5h
YmxlZCwKICAgICAgICAgICAgICAgIGRpc2FibGVkX3JlYXNvbiwKICAgICAgICAgICAgICAgIG5v
dGUsCiAgICAgICAgICAgICAgICBleHBpcmVzX2F0LAogICAgICAgICAgICAgICAgc3ViX21vZGUs
CiAgICAgICAgICAgICAgICBqc29uLmR1bXBzKGFzc2lnbmVkX2lwcywgc2VwYXJhdG9ycz0oIiwi
LCAiOiIpKSwKICAgICAgICAgICAgICAgIGRvd25fbWJwcywKICAgICAgICAgICAgICAgIHVwX21i
cHMsCiAgICAgICAgICAgICAgICBwcmlvcml0eSwKICAgICAgICAgICAgICAgIHN0YW1wLAogICAg
ICAgICAgICAgICAgc3RhbXAsCiAgICAgICAgICAgICksCiAgICAgICAgKQogICAgICAgIGNvbm4u
Y29tbWl0KCkKICAgIGV4Y2VwdCBzcWxpdGUzLkludGVncml0eUVycm9yIGFzIGV4YzoKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLflt7LlrZjlnKjmiJbpmo/mnLrlh63mja7lj5Hn
lJ/lhrLnqoHvvJp7YXJncy51c2VybmFtZX0iKSBmcm9tIGV4YwogICAgYXBwbHlfcnVudGltZShj
b25uKQogICAgcm93ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIHByaW50KGYi
55So5oi377yae3Jvd1sndXNlcm5hbWUnXX0gKHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWlu
J10gZWxzZSAn5pmu6YCa55So5oi3J30pIikKICAgIHByaW50KGYiSHlzdGVyaWEyIOerr+WPo++8
mntyb3dbJ3BvcnQnXX0vdWRwIikKICAgIGlmIHJvd1sidHVpY19wb3J0Il06CiAgICAgICAgcHJp
bnQoZiJUVUlDIOerr+WPo++8mntyb3dbJ3R1aWNfcG9ydCddfS91ZHAiKQogICAgICAgIHByaW50
KGYiVFVJQyBVVUlE77yae3R1aWNfdXVpZChyb3cpfSIpCiAgICBwcmludChmIuWNj+iuruWvhueg
ge+8mntyb3dbJ3Bhc3N3b3JkJ119IikKICAgIHByaW50KGYi6aKd5bqm77yaeyfkuI3pmZDph48n
IGlmIHJvd1sncXVvdGFfYnl0ZXMnXSA9PSAwIGVsc2UgZm10X2diKHJvd1sncXVvdGFfYnl0ZXMn
XSl9IikKICAgIHByaW50KGYi6K6i6ZiF77yae3VzZXJfbGluayhyb3cpfSIpCiAgICBpZiByb3db
ImlzX2FkbWluIl06CiAgICAgICAgcHJpbnQoZiLnrqHnkIbnvZHpobXvvIgzMOWkqeWFjeWvhuWb
uuWumuWcsOWdgO+8ie+8mnthZG1pbl9wYWdlX2xpbmsocm93KX0iKQogICAgICAgIHByaW50KGYi
6aaW5qyh5LiA5qyh5oCn55m75b2V6ZO+5o6l77yINeWIhumSn+acieaViO+8ie+8mnthZG1pbl9s
b2dpbl9saW5rKGNvbm4pfSIpCgoKZGVmIHByaW50X3VzZXIocm93OiBzcWxpdGUzLlJvdywgKiwg
aW5jbHVkZV9zZWNyZXQ6IGJvb2wgPSBGYWxzZSkgLT4gTm9uZToKICAgIHVzZWQgPSByb3dbInVw
bG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBxdW90YSA9ICLkuI3pmZDp
h48iIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwIGVsc2UgZm10X2diKHJvd1sicXVvdGFfYnl0
ZXMiXSkKICAgIHJlbWFpbmluZyA9ICLkuI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9
PSAwIGVsc2UgZm10X2diKG1heChyb3dbInF1b3RhX2J5dGVzIl0gLSB1c2VkLCAwKSkKICAgIHN0
YXRlID0gIuWQr+eUqCIKICAgIGlmIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICBzdGF0ZSA9
ICLlgZznlKgiCiAgICBlbGlmIHJvd1sicXVvdGFfYnl0ZXMiXSBhbmQgdXNlZCA+PSByb3dbInF1
b3RhX2J5dGVzIl06CiAgICAgICAgc3RhdGUgPSAi5bey6LaF6aKd77yI5LuF5o+Q56S677yJIgog
ICAgcHJvdG9jb2xfcG9ydHMgPSBmIkh5c3RlcmlhMiB7cm93Wydwb3J0J119IgogICAgaWYgcm93
WyJ0dWljX3BvcnQiXSBhbmQgZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAg
ICAgICAgcHJvdG9jb2xfcG9ydHMgKz0gZiIgLyBUVUlDIHtyb3dbJ3R1aWNfcG9ydCddfSIKICAg
IHByaW50KAogICAgICAgIGYie3Jvd1snaWQnXTo+M30gIHtyb3dbJ3VzZXJuYW1lJ106PDE2fSAg
eyfnrqHnkIblkZgnIGlmIHJvd1snaXNfYWRtaW4nXSBlbHNlICfnlKjmiLcnOjw0fSAgIgogICAg
ICAgIGYie3N0YXRlOjwxMn0gIOerr+WPoyB7cHJvdG9jb2xfcG9ydHN9ICDkuIrkvKAge2ZtdF9n
Yihyb3dbJ3VwbG9hZF9ieXRlcyddKX0gICIKICAgICAgICBmIuS4i+i9vSB7Zm10X2diKHJvd1sn
ZG93bmxvYWRfYnl0ZXMnXSl9ICDlt7LnlKgge2ZtdF9nYih1c2VkKX0gIOWPr+eUqCB7cmVtYWlu
aW5nfSAg6ZmQ6aKdIHtxdW90YX0iCiAgICApCiAgICBpZiBpbmNsdWRlX3NlY3JldDoKICAgICAg
ICBwcmludChmIiAgICAg5Y2P6K6u5a+G56CB77yae3Jvd1sncGFzc3dvcmQnXX0iKQogICAgICAg
IGlmIHJvd1sidHVpY19wb3J0Il0gYW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBO
b25lOgogICAgICAgICAgICBwcmludChmIiAgICAgVFVJQyBVVUlE77yae3R1aWNfdXVpZChyb3cp
fSIpCiAgICAgICAgcHJpbnQoZiIgICAgIOiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAg
ICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgcHJpbnQoZiIgICAgIOeuoeeQhue9
kemhte+8iDMw5aSp5YWN5a+G5Zu65a6a5Zyw5Z2A77yJ77yae2FkbWluX3BhZ2VfbGluayhyb3cp
fSIpCiAgICAgICAgICAgIHByaW50KCIgICAgIOiOt+WPluS4gOasoeaAp+eZu+W9lemTvuaOpe+8
mnNiLXVzZXIgbG9naW4tdXJsIikKCgpkZWYgY21kX2xpc3QoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2Fn
ZShjb25uKQogICAgcm93cyA9IGFsbF91c2Vycyhjb25uKQogICAgaWYgbm90IHJvd3M6CiAgICAg
ICAgcHJpbnQoIui/mOayoeacieeUqOaIt+OAguesrOS4gOS4quWIm+W7uueahOeUqOaIt+WwhuaI
kOS4uueuoeeQhuWRmOOAgiIpCiAgICAgICAgcmV0dXJuCiAgICBmb3Igcm93IGluIHJvd3M6CiAg
ICAgICAgcHJpbnRfdXNlcihyb3cpCiAgICB0b3RhbF91cCA9IHN1bShyb3dbInVwbG9hZF9ieXRl
cyJdIGZvciByb3cgaW4gcm93cykKICAgIHRvdGFsX2Rvd24gPSBzdW0ocm93WyJkb3dubG9hZF9i
eXRlcyJdIGZvciByb3cgaW4gcm93cykKICAgIHByaW50KGYi5oC76K6h77ya55So5oi3IHtsZW4o
cm93cyl977yM5LiK5LygIHtmbXRfZ2IodG90YWxfdXApfe+8jOS4i+i9vSB7Zm10X2diKHRvdGFs
X2Rvd24pfe+8jOW3sueUqCB7Zm10X2diKHRvdGFsX3VwICsgdG90YWxfZG93bil9IikKCgpkZWYg
Y21kX3Nob3coY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3Bh
Y2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91
c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpLCBpbmNsdWRlX3NlY3JldD1UcnVlKQoKCmRlZiBjbWRf
cXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2Up
IC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9
IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3F1
b3RhX2diKGFyZ3MucXVvdGFfZ2IpCiAgICBjb25uLmV4ZWN1dGUoIlVQREFURSB1c2VycyBTRVQg
cXVvdGFfYnl0ZXM9Pyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsIChxdW90YV9ieXRlcywgbm93
X2lzbygpLCByb3dbImlkIl0pKQogICAgY29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91
c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwg
dXBkYXRlZCk6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBw
b2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25u
KQogICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICBhcHBseV9ydW50aW1lKGNv
bm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgIGVsc2U6CiAg
ICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91
c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpKQoKCmRlZiBjbWRfcmVzZXQoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0
X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3Mu
dXNlcm5hbWUpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1
cGxvYWRfYnl0ZXM9MCxkb3dubG9hZF9ieXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2Nv
dW50ZXI9MCxsYXN0X2Rvd25sb2FkX2NvdW50ZXI9MCx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIi
IiwKICAgICAgICAobm93X2lzbygpLCByb3dbImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQo
KQogICAgdXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiBtYXli
ZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCk6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25u
KQogICAgZWxzZToKICAgICAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgICAgICByZW5k
ZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgcHJpbnQoZiLlt7LmuIXpm7bnlKjmiLcge2FyZ3Mu
dXNlcm5hbWV9IOeahOS4iuS8oOWSjOS4i+i9vee0r+iuoea1gemHj+OAgiIpCgoKZGVmIGNtZF90
b2dnbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2Us
IGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1G
YWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICByZWFzb24g
PSAiIiBpZiBlbmFibGVkIGVsc2UgIm1hbnVhbCIKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAi
VVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPT8sZGlzYWJsZWRfcmVhc29uPT8sdXBkYXRlZF9hdD0/
IFdIRVJFIGlkPT8iLAogICAgICAgICgxIGlmIGVuYWJsZWQgZWxzZSAwLCByZWFzb24sIG5vd19p
c28oKSwgcm93WyJpZCJdKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5X3J1bnRp
bWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1Ob25lIGlmIGVuYWJsZWQgZWxzZSB1c2VyX3BvcnRzKHJv
dywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNl
cm5hbWV9IOW3snsn5ZCv55SoJyBpZiBlbmFibGVkIGVsc2UgJ+WBnOeUqCd944CCIikKCgpkZWYg
Y21kX2RlbGV0ZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVz
cGFjZSkgLT4gTm9uZToKICAgIGlmIG5vdCBhcmdzLnllczoKICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoIuWIoOmZpOeUqOaIt+S8muS9v+WFtuWHreaNruWSjOiuoumYheWkseaViO+8m+ivt+i/
veWKoCAtLXllcyDnoa7orqTjgIIiKQogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFs
c2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgcm93WyJp
c19hZG1pbiJdOgogICAgICAgIHN1Y2Nlc3NvciA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIGlkIEZS
T00gdXNlcnMgV0hFUkUgaWQ8Pj8gT1JERVIgQlkgaWQgTElNSVQgMSIsIChyb3dbImlkIl0sKSku
ZmV0Y2hvbmUoKQogICAgICAgIGlmIHN1Y2Nlc3NvciBpcyBub3QgTm9uZToKICAgICAgICAgICAg
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgaXNfYWRtaW49
MSxwcmlvcml0eT0nYWRtaW4nLGV4cGlyZXNfYXQ9JycsZG93bl9tYnBzPTAsdXBfbWJwcz0wLGFz
c2lnbmVkX2lwcz0nW10nLHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAg
IChub3dfaXNvKCksIHN1Y2Nlc3NvclsiaWQiXSksCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhl
Y3V0ZSgiREVMRVRFIEZST00gdXNlcnMgV0hFUkUgaWQ9PyIsIChyb3dbImlkIl0sKSkKICAgIGNv
bm4uY29tbWl0KCkKICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz11c2VyX3Bv
cnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2Fy
Z3MudXNlcm5hbWV9IOW3suWIoOmZpOOAgiIpCgoKZGVmIGNtZF9yb3RhdGUoY29ubjogc3FsaXRl
My5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsIGZpZWxkOiBzdHIpIC0+IE5v
bmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91
c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICB2YWx1ZSA9IHNlY3JldHMudG9rZW5faGV4KDMy
KQogICAgY29ubi5leGVjdXRlKGYiVVBEQVRFIHVzZXJzIFNFVCB7ZmllbGR9PT8sdXBkYXRlZF9h
dD0/IFdIRVJFIGlkPT8iLCAodmFsdWUsIG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAgIGNvbm4u
Y29tbWl0KCkKICAgIGlmIGZpZWxkID09ICJwYXNzd29yZCI6CiAgICAgICAgYXBwbHlfcnVudGlt
ZShjb25uKQogICAgICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoQgSHlzdGVy
aWEyL1RVSUMg5a+G56CB5bey6L2u5o2i77yM5pen6IqC54K556uL5Y2z5aSx5pWI44CCIikKICAg
IGVsc2U6CiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICBwcmludChm
IueUqOaItyB7YXJncy51c2VybmFtZX0g55qE6K6i6ZiF5Luk54mM5bey6L2u5o2i77yM5pen6K6i
6ZiFIFVSTCDnq4vljbPlpLHmlYjjgIIiKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBh
cmdzLnVzZXJuYW1lKSwgaW5jbHVkZV9zZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX2NvbGxlY3QoY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25l
OgogICAgY29sbGVjdF91c2FnZShjb25uKQoKCmRlZiBjbWRfcmVuZGVyKGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxl
Y3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgYXBwbHlfcnVudGltZShjb25uKQogICAg
cHJpbnQoIueUqOaIt+mFjee9ruOAgeiuoumYheOAgeerr+WPo+WSjOiuoeaVsOinhOWImeW3sumH
jeaWsOeUn+aIkOOAgiIpCgoKZGVmIGNtZF9jbGVhbnVwKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
biwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2Uo
Y29ubiwgcmVuZGVyPUZhbHNlKQogICAgZm9yIHJvdyBpbiBhbGxfdXNlcnMoY29ubik6CiAgICAg
ICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKToK
ICAgICAgICAgICAgZmlyZXdhbGxfY2xvc2UocG9ydCkKICAgIHJlbW92ZV9jb3VudGVyX3J1bGVz
KCkKICAgIHJlbW92ZV90dWljX3RjX2xpbWl0cygpCgoKZGVmIG1lYXN1cmVfc3BlZWRzKAogICAg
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
WyJzdWJfbW9kZSJdLAogICAgICAgICJwcmlvcml0eSI6ICJhZG1pbiIgaWYgcm93WyJpc19hZG1p
biJdIGVsc2UgKHJvd1sicHJpb3JpdHkiXSBpZiAicHJpb3JpdHkiIGluIHJvdy5rZXlzKCkgZWxz
ZSAic3RhbmRhcmQiKSwKICAgICAgICAiZGlyZWN0X3J1bGVfZ3JvdXBzIjogcGFyc2VfdXNlcl9k
aXJlY3RfcnVsZV9ncm91cHMoZGlyZWN0X2dyb3Vwc19yYXcpLAogICAgICAgICJhc3NpZ25lZF9p
cHMiOiBbXSBpZiByb3dbImlzX2FkbWluIl0gZWxzZSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lwcygK
ICAgICAgICAgICAgcm93WyJhc3NpZ25lZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cu
a2V5cygpIGVsc2UgIltdIgogICAgICAgICksCiAgICAgICAgImRvd25fbWJwcyI6IDAgaWYgcm93
WyJpc19hZG1pbiJdIGVsc2UgKGludChyb3dbImRvd25fbWJwcyJdKSBpZiAiZG93bl9tYnBzIiBp
biByb3cua2V5cygpIGVsc2UgMCksCiAgICAgICAgInVwX21icHMiOiAwIGlmIHJvd1siaXNfYWRt
aW4iXSBlbHNlIChpbnQocm93WyJ1cF9tYnBzIl0pIGlmICJ1cF9tYnBzIiBpbiByb3cua2V5cygp
IGVsc2UgMCksCiAgICAgICAgImFjY2Vzc19zdGFjayI6IGFjY2Vzc19zdGFjaywKICAgICAgICAi
bGFzdF9hY2Nlc3Nfc3RhY2siOiBsYXN0X2FjY2Vzc19zdGFjaywKICAgICAgICAiaHlzdGVyaWEy
X3BvcnQiOiByb3dbInBvcnQiXSwKICAgICAgICAidHVpY19wb3J0Ijogcm93WyJ0dWljX3BvcnQi
XSwKICAgICAgICAidXBsb2FkX2J5dGVzIjogcm93WyJ1cGxvYWRfYnl0ZXMiXSwKICAgICAgICAi
ZG93bmxvYWRfYnl0ZXMiOiByb3dbImRvd25sb2FkX2J5dGVzIl0sCiAgICAgICAgInVzZWRfYnl0
ZXMiOiB1c2VkLAogICAgICAgICJxdW90YV9ieXRlcyI6IHF1b3RhLAogICAgICAgICJyZW1haW5p
bmdfYnl0ZXMiOiBtYXgocXVvdGEgLSB1c2VkLCAwKSBpZiBxdW90YSBlbHNlIDAsCiAgICAgICAg
InF1b3RhX2diIjogcm91bmQocXVvdGEgLyBHSUIsIDYpLAogICAgICAgICJkaXNwbGF5X3VzZWRf
Ynl0ZXMiOiBkaXNwbGF5WyJ1c2VkX2J5dGVzIl0sCiAgICAgICAgImRpc3BsYXlfdG90YWxfYnl0
ZXMiOiBkaXNwbGF5WyJ0b3RhbF9ieXRlcyJdLAogICAgICAgICJkaXNwbGF5X3JlbWFpbmluZ19i
eXRlcyI6IGRpc3BsYXlbInJlbWFpbmluZ19ieXRlcyJdLAogICAgICAgICJ1c2VzX3NlcnZlcl9x
dW90YSI6IGRpc3BsYXlbInVzZXNfc2VydmVyX3F1b3RhIl0sCiAgICAgICAgInNwZWVkX2JwcyI6
IHNwZWVkX2JwcywKICAgICAgICAic3Vic2NyaXB0aW9uIjogdXNlcl9saW5rKHJvdyksCiAgICB9
CgoKZGVmIHdlYl91c2Vyc19wYXlsb2FkKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYWRtaW46
IHNxbGl0ZTMuUm93KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgICMgVGhlIHBhZ2UgcG9sbHMg
b25jZSBhIHNlY29uZC4gS2VlcCBjb3VudGVycyBjdXJyZW50IHdpdGhvdXQgcmV3cml0aW5nCiAg
ICAjIGV2ZXJ5IHN1YnNjcmlwdGlvbiBmaWxlIG9yIHJ1bm5pbmcgcG9saWN5IHJlbG9hZHMuCiAg
ICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2Up
CiAgICByb3dzID0gYWxsX3VzZXJzKGNvbm4pCiAgICB0b3RhbF9zcGVlZCwgc3BlZWRzID0gbWVh
c3VyZV9zcGVlZHMocm93cykKICAgIG1vbnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90
YShjb25uKQogICAgdG90YWxfdXAgPSBzdW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGlu
IHJvd3MpCiAgICB0b3RhbF9kb3duID0gc3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93
IGluIHJvd3MpCiAgICB0b3RhbF91c2VkID0gdG90YWxfdXAgKyB0b3RhbF9kb3duCiAgICByZXR1
cm4gewogICAgICAgICJhZG1pbiI6IGFkbWluWyJ1c2VybmFtZSJdLAogICAgICAgICJyZWZyZXNo
ZWRfYXQiOiBub3dfaXNvKCksCiAgICAgICAgInRvZGF5X2NuIjogdG9kYXlfY25fc3RyKCksCiAg
ICAgICAgInRyYWZmaWNfbW9udGgiOiBjdXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubiksCiAgICAg
ICAgImJpbGxpbmdfcmVzZXRfZGF5IjogYmlsbGluZ19yZXNldF9kYXkoY29ubiksCiAgICAgICAg
ImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIjogYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiks
CiAgICAgICAgInNlcnZlcl9tb250aGx5X3F1b3RhX2J5dGVzIjogbW9udGhseV9xdW90YSwKICAg
ICAgICAic2VydmVyX21vbnRobHlfcXVvdGFfdGIiOiByb3VuZChtb250aGx5X3F1b3RhIC8gVElC
LCA2KSwKICAgICAgICAic2VydmVyX21vbnRobHlfcmVtYWluaW5nX2J5dGVzIjogbWF4KG1vbnRo
bHlfcXVvdGEgLSB0b3RhbF91c2VkLCAwKSwKICAgICAgICAiYXZhaWxhYmxlX2lwcyI6IGF2YWls
YWJsZV9zZXJ2ZXJfaXBzKCksCiAgICAgICAgInRjX3N1cHBvcnRlZCI6IHRjX3N1cHBvcnRlZCgp
LAogICAgICAgICJxb3NfZW5hYmxlZCI6IHFvc19lbmFibGVkKGNvbm4pLAogICAgICAgICJxb3Nf
dG90YWxfbWJwcyI6IHFvc190b3RhbF9tYnBzKGNvbm4pLAogICAgICAgICJxb3NfcHJvZmlsZSI6
IHFvc19wcm9maWxlKGNvbm4pLAogICAgICAgICJxb3Nfd2VpZ2h0cyI6IHFvc193ZWlnaHRzX2Zv
cihxb3NfcHJvZmlsZShjb25uKSksCiAgICAgICAgInRvdGFscyI6IHsKICAgICAgICAgICAgInVz
ZXJfY291bnQiOiBsZW4ocm93cyksCiAgICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB0b3RhbF91
cCwKICAgICAgICAgICAgImRvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwKICAgICAgICAgICAg
InVzZWRfYnl0ZXMiOiB0b3RhbF91c2VkLAogICAgICAgICAgICAic3BlZWRfYnBzIjogdG90YWxf
c3BlZWQsCiAgICAgICAgfSwKICAgICAgICAidXNlcnMiOiBbCiAgICAgICAgICAgIHdlYl91c2Vy
X3BheWxvYWQocm93LCByb3dzLCBtb250aGx5X3F1b3RhLCBzcGVlZHMuZ2V0KGludChyb3dbImlk
Il0pKSkKICAgICAgICAgICAgZm9yIHJvdyBpbiByb3dzCiAgICAgICAgXSwKICAgIH0KCgpjbGFz
cyBTYlVzZXJXZWJTZXJ2ZXIoaHR0cC5zZXJ2ZXIuVGhyZWFkaW5nSFRUUFNlcnZlcik6CiAgICBh
bGxvd19yZXVzZV9hZGRyZXNzID0gVHJ1ZQogICAgZGFlbW9uX3RocmVhZHMgPSBUcnVlCgoKY2xh
c3MgQWRtaW5XZWJIYW5kbGVyKGh0dHAuc2VydmVyLkJhc2VIVFRQUmVxdWVzdEhhbmRsZXIpOgog
ICAgc2VydmVyX3ZlcnNpb24gPSAic2ItdXNlci1hZG1pbiIKICAgIHN5c192ZXJzaW9uID0gIiIK
ICAgIG1heF9ib2R5X2J5dGVzID0gNjU1MzYKICAgIHN1Yl9yb3V0ZV9yZSA9IHJlLmNvbXBpbGUo
CiAgICAgICAgciJeL3VzZXIvKFthLWYwLTldezY0fSkvKGNsYXNoLWNhbXB1cy1mcmVlfHByb3hp
ZXN8ZGlyZWN0LXJ1bGVzKSQiCiAgICApCiAgICBhZG1pbl9sb2dpbl9yZSA9IHJlLmNvbXBpbGUo
CiAgICAgICAgciJeL2FkbWluL2xvZ2luLyhbYS1mMC05XXs2NH0pLz8kIgogICAgKQogICAgYWRt
aW5fcm91dGVfcmUgPSByZS5jb21waWxlKAogICAgICAgIHIiXi9hZG1pbig/Oi8oYXBpKD86Ly4q
KT8pKT8vPyQiCiAgICApCiAgICBwcm94eV9oZWFkZXJzID0gKCJYLUZvcndhcmRlZC1Gb3IiLCAi
WC1SZWFsLUlQIiwgIkZvcndhcmRlZCIpCgogICAgZGVmIGxvZ19tZXNzYWdlKHNlbGYsIF9mb3Jt
YXQ6IHN0ciwgKl9hcmdzOiBvYmplY3QpIC0+IE5vbmU6CiAgICAgICAgIyBVUkwgcGF0aHMgY29u
dGFpbiBhZG1pbmlzdHJhdG9yIGNyZWRlbnRpYWxzLiBOZXZlciBjb3B5IHRoZW0gdG8gbG9ncy4K
ICAgICAgICByZXR1cm4KCiAgICBkZWYgX3NlY3VyaXR5X2hlYWRlcnMoc2VsZikgLT4gTm9uZToK
ICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJDYWNoZS1Db250cm9sIiwgIm5vLXN0b3JlLCBtYXgt
YWdlPTAiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlByYWdtYSIsICJuby1jYWNoZSIpCiAg
ICAgICAgc2VsZi5zZW5kX2hlYWRlcigiUmVmZXJyZXItUG9saWN5IiwgIm5vLXJlZmVycmVyIikK
ICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJYLUNvbnRlbnQtVHlwZS1PcHRpb25zIiwgIm5vc25p
ZmYiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlgtRnJhbWUtT3B0aW9ucyIsICJERU5ZIikK
ICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKAogICAgICAgICAgICAiQ29udGVudC1TZWN1cml0eS1Q
b2xpY3kiLAogICAgICAgICAgICAiZGVmYXVsdC1zcmMgJ25vbmUnOyBzY3JpcHQtc3JjICd1bnNh
ZmUtaW5saW5lJzsgc3R5bGUtc3JjICd1bnNhZmUtaW5saW5lJzsgIgogICAgICAgICAgICAiY29u
bmVjdC1zcmMgJ3NlbGYnOyBpbWctc3JjICdzZWxmJyBkYXRhOjsgYmFzZS11cmkgJ25vbmUnOyBm
b3JtLWFjdGlvbiAnc2VsZic7ICIKICAgICAgICAgICAgImZyYW1lLWFuY2VzdG9ycyAnbm9uZSci
LAogICAgICAgICkKCiAgICBkZWYgX3NlbmRfYnl0ZXMoCiAgICAgICAgc2VsZiwKICAgICAgICBz
dGF0dXM6IGludCwKICAgICAgICBib2R5OiBieXRlcywKICAgICAgICBjb250ZW50X3R5cGU6IHN0
ciwKICAgICAgICBoZWFkZXJzOiBkaWN0W3N0ciwgc3RyXSB8IE5vbmUgPSBOb25lLAogICAgKSAt
PiBOb25lOgogICAgICAgIHNlbGYuc2VuZF9yZXNwb25zZShzdGF0dXMpCiAgICAgICAgc2VsZi5f
c2VjdXJpdHlfaGVhZGVycygpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ29udGVudC1UeXBl
IiwgY29udGVudF90eXBlKQogICAgICAgIGZvciBuYW1lLCB2YWx1ZSBpbiAoaGVhZGVycyBvciB7
fSkuaXRlbXMoKToKICAgICAgICAgICAgc2VsZi5zZW5kX2hlYWRlcihuYW1lLCB2YWx1ZSkKICAg
ICAgICBzZWxmLnNlbmRfaGVhZGVyKCJDb250ZW50LUxlbmd0aCIsIHN0cihsZW4oYm9keSkpKQog
ICAgICAgIHNlbGYuZW5kX2hlYWRlcnMoKQogICAgICAgIHNlbGYud2ZpbGUud3JpdGUoYm9keSkK
CiAgICBkZWYgX3NlbmRfanNvbihzZWxmLCBzdGF0dXM6IGludCwgcGF5bG9hZDogZGljdFtzdHIs
IG9iamVjdF0pIC0+IE5vbmU6CiAgICAgICAgYm9keSA9IGpzb24uZHVtcHMocGF5bG9hZCwgZW5z
dXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLmVuY29kZSgidXRmLTgiKQog
ICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoc3RhdHVzLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsg
Y2hhcnNldD11dGYtOCIpCgogICAgZGVmIF9lcnJvcihzZWxmLCBzdGF0dXM6IGludCwgbWVzc2Fn
ZTogc3RyKSAtPiBOb25lOgogICAgICAgIHNlbGYuX3NlbmRfanNvbihzdGF0dXMsIHsiZXJyb3Ii
OiBtZXNzYWdlfSkKCiAgICBkZWYgX3JvdXRlKHNlbGYpIC0+IHR1cGxlW3N0ciB8IE5vbmUsIHN0
cl06CiAgICAgICAgcGF0aCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnBhdGgK
ICAgICAgICBzdWJfbWF0Y2ggPSBzZWxmLnN1Yl9yb3V0ZV9yZS5mdWxsbWF0Y2gocGF0aCkKICAg
ICAgICBpZiBzdWJfbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBzdWJfbWF0
Y2guZ3JvdXAoMSksIHN1Yl9tYXRjaC5ncm91cCgyKQogICAgICAgIGxvZ2luX21hdGNoID0gc2Vs
Zi5hZG1pbl9sb2dpbl9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBpZiBsb2dpbl9tYXRjaCBp
cyBub3QgTm9uZToKICAgICAgICAgICAgcmV0dXJuIGxvZ2luX21hdGNoLmdyb3VwKDEpLCAiYWRt
aW5fbG9naW4iCiAgICAgICAgaWYgcGF0aCA9PSAiLyI6CiAgICAgICAgICAgIHJldHVybiBOb25l
LCAicmVkaXJlY3RfYWRtaW4iCiAgICAgICAgYWRtaW5fbWF0Y2ggPSBzZWxmLmFkbWluX3JvdXRl
X3JlLmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlmIGFkbWluX21hdGNoIGlzIG5vdCBOb25lOgog
ICAgICAgICAgICByZXR1cm4gTm9uZSwgYWRtaW5fbWF0Y2guZ3JvdXAoMSkgb3IgInBhZ2UiCiAg
ICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWc
qOOAgiIpCgogICAgZGVmIF9pc19kaXJlY3RfbG9jYWxfdHVubmVsKHNlbGYpIC0+IGJvb2w6CiAg
ICAgICAgY2xpZW50X2lwID0gKHNlbGYuY2xpZW50X2FkZHJlc3NbMF0gb3IgIiIpIGlmIHNlbGYu
Y2xpZW50X2FkZHJlc3MgZWxzZSAiIgogICAgICAgIGlmIGNsaWVudF9pcCBub3QgaW4geyIxMjcu
MC4wLjEiLCAiOjoxIiwgIjo6ZmZmZjoxMjcuMC4wLjEifToKICAgICAgICAgICAgcmV0dXJuIEZh
bHNlCiAgICAgICAgcmV0dXJuIG5vdCBhbnkoc2VsZi5oZWFkZXJzLmdldChoZWFkZXIpIGZvciBo
ZWFkZXIgaW4gc2VsZi5wcm94eV9oZWFkZXJzKQoKICAgIGRlZiBfaXNfaHR0cHNfcmVxdWVzdChz
ZWxmKSAtPiBib29sOgogICAgICAgIHJldHVybiAoc2VsZi5oZWFkZXJzLmdldCgiWC1Gb3J3YXJk
ZWQtUHJvdG8iKSBvciAiIikuc3RyaXAoKS5sb3dlcigpID09ICJodHRwcyIKCiAgICBkZWYgX3Nl
c3Npb25fY29va2llKHNlbGYpIC0+IHN0cjoKICAgICAgICByYXdfY29va2llID0gc2VsZi5oZWFk
ZXJzLmdldCgiQ29va2llIikgb3IgIiIKICAgICAgICBmb3IgcGFydCBpbiByYXdfY29va2llLnNw
bGl0KCI7Iik6CiAgICAgICAgICAgIG5hbWUsIHNlcCwgdmFsdWUgPSBwYXJ0LnN0cmlwKCkucGFy
dGl0aW9uKCI9IikKICAgICAgICAgICAgaWYgc2VwIGFuZCBuYW1lID09IEFETUlOX1NFU1NJT05f
Q09PS0lFOgogICAgICAgICAgICAgICAgcmV0dXJuIHZhbHVlLnN0cmlwKCkKICAgICAgICByZXR1
cm4gIiIKCiAgICBkZWYgX2F1dGhvcml6ZV9hZG1pbihzZWxmLCBjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24pIC0+IHNxbGl0ZTMuUm93OgogICAgICAgIGlmIG5vdCBzZWxmLl9pc19kaXJlY3RfbG9j
YWxfdHVubmVsKCk6CiAgICAgICAgICAgIGlmIG5vdCBpc192YWxpZF9hZG1pbl9zZXNzaW9uKGNv
bm4sIHNlbGYuX3Nlc3Npb25fY29va2llKCkpOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVx
dWVzdEVycm9yKDQwMywgIueZu+W9leW3suWkseaViOaIluacquaOiOadg++8jOivt+WcqOacjeWK
oeWZqOi/kOihjCBzYi11c2VyIGxvZ2luLXVybCDojrflj5bnmbvlvZXpk77mjqXjgIIiKQogICAg
ICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBpc19hZG1p
bj0xIE9SREVSIEJZIGlkIExJTUlUIDEiKS5mZXRjaG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5v
bmU6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLlsJrmnKrliJvlu7rn
rqHnkIblkZjotKblj7fvvIzor7flhYjlnKjmnI3liqHlmajov5DooYwgc2ItdXNlciBhZGQgYWRt
aW4gMOOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfc2VuZF9sb2dpbl9yZXF1aXJl
ZF9wYWdlKHNlbGYsIG1lc3NhZ2U6IHN0cikgLT4gTm9uZToKICAgICAgICBwYWdlX2h0bWwgPSAo
CiAgICAgICAgICAgICI8IWRvY3R5cGUgaHRtbD48aHRtbCBsYW5nPSd6aC1DTic+PGhlYWQ+PG1l
dGEgY2hhcnNldD0ndXRmLTgnPiIKICAgICAgICAgICAgIjxtZXRhIG5hbWU9J3ZpZXdwb3J0JyBj
b250ZW50PSd3aWR0aD1kZXZpY2Utd2lkdGgsaW5pdGlhbC1zY2FsZT0xJz4iCiAgICAgICAgICAg
ICI8dGl0bGU+6ZyA6KaB566h55CG5ZGY5o6I5p2DPC90aXRsZT48c3R5bGU+IgogICAgICAgICAg
ICAiYm9keXttYXJnaW46MDttaW4taGVpZ2h0OjEwMHZoO2Rpc3BsYXk6Z3JpZDtwbGFjZS1pdGVt
czpjZW50ZXI7YmFja2dyb3VuZDojRjZGNkYzO2NvbG9yOiMxODE4MUI7IgogICAgICAgICAgICAi
Zm9udC1mYW1pbHk6SW50ZXIsJ1BpbmdGYW5nIFNDJywnTWljcm9zb2Z0IFlhSGVpJyxzeXN0ZW0t
dWksc2Fucy1zZXJpZjtwYWRkaW5nOjIwcHg7fSIKICAgICAgICAgICAgIi5jYXJke21heC13aWR0
aDo0NjBweDt3aWR0aDoxMDAlO2JhY2tncm91bmQ6I2ZmZjtib3JkZXI6MXB4IHNvbGlkICNFNEU0
RTA7Ym9yZGVyLXJhZGl1czoxNnB4OyIKICAgICAgICAgICAgInBhZGRpbmc6MjhweDtib3gtc2hh
ZG93OjAgOHB4IDI0cHggcmdiYSgyNCwyNCwyNywuMDYpO30iCiAgICAgICAgICAgICJoMXttYXJn
aW46MCAwIDEwcHg7Zm9udC1zaXplOjIwcHg7fXB7bWFyZ2luOjAgMCAxNHB4O2NvbG9yOiM1MjUy
NUI7Zm9udC1zaXplOjE0cHg7bGluZS1oZWlnaHQ6MS42O30iCiAgICAgICAgICAgICJjb2Rle2Rp
c3BsYXk6YmxvY2s7cGFkZGluZzoxMHB4IDEycHg7Ym9yZGVyLXJhZGl1czoxMHB4O2JhY2tncm91
bmQ6I0Y0RjRGMDtjb2xvcjojMEY3NjZFOyIKICAgICAgICAgICAgImZvbnQtZmFtaWx5OnVpLW1v
bm9zcGFjZSxTRk1vbm8tUmVndWxhcixDb25zb2xhcyxtb25vc3BhY2U7Zm9udC1zaXplOjEzcHg7
fSIKICAgICAgICAgICAgIjwvc3R5bGU+PC9oZWFkPjxib2R5PjxkaXYgY2xhc3M9J2NhcmQnPiIK
ICAgICAgICAgICAgIjxoMT7nrqHnkIbmjqfliLblj7DmnKrnmbvlvZU8L2gxPiIKICAgICAgICAg
ICAgZiI8cD57aHRtbC5lc2NhcGUobWVzc2FnZSl9PC9wPiIKICAgICAgICAgICAgIjxwPuivt+Wc
qCBWUFMg57uI56uv5omn6KGM5Lul5LiL5ZG95Luk6I635Y+W5LiA5qyh5oCn55m75b2V6ZO+5o6l
77yI54K55Ye75ZCO5pys5rWP6KeI5Zmo5bCG5L+d5oyBIDMwIOWkqeWFjeWvhuiuv+mXriA8Y29k
ZT4vYWRtaW48L2NvZGU+77yJ77yaPC9wPiIKICAgICAgICAgICAgIjxjb2RlPnNiLXVzZXIgbG9n
aW4tdXJsPC9jb2RlPiIKICAgICAgICAgICAgIjwvZGl2PjwvYm9keT48L2h0bWw+IgogICAgICAg
ICkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgc2VsZi5fc2VuZF9ieXRlcyg0MDMsIHBhZ2VfaHRt
bCwgInRleHQvaHRtbDsgY2hhcnNldD11dGYtOCIpCgogICAgZGVmIF9hdXRoZW50aWNhdGVfc3Vi
c2NyaXB0aW9uKHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9rZW46IHN0cikgLT4g
c3FsaXRlMy5Sb3c6CiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVz
ZXJzIFdIRVJFIHRva2VuPT8iLCAodG9rZW4sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHJvdyBp
cyBOb25lIG9yIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVz
dEVycm9yKDQwMywgIuiuoumYheS7pOeJjOaXoOaViOaIlueUqOaIt+W3suWBnOeUqOOAgiIpCiAg
ICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfanNvbl9ib2R5KHNlbGYpIC0+IGRpY3Rbc3RyLCBv
YmplY3RdOgogICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAgICAgcmF3
X2xlbmd0aCA9IHNlbGYuaGVhZGVycy5nZXQoIkNvbnRlbnQtTGVuZ3RoIikKICAgICAgICB0cnk6
CiAgICAgICAgICAgIGxlbmd0aCA9IGludChyYXdfbGVuZ3RoIG9yICIiKQogICAgICAgIGV4Y2Vw
dCBWYWx1ZUVycm9yIGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgIuivt+axgumVv+W6puaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAgaWYgbGVuZ3RoIDwg
MCBvciBsZW5ndGggPiBzZWxmLm1heF9ib2R5X2J5dGVzOgogICAgICAgICAgICByYWlzZSBXZWJS
ZXF1ZXN0RXJyb3IoNDEzLCAi6K+35rGC5YaF5a656L+H5aSn44CCIikKICAgICAgICB0cnk6CiAg
ICAgICAgICAgIGRhdGEgPSBqc29uLmxvYWRzKHNlbGYucmZpbGUucmVhZChsZW5ndGgpKQogICAg
ICAgIGV4Y2VwdCAoanNvbi5KU09ORGVjb2RlRXJyb3IsIFVuaWNvZGVEZWNvZGVFcnJvcikgYXMg
ZXhjOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNPTiDlhoXlrrnm
l6DmlYjjgIIiKSBmcm9tIGV4YwogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGRhdGEsIGRpY3Qp
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNPTiDpobblsYLlv4Xp
obvmmK/lr7nosaHjgIIiKQogICAgICAgIHJldHVybiBkYXRhCgogICAgZGVmIF9yZXF1aXJlX3dy
aXRlX2hlYWRlcnMoc2VsZikgLT4gTm9uZToKICAgICAgICBpZiBzZWxmLmhlYWRlcnMuZ2V0KCJY
LVNCLUFkbWluIikgIT0gIjEiOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAz
LCAi57y65bCR566h55CG5pON5L2c56Gu6K6k5qCH5aS044CCIikKICAgICAgICBpZiBub3Qgc2Vs
Zi5oZWFkZXJzLmdldCgiQ29udGVudC1UeXBlIiwgIiIpLmxvd2VyKCkuc3RhcnRzd2l0aCgiYXBw
bGljYXRpb24vanNvbiIpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDE1LCAi
6K+35rGC5YaF5a655b+F6aG75pivIEpTT07jgIIiKQoKICAgIEBjb250ZXh0bGliLmNvbnRleHRt
YW5hZ2VyCiAgICBkZWYgX2FkbWluX2Nvbm5lY3Rpb24oc2VsZik6CiAgICAgICAgd2l0aCBwcm9j
ZXNzX2xvY2soKToKICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgp
KSBhcyBjb25uOgogICAgICAgICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5fYXV0aG9yaXplX2Fk
bWluKGNvbm4pCgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5f
cmVhZG9ubHlfY29ubmVjdGlvbihzZWxmKToKICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2lu
Zyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgIHlpZWxkIGNvbm4sIHNl
bGYuX2F1dGhvcml6ZV9hZG1pbihjb25uKQoKICAgIEBzdGF0aWNtZXRob2QKICAgIGRlZiBfcXVp
ZXRfY2FsbChmdW5jdGlvbiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJz
ZS5OYW1lc3BhY2UsICpleHRyYTogb2JqZWN0KSAtPiBOb25lOgogICAgICAgIHdpdGggY29udGV4
dGxpYi5yZWRpcmVjdF9zdGRvdXQoaW8uU3RyaW5nSU8oKSk6CiAgICAgICAgICAgIGZ1bmN0aW9u
KGNvbm4sIGFyZ3MsICpleHRyYSkKCiAgICBAc3RhdGljbWV0aG9kCiAgICBkZWYgX3dlYl91c2Vy
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikgLT4gc3FsaXRlMy5Sb3c6
CiAgICAgICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaCh1c2VybmFtZSk6CiAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIi
KQogICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB1
c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCkKICAgICAgICBpZiByb3cgaXMgTm9u
ZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIueUqOaIt+S4jeWtmOWc
qOOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfZGlzcGF0Y2goc2VsZikgLT4gTm9u
ZToKICAgICAgICB0b2tlbiwgcmVzb3VyY2UgPSBzZWxmLl9yb3V0ZSgpCiAgICAgICAgaWYgc2Vs
Zi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSBpbiB7ImNsYXNoLWNhbXB1cy1mcmVlIiwg
InByb3hpZXMifToKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAg
ICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAg
ICAgICAgICAgICByb3cgPSBzZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4sIHRv
a2VuKQogICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPVRydWUs
IGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgICAgIHJvdyA9IGNvbm4uZXhl
Y3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBpZD0/IiwgKHJvd1siaWQiXSwpKS5mZXRj
aG9uZSgpCiAgICAgICAgICAgICAgICAgICAgZXZlcnlvbmUgPSBhbGxfdXNlcnMoY29ubikKICAg
ICAgICAgICAgICAgICAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29u
bikKICAgICAgICAgICAgICAgICAgICB0YXJnZXQgPSBVU0VSU19ESVIgLyB0b2tlbiAvIHJlc291
cmNlCiAgICAgICAgICAgICAgICAgICAgaWYgbm90IHRhcmdldC5pc19maWxlKCk6CiAgICAgICAg
ICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLorqLpmIXmlofku7bk
uI3lrZjlnKjvvIzor7fov5DooYwgc2ItdXNlciByZW5kZXLjgIIiKQogICAgICAgICAgICAgICAg
ICAgIGhlYWRlcnMgPSB7CiAgICAgICAgICAgICAgICAgICAgICAgICJTdWJzY3JpcHRpb24tVXNl
cmluZm8iOiBzdWJzY3JpcHRpb25fdXNlcmluZm9faGVhZGVyKAogICAgICAgICAgICAgICAgICAg
ICAgICAgICAgcm93LCBldmVyeW9uZSwgbW9udGhseV9xdW90YQogICAgICAgICAgICAgICAgICAg
ICAgICApLAogICAgICAgICAgICAgICAgICAgICAgICAiUHJvZmlsZS1VcGRhdGUtSW50ZXJ2YWwi
OiAiMSIsCiAgICAgICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgICAgIGlmIHJlc291
cmNlID09ICJjbGFzaC1jYW1wdXMtZnJlZSI6CiAgICAgICAgICAgICAgICAgICAgICAgIGhlYWRl
cnNbIkNvbnRlbnQtRGlzcG9zaXRpb24iXSA9IHN1YnNjcmlwdGlvbl9jb250ZW50X2Rpc3Bvc2l0
aW9uKHJvdykKICAgICAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKAogICAgICAgICAg
ICAgICAgICAgICAgICAyMDAsCiAgICAgICAgICAgICAgICAgICAgICAgIHRhcmdldC5yZWFkX2J5
dGVzKCksCiAgICAgICAgICAgICAgICAgICAgICAgICJ0ZXh0L3lhbWw7IGNoYXJzZXQ9dXRmLTgi
LAogICAgICAgICAgICAgICAgICAgICAgICBoZWFkZXJzLAogICAgICAgICAgICAgICAgICAgICkK
ICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQg
cmVzb3VyY2UgPT0gImRpcmVjdC1ydWxlcyI6CiAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5j
bG9zaW5nKGNvbm5lY3RfcmVhZG9ubHkoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgIHJvdyA9
IHNlbGYuX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oY29ubiwgdG9rZW4pCiAgICAgICAgICAg
ICAgICB5YW1sX2JvZHkgPSByZW5kZXJfdXNlcl9kaXJlY3RfcnVsZXNfeWFtbChjb25uLCByb3cp
LmVuY29kZSgidXRmLTgiKQogICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKDIwMCwgeWFtbF9i
b2R5LCAidGV4dC95YW1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAgcmV0dXJuCgogICAg
ICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gImFkbWluX2xvZ2lu
IjoKICAgICAgICAgICAgYXNzZXJ0IHRva2VuIGlzIG5vdCBOb25lCiAgICAgICAgICAgIHdpdGgg
cHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhj
b25uZWN0KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICAgICAgc2Vzc2lvbl9pZCA9IGNvbnN1
bWVfYWRtaW5fbG9naW5fdG9rZW4oY29ubiwgdG9rZW4pCiAgICAgICAgICAgIGlmIG5vdCBzZXNz
aW9uX2lkOgogICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9sb2dpbl9yZXF1aXJlZF9wYWdlKCLo
r6XkuIDmrKHmgKfnmbvlvZXpk77mjqXlt7Lov4fmnJ/miJblt7Looqvkvb/nlKjvvIzor7fph43m
lrDnlJ/miJDjgIIiKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlY3VyZV9h
dHRyID0gIjsgU2VjdXJlIiBpZiBzZWxmLl9pc19odHRwc19yZXF1ZXN0KCkgZWxzZSAiIgogICAg
ICAgICAgICBjb29raWVfdmFsID0gKAogICAgICAgICAgICAgICAgZiJ7QURNSU5fU0VTU0lPTl9D
T09LSUV9PXtzZXNzaW9uX2lkfTsgUGF0aD0vYWRtaW47ICIKICAgICAgICAgICAgICAgIGYiSHR0
cE9ubHk7IFNhbWVTaXRlPUxheHtzZWN1cmVfYXR0cn07IE1heC1BZ2U9e0FETUlOX1NFU1NJT05f
VFRMX1NFQ09ORFN9IgogICAgICAgICAgICApCiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMo
CiAgICAgICAgICAgICAgICAzMDIsCiAgICAgICAgICAgICAgICBiIiIsCiAgICAgICAgICAgICAg
ICAidGV4dC9wbGFpbjsgY2hhcnNldD11dGYtOCIsCiAgICAgICAgICAgICAgICB7IkxvY2F0aW9u
IjogIi9hZG1pbiIsICJTZXQtQ29va2llIjogY29va2llX3ZhbH0sCiAgICAgICAgICAgICkKICAg
ICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvbG9nb3V0IiBhbmQg
c2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9o
ZWFkZXJzKCkKICAgICAgICAgICAgc2lkID0gc2VsZi5fc2Vzc2lvbl9jb29raWUoKQogICAgICAg
ICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGli
LmNsb3NpbmcoY29ubmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHJldm9rZV9h
ZG1pbl9zZXNzaW9uKGNvbm4sIHNpZCkKICAgICAgICAgICAgc2VjdXJlX2F0dHIgPSAiOyBTZWN1
cmUiIGlmIHNlbGYuX2lzX2h0dHBzX3JlcXVlc3QoKSBlbHNlICIiCiAgICAgICAgICAgIGNsZWFy
X2Nvb2tpZSA9IGYie0FETUlOX1NFU1NJT05fQ09PS0lFfT07IFBhdGg9L2FkbWluOyBIdHRwT25s
eTsgU2FtZVNpdGU9TGF4e3NlY3VyZV9hdHRyfTsgTWF4LUFnZT0wIgogICAgICAgICAgICBib2R5
ID0ganNvbi5kdW1wcyh7Im9rIjogVHJ1ZX0sIGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9y
cz0oIiwiLCAiOiIpKS5lbmNvZGUoInV0Zi04IikKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRl
cygyMDAsIGJvZHksICJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0PXV0Zi04IiwgeyJTZXQtQ29v
a2llIjogY2xlYXJfY29va2llfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHNlbGYu
Y29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInJlZGlyZWN0X2FkbWluIjoKICAgICAg
ICAgICAgc2VsZi5fc2VuZF9ieXRlcygzMDIsIGIiIiwgInRleHQvcGxhaW47IGNoYXJzZXQ9dXRm
LTgiLCB7IkxvY2F0aW9uIjogIi9hZG1pbiJ9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAg
aWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAicGFnZSI6CiAgICAgICAg
ICAgIHRyeToKICAgICAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29ubmVj
dGlvbigpOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgICAgIGlmIG5vdCBB
RE1JTl9QQUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJl
cXVlc3RFcnJvcig1MDMsICLnrqHnkIblkZjpobXpnaLlsJrmnKrlronoo4XjgIIiKQogICAgICAg
ICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygyMDAsIEFETUlOX1BBR0VfUEFUSC5yZWFkX2J5dGVz
KCksICJ0ZXh0L2h0bWw7IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAgICBleGNlcHQgV2ViUmVx
dWVzdEVycm9yIGFzIGV4YzoKICAgICAgICAgICAgICAgIGlmIGV4Yy5zdGF0dXMgPT0gNDAzOgog
ICAgICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVxdWlyZWRfcGFnZShzdHIoZXhj
KSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIHJhaXNlCiAgICAg
ICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3N5c3RlbSIgYW5kIHNl
bGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25s
eV9jb25uZWN0aW9uKCk6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIHBheWxvYWQg
PSB3ZWJfc3lzdGVtX3BheWxvYWQoKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBw
YXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9o
aXN0b3J5IiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAgICBwYXJhbXMgPSB1
cmxsaWIucGFyc2UucGFyc2VfcXMoCiAgICAgICAgICAgICAgICB1cmxsaWIucGFyc2UudXJsc3Bs
aXQoc2VsZi5wYXRoKS5xdWVyeSwga2VlcF9ibGFua192YWx1ZXM9VHJ1ZQogICAgICAgICAgICAp
CiAgICAgICAgICAgIHJhd19kYXlzID0gcGFyYW1zLmdldCgiZGF5cyIsIFsiMzAiXSlbMF0uc3Ry
aXAoKQogICAgICAgICAgICBpZiBub3QgcmF3X2RheXM6CiAgICAgICAgICAgICAgICBkYXlzID0g
MzAKICAgICAgICAgICAgZWxpZiByYXdfZGF5cy5pc2RpZ2l0KCk6CiAgICAgICAgICAgICAgICBk
YXlzID0gaW50KHJhd19kYXlzKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgcmFp
c2UgV2ViUmVxdWVzdEVycm9yKAogICAgICAgICAgICAgICAgICAgIDQwMCwgZiJkYXlzIOW/hemh
u+aYryAxIOWIsCB7REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVN9IOS5i+mXtOeahOaVtOaVsOOA
giIKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgdXNlcm5hbWUgPSBwYXJhbXMuZ2V0KCJ1
c2VybmFtZSIsIFsiIl0pWzBdCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlf
Y29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9
IHdlYl9oaXN0b3J5X3BheWxvYWQoY29ubiwgZGF5cz1kYXlzLCB1c2VybmFtZT11c2VybmFtZSkK
ICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvZGlyZWN0LXJ1bGVzL2NoZWNrIiBhbmQg
c2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9k
eSgpCiAgICAgICAgICAgIGRvbWFpbnMgPSBkYXRhLmdldCgiZG9tYWlucyIpCiAgICAgICAgICAg
IGlmIG5vdCBpc2luc3RhbmNlKGRvbWFpbnMsIGxpc3QpOgogICAgICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMCwgImRvbWFpbnMg5b+F6aG75piv5a2X56ym5Liy5YiX6KGo44CC
IikKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKCk6CiAg
ICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIHBheWxvYWQgPSBjaGVja19kaXJlY3RfZG9t
YWlucyhkb21haW5zKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQog
ICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9kaXJlY3QtcnVs
ZXMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fcmVhZG9ubHlfY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAg
ICAgcGF5bG9hZCA9IGRpcmVjdF9ydWxlc19hcGlfcGF5bG9hZChjb25uKQogICAgICAgICAgICBz
ZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAg
aWYgcmVzb3VyY2UgPT0gImFwaS9kaXJlY3QtcnVsZXMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBV
VCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICB3aXRo
IHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAg
ICAgIHBheWxvYWQgPSBzYXZlX2RpcmVjdF9ydWxlc19jb25maWcoY29ubiwgZGF0YSkKICAgICAg
ICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3Nl
bmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNv
dXJjZSA9PSAiYXBpL3VzZXJzIiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAg
ICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgYWRtaW4pOgogICAgICAg
ICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgd2ViX3VzZXJzX3BheWxvYWQoY29ubiwgYWRt
aW4pKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS91c2Vy
cyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9q
c29uX2JvZHkoKQogICAgICAgICAgICB1c2VybmFtZSA9IGRhdGEuZ2V0KCJ1c2VybmFtZSIpCiAg
ICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAgICAgICAgICAgaWYg
bm90IGlzaW5zdGFuY2UodXNlcm5hbWUsIHN0cikgb3Igbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRj
aCh1c2VybmFtZSk6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi
55So5oi35ZCN5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X44CB5LiL5YiS57q/5ZKM6L+e5a2X
56ym77yM6ZW/5bqmIDEtMzLjgIIiKQogICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX2di
LCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV9nYiwgKHN0ciwgaW50LCBmbG9hdCkpOgog
ICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/
hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgIG5vdGUgPSBwYXJz
ZV9ub3RlKGRhdGEuZ2V0KCJub3RlIiwgIiIpKSBpZiAibm90ZSIgaW4gZGF0YSBlbHNlICIiCiAg
ICAgICAgICAgIGV4cGlyZXNfYXQgPSBwYXJzZV9leHBpcmVzX2F0KGRhdGEuZ2V0KCJleHBpcmVz
X2F0IiwgIiIpKSBpZiAiZXhwaXJlc19hdCIgaW4gZGF0YSBlbHNlICIiCiAgICAgICAgICAgIHN1
Yl9tb2RlID0gcGFyc2Vfc3ViX21vZGUoZGF0YS5nZXQoInN1Yl9tb2RlIiwgImNhbXB1cyIpKSBp
ZiAic3ViX21vZGUiIGluIGRhdGEgZWxzZSAiY2FtcHVzIgogICAgICAgICAgICBwcmlvcml0eSA9
IHBhcnNlX3ByaW9yaXR5KGRhdGEuZ2V0KCJwcmlvcml0eSIsICJzdGFuZGFyZCIpLCBpc19hZG1p
bj1GYWxzZSkgaWYgInByaW9yaXR5IiBpbiBkYXRhIGVsc2UgInN0YW5kYXJkIgogICAgICAgICAg
ICBhc3NpZ25lZF9pcHMgPSAoCiAgICAgICAgICAgICAgICBwYXJzZV9hc3NpZ25lZF9pcHMoZGF0
YS5nZXQoImFzc2lnbmVkX2lwcyIsIFtdKSwgdmFsaWRhdGVfYXZhaWxhYmxlPVRydWUpCiAgICAg
ICAgICAgICAgICBpZiAiYXNzaWduZWRfaXBzIiBpbiBkYXRhCiAgICAgICAgICAgICAgICBlbHNl
IFtdCiAgICAgICAgICAgICkKICAgICAgICAgICAgZG93bl9tYnBzID0gcGFyc2Vfc3BlZWRfbWJw
cyhkYXRhLmdldCgiZG93bl9tYnBzIiwgMCksICLkuIvovb3kuIrpmZAiKSBpZiAiZG93bl9tYnBz
IiBpbiBkYXRhIGVsc2UgMAogICAgICAgICAgICB1cF9tYnBzID0gcGFyc2Vfc3BlZWRfbWJwcyhk
YXRhLmdldCgidXBfbWJwcyIsIDApLCAi5LiK5Lyg5LiK6ZmQIikgaWYgInVwX21icHMiIGluIGRh
dGEgZWxzZSAwCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChj
b25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgMSBG
Uk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKToKICAg
ICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA5LCAi55So5oi35bey5a2Y
5Zyo44CCIikKICAgICAgICAgICAgICAgIHNlbGYuX3F1aWV0X2NhbGwoCiAgICAgICAgICAgICAg
ICAgICAgY21kX2FkZCwKICAgICAgICAgICAgICAgICAgICBjb25uLAogICAgICAgICAgICAgICAg
ICAgIGFyZ3BhcnNlLk5hbWVzcGFjZSgKICAgICAgICAgICAgICAgICAgICAgICAgdXNlcm5hbWU9
dXNlcm5hbWUsCiAgICAgICAgICAgICAgICAgICAgICAgIHF1b3RhX2diPXN0cihxdW90YV9nYiks
CiAgICAgICAgICAgICAgICAgICAgICAgIG5vdGU9bm90ZSwKICAgICAgICAgICAgICAgICAgICAg
ICAgZXhwaXJlc19hdD1leHBpcmVzX2F0LAogICAgICAgICAgICAgICAgICAgICAgICBzdWJfbW9k
ZT1zdWJfbW9kZSwKICAgICAgICAgICAgICAgICAgICAgICAgcHJpb3JpdHk9cHJpb3JpdHksCiAg
ICAgICAgICAgICAgICAgICAgICAgIGFzc2lnbmVkX2lwcz1hc3NpZ25lZF9pcHMsCiAgICAgICAg
ICAgICAgICAgICAgICAgIGRvd25fbWJwcz1kb3duX21icHMsCiAgICAgICAgICAgICAgICAgICAg
ICAgIHVwX21icHM9dXBfbWJwcywKICAgICAgICAgICAgICAgICAgICApLAogICAgICAgICAgICAg
ICAgKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAxLCB7Im9rIjogVHJ1ZX0pCiAgICAg
ICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3NlcnZlci1xdW90YSIg
YW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNv
bl9ib2R5KCkKICAgICAgICAgICAgaGFzX3F1b3RhID0gInF1b3RhX3RiIiBpbiBkYXRhCiAgICAg
ICAgICAgIGhhc19yZXNldF9kYXkgPSAiYmlsbGluZ19yZXNldF9kYXkiIGluIGRhdGEKICAgICAg
ICAgICAgaGFzX2F1dG9fZGlzYWJsZSA9ICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIgaW4gZGF0
YQogICAgICAgICAgICBoYXNfcW9zX2VuYWJsZWQgPSAicW9zX2VuYWJsZWQiIGluIGRhdGEKICAg
ICAgICAgICAgaGFzX3Fvc190b3RhbCA9ICJxb3NfdG90YWxfbWJwcyIgaW4gZGF0YQogICAgICAg
ICAgICBoYXNfcW9zX3Byb2ZpbGUgPSAicW9zX3Byb2ZpbGUiIGluIGRhdGEKICAgICAgICAgICAg
aWYgbm90IChoYXNfcXVvdGEgb3IgaGFzX3Jlc2V0X2RheSBvciBoYXNfYXV0b19kaXNhYmxlIG9y
IGhhc19xb3NfZW5hYmxlZCBvciBoYXNfcW9zX3RvdGFsIG9yIGhhc19xb3NfcHJvZmlsZSk6CiAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b
5LiA5Liq5pyJ5pWI55qE5pyN5Yqh5Zmo6YWN6aKd44CB6LSm5Y2V5oiWIFFvUyDorr7nva7lrZfm
rrXjgIIiKQogICAgICAgICAgICBxdW90YV9ieXRlczogaW50IHwgTm9uZSA9IE5vbmUKICAgICAg
ICAgICAgaWYgaGFzX3F1b3RhOgogICAgICAgICAgICAgICAgcXVvdGFfdGIgPSBkYXRhLmdldCgi
cXVvdGFfdGIiKQogICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV90YiwgYm9vbCkg
b3Igbm90IGlzaW5zdGFuY2UocXVvdGFfdGIsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAg
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5pyN5Yqh5Zmo5pyI5rWB6YeP
5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IFRC44CCIikKICAgICAgICAgICAgICAgIHF1b3Rh
X2J5dGVzID0gcGFyc2Vfc2VydmVyX3F1b3RhX3RiKHN0cihxdW90YV90YikpCiAgICAgICAgICAg
IHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Jlc2V0X2Rh
eToKICAgICAgICAgICAgICAgIHJlc2V0X2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRh
dGEuZ2V0KCJiaWxsaW5nX3Jlc2V0X2RheSIpKQogICAgICAgICAgICBhdXRvX2Rpc2FibGU6IGJv
b2wgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfYXV0b19kaXNhYmxlOgogICAgICAg
ICAgICAgICAgcmF3X2F1dG8gPSBkYXRhLmdldCgiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEiKQog
ICAgICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2F1dG8sIGJvb2wpOgogICAgICAg
ICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJhdXRvX2Rpc2FibGVfb3Zl
cl9xdW90YSDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAgYXV0b19kaXNh
YmxlID0gcmF3X2F1dG8KICAgICAgICAgICAgbmV3X3Fvc19lbmFibGVkOiBib29sIHwgTm9uZSA9
IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Fvc19lbmFibGVkOgogICAgICAgICAgICAgICAgcmF3
X3FvcyA9IGRhdGEuZ2V0KCJxb3NfZW5hYmxlZCIpCiAgICAgICAgICAgICAgICBpZiBub3QgaXNp
bnN0YW5jZShyYXdfcW9zLCBib29sKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNDAwLCAicW9zX2VuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAg
ICAgICAgICAgIG5ld19xb3NfZW5hYmxlZCA9IHJhd19xb3MKICAgICAgICAgICAgbmV3X3Fvc190
b3RhbDogaW50IHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Fvc190b3RhbDoKICAg
ICAgICAgICAgICAgIG5ld19xb3NfdG90YWwgPSBwYXJzZV9xb3NfdG90YWxfbWJwcyhkYXRhLmdl
dCgicW9zX3RvdGFsX21icHMiKSkKICAgICAgICAgICAgbmV3X3Fvc19wcm9maWxlOiBzdHIgfCBO
b25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcW9zX3Byb2ZpbGU6CiAgICAgICAgICAgICAg
ICBuZXdfcW9zX3Byb2ZpbGUgPSBwYXJzZV9xb3NfcHJvZmlsZShkYXRhLmdldCgicW9zX3Byb2Zp
bGUiKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4s
IF9hZG1pbik6CiAgICAgICAgICAgICAgICBpZiBxdW90YV9ieXRlcyBpcyBub3QgTm9uZToKICAg
ICAgICAgICAgICAgICAgICBzZXRfc2VydmVyX21vbnRobHlfcXVvdGEoY29ubiwgcXVvdGFfYnl0
ZXMpCiAgICAgICAgICAgICAgICBpZiByZXNldF9kYXkgaXMgbm90IE5vbmU6CiAgICAgICAgICAg
ICAgICAgICAgc2V0X2JpbGxpbmdfcmVzZXRfZGF5KGNvbm4sIHJlc2V0X2RheSkKICAgICAgICAg
ICAgICAgIGlmIGF1dG9fZGlzYWJsZSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBz
ZXRfYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiwgYXV0b19kaXNhYmxlKQogICAgICAgICAg
ICAgICAgaWYgbmV3X3Fvc19lbmFibGVkIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAg
IHNldF9xb3NfZW5hYmxlZChjb25uLCBuZXdfcW9zX2VuYWJsZWQpCiAgICAgICAgICAgICAgICBp
ZiBuZXdfcW9zX3RvdGFsIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9xb3Nf
dG90YWxfbWJwcyhjb25uLCBuZXdfcW9zX3RvdGFsKQogICAgICAgICAgICAgICAgaWYgbmV3X3Fv
c19wcm9maWxlIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9xb3NfcHJvZmls
ZShjb25uLCBuZXdfcW9zX3Byb2ZpbGUpCiAgICAgICAgICAgICAgICByYW5fcnVudGltZSA9IEZh
bHNlCiAgICAgICAgICAgICAgICBpZiBhdXRvX2Rpc2FibGUgaXMgVHJ1ZToKICAgICAgICAgICAg
ICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xp
Y2llcyhjb25uKQogICAgICAgICAgICAgICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAg
ICAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3Zl
ZF9wb3J0cyBvciBOb25lKQogICAgICAgICAgICAgICAgICAgICAgICByYW5fcnVudGltZSA9IFRy
dWUKICAgICAgICAgICAgICAgICAgICBlbGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICAgICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAg
ICAgICAgZWxpZiBxdW90YV9ieXRlcyBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBy
ZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICAgICAgaWYgKG5ld19xb3NfZW5h
YmxlZCBpcyBub3QgTm9uZSBvciBuZXdfcW9zX3RvdGFsIGlzIG5vdCBOb25lIG9yIG5ld19xb3Nf
cHJvZmlsZSBpcyBub3QgTm9uZSkgYW5kIG5vdCByYW5fcnVudGltZToKICAgICAgICAgICAgICAg
ICAgICBzeW5jX3Fvc19hbmRfdGNfbGltaXRzKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRf
anNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNo
ID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvcmVzZXQtY3JlZGVudGlhbHMiLCBy
ZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAg
ICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAgICAgdXNlcm5h
bWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgd2l0
aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAg
ICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAg
IGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDAzLCAi5LiN6IO95Zyo572R6aG15Lit6YeN572u566h55CG5ZGY5Yet5o2u44CCIikK
ICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZvcmNl
X3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgIG5ld190b2tlbiA9IHNlY3JldHMudG9rZW5f
aGV4KDMyKQogICAgICAgICAgICAgICAgbmV3X3Bhc3N3b3JkID0gc2VjcmV0cy50b2tlbl9oZXgo
MzIpCiAgICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgIlVQ
REFURSB1c2VycyBTRVQgdG9rZW49PywgcGFzc3dvcmQ9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlk
PT8iLAogICAgICAgICAgICAgICAgICAgIChuZXdfdG9rZW4sIG5ld19wYXNzd29yZCwgbm93X2lz
bygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5j
b21taXQoKQogICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgICAgICAg
ICAgdXBkYXRlZF9yb3cgPSBnZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAg
IHN1YnNjcmlwdGlvbiA9IHVzZXJfbGluayh1cGRhdGVkX3JvdykKICAgICAgICAgICAgc2VsZi5f
c2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAic3Vic2Ny
aXB0aW9uIjogc3Vic2NyaXB0aW9ufSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNo
ID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvZGlyZWN0LXJ1bGVzIiwgcmVzb3Vy
Y2UpCiAgICAgICAgaWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAg
ICAgICB1c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAg
ICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgZ3JvdXBzID0gdmFs
aWRhdGVfZGlyZWN0X3J1bGVfZ3JvdXBzX2lucHV0KGRhdGEuZ2V0KCJncm91cHMiKSkKICAgICAg
ICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAg
ICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAg
ICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJz
IFNFVCBkaXJlY3RfcnVsZV9ncm91cHM9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAg
ICAgICAgICAgICAgICAgIChqc29uLmR1bXBzKGdyb3Vwcywgc2VwYXJhdG9ycz0oIiwiLCAiOiIp
KSwgbm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAg
ICAgY29ubi5jb21taXQoKQogICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29u
bikKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFt
ZSI6IHVzZXJuYW1lLCAiZGlyZWN0X3J1bGVfZ3JvdXBzIjogZ3JvdXBzfSkKICAgICAgICAgICAg
cmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykv
KHF1b3RhfHN0YXR1c3xwcm9maWxlKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBz
ZWxmLmNvbW1hbmQgPT0gIlBBVENIIjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFy
c2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgb3BlcmF0aW9uID0gbWF0Y2gu
Z3JvdXAoMikKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAg
IHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAg
ICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAg
ICAgICBpZiBvcGVyYXRpb24gPT0gInF1b3RhIjoKICAgICAgICAgICAgICAgICAgICBxdW90YV9n
YiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5j
ZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwg
ZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAg
ICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfcXVvdGEsIGNvbm4sIGFyZ3BhcnNl
Lk5hbWVzcGFjZSh1c2VybmFtZT11c2VybmFtZSwgcXVvdGFfZ2I9c3RyKHF1b3RhX2diKSkpCiAg
ICAgICAgICAgICAgICBlbGlmIG9wZXJhdGlvbiA9PSAic3RhdHVzIjoKICAgICAgICAgICAgICAg
ICAgICBlbmFibGVkID0gZGF0YS5nZXQoImVuYWJsZWQiKQogICAgICAgICAgICAgICAgICAgIGlm
IG5vdCBpc2luc3RhbmNlKGVuYWJsZWQsIGJvb2wpOgogICAgICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiZW5hYmxlZCDlv4XpobvmmK/luIPlsJTlgLzjgIIi
KQogICAgICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAg
ICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWcqOe9kemhteS4reWB
nOeUqOeuoeeQhuWRmOOAgiIpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChj
bWRfdG9nZ2xlLCBjb25uLCBhcmdwYXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9dXNlcm5hbWUpLCBl
bmFibGVkKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
OiBkaWN0W3N0ciwgb2JqZWN0XSA9IHt9CiAgICAgICAgICAgICAgICAgICAgaWdub3JlZF9hZG1p
bl9kZWZhdWx0cyA9IEZhbHNlCiAgICAgICAgICAgICAgICAgICAgYWRtaW5fZ3VhcmRfbXNnID0g
IueuoeeQhuWRmOS6q+acieacgOmrmOS8mOWFiOe6p++8jOS4jeWPl+mZkOmAn+OAgUlQIOWIhumF
jeOAgeWIhue6p+aIluWIsOacn+mZkOWItuOAgiIKICAgICAgICAgICAgICAgICAgICBpZiByb3db
ImlzX2FkbWluIl06CiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJub3RlIiBpbiBkYXRhOgog
ICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sibm90ZSJdID0gcGFyc2Vfbm90ZShk
YXRhLmdldCgibm90ZSIpKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAic3ViX21vZGUiIGlu
IGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJzdWJfbW9kZSJdID0g
cGFyc2Vfc3ViX21vZGUoZGF0YS5nZXQoInN1Yl9tb2RlIikpCiAgICAgICAgICAgICAgICAgICAg
ICAgIGlmICJxdW90YV9nYiIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHF1
b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAgICAgICAgICAgICAgICAgICAgICAgICAg
IGlmIGlzaW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2di
LCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFp
c2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWN
leS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwYXJzZV9xdW90
YV9nYihzdHIocXVvdGFfZ2IpKSAhPSAwOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGFkbWluX2d1YXJkX21zZykKICAgICAgICAgICAg
ICAgICAgICAgICAgICAgIGlnbm9yZWRfYWRtaW5fZGVmYXVsdHMgPSBUcnVlCiAgICAgICAgICAg
ICAgICAgICAgICAgIGlmICJkb3duX21icHMiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAg
ICAgICAgICBpZiBwYXJzZV9zcGVlZF9tYnBzKGRhdGEuZ2V0KCJkb3duX21icHMiKSwgIuS4i+i9
veS4iumZkCIpICE9IDA6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMCwgYWRtaW5fZ3VhcmRfbXNnKQogICAgICAgICAgICAgICAgICAgICAg
ICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IFRydWUKICAgICAgICAgICAgICAgICAgICAg
ICAgaWYgInVwX21icHMiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBw
YXJzZV9zcGVlZF9tYnBzKGRhdGEuZ2V0KCJ1cF9tYnBzIiksICLkuIrkvKDkuIrpmZAiKSAhPSAw
OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0
MDAsIGFkbWluX2d1YXJkX21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlnbm9yZWRf
YWRtaW5fZGVmYXVsdHMgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJhc3NpZ25l
ZF9pcHMiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwYXJzZV9hc3Np
Z25lZF9pcHMoZGF0YS5nZXQoImFzc2lnbmVkX2lwcyIpLCB2YWxpZGF0ZV9hdmFpbGFibGU9RmFs
c2UpOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJv
cig0MDAsIGFkbWluX2d1YXJkX21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlnbm9y
ZWRfYWRtaW5fZGVmYXVsdHMgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJleHBp
cmVzX2F0IiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgcGFyc2VfZXhw
aXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19hdCIpKSAhPSAiIjoKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBhZG1pbl9ndWFyZF9tc2cp
CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZ25vcmVkX2FkbWluX2RlZmF1bHRzID0gVHJ1
ZQogICAgICAgICAgICAgICAgICAgICAgICBpZiAicHJpb3JpdHkiIGluIGRhdGE6CiAgICAgICAg
ICAgICAgICAgICAgICAgICAgICByYXdfcHJpbyA9IGRhdGEuZ2V0KCJwcmlvcml0eSIpCiAgICAg
ICAgICAgICAgICAgICAgICAgICAgICBpZiByYXdfcHJpbyBub3QgaW4gKE5vbmUsICIiLCAiYWRt
aW4iKToKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNDAwLCBhZG1pbl9ndWFyZF9tc2cpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZ25v
cmVkX2FkbWluX2RlZmF1bHRzID0gVHJ1ZQogICAgICAgICAgICAgICAgICAgICAgICBpZiBub3Qg
dXBkYXRlczoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIGlnbm9yZWRfYWRtaW5fZGVm
YXVsdHM6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIw
MCwgeyJvayI6IFRydWV9KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJldHVybgog
ICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuiv
t+iHs+WwkeaPkOS+m+S4gOS4quimgeS/ruaUueeahOeUqOaIt+WxnuaAp+OAgiIpCiAgICAgICAg
ICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInF1b3RhX2diIiBp
biBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgi
cXVvdGFfZ2IiKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90
YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQp
KToKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAg
ICAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbInF1b3RhX2J5dGVzIl0gPSBwYXJzZV9x
dW90YV9nYihzdHIocXVvdGFfZ2IpKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAibm90ZSIg
aW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbIm5vdGUiXSA9IHBh
cnNlX25vdGUoZGF0YS5nZXQoIm5vdGUiKSkKICAgICAgICAgICAgICAgICAgICAgICAgaWYgImV4
cGlyZXNfYXQiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJl
eHBpcmVzX2F0Il0gPSBwYXJzZV9leHBpcmVzX2F0KGRhdGEuZ2V0KCJleHBpcmVzX2F0IikpCiAg
ICAgICAgICAgICAgICAgICAgICAgIGlmICJzdWJfbW9kZSIgaW4gZGF0YToKICAgICAgICAgICAg
ICAgICAgICAgICAgICAgIHVwZGF0ZXNbInN1Yl9tb2RlIl0gPSBwYXJzZV9zdWJfbW9kZShkYXRh
LmdldCgic3ViX21vZGUiKSkKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInByaW9yaXR5IiBp
biBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sicHJpb3JpdHkiXSA9
IHBhcnNlX3ByaW9yaXR5KGRhdGEuZ2V0KCJwcmlvcml0eSIpLCBpc19hZG1pbj1GYWxzZSkKICAg
ICAgICAgICAgICAgICAgICAgICAgaWYgImFzc2lnbmVkX2lwcyIgaW4gZGF0YToKICAgICAgICAg
ICAgICAgICAgICAgICAgICAgIHBhcnNlZF9pcHMgPSBwYXJzZV9hc3NpZ25lZF9pcHMoZGF0YS5n
ZXQoImFzc2lnbmVkX2lwcyIpLCB2YWxpZGF0ZV9hdmFpbGFibGU9VHJ1ZSkKICAgICAgICAgICAg
ICAgICAgICAgICAgICAgIHVwZGF0ZXNbImFzc2lnbmVkX2lwcyJdID0ganNvbi5kdW1wcyhwYXJz
ZWRfaXBzLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpCiAgICAgICAgICAgICAgICAgICAgICAgIGlm
ICJkb3duX21icHMiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJkb3duX21icHMiXSA9IHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoImRvd25fbWJwcyIpLCAi
5LiL6L295LiK6ZmQIikKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInVwX21icHMiIGluIGRh
dGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJ1cF9tYnBzIl0gPSBwYXJz
ZV9zcGVlZF9tYnBzKGRhdGEuZ2V0KCJ1cF9tYnBzIiksICLkuIrkvKDkuIrpmZAiKQogICAgICAg
ICAgICAgICAgICAgICAgICBpZiBub3QgdXBkYXRlczoKICAgICAgICAgICAgICAgICAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLor7foh7PlsJHmj5DkvpvkuIDkuKropoHk
v67mlLnnmoTnlKjmiLflsZ7mgKfjgIIiKQogICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNh
Z2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAg
ICAgICAgICB1cGRhdGVzWyJ1cGRhdGVkX2F0Il0gPSBub3dfaXNvKCkKICAgICAgICAgICAgICAg
ICAgICBhc3NpZ25tZW50cyA9ICIsICIuam9pbihmIntjb2x9PT8iIGZvciBjb2wgaW4gdXBkYXRl
cykKICAgICAgICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAg
ICAgIGYiVVBEQVRFIHVzZXJzIFNFVCB7YXNzaWdubWVudHN9IFdIRVJFIGlkPT8iLAogICAgICAg
ICAgICAgICAgICAgICAgICAoKnVwZGF0ZXMudmFsdWVzKCksIHJvd1siaWQiXSksCiAgICAgICAg
ICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICAg
ICAgICAgICAgICB1cGRhdGVkID0gZ2V0X3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAg
ICAgICAgICAgcmVjb3ZlcmVkID0gbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpCiAg
ICAgICAgICAgICAgICAgICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRfcG9ydHMgPSAoCiAgICAg
ICAgICAgICAgICAgICAgICAgIChGYWxzZSwgW10pIGlmIHJlY292ZXJlZCBlbHNlIGVuZm9yY2Vf
dXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAg
ICAgICBuZWVkc19ydW50aW1lID0gYW55KGsgaW4gdXBkYXRlcyBmb3IgayBpbiAoImFzc2lnbmVk
X2lwcyIsICJkb3duX21icHMiLCAidXBfbWJwcyIsICJwcmlvcml0eSIpKQogICAgICAgICAgICAg
ICAgICAgIGlmIHJlY292ZXJlZCBvciBwb2xpY3lfY2hhbmdlZCBvciBuZWVkc19ydW50aW1lOgog
ICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9
cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgICAgICAgICAgICAgIGVsaWYgYW55KGsgaW4g
dXBkYXRlcyBmb3IgayBpbiAoInF1b3RhX2J5dGVzIiwgImV4cGlyZXNfYXQiLCAic3ViX21vZGUi
KSk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAg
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
ZmluYWxseToKICAgICAgICBzZXJ2ZXIuc2VydmVyX2Nsb3NlKCkKICAgICAgICBwZW5kaW5nX3Rp
bWVyOiB0aHJlYWRpbmcuVGltZXIgfCBOb25lID0gTm9uZQogICAgICAgIHdpdGggX3JlbG9hZF90
aW1lcl9sb2NrOgogICAgICAgICAgICBpZiBfcmVsb2FkX3RpbWVyIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICAgICAgcGVuZGluZ190aW1lciA9IF9yZWxvYWRfdGltZXIKICAgICAgICAgICAgICAg
IF9yZWxvYWRfdGltZXIgPSBOb25lCiAgICAgICAgICAgICAgICBwZW5kaW5nX3RpbWVyLmNhbmNl
bCgpCiAgICAgICAgaWYgcGVuZGluZ190aW1lciBpcyBub3QgTm9uZSBhbmQgbm90IERSWV9SVU46
CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAg
ICAgICAgICAgICAgICAgICAgcmVsb2FkX3NpbmdfYm94KCkKICAgICAgICAgICAgZXhjZXB0IEV4
Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHBhc3MKCgpkZWYgYnVpbGRfcGFyc2VyKCkgLT4gYXJn
cGFyc2UuQXJndW1lbnRQYXJzZXI6CiAgICBwYXJzZXIgPSBhcmdwYXJzZS5Bcmd1bWVudFBhcnNl
cihwcm9nPSJzYi11c2VyIiwgZGVzY3JpcHRpb249InNpbmctYm94IEh5c3RlcmlhMi9UVUlDIOWk
mueUqOaIt+S4jua1gemHj+euoeeQhiIpCiAgICBzdWIgPSBwYXJzZXIuYWRkX3N1YnBhcnNlcnMo
ZGVzdD0iY29tbWFuZCIsIHJlcXVpcmVkPVRydWUpCiAgICBzdWIuYWRkX3BhcnNlcigiaW5pdCIs
IGhlbHA9IuWIneWni+WMluaVsOaNruW6k+S4juiuoeaVsOinhOWImSIpCiAgICBhZGQgPSBzdWIu
YWRkX3BhcnNlcigiYWRkIiwgaGVscD0i5Yib5bu655So5oi377yb56ys5LiA5Liq55So5oi36Ieq
5Yqo5oiQ5Li6566h55CG5ZGYIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAg
IGFkZC5hZGRfYXJndW1lbnQoInF1b3RhX2diIiwgaGVscD0i5rWB6YeP6aKd5bqm77yM5Y2V5L2N
IEdC77ybMCDooajnpLrkuI3pmZDph48iKQogICAgc3ViLmFkZF9wYXJzZXIoImxpc3QiLCBoZWxw
PSLliJflh7rlhajpg6jnlKjmiLflkozmgLvmtYHph48iKQogICAgc2hvdyA9IHN1Yi5hZGRfcGFy
c2VyKCJzaG93IiwgaGVscD0i5p+l55yL55So5oi344CB5a+G56CB5ZKM6K6i6ZiFIFVSTCIpCiAg
ICBzaG93LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgcXVvdGEgPSBzdWIuYWRkX3BhcnNl
cigicXVvdGEiLCBoZWxwPSLkv67mlLnnlKjmiLfmtYHph4/pop3luqYiKQogICAgcXVvdGEuYWRk
X2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQoInF1b3RhX2diIikK
ICAgIHJlc2V0ID0gc3ViLmFkZF9wYXJzZXIoInJlc2V0IiwgaGVscD0i5riF6Zu255So5oi357Sv
6K6h5rWB6YePIikKICAgIHJlc2V0LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgZW5hYmxl
ID0gc3ViLmFkZF9wYXJzZXIoImVuYWJsZSIsIGhlbHA9IuWQr+eUqOeUqOaItyIpCiAgICBlbmFi
bGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkaXNhYmxlID0gc3ViLmFkZF9wYXJzZXIo
ImRpc2FibGUiLCBoZWxwPSLlgZznlKjnlKjmiLciKQogICAgZGlzYWJsZS5hZGRfYXJndW1lbnQo
InVzZXJuYW1lIikKICAgIGRlbGV0ZSA9IHN1Yi5hZGRfcGFyc2VyKCJkZWxldGUiLCBoZWxwPSLl
iKDpmaTnlKjmiLciKQogICAgZGVsZXRlLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgZGVs
ZXRlLmFkZF9hcmd1bWVudCgiLS15ZXMiLCBhY3Rpb249InN0b3JlX3RydWUiKQogICAgcm90YXRl
X3Rva2VuID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS10b2tlbiIsIGhlbHA9Iui9ruaNouiuoumY
hSBVUkwiKQogICAgcm90YXRlX3Rva2VuLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgcm90
YXRlX3Bhc3N3b3JkID0gc3ViLmFkZF9wYXJzZXIoInJvdGF0ZS1wYXNzd29yZCIsIGhlbHA9Iui9
ruaNoiBIeXN0ZXJpYTIvVFVJQyDlr4bnoIEiKQogICAgcm90YXRlX3Bhc3N3b3JkLmFkZF9hcmd1
bWVudCgidXNlcm5hbWUiKQogICAgc3ViLmFkZF9wYXJzZXIoImNvbGxlY3QiLCBoZWxwPWFyZ3Bh
cnNlLlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoImNsZWFudXAiLCBoZWxwPWFyZ3BhcnNl
LlNVUFBSRVNTKQogICAgc3ViLmFkZF9wYXJzZXIoInJlbmRlciIsIGhlbHA9IumHjeW7uuWFqOmD
qOeUqOaIt+mFjee9riIpCiAgICBzdWIuYWRkX3BhcnNlcigibG9naW4tdXJsIiwgaGVscD0i55Sf
5oiQIDUg5YiG6ZKf5pyJ5pWI55qE5LiA5qyh5oCn566h55CG5ZGY572R6aG155m75b2V6ZO+5o6l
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
X3JlbmRlciwKICAgICAgICAgICAgICAgICAgICAibG9naW4tdXJsIjogY21kX2xvZ2luX3VybCwK
ICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGhhbmRsZXJzW2FyZ3MuY29tbWFuZF0o
Y29ubiwgYXJncykKICAgICAgICByZXR1cm4gMAogICAgZXhjZXB0IChNYW5hZ2VyRXJyb3IsIE9T
RXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vycm9yKSBhcyBleGM6
CiAgICAgICAgcHJpbnQoZiLplJnor6/vvJp7ZXhjfSIsIGZpbGU9c3lzLnN0ZGVycikKICAgICAg
ICByZXR1cm4gMQoKCmlmIF9fbmFtZV9fID09ICJfX21haW5fXyI6CiAgICByYWlzZSBTeXN0ZW1F
eGl0KG1haW4oKSkK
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
LWFjY2VudC1zb2Z0KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5iYWRnZS5tb2RlLWNh
bXB1cyB7IGJhY2tncm91bmQ6IHJnYmEoMTUsIDExOCwgMTEwLCAwLjE0KTsgY29sb3I6ICMwZjc2
NmU7IH0KICAgIC5iYWRnZS5tb2RlLW5vcm1hbCB7IGJhY2tncm91bmQ6IHJnYmEoMzcsIDk5LCAy
MzUsIDAuMTQpOyBjb2xvcjogIzI1NjNlYjsgfQogICAgW2RhdGEtdGhlbWU9ImRhcmsiXSAuYmFk
Z2UubW9kZS1jYW1wdXMgeyBiYWNrZ3JvdW5kOiByZ2JhKDQ1LCAyMTIsIDE5MSwgMC4xNik7IGNv
bG9yOiAjMmRkNGJmOyB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJdIC5iYWRnZS5tb2RlLW5vcm1h
bCB7IGJhY2tncm91bmQ6IHJnYmEoOTYsIDE2NSwgMjUwLCAwLjE2KTsgY29sb3I6ICM2MGE1ZmE7
IH0KICAgIC5iYWRnZS5wcmlvLWFkbWluIHsgYmFja2dyb3VuZDogIzExMTgyNzsgY29sb3I6ICNm
OGZhZmM7IGJvcmRlcjogMXB4IHNvbGlkIHJnYmEoMjU1LDI1NSwyNTUsLjE2KTsgcGFkZGluZzog
M3B4IDhweDsgfQogICAgLmJhZGdlLnByaW8tdmlwIHsgYmFja2dyb3VuZDogI2VkZTlmZTsgY29s
b3I6ICM2ZDI4ZDk7IHBhZGRpbmc6IDNweCA4cHg7IH0KICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0g
LmJhZGdlLnByaW8tdmlwIHsgYmFja2dyb3VuZDogIzJlMWI1MjsgY29sb3I6ICNjNGI1ZmQ7IH0K
ICAgIC5xb3MtcHJvZi1ncmlkIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5z
OiByZXBlYXQoNCwgbWlubWF4KDAsIDFmcikpOyBnYXA6IDhweDsgfQogICAgLnFvcy1wcm9mLWJ0
biB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGFsaWduLWl0
ZW1zOiBmbGV4LXN0YXJ0OyBnYXA6IDJweDsKICAgICAgcGFkZGluZzogOXB4IDEwcHg7IGJvcmRl
ci1yYWRpdXM6IDEwcHg7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgICBiYWNr
Z3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7IHRleHQtYWxpZ246
IGxlZnQ7CiAgICAgIHRyYW5zaXRpb246IGJvcmRlci1jb2xvciAuMTRzLCBiYWNrZ3JvdW5kIC4x
NHMsIGNvbG9yIC4xNHM7CiAgICB9CiAgICAucW9zLXByb2YtYnRuOmhvdmVyIHsgYm9yZGVyLWNv
bG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAucW9zLXByb2YtYnRuLmFjdGl2ZSB7CiAgICAgIGJv
cmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQp
OyBjb2xvcjogdmFyKC0tYWNjZW50KTsKICAgIH0KICAgIC5xb3MtcHJvZi1idG4gc3Ryb25nIHsg
Zm9udC1zaXplOiAxMnB4OyBmb250LXdlaWdodDogNjUwOyB9CiAgICAucW9zLXByb2YtYnRuIHNw
YW4geyBmb250LXNpemU6IDEwLjVweDsgY29sb3I6IHZhcigtLW11dGVkKTsgZm9udC12YXJpYW50
LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQogICAgLnFvcy1wcm9mLWJ0bi5hY3RpdmUgc3BhbiB7
IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBvcGFjaXR5OiAuODg7IH0KCiAgICAvKiBBZG1pbiBEZWRp
Y2F0ZWQgWm9uZSAqLwogICAgLmFkbWluLXpvbmUgeyBtYXJnaW46IDIycHggMCA2cHg7IH0KICAg
IC5hZG1pbi1jYXJkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7CiAgICAgIGJv
cmRlcjogMXB4IHNvbGlkIGNvbG9yLW1peChpbiBzcmdiLCB2YXIoLS1hY2NlbnQpIDM0JSwgdmFy
KC0tbGluZSkpOwogICAgICBib3JkZXItcmFkaXVzOiAxNnB4OyBwYWRkaW5nOiAxNnB4IDIwcHg7
IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGZsZXgt
ZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTJweDsKICAgIH0KICAgIC5hZG1pbi1jYXJkLWhlYWQg
ewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRl
bnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTJweDsgZmxleC13cmFwOiB3cmFwOwogICAgICBwYWRk
aW5nLWJvdHRvbTogMTBweDsgYm9yZGVyLWJvdHRvbTogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwog
ICAgfQogICAgLmFkbWluLWNhcmQtdGl0bGUgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZmxleDsg
YWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA4cHg7CiAgICAgIGZvbnQtc2l6ZTogMTJweDsgZm9u
dC13ZWlnaHQ6IDcwMDsgY29sb3I6IHZhcigtLWFjY2VudCk7IGxldHRlci1zcGFjaW5nOiAuMDFl
bTsKICAgIH0KICAgIC5hZG1pbi1jYXJkLW1haW4gewogICAgICBkaXNwbGF5OiBncmlkOyBncmlk
LXRlbXBsYXRlLWNvbHVtbnM6IG1pbm1heCgyMTBweCwgMS4xNWZyKSBtaW5tYXgoMjgwcHgsIDEu
NWZyKSBhdXRvOwogICAgICBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDE2cHg7CiAgICB9CiAg
ICAuYWRtaW4tbWV0cmljcyB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47
IGdhcDogOHB4OyBtaW4td2lkdGg6IDA7IH0KICAgIC5hZG1pbi1zdGF0cyB7CiAgICAgIGRpc3Bs
YXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDQsIG1pbm1heCgwLCAxZnIp
KTsgZ2FwOiA4cHg7CiAgICAgIHBhZGRpbmc6IDhweCAxMXB4OyBib3JkZXItcmFkaXVzOiAxMXB4
OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOwogICAgfQogICAgLmFkbWluLXN0YXRzIHNw
YW4geyBkaXNwbGF5OiBibG9jazsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQp
OyB9CiAgICAuYWRtaW4tc3RhdHMgc3Ryb25nIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTog
MTJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgbWFyZ2luLXRvcDogMXB4
OyB9CiAgICAuYWRtaW4tYWN0aW9ucyB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50
ZXI7IGdhcDogOHB4OyBmbGV4LXdyYXA6IHdyYXA7IGp1c3RpZnktY29udGVudDogZmxleC1lbmQ7
IH0KICAgIC5hZG1pbi1ub3RpY2UgewogICAgICBwYWRkaW5nOiAxMHB4IDEycHg7IGJvcmRlci1y
YWRpdXM6IDExcHg7IGZvbnQtc2l6ZTogMTJweDsgbGluZS1oZWlnaHQ6IDEuNTsKICAgICAgYmFj
a2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgYm9yZGVy
OiAxcHggc29saWQgY29sb3ItbWl4KGluIHNyZ2IsIHZhcigtLWFjY2VudCkgMjglLCB0cmFuc3Bh
cmVudCk7CiAgICB9CgogICAgLyogUW9TIFNldHRpbmdzIENhcmQgKi8KICAgIC5zZXR0aW5ncy1z
dGFjayB7IGRpc3BsYXk6IGdyaWQ7IGdhcDogMThweDsgbWF4LXdpZHRoOiA2MDBweDsgfQogICAg
LnFvcy1iYXIgewogICAgICBkaXNwbGF5OiBmbGV4OyBoZWlnaHQ6IDEwcHg7IGJvcmRlci1yYWRp
dXM6IDk5cHg7IG92ZXJmbG93OiBoaWRkZW47CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZh
Y2UtMik7IGdhcDogMnB4OwogICAgfQogICAgLnFvcy1zZWcgeyBoZWlnaHQ6IDEwMCU7IHRyYW5z
aXRpb246IHdpZHRoIC4yNXMgZWFzZTsgfQogICAgLnFvcy1zZWcuYWRtaW4geyBiYWNrZ3JvdW5k
OiB2YXIoLS1pbmspOyB9CiAgICAucW9zLXNlZy52aXAgeyBiYWNrZ3JvdW5kOiAjN2MzYWVkOyB9
CiAgICAucW9zLXNlZy5zdGQgeyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQpOyBvcGFjaXR5OiAu
NzsgfQogICAgW2RhdGEtdGhlbWU9ImRhcmsiXSAucW9zLXNlZy52aXAgeyBiYWNrZ3JvdW5kOiAj
YTc4YmZhOyB9CiAgICAucW9zLWxlZ2VuZCB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0
ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMHB4OyBm
bGV4LXdyYXA6IHdyYXA7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVk
KTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgIH0KICAgIC5xb3MtZG90
IHsKICAgICAgZGlzcGxheTogaW5saW5lLWJsb2NrOyB3aWR0aDogOHB4OyBoZWlnaHQ6IDhweDsg
Ym9yZGVyLXJhZGl1czogNTAlOyBtYXJnaW4tcmlnaHQ6IDVweDsgdmVydGljYWwtYWxpZ246IG1p
ZGRsZTsKICAgIH0KICAgIC5xb3MtZG90LmFkbWluIHsgYmFja2dyb3VuZDogdmFyKC0taW5rKTsg
fQogICAgLnFvcy1kb3QudmlwIHsgYmFja2dyb3VuZDogIzdjM2FlZDsgfQogICAgLnFvcy1kb3Qu
c3RkIHsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50KTsgb3BhY2l0eTogLjc1OyB9CiAgICBbZGF0
YS10aGVtZT0iZGFyayJdIC5xb3MtZG90LnZpcCB7IGJhY2tncm91bmQ6ICNhNzhiZmE7IH0KICAg
IC5uZXQtYmFkZ2UgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZmxleDsgYWxpZ24taXRlbXM6IGNl
bnRlcjsKICAgICAgcGFkZGluZzogM3B4IDlweDsgYm9yZGVyLXJhZGl1czogOTlweDsgZm9udC1z
aXplOiAxMXB4OyBmb250LXdlaWdodDogNjUwOwogICAgICBsZXR0ZXItc3BhY2luZzogMC4wMWVt
OyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgLm5ldC12NiB7IGJhY2tncm91bmQ6ICNk
Y2ZjZTc7IGNvbG9yOiAjMDQ3ODU3OyB9CiAgICAubmV0LXY0IHsgYmFja2dyb3VuZDogI2ZlZjNj
NzsgY29sb3I6ICNiNDUzMDk7IH0KICAgIC5uZXQtZHVhbCB7IGJhY2tncm91bmQ6ICNkYmVhZmU7
IGNvbG9yOiAjMWQ0ZWQ4OyB9CiAgICAubmV0LWlkbGUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJm
YWNlLTIpOyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXdlaWdodDogNTAwOyB9CiAgICBbZGF0
YS10aGVtZT0iZGFyayJdIC5uZXQtdjYgeyBiYWNrZ3JvdW5kOiAjMGYyZjIyOyBjb2xvcjogIzM0
ZDM5OTsgfQogICAgW2RhdGEtdGhlbWU9ImRhcmsiXSAubmV0LXY0IHsgYmFja2dyb3VuZDogIzM2
MjUwYjsgY29sb3I6ICNmYmJmMjQ7IH0KICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0gLm5ldC1kdWFs
IHsgYmFja2dyb3VuZDogIzE3Mjg0YTsgY29sb3I6ICM2MGE1ZmE7IH0KCiAgICAvKiBWaWV3cyAq
LwogICAgLnZpZXcgeyBkaXNwbGF5OiBub25lOyB9CiAgICAudmlldy5hY3RpdmUgeyBkaXNwbGF5
OiBibG9jazsgfQoKICAgIC8qIDJ4MiBPdmVydmlldyBHcmlkICovCiAgICAub3ZlcnZpZXctZ3Jp
ZCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7CiAgICAgIGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVw
ZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsKICAgICAgZ3JpZC1hdXRvLXJvd3M6IDFmcjsKICAgICAg
Z2FwOiAxNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAyNHB4OwogICAgfQogICAgLm92LWNhcmQg
ewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFy
KC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAgICAgIHBhZGRpbmc6IDE4cHggMjBweDsg
ZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsganVzdGlmeS1jb250ZW50OiBz
cGFjZS1iZXR3ZWVuOwogICAgICBtaW4taGVpZ2h0OiAxODJweDsgYm94LXNoYWRvdzogdmFyKC0t
c2hhZG93LXNtKTsKICAgIH0KICAgIC52LWxhYmVsIHsKICAgICAgZm9udC1zaXplOiAxMnB4OyBj
b2xvcjogdmFyKC0tbXV0ZWQpOwogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6
IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogOHB4OwogICAgfQogICAg
LnYtYmlnIHsKICAgICAgZm9udC1zaXplOiAyOHB4OyBmb250LXdlaWdodDogNzAwOyBsZXR0ZXIt
c3BhY2luZzogLTAuMDNlbTsKICAgICAgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVt
czsgbWFyZ2luOiA0cHggMCA0cHg7IGxpbmUtaGVpZ2h0OiAxLjI7CiAgICB9CiAgICAudi1iaWcg
LnYtdW5pdCB7IGZvbnQtc2l6ZTogMTRweDsgZm9udC13ZWlnaHQ6IDUwMDsgY29sb3I6IHZhcigt
LW11dGVkKTsgbWFyZ2luLWxlZnQ6IDRweDsgfQogICAgLnYtc3ViIHsgZm9udC1zaXplOiAxMnB4
OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1z
OyB9CiAgICAudHJhY2sgeyBoZWlnaHQ6IDdweDsgYm9yZGVyLXJhZGl1czogOTlweDsgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgb3ZlcmZsb3c6IGhpZGRlbjsgbWFyZ2luOiAxMHB4IDAg
OHB4OyB9CiAgICAuYmFyIHsgaGVpZ2h0OiAxMDAlOyBib3JkZXItcmFkaXVzOiBpbmhlcml0OyBi
YWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQpOyB0cmFuc2l0aW9uOiB3aWR0aCAuMjVzIGVhc2U7IH0K
ICAgIC5iYXIud2FybiB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4pOyB9CiAgICAuYmFyLmRhbmdl
ciB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlcik7IH0KCiAgICAvKiAzMC1kYXkgSGlzdG9yeSBD
aGFydCAqLwogICAgLmhpc3QtaGVhZC1yaWdodCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1z
OiBjZW50ZXI7IGdhcDogNnB4OyBtaW4td2lkdGg6IDA7IH0KICAgIC5oaXN0LXNlbGVjdCB7CiAg
ICAgIGhlaWdodDogMjVweDsgbWF4LXdpZHRoOiAxNDhweDsgcGFkZGluZzogMCA3cHg7IGJvcmRl
ci1yYWRpdXM6IDdweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tn
cm91bmQ6IHZhcigtLWJnKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgICBmb250LXNpemU6IDEx
cHg7IG91dGxpbmU6IG5vbmU7CiAgICB9CiAgICAuaGlzdC1zZWxlY3Q6Zm9jdXMgeyBib3JkZXIt
Y29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5oaXN0LXdyYXAgeyBwb3NpdGlvbjogcmVsYXRp
dmU7IG1hcmdpbi10b3A6IDZweDsgfQogICAgLmhpc3Qtc3ZnIHsgZGlzcGxheTogYmxvY2s7IHdp
ZHRoOiAxMDAlOyBoZWlnaHQ6IDExMnB4OyBvdmVyZmxvdzogdmlzaWJsZTsgfQogICAgLmhpc3Qt
YmFyIHsgZmlsbDogdmFyKC0taW5rKTsgb3BhY2l0eTogLjcyOyB0cmFuc2l0aW9uOiBvcGFjaXR5
IC4xMnMsIGZpbGwgLjEyczsgfQogICAgLmhpc3QtYmFyLnplcm8geyBmaWxsOiB2YXIoLS1saW5l
KTsgb3BhY2l0eTogLjg7IH0KICAgIC5oaXN0LWJhci5hY3RpdmUgeyBmaWxsOiB2YXIoLS1hY2Nl
bnQpOyBvcGFjaXR5OiAxOyB9CiAgICAuaGlzdC1oaXQgeyBmaWxsOiB0cmFuc3BhcmVudDsgY3Vy
c29yOiBwb2ludGVyOyB9CiAgICAuaGlzdC10b29sdGlwIHsKICAgICAgcG9zaXRpb246IGFic29s
dXRlOyB0b3A6IDRweDsgei1pbmRleDogMTA7IHBvaW50ZXItZXZlbnRzOiBub25lOwogICAgICBw
YWRkaW5nOiA3cHggMTBweDsgYm9yZGVyLXJhZGl1czogOXB4OwogICAgICBiYWNrZ3JvdW5kOiB2
YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93
LW1kKTsKICAgICAgZm9udC1zaXplOiAxMXB4OyBsaW5lLWhlaWdodDogMS40NTsgZm9udC12YXJp
YW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgICAgd2hpdGUtc3BhY2U6IG5vd3JhcDsgZGlz
cGxheTogbm9uZTsKICAgIH0KICAgIC5oaXN0LXRvb2x0aXAuc2hvdyB7IGRpc3BsYXk6IGJsb2Nr
OyB9CgogICAgLyogU2VydmVyIE1vbnRobHkgUXVvdGEgRG9udXQgQ2FyZCAqLwogICAgLnF1b3Rh
LWJvZHkgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDIy
cHg7IG1hcmdpbi10b3A6IDEwcHg7IGZsZXg6IDEgMSBhdXRvOwogICAgfQogICAgLmRvbnV0LXdy
YXAgewogICAgICBwb3NpdGlvbjogcmVsYXRpdmU7IHdpZHRoOiAxMThweDsgaGVpZ2h0OiAxMThw
eDsgZmxleDogMCAwIDExOHB4OwogICAgICBkaXNwbGF5OiBncmlkOyBwbGFjZS1pdGVtczogY2Vu
dGVyOwogICAgfQogICAgLmRvbnV0LXN2ZyB7IHdpZHRoOiAxMThweDsgaGVpZ2h0OiAxMThweDsg
ZGlzcGxheTogYmxvY2s7IH0KICAgIC5kb251dC10cmFjayB7IGZpbGw6IG5vbmU7IHN0cm9rZTog
dmFyKC0tc3VyZmFjZS0yKTsgc3Ryb2tlLXdpZHRoOiAxMTsgfQogICAgLmRvbnV0LWFyYyB7CiAg
ICAgIGZpbGw6IG5vbmU7IHN0cm9rZTogdmFyKC0tYWNjZW50KTsgc3Ryb2tlLXdpZHRoOiAxMTsg
c3Ryb2tlLWxpbmVjYXA6IHJvdW5kOwogICAgICB0cmFuc2l0aW9uOiBzdHJva2UtZGFzaG9mZnNl
dCAuMzVzIGVhc2UsIHN0cm9rZSAuMnMgZWFzZSwgb3BhY2l0eSAuMnMgZWFzZTsKICAgIH0KICAg
IC5kb251dC1hcmMud2FybiB7IHN0cm9rZTogdmFyKC0td2Fybik7IH0KICAgIC5kb251dC1hcmMu
ZGFuZ2VyIHsgc3Ryb2tlOiB2YXIoLS1kYW5nZXIpOyB9CiAgICAuZG9udXQtY2VudGVyIHsKICAg
ICAgcG9zaXRpb246IGFic29sdXRlOyBpbnNldDogMDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJl
Y3Rpb246IGNvbHVtbjsKICAgICAgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50
OiBjZW50ZXI7IHRleHQtYWxpZ246IGNlbnRlcjsgcG9pbnRlci1ldmVudHM6IG5vbmU7CiAgICB9
CiAgICAuZG9udXQtcGN0IHsKICAgICAgZm9udC1zaXplOiAyMHB4OyBmb250LXdlaWdodDogNzUw
OyBsZXR0ZXItc3BhY2luZzogLTAuMDNlbTsgbGluZS1oZWlnaHQ6IDEuMTU7CiAgICAgIGZvbnQt
dmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgIH0K
ICAgIC5kb251dC1zdWIgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1h
cmdpbi10b3A6IDJweDsgfQogICAgLnF1b3RhLWt2IHsKICAgICAgZmxleDogMSAxIGF1dG87IG1p
bi13aWR0aDogMDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4
cHg7CiAgICB9CiAgICAucXVvdGEtcm93IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRl
bXM6IGJhc2VsaW5lOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsK
ICAgICAgZm9udC1zaXplOiAxMnB4OwogICAgfQogICAgLnF1b3RhLXJvdyBzcGFuIHsgY29sb3I6
IHZhcigtLW11dGVkKTsgd2hpdGUtc3BhY2U6IG5vd3JhcDsgfQogICAgLnF1b3RhLXJvdyBzdHJv
bmcgewogICAgICBmb250LXdlaWdodDogNjUwOyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxh
ci1udW1zOyB0ZXh0LWFsaWduOiByaWdodDsKICAgICAgY29sb3I6IHZhcigtLXRleHQpOyB3aGl0
ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcuZ29vZCB7IGNvbG9y
OiB2YXIoLS1nb29kKTsgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcuZGFuZ2VyIHsgY29sb3I6IHZh
cigtLWRhbmdlcik7IH0KCiAgICAvKiBTeXN0ZW0gSGVhbHRoIEdyaWQgKi8KICAgIC5zeXMtZ3Jp
ZCB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7
IGdhcDogMTBweDsgbWFyZ2luOiAxMHB4IDA7IH0KICAgIC5zeXMtcGlsbCB7IGJhY2tncm91bmQ6
IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlci1yYWRpdXM6IDEwcHg7IHBhZGRpbmc6IDEwcHggMTJw
eDsgfQogICAgLnN5cy1waWxsIHNwYW4geyBkaXNwbGF5OiBibG9jazsgZm9udC1zaXplOiAxMXB4
OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB9CiAgICAuc3lzLXBpbGwgc3Ryb25nIHsgZm9udC1zaXpl
OiAxNXB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyBkaXNwbGF5OiBibG9j
azsgbWFyZ2luLXRvcDogMnB4OyBjb2xvcjogdmFyKC0tdGV4dCk7IH0KICAgIC5zeXMtbWluaSB7
IGhlaWdodDogNHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1saW5l
KTsgb3ZlcmZsb3c6IGhpZGRlbjsgbWFyZ2luLXRvcDogOHB4OyB9CiAgICAuc3lzLW1pbmkgaSB7
IGRpc3BsYXk6IGJsb2NrOyBoZWlnaHQ6IDEwMCU7IGJhY2tncm91bmQ6IHZhcigtLWFjY2VudCk7
IGJvcmRlci1yYWRpdXM6IGluaGVyaXQ7IHRyYW5zaXRpb246IHdpZHRoIC4yNXMgZWFzZTsgfQog
ICAgLnN5cy1taW5pIGkud2FybiB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4pOyB9CiAgICAuc3lz
LW1pbmkgaS5kYW5nZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXIpOyB9CgogICAgLyogVXNl
cnMgU2VjdGlvbiAqLwogICAgLnNlYy1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24t
aXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOwogICAgICBnYXA6
IDEycHg7IGZsZXgtd3JhcDogd3JhcDsgbWFyZ2luOiAyNHB4IDAgMTRweDsKICAgIH0KICAgIC5z
ZWMtaGVhZCBoMiB7IG1hcmdpbjogMDsgZm9udC1zaXplOiAxN3B4OyBmb250LXdlaWdodDogNzAw
OyB9CiAgICAuc2VjLWFjdGlvbnMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBnYXA6IDEwcHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLnNlZyB7CiAgICAgIGRpc3BsYXk6
IGlubGluZS1mbGV4OyBwYWRkaW5nOiAzcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7CiAgICAgIGJh
Y2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUp
OwogICAgfQogICAgLnNlZyBidXR0b24gewogICAgICBib3JkZXI6IDA7IGJhY2tncm91bmQ6IHRy
YW5zcGFyZW50OyBjb2xvcjogdmFyKC0tbXV0ZWQpOwogICAgICBwYWRkaW5nOiA0cHggMTFweDsg
Ym9yZGVyLXJhZGl1czogN3B4OyBmb250LXNpemU6IDEycHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAg
ICAgIHRyYW5zaXRpb246IGJhY2tncm91bmQgLjE1cywgY29sb3IgLjE1czsKICAgIH0KICAgIC5z
ZWcgYnV0dG9uLmFjdGl2ZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBjb2xvcjogdmFy
KC0tdGV4dCk7IGJveC1zaGFkb3c6IDAgMXB4IDNweCByZ2JhKDAsMCwwLC4wNik7IH0KCiAgICAv
KiBVc2VyIENhcmRzICovCiAgICAudXNlci1jYXJkcyB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVt
cGxhdGUtY29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsgZ2FwOiAxNnB4OyB9CiAg
ICAudS1jYXJkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4
IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAgICBwYWRkaW5nOiAx
OHB4IDIwcHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTNw
eDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgICAgdHJhbnNpdGlvbjog
Ym9yZGVyLWNvbG9yIC4xNXMsIGJveC1zaGFkb3cgLjE1czsKICAgIH0KICAgIC51LWNhcmQ6aG92
ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLW11dGVkKTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93
LW1kKTsgfQogICAgLnUtY2FyZC5pcy1kaXNhYmxlZCB7IG9wYWNpdHk6IC44ODsgfQogICAgLnUt
dG9wIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7IGp1c3RpZnktY29u
dGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMnB4OyB9CiAgICAudS1pZCB7IGRpc3BsYXk6IGZs
ZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogMTJweDsgbWluLXdpZHRoOiAwOyB9CiAgICAu
YXZhdGFyIHsKICAgICAgd2lkdGg6IDQwcHg7IGhlaWdodDogNDBweDsgYm9yZGVyLXJhZGl1czog
MTJweDsgZGlzcGxheTogZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgZmxleDogMCAwIGF1dG87
CiAgICAgIGZvbnQtd2VpZ2h0OiA3MDA7IGZvbnQtc2l6ZTogMTVweDsgYmFja2dyb3VuZDogdmFy
KC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgfQogICAgLmF2YXRhci5hZG0g
eyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsgfQogICAgLnUt
bmFtZS1yb3cgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDZweDsg
ZmxleC13cmFwOiB3cmFwOyB9CiAgICAudS1uYW1lIHsgZm9udC1zaXplOiAxNXB4OyBmb250LXdl
aWdodDogNzAwOyB3b3JkLWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC51LXJvbGUgeyBmb250LXNp
emU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC51LW5vdGUgeyBmb250LXNpemU6
IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDFweDsgd29yZC1icmVhazog
YnJlYWstd29yZDsgfQogICAgLnUtcG9ydHMgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXIt
bnVtczsgfQogICAgLnUtYmFkZ2VzIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRl
cjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA2cHg7IGZsZXgtd3JhcDogd3JhcDsg
fQogICAgLnUtc3RhdHMgewogICAgICBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVt
bnM6IHJlcGVhdCg0LCBtaW5tYXgoMCwgMWZyKSk7IGdhcDogOHB4OwogICAgICBwYWRkaW5nOiAx
MHB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDEycHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2Ut
Mik7CiAgICB9CiAgICAudS1zdGF0cyBzcGFuIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTog
MTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLnUtc3RhdHMgc3Ryb25nIHsgZGlzcGxh
eTogYmxvY2s7IGZvbnQtc2l6ZTogMTJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXIt
bnVtczsgbWFyZ2luLXRvcDogMnB4OyB9CiAgICAudS1mb290IHsKICAgICAgZGlzcGxheTogZmxl
eDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4
cHg7CiAgICAgIHBhZGRpbmctdG9wOiAxMHB4OyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0t
bGluZSk7CiAgICB9CgogICAgLyogVGFibGUgVmlldyAqLwogICAgLnRhYmxlLXdyYXAgewogICAg
ICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGlu
ZSk7IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAgICAgIG92ZXJmbG93LXg6IGF1dG87IGJveC1zaGFk
b3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9CiAgICB0YWJsZSB7IHdpZHRoOiAxMDAlOyBtaW4t
d2lkdGg6IDk4MHB4OyBib3JkZXItY29sbGFwc2U6IGNvbGxhcHNlOyB9CiAgICB0aCB7CiAgICAg
IHBhZGRpbmc6IDExcHggMTRweDsgdGV4dC1hbGlnbjogbGVmdDsgZm9udC1zaXplOiAxMnB4OyBm
b250LXdlaWdodDogNjAwOwogICAgICBjb2xvcjogdmFyKC0tbXV0ZWQpOyBiYWNrZ3JvdW5kOiB2
YXIoLS1zdXJmYWNlLTIpOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgdGQgewogICAg
ICBwYWRkaW5nOiAxM3B4IDE0cHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsK
ICAgICAgZm9udC1zaXplOiAxM3B4OyB2ZXJ0aWNhbC1hbGlnbjogbWlkZGxlOyBmb250LXZhcmlh
bnQtbnVtZXJpYzogdGFidWxhci1udW1zOwogICAgfQogICAgdGJvZHkgdHI6Zmlyc3QtY2hpbGQg
dGQgeyBib3JkZXItdG9wOiAwOyB9CiAgICAudC11c2VyIHsgZGlzcGxheTogZmxleDsgYWxpZ24t
aXRlbXM6IGNlbnRlcjsgZ2FwOiAxMHB4OyB9CiAgICAudC11c2VyIC5hdmF0YXIgeyB3aWR0aDog
MzJweDsgaGVpZ2h0OiAzMnB4OyBib3JkZXItcmFkaXVzOiA5cHg7IGZvbnQtc2l6ZTogMTNweDsg
fQogICAgLnQtbWV0YS1jb2wgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1u
OyBnYXA6IDRweDsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7IH0KICAgIC50LXF1b3RhIHsgbWlu
LXdpZHRoOiAxNzBweDsgfQogICAgLnQtcXVvdGEtdG9wIHsgZGlzcGxheTogZmxleDsganVzdGlm
eS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDhweDsgZm9udC1zaXplOiAxMnB4OyB9CiAg
ICAudC1hY3Rpb25zIHsgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsg
Z2FwOiA2cHg7IHdoaXRlLXNwYWNlOiBub3dyYXA7IH0KICAgIC5lbXB0eS1ib3ggewogICAgICBw
YWRkaW5nOiA0OHB4IDIwcHg7IHRleHQtYWxpZ246IGNlbnRlcjsgY29sb3I6IHZhcigtLW11dGVk
KTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZh
cigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAgfQoKICAgIC8qIFBsYWNlaG9sZGVy
ICYgU2V0dGluZ3MgQ2FyZHMgKi8KICAgIC5jYXJkLXBhbmVsIHsKICAgICAgYmFja2dyb3VuZDog
dmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFk
aXVzOiAxNnB4OwogICAgICBwYWRkaW5nOiAyMnB4IDI0cHg7IGJveC1zaGFkb3c6IHZhcigtLXNo
YWRvdy1zbSk7CiAgICB9CiAgICAucGxhY2Vob2xkZXItZ3JpZCB7CiAgICAgIGRpc3BsYXk6IGdy
aWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIG1pbm1heCgwLCAxZnIpKTsgZ2Fw
OiAxNHB4OyBtYXJnaW4tdG9wOiAxOHB4OwogICAgfQogICAgLnBsYWNlaG9sZGVyLWl0ZW0gewog
ICAgICBwYWRkaW5nOiAxNHB4IDE2cHg7IGJvcmRlci1yYWRpdXM6IDEycHg7IGJhY2tncm91bmQ6
IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQog
ICAgLnBsYWNlaG9sZGVyLWl0ZW0gc3Ryb25nIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTog
MTNweDsgbWFyZ2luLWJvdHRvbTogNHB4OyB9CiAgICAucGxhY2Vob2xkZXItaXRlbSBwIHsgbWFy
Z2luOiAwOyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KCiAgICAvKiBT
d2l0Y2ggKi8KICAgIC5zd2l0Y2gtcm93IHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1j
b250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDE0cHg7CiAg
ICAgIHBhZGRpbmc6IDEzcHggMTVweDsgYm9yZGVyLXJhZGl1czogMTJweDsgYmFja2dyb3VuZDog
dmFyKC0tc3VyZmFjZS0yKTsKICAgIH0KICAgIC5zd2l0Y2ggewogICAgICB3aWR0aDogMzZweDsg
aGVpZ2h0OiAyMHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBib3JkZXI6IDA7IHBhZGRpbmc6IDJw
eDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tbGluZSk7IGZsZXg6IDAgMCBhdXRvOyB0cmFuc2l0
aW9uOiBiYWNrZ3JvdW5kIC4xNXM7CiAgICB9CiAgICAuc3dpdGNoLm9uIHsgYmFja2dyb3VuZDog
dmFyKC0tYWNjZW50KTsgfQogICAgLnN3aXRjaDo6YWZ0ZXIgewogICAgICBjb250ZW50OiAiIjsg
d2lkdGg6IDE2cHg7IGhlaWdodDogMTZweDsgYm9yZGVyLXJhZGl1czogNTAlOyBiYWNrZ3JvdW5k
OiAjZmZmOwogICAgICBkaXNwbGF5OiBibG9jazsgdHJhbnNpdGlvbjogdHJhbnNmb3JtIC4xNXM7
IGJveC1zaGFkb3c6IDAgMXB4IDJweCByZ2JhKDAsMCwwLC4yKTsKICAgIH0KICAgIC5zd2l0Y2gu
b246OmFmdGVyIHsgdHJhbnNmb3JtOiB0cmFuc2xhdGVYKDE2cHgpOyB9CgogICAgLyogRm9ybSBG
aWVsZHMgKi8KICAgIC5maWVsZCB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1
bW47IGdhcDogNXB4OyB9CiAgICAuZmllbGQgbGFiZWwgeyBmb250LXNpemU6IDEycHg7IGZvbnQt
d2VpZ2h0OiA2MDA7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5oZWxwIHsgZm9udC1zaXpl
OiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBsaW5lLWhlaWdodDogMS40NTsgfQoKICAgIC8q
IFJpZ2h0IFNsaWRlLW92ZXIgRHJhd2VyICovCiAgICAuZHJhd2VyLW1hc2sgewogICAgICBwb3Np
dGlvbjogZml4ZWQ7IGluc2V0OiAwOyBiYWNrZ3JvdW5kOiByZ2JhKDAsMCwwLC4zMik7IHotaW5k
ZXg6IDQwOwogICAgICBvcGFjaXR5OiAwOyBwb2ludGVyLWV2ZW50czogbm9uZTsgdHJhbnNpdGlv
bjogb3BhY2l0eSAuMnM7CiAgICB9CiAgICAuZHJhd2VyLW1hc2sub3BlbiB7IG9wYWNpdHk6IDE7
IHBvaW50ZXItZXZlbnRzOiBhdXRvOyB9CiAgICAuZHJhd2VyIHsKICAgICAgcG9zaXRpb246IGZp
eGVkOyB0b3A6IDEycHg7IHJpZ2h0OiAxMnB4OyBib3R0b206IDEycHg7IHdpZHRoOiA0MDBweDsg
bWF4LXdpZHRoOiBjYWxjKDEwMHZ3IC0gMjRweCk7CiAgICAgIHotaW5kZXg6IDUwOyBiYWNrZ3Jv
dW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRl
ci1yYWRpdXM6IDE4cHg7CiAgICAgIGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1sZyk7IHBhZGRp
bmc6IDIycHg7CiAgICAgIHRyYW5zZm9ybTogdHJhbnNsYXRlWCgxMTAlKTsgdHJhbnNpdGlvbjog
dHJhbnNmb3JtIC4yMnMgY3ViaWMtYmV6aWVyKC4xNiwxLC4zLDEpOwogICAgICBkaXNwbGF5OiBm
bGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7IG92ZXJmbG93LXk6IGF1dG87
CiAgICB9CiAgICAuZHJhd2VyLm9wZW4geyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVgoMCk7IH0KICAg
IC5kcmF3ZXItaGVhZCB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGp1c3RpZnktY29udGVudDogc3Bh
Y2UtYmV0d2VlbjsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7IGdhcDogMTJweDsKICAgICAgcGFk
ZGluZy1ib3R0b206IDEycHg7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsK
ICAgIH0KICAgIC5kcmF3ZXItZm9ybSB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBj
b2x1bW47IGdhcDogMTRweDsgfQogICAgLmRhbmdlci16b25lIHsKICAgICAgbWFyZ2luLXRvcDog
NHB4OyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0tbGluZSk7IHBhZGRpbmctdG9wOiAxNHB4
OwogICAgICBkaXNwbGF5OiBncmlkOyBnYXA6IDlweDsKICAgIH0KICAgIC5kYW5nZXItcm93IHsg
ZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnIgMWZyOyBnYXA6IDhweDsg
fQoKICAgIC8qIERpYWxvZ3MgKi8KICAgIGRpYWxvZyB7CiAgICAgIHdpZHRoOiBtaW4oNDQwcHgs
IGNhbGMoMTAwJSAtIDI4cHgpKTsgbWF4LWhlaWdodDogY2FsYygxMDB2aCAtIDI4cHgpOyBwYWRk
aW5nOiAwOwogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1
czogMThweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS10
ZXh0KTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsKICAgICAgcG9zaXRpb246IGZpeGVk
OyBvdmVyZmxvdzogaGlkZGVuOwogICAgICB0cmFuc2l0aW9uOiBvcGFjaXR5IC4ycyBlYXNlLCB0
cmFuc2Zvcm0gLjJzIGVhc2U7CiAgICB9CiAgICBkaWFsb2cuZGxnLWNsb3NpbmcgeyBvcGFjaXR5
OiAwOyB0cmFuc2Zvcm06IHNjYWxlKC45Nik7IHBvaW50ZXItZXZlbnRzOiBub25lOyB9CiAgICBk
aWFsb2cuZGxnLXNoYWtlLCAuZHJhd2VyLmRsZy1zaGFrZSB7IGFuaW1hdGlvbjogZGxnU2hha2Ug
LjMycyBlYXNlOyB9CiAgICBAa2V5ZnJhbWVzIGRsZ1NoYWtlIHsKICAgICAgMCUsMTAwJSB7IHRy
YW5zZm9ybTogdHJhbnNsYXRlWCgwKTsgfQogICAgICAyMCUsNjAlIHsgdHJhbnNmb3JtOiB0cmFu
c2xhdGVYKC02cHgpOyB9CiAgICAgIDQwJSw4MCUgeyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVgoNnB4
KTsgfQogICAgfQogICAgZGlhbG9nOjpiYWNrZHJvcCB7IGJhY2tncm91bmQ6IHJnYmEoMCwwLDAs
LjM2KTsgYmFja2Ryb3AtZmlsdGVyOiBibHVyKDJweCk7IHRyYW5zaXRpb246IG9wYWNpdHkgLjJz
IGVhc2U7IH0KICAgIGRpYWxvZy5kbGctY2xvc2luZzo6YmFja2Ryb3AgeyBvcGFjaXR5OiAwOyB9
CgogICAgLyogRnJvc3RlZCBBc3luYyBBY3Rpb24gT3ZlcmxheSBpbnNpZGUgRGlhbG9ncyAvIERy
YXdlciAqLwogICAgLmFzeW5jLW92ZXJsYXkgewogICAgICBwb3NpdGlvbjogYWJzb2x1dGU7IGlu
c2V0OiAwOyB6LWluZGV4OiAzMDsKICAgICAgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246
IGNvbHVtbjsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBjZW50ZXI7IGdh
cDogMTJweDsKICAgICAgcGFkZGluZzogMjRweDsgdGV4dC1hbGlnbjogY2VudGVyOwogICAgICBi
YWNrZ3JvdW5kOiByZ2JhKDI1NSwgMjU1LCAyNTUsIC44Nik7CiAgICAgIGJhY2tkcm9wLWZpbHRl
cjogYmx1cig2cHgpOwogICAgICAtd2Via2l0LWJhY2tkcm9wLWZpbHRlcjogYmx1cig2cHgpOwog
ICAgICBib3JkZXItcmFkaXVzOiBpbmhlcml0OwogICAgICBvcGFjaXR5OiAwOyB0cmFuc2l0aW9u
OiBvcGFjaXR5IC4xOHMgZWFzZTsKICAgIH0KICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0gLmFzeW5j
LW92ZXJsYXkgeyBiYWNrZ3JvdW5kOiByZ2JhKDI0LCAyNCwgMjcsIC44Nik7IH0KICAgIC5hc3lu
Yy1vdmVybGF5LnNob3cgeyBvcGFjaXR5OiAxOyB9CiAgICAuYXN5bmMtc3Bpbm5lciB7CiAgICAg
IHdpZHRoOiAzOHB4OyBoZWlnaHQ6IDM4cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgYm9y
ZGVyOiAzcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci10b3AtY29sb3I6IHZhcigtLWFjY2Vu
dCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNTcGluIC43NXMgbGluZWFyIGluZmluaXRlOwogICAg
fQogICAgQGtleWZyYW1lcyBhc3luY1NwaW4geyB0byB7IHRyYW5zZm9ybTogcm90YXRlKDM2MGRl
Zyk7IH0gfQogICAgLmFzeW5jLWNoZWNrIHsKICAgICAgd2lkdGg6IDQ0cHg7IGhlaWdodDogNDRw
eDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBkaXNwbGF5OiBncmlkOyBwbGFjZS1pdGVtczog
Y2VudGVyOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1nb29kLXNvZnQpOyBjb2xvcjogdmFyKC0t
Z29vZCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNQb3AgLjI0cyBjdWJpYy1iZXppZXIoLjIyLCAx
LCAuMzYsIDEpOwogICAgfQogICAgQGtleWZyYW1lcyBhc3luY1BvcCB7IDAlIHsgdHJhbnNmb3Jt
OiBzY2FsZSguNjUpOyBvcGFjaXR5OiAwOyB9IDEwMCUgeyB0cmFuc2Zvcm06IHNjYWxlKDEpOyBv
cGFjaXR5OiAxOyB9IH0KICAgIC5hc3luYy1jaGVjayBzdmcgeyB3aWR0aDogMjRweDsgaGVpZ2h0
OiAyNHB4OyB9CiAgICAuYXN5bmMtY2hlY2sgcGF0aCB7CiAgICAgIHN0cm9rZS1kYXNoYXJyYXk6
IDM2OyBzdHJva2UtZGFzaG9mZnNldDogMzY7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNEcmF3IC4y
OHMgLjA2cyBlYXNlIGZvcndhcmRzOwogICAgfQogICAgQGtleWZyYW1lcyBhc3luY0RyYXcgeyB0
byB7IHN0cm9rZS1kYXNob2Zmc2V0OiAwOyB9IH0KICAgIC5hc3luYy10aXRsZSB7IGZvbnQtc2l6
ZTogMTVweDsgZm9udC13ZWlnaHQ6IDY1MDsgY29sb3I6IHZhcigtLXRleHQpOyB9CiAgICAuYXN5
bmMtc3ViIHsgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB9CiAgICAuZGlh
bG9nLWJvZHkgewogICAgICBwYWRkaW5nOiAyMnB4OyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVj
dGlvbjogY29sdW1uOyBnYXA6IDE0cHg7CiAgICAgIG1heC1oZWlnaHQ6IGNhbGMoMTAwdmggLSAz
MHB4KTsgb3ZlcmZsb3cteTogYXV0bzsKICAgIH0KICAgIC5kaWFsb2ctdGl0bGUgeyBtYXJnaW46
IDA7IGZvbnQtc2l6ZTogMTdweDsgZm9udC13ZWlnaHQ6IDcwMDsgfQogICAgLmRpYWxvZy1jb3B5
IHsgbWFyZ2luOiAwOyBmb250LXNpemU6IDEzcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IGxpbmUt
aGVpZ2h0OiAxLjU1OyB9CiAgICAuZGlhbG9nLWFjdGlvbnMgeyBkaXNwbGF5OiBmbGV4OyBqdXN0
aWZ5LWNvbnRlbnQ6IGZsZXgtZW5kOyBnYXA6IDhweDsgbWFyZ2luLXRvcDogNHB4OyB9CiAgICAu
bW9uby1ib3ggewogICAgICB3aWR0aDogMTAwJTsgcGFkZGluZzogOXB4IDExcHg7IGJvcmRlci1y
YWRpdXM6IDlweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91
bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1mYW1p
bHk6IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFzLCBtb25vc3BhY2U7IGZv
bnQtc2l6ZTogMTJweDsKICAgICAgd29yZC1icmVhazogYnJlYWstYWxsOwogICAgfQoKICAgIC8q
IEN1c3RvbSBEYXRlIFBpY2tlciAqLwogICAgLmRhdGUtdHJpZ2dlciB7CiAgICAgIGN1cnNvcjog
cG9pbnRlcjsgY2FyZXQtY29sb3I6IHRyYW5zcGFyZW50OyB1c2VyLXNlbGVjdDogbm9uZTsKICAg
IH0KICAgIC5kcC1tYXNrIHsKICAgICAgcG9zaXRpb246IGZpeGVkOyBpbnNldDogMDsgei1pbmRl
eDogODk7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBkaXNwbGF5OiBub25lOwogICAgfQogICAg
LmRwLW1hc2sub3BlbiB7IGRpc3BsYXk6IGJsb2NrOyB9CiAgICAuZHAtcG9wb3ZlciB7CiAgICAg
IHBvc2l0aW9uOiBmaXhlZDsgei1pbmRleDogOTA7IHdpZHRoOiAyOTZweDsKICAgICAgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3Jk
ZXItcmFkaXVzOiAxNHB4OwogICAgICBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbGcpOyBwYWRk
aW5nOiAxMnB4OyBkaXNwbGF5OiBub25lOyB1c2VyLXNlbGVjdDogbm9uZTsKICAgIH0KICAgIC5k
cC1wb3BvdmVyLm9wZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLWhlYWQgewogICAgICBk
aXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNl
LWJldHdlZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAxMHB4OwogICAgfQogICAg
LmRwLW5hdi1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDog
NHB4OyB9CiAgICAuZHAtaWNvbi1idG4gewogICAgICB3aWR0aDogMjhweDsgaGVpZ2h0OiAyOHB4
OyBwYWRkaW5nOiAwOyBib3JkZXItcmFkaXVzOiA4cHg7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlk
IHRyYW5zcGFyZW50OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0t
dGV4dCk7CiAgICAgIGRpc3BsYXk6IGlubGluZS1ncmlkOyBwbGFjZS1pdGVtczogY2VudGVyOyBm
b250LXNpemU6IDEzcHg7IGxpbmUtaGVpZ2h0OiAxOwogICAgICB0cmFuc2l0aW9uOiBib3JkZXIt
Y29sb3IgLjE0cywgYmFja2dyb3VuZCAuMTRzOwogICAgfQogICAgLmRwLWljb24tYnRuOmhvdmVy
Om5vdCg6ZGlzYWJsZWQpIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDog
dmFyKC0tYmcpOyB9CiAgICAuZHAtaWNvbi1idG46ZGlzYWJsZWQgeyBvcGFjaXR5OiAuMzI7IGN1
cnNvcjogbm90LWFsbG93ZWQ7IH0KICAgIC5kcC10aXRsZS1ncm91cCB7IGRpc3BsYXk6IGZsZXg7
IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAtdGl0bGUtYnRuIHsKICAg
ICAgYm9yZGVyOiAwOyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6IHZhcigtLXRleHQp
OwogICAgICBwYWRkaW5nOiA0cHggOHB4OyBib3JkZXItcmFkaXVzOiA4cHg7IGZvbnQtc2l6ZTog
MTNweDsgZm9udC13ZWlnaHQ6IDY1MDsKICAgICAgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVs
YXItbnVtczsgdHJhbnNpdGlvbjogYmFja2dyb3VuZCAuMTRzLCBjb2xvciAuMTRzOwogICAgfQog
ICAgLmRwLXRpdGxlLWJ0bjpob3ZlciB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNv
bG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAuZHAtcmFuZ2UtbGFiZWwgewogICAgICBmb250LXNp
emU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10ZXh0KTsgZm9udC12YXJp
YW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgIH0KICAgIC5kcC13ZWVrZGF5cyB7CiAgICAg
IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDcsIDFmcik7IGdh
cDogM3B4OwogICAgICBtYXJnaW4tYm90dG9tOiA1cHg7IHRleHQtYWxpZ246IGNlbnRlcjsgZm9u
dC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXdlaWdodDogNjAwOwogICAg
fQogICAgLmRwLWRheXMgeyBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJl
cGVhdCg3LCAxZnIpOyBnYXA6IDNweDsgfQogICAgLmRwLWdyaWQtNHgzIHsgZGlzcGxheTogZ3Jp
ZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMywgMWZyKTsgZ2FwOiA2cHg7IHBhZGRp
bmc6IDRweCAwOyB9CiAgICAuZHAtY2VsbCB7CiAgICAgIGhlaWdodDogMzJweDsgcGFkZGluZzog
MDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFweCBzb2xpZCB0cmFuc3BhcmVu
dDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9u
dC1zaXplOiAxMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOwogICAgICB0
cmFuc2l0aW9uOiBiYWNrZ3JvdW5kIC4xMnMsIGJvcmRlci1jb2xvciAuMTJzLCBjb2xvciAuMTJz
OwogICAgfQogICAgLmRwLWdyaWQtNHgzIC5kcC1jZWxsIHsgaGVpZ2h0OiAzOHB4OyBmb250LXNp
emU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7IH0KICAgIC5kcC1jZWxsOmhvdmVyOm5vdCg6ZGlz
YWJsZWQpIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgfQogICAgLmRwLWNlbGw6ZGlz
YWJsZWQgeyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBvcGFjaXR5OiAuMzQ7IGN1cnNvcjogbm90LWFs
bG93ZWQ7IH0KICAgIC5kcC1jZWxsLmlzLXRvZGF5IHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2Nl
bnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgZm9udC13ZWlnaHQ6IDcwMDsgfQogICAgLmRwLWNl
bGwuaXMtc2VsZWN0ZWQgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspICFpbXBvcnRhbnQ7
IGNvbG9yOiB2YXIoLS1pbmstZmcpICFpbXBvcnRhbnQ7CiAgICAgIGJvcmRlci1jb2xvcjogdmFy
KC0taW5rKSAhaW1wb3J0YW50OyBmb250LXdlaWdodDogNzAwOwogICAgfQogICAgLmRwLWZvb3Qg
ewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRl
bnQ6IHNwYWNlLWJldHdlZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4tdG9wOiAxMHB4OyBwYWRk
aW5nLXRvcDogMTBweDsgYm9yZGVyLXRvcDogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQog
ICAgLmRwLXF1aWNrLWdyb3VwIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsg
Z2FwOiA1cHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLmRwLXF1aWNrLWJ0biB7CiAgICAgIGhl
aWdodDogMjZweDsgcGFkZGluZzogMCA4cHg7IGJvcmRlci1yYWRpdXM6IDdweDsKICAgICAgYm9y
ZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7
IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDog
NTAwOyB0cmFuc2l0aW9uOiBhbGwgLjEyczsKICAgIH0KICAgIC5kcC1xdWljay1idG46aG92ZXIg
eyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBiYWNr
Z3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IH0KICAgIC5kcC1xdWljay1idG4uY2xlYXIgeyBi
YWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLmRwLXF1
aWNrLWJ0bi5jbGVhcjpob3ZlciB7IGJvcmRlci1jb2xvcjogdmFyKC0tZGFuZ2VyKTsgY29sb3I6
IHZhcigtLWRhbmdlcik7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0KTsgfQoKICAgIC8q
IFRvYXN0ICovCiAgICAudG9hc3QgewogICAgICBwb3NpdGlvbjogZml4ZWQ7IHJpZ2h0OiAyMnB4
OyBib3R0b206IDIwcHg7IHotaW5kZXg6IDgwOwogICAgICBtYXgtd2lkdGg6IG1pbig0MjBweCwg
Y2FsYygxMDAlIC0gNDRweCkpOyBwYWRkaW5nOiAxMXB4IDE1cHg7IGJvcmRlci1yYWRpdXM6IDEx
cHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2YXIoLS1pbmstZmcpOyBi
b3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbWQpOwogICAgICBmb250LXNpemU6IDEzcHg7IGZvbnQt
d2VpZ2h0OiA1MDA7CiAgICAgIG9wYWNpdHk6IDA7IHRyYW5zZm9ybTogdHJhbnNsYXRlWSg4cHgp
OyBwb2ludGVyLWV2ZW50czogbm9uZTsgdHJhbnNpdGlvbjogb3BhY2l0eSAuMnMsIHRyYW5zZm9y
bSAuMnM7CiAgICB9CiAgICAudG9hc3Quc2hvdyB7IG9wYWNpdHk6IDE7IHRyYW5zZm9ybTogdHJh
bnNsYXRlWSgwKTsgfQogICAgLnRvYXN0LmVycm9yIHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2Vy
KTsgY29sb3I6ICNmZmY7IH0KCiAgICAvKiBEaXJlY3QgUnVsZXMgTGVmdC1SaWdodCBTcGxpdCAq
LwogICAgLnJ1bGVzLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6
IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7CiAgICAgIGdhcDogMTJweDsgZmxl
eC13cmFwOiB3cmFwOyBtYXJnaW4tYm90dG9tOiAxNHB4OwogICAgfQogICAgLnJ1bGVzLXNwbGl0
IHsKICAgICAgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAyNzZweCBtaW5t
YXgoMCwgMWZyKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4
IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxOHB4OwogICAgICBvdmVyZmxvdzog
aGlkZGVuOyBtaW4taGVpZ2h0OiA0NjBweDsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsK
ICAgIH0KICAgIC5ydWxlcy1uYXYgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIp
OyBib3JkZXItcmlnaHQ6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgICAgcGFkZGluZzogMTRw
eDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9
CiAgICAucnVsZS1jYXQgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgcGFkZGlu
ZzogMTFweCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6IDFweCBzb2xpZCB0cmFu
c3BhcmVudDsKICAgICAgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGN1cnNvcjogcG9pbnRlcjsg
dGV4dC1hbGlnbjogbGVmdDsgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAgICB9CiAgICAucnVsZS1j
YXQ6aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgfQogICAgLnJ1bGUtY2F0LmFj
dGl2ZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXItY29sb3I6IHZhcigtLWxp
bmUpOyBib3gtc2hhZG93OiAwIDJweCA4cHggcmdiYSgwLDAsMCwuMDQpOyB9CiAgICAucnVsZS1j
YXQtdGl0bGUgeyBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIo
LS10ZXh0KTsgfQogICAgLnJ1bGUtY2F0LXN1YiB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZh
cigtLW11dGVkKTsgbWFyZ2luLXRvcDogMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxh
ci1udW1zOyB9CiAgICAucnVsZXMtZGl2aWRlciB7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIo
LS1saW5lKTsgbWFyZ2luOiA0cHg7IH0KICAgIC5ydWxlcy1kZXRhaWwgeyBwYWRkaW5nOiAyMHB4
IDI0cHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTRweDsg
bWluLXdpZHRoOiAwOyB9CiAgICAucnVsZXMtZGV0YWlsLWhlYWQgewogICAgICBkaXNwbGF5OiBm
bGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBmbGV4LXN0
YXJ0OyBnYXA6IDEycHg7IGZsZXgtd3JhcDogd3JhcDsKICAgICAgcGFkZGluZy1ib3R0b206IDEy
cHg7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KICAgIC5hZGQt
YmFyIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnIgMTYwcHggYXV0
bzsgZ2FwOiA4cHg7IH0KICAgIC5hZGQtcHJldmlldyB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6
IHZhcigtLW11dGVkKTsgbWFyZ2luLXRvcDogLTZweDsgZm9udC1mYW1pbHk6IHVpLW1vbm9zcGFj
ZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFzLCBtb25vc3BhY2U7IH0KICAgIC5hZGQtcHJldmll
dy5vayB7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAuYWRkLXByZXZpZXcuZXJyIHsgY29s
b3I6IHZhcigtLWRhbmdlcik7IH0KICAgIC5zaXRlLWxpc3QgeyBkaXNwbGF5OiBncmlkOyBncmlk
LXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IGdhcDogMTBweDsg
fQogICAgLnNpdGUtaXRlbSB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50
ZXI7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMHB4OwogICAgICBwYWRk
aW5nOiAxMHB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRlcjogMXB4IHNvbGlkIHZh
cigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1iZyk7CiAgICAgIG1pbi13aWR0aDogMDsKICAg
IH0KICAgIC5zaXRlLWl0ZW0ub2ZmIHsgb3BhY2l0eTogLjUyOyB9CiAgICAuc2l0ZS1uYW1lIHsg
Zm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjAwOyB3b3JkLWJyZWFrOiBicmVhay13b3Jk
OyB9CiAgICAuc2l0ZS1kb21haW4geyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRl
ZCk7IGZvbnQtZmFtaWx5OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywg
bW9ub3NwYWNlOyB3b3JkLWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC5ncnAtcGlsbHMgeyBkaXNw
bGF5OiBmbGV4OyBmbGV4LXdyYXA6IHdyYXA7IGdhcDogNnB4OyBtYXJnaW4tdG9wOiA2cHg7IH0K
ICAgIC5ncnAtcGlsbCB7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNr
Z3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgY29sb3I6IHZhcigtLW11dGVkKTsKICAgICAgcGFkZGlu
ZzogNHB4IDEwcHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7IGZvbnQtc2l6ZTogMTFweDsgZm9udC13
ZWlnaHQ6IDUwMDsKICAgICAgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAgICB9CiAgICAuZ3JwLXBp
bGw6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIoLS10ZXh0
KTsgfQogICAgLmdycC1waWxsLm9uIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBiYWNr
Z3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyBmb250LXdl
aWdodDogNjAwOyB9CiAgICAuZ3JwLXBpbGwuZ2xvYmFsLW9mZiB7IG9wYWNpdHk6IC41MjsgYm9y
ZGVyLXN0eWxlOiBkYXNoZWQ7IH0KICAgIC5kci1nbG9iYWwtY2hlY2sgewogICAgICBwYWRkaW5n
OiAxMXB4IDEzcHg7IGJvcmRlci1yYWRpdXM6IDEycHg7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigt
LWxpbmUpOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgZGlzcGxheTogZmxleDsg
ZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAuZHItZ2xvYmFsLXJv
dyB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDog
c3BhY2UtYmV0d2VlbjsgZ2FwOiA4cHg7IH0KICAgIC5kci1nbG9iYWwtc3RhdHMgeyBkaXNwbGF5
OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDZweDsgZmxleC13cmFwOiB3cmFwOyBm
b250LXNpemU6IDExcHg7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAg
IC5kci1iYXRjaC1iYXIgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsgZmxleC13cmFwOiB3
cmFwOwogICAgICBwYWRkaW5nOiA5cHggMTJweDsgYm9yZGVyLXJhZGl1czogMTFweDsgYm9yZGVy
OiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7CiAg
ICB9CiAgICAuZHItYmF0Y2gtc3RhdHMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2Vu
dGVyOyBnYXA6IDhweDsgZmxleC13cmFwOiB3cmFwOyBmb250LXNpemU6IDEycHg7IGZvbnQtdmFy
aWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC5kci1zdGF0LW9rIHsgY29sb3I6IHZh
cigtLWdvb2QpOyBmb250LXdlaWdodDogNjUwOyB9CiAgICAuZHItc3RhdC1mYWlsIHsgY29sb3I6
IHZhcigtLWRhbmdlcik7IGZvbnQtd2VpZ2h0OiA2NTA7IH0KICAgIC5kci1zdGF0dXMgewogICAg
ICBkaXNwbGF5OiBpbmxpbmUtZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA0cHg7IGZs
ZXg6IDAgMCBhdXRvOwogICAgICBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGZv
bnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IHdoaXRlLXNwYWNlOiBub3dyYXA7CiAg
ICB9CiAgICAuZHItbWFyay1vayB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1ncmlkOyBwbGFjZS1p
dGVtczogY2VudGVyOyB3aWR0aDogMTdweDsgaGVpZ2h0OiAxN3B4OyBib3JkZXItcmFkaXVzOiA1
MCU7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9yOiB2YXIoLS1nb29k
KTsgZm9udC1zaXplOiAxMXB4OyBsaW5lLWhlaWdodDogMTsKICAgIH0KICAgIC5kci1tYXJrLWZh
aWwgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgd2lk
dGg6IDE3cHg7IGhlaWdodDogMTdweDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBiYWNrZ3Jv
dW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IGNvbG9yOiB2YXIoLS1kYW5nZXIpOyBmb250LXNpemU6
IDExcHg7IGxpbmUtaGVpZ2h0OiAxOwogICAgfQogICAgLmRyLWxhdCB7IHBhZGRpbmc6IDFweCA2
cHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7IGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDYw
MDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQogICAgLmRyLWxhdC5mYXN0
IHsgYmFja2dyb3VuZDogdmFyKC0tZ29vZC1zb2Z0KTsgY29sb3I6IHZhcigtLWdvb2QpOyB9CiAg
ICAuZHItbGF0Lm1pZCB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4tc29mdCk7IGNvbG9yOiB2YXIo
LS13YXJuKTsgfQogICAgLmRyLWxhdC5zbG93IHsgYmFja2dyb3VuZDogdmFyKC0tZGFuZ2VyLXNv
ZnQpOyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgfQogICAgLmRyLW1pbmktc3BpbiB7CiAgICAgIGRp
c3BsYXk6IGlubGluZS1ibG9jazsgd2lkdGg6IDEzcHg7IGhlaWdodDogMTNweDsgYm9yZGVyLXJh
ZGl1czogNTAlOwogICAgICBib3JkZXI6IDJweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXRv
cC1jb2xvcjogdmFyKC0tYWNjZW50KTsKICAgICAgYW5pbWF0aW9uOiBhc3luY1NwaW4gLjdzIGxp
bmVhciBpbmZpbml0ZTsgdmVydGljYWwtYWxpZ246IG1pZGRsZTsKICAgIH0KICAgIC5pbXAtYm94
IHsgcGFkZGluZzogOXB4IDExcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7IGJhY2tncm91bmQ6IHZh
cigtLXN1cmZhY2UtMik7IGZvbnQtc2l6ZTogMTJweDsgfQogICAgLnNwZWVkLWdyaWQgeyBkaXNw
bGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZy
KSk7IGdhcDogOHB4OyB9CiAgICAuc3BlZWQtc3ViIHsgZGlzcGxheTogZmxleDsgZmxleC1kaXJl
Y3Rpb246IGNvbHVtbjsgZ2FwOiA0cHg7IH0KICAgIC5zcGVlZC1zdWIgc3BhbiB7IGZvbnQtc2l6
ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLnByZXNldC1yb3cgeyBkaXNwbGF5
OiBmbGV4OyBmbGV4LXdyYXA6IHdyYXA7IGdhcDogNnB4OyBtYXJnaW4tdG9wOiAycHg7IH0KICAg
IC5wcmVzZXQtY2hpcCB7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNr
Z3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQt
c2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDU1MDsgcGFkZGluZzogM3B4IDlweDsgYm9yZGVyLXJh
ZGl1czogOTk5cHg7CiAgICAgIGN1cnNvcjogcG9pbnRlcjsgdHJhbnNpdGlvbjogYm9yZGVyLWNv
bG9yIC4xNXMsIGJhY2tncm91bmQgLjE1cywgY29sb3IgLjE1czsKICAgIH0KICAgIC5wcmVzZXQt
Y2hpcDpob3ZlciB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgY29sb3I6IHZhcigtLWFj
Y2VudCk7IH0KICAgIC5pcC1waWNrLWxpc3QgewogICAgICBkaXNwbGF5OiBmbGV4OyBmbGV4LWRp
cmVjdGlvbjogY29sdW1uOyBnYXA6IDZweDsKICAgICAgbWF4LWhlaWdodDogMTQ4cHg7IG92ZXJm
bG93LXk6IGF1dG87CiAgICAgIHBhZGRpbmc6IDhweDsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0t
bGluZSk7IGJvcmRlci1yYWRpdXM6IDEwcHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7
CiAgICB9CiAgICAuaXAtcGljay1pdGVtIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRl
bXM6IGNlbnRlcjsgZ2FwOiA4cHg7CiAgICAgIGZvbnQtc2l6ZTogMTJweDsgY3Vyc29yOiBwb2lu
dGVyOyBwYWRkaW5nOiA0cHggNnB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAgICAgIHRyYW5zaXRp
b246IGJhY2tncm91bmQgLjEyczsKICAgIH0KICAgIC5pcC1waWNrLWl0ZW06aG92ZXIgeyBiYWNr
Z3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgfQogICAgLmlwLXBpY2staXRlbSBpbnB1dFt0eXBlPSJj
aGVja2JveCJdIHsgYWNjZW50LWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjdXJzb3I6IHBvaW50ZXI7
IGZsZXg6IDAgMCBhdXRvOyB9CiAgICAuaXAtZmFtIHsKICAgICAgZm9udC1zaXplOiAxMHB4OyBm
b250LXdlaWdodDogNjUwOyBwYWRkaW5nOiAxcHggNnB4OyBib3JkZXItcmFkaXVzOiA5OTlweDsg
ZmxleDogMCAwIGF1dG87CiAgICAgIGJhY2tncm91bmQ6IGNvbG9yLW1peChpbiBzcmdiLCB2YXIo
LS1hY2NlbnQpIDE0JSwgdHJhbnNwYXJlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsKICAgIH0K
ICAgIC5pcC1mYW0udjYgeyBiYWNrZ3JvdW5kOiBjb2xvci1taXgoaW4gc3JnYiwgdmFyKC0tZ29v
ZCkgMTQlLCB0cmFuc3BhcmVudCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAgLmlwLWFkZHIg
eyBmb250LWZhbWlseTogdWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwgTWVubG8sIENvbnNv
bGFzLCBtb25vc3BhY2U7IGZvbnQtc2l6ZTogMTJweDsgd29yZC1icmVhazogYnJlYWstYWxsOyB9
CiAgICAuaXAtZW1wdHkgeyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IHBh
ZGRpbmc6IDRweCAycHg7IH0KCiAgICBAbWVkaWEgKG1heC13aWR0aDogOTIwcHgpIHsKICAgICAg
LnRvcGJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyBqdXN0aWZ5LWl0ZW1zOiBzdGFy
dDsgfQogICAgICAucGlsbC1uYXYgeyBvcmRlcjogMzsgfQogICAgICAudG9wLXJpZ2h0IHsgcG9z
aXRpb246IGFic29sdXRlOyB0b3A6IDIwcHg7IHJpZ2h0OiAyNHB4OyB9CiAgICAgIC5vdmVydmll
dy1ncmlkLCAudXNlci1jYXJkcywgLnBsYWNlaG9sZGVyLWdyaWQsIC5ydWxlcy1zcGxpdCwgLnNp
dGUtbGlzdCB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAgICAgIC5hZG1pbi1jYXJk
LW1haW4geyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IDFmcjsgfQogICAgICAuYWRtaW4tYWN0aW9u
cyB7IGp1c3RpZnktY29udGVudDogZmxleC1zdGFydDsgfQogICAgICAuYWRtaW4tc3RhdHMgeyBn
cmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IH0KICAgICAg
LnFvcy1wcm9mLWdyaWQgeyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgo
MCwgMWZyKSk7IH0KICAgICAgLnJ1bGVzLW5hdiB7IGJvcmRlci1yaWdodDogMDsgYm9yZGVyLWJv
dHRvbTogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyB9CiAgICAgIC5hZGQtYmFyIHsgZ3JpZC10ZW1w
bGF0ZS1jb2x1bW5zOiAxZnI7IH0KICAgICAgLnUtc3RhdHMgeyBncmlkLXRlbXBsYXRlLWNvbHVt
bnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IH0KICAgIH0KICA8L3N0eWxlPgo8L2hlYWQ+
Cjxib2R5PgogIDxkaXYgY2xhc3M9InNoZWxsIj4KICAgIDxoZWFkZXIgY2xhc3M9InRvcGJhciI+
CiAgICAgIDxkaXYgY2xhc3M9ImJyYW5kIj4KICAgICAgICA8c3BhbiBjbGFzcz0iYnJhbmQtZG90
IiBpZD0iY29ubi1kb3QiIGFyaWEtaGlkZGVuPSJ0cnVlIj48L3NwYW4+CiAgICAgICAgPGRpdiBz
dHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgPGRpdiBjbGFzcz0iYnJhbmQtdGl0bGUiPua1
gemHj+euoeeQhuaOp+WItuWPsDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iYnJhbmQtc3Vi
Ij48c3BhbiBpZD0iYWRtaW4tbmFtZSI+566h55CG5ZGY6aqM6K+B5LitPC9zcGFuPiDCtyA8c3Bh
biBpZD0idXBkYXRlZCI+5q2j5Zyo6L+e5o6lPC9zcGFuPjwvZGl2PgogICAgICAgIDwvZGl2Pgog
ICAgICA8L2Rpdj4KCiAgICAgIDxuYXYgY2xhc3M9InBpbGwtbmF2IiBhcmlhLWxhYmVsPSLkuLvl
r7zoiKoiPgogICAgICAgIDxidXR0b24gY2xhc3M9InBpbGwtdGFiIGFjdGl2ZSIgdHlwZT0iYnV0
dG9uIiBkYXRhLXRhYj0ibWFpbiI+5oC76KeI5LiO55So5oi3PC9idXR0b24+CiAgICAgICAgPGJ1
dHRvbiBjbGFzcz0icGlsbC10YWIiIHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9InJ1bGVzIj7nm7To
v57op4TliJk8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJwaWxsLXRhYiIgdHlwZT0i
YnV0dG9uIiBkYXRhLXRhYj0ic2V0dGluZ3MiPui0puWNleS4juiuvue9rjwvYnV0dG9uPgogICAg
ICA8L25hdj4KCiAgICAgIDxkaXYgY2xhc3M9InRvcC1yaWdodCI+CiAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJ0aGVtZS1idG4iIGFyaWEtbGFiZWw9IuWI
h+aNoua3sea1heiJsuS4u+mimCI+5rex6ImyPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJsb2dvdXQtYnRuIiB0aXRsZT0i6YCA5Ye65b2T
5YmN5rWP6KeI5Zmo55m75b2V5Lya6K+dIj7pgIDlh7o8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAg
ICA8L2hlYWRlcj4KCiAgICA8ZGl2IGNsYXNzPSJlcnJvci1wYW5lbCIgaWQ9ImVycm9yLXBhbmVs
IiByb2xlPSJhbGVydCI+PC9kaXY+CgogICAgPCEtLSBUQUIgMTogT1ZFUlZJRVcgKyBVU0VSUyAt
LT4KICAgIDxzZWN0aW9uIGNsYXNzPSJ2aWV3IGFjdGl2ZSIgaWQ9InRhYi1tYWluIj4KICAgICAg
PGRpdiBjbGFzcz0ib3ZlcnZpZXctZ3JpZCI+CiAgICAgICAgPCEtLSBUb3AtTGVmdDogTGl2ZSBT
cGVlZCArIDYwcyBXYXZlZm9ybSAtLT4KICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIg
YXJpYS1sYWJlbD0i5YWo5pyN5a6e5pe2572R6YCfIj4KICAgICAgICAgIDxkaXY+CiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICAgIDxzcGFuPuWFqOacjeWunuaX
tue9kemAn++8iOi/kSA2MCDnp5LvvIk8L3NwYW4+CiAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9
ImJhZGdlIGdvb2QiIGlkPSJhY3RpdmUtdXNlcnMtYmFkZ2UiPuWKoOi9veS4rTwvc3Bhbj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtYmlnIiBpZD0ibGl2ZS1z
cGVlZCI+4oCUPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBpZD0id2F2ZS1t
ZXRhIj7lhajkvZPnlKjmiLfkuIrkvKDkuI7kuIvovb3lkIjorqEgwrcg5q+P56eS5Yi35pawPC9k
aXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxzdmcgaWQ9Im1pbmktd2F2ZSIgdmlld0Jv
eD0iMCAwIDQ4MCA1OCIgd2lkdGg9IjEwMCUiIGhlaWdodD0iNTgiIHByZXNlcnZlQXNwZWN0UmF0
aW89Im5vbmUiIGFyaWEtbGFiZWw9Iui/kSA2MCDnp5LnvZHpgJ/ms6LlvaIiPjwvc3ZnPgogICAg
ICAgIDwvYXJ0aWNsZT4KCiAgICAgICAgPCEtLSBUb3AtUmlnaHQ6IDMwLWRheSBEYWlseSBUcmFm
ZmljIFRyZW5kICg2MHMgcG9sbGluZyB2aWEgR0VUIGFwaS9oaXN0b3J5KSAtLT4KICAgICAgICA8
YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJlbD0i6L+RIDMwIOWkqea1gemHj+i2i+WK
vyI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIiBzdHlsZT0iZmxleC13cmFwOndyYXAi
PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVy
O2dhcDo4cHgiPgogICAgICAgICAgICAgIDxzcGFuPui/kSAzMCDlpKnmtYHph4/otovlir88L3Nw
YW4+CiAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCIgaWQ9Imhpc3QtdG90
YWwtYmFkZ2UiPuWQiOiuoSDigJQ8L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJoaXN0LWhlYWQtcmlnaHQiPgogICAgICAgICAgICAgIDxzZWxlY3QgY2xh
c3M9Imhpc3Qtc2VsZWN0IiBpZD0iaGlzdC11c2VyLXNlbGVjdCIgYXJpYS1sYWJlbD0i562b6YCJ
5Y6G5Y+y5rWB6YeP55So5oi3Ij4KICAgICAgICAgICAgICAgIDxvcHRpb24gdmFsdWU9IiI+5YWo
5pyN5oC76K6hPC9vcHRpb24+CiAgICAgICAgICAgICAgPC9zZWxlY3Q+CiAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJoaXN0LXdyYXAiIGlk
PSJoaXN0LXdyYXAiPgogICAgICAgICAgICA8c3ZnIGNsYXNzPSJoaXN0LXN2ZyIgaWQ9Imhpc3Qt
c3ZnIiB2aWV3Qm94PSIwIDAgNDgwIDExMiIgcHJlc2VydmVBc3BlY3RSYXRpbz0ibm9uZSIgYXJp
YS1sYWJlbD0i6L+RIDMwIOWkqeavj+aXpea1gemHj+afseeKtuWbviI+PC9zdmc+CiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9Imhpc3QtdG9vbHRpcCIgaWQ9Imhpc3QtdG9vbHRpcCIgcm9sZT0idG9v
bHRpcCI+PC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICA8L2FydGljbGU+CgogICAgICAg
IDwhLS0gQm90dG9tLUxlZnQ6IFNlcnZlciBNb250aGx5IFF1b3RhIChEb251dCBSaW5nICsgNC1y
b3cgS1YpIC0tPgogICAgICAgIDxhcnRpY2xlIGNsYXNzPSJvdi1jYXJkIiBhcmlhLWxhYmVsPSLm
nI3liqHlmajmnIjmtYHph4/phY3pop0iPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+
CiAgICAgICAgICAgIDxzcGFuIGlkPSJzZXJ2ZXItcXVvdGEtdGl0bGUiIHN0eWxlPSJmb250LXdl
aWdodDo2MDA7Y29sb3I6dmFyKC0tdGV4dCkiPuacjeWKoeWZqOaciOa1gemHj+mFjeminTwvc3Bh
bj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIGxpbmstYnRuIiB0eXBlPSJidXR0b24i
IGlkPSJnb3RvLXNldHRpbmdzLWJ0biIgdGl0bGU9IueCueWHu+WJjeW+gOi0puWNleS4juiuvue9
riI+5Ymp5L2ZIOKAlCDlpKnph43nva48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPGRpdiBjbGFzcz0icXVvdGEtYm9keSI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRvbnV0
LXdyYXAiPgogICAgICAgICAgICAgIDxzdmcgY2xhc3M9ImRvbnV0LXN2ZyIgdmlld0JveD0iMCAw
IDEyMCAxMjAiIGFyaWEtaGlkZGVuPSJ0cnVlIj4KICAgICAgICAgICAgICAgIDxjaXJjbGUgY2xh
c3M9ImRvbnV0LXRyYWNrIiBjeD0iNjAiIGN5PSI2MCIgcj0iNDgiLz4KICAgICAgICAgICAgICAg
IDxjaXJjbGUgY2xhc3M9ImRvbnV0LWFyYyIgaWQ9InNlcnZlci1xdW90YS1yaW5nIiBjeD0iNjAi
IGN5PSI2MCIgcj0iNDgiIHRyYW5zZm9ybT0icm90YXRlKC05MCA2MCA2MCkiIHN0cm9rZS1kYXNo
YXJyYXk9IjMwMS41OSIgc3Ryb2tlLWRhc2hvZmZzZXQ9IjMwMS41OSIgc3R5bGU9Im9wYWNpdHk6
MCIvPgogICAgICAgICAgICAgIDwvc3ZnPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRvbnV0
LWNlbnRlciI+CiAgICAgICAgICAgICAgICA8c3Ryb25nIGNsYXNzPSJkb251dC1wY3QiIGlkPSJz
ZXJ2ZXItcXVvdGEtcGN0Ij7igJQ8L3N0cm9uZz4KICAgICAgICAgICAgICAgIDxzcGFuIGNsYXNz
PSJkb251dC1zdWIiPuW3sua2iOiAlzwvc3Bhbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLWt2Ij4KICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuaciOaAu+mHj+S4iumZkDwvc3Bhbj48
c3Ryb25nIGlkPSJzZXJ2ZXItcXVvdGEiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAg
IDxkaXYgY2xhc3M9InF1b3RhLXJvdyI+PHNwYW4+5pys5pyI5bey55SoPC9zcGFuPjxzdHJvbmcg
aWQ9InRvdGFsLXVzZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xh
c3M9InF1b3RhLXJvdyI+PHNwYW4+5LiK5LygIC8g5LiL6L29PC9zcGFuPjxzdHJvbmcgaWQ9InNl
cnZlci11cGRvd24iPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InF1b3RhLXJvdyI+PHNwYW4+5b2T5YmN5Ymp5L2ZPC9zcGFuPjxzdHJvbmcgaWQ9InNlcnZlci1y
ZW1haW5pbmciIGNsYXNzPSJnb29kIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICA8L2FydGljbGU+CgogICAgICAgIDwhLS0gQm90
dG9tLVJpZ2h0OiBTZXJ2ZXIgSGVhbHRoIC8gc2luZy1ib3ggU3RhdHVzICg1cyBpbmRlcGVuZGVu
dCBwb2xsaW5nKSAtLT4KICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJl
bD0i5pyN5Yqh5Zmo5YGl5bq35LiOIHNpbmctYm94IOeKtuaAgSI+CiAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWdu
LWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICAgICAgICA8c3Bhbj5zaW5nLWJveCDmnI3l
iqE8L3NwYW4+CiAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlIiBpZD0ic3lzLXN0YXR1
cy1iYWRnZSI+5qOA5rWL5LitPC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAg
PHNwYW4gaWQ9InN5cy11cHRpbWUiPuKAlDwvc3Bhbj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPGRpdiBjbGFzcz0ic3lzLWdyaWQiPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJzeXMtcGls
bCI+PHNwYW4+Q1BVPC9zcGFuPjxzdHJvbmcgaWQ9InN5cy1jcHUtdmFsIj7igJQ8L3N0cm9uZz48
ZGl2IGNsYXNzPSJzeXMtbWluaSI+PGkgaWQ9InN5cy1jcHUtYmFyIiBzdHlsZT0id2lkdGg6MCUi
PjwvaT48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3lzLXBpbGwiPjxzcGFu
PuWGheWtmDwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtbWVtLXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBj
bGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtbWVtLWJhciIgc3R5bGU9IndpZHRoOjAlIj48L2k+
PC9kaXY+PC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1waWxsIj48c3Bhbj7no4Hn
m5g8L3NwYW4+PHN0cm9uZyBpZD0ic3lzLWRpc2stdmFsIj7igJQ8L3N0cm9uZz48ZGl2IGNsYXNz
PSJzeXMtbWluaSI+PGkgaWQ9InN5cy1kaXNrLWJhciIgc3R5bGU9IndpZHRoOjAlIj48L2k+PC9k
aXY+PC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBp
ZD0ic3lzLWRldGFpbCI+5q2j5Zyo6YeH6ZuG5pyN5Yqh5Zmo5YGl5bq354q25oCB77yI5q+PIDUg
56eS5Yi35paw77yJ4oCmPC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgogICAgICA8L2Rpdj4KCiAg
ICAgIDwhLS0gQWRtaW4gRGVkaWNhdGVkIFpvbmUgLS0+CiAgICAgIDxzZWN0aW9uIGNsYXNzPSJh
ZG1pbi16b25lIiBpZD0iYWRtaW4tem9uZSIgYXJpYS1sYWJlbD0i566h55CG5ZGY5LiT5bGeIj48
L3NlY3Rpb24+CgogICAgICA8ZGl2IGNsYXNzPSJzZWMtaGVhZCI+CiAgICAgICAgPGRpdj4KICAg
ICAgICAgIDxoMiBpZD0idXNlcnMtdGl0bGUiPueUqOaIt+mdouadvzwvaDI+CiAgICAgICAgICA8
ZGl2IGNsYXNzPSJ2LXN1YiI+5oyJ6auY57qn5Zyo5YmN44CB5pmu6YCa5Zyo5ZCO5o6S5bqP77yb
6aKd5bqmIDAgR0Ig6KGo56S65LiN6ZmQ6YeP77yI5YWx5Lqr5pyN5Yqh5Zmo5pyI5rWB6YeP77yJ
PC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0ic2VjLWFjdGlvbnMiPgog
ICAgICAgICAgPGRpdiBjbGFzcz0ic2VnIiBpZD0icHJpby1maWx0ZXIiIHJvbGU9Imdyb3VwIiBh
cmlhLWxhYmVsPSLmjInkvJjlhYjnuqfnrZvpgInnlKjmiLciPgogICAgICAgICAgICA8YnV0dG9u
IHR5cGU9ImJ1dHRvbiIgY2xhc3M9ImFjdGl2ZSIgZGF0YS1wcmlvPSJhbGwiPuWFqOmDqDwvYnV0
dG9uPgogICAgICAgICAgICA8YnV0dG9uIHR5cGU9ImJ1dHRvbiIgZGF0YS1wcmlvPSJ2aXAiPuKa
oSDpq5jnuqc8L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBlPSJidXR0b24iIGRhdGEt
cHJpbz0ic3RhbmRhcmQiPuaZrumAmjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzZWciIHJvbGU9Imdyb3VwIiBhcmlhLWxhYmVsPSLnlKjmiLfliJfooajo
p4blm77liIfmjaIiPgogICAgICAgICAgICA8YnV0dG9uIHR5cGU9ImJ1dHRvbiIgY2xhc3M9ImFj
dGl2ZSIgaWQ9Im1vZGUtY2FyZCI+5Y2h54mH6KeG5Zu+PC9idXR0b24+CiAgICAgICAgICAgIDxi
dXR0b24gdHlwZT0iYnV0dG9uIiBpZD0ibW9kZS10YWJsZSI+6KGo5qC86KeG5Zu+PC9idXR0b24+
CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IHNt
IiB0eXBlPSJidXR0b24iIGlkPSJhZGQtdXNlci1idG4iPu+8iyDmlrDlu7rnlKjmiLc8L2J1dHRv
bj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJ1c2VyLWNh
cmRzIiBpZD0iY2FyZHMtYm94Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxl
PSJncmlkLWNvbHVtbjoxIC8gLTEiPuato+WcqOivu+WPlueUqOaIt+aVsOaNruKApjwvZGl2Pgog
ICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InRhYmxlLXdyYXAiIGlkPSJ0YWJsZS1ib3gi
IHN0eWxlPSJkaXNwbGF5Om5vbmUiPgogICAgICAgIDx0YWJsZSBhcmlhLWxhYmVsPSLnlKjmiLfm
tYHph4/lkozpmZDpop0iPgogICAgICAgICAgPHRoZWFkPgogICAgICAgICAgICA8dHI+CiAgICAg
ICAgICAgICAgPHRoPueUqOaItzwvdGg+CiAgICAgICAgICAgICAgPHRoPueKtuaAgTwvdGg+CiAg
ICAgICAgICAgICAgPHRoPuaOpeWFpeaWueW8jzwvdGg+CiAgICAgICAgICAgICAgPHRoPuWkh+az
qC/liLDmnJ8v5qih5byPPC90aD4KICAgICAgICAgICAgICA8dGggdGl0bGU9IuivpeeUqOaIt+S4
iuS8oOS4juS4i+i9veWQiOiuoSI+5a6e5pe26YCf5bqmPC90aD4KICAgICAgICAgICAgICA8dGg+
5LiK5LygIC8g5LiL6L29PC90aD4KICAgICAgICAgICAgICA8dGggdGl0bGU9IuivpeeUqOaIt+ac
rOWRqOacn+S4iuS8oOS4juS4i+i9veS5i+WSjCI+5Liq5Lq65bey55SoPC90aD4KICAgICAgICAg
ICAgICA8dGg+5oC75rWB6YePPC90aD4KICAgICAgICAgICAgICA8dGggc3R5bGU9InRleHQtYWxp
Z246cmlnaHQiPueuoeeQhjwvdGg+CiAgICAgICAgICAgIDwvdHI+CiAgICAgICAgICA8L3RoZWFk
PgogICAgICAgICAgPHRib2R5IGlkPSJ0YWJsZS1ib2R5Ij4KICAgICAgICAgICAgPHRyPjx0ZCBj
b2xzcGFuPSI5IiBzdHlsZT0idGV4dC1hbGlnbjpjZW50ZXI7Y29sb3I6dmFyKC0tbXV0ZWQpO3Bh
ZGRpbmc6NDBweCI+5q2j5Zyo6K+75Y+W55So5oi35pWw5o2u4oCmPC90ZD48L3RyPgogICAgICAg
ICAgPC90Ym9keT4KICAgICAgICA8L3RhYmxlPgogICAgICA8L2Rpdj4KICAgIDwvc2VjdGlvbj4K
CiAgICA8IS0tIFRBQiAyOiBESVJFQ1QgUlVMRVMgKExFRlQtUklHSFQgU1BMSVQpIC0tPgogICAg
PHNlY3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0YWItcnVsZXMiPgogICAgICA8ZGl2IGNsYXNzPSJy
dWxlcy1oZWFkIj4KICAgICAgICA8ZGl2PgogICAgICAgICAgPGgyIHN0eWxlPSJtYXJnaW46MDtm
b250LXNpemU6MThweCI+6K665paH5bqT5LiO5qCh5Zut572R55u06L+e6KeE5YiZPC9oMj4KICAg
ICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPuinhOWImeeb
tOaOpeWGheiBlOi/m+eUqOaIt+iuoumYhemFjee9riDCtyDlrqLmiLfnq6/oh6rliqjmiJbmiYvl
iqjmm7TmlrDorqLpmIXml7blkIzmraXnlJ/mlYjvvIzpm7bpop3lpJbova7or6LlvIDplIA8L2Rp
dj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2FwOjhw
eDthbGlnbi1pdGVtczpjZW50ZXI7ZmxleC13cmFwOndyYXAiPgogICAgICAgICAgPGlucHV0IHR5
cGU9ImZpbGUiIGlkPSJkci1maWxlLWlucHV0IiBhY2NlcHQ9Ii55YW1sLC55bWwsLmNzdiwuanNv
biIgaGlkZGVuPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24i
IGlkPSJkci1pbXBvcnQtYnRuIj7lr7zlhaXop4TliJk8L2J1dHRvbj4KICAgICAgICAgIDxidXR0
b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZHItZXhwb3J0LWNzdi1idG4iPuWv
vOWHuiBDU1Y8L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBpZD0iZHItZXhwb3J0LWpzb24tYnRuIj7lr7zlh7ogSlNPTjwvYnV0dG9uPgogICAg
ICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLXNwbGl0Ij4K
ICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1uYXYiIGlkPSJydWxlcy1uYXYiPgogICAgICAgICAg
PGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJwYWRkaW5nOjEycHgiPuato+WcqOWKoOi9veebtOi/
nuinhOWImeKApjwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InJ1bGVz
LWRldGFpbCIgaWQ9InJ1bGVzLWRldGFpbCI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+
6K+36YCJ5oup5bem5L6n5YiG57uE5p+l55yL5piO57uGPC9kaXY+CiAgICAgICAgPC9kaXY+CiAg
ICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDM6IEJJTExJTkcgJiBTRVRU
SU5HUyAtLT4KICAgIDxzZWN0aW9uIGNsYXNzPSJ2aWV3IiBpZD0idGFiLXNldHRpbmdzIj4KICAg
ICAgPGRpdiBjbGFzcz0ic2V0dGluZ3Mtc3RhY2siPgogICAgICAgIDxmb3JtIGNsYXNzPSJjYXJk
LXBhbmVsIiBpZD0ic2V0dGluZ3MtZm9ybSIgc3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6MTZweCI+
CiAgICAgICAgICA8ZGl2PgogICAgICAgICAgICA8aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6
ZToxN3B4Ij7otKbljZXlkajmnJ/kuI7otoXpop3nrZbnlaU8L2gyPgogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbi10b3A6NHB4Ij7nu5/kuIDmjInljJfkuqzml7bp
l7TvvIhVVEMrOO+8ieaJp+ihjO+8m+S/ruaUuei0puWNleaXpeS4jeS8mua4hembtuW9k+WJjeWR
qOacn+W3sueUqOa1gemHjzwvZGl2PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBj
bGFzcz0iZmllbGQiPgogICAgICAgICAgICA8bGFiZWwgZm9yPSJzZXQtcXVvdGEtdGIiPuacjeWK
oeWZqOaciOa1gemHj+S4iumZkO+8iFRC77yJPC9sYWJlbD4KICAgICAgICAgICAgPGlucHV0IGNs
YXNzPSJpbnB1dCIgaWQ9InNldC1xdW90YS10YiIgdHlwZT0ibnVtYmVyIiBtaW49IjAuMDEiIHN0
ZXA9IjAuMDEiIHZhbHVlPSI0IiBpbnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7miYDmnInkuI3pmZDpop3nlKjmiLfkuI7nrqHnkIblkZjl
hbHkuqvmraTmnIjmtYHph4/msaDvvIzkv67mlLnlkI7nq4vljbPmm7TmlrDmjqfliLblj7DkuI7o
rqLpmIXov5vluqbmnaHjgII8L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIj4KICAgICAgICAgICAgPGxhYmVsIGZvcj0ic2V0LXJlc2V0LWRheSI+5q+P
5pyI6LSm5Y2V6YeN572u5pel77yIMeKAkzMx77yM5YyX5Lqs5pe26Ze0IFVUQys477yJPC9sYWJl
bD4KICAgICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1yZXNldC1kYXkiIHR5
cGU9Im51bWJlciIgbWluPSIxIiBtYXg9IjMxIiBzdGVwPSIxIiB2YWx1ZT0iMSIgaW5wdXRtb2Rl
PSJudW1lcmljIiByZXF1aXJlZD4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+6YGHIDIg
5pyI5oiW5bCP5pyI6Ieq5Yqo5oyJ5b2T5pyI5pyA5ZCO5LiA5aSp5aSE55CG77yb5L+u5pS56LSm
5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YeP77yM5paw6YeN572u5pel
5LuO5LiL5Liq5ZGo5pyf55Sf5pWI44CCPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzd2l0Y2gtcm93Ij4KICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAg
ICA8ZGl2IHN0eWxlPSJmb250LXNpemU6MTNweDtmb250LXdlaWdodDo2MDAiPui2hemineiHquWK
qOWBnOeUqOaZrumAmueUqOaItzwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3Vi
Ij7mr48gMzAg56eS5qOA5p+l5LiA5qyh77yb5byA5ZCv5ZCO5pmu6YCa55So5oi36LaF6aKd6Ieq
5Yqo5YGc55So77yM5LiL5Liq6LSm5Y2V5pel6Ieq5Yqo5oGi5aSN77yI566h55CG5ZGY5LiN5Y+X
5b2x5ZON77yJPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJzd2l0Y2giIHR5cGU9ImJ1dHRvbiIgaWQ9InNldC1hdXRvLWRpc2FibGUiIHJvbGU9InN3
aXRjaCIgYXJpYS1jaGVja2VkPSJmYWxzZSIgYXJpYS1sYWJlbD0i6LaF6aKd6Ieq5Yqo5YGc55So
5pmu6YCa55So5oi3Ij48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYg
c3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OnNw
YWNlLWJldHdlZW47Z2FwOjEycHgiPgogICAgICAgICAgICA8c3BhbiBjbGFzcz0idi1zdWIiIGlk
PSJzZXR0aW5ncy1jeWNsZS1ub3RlIj7lvZPliY3otKbljZXlkajmnJ/vvJrigJQ8L3NwYW4+CiAg
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJz
ZXR0aW5ncy1zdWJtaXQiPuS/neWtmOiuvue9rjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+CiAg
ICAgICAgPC9mb3JtPgoKICAgICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9InFvcy1m
b3JtIiBzdHlsZT0iZGlzcGxheTpncmlkO2dhcDoxNnB4Ij4KICAgICAgICAgIDxkaXYgc3R5bGU9
ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpmbGV4LXN0YXJ0O2p1c3RpZnktY29udGVudDpzcGFj
ZS1iZXR3ZWVuO2dhcDoxMnB4O2ZsZXgtd3JhcDp3cmFwIj4KICAgICAgICAgICAgPGRpdj4KICAg
ICAgICAgICAgICA8aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxN3B4Ij5Rb1Mg5rWB6YeP
5YiG57qn5L+d6ZqcPC9oMj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9
Im1hcmdpbi10b3A6NHB4Ij7ln7rkuo4gTGludXggSFRCICsgcHJpbyArIGZxX2NvZGVs77yM5a+5
IEh5c3RlcmlhMiDkuI4gVFVJQyDlj4zljY/orq7nu5/kuIDosIPluqY8L2Rpdj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSIgaWQ9InFvcy10Yy1iYWRn
ZSI+5qOA5rWL5LitPC9zcGFuPgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBjbGFz
cz0ic3dpdGNoLXJvdyI+CiAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgPGRpdiBzdHls
ZT0iZm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NjAwIj7lkK/nlKjkuInnuqcgUW9TIOa1gemH
j+WIhue6pzwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7lvIDlkK/lkI7m
i6XloLXml7bkuKXmoLzmjIkg566h55CG5ZGYICZndDsg6auY57qnICZndDsg5pmu6YCaIOS8mOWF
iOWPkeWMhe+8m+WFs+mXreWImeS7heS/neeVmeWNleeUqOaIt+mZkOmAnzwvZGl2PgogICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoIG9uIiB0eXBlPSJi
dXR0b24iIGlkPSJzZXQtcW9zLWVuYWJsZWQiIHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSJ0
cnVlIiBhcmlhLWxhYmVsPSLlkK/nlKjkuInnuqcgUW9TIOa1gemHj+WIhue6pyI+PC9idXR0b24+
CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAg
ICAgIDxsYWJlbCBmb3I9InNldC1xb3MtbWJwcyI+5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a695Z+6
5YeG77yITWJwc++8jDEw4oCTMTAwMDDvvIk8L2xhYmVsPgogICAgICAgICAgICA8aW5wdXQgY2xh
c3M9ImlucHV0IiBpZD0ic2V0LXFvcy1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMTAiIG1heD0i
MTAwMDAiIHN0ZXA9IjEiIHZhbHVlPSI1MDAiIGlucHV0bW9kZT0ibnVtZXJpYyIgcmVxdWlyZWQ+
CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InByZXNldC1yb3ciIGlkPSJxb3MtcHJlc2V0cyI+CiAg
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0
YS1xb3MtbWJwcz0iMjAwIj4yMDBNPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iMzAwIj4zMDBNPC9i
dXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1
dHRvbiIgZGF0YS1xb3MtbWJwcz0iNTAwIj41MDBNPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iMTAw
MCI+MTAwME08L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KCiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICAgIDxsYWJlbD7mtYHph4/liIbp
hY3mnYPph43mjKHkvY3vvIjpq5jls7Dlubblj5Hkv53lupXmr5TkvovvvIk8L2xhYmVsPgogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJxb3MtcHJvZi1ncmlkIiBpZD0icW9zLXByb2ZpbGVzIiByb2xl
PSJncm91cCIgYXJpYS1sYWJlbD0i6YCJ5oup5rWB6YeP5YiG6YWN5oyh5L2NIj4KICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJxb3MtcHJvZi1idG4gYWN0aXZlIiB0eXBlPSJidXR0b24iIGRh
dGEtcW9zLXByb2ZpbGU9ImJhbGFuY2VkIj48c3Ryb25nPuWdh+ihoTwvc3Ryb25nPjxzcGFuPjQ1
IC8gMzUgLyAyMCU8L3NwYW4+PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
cW9zLXByb2YtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9ImFkbWluX2ZpcnN0
Ij48c3Ryb25nPueuoeeQhuWRmOS8mOWFiDwvc3Ryb25nPjxzcGFuPjYwIC8gMjUgLyAxNSU8L3Nw
YW4+PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icW9zLXByb2YtYnRuIiB0
eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9ImR1YWxfaGlnaCI+PHN0cm9uZz7pq5jkvJjl
j4zkv508L3N0cm9uZz48c3Bhbj40MCAvIDQ1IC8gMTUlPC9zcGFuPjwvYnV0dG9uPgogICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9InFvcy1wcm9mLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLXFv
cy1wcm9maWxlPSJmYWlyIj48c3Ryb25nPuWkmuS6uuW5s+WIhjwvc3Ryb25nPjxzcGFuPjM0IC8g
MzMgLyAzMyU8L3NwYW4+PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9k
aXY+CgogICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpncmlkO2dhcDo4cHgiPgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJxb3MtYmFyIiBhcmlhLWxhYmVsPSLkuInnuqcgUW9TIOS/neW6leW4
puWuveadg+mHjSI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icW9zLXNlZyBhZG1pbiIgaWQ9
InFvcy1zZWctYWRtaW4iIHN0eWxlPSJ3aWR0aDo0NSUiPjwvZGl2PgogICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InFvcy1zZWcgdmlwIiBpZD0icW9zLXNlZy12aXAiIHN0eWxlPSJ3aWR0aDozNSUi
PjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InFvcy1zZWcgc3RkIiBpZD0icW9zLXNl
Zy1zdGQiIHN0eWxlPSJ3aWR0aDoyMCUiPjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgPGRpdiBjbGFzcz0icW9zLWxlZ2VuZCI+CiAgICAgICAgICAgICAgPHNwYW4+PGkgY2xh
c3M9InFvcy1kb3QgYWRtaW4iPjwvaT48c3BhbiBpZD0icW9zLWxibC1hZG1pbiI+566h55CG5ZGY
IDQ1JSAocHJpbyAwKTwvc3Bhbj48L3NwYW4+CiAgICAgICAgICAgICAgPHNwYW4+PGkgY2xhc3M9
InFvcy1kb3QgdmlwIj48L2k+PHNwYW4gaWQ9InFvcy1sYmwtdmlwIj7pq5jnuqcgMzUlIChwcmlv
IDEpPC9zcGFuPjwvc3Bhbj4KICAgICAgICAgICAgICA8c3Bhbj48aSBjbGFzcz0icW9zLWRvdCBz
dGQiPjwvaT48c3BhbiBpZD0icW9zLWxibC1zdGQiPuaZrumAmiAyMCUgKHByaW8gMik8L3NwYW4+
PC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+
5pyq5Y2V54us6ZmQ6YCf55qE5omA5pyJ55So5oi377yI566h55CG5ZGYIC8g6auY57qnIC8g5pmu
6YCa77yJ5Zyo56m66Zey5pe25q615Z2H5Y+v5peg6ZmQ5Yi26LeR5ruh5oC75bim5a6977yb5pma
6auY5bOw5bm25Y+R5pe25oyJIOeuoeeQhuWRmCAmZ3Q7IOmrmOe6pyAmZ3Q7IOaZrumAmiDkuKXm
oLzkvJjlhYjlj5HljIXvvJvljZXni6zorr7nva7kuobkuKrkurrnvZHpgJ/kuIrpmZDnmoTnlKjm
iLflhajlpKnlgJnkuI3otoXov4for6XkuIrpmZDjgII8L2Rpdj4KICAgICAgICAgIDwvZGl2PgoK
ICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVz
dGlmeS1jb250ZW50OmZsZXgtZW5kIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHBy
aW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9InFvcy1zdWJtaXQiPuS/neWtmCBRb1Mg6K6+572uPC9i
dXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICA8L2Zvcm0+CiAgICAgIDwvZGl2PgogICAg
PC9zZWN0aW9uPgogIDwvZGl2PgoKICA8IS0tIFJpZ2h0IFNsaWRlLW92ZXIgTWFuYWdlIERyYXdl
ciAtLT4KICA8ZGl2IGNsYXNzPSJkcmF3ZXItbWFzayIgaWQ9ImRyYXdlci1tYXNrIj48L2Rpdj4K
ICA8YXNpZGUgY2xhc3M9ImRyYXdlciIgaWQ9ImRyYXdlciIgYXJpYS1sYWJlbD0i566h55CG55So
5oi3IiBhcmlhLWhpZGRlbj0idHJ1ZSI+CiAgICA8ZGl2IGNsYXNzPSJkcmF3ZXItaGVhZCI+CiAg
ICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICA8c3Ryb25nIHN0eWxlPSJmb250
LXNpemU6MTdweDt3b3JkLWJyZWFrOmJyZWFrLWFsbCIgaWQ9ImQtbmFtZSI+4oCUPC9zdHJvbmc+
CiAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIGlkPSJkLXJvbGUiPuKAlDwvZGl2PgogICAgICA8
L2Rpdj4KICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLWNs
b3NlIj7lhbPpl608L2J1dHRvbj4KICAgIDwvZGl2PgoKICAgIDxmb3JtIGNsYXNzPSJkcmF3ZXIt
Zm9ybSIgaWQ9ImRyYXdlci1mb3JtIj4KICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tbm90aWNlIiBp
ZD0iZC1hZG1pbi1ub3RpY2UiIHN0eWxlPSJkaXNwbGF5Om5vbmUiPgogICAgICAgIPCfkZEg566h
55CG5ZGY5Lqr5pyJ5pyA6auY572R57uc5LyY5YWI57qn77yIcHJpbyAw77yJ77yM5LiN5Y+X572R
6YCf5LiK6ZmQ44CBSVAg5YiG6YWN44CB6YWN6aKd5LiO5Yiw5pyf6ZmQ5Yi244CCCiAgICAgIDwv
ZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtbm90
ZSI+5aSH5rOo77yI5pyA5aSaIDY0IOWtl++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNsYXNz
PSJpbnB1dCIgaWQ9ImQtbm90ZSIgbWF4bGVuZ3RoPSI2NCIgcGxhY2Vob2xkZXI9IuS+i+Wmgu+8
muiIjeWPi+Wwj+adjiI+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlk
PSJkLXF1b3RhLWZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLXF1b3RhIj7mtYHph4/pmZDp
op3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xh
c3M9ImlucHV0IiBpZD0iZC1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIHN0ZXA9IjAuMSIg
aW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7k
v67mlLnpop3luqbkuI3kvJrmuIXpmaTlt7LnlKjmtYHph4/vvJvosIPpq5jpop3luqblkI7lm6Do
toXpop3lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4KICAgICAgPC9kaXY+
CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1tb2RlIj7o
rqLpmIXmqKHlvI/vvIjlkIzkuIDpk77mjqXvvIzliLfmlrDorqLpmIXljbPnlJ/mlYjvvIk8L2xh
YmVsPgogICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0iZC1tb2RlIj4KICAgICAgICAg
IDxvcHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh5Zut5YWN5rWB77yI5LyY5YWIIElQdjYgKyBRUS/l
vq7kv6HliIbmtYHvvIk8L29wdGlvbj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9Im5vcm1hbCI+
5bi46KeE5YiG5rWB77yI5YWo6IqC54K5ICsg5Zu95YaF55u06L+eL+WbveWkluS7o+eQhu+8iTwv
b3B0aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9
ImZpZWxkIiBpZD0iZC1wcmlvcml0eS1maWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1wcmlv
cml0eSI+5rWB6YeP5LyY5YWI57qnPC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1
dCIgaWQ9ImQtcHJpb3JpdHkiPgogICAgICAgICAgPG9wdGlvbiB2YWx1ZT0ic3RhbmRhcmQiPuaZ
rumAmueUqOaIt++8iOmXsuaXtuaXoOmZkOWItu+8jOmrmOWzsOaMieadg+mHjeiuqei3r++8iTwv
b3B0aW9uPgogICAgICAgICAgPG9wdGlvbiB2YWx1ZT0idmlwIj7imqEg6auY57qn55So5oi377yI
6Zey5pe25peg6ZmQ5Yi277yM6auY5bOw5LyY5YWI5L+d6Zqc77yJPC9vcHRpb24+CiAgICAgICAg
PC9zZWxlY3Q+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLWV4
cC1maWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1leHAiPuWIsOacn+aXpeacn++8iOWMl+S6
rOaXtumXtCBVVEMrOO+8jOWQq+W9k+Wkqe+8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0i
aW5wdXQtcm93Ij4KICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQgZGF0ZS10cmlnZ2VyIiBp
ZD0iZC1leHAiIHR5cGU9InRleHQiIHJlYWRvbmx5IHBsYWNlaG9sZGVyPSLmsLjkuI3ov4fmnJ/v
vIjngrnlh7vpgInmi6nml6XmnJ/vvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAgICAgIDxi
dXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC1leHAtY2xlYXIiPua4hemZ
pDwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPueVmeep
uuihqOekuuawuOS4jei/h+acn++8m+W7tumVv+WIsOacn+aXpeWQjuWboOWIsOacn+WBnOeUqOea
hOeUqOaIt+WwhuiHquWKqOaBouWkjeOAgjwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIiBpZD0iZC1zcGVlZC1maWVsZCI+CiAgICAgICAgPGxhYmVsPue9kemAn+S4
iumZkO+8iE1icHPvvIwwIOihqOekuuS4jemZkOmAn++8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBj
bGFzcz0ic3BlZWQtZ3JpZCI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAg
ICAgICAgICA8c3Bhbj7kuIvovb3kuIrpmZDvvIhNYnBz77yJPC9zcGFuPgogICAgICAgICAgICA8
aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1kb3duLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIw
IiBtYXg9IjEwMDAwMCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyI+CiAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1YiI+CiAgICAgICAg
ICAgIDxzcGFuPuS4iuS8oOS4iumZkO+8iE1icHPvvIk8L3NwYW4+CiAgICAgICAgICAgIDxpbnB1
dCBjbGFzcz0iaW5wdXQiIGlkPSJkLXVwLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIwIiBtYXg9
IjEwMDAwMCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyI+CiAgICAgICAg
ICA8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJwcmVzZXQtcm93IiBk
YXRhLXNwZWVkLXRhcmdldD0iZCI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hp
cCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjAiIGRhdGEtdXA9IjAiPuS4jemZkOmAnzwvYnV0
dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1kb3duPSI1MCIgZGF0YS11cD0iMjAiPjUwTSAvIDIwTTwvYnV0dG9uPgogICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIxMDAi
IGRhdGEtdXA9IjUwIj4xMDBNIC8gNTBNPC9idXR0b24+CiAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjIwMCIgZGF0YS11cD0iMTAw
Ij4yMDBNIC8gMTAwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNo
aXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MDAiIGRhdGEtdXA9IjIwMCI+NTAwTSAvIDIw
ME08L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIiBpZD0i
ZC1zcGVlZC1oZWxwIj5IeXN0ZXJpYTIg5pyN5Yqh56uv5Y6f55Sf56Gs6ZmQ6YCf77ybVFVJQyDk
uIvovb3mlrnlkJHpgJrov4cgTGludXggdGMg6ZmQ6YCf44CCPC9kaXY+CiAgICAgIDwvZGl2PgoK
ICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLWlwLWZpZWxkIj4KICAgICAgICA8bGFiZWw+
5YiG6YWNIElQ77yI5aSa6YCJ77yM5YWo5LiN6YCJID0g5L2/55So5YWo6YOoIElQ77yJPC9sYWJl
bD4KICAgICAgICA8ZGl2IGNsYXNzPSJpcC1waWNrLWxpc3QiIGlkPSJkLWlwLWxpc3QiPjwvZGl2
PgogICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPuWLvumAieWQjuS7heWQkeivpeeUqOaIt+S4i+WP
keaJgOmAiSBJUCDoioLngrnvvIzlubboh6rliqjlsIbpppbkuKogSVB2NCAvIElQdjYg57uR5a6a
5Li654us56uL5Ye656uZ5Zyw5Z2A44CCPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGJ1dHRv
biBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9ImQtc2F2ZSI+5L+d5a2Y6LWE
5paZ5L+u5pS5PC9idXR0b24+CiAgICA8L2Zvcm0+CgogICAgPGRpdiBjbGFzcz0iZGFuZ2VyLXpv
bmUiIGlkPSJkLWRhbmdlci16b25lIj4KICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJm
b250LXdlaWdodDo2MDA7Y29sb3I6dmFyKC0tdGV4dCkiPui0puWPt+S4juWHreivgeaTjeS9nDwv
ZGl2PgogICAgICA8ZGl2IGNsYXNzPSJoZWxwIiBzdHlsZT0ibWFyZ2luLXRvcDotNHB4Ij7ph43n
va7lkI7ml6forqLpmIXpk77mjqXkuI7ml6foioLngrnlr4bnoIHlkIzml7bkvZzlup/vvIzlpJbk
urrlsIbnq4vliLvmlq3nvZHjgII8L2Rpdj4KICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0
eXBlPSJidXR0b24iIGlkPSJkLXJlc2V0LWJ0biI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9idXR0
b24+CiAgICAgIDxkaXYgY2xhc3M9ImRhbmdlci1yb3ciPgogICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC10b2dnbGUtYnRuIj7lgZznlKjor6XnlKjmiLc8
L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBlPSJidXR0
b24iIGlkPSJkLWRlbGV0ZS1idG4iPuWIoOmZpOivpeeUqOaItzwvYnV0dG9uPgogICAgICA8L2Rp
dj4KICAgIDwvZGl2PgogIDwvYXNpZGU+CgogIDwhLS0gQ3JlYXRlIFVzZXIgRGlhbG9nIC0tPgog
IDxkaWFsb2cgaWQ9ImNyZWF0ZS1kaWFsb2ciPgogICAgPGZvcm0gY2xhc3M9ImRpYWxvZy1ib2R5
IiBpZD0iY3JlYXRlLWZvcm0iPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5paw5bu6
55So5oi3PC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5Ij7liJvlu7rmiJDlip/lkI7k
vJroh6rliqjnlJ/miJDni6znq4vorqLpmIXlnLDlnYDjgIFIeXN0ZXJpYTIg5LiOIFRVSUMg56uv
5Y+j44CCPC9wPgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0i
Yy11c2VybmFtZSI+55So5oi35ZCNPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0
IiBpZD0iYy11c2VybmFtZSIgbWF4bGVuZ3RoPSIzMiIgcGF0dGVybj0iW0EtWmEtejAtOV9cLV17
MSwzMn0iIGF1dG9jb21wbGV0ZT0ib2ZmIiBwbGFjZWhvbGRlcj0i5L6L5aaCIGFsaWNlIiByZXF1
aXJlZD4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7lj6rog73ljIXlkKvlrZfmr43jgIHmlbDl
rZfjgIHkuIvliJLnur/lkozov57lrZfnrKbvvIgx4oCTMzIg5L2N77yJ44CCPC9kaXY+CiAgICAg
IDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1x
dW90YSI+5rWB6YeP6ZmQ6aKd77yIR0LvvIwwIOihqOekuuS4jemZkOmHj++8iTwvbGFiZWw+CiAg
ICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtcXVvdGEiIHR5cGU9Im51bWJlciIgbWlu
PSIwIiBzdGVwPSIwLjEiIHZhbHVlPSIxMDAiIGlucHV0bW9kZT0iZGVjaW1hbCIgcmVxdWlyZWQ+
CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZv
cj0iYy1ub3RlIj7lpIfms6jvvIjlj6/pgInvvIzmnIDlpJogNjQg5a2X77yJPC9sYWJlbD4KICAg
ICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy1ub3RlIiBtYXhsZW5ndGg9IjY0IiBwbGFj
ZWhvbGRlcj0i5L6L5aaC77ya6IiN5Y+L5bCP5p2OIj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYg
Y2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLW1vZGUiPuiuoumYheaooeW8jzwv
bGFiZWw+CiAgICAgICAgPHNlbGVjdCBjbGFzcz0iaW5wdXQiIGlkPSJjLW1vZGUiPgogICAgICAg
ICAgPG9wdGlvbiB2YWx1ZT0iY2FtcHVzIj7moKHlm63lhY3mtYHvvIjkvJjlhYggSVB2NiArIFFR
L+W+ruS/oeWIhua1ge+8iTwvb3B0aW9uPgogICAgICAgICAgPG9wdGlvbiB2YWx1ZT0ibm9ybWFs
Ij7luLjop4TliIbmtYHvvIjlhajoioLngrkgKyDlm73lhoXnm7Tov54v5Zu95aSW5Luj55CG77yJ
PC9vcHRpb24+CiAgICAgICAgPC9zZWxlY3Q+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNz
PSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1wcmlvcml0eSI+5rWB6YeP5LyY5YWI57qn
PC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtcHJpb3JpdHkiPgog
ICAgICAgICAgPG9wdGlvbiB2YWx1ZT0ic3RhbmRhcmQiPuaZrumAmueUqOaIt++8iOmXsuaXtuaX
oOmZkOWItu+8jOmrmOWzsOaMieadg+mHjeiuqei3r++8iTwvb3B0aW9uPgogICAgICAgICAgPG9w
dGlvbiB2YWx1ZT0idmlwIj7imqEg6auY57qn55So5oi377yI6Zey5pe25peg6ZmQ5Yi277yM6auY
5bOw5LyY5YWI5L+d6Zqc77yJPC9vcHRpb24+CiAgICAgICAgPC9zZWxlY3Q+CiAgICAgIDwvZGl2
PgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1leHAiPuWI
sOacn+aXpeacn++8iOWPr+mAie+8jOWMl+S6rOaXtumXtCBVVEMrOO+8jOWQq+W9k+Wkqe+8iTwv
bGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0iaW5wdXQtcm93Ij4KICAgICAgICAgIDxpbnB1dCBj
bGFzcz0iaW5wdXQgZGF0ZS10cmlnZ2VyIiBpZD0iYy1leHAiIHR5cGU9InRleHQiIHJlYWRvbmx5
IHBsYWNlaG9sZGVyPSLmsLjkuI3ov4fmnJ/vvIjngrnlh7vpgInmi6nml6XmnJ/vvIkiIGF1dG9j
b21wbGV0ZT0ib2ZmIj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBpZD0iYy1leHAtY2xlYXIiPua4hemZpDwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAg
ICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbD7nvZHpgJ/k
uIrpmZDvvIjlj6/pgInvvIxNYnBz77yMMCDooajnpLrkuI3pmZDpgJ/vvIk8L2xhYmVsPgogICAg
ICAgIDxkaXYgY2xhc3M9InNwZWVkLWdyaWQiPgogICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQt
c3ViIj4KICAgICAgICAgICAgPHNwYW4+5LiL6L295LiK6ZmQ77yITWJwc++8iTwvc3Bhbj4KICAg
ICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtZG93bi1tYnBzIiB0eXBlPSJudW1i
ZXIiIG1pbj0iMCIgbWF4PSIxMDAwMDAiIHN0ZXA9IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51
bWVyaWMiPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIi
PgogICAgICAgICAgICA8c3Bhbj7kuIrkvKDkuIrpmZDvvIhNYnBz77yJPC9zcGFuPgogICAgICAg
ICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy11cC1tYnBzIiB0eXBlPSJudW1iZXIiIG1p
bj0iMCIgbWF4PSIxMDAwMDAiIHN0ZXA9IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMi
PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0icHJl
c2V0LXJvdyIgZGF0YS1zcGVlZC10YXJnZXQ9ImMiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
cHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIwIiBkYXRhLXVwPSIwIj7kuI3p
mZDpgJ88L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBl
PSJidXR0b24iIGRhdGEtZG93bj0iNTAiIGRhdGEtdXA9IjIwIj41ME0gLyAyME08L2J1dHRvbj4K
ICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEt
ZG93bj0iMTAwIiBkYXRhLXVwPSI1MCI+MTAwTSAvIDUwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIyMDAiIGRh
dGEtdXA9IjEwMCI+MjAwTSAvIDEwME08L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9
InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtZG93bj0iNTAwIiBkYXRhLXVwPSIyMDAi
PjUwME0gLyAyMDBNPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8
ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsPuWIhumFjSBJUO+8iOWPr+mAie+8jOWF
qOS4jemAiSA9IOS9v+eUqOWFqOmDqCBJUO+8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0i
aXAtcGljay1saXN0IiBpZD0iYy1pcC1saXN0Ij48L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxk
aXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5
cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iY3JlYXRlLWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9ImMtc3Vi
bWl0Ij7liJvlu7rnlKjmiLc8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Zvcm0+CiAgPC9k
aWFsb2c+CgogIDwhLS0gUmVzZXQgQ3JlZGVudGlhbHMgQ29uZmlybWF0aW9uIERpYWxvZyAtLT4K
ICA8ZGlhbG9nIGlkPSJyZXNldC1kaWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHki
PgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9o
Mj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0icmVzZXQtY29weSI+PC9wPgogICAg
ICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9InJlc2V0LWRpYWxvZyI+5Y+W5raIPC9idXR0b24+
CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIGRhbmdlciIgdHlwZT0iYnV0dG9uIiBpZD0icmVz
ZXQtY29uZmlybSI+56Gu6K6k6YeN572uPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+
CiAgPC9kaWFsb2c+CgogIDwhLS0gUmVzZXQgQ3JlZGVudGlhbHMgUmVzdWx0IERpYWxvZyAtLT4K
ICA8ZGlhbG9nIGlkPSJyZXNldC1yZXN1bHQtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxv
Zy1ib2R5Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPuaWsOiuoumYheW3sueUn+aI
kDwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5
Ij7ml6forqLpmIXlnLDlnYDkuI7oioLngrnlr4bnoIHlt7Lnq4vljbPlpLHmlYjvvIzor7flsIbk
uIvmlrnmlrDorqLpmIXlnLDlnYDlj5Hnu5nnlKjmiLfjgII8L3A+CiAgICAgIDxkaXYgY2xhc3M9
Im1vbm8tYm94IiBpZD0icmVzZXQtcmVzdWx0LXVybCI+PC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9
ImRpYWxvZy1hY3Rpb25zIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRv
biIgZGF0YS1jbG9zZT0icmVzZXQtcmVzdWx0LWRpYWxvZyI+5YWz6ZetPC9idXR0b24+CiAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LXJl
c3VsdC1jb3B5LWJ0biI+5aSN5Yi25paw6K6i6ZiFPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAg
PC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gRGVsZXRlIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+
CiAgPGRpYWxvZyBpZD0iZGVsZXRlLWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9k
eSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7liKDpmaTnlKjmiLc8L2gyPgogICAg
ICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJkZWxldGUtY29weSI+PC9wPgogICAgICA8ZGl2
IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBl
PSJidXR0b24iIGRhdGEtY2xvc2U9ImRlbGV0ZS1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9ImRlbGV0ZS1j
b25maXJtIj7noa7orqTliKDpmaQ8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8
L2RpYWxvZz4KCiAgPCEtLSBJbXBvcnQgRGlyZWN0IFJ1bGVzIERpYWxvZyAtLT4KICA8ZGlhbG9n
IGlkPSJpbXBvcnQtZGlhbG9nIiBzdHlsZT0id2lkdGg6bWluKDQ4MHB4LCBjYWxjKDEwMCUgLSAy
OHB4KSkiPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8ZGl2IHN0eWxlPSJk
aXNwbGF5OmZsZXg7anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47YWxpZ24taXRlbXM6Y2Vu
dGVyO2dhcDo4cHgiPgogICAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIiBpZD0iaW1wLXRp
dGxlIj7lr7zlhaXnm7Tov57op4TliJnvvIjmlK/mjIHot6jliIbnu4TvvIk8L2gyPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJpbXBvcnQt
ZGlhbG9nIj7lhbPpl608L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICAgIDxwIGNsYXNzPSJkaWFs
b2ctY29weSIgaWQ9ImltcC1kZXNjIj7mlK/mjIHkuIDmrKHlr7zlhaXlhajpg6ggNCDkuKrliIbn
u4TvvIzoh6rliqjmj5Dlj5bmoLnln5/lkI3ljrvph43vvJvliIbnu4TlkI3lj6/loavkuK3mlofm
iJboi7HmlocgSUTvvIznnIHnlaXliIbnu4Tml7bpu5jorqTlvZLlhaXlvZPliY3liIbnu4TjgII8
L3A+CiAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6OHB4Ij4KICAgICAgICA8ZGl2
IGNsYXNzPSJpbXAtYm94Ij4KICAgICAgICAgIDxzdHJvbmc+LmNzdu+8iOaOqOiNkCDCtyDot6jl
iIbnu4Tlhajph4/moLzlvI/vvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUt
ZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPmdyb3VwLGRvbWFpbixsYWJlbCxlbmFibGVk
PGJyPuS4reaWh+iuuuaWh+W6kyxodHRwczovL3d3dy5jbmtpLm5ldCzkuK3lm73nn6XnvZEsMTxi
cj5jdXN0b20sbGliLm5ldS5lZHUuY24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDE8L2Rpdj4KICAg
ICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJpbXAtYm94Ij4KICAgICAgICAgIDxzdHJv
bmc+Lmpzb27vvIjmnKzmjqfliLblj7DjgIzlr7zlh7ogSlNPTuOAjeWFqOmHj+Wkh+S7ve+8iTwv
c3Ryb25nPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iIHN0eWxlPSJtYXJnaW4t
dG9wOjNweCI+5YyF5ZCrIDQg5Liq5YiG57uE55qE6aKE6K6+5byA5YWz54q25oCB5LiO5YWo6YOo
5paw5aKe6KeE5YiZ77yM5Y+v55u05o6l5LiA6ZSu5Zue5a+8PC9kaXY+CiAgICAgICAgPC9kaXY+
CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi55YW1sIC8g
LnltbO+8iENsYXNoIOinhOWImeaWh+S7tu+8jOW9kuWFpeW9k+WJjeWIhue7hO+8iTwvc3Ryb25n
PgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNw
eCI+LSBET01BSU4tU1VGRklYLGNua2kubmV0PGJyPi0gRE9NQUlOLGllZWV4cGxvcmUuaWVlZS5v
cmc8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxsYWJlbCBzdHlsZT0i
ZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4O2ZvbnQtc2l6ZToxMnB4O2Nv
bG9yOnZhcigtLXRleHQpO2N1cnNvcjpwb2ludGVyO3BhZGRpbmc6OHB4IDEwcHg7Ym9yZGVyLXJh
ZGl1czoxMHB4O2JhY2tncm91bmQ6dmFyKC0tc3VyZmFjZS0yKSI+CiAgICAgICAgPGlucHV0IHR5
cGU9ImNoZWNrYm94IiBpZD0iaW1wLW92ZXJ3cml0ZSIgc3R5bGU9IndpZHRoOjE1cHg7aGVpZ2h0
OjE1cHg7bWFyZ2luOjA7YWNjZW50LWNvbG9yOnZhcigtLWFjY2VudCkiPgogICAgICAgIDxzcGFu
PjxzdHJvbmc+6KaG55uW546w5pyJ5paw5aKe6KeE5YiZ77yI5pW05py66L+Y5Y6f77yJPC9zdHJv
bmc+PHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0iZGlzcGxheTpibG9jaztmb250LXNpemU6MTFw
eCI+5LiN5Yu+6YCJ5YiZ5aKe6YeP5ZCI5bm25bm25pu05paw5ZCM5Z+f5ZCN5p2h55uu77yb5Yu+
6YCJ5bCG5riF56m65Y6f5pyJ5paw5aKe6KeE5YiZ5bm25oyJ5paH5Lu26L+Y5Y6fPC9zcGFuPjwv
c3Bhbj4KICAgICAgPC9sYWJlbD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiIHN0
eWxlPSJqdXN0aWZ5LWNvbnRlbnQ6c3BhY2UtYmV0d2VlbiI+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJpbXAtY3N2LXRwbC1idG4iPuS4i+i9vSBDU1Yg
5qih5p2/PC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5
cGU9ImJ1dHRvbiIgaWQ9ImltcC1waWNrLWZpbGUtYnRuIj7pgInmi6nmlofku7blr7zlhaU8L2J1
dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8L2RpYWxvZz4KCiAgPGRpdiBjbGFzcz0i
dG9hc3QiIGlkPSJ0b2FzdCIgYXJpYS1saXZlPSJwb2xpdGUiPjwvZGl2PgoKICA8c2NyaXB0Pgog
ICAgKCgpID0+IHsKICAgICAgJ3VzZSBzdHJpY3QnOwoKICAgICAgY29uc3QgJCA9IHNlbCA9PiBk
b2N1bWVudC5xdWVyeVNlbGVjdG9yKHNlbCk7CiAgICAgIGNvbnN0ICQkID0gc2VsID0+IGRvY3Vt
ZW50LnF1ZXJ5U2VsZWN0b3JBbGwoc2VsKTsKCiAgICAgIGNvbnN0IGFkbWluWm9uZSA9ICQoJyNh
ZG1pbi16b25lJyk7CiAgICAgIGNvbnN0IGNhcmRzQm94ID0gJCgnI2NhcmRzLWJveCcpOwogICAg
ICBjb25zdCB0YWJsZUJveCA9ICQoJyN0YWJsZS1ib3gnKTsKICAgICAgY29uc3QgdGFibGVCb2R5
ID0gJCgnI3RhYmxlLWJvZHknKTsKICAgICAgY29uc3QgZHJhd2VyTWFzayA9ICQoJyNkcmF3ZXIt
bWFzaycpOwogICAgICBjb25zdCBkcmF3ZXIgPSAkKCcjZHJhd2VyJyk7CiAgICAgIGNvbnN0IGNy
ZWF0ZURpYWxvZyA9ICQoJyNjcmVhdGUtZGlhbG9nJyk7CiAgICAgIGNvbnN0IHJlc2V0RGlhbG9n
ID0gJCgnI3Jlc2V0LWRpYWxvZycpOwogICAgICBjb25zdCByZXNldFJlc3VsdERpYWxvZyA9ICQo
JyNyZXNldC1yZXN1bHQtZGlhbG9nJyk7CiAgICAgIGNvbnN0IGRlbGV0ZURpYWxvZyA9ICQoJyNk
ZWxldGUtZGlhbG9nJyk7CiAgICAgIGNvbnN0IGltcG9ydERpYWxvZyA9ICQoJyNpbXBvcnQtZGlh
bG9nJyk7CiAgICAgIGNvbnN0IHJ1bGVzTmF2ID0gJCgnI3J1bGVzLW5hdicpOwogICAgICBjb25z
dCBydWxlc0RldGFpbCA9ICQoJyNydWxlcy1kZXRhaWwnKTsKCiAgICAgIGNvbnN0IFFPU19QUk9G
SUxFUyA9IHsKICAgICAgICBiYWxhbmNlZDogeyBsYWJlbDogJ+Wdh+ihoScsIGFkbWluOiA0NSwg
dmlwOiAzNSwgc3RhbmRhcmQ6IDIwIH0sCiAgICAgICAgYWRtaW5fZmlyc3Q6IHsgbGFiZWw6ICfn
rqHnkIblkZjkvJjlhYgnLCBhZG1pbjogNjAsIHZpcDogMjUsIHN0YW5kYXJkOiAxNSB9LAogICAg
ICAgIGR1YWxfaGlnaDogeyBsYWJlbDogJ+mrmOS8mOWPjOS/nScsIGFkbWluOiA0MCwgdmlwOiA0
NSwgc3RhbmRhcmQ6IDE1IH0sCiAgICAgICAgZmFpcjogeyBsYWJlbDogJ+WkmuS6uuW5s+WIhics
IGFkbWluOiAzNCwgdmlwOiAzMywgc3RhbmRhcmQ6IDMzIH0KICAgICAgfTsKCiAgICAgIGNvbnN0
IHN0YXRlID0gewogICAgICAgIHVzZXJzOiBbXSwKICAgICAgICBhdmFpbGFibGVJcHM6IFtdLAog
ICAgICAgIHRjU3VwcG9ydGVkOiBmYWxzZSwKICAgICAgICB0b2RheUNuOiAnJywKICAgICAgICBh
Y3RpdmVUYWI6ICdtYWluJywKICAgICAgICB2aWV3TW9kZTogJ2NhcmQnLAogICAgICAgIHByaW9y
aXR5RmlsdGVyOiAnYWxsJywKICAgICAgICBkcmF3ZXJVc2VyOiBudWxsLAogICAgICAgIHJlc2V0
UmVzdWx0VXJsOiAnJywKICAgICAgICBidXN5OiBmYWxzZSwKICAgICAgICBsb2FkaW5nOiBmYWxz
ZSwKICAgICAgICBzeXNMb2FkaW5nOiBmYWxzZSwKICAgICAgICBzaWduYXR1cmU6ICcnLAogICAg
ICAgIHVzZXJzRGlyZWN0U2lnOiAnJywKICAgICAgICBzZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwK
ICAgICAgICBzZXR0aW5nc0RpcnR5OiBmYWxzZSwKICAgICAgICBhdXRvRGlzYWJsZTogZmFsc2Us
CiAgICAgICAgcW9zRW5hYmxlZDogdHJ1ZSwKICAgICAgICBxb3NUb3RhbE1icHM6IDUwMCwKICAg
ICAgICBxb3NQcm9maWxlOiAnYmFsYW5jZWQnLAogICAgICAgIHFvc1dlaWdodHM6IHsgYWRtaW46
IDQ1LCB2aXA6IDM1LCBzdGFuZGFyZDogMjAgfSwKICAgICAgICBxb3NEaXJ0eTogZmFsc2UsCiAg
ICAgICAgd2F2ZTogQXJyYXkoNjApLmZpbGwoMCksCiAgICAgICAgaGlzdFVzZXI6ICcnLAogICAg
ICAgIGhpc3RVc2VyU2lnOiAnJywKICAgICAgICBoaXN0TG9hZGluZzogZmFsc2UsCiAgICAgICAg
aGlzdFNlcmllczogW10sCiAgICAgICAgZHJMb2FkZWQ6IGZhbHNlLAogICAgICAgIGRyTG9hZGlu
ZzogZmFsc2UsCiAgICAgICAgZHJTYXZpbmc6IGZhbHNlLAogICAgICAgIGRyQ2hlY2tpbmc6IGZh
bHNlLAogICAgICAgIGRyQ2hlY2tzOiB7fSwKICAgICAgICBkckFjdGl2ZUNhdDogJ2NuX3BhcGVy
cycsCiAgICAgICAgZHJEYXRhOiB7CiAgICAgICAgICBwcmVzZXRzOiB7fSwKICAgICAgICAgIGVu
YWJsZWRfZ3JvdXBzOiBbJ2N1c3RvbSddLAogICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogW10s
CiAgICAgICAgICBjdXN0b21fZW50cmllczogW10sCiAgICAgICAgICBhbGxfZ3JvdXBzOiBbJ2Nu
X3BhcGVycycsICdlbl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0b20nXQogICAgICAg
IH0KICAgICAgfTsKCiAgICAgIGxldCB0b2FzdFRpbWVyID0gbnVsbDsKCiAgICAgIC8qIFRoZW1l
IHBlcnNpc3RlbmNlICovCiAgICAgIGZ1bmN0aW9uIGFwcGx5VGhlbWUodGhlbWUpIHsKICAgICAg
ICBjb25zdCBpc0RhcmsgPSB0aGVtZSA9PT0gJ2RhcmsnOwogICAgICAgIGlmIChpc0RhcmspIGRv
Y3VtZW50LmRvY3VtZW50RWxlbWVudC5zZXRBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUnLCAnZGFyaycp
OwogICAgICAgIGVsc2UgZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LnJlbW92ZUF0dHJpYnV0ZSgn
ZGF0YS10aGVtZScpOwogICAgICAgICQoJyN0aGVtZS1idG4nKS50ZXh0Q29udGVudCA9IGlzRGFy
ayA/ICfmtYXoibInIDogJ+a3seiJsic7CiAgICAgICAgdHJ5IHsgbG9jYWxTdG9yYWdlLnNldEl0
ZW0oJ3NiX2FkbWluX3RoZW1lJywgaXNEYXJrID8gJ2RhcmsnIDogJ2xpZ2h0Jyk7IH0gY2F0Y2gg
KF8pIHt9CiAgICAgIH0KICAgICAgdHJ5IHsKICAgICAgICBhcHBseVRoZW1lKGxvY2FsU3RvcmFn
ZS5nZXRJdGVtKCdzYl9hZG1pbl90aGVtZScpID09PSAnZGFyaycgPyAnZGFyaycgOiAnbGlnaHQn
KTsKICAgICAgfSBjYXRjaCAoXykgewogICAgICAgIGFwcGx5VGhlbWUoJ2xpZ2h0Jyk7CiAgICAg
IH0KICAgICAgJCgnI3RoZW1lLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4g
ewogICAgICAgIGNvbnN0IGlzRGFyayA9IGRvY3VtZW50LmRvY3VtZW50RWxlbWVudC5nZXRBdHRy
aWJ1dGUoJ2RhdGEtdGhlbWUnKSA9PT0gJ2RhcmsnOwogICAgICAgIGFwcGx5VGhlbWUoaXNEYXJr
ID8gJ2xpZ2h0JyA6ICdkYXJrJyk7CiAgICAgIH0pOwogICAgICAkKCcjbG9nb3V0LWJ0bicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIHRyeSB7CiAgICAg
ICAgICBhd2FpdCByZXF1ZXN0KCcvbG9nb3V0JywgeyBtZXRob2Q6ICdQT1NUJywgYm9keTogJ3t9
JyB9KTsKICAgICAgICAgIHRvYXN0KCflt7LpgIDlh7rlvZPliY3mtY/op4jlmajkvJror50nKTsK
ICAgICAgICAgIHNldFRpbWVvdXQoKCkgPT4gbG9jYXRpb24ucmVsb2FkKCksIDQwMCk7CiAgICAg
ICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAg
ICAgICAgfQogICAgICB9KTsKCiAgICAgIC8qIFRhYiBuYXZpZ2F0aW9uICovCiAgICAgIGZ1bmN0
aW9uIHN3aXRjaFRhYih0YWJJZCkgewogICAgICAgIHN0YXRlLmFjdGl2ZVRhYiA9IHRhYklkOwog
ICAgICAgICQkKCcucGlsbC10YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uY2xhc3NMaXN0LnRvZ2ds
ZSgnYWN0aXZlJywgYnRuLmRhdGFzZXQudGFiID09PSB0YWJJZCkpOwogICAgICAgICQkKCcudmll
dycpLmZvckVhY2godmlldyA9PiB2aWV3LmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIHZpZXcu
aWQgPT09IGB0YWItJHt0YWJJZH1gKSk7CiAgICAgICAgaWYgKHRhYklkID09PSAncnVsZXMnKSB7
CiAgICAgICAgICBpZiAoIXN0YXRlLmRyTG9hZGVkKSBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAg
ICAgIGVsc2UgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgJCQo
Jy5waWxsLXRhYicpLmZvckVhY2goYnRuID0+IGJ0bi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
ICgpID0+IHN3aXRjaFRhYihidG4uZGF0YXNldC50YWIpKSk7CiAgICAgICQoJyNnb3RvLXNldHRp
bmdzLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc3dpdGNoVGFiKCdzZXR0
aW5ncycpKTsKCiAgICAgIC8qIEhlbHBlcnMgKi8KICAgICAgY29uc3QgZXNjYXBlSHRtbCA9IHZh
bCA9PiBTdHJpbmcodmFsID8/ICcnKS5yZXBsYWNlKC9bJjw+IiddL2csIGNoID0+ICgKICAgICAg
ICB7ICcmJzogJyZhbXA7JywgJzwnOiAnJmx0OycsICc+JzogJyZndDsnLCAnIic6ICcmcXVvdDsn
LCAiJyI6ICcmIzM5OycgfVtjaF0KICAgICAgKSk7CgogICAgICBmdW5jdGlvbiBmb3JtYXRCeXRl
cyh2YWwpIHsKICAgICAgICBjb25zdCBieXRlcyA9IE51bWJlcih2YWwgfHwgMCk7CiAgICAgICAg
Y29uc3QgdW5pdHMgPSBbJ0InLCAnS0InLCAnTUInLCAnR0InLCAnVEInXTsKICAgICAgICBpZiAo
IU51bWJlci5pc0Zpbml0ZShieXRlcykgfHwgYnl0ZXMgPD0gMCkgcmV0dXJuICcwIEInOwogICAg
ICAgIGNvbnN0IGlkeCA9IE1hdGgubWluKE1hdGguZmxvb3IoTWF0aC5sb2coYnl0ZXMpIC8gTWF0
aC5sb2coMTAyNCkpLCB1bml0cy5sZW5ndGggLSAxKTsKICAgICAgICByZXR1cm4gYCR7KGJ5dGVz
IC8gKDEwMjQgKiogaWR4KSkudG9GaXhlZChpZHggPCAzID8gMSA6IDIpfSAke3VuaXRzW2lkeF19
YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZm9ybWF0U3BlZWQodmFsKSB7CiAgICAgICAgaWYg
KHZhbCA9PT0gbnVsbCB8fCB2YWwgPT09IHVuZGVmaW5lZCkgcmV0dXJuICfigJQnOwogICAgICAg
IGNvbnN0IGJwcyA9IE51bWJlcih2YWwpOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKGJw
cykgfHwgYnBzIDwgMCkgcmV0dXJuICfigJQnOwogICAgICAgIGlmIChicHMgPCAxMDI0KSByZXR1
cm4gYCR7TWF0aC5yb3VuZChicHMpfSBCL3NgOwogICAgICAgIHJldHVybiBgJHtmb3JtYXRCeXRl
cyhicHMpfS9zYDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0VG9kYXlDbigpIHsKICAgICAg
ICBpZiAoc3RhdGUudG9kYXlDbiAmJiAvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVzdChzdGF0ZS50
b2RheUNuKSkgcmV0dXJuIHN0YXRlLnRvZGF5Q247CiAgICAgICAgcmV0dXJuIG5ldyBEYXRlKERh
dGUubm93KCkgKyA4ICogMzYwMCAqIDEwMDApLnRvSVNPU3RyaW5nKCkuc2xpY2UoMCwgMTApOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiBwYXJzZVltZFV0YyhzdHIpIHsKICAgICAgICBjb25zdCBt
ID0gL14oXGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcnKTsKICAgICAgICBp
ZiAoIW0pIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBEYXRlLlVUQyhOdW1iZXIobVsxXSks
IE51bWJlcihtWzJdKSAtIDEsIE51bWJlcihtWzNdKSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IGV4cGlyeUJhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuaXNfYWRtaW4gfHwgIXVz
ZXIuZXhwaXJlc19hdCkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IGV4cE1zID0gcGFyc2VZbWRV
dGModXNlci5leHBpcmVzX2F0KTsKICAgICAgICBjb25zdCB0b2RheU1zID0gcGFyc2VZbWRVdGMo
Z2V0VG9kYXlDbigpKTsKICAgICAgICBpZiAoZXhwTXMgPT09IG51bGwgfHwgdG9kYXlNcyA9PT0g
bnVsbCkgewogICAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAke2Vz
Y2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICB9CiAgICAgICAgY29u
c3QgZGF5cyA9IE1hdGgucm91bmQoKGV4cE1zIC0gdG9kYXlNcykgLyA4NjQwMDAwMCk7CiAgICAg
ICAgaWYgKGRheXMgPCAwKSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBkYW5nZXIiPuW3sui/
h+acnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICBpZiAo
ZGF5cyA9PT0gMCkgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ugd2FybiI+5LuK5pel5Yiw5pyf
ICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIGlmIChkYXlz
IDw9IDcpIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIHdhcm4iPiR7ZXNjYXBlSHRtbCh1c2Vy
LmV4cGlyZXNfYXQpfSDCtyDliakke2RheXN95aSpPC9zcGFuPmA7CiAgICAgICAgcmV0dXJuIGA8
c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08
L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc3RhdHVzQmFkZ2VIdG1sKHVzZXIpIHsK
ICAgICAgICBpZiAodXNlci5lbmFibGVkKSByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBnb29k
Ij7lkK/nlKjkuK08L3NwYW4+JzsKICAgICAgICBjb25zdCByZWFzb25NYXAgPSB7IG1hbnVhbDog
J+aJi+WKqOWBnOeUqCcsIHF1b3RhOiAn6LaF6aKd5YGc55SoJywgZXhwaXJlZDogJ+WIsOacn+WB
nOeUqCcgfTsKICAgICAgICBjb25zdCBsYWJlbCA9IHJlYXNvbk1hcFt1c2VyLmRpc2FibGVkX3Jl
YXNvbl0gfHwgJ+W3suWBnOeUqCc7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ug
ZGFuZ2VyIj4ke2xhYmVsfTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBtb2RlQmFk
Z2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcpIHJl
dHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIG1vZGUtbm9ybWFsIj7luLjop4TliIbmtYE8L3NwYW4+
JzsKICAgICAgICByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBtb2RlLWNhbXB1cyI+5qCh5Zut
5YWN5rWBPC9zcGFuPic7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHByaW9yaXR5QmFkZ2VIdG1s
KHVzZXIpIHsKICAgICAgICBpZiAodXNlci5wcmlvcml0eSA9PT0gJ3ZpcCcpIHsKICAgICAgICAg
IHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIHByaW8tdmlwIiB0aXRsZT0i6auY57qn5LyY5YWI
57qn77yIcHJpbyAx77yJIj7imqE8L3NwYW4+JzsKICAgICAgICB9CiAgICAgICAgcmV0dXJuICcn
OwogICAgICB9CgogICAgICBmdW5jdGlvbiBzcGVlZEJhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAg
Y29uc3QgZG93biA9IE51bWJlcih1c2VyLmRvd25fbWJwcyB8fCAwKTsKICAgICAgICBjb25zdCB1
cCA9IE51bWJlcih1c2VyLnVwX21icHMgfHwgMCk7CiAgICAgICAgaWYgKGRvd24gPD0gMCAmJiB1
cCA8PSAwKSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgcGFydHMgPSBbXTsKICAgICAgICBpZiAo
ZG93biA+IDApIHBhcnRzLnB1c2goYOKGkyR7ZG93bn1NYCk7CiAgICAgICAgaWYgKHVwID4gMCkg
cGFydHMucHVzaChg4oaRJHt1cH1NYCk7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFk
Z2Ugd2FybiIgdGl0bGU9Iue9kemAn+S4iumZkO+8iE1icHPvvIkiPiR7cGFydHMuam9pbignICcp
fTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBpcEJhZGdlSHRtbCh1c2VyKSB7CiAg
ICAgICAgY29uc3QgaXBzID0gQXJyYXkuaXNBcnJheSh1c2VyLmFzc2lnbmVkX2lwcykgPyB1c2Vy
LmFzc2lnbmVkX2lwcyA6IFtdOwogICAgICAgIGlmICghaXBzLmxlbmd0aCkgcmV0dXJuICcnOwog
ICAgICAgIGNvbnN0IHRpdGxlID0gZXNjYXBlSHRtbChg5bey57uR5a6aIElQ77yaJHtpcHMuam9p
bignLCAnKX1gKTsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiIHRp
dGxlPSIke3RpdGxlfSI+SVDliIbphY3DlyR7aXBzLmxlbmd0aH08L3NwYW4+YDsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcmVuZGVySXBQaWNrZXIoY29udGFpbmVyLCBzZWxlY3RlZElwcykgewog
ICAgICAgIGlmICghY29udGFpbmVyKSByZXR1cm47CiAgICAgICAgY29uc3Qgc2VsZWN0ZWRTZXQg
PSBuZXcgU2V0KEFycmF5LmlzQXJyYXkoc2VsZWN0ZWRJcHMpID8gc2VsZWN0ZWRJcHMgOiBbXSk7
CiAgICAgICAgY29uc3QgbGlzdCA9IFtdOwogICAgICAgIGNvbnN0IHNlZW4gPSBuZXcgU2V0KCk7
CiAgICAgICAgKHN0YXRlLmF2YWlsYWJsZUlwcyB8fCBbXSkuZm9yRWFjaChpdGVtID0+IHsKICAg
ICAgICAgIGlmIChpdGVtICYmIGl0ZW0uaXAgJiYgIXNlZW4uaGFzKGl0ZW0uaXApKSB7CiAgICAg
ICAgICAgIHNlZW4uYWRkKGl0ZW0uaXApOwogICAgICAgICAgICBsaXN0LnB1c2goeyBpcDogaXRl
bS5pcCwgZmFtaWx5OiBpdGVtLmZhbWlseSA9PT0gJ2lwdjYnID8gJ2lwdjYnIDogJ2lwdjQnIH0p
OwogICAgICAgICAgfQogICAgICAgIH0pOwogICAgICAgIHNlbGVjdGVkU2V0LmZvckVhY2goaXAg
PT4gewogICAgICAgICAgaWYgKCFzZWVuLmhhcyhpcCkpIHsKICAgICAgICAgICAgc2Vlbi5hZGQo
aXApOwogICAgICAgICAgICBsaXN0LnB1c2goeyBpcCwgZmFtaWx5OiBpcC5pbmNsdWRlcygnOicp
ID8gJ2lwdjYnIDogJ2lwdjQnIH0pOwogICAgICAgICAgfQogICAgICAgIH0pOwogICAgICAgIGlm
ICghbGlzdC5sZW5ndGgpIHsKICAgICAgICAgIGNvbnRhaW5lci5pbm5lckhUTUwgPSAnPGRpdiBj
bGFzcz0iaXAtZW1wdHkiPuacquajgOa1i+WIsOWPr+eUqOWFrOe9kSBJUO+8jOWwhuS9v+eUqOm7
mOiupOWFqOmDqOiKgueCuTwvZGl2Pic7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAg
ICAgIGNvbnRhaW5lci5pbm5lckhUTUwgPSBsaXN0Lm1hcChpdGVtID0+IHsKICAgICAgICAgIGNv
bnN0IGNoZWNrZWQgPSBzZWxlY3RlZFNldC5oYXMoaXRlbS5pcCkgPyAnIGNoZWNrZWQnIDogJyc7
CiAgICAgICAgICBjb25zdCBmYW1DbGFzcyA9IGl0ZW0uZmFtaWx5ID09PSAnaXB2NicgPyAnaXAt
ZmFtIHY2JyA6ICdpcC1mYW0nOwogICAgICAgICAgY29uc3QgZmFtTGFiZWwgPSBpdGVtLmZhbWls
eSA9PT0gJ2lwdjYnID8gJ0lQdjYnIDogJ0lQdjQnOwogICAgICAgICAgcmV0dXJuIGA8bGFiZWwg
Y2xhc3M9ImlwLXBpY2staXRlbSI+PGlucHV0IHR5cGU9ImNoZWNrYm94IiB2YWx1ZT0iJHtlc2Nh
cGVIdG1sKGl0ZW0uaXApfSIke2NoZWNrZWR9PjxzcGFuIGNsYXNzPSIke2ZhbUNsYXNzfSI+JHtm
YW1MYWJlbH08L3NwYW4+PHNwYW4gY2xhc3M9ImlwLWFkZHIiPiR7ZXNjYXBlSHRtbChpdGVtLmlw
KX08L3NwYW4+PC9sYWJlbD5gOwogICAgICAgIH0pLmpvaW4oJycpOwogICAgICB9CgogICAgICBm
dW5jdGlvbiByZWFkSXBQaWNrZXIoY29udGFpbmVyKSB7CiAgICAgICAgaWYgKCFjb250YWluZXIp
IHJldHVybiBbXTsKICAgICAgICByZXR1cm4gQXJyYXkuZnJvbShjb250YWluZXIucXVlcnlTZWxl
Y3RvckFsbCgnaW5wdXRbdHlwZT0iY2hlY2tib3giXTpjaGVja2VkJykpLm1hcChlbCA9PiBlbC52
YWx1ZSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBvcnRzVGV4dCh1c2VyKSB7CiAgICAgICAg
Y29uc3QgcGFydHMgPSBbYEh5MiAke3VzZXIuaHlzdGVyaWEyX3BvcnR9YF07CiAgICAgICAgaWYg
KHVzZXIudHVpY19wb3J0KSBwYXJ0cy5wdXNoKGBUVUlDICR7dXNlci50dWljX3BvcnR9YCk7CiAg
ICAgICAgcmV0dXJuIHBhcnRzLmpvaW4oJyDCtyAnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
cXVvdGFQYXJ0cyh1c2VyKSB7CiAgICAgICAgY29uc3QgdG90YWwgPSBOdW1iZXIodXNlci5kaXNw
bGF5X3RvdGFsX2J5dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHVzZWQgPSBOdW1iZXIodXNlci5k
aXNwbGF5X3VzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3QgcGN0ID0gdG90YWwgPiAwID8g
TWF0aC5taW4oMTAwLCAodXNlZCAvIHRvdGFsKSAqIDEwMCkgOiAwOwogICAgICAgIGNvbnN0IGxl
dmVsID0gcGN0ID49IDEwMCA/ICdkYW5nZXInIDogcGN0ID49IDgwID8gJ3dhcm4nIDogJyc7CiAg
ICAgICAgcmV0dXJuIHsgdG90YWwsIHVzZWQsIHBjdCwgbGV2ZWwgfTsKICAgICAgfQoKICAgICAg
ZnVuY3Rpb24gdG9hc3QobXNnLCBpc0Vycm9yID0gZmFsc2UpIHsKICAgICAgICBjb25zdCBlbCA9
ICQoJyN0b2FzdCcpOwogICAgICAgIGVsLnRleHRDb250ZW50ID0gbXNnOwogICAgICAgIGVsLmNs
YXNzTmFtZSA9IGB0b2FzdCBzaG93JHtpc0Vycm9yID8gJyBlcnJvcicgOiAnJ31gOwogICAgICAg
IGNsZWFyVGltZW91dCh0b2FzdFRpbWVyKTsKICAgICAgICB0b2FzdFRpbWVyID0gc2V0VGltZW91
dCgoKSA9PiB7IGVsLmNsYXNzTmFtZSA9ICd0b2FzdCc7IH0sIDI4MDApOwogICAgICB9CgogICAg
ICBmdW5jdGlvbiBzZXRFcnJvcihtc2cgPSAnJykgewogICAgICAgIGNvbnN0IHBhbmVsID0gJCgn
I2Vycm9yLXBhbmVsJyk7CiAgICAgICAgY29uc3QgZG90ID0gJCgnI2Nvbm4tZG90Jyk7CiAgICAg
ICAgcGFuZWwudGV4dENvbnRlbnQgPSBtc2c7CiAgICAgICAgcGFuZWwuc3R5bGUuZGlzcGxheSA9
IG1zZyA/ICdibG9jaycgOiAnbm9uZSc7CiAgICAgICAgZG90LmNsYXNzTGlzdC50b2dnbGUoJ2Vy
cm9yJywgQm9vbGVhbihtc2cpKTsKICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gY29weVRl
eHQodGV4dCwgc3VjY2Vzc01zZykgewogICAgICAgIHRyeSB7CiAgICAgICAgICBpZiAobmF2aWdh
dG9yLmNsaXBib2FyZCAmJiBuYXZpZ2F0b3IuY2xpcGJvYXJkLndyaXRlVGV4dCkgewogICAgICAg
ICAgICBhd2FpdCBuYXZpZ2F0b3IuY2xpcGJvYXJkLndyaXRlVGV4dCh0ZXh0KTsKICAgICAgICAg
IH0gZWxzZSB7CiAgICAgICAgICAgIHRocm93IG5ldyBFcnJvcignZmFsbGJhY2snKTsKICAgICAg
ICAgIH0KICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAg
ICAgIHJldHVybiB0cnVlOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAgIHRyeSB7CiAg
ICAgICAgICAgIGNvbnN0IGFyZWEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCd0ZXh0YXJlYScp
OwogICAgICAgICAgICBhcmVhLnZhbHVlID0gdGV4dDsKICAgICAgICAgICAgYXJlYS5zdHlsZS5w
b3NpdGlvbiA9ICdmaXhlZCc7CiAgICAgICAgICAgIGFyZWEuc3R5bGUub3BhY2l0eSA9ICcwJzsK
ICAgICAgICAgICAgZG9jdW1lbnQuYm9keS5hcHBlbmRDaGlsZChhcmVhKTsKICAgICAgICAgICAg
YXJlYS5zZWxlY3QoKTsKICAgICAgICAgICAgZG9jdW1lbnQuZXhlY0NvbW1hbmQoJ2NvcHknKTsK
ICAgICAgICAgICAgYXJlYS5yZW1vdmUoKTsKICAgICAgICAgICAgaWYgKHN1Y2Nlc3NNc2cpIHRv
YXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICAgIH0gY2F0
Y2ggKF9fKSB7CiAgICAgICAgICAgIHRvYXN0KCflpI3liLblpLHotKXvvIzor7fmiYvliqjlpI3l
iLYnLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuIGZhbHNlOwogICAgICAgICAgfQogICAgICAg
IH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gcmVxdWVzdChwYXRoLCBvcHRpb25zID0g
e30pIHsKICAgICAgICBjb25zdCBoZWFkZXJzID0geyBBY2NlcHQ6ICdhcHBsaWNhdGlvbi9qc29u
JywgLi4uKG9wdGlvbnMuaGVhZGVycyB8fCB7fSkgfTsKICAgICAgICBpZiAob3B0aW9ucy5tZXRo
b2QgJiYgb3B0aW9ucy5tZXRob2QgIT09ICdHRVQnKSB7CiAgICAgICAgICBoZWFkZXJzWydYLVNC
LUFkbWluJ10gPSAnMSc7CiAgICAgICAgICBoZWFkZXJzWydDb250ZW50LVR5cGUnXSA9ICdhcHBs
aWNhdGlvbi9qc29uJzsKICAgICAgICB9CiAgICAgICAgY29uc3QgcmVzcCA9IGF3YWl0IGZldGNo
KGAvYWRtaW4vYXBpJHtwYXRofWAsIHsKICAgICAgICAgIGNhY2hlOiAnbm8tc3RvcmUnLAogICAg
ICAgICAgY3JlZGVudGlhbHM6ICdzYW1lLW9yaWdpbicsCiAgICAgICAgICAuLi5vcHRpb25zLAog
ICAgICAgICAgaGVhZGVycwogICAgICAgIH0pOwogICAgICAgIGxldCBkYXRhID0ge307CiAgICAg
ICAgdHJ5IHsgZGF0YSA9IGF3YWl0IHJlc3AuanNvbigpOyB9IGNhdGNoIChfKSB7fQogICAgICAg
IGlmICghcmVzcC5vaykgdGhyb3cgbmV3IEVycm9yKGRhdGEuZXJyb3IgfHwgYOivt+axguWksei0
pe+8iCR7cmVzcC5zdGF0dXN977yJYCk7CiAgICAgICAgcmV0dXJuIGRhdGE7CiAgICAgIH0KCiAg
ICAgIC8qIFJlbmRlciA2MC1zZWNvbmQgV2F2ZWZvcm0gU1ZHICovCiAgICAgIGZ1bmN0aW9uIGRy
YXdXYXZlKCkgewogICAgICAgIGNvbnN0IHN2ZyA9ICQoJyNtaW5pLXdhdmUnKTsKICAgICAgICBj
b25zdCB3ID0gNDgwLCBoID0gNTgsIHBhZFRvcCA9IDYsIHBhZEJvdCA9IDQ7CiAgICAgICAgY29u
c3QgcGVhayA9IE1hdGgubWF4KDEwMjQsIC4uLnN0YXRlLndhdmUpOwogICAgICAgIGNvbnN0IHB0
cyA9IHN0YXRlLndhdmUubWFwKCh2LCBpKSA9PiB7CiAgICAgICAgICBjb25zdCB4ID0gKGkgKiB3
IC8gKHN0YXRlLndhdmUubGVuZ3RoIC0gMSkpLnRvRml4ZWQoMSk7CiAgICAgICAgICBjb25zdCB5
ID0gKGggLSBwYWRCb3QgLSAoTWF0aC5tYXgoMCwgdikgLyBwZWFrKSAqIChoIC0gcGFkVG9wIC0g
cGFkQm90KSkudG9GaXhlZCgxKTsKICAgICAgICAgIHJldHVybiBbeCwgeV07CiAgICAgICAgfSk7
CiAgICAgICAgY29uc3QgZCA9IHB0cy5tYXAoKHAsIGkpID0+IGAke2kgPyAnTCcgOiAnTSd9JHtw
WzBdfSwke3BbMV19YCkuam9pbignICcpOwogICAgICAgIGNvbnN0IGFyZWEgPSBgJHtkfSBMJHt3
fSwke2h9IEwwLCR7aH0gWmA7CiAgICAgICAgc3ZnLmlubmVySFRNTCA9IGA8cGF0aCBkPSIke2Fy
ZWF9IiBmaWxsPSJ2YXIoLS1hY2NlbnQpIiBvcGFjaXR5PSIwLjEyIi8+PHBhdGggZD0iJHtkfSIg
ZmlsbD0ibm9uZSIgc3Ryb2tlPSJ2YXIoLS1hY2NlbnQpIiBzdHJva2Utd2lkdGg9IjIiIHN0cm9r
ZS1saW5lY2FwPSJyb3VuZCIgc3Ryb2tlLWxpbmVqb2luPSJyb3VuZCIvPmA7CiAgICAgICAgY29u
c3QgbWF4T2JzZXJ2ZWQgPSBNYXRoLm1heCguLi5zdGF0ZS53YXZlKTsKICAgICAgICAkKCcjd2F2
ZS1tZXRhJykudGV4dENvbnRlbnQgPSBg5YWo5L2T55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6h
IMK3IDYw56eS5bOw5YC8ICR7Zm9ybWF0U3BlZWQobWF4T2JzZXJ2ZWQpfWA7CiAgICAgIH0KCiAg
ICAgIC8qIDMwLWRheSBEYWlseSBUcmFmZmljIEhpc3RvcnkgU1ZHIEJhciBDaGFydCAoNjBzIHBv
bGxpbmcpICovCiAgICAgIGZ1bmN0aW9uIHN5bmNIaXN0b3J5VXNlck9wdGlvbnMoKSB7CiAgICAg
ICAgY29uc3Qgc2VsZWN0ID0gJCgnI2hpc3QtdXNlci1zZWxlY3QnKTsKICAgICAgICBjb25zdCBz
aWcgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiBgJHt1LnVzZXJuYW1lfToke3Uubm90ZSB8fCAnJ31g
KS5qb2luKCd8Jyk7CiAgICAgICAgaWYgKHNpZyA9PT0gc3RhdGUuaGlzdFVzZXJTaWcpIHJldHVy
bjsKICAgICAgICBzdGF0ZS5oaXN0VXNlclNpZyA9IHNpZzsKICAgICAgICBjb25zdCBwcmV2ID0g
c3RhdGUuaGlzdFVzZXI7CiAgICAgICAgY29uc3Qgc3RpbGxFeGlzdHMgPSAhcHJldiB8fCBzdGF0
ZS51c2Vycy5zb21lKHUgPT4gdS51c2VybmFtZSA9PT0gcHJldik7CiAgICAgICAgY29uc3QgbmV4
dFZhbCA9IHN0aWxsRXhpc3RzID8gcHJldiA6ICcnOwogICAgICAgIHNlbGVjdC5pbm5lckhUTUwg
PSAnPG9wdGlvbiB2YWx1ZT0iIj7lhajmnI3mgLvorqE8L29wdGlvbj4nICsgc3RhdGUudXNlcnMu
bWFwKHUgPT4gewogICAgICAgICAgY29uc3QgbGFiZWwgPSB1Lm5vdGUgPyBgJHt1LnVzZXJuYW1l
fe+8iCR7dS5ub3Rlfe+8iWAgOiB1LnVzZXJuYW1lOwogICAgICAgICAgcmV0dXJuIGA8b3B0aW9u
IHZhbHVlPSIke2VzY2FwZUh0bWwodS51c2VybmFtZSl9Ij4ke2VzY2FwZUh0bWwobGFiZWwpfTwv
b3B0aW9uPmA7CiAgICAgICAgfSkuam9pbignJyk7CiAgICAgICAgc3RhdGUuaGlzdFVzZXIgPSBu
ZXh0VmFsOwogICAgICAgIHNlbGVjdC52YWx1ZSA9IG5leHRWYWw7CiAgICAgICAgaWYgKCFzdGls
bEV4aXN0cykgbG9hZEhpc3RvcnkoKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVySGlz
dG9yeUNoYXJ0KGRhdGEpIHsKICAgICAgICBjb25zdCBzZXJpZXMgPSBBcnJheS5pc0FycmF5KGRh
dGEuc2VyaWVzKSA/IGRhdGEuc2VyaWVzIDogW107CiAgICAgICAgc3RhdGUuaGlzdFNlcmllcyA9
IHNlcmllczsKICAgICAgICAkKCcjaGlzdC10b3RhbC1iYWRnZScpLnRleHRDb250ZW50ID0gYOWQ
iOiuoSAke2Zvcm1hdEJ5dGVzKGRhdGEudG90YWxfdXNlZF9ieXRlcyB8fCAwKX1gOwogICAgICAg
IGNvbnN0IHN2ZyA9ICQoJyNoaXN0LXN2ZycpOwogICAgICAgIGNvbnN0IHRpcCA9ICQoJyNoaXN0
LXRvb2x0aXAnKTsKICAgICAgICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgnc2hvdycpOwoKICAgICAg
ICBjb25zdCB3ID0gNDgwLCBoID0gMTEyLCBwYWRMID0gNDYsIHBhZFIgPSA2LCBwYWRUID0gMTAs
IHBhZEIgPSAxODsKICAgICAgICBjb25zdCBwbG90VyA9IHcgLSBwYWRMIC0gcGFkUjsKICAgICAg
ICBjb25zdCBwbG90SCA9IGggLSBwYWRUIC0gcGFkQjsKICAgICAgICBjb25zdCBiYXNlWSA9IHBh
ZFQgKyBwbG90SDsKCiAgICAgICAgaWYgKCFzZXJpZXMubGVuZ3RoKSB7CiAgICAgICAgICBzdmcu
aW5uZXJIVE1MID0gYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHtiYXNlWX0iIHgyPSIke3cgLSBw
YWRSfSIgeTI9IiR7YmFzZVl9IiBzdHJva2U9InZhcigtLWxpbmUpIiBzdHJva2Utd2lkdGg9IjEi
Lz4KICAgICAgICAgICAgPHRleHQgeD0iJHtwYWRMICsgcGxvdFcgLyAyfSIgeT0iJHtwYWRUICsg
cGxvdEggLyAyfSIgdGV4dC1hbmNob3I9Im1pZGRsZSIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250
LXNpemU9IjExIj7ov5EgMzAg5aSp5pqC5peg5rWB6YeP6K6w5b2VPC90ZXh0PmA7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjb25zdCBtYXhWYWwgPSBNYXRoLm1heCgwLCAu
Li5zZXJpZXMubWFwKGQgPT4gTnVtYmVyKGQudXNlZF9ieXRlcyB8fCAwKSkpOwogICAgICAgIGNv
bnN0IGFsbFplcm8gPSBtYXhWYWwgPD0gMDsKICAgICAgICBjb25zdCBuID0gc2VyaWVzLmxlbmd0
aDsKICAgICAgICBjb25zdCBzbG90ID0gcGxvdFcgLyBuOwogICAgICAgIGNvbnN0IGJhclcgPSBN
YXRoLm1heCg1LCBNYXRoLm1pbigxMCwgc2xvdCAtIDQpKTsKCiAgICAgICAgY29uc3QgZ3VpZGVz
ID0gWwogICAgICAgICAgYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHtwYWRUfSIgeDI9IiR7dyAt
IHBhZFJ9IiB5Mj0iJHtwYWRUfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLWRhc2hhcnJh
eT0iMyAzIiBzdHJva2Utd2lkdGg9IjEiLz5gLAogICAgICAgICAgYDxsaW5lIHgxPSIke3BhZEx9
IiB5MT0iJHtwYWRUICsgcGxvdEggLyAyfSIgeDI9IiR7dyAtIHBhZFJ9IiB5Mj0iJHtwYWRUICsg
cGxvdEggLyAyfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLWRhc2hhcnJheT0iMyAzIiBz
dHJva2Utd2lkdGg9IjEiLz5gLAogICAgICAgICAgYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHti
YXNlWX0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7YmFzZVl9IiBzdHJva2U9InZhcigtLWxpbmUp
IiBzdHJva2Utd2lkdGg9IjEiLz5gCiAgICAgICAgXTsKCiAgICAgICAgY29uc3QgeUxhYmVscyA9
IGFsbFplcm8KICAgICAgICAgID8gYDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke2Jhc2VZICsg
M30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+
MCBCPC90ZXh0PmAKICAgICAgICAgIDogYDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke3BhZFQg
KyA0fSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEw
Ij4ke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMobWF4VmFsKSl9PC90ZXh0PgogICAgICAgICAgICAg
PHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7cGFkVCArIHBsb3RIIC8gMiArIDN9IiB0ZXh0LWFu
Y2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPiR7ZXNjYXBlSHRt
bChmb3JtYXRCeXRlcyhtYXhWYWwgLyAyKSl9PC90ZXh0PgogICAgICAgICAgICAgPHRleHQgeD0i
JHtwYWRMIC0gNX0iIHk9IiR7YmFzZVkgKyAzfSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFy
KC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4wPC90ZXh0PmA7CgogICAgICAgIGNvbnN0IHhJbmRp
Y2VzID0gQXJyYXkuZnJvbShuZXcgU2V0KFswLCBNYXRoLmZsb29yKChuIC0gMSkgLyAyKSwgbiAt
IDFdKSk7CiAgICAgICAgY29uc3QgeExhYmVscyA9IHhJbmRpY2VzLm1hcChpZHggPT4gewogICAg
ICAgICAgY29uc3QgY3ggPSBwYWRMICsgaWR4ICogc2xvdCArIHNsb3QgLyAyOwogICAgICAgICAg
Y29uc3QgYW5jaG9yID0gaWR4ID09PSAwID8gJ3N0YXJ0JyA6IGlkeCA9PT0gbiAtIDEgPyAnZW5k
JyA6ICdtaWRkbGUnOwogICAgICAgICAgY29uc3QgeFBvcyA9IGlkeCA9PT0gMCA/IHBhZEwgOiBp
ZHggPT09IG4gLSAxID8gKHcgLSBwYWRSKSA6IGN4OwogICAgICAgICAgY29uc3QgbGFiZWwgPSBT
dHJpbmcoc2VyaWVzW2lkeF0uZGF5IHx8ICcnKS5zbGljZSg1KTsKICAgICAgICAgIHJldHVybiBg
PHRleHQgeD0iJHt4UG9zLnRvRml4ZWQoMSl9IiB5PSIke2ggLSAzfSIgdGV4dC1hbmNob3I9IiR7
YW5jaG9yfSIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwo
bGFiZWwpfTwvdGV4dD5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBiYXJz
ID0gc2VyaWVzLm1hcCgoaXRlbSwgaSkgPT4gewogICAgICAgICAgY29uc3QgdmFsID0gTnVtYmVy
KGl0ZW0udXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICAgIGNvbnN0IHggPSBwYWRMICsgaSAqIHNs
b3QgKyAoc2xvdCAtIGJhclcpIC8gMjsKICAgICAgICAgIGNvbnN0IGJoID0gYWxsWmVybyA/IDIg
OiAodmFsID4gMCA/IE1hdGgubWF4KDMsICh2YWwgLyBtYXhWYWwpICogKHBsb3RIIC0gMikpIDog
Mik7CiAgICAgICAgICBjb25zdCB5ID0gYmFzZVkgLSBiaDsKICAgICAgICAgIGNvbnN0IGlzWmVy
byA9IHZhbCA8PSAwOwogICAgICAgICAgY29uc3QgcnggPSBpc1plcm8gPyAxIDogMi41OwogICAg
ICAgICAgcmV0dXJuIGA8cmVjdCBjbGFzcz0iaGlzdC1iYXIke2lzWmVybyA/ICcgemVybycgOiAn
J30iIGRhdGEtaGlzdC1iYXI9IiR7aX0iIHg9IiR7eC50b0ZpeGVkKDEpfSIgeT0iJHt5LnRvRml4
ZWQoMSl9IiB3aWR0aD0iJHtiYXJXLnRvRml4ZWQoMSl9IiBoZWlnaHQ9IiR7YmgudG9GaXhlZCgx
KX0iIHJ4PSIke3J4fSIvPgogICAgICAgICAgICA8cmVjdCBjbGFzcz0iaGlzdC1oaXQiIGRhdGEt
aGlzdC1pZHg9IiR7aX0iIHg9IiR7KHBhZEwgKyBpICogc2xvdCkudG9GaXhlZCgxKX0iIHk9IiR7
cGFkVH0iIHdpZHRoPSIke3Nsb3QudG9GaXhlZCgxKX0iIGhlaWdodD0iJHtwbG90SH0iLz5gOwog
ICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBlbXB0eUhpbnQgPSBhbGxaZXJvCiAg
ICAgICAgICA/IGA8dGV4dCB4PSIke3BhZEwgKyBwbG90VyAvIDJ9IiB5PSIke3BhZFQgKyBwbG90
SCAvIDIgLSAyfSIgdGV4dC1hbmNob3I9Im1pZGRsZSIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250
LXNpemU9IjExIj7ov5EgMzAg5aSp5pqC5peg5rWB6YeP6K6w5b2VPC90ZXh0PmAKICAgICAgICAg
IDogJyc7CgogICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgJHtndWlkZXMuam9pbignJyl9JHt5TGFi
ZWxzfSR7eExhYmVsc30ke2JhcnN9JHtlbXB0eUhpbnR9YDsKICAgICAgfQoKICAgICAgbGV0IGhp
c3RSZXFTZXEgPSAwOwogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkSGlzdG9yeShmb3JjZSA9IGZh
bHNlKSB7CiAgICAgICAgaWYgKHN0YXRlLmhpc3RMb2FkaW5nICYmICFmb3JjZSkgcmV0dXJuOwog
ICAgICAgIGNvbnN0IHNlcSA9ICsraGlzdFJlcVNlcTsKICAgICAgICBzdGF0ZS5oaXN0TG9hZGlu
ZyA9IHRydWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IHEgPSBzdGF0ZS5oaXN0VXNl
ciA/IGAmdXNlcm5hbWU9JHtlbmNvZGVVUklDb21wb25lbnQoc3RhdGUuaGlzdFVzZXIpfWAgOiAn
JzsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KGAvaGlzdG9yeT9kYXlzPTMw
JHtxfWApOwogICAgICAgICAgaWYgKHNlcSA9PT0gaGlzdFJlcVNlcSkgcmVuZGVySGlzdG9yeUNo
YXJ0KGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAgIGlmIChzZXEgPT09IGhp
c3RSZXFTZXEpICQoJyNoaXN0LXRvdGFsLWJhZGdlJykudGV4dENvbnRlbnQgPSAn5Yqg6L295aSx
6LSlJzsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgaWYgKHNlcSA9PT0gaGlzdFJlcVNl
cSkgc3RhdGUuaGlzdExvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgICQo
JyNoaXN0LXVzZXItc2VsZWN0JykuYWRkRXZlbnRMaXN0ZW5lcignY2hhbmdlJywgZSA9PiB7CiAg
ICAgICAgc3RhdGUuaGlzdFVzZXIgPSBlLnRhcmdldC52YWx1ZTsKICAgICAgICBsb2FkSGlzdG9y
eSh0cnVlKTsKICAgICAgfSk7CgogICAgICAkKCcjaGlzdC1zdmcnKS5hZGRFdmVudExpc3RlbmVy
KCdtb3VzZW1vdmUnLCBlID0+IHsKICAgICAgICBjb25zdCBoaXQgPSBlLnRhcmdldC5jbG9zZXN0
KCdbZGF0YS1oaXN0LWlkeF0nKTsKICAgICAgICBjb25zdCB0aXAgPSAkKCcjaGlzdC10b29sdGlw
Jyk7CiAgICAgICAgaWYgKCFoaXQpIHsKICAgICAgICAgIHRpcC5jbGFzc0xpc3QucmVtb3ZlKCdz
aG93Jyk7CiAgICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3RpdmUnKS5mb3JFYWNo
KGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAgICAgICByZXR1cm47CiAg
ICAgICAgfQogICAgICAgIGNvbnN0IGlkeCA9IE51bWJlcihoaXQuZGF0YXNldC5oaXN0SWR4KTsK
ICAgICAgICBjb25zdCBpdGVtID0gc3RhdGUuaGlzdFNlcmllc1tpZHhdOwogICAgICAgIGlmICgh
aXRlbSkgcmV0dXJuOwogICAgICAgICQkKCcjaGlzdC1zdmcgLmhpc3QtYmFyLmFjdGl2ZScpLmZv
ckVhY2goYiA9PiBiLmNsYXNzTGlzdC5yZW1vdmUoJ2FjdGl2ZScpKTsKICAgICAgICBjb25zdCBi
YXIgPSAkKGAjaGlzdC1zdmcgW2RhdGEtaGlzdC1iYXI9IiR7aWR4fSJdYCk7CiAgICAgICAgaWYg
KGJhcikgYmFyLmNsYXNzTGlzdC5hZGQoJ2FjdGl2ZScpOwogICAgICAgIHRpcC5pbm5lckhUTUwg
PSBgPGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NzAwO21hcmdpbi1ib3R0b206MnB4Ij4ke2VzY2Fw
ZUh0bWwoaXRlbS5kYXkpfTwvZGl2PgogICAgICAgICAgPGRpdj7mgLvorqHvvJoke2VzY2FwZUh0
bWwoZm9ybWF0Qnl0ZXMoaXRlbS51c2VkX2J5dGVzKSl9PC9kaXY+CiAgICAgICAgICA8ZGl2PuS4
iuS8oO+8miR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhpdGVtLnVwbG9hZF9ieXRlcykpfSDCtyDk
uIvovb3vvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS5kb3dubG9hZF9ieXRlcykpfTwv
ZGl2PmA7CiAgICAgICAgdGlwLmNsYXNzTGlzdC5hZGQoJ3Nob3cnKTsKICAgICAgICBjb25zdCB3
cmFwUmVjdCA9ICQoJyNoaXN0LXdyYXAnKS5nZXRCb3VuZGluZ0NsaWVudFJlY3QoKTsKICAgICAg
ICBjb25zdCB0aXBXID0gdGlwLm9mZnNldFdpZHRoIHx8IDE2MDsKICAgICAgICBjb25zdCByYXRp
byA9IChpZHggKyAwLjUpIC8gTWF0aC5tYXgoMSwgc3RhdGUuaGlzdFNlcmllcy5sZW5ndGgpOwog
ICAgICAgIGNvbnN0IGFwcHJveFggPSA0NiArIHJhdGlvICogKHdyYXBSZWN0LndpZHRoIC0gNTIp
OwogICAgICAgIGNvbnN0IGxlZnQgPSByYXRpbyA+IDAuNTUKICAgICAgICAgID8gTWF0aC5tYXgo
NCwgYXBwcm94WCAtIHRpcFcgLSAxMCkKICAgICAgICAgIDogTWF0aC5tYXgoNCwgTWF0aC5taW4o
d3JhcFJlY3Qud2lkdGggLSB0aXBXIC0gNCwgYXBwcm94WCArIDEwKSk7CiAgICAgICAgdGlwLnN0
eWxlLmxlZnQgPSBgJHtNYXRoLnJvdW5kKGxlZnQpfXB4YDsKICAgICAgfSk7CgogICAgICAkKCcj
aGlzdC1zdmcnKS5hZGRFdmVudExpc3RlbmVyKCdtb3VzZWxlYXZlJywgKCkgPT4gewogICAgICAg
ICQoJyNoaXN0LXRvb2x0aXAnKS5jbGFzc0xpc3QucmVtb3ZlKCdzaG93Jyk7CiAgICAgICAgJCQo
JyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJl
bW92ZSgnYWN0aXZlJykpOwogICAgICB9KTsKCiAgICAgIGRyYXdXYXZlKCk7CgogICAgICAvKiBV
cGRhdGUgZHluYW1pYyBtZXRyaWNzIGluc2lkZSBleGlzdGluZyBjYXJkL3JvdyAqLwogICAgICBm
dW5jdGlvbiB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25zdCBl
bCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCdbZGF0YS1maWVsZD0ibmV0LWJhZGdlIl0nKTsK
ICAgICAgICBpZiAoIWVsKSByZXR1cm47CiAgICAgICAgY29uc3Qgc3RhY2sgPSB1c2VyLmFjY2Vz
c19zdGFjayB8fCAnaWRsZSc7CiAgICAgICAgY29uc3QgbGFzdCA9IHVzZXIubGFzdF9hY2Nlc3Nf
c3RhY2sgfHwgJyc7CiAgICAgICAgY29uc3Qga2V5ID0gYCR7c3RhY2t9OiR7bGFzdH1gOwogICAg
ICAgIGlmIChlbC5kYXRhc2V0Lm5ldEtleSA9PT0ga2V5KSByZXR1cm47CiAgICAgICAgZWwuZGF0
YXNldC5uZXRLZXkgPSBrZXk7CiAgICAgICAgaWYgKHN0YWNrID09PSAnaXB2NicpIHsKICAgICAg
ICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY2JzsKICAgICAgICAgIGVsLnRleHRD
b250ZW50ID0gJ0lQdjYnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN6YCa6L+HIElQdjYg
5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnaXB2NCcpIHsKICAgICAgICAg
IGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY0JzsKICAgICAgICAgIGVsLnRleHRDb250
ZW50ID0gJ0lQdjQnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN6YCa6L+HIElQdjQg5o6l
5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnZHVhbCcpIHsKICAgICAgICAgIGVs
LmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LWR1YWwnOwogICAgICAgICAgZWwudGV4dENvbnRl
bnQgPSAn5Y+M5qCIIHY0K3Y2JzsKICAgICAgICAgIGVsLnRpdGxlID0gJ+W9k+WJjeWQjOaXtuWt
mOWcqCBJUHY0IOS4jiBJUHY2IOa1gemHjyc7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGNv
bnN0IGxhc3RNYXAgPSB7IGlwdjY6ICdJUHY2JywgaXB2NDogJ0lQdjQnLCBkdWFsOiAn5Y+M5qCI
JyB9OwogICAgICAgICAgZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRnZSBuZXQtaWRsZSc7CiAgICAg
ICAgICBlbC50ZXh0Q29udGVudCA9ICfnqbrpl7InOwogICAgICAgICAgZWwudGl0bGUgPSBg6LaF
6L+HIDYwIOenkuaXoOa1gemHjyDCtyDkuIrmrKHmjqXlhaXvvJoke2xhc3RNYXBbbGFzdF0gfHwg
J+aaguaXoOiusOW9lSd9YDsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGZpbGxV
c2VyTm9kZShjb250YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25zdCBxID0gcXVvdGFQYXJ0cyh1
c2VyKTsKICAgICAgICBjb25zdCBzZXRUeHQgPSAoZmllbGQsIHZhbCkgPT4gewogICAgICAgICAg
Y29uc3QgZWwgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcihgW2RhdGEtZmllbGQ9IiR7ZmllbGR9
Il1gKTsKICAgICAgICAgIGlmIChlbCkgZWwudGV4dENvbnRlbnQgPSB2YWw7CiAgICAgICAgfTsK
ICAgICAgICB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIpOwogICAgICAgIHNldFR4dCgn
c3BlZWQnLCBmb3JtYXRTcGVlZCh1c2VyLnNwZWVkX2JwcykpOwogICAgICAgIHNldFR4dCgndXBs
b2FkJywgZm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ2Rv
d25sb2FkJywgZm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcykpOwogICAgICAgIHNldFR4
dCgndXBkb3duJywgYCR7Zm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMpfSAvICR7Zm9ybWF0
Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcyl9YCk7CiAgICAgICAgc2V0VHh0KCd1c2VkJywgZm9y
bWF0Qnl0ZXModXNlci51c2VkX2J5dGVzKSk7CiAgICAgICAgc2V0VHh0KCdxdW90YS1sZWZ0Jywg
dXNlci51c2VzX3NlcnZlcl9xdW90YQogICAgICAgICAgPyBg5YWx5Lqr5rGg5bey55SoICR7Zm9y
bWF0Qnl0ZXMocS51c2VkKX1gCiAgICAgICAgICA6IGDmnKzmnIjlt7LnlKggJHtmb3JtYXRCeXRl
cyhxLnVzZWQpfWApOwogICAgICAgIHNldFR4dCgncXVvdGEtcmlnaHQnLCB1c2VyLnVzZXNfc2Vy
dmVyX3F1b3RhCiAgICAgICAgICA/IGDlhbHkuqsgJHtmb3JtYXRCeXRlcyhxLnRvdGFsKX0gwrcg
5Ymp5L2ZICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YAogICAg
ICAgICAgOiBg6ZmQ6aKdICR7Zm9ybWF0Qnl0ZXMocS50b3RhbCl9IMK3IOWJqeS9mSAke2Zvcm1h
dEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWApOwogICAgICAgIHNldFR4dCgn
dC1xdW90YS11c2VkJywgZm9ybWF0Qnl0ZXMocS51c2VkKSk7CiAgICAgICAgc2V0VHh0KCd0LXF1
b3RhLXRvdGFsJywgZm9ybWF0Qnl0ZXMocS50b3RhbCkpOwogICAgICAgIHNldFR4dCgndC1xdW90
YS1zdWInLCBgJHt1c2VyLnVzZXNfc2VydmVyX3F1b3RhID8gJ+WFseS6q+acjeWKoeWZqOaciOa1
gemHjycgOiAn5Liq5Lq66ZmQ6aKdJ30gwrcg5Y+v55SoICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNw
bGF5X3JlbWFpbmluZ19ieXRlcyl9YCk7CiAgICAgICAgY29uc3QgYmFyID0gY29udGFpbmVyLnF1
ZXJ5U2VsZWN0b3IoJ1tkYXRhLWZpZWxkPSJiYXIiXScpOwogICAgICAgIGlmIChiYXIpIHsKICAg
ICAgICAgIGJhci5zdHlsZS53aWR0aCA9IGAke3EucGN0LnRvRml4ZWQoMil9JWA7CiAgICAgICAg
ICBiYXIuY2xhc3NOYW1lID0gYGJhciR7cS5sZXZlbCA/ICcgJyArIHEubGV2ZWwgOiAnJ31gOwog
ICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyVXNlcnMoKSB7CiAgICAgICAg
Y29uc3QgYWxsVXNlcnMgPSBzdGF0ZS51c2VyczsKICAgICAgICBjb25zdCBhZG1pblVzZXIgPSBh
bGxVc2Vycy5maW5kKHUgPT4gdS5pc19hZG1pbik7CiAgICAgICAgaWYgKGFkbWluVXNlcikgewog
ICAgICAgICAgY29uc3QgaW5pdGlhbCA9IGVzY2FwZUh0bWwoKGFkbWluVXNlci51c2VybmFtZSB8
fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAgY29uc3QgdW5hbWUg
PSBlc2NhcGVIdG1sKGFkbWluVXNlci51c2VybmFtZSk7CiAgICAgICAgICBjb25zdCBhZG1pblRp
dGxlID0gYWRtaW5Vc2VyLm5vdGUgfHwgJ+euoeeQhuWRmCc7CiAgICAgICAgICBjb25zdCBwcmlt
YXJ5VGl0bGUgPSBlc2NhcGVIdG1sKGFkbWluVGl0bGUpOwogICAgICAgICAgY29uc3Qgc2Vjb25k
YXJ5TGluZSA9IGAke3VuYW1lfSDCtyAke2VzY2FwZUh0bWwocG9ydHNUZXh0KGFkbWluVXNlcikp
fWA7CiAgICAgICAgICBhZG1pblpvbmUuc3R5bGUuZGlzcGxheSA9ICdibG9jayc7CiAgICAgICAg
ICBhZG1pblpvbmUuaW5uZXJIVE1MID0gYDxhcnRpY2xlIGNsYXNzPSJhZG1pbi1jYXJkIiBkYXRh
LWFkbWluLXVzZXI9IiR7dW5hbWV9Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tY2Fy
ZC1oZWFkIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1jYXJkLXRpdGxlIj48c3Bh
bj7nrqHnkIblkZjpnaLmnb88L3NwYW4+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
dS1iYWRnZXMiPgogICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9Im5ldC1iYWRnZSBuZXQtaWRs
ZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdlIj7nqbrpl7I8L3NwYW4+CiAgICAgICAgICAgICAgICA8
c3BhbiBjbGFzcz0iYmFkZ2UgcHJpby1hZG1pbiIgdGl0bGU9IuacgOmrmOS8mOWFiOe6p++8iHBy
aW8gMO+8iSI+8J+RkTwvc3Bhbj4KICAgICAgICAgICAgICAgICR7bW9kZUJhZGdlSHRtbChhZG1p
blVzZXIpfQogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPGRpdiBjbGFzcz0iYWRtaW4tY2FyZC1tYWluIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJ1LWlkIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciBhZG0iPiR7aW5pdGlh
bH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1uYW1lLXJvdyI+CiAgICAgICAgICAgICAgICAgICAg
PHNwYW4gY2xhc3M9InUtbmFtZSI+JHtwcmltYXJ5VGl0bGV9PC9zcGFuPgogICAgICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1wb3J0cyI+JHtzZWNv
bmRhcnlMaW5lfTwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tbWV0cmljcyI+CiAgICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1zdGF0cyI+CiAgICAgICAgICAgICAgICAgIDxkaXY+PHNw
YW4+5a6e5pe26YCf5bqmPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0ic3BlZWQiPuKAlDwvc3Ry
b25nPjwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4iuS8oDwvc3Bhbj48c3Ry
b25nIGRhdGEtZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAg
ICAgIDxkaXY+PHNwYW4+5LiL6L29PC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0iZG93bmxvYWQi
PuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuacrOaciOW3
sueUqDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwvc3Ryb25nPjwvZGl2Pgog
ICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIiBzdHlsZT0iZm9udC1zaXplOjExcHgiPgogICAgICAg
ICAgICAgICAgICAgIDxzcGFuIGRhdGEtZmllbGQ9InF1b3RhLWxlZnQiPjwvc3Bhbj4KICAgICAg
ICAgICAgICAgICAgICA8c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1yaWdodCI+PC9zcGFuPgogICAg
ICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idHJhY2si
IHN0eWxlPSJtYXJnaW46NHB4IDAgMDtoZWlnaHQ6NXB4Ij48ZGl2IGNsYXNzPSJiYXIiIGRhdGEt
ZmllbGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImFk
bWluLWFjdGlvbnMiPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBl
PSJidXR0b24iIGRhdGEtYWN0aW9uPSJjb3B5IiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7lpI3liLbo
rqLpmIU8L2J1dHRvbj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBwcmlt
YXJ5IiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJtYW5hZ2UiIGRhdGEtdXNlcj0iJHt1bmFt
ZX0iPueuoeeQhuWRmOiuvue9rjwvYnV0dG9uPgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgIDwvYXJ0aWNsZT5gOwogICAgICAgIH0gZWxzZSB7CiAgICAg
ICAgICBhZG1pblpvbmUuc3R5bGUuZGlzcGxheSA9ICdub25lJzsKICAgICAgICAgIGFkbWluWm9u
ZS5pbm5lckhUTUwgPSAnJzsKICAgICAgICB9CgogICAgICAgIGNvbnN0IG5vcm1hbFVzZXJzID0g
YWxsVXNlcnMKICAgICAgICAgIC5maWx0ZXIodSA9PiAhdS5pc19hZG1pbikKICAgICAgICAgIC5t
YXAoKHUsIGlkeCkgPT4gKHsgdSwgaWR4IH0pKQogICAgICAgICAgLnNvcnQoKGEsIGIpID0+IHsK
ICAgICAgICAgICAgY29uc3QgcGEgPSBhLnUucHJpb3JpdHkgPT09ICd2aXAnID8gMCA6IDE7CiAg
ICAgICAgICAgIGNvbnN0IHBiID0gYi51LnByaW9yaXR5ID09PSAndmlwJyA/IDAgOiAxOwogICAg
ICAgICAgICByZXR1cm4gcGEgIT09IHBiID8gcGEgLSBwYiA6IGEuaWR4IC0gYi5pZHg7CiAgICAg
ICAgICB9KQogICAgICAgICAgLm1hcCh4ID0+IHgudSk7CgogICAgICAgIGNvbnN0IGZpbHRlcmVk
ID0gc3RhdGUucHJpb3JpdHlGaWx0ZXIgPT09ICdhbGwnCiAgICAgICAgICA/IG5vcm1hbFVzZXJz
CiAgICAgICAgICA6IG5vcm1hbFVzZXJzLmZpbHRlcih1ID0+ICh1LnByaW9yaXR5ID09PSAndmlw
JyA/ICd2aXAnIDogJ3N0YW5kYXJkJykgPT09IHN0YXRlLnByaW9yaXR5RmlsdGVyKTsKCiAgICAg
ICAgJCgnI3VzZXJzLXRpdGxlJykudGV4dENvbnRlbnQgPSAn55So5oi36Z2i5p2/JzsKCiAgICAg
ICAgaWYgKCFub3JtYWxVc2Vycy5sZW5ndGgpIHsKICAgICAgICAgIGNhcmRzQm94LmlubmVySFRN
TCA9ICc8ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuaa
guaXoOaZrumAmueUqOaIt++8jOeCueWHu+WPs+S4iuinkuOAjO+8iyDmlrDlu7rnlKjmiLfjgI3l
vIDlp4vmt7vliqA8L2Rpdj4nOwogICAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9ICc8dHI+
PHRkIGNvbHNwYW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRl
ZCk7cGFkZGluZzo0MHB4Ij7mmoLml6Dmma7pgJrnlKjmiLc8L3RkPjwvdHI+JzsKICAgICAgICAg
IHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKCFmaWx0ZXJlZC5sZW5ndGgpIHsKICAgICAg
ICAgIGNhcmRzQm94LmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxlPSJn
cmlkLWNvbHVtbjoxIC8gLTEiPuW9k+WJjeS8mOWFiOe6p+etm+mAieadoeS7tuS4i+aaguaXoOeU
qOaItzwvZGl2Pic7CiAgICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gJzx0cj48dGQgY29s
c3Bhbj0iOSIgc3R5bGU9InRleHQtYWxpZ246Y2VudGVyO2NvbG9yOnZhcigtLW11dGVkKTtwYWRk
aW5nOjQwcHgiPuW9k+WJjeS8mOWFiOe6p+etm+mAieadoeS7tuS4i+aaguaXoOeUqOaItzwvdGQ+
PC90cj4nOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY2FyZHNCb3guaW5u
ZXJIVE1MID0gZmlsdGVyZWQubWFwKHUgPT4gewogICAgICAgICAgY29uc3QgaW5pdGlhbCA9IGVz
Y2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKTsK
ICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNjYXBlSHRtbCh1LnVzZXJuYW1lKTsKICAgICAgICAg
IGNvbnN0IGhhc05vdGUgPSBCb29sZWFuKHUubm90ZSk7CiAgICAgICAgICBjb25zdCBwcmltYXJ5
VGl0bGUgPSBoYXNOb3RlID8gZXNjYXBlSHRtbCh1Lm5vdGUpIDogdW5hbWU7CiAgICAgICAgICBj
b25zdCBzZWNvbmRhcnlMaW5lID0gaGFzTm90ZQogICAgICAgICAgICA/IGAke3VuYW1lfSDCtyAk
e2VzY2FwZUh0bWwocG9ydHNUZXh0KHUpKX1gCiAgICAgICAgICAgIDogZXNjYXBlSHRtbChwb3J0
c1RleHQodSkpOwogICAgICAgICAgcmV0dXJuIGA8YXJ0aWNsZSBjbGFzcz0idS1jYXJkJHt1LmVu
YWJsZWQgPyAnJyA6ICcgaXMtZGlzYWJsZWQnfSIgZGF0YS1jYXJkLXVzZXI9IiR7dW5hbWV9Ij4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0idS10b3AiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InUtaWQiPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyIj4ke2luaXRpYWx9PC9k
aXY+CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InUtbmFtZS1yb3ciPgogICAgICAgICAgICAgICAgICAgIDxzcGFu
IGNsYXNzPSJ1LW5hbWUiPiR7cHJpbWFyeVRpdGxlfTwvc3Bhbj4KICAgICAgICAgICAgICAgICAg
PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtcG9ydHMiPiR7c2Vjb25kYXJ5
TGluZX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtYmFkZ2VzIj4KICAgICAgICAgICAgICAgIDxzcGFu
IGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66Zey
PC9zcGFuPgogICAgICAgICAgICAgICAgJHtwcmlvcml0eUJhZGdlSHRtbCh1KX0KICAgICAgICAg
ICAgICAgICR7c3RhdHVzQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHttb2RlQmFkZ2VI
dG1sKHUpfQogICAgICAgICAgICAgICAgJHtzcGVlZEJhZGdlSHRtbCh1KX0KICAgICAgICAgICAg
ICAgICR7aXBCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke2V4cGlyeUJhZGdlSHRtbCh1
KX0KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8
ZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICAgICAg
PHNwYW4gZGF0YS1maWVsZD0icXVvdGEtbGVmdCI+PC9zcGFuPgogICAgICAgICAgICAgICAgPHNw
YW4gZGF0YS1maWVsZD0icXVvdGEtcmlnaHQiPjwvc3Bhbj4KICAgICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo2cHggMCAwIj48
ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmllbGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48
L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXN0YXRz
Ij4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuWunuaXtumAn+W6pjwvc3Bhbj48c3Ryb25nIGRh
dGEtZmllbGQ9InNwZWVkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2Pjxz
cGFuPuS4iuS8oDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJvbmc+
PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuIvovb08L3NwYW4+PHN0cm9uZyBkYXRh
LWZpZWxkPSJkb3dubG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48
c3Bhbj7kuKrkurrlt7LnlKg8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8L3N0
cm9uZz48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1
LWZvb3QiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9u
IiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i6ZiFPC9i
dXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9
ImJ1dHRvbiIgZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CG
PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9hcnRpY2xlPmA7CiAgICAg
ICAgfSkuam9pbignJyk7CgogICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSBmaWx0ZXJlZC5t
YXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgodS51c2VybmFt
ZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAgY29uc3QgdW5h
bWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgY29uc3QgaGFzTm90ZSA9IEJv
b2xlYW4odS5ub3RlKTsKICAgICAgICAgIGNvbnN0IHByaW1hcnlUaXRsZSA9IGhhc05vdGUgPyBl
c2NhcGVIdG1sKHUubm90ZSkgOiB1bmFtZTsKICAgICAgICAgIGNvbnN0IHNlY29uZGFyeUxpbmUg
PSBoYXNOb3RlCiAgICAgICAgICAgID8gYCR7dW5hbWV9IMK3ICR7ZXNjYXBlSHRtbChwb3J0c1Rl
eHQodSkpfWAKICAgICAgICAgICAgOiBlc2NhcGVIdG1sKHBvcnRzVGV4dCh1KSk7CiAgICAgICAg
ICByZXR1cm4gYDx0ciBkYXRhLXJvdy11c2VyPSIke3VuYW1lfSI+CiAgICAgICAgICAgIDx0ZD4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXVzZXIiPgogICAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0iYXZhdGFyIj4ke2luaXRpYWx9PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2PgogICAg
ICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJmb250LXdlaWdodDo2NTAiPiR7cHJpbWFyeVRpdGxl
fTwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQt
c2l6ZToxMXB4Ij4ke3NlY29uZGFyeUxpbmV9PC9kaXY+CiAgICAgICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAgICAgPHRkPiR7
c3RhdHVzQmFkZ2VIdG1sKHUpfTwvdGQ+CiAgICAgICAgICAgIDx0ZD48c3BhbiBjbGFzcz0ibmV0
LWJhZGdlIG5ldC1pZGxlIiBkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiPuepuumXsjwvc3Bhbj48L3Rk
PgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1tZXRhLWNvbCI+
CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2FwOjVweDtmbGV4LXdy
YXA6d3JhcCI+JHtwcmlvcml0eUJhZGdlSHRtbCh1KX0ke21vZGVCYWRnZUh0bWwodSl9JHtzcGVl
ZEJhZGdlSHRtbCh1KX0ke2lwQmFkZ2VIdG1sKHUpfSR7ZXhwaXJ5QmFkZ2VIdG1sKHUpfTwvZGl2
PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQg
ZGF0YS1maWVsZD0ic3BlZWQiPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJ1
cGRvd24iPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8L3Rk
PgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1xdW90YSI+CiAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXF1b3RhLXRvcCI+PHNwYW4gZGF0YS1maWVsZD0i
dC1xdW90YS11c2VkIj7igJQ8L3NwYW4+PHNwYW4gZGF0YS1maWVsZD0idC1xdW90YS10b3RhbCI+
4oCUPC9zcGFuPjwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idHJhY2siIHN0eWxl
PSJtYXJnaW46NXB4IDAgNHB4Ij48ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmllbGQ9ImJhciIgc3R5
bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYt
c3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiIGRhdGEtZmllbGQ9InQtcXVvdGEtc3ViIj7igJQ8
L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAgICAg
PHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtYWN0aW9ucyI+CiAgICAgICAgICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249ImNvcHki
IGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWItuiuoumYhTwvYnV0dG9uPgogICAgICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rp
b249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CGPC9idXR0b24+CiAgICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICA8L3RyPmA7CiAgICAgICAg
fSkuam9pbignJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlcihkYXRhKSB7CiAgICAg
ICAgc3RhdGUudXNlcnMgPSBkYXRhLnVzZXJzIHx8IFtdOwogICAgICAgIHN0YXRlLmF2YWlsYWJs
ZUlwcyA9IEFycmF5LmlzQXJyYXkoZGF0YS5hdmFpbGFibGVfaXBzKSA/IGRhdGEuYXZhaWxhYmxl
X2lwcyA6IFtdOwogICAgICAgIHN0YXRlLnRjU3VwcG9ydGVkID0gQm9vbGVhbihkYXRhLnRjX3N1
cHBvcnRlZCk7CiAgICAgICAgc3RhdGUudG9kYXlDbiA9IGRhdGEudG9kYXlfY24gfHwgJyc7Cgog
ICAgICAgIGNvbnN0IHRvdGFscyA9IGRhdGEudG90YWxzIHx8IHt9OwogICAgICAgIGNvbnN0IGVu
YWJsZWRDb3VudCA9IHN0YXRlLnVzZXJzLmZpbHRlcih1ID0+IHUuZW5hYmxlZCkubGVuZ3RoOwoK
ICAgICAgICAkKCcjYWRtaW4tbmFtZScpLnRleHRDb250ZW50ID0gYOeuoeeQhuWRmCAke2RhdGEu
YWRtaW4gfHwgJ2FkbWluJ31gOwogICAgICAgICQoJyN1cGRhdGVkJykudGV4dENvbnRlbnQgPSBk
YXRhLnJlZnJlc2hlZF9hdAogICAgICAgICAgPyBg5pu05paw5LqOICR7bmV3IERhdGUoZGF0YS5y
ZWZyZXNoZWRfYXQpLnRvTG9jYWxlVGltZVN0cmluZygpfWAKICAgICAgICAgIDogJ+W3sui/nuaO
pSc7CgogICAgICAgIC8qIFRvcC1sZWZ0OiBsaXZlIHNwZWVkICsgd2F2ZWZvcm0gKi8KICAgICAg
ICBjb25zdCBzcGVlZEJwcyA9IE51bWJlcih0b3RhbHMuc3BlZWRfYnBzIHx8IDApOwogICAgICAg
ICQoJyNsaXZlLXNwZWVkJykudGV4dENvbnRlbnQgPSBmb3JtYXRTcGVlZCh0b3RhbHMuc3BlZWRf
YnBzKTsKICAgICAgICAkKCcjYWN0aXZlLXVzZXJzLWJhZGdlJykudGV4dENvbnRlbnQgPSBg5ZCv
55SoICR7ZW5hYmxlZENvdW50fSAvICR7dG90YWxzLnVzZXJfY291bnQgPz8gc3RhdGUudXNlcnMu
bGVuZ3RofSDkurpgOwogICAgICAgIHN0YXRlLndhdmUuc2hpZnQoKTsKICAgICAgICBzdGF0ZS53
YXZlLnB1c2goTnVtYmVyLmlzRmluaXRlKHNwZWVkQnBzKSAmJiBzcGVlZEJwcyA+PSAwID8gc3Bl
ZWRCcHMgOiAwKTsKICAgICAgICBkcmF3V2F2ZSgpOwoKICAgICAgICAvKiBCb3R0b20tbGVmdDog
c2VydmVyIG1vbnRobHkgcXVvdGEgZG9udXQgKyA0LXJvdyBLViAqLwogICAgICAgIGNvbnN0IHNy
dlRvdGFsID0gTnVtYmVyKGRhdGEuc2VydmVyX21vbnRobHlfcXVvdGFfYnl0ZXMgfHwgMCk7CiAg
ICAgICAgY29uc3Qgc3J2VXNlZCA9IE51bWJlcih0b3RhbHMudXNlZF9ieXRlcyB8fCAwKTsKICAg
ICAgICBjb25zdCBzcnZSZW0gPSBOdW1iZXIoZGF0YS5zZXJ2ZXJfbW9udGhseV9yZW1haW5pbmdf
Ynl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2UGN0ID0gc3J2VG90YWwgPiAwID8gTWF0aC5t
aW4oMTAwLCAoc3J2VXNlZCAvIHNydlRvdGFsKSAqIDEwMCkgOiAwOwogICAgICAgIGNvbnN0IHJl
c2V0RGF5ID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMzEsIE51bWJlcihkYXRhLmJpbGxpbmdfcmVz
ZXRfZGF5IHx8IDEpKSk7CiAgICAgICAgY29uc3QgdHJhZmZpY01vbnRoID0gZGF0YS50cmFmZmlj
X21vbnRoIHx8ICfigJQnOwoKICAgICAgICBjb25zdCB0b2RheVBhcnRzID0gcGFyc2VZbWRQYXJ0
cyhnZXRUb2RheUNuKCkpOwogICAgICAgIGxldCBkYXlzVG9SZXNldCA9IG51bGw7CiAgICAgICAg
bGV0IG5leHRSZXNldFN0ciA9ICcnOwogICAgICAgIGlmICh0b2RheVBhcnRzKSB7CiAgICAgICAg
ICBjb25zdCBbdHksIHRtLCB0ZF0gPSB0b2RheVBhcnRzOwogICAgICAgICAgY29uc3QgY3VyUmVz
ZXQgPSBNYXRoLm1pbihyZXNldERheSwgZGF5c0luTW9udGgodHksIHRtKSk7CiAgICAgICAgICBs
ZXQgcnkgPSB0eSwgcm0gPSB0bSwgcmQgPSBjdXJSZXNldDsKICAgICAgICAgIGlmICh0ZCA+PSBj
dXJSZXNldCkgewogICAgICAgICAgICBpZiAodG0gPT09IDEyKSB7IHJ5ID0gdHkgKyAxOyBybSA9
IDE7IH0gZWxzZSB7IHJtID0gdG0gKyAxOyB9CiAgICAgICAgICAgIHJkID0gTWF0aC5taW4ocmVz
ZXREYXksIGRheXNJbk1vbnRoKHJ5LCBybSkpOwogICAgICAgICAgfQogICAgICAgICAgZGF5c1Rv
UmVzZXQgPSBNYXRoLnJvdW5kKChEYXRlLlVUQyhyeSwgcm0gLSAxLCByZCkgLSBEYXRlLlVUQyh0
eSwgdG0gLSAxLCB0ZCkpIC8gODY0MDAwMDApOwogICAgICAgICAgbmV4dFJlc2V0U3RyID0gZm10
WW1kKHJ5LCBybSwgcmQpOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgcmVzZXRCdG4gPSAkKCcj
Z290by1zZXR0aW5ncy1idG4nKTsKICAgICAgICByZXNldEJ0bi50ZXh0Q29udGVudCA9IGRheXNU
b1Jlc2V0ICE9PSBudWxsID8gYOWJqeS9mSAke2RheXNUb1Jlc2V0fSDlpKnph43nva5gIDogJ+i0
puWNleS4juiuvue9ric7CiAgICAgICAgcmVzZXRCdG4udGl0bGUgPSBuZXh0UmVzZXRTdHIKICAg
ICAgICAgID8gYOS4i+asoemHjee9ru+8miR7bmV4dFJlc2V0U3Ryfe+8iFVUQys477yM5q+P5pyI
ICR7cmVzZXREYXl9IOaXpe+8icK3IOW9k+WJjeWRqOacn++8miR7dHJhZmZpY01vbnRofSDCtyDn
grnlh7vliY3lvoDotKbljZXkuI7orr7nva5gCiAgICAgICAgICA6IGDmr4/mnIggJHtyZXNldERh
eX0g5pel77yIVVRDKzjvvInph43nva4gwrcg54K55Ye75YmN5b6A6LSm5Y2V5LiO6K6+572uYDsK
CiAgICAgICAgY29uc3QgcmluZ0NpcmMgPSAyICogTWF0aC5QSSAqIDQ4OwogICAgICAgIGNvbnN0
IHJpbmdFbCA9ICQoJyNzZXJ2ZXItcXVvdGEtcmluZycpOwogICAgICAgIHJpbmdFbC5zZXRBdHRy
aWJ1dGUoJ3N0cm9rZS1kYXNoYXJyYXknLCByaW5nQ2lyYy50b0ZpeGVkKDIpKTsKICAgICAgICBp
ZiAoc3J2UGN0IDw9IDApIHsKICAgICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1k
YXNob2Zmc2V0JywgcmluZ0NpcmMudG9GaXhlZCgyKSk7CiAgICAgICAgICByaW5nRWwuc3R5bGUu
b3BhY2l0eSA9ICcwJzsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgcmluZ0VsLnNldEF0dHJp
YnV0ZSgnc3Ryb2tlLWRhc2hvZmZzZXQnLCAocmluZ0NpcmMgKiAoMSAtIHNydlBjdCAvIDEwMCkp
LnRvRml4ZWQoMikpOwogICAgICAgICAgcmluZ0VsLnN0eWxlLm9wYWNpdHkgPSAnMSc7CiAgICAg
ICAgfQogICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ2NsYXNzJywgYGRvbnV0LWFyYyR7c3J2
UGN0ID49IDEwMCA/ICcgZGFuZ2VyJyA6IHNydlBjdCA+PSA4MCA/ICcgd2FybicgOiAnJ31gKTsK
CiAgICAgICAgJCgnI3NlcnZlci1xdW90YS1wY3QnKS50ZXh0Q29udGVudCA9IGAke3NydlBjdC50
b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNzZXJ2ZXItcXVvdGEnKS50ZXh0Q29udGVudCA9IGZv
cm1hdEJ5dGVzKHNydlRvdGFsKTsKICAgICAgICAkKCcjdG90YWwtdXNlZCcpLnRleHRDb250ZW50
ID0gZm9ybWF0Qnl0ZXMoc3J2VXNlZCk7CiAgICAgICAgJCgnI3NlcnZlci11cGRvd24nKS50ZXh0
Q29udGVudCA9IGAke2Zvcm1hdEJ5dGVzKHRvdGFscy51cGxvYWRfYnl0ZXMpfSAvICR7Zm9ybWF0
Qnl0ZXModG90YWxzLmRvd25sb2FkX2J5dGVzKX1gOwogICAgICAgIGNvbnN0IHJlbUVsID0gJCgn
I3NlcnZlci1yZW1haW5pbmcnKTsKICAgICAgICByZW1FbC50ZXh0Q29udGVudCA9IGZvcm1hdEJ5
dGVzKHNydlJlbSk7CiAgICAgICAgcmVtRWwuY2xhc3NOYW1lID0gc3J2UmVtIDw9IDAgPyAnZGFu
Z2VyJyA6ICdnb29kJzsKCiAgICAgICAgLyogU2V0dGluZ3MgJiBRb1MgdGFiIGh5ZHJhdGlvbiAo
b25seSB3aGVuIG5vdCBkaXJ0eSkgKi8KICAgICAgICAkKCcjc2V0dGluZ3MtY3ljbGUtbm90ZScp
LnRleHRDb250ZW50ID0gYOW9k+WJjeWRqOacn++8miR7dHJhZmZpY01vbnRofe+8iFVUQys477yJ
YDsKICAgICAgICBpZiAoIXN0YXRlLnNldHRpbmdzRGlydHkpIHsKICAgICAgICAgICQoJyNzZXQt
cXVvdGEtdGInKS52YWx1ZSA9IGRhdGEuc2VydmVyX21vbnRobHlfcXVvdGFfdGIgPz8gNDsKICAg
ICAgICAgICQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUgPSByZXNldERheTsKICAgICAgICAgIHN0
YXRlLmF1dG9EaXNhYmxlID0gQm9vbGVhbihkYXRhLmF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKTsK
ICAgICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICAgICAgc3RhdGUuc2V0dGlu
Z3NIeWRyYXRlZCA9IHRydWU7CiAgICAgICAgfQogICAgICAgIGlmICghc3RhdGUucW9zRGlydHkp
IHsKICAgICAgICAgIGlmIChkYXRhLnFvc19lbmFibGVkICE9PSB1bmRlZmluZWQpIHN0YXRlLnFv
c0VuYWJsZWQgPSBCb29sZWFuKGRhdGEucW9zX2VuYWJsZWQpOwogICAgICAgICAgaWYgKGRhdGEu
cW9zX3RvdGFsX21icHMgIT09IHVuZGVmaW5lZCkgc3RhdGUucW9zVG90YWxNYnBzID0gTnVtYmVy
KGRhdGEucW9zX3RvdGFsX21icHMpIHx8IDUwMDsKICAgICAgICAgIGlmIChkYXRhLnFvc19wcm9m
aWxlICYmIFFPU19QUk9GSUxFU1tkYXRhLnFvc19wcm9maWxlXSkgewogICAgICAgICAgICBzdGF0
ZS5xb3NQcm9maWxlID0gZGF0YS5xb3NfcHJvZmlsZTsKICAgICAgICAgIH0KICAgICAgICAgIGlm
IChkYXRhLnFvc193ZWlnaHRzICYmIHR5cGVvZiBkYXRhLnFvc193ZWlnaHRzID09PSAnb2JqZWN0
JykgewogICAgICAgICAgICBzdGF0ZS5xb3NXZWlnaHRzID0gewogICAgICAgICAgICAgIGFkbWlu
OiBOdW1iZXIoZGF0YS5xb3Nfd2VpZ2h0cy5hZG1pbiB8fCA0NSksCiAgICAgICAgICAgICAgdmlw
OiBOdW1iZXIoZGF0YS5xb3Nfd2VpZ2h0cy52aXAgfHwgMzUpLAogICAgICAgICAgICAgIHN0YW5k
YXJkOiBOdW1iZXIoZGF0YS5xb3Nfd2VpZ2h0cy5zdGFuZGFyZCB8fCAyMCkKICAgICAgICAgICAg
fTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGNvbnN0IHAgPSBRT1NfUFJPRklMRVNb
c3RhdGUucW9zUHJvZmlsZV0gfHwgUU9TX1BST0ZJTEVTLmJhbGFuY2VkOwogICAgICAgICAgICBz
dGF0ZS5xb3NXZWlnaHRzID0geyBhZG1pbjogcC5hZG1pbiwgdmlwOiBwLnZpcCwgc3RhbmRhcmQ6
IHAuc3RhbmRhcmQgfTsKICAgICAgICAgIH0KICAgICAgICAgICQoJyNzZXQtcW9zLW1icHMnKS52
YWx1ZSA9IHN0YXRlLnFvc1RvdGFsTWJwczsKICAgICAgICAgIHN5bmNRb3NTd2l0Y2goKTsKICAg
ICAgICAgIHN5bmNRb3NQcm9maWxlQnV0dG9ucygpOwogICAgICAgIH0KICAgICAgICBzeW5jUW9z
VmlzdWFscygpOwoKICAgICAgICAvKiBVc2VycyBzZWN0aW9uICovCiAgICAgICAgc3luY0hpc3Rv
cnlVc2VyT3B0aW9ucygpOwogICAgICAgIGNvbnN0IHNpZyA9IGAke3N0YXRlLnRvZGF5Q259Ojok
e3N0YXRlLnByaW9yaXR5RmlsdGVyfTo6YCArIHN0YXRlLnVzZXJzLm1hcCh1ID0+IFsKICAgICAg
ICAgIHUudXNlcm5hbWUsIHUuaXNfYWRtaW4gPyAxIDogMCwgdS5lbmFibGVkID8gMSA6IDAsIHUu
ZGlzYWJsZWRfcmVhc29uIHx8ICcnLAogICAgICAgICAgdS5ub3RlIHx8ICcnLCB1LmV4cGlyZXNf
YXQgfHwgJycsIHUuc3ViX21vZGUgfHwgJ2NhbXB1cycsIHUucHJpb3JpdHkgfHwgJ3N0YW5kYXJk
JywKICAgICAgICAgICh1LmFzc2lnbmVkX2lwcyB8fCBbXSkuam9pbignLCcpLCB1LmRvd25fbWJw
cyB8fCAwLCB1LnVwX21icHMgfHwgMCwKICAgICAgICAgIHUuaHlzdGVyaWEyX3BvcnQsIHUudHVp
Y19wb3J0IHx8ICcnLCB1LnVzZXNfc2VydmVyX3F1b3RhID8gMSA6IDAKICAgICAgICBdLmpvaW4o
JzonKSkuam9pbignfCcpOwoKICAgICAgICBpZiAoc2lnICE9PSBzdGF0ZS5zaWduYXR1cmUpIHsK
ICAgICAgICAgIHN0YXRlLnNpZ25hdHVyZSA9IHNpZzsKICAgICAgICAgIHJlbmRlclVzZXJzKCk7
CiAgICAgICAgfQoKICAgICAgICBzdGF0ZS51c2Vycy5mb3JFYWNoKHUgPT4gewogICAgICAgICAg
Y29uc3QgZXNjTmFtZSA9IENTUy5lc2NhcGUodS51c2VybmFtZSk7CiAgICAgICAgICBpZiAodS5p
c19hZG1pbikgewogICAgICAgICAgICBjb25zdCBhZG1pbkNhcmQgPSBhZG1pblpvbmUucXVlcnlT
ZWxlY3RvcihgW2RhdGEtYWRtaW4tdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlm
IChhZG1pbkNhcmQpIGZpbGxVc2VyTm9kZShhZG1pbkNhcmQsIHUpOwogICAgICAgICAgfSBlbHNl
IHsKICAgICAgICAgICAgY29uc3QgY2FyZCA9IGNhcmRzQm94LnF1ZXJ5U2VsZWN0b3IoYFtkYXRh
LWNhcmQtdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChjYXJkKSBmaWxsVXNl
ck5vZGUoY2FyZCwgdSk7CiAgICAgICAgICAgIGNvbnN0IHJvdyA9IHRhYmxlQm9keS5xdWVyeVNl
bGVjdG9yKGBbZGF0YS1yb3ctdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChy
b3cpIGZpbGxVc2VyTm9kZShyb3csIHUpOwogICAgICAgICAgfQogICAgICAgIH0pOwoKICAgICAg
ICBjb25zdCBkclNpZyA9IHN0YXRlLnVzZXJzLm1hcCh1ID0+IGAke3UudXNlcm5hbWV9OiR7KHUu
ZGlyZWN0X3J1bGVfZ3JvdXBzIHx8IFtdKS5qb2luKCcsJyl9YCkuam9pbignfCcpOwogICAgICAg
IGlmIChkclNpZyAhPT0gc3RhdGUudXNlcnNEaXJlY3RTaWcpIHsKICAgICAgICAgIHN0YXRlLnVz
ZXJzRGlyZWN0U2lnID0gZHJTaWc7CiAgICAgICAgICBpZiAoc3RhdGUuYWN0aXZlVGFiID09PSAn
cnVsZXMnICYmIHN0YXRlLmRyTG9hZGVkKSByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIH0K
ICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gbG9hZChzaG93RXJyb3IgPSB0cnVlKSB7CiAg
ICAgICAgaWYgKHN0YXRlLmxvYWRpbmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5sb2FkaW5nID0g
dHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3Qo
Jy91c2VycycpOwogICAgICAgICAgc2V0RXJyb3IoJycpOwogICAgICAgICAgcmVuZGVyKGRhdGEp
OwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgaWYgKHNob3dFcnJvcikgc2V0RXJy
b3IoZXJyLm1lc3NhZ2UpOwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5sb2Fk
aW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICBjb25zdCBzbGVlcCA9IG1zID0+
IG5ldyBQcm9taXNlKHJlc29sdmUgPT4gc2V0VGltZW91dChyZXNvbHZlLCBtcykpOwoKICAgICAg
YXN5bmMgZnVuY3Rpb24gc21vb3RoQ2xvc2VEaWFsb2coZGxnKSB7CiAgICAgICAgaWYgKCFkbGcg
fHwgIWRsZy5vcGVuKSByZXR1cm47CiAgICAgICAgZGxnLmNsYXNzTGlzdC5hZGQoJ2RsZy1jbG9z
aW5nJyk7CiAgICAgICAgYXdhaXQgc2xlZXAoMTkwKTsKICAgICAgICBkbGcuY2xhc3NMaXN0LnJl
bW92ZSgnZGxnLWNsb3NpbmcnKTsKICAgICAgICBpZiAoZGxnLm9wZW4pIGRsZy5jbG9zZSgpOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiBzaG93QXN5bmNPdmVybGF5KGNvbnRhaW5lcikgewogICAg
ICAgIGlmICghY29udGFpbmVyKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBvbGQgPSBjb250
YWluZXIucXVlcnlTZWxlY3RvcignOnNjb3BlID4gLmFzeW5jLW92ZXJsYXknKTsKICAgICAgICBp
ZiAob2xkKSBvbGQucmVtb3ZlKCk7CiAgICAgICAgY29uc3QgZWwgPSBkb2N1bWVudC5jcmVhdGVF
bGVtZW50KCdkaXYnKTsKICAgICAgICBlbC5jbGFzc05hbWUgPSAnYXN5bmMtb3ZlcmxheSc7CiAg
ICAgICAgZWwuc2V0QXR0cmlidXRlKCdhcmlhLWxpdmUnLCAncG9saXRlJyk7CiAgICAgICAgZWwu
c2V0QXR0cmlidXRlKCdhcmlhLWJ1c3knLCAndHJ1ZScpOwogICAgICAgIGVsLmlubmVySFRNTCA9
ICc8ZGl2IGNsYXNzPSJhc3luYy1zcGlubmVyIiBhcmlhLWxhYmVsPSLlpITnkIbkuK0iPjwvZGl2
Pic7CiAgICAgICAgaWYgKGNvbnRhaW5lci5zY3JvbGxIZWlnaHQgPiBjb250YWluZXIuY2xpZW50
SGVpZ2h0KSB7CiAgICAgICAgICBlbC5zdHlsZS50b3AgPSBgJHtjb250YWluZXIuc2Nyb2xsVG9w
fXB4YDsKICAgICAgICAgIGVsLnN0eWxlLmhlaWdodCA9IGAke2NvbnRhaW5lci5jbGllbnRIZWln
aHR9cHhgOwogICAgICAgICAgZWwuc3R5bGUuYm90dG9tID0gJ2F1dG8nOwogICAgICAgICAgY29u
dGFpbmVyLmRhdGFzZXQucHJldk92ZXJmbG93WSA9IGNvbnRhaW5lci5zdHlsZS5vdmVyZmxvd1kg
fHwgJyc7CiAgICAgICAgICBjb250YWluZXIuc3R5bGUub3ZlcmZsb3dZID0gJ2hpZGRlbic7CiAg
ICAgICAgfQogICAgICAgIGNvbnRhaW5lci5hcHBlbmRDaGlsZChlbCk7CiAgICAgICAgcmVxdWVz
dEFuaW1hdGlvbkZyYW1lKCgpID0+IGVsLmNsYXNzTGlzdC5hZGQoJ3Nob3cnKSk7CiAgICAgICAg
cmV0dXJuIGVsOwogICAgICB9CgogICAgICBmdW5jdGlvbiBtYXJrT3ZlcmxheVN1Y2Nlc3Mob3Zl
cmxheUVsKSB7CiAgICAgICAgaWYgKCFvdmVybGF5RWwpIHJldHVybjsKICAgICAgICBvdmVybGF5
RWwuc2V0QXR0cmlidXRlKCdhcmlhLWJ1c3knLCAnZmFsc2UnKTsKICAgICAgICBvdmVybGF5RWwu
aW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImFzeW5jLWNoZWNrIiBhcmlhLWxhYmVsPSLlt7Llrozm
iJAiPjxzdmcgdmlld0JveD0iMCAwIDI0IDI0IiBmaWxsPSJub25lIiBzdHJva2U9ImN1cnJlbnRD
b2xvciIgc3Ryb2tlLXdpZHRoPSIyLjgiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIgc3Ryb2tlLWxp
bmVqb2luPSJyb3VuZCI+PHBhdGggZD0iTTUgMTNsNCA0TDE5IDciLz48L3N2Zz48L2Rpdj4nOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiByZW1vdmVBc3luY092ZXJsYXkob3ZlcmxheUVsLCBjb250
YWluZXIsIHNoYWtlID0gZmFsc2UpIHsKICAgICAgICBpZiAob3ZlcmxheUVsKSBvdmVybGF5RWwu
cmVtb3ZlKCk7CiAgICAgICAgaWYgKGNvbnRhaW5lciAmJiAncHJldk92ZXJmbG93WScgaW4gY29u
dGFpbmVyLmRhdGFzZXQpIHsKICAgICAgICAgIGNvbnRhaW5lci5zdHlsZS5vdmVyZmxvd1kgPSBj
b250YWluZXIuZGF0YXNldC5wcmV2T3ZlcmZsb3dZOwogICAgICAgICAgZGVsZXRlIGNvbnRhaW5l
ci5kYXRhc2V0LnByZXZPdmVyZmxvd1k7CiAgICAgICAgfQogICAgICAgIGlmIChzaGFrZSAmJiBj
b250YWluZXIpIHsKICAgICAgICAgIGNvbnRhaW5lci5jbGFzc0xpc3QucmVtb3ZlKCdkbGctc2hh
a2UnKTsKICAgICAgICAgIHZvaWQgY29udGFpbmVyLm9mZnNldFdpZHRoOwogICAgICAgICAgY29u
dGFpbmVyLmNsYXNzTGlzdC5hZGQoJ2RsZy1zaGFrZScpOwogICAgICAgICAgc2V0VGltZW91dCgo
KSA9PiBjb250YWluZXIuY2xhc3NMaXN0LnJlbW92ZSgnZGxnLXNoYWtlJyksIDM1MCk7CiAgICAg
ICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBtdXRhdGUocGF0aCwgbWV0aG9kLCBi
b2R5LCBzdWNjZXNzTXNnLCBvcHRzID0ge30pIHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0
dXJuIG51bGw7CiAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgY29uc3QgYnRuID0g
b3B0cy5idG4gfHwgbnVsbDsKICAgICAgICBjb25zdCBwcmV2VGV4dCA9IGJ0biA/IGJ0bi50ZXh0
Q29udGVudCA6ICcnOwogICAgICAgIGlmIChidG4pIHsKICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9
IHRydWU7CiAgICAgICAgICBpZiAob3B0cy5sb2FkaW5nVGV4dCkgYnRuLnRleHRDb250ZW50ID0g
b3B0cy5sb2FkaW5nVGV4dDsKICAgICAgICB9CiAgICAgICAgY29uc3Qgb3ZlcmxheSA9IG9wdHMu
b3ZlcmxheUNvbnRhaW5lcgogICAgICAgICAgPyBzaG93QXN5bmNPdmVybGF5KG9wdHMub3Zlcmxh
eUNvbnRhaW5lciwgb3B0cy5sb2FkaW5nVGl0bGUgfHwgb3B0cy5sb2FkaW5nVGV4dCB8fCAn5aSE
55CG5Lit4oCmJywgb3B0cy5sb2FkaW5nU3ViIHx8ICcnKQogICAgICAgICAgOiBudWxsOwogICAg
ICAgIHRyeSB7CiAgICAgICAgICBjb25zdCByZXMgPSBhd2FpdCByZXF1ZXN0KHBhdGgsIHsKICAg
ICAgICAgICAgbWV0aG9kLAogICAgICAgICAgICBib2R5OiBib2R5ID09PSB1bmRlZmluZWQgPyB1
bmRlZmluZWQgOiBKU09OLnN0cmluZ2lmeShib2R5KQogICAgICAgICAgfSk7CiAgICAgICAgICBj
b25zdCByZXN1bHQgPSByZXMgfHwgeyBvazogdHJ1ZSB9OwogICAgICAgICAgaWYgKG92ZXJsYXkp
IHsKICAgICAgICAgICAgbWFya092ZXJsYXlTdWNjZXNzKG92ZXJsYXksIG9wdHMuc3VjY2Vzc1Rp
dGxlIHx8ICfmk43kvZzlrozmiJAnLCBvcHRzLnN1Y2Nlc3NTdWIgfHwgJycpOwogICAgICAgICAg
ICBhd2FpdCBzbGVlcCg0NTApOwogICAgICAgICAgfQogICAgICAgICAgaWYgKHR5cGVvZiBvcHRz
Lm9uU3VjY2VzcyA9PT0gJ2Z1bmN0aW9uJykgewogICAgICAgICAgICBhd2FpdCBvcHRzLm9uU3Vj
Y2VzcyhyZXN1bHQpOwogICAgICAgICAgfQogICAgICAgICAgcmVtb3ZlQXN5bmNPdmVybGF5KG92
ZXJsYXksIG9wdHMub3ZlcmxheUNvbnRhaW5lciwgZmFsc2UpOwogICAgICAgICAgaWYgKHN1Y2Nl
c3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAg
ICAgICAgIHJldHVybiByZXN1bHQ7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICBy
ZW1vdmVBc3luY092ZXJsYXkob3ZlcmxheSwgb3B0cy5vdmVybGF5Q29udGFpbmVyLCB0cnVlKTsK
ICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJldHVybiBudWxs
OwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAg
ICAgICBpZiAoYnRuKSB7CiAgICAgICAgICAgIGJ0bi5kaXNhYmxlZCA9IGZhbHNlOwogICAgICAg
ICAgICBidG4udGV4dENvbnRlbnQgPSBwcmV2VGV4dDsKICAgICAgICAgIH0KICAgICAgICB9CiAg
ICAgIH0KCiAgICAgIC8qIFZpZXcgTW9kZSAmIFByaW9yaXR5IEZpbHRlciAqLwogICAgICBmdW5j
dGlvbiBzZXRWaWV3TW9kZShtb2RlKSB7CiAgICAgICAgc3RhdGUudmlld01vZGUgPSBtb2RlOwog
ICAgICAgIGNhcmRzQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAnY2FyZCcgPyAnZ3JpZCcg
OiAnbm9uZSc7CiAgICAgICAgdGFibGVCb3guc3R5bGUuZGlzcGxheSA9IG1vZGUgPT09ICd0YWJs
ZScgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgICQoJyNtb2RlLWNhcmQnKS5jbGFzc0xpc3Qu
dG9nZ2xlKCdhY3RpdmUnLCBtb2RlID09PSAnY2FyZCcpOwogICAgICAgICQoJyNtb2RlLXRhYmxl
JykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgbW9kZSA9PT0gJ3RhYmxlJyk7CiAgICAgIH0K
ICAgICAgJCgnI21vZGUtY2FyZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc2V0
Vmlld01vZGUoJ2NhcmQnKSk7CiAgICAgICQoJyNtb2RlLXRhYmxlJykuYWRkRXZlbnRMaXN0ZW5l
cignY2xpY2snLCAoKSA9PiBzZXRWaWV3TW9kZSgndGFibGUnKSk7CgogICAgICAkKCcjcHJpby1m
aWx0ZXInKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0
biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbltkYXRhLXByaW9dJyk7CiAgICAgICAgaWYgKCFi
dG4pIHJldHVybjsKICAgICAgICBzdGF0ZS5wcmlvcml0eUZpbHRlciA9IGJ0bi5kYXRhc2V0LnBy
aW8gfHwgJ2FsbCc7CiAgICAgICAgJCQoJyNwcmlvLWZpbHRlciBidXR0b24nKS5mb3JFYWNoKGIg
PT4gYi5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBiID09PSBidG4pKTsKICAgICAgICBzdGF0
ZS5zaWduYXR1cmUgPSAnJzsKICAgICAgICByZW5kZXJVc2VycygpOwogICAgICAgIHN0YXRlLnVz
ZXJzLmZvckVhY2godSA9PiB7CiAgICAgICAgICBjb25zdCBlc2NOYW1lID0gQ1NTLmVzY2FwZSh1
LnVzZXJuYW1lKTsKICAgICAgICAgIGlmICh1LmlzX2FkbWluKSB7CiAgICAgICAgICAgIGNvbnN0
IGFkbWluQ2FyZCA9IGFkbWluWm9uZS5xdWVyeVNlbGVjdG9yKGBbZGF0YS1hZG1pbi11c2VyPSIk
e2VzY05hbWV9Il1gKTsKICAgICAgICAgICAgaWYgKGFkbWluQ2FyZCkgZmlsbFVzZXJOb2RlKGFk
bWluQ2FyZCwgdSk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBjb25zdCBjYXJkID0g
Y2FyZHNCb3gucXVlcnlTZWxlY3RvcihgW2RhdGEtY2FyZC11c2VyPSIke2VzY05hbWV9Il1gKTsK
ICAgICAgICAgICAgaWYgKGNhcmQpIGZpbGxVc2VyTm9kZShjYXJkLCB1KTsKICAgICAgICAgICAg
Y29uc3Qgcm93ID0gdGFibGVCb2R5LnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLXJvdy11c2VyPSIke2Vz
Y05hbWV9Il1gKTsKICAgICAgICAgICAgaWYgKHJvdykgZmlsbFVzZXJOb2RlKHJvdywgdSk7CiAg
ICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgLyogTWFuYWdlIERyYXdlciAq
LwogICAgICBmdW5jdGlvbiBvcGVuRHJhd2VyKHVzZXIpIHsKICAgICAgICBjb25zdCBpc0FkbWlu
ID0gQm9vbGVhbih1c2VyLmlzX2FkbWluKTsKICAgICAgICBjb25zdCBkaXNwbGF5Tm90ZSA9IHVz
ZXIubm90ZSB8fCAoaXNBZG1pbiA/ICfnrqHnkIblkZgnIDogJycpOwogICAgICAgIHN0YXRlLmRy
YXdlclVzZXIgPSB1c2VyLnVzZXJuYW1lOwogICAgICAgICQoJyNkLW5hbWUnKS50ZXh0Q29udGVu
dCA9IGRpc3BsYXlOb3RlID8gZGlzcGxheU5vdGUgOiB1c2VyLnVzZXJuYW1lOwogICAgICAgICQo
JyNkLXJvbGUnKS50ZXh0Q29udGVudCA9IGRpc3BsYXlOb3RlCiAgICAgICAgICA/IGAke3VzZXIu
dXNlcm5hbWV9IMK3ICR7aXNBZG1pbiA/ICfnrqHnkIblkZgnIDogJ+aZrumAmueUqOaItyd9IMK3
ICR7cG9ydHNUZXh0KHVzZXIpfWAKICAgICAgICAgIDogYCR7aXNBZG1pbiA/ICfnrqHnkIblkZgn
IDogJ+aZrumAmueUqOaItyd9IMK3ICR7cG9ydHNUZXh0KHVzZXIpfWA7CiAgICAgICAgJCgnI2Qt
bm90ZScpLnZhbHVlID0gZGlzcGxheU5vdGU7CiAgICAgICAgJCgnI2QtbW9kZScpLnZhbHVlID0g
dXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAnbm9ybWFsJyA6ICdjYW1wdXMnOwoKICAgICAg
ICAkKCcjZC1hZG1pbi1ub3RpY2UnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdibG9jaycg
OiAnbm9uZSc7CiAgICAgICAgJCgnI2QtcXVvdGEtZmllbGQnKS5zdHlsZS5kaXNwbGF5ID0gaXNB
ZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1wcmlvcml0eS1maWVsZCcpLnN0
eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAgICAgICQoJyNkLWV4
cC1maWVsZCcpLnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAg
ICAgICQoJyNkLXNwZWVkLWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScg
OiAnZmxleCc7CiAgICAgICAgJCgnI2QtaXAtZmllbGQnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1p
biA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1kYW5nZXItem9uZScpLnN0eWxlLmRp
c3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2dyaWQnOwogICAgICAgICQoJyNkLXF1b3RhJyku
cmVxdWlyZWQgPSAhaXNBZG1pbjsKCiAgICAgICAgaWYgKCFpc0FkbWluKSB7CiAgICAgICAgICAk
KCcjZC1xdW90YScpLnZhbHVlID0gdXNlci5xdW90YV9nYiA/PyAwOwogICAgICAgICAgJCgnI2Qt
cHJpb3JpdHknKS52YWx1ZSA9IHVzZXIucHJpb3JpdHkgPT09ICd2aXAnID8gJ3ZpcCcgOiAnc3Rh
bmRhcmQnOwogICAgICAgICAgJCgnI2QtZXhwJykudmFsdWUgPSB1c2VyLmV4cGlyZXNfYXQgfHwg
Jyc7CiAgICAgICAgICAkKCcjZC1kb3duLW1icHMnKS52YWx1ZSA9IE51bWJlcih1c2VyLmRvd25f
bWJwcyB8fCAwKTsKICAgICAgICAgICQoJyNkLXVwLW1icHMnKS52YWx1ZSA9IE51bWJlcih1c2Vy
LnVwX21icHMgfHwgMCk7CiAgICAgICAgICAkKCcjZC1zcGVlZC1oZWxwJykudGV4dENvbnRlbnQg
PSBzdGF0ZS50Y1N1cHBvcnRlZAogICAgICAgICAgICA/ICdIeXN0ZXJpYTIg5LiK5LiL6KGM5Y6f
55Sf56Gs6ZmQ6YCf77ybVFVJQyDkuIvovb3mlrnlkJHlt7LlkK/nlKggTGludXggdGMg572R5Y2h
6ZmQ6YCf44CCJwogICAgICAgICAgICA6ICdIeXN0ZXJpYTIg5LiK5LiL6KGM5Y6f55Sf56Gs6ZmQ
6YCf77yb5b2T5YmN546v5aKD5pyq5qOA5rWL5YiwIExpbnV4IHRj77yMVFVJQyDmmoLkuI3pmZDp
gJ/jgIInOwogICAgICAgICAgcmVuZGVySXBQaWNrZXIoJCgnI2QtaXAtbGlzdCcpLCB1c2VyLmFz
c2lnbmVkX2lwcyB8fCBbXSk7CiAgICAgICAgICAkKCcjZC10b2dnbGUtYnRuJykudGV4dENvbnRl
bnQgPSB1c2VyLmVuYWJsZWQgPyAn5YGc55So6K+l55So5oi3JyA6ICflkK/nlKjor6XnlKjmiLcn
OwogICAgICAgIH0KCiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAg
ICAgICAgZHJhd2VyLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0QXR0
cmlidXRlKCdhcmlhLWhpZGRlbicsICdmYWxzZScpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBj
bG9zZURyYXdlcigpIHsKICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICBzdGF0ZS5k
cmF3ZXJVc2VyID0gbnVsbDsKICAgICAgICBkcmF3ZXJNYXNrLmNsYXNzTGlzdC5yZW1vdmUoJ29w
ZW4nKTsKICAgICAgICBkcmF3ZXIuY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRy
YXdlci5zZXRBdHRyaWJ1dGUoJ2FyaWEtaGlkZGVuJywgJ3RydWUnKTsKICAgICAgfQoKICAgICAg
LyogQ3VzdG9tIDMtU3RlcCBDYWxlbmRhciBQaWNrZXIgKFllYXIgMjAyNS05OTk5IC0+IE1vbnRo
IC0+IERheSkgKi8KICAgICAgY29uc3QgRFBfTUlOX1lFQVIgPSAyMDI1OwogICAgICBjb25zdCBE
UF9NQVhfWUVBUiA9IDk5OTk7CiAgICAgIGNvbnN0IGRwTWFzayA9IGRvY3VtZW50LmNyZWF0ZUVs
ZW1lbnQoJ2RpdicpOwogICAgICBkcE1hc2suY2xhc3NOYW1lID0gJ2RwLW1hc2snOwogICAgICBj
b25zdCBkcEVsID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAgIGRwRWwuY2xh
c3NOYW1lID0gJ2RwLXBvcG92ZXInOwogICAgICBkcEVsLnNldEF0dHJpYnV0ZSgncm9sZScsICdk
aWFsb2cnKTsKICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGFiZWwnLCAn6YCJ5oup5Yiw
5pyf5pel5pyfJyk7CiAgICAgIGNvbnN0IGRwID0geyBvcGVuOiBmYWxzZSwgdGFyZ2V0OiBudWxs
LCBtb2RlOiAnZGF5Jywgdmlld1llYXI6IDIwMjUsIHZpZXdNb250aDogMSwgeWVhclBhZ2VTdGFy
dDogMjAyNSB9OwoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRQYXJ0cyhzdHIpIHsKICAgICAgICBj
b25zdCBtID0gL14oXGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcnKTsKICAg
ICAgICBpZiAoIW0pIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBbTnVtYmVyKG1bMV0pLCBO
dW1iZXIobVsyXSksIE51bWJlcihtWzNdKV07CiAgICAgIH0KICAgICAgZnVuY3Rpb24gZm10WW1k
KHksIG0sIGQpIHsKICAgICAgICByZXR1cm4gYCR7U3RyaW5nKHkpLnBhZFN0YXJ0KDQsICcwJyl9
LSR7U3RyaW5nKG0pLnBhZFN0YXJ0KDIsICcwJyl9LSR7U3RyaW5nKGQpLnBhZFN0YXJ0KDIsICcw
Jyl9YDsKICAgICAgfQogICAgICBmdW5jdGlvbiBkYXlzSW5Nb250aCh5LCBtKSB7CiAgICAgICAg
cmV0dXJuIG5ldyBEYXRlKERhdGUuVVRDKHksIG0sIDApKS5nZXRVVENEYXRlKCk7CiAgICAgIH0K
ICAgICAgZnVuY3Rpb24gYWRkRGF5c0NsYW1wZWQoeW1kLCBkZWx0YURheXMpIHsKICAgICAgICBj
b25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBhcnRzKSByZXR1
cm4geW1kOwogICAgICAgIGNvbnN0IGR0ID0gbmV3IERhdGUoRGF0ZS5VVEMocGFydHNbMF0sIHBh
cnRzWzFdIC0gMSwgcGFydHNbMl0gKyBkZWx0YURheXMpKTsKICAgICAgICBpZiAoZHQuZ2V0VVRD
RnVsbFllYXIoKSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAgICAgIHJl
dHVybiBmbXRZbWQoZHQuZ2V0VVRDRnVsbFllYXIoKSwgZHQuZ2V0VVRDTW9udGgoKSArIDEsIGR0
LmdldFVUQ0RhdGUoKSk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gYWRkWWVhcnNDbGFtcGVkKHlt
ZCwgZGVsdGFZZWFycykgewogICAgICAgIGNvbnN0IHBhcnRzID0gcGFyc2VZbWRQYXJ0cyh5bWQp
OwogICAgICAgIGlmICghcGFydHMpIHJldHVybiB5bWQ7CiAgICAgICAgY29uc3QgbnkgPSBwYXJ0
c1swXSArIGRlbHRhWWVhcnM7CiAgICAgICAgaWYgKG55ID4gRFBfTUFYX1lFQVIpIHJldHVybiAn
OTk5OS0xMi0zMSc7CiAgICAgICAgY29uc3QgbmQgPSBNYXRoLm1pbihwYXJ0c1syXSwgZGF5c0lu
TW9udGgobnksIHBhcnRzWzFdKSk7CiAgICAgICAgcmV0dXJuIGZtdFltZChueSwgcGFydHNbMV0s
IG5kKTsKICAgICAgfQogICAgICBmdW5jdGlvbiB5ZWFyUGFnZVN0YXJ0Rm9yKHllYXIpIHsKICAg
ICAgICBjb25zdCBjbGFtcGVkID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01B
WF9ZRUFSLCB5ZWFyKSk7CiAgICAgICAgY29uc3Qgc3RhcnQgPSBEUF9NSU5fWUVBUiArIE1hdGgu
Zmxvb3IoKGNsYW1wZWQgLSBEUF9NSU5fWUVBUikgLyAxMikgKiAxMjsKICAgICAgICByZXR1cm4g
TWF0aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgc3RhcnQpOwogICAgICB9CiAgICAgIGZ1bmN0aW9u
IHBvc2l0aW9uRGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4gfHwgIWRwLnRhcmdl
dCkgcmV0dXJuOwogICAgICAgIGNvbnN0IHJlY3QgPSBkcC50YXJnZXQuZ2V0Qm91bmRpbmdDbGll
bnRSZWN0KCk7CiAgICAgICAgY29uc3QgcHcgPSAyOTY7CiAgICAgICAgY29uc3QgcGggPSBkcEVs
Lm9mZnNldEhlaWdodCB8fCAzMjA7CiAgICAgICAgY29uc3QgbGVmdCA9IE1hdGgubWF4KDEyLCBN
YXRoLm1pbih3aW5kb3cuaW5uZXJXaWR0aCAtIHB3IC0gMTIsIHJlY3QubGVmdCkpOwogICAgICAg
IGNvbnN0IHNwYWNlQmVsb3cgPSB3aW5kb3cuaW5uZXJIZWlnaHQgLSByZWN0LmJvdHRvbTsKICAg
ICAgICBjb25zdCB0b3AgPSBzcGFjZUJlbG93ID49IHBoICsgMTAKICAgICAgICAgID8gcmVjdC5i
b3R0b20gKyA2CiAgICAgICAgICA6IE1hdGgubWF4KDEyLCByZWN0LnRvcCAtIHBoIC0gNik7CiAg
ICAgICAgZHBFbC5zdHlsZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0KX1weGA7CiAgICAgICAg
ZHBFbC5zdHlsZS50b3AgPSBgJHtNYXRoLnJvdW5kKHRvcCl9cHhgOwogICAgICB9CiAgICAgIGZ1
bmN0aW9uIHJlbmRlckRhdGVQaWNrZXIoKSB7CiAgICAgICAgY29uc3QgdG9kYXlDbiA9IGdldFRv
ZGF5Q24oKTsKICAgICAgICBjb25zdCB0UGFydHMgPSBwYXJzZVltZFBhcnRzKHRvZGF5Q24pIHx8
IFsyMDI1LCAxLCAxXTsKICAgICAgICBjb25zdCBbdFksIHRNXSA9IHRQYXJ0czsKICAgICAgICBj
b25zdCBtaW5BY3RpdmVZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIHRZKTsKICAgICAgICBj
b25zdCBzZWxWYWwgPSBkcC50YXJnZXQgPyBkcC50YXJnZXQudmFsdWUudHJpbSgpIDogJyc7CiAg
ICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKHNlbFZhbCk7CiAgICAgICAgbGV0
IGhlYWRIdG1sID0gJyc7CiAgICAgICAgbGV0IGJvZHlIdG1sID0gJyc7CgogICAgICAgIGlmIChk
cC5tb2RlID09PSAneWVhcicpIHsKICAgICAgICAgIGNvbnN0IHN0YXJ0ID0gTWF0aC5tYXgoRFBf
TUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQpKTsK
ICAgICAgICAgIGRwLnllYXJQYWdlU3RhcnQgPSBzdGFydDsKICAgICAgICAgIGNvbnN0IGVuZCA9
IHN0YXJ0ICsgMTE7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGRpdiBjbGFz
cz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0
biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEwMCIgdGl0bGU9IuWJjSAxMDAg5bm0IiAke3N0
YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7CqzwvYnV0dG9uPgogICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9
InktMTIiIHRpdGxlPSLkuIrkuIDpobUiICR7c3RhcnQgPD0gRFBfTUlOX1lFQVIgPyAnZGlzYWJs
ZWQnIDogJyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNw
YW4gY2xhc3M9ImRwLXJhbmdlLWxhYmVsIj4ke3N0YXJ0feKAkyR7ZW5kfTwvc3Bhbj4KICAgICAg
ICAgICAgPGRpdiBjbGFzcz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5KzEyIiB0aXRsZT0i5LiL
5LiA6aG1IiAke2VuZCA+PSBEUF9NQVhfWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+4oC6PC9idXR0
b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kcD0ieSsxMDAiIHRpdGxlPSLlkI4gMTAwIOW5tCIgJHtlbmQgPj0gRFBfTUFYX1lF
QVIgPyAnZGlzYWJsZWQnIDogJyd9PsK7PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PmA7CiAg
ICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgeSA9IHN0YXJ0OyB5
IDw9IGVuZDsgeSsrKSB7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0geSA8IHRZOwogICAg
ICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBhcnRzWzBdID09PSB5OwogICAg
ICAgICAgICBjb25zdCBpc1RvZGF5ID0geSA9PT0gdFk7CiAgICAgICAgICAgIGNlbGxzLnB1c2go
YDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNT
ZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXllYXI9IiR7
eX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7eX08L2J1dHRvbj5gKTsKICAgICAg
ICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9ImRwLWdyaWQtNHgzIj4ke2Nl
bGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIGlmIChkcC5tb2RlID09PSAnbW9u
dGgnKSB7CiAgICAgICAgICBjb25zdCBjYW5QcmV2WWVhciA9IGRwLnZpZXdZZWFyID4gbWluQWN0
aXZlWWVhcjsKICAgICAgICAgIGNvbnN0IGNhbk5leHRZZWFyID0gZHAudmlld1llYXIgPCBEUF9N
QVhfWUVBUjsKICAgICAgICAgIGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1wcmV2IiB0aXRsZT0i5LiK
5LiA5bm0IiAke2NhblByZXZZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLk8L2J1dHRvbj4KICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHA9InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0PC9idXR0
b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtZHA9Im15LW5leHQiIHRpdGxlPSLkuIvkuIDlubQiICR7Y2FuTmV4dFllYXIgPyAnJyA6
ICdkaXNhYmxlZCd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtdOwog
ICAgICAgICAgZm9yIChsZXQgbSA9IDE7IG0gPD0gMTI7IG0rKykgewogICAgICAgICAgICBjb25z
dCBkaXNhYmxlZCA9IGRwLnZpZXdZZWFyIDwgdFkgfHwgKGRwLnZpZXdZZWFyID09PSB0WSAmJiBt
IDwgdE0pOwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBhcnRzWzBd
ID09PSBkcC52aWV3WWVhciAmJiBzZWxQYXJ0c1sxXSA9PT0gbTsKICAgICAgICAgICAgY29uc3Qg
aXNUb2RheSA9IGRwLnZpZXdZZWFyID09PSB0WSAmJiBtID09PSB0TTsKICAgICAgICAgICAgY2Vs
bHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMtdG9kYXknIDog
Jyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24iIGRhdGEtZHAt
bW9udGg9IiR7bX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7bX3mnIg8L2J1dHRv
bj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9ImRwLWdy
aWQtNHgzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIHsKICAgICAg
ICAgIGNvbnN0IGF0TWluTW9udGggPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52aWV3WWVhciA9
PT0gdFkgJiYgZHAudmlld01vbnRoIDw9IHRNKSB8fCAoZHAudmlld1llYXIgPD0gRFBfTUlOX1lF
QVIgJiYgZHAudmlld01vbnRoIDw9IDEpOwogICAgICAgICAgY29uc3QgYXRNYXhNb250aCA9IGRw
LnZpZXdZZWFyID49IERQX01BWF9ZRUFSICYmIGRwLnZpZXdNb250aCA+PSAxMjsKICAgICAgICAg
IGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWRwPSJtLXByZXYiIHRpdGxlPSLkuIrkuKrmnIgiICR7YXRNaW5Nb250
aCA/ICdkaXNhYmxlZCcgOiAnJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9
ImRwLXRpdGxlLWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC10aXRsZS1i
dG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8teWVhciIgdGl0bGU9IumAieaLqeW5tOS7vSI+
JHtkcC52aWV3WWVhcn3lubQ8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC10aXRsZS1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8tbW9udGgiIHRpdGxlPSLpgInm
i6nmnIjku70iPiR7ZHAudmlld01vbnRofeaciDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0
YS1kcD0ibS1uZXh0IiB0aXRsZT0i5LiL5Liq5pyIIiAke2F0TWF4TW9udGggPyAnZGlzYWJsZWQn
IDogJyd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBmaXJzdERheSA9IG5ldyBEYXRl
KERhdGUuVVRDKGRwLnZpZXdZZWFyLCBkcC52aWV3TW9udGggLSAxLCAxKSkuZ2V0VVRDRGF5KCk7
CiAgICAgICAgICBjb25zdCB0b3RhbERheXMgPSBkYXlzSW5Nb250aChkcC52aWV3WWVhciwgZHAu
dmlld01vbnRoKTsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAgICBmb3IgKGxl
dCBpID0gMDsgaSA8IGZpcnN0RGF5OyBpKyspIGNlbGxzLnB1c2goJzxzcGFuPjwvc3Bhbj4nKTsK
ICAgICAgICAgIGZvciAobGV0IGQgPSAxOyBkIDw9IHRvdGFsRGF5czsgZCsrKSB7CiAgICAgICAg
ICAgIGNvbnN0IHltZCA9IGZtdFltZChkcC52aWV3WWVhciwgZHAudmlld01vbnRoLCBkKTsKICAg
ICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSB5bWQgPCB0b2RheUNuOwogICAgICAgICAgICBjb25z
dCBpc1RvZGF5ID0geW1kID09PSB0b2RheUNuOwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHlt
ZCA9PT0gc2VsVmFsOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJkcC1j
ZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3RlZCcg
OiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1kYXk9IiR7eW1kfSIgJHtkaXNhYmxlZCA/ICdk
aXNhYmxlZCcgOiAnJ30+JHtkfTwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAgICAgYm9k
eUh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXdlZWtkYXlzIj48c3Bhbj7ml6U8
L3NwYW4+PHNwYW4+5LiAPC9zcGFuPjxzcGFuPuS6jDwvc3Bhbj48c3Bhbj7kuIk8L3NwYW4+PHNw
YW4+5ZubPC9zcGFuPjxzcGFuPuS6lDwvc3Bhbj48c3Bhbj7lha08L3NwYW4+PC9kaXY+CiAgICAg
ICAgICAgIDxkaXYgY2xhc3M9ImRwLWRheXMiPiR7Y2VsbHMuam9pbignJyl9PC9kaXY+YDsKICAg
ICAgICB9CgogICAgICAgIGRwRWwuaW5uZXJIVE1MID0gYAogICAgICAgICAgPGRpdiBjbGFzcz0i
ZHAtaGVhZCI+JHtoZWFkSHRtbH08L2Rpdj4KICAgICAgICAgICR7Ym9keUh0bWx9CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJkcC1mb290Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtcXVpY2st
Z3JvdXAiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0i
YnV0dG9uIiBkYXRhLWRwLXF1aWNrPSIzMCI+KzMw5aSpPC9idXR0b24+CiAgICAgICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9
IjkwIj4rOTDlpKk8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWlj
ay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMXkiPisx5bm0PC9idXR0b24+CiAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4g
Y2xlYXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iY2xlYXIiPuawuOS4jei/h+acnzwv
YnV0dG9uPgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICBwb3NpdGlvbkRhdGVQaWNrZXIoKTsK
ICAgICAgfQogICAgICBmdW5jdGlvbiBvcGVuRGF0ZVBpY2tlcihpbnB1dEVsKSB7CiAgICAgICAg
Y29uc3QgdG9kYXlQYXJ0cyA9IHBhcnNlWW1kUGFydHMoZ2V0VG9kYXlDbigpKSB8fCBbMjAyNSwg
MSwgMV07CiAgICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKGlucHV0RWwudmFs
dWUudHJpbSgpKTsKICAgICAgICBjb25zdCBiYXNlID0gc2VsUGFydHMgfHwgdG9kYXlQYXJ0czsK
ICAgICAgICBkcC50YXJnZXQgPSBpbnB1dEVsOwogICAgICAgIGRwLnZpZXdZZWFyID0gTWF0aC5t
YXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSLCBiYXNlWzBdKSk7CiAgICAgICAg
ZHAudmlld01vbnRoID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMTIsIGJhc2VbMV0pKTsKICAgICAg
ICBkcC55ZWFyUGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7CiAgICAg
ICAgZHAubW9kZSA9ICdkYXknOwogICAgICAgIGRwLm9wZW4gPSB0cnVlOwoKICAgICAgICBjb25z
dCBob3N0ID0gaW5wdXRFbC5jbG9zZXN0KCdkaWFsb2cnKSB8fCBkb2N1bWVudC5ib2R5OwogICAg
ICAgIGlmIChkcE1hc2sucGFyZW50Tm9kZSAhPT0gaG9zdCkgaG9zdC5hcHBlbmRDaGlsZChkcE1h
c2spOwogICAgICAgIGlmIChkcEVsLnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBwZW5kQ2hp
bGQoZHBFbCk7CiAgICAgICAgZHBNYXNrLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBk
cEVsLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICByZW5kZXJEYXRlUGlja2VyKCk7CiAg
ICAgIH0KICAgICAgZnVuY3Rpb24gY2xvc2VEYXRlUGlja2VyKCkgewogICAgICAgIGlmICghZHAu
b3BlbikgcmV0dXJuOwogICAgICAgIGRwLm9wZW4gPSBmYWxzZTsKICAgICAgICBkcC50YXJnZXQg
PSBudWxsOwogICAgICAgIGRwTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAg
ZHBFbC5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgIH0KCiAgICAgIGRwTWFzay5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsIGNsb3NlRGF0ZVBpY2tlcik7CiAgICAgIHdpbmRvdy5hZGRF
dmVudExpc3RlbmVyKCdyZXNpemUnLCBwb3NpdGlvbkRhdGVQaWNrZXIpOwogICAgICBkcEVsLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJn
ZXQuY2xvc2VzdCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4gfHwgYnRuLmRpc2FibGVkKSBy
ZXR1cm47CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwKSB7CiAgICAgICAgICBjb25zdCBhY3Qg
PSBidG4uZGF0YXNldC5kcDsKICAgICAgICAgIGlmIChhY3QgPT09ICd0by15ZWFyJykgeyBkcC55
ZWFyUGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7IGRwLm1vZGUgPSAn
eWVhcic7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3RvLW1vbnRoJykgeyBkcC5tb2Rl
ID0gJ21vbnRoJzsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneS0xMDAnKSB7IGRwLnll
YXJQYWdlU3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFydCAtIDEw
MCk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTInKSB7IGRwLnllYXJQYWdlU3Rh
cnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFydCAtIDEyKTsgfQogICAg
ICAgICAgZWxzZSBpZiAoYWN0ID09PSAneSsxMicpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgu
bWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMik7IH0KICAgICAgICAg
IGVsc2UgaWYgKGFjdCA9PT0gJ3krMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5taW4o
RFBfTUFYX1lFQVIgLSAxMSwgZHAueWVhclBhZ2VTdGFydCArIDEwMCk7IH0KICAgICAgICAgIGVs
c2UgaWYgKGFjdCA9PT0gJ215LXByZXYnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5tYXgoRFBfTUlO
X1lFQVIsIGRwLnZpZXdZZWFyIC0gMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ215
LW5leHQnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZpZXdZZWFy
ICsgMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ20tcHJldicpIHsKICAgICAgICAg
ICAgaWYgKGRwLnZpZXdNb250aCA9PT0gMSkgeyBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01J
Tl9ZRUFSLCBkcC52aWV3WWVhciAtIDEpOyBkcC52aWV3TW9udGggPSAxMjsgfQogICAgICAgICAg
ICBlbHNlIGRwLnZpZXdNb250aCAtPSAxOwogICAgICAgICAgfSBlbHNlIGlmIChhY3QgPT09ICdt
LW5leHQnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEyKSB7IGRwLnZpZXdZ
ZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZpZXdZZWFyICsgMSk7IGRwLnZpZXdNb250
aCA9IDE7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggKz0gMTsKICAgICAgICAgIH0K
ICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9
CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwWWVhcikgewogICAgICAgICAgZHAudmlld1llYXIg
PSBOdW1iZXIoYnRuLmRhdGFzZXQuZHBZZWFyKTsKICAgICAgICAgIGRwLm1vZGUgPSAnbW9udGgn
OwogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBNb250aCkgewogICAgICAgICAgZHAudmlld01v
bnRoID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRwTW9udGgpOwogICAgICAgICAgZHAubW9kZSA9ICdk
YXknOwogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBEYXkpIHsKICAgICAgICAgIGlmIChkcC50
YXJnZXQpIGRwLnRhcmdldC52YWx1ZSA9IGJ0bi5kYXRhc2V0LmRwRGF5OwogICAgICAgICAgY2xv
c2VEYXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChi
dG4uZGF0YXNldC5kcFF1aWNrKSB7CiAgICAgICAgICBjb25zdCBxID0gYnRuLmRhdGFzZXQuZHBR
dWljazsKICAgICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAgICAgICBp
ZiAoZHAudGFyZ2V0KSB7CiAgICAgICAgICAgIGlmIChxID09PSAnY2xlYXInKSBkcC50YXJnZXQu
dmFsdWUgPSAnJzsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzMwJykgZHAudGFyZ2V0LnZh
bHVlID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgMzApOwogICAgICAgICAgICBlbHNlIGlmIChx
ID09PSAnOTAnKSBkcC50YXJnZXQudmFsdWUgPSBhZGREYXlzQ2xhbXBlZCh0b2RheUNuLCA5MCk7
CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICcxeScpIGRwLnRhcmdldC52YWx1ZSA9IGFkZFll
YXJzQ2xhbXBlZCh0b2RheUNuLCAxKTsKICAgICAgICAgIH0KICAgICAgICAgIGNsb3NlRGF0ZVBp
Y2tlcigpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBbJyNkLWV4cCcsICcjYy1leHAnXS5m
b3JFYWNoKHNlbCA9PiB7CiAgICAgICAgY29uc3QgZWwgPSAkKHNlbCk7CiAgICAgICAgZWwuYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBvcGVuRGF0ZVBpY2tlcihlbCkpOwogICAgICAg
IGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICAgIGlmIChlLmtl
eSA9PT0gJ0VudGVyJyB8fCBlLmtleSA9PT0gJyAnKSB7CiAgICAgICAgICAgIGUucHJldmVudERl
ZmF1bHQoKTsKICAgICAgICAgICAgb3BlbkRhdGVQaWNrZXIoZWwpOwogICAgICAgICAgfQogICAg
ICAgIH0pOwogICAgICB9KTsKCiAgICAgIGNyZWF0ZURpYWxvZy5hZGRFdmVudExpc3RlbmVyKCdj
YW5jZWwnLCBlID0+IHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgeyBlLnByZXZlbnREZWZhdWx0
KCk7IHJldHVybjsgfQogICAgICAgIGlmIChkcC5vcGVuKSB7CiAgICAgICAgICBlLnByZXZlbnRE
ZWZhdWx0KCk7CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAgICAgIH0p
OwogICAgICBbZGVsZXRlRGlhbG9nLCByZXNldERpYWxvZ10uZm9yRWFjaChkbGcgPT4gewogICAg
ICAgIGRsZy5hZGRFdmVudExpc3RlbmVyKCdjYW5jZWwnLCBlID0+IHsKICAgICAgICAgIGlmIChz
dGF0ZS5idXN5KSBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgfSk7CiAgICAgIH0pOwogICAg
ICBjcmVhdGVEaWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2xvc2UnLCBjbG9zZURhdGVQaWNrZXIp
OwoKICAgICAgZHJhd2VyTWFzay5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgaWYg
KCFzdGF0ZS5idXN5KSBjbG9zZURyYXdlcigpOyB9KTsKICAgICAgJCgnI2QtY2xvc2UnKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgaWYgKCFzdGF0ZS5idXN5KSBjbG9zZURyYXdl
cigpOyB9KTsKICAgICAgJCgnI2QtZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiB7ICQoJyNkLWV4cCcpLnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsK
ICAgICAgZG9jdW1lbnQuYWRkRXZlbnRMaXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewogICAgICAg
IGlmIChlLmtleSA9PT0gJ0VzY2FwZScpIHsKICAgICAgICAgIGlmIChkcC5vcGVuKSB7CiAgICAg
ICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7
CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIGlmICghc3RhdGUuYnVz
eSAmJiBzdGF0ZS5kcmF3ZXJVc2VyICE9PSBudWxsICYmICFyZXNldERpYWxvZy5vcGVuICYmICFk
ZWxldGVEaWFsb2cub3BlbiAmJiAhcmVzZXRSZXN1bHREaWFsb2cub3BlbikgewogICAgICAgICAg
ICBjbG9zZURyYXdlcigpOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgfSk7CgogICAgICBm
dW5jdGlvbiBwYXJzZU1icHNJbnB1dChyYXcpIHsKICAgICAgICBjb25zdCBzID0gU3RyaW5nKHJh
dyA/PyAnJykudHJpbSgpOwogICAgICAgIGlmICghcykgcmV0dXJuIDA7CiAgICAgICAgaWYgKCEv
XlxkKyQvLnRlc3QocykpIHJldHVybiBudWxsOwogICAgICAgIGNvbnN0IG4gPSBOdW1iZXIocyk7
CiAgICAgICAgaWYgKCFOdW1iZXIuaXNTYWZlSW50ZWdlcihuKSB8fCBuIDwgMCB8fCBuID4gMTAw
MDAwKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gbjsKICAgICAgfQoKICAgICAgJCgnI2Ry
YXdlci1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAg
ICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5m
aW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1
c2VyKSByZXR1cm47CiAgICAgICAgbGV0IHBheWxvYWQ7CiAgICAgICAgaWYgKHVzZXIuaXNfYWRt
aW4pIHsKICAgICAgICAgIHBheWxvYWQgPSB7CiAgICAgICAgICAgIG5vdGU6ICQoJyNkLW5vdGUn
KS52YWx1ZS50cmltKCksCiAgICAgICAgICAgIHN1Yl9tb2RlOiAkKCcjZC1tb2RlJykudmFsdWUK
ICAgICAgICAgIH07CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGNvbnN0IGV4cGlyZXNBdCA9
ICQoJyNkLWV4cCcpLnZhbHVlLnRyaW0oKTsKICAgICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9e
XGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgICAgdG9hc3Qo
J+WIsOacn+aXpeacn+agvOW8j+S4jeato+ehru+8jOivt+i+k+WFpSA0IOS9jeW5tOS7ve+8iFlZ
WVktTU0tRETvvIknLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgfQogICAg
ICAgICAgY29uc3QgcXVvdGFHYiA9IE51bWJlcigkKCcjZC1xdW90YScpLnZhbHVlKTsKICAgICAg
ICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhR2IpIHx8IHF1b3RhR2IgPCAwKSB7CiAgICAg
ICAgICAgIHRvYXN0KCfmtYHph4/pmZDpop3lv4XpobvkuLrkuI3lsI/kuo4gMCDnmoTmlbDlrZcn
LCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgfQogICAgICAgICAgY29uc3Qg
ZG93bk1icHMgPSBwYXJzZU1icHNJbnB1dCgkKCcjZC1kb3duLW1icHMnKS52YWx1ZSk7CiAgICAg
ICAgICBjb25zdCB1cE1icHMgPSBwYXJzZU1icHNJbnB1dCgkKCcjZC11cC1tYnBzJykudmFsdWUp
OwogICAgICAgICAgaWYgKGRvd25NYnBzID09PSBudWxsIHx8IHVwTWJwcyA9PT0gbnVsbCkgewog
ICAgICAgICAgICB0b2FzdCgn572R6YCf5LiK6ZmQ6K+35aGr5YaZIDDigJMxMDAwMDAg5LmL6Ze0
55qE5pW05pWw77yIMCDooajnpLrkuI3pmZDpgJ/vvIknLCB0cnVlKTsKICAgICAgICAgICAgcmV0
dXJuOwogICAgICAgICAgfQogICAgICAgICAgcGF5bG9hZCA9IHsKICAgICAgICAgICAgcXVvdGFf
Z2I6IHF1b3RhR2IsCiAgICAgICAgICAgIG5vdGU6ICQoJyNkLW5vdGUnKS52YWx1ZS50cmltKCks
CiAgICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAgICAgc3ViX21vZGU6
ICQoJyNkLW1vZGUnKS52YWx1ZSwKICAgICAgICAgICAgcHJpb3JpdHk6ICQoJyNkLXByaW9yaXR5
JykudmFsdWUgPT09ICd2aXAnID8gJ3ZpcCcgOiAnc3RhbmRhcmQnLAogICAgICAgICAgICBkb3du
X21icHM6IGRvd25NYnBzLAogICAgICAgICAgICB1cF9tYnBzOiB1cE1icHMsCiAgICAgICAgICAg
IGFzc2lnbmVkX2lwczogcmVhZElwUGlja2VyKCQoJyNkLWlwLWxpc3QnKSkKICAgICAgICAgIH07
CiAgICAgICAgfQogICAgICAgIGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNv
ZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3Byb2ZpbGVgLAogICAgICAgICAgJ1BBVENI
JywKICAgICAgICAgIHBheWxvYWQsCiAgICAgICAgICBg5bey5pu05pawICR7dXNlci51c2VybmFt
ZX0g55qE6LWE5paZYCwKICAgICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjZC1zYXZlJyks
CiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJywKICAgICAgICAgICAgb3Zl
cmxheUNvbnRhaW5lcjogZHJhd2VyLAogICAgICAgICAgICBsb2FkaW5nVGl0bGU6ICfmraPlnKjk
v53lrZjotYTmlpnigKYnLAogICAgICAgICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo5YaZ5YWl5pWw
5o2u5bqT5bm25pu05paw55So5oi36K6i6ZiFJywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn
6LWE5paZ5bey5L+d5a2YJywKICAgICAgICAgICAgb25TdWNjZXNzOiAoKSA9PiBjbG9zZURyYXdl
cigpCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAkKCcjZC10b2dnbGUt
YnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29u
c3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3
ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIgfHwgdXNlci5pc19hZG1pbikgcmV0dXJuOwogICAg
ICAgIGNvbnN0IG5leHRFbmFibGVkID0gIXVzZXIuZW5hYmxlZDsKICAgICAgICBjb25zdCByZXMg
PSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVz
ZXIudXNlcm5hbWUpfS9zdGF0dXNgLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsgZW5h
YmxlZDogbmV4dEVuYWJsZWQgfSwKICAgICAgICAgIGDnlKjmiLcgJHt1c2VyLnVzZXJuYW1lfSDl
t7Ike25leHRFbmFibGVkID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gLAogICAgICAgICAgewogICAg
ICAgICAgICBidG46ICQoJyNkLXRvZ2dsZS1idG4nKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6
IG5leHRFbmFibGVkID8gJ+WQr+eUqOS4reKApicgOiAn5YGc55So5Lit4oCmJwogICAgICAgICAg
fQogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgewogICAgICAgICAgY29uc3QgdXBkYXRlZCA9
IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSB1c2VyLnVzZXJuYW1lKTsKICAg
ICAgICAgIGlmICh1cGRhdGVkKSAkKCcjZC10b2dnbGUtYnRuJykudGV4dENvbnRlbnQgPSB1cGRh
dGVkLmVuYWJsZWQgPyAn5YGc55So6K+l55So5oi3JyA6ICflkK/nlKjor6XnlKjmiLcnOwogICAg
ICAgIH0KICAgICAgfSk7CgogICAgICAkKCcjZC1yZXNldC1idG4nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1
ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlciB8
fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgJCgnI3Jlc2V0LWNvcHknKS50ZXh0Q29u
dGVudCA9IGDnoa7orqTph43nva4gJHt1c2VyLnVzZXJuYW1lfSDnmoTorqLpmIXlnLDlnYDkuI7o
ioLngrnlr4bnoIHlkJfvvJ/ph43nva7lkI7ml6forqLpmIXpk77mjqXlkozml6flr4bnoIHlsIbn
q4vljbPlpLHmlYjvvIzlt7Lov57mjqXorr7lpIfkvJrpqazkuIrmlq3nvZHjgIJgOwogICAgICAg
IHJlc2V0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNyZXNldC1jb25m
aXJtJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29u
c3QgdXNlcm5hbWUgPSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5hbWUpIHJl
dHVybjsKICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJ
Q29tcG9uZW50KHVzZXJuYW1lKX0vcmVzZXQtY3JlZGVudGlhbHNgLAogICAgICAgICAgJ1BPU1Qn
LAogICAgICAgICAge30sCiAgICAgICAgICAnJywKICAgICAgICAgIHsKICAgICAgICAgICAgYnRu
OiAkKCcjcmVzZXQtY29uZmlybScpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+mHjee9ruS4
reKApicsCiAgICAgICAgICAgIG92ZXJsYXlDb250YWluZXI6IHJlc2V0RGlhbG9nLAogICAgICAg
ICAgICBsb2FkaW5nVGl0bGU6ICfmraPlnKjph43nva7lh63mja7igKYnLAogICAgICAgICAgICBs
b2FkaW5nU3ViOiAn5q2j5Zyo6L2u5o2i6K6i6ZiF5Luk54mM5LiO6IqC54K55a+G56CBJywKICAg
ICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn5Yet5o2u5bey6YeN572uJywKICAgICAgICAgICAgb25T
dWNjZXNzOiBhc3luYyByZXMgPT4gewogICAgICAgICAgICAgIGF3YWl0IHNtb290aENsb3NlRGlh
bG9nKHJlc2V0RGlhbG9nKTsKICAgICAgICAgICAgICBzdGF0ZS5yZXNldFJlc3VsdFVybCA9IHJl
cy5zdWJzY3JpcHRpb24gfHwgJyc7CiAgICAgICAgICAgICAgJCgnI3Jlc2V0LXJlc3VsdC1jb3B5
JykudGV4dENvbnRlbnQgPSBg5bey6YeN572uICR7dXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOS4
juiKgueCueWvhuegge+8jOaXp+WHreivgeW3sueri+WNs+WkseaViOOAgmA7CiAgICAgICAgICAg
ICAgJCgnI3Jlc2V0LXJlc3VsdC11cmwnKS50ZXh0Q29udGVudCA9IHN0YXRlLnJlc2V0UmVzdWx0
VXJsOwogICAgICAgICAgICAgIGlmIChzdGF0ZS5yZXNldFJlc3VsdFVybCkgewogICAgICAgICAg
ICAgICAgYXdhaXQgY29weVRleHQoc3RhdGUucmVzZXRSZXN1bHRVcmwsIGAke3VzZXJuYW1lfSDn
moTmlrDorqLpmIXlnLDlnYDlt7Loh6rliqjlpI3liLZgKTsKICAgICAgICAgICAgICB9IGVsc2Ug
ewogICAgICAgICAgICAgICAgdG9hc3QoYCR7dXNlcm5hbWV9IOeahOiuoumYheS4juWvhueggeW3
sumHjee9rmApOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgICByZXNldFJlc3VsdERpYWxv
Zy5zaG93TW9kYWwoKTsKICAgICAgICAgICAgfQogICAgICAgICAgfQogICAgICAgICk7CiAgICAg
IH0pOwoKICAgICAgJCgnI3Jlc2V0LXJlc3VsdC1jb3B5LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgKCkgPT4gewogICAgICAgIGlmIChzdGF0ZS5yZXNldFJlc3VsdFVybCkgY29weVRl
eHQoc3RhdGUucmVzZXRSZXN1bHRVcmwsICfmlrDorqLpmIXlnLDlnYDlt7LlpI3liLYnKTsKICAg
ICAgfSk7CgogICAgICAkKCcjZC1kZWxldGUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVz
ZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIgfHwgdXNlci5p
c19hZG1pbikgcmV0dXJuOwogICAgICAgICQoJyNkZWxldGUtY29weScpLnRleHRDb250ZW50ID0g
YOWIoOmZpCAke3VzZXIudXNlcm5hbWV9IOWQju+8jOWFtuiuoumYheWcsOWdgOWSjCBIeXN0ZXJp
YTIgLyBUVUlDIOWHreaNruWwhueri+WNs+WkseaViO+8jOatpOaTjeS9nOS4jeWPr+aSpOmUgOOA
gmA7CiAgICAgICAgZGVsZXRlRGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQo
JyNkZWxldGUtY29uZmlybScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4g
ewogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gc3RhdGUuZHJhd2VyVXNlcjsKICAgICAgICBpZiAo
IXVzZXJuYW1lKSByZXR1cm47CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vy
cy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9YCwKICAgICAgICAgICdERUxFVEUnLAog
ICAgICAgICAgdW5kZWZpbmVkLAogICAgICAgICAgYOeUqOaItyAke3VzZXJuYW1lfSDlt7LliKDp
maRgLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNkZWxldGUtY29uZmlybScpLAog
ICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+WIoOmZpOS4reKApicsCiAgICAgICAgICAgIG92ZXJs
YXlDb250YWluZXI6IGRlbGV0ZURpYWxvZywKICAgICAgICAgICAgbG9hZGluZ1RpdGxlOiBg5q2j
5Zyo5Yig6ZmkICR7dXNlcm5hbWV94oCmYCwKICAgICAgICAgICAgbG9hZGluZ1N1YjogJ+ato+Wc
qOa4heeQhuaVsOaNruW6k+iusOW9leW5tuWbnuaUtuerr+WPoycsCiAgICAgICAgICAgIHN1Y2Nl
c3NUaXRsZTogJ+eUqOaIt+W3suWIoOmZpCcsCiAgICAgICAgICAgIG9uU3VjY2VzczogYXN5bmMg
KCkgPT4gewogICAgICAgICAgICAgIGF3YWl0IHNtb290aENsb3NlRGlhbG9nKGRlbGV0ZURpYWxv
Zyk7CiAgICAgICAgICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICAgICAgfQogICAgICAgICAg
fQogICAgICAgICk7CiAgICAgIH0pOwoKICAgICAgLyogQ2FyZCAmIFRhYmxlIENsaWNrIERlbGVn
YXRpb24gKi8KICAgICAgZnVuY3Rpb24gaGFuZGxlVXNlckFjdGlvbihlKSB7CiAgICAgICAgY29u
c3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtYWN0aW9uXScpOwogICAgICAgIGlmICgh
YnRuKSByZXR1cm47CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1
LnVzZXJuYW1lID09PSBidG4uZGF0YXNldC51c2VyKTsKICAgICAgICBpZiAoIXVzZXIpIHJldHVy
bjsKICAgICAgICBpZiAoYnRuLmRhdGFzZXQuYWN0aW9uID09PSAnY29weScpIHsKICAgICAgICAg
IGNvcHlUZXh0KHVzZXIuc3Vic2NyaXB0aW9uLCBgJHt1c2VyLnVzZXJuYW1lfSDnmoTorqLpmIXl
nLDlnYDlt7LlpI3liLZgKTsKICAgICAgICB9IGVsc2UgaWYgKGJ0bi5kYXRhc2V0LmFjdGlvbiA9
PT0gJ21hbmFnZScpIHsKICAgICAgICAgIG9wZW5EcmF3ZXIodXNlcik7CiAgICAgICAgfQogICAg
ICB9CiAgICAgIGFkbWluWm9uZS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGhhbmRsZVVzZXJB
Y3Rpb24pOwogICAgICBjYXJkc0JveC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGhhbmRsZVVz
ZXJBY3Rpb24pOwogICAgICB0YWJsZUJvZHkuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBoYW5k
bGVVc2VyQWN0aW9uKTsKCiAgICAgIC8qIENyZWF0ZSBVc2VyIERpYWxvZyAqLwogICAgICAkJCgn
LnByZXNldC1yb3dbZGF0YS1zcGVlZC10YXJnZXRdJykuZm9yRWFjaChyb3cgPT4gewogICAgICAg
IHJvdy5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgICAgY29uc3QgYnRu
ID0gZS50YXJnZXQuY2xvc2VzdCgnLnByZXNldC1jaGlwJyk7CiAgICAgICAgICBpZiAoIWJ0bikg
cmV0dXJuOwogICAgICAgICAgY29uc3QgcHJlZml4ID0gcm93LmRhdGFzZXQuc3BlZWRUYXJnZXQ7
CiAgICAgICAgICBjb25zdCBkb3duRWwgPSAkKGAjJHtwcmVmaXh9LWRvd24tbWJwc2ApOwogICAg
ICAgICAgY29uc3QgdXBFbCA9ICQoYCMke3ByZWZpeH0tdXAtbWJwc2ApOwogICAgICAgICAgaWYg
KGRvd25FbCkgZG93bkVsLnZhbHVlID0gYnRuLmRhdGFzZXQuZG93biB8fCAnMCc7CiAgICAgICAg
ICBpZiAodXBFbCkgdXBFbC52YWx1ZSA9IGJ0bi5kYXRhc2V0LnVwIHx8ICcwJzsKICAgICAgICB9
KTsKICAgICAgfSk7CgogICAgICAkKCcjYWRkLXVzZXItYnRuJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCAoKSA9PiB7CiAgICAgICAgJCgnI2MtdXNlcm5hbWUnKS52YWx1ZSA9ICcnOwogICAg
ICAgICQoJyNjLXF1b3RhJykudmFsdWUgPSAnMTAwJzsKICAgICAgICAkKCcjYy1ub3RlJykudmFs
dWUgPSAnJzsKICAgICAgICAkKCcjYy1tb2RlJykudmFsdWUgPSAnY2FtcHVzJzsKICAgICAgICAk
KCcjYy1wcmlvcml0eScpLnZhbHVlID0gJ3N0YW5kYXJkJzsKICAgICAgICAkKCcjYy1leHAnKS52
YWx1ZSA9ICcnOwogICAgICAgICQoJyNjLWRvd24tbWJwcycpLnZhbHVlID0gJzAnOwogICAgICAg
ICQoJyNjLXVwLW1icHMnKS52YWx1ZSA9ICcwJzsKICAgICAgICByZW5kZXJJcFBpY2tlcigkKCcj
Yy1pcC1saXN0JyksIFtdKTsKICAgICAgICBjcmVhdGVEaWFsb2cuc2hvd01vZGFsKCk7CiAgICAg
ICAgJCgnI2MtdXNlcm5hbWUnKS5mb2N1cygpOwogICAgICB9KTsKICAgICAgJCgnI2MtZXhwLWNs
ZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7ICQoJyNjLWV4cCcpLnZhbHVl
ID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAgJCgnI2NyZWF0ZS1mb3JtJykuYWRk
RXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVm
YXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gJCgnI2MtdXNlcm5hbWUnKS52YWx1ZS50
cmltKCk7CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gJCgnI2MtZXhwJykudmFsdWUudHJpbSgp
OwogICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4
cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7v
vIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHF1b3RhR2IgPSBOdW1iZXIoJCgnI2Mt
cXVvdGEnKS52YWx1ZSk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocXVvdGFHYikgfHwg
cXVvdGFHYiA8IDApIHsKICAgICAgICAgIHRvYXN0KCfmtYHph4/pmZDpop3lv4XpobvkuLrkuI3l
sI/kuo4gMCDnmoTmlbDlrZcnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
ICAgICAgY29uc3QgZG93bk1icHMgPSBwYXJzZU1icHNJbnB1dCgkKCcjYy1kb3duLW1icHMnKS52
YWx1ZSk7CiAgICAgICAgY29uc3QgdXBNYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2MtdXAtbWJw
cycpLnZhbHVlKTsKICAgICAgICBpZiAoZG93bk1icHMgPT09IG51bGwgfHwgdXBNYnBzID09PSBu
dWxsKSB7CiAgICAgICAgICB0b2FzdCgn572R6YCf5LiK6ZmQ6K+35aGr5YaZIDDigJMxMDAwMDAg
5LmL6Ze055qE5pW05pWw77yIMCDooajnpLrkuI3pmZDpgJ/vvIknLCB0cnVlKTsKICAgICAgICAg
IHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcGF5bG9hZCA9IHsKICAgICAgICAgIHVz
ZXJuYW1lLAogICAgICAgICAgcXVvdGFfZ2I6IHF1b3RhR2IsCiAgICAgICAgICBub3RlOiAkKCcj
Yy1ub3RlJykudmFsdWUudHJpbSgpLAogICAgICAgICAgZXhwaXJlc19hdDogZXhwaXJlc0F0LAog
ICAgICAgICAgc3ViX21vZGU6ICQoJyNjLW1vZGUnKS52YWx1ZSwKICAgICAgICAgIHByaW9yaXR5
OiAkKCcjYy1wcmlvcml0eScpLnZhbHVlID09PSAndmlwJyA/ICd2aXAnIDogJ3N0YW5kYXJkJywK
ICAgICAgICAgIGRvd25fbWJwczogZG93bk1icHMsCiAgICAgICAgICB1cF9tYnBzOiB1cE1icHMs
CiAgICAgICAgICBhc3NpZ25lZF9pcHM6IHJlYWRJcFBpY2tlcigkKCcjYy1pcC1saXN0JykpCiAg
ICAgICAgfTsKICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3VzZXJzJywKICAgICAg
ICAgICdQT1NUJywKICAgICAgICAgIHBheWxvYWQsCiAgICAgICAgICBg55So5oi3ICR7dXNlcm5h
bWV9IOW3suWIm+W7umAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2Mtc3VibWl0
JyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5Yib5bu65Lit4oCmJywKICAgICAgICAgICAg
b3ZlcmxheUNvbnRhaW5lcjogY3JlYXRlRGlhbG9nLAogICAgICAgICAgICBsb2FkaW5nVGl0bGU6
IGDmraPlnKjliJvlu7ogJHt1c2VybmFtZX3igKZgLAogICAgICAgICAgICBsb2FkaW5nU3ViOiAn
5q2j5Zyo5YaZ5YWl5pWw5o2u5bqT5bm255Sf5oiQ5Y+M5Y2P6K6u6IqC54K55LiO6K6i6ZiFJywK
ICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So5oi35bey5Yib5bu6JywKICAgICAgICAgICAg
b25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAgICAgICAgICAgYXdhaXQgc21vb3RoQ2xvc2VE
aWFsb2coY3JlYXRlRGlhbG9nKTsKICAgICAgICAgICAgfQogICAgICAgICAgfQogICAgICAgICk7
CiAgICAgIH0pOwoKICAgICAgLyogRGlhbG9nIGNsb3NlIGJ1dHRvbnMgKi8KICAgICAgJCQoJ1tk
YXRhLWNsb3NlXScpLmZvckVhY2goYnRuID0+IHsKICAgICAgICBidG4uYWRkRXZlbnRMaXN0ZW5l
cignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuOwogICAg
ICAgICAgY29uc3QgZGxnID0gJChgIyR7YnRuLmRhdGFzZXQuY2xvc2V9YCk7CiAgICAgICAgICBp
ZiAoZGxnICYmIGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsKICAgICAgICB9KTsKICAgICAgfSk7Cgog
ICAgICAvKiBTZXR0aW5ncyBGb3JtICovCiAgICAgIGZ1bmN0aW9uIHN5bmNBdXRvRGlzYWJsZVN3
aXRjaCgpIHsKICAgICAgICBjb25zdCBzdyA9ICQoJyNzZXQtYXV0by1kaXNhYmxlJyk7CiAgICAg
ICAgc3cuY2xhc3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0ZS5hdXRvRGlzYWJsZSk7CiAgICAgICAg
c3cuc2V0QXR0cmlidXRlKCdhcmlhLWNoZWNrZWQnLCBTdHJpbmcoc3RhdGUuYXV0b0Rpc2FibGUp
KTsKICAgICAgfQogICAgICAkKCcjc2V0LWF1dG8tZGlzYWJsZScpLmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gIXN0YXRlLmF1dG9E
aXNhYmxlOwogICAgICAgIHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNB
dXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICB9KTsKICAgICAgJCgnI3NldC1xdW90YS10YicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4geyBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1
ZTsgfSk7CiAgICAgICQoJyNzZXQtcmVzZXQtZGF5JykuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQn
LCAoKSA9PiB7IHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOyB9KTsKCiAgICAgICQoJyNzZXR0
aW5ncy1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAg
ICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHF1b3RhVGIgPSBOdW1iZXIoJCgn
I3NldC1xdW90YS10YicpLnZhbHVlKTsKICAgICAgICBjb25zdCByZXNldERheVJhdyA9ICQoJyNz
ZXQtcmVzZXQtZGF5JykudmFsdWUudHJpbSgpOwogICAgICAgIGNvbnN0IHJlc2V0RGF5ID0gL15c
ZCskLy50ZXN0KHJlc2V0RGF5UmF3KSA/IE51bWJlcihyZXNldERheVJhdykgOiBOYU47CiAgICAg
ICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocXVvdGFUYikgfHwgcXVvdGFUYiA8PSAwKSB7CiAgICAg
ICAgICB0b2FzdCgn5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ5b+F6aG75aSn5LqOIDAnLCB0cnVl
KTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKCFOdW1iZXIuaXNJbnRl
Z2VyKHJlc2V0RGF5KSB8fCByZXNldERheSA8IDEgfHwgcmVzZXREYXkgPiAzMSkgewogICAgICAg
ICAgdG9hc3QoJ+i0puWNlemHjee9ruaXpeW/hemhu+S4uiAx4oCTMzEg5LmL6Ze055qE5pW05pWw
JywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHJlcyA9
IGF3YWl0IG11dGF0ZSgKICAgICAgICAgICcvc2VydmVyLXF1b3RhJywKICAgICAgICAgICdQQVRD
SCcsCiAgICAgICAgICB7CiAgICAgICAgICAgIHF1b3RhX3RiOiBxdW90YVRiLAogICAgICAgICAg
ICBiaWxsaW5nX3Jlc2V0X2RheTogcmVzZXREYXksCiAgICAgICAgICAgIGF1dG9fZGlzYWJsZV9v
dmVyX3F1b3RhOiBzdGF0ZS5hdXRvRGlzYWJsZQogICAgICAgICAgfSwKICAgICAgICAgICfotKbl
jZXkuI7phY3pop3orr7nva7lt7Lkv53lrZgnLAogICAgICAgICAgewogICAgICAgICAgICBidG46
ICQoJyNzZXR0aW5ncy1zdWJtaXQnKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfkv53lrZjk
uK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSBzdGF0ZS5zZXR0
aW5nc0RpcnR5ID0gZmFsc2U7CiAgICAgIH0pOwoKICAgICAgLyogUW9TIFNldHRpbmdzIEZvcm0g
Ki8KICAgICAgZnVuY3Rpb24gc3luY1Fvc1N3aXRjaCgpIHsKICAgICAgICBjb25zdCBzdyA9ICQo
JyNzZXQtcW9zLWVuYWJsZWQnKTsKICAgICAgICBpZiAoIXN3KSByZXR1cm47CiAgICAgICAgc3cu
Y2xhc3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0ZS5xb3NFbmFibGVkKTsKICAgICAgICBzdy5zZXRB
dHRyaWJ1dGUoJ2FyaWEtY2hlY2tlZCcsIFN0cmluZyhzdGF0ZS5xb3NFbmFibGVkKSk7CiAgICAg
IH0KICAgICAgZnVuY3Rpb24gc3luY1Fvc1Byb2ZpbGVCdXR0b25zKCkgewogICAgICAgICQkKCcj
cW9zLXByb2ZpbGVzIGJ1dHRvbltkYXRhLXFvcy1wcm9maWxlXScpLmZvckVhY2goYnRuID0+IHsK
ICAgICAgICAgIGJ0bi5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBidG4uZGF0YXNldC5xb3NQ
cm9maWxlID09PSBzdGF0ZS5xb3NQcm9maWxlKTsKICAgICAgICB9KTsKICAgICAgfQogICAgICBm
dW5jdGlvbiBzeW5jUW9zVmlzdWFscygpIHsKICAgICAgICBjb25zdCBiYWRnZSA9ICQoJyNxb3Mt
dGMtYmFkZ2UnKTsKICAgICAgICBpZiAoYmFkZ2UpIHsKICAgICAgICAgIGlmIChzdGF0ZS50Y1N1
cHBvcnRlZCkgewogICAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZ29vZCc7CiAg
ICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+WGheaguCB0YyDlt7LlsLHnu6onOwogICAg
ICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIHdhcm4n
OwogICAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfku4XmlK/mjIEgSHkyIOWNj+iurumZ
kOmAnyc7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIGNvbnN0IHcgPSBzdGF0ZS5xb3NX
ZWlnaHRzIHx8IHsgYWRtaW46IDQ1LCB2aXA6IDM1LCBzdGFuZGFyZDogMjAgfTsKICAgICAgICBj
b25zdCBhID0gTWF0aC5tYXgoMCwgTnVtYmVyKHcuYWRtaW4gfHwgNDUpKTsKICAgICAgICBjb25z
dCB2ID0gTWF0aC5tYXgoMCwgTnVtYmVyKHcudmlwIHx8IDM1KSk7CiAgICAgICAgY29uc3QgcyA9
IE1hdGgubWF4KDAsIE51bWJlcih3LnN0YW5kYXJkIHx8IDIwKSk7CiAgICAgICAgY29uc3Qgc3Vt
ID0gTWF0aC5tYXgoMSwgYSArIHYgKyBzKTsKICAgICAgICAkKCcjcW9zLXNlZy1hZG1pbicpLnN0
eWxlLndpZHRoID0gYCR7KGEgLyBzdW0gKiAxMDApLnRvRml4ZWQoMSl9JWA7CiAgICAgICAgJCgn
I3Fvcy1zZWctdmlwJykuc3R5bGUud2lkdGggPSBgJHsodiAvIHN1bSAqIDEwMCkudG9GaXhlZCgx
KX0lYDsKICAgICAgICAkKCcjcW9zLXNlZy1zdGQnKS5zdHlsZS53aWR0aCA9IGAkeyhzIC8gc3Vt
ICogMTAwKS50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNxb3MtbGJsLWFkbWluJykudGV4dENv
bnRlbnQgPSBg566h55CG5ZGYICR7YX0lIChwcmlvIDApYDsKICAgICAgICAkKCcjcW9zLWxibC12
aXAnKS50ZXh0Q29udGVudCA9IGDpq5jnuqcgJHt2fSUgKHByaW8gMSlgOwogICAgICAgICQoJyNx
b3MtbGJsLXN0ZCcpLnRleHRDb250ZW50ID0gYOaZrumAmiAke3N9JSAocHJpbyAyKWA7CiAgICAg
IH0KICAgICAgJCgnI3NldC1xb3MtZW5hYmxlZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gewogICAgICAgIHN0YXRlLnFvc0VuYWJsZWQgPSAhc3RhdGUucW9zRW5hYmxlZDsKICAg
ICAgICBzdGF0ZS5xb3NEaXJ0eSA9IHRydWU7CiAgICAgICAgc3luY1Fvc1N3aXRjaCgpOwogICAg
ICB9KTsKICAgICAgJCgnI3NldC1xb3MtbWJwcycpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0Jywg
KCkgPT4geyBzdGF0ZS5xb3NEaXJ0eSA9IHRydWU7IH0pOwogICAgICAkKCcjcW9zLXByZXNldHMn
KS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUu
dGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbltkYXRhLXFvcy1tYnBzXScpOwogICAgICAgIGlmICghYnRu
KSByZXR1cm47CiAgICAgICAgJCgnI3NldC1xb3MtbWJwcycpLnZhbHVlID0gYnRuLmRhdGFzZXQu
cW9zTWJwczsKICAgICAgICBzdGF0ZS5xb3NEaXJ0eSA9IHRydWU7CiAgICAgIH0pOwogICAgICAk
KCcjcW9zLXByb2ZpbGVzJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAg
ICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b25bZGF0YS1xb3MtcHJvZmlsZV0n
KTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGNvbnN0IHByb2YgPSBidG4uZGF0
YXNldC5xb3NQcm9maWxlOwogICAgICAgIGlmICghUU9TX1BST0ZJTEVTW3Byb2ZdKSByZXR1cm47
CiAgICAgICAgc3RhdGUucW9zUHJvZmlsZSA9IHByb2Y7CiAgICAgICAgc3RhdGUucW9zV2VpZ2h0
cyA9IHsKICAgICAgICAgIGFkbWluOiBRT1NfUFJPRklMRVNbcHJvZl0uYWRtaW4sCiAgICAgICAg
ICB2aXA6IFFPU19QUk9GSUxFU1twcm9mXS52aXAsCiAgICAgICAgICBzdGFuZGFyZDogUU9TX1BS
T0ZJTEVTW3Byb2ZdLnN0YW5kYXJkCiAgICAgICAgfTsKICAgICAgICBzdGF0ZS5xb3NEaXJ0eSA9
IHRydWU7CiAgICAgICAgc3luY1Fvc1Byb2ZpbGVCdXR0b25zKCk7CiAgICAgICAgc3luY1Fvc1Zp
c3VhbHMoKTsKICAgICAgfSk7CiAgICAgICQoJyNxb3MtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIo
J3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAg
ICBjb25zdCByYXcgPSAkKCcjc2V0LXFvcy1tYnBzJykudmFsdWUudHJpbSgpOwogICAgICAgIGNv
bnN0IHFvc01icHMgPSAvXlxkKyQvLnRlc3QocmF3KSA/IE51bWJlcihyYXcpIDogTmFOOwogICAg
ICAgIGlmICghTnVtYmVyLmlzSW50ZWdlcihxb3NNYnBzKSB8fCBxb3NNYnBzIDwgMTAgfHwgcW9z
TWJwcyA+IDEwMDAwKSB7CiAgICAgICAgICB0b2FzdCgn5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a69
5Z+65YeG5b+F6aG75Li6IDEw4oCTMTAwMDAg5LmL6Ze055qE5pW05pWw77yITWJwc++8iScsIHRy
dWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCByZXMgPSBhd2Fp
dCBtdXRhdGUoCiAgICAgICAgICAnL3NlcnZlci1xdW90YScsCiAgICAgICAgICAnUEFUQ0gnLAog
ICAgICAgICAgewogICAgICAgICAgICBxb3NfZW5hYmxlZDogc3RhdGUucW9zRW5hYmxlZCwKICAg
ICAgICAgICAgcW9zX3RvdGFsX21icHM6IHFvc01icHMsCiAgICAgICAgICAgIHFvc19wcm9maWxl
OiBzdGF0ZS5xb3NQcm9maWxlCiAgICAgICAgICB9LAogICAgICAgICAgJ1FvUyDmtYHph4/liIbn
uqforr7nva7lt7Lkv53lrZgnLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNxb3Mt
c3VibWl0JyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJwogICAgICAg
ICAgfQogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgc3RhdGUucW9zRGlydHkgPSBmYWxzZTsK
ICAgICAgfSk7CgogICAgICAvKiBTZXJ2ZXIgSGVhbHRoICg1cyBpbmRlcGVuZGVudCBwb2xsaW5n
IHZpYSBHRVQgYXBpL3N5c3RlbSkgKi8KICAgICAgZnVuY3Rpb24gZm9ybWF0VXB0aW1lKHNlYykg
ewogICAgICAgIGlmIChzZWMgPT09IG51bGwgfHwgc2VjID09PSB1bmRlZmluZWQgfHwgIU51bWJl
ci5pc0Zpbml0ZShOdW1iZXIoc2VjKSkgfHwgTnVtYmVyKHNlYykgPCAwKSByZXR1cm4gJ+KAlCc7
CiAgICAgICAgY29uc3QgdG90YWwgPSBNYXRoLmZsb29yKE51bWJlcihzZWMpKTsKICAgICAgICBj
b25zdCBkID0gTWF0aC5mbG9vcih0b3RhbCAvIDg2NDAwKTsKICAgICAgICBjb25zdCBoID0gTWF0
aC5mbG9vcigodG90YWwgJSA4NjQwMCkgLyAzNjAwKTsKICAgICAgICBjb25zdCBtID0gTWF0aC5m
bG9vcigodG90YWwgJSAzNjAwKSAvIDYwKTsKICAgICAgICBjb25zdCBzID0gdG90YWwgJSA2MDsK
ICAgICAgICBpZiAoZCA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7ZH3lpKkgJHtofeWwj+aXtiAk
e2195YiGYDsKICAgICAgICBpZiAoaCA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7aH3lsI/ml7Yg
JHttfeWIhmA7CiAgICAgICAgaWYgKG0gPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2195YiGICR7
c33np5JgOwogICAgICAgIHJldHVybiBg5bey6L+Q6KGMICR7c33np5JgOwogICAgICB9CgogICAg
ICBmdW5jdGlvbiBzZXRTeXNCYXIodmFsSWQsIGJhcklkLCBwY3QpIHsKICAgICAgICBjb25zdCB2
YWxFbCA9ICQodmFsSWQpOwogICAgICAgIGNvbnN0IGJhckVsID0gJChiYXJJZCk7CiAgICAgICAg
aWYgKHBjdCA9PT0gbnVsbCB8fCBwY3QgPT09IHVuZGVmaW5lZCB8fCAhTnVtYmVyLmlzRmluaXRl
KE51bWJlcihwY3QpKSkgewogICAgICAgICAgdmFsRWwudGV4dENvbnRlbnQgPSAn4oCUJzsKICAg
ICAgICAgIGJhckVsLnN0eWxlLndpZHRoID0gJzAlJzsKICAgICAgICAgIGJhckVsLmNsYXNzTmFt
ZSA9ICcnOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBuID0gTWF0
aC5tYXgoMCwgTWF0aC5taW4oMTAwLCBOdW1iZXIocGN0KSkpOwogICAgICAgIHZhbEVsLnRleHRD
b250ZW50ID0gYCR7bi50b0ZpeGVkKDEpfSVgOwogICAgICAgIGJhckVsLnN0eWxlLndpZHRoID0g
YCR7bi50b0ZpeGVkKDEpfSVgOwogICAgICAgIGJhckVsLmNsYXNzTmFtZSA9IG4gPj0gOTAgPyAn
ZGFuZ2VyJyA6IG4gPj0gNzUgPyAnd2FybicgOiAnJzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
cmVuZGVyU3lzdGVtKGRhdGEpIHsKICAgICAgICBjb25zdCBzYiA9IGRhdGEuc2luZ19ib3ggfHwg
e307CiAgICAgICAgY29uc3QgYmFkZ2UgPSAkKCcjc3lzLXN0YXR1cy1iYWRnZScpOwogICAgICAg
IGNvbnN0IHN0ID0gU3RyaW5nKHNiLmFjdGl2ZV9zdGF0ZSB8fCAndW5rbm93bicpOwogICAgICAg
IGlmIChzdCA9PT0gJ2FjdGl2ZScpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRn
ZSBnb29kJzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+i/kOihjOS4rSc7CiAgICAg
ICAgfSBlbHNlIGlmIChzdCA9PT0gJ2RyeS1ydW4nKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05h
bWUgPSAnYmFkZ2UgYWNjZW50JzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+aymeeb
kumihOiniCc7CiAgICAgICAgfSBlbHNlIGlmIChzdCA9PT0gJ2luYWN0aXZlJyB8fCBzdCA9PT0g
J2ZhaWxlZCcgfHwgc3QgPT09ICdkZWFjdGl2YXRpbmcnKSB7CiAgICAgICAgICBiYWRnZS5jbGFz
c05hbWUgPSAnYmFkZ2UgZGFuZ2VyJzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+W3
suWBnOatoic7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdi
YWRnZSc7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9IHN0ID09PSAndW5rbm93bicgPyAn
54q25oCB5pyq55+lJyA6IHN0OwogICAgICAgIH0KICAgICAgICAkKCcjc3lzLXVwdGltZScpLnRl
eHRDb250ZW50ID0gZm9ybWF0VXB0aW1lKHNiLnVwdGltZV9zZWNvbmRzKTsKICAgICAgICBzZXRT
eXNCYXIoJyNzeXMtY3B1LXZhbCcsICcjc3lzLWNwdS1iYXInLCBkYXRhLmNwdV9wZXJjZW50KTsK
ICAgICAgICBzZXRTeXNCYXIoJyNzeXMtbWVtLXZhbCcsICcjc3lzLW1lbS1iYXInLCBkYXRhLm1l
bW9yeSA/IGRhdGEubWVtb3J5LnBlcmNlbnQgOiBudWxsKTsKICAgICAgICBzZXRTeXNCYXIoJyNz
eXMtZGlzay12YWwnLCAnI3N5cy1kaXNrLWJhcicsIGRhdGEuZGlzayA/IGRhdGEuZGlzay5wZXJj
ZW50IDogbnVsbCk7CgogICAgICAgIGNvbnN0IHBhcnRzID0gW107CiAgICAgICAgaWYgKGRhdGEu
bWVtb3J5ICYmIGRhdGEubWVtb3J5LnRvdGFsX2J5dGVzKSB7CiAgICAgICAgICBwYXJ0cy5wdXNo
KGDlhoXlrZggJHtmb3JtYXRCeXRlcyhkYXRhLm1lbW9yeS51c2VkX2J5dGVzKX0gLyAke2Zvcm1h
dEJ5dGVzKGRhdGEubWVtb3J5LnRvdGFsX2J5dGVzKX1gKTsKICAgICAgICB9CiAgICAgICAgaWYg
KGRhdGEuZGlzayAmJiBkYXRhLmRpc2sudG90YWxfYnl0ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1
c2goYOejgeebmCAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlzay51c2VkX2J5dGVzKX0gLyAke2Zvcm1h
dEJ5dGVzKGRhdGEuZGlzay50b3RhbF9ieXRlcyl9YCk7CiAgICAgICAgfQogICAgICAgICQoJyNz
eXMtZGV0YWlsJykudGV4dENvbnRlbnQgPSBwYXJ0cy5sZW5ndGgKICAgICAgICAgID8gYCR7cGFy
dHMuam9pbignIMK3ICcpfSDCtyDmr48gNSDnp5LliLfmlrBgCiAgICAgICAgICA6IChzdCA9PT0g
J2RyeS1ydW4nID8gJ+aymeebkumihOiniOaooeW8j++8iOaXoOWuv+S4u+acuui1hOa6kOaVsOaN
ru+8iScgOiAn5b2T5YmN546v5aKD5pqC5LiN5pSv5oyB5Li75py66LWE5rqQ6YeH6ZuGJyk7CiAg
ICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWRTeXN0ZW0oKSB7CiAgICAgICAgaWYgKHN0
YXRlLnN5c0xvYWRpbmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5zeXNMb2FkaW5nID0gdHJ1ZTsK
ICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9zeXN0
ZW0nKTsKICAgICAgICAgIHJlbmRlclN5c3RlbShkYXRhKTsKICAgICAgICB9IGNhdGNoIChfKSB7
CiAgICAgICAgICAkKCcjc3lzLWRldGFpbCcpLnRleHRDb250ZW50ID0gJ+WBpeW6t+ebkeaOp+aa
guaXtuS4jeWPr+eUqO+8jOWwhuiHquWKqOmHjeivleKApic7CiAgICAgICAgfSBmaW5hbGx5IHsK
ICAgICAgICAgIHN0YXRlLnN5c0xvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAg
ICAgIC8qIERpcmVjdCBSdWxlcyAoTGVmdC1SaWdodCBTcGxpdCBQYW5lICsgZVRMRCsxIE5vcm1h
bGl6YXRpb24pICovCiAgICAgIGNvbnN0IE1VTFRJX1BBUlRfU1VGRklYRVMgPSBuZXcgU2V0KFsK
ICAgICAgICAnZWR1LmNuJywgJ2dvdi5jbicsICdjb20uY24nLCAnbmV0LmNuJywgJ29yZy5jbics
ICdhYy5jbicsICdtaWwuY24nLAogICAgICAgICdjby51aycsICdhYy51aycsICdvcmcudWsnLCAn
Z292LnVrJywKICAgICAgICAnY28uanAnLCAnYWMuanAnLCAnbmUuanAnLCAnb3IuanAnLCAnZ28u
anAnLAogICAgICAgICdjb20uaGsnLCAnZWR1LmhrJywgJ2dvdi5oaycsICdvcmcuaGsnLAogICAg
ICAgICdjb20udHcnLCAnZWR1LnR3JywgJ2dvdi50dycsICdvcmcudHcnLAogICAgICAgICdjb20u
YXUnLCAnZWR1LmF1JywgJ2dvdi5hdScsCiAgICAgICAgJ2NvbS5zZycsICdlZHUuc2cnLAogICAg
ICAgICdjby5rcicsICdhYy5rcicKICAgICAgXSk7CgogICAgICBjb25zdCBEUl9HUk9VUF9NRVRB
ID0gewogICAgICAgIGNuX3BhcGVyczogeyB0aXRsZTogJ+S4reaWh+iuuuaWh+W6kycsIGRlc2M6
ICfnn6XnvZEgLyDkuIfmlrkgLyDnu7Tmma4gLyDotoXmmJ/nrYknIH0sCiAgICAgICAgZW5fcGFw
ZXJzOiB7IHRpdGxlOiAn6Iux5paH6K665paH5bqTJywgZGVzYzogJ0lFRUUgLyBFbHNldmllciAv
IFNwcmluZ2VyIC8gTmF0dXJlIOetiScgfSwKICAgICAgICBjYW1wdXNfY29tbW9uOiB7IHRpdGxl
OiAn5pWZ6IKy572RIGVkdS5jbicsIGRlc2M6ICflhajlm73pq5jmoKHlj4rnp5HnoJTpmaLmiYDl
n5/lkI0nIH0sCiAgICAgICAgY3VzdG9tOiB7IHRpdGxlOiAn6Ieq5a6a5LmJ55u06L+e572R56uZ
JywgZGVzYzogJ+aJi+WKqOa3u+WKoOeahOWFtuS7luiuuuaWh+aIluagoeWbreermeeCuScgfQog
ICAgICB9OwoKICAgICAgZnVuY3Rpb24gbm9ybWFsaXplUm9vdERvbWFpbihyYXcpIHsKICAgICAg
ICBsZXQgcyA9IFN0cmluZyhyYXcgfHwgJycpLnRyaW0oKTsKICAgICAgICBpZiAoIXMpIHJldHVy
biAnJzsKICAgICAgICBzID0gcy5yZXBsYWNlKC9eLVxzKi8sICcnKS50cmltKCk7CiAgICAgICAg
Y29uc3QgcnVsZU1hdGNoID0gL15ET01BSU4oPzotU1VGRklYKT9ccyosXHMqKFteLFxzI10rKS9p
LmV4ZWMocyk7CiAgICAgICAgaWYgKHJ1bGVNYXRjaCkgcyA9IHJ1bGVNYXRjaFsxXS50cmltKCk7
CiAgICAgICAgcyA9IHMucmVwbGFjZSgvXlthLXpBLVpdW2EtekEtWjAtOSsuLV0qOlwvXC8vLCAn
Jyk7CiAgICAgICAgcyA9IHMuc3BsaXQoL1svPyNdLylbMF07CiAgICAgICAgaWYgKHMuaW5jbHVk
ZXMoJ0AnKSkgcyA9IHMuc3BsaXQoJ0AnKS5wb3AoKTsKICAgICAgICBpZiAocy5zdGFydHNXaXRo
KCdbJykpIHJldHVybiAnJzsKICAgICAgICBzID0gcy5zcGxpdCgnOicpWzBdLnRvTG93ZXJDYXNl
KCkucmVwbGFjZSgvXlwuK3xcLiskL2csICcnKTsKICAgICAgICBpZiAoIXMgfHwgcy5sZW5ndGgg
PiAyNTMgfHwgIXMuaW5jbHVkZXMoJy4nKSkgcmV0dXJuICcnOwogICAgICAgIGlmICgvXlxkKyg/
OlwuXGQrKXszfSQvLnRlc3QocykpIHJldHVybiAnJzsKICAgICAgICBjb25zdCBsYWJlbHMgPSBz
LnNwbGl0KCcuJyk7CiAgICAgICAgZm9yIChjb25zdCBsYmwgb2YgbGFiZWxzKSB7CiAgICAgICAg
ICBpZiAoIS9eW2EtejAtOV0oPzpbYS16MC05LV17MCw2MX1bYS16MC05XSk/JC8udGVzdChsYmwp
KSByZXR1cm4gJyc7CiAgICAgICAgfQogICAgICAgIGlmICghL1thLXpdLy50ZXN0KGxhYmVsc1ts
YWJlbHMubGVuZ3RoIC0gMV0pKSByZXR1cm4gJyc7CiAgICAgICAgaWYgKE1VTFRJX1BBUlRfU1VG
RklYRVMuaGFzKHMpKSByZXR1cm4gczsKICAgICAgICBpZiAobGFiZWxzLmxlbmd0aCA+PSAzICYm
IE1VTFRJX1BBUlRfU1VGRklYRVMuaGFzKGxhYmVscy5zbGljZSgtMikuam9pbignLicpKSkgewog
ICAgICAgICAgcmV0dXJuIGxhYmVscy5zbGljZSgtMykuam9pbignLicpOwogICAgICAgIH0KICAg
ICAgICByZXR1cm4gbGFiZWxzLnNsaWNlKC0yKS5qb2luKCcuJyk7CiAgICAgIH0KCiAgICAgIGZ1
bmN0aW9uIGdldEdyb3VwSWRzKCkgewogICAgICAgIGNvbnN0IGlkcyA9IEFycmF5LmlzQXJyYXko
c3RhdGUuZHJEYXRhLmFsbF9ncm91cHMpICYmIHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBzLmxlbmd0
aAogICAgICAgICAgPyBzdGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgOiBbJ2NuX3Bh
cGVycycsICdlbl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0b20nXTsKICAgICAgICBy
ZXR1cm4gaWRzOwogICAgICB9CgogICAgICBmdW5jdGlvbiBnZXRQcmVzZXRJbmZvKGdpZCkgewog
ICAgICAgIGNvbnN0IHByZXNldHMgPSBzdGF0ZS5kckRhdGEucHJlc2V0cyB8fCB7fTsKICAgICAg
ICBsZXQgZW50cnkgPSBudWxsOwogICAgICAgIGlmIChBcnJheS5pc0FycmF5KHByZXNldHMpKSB7
CiAgICAgICAgICBlbnRyeSA9IHByZXNldHMuZmluZChwID0+IHAgJiYgcC5pZCA9PT0gZ2lkKSB8
fCBudWxsOwogICAgICAgIH0gZWxzZSBpZiAocHJlc2V0cyAmJiB0eXBlb2YgcHJlc2V0cyA9PT0g
J29iamVjdCcpIHsKICAgICAgICAgIGVudHJ5ID0gcHJlc2V0c1tnaWRdIHx8IG51bGw7CiAgICAg
ICAgfQogICAgICAgIGNvbnN0IGZhbGxiYWNrID0gRFJfR1JPVVBfTUVUQVtnaWRdIHx8IHsgdGl0
bGU6IGdpZCwgZGVzYzogJycgfTsKICAgICAgICBsZXQgcmF3RG9tYWlucyA9IFtdOwogICAgICAg
IGlmIChBcnJheS5pc0FycmF5KGVudHJ5KSkgcmF3RG9tYWlucyA9IGVudHJ5OwogICAgICAgIGVs
c2UgaWYgKGVudHJ5ICYmIHR5cGVvZiBlbnRyeSA9PT0gJ29iamVjdCcpIHJhd0RvbWFpbnMgPSBl
bnRyeS5kb21haW5zIHx8IGVudHJ5LnNpdGVzIHx8IFtdOwogICAgICAgIGNvbnN0IGRvbWFpbnMg
PSByYXdEb21haW5zLm1hcChpdGVtID0+IHsKICAgICAgICAgIGlmICh0eXBlb2YgaXRlbSA9PT0g
J3N0cmluZycpIHJldHVybiB7IGRvbWFpbjogaXRlbSwgbGFiZWw6IGl0ZW0gfTsKICAgICAgICAg
IHJldHVybiB7IGRvbWFpbjogU3RyaW5nKGl0ZW0uZG9tYWluIHx8ICcnKSwgbGFiZWw6IFN0cmlu
ZyhpdGVtLmxhYmVsIHx8IGl0ZW0ubmFtZSB8fCBpdGVtLmRvbWFpbiB8fCAnJykgfTsKICAgICAg
ICB9KS5maWx0ZXIoaXRlbSA9PiBpdGVtLmRvbWFpbik7CiAgICAgICAgcmV0dXJuIHsKICAgICAg
ICAgIGlkOiBnaWQsCiAgICAgICAgICB0aXRsZTogKGVudHJ5ICYmICFBcnJheS5pc0FycmF5KGVu
dHJ5KSAmJiAoZW50cnkudGl0bGUgfHwgZW50cnkubmFtZSkpIHx8IGZhbGxiYWNrLnRpdGxlLAog
ICAgICAgICAgZGVzYzogKGVudHJ5ICYmICFBcnJheS5pc0FycmF5KGVudHJ5KSAmJiBlbnRyeS5k
ZXNjKSB8fCBmYWxsYmFjay5kZXNjLAogICAgICAgICAgZG9tYWlucwogICAgICAgIH07CiAgICAg
IH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWREaXJlY3RSdWxlcygpIHsKICAgICAgICBpZiAo
c3RhdGUuZHJMb2FkaW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUuZHJMb2FkaW5nID0gdHJ1ZTsK
ICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJl
Y3QtcnVsZXMnKTsKICAgICAgICAgIHN0YXRlLmRyRGF0YSA9IHsKICAgICAgICAgICAgcHJlc2V0
czogZGF0YS5wcmVzZXRzIHx8IHt9LAogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXku
aXNBcnJheShkYXRhLmVuYWJsZWRfZ3JvdXBzKSA/IGRhdGEuZW5hYmxlZF9ncm91cHMgOiBbJ2N1
c3RvbSddLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRhdGEu
ZGlzYWJsZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMgOiBbXSwKICAgICAgICAg
ICAgY3VzdG9tX2VudHJpZXM6IEFycmF5LmlzQXJyYXkoZGF0YS5jdXN0b21fZW50cmllcykgPyBk
YXRhLmN1c3RvbV9lbnRyaWVzIDogW10sCiAgICAgICAgICAgIGFsbF9ncm91cHM6IEFycmF5Lmlz
QXJyYXkoZGF0YS5hbGxfZ3JvdXBzKSAmJiBkYXRhLmFsbF9ncm91cHMubGVuZ3RoCiAgICAgICAg
ICAgICAgPyBkYXRhLmFsbF9ncm91cHMKICAgICAgICAgICAgICA6IFsnY25fcGFwZXJzJywgJ2Vu
X3BhcGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddCiAgICAgICAgICB9OwogICAgICAg
ICAgc3RhdGUuZHJMb2FkZWQgPSB0cnVlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsK
ICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHJ1bGVzTmF2LmlubmVySFRNTCA9IGA8
ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJweDtjb2xvcjp2YXIoLS1kYW5nZXIp
Ij7liqDovb3lpLHotKXvvJoke2VzY2FwZUh0bWwoZXJyLm1lc3NhZ2UpfTwvZGl2PmA7CiAgICAg
ICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmRyTG9hZGluZyA9IGZhbHNlOwogICAgICAg
IH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gc2F2ZURpcmVjdFJ1bGVzKG5leHRQYXls
b2FkLCBzdWNjZXNzTXNnKSB7CiAgICAgICAgaWYgKHN0YXRlLmRyU2F2aW5nKSByZXR1cm4gZmFs
c2U7CiAgICAgICAgc3RhdGUuZHJTYXZpbmcgPSB0cnVlOwogICAgICAgIGNvbnN0IGFkZEJ0biA9
ICQoJyNkci1hZGQtYnRuJyk7CiAgICAgICAgaWYgKGFkZEJ0bikgYWRkQnRuLmRpc2FibGVkID0g
dHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3Qo
Jy9kaXJlY3QtcnVsZXMnLCB7CiAgICAgICAgICAgIG1ldGhvZDogJ1BVVCcsCiAgICAgICAgICAg
IGJvZHk6IEpTT04uc3RyaW5naWZ5KHsKICAgICAgICAgICAgICBlbmFibGVkX2dyb3VwczogbmV4
dFBheWxvYWQuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczog
bmV4dFBheWxvYWQuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAgICBjdXN0b21fZW50cmll
czogbmV4dFBheWxvYWQuY3VzdG9tX2VudHJpZXMKICAgICAgICAgICAgfSkKICAgICAgICAgIH0p
OwogICAgICAgICAgc3RhdGUuZHJEYXRhID0gewogICAgICAgICAgICBwcmVzZXRzOiBkYXRhLnBy
ZXNldHMgfHwgc3RhdGUuZHJEYXRhLnByZXNldHMsCiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBz
OiBBcnJheS5pc0FycmF5KGRhdGEuZW5hYmxlZF9ncm91cHMpID8gZGF0YS5lbmFibGVkX2dyb3Vw
cyA6IG5leHRQYXlsb2FkLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21h
aW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJsZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVk
X2RvbWFpbnMgOiBuZXh0UGF5bG9hZC5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0
b21fZW50cmllczogQXJyYXkuaXNBcnJheShkYXRhLmN1c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3Vz
dG9tX2VudHJpZXMgOiBuZXh0UGF5bG9hZC5jdXN0b21fZW50cmllcywKICAgICAgICAgICAgYWxs
X2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmFsbF9ncm91cHMpICYmIGRhdGEuYWxsX2dyb3Vw
cy5sZW5ndGggPyBkYXRhLmFsbF9ncm91cHMgOiBzdGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAg
ICAgICAgfTsKICAgICAgICAgIHN0YXRlLmRyTG9hZGVkID0gdHJ1ZTsKICAgICAgICAgIHJlbmRl
ckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01z
Zyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAg
ICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJldHVybiBmYWxzZTsKICAg
ICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuZHJTYXZpbmcgPSBmYWxzZTsKICAgICAg
ICAgIGNvbnN0IGJ0bkFmdGVyID0gJCgnI2RyLWFkZC1idG4nKTsKICAgICAgICAgIGlmIChidG5B
ZnRlcikgYnRuQWZ0ZXIuZGlzYWJsZWQgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAg
IGZ1bmN0aW9uIGxhdGVuY3lDbGFzcyhtcykgewogICAgICAgIGlmIChtcyA9PT0gbnVsbCB8fCBt
cyA9PT0gdW5kZWZpbmVkKSByZXR1cm4gJ2Zhc3QnOwogICAgICAgIGlmIChtcyA8IDE1MCkgcmV0
dXJuICdmYXN0JzsKICAgICAgICBpZiAobXMgPD0gNDAwKSByZXR1cm4gJ21pZCc7CiAgICAgICAg
cmV0dXJuICdzbG93JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyRG9tYWluQ2hlY2tC
YWRnZShkb21haW4pIHsKICAgICAgICBjb25zdCByZXMgPSBzdGF0ZS5kckNoZWNrc1tkb21haW5d
OwogICAgICAgIGlmICghcmVzKSByZXR1cm4gJyc7CiAgICAgICAgaWYgKHJlcy5vaykgewogICAg
ICAgICAgY29uc3QgbGF0SHRtbCA9IHJlcy5zdGF0dXMgPT09ICdzdWZmaXgnCiAgICAgICAgICAg
ID8gJzxzcGFuIGNsYXNzPSJkci1sYXQgZmFzdCI+5ZCO57yAPC9zcGFuPicKICAgICAgICAgICAg
OiAodHlwZW9mIHJlcy5sYXRlbmN5X21zID09PSAnbnVtYmVyJwogICAgICAgICAgICAgID8gYDxz
cGFuIGNsYXNzPSJkci1sYXQgJHtsYXRlbmN5Q2xhc3MocmVzLmxhdGVuY3lfbXMpfSI+JHtyZXMu
bGF0ZW5jeV9tc31tczwvc3Bhbj5gCiAgICAgICAgICAgICAgOiAnJyk7CiAgICAgICAgICByZXR1
cm4gYDxzcGFuIGNsYXNzPSJkci1zdGF0dXMiIHRpdGxlPSIke2VzY2FwZUh0bWwocmVzLm1lc3Nh
Z2UgfHwgJ+WPr+ato+W4uOi/nuaOpScpfSI+PHNwYW4gY2xhc3M9ImRyLW1hcmstb2siPuKckzwv
c3Bhbj4ke2xhdEh0bWx9PC9zcGFuPmA7CiAgICAgICAgfQogICAgICAgIHJldHVybiBgPHNwYW4g
Y2xhc3M9ImRyLXN0YXR1cyIgdGl0bGU9IiR7ZXNjYXBlSHRtbChyZXMubWVzc2FnZSB8fCAn5peg
5rOV6L+e5o6lJyl9Ij48c3BhbiBjbGFzcz0iZHItbWFyay1mYWlsIj7inJU8L3NwYW4+PC9zcGFu
PmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxlY3RHcm91cERvbWFpbnMoZ2lkKSB7CiAg
ICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICBjb25zdCBsaXN0
ID0gaW5mby5kb21haW5zLm1hcChkID0+IGQuZG9tYWluKTsKICAgICAgICAoc3RhdGUuZHJEYXRh
LmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5mb3JFYWNoKGUgPT4gewogICAgICAgICAgaWYgKGUuZ3Jv
dXAgPT09IGdpZCAmJiAhbGlzdC5pbmNsdWRlcyhlLmRvbWFpbikpIGxpc3QucHVzaChlLmRvbWFp
bik7CiAgICAgICAgfSk7CiAgICAgICAgcmV0dXJuIGxpc3Q7CiAgICAgIH0KCiAgICAgIGZ1bmN0
aW9uIGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCkgewogICAgICAgIGNvbnN0IGFsbCA9IFtdOwog
ICAgICAgIGNvbnN0IHNlZW4gPSBuZXcgU2V0KCk7CiAgICAgICAgZ2V0R3JvdXBJZHMoKS5mb3JF
YWNoKGdpZCA9PiB7CiAgICAgICAgICBjb2xsZWN0R3JvdXBEb21haW5zKGdpZCkuZm9yRWFjaChk
ID0+IHsKICAgICAgICAgICAgaWYgKCFzZWVuLmhhcyhkKSkgeyBzZWVuLmFkZChkKTsgYWxsLnB1
c2goZCk7IH0KICAgICAgICAgIH0pOwogICAgICAgIH0pOwogICAgICAgIHJldHVybiBhbGw7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN1bW1hcml6ZUNoZWNrcyhkb21haW5zKSB7CiAgICAgICAg
bGV0IGNoZWNrZWQgPSAwLCBvayA9IDAsIGZhaWwgPSAwOwogICAgICAgIGNvbnN0IGxhdHMgPSBb
XTsKICAgICAgICBkb21haW5zLmZvckVhY2goZCA9PiB7CiAgICAgICAgICBjb25zdCByID0gc3Rh
dGUuZHJDaGVja3NbZF07CiAgICAgICAgICBpZiAoIXIpIHJldHVybjsKICAgICAgICAgIGNoZWNr
ZWQgKz0gMTsKICAgICAgICAgIGlmIChyLm9rKSB7CiAgICAgICAgICAgIG9rICs9IDE7CiAgICAg
ICAgICAgIGlmICh0eXBlb2Ygci5sYXRlbmN5X21zID09PSAnbnVtYmVyJykgbGF0cy5wdXNoKHIu
bGF0ZW5jeV9tcyk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBmYWlsICs9IDE7CiAg
ICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgICAgY29uc3QgYXZnID0gbGF0cy5sZW5ndGggPyBN
YXRoLnJvdW5kKGxhdHMucmVkdWNlKChhLCBiKSA9PiBhICsgYiwgMCkgLyBsYXRzLmxlbmd0aCkg
OiBudWxsOwogICAgICAgIHJldHVybiB7IHRvdGFsOiBkb21haW5zLmxlbmd0aCwgY2hlY2tlZCwg
b2ssIGZhaWwsIGF2ZyB9OwogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBydW5EaXJlY3RE
b21haW5DaGVjayhkb21haW5zLCBsYWJlbCkgewogICAgICAgIGlmIChzdGF0ZS5kckNoZWNraW5n
KSByZXR1cm47CiAgICAgICAgaWYgKCFkb21haW5zLmxlbmd0aCkgewogICAgICAgICAgdG9hc3Qo
J+W9k+WJjeayoeacieWPr+ajgOa1i+eahOe9keermScsIHRydWUpOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBzdGF0ZS5kckNoZWNraW5nID0gdHJ1ZTsKICAgICAgICByZW5k
ZXJEaXJlY3RSdWxlcygpOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdh
aXQgcmVxdWVzdCgnL2RpcmVjdC1ydWxlcy9jaGVjaycsIHsKICAgICAgICAgICAgbWV0aG9kOiAn
UE9TVCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgZG9tYWlucyB9KQogICAg
ICAgICAgfSk7CiAgICAgICAgICAoZGF0YS5yZXN1bHRzIHx8IFtdKS5mb3JFYWNoKGl0ZW0gPT4g
ewogICAgICAgICAgICBpZiAoaXRlbSAmJiBpdGVtLmRvbWFpbikgc3RhdGUuZHJDaGVja3NbaXRl
bS5kb21haW5dID0gaXRlbTsKICAgICAgICAgIH0pOwogICAgICAgICAgY29uc3QgcyA9IGRhdGEu
c3VtbWFyeSB8fCB7IG9rOiAwLCBmYWlsOiAwIH07CiAgICAgICAgICB0b2FzdChgJHtsYWJlbH3l
rozmiJDvvJrov57pgJogJHtzLm9rfe+8jOWksei0pSAke3MuZmFpbH1gKTsKICAgICAgICB9IGNh
dGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICB9
IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuZHJDaGVja2luZyA9IGZhbHNlOwogICAgICAgICAg
cmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJl
bmRlckRpcmVjdFJ1bGVzKCkgewogICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMo
KTsKICAgICAgICBjb25zdCBlbmFibGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5hYmxl
ZF9ncm91cHMgfHwgW10pOwogICAgICAgIGNvbnN0IGRpc2FibGVkU2V0ID0gbmV3IFNldChzdGF0
ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgY29uc3QgY3VzdG9tRW50
cmllcyA9IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXTsKICAgICAgICBjb25zdCBh
Y3RpdmVDYXQgPSBzdGF0ZS5kckFjdGl2ZUNhdDsKCiAgICAgICAgY29uc3QgY29uZmlndXJlZFVz
ZXJzID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gQXJyYXkuaXNBcnJheSh1LmRpcmVjdF9ydWxl
X2dyb3VwcykgJiYgdS5kaXJlY3RfcnVsZV9ncm91cHMubGVuZ3RoID4gMCkubGVuZ3RoOwogICAg
ICAgIGNvbnN0IGdsb2JhbFN1bW1hcnkgPSBzdW1tYXJpemVDaGVja3MoY29sbGVjdEFsbERpcmVj
dERvbWFpbnMoKSk7CiAgICAgICAgY29uc3QgZ2xvYmFsQXZnSHRtbCA9IGdsb2JhbFN1bW1hcnku
YXZnICE9PSBudWxsCiAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItbGF0ICR7bGF0ZW5jeUNs
YXNzKGdsb2JhbFN1bW1hcnkuYXZnKX0iPuWdhyAke2dsb2JhbFN1bW1hcnkuYXZnfW1zPC9zcGFu
PmAKICAgICAgICAgIDogJyc7CiAgICAgICAgY29uc3QgZ2xvYmFsU3RhdHVzSHRtbCA9IHN0YXRl
LmRyQ2hlY2tpbmcKICAgICAgICAgID8gJzxzcGFuIGNsYXNzPSJkci1taW5pLXNwaW4iPjwvc3Bh
bj48c3BhbiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW46MCI+5qOA5rWL5Lit4oCmPC9zcGFu
PicKICAgICAgICAgIDogKGdsb2JhbFN1bW1hcnkuY2hlY2tlZAogICAgICAgICAgICA/IGA8c3Bh
biBjbGFzcz0iZHItc3RhdC1vayI+4pyTICR7Z2xvYmFsU3VtbWFyeS5va308L3NwYW4+PHNwYW4g
Y2xhc3M9ImRyLXN0YXQtZmFpbCI+4pyVICR7Z2xvYmFsU3VtbWFyeS5mYWlsfTwvc3Bhbj4ke2ds
b2JhbEF2Z0h0bWx9YAogICAgICAgICAgICA6IGA8c3BhbiBjbGFzcz0idi1zdWIiIHN0eWxlPSJt
YXJnaW46MCI+5YWxICR7Z2xvYmFsU3VtbWFyeS50b3RhbH0g56uZIMK3IOacquajgOa1izwvc3Bh
bj5gKTsKCiAgICAgICAgcnVsZXNOYXYuaW5uZXJIVE1MID0gZ3JvdXBJZHMubWFwKGdpZCA9PiB7
CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgY29u
c3QgaXNHcm91cE9uID0gZW5hYmxlZFNldC5oYXMoZ2lkKTsKICAgICAgICAgIGNvbnN0IGN1c3Rv
bUluR3JvdXAgPSBjdXN0b21FbnRyaWVzLmZpbHRlcihlID0+IGUuZ3JvdXAgPT09IGdpZCk7CiAg
ICAgICAgICBjb25zdCB0b3RhbENvdW50ID0gaW5mby5kb21haW5zLmxlbmd0aCArIGN1c3RvbUlu
R3JvdXAubGVuZ3RoOwogICAgICAgICAgY29uc3Qgb25Db3VudCA9IGluZm8uZG9tYWlucy5maWx0
ZXIoZCA9PiAhZGlzYWJsZWRTZXQuaGFzKGQuZG9tYWluKSkubGVuZ3RoCiAgICAgICAgICAgICsg
Y3VzdG9tSW5Hcm91cC5maWx0ZXIoZSA9PiBlLmVuYWJsZWQgIT09IGZhbHNlKS5sZW5ndGg7CiAg
ICAgICAgICByZXR1cm4gYDxkaXYgY2xhc3M9InJ1bGUtY2F0JHthY3RpdmVDYXQgPT09IGdpZCA/
ICcgYWN0aXZlJyA6ICcnfSIgZGF0YS1kci1jYXQ9IiR7ZXNjYXBlSHRtbChnaWQpfSI+CiAgICAg
ICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJydWxlLWNhdC10aXRsZSI+JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfTwvZGl2PgogICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXN1YiI+JHtpc0dyb3VwT24gPyBg5bey5ZCv55So
ICR7b25Db3VudH0vJHt0b3RhbENvdW50fSDkuKrnvZHnq5lgIDogJ+aVtOe7hOW3suWFs+mXrSd9
PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0
Y2gke2lzR3JvdXBPbiA/ICcgb24nIDogJyd9IiB0eXBlPSJidXR0b24iIHJvbGU9InN3aXRjaCIg
YXJpYS1jaGVja2VkPSIke2lzR3JvdXBPbn0iIGRhdGEtZHItdG9nZ2xlLWdyb3VwPSIke2VzY2Fw
ZUh0bWwoZ2lkKX0iIGFyaWEtbGFiZWw9IuWIh+aNoiAke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9
IOWFqOWxgOW8gOWFsyI+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpv
aW4oJycpICsgYAogICAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGl2aWRlciI+PC9kaXY+CiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtY2hlY2siPgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJkci1nbG9iYWwtcm93Ij4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10
aXRsZSI+5YWo5bGA6L+e6YCa5oCnPC9kaXY+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
YnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItY2hlY2stYWxsPSIxIiAke3N0YXRlLmRyQ2hl
Y2tpbmcgPyAnZGlzYWJsZWQnIDogJyd9PiR7c3RhdGUuZHJDaGVja2luZyA/ICfmo4DmtYvkuK3i
gKYnIDogJ+WFqOmDqOajgOa1iyd9PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtc3RhdHMiPiR7Z2xvYmFsU3RhdHVzSHRtbH08L2Rp
dj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2
ZUNhdCA9PT0gJ3VzZXJzJyA/ICcgYWN0aXZlJyA6ICcnfSIgZGF0YS1kci1jYXQ9InVzZXJzIj4K
ICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9InJ1bGUtY2F0LXRpdGxlIj7nlJ/mlYjnlKjmiLc8L2Rpdj4KICAgICAgICAgICAgICA8
ZGl2IGNsYXNzPSJydWxlLWNhdC1zdWIiPuW3sumFjee9riAke2NvbmZpZ3VyZWRVc2Vyc30vJHtz
dGF0ZS51c2Vycy5sZW5ndGh9IOS6ujwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPHNwYW4gY2xhc3M9ImJhZGdlJHtjb25maWd1cmVkVXNlcnMgPyAnIGdvb2QnIDogJyd9Ij4k
e2NvbmZpZ3VyZWRVc2Vyc33kuro8L3NwYW4+CiAgICAgICAgICA8L2Rpdj5gOwoKICAgICAgICBp
ZiAoYWN0aXZlQ2F0ID09PSAndXNlcnMnKSB7CiAgICAgICAgICBjb25zdCB1c2VyUm93cyA9IHN0
YXRlLnVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgICAgY29uc3QgdUdyb3VwcyA9IEFycmF5Lmlz
QXJyYXkodS5kaXJlY3RfcnVsZV9ncm91cHMpID8gdS5kaXJlY3RfcnVsZV9ncm91cHMgOiBbXTsK
ICAgICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAg
ICAgICBjb25zdCBhbGxPbiA9IGdyb3VwSWRzLmV2ZXJ5KGdpZCA9PiB1R3JvdXBzLmluY2x1ZGVz
KGdpZCkpOwogICAgICAgICAgICBjb25zdCBwaWxscyA9IGdyb3VwSWRzLm1hcChnaWQgPT4gewog
ICAgICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICAg
ICAgY29uc3QgY2hlY2tlZCA9IHVHcm91cHMuaW5jbHVkZXMoZ2lkKTsKICAgICAgICAgICAgICBj
b25zdCBnT2ZmID0gIWVuYWJsZWRTZXQuaGFzKGdpZCk7CiAgICAgICAgICAgICAgcmV0dXJuIGA8
YnV0dG9uIGNsYXNzPSJncnAtcGlsbCR7Y2hlY2tlZCA/ICcgb24nIDogJyd9JHtnT2ZmID8gJyBn
bG9iYWwtb2ZmJyA6ICcnfSIgdHlwZT0iYnV0dG9uIgogICAgICAgICAgICAgICAgdGl0bGU9IiR7
Z09mZiA/ICfor6XliIbnu4TlnKjlt6bkvqflhajlsYDlt7LlhbPpl63vvIjlj5bkuqTpm4bmmoLk
uI3nlJ/mlYjvvIknIDogJ+eCueWHu+WIh+aNouivpeeUqOaIt+aYr+WQpuWQr+eUqOatpOWIhue7
hCd9IgogICAgICAgICAgICAgICAgZGF0YS1kci11c2VyLXBpbGw9IiR7dW5hbWV9IiBkYXRhLWRy
LWdpZD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4ke2NoZWNrZWQgPyAn4pyTICcgOiAnJ30ke2VzY2Fw
ZUh0bWwoaW5mby50aXRsZSl9JHtnT2ZmID8gJ++8iOWFqOWxgOWFs++8iScgOiAnJ308L2J1dHRv
bj5gOwogICAgICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgICAgICAgcmV0dXJuIGA8ZGl2IGNs
YXNzPSJzaXRlLWl0ZW0iIHN0eWxlPSJmbGV4LWRpcmVjdGlvbjpjb2x1bW47YWxpZ24taXRlbXM6
c3RyZXRjaDtnYXA6NnB4Ij4KICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7
YWxpZ24taXRlbXM6Y2VudGVyO2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2dhcDoxMHB4
Ij4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpj
ZW50ZXI7Z2FwOjEwcHg7bWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJhdmF0YXIke3UuaXNfYWRtaW4gPyAnIGFkbScgOiAnJ30iIHN0eWxlPSJ3aWR0aDozMHB4O2hl
aWdodDozMHB4O2ZvbnQtc2l6ZToxMnB4O2JvcmRlci1yYWRpdXM6OHB4Ij4ke2VzY2FwZUh0bWwo
KHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKX08L2Rpdj4KICAg
ICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHt1bmFtZX0ke3Uubm90ZSA/IGAgPHNwYW4gY2xh
c3M9InYtc3ViIiBzdHlsZT0iZm9udC13ZWlnaHQ6NDAwIj7CtyAke2VzY2FwZUh0bWwodS5ub3Rl
KX08L3NwYW4+YCA6ICcnfTwvZGl2PgogICAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYt
c3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiPiR7dS5zdWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAn
5bi46KeE5YiG5rWBJyA6ICfmoKHlm63lhY3mtYEnfSDCtyDlt7LpgIkgJHt1R3JvdXBzLmxlbmd0
aH0vJHtncm91cElkcy5sZW5ndGh9IOe7hDwvZGl2PgogICAgICAgICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItdXNlci1hbGw9IiR7dW5hbWV9Ij4ke2FsbE9uID8g
J+a4heepuicgOiAn5YWo6YCJJ308L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJncnAtcGlsbHMiPiR7cGlsbHN9PC9kaXY+CiAgICAgICAgICAg
IDwvZGl2PmA7CiAgICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgICBydWxlc0RldGFpbC5p
bm5lckhUTUwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFpbC1oZWFkIj4K
ICAgICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1z
aXplOjE2cHgiPueUn+aViOeUqOaIt+S4juWIhue7hOmFjee9rjwvc3Ryb25nPgogICAgICAgICAg
ICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuaMieeUqOaIt+WLvumAieimgeWQr+eUqOeahOebtOi/
nuWIhue7hO+8m+S4juW3puS+p+WIhue7hOeahOWFqOWxgOW8gOWFs+WPluS6pOmbhueUn+aViDwv
ZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3Bs
YXk6ZmxleDtnYXA6OHB4Ij4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIg
dHlwZT0iYnV0dG9uIiBkYXRhLWRyLWJ1bGstdXNlcnM9ImFsbCI+5YWo5ZGY5YWo6YCJPC9idXR0
b24+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1kci1idWxrLXVzZXJzPSJub25lIj7lhajlkZjmuIXnqbo8L2J1dHRvbj4KICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRp
c3BsYXk6Z3JpZDtnYXA6MTBweCI+JHt1c2VyUm93cyB8fCAnPGRpdiBjbGFzcz0idi1zdWIiPuaa
guaXoOeUqOaItzwvZGl2Pid9PC9kaXY+YDsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9Cgog
ICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGFjdGl2ZUNhdCk7CiAgICAgICAgY29u
c3QgaXNHcm91cE9uID0gZW5hYmxlZFNldC5oYXMoYWN0aXZlQ2F0KTsKICAgICAgICBjb25zdCBj
dXN0b21Jbkdyb3VwID0gY3VzdG9tRW50cmllcwogICAgICAgICAgLm1hcCgoZW50cnksIGlkeCkg
PT4gKHsgZW50cnksIGlkeCB9KSkKICAgICAgICAgIC5maWx0ZXIoaXRlbSA9PiBpdGVtLmVudHJ5
Lmdyb3VwID09PSBhY3RpdmVDYXQpOwoKICAgICAgICBjb25zdCBjdXN0b21DYXJkcyA9IGN1c3Rv
bUluR3JvdXAubWFwKCh7IGVudHJ5LCBpZHggfSkgPT4gewogICAgICAgICAgY29uc3QgaXNPbiA9
IGVudHJ5LmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgcmV0dXJuIGA8ZGl2IGNsYXNzPSJz
aXRlLWl0ZW0keyFpc0dyb3VwT24gfHwgIWlzT24gPyAnIG9mZicgOiAnJ30iPgogICAgICAgICAg
ICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0
ZS1uYW1lIj4ke2VzY2FwZUh0bWwoZW50cnkubGFiZWwgfHwgZW50cnkuZG9tYWluKX0gPHNwYW4g
Y2xhc3M9ImJhZGdlIGFjY2VudCIgc3R5bGU9ImZvbnQtc2l6ZToxMHB4O3BhZGRpbmc6MXB4IDZw
eDttYXJnaW4tbGVmdDo0cHgiPuaWsOWinjwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJzaXRlLWRvbWFpbiI+RE9NQUlOLVNVRkZJWCwke2VzY2FwZUh0bWwoZW50cnkuZG9t
YWluKX08L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRp
c3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjZweDtmbGV4OjAgMCBhdXRvIj4KICAg
ICAgICAgICAgICAke3JlbmRlckRvbWFpbkNoZWNrQmFkZ2UoZW50cnkuZG9tYWluKX0KICAgICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9uJyA6ICcnfSIgdHlwZT0i
YnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09ufSIgZGF0YS1kci10b2dn
bGUtY3VzdG9tPSIke2lkeH0iIGFyaWEtbGFiZWw9IuW8gOWFsyAke2VzY2FwZUh0bWwoZW50cnku
ZG9tYWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBk
YW5nZXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1kZWwtY3VzdG9tPSIke2lkeH0iPuWIoDwvYnV0
dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9p
bignJyk7CgogICAgICAgIGNvbnN0IHByZXNldENhcmRzID0gaW5mby5kb21haW5zLm1hcChpdGVt
ID0+IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSAhZGlzYWJsZWRTZXQuaGFzKGl0ZW0uZG9tYWlu
KTsKICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8
ICFpc09uID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRo
OjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHtlc2NhcGVIdG1sKGl0
ZW0ubGFiZWwgfHwgaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InNpdGUtZG9tYWluIj5ET01BSU4tU1VGRklYLCR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9PC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZs
ZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo2cHg7ZmxleDowIDAgYXV0byI+CiAgICAgICAgICAg
ICAgJHtyZW5kZXJEb21haW5DaGVja0JhZGdlKGl0ZW0uZG9tYWluKX0KICAgICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBy
b2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09ufSIgZGF0YS1kci10b2dnbGUtcHJlc2V0
PSIke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfSIgYXJpYS1sYWJlbD0i5byA5YWzICR7ZXNjYXBl
SHRtbChpdGVtLmRvbWFpbil9Ij48L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBncm91cERvbWFp
bnMgPSBjb2xsZWN0R3JvdXBEb21haW5zKGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgZ3JvdXBT
dW1tYXJ5ID0gc3VtbWFyaXplQ2hlY2tzKGdyb3VwRG9tYWlucyk7CiAgICAgICAgY29uc3QgZ3Jv
dXBBdmdIdG1sID0gZ3JvdXBTdW1tYXJ5LmF2ZyAhPT0gbnVsbAogICAgICAgICAgPyBgPHNwYW4g
Y2xhc3M9ImRyLWxhdCAke2xhdGVuY3lDbGFzcyhncm91cFN1bW1hcnkuYXZnKX0iPuW5s+WdhyAk
e2dyb3VwU3VtbWFyeS5hdmd9bXM8L3NwYW4+YAogICAgICAgICAgOiAnJzsKICAgICAgICBjb25z
dCBiYXRjaFN1bW1hcnlIdG1sID0gc3RhdGUuZHJDaGVja2luZwogICAgICAgICAgPyAnPHNwYW4g
Y2xhc3M9ImRyLW1pbmktc3BpbiI+PC9zcGFuPjxzcGFuPuato+WcqOajgOa1i+e9keermei/numA
muaAp+S4juW7tui/n+KApjwvc3Bhbj4nCiAgICAgICAgICA6IChncm91cFN1bW1hcnkuY2hlY2tl
ZAogICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItc3RhdC1vayI+4pyTIOi/numAmiAke2dy
b3VwU3VtbWFyeS5va308L3NwYW4+PHNwYW4gY2xhc3M9ImRyLXN0YXQtZmFpbCI+4pyVIOWksei0
pSAke2dyb3VwU3VtbWFyeS5mYWlsfTwvc3Bhbj4ke2dyb3VwQXZnSHRtbH1gCiAgICAgICAgICAg
IDogYDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbjowIj7mnKznu4TlhbEgJHtncm91
cFN1bW1hcnkudG90YWx9IOS4que9keermSDCtyDngrnlh7vlj7PkvqfmjInpkq7mibnph4/mo4Dm
tYvov57pgJrmgKfkuI7lu7bov588L3NwYW4+YCk7CgogICAgICAgIHJ1bGVzRGV0YWlsLmlubmVy
SFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFpbC1oZWFkIj4KICAgICAg
ICAgICAgPGRpdj4KICAgICAgICAgICAgICA8c3Ryb25nIHN0eWxlPSJmb250LXNpemU6MTZweCI+
JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfTwvc3Ryb25nPgogICAgICAgICAgICAgIDxkaXYgY2xh
c3M9InYtc3ViIj4ke2VzY2FwZUh0bWwoaW5mby5kZXNjKX0gwrcg5Y+v5Y2V54us5byA5YWz5Lu7
5oSP572R56uZ77yM5oiW55u05o6l5ZCR5pys57uE5paw5aKe572R56uZPC9kaXY+CiAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2Uke2lzR3JvdXBPbiA/ICcg
Z29vZCcgOiAnJ30iPiR7aXNHcm91cE9uID8gJ+acrOe7hOeUn+aViOS4rScgOiAn5pys57uE5bey
5YWz6ZetJ308L3NwYW4+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImFk
ZC1iYXIiPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZHItbmV3LWRvbWFp
biIgcGxhY2Vob2xkZXI9IueymOi0tOe9keWdgOaIluWfn+WQjea3u+WKoOWIsOOAjCR7ZXNjYXBl
SHRtbChpbmZvLnRpdGxlKX3jgI3vvIzlpoIgaHR0cHM6Ly9saWIubmV1LmVkdS5jbi9wYXRoIiBh
dXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJk
ci1uZXctbGFiZWwiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLlpIfms6jlkI3vvIjlj6/p
gInvvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWFkZC1idG4iPu+8iyDmt7vliqDliLDmraTl
iIbnu4Q8L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iYWRk
LXByZXZpZXciIGlkPSJkci1hZGQtcHJldmlldyI+6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN77yI5aaC
IGxpYi5uZXUuZWR1LmNuIOKGkiBuZXUuZWR1LmNu77yMZWR1LmNuIOS/neaMgeS4jeWPmO+8iTwv
ZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iZHItYmF0Y2gtYmFyIj4KICAgICAgICAgICAgPGRp
diBjbGFzcz0iZHItYmF0Y2gtc3RhdHMiPiR7YmF0Y2hTdW1tYXJ5SHRtbH08L2Rpdj4KICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1jaGVjay1n
cm91cC1idG4iICR7c3RhdGUuZHJDaGVja2luZyB8fCAhZ3JvdXBEb21haW5zLmxlbmd0aCA/ICdk
aXNhYmxlZCcgOiAnJ30+JHtzdGF0ZS5kckNoZWNraW5nID8gJ+ajgOa1i+S4reKApicgOiAn5om5
6YeP5qOA5rWL5pys57uEJ308L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRp
diBjbGFzcz0ic2l0ZS1saXN0Ij4ke2N1c3RvbUNhcmRzfSR7cHJlc2V0Q2FyZHMgfHwgKCFjdXN0
b21DYXJkcyA/ICc8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+
5pqC5peg572R56uZ77yM5Zyo5LiK5pa56L6T5YWl572R5Z2A5oiW5Z+f5ZCN5Y2z5Y+v5re75Yqg
PC9kaXY+JyA6ICcnKX08L2Rpdj5gOwogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBhZGRE
aXJlY3RSdWxlRnJvbUJhcigpIHsKICAgICAgICBjb25zdCBkb21haW5JbnB1dCA9ICQoJyNkci1u
ZXctZG9tYWluJyk7CiAgICAgICAgY29uc3QgbGFiZWxJbnB1dCA9ICQoJyNkci1uZXctbGFiZWwn
KTsKICAgICAgICBpZiAoIWRvbWFpbklucHV0KSByZXR1cm47CiAgICAgICAgY29uc3QgZG9tYWlu
ID0gbm9ybWFsaXplUm9vdERvbWFpbihkb21haW5JbnB1dC52YWx1ZSk7CiAgICAgICAgaWYgKCFk
b21haW4pIHsKICAgICAgICAgIHRvYXN0KCfor7fovpPlhaXmnInmlYjnmoTln5/lkI3miJbnvZHl
nYAnLCB0cnVlKTsKICAgICAgICAgIGRvbWFpbklucHV0LmZvY3VzKCk7CiAgICAgICAgICByZXR1
cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGdpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAg
ICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgaWYgKGluZm8uZG9t
YWlucy5zb21lKGQgPT4gZC5kb21haW4gPT09IGRvbWFpbikpIHsKICAgICAgICAgIHRvYXN0KGAk
e2RvbWFpbn0g5bey5Zyo5pys57uE5YaF572u5ZCN5Y2V5LitYCwgdHJ1ZSk7CiAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmICgoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVz
IHx8IFtdKS5zb21lKGUgPT4gZS5ncm91cCA9PT0gZ2lkICYmIGUuZG9tYWluID09PSBkb21haW4p
KSB7CiAgICAgICAgICB0b2FzdChgJHtkb21haW59IOW3suWtmOWcqOS6juacrOe7hGAsIHRydWUp
OwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBsYWJlbCA9IChsYWJl
bElucHV0ID8gbGFiZWxJbnB1dC52YWx1ZS50cmltKCkgOiAnJykgfHwgZG9tYWluOwogICAgICAg
IGNvbnN0IG5leHRFbnRyaWVzID0gW3sgZ3JvdXA6IGdpZCwgZG9tYWluLCBsYWJlbCwgZW5hYmxl
ZDogdHJ1ZSB9LCAuLi4oc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKV07CiAgICAg
ICAgY29uc3Qgb2sgPSBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgZW5hYmxlZF9n
cm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAgIGRpc2FibGVkX2Rv
bWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgY3VzdG9tX2Vu
dHJpZXM6IG5leHRFbnRyaWVzCiAgICAgICAgfSwgYOW3sua3u+WKoCBET01BSU4tU1VGRklYLCR7
ZG9tYWlufWApOwogICAgICAgIGlmIChvayAmJiAkKCcjZHItbmV3LWRvbWFpbicpKSB7CiAgICAg
ICAgICAkKCcjZHItbmV3LWRvbWFpbicpLnZhbHVlID0gJyc7CiAgICAgICAgICBpZiAoJCgnI2Ry
LW5ldy1sYWJlbCcpKSAkKCcjZHItbmV3LWxhYmVsJykudmFsdWUgPSAnJzsKICAgICAgICB9CiAg
ICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1c2VybmFt
ZSwgZ3JvdXBzLCBtc2cpIHsKICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAg
ICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXJuYW1lKX0vZGlyZWN0LXJ1bGVz
YCwKICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7IGdyb3VwcyB9LAogICAgICAgICAgbXNn
CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICB9
CgogICAgICBydWxlc05hdi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jIGUgPT4gewog
ICAgICAgIGNvbnN0IGNoZWNrQWxsQnRuID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtZHItY2hl
Y2stYWxsXScpOwogICAgICAgIGlmIChjaGVja0FsbEJ0bikgewogICAgICAgICAgZS5zdG9wUHJv
cGFnYXRpb24oKTsKICAgICAgICAgIGF3YWl0IHJ1bkRpcmVjdERvbWFpbkNoZWNrKGNvbGxlY3RB
bGxEaXJlY3REb21haW5zKCksICflhajpg6jnvZHnq5nmo4DmtYsnKTsKICAgICAgICAgIHJldHVy
bjsKICAgICAgICB9CiAgICAgICAgY29uc3Qgc3cgPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1k
ci10b2dnbGUtZ3JvdXBdJyk7CiAgICAgICAgaWYgKHN3KSB7CiAgICAgICAgICBlLnN0b3BQcm9w
YWdhdGlvbigpOwogICAgICAgICAgY29uc3QgZ2lkID0gc3cuZGF0YXNldC5kclRvZ2dsZUdyb3Vw
OwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91
cHMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmluZ09uID0gIXNldC5oYXMoZ2lkKTsKICAg
ICAgICAgIGlmICh0dXJuaW5nT24pIHNldC5hZGQoZ2lkKTsgZWxzZSBzZXQuZGVsZXRlKGdpZCk7
CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgYXdh
aXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFycmF5LmZy
b20oc2V0KSwKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2Fi
bGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3Vz
dG9tX2VudHJpZXMKICAgICAgICAgIH0sIGDlt7Ike3R1cm5pbmdPbiA/ICflvIDlkK8nIDogJ+WF
s+mXrSd944CMJHtpbmZvLnRpdGxlfeOAjWApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
ICAgICAgICBjb25zdCBjYXQgPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1kci1jYXRdJyk7CiAg
ICAgICAgaWYgKGNhdCkgewogICAgICAgICAgc3RhdGUuZHJBY3RpdmVDYXQgPSBjYXQuZGF0YXNl
dC5kckNhdDsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9
KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgZSA9PiB7CiAg
ICAgICAgaWYgKGUudGFyZ2V0LmlkICE9PSAnZHItbmV3LWRvbWFpbicpIHJldHVybjsKICAgICAg
ICBjb25zdCBwcmV2aWV3ID0gJCgnI2RyLWFkZC1wcmV2aWV3Jyk7CiAgICAgICAgaWYgKCFwcmV2
aWV3KSByZXR1cm47CiAgICAgICAgY29uc3QgcmF3ID0gZS50YXJnZXQudmFsdWUudHJpbSgpOwog
ICAgICAgIGlmICghcmF3KSB7CiAgICAgICAgICBwcmV2aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJl
dmlldyc7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250ZW50ID0gJ+iHquWKqOaPkOWPluagueWf
n+WQje+8iOWmgiBsaWIubmV1LmVkdS5jbiDihpIgbmV1LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHk
uI3lj5jvvIknOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBkb20g
PSBub3JtYWxpemVSb290RG9tYWluKHJhdyk7CiAgICAgICAgaWYgKGRvbSkgewogICAgICAgICAg
cHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcgb2snOwogICAgICAgICAgcHJldmlldy50
ZXh0Q29udGVudCA9IGDlsIbmt7vliqDvvJpET01BSU4tU1VGRklYLCR7ZG9tfWA7CiAgICAgICAg
fSBlbHNlIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3IGVycic7
CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250ZW50ID0gJ+ivt+i+k+WFpeacieaViOWfn+WQjeaI
lue9keWdgO+8iOS4jeaUr+aMgee6ryBJUCDmiJbpnZ7ms5XlrZfnrKbvvIknOwogICAgICAgIH0K
ICAgICAgfSk7CgogICAgICBydWxlc0RldGFpbC5hZGRFdmVudExpc3RlbmVyKCdrZXlkb3duJywg
ZSA9PiB7CiAgICAgICAgaWYgKGUua2V5ID09PSAnRW50ZXInICYmIChlLnRhcmdldC5pZCA9PT0g
J2RyLW5ldy1kb21haW4nIHx8IGUudGFyZ2V0LmlkID09PSAnZHItbmV3LWxhYmVsJykpIHsKICAg
ICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICAgIGFkZERpcmVjdFJ1bGVGcm9tQmFy
KCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgYXN5bmMgZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xv
c2VzdCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBpZiAoYnRu
LmlkID09PSAnZHItYWRkLWJ0bicpIHsKICAgICAgICAgIGF3YWl0IGFkZERpcmVjdFJ1bGVGcm9t
QmFyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uaWQgPT09
ICdkci1jaGVjay1ncm91cC1idG4nKSB7CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0
SW5mbyhzdGF0ZS5kckFjdGl2ZUNhdCk7CiAgICAgICAgICBhd2FpdCBydW5EaXJlY3REb21haW5D
aGVjayhjb2xsZWN0R3JvdXBEb21haW5zKHN0YXRlLmRyQWN0aXZlQ2F0KSwgYOOAjCR7aW5mby50
aXRsZX3jgI3mo4DmtYtgKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYg
KGJ0bi5kYXRhc2V0LmRyVG9nZ2xlUHJlc2V0KSB7CiAgICAgICAgICBjb25zdCBkb20gPSBidG4u
ZGF0YXNldC5kclRvZ2dsZVByZXNldDsKICAgICAgICAgIGNvbnN0IHNldCA9IG5ldyBTZXQoc3Rh
dGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmlu
Z09uID0gc2V0Lmhhcyhkb20pOwogICAgICAgICAgaWYgKHR1cm5pbmdPbikgc2V0LmRlbGV0ZShk
b20pOyBlbHNlIHNldC5hZGQoZG9tKTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7
CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMs
CiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAg
ICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcwogICAgICAgICAg
fSwgYCR7ZG9tfSDlt7Ike3R1cm5pbmdPbiA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCk7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclRvZ2dsZUN1
c3RvbSAhPT0gdW5kZWZpbmVkKSB7CiAgICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoYnRuLmRh
dGFzZXQuZHJUb2dnbGVDdXN0b20pOwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRh
dGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLm1hcCgoaXRlbSwgaSkgPT4gKAogICAgICAgICAgICBp
ID09PSBpZHggPyB7IC4uLml0ZW0sIGVuYWJsZWQ6IGl0ZW0uZW5hYmxlZCA9PT0gZmFsc2UgfSA6
IGl0ZW0KICAgICAgICAgICkpOwogICAgICAgICAgY29uc3QgdGFyZ2V0ID0gbmV4dFtpZHhdOwog
ICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91
cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9t
YWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBuZXh0CiAgICAgICAgICB9LCB0YXJnZXQgPyBgJHt0YXJnZXQuZG9tYWlufSDlt7Ik
e3RhcmdldC5lbmFibGVkID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gIDogJ+W3suabtOaWsCcpOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJEZWxD
dXN0b20gIT09IHVuZGVmaW5lZCkgewogICAgICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5k
YXRhc2V0LmRyRGVsQ3VzdG9tKTsKICAgICAgICAgIGNvbnN0IHJlbW92ZWQgPSAoc3RhdGUuZHJE
YXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKVtpZHhdOwogICAgICAgICAgY29uc3QgbmV4dCA9IChz
dGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLmZpbHRlcigoXywgaSkgPT4gaSAhPT0g
aWR4KTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJs
ZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2Fi
bGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBj
dXN0b21fZW50cmllczogbmV4dAogICAgICAgICAgfSwgcmVtb3ZlZCA/IGDlt7LliKDpmaQgJHty
ZW1vdmVkLmRvbWFpbn1gIDogJ+W3suWIoOmZpCcpOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJVc2VyUGlsbCkgewogICAgICAgICAgY29uc3Qg
dW5hbWUgPSBidG4uZGF0YXNldC5kclVzZXJQaWxsOwogICAgICAgICAgY29uc3QgZ2lkID0gYnRu
LmRhdGFzZXQuZHJHaWQ7CiAgICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1
ID0+IHUudXNlcm5hbWUgPT09IHVuYW1lKTsKICAgICAgICAgIGlmICghdXNlcikgcmV0dXJuOwog
ICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChBcnJheS5pc0FycmF5KHVzZXIuZGlyZWN0X3J1
bGVfZ3JvdXBzKSA/IHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzIDogW10pOwogICAgICAgICAgaWYg
KHNldC5oYXMoZ2lkKSkgc2V0LmRlbGV0ZShnaWQpOyBlbHNlIHNldC5hZGQoZ2lkKTsKICAgICAg
ICAgIGF3YWl0IHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1bmFtZSwgQXJyYXkuZnJvbShzZXQpLCBg
5bey5pu05pawICR7dW5hbWV9IOeahOebtOi/nuWIhue7hGApOwogICAgICAgICAgcmV0dXJuOwog
ICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJVc2VyQWxsKSB7CiAgICAgICAgICBj
b25zdCB1bmFtZSA9IGJ0bi5kYXRhc2V0LmRyVXNlckFsbDsKICAgICAgICAgIGNvbnN0IHVzZXIg
PSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdW5hbWUpOwogICAgICAgICAg
aWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgICBjb25zdCBhbGxJZHMgPSBnZXRHcm91cElkcygp
OwogICAgICAgICAgY29uc3QgY3VyID0gQXJyYXkuaXNBcnJheSh1c2VyLmRpcmVjdF9ydWxlX2dy
b3VwcykgPyB1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcyA6IFtdOwogICAgICAgICAgY29uc3QgbmV4
dCA9IGFsbElkcy5ldmVyeShpZCA9PiBjdXIuaW5jbHVkZXMoaWQpKSA/IFtdIDogWy4uLmFsbElk
c107CiAgICAgICAgICBhd2FpdCBwYXRjaFVzZXJEaXJlY3RHcm91cHModW5hbWUsIG5leHQsIGDl
t7Ike25leHQubGVuZ3RoID8gJ+WFqOmAiScgOiAn5riF56m6J30gJHt1bmFtZX0g55qE55u06L+e
5YiG57uEYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0
YXNldC5kckJ1bGtVc2VycykgewogICAgICAgICAgY29uc3Qgc2VsZWN0QWxsID0gYnRuLmRhdGFz
ZXQuZHJCdWxrVXNlcnMgPT09ICdhbGwnOwogICAgICAgICAgY29uc3QgdGFyZ2V0R3JvdXBzID0g
c2VsZWN0QWxsID8gWy4uLmdldEdyb3VwSWRzKCldIDogW107CiAgICAgICAgICBpZiAoc3RhdGUu
YnVzeSkgcmV0dXJuOwogICAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgICB0cnkg
ewogICAgICAgICAgICBmb3IgKGNvbnN0IHUgb2Ygc3RhdGUudXNlcnMpIHsKICAgICAgICAgICAg
ICBhd2FpdCByZXF1ZXN0KGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodS51c2VybmFtZSl9
L2RpcmVjdC1ydWxlc2AsIHsKICAgICAgICAgICAgICAgIG1ldGhvZDogJ1BBVENIJywKICAgICAg
ICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgZ3JvdXBzOiB0YXJnZXRHcm91cHMgfSkK
ICAgICAgICAgICAgICB9KTsKICAgICAgICAgICAgfQogICAgICAgICAgICB0b2FzdChzZWxlY3RB
bGwgPyAn5bey5Li65YWo6YOo55So5oi35YWo6YCJ55u06L+e5YiG57uEJyA6ICflt7LkuLrlhajp
g6jnlKjmiLfmuIXnqbrnm7Tov57liIbnu4QnKTsKICAgICAgICAgICAgYXdhaXQgbG9hZCh0cnVl
KTsKICAgICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIH0gY2F0Y2ggKGVy
cikgewogICAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgICB9IGZp
bmFsbHkgewogICAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAgICB9CiAgICAg
ICAgfQogICAgICB9KTsKCiAgICAgIC8qIERpcmVjdCBSdWxlcyBVbmlmaWVkIENyb3NzLUdyb3Vw
IEltcG9ydCAvIEV4cG9ydCAqLwogICAgICBjb25zdCBHUk9VUF9BTElBU19NQVAgPSB7CiAgICAg
ICAgY25fcGFwZXJzOiAnY25fcGFwZXJzJywgJ+S4reaWh+iuuuaWh+W6kyc6ICdjbl9wYXBlcnMn
LCAn5Lit5paH6K665paHJzogJ2NuX3BhcGVycycsCiAgICAgICAgZW5fcGFwZXJzOiAnZW5fcGFw
ZXJzJywgJ+iLseaWh+iuuuaWh+W6kyc6ICdlbl9wYXBlcnMnLCAn6Iux5paH6K665paHJzogJ2Vu
X3BhcGVycycsCiAgICAgICAgY2FtcHVzX2NvbW1vbjogJ2NhbXB1c19jb21tb24nLCAn5pWZ6IKy
572RIGVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kWVkdS5jbic6ICdjYW1wdXNf
Y29tbW9uJywgJ+aVmeiCsue9kSc6ICdjYW1wdXNfY29tbW9uJywgJ+agoeWbree9kSc6ICdjYW1w
dXNfY29tbW9uJywKICAgICAgICBjdXN0b206ICdjdXN0b20nLCAn6Ieq5a6a5LmJ55u06L+e572R
56uZJzogJ2N1c3RvbScsICfoh6rlrprkuYnnm7Tov54nOiAnY3VzdG9tJywgJ+iHquWumuS5iSc6
ICdjdXN0b20nCiAgICAgIH07CgogICAgICBmdW5jdGlvbiByZXNvbHZlR3JvdXBJZChyYXcpIHsK
ICAgICAgICBjb25zdCBrZXkgPSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCkudG9Mb3dlckNhc2Uo
KTsKICAgICAgICByZXR1cm4gR1JPVVBfQUxJQVNfTUFQW2tleV0gfHwgJyc7CiAgICAgIH0KCiAg
ICAgIGZ1bmN0aW9uIHBhcnNlRW5hYmxlZEZsYWcodmFsLCBmYWxsYmFjayA9IHRydWUpIHsKICAg
ICAgICBpZiAodmFsID09PSB1bmRlZmluZWQgfHwgdmFsID09PSBudWxsIHx8IHZhbCA9PT0gJycp
IHJldHVybiBmYWxsYmFjazsKICAgICAgICBpZiAodHlwZW9mIHZhbCA9PT0gJ2Jvb2xlYW4nKSBy
ZXR1cm4gdmFsOwogICAgICAgIGNvbnN0IHMgPSBTdHJpbmcodmFsKS50cmltKCkudG9Mb3dlckNh
c2UoKTsKICAgICAgICBpZiAoWycwJywgJ2ZhbHNlJywgJ25vJywgJ29mZicsICduJywgJ+WBnOeU
qCcsICflhbPpl60nLCAn5YWzJ10uaW5jbHVkZXMocykpIHJldHVybiBmYWxzZTsKICAgICAgICBp
ZiAoWycxJywgJ3RydWUnLCAneWVzJywgJ29uJywgJ3knLCAn5ZCv55SoJywgJ+W8gOWQrycsICfl
vIAnXS5pbmNsdWRlcyhzKSkgcmV0dXJuIHRydWU7CiAgICAgICAgcmV0dXJuIGZhbGxiYWNrOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiBjc3ZFc2NhcGUodmFsKSB7CiAgICAgICAgY29uc3QgcyA9
IFN0cmluZyh2YWwgPz8gJycpOwogICAgICAgIHJldHVybiAvWyIsXHJcbl0vLnRlc3QocykgPyBg
IiR7cy5yZXBsYWNlKC8iL2csICciIicpfSJgIDogczsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
cGFyc2VDc3ZMaW5lKGxpbmUpIHsKICAgICAgICBjb25zdCBvdXQgPSBbXTsKICAgICAgICBsZXQg
Y3VyID0gJyc7CiAgICAgICAgbGV0IGluUXVvdGVzID0gZmFsc2U7CiAgICAgICAgZm9yIChsZXQg
aSA9IDA7IGkgPCBsaW5lLmxlbmd0aDsgaSsrKSB7CiAgICAgICAgICBjb25zdCBjaCA9IGxpbmVb
aV07CiAgICAgICAgICBpZiAoaW5RdW90ZXMpIHsKICAgICAgICAgICAgaWYgKGNoID09PSAnIicg
JiYgbGluZVtpICsgMV0gPT09ICciJykgeyBjdXIgKz0gJyInOyBpKys7IH0KICAgICAgICAgICAg
ZWxzZSBpZiAoY2ggPT09ICciJykgaW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICAgICAgZWxzZSBj
dXIgKz0gY2g7CiAgICAgICAgICB9IGVsc2UgaWYgKGNoID09PSAnIicpIHsKICAgICAgICAgICAg
aW5RdW90ZXMgPSB0cnVlOwogICAgICAgICAgfSBlbHNlIGlmIChjaCA9PT0gJywnKSB7CiAgICAg
ICAgICAgIG91dC5wdXNoKGN1ci50cmltKCkpOwogICAgICAgICAgICBjdXIgPSAnJzsKICAgICAg
ICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGN1ciArPSBjaDsKICAgICAgICAgIH0KICAgICAgICB9
CiAgICAgICAgb3V0LnB1c2goY3VyLnRyaW0oKSk7CiAgICAgICAgcmV0dXJuIG91dDsKICAgICAg
fQoKICAgICAgZnVuY3Rpb24gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpIHsKICAgICAgICBj
b25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgY29uc3QgZGlzYWJsZWRTZXQg
PSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICBj
b25zdCBjdXN0b21FbnRyaWVzID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdOwog
ICAgICAgIGNvbnN0IGl0ZW1zID0gW107CiAgICAgICAgZm9yIChjb25zdCBnaWQgb2YgZ3JvdXBJ
ZHMpIHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAg
ICBmb3IgKGNvbnN0IGQgb2YgaW5mby5kb21haW5zKSB7CiAgICAgICAgICAgIGl0ZW1zLnB1c2go
ewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5m
by50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGQuZG9tYWluLAogICAgICAgICAgICAgIGxh
YmVsOiBkLmxhYmVsIHx8IGQuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6ICFkaXNhYmxl
ZFNldC5oYXMoZC5kb21haW4pCiAgICAgICAgICAgIH0pOwogICAgICAgICAgfQogICAgICAgICAg
Zm9yIChjb25zdCBjIG9mIGN1c3RvbUVudHJpZXMpIHsKICAgICAgICAgICAgaWYgKGMuZ3JvdXAg
IT09IGdpZCkgY29udGludWU7CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAg
IGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAg
ICAgICAgICBkb21haW46IGMuZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBjLmxhYmVsIHx8
IGMuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6IGMuZW5hYmxlZCAhPT0gZmFsc2UKICAg
ICAgICAgICAgfSk7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIHJldHVybiBpdGVtczsK
ICAgICAgfQoKICAgICAgJCgnI2RyLWltcG9ydC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGlj
aycsICgpID0+IHsKICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0
ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICBjb25z
dCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhmYWxsYmFja0dpZCk7CiAgICAgICAgJCgnI2ltcC10aXRs
ZScpLnRleHRDb250ZW50ID0gJ+WvvOWFpeebtOi/nuinhOWIme+8iOaUr+aMgei3qOWIhue7hO+8
iSc7CiAgICAgICAgJCgnI2ltcC1kZXNjJykudGV4dENvbnRlbnQgPSBg5pSv5oyB5LiA5qyh5a+8
5YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb55yB
55Wl5YiG57uE5YiX5pe26buY6K6k5b2S5YWl44CMJHtpbmZvLnRpdGxlfeOAjeOAgmA7CiAgICAg
ICAgJCgnI2ltcC1vdmVyd3JpdGUnKS5jaGVja2VkID0gZmFsc2U7CiAgICAgICAgaW1wb3J0RGlh
bG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNpbXAtY3N2LXRwbC1idG4nKS5h
ZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBsaW5lcyA9IFsK
ICAgICAgICAgICdncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZCcsCiAgICAgICAgICAn5Lit5paH
6K665paH5bqTLGh0dHBzOi8vd3d3LmNua2kubmV0LOS4reWbveefpee9kSwxJywKICAgICAgICAg
ICfoi7HmloforrrmloflupMsaHR0cHM6Ly9pZWVleHBsb3JlLmllZWUub3JnL2RvY3VtZW50LzEy
MyxJRUVFIFhwbG9yZSwxJywKICAgICAgICAgICfmlZnogrLnvZEgZWR1LmNuLGVkdS5jbizkuK3l
m73mlZnogrLnp5HnoJTnvZEsMScsCiAgICAgICAgICAn6Ieq5a6a5LmJ55u06L+e572R56uZLGh0
dHBzOi8vbGliLm5ldS5lZHUuY24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDEnCiAgICAgICAgXTsK
ICAgICAgICBjb25zdCBjc3YgPSAnXHVGRUZGJyArIGxpbmVzLmpvaW4oJ1xyXG4nKSArICdcclxu
JzsKICAgICAgICBjb25zdCB1cmwgPSBVUkwuY3JlYXRlT2JqZWN0VVJMKG5ldyBCbG9iKFtjc3Zd
LCB7IHR5cGU6ICd0ZXh0L2NzdjtjaGFyc2V0PXV0Zi04JyB9KSk7CiAgICAgICAgY29uc3QgYSA9
IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAg
ICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtdGVtcGxhdGUuY3N2JzsKICAgICAgICBhLmNs
aWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9PiBVUkwucmV2b2tlT2JqZWN0VVJMKHVybCks
IDEwMDApOwogICAgICB9KTsKCiAgICAgICQoJyNpbXAtcGljay1maWxlLWJ0bicpLmFkZEV2ZW50
TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGltcG9ydERpYWxvZy5jbG9zZSgpOwog
ICAgICAgICQoJyNkci1maWxlLWlucHV0JykuY2xpY2soKTsKICAgICAgfSk7CgogICAgICAkKCcj
ZHItZmlsZS1pbnB1dCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAg
IGNvbnN0IGlucHV0ID0gZS50YXJnZXQ7CiAgICAgICAgY29uc3QgZmlsZSA9IGlucHV0LmZpbGVz
ICYmIGlucHV0LmZpbGVzWzBdOwogICAgICAgIGlmICghZmlsZSkgcmV0dXJuOwogICAgICAgIGNv
bnN0IG92ZXJ3cml0ZSA9IEJvb2xlYW4oJCgnI2ltcC1vdmVyd3JpdGUnKSAmJiAkKCcjaW1wLW92
ZXJ3cml0ZScpLmNoZWNrZWQpOwogICAgICAgIGNvbnN0IHJlYWRlciA9IG5ldyBGaWxlUmVhZGVy
KCk7CiAgICAgICAgcmVhZGVyLm9ubG9hZCA9IGFzeW5jICgpID0+IHsKICAgICAgICAgIGNvbnN0
IHRleHQgPSBTdHJpbmcocmVhZGVyLnJlc3VsdCB8fCAnJyk7CiAgICAgICAgICBjb25zdCBmYWxs
YmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0
ZS5kckFjdGl2ZUNhdDsKICAgICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsK
ICAgICAgICAgIGNvbnN0IHZhbGlkR3JvdXBTZXQgPSBuZXcgU2V0KGdyb3VwSWRzKTsKCiAgICAg
ICAgICBjb25zdCByYXdSZWNvcmRzID0gW107CiAgICAgICAgICBsZXQgZmlsZUVuYWJsZWRHcm91
cHMgPSBudWxsOwogICAgICAgICAgbGV0IGZpbGVEaXNhYmxlZERvbWFpbnMgPSBudWxsOwoKICAg
ICAgICAgIGNvbnN0IGZuYW1lID0gZmlsZS5uYW1lLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgICBp
ZiAoZm5hbWUuZW5kc1dpdGgoJy5qc29uJykpIHsKICAgICAgICAgICAgdHJ5IHsKICAgICAgICAg
ICAgICBjb25zdCBvYmogPSBKU09OLnBhcnNlKHRleHQpOwogICAgICAgICAgICAgIGlmIChvYmog
JiYgIUFycmF5LmlzQXJyYXkob2JqKSkgewogICAgICAgICAgICAgICAgaWYgKEFycmF5LmlzQXJy
YXkob2JqLmVuYWJsZWRfZ3JvdXBzKSkgewogICAgICAgICAgICAgICAgICBmaWxlRW5hYmxlZEdy
b3VwcyA9IG9iai5lbmFibGVkX2dyb3Vwcy5tYXAocmVzb2x2ZUdyb3VwSWQpLmZpbHRlcihnID0+
IHZhbGlkR3JvdXBTZXQuaGFzKGcpKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAg
IGlmIChBcnJheS5pc0FycmF5KG9iai5kaXNhYmxlZF9kb21haW5zKSkgewogICAgICAgICAgICAg
ICAgICBmaWxlRGlzYWJsZWREb21haW5zID0gb2JqLmRpc2FibGVkX2RvbWFpbnMubWFwKG5vcm1h
bGl6ZVJvb3REb21haW4pLmZpbHRlcihCb29sZWFuKTsKICAgICAgICAgICAgICAgIH0KICAgICAg
ICAgICAgICB9CiAgICAgICAgICAgICAgY29uc3QgbGlzdCA9IEFycmF5LmlzQXJyYXkob2JqKQog
ICAgICAgICAgICAgICAgPyBvYmoKICAgICAgICAgICAgICAgIDogKEFycmF5LmlzQXJyYXkob2Jq
Lml0ZW1zKSA/IG9iai5pdGVtcyA6IChvYmouY3VzdG9tX2VudHJpZXMgfHwgb2JqLnNpdGVzIHx8
IG9iai5kb21haW5zIHx8IFtdKSk7CiAgICAgICAgICAgICAgbGlzdC5mb3JFYWNoKGl0ZW0gPT4g
ewogICAgICAgICAgICAgICAgaWYgKHR5cGVvZiBpdGVtID09PSAnc3RyaW5nJykgewogICAgICAg
ICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjog
aXRlbSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNl
IGlmIChpdGVtICYmIHR5cGVvZiBpdGVtID09PSAnb2JqZWN0JykgewogICAgICAgICAgICAgICAg
ICBjb25zdCBnID0gcmVzb2x2ZUdyb3VwSWQoaXRlbS5ncm91cCkgfHwgZmFsbGJhY2tHaWQ7CiAg
ICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7CiAgICAgICAgICAgICAgICAgICAgZ3Jv
dXA6IGcsCiAgICAgICAgICAgICAgICAgICAgZG9tYWluOiBpdGVtLmRvbWFpbiwKICAgICAgICAg
ICAgICAgICAgICBsYWJlbDogaXRlbS5sYWJlbCB8fCBpdGVtLm5hbWUgfHwgJycsCiAgICAgICAg
ICAgICAgICAgICAgZW5hYmxlZDogcGFyc2VFbmFibGVkRmxhZyhpdGVtLmVuYWJsZWQsIHRydWUp
CiAgICAgICAgICAgICAgICAgIH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0p
OwogICAgICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICAgICAgdG9hc3QoJ0pTT04g5paH
5Lu26Kej5p6Q5aSx6LSlJywgdHJ1ZSk7CiAgICAgICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsK
ICAgICAgICAgICAgICByZXR1cm47CiAgICAgICAgICAgIH0KICAgICAgICAgIH0gZWxzZSBpZiAo
Zm5hbWUuZW5kc1dpdGgoJy5jc3YnKSkgewogICAgICAgICAgICB0ZXh0LnJlcGxhY2UoL15cdUZF
RkYvLCAnJykuc3BsaXQoL1xyP1xuLykuZm9yRWFjaChsaW5lID0+IHsKICAgICAgICAgICAgICBj
b25zdCB0cmltbWVkID0gbGluZS50cmltKCk7CiAgICAgICAgICAgICAgaWYgKCF0cmltbWVkKSBy
ZXR1cm47CiAgICAgICAgICAgICAgY29uc3QgY29scyA9IHBhcnNlQ3N2TGluZSh0cmltbWVkKTsK
ICAgICAgICAgICAgICBpZiAoIWNvbHMubGVuZ3RoIHx8ICFjb2xzWzBdKSByZXR1cm47CiAgICAg
ICAgICAgICAgaWYgKC9eKGdyb3VwfOWIhue7hHznu4R8ZG9tYWlufOWfn+WQjXznvZHnq5kpJC9p
LnRlc3QoY29sc1swXSkgJiYgKCFjb2xzWzFdIHx8IC9eKGRvbWFpbnzln5/lkI18572R56uZfGxh
YmVsfOWkh+azqCkkL2kudGVzdChjb2xzWzFdKSkpIHsKICAgICAgICAgICAgICAgIHJldHVybjsK
ICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgaWYgKGNvbHMubGVuZ3RoID49IDQpIHsKICAg
ICAgICAgICAgICAgIGNvbnN0IGcgPSByZXNvbHZlR3JvdXBJZChjb2xzWzBdKSB8fCBmYWxsYmFj
a0dpZDsKICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnLCBkb21haW46
IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFn
KGNvbHNbM10sIHRydWUpIH0pOwogICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGgg
PT09IDMpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1sw
XSk7CiAgICAgICAgICAgICAgICBpZiAoZzApIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jk
cy5wdXNoKHsgZ3JvdXA6IGcwLCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcn
LCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAg
ICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNb
MF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNb
Ml0sIHRydWUpIH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSBpZiAo
Y29scy5sZW5ndGggPT09IDIpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdy
b3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAgICBpZiAoZzAgJiYgbm9ybWFsaXplUm9vdERv
bWFpbihjb2xzWzFdKSkgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91
cDogZzAsIGRvbWFpbjogY29sc1sxXSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAg
ICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsg
Z3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcn
LCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxz
ZSB7CiAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQs
IGRvbWFpbjogY29sc1swXSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAg
ICAgIH0KICAgICAgICAgICAgfSk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0ZXh0
LnNwbGl0KC9ccj9cbi8pLmZvckVhY2gobGluZSA9PiB7CiAgICAgICAgICAgICAgY29uc3QgdHJp
bW1lZCA9IGxpbmUudHJpbSgpOwogICAgICAgICAgICAgIGlmICghdHJpbW1lZCB8fCB0cmltbWVk
LnN0YXJ0c1dpdGgoJyMnKSB8fCAvXnBheWxvYWRccyo6L2kudGVzdCh0cmltbWVkKSkgcmV0dXJu
OwogICAgICAgICAgICAgIGNvbnN0IG0gPSAvRE9NQUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixc
cyNdKykvaS5leGVjKHRyaW1tZWQpOwogICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdy
b3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBtID8gbVsxXSA6IHRyaW1tZWQsIGxhYmVsOiAnJywg
ZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CgogICAgICAgICAg
aW5wdXQudmFsdWUgPSAnJzsKCiAgICAgICAgICBjb25zdCBwcmVzZXRNYXAgPSB7fTsKICAgICAg
ICAgIGZvciAoY29uc3QgZ2lkIG9mIGdyb3VwSWRzKSB7CiAgICAgICAgICAgIHByZXNldE1hcFtn
aWRdID0gbmV3IFNldChnZXRQcmVzZXRJbmZvKGdpZCkuZG9tYWlucy5tYXAoZCA9PiBkLmRvbWFp
bi50b0xvd2VyQ2FzZSgpKSk7CiAgICAgICAgICB9CgogICAgICAgICAgY29uc3QgbmV4dEVuYWJs
ZWRHcm91cHMgPSAob3ZlcndyaXRlICYmIGZpbGVFbmFibGVkR3JvdXBzICE9PSBudWxsKQogICAg
ICAgICAgICA/IGZpbGVFbmFibGVkR3JvdXBzCiAgICAgICAgICAgIDogWy4uLihzdGF0ZS5kckRh
dGEuZW5hYmxlZF9ncm91cHMgfHwgW10pXTsKICAgICAgICAgIGNvbnN0IG5leHREaXNhYmxlZFNl
dCA9IG5ldyBTZXQoKG92ZXJ3cml0ZSAmJiBmaWxlRGlzYWJsZWREb21haW5zICE9PSBudWxsKQog
ICAgICAgICAgICA/IGZpbGVEaXNhYmxlZERvbWFpbnMKICAgICAgICAgICAgOiAoc3RhdGUuZHJE
YXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pKTsKCiAgICAgICAgICBjb25zdCBjdXN0b21NYXAg
PSBuZXcgTWFwKCk7CiAgICAgICAgICBpZiAoIW92ZXJ3cml0ZSkgewogICAgICAgICAgICBmb3Ig
KGNvbnN0IGMgb2YgKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkpIHsKICAgICAg
ICAgICAgICBjdXN0b21NYXAuc2V0KGAke2MuZ3JvdXB9Ojoke2MuZG9tYWlufWAsIHsgLi4uYyB9
KTsKICAgICAgICAgICAgfQogICAgICAgICAgfQoKICAgICAgICAgIGxldCBhZGRlZENvdW50ID0g
MDsKICAgICAgICAgIGxldCB1cGRhdGVkQ291bnQgPSAwOwogICAgICAgICAgbGV0IHNraXBwZWRD
b3VudCA9IDA7CiAgICAgICAgICBjb25zdCB0b3VjaGVkR3JvdXBzID0gbmV3IFNldCgpOwoKICAg
ICAgICAgIGZvciAoY29uc3QgcmVjIG9mIHJhd1JlY29yZHMpIHsKICAgICAgICAgICAgY29uc3Qg
ZG9tID0gbm9ybWFsaXplUm9vdERvbWFpbihyZWMuZG9tYWluKTsKICAgICAgICAgICAgY29uc3Qg
Z2lkID0gdmFsaWRHcm91cFNldC5oYXMocmVjLmdyb3VwKSA/IHJlYy5ncm91cCA6IGZhbGxiYWNr
R2lkOwogICAgICAgICAgICBpZiAoIWRvbSkgeyBza2lwcGVkQ291bnQrKzsgY29udGludWU7IH0K
ICAgICAgICAgICAgdG91Y2hlZEdyb3Vwcy5hZGQoZ2lkKTsKICAgICAgICAgICAgaWYgKHByZXNl
dE1hcFtnaWRdICYmIHByZXNldE1hcFtnaWRdLmhhcyhkb20pKSB7CiAgICAgICAgICAgICAgY29u
c3Qgd2FzRGlzYWJsZWQgPSBuZXh0RGlzYWJsZWRTZXQuaGFzKGRvbSk7CiAgICAgICAgICAgICAg
aWYgKHJlYy5lbmFibGVkKSBuZXh0RGlzYWJsZWRTZXQuZGVsZXRlKGRvbSk7CiAgICAgICAgICAg
ICAgZWxzZSBuZXh0RGlzYWJsZWRTZXQuYWRkKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHdhc0Rp
c2FibGVkID09PSByZWMuZW5hYmxlZCkgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgY29u
dGludWU7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgY29uc3Qga2V5ID0gYCR7Z2lkfTo6JHtk
b219YDsKICAgICAgICAgICAgY29uc3QgbGFiZWwgPSBTdHJpbmcocmVjLmxhYmVsIHx8ICcnKS50
cmltKCk7CiAgICAgICAgICAgIGlmIChjdXN0b21NYXAuaGFzKGtleSkpIHsKICAgICAgICAgICAg
ICBjb25zdCBwcmV2ID0gY3VzdG9tTWFwLmdldChrZXkpOwogICAgICAgICAgICAgIGNvbnN0IG5l
eHRMYWJlbCA9IGxhYmVsIHx8IHByZXYubGFiZWwgfHwgZG9tOwogICAgICAgICAgICAgIGNvbnN0
IG5leHRFbmFibGVkID0gcmVjLmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgICAgIGlmIChw
cmV2LmxhYmVsICE9PSBuZXh0TGFiZWwgfHwgKHByZXYuZW5hYmxlZCAhPT0gZmFsc2UpICE9PSBu
ZXh0RW5hYmxlZCkgewogICAgICAgICAgICAgICAgY3VzdG9tTWFwLnNldChrZXksIHsgZ3JvdXA6
IGdpZCwgZG9tYWluOiBkb20sIGxhYmVsOiBuZXh0TGFiZWwsIGVuYWJsZWQ6IG5leHRFbmFibGVk
IH0pOwogICAgICAgICAgICAgICAgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgfQogICAg
ICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgIGN1c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3Vw
OiBnaWQsIGRvbWFpbjogZG9tLCBsYWJlbDogbGFiZWwgfHwgZG9tLCBlbmFibGVkOiByZWMuZW5h
YmxlZCAhPT0gZmFsc2UgfSk7CiAgICAgICAgICAgICAgYWRkZWRDb3VudCsrOwogICAgICAgICAg
ICB9CiAgICAgICAgICB9CgogICAgICAgICAgaWYgKCFvdmVyd3JpdGUgJiYgYWRkZWRDb3VudCA9
PT0gMCAmJiB1cGRhdGVkQ291bnQgPT09IDApIHsKICAgICAgICAgICAgdG9hc3QoYOacquWPkeeO
sOWPr+aWsOWinuaIluabtOaWsOeahOacieaViOinhOWImSR7c2tpcHBlZENvdW50ID8gYO+8iOi3
s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWI77yJYCA6ICcnfWAsIHRydWUpOwogICAgICAg
ICAgICByZXR1cm47CiAgICAgICAgICB9CgogICAgICAgICAgY29uc3Qgc3VtbWFyeSA9IG92ZXJ3
cml0ZQogICAgICAgICAgICA/IGDlt7LmlbTmnLrov5jljp/vvJrmlrDlop4gJHthZGRlZENvdW50
fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91
cHMuc2l6ZX0g5Liq5YiG57uE77yJYAogICAgICAgICAgICA6IGDlt7Llr7zlhaXvvJrmlrDlop4g
JHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAk
e3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJYDsKICAgICAgICAgIGF3YWl0IHNhdmVE
aXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBuZXh0RW5hYmxlZEdyb3Vw
cywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXkuZnJvbShuZXh0RGlzYWJsZWRT
ZXQpLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXkuZnJvbShjdXN0b21NYXAudmFs
dWVzKCkpCiAgICAgICAgICB9LCBza2lwcGVkQ291bnQgPyBgJHtzdW1tYXJ5fe+8jOi3s+i/hyAk
e3NraXBwZWRDb3VudH0g5p2h5peg5pWIYCA6IHN1bW1hcnkpOwogICAgICAgIH07CiAgICAgICAg
cmVhZGVyLnJlYWRBc1RleHQoZmlsZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1j
c3YtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3Qg
aXRlbXMgPSBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1zKCk7CiAgICAgICAgY29uc3Qgcm93cyA9
IFsnZ3JvdXAsZG9tYWluLGxhYmVsLGVuYWJsZWQnXTsKICAgICAgICBmb3IgKGNvbnN0IGl0IG9m
IGl0ZW1zKSB7CiAgICAgICAgICByb3dzLnB1c2goWwogICAgICAgICAgICBjc3ZFc2NhcGUoaXQu
Z3JvdXBUaXRsZSksCiAgICAgICAgICAgIGNzdkVzY2FwZShpdC5kb21haW4pLAogICAgICAgICAg
ICBjc3ZFc2NhcGUoaXQubGFiZWwpLAogICAgICAgICAgICBpdC5lbmFibGVkID8gJzEnIDogJzAn
CiAgICAgICAgICBdLmpvaW4oJywnKSk7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGNzdiA9ICdc
dUZFRkYnICsgcm93cy5qb2luKCdcclxuJykgKyAnXHJcbic7CiAgICAgICAgY29uc3QgdXJsID0g
VVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hh
cnNldD11dGYtOCcgfSkpOwogICAgICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50
KCdhJyk7CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0
LXJ1bGVzLWFsbC5jc3YnOwogICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgp
ID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWv
vOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yIQ1NW
77yJYCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1qc29uLWJ0bicpLmFkZEV2ZW50
TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGl0ZW1zID0gY29sbGVjdEFs
bERpcmVjdFJ1bGVJdGVtcygpOwogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB2
ZXJzaW9uOiAyLAogICAgICAgICAgZXhwb3J0ZWRfYXQ6IG5ldyBEYXRlKCkudG9JU09TdHJpbmco
KSwKICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMg
fHwgW10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRf
ZG9tYWlucyB8fCBbXSwKICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3Vz
dG9tX2VudHJpZXMgfHwgW10sCiAgICAgICAgICBpdGVtczogaXRlbXMubWFwKCh7IGdyb3VwLCBk
b21haW4sIGxhYmVsLCBlbmFibGVkIH0pID0+ICh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFi
bGVkIH0pKQogICAgICAgIH07CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVS
TChuZXcgQmxvYihbSlNPTi5zdHJpbmdpZnkocGF5bG9hZCwgbnVsbCwgMildLCB7IHR5cGU6ICdh
cHBsaWNhdGlvbi9qc29uJyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVs
ZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdk
aXJlY3QtcnVsZXMtYmFja3VwLmpzb24nOwogICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRU
aW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9h
c3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE
5YiZ77yISlNPTu+8iWApOwogICAgICB9KTsKCiAgICAgIC8qIEluaXRpYWwgTG9hZCAmIEluZGVw
ZW5kZW50IFBvbGxpbmcgKDFzIHVzZXJzLCA1cyBzeXN0ZW0gaGVhbHRoLCA2MHMgaGlzdG9yeSkg
Ki8KICAgICAgbG9hZCh0cnVlKTsKICAgICAgbG9hZFN5c3RlbSgpOwogICAgICBsb2FkSGlzdG9y
eSgpOwogICAgICBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4gewog
ICAgICAgIGNvbnN0IG1vZGFsT3BlbiA9IHN0YXRlLmRyYXdlclVzZXIgIT09IG51bGwgfHwgY3Jl
YXRlRGlhbG9nLm9wZW4gfHwgcmVzZXREaWFsb2cub3BlbiB8fCByZXNldFJlc3VsdERpYWxvZy5v
cGVuIHx8IGRlbGV0ZURpYWxvZy5vcGVuIHx8IGltcG9ydERpYWxvZy5vcGVuOwogICAgICAgIGlm
ICghc3RhdGUuYnVzeSAmJiAhbW9kYWxPcGVuKSBsb2FkKGZhbHNlKTsKICAgICAgfSwgMTAwMCk7
CiAgICAgIHNldEludGVydmFsKCgpID0+IHsgbG9hZFN5c3RlbSgpOyB9LCA1MDAwKTsKICAgICAg
c2V0SW50ZXJ2YWwoKCkgPT4geyBsb2FkSGlzdG9yeSgpOyB9LCA2MDAwMCk7CiAgICB9KSgpOwog
IDwvc2NyaXB0Pgo8L2JvZHk+CjwvaHRtbD4K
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
