#!/usr/bin/env bash
# Based on SkYFly2233/NEU-campus-free and fscarmen/sing-box (GNU GPL v3.0).
# Modified by xing-chen29 (2026-12-06) for xing-chen29/NEU-campus-ipv6-free-panel.
# Licensed under GNU GPL v3.0 (see LICENSE and NOTICE).

# 当前脚本版本号
VERSION='v2.1.0-panel (2026.12.13)'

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
IgpRT1NfUFJPRklMRV9NRVRBX0tFWSA9ICJxb3NfcHJvZmlsZSIKTklHSFRfRlJFRV9FTkFCTEVE
X01FVEFfS0VZID0gIm5pZ2h0X2ZyZWVfZW5hYmxlZCIKTklHSFRfRlJFRV9TVEFSVF9NRVRBX0tF
WSA9ICJuaWdodF9mcmVlX3N0YXJ0IgpOSUdIVF9GUkVFX0VORF9NRVRBX0tFWSA9ICJuaWdodF9m
cmVlX2VuZCIKREVGQVVMVF9OSUdIVF9GUkVFX1NUQVJUID0gIjAwOjAwIgpERUZBVUxUX05JR0hU
X0ZSRUVfRU5EID0gIjA1OjAwIgpOSUdIVF9GUkVFX1NUQVJUX0RFTEFZX01JTiA9IDEKTklHSFRf
RlJFRV9FTkRfTEVBRF9NSU4gPSAzCk1JTl9OSUdIVF9GUkVFX0RVUkFUSU9OX01JTiA9IDEwClRJ
TUVfSEhNTV9SRSA9IHJlLmNvbXBpbGUociJeKD86KD86WzAxXVxkfDJbMC0zXSk6WzAtNV1cZHwy
NDowMCkkIikKREVGQVVMVF9CSUxMSU5HX1JFU0VUX0RBWSA9IDEKREVGQVVMVF9RT1NfVE9UQUxf
TUJQUyA9IDUwMApNSU5fUU9TX1RPVEFMX01CUFMgPSAxMApNQVhfUU9TX1RPVEFMX01CUFMgPSAx
MDAwMApERUZBVUxUX1FPU19QUk9GSUxFID0gImJhbGFuY2VkIgpRT1NfUFJPRklMRVM6IGRpY3Rb
c3RyLCBkaWN0W3N0ciwgb2JqZWN0XV0gPSB7CiAgICAiYmFsYW5jZWQiOiB7ImxhYmVsIjogIuWd
h+ihoSIsICJhZG1pbiI6IDQ1LCAidmlwIjogMzUsICJzdGFuZGFyZCI6IDIwfSwKICAgICJhZG1p
bl9maXJzdCI6IHsibGFiZWwiOiAi566h55CG5ZGY5LyY5YWIIiwgImFkbWluIjogNjAsICJ2aXAi
OiAyNSwgInN0YW5kYXJkIjogMTV9LAogICAgImR1YWxfaGlnaCI6IHsibGFiZWwiOiAi6auY5LyY
5Y+M5L+dIiwgImFkbWluIjogNDAsICJ2aXAiOiA0NSwgInN0YW5kYXJkIjogMTV9LAogICAgImZh
aXIiOiB7ImxhYmVsIjogIuWkmuS6uuW5s+WIhiIsICJhZG1pbiI6IDM0LCAidmlwIjogMzMsICJz
dGFuZGFyZCI6IDMzfSwKfQpRT1NfV0VJR0hUUzogZGljdFtzdHIsIGludF0gPSB7ImFkbWluIjog
NDUsICJ2aXAiOiAzNSwgInN0YW5kYXJkIjogMjB9ClZBTElEX1BSSU9SSVRJRVMgPSAoImFkbWlu
IiwgInZpcCIsICJzdGFuZGFyZCIpClZBTElEX05PTl9BRE1JTl9QUklPUklUSUVTID0gKCJ2aXAi
LCAic3RhbmRhcmQiKQpUWl9DTiA9IGR0LnRpbWV6b25lKGR0LnRpbWVkZWx0YShob3Vycz04KSkK
REFURV9SRSA9IHJlLmNvbXBpbGUociJeXGR7NH0tXGR7Mn0tXGR7Mn0kIikKTEVHQUNZX01PTlRI
X1JFID0gcmUuY29tcGlsZShyIl5cZHs0fS1cZHsyfSQiKQpNQVhfTk9URV9MRU5HVEggPSA2NApN
QVhfU1BFRURfTUJQUyA9IDEwMDAwMApWQUxJRF9TVUJfTU9ERVMgPSAoImNhbXB1cyIsICJub3Jt
YWwiKQpQT1JUX01JTiA9IDMwMDAwClBPUlRfTUFYID0gMzk5OTkKVFVJQ19QT1JUX01JTiA9IDQw
MDAwClRVSUNfUE9SVF9NQVggPSA0OTk5OQpDT1VOVEVSX0lOID0gIlNCVV9JTiIKQ09VTlRFUl9P
VVQgPSAiU0JVX09VVCIKQ09VTlRFUl9QUkVGSVggPSAiU0JVIgpUQ19NQU5HTEVfQ0hBSU4gPSAi
U0JVX1RDIgpUQ19NQVJLX0JBU0UgPSAxMDAwMApPVVRCT1VORF9ST1VURVNfQ09ORl9OQU1FID0g
IjM1X3NidXNlcl9vdXRib3VuZF9yb3V0ZXMuanNvbiIKTUFOQUdFRF9DT05GX0dMT0JTID0gKAog
ICAgIjMwX3NidXNlcl8qX2h5c3RlcmlhMl9pbmJvdW5kcy5qc29uIiwKICAgICIzMV9zYnVzZXJf
Kl90dWljX2luYm91bmRzLmpzb24iLAogICAgT1VUQk9VTkRfUk9VVEVTX0NPTkZfTkFNRSwKKQpV
U0VSTkFNRV9SRSA9IHJlLmNvbXBpbGUociJeW0EtWmEtejAtOV8tXXsxLDMyfSQiKQpUT0tFTl9S
RSA9IHJlLmNvbXBpbGUociJeW2EtZjAtOV17NjR9JCIpCklGQUNFX1JFID0gcmUuY29tcGlsZShy
Il5bQS1aYS16MC05Xy46LV17MSwzMn0kIikKQU5TSV9SRSA9IHJlLmNvbXBpbGUociJceDFiXFtb
MC05O10qbSIpCkRJUkVDVF9SVUxFU19NRVRBX0tFWSA9ICJkaXJlY3RfcnVsZXNfanNvbiIKRElS
RUNUX0lQX0dST1VQX0lEID0gImRpcmVjdF9pcHMiCkRJUkVDVF9DTl9JUFY2X0dST1VQX0lEID0g
ImNuX2lwdjYiCkRJUkVDVF9SVUxFX0dST1VQX0lEUyA9ICgKICAgICJjbl9wYXBlcnMiLAogICAg
ImVuX3BhcGVycyIsCiAgICAiY2FtcHVzX2NvbW1vbiIsCiAgICAiY3VzdG9tIiwKICAgIERJUkVD
VF9JUF9HUk9VUF9JRCwKICAgIERJUkVDVF9DTl9JUFY2X0dST1VQX0lELAopCkRFRkFVTFRfVVNF
Ul9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTiA9IGpzb24uZHVtcHMoCiAgICBsaXN0KERJUkVDVF9S
VUxFX0dST1VQX0lEUyksIHNlcGFyYXRvcnM9KCIsIiwgIjoiKQopCkRFRkFVTFRfR0xPQkFMX0RJ
UkVDVF9SVUxFUzogZGljdFtzdHIsIG9iamVjdF0gPSB7CiAgICAiZW5hYmxlZF9ncm91cHMiOiBb
ImN1c3RvbSJdLAogICAgImRpc2FibGVkX2RvbWFpbnMiOiBbXSwKICAgICJjdXN0b21fZW50cmll
cyI6IFtdLAp9CkRJUkVDVF9SVUxFX1BSRVNFVFM6IGRpY3Rbc3RyLCBkaWN0W3N0ciwgb2JqZWN0
XV0gPSB7CiAgICAiY25fcGFwZXJzIjogewogICAgICAgICJpZCI6ICJjbl9wYXBlcnMiLAogICAg
ICAgICJuYW1lIjogIuS4reaWh+iuuuaWh+W6kyIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAg
ICAgICAgIHsiZG9tYWluIjogImNua2kubmV0IiwgImxhYmVsIjogIuS4reWbveefpee9kSJ9LAog
ICAgICAgICAgICB7ImRvbWFpbiI6ICJ3YW5mYW5nZGF0YS5jb20uY24iLCAibGFiZWwiOiAi5LiH
5pa55pWw5o2uIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImNxdmlwLmNvbSIsICJsYWJlbCI6
ICLnu7Tmma7mnJ/liIoifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiY2hhb3hpbmcuY29tIiwg
ImxhYmVsIjogIui2heaYn+WPkeeOsCJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJkdXhpdS5j
b20iLCAibGFiZWwiOiAi6K+756eA5a2m5pyvIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm5z
dGwuZ292LmNuIiwgImxhYmVsIjogIuWbveWutuenkeaKgOWbvuS5puaWh+eMruS4reW/gyJ9LAog
ICAgICAgIF0sCiAgICB9LAogICAgImVuX3BhcGVycyI6IHsKICAgICAgICAiaWQiOiAiZW5fcGFw
ZXJzIiwKICAgICAgICAibmFtZSI6ICLoi7HmloforrrmloflupMiLAogICAgICAgICJkb21haW5z
IjogWwogICAgICAgICAgICB7ImRvbWFpbiI6ICJpZWVlLm9yZyIsICJsYWJlbCI6ICJJRUVFIFhw
bG9yZSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJzY2llbmNlZGlyZWN0LmNvbSIsICJsYWJl
bCI6ICJTY2llbmNlRGlyZWN0In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImVsc2V2aWVyLmNv
bSIsICJsYWJlbCI6ICJFbHNldmllciJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJzcHJpbmdl
ci5jb20iLCAibGFiZWwiOiAiU3ByaW5nZXIifSwKICAgICAgICAgICAgeyJkb21haW4iOiAic3By
aW5nZXJsaW5rLmNvbSIsICJsYWJlbCI6ICJTcHJpbmdlckxpbmsifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAid2Vib2ZzY2llbmNlLmNvbSIsICJsYWJlbCI6ICJXZWIgb2YgU2NpZW5jZSJ9LAog
ICAgICAgICAgICB7ImRvbWFpbiI6ICJjbGFyaXZhdGUuY29tIiwgImxhYmVsIjogIkNsYXJpdmF0
ZSDnp5Hnnb/llK/lrokifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiYWNtLm9yZyIsICJsYWJl
bCI6ICJBQ00gRGlnaXRhbCBMaWJyYXJ5In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm5hdHVy
ZS5jb20iLCAibGFiZWwiOiAiTmF0dXJlIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIndpbGV5
LmNvbSIsICJsYWJlbCI6ICJXaWxleSJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJ0YW5kZm9u
bGluZS5jb20iLCAibGFiZWwiOiAiVGF5bG9yICYgRnJhbmNpcyJ9LAogICAgICAgICAgICB7ImRv
bWFpbiI6ICJtZHBpLmNvbSIsICJsYWJlbCI6ICJNRFBJIn0sCiAgICAgICAgICAgIHsiZG9tYWlu
IjogImFjcy5vcmciLCAibGFiZWwiOiAiQUNTIOe+juWbveWMluWtpuS8miJ9LAogICAgICAgICAg
ICB7ImRvbWFpbiI6ICJhcHMub3JnIiwgImxhYmVsIjogIkFQUyDnvo7lm73niannkIblrabkvJoi
fSwKICAgICAgICAgICAgeyJkb21haW4iOiAiaW9wLm9yZyIsICJsYWJlbCI6ICJJT1Ag6Iux5Zu9
54mp55CG5a2m5LyaIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm94Zm9yZGpvdXJuYWxzLm9y
ZyIsICJsYWJlbCI6ICJPeGZvcmQgSm91cm5hbHMifSwKICAgICAgICAgICAgeyJkb21haW4iOiAi
b3VwLmNvbSIsICJsYWJlbCI6ICLniZvmtKXlpKflrablh7rniYjnpL4gT1VQIn0sCiAgICAgICAg
ICAgIHsiZG9tYWluIjogImNhbWJyaWRnZS5vcmciLCAibGFiZWwiOiAi5YmR5qGl5aSn5a2m5Ye6
54mI56S+In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInNhZ2VwdWIuY29tIiwgImxhYmVsIjog
IlNBR0UgUHVibGljYXRpb25zIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInNjaWVuY2VkaXJl
Y3Rhc3NldHMuY29tIiwgImxhYmVsIjogIlNjaWVuY2VEaXJlY3Qg6Z2Z5oCB6LWE5rqQIn0sCiAg
ICAgICAgXSwKICAgIH0sCiAgICAiY2FtcHVzX2NvbW1vbiI6IHsKICAgICAgICAiaWQiOiAiY2Ft
cHVzX2NvbW1vbiIsCiAgICAgICAgIm5hbWUiOiAi5pWZ6IKy572RIGVkdS5jbiIsCiAgICAgICAg
ImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImVkdS5jbiIsICJsYWJlbCI6ICLl
hajlm73pq5jmoKHlj4rnp5HnoJTpmaLmiYDln5/lkI0ifSwKICAgICAgICBdLAogICAgfSwKICAg
ICJjdXN0b20iOiB7CiAgICAgICAgImlkIjogImN1c3RvbSIsCiAgICAgICAgIm5hbWUiOiAi6Ieq
5a6a5LmJ55u06L+e572R56uZIiwKICAgICAgICAiZG9tYWlucyI6IFtdLAogICAgfSwKICAgICJk
aXJlY3RfaXBzIjogewogICAgICAgICJpZCI6ICJkaXJlY3RfaXBzIiwKICAgICAgICAibmFtZSI6
ICJJUOebtOi/niIsCiAgICAgICAgImRvbWFpbnMiOiBbXSwKICAgIH0sCiAgICAiY25faXB2NiI6
IHsKICAgICAgICAiaWQiOiAiY25faXB2NiIsCiAgICAgICAgIm5hbWUiOiAi5Zu95YaFSVB2Nueb
tOi/niIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsiZG9tYWluIjogImJpbGl2
aWRlby5jb20iLCAibGFiZWwiOiAiQuermeinhumikUNETiJ9LAogICAgICAgICAgICB7ImRvbWFp
biI6ICJoZHNsYi5jb20iLCAibGFiZWwiOiAiQuermeWbvueJh+S4jumdmeaAgUNETiJ9LAogICAg
ICAgICAgICB7ImRvbWFpbiI6ICJ6aGlodS5jb20iLCAibGFiZWwiOiAi55+l5LmOIn0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogInpoaW1nLmNvbSIsICJsYWJlbCI6ICLnn6XkuY7lm77niYdDRE4i
fSwKICAgICAgICAgICAgeyJkb21haW4iOiAidGFvYmFvLmNvbSIsICJsYWJlbCI6ICLmt5jlrp0i
fSwKICAgICAgICAgICAgeyJkb21haW4iOiAidG1hbGwuY29tIiwgImxhYmVsIjogIuWkqeeMqyJ9
LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJhbGljZG4uY29tIiwgImxhYmVsIjogIumYv+mHjENE
TiJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJqZC5jb20iLCAibGFiZWwiOiAi5Lqs5LicIn0s
CiAgICAgICAgICAgIHsiZG9tYWluIjogIjM2MGJ1eWltZy5jb20iLCAibGFiZWwiOiAi5Lqs5Lic
5Zu+54mHQ0ROIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIndlaWJvLmNvbSIsICJsYWJlbCI6
ICLlvq7ljZoifSwKICAgICAgICAgICAgeyJkb21haW4iOiAic2luYWltZy5jbiIsICJsYWJlbCI6
ICLlvq7ljZrlm77luopDRE4ifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiMTYzLmNvbSIsICJs
YWJlbCI6ICLnvZHmmJMgLyDnvZHmmJPkupHpn7PkuZAifSwKICAgICAgICAgICAgeyJkb21haW4i
OiAiMTI2Lm5ldCIsICJsYWJlbCI6ICLnvZHmmJPpnZnmgIFDRE4ifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAiZG91eWluLmNvbSIsICJsYWJlbCI6ICLmipbpn7MifSwKICAgICAgICAgICAgeyJk
b21haW4iOiAieGlhb2hvbmdzaHUuY29tIiwgImxhYmVsIjogIuWwj+e6ouS5piJ9LAogICAgICAg
ICAgICB7ImRvbWFpbiI6ICJpcWl5aS5jb20iLCAibGFiZWwiOiAi54ix5aWH6Im6In0sCiAgICAg
ICAgICAgIHsiZG9tYWluIjogInlvdWt1LmNvbSIsICJsYWJlbCI6ICLkvJjphbcifSwKICAgICAg
ICAgICAgeyJkb21haW4iOiAiYnlyLnB0IiwgImxhYmVsIjogIuWMl+mCruS6ulBUIn0sCiAgICAg
ICAgXSwKICAgIH0sCn0KTkVVX0NBTVBVU19CVUlMVElOX1JVTEVTOiB0dXBsZVtzdHIsIC4uLl0g
PSAoCiAgICAiUFJPQ0VTUy1OQU1FLHRhaWxzY2FsZWQuZXhlLERJUkVDVCIsCiAgICAiSVAtQ0lE
UiwyMDIuMTE4LjAuMC8xOSxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAiSVAtQ0lEUiwyMDIuMTk5
LjAuMC8yMCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAiSVAtQ0lEUiwyMTAuMzAuMTkyLjAvMjAs
RElSRUNULG5vLXJlc29sdmUiLAogICAgIklQLUNJRFIsMjE5LjIxNi42NC4wLzE4LERJUkVDVCxu
by1yZXNvbHZlIiwKICAgICJJUC1DSURSLDU4LjE1NC4xNjAuMC8xOSxESVJFQ1Qsbm8tcmVzb2x2
ZSIsCiAgICAiSVAtQ0lEUiw1OC4xNTQuMTkyLjAvMTgsRElSRUNULG5vLXJlc29sdmUiLAogICAg
IklQLUNJRFIsMTE4LjIwMi4wLjAvMTksRElSRUNULG5vLXJlc29sdmUiLAogICAgIklQLUNJRFIs
MTE4LjIwMi4zMi4wLzIwLERJUkVDVCxuby1yZXNvbHZlIiwKKQpNVUxUSV9QQVJUX1BVQkxJQ19T
VUZGSVhFUyA9IGZyb3plbnNldCh7CiAgICAiZWR1LmNuIiwgImdvdi5jbiIsICJjb20uY24iLCAi
bmV0LmNuIiwgIm9yZy5jbiIsICJhYy5jbiIsICJtaWwuY24iLAogICAgImNvLnVrIiwgImFjLnVr
IiwgIm9yZy51ayIsICJnb3YudWsiLAogICAgImNvLmpwIiwgImFjLmpwIiwgIm5lLmpwIiwgIm9y
LmpwIiwgImdvLmpwIiwKICAgICJjb20uaGsiLCAiZWR1LmhrIiwgImdvdi5oayIsICJvcmcuaGsi
LAogICAgImNvbS50dyIsICJlZHUudHciLCAiZ292LnR3IiwgIm9yZy50dyIsCiAgICAiY29tLmF1
IiwgImVkdS5hdSIsICJnb3YuYXUiLAogICAgImNvbS5zZyIsICJlZHUuc2ciLAogICAgImNvLmty
IiwgImFjLmtyIiwKfSkKRE9NQUlOX0xBQkVMX1JFID0gcmUuY29tcGlsZShyIl5bYS16MC05XSg/
OlthLXowLTktXXswLDYxfVthLXowLTldKT8kIikKU1RBQ0tfV0lORE9XX1NFQ09ORFMgPSA2MC4w
CkRBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTID0gMzUKIyB1c2VyIGlkIC0+IGNvbWJpbmVkIHVw
bG9hZCtkb3dubG9hZCBieXRlcyBhdCB0aGUgcHJldmlvdXMgYWRtaW4gcG9sbApfc3BlZWRfc2Ft
cGxlOiB0dXBsZVtmbG9hdCwgZGljdFtpbnQsIGludF1dIHwgTm9uZSA9IE5vbmUKIyAoaWRsZV90
aWNrcywgdG90YWxfdGlja3MpIGZyb20gL3Byb2Mvc3RhdApfY3B1X3NhbXBsZTogdHVwbGVbaW50
LCBpbnRdIHwgTm9uZSA9IE5vbmUKIyBQZXItZmFtaWx5IGJ5dGUgdG90YWxzIGNhcHR1cmVkIGR1
cmluZyB0aGUgbGF0ZXN0IHJlYWRfY291bnRlcnMoKSBjYWxsCl9sYXN0X2ZhbWlseV9jb3VudGVy
czogZGljdFtpbnQsIGRpY3Rbc3RyLCBpbnRdXSA9IHt9CiMgNjAtc2Vjb25kIHNsaWRpbmcgd2lu
ZG93IHN0YXRlIGZvciByZWFsLXRpbWUgYWNjZXNzX3N0YWNrIHRyYWNraW5nCl9zdGFja19wcmV2
X2NvdW50ZXJzOiBkaWN0W2ludCwgZGljdFtzdHIsIGludF1dID0ge30KX3N0YWNrX3dpbmRvdzog
ZGljdFtpbnQsIGxpc3RbdHVwbGVbZmxvYXQsIGludCwgaW50XV1dID0ge30KX2xhc3RfYWNjZXNz
X3N0YWNrOiBkaWN0W2ludCwgc3RyXSA9IHt9CgoKY2xhc3MgTWFuYWdlckVycm9yKFJ1bnRpbWVF
cnJvcik6CiAgICBwYXNzCgoKY2xhc3MgV2ViUmVxdWVzdEVycm9yKE1hbmFnZXJFcnJvcik6CiAg
ICBkZWYgX19pbml0X18oc2VsZiwgc3RhdHVzOiBpbnQsIG1lc3NhZ2U6IHN0cik6CiAgICAgICAg
c3VwZXIoKS5fX2luaXRfXyhtZXNzYWdlKQogICAgICAgIHNlbGYuc3RhdHVzID0gc3RhdHVzCgoK
ZGVmIG5vd19pc28oKSAtPiBzdHI6CiAgICByZXR1cm4gZHQuZGF0ZXRpbWUubm93KGR0LnRpbWV6
b25lLnV0YykucmVwbGFjZShtaWNyb3NlY29uZD0wKS5pc29mb3JtYXQoKQoKCmRlZiBydW4oY21k
OiBsaXN0W3N0cl0sICosIGNoZWNrOiBib29sID0gVHJ1ZSwgY2FwdHVyZTogYm9vbCA9IEZhbHNl
KSAtPiBzdWJwcm9jZXNzLkNvbXBsZXRlZFByb2Nlc3Nbc3RyXToKICAgIGlmIERSWV9SVU46CiAg
ICAgICAgcmV0dXJuIHN1YnByb2Nlc3MuQ29tcGxldGVkUHJvY2VzcyhjbWQsIDAsICIiLCAiIikK
ICAgIHJldHVybiBzdWJwcm9jZXNzLnJ1bigKICAgICAgICBjbWQsCiAgICAgICAgY2hlY2s9Y2hl
Y2ssCiAgICAgICAgdGV4dD1UcnVlLAogICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUgaWYg
Y2FwdHVyZSBlbHNlIHN1YnByb2Nlc3MuREVWTlVMTCwKICAgICAgICBzdGRlcnI9c3VicHJvY2Vz
cy5QSVBFIGlmIGNhcHR1cmUgZWxzZSBzdWJwcm9jZXNzLkRFVk5VTEwsCiAgICApCgoKZGVmIGNv
bW1hbmRfZXhpc3RzKG5hbWU6IHN0cikgLT4gYm9vbDoKICAgIHJldHVybiBzaHV0aWwud2hpY2go
bmFtZSkgaXMgbm90IE5vbmUKCgpkZWYgY29ubmVjdCgpIC0+IHNxbGl0ZTMuQ29ubmVjdGlvbjoK
ICAgIFdPUktfRElSLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNo
bW9kKFdPUktfRElSLCAwbzc1NSkKICAgIGNvbm4gPSBzcWxpdGUzLmNvbm5lY3QoREJfUEFUSCwg
dGltZW91dD0zMCkKICAgIGNvbm4ucm93X2ZhY3RvcnkgPSBzcWxpdGUzLlJvdwogICAgY29ubi5l
eGVjdXRlKCJQUkFHTUEgam91cm5hbF9tb2RlPVdBTCIpCiAgICBjb25uLmV4ZWN1dGUoIlBSQUdN
QSBmb3JlaWduX2tleXM9T04iKQogICAgY29ubi5leGVjdXRlc2NyaXB0KAogICAgICAgICIiIgog
ICAgICAgIENSRUFURSBUQUJMRSBJRiBOT1QgRVhJU1RTIHVzZXJzICgKICAgICAgICAgICAgaWQg
SU5URUdFUiBQUklNQVJZIEtFWSBBVVRPSU5DUkVNRU5ULAogICAgICAgICAgICB1c2VybmFtZSBU
RVhUIE5PVCBOVUxMIFVOSVFVRSwKICAgICAgICAgICAgaXNfYWRtaW4gSU5URUdFUiBOT1QgTlVM
TCBERUZBVUxUIDAgQ0hFQ0sgKGlzX2FkbWluIElOICgwLCAxKSksCiAgICAgICAgICAgIHRva2Vu
IFRFWFQgTk9UIE5VTEwgVU5JUVVFLAogICAgICAgICAgICBwYXNzd29yZCBURVhUIE5PVCBOVUxM
LAogICAgICAgICAgICBwb3J0IElOVEVHRVIgTk9UIE5VTEwgVU5JUVVFLAogICAgICAgICAgICBx
dW90YV9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAocXVvdGFfYnl0ZXMg
Pj0gMCksCiAgICAgICAgICAgIHVwbG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQg
MCBDSEVDSyAodXBsb2FkX2J5dGVzID49IDApLAogICAgICAgICAgICBkb3dubG9hZF9ieXRlcyBJ
TlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAoZG93bmxvYWRfYnl0ZXMgPj0gMCksCiAg
ICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXIgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAs
CiAgICAgICAgICAgIGxhc3RfZG93bmxvYWRfY291bnRlciBJTlRFR0VSIE5PVCBOVUxMIERFRkFV
TFQgMCwKICAgICAgICAgICAgZW5hYmxlZCBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMSBDSEVD
SyAoZW5hYmxlZCBJTiAoMCwgMSkpLAogICAgICAgICAgICBkaXNhYmxlZF9yZWFzb24gVEVYVCBO
T1QgTlVMTCBERUZBVUxUICcnLAogICAgICAgICAgICBub3RlIFRFWFQgTk9UIE5VTEwgREVGQVVM
VCAnJywKICAgICAgICAgICAgZXhwaXJlc19hdCBURVhUIE5PVCBOVUxMIERFRkFVTFQgJycsCiAg
ICAgICAgICAgIHN1Yl9tb2RlIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnY2FtcHVzJyBDSEVDSyAo
c3ViX21vZGUgSU4gKCdjYW1wdXMnLCAnbm9ybWFsJykpLAogICAgICAgICAgICBkaXJlY3RfcnVs
ZV9ncm91cHMgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdbImNuX3BhcGVycyIsImVuX3BhcGVycyIs
ImNhbXB1c19jb21tb24iLCJjdXN0b20iLCJkaXJlY3RfaXBzIiwiY25faXB2NiJdJywKICAgICAg
ICAgICAgYXNzaWduZWRfaXBzIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnW10nLAogICAgICAgICAg
ICBkb3duX21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25fbWJwcyA+
PSAwKSwKICAgICAgICAgICAgdXBfbWJwcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVD
SyAodXBfbWJwcyA+PSAwKSwKICAgICAgICAgICAgcHJpb3JpdHkgVEVYVCBOT1QgTlVMTCBERUZB
VUxUICdzdGFuZGFyZCcgQ0hFQ0sgKHByaW9yaXR5IElOICgnYWRtaW4nLCAndmlwJywgJ3N0YW5k
YXJkJykpLAogICAgICAgICAgICBjcmVhdGVkX2F0IFRFWFQgTk9UIE5VTEwsCiAgICAgICAgICAg
IHVwZGF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAgICAgICAgQ1JFQVRFIFRBQkxF
IElGIE5PVCBFWElTVFMgbWV0YSAoCiAgICAgICAgICAgIGtleSBURVhUIFBSSU1BUlkgS0VZLAog
ICAgICAgICAgICB2YWx1ZSBURVhUIE5PVCBOVUxMCiAgICAgICAgKTsKICAgICAgICBDUkVBVEUg
VEFCTEUgSUYgTk9UIEVYSVNUUyBkYWlseV91c2FnZSAoCiAgICAgICAgICAgIGRheSBURVhUIE5P
VCBOVUxMLAogICAgICAgICAgICB1c2VyX2lkIElOVEVHRVIgTk9UIE5VTEwsCiAgICAgICAgICAg
IHVwbG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodXBsb2FkX2J5
dGVzID49IDApLAogICAgICAgICAgICBkb3dubG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERF
RkFVTFQgMCBDSEVDSyAoZG93bmxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIFBSSU1BUlkg
S0VZIChkYXksIHVzZXJfaWQpCiAgICAgICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUgSUYgTk9U
IEVYSVNUUyBhZG1pbl9sb2dpbl90b2tlbnMgKAogICAgICAgICAgICB0b2tlbiBURVhUIFBSSU1B
UlkgS0VZLAogICAgICAgICAgICBleHBpcmVzX2F0IElOVEVHRVIgTk9UIE5VTEwsCiAgICAgICAg
ICAgIGNyZWF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7CiAgICAgICAgQ1JFQVRFIFRB
QkxFIElGIE5PVCBFWElTVFMgYWRtaW5fc2Vzc2lvbnMgKAogICAgICAgICAgICBzZXNzaW9uX2lk
IFRFWFQgUFJJTUFSWSBLRVksCiAgICAgICAgICAgIGV4cGlyZXNfYXQgSU5URUdFUiBOT1QgTlVM
TCwKICAgICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBOVUxMCiAgICAgICAgKTsKICAgICAg
ICAiIiIKICAgICkKICAgIGNvbHVtbnMgPSB7cm93WzFdIGZvciByb3cgaW4gY29ubi5leGVjdXRl
KCJQUkFHTUEgdGFibGVfaW5mbyh1c2VycykiKX0KICAgIGlmICJ0dWljX3BvcnQiIG5vdCBpbiBj
b2x1bW5zOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVz
ZXJzIEFERCBDT0xVTU4gdHVpY19wb3J0IElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNL
ICh0dWljX3BvcnQgPj0gMCkiCiAgICAgICAgKQogICAgaWYgImRpc2FibGVkX3JlYXNvbiIgbm90
IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFC
TEUgdXNlcnMgQUREIENPTFVNTiBkaXNhYmxlZF9yZWFzb24gVEVYVCBOT1QgTlVMTCBERUZBVUxU
ICcnIgogICAgICAgICkKICAgIGlmICJub3RlIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25u
LmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIG5vdGUg
VEVYVCBOT1QgTlVMTCBERUZBVUxUICcnIgogICAgICAgICkKICAgIGlmICJleHBpcmVzX2F0IiBu
b3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBU
QUJMRSB1c2VycyBBREQgQ09MVU1OIGV4cGlyZXNfYXQgVEVYVCBOT1QgTlVMTCBERUZBVUxUICcn
IgogICAgICAgICkKICAgIGlmICJzdWJfbW9kZSIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBzdWJf
bW9kZSBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ2NhbXB1cycgIgogICAgICAgICAgICAiQ0hFQ0sg
KHN1Yl9tb2RlIElOICgnY2FtcHVzJywgJ25vcm1hbCcpKSIKICAgICAgICApCiAgICBpZiAiZGly
ZWN0X3J1bGVfZ3JvdXBzIiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAg
ICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIGRpcmVjdF9ydWxlX2dyb3Vw
cyBURVhUIE5PVCBOVUxMICIKICAgICAgICAgICAgZiJERUZBVUxUICd7REVGQVVMVF9VU0VSX0RJ
UkVDVF9SVUxFX0dST1VQU19KU09OfSciCiAgICAgICAgKQogICAgICAgIGlmICJkaXJlY3RfcnVs
ZXNfZW5hYmxlZCIgaW4gY29sdW1uczoKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAg
ICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZGlyZWN0X3J1bGVfZ3JvdXBzPSdbXScgV0hFUkUg
ZGlyZWN0X3J1bGVzX2VuYWJsZWQ9MCIKICAgICAgICAgICAgKQogICAgaWYgImFzc2lnbmVkX2lw
cyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxU
RVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBhc3NpZ25lZF9pcHMgVEVYVCBOT1QgTlVMTCBERUZB
VUxUICdbXSciCiAgICAgICAgKQogICAgaWYgImRvd25fbWJwcyIgbm90IGluIGNvbHVtbnM6CiAg
ICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENP
TFVNTiBkb3duX21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25fbWJw
cyA+PSAwKSIKICAgICAgICApCiAgICBpZiAidXBfbWJwcyIgbm90IGluIGNvbHVtbnM6CiAgICAg
ICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVN
TiB1cF9tYnBzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLICh1cF9tYnBzID49IDAp
IgogICAgICAgICkKICAgIGlmICJwcmlvcml0eSIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBwcmlv
cml0eSBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ3N0YW5kYXJkJyAiCiAgICAgICAgICAgICJDSEVD
SyAocHJpb3JpdHkgSU4gKCdhZG1pbicsICd2aXAnLCAnc3RhbmRhcmQnKSkiCiAgICAgICAgKQog
ICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgcHJpb3Jp
dHk9J2FkbWluJywgZG93bl9tYnBzPTAsIHVwX21icHM9MCwgYXNzaWduZWRfaXBzPSdbXScgV0hF
UkUgaXNfYWRtaW49MSIKICAgICAgICApCiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAg
ICAiVVBEQVRFIHVzZXJzIFNFVCBwcmlvcml0eT0nc3RhbmRhcmQnIFdIRVJFIGlzX2FkbWluPTAi
CiAgICAgICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJDUkVBVEUgVU5JUVVFIElOREVY
IElGIE5PVCBFWElTVFMgaWR4X3VzZXJzX3R1aWNfcG9ydCAiCiAgICAgICAgIk9OIHVzZXJzKHR1
aWNfcG9ydCkgV0hFUkUgdHVpY19wb3J0ID4gMCIKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPyki
LAogICAgICAgIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cihERUZBVUxUX1NFUlZFUl9NT05U
SExZX1FVT1RBKSksCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJ
R05PUkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoQklMTElO
R19SRVNFVF9EQVlfTUVUQV9LRVksIHN0cihERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZKSksCiAg
ICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRh
KGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoQVVUT19ESVNBQkxFX01FVEFfS0VZ
LCAiMCIpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JF
IElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFPU19FTkFCTEVE
X01FVEFfS0VZLCAiMSIpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQg
T1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFP
U19UT1RBTF9NQlBTX01FVEFfS0VZLCBzdHIoREVGQVVMVF9RT1NfVE9UQUxfTUJQUykpLAogICAg
KQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShr
ZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFPU19QUk9GSUxFX01FVEFfS0VZLCBE
RUZBVUxUX1FPU19QUk9GSUxFKSwKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5T
RVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAg
IChOSUdIVF9GUkVFX0VOQUJMRURfTUVUQV9LRVksICIwIiksCiAgICApCiAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVT
ICg/LD8pIiwKICAgICAgICAoTklHSFRfRlJFRV9TVEFSVF9NRVRBX0tFWSwgREVGQVVMVF9OSUdI
VF9GUkVFX1NUQVJUKSwKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9S
IElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAgIChOSUdI
VF9GUkVFX0VORF9NRVRBX0tFWSwgREVGQVVMVF9OSUdIVF9GUkVFX0VORCksCiAgICApCiAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2YWx1
ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoCiAgICAgICAgICAgIERJUkVDVF9SVUxFU19NRVRB
X0tFWSwKICAgICAgICAgICAganNvbi5kdW1wcyhERUZBVUxUX0dMT0JBTF9ESVJFQ1RfUlVMRVMs
IGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwKICAgICAgICApLAog
ICAgKQogICAgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgMSBGUk9NIG1ldGEgV0hFUkUga2V5PSdk
aXJlY3RfaXBzX2dyb3VwX21pZ3JhdGVkJyIpLmZldGNob25lKCkgaXMgTm9uZToKICAgICAgICBs
ZWdhY3lfYWxsID0geyJjbl9wYXBlcnMiLCAiZW5fcGFwZXJzIiwgImNhbXB1c19jb21tb24iLCAi
Y3VzdG9tIn0KICAgICAgICBmb3IgdXJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBpZCwgZGly
ZWN0X3J1bGVfZ3JvdXBzIEZST00gdXNlcnMiKS5mZXRjaGFsbCgpOgogICAgICAgICAgICBjdXJf
Z3JvdXBzID0gcGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHModXJvd1siZGlyZWN0X3J1bGVf
Z3JvdXBzIl0pCiAgICAgICAgICAgIGlmIGxlZ2FjeV9hbGwuaXNzdWJzZXQoc2V0KGN1cl9ncm91
cHMpKSBhbmQgRElSRUNUX0lQX0dST1VQX0lEIG5vdCBpbiBjdXJfZ3JvdXBzOgogICAgICAgICAg
ICAgICAgY3VyX2dyb3Vwcy5hcHBlbmQoRElSRUNUX0lQX0dST1VQX0lEKQogICAgICAgICAgICAg
ICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRp
cmVjdF9ydWxlX2dyb3Vwcz0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAgIChqc29u
LmR1bXBzKGN1cl9ncm91cHMsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSksIHVyb3dbImlkIl0pLAog
ICAgICAgICAgICAgICAgKQogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIklOU0VS
VCBPUiBSRVBMQUNFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoJ2RpcmVjdF9pcHNfZ3Jv
dXBfbWlncmF0ZWQnLCcxJykiCiAgICAgICAgKQogICAgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1Qg
MSBGUk9NIG1ldGEgV0hFUkUga2V5PSdjbl9pcHY2X2dyb3VwX21pZ3JhdGVkJyIpLmZldGNob25l
KCkgaXMgTm9uZToKICAgICAgICBsZWdhY3lfYmFzZSA9IHsiY25fcGFwZXJzIiwgImVuX3BhcGVy
cyIsICJjYW1wdXNfY29tbW9uIiwgImN1c3RvbSJ9CiAgICAgICAgZm9yIHVyb3cgaW4gY29ubi5l
eGVjdXRlKCJTRUxFQ1QgaWQsIGRpcmVjdF9ydWxlX2dyb3VwcyBGUk9NIHVzZXJzIikuZmV0Y2hh
bGwoKToKICAgICAgICAgICAgY3VyX2dyb3VwcyA9IHBhcnNlX3VzZXJfZGlyZWN0X3J1bGVfZ3Jv
dXBzKHVyb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdKQogICAgICAgICAgICBpZiBsZWdhY3lfYmFz
ZS5pc3N1YnNldChzZXQoY3VyX2dyb3VwcykpIGFuZCBESVJFQ1RfQ05fSVBWNl9HUk9VUF9JRCBu
b3QgaW4gY3VyX2dyb3VwczoKICAgICAgICAgICAgICAgIGN1cl9ncm91cHMuYXBwZW5kKERJUkVD
VF9DTl9JUFY2X0dST1VQX0lEKQogICAgICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAg
ICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0/IFdIRVJF
IGlkPT8iLAogICAgICAgICAgICAgICAgICAgIChqc29uLmR1bXBzKGN1cl9ncm91cHMsIHNlcGFy
YXRvcnM9KCIsIiwgIjoiKSksIHVyb3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIklOU0VSVCBPUiBSRVBMQUNFIElOVE8gbWV0YShr
ZXksdmFsdWUpIFZBTFVFUyAoJ2NuX2lwdjZfZ3JvdXBfbWlncmF0ZWQnLCcxJykiCiAgICAgICAg
KQogICAgY3ljbGVfaWQgPSBjdXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubikKICAgIGV4aXN0aW5n
X2N5Y2xlID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdI
RVJFIGtleT0/IiwgKFRSQUZGSUNfTU9OVEhfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAg
ICBpZiBleGlzdGluZ19jeWNsZSBpcyBOb25lOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAg
ICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAg
ICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgY3ljbGVfaWQpLAogICAgICAgICkKICAgIGVs
aWYgTEVHQUNZX01PTlRIX1JFLmZ1bGxtYXRjaChleGlzdGluZ19jeWNsZVsidmFsdWUiXSk6CiAg
ICAgICAgIyBTbW9vdGggbWlncmF0aW9uIGZyb20gbGVnYWN5IFlZWVktTU0gdG8gWVlZWS1NTS1E
RCB3aXRob3V0IHplcm9pbmcgdXNhZ2UuCiAgICAgICAgaWYgZXhpc3RpbmdfY3ljbGVbInZhbHVl
Il0gaW4ge25vd19jbigpLnN0cmZ0aW1lKCIlWS0lbSIpLCBjeWNsZV9pZFs6N119OgogICAgICAg
ICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRFIG1ldGEgU0VUIHZhbHVl
PT8gV0hFUkUga2V5PT8iLAogICAgICAgICAgICAgICAgKGN5Y2xlX2lkLCBUUkFGRklDX01PTlRI
X01FVEFfS0VZKSwKICAgICAgICAgICAgKQogICAgY29ubi5jb21taXQoKQogICAgdHJ5OgogICAg
ICAgIG9zLmNobW9kKERCX1BBVEgsIDBvNjAwKQogICAgZXhjZXB0IEZpbGVOb3RGb3VuZEVycm9y
OgogICAgICAgIHBhc3MKICAgIHJldHVybiBjb25uCgoKZGVmIGNvbm5lY3RfcmVhZG9ubHkoKSAt
PiBzcWxpdGUzLkNvbm5lY3Rpb246CiAgICAiIiJPcGVuIFNRTGl0ZSBpbiByZWFkLW9ubHkgbW9k
ZSAoV0FMLXNhZmUsIG5ldmVyIGFjcXVpcmVzIGEgd3JpdGUgbG9jaykuIiIiCiAgICBpZiBub3Qg
REJfUEFUSC5leGlzdHMoKToKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNTAzLCAi5pWw
5o2u5bqT5bCa5pyq5Yid5aeL5YyW44CCIikKICAgIGNvbm4gPSBzcWxpdGUzLmNvbm5lY3QoZiJ7
REJfUEFUSC5yZXNvbHZlKCkuYXNfdXJpKCl9P21vZGU9cm8iLCB1cmk9VHJ1ZSwgdGltZW91dD0x
MCkKICAgIGNvbm4ucm93X2ZhY3RvcnkgPSBzcWxpdGUzLlJvdwogICAgcmV0dXJuIGNvbm4KCgpA
Y29udGV4dGxpYi5jb250ZXh0bWFuYWdlcgpkZWYgcHJvY2Vzc19sb2NrKCk6CiAgICBXT1JLX0RJ
Ui5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBsb2NrX3BhdGggPSBXT1JL
X0RJUiAvICJzYi11c2VyLmxvY2siCiAgICB3aXRoIGxvY2tfcGF0aC5vcGVuKCJhKyIsIGVuY29k
aW5nPSJ1dGYtOCIpIGFzIGxvY2tfZmlsZToKICAgICAgICBvcy5jaG1vZChsb2NrX3BhdGgsIDBv
NjAwKQogICAgICAgIGlmIGZjbnRsIGlzIG5vdCBOb25lOgogICAgICAgICAgICBmY250bC5mbG9j
ayhsb2NrX2ZpbGUuZmlsZW5vKCksIGZjbnRsLkxPQ0tfRVgpCiAgICAgICAgeWllbGQKCgpkZWYg
cGFyc2VfcXVvdGFfZ2IodmFsdWU6IHN0cikgLT4gaW50OgogICAgdHJ5OgogICAgICAgIGFtb3Vu
dCA9IGRlY2ltYWwuRGVjaW1hbCh2YWx1ZSkKICAgIGV4Y2VwdCBkZWNpbWFsLkludmFsaWRPcGVy
YXRpb24gYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5rWB6YeP6aKd5bqm5b+F
6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC77ybMCDooajnpLrkuI3pmZDph4/jgIIiKSBmcm9t
IGV4YwogICAgaWYgbm90IGFtb3VudC5pc19maW5pdGUoKToKICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoIua1gemHj+mineW6puW/hemhu+aYr+aciemZkOaVsOWtl++8jOWNleS9jeS4uiBHQu+8
mzAg6KGo56S65LiN6ZmQ6YeP44CCIikKICAgIGlmIGFtb3VudCA8IDA6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLmtYHph4/pop3luqbkuI3og73lsI/kuo4gMOOAgiIpCiAgICBxdW90YV9i
eXRlcyA9IGludChhbW91bnQgKiBHSUIpCiAgICBpZiBxdW90YV9ieXRlcyA+IDIgKiogNjMgLSAx
OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5rWB6YeP6aKd5bqm6L+H5aSn44CCIikKICAg
IHJldHVybiBxdW90YV9ieXRlcwoKCmRlZiBwYXJzZV9zZXJ2ZXJfcXVvdGFfdGIodmFsdWU6IHN0
cikgLT4gaW50OgogICAgdHJ5OgogICAgICAgIGFtb3VudCA9IGRlY2ltYWwuRGVjaW1hbCh2YWx1
ZSkKICAgIGV4Y2VwdCBkZWNpbWFsLkludmFsaWRPcGVyYXRpb24gYXMgZXhjOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP5b+F6aG75piv5pWw5a2X77yM5Y2V
5L2N5Li6IFRC44CCIikgZnJvbSBleGMKICAgIGlmIG5vdCBhbW91bnQuaXNfZmluaXRlKCkgb3Ig
YW1vdW50IDw9IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnI3liqHlmajmnIjmtYHp
h4/lv4XpobvmmK/lpKfkuo4gMCDnmoTmnInpmZDmlbDlrZfvvIzljZXkvY3kuLogVELjgIIiKQog
ICAgcXVvdGFfYnl0ZXMgPSBpbnQoYW1vdW50ICogVElCKQogICAgaWYgcXVvdGFfYnl0ZXMgPiAy
ICoqIDYzIC0gMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacjeWKoeWZqOaciOa1gemH
j+S4iumZkOi/h+Wkp+OAgiIpCiAgICByZXR1cm4gcXVvdGFfYnl0ZXMKCgpkZWYgZm10X2diKHZh
bHVlOiBpbnQpIC0+IHN0cjoKICAgIHJldHVybiBmInt2YWx1ZSAvIEdJQjouMmZ9IEdCIgoKCmRl
ZiBmbXRfdHJhZmZpYyh2YWx1ZTogaW50KSAtPiBzdHI6CiAgICBpZiB2YWx1ZSA+PSBUSUI6CiAg
ICAgICAgcmV0dXJuIGYie3ZhbHVlIC8gVElCOi4yZn0gVEIiCiAgICByZXR1cm4gZm10X2diKHZh
bHVlKQoKCmRlZiBub3dfY24oKSAtPiBkdC5kYXRldGltZToKICAgIHJldHVybiBkdC5kYXRldGlt
ZS5ub3coVFpfQ04pCgoKZGVmIHRvZGF5X2NuX3N0cigpIC0+IHN0cjoKICAgIHJldHVybiBub3df
Y24oKS5zdHJmdGltZSgiJVktJW0tJWQiKQoKCmRlZiBwYXJzZV9iaWxsaW5nX3Jlc2V0X2RheSh2
YWx1ZTogb2JqZWN0KSAtPiBpbnQ6CiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBib29sKToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemHjee9ruaXpeW/hemhu+aYryAxIOWIsCAz
MSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgaWYgaXNpbnN0YW5jZSh2YWx1ZSwgaW50KToKICAg
ICAgICBkYXkgPSB2YWx1ZQogICAgZWxpZiBpc2luc3RhbmNlKHZhbHVlLCBzdHIpIGFuZCB2YWx1
ZS5zdHJpcCgpLmlzZGlnaXQoKToKICAgICAgICBkYXkgPSBpbnQodmFsdWUuc3RyaXAoKSkKICAg
IGVsc2U6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLotKbljZXph43nva7ml6Xlv4Xpobvm
mK8gMSDliLAgMzEg5LmL6Ze055qE5pW05pWw44CCIikKICAgIGlmIG5vdCAxIDw9IGRheSA8PSAz
MToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemHjee9ruaXpeW/hemhu+aYryAx
IOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgcmV0dXJuIGRheQoKCmRlZiBwYXJzZV9u
b3RlKHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIHZhbHVlIGlzIE5vbmU6CiAgICAgICAg
cmV0dXJuICIiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKToKICAgICAgICByYWlz
ZSBNYW5hZ2VyRXJyb3IoIuWkh+azqOW/hemhu+aYr+Wtl+espuS4suOAgiIpCiAgICBjbGVhbmVk
ID0gdmFsdWUuc3RyaXAoKQogICAgaWYgbGVuKGNsZWFuZWQpID4gTUFYX05PVEVfTEVOR1RIOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuWkh+azqOmVv+W6puS4jeiDvei2hei/hyB7TUFY
X05PVEVfTEVOR1RIfSDkuKrlrZfnrKbjgIIiKQogICAgcmV0dXJuIGNsZWFuZWQKCgpkZWYgcGFy
c2VfZXhwaXJlc19hdCh2YWx1ZTogb2JqZWN0KSAtPiBzdHI6CiAgICBpZiB2YWx1ZSBpcyBOb25l
OgogICAgICAgIHJldHVybiAiIgogICAgaWYgbm90IGlzaW5zdGFuY2UodmFsdWUsIHN0cik6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6XmnJ/moLzlvI/ml6DmlYjvvIzlupTk
uLogWVlZWS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAgY2xlYW5lZCA9IHZhbHVlLnN0cmlwKCkK
ICAgIGlmIG5vdCBjbGVhbmVkOgogICAgICAgIHJldHVybiAiIgogICAgaWYgbm90IERBVEVfUkUu
ZnVsbG1hdGNoKGNsZWFuZWQpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel
5pyf5qC85byP5peg5pWI77yM5bqU5Li6IFlZWVktTU0tREQg5oiW55WZ56m644CCIikKICAgIHRy
eToKICAgICAgICBkdC5kYXRlLmZyb21pc29mb3JtYXQoY2xlYW5lZCkKICAgIGV4Y2VwdCBWYWx1
ZUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIsOacn+aXpeacn+S4
jeaYr+acieaViOeahOWFrOWOhuaXpeacn+OAgiIpIGZyb20gZXhjCiAgICByZXR1cm4gY2xlYW5l
ZAoKCmRlZiBwYXJzZV9zdWJfbW9kZSh2YWx1ZTogb2JqZWN0KSAtPiBzdHI6CiAgICBpZiBub3Qg
aXNpbnN0YW5jZSh2YWx1ZSwgc3RyKSBvciB2YWx1ZSBub3QgaW4gVkFMSURfU1VCX01PREVTOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5byP5Y+q6IO95pivIGNhbXB1cyDm
iJYgbm9ybWFs44CCIikKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBwYXJzZV9wcmlvcml0eSh2YWx1
ZTogb2JqZWN0LCAqLCBpc19hZG1pbjogYm9vbCA9IEZhbHNlKSAtPiBzdHI6CiAgICBpZiBpc19h
ZG1pbjoKICAgICAgICBpZiB2YWx1ZSBpcyBOb25lIG9yIHZhbHVlID09ICIiIG9yIHZhbHVlID09
ICJhZG1pbiI6CiAgICAgICAgICAgIHJldHVybiAiYWRtaW4iCiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLnrqHnkIblkZjkuqvmnInmnIDpq5jkvJjlhYjnuqfvvIzkuI3lj5fpmZDpgJ/jgIFJ
UCDliIbphY3jgIHliIbnuqfmiJbliLDmnJ/pmZDliLbjgIIiKQogICAgaWYgdmFsdWUgaXMgTm9u
ZSBvciB2YWx1ZSA9PSAiIjoKICAgICAgICByZXR1cm4gInN0YW5kYXJkIgogICAgaWYgbm90IGlz
aW5zdGFuY2UodmFsdWUsIHN0cikgb3IgdmFsdWUgbm90IGluIFZBTElEX05PTl9BRE1JTl9QUklP
UklUSUVTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pmu6YCa55So5oi35LyY5YWI57qn
5Y+q6IO95pivIHZpcCDmiJYgc3RhbmRhcmTjgIIiKQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIHBh
cnNlX3Fvc190b3RhbF9tYnBzKHZhbHVlOiBvYmplY3QpIC0+IGludDoKICAgIGlmIGlzaW5zdGFu
Y2UodmFsdWUsIGJvb2wpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuacjeWKoeWZqOWH
uuermeaAu+W4puWuveWfuuWHhuW/hemhu+aYryB7TUlOX1FPU19UT1RBTF9NQlBTfSDliLAge01B
WF9RT1NfVE9UQUxfTUJQU30g5LmL6Ze055qE5pW05pWw77yITWJwc++8ieOAgiIpCiAgICBpZiBp
c2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAgICAgIG1icHMgPSB2YWx1ZQogICAgZWxpZiBpc2lu
c3RhbmNlKHZhbHVlLCBmbG9hdCk6CiAgICAgICAgaWYgbm90IHZhbHVlLmlzX2ludGVnZXIoKToK
ICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a69
5Z+65YeG5b+F6aG75pivIHtNSU5fUU9TX1RPVEFMX01CUFN9IOWIsCB7TUFYX1FPU19UT1RBTF9N
QlBTfSDkuYvpl7TnmoTmlbTmlbDvvIhNYnBz77yJ44CCIikKICAgICAgICBtYnBzID0gaW50KHZh
bHVlKQogICAgZWxpZiBpc2luc3RhbmNlKHZhbHVlLCBzdHIpIGFuZCByZS5mdWxsbWF0Y2gociJc
ZCsiLCB2YWx1ZS5zdHJpcCgpKToKICAgICAgICBtYnBzID0gaW50KHZhbHVlLnN0cmlwKCkpCiAg
ICBlbHNlOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuacjeWKoeWZqOWHuuermeaAu+W4
puWuveWfuuWHhuW/hemhu+aYryB7TUlOX1FPU19UT1RBTF9NQlBTfSDliLAge01BWF9RT1NfVE9U
QUxfTUJQU30g5LmL6Ze055qE5pW05pWw77yITWJwc++8ieOAgiIpCiAgICBpZiBub3QgTUlOX1FP
U19UT1RBTF9NQlBTIDw9IG1icHMgPD0gTUFYX1FPU19UT1RBTF9NQlBTOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcihmIuacjeWKoeWZqOWHuuermeaAu+W4puWuveWfuuWHhuW/hemhu+aYryB7
TUlOX1FPU19UT1RBTF9NQlBTfSDliLAge01BWF9RT1NfVE9UQUxfTUJQU30g5LmL6Ze055qE5pW0
5pWw77yITWJwc++8ieOAgiIpCiAgICByZXR1cm4gbWJwcwoKCmRlZiBwYXJzZV9zcGVlZF9tYnBz
KHZhbHVlOiBvYmplY3QsIGxhYmVsOiBzdHIgPSAi572R6YCf5LiK6ZmQIikgLT4gaW50OgogICAg
aWYgdmFsdWUgaXMgTm9uZSBvciB2YWx1ZSA9PSAiIjoKICAgICAgICByZXR1cm4gMAogICAgaWYg
aXNpbnN0YW5jZSh2YWx1ZSwgYm9vbCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYie2xh
YmVsfeW/hemhu+aYr+mdnui0n+aVtOaVsO+8iE1icHPvvInjgIIiKQogICAgaWYgaXNpbnN0YW5j
ZSh2YWx1ZSwgaW50KToKICAgICAgICBtYnBzID0gdmFsdWUKICAgIGVsaWYgaXNpbnN0YW5jZSh2
YWx1ZSwgZmxvYXQpOgogICAgICAgIGlmIG5vdCB2YWx1ZS5pc19pbnRlZ2VyKCk6CiAgICAgICAg
ICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3lv4XpobvmmK/mlbTmlbDvvIhNYnBz77yJ
44CCIikKICAgICAgICBtYnBzID0gaW50KHZhbHVlKQogICAgZWxpZiBpc2luc3RhbmNlKHZhbHVl
LCBzdHIpOgogICAgICAgIGNsZWFuZWQgPSB2YWx1ZS5zdHJpcCgpCiAgICAgICAgaWYgbm90IGNs
ZWFuZWQ6CiAgICAgICAgICAgIHJldHVybiAwCiAgICAgICAgaWYgbm90IHJlLmZ1bGxtYXRjaChy
IlxkKyIsIGNsZWFuZWQpOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJ7bGFiZWx9
5b+F6aG75piv6Z2e6LSf5pW05pWw77yITWJwc++8ieOAgiIpCiAgICAgICAgbWJwcyA9IGludChj
bGVhbmVkKQogICAgZWxzZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiJ7bGFiZWx95b+F
6aG75piv6Z2e6LSf5pW05pWw77yITWJwc++8ieOAgiIpCiAgICBpZiBtYnBzIDwgMCBvciBtYnBz
ID4gTUFYX1NQRUVEX01CUFM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYie2xhYmVsfeiM
g+WbtOW/hemhu+WcqCAwIOWIsCB7TUFYX1NQRUVEX01CUFN9IE1icHMg5LmL6Ze044CCIikKICAg
IHJldHVybiBtYnBzCgoKZGVmIGV4dHJhY3RfcHJveHlfc2VydmVyX2lwKGxpbmU6IHN0cikgLT4g
c3RyIHwgTm9uZToKICAgIG1hdGNoID0gcmUuc2VhcmNoKHIic2VydmVyOlxzKihbXixcfV0rKSIs
IGxpbmUpCiAgICBpZiBub3QgbWF0Y2g6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHJhdyA9IG1h
dGNoLmdyb3VwKDEpLnN0cmlwKCkuc3RyaXAoIidcIiIpLnN0cmlwKCJbXSIpCiAgICB0cnk6CiAg
ICAgICAgcmV0dXJuIHN0cihpcGFkZHJlc3MuaXBfYWRkcmVzcyhyYXcpKQogICAgZXhjZXB0IFZh
bHVlRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKCgpfYXZhaWxhYmxlX2lwc19jYWNoZTogdHVw
bGVbZmxvYXQsIHN0ciwgbGlzdFtkaWN0W3N0ciwgc3RyXV1dIHwgTm9uZSA9IE5vbmUKCgpkZWYg
YXZhaWxhYmxlX3NlcnZlcl9pcHMoKSAtPiBsaXN0W2RpY3Rbc3RyLCBzdHJdXToKICAgICIiIkRp
c2NvdmVyIHB1YmxpYyBzZXJ2ZXIgSVB2NC9JUHY2IGFkZHJlc3NlcyBmcm9tIHByb3h5IHRlbXBs
YXRlIGFuZCBsaXZlIE5JQ3MuIiIiCiAgICBnbG9iYWwgX2F2YWlsYWJsZV9pcHNfY2FjaGUKICAg
IG5vd19tb25vID0gdGltZS5tb25vdG9uaWMoKQogICAgY2FjaGVfa2V5ID0gc3RyKFNVQlNDUklC
RV9ESVIpCiAgICBpZiAoCiAgICAgICAgbm90IERSWV9SVU4KICAgICAgICBhbmQgX2F2YWlsYWJs
ZV9pcHNfY2FjaGUgaXMgbm90IE5vbmUKICAgICAgICBhbmQgX2F2YWlsYWJsZV9pcHNfY2FjaGVb
MV0gPT0gY2FjaGVfa2V5CiAgICAgICAgYW5kIChub3dfbW9ubyAtIF9hdmFpbGFibGVfaXBzX2Nh
Y2hlWzBdKSA8IDEwLjAKICAgICk6CiAgICAgICAgcmV0dXJuIGNvcHkuZGVlcGNvcHkoX2F2YWls
YWJsZV9pcHNfY2FjaGVbMl0pCgogICAgc2Vlbjogc2V0W3N0cl0gPSBzZXQoKQogICAgaXRlbXM6
IGxpc3RbZGljdFtzdHIsIHN0cl1dID0gW10KCiAgICBkZWYgX2FkZChyYXdfaXA6IHN0cikgLT4g
Tm9uZToKICAgICAgICB0cnk6CiAgICAgICAgICAgIGFkZHIgPSBpcGFkZHJlc3MuaXBfYWRkcmVz
cyhyYXdfaXAuc3RyaXAoIltdICIpKQogICAgICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAg
ICAgICByZXR1cm4KICAgICAgICBpZiBhZGRyLmlzX2xvb3BiYWNrIG9yIGFkZHIuaXNfbGlua19s
b2NhbCBvciBhZGRyLmlzX211bHRpY2FzdCBvciBhZGRyLmlzX3Vuc3BlY2lmaWVkOgogICAgICAg
ICAgICByZXR1cm4KICAgICAgICBub3JtID0gc3RyKGFkZHIpCiAgICAgICAgaWYgbm9ybSBpbiBz
ZWVuOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBzZWVuLmFkZChub3JtKQogICAgICAgIGl0
ZW1zLmFwcGVuZCh7ImlwIjogbm9ybSwgImZhbWlseSI6ICJpcHY2IiBpZiBhZGRyLnZlcnNpb24g
PT0gNiBlbHNlICJpcHY0In0pCgogICAgdHJ5OgogICAgICAgIGZvciBsaW5lIGluIGJhc2VfcHJv
eHlfbGluZXMoKToKICAgICAgICAgICAgaXBfdmFsID0gZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAo
bGluZSkKICAgICAgICAgICAgaWYgaXBfdmFsOgogICAgICAgICAgICAgICAgX2FkZChpcF92YWwp
CiAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgIHBhc3MKCiAgICBpZiBub3QgRFJZX1JV
TiBhbmQgY29tbWFuZF9leGlzdHMoImlwIik6CiAgICAgICAgcmVzID0gcnVuKFsiaXAiLCAiLW8i
LCAiYWRkciIsICJzaG93IiwgInNjb3BlIiwgImdsb2JhbCJdLCBjaGVjaz1GYWxzZSwgY2FwdHVy
ZT1UcnVlKQogICAgICAgIGZvciBsaW5lIGluIHJlcy5zdGRvdXQuc3BsaXRsaW5lcygpOgogICAg
ICAgICAgICBpZiByZS5zZWFyY2gociJcYig/OnRlbnRhdGl2ZXxkYWRmYWlsZWQpXGIiLCBsaW5l
KToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIG0gPSByZS5zZWFyY2gociJc
YmluZXQ2P1xzKyhbMC05YS1mQS1GOi5dKykvXGQrIiwgbGluZSkKICAgICAgICAgICAgaWYgbm90
IG06CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
ICAgICBhZGRyID0gaXBhZGRyZXNzLmlwX2FkZHJlc3MobS5ncm91cCgxKSkKICAgICAgICAgICAg
ZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBp
ZiBhZGRyLmlzX3ByaXZhdGUgb3Igbm90IGFkZHIuaXNfZ2xvYmFsOgogICAgICAgICAgICAgICAg
Y29udGludWUKICAgICAgICAgICAgX2FkZChzdHIoYWRkcikpCgogICAgaWYgbm90IERSWV9SVU46
CiAgICAgICAgX2F2YWlsYWJsZV9pcHNfY2FjaGUgPSAobm93X21vbm8sIGNhY2hlX2tleSwgY29w
eS5kZWVwY29weShpdGVtcykpCiAgICByZXR1cm4gaXRlbXMKCgpkZWYgcGFyc2VfYXNzaWduZWRf
aXBzKHZhbHVlOiBvYmplY3QsICosIHZhbGlkYXRlX2F2YWlsYWJsZTogYm9vbCA9IEZhbHNlKSAt
PiBsaXN0W3N0cl06CiAgICBpZiB2YWx1ZSBpcyBOb25lIG9yIHZhbHVlID09ICIiOgogICAgICAg
IHJldHVybiBbXQogICAgcmF3X2xpc3Q6IG9iamVjdCA9IHZhbHVlCiAgICBpZiBpc2luc3RhbmNl
KHZhbHVlLCBzdHIpOgogICAgICAgIHRyeToKICAgICAgICAgICAgcmF3X2xpc3QgPSBqc29uLmxv
YWRzKHZhbHVlKQogICAgICAgIGV4Y2VwdCBqc29uLkpTT05EZWNvZGVFcnJvciBhcyBleGM6CiAg
ICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiYXNzaWduZWRfaXBzIOW/hemhu+aYryBJUCDl
nLDlnYDmlbDnu4TjgIIiKSBmcm9tIGV4YwogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2xpc3Qs
IGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiYXNzaWduZWRfaXBzIOW/hemhu+aY
ryBJUCDlnLDlnYDmlbDnu4TjgIIiKQogICAgbm9ybWFsaXplZDogbGlzdFtzdHJdID0gW10KICAg
IHNlZW46IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBpdGVtIGluIHJhd19saXN0OgogICAgICAg
IGlmIG5vdCBpc2luc3RhbmNlKGl0ZW0sIHN0cik6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigiYXNzaWduZWRfaXBzIOS4reeahOavj+S4gOmhuemDveW/hemhu+aYr+Wtl+espuS4suW9
ouW8j+eahCBJUCDlnLDlnYDjgIIiKQogICAgICAgIGNsZWFuZWQgPSBpdGVtLnN0cmlwKCkuc3Ry
aXAoIltdIikKICAgICAgICBpZiBub3QgY2xlYW5lZDoKICAgICAgICAgICAgY29udGludWUKICAg
ICAgICB0cnk6CiAgICAgICAgICAgIGlwX3N0ciA9IHN0cihpcGFkZHJlc3MuaXBfYWRkcmVzcyhj
bGVhbmVkKSkKICAgICAgICBleGNlcHQgVmFsdWVFcnJvciBhcyBleGM6CiAgICAgICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcihmIuaXoOaViOeahCBJUCDlnLDlnYDvvJp7aXRlbX0iKSBmcm9tIGV4
YwogICAgICAgIGlmIGlwX3N0ciBub3QgaW4gc2VlbjoKICAgICAgICAgICAgc2Vlbi5hZGQoaXBf
c3RyKQogICAgICAgICAgICBub3JtYWxpemVkLmFwcGVuZChpcF9zdHIpCiAgICBpZiB2YWxpZGF0
ZV9hdmFpbGFibGUgYW5kIG5vcm1hbGl6ZWQ6CiAgICAgICAgYXZhaWwgPSB7ZW50cnlbImlwIl0g
Zm9yIGVudHJ5IGluIGF2YWlsYWJsZV9zZXJ2ZXJfaXBzKCl9CiAgICAgICAgaWYgYXZhaWw6CiAg
ICAgICAgICAgIHVua25vd24gPSBbaXAgZm9yIGlwIGluIG5vcm1hbGl6ZWQgaWYgaXAgbm90IGlu
IGF2YWlsXQogICAgICAgICAgICBpZiB1bmtub3duOgogICAgICAgICAgICAgICAgcmFpc2UgTWFu
YWdlckVycm9yKGYi5omA6YCJIElQIOS4jeWcqOW9k+WJjeacjeWKoeWZqOWPr+eUqOWcsOWdgOWI
l+ihqOS4re+8mnsnLCAnLmpvaW4odW5rbm93bil9IikKICAgIHJldHVybiBub3JtYWxpemVkCgoK
ZGVmIHBhcnNlX3VzZXJfYXNzaWduZWRfaXBzKHJhdzogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAg
ICB0cnk6CiAgICAgICAgcmV0dXJuIHBhcnNlX2Fzc2lnbmVkX2lwcyhyYXcsIHZhbGlkYXRlX2F2
YWlsYWJsZT1GYWxzZSkKICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3I6CiAgICAgICAgcmV0dXJuIFtd
CgoKZGVmIGlzX3VzZXJfZXhwaXJlZChyb3c6IHNxbGl0ZTMuUm93LCB0b2RheTogc3RyIHwgTm9u
ZSA9IE5vbmUpIC0+IGJvb2w6CiAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgcmV0dXJu
IEZhbHNlCiAgICBleHBpcmVzX2F0ID0gcm93WyJleHBpcmVzX2F0Il0KICAgIGlmIG5vdCBleHBp
cmVzX2F0OgogICAgICAgIHJldHVybiBGYWxzZQogICAgcmVmID0gdG9kYXlfY25fc3RyKCkgaWYg
dG9kYXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAgICByZXR1cm4gcmVmID4gZXhwaXJlc19hdAoKCmRl
ZiBleHBpcmVzX2F0X3VuaXhfdHMoZXhwaXJlc19hdDogc3RyKSAtPiBpbnQgfCBOb25lOgogICAg
aWYgbm90IGV4cGlyZXNfYXQ6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIGRhdGVfb2JqID0gZHQu
ZGF0ZS5mcm9taXNvZm9ybWF0KGV4cGlyZXNfYXQpCiAgICBlbmRfb2ZfZGF5ID0gZHQuZGF0ZXRp
bWUoCiAgICAgICAgZGF0ZV9vYmoueWVhciwgZGF0ZV9vYmoubW9udGgsIGRhdGVfb2JqLmRheSwg
MjMsIDU5LCA1OSwgdHppbmZvPVRaX0NOCiAgICApCiAgICByZXR1cm4gaW50KGVuZF9vZl9kYXku
dGltZXN0YW1wKCkpCgoKZGVmIGJpbGxpbmdfY3ljbGVfc3RhcnQocmVzZXRfZGF5OiBpbnQsIHRv
ZGF5OiBkdC5kYXRlIHwgTm9uZSA9IE5vbmUpIC0+IHN0cjoKICAgIHJlZiA9IG5vd19jbigpLmRh
dGUoKSBpZiB0b2RheSBpcyBOb25lIGVsc2UgdG9kYXkKICAgIGNsYW1wZWQgPSBtaW4ocmVzZXRf
ZGF5LCBjYWxlbmRhci5tb250aHJhbmdlKHJlZi55ZWFyLCByZWYubW9udGgpWzFdKQogICAgaWYg
cmVmLmRheSA+PSBjbGFtcGVkOgogICAgICAgIHJldHVybiBkdC5kYXRlKHJlZi55ZWFyLCByZWYu
bW9udGgsIGNsYW1wZWQpLmlzb2Zvcm1hdCgpCiAgICBpZiByZWYubW9udGggPT0gMToKICAgICAg
ICBwcmV2X3llYXIsIHByZXZfbW9udGggPSByZWYueWVhciAtIDEsIDEyCiAgICBlbHNlOgogICAg
ICAgIHByZXZfeWVhciwgcHJldl9tb250aCA9IHJlZi55ZWFyLCByZWYubW9udGggLSAxCiAgICBw
cmV2X2NsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxlbmRhci5tb250aHJhbmdlKHByZXZfeWVh
ciwgcHJldl9tb250aClbMV0pCiAgICByZXR1cm4gZHQuZGF0ZShwcmV2X3llYXIsIHByZXZfbW9u
dGgsIHByZXZfY2xhbXBlZCkuaXNvZm9ybWF0KCkKCgpkZWYgY3VycmVudF90cmFmZmljX21vbnRo
KHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5vbmUpIC0+IHN0cjoKICAgIGRheSA9IERFRkFVTFRf
QklMTElOR19SRVNFVF9EQVkgaWYgcmVzZXRfZGF5IGlzIE5vbmUgZWxzZSByZXNldF9kYXkKICAg
IHJldHVybiBiaWxsaW5nX2N5Y2xlX3N0YXJ0KGRheSkKCgpkZWYgYmlsbGluZ19yZXNldF9kYXko
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUo
CiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoQklMTElOR19S
RVNFVF9EQVlfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICB0cnk6CiAgICAgICAgdmFs
dWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cgaXMgbm90IE5vbmUgZWxzZSBERUZBVUxUX0JJ
TExJTkdfUkVTRVRfREFZCiAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAg
ICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICBpZiBub3QgMSA8PSB2YWx1
ZSA8PSAzMToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkKICAgIHJl
dHVybiB2YWx1ZQoKCmRlZiBjdXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uKSAtPiBzdHI6CiAgICBkYXkgPSBiaWxsaW5nX3Jlc2V0X2RheShjb25uKQogICAgaWYg
ZGF5ID09IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVk6CiAgICAgICAgcmV0dXJuIGN1cnJlbnRf
dHJhZmZpY19tb250aCgpCiAgICB0cnk6CiAgICAgICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19t
b250aChkYXkpCiAgICBleGNlcHQgVHlwZUVycm9yOgogICAgICAgIHJldHVybiBjdXJyZW50X3Ry
YWZmaWNfbW9udGgoKQoKCmRlZiBzZXRfYmlsbGluZ19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBkYXk6IGludCkgLT4gTm9uZToKICAgIHZhbGlkX2RheSA9IHBhcnNlX2JpbGxp
bmdfcmVzZXRfZGF5KGRheSkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8g
bWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkg
RE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKEJJTExJTkdfUkVT
RVRfREFZX01FVEFfS0VZLCBzdHIodmFsaWRfZGF5KSksCiAgICApCiAgICAjIFByb3RlY3QgY3Vy
cmVudCBtb250aCB1c2FnZSBmcm9tIGFjY2lkZW50YWwgcmVzZXQgd2hlbiBjaGFuZ2luZyBiaWxs
aW5nIGRheS4KICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXks
dmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRF
IFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFRSQUZGSUNfTU9OVEhfTUVUQV9L
RVksIGJpbGxpbmdfY3ljbGVfc3RhcnQodmFsaWRfZGF5KSksCiAgICApCiAgICBjb25uLmNvbW1p
dCgpCgoKZGVmIGF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
bikgLT4gYm9vbDoKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVl
IEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChBVVRPX0RJU0FCTEVfTUVUQV9LRVksKQogICAgKS5m
ZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlzIG5vdCBOb25lIGFuZCByb3dbInZhbHVlIl0gPT0g
IjEiCgoKZGVmIHNldF9hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
IklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBD
T05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAg
IChBVVRPX0RJU0FCTEVfTUVUQV9LRVksICIxIiBpZiBlbmFibGVkIGVsc2UgIjAiKSwKICAgICkK
ICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgcW9zX2VuYWJsZWQoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uKSAtPiBib29sOgogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgdmFs
dWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKFFPU19FTkFCTEVEX01FVEFfS0VZLCkKICAgICku
ZmV0Y2hvbmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIFRydWUKICAgIHJl
dHVybiByb3dbInZhbHVlIl0gPT0gIjEiCgoKZGVmIHNldF9xb3NfZW5hYmxlZChjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAg
ICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUi
LAogICAgICAgIChRT1NfRU5BQkxFRF9NRVRBX0tFWSwgIjEiIGlmIGVuYWJsZWQgZWxzZSAiMCIp
LAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBxb3NfdG90YWxfbWJwcyhjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAi
U0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChRT1NfVE9UQUxfTUJQU19NRVRB
X0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIHRyeToKICAgICAgICB2YWx1ZSA9IGludChyb3db
InZhbHVlIl0pIGlmIHJvdyBpcyBub3QgTm9uZSBlbHNlIERFRkFVTFRfUU9TX1RPVEFMX01CUFMK
ICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICB2YWx1ZSA9IERFRkFV
TFRfUU9TX1RPVEFMX01CUFMKICAgIGlmIG5vdCBNSU5fUU9TX1RPVEFMX01CUFMgPD0gdmFsdWUg
PD0gTUFYX1FPU19UT1RBTF9NQlBTOgogICAgICAgIHZhbHVlID0gREVGQVVMVF9RT1NfVE9UQUxf
TUJQUwogICAgcmV0dXJuIHZhbHVlCgoKZGVmIHNldF9xb3NfdG90YWxfbWJwcyhjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIG1icHM6IGludCkgLT4gTm9uZToKICAgIHZhbGlkID0gcGFyc2VfcW9z
X3RvdGFsX21icHMobWJwcykKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8g
bWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkg
RE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFFPU19UT1RBTF9N
QlBTX01FVEFfS0VZLCBzdHIodmFsaWQpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYg
cGFyc2VfcW9zX3Byb2ZpbGUodmFsdWU6IG9iamVjdCkgLT4gc3RyOgogICAgaWYgbm90IGlzaW5z
dGFuY2UodmFsdWUsIHN0cikgb3IgdmFsdWUgbm90IGluIFFPU19QUk9GSUxFUzoKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoInFvc19wcm9maWxlIOW/hemhu+aYryBiYWxhbmNlZOOAgWFkbWlu
X2ZpcnN044CBZHVhbF9oaWdoIOaIliBmYWly44CCIikKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBx
b3Nfd2VpZ2h0c19mb3IocHJvZmlsZTogc3RyKSAtPiBkaWN0W3N0ciwgaW50XToKICAgIHNwZWMg
PSBRT1NfUFJPRklMRVMuZ2V0KHByb2ZpbGUsIFFPU19QUk9GSUxFU1tERUZBVUxUX1FPU19QUk9G
SUxFXSkKICAgIHJldHVybiB7CiAgICAgICAgImFkbWluIjogaW50KHNwZWNbImFkbWluIl0pLAog
ICAgICAgICJ2aXAiOiBpbnQoc3BlY1sidmlwIl0pLAogICAgICAgICJzdGFuZGFyZCI6IGludChz
cGVjWyJzdGFuZGFyZCJdKSwKICAgIH0KCgpkZWYgcW9zX3Byb2ZpbGUoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uKSAtPiBzdHI6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVD
VCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoUU9TX1BST0ZJTEVfTUVUQV9LRVksKQog
ICAgKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgbm90IE5vbmUgYW5kIHJvd1sidmFsdWUiXSBp
biBRT1NfUFJPRklMRVM6CiAgICAgICAgcmV0dXJuIHJvd1sidmFsdWUiXQogICAgcmV0dXJuIERF
RkFVTFRfUU9TX1BST0ZJTEUKCgpkZWYgc2V0X3Fvc19wcm9maWxlKGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbiwgcHJvZmlsZTogc3RyKSAtPiBOb25lOgogICAgdmFsaWQgPSBwYXJzZV9xb3NfcHJv
ZmlsZShwcm9maWxlKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRh
KGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBV
UERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoUU9TX1BST0ZJTEVfTUVU
QV9LRVksIHZhbGlkKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgcGFyc2VfbmlnaHRf
ZnJlZV90aW1lKHZhbHVlOiBvYmplY3QsIGxhYmVsOiBzdHIgPSAi5pe26Ze0IikgLT4gc3RyOgog
ICAgaWYgbm90IGlzaW5zdGFuY2UodmFsdWUsIHN0cik6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKGYie2xhYmVsfeagvOW8j+aXoOaViO+8jOivt+S9v+eUqEhIOk1N77yI5aaCMDA6MDDvvInj
gIIiKQogICAgY2xlYW5lZCA9IHZhbHVlLnN0cmlwKCkKICAgIGlmIG5vdCBUSU1FX0hITU1fUkUu
ZnVsbG1hdGNoKGNsZWFuZWQpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3m
oLzlvI/ml6DmlYjvvIzor7fkvb/nlKgyNOWwj+aXtuWItkhIOk1N77yIMDA6MDDigJMyMzo1Oe+8
ieOAgiIpCiAgICBpZiBjbGVhbmVkID09ICIyNDowMCI6CiAgICAgICAgcmV0dXJuICIwMDowMCIK
ICAgIHJldHVybiBjbGVhbmVkCgoKZGVmIF9oaG1tX3RvX21pbnV0ZXMoaGhtbTogc3RyKSAtPiBp
bnQ6CiAgICBob3VyX3N0ciwgbWludXRlX3N0ciA9IGhobW0uc3BsaXQoIjoiLCAxKQogICAgcmV0
dXJuIGludChob3VyX3N0cikgKiA2MCArIGludChtaW51dGVfc3RyKQoKCmRlZiBfbWludXRlc190
b19oaG1tKG1pbnV0ZXM6IGludCkgLT4gc3RyOgogICAgbm9ybSA9IG1pbnV0ZXMgJSAxNDQwCiAg
ICByZXR1cm4gZiJ7bm9ybSAvLyA2MDowMmR9Ontub3JtICUgNjA6MDJkfSIKCgpkZWYgdmFsaWRh
dGVfbmlnaHRfZnJlZV93aW5kb3coc3RhcnRfcmF3OiBvYmplY3QsIGVuZF9yYXc6IG9iamVjdCkg
LT4gdHVwbGVbc3RyLCBzdHJdOgogICAgc3RhcnRfaGhtbSA9IHBhcnNlX25pZ2h0X2ZyZWVfdGlt
ZShzdGFydF9yYXcsICLlhY3otLnml7bmrrXlvIDlp4vml7bpl7QiKQogICAgZW5kX2hobW0gPSBw
YXJzZV9uaWdodF9mcmVlX3RpbWUoZW5kX3JhdywgIuWFjei0ueaXtuautee7k+adn+aXtumXtCIp
CiAgICBzdGFydF9taW4gPSBfaGhtbV90b19taW51dGVzKHN0YXJ0X2hobW0pCiAgICBlbmRfbWlu
ID0gX2hobW1fdG9fbWludXRlcyhlbmRfaGhtbSkKICAgIGlmIHN0YXJ0X21pbiA9PSBlbmRfbWlu
OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5YWN6LS55pe25q615byA5aeL5pe26Ze05LiO
57uT5p2f5pe26Ze05LiN6IO955u45ZCM44CCIikKICAgIGR1cmF0aW9uID0gKGVuZF9taW4gLSBz
dGFydF9taW4pICUgMTQ0MAogICAgaWYgZHVyYXRpb24gPCBNSU5fTklHSFRfRlJFRV9EVVJBVElP
Tl9NSU4gb3IgZHVyYXRpb24gPiAxNDQwIC0gTUlOX05JR0hUX0ZSRUVfRFVSQVRJT05fTUlOOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5YWN6LS55pe25q615oC75pe26ZW/6ZyA5ZyoMTDl
iIbpkp/oh7MyM+Wwj+aXtjUw5YiG6ZKf5LmL6Ze044CCIikKICAgIHJldHVybiBzdGFydF9oaG1t
LCBlbmRfaGhtbQoKCmRlZiBuaWdodF9mcmVlX2VuYWJsZWQoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uKSAtPiBib29sOgogICAgcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgdmFs
dWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKE5JR0hUX0ZSRUVfRU5BQkxFRF9NRVRBX0tFWSwp
CiAgICApLmZldGNob25lKCkKICAgIHJldHVybiByb3cgaXMgbm90IE5vbmUgYW5kIHJvd1sidmFs
dWUiXSA9PSAiMSIKCgpkZWYgc2V0X25pZ2h0X2ZyZWVfZW5hYmxlZChjb25uOiBzcWxpdGUzLkNv
bm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAgICBjb25uLmV4ZWN1dGUoCiAgICAg
ICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJP
TiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAg
ICAgIChOSUdIVF9GUkVFX0VOQUJMRURfTUVUQV9LRVksICIxIiBpZiBlbmFibGVkIGVsc2UgIjAi
KSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgbmlnaHRfZnJlZV93aW5kb3coY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uKSAtPiB0dXBsZVtzdHIsIHN0cl06CiAgICBzX3JvdyA9IGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChO
SUdIVF9GUkVFX1NUQVJUX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgZV9yb3cgPSBj
b25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8i
LCAoTklHSFRfRlJFRV9FTkRfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICByYXdfc3Rh
cnQgPSBzX3Jvd1sidmFsdWUiXSBpZiBzX3JvdyBpcyBub3QgTm9uZSBlbHNlIERFRkFVTFRfTklH
SFRfRlJFRV9TVEFSVAogICAgcmF3X2VuZCA9IGVfcm93WyJ2YWx1ZSJdIGlmIGVfcm93IGlzIG5v
dCBOb25lIGVsc2UgREVGQVVMVF9OSUdIVF9GUkVFX0VORAogICAgdHJ5OgogICAgICAgIHJldHVy
biB2YWxpZGF0ZV9uaWdodF9mcmVlX3dpbmRvdyhyYXdfc3RhcnQsIHJhd19lbmQpCiAgICBleGNl
cHQgTWFuYWdlckVycm9yOgogICAgICAgIHJldHVybiBERUZBVUxUX05JR0hUX0ZSRUVfU1RBUlQs
IERFRkFVTFRfTklHSFRfRlJFRV9FTkQKCgpkZWYgc2V0X25pZ2h0X2ZyZWVfd2luZG93KGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgc3RhcnRfcmF3OiBvYmplY3QsIGVuZF9yYXc6IG9iamVjdCkg
LT4gdHVwbGVbc3RyLCBzdHJdOgogICAgc3RhcnRfaGhtbSwgZW5kX2hobW0gPSB2YWxpZGF0ZV9u
aWdodF9mcmVlX3dpbmRvdyhzdGFydF9yYXcsIGVuZF9yYXcpCiAgICBjb25uLmV4ZWN1dGUoCiAg
ICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAg
ICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAog
ICAgICAgIChOSUdIVF9GUkVFX1NUQVJUX01FVEFfS0VZLCBzdGFydF9oaG1tKSwKICAgICkKICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVF
UyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1l
eGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKE5JR0hUX0ZSRUVfRU5EX01FVEFfS0VZLCBlbmRfaGht
bSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gc3RhcnRfaGhtbSwgZW5kX2ho
bW0KCgpkZWYgbmlnaHRfZnJlZV9zdGF0dXMoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24s
ICosIG5vdzogZHQuZGF0ZXRpbWUgfCBOb25lID0gTm9uZQopIC0+IGRpY3Rbc3RyLCBvYmplY3Rd
OgogICAgZW5hYmxlZCA9IG5pZ2h0X2ZyZWVfZW5hYmxlZChjb25uKQogICAgc3RhcnRfaGhtbSwg
ZW5kX2hobW0gPSBuaWdodF9mcmVlX3dpbmRvdyhjb25uKQogICAgc3RhcnRfbWluID0gX2hobW1f
dG9fbWludXRlcyhzdGFydF9oaG1tKQogICAgZW5kX21pbiA9IF9oaG1tX3RvX21pbnV0ZXMoZW5k
X2hobW0pCiAgICBlZmZfc3RhcnRfbWluID0gKHN0YXJ0X21pbiArIE5JR0hUX0ZSRUVfU1RBUlRf
REVMQVlfTUlOKSAlIDE0NDAKICAgIGVmZl9lbmRfbWluID0gKGVuZF9taW4gLSBOSUdIVF9GUkVF
X0VORF9MRUFEX01JTikgJSAxNDQwCiAgICBlZmZfZHVyYXRpb24gPSAoZWZmX2VuZF9taW4gLSBl
ZmZfc3RhcnRfbWluKSAlIDE0NDAKICAgIGN1cnJlbnQgPSBub3cuYXN0aW1lem9uZShUWl9DTikg
aWYgbm93IGlzIG5vdCBOb25lIGVsc2Ugbm93X2NuKCkKICAgIGN1cl9taW4gPSBjdXJyZW50Lmhv
dXIgKiA2MCArIGN1cnJlbnQubWludXRlCiAgICBpbl93aW5kb3cgPSAoKGN1cl9taW4gLSBlZmZf
c3RhcnRfbWluKSAlIDE0NDApIDwgZWZmX2R1cmF0aW9uCiAgICByZXR1cm4gewogICAgICAgICJl
bmFibGVkIjogZW5hYmxlZCwKICAgICAgICAic3RhcnRfdGltZSI6IHN0YXJ0X2hobW0sCiAgICAg
ICAgImVuZF90aW1lIjogZW5kX2hobW0sCiAgICAgICAgImVmZmVjdGl2ZV9zdGFydCI6IF9taW51
dGVzX3RvX2hobW0oZWZmX3N0YXJ0X21pbiksCiAgICAgICAgImVmZmVjdGl2ZV9lbmQiOiBfbWlu
dXRlc190b19oaG1tKGVmZl9lbmRfbWluKSwKICAgICAgICAic3RhcnRfZGVsYXlfbWludXRlcyI6
IE5JR0hUX0ZSRUVfU1RBUlRfREVMQVlfTUlOLAogICAgICAgICJlbmRfbGVhZF9taW51dGVzIjog
TklHSFRfRlJFRV9FTkRfTEVBRF9NSU4sCiAgICAgICAgImluX3dpbmRvd19ub3ciOiBpbl93aW5k
b3csCiAgICAgICAgImFjdGl2ZV9ub3ciOiBib29sKGVuYWJsZWQgYW5kIGluX3dpbmRvdyksCiAg
ICB9CgoKZGVmIGlzX25pZ2h0X2ZyZWVfYWN0aXZlX25vdygKICAgIGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbiwgKiwgbm93OiBkdC5kYXRldGltZSB8IE5vbmUgPSBOb25lCikgLT4gYm9vbDoKICAg
IHJldHVybiBib29sKG5pZ2h0X2ZyZWVfc3RhdHVzKGNvbm4sIG5vdz1ub3cpWyJhY3RpdmVfbm93
Il0pCgoKZGVmIG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKHJhdzogb2JqZWN0KSAtPiBzdHI6CiAg
ICAiIiJFeHRyYWN0IGFuZCBub3JtYWxpemUgYW4gZVRMRCsxIHJvb3QgZG9tYWluIGZyb20gYSBV
UkwsIHJ1bGUgbGluZSwgb3IgaG9zdC4iIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhdywgc3Ry
KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfn+WQjeW/hemhu+aYr+Wtl+espuS4suOA
giIpCiAgICB0ZXh0ID0gcmF3LnN0cmlwKCkKICAgIGlmIG5vdCB0ZXh0OgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5Z+f5ZCN5LiN6IO95Li656m644CCIikKICAgIGlmIHRleHQuc3RhcnRz
d2l0aCgiLSAiKToKICAgICAgICB0ZXh0ID0gdGV4dFsyOl0uc3RyaXAoKQogICAgdXBwZXIgPSB0
ZXh0LnVwcGVyKCkKICAgIGlmIHVwcGVyLnN0YXJ0c3dpdGgoIkRPTUFJTi1TVUZGSVgsIikgb3Ig
dXBwZXIuc3RhcnRzd2l0aCgiRE9NQUlOLCIpOgogICAgICAgIHBhcnRzID0gdGV4dC5zcGxpdCgi
LCIsIDIpCiAgICAgICAgdGV4dCA9IHBhcnRzWzFdLnN0cmlwKCkuc3RyaXAoIlwiJyIpIGlmIGxl
bihwYXJ0cykgPj0gMiBlbHNlICIiCiAgICBpZiBub3QgdGV4dDoKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoZiLml6DmlYjnmoTln5/lkI3miJbnvZHlnYDvvJp7cmF3fSIpCiAgICBpZiAiOi8v
IiBpbiB0ZXh0OgogICAgICAgIHBhcnNlZCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdCh0ZXh0KQog
ICAgZWxzZToKICAgICAgICBwYXJzZWQgPSB1cmxsaWIucGFyc2UudXJsc3BsaXQoImh0dHA6Ly8i
ICsgdGV4dCkKICAgIGhvc3QgPSAocGFyc2VkLmhvc3RuYW1lIG9yICIiKS5zdHJpcCgpLmxvd2Vy
KCkucnN0cmlwKCIuIikKICAgIGlmIG5vdCBob3N0IG9yIGxlbihob3N0KSA+IDI1MyBvciAiLiIg
bm90IGluIGhvc3Qgb3IgIjoiIGluIGhvc3Q6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi
5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A77yae3Jhd30iKQogICAgbGFiZWxzID0gaG9zdC5zcGxp
dCgiLiIpCiAgICBpZiBhbnkobm90IERPTUFJTl9MQUJFTF9SRS5mdWxsbWF0Y2gobGFiZWwpIGZv
ciBsYWJlbCBpbiBsYWJlbHMpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaViOea
hOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGlmIGxhYmVsc1stMV0uaXNkaWdpdCgpOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuS7heaUr+aMgeWfn+WQje+8jOS4jeaUr+aMgSBJ
UCDlnLDlnYDvvJp7cmF3fSIpCiAgICBpZiBob3N0IGluIE1VTFRJX1BBUlRfUFVCTElDX1NVRkZJ
WEVTOgogICAgICAgIHJldHVybiBob3N0CiAgICBpZiBsZW4obGFiZWxzKSA+PSAzIGFuZCAiLiIu
am9pbihsYWJlbHNbLTI6XSkgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAgICAg
cmV0dXJuICIuIi5qb2luKGxhYmVsc1stMzpdKQogICAgcmV0dXJuICIuIi5qb2luKGxhYmVsc1st
MjpdKQoKCmRlZiBub3JtYWxpemVfZGlyZWN0X2lwKHJhdzogb2JqZWN0KSAtPiBzdHI6CiAgICAi
IiJOb3JtYWxpemUgYSBzaW5nbGUgSVB2NC9JUHY2IGFkZHJlc3MsIENJRFIgc3VibmV0LCBvciBD
bGFzaCBJUC1DSURSKDYpIHJ1bGUgbGluZS4iIiIKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhdywg
c3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIklQ5oiW572R5q615b+F6aG75piv5a2X
56ym5Liy44CCIikKICAgIHRleHQgPSByYXcuc3RyaXAoKQogICAgaWYgbm90IHRleHQ6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKCJJUOaIlue9keauteS4jeiDveS4uuepuuOAgiIpCiAgICBp
ZiB0ZXh0LnN0YXJ0c3dpdGgoIi0gIik6CiAgICAgICAgdGV4dCA9IHRleHRbMjpdLnN0cmlwKCkK
ICAgIHVwcGVyID0gdGV4dC51cHBlcigpCiAgICBpZiB1cHBlci5zdGFydHN3aXRoKCJJUC1DSURS
NiwiKSBvciB1cHBlci5zdGFydHN3aXRoKCJJUC1DSURSLCIpOgogICAgICAgIHBhcnRzID0gdGV4
dC5zcGxpdCgiLCIsIDIpCiAgICAgICAgdGV4dCA9IHBhcnRzWzFdLnN0cmlwKCkuc3RyaXAoIlwi
JyIpIGlmIGxlbihwYXJ0cykgPj0gMiBlbHNlICIiCiAgICB0ZXh0ID0gdGV4dC5zdHJpcCgpLnN0
cmlwKCJcIiciKQogICAgaWYgdGV4dC5zdGFydHN3aXRoKCJbIik6CiAgICAgICAgZW5kX2JyYWNr
ZXQgPSB0ZXh0LmZpbmQoIl0iKQogICAgICAgIGlmIGVuZF9icmFja2V0ID4gMToKICAgICAgICAg
ICAgc3VmZml4ID0gdGV4dFtlbmRfYnJhY2tldCArIDE6XS5zdHJpcCgpCiAgICAgICAgICAgIGlm
IHN1ZmZpeC5zdGFydHN3aXRoKCIvIik6CiAgICAgICAgICAgICAgICB0ZXh0ID0gdGV4dFsxOmVu
ZF9icmFja2V0XSArIHN1ZmZpeAogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgdGV4
dCA9IHRleHRbMTplbmRfYnJhY2tldF0KICAgIGlmIG5vdCB0ZXh0OgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcihmIuaXoOaViOeahElQ5Zyw5Z2A5oiWQ0lEUue9keaute+8mntyYXd9IikKICAg
IHRyeToKICAgICAgICBuZXR3b3JrID0gaXBhZGRyZXNzLmlwX25ldHdvcmsodGV4dCwgc3RyaWN0
PUZhbHNlKQogICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFn
ZXJFcnJvcihmIuaXoOaViOeahElQ5Zyw5Z2A5oiWQ0lEUue9keaute+8mntyYXd9IikgZnJvbSBl
eGMKICAgIGlmIG5ldHdvcmsucHJlZml4bGVuID09IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKCLnpoHmraLmt7vliqAwLjAuMC4wLzDmiJY6Oi8w5YWo572R5q616KeE5YiZ77yM5ZCm5YiZ
5Lya5a+86Ie05YWo6YOo5rWB6YeP55u06L+e44CCIikKICAgIHJldHVybiBzdHIobmV0d29yaykK
CgpkZWYgbm9ybWFsaXplX2RpcmVjdF9ydWxlX3ZhbHVlKGdyb3VwOiBzdHIsIHJhdzogb2JqZWN0
KSAtPiBzdHI6CiAgICBpZiBncm91cCA9PSBESVJFQ1RfSVBfR1JPVVBfSUQ6CiAgICAgICAgcmV0
dXJuIG5vcm1hbGl6ZV9kaXJlY3RfaXAocmF3KQogICAgcmV0dXJuIG5vcm1hbGl6ZV9kaXJlY3Rf
ZG9tYWluKHJhdykKCgpkZWYgZm9ybWF0X2RpcmVjdF9pcF9ydWxlKGNpZHI6IHN0ciwgKiwgd2l0
aF90YXJnZXQ6IGJvb2wgPSBUcnVlKSAtPiBzdHI6CiAgICBydWxlX3R5cGUgPSAiSVAtQ0lEUjYi
IGlmICI6IiBpbiBjaWRyIGVsc2UgIklQLUNJRFIiCiAgICBpZiB3aXRoX3RhcmdldDoKICAgICAg
ICByZXR1cm4gZiJ7cnVsZV90eXBlfSx7Y2lkcn0sRElSRUNULG5vLXJlc29sdmUiCiAgICByZXR1
cm4gZiJ7cnVsZV90eXBlfSx7Y2lkcn0sbm8tcmVzb2x2ZSIKCgpkZWYgcGFyc2VfdXNlcl9kaXJl
Y3RfcnVsZV9ncm91cHMocmF3OiBvYmplY3QpIC0+IGxpc3Rbc3RyXToKICAgIGlmIGlzaW5zdGFu
Y2UocmF3LCBsaXN0KToKICAgICAgICBpdGVtcyA9IHJhdwogICAgZWxpZiBpc2luc3RhbmNlKHJh
dywgc3RyKToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHBhcnNlZCA9IGpzb24ubG9hZHMocmF3
KQogICAgICAgIGV4Y2VwdCBqc29uLkpTT05EZWNvZGVFcnJvcjoKICAgICAgICAgICAgcmV0dXJu
IGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHBh
cnNlZCwgbGlzdCk6CiAgICAgICAgICAgIHJldHVybiBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lE
UykKICAgICAgICBpdGVtcyA9IHBhcnNlZAogICAgZWxzZToKICAgICAgICByZXR1cm4gbGlzdChE
SVJFQ1RfUlVMRV9HUk9VUF9JRFMpCiAgICBhbGxvd2VkID0ge2l0ZW0gZm9yIGl0ZW0gaW4gaXRl
bXMgaWYgaXNpbnN0YW5jZShpdGVtLCBzdHIpIGFuZCBpdGVtIGluIERJUkVDVF9SVUxFX0dST1VQ
X0lEU30KICAgIHJldHVybiBbZ2lkIGZvciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTIGlm
IGdpZCBpbiBhbGxvd2VkXQoKCmRlZiB2YWxpZGF0ZV9kaXJlY3RfcnVsZV9ncm91cHNfaW5wdXQo
Z3JvdXBzOiBvYmplY3QpIC0+IGxpc3Rbc3RyXToKICAgIGlmIG5vdCBpc2luc3RhbmNlKGdyb3Vw
cywgbGlzdCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJncm91cHMg5b+F6aG75piv5YiG
57uEIElEIOaVsOe7hOOAgiIpCiAgICBzZWVuOiBzZXRbc3RyXSA9IHNldCgpCiAgICBmb3IgaXRl
bSBpbiBncm91cHM6CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoaXRlbSwgc3RyKSBvciBpdGVt
IG5vdCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFM6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcihmIuaXoOaViOeahOebtOi/nuinhOWImeWIhue7hO+8mntpdGVtfSIpCiAgICAgICAgc2Vl
bi5hZGQoaXRlbSkKICAgIHJldHVybiBbZ2lkIGZvciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBf
SURTIGlmIGdpZCBpbiBzZWVuXQoKCmRlZiBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHJvdyA9IGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChE
SVJFQ1RfUlVMRVNfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICByYXc6IGRpY3Rbc3Ry
LCBvYmplY3RdID0ge30KICAgIGlmIHJvdyBpcyBub3QgTm9uZToKICAgICAgICB0cnk6CiAgICAg
ICAgICAgIHBhcnNlZCA9IGpzb24ubG9hZHMocm93WyJ2YWx1ZSJdKQogICAgICAgICAgICBpZiBp
c2luc3RhbmNlKHBhcnNlZCwgZGljdCk6CiAgICAgICAgICAgICAgICByYXcgPSBwYXJzZWQKICAg
ICAgICBleGNlcHQganNvbi5KU09ORGVjb2RlRXJyb3I6CiAgICAgICAgICAgIHJhdyA9IHt9CiAg
ICByYXdfZW5hYmxlZCA9IHJhdy5nZXQoImVuYWJsZWRfZ3JvdXBzIiwgREVGQVVMVF9HTE9CQUxf
RElSRUNUX1JVTEVTWyJlbmFibGVkX2dyb3VwcyJdKQogICAgaWYgaXNpbnN0YW5jZShyYXdfZW5h
YmxlZCwgbGlzdCk6CiAgICAgICAgZW5hYmxlZF9zZXQgPSB7ZyBmb3IgZyBpbiByYXdfZW5hYmxl
ZCBpZiBpc2luc3RhbmNlKGcsIHN0cikgYW5kIGcgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTfQog
ICAgICAgIGVuYWJsZWRfZ3JvdXBzID0gW2dpZCBmb3IgZ2lkIGluIERJUkVDVF9SVUxFX0dST1VQ
X0lEUyBpZiBnaWQgaW4gZW5hYmxlZF9zZXRdCiAgICBlbHNlOgogICAgICAgIGVuYWJsZWRfZ3Jv
dXBzID0gWyJjdXN0b20iXQogICAgcmF3X2Rpc2FibGVkID0gcmF3LmdldCgiZGlzYWJsZWRfZG9t
YWlucyIsIFtdKQogICAgZGlzYWJsZWRfZG9tYWluczogbGlzdFtzdHJdID0gW10KICAgIGlmIGlz
aW5zdGFuY2UocmF3X2Rpc2FibGVkLCBsaXN0KToKICAgICAgICBzZWVuX2Rpc2FibGVkOiBzZXRb
c3RyXSA9IHNldCgpCiAgICAgICAgZm9yIGl0ZW0gaW4gcmF3X2Rpc2FibGVkOgogICAgICAgICAg
ICBpZiBpc2luc3RhbmNlKGl0ZW0sIHN0cik6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAg
ICAgICAgICAgICAgZG9tID0gbm9ybWFsaXplX2RpcmVjdF9kb21haW4oaXRlbSkKICAgICAgICAg
ICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3I6CiAgICAgICAgICAgICAgICAgICAgY29udGludWUK
ICAgICAgICAgICAgICAgIGlmIGRvbSBub3QgaW4gc2Vlbl9kaXNhYmxlZDoKICAgICAgICAgICAg
ICAgICAgICBzZWVuX2Rpc2FibGVkLmFkZChkb20pCiAgICAgICAgICAgICAgICAgICAgZGlzYWJs
ZWRfZG9tYWlucy5hcHBlbmQoZG9tKQogICAgICAgIGRpc2FibGVkX2RvbWFpbnMuc29ydCgpCiAg
ICByYXdfY3VzdG9tID0gcmF3LmdldCgiY3VzdG9tX2VudHJpZXMiLCBbXSkKICAgIGN1c3RvbV9l
bnRyaWVzOiBsaXN0W2RpY3Rbc3RyLCBvYmplY3RdXSA9IFtdCiAgICBpZiBpc2luc3RhbmNlKHJh
d19jdXN0b20sIGxpc3QpOgogICAgICAgIHNlZW5fcGFpcnM6IHNldFt0dXBsZVtzdHIsIHN0cl1d
ID0gc2V0KCkKICAgICAgICBmb3IgZW50cnkgaW4gcmF3X2N1c3RvbToKICAgICAgICAgICAgaWYg
bm90IGlzaW5zdGFuY2UoZW50cnksIGRpY3QpOgogICAgICAgICAgICAgICAgY29udGludWUKICAg
ICAgICAgICAgZ3JvdXAgPSBlbnRyeS5nZXQoImdyb3VwIikKICAgICAgICAgICAgaWYgbm90IGlz
aW5zdGFuY2UoZ3JvdXAsIHN0cikgb3IgZ3JvdXAgbm90IGluIERJUkVDVF9SVUxFX0dST1VQX0lE
UzoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
ICAgIGRvbWFpbiA9IG5vcm1hbGl6ZV9kaXJlY3RfcnVsZV92YWx1ZShncm91cCwgZW50cnkuZ2V0
KCJkb21haW4iKSkKICAgICAgICAgICAgZXhjZXB0IE1hbmFnZXJFcnJvcjoKICAgICAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICAgICAgICAgIHBhaXIgPSAoZ3JvdXAsIGRvbWFpbikKICAgICAgICAg
ICAgaWYgcGFpciBpbiBzZWVuX3BhaXJzOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAg
ICAgICAgc2Vlbl9wYWlycy5hZGQocGFpcikKICAgICAgICAgICAgbGFiZWwgPSBlbnRyeS5nZXQo
ImxhYmVsIiwgIiIpCiAgICAgICAgICAgIGxhYmVsX3N0ciA9IGxhYmVsLnN0cmlwKClbOk1BWF9O
T1RFX0xFTkdUSF0gaWYgaXNpbnN0YW5jZShsYWJlbCwgc3RyKSBlbHNlICIiCiAgICAgICAgICAg
IGVuYWJsZWRfdmFsID0gZW50cnkuZ2V0KCJlbmFibGVkIiwgVHJ1ZSkKICAgICAgICAgICAgY3Vz
dG9tX2VudHJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgICAgICJncm91cCI6IGdyb3VwLAogICAg
ICAgICAgICAgICAgImRvbWFpbiI6IGRvbWFpbiwKICAgICAgICAgICAgICAgICJsYWJlbCI6IGxh
YmVsX3N0ciwKICAgICAgICAgICAgICAgICJlbmFibGVkIjogYm9vbChlbmFibGVkX3ZhbCksCiAg
ICAgICAgICAgIH0pCiAgICByZXR1cm4gewogICAgICAgICJlbmFibGVkX2dyb3VwcyI6IGVuYWJs
ZWRfZ3JvdXBzLAogICAgICAgICJkaXNhYmxlZF9kb21haW5zIjogZGlzYWJsZWRfZG9tYWlucywK
ICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBjdXN0b21fZW50cmllcywKICAgIH0KCgpESVJFQ1Rf
Q0hFQ0tfTUFYX0RPTUFJTlMgPSAxNTAKCgpkZWYgX2lzX3B1YmxpY19pcChpcF9zdHI6IHN0cikg
LT4gYm9vbDoKICAgIHRyeToKICAgICAgICBpcF9vYmogPSBpcGFkZHJlc3MuaXBfYWRkcmVzcyhp
cF9zdHIpCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlm
IGlzaW5zdGFuY2UoaXBfb2JqLCBpcGFkZHJlc3MuSVB2NkFkZHJlc3MpIGFuZCBpcF9vYmouaXB2
NF9tYXBwZWQgaXMgbm90IE5vbmU6CiAgICAgICAgaXBfb2JqID0gaXBfb2JqLmlwdjRfbWFwcGVk
CiAgICByZXR1cm4gYm9vbCgKICAgICAgICBpcF9vYmouaXNfZ2xvYmFsCiAgICAgICAgYW5kIG5v
dCAoCiAgICAgICAgICAgIGlwX29iai5pc19wcml2YXRlCiAgICAgICAgICAgIG9yIGlwX29iai5p
c19sb29wYmFjawogICAgICAgICAgICBvciBpcF9vYmouaXNfbGlua19sb2NhbAogICAgICAgICAg
ICBvciBpcF9vYmouaXNfbXVsdGljYXN0CiAgICAgICAgICAgIG9yIGlwX29iai5pc19yZXNlcnZl
ZAogICAgICAgICAgICBvciBpcF9vYmouaXNfdW5zcGVjaWZpZWQKICAgICAgICApCiAgICApCgoK
ZGVmIF9wcm9iZV9ob3N0X3RjcF90bHMoCiAgICBob3N0OiBzdHIsIHRpbWVvdXQ6IGZsb2F0ID0g
Mi41LCAqLCBpcHY2X29ubHk6IGJvb2wgPSBGYWxzZQopIC0+IHR1cGxlW2Jvb2wsIGludCB8IE5v
bmUsIHN0cl06CiAgICBmYW1pbHlfZmlsdGVyID0gc29ja2V0LkFGX0lORVQ2IGlmIGlwdjZfb25s
eSBlbHNlIHNvY2tldC5BRl9VTlNQRUMKICAgIHRyeToKICAgICAgICBhZGRyX2luZm9zID0gc29j
a2V0LmdldGFkZHJpbmZvKAogICAgICAgICAgICBob3N0LCBOb25lLCBmYW1pbHk9ZmFtaWx5X2Zp
bHRlciwgcHJvdG89c29ja2V0LklQUFJPVE9fVENQCiAgICAgICAgKQogICAgZXhjZXB0IChzb2Nr
ZXQuZ2FpZXJyb3IsIE9TRXJyb3IpOgogICAgICAgIHJldHVybiBGYWxzZSwgTm9uZSwgIuaXoElQ
djYoQUFBQSnorrDlvZUiIGlmIGlwdjZfb25seSBlbHNlICJETlMg6Kej5p6Q5aSx6LSlIgoKICAg
IHRhcmdldHM6IGxpc3RbdHVwbGVbaW50LCBzdHJdXSA9IFtdCiAgICBzZWVuX2lwczogc2V0W3N0
cl0gPSBzZXQoKQogICAgZm9yIGZhbWlseSwgX3NvY2t0eXBlLCBfcHJvdG8sIF9jYW5vbiwgc29j
a2FkZHIgaW4gYWRkcl9pbmZvczoKICAgICAgICBpZiBpcHY2X29ubHkgYW5kIGZhbWlseSAhPSBz
b2NrZXQuQUZfSU5FVDY6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaXBfc3RyID0gc29j
a2FkZHJbMF0KICAgICAgICBpZiBpcF9zdHIgaW4gc2Vlbl9pcHM6CiAgICAgICAgICAgIGNvbnRp
bnVlCiAgICAgICAgc2Vlbl9pcHMuYWRkKGlwX3N0cikKICAgICAgICBpZiBfaXNfcHVibGljX2lw
KGlwX3N0cik6CiAgICAgICAgICAgIHRhcmdldHMuYXBwZW5kKChmYW1pbHksIGlwX3N0cikpCgog
ICAgaWYgbm90IHRhcmdldHM6CiAgICAgICAgcmV0dXJuIEZhbHNlLCBOb25lLCAi5peg5YWs572R
SVB2NuWcsOWdgCIgaWYgaXB2Nl9vbmx5IGVsc2UgIuW3suaLpuaIqumdnuWFrOe9kSBJUCIKCiAg
ICBzc2xfY3R4ID0gc3NsLmNyZWF0ZV9kZWZhdWx0X2NvbnRleHQoKQogICAgbGFzdF9lcnIgPSAi
6L+e5o6l6LaF5pe25oiW6KKr5ouS57udIgogICAgZm9yIHBvcnQsIHVzZV90bHMgaW4gKCg0NDMs
IFRydWUpLCAoODAsIEZhbHNlKSk6CiAgICAgICAgZm9yIGZhbWlseSwgaXBfc3RyIGluIHRhcmdl
dHNbOjJdOgogICAgICAgICAgICBzb2NrOiBzb2NrZXQuc29ja2V0IHwgTm9uZSA9IE5vbmUKICAg
ICAgICAgICAgdDAgPSB0aW1lLm1vbm90b25pYygpCiAgICAgICAgICAgIHRyeToKICAgICAgICAg
ICAgICAgIHNvY2sgPSBzb2NrZXQuc29ja2V0KGZhbWlseSwgc29ja2V0LlNPQ0tfU1RSRUFNKQog
ICAgICAgICAgICAgICAgc29jay5zZXR0aW1lb3V0KHRpbWVvdXQpCiAgICAgICAgICAgICAgICBz
b2NrLmNvbm5lY3QoKGlwX3N0ciwgcG9ydCkpCiAgICAgICAgICAgICAgICBpZiB1c2VfdGxzOgog
ICAgICAgICAgICAgICAgICAgIHdpdGggc3NsX2N0eC53cmFwX3NvY2tldChzb2NrLCBzZXJ2ZXJf
aG9zdG5hbWU9aG9zdCkgYXMgdGxzX3NvY2s6CiAgICAgICAgICAgICAgICAgICAgICAgIHRsc19z
b2NrLmdldHBlZXJjZXJ0KGJpbmFyeV9mb3JtPVRydWUpCiAgICAgICAgICAgICAgICBlbGFwc2Vk
X21zID0gbWF4KDEsIGludCgodGltZS5tb25vdG9uaWMoKSAtIHQwKSAqIDEwMDApKQogICAgICAg
ICAgICAgICAgcmV0dXJuIFRydWUsIGVsYXBzZWRfbXMsICIiCiAgICAgICAgICAgIGV4Y2VwdCBz
c2wuU1NMRXJyb3I6CiAgICAgICAgICAgICAgICAjIFRMUyByZWFjaGVkIHRoZSBwZWVyIHNlcnZl
ciBldmVuIGlmIGNlcnQgZGlmZmVycyBvbiBhcGV4IGRvbWFpbgogICAgICAgICAgICAgICAgZWxh
cHNlZF9tcyA9IG1heCgxLCBpbnQoKHRpbWUubW9ub3RvbmljKCkgLSB0MCkgKiAxMDAwKSkKICAg
ICAgICAgICAgICAgIHJldHVybiBUcnVlLCBlbGFwc2VkX21zLCAiIgogICAgICAgICAgICBleGNl
cHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIGxhc3RfZXJyID0gIui/nuaOpei2heaXtuaIluii
q+aLkue7nSIKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGlmIHNvY2sgaXMg
bm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAg
ICBzb2NrLmNsb3NlKCkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAg
ICAgICAgICAgICAgICAgICAgcGFzcwogICAgcmV0dXJuIEZhbHNlLCBOb25lLCBsYXN0X2VycgoK
CmRlZiBjaGVja19kaXJlY3RfZG9tYWluKAogICAgZG9tYWluOiBzdHIsIHRpbWVvdXQ6IGZsb2F0
ID0gMi41LCAqLCBpcHY2X29ubHk6IGJvb2wgPSBGYWxzZQopIC0+IGRpY3Rbc3RyLCBvYmplY3Rd
OgogICAgbm9ybWFsaXplZCA9IG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGRvbWFpbikKICAgIGlm
IG5vcm1hbGl6ZWQgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAgICAgcmV0dXJu
IHsKICAgICAgICAgICAgImRvbWFpbiI6IG5vcm1hbGl6ZWQsCiAgICAgICAgICAgICJvayI6IFRy
dWUsCiAgICAgICAgICAgICJsYXRlbmN5X21zIjogTm9uZSwKICAgICAgICAgICAgInN0YXR1cyI6
ICJzdWZmaXgiLAogICAgICAgICAgICAibWVzc2FnZSI6ICLlhazlhbHlkI7nvIDop4TliJkiLAog
ICAgICAgIH0KICAgIHByb2JlX2t3YXJncyA9IHsiaXB2Nl9vbmx5IjogVHJ1ZX0gaWYgaXB2Nl9v
bmx5IGVsc2Uge30KICAgIG9rLCBsYXRlbmN5X21zLCBlcnIgPSBfcHJvYmVfaG9zdF90Y3BfdGxz
KG5vcm1hbGl6ZWQsIHRpbWVvdXQ9dGltZW91dCwgKipwcm9iZV9rd2FyZ3MpCiAgICBpZiBvazoK
ICAgICAgICByZXR1cm4gewogICAgICAgICAgICAiZG9tYWluIjogbm9ybWFsaXplZCwKICAgICAg
ICAgICAgIm9rIjogVHJ1ZSwKICAgICAgICAgICAgImxhdGVuY3lfbXMiOiBsYXRlbmN5X21zLAog
ICAgICAgICAgICAic3RhdHVzIjogIm9rIiwKICAgICAgICAgICAgIm1lc3NhZ2UiOiAiSVB2Nui/
numAmiIgaWYgaXB2Nl9vbmx5IGVsc2UgIiIsCiAgICAgICAgfQogICAgaWYgbm90IG5vcm1hbGl6
ZWQuc3RhcnRzd2l0aCgid3d3LiIpOgogICAgICAgIG9rMiwgbGF0ZW5jeTIsIGVycjIgPSBfcHJv
YmVfaG9zdF90Y3BfdGxzKAogICAgICAgICAgICBmInd3dy57bm9ybWFsaXplZH0iLCB0aW1lb3V0
PXRpbWVvdXQsICoqcHJvYmVfa3dhcmdzCiAgICAgICAgKQogICAgICAgIGlmIG9rMjoKICAgICAg
ICAgICAgcmV0dXJuIHsKICAgICAgICAgICAgICAgICJkb21haW4iOiBub3JtYWxpemVkLAogICAg
ICAgICAgICAgICAgIm9rIjogVHJ1ZSwKICAgICAgICAgICAgICAgICJsYXRlbmN5X21zIjogbGF0
ZW5jeTIsCiAgICAgICAgICAgICAgICAic3RhdHVzIjogIm9rIiwKICAgICAgICAgICAgICAgICJt
ZXNzYWdlIjogIklQdjbov57pgJoiIGlmIGlwdjZfb25seSBlbHNlICIiLAogICAgICAgICAgICB9
CiAgICAgICAgZXJyID0gZXJyMiBvciBlcnIKICAgIHJldHVybiB7CiAgICAgICAgImRvbWFpbiI6
IG5vcm1hbGl6ZWQsCiAgICAgICAgIm9rIjogRmFsc2UsCiAgICAgICAgImxhdGVuY3lfbXMiOiBO
b25lLAogICAgICAgICJzdGF0dXMiOiAiZmFpbCIsCiAgICAgICAgIm1lc3NhZ2UiOiBlcnIgb3Ig
KCJJUHY25peg5rOV6L+e5o6lIiBpZiBpcHY2X29ubHkgZWxzZSAi5peg5rOV6L+e5o6lIiksCiAg
ICB9CgoKZGVmIGNoZWNrX2RpcmVjdF9kb21haW5zKAogICAgZG9tYWluczogbGlzdFtzdHJdLCB0
aW1lb3V0OiBmbG9hdCA9IDIuNSwgKiwgaXB2Nl9vbmx5OiBib29sID0gRmFsc2UKKSAtPiBkaWN0
W3N0ciwgb2JqZWN0XToKICAgIHVuaXF1ZV9kb21haW5zOiBsaXN0W3N0cl0gPSBbXQogICAgc2Vl
bjogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIHJhdyBpbiBkb21haW5zOgogICAgICAgIGlmIG5v
dCBpc2luc3RhbmNlKHJhdywgc3RyKSBvciBub3QgcmF3LnN0cmlwKCk6CiAgICAgICAgICAgIGNv
bnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICBkID0gbm9ybWFsaXplX2RpcmVjdF9kb21h
aW4ocmF3KQogICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3I6CiAgICAgICAgICAgIGNvbnRpbnVl
CiAgICAgICAgaWYgZCBub3QgaW4gc2VlbjoKICAgICAgICAgICAgc2Vlbi5hZGQoZCkKICAgICAg
ICAgICAgdW5pcXVlX2RvbWFpbnMuYXBwZW5kKGQpCiAgICBpZiBub3QgdW5pcXVlX2RvbWFpbnM6
CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4
quWQiOazleWfn+WQjeOAgiIpCiAgICBpZiBsZW4odW5pcXVlX2RvbWFpbnMpID4gRElSRUNUX0NI
RUNLX01BWF9ET01BSU5TOgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGYi5Y2V
5qyh5pyA5aSa5qOA5rWLIHtESVJFQ1RfQ0hFQ0tfTUFYX0RPTUFJTlN9IOS4quWfn+WQjeOAgiIp
CgogICAgcmVzdWx0c19tYXA6IGRpY3Rbc3RyLCBkaWN0W3N0ciwgb2JqZWN0XV0gPSB7fQogICAg
d29ya2VycyA9IG1pbigxMCwgbGVuKHVuaXF1ZV9kb21haW5zKSkKICAgIHdpdGggY29uY3VycmVu
dC5mdXR1cmVzLlRocmVhZFBvb2xFeGVjdXRvcihtYXhfd29ya2Vycz13b3JrZXJzKSBhcyBwb29s
OgogICAgICAgIGZ1dHVyZXMgPSB7CiAgICAgICAgICAgIHBvb2wuc3VibWl0KGNoZWNrX2RpcmVj
dF9kb21haW4sIGQsIHRpbWVvdXQsIGlwdjZfb25seT1pcHY2X29ubHkpOiBkCiAgICAgICAgICAg
IGZvciBkIGluIHVuaXF1ZV9kb21haW5zCiAgICAgICAgfQogICAgICAgIGZvciBmdXQgaW4gY29u
Y3VycmVudC5mdXR1cmVzLmFzX2NvbXBsZXRlZChmdXR1cmVzKToKICAgICAgICAgICAgZCA9IGZ1
dHVyZXNbZnV0XQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICByZXN1bHRzX21hcFtk
XSA9IGZ1dC5yZXN1bHQoKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
ICAgICAgcmVzdWx0c19tYXBbZF0gPSB7CiAgICAgICAgICAgICAgICAgICAgImRvbWFpbiI6IGQs
CiAgICAgICAgICAgICAgICAgICAgIm9rIjogRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgImxh
dGVuY3lfbXMiOiBOb25lLAogICAgICAgICAgICAgICAgICAgICJzdGF0dXMiOiAiZmFpbCIsCiAg
ICAgICAgICAgICAgICAgICAgIm1lc3NhZ2UiOiAi5qOA5rWL5byC5bi4IiwKICAgICAgICAgICAg
ICAgIH0KCiAgICBvcmRlcmVkID0gW3Jlc3VsdHNfbWFwW2RdIGZvciBkIGluIHVuaXF1ZV9kb21h
aW5zXQogICAgb2tfY291bnQgPSBzdW0oMSBmb3IgaXRlbSBpbiBvcmRlcmVkIGlmIGl0ZW1bIm9r
Il0pCiAgICBmYWlsX2NvdW50ID0gbGVuKG9yZGVyZWQpIC0gb2tfY291bnQKICAgIGxhdGVuY2ll
cyA9IFtpbnQoaXRlbVsibGF0ZW5jeV9tcyJdKSBmb3IgaXRlbSBpbiBvcmRlcmVkIGlmIGlzaW5z
dGFuY2UoaXRlbS5nZXQoImxhdGVuY3lfbXMiKSwgaW50KV0KICAgIGF2Z19sYXRlbmN5ID0gaW50
KHJvdW5kKHN1bShsYXRlbmNpZXMpIC8gbGVuKGxhdGVuY2llcykpKSBpZiBsYXRlbmNpZXMgZWxz
ZSBOb25lCiAgICByZXR1cm4gewogICAgICAgICJyZXN1bHRzIjogb3JkZXJlZCwKICAgICAgICAi
c3VtbWFyeSI6IHsKICAgICAgICAgICAgInRvdGFsIjogbGVuKG9yZGVyZWQpLAogICAgICAgICAg
ICAib2siOiBva19jb3VudCwKICAgICAgICAgICAgImZhaWwiOiBmYWlsX2NvdW50LAogICAgICAg
ICAgICAiYXZnX2xhdGVuY3lfbXMiOiBhdmdfbGF0ZW5jeSwKICAgICAgICB9LAogICAgfQoKCmRl
ZiBkaXJlY3RfcnVsZXNfYXBpX3BheWxvYWQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBk
aWN0W3N0ciwgb2JqZWN0XToKICAgIGNmZyA9IGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25u
KQogICAgcmV0dXJuIHsKICAgICAgICAicHJlc2V0cyI6IGNvcHkuZGVlcGNvcHkoRElSRUNUX1JV
TEVfUFJFU0VUUyksCiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogY2ZnWyJlbmFibGVkX2dyb3Vw
cyJdLAogICAgICAgICJkaXNhYmxlZF9kb21haW5zIjogY2ZnWyJkaXNhYmxlZF9kb21haW5zIl0s
CiAgICAgICAgImN1c3RvbV9lbnRyaWVzIjogY2ZnWyJjdXN0b21fZW50cmllcyJdLAogICAgICAg
ICJhbGxfZ3JvdXBzIjogbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9JRFMpLAogICAgfQoKCmRlZiBz
YXZlX2RpcmVjdF9ydWxlc19jb25maWcoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGRh
dGE6IGRpY3Rbc3RyLCBvYmplY3RdCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBlbmFibGVk
X2dyb3VwcyA9IHZhbGlkYXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChkYXRhLmdldCgiZW5h
YmxlZF9ncm91cHMiLCBbXSkpCiAgICByYXdfZGlzYWJsZWQgPSBkYXRhLmdldCgiZGlzYWJsZWRf
ZG9tYWlucyIsIFtdKQogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2Rpc2FibGVkLCBsaXN0KToK
ICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImRpc2FibGVkX2RvbWFpbnMg5b+F6aG75piv5Z+f
5ZCN5pWw57uE44CCIikKICAgIGRpc2FibGVkX3NldDogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9y
IGl0ZW0gaW4gcmF3X2Rpc2FibGVkOgogICAgICAgIGRpc2FibGVkX3NldC5hZGQobm9ybWFsaXpl
X2RpcmVjdF9kb21haW4oaXRlbSkpCiAgICBkaXNhYmxlZF9kb21haW5zID0gc29ydGVkKGRpc2Fi
bGVkX3NldCkKCiAgICByYXdfY3VzdG9tID0gZGF0YS5nZXQoImN1c3RvbV9lbnRyaWVzIiwgW10p
CiAgICBpZiBub3QgaXNpbnN0YW5jZShyYXdfY3VzdG9tLCBsaXN0KToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoImN1c3RvbV9lbnRyaWVzIOW/hemhu+aYr+adoeebruaVsOe7hOOAgiIpCiAg
ICBjdXN0b21fZW50cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgc2Vlbl9w
YWlyczogc2V0W3R1cGxlW3N0ciwgc3RyXV0gPSBzZXQoKQogICAgZm9yIGVudHJ5IGluIHJhd19j
dXN0b206CiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZW50cnksIGRpY3QpOgogICAgICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoImN1c3RvbV9lbnRyaWVzIOS4reeahOavj+S4gOmhueW/hemh
u+aYr+WvueixoeOAgiIpCiAgICAgICAgZ3JvdXAgPSBlbnRyeS5nZXQoImdyb3VwIikKICAgICAg
ICBpZiBub3QgaXNpbnN0YW5jZShncm91cCwgc3RyKSBvciBncm91cCBub3QgaW4gRElSRUNUX1JV
TEVfR1JPVVBfSURTOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTn
m7Tov57op4TliJnliIbnu4TvvJp7Z3JvdXB9IikKICAgICAgICBkb21haW4gPSBub3JtYWxpemVf
ZGlyZWN0X3J1bGVfdmFsdWUoZ3JvdXAsIGVudHJ5LmdldCgiZG9tYWluIikpCiAgICAgICAgbGFi
ZWwgPSBwYXJzZV9ub3RlKGVudHJ5LmdldCgibGFiZWwiLCAiIikpCiAgICAgICAgZW5hYmxlZF92
YWwgPSBlbnRyeS5nZXQoImVuYWJsZWQiLCBUcnVlKQogICAgICAgIGlmIG5vdCBpc2luc3RhbmNl
KGVuYWJsZWRfdmFsLCBib29sKToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCJjdXN0
b21fZW50cmllc1tdLmVuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAgICBwYWly
ID0gKGdyb3VwLCBkb21haW4pCiAgICAgICAgaWYgcGFpciBpbiBzZWVuX3BhaXJzOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIHNlZW5fcGFpcnMuYWRkKHBhaXIpCiAgICAgICAgY3VzdG9t
X2VudHJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgImdyb3VwIjogZ3JvdXAsCiAgICAgICAgICAg
ICJkb21haW4iOiBkb21haW4sCiAgICAgICAgICAgICJsYWJlbCI6IGxhYmVsLAogICAgICAgICAg
ICAiZW5hYmxlZCI6IGVuYWJsZWRfdmFsLAogICAgICAgIH0pCiAgICBub3JtYWxpemVkID0gewog
ICAgICAgICJlbmFibGVkX2dyb3VwcyI6IGVuYWJsZWRfZ3JvdXBzLAogICAgICAgICJkaXNhYmxl
ZF9kb21haW5zIjogZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBj
dXN0b21fZW50cmllcywKICAgIH0KICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElO
VE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtl
eSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKAogICAgICAg
ICAgICBESVJFQ1RfUlVMRVNfTUVUQV9LRVksCiAgICAgICAgICAgIGpzb24uZHVtcHMobm9ybWFs
aXplZCwgZW5zdXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLAogICAgICAg
ICksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gZGlyZWN0X3J1bGVzX2FwaV9w
YXlsb2FkKGNvbm4pCgoKZGVmIHVzZXJfZWZmZWN0aXZlX2RpcmVjdF9kb21haW5zKAogICAgY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLAogICAgcm93OiBzcWxpdGUzLlJvdywKICAgIGNmZzogZGlj
dFtzdHIsIG9iamVjdF0gfCBOb25lID0gTm9uZSwKKSAtPiBsaXN0W3N0cl06CiAgICBjb25maWcg
PSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubikgaWYgY2ZnIGlzIE5vbmUgZWxzZSBjZmcK
ICAgIGdsb2JhbF9lbmFibGVkID0gc2V0KGNvbmZpZ1siZW5hYmxlZF9ncm91cHMiXSkKICAgIHVz
ZXJfZ3JvdXBzX3JhdyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAg
ICAgaWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVG
QVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAgICB1c2VyX2VuYWJsZWQg
PSBzZXQocGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHModXNlcl9ncm91cHNfcmF3KSkKICAg
IGFjdGl2ZV9ncm91cHMgPSBnbG9iYWxfZW5hYmxlZCAmIHVzZXJfZW5hYmxlZAogICAgZGlzYWJs
ZWRfZG9tYWlucyA9IHNldChjb25maWdbImRpc2FibGVkX2RvbWFpbnMiXSkKICAgIGRvbWFpbnM6
IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBnaWQgaW4gYWN0aXZlX2dyb3VwczoKICAgICAgICBp
ZiBnaWQgaW4gKERJUkVDVF9JUF9HUk9VUF9JRCwgRElSRUNUX0NOX0lQVjZfR1JPVVBfSUQpOgog
ICAgICAgICAgICBjb250aW51ZQogICAgICAgIHByZXNldCA9IERJUkVDVF9SVUxFX1BSRVNFVFMu
Z2V0KGdpZCkKICAgICAgICBpZiBub3QgcHJlc2V0OgogICAgICAgICAgICBjb250aW51ZQogICAg
ICAgIGZvciBpdGVtIGluIHByZXNldFsiZG9tYWlucyJdOgogICAgICAgICAgICBkb20gPSBpdGVt
WyJkb21haW4iXQogICAgICAgICAgICBpZiBkb20gbm90IGluIGRpc2FibGVkX2RvbWFpbnM6CiAg
ICAgICAgICAgICAgICBkb21haW5zLmFkZChkb20pCiAgICBmb3IgZW50cnkgaW4gY29uZmlnWyJj
dXN0b21fZW50cmllcyJdOgogICAgICAgIGlmICgKICAgICAgICAgICAgZW50cnlbImVuYWJsZWQi
XQogICAgICAgICAgICBhbmQgZW50cnlbImdyb3VwIl0gaW4gYWN0aXZlX2dyb3VwcwogICAgICAg
ICAgICBhbmQgZW50cnlbImdyb3VwIl0gbm90IGluIChESVJFQ1RfSVBfR1JPVVBfSUQsIERJUkVD
VF9DTl9JUFY2X0dST1VQX0lEKQogICAgICAgICk6CiAgICAgICAgICAgIGRvbWFpbnMuYWRkKGVu
dHJ5WyJkb21haW4iXSkKICAgIHJldHVybiBzb3J0ZWQoZG9tYWlucykKCgpkZWYgdXNlcl9lZmZl
Y3RpdmVfY25faXB2Nl9kb21haW5zKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLAogICAg
cm93OiBzcWxpdGUzLlJvdywKICAgIGNmZzogZGljdFtzdHIsIG9iamVjdF0gfCBOb25lID0gTm9u
ZSwKKSAtPiBsaXN0W3N0cl06CiAgICBjb25maWcgPSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWco
Y29ubikgaWYgY2ZnIGlzIE5vbmUgZWxzZSBjZmcKICAgIGdsb2JhbF9lbmFibGVkID0gc2V0KGNv
bmZpZ1siZW5hYmxlZF9ncm91cHMiXSkKICAgIGlmIERJUkVDVF9DTl9JUFY2X0dST1VQX0lEIG5v
dCBpbiBnbG9iYWxfZW5hYmxlZDoKICAgICAgICByZXR1cm4gW10KICAgIHVzZXJfZ3JvdXBzX3Jh
dyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAgICAgaWYgImRpcmVj
dF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVGQVVMVF9VU0VSX0RJ
UkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAgICB1c2VyX2VuYWJsZWQgPSBzZXQocGFyc2Vf
dXNlcl9kaXJlY3RfcnVsZV9ncm91cHModXNlcl9ncm91cHNfcmF3KSkKICAgIGlmIERJUkVDVF9D
Tl9JUFY2X0dST1VQX0lEIG5vdCBpbiB1c2VyX2VuYWJsZWQ6CiAgICAgICAgcmV0dXJuIFtdCiAg
ICBkaXNhYmxlZF9kb21haW5zID0gc2V0KGNvbmZpZ1siZGlzYWJsZWRfZG9tYWlucyJdKQogICAg
ZG9tYWluczogc2V0W3N0cl0gPSBzZXQoKQogICAgcHJlc2V0ID0gRElSRUNUX1JVTEVfUFJFU0VU
Uy5nZXQoRElSRUNUX0NOX0lQVjZfR1JPVVBfSUQpCiAgICBpZiBwcmVzZXQ6CiAgICAgICAgZm9y
IGl0ZW0gaW4gcHJlc2V0WyJkb21haW5zIl06CiAgICAgICAgICAgIGRvbSA9IGl0ZW1bImRvbWFp
biJdCiAgICAgICAgICAgIGlmIGRvbSBub3QgaW4gZGlzYWJsZWRfZG9tYWluczoKICAgICAgICAg
ICAgICAgIGRvbWFpbnMuYWRkKGRvbSkKICAgIGZvciBlbnRyeSBpbiBjb25maWdbImN1c3RvbV9l
bnRyaWVzIl06CiAgICAgICAgaWYgZW50cnlbImVuYWJsZWQiXSBhbmQgZW50cnlbImdyb3VwIl0g
PT0gRElSRUNUX0NOX0lQVjZfR1JPVVBfSUQ6CiAgICAgICAgICAgIGRvbWFpbnMuYWRkKGVudHJ5
WyJkb21haW4iXSkKICAgIHJldHVybiBzb3J0ZWQoZG9tYWlucykKCgpkZWYgdXNlcl9lZmZlY3Rp
dmVfZGlyZWN0X2lwcygKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwKICAgIHJvdzogc3Fs
aXRlMy5Sb3csCiAgICBjZmc6IGRpY3Rbc3RyLCBvYmplY3RdIHwgTm9uZSA9IE5vbmUsCikgLT4g
bGlzdFtzdHJdOgogICAgY29uZmlnID0gbG9hZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4pIGlm
IGNmZyBpcyBOb25lIGVsc2UgY2ZnCiAgICBnbG9iYWxfZW5hYmxlZCA9IHNldChjb25maWdbImVu
YWJsZWRfZ3JvdXBzIl0pCiAgICBpZiBESVJFQ1RfSVBfR1JPVVBfSUQgbm90IGluIGdsb2JhbF9l
bmFibGVkOgogICAgICAgIHJldHVybiBbXQogICAgdXNlcl9ncm91cHNfcmF3ID0gKAogICAgICAg
IHJvd1siZGlyZWN0X3J1bGVfZ3JvdXBzIl0KICAgICAgICBpZiAiZGlyZWN0X3J1bGVfZ3JvdXBz
IiBpbiByb3cua2V5cygpCiAgICAgICAgZWxzZSBERUZBVUxUX1VTRVJfRElSRUNUX1JVTEVfR1JP
VVBTX0pTT04KICAgICkKICAgIHVzZXJfZW5hYmxlZCA9IHNldChwYXJzZV91c2VyX2RpcmVjdF9y
dWxlX2dyb3Vwcyh1c2VyX2dyb3Vwc19yYXcpKQogICAgaWYgRElSRUNUX0lQX0dST1VQX0lEIG5v
dCBpbiB1c2VyX2VuYWJsZWQ6CiAgICAgICAgcmV0dXJuIFtdCiAgICBpcHM6IHNldFtzdHJdID0g
c2V0KCkKICAgIGZvciBlbnRyeSBpbiBjb25maWdbImN1c3RvbV9lbnRyaWVzIl06CiAgICAgICAg
aWYgZW50cnlbImVuYWJsZWQiXSBhbmQgZW50cnlbImdyb3VwIl0gPT0gRElSRUNUX0lQX0dST1VQ
X0lEOgogICAgICAgICAgICBpcHMuYWRkKGVudHJ5WyJkb21haW4iXSkKICAgIHJldHVybiBzb3J0
ZWQoaXBzKQoKCmRlZiByZW5kZXJfdXNlcl9kaXJlY3RfcnVsZXNfeWFtbChjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAgIGNmZyA9IGxvYWRfZGly
ZWN0X3J1bGVzX2NvbmZpZyhjb25uKQogICAgZG9tYWlucyA9IHVzZXJfZWZmZWN0aXZlX2RpcmVj
dF9kb21haW5zKGNvbm4sIHJvdywgY2ZnKQogICAgaXBzID0gdXNlcl9lZmZlY3RpdmVfZGlyZWN0
X2lwcyhjb25uLCByb3csIGNmZykKICAgIGxpbmVzID0gW2YiICAtIERPTUFJTi1TVUZGSVgse2R9
IiBmb3IgZCBpbiBkb21haW5zXQogICAgbGluZXMuZXh0ZW5kKGYiICAtIHtmb3JtYXRfZGlyZWN0
X2lwX3J1bGUoY2lkciwgd2l0aF90YXJnZXQ9RmFsc2UpfSIgZm9yIGNpZHIgaW4gaXBzKQogICAg
aWYgbm90IGxpbmVzOgogICAgICAgIHJldHVybiAicGF5bG9hZDogW11cbiIKICAgIHJldHVybiAi
cGF5bG9hZDpcbiIgKyAiXG4iLmpvaW4obGluZXMpICsgIlxuIgoKCmRlZiByZW5kZXJfdXNlcl9u
aWdodF9jbl9ydWxlc195YW1sKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCByb3c6IHNx
bGl0ZTMuUm93LCAqLCBub3c6IGR0LmRhdGV0aW1lIHwgTm9uZSA9IE5vbmUKKSAtPiBzdHI6CiAg
ICBzdWJfbW9kZSA9IHJvd1sic3ViX21vZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5rZXlzKCkg
ZWxzZSAiY2FtcHVzIgogICAgaWYgc3ViX21vZGUgPT0gImNhbXB1cyIgYW5kIGlzX25pZ2h0X2Zy
ZWVfYWN0aXZlX25vdyhjb25uLCBub3c9bm93KToKICAgICAgICByZXR1cm4gInBheWxvYWQ6XG4g
IC0gR0VPU0lURSxjblxuICAtIEdFT0lQLENOXG4iCiAgICByZXR1cm4gInBheWxvYWQ6IFtdXG4i
CgoKZGVmIHJlbmRlcl91c2VyX2F1dG9fcG9vbF9wcm94aWVzX3lhbWwoCiAgICBjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIHJvdzogc3FsaXRlMy5Sb3csICosIG5vdzogZHQuZGF0ZXRpbWUgfCBO
b25lID0gTm9uZQopIC0+IHN0cjoKICAgIHByb3hpZXNfZmlsZSA9IFVTRVJTX0RJUiAvIHJvd1si
dG9rZW4iXSAvICJwcm94aWVzIgogICAgaWYgcHJveGllc19maWxlLmlzX2ZpbGUoKToKICAgICAg
ICByYXdfbGluZXMgPSBbCiAgICAgICAgICAgIGxpbmUKICAgICAgICAgICAgZm9yIGxpbmUgaW4g
cHJveGllc19maWxlLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKS5zcGxpdGxpbmVzKCkKICAg
ICAgICAgICAgaWYgbGluZS5sc3RyaXAoKS5zdGFydHN3aXRoKCItICIpCiAgICAgICAgXQogICAg
ZWxzZToKICAgICAgICByYXdfbGluZXMgPSB1c2VyX3Byb3h5X2xpbmVzKHJvdywgYWxsX3VzZXJz
KGNvbm4pKQogICAgaWYgbm90IHJhd19saW5lczoKICAgICAgICByZXR1cm4gInByb3hpZXM6IFtd
XG4iCiAgICBzdWJfbW9kZSA9IHJvd1sic3ViX21vZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5r
ZXlzKCkgZWxzZSAiY2FtcHVzIgogICAgaWYgc3ViX21vZGUgPT0gImNhbXB1cyIgYW5kIGlzX25p
Z2h0X2ZyZWVfYWN0aXZlX25vdyhjb25uLCBub3c9bm93KToKICAgICAgICBjaG9zZW4gPSByYXdf
bGluZXMKICAgIGVsc2U6CiAgICAgICAgdjZfbGluZXMgPSBbCiAgICAgICAgICAgIGxpbmUgZm9y
IGxpbmUgaW4gcmF3X2xpbmVzIGlmICI6IiBpbiAoZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGlu
ZSkgb3IgIiIpCiAgICAgICAgXQogICAgICAgIGNob3NlbiA9IHY2X2xpbmVzIGlmIHY2X2xpbmVz
IGVsc2UgcmF3X2xpbmVzCiAgICByZXR1cm4gInByb3hpZXM6XG4iICsgIlxuIi5qb2luKGNob3Nl
bikgKyAiXG4iCgoKZGVmIHNlcnZlcl9tb250aGx5X3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbikgLT4gaW50OgogICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdmFsdWUgRlJPTSBt
ZXRhIFdIRVJFIGtleT0/IiwgKFNFUlZFUl9RVU9UQV9NRVRBX0tFWSwpKS5mZXRjaG9uZSgpCiAg
ICB0cnk6CiAgICAgICAgdmFsdWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cgaXMgbm90IE5v
bmUgZWxzZSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBCiAgICBleGNlcHQgKFR5cGVFcnJv
ciwgVmFsdWVFcnJvcik6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FV
T1RBCiAgICBpZiB2YWx1ZSA8PSAwIG9yIHZhbHVlID4gMiAqKiA2MyAtIDE6CiAgICAgICAgdmFs
dWUgPSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBCiAgICBjb25uLmV4ZWN1dGUoCiAgICAg
ICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJP
TiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAg
ICAgIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cih2YWx1ZSkpLAogICAgKQogICAgY29ubi5j
b21taXQoKQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90YShj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHF1b3RhX2J5dGVzOiBpbnQpIC0+IE5vbmU6CiAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMg
KD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhj
bHVkZWQudmFsdWUiLAogICAgICAgIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cihxdW90YV9i
eXRlcykpLAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBzdWJzY3JpcHRpb25fdXNhZ2Uo
cm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVv
dGE6IGludCkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBpc19hZG1pbiA9IGJvb2wocm93WyJp
c19hZG1pbiJdKQogICAgc2hhcmVkID0gaXNfYWRtaW4gb3Igcm93WyJxdW90YV9ieXRlcyJdID09
IDAKICAgIGlmIGlzX2FkbWluOgogICAgICAgIHVwbG9hZCA9IHN1bShpdGVtWyJ1cGxvYWRfYnl0
ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgICAgICBkb3dubG9hZCA9IHN1bShpdGVtWyJk
b3dubG9hZF9ieXRlcyJdIGZvciBpdGVtIGluIGV2ZXJ5b25lKQogICAgICAgIHRvdGFsID0gc2Vy
dmVyX3F1b3RhCiAgICBlbGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwOgogICAgICAgIHVwbG9h
ZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxvYWRf
Ynl0ZXMiXQogICAgICAgIHRvdGFsID0gc2VydmVyX3F1b3RhCiAgICBlbHNlOgogICAgICAgIHVw
bG9hZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxv
YWRfYnl0ZXMiXQogICAgICAgIHRvdGFsID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICB1c2VkID0g
dXBsb2FkICsgZG93bmxvYWQKICAgIHJldHVybiB7CiAgICAgICAgInVwbG9hZF9ieXRlcyI6IHVw
bG9hZCwKICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiBkb3dubG9hZCwKICAgICAgICAidXNlZF9i
eXRlcyI6IHVzZWQsCiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInJlbWFp
bmluZ19ieXRlcyI6IG1heCh0b3RhbCAtIHVzZWQsIDApLAogICAgICAgICJ1c2VzX3NlcnZlcl9x
dW90YSI6IHNoYXJlZCwKICAgIH0KCgpkZWYgc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcihy
b3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90
YTogaW50KSAtPiBzdHI6CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5
b25lLCBzZXJ2ZXJfcXVvdGEpCiAgICBoZWFkZXIgPSAoCiAgICAgICAgZiJ1cGxvYWQ9e3VzYWdl
Wyd1cGxvYWRfYnl0ZXMnXX07IGRvd25sb2FkPXt1c2FnZVsnZG93bmxvYWRfYnl0ZXMnXX07ICIK
ICAgICAgICBmInRvdGFsPXt1c2FnZVsndG90YWxfYnl0ZXMnXX0iCiAgICApCiAgICBleHBpcmVf
dHMgPSBleHBpcmVzX2F0X3VuaXhfdHMocm93WyJleHBpcmVzX2F0Il0pIGlmIG5vdCByb3dbImlz
X2FkbWluIl0gZWxzZSBOb25lCiAgICBpZiBleHBpcmVfdHMgaXMgbm90IE5vbmU6CiAgICAgICAg
aGVhZGVyICs9IGYiOyBleHBpcmU9e2V4cGlyZV90c30iCiAgICByZXR1cm4gaGVhZGVyCgoKZGVm
IHN1YnNjcmlwdGlvbl9jb250ZW50X2Rpc3Bvc2l0aW9uKHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0
cjoKICAgICIiIlJldHVybiBSRkMgNTk4NyBDb250ZW50LURpc3Bvc2l0aW9uIGZpbGVuYW1lIHNv
IENsYXNoIGNsaWVudHMgc2hvdyBjbGVhbiBtb2RlLXNwZWNpZmljIG5hbWVzLiIiIgogICAgc3Vi
X21vZGUgPSByb3dbInN1Yl9tb2RlIl0gaWYgInN1Yl9tb2RlIiBpbiByb3cua2V5cygpIGVsc2Ug
ImNhbXB1cyIKICAgIGlmIHN1Yl9tb2RlID09ICJub3JtYWwiOgogICAgICAgIGFzY2lpX25hbWUg
PSAibm9ybWFsLXByb3h5IgogICAgICAgIHV0ZjhfbmFtZSA9ICLnp5HlrabkuIrnvZEiCiAgICBl
bHNlOgogICAgICAgIGFzY2lpX25hbWUgPSAiY2FtcHVzLWZyZWUiCiAgICAgICAgdXRmOF9uYW1l
ID0gIuagoeWbreWFjea1gSIKICAgIGVuY29kZWQgPSB1cmxsaWIucGFyc2UucXVvdGUodXRmOF9u
YW1lLCBzYWZlPSIiKQogICAgcmV0dXJuIGYnYXR0YWNobWVudDsgZmlsZW5hbWU9Inthc2NpaV9u
YW1lfSI7IGZpbGVuYW1lKj1VVEYtOFwnXCd7ZW5jb2RlZH0nCgoKZGVmIHVzYWdlX3N0YXR1cyhy
b3c6IHNxbGl0ZTMuUm93LCAqLCBjb21wYWN0OiBib29sID0gRmFsc2UpIC0+IHN0cjoKICAgIHVz
ZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBpZiBu
b3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey
5YGc55SoIOW3sueUqHtmbXRfZ2IodXNlZCl9IgogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVz
Il0KICAgIGlmIHF1b3RhID09IDA6CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g
5bey55Soe2ZtdF9nYih1c2VkKX0g5Y+v55So5LiN6ZmQ6YePIgogICAgcmVtYWluaW5nID0gbWF4
KHF1b3RhIC0gdXNlZCwgMCkKICAgIHByZWZpeCA9ICLimqDvuI/otoXpop0gIiBpZiB1c2VkID49
IHF1b3RhIGVsc2UgIiIKICAgIGlmIGNvbXBhY3Q6CiAgICAgICAgcmV0dXJuIGYie3ByZWZpeH17
cm93Wyd1c2VybmFtZSddfSDlt7LnlKh7Zm10X2diKHVzZWQpfSDlj6/nlKh7Zm10X2diKHJlbWFp
bmluZyl9IOmZkOminXtmbXRfZ2IocXVvdGEpfSIKICAgIHJldHVybiBmIntwcmVmaXh9e3Jvd1sn
dXNlcm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g5Ymp5L2Ze2ZtdF9nYihyZW1haW5pbmcp
fSDpmZDpop17Zm10X2diKHF1b3RhKX0iCgoKZGVmIGFjdGl2ZV91c2Vycyhjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24pIC0+IGxpc3Rbc3FsaXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0
ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBlbmFibGVkPTEgT1JERVIgQlkgaWQiKS5mZXRj
aGFsbCgpCgoKZGVmIGFsbF91c2Vycyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGxpc3Rb
c3FsaXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2Vy
cyBPUkRFUiBCWSBpZCIpLmZldGNoYWxsKCkKCgpkZWYgZmluZF9iYXNlX2h5Ml9jb25maWcoKSAt
PiB0dXBsZVtQYXRoLCBkaWN0XToKICAgIHByZWZlcnJlZCA9IENPTkZfRElSIC8gIjEyX2h5c3Rl
cmlhMl9pbmJvdW5kcy5qc29uIgogICAgY2FuZGlkYXRlcyA9IFtwcmVmZXJyZWRdIGlmIHByZWZl
cnJlZC5leGlzdHMoKSBlbHNlIFtdCiAgICBjYW5kaWRhdGVzLmV4dGVuZCgKICAgICAgICBwIGZv
ciBwIGluIHNvcnRlZChDT05GX0RJUi5nbG9iKCIqaHlzdGVyaWEyX2luYm91bmRzLmpzb24iKSkK
ICAgICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90IHAubmFtZS5zdGFydHN3aXRoKCIzMF9z
YnVzZXJfIikKICAgICkKICAgIGZvciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRm
LTgiKSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtdKVswXQog
ICAgICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIpID09ICJoeXN0ZXJpYTIiOgogICAgICAg
ICAgICAgICAgcmV0dXJuIHBhdGgsIGluYm91bmQKICAgICAgICBleGNlcHQgKE9TRXJyb3IsIGpz
b24uSlNPTkRlY29kZUVycm9yLCBJbmRleEVycm9yLCBUeXBlRXJyb3IpOgogICAgICAgICAgICBj
b250aW51ZQogICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLDln7rnoYAgSHlzdGVyaWEy
IOWFpeermemFjee9ru+8jOivt+WFiOeUqOS4u+iEmuacrOWuieijhSBIeXN0ZXJpYTLjgIIiKQoK
CmRlZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSAtPiB0dXBsZVtQYXRoLCBkaWN0XSB8IE5vbmU6
CiAgICBwcmVmZXJyZWQgPSBDT05GX0RJUiAvICIxM190dWljX2luYm91bmRzLmpzb24iCiAgICBj
YW5kaWRhdGVzID0gW3ByZWZlcnJlZF0gaWYgcHJlZmVycmVkLmV4aXN0cygpIGVsc2UgW10KICAg
IGNhbmRpZGF0ZXMuZXh0ZW5kKAogICAgICAgIHAgZm9yIHAgaW4gc29ydGVkKENPTkZfRElSLmds
b2IoIip0dWljX2luYm91bmRzLmpzb24iKSkKICAgICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQg
bm90IHAubmFtZS5zdGFydHN3aXRoKCIzMV9zYnVzZXJfIikKICAgICkKICAgIGZvciBwYXRoIGlu
IGNhbmRpZGF0ZXM6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBkYXRhID0ganNvbi5sb2Fkcyhw
YXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRh
dGEuZ2V0KCJpbmJvdW5kcyIsIFtdKVswXQogICAgICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlw
ZSIpID09ICJ0dWljIjoKICAgICAgICAgICAgICAgIHJldHVybiBwYXRoLCBpbmJvdW5kCiAgICAg
ICAgZXhjZXB0IChPU0Vycm9yLCBqc29uLkpTT05EZWNvZGVFcnJvciwgSW5kZXhFcnJvciwgVHlw
ZUVycm9yKToKICAgICAgICAgICAgY29udGludWUKICAgIHJldHVybiBOb25lCgoKZGVmIGJhc2Vf
cHJveHlfbGluZXMoKSAtPiBsaXN0W3N0cl06CiAgICBwYXRoID0gU1VCU0NSSUJFX0RJUiAvICJw
cm94aWVzIgogICAgaWYgbm90IHBhdGguZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKCLmnKrmib7liLAgc3Vic2NyaWJlL3Byb3hpZXPvvIzor7flhYjlkK/nlKjorqLpmIXlubbn
lJ/miJDoioLngrnkv6Hmga/jgIIiKQogICAgcmVzdWx0ID0gWwogICAgICAgIGxpbmUgZm9yIGxp
bmUgaW4gcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04Iikuc3BsaXRsaW5lcygpCiAgICAg
ICAgaWYgKCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgb3IgInR5cGU6IHR1aWMiIGluIGxpbmUp
CiAgICAgICAgYW5kIGxpbmUubHN0cmlwKCkuc3RhcnRzd2l0aCgiLSIpCiAgICBdCiAgICBpZiBu
b3QgYW55KCJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmUgZm9yIGxpbmUgaW4gcmVzdWx0KToKICAg
ICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWfuuehgOiuoumYheS4reayoeaciSBIeXN0ZXJpYTIg
6IqC54K544CCIikKICAgIGlmIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lIGFu
ZCBub3QgYW55KCJ0eXBlOiB0dWljIiBpbiBsaW5lIGZvciBsaW5lIGluIHJlc3VsdCk6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKCLlt7Llronoo4UgVFVJQ++8jOS9huWfuuehgOiuoumYheS4
reayoeaciSBUVUlDIOiKgueCueOAgiIpCgogICAgIyBDbGFzaCDkvJrpu5jorqTpgInkuK0gc2Vs
ZWN0IOe7hOmHjOeahOesrOS4gOS4quiKgueCueOAguaXoOiuuuWuieijheaXtue9keWNoeWcsOWd
gOeahAogICAgIyDljp/lp4vpobrluo/lpoLkvZXvvIzpg73miorlj4zljY/orq7nmoQgSVB2NiDo
ioLngrnmlL7lnKggSVB2NCDoioLngrnliY3pnaLvvJvlkIzkuIAKICAgICMg5Zyw5Z2A5peP5YaF
5LuN5L+d5oyBIEh5c3RlcmlhMi9UVUlDIOWSjOWQhOWcsOWdgOWOn+acieeahOeos+WumumhuuW6
j+OAggogICAgZGVmIGlzX2lwdjZfcHJveHkobGluZTogc3RyKSAtPiBib29sOgogICAgICAgIG1h
dGNoID0gcmUuc2VhcmNoKHIiKD86XnwsXHMqKXNlcnZlcjpccyooXCJbXlwiXSpcInwnW14nXSon
fFteLH1cc10rKSIsIGxpbmUpCiAgICAgICAgaWYgbWF0Y2ggaXMgTm9uZToKICAgICAgICAgICAg
cmV0dXJuIEZhbHNlCiAgICAgICAgc2VydmVyID0gbWF0Y2guZ3JvdXAoMSkuc3RyaXAoIlwiJ1td
IikKICAgICAgICByZXR1cm4gIjoiIGluIHNlcnZlcgoKICAgIHJldHVybiAoCiAgICAgICAgW2xp
bmUgZm9yIGxpbmUgaW4gcmVzdWx0IGlmIGlzX2lwdjZfcHJveHkobGluZSldCiAgICAgICAgKyBb
bGluZSBmb3IgbGluZSBpbiByZXN1bHQgaWYgbm90IGlzX2lwdjZfcHJveHkobGluZSldCiAgICAp
CgoKZGVmIGJhc2VfaHkyX3Byb3h5X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgogICAgcmV0dXJuIFts
aW5lIGZvciBsaW5lIGluIGJhc2VfcHJveHlfbGluZXMoKSBpZiAidHlwZTogaHlzdGVyaWEyIiBp
biBsaW5lXQoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91cmxfc3RhdGVfcGF0aCgpIC0+IFBhdGg6
CiAgICAiIiJSZXR1cm4gdGhlIHJvb3Qtb25seSBzdGF0ZSBmaWxlIHdyaXR0ZW4gYnkgdGhlIGlu
c3RhbGxlci4KCiAgICBTdHJpY3QgbXVsdGktdXNlciBpbnN0YWxsYXRpb25zIGludGVudGlvbmFs
bHkgaGF2ZSBubyBwdWJsaWMgc3Vic2NyaXB0aW9uCiAgICBVUkwsIHNvIHRoZSBtYW5hZ2VyIG11
c3Qgbm90IHRyeSB0byByZWNvbnN0cnVjdCBpdHMgb3duIGFkZHJlc3MgZnJvbSBhbgogICAgZXh0
ZXJuYWxseSByZWFjaGFibGUgc3Vic2NyaXB0aW9uIHBhdGguCiAgICAiIiIKICAgIHJldHVybiBV
U0VSU19ESVIgLyAic3Vic2NyaXB0aW9uLWJhc2UtdXJsIgoKCmRlZiBzdWJzY3JpcHRpb25fYmFz
ZV91cmwoKSAtPiBzdHI6CiAgICBzdGF0ZV9wYXRoID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsX3N0
YXRlX3BhdGgoKQogICAgaWYgc3RhdGVfcGF0aC5leGlzdHMoKToKICAgICAgICB2YWx1ZSA9IHN0
YXRlX3BhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVycm9ycz0ic3RyaWN0Iikuc3Ry
aXAoKS5yc3RyaXAoIi8iKQogICAgICAgIGlmIHJlLmZ1bGxtYXRjaChyImh0dHBzPzovLyg/Olxb
W15dL1xzXStcXXxbQS1aYS16MC05Li1dKykoPzo6WzAtOV17MSw1fSk/IiwgdmFsdWUpOgogICAg
ICAgICAgICByZXR1cm4gdmFsdWUKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLorqLpmIXm
nI3liqHlmajlnLDlnYDnirbmgIHmlofku7bml6DmlYjvvJp7c3RhdGVfcGF0aH0iKQoKICAgICMg
Q29tcGF0aWJpbGl0eSB3aXRoIGluc3RhbGxhdGlvbnMgY3JlYXRlZCBiZWZvcmUgc3RyaWN0IG11
bHRpLXVzZXIgbW9kZS4KICAgIHNvdXJjZXMgPSBbV09SS19ESVIgLyAibGlzdCIsIFNVQlNDUklC
RV9ESVIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBTVUJTQ1JJQkVfRElSIC8gImNsYXNoIl0KICAg
IHBhdHRlcm5zID0gWwogICAgICAgIHJlLmNvbXBpbGUociIoaHR0cHM/Oi8vKD86XFtbXl1dK1xd
fFteL1xzXSs/KSg/OjpcZCspPykvW14vXHNdKy9jbGFzaC1jYW1wdXMtZnJlZSIpLAogICAgICAg
IHJlLmNvbXBpbGUociJ1cmw6XHMqKGh0dHBzPzovLyg/OlxbW15dXStcXXxbXi9cc10rPykoPzo6
XGQrKT8pL1teL1xzXSsvcHJveGllcyIpLAogICAgXQogICAgZm9yIHBhdGggaW4gc291cmNlczoK
ICAgICAgICBpZiBub3QgcGF0aC5leGlzdHMoKToKICAgICAgICAgICAgY29udGludWUKICAgICAg
ICB0ZXh0ID0gQU5TSV9SRS5zdWIoIiIsIHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIs
IGVycm9ycz0iaWdub3JlIikpCiAgICAgICAgZm9yIHBhdHRlcm4gaW4gcGF0dGVybnM6CiAgICAg
ICAgICAgIG1hdGNoID0gcGF0dGVybi5zZWFyY2godGV4dCkKICAgICAgICAgICAgaWYgbWF0Y2g6
CiAgICAgICAgICAgICAgICByZXR1cm4gbWF0Y2guZ3JvdXAoMSkucnN0cmlwKCIvIikKICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi5peg5rOV5LuO546w5pyJ6K6i6ZiF5paH5Lu256Gu5a6a6K6i6ZiF
5pyN5Yqh5Zmo5Zyw5Z2A44CC6K+35YWI6L+Q6KGM5Li76ISa5pys5p+l55yL6IqC54K55L+h5oGv
44CCIikKCgpkZWYgYXRvbWljX3dyaXRlKHBhdGg6IFBhdGgsIGNvbnRlbnQ6IHN0ciwgbW9kZTog
aW50ID0gMG82MDApIC0+IE5vbmU6CiAgICBwYXRoLnBhcmVudC5ta2RpcihwYXJlbnRzPVRydWUs
IGV4aXN0X29rPVRydWUpCiAgICB0ZW1wID0gcGF0aC53aXRoX25hbWUoZiIue3BhdGgubmFtZX0u
e29zLmdldHBpZCgpfS50bXAiKQogICAgdGVtcC53cml0ZV90ZXh0KGNvbnRlbnQsIGVuY29kaW5n
PSJ1dGYtOCIpCiAgICBvcy5jaG1vZCh0ZW1wLCBtb2RlKQogICAgb3MucmVwbGFjZSh0ZW1wLCBw
YXRoKQoKCmRlZiB5YW1sX3F1b3RlKHZhbHVlOiBzdHIpIC0+IHN0cjoKICAgIHJldHVybiBqc29u
LmR1bXBzKHZhbHVlLCBlbnN1cmVfYXNjaWk9RmFsc2UpCgoKZGVmIHR1aWNfdXVpZChyb3c6IHNx
bGl0ZTMuUm93KSAtPiBzdHI6CiAgICAiIiJEZXJpdmUgYSBzdGFibGUgbm9uLXNlY3JldCBUVUlD
IFVVSUQgZnJvbSB0aGUgcm90YXRhYmxlIHVzZXIgcGFzc3dvcmQuIiIiCiAgICByZXR1cm4gc3Ry
KHV1aWQudXVpZDUodXVpZC5OQU1FU1BBQ0VfVVJMLCBmInNiLXVzZXItdHVpYzp7cm93WydwYXNz
d29yZCddfSIpKQoKCmRlZiBjdXN0b21pemVfcHJveHlfbGluZShsaW5lOiBzdHIsIHJvdzogc3Fs
aXRlMy5Sb3csIG5hbWU6IHN0cikgLT4gc3RyOgogICAgdXBkYXRlZCA9IHJlLnN1YihyJ25hbWU6
XHMqIlteIl0qIicsIGYibmFtZToge3lhbWxfcXVvdGUobmFtZSl9IiwgbGluZSwgY291bnQ9MSkK
ICAgIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lOgogICAgICAgIGlmIG5vdCByb3dbInR1aWNfcG9y
dCJdOgogICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLcge3Jvd1sndXNlcm5h
bWUnXX0g5bCa5pyq5YiG6YWNIFRVSUMg56uv5Y+j44CCIikKICAgICAgICB1cGRhdGVkID0gcmUu
c3ViKHIicG9ydDpccypbMC05XSsiLCBmInBvcnQ6IHtyb3dbJ3R1aWNfcG9ydCddfSIsIHVwZGF0
ZWQsIGNvdW50PTEpCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInV1aWQ6XHMqW14sfV0rIiwg
ZiJ1dWlkOiB7eWFtbF9xdW90ZSh0dWljX3V1aWQocm93KSl9IiwgdXBkYXRlZCwgY291bnQ9MSkK
ICAgIGVsc2U6CiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInBvcnQ6XHMqWzAtOV0rIiwgZiJw
b3J0OiB7cm93Wydwb3J0J119IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgICAgICBpZiBub3Qgcm93
WyJpc19hZG1pbiJdOgogICAgICAgICAgICB1c2VyX3VwID0gaW50KHJvd1sidXBfbWJwcyJdKSBp
ZiAidXBfbWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDAKICAgICAgICAgICAgdXNlcl9kb3duID0g
aW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGluIHJvdy5rZXlzKCkgZWxzZSAw
CiAgICAgICAgICAgIGlmIHVzZXJfdXAgPiAwOgogICAgICAgICAgICAgICAgdXBkYXRlZCwgdXBf
biA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICAgICAgcid1cDpccyooPzoiW14iXSoifFwnW15c
J10qXCd8W14sfV0rKScsCiAgICAgICAgICAgICAgICAgICAgZid1cDogInt1c2VyX3VwfSBNYnBz
IicsCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCwKICAgICAgICAgICAgICAgICAgICBjb3Vu
dD0xLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgaWYgdXBfbiA9PSAwIGFuZCB1
cGRhdGVkLnJzdHJpcCgpLmVuZHN3aXRoKCJ9Iik6CiAgICAgICAgICAgICAgICAgICAgdXBkYXRl
ZCA9IHJlLnN1YihyIlx9XHMqJCIsIGYnLCB1cDogInt1c2VyX3VwfSBNYnBzIn19JywgdXBkYXRl
ZCwgY291bnQ9MSkKICAgICAgICAgICAgaWYgdXNlcl9kb3duID4gMDoKICAgICAgICAgICAgICAg
IHVwZGF0ZWQsIGRvd25fbiA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICAgICAgcidkb3duOlxz
Kig/OiJbXiJdKiJ8XCdbXlwnXSpcJ3xbXix9XSspJywKICAgICAgICAgICAgICAgICAgICBmJ2Rv
d246ICJ7dXNlcl9kb3dufSBNYnBzIicsCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCwKICAg
ICAgICAgICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAg
ICAgaWYgZG93bl9uID09IDAgYW5kIHVwZGF0ZWQucnN0cmlwKCkuZW5kc3dpdGgoIn0iKToKICAg
ICAgICAgICAgICAgICAgICB1cGRhdGVkID0gcmUuc3ViKHIiXH1ccyokIiwgZicsIGRvd246ICJ7
dXNlcl9kb3dufSBNYnBzIn19JywgdXBkYXRlZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5z
dWIociJwYXNzd29yZDpccypbXix9XSsiLCBmInBhc3N3b3JkOiB7eWFtbF9xdW90ZShyb3dbJ3Bh
c3N3b3JkJ10pfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLD9c
cypwb3J0czpccypbXixdKyxccypob3AtaW50ZXJ2YWw6XHMqW14sXSsiLCAiIiwgdXBkYXRlZCwg
Y291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociIsXHMqcmVhbG0tb3B0czpccypcey4qXH0o
Pz1cfSkiLCAiIiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHJldHVybiB1cGRhdGVkCgoKZGVmIF9z
eW50aGVzaXplX3Byb3h5X2xpbmVfZm9yX2lwKHRlbXBsYXRlX2xpbmU6IHN0ciwgaXBfc3RyOiBz
dHIpIC0+IHN0cjoKICAgICIiIkNsb25lIGEgYmFzZSBwcm94eSBsaW5lIGZvciBhbiBhc3NpZ25l
ZCBOSUMgSVAgdGhhdCBpc24ndCBsaXN0ZWQgaW4gc3Vic2NyaWJlL3Byb3hpZXMuIiIiCiAgICB1
cGRhdGVkID0gcmUuc3ViKAogICAgICAgIHIiKHNlcnZlcjpccyopKD86XCJbXlwiXSpcInwnW14n
XSonfFteLH1cc10rKSIsCiAgICAgICAgbGFtYmRhIG06IGYie20uZ3JvdXAoMSl9e2lwX3N0cn0i
LAogICAgICAgIHRlbXBsYXRlX2xpbmUsCiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIG5hbWVf
bWF0Y2ggPSByZS5zZWFyY2gociduYW1lOlxzKiIoW14iXSopIicsIHVwZGF0ZWQpCiAgICBpZiBu
YW1lX21hdGNoOgogICAgICAgIG9sZF9uYW1lID0gbmFtZV9tYXRjaC5ncm91cCgxKQogICAgICAg
IGlmIHJlLnNlYXJjaChyIlxbW15cXV0rXF0iLCBvbGRfbmFtZSk6CiAgICAgICAgICAgIG5ld19u
YW1lID0gcmUuc3ViKHIiXFtbXlxdXStcXSIsIGYiW3tpcF9zdHJ9XSIsIG9sZF9uYW1lLCBjb3Vu
dD0xKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIG5ld19uYW1lID0gZiJ7b2xkX25hbWV9IFt7
aXBfc3RyfV0iCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyJ25hbWU6XHMqIlteIl0qIicsIGYi
bmFtZToge3lhbWxfcXVvdGUobmV3X25hbWUpfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICByZXR1
cm4gdXBkYXRlZAoKCmRlZiB1c2VyX3Byb3h5X2xpbmVzKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5
b25lOiBsaXN0W3NxbGl0ZTMuUm93XSkgLT4gbGlzdFtzdHJdOgogICAgYmFzZV9saW5lcyA9IGJh
c2VfcHJveHlfbGluZXMoKQogICAgYXNzaWduZWRfcmF3ID0gIltdIiBpZiByb3dbImlzX2FkbWlu
Il0gZWxzZSAocm93WyJhc3NpZ25lZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cua2V5
cygpIGVsc2UgIltdIikKICAgIGFzc2lnbmVkX2xpc3QgPSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lw
cyhhc3NpZ25lZF9yYXcpCiAgICBpZiBhc3NpZ25lZF9saXN0OgogICAgICAgIGFzc2lnbmVkX3Nl
dCA9IHNldChhc3NpZ25lZF9saXN0KQogICAgICAgIGZpbHRlcmVkID0gW2xpbmUgZm9yIGxpbmUg
aW4gYmFzZV9saW5lcyBpZiBleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBpbiBhc3NpZ25l
ZF9zZXRdCiAgICAgICAgY292ZXJlZF9pcHMgPSB7CiAgICAgICAgICAgIGlwIGZvciBsaW5lIGlu
IGZpbHRlcmVkIGZvciBpcCBpbiAoZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGluZSksKSBpZiBp
cCBpcyBub3QgTm9uZQogICAgICAgIH0KICAgICAgICBtaXNzaW5nX2lwcyA9IFtpcCBmb3IgaXAg
aW4gYXNzaWduZWRfbGlzdCBpZiBpcCBub3QgaW4gY292ZXJlZF9pcHNdCiAgICAgICAgaWYgbWlz
c2luZ19pcHM6CiAgICAgICAgICAgIGh5Ml90cGwgPSBuZXh0KChsaW5lIGZvciBsaW5lIGluIGJh
c2VfbGluZXMgaWYgInR5cGU6IGh5c3RlcmlhMiIgaW4gbGluZSksIE5vbmUpCiAgICAgICAgICAg
IHR1aWNfdHBsID0gbmV4dCgobGluZSBmb3IgbGluZSBpbiBiYXNlX2xpbmVzIGlmICJ0eXBlOiB0
dWljIiBpbiBsaW5lKSwgTm9uZSkKICAgICAgICAgICAgZm9yIGlwX3N0ciBpbiBtaXNzaW5nX2lw
czoKICAgICAgICAgICAgICAgIGlmIGh5Ml90cGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAg
ICAgICAgZmlsdGVyZWQuYXBwZW5kKF9zeW50aGVzaXplX3Byb3h5X2xpbmVfZm9yX2lwKGh5Ml90
cGwsIGlwX3N0cikpCiAgICAgICAgICAgICAgICBpZiB0dWljX3RwbCBpcyBub3QgTm9uZToKICAg
ICAgICAgICAgICAgICAgICBmaWx0ZXJlZC5hcHBlbmQoX3N5bnRoZXNpemVfcHJveHlfbGluZV9m
b3JfaXAodHVpY190cGwsIGlwX3N0cikpCiAgICAgICAgaWYgZmlsdGVyZWQ6CiAgICAgICAgICAg
IHY2X2xpbmVzID0gWwogICAgICAgICAgICAgICAgbGluZSBmb3IgbGluZSBpbiBmaWx0ZXJlZAog
ICAgICAgICAgICAgICAgaWYgKGV4dHJhY3RfcHJveHlfc2VydmVyX2lwKGxpbmUpIG9yICIiKS5m
aW5kKCI6IikgIT0gLTEKICAgICAgICAgICAgXQogICAgICAgICAgICB2NF9saW5lcyA9IFsKICAg
ICAgICAgICAgICAgIGxpbmUgZm9yIGxpbmUgaW4gZmlsdGVyZWQKICAgICAgICAgICAgICAgIGlm
IChleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBvciAiIikuZmluZCgiOiIpID09IC0xCiAg
ICAgICAgICAgIF0KICAgICAgICAgICAgYmFzZV9saW5lcyA9IHY2X2xpbmVzICsgdjRfbGluZXMK
ICAgIHJlc3VsdCA9IFtdCiAgICBmb3IgaW5kZXgsIGxpbmUgaW4gZW51bWVyYXRlKGJhc2VfbGlu
ZXMsIDEpOgogICAgICAgIG1hdGNoID0gcmUuc2VhcmNoKHInbmFtZTpccyoiKFteIl0qKSInLCBs
aW5lKQogICAgICAgIHByb3RvY29sID0gIlRVSUMiIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lIGVs
c2UgIkh5c3RlcmlhMiIKICAgICAgICBvcmlnaW5hbF9uYW1lID0gbWF0Y2guZ3JvdXAoMSkgaWYg
bWF0Y2ggZWxzZSBmIntwcm90b2NvbH0gI3tpbmRleH0iCiAgICAgICAgIyDnnJ/lrp7oioLngrnl
j6rkv53nlZnmraPluLjlkI3np7DjgILmtYHph4/kv6Hmga/ljZXni6zmlL7lhaXkuIDkuKrkuI3l
j4LkuI7mtYvpgJ/miJbliIbmtYHnmoTku6PnkIbnu4TjgIIKICAgICAgICByZXN1bHQuYXBwZW5k
KGN1c3RvbWl6ZV9wcm94eV9saW5lKGxpbmUsIHJvdywgb3JpZ2luYWxfbmFtZSkpCiAgICByZXR1
cm4gcmVzdWx0CgoKZGVmIHVzYWdlX3Byb3h5X25hbWUocm93OiBzcWxpdGUzLlJvdywgc2VydmVy
X3F1b3RhOiBpbnQsIHNlcnZlcl9yZW1haW5pbmc6IGludCkgLT4gc3RyOgogICAgIiIiUmV0dXJu
IG9uZSBkaXNwbGF5LW9ubHkgcHJveHkgbmFtZSBmb3Igb25lIHZpc2libGUgdXNlcidzIHVzYWdl
LiIiIgogICAgcm9sZSA9ICLnrqHnkIblkZgiIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlICLnlKjm
iLciCiAgICBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMDoKICAgICAgICB1c2VkID0gcm93WyJ1
cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgICAgIHN0YXRlID0gIuW3
suWBnOeUqCAiIGlmIG5vdCByb3dbImVuYWJsZWQiXSBlbHNlICIiCiAgICAgICAgcmV0dXJuICgK
ICAgICAgICAgICAgZiLwn5OKIHtyb2xlfSB7cm93Wyd1c2VybmFtZSddfSB7c3RhdGV95bey55So
e2ZtdF90cmFmZmljKHVzZWQpfSAiCiAgICAgICAgICAgIGYi5YWx5Lqr5Y+v55Soe2ZtdF90cmFm
ZmljKHNlcnZlcl9yZW1haW5pbmcpfSDmnIjkuIrpmZB7Zm10X3RyYWZmaWMoc2VydmVyX3F1b3Rh
KX0iCiAgICAgICAgKQogICAgcmV0dXJuIGYi8J+TiiB7cm9sZX0ge3VzYWdlX3N0YXR1cyhyb3cs
IGNvbXBhY3Q9VHJ1ZSl9IgoKCmRlZiBzdWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9uYW1lKAog
ICAgcm93OiBzcWxpdGUzLlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJf
cXVvdGE6IGludAopIC0+IHN0cjoKICAgIHNlcnZlcl91c2VkID0gc3VtKGl0ZW1bInVwbG9hZF9i
eXRlcyJdICsgaXRlbVsiZG93bmxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAg
IHNlcnZlcl9yZW1haW5pbmcgPSBtYXgoc2VydmVyX3F1b3RhIC0gc2VydmVyX3VzZWQsIDApCiAg
ICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgcmV0dXJuICgKICAgICAgICAgICAgZiLwn5OK
IOaciOa1gemHj+aAu+iuoSDlt7LnlKh7Zm10X3RyYWZmaWMoc2VydmVyX3VzZWQpfSAiCiAgICAg
ICAgICAgIGYi5Y+v55Soe2ZtdF90cmFmZmljKHNlcnZlcl9yZW1haW5pbmcpfSDkuIrpmZB7Zm10
X3RyYWZmaWMoc2VydmVyX3F1b3RhKX0iCiAgICAgICAgKQogICAgcmV0dXJuIHVzYWdlX3Byb3h5
X25hbWUocm93LCBzZXJ2ZXJfcXVvdGEsIHNlcnZlcl9yZW1haW5pbmcpCgoKZGVmIGFkZF91c2Fn
ZV9wcm94eV9ncm91cCgKICAgIGNvbmZpZzogc3RyLCByb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9u
ZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50CikgLT4gc3RyOgogICAgIiIi
SW5zZXJ0IG9uZSBmaXhlZCB1c2FnZSBncm91cCBiYWNrZWQgb25seSBieSBsb2NhbCBkaXJlY3Qg
ZGlzcGxheSBpdGVtcy4iIiIKICAgIHNlcnZlcl91c2VkID0gc3VtKGl0ZW1bInVwbG9hZF9ieXRl
cyJdICsgaXRlbVsiZG93bmxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgIHNl
cnZlcl9yZW1haW5pbmcgPSBtYXgoc2VydmVyX3F1b3RhIC0gc2VydmVyX3VzZWQsIDApCiAgICBp
ZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgbmFtZXMgPSBbc3Vic2NyaXB0aW9uX3N1bW1hcnlf
cHJveHlfbmFtZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpXQogICAgICAgIG5hbWVzLmV4
dGVuZCgKICAgICAgICAgICAgdXNhZ2VfcHJveHlfbmFtZShpdGVtLCBzZXJ2ZXJfcXVvdGEsIHNl
cnZlcl9yZW1haW5pbmcpCiAgICAgICAgICAgIGZvciBpdGVtIGluIGV2ZXJ5b25lCiAgICAgICAg
KQogICAgZWxzZToKICAgICAgICBuYW1lcyA9IFt1c2FnZV9wcm94eV9uYW1lKHJvdywgc2VydmVy
X3F1b3RhLCBzZXJ2ZXJfcmVtYWluaW5nKV0KICAgIGRpc3BsYXlfcHJveGllcyA9ICIiLmpvaW4o
CiAgICAgICAgZiIgIC0gbmFtZToge3lhbWxfcXVvdGUobmFtZSl9XG4iCiAgICAgICAgIiAgICB0
eXBlOiBkaXJlY3RcbiIKICAgICAgICAiICAgIHVkcDogdHJ1ZVxuIgogICAgICAgIGZvciBuYW1l
IGluIG5hbWVzCiAgICApCiAgICBncm91cCA9ICgKICAgICAgICBmIiAgLSBuYW1lOiB7eWFtbF9x
dW90ZSgn8J+TiiDmlbTkvZPmtYHph4/mo4DmtYsnKX1cbiIKICAgICAgICAiICAgIHR5cGU6IHNl
bGVjdFxuIgogICAgICAgICIgICAgcHJveGllczpcbiIKICAgICAgICArICIiLmpvaW4oZiIgICAg
ICAtIHt5YW1sX3F1b3RlKG5hbWUpfVxuIiBmb3IgbmFtZSBpbiBuYW1lcykKICAgICkKICAgIHVw
ZGF0ZWQsIHByb3hpZXNfY291bnQgPSByZS5zdWJuKAogICAgICAgIHIiKD9tKV5wcm94aWVzOlsg
XHRdKiQiLCBmInByb3hpZXM6XG57ZGlzcGxheV9wcm94aWVzfSIsIGNvbmZpZywgY291bnQ9MQog
ICAgKQogICAgaWYgcHJveGllc19jb3VudCAhPSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigi6K6i6ZiF5qih5p2/57y65bCRIHByb3hpZXPvvIzml6Dms5XliqDlhaXmtYHph4/kv6Hmga/l
sZXnpLrpobnjgIIiKQogICAgdXBkYXRlZCwgZ3JvdXBzX2NvdW50ID0gcmUuc3VibigKICAgICAg
ICByIig/bSlecHJveHktZ3JvdXBzOlsgXHRdKiQiLCBmInByb3h5LWdyb3Vwczpcbntncm91cH0i
LCB1cGRhdGVkLCBjb3VudD0xCiAgICApCiAgICBpZiBncm91cHNfY291bnQgIT0gMToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIuiuoumYheaooeadv+e8uuWwkSBwcm94eS1ncm91cHPvvIzm
l6Dms5XliqDlhaXmtYHph4/kv6Hmga/ku6PnkIbnu4TjgIIiKQogICAgcmV0dXJuIHVwZGF0ZWQK
CgpkZWYgYXBwbHlfY2FtcHVzX21vZGUoCiAgICBjb25maWc6IHN0ciwKICAgIHByb3ZpZGVyX3Vy
bDogc3RyIHwgTm9uZSA9IE5vbmUsCiAgICBkaXJlY3RfcnVsZXNfdXJsOiBzdHIgfCBOb25lID0g
Tm9uZSwKKSAtPiBzdHI6CiAgICAiIiJJZGVtcG90ZW50bHkgY29uZmlndXJlIGNhbXB1cyBtb2Rl
OiBRUS9XZUNoYXQgc3BsaXQsIGR5bmFtaWMgYXV0by1wb29sICYgbmlnaHQtZnJlZSBkaXJlY3Qg
cnVsZXMuIiIiCiAgICBpZiBub3QgcHJvdmlkZXJfdXJsOgogICAgICAgIHVybF9tYXRjaCA9IHJl
LnNlYXJjaChyIig/bSleXHMqdXJsOlxzKihcUysvdXNlci9bYS1mMC05XXs2NH0vcHJveGllcyko
PzpcP1xTKyk/XHMqJCIsIGNvbmZpZykKICAgICAgICBpZiB1cmxfbWF0Y2g6CiAgICAgICAgICAg
IHByb3ZpZGVyX3VybCA9IHVybF9tYXRjaC5ncm91cCgxKQogICAgaWYgbm90IGRpcmVjdF9ydWxl
c191cmwgYW5kIHByb3ZpZGVyX3VybCBhbmQgcHJvdmlkZXJfdXJsLmVuZHN3aXRoKCIvcHJveGll
cyIpOgogICAgICAgIGRpcmVjdF9ydWxlc191cmwgPSBwcm92aWRlcl91cmxbOi1sZW4oIi9wcm94
aWVzIildICsgIi9kaXJlY3QtcnVsZXMiCgogICAgaWYgcHJvdmlkZXJfdXJsOgogICAgICAgIGF1
dG9fcG9vbF91cmwgPSBmIntwcm92aWRlcl91cmx9P3Bvb2w9YXV0byIKCiAgICAgICAgZGVmIF9y
ZXdyaXRlX3Y2X3Byb3ZpZGVyKG1hdGNoOiByZS5NYXRjaCkgLT4gc3RyOgogICAgICAgICAgICBo
ZWFkZXIgPSBtYXRjaC5ncm91cCgxKQogICAgICAgICAgICBib2R5ID0gbWF0Y2guZ3JvdXAoMikK
ICAgICAgICAgICAgYm9keSA9IHJlLnN1YigKICAgICAgICAgICAgICAgIHIiKD9tKV4oWyBcdF17
NH11cmw6WyBcdF0qKVxTK1sgXHRdKiQiLAogICAgICAgICAgICAgICAgbGFtYmRhIG06IGYie20u
Z3JvdXAoMSl9e2F1dG9fcG9vbF91cmx9IiwKICAgICAgICAgICAgICAgIGJvZHksCiAgICAgICAg
ICAgICkKICAgICAgICAgICAgYm9keSA9IHJlLnN1YihyIig/bSleKFsgXHRdezR9aW50ZXJ2YWw6
KVsgXHRdKlxkK1sgXHRdKiQiLCByIlwxIDYwIiwgYm9keSkKICAgICAgICAgICAgYm9keSA9IHJl
LnN1YihyIig/bSleWyBcdF17NH0jW15cbl0q6L+H5ruk5Y+R55Sf5Zyo5Yqg5ZCO57yA5LmL5YmN
W15cbl0qXG4iLCAiIiwgYm9keSkKICAgICAgICAgICAgYm9keSA9IHJlLnN1YihyIig/bSleWyBc
dF17NH1maWx0ZXI6WyBcdF0qW15cbl0qXG4iLCAiIiwgYm9keSkKICAgICAgICAgICAgYm9keSA9
IHJlLnN1YigKICAgICAgICAgICAgICAgIHInKD9tKV4oWyBcdF17Nn1hZGRpdGlvbmFsLXN1ZmZp
eDpbIFx0XSopIiBcfHY2IlsgXHRdKiQnLAogICAgICAgICAgICAgICAgcidcMSIgfGF1dG8iJywK
ICAgICAgICAgICAgICAgIGJvZHksCiAgICAgICAgICAgICkKICAgICAgICAgICAgcmV0dXJuIGhl
YWRlciArIGJvZHkKCiAgICAgICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgICAgICByIig/bSle
KFsgXHRdezJ95LuFSVB2NuiKgueCuTpbIFx0XSpcbikoKD86WyBcdF17NCx9W15cbl0qXG4pKiki
LAogICAgICAgICAgICBfcmV3cml0ZV92Nl9wcm92aWRlciwKICAgICAgICAgICAgY29uZmlnLAog
ICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAg
ICAgciIoP20pXlsgXHRdezJ9bmlnaHQtY24tZGlyZWN0OlsgXHRdKlxuKD86WyBcdF17NCx9W15c
bl0qXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgaWYgZGlyZWN0
X3J1bGVzX3VybDoKICAgICAgICBuaWdodF9wcm92aWRlcl9ibG9jayA9ICgKICAgICAgICAgICAg
IiAgbmlnaHQtY24tZGlyZWN0OlxuIgogICAgICAgICAgICAiICAgIHR5cGU6IGh0dHBcbiIKICAg
ICAgICAgICAgIiAgICBiZWhhdmlvcjogY2xhc3NpY2FsXG4iCiAgICAgICAgICAgICIgICAgZm9y
bWF0OiB5YW1sXG4iCiAgICAgICAgICAgIGYiICAgIHVybDoge3lhbWxfcXVvdGUoZGlyZWN0X3J1
bGVzX3VybCArICc/bW9kZT1uaWdodC1jbicpfVxuIgogICAgICAgICAgICAiICAgIHBhdGg6IC4v
cnVsZXNldC9uaWdodC1jbi1kaXJlY3QueWFtbFxuIgogICAgICAgICAgICAiICAgIGludGVydmFs
OiA2MFxuIgogICAgICAgICkKICAgICAgICBpZiByZS5zZWFyY2gociIoP20pXnJ1bGUtcHJvdmlk
ZXJzOlsgXHRdKiQiLCBjb25maWcpOgogICAgICAgICAgICBkZWYgX2FwcGVuZF9uaWdodF9wcm92
aWRlcihtYXRjaDogcmUuTWF0Y2gpIC0+IHN0cjoKICAgICAgICAgICAgICAgIHNlY3Rpb24gPSBt
YXRjaC5ncm91cCgxKQogICAgICAgICAgICAgICAgc3RyaXBwZWQgPSBzZWN0aW9uLnJzdHJpcCgi
XG4iKQogICAgICAgICAgICAgICAgdHJhaWxpbmdfbmV3bGluZXMgPSBzZWN0aW9uW2xlbihzdHJp
cHBlZCk6XSBvciAiXG4iCiAgICAgICAgICAgICAgICByZXR1cm4gZiJ7c3RyaXBwZWR9XG57bmln
aHRfcHJvdmlkZXJfYmxvY2sucnN0cmlwKCl9e3RyYWlsaW5nX25ld2xpbmVzfSIKCiAgICAgICAg
ICAgIGNvbmZpZywgY291bnQgPSByZS5zdWJuKAogICAgICAgICAgICAgICAgciIoP21zKShecnVs
ZS1wcm92aWRlcnM6WyBcdF0qXG4uKj8pKD89XltBLVphLXowLTlfLV0rOlsgXHRdKig/OlxufCQp
KSIsCiAgICAgICAgICAgICAgICBfYXBwZW5kX25pZ2h0X3Byb3ZpZGVyLAogICAgICAgICAgICAg
ICAgY29uZmlnLAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQogICAgICAg
ICAgICBpZiBjb3VudCA9PSAwOgogICAgICAgICAgICAgICAgY29uZmlnID0gY29uZmlnLnJzdHJp
cCgiXG4iKSArICJcbiIgKyBuaWdodF9wcm92aWRlcl9ibG9jawogICAgICAgIGVsc2U6CiAgICAg
ICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICByIig/bSlecHJveGll
czpbIFx0XSokIiwKICAgICAgICAgICAgICAgIGYicnVsZS1wcm92aWRlcnM6XG57bmlnaHRfcHJv
dmlkZXJfYmxvY2t9cHJveGllczoiLAogICAgICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAg
ICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQoKICAgIGRlZiBfZW5zdXJlX2F1dG9fc2VsZWN0
X2VhZ2VyKG1hdGNoOiByZS5NYXRjaCkgLT4gc3RyOgogICAgICAgIGJsb2NrID0gbWF0Y2guZ3Jv
dXAoMCkKICAgICAgICBpZiByZS5zZWFyY2gociIoP20pXlsgXHRdezR9bGF6eTpbIFx0XSoiLCBi
bG9jayk6CiAgICAgICAgICAgIHJldHVybiBibG9jawogICAgICAgIGlmIHJlLnNlYXJjaChyIig/
bSleWyBcdF17NH11c2U6WyBcdF0qIiwgYmxvY2spOgogICAgICAgICAgICByZXR1cm4gcmUuc3Vi
KAogICAgICAgICAgICAgICAgciIoP20pXihbIFx0XXs0fXVzZTpbIFx0XSopIiwKICAgICAgICAg
ICAgICAgIHIiICAgIGxhenk6IGZhbHNlXG5cMSIsCiAgICAgICAgICAgICAgICBibG9jaywKICAg
ICAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgICAgICkKICAgICAgICByZXR1cm4gYmxvY2sK
CiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdezJ9LVsgXHRdKm5hbWU6
WyBcdF0qWydcIl0/4pm777iPIOiHquWKqOmAieaLqVsnXCJdP1sgXHRdKlxuKD86WyBcdF17NCx9
W15cbl0qXG4pKiIsCiAgICAgICAgX2Vuc3VyZV9hdXRvX3NlbGVjdF9lYWdlciwKICAgICAgICBj
b25maWcsCiAgICAgICAgY291bnQ9MSwKICAgICkKCiAgICBpZiBub3QgcmUuc2VhcmNoKHIiKD9t
KV5ccyotXHMqbmFtZTpccypbJ1wiXT/wn5KsIFFRL+W+ruS/oeWIhua1gVsnXCJdP1xzKiQiLCBj
b25maWcpOgogICAgICAgIHFxX2dyb3VwID0gKAogICAgICAgICAgICAiICAtIG5hbWU6IPCfkqwg
UVEv5b6u5L+h5YiG5rWBXG4iCiAgICAgICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAg
ICAgICAgICIgICAgcHJveGllczogWyfwn4aTIOWFjea1geiKgueCuScsIERJUkVDVF1cbiIKICAg
ICAgICApCiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIoP20pXnBy
b3h5LWdyb3VwczpbIFx0XSokIiwKICAgICAgICAgICAgZiJwcm94eS1ncm91cHM6XG57cXFfZ3Jv
dXAucnN0cmlwKCl9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAog
ICAgICAgICkKCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdKi1bIFx0
XSpSVUxFLVNFVCxuaWdodC1jbi1kaXJlY3QsRElSRUNUWyBcdF0qXG4/IiwKICAgICAgICAiIiwK
ICAgICAgICBjb25maWcsCiAgICApCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20p
XlsgXHRdKi1bIFx0XSpQUk9DRVNTLU5BTUUsUVFcLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1gVsg
XHRdKlxuPyIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgY29uZmlnID0g
cmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XSotWyBcdF0qUFJPQ0VTUy1OQU1FLFdlaXhpblwu
ZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAgICBj
b25maWcsCiAgICApCiAgICBtaXNzaW5nX2NhbXB1c19ydWxlcyA9IFsKICAgICAgICBmIiAgLSB7
cnVsZX0iIGZvciBydWxlIGluIE5FVV9DQU1QVVNfQlVJTFRJTl9SVUxFUyBpZiBydWxlIG5vdCBp
biBjb25maWcKICAgIF0KICAgIGlmIG1pc3NpbmdfY2FtcHVzX3J1bGVzOgogICAgICAgIGNhbXB1
c19ibG9jayA9ICJcbiIuam9pbihtaXNzaW5nX2NhbXB1c19ydWxlcykKICAgICAgICBpZiByZS5z
ZWFyY2gociIoP20pXlsgXHRdKi1bIFx0XSpJUC1DSURSLDE3MlwuMTZcLjBcLjAvMTIsIiwgY29u
ZmlnKToKICAgICAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgICAgIHIi
KD9tKV4oWyBcdF0qLVsgXHRdKklQLUNJRFIsMTcyXC4xNlwuMFwuMC8xMiwpIiwKICAgICAgICAg
ICAgICAgIGxhbWJkYSBtOiBmIntjYW1wdXNfYmxvY2t9XG57bS5ncm91cCgxKX0iLAogICAgICAg
ICAgICAgICAgY29uZmlnLAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQog
ICAgICAgIGVsaWYgcmUuc2VhcmNoKHIiKD9tKV5bIFx0XSotWyBcdF0qTUFUQ0gsIiwgY29uZmln
KToKICAgICAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgICAgIHIiKD9t
KV4oWyBcdF0qLVsgXHRdKk1BVENILCkiLAogICAgICAgICAgICAgICAgbGFtYmRhIG06IGYie2Nh
bXB1c19ibG9ja31cbnttLmdyb3VwKDEpfSIsCiAgICAgICAgICAgICAgICBjb25maWcsCiAgICAg
ICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICApCiAgICAgICAgZWxzZToKICAgICAgICAg
ICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgICAgIHIiKD9tKV5ydWxlczpbIFx0
XSokIiwKICAgICAgICAgICAgICAgIGxhbWJkYSBfbTogZiJydWxlczpcbntjYW1wdXNfYmxvY2t9
IiwKICAgICAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgICAgIGNvdW50PTEsCiAgICAg
ICAgICAgICkKCiAgICB0YWlsX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgZGlyZWN0X3J1
bGVzX3VybCBvciAibmlnaHQtY24tZGlyZWN0OiIgaW4gY29uZmlnOgogICAgICAgIHRhaWxfcnVs
ZXMuYXBwZW5kKCIgIC0gUlVMRS1TRVQsbmlnaHQtY24tZGlyZWN0LERJUkVDVCIpCiAgICB0YWls
X3J1bGVzLmFwcGVuZCgiICAtIFBST0NFU1MtTkFNRSxRUS5leGUs8J+SrCBRUS/lvq7kv6HliIbm
tYEiKQogICAgdGFpbF9ydWxlcy5hcHBlbmQoIiAgLSBQUk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzw
n5KsIFFRL+W+ruS/oeWIhua1gSIpCiAgICB0YWlsX2Jsb2NrID0gIlxuIi5qb2luKHRhaWxfcnVs
ZXMpCiAgICBpZiByZS5zZWFyY2gociIoP20pXlsgXHRdKi1bIFx0XSpNQVRDSCwiLCBjb25maWcp
OgogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV4oWyBcdF0q
LVsgXHRdKk1BVENILCkiLAogICAgICAgICAgICBsYW1iZGEgbTogZiJ7dGFpbF9ibG9ja31cbntt
Lmdyb3VwKDEpfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAg
ICAgICApCiAgICBlbHNlOgogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAg
IHIiKD9tKV5ydWxlczpbIFx0XSokIiwKICAgICAgICAgICAgZiJydWxlczpcbnt0YWlsX2Jsb2Nr
fSIsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAg
ICByZXR1cm4gY29uZmlnCgoKZGVmIGFwcGx5X25vcm1hbF9tb2RlKGNvbmZpZzogc3RyKSAtPiBz
dHI6CiAgICAiIiJSZW5kZXIgZHluYW1pYyBub3JtYWwgc3BsaXQtcm91dGluZyBjb25maWcgd2l0
aCBzaW1wbGlmaWVkIDQtZ3JvdXAgbGF5b3V0LiIiIgogICAgIyBSZW1vdmUgdW51c2VkIElQdjYt
b25seSBwcm94eSBwcm92aWRlciwgbGVnYWN5IGRpcmVjdC13aGl0ZWxpc3QsIGFuZCBjYW1wdXMg
bmlnaHQtY24tZGlyZWN0IHByb3ZpZGVyIGluIG5vcm1hbCBtb2RlLgogICAgY29uZmlnID0gcmUu
c3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfeS7hUlQdjboioLngrk6WyBcdF0qXG4oPzooPzpb
IFx0XXs0LH0uKnxbIFx0XSopXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAg
KQogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfWRpcmVjdC13aGl0
ZWxpc3Q6WyBcdF0qXG4oPzpbIFx0XXs0LH1bXlxuXSpcbikqIiwKICAgICAgICAiIiwKICAgICAg
ICBjb25maWcsCiAgICApCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRd
ezJ9bmlnaHQtY24tZGlyZWN0OlsgXHRdKlxuKD86WyBcdF17NCx9W15cbl0qXG4pKiIsCiAgICAg
ICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgbm9ybWFsX2dyb3VwcyA9ICgKICAgICAg
ICAicHJveHktZ3JvdXBzOlxuIgogICAgICAgICIgIC0gbmFtZTog8J+agCDoioLngrnpgInmi6lc
biIKICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICIgICAgcHJveGllczogWyfi
mbvvuI8g6Ieq5Yqo6YCJ5oupJywgRElSRUNUXVxuIgogICAgICAgICIgICAgdXNlOiBbJ+aJgOac
ieiKgueCuSddXG4iCiAgICAgICAgIlxuIgogICAgICAgICIgIC0gbmFtZTog4pm777iPIOiHquWK
qOmAieaLqVxuIgogICAgICAgICIgICAgdHlwZTogdXJsLXRlc3RcbiIKICAgICAgICAiICAgIHVy
bDogaHR0cDovL3d3dy5nc3RhdGljLmNvbS9nZW5lcmF0ZV8yMDRcbiIKICAgICAgICAiICAgIGlu
dGVydmFsOiAzMDBcbiIKICAgICAgICAiICAgIHRvbGVyYW5jZTogNTBcbiIKICAgICAgICAiICAg
IGxhenk6IGZhbHNlXG4iCiAgICAgICAgIiAgICB1c2U6IFsn5omA5pyJ6IqC54K5J11cbiIKICAg
ICAgICAiXG4iCiAgICAgICAgIiAgLSBuYW1lOiDwn5uRIOWFqOeQg+aLpuaIqlxuIgogICAgICAg
ICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgIiAgICBwcm94aWVzOiBbUkVKRUNULCBESVJF
Q1RdXG4iCiAgICAgICAgIlxuIgogICAgKQogICAgY29uZmlnLCByZXBsYWNlZF9ncm91cHMgPSBy
ZS5zdWJuKAogICAgICAgIHIiKD9tcylecHJveHktZ3JvdXBzOlsgXHRdKlxuLio/KD89XltBLVph
LXowLTlfLV0rOlsgXHRdKig/OlxufCQpKSIsCiAgICAgICAgbm9ybWFsX2dyb3VwcywKICAgICAg
ICBjb25maWcsCiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIGlmIHJlcGxhY2VkX2dyb3VwcyA9
PSAwOgogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tcylecHJv
eHktZ3JvdXBzOlsgXHRdKig/OlxuLiopPyQiLAogICAgICAgICAgICBub3JtYWxfZ3JvdXBzLAog
ICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgbm9y
bWFsX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgcmUuc2VhcmNoKHIiKD9tKV5cc3syfXJl
amVjdDpccyokIiwgY29uZmlnKToKICAgICAgICBub3JtYWxfcnVsZXMuYXBwZW5kKCIgIC0gUlVM
RS1TRVQscmVqZWN0LPCfm5Eg5YWo55CD5oum5oiqIikKICAgIG5vcm1hbF9ydWxlcy5leHRlbmQo
WwogICAgICAgICIgIC0gSVAtQ0lEUiwxNzIuMTYuMC4wLzEyLERJUkVDVCxuby1yZXNvbHZlIiwK
ICAgICAgICAiICAtIElQLUNJRFIsMTAwLjY0LjAuMC8xMCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAg
ICAgICAgIiAgLSBJUC1DSURSLDE5Mi4xNjguMC4wLzE2LERJUkVDVCxuby1yZXNvbHZlIiwKICAg
ICAgICAiICAtIElQLUNJRFIsMTAuMC4wLjAvOCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAg
IiAgLSBJUC1DSURSLDEyNy4wLjAuMC84LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAt
IElQLUNJRFIsMTY5LjI1NC4wLjAvMTYsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0g
SVAtQ0lEUiwyMjQuMC4wLjAvNCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBHRU9T
SVRFLGNuLERJUkVDVCIsCiAgICAgICAgIiAgLSBHRU9JUCxDTixESVJFQ1QiLAogICAgICAgICIg
IC0gTUFUQ0gs8J+agCDoioLngrnpgInmi6kiLAogICAgXSkKICAgIHJ1bGVzX2Jsb2NrID0gInJ1
bGVzOlxuIiArICJcbiIuam9pbihub3JtYWxfcnVsZXMpICsgIlxuIgogICAgY29uZmlnLCBfID0g
cmUuc3VibihyIig/bXMpXnJ1bGVzOlsgXHRdKig/OlxuLiopPyQiLCBydWxlc19ibG9jaywgY29u
ZmlnLCBjb3VudD0xKQogICAgcmV0dXJuIGNvbmZpZwoKCmRlZiBpbmxpbmVfZGlyZWN0X3J1bGVz
KAogICAgY29uZmlnOiBzdHIsIGRvbWFpbnM6IGxpc3Rbc3RyXSwgaXBfY2lkcnM6IGxpc3Rbc3Ry
XSB8IE5vbmUgPSBOb25lCikgLT4gc3RyOgogICAgIiIiU3RyaXAgbGVnYWN5IHJlbW90ZSBkaXJl
Y3Qtd2hpdGVsaXN0L2N1c3RvbS1kaXJlY3QgcnVsZXMgYW5kIGlubGluZSBET01BSU4tU1VGRklY
ICYgSVAtQ0lEUig2KSBkaXJlY3QgcnVsZXMuIiIiCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAg
ICAgciIoP20pXlsgXHRdezJ9KD86Y3VzdG9tLWRpcmVjdHxkaXJlY3Qtd2hpdGVsaXN0KTpbIFx0
XSpcbig/OlsgXHRdezQsfS4qXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAg
KQogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XSotWyBcdF0qUlVMRS1T
RVQsKD86Y3VzdG9tLWRpcmVjdHxkaXJlY3Qtd2hpdGVsaXN0KSxESVJFQ1RbIFx0XSpcbj8iLAog
ICAgICAgICIiLAogICAgICAgIGNvbmZpZywKICAgICkKICAgIHRvX2luc2VydCA9IFsKICAgICAg
ICBmIiAgLSBET01BSU4tU1VGRklYLHtkb219LERJUkVDVCIKICAgICAgICBmb3IgZG9tIGluIGRv
bWFpbnMKICAgICAgICBpZiBmIkRPTUFJTi1TVUZGSVgse2RvbX0sRElSRUNUIiBub3QgaW4gY29u
ZmlnCiAgICBdCiAgICBmb3IgY2lkciBpbiAoaXBfY2lkcnMgb3IgW10pOgogICAgICAgIHJ1bGVf
bGluZSA9IGZvcm1hdF9kaXJlY3RfaXBfcnVsZShjaWRyLCB3aXRoX3RhcmdldD1UcnVlKQogICAg
ICAgIGlmIHJ1bGVfbGluZSBub3QgaW4gY29uZmlnOgogICAgICAgICAgICB0b19pbnNlcnQuYXBw
ZW5kKGYiICAtIHtydWxlX2xpbmV9IikKICAgIGlmIG5vdCB0b19pbnNlcnQ6CiAgICAgICAgcmV0
dXJuIGNvbmZpZwogICAgYmxvY2sgPSAiXG4iLmpvaW4odG9faW5zZXJ0KQogICAgY29uZmlnLCBf
ID0gcmUuc3VibigKICAgICAgICByIig/bSlecnVsZXM6WyBcdF0qJCIsCiAgICAgICAgbGFtYmRh
IF9tYXRjaDogZiJydWxlczpcbntibG9ja30iLAogICAgICAgIGNvbmZpZywKICAgICAgICBjb3Vu
dD0xLAogICAgKQogICAgcmV0dXJuIGNvbmZpZwoKCmRlZiBpbmxpbmVfY25faXB2Nl9ydWxlcyhj
b25maWc6IHN0ciwgZG9tYWluczogbGlzdFtzdHJdKSAtPiBzdHI6CiAgICAiIiJJZGVtcG90ZW50
bHkgaW5qZWN0IG9yIHN0cmlwIElQdjYtb25seSBkb21lc3RpYyBkaXJlY3Qgb3V0Ym91bmQsIGdy
b3VwLCBhbmQgcnVsZXMgKGNhbXB1cyBtb2RlKS4iIiIKICAgIHByb3h5X25hbWUgPSAi8J+GkyDn
uq9JUHY255u06L+eIgogICAgZ3JvdXBfbmFtZSA9ICLwn4eo8J+HsyDlm73lhoVJUHY255u06L+e
IgogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfS1bIFx0XSpuYW1l
OlsgXHRdKlsnXCJdP/CfhpMg57qvSVB2NuebtOi/nlsnXCJdP1sgXHRdKlxuKD86WyBcdF17NCx9
W15cbl0qXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgY29uZmln
ID0gcmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfS1bIFx0XSpuYW1lOlsgXHRdKlsnXCJd
P/Cfh6jwn4ezIOWbveWGhUlQdjbnm7Tov55bJ1wiXT9bIFx0XSpcbig/OlsgXHRdezQsfVteXG5d
KlxuKSoiLAogICAgICAgICIiLAogICAgICAgIGNvbmZpZywKICAgICkKICAgIGNvbmZpZyA9IHJl
LnN1YigKICAgICAgICByIig/bSleWyBcdF0qLVsgXHRdKkRPTUFJTi1TVUZGSVgsW14sXHNdKyzw
n4eo8J+HsyDlm73lhoVJUHY255u06L+eWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAgICBj
b25maWcsCiAgICApCiAgICBpZiBub3QgZG9tYWluczoKICAgICAgICByZXR1cm4gY29uZmlnCgog
ICAgdjZfcHJveHlfYmxvY2sgPSAoCiAgICAgICAgZiIgIC0gbmFtZToge3lhbWxfcXVvdGUocHJv
eHlfbmFtZSl9XG4iCiAgICAgICAgIiAgICB0eXBlOiBkaXJlY3RcbiIKICAgICAgICAiICAgIGlw
LXZlcnNpb246IGlwdjZcbiIKICAgICAgICAiICAgIHVkcDogdHJ1ZVxuIgogICAgKQogICAgY29u
ZmlnLCBfID0gcmUuc3VibigKICAgICAgICByIig/bSlecHJveGllczpbIFx0XSokIiwKICAgICAg
ICBmInByb3hpZXM6XG57djZfcHJveHlfYmxvY2sucnN0cmlwKCl9IiwKICAgICAgICBjb25maWcs
CiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIHY2X2dyb3VwX2Jsb2NrID0gKAogICAgICAgIGYi
ICAtIG5hbWU6IHt5YW1sX3F1b3RlKGdyb3VwX25hbWUpfVxuIgogICAgICAgICIgICAgdHlwZTog
c2VsZWN0XG4iCiAgICAgICAgZiIgICAgcHJveGllczogW3t5YW1sX3F1b3RlKHByb3h5X25hbWUp
fSwgJ/CfhpMg5YWN5rWB6IqC54K5J11cbiIKICAgICkKICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4o
CiAgICAgICAgciIoP20pXnByb3h5LWdyb3VwczpbIFx0XSokIiwKICAgICAgICBmInByb3h5LWdy
b3Vwczpcbnt2Nl9ncm91cF9ibG9jay5yc3RyaXAoKX0iLAogICAgICAgIGNvbmZpZywKICAgICAg
ICBjb3VudD0xLAogICAgKQogICAgcnVsZV9ibG9jayA9ICJcbiIuam9pbihmIiAgLSBET01BSU4t
U1VGRklYLHtkb219LHtncm91cF9uYW1lfSIgZm9yIGRvbSBpbiBkb21haW5zKQogICAgaWYgcmUu
c2VhcmNoKHIiKD9tKV5bIFx0XSotWyBcdF0qUlVMRS1TRVQsbmlnaHQtY24tZGlyZWN0LERJUkVD
VFsgXHRdKiQiLCBjb25maWcpOgogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAg
ICAgIHIiKD9tKV4oWyBcdF0qLVsgXHRdKlJVTEUtU0VULG5pZ2h0LWNuLWRpcmVjdCxESVJFQ1Rb
IFx0XSopJCIsCiAgICAgICAgICAgIGxhbWJkYSBtOiBmInttLmdyb3VwKDEpfVxue3J1bGVfYmxv
Y2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkK
ICAgIGVsaWYgcmUuc2VhcmNoKHIiKD9tKV5bIFx0XSotWyBcdF0qUFJPQ0VTUy1OQU1FLFFRXC5l
eGUsIiwgY29uZmlnKToKICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAgICBy
Iig/bSleKFsgXHRdKi1bIFx0XSpQUk9DRVNTLU5BTUUsUVFcLmV4ZSwpIiwKICAgICAgICAgICAg
bGFtYmRhIG06IGYie3J1bGVfYmxvY2t9XG57bS5ncm91cCgxKX0iLAogICAgICAgICAgICBjb25m
aWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgZWxpZiByZS5zZWFyY2gociIo
P20pXlsgXHRdKi1bIFx0XSpNQVRDSCwiLCBjb25maWcpOgogICAgICAgIGNvbmZpZywgXyA9IHJl
LnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV4oWyBcdF0qLVsgXHRdKk1BVENILCkiLAogICAgICAg
ICAgICBsYW1iZGEgbTogZiJ7cnVsZV9ibG9ja31cbnttLmdyb3VwKDEpfSIsCiAgICAgICAgICAg
IGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICBlbHNlOgogICAgICAg
IGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV5ydWxlczpbIFx0XSokIiwK
ICAgICAgICAgICAgbGFtYmRhIF9tOiBmInJ1bGVzOlxue3J1bGVfYmxvY2t9IiwKICAgICAgICAg
ICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHJldHVybiBjb25m
aWcKCgpkZWYgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAt
PiBOb25lOgogICAgdGVtcGxhdGVfcGF0aCA9IFNVQlNDUklCRV9ESVIgLyAiY2xhc2gtY2FtcHVz
LWZyZWUiCiAgICBpZiBub3QgdGVtcGxhdGVfcGF0aC5leGlzdHMoKToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoIuacquaJvuWIsCBjbGFzaC1jYW1wdXMtZnJlZSDmqKHmnb/vvIzor7flhYjl
kK/nlKjorqLpmIXjgIIiKQogICAgZW5zdXJlX3R1aWNfcG9ydHMoY29ubikKICAgIHRlbXBsYXRl
ID0gdGVtcGxhdGVfcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikKICAgIGJhc2VfdXJs
ID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkKICAgIGV2ZXJ5b25lID0gYWxsX3VzZXJzKGNvbm4p
CiAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29ubikKICAgIGRpcmVj
dF9ydWxlc19jZmcgPSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubikKICAgIFVTRVJTX0RJ
Ui5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvcy5jaG1vZChVU0VSU19E
SVIsIDBvNzAwKQogICAgdmFsaWRfdG9rZW5zID0ge3Jvd1sidG9rZW4iXSBmb3Igcm93IGluIGV2
ZXJ5b25lfQoKICAgIGZvciBlbnRyeSBpbiBVU0VSU19ESVIuaXRlcmRpcigpOgogICAgICAgIGlm
IGVudHJ5LmlzX2RpcigpIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goZW50cnkubmFtZSkgYW5kIGVu
dHJ5Lm5hbWUgbm90IGluIHZhbGlkX3Rva2VuczoKICAgICAgICAgICAgc2h1dGlsLnJtdHJlZShl
bnRyeSkKCiAgICBmb3Igcm93IGluIGV2ZXJ5b25lOgogICAgICAgIHVzZXJfZGlyID0gVVNFUlNf
RElSIC8gcm93WyJ0b2tlbiJdCiAgICAgICAgdXNlcl9kaXIubWtkaXIocGFyZW50cz1UcnVlLCBl
eGlzdF9vaz1UcnVlKQogICAgICAgIG9zLmNobW9kKHVzZXJfZGlyLCAwbzcwMCkKICAgICAgICBw
cm92aWRlcl91cmwgPSBmIntiYXNlX3VybH0vdXNlci97cm93Wyd0b2tlbiddfS9wcm94aWVzIgog
ICAgICAgIGRpcmVjdF9ydWxlc191cmwgPSBmIntiYXNlX3VybH0vdXNlci97cm93Wyd0b2tlbidd
fS9kaXJlY3QtcnVsZXMiCiAgICAgICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgICAgICByIig/
bSleKFxzKnVybDpccyopXFMrL3Byb3hpZXMoPzpcP3Bvb2w9YXV0byk/XHMqJCIsCiAgICAgICAg
ICAgIGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9e3Byb3ZpZGVyX3VybH0iLAogICAg
ICAgICAgICB0ZW1wbGF0ZSwKICAgICAgICApCiAgICAgICAgY29uZmlnID0gcmUuc3ViKHIiKD9t
KV4oXHMqaW50ZXJ2YWw6KVxzKjM2MDBccyokIiwgciJcMSAzMDAiLCBjb25maWcpCiAgICAgICAg
c3ViX21vZGUgPSByb3dbInN1Yl9tb2RlIl0gaWYgInN1Yl9tb2RlIiBpbiByb3cua2V5cygpIGVs
c2UgImNhbXB1cyIKICAgICAgICBpZiBzdWJfbW9kZSA9PSAibm9ybWFsIjoKICAgICAgICAgICAg
Y29uZmlnID0gYXBwbHlfbm9ybWFsX21vZGUoY29uZmlnKQogICAgICAgIGVsc2U6CiAgICAgICAg
ICAgIGNvbmZpZyA9IGFwcGx5X2NhbXB1c19tb2RlKAogICAgICAgICAgICAgICAgY29uZmlnLAog
ICAgICAgICAgICAgICAgcHJvdmlkZXJfdXJsPXByb3ZpZGVyX3VybCwKICAgICAgICAgICAgICAg
IGRpcmVjdF9ydWxlc191cmw9ZGlyZWN0X3J1bGVzX3VybCwKICAgICAgICAgICAgKQogICAgICAg
IGRpcmVjdF9kb21haW5zID0gdXNlcl9lZmZlY3RpdmVfZGlyZWN0X2RvbWFpbnMoY29ubiwgcm93
LCBkaXJlY3RfcnVsZXNfY2ZnKQogICAgICAgIGRpcmVjdF9pcHMgPSB1c2VyX2VmZmVjdGl2ZV9k
aXJlY3RfaXBzKGNvbm4sIHJvdywgZGlyZWN0X3J1bGVzX2NmZykKICAgICAgICBjb25maWcgPSBp
bmxpbmVfZGlyZWN0X3J1bGVzKGNvbmZpZywgZGlyZWN0X2RvbWFpbnMsIGRpcmVjdF9pcHMpCiAg
ICAgICAgY25faXB2Nl9kb21haW5zID0gKAogICAgICAgICAgICBbXQogICAgICAgICAgICBpZiBz
dWJfbW9kZSA9PSAibm9ybWFsIgogICAgICAgICAgICBlbHNlIHVzZXJfZWZmZWN0aXZlX2NuX2lw
djZfZG9tYWlucyhjb25uLCByb3csIGRpcmVjdF9ydWxlc19jZmcpCiAgICAgICAgKQogICAgICAg
IGNvbmZpZyA9IGlubGluZV9jbl9pcHY2X3J1bGVzKGNvbmZpZywgY25faXB2Nl9kb21haW5zKQog
ICAgICAgIGNvbmZpZyA9IGFkZF91c2FnZV9wcm94eV9ncm91cChjb25maWcsIHJvdywgZXZlcnlv
bmUsIG1vbnRobHlfcXVvdGEpCiAgICAgICAgcHJveGllcyA9ICJwcm94aWVzOlxuIiArICJcbiIu
am9pbih1c2VyX3Byb3h5X2xpbmVzKHJvdywgZXZlcnlvbmUpKSArICJcbiIKICAgICAgICBhdG9t
aWNfd3JpdGUodXNlcl9kaXIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBjb25maWcpCiAgICAgICAg
YXRvbWljX3dyaXRlKHVzZXJfZGlyIC8gInByb3hpZXMiLCBwcm94aWVzKQoKCmRlZiByZW5kZXJf
aW5ib3VuZHMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgXywgYmFzZSA9
IGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIHR1aWNfYmFzZV9yZXN1bHQgPSBmaW5kX2Jhc2Vf
dHVpY19jb25maWcoKQogICAgdHVpY19iYXNlID0gdHVpY19iYXNlX3Jlc3VsdFsxXSBpZiB0dWlj
X2Jhc2VfcmVzdWx0IGlzIG5vdCBOb25lIGVsc2UgTm9uZQogICAgZXhwZWN0ZWQ6IHNldFtQYXRo
XSA9IHNldCgpCiAgICBjdXN0b21fb3V0Ym91bmRzOiBsaXN0W2RpY3Rbc3RyLCBvYmplY3RdXSA9
IFtdCiAgICBjdXN0b21fcm91dGVfcnVsZXM6IGxpc3RbZGljdFtzdHIsIG9iamVjdF1dID0gW10K
ICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGh5Ml90YWcgPSBmInNi
LXVzZXIte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgaW5ib3VuZCA9IGNv
cHkuZGVlcGNvcHkoYmFzZSkKICAgICAgICBpbmJvdW5kWyJ0YWciXSA9IGh5Ml90YWcKICAgICAg
ICAjIFRoZSBiYXNlIGluYm91bmQgaXMga2VwdCBvbiBsb29wYmFjayBhcyBhbiBpbnRlcm5hbCB0
ZW1wbGF0ZSBpbgogICAgICAgICMgc3RyaWN0IG1vZGUuICBNYW5hZ2VkIHVzZXJzIG11c3QgZXhw
bGljaXRseSBsaXN0ZW4gb24gdGhlIHB1YmxpYwogICAgICAgICMgZHVhbC1zdGFjayBhZGRyZXNz
OyBvbWl0dGluZyBgbGlzdGVuYCBtYWtlcyBzaW5nLWJveCB1c2UgbG9vcGJhY2suCiAgICAgICAg
aW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAgICAgICAgaW5ib3VuZFsibGlzdGVuX3BvcnQiXSA9
IHJvd1sicG9ydCJdCiAgICAgICAgaW5ib3VuZFsidXNlcnMiXSA9IFt7Im5hbWUiOiByb3dbInVz
ZXJuYW1lIl0sICJwYXNzd29yZCI6IHJvd1sicGFzc3dvcmQiXX1dCiAgICAgICAgaW5ib3VuZC5w
b3AoInJlYWxtIiwgTm9uZSkKICAgICAgICAjIEh5c3RlcmlhMiBzZXJ2ZXIgYmFuZHdpZHRoIGRp
cmVjdGlvbjoKICAgICAgICAjIHNlcnZlciB1cF9tYnBzIGNhcHMgY2xpZW50IGRvd25sb2FkOyBz
ZXJ2ZXIgZG93bl9tYnBzIGNhcHMgY2xpZW50IHVwbG9hZC4KICAgICAgICAjIEFkbWluIGFsd2F5
cyBlbmpveXMgdW5saW1pdGVkIHNwZWVkIGFuZCB1bnJlc3RyaWN0ZWQgSVBzLgogICAgICAgIHVz
ZXJfZG93biA9IDAgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKGludChyb3dbImRvd25fbWJwcyJd
KSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMCkKICAgICAgICB1c2VyX3VwID0g
MCBpZiByb3dbImlzX2FkbWluIl0gZWxzZSAoaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBfbWJw
cyIgaW4gcm93LmtleXMoKSBlbHNlIDApCiAgICAgICAgaWYgdXNlcl9kb3duID4gMCBvciB1c2Vy
X3VwID4gMDoKICAgICAgICAgICAgaW5ib3VuZFsiaWdub3JlX2NsaWVudF9iYW5kd2lkdGgiXSA9
IEZhbHNlCiAgICAgICAgICAgIGlmIHVzZXJfZG93biA+IDA6CiAgICAgICAgICAgICAgICBpbmJv
dW5kWyJ1cF9tYnBzIl0gPSB1c2VyX2Rvd24KICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAg
ICAgIGluYm91bmQucG9wKCJ1cF9tYnBzIiwgTm9uZSkKICAgICAgICAgICAgaWYgdXNlcl91cCA+
IDA6CiAgICAgICAgICAgICAgICBpbmJvdW5kWyJkb3duX21icHMiXSA9IHVzZXJfdXAKICAgICAg
ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGluYm91bmQucG9wKCJkb3duX21icHMiLCBOb25l
KQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIGluYm91bmQucG9wKCJ1cF9tYnBzIiwgTm9uZSkK
ICAgICAgICAgICAgaW5ib3VuZC5wb3AoImRvd25fbWJwcyIsIE5vbmUpCiAgICAgICAgdGFyZ2V0
ID0gQ09ORl9ESVIgLyBmIjMwX3NidXNlcl97cm93WydpZCddfV9oeXN0ZXJpYTJfaW5ib3VuZHMu
anNvbiIKICAgICAgICBleHBlY3RlZC5hZGQodGFyZ2V0KQogICAgICAgIGF0b21pY193cml0ZSh0
YXJnZXQsIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6IFtpbmJvdW5kXX0sIGVuc3VyZV9hc2NpaT1G
YWxzZSwgaW5kZW50PTIpICsgIlxuIikKICAgICAgICBpbmJvdW5kX3RhZ3MgPSBbaHkyX3RhZ10K
ICAgICAgICBpZiB0dWljX2Jhc2UgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHR1aWNfdGFnID0g
ZiJzYi11c2VyLXR1aWMte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgICAg
IHR1aWNfaW5ib3VuZCA9IGNvcHkuZGVlcGNvcHkodHVpY19iYXNlKQogICAgICAgICAgICB0dWlj
X2luYm91bmRbInRhZyJdID0gdHVpY190YWcKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJsaXN0
ZW4iXSA9ICI6OiIKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJsaXN0ZW5fcG9ydCJdID0gcm93
WyJ0dWljX3BvcnQiXQogICAgICAgICAgICB0dWljX2luYm91bmRbInVzZXJzIl0gPSBbewogICAg
ICAgICAgICAgICAgIm5hbWUiOiByb3dbInVzZXJuYW1lIl0sCiAgICAgICAgICAgICAgICAidXVp
ZCI6IHR1aWNfdXVpZChyb3cpLAogICAgICAgICAgICAgICAgInBhc3N3b3JkIjogcm93WyJwYXNz
d29yZCJdLAogICAgICAgICAgICB9XQogICAgICAgICAgICB0dWljX3RhcmdldCA9IENPTkZfRElS
IC8gZiIzMV9zYnVzZXJfe3Jvd1snaWQnXX1fdHVpY19pbmJvdW5kcy5qc29uIgogICAgICAgICAg
ICBleHBlY3RlZC5hZGQodHVpY190YXJnZXQpCiAgICAgICAgICAgIGF0b21pY193cml0ZSgKICAg
ICAgICAgICAgICAgIHR1aWNfdGFyZ2V0LAogICAgICAgICAgICAgICAganNvbi5kdW1wcyh7Imlu
Ym91bmRzIjogW3R1aWNfaW5ib3VuZF19LCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSAr
ICJcbiIsCiAgICAgICAgICAgICkKICAgICAgICAgICAgaW5ib3VuZF90YWdzLmFwcGVuZCh0dWlj
X3RhZykKICAgICAgICBhc3NpZ25lZF9pcHMgPSAoCiAgICAgICAgICAgIFtdCiAgICAgICAgICAg
IGlmIHJvd1siaXNfYWRtaW4iXQogICAgICAgICAgICBlbHNlIHBhcnNlX3VzZXJfYXNzaWduZWRf
aXBzKAogICAgICAgICAgICAgICAgcm93WyJhc3NpZ25lZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBz
IiBpbiByb3cua2V5cygpIGVsc2UgIltdIgogICAgICAgICAgICApCiAgICAgICAgKQogICAgICAg
IGlmIGFzc2lnbmVkX2lwczoKICAgICAgICAgICAgdjRfYmluZCA9IG5leHQoKGlwIGZvciBpcCBp
biBhc3NpZ25lZF9pcHMgaWYgaXBhZGRyZXNzLmlwX2FkZHJlc3MoaXApLnZlcnNpb24gPT0gNCks
IE5vbmUpCiAgICAgICAgICAgIHY2X2JpbmQgPSBuZXh0KChpcCBmb3IgaXAgaW4gYXNzaWduZWRf
aXBzIGlmIGlwYWRkcmVzcy5pcF9hZGRyZXNzKGlwKS52ZXJzaW9uID09IDYpLCBOb25lKQogICAg
ICAgICAgICBpZiB2NF9iaW5kIG9yIHY2X2JpbmQ6CiAgICAgICAgICAgICAgICBvdXRfdGFnID0g
ZiJzYi1vdXQte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgICAgICAgICBv
dXRfb2JqOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHsidHlwZSI6ICJkaXJlY3QiLCAidGFnIjogb3V0
X3RhZ30KICAgICAgICAgICAgICAgIGlmIHY0X2JpbmQ6CiAgICAgICAgICAgICAgICAgICAgb3V0
X29ialsiaW5ldDRfYmluZF9hZGRyZXNzIl0gPSB2NF9iaW5kCiAgICAgICAgICAgICAgICBpZiB2
Nl9iaW5kOgogICAgICAgICAgICAgICAgICAgIG91dF9vYmpbImluZXQ2X2JpbmRfYWRkcmVzcyJd
ID0gdjZfYmluZAogICAgICAgICAgICAgICAgY3VzdG9tX291dGJvdW5kcy5hcHBlbmQob3V0X29i
aikKICAgICAgICAgICAgICAgIGN1c3RvbV9yb3V0ZV9ydWxlcy5hcHBlbmQoeyJpbmJvdW5kIjog
aW5ib3VuZF90YWdzLCAib3V0Ym91bmQiOiBvdXRfdGFnfSkKICAgIG91dF9yb3V0ZXNfcGF0aCA9
IENPTkZfRElSIC8gT1VUQk9VTkRfUk9VVEVTX0NPTkZfTkFNRQogICAgaWYgY3VzdG9tX291dGJv
dW5kczoKICAgICAgICBleHBlY3RlZC5hZGQob3V0X3JvdXRlc19wYXRoKQogICAgICAgIGF0b21p
Y193cml0ZSgKICAgICAgICAgICAgb3V0X3JvdXRlc19wYXRoLAogICAgICAgICAgICBqc29uLmR1
bXBzKAogICAgICAgICAgICAgICAgeyJvdXRib3VuZHMiOiBjdXN0b21fb3V0Ym91bmRzLCAicm91
dGUiOiB7InJ1bGVzIjogY3VzdG9tX3JvdXRlX3J1bGVzfX0sCiAgICAgICAgICAgICAgICBlbnN1
cmVfYXNjaWk9RmFsc2UsCiAgICAgICAgICAgICAgICBpbmRlbnQ9MiwKICAgICAgICAgICAgKQog
ICAgICAgICAgICArICJcbiIsCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBvdXRfcm91dGVz
X3BhdGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKICAgIGZvciBwYXR0ZXJuIGluIE1BTkFHRURf
Q09ORl9HTE9CUzoKICAgICAgICBmb3IgcGF0aCBpbiBDT05GX0RJUi5nbG9iKHBhdHRlcm4pOgog
ICAgICAgICAgICBpZiBwYXRoIG5vdCBpbiBleHBlY3RlZDoKICAgICAgICAgICAgICAgIHBhdGgu
dW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKCgpkZWYgbG9ja19iYXNlX2luYm91bmQocHJvdG9jb2w6
IHN0cikgLT4gTm9uZToKICAgICIiIk1ha2UgYW4gb3JpZ2luYWwgcHJvdG9jb2wgaW5ib3VuZCBh
biBpbnRlcm5hbC1vbmx5IHRlbXBsYXRlLgoKICAgIFRoaXMgaW52YWxpZGF0ZXMgY2FjaGVkIGxl
Z2FjeSBwdWJsaWMgbm9kZXM6IHVzZXItc3BlY2lmaWMgaW5ib3VuZHMgYXJlCiAgICB0aGUgb25s
eSBtYW5hZ2VkIHByb3RvY29sIGVuZHBvaW50cyByZWFjaGFibGUgZnJvbSB0aGUgSW50ZXJuZXQu
CiAgICAiIiIKICAgIGlmIHByb3RvY29sID09ICJoeXN0ZXJpYTIiOgogICAgICAgIHBhdGgsIGlu
Ym91bmQgPSBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAgICBlbHNlOgogICAgICAgIHJlc3VsdCA9
IGZpbmRfYmFzZV90dWljX2NvbmZpZygpCiAgICAgICAgaWYgcmVzdWx0IGlzIE5vbmU6CiAgICAg
ICAgICAgIHJldHVybgogICAgICAgIHBhdGgsIGluYm91bmQgPSByZXN1bHQKICAgIGlmIGluYm91
bmQuZ2V0KCJsaXN0ZW4iKSA9PSAiMTI3LjAuMC4xIjoKICAgICAgICByZXR1cm4KICAgIGRhdGEg
PSBqc29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpKQogICAgZm9yIGNh
bmRpZGF0ZSBpbiBkYXRhLmdldCgiaW5ib3VuZHMiLCBbXSk6CiAgICAgICAgaWYgY2FuZGlkYXRl
LmdldCgidHlwZSIpID09IHByb3RvY29sIGFuZCBjYW5kaWRhdGUuZ2V0KCJ0YWciKSA9PSBpbmJv
dW5kLmdldCgidGFnIik6CiAgICAgICAgICAgIGNhbmRpZGF0ZVsibGlzdGVuIl0gPSAiMTI3LjAu
MC4xIgogICAgICAgICAgICBhdG9taWNfd3JpdGUocGF0aCwganNvbi5kdW1wcyhkYXRhLCBlbnN1
cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIpCiAgICAgICAgICAgIHJldHVybgogICAg
cmFpc2UgTWFuYWdlckVycm9yKGYi5peg5rOV6ZSB5a6a5Z+656GAIHtwcm90b2NvbH0g5YWl56uZ
77yae3BhdGh9IikKCgpkZWYgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkgLT4gTm9uZToKICAgIGxv
Y2tfYmFzZV9pbmJvdW5kKCJoeXN0ZXJpYTIiKQoKCmRlZiBsb2NrX2Jhc2VfdHVpY19pbmJvdW5k
KCkgLT4gTm9uZToKICAgIGxvY2tfYmFzZV9pbmJvdW5kKCJ0dWljIikKCgpkZWYgaXNfcG9ydF9h
dmFpbGFibGUocG9ydDogaW50KSAtPiBib29sOgogICAgd2l0aCBzb2NrZXQuc29ja2V0KHNvY2tl
dC5BRl9JTkVUNiwgc29ja2V0LlNPQ0tfREdSQU0pIGFzIHNvY2s6CiAgICAgICAgdHJ5OgogICAg
ICAgICAgICBzb2NrLnNldHNvY2tvcHQoc29ja2V0LklQUFJPVE9fSVBWNiwgc29ja2V0LklQVjZf
VjZPTkxZLCAwKQogICAgICAgICAgICBzb2NrLmJpbmQoKCI6OiIsIHBvcnQpKQogICAgICAgICAg
ICByZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICByZXR1cm4g
RmFsc2UKCgpkZWYgYWxsb2NhdGVfcG9ydChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGlu
dDoKICAgIHVzZWQgPSB7CiAgICAgICAgdmFsdWUKICAgICAgICBmb3Igcm93IGluIGNvbm4uZXhl
Y3V0ZSgiU0VMRUNUIHBvcnQsdHVpY19wb3J0IEZST00gdXNlcnMiKQogICAgICAgIGZvciB2YWx1
ZSBpbiByb3cKICAgICAgICBpZiB2YWx1ZQogICAgfQogICAgZm9yIHBvcnQgaW4gcmFuZ2UoUE9S
VF9NSU4sIFBPUlRfTUFYICsgMSk6CiAgICAgICAgaWYgcG9ydCBub3QgaW4gdXNlZCBhbmQgaXNf
cG9ydF9hdmFpbGFibGUocG9ydCk6CiAgICAgICAgICAgIHJldHVybiBwb3J0CiAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoZiJ7UE9SVF9NSU59LXtQT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55So
IFVEUCDnq6/lj6PjgIIiKQoKCmRlZiBhbGxvY2F0ZV90dWljX3BvcnQoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZhbHVlCiAgICAgICAgZm9y
IHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9ydCBGUk9NIHVzZXJzIikK
ICAgICAgICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUKICAgIH0KICAgIGZvciBw
b3J0IGluIHJhbmdlKFRVSUNfUE9SVF9NSU4sIFRVSUNfUE9SVF9NQVggKyAxKToKICAgICAgICBp
ZiBwb3J0IG5vdCBpbiB1c2VkIGFuZCBpc19wb3J0X2F2YWlsYWJsZShwb3J0KToKICAgICAgICAg
ICAgcmV0dXJuIHBvcnQKICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntUVUlDX1BPUlRfTUlOfS17
VFVJQ19QT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55SoIFRVSUMgVURQIOerr+WPo+OAgiIp
CgoKZGVmIGVuc3VyZV90dWljX3BvcnRzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9v
bDoKICAgICIiIkFsbG9jYXRlIFRVSUMgcG9ydHMgbGF6aWx5IHNvIGV4aXN0aW5nIEh5c3Rlcmlh
Mi1vbmx5IGRhdGFiYXNlcyBtaWdyYXRlIHNhZmVseS4iIiIKICAgIGlmIGZpbmRfYmFzZV90dWlj
X2NvbmZpZygpIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBjaGFuZ2VkID0gRmFs
c2UKICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJF
IHR1aWNfcG9ydD0wIE9SREVSIEJZIGlkIikuZmV0Y2hhbGwoKToKICAgICAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIHR1aWNfcG9ydD0/LHVwZGF0ZWRfYXQ9
PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgKGFsbG9jYXRlX3R1aWNfcG9ydChjb25uKSwgbm93
X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBjaGFuZ2VkID0gVHJ1ZQogICAg
aWYgY2hhbmdlZDoKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiB1
c2VyX3BvcnRzKHJvdzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVfc3RhbGVfdHVpYzogYm9vbCA9
IEZhbHNlKSAtPiBsaXN0W2ludF06CiAgICBwb3J0cyA9IFtyb3dbInBvcnQiXV0KICAgIGlmIHJv
d1sidHVpY19wb3J0Il0gYW5kIChpbmNsdWRlX3N0YWxlX3R1aWMgb3IgZmluZF9iYXNlX3R1aWNf
Y29uZmlnKCkgaXMgbm90IE5vbmUpOgogICAgICAgIHBvcnRzLmFwcGVuZChyb3dbInR1aWNfcG9y
dCJdKQogICAgcmV0dXJuIHBvcnRzCgoKZGVmIGZpcmV3YWxsX2JhY2tlbmQoKSAtPiBzdHI6CiAg
ICBpZiBjb21tYW5kX2V4aXN0cygidWZ3Iik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsidWZ3Iiwg
InN0YXR1cyJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmIHJlLnNlYXJj
aChyIl5TdGF0dXM6XHMrYWN0aXZlIiwgcmVzdWx0LnN0ZG91dCwgcmUuTVVMVElMSU5FIHwgcmUu
SUdOT1JFQ0FTRSk6CiAgICAgICAgICAgIHJldHVybiAidWZ3IgogICAgaWYgY29tbWFuZF9leGlz
dHMoImZpcmV3YWxsLWNtZCIpOgogICAgICAgIHJlc3VsdCA9IHJ1bihbImZpcmV3YWxsLWNtZCIs
ICItLXN0YXRlIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgaWYgcmVzdWx0
LnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgcmV0dXJuICJmaXJld2FsbGQiCiAgICByZXR1
cm4gImlwdGFibGVzIgoKCmRlZiBmaXJld2FsbF9vcGVuKHBvcnQ6IGludCkgLT4gTm9uZToKICAg
IGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxfYmFja2Vu
ZCgpCiAgICBpZiBiYWNrZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICJhbGxvdyIs
IGYie3BvcnR9L3VkcCIsICJjb21tZW50IiwgZiJTaW5nLWJveCBtdWx0aS11c2VyIHtwb3J0fSJd
LCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9PSAiZmlyZXdhbGxkIjoKICAgICAgICBy
dW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1YmxpYyIsIGYiLS1hZGQtcG9ydD17cG9ydH0v
dWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihbImZpcmV3YWxs
LWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsc2U6CiAgICAgICAgZm9yIHRv
b2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICAgICAgaWYgbm90IGNvbW1h
bmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgY29t
bWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0iCiAgICAgICAgICAgIHJ1bGUgPSBb
IklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLCAiLW0iLCAiY29tbWVu
dCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAiQUNDRVBUIl0KICAgICAgICAgICAgaWYg
cnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAg
ICAgICAgICAgICAgICBydW4oW3Rvb2wsICItQSIsICpydWxlXSwgY2hlY2s9RmFsc2UpCgoKZGVm
IGZpcmV3YWxsX2Nsb3NlKHBvcnQ6IGludCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAg
ICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxfYmFja2VuZCgpCiAgICBpZiBiYWNrZW5k
ID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICItLWZvcmNlIiwgImRlbGV0ZSIsICJhbGxv
dyIsIGYie3BvcnR9L3VkcCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9PSAiZmly
ZXdhbGxkIjoKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1YmxpYyIsIGYi
LS1yZW1vdmUtcG9ydD17cG9ydH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNlKQog
ICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAg
IGVsc2U6CiAgICAgICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAg
ICAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAgY29u
dGludWUKICAgICAgICAgICAgY29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0i
CiAgICAgICAgICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwgc3Ry
KHBvcnQpLCAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAiQUND
RVBUIl0KICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoNjQpOgogICAgICAgICAgICAgICAgaWYg
cnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAg
ICAgICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1EIiwg
KnJ1bGVdLCBjaGVjaz1GYWxzZSkKCgpkZWYgZW5zdXJlX2NoYWluKHRvb2w6IHN0ciwgY2hhaW46
IHN0ciwgaG9vazogc3RyKSAtPiBOb25lOgogICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wp
OgogICAgICAgIHJldHVybgogICAgaWYgcnVuKFt0b29sLCAiLW5MIiwgY2hhaW5dLCBjaGVjaz1G
YWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJ1bihbdG9vbCwgIi1OIiwgY2hhaW5dKQog
ICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5y
ZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcnVuKFt0b29sLCAiLUkiLCBob29rLCAiMSIsICItaiIs
IGNoYWluXSkKICAgIHJ1bihbdG9vbCwgIi1GIiwgY2hhaW5dKQoKCmRlZiBzeW5jX2NvdW50ZXJf
cnVsZXMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgdXNlcnMgPSBhY3Rp
dmVfdXNlcnMoY29ubikKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6
CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51
ZQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX0lOLCAiSU5QVVQiKQogICAgICAg
IGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX09VVCwgIk9VVFBVVCIpCiAgICAgICAgZm9yIHJv
dyBpbiB1c2VyczoKICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAg
ICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAiLUEiLCBDT1VOVEVS
X0lOLCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBzdHIocG9ydCksCiAgICAgICAgICAgICAgICAg
ICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgZiJ7Q09VTlRFUl9QUkVGSVh9Ontyb3db
J2lkJ119OnVwIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAgICAgICAgICBdKQogICAgICAgICAg
ICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAiLUEiLCBDT1VOVEVSX09VVCwg
Ii1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHBvcnQpLAogICAgICAgICAgICAgICAgICAgICIt
bSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGYie0NPVU5URVJfUFJFRklYfTp7cm93WydpZCdd
fTpkb3duIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAgICAgICAgICBdKQogICAgY29ubi5leGVj
dXRlKCJVUERBVEUgdXNlcnMgU0VUIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCwgbGFzdF9kb3dubG9h
ZF9jb3VudGVyPTAgV0hFUkUgZW5hYmxlZD0xIikKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgcmVt
b3ZlX2NvdW50ZXJfcnVsZXMoKSAtPiBOb25lOgogICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIs
ICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGhvb2ssIGNoYWluIGluICgoIklOUFVUIiwgQ09V
TlRFUl9JTiksICgiT1VUUFVUIiwgQ09VTlRFUl9PVVQpKToKICAgICAgICAgICAgZm9yIF8gaW4g
cmFuZ2UoNjQpOgogICAgICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoi
LCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICAg
ICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1EIiwgaG9vaywgIi1qIiwgY2hh
aW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVuKFt0b29sLCAiLUYiLCBjaGFpbl0sIGNo
ZWNrPUZhbHNlKQogICAgICAgICAgICBydW4oW3Rvb2wsICItWCIsIGNoYWluXSwgY2hlY2s9RmFs
c2UpCgoKZGVmIGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKSAtPiBzdHIgfCBOb25lOgogICAg
aWYgRFJZX1JVTiBvciBub3QgY29tbWFuZF9leGlzdHMoImlwIik6CiAgICAgICAgcmV0dXJuIE5v
bmUKICAgIGZvciBjbWQgaW4gKFsiaXAiLCAicm91dGUiLCAic2hvdyIsICJkZWZhdWx0Il0sIFsi
aXAiLCAiLTYiLCAicm91dGUiLCAic2hvdyIsICJkZWZhdWx0Il0pOgogICAgICAgIHJlcyA9IHJ1
bihjbWQsIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgbWF0Y2ggPSByZS5zZWFy
Y2gociJcYmRldlxzKyhbXlxzXSspIiwgcmVzLnN0ZG91dCkKICAgICAgICBpZiBtYXRjaCBhbmQg
SUZBQ0VfUkUuZnVsbG1hdGNoKG1hdGNoLmdyb3VwKDEpKToKICAgICAgICAgICAgcmV0dXJuIG1h
dGNoLmdyb3VwKDEpCiAgICByZXR1cm4gTm9uZQoKCmRlZiB0Y19zdXBwb3J0ZWQoKSAtPiBib29s
OgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHJldHVybiBjb21tYW5k
X2V4aXN0cygidGMiKSBhbmQgY29tbWFuZF9leGlzdHMoImlwIikgYW5kIGRlZmF1bHRfbmV0d29y
a19pbnRlcmZhY2UoKSBpcyBub3QgTm9uZQoKCmRlZiByZW1vdmVfdHVpY190Y19saW1pdHMoKSAt
PiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGZvciB0b29sIGluICgi
aXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRv
b2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZvciBfIGluIHJhbmdlKDY0KToKICAg
ICAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1DIiwgIk9VVFBVVCIsICIt
aiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAg
ICAgICAgICAgICBicmVhawogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAi
LUQiLCAiT1VUUFVUIiwgIi1qIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICAg
ICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1GIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hl
Y2s9RmFsc2UpCiAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1YIiwgVENfTUFO
R0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICBpZmFjZSA9IGRlZmF1bHRfbmV0d29ya19pbnRl
cmZhY2UoKQogICAgaWYgaWZhY2UgYW5kIGNvbW1hbmRfZXhpc3RzKCJ0YyIpOgogICAgICAgIGN1
ciA9IHJ1bihbInRjIiwgInFkaXNjIiwgInNob3ciLCAiZGV2IiwgaWZhY2VdLCBjaGVjaz1GYWxz
ZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmICJxZGlzYyBodGIgMToiIGluIGN1ci5zdGRvdXQ6
CiAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImRlbCIsICJkZXYiLCBpZmFjZSwgInJv
b3QiXSwgY2hlY2s9RmFsc2UpCgoKZGVmIHN5bmNfcW9zX2FuZF90Y19saW1pdHMoY29ubjogc3Fs
aXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgIiIiQXBwbHkgMy10aWVyIEhUQiArIHByaW8g
MC8xLzIgKyBmcV9jb2RlbCBRb1MgYWNyb3NzIEh5Mi9UVUlDIHBvcnRzIChvciBUVUlDLW9ubHkg
Y2FwcyB3aGVuIFFvUyBpcyBvZmYpLiIiIgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4K
ICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAgICBpZiBxb3NfZW5hYmxlZChjb25uKToK
ICAgICAgICBpZmFjZSA9IGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKQogICAgICAgIGlmIG5v
dCBpZmFjZSBvciBub3QgY29tbWFuZF9leGlzdHMoInRjIik6CiAgICAgICAgICAgIHJldHVybgog
ICAgICAgIHRvdGFsID0gcW9zX3RvdGFsX21icHMoY29ubikKICAgICAgICBhZG1pbl91c2VycyA9
IFtyb3cgZm9yIHJvdyBpbiB1c2VycyBpZiByb3dbImlzX2FkbWluIl1dCiAgICAgICAgdmlwX3Vz
ZXJzID0gWwogICAgICAgICAgICByb3cgZm9yIHJvdyBpbiB1c2VycwogICAgICAgICAgICBpZiBu
b3Qgcm93WyJpc19hZG1pbiJdCiAgICAgICAgICAgIGFuZCAocm93WyJwcmlvcml0eSJdIGlmICJw
cmlvcml0eSIgaW4gcm93LmtleXMoKSBlbHNlICJzdGFuZGFyZCIpID09ICJ2aXAiCiAgICAgICAg
XQogICAgICAgIHN0ZF91c2VycyA9IFsKICAgICAgICAgICAgcm93IGZvciByb3cgaW4gdXNlcnMK
ICAgICAgICAgICAgaWYgbm90IHJvd1siaXNfYWRtaW4iXQogICAgICAgICAgICBhbmQgKHJvd1si
cHJpb3JpdHkiXSBpZiAicHJpb3JpdHkiIGluIHJvdy5rZXlzKCkgZWxzZSAic3RhbmRhcmQiKSAh
PSAidmlwIgogICAgICAgIF0KICAgICAgICB3ZWlnaHRzID0gcW9zX3dlaWdodHNfZm9yKHFvc19w
cm9maWxlKGNvbm4pKQogICAgICAgIHN5c19yYXRlID0gbWF4KDEwLCB0b3RhbCAvLyAxMCkKICAg
ICAgICBhZG1pbl9yYXRlID0gbWF4KDEsICh0b3RhbCAqIHdlaWdodHNbImFkbWluIl0pIC8vIDEw
MCkKICAgICAgICB2aXBfcmF0ZSA9IG1heCgxLCAodG90YWwgKiB3ZWlnaHRzWyJ2aXAiXSkgLy8g
MTAwKQogICAgICAgIHN0ZF9yYXRlID0gbWF4KDEsIHRvdGFsIC0gYWRtaW5fcmF0ZSAtIHZpcF9y
YXRlKQoKICAgICAgICBtYXJrX3J1bGVzOiBsaXN0W3R1cGxlW2xpc3RbaW50XSwgc3RyXV0gPSBb
XQogICAgICAgIGFkbWluX3BvcnRzOiBsaXN0W2ludF0gPSBbXQogICAgICAgIGZvciByb3cgaW4g
YWRtaW5fdXNlcnM6CiAgICAgICAgICAgIGFkbWluX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJv
dykpCiAgICAgICAgaWYgYWRtaW5fcG9ydHM6CiAgICAgICAgICAgIG1hcmtfcnVsZXMuYXBwZW5k
KChhZG1pbl9wb3J0cywgIjB4MjAwMCIpKQogICAgICAgIGZvciBpZHgsIHJvdyBpbiBlbnVtZXJh
dGUodmlwX3VzZXJzKToKICAgICAgICAgICAgbWFya19ydWxlcy5hcHBlbmQoKHVzZXJfcG9ydHMo
cm93KSwgZiIweHsweDIxMDAgKyBpZHg6eH0iKSkKICAgICAgICBmb3IgaWR4LCByb3cgaW4gZW51
bWVyYXRlKHN0ZF91c2Vycyk6CiAgICAgICAgICAgIG1hcmtfcnVsZXMuYXBwZW5kKCh1c2VyX3Bv
cnRzKHJvdyksIGYiMHh7MHgyMjAwICsgaWR4Onh9IikpCgogICAgICAgIGZvciB0b29sIGluICgi
aXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0
cyh0b29sKToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGlmIHJ1bihbdG9v
bCwgIi10IiwgIm1hbmdsZSIsICItTiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5y
ZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUi
LCAiLUYiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgaWYgcnVu
KFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1DIiwgIk9VVFBVVCIsICItaiIsIFRDX01BTkdMRV9D
SEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBydW4o
W3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUkiLCAiT1VUUFVUIiwgIjEiLCAiLWoiLCBUQ19NQU5H
TEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgZm9yIHBvcnRzLCBtYXJrX2hleCBp
biBtYXJrX3J1bGVzOgogICAgICAgICAgICAgICAgZm9yIHBvcnQgaW4gcG9ydHM6CiAgICAgICAg
ICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgICAgICBbCiAgICAgICAgICAgICAg
ICAgICAgICAgICAgICB0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1BIiwgVENfTUFOR0xFX0NIQUlO
LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3Ry
KHBvcnQpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIi1qIiwgIk1BUksiLCAiLS1zZXQt
bWFyayIsIG1hcmtfaGV4LAogICAgICAgICAgICAgICAgICAgICAgICBdLAogICAgICAgICAgICAg
ICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICAgICApCgogICAgICAgIHJ1
bihbInRjIiwgInFkaXNjIiwgImRlbCIsICJkZXYiLCBpZmFjZSwgInJvb3QiXSwgY2hlY2s9RmFs
c2UpCiAgICAgICAgaWYgcnVuKFsidGMiLCAicWRpc2MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAi
cm9vdCIsICJoYW5kbGUiLCAiMToiLCAiaHRiIiwgImRlZmF1bHQiLCAiOTkiXSwgY2hlY2s9RmFs
c2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcmVtb3ZlX3R1aWNfdGNfbGltaXRzKCkK
ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgcnVuKAogICAgICAgICAgICBbInRjIiwgImNsYXNz
IiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJjbGFzc2lkIiwgIjE6MSIs
ICJodGIiLCAicmF0ZSIsIGYie3RvdGFsfW1iaXQiLCAiY2VpbCIsIGYie3RvdGFsfW1iaXQiXSwK
ICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQogICAgICAgIHJ1bigKICAgICAgICAg
ICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToxIiwg
ImNsYXNzaWQiLCAiMTo5OSIsICJodGIiLCAicHJpbyIsICIwIiwgInJhdGUiLCBmIntzeXNfcmF0
ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0sCiAgICAgICAgICAgIGNoZWNrPUZhbHNl
LAogICAgICAgICkKICAgICAgICAjIFRpZXIgMDogQWRtaW4gKHByaW8gMCkKICAgICAgICBydW4o
CiAgICAgICAgICAgIFsidGMiLCAiY2xhc3MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50
IiwgIjE6MSIsICJjbGFzc2lkIiwgIjE6MTAiLCAiaHRiIiwgInByaW8iLCAiMCIsICJyYXRlIiwg
ZiJ7YWRtaW5fcmF0ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0sCiAgICAgICAgICAg
IGNoZWNrPUZhbHNlLAogICAgICAgICkKICAgICAgICBydW4oWyJ0YyIsICJxZGlzYyIsICJhZGQi
LCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToxMCIsICJoYW5kbGUiLCAiMTA6IiwgImZxX2Nv
ZGVsIl0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bigKICAgICAgICAgICAgWyJ0YyIsICJmaWx0
ZXIiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6IiwgInByb3RvY29sIiwgImFs
bCIsICJwcmlvIiwgIjEiLCAiaGFuZGxlIiwgIjB4MjAwMCIsICJmdyIsICJmbG93aWQiLCAiMTox
MCJdLAogICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICApCiAgICAgICAgIyBUaWVyIDE6
IFZJUCBwb29sIChwcmlvIDEpCiAgICAgICAgcnVuKAogICAgICAgICAgICBbInRjIiwgImNsYXNz
IiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOjEiLCAiY2xhc3NpZCIsICIxOjIw
IiwgImh0YiIsICJwcmlvIiwgIjEiLCAicmF0ZSIsIGYie3ZpcF9yYXRlfW1iaXQiLCAiY2VpbCIs
IGYie3RvdGFsfW1iaXQiXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQogICAg
ICAgIGlmIHZpcF91c2VyczoKICAgICAgICAgICAgcGVyX3ZpcF9yYXRlID0gbWF4KDEsIHZpcF9y
YXRlIC8vIGxlbih2aXBfdXNlcnMpKQogICAgICAgICAgICBmb3IgaWR4LCByb3cgaW4gZW51bWVy
YXRlKHZpcF91c2Vycyk6CiAgICAgICAgICAgICAgICBtaW5vciA9IDB4MTAwICsgaWR4CiAgICAg
ICAgICAgICAgICBjbGFzc19pZCA9IGYiMTp7bWlub3I6eH0iCiAgICAgICAgICAgICAgICBtYXJr
X2hleCA9IGYiMHh7MHgyMTAwICsgaWR4Onh9IgogICAgICAgICAgICAgICAgZG93bl9tYnBzID0g
aW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGluIHJvdy5rZXlzKCkgZWxzZSAw
CiAgICAgICAgICAgICAgICBjZWlsX21icHMgPSBtaW4oZG93bl9tYnBzLCB0b3RhbCkgaWYgZG93
bl9tYnBzID4gMCBlbHNlIHRvdGFsCiAgICAgICAgICAgICAgICB1c2VyX3JhdGUgPSBtaW4ocGVy
X3ZpcF9yYXRlLCBjZWlsX21icHMpCiAgICAgICAgICAgICAgICBydW4oCiAgICAgICAgICAgICAg
ICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToy
MCIsICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAicHJpbyIsICIxIiwgInJhdGUiLCBmInt1
c2VyX3JhdGV9bWJpdCIsICJjZWlsIiwgZiJ7Y2VpbF9tYnBzfW1iaXQiXSwKICAgICAgICAgICAg
ICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgIHJ1
bihbInRjIiwgInFkaXNjIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsIGNsYXNzX2lk
LCAiaGFuZGxlIiwgZiJ7bWlub3I6eH06IiwgImZxX2NvZGVsIl0sIGNoZWNrPUZhbHNlKQogICAg
ICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgIFsidGMiLCAiZmlsdGVyIiwgImFk
ZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJwcm90b2NvbCIsICJhbGwiLCAicHJp
byIsICIxIiwgImhhbmRsZSIsIG1hcmtfaGV4LCAiZnciLCAiZmxvd2lkIiwgY2xhc3NfaWRdLAog
ICAgICAgICAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICAgICAgICAgKQogICAgICAg
ICMgVGllciAyOiBTdGFuZGFyZCBwb29sIChwcmlvIDIpCiAgICAgICAgcnVuKAogICAgICAgICAg
ICBbInRjIiwgImNsYXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOjEiLCAi
Y2xhc3NpZCIsICIxOjMwIiwgImh0YiIsICJwcmlvIiwgIjIiLCAicmF0ZSIsIGYie3N0ZF9yYXRl
fW1iaXQiLCAiY2VpbCIsIGYie3RvdGFsfW1iaXQiXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2Us
CiAgICAgICAgKQogICAgICAgIGlmIHN0ZF91c2VyczoKICAgICAgICAgICAgcGVyX3N0ZF9yYXRl
ID0gbWF4KDEsIHN0ZF9yYXRlIC8vIGxlbihzdGRfdXNlcnMpKQogICAgICAgICAgICBmb3IgaWR4
LCByb3cgaW4gZW51bWVyYXRlKHN0ZF91c2Vycyk6CiAgICAgICAgICAgICAgICBtaW5vciA9IDB4
MjAwICsgaWR4CiAgICAgICAgICAgICAgICBjbGFzc19pZCA9IGYiMTp7bWlub3I6eH0iCiAgICAg
ICAgICAgICAgICBtYXJrX2hleCA9IGYiMHh7MHgyMjAwICsgaWR4Onh9IgogICAgICAgICAgICAg
ICAgZG93bl9tYnBzID0gaW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGluIHJv
dy5rZXlzKCkgZWxzZSAwCiAgICAgICAgICAgICAgICBjZWlsX21icHMgPSBtaW4oZG93bl9tYnBz
LCB0b3RhbCkgaWYgZG93bl9tYnBzID4gMCBlbHNlIHRvdGFsCiAgICAgICAgICAgICAgICB1c2Vy
X3JhdGUgPSBtaW4ocGVyX3N0ZF9yYXRlLCBjZWlsX21icHMpCiAgICAgICAgICAgICAgICBydW4o
CiAgICAgICAgICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2Us
ICJwYXJlbnQiLCAiMTozMCIsICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAicHJpbyIsICIy
IiwgInJhdGUiLCBmInt1c2VyX3JhdGV9bWJpdCIsICJjZWlsIiwgZiJ7Y2VpbF9tYnBzfW1iaXQi
XSwKICAgICAgICAgICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICkKICAg
ICAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBh
cmVudCIsIGNsYXNzX2lkLCAiaGFuZGxlIiwgZiJ7bWlub3I6eH06IiwgImZxX2NvZGVsIl0sIGNo
ZWNrPUZhbHNlKQogICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgIFsidGMi
LCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJwcm90b2Nv
bCIsICJhbGwiLCAicHJpbyIsICIxIiwgImhhbmRsZSIsIG1hcmtfaGV4LCAiZnciLCAiZmxvd2lk
IiwgY2xhc3NfaWRdLAogICAgICAgICAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICAg
ICAgICAgKQogICAgICAgIHJldHVybgoKICAgICMgUW9TIGRpc2FibGVkOiBkZWdyYWRlIHRvIHBl
ci11c2VyIFRVSUMgSFRCIGNhcHMgb25seSBmb3Igbm9uLWFkbWluIHVzZXJzIHdpdGggZG93bl9t
YnBzID4gMC4KICAgIGxpbWl0ZWQgPSBbCiAgICAgICAgcm93CiAgICAgICAgZm9yIHJvdyBpbiB1
c2VycwogICAgICAgIGlmIG5vdCByb3dbImlzX2FkbWluIl0KICAgICAgICBhbmQgcm93WyJ0dWlj
X3BvcnQiXQogICAgICAgIGFuZCAoImRvd25fbWJwcyIgaW4gcm93LmtleXMoKSBhbmQgaW50KHJv
d1siZG93bl9tYnBzIl0pID4gMCkKICAgIF0KICAgIGlmIG5vdCBsaW1pdGVkOgogICAgICAgIHJl
bW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgcmV0dXJuCiAgICBpZmFjZSA9IGRlZmF1bHRf
bmV0d29ya19pbnRlcmZhY2UoKQogICAgaWYgbm90IGlmYWNlIG9yIG5vdCBjb21tYW5kX2V4aXN0
cygidGMiKToKICAgICAgICByZXR1cm4KICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2
dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAg
ICBjb250aW51ZQogICAgICAgIGlmIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItTiIsIFRD
X01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAg
IHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItRiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNr
PUZhbHNlKQogICAgICAgIGlmIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItQyIsICJPVVRQ
VVQiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAw
OgogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUkiLCAiT1VUUFVUIiwg
IjEiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICBmb3IgaWR4
LCByb3cgaW4gZW51bWVyYXRlKGxpbWl0ZWQpOgogICAgICAgICAgICBtYXJrX2hleCA9IGYiMHh7
VENfTUFSS19CQVNFICsgaWR4Onh9IgogICAgICAgICAgICBydW4oCiAgICAgICAgICAgICAgICBb
CiAgICAgICAgICAgICAgICAgICAgdG9vbCwgIi10IiwgIm1hbmdsZSIsICItQSIsIFRDX01BTkdM
RV9DSEFJTiwKICAgICAgICAgICAgICAgICAgICAiLXAiLCAidWRwIiwgIi0tc3BvcnQiLCBzdHIo
cm93WyJ0dWljX3BvcnQiXSksCiAgICAgICAgICAgICAgICAgICAgIi1qIiwgIk1BUksiLCAiLS1z
ZXQtbWFyayIsIG1hcmtfaGV4LAogICAgICAgICAgICAgICAgXSwKICAgICAgICAgICAgICAgIGNo
ZWNrPUZhbHNlLAogICAgICAgICAgICApCiAgICBydW4oWyJ0YyIsICJxZGlzYyIsICJkZWwiLCAi
ZGV2IiwgaWZhY2UsICJyb290Il0sIGNoZWNrPUZhbHNlKQogICAgaWYgcnVuKFsidGMiLCAicWRp
c2MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicm9vdCIsICJoYW5kbGUiLCAiMToiLCAiaHRiIiwg
ImRlZmF1bHQiLCAiMSJdLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJl
bW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgcmV0dXJuCiAgICBydW4oWyJ0YyIsICJjbGFz
cyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToiLCAiY2xhc3NpZCIsICIxOjEi
LCAiaHRiIiwgInJhdGUiLCAiMTBnYml0IiwgImNlaWwiLCAiMTBnYml0Il0sIGNoZWNrPUZhbHNl
KQogICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZShsaW1pdGVkKToKICAgICAgICBkb3duX21i
cHMgPSBpbnQocm93WyJkb3duX21icHMiXSkKICAgICAgICBjbGFzc19pZCA9IGYiMTp7MHgxMCAr
IGlkeDp4fSIKICAgICAgICBtYXJrX2hleCA9IGYiMHh7VENfTUFSS19CQVNFICsgaWR4Onh9Igog
ICAgICAgIHJhdGUgPSBmIntkb3duX21icHN9bWJpdCIKICAgICAgICBydW4oCiAgICAgICAgICAg
IFsKICAgICAgICAgICAgICAgICJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJw
YXJlbnQiLCAiMToiLAogICAgICAgICAgICAgICAgImNsYXNzaWQiLCBjbGFzc19pZCwgImh0YiIs
ICJyYXRlIiwgcmF0ZSwgImNlaWwiLCByYXRlLAogICAgICAgICAgICBdLAogICAgICAgICAgICBj
aGVjaz1GYWxzZSwKICAgICAgICApCiAgICAgICAgcnVuKAogICAgICAgICAgICBbCiAgICAgICAg
ICAgICAgICAidGMiLCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIx
OiIsCiAgICAgICAgICAgICAgICAicHJvdG9jb2wiLCAiYWxsIiwgInByaW8iLCAiMSIsICJoYW5k
bGUiLCBtYXJrX2hleCwKICAgICAgICAgICAgICAgICJmdyIsICJmbG93aWQiLCBjbGFzc19pZCwK
ICAgICAgICAgICAgXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQoKCnN5bmNf
dHVpY190Y19saW1pdHMgPSBzeW5jX3Fvc19hbmRfdGNfbGltaXRzCgoKZGVmIHJlYWRfY291bnRl
cnMoKSAtPiB0dXBsZVtkaWN0W2ludCwgZGljdFtzdHIsIGludF1dLCBzZXRbdHVwbGVbaW50LCBz
dHJdXV06CiAgICBnbG9iYWwgX2xhc3RfZmFtaWx5X2NvdW50ZXJzCiAgICB0b3RhbHM6IGRpY3Rb
aW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQogICAgZmFtaWx5X3RvdGFsczogZGljdFtpbnQsIGRp
Y3Rbc3RyLCBpbnRdXSA9IHt9CiAgICBzZWVuOiBzZXRbdHVwbGVbaW50LCBzdHJdXSA9IHNldCgp
CiAgICBwYXR0ZXJuID0gcmUuY29tcGlsZShyIl5cW1swLTldKzooWzAtOV0rKVxdLiotLWNvbW1l
bnRccytcIj9TQlU6KFswLTldKyk6KHVwfGRvd24pXCI/IikKICAgIGZvciB0b29sIGluICgiaXB0
YWJsZXMtc2F2ZSIsICJpcDZ0YWJsZXMtc2F2ZSIpOgogICAgICAgIGlmIG5vdCBjb21tYW5kX2V4
aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBmYW1pbHkgPSAidjQiIGlm
IHRvb2wgPT0gImlwdGFibGVzLXNhdmUiIGVsc2UgInY2IgogICAgICAgIHJlc3VsdCA9IHJ1bihb
dG9vbCwgIi1jIiwgIi10IiwgImZpbHRlciJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQog
ICAgICAgIGZvciBsaW5lIGluIHJlc3VsdC5zdGRvdXQuc3BsaXRsaW5lcygpOgogICAgICAgICAg
ICBtYXRjaCA9IHBhdHRlcm4uc2VhcmNoKGxpbmUpCiAgICAgICAgICAgIGlmIG5vdCBtYXRjaDoK
ICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvdW50LCB1c2VyX2lkLCBkaXJl
Y3Rpb24gPSBpbnQobWF0Y2guZ3JvdXAoMSkpLCBpbnQobWF0Y2guZ3JvdXAoMikpLCBtYXRjaC5n
cm91cCgzKQogICAgICAgICAgICB0b3RhbHMuc2V0ZGVmYXVsdCh1c2VyX2lkLCB7InVwIjogMCwg
ImRvd24iOiAwfSlbZGlyZWN0aW9uXSArPSBjb3VudAogICAgICAgICAgICBmYW1pbHlfdG90YWxz
LnNldGRlZmF1bHQodXNlcl9pZCwgeyJ2NCI6IDAsICJ2NiI6IDB9KVtmYW1pbHldICs9IGNvdW50
CiAgICAgICAgICAgIHNlZW4uYWRkKCh1c2VyX2lkLCBkaXJlY3Rpb24pKQogICAgX2xhc3RfZmFt
aWx5X2NvdW50ZXJzID0gZmFtaWx5X3RvdGFscwogICAgcmV0dXJuIHRvdGFscywgc2VlbgoKCmRl
ZiB1cGRhdGVfYWNjZXNzX3N0YWNrcygKICAgIGZhbWlseV9jb3VudGVyczogZGljdFtpbnQsIGRp
Y3Rbc3RyLCBpbnRdXSwKICAgIHVzZXJfaWRzOiBsaXN0W2ludF0sCiAgICBub3c6IGZsb2F0IHwg
Tm9uZSA9IE5vbmUsCikgLT4gTm9uZToKICAgIG1vbWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYg
bm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9mZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRPV19T
RUNPTkRTCiAgICBmb3IgdWlkIGluIHVzZXJfaWRzOgogICAgICAgIGN1ciA9IGZhbWlseV9jb3Vu
dGVycy5nZXQodWlkLCB7InY0IjogMCwgInY2IjogMH0pCiAgICAgICAgY3VyX3Y0ID0gaW50KGN1
ci5nZXQoInY0IiwgMCkpCiAgICAgICAgY3VyX3Y2ID0gaW50KGN1ci5nZXQoInY2IiwgMCkpCiAg
ICAgICAgcHJldiA9IF9zdGFja19wcmV2X2NvdW50ZXJzLmdldCh1aWQpCiAgICAgICAgaWYgcHJl
diBpcyBub3QgTm9uZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0IC0gcHJldlsidjQiXSBpZiBj
dXJfdjQgPj0gcHJldlsidjQiXSBlbHNlIGN1cl92NAogICAgICAgICAgICBkdjYgPSBjdXJfdjYg
LSBwcmV2WyJ2NiJdIGlmIGN1cl92NiA+PSBwcmV2WyJ2NiJdIGVsc2UgY3VyX3Y2CiAgICAgICAg
ZWxzZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0CiAgICAgICAgICAgIGR2NiA9IGN1cl92Ngog
ICAgICAgIF9zdGFja19wcmV2X2NvdW50ZXJzW3VpZF0gPSB7InY0IjogY3VyX3Y0LCAidjYiOiBj
dXJfdjZ9CiAgICAgICAgZW50cmllcyA9IFtpdGVtIGZvciBpdGVtIGluIF9zdGFja193aW5kb3cu
Z2V0KHVpZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0b2ZmXQogICAgICAgIGlmIGR2NCA+IDAgb3Ig
ZHY2ID4gMDoKICAgICAgICAgICAgZW50cmllcy5hcHBlbmQoKG1vbWVudCwgZHY0LCBkdjYpKQog
ICAgICAgIF9zdGFja193aW5kb3dbdWlkXSA9IGVudHJpZXMKICAgICAgICBzdW1fdjQgPSBzdW0o
aXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAgICAgIHN1bV92NiA9IHN1bShpdGVtWzJd
IGZvciBpdGVtIGluIGVudHJpZXMpCiAgICAgICAgaWYgc3VtX3Y0ID4gMCBhbmQgc3VtX3Y2ID4g
MDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0gPSAiZHVhbCIKICAgICAgICBl
bGlmIHN1bV92NiA+IDA6CiAgICAgICAgICAgIF9sYXN0X2FjY2Vzc19zdGFja1t1aWRdID0gImlw
djYiCiAgICAgICAgZWxpZiBzdW1fdjQgPiAwOgogICAgICAgICAgICBfbGFzdF9hY2Nlc3Nfc3Rh
Y2tbdWlkXSA9ICJpcHY0IgoKCmRlZiBnZXRfdXNlcl9hY2Nlc3Nfc3RhY2sodXNlcl9pZDogaW50
LCBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUpIC0+IHR1cGxlW3N0ciwgc3RyXToKICAgIG1vbWVu
dCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9mZiA9
IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRTCiAgICBlbnRyaWVzID0gW2l0ZW0gZm9yIGl0
ZW0gaW4gX3N0YWNrX3dpbmRvdy5nZXQodXNlcl9pZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0b2Zm
XQogICAgaWYgdXNlcl9pZCBpbiBfc3RhY2tfd2luZG93OgogICAgICAgIF9zdGFja193aW5kb3db
dXNlcl9pZF0gPSBlbnRyaWVzCiAgICBzdW1fdjQgPSBzdW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBl
bnRyaWVzKQogICAgc3VtX3Y2ID0gc3VtKGl0ZW1bMl0gZm9yIGl0ZW0gaW4gZW50cmllcykKICAg
IGlmIHN1bV92NCA+IDAgYW5kIHN1bV92NiA+IDA6CiAgICAgICAgc3RhY2sgPSAiZHVhbCIKICAg
IGVsaWYgc3VtX3Y2ID4gMDoKICAgICAgICBzdGFjayA9ICJpcHY2IgogICAgZWxpZiBzdW1fdjQg
PiAwOgogICAgICAgIHN0YWNrID0gImlwdjQiCiAgICBlbHNlOgogICAgICAgIHN0YWNrID0gImlk
bGUiCiAgICByZXR1cm4gc3RhY2ssIF9sYXN0X2FjY2Vzc19zdGFjay5nZXQodXNlcl9pZCwgIiIp
CgoKZGVmIHJvbGxvdmVyX21vbnRobHlfdXNhZ2UoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAt
PiB0dXBsZVtib29sLCBib29sXToKICAgICIiIlJlc2V0IG1vbnRobHkgdXNhZ2Ugb25jZSB3aGVu
IHRoZSBVVEMrOCBiaWxsaW5nIGN5Y2xlIGNoYW5nZXMuCgogICAgUmV0dXJucyAocm9sbGVkX292
ZXIsIHVzZXJzX3N0YXRlX2NoYW5nZWQpLgogICAgIiIiCiAgICBjdXJyZW50ID0gY3VycmVudF9i
aWxsaW5nX2N5Y2xlKGNvbm4pCiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1ZSBG
Uk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwpKS5mZXRjaG9u
ZSgpCiAgICBwcmV2aW91cyA9IHJvd1sidmFsdWUiXSBpZiByb3cgaXMgbm90IE5vbmUgZWxzZSBj
dXJyZW50CiAgICBpZiBwcmV2aW91cyA9PSBjdXJyZW50OgogICAgICAgIHJldHVybiBGYWxzZSwg
RmFsc2UKICAgIHN0YW1wID0gbm93X2lzbygpCiAgICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9
MCxkb3dubG9hZF9ieXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0
X2Rvd25sb2FkX2NvdW50ZXI9MCx1cGRhdGVkX2F0PT8iIiIsCiAgICAgICAgKHN0YW1wLCksCiAg
ICApCiAgICAjIEF1dG8tcmVlbmFibGUgT05MWSBub24tYWRtaW4gdXNlcnMgZGlzYWJsZWQgZHVl
IHRvIHF1b3RhIHdobyBhcmUgbm90IGV4cGlyZWQuCiAgICBjdXJzb3IgPSBjb25uLmV4ZWN1dGUo
CiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTEsIGRpc2FibGVkX3JlYXNvbj0n
JywgdXBkYXRlZF9hdD0/CiAgICAgICAgICAgV0hFUkUgaXNfYWRtaW49MCBBTkQgZW5hYmxlZD0w
IEFORCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJwogICAgICAgICAgICAgQU5EIChleHBpcmVzX2F0
PScnIE9SIGV4cGlyZXNfYXQ+PT8pIiIiLAogICAgICAgIChzdGFtcCwgdG9kYXkpLAogICAgKQog
ICAgcmVlbmFibGVkID0gY3Vyc29yLnJvd2NvdW50ID4gMAogICAgY29ubi5leGVjdXRlKAogICAg
ICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAi
T04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAg
ICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgY3VycmVudCksCiAgICApCiAgICBjb25uLmNv
bW1pdCgpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHJldHVybiBUcnVlLCByZWVu
YWJsZWQKCgpkZWYgZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlv
bikgLT4gdHVwbGVbYm9vbCwgbGlzdFtpbnRdXToKICAgICIiIkVuZm9yY2UgZXhwaXJ5IGFuZCBv
dmVyLXF1b3RhIGF1dG8tZGlzYWJsZSBwb2xpY2llcyBvbiBub24tYWRtaW4gdXNlcnMuIiIiCiAg
ICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBhdXRvX2Rpc2FibGUgPSBhdXRvX2Rpc2FibGVf
b3Zlcl9xdW90YShjb25uKQogICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIGNoYW5nZWQgPSBGYWxz
ZQogICAgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRdID0gW10KICAgIGZvciByb3cgaW4gYWxsX3Vz
ZXJzKGNvbm4pOgogICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXSBvciBub3Qgcm93WyJlbmFibGVk
Il06CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaWYgaXNfdXNlcl9leHBpcmVkKHJvdywg
dG9kYXkpOgogICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBEQVRF
IHVzZXJzIFNFVCBlbmFibGVkPTAsIGRpc2FibGVkX3JlYXNvbj0nZXhwaXJlZCcsIHVwZGF0ZWRf
YXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgIChzdGFtcCwgcm93WyJpZCJdKSwKICAg
ICAgICAgICAgKQogICAgICAgICAgICBjaGFuZ2VkID0gVHJ1ZQogICAgICAgICAgICByZW1vdmVk
X3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUpKQog
ICAgICAgICAgICBjb250aW51ZQogICAgICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsg
cm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAgICAgaWYgYXV0b19kaXNhYmxlIGFuZCByb3dbInF1
b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXToKICAgICAgICAg
ICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxl
ZD0wLCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAog
ICAgICAgICAgICAgICAgKHN0YW1wLCByb3dbImlkIl0pLAogICAgICAgICAgICApCiAgICAgICAg
ICAgIGNoYW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHVzZXJf
cG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBpZiBjaGFuZ2VkOgogICAg
ICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiBjaGFuZ2VkLCByZW1vdmVkX3BvcnRzCgoKZGVm
IG1heWJlX3JlY292ZXJfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJvdzogc3FsaXRl
My5Sb3cpIC0+IGJvb2w6CiAgICAiIiJBdXRvLXJlZW5hYmxlIGEgdXNlciBkaXNhYmxlZCBieSBx
dW90YS9leHBpcnkgb25jZSB0aGUgYmxvY2tpbmcgY29uZGl0aW9uIGlzIHJlc29sdmVkLiIiIgog
ICAgaWYgcm93WyJpc19hZG1pbiJdIG9yIHJvd1siZW5hYmxlZCJdOgogICAgICAgIHJldHVybiBG
YWxzZQogICAgcmVhc29uID0gcm93WyJkaXNhYmxlZF9yZWFzb24iXQogICAgaWYgcmVhc29uIG5v
dCBpbiB7InF1b3RhIiwgImV4cGlyZWQifToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlmIGlz
X3VzZXJfZXhwaXJlZChyb3cpOgogICAgICAgIHJldHVybiBGYWxzZQogICAgdXNlZCA9IHJvd1si
dXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIG92ZXJfcXVvdGEgPSBy
b3dbInF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXQogICAg
aWYgcmVhc29uID09ICJxdW90YSIgYW5kIG92ZXJfcXVvdGE6CiAgICAgICAgcmV0dXJuIEZhbHNl
CiAgICBpZiByZWFzb24gPT0gImV4cGlyZWQiIGFuZCBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShj
b25uKSBhbmQgb3Zlcl9xdW90YToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJV
UERBVEUgdXNlcnMgU0VUIGRpc2FibGVkX3JlYXNvbj0ncXVvdGEnLCB1cGRhdGVkX2F0PT8gV0hF
UkUgaWQ9PyIsCiAgICAgICAgICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgKQog
ICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTEsIGRpc2FibGVkX3JlYXNvbj0n
JywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgIChub3dfaXNvKCksIHJvd1siaWQi
XSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBjb2xsZWN0
X3VzYWdlKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCAqLCByZW5kZXI6IGJvb2wgPSBU
cnVlLCBlbmZvcmNlX3BvbGljeTogYm9vbCA9IFRydWUKKSAtPiBOb25lOgogICAgc3RhdGVfY2hh
bmdlZCA9IEZhbHNlCiAgICByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gPSBbXQogICAgaWYgZW5m
b3JjZV9wb2xpY3k6CiAgICAgICAgX3JvbGxlZF9vdmVyLCByZWVuYWJsZWQgPSByb2xsb3Zlcl9t
b250aGx5X3VzYWdlKGNvbm4pCiAgICAgICAgaWYgcmVlbmFibGVkOgogICAgICAgICAgICBzdGF0
ZV9jaGFuZ2VkID0gVHJ1ZQogICAgY291bnRlcnMsIHNlZW4gPSByZWFkX2NvdW50ZXJzKCkKICAg
IHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAgICB1cGRhdGVfYWNjZXNzX3N0YWNrcyhfbGFz
dF9mYW1pbHlfY291bnRlcnMsIFtpbnQocm93WyJpZCJdKSBmb3Igcm93IGluIHVzZXJzXSkKICAg
IHdyb3RlX3VzYWdlID0gRmFsc2UKICAgIHRvZGF5X2NuID0gdG9kYXlfY25fc3RyKCkKICAgIGZv
ciByb3cgaW4gdXNlcnM6CiAgICAgICAgY3VycmVudCA9IGNvdW50ZXJzLmdldChyb3dbImlkIl0s
IHsidXAiOiAwLCAiZG93biI6IDB9KQogICAgICAgIG9sZF91cCA9IHJvd1sibGFzdF91cGxvYWRf
Y291bnRlciJdCiAgICAgICAgb2xkX2Rvd24gPSByb3dbImxhc3RfZG93bmxvYWRfY291bnRlciJd
CiAgICAgICAgZGVsdGFfdXAgPSBjdXJyZW50WyJ1cCJdIC0gb2xkX3VwIGlmIGN1cnJlbnRbInVw
Il0gPj0gb2xkX3VwIGVsc2UgY3VycmVudFsidXAiXQogICAgICAgIGRlbHRhX2Rvd24gPSBjdXJy
ZW50WyJkb3duIl0gLSBvbGRfZG93biBpZiBjdXJyZW50WyJkb3duIl0gPj0gb2xkX2Rvd24gZWxz
ZSBjdXJyZW50WyJkb3duIl0KICAgICAgICBpZiBkZWx0YV91cCA9PSAwIGFuZCBkZWx0YV9kb3du
ID09IDAgYW5kIGN1cnJlbnRbInVwIl0gPT0gb2xkX3VwIGFuZCBjdXJyZW50WyJkb3duIl0gPT0g
b2xkX2Rvd246CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgY29ubi5leGVjdXRlKAogICAg
ICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVwbG9hZF9ieXRlcz11cGxvYWRfYnl0ZXMrPywg
ZG93bmxvYWRfYnl0ZXM9ZG93bmxvYWRfYnl0ZXMrPywKICAgICAgICAgICAgICAgbGFzdF91cGxv
YWRfY291bnRlcj0/LCBsYXN0X2Rvd25sb2FkX2NvdW50ZXI9PywgdXBkYXRlZF9hdD0/IFdIRVJF
IGlkPT8iIiIsCiAgICAgICAgICAgIChkZWx0YV91cCwgZGVsdGFfZG93biwgY3VycmVudFsidXAi
XSwgY3VycmVudFsiZG93biJdLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgKQogICAg
ICAgIGlmIGRlbHRhX3VwID4gMCBvciBkZWx0YV9kb3duID4gMDoKICAgICAgICAgICAgY29ubi5l
eGVjdXRlKAogICAgICAgICAgICAgICAgIiIiSU5TRVJUIElOVE8gZGFpbHlfdXNhZ2UoZGF5LCB1
c2VyX2lkLCB1cGxvYWRfYnl0ZXMsIGRvd25sb2FkX2J5dGVzKQogICAgICAgICAgICAgICAgICAg
VkFMVUVTICg/LCA/LCA/LCA/KQogICAgICAgICAgICAgICAgICAgT04gQ09ORkxJQ1QoZGF5LCB1
c2VyX2lkKSBETyBVUERBVEUgU0VUCiAgICAgICAgICAgICAgICAgICAgICAgdXBsb2FkX2J5dGVz
ID0gdXBsb2FkX2J5dGVzICsgZXhjbHVkZWQudXBsb2FkX2J5dGVzLAogICAgICAgICAgICAgICAg
ICAgICAgIGRvd25sb2FkX2J5dGVzID0gZG93bmxvYWRfYnl0ZXMgKyBleGNsdWRlZC5kb3dubG9h
ZF9ieXRlcyIiIiwKICAgICAgICAgICAgICAgICh0b2RheV9jbiwgcm93WyJpZCJdLCBkZWx0YV91
cCwgZGVsdGFfZG93biksCiAgICAgICAgICAgICkKICAgICAgICB3cm90ZV91c2FnZSA9IFRydWUK
ICAgIGlmIHdyb3RlX3VzYWdlOgogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIGlmIGVuZm9yY2Vf
cG9saWN5OgogICAgICAgIGN1dG9mZl9kYXkgPSAoCiAgICAgICAgICAgIGR0LmRhdGUuZnJvbWlz
b2Zvcm1hdCh0b2RheV9jbikgLSBkdC50aW1lZGVsdGEoZGF5cz1EQUlMWV9VU0FHRV9SRVRFTlRJ
T05fREFZUykKICAgICAgICApLmlzb2Zvcm1hdCgpCiAgICAgICAgcHJ1bmVkID0gY29ubi5leGVj
dXRlKCJERUxFVEUgRlJPTSBkYWlseV91c2FnZSBXSEVSRSBkYXkgPCA/IiwgKGN1dG9mZl9kYXks
KSkKICAgICAgICBpZiBwcnVuZWQucm93Y291bnQgPiAwOgogICAgICAgICAgICBjb25uLmNvbW1p
dCgpCiAgICAgICAgZXhwZWN0ZWQgPSB7KHJvd1siaWQiXSwgZGlyZWN0aW9uKSBmb3Igcm93IGlu
IHVzZXJzIGZvciBkaXJlY3Rpb24gaW4gKCJ1cCIsICJkb3duIil9CiAgICAgICAgaWYgbm90IGV4
cGVjdGVkLmlzc3Vic2V0KHNlZW4pOgogICAgICAgICAgICBmb3Igcm93IGluIHVzZXJzOgogICAg
ICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICAgICAg
ICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgICAgICAgICAgc3luY19jb3VudGVyX3J1bGVzKGNv
bm4pCiAgICAgICAgICAgIHN5bmNfcW9zX2FuZF90Y19saW1pdHMoY29ubikKICAgICAgICBwb2xp
Y3lfY2hhbmdlZCwgcG9saWN5X3JlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNpZXMo
Y29ubikKICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoKICAgICAgICAgICAgc3RhdGVfY2hhbmdl
ZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5leHRlbmQocG9saWN5X3JlbW92ZWRf
cG9ydHMpCiAgICBpZiBzdGF0ZV9jaGFuZ2VkOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubiwg
cmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICBlbGlmIHJlbmRlciBhbmQg
YWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCgoKX3Jl
bG9hZF9sb2NhbCA9IHRocmVhZGluZy5sb2NhbCgpCl9yZWxvYWRfdGltZXJfbG9jayA9IHRocmVh
ZGluZy5Mb2NrKCkKX3JlbG9hZF90aW1lcjogdGhyZWFkaW5nLlRpbWVyIHwgTm9uZSA9IE5vbmUK
CgpkZWYgcmVsb2FkX3NpbmdfYm94KCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAgICAg
cmV0dXJuCiAgICBpZiBjb21tYW5kX2V4aXN0cygic3lzdGVtY3RsIik6CiAgICAgICAgcmVzdWx0
ID0gcnVuKFsic3lzdGVtY3RsIiwgInJlbG9hZCIsICJzaW5nLWJveCJdLCBjaGVjaz1GYWxzZSkK
ICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oWyJzeXN0
ZW1jdGwiLCAicmVzdGFydCIsICJzaW5nLWJveCJdKQogICAgZWxzZToKICAgICAgICByZXN1bHQg
PSBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmctYm94IiwgInJlbG9hZCJdLCBjaGVjaz1GYWxzZSkK
ICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oWyJyYy1z
ZXJ2aWNlIiwgInNpbmctYm94IiwgInJlc3RhcnQiXSkKCgpkZWYgc2NoZWR1bGVfZGVmZXJyZWRf
c2luZ19ib3hfcmVsb2FkKGRlbGF5X3NlY29uZHM6IGZsb2F0ID0gMC4zNSkgLT4gTm9uZToKICAg
ICIiIlJlbG9hZCBzaW5nLWJveCBzaG9ydGx5IGFmdGVyIEhUVFAgcmVzcG9uc2UgZmluaXNoZXMg
Zmx1c2hpbmcuCgogICAgV2hlbiBhbiBhZG1pbmlzdHJhdG9yIGFjY2Vzc2VzIHRoZSB3ZWIgY29u
c29sZSB0aHJvdWdoIHRoZSBWUFMncyBvd24gcHJveHksCiAgICByZWxvYWRpbmcgc2luZy1ib3gg
c3luY2hyb25vdXNseSBpbnNpZGUgYSB3cml0ZSBoYW5kbGVyIGRyb3BzIHRoZSBpbi1mbGlnaHQK
ICAgIEhUVFAgcmVzcG9uc2UgYW5kIGNhdXNlcyB0aGUgYnJvd3Nlci9wcm94eSB0byB0cmFuc3Bh
cmVudGx5IHJlcGxheSBQT1NUL0RFTEVURQogICAgcmVxdWVzdHMgKG1hbmlmZXN0aW5nIGFzIHNw
dXJpb3VzIDQwOS80MDQgZXJyb3JzKS4KICAgICIiIgogICAgZ2xvYmFsIF9yZWxvYWRfdGltZXIK
ICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCgogICAgZGVmIF9ydW5fcmVsb2FkKCkgLT4g
Tm9uZToKICAgICAgICBnbG9iYWwgX3JlbG9hZF90aW1lcgogICAgICAgIHdpdGggX3JlbG9hZF90
aW1lcl9sb2NrOgogICAgICAgICAgICBfcmVsb2FkX3RpbWVyID0gTm9uZQogICAgICAgIHRyeToK
ICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHJlbG9hZF9z
aW5nX2JveCgpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwoKICAg
IHdpdGggX3JlbG9hZF90aW1lcl9sb2NrOgogICAgICAgIGlmIF9yZWxvYWRfdGltZXIgaXMgbm90
IE5vbmU6CiAgICAgICAgICAgIF9yZWxvYWRfdGltZXIuY2FuY2VsKCkKICAgICAgICB0aW1lciA9
IHRocmVhZGluZy5UaW1lcihkZWxheV9zZWNvbmRzLCBfcnVuX3JlbG9hZCkKICAgICAgICB0aW1l
ci5kYWVtb24gPSBUcnVlCiAgICAgICAgX3JlbG9hZF90aW1lciA9IHRpbWVyCiAgICAgICAgdGlt
ZXIuc3RhcnQoKQoKCmRlZiB2YWxpZGF0ZV9hbmRfcmVsb2FkKCkgLT4gTm9uZToKICAgIGlmIERS
WV9SVU46CiAgICAgICAgcmV0dXJuCiAgICByZXN1bHQgPSBydW4oW3N0cihTSU5HX0JPWCksICJj
aGVjayIsICItQyIsIHN0cihDT05GX0RJUildLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQog
ICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
ZiJzaW5nLWJveCDphY3nva7mo4Dmn6XlpLHotKXvvJpcbntyZXN1bHQuc3RkZXJyLnN0cmlwKCl9
IikKICAgIGlmIGdldGF0dHIoX3JlbG9hZF9sb2NhbCwgImRlZmVyIiwgRmFsc2UpOgogICAgICAg
IF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IFRydWUKICAgICAgICByZXR1cm4KICAgIHJlbG9hZF9z
aW5nX2JveCgpCgoKZGVmIGFwcGx5X3J1bnRpbWUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBy
ZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gfCBOb25lID0gTm9uZSkgLT4gTm9uZToKICAgIGVuc3Vy
ZV90dWljX3BvcnRzKGNvbm4pCiAgICByZW5kZXJfaW5ib3VuZHMoY29ubikKICAgIHJlbmRlcl9z
dWJzY3JpcHRpb25zKGNvbm4pCiAgICB2YWxpZGF0ZV9hbmRfcmVsb2FkKCkKICAgIGZvciBwb3J0
IGluIHJlbW92ZWRfcG9ydHMgb3IgW106CiAgICAgICAgZmlyZXdhbGxfY2xvc2UocG9ydCkKICAg
IGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVzZXJf
cG9ydHMocm93KToKICAgICAgICAgICAgZmlyZXdhbGxfb3Blbihwb3J0KQogICAgc3luY19jb3Vu
dGVyX3J1bGVzKGNvbm4pCiAgICBzeW5jX3Fvc19hbmRfdGNfbGltaXRzKGNvbm4pCgoKZGVmIGdl
dF91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikgLT4gc3FsaXRl
My5Sb3c6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUg
dXNlcm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgTm9uZToK
ICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLfkuI3lrZjlnKjvvJp7dXNlcm5hbWV9
IikKICAgIHJldHVybiByb3cKCgpkZWYgdXNlcl9saW5rKHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0
cjoKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vdXNlci97cm93Wyd0b2tl
biddfS9jbGFzaC1jYW1wdXMtZnJlZSIKCgpBRE1JTl9MT0dJTl9UVExfU0VDT05EUyA9IDMwMApB
RE1JTl9TRVNTSU9OX1RUTF9TRUNPTkRTID0gMzAgKiA4NjQwMApBRE1JTl9TRVNTSU9OX0NPT0tJ
RSA9ICJzYl9hZG1pbl9zZXNzaW9uIgoKCmRlZiBhZG1pbl9wYWdlX2xpbmsoX3Jvdzogc3FsaXRl
My5Sb3cgfCBOb25lID0gTm9uZSkgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlwdGlvbl9i
YXNlX3VybCgpfS9hZG1pbiIKCgpkZWYgY3JlYXRlX2FkbWluX2xvZ2luX3Rva2VuKGNvbm46IHNx
bGl0ZTMuQ29ubmVjdGlvbiwgdHRsX3NlY29uZHM6IGludCA9IEFETUlOX0xPR0lOX1RUTF9TRUNP
TkRTKSAtPiBzdHI6CiAgICBub3dfdHMgPSBpbnQodGltZS50aW1lKCkpCiAgICBjb25uLmV4ZWN1
dGUoIkRFTEVURSBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSBleHBpcmVzX2F0IDw9ID8i
LCAobm93X3RzLCkpCiAgICB0b2tlbiA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5l
eGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBhZG1pbl9sb2dpbl90b2tlbnModG9rZW4sIGV4
cGlyZXNfYXQsIGNyZWF0ZWRfYXQpIFZBTFVFUyAoPywgPywgPykiLAogICAgICAgICh0b2tlbiwg
bm93X3RzICsgdHRsX3NlY29uZHMsIG5vd19pc28oKSksCiAgICApCiAgICBjb25uLmNvbW1pdCgp
CiAgICByZXR1cm4gdG9rZW4KCgpkZWYgY29uc3VtZV9hZG1pbl9sb2dpbl90b2tlbihjb25uOiBz
cWxpdGUzLkNvbm5lY3Rpb24sIHRva2VuOiBzdHIpIC0+IHN0ciB8IE5vbmU6CiAgICBpZiBub3Qg
VE9LRU5fUkUuZnVsbG1hdGNoKHRva2VuKToKICAgICAgICByZXR1cm4gTm9uZQogICAgbm93X3Rz
ID0gaW50KHRpbWUudGltZSgpKQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9s
b2dpbl90b2tlbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/IiwgKG5vd190cywpKQogICAgY29ubi5l
eGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9zZXNzaW9ucyBXSEVSRSBleHBpcmVzX2F0IDw9ID8i
LCAobm93X3RzLCkpCiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB0b2tl
biBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSB0b2tlbj0/IEFORCBleHBpcmVzX2F0ID4g
PyIsCiAgICAgICAgKHRva2VuLCBub3dfdHMpLAogICAgKS5mZXRjaG9uZSgpCiAgICBpZiByb3cg
aXMgTm9uZToKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgcmV0dXJuIE5vbmUKICAgIGNv
bm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9naW5fdG9rZW5zIFdIRVJFIHRva2VuPT8i
LCAodG9rZW4sKSkKICAgIHNlc3Npb25faWQgPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgIGNv
bm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gYWRtaW5fc2Vzc2lvbnMoc2Vzc2lvbl9p
ZCwgZXhwaXJlc19hdCwgY3JlYXRlZF9hdCkgVkFMVUVTICg/LCA/LCA/KSIsCiAgICAgICAgKHNl
c3Npb25faWQsIG5vd190cyArIEFETUlOX1NFU1NJT05fVFRMX1NFQ09ORFMsIG5vd19pc28oKSks
CiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gc2Vzc2lvbl9pZAoKCmRlZiBpc192
YWxpZF9hZG1pbl9zZXNzaW9uKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgc2Vzc2lvbl9pZDog
c3RyKSAtPiBib29sOgogICAgaWYgbm90IHNlc3Npb25faWQgb3Igbm90IFRPS0VOX1JFLmZ1bGxt
YXRjaChzZXNzaW9uX2lkKToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIG5vd190cyA9IGludCh0
aW1lLnRpbWUoKSkKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIDEgRlJP
TSBhZG1pbl9zZXNzaW9ucyBXSEVSRSBzZXNzaW9uX2lkPT8gQU5EIGV4cGlyZXNfYXQgPiA/IiwK
ICAgICAgICAoc2Vzc2lvbl9pZCwgbm93X3RzKSwKICAgICkuZmV0Y2hvbmUoKQogICAgcmV0dXJu
IHJvdyBpcyBub3QgTm9uZQoKCmRlZiByZXZva2VfYWRtaW5fc2Vzc2lvbihjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIHNlc3Npb25faWQ6IHN0cikgLT4gTm9uZToKICAgIGlmIHNlc3Npb25faWQg
YW5kIFRPS0VOX1JFLmZ1bGxtYXRjaChzZXNzaW9uX2lkKToKICAgICAgICBjb25uLmV4ZWN1dGUo
IkRFTEVURSBGUk9NIGFkbWluX3Nlc3Npb25zIFdIRVJFIHNlc3Npb25faWQ9PyIsIChzZXNzaW9u
X2lkLCkpCiAgICAgICAgY29ubi5jb21taXQoKQoKCmRlZiBhZG1pbl9sb2dpbl9saW5rKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3RyOgogICAgdG9rZW4gPSBjcmVhdGVfYWRtaW5fbG9n
aW5fdG9rZW4oY29ubikKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vYWRt
aW4vbG9naW4ve3Rva2VufSIKCgpkZWYgY21kX2xvZ2luX3VybChjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICByb3cgPSBjb25u
LmV4ZWN1dGUoIlNFTEVDVCB1c2VybmFtZSBGUk9NIHVzZXJzIFdIRVJFIGlzX2FkbWluPTEgT1JE
RVIgQlkgaWQgTElNSVQgMSIpLmZldGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAg
IHJhaXNlIE1hbmFnZXJFcnJvcigi5bCa5pyq5Yib5bu6566h55CG5ZGY6LSm5Y+377yM6K+35YWI
6L+Q6KGMIHNiLXVzZXIgYWRkIGFkbWluIDDjgIIiKQogICAgbG9naW5fdXJsID0gYWRtaW5fbG9n
aW5fbGluayhjb25uKQogICAgcHJpbnQoZiLkuIDmrKHmgKfnmbvlvZXpk77mjqXvvIg1IOWIhumS
n+WGheacieaViO+8jOeCueWHu+S4gOasoeWNs+S9nOW6n++8ie+8mntsb2dpbl91cmx9IikKICAg
IHByaW50KGYi55m75b2V5oiQ5Yqf5ZCO5Zu65a6a6K6/6Zeu5Zyw5Z2A77yIMzAg5aSp5YWN5a+G
77yJ77yae2FkbWluX3BhZ2VfbGluaygpfSIpCgoKZGVmIGNtZF9pbml0KGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGZpbmRf
YmFzZV9oeTJfY29uZmlnKCkKICAgIGJhc2VfcHJveHlfbGluZXMoKQogICAgc3Vic2NyaXB0aW9u
X2Jhc2VfdXJsKCkKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICBsb2NrX2Jhc2VfaHky
X2luYm91bmQoKQogICAgbG9ja19iYXNlX3R1aWNfaW5ib3VuZCgpCiAgICBpZiBub3QgRFJZX1JV
TiBhbmQgbm90IGNvbW1hbmRfZXhpc3RzKCJpcHRhYmxlcy1zYXZlIik6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLmnKrmib7liLAgaXB0YWJsZXMtc2F2Ze+8jOaXoOazlei/m+ihjOaMieeU
qOaIt+a1gemHj+e7n+iuoeOAgiIpCiAgICBVU0VSU19ESVIubWtkaXIocGFyZW50cz1UcnVlLCBl
eGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoVVNFUlNfRElSLCAwbzcwMCkKICAgIGlmIGFsbF91
c2Vycyhjb25uKToKICAgICAgICByZW5kZXJfaW5ib3VuZHMoY29ubikKICAgICAgICByZW5kZXJf
c3Vic2NyaXB0aW9ucyhjb25uKQogICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNlcnMoY29ubik6CiAg
ICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICBmaXJld2FsbF9v
cGVuKHBvcnQpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHN5bmNfcW9zX2FuZF90
Y19saW1pdHMoY29ubikKICAgIHZhbGlkYXRlX2FuZF9yZWxvYWQoKQogICAgcHJpbnQoZiLlpJrn
lKjmiLfmlbDmja7lupPlt7LlsLHnu6rvvJp7REJfUEFUSH0iKQoKCmRlZiBjbWRfYWRkKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgog
ICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaChhcmdzLnVzZXJuYW1lKToKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoIueUqOaIt+WQjeWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWtl+OA
geS4i+WIkue6v+WSjOi/nuWtl+espu+8jOmVv+W6piAxLTMy44CCIikKICAgIGNvbGxlY3RfdXNh
Z2UoY29ubikKICAgIGlzX2FkbWluID0gMSBpZiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBDT1VOVCgq
KSBGUk9NIHVzZXJzIikuZmV0Y2hvbmUoKVswXSA9PSAwIGVsc2UgMAogICAgbm90ZSA9IHBhcnNl
X25vdGUoZ2V0YXR0cihhcmdzLCAibm90ZSIsICIiKSkKICAgIGlmIGlzX2FkbWluIGFuZCBub3Qg
bm90ZToKICAgICAgICBub3RlID0gIueuoeeQhuWRmCIKICAgIGV4cGlyZXNfYXQgPSAiIiBpZiBp
c19hZG1pbiBlbHNlIHBhcnNlX2V4cGlyZXNfYXQoZ2V0YXR0cihhcmdzLCAiZXhwaXJlc19hdCIs
ICIiKSkKICAgIHN1Yl9tb2RlID0gcGFyc2Vfc3ViX21vZGUoZ2V0YXR0cihhcmdzLCAic3ViX21v
ZGUiLCAiY2FtcHVzIikpCiAgICBpZiBpc19hZG1pbjoKICAgICAgICBwcmlvcml0eSA9ICJhZG1p
biIKICAgICAgICBhc3NpZ25lZF9pcHM6IGxpc3Rbc3RyXSA9IFtdCiAgICAgICAgZG93bl9tYnBz
ID0gMAogICAgICAgIHVwX21icHMgPSAwCiAgICBlbHNlOgogICAgICAgIHByaW9yaXR5ID0gcGFy
c2VfcHJpb3JpdHkoZ2V0YXR0cihhcmdzLCAicHJpb3JpdHkiLCAic3RhbmRhcmQiKSwgaXNfYWRt
aW49RmFsc2UpCiAgICAgICAgYXNzaWduZWRfaXBzID0gcGFyc2VfYXNzaWduZWRfaXBzKAogICAg
ICAgICAgICBnZXRhdHRyKGFyZ3MsICJhc3NpZ25lZF9pcHMiLCBbXSksCiAgICAgICAgICAgIHZh
bGlkYXRlX2F2YWlsYWJsZT1ib29sKGdldGF0dHIoYXJncywgInZhbGlkYXRlX2Fzc2lnbmVkX2lw
cyIsIEZhbHNlKSksCiAgICAgICAgKQogICAgICAgIGRvd25fbWJwcyA9IHBhcnNlX3NwZWVkX21i
cHMoZ2V0YXR0cihhcmdzLCAiZG93bl9tYnBzIiwgMCksICLkuIvovb3kuIrpmZAiKQogICAgICAg
IHVwX21icHMgPSBwYXJzZV9zcGVlZF9tYnBzKGdldGF0dHIoYXJncywgInVwX21icHMiLCAwKSwg
IuS4iuS8oOS4iumZkCIpCiAgICBlbmFibGVkID0gMCBpZiAobm90IGlzX2FkbWluIGFuZCBleHBp
cmVzX2F0IGFuZCB0b2RheV9jbl9zdHIoKSA+IGV4cGlyZXNfYXQpIGVsc2UgMQogICAgZGlzYWJs
ZWRfcmVhc29uID0gImV4cGlyZWQiIGlmIGVuYWJsZWQgPT0gMCBlbHNlICIiCiAgICBzdGFtcCA9
IG5vd19pc28oKQogICAgdHJ5OgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIiIi
SU5TRVJUIElOVE8gdXNlcnMKICAgICAgICAgICAgICAgKHVzZXJuYW1lLGlzX2FkbWluLHRva2Vu
LHBhc3N3b3JkLHBvcnQscXVvdGFfYnl0ZXMsZW5hYmxlZCxkaXNhYmxlZF9yZWFzb24sCiAgICAg
ICAgICAgICAgICBub3RlLGV4cGlyZXNfYXQsc3ViX21vZGUsYXNzaWduZWRfaXBzLGRvd25fbWJw
cyx1cF9tYnBzLHByaW9yaXR5LGNyZWF0ZWRfYXQsdXBkYXRlZF9hdCkKICAgICAgICAgICAgICAg
VkFMVUVTICg/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8pIiIiLAogICAgICAgICAg
ICAoCiAgICAgICAgICAgICAgICBhcmdzLnVzZXJuYW1lLAogICAgICAgICAgICAgICAgaXNfYWRt
aW4sCiAgICAgICAgICAgICAgICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAgICAg
ICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAgICAgICBhbGxvY2F0ZV9wb3J0KGNv
bm4pLAogICAgICAgICAgICAgICAgMCBpZiBpc19hZG1pbiBlbHNlIHBhcnNlX3F1b3RhX2diKGFy
Z3MucXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgZW5hYmxlZCwKICAgICAgICAgICAgICAgIGRp
c2FibGVkX3JlYXNvbiwKICAgICAgICAgICAgICAgIG5vdGUsCiAgICAgICAgICAgICAgICBleHBp
cmVzX2F0LAogICAgICAgICAgICAgICAgc3ViX21vZGUsCiAgICAgICAgICAgICAgICBqc29uLmR1
bXBzKGFzc2lnbmVkX2lwcywgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwKICAgICAgICAgICAgICAg
IGRvd25fbWJwcywKICAgICAgICAgICAgICAgIHVwX21icHMsCiAgICAgICAgICAgICAgICBwcmlv
cml0eSwKICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAgICAgICAgc3RhbXAsCiAgICAg
ICAgICAgICksCiAgICAgICAgKQogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIGV4Y2VwdCBzcWxp
dGUzLkludGVncml0eUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLn
lKjmiLflt7LlrZjlnKjmiJbpmo/mnLrlh63mja7lj5HnlJ/lhrLnqoHvvJp7YXJncy51c2VybmFt
ZX0iKSBmcm9tIGV4YwogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcm93ID0gZ2V0X3VzZXIo
Y29ubiwgYXJncy51c2VybmFtZSkKICAgIHByaW50KGYi55So5oi377yae3Jvd1sndXNlcm5hbWUn
XX0gKHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn5pmu6YCa55So5oi3J30p
IikKICAgIHByaW50KGYiSHlzdGVyaWEyIOerr+WPo++8mntyb3dbJ3BvcnQnXX0vdWRwIikKICAg
IGlmIHJvd1sidHVpY19wb3J0Il06CiAgICAgICAgcHJpbnQoZiJUVUlDIOerr+WPo++8mntyb3db
J3R1aWNfcG9ydCddfS91ZHAiKQogICAgICAgIHByaW50KGYiVFVJQyBVVUlE77yae3R1aWNfdXVp
ZChyb3cpfSIpCiAgICBwcmludChmIuWNj+iuruWvhuegge+8mntyb3dbJ3Bhc3N3b3JkJ119IikK
ICAgIHByaW50KGYi6aKd5bqm77yaeyfkuI3pmZDph48nIGlmIHJvd1sncXVvdGFfYnl0ZXMnXSA9
PSAwIGVsc2UgZm10X2diKHJvd1sncXVvdGFfYnl0ZXMnXSl9IikKICAgIHByaW50KGYi6K6i6ZiF
77yae3VzZXJfbGluayhyb3cpfSIpCiAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgcHJp
bnQoZiLnrqHnkIbnvZHpobXvvIgzMOWkqeWFjeWvhuWbuuWumuWcsOWdgO+8ie+8mnthZG1pbl9w
YWdlX2xpbmsocm93KX0iKQogICAgICAgIHByaW50KGYi6aaW5qyh5LiA5qyh5oCn55m75b2V6ZO+
5o6l77yINeWIhumSn+acieaViO+8ie+8mnthZG1pbl9sb2dpbl9saW5rKGNvbm4pfSIpCgoKZGVm
IHByaW50X3VzZXIocm93OiBzcWxpdGUzLlJvdywgKiwgaW5jbHVkZV9zZWNyZXQ6IGJvb2wgPSBG
YWxzZSkgLT4gTm9uZToKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3du
bG9hZF9ieXRlcyJdCiAgICBxdW90YSA9ICLkuI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0ZXMi
XSA9PSAwIGVsc2UgZm10X2diKHJvd1sicXVvdGFfYnl0ZXMiXSkKICAgIHJlbWFpbmluZyA9ICLk
uI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwIGVsc2UgZm10X2diKG1heChyb3db
InF1b3RhX2J5dGVzIl0gLSB1c2VkLCAwKSkKICAgIHN0YXRlID0gIuWQr+eUqCIKICAgIGlmIG5v
dCByb3dbImVuYWJsZWQiXToKICAgICAgICBzdGF0ZSA9ICLlgZznlKgiCiAgICBlbGlmIHJvd1si
cXVvdGFfYnl0ZXMiXSBhbmQgdXNlZCA+PSByb3dbInF1b3RhX2J5dGVzIl06CiAgICAgICAgc3Rh
dGUgPSAi5bey6LaF6aKd77yI5LuF5o+Q56S677yJIgogICAgcHJvdG9jb2xfcG9ydHMgPSBmIkh5
c3RlcmlhMiB7cm93Wydwb3J0J119IgogICAgaWYgcm93WyJ0dWljX3BvcnQiXSBhbmQgZmluZF9i
YXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAgICAgICAgcHJvdG9jb2xfcG9ydHMgKz0g
ZiIgLyBUVUlDIHtyb3dbJ3R1aWNfcG9ydCddfSIKICAgIHByaW50KAogICAgICAgIGYie3Jvd1sn
aWQnXTo+M30gIHtyb3dbJ3VzZXJuYW1lJ106PDE2fSAgeyfnrqHnkIblkZgnIGlmIHJvd1snaXNf
YWRtaW4nXSBlbHNlICfnlKjmiLcnOjw0fSAgIgogICAgICAgIGYie3N0YXRlOjwxMn0gIOerr+WP
oyB7cHJvdG9jb2xfcG9ydHN9ICDkuIrkvKAge2ZtdF9nYihyb3dbJ3VwbG9hZF9ieXRlcyddKX0g
ICIKICAgICAgICBmIuS4i+i9vSB7Zm10X2diKHJvd1snZG93bmxvYWRfYnl0ZXMnXSl9ICDlt7Ln
lKgge2ZtdF9nYih1c2VkKX0gIOWPr+eUqCB7cmVtYWluaW5nfSAg6ZmQ6aKdIHtxdW90YX0iCiAg
ICApCiAgICBpZiBpbmNsdWRlX3NlY3JldDoKICAgICAgICBwcmludChmIiAgICAg5Y2P6K6u5a+G
56CB77yae3Jvd1sncGFzc3dvcmQnXX0iKQogICAgICAgIGlmIHJvd1sidHVpY19wb3J0Il0gYW5k
IGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lOgogICAgICAgICAgICBwcmludChm
IiAgICAgVFVJQyBVVUlE77yae3R1aWNfdXVpZChyb3cpfSIpCiAgICAgICAgcHJpbnQoZiIgICAg
IOiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToK
ICAgICAgICAgICAgcHJpbnQoZiIgICAgIOeuoeeQhue9kemhte+8iDMw5aSp5YWN5a+G5Zu65a6a
5Zyw5Z2A77yJ77yae2FkbWluX3BhZ2VfbGluayhyb3cpfSIpCiAgICAgICAgICAgIHByaW50KCIg
ICAgIOiOt+WPluS4gOasoeaAp+eZu+W9lemTvuaOpe+8mnNiLXVzZXIgbG9naW4tdXJsIikKCgpk
ZWYgY21kX2xpc3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFt
ZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uKQogICAgcm93cyA9IGFsbF91
c2Vycyhjb25uKQogICAgaWYgbm90IHJvd3M6CiAgICAgICAgcHJpbnQoIui/mOayoeacieeUqOaI
t+OAguesrOS4gOS4quWIm+W7uueahOeUqOaIt+WwhuaIkOS4uueuoeeQhuWRmOOAgiIpCiAgICAg
ICAgcmV0dXJuCiAgICBmb3Igcm93IGluIHJvd3M6CiAgICAgICAgcHJpbnRfdXNlcihyb3cpCiAg
ICB0b3RhbF91cCA9IHN1bShyb3dbInVwbG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykKICAg
IHRvdGFsX2Rvd24gPSBzdW0ocm93WyJkb3dubG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykK
ICAgIHByaW50KGYi5oC76K6h77ya55So5oi3IHtsZW4ocm93cyl977yM5LiK5LygIHtmbXRfZ2Io
dG90YWxfdXApfe+8jOS4i+i9vSB7Zm10X2diKHRvdGFsX2Rvd24pfe+8jOW3sueUqCB7Zm10X2di
KHRvdGFsX3VwICsgdG90YWxfZG93bil9IikKCgpkZWYgY21kX3Nob3coY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0
X3VzYWdlKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUp
LCBpbmNsdWRlX3NlY3JldD1UcnVlKQoKCmRlZiBjbWRfcXVvdGEoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3Vz
YWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNl
cm5hbWUpCiAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3F1b3RhX2diKGFyZ3MucXVvdGFfZ2IpCiAg
ICBjb25uLmV4ZWN1dGUoIlVQREFURSB1c2VycyBTRVQgcXVvdGFfYnl0ZXM9Pyx1cGRhdGVkX2F0
PT8gV0hFUkUgaWQ9PyIsIChxdW90YV9ieXRlcywgbm93X2lzbygpLCByb3dbImlkIl0pKQogICAg
Y29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUp
CiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCk6CiAgICAgICAgYXBwbHlf
cnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9w
b3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgIGlmIHBvbGljeV9jaGFu
Z2VkOgogICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3Zl
ZF9wb3J0cyBvciBOb25lKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIHJlbmRlcl9zdWJzY3Jp
cHRpb25zKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUp
KQoKCmRlZiBjbWRfcmVzZXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJz
ZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxz
ZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBjb25uLmV4ZWN1
dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9MCxkb3dubG9hZF9i
eXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0X2Rvd25sb2FkX2Nv
dW50ZXI9MCx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIiIiwKICAgICAgICAobm93X2lzbygpLCBy
b3dbImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91c2Vy
KGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBk
YXRlZCk6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBzeW5j
X2NvdW50ZXJfcnVsZXMoY29ubikKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQog
ICAgcHJpbnQoZiLlt7LmuIXpm7bnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOeahOS4iuS8oOWSjOS4
i+i9vee0r+iuoea1gemHj+OAgiIpCgoKZGVmIGNtZF90b2dnbGUoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6
CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2Vy
KGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICByZWFzb24gPSAiIiBpZiBlbmFibGVkIGVsc2UgIm1h
bnVhbCIKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVk
PT8sZGlzYWJsZWRfcmVhc29uPT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICgx
IGlmIGVuYWJsZWQgZWxzZSAwLCByZWFzb24sIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICkK
ICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz1O
b25lIGlmIGVuYWJsZWQgZWxzZSB1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRy
dWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3snsn5ZCv55SoJyBpZiBl
bmFibGVkIGVsc2UgJ+WBnOeUqCd944CCIikKCgpkZWYgY21kX2RlbGV0ZShjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlmIG5v
dCBhcmdzLnllczoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIoOmZpOeUqOaIt+S8muS9
v+WFtuWHreaNruWSjOiuoumYheWkseaViO+8m+ivt+i/veWKoCAtLXllcyDnoa7orqTjgIIiKQog
ICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihj
b25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHN1Y2Nl
c3NvciA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgaWQ8Pj8gT1JE
RVIgQlkgaWQgTElNSVQgMSIsIChyb3dbImlkIl0sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHN1
Y2Nlc3NvciBpcyBub3QgTm9uZToKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAg
ICAgICAgIlVQREFURSB1c2VycyBTRVQgaXNfYWRtaW49MSxwcmlvcml0eT0nYWRtaW4nLGV4cGly
ZXNfYXQ9JycsZG93bl9tYnBzPTAsdXBfbWJwcz0wLGFzc2lnbmVkX2lwcz0nW10nLHVwZGF0ZWRf
YXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgIChub3dfaXNvKCksIHN1Y2Nlc3Nvclsi
aWQiXSksCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gdXNlcnMg
V0hFUkUgaWQ9PyIsIChyb3dbImlkIl0sKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5X3J1
bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz11c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90
dWljPVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3suWIoOmZpOOA
giIpCgoKZGVmIGNtZF9yb3RhdGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdw
YXJzZS5OYW1lc3BhY2UsIGZpZWxkOiBzdHIpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNv
bm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUp
CiAgICB2YWx1ZSA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5leGVjdXRlKGYiVVBE
QVRFIHVzZXJzIFNFVCB7ZmllbGR9PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLCAodmFsdWUs
IG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIGlmIGZpZWxkID09
ICJwYXNzd29yZCI6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgIHByaW50KGYi
55So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoQgSHlzdGVyaWEyL1RVSUMg5a+G56CB5bey6L2u5o2i
77yM5pen6IqC54K556uL5Y2z5aSx5pWI44CCIikKICAgIGVsc2U6CiAgICAgICAgcmVuZGVyX3N1
YnNjcmlwdGlvbnMoY29ubikKICAgICAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFtZX0g
55qE6K6i6ZiF5Luk54mM5bey6L2u5o2i77yM5pen6K6i6ZiFIFVSTCDnq4vljbPlpLHmlYjjgIIi
KQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSwgaW5jbHVkZV9z
ZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX2NvbGxlY3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBf
YXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25u
KQoKCmRlZiBjbWRfcmVuZGVyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3Bh
cnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZh
bHNlKQogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcHJpbnQoIueUqOaIt+mFjee9ruOAgeiu
oumYheOAgeerr+WPo+WSjOiuoeaVsOinhOWImeW3sumHjeaWsOeUn+aIkOOAgiIpCgoKZGVmIGNt
ZF9jbGVhbnVwKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVz
cGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAg
Zm9yIHJvdyBpbiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0
cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKToKICAgICAgICAgICAgZmlyZXdhbGxfY2xv
c2UocG9ydCkKICAgIHJlbW92ZV9jb3VudGVyX3J1bGVzKCkKICAgIHJlbW92ZV90dWljX3RjX2xp
bWl0cygpCgoKZGVmIG1lYXN1cmVfc3BlZWRzKAogICAgcm93czogbGlzdFtzcWxpdGUzLlJvd10s
IG5vdzogZmxvYXQgfCBOb25lID0gTm9uZQopIC0+IHR1cGxlW2ludCB8IE5vbmUsIGRpY3RbaW50
LCBpbnQgfCBOb25lXV06CiAgICAiIiJCeXRlcyBwZXIgc2Vjb25kIG9mIHVwbG9hZCBwbHVzIGRv
d25sb2FkIHNpbmNlIHRoZSBwcmV2aW91cyBzYW1wbGUuIiIiCiAgICBnbG9iYWwgX3NwZWVkX3Nh
bXBsZQogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMoKSBpZiBub3cgaXMgTm9uZSBlbHNlIG5v
dwogICAgY3VycmVudCA9IHsKICAgICAgICBpbnQocm93WyJpZCJdKTogaW50KHJvd1sidXBsb2Fk
X2J5dGVzIl0pICsgaW50KHJvd1siZG93bmxvYWRfYnl0ZXMiXSkgZm9yIHJvdyBpbiByb3dzCiAg
ICB9CiAgICBwZXJfdXNlcjogZGljdFtpbnQsIGludCB8IE5vbmVdID0ge3VzZXJfaWQ6IE5vbmUg
Zm9yIHVzZXJfaWQgaW4gY3VycmVudH0KICAgIHRvdGFsOiBpbnQgfCBOb25lID0gTm9uZQogICAg
aWYgX3NwZWVkX3NhbXBsZSBpcyBub3QgTm9uZToKICAgICAgICBwcmV2aW91c19hdCwgcHJldmlv
dXMgPSBfc3BlZWRfc2FtcGxlCiAgICAgICAgZWxhcHNlZCA9IG1vbWVudCAtIHByZXZpb3VzX2F0
CiAgICAgICAgY29tbW9uID0gW3VzZXJfaWQgZm9yIHVzZXJfaWQgaW4gY3VycmVudCBpZiB1c2Vy
X2lkIGluIHByZXZpb3VzXQogICAgICAgIGlmIGVsYXBzZWQgPj0gMC4yIGFuZCBjb21tb246CiAg
ICAgICAgICAgIGRlbHRhcyA9IFttYXgoMCwgY3VycmVudFt1c2VyX2lkXSAtIHByZXZpb3VzW3Vz
ZXJfaWRdKSBmb3IgdXNlcl9pZCBpbiBjb21tb25dCiAgICAgICAgICAgIHRvdGFsID0gaW50KHN1
bShkZWx0YXMpIC8gZWxhcHNlZCkKICAgICAgICAgICAgZm9yIHVzZXJfaWQsIGRlbHRhIGluIHpp
cChjb21tb24sIGRlbHRhcyk6CiAgICAgICAgICAgICAgICBwZXJfdXNlclt1c2VyX2lkXSA9IGlu
dChkZWx0YSAvIGVsYXBzZWQpCiAgICBfc3BlZWRfc2FtcGxlID0gKG1vbWVudCwgY3VycmVudCkK
ICAgIHJldHVybiB0b3RhbCwgcGVyX3VzZXIKCgpkZWYgcmVhZF9zaW5nX2JveF9zdGF0dXMoKSAt
PiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuIHsiYWN0
aXZlX3N0YXRlIjogImRyeS1ydW4iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxl
IjogRmFsc2V9CiAgICBpZiBub3QgY29tbWFuZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAgICAg
IHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1bmtub3duIiwgInVwdGltZV9zZWNvbmRzIjogTm9u
ZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgcmVzdWx0ID0gcnVuKAogICAgICAgIFsKICAgICAg
ICAgICAgInN5c3RlbWN0bCIsCiAgICAgICAgICAgICJzaG93IiwKICAgICAgICAgICAgIi1wIiwK
ICAgICAgICAgICAgIkFjdGl2ZVN0YXRlIiwKICAgICAgICAgICAgIi1wIiwKICAgICAgICAgICAg
IkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3RvbmljIiwKICAgICAgICAgICAgInNpbmctYm94IiwK
ICAgICAgICBdLAogICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgIGNhcHR1cmU9VHJ1ZSwKICAg
ICkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmV0dXJuIHsiYWN0aXZl
X3N0YXRlIjogInVua25vd24iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjog
RmFsc2V9CiAgICBwcm9wczogZGljdFtzdHIsIHN0cl0gPSB7fQogICAgZm9yIGxpbmUgaW4gcmVz
dWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYgIj0iIGluIGxpbmU6CiAgICAgICAg
ICAgIGssIHYgPSBsaW5lLnNwbGl0KCI9IiwgMSkKICAgICAgICAgICAgcHJvcHNbay5zdHJpcCgp
XSA9IHYuc3RyaXAoKQogICAgYWN0aXZlX3N0YXRlID0gcHJvcHMuZ2V0KCJBY3RpdmVTdGF0ZSIs
ICJ1bmtub3duIikgb3IgInVua25vd24iCiAgICB1cHRpbWVfc2Vjb25kczogaW50IHwgTm9uZSA9
IE5vbmUKICAgIHRyeToKICAgICAgICBlbnRlcl9tb25vX3VzID0gaW50KHByb3BzLmdldCgiQWN0
aXZlRW50ZXJUaW1lc3RhbXBNb25vdG9uaWMiLCAiMCIpIG9yICIwIikKICAgIGV4Y2VwdCBWYWx1
ZUVycm9yOgogICAgICAgIGVudGVyX21vbm9fdXMgPSAwCiAgICBpZiBhY3RpdmVfc3RhdGUgPT0g
ImFjdGl2ZSIgYW5kIGVudGVyX21vbm9fdXMgPiAwOgogICAgICAgIHVwdGltZV9zZWNvbmRzID0g
bWF4KDAsIGludCh0aW1lLm1vbm90b25pYygpIC0gZW50ZXJfbW9ub191cyAvIDFfMDAwXzAwMCkp
CiAgICByZXR1cm4gewogICAgICAgICJhY3RpdmVfc3RhdGUiOiBhY3RpdmVfc3RhdGUsCiAgICAg
ICAgInVwdGltZV9zZWNvbmRzIjogdXB0aW1lX3NlY29uZHMsCiAgICAgICAgImF2YWlsYWJsZSI6
IFRydWUsCiAgICB9CgoKZGVmIHJlYWRfY3B1X3BlcmNlbnQoKSAtPiBmbG9hdCB8IE5vbmU6CiAg
ICBnbG9iYWwgX2NwdV9zYW1wbGUKICAgIHRyeToKICAgICAgICB3aXRoIG9wZW4oIi9wcm9jL3N0
YXQiLCBlbmNvZGluZz0idXRmLTgiKSBhcyBmaDoKICAgICAgICAgICAgZmlyc3RfbGluZSA9IGZo
LnJlYWRsaW5lKCkKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBw
YXJ0cyA9IGZpcnN0X2xpbmUuc3BsaXQoKQogICAgaWYgbGVuKHBhcnRzKSA8IDUgb3IgcGFydHNb
MF0gIT0gImNwdSI6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHRyeToKICAgICAgICBmaWVsZHMg
PSBbaW50KHgpIGZvciB4IGluIHBhcnRzWzE6XV0KICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAg
ICAgIHJldHVybiBOb25lCiAgICBpZGxlID0gZmllbGRzWzNdICsgKGZpZWxkc1s0XSBpZiBsZW4o
ZmllbGRzKSA+IDQgZWxzZSAwKQogICAgdG90YWwgPSBzdW0oZmllbGRzKQogICAgaWYgX2NwdV9z
YW1wbGUgaXMgTm9uZToKICAgICAgICBfY3B1X3NhbXBsZSA9IChpZGxlLCB0b3RhbCkKICAgICAg
ICByZXR1cm4gTm9uZQogICAgcHJldl9pZGxlLCBwcmV2X3RvdGFsID0gX2NwdV9zYW1wbGUKICAg
IF9jcHVfc2FtcGxlID0gKGlkbGUsIHRvdGFsKQogICAgdG90YWxfZGVsdGEgPSB0b3RhbCAtIHBy
ZXZfdG90YWwKICAgIGlkbGVfZGVsdGEgPSBpZGxlIC0gcHJldl9pZGxlCiAgICBpZiB0b3RhbF9k
ZWx0YSA8PSAwOgogICAgICAgIHJldHVybiBOb25lCiAgICBwY3QgPSBtYXgoMC4wLCBtaW4oMTAw
LjAsICgxLjAgLSBpZGxlX2RlbHRhIC8gdG90YWxfZGVsdGEpICogMTAwLjApKQogICAgcmV0dXJu
IHJvdW5kKHBjdCwgMSkKCgpkZWYgcmVhZF9tZW1vcnlfaW5mbygpIC0+IGRpY3Rbc3RyLCBvYmpl
Y3RdIHwgTm9uZToKICAgIHRyeToKICAgICAgICB0ZXh0ID0gUGF0aCgiL3Byb2MvbWVtaW5mbyIp
LnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAg
cmV0dXJuIE5vbmUKICAgIHZhbHVlczogZGljdFtzdHIsIGludF0gPSB7fQogICAgZm9yIGxpbmUg
aW4gdGV4dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYgIjoiIG5vdCBpbiBsaW5lOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIGtleSwgcmVzdCA9IGxpbmUuc3BsaXQoIjoiLCAxKQogICAg
ICAgIHRva2VucyA9IHJlc3Quc3BsaXQoKQogICAgICAgIGlmIG5vdCB0b2tlbnM6CiAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICB2YWx1ZXNba2V5LnN0cmlwKCld
ID0gaW50KHRva2Vuc1swXSkgKiAxMDI0CiAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICB0b3RhbCA9IHZhbHVlcy5nZXQoIk1lbVRvdGFsIikKICAgIGF2
YWlsYWJsZSA9IHZhbHVlcy5nZXQoIk1lbUF2YWlsYWJsZSIpCiAgICBpZiBub3QgdG90YWwgb3Ig
YXZhaWxhYmxlIGlzIE5vbmUgb3IgdG90YWwgPD0gMDoKICAgICAgICByZXR1cm4gTm9uZQogICAg
dXNlZCA9IG1heCgwLCB0b3RhbCAtIGF2YWlsYWJsZSkKICAgIHJldHVybiB7CiAgICAgICAgInRv
dGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJh
dmFpbGFibGVfYnl0ZXMiOiBhdmFpbGFibGUsCiAgICAgICAgInBlcmNlbnQiOiByb3VuZCh1c2Vk
IC8gdG90YWwgKiAxMDAuMCwgMSksCiAgICB9CgoKZGVmIHJlYWRfZGlza19pbmZvKCkgLT4gZGlj
dFtzdHIsIG9iamVjdF0gfCBOb25lOgogICAgdHJ5OgogICAgICAgIHVzYWdlID0gc2h1dGlsLmRp
c2tfdXNhZ2UoIi8iKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAg
IHBlcmNlbnQgPSByb3VuZCh1c2FnZS51c2VkIC8gdXNhZ2UudG90YWwgKiAxMDAuMCwgMSkgaWYg
dXNhZ2UudG90YWwgPiAwIGVsc2UgMC4wCiAgICByZXR1cm4gewogICAgICAgICJ0b3RhbF9ieXRl
cyI6IHVzYWdlLnRvdGFsLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNhZ2UudXNlZCwKICAgICAg
ICAiZnJlZV9ieXRlcyI6IHVzYWdlLmZyZWUsCiAgICAgICAgInBlcmNlbnQiOiBwZXJjZW50LAog
ICAgfQoKCmRlZiB3ZWJfc3lzdGVtX3BheWxvYWQoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAg
IHJldHVybiB7CiAgICAgICAgInNpbmdfYm94IjogcmVhZF9zaW5nX2JveF9zdGF0dXMoKSwKICAg
ICAgICAiY3B1X3BlcmNlbnQiOiByZWFkX2NwdV9wZXJjZW50KCksCiAgICAgICAgIm1lbW9yeSI6
IHJlYWRfbWVtb3J5X2luZm8oKSwKICAgICAgICAiZGlzayI6IHJlYWRfZGlza19pbmZvKCksCiAg
ICAgICAgInJlZnJlc2hlZF9hdCI6IG5vd19pc28oKSwKICAgIH0KCgpkZWYgd2ViX2hpc3Rvcnlf
cGF5bG9hZCgKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgKiwgZGF5czogaW50ID0gMzAs
IHVzZXJuYW1lOiBzdHIgPSAiIgopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgaWYgbm90IDEg
PD0gZGF5cyA8PSBEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZUzoKICAgICAgICByYWlzZSBXZWJS
ZXF1ZXN0RXJyb3IoNDAwLCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlMWV9VU0FHRV9SRVRF
TlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw44CCIikKICAgIHRvZGF5X2NuID0gdG9kYXlfY25f
c3RyKCkKICAgIGVuZF9kYXRlID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KHRvZGF5X2NuKQogICAg
c3RhcnRfZGF0ZSA9IGVuZF9kYXRlIC0gZHQudGltZWRlbHRhKGRheXM9ZGF5cyAtIDEpCiAgICBz
dGFydF9zdHIgPSBzdGFydF9kYXRlLmlzb2Zvcm1hdCgpCiAgICBjbGVhbmVkX3VzZXIgPSB1c2Vy
bmFtZS5zdHJpcCgpCiAgICBieV9kYXk6IGRpY3Rbc3RyLCB0dXBsZVtpbnQsIGludF1dID0ge30K
ICAgIGlmIGNsZWFuZWRfdXNlcjoKICAgICAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNo
KGNsZWFuZWRfdXNlcik6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLn
lKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQogICAgICAgIHVzZXJfcm93ID0gY29ubi5leGVjdXRl
KAogICAgICAgICAgICAiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9PyIsIChj
bGVhbmVkX3VzZXIsKQogICAgICAgICkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHVzZXJfcm93IGlz
IE5vbmU6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLnlKjmiLfkuI3l
rZjlnKjjgIIiKQogICAgICAgIHJvd3MgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIlNF
TEVDVCBkYXksIHVwbG9hZF9ieXRlcywgZG93bmxvYWRfYnl0ZXMgRlJPTSBkYWlseV91c2FnZQog
ICAgICAgICAgICAgICBXSEVSRSB1c2VyX2lkPT8gQU5EIGRheT49PyBBTkQgZGF5PD0/IiIiLAog
ICAgICAgICAgICAodXNlcl9yb3dbImlkIl0sIHN0YXJ0X3N0ciwgdG9kYXlfY24pLAogICAgICAg
ICkuZmV0Y2hhbGwoKQogICAgZWxzZToKICAgICAgICByb3dzID0gY29ubi5leGVjdXRlKAogICAg
ICAgICAgICAiIiJTRUxFQ1QgZGF5LCBDT0FMRVNDRShTVU0odXBsb2FkX2J5dGVzKSwgMCkgQVMg
dXBsb2FkX2J5dGVzLAogICAgICAgICAgICAgICAgICAgICAgQ09BTEVTQ0UoU1VNKGRvd25sb2Fk
X2J5dGVzKSwgMCkgQVMgZG93bmxvYWRfYnl0ZXMKICAgICAgICAgICAgICAgRlJPTSBkYWlseV91
c2FnZQogICAgICAgICAgICAgICBXSEVSRSBkYXk+PT8gQU5EIGRheTw9PwogICAgICAgICAgICAg
ICBHUk9VUCBCWSBkYXkiIiIsCiAgICAgICAgICAgIChzdGFydF9zdHIsIHRvZGF5X2NuKSwKICAg
ICAgICApLmZldGNoYWxsKCkKICAgIGZvciByb3cgaW4gcm93czoKICAgICAgICBieV9kYXlbcm93
WyJkYXkiXV0gPSAoaW50KHJvd1sidXBsb2FkX2J5dGVzIl0pLCBpbnQocm93WyJkb3dubG9hZF9i
eXRlcyJdKSkKICAgIHNlcmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgdG90
YWxfdXAgPSAwCiAgICB0b3RhbF9kb3duID0gMAogICAgZm9yIG9mZnNldCBpbiByYW5nZShkYXlz
KToKICAgICAgICBkYXlfc3RyID0gKHN0YXJ0X2RhdGUgKyBkdC50aW1lZGVsdGEoZGF5cz1vZmZz
ZXQpKS5pc29mb3JtYXQoKQogICAgICAgIHVwLCBkb3duID0gYnlfZGF5LmdldChkYXlfc3RyLCAo
MCwgMCkpCiAgICAgICAgdG90YWxfdXAgKz0gdXAKICAgICAgICB0b3RhbF9kb3duICs9IGRvd24K
ICAgICAgICBzZXJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgImRheSI6IGRheV9zdHIsCiAgICAg
ICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1cCwKICAgICAgICAgICAgImRvd25sb2FkX2J5dGVzIjog
ZG93biwKICAgICAgICAgICAgInVzZWRfYnl0ZXMiOiB1cCArIGRvd24sCiAgICAgICAgfSkKICAg
IHJldHVybiB7CiAgICAgICAgImRheXMiOiBkYXlzLAogICAgICAgICJ1c2VybmFtZSI6IGNsZWFu
ZWRfdXNlciwKICAgICAgICAidG9kYXlfY24iOiB0b2RheV9jbiwKICAgICAgICAidG90YWxfdXBs
b2FkX2J5dGVzIjogdG90YWxfdXAsCiAgICAgICAgInRvdGFsX2Rvd25sb2FkX2J5dGVzIjogdG90
YWxfZG93biwKICAgICAgICAidG90YWxfdXNlZF9ieXRlcyI6IHRvdGFsX3VwICsgdG90YWxfZG93
biwKICAgICAgICAic2VyaWVzIjogc2VyaWVzLAogICAgfQoKCmRlZiB3ZWJfdXNlcl9wYXlsb2Fk
KAogICAgcm93OiBzcWxpdGUzLlJvdywKICAgIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwK
ICAgIG1vbnRobHlfcXVvdGE6IGludCwKICAgIHNwZWVkX2JwczogaW50IHwgTm9uZSA9IE5vbmUs
CikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSAr
IHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0KICAg
IGRpc3BsYXkgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwgbW9udGhseV9xdW90
YSkKICAgIGFjY2Vzc19zdGFjaywgbGFzdF9hY2Nlc3Nfc3RhY2sgPSBnZXRfdXNlcl9hY2Nlc3Nf
c3RhY2soaW50KHJvd1siaWQiXSkpCiAgICBkaXJlY3RfZ3JvdXBzX3JhdyA9ICgKICAgICAgICBy
b3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAgICAgaWYgImRpcmVjdF9ydWxlX2dyb3VwcyIg
aW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQ
U19KU09OCiAgICApCiAgICByZXR1cm4gewogICAgICAgICJ1c2VybmFtZSI6IHJvd1sidXNlcm5h
bWUiXSwKICAgICAgICAiaXNfYWRtaW4iOiBib29sKHJvd1siaXNfYWRtaW4iXSksCiAgICAgICAg
ImVuYWJsZWQiOiBib29sKHJvd1siZW5hYmxlZCJdKSwKICAgICAgICAiZGlzYWJsZWRfcmVhc29u
Ijogcm93WyJkaXNhYmxlZF9yZWFzb24iXSwKICAgICAgICAibm90ZSI6IHJvd1sibm90ZSJdLAog
ICAgICAgICJleHBpcmVzX2F0IjogIiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2Ugcm93WyJleHBp
cmVzX2F0Il0sCiAgICAgICAgInN1Yl9tb2RlIjogcm93WyJzdWJfbW9kZSJdLAogICAgICAgICJw
cmlvcml0eSI6ICJhZG1pbiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKHJvd1sicHJpb3JpdHki
XSBpZiAicHJpb3JpdHkiIGluIHJvdy5rZXlzKCkgZWxzZSAic3RhbmRhcmQiKSwKICAgICAgICAi
ZGlyZWN0X3J1bGVfZ3JvdXBzIjogcGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHMoZGlyZWN0
X2dyb3Vwc19yYXcpLAogICAgICAgICJhc3NpZ25lZF9pcHMiOiBbXSBpZiByb3dbImlzX2FkbWlu
Il0gZWxzZSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lwcygKICAgICAgICAgICAgcm93WyJhc3NpZ25l
ZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cua2V5cygpIGVsc2UgIltdIgogICAgICAg
ICksCiAgICAgICAgImRvd25fbWJwcyI6IDAgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKGludChy
b3dbImRvd25fbWJwcyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMCksCiAg
ICAgICAgInVwX21icHMiOiAwIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlIChpbnQocm93WyJ1cF9t
YnBzIl0pIGlmICJ1cF9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMCksCiAgICAgICAgImFjY2Vz
c19zdGFjayI6IGFjY2Vzc19zdGFjaywKICAgICAgICAibGFzdF9hY2Nlc3Nfc3RhY2siOiBsYXN0
X2FjY2Vzc19zdGFjaywKICAgICAgICAiaHlzdGVyaWEyX3BvcnQiOiByb3dbInBvcnQiXSwKICAg
ICAgICAidHVpY19wb3J0Ijogcm93WyJ0dWljX3BvcnQiXSwKICAgICAgICAidXBsb2FkX2J5dGVz
Ijogcm93WyJ1cGxvYWRfYnl0ZXMiXSwKICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiByb3dbImRv
d25sb2FkX2J5dGVzIl0sCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJxdW90
YV9ieXRlcyI6IHF1b3RhLAogICAgICAgICJyZW1haW5pbmdfYnl0ZXMiOiBtYXgocXVvdGEgLSB1
c2VkLCAwKSBpZiBxdW90YSBlbHNlIDAsCiAgICAgICAgInF1b3RhX2diIjogcm91bmQocXVvdGEg
LyBHSUIsIDYpLAogICAgICAgICJkaXNwbGF5X3VzZWRfYnl0ZXMiOiBkaXNwbGF5WyJ1c2VkX2J5
dGVzIl0sCiAgICAgICAgImRpc3BsYXlfdG90YWxfYnl0ZXMiOiBkaXNwbGF5WyJ0b3RhbF9ieXRl
cyJdLAogICAgICAgICJkaXNwbGF5X3JlbWFpbmluZ19ieXRlcyI6IGRpc3BsYXlbInJlbWFpbmlu
Z19ieXRlcyJdLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IGRpc3BsYXlbInVzZXNfc2Vy
dmVyX3F1b3RhIl0sCiAgICAgICAgInNwZWVkX2JwcyI6IHNwZWVkX2JwcywKICAgICAgICAic3Vi
c2NyaXB0aW9uIjogdXNlcl9saW5rKHJvdyksCiAgICB9CgoKZGVmIHdlYl91c2Vyc19wYXlsb2Fk
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYWRtaW46IHNxbGl0ZTMuUm93KSAtPiBkaWN0W3N0
ciwgb2JqZWN0XToKICAgICMgVGhlIHBhZ2UgcG9sbHMgb25jZSBhIHNlY29uZC4gS2VlcCBjb3Vu
dGVycyBjdXJyZW50IHdpdGhvdXQgcmV3cml0aW5nCiAgICAjIGV2ZXJ5IHN1YnNjcmlwdGlvbiBm
aWxlIG9yIHJ1bm5pbmcgcG9saWN5IHJlbG9hZHMuCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJl
bmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICByb3dzID0gYWxsX3VzZXJzKGNv
bm4pCiAgICB0b3RhbF9zcGVlZCwgc3BlZWRzID0gbWVhc3VyZV9zcGVlZHMocm93cykKICAgIG1v
bnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgdG90YWxfdXAgPSBz
dW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF9kb3duID0g
c3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF91c2Vk
ID0gdG90YWxfdXAgKyB0b3RhbF9kb3duCiAgICByZXR1cm4gewogICAgICAgICJhZG1pbiI6IGFk
bWluWyJ1c2VybmFtZSJdLAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3dfaXNvKCksCiAgICAg
ICAgInRvZGF5X2NuIjogdG9kYXlfY25fc3RyKCksCiAgICAgICAgInRyYWZmaWNfbW9udGgiOiBj
dXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubiksCiAgICAgICAgImJpbGxpbmdfcmVzZXRfZGF5Ijog
YmlsbGluZ19yZXNldF9kYXkoY29ubiksCiAgICAgICAgImF1dG9fZGlzYWJsZV9vdmVyX3F1b3Rh
IjogYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiksCiAgICAgICAgInNlcnZlcl9tb250aGx5
X3F1b3RhX2J5dGVzIjogbW9udGhseV9xdW90YSwKICAgICAgICAic2VydmVyX21vbnRobHlfcXVv
dGFfdGIiOiByb3VuZChtb250aGx5X3F1b3RhIC8gVElCLCA2KSwKICAgICAgICAic2VydmVyX21v
bnRobHlfcmVtYWluaW5nX2J5dGVzIjogbWF4KG1vbnRobHlfcXVvdGEgLSB0b3RhbF91c2VkLCAw
KSwKICAgICAgICAiYXZhaWxhYmxlX2lwcyI6IGF2YWlsYWJsZV9zZXJ2ZXJfaXBzKCksCiAgICAg
ICAgInRjX3N1cHBvcnRlZCI6IHRjX3N1cHBvcnRlZCgpLAogICAgICAgICJxb3NfZW5hYmxlZCI6
IHFvc19lbmFibGVkKGNvbm4pLAogICAgICAgICJxb3NfdG90YWxfbWJwcyI6IHFvc190b3RhbF9t
YnBzKGNvbm4pLAogICAgICAgICJxb3NfcHJvZmlsZSI6IHFvc19wcm9maWxlKGNvbm4pLAogICAg
ICAgICJxb3Nfd2VpZ2h0cyI6IHFvc193ZWlnaHRzX2Zvcihxb3NfcHJvZmlsZShjb25uKSksCiAg
ICAgICAgIm5pZ2h0X2ZyZWUiOiBuaWdodF9mcmVlX3N0YXR1cyhjb25uKSwKICAgICAgICAidG90
YWxzIjogewogICAgICAgICAgICAidXNlcl9jb3VudCI6IGxlbihyb3dzKSwKICAgICAgICAgICAg
InVwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAgICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiB0
b3RhbF9kb3duLAogICAgICAgICAgICAidXNlZF9ieXRlcyI6IHRvdGFsX3VzZWQsCiAgICAgICAg
ICAgICJzcGVlZF9icHMiOiB0b3RhbF9zcGVlZCwKICAgICAgICB9LAogICAgICAgICJ1c2VycyI6
IFsKICAgICAgICAgICAgd2ViX3VzZXJfcGF5bG9hZChyb3csIHJvd3MsIG1vbnRobHlfcXVvdGEs
IHNwZWVkcy5nZXQoaW50KHJvd1siaWQiXSkpKQogICAgICAgICAgICBmb3Igcm93IGluIHJvd3MK
ICAgICAgICBdLAogICAgfQoKCmNsYXNzIFNiVXNlcldlYlNlcnZlcihodHRwLnNlcnZlci5UaHJl
YWRpbmdIVFRQU2VydmVyKToKICAgIGFsbG93X3JldXNlX2FkZHJlc3MgPSBUcnVlCiAgICBkYWVt
b25fdGhyZWFkcyA9IFRydWUKCgpjbGFzcyBBZG1pbldlYkhhbmRsZXIoaHR0cC5zZXJ2ZXIuQmFz
ZUhUVFBSZXF1ZXN0SGFuZGxlcik6CiAgICBzZXJ2ZXJfdmVyc2lvbiA9ICJzYi11c2VyLWFkbWlu
IgogICAgc3lzX3ZlcnNpb24gPSAiIgogICAgbWF4X2JvZHlfYnl0ZXMgPSA2NTUzNgogICAgc3Vi
X3JvdXRlX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vdXNlci8oW2EtZjAtOV17NjR9KS8o
Y2xhc2gtY2FtcHVzLWZyZWV8cHJveGllc3xkaXJlY3QtcnVsZXMpJCIKICAgICkKICAgIGFkbWlu
X2xvZ2luX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vYWRtaW4vbG9naW4vKFthLWYwLTld
ezY0fSkvPyQiCiAgICApCiAgICBhZG1pbl9yb3V0ZV9yZSA9IHJlLmNvbXBpbGUoCiAgICAgICAg
ciJeL2FkbWluKD86LyhhcGkoPzovLiopPykpPy8/JCIKICAgICkKICAgIHByb3h5X2hlYWRlcnMg
PSAoIlgtRm9yd2FyZGVkLUZvciIsICJYLVJlYWwtSVAiLCAiRm9yd2FyZGVkIikKCiAgICBkZWYg
bG9nX21lc3NhZ2Uoc2VsZiwgX2Zvcm1hdDogc3RyLCAqX2FyZ3M6IG9iamVjdCkgLT4gTm9uZToK
ICAgICAgICAjIFVSTCBwYXRocyBjb250YWluIGFkbWluaXN0cmF0b3IgY3JlZGVudGlhbHMuIE5l
dmVyIGNvcHkgdGhlbSB0byBsb2dzLgogICAgICAgIHJldHVybgoKICAgIGRlZiBfc2VjdXJpdHlf
aGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIkNhY2hlLUNv
bnRyb2wiLCAibm8tc3RvcmUsIG1heC1hZ2U9MCIpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigi
UHJhZ21hIiwgIm5vLWNhY2hlIikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJSZWZlcnJlci1Q
b2xpY3kiLCAibm8tcmVmZXJyZXIiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlgtQ29udGVu
dC1UeXBlLU9wdGlvbnMiLCAibm9zbmlmZiIpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiWC1G
cmFtZS1PcHRpb25zIiwgIkRFTlkiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoCiAgICAgICAg
ICAgICJDb250ZW50LVNlY3VyaXR5LVBvbGljeSIsCiAgICAgICAgICAgICJkZWZhdWx0LXNyYyAn
bm9uZSc7IHNjcmlwdC1zcmMgJ3Vuc2FmZS1pbmxpbmUnOyBzdHlsZS1zcmMgJ3Vuc2FmZS1pbmxp
bmUnOyAiCiAgICAgICAgICAgICJjb25uZWN0LXNyYyAnc2VsZic7IGltZy1zcmMgJ3NlbGYnIGRh
dGE6OyBiYXNlLXVyaSAnbm9uZSc7IGZvcm0tYWN0aW9uICdzZWxmJzsgIgogICAgICAgICAgICAi
ZnJhbWUtYW5jZXN0b3JzICdub25lJyIsCiAgICAgICAgKQoKICAgIGRlZiBfc2VuZF9ieXRlcygK
ICAgICAgICBzZWxmLAogICAgICAgIHN0YXR1czogaW50LAogICAgICAgIGJvZHk6IGJ5dGVzLAog
ICAgICAgIGNvbnRlbnRfdHlwZTogc3RyLAogICAgICAgIGhlYWRlcnM6IGRpY3Rbc3RyLCBzdHJd
IHwgTm9uZSA9IE5vbmUsCiAgICApIC0+IE5vbmU6CiAgICAgICAgc2VsZi5zZW5kX3Jlc3BvbnNl
KHN0YXR1cykKICAgICAgICBzZWxmLl9zZWN1cml0eV9oZWFkZXJzKCkKICAgICAgICBzZWxmLnNl
bmRfaGVhZGVyKCJDb250ZW50LVR5cGUiLCBjb250ZW50X3R5cGUpCiAgICAgICAgZm9yIG5hbWUs
IHZhbHVlIGluIChoZWFkZXJzIG9yIHt9KS5pdGVtcygpOgogICAgICAgICAgICBzZWxmLnNlbmRf
aGVhZGVyKG5hbWUsIHZhbHVlKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIkNvbnRlbnQtTGVu
Z3RoIiwgc3RyKGxlbihib2R5KSkpCiAgICAgICAgc2VsZi5lbmRfaGVhZGVycygpCiAgICAgICAg
c2VsZi53ZmlsZS53cml0ZShib2R5KQoKICAgIGRlZiBfc2VuZF9qc29uKHNlbGYsIHN0YXR1czog
aW50LCBwYXlsb2FkOiBkaWN0W3N0ciwgb2JqZWN0XSkgLT4gTm9uZToKICAgICAgICBib2R5ID0g
anNvbi5kdW1wcyhwYXlsb2FkLCBlbnN1cmVfYXNjaWk9RmFsc2UsIHNlcGFyYXRvcnM9KCIsIiwg
IjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgc2VsZi5fc2VuZF9ieXRlcyhzdGF0dXMsIGJv
ZHksICJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0PXV0Zi04IikKCiAgICBkZWYgX2Vycm9yKHNl
bGYsIHN0YXR1czogaW50LCBtZXNzYWdlOiBzdHIpIC0+IE5vbmU6CiAgICAgICAgc2VsZi5fc2Vu
ZF9qc29uKHN0YXR1cywgeyJlcnJvciI6IG1lc3NhZ2V9KQoKICAgIGRlZiBfcm91dGUoc2VsZikg
LT4gdHVwbGVbc3RyIHwgTm9uZSwgc3RyXToKICAgICAgICBwYXRoID0gdXJsbGliLnBhcnNlLnVy
bHNwbGl0KHNlbGYucGF0aCkucGF0aAogICAgICAgIHN1Yl9tYXRjaCA9IHNlbGYuc3ViX3JvdXRl
X3JlLmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlmIHN1Yl9tYXRjaCBpcyBub3QgTm9uZToKICAg
ICAgICAgICAgcmV0dXJuIHN1Yl9tYXRjaC5ncm91cCgxKSwgc3ViX21hdGNoLmdyb3VwKDIpCiAg
ICAgICAgbG9naW5fbWF0Y2ggPSBzZWxmLmFkbWluX2xvZ2luX3JlLmZ1bGxtYXRjaChwYXRoKQog
ICAgICAgIGlmIGxvZ2luX21hdGNoIGlzIG5vdCBOb25lOgogICAgICAgICAgICByZXR1cm4gbG9n
aW5fbWF0Y2guZ3JvdXAoMSksICJhZG1pbl9sb2dpbiIKICAgICAgICBpZiBwYXRoID09ICIvIjoK
ICAgICAgICAgICAgcmV0dXJuIE5vbmUsICJyZWRpcmVjdF9hZG1pbiIKICAgICAgICBhZG1pbl9t
YXRjaCA9IHNlbGYuYWRtaW5fcm91dGVfcmUuZnVsbG1hdGNoKHBhdGgpCiAgICAgICAgaWYgYWRt
aW5fbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBOb25lLCBhZG1pbl9tYXRj
aC5ncm91cCgxKSBvciAicGFnZSIKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi
6aG16Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikKCiAgICBkZWYgX2lzX2RpcmVjdF9sb2NhbF90
dW5uZWwoc2VsZikgLT4gYm9vbDoKICAgICAgICBjbGllbnRfaXAgPSAoc2VsZi5jbGllbnRfYWRk
cmVzc1swXSBvciAiIikgaWYgc2VsZi5jbGllbnRfYWRkcmVzcyBlbHNlICIiCiAgICAgICAgaWYg
Y2xpZW50X2lwIG5vdCBpbiB7IjEyNy4wLjAuMSIsICI6OjEiLCAiOjpmZmZmOjEyNy4wLjAuMSJ9
OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICByZXR1cm4gbm90IGFueShzZWxmLmhl
YWRlcnMuZ2V0KGhlYWRlcikgZm9yIGhlYWRlciBpbiBzZWxmLnByb3h5X2hlYWRlcnMpCgogICAg
ZGVmIF9pc19odHRwc19yZXF1ZXN0KHNlbGYpIC0+IGJvb2w6CiAgICAgICAgcmV0dXJuIChzZWxm
LmhlYWRlcnMuZ2V0KCJYLUZvcndhcmRlZC1Qcm90byIpIG9yICIiKS5zdHJpcCgpLmxvd2VyKCkg
PT0gImh0dHBzIgoKICAgIGRlZiBfc2Vzc2lvbl9jb29raWUoc2VsZikgLT4gc3RyOgogICAgICAg
IHJhd19jb29raWUgPSBzZWxmLmhlYWRlcnMuZ2V0KCJDb29raWUiKSBvciAiIgogICAgICAgIGZv
ciBwYXJ0IGluIHJhd19jb29raWUuc3BsaXQoIjsiKToKICAgICAgICAgICAgbmFtZSwgc2VwLCB2
YWx1ZSA9IHBhcnQuc3RyaXAoKS5wYXJ0aXRpb24oIj0iKQogICAgICAgICAgICBpZiBzZXAgYW5k
IG5hbWUgPT0gQURNSU5fU0VTU0lPTl9DT09LSUU6CiAgICAgICAgICAgICAgICByZXR1cm4gdmFs
dWUuc3RyaXAoKQogICAgICAgIHJldHVybiAiIgoKICAgIGRlZiBfYXV0aG9yaXplX2FkbWluKHNl
bGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3FsaXRlMy5Sb3c6CiAgICAgICAgaWYg
bm90IHNlbGYuX2lzX2RpcmVjdF9sb2NhbF90dW5uZWwoKToKICAgICAgICAgICAgaWYgbm90IGlz
X3ZhbGlkX2FkbWluX3Nlc3Npb24oY29ubiwgc2VsZi5fc2Vzc2lvbl9jb29raWUoKSk6CiAgICAg
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi55m75b2V5bey5aSx5pWI5oiW
5pyq5o6I5p2D77yM6K+35Zyo5pyN5Yqh5Zmo6L+Q6KGMIHNiLXVzZXIgbG9naW4tdXJsIOiOt+WP
lueZu+W9lemTvuaOpeOAgiIpCiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBG
Uk9NIHVzZXJzIFdIRVJFIGlzX2FkbWluPTEgT1JERVIgQlkgaWQgTElNSVQgMSIpLmZldGNob25l
KCkKICAgICAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDUwMywgIuWwmuacquWIm+W7uueuoeeQhuWRmOi0puWPt++8jOivt+WFiOWcqOacjeWKoeWZ
qOi/kOihjCBzYi11c2VyIGFkZCBhZG1pbiAw44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAg
ZGVmIF9zZW5kX2xvZ2luX3JlcXVpcmVkX3BhZ2Uoc2VsZiwgbWVzc2FnZTogc3RyKSAtPiBOb25l
OgogICAgICAgIHBhZ2VfaHRtbCA9ICgKICAgICAgICAgICAgIjwhZG9jdHlwZSBodG1sPjxodG1s
IGxhbmc9J3poLUNOJz48aGVhZD48bWV0YSBjaGFyc2V0PSd1dGYtOCc+IgogICAgICAgICAgICAi
PG1ldGEgbmFtZT0ndmlld3BvcnQnIGNvbnRlbnQ9J3dpZHRoPWRldmljZS13aWR0aCxpbml0aWFs
LXNjYWxlPTEnPiIKICAgICAgICAgICAgIjx0aXRsZT7pnIDopoHnrqHnkIblkZjmjojmnYM8L3Rp
dGxlPjxzdHlsZT4iCiAgICAgICAgICAgICJib2R5e21hcmdpbjowO21pbi1oZWlnaHQ6MTAwdmg7
ZGlzcGxheTpncmlkO3BsYWNlLWl0ZW1zOmNlbnRlcjtiYWNrZ3JvdW5kOiNGNkY2RjM7Y29sb3I6
IzE4MTgxQjsiCiAgICAgICAgICAgICJmb250LWZhbWlseTpJbnRlciwnUGluZ0ZhbmcgU0MnLCdN
aWNyb3NvZnQgWWFIZWknLHN5c3RlbS11aSxzYW5zLXNlcmlmO3BhZGRpbmc6MjBweDt9IgogICAg
ICAgICAgICAiLmNhcmR7bWF4LXdpZHRoOjQ2MHB4O3dpZHRoOjEwMCU7YmFja2dyb3VuZDojZmZm
O2JvcmRlcjoxcHggc29saWQgI0U0RTRFMDtib3JkZXItcmFkaXVzOjE2cHg7IgogICAgICAgICAg
ICAicGFkZGluZzoyOHB4O2JveC1zaGFkb3c6MCA4cHggMjRweCByZ2JhKDI0LDI0LDI3LC4wNik7
fSIKICAgICAgICAgICAgImgxe21hcmdpbjowIDAgMTBweDtmb250LXNpemU6MjBweDt9cHttYXJn
aW46MCAwIDE0cHg7Y29sb3I6IzUyNTI1Qjtmb250LXNpemU6MTRweDtsaW5lLWhlaWdodDoxLjY7
fSIKICAgICAgICAgICAgImNvZGV7ZGlzcGxheTpibG9jaztwYWRkaW5nOjEwcHggMTJweDtib3Jk
ZXItcmFkaXVzOjEwcHg7YmFja2dyb3VuZDojRjRGNEYwO2NvbG9yOiMwRjc2NkU7IgogICAgICAg
ICAgICAiZm9udC1mYW1pbHk6dWktbW9ub3NwYWNlLFNGTW9uby1SZWd1bGFyLENvbnNvbGFzLG1v
bm9zcGFjZTtmb250LXNpemU6MTNweDt9IgogICAgICAgICAgICAiPC9zdHlsZT48L2hlYWQ+PGJv
ZHk+PGRpdiBjbGFzcz0nY2FyZCc+IgogICAgICAgICAgICAiPGgxPueuoeeQhuaOp+WItuWPsOac
queZu+W9lTwvaDE+IgogICAgICAgICAgICBmIjxwPntodG1sLmVzY2FwZShtZXNzYWdlKX08L3A+
IgogICAgICAgICAgICAiPHA+6K+35ZyoIFZQUyDnu4jnq6/miafooYzku6XkuIvlkb3ku6Tojrfl
j5bkuIDmrKHmgKfnmbvlvZXpk77mjqXvvIjngrnlh7vlkI7mnKzmtY/op4jlmajlsIbkv53mjIEg
MzAg5aSp5YWN5a+G6K6/6ZeuIDxjb2RlPi9hZG1pbjwvY29kZT7vvInvvJo8L3A+IgogICAgICAg
ICAgICAiPGNvZGU+c2ItdXNlciBsb2dpbi11cmw8L2NvZGU+IgogICAgICAgICAgICAiPC9kaXY+
PC9ib2R5PjwvaHRtbD4iCiAgICAgICAgKS5lbmNvZGUoInV0Zi04IikKICAgICAgICBzZWxmLl9z
ZW5kX2J5dGVzKDQwMywgcGFnZV9odG1sLCAidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKCiAg
ICBkZWYgX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oc2VsZiwgY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uLCB0b2tlbjogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICByb3cgPSBjb25uLmV4
ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdG9rZW49PyIsICh0b2tlbiwpKS5mZXRj
aG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5vbmUgb3Igbm90IHJvd1siZW5hYmxlZCJdOgogICAg
ICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi6K6i6ZiF5Luk54mM5peg5pWI5oiW
55So5oi35bey5YGc55So44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAgZGVmIF9qc29uX2Jv
ZHkoc2VsZikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0
ZV9oZWFkZXJzKCkKICAgICAgICByYXdfbGVuZ3RoID0gc2VsZi5oZWFkZXJzLmdldCgiQ29udGVu
dC1MZW5ndGgiKQogICAgICAgIHRyeToKICAgICAgICAgICAgbGVuZ3RoID0gaW50KHJhd19sZW5n
dGggb3IgIiIpCiAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+35rGC6ZW/5bqm5peg5pWI44CCIikgZnJvbSBl
eGMKICAgICAgICBpZiBsZW5ndGggPCAwIG9yIGxlbmd0aCA+IHNlbGYubWF4X2JvZHlfYnl0ZXM6
CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MTMsICLor7fmsYLlhoXlrrnov4fl
pKfjgIIiKQogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMoc2VsZi5y
ZmlsZS5yZWFkKGxlbmd0aCkpCiAgICAgICAgZXhjZXB0IChqc29uLkpTT05EZWNvZGVFcnJvciwg
VW5pY29kZURlY29kZUVycm9yKSBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDAsICJKU09OIOWGheWuueaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAgaWYgbm90
IGlzaW5zdGFuY2UoZGF0YSwgZGljdCk6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJv
cig0MDAsICJKU09OIOmhtuWxguW/hemhu+aYr+WvueixoeOAgiIpCiAgICAgICAgcmV0dXJuIGRh
dGEKCiAgICBkZWYgX3JlcXVpcmVfd3JpdGVfaGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAg
IGlmIHNlbGYuaGVhZGVycy5nZXQoIlgtU0ItQWRtaW4iKSAhPSAiMSI6CiAgICAgICAgICAgIHJh
aXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLnvLrlsJHnrqHnkIbmk43kvZznoa7orqTmoIflpLTj
gIIiKQogICAgICAgIGlmIG5vdCBzZWxmLmhlYWRlcnMuZ2V0KCJDb250ZW50LVR5cGUiLCAiIiku
bG93ZXIoKS5zdGFydHN3aXRoKCJhcHBsaWNhdGlvbi9qc29uIik6CiAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MTUsICLor7fmsYLlhoXlrrnlv4XpobvmmK8gSlNPTuOAgiIpCgog
ICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5fY29ubmVjdGlvbihz
ZWxmKToKICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICB3aXRoIGNvbnRl
eHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICB5aWVsZCBj
b25uLCBzZWxmLl9hdXRob3JpemVfYWRtaW4oY29ubikKCiAgICBAY29udGV4dGxpYi5jb250ZXh0
bWFuYWdlcgogICAgZGVmIF9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKHNlbGYpOgogICAgICAg
IHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3RfcmVhZG9ubHkoKSkgYXMgY29ubjoKICAg
ICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5fYXV0aG9yaXplX2FkbWluKGNvbm4pCgogICAgQHN0
YXRpY21ldGhvZAogICAgZGVmIF9xdWlldF9jYWxsKGZ1bmN0aW9uLCBjb25uOiBzcWxpdGUzLkNv
bm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSwgKmV4dHJhOiBvYmplY3QpIC0+IE5v
bmU6CiAgICAgICAgd2l0aCBjb250ZXh0bGliLnJlZGlyZWN0X3N0ZG91dChpby5TdHJpbmdJTygp
KToKICAgICAgICAgICAgZnVuY3Rpb24oY29ubiwgYXJncywgKmV4dHJhKQoKICAgIEBzdGF0aWNt
ZXRob2QKICAgIGRlZiBfd2ViX3VzZXIoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB1c2VybmFt
ZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1h
dGNoKHVzZXJuYW1lKToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIueU
qOaIt+WQjeagvOW8j+aXoOaViOOAgiIpCiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxF
Q1QgKiBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUo
KQogICAgICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNDA0LCAi55So5oi35LiN5a2Y5Zyo44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAgZGVm
IF9kaXNwYXRjaChzZWxmKSAtPiBOb25lOgogICAgICAgIHRva2VuLCByZXNvdXJjZSA9IHNlbGYu
X3JvdXRlKCkKICAgICAgICBxdWVyeV9wYXJhbXMgPSB1cmxsaWIucGFyc2UucGFyc2VfcXModXJs
bGliLnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucXVlcnkpCiAgICAgICAgaWYgKAogICAgICAg
ICAgICBzZWxmLmNvbW1hbmQgPT0gIkdFVCIKICAgICAgICAgICAgYW5kIHJlc291cmNlID09ICJw
cm94aWVzIgogICAgICAgICAgICBhbmQgKHF1ZXJ5X3BhcmFtcy5nZXQoInBvb2wiKSBvciBbIiJd
KVswXSA9PSAiYXV0byIKICAgICAgICApOgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xv
c2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICByb3cgPSBz
ZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAgICAg
ICAgeWFtbF9ib2R5ID0gcmVuZGVyX3VzZXJfYXV0b19wb29sX3Byb3hpZXNfeWFtbChjb25uLCBy
b3cpLmVuY29kZSgidXRmLTgiKQogICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKDIwMCwgeWFt
bF9ib2R5LCAidGV4dC95YW1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgaW4geyJjbGFzaC1j
YW1wdXMtZnJlZSIsICJwcm94aWVzIn06CiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6
CiAgICAgICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNv
bm46CiAgICAgICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlw
dGlvbihjb25uLCB0b2tlbikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4s
IHJlbmRlcj1UcnVlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAgICBy
b3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgaWQ9PyIsIChyb3db
ImlkIl0sKSkuZmV0Y2hvbmUoKQogICAgICAgICAgICAgICAgICAgIGV2ZXJ5b25lID0gYWxsX3Vz
ZXJzKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgbW9udGhseV9xdW90YSA9IHNlcnZlcl9tb250
aGx5X3F1b3RhKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgdGFyZ2V0ID0gVVNFUlNfRElSIC8g
dG9rZW4gLyByZXNvdXJjZQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCB0YXJnZXQuaXNfZmls
ZSgpOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi
6K6i6ZiF5paH5Lu25LiN5a2Y5Zyo77yM6K+36L+Q6KGMIHNiLXVzZXIgcmVuZGVy44CCIikKICAg
ICAgICAgICAgICAgICAgICBoZWFkZXJzID0gewogICAgICAgICAgICAgICAgICAgICAgICAiU3Vi
c2NyaXB0aW9uLVVzZXJpbmZvIjogc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcigKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEKICAgICAg
ICAgICAgICAgICAgICAgICAgKSwKICAgICAgICAgICAgICAgICAgICAgICAgIlByb2ZpbGUtVXBk
YXRlLUludGVydmFsIjogIjEiLAogICAgICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAg
ICAgICBpZiByZXNvdXJjZSA9PSAiY2xhc2gtY2FtcHVzLWZyZWUiOgogICAgICAgICAgICAgICAg
ICAgICAgICBoZWFkZXJzWyJDb250ZW50LURpc3Bvc2l0aW9uIl0gPSBzdWJzY3JpcHRpb25fY29u
dGVudF9kaXNwb3NpdGlvbihyb3cpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRl
cygKICAgICAgICAgICAgICAgICAgICAgICAgMjAwLAogICAgICAgICAgICAgICAgICAgICAgICB0
YXJnZXQucmVhZF9ieXRlcygpLAogICAgICAgICAgICAgICAgICAgICAgICAidGV4dC95YW1sOyBj
aGFyc2V0PXV0Zi04IiwKICAgICAgICAgICAgICAgICAgICAgICAgaGVhZGVycywKICAgICAgICAg
ICAgICAgICAgICApCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQg
PT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJkaXJlY3QtcnVsZXMiOgogICAgICAgICAgICBtb2Rl
X3BhcmFtID0gKHF1ZXJ5X3BhcmFtcy5nZXQoIm1vZGUiKSBvciBbIiJdKVswXQogICAgICAgICAg
ICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAg
ICAgICAgICAgICAgICByb3cgPSBzZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4s
IHRva2VuKQogICAgICAgICAgICAgICAgaWYgbW9kZV9wYXJhbSA9PSAibmlnaHQtY24iOgogICAg
ICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJlbmRlcl91c2VyX25pZ2h0X2NuX3J1bGVzX3lh
bWwoY29ubiwgcm93KS5lbmNvZGUoInV0Zi04IikKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAg
ICAgICAgICAgICAgICAgeWFtbF9ib2R5ID0gcmVuZGVyX3VzZXJfZGlyZWN0X3J1bGVzX3lhbWwo
Y29ubiwgcm93KS5lbmNvZGUoInV0Zi04IikKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygy
MDAsIHlhbWxfYm9keSwgInRleHQveWFtbDsgY2hhcnNldD11dGYtOCIpCiAgICAgICAgICAgIHJl
dHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJh
ZG1pbl9sb2dpbiI6CiAgICAgICAgICAgIGFzc2VydCB0b2tlbiBpcyBub3QgTm9uZQogICAgICAg
ICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0bGli
LmNsb3NpbmcoY29ubmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHNlc3Npb25f
aWQgPSBjb25zdW1lX2FkbWluX2xvZ2luX3Rva2VuKGNvbm4sIHRva2VuKQogICAgICAgICAgICBp
ZiBub3Qgc2Vzc2lvbl9pZDoKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVxdWly
ZWRfcGFnZSgi6K+l5LiA5qyh5oCn55m75b2V6ZO+5o6l5bey6L+H5pyf5oiW5bey6KKr5L2/55So
77yM6K+36YeN5paw55Sf5oiQ44CCIikKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAg
ICBzZWN1cmVfYXR0ciA9ICI7IFNlY3VyZSIgaWYgc2VsZi5faXNfaHR0cHNfcmVxdWVzdCgpIGVs
c2UgIiIKICAgICAgICAgICAgY29va2llX3ZhbCA9ICgKICAgICAgICAgICAgICAgIGYie0FETUlO
X1NFU1NJT05fQ09PS0lFfT17c2Vzc2lvbl9pZH07IFBhdGg9L2FkbWluOyAiCiAgICAgICAgICAg
ICAgICBmIkh0dHBPbmx5OyBTYW1lU2l0ZT1MYXh7c2VjdXJlX2F0dHJ9OyBNYXgtQWdlPXtBRE1J
Tl9TRVNTSU9OX1RUTF9TRUNPTkRTfSIKICAgICAgICAgICAgKQogICAgICAgICAgICBzZWxmLl9z
ZW5kX2J5dGVzKAogICAgICAgICAgICAgICAgMzAyLAogICAgICAgICAgICAgICAgYiIiLAogICAg
ICAgICAgICAgICAgInRleHQvcGxhaW47IGNoYXJzZXQ9dXRmLTgiLAogICAgICAgICAgICAgICAg
eyJMb2NhdGlvbiI6ICIvYWRtaW4iLCAiU2V0LUNvb2tpZSI6IGNvb2tpZV92YWx9LAogICAgICAg
ICAgICApCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2xv
Z291dCIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIHNlbGYuX3JlcXVp
cmVfd3JpdGVfaGVhZGVycygpCiAgICAgICAgICAgIHNpZCA9IHNlbGYuX3Nlc3Npb25fY29va2ll
KCkKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHdpdGgg
Y29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgICAg
ICByZXZva2VfYWRtaW5fc2Vzc2lvbihjb25uLCBzaWQpCiAgICAgICAgICAgIHNlY3VyZV9hdHRy
ID0gIjsgU2VjdXJlIiBpZiBzZWxmLl9pc19odHRwc19yZXF1ZXN0KCkgZWxzZSAiIgogICAgICAg
ICAgICBjbGVhcl9jb29raWUgPSBmIntBRE1JTl9TRVNTSU9OX0NPT0tJRX09OyBQYXRoPS9hZG1p
bjsgSHR0cE9ubHk7IFNhbWVTaXRlPUxheHtzZWN1cmVfYXR0cn07IE1heC1BZ2U9MCIKICAgICAg
ICAgICAgYm9keSA9IGpzb24uZHVtcHMoeyJvayI6IFRydWV9LCBlbnN1cmVfYXNjaWk9RmFsc2Us
IHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNlbGYu
X3NlbmRfYnl0ZXMoMjAwLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hhcnNldD11dGYtOCIs
IHsiU2V0LUNvb2tpZSI6IGNsZWFyX2Nvb2tpZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAg
ICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJyZWRpcmVjdF9hZG1p
biI6CiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMzAyLCBiIiIsICJ0ZXh0L3BsYWluOyBj
aGFyc2V0PXV0Zi04IiwgeyJMb2NhdGlvbiI6ICIvYWRtaW4ifSkKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInBhZ2Ui
OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRv
bmx5X2Nvbm5lY3Rpb24oKToKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgICAg
ICBpZiBub3QgQURNSU5fUEFHRV9QQVRILmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNTAzLCAi566h55CG5ZGY6aG16Z2i5bCa5pyq5a6J6KOF44CC
IikKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMjAwLCBBRE1JTl9QQUdFX1BBVEgu
cmVhZF9ieXRlcygpLCAidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAgZXhj
ZXB0IFdlYlJlcXVlc3RFcnJvciBhcyBleGM6CiAgICAgICAgICAgICAgICBpZiBleGMuc3RhdHVz
ID09IDQwMzoKICAgICAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2xvZ2luX3JlcXVpcmVkX3Bh
Z2Uoc3RyKGV4YykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBy
YWlzZQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9zeXN0
ZW0iIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fcmVhZG9ubHlfY29ubmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAg
ICBwYXlsb2FkID0gd2ViX3N5c3RlbV9wYXlsb2FkKCkKICAgICAgICAgICAgc2VsZi5fc2VuZF9q
c29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNl
ID09ICJhcGkvaGlzdG9yeSIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAg
cGFyYW1zID0gdXJsbGliLnBhcnNlLnBhcnNlX3FzKAogICAgICAgICAgICAgICAgdXJsbGliLnBh
cnNlLnVybHNwbGl0KHNlbGYucGF0aCkucXVlcnksIGtlZXBfYmxhbmtfdmFsdWVzPVRydWUKICAg
ICAgICAgICAgKQogICAgICAgICAgICByYXdfZGF5cyA9IHBhcmFtcy5nZXQoImRheXMiLCBbIjMw
Il0pWzBdLnN0cmlwKCkKICAgICAgICAgICAgaWYgbm90IHJhd19kYXlzOgogICAgICAgICAgICAg
ICAgZGF5cyA9IDMwCiAgICAgICAgICAgIGVsaWYgcmF3X2RheXMuaXNkaWdpdCgpOgogICAgICAg
ICAgICAgICAgZGF5cyA9IGludChyYXdfZGF5cykKICAgICAgICAgICAgZWxzZToKICAgICAgICAg
ICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcigKICAgICAgICAgICAgICAgICAgICA0MDAsIGYi
ZGF5cyDlv4XpobvmmK8gMSDliLAge0RBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTfSDkuYvpl7Tn
moTmlbTmlbDjgIIiCiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgIHVzZXJuYW1lID0gcGFy
YW1zLmdldCgidXNlcm5hbWUiLCBbIiJdKVswXQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWlu
X3JlYWRvbmx5X2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAg
IHBheWxvYWQgPSB3ZWJfaGlzdG9yeV9wYXlsb2FkKGNvbm4sIGRheXM9ZGF5cywgdXNlcm5hbWU9
dXNlcm5hbWUpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAg
ICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2RpcmVjdC1ydWxlcy9j
aGVjayIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxm
Ll9qc29uX2JvZHkoKQogICAgICAgICAgICBkb21haW5zID0gZGF0YS5nZXQoImRvbWFpbnMiKQog
ICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShkb21haW5zLCBsaXN0KToKICAgICAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJkb21haW5zIOW/hemhu+aYr+Wtl+espuS4
suWIl+ihqOOAgiIpCiAgICAgICAgICAgIGlwdjZfb25seSA9IGJvb2woZGF0YS5nZXQoImlwdjZf
b25seSIsIEZhbHNlKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25u
ZWN0aW9uKCk6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIHBheWxvYWQgPSBjaGVj
a19kaXJlY3RfZG9tYWlucyhkb21haW5zLCBpcHY2X29ubHk9aXB2Nl9vbmx5KQogICAgICAgICAg
ICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAg
ICAgaWYgcmVzb3VyY2UgPT0gImFwaS9kaXJlY3QtcnVsZXMiIGFuZCBzZWxmLmNvbW1hbmQgPT0g
IkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29ubmVjdGlvbigp
IGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IGRpcmVjdF9ydWxl
c19hcGlfcGF5bG9hZChjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXls
b2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9kaXJl
Y3QtcnVsZXMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBVVCI6CiAgICAgICAgICAgIGRhdGEgPSBz
ZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24o
KSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSBzYXZlX2RpcmVj
dF9ydWxlc19jb25maWcoY29ubiwgZGF0YSkKICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3Jp
cHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAg
ICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3VzZXJzIiBhbmQg
c2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5l
Y3Rpb24oKSBhcyAoY29ubiwgYWRtaW4pOgogICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29u
KDIwMCwgd2ViX3VzZXJzX3BheWxvYWQoY29ubiwgYWRtaW4pKQogICAgICAgICAgICByZXR1cm4K
CiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS91c2VycyIgYW5kIHNlbGYuY29tbWFuZCA9PSAi
UE9TVCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICB1
c2VybmFtZSA9IGRhdGEuZ2V0KCJ1c2VybmFtZSIpCiAgICAgICAgICAgIHF1b3RhX2diID0gZGF0
YS5nZXQoInF1b3RhX2diIikKICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UodXNlcm5hbWUs
IHN0cikgb3Igbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaCh1c2VybmFtZSk6CiAgICAgICAgICAg
ICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi55So5oi35ZCN5Y+q6IO95YyF5ZCr5a2X
5q+N44CB5pWw5a2X44CB5LiL5YiS57q/5ZKM6L+e5a2X56ym77yM6ZW/5bqmIDEtMzLjgIIiKQog
ICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX2diLCBib29sKSBvciBub3QgaXNpbnN0YW5j
ZShxdW90YV9nYiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4
uiBHQuOAgiIpCiAgICAgICAgICAgIG5vdGUgPSBwYXJzZV9ub3RlKGRhdGEuZ2V0KCJub3RlIiwg
IiIpKSBpZiAibm90ZSIgaW4gZGF0YSBlbHNlICIiCiAgICAgICAgICAgIGV4cGlyZXNfYXQgPSBw
YXJzZV9leHBpcmVzX2F0KGRhdGEuZ2V0KCJleHBpcmVzX2F0IiwgIiIpKSBpZiAiZXhwaXJlc19h
dCIgaW4gZGF0YSBlbHNlICIiCiAgICAgICAgICAgIHN1Yl9tb2RlID0gcGFyc2Vfc3ViX21vZGUo
ZGF0YS5nZXQoInN1Yl9tb2RlIiwgImNhbXB1cyIpKSBpZiAic3ViX21vZGUiIGluIGRhdGEgZWxz
ZSAiY2FtcHVzIgogICAgICAgICAgICBwcmlvcml0eSA9IHBhcnNlX3ByaW9yaXR5KGRhdGEuZ2V0
KCJwcmlvcml0eSIsICJzdGFuZGFyZCIpLCBpc19hZG1pbj1GYWxzZSkgaWYgInByaW9yaXR5IiBp
biBkYXRhIGVsc2UgInN0YW5kYXJkIgogICAgICAgICAgICBhc3NpZ25lZF9pcHMgPSAoCiAgICAg
ICAgICAgICAgICBwYXJzZV9hc3NpZ25lZF9pcHMoZGF0YS5nZXQoImFzc2lnbmVkX2lwcyIsIFtd
KSwgdmFsaWRhdGVfYXZhaWxhYmxlPVRydWUpCiAgICAgICAgICAgICAgICBpZiAiYXNzaWduZWRf
aXBzIiBpbiBkYXRhCiAgICAgICAgICAgICAgICBlbHNlIFtdCiAgICAgICAgICAgICkKICAgICAg
ICAgICAgZG93bl9tYnBzID0gcGFyc2Vfc3BlZWRfbWJwcyhkYXRhLmdldCgiZG93bl9tYnBzIiwg
MCksICLkuIvovb3kuIrpmZAiKSBpZiAiZG93bl9tYnBzIiBpbiBkYXRhIGVsc2UgMAogICAgICAg
ICAgICB1cF9tYnBzID0gcGFyc2Vfc3BlZWRfbWJwcyhkYXRhLmdldCgidXBfbWJwcyIsIDApLCAi
5LiK5Lyg5LiK6ZmQIikgaWYgInVwX21icHMiIGluIGRhdGEgZWxzZSAwCiAgICAgICAgICAgIHdp
dGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAg
ICAgICAgaWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgMSBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1l
PT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hvbmUoKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDA5LCAi55So5oi35bey5a2Y5Zyo44CCIikKICAgICAgICAgICAgICAg
IHNlbGYuX3F1aWV0X2NhbGwoCiAgICAgICAgICAgICAgICAgICAgY21kX2FkZCwKICAgICAgICAg
ICAgICAgICAgICBjb25uLAogICAgICAgICAgICAgICAgICAgIGFyZ3BhcnNlLk5hbWVzcGFjZSgK
ICAgICAgICAgICAgICAgICAgICAgICAgdXNlcm5hbWU9dXNlcm5hbWUsCiAgICAgICAgICAgICAg
ICAgICAgICAgIHF1b3RhX2diPXN0cihxdW90YV9nYiksCiAgICAgICAgICAgICAgICAgICAgICAg
IG5vdGU9bm90ZSwKICAgICAgICAgICAgICAgICAgICAgICAgZXhwaXJlc19hdD1leHBpcmVzX2F0
LAogICAgICAgICAgICAgICAgICAgICAgICBzdWJfbW9kZT1zdWJfbW9kZSwKICAgICAgICAgICAg
ICAgICAgICAgICAgcHJpb3JpdHk9cHJpb3JpdHksCiAgICAgICAgICAgICAgICAgICAgICAgIGFz
c2lnbmVkX2lwcz1hc3NpZ25lZF9pcHMsCiAgICAgICAgICAgICAgICAgICAgICAgIGRvd25fbWJw
cz1kb3duX21icHMsCiAgICAgICAgICAgICAgICAgICAgICAgIHVwX21icHM9dXBfbWJwcywKICAg
ICAgICAgICAgICAgICAgICApLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICBzZWxmLl9z
ZW5kX2pzb24oMjAxLCB7Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBp
ZiByZXNvdXJjZSA9PSAiYXBpL3NlcnZlci1xdW90YSIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFU
Q0giOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgaGFz
X3F1b3RhID0gInF1b3RhX3RiIiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19yZXNldF9kYXkgPSAi
YmlsbGluZ19yZXNldF9kYXkiIGluIGRhdGEKICAgICAgICAgICAgaGFzX2F1dG9fZGlzYWJsZSA9
ICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIgaW4gZGF0YQogICAgICAgICAgICBoYXNfcW9zX2Vu
YWJsZWQgPSAicW9zX2VuYWJsZWQiIGluIGRhdGEKICAgICAgICAgICAgaGFzX3Fvc190b3RhbCA9
ICJxb3NfdG90YWxfbWJwcyIgaW4gZGF0YQogICAgICAgICAgICBoYXNfcW9zX3Byb2ZpbGUgPSAi
cW9zX3Byb2ZpbGUiIGluIGRhdGEKICAgICAgICAgICAgaGFzX25pZ2h0X2VuYWJsZWQgPSAibmln
aHRfZnJlZV9lbmFibGVkIiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19uaWdodF9zdGFydCA9ICJu
aWdodF9mcmVlX3N0YXJ0IiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19uaWdodF9lbmQgPSAibmln
aHRfZnJlZV9lbmQiIGluIGRhdGEKICAgICAgICAgICAgaWYgbm90ICgKICAgICAgICAgICAgICAg
IGhhc19xdW90YQogICAgICAgICAgICAgICAgb3IgaGFzX3Jlc2V0X2RheQogICAgICAgICAgICAg
ICAgb3IgaGFzX2F1dG9fZGlzYWJsZQogICAgICAgICAgICAgICAgb3IgaGFzX3Fvc19lbmFibGVk
CiAgICAgICAgICAgICAgICBvciBoYXNfcW9zX3RvdGFsCiAgICAgICAgICAgICAgICBvciBoYXNf
cW9zX3Byb2ZpbGUKICAgICAgICAgICAgICAgIG9yIGhhc19uaWdodF9lbmFibGVkCiAgICAgICAg
ICAgICAgICBvciBoYXNfbmlnaHRfc3RhcnQKICAgICAgICAgICAgICAgIG9yIGhhc19uaWdodF9l
bmQKICAgICAgICAgICAgKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0
MDAsICLor7foh7PlsJHmj5DkvpvkuIDkuKrmnInmlYjnmoTmnI3liqHlmajphY3pop3jgIHotKbl
jZXjgIFRb1PmiJblpJzpl7TlhY3otLnml7bmrrXorr7nva7lrZfmrrXjgIIiKQogICAgICAgICAg
ICBxdW90YV9ieXRlczogaW50IHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3F1b3Rh
OgogICAgICAgICAgICAgICAgcXVvdGFfdGIgPSBkYXRhLmdldCgicXVvdGFfdGIiKQogICAgICAg
ICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV90YiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2Uo
cXVvdGFfdGIsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5pyN5Yqh5Zmo5pyI5rWB6YeP5b+F6aG75piv5pWw5a2X77yM
5Y2V5L2N5Li6IFRC44CCIikKICAgICAgICAgICAgICAgIHF1b3RhX2J5dGVzID0gcGFyc2Vfc2Vy
dmVyX3F1b3RhX3RiKHN0cihxdW90YV90YikpCiAgICAgICAgICAgIHJlc2V0X2RheTogaW50IHwg
Tm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Jlc2V0X2RheToKICAgICAgICAgICAgICAg
IHJlc2V0X2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRhdGEuZ2V0KCJiaWxsaW5nX3Jl
c2V0X2RheSIpKQogICAgICAgICAgICBhdXRvX2Rpc2FibGU6IGJvb2wgfCBOb25lID0gTm9uZQog
ICAgICAgICAgICBpZiBoYXNfYXV0b19kaXNhYmxlOgogICAgICAgICAgICAgICAgcmF3X2F1dG8g
PSBkYXRhLmdldCgiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEiKQogICAgICAgICAgICAgICAgaWYg
bm90IGlzaW5zdGFuY2UocmF3X2F1dG8sIGJvb2wpOgogICAgICAgICAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MDAsICJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSDlv4XpobvmmK/l
uIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAgYXV0b19kaXNhYmxlID0gcmF3X2F1dG8KICAg
ICAgICAgICAgbmV3X3Fvc19lbmFibGVkOiBib29sIHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAg
aWYgaGFzX3Fvc19lbmFibGVkOgogICAgICAgICAgICAgICAgcmF3X3FvcyA9IGRhdGEuZ2V0KCJx
b3NfZW5hYmxlZCIpCiAgICAgICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShyYXdfcW9zLCBi
b29sKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAicW9z
X2VuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAgICAgICAgICAgIG5ld19xb3Nf
ZW5hYmxlZCA9IHJhd19xb3MKICAgICAgICAgICAgbmV3X3Fvc190b3RhbDogaW50IHwgTm9uZSA9
IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Fvc190b3RhbDoKICAgICAgICAgICAgICAgIG5ld19x
b3NfdG90YWwgPSBwYXJzZV9xb3NfdG90YWxfbWJwcyhkYXRhLmdldCgicW9zX3RvdGFsX21icHMi
KSkKICAgICAgICAgICAgbmV3X3Fvc19wcm9maWxlOiBzdHIgfCBOb25lID0gTm9uZQogICAgICAg
ICAgICBpZiBoYXNfcW9zX3Byb2ZpbGU6CiAgICAgICAgICAgICAgICBuZXdfcW9zX3Byb2ZpbGUg
PSBwYXJzZV9xb3NfcHJvZmlsZShkYXRhLmdldCgicW9zX3Byb2ZpbGUiKSkKICAgICAgICAgICAg
bmV3X25pZ2h0X2VuYWJsZWQ6IGJvb2wgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNf
bmlnaHRfZW5hYmxlZDoKICAgICAgICAgICAgICAgIHJhd19uaWdodCA9IGRhdGEuZ2V0KCJuaWdo
dF9mcmVlX2VuYWJsZWQiKQogICAgICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X25p
Z2h0LCBib29sKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAw
LCAibmlnaHRfZnJlZV9lbmFibGVkIOW/hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgICAg
ICAgICBuZXdfbmlnaHRfZW5hYmxlZCA9IHJhd19uaWdodAogICAgICAgICAgICB3aXRoIHNlbGYu
X2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIGlm
IGhhc19uaWdodF9zdGFydCBvciBoYXNfbmlnaHRfZW5kOgogICAgICAgICAgICAgICAgICAgIGN1
cl9zdGFydCwgY3VyX2VuZCA9IG5pZ2h0X2ZyZWVfd2luZG93KGNvbm4pCiAgICAgICAgICAgICAg
ICAgICAgcmVxX3N0YXJ0ID0gZGF0YS5nZXQoIm5pZ2h0X2ZyZWVfc3RhcnQiKSBpZiBoYXNfbmln
aHRfc3RhcnQgZWxzZSBjdXJfc3RhcnQKICAgICAgICAgICAgICAgICAgICByZXFfZW5kID0gZGF0
YS5nZXQoIm5pZ2h0X2ZyZWVfZW5kIikgaWYgaGFzX25pZ2h0X2VuZCBlbHNlIGN1cl9lbmQKICAg
ICAgICAgICAgICAgICAgICB2YWxpZGF0ZV9uaWdodF9mcmVlX3dpbmRvdyhyZXFfc3RhcnQsIHJl
cV9lbmQpCiAgICAgICAgICAgICAgICBpZiBxdW90YV9ieXRlcyBpcyBub3QgTm9uZToKICAgICAg
ICAgICAgICAgICAgICBzZXRfc2VydmVyX21vbnRobHlfcXVvdGEoY29ubiwgcXVvdGFfYnl0ZXMp
CiAgICAgICAgICAgICAgICBpZiByZXNldF9kYXkgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAg
ICAgICAgc2V0X2JpbGxpbmdfcmVzZXRfZGF5KGNvbm4sIHJlc2V0X2RheSkKICAgICAgICAgICAg
ICAgIGlmIGF1dG9fZGlzYWJsZSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRf
YXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiwgYXV0b19kaXNhYmxlKQogICAgICAgICAgICAg
ICAgaWYgbmV3X3Fvc19lbmFibGVkIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNl
dF9xb3NfZW5hYmxlZChjb25uLCBuZXdfcW9zX2VuYWJsZWQpCiAgICAgICAgICAgICAgICBpZiBu
ZXdfcW9zX3RvdGFsIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9xb3NfdG90
YWxfbWJwcyhjb25uLCBuZXdfcW9zX3RvdGFsKQogICAgICAgICAgICAgICAgaWYgbmV3X3Fvc19w
cm9maWxlIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9xb3NfcHJvZmlsZShj
b25uLCBuZXdfcW9zX3Byb2ZpbGUpCiAgICAgICAgICAgICAgICBpZiBoYXNfbmlnaHRfc3RhcnQg
b3IgaGFzX25pZ2h0X2VuZDoKICAgICAgICAgICAgICAgICAgICBzZXRfbmlnaHRfZnJlZV93aW5k
b3coY29ubiwgcmVxX3N0YXJ0LCByZXFfZW5kKQogICAgICAgICAgICAgICAgaWYgbmV3X25pZ2h0
X2VuYWJsZWQgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0X25pZ2h0X2ZyZWVf
ZW5hYmxlZChjb25uLCBuZXdfbmlnaHRfZW5hYmxlZCkKICAgICAgICAgICAgICAgIHJhbl9ydW50
aW1lID0gRmFsc2UKICAgICAgICAgICAgICAgIG5lZWRzX3N1Yl9yZW5kZXIgPSAoCiAgICAgICAg
ICAgICAgICAgICAgcXVvdGFfYnl0ZXMgaXMgbm90IE5vbmUKICAgICAgICAgICAgICAgICAgICBv
ciBuZXdfbmlnaHRfZW5hYmxlZCBpcyBub3QgTm9uZQogICAgICAgICAgICAgICAgICAgIG9yIGhh
c19uaWdodF9zdGFydAogICAgICAgICAgICAgICAgICAgIG9yIGhhc19uaWdodF9lbmQKICAgICAg
ICAgICAgICAgICkKICAgICAgICAgICAgICAgIGlmIGF1dG9fZGlzYWJsZSBpcyBUcnVlOgogICAg
ICAgICAgICAgICAgICAgIHBvbGljeV9jaGFuZ2VkLCByZW1vdmVkX3BvcnRzID0gZW5mb3JjZV91
c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgaWYgcG9saWN5X2NoYW5nZWQ6
CiAgICAgICAgICAgICAgICAgICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0
cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAgICAgICAgICAgICAgICAgICAgIHJhbl9ydW50
aW1lID0gVHJ1ZQogICAgICAgICAgICAgICAgICAgIGVsaWYgbmVlZHNfc3ViX3JlbmRlciBhbmQg
YWxsX3VzZXJzKGNvbm4pOgogICAgICAgICAgICAgICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0
aW9ucyhjb25uKQogICAgICAgICAgICAgICAgZWxpZiBuZWVkc19zdWJfcmVuZGVyIGFuZCBhbGxf
dXNlcnMoY29ubik6CiAgICAgICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29u
bikKICAgICAgICAgICAgICAgIGlmIChuZXdfcW9zX2VuYWJsZWQgaXMgbm90IE5vbmUgb3IgbmV3
X3Fvc190b3RhbCBpcyBub3QgTm9uZSBvciBuZXdfcW9zX3Byb2ZpbGUgaXMgbm90IE5vbmUpIGFu
ZCBub3QgcmFuX3J1bnRpbWU6CiAgICAgICAgICAgICAgICAgICAgc3luY19xb3NfYW5kX3RjX2xp
bWl0cyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZX0p
CiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9IHJlLmZ1bGxtYXRjaChyImFwaS91
c2Vycy8oW14vXSspL3Jlc2V0LWNyZWRlbnRpYWxzIiwgcmVzb3VyY2UpCiAgICAgICAgaWYgbWF0
Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIHNlbGYuX3JlcXVpcmVf
d3JpdGVfaGVhZGVycygpCiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVv
dGUobWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlv
bigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3Vz
ZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAg
ICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWcqOe9
kemhteS4remHjee9rueuoeeQhuWRmOWHreaNruOAgiIpCiAgICAgICAgICAgICAgICBjb2xsZWN0
X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICAgICAg
ICAgICAgICBuZXdfdG9rZW4gPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgICAgICAgICAgICAg
IG5ld19wYXNzd29yZCA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgICAgICAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIHRva2VuPT8s
IHBhc3N3b3JkPT8sIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAg
ICAobmV3X3Rva2VuLCBuZXdfcGFzc3dvcmQsIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAg
ICAgICAgICAgICkKICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICAgICAgICAg
IGFwcGx5X3J1bnRpbWUoY29ubikKICAgICAgICAgICAgICAgIHVwZGF0ZWRfcm93ID0gZ2V0X3Vz
ZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBzdWJzY3JpcHRpb24gPSB1c2VyX2xp
bmsodXBkYXRlZF9yb3cpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBU
cnVlLCAidXNlcm5hbWUiOiB1c2VybmFtZSwgInN1YnNjcmlwdGlvbiI6IHN1YnNjcmlwdGlvbn0p
CiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9IHJlLmZ1bGxtYXRjaChyImFwaS91
c2Vycy8oW14vXSspL2RpcmVjdC1ydWxlcyIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFu
ZCBzZWxmLmNvbW1hbmQgPT0gIlBBVENIIjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIu
cGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pz
b25fYm9keSgpCiAgICAgICAgICAgIGdyb3VwcyA9IHZhbGlkYXRlX2RpcmVjdF9ydWxlX2dyb3Vw
c19pbnB1dChkYXRhLmdldCgiZ3JvdXBzIikpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5f
Y29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2Vs
Zi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZGlyZWN0X3J1bGVfZ3JvdXBz
PT8sIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAgICAoanNvbi5k
dW1wcyhncm91cHMsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSksIG5vd19pc28oKSwgcm93WyJpZCJd
KSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAg
ICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3Nl
bmRfanNvbigyMDAsIHsib2siOiBUcnVlLCAidXNlcm5hbWUiOiB1c2VybmFtZSwgImRpcmVjdF9y
dWxlX2dyb3VwcyI6IGdyb3Vwc30pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9
IHJlLmZ1bGxtYXRjaChyImFwaS91c2Vycy8oW14vXSspLyhxdW90YXxzdGF0dXN8cHJvZmlsZSki
LCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQQVRDSCI6
CiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVvdGUobWF0Y2guZ3JvdXAo
MSkpCiAgICAgICAgICAgIG9wZXJhdGlvbiA9IG1hdGNoLmdyb3VwKDIpCiAgICAgICAgICAgIGRh
dGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5l
Y3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dl
Yl91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgaWYgb3BlcmF0aW9uID09ICJx
dW90YSI6CiAgICAgICAgICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgicXVvdGFfZ2Ii
KQogICAgICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5v
dCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAg
ICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/pop3luqblv4Xpobvm
mK/mlbDlrZfvvIzljZXkvY3kuLogR0LjgIIiKQogICAgICAgICAgICAgICAgICAgIHNlbGYuX3F1
aWV0X2NhbGwoY21kX3F1b3RhLCBjb25uLCBhcmdwYXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9dXNl
cm5hbWUsIHF1b3RhX2diPXN0cihxdW90YV9nYikpKQogICAgICAgICAgICAgICAgZWxpZiBvcGVy
YXRpb24gPT0gInN0YXR1cyI6CiAgICAgICAgICAgICAgICAgICAgZW5hYmxlZCA9IGRhdGEuZ2V0
KCJlbmFibGVkIikKICAgICAgICAgICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShlbmFibGVk
LCBib29sKToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgImVuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAgICAgICAgICAgICAgICBp
ZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDMsICLkuI3og73lnKjnvZHpobXkuK3lgZznlKjnrqHnkIblkZjjgIIiKQogICAg
ICAgICAgICAgICAgICAgIHNlbGYuX3F1aWV0X2NhbGwoY21kX3RvZ2dsZSwgY29ubiwgYXJncGFy
c2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1lKSwgZW5hYmxlZCkKICAgICAgICAgICAgICAg
IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgdXBkYXRlczogZGljdFtzdHIsIG9iamVjdF0gPSB7
fQogICAgICAgICAgICAgICAgICAgIGlnbm9yZWRfYWRtaW5fZGVmYXVsdHMgPSBGYWxzZQogICAg
ICAgICAgICAgICAgICAgIGFkbWluX2d1YXJkX21zZyA9ICLnrqHnkIblkZjkuqvmnInmnIDpq5jk
vJjlhYjnuqfvvIzkuI3lj5fpmZDpgJ/jgIFJUCDliIbphY3jgIHliIbnuqfmiJbliLDmnJ/pmZDl
iLbjgIIiCiAgICAgICAgICAgICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAg
ICAgICAgICAgICAgICBpZiAibm90ZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAg
ICAgIHVwZGF0ZXNbIm5vdGUiXSA9IHBhcnNlX25vdGUoZGF0YS5nZXQoIm5vdGUiKSkKICAgICAg
ICAgICAgICAgICAgICAgICAgaWYgInN1Yl9tb2RlIiBpbiBkYXRhOgogICAgICAgICAgICAgICAg
ICAgICAgICAgICAgdXBkYXRlc1sic3ViX21vZGUiXSA9IHBhcnNlX3N1Yl9tb2RlKGRhdGEuZ2V0
KCJzdWJfbW9kZSIpKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAicXVvdGFfZ2IiIGluIGRh
dGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90
YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX2di
LCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV9nYiwgKHN0ciwgaW50LCBmbG9hdCkpOgog
ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAs
ICLmtYHph4/pop3luqblv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0LjgIIiKQogICAgICAg
ICAgICAgICAgICAgICAgICAgICAgaWYgcGFyc2VfcXVvdGFfZ2Ioc3RyKHF1b3RhX2diKSkgIT0g
MDoKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAwLCBhZG1pbl9ndWFyZF9tc2cpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZ25vcmVk
X2FkbWluX2RlZmF1bHRzID0gVHJ1ZQogICAgICAgICAgICAgICAgICAgICAgICBpZiAiZG93bl9t
YnBzIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgcGFyc2Vfc3BlZWRf
bWJwcyhkYXRhLmdldCgiZG93bl9tYnBzIiksICLkuIvovb3kuIrpmZAiKSAhPSAwOgogICAgICAg
ICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGFkbWlu
X2d1YXJkX21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlnbm9yZWRfYWRtaW5fZGVm
YXVsdHMgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJ1cF9tYnBzIiBpbiBkYXRh
OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgcGFyc2Vfc3BlZWRfbWJwcyhkYXRhLmdl
dCgidXBfbWJwcyIpLCAi5LiK5Lyg5LiK6ZmQIikgIT0gMDoKICAgICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBhZG1pbl9ndWFyZF9tc2cpCiAg
ICAgICAgICAgICAgICAgICAgICAgICAgICBpZ25vcmVkX2FkbWluX2RlZmF1bHRzID0gVHJ1ZQog
ICAgICAgICAgICAgICAgICAgICAgICBpZiAiYXNzaWduZWRfaXBzIiBpbiBkYXRhOgogICAgICAg
ICAgICAgICAgICAgICAgICAgICAgaWYgcGFyc2VfYXNzaWduZWRfaXBzKGRhdGEuZ2V0KCJhc3Np
Z25lZF9pcHMiKSwgdmFsaWRhdGVfYXZhaWxhYmxlPUZhbHNlKToKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBhZG1pbl9ndWFyZF9tc2cp
CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZ25vcmVkX2FkbWluX2RlZmF1bHRzID0gVHJ1
ZQogICAgICAgICAgICAgICAgICAgICAgICBpZiAiZXhwaXJlc19hdCIgaW4gZGF0YToKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIGlmIHBhcnNlX2V4cGlyZXNfYXQoZGF0YS5nZXQoImV4cGly
ZXNfYXQiKSkgIT0gIiI6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMCwgYWRtaW5fZ3VhcmRfbXNnKQogICAgICAgICAgICAgICAgICAgICAg
ICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IFRydWUKICAgICAgICAgICAgICAgICAgICAg
ICAgaWYgInByaW9yaXR5IiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcmF3
X3ByaW8gPSBkYXRhLmdldCgicHJpb3JpdHkiKQogICAgICAgICAgICAgICAgICAgICAgICAgICAg
aWYgcmF3X3ByaW8gbm90IGluIChOb25lLCAiIiwgImFkbWluIik6CiAgICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgYWRtaW5fZ3VhcmRfbXNn
KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IFRy
dWUKICAgICAgICAgICAgICAgICAgICAgICAgaWYgbm90IHVwZGF0ZXM6CiAgICAgICAgICAgICAg
ICAgICAgICAgICAgICBpZiBpZ25vcmVkX2FkbWluX2RlZmF1bHRzOgogICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgICAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLor7foh7PlsJHmj5DkvpvkuIDkuKropoHk
v67mlLnnmoTnlKjmiLflsZ7mgKfjgIIiKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAg
ICAgICAgICAgICAgICAgICAgIGlmICJxdW90YV9nYiIgaW4gZGF0YToKICAgICAgICAgICAgICAg
ICAgICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAgICAgICAgICAg
ICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2lu
c3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6puW/hemh
u+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAgICAgICAg
ICB1cGRhdGVzWyJxdW90YV9ieXRlcyJdID0gcGFyc2VfcXVvdGFfZ2Ioc3RyKHF1b3RhX2diKSkK
ICAgICAgICAgICAgICAgICAgICAgICAgaWYgIm5vdGUiIGluIGRhdGE6CiAgICAgICAgICAgICAg
ICAgICAgICAgICAgICB1cGRhdGVzWyJub3RlIl0gPSBwYXJzZV9ub3RlKGRhdGEuZ2V0KCJub3Rl
IikpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJleHBpcmVzX2F0IiBpbiBkYXRhOgogICAg
ICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1siZXhwaXJlc19hdCJdID0gcGFyc2VfZXhw
aXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19hdCIpKQogICAgICAgICAgICAgICAgICAgICAgICBp
ZiAic3ViX21vZGUiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJzdWJfbW9kZSJdID0gcGFyc2Vfc3ViX21vZGUoZGF0YS5nZXQoInN1Yl9tb2RlIikpCiAgICAg
ICAgICAgICAgICAgICAgICAgIGlmICJwcmlvcml0eSIgaW4gZGF0YToKICAgICAgICAgICAgICAg
ICAgICAgICAgICAgIHVwZGF0ZXNbInByaW9yaXR5Il0gPSBwYXJzZV9wcmlvcml0eShkYXRhLmdl
dCgicHJpb3JpdHkiKSwgaXNfYWRtaW49RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgICAgIGlm
ICJhc3NpZ25lZF9pcHMiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYXJz
ZWRfaXBzID0gcGFyc2VfYXNzaWduZWRfaXBzKGRhdGEuZ2V0KCJhc3NpZ25lZF9pcHMiKSwgdmFs
aWRhdGVfYXZhaWxhYmxlPVRydWUpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJhc3NpZ25lZF9pcHMiXSA9IGpzb24uZHVtcHMocGFyc2VkX2lwcywgc2VwYXJhdG9ycz0oIiwi
LCAiOiIpKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAiZG93bl9tYnBzIiBpbiBkYXRhOgog
ICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1siZG93bl9tYnBzIl0gPSBwYXJzZV9z
cGVlZF9tYnBzKGRhdGEuZ2V0KCJkb3duX21icHMiKSwgIuS4i+i9veS4iumZkCIpCiAgICAgICAg
ICAgICAgICAgICAgICAgIGlmICJ1cF9tYnBzIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAg
ICAgICAgICAgdXBkYXRlc1sidXBfbWJwcyJdID0gcGFyc2Vfc3BlZWRfbWJwcyhkYXRhLmdldCgi
dXBfbWJwcyIpLCAi5LiK5Lyg5LiK6ZmQIikKICAgICAgICAgICAgICAgICAgICAgICAgaWYgbm90
IHVwZGF0ZXM6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b5LiA5Liq6KaB5L+u5pS555qE55So5oi35bGe5oCn44CC
IikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSwg
ZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sidXBkYXRl
ZF9hdCJdID0gbm93X2lzbygpCiAgICAgICAgICAgICAgICAgICAgYXNzaWdubWVudHMgPSAiLCAi
LmpvaW4oZiJ7Y29sfT0/IiBmb3IgY29sIGluIHVwZGF0ZXMpCiAgICAgICAgICAgICAgICAgICAg
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAgICAgICBmIlVQREFURSB1c2VycyBTRVQg
e2Fzc2lnbm1lbnRzfSBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAgICAgICAgKCp1cGRh
dGVzLnZhbHVlcygpLCByb3dbImlkIl0pLAogICAgICAgICAgICAgICAgICAgICkKICAgICAgICAg
ICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCA9IGdl
dF91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgICAgIHJlY292ZXJlZCA9IG1h
eWJlX3JlY292ZXJfdXNlcihjb25uLCB1cGRhdGVkKQogICAgICAgICAgICAgICAgICAgIHBvbGlj
eV9jaGFuZ2VkLCByZW1vdmVkX3BvcnRzID0gKAogICAgICAgICAgICAgICAgICAgICAgICAoRmFs
c2UsIFtdKSBpZiByZWNvdmVyZWQgZWxzZSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAg
ICAgICAgICAgICAgICAgICApCiAgICAgICAgICAgICAgICAgICAgbmVlZHNfcnVudGltZSA9IGFu
eShrIGluIHVwZGF0ZXMgZm9yIGsgaW4gKCJhc3NpZ25lZF9pcHMiLCAiZG93bl9tYnBzIiwgInVw
X21icHMiLCAicHJpb3JpdHkiKSkKICAgICAgICAgICAgICAgICAgICBpZiByZWNvdmVyZWQgb3Ig
cG9saWN5X2NoYW5nZWQgb3IgbmVlZHNfcnVudGltZToKICAgICAgICAgICAgICAgICAgICAgICAg
YXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkK
ICAgICAgICAgICAgICAgICAgICBlbGlmIGFueShrIGluIHVwZGF0ZXMgZm9yIGsgaW4gKCJxdW90
YV9ieXRlcyIsICJleHBpcmVzX2F0IiwgInN1Yl9tb2RlIikpOgogICAgICAgICAgICAgICAgICAg
ICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pz
b24oMjAwLCB7Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBtYXRjaCA9
IHJlLmZ1bGxtYXRjaChyImFwaS91c2Vycy8oW14vXSspIiwgcmVzb3VyY2UpCiAgICAgICAgaWYg
bWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiREVMRVRFIjoKICAgICAgICAgICAgc2VsZi5fcmVx
dWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2Uu
dW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25u
ZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93
ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4i
XToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO9
5Yig6Zmk5b2T5YmN566h55CG5ZGY44CCIikKICAgICAgICAgICAgICAgIHNlbGYuX3F1aWV0X2Nh
bGwoY21kX2RlbGV0ZSwgY29ubiwgYXJncGFyc2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1l
LCB5ZXM9VHJ1ZSkpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVl
fSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQs
ICLpobXpnaLmiJbmjqXlj6PkuI3lrZjlnKjjgIIiKQoKICAgIGRlZiBfaGFuZGxlKHNlbGYpIC0+
IE5vbmU6CiAgICAgICAgX3JlbG9hZF9sb2NhbC5kZWZlciA9IFRydWUKICAgICAgICBfcmVsb2Fk
X2xvY2FsLnBlbmRpbmcgPSBGYWxzZQogICAgICAgIHRyeToKICAgICAgICAgICAgc2VsZi5fZGlz
cGF0Y2goKQogICAgICAgIGV4Y2VwdCBXZWJSZXF1ZXN0RXJyb3IgYXMgZXhjOgogICAgICAgICAg
ICBzZWxmLl9lcnJvcihleGMuc3RhdHVzLCBzdHIoZXhjKSkKICAgICAgICBleGNlcHQgTWFuYWdl
ckVycm9yIGFzIGV4YzoKICAgICAgICAgICAgc2VsZi5fZXJyb3IoNDAwLCBzdHIoZXhjKSkKICAg
ICAgICBleGNlcHQgKE9TRXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vz
c0Vycm9yKToKICAgICAgICAgICAgc2VsZi5fZXJyb3IoNTAwLCAi5pyN5Yqh5Zmo5aSE55CG6K+3
5rGC5aSx6LSl44CC6K+35p+l55yLIHNiLXVzZXItd2ViIOacjeWKoeaXpeW/l+OAgiIpCiAgICAg
ICAgZmluYWxseToKICAgICAgICAgICAgcGVuZGluZyA9IGJvb2woZ2V0YXR0cihfcmVsb2FkX2xv
Y2FsLCAicGVuZGluZyIsIEZhbHNlKSkKICAgICAgICAgICAgX3JlbG9hZF9sb2NhbC5kZWZlciA9
IEZhbHNlCiAgICAgICAgICAgIF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IEZhbHNlCiAgICAgICAg
ICAgIGlmIHBlbmRpbmc6CiAgICAgICAgICAgICAgICBzY2hlZHVsZV9kZWZlcnJlZF9zaW5nX2Jv
eF9yZWxvYWQoKQoKICAgIGRvX0dFVCA9IF9oYW5kbGUKICAgIGRvX1BPU1QgPSBfaGFuZGxlCiAg
ICBkb19QVVQgPSBfaGFuZGxlCiAgICBkb19QQVRDSCA9IF9oYW5kbGUKICAgIGRvX0RFTEVURSA9
IF9oYW5kbGUKCgpkZWYgY3JlYXRlX3dlYl9zZXJ2ZXIocG9ydDogaW50ID0gV0VCX1BPUlQsIGhv
c3Q6IHN0ciA9IFdFQl9IT1NUKSAtPiBTYlVzZXJXZWJTZXJ2ZXI6CiAgICByZXR1cm4gU2JVc2Vy
V2ViU2VydmVyKChob3N0LCBwb3J0KSwgQWRtaW5XZWJIYW5kbGVyKQoKCmRlZiBjbWRfd2ViKGFy
Z3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlmIG5vdCAxIDw9IGFyZ3MucG9y
dCA8PSA2NTUzNToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIue9kemhteacjeWKoeerr+WP
o+W/hemhu+WcqCAxLTY1NTM1IOS5i+mXtOOAgiIpCiAgICBpZiBub3QgQURNSU5fUEFHRV9QQVRI
LmlzX2ZpbGUoKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnrqHnkIblkZjpobXpnaLm
lofku7bkuI3lrZjlnKjvvJp7QURNSU5fUEFHRV9QQVRIfSIpCiAgICB3aXRoIGNvbnRleHRsaWIu
Y2xvc2luZyhjb25uZWN0KCkpOgogICAgICAgIHBhc3MKICAgIHNlcnZlciA9IGNyZWF0ZV93ZWJf
c2VydmVyKGFyZ3MucG9ydCkKICAgIHByaW50KGYi566h55CG5ZGY572R6aG15pyN5Yqh5q2j5Zyo
55uR5ZCsIHtXRUJfSE9TVH06e2FyZ3MucG9ydH0iLCBmbHVzaD1UcnVlKQogICAgdHJ5OgogICAg
ICAgIHNlcnZlci5zZXJ2ZV9mb3JldmVyKHBvbGxfaW50ZXJ2YWw9MC41KQogICAgZXhjZXB0IEtl
eWJvYXJkSW50ZXJydXB0OgogICAgICAgIHBhc3MKICAgIGZpbmFsbHk6CiAgICAgICAgc2VydmVy
LnNlcnZlcl9jbG9zZSgpCiAgICAgICAgcGVuZGluZ190aW1lcjogdGhyZWFkaW5nLlRpbWVyIHwg
Tm9uZSA9IE5vbmUKICAgICAgICB3aXRoIF9yZWxvYWRfdGltZXJfbG9jazoKICAgICAgICAgICAg
aWYgX3JlbG9hZF90aW1lciBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgIHBlbmRpbmdfdGlt
ZXIgPSBfcmVsb2FkX3RpbWVyCiAgICAgICAgICAgICAgICBfcmVsb2FkX3RpbWVyID0gTm9uZQog
ICAgICAgICAgICAgICAgcGVuZGluZ190aW1lci5jYW5jZWwoKQogICAgICAgIGlmIHBlbmRpbmdf
dGltZXIgaXMgbm90IE5vbmUgYW5kIG5vdCBEUllfUlVOOgogICAgICAgICAgICB0cnk6CiAgICAg
ICAgICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgICAgIHJlbG9h
ZF9zaW5nX2JveCgpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAg
ICBwYXNzCgoKZGVmIGJ1aWxkX3BhcnNlcigpIC0+IGFyZ3BhcnNlLkFyZ3VtZW50UGFyc2VyOgog
ICAgcGFyc2VyID0gYXJncGFyc2UuQXJndW1lbnRQYXJzZXIocHJvZz0ic2ItdXNlciIsIGRlc2Ny
aXB0aW9uPSJzaW5nLWJveCBIeXN0ZXJpYTIvVFVJQyDlpJrnlKjmiLfkuI7mtYHph4/nrqHnkIYi
KQogICAgc3ViID0gcGFyc2VyLmFkZF9zdWJwYXJzZXJzKGRlc3Q9ImNvbW1hbmQiLCByZXF1aXJl
ZD1UcnVlKQogICAgc3ViLmFkZF9wYXJzZXIoImluaXQiLCBoZWxwPSLliJ3lp4vljJbmlbDmja7l
upPkuI7orqHmlbDop4TliJkiKQogICAgYWRkID0gc3ViLmFkZF9wYXJzZXIoImFkZCIsIGhlbHA9
IuWIm+W7uueUqOaIt++8m+esrOS4gOS4queUqOaIt+iHquWKqOaIkOS4uueuoeeQhuWRmCIpCiAg
ICBhZGQuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBhZGQuYWRkX2FyZ3VtZW50KCJxdW90
YV9nYiIsIGhlbHA9Iua1gemHj+mineW6pu+8jOWNleS9jSBHQu+8mzAg6KGo56S65LiN6ZmQ6YeP
IikKICAgIHN1Yi5hZGRfcGFyc2VyKCJsaXN0IiwgaGVscD0i5YiX5Ye65YWo6YOo55So5oi35ZKM
5oC75rWB6YePIikKICAgIHNob3cgPSBzdWIuYWRkX3BhcnNlcigic2hvdyIsIGhlbHA9Iuafpeec
i+eUqOaIt+OAgeWvhueggeWSjOiuoumYhSBVUkwiKQogICAgc2hvdy5hZGRfYXJndW1lbnQoInVz
ZXJuYW1lIikKICAgIHF1b3RhID0gc3ViLmFkZF9wYXJzZXIoInF1b3RhIiwgaGVscD0i5L+u5pS5
55So5oi35rWB6YeP6aKd5bqmIikKICAgIHF1b3RhLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQog
ICAgcXVvdGEuYWRkX2FyZ3VtZW50KCJxdW90YV9nYiIpCiAgICByZXNldCA9IHN1Yi5hZGRfcGFy
c2VyKCJyZXNldCIsIGhlbHA9Iua4hembtueUqOaIt+e0r+iuoea1gemHjyIpCiAgICByZXNldC5h
ZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGVuYWJsZSA9IHN1Yi5hZGRfcGFyc2VyKCJlbmFi
bGUiLCBoZWxwPSLlkK/nlKjnlKjmiLciKQogICAgZW5hYmxlLmFkZF9hcmd1bWVudCgidXNlcm5h
bWUiKQogICAgZGlzYWJsZSA9IHN1Yi5hZGRfcGFyc2VyKCJkaXNhYmxlIiwgaGVscD0i5YGc55So
55So5oi3IikKICAgIGRpc2FibGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkZWxldGUg
PSBzdWIuYWRkX3BhcnNlcigiZGVsZXRlIiwgaGVscD0i5Yig6Zmk55So5oi3IikKICAgIGRlbGV0
ZS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGRlbGV0ZS5hZGRfYXJndW1lbnQoIi0teWVz
IiwgYWN0aW9uPSJzdG9yZV90cnVlIikKICAgIHJvdGF0ZV90b2tlbiA9IHN1Yi5hZGRfcGFyc2Vy
KCJyb3RhdGUtdG9rZW4iLCBoZWxwPSLova7mjaLorqLpmIUgVVJMIikKICAgIHJvdGF0ZV90b2tl
bi5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIHJvdGF0ZV9wYXNzd29yZCA9IHN1Yi5hZGRf
cGFyc2VyKCJyb3RhdGUtcGFzc3dvcmQiLCBoZWxwPSLova7mjaIgSHlzdGVyaWEyL1RVSUMg5a+G
56CBIikKICAgIHJvdGF0ZV9wYXNzd29yZC5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIHN1
Yi5hZGRfcGFyc2VyKCJjb2xsZWN0IiwgaGVscD1hcmdwYXJzZS5TVVBQUkVTUykKICAgIHN1Yi5h
ZGRfcGFyc2VyKCJjbGVhbnVwIiwgaGVscD1hcmdwYXJzZS5TVVBQUkVTUykKICAgIHN1Yi5hZGRf
cGFyc2VyKCJyZW5kZXIiLCBoZWxwPSLph43lu7rlhajpg6jnlKjmiLfphY3nva4iKQogICAgc3Vi
LmFkZF9wYXJzZXIoImxvZ2luLXVybCIsIGhlbHA9IueUn+aIkCA1IOWIhumSn+acieaViOeahOS4
gOasoeaAp+euoeeQhuWRmOe9kemhteeZu+W9lemTvuaOpSIpCiAgICB3ZWIgPSBzdWIuYWRkX3Bh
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
ICAgICAgImxvZ2luLXVybCI6IGNtZF9sb2dpbl91cmwsCiAgICAgICAgICAgICAgICB9CiAgICAg
ICAgICAgICAgICBoYW5kbGVyc1thcmdzLmNvbW1hbmRdKGNvbm4sIGFyZ3MpCiAgICAgICAgcmV0
dXJuIDAKICAgIGV4Y2VwdCAoTWFuYWdlckVycm9yLCBPU0Vycm9yLCBzcWxpdGUzLkVycm9yLCBz
dWJwcm9jZXNzLlN1YnByb2Nlc3NFcnJvcikgYXMgZXhjOgogICAgICAgIHByaW50KGYi6ZSZ6K+v
77yae2V4Y30iLCBmaWxlPXN5cy5zdGRlcnIpCiAgICAgICAgcmV0dXJuIDEKCgppZiBfX25hbWVf
XyA9PSAiX19tYWluX18iOgogICAgcmFpc2UgU3lzdGVtRXhpdChtYWluKCkpCg==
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
cmVudCk7CiAgICB9CgogICAgLyogU2V0dGluZ3MgR3JpZCAmIFFvUyBDYXJkICovCiAgICAuc2V0
dGluZ3Mtc3RhY2sgewogICAgICBkaXNwbGF5OiBncmlkOwogICAgICBncmlkLXRlbXBsYXRlLWNv
bHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7CiAgICAgIGdhcDogMThweDsKICAgICAg
YWxpZ24taXRlbXM6IHN0cmV0Y2g7CiAgICB9CiAgICAuc2V0dGluZ3MtY2FyZCB7CiAgICAgIGRp
c3BsYXk6IGZsZXg7CiAgICAgIGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47CiAgICAgIGdhcDogMTZw
eDsKICAgICAgaGVpZ2h0OiAxMDAlOwogICAgICBtaW4td2lkdGg6IDA7CiAgICB9CiAgICAuc2V0
dGluZ3MtaGVhZCB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDog
NHB4OyB9CiAgICAuc2V0dGluZ3MtaGVhZC1yb3cgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGln
bi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBw
eDsKICAgIH0KICAgIC5zZXR0aW5ncy1oZWFkLXJvdyBoMiB7IG1hcmdpbjogMDsgZm9udC1zaXpl
OiAxN3B4OyBtaW4td2lkdGg6IDA7IH0KICAgIC5zZXR0aW5ncy1mb290IHsKICAgICAgZGlzcGxh
eTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsg
Z2FwOiAxMnB4OwogICAgICBtYXJnaW4tdG9wOiBhdXRvOyBwYWRkaW5nLXRvcDogNnB4OwogICAg
fQogICAgLnNldHRpbmdzLWZvb3QuYmV0d2VlbiB7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0
d2VlbjsgfQogICAgLnFvcy1iYXIgewogICAgICBkaXNwbGF5OiBmbGV4OyBoZWlnaHQ6IDEwcHg7
IGJvcmRlci1yYWRpdXM6IDk5cHg7IG92ZXJmbG93OiBoaWRkZW47CiAgICAgIGJhY2tncm91bmQ6
IHZhcigtLXN1cmZhY2UtMik7IGdhcDogMnB4OwogICAgfQogICAgLnFvcy1zZWcgeyBoZWlnaHQ6
IDEwMCU7IHRyYW5zaXRpb246IHdpZHRoIC4yNXMgZWFzZTsgfQogICAgLnFvcy1zZWcuYWRtaW4g
eyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyB9CiAgICAucW9zLXNlZy52aXAgeyBiYWNrZ3JvdW5k
OiAjN2MzYWVkOyB9CiAgICAucW9zLXNlZy5zdGQgeyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQp
OyBvcGFjaXR5OiAuNzsgfQogICAgW2RhdGEtdGhlbWU9ImRhcmsiXSAucW9zLXNlZy52aXAgeyBi
YWNrZ3JvdW5kOiAjYTc4YmZhOyB9CiAgICAucW9zLWxlZ2VuZCB7CiAgICAgIGRpc3BsYXk6IGZs
ZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2Vlbjsg
Z2FwOiAxMHB4OyBmbGV4LXdyYXA6IHdyYXA7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgY29sb3I6
IHZhcigtLW11dGVkKTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgIH0K
ICAgIC5xb3MtZG90IHsKICAgICAgZGlzcGxheTogaW5saW5lLWJsb2NrOyB3aWR0aDogOHB4OyBo
ZWlnaHQ6IDhweDsgYm9yZGVyLXJhZGl1czogNTAlOyBtYXJnaW4tcmlnaHQ6IDVweDsgdmVydGlj
YWwtYWxpZ246IG1pZGRsZTsKICAgIH0KICAgIC5xb3MtZG90LmFkbWluIHsgYmFja2dyb3VuZDog
dmFyKC0taW5rKTsgfQogICAgLnFvcy1kb3QudmlwIHsgYmFja2dyb3VuZDogIzdjM2FlZDsgfQog
ICAgLnFvcy1kb3Quc3RkIHsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50KTsgb3BhY2l0eTogLjc1
OyB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJdIC5xb3MtZG90LnZpcCB7IGJhY2tncm91bmQ6ICNh
NzhiZmE7IH0KICAgIC5uZXQtYmFkZ2UgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZmxleDsgYWxp
Z24taXRlbXM6IGNlbnRlcjsKICAgICAgcGFkZGluZzogM3B4IDlweDsgYm9yZGVyLXJhZGl1czog
OTlweDsgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNjUwOwogICAgICBsZXR0ZXItc3Bh
Y2luZzogMC4wMWVtOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgLm5ldC12NiB7IGJh
Y2tncm91bmQ6ICNkY2ZjZTc7IGNvbG9yOiAjMDQ3ODU3OyB9CiAgICAubmV0LXY0IHsgYmFja2dy
b3VuZDogI2ZlZjNjNzsgY29sb3I6ICNiNDUzMDk7IH0KICAgIC5uZXQtZHVhbCB7IGJhY2tncm91
bmQ6ICNkYmVhZmU7IGNvbG9yOiAjMWQ0ZWQ4OyB9CiAgICAubmV0LWlkbGUgeyBiYWNrZ3JvdW5k
OiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXdlaWdodDogNTAw
OyB9CiAgICBbZGF0YS10aGVtZT0iZGFyayJdIC5uZXQtdjYgeyBiYWNrZ3JvdW5kOiAjMGYyZjIy
OyBjb2xvcjogIzM0ZDM5OTsgfQogICAgW2RhdGEtdGhlbWU9ImRhcmsiXSAubmV0LXY0IHsgYmFj
a2dyb3VuZDogIzM2MjUwYjsgY29sb3I6ICNmYmJmMjQ7IH0KICAgIFtkYXRhLXRoZW1lPSJkYXJr
Il0gLm5ldC1kdWFsIHsgYmFja2dyb3VuZDogIzE3Mjg0YTsgY29sb3I6ICM2MGE1ZmE7IH0KCiAg
ICAvKiBWaWV3cyAqLwogICAgLnZpZXcgeyBkaXNwbGF5OiBub25lOyB9CiAgICAudmlldy5hY3Rp
dmUgeyBkaXNwbGF5OiBibG9jazsgfQoKICAgIC8qIDJ4MiBPdmVydmlldyBHcmlkICovCiAgICAu
b3ZlcnZpZXctZ3JpZCB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7CiAgICAgIGdyaWQtdGVtcGxhdGUt
Y29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsKICAgICAgZ3JpZC1hdXRvLXJvd3M6
IDFmcjsKICAgICAgZ2FwOiAxNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAyNHB4OwogICAgfQog
ICAgLm92LWNhcmQgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAx
cHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAgICAgIHBhZGRpbmc6
IDE4cHggMjBweDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsganVzdGlm
eS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOwogICAgICBtaW4taGVpZ2h0OiAxODJweDsgYm94LXNo
YWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgIH0KICAgIC52LWxhYmVsIHsKICAgICAgZm9udC1z
aXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOwogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0
aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogOHB4
OwogICAgfQogICAgLnYtYmlnIHsKICAgICAgZm9udC1zaXplOiAyOHB4OyBmb250LXdlaWdodDog
NzAwOyBsZXR0ZXItc3BhY2luZzogLTAuMDNlbTsKICAgICAgZm9udC12YXJpYW50LW51bWVyaWM6
IHRhYnVsYXItbnVtczsgbWFyZ2luOiA0cHggMCA0cHg7IGxpbmUtaGVpZ2h0OiAxLjI7CiAgICB9
CiAgICAudi1iaWcgLnYtdW5pdCB7IGZvbnQtc2l6ZTogMTRweDsgZm9udC13ZWlnaHQ6IDUwMDsg
Y29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLWxlZnQ6IDRweDsgfQogICAgLnYtc3ViIHsgZm9u
dC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXZhcmlhbnQtbnVtZXJpYzog
dGFidWxhci1udW1zOyB9CiAgICAudHJhY2sgeyBoZWlnaHQ6IDdweDsgYm9yZGVyLXJhZGl1czog
OTlweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgb3ZlcmZsb3c6IGhpZGRlbjsgbWFy
Z2luOiAxMHB4IDAgOHB4OyB9CiAgICAuYmFyIHsgaGVpZ2h0OiAxMDAlOyBib3JkZXItcmFkaXVz
OiBpbmhlcml0OyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQpOyB0cmFuc2l0aW9uOiB3aWR0aCAu
MjVzIGVhc2U7IH0KICAgIC5iYXIud2FybiB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4pOyB9CiAg
ICAuYmFyLmRhbmdlciB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlcik7IH0KCiAgICAvKiAzMC1k
YXkgSGlzdG9yeSBDaGFydCAqLwogICAgLmhpc3QtaGVhZC1yaWdodCB7IGRpc3BsYXk6IGZsZXg7
IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNnB4OyBtaW4td2lkdGg6IDA7IH0KICAgIC5oaXN0
LXNlbGVjdCB7CiAgICAgIGhlaWdodDogMjVweDsgbWF4LXdpZHRoOiAxNDhweDsgcGFkZGluZzog
MCA3cHg7IGJvcmRlci1yYWRpdXM6IDdweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0t
bGluZSk7IGJhY2tncm91bmQ6IHZhcigtLWJnKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgICBm
b250LXNpemU6IDExcHg7IG91dGxpbmU6IG5vbmU7CiAgICB9CiAgICAuaGlzdC1zZWxlY3Q6Zm9j
dXMgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5oaXN0LXdyYXAgeyBwb3Np
dGlvbjogcmVsYXRpdmU7IG1hcmdpbi10b3A6IDZweDsgfQogICAgLmhpc3Qtc3ZnIHsgZGlzcGxh
eTogYmxvY2s7IHdpZHRoOiAxMDAlOyBoZWlnaHQ6IDExMnB4OyBvdmVyZmxvdzogdmlzaWJsZTsg
fQogICAgLmhpc3QtYmFyIHsgZmlsbDogdmFyKC0taW5rKTsgb3BhY2l0eTogLjcyOyB0cmFuc2l0
aW9uOiBvcGFjaXR5IC4xMnMsIGZpbGwgLjEyczsgfQogICAgLmhpc3QtYmFyLnplcm8geyBmaWxs
OiB2YXIoLS1saW5lKTsgb3BhY2l0eTogLjg7IH0KICAgIC5oaXN0LWJhci5hY3RpdmUgeyBmaWxs
OiB2YXIoLS1hY2NlbnQpOyBvcGFjaXR5OiAxOyB9CiAgICAuaGlzdC1oaXQgeyBmaWxsOiB0cmFu
c3BhcmVudDsgY3Vyc29yOiBwb2ludGVyOyB9CiAgICAuaGlzdC10b29sdGlwIHsKICAgICAgcG9z
aXRpb246IGFic29sdXRlOyB0b3A6IDRweDsgei1pbmRleDogMTA7IHBvaW50ZXItZXZlbnRzOiBu
b25lOwogICAgICBwYWRkaW5nOiA3cHggMTBweDsgYm9yZGVyLXJhZGl1czogOXB4OwogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsgYm94LXNoYWRvdzog
dmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9udC1zaXplOiAxMXB4OyBsaW5lLWhlaWdodDogMS40
NTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgICAgd2hpdGUtc3BhY2U6
IG5vd3JhcDsgZGlzcGxheTogbm9uZTsKICAgIH0KICAgIC5oaXN0LXRvb2x0aXAuc2hvdyB7IGRp
c3BsYXk6IGJsb2NrOyB9CgogICAgLyogU2VydmVyIE1vbnRobHkgUXVvdGEgRG9udXQgQ2FyZCAq
LwogICAgLnF1b3RhLWJvZHkgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2Vu
dGVyOyBnYXA6IDIycHg7IG1hcmdpbi10b3A6IDEwcHg7IGZsZXg6IDEgMSBhdXRvOwogICAgfQog
ICAgLmRvbnV0LXdyYXAgewogICAgICBwb3NpdGlvbjogcmVsYXRpdmU7IHdpZHRoOiAxMThweDsg
aGVpZ2h0OiAxMThweDsgZmxleDogMCAwIDExOHB4OwogICAgICBkaXNwbGF5OiBncmlkOyBwbGFj
ZS1pdGVtczogY2VudGVyOwogICAgfQogICAgLmRvbnV0LXN2ZyB7IHdpZHRoOiAxMThweDsgaGVp
Z2h0OiAxMThweDsgZGlzcGxheTogYmxvY2s7IH0KICAgIC5kb251dC10cmFjayB7IGZpbGw6IG5v
bmU7IHN0cm9rZTogdmFyKC0tc3VyZmFjZS0yKTsgc3Ryb2tlLXdpZHRoOiAxMTsgfQogICAgLmRv
bnV0LWFyYyB7CiAgICAgIGZpbGw6IG5vbmU7IHN0cm9rZTogdmFyKC0tYWNjZW50KTsgc3Ryb2tl
LXdpZHRoOiAxMTsgc3Ryb2tlLWxpbmVjYXA6IHJvdW5kOwogICAgICB0cmFuc2l0aW9uOiBzdHJv
a2UtZGFzaG9mZnNldCAuMzVzIGVhc2UsIHN0cm9rZSAuMnMgZWFzZSwgb3BhY2l0eSAuMnMgZWFz
ZTsKICAgIH0KICAgIC5kb251dC1hcmMud2FybiB7IHN0cm9rZTogdmFyKC0td2Fybik7IH0KICAg
IC5kb251dC1hcmMuZGFuZ2VyIHsgc3Ryb2tlOiB2YXIoLS1kYW5nZXIpOyB9CiAgICAuZG9udXQt
Y2VudGVyIHsKICAgICAgcG9zaXRpb246IGFic29sdXRlOyBpbnNldDogMDsgZGlzcGxheTogZmxl
eDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsKICAgICAgYWxpZ24taXRlbXM6IGNlbnRlcjsganVz
dGlmeS1jb250ZW50OiBjZW50ZXI7IHRleHQtYWxpZ246IGNlbnRlcjsgcG9pbnRlci1ldmVudHM6
IG5vbmU7CiAgICB9CiAgICAuZG9udXQtcGN0IHsKICAgICAgZm9udC1zaXplOiAyMHB4OyBmb250
LXdlaWdodDogNzUwOyBsZXR0ZXItc3BhY2luZzogLTAuMDNlbTsgbGluZS1oZWlnaHQ6IDEuMTU7
CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IGNvbG9yOiB2YXIoLS10
ZXh0KTsKICAgIH0KICAgIC5kb251dC1zdWIgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgfQogICAgLnF1b3RhLWt2IHsKICAgICAgZmxleDog
MSAxIGF1dG87IG1pbi13aWR0aDogMDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNv
bHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAucXVvdGEtcm93IHsKICAgICAgZGlzcGxheTogZmxl
eDsgYWxpZ24taXRlbXM6IGJhc2VsaW5lOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47
IGdhcDogMTBweDsKICAgICAgZm9udC1zaXplOiAxMnB4OwogICAgfQogICAgLnF1b3RhLXJvdyBz
cGFuIHsgY29sb3I6IHZhcigtLW11dGVkKTsgd2hpdGUtc3BhY2U6IG5vd3JhcDsgfQogICAgLnF1
b3RhLXJvdyBzdHJvbmcgewogICAgICBmb250LXdlaWdodDogNjUwOyBmb250LXZhcmlhbnQtbnVt
ZXJpYzogdGFidWxhci1udW1zOyB0ZXh0LWFsaWduOiByaWdodDsKICAgICAgY29sb3I6IHZhcigt
LXRleHQpOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcu
Z29vZCB7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAgLnF1b3RhLXJvdyBzdHJvbmcuZGFuZ2Vy
IHsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0KCiAgICAvKiBTeXN0ZW0gSGVhbHRoIEdyaWQgKi8K
ICAgIC5zeXMtZ3JpZCB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVw
ZWF0KDMsIDFmcik7IGdhcDogMTBweDsgbWFyZ2luOiAxMHB4IDA7IH0KICAgIC5zeXMtcGlsbCB7
IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlci1yYWRpdXM6IDEwcHg7IHBhZGRp
bmc6IDEwcHggMTJweDsgfQogICAgLnN5cy1waWxsIHNwYW4geyBkaXNwbGF5OiBibG9jazsgZm9u
dC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB9CiAgICAuc3lzLXBpbGwgc3Ryb25n
IHsgZm9udC1zaXplOiAxNXB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyBk
aXNwbGF5OiBibG9jazsgbWFyZ2luLXRvcDogMnB4OyBjb2xvcjogdmFyKC0tdGV4dCk7IH0KICAg
IC5zeXMtbWluaSB7IGhlaWdodDogNHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBiYWNrZ3JvdW5k
OiB2YXIoLS1saW5lKTsgb3ZlcmZsb3c6IGhpZGRlbjsgbWFyZ2luLXRvcDogOHB4OyB9CiAgICAu
c3lzLW1pbmkgaSB7IGRpc3BsYXk6IGJsb2NrOyBoZWlnaHQ6IDEwMCU7IGJhY2tncm91bmQ6IHZh
cigtLWFjY2VudCk7IGJvcmRlci1yYWRpdXM6IGluaGVyaXQ7IHRyYW5zaXRpb246IHdpZHRoIC4y
NXMgZWFzZTsgfQogICAgLnN5cy1taW5pIGkud2FybiB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4p
OyB9CiAgICAuc3lzLW1pbmkgaS5kYW5nZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXIpOyB9
CgogICAgLyogVXNlcnMgU2VjdGlvbiAqLwogICAgLnNlYy1oZWFkIHsKICAgICAgZGlzcGxheTog
ZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVu
OwogICAgICBnYXA6IDEycHg7IGZsZXgtd3JhcDogd3JhcDsgbWFyZ2luOiAyNHB4IDAgMTRweDsK
ICAgIH0KICAgIC5zZWMtaGVhZCBoMiB7IG1hcmdpbjogMDsgZm9udC1zaXplOiAxN3B4OyBmb250
LXdlaWdodDogNzAwOyB9CiAgICAuc2VjLWFjdGlvbnMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1p
dGVtczogY2VudGVyOyBnYXA6IDEwcHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLnNlZyB7CiAg
ICAgIGRpc3BsYXk6IGlubGluZS1mbGV4OyBwYWRkaW5nOiAzcHg7IGJvcmRlci1yYWRpdXM6IDEw
cHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlcjogMXB4IHNvbGlk
IHZhcigtLWxpbmUpOwogICAgfQogICAgLnNlZyBidXR0b24gewogICAgICBib3JkZXI6IDA7IGJh
Y2tncm91bmQ6IHRyYW5zcGFyZW50OyBjb2xvcjogdmFyKC0tbXV0ZWQpOwogICAgICBwYWRkaW5n
OiA0cHggMTFweDsgYm9yZGVyLXJhZGl1czogN3B4OyBmb250LXNpemU6IDEycHg7IGZvbnQtd2Vp
Z2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246IGJhY2tncm91bmQgLjE1cywgY29sb3IgLjE1czsK
ICAgIH0KICAgIC5zZWcgYnV0dG9uLmFjdGl2ZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2Up
OyBjb2xvcjogdmFyKC0tdGV4dCk7IGJveC1zaGFkb3c6IDAgMXB4IDNweCByZ2JhKDAsMCwwLC4w
Nik7IH0KCiAgICAvKiBVc2VyIENhcmRzICovCiAgICAudXNlci1jYXJkcyB7IGRpc3BsYXk6IGdy
aWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsgZ2Fw
OiAxNnB4OyB9CiAgICAudS1jYXJkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7
IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAg
ICBwYWRkaW5nOiAxOHB4IDIwcHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1
bW47IGdhcDogMTNweDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgICAg
dHJhbnNpdGlvbjogYm9yZGVyLWNvbG9yIC4xNXMsIGJveC1zaGFkb3cgLjE1czsKICAgIH0KICAg
IC51LWNhcmQ6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLW11dGVkKTsgYm94LXNoYWRvdzog
dmFyKC0tc2hhZG93LW1kKTsgfQogICAgLnUtY2FyZC5pcy1kaXNhYmxlZCB7IG9wYWNpdHk6IC44
ODsgfQogICAgLnUtdG9wIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7
IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMnB4OyB9CiAgICAudS1pZCB7
IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogMTJweDsgbWluLXdpZHRo
OiAwOyB9CiAgICAuYXZhdGFyIHsKICAgICAgd2lkdGg6IDQwcHg7IGhlaWdodDogNDBweDsgYm9y
ZGVyLXJhZGl1czogMTJweDsgZGlzcGxheTogZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgZmxl
eDogMCAwIGF1dG87CiAgICAgIGZvbnQtd2VpZ2h0OiA3MDA7IGZvbnQtc2l6ZTogMTVweDsgYmFj
a2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgfQogICAg
LmF2YXRhci5hZG0geyBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZn
KTsgfQogICAgLnUtbmFtZS1yb3cgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBnYXA6IDZweDsgZmxleC13cmFwOiB3cmFwOyB9CiAgICAudS1uYW1lIHsgZm9udC1zaXplOiAx
NXB4OyBmb250LXdlaWdodDogNzAwOyB3b3JkLWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC51LXJv
bGUgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC51LW5vdGUg
eyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDFweDsg
d29yZC1icmVhazogYnJlYWstd29yZDsgfQogICAgLnUtcG9ydHMgeyBmb250LXNpemU6IDExcHg7
IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVy
aWM6IHRhYnVsYXItbnVtczsgfQogICAgLnUtYmFkZ2VzIHsgZGlzcGxheTogZmxleDsgYWxpZ24t
aXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA2cHg7IGZsZXgt
d3JhcDogd3JhcDsgfQogICAgLnUtc3RhdHMgewogICAgICBkaXNwbGF5OiBncmlkOyBncmlkLXRl
bXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg0LCBtaW5tYXgoMCwgMWZyKSk7IGdhcDogOHB4OwogICAg
ICBwYWRkaW5nOiAxMHB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDEycHg7IGJhY2tncm91bmQ6IHZh
cigtLXN1cmZhY2UtMik7CiAgICB9CiAgICAudS1zdGF0cyBzcGFuIHsgZGlzcGxheTogYmxvY2s7
IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLnUtc3RhdHMgc3Ry
b25nIHsgZGlzcGxheTogYmxvY2s7IGZvbnQtc2l6ZTogMTJweDsgZm9udC12YXJpYW50LW51bWVy
aWM6IHRhYnVsYXItbnVtczsgbWFyZ2luLXRvcDogMnB4OyB9CiAgICAudS1mb290IHsKICAgICAg
ZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4
LWVuZDsgZ2FwOiA4cHg7CiAgICAgIHBhZGRpbmctdG9wOiAxMHB4OyBib3JkZXItdG9wOiAxcHgg
c29saWQgdmFyKC0tbGluZSk7CiAgICB9CgogICAgLyogVGFibGUgVmlldyAqLwogICAgLnRhYmxl
LXdyYXAgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29s
aWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAgICAgIG92ZXJmbG93LXg6IGF1
dG87IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9CiAgICB0YWJsZSB7IHdpZHRo
OiAxMDAlOyBtaW4td2lkdGg6IDk4MHB4OyBib3JkZXItY29sbGFwc2U6IGNvbGxhcHNlOyB9CiAg
ICB0aCB7CiAgICAgIHBhZGRpbmc6IDExcHggMTRweDsgdGV4dC1hbGlnbjogbGVmdDsgZm9udC1z
aXplOiAxMnB4OyBmb250LXdlaWdodDogNjAwOwogICAgICBjb2xvcjogdmFyKC0tbXV0ZWQpOyBi
YWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQog
ICAgdGQgewogICAgICBwYWRkaW5nOiAxM3B4IDE0cHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2
YXIoLS1saW5lKTsKICAgICAgZm9udC1zaXplOiAxM3B4OyB2ZXJ0aWNhbC1hbGlnbjogbWlkZGxl
OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOwogICAgfQogICAgdGJvZHkgdHI6
Zmlyc3QtY2hpbGQgdGQgeyBib3JkZXItdG9wOiAwOyB9CiAgICAudC11c2VyIHsgZGlzcGxheTog
ZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiAxMHB4OyB9CiAgICAudC11c2VyIC5hdmF0
YXIgeyB3aWR0aDogMzJweDsgaGVpZ2h0OiAzMnB4OyBib3JkZXItcmFkaXVzOiA5cHg7IGZvbnQt
c2l6ZTogMTNweDsgfQogICAgLnQtbWV0YS1jb2wgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVj
dGlvbjogY29sdW1uOyBnYXA6IDRweDsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7IH0KICAgIC50
LXF1b3RhIHsgbWluLXdpZHRoOiAxNzBweDsgfQogICAgLnQtcXVvdGEtdG9wIHsgZGlzcGxheTog
ZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDhweDsgZm9udC1zaXpl
OiAxMnB4OyB9CiAgICAudC1hY3Rpb25zIHsgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50
OiBmbGV4LWVuZDsgZ2FwOiA2cHg7IHdoaXRlLXNwYWNlOiBub3dyYXA7IH0KICAgIC5lbXB0eS1i
b3ggewogICAgICBwYWRkaW5nOiA0OHB4IDIwcHg7IHRleHQtYWxpZ246IGNlbnRlcjsgY29sb3I6
IHZhcigtLW11dGVkKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjog
MXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAgfQoKICAgIC8q
IFBsYWNlaG9sZGVyICYgU2V0dGluZ3MgQ2FyZHMgKi8KICAgIC5jYXJkLXBhbmVsIHsKICAgICAg
YmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUp
OyBib3JkZXItcmFkaXVzOiAxNnB4OwogICAgICBwYWRkaW5nOiAyMnB4IDI0cHg7IGJveC1zaGFk
b3c6IHZhcigtLXNoYWRvdy1zbSk7CiAgICB9CiAgICAucGxhY2Vob2xkZXItZ3JpZCB7CiAgICAg
IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIG1pbm1heCgw
LCAxZnIpKTsgZ2FwOiAxNHB4OyBtYXJnaW4tdG9wOiAxOHB4OwogICAgfQogICAgLnBsYWNlaG9s
ZGVyLWl0ZW0gewogICAgICBwYWRkaW5nOiAxNHB4IDE2cHg7IGJvcmRlci1yYWRpdXM6IDEycHg7
IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOwogICAgfQogICAgLnBsYWNlaG9sZGVyLWl0ZW0gc3Ryb25nIHsgZGlzcGxheTogYmxvY2s7
IGZvbnQtc2l6ZTogMTNweDsgbWFyZ2luLWJvdHRvbTogNHB4OyB9CiAgICAucGxhY2Vob2xkZXIt
aXRlbSBwIHsgbWFyZ2luOiAwOyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7
IH0KCiAgICAvKiBTd2l0Y2ggKi8KICAgIC5zd2l0Y2gtcm93IHsKICAgICAgZGlzcGxheTogZmxl
eDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOyBn
YXA6IDE0cHg7CiAgICAgIHBhZGRpbmc6IDEzcHggMTVweDsgYm9yZGVyLXJhZGl1czogMTJweDsg
YmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsKICAgIH0KICAgIC5zd2l0Y2ggewogICAgICB3
aWR0aDogMzZweDsgaGVpZ2h0OiAyMHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBib3JkZXI6IDA7
IHBhZGRpbmc6IDJweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tbGluZSk7IGZsZXg6IDAgMCBh
dXRvOyB0cmFuc2l0aW9uOiBiYWNrZ3JvdW5kIC4xNXM7CiAgICB9CiAgICAuc3dpdGNoLm9uIHsg
YmFja2dyb3VuZDogdmFyKC0tYWNjZW50KTsgfQogICAgLnN3aXRjaDo6YWZ0ZXIgewogICAgICBj
b250ZW50OiAiIjsgd2lkdGg6IDE2cHg7IGhlaWdodDogMTZweDsgYm9yZGVyLXJhZGl1czogNTAl
OyBiYWNrZ3JvdW5kOiAjZmZmOwogICAgICBkaXNwbGF5OiBibG9jazsgdHJhbnNpdGlvbjogdHJh
bnNmb3JtIC4xNXM7IGJveC1zaGFkb3c6IDAgMXB4IDJweCByZ2JhKDAsMCwwLC4yKTsKICAgIH0K
ICAgIC5zd2l0Y2gub246OmFmdGVyIHsgdHJhbnNmb3JtOiB0cmFuc2xhdGVYKDE2cHgpOyB9Cgog
ICAgLyogRm9ybSBGaWVsZHMgKi8KICAgIC5maWVsZCB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGly
ZWN0aW9uOiBjb2x1bW47IGdhcDogNnB4OyB9CiAgICAuZmllbGQgbGFiZWwgeyBmb250LXNpemU6
IDEzcHg7IGZvbnQtd2VpZ2h0OiA2MDA7IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLmhlbHAg
eyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IG9wYWNpdHk6IC43NTsgbGlu
ZS1oZWlnaHQ6IDEuNTsgfQogICAgLmhlbHAtbGlzdCB7CiAgICAgIG1hcmdpbjogMnB4IDAgMDsg
cGFkZGluZzogMDsgbGlzdC1zdHlsZTogbm9uZTsKICAgICAgZGlzcGxheTogZmxleDsgZmxleC1k
aXJlY3Rpb246IGNvbHVtbjsgZ2FwOiAzcHg7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgY29sb3I6
IHZhcigtLW11dGVkKTsgb3BhY2l0eTogLjc1OyBsaW5lLWhlaWdodDogMS41OwogICAgfQogICAg
LmhlbHAtbGlzdCBsaSB7IHBvc2l0aW9uOiByZWxhdGl2ZTsgcGFkZGluZy1sZWZ0OiAxMXB4OyB9
CiAgICAuaGVscC1saXN0IGxpOjpiZWZvcmUgewogICAgICBjb250ZW50OiAiIjsgcG9zaXRpb246
IGFic29sdXRlOyBsZWZ0OiAycHg7IHRvcDogMC42OGVtOwogICAgICB3aWR0aDogM3B4OyBoZWln
aHQ6IDNweDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBiYWNrZ3JvdW5kOiBjdXJyZW50Q29s
b3I7IG9wYWNpdHk6IC41NTsKICAgIH0KICAgIC5mb3JtLXNlY3Rpb24gewogICAgICBkaXNwbGF5
OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7CiAgICAgIHBhZGRpbmc6
IDE1cHggMTZweDsgYm9yZGVyLXJhZGl1czogMTNweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0t
c3VyZmFjZS0yKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAgICAuZm9y
bS1zZWN0aW9uLXRpdGxlIHsKICAgICAgZm9udC1zaXplOiAxNC41cHg7IGZvbnQtd2VpZ2h0OiA3
MDA7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgbGV0dGVyLXNwYWNpbmc6IDAuMDFlbTsgcGFk
ZGluZy1ib3R0b206IDlweDsKICAgICAgYm9yZGVyLWJvdHRvbTogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOyBtYXJnaW4tYm90dG9tOiAycHg7CiAgICB9CiAgICAuZm9ybS1zZWN0aW9uIC5wcmVzZXQt
Y2hpcCB7IGJhY2tncm91bmQ6IHZhcigtLWJnKTsgfQogICAgLmZvcm0tc2VjdGlvbiAuaXAtcGlj
ay1saXN0IHsgYmFja2dyb3VuZDogdmFyKC0tYmcpOyB9CiAgICAuZHJhd2VyLWZvcm0uaXMtYWRt
aW4gLmZvcm0tc2VjdGlvbiB7CiAgICAgIHBhZGRpbmc6IDA7IGJhY2tncm91bmQ6IHRyYW5zcGFy
ZW50OyBib3JkZXI6IDA7IGJvcmRlci1yYWRpdXM6IDA7CiAgICB9CiAgICAuZHJhd2VyLWZvcm0u
aXMtYWRtaW4gLmZvcm0tc2VjdGlvbi10aXRsZSB7IGRpc3BsYXk6IG5vbmU7IH0KCiAgICAvKiBS
aWdodCBTbGlkZS1vdmVyIERyYXdlciAqLwogICAgLmRyYXdlci1tYXNrIHsKICAgICAgcG9zaXRp
b246IGZpeGVkOyBpbnNldDogMDsgYmFja2dyb3VuZDogcmdiYSgwLDAsMCwuMzIpOyB6LWluZGV4
OiA0MDsKICAgICAgb3BhY2l0eTogMDsgcG9pbnRlci1ldmVudHM6IG5vbmU7IHRyYW5zaXRpb246
IG9wYWNpdHkgLjJzOwogICAgfQogICAgLmRyYXdlci1tYXNrLm9wZW4geyBvcGFjaXR5OiAxOyBw
b2ludGVyLWV2ZW50czogYXV0bzsgfQogICAgLmRyYXdlciB7CiAgICAgIHBvc2l0aW9uOiBmaXhl
ZDsgdG9wOiAxMnB4OyByaWdodDogMTJweDsgYm90dG9tOiAxMnB4OyB3aWR0aDogNDMwcHg7IG1h
eC13aWR0aDogY2FsYygxMDB2dyAtIDI0cHgpOwogICAgICB6LWluZGV4OiA1MDsgYmFja2dyb3Vu
ZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXIt
cmFkaXVzOiAxOHB4OwogICAgICBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbGcpOyBwYWRkaW5n
OiAyMnB4OwogICAgICB0cmFuc2Zvcm06IHRyYW5zbGF0ZVgoMTEwJSk7IHRyYW5zaXRpb246IHRy
YW5zZm9ybSAuMjJzIGN1YmljLWJlemllciguMTYsMSwuMywxKTsKICAgICAgZGlzcGxheTogZmxl
eDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiAxNHB4OyBvdmVyZmxvdy15OiBhdXRvOwog
ICAgfQogICAgLmRyYXdlci5vcGVuIHsgdHJhbnNmb3JtOiB0cmFuc2xhdGVYKDApOyB9CiAgICAu
ZHJhd2VyLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNl
LWJldHdlZW47IGFsaWduLWl0ZW1zOiBmbGV4LXN0YXJ0OyBnYXA6IDEycHg7CiAgICAgIHBhZGRp
bmctYm90dG9tOiAxMnB4OyBib3JkZXItYm90dG9tOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAg
ICB9CiAgICAuZHJhd2VyLWZvcm0geyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29s
dW1uOyBnYXA6IDE0cHg7IH0KICAgIC5kYW5nZXItem9uZSB7CiAgICAgIG1hcmdpbi10b3A6IDRw
eDsgYm9yZGVyLXRvcDogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBwYWRkaW5nLXRvcDogMTRweDsK
ICAgICAgZGlzcGxheTogZ3JpZDsgZ2FwOiA5cHg7CiAgICB9CiAgICAuZGFuZ2VyLXJvdyB7IGRp
c3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyIDFmcjsgZ2FwOiA4cHg7IH0K
CiAgICAvKiBEaWFsb2dzICovCiAgICBkaWFsb2cgewogICAgICB3aWR0aDogbWluKDQ4MHB4LCBj
YWxjKDEwMCUgLSAyOHB4KSk7IG1heC1oZWlnaHQ6IGNhbGMoMTAwdmggLSAyOHB4KTsgcGFkZGlu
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
Zy1ib2R5IHsKICAgICAgcGFkZGluZzogMjJweDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rp
b246IGNvbHVtbjsgZ2FwOiAxNHB4OwogICAgICBtYXgtaGVpZ2h0OiBjYWxjKDEwMHZoIC0gMzBw
eCk7IG92ZXJmbG93LXk6IGF1dG87CiAgICB9CiAgICAuZGlhbG9nLXRpdGxlIHsgbWFyZ2luOiAw
OyBmb250LXNpemU6IDE3cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kaWFsb2ctY29weSB7
IG1hcmdpbjogMDsgZm9udC1zaXplOiAxM3B4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBsaW5lLWhl
aWdodDogMS41NTsgfQogICAgLmRpYWxvZy1hY3Rpb25zIHsgZGlzcGxheTogZmxleDsganVzdGlm
eS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4cHg7IG1hcmdpbi10b3A6IDRweDsgfQogICAgLm1v
bm8tYm94IHsKICAgICAgd2lkdGg6IDEwMCU7IHBhZGRpbmc6IDlweCAxMXB4OyBib3JkZXItcmFk
aXVzOiA5cHg7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5k
OiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtZmFtaWx5
OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyBmb250
LXNpemU6IDEycHg7CiAgICAgIHdvcmQtYnJlYWs6IGJyZWFrLWFsbDsKICAgIH0KCiAgICAvKiBD
dXN0b20gRGF0ZSBQaWNrZXIgKi8KICAgIC5kYXRlLXRyaWdnZXIgewogICAgICBjdXJzb3I6IHBv
aW50ZXI7IGNhcmV0LWNvbG9yOiB0cmFuc3BhcmVudDsgdXNlci1zZWxlY3Q6IG5vbmU7CiAgICB9
CiAgICAuZHAtbWFzayB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgaW5zZXQ6IDA7IHotaW5kZXg6
IDg5OyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgZGlzcGxheTogbm9uZTsKICAgIH0KICAgIC5k
cC1tYXNrLm9wZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLXBvcG92ZXIgewogICAgICBw
b3NpdGlvbjogZml4ZWQ7IHotaW5kZXg6IDkwOyB3aWR0aDogMjk2cHg7CiAgICAgIGJhY2tncm91
bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVy
LXJhZGl1czogMTRweDsKICAgICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsgcGFkZGlu
ZzogMTJweDsgZGlzcGxheTogbm9uZTsgdXNlci1zZWxlY3Q6IG5vbmU7CiAgICB9CiAgICAuZHAt
cG9wb3Zlci5vcGVuIHsgZGlzcGxheTogYmxvY2s7IH0KICAgIC5kcC1oZWFkIHsKICAgICAgZGlz
cGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50OiBzcGFjZS1i
ZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLWJvdHRvbTogMTBweDsKICAgIH0KICAgIC5k
cC1uYXYtZ3JvdXAgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDRw
eDsgfQogICAgLmRwLWljb24tYnRuIHsKICAgICAgd2lkdGg6IDI4cHg7IGhlaWdodDogMjhweDsg
cGFkZGluZzogMDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFweCBzb2xpZCB0
cmFuc3BhcmVudDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigtLXRl
eHQpOwogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6IGNlbnRlcjsgZm9u
dC1zaXplOiAxM3B4OyBsaW5lLWhlaWdodDogMTsKICAgICAgdHJhbnNpdGlvbjogYm9yZGVyLWNv
bG9yIC4xNHMsIGJhY2tncm91bmQgLjE0czsKICAgIH0KICAgIC5kcC1pY29uLWJ0bjpob3Zlcjpu
b3QoOmRpc2FibGVkKSB7IGJvcmRlci1jb2xvcjogdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZh
cigtLWJnKTsgfQogICAgLmRwLWljb24tYnRuOmRpc2FibGVkIHsgb3BhY2l0eTogLjMyOyBjdXJz
b3I6IG5vdC1hbGxvd2VkOyB9CiAgICAuZHAtdGl0bGUtZ3JvdXAgeyBkaXNwbGF5OiBmbGV4OyBh
bGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDRweDsgfQogICAgLmRwLXRpdGxlLWJ0biB7CiAgICAg
IGJvcmRlcjogMDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10ZXh0KTsK
ICAgICAgcGFkZGluZzogNHB4IDhweDsgYm9yZGVyLXJhZGl1czogOHB4OyBmb250LXNpemU6IDEz
cHg7IGZvbnQtd2VpZ2h0OiA2NTA7CiAgICAgIGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFy
LW51bXM7IHRyYW5zaXRpb246IGJhY2tncm91bmQgLjE0cywgY29sb3IgLjE0czsKICAgIH0KICAg
IC5kcC10aXRsZS1idG46aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xv
cjogdmFyKC0tYWNjZW50KTsgfQogICAgLmRwLXJhbmdlLWxhYmVsIHsKICAgICAgZm9udC1zaXpl
OiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xvcjogdmFyKC0tdGV4dCk7IGZvbnQtdmFyaWFu
dC1udW1lcmljOiB0YWJ1bGFyLW51bXM7CiAgICB9CiAgICAuZHAtd2Vla2RheXMgewogICAgICBk
aXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCg3LCAxZnIpOyBnYXA6
IDNweDsKICAgICAgbWFyZ2luLWJvdHRvbTogNXB4OyB0ZXh0LWFsaWduOiBjZW50ZXI7IGZvbnQt
c2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgZm9udC13ZWlnaHQ6IDYwMDsKICAgIH0K
ICAgIC5kcC1kYXlzIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBl
YXQoNywgMWZyKTsgZ2FwOiAzcHg7IH0KICAgIC5kcC1ncmlkLTR4MyB7IGRpc3BsYXk6IGdyaWQ7
IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDMsIDFmcik7IGdhcDogNnB4OyBwYWRkaW5n
OiA0cHggMDsgfQogICAgLmRwLWNlbGwgewogICAgICBoZWlnaHQ6IDMycHg7IHBhZGRpbmc6IDA7
IGJvcmRlci1yYWRpdXM6IDhweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdHJhbnNwYXJlbnQ7
IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQt
c2l6ZTogMTJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgICAgdHJh
bnNpdGlvbjogYmFja2dyb3VuZCAuMTJzLCBib3JkZXItY29sb3IgLjEycywgY29sb3IgLjEyczsK
ICAgIH0KICAgIC5kcC1ncmlkLTR4MyAuZHAtY2VsbCB7IGhlaWdodDogMzhweDsgZm9udC1zaXpl
OiAxM3B4OyBmb250LXdlaWdodDogNTAwOyB9CiAgICAuZHAtY2VsbDpob3Zlcjpub3QoOmRpc2Fi
bGVkKSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IH0KICAgIC5kcC1jZWxsOmRpc2Fi
bGVkIHsgY29sb3I6IHZhcigtLW11dGVkKTsgb3BhY2l0eTogLjM0OyBjdXJzb3I6IG5vdC1hbGxv
d2VkOyB9CiAgICAuZHAtY2VsbC5pcy10b2RheSB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50
KTsgY29sb3I6IHZhcigtLWFjY2VudCk7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5kcC1jZWxs
LmlzLXNlbGVjdGVkIHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0taW5rKSAhaW1wb3J0YW50OyBj
b2xvcjogdmFyKC0taW5rLWZnKSAhaW1wb3J0YW50OwogICAgICBib3JkZXItY29sb3I6IHZhcigt
LWluaykgIWltcG9ydGFudDsgZm9udC13ZWlnaHQ6IDcwMDsKICAgIH0KICAgIC5kcC1mb290IHsK
ICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50
OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDZweDsKICAgICAgbWFyZ2luLXRvcDogMTBweDsgcGFkZGlu
Zy10b3A6IDEwcHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KICAg
IC5kcC1xdWljay1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdh
cDogNXB4OyBmbGV4LXdyYXA6IHdyYXA7IH0KICAgIC5kcC1xdWljay1idG4gewogICAgICBoZWln
aHQ6IDI2cHg7IHBhZGRpbmc6IDAgOHB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAgICAgIGJvcmRl
cjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBj
b2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDUw
MDsgdHJhbnNpdGlvbjogYWxsIC4xMnM7CiAgICB9CiAgICAuZHAtcXVpY2stYnRuOmhvdmVyIHsg
Ym9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgYmFja2dy
b3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyB9CiAgICAuZHAtcXVpY2stYnRuLmNsZWFyIHsgYmFj
a2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5kcC1xdWlj
ay1idG4uY2xlYXI6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWRhbmdlcik7IGNvbG9yOiB2
YXIoLS1kYW5nZXIpOyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IH0KCiAgICAvKiBU
b2FzdCAqLwogICAgLnRvYXN0IHsKICAgICAgcG9zaXRpb246IGZpeGVkOyByaWdodDogMjJweDsg
Ym90dG9tOiAyMHB4OyB6LWluZGV4OiA4MDsKICAgICAgbWF4LXdpZHRoOiBtaW4oNDIwcHgsIGNh
bGMoMTAwJSAtIDQ0cHgpKTsgcGFkZGluZzogMTFweCAxNXB4OyBib3JkZXItcmFkaXVzOiAxMXB4
OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmspOyBjb2xvcjogdmFyKC0taW5rLWZnKTsgYm94
LXNoYWRvdzogdmFyKC0tc2hhZG93LW1kKTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBmb250LXdl
aWdodDogNTAwOwogICAgICBvcGFjaXR5OiAwOyB0cmFuc2Zvcm06IHRyYW5zbGF0ZVkoOHB4KTsg
cG9pbnRlci1ldmVudHM6IG5vbmU7IHRyYW5zaXRpb246IG9wYWNpdHkgLjJzLCB0cmFuc2Zvcm0g
LjJzOwogICAgfQogICAgLnRvYXN0LnNob3cgeyBvcGFjaXR5OiAxOyB0cmFuc2Zvcm06IHRyYW5z
bGF0ZVkoMCk7IH0KICAgIC50b2FzdC5lcnJvciB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlcik7
IGNvbG9yOiAjZmZmOyB9CgogICAgLyogRGlyZWN0IFJ1bGVzIExlZnQtUmlnaHQgU3BsaXQgKi8K
ICAgIC5ydWxlcy1oZWFkIHsKICAgICAgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBz
cGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogY2VudGVyOwogICAgICBnYXA6IDEycHg7IGZsZXgt
d3JhcDogd3JhcDsgbWFyZ2luLWJvdHRvbTogMTRweDsKICAgIH0KICAgIC5ydWxlcy1zcGxpdCB7
CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMjc2cHggbWlubWF4
KDAsIDFmcik7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBz
b2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czogMThweDsKICAgICAgb3ZlcmZsb3c6IGhp
ZGRlbjsgbWluLWhlaWdodDogNDYwcHg7IGJveC1zaGFkb3c6IHZhcigtLXNoYWRvdy1zbSk7CiAg
ICB9CiAgICAucnVsZXMtbmF2IHsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsg
Ym9yZGVyLXJpZ2h0OiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICAgIHBhZGRpbmc6IDE0cHg7
IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogOHB4OwogICAgfQog
ICAgLnJ1bGUtY2F0IHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsg
anVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7CiAgICAgIHBhZGRpbmc6
IDExcHggMTNweDsgYm9yZGVyLXJhZGl1czogMTJweDsgYm9yZGVyOiAxcHggc29saWQgdHJhbnNw
YXJlbnQ7CiAgICAgIGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBjdXJzb3I6IHBvaW50ZXI7IHRl
eHQtYWxpZ246IGxlZnQ7IHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAgLnJ1bGUtY2F0
OmhvdmVyIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IH0KICAgIC5ydWxlLWNhdC5hY3Rp
dmUgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyLWNvbG9yOiB2YXIoLS1saW5l
KTsgYm94LXNoYWRvdzogMCAycHggOHB4IHJnYmEoMCwwLDAsLjA0KTsgfQogICAgLnJ1bGUtY2F0
LXRpdGxlIHsgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjUwOyBjb2xvcjogdmFyKC0t
dGV4dCk7IH0KICAgIC5ydWxlLWNhdC1zdWIgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IG1hcmdpbi10b3A6IDJweDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXIt
bnVtczsgfQogICAgLnJ1bGVzLWRpdmlkZXIgeyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0t
bGluZSk7IG1hcmdpbjogNHB4OyB9CiAgICAucnVsZXMtZGV0YWlsIHsgcGFkZGluZzogMjBweCAy
NHB4OyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7IG1p
bi13aWR0aDogMDsgfQogICAgLnJ1bGVzLWRldGFpbC1oZWFkIHsKICAgICAgZGlzcGxheTogZmxl
eDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1pdGVtczogZmxleC1zdGFy
dDsgZ2FwOiAxMnB4OyBmbGV4LXdyYXA6IHdyYXA7CiAgICAgIHBhZGRpbmctYm90dG9tOiAxMnB4
OyBib3JkZXItYm90dG9tOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAgICAuYWRkLWJh
ciB7IGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyIDE2MHB4IGF1dG87
IGdhcDogOHB4OyB9CiAgICAuYWRkLXByZXZpZXcgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2
YXIoLS1tdXRlZCk7IG1hcmdpbi10b3A6IC02cHg7IGZvbnQtZmFtaWx5OiB1aS1tb25vc3BhY2Us
IFNGTW9uby1SZWd1bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyB9CiAgICAuYWRkLXByZXZpZXcu
b2sgeyBjb2xvcjogdmFyKC0tYWNjZW50KTsgfQogICAgLmFkZC1wcmV2aWV3LmVyciB7IGNvbG9y
OiB2YXIoLS1kYW5nZXIpOyB9CiAgICAuc2l0ZS1saXN0IHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10
ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikpOyBnYXA6IDEwcHg7IH0K
ICAgIC5zaXRlLWl0ZW0gewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsKICAgICAgcGFkZGlu
ZzogMTBweCAxMnB4OyBib3JkZXItcmFkaXVzOiAxMXB4OyBib3JkZXI6IDFweCBzb2xpZCB2YXIo
LS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tYmcpOwogICAgICBtaW4td2lkdGg6IDA7CiAgICB9
CiAgICAuc2l0ZS1pdGVtLm9mZiB7IG9wYWNpdHk6IC41MjsgfQogICAgLnNpdGUtbmFtZSB7IGZv
bnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6IDYwMDsgd29yZC1icmVhazogYnJlYWstd29yZDsg
fQogICAgLnNpdGUtZG9tYWluIHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQp
OyBmb250LWZhbWlseTogdWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwgQ29uc29sYXMsIG1v
bm9zcGFjZTsgd29yZC1icmVhazogYnJlYWstYWxsOyB9CiAgICAuZ3JwLXBpbGxzIHsgZGlzcGxh
eTogZmxleDsgZmxleC13cmFwOiB3cmFwOyBnYXA6IDZweDsgbWFyZ2luLXRvcDogNnB4OyB9CiAg
ICAuZ3JwLXBpbGwgewogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS1tdXRlZCk7CiAgICAgIHBhZGRpbmc6
IDRweCAxMHB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2Vp
Z2h0OiA1MDA7CiAgICAgIHRyYW5zaXRpb246IGFsbCAuMTRzOwogICAgfQogICAgLmdycC1waWxs
OmhvdmVyIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tdGV4dCk7
IH0KICAgIC5ncnAtcGlsbC5vbiB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgYmFja2dy
b3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgZm9udC13ZWln
aHQ6IDYwMDsgfQogICAgLmdycC1waWxsLmdsb2JhbC1vZmYgeyBvcGFjaXR5OiAuNTI7IGJvcmRl
ci1zdHlsZTogZGFzaGVkOyB9CiAgICAuZHItZ2xvYmFsLWNoZWNrIHsKICAgICAgcGFkZGluZzog
MTFweCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1s
aW5lKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGRpc3BsYXk6IGZsZXg7IGZs
ZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogOHB4OwogICAgfQogICAgLmRyLWdsb2JhbC1yb3cg
eyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNw
YWNlLWJldHdlZW47IGdhcDogOHB4OyB9CiAgICAuZHItZ2xvYmFsLXN0YXRzIHsgZGlzcGxheTog
ZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA2cHg7IGZsZXgtd3JhcDogd3JhcDsgZm9u
dC1zaXplOiAxMXB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAu
ZHItYmF0Y2gtYmFyIHsKICAgICAgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsg
anVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBnYXA6IDEwcHg7IGZsZXgtd3JhcDogd3Jh
cDsKICAgICAgcGFkZGluZzogOXB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRlcjog
MXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOwogICAg
fQogICAgLmRyLWJhdGNoLXN0YXRzIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRl
cjsgZ2FwOiA4cHg7IGZsZXgtd3JhcDogd3JhcDsgZm9udC1zaXplOiAxMnB4OyBmb250LXZhcmlh
bnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAuZHItc3RhdC1vayB7IGNvbG9yOiB2YXIo
LS1nb29kKTsgZm9udC13ZWlnaHQ6IDY1MDsgfQogICAgLmRyLXN0YXQtZmFpbCB7IGNvbG9yOiB2
YXIoLS1kYW5nZXIpOyBmb250LXdlaWdodDogNjUwOyB9CiAgICAuZHItc3RhdHVzIHsKICAgICAg
ZGlzcGxheTogaW5saW5lLWZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyBmbGV4
OiAwIDAgYXV0bzsKICAgICAgZm9udC1zaXplOiAxMXB4OyBmb250LXdlaWdodDogNjUwOyBmb250
LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAg
fQogICAgLmRyLW1hcmstb2sgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRl
bXM6IGNlbnRlcjsgd2lkdGg6IDE3cHg7IGhlaWdodDogMTdweDsgYm9yZGVyLXJhZGl1czogNTAl
OwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1nb29kLXNvZnQpOyBjb2xvcjogdmFyKC0tZ29vZCk7
IGZvbnQtc2l6ZTogMTFweDsgbGluZS1oZWlnaHQ6IDE7CiAgICB9CiAgICAuZHItbWFyay1mYWls
IHsKICAgICAgZGlzcGxheTogaW5saW5lLWdyaWQ7IHBsYWNlLWl0ZW1zOiBjZW50ZXI7IHdpZHRo
OiAxN3B4OyBoZWlnaHQ6IDE3cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsKICAgICAgYmFja2dyb3Vu
ZDogdmFyKC0tZGFuZ2VyLXNvZnQpOyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgZm9udC1zaXplOiAx
MXB4OyBsaW5lLWhlaWdodDogMTsKICAgIH0KICAgIC5kci1sYXQgeyBwYWRkaW5nOiAxcHggNnB4
OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA2MDA7
IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC5kci1sYXQuZmFzdCB7
IGJhY2tncm91bmQ6IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAg
LmRyLWxhdC5taWQgeyBiYWNrZ3JvdW5kOiB2YXIoLS13YXJuLXNvZnQpOyBjb2xvcjogdmFyKC0t
d2Fybik7IH0KICAgIC5kci1sYXQuc2xvdyB7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0
KTsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0KICAgIC5kci1taW5pLXNwaW4gewogICAgICBkaXNw
bGF5OiBpbmxpbmUtYmxvY2s7IHdpZHRoOiAxM3B4OyBoZWlnaHQ6IDEzcHg7IGJvcmRlci1yYWRp
dXM6IDUwJTsKICAgICAgYm9yZGVyOiAycHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci10b3At
Y29sb3I6IHZhcigtLWFjY2VudCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNTcGluIC43cyBsaW5l
YXIgaW5maW5pdGU7IHZlcnRpY2FsLWFsaWduOiBtaWRkbGU7CiAgICB9CiAgICAuaW1wLWJveCB7
IHBhZGRpbmc6IDlweCAxMXB4OyBib3JkZXItcmFkaXVzOiAxMHB4OyBiYWNrZ3JvdW5kOiB2YXIo
LS1zdXJmYWNlLTIpOyBmb250LXNpemU6IDEycHg7IH0KICAgIC5zcGVlZC1ncmlkIHsgZGlzcGxh
eTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFmcikp
OyBnYXA6IDhweDsgfQogICAgLnNwZWVkLXN1YiB7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0
aW9uOiBjb2x1bW47IGdhcDogNHB4OyB9CiAgICAuc3BlZWQtc3ViIHNwYW4geyBmb250LXNpemU6
IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5wcmVzZXQtcm93IHsgZGlzcGxheTog
ZmxleDsgZmxleC13cmFwOiB3cmFwOyBnYXA6IDZweDsgbWFyZ2luLXRvcDogMnB4OyB9CiAgICAu
cHJlc2V0LWNoaXAgewogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgICBmb250LXNp
emU6IDExcHg7IGZvbnQtd2VpZ2h0OiA1NTA7IHBhZGRpbmc6IDNweCA5cHg7IGJvcmRlci1yYWRp
dXM6IDk5OXB4OwogICAgICBjdXJzb3I6IHBvaW50ZXI7IHRyYW5zaXRpb246IGJvcmRlci1jb2xv
ciAuMTVzLCBiYWNrZ3JvdW5kIC4xNXMsIGNvbG9yIC4xNXM7CiAgICB9CiAgICAucHJlc2V0LWNo
aXA6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIoLS1hY2Nl
bnQpOyB9CiAgICAuaXAtcGljay1saXN0IHsKICAgICAgZGlzcGxheTogZmxleDsgZmxleC1kaXJl
Y3Rpb246IGNvbHVtbjsgZ2FwOiA2cHg7CiAgICAgIG1heC1oZWlnaHQ6IDE0OHB4OyBvdmVyZmxv
dy15OiBhdXRvOwogICAgICBwYWRkaW5nOiA4cHg7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOyBib3JkZXItcmFkaXVzOiAxMHB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOwog
ICAgfQogICAgLmlwLXBpY2staXRlbSB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1z
OiBjZW50ZXI7IGdhcDogOHB4OwogICAgICBmb250LXNpemU6IDEycHg7IGN1cnNvcjogcG9pbnRl
cjsgcGFkZGluZzogNHB4IDZweDsgYm9yZGVyLXJhZGl1czogN3B4OwogICAgICB0cmFuc2l0aW9u
OiBiYWNrZ3JvdW5kIC4xMnM7CiAgICB9CiAgICAuaXAtcGljay1pdGVtOmhvdmVyIHsgYmFja2dy
b3VuZDogdmFyKC0tc3VyZmFjZSk7IH0KICAgIC5pcC1waWNrLWl0ZW0gaW5wdXRbdHlwZT0iY2hl
Y2tib3giXSB7IGFjY2VudC1jb2xvcjogdmFyKC0tYWNjZW50KTsgY3Vyc29yOiBwb2ludGVyOyBm
bGV4OiAwIDAgYXV0bzsgfQogICAgLmlwLWZhbSB7CiAgICAgIGZvbnQtc2l6ZTogMTBweDsgZm9u
dC13ZWlnaHQ6IDY1MDsgcGFkZGluZzogMXB4IDZweDsgYm9yZGVyLXJhZGl1czogOTk5cHg7IGZs
ZXg6IDAgMCBhdXRvOwogICAgICBiYWNrZ3JvdW5kOiBjb2xvci1taXgoaW4gc3JnYiwgdmFyKC0t
YWNjZW50KSAxNCUsIHRyYW5zcGFyZW50KTsgY29sb3I6IHZhcigtLWFjY2VudCk7CiAgICB9CiAg
ICAuaXAtZmFtLnY2IHsgYmFja2dyb3VuZDogY29sb3ItbWl4KGluIHNyZ2IsIHZhcigtLWdvb2Qp
IDE0JSwgdHJhbnNwYXJlbnQpOyBjb2xvcjogdmFyKC0tZ29vZCk7IH0KICAgIC5pcC1hZGRyIHsg
Zm9udC1mYW1pbHk6IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3VsYXIsIE1lbmxvLCBDb25zb2xh
cywgbW9ub3NwYWNlOyBmb250LXNpemU6IDEycHg7IHdvcmQtYnJlYWs6IGJyZWFrLWFsbDsgfQog
ICAgLmlwLWVtcHR5IHsgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBwYWRk
aW5nOiA0cHggMnB4OyB9CgogICAgQG1lZGlhIChtYXgtd2lkdGg6IDkyMHB4KSB7CiAgICAgIC50
b3BiYXIgeyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IDFmcjsganVzdGlmeS1pdGVtczogc3RhcnQ7
IH0KICAgICAgLnBpbGwtbmF2IHsgb3JkZXI6IDM7IH0KICAgICAgLnRvcC1yaWdodCB7IHBvc2l0
aW9uOiBhYnNvbHV0ZTsgdG9wOiAyMHB4OyByaWdodDogMjRweDsgfQogICAgICAub3ZlcnZpZXct
Z3JpZCwgLnVzZXItY2FyZHMsIC5zZXR0aW5ncy1zdGFjaywgLnBsYWNlaG9sZGVyLWdyaWQsIC5y
dWxlcy1zcGxpdCwgLnNpdGUtbGlzdCB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyB9CiAg
ICAgIC5hZG1pbi1jYXJkLW1haW4geyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IDFmcjsgfQogICAg
ICAuYWRtaW4tYWN0aW9ucyB7IGp1c3RpZnktY29udGVudDogZmxleC1zdGFydDsgfQogICAgICAu
YWRtaW4tc3RhdHMgeyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwg
MWZyKSk7IH0KICAgICAgLnFvcy1wcm9mLWdyaWQgeyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJl
cGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IH0KICAgICAgLnJ1bGVzLW5hdiB7IGJvcmRlci1yaWdo
dDogMDsgYm9yZGVyLWJvdHRvbTogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyB9CiAgICAgIC5hZGQt
YmFyIHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnI7IH0KICAgICAgLnUtc3RhdHMgeyBncmlk
LXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7IH0KICAgIH0KICA8
L3N0eWxlPgo8L2hlYWQ+Cjxib2R5PgogIDxkaXYgY2xhc3M9InNoZWxsIj4KICAgIDxoZWFkZXIg
Y2xhc3M9InRvcGJhciI+CiAgICAgIDxkaXYgY2xhc3M9ImJyYW5kIj4KICAgICAgICA8c3BhbiBj
bGFzcz0iYnJhbmQtZG90IiBpZD0iY29ubi1kb3QiIGFyaWEtaGlkZGVuPSJ0cnVlIj48L3NwYW4+
CiAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgPGRpdiBjbGFzcz0i
YnJhbmQtdGl0bGUiPua1gemHj+euoeeQhuaOp+WItuWPsDwvZGl2PgogICAgICAgICAgPGRpdiBj
bGFzcz0iYnJhbmQtc3ViIj48c3BhbiBpZD0iYWRtaW4tbmFtZSI+566h55CG5ZGY6aqM6K+B5Lit
PC9zcGFuPiDCtyA8c3BhbiBpZD0idXBkYXRlZCI+5q2j5Zyo6L+e5o6lPC9zcGFuPjwvZGl2Pgog
ICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxuYXYgY2xhc3M9InBpbGwtbmF2IiBh
cmlhLWxhYmVsPSLkuLvlr7zoiKoiPgogICAgICAgIDxidXR0b24gY2xhc3M9InBpbGwtdGFiIGFj
dGl2ZSIgdHlwZT0iYnV0dG9uIiBkYXRhLXRhYj0ibWFpbiI+5oC76KeI5LiO55So5oi3PC9idXR0
b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0icGlsbC10YWIiIHR5cGU9ImJ1dHRvbiIgZGF0YS10
YWI9InJ1bGVzIj7nm7Tov57op4TliJk8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJw
aWxsLXRhYiIgdHlwZT0iYnV0dG9uIiBkYXRhLXRhYj0ic2V0dGluZ3MiPui0puWNleS4juiuvue9
rjwvYnV0dG9uPgogICAgICA8L25hdj4KCiAgICAgIDxkaXYgY2xhc3M9InRvcC1yaWdodCI+CiAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJ0aGVtZS1idG4i
IGFyaWEtbGFiZWw9IuWIh+aNoua3sea1heiJsuS4u+mimCI+5rex6ImyPC9idXR0b24+CiAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJsb2dvdXQtYnRuIiB0
aXRsZT0i6YCA5Ye65b2T5YmN5rWP6KeI5Zmo55m75b2V5Lya6K+dIj7pgIDlh7o8L2J1dHRvbj4K
ICAgICAgPC9kaXY+CiAgICA8L2hlYWRlcj4KCiAgICA8ZGl2IGNsYXNzPSJlcnJvci1wYW5lbCIg
aWQ9ImVycm9yLXBhbmVsIiByb2xlPSJhbGVydCI+PC9kaXY+CgogICAgPCEtLSBUQUIgMTogT1ZF
UlZJRVcgKyBVU0VSUyAtLT4KICAgIDxzZWN0aW9uIGNsYXNzPSJ2aWV3IGFjdGl2ZSIgaWQ9InRh
Yi1tYWluIj4KICAgICAgPGRpdiBjbGFzcz0ib3ZlcnZpZXctZ3JpZCI+CiAgICAgICAgPCEtLSBU
b3AtTGVmdDogTGl2ZSBTcGVlZCArIDYwcyBXYXZlZm9ybSAtLT4KICAgICAgICA8YXJ0aWNsZSBj
bGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJlbD0i5YWo5pyN5a6e5pe2572R6YCfIj4KICAgICAgICAg
IDxkaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICAgIDxz
cGFuPuWFqOacjeWunuaXtue9kemAn++8iOi/kSA2MCDnp5LvvIk8L3NwYW4+CiAgICAgICAgICAg
ICAgPHNwYW4gY2xhc3M9ImJhZGdlIGdvb2QiIGlkPSJhY3RpdmUtdXNlcnMtYmFkZ2UiPuWKoOi9
veS4rTwvc3Bhbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYt
YmlnIiBpZD0ibGl2ZS1zcGVlZCI+4oCUPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InYt
c3ViIiBpZD0id2F2ZS1tZXRhIj7lhajkvZPnlKjmiLfkuIrkvKDkuI7kuIvovb3lkIjorqEgwrcg
5q+P56eS5Yi35pawPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxzdmcgaWQ9Im1p
bmktd2F2ZSIgdmlld0JveD0iMCAwIDQ4MCA1OCIgd2lkdGg9IjEwMCUiIGhlaWdodD0iNTgiIHBy
ZXNlcnZlQXNwZWN0UmF0aW89Im5vbmUiIGFyaWEtbGFiZWw9Iui/kSA2MCDnp5LnvZHpgJ/ms6Ll
vaIiPjwvc3ZnPgogICAgICAgIDwvYXJ0aWNsZT4KCiAgICAgICAgPCEtLSBUb3AtUmlnaHQ6IDMw
LWRheSBEYWlseSBUcmFmZmljIFRyZW5kICg2MHMgcG9sbGluZyB2aWEgR0VUIGFwaS9oaXN0b3J5
KSAtLT4KICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJlbD0i6L+RIDMw
IOWkqea1gemHj+i2i+WKvyI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIiBzdHlsZT0i
ZmxleC13cmFwOndyYXAiPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxp
Z24taXRlbXM6Y2VudGVyO2dhcDo4cHgiPgogICAgICAgICAgICAgIDxzcGFuPui/kSAzMCDlpKnm
tYHph4/otovlir88L3NwYW4+CiAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2Vu
dCIgaWQ9Imhpc3QtdG90YWwtYmFkZ2UiPuWQiOiuoSDigJQ8L3NwYW4+CiAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJoaXN0LWhlYWQtcmlnaHQiPgogICAgICAgICAg
ICAgIDxzZWxlY3QgY2xhc3M9Imhpc3Qtc2VsZWN0IiBpZD0iaGlzdC11c2VyLXNlbGVjdCIgYXJp
YS1sYWJlbD0i562b6YCJ5Y6G5Y+y5rWB6YeP55So5oi3Ij4KICAgICAgICAgICAgICAgIDxvcHRp
b24gdmFsdWU9IiI+5YWo5pyN5oC76K6hPC9vcHRpb24+CiAgICAgICAgICAgICAgPC9zZWxlY3Q+
CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNz
PSJoaXN0LXdyYXAiIGlkPSJoaXN0LXdyYXAiPgogICAgICAgICAgICA8c3ZnIGNsYXNzPSJoaXN0
LXN2ZyIgaWQ9Imhpc3Qtc3ZnIiB2aWV3Qm94PSIwIDAgNDgwIDExMiIgcHJlc2VydmVBc3BlY3RS
YXRpbz0ibm9uZSIgYXJpYS1sYWJlbD0i6L+RIDMwIOWkqeavj+aXpea1gemHj+afseeKtuWbviI+
PC9zdmc+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9Imhpc3QtdG9vbHRpcCIgaWQ9Imhpc3QtdG9v
bHRpcCIgcm9sZT0idG9vbHRpcCI+PC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICA8L2Fy
dGljbGU+CgogICAgICAgIDwhLS0gQm90dG9tLUxlZnQ6IFNlcnZlciBNb250aGx5IFF1b3RhIChE
b251dCBSaW5nICsgNC1yb3cgS1YpIC0tPgogICAgICAgIDxhcnRpY2xlIGNsYXNzPSJvdi1jYXJk
IiBhcmlhLWxhYmVsPSLmnI3liqHlmajmnIjmtYHph4/phY3pop0iPgogICAgICAgICAgPGRpdiBj
bGFzcz0idi1sYWJlbCI+CiAgICAgICAgICAgIDxzcGFuIGlkPSJzZXJ2ZXItcXVvdGEtdGl0bGUi
IHN0eWxlPSJmb250LXdlaWdodDo2MDA7Y29sb3I6dmFyKC0tdGV4dCkiPuacjeWKoeWZqOaciOa1
gemHj+mFjeminTwvc3Bhbj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIGxpbmstYnRu
IiB0eXBlPSJidXR0b24iIGlkPSJnb3RvLXNldHRpbmdzLWJ0biIgdGl0bGU9IueCueWHu+WJjeW+
gOi0puWNleS4juiuvue9riI+5Ymp5L2ZIOKAlCDlpKnph43nva48L2J1dHRvbj4KICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtYm9keSI+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRvbnV0LXdyYXAiPgogICAgICAgICAgICAgIDxzdmcgY2xhc3M9ImRvbnV0LXN2
ZyIgdmlld0JveD0iMCAwIDEyMCAxMjAiIGFyaWEtaGlkZGVuPSJ0cnVlIj4KICAgICAgICAgICAg
ICAgIDxjaXJjbGUgY2xhc3M9ImRvbnV0LXRyYWNrIiBjeD0iNjAiIGN5PSI2MCIgcj0iNDgiLz4K
ICAgICAgICAgICAgICAgIDxjaXJjbGUgY2xhc3M9ImRvbnV0LWFyYyIgaWQ9InNlcnZlci1xdW90
YS1yaW5nIiBjeD0iNjAiIGN5PSI2MCIgcj0iNDgiIHRyYW5zZm9ybT0icm90YXRlKC05MCA2MCA2
MCkiIHN0cm9rZS1kYXNoYXJyYXk9IjMwMS41OSIgc3Ryb2tlLWRhc2hvZmZzZXQ9IjMwMS41OSIg
c3R5bGU9Im9wYWNpdHk6MCIvPgogICAgICAgICAgICAgIDwvc3ZnPgogICAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRvbnV0LWNlbnRlciI+CiAgICAgICAgICAgICAgICA8c3Ryb25nIGNsYXNzPSJk
b251dC1wY3QiIGlkPSJzZXJ2ZXItcXVvdGEtcGN0Ij7igJQ8L3N0cm9uZz4KICAgICAgICAgICAg
ICAgIDxzcGFuIGNsYXNzPSJkb251dC1zdWIiPuW3sua2iOiAlzwvc3Bhbj4KICAgICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3Rh
LWt2Ij4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuaciOaAu+mH
j+S4iumZkDwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItcXVvdGEiPuKAlDwvc3Ryb25nPjwvZGl2
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLXJvdyI+PHNwYW4+5pys5pyI5bey55So
PC9zcGFuPjxzdHJvbmcgaWQ9InRvdGFsLXVzZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLXJvdyI+PHNwYW4+5LiK5LygIC8g5LiL6L29PC9zcGFu
PjxzdHJvbmcgaWQ9InNlcnZlci11cGRvd24iPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InF1b3RhLXJvdyI+PHNwYW4+5b2T5YmN5Ymp5L2ZPC9zcGFuPjxzdHJv
bmcgaWQ9InNlcnZlci1yZW1haW5pbmciIGNsYXNzPSJnb29kIj7igJQ8L3N0cm9uZz48L2Rpdj4K
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICA8L2FydGljbGU+Cgog
ICAgICAgIDwhLS0gQm90dG9tLVJpZ2h0OiBTZXJ2ZXIgSGVhbHRoIC8gc2luZy1ib3ggU3RhdHVz
ICg1cyBpbmRlcGVuZGVudCBwb2xsaW5nKSAtLT4KICAgICAgICA8YXJ0aWNsZSBjbGFzcz0ib3Yt
Y2FyZCIgYXJpYS1sYWJlbD0i5pyN5Yqh5Zmo5YGl5bq35LiOIHNpbmctYm94IOeKtuaAgSI+CiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlz
cGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICAgICAgICA8c3Bh
bj5zaW5nLWJveCDmnI3liqE8L3NwYW4+CiAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdl
IiBpZD0ic3lzLXN0YXR1cy1iYWRnZSI+5qOA5rWL5LitPC9zcGFuPgogICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgICAgPHNwYW4gaWQ9InN5cy11cHRpbWUiPuKAlDwvc3Bhbj4KICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0ic3lzLWdyaWQiPgogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJzeXMtcGlsbCI+PHNwYW4+Q1BVPC9zcGFuPjxzdHJvbmcgaWQ9InN5cy1jcHUtdmFs
Ij7igJQ8L3N0cm9uZz48ZGl2IGNsYXNzPSJzeXMtbWluaSI+PGkgaWQ9InN5cy1jcHUtYmFyIiBz
dHlsZT0id2lkdGg6MCUiPjwvaT48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0i
c3lzLXBpbGwiPjxzcGFuPuWGheWtmDwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtbWVtLXZhbCI+4oCU
PC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtbWVtLWJhciIgc3R5bGU9
IndpZHRoOjAlIj48L2k+PC9kaXY+PC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1w
aWxsIj48c3Bhbj7no4Hnm5g8L3NwYW4+PHN0cm9uZyBpZD0ic3lzLWRpc2stdmFsIj7igJQ8L3N0
cm9uZz48ZGl2IGNsYXNzPSJzeXMtbWluaSI+PGkgaWQ9InN5cy1kaXNrLWJhciIgc3R5bGU9Indp
ZHRoOjAlIj48L2k+PC9kaXY+PC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYg
Y2xhc3M9InYtc3ViIiBpZD0ic3lzLWRldGFpbCI+5q2j5Zyo6YeH6ZuG5pyN5Yqh5Zmo5YGl5bq3
54q25oCB77yI5q+PIDUg56eS5Yi35paw77yJ4oCmPC9kaXY+CiAgICAgICAgPC9hcnRpY2xlPgog
ICAgICA8L2Rpdj4KCiAgICAgIDwhLS0gQWRtaW4gRGVkaWNhdGVkIFpvbmUgLS0+CiAgICAgIDxz
ZWN0aW9uIGNsYXNzPSJhZG1pbi16b25lIiBpZD0iYWRtaW4tem9uZSIgYXJpYS1sYWJlbD0i566h
55CG5ZGY5LiT5bGeIj48L3NlY3Rpb24+CgogICAgICA8ZGl2IGNsYXNzPSJzZWMtaGVhZCI+CiAg
ICAgICAgPGRpdj4KICAgICAgICAgIDxoMiBpZD0idXNlcnMtdGl0bGUiPueUqOaIt+mdouadvzwv
aDI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+5oyJ6auY57qn5Zyo5YmN44CB5pmu6YCa
5Zyo5ZCO5o6S5bqP77yb6aKd5bqmIDAgR0Ig6KGo56S65LiN6ZmQ6YeP77yI5YWx5Lqr5pyN5Yqh
5Zmo5pyI5rWB6YeP77yJPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0i
c2VjLWFjdGlvbnMiPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2VnIiBpZD0icHJpby1maWx0ZXIi
IHJvbGU9Imdyb3VwIiBhcmlhLWxhYmVsPSLmjInkvJjlhYjnuqfnrZvpgInnlKjmiLciPgogICAg
ICAgICAgICA8YnV0dG9uIHR5cGU9ImJ1dHRvbiIgY2xhc3M9ImFjdGl2ZSIgZGF0YS1wcmlvPSJh
bGwiPuWFqOmDqDwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIHR5cGU9ImJ1dHRvbiIgZGF0
YS1wcmlvPSJ2aXAiPumrmOe6pyDimqE8L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBl
PSJidXR0b24iIGRhdGEtcHJpbz0ic3RhbmRhcmQiPuaZrumAmjwvYnV0dG9uPgogICAgICAgICAg
PC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzZWciIHJvbGU9Imdyb3VwIiBhcmlhLWxhYmVs
PSLnlKjmiLfliJfooajop4blm77liIfmjaIiPgogICAgICAgICAgICA8YnV0dG9uIHR5cGU9ImJ1
dHRvbiIgY2xhc3M9ImFjdGl2ZSIgaWQ9Im1vZGUtY2FyZCI+5Y2h54mH6KeG5Zu+PC9idXR0b24+
CiAgICAgICAgICAgIDxidXR0b24gdHlwZT0iYnV0dG9uIiBpZD0ibW9kZS10YWJsZSI+6KGo5qC8
6KeG5Zu+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBwcmltYXJ5IHNtIiB0eXBlPSJidXR0b24iIGlkPSJhZGQtdXNlci1idG4iPu+8iyDmlrDl
u7rnlKjmiLc8L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2
IGNsYXNzPSJ1c2VyLWNhcmRzIiBpZD0iY2FyZHMtYm94Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJl
bXB0eS1ib3giIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuato+WcqOivu+WPlueUqOaIt+aV
sOaNruKApjwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InRhYmxlLXdyYXAi
IGlkPSJ0YWJsZS1ib3giIHN0eWxlPSJkaXNwbGF5Om5vbmUiPgogICAgICAgIDx0YWJsZSBhcmlh
LWxhYmVsPSLnlKjmiLfmtYHph4/lkozpmZDpop0iPgogICAgICAgICAgPHRoZWFkPgogICAgICAg
ICAgICA8dHI+CiAgICAgICAgICAgICAgPHRoPueUqOaItzwvdGg+CiAgICAgICAgICAgICAgPHRo
PueKtuaAgTwvdGg+CiAgICAgICAgICAgICAgPHRoPuaOpeWFpeaWueW8jzwvdGg+CiAgICAgICAg
ICAgICAgPHRoPuWkh+azqC/liLDmnJ8v5qih5byPPC90aD4KICAgICAgICAgICAgICA8dGggdGl0
bGU9IuivpeeUqOaIt+S4iuS8oOS4juS4i+i9veWQiOiuoSI+5a6e5pe26YCf5bqmPC90aD4KICAg
ICAgICAgICAgICA8dGg+5LiK5LygIC8g5LiL6L29PC90aD4KICAgICAgICAgICAgICA8dGggdGl0
bGU9IuivpeeUqOaIt+acrOWRqOacn+S4iuS8oOS4juS4i+i9veS5i+WSjCI+5Liq5Lq65bey55So
PC90aD4KICAgICAgICAgICAgICA8dGg+5oC75rWB6YePPC90aD4KICAgICAgICAgICAgICA8dGgg
c3R5bGU9InRleHQtYWxpZ246cmlnaHQiPueuoeeQhjwvdGg+CiAgICAgICAgICAgIDwvdHI+CiAg
ICAgICAgICA8L3RoZWFkPgogICAgICAgICAgPHRib2R5IGlkPSJ0YWJsZS1ib2R5Ij4KICAgICAg
ICAgICAgPHRyPjx0ZCBjb2xzcGFuPSI5IiBzdHlsZT0idGV4dC1hbGlnbjpjZW50ZXI7Y29sb3I6
dmFyKC0tbXV0ZWQpO3BhZGRpbmc6NDBweCI+5q2j5Zyo6K+75Y+W55So5oi35pWw5o2u4oCmPC90
ZD48L3RyPgogICAgICAgICAgPC90Ym9keT4KICAgICAgICA8L3RhYmxlPgogICAgICA8L2Rpdj4K
ICAgIDwvc2VjdGlvbj4KCiAgICA8IS0tIFRBQiAyOiBESVJFQ1QgUlVMRVMgKExFRlQtUklHSFQg
U1BMSVQpIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0YWItcnVsZXMiPgogICAg
ICA8ZGl2IGNsYXNzPSJydWxlcy1oZWFkIj4KICAgICAgICA8ZGl2PgogICAgICAgICAgPGgyIHN0
eWxlPSJtYXJnaW46MDtmb250LXNpemU6MThweCI+6K665paH5bqT5LiO5qCh5Zut572R55u06L+e
6KeE5YiZPC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luLXRv
cDozcHgiPuinhOWImeebtOaOpeWGheiBlOi/m+eUqOaIt+iuoumYhemFjee9riDCtyDlrqLmiLfn
q6/oh6rliqjmiJbmiYvliqjmm7TmlrDorqLpmIXml7blkIzmraXnlJ/mlYjvvIzpm7bpop3lpJbo
va7or6LlvIDplIA8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IHN0eWxlPSJkaXNw
bGF5OmZsZXg7Z2FwOjhweDthbGlnbi1pdGVtczpjZW50ZXI7ZmxleC13cmFwOndyYXAiPgogICAg
ICAgICAgPGlucHV0IHR5cGU9ImZpbGUiIGlkPSJkci1maWxlLWlucHV0IiBhY2NlcHQ9Ii55YW1s
LC55bWwsLmNzdiwuanNvbiIgaGlkZGVuPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNt
IiB0eXBlPSJidXR0b24iIGlkPSJkci1pbXBvcnQtYnRuIj7lr7zlhaXop4TliJk8L2J1dHRvbj4K
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZHItZXhw
b3J0LWNzdi1idG4iPuWvvOWHuiBDU1Y8L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZHItZXhwb3J0LWpzb24tYnRuIj7lr7zlh7ogSlNP
TjwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9
InJ1bGVzLXNwbGl0Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1uYXYiIGlkPSJydWxlcy1u
YXYiPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJwYWRkaW5nOjEycHgiPuat
o+WcqOWKoOi9veebtOi/nuinhOWImeKApjwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxk
aXYgY2xhc3M9InJ1bGVzLWRldGFpbCIgaWQ9InJ1bGVzLWRldGFpbCI+CiAgICAgICAgICA8ZGl2
IGNsYXNzPSJ2LXN1YiI+6K+36YCJ5oup5bem5L6n5YiG57uE5p+l55yL5piO57uGPC9kaXY+CiAg
ICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDM6
IEJJTExJTkcgJiBTRVRUSU5HUyAtLT4KICAgIDxzZWN0aW9uIGNsYXNzPSJ2aWV3IiBpZD0idGFi
LXNldHRpbmdzIj4KICAgICAgPGRpdiBjbGFzcz0ic2V0dGluZ3Mtc3RhY2siPgogICAgICAgIDxm
b3JtIGNsYXNzPSJjYXJkLXBhbmVsIHNldHRpbmdzLWNhcmQiIGlkPSJzZXR0aW5ncy1mb3JtIj4K
ICAgICAgICAgIDxkaXYgY2xhc3M9InNldHRpbmdzLWhlYWQiPgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJzZXR0aW5ncy1oZWFkLXJvdyI+CiAgICAgICAgICAgICAgPGgyPui0puWNleWRqOacn+S4
jui2hemineetlueVpTwvaDI+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LXN1YiI+57uf5LiA5oyJ5YyX5Lqs5pe26Ze077yIVVRDKzjvvInmiafooYzvvJvkv67m
lLnotKbljZXml6XkuI3kvJrmuIXpm7blvZPliY3lkajmnJ/lt7LnlKjmtYHph488L2Rpdj4KICAg
ICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgICAg
PGxhYmVsIGZvcj0ic2V0LXF1b3RhLXRiIj7mnI3liqHlmajmnIjmtYHph4/kuIrpmZDvvIhUQu+8
iTwvbGFiZWw+CiAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJzZXQtcXVvdGEt
dGIiIHR5cGU9Im51bWJlciIgbWluPSIwLjAxIiBzdGVwPSIwLjAxIiB2YWx1ZT0iNCIgaW5wdXRt
b2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5omA
5pyJ5LiN6ZmQ6aKd55So5oi35LiO566h55CG5ZGY5YWx5Lqr5q2k5pyI5rWB6YeP5rGg77yM5L+u
5pS55ZCO56uL5Y2z5pu05paw5o6n5Yi25Y+w5LiO6K6i6ZiF6L+b5bqm5p2h44CCPC9kaXY+CiAg
ICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICAg
IDxsYWJlbCBmb3I9InNldC1yZXNldC1kYXkiPuavj+aciOi0puWNlemHjee9ruaXpe+8iDHigJMz
Me+8jOWMl+S6rOaXtumXtCBVVEMrOO+8iTwvbGFiZWw+CiAgICAgICAgICAgIDxpbnB1dCBjbGFz
cz0iaW5wdXQiIGlkPSJzZXQtcmVzZXQtZGF5IiB0eXBlPSJudW1iZXIiIG1pbj0iMSIgbWF4PSIz
MSIgc3RlcD0iMSIgdmFsdWU9IjEiIGlucHV0bW9kZT0ibnVtZXJpYyIgcmVxdWlyZWQ+CiAgICAg
ICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPumBhyAyIOaciOaIluWwj+aciOiHquWKqOaMieW9k+ac
iOacgOWQjuS4gOWkqeWkhOeQhu+8m+S/ruaUuei0puWNleaXpeS4jeS8mua4hembtuW9k+WJjeWR
qOacn+W3sueUqOa1gemHj++8jOaWsOmHjee9ruaXpeS7juS4i+S4quWRqOacn+eUn+aViOOAgjwv
ZGl2PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBjbGFzcz0ic3dpdGNoLXJvdyI+
CiAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC1zaXplOjEz
cHg7Zm9udC13ZWlnaHQ6NjAwIj7otoXpop3oh6rliqjlgZznlKjmma7pgJrnlKjmiLc8L2Rpdj4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+5q+PIDMwIOenkuajgOafpeS4gOasoe+8
m+W8gOWQr+WQjuaZrumAmueUqOaIt+i2hemineiHquWKqOWBnOeUqO+8jOS4i+S4qui0puWNleaX
peiHquWKqOaBouWkje+8iOeuoeeQhuWRmOS4jeWPl+W9seWTje+8iTwvZGl2PgogICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoIiB0eXBlPSJidXR0b24i
IGlkPSJzZXQtYXV0by1kaXNhYmxlIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iZmFsc2Ui
IGFyaWEtbGFiZWw9Iui2hemineiHquWKqOWBnOeUqOaZrumAmueUqOaItyI+PC9idXR0b24+CiAg
ICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJzZXR0aW5ncy1mb290IGJldHdl
ZW4iPgogICAgICAgICAgICA8c3BhbiBjbGFzcz0idi1zdWIiIGlkPSJzZXR0aW5ncy1jeWNsZS1u
b3RlIj7lvZPliY3otKbljZXlkajmnJ/vvJrigJQ8L3NwYW4+CiAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJzZXR0aW5ncy1zdWJtaXQiPuS/
neWtmOiuvue9rjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9mb3JtPgoKICAg
ICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCBzZXR0aW5ncy1jYXJkIiBpZD0ibmlnaHQtZnJl
ZS1mb3JtIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNldHRpbmdzLWhlYWQiPgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzZXR0aW5ncy1oZWFkLXJvdyI+CiAgICAgICAgICAgICAgPGgyPuWknOmX
tOagoeWbree9keWFjei0ueaXtuauteebtOi/njwvaDI+CiAgICAgICAgICAgICAgPHNwYW4gY2xh
c3M9ImJhZGdlIiBpZD0ibmlnaHQtZnJlZS1iYWRnZSI+5bey5YWz6ZetPC9zcGFuPgogICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuWvueaJgOacieOAjOag
oeWbreWFjea1geOAjeiuoumYhee7n+S4gOeUn+aViO+8iOWMl+S6rOaXtumXtFVUQys477yJ77yb
44CM56eR5a2m5LiK572R44CN55So5oi35YWo5aSp5Zu95YaF55u06L+e5LiN5Y+X5b2x5ZONPC9k
aXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJzd2l0Y2gtcm93Ij4K
ICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJmb250LXNpemU6MTNw
eDtmb250LXdlaWdodDo2MDAiPuWQr+eUqOWknOmXtOWFjei0ueaXtuauteiHquWKqOebtOi/nuS4
juWklue9keWPjOagiOaLqeS8mDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3Vi
Ij7lhY3otLnml7bmrrXlhoXlm73lhoXnvZHnq5nkuI5RUS/lvq7kv6Hoh6rliqjotbDmnKzlnLBE
SVJFQ1Tnm7Tov57vvIzlpJbnvZHoh6rliqjmlL7lvIBJUHY0K0lQdjboioLngrnmtYvpgJ/mi6nk
vJg8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InN3
aXRjaCIgdHlwZT0iYnV0dG9uIiBpZD0ic2V0LW5pZ2h0LWVuYWJsZWQiIHJvbGU9InN3aXRjaCIg
YXJpYS1jaGVja2VkPSJmYWxzZSIgYXJpYS1sYWJlbD0i5ZCv55So5aSc6Ze05YWN6LS55pe25q61
6Ieq5Yqo55u06L+e5LiO5aSW572R5Y+M5qCI5oup5LyYIj48L2J1dHRvbj4KICAgICAgICAgIDwv
ZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgICAgPGxhYmVsPuag
oeWbree9keWFjei0ueaXtumXtOaute+8iDI05bCP5pe25Yi2IEhIOk1N77yM5pSv5oyB6Leo5Y2I
5aSc77yM5YyX5Lqs5pe26Ze0VVRDKzjvvIk8L2xhYmVsPgogICAgICAgICAgICA8ZGl2IGNsYXNz
PSJzcGVlZC1ncmlkIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAg
ICAgICAgICAgICAgPHNwYW4+5byA5aeL5pe26Ze0PC9zcGFuPgogICAgICAgICAgICAgICAgPGlu
cHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1uaWdodC1zdGFydCIgdHlwZT0idGV4dCIgbWF4bGVu
Z3RoPSI1IiB2YWx1ZT0iMDA6MDAiIHBsYWNlaG9sZGVyPSIwMDowMCIgaW5wdXRtb2RlPSJudW1l
cmljIiBhdXRvY29tcGxldGU9Im9mZiIgcmVxdWlyZWQ+CiAgICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtc3ViIj4KICAgICAgICAgICAgICAgIDxzcGFu
Pue7k+adn+aXtumXtDwvc3Bhbj4KICAgICAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQi
IGlkPSJzZXQtbmlnaHQtZW5kIiB0eXBlPSJ0ZXh0IiBtYXhsZW5ndGg9IjUiIHZhbHVlPSIwNTow
MCIgcGxhY2Vob2xkZXI9IjA1OjAwIiBpbnB1dG1vZGU9Im51bWVyaWMiIGF1dG9jb21wbGV0ZT0i
b2ZmIiByZXF1aXJlZD4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InByZXNldC1yb3ciIGlkPSJuaWdodC1wcmVzZXRzIj4KICAg
ICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRh
LW5pZ2h0LXN0YXJ0PSIwMDowMCIgZGF0YS1uaWdodC1lbmQ9IjA1OjAwIj4wMDowMOKAkzA1OjAw
77yI6buY6K6k77yJPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0
LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1uaWdodC1zdGFydD0iMjM6MzAiIGRhdGEtbmlnaHQt
ZW5kPSIwNTozMCI+MjM6MzDigJMwNTozMDwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtbmlnaHQtc3RhcnQ9IjIzOjAw
IiBkYXRhLW5pZ2h0LWVuZD0iMDY6MDAiPjIzOjAw4oCTMDY6MDA8L2J1dHRvbj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIiBp
ZD0ibmlnaHQtZnJlZS1oZWxwIj7pmLLorqHotLnlronlhajnvJPlhrLvvJrlrqLmiLfnq6/mr482
MOenkuiHquWKqOWQjOatpe+8jOacjeWKoeerr+WunumZheS6jjAwOjAx5byA5ZCv55u06L+e44CB
MDQ6NTfmj5DliY0z5YiG6ZKf5YiH5Zue57qvSVB2NuWFjea1ge+8jOmYsuatojA1OjAw6K6h6LS5
5oGi5aSN5ZCO5YG36LeR5qCh5Zut572R5rWB6YeP44CC6aaW5qyh5Y2H57qn5ZCO6K+36K6p5bey
5a+85YWl5pen6K6i6ZiF55qE5a6i5oi356uv54K55LiA5qyh44CM5Yi35paw6K6i6ZiF44CN77yI
5q2k5ZCO5q+P5aSp5Yiw54K56Ieq5Yqo5YiH5o2i77yJ77yb5YiH5Zue5pe2Q2xhc2jkuI3kvJrk
uLvliqjmlq3lvIDlt7Llu7rnq4vnmoTmjIHnu63ov57mjqXvvIzor7fli7/ot6gwNTowMOaMguWN
lei/nuaOpeebtOi/nuWkp+aWh+S7tuS4i+i9veOAgjwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xh
c3M9InNldHRpbmdzLWZvb3QiPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFy
eSIgdHlwZT0ic3VibWl0IiBpZD0ibmlnaHQtc3VibWl0Ij7kv53lrZjlpJzpl7Tnm7Tov57orr7n
va48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgIDwvZm9ybT4KCiAgICAgICAgPGZv
cm0gY2xhc3M9ImNhcmQtcGFuZWwgc2V0dGluZ3MtY2FyZCIgaWQ9InFvcy1mb3JtIj4KICAgICAg
ICAgIDxkaXYgY2xhc3M9InNldHRpbmdzLWhlYWQiPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJz
ZXR0aW5ncy1oZWFkLXJvdyI+CiAgICAgICAgICAgICAgPGgyPlFvUyDmtYHph4/liIbnuqfkv53p
mpw8L2gyPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSIgaWQ9InFvcy10Yy1iYWRn
ZSI+5qOA5rWL5LitPC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0idi1zdWIiPuWfuuS6jiBMaW51eCBIVEIgKyBwcmlvICsgZnFfY29kZWzvvIzlr7kgSHlz
dGVyaWEyIOS4jiBUVUlDIOWPjOWNj+iurue7n+S4gOiwg+W6pjwvZGl2PgogICAgICAgICAgPC9k
aXY+CgogICAgICAgICAgPGRpdiBjbGFzcz0ic3dpdGNoLXJvdyI+CiAgICAgICAgICAgIDxkaXY+
CiAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NjAw
Ij7lkK/nlKjkuInnuqcgUW9TIOa1gemHj+WIhue6pzwvZGl2PgogICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9InYtc3ViIj7lvIDlkK/lkI7mi6XloLXml7bkuKXmoLzmjIkg566h55CG5ZGYICZndDsg
6auY57qnICZndDsg5pmu6YCaIOS8mOWFiOWPkeWMhe+8m+WFs+mXreWImeS7heS/neeVmeWNleeU
qOaIt+mZkOmAnzwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0ic3dpdGNoIG9uIiB0eXBlPSJidXR0b24iIGlkPSJzZXQtcW9zLWVuYWJsZWQiIHJvbGU9
InN3aXRjaCIgYXJpYS1jaGVja2VkPSJ0cnVlIiBhcmlhLWxhYmVsPSLlkK/nlKjkuInnuqcgUW9T
IOa1gemHj+WIhue6pyI+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2
IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICAgIDxsYWJlbCBmb3I9InNldC1xb3MtbWJwcyI+5pyN
5Yqh5Zmo5Ye656uZ5oC75bim5a695Z+65YeG77yITWJwc++8jDEw4oCTMTAwMDDvvIk8L2xhYmVs
PgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0ic2V0LXFvcy1tYnBzIiB0eXBl
PSJudW1iZXIiIG1pbj0iMTAiIG1heD0iMTAwMDAiIHN0ZXA9IjEiIHZhbHVlPSI1MDAiIGlucHV0
bW9kZT0ibnVtZXJpYyIgcmVxdWlyZWQ+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InByZXNldC1y
b3ciIGlkPSJxb3MtcHJlc2V0cyI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0
LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iMjAwIj4yMDBNPC9idXR0b24+CiAg
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0
YS1xb3MtbWJwcz0iMzAwIj4zMDBNPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iNTAwIj41MDBNPC9i
dXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1
dHRvbiIgZGF0YS1xb3MtbWJwcz0iMTAwMCI+MTAwME08L2J1dHRvbj4KICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAg
ICAgICAgIDxsYWJlbD7mtYHph4/liIbphY3mnYPph43mjKHkvY3vvIjpq5jls7Dlubblj5Hkv53l
upXmr5TkvovvvIk8L2xhYmVsPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJxb3MtcHJvZi1ncmlk
IiBpZD0icW9zLXByb2ZpbGVzIiByb2xlPSJncm91cCIgYXJpYS1sYWJlbD0i6YCJ5oup5rWB6YeP
5YiG6YWN5oyh5L2NIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJxb3MtcHJvZi1idG4g
YWN0aXZlIiB0eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9ImJhbGFuY2VkIj48c3Ryb25n
PuWdh+ihoTwvc3Ryb25nPjxzcGFuPjQ1IC8gMzUgLyAyMCU8L3NwYW4+PC9idXR0b24+CiAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icW9zLXByb2YtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
cW9zLXByb2ZpbGU9ImFkbWluX2ZpcnN0Ij48c3Ryb25nPueuoeeQhuWRmOS8mOWFiDwvc3Ryb25n
PjxzcGFuPjYwIC8gMjUgLyAxNSU8L3NwYW4+PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRv
biBjbGFzcz0icW9zLXByb2YtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9ImR1
YWxfaGlnaCI+PHN0cm9uZz7pq5jkvJjlj4zkv508L3N0cm9uZz48c3Bhbj40MCAvIDQ1IC8gMTUl
PC9zcGFuPjwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InFvcy1wcm9mLWJ0
biIgdHlwZT0iYnV0dG9uIiBkYXRhLXFvcy1wcm9maWxlPSJmYWlyIj48c3Ryb25nPuWkmuS6uuW5
s+WIhjwvc3Ryb25nPjxzcGFuPjM0IC8gMzMgLyAzMyU8L3NwYW4+PC9idXR0b24+CiAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxh
eTpncmlkO2dhcDo4cHgiPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJxb3MtYmFyIiBhcmlhLWxh
YmVsPSLkuInnuqcgUW9TIOS/neW6leW4puWuveadg+mHjSI+CiAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0icW9zLXNlZyBhZG1pbiIgaWQ9InFvcy1zZWctYWRtaW4iIHN0eWxlPSJ3aWR0aDo0NSUi
PjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InFvcy1zZWcgdmlwIiBpZD0icW9zLXNl
Zy12aXAiIHN0eWxlPSJ3aWR0aDozNSUiPjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InFvcy1zZWcgc3RkIiBpZD0icW9zLXNlZy1zdGQiIHN0eWxlPSJ3aWR0aDoyMCUiPjwvZGl2Pgog
ICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0icW9zLWxlZ2VuZCI+CiAg
ICAgICAgICAgICAgPHNwYW4+PGkgY2xhc3M9InFvcy1kb3QgYWRtaW4iPjwvaT48c3BhbiBpZD0i
cW9zLWxibC1hZG1pbiI+566h55CG5ZGYIDQ1JSAocHJpbyAwKTwvc3Bhbj48L3NwYW4+CiAgICAg
ICAgICAgICAgPHNwYW4+PGkgY2xhc3M9InFvcy1kb3QgdmlwIj48L2k+PHNwYW4gaWQ9InFvcy1s
YmwtdmlwIj7pq5jnuqcgMzUlIChwcmlvIDEpPC9zcGFuPjwvc3Bhbj4KICAgICAgICAgICAgICA8
c3Bhbj48aSBjbGFzcz0icW9zLWRvdCBzdGQiPjwvaT48c3BhbiBpZD0icW9zLWxibC1zdGQiPuaZ
rumAmiAyMCUgKHByaW8gMik8L3NwYW4+PC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5pyq5Y2V54us6ZmQ6YCf55qE5omA5pyJ55So5oi377yI
566h55CG5ZGYIC8g6auY57qnIC8g5pmu6YCa77yJ5Zyo56m66Zey5pe25q615Z2H5Y+v5peg6ZmQ
5Yi26LeR5ruh5oC75bim5a6977yb5pma6auY5bOw5bm25Y+R5pe25oyJIOeuoeeQhuWRmCAmZ3Q7
IOmrmOe6pyAmZ3Q7IOaZrumAmiDkuKXmoLzkvJjlhYjlj5HljIXvvJvljZXni6zorr7nva7kuobk
uKrkurrnvZHpgJ/kuIrpmZDnmoTnlKjmiLflhajlpKnlgJnkuI3otoXov4for6XkuIrpmZDjgII8
L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9InNldHRpbmdzLWZv
b3QiPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIgdHlwZT0ic3VibWl0
IiBpZD0icW9zLXN1Ym1pdCI+5L+d5a2YIFFvUyDorr7nva48L2J1dHRvbj4KICAgICAgICAgIDwv
ZGl2PgogICAgICAgIDwvZm9ybT4KICAgICAgPC9kaXY+CiAgICA8L3NlY3Rpb24+CiAgPC9kaXY+
CgogIDwhLS0gUmlnaHQgU2xpZGUtb3ZlciBNYW5hZ2UgRHJhd2VyIC0tPgogIDxkaXYgY2xhc3M9
ImRyYXdlci1tYXNrIiBpZD0iZHJhd2VyLW1hc2siPjwvZGl2PgogIDxhc2lkZSBjbGFzcz0iZHJh
d2VyIiBpZD0iZHJhd2VyIiBhcmlhLWxhYmVsPSLnrqHnkIbnlKjmiLciIGFyaWEtaGlkZGVuPSJ0
cnVlIj4KICAgIDxkaXYgY2xhc3M9ImRyYXdlci1oZWFkIj4KICAgICAgPGRpdiBzdHlsZT0ibWlu
LXdpZHRoOjAiPgogICAgICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxN3B4O3dvcmQtYnJl
YWs6YnJlYWstYWxsIiBpZD0iZC1uYW1lIj7igJQ8L3N0cm9uZz4KICAgICAgICA8ZGl2IGNsYXNz
PSJ2LXN1YiIgaWQ9ImQtcm9sZSI+4oCUPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8YnV0dG9u
IGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtY2xvc2UiPuWFs+mXrTwvYnV0dG9u
PgogICAgPC9kaXY+CgogICAgPGZvcm0gY2xhc3M9ImRyYXdlci1mb3JtIiBpZD0iZHJhd2VyLWZv
cm0iPgogICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1ub3RpY2UiIGlkPSJkLWFkbWluLW5vdGljZSIg
c3R5bGU9ImRpc3BsYXk6bm9uZSI+CiAgICAgICAg8J+RkSDnrqHnkIblkZjkuqvmnInmnIDpq5jn
vZHnu5zkvJjlhYjnuqfvvIhwcmlvIDDvvInvvIzkuI3lj5fnvZHpgJ/kuIrpmZDjgIFJUCDliIbp
hY3jgIHphY3pop3kuI7liLDmnJ/pmZDliLbjgIIKICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNs
YXNzPSJmb3JtLXNlY3Rpb24iIGlkPSJkLXNlYy1iYXNpYyI+CiAgICAgICAgPGRpdiBjbGFzcz0i
Zm9ybS1zZWN0aW9uLXRpdGxlIj7ln7rnoYDkv6Hmga88L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNz
PSJmaWVsZCI+CiAgICAgICAgICA8bGFiZWwgZm9yPSJkLW5vdGUiPuWkh+azqDwvbGFiZWw+CiAg
ICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1ub3RlIiBtYXhsZW5ndGg9IjY0IiBw
bGFjZWhvbGRlcj0i5L6L5aaC77ya6IiN5Y+L5bCP5p2OIj4KICAgICAgICAgIDx1bCBjbGFzcz0i
aGVscC1saXN0Ij4KICAgICAgICAgICAgPGxpPuacgOWkmjY05a2X77yM5bGV56S65Zyo55So5oi3
5Y2h54mH6aG26YOoPC9saT4KICAgICAgICAgIDwvdWw+CiAgICAgICAgPC9kaXY+CgogICAgICAg
IDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9ImQtbW9kZSI+6K6i6ZiF
5qih5byPPC9sYWJlbD4KICAgICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0iZC1tb2Rl
Ij4KICAgICAgICAgICAgPG9wdGlvbiB2YWx1ZT0iY2FtcHVzIj7moKHlm63lhY3mtYE8L29wdGlv
bj4KICAgICAgICAgICAgPG9wdGlvbiB2YWx1ZT0ibm9ybWFsIj7np5HlrabkuIrnvZE8L29wdGlv
bj4KICAgICAgICAgIDwvc2VsZWN0PgogICAgICAgICAgPHVsIGNsYXNzPSJoZWxwLWxpc3QiPgog
ICAgICAgICAgICA8bGk+5qCh5Zut5YWN5rWB77ya5LyY5YWISVB2NuWFjea1geiKgueCue+8jOWG
hee9rlFRL+W+ruS/oeWIhua1gTwvbGk+CiAgICAgICAgICAgIDxsaT7np5HlrabkuIrnvZHvvJrl
hajoioLngrnmtYvpgJ/mi6nkvJjvvIzlm73lhoXnm7Tov57jgIHlm73lpJbku6PnkIY8L2xpPgog
ICAgICAgICAgICA8bGk+5Lik6ICF5YWx55So5ZCM5LiA6K6i6ZiF6ZO+5o6l77yM5YiH5o2i5ZCO
5Yi35paw6K6i6ZiF5Y2z55Sf5pWIPC9saT4KICAgICAgICAgIDwvdWw+CiAgICAgICAgPC9kaXY+
CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZm9ybS1zZWN0aW9uIiBpZD0iZC1zZWMt
cXVvdGEiPgogICAgICAgIDxkaXYgY2xhc3M9ImZvcm0tc2VjdGlvbi10aXRsZSI+6YWN6aKd566h
55CGPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLXF1b3RhLWZpZWxkIj4K
ICAgICAgICAgIDxsYWJlbCBmb3I9ImQtcXVvdGEiPua1gemHj+mZkOminTwvbGFiZWw+CiAgICAg
ICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49
IjAiIHN0ZXA9IjAuMSIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICAgIDx1
bCBjbGFzcz0iaGVscC1saXN0Ij4KICAgICAgICAgICAgPGxpPuWNleS9jUdC77yM5aGrMOihqOek
uuS4jemZkOmHjzwvbGk+CiAgICAgICAgICAgIDxsaT7kv67mlLnpop3luqbkuI3muIXpm7blt7Ln
lKjmtYHph4/vvIzosIPpq5jlkI7oh6rliqjmgaLlpI3otoXpop3lgZznlKg8L2xpPgogICAgICAg
ICAgPC91bD4KICAgICAgICA8L2Rpdj4KCiAgICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJk
LWV4cC1maWVsZCI+CiAgICAgICAgICA8bGFiZWwgZm9yPSJkLWV4cCI+5Yiw5pyf5pel5pyfPC9s
YWJlbD4KICAgICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAgICAgIDxpbnB1
dCBjbGFzcz0iaW5wdXQgZGF0ZS10cmlnZ2VyIiBpZD0iZC1leHAiIHR5cGU9InRleHQiIHJlYWRv
bmx5IHBsYWNlaG9sZGVyPSLmsLjkuI3ov4fmnJ/vvIzngrnlh7vpgInmi6nml6XmnJ8iIGF1dG9j
b21wbGV0ZT0ib2ZmIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJi
dXR0b24iIGlkPSJkLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgIDx1bCBjbGFzcz0iaGVscC1saXN0Ij4KICAgICAgICAgICAgPGxpPuaMieWMl+S6
rOaXtumXtFVUQys46K6h566X5LiU5ZCr5b2T5aSp77yM55WZ56m65Li65rC45LiN6L+H5pyfPC9s
aT4KICAgICAgICAgICAgPGxpPuW7tumVv+aXpeacn+WQju+8jOWboOWIsOacn+WBnOeUqOeahOi0
puWPt+WwhuiHquWKqOaBouWkjTwvbGk+CiAgICAgICAgICA8L3VsPgogICAgICAgIDwvZGl2Pgog
ICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZvcm0tc2VjdGlvbiIgaWQ9ImQtc2VjLW5l
dHdvcmsiPgogICAgICAgIDxkaXYgY2xhc3M9ImZvcm0tc2VjdGlvbi10aXRsZSI+572R57uc562W
55WlPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLXByaW9yaXR5LWZpZWxk
Ij4KICAgICAgICAgIDxsYWJlbCBmb3I9ImQtcHJpb3JpdHkiPua1gemHj+S8mOWFiOe6pzwvbGFi
ZWw+CiAgICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImQtcHJpb3JpdHkiPgogICAg
ICAgICAgICA8b3B0aW9uIHZhbHVlPSJzdGFuZGFyZCI+5pmu6YCaPC9vcHRpb24+CiAgICAgICAg
ICAgIDxvcHRpb24gdmFsdWU9InZpcCI+6auY57qnIOKaoTwvb3B0aW9uPgogICAgICAgICAgPC9z
ZWxlY3Q+CiAgICAgICAgICA8dWwgY2xhc3M9ImhlbHAtbGlzdCI+CiAgICAgICAgICAgIDxsaT7m
ma7pgJrvvJrmmZrpq5jls7Dmi6XloLXml7bmjInmnYPph43orqnot688L2xpPgogICAgICAgICAg
ICA8bGk+6auY57qn77ya5pma6auY5bOw5oul5aC15pe25LyY5YWI5L+d6Zqc5Y+R5YyFPC9saT4K
ICAgICAgICAgICAgPGxpPumXsuaXtuS4pOiAheWdh+aXoOadg+mHjemZkOWItu+8jOWdh+WPr+i3
kea7oeWPr+eUqOW4puWuvTwvbGk+CiAgICAgICAgICA8L3VsPgogICAgICAgIDwvZGl2PgoKICAg
ICAgICA8ZGl2IGNsYXNzPSJmaWVsZCIgaWQ9ImQtc3BlZWQtZmllbGQiPgogICAgICAgICAgPGxh
YmVsPue9kemAn+S4iumZkDwvbGFiZWw+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1ncmlk
Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtc3ViIj4KICAgICAgICAgICAgICA8c3Bh
bj7kuIvovb3kuIrpmZA8L3NwYW4+CiAgICAgICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIg
aWQ9ImQtZG93bi1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgbWF4PSIxMDAwMDAiIHN0ZXA9
IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMiIHBsYWNlaG9sZGVyPSJNYnBzIj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1YiI+CiAgICAg
ICAgICAgICAgPHNwYW4+5LiK5Lyg5LiK6ZmQPC9zcGFuPgogICAgICAgICAgICAgIDxpbnB1dCBj
bGFzcz0iaW5wdXQiIGlkPSJkLXVwLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIwIiBtYXg9IjEw
MDAwMCIgc3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyIgcGxhY2Vob2xkZXI9
Ik1icHMiPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRp
diBjbGFzcz0icHJlc2V0LXJvdyIgZGF0YS1zcGVlZC10YXJnZXQ9ImQiPgogICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjAiIGRh
dGEtdXA9IjAiPuS4jemZkOmAnzwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJw
cmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjUwIiBkYXRhLXVwPSIyMCI+NTBN
IC8gMjBNPC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0
eXBlPSJidXR0b24iIGRhdGEtZG93bj0iMTAwIiBkYXRhLXVwPSI1MCI+MTAwTSAvIDUwTTwvYnV0
dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9u
IiBkYXRhLWRvd249IjIwMCIgZGF0YS11cD0iMTAwIj4yMDBNIC8gMTAwTTwvYnV0dG9uPgogICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRv
d249IjUwMCIgZGF0YS11cD0iMjAwIj41MDBNIC8gMjAwTTwvYnV0dG9uPgogICAgICAgICAgPC9k
aXY+CiAgICAgICAgICA8dWwgY2xhc3M9ImhlbHAtbGlzdCI+CiAgICAgICAgICAgIDxsaT7ljZXk
vY1NYnBz77yM5aGrMOihqOekuuS4jemZkOmAnzwvbGk+CiAgICAgICAgICAgIDxsaSBpZD0iZC1z
cGVlZC1oZWxwIj5IeXN0ZXJpYTLkuIrkuIvooYzljp/nlJ/noazpmZDpgJ/vvIxUVUlD5LiL6L29
55SxTGludXggdGPpmZDpgJ88L2xpPgogICAgICAgICAgPC91bD4KICAgICAgICA8L2Rpdj4KCiAg
ICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLWlwLWZpZWxkIj4KICAgICAgICAgIDxsYWJl
bD7liIbphY1JUDwvbGFiZWw+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJpcC1waWNrLWxpc3QiIGlk
PSJkLWlwLWxpc3QiPjwvZGl2PgogICAgICAgICAgPHVsIGNsYXNzPSJoZWxwLWxpc3QiPgogICAg
ICAgICAgICA8bGk+5pSv5oyB5aSa6YCJ77yM5YWo5LiN6YCJ6buY6K6k5LiL5Y+R5YWo6YOo5Y+v
55SoSVA8L2xpPgogICAgICAgICAgICA8bGk+5Yu+6YCJ5ZCO5LuF5LiL5Y+R5omA6YCJ6IqC54K5
77yM5bm257uR5a6a54us56uL5Ye656uZ5Zyw5Z2APC9saT4KICAgICAgICAgIDwvdWw+CiAgICAg
ICAgPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnki
IHR5cGU9InN1Ym1pdCIgaWQ9ImQtc2F2ZSI+5L+d5a2Y6LWE5paZ5L+u5pS5PC9idXR0b24+CiAg
ICA8L2Zvcm0+CgogICAgPGRpdiBjbGFzcz0iZGFuZ2VyLXpvbmUiIGlkPSJkLWRhbmdlci16b25l
Ij4KICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXdlaWdodDo2MDA7Y29sb3I6
dmFyKC0tdGV4dCkiPui0puWPt+S4juWHreivgeaTjeS9nDwvZGl2PgogICAgICA8ZGl2IGNsYXNz
PSJoZWxwIiBzdHlsZT0ibWFyZ2luLXRvcDotNHB4Ij7ph43nva7lkI7ml6forqLpmIXpk77mjqXk
uI7ml6foioLngrnlr4bnoIHlkIzml7bkvZzlup/vvIzlpJbkurrlsIbnq4vliLvmlq3nvZHjgII8
L2Rpdj4KICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLXJl
c2V0LWJ0biI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9idXR0b24+CiAgICAgIDxkaXYgY2xhc3M9
ImRhbmdlci1yb3ciPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9u
IiBpZD0iZC10b2dnbGUtYnRuIj7lgZznlKjor6XnlKjmiLc8L2J1dHRvbj4KICAgICAgICA8YnV0
dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkLWRlbGV0ZS1idG4i
PuWIoOmZpOivpeeUqOaItzwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwvYXNp
ZGU+CgogIDwhLS0gQ3JlYXRlIFVzZXIgRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImNyZWF0ZS1k
aWFsb2ciPgogICAgPGZvcm0gY2xhc3M9ImRpYWxvZy1ib2R5IiBpZD0iY3JlYXRlLWZvcm0iPgog
ICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5paw5bu655So5oi3PC9oMj4KICAgICAgPHAg
Y2xhc3M9ImRpYWxvZy1jb3B5Ij7liJvlu7rmiJDlip/lkI7oh6rliqjnlJ/miJDni6znq4vorqLp
mIXlnLDlnYDjgIFIeXN0ZXJpYTLkuI5UVUlD56uv5Y+j44CCPC9wPgoKICAgICAgPGRpdiBjbGFz
cz0iZm9ybS1zZWN0aW9uIj4KICAgICAgICA8ZGl2IGNsYXNzPSJmb3JtLXNlY3Rpb24tdGl0bGUi
PuWfuuehgOS/oeaBrzwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAg
IDxsYWJlbCBmb3I9ImMtdXNlcm5hbWUiPueUqOaIt+WQjTwvbGFiZWw+CiAgICAgICAgICA8aW5w
dXQgY2xhc3M9ImlucHV0IiBpZD0iYy11c2VybmFtZSIgbWF4bGVuZ3RoPSIzMiIgcGF0dGVybj0i
W0EtWmEtejAtOV9cLV17MSwzMn0iIGF1dG9jb21wbGV0ZT0ib2ZmIiBwbGFjZWhvbGRlcj0i5L6L
5aaCIGFsaWNlIiByZXF1aXJlZD4KICAgICAgICAgIDx1bCBjbGFzcz0iaGVscC1saXN0Ij4KICAg
ICAgICAgICAgPGxpPuaUr+aMgeWtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+S4jui/nuWtl+es
pu+8jOmVv+W6pjHigJMzMuS9jTwvbGk+CiAgICAgICAgICA8L3VsPgogICAgICAgIDwvZGl2Pgog
ICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9ImMtbm90ZSI+
5aSH5rOoPC9sYWJlbD4KICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLW5vdGUi
IG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAg
ICAgICAgPHVsIGNsYXNzPSJoZWxwLWxpc3QiPgogICAgICAgICAgICA8bGk+6YCJ5aGr77yM5pyA
5aSaNjTlrZfvvIzlsZXnpLrlnKjnlKjmiLfljaHniYfpobbpg6g8L2xpPgogICAgICAgICAgPC91
bD4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICA8
bGFiZWwgZm9yPSJjLW1vZGUiPuiuoumYheaooeW8jzwvbGFiZWw+CiAgICAgICAgICA8c2VsZWN0
IGNsYXNzPSJpbnB1dCIgaWQ9ImMtbW9kZSI+CiAgICAgICAgICAgIDxvcHRpb24gdmFsdWU9ImNh
bXB1cyI+5qCh5Zut5YWN5rWBPC9vcHRpb24+CiAgICAgICAgICAgIDxvcHRpb24gdmFsdWU9Im5v
cm1hbCI+56eR5a2m5LiK572RPC9vcHRpb24+CiAgICAgICAgICA8L3NlbGVjdD4KICAgICAgICAg
IDx1bCBjbGFzcz0iaGVscC1saXN0Ij4KICAgICAgICAgICAgPGxpPuagoeWbreWFjea1ge+8muS8
mOWFiElQdjblhY3mtYHoioLngrnvvIzlhoXnva5RUS/lvq7kv6HliIbmtYE8L2xpPgogICAgICAg
ICAgICA8bGk+56eR5a2m5LiK572R77ya5YWo6IqC54K55rWL6YCf5oup5LyY77yM5Zu95YaF55u0
6L+e44CB5Zu95aSW5Luj55CGPC9saT4KICAgICAgICAgICAgPGxpPuS4pOiAheWFseeUqOWQjOS4
gOiuoumYhemTvuaOpe+8jOWIh+aNouWQjuWIt+aWsOiuoumYheWNs+eUn+aViDwvbGk+CiAgICAg
ICAgICA8L3VsPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9
ImZvcm0tc2VjdGlvbiI+CiAgICAgICAgPGRpdiBjbGFzcz0iZm9ybS1zZWN0aW9uLXRpdGxlIj7p
hY3pop3nrqHnkIY8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICA8
bGFiZWwgZm9yPSJjLXF1b3RhIj7mtYHph4/pmZDpop08L2xhYmVsPgogICAgICAgICAgPGlucHV0
IGNsYXNzPSJpbnB1dCIgaWQ9ImMtcXVvdGEiIHR5cGU9Im51bWJlciIgbWluPSIwIiBzdGVwPSIw
LjEiIHZhbHVlPSIxMDAiIGlucHV0bW9kZT0iZGVjaW1hbCIgcmVxdWlyZWQ+CiAgICAgICAgICA8
dWwgY2xhc3M9ImhlbHAtbGlzdCI+CiAgICAgICAgICAgIDxsaT7ljZXkvY1HQu+8jOWhqzDooajn
pLrkuI3pmZDph488L2xpPgogICAgICAgICAgPC91bD4KICAgICAgICA8L2Rpdj4KICAgICAgICA8
ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICA8bGFiZWwgZm9yPSJjLWV4cCI+5Yiw5pyf5pel
5pyfPC9sYWJlbD4KICAgICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAgICAg
IDxpbnB1dCBjbGFzcz0iaW5wdXQgZGF0ZS10cmlnZ2VyIiBpZD0iYy1leHAiIHR5cGU9InRleHQi
IHJlYWRvbmx5IHBsYWNlaG9sZGVyPSLmsLjkuI3ov4fmnJ/vvIzngrnlh7vpgInmi6nml6XmnJ8i
IGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0
eXBlPSJidXR0b24iIGlkPSJjLWV4cC1jbGVhciI+5riF6ZmkPC9idXR0b24+CiAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgIDx1bCBjbGFzcz0iaGVscC1saXN0Ij4KICAgICAgICAgICAgPGxpPumA
ieWhq++8jOaMieWMl+S6rOaXtumXtFVUQys46K6h566X5LiU5ZCr5b2T5aSp77yM55WZ56m65Li6
5rC45LiN6L+H5pyfPC9saT4KICAgICAgICAgIDwvdWw+CiAgICAgICAgPC9kaXY+CiAgICAgIDwv
ZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZm9ybS1zZWN0aW9uIj4KICAgICAgICA8ZGl2IGNsYXNz
PSJmb3JtLXNlY3Rpb24tdGl0bGUiPue9kee7nOetlueVpTwvZGl2PgogICAgICAgIDxkaXYgY2xh
c3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbCBmb3I9ImMtcHJpb3JpdHkiPua1gemHj+S8mOWF
iOe6pzwvbGFiZWw+CiAgICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtcHJpb3Jp
dHkiPgogICAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJzdGFuZGFyZCI+5pmu6YCaPC9vcHRpb24+
CiAgICAgICAgICAgIDxvcHRpb24gdmFsdWU9InZpcCI+6auY57qnIOKaoTwvb3B0aW9uPgogICAg
ICAgICAgPC9zZWxlY3Q+CiAgICAgICAgICA8dWwgY2xhc3M9ImhlbHAtbGlzdCI+CiAgICAgICAg
ICAgIDxsaT7mma7pgJrvvJrmmZrpq5jls7Dmi6XloLXml7bmjInmnYPph43orqnot688L2xpPgog
ICAgICAgICAgICA8bGk+6auY57qn77ya5pma6auY5bOw5oul5aC15pe25LyY5YWI5L+d6Zqc5Y+R
5YyFPC9saT4KICAgICAgICAgICAgPGxpPumXsuaXtuS4pOiAheWdh+aXoOadg+mHjemZkOWItu+8
jOWdh+WPr+i3kea7oeWPr+eUqOW4puWuvTwvbGk+CiAgICAgICAgICA8L3VsPgogICAgICAgIDwv
ZGl2PgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJlbD7nvZHpgJ/k
uIrpmZA8L2xhYmVsPgogICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtZ3JpZCI+CiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1YiI+CiAgICAgICAgICAgICAgPHNwYW4+5LiL6L295LiK
6ZmQPC9zcGFuPgogICAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLWRvd24t
bWJwcyIgdHlwZT0ibnVtYmVyIiBtaW49IjAiIG1heD0iMTAwMDAwIiBzdGVwPSIxIiB2YWx1ZT0i
MCIgaW5wdXRtb2RlPSJudW1lcmljIiBwbGFjZWhvbGRlcj0iTWJwcyI+CiAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAgICAgICAgICAgIDxz
cGFuPuS4iuS8oOS4iumZkDwvc3Bhbj4KICAgICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0
IiBpZD0iYy11cC1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgbWF4PSIxMDAwMDAiIHN0ZXA9
IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMiIHBsYWNlaG9sZGVyPSJNYnBzIj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InBy
ZXNldC1yb3ciIGRhdGEtc3BlZWQtdGFyZ2V0PSJjIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIwIiBkYXRhLXVwPSIwIj7k
uI3pmZDpgJ88L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAi
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MCIgZGF0YS11cD0iMjAiPjUwTSAvIDIwTTwvYnV0
dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9u
IiBkYXRhLWRvd249IjEwMCIgZGF0YS11cD0iNTAiPjEwME0gLyA1ME08L2J1dHRvbj4KICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3du
PSIyMDAiIGRhdGEtdXA9IjEwMCI+MjAwTSAvIDEwME08L2J1dHRvbj4KICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MDAiIGRh
dGEtdXA9IjIwMCI+NTAwTSAvIDIwME08L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPHVsIGNsYXNzPSJoZWxwLWxpc3QiPgogICAgICAgICAgICA8bGk+6YCJ5aGr77yM5Y2V5L2N
TWJwc++8jOWhqzDooajnpLrkuI3pmZDpgJ88L2xpPgogICAgICAgICAgPC91bD4KICAgICAgICA8
L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICA8bGFiZWw+5YiG6YWN
SVA8L2xhYmVsPgogICAgICAgICAgPGRpdiBjbGFzcz0iaXAtcGljay1saXN0IiBpZD0iYy1pcC1s
aXN0Ij48L2Rpdj4KICAgICAgICAgIDx1bCBjbGFzcz0iaGVscC1saXN0Ij4KICAgICAgICAgICAg
PGxpPumAieWhq+WkmumAie+8jOWFqOS4jemAiem7mOiupOS4i+WPkeWFqOmDqOWPr+eUqElQPC9s
aT4KICAgICAgICAgICAgPGxpPuWLvumAieWQjuS7heS4i+WPkeaJgOmAieiKgueCue+8jOW5tue7
keWumueLrOeri+WHuuermeWcsOWdgDwvbGk+CiAgICAgICAgICA8L3VsPgogICAgICAgIDwvZGl2
PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIj4KICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iY3JlYXRlLWRp
YWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnki
IHR5cGU9InN1Ym1pdCIgaWQ9ImMtc3VibWl0Ij7liJvlu7rnlKjmiLc8L2J1dHRvbj4KICAgICAg
PC9kaXY+CiAgICA8L2Zvcm0+CiAgPC9kaWFsb2c+CgogIDwhLS0gUmVzZXQgQ3JlZGVudGlhbHMg
Q29uZmlybWF0aW9uIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJyZXNldC1kaWFsb2ciPgogICAg
PGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+
6YeN572u6K6i6ZiF5LiO5a+G56CBPC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5IiBp
ZD0icmVzZXQtY29weSI+PC9wPgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9InJlc2V0
LWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIGRhbmdl
ciIgdHlwZT0iYnV0dG9uIiBpZD0icmVzZXQtY29uZmlybSI+56Gu6K6k6YeN572uPC9idXR0b24+
CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gUmVzZXQgQ3JlZGVu
dGlhbHMgUmVzdWx0IERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJyZXNldC1yZXN1bHQtZGlhbG9n
Ij4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFsb2ct
dGl0bGUiPuaWsOiuoumYheW3sueUn+aIkDwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29w
eSIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5Ij7ml6forqLpmIXlnLDlnYDkuI7oioLngrnlr4bnoIHl
t7Lnq4vljbPlpLHmlYjvvIzor7flsIbkuIvmlrnmlrDorqLpmIXlnLDlnYDlj5Hnu5nnlKjmiLfj
gII8L3A+CiAgICAgIDxkaXYgY2xhc3M9Im1vbm8tYm94IiBpZD0icmVzZXQtcmVzdWx0LXVybCI+
PC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIj4KICAgICAgICA8YnV0dG9u
IGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0icmVzZXQtcmVzdWx0LWRpYWxv
ZyI+5YWz6ZetPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5
cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5LWJ0biI+5aSN5Yi25paw6K6i6ZiFPC9i
dXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gRGVsZXRl
IENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iZGVsZXRlLWRpYWxvZyI+CiAg
ICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxl
Ij7liKDpmaTnlKjmiLc8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJkZWxl
dGUtY29weSI+PC9wPgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9ImRlbGV0ZS1kaWFs
b2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5
cGU9ImJ1dHRvbiIgaWQ9ImRlbGV0ZS1jb25maXJtIj7noa7orqTliKDpmaQ8L2J1dHRvbj4KICAg
ICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8L2RpYWxvZz4KCiAgPCEtLSBJbXBvcnQgRGlyZWN0IFJ1
bGVzIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJpbXBvcnQtZGlhbG9nIiBzdHlsZT0id2lkdGg6
bWluKDQ4MHB4LCBjYWxjKDEwMCUgLSAyOHB4KSkiPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJv
ZHkiPgogICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7anVzdGlmeS1jb250ZW50OnNwYWNl
LWJldHdlZW47YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo4cHgiPgogICAgICAgIDxoMiBjbGFzcz0i
ZGlhbG9nLXRpdGxlIiBpZD0iaW1wLXRpdGxlIj7lr7zlhaXnm7Tov57op4TliJnvvIjmlK/mjIHo
t6jliIbnu4TvvIk8L2gyPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBkYXRhLWNsb3NlPSJpbXBvcnQtZGlhbG9nIj7lhbPpl608L2J1dHRvbj4KICAgICAgPC9k
aXY+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9ImltcC1kZXNjIj7mlK/mjIHkuIDm
rKHlr7zlhaXlhajpg6ggNCDkuKrliIbnu4TvvIzoh6rliqjmj5Dlj5bmoLnln5/lkI3ljrvph43v
vJvliIbnu4TlkI3lj6/loavkuK3mlofmiJboi7HmlocgSUTvvIznnIHnlaXliIbnu4Tml7bpu5jo
rqTlvZLlhaXlvZPliY3liIbnu4TjgII8L3A+CiAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Z3Jp
ZDtnYXA6OHB4Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJpbXAtYm94Ij4KICAgICAgICAgIDxzdHJv
bmc+LmNzdu+8iOaOqOiNkCDCtyDot6jliIbnu4Tlhajph4/moLzlvI/vvIk8L3N0cm9uZz4KICAg
ICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPmdy
b3VwLGRvbWFpbixsYWJlbCxlbmFibGVkPGJyPuS4reaWh+iuuuaWh+W6kyxodHRwczovL3d3dy5j
bmtpLm5ldCzkuK3lm73nn6XnvZEsMTxicj5jdXN0b20sbGliLm5ldS5lZHUuY24s5Lic5YyX5aSn
5a2m5Zu+5Lmm6aaGLDE8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJp
bXAtYm94Ij4KICAgICAgICAgIDxzdHJvbmc+Lmpzb27vvIjmnKzmjqfliLblj7DjgIzlr7zlh7og
SlNPTuOAjeWFqOmHj+Wkh+S7ve+8iTwvc3Ryb25nPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0
ZS1kb21haW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+5YyF5ZCrIDQg5Liq5YiG57uE55qE6aKE
6K6+5byA5YWz54q25oCB5LiO5YWo6YOo5paw5aKe6KeE5YiZ77yM5Y+v55u05o6l5LiA6ZSu5Zue
5a+8PC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAg
ICAgICAgICA8c3Ryb25nPi55YW1sIC8gLnltbO+8iENsYXNoIOinhOWImeaWh+S7tu+8jOW9kuWF
peW9k+WJjeWIhue7hO+8iTwvc3Ryb25nPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21h
aW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+LSBET01BSU4tU1VGRklYLGNua2kubmV0PGJyPi0g
RE9NQUlOLGllZWV4cGxvcmUuaWVlZS5vcmc8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9k
aXY+CiAgICAgIDxsYWJlbCBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtn
YXA6OHB4O2ZvbnQtc2l6ZToxMnB4O2NvbG9yOnZhcigtLXRleHQpO2N1cnNvcjpwb2ludGVyO3Bh
ZGRpbmc6OHB4IDEwcHg7Ym9yZGVyLXJhZGl1czoxMHB4O2JhY2tncm91bmQ6dmFyKC0tc3VyZmFj
ZS0yKSI+CiAgICAgICAgPGlucHV0IHR5cGU9ImNoZWNrYm94IiBpZD0iaW1wLW92ZXJ3cml0ZSIg
c3R5bGU9IndpZHRoOjE1cHg7aGVpZ2h0OjE1cHg7bWFyZ2luOjA7YWNjZW50LWNvbG9yOnZhcigt
LWFjY2VudCkiPgogICAgICAgIDxzcGFuPjxzdHJvbmc+6KaG55uW546w5pyJ5paw5aKe6KeE5YiZ
77yI5pW05py66L+Y5Y6f77yJPC9zdHJvbmc+PHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0iZGlz
cGxheTpibG9jaztmb250LXNpemU6MTFweCI+5LiN5Yu+6YCJ5YiZ5aKe6YeP5ZCI5bm25bm25pu0
5paw5ZCM5Z+f5ZCN5p2h55uu77yb5Yu+6YCJ5bCG5riF56m65Y6f5pyJ5paw5aKe6KeE5YiZ5bm2
5oyJ5paH5Lu26L+Y5Y6fPC9zcGFuPjwvc3Bhbj4KICAgICAgPC9sYWJlbD4KICAgICAgPGRpdiBj
bGFzcz0iZGlhbG9nLWFjdGlvbnMiIHN0eWxlPSJqdXN0aWZ5LWNvbnRlbnQ6c3BhY2UtYmV0d2Vl
biI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJpbXAt
Y3N2LXRwbC1idG4iPuS4i+i9vSBDU1Yg5qih5p2/PC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImltcC1waWNrLWZpbGUtYnRu
Ij7pgInmi6nmlofku7blr7zlhaU8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8
L2RpYWxvZz4KCiAgPGRpdiBjbGFzcz0idG9hc3QiIGlkPSJ0b2FzdCIgYXJpYS1saXZlPSJwb2xp
dGUiPjwvZGl2PgoKICA8c2NyaXB0PgogICAgKCgpID0+IHsKICAgICAgJ3VzZSBzdHJpY3QnOwoK
ICAgICAgY29uc3QgJCA9IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNlbGVjdG9yKHNlbCk7CiAgICAg
IGNvbnN0ICQkID0gc2VsID0+IGRvY3VtZW50LnF1ZXJ5U2VsZWN0b3JBbGwoc2VsKTsKCiAgICAg
IGNvbnN0IGFkbWluWm9uZSA9ICQoJyNhZG1pbi16b25lJyk7CiAgICAgIGNvbnN0IGNhcmRzQm94
ID0gJCgnI2NhcmRzLWJveCcpOwogICAgICBjb25zdCB0YWJsZUJveCA9ICQoJyN0YWJsZS1ib3gn
KTsKICAgICAgY29uc3QgdGFibGVCb2R5ID0gJCgnI3RhYmxlLWJvZHknKTsKICAgICAgY29uc3Qg
ZHJhd2VyTWFzayA9ICQoJyNkcmF3ZXItbWFzaycpOwogICAgICBjb25zdCBkcmF3ZXIgPSAkKCcj
ZHJhd2VyJyk7CiAgICAgIGNvbnN0IGNyZWF0ZURpYWxvZyA9ICQoJyNjcmVhdGUtZGlhbG9nJyk7
CiAgICAgIGNvbnN0IHJlc2V0RGlhbG9nID0gJCgnI3Jlc2V0LWRpYWxvZycpOwogICAgICBjb25z
dCByZXNldFJlc3VsdERpYWxvZyA9ICQoJyNyZXNldC1yZXN1bHQtZGlhbG9nJyk7CiAgICAgIGNv
bnN0IGRlbGV0ZURpYWxvZyA9ICQoJyNkZWxldGUtZGlhbG9nJyk7CiAgICAgIGNvbnN0IGltcG9y
dERpYWxvZyA9ICQoJyNpbXBvcnQtZGlhbG9nJyk7CiAgICAgIGNvbnN0IHJ1bGVzTmF2ID0gJCgn
I3J1bGVzLW5hdicpOwogICAgICBjb25zdCBydWxlc0RldGFpbCA9ICQoJyNydWxlcy1kZXRhaWwn
KTsKCiAgICAgIGNvbnN0IFFPU19QUk9GSUxFUyA9IHsKICAgICAgICBiYWxhbmNlZDogeyBsYWJl
bDogJ+Wdh+ihoScsIGFkbWluOiA0NSwgdmlwOiAzNSwgc3RhbmRhcmQ6IDIwIH0sCiAgICAgICAg
YWRtaW5fZmlyc3Q6IHsgbGFiZWw6ICfnrqHnkIblkZjkvJjlhYgnLCBhZG1pbjogNjAsIHZpcDog
MjUsIHN0YW5kYXJkOiAxNSB9LAogICAgICAgIGR1YWxfaGlnaDogeyBsYWJlbDogJ+mrmOS8mOWP
jOS/nScsIGFkbWluOiA0MCwgdmlwOiA0NSwgc3RhbmRhcmQ6IDE1IH0sCiAgICAgICAgZmFpcjog
eyBsYWJlbDogJ+WkmuS6uuW5s+WIhicsIGFkbWluOiAzNCwgdmlwOiAzMywgc3RhbmRhcmQ6IDMz
IH0KICAgICAgfTsKCiAgICAgIGNvbnN0IHN0YXRlID0gewogICAgICAgIHVzZXJzOiBbXSwKICAg
ICAgICBhdmFpbGFibGVJcHM6IFtdLAogICAgICAgIHRjU3VwcG9ydGVkOiBmYWxzZSwKICAgICAg
ICB0b2RheUNuOiAnJywKICAgICAgICBhY3RpdmVUYWI6ICdtYWluJywKICAgICAgICB2aWV3TW9k
ZTogJ2NhcmQnLAogICAgICAgIHByaW9yaXR5RmlsdGVyOiAnYWxsJywKICAgICAgICBkcmF3ZXJV
c2VyOiBudWxsLAogICAgICAgIHJlc2V0UmVzdWx0VXJsOiAnJywKICAgICAgICBidXN5OiBmYWxz
ZSwKICAgICAgICBsb2FkaW5nOiBmYWxzZSwKICAgICAgICBzeXNMb2FkaW5nOiBmYWxzZSwKICAg
ICAgICBzaWduYXR1cmU6ICcnLAogICAgICAgIHVzZXJzRGlyZWN0U2lnOiAnJywKICAgICAgICBz
ZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwKICAgICAgICBzZXR0aW5nc0RpcnR5OiBmYWxzZSwKICAg
ICAgICBhdXRvRGlzYWJsZTogZmFsc2UsCiAgICAgICAgcW9zRW5hYmxlZDogdHJ1ZSwKICAgICAg
ICBxb3NUb3RhbE1icHM6IDUwMCwKICAgICAgICBxb3NQcm9maWxlOiAnYmFsYW5jZWQnLAogICAg
ICAgIHFvc1dlaWdodHM6IHsgYWRtaW46IDQ1LCB2aXA6IDM1LCBzdGFuZGFyZDogMjAgfSwKICAg
ICAgICBxb3NEaXJ0eTogZmFsc2UsCiAgICAgICAgbmlnaHRGcmVlRW5hYmxlZDogZmFsc2UsCiAg
ICAgICAgbmlnaHRGcmVlU3RhcnQ6ICcwMDowMCcsCiAgICAgICAgbmlnaHRGcmVlRW5kOiAnMDU6
MDAnLAogICAgICAgIG5pZ2h0RnJlZUVmZmVjdGl2ZVN0YXJ0OiAnMDA6MDEnLAogICAgICAgIG5p
Z2h0RnJlZUVmZmVjdGl2ZUVuZDogJzA0OjU3JywKICAgICAgICBuaWdodEZyZWVBY3RpdmVOb3c6
IGZhbHNlLAogICAgICAgIG5pZ2h0RnJlZURpcnR5OiBmYWxzZSwKICAgICAgICB3YXZlOiBBcnJh
eSg2MCkuZmlsbCgwKSwKICAgICAgICBoaXN0VXNlcjogJycsCiAgICAgICAgaGlzdFVzZXJTaWc6
ICcnLAogICAgICAgIGhpc3RMb2FkaW5nOiBmYWxzZSwKICAgICAgICBoaXN0U2VyaWVzOiBbXSwK
ICAgICAgICBkckxvYWRlZDogZmFsc2UsCiAgICAgICAgZHJMb2FkaW5nOiBmYWxzZSwKICAgICAg
ICBkclNhdmluZzogZmFsc2UsCiAgICAgICAgZHJDaGVja2luZzogZmFsc2UsCiAgICAgICAgZHJD
aGVja3M6IHt9LAogICAgICAgIGRyQWN0aXZlQ2F0OiAnY25fcGFwZXJzJywKICAgICAgICBkckRh
dGE6IHsKICAgICAgICAgIHByZXNldHM6IHt9LAogICAgICAgICAgZW5hYmxlZF9ncm91cHM6IFsn
Y3VzdG9tJ10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBbXSwKICAgICAgICAgIGN1c3Rv
bV9lbnRyaWVzOiBbXSwKICAgICAgICAgIGFsbF9ncm91cHM6IFsnY25fcGFwZXJzJywgJ2VuX3Bh
cGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbScsICdkaXJlY3RfaXBzJ10KICAgICAgICB9
CiAgICAgIH07CgogICAgICBsZXQgdG9hc3RUaW1lciA9IG51bGw7CgogICAgICAvKiBUaGVtZSBw
ZXJzaXN0ZW5jZSAqLwogICAgICBmdW5jdGlvbiBhcHBseVRoZW1lKHRoZW1lKSB7CiAgICAgICAg
Y29uc3QgaXNEYXJrID0gdGhlbWUgPT09ICdkYXJrJzsKICAgICAgICBpZiAoaXNEYXJrKSBkb2N1
bWVudC5kb2N1bWVudEVsZW1lbnQuc2V0QXR0cmlidXRlKCdkYXRhLXRoZW1lJywgJ2RhcmsnKTsK
ICAgICAgICBlbHNlIGRvY3VtZW50LmRvY3VtZW50RWxlbWVudC5yZW1vdmVBdHRyaWJ1dGUoJ2Rh
dGEtdGhlbWUnKTsKICAgICAgICAkKCcjdGhlbWUtYnRuJykudGV4dENvbnRlbnQgPSBpc0Rhcmsg
PyAn5rWF6ImyJyA6ICfmt7HoibInOwogICAgICAgIHRyeSB7IGxvY2FsU3RvcmFnZS5zZXRJdGVt
KCdzYl9hZG1pbl90aGVtZScsIGlzRGFyayA/ICdkYXJrJyA6ICdsaWdodCcpOyB9IGNhdGNoIChf
KSB7fQogICAgICB9CiAgICAgIHRyeSB7CiAgICAgICAgYXBwbHlUaGVtZShsb2NhbFN0b3JhZ2Uu
Z2V0SXRlbSgnc2JfYWRtaW5fdGhlbWUnKSA9PT0gJ2RhcmsnID8gJ2RhcmsnIDogJ2xpZ2h0Jyk7
CiAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICBhcHBseVRoZW1lKCdsaWdodCcpOwogICAgICB9
CiAgICAgICQoJyN0aGVtZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsK
ICAgICAgICBjb25zdCBpc0RhcmsgPSBkb2N1bWVudC5kb2N1bWVudEVsZW1lbnQuZ2V0QXR0cmli
dXRlKCdkYXRhLXRoZW1lJykgPT09ICdkYXJrJzsKICAgICAgICBhcHBseVRoZW1lKGlzRGFyayA/
ICdsaWdodCcgOiAnZGFyaycpOwogICAgICB9KTsKICAgICAgJCgnI2xvZ291dC1idG4nKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAgICB0cnkgewogICAgICAg
ICAgYXdhaXQgcmVxdWVzdCgnL2xvZ291dCcsIHsgbWV0aG9kOiAnUE9TVCcsIGJvZHk6ICd7fScg
fSk7CiAgICAgICAgICB0b2FzdCgn5bey6YCA5Ye65b2T5YmN5rWP6KeI5Zmo5Lya6K+dJyk7CiAg
ICAgICAgICBzZXRUaW1lb3V0KCgpID0+IGxvY2F0aW9uLnJlbG9hZCgpLCA0MDApOwogICAgICAg
IH0gY2F0Y2ggKGVycikgewogICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAg
ICAgIH0KICAgICAgfSk7CgogICAgICAvKiBUYWIgbmF2aWdhdGlvbiAqLwogICAgICBmdW5jdGlv
biBzd2l0Y2hUYWIodGFiSWQpIHsKICAgICAgICBzdGF0ZS5hY3RpdmVUYWIgPSB0YWJJZDsKICAg
ICAgICAkJCgnLnBpbGwtdGFiJykuZm9yRWFjaChidG4gPT4gYnRuLmNsYXNzTGlzdC50b2dnbGUo
J2FjdGl2ZScsIGJ0bi5kYXRhc2V0LnRhYiA9PT0gdGFiSWQpKTsKICAgICAgICAkJCgnLnZpZXcn
KS5mb3JFYWNoKHZpZXcgPT4gdmlldy5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCB2aWV3Lmlk
ID09PSBgdGFiLSR7dGFiSWR9YCkpOwogICAgICAgIGlmICh0YWJJZCA9PT0gJ3J1bGVzJykgewog
ICAgICAgICAgaWYgKCFzdGF0ZS5kckxvYWRlZCkgbG9hZERpcmVjdFJ1bGVzKCk7CiAgICAgICAg
ICBlbHNlIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9CiAgICAgICQkKCcu
cGlsbC10YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAo
KSA9PiBzd2l0Y2hUYWIoYnRuLmRhdGFzZXQudGFiKSkpOwogICAgICAkKCcjZ290by1zZXR0aW5n
cy1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHN3aXRjaFRhYignc2V0dGlu
Z3MnKSk7CgogICAgICAvKiBIZWxwZXJzICovCiAgICAgIGNvbnN0IGVzY2FwZUh0bWwgPSB2YWwg
PT4gU3RyaW5nKHZhbCA/PyAnJykucmVwbGFjZSgvWyY8PiInXS9nLCBjaCA9PiAoCiAgICAgICAg
eyAnJic6ICcmYW1wOycsICc8JzogJyZsdDsnLCAnPic6ICcmZ3Q7JywgJyInOiAnJnF1b3Q7Jywg
IiciOiAnJiMzOTsnIH1bY2hdCiAgICAgICkpOwoKICAgICAgZnVuY3Rpb24gZm9ybWF0Qnl0ZXMo
dmFsKSB7CiAgICAgICAgY29uc3QgYnl0ZXMgPSBOdW1iZXIodmFsIHx8IDApOwogICAgICAgIGNv
bnN0IHVuaXRzID0gWydCJywgJ0tCJywgJ01CJywgJ0dCJywgJ1RCJ107CiAgICAgICAgaWYgKCFO
dW1iZXIuaXNGaW5pdGUoYnl0ZXMpIHx8IGJ5dGVzIDw9IDApIHJldHVybiAnMCBCJzsKICAgICAg
ICBjb25zdCBpZHggPSBNYXRoLm1pbihNYXRoLmZsb29yKE1hdGgubG9nKGJ5dGVzKSAvIE1hdGgu
bG9nKDEwMjQpKSwgdW5pdHMubGVuZ3RoIC0gMSk7CiAgICAgICAgcmV0dXJuIGAkeyhieXRlcyAv
ICgxMDI0ICoqIGlkeCkpLnRvRml4ZWQoaWR4IDwgMyA/IDEgOiAyKX0gJHt1bml0c1tpZHhdfWA7
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGZvcm1hdFNwZWVkKHZhbCkgewogICAgICAgIGlmICh2
YWwgPT09IG51bGwgfHwgdmFsID09PSB1bmRlZmluZWQpIHJldHVybiAn4oCUJzsKICAgICAgICBj
b25zdCBicHMgPSBOdW1iZXIodmFsKTsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShicHMp
IHx8IGJwcyA8IDApIHJldHVybiAn4oCUJzsKICAgICAgICBpZiAoYnBzIDwgMTAyNCkgcmV0dXJu
IGAke01hdGgucm91bmQoYnBzKX0gQi9zYDsKICAgICAgICByZXR1cm4gYCR7Zm9ybWF0Qnl0ZXMo
YnBzKX0vc2A7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldFRvZGF5Q24oKSB7CiAgICAgICAg
aWYgKHN0YXRlLnRvZGF5Q24gJiYgL15cZHs0fS1cZHsyfS1cZHsyfSQvLnRlc3Qoc3RhdGUudG9k
YXlDbikpIHJldHVybiBzdGF0ZS50b2RheUNuOwogICAgICAgIHJldHVybiBuZXcgRGF0ZShEYXRl
Lm5vdygpICsgOCAqIDM2MDAgKiAxMDAwKS50b0lTT1N0cmluZygpLnNsaWNlKDAsIDEwKTsKICAg
ICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRVdGMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9
IC9eKFxkezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYg
KCFtKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gRGF0ZS5VVEMoTnVtYmVyKG1bMV0pLCBO
dW1iZXIobVsyXSkgLSAxLCBOdW1iZXIobVszXSkpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBl
eHBpcnlCYWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1c2VyLmlzX2FkbWluIHx8ICF1c2Vy
LmV4cGlyZXNfYXQpIHJldHVybiAnJzsKICAgICAgICBjb25zdCBleHBNcyA9IHBhcnNlWW1kVXRj
KHVzZXIuZXhwaXJlc19hdCk7CiAgICAgICAgY29uc3QgdG9kYXlNcyA9IHBhcnNlWW1kVXRjKGdl
dFRvZGF5Q24oKSk7CiAgICAgICAgaWYgKGV4cE1zID09PSBudWxsIHx8IHRvZGF5TXMgPT09IG51
bGwpIHsKICAgICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIj7liLDmnJ8gJHtlc2Nh
cGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgICAgfQogICAgICAgIGNvbnN0
IGRheXMgPSBNYXRoLnJvdW5kKChleHBNcyAtIHRvZGF5TXMpIC8gODY0MDAwMDApOwogICAgICAg
IGlmIChkYXlzIDwgMCkgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UgZGFuZ2VyIj7lt7Lov4fm
nJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgICAgaWYgKGRh
eXMgPT09IDApIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIHdhcm4iPuS7iuaXpeWIsOacnyAk
e2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICBpZiAoZGF5cyA8
PSA3KSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3YXJuIj4ke2VzY2FwZUh0bWwodXNlci5l
eHBpcmVzX2F0KX0gwrcg5YmpJHtkYXlzfeWkqTwvc3Bhbj5gOwogICAgICAgIHJldHVybiBgPHNw
YW4gY2xhc3M9ImJhZGdlIj7liLDmnJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9z
cGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN0YXR1c0JhZGdlSHRtbCh1c2VyKSB7CiAg
ICAgICAgaWYgKHVzZXIuZW5hYmxlZCkgcmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UgZ29vZCI+
5ZCv55So5LitPC9zcGFuPic7CiAgICAgICAgY29uc3QgcmVhc29uTWFwID0geyBtYW51YWw6ICfm
iYvliqjlgZznlKgnLCBxdW90YTogJ+i2hemineWBnOeUqCcsIGV4cGlyZWQ6ICfliLDmnJ/lgZzn
lKgnIH07CiAgICAgICAgY29uc3QgbGFiZWwgPSByZWFzb25NYXBbdXNlci5kaXNhYmxlZF9yZWFz
b25dIHx8ICflt7LlgZznlKgnOwogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIGRh
bmdlciI+JHtsYWJlbH08L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gbW9kZUJhZGdl
SHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnKSByZXR1
cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBtb2RlLW5vcm1hbCI+56eR5a2m5LiK572RPC9zcGFuPic7
CiAgICAgICAgcmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UgbW9kZS1jYW1wdXMiPuagoeWbreWF
jea1gTwvc3Bhbj4nOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwcmlvcml0eUJhZGdlSHRtbCh1
c2VyKSB7CiAgICAgICAgaWYgKHVzZXIucHJpb3JpdHkgPT09ICd2aXAnKSB7CiAgICAgICAgICBy
ZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBwcmlvLXZpcCIgdGl0bGU9IumrmOe6p+S8mOWFiOe6
p++8iHByaW8gMe+8iSI+4pqhPC9zcGFuPic7CiAgICAgICAgfQogICAgICAgIHJldHVybiAnJzsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gc3BlZWRCYWRnZUh0bWwodXNlcikgewogICAgICAgIGNv
bnN0IGRvd24gPSBOdW1iZXIodXNlci5kb3duX21icHMgfHwgMCk7CiAgICAgICAgY29uc3QgdXAg
PSBOdW1iZXIodXNlci51cF9tYnBzIHx8IDApOwogICAgICAgIGlmIChkb3duIDw9IDAgJiYgdXAg
PD0gMCkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IHBhcnRzID0gW107CiAgICAgICAgaWYgKGRv
d24gPiAwKSBwYXJ0cy5wdXNoKGDihpMke2Rvd259TWApOwogICAgICAgIGlmICh1cCA+IDApIHBh
cnRzLnB1c2goYOKGkSR7dXB9TWApOwogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdl
IHdhcm4iIHRpdGxlPSLnvZHpgJ/kuIrpmZDvvIhNYnBz77yJIj4ke3BhcnRzLmpvaW4oJyAnKX08
L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gaXBCYWRnZUh0bWwodXNlcikgewogICAg
ICAgIGNvbnN0IGlwcyA9IEFycmF5LmlzQXJyYXkodXNlci5hc3NpZ25lZF9pcHMpID8gdXNlci5h
c3NpZ25lZF9pcHMgOiBbXTsKICAgICAgICBpZiAoIWlwcy5sZW5ndGgpIHJldHVybiAnJzsKICAg
ICAgICBjb25zdCB0aXRsZSA9IGVzY2FwZUh0bWwoYOW3sue7keWumiBJUO+8miR7aXBzLmpvaW4o
JywgJyl9YCk7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UgYWNjZW50IiB0aXRs
ZT0iJHt0aXRsZX0iPklQ5YiG6YWNw5cke2lwcy5sZW5ndGh9PC9zcGFuPmA7CiAgICAgIH0KCiAg
ICAgIGZ1bmN0aW9uIHJlbmRlcklwUGlja2VyKGNvbnRhaW5lciwgc2VsZWN0ZWRJcHMpIHsKICAg
ICAgICBpZiAoIWNvbnRhaW5lcikgcmV0dXJuOwogICAgICAgIGNvbnN0IHNlbGVjdGVkU2V0ID0g
bmV3IFNldChBcnJheS5pc0FycmF5KHNlbGVjdGVkSXBzKSA/IHNlbGVjdGVkSXBzIDogW10pOwog
ICAgICAgIGNvbnN0IGxpc3QgPSBbXTsKICAgICAgICBjb25zdCBzZWVuID0gbmV3IFNldCgpOwog
ICAgICAgIChzdGF0ZS5hdmFpbGFibGVJcHMgfHwgW10pLmZvckVhY2goaXRlbSA9PiB7CiAgICAg
ICAgICBpZiAoaXRlbSAmJiBpdGVtLmlwICYmICFzZWVuLmhhcyhpdGVtLmlwKSkgewogICAgICAg
ICAgICBzZWVuLmFkZChpdGVtLmlwKTsKICAgICAgICAgICAgbGlzdC5wdXNoKHsgaXA6IGl0ZW0u
aXAsIGZhbWlseTogaXRlbS5mYW1pbHkgPT09ICdpcHY2JyA/ICdpcHY2JyA6ICdpcHY0JyB9KTsK
ICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgICBzZWxlY3RlZFNldC5mb3JFYWNoKGlwID0+
IHsKICAgICAgICAgIGlmICghc2Vlbi5oYXMoaXApKSB7CiAgICAgICAgICAgIHNlZW4uYWRkKGlw
KTsKICAgICAgICAgICAgbGlzdC5wdXNoKHsgaXAsIGZhbWlseTogaXAuaW5jbHVkZXMoJzonKSA/
ICdpcHY2JyA6ICdpcHY0JyB9KTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgICBpZiAo
IWxpc3QubGVuZ3RoKSB7CiAgICAgICAgICBjb250YWluZXIuaW5uZXJIVE1MID0gJzxkaXYgY2xh
c3M9ImlwLWVtcHR5Ij7mnKrmo4DmtYvliLDlj6/nlKjlhaznvZEgSVDvvIzlsIbkvb/nlKjpu5jo
rqTlhajpg6joioLngrk8L2Rpdj4nOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBjb250YWluZXIuaW5uZXJIVE1MID0gbGlzdC5tYXAoaXRlbSA9PiB7CiAgICAgICAgICBjb25z
dCBjaGVja2VkID0gc2VsZWN0ZWRTZXQuaGFzKGl0ZW0uaXApID8gJyBjaGVja2VkJyA6ICcnOwog
ICAgICAgICAgY29uc3QgZmFtQ2xhc3MgPSBpdGVtLmZhbWlseSA9PT0gJ2lwdjYnID8gJ2lwLWZh
bSB2NicgOiAnaXAtZmFtJzsKICAgICAgICAgIGNvbnN0IGZhbUxhYmVsID0gaXRlbS5mYW1pbHkg
PT09ICdpcHY2JyA/ICdJUHY2JyA6ICdJUHY0JzsKICAgICAgICAgIHJldHVybiBgPGxhYmVsIGNs
YXNzPSJpcC1waWNrLWl0ZW0iPjxpbnB1dCB0eXBlPSJjaGVja2JveCIgdmFsdWU9IiR7ZXNjYXBl
SHRtbChpdGVtLmlwKX0iJHtjaGVja2VkfT48c3BhbiBjbGFzcz0iJHtmYW1DbGFzc30iPiR7ZmFt
TGFiZWx9PC9zcGFuPjxzcGFuIGNsYXNzPSJpcC1hZGRyIj4ke2VzY2FwZUh0bWwoaXRlbS5pcCl9
PC9zcGFuPjwvbGFiZWw+YDsKICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgfQoKICAgICAgZnVu
Y3Rpb24gcmVhZElwUGlja2VyKGNvbnRhaW5lcikgewogICAgICAgIGlmICghY29udGFpbmVyKSBy
ZXR1cm4gW107CiAgICAgICAgcmV0dXJuIEFycmF5LmZyb20oY29udGFpbmVyLnF1ZXJ5U2VsZWN0
b3JBbGwoJ2lucHV0W3R5cGU9ImNoZWNrYm94Il06Y2hlY2tlZCcpKS5tYXAoZWwgPT4gZWwudmFs
dWUpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwb3J0c1RleHQodXNlcikgewogICAgICAgIGNv
bnN0IHBhcnRzID0gW2BIeTIgJHt1c2VyLmh5c3RlcmlhMl9wb3J0fWBdOwogICAgICAgIGlmICh1
c2VyLnR1aWNfcG9ydCkgcGFydHMucHVzaChgVFVJQyAke3VzZXIudHVpY19wb3J0fWApOwogICAg
ICAgIHJldHVybiBwYXJ0cy5qb2luKCcgwrcgJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHF1
b3RhUGFydHModXNlcikgewogICAgICAgIGNvbnN0IHRvdGFsID0gTnVtYmVyKHVzZXIuZGlzcGxh
eV90b3RhbF9ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCB1c2VkID0gTnVtYmVyKHVzZXIuZGlz
cGxheV91c2VkX2J5dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHBjdCA9IHRvdGFsID4gMCA/IE1h
dGgubWluKDEwMCwgKHVzZWQgLyB0b3RhbCkgKiAxMDApIDogMDsKICAgICAgICBjb25zdCBsZXZl
bCA9IHBjdCA+PSAxMDAgPyAnZGFuZ2VyJyA6IHBjdCA+PSA4MCA/ICd3YXJuJyA6ICcnOwogICAg
ICAgIHJldHVybiB7IHRvdGFsLCB1c2VkLCBwY3QsIGxldmVsIH07CiAgICAgIH0KCiAgICAgIGZ1
bmN0aW9uIHRvYXN0KG1zZywgaXNFcnJvciA9IGZhbHNlKSB7CiAgICAgICAgY29uc3QgZWwgPSAk
KCcjdG9hc3QnKTsKICAgICAgICBlbC50ZXh0Q29udGVudCA9IG1zZzsKICAgICAgICBlbC5jbGFz
c05hbWUgPSBgdG9hc3Qgc2hvdyR7aXNFcnJvciA/ICcgZXJyb3InIDogJyd9YDsKICAgICAgICBj
bGVhclRpbWVvdXQodG9hc3RUaW1lcik7CiAgICAgICAgdG9hc3RUaW1lciA9IHNldFRpbWVvdXQo
KCkgPT4geyBlbC5jbGFzc05hbWUgPSAndG9hc3QnOyB9LCAyODAwKTsKICAgICAgfQoKICAgICAg
ZnVuY3Rpb24gc2V0RXJyb3IobXNnID0gJycpIHsKICAgICAgICBjb25zdCBwYW5lbCA9ICQoJyNl
cnJvci1wYW5lbCcpOwogICAgICAgIGNvbnN0IGRvdCA9ICQoJyNjb25uLWRvdCcpOwogICAgICAg
IHBhbmVsLnRleHRDb250ZW50ID0gbXNnOwogICAgICAgIHBhbmVsLnN0eWxlLmRpc3BsYXkgPSBt
c2cgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgIGRvdC5jbGFzc0xpc3QudG9nZ2xlKCdlcnJv
cicsIEJvb2xlYW4obXNnKSk7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGNvcHlUZXh0
KHRleHQsIHN1Y2Nlc3NNc2cpIHsKICAgICAgICB0cnkgewogICAgICAgICAgaWYgKG5hdmlnYXRv
ci5jbGlwYm9hcmQgJiYgbmF2aWdhdG9yLmNsaXBib2FyZC53cml0ZVRleHQpIHsKICAgICAgICAg
ICAgYXdhaXQgbmF2aWdhdG9yLmNsaXBib2FyZC53cml0ZVRleHQodGV4dCk7CiAgICAgICAgICB9
IGVsc2UgewogICAgICAgICAgICB0aHJvdyBuZXcgRXJyb3IoJ2ZhbGxiYWNrJyk7CiAgICAgICAg
ICB9CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAg
ICByZXR1cm4gdHJ1ZTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICB0cnkgewogICAg
ICAgICAgICBjb25zdCBhcmVhID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgndGV4dGFyZWEnKTsK
ICAgICAgICAgICAgYXJlYS52YWx1ZSA9IHRleHQ7CiAgICAgICAgICAgIGFyZWEuc3R5bGUucG9z
aXRpb24gPSAnZml4ZWQnOwogICAgICAgICAgICBhcmVhLnN0eWxlLm9wYWNpdHkgPSAnMCc7CiAg
ICAgICAgICAgIGRvY3VtZW50LmJvZHkuYXBwZW5kQ2hpbGQoYXJlYSk7CiAgICAgICAgICAgIGFy
ZWEuc2VsZWN0KCk7CiAgICAgICAgICAgIGRvY3VtZW50LmV4ZWNDb21tYW5kKCdjb3B5Jyk7CiAg
ICAgICAgICAgIGFyZWEucmVtb3ZlKCk7CiAgICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2Fz
dChzdWNjZXNzTXNnKTsKICAgICAgICAgICAgcmV0dXJuIHRydWU7CiAgICAgICAgICB9IGNhdGNo
IChfXykgewogICAgICAgICAgICB0b2FzdCgn5aSN5Yi25aSx6LSl77yM6K+35omL5Yqo5aSN5Yi2
JywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybiBmYWxzZTsKICAgICAgICAgIH0KICAgICAgICB9
CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHJlcXVlc3QocGF0aCwgb3B0aW9ucyA9IHt9
KSB7CiAgICAgICAgY29uc3QgaGVhZGVycyA9IHsgQWNjZXB0OiAnYXBwbGljYXRpb24vanNvbics
IC4uLihvcHRpb25zLmhlYWRlcnMgfHwge30pIH07CiAgICAgICAgaWYgKG9wdGlvbnMubWV0aG9k
ICYmIG9wdGlvbnMubWV0aG9kICE9PSAnR0VUJykgewogICAgICAgICAgaGVhZGVyc1snWC1TQi1B
ZG1pbiddID0gJzEnOwogICAgICAgICAgaGVhZGVyc1snQ29udGVudC1UeXBlJ10gPSAnYXBwbGlj
YXRpb24vanNvbic7CiAgICAgICAgfQogICAgICAgIGNvbnN0IHJlc3AgPSBhd2FpdCBmZXRjaChg
L2FkbWluL2FwaSR7cGF0aH1gLCB7CiAgICAgICAgICBjYWNoZTogJ25vLXN0b3JlJywKICAgICAg
ICAgIGNyZWRlbnRpYWxzOiAnc2FtZS1vcmlnaW4nLAogICAgICAgICAgLi4ub3B0aW9ucywKICAg
ICAgICAgIGhlYWRlcnMKICAgICAgICB9KTsKICAgICAgICBsZXQgZGF0YSA9IHt9OwogICAgICAg
IHRyeSB7IGRhdGEgPSBhd2FpdCByZXNwLmpzb24oKTsgfSBjYXRjaCAoXykge30KICAgICAgICBp
ZiAoIXJlc3Aub2spIHRocm93IG5ldyBFcnJvcihkYXRhLmVycm9yIHx8IGDor7fmsYLlpLHotKXv
vIgke3Jlc3Auc3RhdHVzfe+8iWApOwogICAgICAgIHJldHVybiBkYXRhOwogICAgICB9CgogICAg
ICAvKiBSZW5kZXIgNjAtc2Vjb25kIFdhdmVmb3JtIFNWRyAqLwogICAgICBmdW5jdGlvbiBkcmF3
V2F2ZSgpIHsKICAgICAgICBjb25zdCBzdmcgPSAkKCcjbWluaS13YXZlJyk7CiAgICAgICAgY29u
c3QgdyA9IDQ4MCwgaCA9IDU4LCBwYWRUb3AgPSA2LCBwYWRCb3QgPSA0OwogICAgICAgIGNvbnN0
IHBlYWsgPSBNYXRoLm1heCgxMDI0LCAuLi5zdGF0ZS53YXZlKTsKICAgICAgICBjb25zdCBwdHMg
PSBzdGF0ZS53YXZlLm1hcCgodiwgaSkgPT4gewogICAgICAgICAgY29uc3QgeCA9IChpICogdyAv
IChzdGF0ZS53YXZlLmxlbmd0aCAtIDEpKS50b0ZpeGVkKDEpOwogICAgICAgICAgY29uc3QgeSA9
IChoIC0gcGFkQm90IC0gKE1hdGgubWF4KDAsIHYpIC8gcGVhaykgKiAoaCAtIHBhZFRvcCAtIHBh
ZEJvdCkpLnRvRml4ZWQoMSk7CiAgICAgICAgICByZXR1cm4gW3gsIHldOwogICAgICAgIH0pOwog
ICAgICAgIGNvbnN0IGQgPSBwdHMubWFwKChwLCBpKSA9PiBgJHtpID8gJ0wnIDogJ00nfSR7cFsw
XX0sJHtwWzFdfWApLmpvaW4oJyAnKTsKICAgICAgICBjb25zdCBhcmVhID0gYCR7ZH0gTCR7d30s
JHtofSBMMCwke2h9IFpgOwogICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgPHBhdGggZD0iJHthcmVh
fSIgZmlsbD0idmFyKC0tYWNjZW50KSIgb3BhY2l0eT0iMC4xMiIvPjxwYXRoIGQ9IiR7ZH0iIGZp
bGw9Im5vbmUiIHN0cm9rZT0idmFyKC0tYWNjZW50KSIgc3Ryb2tlLXdpZHRoPSIyIiBzdHJva2Ut
bGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiLz5gOwogICAgICAgIGNvbnN0
IG1heE9ic2VydmVkID0gTWF0aC5tYXgoLi4uc3RhdGUud2F2ZSk7CiAgICAgICAgJCgnI3dhdmUt
bWV0YScpLnRleHRDb250ZW50ID0gYOWFqOS9k+eUqOaIt+S4iuS8oOS4juS4i+i9veWQiOiuoSDC
tyA2MOenkuWzsOWAvCAke2Zvcm1hdFNwZWVkKG1heE9ic2VydmVkKX1gOwogICAgICB9CgogICAg
ICAvKiAzMC1kYXkgRGFpbHkgVHJhZmZpYyBIaXN0b3J5IFNWRyBCYXIgQ2hhcnQgKDYwcyBwb2xs
aW5nKSAqLwogICAgICBmdW5jdGlvbiBzeW5jSGlzdG9yeVVzZXJPcHRpb25zKCkgewogICAgICAg
IGNvbnN0IHNlbGVjdCA9ICQoJyNoaXN0LXVzZXItc2VsZWN0Jyk7CiAgICAgICAgY29uc3Qgc2ln
ID0gc3RhdGUudXNlcnMubWFwKHUgPT4gYCR7dS51c2VybmFtZX06JHt1Lm5vdGUgfHwgJyd9YCku
am9pbignfCcpOwogICAgICAgIGlmIChzaWcgPT09IHN0YXRlLmhpc3RVc2VyU2lnKSByZXR1cm47
CiAgICAgICAgc3RhdGUuaGlzdFVzZXJTaWcgPSBzaWc7CiAgICAgICAgY29uc3QgcHJldiA9IHN0
YXRlLmhpc3RVc2VyOwogICAgICAgIGNvbnN0IHN0aWxsRXhpc3RzID0gIXByZXYgfHwgc3RhdGUu
dXNlcnMuc29tZSh1ID0+IHUudXNlcm5hbWUgPT09IHByZXYpOwogICAgICAgIGNvbnN0IG5leHRW
YWwgPSBzdGlsbEV4aXN0cyA/IHByZXYgOiAnJzsKICAgICAgICBzZWxlY3QuaW5uZXJIVE1MID0g
JzxvcHRpb24gdmFsdWU9IiI+5YWo5pyN5oC76K6hPC9vcHRpb24+JyArIHN0YXRlLnVzZXJzLm1h
cCh1ID0+IHsKICAgICAgICAgIGNvbnN0IGxhYmVsID0gdS5ub3RlID8gYCR7dS51c2VybmFtZX3v
vIgke3Uubm90ZX3vvIlgIDogdS51c2VybmFtZTsKICAgICAgICAgIHJldHVybiBgPG9wdGlvbiB2
YWx1ZT0iJHtlc2NhcGVIdG1sKHUudXNlcm5hbWUpfSI+JHtlc2NhcGVIdG1sKGxhYmVsKX08L29w
dGlvbj5gOwogICAgICAgIH0pLmpvaW4oJycpOwogICAgICAgIHN0YXRlLmhpc3RVc2VyID0gbmV4
dFZhbDsKICAgICAgICBzZWxlY3QudmFsdWUgPSBuZXh0VmFsOwogICAgICAgIGlmICghc3RpbGxF
eGlzdHMpIGxvYWRIaXN0b3J5KCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlckhpc3Rv
cnlDaGFydChkYXRhKSB7CiAgICAgICAgY29uc3Qgc2VyaWVzID0gQXJyYXkuaXNBcnJheShkYXRh
LnNlcmllcykgPyBkYXRhLnNlcmllcyA6IFtdOwogICAgICAgIHN0YXRlLmhpc3RTZXJpZXMgPSBz
ZXJpZXM7CiAgICAgICAgJCgnI2hpc3QtdG90YWwtYmFkZ2UnKS50ZXh0Q29udGVudCA9IGDlkIjo
rqEgJHtmb3JtYXRCeXRlcyhkYXRhLnRvdGFsX3VzZWRfYnl0ZXMgfHwgMCl9YDsKICAgICAgICBj
b25zdCBzdmcgPSAkKCcjaGlzdC1zdmcnKTsKICAgICAgICBjb25zdCB0aXAgPSAkKCcjaGlzdC10
b29sdGlwJyk7CiAgICAgICAgdGlwLmNsYXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsKCiAgICAgICAg
Y29uc3QgdyA9IDQ4MCwgaCA9IDExMiwgcGFkTCA9IDQ2LCBwYWRSID0gNiwgcGFkVCA9IDEwLCBw
YWRCID0gMTg7CiAgICAgICAgY29uc3QgcGxvdFcgPSB3IC0gcGFkTCAtIHBhZFI7CiAgICAgICAg
Y29uc3QgcGxvdEggPSBoIC0gcGFkVCAtIHBhZEI7CiAgICAgICAgY29uc3QgYmFzZVkgPSBwYWRU
ICsgcGxvdEg7CgogICAgICAgIGlmICghc2VyaWVzLmxlbmd0aCkgewogICAgICAgICAgc3ZnLmlu
bmVySFRNTCA9IGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFzZVl9IiB4Mj0iJHt3IC0gcGFk
Un0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLXdpZHRoPSIxIi8+
CiAgICAgICAgICAgIDx0ZXh0IHg9IiR7cGFkTCArIHBsb3RXIC8gMn0iIHk9IiR7cGFkVCArIHBs
b3RIIC8gMn0iIHRleHQtYW5jaG9yPSJtaWRkbGUiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1z
aXplPSIxMSI+6L+RIDMwIOWkqeaaguaXoOa1gemHj+iusOW9lTwvdGV4dD5gOwogICAgICAgICAg
cmV0dXJuOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgbWF4VmFsID0gTWF0aC5tYXgoMCwgLi4u
c2VyaWVzLm1hcChkID0+IE51bWJlcihkLnVzZWRfYnl0ZXMgfHwgMCkpKTsKICAgICAgICBjb25z
dCBhbGxaZXJvID0gbWF4VmFsIDw9IDA7CiAgICAgICAgY29uc3QgbiA9IHNlcmllcy5sZW5ndGg7
CiAgICAgICAgY29uc3Qgc2xvdCA9IHBsb3RXIC8gbjsKICAgICAgICBjb25zdCBiYXJXID0gTWF0
aC5tYXgoNSwgTWF0aC5taW4oMTAsIHNsb3QgLSA0KSk7CgogICAgICAgIGNvbnN0IGd1aWRlcyA9
IFsKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7cGFkVH0iIHgyPSIke3cgLSBw
YWRSfSIgeTI9IiR7cGFkVH0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9
IjMgMyIgc3Ryb2tlLXdpZHRoPSIxIi8+YCwKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIg
eTE9IiR7cGFkVCArIHBsb3RIIC8gMn0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7cGFkVCArIHBs
b3RIIC8gMn0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS1kYXNoYXJyYXk9IjMgMyIgc3Ry
b2tlLXdpZHRoPSIxIi8+YCwKICAgICAgICAgIGA8bGluZSB4MT0iJHtwYWRMfSIgeTE9IiR7YmFz
ZVl9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke2Jhc2VZfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIg
c3Ryb2tlLXdpZHRoPSIxIi8+YAogICAgICAgIF07CgogICAgICAgIGNvbnN0IHlMYWJlbHMgPSBh
bGxaZXJvCiAgICAgICAgICA/IGA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtiYXNlWSArIDN9
IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPjAg
QjwvdGV4dD5gCiAgICAgICAgICA6IGA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtwYWRUICsg
NH0iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+
JHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKG1heFZhbCkpfTwvdGV4dD4KICAgICAgICAgICAgIDx0
ZXh0IHg9IiR7cGFkTCAtIDV9IiB5PSIke3BhZFQgKyBwbG90SCAvIDIgKyAzfSIgdGV4dC1hbmNo
b3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwo
Zm9ybWF0Qnl0ZXMobWF4VmFsIC8gMikpfTwvdGV4dD4KICAgICAgICAgICAgIDx0ZXh0IHg9IiR7
cGFkTCAtIDV9IiB5PSIke2Jhc2VZICsgM30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigt
LW11dGVkKSIgZm9udC1zaXplPSIxMCI+MDwvdGV4dD5gOwoKICAgICAgICBjb25zdCB4SW5kaWNl
cyA9IEFycmF5LmZyb20obmV3IFNldChbMCwgTWF0aC5mbG9vcigobiAtIDEpIC8gMiksIG4gLSAx
XSkpOwogICAgICAgIGNvbnN0IHhMYWJlbHMgPSB4SW5kaWNlcy5tYXAoaWR4ID0+IHsKICAgICAg
ICAgIGNvbnN0IGN4ID0gcGFkTCArIGlkeCAqIHNsb3QgKyBzbG90IC8gMjsKICAgICAgICAgIGNv
bnN0IGFuY2hvciA9IGlkeCA9PT0gMCA/ICdzdGFydCcgOiBpZHggPT09IG4gLSAxID8gJ2VuZCcg
OiAnbWlkZGxlJzsKICAgICAgICAgIGNvbnN0IHhQb3MgPSBpZHggPT09IDAgPyBwYWRMIDogaWR4
ID09PSBuIC0gMSA/ICh3IC0gcGFkUikgOiBjeDsKICAgICAgICAgIGNvbnN0IGxhYmVsID0gU3Ry
aW5nKHNlcmllc1tpZHhdLmRheSB8fCAnJykuc2xpY2UoNSk7CiAgICAgICAgICByZXR1cm4gYDx0
ZXh0IHg9IiR7eFBvcy50b0ZpeGVkKDEpfSIgeT0iJHtoIC0gM30iIHRleHQtYW5jaG9yPSIke2Fu
Y2hvcn0iIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVIdG1sKGxh
YmVsKX08L3RleHQ+YDsKICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgYmFycyA9
IHNlcmllcy5tYXAoKGl0ZW0sIGkpID0+IHsKICAgICAgICAgIGNvbnN0IHZhbCA9IE51bWJlcihp
dGVtLnVzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAgICBjb25zdCB4ID0gcGFkTCArIGkgKiBzbG90
ICsgKHNsb3QgLSBiYXJXKSAvIDI7CiAgICAgICAgICBjb25zdCBiaCA9IGFsbFplcm8gPyAyIDog
KHZhbCA+IDAgPyBNYXRoLm1heCgzLCAodmFsIC8gbWF4VmFsKSAqIChwbG90SCAtIDIpKSA6IDIp
OwogICAgICAgICAgY29uc3QgeSA9IGJhc2VZIC0gYmg7CiAgICAgICAgICBjb25zdCBpc1plcm8g
PSB2YWwgPD0gMDsKICAgICAgICAgIGNvbnN0IHJ4ID0gaXNaZXJvID8gMSA6IDIuNTsKICAgICAg
ICAgIHJldHVybiBgPHJlY3QgY2xhc3M9Imhpc3QtYmFyJHtpc1plcm8gPyAnIHplcm8nIDogJyd9
IiBkYXRhLWhpc3QtYmFyPSIke2l9IiB4PSIke3gudG9GaXhlZCgxKX0iIHk9IiR7eS50b0ZpeGVk
KDEpfSIgd2lkdGg9IiR7YmFyVy50b0ZpeGVkKDEpfSIgaGVpZ2h0PSIke2JoLnRvRml4ZWQoMSl9
IiByeD0iJHtyeH0iLz4KICAgICAgICAgICAgPHJlY3QgY2xhc3M9Imhpc3QtaGl0IiBkYXRhLWhp
c3QtaWR4PSIke2l9IiB4PSIkeyhwYWRMICsgaSAqIHNsb3QpLnRvRml4ZWQoMSl9IiB5PSIke3Bh
ZFR9IiB3aWR0aD0iJHtzbG90LnRvRml4ZWQoMSl9IiBoZWlnaHQ9IiR7cGxvdEh9Ii8+YDsKICAg
ICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgZW1wdHlIaW50ID0gYWxsWmVybwogICAg
ICAgICAgPyBgPHRleHQgeD0iJHtwYWRMICsgcGxvdFcgLyAyfSIgeT0iJHtwYWRUICsgcGxvdEgg
LyAyIC0gMn0iIHRleHQtYW5jaG9yPSJtaWRkbGUiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1z
aXplPSIxMSI+6L+RIDMwIOWkqeaaguaXoOa1gemHj+iusOW9lTwvdGV4dD5gCiAgICAgICAgICA6
ICcnOwoKICAgICAgICBzdmcuaW5uZXJIVE1MID0gYCR7Z3VpZGVzLmpvaW4oJycpfSR7eUxhYmVs
c30ke3hMYWJlbHN9JHtiYXJzfSR7ZW1wdHlIaW50fWA7CiAgICAgIH0KCiAgICAgIGxldCBoaXN0
UmVxU2VxID0gMDsKICAgICAgYXN5bmMgZnVuY3Rpb24gbG9hZEhpc3RvcnkoZm9yY2UgPSBmYWxz
ZSkgewogICAgICAgIGlmIChzdGF0ZS5oaXN0TG9hZGluZyAmJiAhZm9yY2UpIHJldHVybjsKICAg
ICAgICBjb25zdCBzZXEgPSArK2hpc3RSZXFTZXE7CiAgICAgICAgc3RhdGUuaGlzdExvYWRpbmcg
PSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBxID0gc3RhdGUuaGlzdFVzZXIg
PyBgJnVzZXJuYW1lPSR7ZW5jb2RlVVJJQ29tcG9uZW50KHN0YXRlLmhpc3RVc2VyKX1gIDogJyc7
CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdChgL2hpc3Rvcnk/ZGF5cz0zMCR7
cX1gKTsKICAgICAgICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEpIHJlbmRlckhpc3RvcnlDaGFy
dChkYXRhKTsKICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0
UmVxU2VxKSAkKCcjaGlzdC10b3RhbC1iYWRnZScpLnRleHRDb250ZW50ID0gJ+WKoOi9veWksei0
pSc7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIGlmIChzZXEgPT09IGhpc3RSZXFTZXEp
IHN0YXRlLmhpc3RMb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICAkKCcj
aGlzdC11c2VyLXNlbGVjdCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAg
ICAgIHN0YXRlLmhpc3RVc2VyID0gZS50YXJnZXQudmFsdWU7CiAgICAgICAgbG9hZEhpc3Rvcnko
dHJ1ZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2hpc3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcign
bW91c2Vtb3ZlJywgZSA9PiB7CiAgICAgICAgY29uc3QgaGl0ID0gZS50YXJnZXQuY2xvc2VzdCgn
W2RhdGEtaGlzdC1pZHhdJyk7CiAgICAgICAgY29uc3QgdGlwID0gJCgnI2hpc3QtdG9vbHRpcCcp
OwogICAgICAgIGlmICghaGl0KSB7CiAgICAgICAgICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgnc2hv
dycpOwogICAgICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChi
ID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoaGl0LmRhdGFzZXQuaGlzdElkeCk7CiAg
ICAgICAgY29uc3QgaXRlbSA9IHN0YXRlLmhpc3RTZXJpZXNbaWR4XTsKICAgICAgICBpZiAoIWl0
ZW0pIHJldHVybjsKICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3RpdmUnKS5mb3JF
YWNoKGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAgICAgY29uc3QgYmFy
ID0gJChgI2hpc3Qtc3ZnIFtkYXRhLWhpc3QtYmFyPSIke2lkeH0iXWApOwogICAgICAgIGlmIChi
YXIpIGJhci5jbGFzc0xpc3QuYWRkKCdhY3RpdmUnKTsKICAgICAgICB0aXAuaW5uZXJIVE1MID0g
YDxkaXYgc3R5bGU9ImZvbnQtd2VpZ2h0OjcwMDttYXJnaW4tYm90dG9tOjJweCI+JHtlc2NhcGVI
dG1sKGl0ZW0uZGF5KX08L2Rpdj4KICAgICAgICAgIDxkaXY+5oC76K6h77yaJHtlc2NhcGVIdG1s
KGZvcm1hdEJ5dGVzKGl0ZW0udXNlZF9ieXRlcykpfTwvZGl2PgogICAgICAgICAgPGRpdj7kuIrk
vKDvvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS51cGxvYWRfYnl0ZXMpKX0gwrcg5LiL
6L2977yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0uZG93bmxvYWRfYnl0ZXMpKX08L2Rp
dj5gOwogICAgICAgIHRpcC5jbGFzc0xpc3QuYWRkKCdzaG93Jyk7CiAgICAgICAgY29uc3Qgd3Jh
cFJlY3QgPSAkKCcjaGlzdC13cmFwJykuZ2V0Qm91bmRpbmdDbGllbnRSZWN0KCk7CiAgICAgICAg
Y29uc3QgdGlwVyA9IHRpcC5vZmZzZXRXaWR0aCB8fCAxNjA7CiAgICAgICAgY29uc3QgcmF0aW8g
PSAoaWR4ICsgMC41KSAvIE1hdGgubWF4KDEsIHN0YXRlLmhpc3RTZXJpZXMubGVuZ3RoKTsKICAg
ICAgICBjb25zdCBhcHByb3hYID0gNDYgKyByYXRpbyAqICh3cmFwUmVjdC53aWR0aCAtIDUyKTsK
ICAgICAgICBjb25zdCBsZWZ0ID0gcmF0aW8gPiAwLjU1CiAgICAgICAgICA/IE1hdGgubWF4KDQs
IGFwcHJveFggLSB0aXBXIC0gMTApCiAgICAgICAgICA6IE1hdGgubWF4KDQsIE1hdGgubWluKHdy
YXBSZWN0LndpZHRoIC0gdGlwVyAtIDQsIGFwcHJveFggKyAxMCkpOwogICAgICAgIHRpcC5zdHls
ZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0KX1weGA7CiAgICAgIH0pOwoKICAgICAgJCgnI2hp
c3Qtc3ZnJykuYWRkRXZlbnRMaXN0ZW5lcignbW91c2VsZWF2ZScsICgpID0+IHsKICAgICAgICAk
KCcjaGlzdC10b29sdGlwJykuY2xhc3NMaXN0LnJlbW92ZSgnc2hvdycpOwogICAgICAgICQkKCcj
aGlzdC1zdmcgLmhpc3QtYmFyLmFjdGl2ZScpLmZvckVhY2goYiA9PiBiLmNsYXNzTGlzdC5yZW1v
dmUoJ2FjdGl2ZScpKTsKICAgICAgfSk7CgogICAgICBkcmF3V2F2ZSgpOwoKICAgICAgLyogVXBk
YXRlIGR5bmFtaWMgbWV0cmljcyBpbnNpZGUgZXhpc3RpbmcgY2FyZC9yb3cgKi8KICAgICAgZnVu
Y3Rpb24gdXBkYXRlTmV0QmFkZ2UoY29udGFpbmVyLCB1c2VyKSB7CiAgICAgICAgY29uc3QgZWwg
PSBjb250YWluZXIucXVlcnlTZWxlY3RvcignW2RhdGEtZmllbGQ9Im5ldC1iYWRnZSJdJyk7CiAg
ICAgICAgaWYgKCFlbCkgcmV0dXJuOwogICAgICAgIGNvbnN0IHN0YWNrID0gdXNlci5hY2Nlc3Nf
c3RhY2sgfHwgJ2lkbGUnOwogICAgICAgIGNvbnN0IGxhc3QgPSB1c2VyLmxhc3RfYWNjZXNzX3N0
YWNrIHx8ICcnOwogICAgICAgIGNvbnN0IGtleSA9IGAke3N0YWNrfToke2xhc3R9YDsKICAgICAg
ICBpZiAoZWwuZGF0YXNldC5uZXRLZXkgPT09IGtleSkgcmV0dXJuOwogICAgICAgIGVsLmRhdGFz
ZXQubmV0S2V5ID0ga2V5OwogICAgICAgIGlmIChzdGFjayA9PT0gJ2lwdjYnKSB7CiAgICAgICAg
ICBlbC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC12Nic7CiAgICAgICAgICBlbC50ZXh0Q29u
dGVudCA9ICdJUHY2JzsKICAgICAgICAgIGVsLnRpdGxlID0gJ+W9k+WJjemAmui/hyBJUHY2IOaO
peWFpSc7CiAgICAgICAgfSBlbHNlIGlmIChzdGFjayA9PT0gJ2lwdjQnKSB7CiAgICAgICAgICBl
bC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC12NCc7CiAgICAgICAgICBlbC50ZXh0Q29udGVu
dCA9ICdJUHY0JzsKICAgICAgICAgIGVsLnRpdGxlID0gJ+W9k+WJjemAmui/hyBJUHY0IOaOpeWF
pSc7CiAgICAgICAgfSBlbHNlIGlmIChzdGFjayA9PT0gJ2R1YWwnKSB7CiAgICAgICAgICBlbC5j
bGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC1kdWFsJzsKICAgICAgICAgIGVsLnRleHRDb250ZW50
ID0gJ+WPjOagiCB2NCt2Nic7CiAgICAgICAgICBlbC50aXRsZSA9ICflvZPliY3lkIzml7blrZjl
nKggSVB2NCDkuI4gSVB2NiDmtYHph48nOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25z
dCBsYXN0TWFwID0geyBpcHY2OiAnSVB2NicsIGlwdjQ6ICdJUHY0JywgZHVhbDogJ+WPjOagiCcg
fTsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LWlkbGUnOwogICAgICAg
ICAgZWwudGV4dENvbnRlbnQgPSAn56m66ZeyJzsKICAgICAgICAgIGVsLnRpdGxlID0gYOi2hei/
hyA2MCDnp5Lml6DmtYHph48gwrcg5LiK5qyh5o6l5YWl77yaJHtsYXN0TWFwW2xhc3RdIHx8ICfm
moLml6DorrDlvZUnfWA7CiAgICAgICAgfQogICAgICB9CgogICAgICBmdW5jdGlvbiBmaWxsVXNl
ck5vZGUoY29udGFpbmVyLCB1c2VyKSB7CiAgICAgICAgY29uc3QgcSA9IHF1b3RhUGFydHModXNl
cik7CiAgICAgICAgY29uc3Qgc2V0VHh0ID0gKGZpZWxkLCB2YWwpID0+IHsKICAgICAgICAgIGNv
bnN0IGVsID0gY29udGFpbmVyLnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLWZpZWxkPSIke2ZpZWxkfSJd
YCk7CiAgICAgICAgICBpZiAoZWwpIGVsLnRleHRDb250ZW50ID0gdmFsOwogICAgICAgIH07CiAg
ICAgICAgdXBkYXRlTmV0QmFkZ2UoY29udGFpbmVyLCB1c2VyKTsKICAgICAgICBzZXRUeHQoJ3Nw
ZWVkJywgZm9ybWF0U3BlZWQodXNlci5zcGVlZF9icHMpKTsKICAgICAgICBzZXRUeHQoJ3VwbG9h
ZCcsIGZvcm1hdEJ5dGVzKHVzZXIudXBsb2FkX2J5dGVzKSk7CiAgICAgICAgc2V0VHh0KCdkb3du
bG9hZCcsIGZvcm1hdEJ5dGVzKHVzZXIuZG93bmxvYWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQo
J3VwZG93bicsIGAke2Zvcm1hdEJ5dGVzKHVzZXIudXBsb2FkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5
dGVzKHVzZXIuZG93bmxvYWRfYnl0ZXMpfWApOwogICAgICAgIHNldFR4dCgndXNlZCcsIGZvcm1h
dEJ5dGVzKHVzZXIudXNlZF9ieXRlcykpOwogICAgICAgIHNldFR4dCgncXVvdGEtbGVmdCcsIHVz
ZXIudXNlc19zZXJ2ZXJfcXVvdGEKICAgICAgICAgID8gYOWFseS6q+axoOW3sueUqCAke2Zvcm1h
dEJ5dGVzKHEudXNlZCl9YAogICAgICAgICAgOiBg5pys5pyI5bey55SoICR7Zm9ybWF0Qnl0ZXMo
cS51c2VkKX1gKTsKICAgICAgICBzZXRUeHQoJ3F1b3RhLXJpZ2h0JywgdXNlci51c2VzX3NlcnZl
cl9xdW90YQogICAgICAgICAgPyBg5YWx5LqrICR7Zm9ybWF0Qnl0ZXMocS50b3RhbCl9IMK3IOWJ
qeS9mSAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWAKICAgICAg
ICAgIDogYOmZkOminSAke2Zvcm1hdEJ5dGVzKHEudG90YWwpfSDCtyDliankvZkgJHtmb3JtYXRC
eXRlcyh1c2VyLmRpc3BsYXlfcmVtYWluaW5nX2J5dGVzKX1gKTsKICAgICAgICBzZXRUeHQoJ3Qt
cXVvdGEtdXNlZCcsIGZvcm1hdEJ5dGVzKHEudXNlZCkpOwogICAgICAgIHNldFR4dCgndC1xdW90
YS10b3RhbCcsIGZvcm1hdEJ5dGVzKHEudG90YWwpKTsKICAgICAgICBzZXRUeHQoJ3QtcXVvdGEt
c3ViJywgYCR7dXNlci51c2VzX3NlcnZlcl9xdW90YSA/ICflhbHkuqvmnI3liqHlmajmnIjmtYHp
h48nIDogJ+S4quS6uumZkOminSd9IMK3IOWPr+eUqCAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxh
eV9yZW1haW5pbmdfYnl0ZXMpfWApOwogICAgICAgIGNvbnN0IGJhciA9IGNvbnRhaW5lci5xdWVy
eVNlbGVjdG9yKCdbZGF0YS1maWVsZD0iYmFyIl0nKTsKICAgICAgICBpZiAoYmFyKSB7CiAgICAg
ICAgICBiYXIuc3R5bGUud2lkdGggPSBgJHtxLnBjdC50b0ZpeGVkKDIpfSVgOwogICAgICAgICAg
YmFyLmNsYXNzTmFtZSA9IGBiYXIke3EubGV2ZWwgPyAnICcgKyBxLmxldmVsIDogJyd9YDsKICAg
ICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlclVzZXJzKCkgewogICAgICAgIGNv
bnN0IGFsbFVzZXJzID0gc3RhdGUudXNlcnM7CiAgICAgICAgY29uc3QgYWRtaW5Vc2VyID0gYWxs
VXNlcnMuZmluZCh1ID0+IHUuaXNfYWRtaW4pOwogICAgICAgIGlmIChhZG1pblVzZXIpIHsKICAg
ICAgICAgIGNvbnN0IGluaXRpYWwgPSBlc2NhcGVIdG1sKChhZG1pblVzZXIudXNlcm5hbWUgfHwg
Jz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKTsKICAgICAgICAgIGNvbnN0IHVuYW1lID0g
ZXNjYXBlSHRtbChhZG1pblVzZXIudXNlcm5hbWUpOwogICAgICAgICAgY29uc3QgYWRtaW5UaXRs
ZSA9IGFkbWluVXNlci5ub3RlIHx8ICfnrqHnkIblkZgnOwogICAgICAgICAgY29uc3QgcHJpbWFy
eVRpdGxlID0gZXNjYXBlSHRtbChhZG1pblRpdGxlKTsKICAgICAgICAgIGNvbnN0IHNlY29uZGFy
eUxpbmUgPSBgJHt1bmFtZX0gwrcgJHtlc2NhcGVIdG1sKHBvcnRzVGV4dChhZG1pblVzZXIpKX1g
OwogICAgICAgICAgYWRtaW5ab25lLnN0eWxlLmRpc3BsYXkgPSAnYmxvY2snOwogICAgICAgICAg
YWRtaW5ab25lLmlubmVySFRNTCA9IGA8YXJ0aWNsZSBjbGFzcz0iYWRtaW4tY2FyZCIgZGF0YS1h
ZG1pbi11c2VyPSIke3VuYW1lfSI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImFkbWluLWNhcmQt
aGVhZCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tY2FyZC10aXRsZSI+PHNwYW4+
566h55CG5ZGY6Z2i5p2/PC9zcGFuPjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUt
YmFkZ2VzIj4KICAgICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUi
IGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPgogICAgICAgICAgICAgICAgPHNw
YW4gY2xhc3M9ImJhZGdlIHByaW8tYWRtaW4iIHRpdGxlPSLmnIDpq5jkvJjlhYjnuqfvvIhwcmlv
IDDvvIkiPvCfkZE8L3NwYW4+CiAgICAgICAgICAgICAgICAke21vZGVCYWRnZUh0bWwoYWRtaW5V
c2VyKX0KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAg
IDxkaXYgY2xhc3M9ImFkbWluLWNhcmQtbWFpbiI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
dS1pZCI+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIgYWRtIj4ke2luaXRpYWx9
PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InUtbmFtZS1yb3ciPgogICAgICAgICAgICAgICAgICAgIDxz
cGFuIGNsYXNzPSJ1LW5hbWUiPiR7cHJpbWFyeVRpdGxlfTwvc3Bhbj4KICAgICAgICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtcG9ydHMiPiR7c2Vjb25k
YXJ5TGluZX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImFkbWluLW1ldHJpY3MiPgogICAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0iYWRtaW4tc3RhdHMiPgogICAgICAgICAgICAgICAgICA8ZGl2PjxzcGFu
PuWunuaXtumAn+W6pjwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InNwZWVkIj7igJQ8L3N0cm9u
Zz48L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuIrkvKA8L3NwYW4+PHN0cm9u
ZyBkYXRhLWZpZWxkPSJ1cGxvYWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgICAg
ICA8ZGl2PjxzcGFuPuS4i+i9vTwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9ImRvd25sb2FkIj7i
gJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdj48c3Bhbj7mnKzmnIjlt7Ln
lKg8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAg
ICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0idi1sYWJlbCIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4KICAgICAgICAg
ICAgICAgICAgICA8c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1sZWZ0Ij48L3NwYW4+CiAgICAgICAg
ICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtcmlnaHQiPjwvc3Bhbj4KICAgICAg
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InRyYWNrIiBz
dHlsZT0ibWFyZ2luOjRweCAwIDA7aGVpZ2h0OjVweCI+PGRpdiBjbGFzcz0iYmFyIiBkYXRhLWZp
ZWxkPSJiYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9kaXY+PC9kaXY+CiAgICAgICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1p
bi1hY3Rpb25zIj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN5Yi26K6i
6ZiFPC9idXR0b24+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gcHJpbWFy
eSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9IiR7dW5hbWV9
Ij7nrqHnkIblkZjorr7nva48L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICA8L2FydGljbGU+YDsKICAgICAgICB9IGVsc2UgewogICAgICAg
ICAgYWRtaW5ab25lLnN0eWxlLmRpc3BsYXkgPSAnbm9uZSc7CiAgICAgICAgICBhZG1pblpvbmUu
aW5uZXJIVE1MID0gJyc7CiAgICAgICAgfQoKICAgICAgICBjb25zdCBub3JtYWxVc2VycyA9IGFs
bFVzZXJzCiAgICAgICAgICAuZmlsdGVyKHUgPT4gIXUuaXNfYWRtaW4pCiAgICAgICAgICAubWFw
KCh1LCBpZHgpID0+ICh7IHUsIGlkeCB9KSkKICAgICAgICAgIC5zb3J0KChhLCBiKSA9PiB7CiAg
ICAgICAgICAgIGNvbnN0IHBhID0gYS51LnByaW9yaXR5ID09PSAndmlwJyA/IDAgOiAxOwogICAg
ICAgICAgICBjb25zdCBwYiA9IGIudS5wcmlvcml0eSA9PT0gJ3ZpcCcgPyAwIDogMTsKICAgICAg
ICAgICAgcmV0dXJuIHBhICE9PSBwYiA/IHBhIC0gcGIgOiBhLmlkeCAtIGIuaWR4OwogICAgICAg
ICAgfSkKICAgICAgICAgIC5tYXAoeCA9PiB4LnUpOwoKICAgICAgICBjb25zdCBmaWx0ZXJlZCA9
IHN0YXRlLnByaW9yaXR5RmlsdGVyID09PSAnYWxsJwogICAgICAgICAgPyBub3JtYWxVc2Vycwog
ICAgICAgICAgOiBub3JtYWxVc2Vycy5maWx0ZXIodSA9PiAodS5wcmlvcml0eSA9PT0gJ3ZpcCcg
PyAndmlwJyA6ICdzdGFuZGFyZCcpID09PSBzdGF0ZS5wcmlvcml0eUZpbHRlcik7CgogICAgICAg
ICQoJyN1c2Vycy10aXRsZScpLnRleHRDb250ZW50ID0gJ+eUqOaIt+mdouadvyc7CgogICAgICAg
IGlmICghbm9ybWFsVXNlcnMubGVuZ3RoKSB7CiAgICAgICAgICBjYXJkc0JveC5pbm5lckhUTUwg
PSAnPGRpdiBjbGFzcz0iZW1wdHktYm94IiBzdHlsZT0iZ3JpZC1jb2x1bW46MSAvIC0xIj7mmoLm
l6Dmma7pgJrnlKjmiLfvvIzngrnlh7vlj7PkuIrop5LjgIzvvIsg5paw5bu655So5oi344CN5byA
5aeL5re75YqgPC9kaXY+JzsKICAgICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSAnPHRyPjx0
ZCBjb2xzcGFuPSI5IiBzdHlsZT0idGV4dC1hbGlnbjpjZW50ZXI7Y29sb3I6dmFyKC0tbXV0ZWQp
O3BhZGRpbmc6NDBweCI+5pqC5peg5pmu6YCa55So5oi3PC90ZD48L3RyPic7CiAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmICghZmlsdGVyZWQubGVuZ3RoKSB7CiAgICAgICAg
ICBjYXJkc0JveC5pbm5lckhUTUwgPSAnPGRpdiBjbGFzcz0iZW1wdHktYm94IiBzdHlsZT0iZ3Jp
ZC1jb2x1bW46MSAvIC0xIj7lvZPliY3kvJjlhYjnuqfnrZvpgInmnaHku7bkuIvmmoLml6DnlKjm
iLc8L2Rpdj4nOwogICAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9ICc8dHI+PHRkIGNvbHNw
YW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGlu
Zzo0MHB4Ij7lvZPliY3kvJjlhYjnuqfnrZvpgInmnaHku7bkuIvmmoLml6DnlKjmiLc8L3RkPjwv
dHI+JzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CgogICAgICAgIGNhcmRzQm94LmlubmVy
SFRNTCA9IGZpbHRlcmVkLm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0IGluaXRpYWwgPSBlc2Nh
cGVIdG1sKCh1LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwgMSkudG9VcHBlckNhc2UoKSk7CiAg
ICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51c2VybmFtZSk7CiAgICAgICAgICBj
b25zdCBoYXNOb3RlID0gQm9vbGVhbih1Lm5vdGUpOwogICAgICAgICAgY29uc3QgcHJpbWFyeVRp
dGxlID0gaGFzTm90ZSA/IGVzY2FwZUh0bWwodS5ub3RlKSA6IHVuYW1lOwogICAgICAgICAgY29u
c3Qgc2Vjb25kYXJ5TGluZSA9IGhhc05vdGUKICAgICAgICAgICAgPyBgJHt1bmFtZX0gwrcgJHtl
c2NhcGVIdG1sKHBvcnRzVGV4dCh1KSl9YAogICAgICAgICAgICA6IGVzY2FwZUh0bWwocG9ydHNU
ZXh0KHUpKTsKICAgICAgICAgIHJldHVybiBgPGFydGljbGUgY2xhc3M9InUtY2FyZCR7dS5lbmFi
bGVkID8gJycgOiAnIGlzLWRpc2FibGVkJ30iIGRhdGEtY2FyZC11c2VyPSIke3VuYW1lfSI+CiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InUtdG9wIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1
LWlkIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciI+JHtpbml0aWFsfTwvZGl2
PgogICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJ1LW5hbWUtcm93Ij4KICAgICAgICAgICAgICAgICAgICA8c3BhbiBj
bGFzcz0idS1uYW1lIj4ke3ByaW1hcnlUaXRsZX08L3NwYW4+CiAgICAgICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXBvcnRzIj4ke3NlY29uZGFyeUxp
bmV9PC9kaXY+CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LWJhZGdlcyI+CiAgICAgICAgICAgICAgICA8c3BhbiBj
bGFzcz0ibmV0LWJhZGdlIG5ldC1pZGxlIiBkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiPuepuumXsjwv
c3Bhbj4KICAgICAgICAgICAgICAgICR7cHJpb3JpdHlCYWRnZUh0bWwodSl9CiAgICAgICAgICAg
ICAgICAke3N0YXR1c0JhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICAgICR7bW9kZUJhZGdlSHRt
bCh1KX0KICAgICAgICAgICAgICAgICR7c3BlZWRCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAg
ICAke2lwQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHtleHBpcnlCYWRnZUh0bWwodSl9
CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgICAgPGRp
dj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgICAgIDxz
cGFuIGRhdGEtZmllbGQ9InF1b3RhLWxlZnQiPjwvc3Bhbj4KICAgICAgICAgICAgICAgIDxzcGFu
IGRhdGEtZmllbGQ9InF1b3RhLXJpZ2h0Ij48L3NwYW4+CiAgICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0idHJhY2siIHN0eWxlPSJtYXJnaW46NnB4IDAgMCI+PGRp
diBjbGFzcz0iYmFyIiBkYXRhLWZpZWxkPSJiYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9kaXY+PC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1zdGF0cyI+
CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7lrp7ml7bpgJ/luqY8L3NwYW4+PHN0cm9uZyBkYXRh
LWZpZWxkPSJzcGVlZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bh
bj7kuIrkvKA8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1cGxvYWQiPuKAlDwvc3Ryb25nPjwv
ZGl2PgogICAgICAgICAgICAgIDxkaXY+PHNwYW4+5LiL6L29PC9zcGFuPjxzdHJvbmcgZGF0YS1m
aWVsZD0iZG93bmxvYWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgIDxkaXY+PHNw
YW4+5Liq5Lq65bey55SoPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0idXNlZCI+4oCUPC9zdHJv
bmc+PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1m
b290Ij4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1hY3Rpb249ImNvcHkiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWItuiuoumYhTwvYnV0
dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSBwcmltYXJ5IiB0eXBlPSJi
dXR0b24iIGRhdGEtYWN0aW9uPSJtYW5hZ2UiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPueuoeeQhjwv
YnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvYXJ0aWNsZT5gOwogICAgICAg
IH0pLmpvaW4oJycpOwoKICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gZmlsdGVyZWQubWFw
KHUgPT4gewogICAgICAgICAgY29uc3QgaW5pdGlhbCA9IGVzY2FwZUh0bWwoKHUudXNlcm5hbWUg
fHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2FzZSgpKTsKICAgICAgICAgIGNvbnN0IHVuYW1l
ID0gZXNjYXBlSHRtbCh1LnVzZXJuYW1lKTsKICAgICAgICAgIGNvbnN0IGhhc05vdGUgPSBCb29s
ZWFuKHUubm90ZSk7CiAgICAgICAgICBjb25zdCBwcmltYXJ5VGl0bGUgPSBoYXNOb3RlID8gZXNj
YXBlSHRtbCh1Lm5vdGUpIDogdW5hbWU7CiAgICAgICAgICBjb25zdCBzZWNvbmRhcnlMaW5lID0g
aGFzTm90ZQogICAgICAgICAgICA/IGAke3VuYW1lfSDCtyAke2VzY2FwZUh0bWwocG9ydHNUZXh0
KHUpKX1gCiAgICAgICAgICAgIDogZXNjYXBlSHRtbChwb3J0c1RleHQodSkpOwogICAgICAgICAg
cmV0dXJuIGA8dHIgZGF0YS1yb3ctdXNlcj0iJHt1bmFtZX0iPgogICAgICAgICAgICA8dGQ+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0idC11c2VyIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xh
c3M9ImF2YXRhciI+JHtpbml0aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRpdj4KICAgICAg
ICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NjUwIj4ke3ByaW1hcnlUaXRsZX08
L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXNp
emU6MTFweCI+JHtzZWNvbmRhcnlMaW5lfTwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICAgIDx0ZD4ke3N0
YXR1c0JhZGdlSHRtbCh1KX08L3RkPgogICAgICAgICAgICA8dGQ+PHNwYW4gY2xhc3M9Im5ldC1i
YWRnZSBuZXQtaWRsZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdlIj7nqbrpl7I8L3NwYW4+PC90ZD4K
ICAgICAgICAgICAgPHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtbWV0YS1jb2wiPgog
ICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2dhcDo1cHg7ZmxleC13cmFw
OndyYXAiPiR7cHJpb3JpdHlCYWRnZUh0bWwodSl9JHttb2RlQmFkZ2VIdG1sKHUpfSR7c3BlZWRC
YWRnZUh0bWwodSl9JHtpcEJhZGdlSHRtbCh1KX0ke2V4cGlyeUJhZGdlSHRtbCh1KX08L2Rpdj4K
ICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAgICAgICAgPHRkIGRh
dGEtZmllbGQ9InNwZWVkIj7igJQ8L3RkPgogICAgICAgICAgICA8dGQgZGF0YS1maWVsZD0idXBk
b3duIj7igJQ8L3RkPgogICAgICAgICAgICA8dGQgZGF0YS1maWVsZD0idXNlZCI+4oCUPC90ZD4K
ICAgICAgICAgICAgPHRkPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtcXVvdGEiPgogICAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0idC1xdW90YS10b3AiPjxzcGFuIGRhdGEtZmllbGQ9InQt
cXVvdGEtdXNlZCI+4oCUPC9zcGFuPjxzcGFuIGRhdGEtZmllbGQ9InQtcXVvdGEtdG90YWwiPuKA
lDwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InRyYWNrIiBzdHlsZT0i
bWFyZ2luOjVweCAwIDRweCI+PGRpdiBjbGFzcz0iYmFyIiBkYXRhLWZpZWxkPSJiYXIiIHN0eWxl
PSJ3aWR0aDowJSI+PC9kaXY+PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1
YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4IiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXN1YiI+4oCUPC9k
aXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICAgIDx0
ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LWFjdGlvbnMiPgogICAgICAgICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJjb3B5IiBk
YXRhLXVzZXI9IiR7dW5hbWV9Ij7lpI3liLborqLpmIU8L2J1dHRvbj4KICAgICAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBzbSBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9u
PSJtYW5hZ2UiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPueuoeeQhjwvYnV0dG9uPgogICAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgPC90cj5gOwogICAgICAgIH0p
LmpvaW4oJycpOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXIoZGF0YSkgewogICAgICAg
IHN0YXRlLnVzZXJzID0gZGF0YS51c2VycyB8fCBbXTsKICAgICAgICBzdGF0ZS5hdmFpbGFibGVJ
cHMgPSBBcnJheS5pc0FycmF5KGRhdGEuYXZhaWxhYmxlX2lwcykgPyBkYXRhLmF2YWlsYWJsZV9p
cHMgOiBbXTsKICAgICAgICBzdGF0ZS50Y1N1cHBvcnRlZCA9IEJvb2xlYW4oZGF0YS50Y19zdXBw
b3J0ZWQpOwogICAgICAgIHN0YXRlLnRvZGF5Q24gPSBkYXRhLnRvZGF5X2NuIHx8ICcnOwoKICAg
ICAgICBjb25zdCB0b3RhbHMgPSBkYXRhLnRvdGFscyB8fCB7fTsKICAgICAgICBjb25zdCBlbmFi
bGVkQ291bnQgPSBzdGF0ZS51c2Vycy5maWx0ZXIodSA9PiB1LmVuYWJsZWQpLmxlbmd0aDsKCiAg
ICAgICAgJCgnI2FkbWluLW5hbWUnKS50ZXh0Q29udGVudCA9IGDnrqHnkIblkZggJHtkYXRhLmFk
bWluIHx8ICdhZG1pbid9YDsKICAgICAgICAkKCcjdXBkYXRlZCcpLnRleHRDb250ZW50ID0gZGF0
YS5yZWZyZXNoZWRfYXQKICAgICAgICAgID8gYOabtOaWsOS6jiAke25ldyBEYXRlKGRhdGEucmVm
cmVzaGVkX2F0KS50b0xvY2FsZVRpbWVTdHJpbmcoKX1gCiAgICAgICAgICA6ICflt7Lov57mjqUn
OwoKICAgICAgICAvKiBUb3AtbGVmdDogbGl2ZSBzcGVlZCArIHdhdmVmb3JtICovCiAgICAgICAg
Y29uc3Qgc3BlZWRCcHMgPSBOdW1iZXIodG90YWxzLnNwZWVkX2JwcyB8fCAwKTsKICAgICAgICAk
KCcjbGl2ZS1zcGVlZCcpLnRleHRDb250ZW50ID0gZm9ybWF0U3BlZWQodG90YWxzLnNwZWVkX2Jw
cyk7CiAgICAgICAgJCgnI2FjdGl2ZS11c2Vycy1iYWRnZScpLnRleHRDb250ZW50ID0gYOWQr+eU
qCAke2VuYWJsZWRDb3VudH0gLyAke3RvdGFscy51c2VyX2NvdW50ID8/IHN0YXRlLnVzZXJzLmxl
bmd0aH0g5Lq6YDsKICAgICAgICBzdGF0ZS53YXZlLnNoaWZ0KCk7CiAgICAgICAgc3RhdGUud2F2
ZS5wdXNoKE51bWJlci5pc0Zpbml0ZShzcGVlZEJwcykgJiYgc3BlZWRCcHMgPj0gMCA/IHNwZWVk
QnBzIDogMCk7CiAgICAgICAgZHJhd1dhdmUoKTsKCiAgICAgICAgLyogQm90dG9tLWxlZnQ6IHNl
cnZlciBtb250aGx5IHF1b3RhIGRvbnV0ICsgNC1yb3cgS1YgKi8KICAgICAgICBjb25zdCBzcnZU
b3RhbCA9IE51bWJlcihkYXRhLnNlcnZlcl9tb250aGx5X3F1b3RhX2J5dGVzIHx8IDApOwogICAg
ICAgIGNvbnN0IHNydlVzZWQgPSBOdW1iZXIodG90YWxzLnVzZWRfYnl0ZXMgfHwgMCk7CiAgICAg
ICAgY29uc3Qgc3J2UmVtID0gTnVtYmVyKGRhdGEuc2VydmVyX21vbnRobHlfcmVtYWluaW5nX2J5
dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHNydlBjdCA9IHNydlRvdGFsID4gMCA/IE1hdGgubWlu
KDEwMCwgKHNydlVzZWQgLyBzcnZUb3RhbCkgKiAxMDApIDogMDsKICAgICAgICBjb25zdCByZXNl
dERheSA9IE1hdGgubWF4KDEsIE1hdGgubWluKDMxLCBOdW1iZXIoZGF0YS5iaWxsaW5nX3Jlc2V0
X2RheSB8fCAxKSkpOwogICAgICAgIGNvbnN0IHRyYWZmaWNNb250aCA9IGRhdGEudHJhZmZpY19t
b250aCB8fCAn4oCUJzsKCiAgICAgICAgY29uc3QgdG9kYXlQYXJ0cyA9IHBhcnNlWW1kUGFydHMo
Z2V0VG9kYXlDbigpKTsKICAgICAgICBsZXQgZGF5c1RvUmVzZXQgPSBudWxsOwogICAgICAgIGxl
dCBuZXh0UmVzZXRTdHIgPSAnJzsKICAgICAgICBpZiAodG9kYXlQYXJ0cykgewogICAgICAgICAg
Y29uc3QgW3R5LCB0bSwgdGRdID0gdG9kYXlQYXJ0czsKICAgICAgICAgIGNvbnN0IGN1clJlc2V0
ID0gTWF0aC5taW4ocmVzZXREYXksIGRheXNJbk1vbnRoKHR5LCB0bSkpOwogICAgICAgICAgbGV0
IHJ5ID0gdHksIHJtID0gdG0sIHJkID0gY3VyUmVzZXQ7CiAgICAgICAgICBpZiAodGQgPj0gY3Vy
UmVzZXQpIHsKICAgICAgICAgICAgaWYgKHRtID09PSAxMikgeyByeSA9IHR5ICsgMTsgcm0gPSAx
OyB9IGVsc2UgeyBybSA9IHRtICsgMTsgfQogICAgICAgICAgICByZCA9IE1hdGgubWluKHJlc2V0
RGF5LCBkYXlzSW5Nb250aChyeSwgcm0pKTsKICAgICAgICAgIH0KICAgICAgICAgIGRheXNUb1Jl
c2V0ID0gTWF0aC5yb3VuZCgoRGF0ZS5VVEMocnksIHJtIC0gMSwgcmQpIC0gRGF0ZS5VVEModHks
IHRtIC0gMSwgdGQpKSAvIDg2NDAwMDAwKTsKICAgICAgICAgIG5leHRSZXNldFN0ciA9IGZtdFlt
ZChyeSwgcm0sIHJkKTsKICAgICAgICB9CgogICAgICAgIGNvbnN0IHJlc2V0QnRuID0gJCgnI2dv
dG8tc2V0dGluZ3MtYnRuJyk7CiAgICAgICAgcmVzZXRCdG4udGV4dENvbnRlbnQgPSBkYXlzVG9S
ZXNldCAhPT0gbnVsbCA/IGDliankvZkgJHtkYXlzVG9SZXNldH0g5aSp6YeN572uYCA6ICfotKbl
jZXkuI7orr7nva4nOwogICAgICAgIHJlc2V0QnRuLnRpdGxlID0gbmV4dFJlc2V0U3RyCiAgICAg
ICAgICA/IGDkuIvmrKHph43nva7vvJoke25leHRSZXNldFN0cn3vvIhVVEMrOO+8jOavj+aciCAk
e3Jlc2V0RGF5fSDml6XvvInCtyDlvZPliY3lkajmnJ/vvJoke3RyYWZmaWNNb250aH0gwrcg54K5
5Ye75YmN5b6A6LSm5Y2V5LiO6K6+572uYAogICAgICAgICAgOiBg5q+P5pyIICR7cmVzZXREYXl9
IOaXpe+8iFVUQys477yJ6YeN572uIMK3IOeCueWHu+WJjeW+gOi0puWNleS4juiuvue9rmA7Cgog
ICAgICAgIGNvbnN0IHJpbmdDaXJjID0gMiAqIE1hdGguUEkgKiA0ODsKICAgICAgICBjb25zdCBy
aW5nRWwgPSAkKCcjc2VydmVyLXF1b3RhLXJpbmcnKTsKICAgICAgICByaW5nRWwuc2V0QXR0cmli
dXRlKCdzdHJva2UtZGFzaGFycmF5JywgcmluZ0NpcmMudG9GaXhlZCgyKSk7CiAgICAgICAgaWYg
KHNydlBjdCA8PSAwKSB7CiAgICAgICAgICByaW5nRWwuc2V0QXR0cmlidXRlKCdzdHJva2UtZGFz
aG9mZnNldCcsIHJpbmdDaXJjLnRvRml4ZWQoMikpOwogICAgICAgICAgcmluZ0VsLnN0eWxlLm9w
YWNpdHkgPSAnMCc7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1
dGUoJ3N0cm9rZS1kYXNob2Zmc2V0JywgKHJpbmdDaXJjICogKDEgLSBzcnZQY3QgLyAxMDApKS50
b0ZpeGVkKDIpKTsKICAgICAgICAgIHJpbmdFbC5zdHlsZS5vcGFjaXR5ID0gJzEnOwogICAgICAg
IH0KICAgICAgICByaW5nRWwuc2V0QXR0cmlidXRlKCdjbGFzcycsIGBkb251dC1hcmMke3NydlBj
dCA+PSAxMDAgPyAnIGRhbmdlcicgOiBzcnZQY3QgPj0gODAgPyAnIHdhcm4nIDogJyd9YCk7Cgog
ICAgICAgICQoJyNzZXJ2ZXItcXVvdGEtcGN0JykudGV4dENvbnRlbnQgPSBgJHtzcnZQY3QudG9G
aXhlZCgxKX0lYDsKICAgICAgICAkKCcjc2VydmVyLXF1b3RhJykudGV4dENvbnRlbnQgPSBmb3Jt
YXRCeXRlcyhzcnZUb3RhbCk7CiAgICAgICAgJCgnI3RvdGFsLXVzZWQnKS50ZXh0Q29udGVudCA9
IGZvcm1hdEJ5dGVzKHNydlVzZWQpOwogICAgICAgICQoJyNzZXJ2ZXItdXBkb3duJykudGV4dENv
bnRlbnQgPSBgJHtmb3JtYXRCeXRlcyh0b3RhbHMudXBsb2FkX2J5dGVzKX0gLyAke2Zvcm1hdEJ5
dGVzKHRvdGFscy5kb3dubG9hZF9ieXRlcyl9YDsKICAgICAgICBjb25zdCByZW1FbCA9ICQoJyNz
ZXJ2ZXItcmVtYWluaW5nJyk7CiAgICAgICAgcmVtRWwudGV4dENvbnRlbnQgPSBmb3JtYXRCeXRl
cyhzcnZSZW0pOwogICAgICAgIHJlbUVsLmNsYXNzTmFtZSA9IHNydlJlbSA8PSAwID8gJ2Rhbmdl
cicgOiAnZ29vZCc7CgogICAgICAgIC8qIFNldHRpbmdzICYgUW9TIHRhYiBoeWRyYXRpb24gKG9u
bHkgd2hlbiBub3QgZGlydHkpICovCiAgICAgICAgJCgnI3NldHRpbmdzLWN5Y2xlLW5vdGUnKS50
ZXh0Q29udGVudCA9IGDlvZPliY3lkajmnJ/vvJoke3RyYWZmaWNNb250aH3vvIhVVEMrOO+8iWA7
CiAgICAgICAgaWYgKCFzdGF0ZS5zZXR0aW5nc0RpcnR5KSB7CiAgICAgICAgICAkKCcjc2V0LXF1
b3RhLXRiJykudmFsdWUgPSBkYXRhLnNlcnZlcl9tb250aGx5X3F1b3RhX3RiID8/IDQ7CiAgICAg
ICAgICAkKCcjc2V0LXJlc2V0LWRheScpLnZhbHVlID0gcmVzZXREYXk7CiAgICAgICAgICBzdGF0
ZS5hdXRvRGlzYWJsZSA9IEJvb2xlYW4oZGF0YS5hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSk7CiAg
ICAgICAgICBzeW5jQXV0b0Rpc2FibGVTd2l0Y2goKTsKICAgICAgICAgIHN0YXRlLnNldHRpbmdz
SHlkcmF0ZWQgPSB0cnVlOwogICAgICAgIH0KICAgICAgICBpZiAoIXN0YXRlLnFvc0RpcnR5KSB7
CiAgICAgICAgICBpZiAoZGF0YS5xb3NfZW5hYmxlZCAhPT0gdW5kZWZpbmVkKSBzdGF0ZS5xb3NF
bmFibGVkID0gQm9vbGVhbihkYXRhLnFvc19lbmFibGVkKTsKICAgICAgICAgIGlmIChkYXRhLnFv
c190b3RhbF9tYnBzICE9PSB1bmRlZmluZWQpIHN0YXRlLnFvc1RvdGFsTWJwcyA9IE51bWJlcihk
YXRhLnFvc190b3RhbF9tYnBzKSB8fCA1MDA7CiAgICAgICAgICBpZiAoZGF0YS5xb3NfcHJvZmls
ZSAmJiBRT1NfUFJPRklMRVNbZGF0YS5xb3NfcHJvZmlsZV0pIHsKICAgICAgICAgICAgc3RhdGUu
cW9zUHJvZmlsZSA9IGRhdGEucW9zX3Byb2ZpbGU7CiAgICAgICAgICB9CiAgICAgICAgICBpZiAo
ZGF0YS5xb3Nfd2VpZ2h0cyAmJiB0eXBlb2YgZGF0YS5xb3Nfd2VpZ2h0cyA9PT0gJ29iamVjdCcp
IHsKICAgICAgICAgICAgc3RhdGUucW9zV2VpZ2h0cyA9IHsKICAgICAgICAgICAgICBhZG1pbjog
TnVtYmVyKGRhdGEucW9zX3dlaWdodHMuYWRtaW4gfHwgNDUpLAogICAgICAgICAgICAgIHZpcDog
TnVtYmVyKGRhdGEucW9zX3dlaWdodHMudmlwIHx8IDM1KSwKICAgICAgICAgICAgICBzdGFuZGFy
ZDogTnVtYmVyKGRhdGEucW9zX3dlaWdodHMuc3RhbmRhcmQgfHwgMjApCiAgICAgICAgICAgIH07
CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBjb25zdCBwID0gUU9TX1BST0ZJTEVTW3N0
YXRlLnFvc1Byb2ZpbGVdIHx8IFFPU19QUk9GSUxFUy5iYWxhbmNlZDsKICAgICAgICAgICAgc3Rh
dGUucW9zV2VpZ2h0cyA9IHsgYWRtaW46IHAuYWRtaW4sIHZpcDogcC52aXAsIHN0YW5kYXJkOiBw
LnN0YW5kYXJkIH07CiAgICAgICAgICB9CiAgICAgICAgICAkKCcjc2V0LXFvcy1tYnBzJykudmFs
dWUgPSBzdGF0ZS5xb3NUb3RhbE1icHM7CiAgICAgICAgICBzeW5jUW9zU3dpdGNoKCk7CiAgICAg
ICAgICBzeW5jUW9zUHJvZmlsZUJ1dHRvbnMoKTsKICAgICAgICB9CiAgICAgICAgc3luY1Fvc1Zp
c3VhbHMoKTsKCiAgICAgICAgY29uc3QgbmYgPSAoZGF0YS5uaWdodF9mcmVlICYmIHR5cGVvZiBk
YXRhLm5pZ2h0X2ZyZWUgPT09ICdvYmplY3QnKSA/IGRhdGEubmlnaHRfZnJlZSA6IG51bGw7CiAg
ICAgICAgaWYgKG5mKSB7CiAgICAgICAgICBzdGF0ZS5uaWdodEZyZWVBY3RpdmVOb3cgPSBCb29s
ZWFuKG5mLmFjdGl2ZV9ub3cpOwogICAgICAgICAgc3RhdGUubmlnaHRGcmVlRWZmZWN0aXZlU3Rh
cnQgPSBuZi5lZmZlY3RpdmVfc3RhcnQgfHwgJzAwOjAxJzsKICAgICAgICAgIHN0YXRlLm5pZ2h0
RnJlZUVmZmVjdGl2ZUVuZCA9IG5mLmVmZmVjdGl2ZV9lbmQgfHwgJzA0OjU3JzsKICAgICAgICAg
IGlmICghc3RhdGUubmlnaHRGcmVlRGlydHkpIHsKICAgICAgICAgICAgc3RhdGUubmlnaHRGcmVl
RW5hYmxlZCA9IEJvb2xlYW4obmYuZW5hYmxlZCk7CiAgICAgICAgICAgIHN0YXRlLm5pZ2h0RnJl
ZVN0YXJ0ID0gbmYuc3RhcnRfdGltZSB8fCAnMDA6MDAnOwogICAgICAgICAgICBzdGF0ZS5uaWdo
dEZyZWVFbmQgPSBuZi5lbmRfdGltZSB8fCAnMDU6MDAnOwogICAgICAgICAgICAkKCcjc2V0LW5p
Z2h0LXN0YXJ0JykudmFsdWUgPSBzdGF0ZS5uaWdodEZyZWVTdGFydDsKICAgICAgICAgICAgJCgn
I3NldC1uaWdodC1lbmQnKS52YWx1ZSA9IHN0YXRlLm5pZ2h0RnJlZUVuZDsKICAgICAgICAgICAg
c3luY05pZ2h0RnJlZVN3aXRjaCgpOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBzeW5j
TmlnaHRGcmVlVmlzdWFscygpOwoKICAgICAgICAvKiBVc2VycyBzZWN0aW9uICovCiAgICAgICAg
c3luY0hpc3RvcnlVc2VyT3B0aW9ucygpOwogICAgICAgIGNvbnN0IHNpZyA9IGAke3N0YXRlLnRv
ZGF5Q259Ojoke3N0YXRlLnByaW9yaXR5RmlsdGVyfTo6YCArIHN0YXRlLnVzZXJzLm1hcCh1ID0+
IFsKICAgICAgICAgIHUudXNlcm5hbWUsIHUuaXNfYWRtaW4gPyAxIDogMCwgdS5lbmFibGVkID8g
MSA6IDAsIHUuZGlzYWJsZWRfcmVhc29uIHx8ICcnLAogICAgICAgICAgdS5ub3RlIHx8ICcnLCB1
LmV4cGlyZXNfYXQgfHwgJycsIHUuc3ViX21vZGUgfHwgJ2NhbXB1cycsIHUucHJpb3JpdHkgfHwg
J3N0YW5kYXJkJywKICAgICAgICAgICh1LmFzc2lnbmVkX2lwcyB8fCBbXSkuam9pbignLCcpLCB1
LmRvd25fbWJwcyB8fCAwLCB1LnVwX21icHMgfHwgMCwKICAgICAgICAgIHUuaHlzdGVyaWEyX3Bv
cnQsIHUudHVpY19wb3J0IHx8ICcnLCB1LnVzZXNfc2VydmVyX3F1b3RhID8gMSA6IDAKICAgICAg
ICBdLmpvaW4oJzonKSkuam9pbignfCcpOwoKICAgICAgICBpZiAoc2lnICE9PSBzdGF0ZS5zaWdu
YXR1cmUpIHsKICAgICAgICAgIHN0YXRlLnNpZ25hdHVyZSA9IHNpZzsKICAgICAgICAgIHJlbmRl
clVzZXJzKCk7CiAgICAgICAgfQoKICAgICAgICBzdGF0ZS51c2Vycy5mb3JFYWNoKHUgPT4gewog
ICAgICAgICAgY29uc3QgZXNjTmFtZSA9IENTUy5lc2NhcGUodS51c2VybmFtZSk7CiAgICAgICAg
ICBpZiAodS5pc19hZG1pbikgewogICAgICAgICAgICBjb25zdCBhZG1pbkNhcmQgPSBhZG1pblpv
bmUucXVlcnlTZWxlY3RvcihgW2RhdGEtYWRtaW4tdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAg
ICAgICAgIGlmIChhZG1pbkNhcmQpIGZpbGxVc2VyTm9kZShhZG1pbkNhcmQsIHUpOwogICAgICAg
ICAgfSBlbHNlIHsKICAgICAgICAgICAgY29uc3QgY2FyZCA9IGNhcmRzQm94LnF1ZXJ5U2VsZWN0
b3IoYFtkYXRhLWNhcmQtdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChjYXJk
KSBmaWxsVXNlck5vZGUoY2FyZCwgdSk7CiAgICAgICAgICAgIGNvbnN0IHJvdyA9IHRhYmxlQm9k
eS5xdWVyeVNlbGVjdG9yKGBbZGF0YS1yb3ctdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAg
ICAgIGlmIChyb3cpIGZpbGxVc2VyTm9kZShyb3csIHUpOwogICAgICAgICAgfQogICAgICAgIH0p
OwoKICAgICAgICBjb25zdCBkclNpZyA9IHN0YXRlLnVzZXJzLm1hcCh1ID0+IGAke3UudXNlcm5h
bWV9OiR7KHUuZGlyZWN0X3J1bGVfZ3JvdXBzIHx8IFtdKS5qb2luKCcsJyl9YCkuam9pbignfCcp
OwogICAgICAgIGlmIChkclNpZyAhPT0gc3RhdGUudXNlcnNEaXJlY3RTaWcpIHsKICAgICAgICAg
IHN0YXRlLnVzZXJzRGlyZWN0U2lnID0gZHJTaWc7CiAgICAgICAgICBpZiAoc3RhdGUuYWN0aXZl
VGFiID09PSAncnVsZXMnICYmIHN0YXRlLmRyTG9hZGVkKSByZW5kZXJEaXJlY3RSdWxlcygpOwog
ICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gbG9hZChzaG93RXJyb3IgPSB0
cnVlKSB7CiAgICAgICAgaWYgKHN0YXRlLmxvYWRpbmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5s
b2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0
IHJlcXVlc3QoJy91c2VycycpOwogICAgICAgICAgc2V0RXJyb3IoJycpOwogICAgICAgICAgcmVu
ZGVyKGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgaWYgKHNob3dFcnJv
cikgc2V0RXJyb3IoZXJyLm1lc3NhZ2UpOwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBz
dGF0ZS5sb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICBjb25zdCBzbGVl
cCA9IG1zID0+IG5ldyBQcm9taXNlKHJlc29sdmUgPT4gc2V0VGltZW91dChyZXNvbHZlLCBtcykp
OwoKICAgICAgYXN5bmMgZnVuY3Rpb24gc21vb3RoQ2xvc2VEaWFsb2coZGxnKSB7CiAgICAgICAg
aWYgKCFkbGcgfHwgIWRsZy5vcGVuKSByZXR1cm47CiAgICAgICAgZGxnLmNsYXNzTGlzdC5hZGQo
J2RsZy1jbG9zaW5nJyk7CiAgICAgICAgYXdhaXQgc2xlZXAoMTkwKTsKICAgICAgICBkbGcuY2xh
c3NMaXN0LnJlbW92ZSgnZGxnLWNsb3NpbmcnKTsKICAgICAgICBpZiAoZGxnLm9wZW4pIGRsZy5j
bG9zZSgpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBzaG93QXN5bmNPdmVybGF5KGNvbnRhaW5l
cikgewogICAgICAgIGlmICghY29udGFpbmVyKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBv
bGQgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcignOnNjb3BlID4gLmFzeW5jLW92ZXJsYXknKTsK
ICAgICAgICBpZiAob2xkKSBvbGQucmVtb3ZlKCk7CiAgICAgICAgY29uc3QgZWwgPSBkb2N1bWVu
dC5jcmVhdGVFbGVtZW50KCdkaXYnKTsKICAgICAgICBlbC5jbGFzc05hbWUgPSAnYXN5bmMtb3Zl
cmxheSc7CiAgICAgICAgZWwuc2V0QXR0cmlidXRlKCdhcmlhLWxpdmUnLCAncG9saXRlJyk7CiAg
ICAgICAgZWwuc2V0QXR0cmlidXRlKCdhcmlhLWJ1c3knLCAndHJ1ZScpOwogICAgICAgIGVsLmlu
bmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJhc3luYy1zcGlubmVyIiBhcmlhLWxhYmVsPSLlpITnkIbk
uK0iPjwvZGl2Pic7CiAgICAgICAgaWYgKGNvbnRhaW5lci5zY3JvbGxIZWlnaHQgPiBjb250YWlu
ZXIuY2xpZW50SGVpZ2h0KSB7CiAgICAgICAgICBlbC5zdHlsZS50b3AgPSBgJHtjb250YWluZXIu
c2Nyb2xsVG9wfXB4YDsKICAgICAgICAgIGVsLnN0eWxlLmhlaWdodCA9IGAke2NvbnRhaW5lci5j
bGllbnRIZWlnaHR9cHhgOwogICAgICAgICAgZWwuc3R5bGUuYm90dG9tID0gJ2F1dG8nOwogICAg
ICAgICAgY29udGFpbmVyLmRhdGFzZXQucHJldk92ZXJmbG93WSA9IGNvbnRhaW5lci5zdHlsZS5v
dmVyZmxvd1kgfHwgJyc7CiAgICAgICAgICBjb250YWluZXIuc3R5bGUub3ZlcmZsb3dZID0gJ2hp
ZGRlbic7CiAgICAgICAgfQogICAgICAgIGNvbnRhaW5lci5hcHBlbmRDaGlsZChlbCk7CiAgICAg
ICAgcmVxdWVzdEFuaW1hdGlvbkZyYW1lKCgpID0+IGVsLmNsYXNzTGlzdC5hZGQoJ3Nob3cnKSk7
CiAgICAgICAgcmV0dXJuIGVsOwogICAgICB9CgogICAgICBmdW5jdGlvbiBtYXJrT3ZlcmxheVN1
Y2Nlc3Mob3ZlcmxheUVsKSB7CiAgICAgICAgaWYgKCFvdmVybGF5RWwpIHJldHVybjsKICAgICAg
ICBvdmVybGF5RWwuc2V0QXR0cmlidXRlKCdhcmlhLWJ1c3knLCAnZmFsc2UnKTsKICAgICAgICBv
dmVybGF5RWwuaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImFzeW5jLWNoZWNrIiBhcmlhLWxhYmVs
PSLlt7LlrozmiJAiPjxzdmcgdmlld0JveD0iMCAwIDI0IDI0IiBmaWxsPSJub25lIiBzdHJva2U9
ImN1cnJlbnRDb2xvciIgc3Ryb2tlLXdpZHRoPSIyLjgiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIg
c3Ryb2tlLWxpbmVqb2luPSJyb3VuZCI+PHBhdGggZD0iTTUgMTNsNCA0TDE5IDciLz48L3N2Zz48
L2Rpdj4nOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW1vdmVBc3luY092ZXJsYXkob3Zlcmxh
eUVsLCBjb250YWluZXIsIHNoYWtlID0gZmFsc2UpIHsKICAgICAgICBpZiAob3ZlcmxheUVsKSBv
dmVybGF5RWwucmVtb3ZlKCk7CiAgICAgICAgaWYgKGNvbnRhaW5lciAmJiAncHJldk92ZXJmbG93
WScgaW4gY29udGFpbmVyLmRhdGFzZXQpIHsKICAgICAgICAgIGNvbnRhaW5lci5zdHlsZS5vdmVy
Zmxvd1kgPSBjb250YWluZXIuZGF0YXNldC5wcmV2T3ZlcmZsb3dZOwogICAgICAgICAgZGVsZXRl
IGNvbnRhaW5lci5kYXRhc2V0LnByZXZPdmVyZmxvd1k7CiAgICAgICAgfQogICAgICAgIGlmIChz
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
ICAgICB9CiAgICAgIH0KCiAgICAgIC8qIFZpZXcgTW9kZSAmIFByaW9yaXR5IEZpbHRlciAqLwog
ICAgICBmdW5jdGlvbiBzZXRWaWV3TW9kZShtb2RlKSB7CiAgICAgICAgc3RhdGUudmlld01vZGUg
PSBtb2RlOwogICAgICAgIGNhcmRzQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAnY2FyZCcg
PyAnZ3JpZCcgOiAnbm9uZSc7CiAgICAgICAgdGFibGVCb3guc3R5bGUuZGlzcGxheSA9IG1vZGUg
PT09ICd0YWJsZScgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgICQoJyNtb2RlLWNhcmQnKS5j
bGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBtb2RlID09PSAnY2FyZCcpOwogICAgICAgICQoJyNt
b2RlLXRhYmxlJykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgbW9kZSA9PT0gJ3RhYmxlJyk7
CiAgICAgIH0KICAgICAgJCgnI21vZGUtY2FyZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gc2V0Vmlld01vZGUoJ2NhcmQnKSk7CiAgICAgICQoJyNtb2RlLXRhYmxlJykuYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzZXRWaWV3TW9kZSgndGFibGUnKSk7CgogICAgICAk
KCcjcHJpby1maWx0ZXInKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAg
IGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbltkYXRhLXByaW9dJyk7CiAgICAg
ICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBzdGF0ZS5wcmlvcml0eUZpbHRlciA9IGJ0bi5k
YXRhc2V0LnByaW8gfHwgJ2FsbCc7CiAgICAgICAgJCQoJyNwcmlvLWZpbHRlciBidXR0b24nKS5m
b3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBiID09PSBidG4pKTsKICAg
ICAgICBzdGF0ZS5zaWduYXR1cmUgPSAnJzsKICAgICAgICByZW5kZXJVc2VycygpOwogICAgICAg
IHN0YXRlLnVzZXJzLmZvckVhY2godSA9PiB7CiAgICAgICAgICBjb25zdCBlc2NOYW1lID0gQ1NT
LmVzY2FwZSh1LnVzZXJuYW1lKTsKICAgICAgICAgIGlmICh1LmlzX2FkbWluKSB7CiAgICAgICAg
ICAgIGNvbnN0IGFkbWluQ2FyZCA9IGFkbWluWm9uZS5xdWVyeVNlbGVjdG9yKGBbZGF0YS1hZG1p
bi11c2VyPSIke2VzY05hbWV9Il1gKTsKICAgICAgICAgICAgaWYgKGFkbWluQ2FyZCkgZmlsbFVz
ZXJOb2RlKGFkbWluQ2FyZCwgdSk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBjb25z
dCBjYXJkID0gY2FyZHNCb3gucXVlcnlTZWxlY3RvcihgW2RhdGEtY2FyZC11c2VyPSIke2VzY05h
bWV9Il1gKTsKICAgICAgICAgICAgaWYgKGNhcmQpIGZpbGxVc2VyTm9kZShjYXJkLCB1KTsKICAg
ICAgICAgICAgY29uc3Qgcm93ID0gdGFibGVCb2R5LnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLXJvdy11
c2VyPSIke2VzY05hbWV9Il1gKTsKICAgICAgICAgICAgaWYgKHJvdykgZmlsbFVzZXJOb2RlKHJv
dywgdSk7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgLyogTWFuYWdl
IERyYXdlciAqLwogICAgICBmdW5jdGlvbiBvcGVuRHJhd2VyKHVzZXIpIHsKICAgICAgICBjb25z
dCBpc0FkbWluID0gQm9vbGVhbih1c2VyLmlzX2FkbWluKTsKICAgICAgICBjb25zdCBkaXNwbGF5
Tm90ZSA9IHVzZXIubm90ZSB8fCAoaXNBZG1pbiA/ICfnrqHnkIblkZgnIDogJycpOwogICAgICAg
IHN0YXRlLmRyYXdlclVzZXIgPSB1c2VyLnVzZXJuYW1lOwogICAgICAgICQoJyNkcmF3ZXItZm9y
bScpLmNsYXNzTGlzdC50b2dnbGUoJ2lzLWFkbWluJywgaXNBZG1pbik7CiAgICAgICAgJCgnI2Qt
bmFtZScpLnRleHRDb250ZW50ID0gZGlzcGxheU5vdGUgPyBkaXNwbGF5Tm90ZSA6IHVzZXIudXNl
cm5hbWU7CiAgICAgICAgJCgnI2Qtcm9sZScpLnRleHRDb250ZW50ID0gZGlzcGxheU5vdGUKICAg
ICAgICAgID8gYCR7dXNlci51c2VybmFtZX0gwrcgJHtpc0FkbWluID8gJ+euoeeQhuWRmCcgOiAn
5pmu6YCa55So5oi3J30gwrcgJHtwb3J0c1RleHQodXNlcil9YAogICAgICAgICAgOiBgJHtpc0Fk
bWluID8gJ+euoeeQhuWRmCcgOiAn5pmu6YCa55So5oi3J30gwrcgJHtwb3J0c1RleHQodXNlcil9
YDsKICAgICAgICAkKCcjZC1ub3RlJykudmFsdWUgPSBkaXNwbGF5Tm90ZTsKICAgICAgICAkKCcj
ZC1tb2RlJykudmFsdWUgPSB1c2VyLnN1Yl9tb2RlID09PSAnbm9ybWFsJyA/ICdub3JtYWwnIDog
J2NhbXB1cyc7CgogICAgICAgICQoJyNkLWFkbWluLW5vdGljZScpLnN0eWxlLmRpc3BsYXkgPSBp
c0FkbWluID8gJ2Jsb2NrJyA6ICdub25lJzsKICAgICAgICAkKCcjZC1zZWMtcXVvdGEnKS5zdHls
ZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1zZWMt
bmV0d29yaycpLnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAg
ICAgICQoJyNkLXF1b3RhLWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScg
OiAnZmxleCc7CiAgICAgICAgJCgnI2QtcHJpb3JpdHktZmllbGQnKS5zdHlsZS5kaXNwbGF5ID0g
aXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1leHAtZmllbGQnKS5zdHls
ZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1zcGVl
ZC1maWVsZCcpLnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAg
ICAgICQoJyNkLWlwLWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScgOiAn
ZmxleCc7CiAgICAgICAgJCgnI2QtZGFuZ2VyLXpvbmUnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1p
biA/ICdub25lJyA6ICdncmlkJzsKICAgICAgICAkKCcjZC1xdW90YScpLnJlcXVpcmVkID0gIWlz
QWRtaW47CgogICAgICAgIGlmICghaXNBZG1pbikgewogICAgICAgICAgJCgnI2QtcXVvdGEnKS52
YWx1ZSA9IHVzZXIucXVvdGFfZ2IgPz8gMDsKICAgICAgICAgICQoJyNkLXByaW9yaXR5JykudmFs
dWUgPSB1c2VyLnByaW9yaXR5ID09PSAndmlwJyA/ICd2aXAnIDogJ3N0YW5kYXJkJzsKICAgICAg
ICAgICQoJyNkLWV4cCcpLnZhbHVlID0gdXNlci5leHBpcmVzX2F0IHx8ICcnOwogICAgICAgICAg
JCgnI2QtZG93bi1tYnBzJykudmFsdWUgPSBOdW1iZXIodXNlci5kb3duX21icHMgfHwgMCk7CiAg
ICAgICAgICAkKCcjZC11cC1tYnBzJykudmFsdWUgPSBOdW1iZXIodXNlci51cF9tYnBzIHx8IDAp
OwogICAgICAgICAgJCgnI2Qtc3BlZWQtaGVscCcpLnRleHRDb250ZW50ID0gc3RhdGUudGNTdXBw
b3J0ZWQKICAgICAgICAgICAgPyAnSHlzdGVyaWEy5LiK5LiL6KGM5Y6f55Sf56Gs6ZmQ6YCf77yM
VFVJQ+S4i+i9veeUsUxpbnV4IHRj6ZmQ6YCfJwogICAgICAgICAgICA6ICdIeXN0ZXJpYTLkuIrk
uIvooYzljp/nlJ/noazpmZDpgJ/vvIzlvZPliY3mnKrmo4DmtYvliLBMaW51eCB0Y+OAgVRVSUPm
moLkuI3pmZDpgJ8nOwogICAgICAgICAgcmVuZGVySXBQaWNrZXIoJCgnI2QtaXAtbGlzdCcpLCB1
c2VyLmFzc2lnbmVkX2lwcyB8fCBbXSk7CiAgICAgICAgICAkKCcjZC10b2dnbGUtYnRuJykudGV4
dENvbnRlbnQgPSB1c2VyLmVuYWJsZWQgPyAn5YGc55So6K+l55So5oi3JyA6ICflkK/nlKjor6Xn
lKjmiLcnOwogICAgICAgIH0KCiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVu
Jyk7CiAgICAgICAgZHJhd2VyLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIu
c2V0QXR0cmlidXRlKCdhcmlhLWhpZGRlbicsICdmYWxzZScpOwogICAgICB9CgogICAgICBmdW5j
dGlvbiBjbG9zZURyYXdlcigpIHsKICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICBz
dGF0ZS5kcmF3ZXJVc2VyID0gbnVsbDsKICAgICAgICBkcmF3ZXJNYXNrLmNsYXNzTGlzdC5yZW1v
dmUoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAg
ICAgIGRyYXdlci5zZXRBdHRyaWJ1dGUoJ2FyaWEtaGlkZGVuJywgJ3RydWUnKTsKICAgICAgfQoK
ICAgICAgLyogQ3VzdG9tIDMtU3RlcCBDYWxlbmRhciBQaWNrZXIgKFllYXIgMjAyNS05OTk5IC0+
IE1vbnRoIC0+IERheSkgKi8KICAgICAgY29uc3QgRFBfTUlOX1lFQVIgPSAyMDI1OwogICAgICBj
b25zdCBEUF9NQVhfWUVBUiA9IDk5OTk7CiAgICAgIGNvbnN0IGRwTWFzayA9IGRvY3VtZW50LmNy
ZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICBkcE1hc2suY2xhc3NOYW1lID0gJ2RwLW1hc2snOwog
ICAgICBjb25zdCBkcEVsID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAgIGRw
RWwuY2xhc3NOYW1lID0gJ2RwLXBvcG92ZXInOwogICAgICBkcEVsLnNldEF0dHJpYnV0ZSgncm9s
ZScsICdkaWFsb2cnKTsKICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGFiZWwnLCAn6YCJ
5oup5Yiw5pyf5pel5pyfJyk7CiAgICAgIGNvbnN0IGRwID0geyBvcGVuOiBmYWxzZSwgdGFyZ2V0
OiBudWxsLCBtb2RlOiAnZGF5Jywgdmlld1llYXI6IDIwMjUsIHZpZXdNb250aDogMSwgeWVhclBh
Z2VTdGFydDogMjAyNSB9OwoKICAgICAgZnVuY3Rpb24gcGFyc2VZbWRQYXJ0cyhzdHIpIHsKICAg
ICAgICBjb25zdCBtID0gL14oXGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcn
KTsKICAgICAgICBpZiAoIW0pIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBbTnVtYmVyKG1b
MV0pLCBOdW1iZXIobVsyXSksIE51bWJlcihtWzNdKV07CiAgICAgIH0KICAgICAgZnVuY3Rpb24g
Zm10WW1kKHksIG0sIGQpIHsKICAgICAgICByZXR1cm4gYCR7U3RyaW5nKHkpLnBhZFN0YXJ0KDQs
ICcwJyl9LSR7U3RyaW5nKG0pLnBhZFN0YXJ0KDIsICcwJyl9LSR7U3RyaW5nKGQpLnBhZFN0YXJ0
KDIsICcwJyl9YDsKICAgICAgfQogICAgICBmdW5jdGlvbiBkYXlzSW5Nb250aCh5LCBtKSB7CiAg
ICAgICAgcmV0dXJuIG5ldyBEYXRlKERhdGUuVVRDKHksIG0sIDApKS5nZXRVVENEYXRlKCk7CiAg
ICAgIH0KICAgICAgZnVuY3Rpb24gYWRkRGF5c0NsYW1wZWQoeW1kLCBkZWx0YURheXMpIHsKICAg
ICAgICBjb25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBhcnRz
KSByZXR1cm4geW1kOwogICAgICAgIGNvbnN0IGR0ID0gbmV3IERhdGUoRGF0ZS5VVEMocGFydHNb
MF0sIHBhcnRzWzFdIC0gMSwgcGFydHNbMl0gKyBkZWx0YURheXMpKTsKICAgICAgICBpZiAoZHQu
Z2V0VVRDRnVsbFllYXIoKSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAg
ICAgIHJldHVybiBmbXRZbWQoZHQuZ2V0VVRDRnVsbFllYXIoKSwgZHQuZ2V0VVRDTW9udGgoKSAr
IDEsIGR0LmdldFVUQ0RhdGUoKSk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gYWRkWWVhcnNDbGFt
cGVkKHltZCwgZGVsdGFZZWFycykgewogICAgICAgIGNvbnN0IHBhcnRzID0gcGFyc2VZbWRQYXJ0
cyh5bWQpOwogICAgICAgIGlmICghcGFydHMpIHJldHVybiB5bWQ7CiAgICAgICAgY29uc3Qgbnkg
PSBwYXJ0c1swXSArIGRlbHRhWWVhcnM7CiAgICAgICAgaWYgKG55ID4gRFBfTUFYX1lFQVIpIHJl
dHVybiAnOTk5OS0xMi0zMSc7CiAgICAgICAgY29uc3QgbmQgPSBNYXRoLm1pbihwYXJ0c1syXSwg
ZGF5c0luTW9udGgobnksIHBhcnRzWzFdKSk7CiAgICAgICAgcmV0dXJuIGZtdFltZChueSwgcGFy
dHNbMV0sIG5kKTsKICAgICAgfQogICAgICBmdW5jdGlvbiB5ZWFyUGFnZVN0YXJ0Rm9yKHllYXIp
IHsKICAgICAgICBjb25zdCBjbGFtcGVkID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgubWlu
KERQX01BWF9ZRUFSLCB5ZWFyKSk7CiAgICAgICAgY29uc3Qgc3RhcnQgPSBEUF9NSU5fWUVBUiAr
IE1hdGguZmxvb3IoKGNsYW1wZWQgLSBEUF9NSU5fWUVBUikgLyAxMikgKiAxMjsKICAgICAgICBy
ZXR1cm4gTWF0aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgc3RhcnQpOwogICAgICB9CiAgICAgIGZ1
bmN0aW9uIHBvc2l0aW9uRGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4gfHwgIWRw
LnRhcmdldCkgcmV0dXJuOwogICAgICAgIGNvbnN0IHJlY3QgPSBkcC50YXJnZXQuZ2V0Qm91bmRp
bmdDbGllbnRSZWN0KCk7CiAgICAgICAgY29uc3QgcHcgPSAyOTY7CiAgICAgICAgY29uc3QgcGgg
PSBkcEVsLm9mZnNldEhlaWdodCB8fCAzMjA7CiAgICAgICAgY29uc3QgbGVmdCA9IE1hdGgubWF4
KDEyLCBNYXRoLm1pbih3aW5kb3cuaW5uZXJXaWR0aCAtIHB3IC0gMTIsIHJlY3QubGVmdCkpOwog
ICAgICAgIGNvbnN0IHNwYWNlQmVsb3cgPSB3aW5kb3cuaW5uZXJIZWlnaHQgLSByZWN0LmJvdHRv
bTsKICAgICAgICBjb25zdCB0b3AgPSBzcGFjZUJlbG93ID49IHBoICsgMTAKICAgICAgICAgID8g
cmVjdC5ib3R0b20gKyA2CiAgICAgICAgICA6IE1hdGgubWF4KDEyLCByZWN0LnRvcCAtIHBoIC0g
Nik7CiAgICAgICAgZHBFbC5zdHlsZS5sZWZ0ID0gYCR7TWF0aC5yb3VuZChsZWZ0KX1weGA7CiAg
ICAgICAgZHBFbC5zdHlsZS50b3AgPSBgJHtNYXRoLnJvdW5kKHRvcCl9cHhgOwogICAgICB9CiAg
ICAgIGZ1bmN0aW9uIHJlbmRlckRhdGVQaWNrZXIoKSB7CiAgICAgICAgY29uc3QgdG9kYXlDbiA9
IGdldFRvZGF5Q24oKTsKICAgICAgICBjb25zdCB0UGFydHMgPSBwYXJzZVltZFBhcnRzKHRvZGF5
Q24pIHx8IFsyMDI1LCAxLCAxXTsKICAgICAgICBjb25zdCBbdFksIHRNXSA9IHRQYXJ0czsKICAg
ICAgICBjb25zdCBtaW5BY3RpdmVZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIHRZKTsKICAg
ICAgICBjb25zdCBzZWxWYWwgPSBkcC50YXJnZXQgPyBkcC50YXJnZXQudmFsdWUudHJpbSgpIDog
Jyc7CiAgICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKHNlbFZhbCk7CiAgICAg
ICAgbGV0IGhlYWRIdG1sID0gJyc7CiAgICAgICAgbGV0IGJvZHlIdG1sID0gJyc7CgogICAgICAg
IGlmIChkcC5tb2RlID09PSAneWVhcicpIHsKICAgICAgICAgIGNvbnN0IHN0YXJ0ID0gTWF0aC5t
YXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3Rh
cnQpKTsKICAgICAgICAgIGRwLnllYXJQYWdlU3RhcnQgPSBzdGFydDsKICAgICAgICAgIGNvbnN0
IGVuZCA9IHN0YXJ0ICsgMTE7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGRp
diBjbGFzcz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1p
Y29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEwMCIgdGl0bGU9IuWJjSAxMDAg5bm0
IiAke3N0YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7CqzwvYnV0dG9uPgog
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRh
dGEtZHA9InktMTIiIHRpdGxlPSLkuIrkuIDpobUiICR7c3RhcnQgPD0gRFBfTUlOX1lFQVIgPyAn
ZGlzYWJsZWQnIDogJyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgPHNwYW4gY2xhc3M9ImRwLXJhbmdlLWxhYmVsIj4ke3N0YXJ0feKAkyR7ZW5kfTwvc3Bhbj4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtbmF2LWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0
dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5KzEyIiB0aXRs
ZT0i5LiL5LiA6aG1IiAke2VuZCA+PSBEUF9NQVhfWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+4oC6
PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9
ImJ1dHRvbiIgZGF0YS1kcD0ieSsxMDAiIHRpdGxlPSLlkI4gMTAwIOW5tCIgJHtlbmQgPj0gRFBf
TUFYX1lFQVIgPyAnZGlzYWJsZWQnIDogJyd9PsK7PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2
PmA7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgeSA9IHN0
YXJ0OyB5IDw9IGVuZDsgeSsrKSB7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0geSA8IHRZ
OwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBhcnRzWzBdID09PSB5
OwogICAgICAgICAgICBjb25zdCBpc1RvZGF5ID0geSA9PT0gdFk7CiAgICAgICAgICAgIGNlbGxz
LnB1c2goYDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcn
fSR7aXNTZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXll
YXI9IiR7eX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7eX08L2J1dHRvbj5gKTsK
ICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9ImRwLWdyaWQtNHgz
Ij4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIGlmIChkcC5tb2RlID09
PSAnbW9udGgnKSB7CiAgICAgICAgICBjb25zdCBjYW5QcmV2WWVhciA9IGRwLnZpZXdZZWFyID4g
bWluQWN0aXZlWWVhcjsKICAgICAgICAgIGNvbnN0IGNhbk5leHRZZWFyID0gZHAudmlld1llYXIg
PCBEUF9NQVhfWUVBUjsKICAgICAgICAgIGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1wcmV2IiB0aXRs
ZT0i5LiK5LiA5bm0IiAke2NhblByZXZZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLk8L2J1dHRv
bj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtZHA9InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0
PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJi
dXR0b24iIGRhdGEtZHA9Im15LW5leHQiIHRpdGxlPSLkuIvkuIDlubQiICR7Y2FuTmV4dFllYXIg
PyAnJyA6ICdkaXNhYmxlZCd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBjZWxscyA9
IFtdOwogICAgICAgICAgZm9yIChsZXQgbSA9IDE7IG0gPD0gMTI7IG0rKykgewogICAgICAgICAg
ICBjb25zdCBkaXNhYmxlZCA9IGRwLnZpZXdZZWFyIDwgdFkgfHwgKGRwLnZpZXdZZWFyID09PSB0
WSAmJiBtIDwgdE0pOwogICAgICAgICAgICBjb25zdCBpc1NlbCA9IHNlbFBhcnRzICYmIHNlbFBh
cnRzWzBdID09PSBkcC52aWV3WWVhciAmJiBzZWxQYXJ0c1sxXSA9PT0gbTsKICAgICAgICAgICAg
Y29uc3QgaXNUb2RheSA9IGRwLnZpZXdZZWFyID09PSB0WSAmJiBtID09PSB0TTsKICAgICAgICAg
ICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMtdG9k
YXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24iIGRh
dGEtZHAtbW9udGg9IiR7bX0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7bX3mnIg8
L2J1dHRvbj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYDxkaXYgY2xhc3M9
ImRwLWdyaWQtNHgzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfSBlbHNlIHsK
ICAgICAgICAgIGNvbnN0IGF0TWluTW9udGggPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52aWV3
WWVhciA9PT0gdFkgJiYgZHAudmlld01vbnRoIDw9IHRNKSB8fCAoZHAudmlld1llYXIgPD0gRFBf
TUlOX1lFQVIgJiYgZHAudmlld01vbnRoIDw9IDEpOwogICAgICAgICAgY29uc3QgYXRNYXhNb250
aCA9IGRwLnZpZXdZZWFyID49IERQX01BWF9ZRUFSICYmIGRwLnZpZXdNb250aCA+PSAxMjsKICAg
ICAgICAgIGhlYWRIdG1sID0gYAogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0
biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJtLXByZXYiIHRpdGxlPSLkuIrkuKrmnIgiICR7YXRN
aW5Nb250aCA/ICdkaXNhYmxlZCcgOiAnJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxkaXYg
Y2xhc3M9ImRwLXRpdGxlLWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC10
aXRsZS1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8teWVhciIgdGl0bGU9IumAieaLqeW5
tOS7vSI+JHtkcC52aWV3WWVhcn3lubQ8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJkcC10aXRsZS1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8tbW9udGgiIHRpdGxl
PSLpgInmi6nmnIjku70iPiR7ZHAudmlld01vbnRofeaciDwvYnV0dG9uPgogICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kcD0ibS1uZXh0IiB0aXRsZT0i5LiL5Liq5pyIIiAke2F0TWF4TW9udGggPyAnZGlz
YWJsZWQnIDogJyd9PuKAujwvYnV0dG9uPmA7CiAgICAgICAgICBjb25zdCBmaXJzdERheSA9IG5l
dyBEYXRlKERhdGUuVVRDKGRwLnZpZXdZZWFyLCBkcC52aWV3TW9udGggLSAxLCAxKSkuZ2V0VVRD
RGF5KCk7CiAgICAgICAgICBjb25zdCB0b3RhbERheXMgPSBkYXlzSW5Nb250aChkcC52aWV3WWVh
ciwgZHAudmlld01vbnRoKTsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAgICBm
b3IgKGxldCBpID0gMDsgaSA8IGZpcnN0RGF5OyBpKyspIGNlbGxzLnB1c2goJzxzcGFuPjwvc3Bh
bj4nKTsKICAgICAgICAgIGZvciAobGV0IGQgPSAxOyBkIDw9IHRvdGFsRGF5czsgZCsrKSB7CiAg
ICAgICAgICAgIGNvbnN0IHltZCA9IGZtdFltZChkcC52aWV3WWVhciwgZHAudmlld01vbnRoLCBk
KTsKICAgICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSB5bWQgPCB0b2RheUNuOwogICAgICAgICAg
ICBjb25zdCBpc1RvZGF5ID0geW1kID09PSB0b2RheUNuOwogICAgICAgICAgICBjb25zdCBpc1Nl
bCA9IHltZCA9PT0gc2VsVmFsOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNz
PSJkcC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxl
Y3RlZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1kYXk9IiR7eW1kfSIgJHtkaXNhYmxl
ZCA/ICdkaXNhYmxlZCcgOiAnJ30+JHtkfTwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAg
ICAgYm9keUh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXdlZWtkYXlzIj48c3Bh
bj7ml6U8L3NwYW4+PHNwYW4+5LiAPC9zcGFuPjxzcGFuPuS6jDwvc3Bhbj48c3Bhbj7kuIk8L3Nw
YW4+PHNwYW4+5ZubPC9zcGFuPjxzcGFuPuS6lDwvc3Bhbj48c3Bhbj7lha08L3NwYW4+PC9kaXY+
CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWRheXMiPiR7Y2VsbHMuam9pbignJyl9PC9kaXY+
YDsKICAgICAgICB9CgogICAgICAgIGRwRWwuaW5uZXJIVE1MID0gYAogICAgICAgICAgPGRpdiBj
bGFzcz0iZHAtaGVhZCI+JHtoZWFkSHRtbH08L2Rpdj4KICAgICAgICAgICR7Ym9keUh0bWx9CiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJkcC1mb290Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAt
cXVpY2stZ3JvdXAiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIg
dHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNrPSIzMCI+KzMw5aSpPC9idXR0b24+CiAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAt
cXVpY2s9IjkwIj4rOTDlpKk8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMXkiPisx5bm0PC9idXR0
b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWlj
ay1idG4gY2xlYXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iY2xlYXIiPuawuOS4jei/
h+acnzwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICBwb3NpdGlvbkRhdGVQaWNr
ZXIoKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBvcGVuRGF0ZVBpY2tlcihpbnB1dEVsKSB7CiAg
ICAgICAgY29uc3QgdG9kYXlQYXJ0cyA9IHBhcnNlWW1kUGFydHMoZ2V0VG9kYXlDbigpKSB8fCBb
MjAyNSwgMSwgMV07CiAgICAgICAgY29uc3Qgc2VsUGFydHMgPSBwYXJzZVltZFBhcnRzKGlucHV0
RWwudmFsdWUudHJpbSgpKTsKICAgICAgICBjb25zdCBiYXNlID0gc2VsUGFydHMgfHwgdG9kYXlQ
YXJ0czsKICAgICAgICBkcC50YXJnZXQgPSBpbnB1dEVsOwogICAgICAgIGRwLnZpZXdZZWFyID0g
TWF0aC5tYXgoRFBfTUlOX1lFQVIsIE1hdGgubWluKERQX01BWF9ZRUFSLCBiYXNlWzBdKSk7CiAg
ICAgICAgZHAudmlld01vbnRoID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMTIsIGJhc2VbMV0pKTsK
ICAgICAgICBkcC55ZWFyUGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7
CiAgICAgICAgZHAubW9kZSA9ICdkYXknOwogICAgICAgIGRwLm9wZW4gPSB0cnVlOwoKICAgICAg
ICBjb25zdCBob3N0ID0gaW5wdXRFbC5jbG9zZXN0KCdkaWFsb2cnKSB8fCBkb2N1bWVudC5ib2R5
OwogICAgICAgIGlmIChkcE1hc2sucGFyZW50Tm9kZSAhPT0gaG9zdCkgaG9zdC5hcHBlbmRDaGls
ZChkcE1hc2spOwogICAgICAgIGlmIChkcEVsLnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBw
ZW5kQ2hpbGQoZHBFbCk7CiAgICAgICAgZHBNYXNrLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAg
ICAgICBkcEVsLmNsYXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICByZW5kZXJEYXRlUGlja2Vy
KCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gY2xvc2VEYXRlUGlja2VyKCkgewogICAgICAgIGlm
ICghZHAub3BlbikgcmV0dXJuOwogICAgICAgIGRwLm9wZW4gPSBmYWxzZTsKICAgICAgICBkcC50
YXJnZXQgPSBudWxsOwogICAgICAgIGRwTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAg
ICAgICAgZHBFbC5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgIH0KCiAgICAgIGRwTWFz
ay5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGNsb3NlRGF0ZVBpY2tlcik7CiAgICAgIHdpbmRv
dy5hZGRFdmVudExpc3RlbmVyKCdyZXNpemUnLCBwb3NpdGlvbkRhdGVQaWNrZXIpOwogICAgICBk
cEVsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0g
ZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4gfHwgYnRuLmRpc2Fi
bGVkKSByZXR1cm47CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwKSB7CiAgICAgICAgICBjb25z
dCBhY3QgPSBidG4uZGF0YXNldC5kcDsKICAgICAgICAgIGlmIChhY3QgPT09ICd0by15ZWFyJykg
eyBkcC55ZWFyUGFnZVN0YXJ0ID0geWVhclBhZ2VTdGFydEZvcihkcC52aWV3WWVhcik7IGRwLm1v
ZGUgPSAneWVhcic7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3RvLW1vbnRoJykgeyBk
cC5tb2RlID0gJ21vbnRoJzsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneS0xMDAnKSB7
IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFy
dCAtIDEwMCk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTInKSB7IGRwLnllYXJQ
YWdlU3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAueWVhclBhZ2VTdGFydCAtIDEyKTsg
fQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneSsxMicpIHsgZHAueWVhclBhZ2VTdGFydCA9
IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMik7IH0KICAg
ICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3krMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0
aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgZHAueWVhclBhZ2VTdGFydCArIDEwMCk7IH0KICAgICAg
ICAgIGVsc2UgaWYgKGFjdCA9PT0gJ215LXByZXYnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5tYXgo
RFBfTUlOX1lFQVIsIGRwLnZpZXdZZWFyIC0gMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9
PT0gJ215LW5leHQnKSB7IGRwLnZpZXdZZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZp
ZXdZZWFyICsgMSk7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ20tcHJldicpIHsKICAg
ICAgICAgICAgaWYgKGRwLnZpZXdNb250aCA9PT0gMSkgeyBkcC52aWV3WWVhciA9IE1hdGgubWF4
KERQX01JTl9ZRUFSLCBkcC52aWV3WWVhciAtIDEpOyBkcC52aWV3TW9udGggPSAxMjsgfQogICAg
ICAgICAgICBlbHNlIGRwLnZpZXdNb250aCAtPSAxOwogICAgICAgICAgfSBlbHNlIGlmIChhY3Qg
PT09ICdtLW5leHQnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEyKSB7IGRw
LnZpZXdZZWFyID0gTWF0aC5taW4oRFBfTUFYX1lFQVIsIGRwLnZpZXdZZWFyICsgMSk7IGRwLnZp
ZXdNb250aCA9IDE7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggKz0gMTsKICAgICAg
ICAgIH0KICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAg
ICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwWWVhcikgewogICAgICAgICAgZHAudmll
d1llYXIgPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHBZZWFyKTsKICAgICAgICAgIGRwLm1vZGUgPSAn
bW9udGgnOwogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwog
ICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBNb250aCkgewogICAgICAgICAgZHAu
dmlld01vbnRoID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRwTW9udGgpOwogICAgICAgICAgZHAubW9k
ZSA9ICdkYXknOwogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBEYXkpIHsKICAgICAgICAgIGlm
IChkcC50YXJnZXQpIGRwLnRhcmdldC52YWx1ZSA9IGJ0bi5kYXRhc2V0LmRwRGF5OwogICAgICAg
ICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGlmIChidG4uZGF0YXNldC5kcFF1aWNrKSB7CiAgICAgICAgICBjb25zdCBxID0gYnRuLmRhdGFz
ZXQuZHBRdWljazsKICAgICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAg
ICAgICBpZiAoZHAudGFyZ2V0KSB7CiAgICAgICAgICAgIGlmIChxID09PSAnY2xlYXInKSBkcC50
YXJnZXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzMwJykgZHAudGFy
Z2V0LnZhbHVlID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgMzApOwogICAgICAgICAgICBlbHNl
IGlmIChxID09PSAnOTAnKSBkcC50YXJnZXQudmFsdWUgPSBhZGREYXlzQ2xhbXBlZCh0b2RheUNu
LCA5MCk7CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICcxeScpIGRwLnRhcmdldC52YWx1ZSA9
IGFkZFllYXJzQ2xhbXBlZCh0b2RheUNuLCAxKTsKICAgICAgICAgIH0KICAgICAgICAgIGNsb3Nl
RGF0ZVBpY2tlcigpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBbJyNkLWV4cCcsICcjYy1l
eHAnXS5mb3JFYWNoKHNlbCA9PiB7CiAgICAgICAgY29uc3QgZWwgPSAkKHNlbCk7CiAgICAgICAg
ZWwuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBvcGVuRGF0ZVBpY2tlcihlbCkpOwog
ICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICAgIGlm
IChlLmtleSA9PT0gJ0VudGVyJyB8fCBlLmtleSA9PT0gJyAnKSB7CiAgICAgICAgICAgIGUucHJl
dmVudERlZmF1bHQoKTsKICAgICAgICAgICAgb3BlbkRhdGVQaWNrZXIoZWwpOwogICAgICAgICAg
fQogICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgIGNyZWF0ZURpYWxvZy5hZGRFdmVudExpc3Rl
bmVyKCdjYW5jZWwnLCBlID0+IHsKICAgICAgICBpZiAoc3RhdGUuYnVzeSkgeyBlLnByZXZlbnRE
ZWZhdWx0KCk7IHJldHVybjsgfQogICAgICAgIGlmIChkcC5vcGVuKSB7CiAgICAgICAgICBlLnBy
ZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAg
ICAgIH0pOwogICAgICBbZGVsZXRlRGlhbG9nLCByZXNldERpYWxvZ10uZm9yRWFjaChkbGcgPT4g
ewogICAgICAgIGRsZy5hZGRFdmVudExpc3RlbmVyKCdjYW5jZWwnLCBlID0+IHsKICAgICAgICAg
IGlmIChzdGF0ZS5idXN5KSBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgfSk7CiAgICAgIH0p
OwogICAgICBjcmVhdGVEaWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2xvc2UnLCBjbG9zZURhdGVQ
aWNrZXIpOwoKICAgICAgZHJhd2VyTWFzay5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+
IHsgaWYgKCFzdGF0ZS5idXN5KSBjbG9zZURyYXdlcigpOyB9KTsKICAgICAgJCgnI2QtY2xvc2Un
KS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgaWYgKCFzdGF0ZS5idXN5KSBjbG9z
ZURyYXdlcigpOyB9KTsKICAgICAgJCgnI2QtZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCAoKSA9PiB7ICQoJyNkLWV4cCcpLnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigp
OyB9KTsKICAgICAgZG9jdW1lbnQuYWRkRXZlbnRMaXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewog
ICAgICAgIGlmIChlLmtleSA9PT0gJ0VzY2FwZScpIHsKICAgICAgICAgIGlmIChkcC5vcGVuKSB7
CiAgICAgICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICAgICAgY2xvc2VEYXRlUGlj
a2VyKCk7CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIGlmICghc3Rh
dGUuYnVzeSAmJiBzdGF0ZS5kcmF3ZXJVc2VyICE9PSBudWxsICYmICFyZXNldERpYWxvZy5vcGVu
ICYmICFkZWxldGVEaWFsb2cub3BlbiAmJiAhcmVzZXRSZXN1bHREaWFsb2cub3BlbikgewogICAg
ICAgICAgICBjbG9zZURyYXdlcigpOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgfSk7Cgog
ICAgICBmdW5jdGlvbiBwYXJzZU1icHNJbnB1dChyYXcpIHsKICAgICAgICBjb25zdCBzID0gU3Ry
aW5nKHJhdyA/PyAnJykudHJpbSgpOwogICAgICAgIGlmICghcykgcmV0dXJuIDA7CiAgICAgICAg
aWYgKCEvXlxkKyQvLnRlc3QocykpIHJldHVybiBudWxsOwogICAgICAgIGNvbnN0IG4gPSBOdW1i
ZXIocyk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNTYWZlSW50ZWdlcihuKSB8fCBuIDwgMCB8fCBu
ID4gMTAwMDAwKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gbjsKICAgICAgfQoKICAgICAg
JCgnI2RyYXdlci1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7
CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51
c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAg
aWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgbGV0IHBheWxvYWQ7CiAgICAgICAgaWYgKHVzZXIu
aXNfYWRtaW4pIHsKICAgICAgICAgIHBheWxvYWQgPSB7CiAgICAgICAgICAgIG5vdGU6ICQoJyNk
LW5vdGUnKS52YWx1ZS50cmltKCksCiAgICAgICAgICAgIHN1Yl9tb2RlOiAkKCcjZC1tb2RlJyku
dmFsdWUKICAgICAgICAgIH07CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGNvbnN0IGV4cGly
ZXNBdCA9ICQoJyNkLWV4cCcpLnZhbHVlLnRyaW0oKTsKICAgICAgICAgIGlmIChleHBpcmVzQXQg
JiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgICAg
dG9hc3QoJ+WIsOacn+aXpeacn+agvOW8j+S4jeato+ehru+8jOivt+i+k+WFpSA0IOS9jeW5tOS7
ve+8iFlZWVktTU0tRETvvIknLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAg
fQogICAgICAgICAgY29uc3QgcXVvdGFHYiA9IE51bWJlcigkKCcjZC1xdW90YScpLnZhbHVlKTsK
ICAgICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhR2IpIHx8IHF1b3RhR2IgPCAwKSB7
CiAgICAgICAgICAgIHRvYXN0KCfmtYHph4/pmZDpop3lv4XpobvkuLrkuI3lsI/kuo4gMCDnmoTm
lbDlrZcnLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgfQogICAgICAgICAg
Y29uc3QgZG93bk1icHMgPSBwYXJzZU1icHNJbnB1dCgkKCcjZC1kb3duLW1icHMnKS52YWx1ZSk7
CiAgICAgICAgICBjb25zdCB1cE1icHMgPSBwYXJzZU1icHNJbnB1dCgkKCcjZC11cC1tYnBzJyku
dmFsdWUpOwogICAgICAgICAgaWYgKGRvd25NYnBzID09PSBudWxsIHx8IHVwTWJwcyA9PT0gbnVs
bCkgewogICAgICAgICAgICB0b2FzdCgn572R6YCf5LiK6ZmQ6K+35aGr5YaZIDDigJMxMDAwMDAg
5LmL6Ze055qE5pW05pWw77yIMCDooajnpLrkuI3pmZDpgJ/vvIknLCB0cnVlKTsKICAgICAgICAg
ICAgcmV0dXJuOwogICAgICAgICAgfQogICAgICAgICAgcGF5bG9hZCA9IHsKICAgICAgICAgICAg
cXVvdGFfZ2I6IHF1b3RhR2IsCiAgICAgICAgICAgIG5vdGU6ICQoJyNkLW5vdGUnKS52YWx1ZS50
cmltKCksCiAgICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAgICAgc3Vi
X21vZGU6ICQoJyNkLW1vZGUnKS52YWx1ZSwKICAgICAgICAgICAgcHJpb3JpdHk6ICQoJyNkLXBy
aW9yaXR5JykudmFsdWUgPT09ICd2aXAnID8gJ3ZpcCcgOiAnc3RhbmRhcmQnLAogICAgICAgICAg
ICBkb3duX21icHM6IGRvd25NYnBzLAogICAgICAgICAgICB1cF9tYnBzOiB1cE1icHMsCiAgICAg
ICAgICAgIGFzc2lnbmVkX2lwczogcmVhZElwUGlja2VyKCQoJyNkLWlwLWxpc3QnKSkKICAgICAg
ICAgIH07CiAgICAgICAgfQogICAgICAgIGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMv
JHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3Byb2ZpbGVgLAogICAgICAgICAg
J1BBVENIJywKICAgICAgICAgIHBheWxvYWQsCiAgICAgICAgICBg5bey5pu05pawICR7dXNlci51
c2VybmFtZX0g55qE6LWE5paZYCwKICAgICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjZC1z
YXZlJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJywKICAgICAgICAg
ICAgb3ZlcmxheUNvbnRhaW5lcjogZHJhd2VyLAogICAgICAgICAgICBsb2FkaW5nVGl0bGU6ICfm
raPlnKjkv53lrZjotYTmlpnigKYnLAogICAgICAgICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo5YaZ
5YWl5pWw5o2u5bqT5bm25pu05paw55So5oi36K6i6ZiFJywKICAgICAgICAgICAgc3VjY2Vzc1Rp
dGxlOiAn6LWE5paZ5bey5L+d5a2YJywKICAgICAgICAgICAgb25TdWNjZXNzOiAoKSA9PiBjbG9z
ZURyYXdlcigpCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAkKCcjZC10
b2dnbGUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAg
ICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0
ZS5kcmF3ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIgfHwgdXNlci5pc19hZG1pbikgcmV0dXJu
OwogICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0gIXVzZXIuZW5hYmxlZDsKICAgICAgICBjb25z
dCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9u
ZW50KHVzZXIudXNlcm5hbWUpfS9zdGF0dXNgLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAg
IHsgZW5hYmxlZDogbmV4dEVuYWJsZWQgfSwKICAgICAgICAgIGDnlKjmiLcgJHt1c2VyLnVzZXJu
YW1lfSDlt7Ike25leHRFbmFibGVkID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gLAogICAgICAgICAg
ewogICAgICAgICAgICBidG46ICQoJyNkLXRvZ2dsZS1idG4nKSwKICAgICAgICAgICAgbG9hZGlu
Z1RleHQ6IG5leHRFbmFibGVkID8gJ+WQr+eUqOS4reKApicgOiAn5YGc55So5Lit4oCmJwogICAg
ICAgICAgfQogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgewogICAgICAgICAgY29uc3QgdXBk
YXRlZCA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSB1c2VyLnVzZXJuYW1l
KTsKICAgICAgICAgIGlmICh1cGRhdGVkKSAkKCcjZC10b2dnbGUtYnRuJykudGV4dENvbnRlbnQg
PSB1cGRhdGVkLmVuYWJsZWQgPyAn5YGc55So6K+l55So5oi3JyA6ICflkK/nlKjor6XnlKjmiLcn
OwogICAgICAgIH0KICAgICAgfSk7CgogICAgICAkKCcjZC1yZXNldC1idG4nKS5hZGRFdmVudExp
c3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMu
ZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICgh
dXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgJCgnI3Jlc2V0LWNvcHknKS50
ZXh0Q29udGVudCA9IGDnoa7orqTph43nva4gJHt1c2VyLnVzZXJuYW1lfSDnmoTorqLpmIXlnLDl
nYDkuI7oioLngrnlr4bnoIHlkJfvvJ/ph43nva7lkI7ml6forqLpmIXpk77mjqXlkozml6flr4bn
oIHlsIbnq4vljbPlpLHmlYjvvIzlt7Lov57mjqXorr7lpIfkvJrpqazkuIrmlq3nvZHjgIJgOwog
ICAgICAgIHJlc2V0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNyZXNl
dC1jb25maXJtJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAg
ICAgY29uc3QgdXNlcm5hbWUgPSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5h
bWUpIHJldHVybjsKICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5j
b2RlVVJJQ29tcG9uZW50KHVzZXJuYW1lKX0vcmVzZXQtY3JlZGVudGlhbHNgLAogICAgICAgICAg
J1BPU1QnLAogICAgICAgICAge30sCiAgICAgICAgICAnJywKICAgICAgICAgIHsKICAgICAgICAg
ICAgYnRuOiAkKCcjcmVzZXQtY29uZmlybScpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+mH
jee9ruS4reKApicsCiAgICAgICAgICAgIG92ZXJsYXlDb250YWluZXI6IHJlc2V0RGlhbG9nLAog
ICAgICAgICAgICBsb2FkaW5nVGl0bGU6ICfmraPlnKjph43nva7lh63mja7igKYnLAogICAgICAg
ICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo6L2u5o2i6K6i6ZiF5Luk54mM5LiO6IqC54K55a+G56CB
JywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn5Yet5o2u5bey6YeN572uJywKICAgICAgICAg
ICAgb25TdWNjZXNzOiBhc3luYyByZXMgPT4gewogICAgICAgICAgICAgIGF3YWl0IHNtb290aENs
b3NlRGlhbG9nKHJlc2V0RGlhbG9nKTsKICAgICAgICAgICAgICBzdGF0ZS5yZXNldFJlc3VsdFVy
bCA9IHJlcy5zdWJzY3JpcHRpb24gfHwgJyc7CiAgICAgICAgICAgICAgJCgnI3Jlc2V0LXJlc3Vs
dC1jb3B5JykudGV4dENvbnRlbnQgPSBg5bey6YeN572uICR7dXNlcm5hbWV9IOeahOiuoumYheWc
sOWdgOS4juiKgueCueWvhuegge+8jOaXp+WHreivgeW3sueri+WNs+WkseaViOOAgmA7CiAgICAg
ICAgICAgICAgJCgnI3Jlc2V0LXJlc3VsdC11cmwnKS50ZXh0Q29udGVudCA9IHN0YXRlLnJlc2V0
UmVzdWx0VXJsOwogICAgICAgICAgICAgIGlmIChzdGF0ZS5yZXNldFJlc3VsdFVybCkgewogICAg
ICAgICAgICAgICAgYXdhaXQgY29weVRleHQoc3RhdGUucmVzZXRSZXN1bHRVcmwsIGAke3VzZXJu
YW1lfSDnmoTmlrDorqLpmIXlnLDlnYDlt7Loh6rliqjlpI3liLZgKTsKICAgICAgICAgICAgICB9
IGVsc2UgewogICAgICAgICAgICAgICAgdG9hc3QoYCR7dXNlcm5hbWV9IOeahOiuoumYheS4juWv
hueggeW3sumHjee9rmApOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgICByZXNldFJlc3Vs
dERpYWxvZy5zaG93TW9kYWwoKTsKICAgICAgICAgICAgfQogICAgICAgICAgfQogICAgICAgICk7
CiAgICAgIH0pOwoKICAgICAgJCgnI3Jlc2V0LXJlc3VsdC1jb3B5LWJ0bicpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGlmIChzdGF0ZS5yZXNldFJlc3VsdFVybCkg
Y29weVRleHQoc3RhdGUucmVzZXRSZXN1bHRVcmwsICfmlrDorqLpmIXlnLDlnYDlt7LlpI3liLYn
KTsKICAgICAgfSk7CgogICAgICAkKCcjZC1kZWxldGUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9
PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIgfHwg
dXNlci5pc19hZG1pbikgcmV0dXJuOwogICAgICAgICQoJyNkZWxldGUtY29weScpLnRleHRDb250
ZW50ID0gYOWIoOmZpCAke3VzZXIudXNlcm5hbWV9IOWQju+8jOWFtuiuoumYheWcsOWdgOWSjCBI
eXN0ZXJpYTIgLyBUVUlDIOWHreaNruWwhueri+WNs+WkseaViO+8jOatpOaTjeS9nOS4jeWPr+aS
pOmUgOOAgmA7CiAgICAgICAgZGVsZXRlRGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAg
ICAgICQoJyNkZWxldGUtY29uZmlybScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMg
KCkgPT4gewogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gc3RhdGUuZHJhd2VyVXNlcjsKICAgICAg
ICBpZiAoIXVzZXJuYW1lKSByZXR1cm47CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAg
YC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9YCwKICAgICAgICAgICdERUxF
VEUnLAogICAgICAgICAgdW5kZWZpbmVkLAogICAgICAgICAgYOeUqOaItyAke3VzZXJuYW1lfSDl
t7LliKDpmaRgLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNkZWxldGUtY29uZmly
bScpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+WIoOmZpOS4reKApicsCiAgICAgICAgICAg
IG92ZXJsYXlDb250YWluZXI6IGRlbGV0ZURpYWxvZywKICAgICAgICAgICAgbG9hZGluZ1RpdGxl
OiBg5q2j5Zyo5Yig6ZmkICR7dXNlcm5hbWV94oCmYCwKICAgICAgICAgICAgbG9hZGluZ1N1Yjog
J+ato+WcqOa4heeQhuaVsOaNruW6k+iusOW9leW5tuWbnuaUtuerr+WPoycsCiAgICAgICAgICAg
IHN1Y2Nlc3NUaXRsZTogJ+eUqOaIt+W3suWIoOmZpCcsCiAgICAgICAgICAgIG9uU3VjY2Vzczog
YXN5bmMgKCkgPT4gewogICAgICAgICAgICAgIGF3YWl0IHNtb290aENsb3NlRGlhbG9nKGRlbGV0
ZURpYWxvZyk7CiAgICAgICAgICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICAgICAgfQogICAg
ICAgICAgfQogICAgICAgICk7CiAgICAgIH0pOwoKICAgICAgLyogQ2FyZCAmIFRhYmxlIENsaWNr
IERlbGVnYXRpb24gKi8KICAgICAgZnVuY3Rpb24gaGFuZGxlVXNlckFjdGlvbihlKSB7CiAgICAg
ICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtYWN0aW9uXScpOwogICAgICAg
IGlmICghYnRuKSByZXR1cm47CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQo
dSA9PiB1LnVzZXJuYW1lID09PSBidG4uZGF0YXNldC51c2VyKTsKICAgICAgICBpZiAoIXVzZXIp
IHJldHVybjsKICAgICAgICBpZiAoYnRuLmRhdGFzZXQuYWN0aW9uID09PSAnY29weScpIHsKICAg
ICAgICAgIGNvcHlUZXh0KHVzZXIuc3Vic2NyaXB0aW9uLCBgJHt1c2VyLnVzZXJuYW1lfSDnmoTo
rqLpmIXlnLDlnYDlt7LlpI3liLZgKTsKICAgICAgICB9IGVsc2UgaWYgKGJ0bi5kYXRhc2V0LmFj
dGlvbiA9PT0gJ21hbmFnZScpIHsKICAgICAgICAgIG9wZW5EcmF3ZXIodXNlcik7CiAgICAgICAg
fQogICAgICB9CiAgICAgIGFkbWluWm9uZS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGhhbmRs
ZVVzZXJBY3Rpb24pOwogICAgICBjYXJkc0JveC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGhh
bmRsZVVzZXJBY3Rpb24pOwogICAgICB0YWJsZUJvZHkuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCBoYW5kbGVVc2VyQWN0aW9uKTsKCiAgICAgIC8qIENyZWF0ZSBVc2VyIERpYWxvZyAqLwogICAg
ICAkJCgnLnByZXNldC1yb3dbZGF0YS1zcGVlZC10YXJnZXRdJykuZm9yRWFjaChyb3cgPT4gewog
ICAgICAgIHJvdy5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgICAgY29u
c3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnLnByZXNldC1jaGlwJyk7CiAgICAgICAgICBpZiAo
IWJ0bikgcmV0dXJuOwogICAgICAgICAgY29uc3QgcHJlZml4ID0gcm93LmRhdGFzZXQuc3BlZWRU
YXJnZXQ7CiAgICAgICAgICBjb25zdCBkb3duRWwgPSAkKGAjJHtwcmVmaXh9LWRvd24tbWJwc2Ap
OwogICAgICAgICAgY29uc3QgdXBFbCA9ICQoYCMke3ByZWZpeH0tdXAtbWJwc2ApOwogICAgICAg
ICAgaWYgKGRvd25FbCkgZG93bkVsLnZhbHVlID0gYnRuLmRhdGFzZXQuZG93biB8fCAnMCc7CiAg
ICAgICAgICBpZiAodXBFbCkgdXBFbC52YWx1ZSA9IGJ0bi5kYXRhc2V0LnVwIHx8ICcwJzsKICAg
ICAgICB9KTsKICAgICAgfSk7CgogICAgICAkKCcjYWRkLXVzZXItYnRuJykuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgJCgnI2MtdXNlcm5hbWUnKS52YWx1ZSA9ICcn
OwogICAgICAgICQoJyNjLXF1b3RhJykudmFsdWUgPSAnMTAwJzsKICAgICAgICAkKCcjYy1ub3Rl
JykudmFsdWUgPSAnJzsKICAgICAgICAkKCcjYy1tb2RlJykudmFsdWUgPSAnY2FtcHVzJzsKICAg
ICAgICAkKCcjYy1wcmlvcml0eScpLnZhbHVlID0gJ3N0YW5kYXJkJzsKICAgICAgICAkKCcjYy1l
eHAnKS52YWx1ZSA9ICcnOwogICAgICAgICQoJyNjLWRvd24tbWJwcycpLnZhbHVlID0gJzAnOwog
ICAgICAgICQoJyNjLXVwLW1icHMnKS52YWx1ZSA9ICcwJzsKICAgICAgICByZW5kZXJJcFBpY2tl
cigkKCcjYy1pcC1saXN0JyksIFtdKTsKICAgICAgICBjcmVhdGVEaWFsb2cuc2hvd01vZGFsKCk7
CiAgICAgICAgJCgnI2MtdXNlcm5hbWUnKS5mb2N1cygpOwogICAgICB9KTsKICAgICAgJCgnI2Mt
ZXhwLWNsZWFyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7ICQoJyNjLWV4cCcp
LnZhbHVlID0gJyc7IGNsb3NlRGF0ZVBpY2tlcigpOyB9KTsKICAgICAgJCgnI2NyZWF0ZS1mb3Jt
JykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2
ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gJCgnI2MtdXNlcm5hbWUnKS52
YWx1ZS50cmltKCk7CiAgICAgICAgY29uc3QgZXhwaXJlc0F0ID0gJCgnI2MtZXhwJykudmFsdWUu
dHJpbSgpOwogICAgICAgIGlmIChleHBpcmVzQXQgJiYgIS9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50
ZXN0KGV4cGlyZXNBdCkpIHsKICAgICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3m
raPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAg
ICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHF1b3RhR2IgPSBOdW1iZXIo
JCgnI2MtcXVvdGEnKS52YWx1ZSk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocXVvdGFH
YikgfHwgcXVvdGFHYiA8IDApIHsKICAgICAgICAgIHRvYXN0KCfmtYHph4/pmZDpop3lv4Xpobvk
uLrkuI3lsI/kuo4gMCDnmoTmlbDlrZcnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CiAgICAgICAgY29uc3QgZG93bk1icHMgPSBwYXJzZU1icHNJbnB1dCgkKCcjYy1kb3duLW1i
cHMnKS52YWx1ZSk7CiAgICAgICAgY29uc3QgdXBNYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2Mt
dXAtbWJwcycpLnZhbHVlKTsKICAgICAgICBpZiAoZG93bk1icHMgPT09IG51bGwgfHwgdXBNYnBz
ID09PSBudWxsKSB7CiAgICAgICAgICB0b2FzdCgn572R6YCf5LiK6ZmQ6K+35aGr5YaZIDDigJMx
MDAwMDAg5LmL6Ze055qE5pW05pWw77yIMCDooajnpLrkuI3pmZDpgJ/vvIknLCB0cnVlKTsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcGF5bG9hZCA9IHsKICAgICAg
ICAgIHVzZXJuYW1lLAogICAgICAgICAgcXVvdGFfZ2I6IHF1b3RhR2IsCiAgICAgICAgICBub3Rl
OiAkKCcjYy1ub3RlJykudmFsdWUudHJpbSgpLAogICAgICAgICAgZXhwaXJlc19hdDogZXhwaXJl
c0F0LAogICAgICAgICAgc3ViX21vZGU6ICQoJyNjLW1vZGUnKS52YWx1ZSwKICAgICAgICAgIHBy
aW9yaXR5OiAkKCcjYy1wcmlvcml0eScpLnZhbHVlID09PSAndmlwJyA/ICd2aXAnIDogJ3N0YW5k
YXJkJywKICAgICAgICAgIGRvd25fbWJwczogZG93bk1icHMsCiAgICAgICAgICB1cF9tYnBzOiB1
cE1icHMsCiAgICAgICAgICBhc3NpZ25lZF9pcHM6IHJlYWRJcFBpY2tlcigkKCcjYy1pcC1saXN0
JykpCiAgICAgICAgfTsKICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3VzZXJzJywK
ICAgICAgICAgICdQT1NUJywKICAgICAgICAgIHBheWxvYWQsCiAgICAgICAgICBg55So5oi3ICR7
dXNlcm5hbWV9IOW3suWIm+W7umAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2Mt
c3VibWl0JyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5Yib5bu65Lit4oCmJywKICAgICAg
ICAgICAgb3ZlcmxheUNvbnRhaW5lcjogY3JlYXRlRGlhbG9nLAogICAgICAgICAgICBsb2FkaW5n
VGl0bGU6IGDmraPlnKjliJvlu7ogJHt1c2VybmFtZX3igKZgLAogICAgICAgICAgICBsb2FkaW5n
U3ViOiAn5q2j5Zyo5YaZ5YWl5pWw5o2u5bqT5bm255Sf5oiQ5Y+M5Y2P6K6u6IqC54K55LiO6K6i
6ZiFJywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So5oi35bey5Yib5bu6JywKICAgICAg
ICAgICAgb25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAgICAgICAgICAgYXdhaXQgc21vb3Ro
Q2xvc2VEaWFsb2coY3JlYXRlRGlhbG9nKTsKICAgICAgICAgICAgfQogICAgICAgICAgfQogICAg
ICAgICk7CiAgICAgIH0pOwoKICAgICAgLyogRGlhbG9nIGNsb3NlIGJ1dHRvbnMgKi8KICAgICAg
JCQoJ1tkYXRhLWNsb3NlXScpLmZvckVhY2goYnRuID0+IHsKICAgICAgICBidG4uYWRkRXZlbnRM
aXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJu
OwogICAgICAgICAgY29uc3QgZGxnID0gJChgIyR7YnRuLmRhdGFzZXQuY2xvc2V9YCk7CiAgICAg
ICAgICBpZiAoZGxnICYmIGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsKICAgICAgICB9KTsKICAgICAg
fSk7CgogICAgICAvKiBTZXR0aW5ncyBGb3JtICovCiAgICAgIGZ1bmN0aW9uIHN5bmNBdXRvRGlz
YWJsZVN3aXRjaCgpIHsKICAgICAgICBjb25zdCBzdyA9ICQoJyNzZXQtYXV0by1kaXNhYmxlJyk7
CiAgICAgICAgc3cuY2xhc3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0ZS5hdXRvRGlzYWJsZSk7CiAg
ICAgICAgc3cuc2V0QXR0cmlidXRlKCdhcmlhLWNoZWNrZWQnLCBTdHJpbmcoc3RhdGUuYXV0b0Rp
c2FibGUpKTsKICAgICAgfQogICAgICAkKCcjc2V0LWF1dG8tZGlzYWJsZScpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gIXN0YXRl
LmF1dG9EaXNhYmxlOwogICAgICAgIHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOwogICAgICAg
IHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICB9KTsKICAgICAgJCgnI3NldC1xdW90YS10
YicpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4geyBzdGF0ZS5zZXR0aW5nc0RpcnR5
ID0gdHJ1ZTsgfSk7CiAgICAgICQoJyNzZXQtcmVzZXQtZGF5JykuYWRkRXZlbnRMaXN0ZW5lcign
aW5wdXQnLCAoKSA9PiB7IHN0YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOyB9KTsKCiAgICAgICQo
JyNzZXR0aW5ncy1mb3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7
CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHF1b3RhVGIgPSBOdW1i
ZXIoJCgnI3NldC1xdW90YS10YicpLnZhbHVlKTsKICAgICAgICBjb25zdCByZXNldERheVJhdyA9
ICQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUudHJpbSgpOwogICAgICAgIGNvbnN0IHJlc2V0RGF5
ID0gL15cZCskLy50ZXN0KHJlc2V0RGF5UmF3KSA/IE51bWJlcihyZXNldERheVJhdykgOiBOYU47
CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocXVvdGFUYikgfHwgcXVvdGFUYiA8PSAwKSB7
CiAgICAgICAgICB0b2FzdCgn5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ5b+F6aG75aSn5LqOIDAn
LCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKCFOdW1iZXIu
aXNJbnRlZ2VyKHJlc2V0RGF5KSB8fCByZXNldERheSA8IDEgfHwgcmVzZXREYXkgPiAzMSkgewog
ICAgICAgICAgdG9hc3QoJ+i0puWNlemHjee9ruaXpeW/hemhu+S4uiAx4oCTMzEg5LmL6Ze055qE
5pW05pWwJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0
IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgICcvc2VydmVyLXF1b3RhJywKICAgICAgICAg
ICdQQVRDSCcsCiAgICAgICAgICB7CiAgICAgICAgICAgIHF1b3RhX3RiOiBxdW90YVRiLAogICAg
ICAgICAgICBiaWxsaW5nX3Jlc2V0X2RheTogcmVzZXREYXksCiAgICAgICAgICAgIGF1dG9fZGlz
YWJsZV9vdmVyX3F1b3RhOiBzdGF0ZS5hdXRvRGlzYWJsZQogICAgICAgICAgfSwKICAgICAgICAg
ICfotKbljZXkuI7phY3pop3orr7nva7lt7Lkv53lrZgnLAogICAgICAgICAgewogICAgICAgICAg
ICBidG46ICQoJyNzZXR0aW5ncy1zdWJtaXQnKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfk
v53lrZjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSBzdGF0
ZS5zZXR0aW5nc0RpcnR5ID0gZmFsc2U7CiAgICAgIH0pOwoKICAgICAgLyogUW9TIFNldHRpbmdz
IEZvcm0gKi8KICAgICAgZnVuY3Rpb24gc3luY1Fvc1N3aXRjaCgpIHsKICAgICAgICBjb25zdCBz
dyA9ICQoJyNzZXQtcW9zLWVuYWJsZWQnKTsKICAgICAgICBpZiAoIXN3KSByZXR1cm47CiAgICAg
ICAgc3cuY2xhc3NMaXN0LnRvZ2dsZSgnb24nLCBzdGF0ZS5xb3NFbmFibGVkKTsKICAgICAgICBz
dy5zZXRBdHRyaWJ1dGUoJ2FyaWEtY2hlY2tlZCcsIFN0cmluZyhzdGF0ZS5xb3NFbmFibGVkKSk7
CiAgICAgIH0KICAgICAgZnVuY3Rpb24gc3luY1Fvc1Byb2ZpbGVCdXR0b25zKCkgewogICAgICAg
ICQkKCcjcW9zLXByb2ZpbGVzIGJ1dHRvbltkYXRhLXFvcy1wcm9maWxlXScpLmZvckVhY2goYnRu
ID0+IHsKICAgICAgICAgIGJ0bi5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBidG4uZGF0YXNl
dC5xb3NQcm9maWxlID09PSBzdGF0ZS5xb3NQcm9maWxlKTsKICAgICAgICB9KTsKICAgICAgfQog
ICAgICBmdW5jdGlvbiBzeW5jUW9zVmlzdWFscygpIHsKICAgICAgICBjb25zdCBiYWRnZSA9ICQo
JyNxb3MtdGMtYmFkZ2UnKTsKICAgICAgICBpZiAoYmFkZ2UpIHsKICAgICAgICAgIGlmIChzdGF0
ZS50Y1N1cHBvcnRlZCkgewogICAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZ29v
ZCc7CiAgICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+WGheaguCB0YyDlt7LlsLHnu6on
OwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdl
IHdhcm4nOwogICAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfku4XmlK/mjIEgSHkyIOWN
j+iurumZkOmAnyc7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIGNvbnN0IHcgPSBzdGF0
ZS5xb3NXZWlnaHRzIHx8IHsgYWRtaW46IDQ1LCB2aXA6IDM1LCBzdGFuZGFyZDogMjAgfTsKICAg
ICAgICBjb25zdCBhID0gTWF0aC5tYXgoMCwgTnVtYmVyKHcuYWRtaW4gfHwgNDUpKTsKICAgICAg
ICBjb25zdCB2ID0gTWF0aC5tYXgoMCwgTnVtYmVyKHcudmlwIHx8IDM1KSk7CiAgICAgICAgY29u
c3QgcyA9IE1hdGgubWF4KDAsIE51bWJlcih3LnN0YW5kYXJkIHx8IDIwKSk7CiAgICAgICAgY29u
c3Qgc3VtID0gTWF0aC5tYXgoMSwgYSArIHYgKyBzKTsKICAgICAgICAkKCcjcW9zLXNlZy1hZG1p
bicpLnN0eWxlLndpZHRoID0gYCR7KGEgLyBzdW0gKiAxMDApLnRvRml4ZWQoMSl9JWA7CiAgICAg
ICAgJCgnI3Fvcy1zZWctdmlwJykuc3R5bGUud2lkdGggPSBgJHsodiAvIHN1bSAqIDEwMCkudG9G
aXhlZCgxKX0lYDsKICAgICAgICAkKCcjcW9zLXNlZy1zdGQnKS5zdHlsZS53aWR0aCA9IGAkeyhz
IC8gc3VtICogMTAwKS50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNxb3MtbGJsLWFkbWluJyku
dGV4dENvbnRlbnQgPSBg566h55CG5ZGYICR7YX0lIChwcmlvIDApYDsKICAgICAgICAkKCcjcW9z
LWxibC12aXAnKS50ZXh0Q29udGVudCA9IGDpq5jnuqcgJHt2fSUgKHByaW8gMSlgOwogICAgICAg
ICQoJyNxb3MtbGJsLXN0ZCcpLnRleHRDb250ZW50ID0gYOaZrumAmiAke3N9JSAocHJpbyAyKWA7
CiAgICAgIH0KICAgICAgJCgnI3NldC1xb3MtZW5hYmxlZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLnFvc0VuYWJsZWQgPSAhc3RhdGUucW9zRW5hYmxl
ZDsKICAgICAgICBzdGF0ZS5xb3NEaXJ0eSA9IHRydWU7CiAgICAgICAgc3luY1Fvc1N3aXRjaCgp
OwogICAgICB9KTsKICAgICAgJCgnI3NldC1xb3MtbWJwcycpLmFkZEV2ZW50TGlzdGVuZXIoJ2lu
cHV0JywgKCkgPT4geyBzdGF0ZS5xb3NEaXJ0eSA9IHRydWU7IH0pOwogICAgICAkKCcjcW9zLXBy
ZXNldHMnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0
biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbltkYXRhLXFvcy1tYnBzXScpOwogICAgICAgIGlm
ICghYnRuKSByZXR1cm47CiAgICAgICAgJCgnI3NldC1xb3MtbWJwcycpLnZhbHVlID0gYnRuLmRh
dGFzZXQucW9zTWJwczsKICAgICAgICBzdGF0ZS5xb3NEaXJ0eSA9IHRydWU7CiAgICAgIH0pOwog
ICAgICAkKCcjcW9zLXByb2ZpbGVzJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsK
ICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b25bZGF0YS1xb3MtcHJv
ZmlsZV0nKTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGNvbnN0IHByb2YgPSBi
dG4uZGF0YXNldC5xb3NQcm9maWxlOwogICAgICAgIGlmICghUU9TX1BST0ZJTEVTW3Byb2ZdKSBy
ZXR1cm47CiAgICAgICAgc3RhdGUucW9zUHJvZmlsZSA9IHByb2Y7CiAgICAgICAgc3RhdGUucW9z
V2VpZ2h0cyA9IHsKICAgICAgICAgIGFkbWluOiBRT1NfUFJPRklMRVNbcHJvZl0uYWRtaW4sCiAg
ICAgICAgICB2aXA6IFFPU19QUk9GSUxFU1twcm9mXS52aXAsCiAgICAgICAgICBzdGFuZGFyZDog
UU9TX1BST0ZJTEVTW3Byb2ZdLnN0YW5kYXJkCiAgICAgICAgfTsKICAgICAgICBzdGF0ZS5xb3NE
aXJ0eSA9IHRydWU7CiAgICAgICAgc3luY1Fvc1Byb2ZpbGVCdXR0b25zKCk7CiAgICAgICAgc3lu
Y1Fvc1Zpc3VhbHMoKTsKICAgICAgfSk7CiAgICAgICQoJyNxb3MtZm9ybScpLmFkZEV2ZW50TGlz
dGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsK
ICAgICAgICBjb25zdCByYXcgPSAkKCcjc2V0LXFvcy1tYnBzJykudmFsdWUudHJpbSgpOwogICAg
ICAgIGNvbnN0IHFvc01icHMgPSAvXlxkKyQvLnRlc3QocmF3KSA/IE51bWJlcihyYXcpIDogTmFO
OwogICAgICAgIGlmICghTnVtYmVyLmlzSW50ZWdlcihxb3NNYnBzKSB8fCBxb3NNYnBzIDwgMTAg
fHwgcW9zTWJwcyA+IDEwMDAwKSB7CiAgICAgICAgICB0b2FzdCgn5pyN5Yqh5Zmo5Ye656uZ5oC7
5bim5a695Z+65YeG5b+F6aG75Li6IDEw4oCTMTAwMDAg5LmL6Ze055qE5pW05pWw77yITWJwc++8
iScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCByZXMg
PSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3NlcnZlci1xdW90YScsCiAgICAgICAgICAnUEFU
Q0gnLAogICAgICAgICAgewogICAgICAgICAgICBxb3NfZW5hYmxlZDogc3RhdGUucW9zRW5hYmxl
ZCwKICAgICAgICAgICAgcW9zX3RvdGFsX21icHM6IHFvc01icHMsCiAgICAgICAgICAgIHFvc19w
cm9maWxlOiBzdGF0ZS5xb3NQcm9maWxlCiAgICAgICAgICB9LAogICAgICAgICAgJ1FvUyDmtYHp
h4/liIbnuqforr7nva7lt7Lkv53lrZgnLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQo
JyNxb3Mtc3VibWl0JyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJwog
ICAgICAgICAgfQogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgc3RhdGUucW9zRGlydHkgPSBm
YWxzZTsKICAgICAgfSk7CgogICAgICAvKiBOaWdodCBDYW1wdXMgRnJlZSBXaW5kb3cgRm9ybSAq
LwogICAgICBmdW5jdGlvbiBub3JtYWxpemVIaG1tSW5wdXQocmF3KSB7CiAgICAgICAgY29uc3Qg
Y2xlYW5lZCA9IFN0cmluZyhyYXcgfHwgJycpLnRyaW0oKS5yZXBsYWNlKC/vvJovZywgJzonKTsK
ICAgICAgICBjb25zdCBtID0gL14oXGR7MSwyfSk6KFswLTVdXGQpJC8uZXhlYyhjbGVhbmVkKTsK
ICAgICAgICBpZiAoIW0pIHJldHVybiBudWxsOwogICAgICAgIGNvbnN0IGggPSBOdW1iZXIobVsx
XSk7CiAgICAgICAgY29uc3QgbWluID0gTnVtYmVyKG1bMl0pOwogICAgICAgIGlmIChoID09PSAy
NCAmJiBtaW4gPT09IDApIHJldHVybiAnMDA6MDAnOwogICAgICAgIGlmIChoIDwgMCB8fCBoID4g
MjMpIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBgJHtTdHJpbmcoaCkucGFkU3RhcnQoMiwg
JzAnKX06JHtTdHJpbmcobWluKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAgICAgIH0KICAgICAgZnVu
Y3Rpb24gY29tcHV0ZU5pZ2h0UHJldmlldyhzdGFydFN0ciwgZW5kU3RyKSB7CiAgICAgICAgY29u
c3QgcyA9IG5vcm1hbGl6ZUhobW1JbnB1dChzdGFydFN0cik7CiAgICAgICAgY29uc3QgZSA9IG5v
cm1hbGl6ZUhobW1JbnB1dChlbmRTdHIpOwogICAgICAgIGlmICghcyB8fCAhZSkgcmV0dXJuIG51
bGw7CiAgICAgICAgY29uc3QgW3NoLCBzbV0gPSBzLnNwbGl0KCc6JykubWFwKE51bWJlcik7CiAg
ICAgICAgY29uc3QgW2VoLCBlbV0gPSBlLnNwbGl0KCc6JykubWFwKE51bWJlcik7CiAgICAgICAg
Y29uc3Qgc01pbiA9IHNoICogNjAgKyBzbTsKICAgICAgICBjb25zdCBlTWluID0gZWggKiA2MCAr
IGVtOwogICAgICAgIGlmIChzTWluID09PSBlTWluKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25z
dCBkdXIgPSAoZU1pbiAtIHNNaW4gKyAxNDQwKSAlIDE0NDA7CiAgICAgICAgaWYgKGR1ciA8IDEw
IHx8IGR1ciA+IDE0MzApIHJldHVybiBudWxsOwogICAgICAgIGNvbnN0IGVmZlMgPSAoc01pbiAr
IDEpICUgMTQ0MDsKICAgICAgICBjb25zdCBlZmZFID0gKGVNaW4gLSAzICsgMTQ0MCkgJSAxNDQw
OwogICAgICAgIGNvbnN0IGZtdCA9IG0gPT4gYCR7U3RyaW5nKE1hdGguZmxvb3IobSAvIDYwKSku
cGFkU3RhcnQoMiwgJzAnKX06JHtTdHJpbmcobSAlIDYwKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAg
ICAgICAgcmV0dXJuIHsgc3RhcnQ6IHMsIGVuZDogZSwgZWZmU3RhcnQ6IGZtdChlZmZTKSwgZWZm
RW5kOiBmbXQoZWZmRSkgfTsKICAgICAgfQogICAgICBmdW5jdGlvbiBzeW5jTmlnaHRGcmVlU3dp
dGNoKCkgewogICAgICAgIGNvbnN0IHN3ID0gJCgnI3NldC1uaWdodC1lbmFibGVkJyk7CiAgICAg
ICAgaWYgKCFzdykgcmV0dXJuOwogICAgICAgIHN3LmNsYXNzTGlzdC50b2dnbGUoJ29uJywgc3Rh
dGUubmlnaHRGcmVlRW5hYmxlZCk7CiAgICAgICAgc3cuc2V0QXR0cmlidXRlKCdhcmlhLWNoZWNr
ZWQnLCBTdHJpbmcoc3RhdGUubmlnaHRGcmVlRW5hYmxlZCkpOwogICAgICB9CiAgICAgIGZ1bmN0
aW9uIHN5bmNOaWdodEZyZWVWaXN1YWxzKCkgewogICAgICAgIGNvbnN0IGJhZGdlID0gJCgnI25p
Z2h0LWZyZWUtYmFkZ2UnKTsKICAgICAgICBjb25zdCBoZWxwRWwgPSAkKCcjbmlnaHQtZnJlZS1o
ZWxwJyk7CiAgICAgICAgY29uc3QgcHJldmlldyA9IGNvbXB1dGVOaWdodFByZXZpZXcoJCgnI3Nl
dC1uaWdodC1zdGFydCcpLnZhbHVlLCAkKCcjc2V0LW5pZ2h0LWVuZCcpLnZhbHVlKTsKICAgICAg
ICBjb25zdCBlZmZTdGFydCA9IHByZXZpZXcgPyBwcmV2aWV3LmVmZlN0YXJ0IDogKHN0YXRlLm5p
Z2h0RnJlZUVmZmVjdGl2ZVN0YXJ0IHx8ICcwMDowMScpOwogICAgICAgIGNvbnN0IGVmZkVuZCA9
IHByZXZpZXcgPyBwcmV2aWV3LmVmZkVuZCA6IChzdGF0ZS5uaWdodEZyZWVFZmZlY3RpdmVFbmQg
fHwgJzA0OjU3Jyk7CiAgICAgICAgY29uc3QgcmF3RW5kID0gcHJldmlldyA/IHByZXZpZXcuZW5k
IDogKHN0YXRlLm5pZ2h0RnJlZUVuZCB8fCAnMDU6MDAnKTsKICAgICAgICBpZiAoYmFkZ2UpIHsK
ICAgICAgICAgIGlmICghc3RhdGUubmlnaHRGcmVlRW5hYmxlZCkgewogICAgICAgICAgICBiYWRn
ZS5jbGFzc05hbWUgPSAnYmFkZ2UnOwogICAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfl
t7LlhbPpl60nOwogICAgICAgICAgfSBlbHNlIGlmIChzdGF0ZS5uaWdodEZyZWVBY3RpdmVOb3cg
JiYgIXN0YXRlLm5pZ2h0RnJlZURpcnR5KSB7CiAgICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9
ICdiYWRnZSBnb29kJzsKICAgICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSBg8J+MmSDnlJ/m
lYjkuK3vvIgke2VmZlN0YXJ0feKAkyR7ZWZmRW5kfe+8iWA7CiAgICAgICAgICB9IGVsc2Ugewog
ICAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2Ugd2Fybic7CiAgICAgICAgICAgIGJh
ZGdlLnRleHRDb250ZW50ID0gYOW+heWRveS4re+8iCR7ZWZmU3RhcnR94oCTJHtlZmZFbmR955Sf
5pWI77yJYDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgaWYgKGhlbHBFbCkgewogICAg
ICAgICAgaGVscEVsLnRleHRDb250ZW50ID0gYOmYsuiuoei0ueWuieWFqOe8k+WGsu+8muWuouaI
t+err+avjzYw56eS6Ieq5Yqo5ZCM5q2l77yM5pyN5Yqh56uv5a6e6ZmF5LqOJHtlZmZTdGFydH3l
vIDlkK/nm7Tov57jgIEke2VmZkVuZH3mj5DliY0z5YiG6ZKf5YiH5Zue57qvSVB2NuWFjea1ge+8
jOmYsuatoiR7cmF3RW5kfeiuoei0ueaBouWkjeWQjuWBt+i3keagoeWbree9kea1gemHj+OAgumm
luasoeWNh+e6p+WQjuivt+iuqeW3suWvvOWFpeaXp+iuoumYheeahOWuouaIt+err+eCueS4gOas
oeOAjOWIt+aWsOiuoumYheOAje+8iOatpOWQjuavj+WkqeWIsOeCueiHquWKqOWIh+aNou+8ie+8
m+WIh+WbnuaXtkNsYXNo5LiN5Lya5Li75Yqo5pat5byA5bey5bu656uL55qE5oyB57ut6L+e5o6l
77yM6K+35Yu/6LeoJHtyYXdFbmR95oyC5Y2V6L+e5o6l55u06L+e5aSn5paH5Lu25LiL6L2944CC
YDsKICAgICAgICB9CiAgICAgIH0KICAgICAgJCgnI3NldC1uaWdodC1lbmFibGVkJykuYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgc3RhdGUubmlnaHRGcmVlRW5hYmxl
ZCA9ICFzdGF0ZS5uaWdodEZyZWVFbmFibGVkOwogICAgICAgIHN0YXRlLm5pZ2h0RnJlZURpcnR5
ID0gdHJ1ZTsKICAgICAgICBzeW5jTmlnaHRGcmVlU3dpdGNoKCk7CiAgICAgICAgc3luY05pZ2h0
RnJlZVZpc3VhbHMoKTsKICAgICAgfSk7CiAgICAgICQoJyNzZXQtbmlnaHQtc3RhcnQnKS5hZGRF
dmVudExpc3RlbmVyKCdpbnB1dCcsICgpID0+IHsKICAgICAgICBzdGF0ZS5uaWdodEZyZWVEaXJ0
eSA9IHRydWU7CiAgICAgICAgc3luY05pZ2h0RnJlZVZpc3VhbHMoKTsKICAgICAgfSk7CiAgICAg
ICQoJyNzZXQtbmlnaHQtZW5kJykuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7CiAg
ICAgICAgc3RhdGUubmlnaHRGcmVlRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNOaWdodEZyZWVW
aXN1YWxzKCk7CiAgICAgIH0pOwogICAgICAkKCcjbmlnaHQtcHJlc2V0cycpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2Vz
dCgnYnV0dG9uW2RhdGEtbmlnaHQtc3RhcnRdJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsK
ICAgICAgICAkKCcjc2V0LW5pZ2h0LXN0YXJ0JykudmFsdWUgPSBidG4uZGF0YXNldC5uaWdodFN0
YXJ0OwogICAgICAgICQoJyNzZXQtbmlnaHQtZW5kJykudmFsdWUgPSBidG4uZGF0YXNldC5uaWdo
dEVuZDsKICAgICAgICBzdGF0ZS5uaWdodEZyZWVEaXJ0eSA9IHRydWU7CiAgICAgICAgc3luY05p
Z2h0RnJlZVZpc3VhbHMoKTsKICAgICAgfSk7CiAgICAgICQoJyNuaWdodC1mcmVlLWZvcm0nKS5h
ZGRFdmVudExpc3RlbmVyKCdzdWJtaXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnRE
ZWZhdWx0KCk7CiAgICAgICAgY29uc3QgcyA9IG5vcm1hbGl6ZUhobW1JbnB1dCgkKCcjc2V0LW5p
Z2h0LXN0YXJ0JykudmFsdWUpOwogICAgICAgIGNvbnN0IGVuZFZhbCA9IG5vcm1hbGl6ZUhobW1J
bnB1dCgkKCcjc2V0LW5pZ2h0LWVuZCcpLnZhbHVlKTsKICAgICAgICBpZiAoIXMgfHwgIWVuZFZh
bCkgewogICAgICAgICAgdG9hc3QoJ+ivt+aMiTI05bCP5pe25Yi2SEg6TU3loavlhpnotbfmraLm
l7bpl7TvvIjkvovlpoIwMDowMOS4jjA1OjAw77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47
CiAgICAgICAgfQogICAgICAgIGNvbnN0IHByZXZpZXcgPSBjb21wdXRlTmlnaHRQcmV2aWV3KHMs
IGVuZFZhbCk7CiAgICAgICAgaWYgKCFwcmV2aWV3KSB7CiAgICAgICAgICB0b2FzdCgn5YWN6LS5
5pe25q615oC75pe26ZW/6ZyA5ZyoMTDliIbpkp/oh7MyM+Wwj+aXtjUw5YiG6ZKf5LmL6Ze077yM
5LiU6LW35q2i5pe26Ze05LiN6IO955u45ZCMJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAg
ICAgICAgfQogICAgICAgICQoJyNzZXQtbmlnaHQtc3RhcnQnKS52YWx1ZSA9IHM7CiAgICAgICAg
JCgnI3NldC1uaWdodC1lbmQnKS52YWx1ZSA9IGVuZFZhbDsKICAgICAgICBjb25zdCByZXMgPSBh
d2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3NlcnZlci1xdW90YScsCiAgICAgICAgICAnUEFUQ0gn
LAogICAgICAgICAgewogICAgICAgICAgICBuaWdodF9mcmVlX2VuYWJsZWQ6IHN0YXRlLm5pZ2h0
RnJlZUVuYWJsZWQsCiAgICAgICAgICAgIG5pZ2h0X2ZyZWVfc3RhcnQ6IHMsCiAgICAgICAgICAg
IG5pZ2h0X2ZyZWVfZW5kOiBlbmRWYWwKICAgICAgICAgIH0sCiAgICAgICAgICBzdGF0ZS5uaWdo
dEZyZWVFbmFibGVkCiAgICAgICAgICAgID8gYOWknOmXtOWFjei0ueebtOi/nuW3suW8gOWQr++8
iOWunumZheeUn+aViOeql+WPoyAke3ByZXZpZXcuZWZmU3RhcnR94oCTJHtwcmV2aWV3LmVmZkVu
ZH3vvIlgCiAgICAgICAgICAgIDogJ+WknOmXtOWFjei0ueebtOi/nuiuvue9ruW3suS/neWtmO+8
iOW9k+WJjeWFs+mXre+8iScsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI25pZ2h0
LXN1Ym1pdCcpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4reKApicKICAgICAg
ICAgIH0KICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHsKICAgICAgICAgIHN0YXRlLm5pZ2h0
RnJlZURpcnR5ID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIC8qIFNlcnZlciBI
ZWFsdGggKDVzIGluZGVwZW5kZW50IHBvbGxpbmcgdmlhIEdFVCBhcGkvc3lzdGVtKSAqLwogICAg
ICBmdW5jdGlvbiBmb3JtYXRVcHRpbWUoc2VjKSB7CiAgICAgICAgaWYgKHNlYyA9PT0gbnVsbCB8
fCBzZWMgPT09IHVuZGVmaW5lZCB8fCAhTnVtYmVyLmlzRmluaXRlKE51bWJlcihzZWMpKSB8fCBO
dW1iZXIoc2VjKSA8IDApIHJldHVybiAn4oCUJzsKICAgICAgICBjb25zdCB0b3RhbCA9IE1hdGgu
Zmxvb3IoTnVtYmVyKHNlYykpOwogICAgICAgIGNvbnN0IGQgPSBNYXRoLmZsb29yKHRvdGFsIC8g
ODY0MDApOwogICAgICAgIGNvbnN0IGggPSBNYXRoLmZsb29yKCh0b3RhbCAlIDg2NDAwKSAvIDM2
MDApOwogICAgICAgIGNvbnN0IG0gPSBNYXRoLmZsb29yKCh0b3RhbCAlIDM2MDApIC8gNjApOwog
ICAgICAgIGNvbnN0IHMgPSB0b3RhbCAlIDYwOwogICAgICAgIGlmIChkID4gMCkgcmV0dXJuIGDl
t7Lov5DooYwgJHtkfeWkqSAke2h95bCP5pe2ICR7bX3liIZgOwogICAgICAgIGlmIChoID4gMCkg
cmV0dXJuIGDlt7Lov5DooYwgJHtofeWwj+aXtiAke2195YiGYDsKICAgICAgICBpZiAobSA+IDAp
IHJldHVybiBg5bey6L+Q6KGMICR7bX3liIYgJHtzfeenkmA7CiAgICAgICAgcmV0dXJuIGDlt7Lo
v5DooYwgJHtzfeenkmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNldFN5c0Jhcih2YWxJZCwg
YmFySWQsIHBjdCkgewogICAgICAgIGNvbnN0IHZhbEVsID0gJCh2YWxJZCk7CiAgICAgICAgY29u
c3QgYmFyRWwgPSAkKGJhcklkKTsKICAgICAgICBpZiAocGN0ID09PSBudWxsIHx8IHBjdCA9PT0g
dW5kZWZpbmVkIHx8ICFOdW1iZXIuaXNGaW5pdGUoTnVtYmVyKHBjdCkpKSB7CiAgICAgICAgICB2
YWxFbC50ZXh0Q29udGVudCA9ICfigJQnOwogICAgICAgICAgYmFyRWwuc3R5bGUud2lkdGggPSAn
MCUnOwogICAgICAgICAgYmFyRWwuY2xhc3NOYW1lID0gJyc7CiAgICAgICAgICByZXR1cm47CiAg
ICAgICAgfQogICAgICAgIGNvbnN0IG4gPSBNYXRoLm1heCgwLCBNYXRoLm1pbigxMDAsIE51bWJl
cihwY3QpKSk7CiAgICAgICAgdmFsRWwudGV4dENvbnRlbnQgPSBgJHtuLnRvRml4ZWQoMSl9JWA7
CiAgICAgICAgYmFyRWwuc3R5bGUud2lkdGggPSBgJHtuLnRvRml4ZWQoMSl9JWA7CiAgICAgICAg
YmFyRWwuY2xhc3NOYW1lID0gbiA+PSA5MCA/ICdkYW5nZXInIDogbiA+PSA3NSA/ICd3YXJuJyA6
ICcnOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJTeXN0ZW0oZGF0YSkgewogICAgICAg
IGNvbnN0IHNiID0gZGF0YS5zaW5nX2JveCB8fCB7fTsKICAgICAgICBjb25zdCBiYWRnZSA9ICQo
JyNzeXMtc3RhdHVzLWJhZGdlJyk7CiAgICAgICAgY29uc3Qgc3QgPSBTdHJpbmcoc2IuYWN0aXZl
X3N0YXRlIHx8ICd1bmtub3duJyk7CiAgICAgICAgaWYgKHN0ID09PSAnYWN0aXZlJykgewogICAg
ICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIGdvb2QnOwogICAgICAgICAgYmFkZ2UudGV4
dENvbnRlbnQgPSAn6L+Q6KGM5LitJzsKICAgICAgICB9IGVsc2UgaWYgKHN0ID09PSAnZHJ5LXJ1
bicpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSBhY2NlbnQnOwogICAgICAg
ICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5rKZ55uS6aKE6KeIJzsKICAgICAgICB9IGVsc2UgaWYg
KHN0ID09PSAnaW5hY3RpdmUnIHx8IHN0ID09PSAnZmFpbGVkJyB8fCBzdCA9PT0gJ2RlYWN0aXZh
dGluZycpIHsKICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSBkYW5nZXInOwogICAg
ICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5bey5YGc5q2iJzsKICAgICAgICB9IGVsc2Ugewog
ICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlJzsKICAgICAgICAgIGJhZGdlLnRleHRD
b250ZW50ID0gc3QgPT09ICd1bmtub3duJyA/ICfnirbmgIHmnKrnn6UnIDogc3Q7CiAgICAgICAg
fQogICAgICAgICQoJyNzeXMtdXB0aW1lJykudGV4dENvbnRlbnQgPSBmb3JtYXRVcHRpbWUoc2Iu
dXB0aW1lX3NlY29uZHMpOwogICAgICAgIHNldFN5c0JhcignI3N5cy1jcHUtdmFsJywgJyNzeXMt
Y3B1LWJhcicsIGRhdGEuY3B1X3BlcmNlbnQpOwogICAgICAgIHNldFN5c0JhcignI3N5cy1tZW0t
dmFsJywgJyNzeXMtbWVtLWJhcicsIGRhdGEubWVtb3J5ID8gZGF0YS5tZW1vcnkucGVyY2VudCA6
IG51bGwpOwogICAgICAgIHNldFN5c0JhcignI3N5cy1kaXNrLXZhbCcsICcjc3lzLWRpc2stYmFy
JywgZGF0YS5kaXNrID8gZGF0YS5kaXNrLnBlcmNlbnQgOiBudWxsKTsKCiAgICAgICAgY29uc3Qg
cGFydHMgPSBbXTsKICAgICAgICBpZiAoZGF0YS5tZW1vcnkgJiYgZGF0YS5tZW1vcnkudG90YWxf
Ynl0ZXMpIHsKICAgICAgICAgIHBhcnRzLnB1c2goYOWGheWtmCAke2Zvcm1hdEJ5dGVzKGRhdGEu
bWVtb3J5LnVzZWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMoZGF0YS5tZW1vcnkudG90YWxfYnl0
ZXMpfWApOwogICAgICAgIH0KICAgICAgICBpZiAoZGF0YS5kaXNrICYmIGRhdGEuZGlzay50b3Rh
bF9ieXRlcykgewogICAgICAgICAgcGFydHMucHVzaChg56OB55uYICR7Zm9ybWF0Qnl0ZXMoZGF0
YS5kaXNrLnVzZWRfYnl0ZXMpfSAvICR7Zm9ybWF0Qnl0ZXMoZGF0YS5kaXNrLnRvdGFsX2J5dGVz
KX1gKTsKICAgICAgICB9CiAgICAgICAgJCgnI3N5cy1kZXRhaWwnKS50ZXh0Q29udGVudCA9IHBh
cnRzLmxlbmd0aAogICAgICAgICAgPyBgJHtwYXJ0cy5qb2luKCcgwrcgJyl9IMK3IOavjyA1IOen
kuWIt+aWsGAKICAgICAgICAgIDogKHN0ID09PSAnZHJ5LXJ1bicgPyAn5rKZ55uS6aKE6KeI5qih
5byP77yI5peg5a6/5Li75py66LWE5rqQ5pWw5o2u77yJJyA6ICflvZPliY3njq/looPmmoLkuI3m
lK/mjIHkuLvmnLrotYTmupDph4fpm4YnKTsKICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24g
bG9hZFN5c3RlbSgpIHsKICAgICAgICBpZiAoc3RhdGUuc3lzTG9hZGluZykgcmV0dXJuOwogICAg
ICAgIHN0YXRlLnN5c0xvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25z
dCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL3N5c3RlbScpOwogICAgICAgICAgcmVuZGVyU3lzdGVt
KGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAgICQoJyNzeXMtZGV0YWlsJyku
dGV4dENvbnRlbnQgPSAn5YGl5bq355uR5o6n5pqC5pe25LiN5Y+v55So77yM5bCG6Ieq5Yqo6YeN
6K+V4oCmJzsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuc3lzTG9hZGluZyA9
IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgLyogRGlyZWN0IFJ1bGVzIChMZWZ0LVJp
Z2h0IFNwbGl0IFBhbmUgKyBlVExEKzEgTm9ybWFsaXphdGlvbikgKi8KICAgICAgY29uc3QgTVVM
VElfUEFSVF9TVUZGSVhFUyA9IG5ldyBTZXQoWwogICAgICAgICdlZHUuY24nLCAnZ292LmNuJywg
J2NvbS5jbicsICduZXQuY24nLCAnb3JnLmNuJywgJ2FjLmNuJywgJ21pbC5jbicsCiAgICAgICAg
J2NvLnVrJywgJ2FjLnVrJywgJ29yZy51aycsICdnb3YudWsnLAogICAgICAgICdjby5qcCcsICdh
Yy5qcCcsICduZS5qcCcsICdvci5qcCcsICdnby5qcCcsCiAgICAgICAgJ2NvbS5oaycsICdlZHUu
aGsnLCAnZ292LmhrJywgJ29yZy5oaycsCiAgICAgICAgJ2NvbS50dycsICdlZHUudHcnLCAnZ292
LnR3JywgJ29yZy50dycsCiAgICAgICAgJ2NvbS5hdScsICdlZHUuYXUnLCAnZ292LmF1JywKICAg
ICAgICAnY29tLnNnJywgJ2VkdS5zZycsCiAgICAgICAgJ2NvLmtyJywgJ2FjLmtyJwogICAgICBd
KTsKCiAgICAgIGNvbnN0IERSX0lQX0dST1VQX0lEID0gJ2RpcmVjdF9pcHMnOwogICAgICBjb25z
dCBEUl9DTl9JUFY2X0dST1VQX0lEID0gJ2NuX2lwdjYnOwogICAgICBjb25zdCBEUl9HUk9VUF9N
RVRBID0gewogICAgICAgIGNuX3BhcGVyczogeyB0aXRsZTogJ+S4reaWh+iuuuaWh+W6kycsIGRl
c2M6ICfnn6XnvZEgLyDkuIfmlrkgLyDnu7Tmma4gLyDotoXmmJ/nrYknIH0sCiAgICAgICAgZW5f
cGFwZXJzOiB7IHRpdGxlOiAn6Iux5paH6K665paH5bqTJywgZGVzYzogJ0lFRUUgLyBFbHNldmll
ciAvIFNwcmluZ2VyIC8gTmF0dXJlIOetiScgfSwKICAgICAgICBjYW1wdXNfY29tbW9uOiB7IHRp
dGxlOiAn5pWZ6IKy572RIGVkdS5jbicsIGRlc2M6ICflhajlm73pq5jmoKHlj4rnp5HnoJTpmaLm
iYDln5/lkI0nIH0sCiAgICAgICAgY3VzdG9tOiB7IHRpdGxlOiAn6Ieq5a6a5LmJ55u06L+e572R
56uZJywgZGVzYzogJ+aJi+WKqOa3u+WKoOeahOWFtuS7luiuuuaWh+aIluagoeWbreermeeCuScg
fSwKICAgICAgICBkaXJlY3RfaXBzOiB7IHRpdGxlOiAnSVDnm7Tov54nLCBkZXNjOiAn5Y2V5Liq
SVB2NC9JUHY25oiWQ0lEUue9keaute+8iOiHquWKqOmZhOWKoG5vLXJlc29sdmXvvIzkuI3lj4Lk
uI7nvZHpobXmtYvpgJ/vvIknIH0sCiAgICAgICAgY25faXB2NjogeyB0aXRsZTogJ+WbveWGhUlQ
djbnm7Tov54nLCBkZXNjOiAn5LuF5qCh5Zut5YWN5rWB5qih5byP55Sf5pWIIMK3IOW8uuWItue6
r0lQdjbnm7Tov57vvIjnu53kuI3otbDmoKHlm63nvZHku5jotLlJUHY077yJ77yM5a6i5oi356uv
5Y+v5Zyo44CM8J+HqPCfh7Mg5Zu95YaFSVB2NuebtOi/nuOAjee7hOS4gOmUruWIh+WbnuiKgueC
uScgfQogICAgICB9OwoKICAgICAgZnVuY3Rpb24gaXNWYWxpZElwdjQoaXApIHsKICAgICAgICBj
b25zdCBwYXJ0cyA9IGlwLnNwbGl0KCcuJyk7CiAgICAgICAgaWYgKHBhcnRzLmxlbmd0aCAhPT0g
NCkgcmV0dXJuIGZhbHNlOwogICAgICAgIHJldHVybiBwYXJ0cy5ldmVyeShwID0+IC9eXGR7MSwz
fSQvLnRlc3QocCkgJiYgTnVtYmVyKHApID49IDAgJiYgTnVtYmVyKHApIDw9IDI1NSAmJiAocC5s
ZW5ndGggPT09IDEgfHwgIXAuc3RhcnRzV2l0aCgnMCcpKSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0
aW9uIGlzVmFsaWRJcHY2KGlwKSB7CiAgICAgICAgaWYgKCFpcCB8fCAhaXAuaW5jbHVkZXMoJzon
KSB8fCBpcC5pbmNsdWRlcygnOjo6JykpIHJldHVybiBmYWxzZTsKICAgICAgICBjb25zdCBoYWx2
ZXMgPSBpcC5zcGxpdCgnOjonKTsKICAgICAgICBpZiAoaGFsdmVzLmxlbmd0aCA+IDIpIHJldHVy
biBmYWxzZTsKICAgICAgICBjb25zdCBwYXJzZVBhcnQgPSBzZWcgPT4gewogICAgICAgICAgaWYg
KCFzZWcpIHJldHVybiBbXTsKICAgICAgICAgIGNvbnN0IGl0ZW1zID0gc2VnLnNwbGl0KCc6Jyk7
CiAgICAgICAgICBmb3IgKGxldCBpID0gMDsgaSA8IGl0ZW1zLmxlbmd0aDsgaSsrKSB7CiAgICAg
ICAgICAgIGNvbnN0IGl0ID0gaXRlbXNbaV07CiAgICAgICAgICAgIGlmIChpID09PSBpdGVtcy5s
ZW5ndGggLSAxICYmIGl0LmluY2x1ZGVzKCcuJykgJiYgaXNWYWxpZElwdjQoaXQpKSB7CiAgICAg
ICAgICAgICAgaXRlbXNbaV0gPSAnX192NF9fJzsKICAgICAgICAgICAgfSBlbHNlIGlmICghL15b
MC05YS1mQS1GXXsxLDR9JC8udGVzdChpdCkpIHsKICAgICAgICAgICAgICByZXR1cm4gbnVsbDsK
ICAgICAgICAgICAgfQogICAgICAgICAgfQogICAgICAgICAgcmV0dXJuIGl0ZW1zOwogICAgICAg
IH07CiAgICAgICAgY29uc3QgbGVmdCA9IHBhcnNlUGFydChoYWx2ZXNbMF0pOwogICAgICAgIGNv
bnN0IHJpZ2h0ID0gaGFsdmVzLmxlbmd0aCA9PT0gMiA/IHBhcnNlUGFydChoYWx2ZXNbMV0pIDog
W107CiAgICAgICAgaWYgKGxlZnQgPT09IG51bGwgfHwgcmlnaHQgPT09IG51bGwpIHJldHVybiBm
YWxzZTsKICAgICAgICBjb25zdCBjb3VudEdyb3VwcyA9IGFyciA9PiBhcnIucmVkdWNlKChhY2Ms
IGl0KSA9PiBhY2MgKyAoaXQgPT09ICdfX3Y0X18nID8gMiA6IDEpLCAwKTsKICAgICAgICBjb25z
dCB0b3RhbCA9IGNvdW50R3JvdXBzKGxlZnQpICsgY291bnRHcm91cHMocmlnaHQpOwogICAgICAg
IHJldHVybiBoYWx2ZXMubGVuZ3RoID09PSAyID8gdG90YWwgPCA4IDogdG90YWwgPT09IDg7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIG5vcm1hbGl6ZURpcmVjdElwSW5wdXQocmF3KSB7CiAgICAg
ICAgbGV0IHMgPSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCk7CiAgICAgICAgaWYgKCFzKSByZXR1
cm4geyB2YWx1ZTogJycsIGVycm9yOiAnJyB9OwogICAgICAgIHMgPSBzLnJlcGxhY2UoL14tXHMq
LywgJycpLnRyaW0oKTsKICAgICAgICBjb25zdCBydWxlTWF0Y2ggPSAvXklQLUNJRFI2P1xzKixc
cyooW14sXHMjXSspL2kuZXhlYyhzKTsKICAgICAgICBpZiAocnVsZU1hdGNoKSBzID0gcnVsZU1h
dGNoWzFdLnRyaW0oKTsKICAgICAgICBzID0gcy5yZXBsYWNlKC9eWyciXXxbJyJdJC9nLCAnJyku
dHJpbSgpOwogICAgICAgIGlmIChzLnN0YXJ0c1dpdGgoJ1snKSkgewogICAgICAgICAgY29uc3Qg
ZW5kSWR4ID0gcy5pbmRleE9mKCddJyk7CiAgICAgICAgICBpZiAoZW5kSWR4ID4gMSkgewogICAg
ICAgICAgICBjb25zdCB0YWlsID0gcy5zbGljZShlbmRJZHggKyAxKS50cmltKCk7CiAgICAgICAg
ICAgIHMgPSB0YWlsLnN0YXJ0c1dpdGgoJy8nKSA/IChzLnNsaWNlKDEsIGVuZElkeCkgKyB0YWls
KSA6IHMuc2xpY2UoMSwgZW5kSWR4KTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgbGV0
IGFkZHIgPSBzOwogICAgICAgIGxldCBwcmVmaXggPSBudWxsOwogICAgICAgIGlmIChzLmluY2x1
ZGVzKCcvJykpIHsKICAgICAgICAgIGNvbnN0IHNsYXNoUGFydHMgPSBzLnNwbGl0KCcvJyk7CiAg
ICAgICAgICBpZiAoc2xhc2hQYXJ0cy5sZW5ndGggIT09IDIgfHwgIS9eXGR7MSwzfSQvLnRlc3Qo
c2xhc2hQYXJ0c1sxXSkpIHsKICAgICAgICAgICAgcmV0dXJuIHsgdmFsdWU6ICcnLCBlcnJvcjog
J0NJRFLmjqnnoIHmoLzlvI/ml6DmlYgnIH07CiAgICAgICAgICB9CiAgICAgICAgICBhZGRyID0g
c2xhc2hQYXJ0c1swXS50cmltKCk7CiAgICAgICAgICBwcmVmaXggPSBOdW1iZXIoc2xhc2hQYXJ0
c1sxXSk7CiAgICAgICAgfQogICAgICAgIGlmIChpc1ZhbGlkSXB2NChhZGRyKSkgewogICAgICAg
ICAgY29uc3QgcCA9IHByZWZpeCA9PT0gbnVsbCA/IDMyIDogcHJlZml4OwogICAgICAgICAgaWYg
KHAgPT09IDApIHJldHVybiB7IHZhbHVlOiAnJywgZXJyb3I6ICfnpoHmraLmt7vliqAwLjAuMC4w
LzDlhajnvZHmrrXop4TliJknIH07CiAgICAgICAgICBpZiAocCA8IDEgfHwgcCA+IDMyKSByZXR1
cm4geyB2YWx1ZTogJycsIGVycm9yOiAnSVB2NOaOqeeggeW/hemhu+WcqDHigJMzMuS5i+mXtCcg
fTsKICAgICAgICAgIHJldHVybiB7IHZhbHVlOiBgJHthZGRyfS8ke3B9YCwgZmFtaWx5OiAndjQn
LCBydWxlOiBgSVAtQ0lEUiwke2FkZHJ9LyR7cH0sRElSRUNULG5vLXJlc29sdmVgLCBlcnJvcjog
JycgfTsKICAgICAgICB9CiAgICAgICAgaWYgKGlzVmFsaWRJcHY2KGFkZHIpKSB7CiAgICAgICAg
ICBjb25zdCBwID0gcHJlZml4ID09PSBudWxsID8gMTI4IDogcHJlZml4OwogICAgICAgICAgaWYg
KHAgPT09IDApIHJldHVybiB7IHZhbHVlOiAnJywgZXJyb3I6ICfnpoHmraLmt7vliqA6Oi8w5YWo
572R5q616KeE5YiZJyB9OwogICAgICAgICAgaWYgKHAgPCAxIHx8IHAgPiAxMjgpIHJldHVybiB7
IHZhbHVlOiAnJywgZXJyb3I6ICdJUHY25o6p56CB5b+F6aG75ZyoMeKAkzEyOOS5i+mXtCcgfTsK
ICAgICAgICAgIGNvbnN0IG5vcm0gPSBhZGRyLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgICByZXR1
cm4geyB2YWx1ZTogYCR7bm9ybX0vJHtwfWAsIGZhbWlseTogJ3Y2JywgcnVsZTogYElQLUNJRFI2
LCR7bm9ybX0vJHtwfSxESVJFQ1Qsbm8tcmVzb2x2ZWAsIGVycm9yOiAnJyB9OwogICAgICAgIH0K
ICAgICAgICByZXR1cm4geyB2YWx1ZTogJycsIGVycm9yOiAn6K+36L6T5YWl5pyJ5pWI55qESVB2
NC9JUHY25Zyw5Z2A5oiWQ0lEUue9keautScgfTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZm9y
bWF0RGlyZWN0UnVsZURpc3BsYXkoZ2lkLCB2YWx1ZSkgewogICAgICAgIGlmIChnaWQgPT09IERS
X0lQX0dST1VQX0lEKSB7CiAgICAgICAgICBjb25zdCBpc1Y2ID0gU3RyaW5nKHZhbHVlIHx8ICcn
KS5pbmNsdWRlcygnOicpOwogICAgICAgICAgcmV0dXJuIGAke2lzVjYgPyAnSVAtQ0lEUjYnIDog
J0lQLUNJRFInfSwke3ZhbHVlfSxESVJFQ1Qsbm8tcmVzb2x2ZWA7CiAgICAgICAgfQogICAgICAg
IHJldHVybiBgRE9NQUlOLVNVRkZJWCwke3ZhbHVlfWA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IG5vcm1hbGl6ZVJvb3REb21haW4ocmF3KSB7CiAgICAgICAgbGV0IHMgPSBTdHJpbmcocmF3IHx8
ICcnKS50cmltKCk7CiAgICAgICAgaWYgKCFzKSByZXR1cm4gJyc7CiAgICAgICAgcyA9IHMucmVw
bGFjZSgvXi1ccyovLCAnJykudHJpbSgpOwogICAgICAgIGNvbnN0IHJ1bGVNYXRjaCA9IC9eRE9N
QUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHMpOwogICAgICAgIGlmIChy
dWxlTWF0Y2gpIHMgPSBydWxlTWF0Y2hbMV0udHJpbSgpOwogICAgICAgIHMgPSBzLnJlcGxhY2Uo
L15bYS16QS1aXVthLXpBLVowLTkrLi1dKjpcL1wvLywgJycpOwogICAgICAgIHMgPSBzLnNwbGl0
KC9bLz8jXS8pWzBdOwogICAgICAgIGlmIChzLmluY2x1ZGVzKCdAJykpIHMgPSBzLnNwbGl0KCdA
JykucG9wKCk7CiAgICAgICAgaWYgKHMuc3RhcnRzV2l0aCgnWycpKSByZXR1cm4gJyc7CiAgICAg
ICAgcyA9IHMuc3BsaXQoJzonKVswXS50b0xvd2VyQ2FzZSgpLnJlcGxhY2UoL15cLit8XC4rJC9n
LCAnJyk7CiAgICAgICAgaWYgKCFzIHx8IHMubGVuZ3RoID4gMjUzIHx8ICFzLmluY2x1ZGVzKCcu
JykpIHJldHVybiAnJzsKICAgICAgICBpZiAoL15cZCsoPzpcLlxkKyl7M30kLy50ZXN0KHMpKSBy
ZXR1cm4gJyc7CiAgICAgICAgY29uc3QgbGFiZWxzID0gcy5zcGxpdCgnLicpOwogICAgICAgIGZv
ciAoY29uc3QgbGJsIG9mIGxhYmVscykgewogICAgICAgICAgaWYgKCEvXlthLXowLTldKD86W2Et
ejAtOS1dezAsNjF9W2EtejAtOV0pPyQvLnRlc3QobGJsKSkgcmV0dXJuICcnOwogICAgICAgIH0K
ICAgICAgICBpZiAoIS9bYS16XS8udGVzdChsYWJlbHNbbGFiZWxzLmxlbmd0aCAtIDFdKSkgcmV0
dXJuICcnOwogICAgICAgIGlmIChNVUxUSV9QQVJUX1NVRkZJWEVTLmhhcyhzKSkgcmV0dXJuIHM7
CiAgICAgICAgaWYgKGxhYmVscy5sZW5ndGggPj0gMyAmJiBNVUxUSV9QQVJUX1NVRkZJWEVTLmhh
cyhsYWJlbHMuc2xpY2UoLTIpLmpvaW4oJy4nKSkpIHsKICAgICAgICAgIHJldHVybiBsYWJlbHMu
c2xpY2UoLTMpLmpvaW4oJy4nKTsKICAgICAgICB9CiAgICAgICAgcmV0dXJuIGxhYmVscy5zbGlj
ZSgtMikuam9pbignLicpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBnZXRHcm91cElkcygpIHsK
ICAgICAgICBjb25zdCBpZHMgPSBBcnJheS5pc0FycmF5KHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBz
KSAmJiBzdGF0ZS5kckRhdGEuYWxsX2dyb3Vwcy5sZW5ndGgKICAgICAgICAgID8gc3RhdGUuZHJE
YXRhLmFsbF9ncm91cHMKICAgICAgICAgIDogWydjbl9wYXBlcnMnLCAnZW5fcGFwZXJzJywgJ2Nh
bXB1c19jb21tb24nLCAnY3VzdG9tJywgJ2RpcmVjdF9pcHMnXTsKICAgICAgICByZXR1cm4gaWRz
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
ICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbScsICdkaXJlY3RfaXBzJ10KICAgICAgICAgIH07CiAg
ICAgICAgICBzdGF0ZS5kckxvYWRlZCA9IHRydWU7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxl
cygpOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgcnVsZXNOYXYuaW5uZXJIVE1M
ID0gYDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0icGFkZGluZzoxMnB4O2NvbG9yOnZhcigtLWRh
bmdlcikiPuWKoOi9veWksei0pe+8miR7ZXNjYXBlSHRtbChlcnIubWVzc2FnZSl9PC9kaXY+YDsK
ICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuZHJMb2FkaW5nID0gZmFsc2U7CiAg
ICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBzYXZlRGlyZWN0UnVsZXMobmV4
dFBheWxvYWQsIHN1Y2Nlc3NNc2cpIHsKICAgICAgICBpZiAoc3RhdGUuZHJTYXZpbmcpIHJldHVy
biBmYWxzZTsKICAgICAgICBzdGF0ZS5kclNhdmluZyA9IHRydWU7CiAgICAgICAgY29uc3QgYWRk
QnRuID0gJCgnI2RyLWFkZC1idG4nKTsKICAgICAgICBpZiAoYWRkQnRuKSBhZGRCdG4uZGlzYWJs
ZWQgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCBkYXRhID0gYXdhaXQgcmVx
dWVzdCgnL2RpcmVjdC1ydWxlcycsIHsKICAgICAgICAgICAgbWV0aG9kOiAnUFVUJywKICAgICAg
ICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoewogICAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBz
OiBuZXh0UGF5bG9hZC5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgICBkaXNhYmxlZF9kb21h
aW5zOiBuZXh0UGF5bG9hZC5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBuZXh0UGF5bG9hZC5jdXN0b21fZW50cmllcwogICAgICAgICAgICB9KQogICAgICAg
ICAgfSk7CiAgICAgICAgICBzdGF0ZS5kckRhdGEgPSB7CiAgICAgICAgICAgIHByZXNldHM6IGRh
dGEucHJlc2V0cyB8fCBzdGF0ZS5kckRhdGEucHJlc2V0cywKICAgICAgICAgICAgZW5hYmxlZF9n
cm91cHM6IEFycmF5LmlzQXJyYXkoZGF0YS5lbmFibGVkX2dyb3VwcykgPyBkYXRhLmVuYWJsZWRf
Z3JvdXBzIDogbmV4dFBheWxvYWQuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVk
X2RvbWFpbnM6IEFycmF5LmlzQXJyYXkoZGF0YS5kaXNhYmxlZF9kb21haW5zKSA/IGRhdGEuZGlz
YWJsZWRfZG9tYWlucyA6IG5leHRQYXlsb2FkLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAg
IGN1c3RvbV9lbnRyaWVzOiBBcnJheS5pc0FycmF5KGRhdGEuY3VzdG9tX2VudHJpZXMpID8gZGF0
YS5jdXN0b21fZW50cmllcyA6IG5leHRQYXlsb2FkLmN1c3RvbV9lbnRyaWVzLAogICAgICAgICAg
ICBhbGxfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEuYWxsX2dyb3VwcykgJiYgZGF0YS5hbGxf
Z3JvdXBzLmxlbmd0aCA/IGRhdGEuYWxsX2dyb3VwcyA6IHN0YXRlLmRyRGF0YS5hbGxfZ3JvdXBz
CiAgICAgICAgICB9OwogICAgICAgICAgc3RhdGUuZHJMb2FkZWQgPSB0cnVlOwogICAgICAgICAg
cmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNj
ZXNzTXNnKTsKICAgICAgICAgIHJldHVybiB0cnVlOwogICAgICAgIH0gY2F0Y2ggKGVycikgewog
ICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAgcmV0dXJuIGZhbHNl
OwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5kclNhdmluZyA9IGZhbHNlOwog
ICAgICAgICAgY29uc3QgYnRuQWZ0ZXIgPSAkKCcjZHItYWRkLWJ0bicpOwogICAgICAgICAgaWYg
KGJ0bkFmdGVyKSBidG5BZnRlci5kaXNhYmxlZCA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gbGF0ZW5jeUNsYXNzKG1zKSB7CiAgICAgICAgaWYgKG1zID09PSBudWxs
IHx8IG1zID09PSB1bmRlZmluZWQpIHJldHVybiAnZmFzdCc7CiAgICAgICAgaWYgKG1zIDwgMTUw
KSByZXR1cm4gJ2Zhc3QnOwogICAgICAgIGlmIChtcyA8PSA0MDApIHJldHVybiAnbWlkJzsKICAg
ICAgICByZXR1cm4gJ3Nsb3cnOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJEb21haW5D
aGVja0JhZGdlKGRvbWFpbikgewogICAgICAgIGNvbnN0IHJlcyA9IHN0YXRlLmRyQ2hlY2tzW2Rv
bWFpbl07CiAgICAgICAgaWYgKCFyZXMpIHJldHVybiAnJzsKICAgICAgICBpZiAocmVzLm9rKSB7
CiAgICAgICAgICBjb25zdCBsYXRIdG1sID0gcmVzLnN0YXR1cyA9PT0gJ3N1ZmZpeCcKICAgICAg
ICAgICAgPyAnPHNwYW4gY2xhc3M9ImRyLWxhdCBmYXN0Ij7lkI7nvIA8L3NwYW4+JwogICAgICAg
ICAgICA6ICh0eXBlb2YgcmVzLmxhdGVuY3lfbXMgPT09ICdudW1iZXInCiAgICAgICAgICAgICAg
PyBgPHNwYW4gY2xhc3M9ImRyLWxhdCAke2xhdGVuY3lDbGFzcyhyZXMubGF0ZW5jeV9tcyl9Ij4k
e3Jlcy5sYXRlbmN5X21zfW1zPC9zcGFuPmAKICAgICAgICAgICAgICA6ICcnKTsKICAgICAgICAg
IHJldHVybiBgPHNwYW4gY2xhc3M9ImRyLXN0YXR1cyIgdGl0bGU9IiR7ZXNjYXBlSHRtbChyZXMu
bWVzc2FnZSB8fCAn5Y+v5q2j5bi46L+e5o6lJyl9Ij48c3BhbiBjbGFzcz0iZHItbWFyay1vayI+
4pyTPC9zcGFuPiR7bGF0SHRtbH08L3NwYW4+YDsKICAgICAgICB9CiAgICAgICAgcmV0dXJuIGA8
c3BhbiBjbGFzcz0iZHItc3RhdHVzIiB0aXRsZT0iJHtlc2NhcGVIdG1sKHJlcy5tZXNzYWdlIHx8
ICfml6Dms5Xov57mjqUnKX0iPjxzcGFuIGNsYXNzPSJkci1tYXJrLWZhaWwiPuKclTwvc3Bhbj48
L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY29sbGVjdEdyb3VwRG9tYWlucyhnaWQp
IHsKICAgICAgICBpZiAoZ2lkID09PSBEUl9JUF9HUk9VUF9JRCkgcmV0dXJuIFtdOwogICAgICAg
IGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgY29uc3QgbGlzdCA9IGlu
Zm8uZG9tYWlucy5tYXAoZCA9PiBkLmRvbWFpbik7CiAgICAgICAgKHN0YXRlLmRyRGF0YS5jdXN0
b21fZW50cmllcyB8fCBbXSkuZm9yRWFjaChlID0+IHsKICAgICAgICAgIGlmIChlLmdyb3VwID09
PSBnaWQgJiYgIWxpc3QuaW5jbHVkZXMoZS5kb21haW4pKSBsaXN0LnB1c2goZS5kb21haW4pOwog
ICAgICAgIH0pOwogICAgICAgIHJldHVybiBsaXN0OwogICAgICB9CgogICAgICBmdW5jdGlvbiBj
b2xsZWN0QWxsRGlyZWN0RG9tYWlucygpIHsKICAgICAgICBjb25zdCBhbGwgPSBbXTsKICAgICAg
ICBjb25zdCBzZWVuID0gbmV3IFNldCgpOwogICAgICAgIGdldEdyb3VwSWRzKCkuZm9yRWFjaChn
aWQgPT4gewogICAgICAgICAgaWYgKGdpZCA9PT0gRFJfSVBfR1JPVVBfSUQpIHJldHVybjsKICAg
ICAgICAgIGNvbGxlY3RHcm91cERvbWFpbnMoZ2lkKS5mb3JFYWNoKGQgPT4gewogICAgICAgICAg
ICBpZiAoIXNlZW4uaGFzKGQpKSB7IHNlZW4uYWRkKGQpOyBhbGwucHVzaChkKTsgfQogICAgICAg
ICAgfSk7CiAgICAgICAgfSk7CiAgICAgICAgcmV0dXJuIGFsbDsKICAgICAgfQoKICAgICAgYXN5
bmMgZnVuY3Rpb24gcnVuQWxsRGlyZWN0RG9tYWluQ2hlY2tzKCkgewogICAgICAgIGlmIChzdGF0
ZS5kckNoZWNraW5nKSByZXR1cm47CiAgICAgICAgY29uc3Qgbm9ybWFsRG9tYWlucyA9IFtdOwog
ICAgICAgIGNvbnN0IG5vcm1hbFNlZW4gPSBuZXcgU2V0KCk7CiAgICAgICAgZ2V0R3JvdXBJZHMo
KS5mb3JFYWNoKGdpZCA9PiB7CiAgICAgICAgICBpZiAoZ2lkID09PSBEUl9JUF9HUk9VUF9JRCB8
fCBnaWQgPT09IERSX0NOX0lQVjZfR1JPVVBfSUQpIHJldHVybjsKICAgICAgICAgIGNvbGxlY3RH
cm91cERvbWFpbnMoZ2lkKS5mb3JFYWNoKGQgPT4gewogICAgICAgICAgICBpZiAoIW5vcm1hbFNl
ZW4uaGFzKGQpKSB7IG5vcm1hbFNlZW4uYWRkKGQpOyBub3JtYWxEb21haW5zLnB1c2goZCk7IH0K
ICAgICAgICAgIH0pOwogICAgICAgIH0pOwogICAgICAgIGNvbnN0IHY2RG9tYWlucyA9IGNvbGxl
Y3RHcm91cERvbWFpbnMoRFJfQ05fSVBWNl9HUk9VUF9JRCk7CiAgICAgICAgaWYgKCFub3JtYWxE
b21haW5zLmxlbmd0aCAmJiAhdjZEb21haW5zLmxlbmd0aCkgewogICAgICAgICAgdG9hc3QoJ+W9
k+WJjeayoeacieWPr+ajgOa1i+eahOe9keermScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwog
ICAgICAgIH0KICAgICAgICBzdGF0ZS5kckNoZWNraW5nID0gdHJ1ZTsKICAgICAgICByZW5kZXJE
aXJlY3RSdWxlcygpOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25zdCB0YXNrcyA9IFtdOwog
ICAgICAgICAgaWYgKG5vcm1hbERvbWFpbnMubGVuZ3RoKSB7CiAgICAgICAgICAgIHRhc2tzLnB1
c2gocmVxdWVzdCgnL2RpcmVjdC1ydWxlcy9jaGVjaycsIHsKICAgICAgICAgICAgICBtZXRob2Q6
ICdQT1NUJywKICAgICAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IGRvbWFpbnM6IG5v
cm1hbERvbWFpbnMsIGlwdjZfb25seTogZmFsc2UgfSkKICAgICAgICAgICAgfSkpOwogICAgICAg
ICAgfQogICAgICAgICAgaWYgKHY2RG9tYWlucy5sZW5ndGgpIHsKICAgICAgICAgICAgdGFza3Mu
cHVzaChyZXF1ZXN0KCcvZGlyZWN0LXJ1bGVzL2NoZWNrJywgewogICAgICAgICAgICAgIG1ldGhv
ZDogJ1BPU1QnLAogICAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgZG9tYWluczog
djZEb21haW5zLCBpcHY2X29ubHk6IHRydWUgfSkKICAgICAgICAgICAgfSkpOwogICAgICAgICAg
fQogICAgICAgICAgY29uc3QgcmVzcG9uc2VzID0gYXdhaXQgUHJvbWlzZS5hbGwodGFza3MpOwog
ICAgICAgICAgbGV0IG9rVG90YWwgPSAwOwogICAgICAgICAgbGV0IGZhaWxUb3RhbCA9IDA7CiAg
ICAgICAgICByZXNwb25zZXMuZm9yRWFjaChkYXRhID0+IHsKICAgICAgICAgICAgKGRhdGEucmVz
dWx0cyB8fCBbXSkuZm9yRWFjaChpdGVtID0+IHsKICAgICAgICAgICAgICBpZiAoaXRlbSAmJiBp
dGVtLmRvbWFpbikgc3RhdGUuZHJDaGVja3NbaXRlbS5kb21haW5dID0gaXRlbTsKICAgICAgICAg
ICAgfSk7CiAgICAgICAgICAgIGNvbnN0IHMgPSBkYXRhLnN1bW1hcnkgfHwgeyBvazogMCwgZmFp
bDogMCB9OwogICAgICAgICAgICBva1RvdGFsICs9IE51bWJlcihzLm9rIHx8IDApOwogICAgICAg
ICAgICBmYWlsVG90YWwgKz0gTnVtYmVyKHMuZmFpbCB8fCAwKTsKICAgICAgICAgIH0pOwogICAg
ICAgICAgdG9hc3QoYOWFqOmDqOe9keermeajgOa1i+WujOaIkO+8mui/numAmiAke29rVG90YWx9
77yM5aSx6LSlICR7ZmFpbFRvdGFsfWApOwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAg
ICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAg
ICBzdGF0ZS5kckNoZWNraW5nID0gZmFsc2U7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygp
OwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gc3VtbWFyaXplQ2hlY2tzKGRvbWFp
bnMpIHsKICAgICAgICBsZXQgY2hlY2tlZCA9IDAsIG9rID0gMCwgZmFpbCA9IDA7CiAgICAgICAg
Y29uc3QgbGF0cyA9IFtdOwogICAgICAgIGRvbWFpbnMuZm9yRWFjaChkID0+IHsKICAgICAgICAg
IGNvbnN0IHIgPSBzdGF0ZS5kckNoZWNrc1tkXTsKICAgICAgICAgIGlmICghcikgcmV0dXJuOwog
ICAgICAgICAgY2hlY2tlZCArPSAxOwogICAgICAgICAgaWYgKHIub2spIHsKICAgICAgICAgICAg
b2sgKz0gMTsKICAgICAgICAgICAgaWYgKHR5cGVvZiByLmxhdGVuY3lfbXMgPT09ICdudW1iZXIn
KSBsYXRzLnB1c2goci5sYXRlbmN5X21zKTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAg
IGZhaWwgKz0gMTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgICBjb25zdCBhdmcgPSBs
YXRzLmxlbmd0aCA/IE1hdGgucm91bmQobGF0cy5yZWR1Y2UoKGEsIGIpID0+IGEgKyBiLCAwKSAv
IGxhdHMubGVuZ3RoKSA6IG51bGw7CiAgICAgICAgcmV0dXJuIHsgdG90YWw6IGRvbWFpbnMubGVu
Z3RoLCBjaGVja2VkLCBvaywgZmFpbCwgYXZnIH07CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0
aW9uIHJ1bkRpcmVjdERvbWFpbkNoZWNrKGRvbWFpbnMsIGxhYmVsLCBpcHY2T25seSA9IGZhbHNl
KSB7CiAgICAgICAgaWYgKHN0YXRlLmRyQ2hlY2tpbmcpIHJldHVybjsKICAgICAgICBpZiAoIWRv
bWFpbnMubGVuZ3RoKSB7CiAgICAgICAgICB0b2FzdCgn5b2T5YmN5rKh5pyJ5Y+v5qOA5rWL55qE
572R56uZJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIHN0YXRl
LmRyQ2hlY2tpbmcgPSB0cnVlOwogICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAg
dHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvZGlyZWN0LXJ1bGVz
L2NoZWNrJywgewogICAgICAgICAgICBtZXRob2Q6ICdQT1NUJywKICAgICAgICAgICAgYm9keTog
SlNPTi5zdHJpbmdpZnkoeyBkb21haW5zLCBpcHY2X29ubHk6IEJvb2xlYW4oaXB2Nk9ubHkpIH0p
CiAgICAgICAgICB9KTsKICAgICAgICAgIChkYXRhLnJlc3VsdHMgfHwgW10pLmZvckVhY2goaXRl
bSA9PiB7CiAgICAgICAgICAgIGlmIChpdGVtICYmIGl0ZW0uZG9tYWluKSBzdGF0ZS5kckNoZWNr
c1tpdGVtLmRvbWFpbl0gPSBpdGVtOwogICAgICAgICAgfSk7CiAgICAgICAgICBjb25zdCBzID0g
ZGF0YS5zdW1tYXJ5IHx8IHsgb2s6IDAsIGZhaWw6IDAgfTsKICAgICAgICAgIHRvYXN0KGAke2xh
YmVsfeWujOaIkO+8mui/numAmiAke3Mub2t977yM5aSx6LSlICR7cy5mYWlsfWApOwogICAgICAg
IH0gY2F0Y2ggKGVycikgewogICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAg
ICAgIH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5kckNoZWNraW5nID0gZmFsc2U7CiAgICAg
ICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rp
b24gcmVuZGVyRGlyZWN0UnVsZXMoKSB7CiAgICAgICAgY29uc3QgZ3JvdXBJZHMgPSBnZXRHcm91
cElkcygpOwogICAgICAgIGNvbnN0IGVuYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5l
bmFibGVkX2dyb3VwcyB8fCBbXSk7CiAgICAgICAgY29uc3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0
KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICBjb25zdCBjdXN0
b21FbnRyaWVzID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdOwogICAgICAgIGNv
bnN0IGFjdGl2ZUNhdCA9IHN0YXRlLmRyQWN0aXZlQ2F0OwoKICAgICAgICBjb25zdCBjb25maWd1
cmVkVXNlcnMgPSBzdGF0ZS51c2Vycy5maWx0ZXIodSA9PiBBcnJheS5pc0FycmF5KHUuZGlyZWN0
X3J1bGVfZ3JvdXBzKSAmJiB1LmRpcmVjdF9ydWxlX2dyb3Vwcy5sZW5ndGggPiAwKS5sZW5ndGg7
CiAgICAgICAgY29uc3QgZ2xvYmFsU3VtbWFyeSA9IHN1bW1hcml6ZUNoZWNrcyhjb2xsZWN0QWxs
RGlyZWN0RG9tYWlucygpKTsKICAgICAgICBjb25zdCBnbG9iYWxBdmdIdG1sID0gZ2xvYmFsU3Vt
bWFyeS5hdmcgIT09IG51bGwKICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1sYXQgJHtsYXRl
bmN5Q2xhc3MoZ2xvYmFsU3VtbWFyeS5hdmcpfSI+5Z2HICR7Z2xvYmFsU3VtbWFyeS5hdmd9bXM8
L3NwYW4+YAogICAgICAgICAgOiAnJzsKICAgICAgICBjb25zdCBnbG9iYWxTdGF0dXNIdG1sID0g
c3RhdGUuZHJDaGVja2luZwogICAgICAgICAgPyAnPHNwYW4gY2xhc3M9ImRyLW1pbmktc3BpbiI+
PC9zcGFuPjxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbjowIj7mo4DmtYvkuK3igKY8
L3NwYW4+JwogICAgICAgICAgOiAoZ2xvYmFsU3VtbWFyeS5jaGVja2VkCiAgICAgICAgICAgID8g
YDxzcGFuIGNsYXNzPSJkci1zdGF0LW9rIj7inJMgJHtnbG9iYWxTdW1tYXJ5Lm9rfTwvc3Bhbj48
c3BhbiBjbGFzcz0iZHItc3RhdC1mYWlsIj7inJUgJHtnbG9iYWxTdW1tYXJ5LmZhaWx9PC9zcGFu
PiR7Z2xvYmFsQXZnSHRtbH1gCiAgICAgICAgICAgIDogYDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5
bGU9Im1hcmdpbjowIj7lhbEgJHtnbG9iYWxTdW1tYXJ5LnRvdGFsfSDnq5kgwrcg5pyq5qOA5rWL
PC9zcGFuPmApOwoKICAgICAgICBydWxlc05hdi5pbm5lckhUTUwgPSBncm91cElkcy5tYXAoZ2lk
ID0+IHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAg
ICBjb25zdCBpc0dyb3VwT24gPSBlbmFibGVkU2V0LmhhcyhnaWQpOwogICAgICAgICAgY29uc3Qg
Y3VzdG9tSW5Hcm91cCA9IGN1c3RvbUVudHJpZXMuZmlsdGVyKGUgPT4gZS5ncm91cCA9PT0gZ2lk
KTsKICAgICAgICAgIGNvbnN0IHRvdGFsQ291bnQgPSBpbmZvLmRvbWFpbnMubGVuZ3RoICsgY3Vz
dG9tSW5Hcm91cC5sZW5ndGg7CiAgICAgICAgICBjb25zdCBvbkNvdW50ID0gaW5mby5kb21haW5z
LmZpbHRlcihkID0+ICFkaXNhYmxlZFNldC5oYXMoZC5kb21haW4pKS5sZW5ndGgKICAgICAgICAg
ICAgKyBjdXN0b21Jbkdyb3VwLmZpbHRlcihlID0+IGUuZW5hYmxlZCAhPT0gZmFsc2UpLmxlbmd0
aDsKICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0g
Z2lkID8gJyBhY3RpdmUnIDogJyd9IiBkYXRhLWRyLWNhdD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4K
ICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9InJ1bGUtY2F0LXRpdGxlIj4ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9PC9kaXY+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQtc3ViIj4ke2lzR3JvdXBPbiA/IGDlt7Ll
kK/nlKggJHtvbkNvdW50fS8ke3RvdGFsQ291bnR9IOS4que9keermWAgOiAn5pW057uE5bey5YWz
6ZetJ308L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
InN3aXRjaCR7aXNHcm91cE9uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dp
dGNoIiBhcmlhLWNoZWNrZWQ9IiR7aXNHcm91cE9ufSIgZGF0YS1kci10b2dnbGUtZ3JvdXA9IiR7
ZXNjYXBlSHRtbChnaWQpfSIgYXJpYS1sYWJlbD0i5YiH5o2iICR7ZXNjYXBlSHRtbChpbmZvLnRp
dGxlKX0g5YWo5bGA5byA5YWzIj48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAg
fSkuam9pbignJykgKyBgCiAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kaXZpZGVyIj48L2Rp
dj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImRyLWdsb2JhbC1jaGVjayI+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRyLWdsb2JhbC1yb3ciPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUt
Y2F0LXRpdGxlIj7lhajlsYDov57pgJrmgKc8L2Rpdj4KICAgICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1jaGVjay1hbGw9IjEiICR7c3RhdGUu
ZHJDaGVja2luZyA/ICdkaXNhYmxlZCcgOiAnJ30+JHtzdGF0ZS5kckNoZWNraW5nID8gJ+ajgOa1
i+S4reKApicgOiAn5YWo6YOo5qOA5rWLJ308L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9ImRyLWdsb2JhbC1zdGF0cyI+JHtnbG9iYWxTdGF0dXNIdG1s
fTwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdCR7
YWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJyBhY3RpdmUnIDogJyd9IiBkYXRhLWRyLWNhdD0idXNl
cnMiPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0icnVsZS1jYXQtdGl0bGUiPueUn+aViOeUqOaItzwvZGl2PgogICAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXN1YiI+5bey6YWN572uICR7Y29uZmlndXJlZFVzZXJz
fS8ke3N0YXRlLnVzZXJzLmxlbmd0aH0g5Lq6PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2Uke2NvbmZpZ3VyZWRVc2VycyA/ICcgZ29vZCcgOiAn
J30iPiR7Y29uZmlndXJlZFVzZXJzfeS6ujwvc3Bhbj4KICAgICAgICAgIDwvZGl2PmA7CgogICAg
ICAgIGlmIChhY3RpdmVDYXQgPT09ICd1c2VycycpIHsKICAgICAgICAgIGNvbnN0IHVzZXJSb3dz
ID0gc3RhdGUudXNlcnMubWFwKHUgPT4gewogICAgICAgICAgICBjb25zdCB1R3JvdXBzID0gQXJy
YXkuaXNBcnJheSh1LmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1LmRpcmVjdF9ydWxlX2dyb3VwcyA6
IFtdOwogICAgICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwodS51c2VybmFtZSk7CiAg
ICAgICAgICAgIGNvbnN0IGFsbE9uID0gZ3JvdXBJZHMuZXZlcnkoZ2lkID0+IHVHcm91cHMuaW5j
bHVkZXMoZ2lkKSk7CiAgICAgICAgICAgIGNvbnN0IHBpbGxzID0gZ3JvdXBJZHMubWFwKGdpZCA9
PiB7CiAgICAgICAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAg
ICAgICAgICBjb25zdCBjaGVja2VkID0gdUdyb3Vwcy5pbmNsdWRlcyhnaWQpOwogICAgICAgICAg
ICAgIGNvbnN0IGdPZmYgPSAhZW5hYmxlZFNldC5oYXMoZ2lkKTsKICAgICAgICAgICAgICByZXR1
cm4gYDxidXR0b24gY2xhc3M9ImdycC1waWxsJHtjaGVja2VkID8gJyBvbicgOiAnJ30ke2dPZmYg
PyAnIGdsb2JhbC1vZmYnIDogJyd9IiB0eXBlPSJidXR0b24iCiAgICAgICAgICAgICAgICB0aXRs
ZT0iJHtnT2ZmID8gJ+ivpeWIhue7hOWcqOW3puS+p+WFqOWxgOW3suWFs+mXre+8iOWPluS6pOmb
huaaguS4jeeUn+aViO+8iScgOiAn54K55Ye75YiH5o2i6K+l55So5oi35piv5ZCm5ZCv55So5q2k
5YiG57uEJ30iCiAgICAgICAgICAgICAgICBkYXRhLWRyLXVzZXItcGlsbD0iJHt1bmFtZX0iIGRh
dGEtZHItZ2lkPSIke2VzY2FwZUh0bWwoZ2lkKX0iPiR7Y2hlY2tlZCA/ICfinJMgJyA6ICcnfSR7
ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX0ke2dPZmYgPyAn77yI5YWo5bGA5YWz77yJJyA6ICcnfTwv
YnV0dG9uPmA7CiAgICAgICAgICAgIH0pLmpvaW4oJycpOwogICAgICAgICAgICByZXR1cm4gYDxk
aXYgY2xhc3M9InNpdGUtaXRlbSIgc3R5bGU9ImZsZXgtZGlyZWN0aW9uOmNvbHVtbjthbGlnbi1p
dGVtczpzdHJldGNoO2dhcDo2cHgiPgogICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47Z2Fw
OjEwcHgiPgogICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0
ZW1zOmNlbnRlcjtnYXA6MTBweDttaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9ImF2YXRhciR7dS5pc19hZG1pbiA/ICcgYWRtJyA6ICcnfSIgc3R5bGU9IndpZHRoOjMw
cHg7aGVpZ2h0OjMwcHg7Zm9udC1zaXplOjEycHg7Ym9yZGVyLXJhZGl1czo4cHgiPiR7ZXNjYXBl
SHRtbCgodS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpfTwvZGl2
PgogICAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1uYW1lIj4ke3VuYW1lfSR7dS5ub3RlID8gYCA8c3Bh
biBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXdlaWdodDo0MDAiPsK3ICR7ZXNjYXBlSHRtbCh1
Lm5vdGUpfTwvc3Bhbj5gIDogJyd9PC9kaXY+CiAgICAgICAgICAgICAgICAgICAgPGRpdiBjbGFz
cz0idi1zdWIiIHN0eWxlPSJmb250LXNpemU6MTFweCI+JHt1LnN1Yl9tb2RlID09PSAnbm9ybWFs
JyA/ICfnp5HlrabkuIrnvZEnIDogJ+agoeWbreWFjea1gSd9IMK3IOW3sumAiSAke3VHcm91cHMu
bGVuZ3RofS8ke2dyb3VwSWRzLmxlbmd0aH0g57uEPC9kaXY+CiAgICAgICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci11c2VyLWFsbD0iJHt1bmFtZX0iPiR7YWxs
T24gPyAn5riF56m6JyA6ICflhajpgIknfTwvYnV0dG9uPgogICAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImdycC1waWxscyI+JHtwaWxsc308L2Rpdj4KICAgICAg
ICAgICAgPC9kaXY+YDsKICAgICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICAgIHJ1bGVzRGV0
YWlsLmlubmVySFRNTCA9IGAKICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsLWhl
YWQiPgogICAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgICA8c3Ryb25nIHN0eWxlPSJm
b250LXNpemU6MTZweCI+55Sf5pWI55So5oi35LiO5YiG57uE6YWN572uPC9zdHJvbmc+CiAgICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+5oyJ55So5oi35Yu+6YCJ6KaB5ZCv55So55qE
55u06L+e5YiG57uE77yb5LiO5bem5L6n5YiG57uE55qE5YWo5bGA5byA5YWz5Y+W5Lqk6ZuG55Sf
5pWIPC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBzdHlsZT0i
ZGlzcGxheTpmbGV4O2dhcDo4cHgiPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItYnVsay11c2Vycz0iYWxsIj7lhajlkZjlhajpgIk8
L2J1dHRvbj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBkYXRhLWRyLWJ1bGstdXNlcnM9Im5vbmUiPuWFqOWRmOa4heepujwvYnV0dG9uPgogICAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBzdHls
ZT0iZGlzcGxheTpncmlkO2dhcDoxMHB4Ij4ke3VzZXJSb3dzIHx8ICc8ZGl2IGNsYXNzPSJ2LXN1
YiI+5pqC5peg55So5oi3PC9kaXY+J308L2Rpdj5gOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KCiAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oYWN0aXZlQ2F0KTsKICAgICAg
ICBjb25zdCBpc0dyb3VwT24gPSBlbmFibGVkU2V0LmhhcyhhY3RpdmVDYXQpOwogICAgICAgIGNv
bnN0IGlzSXBHcm91cCA9IGFjdGl2ZUNhdCA9PT0gRFJfSVBfR1JPVVBfSUQ7CiAgICAgICAgY29u
c3QgaXNDblY2R3JvdXAgPSBhY3RpdmVDYXQgPT09IERSX0NOX0lQVjZfR1JPVVBfSUQ7CiAgICAg
ICAgY29uc3QgY3VzdG9tSW5Hcm91cCA9IGN1c3RvbUVudHJpZXMKICAgICAgICAgIC5tYXAoKGVu
dHJ5LCBpZHgpID0+ICh7IGVudHJ5LCBpZHggfSkpCiAgICAgICAgICAuZmlsdGVyKGl0ZW0gPT4g
aXRlbS5lbnRyeS5ncm91cCA9PT0gYWN0aXZlQ2F0KTsKCiAgICAgICAgY29uc3QgY3VzdG9tQ2Fy
ZHMgPSBjdXN0b21Jbkdyb3VwLm1hcCgoeyBlbnRyeSwgaWR4IH0pID0+IHsKICAgICAgICAgIGNv
bnN0IGlzT24gPSBlbnRyeS5lbmFibGVkICE9PSBmYWxzZTsKICAgICAgICAgIGNvbnN0IGlzVjYg
PSBTdHJpbmcoZW50cnkuZG9tYWluIHx8ICcnKS5pbmNsdWRlcygnOicpOwogICAgICAgICAgY29u
c3QgdGFnSHRtbCA9IGlzSXBHcm91cAogICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iaXAtZmFt
JHtpc1Y2ID8gJyB2NicgOiAnJ30iIHN0eWxlPSJtYXJnaW4tbGVmdDo1cHgiPiR7aXNWNiA/ICdJ
UHY2JyA6ICdJUHY0J308L3NwYW4+YAogICAgICAgICAgICA6ICc8c3BhbiBjbGFzcz0iYmFkZ2Ug
YWNjZW50IiBzdHlsZT0iZm9udC1zaXplOjEwcHg7cGFkZGluZzoxcHggNnB4O21hcmdpbi1sZWZ0
OjRweCI+5paw5aKePC9zcGFuPic7CiAgICAgICAgICBjb25zdCBjaGVja0h0bWwgPSBpc0lwR3Jv
dXAgPyAnJyA6IHJlbmRlckRvbWFpbkNoZWNrQmFkZ2UoZW50cnkuZG9tYWluKTsKICAgICAgICAg
IGNvbnN0IHJ1bGVEaXNwID0gaXNDblY2R3JvdXAKICAgICAgICAgICAgPyBgRE9NQUlOLVNVRkZJ
WCwke2VudHJ5LmRvbWFpbn0s8J+HqPCfh7Mg5Zu95YaFSVB2NuebtOi/nmAKICAgICAgICAgICAg
OiBmb3JtYXREaXJlY3RSdWxlRGlzcGxheShhY3RpdmVDYXQsIGVudHJ5LmRvbWFpbik7CiAgICAg
ICAgICByZXR1cm4gYDxkaXYgY2xhc3M9InNpdGUtaXRlbSR7IWlzR3JvdXBPbiB8fCAhaXNPbiA/
ICcgb2ZmJyA6ICcnfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLW5hbWUiPiR7ZXNjYXBlSHRtbChlbnRyeS5sYWJl
bCB8fCBlbnRyeS5kb21haW4pfSR7dGFnSHRtbH08L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJzaXRlLWRvbWFpbiI+JHtlc2NhcGVIdG1sKHJ1bGVEaXNwKX08L2Rpdj4KICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVt
czpjZW50ZXI7Z2FwOjZweDtmbGV4OjAgMCBhdXRvIj4KICAgICAgICAgICAgICAke2NoZWNrSHRt
bH0KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9uJyA6ICcn
fSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09ufSIgZGF0
YS1kci10b2dnbGUtY3VzdG9tPSIke2lkeH0iIGFyaWEtbGFiZWw9IuW8gOWFsyAke2VzY2FwZUh0
bWwoZW50cnkuZG9tYWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1kZWwtY3VzdG9tPSIke2lkeH0i
PuWIoDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAg
ICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IHByZXNldENhcmRzID0gaW5mby5kb21haW5z
Lm1hcChpdGVtID0+IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSAhZGlzYWJsZWRTZXQuaGFzKGl0
ZW0uZG9tYWluKTsKICAgICAgICAgIGNvbnN0IHJ1bGVEaXNwID0gaXNDblY2R3JvdXAKICAgICAg
ICAgICAgPyBgRE9NQUlOLVNVRkZJWCwke2l0ZW0uZG9tYWlufSzwn4eo8J+HsyDlm73lhoVJUHY2
55u06L+eYAogICAgICAgICAgICA6IGBET01BSU4tU1VGRklYLCR7aXRlbS5kb21haW59YDsKICAg
ICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8ICFpc09u
ID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHtlc2NhcGVIdG1sKGl0ZW0ubGFi
ZWwgfHwgaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUt
ZG9tYWluIj4ke2VzY2FwZUh0bWwocnVsZURpc3ApfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtn
YXA6NnB4O2ZsZXg6MCAwIGF1dG8iPgogICAgICAgICAgICAgICR7cmVuZGVyRG9tYWluQ2hlY2tC
YWRnZShpdGVtLmRvbWFpbil9CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoJHtp
c09uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNr
ZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9nZ2xlLXByZXNldD0iJHtlc2NhcGVIdG1sKGl0ZW0uZG9t
YWluKX0iIGFyaWEtbGFiZWw9IuW8gOWFsyAke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfSI+PC9i
dXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICB9KS5q
b2luKCcnKTsKCiAgICAgICAgbGV0IHF1aWNrVjZIdG1sID0gJyc7CiAgICAgICAgaWYgKGlzSXBH
cm91cCkgewogICAgICAgICAgY29uc3QgZXhpc3RpbmdJcHMgPSBuZXcgU2V0KGN1c3RvbUluR3Jv
dXAubWFwKGl0ZW0gPT4gU3RyaW5nKGl0ZW0uZW50cnkuZG9tYWluIHx8ICcnKS50b0xvd2VyQ2Fz
ZSgpKSk7CiAgICAgICAgICBjb25zdCBzZXJ2ZXJWNnMgPSBbXTsKICAgICAgICAgIGNvbnN0IHNl
ZW5WNiA9IG5ldyBTZXQoKTsKICAgICAgICAgIChzdGF0ZS5hdmFpbGFibGVJcHMgfHwgW10pLmZv
ckVhY2goaXRlbSA9PiB7CiAgICAgICAgICAgIGNvbnN0IGlwID0gdHlwZW9mIGl0ZW0gPT09ICdz
dHJpbmcnID8gaXRlbSA6IChpdGVtICYmIGl0ZW0uaXAgPyBTdHJpbmcoaXRlbS5pcCkgOiAnJyk7
CiAgICAgICAgICAgIGlmIChpcCAmJiBpcC5pbmNsdWRlcygnOicpICYmICFzZWVuVjYuaGFzKGlw
LnRvTG93ZXJDYXNlKCkpKSB7CiAgICAgICAgICAgICAgc2VlblY2LmFkZChpcC50b0xvd2VyQ2Fz
ZSgpKTsKICAgICAgICAgICAgICBzZXJ2ZXJWNnMucHVzaChpcCk7CiAgICAgICAgICAgIH0KICAg
ICAgICAgIH0pOwogICAgICAgICAgaWYgKHNlcnZlclY2cy5sZW5ndGgpIHsKICAgICAgICAgICAg
Y29uc3QgY2hpcHMgPSBzZXJ2ZXJWNnMubWFwKGlwID0+IHsKICAgICAgICAgICAgICBjb25zdCBj
aWRyID0gYCR7aXAudG9Mb3dlckNhc2UoKX0vMTI4YDsKICAgICAgICAgICAgICBjb25zdCBhZGRl
ZCA9IGV4aXN0aW5nSXBzLmhhcyhjaWRyKTsKICAgICAgICAgICAgICByZXR1cm4gYDxidXR0b24g
Y2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtZHItcXVpY2stdjY9IiR7ZXNj
YXBlSHRtbChpcCl9IiAke2FkZGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke2FkZGVkID8gJ+KckyDl
t7Lmt7vliqAgJyA6ICfvvIsg5pys5py6SVB2NiAnfSR7ZXNjYXBlSHRtbChpcCl9PC9idXR0b24+
YDsKICAgICAgICAgICAgfSkuam9pbignJyk7CiAgICAgICAgICAgIHF1aWNrVjZIdG1sID0gYDxk
aXYgY2xhc3M9InByZXNldC1yb3ciIHN0eWxlPSJhbGlnbi1pdGVtczpjZW50ZXIiPjxzcGFuIGNs
YXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4O21hcmdpbi1yaWdodDoycHgiPuW/q+aN
t+Whq+WFpeacrOacuuWFrOe9kUlQdjbvvIjmlL7ooYxTU0jkuI7lkI7lj7DvvInvvJo8L3NwYW4+
JHtjaGlwc308L2Rpdj5gOwogICAgICAgICAgfQogICAgICAgIH0KCiAgICAgICAgbGV0IGJhdGNo
QmFySHRtbCA9ICcnOwogICAgICAgIGlmICghaXNJcEdyb3VwKSB7CiAgICAgICAgICBjb25zdCBn
cm91cERvbWFpbnMgPSBjb2xsZWN0R3JvdXBEb21haW5zKGFjdGl2ZUNhdCk7CiAgICAgICAgICBj
b25zdCBncm91cFN1bW1hcnkgPSBzdW1tYXJpemVDaGVja3MoZ3JvdXBEb21haW5zKTsKICAgICAg
ICAgIGNvbnN0IGdyb3VwQXZnSHRtbCA9IGdyb3VwU3VtbWFyeS5hdmcgIT09IG51bGwKICAgICAg
ICAgICAgPyBgPHNwYW4gY2xhc3M9ImRyLWxhdCAke2xhdGVuY3lDbGFzcyhncm91cFN1bW1hcnku
YXZnKX0iPuW5s+WdhyAke2dyb3VwU3VtbWFyeS5hdmd9bXM8L3NwYW4+YAogICAgICAgICAgICA6
ICcnOwogICAgICAgICAgY29uc3QgYmF0Y2hTdW1tYXJ5SHRtbCA9IHN0YXRlLmRyQ2hlY2tpbmcK
ICAgICAgICAgICAgPyBgPHNwYW4gY2xhc3M9ImRyLW1pbmktc3BpbiI+PC9zcGFuPjxzcGFuPiR7
aXNDblY2R3JvdXAgPyAn5q2j5Zyo5qOA5rWLSVB2NihBQUFBKei/numAmuaAp+S4juW7tui/n+KA
picgOiAn5q2j5Zyo5qOA5rWL572R56uZ6L+e6YCa5oCn5LiO5bu26L+f4oCmJ308L3NwYW4+YAog
ICAgICAgICAgICA6IChncm91cFN1bW1hcnkuY2hlY2tlZAogICAgICAgICAgICAgID8gYDxzcGFu
IGNsYXNzPSJkci1zdGF0LW9rIj7inJMg6L+e6YCaICR7Z3JvdXBTdW1tYXJ5Lm9rfTwvc3Bhbj48
c3BhbiBjbGFzcz0iZHItc3RhdC1mYWlsIj7inJUg5aSx6LSlICR7Z3JvdXBTdW1tYXJ5LmZhaWx9
PC9zcGFuPiR7Z3JvdXBBdmdIdG1sfWAKICAgICAgICAgICAgICA6IGA8c3BhbiBjbGFzcz0idi1z
dWIiIHN0eWxlPSJtYXJnaW46MCI+JHtpc0NuVjZHcm91cCA/IGDmnKznu4TlhbEgJHtncm91cFN1
bW1hcnkudG90YWx9IOS4que9keermSDCtyDngrnlh7vlj7PkvqfmjInpkq7kuJPpl6jmo4DmtYtJ
UHY2KEFBQUEp5Y+v55So5oCn77yI6Ziy5q2i5Yqg5YWl57qvSVB2NOerme+8iWAgOiBg5pys57uE
5YWxICR7Z3JvdXBTdW1tYXJ5LnRvdGFsfSDkuKrnvZHnq5kgwrcg54K55Ye75Y+z5L6n5oyJ6ZKu
5om56YeP5qOA5rWL6L+e6YCa5oCn5LiO5bu26L+fYH08L3NwYW4+YCk7CiAgICAgICAgICBiYXRj
aEJhckh0bWwgPSBgPGRpdiBjbGFzcz0iZHItYmF0Y2gtYmFyIj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0iZHItYmF0Y2gtc3RhdHMiPiR7YmF0Y2hTdW1tYXJ5SHRtbH08L2Rpdj4KICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1jaGVjay1ncm91
cC1idG4iICR7c3RhdGUuZHJDaGVja2luZyB8fCAhZ3JvdXBEb21haW5zLmxlbmd0aCA/ICdkaXNh
YmxlZCcgOiAnJ30+JHtzdGF0ZS5kckNoZWNraW5nID8gJ+ajgOa1i+S4reKApicgOiAoaXNDblY2
R3JvdXAgPyAn5om56YeP5qOA5rWL5pys57uESVB2NicgOiAn5om56YeP5qOA5rWL5pys57uEJyl9
PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgaW5w
dXRQbGFjZWhvbGRlciA9IGlzSXBHcm91cAogICAgICAgICAgPyAn6L6T5YWlSVB2NC9JUHY25Zyw
5Z2A5oiWQ0lEUue9keaute+8jOWmgiAyNjA3Onh4eHg6OjEg5oiWIDIwMi4xMTguMC4wLzE5Jwog
ICAgICAgICAgOiBg57KY6LS0572R5Z2A5oiW5Z+f5ZCN5re75Yqg5Yiw44CMJHtlc2NhcGVIdG1s
KGluZm8udGl0bGUpfeOAje+8jOWmgiBodHRwczovL2xpYi5uZXUuZWR1LmNuL3BhdGhgOwogICAg
ICAgIGNvbnN0IGRlZmF1bHRQcmV2aWV3ID0gaXNJcEdyb3VwCiAgICAgICAgICA/ICfmlK/mjIHl
jZXkuKpJUHY0L0lQdjbvvIjoh6rliqjooaUvMzLmiJYvMTI477yJ44CBQ0lEUue9keauteaIlkNs
YXNo6KeE5YiZ6KGM77yM6Ieq5Yqo6ZmE5Yqgbm8tcmVzb2x2ZeW5tuemgeatojAuMC4wLjAvMOS4
jjo6LzAnCiAgICAgICAgICA6ICfoh6rliqjmj5Dlj5bmoLnln5/lkI3vvIjlpoIgbGliLm5ldS5l
ZHUuY24g4oaSIG5ldS5lZHUuY27vvIxlZHUuY24g5L+d5oyB5LiN5Y+Y77yJJzsKICAgICAgICBj
b25zdCBlbXB0eUhpbnQgPSBpc0lwR3JvdXAKICAgICAgICAgID8gJ+aaguaXoElQ55u06L+e6KeE
5YiZ77yM5Zyo5LiK5pa56L6T5YWlSVAv572R5q615oiW54K55Ye75pys5py6SVB2NuW/q+aNt+aM
iemSruWNs+WPr+a3u+WKoCcKICAgICAgICAgIDogJ+aaguaXoOe9keerme+8jOWcqOS4iuaWuei+
k+WFpee9keWdgOaIluWfn+WQjeWNs+WPr+a3u+WKoCc7CgogICAgICAgIHJ1bGVzRGV0YWlsLmlu
bmVySFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRldGFpbC1oZWFkIj4KICAg
ICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8c3Ryb25nIHN0eWxlPSJmb250LXNpemU6MTZw
eCI+JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfTwvc3Ryb25nPgogICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9InYtc3ViIj4ke2VzY2FwZUh0bWwoaW5mby5kZXNjKX0ke2lzSXBHcm91cCA/ICcnIDog
JyDCtyDlj6/ljZXni6zlvIDlhbPku7vmhI/nvZHnq5nvvIzmiJbnm7TmjqXlkJHmnKznu4TmlrDl
op7nvZHnq5knfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNwYW4gY2xh
c3M9ImJhZGdlJHtpc0dyb3VwT24gPyAnIGdvb2QnIDogJyd9Ij4ke2lzR3JvdXBPbiA/ICfmnKzn
u4TnlJ/mlYjkuK0nIDogJ+acrOe7hOW3suWFs+mXrSd9PC9zcGFuPgogICAgICAgICAgPC9kaXY+
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJhZGQtYmFyIj4KICAgICAgICAgICAgPGlucHV0IGNsYXNz
PSJpbnB1dCIgaWQ9ImRyLW5ldy1kb21haW4iIHBsYWNlaG9sZGVyPSIke2lucHV0UGxhY2Vob2xk
ZXJ9IiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQi
IGlkPSJkci1uZXctbGFiZWwiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLlpIfms6jlkI3v
vIjlj6/pgInvvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWFkZC1idG4iPu+8iyDmt7vliqDl
iLDmraTliIbnu4Q8L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFz
cz0iYWRkLXByZXZpZXciIGlkPSJkci1hZGQtcHJldmlldyI+JHtkZWZhdWx0UHJldmlld308L2Rp
dj4KICAgICAgICAgICR7cXVpY2tWNkh0bWx9CiAgICAgICAgICAke2JhdGNoQmFySHRtbH0KICAg
ICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbGlzdCI+JHtjdXN0b21DYXJkc30ke3ByZXNldENhcmRz
IHx8ICghY3VzdG9tQ2FyZHMgPyBgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJncmlkLWNvbHVt
bjoxIC8gLTEiPiR7ZW1wdHlIaW50fTwvZGl2PmAgOiAnJyl9PC9kaXY+YDsKICAgICAgfQoKICAg
ICAgYXN5bmMgZnVuY3Rpb24gYWRkRGlyZWN0UnVsZUZyb21CYXIoKSB7CiAgICAgICAgY29uc3Qg
ZG9tYWluSW5wdXQgPSAkKCcjZHItbmV3LWRvbWFpbicpOwogICAgICAgIGNvbnN0IGxhYmVsSW5w
dXQgPSAkKCcjZHItbmV3LWxhYmVsJyk7CiAgICAgICAgaWYgKCFkb21haW5JbnB1dCkgcmV0dXJu
OwogICAgICAgIGNvbnN0IGdpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0OwogICAgICAgIGNvbnN0IGlz
SXBHcm91cCA9IGdpZCA9PT0gRFJfSVBfR1JPVVBfSUQ7CiAgICAgICAgbGV0IHZhbHVlID0gJyc7
CiAgICAgICAgaWYgKGlzSXBHcm91cCkgewogICAgICAgICAgY29uc3QgcGFyc2VkID0gbm9ybWFs
aXplRGlyZWN0SXBJbnB1dChkb21haW5JbnB1dC52YWx1ZSk7CiAgICAgICAgICBpZiAoIXBhcnNl
ZC52YWx1ZSkgewogICAgICAgICAgICB0b2FzdChwYXJzZWQuZXJyb3IgfHwgJ+ivt+i+k+WFpeac
ieaViOeahElQdjQvSVB2NuWcsOWdgOaIlkNJRFLnvZHmrrUnLCB0cnVlKTsKICAgICAgICAgICAg
ZG9tYWluSW5wdXQuZm9jdXMoKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgfQogICAg
ICAgICAgdmFsdWUgPSBwYXJzZWQudmFsdWU7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIHZh
bHVlID0gbm9ybWFsaXplUm9vdERvbWFpbihkb21haW5JbnB1dC52YWx1ZSk7CiAgICAgICAgICBp
ZiAoIXZhbHVlKSB7CiAgICAgICAgICAgIHRvYXN0KCfor7fovpPlhaXmnInmlYjnmoTln5/lkI3m
iJbnvZHlnYAnLCB0cnVlKTsKICAgICAgICAgICAgZG9tYWluSW5wdXQuZm9jdXMoKTsKICAgICAg
ICAgICAgcmV0dXJuOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBjb25zdCBpbmZvID0g
Z2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgIGlmIChpbmZvLmRvbWFpbnMuc29tZShkID0+IGQu
ZG9tYWluID09PSB2YWx1ZSkpIHsKICAgICAgICAgIHRvYXN0KGAke3ZhbHVlfSDlt7LlnKjmnKzn
u4TlhoXnva7lkI3ljZXkuK1gLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
ICAgICAgaWYgKChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLnNvbWUoZSA9PiBl
Lmdyb3VwID09PSBnaWQgJiYgZS5kb21haW4udG9Mb3dlckNhc2UoKSA9PT0gdmFsdWUudG9Mb3dl
ckNhc2UoKSkpIHsKICAgICAgICAgIHRvYXN0KGAke3ZhbHVlfSDlt7LlrZjlnKjkuo7mnKznu4Rg
LCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgbGFiZWwg
PSAobGFiZWxJbnB1dCA/IGxhYmVsSW5wdXQudmFsdWUudHJpbSgpIDogJycpIHx8IHZhbHVlOwog
ICAgICAgIGNvbnN0IG5leHRFbnRyaWVzID0gW3sgZ3JvdXA6IGdpZCwgZG9tYWluOiB2YWx1ZSwg
bGFiZWwsIGVuYWJsZWQ6IHRydWUgfSwgLi4uKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8
fCBbXSldOwogICAgICAgIGNvbnN0IG9rID0gYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAg
ICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAg
ICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAg
ICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0RW50cmllcwogICAgICAgIH0sIGDlt7Lmt7vliqAgJHtm
b3JtYXREaXJlY3RSdWxlRGlzcGxheShnaWQsIHZhbHVlKX1gKTsKICAgICAgICBpZiAob2sgJiYg
JCgnI2RyLW5ldy1kb21haW4nKSkgewogICAgICAgICAgJCgnI2RyLW5ldy1kb21haW4nKS52YWx1
ZSA9ICcnOwogICAgICAgICAgaWYgKCQoJyNkci1uZXctbGFiZWwnKSkgJCgnI2RyLW5ldy1sYWJl
bCcpLnZhbHVlID0gJyc7CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBw
YXRjaFVzZXJEaXJlY3RHcm91cHModXNlcm5hbWUsIGdyb3VwcywgbXNnKSB7CiAgICAgICAgY29u
c3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBv
bmVudCh1c2VybmFtZSl9L2RpcmVjdC1ydWxlc2AsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAg
ICAgeyBncm91cHMgfSwKICAgICAgICAgIG1zZwogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykg
cmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgfQoKICAgICAgcnVsZXNOYXYuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCBhc3luYyBlID0+IHsKICAgICAgICBjb25zdCBjaGVja0FsbEJ0biA9IGUu
dGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLWNoZWNrLWFsbF0nKTsKICAgICAgICBpZiAoY2hlY2tB
bGxCdG4pIHsKICAgICAgICAgIGUuc3RvcFByb3BhZ2F0aW9uKCk7CiAgICAgICAgICBhd2FpdCBy
dW5BbGxEaXJlY3REb21haW5DaGVja3MoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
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
ICAgICAgY29uc3QgcmF3ID0gZS50YXJnZXQudmFsdWUudHJpbSgpOwogICAgICAgIGNvbnN0IGlz
SXBHcm91cCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSBEUl9JUF9HUk9VUF9JRDsKICAgICAgICBp
ZiAoIXJhdykgewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcnOwog
ICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9IGlzSXBHcm91cAogICAgICAgICAgICA/ICfm
lK/mjIHljZXkuKpJUHY0L0lQdjbvvIjoh6rliqjooaUvMzLmiJYvMTI477yJ44CBQ0lEUue9keau
teaIlkNsYXNo6KeE5YiZ6KGM77yM6Ieq5Yqo6ZmE5Yqgbm8tcmVzb2x2ZeW5tuemgeatojAuMC4w
LjAvMOS4jjo6LzAnCiAgICAgICAgICAgIDogJ+iHquWKqOaPkOWPluagueWfn+WQje+8iOWmgiBs
aWIubmV1LmVkdS5jbiDihpIgbmV1LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHkuI3lj5jvvIknOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoaXNJcEdyb3VwKSB7CiAgICAg
ICAgICBjb25zdCBwYXJzZWQgPSBub3JtYWxpemVEaXJlY3RJcElucHV0KHJhdyk7CiAgICAgICAg
ICBpZiAocGFyc2VkLnZhbHVlKSB7CiAgICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2Fk
ZC1wcmV2aWV3IG9rJzsKICAgICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9IGDlsIbmt7vl
iqDvvJoke3BhcnNlZC5ydWxlfWA7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBwcmV2
aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyBlcnInOwogICAgICAgICAgICBwcmV2aWV3LnRl
eHRDb250ZW50ID0gcGFyc2VkLmVycm9yIHx8ICfor7fovpPlhaXmnInmlYjnmoRJUHY0L0lQdjbl
nLDlnYDmiJZDSURS572R5q61JzsKICAgICAgICAgIH0KICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CiAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXplUm9vdERvbWFpbihyYXcpOwogICAgICAg
IGlmIChkb20pIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3IG9r
JzsKICAgICAgICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSBg5bCG5re75Yqg77yaRE9NQUlOLVNV
RkZJWCwke2RvbX1gOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBwcmV2aWV3LmNsYXNzTmFt
ZSA9ICdhZGQtcHJldmlldyBlcnInOwogICAgICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9ICfo
r7fovpPlhaXmnInmlYjln5/lkI3miJbnvZHlnYDvvIjkuI3mlK/mjIHnuq8gSVAg5oiW6Z2e5rOV
5a2X56ym77yJJzsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgcnVsZXNEZXRhaWwuYWRkRXZl
bnRMaXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewogICAgICAgIGlmIChlLmtleSA9PT0gJ0VudGVy
JyAmJiAoZS50YXJnZXQuaWQgPT09ICdkci1uZXctZG9tYWluJyB8fCBlLnRhcmdldC5pZCA9PT0g
J2RyLW5ldy1sYWJlbCcpKSB7CiAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAg
ICBhZGREaXJlY3RSdWxlRnJvbUJhcigpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBydWxl
c0RldGFpbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jIGUgPT4gewogICAgICAgIGNv
bnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbicpOwogICAgICAgIGlmICghYnRuKSBy
ZXR1cm47CiAgICAgICAgaWYgKGJ0bi5pZCA9PT0gJ2RyLWFkZC1idG4nKSB7CiAgICAgICAgICBh
d2FpdCBhZGREaXJlY3RSdWxlRnJvbUJhcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
ICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJRdWlja1Y2KSB7CiAgICAgICAgICBjb25zdCByYXdJ
cCA9IGJ0bi5kYXRhc2V0LmRyUXVpY2tWNjsKICAgICAgICAgIGNvbnN0IHBhcnNlZCA9IG5vcm1h
bGl6ZURpcmVjdElwSW5wdXQocmF3SXApOwogICAgICAgICAgaWYgKCFwYXJzZWQudmFsdWUpIHsK
ICAgICAgICAgICAgdG9hc3QocGFyc2VkLmVycm9yIHx8ICfml6DmlYjnmoRJUHY25Zyw5Z2AJywg
dHJ1ZSk7CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIGlmICgoc3Rh
dGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5zb21lKGUgPT4gZS5ncm91cCA9PT0gRFJf
SVBfR1JPVVBfSUQgJiYgZS5kb21haW4udG9Mb3dlckNhc2UoKSA9PT0gcGFyc2VkLnZhbHVlLnRv
TG93ZXJDYXNlKCkpKSB7CiAgICAgICAgICAgIHRvYXN0KGAke3BhcnNlZC52YWx1ZX0g5bey5a2Y
5Zyo5LqOSVDnm7Tov57liIbnu4RgLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAg
ICAgfQogICAgICAgICAgY29uc3QgbmV4dEVudHJpZXMgPSBbCiAgICAgICAgICAgIHsgZ3JvdXA6
IERSX0lQX0dST1VQX0lELCBkb21haW46IHBhcnNlZC52YWx1ZSwgbGFiZWw6ICfmnKzmnLrmnI3l
iqHlmahJUHY2JywgZW5hYmxlZDogdHJ1ZSB9LAogICAgICAgICAgICAuLi4oc3RhdGUuZHJEYXRh
LmN1c3RvbV9lbnRyaWVzIHx8IFtdKQogICAgICAgICAgXTsKICAgICAgICAgIGF3YWl0IHNhdmVE
aXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5h
YmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5k
aXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dEVudHJpZXMK
ICAgICAgICAgIH0sIGDlt7Lmt7vliqAgJHtwYXJzZWQucnVsZX1gKTsKICAgICAgICAgIHJldHVy
bjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5pZCA9PT0gJ2RyLWNoZWNrLWdyb3VwLWJ0bicp
IHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKHN0YXRlLmRyQWN0aXZlQ2F0
KTsKICAgICAgICAgIGNvbnN0IGlwdjZPbmx5ID0gc3RhdGUuZHJBY3RpdmVDYXQgPT09IERSX0NO
X0lQVjZfR1JPVVBfSUQ7CiAgICAgICAgICBhd2FpdCBydW5EaXJlY3REb21haW5DaGVjaygKICAg
ICAgICAgICAgY29sbGVjdEdyb3VwRG9tYWlucyhzdGF0ZS5kckFjdGl2ZUNhdCksCiAgICAgICAg
ICAgIGDjgIwke2luZm8udGl0bGV944CNJHtpcHY2T25seSA/ICdJUHY25qOA5rWLJyA6ICfmo4Dm
tYsnfWAsCiAgICAgICAgICAgIGlwdjZPbmx5CiAgICAgICAgICApOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJUb2dnbGVQcmVzZXQpIHsKICAg
ICAgICAgIGNvbnN0IGRvbSA9IGJ0bi5kYXRhc2V0LmRyVG9nZ2xlUHJlc2V0OwogICAgICAgICAg
Y29uc3Qgc2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7
CiAgICAgICAgICBjb25zdCB0dXJuaW5nT24gPSBzZXQuaGFzKGRvbSk7CiAgICAgICAgICBpZiAo
dHVybmluZ09uKSBzZXQuZGVsZXRlKGRvbSk7IGVsc2Ugc2V0LmFkZChkb20pOwogICAgICAgICAg
YXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRl
LmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJy
YXkuZnJvbShzZXQpLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogc3RhdGUuZHJEYXRhLmN1
c3RvbV9lbnRyaWVzCiAgICAgICAgICB9LCBgJHtkb219IOW3siR7dHVybmluZ09uID8gJ+WQr+eU
qCcgOiAn5YGc55SoJ31gKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYg
KGJ0bi5kYXRhc2V0LmRyVG9nZ2xlQ3VzdG9tICE9PSB1bmRlZmluZWQpIHsKICAgICAgICAgIGNv
bnN0IGlkeCA9IE51bWJlcihidG4uZGF0YXNldC5kclRvZ2dsZUN1c3RvbSk7CiAgICAgICAgICBj
b25zdCBuZXh0ID0gKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkubWFwKChpdGVt
LCBpKSA9PiAoCiAgICAgICAgICAgIGkgPT09IGlkeCA/IHsgLi4uaXRlbSwgZW5hYmxlZDogaXRl
bS5lbmFibGVkID09PSBmYWxzZSB9IDogaXRlbQogICAgICAgICAgKSk7CiAgICAgICAgICBjb25z
dCB0YXJnZXQgPSBuZXh0W2lkeF07CiAgICAgICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewog
ICAgICAgICAgICBlbmFibGVkX2dyb3Vwczogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAog
ICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlu
cywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHQKICAgICAgICAgIH0sIHRhcmdldCA/
IGAke3RhcmdldC5kb21haW59IOW3siR7dGFyZ2V0LmVuYWJsZWQgPyAn5ZCv55SoJyA6ICflgZzn
lKgnfWAgOiAn5bey5pu05pawJyk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGlmIChidG4uZGF0YXNldC5kckRlbEN1c3RvbSAhPT0gdW5kZWZpbmVkKSB7CiAgICAgICAgICBj
b25zdCBpZHggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJEZWxDdXN0b20pOwogICAgICAgICAgY29u
c3QgcmVtb3ZlZCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pW2lkeF07CiAg
ICAgICAgICBjb25zdCBuZXh0ID0gKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSku
ZmlsdGVyKChfLCBpKSA9PiBpICE9PSBpZHgpOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1
bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dy
b3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVk
X2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAgICAgICAgICB9LCBy
ZW1vdmVkID8gYOW3suWIoOmZpCAke3JlbW92ZWQuZG9tYWlufWAgOiAn5bey5Yig6ZmkJyk7CiAg
ICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclVzZXJQ
aWxsKSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0bi5kYXRhc2V0LmRyVXNlclBpbGw7CiAg
ICAgICAgICBjb25zdCBnaWQgPSBidG4uZGF0YXNldC5kckdpZDsKICAgICAgICAgIGNvbnN0IHVz
ZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdW5hbWUpOwogICAgICAg
ICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgICBjb25zdCBzZXQgPSBuZXcgU2V0KEFycmF5
LmlzQXJyYXkodXNlci5kaXJlY3RfcnVsZV9ncm91cHMpID8gdXNlci5kaXJlY3RfcnVsZV9ncm91
cHMgOiBbXSk7CiAgICAgICAgICBpZiAoc2V0LmhhcyhnaWQpKSBzZXQuZGVsZXRlKGdpZCk7IGVs
c2Ugc2V0LmFkZChnaWQpOwogICAgICAgICAgYXdhaXQgcGF0Y2hVc2VyRGlyZWN0R3JvdXBzKHVu
YW1lLCBBcnJheS5mcm9tKHNldCksIGDlt7Lmm7TmlrAgJHt1bmFtZX0g55qE55u06L+e5YiG57uE
YCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5k
clVzZXJBbGwpIHsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gYnRuLmRhdGFzZXQuZHJVc2VyQWxs
OwogICAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1l
ID09PSB1bmFtZSk7CiAgICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICAgIGNvbnN0
IGFsbElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgICBjb25zdCBjdXIgPSBBcnJheS5pc0Fy
cmF5KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzIDog
W107CiAgICAgICAgICBjb25zdCBuZXh0ID0gYWxsSWRzLmV2ZXJ5KGlkID0+IGN1ci5pbmNsdWRl
cyhpZCkpID8gW10gOiBbLi4uYWxsSWRzXTsKICAgICAgICAgIGF3YWl0IHBhdGNoVXNlckRpcmVj
dEdyb3Vwcyh1bmFtZSwgbmV4dCwgYOW3siR7bmV4dC5sZW5ndGggPyAn5YWo6YCJJyA6ICfmuIXn
qbonfSAke3VuYW1lfSDnmoTnm7Tov57liIbnu4RgKTsKICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyQnVsa1VzZXJzKSB7CiAgICAgICAgICBjb25z
dCBzZWxlY3RBbGwgPSBidG4uZGF0YXNldC5kckJ1bGtVc2VycyA9PT0gJ2FsbCc7CiAgICAgICAg
ICBjb25zdCB0YXJnZXRHcm91cHMgPSBzZWxlY3RBbGwgPyBbLi4uZ2V0R3JvdXBJZHMoKV0gOiBb
XTsKICAgICAgICAgIGlmIChzdGF0ZS5idXN5KSByZXR1cm47CiAgICAgICAgICBzdGF0ZS5idXN5
ID0gdHJ1ZTsKICAgICAgICAgIHRyeSB7CiAgICAgICAgICAgIGZvciAoY29uc3QgdSBvZiBzdGF0
ZS51c2VycykgewogICAgICAgICAgICAgIGF3YWl0IHJlcXVlc3QoYC91c2Vycy8ke2VuY29kZVVS
SUNvbXBvbmVudCh1LnVzZXJuYW1lKX0vZGlyZWN0LXJ1bGVzYCwgewogICAgICAgICAgICAgICAg
bWV0aG9kOiAnUEFUQ0gnLAogICAgICAgICAgICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoeyBn
cm91cHM6IHRhcmdldEdyb3VwcyB9KQogICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9CiAg
ICAgICAgICAgIHRvYXN0KHNlbGVjdEFsbCA/ICflt7LkuLrlhajpg6jnlKjmiLflhajpgInnm7To
v57liIbnu4QnIDogJ+W3suS4uuWFqOmDqOeUqOaIt+a4heepuuebtOi/nuWIhue7hCcpOwogICAg
ICAgICAgICBhd2FpdCBsb2FkKHRydWUpOwogICAgICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygp
OwogICAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdl
LCB0cnVlKTsKICAgICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICAgIHN0YXRlLmJ1c3kgPSBm
YWxzZTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgLyogRGlyZWN0IFJ1
bGVzIFVuaWZpZWQgQ3Jvc3MtR3JvdXAgSW1wb3J0IC8gRXhwb3J0ICovCiAgICAgIGNvbnN0IEdS
T1VQX0FMSUFTX01BUCA9IHsKICAgICAgICBjbl9wYXBlcnM6ICdjbl9wYXBlcnMnLCAn5Lit5paH
6K665paH5bqTJzogJ2NuX3BhcGVycycsICfkuK3mloforrrmlocnOiAnY25fcGFwZXJzJywKICAg
ICAgICBlbl9wYXBlcnM6ICdlbl9wYXBlcnMnLCAn6Iux5paH6K665paH5bqTJzogJ2VuX3BhcGVy
cycsICfoi7HmloforrrmlocnOiAnZW5fcGFwZXJzJywKICAgICAgICBjYW1wdXNfY29tbW9uOiAn
Y2FtcHVzX2NvbW1vbicsICfmlZnogrLnvZEgZWR1LmNuJzogJ2NhbXB1c19jb21tb24nLCAn5pWZ
6IKy572RZWR1LmNuJzogJ2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RJzogJ2NhbXB1c19jb21t
b24nLCAn5qCh5Zut572RJzogJ2NhbXB1c19jb21tb24nLAogICAgICAgIGN1c3RvbTogJ2N1c3Rv
bScsICfoh6rlrprkuYnnm7Tov57nvZHnq5knOiAnY3VzdG9tJywgJ+iHquWumuS5ieebtOi/nic6
ICdjdXN0b20nLCAn6Ieq5a6a5LmJJzogJ2N1c3RvbScsCiAgICAgICAgZGlyZWN0X2lwczogJ2Rp
cmVjdF9pcHMnLCAnaXDnm7Tov54nOiAnZGlyZWN0X2lwcycsICdpcCc6ICdkaXJlY3RfaXBzJywg
J2NpZHInOiAnZGlyZWN0X2lwcycsCiAgICAgICAgY25faXB2NjogJ2NuX2lwdjYnLCAn5Zu95YaF
aXB2NuebtOi/nic6ICdjbl9pcHY2JywgJ+WbveWGhWlwdjYnOiAnY25faXB2NicsICdpcHY255u0
6L+eJzogJ2NuX2lwdjYnCiAgICAgIH07CgogICAgICBmdW5jdGlvbiByZXNvbHZlR3JvdXBJZChy
YXcpIHsKICAgICAgICBjb25zdCBrZXkgPSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCkudG9Mb3dl
ckNhc2UoKTsKICAgICAgICByZXR1cm4gR1JPVVBfQUxJQVNfTUFQW2tleV0gfHwgJyc7CiAgICAg
IH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlRW5hYmxlZEZsYWcodmFsLCBmYWxsYmFjayA9IHRydWUp
IHsKICAgICAgICBpZiAodmFsID09PSB1bmRlZmluZWQgfHwgdmFsID09PSBudWxsIHx8IHZhbCA9
PT0gJycpIHJldHVybiBmYWxsYmFjazsKICAgICAgICBpZiAodHlwZW9mIHZhbCA9PT0gJ2Jvb2xl
YW4nKSByZXR1cm4gdmFsOwogICAgICAgIGNvbnN0IHMgPSBTdHJpbmcodmFsKS50cmltKCkudG9M
b3dlckNhc2UoKTsKICAgICAgICBpZiAoWycwJywgJ2ZhbHNlJywgJ25vJywgJ29mZicsICduJywg
J+WBnOeUqCcsICflhbPpl60nLCAn5YWzJ10uaW5jbHVkZXMocykpIHJldHVybiBmYWxzZTsKICAg
ICAgICBpZiAoWycxJywgJ3RydWUnLCAneWVzJywgJ29uJywgJ3knLCAn5ZCv55SoJywgJ+W8gOWQ
rycsICflvIAnXS5pbmNsdWRlcyhzKSkgcmV0dXJuIHRydWU7CiAgICAgICAgcmV0dXJuIGZhbGxi
YWNrOwogICAgICB9CgogICAgICBmdW5jdGlvbiBjc3ZFc2NhcGUodmFsKSB7CiAgICAgICAgY29u
c3QgcyA9IFN0cmluZyh2YWwgPz8gJycpOwogICAgICAgIHJldHVybiAvWyIsXHJcbl0vLnRlc3Qo
cykgPyBgIiR7cy5yZXBsYWNlKC8iL2csICciIicpfSJgIDogczsKICAgICAgfQoKICAgICAgZnVu
Y3Rpb24gcGFyc2VDc3ZMaW5lKGxpbmUpIHsKICAgICAgICBjb25zdCBvdXQgPSBbXTsKICAgICAg
ICBsZXQgY3VyID0gJyc7CiAgICAgICAgbGV0IGluUXVvdGVzID0gZmFsc2U7CiAgICAgICAgZm9y
IChsZXQgaSA9IDA7IGkgPCBsaW5lLmxlbmd0aDsgaSsrKSB7CiAgICAgICAgICBjb25zdCBjaCA9
IGxpbmVbaV07CiAgICAgICAgICBpZiAoaW5RdW90ZXMpIHsKICAgICAgICAgICAgaWYgKGNoID09
PSAnIicgJiYgbGluZVtpICsgMV0gPT09ICciJykgeyBjdXIgKz0gJyInOyBpKys7IH0KICAgICAg
ICAgICAgZWxzZSBpZiAoY2ggPT09ICciJykgaW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICAgICAg
ZWxzZSBjdXIgKz0gY2g7CiAgICAgICAgICB9IGVsc2UgaWYgKGNoID09PSAnIicpIHsKICAgICAg
ICAgICAgaW5RdW90ZXMgPSB0cnVlOwogICAgICAgICAgfSBlbHNlIGlmIChjaCA9PT0gJywnKSB7
CiAgICAgICAgICAgIG91dC5wdXNoKGN1ci50cmltKCkpOwogICAgICAgICAgICBjdXIgPSAnJzsK
ICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGN1ciArPSBjaDsKICAgICAgICAgIH0KICAg
ICAgICB9CiAgICAgICAgb3V0LnB1c2goY3VyLnRyaW0oKSk7CiAgICAgICAgcmV0dXJuIG91dDsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpIHsKICAg
ICAgICBjb25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgY29uc3QgZGlzYWJs
ZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAg
ICAgICBjb25zdCBjdXN0b21FbnRyaWVzID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8
IFtdOwogICAgICAgIGNvbnN0IGl0ZW1zID0gW107CiAgICAgICAgZm9yIChjb25zdCBnaWQgb2Yg
Z3JvdXBJZHMpIHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAg
ICAgICAgICBmb3IgKGNvbnN0IGQgb2YgaW5mby5kb21haW5zKSB7CiAgICAgICAgICAgIGl0ZW1z
LnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRs
ZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGQuZG9tYWluLAogICAgICAgICAg
ICAgIGxhYmVsOiBkLmxhYmVsIHx8IGQuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6ICFk
aXNhYmxlZFNldC5oYXMoZC5kb21haW4pCiAgICAgICAgICAgIH0pOwogICAgICAgICAgfQogICAg
ICAgICAgZm9yIChjb25zdCBjIG9mIGN1c3RvbUVudHJpZXMpIHsKICAgICAgICAgICAgaWYgKGMu
Z3JvdXAgIT09IGdpZCkgY29udGludWU7CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAg
ICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwK
ICAgICAgICAgICAgICBkb21haW46IGMuZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBjLmxh
YmVsIHx8IGMuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6IGMuZW5hYmxlZCAhPT0gZmFs
c2UKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIHJldHVybiBp
dGVtczsKICAgICAgfQoKICAgICAgJCgnI2RyLWltcG9ydC1idG4nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0
aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAg
ICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhmYWxsYmFja0dpZCk7CiAgICAgICAgJCgnI2lt
cC10aXRsZScpLnRleHRDb250ZW50ID0gJ+WvvOWFpeebtOi/nuinhOWIme+8iOaUr+aMgei3qOWI
hue7hO+8iSc7CiAgICAgICAgJCgnI2ltcC1kZXNjJykudGV4dENvbnRlbnQgPSBg5pSv5oyB5LiA
5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN
77yb55yB55Wl5YiG57uE5YiX5pe26buY6K6k5b2S5YWl44CMJHtpbmZvLnRpdGxlfeOAjeOAgmA7
CiAgICAgICAgJCgnI2ltcC1vdmVyd3JpdGUnKS5jaGVja2VkID0gZmFsc2U7CiAgICAgICAgaW1w
b3J0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNpbXAtY3N2LXRwbC1i
dG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBsaW5l
cyA9IFsKICAgICAgICAgICdncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZCcsCiAgICAgICAgICAn
5Lit5paH6K665paH5bqTLGh0dHBzOi8vd3d3LmNua2kubmV0LOS4reWbveefpee9kSwxJywKICAg
ICAgICAgICfoi7HmloforrrmloflupMsaHR0cHM6Ly9pZWVleHBsb3JlLmllZWUub3JnL2RvY3Vt
ZW50LzEyMyxJRUVFIFhwbG9yZSwxJywKICAgICAgICAgICfmlZnogrLnvZEgZWR1LmNuLGVkdS5j
bizkuK3lm73mlZnogrLnp5HnoJTnvZEsMScsCiAgICAgICAgICAn6Ieq5a6a5LmJ55u06L+e572R
56uZLGh0dHBzOi8vbGliLm5ldS5lZHUuY24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDEnLAogICAg
ICAgICAgJ0lQ55u06L+eLDIwMi4xMTguMC4wLzE5LOS4nOWMl+Wkp+WtpuagoeWbree9keautSwx
JwogICAgICAgIF07CiAgICAgICAgY29uc3QgY3N2ID0gJ1x1RkVGRicgKyBsaW5lcy5qb2luKCdc
clxuJykgKyAnXHJcbic7CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChu
ZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwogICAg
ICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVm
ID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLXRlbXBsYXRlLmNzdic7
CiAgICAgICAgYS5jbGljaygpOwogICAgICAgIHNldFRpbWVvdXQoKCkgPT4gVVJMLnJldm9rZU9i
amVjdFVSTCh1cmwpLCAxMDAwKTsKICAgICAgfSk7CgogICAgICAkKCcjaW1wLXBpY2stZmlsZS1i
dG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBpbXBvcnREaWFs
b2cuY2xvc2UoKTsKICAgICAgICAkKCcjZHItZmlsZS1pbnB1dCcpLmNsaWNrKCk7CiAgICAgIH0p
OwoKICAgICAgJCgnI2RyLWZpbGUtaW5wdXQnKS5hZGRFdmVudExpc3RlbmVyKCdjaGFuZ2UnLCBl
ID0+IHsKICAgICAgICBjb25zdCBpbnB1dCA9IGUudGFyZ2V0OwogICAgICAgIGNvbnN0IGZpbGUg
PSBpbnB1dC5maWxlcyAmJiBpbnB1dC5maWxlc1swXTsKICAgICAgICBpZiAoIWZpbGUpIHJldHVy
bjsKICAgICAgICBjb25zdCBvdmVyd3JpdGUgPSBCb29sZWFuKCQoJyNpbXAtb3ZlcndyaXRlJykg
JiYgJCgnI2ltcC1vdmVyd3JpdGUnKS5jaGVja2VkKTsKICAgICAgICBjb25zdCByZWFkZXIgPSBu
ZXcgRmlsZVJlYWRlcigpOwogICAgICAgIHJlYWRlci5vbmxvYWQgPSBhc3luYyAoKSA9PiB7CiAg
ICAgICAgICBjb25zdCB0ZXh0ID0gU3RyaW5nKHJlYWRlci5yZXN1bHQgfHwgJycpOwogICAgICAg
ICAgY29uc3QgZmFsbGJhY2tHaWQgPSBzdGF0ZS5kckFjdGl2ZUNhdCA9PT0gJ3VzZXJzJyA/ICdj
dXN0b20nIDogc3RhdGUuZHJBY3RpdmVDYXQ7CiAgICAgICAgICBjb25zdCBncm91cElkcyA9IGdl
dEdyb3VwSWRzKCk7CiAgICAgICAgICBjb25zdCB2YWxpZEdyb3VwU2V0ID0gbmV3IFNldChncm91
cElkcyk7CgogICAgICAgICAgY29uc3QgcmF3UmVjb3JkcyA9IFtdOwogICAgICAgICAgbGV0IGZp
bGVFbmFibGVkR3JvdXBzID0gbnVsbDsKICAgICAgICAgIGxldCBmaWxlRGlzYWJsZWREb21haW5z
ID0gbnVsbDsKCiAgICAgICAgICBjb25zdCBmbmFtZSA9IGZpbGUubmFtZS50b0xvd2VyQ2FzZSgp
OwogICAgICAgICAgaWYgKGZuYW1lLmVuZHNXaXRoKCcuanNvbicpKSB7CiAgICAgICAgICAgIHRy
eSB7CiAgICAgICAgICAgICAgY29uc3Qgb2JqID0gSlNPTi5wYXJzZSh0ZXh0KTsKICAgICAgICAg
ICAgICBpZiAob2JqICYmICFBcnJheS5pc0FycmF5KG9iaikpIHsKICAgICAgICAgICAgICAgIGlm
IChBcnJheS5pc0FycmF5KG9iai5lbmFibGVkX2dyb3VwcykpIHsKICAgICAgICAgICAgICAgICAg
ZmlsZUVuYWJsZWRHcm91cHMgPSBvYmouZW5hYmxlZF9ncm91cHMubWFwKHJlc29sdmVHcm91cElk
KS5maWx0ZXIoZyA9PiB2YWxpZEdyb3VwU2V0LmhhcyhnKSk7CiAgICAgICAgICAgICAgICB9CiAg
ICAgICAgICAgICAgICBpZiAoQXJyYXkuaXNBcnJheShvYmouZGlzYWJsZWRfZG9tYWlucykpIHsK
ICAgICAgICAgICAgICAgICAgZmlsZURpc2FibGVkRG9tYWlucyA9IG9iai5kaXNhYmxlZF9kb21h
aW5zLm1hcChub3JtYWxpemVSb290RG9tYWluKS5maWx0ZXIoQm9vbGVhbik7CiAgICAgICAgICAg
ICAgICB9CiAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIGNvbnN0IGxpc3QgPSBBcnJheS5p
c0FycmF5KG9iaikKICAgICAgICAgICAgICAgID8gb2JqCiAgICAgICAgICAgICAgICA6IChBcnJh
eS5pc0FycmF5KG9iai5pdGVtcykgPyBvYmouaXRlbXMgOiAob2JqLmN1c3RvbV9lbnRyaWVzIHx8
IG9iai5zaXRlcyB8fCBvYmouZG9tYWlucyB8fCBbXSkpOwogICAgICAgICAgICAgIGxpc3QuZm9y
RWFjaChpdGVtID0+IHsKICAgICAgICAgICAgICAgIGlmICh0eXBlb2YgaXRlbSA9PT0gJ3N0cmlu
ZycpIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNr
R2lkLCBkb21haW46IGl0ZW0sIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAg
ICAgICAgIH0gZWxzZSBpZiAoaXRlbSAmJiB0eXBlb2YgaXRlbSA9PT0gJ29iamVjdCcpIHsKICAg
ICAgICAgICAgICAgICAgY29uc3QgZyA9IHJlc29sdmVHcm91cElkKGl0ZW0uZ3JvdXApIHx8IGZh
bGxiYWNrR2lkOwogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goewogICAgICAgICAg
ICAgICAgICAgIGdyb3VwOiBnLAogICAgICAgICAgICAgICAgICAgIGRvbWFpbjogaXRlbS5kb21h
aW4sCiAgICAgICAgICAgICAgICAgICAgbGFiZWw6IGl0ZW0ubGFiZWwgfHwgaXRlbS5uYW1lIHx8
ICcnLAogICAgICAgICAgICAgICAgICAgIGVuYWJsZWQ6IHBhcnNlRW5hYmxlZEZsYWcoaXRlbS5l
bmFibGVkLCB0cnVlKQogICAgICAgICAgICAgICAgICB9KTsKICAgICAgICAgICAgICAgIH0KICAg
ICAgICAgICAgICB9KTsKICAgICAgICAgICAgfSBjYXRjaCAoXykgewogICAgICAgICAgICAgIHRv
YXN0KCdKU09OIOaWh+S7tuino+aekOWksei0pScsIHRydWUpOwogICAgICAgICAgICAgIGlucHV0
LnZhbHVlID0gJyc7CiAgICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgICB9CiAgICAgICAg
ICB9IGVsc2UgaWYgKGZuYW1lLmVuZHNXaXRoKCcuY3N2JykpIHsKICAgICAgICAgICAgdGV4dC5y
ZXBsYWNlKC9eXHVGRUZGLywgJycpLnNwbGl0KC9ccj9cbi8pLmZvckVhY2gobGluZSA9PiB7CiAg
ICAgICAgICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJpbSgpOwogICAgICAgICAgICAgIGlm
ICghdHJpbW1lZCkgcmV0dXJuOwogICAgICAgICAgICAgIGNvbnN0IGNvbHMgPSBwYXJzZUNzdkxp
bmUodHJpbW1lZCk7CiAgICAgICAgICAgICAgaWYgKCFjb2xzLmxlbmd0aCB8fCAhY29sc1swXSkg
cmV0dXJuOwogICAgICAgICAgICAgIGlmICgvXihncm91cHzliIbnu4R857uEfGRvbWFpbnzln5/l
kI18572R56uZKSQvaS50ZXN0KGNvbHNbMF0pICYmICghY29sc1sxXSB8fCAvXihkb21haW585Z+f
5ZCNfOe9keermXxsYWJlbHzlpIfms6gpJC9pLnRlc3QoY29sc1sxXSkpKSB7CiAgICAgICAgICAg
ICAgICByZXR1cm47CiAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIGlmIChjb2xzLmxlbmd0
aCA+PSA0KSB7CiAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVzb2x2ZUdyb3VwSWQoY29sc1sw
XSkgfHwgZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91
cDogZywgZG9tYWluOiBjb2xzWzFdLCBsYWJlbDogY29sc1syXSB8fCAnJywgZW5hYmxlZDogcGFy
c2VFbmFibGVkRmxhZyhjb2xzWzNdLCB0cnVlKSB9KTsKICAgICAgICAgICAgICB9IGVsc2UgaWYg
KGNvbHMubGVuZ3RoID09PSAzKSB7CiAgICAgICAgICAgICAgICBjb25zdCBnMCA9IHJlc29sdmVH
cm91cElkKGNvbHNbMF0pOwogICAgICAgICAgICAgICAgaWYgKGcwKSB7CiAgICAgICAgICAgICAg
ICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnMCwgZG9tYWluOiBjb2xzWzFdLCBsYWJlbDog
Y29sc1syXSB8fCAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgICAgIH0gZWxzZSB7
CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwg
ZG9tYWluOiBjb2xzWzBdLCBsYWJlbDogY29sc1sxXSB8fCAnJywgZW5hYmxlZDogcGFyc2VFbmFi
bGVkRmxhZyhjb2xzWzJdLCB0cnVlKSB9KTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAg
ICB9IGVsc2UgaWYgKGNvbHMubGVuZ3RoID09PSAyKSB7CiAgICAgICAgICAgICAgICBjb25zdCBn
MCA9IHJlc29sdmVHcm91cElkKGNvbHNbMF0pOwogICAgICAgICAgICAgICAgY29uc3QgdmFsaWRD
b2wxID0gZzAgPT09IERSX0lQX0dST1VQX0lEID8gQm9vbGVhbihub3JtYWxpemVEaXJlY3RJcElu
cHV0KGNvbHNbMV0pLnZhbHVlKSA6IEJvb2xlYW4obm9ybWFsaXplUm9vdERvbWFpbihjb2xzWzFd
KSk7CiAgICAgICAgICAgICAgICBpZiAoZzAgJiYgdmFsaWRDb2wxKSB7CiAgICAgICAgICAgICAg
ICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnMCwgZG9tYWluOiBjb2xzWzFdLCBsYWJlbDog
JycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAg
ICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29s
c1swXSwgbGFiZWw6IGNvbHNbMV0gfHwgJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAg
ICAgICB9CiAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgIHJhd1JlY29yZHMu
cHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBjb2xzWzBdLCBsYWJlbDogJycsIGVu
YWJsZWQ6IHRydWUgfSk7CiAgICAgICAgICAgICAgfQogICAgICAgICAgICB9KTsKICAgICAgICAg
IH0gZWxzZSB7CiAgICAgICAgICAgIHRleHQuc3BsaXQoL1xyP1xuLykuZm9yRWFjaChsaW5lID0+
IHsKICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0gbGluZS50cmltKCk7CiAgICAgICAgICAg
ICAgaWYgKCF0cmltbWVkIHx8IHRyaW1tZWQuc3RhcnRzV2l0aCgnIycpIHx8IC9ecGF5bG9hZFxz
KjovaS50ZXN0KHRyaW1tZWQpKSByZXR1cm47CiAgICAgICAgICAgICAgY29uc3QgaXBtID0gL0lQ
LUNJRFI2P1xzKixccyooW14sXHMjXSspL2kuZXhlYyh0cmltbWVkKTsKICAgICAgICAgICAgICBp
ZiAoaXBtKSB7CiAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogRFJfSVBf
R1JPVVBfSUQsIGRvbWFpbjogaXBtWzFdLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRydWUgfSk7CiAg
ICAgICAgICAgICAgICByZXR1cm47CiAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIGNvbnN0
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
IG9mIHJhd1JlY29yZHMpIHsKICAgICAgICAgICAgY29uc3QgZ2lkID0gdmFsaWRHcm91cFNldC5o
YXMocmVjLmdyb3VwKSA/IHJlYy5ncm91cCA6IGZhbGxiYWNrR2lkOwogICAgICAgICAgICBjb25z
dCBkb20gPSBnaWQgPT09IERSX0lQX0dST1VQX0lECiAgICAgICAgICAgICAgPyBub3JtYWxpemVE
aXJlY3RJcElucHV0KHJlYy5kb21haW4pLnZhbHVlCiAgICAgICAgICAgICAgOiBub3JtYWxpemVS
b290RG9tYWluKHJlYy5kb21haW4pOwogICAgICAgICAgICBpZiAoIWRvbSkgeyBza2lwcGVkQ291
bnQrKzsgY29udGludWU7IH0KICAgICAgICAgICAgdG91Y2hlZEdyb3Vwcy5hZGQoZ2lkKTsKICAg
ICAgICAgICAgaWYgKHByZXNldE1hcFtnaWRdICYmIHByZXNldE1hcFtnaWRdLmhhcyhkb20pKSB7
CiAgICAgICAgICAgICAgY29uc3Qgd2FzRGlzYWJsZWQgPSBuZXh0RGlzYWJsZWRTZXQuaGFzKGRv
bSk7CiAgICAgICAgICAgICAgaWYgKHJlYy5lbmFibGVkKSBuZXh0RGlzYWJsZWRTZXQuZGVsZXRl
KGRvbSk7CiAgICAgICAgICAgICAgZWxzZSBuZXh0RGlzYWJsZWRTZXQuYWRkKGRvbSk7CiAgICAg
ICAgICAgICAgaWYgKHdhc0Rpc2FibGVkID09PSByZWMuZW5hYmxlZCkgdXBkYXRlZENvdW50Kys7
CiAgICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgY29uc3Qg
a2V5ID0gYCR7Z2lkfTo6JHtkb219YDsKICAgICAgICAgICAgY29uc3QgbGFiZWwgPSBTdHJpbmco
cmVjLmxhYmVsIHx8ICcnKS50cmltKCk7CiAgICAgICAgICAgIGlmIChjdXN0b21NYXAuaGFzKGtl
eSkpIHsKICAgICAgICAgICAgICBjb25zdCBwcmV2ID0gY3VzdG9tTWFwLmdldChrZXkpOwogICAg
ICAgICAgICAgIGNvbnN0IG5leHRMYWJlbCA9IGxhYmVsIHx8IHByZXYubGFiZWwgfHwgZG9tOwog
ICAgICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0gcmVjLmVuYWJsZWQgIT09IGZhbHNlOwog
ICAgICAgICAgICAgIGlmIChwcmV2LmxhYmVsICE9PSBuZXh0TGFiZWwgfHwgKHByZXYuZW5hYmxl
ZCAhPT0gZmFsc2UpICE9PSBuZXh0RW5hYmxlZCkgewogICAgICAgICAgICAgICAgY3VzdG9tTWFw
LnNldChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBkb20sIGxhYmVsOiBuZXh0TGFiZWwsIGVu
YWJsZWQ6IG5leHRFbmFibGVkIH0pOwogICAgICAgICAgICAgICAgdXBkYXRlZENvdW50Kys7CiAg
ICAgICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgIGN1c3RvbU1h
cC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjogZG9tLCBsYWJlbDogbGFiZWwgfHwgZG9t
LCBlbmFibGVkOiByZWMuZW5hYmxlZCAhPT0gZmFsc2UgfSk7CiAgICAgICAgICAgICAgYWRkZWRD
b3VudCsrOwogICAgICAgICAgICB9CiAgICAgICAgICB9CgogICAgICAgICAgaWYgKCFvdmVyd3Jp
dGUgJiYgYWRkZWRDb3VudCA9PT0gMCAmJiB1cGRhdGVkQ291bnQgPT09IDApIHsKICAgICAgICAg
ICAgdG9hc3QoYOacquWPkeeOsOWPr+aWsOWinuaIluabtOaWsOeahOacieaViOinhOWImSR7c2tp
cHBlZENvdW50ID8gYO+8iOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWI77yJYCA6ICcn
fWAsIHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CgogICAgICAgICAgY29u
c3Qgc3VtbWFyeSA9IG92ZXJ3cml0ZQogICAgICAgICAgICA/IGDlt7LmlbTmnLrov5jljp/vvJrm
lrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2
ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJYAogICAgICAgICAgICA6IGDl
t7Llr7zlhaXvvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291
bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJYDsKICAg
ICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBz
OiBuZXh0RW5hYmxlZEdyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXku
ZnJvbShuZXh0RGlzYWJsZWRTZXQpLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXku
ZnJvbShjdXN0b21NYXAudmFsdWVzKCkpCiAgICAgICAgICB9LCBza2lwcGVkQ291bnQgPyBgJHtz
dW1tYXJ5fe+8jOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWIYCA6IHN1bW1hcnkpOwog
ICAgICAgIH07CiAgICAgICAgcmVhZGVyLnJlYWRBc1RleHQoZmlsZSk7CiAgICAgIH0pOwoKICAg
ICAgJCgnI2RyLWV4cG9ydC1jc3YtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9
PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1zKCk7CiAg
ICAgICAgY29uc3Qgcm93cyA9IFsnZ3JvdXAsZG9tYWluLGxhYmVsLGVuYWJsZWQnXTsKICAgICAg
ICBmb3IgKGNvbnN0IGl0IG9mIGl0ZW1zKSB7CiAgICAgICAgICByb3dzLnB1c2goWwogICAgICAg
ICAgICBjc3ZFc2NhcGUoaXQuZ3JvdXBUaXRsZSksCiAgICAgICAgICAgIGNzdkVzY2FwZShpdC5k
b21haW4pLAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQubGFiZWwpLAogICAgICAgICAgICBpdC5l
bmFibGVkID8gJzEnIDogJzAnCiAgICAgICAgICBdLmpvaW4oJywnKSk7CiAgICAgICAgfQogICAg
ICAgIGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgcm93cy5qb2luKCdcclxuJykgKyAnXHJcbic7CiAg
ICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbY3N2XSwgeyB0
eXBlOiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwogICAgICAgIGNvbnN0IGEgPSBkb2N1
bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAgICAgIGEu
ZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWFsbC5jc3YnOwogICAgICAgIGEuY2xpY2soKTsKICAg
ICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAg
ICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0
aH0g5p2h6KeE5YiZ77yIQ1NW77yJYCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1q
c29uLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0
IGl0ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpOwogICAgICAgIGNvbnN0IHBheWxv
YWQgPSB7CiAgICAgICAgICB2ZXJzaW9uOiAyLAogICAgICAgICAgZXhwb3J0ZWRfYXQ6IG5ldyBE
YXRlKCkudG9JU09TdHJpbmcoKSwKICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRh
dGEuZW5hYmxlZF9ncm91cHMgfHwgW10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0
ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSwKICAgICAgICAgIGN1c3RvbV9lbnRyaWVz
OiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10sCiAgICAgICAgICBpdGVtczogaXRl
bXMubWFwKCh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pID0+ICh7IGdyb3VwLCBk
b21haW4sIGxhYmVsLCBlbmFibGVkIH0pKQogICAgICAgIH07CiAgICAgICAgY29uc3QgdXJsID0g
VVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbSlNPTi5zdHJpbmdpZnkocGF5bG9hZCwgbnVs
bCwgMildLCB7IHR5cGU6ICdhcHBsaWNhdGlvbi9qc29uJyB9KSk7CiAgICAgICAgY29uc3QgYSA9
IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAg
ICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYmFja3VwLmpzb24nOwogICAgICAgIGEuY2xp
Y2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwg
MTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0
ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yISlNPTu+8iWApOwogICAgICB9KTsKCiAgICAgIC8qIElu
aXRpYWwgTG9hZCAmIEluZGVwZW5kZW50IFBvbGxpbmcgKDFzIHVzZXJzLCA1cyBzeXN0ZW0gaGVh
bHRoLCA2MHMgaGlzdG9yeSkgKi8KICAgICAgbG9hZCh0cnVlKTsKICAgICAgbG9hZFN5c3RlbSgp
OwogICAgICBsb2FkSGlzdG9yeSgpOwogICAgICBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAgc2V0
SW50ZXJ2YWwoKCkgPT4gewogICAgICAgIGNvbnN0IG1vZGFsT3BlbiA9IHN0YXRlLmRyYXdlclVz
ZXIgIT09IG51bGwgfHwgY3JlYXRlRGlhbG9nLm9wZW4gfHwgcmVzZXREaWFsb2cub3BlbiB8fCBy
ZXNldFJlc3VsdERpYWxvZy5vcGVuIHx8IGRlbGV0ZURpYWxvZy5vcGVuIHx8IGltcG9ydERpYWxv
Zy5vcGVuOwogICAgICAgIGlmICghc3RhdGUuYnVzeSAmJiAhbW9kYWxPcGVuKSBsb2FkKGZhbHNl
KTsKICAgICAgfSwgMTAwMCk7CiAgICAgIHNldEludGVydmFsKCgpID0+IHsgbG9hZFN5c3RlbSgp
OyB9LCA1MDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4geyBsb2FkSGlzdG9yeSgpOyB9LCA2
MDAwMCk7CiAgICB9KSgpOwogIDwvc2NyaXB0Pgo8L2JvZHk+CjwvaHRtbD4K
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
  - PROCESS-NAME,tailscaled.exe,DIRECT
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
