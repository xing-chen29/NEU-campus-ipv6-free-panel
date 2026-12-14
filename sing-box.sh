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
biIsImN1c3RvbSJdJywKICAgICAgICAgICAgYXNzaWduZWRfaXBzIFRFWFQgTk9UIE5VTEwgREVG
QVVMVCAnW10nLAogICAgICAgICAgICBkb3duX21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxU
IDAgQ0hFQ0sgKGRvd25fbWJwcyA+PSAwKSwKICAgICAgICAgICAgdXBfbWJwcyBJTlRFR0VSIE5P
VCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodXBfbWJwcyA+PSAwKSwKICAgICAgICAgICAgcHJpb3Jp
dHkgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdzdGFuZGFyZCcgQ0hFQ0sgKHByaW9yaXR5IElOICgn
YWRtaW4nLCAndmlwJywgJ3N0YW5kYXJkJykpLAogICAgICAgICAgICBjcmVhdGVkX2F0IFRFWFQg
Tk9UIE5VTEwsCiAgICAgICAgICAgIHVwZGF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAgICk7
CiAgICAgICAgQ1JFQVRFIFRBQkxFIElGIE5PVCBFWElTVFMgbWV0YSAoCiAgICAgICAgICAgIGtl
eSBURVhUIFBSSU1BUlkgS0VZLAogICAgICAgICAgICB2YWx1ZSBURVhUIE5PVCBOVUxMCiAgICAg
ICAgKTsKICAgICAgICBDUkVBVEUgVEFCTEUgSUYgTk9UIEVYSVNUUyBkYWlseV91c2FnZSAoCiAg
ICAgICAgICAgIGRheSBURVhUIE5PVCBOVUxMLAogICAgICAgICAgICB1c2VyX2lkIElOVEVHRVIg
Tk9UIE5VTEwsCiAgICAgICAgICAgIHVwbG9hZF9ieXRlcyBJTlRFR0VSIE5PVCBOVUxMIERFRkFV
TFQgMCBDSEVDSyAodXBsb2FkX2J5dGVzID49IDApLAogICAgICAgICAgICBkb3dubG9hZF9ieXRl
cyBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAoZG93bmxvYWRfYnl0ZXMgPj0gMCks
CiAgICAgICAgICAgIFBSSU1BUlkgS0VZIChkYXksIHVzZXJfaWQpCiAgICAgICAgKTsKICAgICAg
ICBDUkVBVEUgVEFCTEUgSUYgTk9UIEVYSVNUUyBhZG1pbl9sb2dpbl90b2tlbnMgKAogICAgICAg
ICAgICB0b2tlbiBURVhUIFBSSU1BUlkgS0VZLAogICAgICAgICAgICBleHBpcmVzX2F0IElOVEVH
RVIgTk9UIE5VTEwsCiAgICAgICAgICAgIGNyZWF0ZWRfYXQgVEVYVCBOT1QgTlVMTAogICAgICAg
ICk7CiAgICAgICAgQ1JFQVRFIFRBQkxFIElGIE5PVCBFWElTVFMgYWRtaW5fc2Vzc2lvbnMgKAog
ICAgICAgICAgICBzZXNzaW9uX2lkIFRFWFQgUFJJTUFSWSBLRVksCiAgICAgICAgICAgIGV4cGly
ZXNfYXQgSU5URUdFUiBOT1QgTlVMTCwKICAgICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBO
VUxMCiAgICAgICAgKTsKICAgICAgICAiIiIKICAgICkKICAgIGNvbHVtbnMgPSB7cm93WzFdIGZv
ciByb3cgaW4gY29ubi5leGVjdXRlKCJQUkFHTUEgdGFibGVfaW5mbyh1c2VycykiKX0KICAgIGlm
ICJ0dWljX3BvcnQiIG5vdCBpbiBjb2x1bW5zOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAg
ICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFERCBDT0xVTU4gdHVpY19wb3J0IElOVEVHRVIgTk9U
IE5VTEwgREVGQVVMVCAwIENIRUNLICh0dWljX3BvcnQgPj0gMCkiCiAgICAgICAgKQogICAgaWYg
ImRpc2FibGVkX3JlYXNvbiIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAog
ICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBkaXNhYmxlZF9yZWFzb24g
VEVYVCBOT1QgTlVMTCBERUZBVUxUICcnIgogICAgICAgICkKICAgIGlmICJub3RlIiBub3QgaW4g
Y29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1
c2VycyBBREQgQ09MVU1OIG5vdGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICcnIgogICAgICAgICkK
ICAgIGlmICJleHBpcmVzX2F0IiBub3QgaW4gY29sdW1uczoKICAgICAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09MVU1OIGV4cGlyZXNfYXQgVEVY
VCBOT1QgTlVMTCBERUZBVUxUICcnIgogICAgICAgICkKICAgIGlmICJzdWJfbW9kZSIgbm90IGlu
IGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUg
dXNlcnMgQUREIENPTFVNTiBzdWJfbW9kZSBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ2NhbXB1cycg
IgogICAgICAgICAgICAiQ0hFQ0sgKHN1Yl9tb2RlIElOICgnY2FtcHVzJywgJ25vcm1hbCcpKSIK
ICAgICAgICApCiAgICBpZiAiZGlyZWN0X3J1bGVfZ3JvdXBzIiBub3QgaW4gY29sdW1uczoKICAg
ICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBBREQgQ09M
VU1OIGRpcmVjdF9ydWxlX2dyb3VwcyBURVhUIE5PVCBOVUxMICIKICAgICAgICAgICAgZiJERUZB
VUxUICd7REVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OfSciCiAgICAgICAgKQog
ICAgICAgIGlmICJkaXJlY3RfcnVsZXNfZW5hYmxlZCIgaW4gY29sdW1uczoKICAgICAgICAgICAg
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZGlyZWN0X3J1
bGVfZ3JvdXBzPSdbXScgV0hFUkUgZGlyZWN0X3J1bGVzX2VuYWJsZWQ9MCIKICAgICAgICAgICAg
KQogICAgaWYgImFzc2lnbmVkX2lwcyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBhc3NpZ25lZF9p
cHMgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdbXSciCiAgICAgICAgKQogICAgaWYgImRvd25fbWJw
cyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxU
RVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBkb3duX21icHMgSU5URUdFUiBOT1QgTlVMTCBERUZB
VUxUIDAgQ0hFQ0sgKGRvd25fbWJwcyA+PSAwKSIKICAgICAgICApCiAgICBpZiAidXBfbWJwcyIg
bm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIg
VEFCTEUgdXNlcnMgQUREIENPTFVNTiB1cF9tYnBzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAw
IENIRUNLICh1cF9tYnBzID49IDApIgogICAgICAgICkKICAgIGlmICJwcmlvcml0eSIgbm90IGlu
IGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUg
dXNlcnMgQUREIENPTFVNTiBwcmlvcml0eSBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ3N0YW5kYXJk
JyAiCiAgICAgICAgICAgICJDSEVDSyAocHJpb3JpdHkgSU4gKCdhZG1pbicsICd2aXAnLCAnc3Rh
bmRhcmQnKSkiCiAgICAgICAgKQogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlVQ
REFURSB1c2VycyBTRVQgcHJpb3JpdHk9J2FkbWluJywgZG93bl9tYnBzPTAsIHVwX21icHM9MCwg
YXNzaWduZWRfaXBzPSdbXScgV0hFUkUgaXNfYWRtaW49MSIKICAgICAgICApCiAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBwcmlvcml0eT0nc3RhbmRh
cmQnIFdIRVJFIGlzX2FkbWluPTAiCiAgICAgICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAg
ICJDUkVBVEUgVU5JUVVFIElOREVYIElGIE5PVCBFWElTVFMgaWR4X3VzZXJzX3R1aWNfcG9ydCAi
CiAgICAgICAgIk9OIHVzZXJzKHR1aWNfcG9ydCkgV0hFUkUgdHVpY19wb3J0ID4gMCIKICAgICkK
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5
LHZhbHVlKSBWQUxVRVMgKD8sPykiLAogICAgICAgIChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0
cihERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBKSksCiAgICApCiAgICBjb25uLmV4ZWN1dGUo
CiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/
LD8pIiwKICAgICAgICAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksIHN0cihERUZBVUxUX0JJ
TExJTkdfUkVTRVRfREFZKSksCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VS
VCBPUiBJR05PUkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAo
QVVUT19ESVNBQkxFX01FVEFfS0VZLCAiMCIpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAg
ICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIs
CiAgICAgICAgKFFPU19FTkFCTEVEX01FVEFfS0VZLCAiMSIpLAogICAgKQogICAgY29ubi5leGVj
dXRlKAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVF
UyAoPyw/KSIsCiAgICAgICAgKFFPU19UT1RBTF9NQlBTX01FVEFfS0VZLCBzdHIoREVGQVVMVF9R
T1NfVE9UQUxfTUJQUykpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQg
T1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgKFFP
U19QUk9GSUxFX01FVEFfS0VZLCBERUZBVUxUX1FPU19QUk9GSUxFKSwKICAgICkKICAgIGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBW
QUxVRVMgKD8sPykiLAogICAgICAgIChOSUdIVF9GUkVFX0VOQUJMRURfTUVUQV9LRVksICIwIiks
CiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBt
ZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoTklHSFRfRlJFRV9TVEFSVF9N
RVRBX0tFWSwgREVGQVVMVF9OSUdIVF9GUkVFX1NUQVJUKSwKICAgICkKICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMg
KD8sPykiLAogICAgICAgIChOSUdIVF9GUkVFX0VORF9NRVRBX0tFWSwgREVGQVVMVF9OSUdIVF9G
UkVFX0VORCksCiAgICApCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05P
UkUgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoCiAgICAgICAg
ICAgIERJUkVDVF9SVUxFU19NRVRBX0tFWSwKICAgICAgICAgICAganNvbi5kdW1wcyhERUZBVUxU
X0dMT0JBTF9ESVJFQ1RfUlVMRVMsIGVuc3VyZV9hc2NpaT1GYWxzZSwgc2VwYXJhdG9ycz0oIiwi
LCAiOiIpKSwKICAgICAgICApLAogICAgKQogICAgY3ljbGVfaWQgPSBjdXJyZW50X2JpbGxpbmdf
Y3ljbGUoY29ubikKICAgIGV4aXN0aW5nX2N5Y2xlID0gY29ubi5leGVjdXRlKAogICAgICAgICJT
RUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKFRSQUZGSUNfTU9OVEhfTUVUQV9L
RVksKQogICAgKS5mZXRjaG9uZSgpCiAgICBpZiBleGlzdGluZ19jeWNsZSBpcyBOb25lOgogICAg
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVl
KSBWQUxVRVMgKD8sPykiLAogICAgICAgICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgY3lj
bGVfaWQpLAogICAgICAgICkKICAgIGVsaWYgTEVHQUNZX01PTlRIX1JFLmZ1bGxtYXRjaChleGlz
dGluZ19jeWNsZVsidmFsdWUiXSk6CiAgICAgICAgIyBTbW9vdGggbWlncmF0aW9uIGZyb20gbGVn
YWN5IFlZWVktTU0gdG8gWVlZWS1NTS1ERCB3aXRob3V0IHplcm9pbmcgdXNhZ2UuCiAgICAgICAg
aWYgZXhpc3RpbmdfY3ljbGVbInZhbHVlIl0gaW4ge25vd19jbigpLnN0cmZ0aW1lKCIlWS0lbSIp
LCBjeWNsZV9pZFs6N119OgogICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAg
ICAiVVBEQVRFIG1ldGEgU0VUIHZhbHVlPT8gV0hFUkUga2V5PT8iLAogICAgICAgICAgICAgICAg
KGN5Y2xlX2lkLCBUUkFGRklDX01PTlRIX01FVEFfS0VZKSwKICAgICAgICAgICAgKQogICAgY29u
bi5jb21taXQoKQogICAgdHJ5OgogICAgICAgIG9zLmNobW9kKERCX1BBVEgsIDBvNjAwKQogICAg
ZXhjZXB0IEZpbGVOb3RGb3VuZEVycm9yOgogICAgICAgIHBhc3MKICAgIHJldHVybiBjb25uCgoK
ZGVmIGNvbm5lY3RfcmVhZG9ubHkoKSAtPiBzcWxpdGUzLkNvbm5lY3Rpb246CiAgICAiIiJPcGVu
IFNRTGl0ZSBpbiByZWFkLW9ubHkgbW9kZSAoV0FMLXNhZmUsIG5ldmVyIGFjcXVpcmVzIGEgd3Jp
dGUgbG9jaykuIiIiCiAgICBpZiBub3QgREJfUEFUSC5leGlzdHMoKToKICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNTAzLCAi5pWw5o2u5bqT5bCa5pyq5Yid5aeL5YyW44CCIikKICAgIGNv
bm4gPSBzcWxpdGUzLmNvbm5lY3QoZiJ7REJfUEFUSC5yZXNvbHZlKCkuYXNfdXJpKCl9P21vZGU9
cm8iLCB1cmk9VHJ1ZSwgdGltZW91dD0xMCkKICAgIGNvbm4ucm93X2ZhY3RvcnkgPSBzcWxpdGUz
LlJvdwogICAgcmV0dXJuIGNvbm4KCgpAY29udGV4dGxpYi5jb250ZXh0bWFuYWdlcgpkZWYgcHJv
Y2Vzc19sb2NrKCk6CiAgICBXT1JLX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRy
dWUpCiAgICBsb2NrX3BhdGggPSBXT1JLX0RJUiAvICJzYi11c2VyLmxvY2siCiAgICB3aXRoIGxv
Y2tfcGF0aC5vcGVuKCJhKyIsIGVuY29kaW5nPSJ1dGYtOCIpIGFzIGxvY2tfZmlsZToKICAgICAg
ICBvcy5jaG1vZChsb2NrX3BhdGgsIDBvNjAwKQogICAgICAgIGlmIGZjbnRsIGlzIG5vdCBOb25l
OgogICAgICAgICAgICBmY250bC5mbG9jayhsb2NrX2ZpbGUuZmlsZW5vKCksIGZjbnRsLkxPQ0tf
RVgpCiAgICAgICAgeWllbGQKCgpkZWYgcGFyc2VfcXVvdGFfZ2IodmFsdWU6IHN0cikgLT4gaW50
OgogICAgdHJ5OgogICAgICAgIGFtb3VudCA9IGRlY2ltYWwuRGVjaW1hbCh2YWx1ZSkKICAgIGV4
Y2VwdCBkZWNpbWFsLkludmFsaWRPcGVyYXRpb24gYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFn
ZXJFcnJvcigi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC77ybMCDo
oajnpLrkuI3pmZDph4/jgIIiKSBmcm9tIGV4YwogICAgaWYgbm90IGFtb3VudC5pc19maW5pdGUo
KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIua1gemHj+mineW6puW/hemhu+aYr+aciemZ
kOaVsOWtl++8jOWNleS9jeS4uiBHQu+8mzAg6KGo56S65LiN6ZmQ6YeP44CCIikKICAgIGlmIGFt
b3VudCA8IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqbkuI3og73l
sI/kuo4gMOOAgiIpCiAgICBxdW90YV9ieXRlcyA9IGludChhbW91bnQgKiBHSUIpCiAgICBpZiBx
dW90YV9ieXRlcyA+IDIgKiogNjMgLSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5rWB
6YeP6aKd5bqm6L+H5aSn44CCIikKICAgIHJldHVybiBxdW90YV9ieXRlcwoKCmRlZiBwYXJzZV9z
ZXJ2ZXJfcXVvdGFfdGIodmFsdWU6IHN0cikgLT4gaW50OgogICAgdHJ5OgogICAgICAgIGFtb3Vu
dCA9IGRlY2ltYWwuRGVjaW1hbCh2YWx1ZSkKICAgIGV4Y2VwdCBkZWNpbWFsLkludmFsaWRPcGVy
YXRpb24gYXMgZXhjOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB
6YeP5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IFRC44CCIikgZnJvbSBleGMKICAgIGlmIG5v
dCBhbW91bnQuaXNfZmluaXRlKCkgb3IgYW1vdW50IDw9IDA6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/lpKfkuo4gMCDnmoTmnInpmZDmlbDl
rZfvvIzljZXkvY3kuLogVELjgIIiKQogICAgcXVvdGFfYnl0ZXMgPSBpbnQoYW1vdW50ICogVElC
KQogICAgaWYgcXVvdGFfYnl0ZXMgPiAyICoqIDYzIC0gMToKICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoIuacjeWKoeWZqOaciOa1gemHj+S4iumZkOi/h+Wkp+OAgiIpCiAgICByZXR1cm4gcXVv
dGFfYnl0ZXMKCgpkZWYgZm10X2diKHZhbHVlOiBpbnQpIC0+IHN0cjoKICAgIHJldHVybiBmInt2
YWx1ZSAvIEdJQjouMmZ9IEdCIgoKCmRlZiBmbXRfdHJhZmZpYyh2YWx1ZTogaW50KSAtPiBzdHI6
CiAgICBpZiB2YWx1ZSA+PSBUSUI6CiAgICAgICAgcmV0dXJuIGYie3ZhbHVlIC8gVElCOi4yZn0g
VEIiCiAgICByZXR1cm4gZm10X2diKHZhbHVlKQoKCmRlZiBub3dfY24oKSAtPiBkdC5kYXRldGlt
ZToKICAgIHJldHVybiBkdC5kYXRldGltZS5ub3coVFpfQ04pCgoKZGVmIHRvZGF5X2NuX3N0cigp
IC0+IHN0cjoKICAgIHJldHVybiBub3dfY24oKS5zdHJmdGltZSgiJVktJW0tJWQiKQoKCmRlZiBw
YXJzZV9iaWxsaW5nX3Jlc2V0X2RheSh2YWx1ZTogb2JqZWN0KSAtPiBpbnQ6CiAgICBpZiBpc2lu
c3RhbmNlKHZhbHVlLCBib29sKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemH
jee9ruaXpeW/hemhu+aYryAxIOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAgaWYgaXNp
bnN0YW5jZSh2YWx1ZSwgaW50KToKICAgICAgICBkYXkgPSB2YWx1ZQogICAgZWxpZiBpc2luc3Rh
bmNlKHZhbHVlLCBzdHIpIGFuZCB2YWx1ZS5zdHJpcCgpLmlzZGlnaXQoKToKICAgICAgICBkYXkg
PSBpbnQodmFsdWUuc3RyaXAoKSkKICAgIGVsc2U6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCLotKbljZXph43nva7ml6Xlv4XpobvmmK8gMSDliLAgMzEg5LmL6Ze055qE5pW05pWw44CCIikK
ICAgIGlmIG5vdCAxIDw9IGRheSA8PSAzMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0
puWNlemHjee9ruaXpeW/hemhu+aYryAxIOWIsCAzMSDkuYvpl7TnmoTmlbTmlbDjgIIiKQogICAg
cmV0dXJuIGRheQoKCmRlZiBwYXJzZV9ub3RlKHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlm
IHZhbHVlIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2
YWx1ZSwgc3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWkh+azqOW/hemhu+aYr+Wt
l+espuS4suOAgiIpCiAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQogICAgaWYgbGVuKGNsZWFu
ZWQpID4gTUFYX05PVEVfTEVOR1RIOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuWkh+az
qOmVv+W6puS4jeiDvei2hei/hyB7TUFYX05PVEVfTEVOR1RIfSDkuKrlrZfnrKbjgIIiKQogICAg
cmV0dXJuIGNsZWFuZWQKCgpkZWYgcGFyc2VfZXhwaXJlc19hdCh2YWx1ZTogb2JqZWN0KSAtPiBz
dHI6CiAgICBpZiB2YWx1ZSBpcyBOb25lOgogICAgICAgIHJldHVybiAiIgogICAgaWYgbm90IGlz
aW5zdGFuY2UodmFsdWUsIHN0cik6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/m
l6XmnJ/moLzlvI/ml6DmlYjvvIzlupTkuLogWVlZWS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAg
Y2xlYW5lZCA9IHZhbHVlLnN0cmlwKCkKICAgIGlmIG5vdCBjbGVhbmVkOgogICAgICAgIHJldHVy
biAiIgogICAgaWYgbm90IERBVEVfUkUuZnVsbG1hdGNoKGNsZWFuZWQpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel5pyf5qC85byP5peg5pWI77yM5bqU5Li6IFlZWVktTU0t
REQg5oiW55WZ56m644CCIikKICAgIHRyeToKICAgICAgICBkdC5kYXRlLmZyb21pc29mb3JtYXQo
Y2xlYW5lZCkKICAgIGV4Y2VwdCBWYWx1ZUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5h
Z2VyRXJyb3IoIuWIsOacn+aXpeacn+S4jeaYr+acieaViOeahOWFrOWOhuaXpeacn+OAgiIpIGZy
b20gZXhjCiAgICByZXR1cm4gY2xlYW5lZAoKCmRlZiBwYXJzZV9zdWJfbW9kZSh2YWx1ZTogb2Jq
ZWN0KSAtPiBzdHI6CiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKSBvciB2YWx1ZSBu
b3QgaW4gVkFMSURfU1VCX01PREVTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF
5qih5byP5Y+q6IO95pivIGNhbXB1cyDmiJYgbm9ybWFs44CCIikKICAgIHJldHVybiB2YWx1ZQoK
CmRlZiBwYXJzZV9wcmlvcml0eSh2YWx1ZTogb2JqZWN0LCAqLCBpc19hZG1pbjogYm9vbCA9IEZh
bHNlKSAtPiBzdHI6CiAgICBpZiBpc19hZG1pbjoKICAgICAgICBpZiB2YWx1ZSBpcyBOb25lIG9y
IHZhbHVlID09ICIiIG9yIHZhbHVlID09ICJhZG1pbiI6CiAgICAgICAgICAgIHJldHVybiAiYWRt
aW4iCiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnrqHnkIblkZjkuqvmnInmnIDpq5jkvJjl
hYjnuqfvvIzkuI3lj5fpmZDpgJ/jgIFJUCDliIbphY3jgIHliIbnuqfmiJbliLDmnJ/pmZDliLbj
gIIiKQogICAgaWYgdmFsdWUgaXMgTm9uZSBvciB2YWx1ZSA9PSAiIjoKICAgICAgICByZXR1cm4g
InN0YW5kYXJkIgogICAgaWYgbm90IGlzaW5zdGFuY2UodmFsdWUsIHN0cikgb3IgdmFsdWUgbm90
IGluIFZBTElEX05PTl9BRE1JTl9QUklPUklUSUVTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigi5pmu6YCa55So5oi35LyY5YWI57qn5Y+q6IO95pivIHZpcCDmiJYgc3RhbmRhcmTjgIIiKQog
ICAgcmV0dXJuIHZhbHVlCgoKZGVmIHBhcnNlX3Fvc190b3RhbF9tYnBzKHZhbHVlOiBvYmplY3Qp
IC0+IGludDoKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGJvb2wpOgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcihmIuacjeWKoeWZqOWHuuermeaAu+W4puWuveWfuuWHhuW/hemhu+aYryB7TUlO
X1FPU19UT1RBTF9NQlBTfSDliLAge01BWF9RT1NfVE9UQUxfTUJQU30g5LmL6Ze055qE5pW05pWw
77yITWJwc++8ieOAgiIpCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAgICAgIG1i
cHMgPSB2YWx1ZQogICAgZWxpZiBpc2luc3RhbmNlKHZhbHVlLCBmbG9hdCk6CiAgICAgICAgaWYg
bm90IHZhbHVlLmlzX2ludGVnZXIoKToKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi
5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a695Z+65YeG5b+F6aG75pivIHtNSU5fUU9TX1RPVEFMX01C
UFN9IOWIsCB7TUFYX1FPU19UT1RBTF9NQlBTfSDkuYvpl7TnmoTmlbTmlbDvvIhNYnBz77yJ44CC
IikKICAgICAgICBtYnBzID0gaW50KHZhbHVlKQogICAgZWxpZiBpc2luc3RhbmNlKHZhbHVlLCBz
dHIpIGFuZCByZS5mdWxsbWF0Y2gociJcZCsiLCB2YWx1ZS5zdHJpcCgpKToKICAgICAgICBtYnBz
ID0gaW50KHZhbHVlLnN0cmlwKCkpCiAgICBlbHNlOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cihmIuacjeWKoeWZqOWHuuermeaAu+W4puWuveWfuuWHhuW/hemhu+aYryB7TUlOX1FPU19UT1RB
TF9NQlBTfSDliLAge01BWF9RT1NfVE9UQUxfTUJQU30g5LmL6Ze055qE5pW05pWw77yITWJwc++8
ieOAgiIpCiAgICBpZiBub3QgTUlOX1FPU19UT1RBTF9NQlBTIDw9IG1icHMgPD0gTUFYX1FPU19U
T1RBTF9NQlBTOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuacjeWKoeWZqOWHuuermeaA
u+W4puWuveWfuuWHhuW/hemhu+aYryB7TUlOX1FPU19UT1RBTF9NQlBTfSDliLAge01BWF9RT1Nf
VE9UQUxfTUJQU30g5LmL6Ze055qE5pW05pWw77yITWJwc++8ieOAgiIpCiAgICByZXR1cm4gbWJw
cwoKCmRlZiBwYXJzZV9zcGVlZF9tYnBzKHZhbHVlOiBvYmplY3QsIGxhYmVsOiBzdHIgPSAi572R
6YCf5LiK6ZmQIikgLT4gaW50OgogICAgaWYgdmFsdWUgaXMgTm9uZSBvciB2YWx1ZSA9PSAiIjoK
ICAgICAgICByZXR1cm4gMAogICAgaWYgaXNpbnN0YW5jZSh2YWx1ZSwgYm9vbCk6CiAgICAgICAg
cmFpc2UgTWFuYWdlckVycm9yKGYie2xhYmVsfeW/hemhu+aYr+mdnui0n+aVtOaVsO+8iE1icHPv
vInjgIIiKQogICAgaWYgaXNpbnN0YW5jZSh2YWx1ZSwgaW50KToKICAgICAgICBtYnBzID0gdmFs
dWUKICAgIGVsaWYgaXNpbnN0YW5jZSh2YWx1ZSwgZmxvYXQpOgogICAgICAgIGlmIG5vdCB2YWx1
ZS5pc19pbnRlZ2VyKCk6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntsYWJlbH3l
v4XpobvmmK/mlbTmlbDvvIhNYnBz77yJ44CCIikKICAgICAgICBtYnBzID0gaW50KHZhbHVlKQog
ICAgZWxpZiBpc2luc3RhbmNlKHZhbHVlLCBzdHIpOgogICAgICAgIGNsZWFuZWQgPSB2YWx1ZS5z
dHJpcCgpCiAgICAgICAgaWYgbm90IGNsZWFuZWQ6CiAgICAgICAgICAgIHJldHVybiAwCiAgICAg
ICAgaWYgbm90IHJlLmZ1bGxtYXRjaChyIlxkKyIsIGNsZWFuZWQpOgogICAgICAgICAgICByYWlz
ZSBNYW5hZ2VyRXJyb3IoZiJ7bGFiZWx95b+F6aG75piv6Z2e6LSf5pW05pWw77yITWJwc++8ieOA
giIpCiAgICAgICAgbWJwcyA9IGludChjbGVhbmVkKQogICAgZWxzZToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoZiJ7bGFiZWx95b+F6aG75piv6Z2e6LSf5pW05pWw77yITWJwc++8ieOAgiIp
CiAgICBpZiBtYnBzIDwgMCBvciBtYnBzID4gTUFYX1NQRUVEX01CUFM6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKGYie2xhYmVsfeiMg+WbtOW/hemhu+WcqCAwIOWIsCB7TUFYX1NQRUVEX01C
UFN9IE1icHMg5LmL6Ze044CCIikKICAgIHJldHVybiBtYnBzCgoKZGVmIGV4dHJhY3RfcHJveHlf
c2VydmVyX2lwKGxpbmU6IHN0cikgLT4gc3RyIHwgTm9uZToKICAgIG1hdGNoID0gcmUuc2VhcmNo
KHIic2VydmVyOlxzKihbXixcfV0rKSIsIGxpbmUpCiAgICBpZiBub3QgbWF0Y2g6CiAgICAgICAg
cmV0dXJuIE5vbmUKICAgIHJhdyA9IG1hdGNoLmdyb3VwKDEpLnN0cmlwKCkuc3RyaXAoIidcIiIp
LnN0cmlwKCJbXSIpCiAgICB0cnk6CiAgICAgICAgcmV0dXJuIHN0cihpcGFkZHJlc3MuaXBfYWRk
cmVzcyhyYXcpKQogICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKCgpf
YXZhaWxhYmxlX2lwc19jYWNoZTogdHVwbGVbZmxvYXQsIHN0ciwgbGlzdFtkaWN0W3N0ciwgc3Ry
XV1dIHwgTm9uZSA9IE5vbmUKCgpkZWYgYXZhaWxhYmxlX3NlcnZlcl9pcHMoKSAtPiBsaXN0W2Rp
Y3Rbc3RyLCBzdHJdXToKICAgICIiIkRpc2NvdmVyIHB1YmxpYyBzZXJ2ZXIgSVB2NC9JUHY2IGFk
ZHJlc3NlcyBmcm9tIHByb3h5IHRlbXBsYXRlIGFuZCBsaXZlIE5JQ3MuIiIiCiAgICBnbG9iYWwg
X2F2YWlsYWJsZV9pcHNfY2FjaGUKICAgIG5vd19tb25vID0gdGltZS5tb25vdG9uaWMoKQogICAg
Y2FjaGVfa2V5ID0gc3RyKFNVQlNDUklCRV9ESVIpCiAgICBpZiAoCiAgICAgICAgbm90IERSWV9S
VU4KICAgICAgICBhbmQgX2F2YWlsYWJsZV9pcHNfY2FjaGUgaXMgbm90IE5vbmUKICAgICAgICBh
bmQgX2F2YWlsYWJsZV9pcHNfY2FjaGVbMV0gPT0gY2FjaGVfa2V5CiAgICAgICAgYW5kIChub3df
bW9ubyAtIF9hdmFpbGFibGVfaXBzX2NhY2hlWzBdKSA8IDEwLjAKICAgICk6CiAgICAgICAgcmV0
dXJuIGNvcHkuZGVlcGNvcHkoX2F2YWlsYWJsZV9pcHNfY2FjaGVbMl0pCgogICAgc2Vlbjogc2V0
W3N0cl0gPSBzZXQoKQogICAgaXRlbXM6IGxpc3RbZGljdFtzdHIsIHN0cl1dID0gW10KCiAgICBk
ZWYgX2FkZChyYXdfaXA6IHN0cikgLT4gTm9uZToKICAgICAgICB0cnk6CiAgICAgICAgICAgIGFk
ZHIgPSBpcGFkZHJlc3MuaXBfYWRkcmVzcyhyYXdfaXAuc3RyaXAoIltdICIpKQogICAgICAgIGV4
Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBpZiBhZGRyLmlzX2xv
b3BiYWNrIG9yIGFkZHIuaXNfbGlua19sb2NhbCBvciBhZGRyLmlzX211bHRpY2FzdCBvciBhZGRy
LmlzX3Vuc3BlY2lmaWVkOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBub3JtID0gc3RyKGFk
ZHIpCiAgICAgICAgaWYgbm9ybSBpbiBzZWVuOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBz
ZWVuLmFkZChub3JtKQogICAgICAgIGl0ZW1zLmFwcGVuZCh7ImlwIjogbm9ybSwgImZhbWlseSI6
ICJpcHY2IiBpZiBhZGRyLnZlcnNpb24gPT0gNiBlbHNlICJpcHY0In0pCgogICAgdHJ5OgogICAg
ICAgIGZvciBsaW5lIGluIGJhc2VfcHJveHlfbGluZXMoKToKICAgICAgICAgICAgaXBfdmFsID0g
ZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGluZSkKICAgICAgICAgICAgaWYgaXBfdmFsOgogICAg
ICAgICAgICAgICAgX2FkZChpcF92YWwpCiAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAg
IHBhc3MKCiAgICBpZiBub3QgRFJZX1JVTiBhbmQgY29tbWFuZF9leGlzdHMoImlwIik6CiAgICAg
ICAgcmVzID0gcnVuKFsiaXAiLCAiLW8iLCAiYWRkciIsICJzaG93IiwgInNjb3BlIiwgImdsb2Jh
bCJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGZvciBsaW5lIGluIHJlcy5z
dGRvdXQuc3BsaXRsaW5lcygpOgogICAgICAgICAgICBpZiByZS5zZWFyY2gociJcYig/OnRlbnRh
dGl2ZXxkYWRmYWlsZWQpXGIiLCBsaW5lKToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
ICAgICAgIG0gPSByZS5zZWFyY2gociJcYmluZXQ2P1xzKyhbMC05YS1mQS1GOi5dKykvXGQrIiwg
bGluZSkKICAgICAgICAgICAgaWYgbm90IG06CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAg
ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBhZGRyID0gaXBhZGRyZXNzLmlwX2FkZHJlc3Mo
bS5ncm91cCgxKSkKICAgICAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgICAgICAg
ICBjb250aW51ZQogICAgICAgICAgICBpZiBhZGRyLmlzX3ByaXZhdGUgb3Igbm90IGFkZHIuaXNf
Z2xvYmFsOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgX2FkZChzdHIoYWRk
cikpCgogICAgaWYgbm90IERSWV9SVU46CiAgICAgICAgX2F2YWlsYWJsZV9pcHNfY2FjaGUgPSAo
bm93X21vbm8sIGNhY2hlX2tleSwgY29weS5kZWVwY29weShpdGVtcykpCiAgICByZXR1cm4gaXRl
bXMKCgpkZWYgcGFyc2VfYXNzaWduZWRfaXBzKHZhbHVlOiBvYmplY3QsICosIHZhbGlkYXRlX2F2
YWlsYWJsZTogYm9vbCA9IEZhbHNlKSAtPiBsaXN0W3N0cl06CiAgICBpZiB2YWx1ZSBpcyBOb25l
IG9yIHZhbHVlID09ICIiOgogICAgICAgIHJldHVybiBbXQogICAgcmF3X2xpc3Q6IG9iamVjdCA9
IHZhbHVlCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBzdHIpOgogICAgICAgIHRyeToKICAgICAg
ICAgICAgcmF3X2xpc3QgPSBqc29uLmxvYWRzKHZhbHVlKQogICAgICAgIGV4Y2VwdCBqc29uLkpT
T05EZWNvZGVFcnJvciBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiYXNz
aWduZWRfaXBzIOW/hemhu+aYryBJUCDlnLDlnYDmlbDnu4TjgIIiKSBmcm9tIGV4YwogICAgaWYg
bm90IGlzaW5zdGFuY2UocmF3X2xpc3QsIGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigiYXNzaWduZWRfaXBzIOW/hemhu+aYryBJUCDlnLDlnYDmlbDnu4TjgIIiKQogICAgbm9ybWFs
aXplZDogbGlzdFtzdHJdID0gW10KICAgIHNlZW46IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBp
dGVtIGluIHJhd19saXN0OgogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGl0ZW0sIHN0cik6CiAg
ICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiYXNzaWduZWRfaXBzIOS4reeahOavj+S4gOmh
uemDveW/hemhu+aYr+Wtl+espuS4suW9ouW8j+eahCBJUCDlnLDlnYDjgIIiKQogICAgICAgIGNs
ZWFuZWQgPSBpdGVtLnN0cmlwKCkuc3RyaXAoIltdIikKICAgICAgICBpZiBub3QgY2xlYW5lZDoK
ICAgICAgICAgICAgY29udGludWUKICAgICAgICB0cnk6CiAgICAgICAgICAgIGlwX3N0ciA9IHN0
cihpcGFkZHJlc3MuaXBfYWRkcmVzcyhjbGVhbmVkKSkKICAgICAgICBleGNlcHQgVmFsdWVFcnJv
ciBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaViOeahCBJUCDl
nLDlnYDvvJp7aXRlbX0iKSBmcm9tIGV4YwogICAgICAgIGlmIGlwX3N0ciBub3QgaW4gc2VlbjoK
ICAgICAgICAgICAgc2Vlbi5hZGQoaXBfc3RyKQogICAgICAgICAgICBub3JtYWxpemVkLmFwcGVu
ZChpcF9zdHIpCiAgICBpZiB2YWxpZGF0ZV9hdmFpbGFibGUgYW5kIG5vcm1hbGl6ZWQ6CiAgICAg
ICAgYXZhaWwgPSB7ZW50cnlbImlwIl0gZm9yIGVudHJ5IGluIGF2YWlsYWJsZV9zZXJ2ZXJfaXBz
KCl9CiAgICAgICAgaWYgYXZhaWw6CiAgICAgICAgICAgIHVua25vd24gPSBbaXAgZm9yIGlwIGlu
IG5vcm1hbGl6ZWQgaWYgaXAgbm90IGluIGF2YWlsXQogICAgICAgICAgICBpZiB1bmtub3duOgog
ICAgICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5omA6YCJIElQIOS4jeWcqOW9k+WJ
jeacjeWKoeWZqOWPr+eUqOWcsOWdgOWIl+ihqOS4re+8mnsnLCAnLmpvaW4odW5rbm93bil9IikK
ICAgIHJldHVybiBub3JtYWxpemVkCgoKZGVmIHBhcnNlX3VzZXJfYXNzaWduZWRfaXBzKHJhdzog
b2JqZWN0KSAtPiBsaXN0W3N0cl06CiAgICB0cnk6CiAgICAgICAgcmV0dXJuIHBhcnNlX2Fzc2ln
bmVkX2lwcyhyYXcsIHZhbGlkYXRlX2F2YWlsYWJsZT1GYWxzZSkKICAgIGV4Y2VwdCBNYW5hZ2Vy
RXJyb3I6CiAgICAgICAgcmV0dXJuIFtdCgoKZGVmIGlzX3VzZXJfZXhwaXJlZChyb3c6IHNxbGl0
ZTMuUm93LCB0b2RheTogc3RyIHwgTm9uZSA9IE5vbmUpIC0+IGJvb2w6CiAgICBpZiByb3dbImlz
X2FkbWluIl06CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBleHBpcmVzX2F0ID0gcm93WyJleHBp
cmVzX2F0Il0KICAgIGlmIG5vdCBleHBpcmVzX2F0OgogICAgICAgIHJldHVybiBGYWxzZQogICAg
cmVmID0gdG9kYXlfY25fc3RyKCkgaWYgdG9kYXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAgICByZXR1
cm4gcmVmID4gZXhwaXJlc19hdAoKCmRlZiBleHBpcmVzX2F0X3VuaXhfdHMoZXhwaXJlc19hdDog
c3RyKSAtPiBpbnQgfCBOb25lOgogICAgaWYgbm90IGV4cGlyZXNfYXQ6CiAgICAgICAgcmV0dXJu
IE5vbmUKICAgIGRhdGVfb2JqID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KGV4cGlyZXNfYXQpCiAg
ICBlbmRfb2ZfZGF5ID0gZHQuZGF0ZXRpbWUoCiAgICAgICAgZGF0ZV9vYmoueWVhciwgZGF0ZV9v
YmoubW9udGgsIGRhdGVfb2JqLmRheSwgMjMsIDU5LCA1OSwgdHppbmZvPVRaX0NOCiAgICApCiAg
ICByZXR1cm4gaW50KGVuZF9vZl9kYXkudGltZXN0YW1wKCkpCgoKZGVmIGJpbGxpbmdfY3ljbGVf
c3RhcnQocmVzZXRfZGF5OiBpbnQsIHRvZGF5OiBkdC5kYXRlIHwgTm9uZSA9IE5vbmUpIC0+IHN0
cjoKICAgIHJlZiA9IG5vd19jbigpLmRhdGUoKSBpZiB0b2RheSBpcyBOb25lIGVsc2UgdG9kYXkK
ICAgIGNsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxlbmRhci5tb250aHJhbmdlKHJlZi55ZWFy
LCByZWYubW9udGgpWzFdKQogICAgaWYgcmVmLmRheSA+PSBjbGFtcGVkOgogICAgICAgIHJldHVy
biBkdC5kYXRlKHJlZi55ZWFyLCByZWYubW9udGgsIGNsYW1wZWQpLmlzb2Zvcm1hdCgpCiAgICBp
ZiByZWYubW9udGggPT0gMToKICAgICAgICBwcmV2X3llYXIsIHByZXZfbW9udGggPSByZWYueWVh
ciAtIDEsIDEyCiAgICBlbHNlOgogICAgICAgIHByZXZfeWVhciwgcHJldl9tb250aCA9IHJlZi55
ZWFyLCByZWYubW9udGggLSAxCiAgICBwcmV2X2NsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxl
bmRhci5tb250aHJhbmdlKHByZXZfeWVhciwgcHJldl9tb250aClbMV0pCiAgICByZXR1cm4gZHQu
ZGF0ZShwcmV2X3llYXIsIHByZXZfbW9udGgsIHByZXZfY2xhbXBlZCkuaXNvZm9ybWF0KCkKCgpk
ZWYgY3VycmVudF90cmFmZmljX21vbnRoKHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5vbmUpIC0+
IHN0cjoKICAgIGRheSA9IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkgaWYgcmVzZXRfZGF5IGlz
IE5vbmUgZWxzZSByZXNldF9kYXkKICAgIHJldHVybiBiaWxsaW5nX2N5Y2xlX3N0YXJ0KGRheSkK
CgpkZWYgYmlsbGluZ19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6
CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEg
V0hFUkUga2V5PT8iLCAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksKQogICAgKS5mZXRjaG9u
ZSgpCiAgICB0cnk6CiAgICAgICAgdmFsdWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cgaXMg
bm90IE5vbmUgZWxzZSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICBleGNlcHQgKFR5cGVF
cnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdfUkVTRVRf
REFZCiAgICBpZiBub3QgMSA8PSB2YWx1ZSA8PSAzMToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRf
QklMTElOR19SRVNFVF9EQVkKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBjdXJyZW50X2JpbGxpbmdf
Y3ljbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzdHI6CiAgICBkYXkgPSBiaWxsaW5n
X3Jlc2V0X2RheShjb25uKQogICAgaWYgZGF5ID09IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVk6
CiAgICAgICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aCgpCiAgICB0cnk6CiAgICAgICAg
cmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aChkYXkpCiAgICBleGNlcHQgVHlwZUVycm9yOgog
ICAgICAgIHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9udGgoKQoKCmRlZiBzZXRfYmlsbGluZ19y
ZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBkYXk6IGludCkgLT4gTm9uZToKICAg
IHZhbGlkX2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRheSkKICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAg
ICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1
ZSIsCiAgICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBzdHIodmFsaWRfZGF5KSks
CiAgICApCiAgICAjIFByb3RlY3QgY3VycmVudCBtb250aCB1c2FnZSBmcm9tIGFjY2lkZW50YWwg
cmVzZXQgd2hlbiBjaGFuZ2luZyBiaWxsaW5nIGRheS4KICAgIGNvbm4uZXhlY3V0ZSgKICAgICAg
ICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9O
IENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAg
ICAgKFRSQUZGSUNfTU9OVEhfTUVUQV9LRVksIGJpbGxpbmdfY3ljbGVfc3RhcnQodmFsaWRfZGF5
KSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIGF1dG9fZGlzYWJsZV9vdmVyX3F1b3Rh
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9vbDoKICAgIHJvdyA9IGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChBVVRPX0RJ
U0FCTEVfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlzIG5vdCBO
b25lIGFuZCByb3dbInZhbHVlIl0gPT0gIjEiCgoKZGVmIHNldF9hdXRvX2Rpc2FibGVfb3Zlcl9x
dW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxV
RVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9
ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChBVVRPX0RJU0FCTEVfTUVUQV9LRVksICIxIiBpZiBl
bmFibGVkIGVsc2UgIjAiKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgcW9zX2VuYWJs
ZWQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBib29sOgogICAgcm93ID0gY29ubi5leGVj
dXRlKAogICAgICAgICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKFFPU19F
TkFCTEVEX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAg
ICAgICAgcmV0dXJuIFRydWUKICAgIHJldHVybiByb3dbInZhbHVlIl0gPT0gIjEiCgoKZGVmIHNl
dF9xb3NfZW5hYmxlZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+
IE5vbmU6CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZh
bHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBT
RVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChRT1NfRU5BQkxFRF9NRVRBX0tFWSwg
IjEiIGlmIGVuYWJsZWQgZWxzZSAiMCIpLAogICAgKQogICAgY29ubi5jb21taXQoKQoKCmRlZiBx
b3NfdG90YWxfbWJwcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHJvdyA9
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9
PyIsIChRT1NfVE9UQUxfTUJQU19NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIHRyeToK
ICAgICAgICB2YWx1ZSA9IGludChyb3dbInZhbHVlIl0pIGlmIHJvdyBpcyBub3QgTm9uZSBlbHNl
IERFRkFVTFRfUU9TX1RPVEFMX01CUFMKICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9y
KToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfUU9TX1RPVEFMX01CUFMKICAgIGlmIG5vdCBNSU5f
UU9TX1RPVEFMX01CUFMgPD0gdmFsdWUgPD0gTUFYX1FPU19UT1RBTF9NQlBTOgogICAgICAgIHZh
bHVlID0gREVGQVVMVF9RT1NfVE9UQUxfTUJQUwogICAgcmV0dXJuIHZhbHVlCgoKZGVmIHNldF9x
b3NfdG90YWxfbWJwcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIG1icHM6IGludCkgLT4gTm9u
ZToKICAgIHZhbGlkID0gcGFyc2VfcW9zX3RvdGFsX21icHMobWJwcykKICAgIGNvbm4uZXhlY3V0
ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAg
ICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1
ZSIsCiAgICAgICAgKFFPU19UT1RBTF9NQlBTX01FVEFfS0VZLCBzdHIodmFsaWQpKSwKICAgICkK
ICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgcGFyc2VfcW9zX3Byb2ZpbGUodmFsdWU6IG9iamVjdCkg
LT4gc3RyOgogICAgaWYgbm90IGlzaW5zdGFuY2UodmFsdWUsIHN0cikgb3IgdmFsdWUgbm90IGlu
IFFPU19QUk9GSUxFUzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoInFvc19wcm9maWxlIOW/
hemhu+aYryBiYWxhbmNlZOOAgWFkbWluX2ZpcnN044CBZHVhbF9oaWdoIOaIliBmYWly44CCIikK
ICAgIHJldHVybiB2YWx1ZQoKCmRlZiBxb3Nfd2VpZ2h0c19mb3IocHJvZmlsZTogc3RyKSAtPiBk
aWN0W3N0ciwgaW50XToKICAgIHNwZWMgPSBRT1NfUFJPRklMRVMuZ2V0KHByb2ZpbGUsIFFPU19Q
Uk9GSUxFU1tERUZBVUxUX1FPU19QUk9GSUxFXSkKICAgIHJldHVybiB7CiAgICAgICAgImFkbWlu
IjogaW50KHNwZWNbImFkbWluIl0pLAogICAgICAgICJ2aXAiOiBpbnQoc3BlY1sidmlwIl0pLAog
ICAgICAgICJzdGFuZGFyZCI6IGludChzcGVjWyJzdGFuZGFyZCJdKSwKICAgIH0KCgpkZWYgcW9z
X3Byb2ZpbGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzdHI6CiAgICByb3cgPSBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAo
UU9TX1BST0ZJTEVfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgbm90
IE5vbmUgYW5kIHJvd1sidmFsdWUiXSBpbiBRT1NfUFJPRklMRVM6CiAgICAgICAgcmV0dXJuIHJv
d1sidmFsdWUiXQogICAgcmV0dXJuIERFRkFVTFRfUU9TX1BST0ZJTEUKCgpkZWYgc2V0X3Fvc19w
cm9maWxlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgcHJvZmlsZTogc3RyKSAtPiBOb25lOgog
ICAgdmFsaWQgPSBwYXJzZV9xb3NfcHJvZmlsZShwcm9maWxlKQogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAg
ICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwK
ICAgICAgICAoUU9TX1BST0ZJTEVfTUVUQV9LRVksIHZhbGlkKSwKICAgICkKICAgIGNvbm4uY29t
bWl0KCkKCgpkZWYgcGFyc2VfbmlnaHRfZnJlZV90aW1lKHZhbHVlOiBvYmplY3QsIGxhYmVsOiBz
dHIgPSAi5pe26Ze0IikgLT4gc3RyOgogICAgaWYgbm90IGlzaW5zdGFuY2UodmFsdWUsIHN0cik6
CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYie2xhYmVsfeagvOW8j+aXoOaViO+8jOivt+S9
v+eUqEhIOk1N77yI5aaCMDA6MDDvvInjgIIiKQogICAgY2xlYW5lZCA9IHZhbHVlLnN0cmlwKCkK
ICAgIGlmIG5vdCBUSU1FX0hITU1fUkUuZnVsbG1hdGNoKGNsZWFuZWQpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcihmIntsYWJlbH3moLzlvI/ml6DmlYjvvIzor7fkvb/nlKgyNOWwj+aXtuWI
tkhIOk1N77yIMDA6MDDigJMyMzo1Oe+8ieOAgiIpCiAgICBpZiBjbGVhbmVkID09ICIyNDowMCI6
CiAgICAgICAgcmV0dXJuICIwMDowMCIKICAgIHJldHVybiBjbGVhbmVkCgoKZGVmIF9oaG1tX3Rv
X21pbnV0ZXMoaGhtbTogc3RyKSAtPiBpbnQ6CiAgICBob3VyX3N0ciwgbWludXRlX3N0ciA9IGho
bW0uc3BsaXQoIjoiLCAxKQogICAgcmV0dXJuIGludChob3VyX3N0cikgKiA2MCArIGludChtaW51
dGVfc3RyKQoKCmRlZiBfbWludXRlc190b19oaG1tKG1pbnV0ZXM6IGludCkgLT4gc3RyOgogICAg
bm9ybSA9IG1pbnV0ZXMgJSAxNDQwCiAgICByZXR1cm4gZiJ7bm9ybSAvLyA2MDowMmR9Ontub3Jt
ICUgNjA6MDJkfSIKCgpkZWYgdmFsaWRhdGVfbmlnaHRfZnJlZV93aW5kb3coc3RhcnRfcmF3OiBv
YmplY3QsIGVuZF9yYXc6IG9iamVjdCkgLT4gdHVwbGVbc3RyLCBzdHJdOgogICAgc3RhcnRfaGht
bSA9IHBhcnNlX25pZ2h0X2ZyZWVfdGltZShzdGFydF9yYXcsICLlhY3otLnml7bmrrXlvIDlp4vm
l7bpl7QiKQogICAgZW5kX2hobW0gPSBwYXJzZV9uaWdodF9mcmVlX3RpbWUoZW5kX3JhdywgIuWF
jei0ueaXtuautee7k+adn+aXtumXtCIpCiAgICBzdGFydF9taW4gPSBfaGhtbV90b19taW51dGVz
KHN0YXJ0X2hobW0pCiAgICBlbmRfbWluID0gX2hobW1fdG9fbWludXRlcyhlbmRfaGhtbSkKICAg
IGlmIHN0YXJ0X21pbiA9PSBlbmRfbWluOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5YWN
6LS55pe25q615byA5aeL5pe26Ze05LiO57uT5p2f5pe26Ze05LiN6IO955u45ZCM44CCIikKICAg
IGR1cmF0aW9uID0gKGVuZF9taW4gLSBzdGFydF9taW4pICUgMTQ0MAogICAgaWYgZHVyYXRpb24g
PCBNSU5fTklHSFRfRlJFRV9EVVJBVElPTl9NSU4gb3IgZHVyYXRpb24gPiAxNDQwIC0gTUlOX05J
R0hUX0ZSRUVfRFVSQVRJT05fTUlOOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5YWN6LS5
5pe25q615oC75pe26ZW/6ZyA5ZyoMTDliIbpkp/oh7MyM+Wwj+aXtjUw5YiG6ZKf5LmL6Ze044CC
IikKICAgIHJldHVybiBzdGFydF9oaG1tLCBlbmRfaGhtbQoKCmRlZiBuaWdodF9mcmVlX2VuYWJs
ZWQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBib29sOgogICAgcm93ID0gY29ubi5leGVj
dXRlKAogICAgICAgICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKE5JR0hU
X0ZSRUVfRU5BQkxFRF9NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIHJldHVybiByb3cg
aXMgbm90IE5vbmUgYW5kIHJvd1sidmFsdWUiXSA9PSAiMSIKCgpkZWYgc2V0X25pZ2h0X2ZyZWVf
ZW5hYmxlZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6
CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBW
QUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFs
dWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChOSUdIVF9GUkVFX0VOQUJMRURfTUVUQV9LRVks
ICIxIiBpZiBlbmFibGVkIGVsc2UgIjAiKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYg
bmlnaHRfZnJlZV93aW5kb3coY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiB0dXBsZVtzdHIs
IHN0cl06CiAgICBzX3JvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIHZhbHVlIEZS
T00gbWV0YSBXSEVSRSBrZXk9PyIsIChOSUdIVF9GUkVFX1NUQVJUX01FVEFfS0VZLCkKICAgICku
ZmV0Y2hvbmUoKQogICAgZV9yb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1
ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoTklHSFRfRlJFRV9FTkRfTUVUQV9LRVksKQogICAg
KS5mZXRjaG9uZSgpCiAgICByYXdfc3RhcnQgPSBzX3Jvd1sidmFsdWUiXSBpZiBzX3JvdyBpcyBu
b3QgTm9uZSBlbHNlIERFRkFVTFRfTklHSFRfRlJFRV9TVEFSVAogICAgcmF3X2VuZCA9IGVfcm93
WyJ2YWx1ZSJdIGlmIGVfcm93IGlzIG5vdCBOb25lIGVsc2UgREVGQVVMVF9OSUdIVF9GUkVFX0VO
RAogICAgdHJ5OgogICAgICAgIHJldHVybiB2YWxpZGF0ZV9uaWdodF9mcmVlX3dpbmRvdyhyYXdf
c3RhcnQsIHJhd19lbmQpCiAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgIHJldHVybiBE
RUZBVUxUX05JR0hUX0ZSRUVfU1RBUlQsIERFRkFVTFRfTklHSFRfRlJFRV9FTkQKCgpkZWYgc2V0
X25pZ2h0X2ZyZWVfd2luZG93KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgc3RhcnRfcmF3OiBv
YmplY3QsIGVuZF9yYXc6IG9iamVjdCkgLT4gdHVwbGVbc3RyLCBzdHJdOgogICAgc3RhcnRfaGht
bSwgZW5kX2hobW0gPSB2YWxpZGF0ZV9uaWdodF9mcmVlX3dpbmRvdyhzdGFydF9yYXcsIGVuZF9y
YXcpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVl
KSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQg
dmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChOSUdIVF9GUkVFX1NUQVJUX01FVEFfS0VZ
LCBzdGFydF9oaG1tKSwKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElO
VE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtl
eSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKE5JR0hUX0ZS
RUVfRU5EX01FVEFfS0VZLCBlbmRfaGhtbSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBy
ZXR1cm4gc3RhcnRfaGhtbSwgZW5kX2hobW0KCgpkZWYgbmlnaHRfZnJlZV9zdGF0dXMoCiAgICBj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sICosIG5vdzogZHQuZGF0ZXRpbWUgfCBOb25lID0gTm9u
ZQopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgZW5hYmxlZCA9IG5pZ2h0X2ZyZWVfZW5hYmxl
ZChjb25uKQogICAgc3RhcnRfaGhtbSwgZW5kX2hobW0gPSBuaWdodF9mcmVlX3dpbmRvdyhjb25u
KQogICAgc3RhcnRfbWluID0gX2hobW1fdG9fbWludXRlcyhzdGFydF9oaG1tKQogICAgZW5kX21p
biA9IF9oaG1tX3RvX21pbnV0ZXMoZW5kX2hobW0pCiAgICBlZmZfc3RhcnRfbWluID0gKHN0YXJ0
X21pbiArIE5JR0hUX0ZSRUVfU1RBUlRfREVMQVlfTUlOKSAlIDE0NDAKICAgIGVmZl9lbmRfbWlu
ID0gKGVuZF9taW4gLSBOSUdIVF9GUkVFX0VORF9MRUFEX01JTikgJSAxNDQwCiAgICBlZmZfZHVy
YXRpb24gPSAoZWZmX2VuZF9taW4gLSBlZmZfc3RhcnRfbWluKSAlIDE0NDAKICAgIGN1cnJlbnQg
PSBub3cuYXN0aW1lem9uZShUWl9DTikgaWYgbm93IGlzIG5vdCBOb25lIGVsc2Ugbm93X2NuKCkK
ICAgIGN1cl9taW4gPSBjdXJyZW50LmhvdXIgKiA2MCArIGN1cnJlbnQubWludXRlCiAgICBpbl93
aW5kb3cgPSAoKGN1cl9taW4gLSBlZmZfc3RhcnRfbWluKSAlIDE0NDApIDwgZWZmX2R1cmF0aW9u
CiAgICByZXR1cm4gewogICAgICAgICJlbmFibGVkIjogZW5hYmxlZCwKICAgICAgICAic3RhcnRf
dGltZSI6IHN0YXJ0X2hobW0sCiAgICAgICAgImVuZF90aW1lIjogZW5kX2hobW0sCiAgICAgICAg
ImVmZmVjdGl2ZV9zdGFydCI6IF9taW51dGVzX3RvX2hobW0oZWZmX3N0YXJ0X21pbiksCiAgICAg
ICAgImVmZmVjdGl2ZV9lbmQiOiBfbWludXRlc190b19oaG1tKGVmZl9lbmRfbWluKSwKICAgICAg
ICAic3RhcnRfZGVsYXlfbWludXRlcyI6IE5JR0hUX0ZSRUVfU1RBUlRfREVMQVlfTUlOLAogICAg
ICAgICJlbmRfbGVhZF9taW51dGVzIjogTklHSFRfRlJFRV9FTkRfTEVBRF9NSU4sCiAgICAgICAg
ImluX3dpbmRvd19ub3ciOiBpbl93aW5kb3csCiAgICAgICAgImFjdGl2ZV9ub3ciOiBib29sKGVu
YWJsZWQgYW5kIGluX3dpbmRvdyksCiAgICB9CgoKZGVmIGlzX25pZ2h0X2ZyZWVfYWN0aXZlX25v
dygKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgKiwgbm93OiBkdC5kYXRldGltZSB8IE5v
bmUgPSBOb25lCikgLT4gYm9vbDoKICAgIHJldHVybiBib29sKG5pZ2h0X2ZyZWVfc3RhdHVzKGNv
bm4sIG5vdz1ub3cpWyJhY3RpdmVfbm93Il0pCgoKZGVmIG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWlu
KHJhdzogb2JqZWN0KSAtPiBzdHI6CiAgICAiIiJFeHRyYWN0IGFuZCBub3JtYWxpemUgYW4gZVRM
RCsxIHJvb3QgZG9tYWluIGZyb20gYSBVUkwsIHJ1bGUgbGluZSwgb3IgaG9zdC4iIiIKICAgIGlm
IG5vdCBpc2luc3RhbmNlKHJhdywgc3RyKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWf
n+WQjeW/hemhu+aYr+Wtl+espuS4suOAgiIpCiAgICB0ZXh0ID0gcmF3LnN0cmlwKCkKICAgIGlm
IG5vdCB0ZXh0OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5Z+f5ZCN5LiN6IO95Li656m6
44CCIikKICAgIGlmIHRleHQuc3RhcnRzd2l0aCgiLSAiKToKICAgICAgICB0ZXh0ID0gdGV4dFsy
Ol0uc3RyaXAoKQogICAgdXBwZXIgPSB0ZXh0LnVwcGVyKCkKICAgIGlmIHVwcGVyLnN0YXJ0c3dp
dGgoIkRPTUFJTi1TVUZGSVgsIikgb3IgdXBwZXIuc3RhcnRzd2l0aCgiRE9NQUlOLCIpOgogICAg
ICAgIHBhcnRzID0gdGV4dC5zcGxpdCgiLCIsIDIpCiAgICAgICAgdGV4dCA9IHBhcnRzWzFdLnN0
cmlwKCkuc3RyaXAoIlwiJyIpIGlmIGxlbihwYXJ0cykgPj0gMiBlbHNlICIiCiAgICBpZiBub3Qg
dGV4dDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTln5/lkI3miJbnvZHl
nYDvvJp7cmF3fSIpCiAgICBpZiAiOi8vIiBpbiB0ZXh0OgogICAgICAgIHBhcnNlZCA9IHVybGxp
Yi5wYXJzZS51cmxzcGxpdCh0ZXh0KQogICAgZWxzZToKICAgICAgICBwYXJzZWQgPSB1cmxsaWIu
cGFyc2UudXJsc3BsaXQoImh0dHA6Ly8iICsgdGV4dCkKICAgIGhvc3QgPSAocGFyc2VkLmhvc3Ru
YW1lIG9yICIiKS5zdHJpcCgpLmxvd2VyKCkucnN0cmlwKCIuIikKICAgIGlmIG5vdCBob3N0IG9y
IGxlbihob3N0KSA+IDI1MyBvciAiLiIgbm90IGluIGhvc3Qgb3IgIjoiIGluIGhvc3Q6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A77yae3Jhd30i
KQogICAgbGFiZWxzID0gaG9zdC5zcGxpdCgiLiIpCiAgICBpZiBhbnkobm90IERPTUFJTl9MQUJF
TF9SRS5mdWxsbWF0Y2gobGFiZWwpIGZvciBsYWJlbCBpbiBsYWJlbHMpOgogICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcihmIuaXoOaViOeahOWfn+WQjeaIlue9keWdgO+8mntyYXd9IikKICAgIGlm
IGxhYmVsc1stMV0uaXNkaWdpdCgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuS7heaU
r+aMgeWfn+WQje+8jOS4jeaUr+aMgSBJUCDlnLDlnYDvvJp7cmF3fSIpCiAgICBpZiBob3N0IGlu
IE1VTFRJX1BBUlRfUFVCTElDX1NVRkZJWEVTOgogICAgICAgIHJldHVybiBob3N0CiAgICBpZiBs
ZW4obGFiZWxzKSA+PSAzIGFuZCAiLiIuam9pbihsYWJlbHNbLTI6XSkgaW4gTVVMVElfUEFSVF9Q
VUJMSUNfU1VGRklYRVM6CiAgICAgICAgcmV0dXJuICIuIi5qb2luKGxhYmVsc1stMzpdKQogICAg
cmV0dXJuICIuIi5qb2luKGxhYmVsc1stMjpdKQoKCmRlZiBwYXJzZV91c2VyX2RpcmVjdF9ydWxl
X2dyb3VwcyhyYXc6IG9iamVjdCkgLT4gbGlzdFtzdHJdOgogICAgaWYgaXNpbnN0YW5jZShyYXcs
IGxpc3QpOgogICAgICAgIGl0ZW1zID0gcmF3CiAgICBlbGlmIGlzaW5zdGFuY2UocmF3LCBzdHIp
OgogICAgICAgIHRyeToKICAgICAgICAgICAgcGFyc2VkID0ganNvbi5sb2FkcyhyYXcpCiAgICAg
ICAgZXhjZXB0IGpzb24uSlNPTkRlY29kZUVycm9yOgogICAgICAgICAgICByZXR1cm4gbGlzdChE
SVJFQ1RfUlVMRV9HUk9VUF9JRFMpCiAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocGFyc2VkLCBs
aXN0KToKICAgICAgICAgICAgcmV0dXJuIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAg
ICAgIGl0ZW1zID0gcGFyc2VkCiAgICBlbHNlOgogICAgICAgIHJldHVybiBsaXN0KERJUkVDVF9S
VUxFX0dST1VQX0lEUykKICAgIGFsbG93ZWQgPSB7aXRlbSBmb3IgaXRlbSBpbiBpdGVtcyBpZiBp
c2luc3RhbmNlKGl0ZW0sIHN0cikgYW5kIGl0ZW0gaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTfQog
ICAgcmV0dXJuIFtnaWQgZm9yIGdpZCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFMgaWYgZ2lkIGlu
IGFsbG93ZWRdCgoKZGVmIHZhbGlkYXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChncm91cHM6
IG9iamVjdCkgLT4gbGlzdFtzdHJdOgogICAgaWYgbm90IGlzaW5zdGFuY2UoZ3JvdXBzLCBsaXN0
KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImdyb3VwcyDlv4XpobvmmK/liIbnu4QgSUQg
5pWw57uE44CCIikKICAgIHNlZW46IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBpdGVtIGluIGdy
b3VwczoKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShpdGVtLCBzdHIpIG9yIGl0ZW0gbm90IGlu
IERJUkVDVF9SVUxFX0dST1VQX0lEUzoKICAgICAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi
5peg5pWI55qE55u06L+e6KeE5YiZ5YiG57uE77yae2l0ZW19IikKICAgICAgICBzZWVuLmFkZChp
dGVtKQogICAgcmV0dXJuIFtnaWQgZm9yIGdpZCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFMgaWYg
Z2lkIGluIHNlZW5dCgoKZGVmIGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24pIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgcm93ID0gY29ubi5leGVjdXRl
KAogICAgICAgICJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKERJUkVDVF9S
VUxFU19NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIHJhdzogZGljdFtzdHIsIG9iamVj
dF0gPSB7fQogICAgaWYgcm93IGlzIG5vdCBOb25lOgogICAgICAgIHRyeToKICAgICAgICAgICAg
cGFyc2VkID0ganNvbi5sb2Fkcyhyb3dbInZhbHVlIl0pCiAgICAgICAgICAgIGlmIGlzaW5zdGFu
Y2UocGFyc2VkLCBkaWN0KToKICAgICAgICAgICAgICAgIHJhdyA9IHBhcnNlZAogICAgICAgIGV4
Y2VwdCBqc29uLkpTT05EZWNvZGVFcnJvcjoKICAgICAgICAgICAgcmF3ID0ge30KICAgIHJhd19l
bmFibGVkID0gcmF3LmdldCgiZW5hYmxlZF9ncm91cHMiLCBERUZBVUxUX0dMT0JBTF9ESVJFQ1Rf
UlVMRVNbImVuYWJsZWRfZ3JvdXBzIl0pCiAgICBpZiBpc2luc3RhbmNlKHJhd19lbmFibGVkLCBs
aXN0KToKICAgICAgICBlbmFibGVkX3NldCA9IHtnIGZvciBnIGluIHJhd19lbmFibGVkIGlmIGlz
aW5zdGFuY2UoZywgc3RyKSBhbmQgZyBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFN9CiAgICAgICAg
ZW5hYmxlZF9ncm91cHMgPSBbZ2lkIGZvciBnaWQgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTIGlm
IGdpZCBpbiBlbmFibGVkX3NldF0KICAgIGVsc2U6CiAgICAgICAgZW5hYmxlZF9ncm91cHMgPSBb
ImN1c3RvbSJdCiAgICByYXdfZGlzYWJsZWQgPSByYXcuZ2V0KCJkaXNhYmxlZF9kb21haW5zIiwg
W10pCiAgICBkaXNhYmxlZF9kb21haW5zOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgaXNpbnN0YW5j
ZShyYXdfZGlzYWJsZWQsIGxpc3QpOgogICAgICAgIHNlZW5fZGlzYWJsZWQ6IHNldFtzdHJdID0g
c2V0KCkKICAgICAgICBmb3IgaXRlbSBpbiByYXdfZGlzYWJsZWQ6CiAgICAgICAgICAgIGlmIGlz
aW5zdGFuY2UoaXRlbSwgc3RyKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
ICAgICBkb20gPSBub3JtYWxpemVfZGlyZWN0X2RvbWFpbihpdGVtKQogICAgICAgICAgICAgICAg
ZXhjZXB0IE1hbmFnZXJFcnJvcjoKICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAg
ICAgICAgICAgaWYgZG9tIG5vdCBpbiBzZWVuX2Rpc2FibGVkOgogICAgICAgICAgICAgICAgICAg
IHNlZW5fZGlzYWJsZWQuYWRkKGRvbSkKICAgICAgICAgICAgICAgICAgICBkaXNhYmxlZF9kb21h
aW5zLmFwcGVuZChkb20pCiAgICAgICAgZGlzYWJsZWRfZG9tYWlucy5zb3J0KCkKICAgIHJhd19j
dXN0b20gPSByYXcuZ2V0KCJjdXN0b21fZW50cmllcyIsIFtdKQogICAgY3VzdG9tX2VudHJpZXM6
IGxpc3RbZGljdFtzdHIsIG9iamVjdF1dID0gW10KICAgIGlmIGlzaW5zdGFuY2UocmF3X2N1c3Rv
bSwgbGlzdCk6CiAgICAgICAgc2Vlbl9wYWlyczogc2V0W3R1cGxlW3N0ciwgc3RyXV0gPSBzZXQo
KQogICAgICAgIGZvciBlbnRyeSBpbiByYXdfY3VzdG9tOgogICAgICAgICAgICBpZiBub3QgaXNp
bnN0YW5jZShlbnRyeSwgZGljdCk6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAg
ICBncm91cCA9IGVudHJ5LmdldCgiZ3JvdXAiKQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5j
ZShncm91cCwgc3RyKSBvciBncm91cCBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAg
ICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgZG9t
YWluID0gbm9ybWFsaXplX2RpcmVjdF9kb21haW4oZW50cnkuZ2V0KCJkb21haW4iKSkKICAgICAg
ICAgICAgZXhjZXB0IE1hbmFnZXJFcnJvcjoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
ICAgICAgIHBhaXIgPSAoZ3JvdXAsIGRvbWFpbikKICAgICAgICAgICAgaWYgcGFpciBpbiBzZWVu
X3BhaXJzOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgc2Vlbl9wYWlycy5h
ZGQocGFpcikKICAgICAgICAgICAgbGFiZWwgPSBlbnRyeS5nZXQoImxhYmVsIiwgIiIpCiAgICAg
ICAgICAgIGxhYmVsX3N0ciA9IGxhYmVsLnN0cmlwKClbOk1BWF9OT1RFX0xFTkdUSF0gaWYgaXNp
bnN0YW5jZShsYWJlbCwgc3RyKSBlbHNlICIiCiAgICAgICAgICAgIGVuYWJsZWRfdmFsID0gZW50
cnkuZ2V0KCJlbmFibGVkIiwgVHJ1ZSkKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXMuYXBwZW5k
KHsKICAgICAgICAgICAgICAgICJncm91cCI6IGdyb3VwLAogICAgICAgICAgICAgICAgImRvbWFp
biI6IGRvbWFpbiwKICAgICAgICAgICAgICAgICJsYWJlbCI6IGxhYmVsX3N0ciwKICAgICAgICAg
ICAgICAgICJlbmFibGVkIjogYm9vbChlbmFibGVkX3ZhbCksCiAgICAgICAgICAgIH0pCiAgICBy
ZXR1cm4gewogICAgICAgICJlbmFibGVkX2dyb3VwcyI6IGVuYWJsZWRfZ3JvdXBzLAogICAgICAg
ICJkaXNhYmxlZF9kb21haW5zIjogZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAiY3VzdG9tX2Vu
dHJpZXMiOiBjdXN0b21fZW50cmllcywKICAgIH0KCgpESVJFQ1RfQ0hFQ0tfTUFYX0RPTUFJTlMg
PSAxNTAKCgpkZWYgX2lzX3B1YmxpY19pcChpcF9zdHI6IHN0cikgLT4gYm9vbDoKICAgIHRyeToK
ICAgICAgICBpcF9vYmogPSBpcGFkZHJlc3MuaXBfYWRkcmVzcyhpcF9zdHIpCiAgICBleGNlcHQg
VmFsdWVFcnJvcjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlmIGlzaW5zdGFuY2UoaXBfb2Jq
LCBpcGFkZHJlc3MuSVB2NkFkZHJlc3MpIGFuZCBpcF9vYmouaXB2NF9tYXBwZWQgaXMgbm90IE5v
bmU6CiAgICAgICAgaXBfb2JqID0gaXBfb2JqLmlwdjRfbWFwcGVkCiAgICByZXR1cm4gYm9vbCgK
ICAgICAgICBpcF9vYmouaXNfZ2xvYmFsCiAgICAgICAgYW5kIG5vdCAoCiAgICAgICAgICAgIGlw
X29iai5pc19wcml2YXRlCiAgICAgICAgICAgIG9yIGlwX29iai5pc19sb29wYmFjawogICAgICAg
ICAgICBvciBpcF9vYmouaXNfbGlua19sb2NhbAogICAgICAgICAgICBvciBpcF9vYmouaXNfbXVs
dGljYXN0CiAgICAgICAgICAgIG9yIGlwX29iai5pc19yZXNlcnZlZAogICAgICAgICAgICBvciBp
cF9vYmouaXNfdW5zcGVjaWZpZWQKICAgICAgICApCiAgICApCgoKZGVmIF9wcm9iZV9ob3N0X3Rj
cF90bHMoaG9zdDogc3RyLCB0aW1lb3V0OiBmbG9hdCA9IDIuNSkgLT4gdHVwbGVbYm9vbCwgaW50
IHwgTm9uZSwgc3RyXToKICAgIHRyeToKICAgICAgICBhZGRyX2luZm9zID0gc29ja2V0LmdldGFk
ZHJpbmZvKGhvc3QsIE5vbmUsIHByb3RvPXNvY2tldC5JUFBST1RPX1RDUCkKICAgIGV4Y2VwdCAo
c29ja2V0LmdhaWVycm9yLCBPU0Vycm9yKToKICAgICAgICByZXR1cm4gRmFsc2UsIE5vbmUsICJE
TlMg6Kej5p6Q5aSx6LSlIgoKICAgIHRhcmdldHM6IGxpc3RbdHVwbGVbaW50LCBzdHJdXSA9IFtd
CiAgICBzZWVuX2lwczogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIGZhbWlseSwgX3NvY2t0eXBl
LCBfcHJvdG8sIF9jYW5vbiwgc29ja2FkZHIgaW4gYWRkcl9pbmZvczoKICAgICAgICBpcF9zdHIg
PSBzb2NrYWRkclswXQogICAgICAgIGlmIGlwX3N0ciBpbiBzZWVuX2lwczoKICAgICAgICAgICAg
Y29udGludWUKICAgICAgICBzZWVuX2lwcy5hZGQoaXBfc3RyKQogICAgICAgIGlmIF9pc19wdWJs
aWNfaXAoaXBfc3RyKToKICAgICAgICAgICAgdGFyZ2V0cy5hcHBlbmQoKGZhbWlseSwgaXBfc3Ry
KSkKCiAgICBpZiBub3QgdGFyZ2V0czoKICAgICAgICByZXR1cm4gRmFsc2UsIE5vbmUsICLlt7Lm
i6bmiKrpnZ7lhaznvZEgSVAiCgogICAgc3NsX2N0eCA9IHNzbC5jcmVhdGVfZGVmYXVsdF9jb250
ZXh0KCkKICAgIGxhc3RfZXJyID0gIui/nuaOpei2heaXtuaIluiiq+aLkue7nSIKICAgIGZvciBw
b3J0LCB1c2VfdGxzIGluICgoNDQzLCBUcnVlKSwgKDgwLCBGYWxzZSkpOgogICAgICAgIGZvciBm
YW1pbHksIGlwX3N0ciBpbiB0YXJnZXRzWzoyXToKICAgICAgICAgICAgc29jazogc29ja2V0LnNv
Y2tldCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAgIHQwID0gdGltZS5tb25vdG9uaWMoKQogICAg
ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBzb2NrID0gc29ja2V0LnNvY2tldChmYW1pbHks
IHNvY2tldC5TT0NLX1NUUkVBTSkKICAgICAgICAgICAgICAgIHNvY2suc2V0dGltZW91dCh0aW1l
b3V0KQogICAgICAgICAgICAgICAgc29jay5jb25uZWN0KChpcF9zdHIsIHBvcnQpKQogICAgICAg
ICAgICAgICAgaWYgdXNlX3RsczoKICAgICAgICAgICAgICAgICAgICB3aXRoIHNzbF9jdHgud3Jh
cF9zb2NrZXQoc29jaywgc2VydmVyX2hvc3RuYW1lPWhvc3QpIGFzIHRsc19zb2NrOgogICAgICAg
ICAgICAgICAgICAgICAgICB0bHNfc29jay5nZXRwZWVyY2VydChiaW5hcnlfZm9ybT1UcnVlKQog
ICAgICAgICAgICAgICAgZWxhcHNlZF9tcyA9IG1heCgxLCBpbnQoKHRpbWUubW9ub3RvbmljKCkg
LSB0MCkgKiAxMDAwKSkKICAgICAgICAgICAgICAgIHJldHVybiBUcnVlLCBlbGFwc2VkX21zLCAi
IgogICAgICAgICAgICBleGNlcHQgc3NsLlNTTEVycm9yOgogICAgICAgICAgICAgICAgIyBUTFMg
cmVhY2hlZCB0aGUgcGVlciBzZXJ2ZXIgZXZlbiBpZiBjZXJ0IGRpZmZlcnMgb24gYXBleCBkb21h
aW4KICAgICAgICAgICAgICAgIGVsYXBzZWRfbXMgPSBtYXgoMSwgaW50KCh0aW1lLm1vbm90b25p
YygpIC0gdDApICogMTAwMCkpCiAgICAgICAgICAgICAgICByZXR1cm4gVHJ1ZSwgZWxhcHNlZF9t
cywgIiIKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBsYXN0X2Vy
ciA9ICLov57mjqXotoXml7bmiJbooqvmi5Lnu50iCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAg
ICAgICAgICAgICBpZiBzb2NrIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHRyeToK
ICAgICAgICAgICAgICAgICAgICAgICAgc29jay5jbG9zZSgpCiAgICAgICAgICAgICAgICAgICAg
ZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBG
YWxzZSwgTm9uZSwgbGFzdF9lcnIKCgpkZWYgY2hlY2tfZGlyZWN0X2RvbWFpbihkb21haW46IHN0
ciwgdGltZW91dDogZmxvYXQgPSAyLjUpIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgbm9ybWFs
aXplZCA9IG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGRvbWFpbikKICAgIGlmIG5vcm1hbGl6ZWQg
aW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAgICAgcmV0dXJuIHsKICAgICAgICAg
ICAgImRvbWFpbiI6IG5vcm1hbGl6ZWQsCiAgICAgICAgICAgICJvayI6IFRydWUsCiAgICAgICAg
ICAgICJsYXRlbmN5X21zIjogTm9uZSwKICAgICAgICAgICAgInN0YXR1cyI6ICJzdWZmaXgiLAog
ICAgICAgICAgICAibWVzc2FnZSI6ICLlhazlhbHlkI7nvIDop4TliJkiLAogICAgICAgIH0KICAg
IG9rLCBsYXRlbmN5X21zLCBlcnIgPSBfcHJvYmVfaG9zdF90Y3BfdGxzKG5vcm1hbGl6ZWQsIHRp
bWVvdXQ9dGltZW91dCkKICAgIGlmIG9rOgogICAgICAgIHJldHVybiB7CiAgICAgICAgICAgICJk
b21haW4iOiBub3JtYWxpemVkLAogICAgICAgICAgICAib2siOiBUcnVlLAogICAgICAgICAgICAi
bGF0ZW5jeV9tcyI6IGxhdGVuY3lfbXMsCiAgICAgICAgICAgICJzdGF0dXMiOiAib2siLAogICAg
ICAgICAgICAibWVzc2FnZSI6ICIiLAogICAgICAgIH0KICAgIGlmIG5vdCBub3JtYWxpemVkLnN0
YXJ0c3dpdGgoInd3dy4iKToKICAgICAgICBvazIsIGxhdGVuY3kyLCBlcnIyID0gX3Byb2JlX2hv
c3RfdGNwX3RscyhmInd3dy57bm9ybWFsaXplZH0iLCB0aW1lb3V0PXRpbWVvdXQpCiAgICAgICAg
aWYgb2syOgogICAgICAgICAgICByZXR1cm4gewogICAgICAgICAgICAgICAgImRvbWFpbiI6IG5v
cm1hbGl6ZWQsCiAgICAgICAgICAgICAgICAib2siOiBUcnVlLAogICAgICAgICAgICAgICAgImxh
dGVuY3lfbXMiOiBsYXRlbmN5MiwKICAgICAgICAgICAgICAgICJzdGF0dXMiOiAib2siLAogICAg
ICAgICAgICAgICAgIm1lc3NhZ2UiOiAiIiwKICAgICAgICAgICAgfQogICAgICAgIGVyciA9IGVy
cjIgb3IgZXJyCiAgICByZXR1cm4gewogICAgICAgICJkb21haW4iOiBub3JtYWxpemVkLAogICAg
ICAgICJvayI6IEZhbHNlLAogICAgICAgICJsYXRlbmN5X21zIjogTm9uZSwKICAgICAgICAic3Rh
dHVzIjogImZhaWwiLAogICAgICAgICJtZXNzYWdlIjogZXJyIG9yICLml6Dms5Xov57mjqUiLAog
ICAgfQoKCmRlZiBjaGVja19kaXJlY3RfZG9tYWlucyhkb21haW5zOiBsaXN0W3N0cl0sIHRpbWVv
dXQ6IGZsb2F0ID0gMi41KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHVuaXF1ZV9kb21haW5z
OiBsaXN0W3N0cl0gPSBbXQogICAgc2Vlbjogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIHJhdyBp
biBkb21haW5zOgogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhdywgc3RyKSBvciBub3QgcmF3
LnN0cmlwKCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICBk
ID0gbm9ybWFsaXplX2RpcmVjdF9kb21haW4ocmF3KQogICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJy
b3I6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaWYgZCBub3QgaW4gc2VlbjoKICAgICAg
ICAgICAgc2Vlbi5hZGQoZCkKICAgICAgICAgICAgdW5pcXVlX2RvbWFpbnMuYXBwZW5kKGQpCiAg
ICBpZiBub3QgdW5pcXVlX2RvbWFpbnM6CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4quWQiOazleWfn+WQjeOAgiIpCiAgICBpZiBsZW4odW5p
cXVlX2RvbWFpbnMpID4gRElSRUNUX0NIRUNLX01BWF9ET01BSU5TOgogICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDAsIGYi5Y2V5qyh5pyA5aSa5qOA5rWLIHtESVJFQ1RfQ0hFQ0tfTUFY
X0RPTUFJTlN9IOS4quWfn+WQjeOAgiIpCgogICAgcmVzdWx0c19tYXA6IGRpY3Rbc3RyLCBkaWN0
W3N0ciwgb2JqZWN0XV0gPSB7fQogICAgd29ya2VycyA9IG1pbigxMCwgbGVuKHVuaXF1ZV9kb21h
aW5zKSkKICAgIHdpdGggY29uY3VycmVudC5mdXR1cmVzLlRocmVhZFBvb2xFeGVjdXRvcihtYXhf
d29ya2Vycz13b3JrZXJzKSBhcyBwb29sOgogICAgICAgIGZ1dHVyZXMgPSB7cG9vbC5zdWJtaXQo
Y2hlY2tfZGlyZWN0X2RvbWFpbiwgZCwgdGltZW91dCk6IGQgZm9yIGQgaW4gdW5pcXVlX2RvbWFp
bnN9CiAgICAgICAgZm9yIGZ1dCBpbiBjb25jdXJyZW50LmZ1dHVyZXMuYXNfY29tcGxldGVkKGZ1
dHVyZXMpOgogICAgICAgICAgICBkID0gZnV0dXJlc1tmdXRdCiAgICAgICAgICAgIHRyeToKICAg
ICAgICAgICAgICAgIHJlc3VsdHNfbWFwW2RdID0gZnV0LnJlc3VsdCgpCiAgICAgICAgICAgIGV4
Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICByZXN1bHRzX21hcFtkXSA9IHsKICAgICAg
ICAgICAgICAgICAgICAiZG9tYWluIjogZCwKICAgICAgICAgICAgICAgICAgICAib2siOiBGYWxz
ZSwKICAgICAgICAgICAgICAgICAgICAibGF0ZW5jeV9tcyI6IE5vbmUsCiAgICAgICAgICAgICAg
ICAgICAgInN0YXR1cyI6ICJmYWlsIiwKICAgICAgICAgICAgICAgICAgICAibWVzc2FnZSI6ICLm
o4DmtYvlvILluLgiLAogICAgICAgICAgICAgICAgfQoKICAgIG9yZGVyZWQgPSBbcmVzdWx0c19t
YXBbZF0gZm9yIGQgaW4gdW5pcXVlX2RvbWFpbnNdCiAgICBva19jb3VudCA9IHN1bSgxIGZvciBp
dGVtIGluIG9yZGVyZWQgaWYgaXRlbVsib2siXSkKICAgIGZhaWxfY291bnQgPSBsZW4ob3JkZXJl
ZCkgLSBva19jb3VudAogICAgbGF0ZW5jaWVzID0gW2ludChpdGVtWyJsYXRlbmN5X21zIl0pIGZv
ciBpdGVtIGluIG9yZGVyZWQgaWYgaXNpbnN0YW5jZShpdGVtLmdldCgibGF0ZW5jeV9tcyIpLCBp
bnQpXQogICAgYXZnX2xhdGVuY3kgPSBpbnQocm91bmQoc3VtKGxhdGVuY2llcykgLyBsZW4obGF0
ZW5jaWVzKSkpIGlmIGxhdGVuY2llcyBlbHNlIE5vbmUKICAgIHJldHVybiB7CiAgICAgICAgInJl
c3VsdHMiOiBvcmRlcmVkLAogICAgICAgICJzdW1tYXJ5IjogewogICAgICAgICAgICAidG90YWwi
OiBsZW4ob3JkZXJlZCksCiAgICAgICAgICAgICJvayI6IG9rX2NvdW50LAogICAgICAgICAgICAi
ZmFpbCI6IGZhaWxfY291bnQsCiAgICAgICAgICAgICJhdmdfbGF0ZW5jeV9tcyI6IGF2Z19sYXRl
bmN5LAogICAgICAgIH0sCiAgICB9CgoKZGVmIGRpcmVjdF9ydWxlc19hcGlfcGF5bG9hZChjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgY2ZnID0gbG9h
ZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4pCiAgICByZXR1cm4gewogICAgICAgICJwcmVzZXRz
IjogY29weS5kZWVwY29weShESVJFQ1RfUlVMRV9QUkVTRVRTKSwKICAgICAgICAiZW5hYmxlZF9n
cm91cHMiOiBjZmdbImVuYWJsZWRfZ3JvdXBzIl0sCiAgICAgICAgImRpc2FibGVkX2RvbWFpbnMi
OiBjZmdbImRpc2FibGVkX2RvbWFpbnMiXSwKICAgICAgICAiY3VzdG9tX2VudHJpZXMiOiBjZmdb
ImN1c3RvbV9lbnRyaWVzIl0sCiAgICAgICAgImFsbF9ncm91cHMiOiBsaXN0KERJUkVDVF9SVUxF
X0dST1VQX0lEUyksCiAgICB9CgoKZGVmIHNhdmVfZGlyZWN0X3J1bGVzX2NvbmZpZygKICAgIGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgZGF0YTogZGljdFtzdHIsIG9iamVjdF0KKSAtPiBkaWN0
W3N0ciwgb2JqZWN0XToKICAgIGVuYWJsZWRfZ3JvdXBzID0gdmFsaWRhdGVfZGlyZWN0X3J1bGVf
Z3JvdXBzX2lucHV0KGRhdGEuZ2V0KCJlbmFibGVkX2dyb3VwcyIsIFtdKSkKICAgIHJhd19kaXNh
YmxlZCA9IGRhdGEuZ2V0KCJkaXNhYmxlZF9kb21haW5zIiwgW10pCiAgICBpZiBub3QgaXNpbnN0
YW5jZShyYXdfZGlzYWJsZWQsIGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiZGlz
YWJsZWRfZG9tYWlucyDlv4XpobvmmK/ln5/lkI3mlbDnu4TjgIIiKQogICAgZGlzYWJsZWRfc2V0
OiBzZXRbc3RyXSA9IHNldCgpCiAgICBmb3IgaXRlbSBpbiByYXdfZGlzYWJsZWQ6CiAgICAgICAg
ZGlzYWJsZWRfc2V0LmFkZChub3JtYWxpemVfZGlyZWN0X2RvbWFpbihpdGVtKSkKICAgIGRpc2Fi
bGVkX2RvbWFpbnMgPSBzb3J0ZWQoZGlzYWJsZWRfc2V0KQoKICAgIHJhd19jdXN0b20gPSBkYXRh
LmdldCgiY3VzdG9tX2VudHJpZXMiLCBbXSkKICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhd19jdXN0
b20sIGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiY3VzdG9tX2VudHJpZXMg5b+F
6aG75piv5p2h55uu5pWw57uE44CCIikKICAgIGN1c3RvbV9lbnRyaWVzOiBsaXN0W2RpY3Rbc3Ry
LCBvYmplY3RdXSA9IFtdCiAgICBzZWVuX3BhaXJzOiBzZXRbdHVwbGVbc3RyLCBzdHJdXSA9IHNl
dCgpCiAgICBmb3IgZW50cnkgaW4gcmF3X2N1c3RvbToKICAgICAgICBpZiBub3QgaXNpbnN0YW5j
ZShlbnRyeSwgZGljdCk6CiAgICAgICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiY3VzdG9tX2Vu
dHJpZXMg5Lit55qE5q+P5LiA6aG55b+F6aG75piv5a+56LGh44CCIikKICAgICAgICBncm91cCA9
IGVudHJ5LmdldCgiZ3JvdXAiKQogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGdyb3VwLCBzdHIp
IG9yIGdyb3VwIG5vdCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9JRFM6CiAgICAgICAgICAgIHJhaXNl
IE1hbmFnZXJFcnJvcihmIuaXoOaViOeahOebtOi/nuinhOWImeWIhue7hO+8mntncm91cH0iKQog
ICAgICAgIGRvbWFpbiA9IG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGVudHJ5LmdldCgiZG9tYWlu
IikpCiAgICAgICAgbGFiZWwgPSBwYXJzZV9ub3RlKGVudHJ5LmdldCgibGFiZWwiLCAiIikpCiAg
ICAgICAgZW5hYmxlZF92YWwgPSBlbnRyeS5nZXQoImVuYWJsZWQiLCBUcnVlKQogICAgICAgIGlm
IG5vdCBpc2luc3RhbmNlKGVuYWJsZWRfdmFsLCBib29sKToKICAgICAgICAgICAgcmFpc2UgTWFu
YWdlckVycm9yKCJjdXN0b21fZW50cmllc1tdLmVuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CC
IikKICAgICAgICBwYWlyID0gKGdyb3VwLCBkb21haW4pCiAgICAgICAgaWYgcGFpciBpbiBzZWVu
X3BhaXJzOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHNlZW5fcGFpcnMuYWRkKHBhaXIp
CiAgICAgICAgY3VzdG9tX2VudHJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgImdyb3VwIjogZ3Jv
dXAsCiAgICAgICAgICAgICJkb21haW4iOiBkb21haW4sCiAgICAgICAgICAgICJsYWJlbCI6IGxh
YmVsLAogICAgICAgICAgICAiZW5hYmxlZCI6IGVuYWJsZWRfdmFsLAogICAgICAgIH0pCiAgICBu
b3JtYWxpemVkID0gewogICAgICAgICJlbmFibGVkX2dyb3VwcyI6IGVuYWJsZWRfZ3JvdXBzLAog
ICAgICAgICJkaXNhYmxlZF9kb21haW5zIjogZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAiY3Vz
dG9tX2VudHJpZXMiOiBjdXN0b21fZW50cmllcywKICAgIH0KICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAg
Ik9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAg
ICAgICAgKAogICAgICAgICAgICBESVJFQ1RfUlVMRVNfTUVUQV9LRVksCiAgICAgICAgICAgIGpz
b24uZHVtcHMobm9ybWFsaXplZCwgZW5zdXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIs
ICI6IikpLAogICAgICAgICksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gZGly
ZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm4pCgoKZGVmIHVzZXJfZWZmZWN0aXZlX2RpcmVjdF9k
b21haW5zKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLAogICAgcm93OiBzcWxpdGUzLlJv
dywKICAgIGNmZzogZGljdFtzdHIsIG9iamVjdF0gfCBOb25lID0gTm9uZSwKKSAtPiBsaXN0W3N0
cl06CiAgICBjb25maWcgPSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubikgaWYgY2ZnIGlz
IE5vbmUgZWxzZSBjZmcKICAgIGdsb2JhbF9lbmFibGVkID0gc2V0KGNvbmZpZ1siZW5hYmxlZF9n
cm91cHMiXSkKICAgIHVzZXJfZ3JvdXBzX3JhdyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxl
X2dyb3VwcyJdCiAgICAgICAgaWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQog
ICAgICAgIGVsc2UgREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAg
ICB1c2VyX2VuYWJsZWQgPSBzZXQocGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHModXNlcl9n
cm91cHNfcmF3KSkKICAgIGFjdGl2ZV9ncm91cHMgPSBnbG9iYWxfZW5hYmxlZCAmIHVzZXJfZW5h
YmxlZAogICAgZGlzYWJsZWRfZG9tYWlucyA9IHNldChjb25maWdbImRpc2FibGVkX2RvbWFpbnMi
XSkKICAgIGRvbWFpbnM6IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBnaWQgaW4gYWN0aXZlX2dy
b3VwczoKICAgICAgICBwcmVzZXQgPSBESVJFQ1RfUlVMRV9QUkVTRVRTLmdldChnaWQpCiAgICAg
ICAgaWYgbm90IHByZXNldDoKICAgICAgICAgICAgY29udGludWUKICAgICAgICBmb3IgaXRlbSBp
biBwcmVzZXRbImRvbWFpbnMiXToKICAgICAgICAgICAgZG9tID0gaXRlbVsiZG9tYWluIl0KICAg
ICAgICAgICAgaWYgZG9tIG5vdCBpbiBkaXNhYmxlZF9kb21haW5zOgogICAgICAgICAgICAgICAg
ZG9tYWlucy5hZGQoZG9tKQogICAgZm9yIGVudHJ5IGluIGNvbmZpZ1siY3VzdG9tX2VudHJpZXMi
XToKICAgICAgICBpZiBlbnRyeVsiZW5hYmxlZCJdIGFuZCBlbnRyeVsiZ3JvdXAiXSBpbiBhY3Rp
dmVfZ3JvdXBzOgogICAgICAgICAgICBkb21haW5zLmFkZChlbnRyeVsiZG9tYWluIl0pCiAgICBy
ZXR1cm4gc29ydGVkKGRvbWFpbnMpCgoKZGVmIHJlbmRlcl91c2VyX2RpcmVjdF9ydWxlc195YW1s
KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgcm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAg
ZG9tYWlucyA9IHVzZXJfZWZmZWN0aXZlX2RpcmVjdF9kb21haW5zKGNvbm4sIHJvdykKICAgIGlm
IG5vdCBkb21haW5zOgogICAgICAgIHJldHVybiAicGF5bG9hZDogW11cbiIKICAgIHJldHVybiAi
cGF5bG9hZDpcbiIgKyAiXG4iLmpvaW4oZiIgIC0gRE9NQUlOLVNVRkZJWCx7ZH0iIGZvciBkIGlu
IGRvbWFpbnMpICsgIlxuIgoKCmRlZiByZW5kZXJfdXNlcl9uaWdodF9jbl9ydWxlc195YW1sKAog
ICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCByb3c6IHNxbGl0ZTMuUm93LCAqLCBub3c6IGR0
LmRhdGV0aW1lIHwgTm9uZSA9IE5vbmUKKSAtPiBzdHI6CiAgICBzdWJfbW9kZSA9IHJvd1sic3Vi
X21vZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5rZXlzKCkgZWxzZSAiY2FtcHVzIgogICAgaWYg
c3ViX21vZGUgPT0gImNhbXB1cyIgYW5kIGlzX25pZ2h0X2ZyZWVfYWN0aXZlX25vdyhjb25uLCBu
b3c9bm93KToKICAgICAgICByZXR1cm4gInBheWxvYWQ6XG4gIC0gR0VPU0lURSxjblxuICAtIEdF
T0lQLENOXG4iCiAgICByZXR1cm4gInBheWxvYWQ6IFtdXG4iCgoKZGVmIHJlbmRlcl91c2VyX2F1
dG9fcG9vbF9wcm94aWVzX3lhbWwoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJvdzog
c3FsaXRlMy5Sb3csICosIG5vdzogZHQuZGF0ZXRpbWUgfCBOb25lID0gTm9uZQopIC0+IHN0cjoK
ICAgIHByb3hpZXNfZmlsZSA9IFVTRVJTX0RJUiAvIHJvd1sidG9rZW4iXSAvICJwcm94aWVzIgog
ICAgaWYgcHJveGllc19maWxlLmlzX2ZpbGUoKToKICAgICAgICByYXdfbGluZXMgPSBbCiAgICAg
ICAgICAgIGxpbmUKICAgICAgICAgICAgZm9yIGxpbmUgaW4gcHJveGllc19maWxlLnJlYWRfdGV4
dChlbmNvZGluZz0idXRmLTgiKS5zcGxpdGxpbmVzKCkKICAgICAgICAgICAgaWYgbGluZS5sc3Ry
aXAoKS5zdGFydHN3aXRoKCItICIpCiAgICAgICAgXQogICAgZWxzZToKICAgICAgICByYXdfbGlu
ZXMgPSB1c2VyX3Byb3h5X2xpbmVzKHJvdywgYWxsX3VzZXJzKGNvbm4pKQogICAgaWYgbm90IHJh
d19saW5lczoKICAgICAgICByZXR1cm4gInByb3hpZXM6IFtdXG4iCiAgICBzdWJfbW9kZSA9IHJv
d1sic3ViX21vZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5rZXlzKCkgZWxzZSAiY2FtcHVzIgog
ICAgaWYgc3ViX21vZGUgPT0gImNhbXB1cyIgYW5kIGlzX25pZ2h0X2ZyZWVfYWN0aXZlX25vdyhj
b25uLCBub3c9bm93KToKICAgICAgICBjaG9zZW4gPSByYXdfbGluZXMKICAgIGVsc2U6CiAgICAg
ICAgdjZfbGluZXMgPSBbCiAgICAgICAgICAgIGxpbmUgZm9yIGxpbmUgaW4gcmF3X2xpbmVzIGlm
ICI6IiBpbiAoZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGluZSkgb3IgIiIpCiAgICAgICAgXQog
ICAgICAgIGNob3NlbiA9IHY2X2xpbmVzIGlmIHY2X2xpbmVzIGVsc2UgcmF3X2xpbmVzCiAgICBy
ZXR1cm4gInByb3hpZXM6XG4iICsgIlxuIi5qb2luKGNob3NlbikgKyAiXG4iCgoKZGVmIHNlcnZl
cl9tb250aGx5X3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgcm93
ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKFNF
UlZFUl9RVU9UQV9NRVRBX0tFWSwpKS5mZXRjaG9uZSgpCiAgICB0cnk6CiAgICAgICAgdmFsdWUg
PSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cgaXMgbm90IE5vbmUgZWxzZSBERUZBVUxUX1NFUlZF
Ul9NT05USExZX1FVT1RBCiAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAg
ICAgdmFsdWUgPSBERUZBVUxUX1NFUlZFUl9NT05USExZX1FVT1RBCiAgICBpZiB2YWx1ZSA8PSAw
IG9yIHZhbHVlID4gMiAqKiA2MyAtIDE6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX1NFUlZFUl9N
T05USExZX1FVT1RBCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEo
a2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQ
REFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAgIChTRVJWRVJfUVVPVEFfTUVU
QV9LRVksIHN0cih2YWx1ZSkpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIHZh
bHVlCgoKZGVmIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90YShjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24sIHF1b3RhX2J5dGVzOiBpbnQpIC0+IE5vbmU6CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
IklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPykgIgogICAgICAgICJPTiBD
T05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVkZWQudmFsdWUiLAogICAgICAg
IChTRVJWRVJfUVVPVEFfTUVUQV9LRVksIHN0cihxdW90YV9ieXRlcykpLAogICAgKQogICAgY29u
bi5jb21taXQoKQoKCmRlZiBzdWJzY3JpcHRpb25fdXNhZ2Uocm93OiBzcWxpdGUzLlJvdywgZXZl
cnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6IGludCkgLT4gZGljdFtzdHIs
IG9iamVjdF06CiAgICBpc19hZG1pbiA9IGJvb2wocm93WyJpc19hZG1pbiJdKQogICAgc2hhcmVk
ID0gaXNfYWRtaW4gb3Igcm93WyJxdW90YV9ieXRlcyJdID09IDAKICAgIGlmIGlzX2FkbWluOgog
ICAgICAgIHVwbG9hZCA9IHN1bShpdGVtWyJ1cGxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVy
eW9uZSkKICAgICAgICBkb3dubG9hZCA9IHN1bShpdGVtWyJkb3dubG9hZF9ieXRlcyJdIGZvciBp
dGVtIGluIGV2ZXJ5b25lKQogICAgICAgIHRvdGFsID0gc2VydmVyX3F1b3RhCiAgICBlbGlmIHJv
d1sicXVvdGFfYnl0ZXMiXSA9PSAwOgogICAgICAgIHVwbG9hZCA9IHJvd1sidXBsb2FkX2J5dGVz
Il0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgICAgIHRvdGFs
ID0gc2VydmVyX3F1b3RhCiAgICBlbHNlOgogICAgICAgIHVwbG9hZCA9IHJvd1sidXBsb2FkX2J5
dGVzIl0KICAgICAgICBkb3dubG9hZCA9IHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgICAgIHRv
dGFsID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICB1c2VkID0gdXBsb2FkICsgZG93bmxvYWQKICAg
IHJldHVybiB7CiAgICAgICAgInVwbG9hZF9ieXRlcyI6IHVwbG9hZCwKICAgICAgICAiZG93bmxv
YWRfYnl0ZXMiOiBkb3dubG9hZCwKICAgICAgICAidXNlZF9ieXRlcyI6IHVzZWQsCiAgICAgICAg
InRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInJlbWFpbmluZ19ieXRlcyI6IG1heCh0b3Rh
bCAtIHVzZWQsIDApLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IHNoYXJlZCwKICAgIH0K
CgpkZWYgc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcihyb3c6IHNxbGl0ZTMuUm93LCBldmVy
eW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50KSAtPiBzdHI6CiAgICB1
c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpCiAg
ICBoZWFkZXIgPSAoCiAgICAgICAgZiJ1cGxvYWQ9e3VzYWdlWyd1cGxvYWRfYnl0ZXMnXX07IGRv
d25sb2FkPXt1c2FnZVsnZG93bmxvYWRfYnl0ZXMnXX07ICIKICAgICAgICBmInRvdGFsPXt1c2Fn
ZVsndG90YWxfYnl0ZXMnXX0iCiAgICApCiAgICBleHBpcmVfdHMgPSBleHBpcmVzX2F0X3VuaXhf
dHMocm93WyJleHBpcmVzX2F0Il0pIGlmIG5vdCByb3dbImlzX2FkbWluIl0gZWxzZSBOb25lCiAg
ICBpZiBleHBpcmVfdHMgaXMgbm90IE5vbmU6CiAgICAgICAgaGVhZGVyICs9IGYiOyBleHBpcmU9
e2V4cGlyZV90c30iCiAgICByZXR1cm4gaGVhZGVyCgoKZGVmIHN1YnNjcmlwdGlvbl9jb250ZW50
X2Rpc3Bvc2l0aW9uKHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoKICAgICIiIlJldHVybiBSRkMg
NTk4NyBDb250ZW50LURpc3Bvc2l0aW9uIGZpbGVuYW1lIHNvIENsYXNoIGNsaWVudHMgc2hvdyBj
bGVhbiBtb2RlLXNwZWNpZmljIG5hbWVzLiIiIgogICAgc3ViX21vZGUgPSByb3dbInN1Yl9tb2Rl
Il0gaWYgInN1Yl9tb2RlIiBpbiByb3cua2V5cygpIGVsc2UgImNhbXB1cyIKICAgIGlmIHN1Yl9t
b2RlID09ICJub3JtYWwiOgogICAgICAgIGFzY2lpX25hbWUgPSAibm9ybWFsLXByb3h5IgogICAg
ICAgIHV0ZjhfbmFtZSA9ICLluLjop4Tku6PnkIYiCiAgICBlbHNlOgogICAgICAgIGFzY2lpX25h
bWUgPSAiY2FtcHVzLWZyZWUiCiAgICAgICAgdXRmOF9uYW1lID0gIuagoeWbreWFjea1gSIKICAg
IGVuY29kZWQgPSB1cmxsaWIucGFyc2UucXVvdGUodXRmOF9uYW1lLCBzYWZlPSIiKQogICAgcmV0
dXJuIGYnYXR0YWNobWVudDsgZmlsZW5hbWU9Inthc2NpaV9uYW1lfSI7IGZpbGVuYW1lKj1VVEYt
OFwnXCd7ZW5jb2RlZH0nCgoKZGVmIHVzYWdlX3N0YXR1cyhyb3c6IHNxbGl0ZTMuUm93LCAqLCBj
b21wYWN0OiBib29sID0gRmFsc2UpIC0+IHN0cjoKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRl
cyJdICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICBpZiBub3Qgcm93WyJlbmFibGVkIl06CiAg
ICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey5YGc55SoIOW3sueUqHtmbXRfZ2Io
dXNlZCl9IgogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0KICAgIGlmIHF1b3RhID09IDA6
CiAgICAgICAgcmV0dXJuIGYie3Jvd1sndXNlcm5hbWUnXX0g5bey55Soe2ZtdF9nYih1c2VkKX0g
5Y+v55So5LiN6ZmQ6YePIgogICAgcmVtYWluaW5nID0gbWF4KHF1b3RhIC0gdXNlZCwgMCkKICAg
IHByZWZpeCA9ICLimqDvuI/otoXpop0gIiBpZiB1c2VkID49IHF1b3RhIGVsc2UgIiIKICAgIGlm
IGNvbXBhY3Q6CiAgICAgICAgcmV0dXJuIGYie3ByZWZpeH17cm93Wyd1c2VybmFtZSddfSDlt7Ln
lKh7Zm10X2diKHVzZWQpfSDlj6/nlKh7Zm10X2diKHJlbWFpbmluZyl9IOmZkOminXtmbXRfZ2Io
cXVvdGEpfSIKICAgIHJldHVybiBmIntwcmVmaXh9e3Jvd1sndXNlcm5hbWUnXX0g5bey55Soe2Zt
dF9nYih1c2VkKX0g5Ymp5L2Ze2ZtdF9nYihyZW1haW5pbmcpfSDpmZDpop17Zm10X2diKHF1b3Rh
KX0iCgoKZGVmIGFjdGl2ZV91c2Vycyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGxpc3Rb
c3FsaXRlMy5Sb3ddOgogICAgcmV0dXJuIGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2Vy
cyBXSEVSRSBlbmFibGVkPTEgT1JERVIgQlkgaWQiKS5mZXRjaGFsbCgpCgoKZGVmIGFsbF91c2Vy
cyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGxpc3Rbc3FsaXRlMy5Sb3ddOgogICAgcmV0
dXJuIGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBPUkRFUiBCWSBpZCIpLmZldGNo
YWxsKCkKCgpkZWYgZmluZF9iYXNlX2h5Ml9jb25maWcoKSAtPiB0dXBsZVtQYXRoLCBkaWN0XToK
ICAgIHByZWZlcnJlZCA9IENPTkZfRElSIC8gIjEyX2h5c3RlcmlhMl9pbmJvdW5kcy5qc29uIgog
ICAgY2FuZGlkYXRlcyA9IFtwcmVmZXJyZWRdIGlmIHByZWZlcnJlZC5leGlzdHMoKSBlbHNlIFtd
CiAgICBjYW5kaWRhdGVzLmV4dGVuZCgKICAgICAgICBwIGZvciBwIGluIHNvcnRlZChDT05GX0RJ
Ui5nbG9iKCIqaHlzdGVyaWEyX2luYm91bmRzLmpzb24iKSkKICAgICAgICBpZiBwICE9IHByZWZl
cnJlZCBhbmQgbm90IHAubmFtZS5zdGFydHN3aXRoKCIzMF9zYnVzZXJfIikKICAgICkKICAgIGZv
ciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBkYXRhID0ganNv
bi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKSkKICAgICAgICAgICAgaW5i
b3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtdKVswXQogICAgICAgICAgICBpZiBpbmJvdW5k
LmdldCgidHlwZSIpID09ICJoeXN0ZXJpYTIiOgogICAgICAgICAgICAgICAgcmV0dXJuIHBhdGgs
IGluYm91bmQKICAgICAgICBleGNlcHQgKE9TRXJyb3IsIGpzb24uSlNPTkRlY29kZUVycm9yLCBJ
bmRleEVycm9yLCBUeXBlRXJyb3IpOgogICAgICAgICAgICBjb250aW51ZQogICAgcmFpc2UgTWFu
YWdlckVycm9yKCLmnKrmib7liLDln7rnoYAgSHlzdGVyaWEyIOWFpeermemFjee9ru+8jOivt+WF
iOeUqOS4u+iEmuacrOWuieijhSBIeXN0ZXJpYTLjgIIiKQoKCmRlZiBmaW5kX2Jhc2VfdHVpY19j
b25maWcoKSAtPiB0dXBsZVtQYXRoLCBkaWN0XSB8IE5vbmU6CiAgICBwcmVmZXJyZWQgPSBDT05G
X0RJUiAvICIxM190dWljX2luYm91bmRzLmpzb24iCiAgICBjYW5kaWRhdGVzID0gW3ByZWZlcnJl
ZF0gaWYgcHJlZmVycmVkLmV4aXN0cygpIGVsc2UgW10KICAgIGNhbmRpZGF0ZXMuZXh0ZW5kKAog
ICAgICAgIHAgZm9yIHAgaW4gc29ydGVkKENPTkZfRElSLmdsb2IoIip0dWljX2luYm91bmRzLmpz
b24iKSkKICAgICAgICBpZiBwICE9IHByZWZlcnJlZCBhbmQgbm90IHAubmFtZS5zdGFydHN3aXRo
KCIzMV9zYnVzZXJfIikKICAgICkKICAgIGZvciBwYXRoIGluIGNhbmRpZGF0ZXM6CiAgICAgICAg
dHJ5OgogICAgICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4dChlbmNvZGlu
Zz0idXRmLTgiKSkKICAgICAgICAgICAgaW5ib3VuZCA9IGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtd
KVswXQogICAgICAgICAgICBpZiBpbmJvdW5kLmdldCgidHlwZSIpID09ICJ0dWljIjoKICAgICAg
ICAgICAgICAgIHJldHVybiBwYXRoLCBpbmJvdW5kCiAgICAgICAgZXhjZXB0IChPU0Vycm9yLCBq
c29uLkpTT05EZWNvZGVFcnJvciwgSW5kZXhFcnJvciwgVHlwZUVycm9yKToKICAgICAgICAgICAg
Y29udGludWUKICAgIHJldHVybiBOb25lCgoKZGVmIGJhc2VfcHJveHlfbGluZXMoKSAtPiBsaXN0
W3N0cl06CiAgICBwYXRoID0gU1VCU0NSSUJFX0RJUiAvICJwcm94aWVzIgogICAgaWYgbm90IHBh
dGguZXhpc3RzKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLAgc3Vic2Ny
aWJlL3Byb3hpZXPvvIzor7flhYjlkK/nlKjorqLpmIXlubbnlJ/miJDoioLngrnkv6Hmga/jgIIi
KQogICAgcmVzdWx0ID0gWwogICAgICAgIGxpbmUgZm9yIGxpbmUgaW4gcGF0aC5yZWFkX3RleHQo
ZW5jb2Rpbmc9InV0Zi04Iikuc3BsaXRsaW5lcygpCiAgICAgICAgaWYgKCJ0eXBlOiBoeXN0ZXJp
YTIiIGluIGxpbmUgb3IgInR5cGU6IHR1aWMiIGluIGxpbmUpCiAgICAgICAgYW5kIGxpbmUubHN0
cmlwKCkuc3RhcnRzd2l0aCgiLSIpCiAgICBdCiAgICBpZiBub3QgYW55KCJ0eXBlOiBoeXN0ZXJp
YTIiIGluIGxpbmUgZm9yIGxpbmUgaW4gcmVzdWx0KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoIuWfuuehgOiuoumYheS4reayoeaciSBIeXN0ZXJpYTIg6IqC54K544CCIikKICAgIGlmIGZp
bmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lIGFuZCBub3QgYW55KCJ0eXBlOiB0dWlj
IiBpbiBsaW5lIGZvciBsaW5lIGluIHJlc3VsdCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KCLlt7Llronoo4UgVFVJQ++8jOS9huWfuuehgOiuoumYheS4reayoeaciSBUVUlDIOiKgueCueOA
giIpCgogICAgIyBDbGFzaCDkvJrpu5jorqTpgInkuK0gc2VsZWN0IOe7hOmHjOeahOesrOS4gOS4
quiKgueCueOAguaXoOiuuuWuieijheaXtue9keWNoeWcsOWdgOeahAogICAgIyDljp/lp4vpobrl
uo/lpoLkvZXvvIzpg73miorlj4zljY/orq7nmoQgSVB2NiDoioLngrnmlL7lnKggSVB2NCDoioLn
grnliY3pnaLvvJvlkIzkuIAKICAgICMg5Zyw5Z2A5peP5YaF5LuN5L+d5oyBIEh5c3RlcmlhMi9U
VUlDIOWSjOWQhOWcsOWdgOWOn+acieeahOeos+WumumhuuW6j+OAggogICAgZGVmIGlzX2lwdjZf
cHJveHkobGluZTogc3RyKSAtPiBib29sOgogICAgICAgIG1hdGNoID0gcmUuc2VhcmNoKHIiKD86
XnwsXHMqKXNlcnZlcjpccyooXCJbXlwiXSpcInwnW14nXSonfFteLH1cc10rKSIsIGxpbmUpCiAg
ICAgICAgaWYgbWF0Y2ggaXMgTm9uZToKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAg
c2VydmVyID0gbWF0Y2guZ3JvdXAoMSkuc3RyaXAoIlwiJ1tdIikKICAgICAgICByZXR1cm4gIjoi
IGluIHNlcnZlcgoKICAgIHJldHVybiAoCiAgICAgICAgW2xpbmUgZm9yIGxpbmUgaW4gcmVzdWx0
IGlmIGlzX2lwdjZfcHJveHkobGluZSldCiAgICAgICAgKyBbbGluZSBmb3IgbGluZSBpbiByZXN1
bHQgaWYgbm90IGlzX2lwdjZfcHJveHkobGluZSldCiAgICApCgoKZGVmIGJhc2VfaHkyX3Byb3h5
X2xpbmVzKCkgLT4gbGlzdFtzdHJdOgogICAgcmV0dXJuIFtsaW5lIGZvciBsaW5lIGluIGJhc2Vf
cHJveHlfbGluZXMoKSBpZiAidHlwZTogaHlzdGVyaWEyIiBpbiBsaW5lXQoKCmRlZiBzdWJzY3Jp
cHRpb25fYmFzZV91cmxfc3RhdGVfcGF0aCgpIC0+IFBhdGg6CiAgICAiIiJSZXR1cm4gdGhlIHJv
b3Qtb25seSBzdGF0ZSBmaWxlIHdyaXR0ZW4gYnkgdGhlIGluc3RhbGxlci4KCiAgICBTdHJpY3Qg
bXVsdGktdXNlciBpbnN0YWxsYXRpb25zIGludGVudGlvbmFsbHkgaGF2ZSBubyBwdWJsaWMgc3Vi
c2NyaXB0aW9uCiAgICBVUkwsIHNvIHRoZSBtYW5hZ2VyIG11c3Qgbm90IHRyeSB0byByZWNvbnN0
cnVjdCBpdHMgb3duIGFkZHJlc3MgZnJvbSBhbgogICAgZXh0ZXJuYWxseSByZWFjaGFibGUgc3Vi
c2NyaXB0aW9uIHBhdGguCiAgICAiIiIKICAgIHJldHVybiBVU0VSU19ESVIgLyAic3Vic2NyaXB0
aW9uLWJhc2UtdXJsIgoKCmRlZiBzdWJzY3JpcHRpb25fYmFzZV91cmwoKSAtPiBzdHI6CiAgICBz
dGF0ZV9wYXRoID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsX3N0YXRlX3BhdGgoKQogICAgaWYgc3Rh
dGVfcGF0aC5leGlzdHMoKToKICAgICAgICB2YWx1ZSA9IHN0YXRlX3BhdGgucmVhZF90ZXh0KGVu
Y29kaW5nPSJ1dGYtOCIsIGVycm9ycz0ic3RyaWN0Iikuc3RyaXAoKS5yc3RyaXAoIi8iKQogICAg
ICAgIGlmIHJlLmZ1bGxtYXRjaChyImh0dHBzPzovLyg/OlxbW15dL1xzXStcXXxbQS1aYS16MC05
Li1dKykoPzo6WzAtOV17MSw1fSk/IiwgdmFsdWUpOgogICAgICAgICAgICByZXR1cm4gdmFsdWUK
ICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLorqLpmIXmnI3liqHlmajlnLDlnYDnirbmgIHm
lofku7bml6DmlYjvvJp7c3RhdGVfcGF0aH0iKQoKICAgICMgQ29tcGF0aWJpbGl0eSB3aXRoIGlu
c3RhbGxhdGlvbnMgY3JlYXRlZCBiZWZvcmUgc3RyaWN0IG11bHRpLXVzZXIgbW9kZS4KICAgIHNv
dXJjZXMgPSBbV09SS19ESVIgLyAibGlzdCIsIFNVQlNDUklCRV9ESVIgLyAiY2xhc2gtY2FtcHVz
LWZyZWUiLCBTVUJTQ1JJQkVfRElSIC8gImNsYXNoIl0KICAgIHBhdHRlcm5zID0gWwogICAgICAg
IHJlLmNvbXBpbGUociIoaHR0cHM/Oi8vKD86XFtbXl1dK1xdfFteL1xzXSs/KSg/OjpcZCspPykv
W14vXHNdKy9jbGFzaC1jYW1wdXMtZnJlZSIpLAogICAgICAgIHJlLmNvbXBpbGUociJ1cmw6XHMq
KGh0dHBzPzovLyg/OlxbW15dXStcXXxbXi9cc10rPykoPzo6XGQrKT8pL1teL1xzXSsvcHJveGll
cyIpLAogICAgXQogICAgZm9yIHBhdGggaW4gc291cmNlczoKICAgICAgICBpZiBub3QgcGF0aC5l
eGlzdHMoKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICB0ZXh0ID0gQU5TSV9SRS5zdWIo
IiIsIHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIsIGVycm9ycz0iaWdub3JlIikpCiAg
ICAgICAgZm9yIHBhdHRlcm4gaW4gcGF0dGVybnM6CiAgICAgICAgICAgIG1hdGNoID0gcGF0dGVy
bi5zZWFyY2godGV4dCkKICAgICAgICAgICAgaWYgbWF0Y2g6CiAgICAgICAgICAgICAgICByZXR1
cm4gbWF0Y2guZ3JvdXAoMSkucnN0cmlwKCIvIikKICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5peg
5rOV5LuO546w5pyJ6K6i6ZiF5paH5Lu256Gu5a6a6K6i6ZiF5pyN5Yqh5Zmo5Zyw5Z2A44CC6K+3
5YWI6L+Q6KGM5Li76ISa5pys5p+l55yL6IqC54K55L+h5oGv44CCIikKCgpkZWYgYXRvbWljX3dy
aXRlKHBhdGg6IFBhdGgsIGNvbnRlbnQ6IHN0ciwgbW9kZTogaW50ID0gMG82MDApIC0+IE5vbmU6
CiAgICBwYXRoLnBhcmVudC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICB0
ZW1wID0gcGF0aC53aXRoX25hbWUoZiIue3BhdGgubmFtZX0ue29zLmdldHBpZCgpfS50bXAiKQog
ICAgdGVtcC53cml0ZV90ZXh0KGNvbnRlbnQsIGVuY29kaW5nPSJ1dGYtOCIpCiAgICBvcy5jaG1v
ZCh0ZW1wLCBtb2RlKQogICAgb3MucmVwbGFjZSh0ZW1wLCBwYXRoKQoKCmRlZiB5YW1sX3F1b3Rl
KHZhbHVlOiBzdHIpIC0+IHN0cjoKICAgIHJldHVybiBqc29uLmR1bXBzKHZhbHVlLCBlbnN1cmVf
YXNjaWk9RmFsc2UpCgoKZGVmIHR1aWNfdXVpZChyb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAg
ICAiIiJEZXJpdmUgYSBzdGFibGUgbm9uLXNlY3JldCBUVUlDIFVVSUQgZnJvbSB0aGUgcm90YXRh
YmxlIHVzZXIgcGFzc3dvcmQuIiIiCiAgICByZXR1cm4gc3RyKHV1aWQudXVpZDUodXVpZC5OQU1F
U1BBQ0VfVVJMLCBmInNiLXVzZXItdHVpYzp7cm93WydwYXNzd29yZCddfSIpKQoKCmRlZiBjdXN0
b21pemVfcHJveHlfbGluZShsaW5lOiBzdHIsIHJvdzogc3FsaXRlMy5Sb3csIG5hbWU6IHN0cikg
LT4gc3RyOgogICAgdXBkYXRlZCA9IHJlLnN1YihyJ25hbWU6XHMqIlteIl0qIicsIGYibmFtZTog
e3lhbWxfcXVvdGUobmFtZSl9IiwgbGluZSwgY291bnQ9MSkKICAgIGlmICJ0eXBlOiB0dWljIiBp
biBsaW5lOgogICAgICAgIGlmIG5vdCByb3dbInR1aWNfcG9ydCJdOgogICAgICAgICAgICByYWlz
ZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLcge3Jvd1sndXNlcm5hbWUnXX0g5bCa5pyq5YiG6YWNIFRV
SUMg56uv5Y+j44CCIikKICAgICAgICB1cGRhdGVkID0gcmUuc3ViKHIicG9ydDpccypbMC05XSsi
LCBmInBvcnQ6IHtyb3dbJ3R1aWNfcG9ydCddfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICAgICAg
dXBkYXRlZCA9IHJlLnN1YihyInV1aWQ6XHMqW14sfV0rIiwgZiJ1dWlkOiB7eWFtbF9xdW90ZSh0
dWljX3V1aWQocm93KSl9IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIGVsc2U6CiAgICAgICAgdXBk
YXRlZCA9IHJlLnN1YihyInBvcnQ6XHMqWzAtOV0rIiwgZiJwb3J0OiB7cm93Wydwb3J0J119Iiwg
dXBkYXRlZCwgY291bnQ9MSkKICAgICAgICBpZiBub3Qgcm93WyJpc19hZG1pbiJdOgogICAgICAg
ICAgICB1c2VyX3VwID0gaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBfbWJwcyIgaW4gcm93Lmtl
eXMoKSBlbHNlIDAKICAgICAgICAgICAgdXNlcl9kb3duID0gaW50KHJvd1siZG93bl9tYnBzIl0p
IGlmICJkb3duX21icHMiIGluIHJvdy5rZXlzKCkgZWxzZSAwCiAgICAgICAgICAgIGlmIHVzZXJf
dXAgPiAwOgogICAgICAgICAgICAgICAgdXBkYXRlZCwgdXBfbiA9IHJlLnN1Ym4oCiAgICAgICAg
ICAgICAgICAgICAgcid1cDpccyooPzoiW14iXSoifFwnW15cJ10qXCd8W14sfV0rKScsCiAgICAg
ICAgICAgICAgICAgICAgZid1cDogInt1c2VyX3VwfSBNYnBzIicsCiAgICAgICAgICAgICAgICAg
ICAgdXBkYXRlZCwKICAgICAgICAgICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICAgICAg
KQogICAgICAgICAgICAgICAgaWYgdXBfbiA9PSAwIGFuZCB1cGRhdGVkLnJzdHJpcCgpLmVuZHN3
aXRoKCJ9Iik6CiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyIlx9XHMqJCIs
IGYnLCB1cDogInt1c2VyX3VwfSBNYnBzIn19JywgdXBkYXRlZCwgY291bnQ9MSkKICAgICAgICAg
ICAgaWYgdXNlcl9kb3duID4gMDoKICAgICAgICAgICAgICAgIHVwZGF0ZWQsIGRvd25fbiA9IHJl
LnN1Ym4oCiAgICAgICAgICAgICAgICAgICAgcidkb3duOlxzKig/OiJbXiJdKiJ8XCdbXlwnXSpc
J3xbXix9XSspJywKICAgICAgICAgICAgICAgICAgICBmJ2Rvd246ICJ7dXNlcl9kb3dufSBNYnBz
IicsCiAgICAgICAgICAgICAgICAgICAgdXBkYXRlZCwKICAgICAgICAgICAgICAgICAgICBjb3Vu
dD0xLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgaWYgZG93bl9uID09IDAgYW5k
IHVwZGF0ZWQucnN0cmlwKCkuZW5kc3dpdGgoIn0iKToKICAgICAgICAgICAgICAgICAgICB1cGRh
dGVkID0gcmUuc3ViKHIiXH1ccyokIiwgZicsIGRvd246ICJ7dXNlcl9kb3dufSBNYnBzIn19Jywg
dXBkYXRlZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociJwYXNzd29yZDpccypbXix9
XSsiLCBmInBhc3N3b3JkOiB7eWFtbF9xdW90ZShyb3dbJ3Bhc3N3b3JkJ10pfSIsIHVwZGF0ZWQs
IGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIiLD9ccypwb3J0czpccypbXixdKyxccypo
b3AtaW50ZXJ2YWw6XHMqW14sXSsiLCAiIiwgdXBkYXRlZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQg
PSByZS5zdWIociIsXHMqcmVhbG0tb3B0czpccypcey4qXH0oPz1cfSkiLCAiIiwgdXBkYXRlZCwg
Y291bnQ9MSkKICAgIHJldHVybiB1cGRhdGVkCgoKZGVmIF9zeW50aGVzaXplX3Byb3h5X2xpbmVf
Zm9yX2lwKHRlbXBsYXRlX2xpbmU6IHN0ciwgaXBfc3RyOiBzdHIpIC0+IHN0cjoKICAgICIiIkNs
b25lIGEgYmFzZSBwcm94eSBsaW5lIGZvciBhbiBhc3NpZ25lZCBOSUMgSVAgdGhhdCBpc24ndCBs
aXN0ZWQgaW4gc3Vic2NyaWJlL3Byb3hpZXMuIiIiCiAgICB1cGRhdGVkID0gcmUuc3ViKAogICAg
ICAgIHIiKHNlcnZlcjpccyopKD86XCJbXlwiXSpcInwnW14nXSonfFteLH1cc10rKSIsCiAgICAg
ICAgbGFtYmRhIG06IGYie20uZ3JvdXAoMSl9e2lwX3N0cn0iLAogICAgICAgIHRlbXBsYXRlX2xp
bmUsCiAgICAgICAgY291bnQ9MSwKICAgICkKICAgIG5hbWVfbWF0Y2ggPSByZS5zZWFyY2gocidu
YW1lOlxzKiIoW14iXSopIicsIHVwZGF0ZWQpCiAgICBpZiBuYW1lX21hdGNoOgogICAgICAgIG9s
ZF9uYW1lID0gbmFtZV9tYXRjaC5ncm91cCgxKQogICAgICAgIGlmIHJlLnNlYXJjaChyIlxbW15c
XV0rXF0iLCBvbGRfbmFtZSk6CiAgICAgICAgICAgIG5ld19uYW1lID0gcmUuc3ViKHIiXFtbXlxd
XStcXSIsIGYiW3tpcF9zdHJ9XSIsIG9sZF9uYW1lLCBjb3VudD0xKQogICAgICAgIGVsc2U6CiAg
ICAgICAgICAgIG5ld19uYW1lID0gZiJ7b2xkX25hbWV9IFt7aXBfc3RyfV0iCiAgICAgICAgdXBk
YXRlZCA9IHJlLnN1YihyJ25hbWU6XHMqIlteIl0qIicsIGYibmFtZToge3lhbWxfcXVvdGUobmV3
X25hbWUpfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICByZXR1cm4gdXBkYXRlZAoKCmRlZiB1c2Vy
X3Byb3h5X2xpbmVzKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93
XSkgLT4gbGlzdFtzdHJdOgogICAgYmFzZV9saW5lcyA9IGJhc2VfcHJveHlfbGluZXMoKQogICAg
YXNzaWduZWRfcmF3ID0gIltdIiBpZiByb3dbImlzX2FkbWluIl0gZWxzZSAocm93WyJhc3NpZ25l
ZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cua2V5cygpIGVsc2UgIltdIikKICAgIGFz
c2lnbmVkX2xpc3QgPSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lwcyhhc3NpZ25lZF9yYXcpCiAgICBp
ZiBhc3NpZ25lZF9saXN0OgogICAgICAgIGFzc2lnbmVkX3NldCA9IHNldChhc3NpZ25lZF9saXN0
KQogICAgICAgIGZpbHRlcmVkID0gW2xpbmUgZm9yIGxpbmUgaW4gYmFzZV9saW5lcyBpZiBleHRy
YWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBpbiBhc3NpZ25lZF9zZXRdCiAgICAgICAgY292ZXJl
ZF9pcHMgPSB7CiAgICAgICAgICAgIGlwIGZvciBsaW5lIGluIGZpbHRlcmVkIGZvciBpcCBpbiAo
ZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGluZSksKSBpZiBpcCBpcyBub3QgTm9uZQogICAgICAg
IH0KICAgICAgICBtaXNzaW5nX2lwcyA9IFtpcCBmb3IgaXAgaW4gYXNzaWduZWRfbGlzdCBpZiBp
cCBub3QgaW4gY292ZXJlZF9pcHNdCiAgICAgICAgaWYgbWlzc2luZ19pcHM6CiAgICAgICAgICAg
IGh5Ml90cGwgPSBuZXh0KChsaW5lIGZvciBsaW5lIGluIGJhc2VfbGluZXMgaWYgInR5cGU6IGh5
c3RlcmlhMiIgaW4gbGluZSksIE5vbmUpCiAgICAgICAgICAgIHR1aWNfdHBsID0gbmV4dCgobGlu
ZSBmb3IgbGluZSBpbiBiYXNlX2xpbmVzIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lKSwgTm9uZSkK
ICAgICAgICAgICAgZm9yIGlwX3N0ciBpbiBtaXNzaW5nX2lwczoKICAgICAgICAgICAgICAgIGlm
IGh5Ml90cGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgZmlsdGVyZWQuYXBwZW5k
KF9zeW50aGVzaXplX3Byb3h5X2xpbmVfZm9yX2lwKGh5Ml90cGwsIGlwX3N0cikpCiAgICAgICAg
ICAgICAgICBpZiB0dWljX3RwbCBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBmaWx0
ZXJlZC5hcHBlbmQoX3N5bnRoZXNpemVfcHJveHlfbGluZV9mb3JfaXAodHVpY190cGwsIGlwX3N0
cikpCiAgICAgICAgaWYgZmlsdGVyZWQ6CiAgICAgICAgICAgIHY2X2xpbmVzID0gWwogICAgICAg
ICAgICAgICAgbGluZSBmb3IgbGluZSBpbiBmaWx0ZXJlZAogICAgICAgICAgICAgICAgaWYgKGV4
dHJhY3RfcHJveHlfc2VydmVyX2lwKGxpbmUpIG9yICIiKS5maW5kKCI6IikgIT0gLTEKICAgICAg
ICAgICAgXQogICAgICAgICAgICB2NF9saW5lcyA9IFsKICAgICAgICAgICAgICAgIGxpbmUgZm9y
IGxpbmUgaW4gZmlsdGVyZWQKICAgICAgICAgICAgICAgIGlmIChleHRyYWN0X3Byb3h5X3NlcnZl
cl9pcChsaW5lKSBvciAiIikuZmluZCgiOiIpID09IC0xCiAgICAgICAgICAgIF0KICAgICAgICAg
ICAgYmFzZV9saW5lcyA9IHY2X2xpbmVzICsgdjRfbGluZXMKICAgIHJlc3VsdCA9IFtdCiAgICBm
b3IgaW5kZXgsIGxpbmUgaW4gZW51bWVyYXRlKGJhc2VfbGluZXMsIDEpOgogICAgICAgIG1hdGNo
ID0gcmUuc2VhcmNoKHInbmFtZTpccyoiKFteIl0qKSInLCBsaW5lKQogICAgICAgIHByb3RvY29s
ID0gIlRVSUMiIGlmICJ0eXBlOiB0dWljIiBpbiBsaW5lIGVsc2UgIkh5c3RlcmlhMiIKICAgICAg
ICBvcmlnaW5hbF9uYW1lID0gbWF0Y2guZ3JvdXAoMSkgaWYgbWF0Y2ggZWxzZSBmIntwcm90b2Nv
bH0gI3tpbmRleH0iCiAgICAgICAgIyDnnJ/lrp7oioLngrnlj6rkv53nlZnmraPluLjlkI3np7Dj
gILmtYHph4/kv6Hmga/ljZXni6zmlL7lhaXkuIDkuKrkuI3lj4LkuI7mtYvpgJ/miJbliIbmtYHn
moTku6PnkIbnu4TjgIIKICAgICAgICByZXN1bHQuYXBwZW5kKGN1c3RvbWl6ZV9wcm94eV9saW5l
KGxpbmUsIHJvdywgb3JpZ2luYWxfbmFtZSkpCiAgICByZXR1cm4gcmVzdWx0CgoKZGVmIHVzYWdl
X3Byb3h5X25hbWUocm93OiBzcWxpdGUzLlJvdywgc2VydmVyX3F1b3RhOiBpbnQsIHNlcnZlcl9y
ZW1haW5pbmc6IGludCkgLT4gc3RyOgogICAgIiIiUmV0dXJuIG9uZSBkaXNwbGF5LW9ubHkgcHJv
eHkgbmFtZSBmb3Igb25lIHZpc2libGUgdXNlcidzIHVzYWdlLiIiIgogICAgcm9sZSA9ICLnrqHn
kIblkZgiIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlICLnlKjmiLciCiAgICBpZiByb3dbInF1b3Rh
X2J5dGVzIl0gPT0gMDoKICAgICAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1si
ZG93bmxvYWRfYnl0ZXMiXQogICAgICAgIHN0YXRlID0gIuW3suWBnOeUqCAiIGlmIG5vdCByb3db
ImVuYWJsZWQiXSBlbHNlICIiCiAgICAgICAgcmV0dXJuICgKICAgICAgICAgICAgZiLwn5OKIHty
b2xlfSB7cm93Wyd1c2VybmFtZSddfSB7c3RhdGV95bey55Soe2ZtdF90cmFmZmljKHVzZWQpfSAi
CiAgICAgICAgICAgIGYi5YWx5Lqr5Y+v55Soe2ZtdF90cmFmZmljKHNlcnZlcl9yZW1haW5pbmcp
fSDmnIjkuIrpmZB7Zm10X3RyYWZmaWMoc2VydmVyX3F1b3RhKX0iCiAgICAgICAgKQogICAgcmV0
dXJuIGYi8J+TiiB7cm9sZX0ge3VzYWdlX3N0YXR1cyhyb3csIGNvbXBhY3Q9VHJ1ZSl9IgoKCmRl
ZiBzdWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9uYW1lKAogICAgcm93OiBzcWxpdGUzLlJvdywg
ZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6IGludAopIC0+IHN0cjoK
ICAgIHNlcnZlcl91c2VkID0gc3VtKGl0ZW1bInVwbG9hZF9ieXRlcyJdICsgaXRlbVsiZG93bmxv
YWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgIHNlcnZlcl9yZW1haW5pbmcgPSBt
YXgoc2VydmVyX3F1b3RhIC0gc2VydmVyX3VzZWQsIDApCiAgICBpZiByb3dbImlzX2FkbWluIl06
CiAgICAgICAgcmV0dXJuICgKICAgICAgICAgICAgZiLwn5OKIOaciOa1gemHj+aAu+iuoSDlt7Ln
lKh7Zm10X3RyYWZmaWMoc2VydmVyX3VzZWQpfSAiCiAgICAgICAgICAgIGYi5Y+v55Soe2ZtdF90
cmFmZmljKHNlcnZlcl9yZW1haW5pbmcpfSDkuIrpmZB7Zm10X3RyYWZmaWMoc2VydmVyX3F1b3Rh
KX0iCiAgICAgICAgKQogICAgcmV0dXJuIHVzYWdlX3Byb3h5X25hbWUocm93LCBzZXJ2ZXJfcXVv
dGEsIHNlcnZlcl9yZW1haW5pbmcpCgoKZGVmIGFkZF91c2FnZV9wcm94eV9ncm91cCgKICAgIGNv
bmZpZzogc3RyLCByb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10s
IHNlcnZlcl9xdW90YTogaW50CikgLT4gc3RyOgogICAgIiIiSW5zZXJ0IG9uZSBmaXhlZCB1c2Fn
ZSBncm91cCBiYWNrZWQgb25seSBieSBsb2NhbCBkaXJlY3QgZGlzcGxheSBpdGVtcy4iIiIKICAg
IHNlcnZlcl91c2VkID0gc3VtKGl0ZW1bInVwbG9hZF9ieXRlcyJdICsgaXRlbVsiZG93bmxvYWRf
Ynl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgIHNlcnZlcl9yZW1haW5pbmcgPSBtYXgo
c2VydmVyX3F1b3RhIC0gc2VydmVyX3VzZWQsIDApCiAgICBpZiByb3dbImlzX2FkbWluIl06CiAg
ICAgICAgbmFtZXMgPSBbc3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJveHlfbmFtZShyb3csIGV2ZXJ5
b25lLCBzZXJ2ZXJfcXVvdGEpXQogICAgICAgIG5hbWVzLmV4dGVuZCgKICAgICAgICAgICAgdXNh
Z2VfcHJveHlfbmFtZShpdGVtLCBzZXJ2ZXJfcXVvdGEsIHNlcnZlcl9yZW1haW5pbmcpCiAgICAg
ICAgICAgIGZvciBpdGVtIGluIGV2ZXJ5b25lCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBu
YW1lcyA9IFt1c2FnZV9wcm94eV9uYW1lKHJvdywgc2VydmVyX3F1b3RhLCBzZXJ2ZXJfcmVtYWlu
aW5nKV0KICAgIGRpc3BsYXlfcHJveGllcyA9ICIiLmpvaW4oCiAgICAgICAgZiIgIC0gbmFtZTog
e3lhbWxfcXVvdGUobmFtZSl9XG4iCiAgICAgICAgIiAgICB0eXBlOiBkaXJlY3RcbiIKICAgICAg
ICAiICAgIHVkcDogdHJ1ZVxuIgogICAgICAgIGZvciBuYW1lIGluIG5hbWVzCiAgICApCiAgICBn
cm91cCA9ICgKICAgICAgICBmIiAgLSBuYW1lOiB7eWFtbF9xdW90ZSgn8J+TiiDmlbTkvZPmtYHp
h4/mo4DmtYsnKX1cbiIKICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICIgICAg
cHJveGllczpcbiIKICAgICAgICArICIiLmpvaW4oZiIgICAgICAtIHt5YW1sX3F1b3RlKG5hbWUp
fVxuIiBmb3IgbmFtZSBpbiBuYW1lcykKICAgICkKICAgIHVwZGF0ZWQsIHByb3hpZXNfY291bnQg
PSByZS5zdWJuKAogICAgICAgIHIiKD9tKV5wcm94aWVzOlsgXHRdKiQiLCBmInByb3hpZXM6XG57
ZGlzcGxheV9wcm94aWVzfSIsIGNvbmZpZywgY291bnQ9MQogICAgKQogICAgaWYgcHJveGllc19j
b3VudCAhPSAxOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5p2/57y65bCR
IHByb3hpZXPvvIzml6Dms5XliqDlhaXmtYHph4/kv6Hmga/lsZXnpLrpobnjgIIiKQogICAgdXBk
YXRlZCwgZ3JvdXBzX2NvdW50ID0gcmUuc3VibigKICAgICAgICByIig/bSlecHJveHktZ3JvdXBz
OlsgXHRdKiQiLCBmInByb3h5LWdyb3Vwczpcbntncm91cH0iLCB1cGRhdGVkLCBjb3VudD0xCiAg
ICApCiAgICBpZiBncm91cHNfY291bnQgIT0gMToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
IuiuoumYheaooeadv+e8uuWwkSBwcm94eS1ncm91cHPvvIzml6Dms5XliqDlhaXmtYHph4/kv6Hm
ga/ku6PnkIbnu4TjgIIiKQogICAgcmV0dXJuIHVwZGF0ZWQKCgpkZWYgYXBwbHlfY2FtcHVzX21v
ZGUoCiAgICBjb25maWc6IHN0ciwKICAgIHByb3ZpZGVyX3VybDogc3RyIHwgTm9uZSA9IE5vbmUs
CiAgICBkaXJlY3RfcnVsZXNfdXJsOiBzdHIgfCBOb25lID0gTm9uZSwKKSAtPiBzdHI6CiAgICAi
IiJJZGVtcG90ZW50bHkgY29uZmlndXJlIGNhbXB1cyBtb2RlOiBRUS9XZUNoYXQgc3BsaXQsIGR5
bmFtaWMgYXV0by1wb29sICYgbmlnaHQtZnJlZSBkaXJlY3QgcnVsZXMuIiIiCiAgICBpZiBub3Qg
cHJvdmlkZXJfdXJsOgogICAgICAgIHVybF9tYXRjaCA9IHJlLnNlYXJjaChyIig/bSleXHMqdXJs
OlxzKihcUysvdXNlci9bYS1mMC05XXs2NH0vcHJveGllcykoPzpcP1xTKyk/XHMqJCIsIGNvbmZp
ZykKICAgICAgICBpZiB1cmxfbWF0Y2g6CiAgICAgICAgICAgIHByb3ZpZGVyX3VybCA9IHVybF9t
YXRjaC5ncm91cCgxKQogICAgaWYgbm90IGRpcmVjdF9ydWxlc191cmwgYW5kIHByb3ZpZGVyX3Vy
bCBhbmQgcHJvdmlkZXJfdXJsLmVuZHN3aXRoKCIvcHJveGllcyIpOgogICAgICAgIGRpcmVjdF9y
dWxlc191cmwgPSBwcm92aWRlcl91cmxbOi1sZW4oIi9wcm94aWVzIildICsgIi9kaXJlY3QtcnVs
ZXMiCgogICAgaWYgcHJvdmlkZXJfdXJsOgogICAgICAgIGF1dG9fcG9vbF91cmwgPSBmIntwcm92
aWRlcl91cmx9P3Bvb2w9YXV0byIKCiAgICAgICAgZGVmIF9yZXdyaXRlX3Y2X3Byb3ZpZGVyKG1h
dGNoOiByZS5NYXRjaCkgLT4gc3RyOgogICAgICAgICAgICBoZWFkZXIgPSBtYXRjaC5ncm91cCgx
KQogICAgICAgICAgICBib2R5ID0gbWF0Y2guZ3JvdXAoMikKICAgICAgICAgICAgYm9keSA9IHJl
LnN1YigKICAgICAgICAgICAgICAgIHIiKD9tKV4oWyBcdF17NH11cmw6WyBcdF0qKVxTK1sgXHRd
KiQiLAogICAgICAgICAgICAgICAgbGFtYmRhIG06IGYie20uZ3JvdXAoMSl9e2F1dG9fcG9vbF91
cmx9IiwKICAgICAgICAgICAgICAgIGJvZHksCiAgICAgICAgICAgICkKICAgICAgICAgICAgYm9k
eSA9IHJlLnN1YihyIig/bSleKFsgXHRdezR9aW50ZXJ2YWw6KVsgXHRdKlxkK1sgXHRdKiQiLCBy
IlwxIDYwIiwgYm9keSkKICAgICAgICAgICAgYm9keSA9IHJlLnN1YihyIig/bSleWyBcdF17NH0j
W15cbl0q6L+H5ruk5Y+R55Sf5Zyo5Yqg5ZCO57yA5LmL5YmNW15cbl0qXG4iLCAiIiwgYm9keSkK
ICAgICAgICAgICAgYm9keSA9IHJlLnN1YihyIig/bSleWyBcdF17NH1maWx0ZXI6WyBcdF0qW15c
bl0qXG4iLCAiIiwgYm9keSkKICAgICAgICAgICAgYm9keSA9IHJlLnN1YigKICAgICAgICAgICAg
ICAgIHInKD9tKV4oWyBcdF17Nn1hZGRpdGlvbmFsLXN1ZmZpeDpbIFx0XSopIiBcfHY2IlsgXHRd
KiQnLAogICAgICAgICAgICAgICAgcidcMSIgfGF1dG8iJywKICAgICAgICAgICAgICAgIGJvZHks
CiAgICAgICAgICAgICkKICAgICAgICAgICAgcmV0dXJuIGhlYWRlciArIGJvZHkKCiAgICAgICAg
Y29uZmlnID0gcmUuc3ViKAogICAgICAgICAgICByIig/bSleKFsgXHRdezJ95LuFSVB2NuiKgueC
uTpbIFx0XSpcbikoKD86WyBcdF17NCx9W15cbl0qXG4pKikiLAogICAgICAgICAgICBfcmV3cml0
ZV92Nl9wcm92aWRlciwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAog
ICAgICAgICkKCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdezJ9bmln
aHQtY24tZGlyZWN0OlsgXHRdKlxuKD86WyBcdF17NCx9W15cbl0qXG4pKiIsCiAgICAgICAgIiIs
CiAgICAgICAgY29uZmlnLAogICAgKQogICAgaWYgZGlyZWN0X3J1bGVzX3VybDoKICAgICAgICBu
aWdodF9wcm92aWRlcl9ibG9jayA9ICgKICAgICAgICAgICAgIiAgbmlnaHQtY24tZGlyZWN0Olxu
IgogICAgICAgICAgICAiICAgIHR5cGU6IGh0dHBcbiIKICAgICAgICAgICAgIiAgICBiZWhhdmlv
cjogY2xhc3NpY2FsXG4iCiAgICAgICAgICAgICIgICAgZm9ybWF0OiB5YW1sXG4iCiAgICAgICAg
ICAgIGYiICAgIHVybDoge3lhbWxfcXVvdGUoZGlyZWN0X3J1bGVzX3VybCArICc/bW9kZT1uaWdo
dC1jbicpfVxuIgogICAgICAgICAgICAiICAgIHBhdGg6IC4vcnVsZXNldC9uaWdodC1jbi1kaXJl
Y3QueWFtbFxuIgogICAgICAgICAgICAiICAgIGludGVydmFsOiA2MFxuIgogICAgICAgICkKICAg
ICAgICBpZiByZS5zZWFyY2gociIoP20pXnJ1bGUtcHJvdmlkZXJzOlsgXHRdKiQiLCBjb25maWcp
OgogICAgICAgICAgICBkZWYgX2FwcGVuZF9uaWdodF9wcm92aWRlcihtYXRjaDogcmUuTWF0Y2gp
IC0+IHN0cjoKICAgICAgICAgICAgICAgIHNlY3Rpb24gPSBtYXRjaC5ncm91cCgxKQogICAgICAg
ICAgICAgICAgc3RyaXBwZWQgPSBzZWN0aW9uLnJzdHJpcCgiXG4iKQogICAgICAgICAgICAgICAg
dHJhaWxpbmdfbmV3bGluZXMgPSBzZWN0aW9uW2xlbihzdHJpcHBlZCk6XSBvciAiXG4iCiAgICAg
ICAgICAgICAgICByZXR1cm4gZiJ7c3RyaXBwZWR9XG57bmlnaHRfcHJvdmlkZXJfYmxvY2sucnN0
cmlwKCl9e3RyYWlsaW5nX25ld2xpbmVzfSIKCiAgICAgICAgICAgIGNvbmZpZywgY291bnQgPSBy
ZS5zdWJuKAogICAgICAgICAgICAgICAgciIoP21zKShecnVsZS1wcm92aWRlcnM6WyBcdF0qXG4u
Kj8pKD89XltBLVphLXowLTlfLV0rOlsgXHRdKig/OlxufCQpKSIsCiAgICAgICAgICAgICAgICBf
YXBwZW5kX25pZ2h0X3Byb3ZpZGVyLAogICAgICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAg
ICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQogICAgICAgICAgICBpZiBjb3VudCA9PSAwOgog
ICAgICAgICAgICAgICAgY29uZmlnID0gY29uZmlnLnJzdHJpcCgiXG4iKSArICJcbiIgKyBuaWdo
dF9wcm92aWRlcl9ibG9jawogICAgICAgIGVsc2U6CiAgICAgICAgICAgIGNvbmZpZywgXyA9IHJl
LnN1Ym4oCiAgICAgICAgICAgICAgICByIig/bSlecHJveGllczpbIFx0XSokIiwKICAgICAgICAg
ICAgICAgIGYicnVsZS1wcm92aWRlcnM6XG57bmlnaHRfcHJvdmlkZXJfYmxvY2t9cHJveGllczoi
LAogICAgICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAg
ICAgICAgKQoKICAgIGRlZiBfZW5zdXJlX2F1dG9fc2VsZWN0X2VhZ2VyKG1hdGNoOiByZS5NYXRj
aCkgLT4gc3RyOgogICAgICAgIGJsb2NrID0gbWF0Y2guZ3JvdXAoMCkKICAgICAgICBpZiByZS5z
ZWFyY2gociIoP20pXlsgXHRdezR9bGF6eTpbIFx0XSoiLCBibG9jayk6CiAgICAgICAgICAgIHJl
dHVybiBibG9jawogICAgICAgIGlmIHJlLnNlYXJjaChyIig/bSleWyBcdF17NH11c2U6WyBcdF0q
IiwgYmxvY2spOgogICAgICAgICAgICByZXR1cm4gcmUuc3ViKAogICAgICAgICAgICAgICAgciIo
P20pXihbIFx0XXs0fXVzZTpbIFx0XSopIiwKICAgICAgICAgICAgICAgIHIiICAgIGxhenk6IGZh
bHNlXG5cMSIsCiAgICAgICAgICAgICAgICBibG9jaywKICAgICAgICAgICAgICAgIGNvdW50PTEs
CiAgICAgICAgICAgICkKICAgICAgICByZXR1cm4gYmxvY2sKCiAgICBjb25maWcgPSByZS5zdWIo
CiAgICAgICAgciIoP20pXlsgXHRdezJ9LVsgXHRdKm5hbWU6WyBcdF0qWydcIl0/4pm777iPIOiH
quWKqOmAieaLqVsnXCJdP1sgXHRdKlxuKD86WyBcdF17NCx9W15cbl0qXG4pKiIsCiAgICAgICAg
X2Vuc3VyZV9hdXRvX3NlbGVjdF9lYWdlciwKICAgICAgICBjb25maWcsCiAgICAgICAgY291bnQ9
MSwKICAgICkKCiAgICBpZiBub3QgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqbmFtZTpccypbJ1wi
XT/wn5KsIFFRL+W+ruS/oeWIhua1gVsnXCJdP1xzKiQiLCBjb25maWcpOgogICAgICAgIHFxX2dy
b3VwID0gKAogICAgICAgICAgICAiICAtIG5hbWU6IPCfkqwgUVEv5b6u5L+h5YiG5rWBXG4iCiAg
ICAgICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgICAgICIgICAgcHJveGllczog
Wyfwn4aTIOWFjea1geiKgueCuScsIERJUkVDVF1cbiIKICAgICAgICApCiAgICAgICAgY29uZmln
LCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIoP20pXnByb3h5LWdyb3VwczpbIFx0XSokIiwK
ICAgICAgICAgICAgZiJwcm94eS1ncm91cHM6XG57cXFfZ3JvdXAucnN0cmlwKCl9IiwKICAgICAg
ICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKCiAgICBjb25maWcg
PSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdKi1bIFx0XSpSVUxFLVNFVCxuaWdodC1jbi1k
aXJlY3QsRElSRUNUWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAgICBjb25maWcsCiAgICAp
CiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdKi1bIFx0XSpQUk9DRVNT
LU5BTUUsUVFcLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1gVsgXHRdKlxuPyIsCiAgICAgICAgIiIs
CiAgICAgICAgY29uZmlnLAogICAgKQogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIiKD9t
KV5bIFx0XSotWyBcdF0qUFJPQ0VTUy1OQU1FLFdlaXhpblwuZXhlLPCfkqwgUVEv5b6u5L+h5YiG
5rWBWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAgICBjb25maWcsCiAgICApCiAgICB0YWls
X3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgZGlyZWN0X3J1bGVzX3VybCBvciAibmlnaHQt
Y24tZGlyZWN0OiIgaW4gY29uZmlnOgogICAgICAgIHRhaWxfcnVsZXMuYXBwZW5kKCIgIC0gUlVM
RS1TRVQsbmlnaHQtY24tZGlyZWN0LERJUkVDVCIpCiAgICB0YWlsX3J1bGVzLmFwcGVuZCgiICAt
IFBST0NFU1MtTkFNRSxRUS5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYEiKQogICAgdGFpbF9ydWxl
cy5hcHBlbmQoIiAgLSBQUk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzwn5KsIFFRL+W+ruS/oeWIhua1
gSIpCiAgICB0YWlsX2Jsb2NrID0gIlxuIi5qb2luKHRhaWxfcnVsZXMpCiAgICBpZiByZS5zZWFy
Y2gociIoP20pXlsgXHRdKi1bIFx0XSpNQVRDSCwiLCBjb25maWcpOgogICAgICAgIGNvbmZpZywg
XyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV4oWyBcdF0qLVsgXHRdKk1BVENILCkiLAog
ICAgICAgICAgICBsYW1iZGEgbTogZiJ7dGFpbF9ibG9ja31cbnttLmdyb3VwKDEpfSIsCiAgICAg
ICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICBlbHNlOgog
ICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV5ydWxlczpbIFx0
XSokIiwKICAgICAgICAgICAgZiJydWxlczpcbnt0YWlsX2Jsb2NrfSIsCiAgICAgICAgICAgIGNv
bmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICByZXR1cm4gY29uZmlnCgoK
ZGVmIGFwcGx5X25vcm1hbF9tb2RlKGNvbmZpZzogc3RyKSAtPiBzdHI6CiAgICAiIiJSZW5kZXIg
ZHluYW1pYyBub3JtYWwgc3BsaXQtcm91dGluZyBjb25maWcgd2l0aCBzaW1wbGlmaWVkIDQtZ3Jv
dXAgbGF5b3V0LiIiIgogICAgIyBSZW1vdmUgdW51c2VkIElQdjYtb25seSBwcm94eSBwcm92aWRl
ciBhbmQgY2FtcHVzIG5pZ2h0LWNuLWRpcmVjdCBwcm92aWRlciBpbiBub3JtYWwgbW9kZS4KICAg
IGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBcdF17Mn3ku4VJUHY26IqC54K5Olsg
XHRdKlxuKD86KD86WyBcdF17NCx9Lip8WyBcdF0qKVxuKSoiLAogICAgICAgICIiLAogICAgICAg
IGNvbmZpZywKICAgICkKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBcdF17
Mn1uaWdodC1jbi1kaXJlY3Q6WyBcdF0qXG4oPzpbIFx0XXs0LH1bXlxuXSpcbikqIiwKICAgICAg
ICAiIiwKICAgICAgICBjb25maWcsCiAgICApCiAgICBub3JtYWxfZ3JvdXBzID0gKAogICAgICAg
ICJwcm94eS1ncm91cHM6XG4iCiAgICAgICAgIiAgLSBuYW1lOiDwn5qAIOiKgueCuemAieaLqVxu
IgogICAgICAgICIgICAgdHlwZTogc2VsZWN0XG4iCiAgICAgICAgIiAgICBwcm94aWVzOiBbJ+KZ
u++4jyDoh6rliqjpgInmi6knLCBESVJFQ1RdXG4iCiAgICAgICAgIiAgICB1c2U6IFsn5omA5pyJ
6IqC54K5J11cbiIKICAgICAgICAiXG4iCiAgICAgICAgIiAgLSBuYW1lOiDimbvvuI8g6Ieq5Yqo
6YCJ5oupXG4iCiAgICAgICAgIiAgICB0eXBlOiB1cmwtdGVzdFxuIgogICAgICAgICIgICAgdXJs
OiBodHRwOi8vd3d3LmdzdGF0aWMuY29tL2dlbmVyYXRlXzIwNFxuIgogICAgICAgICIgICAgaW50
ZXJ2YWw6IDMwMFxuIgogICAgICAgICIgICAgdG9sZXJhbmNlOiA1MFxuIgogICAgICAgICIgICAg
bGF6eTogZmFsc2VcbiIKICAgICAgICAiICAgIHVzZTogWyfmiYDmnInoioLngrknXVxuIgogICAg
ICAgICJcbiIKICAgICAgICAiICAtIG5hbWU6IPCfm5Eg5YWo55CD5oum5oiqXG4iCiAgICAgICAg
IiAgICB0eXBlOiBzZWxlY3RcbiIKICAgICAgICAiICAgIHByb3hpZXM6IFtSRUpFQ1QsIERJUkVD
VF1cbiIKICAgICAgICAiXG4iCiAgICApCiAgICBjb25maWcsIHJlcGxhY2VkX2dyb3VwcyA9IHJl
LnN1Ym4oCiAgICAgICAgciIoP21zKV5wcm94eS1ncm91cHM6WyBcdF0qXG4uKj8oPz1eW0EtWmEt
ejAtOV8tXSs6WyBcdF0qKD86XG58JCkpIiwKICAgICAgICBub3JtYWxfZ3JvdXBzLAogICAgICAg
IGNvbmZpZywKICAgICAgICBjb3VudD0xLAogICAgKQogICAgaWYgcmVwbGFjZWRfZ3JvdXBzID09
IDA6CiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIoP21zKV5wcm94
eS1ncm91cHM6WyBcdF0qKD86XG4uKik/JCIsCiAgICAgICAgICAgIG5vcm1hbF9ncm91cHMsCiAg
ICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICBub3Jt
YWxfcnVsZXM6IGxpc3Rbc3RyXSA9IFtdCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzezJ9ZGly
ZWN0LXdoaXRlbGlzdDpccyokIiwgY29uZmlnKToKICAgICAgICBub3JtYWxfcnVsZXMuYXBwZW5k
KCIgIC0gUlVMRS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1QiKQogICAgaWYgcmUuc2VhcmNo
KHIiKD9tKV5cc3syfXJlamVjdDpccyokIiwgY29uZmlnKToKICAgICAgICBub3JtYWxfcnVsZXMu
YXBwZW5kKCIgIC0gUlVMRS1TRVQscmVqZWN0LPCfm5Eg5YWo55CD5oum5oiqIikKICAgIG5vcm1h
bF9ydWxlcy5leHRlbmQoWwogICAgICAgICIgIC0gSVAtQ0lEUiwxNzIuMTYuMC4wLzEyLERJUkVD
VCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMTAwLjY0LjAuMC8xMCxESVJFQ1Qs
bm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDE5Mi4xNjguMC4wLzE2LERJUkVDVCxu
by1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMTAuMC4wLjAvOCxESVJFQ1Qsbm8tcmVz
b2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDEyNy4wLjAuMC84LERJUkVDVCxuby1yZXNvbHZl
IiwKICAgICAgICAiICAtIElQLUNJRFIsMTY5LjI1NC4wLjAvMTYsRElSRUNULG5vLXJlc29sdmUi
LAogICAgICAgICIgIC0gSVAtQ0lEUiwyMjQuMC4wLjAvNCxESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAg
ICAgICAgIiAgLSBHRU9TSVRFLGNuLERJUkVDVCIsCiAgICAgICAgIiAgLSBHRU9JUCxDTixESVJF
Q1QiLAogICAgICAgICIgIC0gTUFUQ0gs8J+agCDoioLngrnpgInmi6kiLAogICAgXSkKICAgIHJ1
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
ICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQogICAgZWxzZToK
ICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAgICByIig/bSlecnVsZXM6WyBc
dF0qJCIsCiAgICAgICAgICAgIGxhbWJkYSBfbWF0Y2g6IGYicnVsZXM6XG57YmxvY2t9IiwKICAg
ICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHJldHVy
biBjb25maWcKCgpkZWYgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubjogc3FsaXRlMy5Db25uZWN0
aW9uKSAtPiBOb25lOgogICAgdGVtcGxhdGVfcGF0aCA9IFNVQlNDUklCRV9ESVIgLyAiY2xhc2gt
Y2FtcHVzLWZyZWUiCiAgICBpZiBub3QgdGVtcGxhdGVfcGF0aC5leGlzdHMoKToKICAgICAgICBy
YWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBjbGFzaC1jYW1wdXMtZnJlZSDmqKHmnb/vvIzo
r7flhYjlkK/nlKjorqLpmIXjgIIiKQogICAgZW5zdXJlX3R1aWNfcG9ydHMoY29ubikKICAgIHRl
bXBsYXRlID0gdGVtcGxhdGVfcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikKICAgIGJh
c2VfdXJsID0gc3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkKICAgIGV2ZXJ5b25lID0gYWxsX3VzZXJz
KGNvbm4pCiAgICBtb250aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29ubikKICAg
IGRpcmVjdF9ydWxlc19jZmcgPSBsb2FkX2RpcmVjdF9ydWxlc19jb25maWcoY29ubikKICAgIFVT
RVJTX0RJUi5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvcy5jaG1vZChV
U0VSU19ESVIsIDBvNzAwKQogICAgdmFsaWRfdG9rZW5zID0ge3Jvd1sidG9rZW4iXSBmb3Igcm93
IGluIGV2ZXJ5b25lfQoKICAgIGZvciBlbnRyeSBpbiBVU0VSU19ESVIuaXRlcmRpcigpOgogICAg
ICAgIGlmIGVudHJ5LmlzX2RpcigpIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goZW50cnkubmFtZSkg
YW5kIGVudHJ5Lm5hbWUgbm90IGluIHZhbGlkX3Rva2VuczoKICAgICAgICAgICAgc2h1dGlsLnJt
dHJlZShlbnRyeSkKCiAgICBmb3Igcm93IGluIGV2ZXJ5b25lOgogICAgICAgIHVzZXJfZGlyID0g
VVNFUlNfRElSIC8gcm93WyJ0b2tlbiJdCiAgICAgICAgdXNlcl9kaXIubWtkaXIocGFyZW50cz1U
cnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgIG9zLmNobW9kKHVzZXJfZGlyLCAwbzcwMCkKICAg
ICAgICBwcm92aWRlcl91cmwgPSBmIntiYXNlX3VybH0vdXNlci97cm93Wyd0b2tlbiddfS9wcm94
aWVzIgogICAgICAgIGRpcmVjdF9ydWxlc191cmwgPSBmIntiYXNlX3VybH0vdXNlci97cm93Wyd0
b2tlbiddfS9kaXJlY3QtcnVsZXMiCiAgICAgICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgICAg
ICByIig/bSleKFxzKnVybDpccyopXFMrL3Byb3hpZXMoPzpcP3Bvb2w9YXV0byk/XHMqJCIsCiAg
ICAgICAgICAgIGxhbWJkYSBtYXRjaDogZiJ7bWF0Y2guZ3JvdXAoMSl9e3Byb3ZpZGVyX3VybH0i
LAogICAgICAgICAgICB0ZW1wbGF0ZSwKICAgICAgICApCiAgICAgICAgY29uZmlnID0gcmUuc3Vi
KHIiKD9tKV4oXHMqaW50ZXJ2YWw6KVxzKjM2MDBccyokIiwgciJcMSAzMDAiLCBjb25maWcpCiAg
ICAgICAgc3ViX21vZGUgPSByb3dbInN1Yl9tb2RlIl0gaWYgInN1Yl9tb2RlIiBpbiByb3cua2V5
cygpIGVsc2UgImNhbXB1cyIKICAgICAgICBpZiBzdWJfbW9kZSA9PSAibm9ybWFsIjoKICAgICAg
ICAgICAgY29uZmlnID0gYXBwbHlfbm9ybWFsX21vZGUoY29uZmlnKQogICAgICAgIGVsc2U6CiAg
ICAgICAgICAgIGNvbmZpZyA9IGFwcGx5X2NhbXB1c19tb2RlKAogICAgICAgICAgICAgICAgY29u
ZmlnLAogICAgICAgICAgICAgICAgcHJvdmlkZXJfdXJsPXByb3ZpZGVyX3VybCwKICAgICAgICAg
ICAgICAgIGRpcmVjdF9ydWxlc191cmw9ZGlyZWN0X3J1bGVzX3VybCwKICAgICAgICAgICAgKQog
ICAgICAgIGRpcmVjdF9kb21haW5zID0gdXNlcl9lZmZlY3RpdmVfZGlyZWN0X2RvbWFpbnMoY29u
biwgcm93LCBkaXJlY3RfcnVsZXNfY2ZnKQogICAgICAgIGNvbmZpZyA9IGlubGluZV9kaXJlY3Rf
cnVsZXMoY29uZmlnLCBkaXJlY3RfZG9tYWlucykKICAgICAgICBjb25maWcgPSBhZGRfdXNhZ2Vf
cHJveHlfZ3JvdXAoY29uZmlnLCByb3csIGV2ZXJ5b25lLCBtb250aGx5X3F1b3RhKQogICAgICAg
IHByb3hpZXMgPSAicHJveGllczpcbiIgKyAiXG4iLmpvaW4odXNlcl9wcm94eV9saW5lcyhyb3cs
IGV2ZXJ5b25lKSkgKyAiXG4iCiAgICAgICAgYXRvbWljX3dyaXRlKHVzZXJfZGlyIC8gImNsYXNo
LWNhbXB1cy1mcmVlIiwgY29uZmlnKQogICAgICAgIGF0b21pY193cml0ZSh1c2VyX2RpciAvICJw
cm94aWVzIiwgcHJveGllcykKCgpkZWYgcmVuZGVyX2luYm91bmRzKGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbikgLT4gTm9uZToKICAgIF8sIGJhc2UgPSBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAg
ICB0dWljX2Jhc2VfcmVzdWx0ID0gZmluZF9iYXNlX3R1aWNfY29uZmlnKCkKICAgIHR1aWNfYmFz
ZSA9IHR1aWNfYmFzZV9yZXN1bHRbMV0gaWYgdHVpY19iYXNlX3Jlc3VsdCBpcyBub3QgTm9uZSBl
bHNlIE5vbmUKICAgIGV4cGVjdGVkOiBzZXRbUGF0aF0gPSBzZXQoKQogICAgY3VzdG9tX291dGJv
dW5kczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgY3VzdG9tX3JvdXRlX3J1bGVz
OiBsaXN0W2RpY3Rbc3RyLCBvYmplY3RdXSA9IFtdCiAgICBmb3Igcm93IGluIGFjdGl2ZV91c2Vy
cyhjb25uKToKICAgICAgICBoeTJfdGFnID0gZiJzYi11c2VyLXtyb3dbJ2lkJ119LXtyb3dbJ3Vz
ZXJuYW1lJ119IgogICAgICAgIGluYm91bmQgPSBjb3B5LmRlZXBjb3B5KGJhc2UpCiAgICAgICAg
aW5ib3VuZFsidGFnIl0gPSBoeTJfdGFnCiAgICAgICAgIyBUaGUgYmFzZSBpbmJvdW5kIGlzIGtl
cHQgb24gbG9vcGJhY2sgYXMgYW4gaW50ZXJuYWwgdGVtcGxhdGUgaW4KICAgICAgICAjIHN0cmlj
dCBtb2RlLiAgTWFuYWdlZCB1c2VycyBtdXN0IGV4cGxpY2l0bHkgbGlzdGVuIG9uIHRoZSBwdWJs
aWMKICAgICAgICAjIGR1YWwtc3RhY2sgYWRkcmVzczsgb21pdHRpbmcgYGxpc3RlbmAgbWFrZXMg
c2luZy1ib3ggdXNlIGxvb3BiYWNrLgogICAgICAgIGluYm91bmRbImxpc3RlbiJdID0gIjo6Igog
ICAgICAgIGluYm91bmRbImxpc3Rlbl9wb3J0Il0gPSByb3dbInBvcnQiXQogICAgICAgIGluYm91
bmRbInVzZXJzIl0gPSBbeyJuYW1lIjogcm93WyJ1c2VybmFtZSJdLCAicGFzc3dvcmQiOiByb3db
InBhc3N3b3JkIl19XQogICAgICAgIGluYm91bmQucG9wKCJyZWFsbSIsIE5vbmUpCiAgICAgICAg
IyBIeXN0ZXJpYTIgc2VydmVyIGJhbmR3aWR0aCBkaXJlY3Rpb246CiAgICAgICAgIyBzZXJ2ZXIg
dXBfbWJwcyBjYXBzIGNsaWVudCBkb3dubG9hZDsgc2VydmVyIGRvd25fbWJwcyBjYXBzIGNsaWVu
dCB1cGxvYWQuCiAgICAgICAgIyBBZG1pbiBhbHdheXMgZW5qb3lzIHVubGltaXRlZCBzcGVlZCBh
bmQgdW5yZXN0cmljdGVkIElQcy4KICAgICAgICB1c2VyX2Rvd24gPSAwIGlmIHJvd1siaXNfYWRt
aW4iXSBlbHNlIChpbnQocm93WyJkb3duX21icHMiXSkgaWYgImRvd25fbWJwcyIgaW4gcm93Lmtl
eXMoKSBlbHNlIDApCiAgICAgICAgdXNlcl91cCA9IDAgaWYgcm93WyJpc19hZG1pbiJdIGVsc2Ug
KGludChyb3dbInVwX21icHMiXSkgaWYgInVwX21icHMiIGluIHJvdy5rZXlzKCkgZWxzZSAwKQog
ICAgICAgIGlmIHVzZXJfZG93biA+IDAgb3IgdXNlcl91cCA+IDA6CiAgICAgICAgICAgIGluYm91
bmRbImlnbm9yZV9jbGllbnRfYmFuZHdpZHRoIl0gPSBGYWxzZQogICAgICAgICAgICBpZiB1c2Vy
X2Rvd24gPiAwOgogICAgICAgICAgICAgICAgaW5ib3VuZFsidXBfbWJwcyJdID0gdXNlcl9kb3du
CiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBpbmJvdW5kLnBvcCgidXBfbWJwcyIs
IE5vbmUpCiAgICAgICAgICAgIGlmIHVzZXJfdXAgPiAwOgogICAgICAgICAgICAgICAgaW5ib3Vu
ZFsiZG93bl9tYnBzIl0gPSB1c2VyX3VwCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
ICBpbmJvdW5kLnBvcCgiZG93bl9tYnBzIiwgTm9uZSkKICAgICAgICBlbHNlOgogICAgICAgICAg
ICBpbmJvdW5kLnBvcCgidXBfbWJwcyIsIE5vbmUpCiAgICAgICAgICAgIGluYm91bmQucG9wKCJk
b3duX21icHMiLCBOb25lKQogICAgICAgIHRhcmdldCA9IENPTkZfRElSIC8gZiIzMF9zYnVzZXJf
e3Jvd1snaWQnXX1faHlzdGVyaWEyX2luYm91bmRzLmpzb24iCiAgICAgICAgZXhwZWN0ZWQuYWRk
KHRhcmdldCkKICAgICAgICBhdG9taWNfd3JpdGUodGFyZ2V0LCBqc29uLmR1bXBzKHsiaW5ib3Vu
ZHMiOiBbaW5ib3VuZF19LCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIpCiAg
ICAgICAgaW5ib3VuZF90YWdzID0gW2h5Ml90YWddCiAgICAgICAgaWYgdHVpY19iYXNlIGlzIG5v
dCBOb25lOgogICAgICAgICAgICB0dWljX3RhZyA9IGYic2ItdXNlci10dWljLXtyb3dbJ2lkJ119
LXtyb3dbJ3VzZXJuYW1lJ119IgogICAgICAgICAgICB0dWljX2luYm91bmQgPSBjb3B5LmRlZXBj
b3B5KHR1aWNfYmFzZSkKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJ0YWciXSA9IHR1aWNfdGFn
CiAgICAgICAgICAgIHR1aWNfaW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAgICAgICAgICAgIHR1
aWNfaW5ib3VuZFsibGlzdGVuX3BvcnQiXSA9IHJvd1sidHVpY19wb3J0Il0KICAgICAgICAgICAg
dHVpY19pbmJvdW5kWyJ1c2VycyJdID0gW3sKICAgICAgICAgICAgICAgICJuYW1lIjogcm93WyJ1
c2VybmFtZSJdLAogICAgICAgICAgICAgICAgInV1aWQiOiB0dWljX3V1aWQocm93KSwKICAgICAg
ICAgICAgICAgICJwYXNzd29yZCI6IHJvd1sicGFzc3dvcmQiXSwKICAgICAgICAgICAgfV0KICAg
ICAgICAgICAgdHVpY190YXJnZXQgPSBDT05GX0RJUiAvIGYiMzFfc2J1c2VyX3tyb3dbJ2lkJ119
X3R1aWNfaW5ib3VuZHMuanNvbiIKICAgICAgICAgICAgZXhwZWN0ZWQuYWRkKHR1aWNfdGFyZ2V0
KQogICAgICAgICAgICBhdG9taWNfd3JpdGUoCiAgICAgICAgICAgICAgICB0dWljX3RhcmdldCwK
ICAgICAgICAgICAgICAgIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6IFt0dWljX2luYm91bmRdfSwg
ZW5zdXJlX2FzY2lpPUZhbHNlLCBpbmRlbnQ9MikgKyAiXG4iLAogICAgICAgICAgICApCiAgICAg
ICAgICAgIGluYm91bmRfdGFncy5hcHBlbmQodHVpY190YWcpCiAgICAgICAgYXNzaWduZWRfaXBz
ID0gKAogICAgICAgICAgICBbXQogICAgICAgICAgICBpZiByb3dbImlzX2FkbWluIl0KICAgICAg
ICAgICAgZWxzZSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lwcygKICAgICAgICAgICAgICAgIHJvd1si
YXNzaWduZWRfaXBzIl0gaWYgImFzc2lnbmVkX2lwcyIgaW4gcm93LmtleXMoKSBlbHNlICJbXSIK
ICAgICAgICAgICAgKQogICAgICAgICkKICAgICAgICBpZiBhc3NpZ25lZF9pcHM6CiAgICAgICAg
ICAgIHY0X2JpbmQgPSBuZXh0KChpcCBmb3IgaXAgaW4gYXNzaWduZWRfaXBzIGlmIGlwYWRkcmVz
cy5pcF9hZGRyZXNzKGlwKS52ZXJzaW9uID09IDQpLCBOb25lKQogICAgICAgICAgICB2Nl9iaW5k
ID0gbmV4dCgoaXAgZm9yIGlwIGluIGFzc2lnbmVkX2lwcyBpZiBpcGFkZHJlc3MuaXBfYWRkcmVz
cyhpcCkudmVyc2lvbiA9PSA2KSwgTm9uZSkKICAgICAgICAgICAgaWYgdjRfYmluZCBvciB2Nl9i
aW5kOgogICAgICAgICAgICAgICAgb3V0X3RhZyA9IGYic2Itb3V0LXtyb3dbJ2lkJ119LXtyb3db
J3VzZXJuYW1lJ119IgogICAgICAgICAgICAgICAgb3V0X29iajogZGljdFtzdHIsIG9iamVjdF0g
PSB7InR5cGUiOiAiZGlyZWN0IiwgInRhZyI6IG91dF90YWd9CiAgICAgICAgICAgICAgICBpZiB2
NF9iaW5kOgogICAgICAgICAgICAgICAgICAgIG91dF9vYmpbImluZXQ0X2JpbmRfYWRkcmVzcyJd
ID0gdjRfYmluZAogICAgICAgICAgICAgICAgaWYgdjZfYmluZDoKICAgICAgICAgICAgICAgICAg
ICBvdXRfb2JqWyJpbmV0Nl9iaW5kX2FkZHJlc3MiXSA9IHY2X2JpbmQKICAgICAgICAgICAgICAg
IGN1c3RvbV9vdXRib3VuZHMuYXBwZW5kKG91dF9vYmopCiAgICAgICAgICAgICAgICBjdXN0b21f
cm91dGVfcnVsZXMuYXBwZW5kKHsiaW5ib3VuZCI6IGluYm91bmRfdGFncywgIm91dGJvdW5kIjog
b3V0X3RhZ30pCiAgICBvdXRfcm91dGVzX3BhdGggPSBDT05GX0RJUiAvIE9VVEJPVU5EX1JPVVRF
U19DT05GX05BTUUKICAgIGlmIGN1c3RvbV9vdXRib3VuZHM6CiAgICAgICAgZXhwZWN0ZWQuYWRk
KG91dF9yb3V0ZXNfcGF0aCkKICAgICAgICBhdG9taWNfd3JpdGUoCiAgICAgICAgICAgIG91dF9y
b3V0ZXNfcGF0aCwKICAgICAgICAgICAganNvbi5kdW1wcygKICAgICAgICAgICAgICAgIHsib3V0
Ym91bmRzIjogY3VzdG9tX291dGJvdW5kcywgInJvdXRlIjogeyJydWxlcyI6IGN1c3RvbV9yb3V0
ZV9ydWxlc319LAogICAgICAgICAgICAgICAgZW5zdXJlX2FzY2lpPUZhbHNlLAogICAgICAgICAg
ICAgICAgaW5kZW50PTIsCiAgICAgICAgICAgICkKICAgICAgICAgICAgKyAiXG4iLAogICAgICAg
ICkKICAgIGVsc2U6CiAgICAgICAgb3V0X3JvdXRlc19wYXRoLnVubGluayhtaXNzaW5nX29rPVRy
dWUpCiAgICBmb3IgcGF0dGVybiBpbiBNQU5BR0VEX0NPTkZfR0xPQlM6CiAgICAgICAgZm9yIHBh
dGggaW4gQ09ORl9ESVIuZ2xvYihwYXR0ZXJuKToKICAgICAgICAgICAgaWYgcGF0aCBub3QgaW4g
ZXhwZWN0ZWQ6CiAgICAgICAgICAgICAgICBwYXRoLnVubGluayhtaXNzaW5nX29rPVRydWUpCgoK
ZGVmIGxvY2tfYmFzZV9pbmJvdW5kKHByb3RvY29sOiBzdHIpIC0+IE5vbmU6CiAgICAiIiJNYWtl
IGFuIG9yaWdpbmFsIHByb3RvY29sIGluYm91bmQgYW4gaW50ZXJuYWwtb25seSB0ZW1wbGF0ZS4K
CiAgICBUaGlzIGludmFsaWRhdGVzIGNhY2hlZCBsZWdhY3kgcHVibGljIG5vZGVzOiB1c2VyLXNw
ZWNpZmljIGluYm91bmRzIGFyZQogICAgdGhlIG9ubHkgbWFuYWdlZCBwcm90b2NvbCBlbmRwb2lu
dHMgcmVhY2hhYmxlIGZyb20gdGhlIEludGVybmV0LgogICAgIiIiCiAgICBpZiBwcm90b2NvbCA9
PSAiaHlzdGVyaWEyIjoKICAgICAgICBwYXRoLCBpbmJvdW5kID0gZmluZF9iYXNlX2h5Ml9jb25m
aWcoKQogICAgZWxzZToKICAgICAgICByZXN1bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25maWcoKQog
ICAgICAgIGlmIHJlc3VsdCBpcyBOb25lOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBwYXRo
LCBpbmJvdW5kID0gcmVzdWx0CiAgICBpZiBpbmJvdW5kLmdldCgibGlzdGVuIikgPT0gIjEyNy4w
LjAuMSI6CiAgICAgICAgcmV0dXJuCiAgICBkYXRhID0ganNvbi5sb2FkcyhwYXRoLnJlYWRfdGV4
dChlbmNvZGluZz0idXRmLTgiKSkKICAgIGZvciBjYW5kaWRhdGUgaW4gZGF0YS5nZXQoImluYm91
bmRzIiwgW10pOgogICAgICAgIGlmIGNhbmRpZGF0ZS5nZXQoInR5cGUiKSA9PSBwcm90b2NvbCBh
bmQgY2FuZGlkYXRlLmdldCgidGFnIikgPT0gaW5ib3VuZC5nZXQoInRhZyIpOgogICAgICAgICAg
ICBjYW5kaWRhdGVbImxpc3RlbiJdID0gIjEyNy4wLjAuMSIKICAgICAgICAgICAgYXRvbWljX3dy
aXRlKHBhdGgsIGpzb24uZHVtcHMoZGF0YSwgZW5zdXJlX2FzY2lpPUZhbHNlLCBpbmRlbnQ9Mikg
KyAiXG4iKQogICAgICAgICAgICByZXR1cm4KICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaz
lemUgeWumuWfuuehgCB7cHJvdG9jb2x9IOWFpeerme+8mntwYXRofSIpCgoKZGVmIGxvY2tfYmFz
ZV9oeTJfaW5ib3VuZCgpIC0+IE5vbmU6CiAgICBsb2NrX2Jhc2VfaW5ib3VuZCgiaHlzdGVyaWEy
IikKCgpkZWYgbG9ja19iYXNlX3R1aWNfaW5ib3VuZCgpIC0+IE5vbmU6CiAgICBsb2NrX2Jhc2Vf
aW5ib3VuZCgidHVpYyIpCgoKZGVmIGlzX3BvcnRfYXZhaWxhYmxlKHBvcnQ6IGludCkgLT4gYm9v
bDoKICAgIHdpdGggc29ja2V0LnNvY2tldChzb2NrZXQuQUZfSU5FVDYsIHNvY2tldC5TT0NLX0RH
UkFNKSBhcyBzb2NrOgogICAgICAgIHRyeToKICAgICAgICAgICAgc29jay5zZXRzb2Nrb3B0KHNv
Y2tldC5JUFBST1RPX0lQVjYsIHNvY2tldC5JUFY2X1Y2T05MWSwgMCkKICAgICAgICAgICAgc29j
ay5iaW5kKCgiOjoiLCBwb3J0KSkKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBleGNl
cHQgT1NFcnJvcjoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIGFsbG9jYXRlX3BvcnQo
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZh
bHVlCiAgICAgICAgZm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9y
dCBGUk9NIHVzZXJzIikKICAgICAgICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUK
ICAgIH0KICAgIGZvciBwb3J0IGluIHJhbmdlKFBPUlRfTUlOLCBQT1JUX01BWCArIDEpOgogICAg
ICAgIGlmIHBvcnQgbm90IGluIHVzZWQgYW5kIGlzX3BvcnRfYXZhaWxhYmxlKHBvcnQpOgogICAg
ICAgICAgICByZXR1cm4gcG9ydAogICAgcmFpc2UgTWFuYWdlckVycm9yKGYie1BPUlRfTUlOfS17
UE9SVF9NQVh9IOiMg+WbtOWGheayoeacieWPr+eUqCBVRFAg56uv5Y+j44CCIikKCgpkZWYgYWxs
b2NhdGVfdHVpY19wb3J0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gaW50OgogICAgdXNl
ZCA9IHsKICAgICAgICB2YWx1ZQogICAgICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxF
Q1QgcG9ydCx0dWljX3BvcnQgRlJPTSB1c2VycyIpCiAgICAgICAgZm9yIHZhbHVlIGluIHJvdwog
ICAgICAgIGlmIHZhbHVlCiAgICB9CiAgICBmb3IgcG9ydCBpbiByYW5nZShUVUlDX1BPUlRfTUlO
LCBUVUlDX1BPUlRfTUFYICsgMSk6CiAgICAgICAgaWYgcG9ydCBub3QgaW4gdXNlZCBhbmQgaXNf
cG9ydF9hdmFpbGFibGUocG9ydCk6CiAgICAgICAgICAgIHJldHVybiBwb3J0CiAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoZiJ7VFVJQ19QT1JUX01JTn0te1RVSUNfUE9SVF9NQVh9IOiMg+WbtOWGheay
oeacieWPr+eUqCBUVUlDIFVEUCDnq6/lj6PjgIIiKQoKCmRlZiBlbnN1cmVfdHVpY19wb3J0cyhj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGJvb2w6CiAgICAiIiJBbGxvY2F0ZSBUVUlDIHBv
cnRzIGxhemlseSBzbyBleGlzdGluZyBIeXN0ZXJpYTItb25seSBkYXRhYmFzZXMgbWlncmF0ZSBz
YWZlbHkuIiIiCiAgICBpZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBOb25lOgogICAgICAg
IHJldHVybiBGYWxzZQogICAgY2hhbmdlZCA9IEZhbHNlCiAgICBmb3Igcm93IGluIGNvbm4uZXhl
Y3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB0dWljX3BvcnQ9MCBPUkRFUiBCWSBpZCIp
LmZldGNoYWxsKCk6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiVVBEQVRFIHVz
ZXJzIFNFVCB0dWljX3BvcnQ9Pyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAg
IChhbGxvY2F0ZV90dWljX3BvcnQoY29ubiksIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAg
ICApCiAgICAgICAgY2hhbmdlZCA9IFRydWUKICAgIGlmIGNoYW5nZWQ6CiAgICAgICAgY29ubi5j
b21taXQoKQogICAgcmV0dXJuIFRydWUKCgpkZWYgdXNlcl9wb3J0cyhyb3c6IHNxbGl0ZTMuUm93
LCAqLCBpbmNsdWRlX3N0YWxlX3R1aWM6IGJvb2wgPSBGYWxzZSkgLT4gbGlzdFtpbnRdOgogICAg
cG9ydHMgPSBbcm93WyJwb3J0Il1dCiAgICBpZiByb3dbInR1aWNfcG9ydCJdIGFuZCAoaW5jbHVk
ZV9zdGFsZV90dWljIG9yIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lKToKICAg
ICAgICBwb3J0cy5hcHBlbmQocm93WyJ0dWljX3BvcnQiXSkKICAgIHJldHVybiBwb3J0cwoKCmRl
ZiBmaXJld2FsbF9iYWNrZW5kKCkgLT4gc3RyOgogICAgaWYgY29tbWFuZF9leGlzdHMoInVmdyIp
OgogICAgICAgIHJlc3VsdCA9IHJ1bihbInVmdyIsICJzdGF0dXMiXSwgY2hlY2s9RmFsc2UsIGNh
cHR1cmU9VHJ1ZSkKICAgICAgICBpZiByZS5zZWFyY2gociJeU3RhdHVzOlxzK2FjdGl2ZSIsIHJl
c3VsdC5zdGRvdXQsIHJlLk1VTFRJTElORSB8IHJlLklHTk9SRUNBU0UpOgogICAgICAgICAgICBy
ZXR1cm4gInVmdyIKICAgIGlmIGNvbW1hbmRfZXhpc3RzKCJmaXJld2FsbC1jbWQiKToKICAgICAg
ICByZXN1bHQgPSBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS1zdGF0ZSJdLCBjaGVjaz1GYWxzZSwg
Y2FwdHVyZT1UcnVlKQogICAgICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlID09IDA6CiAgICAgICAg
ICAgIHJldHVybiAiZmlyZXdhbGxkIgogICAgcmV0dXJuICJpcHRhYmxlcyIKCgpkZWYgZmlyZXdh
bGxfb3Blbihwb3J0OiBpbnQpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVy
bgogICAgYmFja2VuZCA9IGZpcmV3YWxsX2JhY2tlbmQoKQogICAgaWYgYmFja2VuZCA9PSAidWZ3
IjoKICAgICAgICBydW4oWyJ1ZnciLCAiYWxsb3ciLCBmIntwb3J0fS91ZHAiLCAiY29tbWVudCIs
IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0iXSwgY2hlY2s9RmFsc2UpCiAgICBlbGlmIGJh
Y2tlbmQgPT0gImZpcmV3YWxsZCI6CiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tem9u
ZT1wdWJsaWMiLCBmIi0tYWRkLXBvcnQ9e3BvcnR9L3VkcCIsICItLXBlcm1hbmVudCJdLCBjaGVj
az1GYWxzZSkKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS1yZWxvYWQiXSwgY2hlY2s9
RmFsc2UpCiAgICBlbHNlOgogICAgICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFi
bGVzIik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvbW1lbnQgPSBmIlNpbmctYm94IG11bHRpLXVz
ZXIge3BvcnR9IgogICAgICAgICAgICBydWxlID0gWyJJTlBVVCIsICItcCIsICJ1ZHAiLCAiLS1k
cG9ydCIsIHN0cihwb3J0KSwgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgY29tbWVudCwg
Ii1qIiwgIkFDQ0VQVCJdCiAgICAgICAgICAgIGlmIHJ1bihbdG9vbCwgIi1DIiwgKnJ1bGVdLCBj
aGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgcnVuKFt0b29sLCAi
LUEiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKQoKCmRlZiBmaXJld2FsbF9jbG9zZShwb3J0OiBpbnQp
IC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgYmFja2VuZCA9IGZp
cmV3YWxsX2JhY2tlbmQoKQogICAgaWYgYmFja2VuZCA9PSAidWZ3IjoKICAgICAgICBydW4oWyJ1
ZnciLCAiLS1mb3JjZSIsICJkZWxldGUiLCAiYWxsb3ciLCBmIntwb3J0fS91ZHAiXSwgY2hlY2s9
RmFsc2UpCiAgICBlbGlmIGJhY2tlbmQgPT0gImZpcmV3YWxsZCI6CiAgICAgICAgcnVuKFsiZmly
ZXdhbGwtY21kIiwgIi0tem9uZT1wdWJsaWMiLCBmIi0tcmVtb3ZlLXBvcnQ9e3BvcnR9L3VkcCIs
ICItLXBlcm1hbmVudCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQi
LCAiLS1yZWxvYWQiXSwgY2hlY2s9RmFsc2UpCiAgICBlbHNlOgogICAgICAgIGZvciB0b29sIGlu
ICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4
aXN0cyh0b29sKToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvbW1lbnQg
PSBmIlNpbmctYm94IG11bHRpLXVzZXIge3BvcnR9IgogICAgICAgICAgICBydWxlID0gWyJJTlBV
VCIsICItcCIsICJ1ZHAiLCAiLS1kcG9ydCIsIHN0cihwb3J0KSwgIi1tIiwgImNvbW1lbnQiLCAi
LS1jb21tZW50IiwgY29tbWVudCwgIi1qIiwgIkFDQ0VQVCJdCiAgICAgICAgICAgIGZvciBfIGlu
IHJhbmdlKDY0KToKICAgICAgICAgICAgICAgIGlmIHJ1bihbdG9vbCwgIi1DIiwgKnJ1bGVdLCBj
aGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgICAgIGJyZWFrCiAg
ICAgICAgICAgICAgICBydW4oW3Rvb2wsICItRCIsICpydWxlXSwgY2hlY2s9RmFsc2UpCgoKZGVm
IGVuc3VyZV9jaGFpbih0b29sOiBzdHIsIGNoYWluOiBzdHIsIGhvb2s6IHN0cikgLT4gTm9uZToK
ICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICByZXR1cm4KICAgIGlmIHJ1
bihbdG9vbCwgIi1uTCIsIGNoYWluXSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAg
ICAgICBydW4oW3Rvb2wsICItTiIsIGNoYWluXSkKICAgIGlmIHJ1bihbdG9vbCwgIi1DIiwgaG9v
aywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJ1
bihbdG9vbCwgIi1JIiwgaG9vaywgIjEiLCAiLWoiLCBjaGFpbl0pCiAgICBydW4oW3Rvb2wsICIt
RiIsIGNoYWluXSkKCgpkZWYgc3luY19jb3VudGVyX3J1bGVzKGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbikgLT4gTm9uZToKICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAgICBmb3IgdG9v
bCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgIGlmIG5vdCBjb21tYW5kX2V4
aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBlbnN1cmVfY2hhaW4odG9v
bCwgQ09VTlRFUl9JTiwgIklOUFVUIikKICAgICAgICBlbnN1cmVfY2hhaW4odG9vbCwgQ09VTlRF
Ul9PVVQsICJPVVRQVVQiKQogICAgICAgIGZvciByb3cgaW4gdXNlcnM6CiAgICAgICAgICAgIGZv
ciBwb3J0IGluIHVzZXJfcG9ydHMocm93KToKICAgICAgICAgICAgICAgIHJ1bihbCiAgICAgICAg
ICAgICAgICAgICAgdG9vbCwgIi1BIiwgQ09VTlRFUl9JTiwgIi1wIiwgInVkcCIsICItLWRwb3J0
Iiwgc3RyKHBvcnQpLAogICAgICAgICAgICAgICAgICAgICItbSIsICJjb21tZW50IiwgIi0tY29t
bWVudCIsIGYie0NPVU5URVJfUFJFRklYfTp7cm93WydpZCddfTp1cCIsICItaiIsICJSRVRVUk4i
LAogICAgICAgICAgICAgICAgXSkKICAgICAgICAgICAgICAgIHJ1bihbCiAgICAgICAgICAgICAg
ICAgICAgdG9vbCwgIi1BIiwgQ09VTlRFUl9PVVQsICItcCIsICJ1ZHAiLCAiLS1zcG9ydCIsIHN0
cihwb3J0KSwKICAgICAgICAgICAgICAgICAgICAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQi
LCBmIntDT1VOVEVSX1BSRUZJWH06e3Jvd1snaWQnXX06ZG93biIsICItaiIsICJSRVRVUk4iLAog
ICAgICAgICAgICAgICAgXSkKICAgIGNvbm4uZXhlY3V0ZSgiVVBEQVRFIHVzZXJzIFNFVCBsYXN0
X3VwbG9hZF9jb3VudGVyPTAsIGxhc3RfZG93bmxvYWRfY291bnRlcj0wIFdIRVJFIGVuYWJsZWQ9
MSIpCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIHJlbW92ZV9jb3VudGVyX3J1bGVzKCkgLT4gTm9u
ZToKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYg
bm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZv
ciBob29rLCBjaGFpbiBpbiAoKCJJTlBVVCIsIENPVU5URVJfSU4pLCAoIk9VVFBVVCIsIENPVU5U
RVJfT1VUKSk6CiAgICAgICAgICAgIGZvciBfIGluIHJhbmdlKDY0KToKICAgICAgICAgICAgICAg
IGlmIHJ1bihbdG9vbCwgIi1DIiwgaG9vaywgIi1qIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkucmV0
dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgICAgIGJyZWFrCiAgICAgICAgICAgICAgICBy
dW4oW3Rvb2wsICItRCIsIGhvb2ssICItaiIsIGNoYWluXSwgY2hlY2s9RmFsc2UpCiAgICAgICAg
ICAgIHJ1bihbdG9vbCwgIi1GIiwgY2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVu
KFt0b29sLCAiLVgiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKQoKCmRlZiBkZWZhdWx0X25ldHdvcmtf
aW50ZXJmYWNlKCkgLT4gc3RyIHwgTm9uZToKICAgIGlmIERSWV9SVU4gb3Igbm90IGNvbW1hbmRf
ZXhpc3RzKCJpcCIpOgogICAgICAgIHJldHVybiBOb25lCiAgICBmb3IgY21kIGluIChbImlwIiwg
InJvdXRlIiwgInNob3ciLCAiZGVmYXVsdCJdLCBbImlwIiwgIi02IiwgInJvdXRlIiwgInNob3ci
LCAiZGVmYXVsdCJdKToKICAgICAgICByZXMgPSBydW4oY21kLCBjaGVjaz1GYWxzZSwgY2FwdHVy
ZT1UcnVlKQogICAgICAgIG1hdGNoID0gcmUuc2VhcmNoKHIiXGJkZXZccysoW15cc10rKSIsIHJl
cy5zdGRvdXQpCiAgICAgICAgaWYgbWF0Y2ggYW5kIElGQUNFX1JFLmZ1bGxtYXRjaChtYXRjaC5n
cm91cCgxKSk6CiAgICAgICAgICAgIHJldHVybiBtYXRjaC5ncm91cCgxKQogICAgcmV0dXJuIE5v
bmUKCgpkZWYgdGNfc3VwcG9ydGVkKCkgLT4gYm9vbDoKICAgIGlmIERSWV9SVU46CiAgICAgICAg
cmV0dXJuIEZhbHNlCiAgICByZXR1cm4gY29tbWFuZF9leGlzdHMoInRjIikgYW5kIGNvbW1hbmRf
ZXhpc3RzKCJpcCIpIGFuZCBkZWZhdWx0X25ldHdvcmtfaW50ZXJmYWNlKCkgaXMgbm90IE5vbmUK
CgpkZWYgcmVtb3ZlX3R1aWNfdGNfbGltaXRzKCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAg
ICAgICAgcmV0dXJuCiAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgog
ICAgICAgIGlmIG5vdCBjb21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUK
ICAgICAgICBmb3IgXyBpbiByYW5nZSg2NCk6CiAgICAgICAgICAgIGlmIHJ1bihbdG9vbCwgIi10
IiwgIm1hbmdsZSIsICItQyIsICJPVVRQVVQiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVj
az1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAg
ICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1EIiwgIk9VVFBVVCIsICItaiIsIFRDX01B
TkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihbdG9vbCwgIi10IiwgIm1hbmds
ZSIsICItRiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihbdG9v
bCwgIi10IiwgIm1hbmdsZSIsICItWCIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKQog
ICAgaWZhY2UgPSBkZWZhdWx0X25ldHdvcmtfaW50ZXJmYWNlKCkKICAgIGlmIGlmYWNlIGFuZCBj
b21tYW5kX2V4aXN0cygidGMiKToKICAgICAgICBjdXIgPSBydW4oWyJ0YyIsICJxZGlzYyIsICJz
aG93IiwgImRldiIsIGlmYWNlXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgICAgICBp
ZiAicWRpc2MgaHRiIDE6IiBpbiBjdXIuc3Rkb3V0OgogICAgICAgICAgICBydW4oWyJ0YyIsICJx
ZGlzYyIsICJkZWwiLCAiZGV2IiwgaWZhY2UsICJyb290Il0sIGNoZWNrPUZhbHNlKQoKCmRlZiBz
eW5jX3Fvc19hbmRfdGNfbGltaXRzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gTm9uZToK
ICAgICIiIkFwcGx5IDMtdGllciBIVEIgKyBwcmlvIDAvMS8yICsgZnFfY29kZWwgUW9TIGFjcm9z
cyBIeTIvVFVJQyBwb3J0cyAob3IgVFVJQy1vbmx5IGNhcHMgd2hlbiBRb1MgaXMgb2ZmKS4iIiIK
ICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICB1c2VycyA9IGFjdGl2ZV91c2Vycyhj
b25uKQogICAgaWYgcW9zX2VuYWJsZWQoY29ubik6CiAgICAgICAgaWZhY2UgPSBkZWZhdWx0X25l
dHdvcmtfaW50ZXJmYWNlKCkKICAgICAgICBpZiBub3QgaWZhY2Ugb3Igbm90IGNvbW1hbmRfZXhp
c3RzKCJ0YyIpOgogICAgICAgICAgICByZXR1cm4KICAgICAgICB0b3RhbCA9IHFvc190b3RhbF9t
YnBzKGNvbm4pCiAgICAgICAgYWRtaW5fdXNlcnMgPSBbcm93IGZvciByb3cgaW4gdXNlcnMgaWYg
cm93WyJpc19hZG1pbiJdXQogICAgICAgIHZpcF91c2VycyA9IFsKICAgICAgICAgICAgcm93IGZv
ciByb3cgaW4gdXNlcnMKICAgICAgICAgICAgaWYgbm90IHJvd1siaXNfYWRtaW4iXQogICAgICAg
ICAgICBhbmQgKHJvd1sicHJpb3JpdHkiXSBpZiAicHJpb3JpdHkiIGluIHJvdy5rZXlzKCkgZWxz
ZSAic3RhbmRhcmQiKSA9PSAidmlwIgogICAgICAgIF0KICAgICAgICBzdGRfdXNlcnMgPSBbCiAg
ICAgICAgICAgIHJvdyBmb3Igcm93IGluIHVzZXJzCiAgICAgICAgICAgIGlmIG5vdCByb3dbImlz
X2FkbWluIl0KICAgICAgICAgICAgYW5kIChyb3dbInByaW9yaXR5Il0gaWYgInByaW9yaXR5IiBp
biByb3cua2V5cygpIGVsc2UgInN0YW5kYXJkIikgIT0gInZpcCIKICAgICAgICBdCiAgICAgICAg
d2VpZ2h0cyA9IHFvc193ZWlnaHRzX2Zvcihxb3NfcHJvZmlsZShjb25uKSkKICAgICAgICBzeXNf
cmF0ZSA9IG1heCgxMCwgdG90YWwgLy8gMTApCiAgICAgICAgYWRtaW5fcmF0ZSA9IG1heCgxLCAo
dG90YWwgKiB3ZWlnaHRzWyJhZG1pbiJdKSAvLyAxMDApCiAgICAgICAgdmlwX3JhdGUgPSBtYXgo
MSwgKHRvdGFsICogd2VpZ2h0c1sidmlwIl0pIC8vIDEwMCkKICAgICAgICBzdGRfcmF0ZSA9IG1h
eCgxLCB0b3RhbCAtIGFkbWluX3JhdGUgLSB2aXBfcmF0ZSkKCiAgICAgICAgbWFya19ydWxlczog
bGlzdFt0dXBsZVtsaXN0W2ludF0sIHN0cl1dID0gW10KICAgICAgICBhZG1pbl9wb3J0czogbGlz
dFtpbnRdID0gW10KICAgICAgICBmb3Igcm93IGluIGFkbWluX3VzZXJzOgogICAgICAgICAgICBh
ZG1pbl9wb3J0cy5leHRlbmQodXNlcl9wb3J0cyhyb3cpKQogICAgICAgIGlmIGFkbWluX3BvcnRz
OgogICAgICAgICAgICBtYXJrX3J1bGVzLmFwcGVuZCgoYWRtaW5fcG9ydHMsICIweDIwMDAiKSkK
ICAgICAgICBmb3IgaWR4LCByb3cgaW4gZW51bWVyYXRlKHZpcF91c2Vycyk6CiAgICAgICAgICAg
IG1hcmtfcnVsZXMuYXBwZW5kKCh1c2VyX3BvcnRzKHJvdyksIGYiMHh7MHgyMTAwICsgaWR4Onh9
IikpCiAgICAgICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZShzdGRfdXNlcnMpOgogICAgICAg
ICAgICBtYXJrX3J1bGVzLmFwcGVuZCgodXNlcl9wb3J0cyhyb3cpLCBmIjB4ezB4MjIwMCArIGlk
eDp4fSIpKQoKICAgICAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgog
ICAgICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAgICAgICBj
b250aW51ZQogICAgICAgICAgICBpZiBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLU4iLCBU
Q19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAg
ICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1GIiwgVENfTUFOR0xFX0NIQUlOXSwg
Y2hlY2s9RmFsc2UpCiAgICAgICAgICAgIGlmIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICIt
QyIsICJPVVRQVVQiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkucmV0dXJu
Y29kZSAhPSAwOgogICAgICAgICAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1J
IiwgIk9VVFBVVCIsICIxIiwgIi1qIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAg
ICAgICAgICAgIGZvciBwb3J0cywgbWFya19oZXggaW4gbWFya19ydWxlczoKICAgICAgICAgICAg
ICAgIGZvciBwb3J0IGluIHBvcnRzOgogICAgICAgICAgICAgICAgICAgIHJ1bigKICAgICAgICAg
ICAgICAgICAgICAgICAgWwogICAgICAgICAgICAgICAgICAgICAgICAgICAgdG9vbCwgIi10Iiwg
Im1hbmdsZSIsICItQSIsIFRDX01BTkdMRV9DSEFJTiwKICAgICAgICAgICAgICAgICAgICAgICAg
ICAgICItcCIsICJ1ZHAiLCAiLS1zcG9ydCIsIHN0cihwb3J0KSwKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICItaiIsICJNQVJLIiwgIi0tc2V0LW1hcmsiLCBtYXJrX2hleCwKICAgICAgICAg
ICAgICAgICAgICAgICAgXSwKICAgICAgICAgICAgICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAg
ICAgICAgICAgICAgICAgICAgKQoKICAgICAgICBydW4oWyJ0YyIsICJxZGlzYyIsICJkZWwiLCAi
ZGV2IiwgaWZhY2UsICJyb290Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIGlmIHJ1bihbInRjIiwg
InFkaXNjIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInJvb3QiLCAiaGFuZGxlIiwgIjE6IiwgImh0
YiIsICJkZWZhdWx0IiwgIjk5Il0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAg
ICAgICAgIHJlbW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgICAgIHJldHVybgogICAgICAg
IHJ1bigKICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJw
YXJlbnQiLCAiMToiLCAiY2xhc3NpZCIsICIxOjEiLCAiaHRiIiwgInJhdGUiLCBmInt0b3RhbH1t
Yml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0sCiAgICAgICAgICAgIGNoZWNrPUZhbHNlLAog
ICAgICAgICkKICAgICAgICBydW4oCiAgICAgICAgICAgIFsidGMiLCAiY2xhc3MiLCAiYWRkIiwg
ImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6MSIsICJjbGFzc2lkIiwgIjE6OTkiLCAiaHRiIiwg
InByaW8iLCAiMCIsICJyYXRlIiwgZiJ7c3lzX3JhdGV9bWJpdCIsICJjZWlsIiwgZiJ7dG90YWx9
bWJpdCJdLAogICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICApCiAgICAgICAgIyBUaWVy
IDA6IEFkbWluIChwcmlvIDApCiAgICAgICAgcnVuKAogICAgICAgICAgICBbInRjIiwgImNsYXNz
IiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOjEiLCAiY2xhc3NpZCIsICIxOjEw
IiwgImh0YiIsICJwcmlvIiwgIjAiLCAicmF0ZSIsIGYie2FkbWluX3JhdGV9bWJpdCIsICJjZWls
IiwgZiJ7dG90YWx9bWJpdCJdLAogICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICApCiAg
ICAgICAgcnVuKFsidGMiLCAicWRpc2MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50Iiwg
IjE6MTAiLCAiaGFuZGxlIiwgIjEwOiIsICJmcV9jb2RlbCJdLCBjaGVjaz1GYWxzZSkKICAgICAg
ICBydW4oCiAgICAgICAgICAgIFsidGMiLCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwg
InBhcmVudCIsICIxOiIsICJwcm90b2NvbCIsICJhbGwiLCAicHJpbyIsICIxIiwgImhhbmRsZSIs
ICIweDIwMDAiLCAiZnciLCAiZmxvd2lkIiwgIjE6MTAiXSwKICAgICAgICAgICAgY2hlY2s9RmFs
c2UsCiAgICAgICAgKQogICAgICAgICMgVGllciAxOiBWSVAgcG9vbCAocHJpbyAxKQogICAgICAg
IHJ1bigKICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJw
YXJlbnQiLCAiMToxIiwgImNsYXNzaWQiLCAiMToyMCIsICJodGIiLCAicHJpbyIsICIxIiwgInJh
dGUiLCBmInt2aXBfcmF0ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0sCiAgICAgICAg
ICAgIGNoZWNrPUZhbHNlLAogICAgICAgICkKICAgICAgICBpZiB2aXBfdXNlcnM6CiAgICAgICAg
ICAgIHBlcl92aXBfcmF0ZSA9IG1heCgxLCB2aXBfcmF0ZSAvLyBsZW4odmlwX3VzZXJzKSkKICAg
ICAgICAgICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZSh2aXBfdXNlcnMpOgogICAgICAgICAg
ICAgICAgbWlub3IgPSAweDEwMCArIGlkeAogICAgICAgICAgICAgICAgY2xhc3NfaWQgPSBmIjE6
e21pbm9yOnh9IgogICAgICAgICAgICAgICAgbWFya19oZXggPSBmIjB4ezB4MjEwMCArIGlkeDp4
fSIKICAgICAgICAgICAgICAgIGRvd25fbWJwcyA9IGludChyb3dbImRvd25fbWJwcyJdKSBpZiAi
ZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMAogICAgICAgICAgICAgICAgY2VpbF9tYnBz
ID0gbWluKGRvd25fbWJwcywgdG90YWwpIGlmIGRvd25fbWJwcyA+IDAgZWxzZSB0b3RhbAogICAg
ICAgICAgICAgICAgdXNlcl9yYXRlID0gbWluKHBlcl92aXBfcmF0ZSwgY2VpbF9tYnBzKQogICAg
ICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgIFsidGMiLCAiY2xhc3MiLCAiYWRk
IiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6MjAiLCAiY2xhc3NpZCIsIGNsYXNzX2lkLCAi
aHRiIiwgInByaW8iLCAiMSIsICJyYXRlIiwgZiJ7dXNlcl9yYXRlfW1iaXQiLCAiY2VpbCIsIGYi
e2NlaWxfbWJwc31tYml0Il0sCiAgICAgICAgICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAg
ICAgICAgICAgICApCiAgICAgICAgICAgICAgICBydW4oWyJ0YyIsICJxZGlzYyIsICJhZGQiLCAi
ZGV2IiwgaWZhY2UsICJwYXJlbnQiLCBjbGFzc19pZCwgImhhbmRsZSIsIGYie21pbm9yOnh9OiIs
ICJmcV9jb2RlbCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgICAgIHJ1bigKICAgICAgICAg
ICAgICAgICAgICBbInRjIiwgImZpbHRlciIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQi
LCAiMToiLCAicHJvdG9jb2wiLCAiYWxsIiwgInByaW8iLCAiMSIsICJoYW5kbGUiLCBtYXJrX2hl
eCwgImZ3IiwgImZsb3dpZCIsIGNsYXNzX2lkXSwKICAgICAgICAgICAgICAgICAgICBjaGVjaz1G
YWxzZSwKICAgICAgICAgICAgICAgICkKICAgICAgICAjIFRpZXIgMjogU3RhbmRhcmQgcG9vbCAo
cHJpbyAyKQogICAgICAgIHJ1bigKICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAi
ZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToxIiwgImNsYXNzaWQiLCAiMTozMCIsICJodGIiLCAi
cHJpbyIsICIyIiwgInJhdGUiLCBmIntzdGRfcmF0ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1t
Yml0Il0sCiAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICkKICAgICAgICBpZiBzdGRf
dXNlcnM6CiAgICAgICAgICAgIHBlcl9zdGRfcmF0ZSA9IG1heCgxLCBzdGRfcmF0ZSAvLyBsZW4o
c3RkX3VzZXJzKSkKICAgICAgICAgICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZShzdGRfdXNl
cnMpOgogICAgICAgICAgICAgICAgbWlub3IgPSAweDIwMCArIGlkeAogICAgICAgICAgICAgICAg
Y2xhc3NfaWQgPSBmIjE6e21pbm9yOnh9IgogICAgICAgICAgICAgICAgbWFya19oZXggPSBmIjB4
ezB4MjIwMCArIGlkeDp4fSIKICAgICAgICAgICAgICAgIGRvd25fbWJwcyA9IGludChyb3dbImRv
d25fbWJwcyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMAogICAgICAgICAg
ICAgICAgY2VpbF9tYnBzID0gbWluKGRvd25fbWJwcywgdG90YWwpIGlmIGRvd25fbWJwcyA+IDAg
ZWxzZSB0b3RhbAogICAgICAgICAgICAgICAgdXNlcl9yYXRlID0gbWluKHBlcl9zdGRfcmF0ZSwg
Y2VpbF9tYnBzKQogICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgIFsidGMi
LCAiY2xhc3MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6MzAiLCAiY2xhc3Np
ZCIsIGNsYXNzX2lkLCAiaHRiIiwgInByaW8iLCAiMiIsICJyYXRlIiwgZiJ7dXNlcl9yYXRlfW1i
aXQiLCAiY2VpbCIsIGYie2NlaWxfbWJwc31tYml0Il0sCiAgICAgICAgICAgICAgICAgICAgY2hl
Y2s9RmFsc2UsCiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgICAgICBydW4oWyJ0YyIsICJx
ZGlzYyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCBjbGFzc19pZCwgImhhbmRsZSIs
IGYie21pbm9yOnh9OiIsICJmcV9jb2RlbCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgICAg
IHJ1bigKICAgICAgICAgICAgICAgICAgICBbInRjIiwgImZpbHRlciIsICJhZGQiLCAiZGV2Iiwg
aWZhY2UsICJwYXJlbnQiLCAiMToiLCAicHJvdG9jb2wiLCAiYWxsIiwgInByaW8iLCAiMSIsICJo
YW5kbGUiLCBtYXJrX2hleCwgImZ3IiwgImZsb3dpZCIsIGNsYXNzX2lkXSwKICAgICAgICAgICAg
ICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICkKICAgICAgICByZXR1cm4KCiAg
ICAjIFFvUyBkaXNhYmxlZDogZGVncmFkZSB0byBwZXItdXNlciBUVUlDIEhUQiBjYXBzIG9ubHkg
Zm9yIG5vbi1hZG1pbiB1c2VycyB3aXRoIGRvd25fbWJwcyA+IDAuCiAgICBsaW1pdGVkID0gWwog
ICAgICAgIHJvdwogICAgICAgIGZvciByb3cgaW4gdXNlcnMKICAgICAgICBpZiBub3Qgcm93WyJp
c19hZG1pbiJdCiAgICAgICAgYW5kIHJvd1sidHVpY19wb3J0Il0KICAgICAgICBhbmQgKCJkb3du
X21icHMiIGluIHJvdy5rZXlzKCkgYW5kIGludChyb3dbImRvd25fbWJwcyJdKSA+IDApCiAgICBd
CiAgICBpZiBub3QgbGltaXRlZDoKICAgICAgICByZW1vdmVfdHVpY190Y19saW1pdHMoKQogICAg
ICAgIHJldHVybgogICAgaWZhY2UgPSBkZWZhdWx0X25ldHdvcmtfaW50ZXJmYWNlKCkKICAgIGlm
IG5vdCBpZmFjZSBvciBub3QgY29tbWFuZF9leGlzdHMoInRjIik6CiAgICAgICAgcmV0dXJuCiAg
ICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgIGlmIG5vdCBj
b21tYW5kX2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBpZiBydW4o
W3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLU4iLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxz
ZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUi
LCAiLUYiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiBydW4oW3Rv
b2wsICItdCIsICJtYW5nbGUiLCAiLUMiLCAiT1VUUFVUIiwgIi1qIiwgVENfTUFOR0xFX0NIQUlO
XSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFt0b29sLCAi
LXQiLCAibWFuZ2xlIiwgIi1JIiwgIk9VVFBVVCIsICIxIiwgIi1qIiwgVENfTUFOR0xFX0NIQUlO
XSwgY2hlY2s9RmFsc2UpCiAgICAgICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZShsaW1pdGVk
KToKICAgICAgICAgICAgbWFya19oZXggPSBmIjB4e1RDX01BUktfQkFTRSArIGlkeDp4fSIKICAg
ICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgWwogICAgICAgICAgICAgICAgICAgIHRvb2ws
ICItdCIsICJtYW5nbGUiLCAiLUEiLCBUQ19NQU5HTEVfQ0hBSU4sCiAgICAgICAgICAgICAgICAg
ICAgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHJvd1sidHVpY19wb3J0Il0pLAogICAgICAg
ICAgICAgICAgICAgICItaiIsICJNQVJLIiwgIi0tc2V0LW1hcmsiLCBtYXJrX2hleCwKICAgICAg
ICAgICAgICAgIF0sCiAgICAgICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgKQog
ICAgcnVuKFsidGMiLCAicWRpc2MiLCAiZGVsIiwgImRldiIsIGlmYWNlLCAicm9vdCJdLCBjaGVj
az1GYWxzZSkKICAgIGlmIHJ1bihbInRjIiwgInFkaXNjIiwgImFkZCIsICJkZXYiLCBpZmFjZSwg
InJvb3QiLCAiaGFuZGxlIiwgIjE6IiwgImh0YiIsICJkZWZhdWx0IiwgIjEiXSwgY2hlY2s9RmFs
c2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICByZW1vdmVfdHVpY190Y19saW1pdHMoKQogICAg
ICAgIHJldHVybgogICAgcnVuKFsidGMiLCAiY2xhc3MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAi
cGFyZW50IiwgIjE6IiwgImNsYXNzaWQiLCAiMToxIiwgImh0YiIsICJyYXRlIiwgIjEwZ2JpdCIs
ICJjZWlsIiwgIjEwZ2JpdCJdLCBjaGVjaz1GYWxzZSkKICAgIGZvciBpZHgsIHJvdyBpbiBlbnVt
ZXJhdGUobGltaXRlZCk6CiAgICAgICAgZG93bl9tYnBzID0gaW50KHJvd1siZG93bl9tYnBzIl0p
CiAgICAgICAgY2xhc3NfaWQgPSBmIjE6ezB4MTAgKyBpZHg6eH0iCiAgICAgICAgbWFya19oZXgg
PSBmIjB4e1RDX01BUktfQkFTRSArIGlkeDp4fSIKICAgICAgICByYXRlID0gZiJ7ZG93bl9tYnBz
fW1iaXQiCiAgICAgICAgcnVuKAogICAgICAgICAgICBbCiAgICAgICAgICAgICAgICAidGMiLCAi
Y2xhc3MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6IiwKICAgICAgICAgICAg
ICAgICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAicmF0ZSIsIHJhdGUsICJjZWlsIiwgcmF0
ZSwKICAgICAgICAgICAgXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQogICAg
ICAgIHJ1bigKICAgICAgICAgICAgWwogICAgICAgICAgICAgICAgInRjIiwgImZpbHRlciIsICJh
ZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToiLAogICAgICAgICAgICAgICAgInByb3Rv
Y29sIiwgImFsbCIsICJwcmlvIiwgIjEiLCAiaGFuZGxlIiwgbWFya19oZXgsCiAgICAgICAgICAg
ICAgICAiZnciLCAiZmxvd2lkIiwgY2xhc3NfaWQsCiAgICAgICAgICAgIF0sCiAgICAgICAgICAg
IGNoZWNrPUZhbHNlLAogICAgICAgICkKCgpzeW5jX3R1aWNfdGNfbGltaXRzID0gc3luY19xb3Nf
YW5kX3RjX2xpbWl0cwoKCmRlZiByZWFkX2NvdW50ZXJzKCkgLT4gdHVwbGVbZGljdFtpbnQsIGRp
Y3Rbc3RyLCBpbnRdXSwgc2V0W3R1cGxlW2ludCwgc3RyXV1dOgogICAgZ2xvYmFsIF9sYXN0X2Zh
bWlseV9jb3VudGVycwogICAgdG90YWxzOiBkaWN0W2ludCwgZGljdFtzdHIsIGludF1dID0ge30K
ICAgIGZhbWlseV90b3RhbHM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQogICAgc2Vl
bjogc2V0W3R1cGxlW2ludCwgc3RyXV0gPSBzZXQoKQogICAgcGF0dGVybiA9IHJlLmNvbXBpbGUo
ciJeXFtbMC05XSs6KFswLTldKylcXS4qLS1jb21tZW50XHMrXCI/U0JVOihbMC05XSspOih1cHxk
b3duKVwiPyIpCiAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzLXNhdmUiLCAiaXA2dGFibGVzLXNh
dmUiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAgIGNv
bnRpbnVlCiAgICAgICAgZmFtaWx5ID0gInY0IiBpZiB0b29sID09ICJpcHRhYmxlcy1zYXZlIiBl
bHNlICJ2NiIKICAgICAgICByZXN1bHQgPSBydW4oW3Rvb2wsICItYyIsICItdCIsICJmaWx0ZXIi
XSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgICAgICBmb3IgbGluZSBpbiByZXN1bHQu
c3Rkb3V0LnNwbGl0bGluZXMoKToKICAgICAgICAgICAgbWF0Y2ggPSBwYXR0ZXJuLnNlYXJjaChs
aW5lKQogICAgICAgICAgICBpZiBub3QgbWF0Y2g6CiAgICAgICAgICAgICAgICBjb250aW51ZQog
ICAgICAgICAgICBjb3VudCwgdXNlcl9pZCwgZGlyZWN0aW9uID0gaW50KG1hdGNoLmdyb3VwKDEp
KSwgaW50KG1hdGNoLmdyb3VwKDIpKSwgbWF0Y2guZ3JvdXAoMykKICAgICAgICAgICAgdG90YWxz
LnNldGRlZmF1bHQodXNlcl9pZCwgeyJ1cCI6IDAsICJkb3duIjogMH0pW2RpcmVjdGlvbl0gKz0g
Y291bnQKICAgICAgICAgICAgZmFtaWx5X3RvdGFscy5zZXRkZWZhdWx0KHVzZXJfaWQsIHsidjQi
OiAwLCAidjYiOiAwfSlbZmFtaWx5XSArPSBjb3VudAogICAgICAgICAgICBzZWVuLmFkZCgodXNl
cl9pZCwgZGlyZWN0aW9uKSkKICAgIF9sYXN0X2ZhbWlseV9jb3VudGVycyA9IGZhbWlseV90b3Rh
bHMKICAgIHJldHVybiB0b3RhbHMsIHNlZW4KCgpkZWYgdXBkYXRlX2FjY2Vzc19zdGFja3MoCiAg
ICBmYW1pbHlfY291bnRlcnM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0sCiAgICB1c2VyX2lk
czogbGlzdFtpbnRdLAogICAgbm93OiBmbG9hdCB8IE5vbmUgPSBOb25lLAopIC0+IE5vbmU6CiAg
ICBtb21lbnQgPSB0aW1lLm1vbm90b25pYygpIGlmIG5vdyBpcyBOb25lIGVsc2Ugbm93CiAgICBj
dXRvZmYgPSBtb21lbnQgLSBTVEFDS19XSU5ET1dfU0VDT05EUwogICAgZm9yIHVpZCBpbiB1c2Vy
X2lkczoKICAgICAgICBjdXIgPSBmYW1pbHlfY291bnRlcnMuZ2V0KHVpZCwgeyJ2NCI6IDAsICJ2
NiI6IDB9KQogICAgICAgIGN1cl92NCA9IGludChjdXIuZ2V0KCJ2NCIsIDApKQogICAgICAgIGN1
cl92NiA9IGludChjdXIuZ2V0KCJ2NiIsIDApKQogICAgICAgIHByZXYgPSBfc3RhY2tfcHJldl9j
b3VudGVycy5nZXQodWlkKQogICAgICAgIGlmIHByZXYgaXMgbm90IE5vbmU6CiAgICAgICAgICAg
IGR2NCA9IGN1cl92NCAtIHByZXZbInY0Il0gaWYgY3VyX3Y0ID49IHByZXZbInY0Il0gZWxzZSBj
dXJfdjQKICAgICAgICAgICAgZHY2ID0gY3VyX3Y2IC0gcHJldlsidjYiXSBpZiBjdXJfdjYgPj0g
cHJldlsidjYiXSBlbHNlIGN1cl92NgogICAgICAgIGVsc2U6CiAgICAgICAgICAgIGR2NCA9IGN1
cl92NAogICAgICAgICAgICBkdjYgPSBjdXJfdjYKICAgICAgICBfc3RhY2tfcHJldl9jb3VudGVy
c1t1aWRdID0geyJ2NCI6IGN1cl92NCwgInY2IjogY3VyX3Y2fQogICAgICAgIGVudHJpZXMgPSBb
aXRlbSBmb3IgaXRlbSBpbiBfc3RhY2tfd2luZG93LmdldCh1aWQsIFtdKSBpZiBpdGVtWzBdID49
IGN1dG9mZl0KICAgICAgICBpZiBkdjQgPiAwIG9yIGR2NiA+IDA6CiAgICAgICAgICAgIGVudHJp
ZXMuYXBwZW5kKChtb21lbnQsIGR2NCwgZHY2KSkKICAgICAgICBfc3RhY2tfd2luZG93W3VpZF0g
PSBlbnRyaWVzCiAgICAgICAgc3VtX3Y0ID0gc3VtKGl0ZW1bMV0gZm9yIGl0ZW0gaW4gZW50cmll
cykKICAgICAgICBzdW1fdjYgPSBzdW0oaXRlbVsyXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAg
ICAgIGlmIHN1bV92NCA+IDAgYW5kIHN1bV92NiA+IDA6CiAgICAgICAgICAgIF9sYXN0X2FjY2Vz
c19zdGFja1t1aWRdID0gImR1YWwiCiAgICAgICAgZWxpZiBzdW1fdjYgPiAwOgogICAgICAgICAg
ICBfbGFzdF9hY2Nlc3Nfc3RhY2tbdWlkXSA9ICJpcHY2IgogICAgICAgIGVsaWYgc3VtX3Y0ID4g
MDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0gPSAiaXB2NCIKCgpkZWYgZ2V0
X3VzZXJfYWNjZXNzX3N0YWNrKHVzZXJfaWQ6IGludCwgbm93OiBmbG9hdCB8IE5vbmUgPSBOb25l
KSAtPiB0dXBsZVtzdHIsIHN0cl06CiAgICBtb21lbnQgPSB0aW1lLm1vbm90b25pYygpIGlmIG5v
dyBpcyBOb25lIGVsc2Ugbm93CiAgICBjdXRvZmYgPSBtb21lbnQgLSBTVEFDS19XSU5ET1dfU0VD
T05EUwogICAgZW50cmllcyA9IFtpdGVtIGZvciBpdGVtIGluIF9zdGFja193aW5kb3cuZ2V0KHVz
ZXJfaWQsIFtdKSBpZiBpdGVtWzBdID49IGN1dG9mZl0KICAgIGlmIHVzZXJfaWQgaW4gX3N0YWNr
X3dpbmRvdzoKICAgICAgICBfc3RhY2tfd2luZG93W3VzZXJfaWRdID0gZW50cmllcwogICAgc3Vt
X3Y0ID0gc3VtKGl0ZW1bMV0gZm9yIGl0ZW0gaW4gZW50cmllcykKICAgIHN1bV92NiA9IHN1bShp
dGVtWzJdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICBpZiBzdW1fdjQgPiAwIGFuZCBzdW1fdjYg
PiAwOgogICAgICAgIHN0YWNrID0gImR1YWwiCiAgICBlbGlmIHN1bV92NiA+IDA6CiAgICAgICAg
c3RhY2sgPSAiaXB2NiIKICAgIGVsaWYgc3VtX3Y0ID4gMDoKICAgICAgICBzdGFjayA9ICJpcHY0
IgogICAgZWxzZToKICAgICAgICBzdGFjayA9ICJpZGxlIgogICAgcmV0dXJuIHN0YWNrLCBfbGFz
dF9hY2Nlc3Nfc3RhY2suZ2V0KHVzZXJfaWQsICIiKQoKCmRlZiByb2xsb3Zlcl9tb250aGx5X3Vz
YWdlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gdHVwbGVbYm9vbCwgYm9vbF06CiAgICAi
IiJSZXNldCBtb250aGx5IHVzYWdlIG9uY2Ugd2hlbiB0aGUgVVRDKzggYmlsbGluZyBjeWNsZSBj
aGFuZ2VzLgoKICAgIFJldHVybnMgKHJvbGxlZF9vdmVyLCB1c2Vyc19zdGF0ZV9jaGFuZ2VkKS4K
ICAgICIiIgogICAgY3VycmVudCA9IGN1cnJlbnRfYmlsbGluZ19jeWNsZShjb25uKQogICAgcm93
ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdmFsdWUgRlJPTSBtZXRhIFdIRVJFIGtleT0/IiwgKFRS
QUZGSUNfTU9OVEhfTUVUQV9LRVksKSkuZmV0Y2hvbmUoKQogICAgcHJldmlvdXMgPSByb3dbInZh
bHVlIl0gaWYgcm93IGlzIG5vdCBOb25lIGVsc2UgY3VycmVudAogICAgaWYgcHJldmlvdXMgPT0g
Y3VycmVudDoKICAgICAgICByZXR1cm4gRmFsc2UsIEZhbHNlCiAgICBzdGFtcCA9IG5vd19pc28o
KQogICAgdG9kYXkgPSB0b2RheV9jbl9zdHIoKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICIi
IlVQREFURSB1c2VycyBTRVQgdXBsb2FkX2J5dGVzPTAsZG93bmxvYWRfYnl0ZXM9MCwKICAgICAg
ICAgICBsYXN0X3VwbG9hZF9jb3VudGVyPTAsbGFzdF9kb3dubG9hZF9jb3VudGVyPTAsdXBkYXRl
ZF9hdD0/IiIiLAogICAgICAgIChzdGFtcCwpLAogICAgKQogICAgIyBBdXRvLXJlZW5hYmxlIE9O
TFkgbm9uLWFkbWluIHVzZXJzIGRpc2FibGVkIGR1ZSB0byBxdW90YSB3aG8gYXJlIG5vdCBleHBp
cmVkLgogICAgY3Vyc29yID0gY29ubi5leGVjdXRlKAogICAgICAgICIiIlVQREFURSB1c2VycyBT
RVQgZW5hYmxlZD0xLCBkaXNhYmxlZF9yZWFzb249JycsIHVwZGF0ZWRfYXQ9PwogICAgICAgICAg
IFdIRVJFIGlzX2FkbWluPTAgQU5EIGVuYWJsZWQ9MCBBTkQgZGlzYWJsZWRfcmVhc29uPSdxdW90
YScKICAgICAgICAgICAgIEFORCAoZXhwaXJlc19hdD0nJyBPUiBleHBpcmVzX2F0Pj0/KSIiIiwK
ICAgICAgICAoc3RhbXAsIHRvZGF5KSwKICAgICkKICAgIHJlZW5hYmxlZCA9IGN1cnNvci5yb3dj
b3VudCA+IDAKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXks
dmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRF
IFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFRSQUZGSUNfTU9OVEhfTUVUQV9L
RVksIGN1cnJlbnQpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgc3luY19jb3VudGVyX3J1
bGVzKGNvbm4pCiAgICByZXR1cm4gVHJ1ZSwgcmVlbmFibGVkCgoKZGVmIGVuZm9yY2VfdXNlcl9w
b2xpY2llcyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHR1cGxlW2Jvb2wsIGxpc3RbaW50
XV06CiAgICAiIiJFbmZvcmNlIGV4cGlyeSBhbmQgb3Zlci1xdW90YSBhdXRvLWRpc2FibGUgcG9s
aWNpZXMgb24gbm9uLWFkbWluIHVzZXJzLiIiIgogICAgdG9kYXkgPSB0b2RheV9jbl9zdHIoKQog
ICAgYXV0b19kaXNhYmxlID0gYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubikKICAgIHN0YW1w
ID0gbm93X2lzbygpCiAgICBjaGFuZ2VkID0gRmFsc2UKICAgIHJlbW92ZWRfcG9ydHM6IGxpc3Rb
aW50XSA9IFtdCiAgICBmb3Igcm93IGluIGFsbF91c2Vycyhjb25uKToKICAgICAgICBpZiByb3db
ImlzX2FkbWluIl0gb3Igbm90IHJvd1siZW5hYmxlZCJdOgogICAgICAgICAgICBjb250aW51ZQog
ICAgICAgIGlmIGlzX3VzZXJfZXhwaXJlZChyb3csIHRvZGF5KToKICAgICAgICAgICAgY29ubi5l
eGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0wLCBkaXNh
YmxlZF9yZWFzb249J2V4cGlyZWQnLCB1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAg
ICAgICAgICAoc3RhbXAsIHJvd1siaWQiXSksCiAgICAgICAgICAgICkKICAgICAgICAgICAgY2hh
bmdlZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5leHRlbmQodXNlcl9wb3J0cyhy
b3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkKICAgICAgICAgICAgY29udGludWUKICAgICAg
ICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAg
ICAgIGlmIGF1dG9fZGlzYWJsZSBhbmQgcm93WyJxdW90YV9ieXRlcyJdID4gMCBhbmQgdXNlZCA+
PSByb3dbInF1b3RhX2J5dGVzIl06CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAg
ICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGVuYWJsZWQ9MCwgZGlzYWJsZWRfcmVhc29uPSdxdW90
YScsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgIChzdGFtcCwgcm93
WyJpZCJdKSwKICAgICAgICAgICAgKQogICAgICAgICAgICBjaGFuZ2VkID0gVHJ1ZQogICAgICAg
ICAgICByZW1vdmVkX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90
dWljPVRydWUpKQogICAgaWYgY2hhbmdlZDoKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1
cm4gY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cwoKCmRlZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uLCByb3c6IHNxbGl0ZTMuUm93KSAtPiBib29sOgogICAgIiIiQXV0
by1yZWVuYWJsZSBhIHVzZXIgZGlzYWJsZWQgYnkgcXVvdGEvZXhwaXJ5IG9uY2UgdGhlIGJsb2Nr
aW5nIGNvbmRpdGlvbiBpcyByZXNvbHZlZC4iIiIKICAgIGlmIHJvd1siaXNfYWRtaW4iXSBvciBy
b3dbImVuYWJsZWQiXToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHJlYXNvbiA9IHJvd1siZGlz
YWJsZWRfcmVhc29uIl0KICAgIGlmIHJlYXNvbiBub3QgaW4geyJxdW90YSIsICJleHBpcmVkIn06
CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiBpc191c2VyX2V4cGlyZWQocm93KToKICAgICAg
ICByZXR1cm4gRmFsc2UKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJkb3du
bG9hZF9ieXRlcyJdCiAgICBvdmVyX3F1b3RhID0gcm93WyJxdW90YV9ieXRlcyJdID4gMCBhbmQg
dXNlZCA+PSByb3dbInF1b3RhX2J5dGVzIl0KICAgIGlmIHJlYXNvbiA9PSAicXVvdGEiIGFuZCBv
dmVyX3F1b3RhOgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgcmVhc29uID09ICJleHBpcmVk
IiBhbmQgYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubikgYW5kIG92ZXJfcXVvdGE6CiAgICAg
ICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBkaXNhYmxlZF9y
ZWFzb249J3F1b3RhJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAobm93
X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAg
ICAgcmV0dXJuIEZhbHNlCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlVQREFURSB1c2VycyBT
RVQgZW5hYmxlZD0xLCBkaXNhYmxlZF9yZWFzb249JycsIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/
IiwKICAgICAgICAobm93X2lzbygpLCByb3dbImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQo
KQogICAgcmV0dXJuIFRydWUKCgpkZWYgY29sbGVjdF91c2FnZSgKICAgIGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgKiwgcmVuZGVyOiBib29sID0gVHJ1ZSwgZW5mb3JjZV9wb2xpY3k6IGJvb2wg
PSBUcnVlCikgLT4gTm9uZToKICAgIHN0YXRlX2NoYW5nZWQgPSBGYWxzZQogICAgcmVtb3ZlZF9w
b3J0czogbGlzdFtpbnRdID0gW10KICAgIGlmIGVuZm9yY2VfcG9saWN5OgogICAgICAgIF9yb2xs
ZWRfb3ZlciwgcmVlbmFibGVkID0gcm9sbG92ZXJfbW9udGhseV91c2FnZShjb25uKQogICAgICAg
IGlmIHJlZW5hYmxlZDoKICAgICAgICAgICAgc3RhdGVfY2hhbmdlZCA9IFRydWUKICAgIGNvdW50
ZXJzLCBzZWVuID0gcmVhZF9jb3VudGVycygpCiAgICB1c2VycyA9IGFjdGl2ZV91c2Vycyhjb25u
KQogICAgdXBkYXRlX2FjY2Vzc19zdGFja3MoX2xhc3RfZmFtaWx5X2NvdW50ZXJzLCBbaW50KHJv
d1siaWQiXSkgZm9yIHJvdyBpbiB1c2Vyc10pCiAgICB3cm90ZV91c2FnZSA9IEZhbHNlCiAgICB0
b2RheV9jbiA9IHRvZGF5X2NuX3N0cigpCiAgICBmb3Igcm93IGluIHVzZXJzOgogICAgICAgIGN1
cnJlbnQgPSBjb3VudGVycy5nZXQocm93WyJpZCJdLCB7InVwIjogMCwgImRvd24iOiAwfSkKICAg
ICAgICBvbGRfdXAgPSByb3dbImxhc3RfdXBsb2FkX2NvdW50ZXIiXQogICAgICAgIG9sZF9kb3du
ID0gcm93WyJsYXN0X2Rvd25sb2FkX2NvdW50ZXIiXQogICAgICAgIGRlbHRhX3VwID0gY3VycmVu
dFsidXAiXSAtIG9sZF91cCBpZiBjdXJyZW50WyJ1cCJdID49IG9sZF91cCBlbHNlIGN1cnJlbnRb
InVwIl0KICAgICAgICBkZWx0YV9kb3duID0gY3VycmVudFsiZG93biJdIC0gb2xkX2Rvd24gaWYg
Y3VycmVudFsiZG93biJdID49IG9sZF9kb3duIGVsc2UgY3VycmVudFsiZG93biJdCiAgICAgICAg
aWYgZGVsdGFfdXAgPT0gMCBhbmQgZGVsdGFfZG93biA9PSAwIGFuZCBjdXJyZW50WyJ1cCJdID09
IG9sZF91cCBhbmQgY3VycmVudFsiZG93biJdID09IG9sZF9kb3duOgogICAgICAgICAgICBjb250
aW51ZQogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNF
VCB1cGxvYWRfYnl0ZXM9dXBsb2FkX2J5dGVzKz8sIGRvd25sb2FkX2J5dGVzPWRvd25sb2FkX2J5
dGVzKz8sCiAgICAgICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9PywgbGFzdF9kb3dubG9h
ZF9jb3VudGVyPT8sIHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiIiLAogICAgICAgICAgICAoZGVs
dGFfdXAsIGRlbHRhX2Rvd24sIGN1cnJlbnRbInVwIl0sIGN1cnJlbnRbImRvd24iXSwgbm93X2lz
bygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBpZiBkZWx0YV91cCA+IDAgb3IgZGVs
dGFfZG93biA+IDA6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICIi
IklOU0VSVCBJTlRPIGRhaWx5X3VzYWdlKGRheSwgdXNlcl9pZCwgdXBsb2FkX2J5dGVzLCBkb3du
bG9hZF9ieXRlcykKICAgICAgICAgICAgICAgICAgIFZBTFVFUyAoPywgPywgPywgPykKICAgICAg
ICAgICAgICAgICAgIE9OIENPTkZMSUNUKGRheSwgdXNlcl9pZCkgRE8gVVBEQVRFIFNFVAogICAg
ICAgICAgICAgICAgICAgICAgIHVwbG9hZF9ieXRlcyA9IHVwbG9hZF9ieXRlcyArIGV4Y2x1ZGVk
LnVwbG9hZF9ieXRlcywKICAgICAgICAgICAgICAgICAgICAgICBkb3dubG9hZF9ieXRlcyA9IGRv
d25sb2FkX2J5dGVzICsgZXhjbHVkZWQuZG93bmxvYWRfYnl0ZXMiIiIsCiAgICAgICAgICAgICAg
ICAodG9kYXlfY24sIHJvd1siaWQiXSwgZGVsdGFfdXAsIGRlbHRhX2Rvd24pLAogICAgICAgICAg
ICApCiAgICAgICAgd3JvdGVfdXNhZ2UgPSBUcnVlCiAgICBpZiB3cm90ZV91c2FnZToKICAgICAg
ICBjb25uLmNvbW1pdCgpCiAgICBpZiBlbmZvcmNlX3BvbGljeToKICAgICAgICBjdXRvZmZfZGF5
ID0gKAogICAgICAgICAgICBkdC5kYXRlLmZyb21pc29mb3JtYXQodG9kYXlfY24pIC0gZHQudGlt
ZWRlbHRhKGRheXM9REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVMpCiAgICAgICAgKS5pc29mb3Jt
YXQoKQogICAgICAgIHBydW5lZCA9IGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gZGFpbHlfdXNh
Z2UgV0hFUkUgZGF5IDwgPyIsIChjdXRvZmZfZGF5LCkpCiAgICAgICAgaWYgcHJ1bmVkLnJvd2Nv
dW50ID4gMDoKICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAgIGV4cGVjdGVkID0geyhy
b3dbImlkIl0sIGRpcmVjdGlvbikgZm9yIHJvdyBpbiB1c2VycyBmb3IgZGlyZWN0aW9uIGluICgi
dXAiLCAiZG93biIpfQogICAgICAgIGlmIG5vdCBleHBlY3RlZC5pc3N1YnNldChzZWVuKToKICAg
ICAgICAgICAgZm9yIHJvdyBpbiB1c2VyczoKICAgICAgICAgICAgICAgIGZvciBwb3J0IGluIHVz
ZXJfcG9ydHMocm93KToKICAgICAgICAgICAgICAgICAgICBmaXJld2FsbF9vcGVuKHBvcnQpCiAg
ICAgICAgICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAgICAgICAgICBzeW5jX3Fvc19h
bmRfdGNfbGltaXRzKGNvbm4pCiAgICAgICAgcG9saWN5X2NoYW5nZWQsIHBvbGljeV9yZW1vdmVk
X3BvcnRzID0gZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAgaWYgcG9saWN5X2No
YW5nZWQ6CiAgICAgICAgICAgIHN0YXRlX2NoYW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJlbW92
ZWRfcG9ydHMuZXh0ZW5kKHBvbGljeV9yZW1vdmVkX3BvcnRzKQogICAgaWYgc3RhdGVfY2hhbmdl
ZDoKICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0
cyBvciBOb25lKQogICAgZWxpZiByZW5kZXIgYW5kIGFsbF91c2Vycyhjb25uKToKICAgICAgICBy
ZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQoKCl9yZWxvYWRfbG9jYWwgPSB0aHJlYWRpbmcubG9j
YWwoKQpfcmVsb2FkX3RpbWVyX2xvY2sgPSB0aHJlYWRpbmcuTG9jaygpCl9yZWxvYWRfdGltZXI6
IHRocmVhZGluZy5UaW1lciB8IE5vbmUgPSBOb25lCgoKZGVmIHJlbG9hZF9zaW5nX2JveCgpIC0+
IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAgaWYgY29tbWFuZF9leGlz
dHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJlc3VsdCA9IHJ1bihbInN5c3RlbWN0bCIsICJyZWxv
YWQiLCAic2luZy1ib3giXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNv
ZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsic3lzdGVtY3RsIiwgInJlc3RhcnQiLCAic2luZy1i
b3giXSkKICAgIGVsc2U6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsicmMtc2VydmljZSIsICJzaW5n
LWJveCIsICJyZWxvYWQiXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgaWYgcmVzdWx0LnJldHVybmNv
ZGUgIT0gMDoKICAgICAgICAgICAgcnVuKFsicmMtc2VydmljZSIsICJzaW5nLWJveCIsICJyZXN0
YXJ0Il0pCgoKZGVmIHNjaGVkdWxlX2RlZmVycmVkX3NpbmdfYm94X3JlbG9hZChkZWxheV9zZWNv
bmRzOiBmbG9hdCA9IDAuMzUpIC0+IE5vbmU6CiAgICAiIiJSZWxvYWQgc2luZy1ib3ggc2hvcnRs
eSBhZnRlciBIVFRQIHJlc3BvbnNlIGZpbmlzaGVzIGZsdXNoaW5nLgoKICAgIFdoZW4gYW4gYWRt
aW5pc3RyYXRvciBhY2Nlc3NlcyB0aGUgd2ViIGNvbnNvbGUgdGhyb3VnaCB0aGUgVlBTJ3Mgb3du
IHByb3h5LAogICAgcmVsb2FkaW5nIHNpbmctYm94IHN5bmNocm9ub3VzbHkgaW5zaWRlIGEgd3Jp
dGUgaGFuZGxlciBkcm9wcyB0aGUgaW4tZmxpZ2h0CiAgICBIVFRQIHJlc3BvbnNlIGFuZCBjYXVz
ZXMgdGhlIGJyb3dzZXIvcHJveHkgdG8gdHJhbnNwYXJlbnRseSByZXBsYXkgUE9TVC9ERUxFVEUK
ICAgIHJlcXVlc3RzIChtYW5pZmVzdGluZyBhcyBzcHVyaW91cyA0MDkvNDA0IGVycm9ycykuCiAg
ICAiIiIKICAgIGdsb2JhbCBfcmVsb2FkX3RpbWVyCiAgICBpZiBEUllfUlVOOgogICAgICAgIHJl
dHVybgoKICAgIGRlZiBfcnVuX3JlbG9hZCgpIC0+IE5vbmU6CiAgICAgICAgZ2xvYmFsIF9yZWxv
YWRfdGltZXIKICAgICAgICB3aXRoIF9yZWxvYWRfdGltZXJfbG9jazoKICAgICAgICAgICAgX3Jl
bG9hZF90aW1lciA9IE5vbmUKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19s
b2NrKCk6CiAgICAgICAgICAgICAgICByZWxvYWRfc2luZ19ib3goKQogICAgICAgIGV4Y2VwdCBF
eGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKCiAgICB3aXRoIF9yZWxvYWRfdGltZXJfbG9jazoK
ICAgICAgICBpZiBfcmVsb2FkX3RpbWVyIGlzIG5vdCBOb25lOgogICAgICAgICAgICBfcmVsb2Fk
X3RpbWVyLmNhbmNlbCgpCiAgICAgICAgdGltZXIgPSB0aHJlYWRpbmcuVGltZXIoZGVsYXlfc2Vj
b25kcywgX3J1bl9yZWxvYWQpCiAgICAgICAgdGltZXIuZGFlbW9uID0gVHJ1ZQogICAgICAgIF9y
ZWxvYWRfdGltZXIgPSB0aW1lcgogICAgICAgIHRpbWVyLnN0YXJ0KCkKCgpkZWYgdmFsaWRhdGVf
YW5kX3JlbG9hZCgpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAg
cmVzdWx0ID0gcnVuKFtzdHIoU0lOR19CT1gpLCAiY2hlY2siLCAiLUMiLCBzdHIoQ09ORl9ESVIp
XSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9
IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYic2luZy1ib3gg6YWN572u5qOA5p+l5aSx
6LSl77yaXG57cmVzdWx0LnN0ZGVyci5zdHJpcCgpfSIpCiAgICBpZiBnZXRhdHRyKF9yZWxvYWRf
bG9jYWwsICJkZWZlciIsIEZhbHNlKToKICAgICAgICBfcmVsb2FkX2xvY2FsLnBlbmRpbmcgPSBU
cnVlCiAgICAgICAgcmV0dXJuCiAgICByZWxvYWRfc2luZ19ib3goKQoKCmRlZiBhcHBseV9ydW50
aW1lKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRdIHwg
Tm9uZSA9IE5vbmUpIC0+IE5vbmU6CiAgICBlbnN1cmVfdHVpY19wb3J0cyhjb25uKQogICAgcmVu
ZGVyX2luYm91bmRzKGNvbm4pCiAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgdmFs
aWRhdGVfYW5kX3JlbG9hZCgpCiAgICBmb3IgcG9ydCBpbiByZW1vdmVkX3BvcnRzIG9yIFtdOgog
ICAgICAgIGZpcmV3YWxsX2Nsb3NlKHBvcnQpCiAgICBmb3Igcm93IGluIGFjdGl2ZV91c2Vycyhj
b25uKToKICAgICAgICBmb3IgcG9ydCBpbiB1c2VyX3BvcnRzKHJvdyk6CiAgICAgICAgICAgIGZp
cmV3YWxsX29wZW4ocG9ydCkKICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAgc3luY19x
b3NfYW5kX3RjX2xpbWl0cyhjb25uKQoKCmRlZiBnZXRfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5l
Y3Rpb24sIHVzZXJuYW1lOiBzdHIpIC0+IHNxbGl0ZTMuUm93OgogICAgcm93ID0gY29ubi5leGVj
dXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSku
ZmV0Y2hvbmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KGYi55So5oi35LiN5a2Y5Zyo77yae3VzZXJuYW1lfSIpCiAgICByZXR1cm4gcm93CgoKZGVmIHVz
ZXJfbGluayhyb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAgICByZXR1cm4gZiJ7c3Vic2NyaXB0
aW9uX2Jhc2VfdXJsKCl9L3VzZXIve3Jvd1sndG9rZW4nXX0vY2xhc2gtY2FtcHVzLWZyZWUiCgoK
QURNSU5fTE9HSU5fVFRMX1NFQ09ORFMgPSAzMDAKQURNSU5fU0VTU0lPTl9UVExfU0VDT05EUyA9
IDMwICogODY0MDAKQURNSU5fU0VTU0lPTl9DT09LSUUgPSAic2JfYWRtaW5fc2Vzc2lvbiIKCgpk
ZWYgYWRtaW5fcGFnZV9saW5rKF9yb3c6IHNxbGl0ZTMuUm93IHwgTm9uZSA9IE5vbmUpIC0+IHN0
cjoKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vYWRtaW4iCgoKZGVmIGNy
ZWF0ZV9hZG1pbl9sb2dpbl90b2tlbihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHR0bF9zZWNv
bmRzOiBpbnQgPSBBRE1JTl9MT0dJTl9UVExfU0VDT05EUykgLT4gc3RyOgogICAgbm93X3RzID0g
aW50KHRpbWUudGltZSgpKQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9sb2dp
bl90b2tlbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/IiwgKG5vd190cywpKQogICAgdG9rZW4gPSBz
ZWNyZXRzLnRva2VuX2hleCgzMikKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElO
VE8gYWRtaW5fbG9naW5fdG9rZW5zKHRva2VuLCBleHBpcmVzX2F0LCBjcmVhdGVkX2F0KSBWQUxV
RVMgKD8sID8sID8pIiwKICAgICAgICAodG9rZW4sIG5vd190cyArIHR0bF9zZWNvbmRzLCBub3df
aXNvKCkpLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgcmV0dXJuIHRva2VuCgoKZGVmIGNv
bnN1bWVfYWRtaW5fbG9naW5fdG9rZW4oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB0b2tlbjog
c3RyKSAtPiBzdHIgfCBOb25lOgogICAgaWYgbm90IFRPS0VOX1JFLmZ1bGxtYXRjaCh0b2tlbik6
CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIG5vd190cyA9IGludCh0aW1lLnRpbWUoKSkKICAgIGNv
bm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9naW5fdG9rZW5zIFdIRVJFIGV4cGlyZXNf
YXQgPD0gPyIsIChub3dfdHMsKSkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5f
c2Vzc2lvbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/IiwgKG5vd190cywpKQogICAgcm93ID0gY29u
bi5leGVjdXRlKAogICAgICAgICJTRUxFQ1QgdG9rZW4gRlJPTSBhZG1pbl9sb2dpbl90b2tlbnMg
V0hFUkUgdG9rZW49PyBBTkQgZXhwaXJlc19hdCA+ID8iLAogICAgICAgICh0b2tlbiwgbm93X3Rz
KSwKICAgICkuZmV0Y2hvbmUoKQogICAgaWYgcm93IGlzIE5vbmU6CiAgICAgICAgY29ubi5jb21t
aXQoKQogICAgICAgIHJldHVybiBOb25lCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIGFk
bWluX2xvZ2luX3Rva2VucyBXSEVSRSB0b2tlbj0/IiwgKHRva2VuLCkpCiAgICBzZXNzaW9uX2lk
ID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VS
VCBJTlRPIGFkbWluX3Nlc3Npb25zKHNlc3Npb25faWQsIGV4cGlyZXNfYXQsIGNyZWF0ZWRfYXQp
IFZBTFVFUyAoPywgPywgPykiLAogICAgICAgIChzZXNzaW9uX2lkLCBub3dfdHMgKyBBRE1JTl9T
RVNTSU9OX1RUTF9TRUNPTkRTLCBub3dfaXNvKCkpLAogICAgKQogICAgY29ubi5jb21taXQoKQog
ICAgcmV0dXJuIHNlc3Npb25faWQKCgpkZWYgaXNfdmFsaWRfYWRtaW5fc2Vzc2lvbihjb25uOiBz
cWxpdGUzLkNvbm5lY3Rpb24sIHNlc3Npb25faWQ6IHN0cikgLT4gYm9vbDoKICAgIGlmIG5vdCBz
ZXNzaW9uX2lkIG9yIG5vdCBUT0tFTl9SRS5mdWxsbWF0Y2goc2Vzc2lvbl9pZCk6CiAgICAgICAg
cmV0dXJuIEZhbHNlCiAgICBub3dfdHMgPSBpbnQodGltZS50aW1lKCkpCiAgICByb3cgPSBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCAxIEZST00gYWRtaW5fc2Vzc2lvbnMgV0hFUkUgc2Vz
c2lvbl9pZD0/IEFORCBleHBpcmVzX2F0ID4gPyIsCiAgICAgICAgKHNlc3Npb25faWQsIG5vd190
cyksCiAgICApLmZldGNob25lKCkKICAgIHJldHVybiByb3cgaXMgbm90IE5vbmUKCgpkZWYgcmV2
b2tlX2FkbWluX3Nlc3Npb24oY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBzZXNzaW9uX2lkOiBz
dHIpIC0+IE5vbmU6CiAgICBpZiBzZXNzaW9uX2lkIGFuZCBUT0tFTl9SRS5mdWxsbWF0Y2goc2Vz
c2lvbl9pZCk6CiAgICAgICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9zZXNzaW9u
cyBXSEVSRSBzZXNzaW9uX2lkPT8iLCAoc2Vzc2lvbl9pZCwpKQogICAgICAgIGNvbm4uY29tbWl0
KCkKCgpkZWYgYWRtaW5fbG9naW5fbGluayhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IHN0
cjoKICAgIHRva2VuID0gY3JlYXRlX2FkbWluX2xvZ2luX3Rva2VuKGNvbm4pCiAgICByZXR1cm4g
ZiJ7c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCl9L2FkbWluL2xvZ2luL3t0b2tlbn0iCgoKZGVmIGNt
ZF9sb2dpbl91cmwoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2UuTmFt
ZXNwYWNlKSAtPiBOb25lOgogICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgdXNlcm5hbWUg
RlJPTSB1c2VycyBXSEVSRSBpc19hZG1pbj0xIE9SREVSIEJZIGlkIExJTUlUIDEiKS5mZXRjaG9u
ZSgpCiAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWwmuac
quWIm+W7uueuoeeQhuWRmOi0puWPt++8jOivt+WFiOi/kOihjCBzYi11c2VyIGFkZCBhZG1pbiAw
44CCIikKICAgIGxvZ2luX3VybCA9IGFkbWluX2xvZ2luX2xpbmsoY29ubikKICAgIHByaW50KGYi
5LiA5qyh5oCn55m75b2V6ZO+5o6l77yINSDliIbpkp/lhoXmnInmlYjvvIzngrnlh7vkuIDmrKHl
jbPkvZzlup/vvInvvJp7bG9naW5fdXJsfSIpCiAgICBwcmludChmIueZu+W9leaIkOWKn+WQjuWb
uuWumuiuv+mXruWcsOWdgO+8iDMwIOWkqeWFjeWvhu+8ie+8mnthZG1pbl9wYWdlX2xpbmsoKX0i
KQoKCmRlZiBjbWRfaW5pdChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJz
ZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAgICBiYXNl
X3Byb3h5X2xpbmVzKCkKICAgIHN1YnNjcmlwdGlvbl9iYXNlX3VybCgpCiAgICBlbnN1cmVfdHVp
Y19wb3J0cyhjb25uKQogICAgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkKICAgIGxvY2tfYmFzZV90
dWljX2luYm91bmQoKQogICAgaWYgbm90IERSWV9SVU4gYW5kIG5vdCBjb21tYW5kX2V4aXN0cygi
aXB0YWJsZXMtc2F2ZSIpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5YiwIGlw
dGFibGVzLXNhdmXvvIzml6Dms5Xov5vooYzmjInnlKjmiLfmtYHph4/nu5/orqHjgIIiKQogICAg
VVNFUlNfRElSLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9k
KFVTRVJTX0RJUiwgMG83MDApCiAgICBpZiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgcmVuZGVy
X2luYm91bmRzKGNvbm4pCiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIGZv
ciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9y
dHMocm93KToKICAgICAgICAgICAgZmlyZXdhbGxfb3Blbihwb3J0KQogICAgc3luY19jb3VudGVy
X3J1bGVzKGNvbm4pCiAgICBzeW5jX3Fvc19hbmRfdGNfbGltaXRzKGNvbm4pCiAgICB2YWxpZGF0
ZV9hbmRfcmVsb2FkKCkKICAgIHByaW50KGYi5aSa55So5oi35pWw5o2u5bqT5bey5bCx57uq77ya
e0RCX1BBVEh9IikKCgpkZWYgY21kX2FkZChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGFyZ3M6
IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlmIG5vdCBVU0VSTkFNRV9SRS5mdWxs
bWF0Y2goYXJncy51c2VybmFtZSk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnlKjmiLfl
kI3lj6rog73ljIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvliJLnur/lkozov57lrZfnrKbvvIzp
lb/luqYgMS0zMuOAgiIpCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4pCiAgICBpc19hZG1pbiA9IDEg
aWYgY29ubi5leGVjdXRlKCJTRUxFQ1QgQ09VTlQoKikgRlJPTSB1c2VycyIpLmZldGNob25lKClb
MF0gPT0gMCBlbHNlIDAKICAgIG5vdGUgPSBwYXJzZV9ub3RlKGdldGF0dHIoYXJncywgIm5vdGUi
LCAiIikpCiAgICBpZiBpc19hZG1pbiBhbmQgbm90IG5vdGU6CiAgICAgICAgbm90ZSA9ICLnrqHn
kIblkZgiCiAgICBleHBpcmVzX2F0ID0gIiIgaWYgaXNfYWRtaW4gZWxzZSBwYXJzZV9leHBpcmVz
X2F0KGdldGF0dHIoYXJncywgImV4cGlyZXNfYXQiLCAiIikpCiAgICBzdWJfbW9kZSA9IHBhcnNl
X3N1Yl9tb2RlKGdldGF0dHIoYXJncywgInN1Yl9tb2RlIiwgImNhbXB1cyIpKQogICAgaWYgaXNf
YWRtaW46CiAgICAgICAgcHJpb3JpdHkgPSAiYWRtaW4iCiAgICAgICAgYXNzaWduZWRfaXBzOiBs
aXN0W3N0cl0gPSBbXQogICAgICAgIGRvd25fbWJwcyA9IDAKICAgICAgICB1cF9tYnBzID0gMAog
ICAgZWxzZToKICAgICAgICBwcmlvcml0eSA9IHBhcnNlX3ByaW9yaXR5KGdldGF0dHIoYXJncywg
InByaW9yaXR5IiwgInN0YW5kYXJkIiksIGlzX2FkbWluPUZhbHNlKQogICAgICAgIGFzc2lnbmVk
X2lwcyA9IHBhcnNlX2Fzc2lnbmVkX2lwcygKICAgICAgICAgICAgZ2V0YXR0cihhcmdzLCAiYXNz
aWduZWRfaXBzIiwgW10pLAogICAgICAgICAgICB2YWxpZGF0ZV9hdmFpbGFibGU9Ym9vbChnZXRh
dHRyKGFyZ3MsICJ2YWxpZGF0ZV9hc3NpZ25lZF9pcHMiLCBGYWxzZSkpLAogICAgICAgICkKICAg
ICAgICBkb3duX21icHMgPSBwYXJzZV9zcGVlZF9tYnBzKGdldGF0dHIoYXJncywgImRvd25fbWJw
cyIsIDApLCAi5LiL6L295LiK6ZmQIikKICAgICAgICB1cF9tYnBzID0gcGFyc2Vfc3BlZWRfbWJw
cyhnZXRhdHRyKGFyZ3MsICJ1cF9tYnBzIiwgMCksICLkuIrkvKDkuIrpmZAiKQogICAgZW5hYmxl
ZCA9IDAgaWYgKG5vdCBpc19hZG1pbiBhbmQgZXhwaXJlc19hdCBhbmQgdG9kYXlfY25fc3RyKCkg
PiBleHBpcmVzX2F0KSBlbHNlIDEKICAgIGRpc2FibGVkX3JlYXNvbiA9ICJleHBpcmVkIiBpZiBl
bmFibGVkID09IDAgZWxzZSAiIgogICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIHRyeToKICAgICAg
ICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIklOU0VSVCBJTlRPIHVzZXJzCiAgICAgICAg
ICAgICAgICh1c2VybmFtZSxpc19hZG1pbix0b2tlbixwYXNzd29yZCxwb3J0LHF1b3RhX2J5dGVz
LGVuYWJsZWQsZGlzYWJsZWRfcmVhc29uLAogICAgICAgICAgICAgICAgbm90ZSxleHBpcmVzX2F0
LHN1Yl9tb2RlLGFzc2lnbmVkX2lwcyxkb3duX21icHMsdXBfbWJwcyxwcmlvcml0eSxjcmVhdGVk
X2F0LHVwZGF0ZWRfYXQpCiAgICAgICAgICAgICAgIFZBTFVFUyAoPyw/LD8sPyw/LD8sPyw/LD8s
Pyw/LD8sPyw/LD8sPyw/KSIiIiwKICAgICAgICAgICAgKAogICAgICAgICAgICAgICAgYXJncy51
c2VybmFtZSwKICAgICAgICAgICAgICAgIGlzX2FkbWluLAogICAgICAgICAgICAgICAgc2VjcmV0
cy50b2tlbl9oZXgoMzIpLAogICAgICAgICAgICAgICAgc2VjcmV0cy50b2tlbl9oZXgoMzIpLAog
ICAgICAgICAgICAgICAgYWxsb2NhdGVfcG9ydChjb25uKSwKICAgICAgICAgICAgICAgIDAgaWYg
aXNfYWRtaW4gZWxzZSBwYXJzZV9xdW90YV9nYihhcmdzLnF1b3RhX2diKSwKICAgICAgICAgICAg
ICAgIGVuYWJsZWQsCiAgICAgICAgICAgICAgICBkaXNhYmxlZF9yZWFzb24sCiAgICAgICAgICAg
ICAgICBub3RlLAogICAgICAgICAgICAgICAgZXhwaXJlc19hdCwKICAgICAgICAgICAgICAgIHN1
Yl9tb2RlLAogICAgICAgICAgICAgICAganNvbi5kdW1wcyhhc3NpZ25lZF9pcHMsIHNlcGFyYXRv
cnM9KCIsIiwgIjoiKSksCiAgICAgICAgICAgICAgICBkb3duX21icHMsCiAgICAgICAgICAgICAg
ICB1cF9tYnBzLAogICAgICAgICAgICAgICAgcHJpb3JpdHksCiAgICAgICAgICAgICAgICBzdGFt
cCwKICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAgICApLAogICAgICAgICkKICAgICAg
ICBjb25uLmNvbW1pdCgpCiAgICBleGNlcHQgc3FsaXRlMy5JbnRlZ3JpdHlFcnJvciBhcyBleGM6
CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi55So5oi35bey5a2Y5Zyo5oiW6ZqP5py65Yet
5o2u5Y+R55Sf5Yay56qB77yae2FyZ3MudXNlcm5hbWV9IikgZnJvbSBleGMKICAgIGFwcGx5X3J1
bnRpbWUoY29ubikKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBw
cmludChmIueUqOaIt++8mntyb3dbJ3VzZXJuYW1lJ119ICh7J+euoeeQhuWRmCcgaWYgcm93Wydp
c19hZG1pbiddIGVsc2UgJ+aZrumAmueUqOaItyd9KSIpCiAgICBwcmludChmIkh5c3RlcmlhMiDn
q6/lj6PvvJp7cm93Wydwb3J0J119L3VkcCIpCiAgICBpZiByb3dbInR1aWNfcG9ydCJdOgogICAg
ICAgIHByaW50KGYiVFVJQyDnq6/lj6PvvJp7cm93Wyd0dWljX3BvcnQnXX0vdWRwIikKICAgICAg
ICBwcmludChmIlRVSUMgVVVJRO+8mnt0dWljX3V1aWQocm93KX0iKQogICAgcHJpbnQoZiLljY/o
rq7lr4bnoIHvvJp7cm93WydwYXNzd29yZCddfSIpCiAgICBwcmludChmIumineW6pu+8mnsn5LiN
6ZmQ6YePJyBpZiByb3dbJ3F1b3RhX2J5dGVzJ10gPT0gMCBlbHNlIGZtdF9nYihyb3dbJ3F1b3Rh
X2J5dGVzJ10pfSIpCiAgICBwcmludChmIuiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAg
aWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHByaW50KGYi566h55CG572R6aG177yIMzDlpKnl
hY3lr4blm7rlrprlnLDlnYDvvInvvJp7YWRtaW5fcGFnZV9saW5rKHJvdyl9IikKICAgICAgICBw
cmludChmIummluasoeS4gOasoeaAp+eZu+W9lemTvuaOpe+8iDXliIbpkp/mnInmlYjvvInvvJp7
YWRtaW5fbG9naW5fbGluayhjb25uKX0iKQoKCmRlZiBwcmludF91c2VyKHJvdzogc3FsaXRlMy5S
b3csICosIGluY2x1ZGVfc2VjcmV0OiBib29sID0gRmFsc2UpIC0+IE5vbmU6CiAgICB1c2VkID0g
cm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEgPSAi
5LiN6ZmQ6YePIiBpZiByb3dbInF1b3RhX2J5dGVzIl0gPT0gMCBlbHNlIGZtdF9nYihyb3dbInF1
b3RhX2J5dGVzIl0pCiAgICByZW1haW5pbmcgPSAi5LiN6ZmQ6YePIiBpZiByb3dbInF1b3RhX2J5
dGVzIl0gPT0gMCBlbHNlIGZtdF9nYihtYXgocm93WyJxdW90YV9ieXRlcyJdIC0gdXNlZCwgMCkp
CiAgICBzdGF0ZSA9ICLlkK/nlKgiCiAgICBpZiBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAg
c3RhdGUgPSAi5YGc55SoIgogICAgZWxpZiByb3dbInF1b3RhX2J5dGVzIl0gYW5kIHVzZWQgPj0g
cm93WyJxdW90YV9ieXRlcyJdOgogICAgICAgIHN0YXRlID0gIuW3sui2hemine+8iOS7heaPkOek
uu+8iSIKICAgIHByb3RvY29sX3BvcnRzID0gZiJIeXN0ZXJpYTIge3Jvd1sncG9ydCddfSIKICAg
IGlmIHJvd1sidHVpY19wb3J0Il0gYW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBO
b25lOgogICAgICAgIHByb3RvY29sX3BvcnRzICs9IGYiIC8gVFVJQyB7cm93Wyd0dWljX3BvcnQn
XX0iCiAgICBwcmludCgKICAgICAgICBmIntyb3dbJ2lkJ106PjN9ICB7cm93Wyd1c2VybmFtZSdd
OjwxNn0gIHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn55So5oi3Jzo8NH0g
ICIKICAgICAgICBmIntzdGF0ZTo8MTJ9ICDnq6/lj6Mge3Byb3RvY29sX3BvcnRzfSAg5LiK5Lyg
IHtmbXRfZ2Iocm93Wyd1cGxvYWRfYnl0ZXMnXSl9ICAiCiAgICAgICAgZiLkuIvovb0ge2ZtdF9n
Yihyb3dbJ2Rvd25sb2FkX2J5dGVzJ10pfSAg5bey55SoIHtmbXRfZ2IodXNlZCl9ICDlj6/nlKgg
e3JlbWFpbmluZ30gIOmZkOminSB7cXVvdGF9IgogICAgKQogICAgaWYgaW5jbHVkZV9zZWNyZXQ6
CiAgICAgICAgcHJpbnQoZiIgICAgIOWNj+iuruWvhuegge+8mntyb3dbJ3Bhc3N3b3JkJ119IikK
ICAgICAgICBpZiByb3dbInR1aWNfcG9ydCJdIGFuZCBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBp
cyBub3QgTm9uZToKICAgICAgICAgICAgcHJpbnQoZiIgICAgIFRVSUMgVVVJRO+8mnt0dWljX3V1
aWQocm93KX0iKQogICAgICAgIHByaW50KGYiICAgICDorqLpmIXvvJp7dXNlcl9saW5rKHJvdyl9
IikKICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgICAgIHByaW50KGYiICAgICDn
rqHnkIbnvZHpobXvvIgzMOWkqeWFjeWvhuWbuuWumuWcsOWdgO+8ie+8mnthZG1pbl9wYWdlX2xp
bmsocm93KX0iKQogICAgICAgICAgICBwcmludCgiICAgICDojrflj5bkuIDmrKHmgKfnmbvlvZXp
k77mjqXvvJpzYi11c2VyIGxvZ2luLXVybCIpCgoKZGVmIGNtZF9saXN0KGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxl
Y3RfdXNhZ2UoY29ubikKICAgIHJvd3MgPSBhbGxfdXNlcnMoY29ubikKICAgIGlmIG5vdCByb3dz
OgogICAgICAgIHByaW50KCLov5jmsqHmnInnlKjmiLfjgILnrKzkuIDkuKrliJvlu7rnmoTnlKjm
iLflsIbmiJDkuLrnrqHnkIblkZjjgIIiKQogICAgICAgIHJldHVybgogICAgZm9yIHJvdyBpbiBy
b3dzOgogICAgICAgIHByaW50X3VzZXIocm93KQogICAgdG90YWxfdXAgPSBzdW0ocm93WyJ1cGxv
YWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF9kb3duID0gc3VtKHJvd1siZG93
bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICBwcmludChmIuaAu+iuoe+8mueUqOaI
tyB7bGVuKHJvd3Mpfe+8jOS4iuS8oCB7Zm10X2diKHRvdGFsX3VwKX3vvIzkuIvovb0ge2ZtdF9n
Yih0b3RhbF9kb3duKX3vvIzlt7LnlKgge2ZtdF9nYih0b3RhbF91cCArIHRvdGFsX2Rvd24pfSIp
CgoKZGVmIGNtZF9zaG93KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2Uu
TmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uKQogICAgcHJpbnRfdXNl
cihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSwgaW5jbHVkZV9zZWNyZXQ9VHJ1ZSkKCgpk
ZWYgY21kX3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFt
ZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAg
ICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgcXVvdGFfYnl0ZXMgPSBw
YXJzZV9xdW90YV9nYihhcmdzLnF1b3RhX2diKQogICAgY29ubi5leGVjdXRlKCJVUERBVEUgdXNl
cnMgU0VUIHF1b3RhX2J5dGVzPT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLCAocXVvdGFfYnl0
ZXMsIG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIHVwZGF0ZWQg
PSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgbWF5YmVfcmVjb3Zlcl91c2Vy
KGNvbm4sIHVwZGF0ZWQpOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIGVsc2U6CiAg
ICAgICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNp
ZXMoY29ubikKICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoKICAgICAgICAgICAgYXBwbHlfcnVu
dGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkKICAgICAgICBl
bHNlOgogICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgcHJpbnRfdXNl
cihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSkKCgpkZWYgY21kX3Jlc2V0KGNvbm46IHNx
bGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAg
Y29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25u
LCBhcmdzLnVzZXJuYW1lKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICIiIlVQREFURSB1c2Vy
cyBTRVQgdXBsb2FkX2J5dGVzPTAsZG93bmxvYWRfYnl0ZXM9MCwKICAgICAgICAgICBsYXN0X3Vw
bG9hZF9jb3VudGVyPTAsbGFzdF9kb3dubG9hZF9jb3VudGVyPTAsdXBkYXRlZF9hdD0/IFdIRVJF
IGlkPT8iIiIsCiAgICAgICAgKG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICkKICAgIGNvbm4u
Y29tbWl0KCkKICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAg
aWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpOgogICAgICAgIGFwcGx5X3J1bnRp
bWUoY29ubikKICAgIGVsc2U6CiAgICAgICAgc3luY19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICAg
ICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgIHByaW50KGYi5bey5riF6Zu255So5oi3
IHthcmdzLnVzZXJuYW1lfSDnmoTkuIrkvKDlkozkuIvovb3ntK/orqHmtYHph4/jgIIiKQoKCmRl
ZiBjbWRfdG9nZ2xlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFt
ZXNwYWNlLCBlbmFibGVkOiBib29sKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCBy
ZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAg
cmVhc29uID0gIiIgaWYgZW5hYmxlZCBlbHNlICJtYW51YWwiCiAgICBjb25uLmV4ZWN1dGUoCiAg
ICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxlZD0/LGRpc2FibGVkX3JlYXNvbj0/LHVwZGF0
ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAoMSBpZiBlbmFibGVkIGVsc2UgMCwgcmVhc29u
LCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICBhcHBs
eV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9Tm9uZSBpZiBlbmFibGVkIGVsc2UgdXNlcl9w
b3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkKICAgIHByaW50KGYi55So5oi3IHth
cmdzLnVzZXJuYW1lfSDlt7J7J+WQr+eUqCcgaWYgZW5hYmxlZCBlbHNlICflgZznlKgnfeOAgiIp
CgoKZGVmIGNtZF9kZWxldGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJz
ZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgYXJncy55ZXM6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLliKDpmaTnlKjmiLfkvJrkvb/lhbblh63mja7lkozorqLpmIXlpLHmlYjv
vJvor7fov73liqAgLS15ZXMg56Gu6K6k44CCIikKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVu
ZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIGlm
IHJvd1siaXNfYWRtaW4iXToKICAgICAgICBzdWNjZXNzb3IgPSBjb25uLmV4ZWN1dGUoIlNFTEVD
VCBpZCBGUk9NIHVzZXJzIFdIRVJFIGlkPD4/IE9SREVSIEJZIGlkIExJTUlUIDEiLCAocm93WyJp
ZCJdLCkpLmZldGNob25lKCkKICAgICAgICBpZiBzdWNjZXNzb3IgaXMgbm90IE5vbmU6CiAgICAg
ICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGlz
X2FkbWluPTEscHJpb3JpdHk9J2FkbWluJyxleHBpcmVzX2F0PScnLGRvd25fbWJwcz0wLHVwX21i
cHM9MCxhc3NpZ25lZF9pcHM9J1tdJyx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAg
ICAgICAgICAobm93X2lzbygpLCBzdWNjZXNzb3JbImlkIl0pLAogICAgICAgICAgICApCiAgICBj
b25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIHVzZXJzIFdIRVJFIGlkPT8iLCAocm93WyJpZCJdLCkp
CiAgICBjb25uLmNvbW1pdCgpCiAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9
dXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKSkKICAgIHByaW50KGYi55So
5oi3IHthcmdzLnVzZXJuYW1lfSDlt7LliKDpmaTjgIIiKQoKCmRlZiBjbWRfcm90YXRlKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlLCBmaWVsZDogc3Ry
KSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cg
PSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgdmFsdWUgPSBzZWNyZXRzLnRva2Vu
X2hleCgzMikKICAgIGNvbm4uZXhlY3V0ZShmIlVQREFURSB1c2VycyBTRVQge2ZpZWxkfT0/LHVw
ZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwgKHZhbHVlLCBub3dfaXNvKCksIHJvd1siaWQiXSkpCiAg
ICBjb25uLmNvbW1pdCgpCiAgICBpZiBmaWVsZCA9PSAicGFzc3dvcmQiOgogICAgICAgIGFwcGx5
X3J1bnRpbWUoY29ubikKICAgICAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFtZX0g55qE
IEh5c3RlcmlhMi9UVUlDIOWvhueggeW3sui9ruaNou+8jOaXp+iKgueCueeri+WNs+WkseaViOOA
giIpCiAgICBlbHNlOgogICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAg
cHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOeahOiuoumYheS7pOeJjOW3sui9ruaNou+8
jOaXp+iuoumYhSBVUkwg56uL5Y2z5aSx5pWI44CCIikKICAgIHByaW50X3VzZXIoZ2V0X3VzZXIo
Y29ubiwgYXJncy51c2VybmFtZSksIGluY2x1ZGVfc2VjcmV0PVRydWUpCgoKZGVmIGNtZF9jb2xs
ZWN0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkg
LT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKCgpkZWYgY21kX3JlbmRlcihjb25uOiBz
cWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAg
ICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIGFwcGx5X3J1bnRpbWUoY29u
bikKICAgIHByaW50KCLnlKjmiLfphY3nva7jgIHorqLpmIXjgIHnq6/lj6PlkozorqHmlbDop4Tl
iJnlt7Lph43mlrDnlJ/miJDjgIIiKQoKCmRlZiBjbWRfY2xlYW51cChjb25uOiBzcWxpdGUzLkNv
bm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0
X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIGZvciByb3cgaW4gYWxsX3VzZXJzKGNvbm4p
OgogICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9
VHJ1ZSk6CiAgICAgICAgICAgIGZpcmV3YWxsX2Nsb3NlKHBvcnQpCiAgICByZW1vdmVfY291bnRl
cl9ydWxlcygpCiAgICByZW1vdmVfdHVpY190Y19saW1pdHMoKQoKCmRlZiBtZWFzdXJlX3NwZWVk
cygKICAgIHJvd3M6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUK
KSAtPiB0dXBsZVtpbnQgfCBOb25lLCBkaWN0W2ludCwgaW50IHwgTm9uZV1dOgogICAgIiIiQnl0
ZXMgcGVyIHNlY29uZCBvZiB1cGxvYWQgcGx1cyBkb3dubG9hZCBzaW5jZSB0aGUgcHJldmlvdXMg
c2FtcGxlLiIiIgogICAgZ2xvYmFsIF9zcGVlZF9zYW1wbGUKICAgIG1vbWVudCA9IHRpbWUubW9u
b3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1cnJlbnQgPSB7CiAgICAgICAg
aW50KHJvd1siaWQiXSk6IGludChyb3dbInVwbG9hZF9ieXRlcyJdKSArIGludChyb3dbImRvd25s
b2FkX2J5dGVzIl0pIGZvciByb3cgaW4gcm93cwogICAgfQogICAgcGVyX3VzZXI6IGRpY3RbaW50
LCBpbnQgfCBOb25lXSA9IHt1c2VyX2lkOiBOb25lIGZvciB1c2VyX2lkIGluIGN1cnJlbnR9CiAg
ICB0b3RhbDogaW50IHwgTm9uZSA9IE5vbmUKICAgIGlmIF9zcGVlZF9zYW1wbGUgaXMgbm90IE5v
bmU6CiAgICAgICAgcHJldmlvdXNfYXQsIHByZXZpb3VzID0gX3NwZWVkX3NhbXBsZQogICAgICAg
IGVsYXBzZWQgPSBtb21lbnQgLSBwcmV2aW91c19hdAogICAgICAgIGNvbW1vbiA9IFt1c2VyX2lk
IGZvciB1c2VyX2lkIGluIGN1cnJlbnQgaWYgdXNlcl9pZCBpbiBwcmV2aW91c10KICAgICAgICBp
ZiBlbGFwc2VkID49IDAuMiBhbmQgY29tbW9uOgogICAgICAgICAgICBkZWx0YXMgPSBbbWF4KDAs
IGN1cnJlbnRbdXNlcl9pZF0gLSBwcmV2aW91c1t1c2VyX2lkXSkgZm9yIHVzZXJfaWQgaW4gY29t
bW9uXQogICAgICAgICAgICB0b3RhbCA9IGludChzdW0oZGVsdGFzKSAvIGVsYXBzZWQpCiAgICAg
ICAgICAgIGZvciB1c2VyX2lkLCBkZWx0YSBpbiB6aXAoY29tbW9uLCBkZWx0YXMpOgogICAgICAg
ICAgICAgICAgcGVyX3VzZXJbdXNlcl9pZF0gPSBpbnQoZGVsdGEgLyBlbGFwc2VkKQogICAgX3Nw
ZWVkX3NhbXBsZSA9IChtb21lbnQsIGN1cnJlbnQpCiAgICByZXR1cm4gdG90YWwsIHBlcl91c2Vy
CgoKZGVmIHJlYWRfc2luZ19ib3hfc3RhdHVzKCkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBp
ZiBEUllfUlVOOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJkcnktcnVuIiwgInVw
dGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgaWYgbm90IGNvbW1h
bmRfZXhpc3RzKCJzeXN0ZW1jdGwiKToKICAgICAgICByZXR1cm4geyJhY3RpdmVfc3RhdGUiOiAi
dW5rbm93biIsICJ1cHRpbWVfc2Vjb25kcyI6IE5vbmUsICJhdmFpbGFibGUiOiBGYWxzZX0KICAg
IHJlc3VsdCA9IHJ1bigKICAgICAgICBbCiAgICAgICAgICAgICJzeXN0ZW1jdGwiLAogICAgICAg
ICAgICAic2hvdyIsCiAgICAgICAgICAgICItcCIsCiAgICAgICAgICAgICJBY3RpdmVTdGF0ZSIs
CiAgICAgICAgICAgICItcCIsCiAgICAgICAgICAgICJBY3RpdmVFbnRlclRpbWVzdGFtcE1vbm90
b25pYyIsCiAgICAgICAgICAgICJzaW5nLWJveCIsCiAgICAgICAgXSwKICAgICAgICBjaGVjaz1G
YWxzZSwKICAgICAgICBjYXB0dXJlPVRydWUsCiAgICApCiAgICBpZiByZXN1bHQucmV0dXJuY29k
ZSAhPSAwOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1bmtub3duIiwgInVwdGlt
ZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgcHJvcHM6IGRpY3Rbc3Ry
LCBzdHJdID0ge30KICAgIGZvciBsaW5lIGluIHJlc3VsdC5zdGRvdXQuc3BsaXRsaW5lcygpOgog
ICAgICAgIGlmICI9IiBpbiBsaW5lOgogICAgICAgICAgICBrLCB2ID0gbGluZS5zcGxpdCgiPSIs
IDEpCiAgICAgICAgICAgIHByb3BzW2suc3RyaXAoKV0gPSB2LnN0cmlwKCkKICAgIGFjdGl2ZV9z
dGF0ZSA9IHByb3BzLmdldCgiQWN0aXZlU3RhdGUiLCAidW5rbm93biIpIG9yICJ1bmtub3duIgog
ICAgdXB0aW1lX3NlY29uZHM6IGludCB8IE5vbmUgPSBOb25lCiAgICB0cnk6CiAgICAgICAgZW50
ZXJfbW9ub191cyA9IGludChwcm9wcy5nZXQoIkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3Rvbmlj
IiwgIjAiKSBvciAiMCIpCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICBlbnRlcl9tb25v
X3VzID0gMAogICAgaWYgYWN0aXZlX3N0YXRlID09ICJhY3RpdmUiIGFuZCBlbnRlcl9tb25vX3Vz
ID4gMDoKICAgICAgICB1cHRpbWVfc2Vjb25kcyA9IG1heCgwLCBpbnQodGltZS5tb25vdG9uaWMo
KSAtIGVudGVyX21vbm9fdXMgLyAxXzAwMF8wMDApKQogICAgcmV0dXJuIHsKICAgICAgICAiYWN0
aXZlX3N0YXRlIjogYWN0aXZlX3N0YXRlLAogICAgICAgICJ1cHRpbWVfc2Vjb25kcyI6IHVwdGlt
ZV9zZWNvbmRzLAogICAgICAgICJhdmFpbGFibGUiOiBUcnVlLAogICAgfQoKCmRlZiByZWFkX2Nw
dV9wZXJjZW50KCkgLT4gZmxvYXQgfCBOb25lOgogICAgZ2xvYmFsIF9jcHVfc2FtcGxlCiAgICB0
cnk6CiAgICAgICAgd2l0aCBvcGVuKCIvcHJvYy9zdGF0IiwgZW5jb2Rpbmc9InV0Zi04IikgYXMg
Zmg6CiAgICAgICAgICAgIGZpcnN0X2xpbmUgPSBmaC5yZWFkbGluZSgpCiAgICBleGNlcHQgT1NF
cnJvcjoKICAgICAgICByZXR1cm4gTm9uZQogICAgcGFydHMgPSBmaXJzdF9saW5lLnNwbGl0KCkK
ICAgIGlmIGxlbihwYXJ0cykgPCA1IG9yIHBhcnRzWzBdICE9ICJjcHUiOgogICAgICAgIHJldHVy
biBOb25lCiAgICB0cnk6CiAgICAgICAgZmllbGRzID0gW2ludCh4KSBmb3IgeCBpbiBwYXJ0c1sx
Ol1dCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICByZXR1cm4gTm9uZQogICAgaWRsZSA9
IGZpZWxkc1szXSArIChmaWVsZHNbNF0gaWYgbGVuKGZpZWxkcykgPiA0IGVsc2UgMCkKICAgIHRv
dGFsID0gc3VtKGZpZWxkcykKICAgIGlmIF9jcHVfc2FtcGxlIGlzIE5vbmU6CiAgICAgICAgX2Nw
dV9zYW1wbGUgPSAoaWRsZSwgdG90YWwpCiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHByZXZfaWRs
ZSwgcHJldl90b3RhbCA9IF9jcHVfc2FtcGxlCiAgICBfY3B1X3NhbXBsZSA9IChpZGxlLCB0b3Rh
bCkKICAgIHRvdGFsX2RlbHRhID0gdG90YWwgLSBwcmV2X3RvdGFsCiAgICBpZGxlX2RlbHRhID0g
aWRsZSAtIHByZXZfaWRsZQogICAgaWYgdG90YWxfZGVsdGEgPD0gMDoKICAgICAgICByZXR1cm4g
Tm9uZQogICAgcGN0ID0gbWF4KDAuMCwgbWluKDEwMC4wLCAoMS4wIC0gaWRsZV9kZWx0YSAvIHRv
dGFsX2RlbHRhKSAqIDEwMC4wKSkKICAgIHJldHVybiByb3VuZChwY3QsIDEpCgoKZGVmIHJlYWRf
bWVtb3J5X2luZm8oKSAtPiBkaWN0W3N0ciwgb2JqZWN0XSB8IE5vbmU6CiAgICB0cnk6CiAgICAg
ICAgdGV4dCA9IFBhdGgoIi9wcm9jL21lbWluZm8iKS5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04
IikKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICB2YWx1ZXM6IGRp
Y3Rbc3RyLCBpbnRdID0ge30KICAgIGZvciBsaW5lIGluIHRleHQuc3BsaXRsaW5lcygpOgogICAg
ICAgIGlmICI6IiBub3QgaW4gbGluZToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBrZXks
IHJlc3QgPSBsaW5lLnNwbGl0KCI6IiwgMSkKICAgICAgICB0b2tlbnMgPSByZXN0LnNwbGl0KCkK
ICAgICAgICBpZiBub3QgdG9rZW5zOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHRyeToK
ICAgICAgICAgICAgdmFsdWVzW2tleS5zdHJpcCgpXSA9IGludCh0b2tlbnNbMF0pICogMTAyNAog
ICAgICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgICAgICBjb250aW51ZQogICAgdG90YWwg
PSB2YWx1ZXMuZ2V0KCJNZW1Ub3RhbCIpCiAgICBhdmFpbGFibGUgPSB2YWx1ZXMuZ2V0KCJNZW1B
dmFpbGFibGUiKQogICAgaWYgbm90IHRvdGFsIG9yIGF2YWlsYWJsZSBpcyBOb25lIG9yIHRvdGFs
IDw9IDA6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHVzZWQgPSBtYXgoMCwgdG90YWwgLSBhdmFp
bGFibGUpCiAgICByZXR1cm4gewogICAgICAgICJ0b3RhbF9ieXRlcyI6IHRvdGFsLAogICAgICAg
ICJ1c2VkX2J5dGVzIjogdXNlZCwKICAgICAgICAiYXZhaWxhYmxlX2J5dGVzIjogYXZhaWxhYmxl
LAogICAgICAgICJwZXJjZW50Ijogcm91bmQodXNlZCAvIHRvdGFsICogMTAwLjAsIDEpLAogICAg
fQoKCmRlZiByZWFkX2Rpc2tfaW5mbygpIC0+IGRpY3Rbc3RyLCBvYmplY3RdIHwgTm9uZToKICAg
IHRyeToKICAgICAgICB1c2FnZSA9IHNodXRpbC5kaXNrX3VzYWdlKCIvIikKICAgIGV4Y2VwdCBP
U0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBwZXJjZW50ID0gcm91bmQodXNhZ2UudXNl
ZCAvIHVzYWdlLnRvdGFsICogMTAwLjAsIDEpIGlmIHVzYWdlLnRvdGFsID4gMCBlbHNlIDAuMAog
ICAgcmV0dXJuIHsKICAgICAgICAidG90YWxfYnl0ZXMiOiB1c2FnZS50b3RhbCwKICAgICAgICAi
dXNlZF9ieXRlcyI6IHVzYWdlLnVzZWQsCiAgICAgICAgImZyZWVfYnl0ZXMiOiB1c2FnZS5mcmVl
LAogICAgICAgICJwZXJjZW50IjogcGVyY2VudCwKICAgIH0KCgpkZWYgd2ViX3N5c3RlbV9wYXls
b2FkKCkgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICByZXR1cm4gewogICAgICAgICJzaW5nX2Jv
eCI6IHJlYWRfc2luZ19ib3hfc3RhdHVzKCksCiAgICAgICAgImNwdV9wZXJjZW50IjogcmVhZF9j
cHVfcGVyY2VudCgpLAogICAgICAgICJtZW1vcnkiOiByZWFkX21lbW9yeV9pbmZvKCksCiAgICAg
ICAgImRpc2siOiByZWFkX2Rpc2tfaW5mbygpLAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3df
aXNvKCksCiAgICB9CgoKZGVmIHdlYl9oaXN0b3J5X3BheWxvYWQoCiAgICBjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sICosIGRheXM6IGludCA9IDMwLCB1c2VybmFtZTogc3RyID0gIiIKKSAtPiBk
aWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIG5vdCAxIDw9IGRheXMgPD0gREFJTFlfVVNBR0VfUkVU
RU5USU9OX0RBWVM6CiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgZiJkYXlzIOW/
hemhu+aYryAxIOWIsCB7REFJTFlfVVNBR0VfUkVURU5USU9OX0RBWVN9IOS5i+mXtOeahOaVtOaV
sOOAgiIpCiAgICB0b2RheV9jbiA9IHRvZGF5X2NuX3N0cigpCiAgICBlbmRfZGF0ZSA9IGR0LmRh
dGUuZnJvbWlzb2Zvcm1hdCh0b2RheV9jbikKICAgIHN0YXJ0X2RhdGUgPSBlbmRfZGF0ZSAtIGR0
LnRpbWVkZWx0YShkYXlzPWRheXMgLSAxKQogICAgc3RhcnRfc3RyID0gc3RhcnRfZGF0ZS5pc29m
b3JtYXQoKQogICAgY2xlYW5lZF91c2VyID0gdXNlcm5hbWUuc3RyaXAoKQogICAgYnlfZGF5OiBk
aWN0W3N0ciwgdHVwbGVbaW50LCBpbnRdXSA9IHt9CiAgICBpZiBjbGVhbmVkX3VzZXI6CiAgICAg
ICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaChjbGVhbmVkX3VzZXIpOgogICAgICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi55So5oi35ZCN5qC85byP5peg5pWI44CCIikK
ICAgICAgICB1c2VyX3JvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlNFTEVDVCBpZCBG
Uk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAoY2xlYW5lZF91c2VyLCkKICAgICAgICApLmZl
dGNob25lKCkKICAgICAgICBpZiB1c2VyX3JvdyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDA0LCAi55So5oi35LiN5a2Y5Zyo44CCIikKICAgICAgICByb3dzID0g
Y29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJTRUxFQ1QgZGF5LCB1cGxvYWRfYnl0ZXMsIGRv
d25sb2FkX2J5dGVzIEZST00gZGFpbHlfdXNhZ2UKICAgICAgICAgICAgICAgV0hFUkUgdXNlcl9p
ZD0/IEFORCBkYXk+PT8gQU5EIGRheTw9PyIiIiwKICAgICAgICAgICAgKHVzZXJfcm93WyJpZCJd
LCBzdGFydF9zdHIsIHRvZGF5X2NuKSwKICAgICAgICApLmZldGNoYWxsKCkKICAgIGVsc2U6CiAg
ICAgICAgcm93cyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIiIiU0VMRUNUIGRheSwgQ09B
TEVTQ0UoU1VNKHVwbG9hZF9ieXRlcyksIDApIEFTIHVwbG9hZF9ieXRlcywKICAgICAgICAgICAg
ICAgICAgICAgIENPQUxFU0NFKFNVTShkb3dubG9hZF9ieXRlcyksIDApIEFTIGRvd25sb2FkX2J5
dGVzCiAgICAgICAgICAgICAgIEZST00gZGFpbHlfdXNhZ2UKICAgICAgICAgICAgICAgV0hFUkUg
ZGF5Pj0/IEFORCBkYXk8PT8KICAgICAgICAgICAgICAgR1JPVVAgQlkgZGF5IiIiLAogICAgICAg
ICAgICAoc3RhcnRfc3RyLCB0b2RheV9jbiksCiAgICAgICAgKS5mZXRjaGFsbCgpCiAgICBmb3Ig
cm93IGluIHJvd3M6CiAgICAgICAgYnlfZGF5W3Jvd1siZGF5Il1dID0gKGludChyb3dbInVwbG9h
ZF9ieXRlcyJdKSwgaW50KHJvd1siZG93bmxvYWRfYnl0ZXMiXSkpCiAgICBzZXJpZXM6IGxpc3Rb
ZGljdFtzdHIsIG9iamVjdF1dID0gW10KICAgIHRvdGFsX3VwID0gMAogICAgdG90YWxfZG93biA9
IDAKICAgIGZvciBvZmZzZXQgaW4gcmFuZ2UoZGF5cyk6CiAgICAgICAgZGF5X3N0ciA9IChzdGFy
dF9kYXRlICsgZHQudGltZWRlbHRhKGRheXM9b2Zmc2V0KSkuaXNvZm9ybWF0KCkKICAgICAgICB1
cCwgZG93biA9IGJ5X2RheS5nZXQoZGF5X3N0ciwgKDAsIDApKQogICAgICAgIHRvdGFsX3VwICs9
IHVwCiAgICAgICAgdG90YWxfZG93biArPSBkb3duCiAgICAgICAgc2VyaWVzLmFwcGVuZCh7CiAg
ICAgICAgICAgICJkYXkiOiBkYXlfc3RyLAogICAgICAgICAgICAidXBsb2FkX2J5dGVzIjogdXAs
CiAgICAgICAgICAgICJkb3dubG9hZF9ieXRlcyI6IGRvd24sCiAgICAgICAgICAgICJ1c2VkX2J5
dGVzIjogdXAgKyBkb3duLAogICAgICAgIH0pCiAgICByZXR1cm4gewogICAgICAgICJkYXlzIjog
ZGF5cywKICAgICAgICAidXNlcm5hbWUiOiBjbGVhbmVkX3VzZXIsCiAgICAgICAgInRvZGF5X2Nu
IjogdG9kYXlfY24sCiAgICAgICAgInRvdGFsX3VwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAg
ICAgICJ0b3RhbF9kb3dubG9hZF9ieXRlcyI6IHRvdGFsX2Rvd24sCiAgICAgICAgInRvdGFsX3Vz
ZWRfYnl0ZXMiOiB0b3RhbF91cCArIHRvdGFsX2Rvd24sCiAgICAgICAgInNlcmllcyI6IHNlcmll
cywKICAgIH0KCgpkZWYgd2ViX3VzZXJfcGF5bG9hZCgKICAgIHJvdzogc3FsaXRlMy5Sb3csCiAg
ICBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sCiAgICBtb250aGx5X3F1b3RhOiBpbnQsCiAg
ICBzcGVlZF9icHM6IGludCB8IE5vbmUgPSBOb25lLAopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgog
ICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAg
IHF1b3RhID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICBkaXNwbGF5ID0gc3Vic2NyaXB0aW9uX3Vz
YWdlKHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEpCiAgICBhY2Nlc3Nfc3RhY2ssIGxhc3Rf
YWNjZXNzX3N0YWNrID0gZ2V0X3VzZXJfYWNjZXNzX3N0YWNrKGludChyb3dbImlkIl0pKQogICAg
ZGlyZWN0X2dyb3Vwc19yYXcgPSAoCiAgICAgICAgcm93WyJkaXJlY3RfcnVsZV9ncm91cHMiXQog
ICAgICAgIGlmICJkaXJlY3RfcnVsZV9ncm91cHMiIGluIHJvdy5rZXlzKCkKICAgICAgICBlbHNl
IERFRkFVTFRfVVNFUl9ESVJFQ1RfUlVMRV9HUk9VUFNfSlNPTgogICAgKQogICAgcmV0dXJuIHsK
ICAgICAgICAidXNlcm5hbWUiOiByb3dbInVzZXJuYW1lIl0sCiAgICAgICAgImlzX2FkbWluIjog
Ym9vbChyb3dbImlzX2FkbWluIl0pLAogICAgICAgICJlbmFibGVkIjogYm9vbChyb3dbImVuYWJs
ZWQiXSksCiAgICAgICAgImRpc2FibGVkX3JlYXNvbiI6IHJvd1siZGlzYWJsZWRfcmVhc29uIl0s
CiAgICAgICAgIm5vdGUiOiByb3dbIm5vdGUiXSwKICAgICAgICAiZXhwaXJlc19hdCI6ICIiIGlm
IHJvd1siaXNfYWRtaW4iXSBlbHNlIHJvd1siZXhwaXJlc19hdCJdLAogICAgICAgICJzdWJfbW9k
ZSI6IHJvd1sic3ViX21vZGUiXSwKICAgICAgICAicHJpb3JpdHkiOiAiYWRtaW4iIGlmIHJvd1si
aXNfYWRtaW4iXSBlbHNlIChyb3dbInByaW9yaXR5Il0gaWYgInByaW9yaXR5IiBpbiByb3cua2V5
cygpIGVsc2UgInN0YW5kYXJkIiksCiAgICAgICAgImRpcmVjdF9ydWxlX2dyb3VwcyI6IHBhcnNl
X3VzZXJfZGlyZWN0X3J1bGVfZ3JvdXBzKGRpcmVjdF9ncm91cHNfcmF3KSwKICAgICAgICAiYXNz
aWduZWRfaXBzIjogW10gaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgcGFyc2VfdXNlcl9hc3NpZ25l
ZF9pcHMoCiAgICAgICAgICAgIHJvd1siYXNzaWduZWRfaXBzIl0gaWYgImFzc2lnbmVkX2lwcyIg
aW4gcm93LmtleXMoKSBlbHNlICJbXSIKICAgICAgICApLAogICAgICAgICJkb3duX21icHMiOiAw
IGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlIChpbnQocm93WyJkb3duX21icHMiXSkgaWYgImRvd25f
bWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDApLAogICAgICAgICJ1cF9tYnBzIjogMCBpZiByb3db
ImlzX2FkbWluIl0gZWxzZSAoaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBfbWJwcyIgaW4gcm93
LmtleXMoKSBlbHNlIDApLAogICAgICAgICJhY2Nlc3Nfc3RhY2siOiBhY2Nlc3Nfc3RhY2ssCiAg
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
eChtb250aGx5X3F1b3RhIC0gdG90YWxfdXNlZCwgMCksCiAgICAgICAgImF2YWlsYWJsZV9pcHMi
OiBhdmFpbGFibGVfc2VydmVyX2lwcygpLAogICAgICAgICJ0Y19zdXBwb3J0ZWQiOiB0Y19zdXBw
b3J0ZWQoKSwKICAgICAgICAicW9zX2VuYWJsZWQiOiBxb3NfZW5hYmxlZChjb25uKSwKICAgICAg
ICAicW9zX3RvdGFsX21icHMiOiBxb3NfdG90YWxfbWJwcyhjb25uKSwKICAgICAgICAicW9zX3By
b2ZpbGUiOiBxb3NfcHJvZmlsZShjb25uKSwKICAgICAgICAicW9zX3dlaWdodHMiOiBxb3Nfd2Vp
Z2h0c19mb3IocW9zX3Byb2ZpbGUoY29ubikpLAogICAgICAgICJuaWdodF9mcmVlIjogbmlnaHRf
ZnJlZV9zdGF0dXMoY29ubiksCiAgICAgICAgInRvdGFscyI6IHsKICAgICAgICAgICAgInVzZXJf
Y291bnQiOiBsZW4ocm93cyksCiAgICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB0b3RhbF91cCwK
ICAgICAgICAgICAgImRvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwKICAgICAgICAgICAgInVz
ZWRfYnl0ZXMiOiB0b3RhbF91c2VkLAogICAgICAgICAgICAic3BlZWRfYnBzIjogdG90YWxfc3Bl
ZWQsCiAgICAgICAgfSwKICAgICAgICAidXNlcnMiOiBbCiAgICAgICAgICAgIHdlYl91c2VyX3Bh
eWxvYWQocm93LCByb3dzLCBtb250aGx5X3F1b3RhLCBzcGVlZHMuZ2V0KGludChyb3dbImlkIl0p
KSkKICAgICAgICAgICAgZm9yIHJvdyBpbiByb3dzCiAgICAgICAgXSwKICAgIH0KCgpjbGFzcyBT
YlVzZXJXZWJTZXJ2ZXIoaHR0cC5zZXJ2ZXIuVGhyZWFkaW5nSFRUUFNlcnZlcik6CiAgICBhbGxv
d19yZXVzZV9hZGRyZXNzID0gVHJ1ZQogICAgZGFlbW9uX3RocmVhZHMgPSBUcnVlCgoKY2xhc3Mg
QWRtaW5XZWJIYW5kbGVyKGh0dHAuc2VydmVyLkJhc2VIVFRQUmVxdWVzdEhhbmRsZXIpOgogICAg
c2VydmVyX3ZlcnNpb24gPSAic2ItdXNlci1hZG1pbiIKICAgIHN5c192ZXJzaW9uID0gIiIKICAg
IG1heF9ib2R5X2J5dGVzID0gNjU1MzYKICAgIHN1Yl9yb3V0ZV9yZSA9IHJlLmNvbXBpbGUoCiAg
ICAgICAgciJeL3VzZXIvKFthLWYwLTldezY0fSkvKGNsYXNoLWNhbXB1cy1mcmVlfHByb3hpZXN8
ZGlyZWN0LXJ1bGVzKSQiCiAgICApCiAgICBhZG1pbl9sb2dpbl9yZSA9IHJlLmNvbXBpbGUoCiAg
ICAgICAgciJeL2FkbWluL2xvZ2luLyhbYS1mMC05XXs2NH0pLz8kIgogICAgKQogICAgYWRtaW5f
cm91dGVfcmUgPSByZS5jb21waWxlKAogICAgICAgIHIiXi9hZG1pbig/Oi8oYXBpKD86Ly4qKT8p
KT8vPyQiCiAgICApCiAgICBwcm94eV9oZWFkZXJzID0gKCJYLUZvcndhcmRlZC1Gb3IiLCAiWC1S
ZWFsLUlQIiwgIkZvcndhcmRlZCIpCgogICAgZGVmIGxvZ19tZXNzYWdlKHNlbGYsIF9mb3JtYXQ6
IHN0ciwgKl9hcmdzOiBvYmplY3QpIC0+IE5vbmU6CiAgICAgICAgIyBVUkwgcGF0aHMgY29udGFp
biBhZG1pbmlzdHJhdG9yIGNyZWRlbnRpYWxzLiBOZXZlciBjb3B5IHRoZW0gdG8gbG9ncy4KICAg
ICAgICByZXR1cm4KCiAgICBkZWYgX3NlY3VyaXR5X2hlYWRlcnMoc2VsZikgLT4gTm9uZToKICAg
ICAgICBzZWxmLnNlbmRfaGVhZGVyKCJDYWNoZS1Db250cm9sIiwgIm5vLXN0b3JlLCBtYXgtYWdl
PTAiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlByYWdtYSIsICJuby1jYWNoZSIpCiAgICAg
ICAgc2VsZi5zZW5kX2hlYWRlcigiUmVmZXJyZXItUG9saWN5IiwgIm5vLXJlZmVycmVyIikKICAg
ICAgICBzZWxmLnNlbmRfaGVhZGVyKCJYLUNvbnRlbnQtVHlwZS1PcHRpb25zIiwgIm5vc25pZmYi
KQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlgtRnJhbWUtT3B0aW9ucyIsICJERU5ZIikKICAg
ICAgICBzZWxmLnNlbmRfaGVhZGVyKAogICAgICAgICAgICAiQ29udGVudC1TZWN1cml0eS1Qb2xp
Y3kiLAogICAgICAgICAgICAiZGVmYXVsdC1zcmMgJ25vbmUnOyBzY3JpcHQtc3JjICd1bnNhZmUt
aW5saW5lJzsgc3R5bGUtc3JjICd1bnNhZmUtaW5saW5lJzsgIgogICAgICAgICAgICAiY29ubmVj
dC1zcmMgJ3NlbGYnOyBpbWctc3JjICdzZWxmJyBkYXRhOjsgYmFzZS11cmkgJ25vbmUnOyBmb3Jt
LWFjdGlvbiAnc2VsZic7ICIKICAgICAgICAgICAgImZyYW1lLWFuY2VzdG9ycyAnbm9uZSciLAog
ICAgICAgICkKCiAgICBkZWYgX3NlbmRfYnl0ZXMoCiAgICAgICAgc2VsZiwKICAgICAgICBzdGF0
dXM6IGludCwKICAgICAgICBib2R5OiBieXRlcywKICAgICAgICBjb250ZW50X3R5cGU6IHN0ciwK
ICAgICAgICBoZWFkZXJzOiBkaWN0W3N0ciwgc3RyXSB8IE5vbmUgPSBOb25lLAogICAgKSAtPiBO
b25lOgogICAgICAgIHNlbGYuc2VuZF9yZXNwb25zZShzdGF0dXMpCiAgICAgICAgc2VsZi5fc2Vj
dXJpdHlfaGVhZGVycygpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigiQ29udGVudC1UeXBlIiwg
Y29udGVudF90eXBlKQogICAgICAgIGZvciBuYW1lLCB2YWx1ZSBpbiAoaGVhZGVycyBvciB7fSku
aXRlbXMoKToKICAgICAgICAgICAgc2VsZi5zZW5kX2hlYWRlcihuYW1lLCB2YWx1ZSkKICAgICAg
ICBzZWxmLnNlbmRfaGVhZGVyKCJDb250ZW50LUxlbmd0aCIsIHN0cihsZW4oYm9keSkpKQogICAg
ICAgIHNlbGYuZW5kX2hlYWRlcnMoKQogICAgICAgIHNlbGYud2ZpbGUud3JpdGUoYm9keSkKCiAg
ICBkZWYgX3NlbmRfanNvbihzZWxmLCBzdGF0dXM6IGludCwgcGF5bG9hZDogZGljdFtzdHIsIG9i
amVjdF0pIC0+IE5vbmU6CiAgICAgICAgYm9keSA9IGpzb24uZHVtcHMocGF5bG9hZCwgZW5zdXJl
X2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLmVuY29kZSgidXRmLTgiKQogICAg
ICAgIHNlbGYuX3NlbmRfYnl0ZXMoc3RhdHVzLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hh
cnNldD11dGYtOCIpCgogICAgZGVmIF9lcnJvcihzZWxmLCBzdGF0dXM6IGludCwgbWVzc2FnZTog
c3RyKSAtPiBOb25lOgogICAgICAgIHNlbGYuX3NlbmRfanNvbihzdGF0dXMsIHsiZXJyb3IiOiBt
ZXNzYWdlfSkKCiAgICBkZWYgX3JvdXRlKHNlbGYpIC0+IHR1cGxlW3N0ciB8IE5vbmUsIHN0cl06
CiAgICAgICAgcGF0aCA9IHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnBhdGgKICAg
ICAgICBzdWJfbWF0Y2ggPSBzZWxmLnN1Yl9yb3V0ZV9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAg
ICBpZiBzdWJfbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBzdWJfbWF0Y2gu
Z3JvdXAoMSksIHN1Yl9tYXRjaC5ncm91cCgyKQogICAgICAgIGxvZ2luX21hdGNoID0gc2VsZi5h
ZG1pbl9sb2dpbl9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBpZiBsb2dpbl9tYXRjaCBpcyBu
b3QgTm9uZToKICAgICAgICAgICAgcmV0dXJuIGxvZ2luX21hdGNoLmdyb3VwKDEpLCAiYWRtaW5f
bG9naW4iCiAgICAgICAgaWYgcGF0aCA9PSAiLyI6CiAgICAgICAgICAgIHJldHVybiBOb25lLCAi
cmVkaXJlY3RfYWRtaW4iCiAgICAgICAgYWRtaW5fbWF0Y2ggPSBzZWxmLmFkbWluX3JvdXRlX3Jl
LmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlmIGFkbWluX21hdGNoIGlzIG5vdCBOb25lOgogICAg
ICAgICAgICByZXR1cm4gTm9uZSwgYWRtaW5fbWF0Y2guZ3JvdXAoMSkgb3IgInBhZ2UiCiAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWcqOOA
giIpCgogICAgZGVmIF9pc19kaXJlY3RfbG9jYWxfdHVubmVsKHNlbGYpIC0+IGJvb2w6CiAgICAg
ICAgY2xpZW50X2lwID0gKHNlbGYuY2xpZW50X2FkZHJlc3NbMF0gb3IgIiIpIGlmIHNlbGYuY2xp
ZW50X2FkZHJlc3MgZWxzZSAiIgogICAgICAgIGlmIGNsaWVudF9pcCBub3QgaW4geyIxMjcuMC4w
LjEiLCAiOjoxIiwgIjo6ZmZmZjoxMjcuMC4wLjEifToKICAgICAgICAgICAgcmV0dXJuIEZhbHNl
CiAgICAgICAgcmV0dXJuIG5vdCBhbnkoc2VsZi5oZWFkZXJzLmdldChoZWFkZXIpIGZvciBoZWFk
ZXIgaW4gc2VsZi5wcm94eV9oZWFkZXJzKQoKICAgIGRlZiBfaXNfaHR0cHNfcmVxdWVzdChzZWxm
KSAtPiBib29sOgogICAgICAgIHJldHVybiAoc2VsZi5oZWFkZXJzLmdldCgiWC1Gb3J3YXJkZWQt
UHJvdG8iKSBvciAiIikuc3RyaXAoKS5sb3dlcigpID09ICJodHRwcyIKCiAgICBkZWYgX3Nlc3Np
b25fY29va2llKHNlbGYpIC0+IHN0cjoKICAgICAgICByYXdfY29va2llID0gc2VsZi5oZWFkZXJz
LmdldCgiQ29va2llIikgb3IgIiIKICAgICAgICBmb3IgcGFydCBpbiByYXdfY29va2llLnNwbGl0
KCI7Iik6CiAgICAgICAgICAgIG5hbWUsIHNlcCwgdmFsdWUgPSBwYXJ0LnN0cmlwKCkucGFydGl0
aW9uKCI9IikKICAgICAgICAgICAgaWYgc2VwIGFuZCBuYW1lID09IEFETUlOX1NFU1NJT05fQ09P
S0lFOgogICAgICAgICAgICAgICAgcmV0dXJuIHZhbHVlLnN0cmlwKCkKICAgICAgICByZXR1cm4g
IiIKCiAgICBkZWYgX2F1dGhvcml6ZV9hZG1pbihzZWxmLCBjb25uOiBzcWxpdGUzLkNvbm5lY3Rp
b24pIC0+IHNxbGl0ZTMuUm93OgogICAgICAgIGlmIG5vdCBzZWxmLl9pc19kaXJlY3RfbG9jYWxf
dHVubmVsKCk6CiAgICAgICAgICAgIGlmIG5vdCBpc192YWxpZF9hZG1pbl9zZXNzaW9uKGNvbm4s
IHNlbGYuX3Nlc3Npb25fY29va2llKCkpOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVz
dEVycm9yKDQwMywgIueZu+W9leW3suWkseaViOaIluacquaOiOadg++8jOivt+WcqOacjeWKoeWZ
qOi/kOihjCBzYi11c2VyIGxvZ2luLXVybCDojrflj5bnmbvlvZXpk77mjqXjgIIiKQogICAgICAg
IHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSBpc19hZG1pbj0x
IE9SREVSIEJZIGlkIExJTUlUIDEiKS5mZXRjaG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5vbmU6
CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLlsJrmnKrliJvlu7rnrqHn
kIblkZjotKblj7fvvIzor7flhYjlnKjmnI3liqHlmajov5DooYwgc2ItdXNlciBhZGQgYWRtaW4g
MOOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfc2VuZF9sb2dpbl9yZXF1aXJlZF9w
YWdlKHNlbGYsIG1lc3NhZ2U6IHN0cikgLT4gTm9uZToKICAgICAgICBwYWdlX2h0bWwgPSAoCiAg
ICAgICAgICAgICI8IWRvY3R5cGUgaHRtbD48aHRtbCBsYW5nPSd6aC1DTic+PGhlYWQ+PG1ldGEg
Y2hhcnNldD0ndXRmLTgnPiIKICAgICAgICAgICAgIjxtZXRhIG5hbWU9J3ZpZXdwb3J0JyBjb250
ZW50PSd3aWR0aD1kZXZpY2Utd2lkdGgsaW5pdGlhbC1zY2FsZT0xJz4iCiAgICAgICAgICAgICI8
dGl0bGU+6ZyA6KaB566h55CG5ZGY5o6I5p2DPC90aXRsZT48c3R5bGU+IgogICAgICAgICAgICAi
Ym9keXttYXJnaW46MDttaW4taGVpZ2h0OjEwMHZoO2Rpc3BsYXk6Z3JpZDtwbGFjZS1pdGVtczpj
ZW50ZXI7YmFja2dyb3VuZDojRjZGNkYzO2NvbG9yOiMxODE4MUI7IgogICAgICAgICAgICAiZm9u
dC1mYW1pbHk6SW50ZXIsJ1BpbmdGYW5nIFNDJywnTWljcm9zb2Z0IFlhSGVpJyxzeXN0ZW0tdWks
c2Fucy1zZXJpZjtwYWRkaW5nOjIwcHg7fSIKICAgICAgICAgICAgIi5jYXJke21heC13aWR0aDo0
NjBweDt3aWR0aDoxMDAlO2JhY2tncm91bmQ6I2ZmZjtib3JkZXI6MXB4IHNvbGlkICNFNEU0RTA7
Ym9yZGVyLXJhZGl1czoxNnB4OyIKICAgICAgICAgICAgInBhZGRpbmc6MjhweDtib3gtc2hhZG93
OjAgOHB4IDI0cHggcmdiYSgyNCwyNCwyNywuMDYpO30iCiAgICAgICAgICAgICJoMXttYXJnaW46
MCAwIDEwcHg7Zm9udC1zaXplOjIwcHg7fXB7bWFyZ2luOjAgMCAxNHB4O2NvbG9yOiM1MjUyNUI7
Zm9udC1zaXplOjE0cHg7bGluZS1oZWlnaHQ6MS42O30iCiAgICAgICAgICAgICJjb2Rle2Rpc3Bs
YXk6YmxvY2s7cGFkZGluZzoxMHB4IDEycHg7Ym9yZGVyLXJhZGl1czoxMHB4O2JhY2tncm91bmQ6
I0Y0RjRGMDtjb2xvcjojMEY3NjZFOyIKICAgICAgICAgICAgImZvbnQtZmFtaWx5OnVpLW1vbm9z
cGFjZSxTRk1vbm8tUmVndWxhcixDb25zb2xhcyxtb25vc3BhY2U7Zm9udC1zaXplOjEzcHg7fSIK
ICAgICAgICAgICAgIjwvc3R5bGU+PC9oZWFkPjxib2R5PjxkaXYgY2xhc3M9J2NhcmQnPiIKICAg
ICAgICAgICAgIjxoMT7nrqHnkIbmjqfliLblj7DmnKrnmbvlvZU8L2gxPiIKICAgICAgICAgICAg
ZiI8cD57aHRtbC5lc2NhcGUobWVzc2FnZSl9PC9wPiIKICAgICAgICAgICAgIjxwPuivt+WcqCBW
UFMg57uI56uv5omn6KGM5Lul5LiL5ZG95Luk6I635Y+W5LiA5qyh5oCn55m75b2V6ZO+5o6l77yI
54K55Ye75ZCO5pys5rWP6KeI5Zmo5bCG5L+d5oyBIDMwIOWkqeWFjeWvhuiuv+mXriA8Y29kZT4v
YWRtaW48L2NvZGU+77yJ77yaPC9wPiIKICAgICAgICAgICAgIjxjb2RlPnNiLXVzZXIgbG9naW4t
dXJsPC9jb2RlPiIKICAgICAgICAgICAgIjwvZGl2PjwvYm9keT48L2h0bWw+IgogICAgICAgICku
ZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgc2VsZi5fc2VuZF9ieXRlcyg0MDMsIHBhZ2VfaHRtbCwg
InRleHQvaHRtbDsgY2hhcnNldD11dGYtOCIpCgogICAgZGVmIF9hdXRoZW50aWNhdGVfc3Vic2Ny
aXB0aW9uKHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdG9rZW46IHN0cikgLT4gc3Fs
aXRlMy5Sb3c6CiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJz
IFdIRVJFIHRva2VuPT8iLCAodG9rZW4sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHJvdyBpcyBO
b25lIG9yIG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDQwMywgIuiuoumYheS7pOeJjOaXoOaViOaIlueUqOaIt+W3suWBnOeUqOOAgiIpCiAgICAg
ICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfanNvbl9ib2R5KHNlbGYpIC0+IGRpY3Rbc3RyLCBvYmpl
Y3RdOgogICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAgICAgcmF3X2xl
bmd0aCA9IHNlbGYuaGVhZGVycy5nZXQoIkNvbnRlbnQtTGVuZ3RoIikKICAgICAgICB0cnk6CiAg
ICAgICAgICAgIGxlbmd0aCA9IGludChyYXdfbGVuZ3RoIG9yICIiKQogICAgICAgIGV4Y2VwdCBW
YWx1ZUVycm9yIGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwg
Iuivt+axgumVv+W6puaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAgaWYgbGVuZ3RoIDwgMCBv
ciBsZW5ndGggPiBzZWxmLm1heF9ib2R5X2J5dGVzOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1
ZXN0RXJyb3IoNDEzLCAi6K+35rGC5YaF5a656L+H5aSn44CCIikKICAgICAgICB0cnk6CiAgICAg
ICAgICAgIGRhdGEgPSBqc29uLmxvYWRzKHNlbGYucmZpbGUucmVhZChsZW5ndGgpKQogICAgICAg
IGV4Y2VwdCAoanNvbi5KU09ORGVjb2RlRXJyb3IsIFVuaWNvZGVEZWNvZGVFcnJvcikgYXMgZXhj
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNPTiDlhoXlrrnml6Dm
lYjjgIIiKSBmcm9tIGV4YwogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGRhdGEsIGRpY3QpOgog
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAiSlNPTiDpobblsYLlv4Xpobvm
mK/lr7nosaHjgIIiKQogICAgICAgIHJldHVybiBkYXRhCgogICAgZGVmIF9yZXF1aXJlX3dyaXRl
X2hlYWRlcnMoc2VsZikgLT4gTm9uZToKICAgICAgICBpZiBzZWxmLmhlYWRlcnMuZ2V0KCJYLVNC
LUFkbWluIikgIT0gIjEiOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi
57y65bCR566h55CG5pON5L2c56Gu6K6k5qCH5aS044CCIikKICAgICAgICBpZiBub3Qgc2VsZi5o
ZWFkZXJzLmdldCgiQ29udGVudC1UeXBlIiwgIiIpLmxvd2VyKCkuc3RhcnRzd2l0aCgiYXBwbGlj
YXRpb24vanNvbiIpOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDE1LCAi6K+3
5rGC5YaF5a655b+F6aG75pivIEpTT07jgIIiKQoKICAgIEBjb250ZXh0bGliLmNvbnRleHRtYW5h
Z2VyCiAgICBkZWYgX2FkbWluX2Nvbm5lY3Rpb24oc2VsZik6CiAgICAgICAgd2l0aCBwcm9jZXNz
X2xvY2soKToKICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgpKSBh
cyBjb25uOgogICAgICAgICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5fYXV0aG9yaXplX2FkbWlu
KGNvbm4pCgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5fcmVh
ZG9ubHlfY29ubmVjdGlvbihzZWxmKToKICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhj
b25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgIHlpZWxkIGNvbm4sIHNlbGYu
X2F1dGhvcml6ZV9hZG1pbihjb25uKQoKICAgIEBzdGF0aWNtZXRob2QKICAgIGRlZiBfcXVpZXRf
Y2FsbChmdW5jdGlvbiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5O
YW1lc3BhY2UsICpleHRyYTogb2JqZWN0KSAtPiBOb25lOgogICAgICAgIHdpdGggY29udGV4dGxp
Yi5yZWRpcmVjdF9zdGRvdXQoaW8uU3RyaW5nSU8oKSk6CiAgICAgICAgICAgIGZ1bmN0aW9uKGNv
bm4sIGFyZ3MsICpleHRyYSkKCiAgICBAc3RhdGljbWV0aG9kCiAgICBkZWYgX3dlYl91c2VyKGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikgLT4gc3FsaXRlMy5Sb3c6CiAg
ICAgICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaCh1c2VybmFtZSk6CiAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQog
ICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB1c2Vy
bmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCkKICAgICAgICBpZiByb3cgaXMgTm9uZToK
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIueUqOaIt+S4jeWtmOWcqOOA
giIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfZGlzcGF0Y2goc2VsZikgLT4gTm9uZToK
ICAgICAgICB0b2tlbiwgcmVzb3VyY2UgPSBzZWxmLl9yb3V0ZSgpCiAgICAgICAgcXVlcnlfcGFy
YW1zID0gdXJsbGliLnBhcnNlLnBhcnNlX3FzKHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBh
dGgpLnF1ZXJ5KQogICAgICAgIGlmICgKICAgICAgICAgICAgc2VsZi5jb21tYW5kID09ICJHRVQi
CiAgICAgICAgICAgIGFuZCByZXNvdXJjZSA9PSAicHJveGllcyIKICAgICAgICAgICAgYW5kIChx
dWVyeV9wYXJhbXMuZ2V0KCJwb29sIikgb3IgWyIiXSlbMF0gPT0gImF1dG8iCiAgICAgICAgKToK
ICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdF9yZWFkb25seSgpKSBh
cyBjb25uOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNjcmlw
dGlvbihjb25uLCB0b2tlbikKICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJlbmRlcl91c2Vy
X2F1dG9fcG9vbF9wcm94aWVzX3lhbWwoY29ubiwgcm93KS5lbmNvZGUoInV0Zi04IikKICAgICAg
ICAgICAgc2VsZi5fc2VuZF9ieXRlcygyMDAsIHlhbWxfYm9keSwgInRleHQveWFtbDsgY2hhcnNl
dD11dGYtOCIpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQgPT0g
IkdFVCIgYW5kIHJlc291cmNlIGluIHsiY2xhc2gtY2FtcHVzLWZyZWUiLCAicHJveGllcyJ9Ogog
ICAgICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250
ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHJv
dyA9IHNlbGYuX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oY29ubiwgdG9rZW4pCiAgICAgICAg
ICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9VHJ1ZSwgZW5mb3JjZV9wb2xp
Y3k9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1Qg
KiBGUk9NIHVzZXJzIFdIRVJFIGlkPT8iLCAocm93WyJpZCJdLCkpLmZldGNob25lKCkKICAgICAg
ICAgICAgICAgICAgICBldmVyeW9uZSA9IGFsbF91c2Vycyhjb25uKQogICAgICAgICAgICAgICAg
ICAgIG1vbnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgICAgICAg
ICAgICAgICAgIHRhcmdldCA9IFVTRVJTX0RJUiAvIHRva2VuIC8gcmVzb3VyY2UKICAgICAgICAg
ICAgICAgICAgICBpZiBub3QgdGFyZ2V0LmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwNCwgIuiuoumYheaWh+S7tuS4jeWtmOWcqO+8jOiv
t+i/kOihjCBzYi11c2VyIHJlbmRlcuOAgiIpCiAgICAgICAgICAgICAgICAgICAgaGVhZGVycyA9
IHsKICAgICAgICAgICAgICAgICAgICAgICAgIlN1YnNjcmlwdGlvbi1Vc2VyaW5mbyI6IHN1YnNj
cmlwdGlvbl91c2VyaW5mb19oZWFkZXIoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICByb3cs
IGV2ZXJ5b25lLCBtb250aGx5X3F1b3RhCiAgICAgICAgICAgICAgICAgICAgICAgICksCiAgICAg
ICAgICAgICAgICAgICAgICAgICJQcm9maWxlLVVwZGF0ZS1JbnRlcnZhbCI6ICIxIiwKICAgICAg
ICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICAgICAgaWYgcmVzb3VyY2UgPT0gImNsYXNo
LWNhbXB1cy1mcmVlIjoKICAgICAgICAgICAgICAgICAgICAgICAgaGVhZGVyc1siQ29udGVudC1E
aXNwb3NpdGlvbiJdID0gc3Vic2NyaXB0aW9uX2NvbnRlbnRfZGlzcG9zaXRpb24ocm93KQogICAg
ICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoCiAgICAgICAgICAgICAgICAgICAgICAg
IDIwMCwKICAgICAgICAgICAgICAgICAgICAgICAgdGFyZ2V0LnJlYWRfYnl0ZXMoKSwKICAgICAg
ICAgICAgICAgICAgICAgICAgInRleHQveWFtbDsgY2hhcnNldD11dGYtOCIsCiAgICAgICAgICAg
ICAgICAgICAgICAgIGhlYWRlcnMsCiAgICAgICAgICAgICAgICAgICAgKQogICAgICAgICAgICBy
ZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAi
ZGlyZWN0LXJ1bGVzIjoKICAgICAgICAgICAgbW9kZV9wYXJhbSA9IChxdWVyeV9wYXJhbXMuZ2V0
KCJtb2RlIikgb3IgWyIiXSlbMF0KICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3Npbmco
Y29ubmVjdF9yZWFkb25seSgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5f
YXV0aGVudGljYXRlX3N1YnNjcmlwdGlvbihjb25uLCB0b2tlbikKICAgICAgICAgICAgICAgIGlm
IG1vZGVfcGFyYW0gPT0gIm5pZ2h0LWNuIjoKICAgICAgICAgICAgICAgICAgICB5YW1sX2JvZHkg
PSByZW5kZXJfdXNlcl9uaWdodF9jbl9ydWxlc195YW1sKGNvbm4sIHJvdykuZW5jb2RlKCJ1dGYt
OCIpCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9
IHJlbmRlcl91c2VyX2RpcmVjdF9ydWxlc195YW1sKGNvbm4sIHJvdykuZW5jb2RlKCJ1dGYtOCIp
CiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMjAwLCB5YW1sX2JvZHksICJ0ZXh0L3lhbWw7
IGNoYXJzZXQ9dXRmLTgiKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21t
YW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAiYWRtaW5fbG9naW4iOgogICAgICAgICAgICBh
c3NlcnQgdG9rZW4gaXMgbm90IE5vbmUKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToK
ICAgICAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29u
bjoKICAgICAgICAgICAgICAgICAgICBzZXNzaW9uX2lkID0gY29uc3VtZV9hZG1pbl9sb2dpbl90
b2tlbihjb25uLCB0b2tlbikKICAgICAgICAgICAgaWYgbm90IHNlc3Npb25faWQ6CiAgICAgICAg
ICAgICAgICBzZWxmLl9zZW5kX2xvZ2luX3JlcXVpcmVkX3BhZ2UoIuivpeS4gOasoeaAp+eZu+W9
lemTvuaOpeW3sui/h+acn+aIluW3suiiq+S9v+eUqO+8jOivt+mHjeaWsOeUn+aIkOOAgiIpCiAg
ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VjdXJlX2F0dHIgPSAiOyBTZWN1cmUi
IGlmIHNlbGYuX2lzX2h0dHBzX3JlcXVlc3QoKSBlbHNlICIiCiAgICAgICAgICAgIGNvb2tpZV92
YWwgPSAoCiAgICAgICAgICAgICAgICBmIntBRE1JTl9TRVNTSU9OX0NPT0tJRX09e3Nlc3Npb25f
aWR9OyBQYXRoPS9hZG1pbjsgIgogICAgICAgICAgICAgICAgZiJIdHRwT25seTsgU2FtZVNpdGU9
TGF4e3NlY3VyZV9hdHRyfTsgTWF4LUFnZT17QURNSU5fU0VTU0lPTl9UVExfU0VDT05EU30iCiAg
ICAgICAgICAgICkKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRlcygKICAgICAgICAgICAgICAg
IDMwMiwKICAgICAgICAgICAgICAgIGIiIiwKICAgICAgICAgICAgICAgICJ0ZXh0L3BsYWluOyBj
aGFyc2V0PXV0Zi04IiwKICAgICAgICAgICAgICAgIHsiTG9jYXRpb24iOiAiL2FkbWluIiwgIlNl
dC1Db29raWUiOiBjb29raWVfdmFsfSwKICAgICAgICAgICAgKQogICAgICAgICAgICByZXR1cm4K
CiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9sb2dvdXQiIGFuZCBzZWxmLmNvbW1hbmQgPT0g
IlBPU1QiOgogICAgICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAg
ICAgICBzaWQgPSBzZWxmLl9zZXNzaW9uX2Nvb2tpZSgpCiAgICAgICAgICAgIHdpdGggcHJvY2Vz
c19sb2NrKCk6CiAgICAgICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0
KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICAgICAgcmV2b2tlX2FkbWluX3Nlc3Npb24oY29u
biwgc2lkKQogICAgICAgICAgICBzZWN1cmVfYXR0ciA9ICI7IFNlY3VyZSIgaWYgc2VsZi5faXNf
aHR0cHNfcmVxdWVzdCgpIGVsc2UgIiIKICAgICAgICAgICAgY2xlYXJfY29va2llID0gZiJ7QURN
SU5fU0VTU0lPTl9DT09LSUV9PTsgUGF0aD0vYWRtaW47IEh0dHBPbmx5OyBTYW1lU2l0ZT1MYXh7
c2VjdXJlX2F0dHJ9OyBNYXgtQWdlPTAiCiAgICAgICAgICAgIGJvZHkgPSBqc29uLmR1bXBzKHsi
b2siOiBUcnVlfSwgZW5zdXJlX2FzY2lpPUZhbHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLmVu
Y29kZSgidXRmLTgiKQogICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKDIwMCwgYm9keSwgImFw
cGxpY2F0aW9uL2pzb247IGNoYXJzZXQ9dXRmLTgiLCB7IlNldC1Db29raWUiOiBjbGVhcl9jb29r
aWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQi
IGFuZCByZXNvdXJjZSA9PSAicmVkaXJlY3RfYWRtaW4iOgogICAgICAgICAgICBzZWxmLl9zZW5k
X2J5dGVzKDMwMiwgYiIiLCAidGV4dC9wbGFpbjsgY2hhcnNldD11dGYtOCIsIHsiTG9jYXRpb24i
OiAiL2FkbWluIn0pCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQg
PT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJwYWdlIjoKICAgICAgICAgICAgdHJ5OgogICAgICAg
ICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKCk6CiAgICAgICAg
ICAgICAgICAgICAgcGFzcwogICAgICAgICAgICAgICAgaWYgbm90IEFETUlOX1BBR0VfUEFUSC5p
c19maWxlKCk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDUwMywg
IueuoeeQhuWRmOmhtemdouWwmuacquWuieijheOAgiIpCiAgICAgICAgICAgICAgICBzZWxmLl9z
ZW5kX2J5dGVzKDIwMCwgQURNSU5fUEFHRV9QQVRILnJlYWRfYnl0ZXMoKSwgInRleHQvaHRtbDsg
Y2hhcnNldD11dGYtOCIpCiAgICAgICAgICAgIGV4Y2VwdCBXZWJSZXF1ZXN0RXJyb3IgYXMgZXhj
OgogICAgICAgICAgICAgICAgaWYgZXhjLnN0YXR1cyA9PSA0MDM6CiAgICAgICAgICAgICAgICAg
ICAgc2VsZi5fc2VuZF9sb2dpbl9yZXF1aXJlZF9wYWdlKHN0cihleGMpKQogICAgICAgICAgICAg
ICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgcmFpc2UKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvc3lzdGVtIiBhbmQgc2VsZi5jb21tYW5kID09ICJH
RVQiOgogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKToK
ICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgcGF5bG9hZCA9IHdlYl9zeXN0ZW1fcGF5
bG9hZCgpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAg
ICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2hpc3RvcnkiIGFuZCBzZWxm
LmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHBhcmFtcyA9IHVybGxpYi5wYXJzZS5wYXJz
ZV9xcygKICAgICAgICAgICAgICAgIHVybGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnF1
ZXJ5LCBrZWVwX2JsYW5rX3ZhbHVlcz1UcnVlCiAgICAgICAgICAgICkKICAgICAgICAgICAgcmF3
X2RheXMgPSBwYXJhbXMuZ2V0KCJkYXlzIiwgWyIzMCJdKVswXS5zdHJpcCgpCiAgICAgICAgICAg
IGlmIG5vdCByYXdfZGF5czoKICAgICAgICAgICAgICAgIGRheXMgPSAzMAogICAgICAgICAgICBl
bGlmIHJhd19kYXlzLmlzZGlnaXQoKToKICAgICAgICAgICAgICAgIGRheXMgPSBpbnQocmF3X2Rh
eXMpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoCiAgICAgICAgICAgICAgICAgICAgNDAwLCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlM
WV9VU0FHRV9SRVRFTlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw44CCIgogICAgICAgICAgICAg
ICAgKQogICAgICAgICAgICB1c2VybmFtZSA9IHBhcmFtcy5nZXQoInVzZXJuYW1lIiwgWyIiXSlb
MF0KICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKCkgYXMg
KGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gd2ViX2hpc3RvcnlfcGF5
bG9hZChjb25uLCBkYXlzPWRheXMsIHVzZXJuYW1lPXVzZXJuYW1lKQogICAgICAgICAgICBzZWxm
Ll9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYg
cmVzb3VyY2UgPT0gImFwaS9kaXJlY3QtcnVsZXMvY2hlY2siIGFuZCBzZWxmLmNvbW1hbmQgPT0g
IlBPU1QiOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAg
ZG9tYWlucyA9IGRhdGEuZ2V0KCJkb21haW5zIikKICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFu
Y2UoZG9tYWlucywgbGlzdCk6CiAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3Io
NDAwLCAiZG9tYWlucyDlv4XpobvmmK/lrZfnrKbkuLLliJfooajjgIIiKQogICAgICAgICAgICB3
aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKToKICAgICAgICAgICAgICAgIHBh
c3MKICAgICAgICAgICAgcGF5bG9hZCA9IGNoZWNrX2RpcmVjdF9kb21haW5zKGRvbWFpbnMpCiAg
ICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVy
bgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYuY29t
bWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9yZWFkb25seV9jb25u
ZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gZGly
ZWN0X3J1bGVzX2FwaV9wYXlsb2FkKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigy
MDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAi
YXBpL2RpcmVjdC1ydWxlcyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUFVUIjoKICAgICAgICAgICAg
ZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29u
bmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcGF5bG9hZCA9IHNh
dmVfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uLCBkYXRhKQogICAgICAgICAgICAgICAgcmVuZGVy
X3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5
bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvdXNl
cnMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBhZG1pbik6CiAgICAgICAgICAgICAgICBzZWxmLl9z
ZW5kX2pzb24oMjAwLCB3ZWJfdXNlcnNfcGF5bG9hZChjb25uLCBhZG1pbikpCiAgICAgICAgICAg
IHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL3VzZXJzIiBhbmQgc2VsZi5jb21t
YW5kID09ICJQT1NUIjoKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAg
ICAgICAgIHVzZXJuYW1lID0gZGF0YS5nZXQoInVzZXJuYW1lIikKICAgICAgICAgICAgcXVvdGFf
Z2IgPSBkYXRhLmdldCgicXVvdGFfZ2IiKQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZSh1
c2VybmFtZSwgc3RyKSBvciBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKHVzZXJuYW1lKToKICAg
ICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3lj6rog73l
jIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvliJLnur/lkozov57lrZfnrKbvvIzplb/luqYgMS0z
MuOAgiIpCiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UocXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBp
c2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZsb2F0KSk6CiAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM
5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgbm90ZSA9IHBhcnNlX25vdGUoZGF0YS5nZXQo
Im5vdGUiLCAiIikpIGlmICJub3RlIiBpbiBkYXRhIGVsc2UgIiIKICAgICAgICAgICAgZXhwaXJl
c19hdCA9IHBhcnNlX2V4cGlyZXNfYXQoZGF0YS5nZXQoImV4cGlyZXNfYXQiLCAiIikpIGlmICJl
eHBpcmVzX2F0IiBpbiBkYXRhIGVsc2UgIiIKICAgICAgICAgICAgc3ViX21vZGUgPSBwYXJzZV9z
dWJfbW9kZShkYXRhLmdldCgic3ViX21vZGUiLCAiY2FtcHVzIikpIGlmICJzdWJfbW9kZSIgaW4g
ZGF0YSBlbHNlICJjYW1wdXMiCiAgICAgICAgICAgIHByaW9yaXR5ID0gcGFyc2VfcHJpb3JpdHko
ZGF0YS5nZXQoInByaW9yaXR5IiwgInN0YW5kYXJkIiksIGlzX2FkbWluPUZhbHNlKSBpZiAicHJp
b3JpdHkiIGluIGRhdGEgZWxzZSAic3RhbmRhcmQiCiAgICAgICAgICAgIGFzc2lnbmVkX2lwcyA9
ICgKICAgICAgICAgICAgICAgIHBhcnNlX2Fzc2lnbmVkX2lwcyhkYXRhLmdldCgiYXNzaWduZWRf
aXBzIiwgW10pLCB2YWxpZGF0ZV9hdmFpbGFibGU9VHJ1ZSkKICAgICAgICAgICAgICAgIGlmICJh
c3NpZ25lZF9pcHMiIGluIGRhdGEKICAgICAgICAgICAgICAgIGVsc2UgW10KICAgICAgICAgICAg
KQogICAgICAgICAgICBkb3duX21icHMgPSBwYXJzZV9zcGVlZF9tYnBzKGRhdGEuZ2V0KCJkb3du
X21icHMiLCAwKSwgIuS4i+i9veS4iumZkCIpIGlmICJkb3duX21icHMiIGluIGRhdGEgZWxzZSAw
CiAgICAgICAgICAgIHVwX21icHMgPSBwYXJzZV9zcGVlZF9tYnBzKGRhdGEuZ2V0KCJ1cF9tYnBz
IiwgMCksICLkuIrkvKDkuIrpmZAiKSBpZiAidXBfbWJwcyIgaW4gZGF0YSBlbHNlIDAKICAgICAg
ICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAg
ICAgICAgICAgICAgICBpZiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAxIEZST00gdXNlcnMgV0hFUkUg
dXNlcm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpOgogICAgICAgICAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDksICLnlKjmiLflt7LlrZjlnKjjgIIiKQogICAgICAg
ICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbCgKICAgICAgICAgICAgICAgICAgICBjbWRfYWRkLAog
ICAgICAgICAgICAgICAgICAgIGNvbm4sCiAgICAgICAgICAgICAgICAgICAgYXJncGFyc2UuTmFt
ZXNwYWNlKAogICAgICAgICAgICAgICAgICAgICAgICB1c2VybmFtZT11c2VybmFtZSwKICAgICAg
ICAgICAgICAgICAgICAgICAgcXVvdGFfZ2I9c3RyKHF1b3RhX2diKSwKICAgICAgICAgICAgICAg
ICAgICAgICAgbm90ZT1ub3RlLAogICAgICAgICAgICAgICAgICAgICAgICBleHBpcmVzX2F0PWV4
cGlyZXNfYXQsCiAgICAgICAgICAgICAgICAgICAgICAgIHN1Yl9tb2RlPXN1Yl9tb2RlLAogICAg
ICAgICAgICAgICAgICAgICAgICBwcmlvcml0eT1wcmlvcml0eSwKICAgICAgICAgICAgICAgICAg
ICAgICAgYXNzaWduZWRfaXBzPWFzc2lnbmVkX2lwcywKICAgICAgICAgICAgICAgICAgICAgICAg
ZG93bl9tYnBzPWRvd25fbWJwcywKICAgICAgICAgICAgICAgICAgICAgICAgdXBfbWJwcz11cF9t
YnBzLAogICAgICAgICAgICAgICAgICAgICksCiAgICAgICAgICAgICAgICApCiAgICAgICAgICAg
IHNlbGYuX3NlbmRfanNvbigyMDEsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgog
ICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvc2VydmVyLXF1b3RhIiBhbmQgc2VsZi5jb21tYW5k
ID09ICJQQVRDSCI6CiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAg
ICAgICBoYXNfcXVvdGEgPSAicXVvdGFfdGIiIGluIGRhdGEKICAgICAgICAgICAgaGFzX3Jlc2V0
X2RheSA9ICJiaWxsaW5nX3Jlc2V0X2RheSIgaW4gZGF0YQogICAgICAgICAgICBoYXNfYXV0b19k
aXNhYmxlID0gImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIiBpbiBkYXRhCiAgICAgICAgICAgIGhh
c19xb3NfZW5hYmxlZCA9ICJxb3NfZW5hYmxlZCIgaW4gZGF0YQogICAgICAgICAgICBoYXNfcW9z
X3RvdGFsID0gInFvc190b3RhbF9tYnBzIiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19xb3NfcHJv
ZmlsZSA9ICJxb3NfcHJvZmlsZSIgaW4gZGF0YQogICAgICAgICAgICBoYXNfbmlnaHRfZW5hYmxl
ZCA9ICJuaWdodF9mcmVlX2VuYWJsZWQiIGluIGRhdGEKICAgICAgICAgICAgaGFzX25pZ2h0X3N0
YXJ0ID0gIm5pZ2h0X2ZyZWVfc3RhcnQiIGluIGRhdGEKICAgICAgICAgICAgaGFzX25pZ2h0X2Vu
ZCA9ICJuaWdodF9mcmVlX2VuZCIgaW4gZGF0YQogICAgICAgICAgICBpZiBub3QgKAogICAgICAg
ICAgICAgICAgaGFzX3F1b3RhCiAgICAgICAgICAgICAgICBvciBoYXNfcmVzZXRfZGF5CiAgICAg
ICAgICAgICAgICBvciBoYXNfYXV0b19kaXNhYmxlCiAgICAgICAgICAgICAgICBvciBoYXNfcW9z
X2VuYWJsZWQKICAgICAgICAgICAgICAgIG9yIGhhc19xb3NfdG90YWwKICAgICAgICAgICAgICAg
IG9yIGhhc19xb3NfcHJvZmlsZQogICAgICAgICAgICAgICAgb3IgaGFzX25pZ2h0X2VuYWJsZWQK
ICAgICAgICAgICAgICAgIG9yIGhhc19uaWdodF9zdGFydAogICAgICAgICAgICAgICAgb3IgaGFz
X25pZ2h0X2VuZAogICAgICAgICAgICApOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVz
dEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4gOS4quacieaViOeahOacjeWKoeWZqOmFjemi
neOAgei0puWNleOAgVFvU+aIluWknOmXtOWFjei0ueaXtuauteiuvue9ruWtl+auteOAgiIpCiAg
ICAgICAgICAgIHF1b3RhX2J5dGVzOiBpbnQgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBo
YXNfcXVvdGE6CiAgICAgICAgICAgICAgICBxdW90YV90YiA9IGRhdGEuZ2V0KCJxdW90YV90YiIp
CiAgICAgICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX3RiLCBib29sKSBvciBub3QgaXNp
bnN0YW5jZShxdW90YV90YiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/m
lbDlrZfvvIzljZXkvY3kuLogVELjgIIiKQogICAgICAgICAgICAgICAgcXVvdGFfYnl0ZXMgPSBw
YXJzZV9zZXJ2ZXJfcXVvdGFfdGIoc3RyKHF1b3RhX3RiKSkKICAgICAgICAgICAgcmVzZXRfZGF5
OiBpbnQgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcmVzZXRfZGF5OgogICAgICAg
ICAgICAgICAgcmVzZXRfZGF5ID0gcGFyc2VfYmlsbGluZ19yZXNldF9kYXkoZGF0YS5nZXQoImJp
bGxpbmdfcmVzZXRfZGF5IikpCiAgICAgICAgICAgIGF1dG9fZGlzYWJsZTogYm9vbCB8IE5vbmUg
PSBOb25lCiAgICAgICAgICAgIGlmIGhhc19hdXRvX2Rpc2FibGU6CiAgICAgICAgICAgICAgICBy
YXdfYXV0byA9IGRhdGEuZ2V0KCJhdXRvX2Rpc2FibGVfb3Zlcl9xdW90YSIpCiAgICAgICAgICAg
ICAgICBpZiBub3QgaXNpbnN0YW5jZShyYXdfYXV0bywgYm9vbCk6CiAgICAgICAgICAgICAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgImF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhIOW/
hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgICAgICAgICBhdXRvX2Rpc2FibGUgPSByYXdf
YXV0bwogICAgICAgICAgICBuZXdfcW9zX2VuYWJsZWQ6IGJvb2wgfCBOb25lID0gTm9uZQogICAg
ICAgICAgICBpZiBoYXNfcW9zX2VuYWJsZWQ6CiAgICAgICAgICAgICAgICByYXdfcW9zID0gZGF0
YS5nZXQoInFvc19lbmFibGVkIikKICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHJh
d19xb3MsIGJvb2wpOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0
MDAsICJxb3NfZW5hYmxlZCDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAg
bmV3X3Fvc19lbmFibGVkID0gcmF3X3FvcwogICAgICAgICAgICBuZXdfcW9zX3RvdGFsOiBpbnQg
fCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfcW9zX3RvdGFsOgogICAgICAgICAgICAg
ICAgbmV3X3Fvc190b3RhbCA9IHBhcnNlX3Fvc190b3RhbF9tYnBzKGRhdGEuZ2V0KCJxb3NfdG90
YWxfbWJwcyIpKQogICAgICAgICAgICBuZXdfcW9zX3Byb2ZpbGU6IHN0ciB8IE5vbmUgPSBOb25l
CiAgICAgICAgICAgIGlmIGhhc19xb3NfcHJvZmlsZToKICAgICAgICAgICAgICAgIG5ld19xb3Nf
cHJvZmlsZSA9IHBhcnNlX3Fvc19wcm9maWxlKGRhdGEuZ2V0KCJxb3NfcHJvZmlsZSIpKQogICAg
ICAgICAgICBuZXdfbmlnaHRfZW5hYmxlZDogYm9vbCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAg
IGlmIGhhc19uaWdodF9lbmFibGVkOgogICAgICAgICAgICAgICAgcmF3X25pZ2h0ID0gZGF0YS5n
ZXQoIm5pZ2h0X2ZyZWVfZW5hYmxlZCIpCiAgICAgICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5j
ZShyYXdfbmlnaHQsIGJvb2wpOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDAsICJuaWdodF9mcmVlX2VuYWJsZWQg5b+F6aG75piv5biD5bCU5YC844CCIikKICAg
ICAgICAgICAgICAgIG5ld19uaWdodF9lbmFibGVkID0gcmF3X25pZ2h0CiAgICAgICAgICAgIHdp
dGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAg
ICAgICAgaWYgaGFzX25pZ2h0X3N0YXJ0IG9yIGhhc19uaWdodF9lbmQ6CiAgICAgICAgICAgICAg
ICAgICAgY3VyX3N0YXJ0LCBjdXJfZW5kID0gbmlnaHRfZnJlZV93aW5kb3coY29ubikKICAgICAg
ICAgICAgICAgICAgICByZXFfc3RhcnQgPSBkYXRhLmdldCgibmlnaHRfZnJlZV9zdGFydCIpIGlm
IGhhc19uaWdodF9zdGFydCBlbHNlIGN1cl9zdGFydAogICAgICAgICAgICAgICAgICAgIHJlcV9l
bmQgPSBkYXRhLmdldCgibmlnaHRfZnJlZV9lbmQiKSBpZiBoYXNfbmlnaHRfZW5kIGVsc2UgY3Vy
X2VuZAogICAgICAgICAgICAgICAgICAgIHZhbGlkYXRlX25pZ2h0X2ZyZWVfd2luZG93KHJlcV9z
dGFydCwgcmVxX2VuZCkKICAgICAgICAgICAgICAgIGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25l
OgogICAgICAgICAgICAgICAgICAgIHNldF9zZXJ2ZXJfbW9udGhseV9xdW90YShjb25uLCBxdW90
YV9ieXRlcykKICAgICAgICAgICAgICAgIGlmIHJlc2V0X2RheSBpcyBub3QgTm9uZToKICAgICAg
ICAgICAgICAgICAgICBzZXRfYmlsbGluZ19yZXNldF9kYXkoY29ubiwgcmVzZXRfZGF5KQogICAg
ICAgICAgICAgICAgaWYgYXV0b19kaXNhYmxlIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAg
ICAgIHNldF9hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uLCBhdXRvX2Rpc2FibGUpCiAgICAg
ICAgICAgICAgICBpZiBuZXdfcW9zX2VuYWJsZWQgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAg
ICAgICAgc2V0X3Fvc19lbmFibGVkKGNvbm4sIG5ld19xb3NfZW5hYmxlZCkKICAgICAgICAgICAg
ICAgIGlmIG5ld19xb3NfdG90YWwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0
X3Fvc190b3RhbF9tYnBzKGNvbm4sIG5ld19xb3NfdG90YWwpCiAgICAgICAgICAgICAgICBpZiBu
ZXdfcW9zX3Byb2ZpbGUgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0X3Fvc19w
cm9maWxlKGNvbm4sIG5ld19xb3NfcHJvZmlsZSkKICAgICAgICAgICAgICAgIGlmIGhhc19uaWdo
dF9zdGFydCBvciBoYXNfbmlnaHRfZW5kOgogICAgICAgICAgICAgICAgICAgIHNldF9uaWdodF9m
cmVlX3dpbmRvdyhjb25uLCByZXFfc3RhcnQsIHJlcV9lbmQpCiAgICAgICAgICAgICAgICBpZiBu
ZXdfbmlnaHRfZW5hYmxlZCBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRfbmln
aHRfZnJlZV9lbmFibGVkKGNvbm4sIG5ld19uaWdodF9lbmFibGVkKQogICAgICAgICAgICAgICAg
cmFuX3J1bnRpbWUgPSBGYWxzZQogICAgICAgICAgICAgICAgbmVlZHNfc3ViX3JlbmRlciA9ICgK
ICAgICAgICAgICAgICAgICAgICBxdW90YV9ieXRlcyBpcyBub3QgTm9uZQogICAgICAgICAgICAg
ICAgICAgIG9yIG5ld19uaWdodF9lbmFibGVkIGlzIG5vdCBOb25lCiAgICAgICAgICAgICAgICAg
ICAgb3IgaGFzX25pZ2h0X3N0YXJ0CiAgICAgICAgICAgICAgICAgICAgb3IgaGFzX25pZ2h0X2Vu
ZAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgaWYgYXV0b19kaXNhYmxlIGlzIFRy
dWU6CiAgICAgICAgICAgICAgICAgICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRfcG9ydHMgPSBl
bmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICAgICAgICAgICAgICBpZiBwb2xpY3lf
Y2hhbmdlZDoKICAgICAgICAgICAgICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1v
dmVkX3BvcnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkKICAgICAgICAgICAgICAgICAgICAgICAg
cmFuX3J1bnRpbWUgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgZWxpZiBuZWVkc19zdWJfcmVu
ZGVyIGFuZCBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgICAgICAgICAgICAgICAgIHJlbmRlcl9z
dWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgICAgICBlbGlmIG5lZWRzX3N1Yl9yZW5kZXIg
YW5kIGFsbF91c2Vycyhjb25uKToKICAgICAgICAgICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0
aW9ucyhjb25uKQogICAgICAgICAgICAgICAgaWYgKG5ld19xb3NfZW5hYmxlZCBpcyBub3QgTm9u
ZSBvciBuZXdfcW9zX3RvdGFsIGlzIG5vdCBOb25lIG9yIG5ld19xb3NfcHJvZmlsZSBpcyBub3Qg
Tm9uZSkgYW5kIG5vdCByYW5fcnVudGltZToKICAgICAgICAgICAgICAgICAgICBzeW5jX3Fvc19h
bmRfdGNfbGltaXRzKGNvbm4pCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2si
OiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNo
KHIiYXBpL3VzZXJzLyhbXi9dKykvcmVzZXQtY3JlZGVudGlhbHMiLCByZXNvdXJjZSkKICAgICAg
ICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQT1NUIjoKICAgICAgICAgICAgc2VsZi5f
cmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFy
c2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9j
b25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxm
Ll93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRt
aW4iXToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN
6IO95Zyo572R6aG15Lit6YeN572u566h55CG5ZGY5Yet5o2u44CCIikKICAgICAgICAgICAgICAg
IGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkK
ICAgICAgICAgICAgICAgIG5ld190b2tlbiA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgICAg
ICAgICAgICAgbmV3X3Bhc3N3b3JkID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICAgICAgICAg
ICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQg
dG9rZW49PywgcGFzc3dvcmQ9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAg
ICAgICAgICAgIChuZXdfdG9rZW4sIG5ld19wYXNzd29yZCwgbm93X2lzbygpLCByb3dbImlkIl0p
LAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQoKQogICAgICAg
ICAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgICAgICAgICAgdXBkYXRlZF9yb3cg
PSBnZXRfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIHN1YnNjcmlwdGlvbiA9
IHVzZXJfbGluayh1cGRhdGVkX3JvdykKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwg
eyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAic3Vic2NyaXB0aW9uIjogc3Vic2Ny
aXB0aW9ufSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNo
KHIiYXBpL3VzZXJzLyhbXi9dKykvZGlyZWN0LXJ1bGVzIiwgcmVzb3VyY2UpCiAgICAgICAgaWYg
bWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICB1c2VybmFtZSA9
IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAgICBkYXRhID0g
c2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgZ3JvdXBzID0gdmFsaWRhdGVfZGlyZWN0X3J1
bGVfZ3JvdXBzX2lucHV0KGRhdGEuZ2V0KCJncm91cHMiKSkKICAgICAgICAgICAgd2l0aCBzZWxm
Ll9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBy
b3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGNvbm4u
ZXhlY3V0ZSgKICAgICAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBkaXJlY3RfcnVs
ZV9ncm91cHM9PywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAg
IChqc29uLmR1bXBzKGdyb3Vwcywgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwgbm93X2lzbygpLCBy
b3dbImlkIl0pLAogICAgICAgICAgICAgICAgKQogICAgICAgICAgICAgICAgY29ubi5jb21taXQo
KQogICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAgICAg
c2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAi
ZGlyZWN0X3J1bGVfZ3JvdXBzIjogZ3JvdXBzfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAg
IG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvKHF1b3RhfHN0YXR1c3xw
cm9maWxlKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0g
IlBBVENIIjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRj
aC5ncm91cCgxKSkKICAgICAgICAgICAgb3BlcmF0aW9uID0gbWF0Y2guZ3JvdXAoMikKICAgICAg
ICAgICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRt
aW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0g
c2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBpZiBvcGVyYXRp
b24gPT0gInF1b3RhIjoKICAgICAgICAgICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJx
dW90YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9v
bCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAg
ICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIua1gemHj+mineW6
puW/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIpCiAgICAgICAgICAgICAgICAgICAg
c2VsZi5fcXVpZXRfY2FsbChjbWRfcXVvdGEsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2Vy
bmFtZT11c2VybmFtZSwgcXVvdGFfZ2I9c3RyKHF1b3RhX2diKSkpCiAgICAgICAgICAgICAgICBl
bGlmIG9wZXJhdGlvbiA9PSAic3RhdHVzIjoKICAgICAgICAgICAgICAgICAgICBlbmFibGVkID0g
ZGF0YS5nZXQoImVuYWJsZWQiKQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNl
KGVuYWJsZWQsIGJvb2wpOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDAwLCAiZW5hYmxlZCDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAg
ICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWcqOe9kemhteS4reWBnOeUqOeuoeeQhuWRmOOA
giIpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fcXVpZXRfY2FsbChjbWRfdG9nZ2xlLCBjb25u
LCBhcmdwYXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9dXNlcm5hbWUpLCBlbmFibGVkKQogICAgICAg
ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICB1cGRhdGVzOiBkaWN0W3N0ciwgb2Jq
ZWN0XSA9IHt9CiAgICAgICAgICAgICAgICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IEZh
bHNlCiAgICAgICAgICAgICAgICAgICAgYWRtaW5fZ3VhcmRfbXNnID0gIueuoeeQhuWRmOS6q+ac
ieacgOmrmOS8mOWFiOe6p++8jOS4jeWPl+mZkOmAn+OAgUlQIOWIhumFjeOAgeWIhue6p+aIluWI
sOacn+mZkOWItuOAgiIKICAgICAgICAgICAgICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAg
ICAgICAgICAgICAgICAgICAgICAgIGlmICJub3RlIiBpbiBkYXRhOgogICAgICAgICAgICAgICAg
ICAgICAgICAgICAgdXBkYXRlc1sibm90ZSJdID0gcGFyc2Vfbm90ZShkYXRhLmdldCgibm90ZSIp
KQogICAgICAgICAgICAgICAgICAgICAgICBpZiAic3ViX21vZGUiIGluIGRhdGE6CiAgICAgICAg
ICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJzdWJfbW9kZSJdID0gcGFyc2Vfc3ViX21vZGUo
ZGF0YS5nZXQoInN1Yl9tb2RlIikpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJxdW90YV9n
YiIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5n
ZXQoInF1b3RhX2diIikKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2Uo
cXVvdGFfZ2IsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX2diLCAoc3RyLCBpbnQsIGZs
b2F0KSk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDQwMCwgIua1gemHj+mineW6puW/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBHQuOAgiIp
CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwYXJzZV9xdW90YV9nYihzdHIocXVvdGFf
Z2IpKSAhPSAwOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDAsIGFkbWluX2d1YXJkX21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAg
IGlnbm9yZWRfYWRtaW5fZGVmYXVsdHMgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlm
ICJkb3duX21icHMiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwYXJz
ZV9zcGVlZF9tYnBzKGRhdGEuZ2V0KCJkb3duX21icHMiKSwgIuS4i+i9veS4iumZkCIpICE9IDA6
CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQw
MCwgYWRtaW5fZ3VhcmRfbXNnKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWdub3JlZF9h
ZG1pbl9kZWZhdWx0cyA9IFRydWUKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInVwX21icHMi
IGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwYXJzZV9zcGVlZF9tYnBz
KGRhdGEuZ2V0KCJ1cF9tYnBzIiksICLkuIrkvKDkuIrpmZAiKSAhPSAwOgogICAgICAgICAgICAg
ICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGFkbWluX2d1YXJk
X21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlnbm9yZWRfYWRtaW5fZGVmYXVsdHMg
PSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJhc3NpZ25lZF9pcHMiIGluIGRhdGE6
CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwYXJzZV9hc3NpZ25lZF9pcHMoZGF0YS5n
ZXQoImFzc2lnbmVkX2lwcyIpLCB2YWxpZGF0ZV9hdmFpbGFibGU9RmFsc2UpOgogICAgICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGFkbWluX2d1
YXJkX21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlnbm9yZWRfYWRtaW5fZGVmYXVs
dHMgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJleHBpcmVzX2F0IiBpbiBkYXRh
OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgcGFyc2VfZXhwaXJlc19hdChkYXRhLmdl
dCgiZXhwaXJlc19hdCIpKSAhPSAiIjoKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBy
YWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBhZG1pbl9ndWFyZF9tc2cpCiAgICAgICAgICAgICAg
ICAgICAgICAgICAgICBpZ25vcmVkX2FkbWluX2RlZmF1bHRzID0gVHJ1ZQogICAgICAgICAgICAg
ICAgICAgICAgICBpZiAicHJpb3JpdHkiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAg
ICAgICByYXdfcHJpbyA9IGRhdGEuZ2V0KCJwcmlvcml0eSIpCiAgICAgICAgICAgICAgICAgICAg
ICAgICAgICBpZiByYXdfcHJpbyBub3QgaW4gKE5vbmUsICIiLCAiYWRtaW4iKToKICAgICAgICAg
ICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBhZG1pbl9n
dWFyZF9tc2cpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZ25vcmVkX2FkbWluX2RlZmF1
bHRzID0gVHJ1ZQogICAgICAgICAgICAgICAgICAgICAgICBpZiBub3QgdXBkYXRlczoKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIGlmIGlnbm9yZWRfYWRtaW5fZGVmYXVsdHM6CiAgICAgICAg
ICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9
KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAg
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaPkOS+m+S4
gOS4quimgeS/ruaUueeahOeUqOaIt+WxnuaAp+OAgiIpCiAgICAgICAgICAgICAgICAgICAgZWxz
ZToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInF1b3RhX2diIiBpbiBkYXRhOgogICAgICAg
ICAgICAgICAgICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgicXVvdGFfZ2IiKQogICAg
ICAgICAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Ig
bm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAg
ICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd
5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgIHVwZGF0ZXNbInF1b3RhX2J5dGVzIl0gPSBwYXJzZV9xdW90YV9nYihzdHIocXVv
dGFfZ2IpKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAibm90ZSIgaW4gZGF0YToKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbIm5vdGUiXSA9IHBhcnNlX25vdGUoZGF0YS5n
ZXQoIm5vdGUiKSkKICAgICAgICAgICAgICAgICAgICAgICAgaWYgImV4cGlyZXNfYXQiIGluIGRh
dGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJleHBpcmVzX2F0Il0gPSBw
YXJzZV9leHBpcmVzX2F0KGRhdGEuZ2V0KCJleHBpcmVzX2F0IikpCiAgICAgICAgICAgICAgICAg
ICAgICAgIGlmICJzdWJfbW9kZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAg
IHVwZGF0ZXNbInN1Yl9tb2RlIl0gPSBwYXJzZV9zdWJfbW9kZShkYXRhLmdldCgic3ViX21vZGUi
KSkKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInByaW9yaXR5IiBpbiBkYXRhOgogICAgICAg
ICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sicHJpb3JpdHkiXSA9IHBhcnNlX3ByaW9yaXR5
KGRhdGEuZ2V0KCJwcmlvcml0eSIpLCBpc19hZG1pbj1GYWxzZSkKICAgICAgICAgICAgICAgICAg
ICAgICAgaWYgImFzc2lnbmVkX2lwcyIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAg
ICAgIHBhcnNlZF9pcHMgPSBwYXJzZV9hc3NpZ25lZF9pcHMoZGF0YS5nZXQoImFzc2lnbmVkX2lw
cyIpLCB2YWxpZGF0ZV9hdmFpbGFibGU9VHJ1ZSkKICAgICAgICAgICAgICAgICAgICAgICAgICAg
IHVwZGF0ZXNbImFzc2lnbmVkX2lwcyJdID0ganNvbi5kdW1wcyhwYXJzZWRfaXBzLCBzZXBhcmF0
b3JzPSgiLCIsICI6IikpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJkb3duX21icHMiIGlu
IGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJkb3duX21icHMiXSA9
IHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoImRvd25fbWJwcyIpLCAi5LiL6L295LiK6ZmQIikK
ICAgICAgICAgICAgICAgICAgICAgICAgaWYgInVwX21icHMiIGluIGRhdGE6CiAgICAgICAgICAg
ICAgICAgICAgICAgICAgICB1cGRhdGVzWyJ1cF9tYnBzIl0gPSBwYXJzZV9zcGVlZF9tYnBzKGRh
dGEuZ2V0KCJ1cF9tYnBzIiksICLkuIrkvKDkuIrpmZAiKQogICAgICAgICAgICAgICAgICAgICAg
ICBpZiBub3QgdXBkYXRlczoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJl
cXVlc3RFcnJvcig0MDAsICLor7foh7PlsJHmj5DkvpvkuIDkuKropoHkv67mlLnnmoTnlKjmiLfl
sZ7mgKfjgIIiKQogICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVy
PUZhbHNlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJ1cGRhdGVkX2F0Il0gPSBub3dfaXNvKCkKICAgICAgICAgICAgICAgICAgICBhc3NpZ25tZW50
cyA9ICIsICIuam9pbihmIntjb2x9PT8iIGZvciBjb2wgaW4gdXBkYXRlcykKICAgICAgICAgICAg
ICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgICAgIGYiVVBEQVRFIHVz
ZXJzIFNFVCB7YXNzaWdubWVudHN9IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAgICAgICAgICAg
ICAoKnVwZGF0ZXMudmFsdWVzKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICAgICAgKQog
ICAgICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICAgICAgICAgICAgICB1cGRh
dGVkID0gZ2V0X3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICAgICAgcmVjb3Zl
cmVkID0gbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpCiAgICAgICAgICAgICAgICAg
ICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRfcG9ydHMgPSAoCiAgICAgICAgICAgICAgICAgICAg
ICAgIChGYWxzZSwgW10pIGlmIHJlY292ZXJlZCBlbHNlIGVuZm9yY2VfdXNlcl9wb2xpY2llcyhj
b25uKQogICAgICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgICAgICBuZWVkc19ydW50
aW1lID0gYW55KGsgaW4gdXBkYXRlcyBmb3IgayBpbiAoImFzc2lnbmVkX2lwcyIsICJkb3duX21i
cHMiLCAidXBfbWJwcyIsICJwcmlvcml0eSIpKQogICAgICAgICAgICAgICAgICAgIGlmIHJlY292
ZXJlZCBvciBwb2xpY3lfY2hhbmdlZCBvciBuZWVkc19ydW50aW1lOgogICAgICAgICAgICAgICAg
ICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBv
ciBOb25lKQogICAgICAgICAgICAgICAgICAgIGVsaWYgYW55KGsgaW4gdXBkYXRlcyBmb3IgayBp
biAoInF1b3RhX2J5dGVzIiwgImV4cGlyZXNfYXQiLCAic3ViX21vZGUiKSk6CiAgICAgICAgICAg
ICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgIHNlbGYu
X3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAg
IG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykiLCByZXNvdXJjZSkKICAg
ICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJERUxFVEUiOgogICAgICAgICAgICBz
ZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAgICAgICB1c2VybmFtZSA9IHVybGxp
Yi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAgICB3aXRoIHNlbGYuX2Fk
bWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIHJvdyA9
IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJuYW1lKQogICAgICAgICAgICAgICAgaWYgcm93WyJp
c19hZG1pbiJdOgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMs
ICLkuI3og73liKDpmaTlvZPliY3nrqHnkIblkZjjgIIiKQogICAgICAgICAgICAgICAgc2VsZi5f
cXVpZXRfY2FsbChjbWRfZGVsZXRlLCBjb25uLCBhcmdwYXJzZS5OYW1lc3BhY2UodXNlcm5hbWU9
dXNlcm5hbWUsIHllcz1UcnVlKSkKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJv
ayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVy
cm9yKDQwNCwgIumhtemdouaIluaOpeWPo+S4jeWtmOWcqOOAgiIpCgogICAgZGVmIF9oYW5kbGUo
c2VsZikgLT4gTm9uZToKICAgICAgICBfcmVsb2FkX2xvY2FsLmRlZmVyID0gVHJ1ZQogICAgICAg
IF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IEZhbHNlCiAgICAgICAgdHJ5OgogICAgICAgICAgICBz
ZWxmLl9kaXNwYXRjaCgpCiAgICAgICAgZXhjZXB0IFdlYlJlcXVlc3RFcnJvciBhcyBleGM6CiAg
ICAgICAgICAgIHNlbGYuX2Vycm9yKGV4Yy5zdGF0dXMsIHN0cihleGMpKQogICAgICAgIGV4Y2Vw
dCBNYW5hZ2VyRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBzZWxmLl9lcnJvcig0MDAsIHN0cihl
eGMpKQogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwgc3FsaXRlMy5FcnJvciwgc3VicHJvY2Vzcy5T
dWJwcm9jZXNzRXJyb3IpOgogICAgICAgICAgICBzZWxmLl9lcnJvcig1MDAsICLmnI3liqHlmajl
pITnkIbor7fmsYLlpLHotKXjgILor7fmn6XnnIsgc2ItdXNlci13ZWIg5pyN5Yqh5pel5b+X44CC
IikKICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICBwZW5kaW5nID0gYm9vbChnZXRhdHRyKF9y
ZWxvYWRfbG9jYWwsICJwZW5kaW5nIiwgRmFsc2UpKQogICAgICAgICAgICBfcmVsb2FkX2xvY2Fs
LmRlZmVyID0gRmFsc2UKICAgICAgICAgICAgX3JlbG9hZF9sb2NhbC5wZW5kaW5nID0gRmFsc2UK
ICAgICAgICAgICAgaWYgcGVuZGluZzoKICAgICAgICAgICAgICAgIHNjaGVkdWxlX2RlZmVycmVk
X3NpbmdfYm94X3JlbG9hZCgpCgogICAgZG9fR0VUID0gX2hhbmRsZQogICAgZG9fUE9TVCA9IF9o
YW5kbGUKICAgIGRvX1BVVCA9IF9oYW5kbGUKICAgIGRvX1BBVENIID0gX2hhbmRsZQogICAgZG9f
REVMRVRFID0gX2hhbmRsZQoKCmRlZiBjcmVhdGVfd2ViX3NlcnZlcihwb3J0OiBpbnQgPSBXRUJf
UE9SVCwgaG9zdDogc3RyID0gV0VCX0hPU1QpIC0+IFNiVXNlcldlYlNlcnZlcjoKICAgIHJldHVy
biBTYlVzZXJXZWJTZXJ2ZXIoKGhvc3QsIHBvcnQpLCBBZG1pbldlYkhhbmRsZXIpCgoKZGVmIGNt
ZF93ZWIoYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgaWYgbm90IDEgPD0g
YXJncy5wb3J0IDw9IDY1NTM1OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi572R6aG15pyN
5Yqh56uv5Y+j5b+F6aG75ZyoIDEtNjU1MzUg5LmL6Ze044CCIikKICAgIGlmIG5vdCBBRE1JTl9Q
QUdFX1BBVEguaXNfZmlsZSgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIueuoeeQhuWR
mOmhtemdouaWh+S7tuS4jeWtmOWcqO+8mntBRE1JTl9QQUdFX1BBVEh9IikKICAgIHdpdGggY29u
dGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSk6CiAgICAgICAgcGFzcwogICAgc2VydmVyID0gY3Jl
YXRlX3dlYl9zZXJ2ZXIoYXJncy5wb3J0KQogICAgcHJpbnQoZiLnrqHnkIblkZjnvZHpobXmnI3l
iqHmraPlnKjnm5HlkKwge1dFQl9IT1NUfTp7YXJncy5wb3J0fSIsIGZsdXNoPVRydWUpCiAgICB0
cnk6CiAgICAgICAgc2VydmVyLnNlcnZlX2ZvcmV2ZXIocG9sbF9pbnRlcnZhbD0wLjUpCiAgICBl
eGNlcHQgS2V5Ym9hcmRJbnRlcnJ1cHQ6CiAgICAgICAgcGFzcwogICAgZmluYWxseToKICAgICAg
ICBzZXJ2ZXIuc2VydmVyX2Nsb3NlKCkKICAgICAgICBwZW5kaW5nX3RpbWVyOiB0aHJlYWRpbmcu
VGltZXIgfCBOb25lID0gTm9uZQogICAgICAgIHdpdGggX3JlbG9hZF90aW1lcl9sb2NrOgogICAg
ICAgICAgICBpZiBfcmVsb2FkX3RpbWVyIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgcGVu
ZGluZ190aW1lciA9IF9yZWxvYWRfdGltZXIKICAgICAgICAgICAgICAgIF9yZWxvYWRfdGltZXIg
PSBOb25lCiAgICAgICAgICAgICAgICBwZW5kaW5nX3RpbWVyLmNhbmNlbCgpCiAgICAgICAgaWYg
cGVuZGluZ190aW1lciBpcyBub3QgTm9uZSBhbmQgbm90IERSWV9SVU46CiAgICAgICAgICAgIHRy
eToKICAgICAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgICAgICAg
ICAgcmVsb2FkX3NpbmdfYm94KCkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
ICAgICAgICAgIHBhc3MKCgpkZWYgYnVpbGRfcGFyc2VyKCkgLT4gYXJncGFyc2UuQXJndW1lbnRQ
YXJzZXI6CiAgICBwYXJzZXIgPSBhcmdwYXJzZS5Bcmd1bWVudFBhcnNlcihwcm9nPSJzYi11c2Vy
IiwgZGVzY3JpcHRpb249InNpbmctYm94IEh5c3RlcmlhMi9UVUlDIOWkmueUqOaIt+S4jua1gemH
j+euoeeQhiIpCiAgICBzdWIgPSBwYXJzZXIuYWRkX3N1YnBhcnNlcnMoZGVzdD0iY29tbWFuZCIs
IHJlcXVpcmVkPVRydWUpCiAgICBzdWIuYWRkX3BhcnNlcigiaW5pdCIsIGhlbHA9IuWIneWni+WM
luaVsOaNruW6k+S4juiuoeaVsOinhOWImSIpCiAgICBhZGQgPSBzdWIuYWRkX3BhcnNlcigiYWRk
IiwgaGVscD0i5Yib5bu655So5oi377yb56ys5LiA5Liq55So5oi36Ieq5Yqo5oiQ5Li6566h55CG
5ZGYIikKICAgIGFkZC5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGFkZC5hZGRfYXJndW1l
bnQoInF1b3RhX2diIiwgaGVscD0i5rWB6YeP6aKd5bqm77yM5Y2V5L2NIEdC77ybMCDooajnpLrk
uI3pmZDph48iKQogICAgc3ViLmFkZF9wYXJzZXIoImxpc3QiLCBoZWxwPSLliJflh7rlhajpg6jn
lKjmiLflkozmgLvmtYHph48iKQogICAgc2hvdyA9IHN1Yi5hZGRfcGFyc2VyKCJzaG93IiwgaGVs
cD0i5p+l55yL55So5oi344CB5a+G56CB5ZKM6K6i6ZiFIFVSTCIpCiAgICBzaG93LmFkZF9hcmd1
bWVudCgidXNlcm5hbWUiKQogICAgcXVvdGEgPSBzdWIuYWRkX3BhcnNlcigicXVvdGEiLCBoZWxw
PSLkv67mlLnnlKjmiLfmtYHph4/pop3luqYiKQogICAgcXVvdGEuYWRkX2FyZ3VtZW50KCJ1c2Vy
bmFtZSIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQoInF1b3RhX2diIikKICAgIHJlc2V0ID0gc3Vi
LmFkZF9wYXJzZXIoInJlc2V0IiwgaGVscD0i5riF6Zu255So5oi357Sv6K6h5rWB6YePIikKICAg
IHJlc2V0LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgZW5hYmxlID0gc3ViLmFkZF9wYXJz
ZXIoImVuYWJsZSIsIGhlbHA9IuWQr+eUqOeUqOaItyIpCiAgICBlbmFibGUuYWRkX2FyZ3VtZW50
KCJ1c2VybmFtZSIpCiAgICBkaXNhYmxlID0gc3ViLmFkZF9wYXJzZXIoImRpc2FibGUiLCBoZWxw
PSLlgZznlKjnlKjmiLciKQogICAgZGlzYWJsZS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAg
IGRlbGV0ZSA9IHN1Yi5hZGRfcGFyc2VyKCJkZWxldGUiLCBoZWxwPSLliKDpmaTnlKjmiLciKQog
ICAgZGVsZXRlLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgZGVsZXRlLmFkZF9hcmd1bWVu
dCgiLS15ZXMiLCBhY3Rpb249InN0b3JlX3RydWUiKQogICAgcm90YXRlX3Rva2VuID0gc3ViLmFk
ZF9wYXJzZXIoInJvdGF0ZS10b2tlbiIsIGhlbHA9Iui9ruaNouiuoumYhSBVUkwiKQogICAgcm90
YXRlX3Rva2VuLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgcm90YXRlX3Bhc3N3b3JkID0g
c3ViLmFkZF9wYXJzZXIoInJvdGF0ZS1wYXNzd29yZCIsIGhlbHA9Iui9ruaNoiBIeXN0ZXJpYTIv
VFVJQyDlr4bnoIEiKQogICAgcm90YXRlX3Bhc3N3b3JkLmFkZF9hcmd1bWVudCgidXNlcm5hbWUi
KQogICAgc3ViLmFkZF9wYXJzZXIoImNvbGxlY3QiLCBoZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQog
ICAgc3ViLmFkZF9wYXJzZXIoImNsZWFudXAiLCBoZWxwPWFyZ3BhcnNlLlNVUFBSRVNTKQogICAg
c3ViLmFkZF9wYXJzZXIoInJlbmRlciIsIGhlbHA9IumHjeW7uuWFqOmDqOeUqOaIt+mFjee9riIp
CiAgICBzdWIuYWRkX3BhcnNlcigibG9naW4tdXJsIiwgaGVscD0i55Sf5oiQIDUg5YiG6ZKf5pyJ
5pWI55qE5LiA5qyh5oCn566h55CG5ZGY572R6aG155m75b2V6ZO+5o6lIikKICAgIHdlYiA9IHN1
Yi5hZGRfcGFyc2VyKCJ3ZWIiLCBoZWxwPSLov5DooYzku4XpmZDmnKzmnLrorr/pl67nmoTnrqHn
kIblkZjnvZHpobXlkI7nq68iKQogICAgd2ViLmFkZF9hcmd1bWVudCgiLS1wb3J0IiwgdHlwZT1p
bnQsIGRlZmF1bHQ9V0VCX1BPUlQpCiAgICByZXR1cm4gcGFyc2VyCgoKZGVmIG1haW4oKSAtPiBp
bnQ6CiAgICBvcy51bWFzaygwbzA3NykKICAgIHBhcnNlciA9IGJ1aWxkX3BhcnNlcigpCiAgICBh
cmdzID0gcGFyc2VyLnBhcnNlX2FyZ3MoKQogICAgdHJ5OgogICAgICAgIGlmIGFyZ3MuY29tbWFu
ZCA9PSAid2ViIjoKICAgICAgICAgICAgY21kX3dlYihhcmdzKQogICAgICAgICAgICByZXR1cm4g
MAogICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgIHdpdGggY29ubmVjdCgp
IGFzIGNvbm46CiAgICAgICAgICAgICAgICBoYW5kbGVycyA9IHsKICAgICAgICAgICAgICAgICAg
ICAiaW5pdCI6IGNtZF9pbml0LAogICAgICAgICAgICAgICAgICAgICJhZGQiOiBjbWRfYWRkLAog
ICAgICAgICAgICAgICAgICAgICJsaXN0IjogY21kX2xpc3QsCiAgICAgICAgICAgICAgICAgICAg
InNob3ciOiBjbWRfc2hvdywKICAgICAgICAgICAgICAgICAgICAicXVvdGEiOiBjbWRfcXVvdGEs
CiAgICAgICAgICAgICAgICAgICAgInJlc2V0IjogY21kX3Jlc2V0LAogICAgICAgICAgICAgICAg
ICAgICJlbmFibGUiOiBsYW1iZGEgYywgYTogY21kX3RvZ2dsZShjLCBhLCBUcnVlKSwKICAgICAg
ICAgICAgICAgICAgICAiZGlzYWJsZSI6IGxhbWJkYSBjLCBhOiBjbWRfdG9nZ2xlKGMsIGEsIEZh
bHNlKSwKICAgICAgICAgICAgICAgICAgICAiZGVsZXRlIjogY21kX2RlbGV0ZSwKICAgICAgICAg
ICAgICAgICAgICAicm90YXRlLXRva2VuIjogbGFtYmRhIGMsIGE6IGNtZF9yb3RhdGUoYywgYSwg
InRva2VuIiksCiAgICAgICAgICAgICAgICAgICAgInJvdGF0ZS1wYXNzd29yZCI6IGxhbWJkYSBj
LCBhOiBjbWRfcm90YXRlKGMsIGEsICJwYXNzd29yZCIpLAogICAgICAgICAgICAgICAgICAgICJj
b2xsZWN0IjogY21kX2NvbGxlY3QsCiAgICAgICAgICAgICAgICAgICAgImNsZWFudXAiOiBjbWRf
Y2xlYW51cCwKICAgICAgICAgICAgICAgICAgICAicmVuZGVyIjogY21kX3JlbmRlciwKICAgICAg
ICAgICAgICAgICAgICAibG9naW4tdXJsIjogY21kX2xvZ2luX3VybCwKICAgICAgICAgICAgICAg
IH0KICAgICAgICAgICAgICAgIGhhbmRsZXJzW2FyZ3MuY29tbWFuZF0oY29ubiwgYXJncykKICAg
ICAgICByZXR1cm4gMAogICAgZXhjZXB0IChNYW5hZ2VyRXJyb3IsIE9TRXJyb3IsIHNxbGl0ZTMu
RXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vycm9yKSBhcyBleGM6CiAgICAgICAgcHJpbnQo
ZiLplJnor6/vvJp7ZXhjfSIsIGZpbGU9c3lzLnN0ZGVycikKICAgICAgICByZXR1cm4gMQoKCmlm
IF9fbmFtZV9fID09ICJfX21haW5fXyI6CiAgICByYWlzZSBTeXN0ZW1FeGl0KG1haW4oKSkK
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
ZWN0aW9uOiBjb2x1bW47IGdhcDogNXB4OyB9CiAgICAuZmllbGQgbGFiZWwgeyBmb250LXNpemU6
IDEycHg7IGZvbnQtd2VpZ2h0OiA2MDA7IGNvbG9yOiB2YXIoLS1tdXRlZCk7IH0KICAgIC5oZWxw
IHsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBsaW5lLWhlaWdodDogMS40
NTsgfQoKICAgIC8qIFJpZ2h0IFNsaWRlLW92ZXIgRHJhd2VyICovCiAgICAuZHJhd2VyLW1hc2sg
ewogICAgICBwb3NpdGlvbjogZml4ZWQ7IGluc2V0OiAwOyBiYWNrZ3JvdW5kOiByZ2JhKDAsMCww
LC4zMik7IHotaW5kZXg6IDQwOwogICAgICBvcGFjaXR5OiAwOyBwb2ludGVyLWV2ZW50czogbm9u
ZTsgdHJhbnNpdGlvbjogb3BhY2l0eSAuMnM7CiAgICB9CiAgICAuZHJhd2VyLW1hc2sub3BlbiB7
IG9wYWNpdHk6IDE7IHBvaW50ZXItZXZlbnRzOiBhdXRvOyB9CiAgICAuZHJhd2VyIHsKICAgICAg
cG9zaXRpb246IGZpeGVkOyB0b3A6IDEycHg7IHJpZ2h0OiAxMnB4OyBib3R0b206IDEycHg7IHdp
ZHRoOiA0MDBweDsgbWF4LXdpZHRoOiBjYWxjKDEwMHZ3IC0gMjRweCk7CiAgICAgIHotaW5kZXg6
IDUwOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0t
bGluZSk7IGJvcmRlci1yYWRpdXM6IDE4cHg7CiAgICAgIGJveC1zaGFkb3c6IHZhcigtLXNoYWRv
dy1sZyk7IHBhZGRpbmc6IDIycHg7CiAgICAgIHRyYW5zZm9ybTogdHJhbnNsYXRlWCgxMTAlKTsg
dHJhbnNpdGlvbjogdHJhbnNmb3JtIC4yMnMgY3ViaWMtYmV6aWVyKC4xNiwxLC4zLDEpOwogICAg
ICBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7IG92ZXJm
bG93LXk6IGF1dG87CiAgICB9CiAgICAuZHJhd2VyLm9wZW4geyB0cmFuc2Zvcm06IHRyYW5zbGF0
ZVgoMCk7IH0KICAgIC5kcmF3ZXItaGVhZCB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGp1c3RpZnkt
Y29udGVudDogc3BhY2UtYmV0d2VlbjsgYWxpZ24taXRlbXM6IGZsZXgtc3RhcnQ7IGdhcDogMTJw
eDsKICAgICAgcGFkZGluZy1ib3R0b206IDEycHg7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2
YXIoLS1saW5lKTsKICAgIH0KICAgIC5kcmF3ZXItZm9ybSB7IGRpc3BsYXk6IGZsZXg7IGZsZXgt
ZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogMTRweDsgfQogICAgLmRhbmdlci16b25lIHsKICAgICAg
bWFyZ2luLXRvcDogNHB4OyBib3JkZXItdG9wOiAxcHggc29saWQgdmFyKC0tbGluZSk7IHBhZGRp
bmctdG9wOiAxNHB4OwogICAgICBkaXNwbGF5OiBncmlkOyBnYXA6IDlweDsKICAgIH0KICAgIC5k
YW5nZXItcm93IHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnIgMWZy
OyBnYXA6IDhweDsgfQoKICAgIC8qIERpYWxvZ3MgKi8KICAgIGRpYWxvZyB7CiAgICAgIHdpZHRo
OiBtaW4oNDQwcHgsIGNhbGMoMTAwJSAtIDI4cHgpKTsgbWF4LWhlaWdodDogY2FsYygxMDB2aCAt
IDI4cHgpOyBwYWRkaW5nOiAwOwogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsg
Ym9yZGVyLXJhZGl1czogMThweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNv
bG9yOiB2YXIoLS10ZXh0KTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsKICAgICAgcG9z
aXRpb246IGZpeGVkOyBvdmVyZmxvdzogaGlkZGVuOwogICAgICB0cmFuc2l0aW9uOiBvcGFjaXR5
IC4ycyBlYXNlLCB0cmFuc2Zvcm0gLjJzIGVhc2U7CiAgICB9CiAgICBkaWFsb2cuZGxnLWNsb3Np
bmcgeyBvcGFjaXR5OiAwOyB0cmFuc2Zvcm06IHNjYWxlKC45Nik7IHBvaW50ZXItZXZlbnRzOiBu
b25lOyB9CiAgICBkaWFsb2cuZGxnLXNoYWtlLCAuZHJhd2VyLmRsZy1zaGFrZSB7IGFuaW1hdGlv
bjogZGxnU2hha2UgLjMycyBlYXNlOyB9CiAgICBAa2V5ZnJhbWVzIGRsZ1NoYWtlIHsKICAgICAg
MCUsMTAwJSB7IHRyYW5zZm9ybTogdHJhbnNsYXRlWCgwKTsgfQogICAgICAyMCUsNjAlIHsgdHJh
bnNmb3JtOiB0cmFuc2xhdGVYKC02cHgpOyB9CiAgICAgIDQwJSw4MCUgeyB0cmFuc2Zvcm06IHRy
YW5zbGF0ZVgoNnB4KTsgfQogICAgfQogICAgZGlhbG9nOjpiYWNrZHJvcCB7IGJhY2tncm91bmQ6
IHJnYmEoMCwwLDAsLjM2KTsgYmFja2Ryb3AtZmlsdGVyOiBibHVyKDJweCk7IHRyYW5zaXRpb246
IG9wYWNpdHkgLjJzIGVhc2U7IH0KICAgIGRpYWxvZy5kbGctY2xvc2luZzo6YmFja2Ryb3AgeyBv
cGFjaXR5OiAwOyB9CgogICAgLyogRnJvc3RlZCBBc3luYyBBY3Rpb24gT3ZlcmxheSBpbnNpZGUg
RGlhbG9ncyAvIERyYXdlciAqLwogICAgLmFzeW5jLW92ZXJsYXkgewogICAgICBwb3NpdGlvbjog
YWJzb2x1dGU7IGluc2V0OiAwOyB6LWluZGV4OiAzMDsKICAgICAgZGlzcGxheTogZmxleDsgZmxl
eC1kaXJlY3Rpb246IGNvbHVtbjsgYWxpZ24taXRlbXM6IGNlbnRlcjsganVzdGlmeS1jb250ZW50
OiBjZW50ZXI7IGdhcDogMTJweDsKICAgICAgcGFkZGluZzogMjRweDsgdGV4dC1hbGlnbjogY2Vu
dGVyOwogICAgICBiYWNrZ3JvdW5kOiByZ2JhKDI1NSwgMjU1LCAyNTUsIC44Nik7CiAgICAgIGJh
Y2tkcm9wLWZpbHRlcjogYmx1cig2cHgpOwogICAgICAtd2Via2l0LWJhY2tkcm9wLWZpbHRlcjog
Ymx1cig2cHgpOwogICAgICBib3JkZXItcmFkaXVzOiBpbmhlcml0OwogICAgICBvcGFjaXR5OiAw
OyB0cmFuc2l0aW9uOiBvcGFjaXR5IC4xOHMgZWFzZTsKICAgIH0KICAgIFtkYXRhLXRoZW1lPSJk
YXJrIl0gLmFzeW5jLW92ZXJsYXkgeyBiYWNrZ3JvdW5kOiByZ2JhKDI0LCAyNCwgMjcsIC44Nik7
IH0KICAgIC5hc3luYy1vdmVybGF5LnNob3cgeyBvcGFjaXR5OiAxOyB9CiAgICAuYXN5bmMtc3Bp
bm5lciB7CiAgICAgIHdpZHRoOiAzOHB4OyBoZWlnaHQ6IDM4cHg7IGJvcmRlci1yYWRpdXM6IDUw
JTsKICAgICAgYm9yZGVyOiAzcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci10b3AtY29sb3I6
IHZhcigtLWFjY2VudCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNTcGluIC43NXMgbGluZWFyIGlu
ZmluaXRlOwogICAgfQogICAgQGtleWZyYW1lcyBhc3luY1NwaW4geyB0byB7IHRyYW5zZm9ybTog
cm90YXRlKDM2MGRlZyk7IH0gfQogICAgLmFzeW5jLWNoZWNrIHsKICAgICAgd2lkdGg6IDQ0cHg7
IGhlaWdodDogNDRweDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBkaXNwbGF5OiBncmlkOyBw
bGFjZS1pdGVtczogY2VudGVyOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1nb29kLXNvZnQpOyBj
b2xvcjogdmFyKC0tZ29vZCk7CiAgICAgIGFuaW1hdGlvbjogYXN5bmNQb3AgLjI0cyBjdWJpYy1i
ZXppZXIoLjIyLCAxLCAuMzYsIDEpOwogICAgfQogICAgQGtleWZyYW1lcyBhc3luY1BvcCB7IDAl
IHsgdHJhbnNmb3JtOiBzY2FsZSguNjUpOyBvcGFjaXR5OiAwOyB9IDEwMCUgeyB0cmFuc2Zvcm06
IHNjYWxlKDEpOyBvcGFjaXR5OiAxOyB9IH0KICAgIC5hc3luYy1jaGVjayBzdmcgeyB3aWR0aDog
MjRweDsgaGVpZ2h0OiAyNHB4OyB9CiAgICAuYXN5bmMtY2hlY2sgcGF0aCB7CiAgICAgIHN0cm9r
ZS1kYXNoYXJyYXk6IDM2OyBzdHJva2UtZGFzaG9mZnNldDogMzY7CiAgICAgIGFuaW1hdGlvbjog
YXN5bmNEcmF3IC4yOHMgLjA2cyBlYXNlIGZvcndhcmRzOwogICAgfQogICAgQGtleWZyYW1lcyBh
c3luY0RyYXcgeyB0byB7IHN0cm9rZS1kYXNob2Zmc2V0OiAwOyB9IH0KICAgIC5hc3luYy10aXRs
ZSB7IGZvbnQtc2l6ZTogMTVweDsgZm9udC13ZWlnaHQ6IDY1MDsgY29sb3I6IHZhcigtLXRleHQp
OyB9CiAgICAuYXN5bmMtc3ViIHsgZm9udC1zaXplOiAxMnB4OyBjb2xvcjogdmFyKC0tbXV0ZWQp
OyB9CiAgICAuZGlhbG9nLWJvZHkgewogICAgICBwYWRkaW5nOiAyMnB4OyBkaXNwbGF5OiBmbGV4
OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7CiAgICAgIG1heC1oZWlnaHQ6IGNh
bGMoMTAwdmggLSAzMHB4KTsgb3ZlcmZsb3cteTogYXV0bzsKICAgIH0KICAgIC5kaWFsb2ctdGl0
bGUgeyBtYXJnaW46IDA7IGZvbnQtc2l6ZTogMTdweDsgZm9udC13ZWlnaHQ6IDcwMDsgfQogICAg
LmRpYWxvZy1jb3B5IHsgbWFyZ2luOiAwOyBmb250LXNpemU6IDEzcHg7IGNvbG9yOiB2YXIoLS1t
dXRlZCk7IGxpbmUtaGVpZ2h0OiAxLjU1OyB9CiAgICAuZGlhbG9nLWFjdGlvbnMgeyBkaXNwbGF5
OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IGZsZXgtZW5kOyBnYXA6IDhweDsgbWFyZ2luLXRvcDog
NHB4OyB9CiAgICAubW9uby1ib3ggewogICAgICB3aWR0aDogMTAwJTsgcGFkZGluZzogOXB4IDEx
cHg7IGJvcmRlci1yYWRpdXM6IDlweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGlu
ZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAg
ICAgZm9udC1mYW1pbHk6IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFzLCBt
b25vc3BhY2U7IGZvbnQtc2l6ZTogMTJweDsKICAgICAgd29yZC1icmVhazogYnJlYWstYWxsOwog
ICAgfQoKICAgIC8qIEN1c3RvbSBEYXRlIFBpY2tlciAqLwogICAgLmRhdGUtdHJpZ2dlciB7CiAg
ICAgIGN1cnNvcjogcG9pbnRlcjsgY2FyZXQtY29sb3I6IHRyYW5zcGFyZW50OyB1c2VyLXNlbGVj
dDogbm9uZTsKICAgIH0KICAgIC5kcC1tYXNrIHsKICAgICAgcG9zaXRpb246IGZpeGVkOyBpbnNl
dDogMDsgei1pbmRleDogODk7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBkaXNwbGF5OiBub25l
OwogICAgfQogICAgLmRwLW1hc2sub3BlbiB7IGRpc3BsYXk6IGJsb2NrOyB9CiAgICAuZHAtcG9w
b3ZlciB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgei1pbmRleDogOTA7IHdpZHRoOiAyOTZweDsK
ICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigt
LWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNHB4OwogICAgICBib3gtc2hhZG93OiB2YXIoLS1zaGFk
b3ctbGcpOyBwYWRkaW5nOiAxMnB4OyBkaXNwbGF5OiBub25lOyB1c2VyLXNlbGVjdDogbm9uZTsK
ICAgIH0KICAgIC5kcC1wb3BvdmVyLm9wZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRwLWhl
YWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNv
bnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAxMHB4
OwogICAgfQogICAgLmRwLW5hdi1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBj
ZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAtaWNvbi1idG4gewogICAgICB3aWR0aDogMjhweDsg
aGVpZ2h0OiAyOHB4OyBwYWRkaW5nOiAwOyBib3JkZXItcmFkaXVzOiA4cHg7CiAgICAgIGJvcmRl
cjogMXB4IHNvbGlkIHRyYW5zcGFyZW50OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBj
b2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGRpc3BsYXk6IGlubGluZS1ncmlkOyBwbGFjZS1pdGVt
czogY2VudGVyOyBmb250LXNpemU6IDEzcHg7IGxpbmUtaGVpZ2h0OiAxOwogICAgICB0cmFuc2l0
aW9uOiBib3JkZXItY29sb3IgLjE0cywgYmFja2dyb3VuZCAuMTRzOwogICAgfQogICAgLmRwLWlj
b24tYnRuOmhvdmVyOm5vdCg6ZGlzYWJsZWQpIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1saW5lKTsg
YmFja2dyb3VuZDogdmFyKC0tYmcpOyB9CiAgICAuZHAtaWNvbi1idG46ZGlzYWJsZWQgeyBvcGFj
aXR5OiAuMzI7IGN1cnNvcjogbm90LWFsbG93ZWQ7IH0KICAgIC5kcC10aXRsZS1ncm91cCB7IGRp
c3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAtdGl0
bGUtYnRuIHsKICAgICAgYm9yZGVyOiAwOyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6
IHZhcigtLXRleHQpOwogICAgICBwYWRkaW5nOiA0cHggOHB4OyBib3JkZXItcmFkaXVzOiA4cHg7
IGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6IDY1MDsKICAgICAgZm9udC12YXJpYW50LW51
bWVyaWM6IHRhYnVsYXItbnVtczsgdHJhbnNpdGlvbjogYmFja2dyb3VuZCAuMTRzLCBjb2xvciAu
MTRzOwogICAgfQogICAgLmRwLXRpdGxlLWJ0bjpob3ZlciB7IGJhY2tncm91bmQ6IHZhcigtLXN1
cmZhY2UtMik7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAuZHAtcmFuZ2UtbGFiZWwgewog
ICAgICBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10ZXh0
KTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgIH0KICAgIC5kcC13ZWVr
ZGF5cyB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0
KDcsIDFmcik7IGdhcDogM3B4OwogICAgICBtYXJnaW4tYm90dG9tOiA1cHg7IHRleHQtYWxpZ246
IGNlbnRlcjsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXdlaWdo
dDogNjAwOwogICAgfQogICAgLmRwLWRheXMgeyBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRl
LWNvbHVtbnM6IHJlcGVhdCg3LCAxZnIpOyBnYXA6IDNweDsgfQogICAgLmRwLWdyaWQtNHgzIHsg
ZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMywgMWZyKTsgZ2Fw
OiA2cHg7IHBhZGRpbmc6IDRweCAwOyB9CiAgICAuZHAtY2VsbCB7CiAgICAgIGhlaWdodDogMzJw
eDsgcGFkZGluZzogMDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFweCBzb2xp
ZCB0cmFuc3BhcmVudDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10ZXh0
KTsKICAgICAgZm9udC1zaXplOiAxMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1u
dW1zOwogICAgICB0cmFuc2l0aW9uOiBiYWNrZ3JvdW5kIC4xMnMsIGJvcmRlci1jb2xvciAuMTJz
LCBjb2xvciAuMTJzOwogICAgfQogICAgLmRwLWdyaWQtNHgzIC5kcC1jZWxsIHsgaGVpZ2h0OiAz
OHB4OyBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7IH0KICAgIC5kcC1jZWxsOmhv
dmVyOm5vdCg6ZGlzYWJsZWQpIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgfQogICAg
LmRwLWNlbGw6ZGlzYWJsZWQgeyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBvcGFjaXR5OiAuMzQ7IGN1
cnNvcjogbm90LWFsbG93ZWQ7IH0KICAgIC5kcC1jZWxsLmlzLXRvZGF5IHsgYm9yZGVyLWNvbG9y
OiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgZm9udC13ZWlnaHQ6IDcwMDsg
fQogICAgLmRwLWNlbGwuaXMtc2VsZWN0ZWQgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1pbmsp
ICFpbXBvcnRhbnQ7IGNvbG9yOiB2YXIoLS1pbmstZmcpICFpbXBvcnRhbnQ7CiAgICAgIGJvcmRl
ci1jb2xvcjogdmFyKC0taW5rKSAhaW1wb3J0YW50OyBmb250LXdlaWdodDogNzAwOwogICAgfQog
ICAgLmRwLWZvb3QgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBq
dXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4tdG9w
OiAxMHB4OyBwYWRkaW5nLXRvcDogMTBweDsgYm9yZGVyLXRvcDogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOwogICAgfQogICAgLmRwLXF1aWNrLWdyb3VwIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRl
bXM6IGNlbnRlcjsgZ2FwOiA1cHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLmRwLXF1aWNrLWJ0
biB7CiAgICAgIGhlaWdodDogMjZweDsgcGFkZGluZzogMCA4cHg7IGJvcmRlci1yYWRpdXM6IDdw
eDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigt
LXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxMXB4OyBm
b250LXdlaWdodDogNTAwOyB0cmFuc2l0aW9uOiBhbGwgLjEyczsKICAgIH0KICAgIC5kcC1xdWlj
ay1idG46aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIoLS1h
Y2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IH0KICAgIC5kcC1xdWljay1i
dG4uY2xlYXIgeyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6IHZhcigtLW11dGVkKTsg
fQogICAgLmRwLXF1aWNrLWJ0bi5jbGVhcjpob3ZlciB7IGJvcmRlci1jb2xvcjogdmFyKC0tZGFu
Z2VyKTsgY29sb3I6IHZhcigtLWRhbmdlcik7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0
KTsgfQoKICAgIC8qIFRvYXN0ICovCiAgICAudG9hc3QgewogICAgICBwb3NpdGlvbjogZml4ZWQ7
IHJpZ2h0OiAyMnB4OyBib3R0b206IDIwcHg7IHotaW5kZXg6IDgwOwogICAgICBtYXgtd2lkdGg6
IG1pbig0MjBweCwgY2FsYygxMDAlIC0gNDRweCkpOyBwYWRkaW5nOiAxMXB4IDE1cHg7IGJvcmRl
ci1yYWRpdXM6IDExcHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2YXIo
LS1pbmstZmcpOyBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbWQpOwogICAgICBmb250LXNpemU6
IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIG9wYWNpdHk6IDA7IHRyYW5zZm9ybTogdHJh
bnNsYXRlWSg4cHgpOyBwb2ludGVyLWV2ZW50czogbm9uZTsgdHJhbnNpdGlvbjogb3BhY2l0eSAu
MnMsIHRyYW5zZm9ybSAuMnM7CiAgICB9CiAgICAudG9hc3Quc2hvdyB7IG9wYWNpdHk6IDE7IHRy
YW5zZm9ybTogdHJhbnNsYXRlWSgwKTsgfQogICAgLnRvYXN0LmVycm9yIHsgYmFja2dyb3VuZDog
dmFyKC0tZGFuZ2VyKTsgY29sb3I6ICNmZmY7IH0KCiAgICAvKiBEaXJlY3QgUnVsZXMgTGVmdC1S
aWdodCBTcGxpdCAqLwogICAgLnJ1bGVzLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0
aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7CiAgICAgIGdh
cDogMTJweDsgZmxleC13cmFwOiB3cmFwOyBtYXJnaW4tYm90dG9tOiAxNHB4OwogICAgfQogICAg
LnJ1bGVzLXNwbGl0IHsKICAgICAgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5z
OiAyNzZweCBtaW5tYXgoMCwgMWZyKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7
IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxOHB4OwogICAg
ICBvdmVyZmxvdzogaGlkZGVuOyBtaW4taGVpZ2h0OiA0NjBweDsgYm94LXNoYWRvdzogdmFyKC0t
c2hhZG93LXNtKTsKICAgIH0KICAgIC5ydWxlcy1uYXYgewogICAgICBiYWNrZ3JvdW5kOiB2YXIo
LS1zdXJmYWNlLTIpOyBib3JkZXItcmlnaHQ6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgICAg
cGFkZGluZzogMTRweDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2Fw
OiA4cHg7CiAgICB9CiAgICAucnVsZS1jYXQgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1p
dGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsK
ICAgICAgcGFkZGluZzogMTFweCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6IDFw
eCBzb2xpZCB0cmFuc3BhcmVudDsKICAgICAgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGN1cnNv
cjogcG9pbnRlcjsgdGV4dC1hbGlnbjogbGVmdDsgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAgICB9
CiAgICAucnVsZS1jYXQ6aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgfQogICAg
LnJ1bGUtY2F0LmFjdGl2ZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXItY29s
b3I6IHZhcigtLWxpbmUpOyBib3gtc2hhZG93OiAwIDJweCA4cHggcmdiYSgwLDAsMCwuMDQpOyB9
CiAgICAucnVsZS1jYXQtdGl0bGUgeyBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7
IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLnJ1bGUtY2F0LXN1YiB7IGZvbnQtc2l6ZTogMTFw
eDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLXRvcDogMnB4OyBmb250LXZhcmlhbnQtbnVt
ZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAucnVsZXMtZGl2aWRlciB7IGJvcmRlci10b3A6IDFw
eCBzb2xpZCB2YXIoLS1saW5lKTsgbWFyZ2luOiA0cHg7IH0KICAgIC5ydWxlcy1kZXRhaWwgeyBw
YWRkaW5nOiAyMHB4IDI0cHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47
IGdhcDogMTRweDsgbWluLXdpZHRoOiAwOyB9CiAgICAucnVsZXMtZGV0YWlsLWhlYWQgewogICAg
ICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0
ZW1zOiBmbGV4LXN0YXJ0OyBnYXA6IDEycHg7IGZsZXgtd3JhcDogd3JhcDsKICAgICAgcGFkZGlu
Zy1ib3R0b206IDEycHg7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAg
IH0KICAgIC5hZGQtYmFyIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAx
ZnIgMTYwcHggYXV0bzsgZ2FwOiA4cHg7IH0KICAgIC5hZGQtcHJldmlldyB7IGZvbnQtc2l6ZTog
MTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLXRvcDogLTZweDsgZm9udC1mYW1pbHk6
IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFzLCBtb25vc3BhY2U7IH0KICAg
IC5hZGQtcHJldmlldy5vayB7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAuYWRkLXByZXZp
ZXcuZXJyIHsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0KICAgIC5zaXRlLWxpc3QgeyBkaXNwbGF5
OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZyKSk7
IGdhcDogMTBweDsgfQogICAgLnNpdGUtaXRlbSB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGFsaWdu
LWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMHB4
OwogICAgICBwYWRkaW5nOiAxMHB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRlcjog
MXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1iZyk7CiAgICAgIG1pbi13
aWR0aDogMDsKICAgIH0KICAgIC5zaXRlLWl0ZW0ub2ZmIHsgb3BhY2l0eTogLjUyOyB9CiAgICAu
c2l0ZS1uYW1lIHsgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjAwOyB3b3JkLWJyZWFr
OiBicmVhay13b3JkOyB9CiAgICAuc2l0ZS1kb21haW4geyBmb250LXNpemU6IDExcHg7IGNvbG9y
OiB2YXIoLS1tdXRlZCk7IGZvbnQtZmFtaWx5OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1bGFy
LCBDb25zb2xhcywgbW9ub3NwYWNlOyB3b3JkLWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC5ncnAt
cGlsbHMgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LXdyYXA6IHdyYXA7IGdhcDogNnB4OyBtYXJnaW4t
dG9wOiA2cHg7IH0KICAgIC5ncnAtcGlsbCB7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigt
LWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgY29sb3I6IHZhcigtLW11dGVkKTsK
ICAgICAgcGFkZGluZzogNHB4IDEwcHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7IGZvbnQtc2l6ZTog
MTFweDsgZm9udC13ZWlnaHQ6IDUwMDsKICAgICAgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAgICB9
CiAgICAuZ3JwLXBpbGw6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9y
OiB2YXIoLS10ZXh0KTsgfQogICAgLmdycC1waWxsLm9uIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1h
Y2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IGNvbG9yOiB2YXIoLS1hY2Nl
bnQpOyBmb250LXdlaWdodDogNjAwOyB9CiAgICAuZ3JwLXBpbGwuZ2xvYmFsLW9mZiB7IG9wYWNp
dHk6IC41MjsgYm9yZGVyLXN0eWxlOiBkYXNoZWQ7IH0KICAgIC5kci1nbG9iYWwtY2hlY2sgewog
ICAgICBwYWRkaW5nOiAxMXB4IDEzcHg7IGJvcmRlci1yYWRpdXM6IDEycHg7IGJvcmRlcjogMXB4
IHNvbGlkIHZhcigtLWxpbmUpOwogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgZGlz
cGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA4cHg7CiAgICB9CiAgICAu
ZHItZ2xvYmFsLXJvdyB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGp1c3Rp
ZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiA4cHg7IH0KICAgIC5kci1nbG9iYWwtc3Rh
dHMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDZweDsgZmxleC13
cmFwOiB3cmFwOyBmb250LXNpemU6IDExcHg7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFy
LW51bXM7IH0KICAgIC5kci1iYXRjaC1iYXIgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1p
dGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBweDsg
ZmxleC13cmFwOiB3cmFwOwogICAgICBwYWRkaW5nOiA5cHggMTJweDsgYm9yZGVyLXJhZGl1czog
MTFweDsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1
cmZhY2UtMik7CiAgICB9CiAgICAuZHItYmF0Y2gtc3RhdHMgeyBkaXNwbGF5OiBmbGV4OyBhbGln
bi1pdGVtczogY2VudGVyOyBnYXA6IDhweDsgZmxleC13cmFwOiB3cmFwOyBmb250LXNpemU6IDEy
cHg7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC5kci1zdGF0LW9r
IHsgY29sb3I6IHZhcigtLWdvb2QpOyBmb250LXdlaWdodDogNjUwOyB9CiAgICAuZHItc3RhdC1m
YWlsIHsgY29sb3I6IHZhcigtLWRhbmdlcik7IGZvbnQtd2VpZ2h0OiA2NTA7IH0KICAgIC5kci1z
dGF0dXMgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsg
Z2FwOiA0cHg7IGZsZXg6IDAgMCBhdXRvOwogICAgICBmb250LXNpemU6IDExcHg7IGZvbnQtd2Vp
Z2h0OiA2NTA7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IHdoaXRlLXNwYWNl
OiBub3dyYXA7CiAgICB9CiAgICAuZHItbWFyay1vayB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1n
cmlkOyBwbGFjZS1pdGVtczogY2VudGVyOyB3aWR0aDogMTdweDsgaGVpZ2h0OiAxN3B4OyBib3Jk
ZXItcmFkaXVzOiA1MCU7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9y
OiB2YXIoLS1nb29kKTsgZm9udC1zaXplOiAxMXB4OyBsaW5lLWhlaWdodDogMTsKICAgIH0KICAg
IC5kci1tYXJrLWZhaWwgewogICAgICBkaXNwbGF5OiBpbmxpbmUtZ3JpZDsgcGxhY2UtaXRlbXM6
IGNlbnRlcjsgd2lkdGg6IDE3cHg7IGhlaWdodDogMTdweDsgYm9yZGVyLXJhZGl1czogNTAlOwog
ICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IGNvbG9yOiB2YXIoLS1kYW5nZXIp
OyBmb250LXNpemU6IDExcHg7IGxpbmUtaGVpZ2h0OiAxOwogICAgfQogICAgLmRyLWxhdCB7IHBh
ZGRpbmc6IDFweCA2cHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7IGZvbnQtc2l6ZTogMTFweDsgZm9u
dC13ZWlnaHQ6IDYwMDsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsgfQogICAg
LmRyLWxhdC5mYXN0IHsgYmFja2dyb3VuZDogdmFyKC0tZ29vZC1zb2Z0KTsgY29sb3I6IHZhcigt
LWdvb2QpOyB9CiAgICAuZHItbGF0Lm1pZCB7IGJhY2tncm91bmQ6IHZhcigtLXdhcm4tc29mdCk7
IGNvbG9yOiB2YXIoLS13YXJuKTsgfQogICAgLmRyLWxhdC5zbG93IHsgYmFja2dyb3VuZDogdmFy
KC0tZGFuZ2VyLXNvZnQpOyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgfQogICAgLmRyLW1pbmktc3Bp
biB7CiAgICAgIGRpc3BsYXk6IGlubGluZS1ibG9jazsgd2lkdGg6IDEzcHg7IGhlaWdodDogMTNw
eDsgYm9yZGVyLXJhZGl1czogNTAlOwogICAgICBib3JkZXI6IDJweCBzb2xpZCB2YXIoLS1saW5l
KTsgYm9yZGVyLXRvcC1jb2xvcjogdmFyKC0tYWNjZW50KTsKICAgICAgYW5pbWF0aW9uOiBhc3lu
Y1NwaW4gLjdzIGxpbmVhciBpbmZpbml0ZTsgdmVydGljYWwtYWxpZ246IG1pZGRsZTsKICAgIH0K
ICAgIC5pbXAtYm94IHsgcGFkZGluZzogOXB4IDExcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7IGJh
Y2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGZvbnQtc2l6ZTogMTJweDsgfQogICAgLnNwZWVk
LWdyaWQgeyBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBt
aW5tYXgoMCwgMWZyKSk7IGdhcDogOHB4OyB9CiAgICAuc3BlZWQtc3ViIHsgZGlzcGxheTogZmxl
eDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA0cHg7IH0KICAgIC5zcGVlZC1zdWIgc3Bh
biB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQogICAgLnByZXNldC1y
b3cgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LXdyYXA6IHdyYXA7IGdhcDogNnB4OyBtYXJnaW4tdG9w
OiAycHg7IH0KICAgIC5wcmVzZXQtY2hpcCB7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigt
LWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xvcjogdmFyKC0tdGV4dCk7
CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgZm9udC13ZWlnaHQ6IDU1MDsgcGFkZGluZzogM3B4IDlw
eDsgYm9yZGVyLXJhZGl1czogOTk5cHg7CiAgICAgIGN1cnNvcjogcG9pbnRlcjsgdHJhbnNpdGlv
bjogYm9yZGVyLWNvbG9yIC4xNXMsIGJhY2tncm91bmQgLjE1cywgY29sb3IgLjE1czsKICAgIH0K
ICAgIC5wcmVzZXQtY2hpcDpob3ZlciB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50KTsgY29s
b3I6IHZhcigtLWFjY2VudCk7IH0KICAgIC5pcC1waWNrLWxpc3QgewogICAgICBkaXNwbGF5OiBm
bGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDZweDsKICAgICAgbWF4LWhlaWdodDog
MTQ4cHg7IG92ZXJmbG93LXk6IGF1dG87CiAgICAgIHBhZGRpbmc6IDhweDsgYm9yZGVyOiAxcHgg
c29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDEwcHg7IGJhY2tncm91bmQ6IHZhcigt
LXN1cmZhY2UtMik7CiAgICB9CiAgICAuaXAtcGljay1pdGVtIHsKICAgICAgZGlzcGxheTogZmxl
eDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA4cHg7CiAgICAgIGZvbnQtc2l6ZTogMTJweDsg
Y3Vyc29yOiBwb2ludGVyOyBwYWRkaW5nOiA0cHggNnB4OyBib3JkZXItcmFkaXVzOiA3cHg7CiAg
ICAgIHRyYW5zaXRpb246IGJhY2tncm91bmQgLjEyczsKICAgIH0KICAgIC5pcC1waWNrLWl0ZW06
aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgfQogICAgLmlwLXBpY2staXRlbSBp
bnB1dFt0eXBlPSJjaGVja2JveCJdIHsgYWNjZW50LWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBjdXJz
b3I6IHBvaW50ZXI7IGZsZXg6IDAgMCBhdXRvOyB9CiAgICAuaXAtZmFtIHsKICAgICAgZm9udC1z
aXplOiAxMHB4OyBmb250LXdlaWdodDogNjUwOyBwYWRkaW5nOiAxcHggNnB4OyBib3JkZXItcmFk
aXVzOiA5OTlweDsgZmxleDogMCAwIGF1dG87CiAgICAgIGJhY2tncm91bmQ6IGNvbG9yLW1peChp
biBzcmdiLCB2YXIoLS1hY2NlbnQpIDE0JSwgdHJhbnNwYXJlbnQpOyBjb2xvcjogdmFyKC0tYWNj
ZW50KTsKICAgIH0KICAgIC5pcC1mYW0udjYgeyBiYWNrZ3JvdW5kOiBjb2xvci1taXgoaW4gc3Jn
YiwgdmFyKC0tZ29vZCkgMTQlLCB0cmFuc3BhcmVudCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQog
ICAgLmlwLWFkZHIgeyBmb250LWZhbWlseTogdWktbW9ub3NwYWNlLCBTRk1vbm8tUmVndWxhciwg
TWVubG8sIENvbnNvbGFzLCBtb25vc3BhY2U7IGZvbnQtc2l6ZTogMTJweDsgd29yZC1icmVhazog
YnJlYWstYWxsOyB9CiAgICAuaXAtZW1wdHkgeyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IHBhZGRpbmc6IDRweCAycHg7IH0KCiAgICBAbWVkaWEgKG1heC13aWR0aDogOTIw
cHgpIHsKICAgICAgLnRvcGJhciB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogMWZyOyBqdXN0aWZ5
LWl0ZW1zOiBzdGFydDsgfQogICAgICAucGlsbC1uYXYgeyBvcmRlcjogMzsgfQogICAgICAudG9w
LXJpZ2h0IHsgcG9zaXRpb246IGFic29sdXRlOyB0b3A6IDIwcHg7IHJpZ2h0OiAyNHB4OyB9CiAg
ICAgIC5vdmVydmlldy1ncmlkLCAudXNlci1jYXJkcywgLnNldHRpbmdzLXN0YWNrLCAucGxhY2Vo
b2xkZXItZ3JpZCwgLnJ1bGVzLXNwbGl0LCAuc2l0ZS1saXN0IHsgZ3JpZC10ZW1wbGF0ZS1jb2x1
bW5zOiAxZnI7IH0KICAgICAgLmFkbWluLWNhcmQtbWFpbiB7IGdyaWQtdGVtcGxhdGUtY29sdW1u
czogMWZyOyB9CiAgICAgIC5hZG1pbi1hY3Rpb25zIHsganVzdGlmeS1jb250ZW50OiBmbGV4LXN0
YXJ0OyB9CiAgICAgIC5hZG1pbi1zdGF0cyB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0
KDIsIG1pbm1heCgwLCAxZnIpKTsgfQogICAgICAucW9zLXByb2YtZ3JpZCB7IGdyaWQtdGVtcGxh
dGUtY29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgwLCAxZnIpKTsgfQogICAgICAucnVsZXMtbmF2
IHsgYm9yZGVyLXJpZ2h0OiAwOyBib3JkZXItYm90dG9tOiAxcHggc29saWQgdmFyKC0tbGluZSk7
IH0KICAgICAgLmFkZC1iYXIgeyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IDFmcjsgfQogICAgICAu
dS1zdGF0cyB7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDIsIG1pbm1heCgwLCAxZnIp
KTsgfQogICAgfQogIDwvc3R5bGU+CjwvaGVhZD4KPGJvZHk+CiAgPGRpdiBjbGFzcz0ic2hlbGwi
PgogICAgPGhlYWRlciBjbGFzcz0idG9wYmFyIj4KICAgICAgPGRpdiBjbGFzcz0iYnJhbmQiPgog
ICAgICAgIDxzcGFuIGNsYXNzPSJicmFuZC1kb3QiIGlkPSJjb25uLWRvdCIgYXJpYS1oaWRkZW49
InRydWUiPjwvc3Bhbj4KICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAg
ICA8ZGl2IGNsYXNzPSJicmFuZC10aXRsZSI+5rWB6YeP566h55CG5o6n5Yi25Y+wPC9kaXY+CiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJicmFuZC1zdWIiPjxzcGFuIGlkPSJhZG1pbi1uYW1lIj7nrqHn
kIblkZjpqozor4HkuK08L3NwYW4+IMK3IDxzcGFuIGlkPSJ1cGRhdGVkIj7mraPlnKjov57mjqU8
L3NwYW4+PC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPG5hdiBjbGFz
cz0icGlsbC1uYXYiIGFyaWEtbGFiZWw9IuS4u+WvvOiIqiI+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0icGlsbC10YWIgYWN0aXZlIiB0eXBlPSJidXR0b24iIGRhdGEtdGFiPSJtYWluIj7mgLvop4jk
uI7nlKjmiLc8L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJwaWxsLXRhYiIgdHlwZT0i
YnV0dG9uIiBkYXRhLXRhYj0icnVsZXMiPuebtOi/nuinhOWImTwvYnV0dG9uPgogICAgICAgIDxi
dXR0b24gY2xhc3M9InBpbGwtdGFiIiB0eXBlPSJidXR0b24iIGRhdGEtdGFiPSJzZXR0aW5ncyI+
6LSm5Y2V5LiO6K6+572uPC9idXR0b24+CiAgICAgIDwvbmF2PgoKICAgICAgPGRpdiBjbGFzcz0i
dG9wLXJpZ2h0Ij4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIg
aWQ9InRoZW1lLWJ0biIgYXJpYS1sYWJlbD0i5YiH5o2i5rex5rWF6Imy5Li76aKYIj7mt7HoibI8
L2J1dHRvbj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9
ImxvZ291dC1idG4iIHRpdGxlPSLpgIDlh7rlvZPliY3mtY/op4jlmajnmbvlvZXkvJror50iPumA
gOWHujwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvaGVhZGVyPgoKICAgIDxkaXYgY2xhc3M9
ImVycm9yLXBhbmVsIiBpZD0iZXJyb3ItcGFuZWwiIHJvbGU9ImFsZXJ0Ij48L2Rpdj4KCiAgICA8
IS0tIFRBQiAxOiBPVkVSVklFVyArIFVTRVJTIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXcg
YWN0aXZlIiBpZD0idGFiLW1haW4iPgogICAgICA8ZGl2IGNsYXNzPSJvdmVydmlldy1ncmlkIj4K
ICAgICAgICA8IS0tIFRvcC1MZWZ0OiBMaXZlIFNwZWVkICsgNjBzIFdhdmVmb3JtIC0tPgogICAg
ICAgIDxhcnRpY2xlIGNsYXNzPSJvdi1jYXJkIiBhcmlhLWxhYmVsPSLlhajmnI3lrp7ml7bnvZHp
gJ8iPgogICAgICAgICAgPGRpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAg
ICAgICAgICAgICAgPHNwYW4+5YWo5pyN5a6e5pe2572R6YCf77yI6L+RIDYwIOenku+8iTwvc3Bh
bj4KICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2UgZ29vZCIgaWQ9ImFjdGl2ZS11c2Vy
cy1iYWRnZSI+5Yqg6L295LitPC9zcGFuPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAg
PGRpdiBjbGFzcz0idi1iaWciIGlkPSJsaXZlLXNwZWVkIj7igJQ8L2Rpdj4KICAgICAgICAgICAg
PGRpdiBjbGFzcz0idi1zdWIiIGlkPSJ3YXZlLW1ldGEiPuWFqOS9k+eUqOaIt+S4iuS8oOS4juS4
i+i9veWQiOiuoSDCtyDmr4/np5LliLfmlrA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgPHN2ZyBpZD0ibWluaS13YXZlIiB2aWV3Qm94PSIwIDAgNDgwIDU4IiB3aWR0aD0iMTAwJSIg
aGVpZ2h0PSI1OCIgcHJlc2VydmVBc3BlY3RSYXRpbz0ibm9uZSIgYXJpYS1sYWJlbD0i6L+RIDYw
IOenkue9kemAn+azouW9oiI+PC9zdmc+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0t
IFRvcC1SaWdodDogMzAtZGF5IERhaWx5IFRyYWZmaWMgVHJlbmQgKDYwcyBwb2xsaW5nIHZpYSBH
RVQgYXBpL2hpc3RvcnkpIC0tPgogICAgICAgIDxhcnRpY2xlIGNsYXNzPSJvdi1jYXJkIiBhcmlh
LWxhYmVsPSLov5EgMzAg5aSp5rWB6YeP6LaL5Yq/Ij4KICAgICAgICAgIDxkaXYgY2xhc3M9InYt
bGFiZWwiIHN0eWxlPSJmbGV4LXdyYXA6d3JhcCI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRp
c3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+CiAgICAgICAgICAgICAgPHNw
YW4+6L+RIDMwIOWkqea1gemHj+i2i+WKvzwvc3Bhbj4KICAgICAgICAgICAgICA8c3BhbiBjbGFz
cz0iYmFkZ2UgYWNjZW50IiBpZD0iaGlzdC10b3RhbC1iYWRnZSI+5ZCI6K6hIOKAlDwvc3Bhbj4K
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9Imhpc3QtaGVhZC1yaWdo
dCI+CiAgICAgICAgICAgICAgPHNlbGVjdCBjbGFzcz0iaGlzdC1zZWxlY3QiIGlkPSJoaXN0LXVz
ZXItc2VsZWN0IiBhcmlhLWxhYmVsPSLnrZvpgInljoblj7LmtYHph4/nlKjmiLciPgogICAgICAg
ICAgICAgICAgPG9wdGlvbiB2YWx1ZT0iIj7lhajmnI3mgLvorqE8L29wdGlvbj4KICAgICAgICAg
ICAgICA8L3NlbGVjdD4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgIDxkaXYgY2xhc3M9Imhpc3Qtd3JhcCIgaWQ9Imhpc3Qtd3JhcCI+CiAgICAgICAgICAgIDxz
dmcgY2xhc3M9Imhpc3Qtc3ZnIiBpZD0iaGlzdC1zdmciIHZpZXdCb3g9IjAgMCA0ODAgMTEyIiBw
cmVzZXJ2ZUFzcGVjdFJhdGlvPSJub25lIiBhcmlhLWxhYmVsPSLov5EgMzAg5aSp5q+P5pel5rWB
6YeP5p+x54q25Zu+Ij48L3N2Zz4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC10b29sdGlw
IiBpZD0iaGlzdC10b29sdGlwIiByb2xlPSJ0b29sdGlwIj48L2Rpdj4KICAgICAgICAgIDwvZGl2
PgogICAgICAgIDwvYXJ0aWNsZT4KCiAgICAgICAgPCEtLSBCb3R0b20tTGVmdDogU2VydmVyIE1v
bnRobHkgUXVvdGEgKERvbnV0IFJpbmcgKyA0LXJvdyBLVikgLS0+CiAgICAgICAgPGFydGljbGUg
Y2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuacjeWKoeWZqOaciOa1gemHj+mFjeminSI+CiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4KICAgICAgICAgICAgPHNwYW4gaWQ9InNlcnZl
ci1xdW90YS10aXRsZSIgc3R5bGU9ImZvbnQtd2VpZ2h0OjYwMDtjb2xvcjp2YXIoLS10ZXh0KSI+
5pyN5Yqh5Zmo5pyI5rWB6YeP6YWN6aKdPC9zcGFuPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJidG4gbGluay1idG4iIHR5cGU9ImJ1dHRvbiIgaWQ9ImdvdG8tc2V0dGluZ3MtYnRuIiB0aXRs
ZT0i54K55Ye75YmN5b6A6LSm5Y2V5LiO6K6+572uIj7liankvZkg4oCUIOWkqemHjee9rjwvYnV0
dG9uPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1ib2R5Ij4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0iZG9udXQtd3JhcCI+CiAgICAgICAgICAgICAgPHN2ZyBj
bGFzcz0iZG9udXQtc3ZnIiB2aWV3Qm94PSIwIDAgMTIwIDEyMCIgYXJpYS1oaWRkZW49InRydWUi
PgogICAgICAgICAgICAgICAgPGNpcmNsZSBjbGFzcz0iZG9udXQtdHJhY2siIGN4PSI2MCIgY3k9
IjYwIiByPSI0OCIvPgogICAgICAgICAgICAgICAgPGNpcmNsZSBjbGFzcz0iZG9udXQtYXJjIiBp
ZD0ic2VydmVyLXF1b3RhLXJpbmciIGN4PSI2MCIgY3k9IjYwIiByPSI0OCIgdHJhbnNmb3JtPSJy
b3RhdGUoLTkwIDYwIDYwKSIgc3Ryb2tlLWRhc2hhcnJheT0iMzAxLjU5IiBzdHJva2UtZGFzaG9m
ZnNldD0iMzAxLjU5IiBzdHlsZT0ib3BhY2l0eTowIi8+CiAgICAgICAgICAgICAgPC9zdmc+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0iZG9udXQtY2VudGVyIj4KICAgICAgICAgICAgICAgIDxz
dHJvbmcgY2xhc3M9ImRvbnV0LXBjdCIgaWQ9InNlcnZlci1xdW90YS1wY3QiPuKAlDwvc3Ryb25n
PgogICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImRvbnV0LXN1YiI+5bey5raI6ICXPC9zcGFu
PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRp
diBjbGFzcz0icXVvdGEta3YiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLXJvdyI+
PHNwYW4+5pyI5oC76YeP5LiK6ZmQPC9zcGFuPjxzdHJvbmcgaWQ9InNlcnZlci1xdW90YSI+4oCU
PC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bh
bj7mnKzmnIjlt7LnlKg8L3NwYW4+PHN0cm9uZyBpZD0idG90YWwtdXNlZCI+4oCUPC9zdHJvbmc+
PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7kuIrkvKAg
LyDkuIvovb08L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXVwZG93biI+4oCUPC9zdHJvbmc+PC9k
aXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93Ij48c3Bhbj7lvZPliY3liank
vZk8L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXJlbWFpbmluZyIgY2xhc3M9Imdvb2QiPuKAlDwv
c3Ryb25nPjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAg
IDwvYXJ0aWNsZT4KCiAgICAgICAgPCEtLSBCb3R0b20tUmlnaHQ6IFNlcnZlciBIZWFsdGggLyBz
aW5nLWJveCBTdGF0dXMgKDVzIGluZGVwZW5kZW50IHBvbGxpbmcpIC0tPgogICAgICAgIDxhcnRp
Y2xlIGNsYXNzPSJvdi1jYXJkIiBhcmlhLWxhYmVsPSLmnI3liqHlmajlgaXlurfkuI4gc2luZy1i
b3gg54q25oCBIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICA8
ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo4cHgiPgogICAg
ICAgICAgICAgIDxzcGFuPnNpbmctYm94IOacjeWKoTwvc3Bhbj4KICAgICAgICAgICAgICA8c3Bh
biBjbGFzcz0iYmFkZ2UiIGlkPSJzeXMtc3RhdHVzLWJhZGdlIj7mo4DmtYvkuK08L3NwYW4+CiAg
ICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8c3BhbiBpZD0ic3lzLXVwdGltZSI+4oCUPC9z
cGFuPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzeXMtZ3JpZCI+CiAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1waWxsIj48c3Bhbj5DUFU8L3NwYW4+PHN0cm9uZyBp
ZD0ic3lzLWNwdS12YWwiPuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0i
c3lzLWNwdS1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJzeXMtcGlsbCI+PHNwYW4+5YaF5a2YPC9zcGFuPjxzdHJvbmcgaWQ9InN5
cy1tZW0tdmFsIj7igJQ8L3N0cm9uZz48ZGl2IGNsYXNzPSJzeXMtbWluaSI+PGkgaWQ9InN5cy1t
ZW0tYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvaT48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgPGRp
diBjbGFzcz0ic3lzLXBpbGwiPjxzcGFuPuejgeebmDwvc3Bhbj48c3Ryb25nIGlkPSJzeXMtZGlz
ay12YWwiPuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0ic3lzLWRpc2st
YmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvaT48L2Rpdj48L2Rpdj4KICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIGlkPSJzeXMtZGV0YWlsIj7mraPlnKjph4fpm4bm
nI3liqHlmajlgaXlurfnirbmgIHvvIjmr48gNSDnp5LliLfmlrDvvInigKY8L2Rpdj4KICAgICAg
ICA8L2FydGljbGU+CiAgICAgIDwvZGl2PgoKICAgICAgPCEtLSBBZG1pbiBEZWRpY2F0ZWQgWm9u
ZSAtLT4KICAgICAgPHNlY3Rpb24gY2xhc3M9ImFkbWluLXpvbmUiIGlkPSJhZG1pbi16b25lIiBh
cmlhLWxhYmVsPSLnrqHnkIblkZjkuJPlsZ4iPjwvc2VjdGlvbj4KCiAgICAgIDxkaXYgY2xhc3M9
InNlYy1oZWFkIj4KICAgICAgICA8ZGl2PgogICAgICAgICAgPGgyIGlkPSJ1c2Vycy10aXRsZSI+
55So5oi36Z2i5p2/PC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7mjInpq5jnuqfl
nKjliY3jgIHmma7pgJrlnKjlkI7mjpLluo/vvJvpop3luqYgMCBHQiDooajnpLrkuI3pmZDph4/v
vIjlhbHkuqvmnI3liqHlmajmnIjmtYHph4/vvIk8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAg
ICA8ZGl2IGNsYXNzPSJzZWMtYWN0aW9ucyI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzZWciIGlk
PSJwcmlvLWZpbHRlciIgcm9sZT0iZ3JvdXAiIGFyaWEtbGFiZWw9IuaMieS8mOWFiOe6p+etm+mA
ieeUqOaItyI+CiAgICAgICAgICAgIDxidXR0b24gdHlwZT0iYnV0dG9uIiBjbGFzcz0iYWN0aXZl
IiBkYXRhLXByaW89ImFsbCI+5YWo6YOoPC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gdHlw
ZT0iYnV0dG9uIiBkYXRhLXByaW89InZpcCI+4pqhIOmrmOe6pzwvYnV0dG9uPgogICAgICAgICAg
ICA8YnV0dG9uIHR5cGU9ImJ1dHRvbiIgZGF0YS1wcmlvPSJzdGFuZGFyZCI+5pmu6YCaPC9idXR0
b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNlZyIgcm9sZT0iZ3Jv
dXAiIGFyaWEtbGFiZWw9IueUqOaIt+WIl+ihqOinhuWbvuWIh+aNoiI+CiAgICAgICAgICAgIDxi
dXR0b24gdHlwZT0iYnV0dG9uIiBjbGFzcz0iYWN0aXZlIiBpZD0ibW9kZS1jYXJkIj7ljaHniYfo
p4blm748L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBlPSJidXR0b24iIGlkPSJtb2Rl
LXRhYmxlIj7ooajmoLzop4blm748L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImFkZC11c2Vy
LWJ0biI+77yLIOaWsOW7uueUqOaItzwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rp
dj4KCiAgICAgIDxkaXYgY2xhc3M9InVzZXItY2FyZHMiIGlkPSJjYXJkcy1ib3giPgogICAgICAg
IDxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5q2j5Zyo
6K+75Y+W55So5oi35pWw5o2u4oCmPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFz
cz0idGFibGUtd3JhcCIgaWQ9InRhYmxlLWJveCIgc3R5bGU9ImRpc3BsYXk6bm9uZSI+CiAgICAg
ICAgPHRhYmxlIGFyaWEtbGFiZWw9IueUqOaIt+a1gemHj+WSjOmZkOminSI+CiAgICAgICAgICA8
dGhlYWQ+CiAgICAgICAgICAgIDx0cj4KICAgICAgICAgICAgICA8dGg+55So5oi3PC90aD4KICAg
ICAgICAgICAgICA8dGg+54q25oCBPC90aD4KICAgICAgICAgICAgICA8dGg+5o6l5YWl5pa55byP
PC90aD4KICAgICAgICAgICAgICA8dGg+5aSH5rOoL+WIsOacny/mqKHlvI88L3RoPgogICAgICAg
ICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6hIj7lrp7ml7bp
gJ/luqY8L3RoPgogICAgICAgICAgICAgIDx0aD7kuIrkvKAgLyDkuIvovb08L3RoPgogICAgICAg
ICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35pys5ZGo5pyf5LiK5Lyg5LiO5LiL6L295LmL5ZKM
Ij7kuKrkurrlt7LnlKg8L3RoPgogICAgICAgICAgICAgIDx0aD7mgLvmtYHph488L3RoPgogICAg
ICAgICAgICAgIDx0aCBzdHlsZT0idGV4dC1hbGlnbjpyaWdodCI+566h55CGPC90aD4KICAgICAg
ICAgICAgPC90cj4KICAgICAgICAgIDwvdGhlYWQ+CiAgICAgICAgICA8dGJvZHkgaWQ9InRhYmxl
LWJvZHkiPgogICAgICAgICAgICA8dHI+PHRkIGNvbHNwYW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWdu
OmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7mraPlnKjor7vlj5bnlKjm
iLfmlbDmja7igKY8L3RkPjwvdHI+CiAgICAgICAgICA8L3Rib2R5PgogICAgICAgIDwvdGFibGU+
CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDI6IERJUkVDVCBSVUxF
UyAoTEVGVC1SSUdIVCBTUExJVCkgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmlldyIgaWQ9InRh
Yi1ydWxlcyI+CiAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWhlYWQiPgogICAgICAgIDxkaXY+CiAg
ICAgICAgICA8aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxOHB4Ij7orrrmloflupPkuI7m
oKHlm63nvZHnm7Tov57op4TliJk8L2gyPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0
eWxlPSJtYXJnaW4tdG9wOjNweCI+6KeE5YiZ55u05o6l5YaF6IGU6L+b55So5oi36K6i6ZiF6YWN
572uIMK3IOWuouaIt+err+iHquWKqOaIluaJi+WKqOabtOaWsOiuoumYheaXtuWQjOatpeeUn+aV
iO+8jOmbtumineWklui9ruivouW8gOmUgDwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxk
aXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6OHB4O2FsaWduLWl0ZW1zOmNlbnRlcjtmbGV4LXdy
YXA6d3JhcCI+CiAgICAgICAgICA8aW5wdXQgdHlwZT0iZmlsZSIgaWQ9ImRyLWZpbGUtaW5wdXQi
IGFjY2VwdD0iLnlhbWwsLnltbCwuY3N2LC5qc29uIiBoaWRkZW4+CiAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImRyLWltcG9ydC1idG4iPuWvvOWFpein
hOWImTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0
b24iIGlkPSJkci1leHBvcnQtY3N2LWJ0biI+5a+85Ye6IENTVjwvYnV0dG9uPgogICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQtanNvbi1i
dG4iPuWvvOWHuiBKU09OPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgoKICAg
ICAgPGRpdiBjbGFzcz0icnVsZXMtc3BsaXQiPgogICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLW5h
diIgaWQ9InJ1bGVzLW5hdiI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBh
ZGRpbmc6MTJweCI+5q2j5Zyo5Yqg6L2955u06L+e6KeE5YiZ4oCmPC9kaXY+CiAgICAgICAgPC9k
aXY+CiAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGV0YWlsIiBpZD0icnVsZXMtZGV0YWlsIj4K
ICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7or7fpgInmi6nlt6bkvqfliIbnu4Tmn6XnnIvm
mI7nu4Y8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICA8L3NlY3Rpb24+Cgog
ICAgPCEtLSBUQUIgMzogQklMTElORyAmIFNFVFRJTkdTIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9
InZpZXciIGlkPSJ0YWItc2V0dGluZ3MiPgogICAgICA8ZGl2IGNsYXNzPSJzZXR0aW5ncy1zdGFj
ayI+CiAgICAgICAgPGZvcm0gY2xhc3M9ImNhcmQtcGFuZWwgc2V0dGluZ3MtY2FyZCIgaWQ9InNl
dHRpbmdzLWZvcm0iPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2V0dGluZ3MtaGVhZCI+CiAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InNldHRpbmdzLWhlYWQtcm93Ij4KICAgICAgICAgICAgICA8aDI+
6LSm5Y2V5ZGo5pyf5LiO6LaF6aKd562W55WlPC9oMj4KICAgICAgICAgICAgPC9kaXY+CiAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7nu5/kuIDmjInljJfkuqzml7bpl7TvvIhVVEMrOO+8
ieaJp+ihjO+8m+S/ruaUuei0puWNleaXpeS4jeS8mua4hembtuW9k+WJjeWRqOacn+W3sueUqOa1
gemHjzwvZGl2PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBjbGFzcz0iZmllbGQi
PgogICAgICAgICAgICA8bGFiZWwgZm9yPSJzZXQtcXVvdGEtdGIiPuacjeWKoeWZqOaciOa1gemH
j+S4iumZkO+8iFRC77yJPC9sYWJlbD4KICAgICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIg
aWQ9InNldC1xdW90YS10YiIgdHlwZT0ibnVtYmVyIiBtaW49IjAuMDEiIHN0ZXA9IjAuMDEiIHZh
bHVlPSI0IiBpbnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJoZWxwIj7miYDmnInkuI3pmZDpop3nlKjmiLfkuI7nrqHnkIblkZjlhbHkuqvmraTmnIjm
tYHph4/msaDvvIzkv67mlLnlkI7nq4vljbPmm7TmlrDmjqfliLblj7DkuI7orqLpmIXov5vluqbm
naHjgII8L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9ImZpZWxk
Ij4KICAgICAgICAgICAgPGxhYmVsIGZvcj0ic2V0LXJlc2V0LWRheSI+5q+P5pyI6LSm5Y2V6YeN
572u5pel77yIMeKAkzMx77yM5YyX5Lqs5pe26Ze0IFVUQys477yJPC9sYWJlbD4KICAgICAgICAg
ICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1yZXNldC1kYXkiIHR5cGU9Im51bWJlciIg
bWluPSIxIiBtYXg9IjMxIiBzdGVwPSIxIiB2YWx1ZT0iMSIgaW5wdXRtb2RlPSJudW1lcmljIiBy
ZXF1aXJlZD4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+6YGHIDIg5pyI5oiW5bCP5pyI
6Ieq5Yqo5oyJ5b2T5pyI5pyA5ZCO5LiA5aSp5aSE55CG77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya
5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YeP77yM5paw6YeN572u5pel5LuO5LiL5Liq5ZGo
5pyf55Sf5pWI44CCPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNz
PSJzd2l0Y2gtcm93Ij4KICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8ZGl2IHN0eWxl
PSJmb250LXNpemU6MTNweDtmb250LXdlaWdodDo2MDAiPui2hemineiHquWKqOWBnOeUqOaZrumA
mueUqOaItzwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7mr48gMzAg56eS
5qOA5p+l5LiA5qyh77yb5byA5ZCv5ZCO5pmu6YCa55So5oi36LaF6aKd6Ieq5Yqo5YGc55So77yM
5LiL5Liq6LSm5Y2V5pel6Ieq5Yqo5oGi5aSN77yI566h55CG5ZGY5LiN5Y+X5b2x5ZON77yJPC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gi
IHR5cGU9ImJ1dHRvbiIgaWQ9InNldC1hdXRvLWRpc2FibGUiIHJvbGU9InN3aXRjaCIgYXJpYS1j
aGVja2VkPSJmYWxzZSIgYXJpYS1sYWJlbD0i6LaF6aKd6Ieq5Yqo5YGc55So5pmu6YCa55So5oi3
Ij48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9InNldHRp
bmdzLWZvb3QgYmV0d2VlbiI+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJ2LXN1YiIgaWQ9InNl
dHRpbmdzLWN5Y2xlLW5vdGUiPuW9k+WJjei0puWNleWRqOacn++8muKAlDwvc3Bhbj4KICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9InNldHRp
bmdzLXN1Ym1pdCI+5L+d5a2Y6K6+572uPC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAg
ICA8L2Zvcm0+CgogICAgICAgIDxmb3JtIGNsYXNzPSJjYXJkLXBhbmVsIHNldHRpbmdzLWNhcmQi
IGlkPSJuaWdodC1mcmVlLWZvcm0iPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2V0dGluZ3MtaGVh
ZCI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InNldHRpbmdzLWhlYWQtcm93Ij4KICAgICAgICAg
ICAgICA8aDI+5aSc6Ze05qCh5Zut572R5YWN6LS55pe25q6155u06L+ePC9oMj4KICAgICAgICAg
ICAgICA8c3BhbiBjbGFzcz0iYmFkZ2UiIGlkPSJuaWdodC1mcmVlLWJhZGdlIj7lt7LlhbPpl608
L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+
5a+55omA5pyJ44CM5qCh5Zut5YWN5rWB44CN6K6i6ZiF57uf5LiA55Sf5pWI77yI5YyX5Lqs5pe2
6Ze0VVRDKzjvvInvvJvjgIzluLjop4TliIbmtYHjgI3nlKjmiLflhajlpKnlm73lhoXnm7Tov57k
uI3lj5flvbHlk408L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9
InN3aXRjaC1yb3ciPgogICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAgIDxkaXYgc3R5bGU9
ImZvbnQtc2l6ZToxM3B4O2ZvbnQtd2VpZ2h0OjYwMCI+5ZCv55So5aSc6Ze05YWN6LS55pe25q61
6Ieq5Yqo55u06L+e5LiO5aSW572R5Y+M5qCI5oup5LyYPC9kaXY+CiAgICAgICAgICAgICAgPGRp
diBjbGFzcz0idi1zdWIiPuWFjei0ueaXtuauteWGheWbveWGhee9keermeS4jlFRL+W+ruS/oeiH
quWKqOi1sOacrOWcsERJUkVDVOebtOi/nu+8jOWklue9keiHquWKqOaUvuW8gElQdjQrSVB2NuiK
gueCuea1i+mAn+aLqeS8mDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0ic3dpdGNoIiB0eXBlPSJidXR0b24iIGlkPSJzZXQtbmlnaHQtZW5hYmxlZCIg
cm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9ImZhbHNlIiBhcmlhLWxhYmVsPSLlkK/nlKjlpJzp
l7TlhY3otLnml7bmrrXoh6rliqjnm7Tov57kuI7lpJbnvZHlj4zmoIjmi6nkvJgiPjwvYnV0dG9u
PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAg
ICAgICA8bGFiZWw+5qCh5Zut572R5YWN6LS55pe26Ze05q6177yIMjTlsI/ml7bliLYgSEg6TU3v
vIzmlK/mjIHot6jljYjlpJzvvIzljJfkuqzml7bpl7RVVEMrOO+8iTwvbGFiZWw+CiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InNwZWVkLWdyaWQiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNw
ZWVkLXN1YiI+CiAgICAgICAgICAgICAgICA8c3Bhbj7lvIDlp4vml7bpl7Q8L3NwYW4+CiAgICAg
ICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0ic2V0LW5pZ2h0LXN0YXJ0IiB0eXBl
PSJ0ZXh0IiBtYXhsZW5ndGg9IjUiIHZhbHVlPSIwMDowMCIgcGxhY2Vob2xkZXI9IjAwOjAwIiBp
bnB1dG1vZGU9Im51bWVyaWMiIGF1dG9jb21wbGV0ZT0ib2ZmIiByZXF1aXJlZD4KICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAgICAg
ICAgICAgICAgPHNwYW4+57uT5p2f5pe26Ze0PC9zcGFuPgogICAgICAgICAgICAgICAgPGlucHV0
IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1uaWdodC1lbmQiIHR5cGU9InRleHQiIG1heGxlbmd0aD0i
NSIgdmFsdWU9IjA1OjAwIiBwbGFjZWhvbGRlcj0iMDU6MDAiIGlucHV0bW9kZT0ibnVtZXJpYyIg
YXV0b2NvbXBsZXRlPSJvZmYiIHJlcXVpcmVkPgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0icHJlc2V0LXJvdyIgaWQ9Im5pZ2h0
LXByZXNldHMiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBl
PSJidXR0b24iIGRhdGEtbmlnaHQtc3RhcnQ9IjAwOjAwIiBkYXRhLW5pZ2h0LWVuZD0iMDU6MDAi
PjAwOjAw4oCTMDU6MDDvvIjpu5jorqTvvIk8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLW5pZ2h0LXN0YXJ0PSIyMzoz
MCIgZGF0YS1uaWdodC1lbmQ9IjA1OjMwIj4yMzozMOKAkzA1OjMwPC9idXR0b24+CiAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1uaWdo
dC1zdGFydD0iMjM6MDAiIGRhdGEtbmlnaHQtZW5kPSIwNjowMCI+MjM6MDDigJMwNjowMDwvYnV0
dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYg
Y2xhc3M9ImhlbHAiIGlkPSJuaWdodC1mcmVlLWhlbHAiPumYsuiuoei0ueWuieWFqOe8k+WGsu+8
muWuouaIt+err+avjzYw56eS6Ieq5Yqo5ZCM5q2l77yM5pyN5Yqh56uv5a6e6ZmF5LqOMDA6MDHl
vIDlkK/nm7Tov57jgIEwNDo1N+aPkOWJjTPliIbpkp/liIflm57nuq9JUHY25YWN5rWB77yM6Ziy
5q2iMDU6MDDorqHotLnmgaLlpI3lkI7lgbfot5HmoKHlm63nvZHmtYHph4/jgILpppbmrKHljYfn
uqflkI7or7forqnlt7Llr7zlhaXml6forqLpmIXnmoTlrqLmiLfnq6/ngrnkuIDmrKHjgIzliLfm
lrDorqLpmIXjgI3vvIjmraTlkI7mr4/lpKnliLDngrnoh6rliqjliIfmjaLvvInvvJvliIflm57m
l7ZDbGFzaOS4jeS8muS4u+WKqOaWreW8gOW3suW7uueri+eahOaMgee7rei/nuaOpe+8jOivt+WL
v+i3qDA1OjAw5oyC5Y2V6L+e5o6l55u06L+e5aSn5paH5Lu25LiL6L2944CCPC9kaXY+CgogICAg
ICAgICAgPGRpdiBjbGFzcz0ic2V0dGluZ3MtZm9vdCI+CiAgICAgICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJuaWdodC1zdWJtaXQiPuS/neWtmOWk
nOmXtOebtOi/nuiuvue9rjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9mb3Jt
PgoKICAgICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCBzZXR0aW5ncy1jYXJkIiBpZD0icW9z
LWZvcm0iPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2V0dGluZ3MtaGVhZCI+CiAgICAgICAgICAg
IDxkaXYgY2xhc3M9InNldHRpbmdzLWhlYWQtcm93Ij4KICAgICAgICAgICAgICA8aDI+UW9TIOa1
gemHj+WIhue6p+S/nemanDwvaDI+CiAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlIiBp
ZD0icW9zLXRjLWJhZGdlIj7mo4DmtYvkuK08L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+5Z+65LqOIExpbnV4IEhUQiArIHByaW8gKyBmcV9j
b2RlbO+8jOWvuSBIeXN0ZXJpYTIg5LiOIFRVSUMg5Y+M5Y2P6K6u57uf5LiA6LCD5bqmPC9kaXY+
CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJzd2l0Y2gtcm93Ij4KICAg
ICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJmb250LXNpemU6MTNweDtm
b250LXdlaWdodDo2MDAiPuWQr+eUqOS4iee6pyBRb1Mg5rWB6YeP5YiG57qnPC9kaXY+CiAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuW8gOWQr+WQjuaLpeWgteaXtuS4peagvOaMiSDn
rqHnkIblkZggJmd0OyDpq5jnuqcgJmd0OyDmma7pgJog5LyY5YWI5Y+R5YyF77yb5YWz6Zet5YiZ
5LuF5L+d55WZ5Y2V55So5oi36ZmQ6YCfPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2ggb24iIHR5cGU9ImJ1dHRvbiIgaWQ9InNldC1xb3Mt
ZW5hYmxlZCIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9InRydWUiIGFyaWEtbGFiZWw9IuWQ
r+eUqOS4iee6pyBRb1Mg5rWB6YeP5YiG57qnIj48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PgoK
ICAgICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgICAgPGxhYmVsIGZvcj0ic2V0
LXFvcy1tYnBzIj7mnI3liqHlmajlh7rnq5nmgLvluKblrr3ln7rlh4bvvIhNYnBz77yMMTDigJMx
MDAwMO+8iTwvbGFiZWw+CiAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJzZXQt
cW9zLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIxMCIgbWF4PSIxMDAwMCIgc3RlcD0iMSIgdmFs
dWU9IjUwMCIgaW5wdXRtb2RlPSJudW1lcmljIiByZXF1aXJlZD4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0icHJlc2V0LXJvdyIgaWQ9InFvcy1wcmVzZXRzIj4KICAgICAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLXFvcy1tYnBzPSIyMDAiPjIw
ME08L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlw
ZT0iYnV0dG9uIiBkYXRhLXFvcy1tYnBzPSIzMDAiPjMwME08L2J1dHRvbj4KICAgICAgICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLXFvcy1tYnBz
PSI1MDAiPjUwME08L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQt
Y2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLXFvcy1tYnBzPSIxMDAwIj4xMDAwTTwvYnV0dG9uPgog
ICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYgY2xhc3M9
ImZpZWxkIj4KICAgICAgICAgICAgPGxhYmVsPua1gemHj+WIhumFjeadg+mHjeaMoeS9je+8iOmr
mOWzsOW5tuWPkeS/neW6leavlOS+i++8iTwvbGFiZWw+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9
InFvcy1wcm9mLWdyaWQiIGlkPSJxb3MtcHJvZmlsZXMiIHJvbGU9Imdyb3VwIiBhcmlhLWxhYmVs
PSLpgInmi6nmtYHph4/liIbphY3mjKHkvY0iPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
InFvcy1wcm9mLWJ0biBhY3RpdmUiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtcHJvZmlsZT0iYmFs
YW5jZWQiPjxzdHJvbmc+5Z2H6KGhPC9zdHJvbmc+PHNwYW4+NDUgLyAzNSAvIDIwJTwvc3Bhbj48
L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJxb3MtcHJvZi1idG4iIHR5cGU9
ImJ1dHRvbiIgZGF0YS1xb3MtcHJvZmlsZT0iYWRtaW5fZmlyc3QiPjxzdHJvbmc+566h55CG5ZGY
5LyY5YWIPC9zdHJvbmc+PHNwYW4+NjAgLyAyNSAvIDE1JTwvc3Bhbj48L2J1dHRvbj4KICAgICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJxb3MtcHJvZi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1x
b3MtcHJvZmlsZT0iZHVhbF9oaWdoIj48c3Ryb25nPumrmOS8mOWPjOS/nTwvc3Ryb25nPjxzcGFu
PjQwIC8gNDUgLyAxNSU8L3NwYW4+PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0icW9zLXByb2YtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9ImZhaXIiPjxz
dHJvbmc+5aSa5Lq65bmz5YiGPC9zdHJvbmc+PHNwYW4+MzQgLyAzMyAvIDMzJTwvc3Bhbj48L2J1
dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2
IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjhweCI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9InFv
cy1iYXIiIGFyaWEtbGFiZWw9IuS4iee6pyBRb1Mg5L+d5bqV5bim5a695p2D6YeNIj4KICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJxb3Mtc2VnIGFkbWluIiBpZD0icW9zLXNlZy1hZG1pbiIgc3R5
bGU9IndpZHRoOjQ1JSI+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icW9zLXNlZyB2
aXAiIGlkPSJxb3Mtc2VnLXZpcCIgc3R5bGU9IndpZHRoOjM1JSI+PC9kaXY+CiAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0icW9zLXNlZyBzdGQiIGlkPSJxb3Mtc2VnLXN0ZCIgc3R5bGU9IndpZHRo
OjIwJSI+PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJx
b3MtbGVnZW5kIj4KICAgICAgICAgICAgICA8c3Bhbj48aSBjbGFzcz0icW9zLWRvdCBhZG1pbiI+
PC9pPjxzcGFuIGlkPSJxb3MtbGJsLWFkbWluIj7nrqHnkIblkZggNDUlIChwcmlvIDApPC9zcGFu
Pjwvc3Bhbj4KICAgICAgICAgICAgICA8c3Bhbj48aSBjbGFzcz0icW9zLWRvdCB2aXAiPjwvaT48
c3BhbiBpZD0icW9zLWxibC12aXAiPumrmOe6pyAzNSUgKHByaW8gMSk8L3NwYW4+PC9zcGFuPgog
ICAgICAgICAgICAgIDxzcGFuPjxpIGNsYXNzPSJxb3MtZG90IHN0ZCI+PC9pPjxzcGFuIGlkPSJx
b3MtbGJsLXN0ZCI+5pmu6YCaIDIwJSAocHJpbyAyKTwvc3Bhbj48L3NwYW4+CiAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7mnKrljZXni6zpmZDpgJ/nmoTm
iYDmnInnlKjmiLfvvIjnrqHnkIblkZggLyDpq5jnuqcgLyDmma7pgJrvvInlnKjnqbrpl7Lml7bm
rrXlnYflj6/ml6DpmZDliLbot5Hmu6HmgLvluKblrr3vvJvmmZrpq5jls7Dlubblj5Hml7bmjIkg
566h55CG5ZGYICZndDsg6auY57qnICZndDsg5pmu6YCaIOS4peagvOS8mOWFiOWPkeWMhe+8m+WN
leeLrOiuvue9ruS6huS4quS6uue9kemAn+S4iumZkOeahOeUqOaIt+WFqOWkqeWAmeS4jei2hei/
h+ivpeS4iumZkOOAgjwvZGl2PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBjbGFz
cz0ic2V0dGluZ3MtZm9vdCI+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5
IiB0eXBlPSJzdWJtaXQiIGlkPSJxb3Mtc3VibWl0Ij7kv53lrZggUW9TIOiuvue9rjwvYnV0dG9u
PgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9mb3JtPgogICAgICA8L2Rpdj4KICAgIDwvc2Vj
dGlvbj4KICA8L2Rpdj4KCiAgPCEtLSBSaWdodCBTbGlkZS1vdmVyIE1hbmFnZSBEcmF3ZXIgLS0+
CiAgPGRpdiBjbGFzcz0iZHJhd2VyLW1hc2siIGlkPSJkcmF3ZXItbWFzayI+PC9kaXY+CiAgPGFz
aWRlIGNsYXNzPSJkcmF3ZXIiIGlkPSJkcmF3ZXIiIGFyaWEtbGFiZWw9IueuoeeQhueUqOaItyIg
YXJpYS1oaWRkZW49InRydWUiPgogICAgPGRpdiBjbGFzcz0iZHJhd2VyLWhlYWQiPgogICAgICA8
ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXpl
OjE3cHg7d29yZC1icmVhazpicmVhay1hbGwiIGlkPSJkLW5hbWUiPuKAlDwvc3Ryb25nPgogICAg
ICAgIDxkaXYgY2xhc3M9InYtc3ViIiBpZD0iZC1yb2xlIj7igJQ8L2Rpdj4KICAgICAgPC9kaXY+
CiAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC1jbG9zZSI+
5YWz6ZetPC9idXR0b24+CiAgICA8L2Rpdj4KCiAgICA8Zm9ybSBjbGFzcz0iZHJhd2VyLWZvcm0i
IGlkPSJkcmF3ZXItZm9ybSI+CiAgICAgIDxkaXYgY2xhc3M9ImFkbWluLW5vdGljZSIgaWQ9ImQt
YWRtaW4tbm90aWNlIiBzdHlsZT0iZGlzcGxheTpub25lIj4KICAgICAgICDwn5GRIOeuoeeQhuWR
mOS6q+acieacgOmrmOe9kee7nOS8mOWFiOe6p++8iHByaW8gMO+8ie+8jOS4jeWPl+e9kemAn+S4
iumZkOOAgUlQIOWIhumFjeOAgemFjemineS4juWIsOacn+mZkOWItuOAggogICAgICA8L2Rpdj4K
CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLW5vdGUiPuWk
h+azqO+8iOacgOWkmiA2NCDlrZfvvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5w
dXQiIGlkPSJkLW5vdGUiIG1heGxlbmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3l
j4vlsI/mnY4iPgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1x
dW90YS1maWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1xdW90YSI+5rWB6YeP6ZmQ6aKd77yI
R0LvvIwwIOihqOekuuS4jemZkOmHj++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNsYXNzPSJp
bnB1dCIgaWQ9ImQtcXVvdGEiIHR5cGU9Im51bWJlciIgbWluPSIwIiBzdGVwPSIwLjEiIGlucHV0
bW9kZT0iZGVjaW1hbCIgcmVxdWlyZWQ+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5L+u5pS5
6aKd5bqm5LiN5Lya5riF6Zmk5bey55So5rWB6YeP77yb6LCD6auY6aKd5bqm5ZCO5Zug6LaF6aKd
5YGc55So55qE55So5oi35bCG6Ieq5Yqo5oGi5aSN44CCPC9kaXY+CiAgICAgIDwvZGl2PgoKICAg
ICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtbW9kZSI+6K6i6ZiF
5qih5byP77yI5ZCM5LiA6ZO+5o6l77yM5Yi35paw6K6i6ZiF5Y2z55Sf5pWI77yJPC9sYWJlbD4K
ICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImQtbW9kZSI+CiAgICAgICAgICA8b3B0
aW9uIHZhbHVlPSJjYW1wdXMiPuagoeWbreWFjea1ge+8iOS8mOWFiCBJUHY2ICsgUVEv5b6u5L+h
5YiG5rWB77yJPC9vcHRpb24+CiAgICAgICAgICA8b3B0aW9uIHZhbHVlPSJub3JtYWwiPuW4uOin
hOWIhua1ge+8iOWFqOiKgueCuSArIOWbveWGheebtOi/ni/lm73lpJbku6PnkIbvvIk8L29wdGlv
bj4KICAgICAgICA8L3NlbGVjdD4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVs
ZCIgaWQ9ImQtcHJpb3JpdHktZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtcHJpb3JpdHki
Pua1gemHj+S8mOWFiOe6pzwvbGFiZWw+CiAgICAgICAgPHNlbGVjdCBjbGFzcz0iaW5wdXQiIGlk
PSJkLXByaW9yaXR5Ij4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9InN0YW5kYXJkIj7mma7pgJrn
lKjmiLfvvIjpl7Lml7bml6DpmZDliLbvvIzpq5jls7DmjInmnYPph43orqnot6/vvIk8L29wdGlv
bj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9InZpcCI+4pqhIOmrmOe6p+eUqOaIt++8iOmXsuaX
tuaXoOmZkOWItu+8jOmrmOWzsOS8mOWFiOS/nemanO+8iTwvb3B0aW9uPgogICAgICAgIDwvc2Vs
ZWN0PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1leHAtZmll
bGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtZXhwIj7liLDmnJ/ml6XmnJ/vvIjljJfkuqzml7bp
l7QgVVRDKzjvvIzlkKvlvZPlpKnvvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlucHV0
LXJvdyI+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IGRhdGUtdHJpZ2dlciIgaWQ9ImQt
ZXhwIiB0eXBlPSJ0ZXh0IiByZWFkb25seSBwbGFjZWhvbGRlcj0i5rC45LiN6L+H5pyf77yI54K5
5Ye76YCJ5oup5pel5pyf77yJIiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICA8YnV0dG9u
IGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZXhwLWNsZWFyIj7muIXpmaQ8L2J1
dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7nlZnnqbrooajn
pLrmsLjkuI3ov4fmnJ/vvJvlu7bplb/liLDmnJ/ml6XlkI7lm6DliLDmnJ/lgZznlKjnmoTnlKjm
iLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNz
PSJmaWVsZCIgaWQ9ImQtc3BlZWQtZmllbGQiPgogICAgICAgIDxsYWJlbD7nvZHpgJ/kuIrpmZDv
vIhNYnBz77yMMCDooajnpLrkuI3pmZDpgJ/vvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9
InNwZWVkLWdyaWQiPgogICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtc3ViIj4KICAgICAgICAg
ICAgPHNwYW4+5LiL6L295LiK6ZmQ77yITWJwc++8iTwvc3Bhbj4KICAgICAgICAgICAgPGlucHV0
IGNsYXNzPSJpbnB1dCIgaWQ9ImQtZG93bi1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgbWF4
PSIxMDAwMDAiIHN0ZXA9IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMiPgogICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAgICAgICAgICA8
c3Bhbj7kuIrkvKDkuIrpmZDvvIhNYnBz77yJPC9zcGFuPgogICAgICAgICAgICA8aW5wdXQgY2xh
c3M9ImlucHV0IiBpZD0iZC11cC1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgbWF4PSIxMDAw
MDAiIHN0ZXA9IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMiPgogICAgICAgICAgPC9k
aXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0icHJlc2V0LXJvdyIgZGF0YS1z
cGVlZC10YXJnZXQ9ImQiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIwIiBkYXRhLXVwPSIwIj7kuI3pmZDpgJ88L2J1dHRvbj4K
ICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEt
ZG93bj0iNTAiIGRhdGEtdXA9IjIwIj41ME0gLyAyME08L2J1dHRvbj4KICAgICAgICAgIDxidXR0
b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtZG93bj0iMTAwIiBkYXRh
LXVwPSI1MCI+MTAwTSAvIDUwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJl
c2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIyMDAiIGRhdGEtdXA9IjEwMCI+MjAw
TSAvIDEwME08L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0
eXBlPSJidXR0b24iIGRhdGEtZG93bj0iNTAwIiBkYXRhLXVwPSIyMDAiPjUwME0gLyAyMDBNPC9i
dXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVscCIgaWQ9ImQtc3Bl
ZWQtaGVscCI+SHlzdGVyaWEyIOacjeWKoeerr+WOn+eUn+ehrOmZkOmAn++8m1RVSUMg5LiL6L29
5pa55ZCR6YCa6L+HIExpbnV4IHRjIOmZkOmAn+OAgjwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAg
IDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1pcC1maWVsZCI+CiAgICAgICAgPGxhYmVsPuWIhumF
jSBJUO+8iOWkmumAie+8jOWFqOS4jemAiSA9IOS9v+eUqOWFqOmDqCBJUO+8iTwvbGFiZWw+CiAg
ICAgICAgPGRpdiBjbGFzcz0iaXAtcGljay1saXN0IiBpZD0iZC1pcC1saXN0Ij48L2Rpdj4KICAg
ICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7li77pgInlkI7ku4XlkJHor6XnlKjmiLfkuIvlj5HmiYDp
gIkgSVAg6IqC54K577yM5bm26Ieq5Yqo5bCG6aaW5LiqIElQdjQgLyBJUHY2IOe7keWumuS4uueL
rOeri+WHuuermeWcsOWdgOOAgjwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJkLXNhdmUiPuS/neWtmOi1hOaWmeS/
ruaUuTwvYnV0dG9uPgogICAgPC9mb3JtPgoKICAgIDxkaXYgY2xhc3M9ImRhbmdlci16b25lIiBp
ZD0iZC1kYW5nZXItem9uZSI+CiAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC13
ZWlnaHQ6NjAwO2NvbG9yOnZhcigtLXRleHQpIj7otKblj7fkuI7lh63or4Hmk43kvZw8L2Rpdj4K
ICAgICAgPGRpdiBjbGFzcz0iaGVscCIgc3R5bGU9Im1hcmdpbi10b3A6LTRweCI+6YeN572u5ZCO
5pen6K6i6ZiF6ZO+5o6l5LiO5pen6IqC54K55a+G56CB5ZCM5pe25L2c5bqf77yM5aSW5Lq65bCG
56uL5Yi75pat572R44CCPC9kaXY+CiAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBpZD0iZC1yZXNldC1idG4iPumHjee9ruiuoumYheS4juWvhueggTwvYnV0dG9uPgog
ICAgICA8ZGl2IGNsYXNzPSJkYW5nZXItcm93Ij4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4g
c20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtdG9nZ2xlLWJ0biI+5YGc55So6K+l55So5oi3PC9idXR0
b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIGRhbmdlciIgdHlwZT0iYnV0dG9uIiBp
ZD0iZC1kZWxldGUtYnRuIj7liKDpmaTor6XnlKjmiLc8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAg
ICA8L2Rpdj4KICA8L2FzaWRlPgoKICA8IS0tIENyZWF0ZSBVc2VyIERpYWxvZyAtLT4KICA8ZGlh
bG9nIGlkPSJjcmVhdGUtZGlhbG9nIj4KICAgIDxmb3JtIGNsYXNzPSJkaWFsb2ctYm9keSIgaWQ9
ImNyZWF0ZS1mb3JtIj4KICAgICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPuaWsOW7uueUqOaI
tzwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSI+5Yib5bu65oiQ5Yqf5ZCO5Lya6Ieq
5Yqo55Sf5oiQ54us56uL6K6i6ZiF5Zyw5Z2A44CBSHlzdGVyaWEyIOS4jiBUVUlDIOerr+WPo+OA
gjwvcD4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtdXNl
cm5hbWUiPueUqOaIt+WQjTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9
ImMtdXNlcm5hbWUiIG1heGxlbmd0aD0iMzIiIHBhdHRlcm49IltBLVphLXowLTlfXC1dezEsMzJ9
IiBhdXRvY29tcGxldGU9Im9mZiIgcGxhY2Vob2xkZXI9IuS+i+WmgiBhbGljZSIgcmVxdWlyZWQ+
CiAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X44CB
5LiL5YiS57q/5ZKM6L+e5a2X56ym77yIMeKAkzMyIOS9je+8ieOAgjwvZGl2PgogICAgICA8L2Rp
dj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtcXVvdGEi
Pua1gemHj+mZkOmine+8iEdC77yMMCDooajnpLrkuI3pmZDph4/vvIk8L2xhYmVsPgogICAgICAg
IDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLXF1b3RhIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIg
c3RlcD0iMC4xIiB2YWx1ZT0iMTAwIiBpbnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAg
ICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMt
bm90ZSI+5aSH5rOo77yI5Y+v6YCJ77yM5pyA5aSaIDY0IOWtl++8iTwvbGFiZWw+CiAgICAgICAg
PGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtbm90ZSIgbWF4bGVuZ3RoPSI2NCIgcGxhY2Vob2xk
ZXI9IuS+i+Wmgu+8muiIjeWPi+Wwj+adjiI+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNz
PSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1tb2RlIj7orqLpmIXmqKHlvI88L2xhYmVs
PgogICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0iYy1tb2RlIj4KICAgICAgICAgIDxv
cHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh5Zut5YWN5rWB77yI5LyY5YWIIElQdjYgKyBRUS/lvq7k
v6HliIbmtYHvvIk8L29wdGlvbj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9Im5vcm1hbCI+5bi4
6KeE5YiG5rWB77yI5YWo6IqC54K5ICsg5Zu95YaF55u06L+eL+WbveWkluS7o+eQhu+8iTwvb3B0
aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmll
bGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtcHJpb3JpdHkiPua1gemHj+S8mOWFiOe6pzwvbGFi
ZWw+CiAgICAgICAgPHNlbGVjdCBjbGFzcz0iaW5wdXQiIGlkPSJjLXByaW9yaXR5Ij4KICAgICAg
ICAgIDxvcHRpb24gdmFsdWU9InN0YW5kYXJkIj7mma7pgJrnlKjmiLfvvIjpl7Lml7bml6DpmZDl
iLbvvIzpq5jls7DmjInmnYPph43orqnot6/vvIk8L29wdGlvbj4KICAgICAgICAgIDxvcHRpb24g
dmFsdWU9InZpcCI+4pqhIOmrmOe6p+eUqOaIt++8iOmXsuaXtuaXoOmZkOWItu+8jOmrmOWzsOS8
mOWFiOS/nemanO+8iTwvb3B0aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rpdj4KICAg
ICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtZXhwIj7liLDmnJ/m
l6XmnJ/vvIjlj6/pgInvvIzljJfkuqzml7bpl7QgVVRDKzjvvIzlkKvlvZPlpKnvvIk8L2xhYmVs
PgogICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9
ImlucHV0IGRhdGUtdHJpZ2dlciIgaWQ9ImMtZXhwIiB0eXBlPSJ0ZXh0IiByZWFkb25seSBwbGFj
ZWhvbGRlcj0i5rC45LiN6L+H5pyf77yI54K55Ye76YCJ5oup5pel5pyf77yJIiBhdXRvY29tcGxl
dGU9Im9mZiI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIg
aWQ9ImMtZXhwLWNsZWFyIj7muIXpmaQ8L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAgICAgPC9k
aXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWw+572R6YCf5LiK6ZmQ
77yI5Y+v6YCJ77yMTWJwc++8jDAg6KGo56S65LiN6ZmQ6YCf77yJPC9sYWJlbD4KICAgICAgICA8
ZGl2IGNsYXNzPSJzcGVlZC1ncmlkIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1YiI+
CiAgICAgICAgICAgIDxzcGFuPuS4i+i9veS4iumZkO+8iE1icHPvvIk8L3NwYW4+CiAgICAgICAg
ICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLWRvd24tbWJwcyIgdHlwZT0ibnVtYmVyIiBt
aW49IjAiIG1heD0iMTAwMDAwIiBzdGVwPSIxIiB2YWx1ZT0iMCIgaW5wdXRtb2RlPSJudW1lcmlj
Ij4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtc3ViIj4KICAg
ICAgICAgICAgPHNwYW4+5LiK5Lyg5LiK6ZmQ77yITWJwc++8iTwvc3Bhbj4KICAgICAgICAgICAg
PGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtdXAtbWJwcyIgdHlwZT0ibnVtYmVyIiBtaW49IjAi
IG1heD0iMTAwMDAwIiBzdGVwPSIxIiB2YWx1ZT0iMCIgaW5wdXRtb2RlPSJudW1lcmljIj4KICAg
ICAgICAgIDwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9InByZXNldC1y
b3ciIGRhdGEtc3BlZWQtdGFyZ2V0PSJjIj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNl
dC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtZG93bj0iMCIgZGF0YS11cD0iMCI+5LiN6ZmQ6YCf
PC9idXR0b24+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0
dG9uIiBkYXRhLWRvd249IjUwIiBkYXRhLXVwPSIyMCI+NTBNIC8gMjBNPC9idXR0b24+CiAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249
IjEwMCIgZGF0YS11cD0iNTAiPjEwME0gLyA1ME08L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24g
Y2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtZG93bj0iMjAwIiBkYXRhLXVw
PSIxMDAiPjIwME0gLyAxMDBNPC9idXR0b24+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVz
ZXQtY2hpcCIgdHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjUwMCIgZGF0YS11cD0iMjAwIj41MDBN
IC8gMjAwTTwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBj
bGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbD7liIbphY0gSVDvvIjlj6/pgInvvIzlhajkuI3p
gIkgPSDkvb/nlKjlhajpg6ggSVDvvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlwLXBp
Y2stbGlzdCIgaWQ9ImMtaXAtbGlzdCI+PC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNs
YXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJi
dXR0b24iIGRhdGEtY2xvc2U9ImNyZWF0ZS1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAg
IDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJjLXN1Ym1pdCI+
5Yib5bu655So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9mb3JtPgogIDwvZGlhbG9n
PgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRp
YWxvZyBpZD0icmVzZXQtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAg
ICAgPGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPumHjee9ruiuoumYheS4juWvhueggTwvaDI+CiAg
ICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJlc2V0LWNvcHkiPjwvcD4KICAgICAgPGRp
diBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJyZXNldC1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAg
ICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LWNv
bmZpcm0iPuehruiupOmHjee9rjwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2PgogIDwv
ZGlhbG9nPgoKICA8IS0tIFJlc2V0IENyZWRlbnRpYWxzIFJlc3VsdCBEaWFsb2cgLS0+CiAgPGRp
YWxvZyBpZD0icmVzZXQtcmVzdWx0LWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9k
eSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDorqLpmIXlt7LnlJ/miJA8L2gy
PgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJyZXNldC1yZXN1bHQtY29weSI+5pen
6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB5bey56uL5Y2z5aSx5pWI77yM6K+35bCG5LiL5pa5
5paw6K6i6ZiF5Zyw5Z2A5Y+R57uZ55So5oi344CCPC9wPgogICAgICA8ZGl2IGNsYXNzPSJtb25v
LWJveCIgaWQ9InJlc2V0LXJlc3VsdC11cmwiPjwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJkaWFs
b2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRh
dGEtY2xvc2U9InJlc2V0LXJlc3VsdC1kaWFsb2ciPuWFs+mXrTwvYnV0dG9uPgogICAgICAgIDxi
dXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGlkPSJyZXNldC1yZXN1bHQt
Y29weS1idG4iPuWkjeWItuaWsOiuoumYhTwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2
PgogIDwvZGlhbG9nPgoKICA8IS0tIERlbGV0ZSBDb25maXJtYXRpb24gRGlhbG9nIC0tPgogIDxk
aWFsb2cgaWQ9ImRlbGV0ZS1kaWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgog
ICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5Yig6Zmk55So5oi3PC9oMj4KICAgICAgPHAg
Y2xhc3M9ImRpYWxvZy1jb3B5IiBpZD0iZGVsZXRlLWNvcHkiPjwvcD4KICAgICAgPGRpdiBjbGFz
cz0iZGlhbG9nLWFjdGlvbnMiPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biIgdHlwZT0iYnV0
dG9uIiBkYXRhLWNsb3NlPSJkZWxldGUtZGlhbG9nIj7lj5bmtog8L2J1dHRvbj4KICAgICAgICA8
YnV0dG9uIGNsYXNzPSJidG4gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkZWxldGUtY29uZmly
bSI+56Gu6K6k5Yig6ZmkPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFs
b2c+CgogIDwhLS0gSW1wb3J0IERpcmVjdCBSdWxlcyBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0i
aW1wb3J0LWRpYWxvZyIgc3R5bGU9IndpZHRoOm1pbig0ODBweCwgY2FsYygxMDAlIC0gMjhweCkp
Ij4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGRpdiBzdHlsZT0iZGlzcGxh
eTpmbGV4O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2FsaWduLWl0ZW1zOmNlbnRlcjtn
YXA6OHB4Ij4KICAgICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSIgaWQ9ImltcC10aXRsZSI+
5a+85YWl55u06L+e6KeE5YiZ77yI5pSv5oyB6Leo5YiG57uE77yJPC9oMj4KICAgICAgICA8YnV0
dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iaW1wb3J0LWRpYWxv
ZyI+5YWz6ZetPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNv
cHkiIGlkPSJpbXAtZGVzYyI+5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE77yM
6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb5YiG57uE5ZCN5Y+v5aGr5Lit5paH5oiW6Iux
5paHIElE77yM55yB55Wl5YiG57uE5pe26buY6K6k5b2S5YWl5b2T5YmN5YiG57uE44CCPC9wPgog
ICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjhweCI+CiAgICAgICAgPGRpdiBjbGFz
cz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5jc3bvvIjmjqjojZAgwrcg6Leo5YiG57uE
5YWo6YeP5qC85byP77yJPC9zdHJvbmc+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFp
biIgc3R5bGU9Im1hcmdpbi10b3A6M3B4Ij5ncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZDxicj7k
uK3mloforrrmloflupMsaHR0cHM6Ly93d3cuY25raS5uZXQs5Lit5Zu955+l572RLDE8YnI+Y3Vz
dG9tLGxpYi5uZXUuZWR1LmNuLOS4nOWMl+Wkp+WtpuWbvuS5pummhiwxPC9kaXY+CiAgICAgICAg
PC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi5q
c29u77yI5pys5o6n5Yi25Y+w44CM5a+85Ye6IEpTT07jgI3lhajph4/lpIfku73vvIk8L3N0cm9u
Zz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDoz
cHgiPuWMheWQqyA0IOS4quWIhue7hOeahOmihOiuvuW8gOWFs+eKtuaAgeS4juWFqOmDqOaWsOWi
nuinhOWIme+8jOWPr+ebtOaOpeS4gOmUruWbnuWvvDwvZGl2PgogICAgICAgIDwvZGl2PgogICAg
ICAgIDxkaXYgY2xhc3M9ImltcC1ib3giPgogICAgICAgICAgPHN0cm9uZz4ueWFtbCAvIC55bWzv
vIhDbGFzaCDop4TliJnmlofku7bvvIzlvZLlhaXlvZPliY3liIbnu4TvvIk8L3N0cm9uZz4KICAg
ICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgiPi0g
RE9NQUlOLVNVRkZJWCxjbmtpLm5ldDxicj4tIERPTUFJTixpZWVleHBsb3JlLmllZWUub3JnPC9k
aXY+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8bGFiZWwgc3R5bGU9ImRpc3Bs
YXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweDtmb250LXNpemU6MTJweDtjb2xvcjp2
YXIoLS10ZXh0KTtjdXJzb3I6cG9pbnRlcjtwYWRkaW5nOjhweCAxMHB4O2JvcmRlci1yYWRpdXM6
MTBweDtiYWNrZ3JvdW5kOnZhcigtLXN1cmZhY2UtMikiPgogICAgICAgIDxpbnB1dCB0eXBlPSJj
aGVja2JveCIgaWQ9ImltcC1vdmVyd3JpdGUiIHN0eWxlPSJ3aWR0aDoxNXB4O2hlaWdodDoxNXB4
O21hcmdpbjowO2FjY2VudC1jb2xvcjp2YXIoLS1hY2NlbnQpIj4KICAgICAgICA8c3Bhbj48c3Ry
b25nPuimhueblueOsOacieaWsOWinuinhOWIme+8iOaVtOacuui/mOWOn++8iTwvc3Ryb25nPjxz
cGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImRpc3BsYXk6YmxvY2s7Zm9udC1zaXplOjExcHgiPuS4
jeWLvumAieWImeWinumHj+WQiOW5tuW5tuabtOaWsOWQjOWfn+WQjeadoeebru+8m+WLvumAieWw
hua4heepuuWOn+acieaWsOWinuinhOWImeW5tuaMieaWh+S7tui/mOWOnzwvc3Bhbj48L3NwYW4+
CiAgICAgIDwvbGFiZWw+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIiBzdHlsZT0i
anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW4iPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0
biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iaW1wLWNzdi10cGwtYnRuIj7kuIvovb0gQ1NWIOaooead
vzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IHNtIiB0eXBlPSJi
dXR0b24iIGlkPSJpbXAtcGljay1maWxlLWJ0biI+6YCJ5oup5paH5Lu25a+85YWlPC9idXR0b24+
CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDxkaXYgY2xhc3M9InRvYXN0
IiBpZD0idG9hc3QiIGFyaWEtbGl2ZT0icG9saXRlIj48L2Rpdj4KCiAgPHNjcmlwdD4KICAgICgo
KSA9PiB7CiAgICAgICd1c2Ugc3RyaWN0JzsKCiAgICAgIGNvbnN0ICQgPSBzZWwgPT4gZG9jdW1l
bnQucXVlcnlTZWxlY3RvcihzZWwpOwogICAgICBjb25zdCAkJCA9IHNlbCA9PiBkb2N1bWVudC5x
dWVyeVNlbGVjdG9yQWxsKHNlbCk7CgogICAgICBjb25zdCBhZG1pblpvbmUgPSAkKCcjYWRtaW4t
em9uZScpOwogICAgICBjb25zdCBjYXJkc0JveCA9ICQoJyNjYXJkcy1ib3gnKTsKICAgICAgY29u
c3QgdGFibGVCb3ggPSAkKCcjdGFibGUtYm94Jyk7CiAgICAgIGNvbnN0IHRhYmxlQm9keSA9ICQo
JyN0YWJsZS1ib2R5Jyk7CiAgICAgIGNvbnN0IGRyYXdlck1hc2sgPSAkKCcjZHJhd2VyLW1hc2sn
KTsKICAgICAgY29uc3QgZHJhd2VyID0gJCgnI2RyYXdlcicpOwogICAgICBjb25zdCBjcmVhdGVE
aWFsb2cgPSAkKCcjY3JlYXRlLWRpYWxvZycpOwogICAgICBjb25zdCByZXNldERpYWxvZyA9ICQo
JyNyZXNldC1kaWFsb2cnKTsKICAgICAgY29uc3QgcmVzZXRSZXN1bHREaWFsb2cgPSAkKCcjcmVz
ZXQtcmVzdWx0LWRpYWxvZycpOwogICAgICBjb25zdCBkZWxldGVEaWFsb2cgPSAkKCcjZGVsZXRl
LWRpYWxvZycpOwogICAgICBjb25zdCBpbXBvcnREaWFsb2cgPSAkKCcjaW1wb3J0LWRpYWxvZycp
OwogICAgICBjb25zdCBydWxlc05hdiA9ICQoJyNydWxlcy1uYXYnKTsKICAgICAgY29uc3QgcnVs
ZXNEZXRhaWwgPSAkKCcjcnVsZXMtZGV0YWlsJyk7CgogICAgICBjb25zdCBRT1NfUFJPRklMRVMg
PSB7CiAgICAgICAgYmFsYW5jZWQ6IHsgbGFiZWw6ICflnYfooaEnLCBhZG1pbjogNDUsIHZpcDog
MzUsIHN0YW5kYXJkOiAyMCB9LAogICAgICAgIGFkbWluX2ZpcnN0OiB7IGxhYmVsOiAn566h55CG
5ZGY5LyY5YWIJywgYWRtaW46IDYwLCB2aXA6IDI1LCBzdGFuZGFyZDogMTUgfSwKICAgICAgICBk
dWFsX2hpZ2g6IHsgbGFiZWw6ICfpq5jkvJjlj4zkv50nLCBhZG1pbjogNDAsIHZpcDogNDUsIHN0
YW5kYXJkOiAxNSB9LAogICAgICAgIGZhaXI6IHsgbGFiZWw6ICflpJrkurrlubPliIYnLCBhZG1p
bjogMzQsIHZpcDogMzMsIHN0YW5kYXJkOiAzMyB9CiAgICAgIH07CgogICAgICBjb25zdCBzdGF0
ZSA9IHsKICAgICAgICB1c2VyczogW10sCiAgICAgICAgYXZhaWxhYmxlSXBzOiBbXSwKICAgICAg
ICB0Y1N1cHBvcnRlZDogZmFsc2UsCiAgICAgICAgdG9kYXlDbjogJycsCiAgICAgICAgYWN0aXZl
VGFiOiAnbWFpbicsCiAgICAgICAgdmlld01vZGU6ICdjYXJkJywKICAgICAgICBwcmlvcml0eUZp
bHRlcjogJ2FsbCcsCiAgICAgICAgZHJhd2VyVXNlcjogbnVsbCwKICAgICAgICByZXNldFJlc3Vs
dFVybDogJycsCiAgICAgICAgYnVzeTogZmFsc2UsCiAgICAgICAgbG9hZGluZzogZmFsc2UsCiAg
ICAgICAgc3lzTG9hZGluZzogZmFsc2UsCiAgICAgICAgc2lnbmF0dXJlOiAnJywKICAgICAgICB1
c2Vyc0RpcmVjdFNpZzogJycsCiAgICAgICAgc2V0dGluZ3NIeWRyYXRlZDogZmFsc2UsCiAgICAg
ICAgc2V0dGluZ3NEaXJ0eTogZmFsc2UsCiAgICAgICAgYXV0b0Rpc2FibGU6IGZhbHNlLAogICAg
ICAgIHFvc0VuYWJsZWQ6IHRydWUsCiAgICAgICAgcW9zVG90YWxNYnBzOiA1MDAsCiAgICAgICAg
cW9zUHJvZmlsZTogJ2JhbGFuY2VkJywKICAgICAgICBxb3NXZWlnaHRzOiB7IGFkbWluOiA0NSwg
dmlwOiAzNSwgc3RhbmRhcmQ6IDIwIH0sCiAgICAgICAgcW9zRGlydHk6IGZhbHNlLAogICAgICAg
IG5pZ2h0RnJlZUVuYWJsZWQ6IGZhbHNlLAogICAgICAgIG5pZ2h0RnJlZVN0YXJ0OiAnMDA6MDAn
LAogICAgICAgIG5pZ2h0RnJlZUVuZDogJzA1OjAwJywKICAgICAgICBuaWdodEZyZWVFZmZlY3Rp
dmVTdGFydDogJzAwOjAxJywKICAgICAgICBuaWdodEZyZWVFZmZlY3RpdmVFbmQ6ICcwNDo1Nycs
CiAgICAgICAgbmlnaHRGcmVlQWN0aXZlTm93OiBmYWxzZSwKICAgICAgICBuaWdodEZyZWVEaXJ0
eTogZmFsc2UsCiAgICAgICAgd2F2ZTogQXJyYXkoNjApLmZpbGwoMCksCiAgICAgICAgaGlzdFVz
ZXI6ICcnLAogICAgICAgIGhpc3RVc2VyU2lnOiAnJywKICAgICAgICBoaXN0TG9hZGluZzogZmFs
c2UsCiAgICAgICAgaGlzdFNlcmllczogW10sCiAgICAgICAgZHJMb2FkZWQ6IGZhbHNlLAogICAg
ICAgIGRyTG9hZGluZzogZmFsc2UsCiAgICAgICAgZHJTYXZpbmc6IGZhbHNlLAogICAgICAgIGRy
Q2hlY2tpbmc6IGZhbHNlLAogICAgICAgIGRyQ2hlY2tzOiB7fSwKICAgICAgICBkckFjdGl2ZUNh
dDogJ2NuX3BhcGVycycsCiAgICAgICAgZHJEYXRhOiB7CiAgICAgICAgICBwcmVzZXRzOiB7fSwK
ICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBbJ2N1c3RvbSddLAogICAgICAgICAgZGlzYWJsZWRf
ZG9tYWluczogW10sCiAgICAgICAgICBjdXN0b21fZW50cmllczogW10sCiAgICAgICAgICBhbGxf
Z3JvdXBzOiBbJ2NuX3BhcGVycycsICdlbl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0
b20nXQogICAgICAgIH0KICAgICAgfTsKCiAgICAgIGxldCB0b2FzdFRpbWVyID0gbnVsbDsKCiAg
ICAgIC8qIFRoZW1lIHBlcnNpc3RlbmNlICovCiAgICAgIGZ1bmN0aW9uIGFwcGx5VGhlbWUodGhl
bWUpIHsKICAgICAgICBjb25zdCBpc0RhcmsgPSB0aGVtZSA9PT0gJ2RhcmsnOwogICAgICAgIGlm
IChpc0RhcmspIGRvY3VtZW50LmRvY3VtZW50RWxlbWVudC5zZXRBdHRyaWJ1dGUoJ2RhdGEtdGhl
bWUnLCAnZGFyaycpOwogICAgICAgIGVsc2UgZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LnJlbW92
ZUF0dHJpYnV0ZSgnZGF0YS10aGVtZScpOwogICAgICAgICQoJyN0aGVtZS1idG4nKS50ZXh0Q29u
dGVudCA9IGlzRGFyayA/ICfmtYXoibInIDogJ+a3seiJsic7CiAgICAgICAgdHJ5IHsgbG9jYWxT
dG9yYWdlLnNldEl0ZW0oJ3NiX2FkbWluX3RoZW1lJywgaXNEYXJrID8gJ2RhcmsnIDogJ2xpZ2h0
Jyk7IH0gY2F0Y2ggKF8pIHt9CiAgICAgIH0KICAgICAgdHJ5IHsKICAgICAgICBhcHBseVRoZW1l
KGxvY2FsU3RvcmFnZS5nZXRJdGVtKCdzYl9hZG1pbl90aGVtZScpID09PSAnZGFyaycgPyAnZGFy
aycgOiAnbGlnaHQnKTsKICAgICAgfSBjYXRjaCAoXykgewogICAgICAgIGFwcGx5VGhlbWUoJ2xp
Z2h0Jyk7CiAgICAgIH0KICAgICAgJCgnI3RoZW1lLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGlzRGFyayA9IGRvY3VtZW50LmRvY3VtZW50RWxl
bWVudC5nZXRBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUnKSA9PT0gJ2RhcmsnOwogICAgICAgIGFwcGx5
VGhlbWUoaXNEYXJrID8gJ2xpZ2h0JyA6ICdkYXJrJyk7CiAgICAgIH0pOwogICAgICAkKCcjbG9n
b3V0LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAg
IHRyeSB7CiAgICAgICAgICBhd2FpdCByZXF1ZXN0KCcvbG9nb3V0JywgeyBtZXRob2Q6ICdQT1NU
JywgYm9keTogJ3t9JyB9KTsKICAgICAgICAgIHRvYXN0KCflt7LpgIDlh7rlvZPliY3mtY/op4jl
majkvJror50nKTsKICAgICAgICAgIHNldFRpbWVvdXQoKCkgPT4gbG9jYXRpb24ucmVsb2FkKCks
IDQwMCk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICB0b2FzdChlcnIubWVzc2Fn
ZSwgdHJ1ZSk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIC8qIFRhYiBuYXZpZ2F0aW9uICov
CiAgICAgIGZ1bmN0aW9uIHN3aXRjaFRhYih0YWJJZCkgewogICAgICAgIHN0YXRlLmFjdGl2ZVRh
YiA9IHRhYklkOwogICAgICAgICQkKCcucGlsbC10YWInKS5mb3JFYWNoKGJ0biA9PiBidG4uY2xh
c3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYnRuLmRhdGFzZXQudGFiID09PSB0YWJJZCkpOwogICAg
ICAgICQkKCcudmlldycpLmZvckVhY2godmlldyA9PiB2aWV3LmNsYXNzTGlzdC50b2dnbGUoJ2Fj
dGl2ZScsIHZpZXcuaWQgPT09IGB0YWItJHt0YWJJZH1gKSk7CiAgICAgICAgaWYgKHRhYklkID09
PSAncnVsZXMnKSB7CiAgICAgICAgICBpZiAoIXN0YXRlLmRyTG9hZGVkKSBsb2FkRGlyZWN0UnVs
ZXMoKTsKICAgICAgICAgIGVsc2UgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAg
IH0KICAgICAgJCQoJy5waWxsLXRhYicpLmZvckVhY2goYnRuID0+IGJ0bi5hZGRFdmVudExpc3Rl
bmVyKCdjbGljaycsICgpID0+IHN3aXRjaFRhYihidG4uZGF0YXNldC50YWIpKSk7CiAgICAgICQo
JyNnb3RvLXNldHRpbmdzLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc3dp
dGNoVGFiKCdzZXR0aW5ncycpKTsKCiAgICAgIC8qIEhlbHBlcnMgKi8KICAgICAgY29uc3QgZXNj
YXBlSHRtbCA9IHZhbCA9PiBTdHJpbmcodmFsID8/ICcnKS5yZXBsYWNlKC9bJjw+IiddL2csIGNo
ID0+ICgKICAgICAgICB7ICcmJzogJyZhbXA7JywgJzwnOiAnJmx0OycsICc+JzogJyZndDsnLCAn
Iic6ICcmcXVvdDsnLCAiJyI6ICcmIzM5OycgfVtjaF0KICAgICAgKSk7CgogICAgICBmdW5jdGlv
biBmb3JtYXRCeXRlcyh2YWwpIHsKICAgICAgICBjb25zdCBieXRlcyA9IE51bWJlcih2YWwgfHwg
MCk7CiAgICAgICAgY29uc3QgdW5pdHMgPSBbJ0InLCAnS0InLCAnTUInLCAnR0InLCAnVEInXTsK
ICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShieXRlcykgfHwgYnl0ZXMgPD0gMCkgcmV0dXJu
ICcwIEInOwogICAgICAgIGNvbnN0IGlkeCA9IE1hdGgubWluKE1hdGguZmxvb3IoTWF0aC5sb2co
Ynl0ZXMpIC8gTWF0aC5sb2coMTAyNCkpLCB1bml0cy5sZW5ndGggLSAxKTsKICAgICAgICByZXR1
cm4gYCR7KGJ5dGVzIC8gKDEwMjQgKiogaWR4KSkudG9GaXhlZChpZHggPCAzID8gMSA6IDIpfSAk
e3VuaXRzW2lkeF19YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZm9ybWF0U3BlZWQodmFsKSB7
CiAgICAgICAgaWYgKHZhbCA9PT0gbnVsbCB8fCB2YWwgPT09IHVuZGVmaW5lZCkgcmV0dXJuICfi
gJQnOwogICAgICAgIGNvbnN0IGJwcyA9IE51bWJlcih2YWwpOwogICAgICAgIGlmICghTnVtYmVy
LmlzRmluaXRlKGJwcykgfHwgYnBzIDwgMCkgcmV0dXJuICfigJQnOwogICAgICAgIGlmIChicHMg
PCAxMDI0KSByZXR1cm4gYCR7TWF0aC5yb3VuZChicHMpfSBCL3NgOwogICAgICAgIHJldHVybiBg
JHtmb3JtYXRCeXRlcyhicHMpfS9zYDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0VG9kYXlD
bigpIHsKICAgICAgICBpZiAoc3RhdGUudG9kYXlDbiAmJiAvXlxkezR9LVxkezJ9LVxkezJ9JC8u
dGVzdChzdGF0ZS50b2RheUNuKSkgcmV0dXJuIHN0YXRlLnRvZGF5Q247CiAgICAgICAgcmV0dXJu
IG5ldyBEYXRlKERhdGUubm93KCkgKyA4ICogMzYwMCAqIDEwMDApLnRvSVNPU3RyaW5nKCkuc2xp
Y2UoMCwgMTApOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwYXJzZVltZFV0YyhzdHIpIHsKICAg
ICAgICBjb25zdCBtID0gL14oXGR7NH0pLShcZHsyfSktKFxkezJ9KSQvLmV4ZWMoc3RyIHx8ICcn
KTsKICAgICAgICBpZiAoIW0pIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBEYXRlLlVUQyhO
dW1iZXIobVsxXSksIE51bWJlcihtWzJdKSAtIDEsIE51bWJlcihtWzNdKSk7CiAgICAgIH0KCiAg
ICAgIGZ1bmN0aW9uIGV4cGlyeUJhZGdlSHRtbCh1c2VyKSB7CiAgICAgICAgaWYgKHVzZXIuaXNf
YWRtaW4gfHwgIXVzZXIuZXhwaXJlc19hdCkgcmV0dXJuICcnOwogICAgICAgIGNvbnN0IGV4cE1z
ID0gcGFyc2VZbWRVdGModXNlci5leHBpcmVzX2F0KTsKICAgICAgICBjb25zdCB0b2RheU1zID0g
cGFyc2VZbWRVdGMoZ2V0VG9kYXlDbigpKTsKICAgICAgICBpZiAoZXhwTXMgPT09IG51bGwgfHwg
dG9kYXlNcyA9PT0gbnVsbCkgewogICAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ui
PuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgICB9
CiAgICAgICAgY29uc3QgZGF5cyA9IE1hdGgucm91bmQoKGV4cE1zIC0gdG9kYXlNcykgLyA4NjQw
MDAwMCk7CiAgICAgICAgaWYgKGRheXMgPCAwKSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBk
YW5nZXIiPuW3sui/h+acnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsK
ICAgICAgICBpZiAoZGF5cyA9PT0gMCkgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ugd2FybiI+
5LuK5pel5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAg
ICAgIGlmIChkYXlzIDw9IDcpIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIHdhcm4iPiR7ZXNj
YXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfSDCtyDliakke2RheXN95aSpPC9zcGFuPmA7CiAgICAg
ICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5l
eHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc3RhdHVzQmFkZ2VI
dG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5lbmFibGVkKSByZXR1cm4gJzxzcGFuIGNsYXNz
PSJiYWRnZSBnb29kIj7lkK/nlKjkuK08L3NwYW4+JzsKICAgICAgICBjb25zdCByZWFzb25NYXAg
PSB7IG1hbnVhbDogJ+aJi+WKqOWBnOeUqCcsIHF1b3RhOiAn6LaF6aKd5YGc55SoJywgZXhwaXJl
ZDogJ+WIsOacn+WBnOeUqCcgfTsKICAgICAgICBjb25zdCBsYWJlbCA9IHJlYXNvbk1hcFt1c2Vy
LmRpc2FibGVkX3JlYXNvbl0gfHwgJ+W3suWBnOeUqCc7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBj
bGFzcz0iYmFkZ2UgZGFuZ2VyIj4ke2xhYmVsfTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5j
dGlvbiBtb2RlQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5zdWJfbW9kZSA9PT0g
J25vcm1hbCcpIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIG1vZGUtbm9ybWFsIj7luLjop4Tl
iIbmtYE8L3NwYW4+JzsKICAgICAgICByZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBtb2RlLWNh
bXB1cyI+5qCh5Zut5YWN5rWBPC9zcGFuPic7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHByaW9y
aXR5QmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5wcmlvcml0eSA9PT0gJ3ZpcCcp
IHsKICAgICAgICAgIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIHByaW8tdmlwIiB0aXRsZT0i
6auY57qn5LyY5YWI57qn77yIcHJpbyAx77yJIj7imqE8L3NwYW4+JzsKICAgICAgICB9CiAgICAg
ICAgcmV0dXJuICcnOwogICAgICB9CgogICAgICBmdW5jdGlvbiBzcGVlZEJhZGdlSHRtbCh1c2Vy
KSB7CiAgICAgICAgY29uc3QgZG93biA9IE51bWJlcih1c2VyLmRvd25fbWJwcyB8fCAwKTsKICAg
ICAgICBjb25zdCB1cCA9IE51bWJlcih1c2VyLnVwX21icHMgfHwgMCk7CiAgICAgICAgaWYgKGRv
d24gPD0gMCAmJiB1cCA8PSAwKSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgcGFydHMgPSBbXTsK
ICAgICAgICBpZiAoZG93biA+IDApIHBhcnRzLnB1c2goYOKGkyR7ZG93bn1NYCk7CiAgICAgICAg
aWYgKHVwID4gMCkgcGFydHMucHVzaChg4oaRJHt1cH1NYCk7CiAgICAgICAgcmV0dXJuIGA8c3Bh
biBjbGFzcz0iYmFkZ2Ugd2FybiIgdGl0bGU9Iue9kemAn+S4iumZkO+8iE1icHPvvIkiPiR7cGFy
dHMuam9pbignICcpfTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBpcEJhZGdlSHRt
bCh1c2VyKSB7CiAgICAgICAgY29uc3QgaXBzID0gQXJyYXkuaXNBcnJheSh1c2VyLmFzc2lnbmVk
X2lwcykgPyB1c2VyLmFzc2lnbmVkX2lwcyA6IFtdOwogICAgICAgIGlmICghaXBzLmxlbmd0aCkg
cmV0dXJuICcnOwogICAgICAgIGNvbnN0IHRpdGxlID0gZXNjYXBlSHRtbChg5bey57uR5a6aIElQ
77yaJHtpcHMuam9pbignLCAnKX1gKTsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRn
ZSBhY2NlbnQiIHRpdGxlPSIke3RpdGxlfSI+SVDliIbphY3DlyR7aXBzLmxlbmd0aH08L3NwYW4+
YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVySXBQaWNrZXIoY29udGFpbmVyLCBzZWxl
Y3RlZElwcykgewogICAgICAgIGlmICghY29udGFpbmVyKSByZXR1cm47CiAgICAgICAgY29uc3Qg
c2VsZWN0ZWRTZXQgPSBuZXcgU2V0KEFycmF5LmlzQXJyYXkoc2VsZWN0ZWRJcHMpID8gc2VsZWN0
ZWRJcHMgOiBbXSk7CiAgICAgICAgY29uc3QgbGlzdCA9IFtdOwogICAgICAgIGNvbnN0IHNlZW4g
PSBuZXcgU2V0KCk7CiAgICAgICAgKHN0YXRlLmF2YWlsYWJsZUlwcyB8fCBbXSkuZm9yRWFjaChp
dGVtID0+IHsKICAgICAgICAgIGlmIChpdGVtICYmIGl0ZW0uaXAgJiYgIXNlZW4uaGFzKGl0ZW0u
aXApKSB7CiAgICAgICAgICAgIHNlZW4uYWRkKGl0ZW0uaXApOwogICAgICAgICAgICBsaXN0LnB1
c2goeyBpcDogaXRlbS5pcCwgZmFtaWx5OiBpdGVtLmZhbWlseSA9PT0gJ2lwdjYnID8gJ2lwdjYn
IDogJ2lwdjQnIH0pOwogICAgICAgICAgfQogICAgICAgIH0pOwogICAgICAgIHNlbGVjdGVkU2V0
LmZvckVhY2goaXAgPT4gewogICAgICAgICAgaWYgKCFzZWVuLmhhcyhpcCkpIHsKICAgICAgICAg
ICAgc2Vlbi5hZGQoaXApOwogICAgICAgICAgICBsaXN0LnB1c2goeyBpcCwgZmFtaWx5OiBpcC5p
bmNsdWRlcygnOicpID8gJ2lwdjYnIDogJ2lwdjQnIH0pOwogICAgICAgICAgfQogICAgICAgIH0p
OwogICAgICAgIGlmICghbGlzdC5sZW5ndGgpIHsKICAgICAgICAgIGNvbnRhaW5lci5pbm5lckhU
TUwgPSAnPGRpdiBjbGFzcz0iaXAtZW1wdHkiPuacquajgOa1i+WIsOWPr+eUqOWFrOe9kSBJUO+8
jOWwhuS9v+eUqOm7mOiupOWFqOmDqOiKgueCuTwvZGl2Pic7CiAgICAgICAgICByZXR1cm47CiAg
ICAgICAgfQogICAgICAgIGNvbnRhaW5lci5pbm5lckhUTUwgPSBsaXN0Lm1hcChpdGVtID0+IHsK
ICAgICAgICAgIGNvbnN0IGNoZWNrZWQgPSBzZWxlY3RlZFNldC5oYXMoaXRlbS5pcCkgPyAnIGNo
ZWNrZWQnIDogJyc7CiAgICAgICAgICBjb25zdCBmYW1DbGFzcyA9IGl0ZW0uZmFtaWx5ID09PSAn
aXB2NicgPyAnaXAtZmFtIHY2JyA6ICdpcC1mYW0nOwogICAgICAgICAgY29uc3QgZmFtTGFiZWwg
PSBpdGVtLmZhbWlseSA9PT0gJ2lwdjYnID8gJ0lQdjYnIDogJ0lQdjQnOwogICAgICAgICAgcmV0
dXJuIGA8bGFiZWwgY2xhc3M9ImlwLXBpY2staXRlbSI+PGlucHV0IHR5cGU9ImNoZWNrYm94IiB2
YWx1ZT0iJHtlc2NhcGVIdG1sKGl0ZW0uaXApfSIke2NoZWNrZWR9PjxzcGFuIGNsYXNzPSIke2Zh
bUNsYXNzfSI+JHtmYW1MYWJlbH08L3NwYW4+PHNwYW4gY2xhc3M9ImlwLWFkZHIiPiR7ZXNjYXBl
SHRtbChpdGVtLmlwKX08L3NwYW4+PC9sYWJlbD5gOwogICAgICAgIH0pLmpvaW4oJycpOwogICAg
ICB9CgogICAgICBmdW5jdGlvbiByZWFkSXBQaWNrZXIoY29udGFpbmVyKSB7CiAgICAgICAgaWYg
KCFjb250YWluZXIpIHJldHVybiBbXTsKICAgICAgICByZXR1cm4gQXJyYXkuZnJvbShjb250YWlu
ZXIucXVlcnlTZWxlY3RvckFsbCgnaW5wdXRbdHlwZT0iY2hlY2tib3giXTpjaGVja2VkJykpLm1h
cChlbCA9PiBlbC52YWx1ZSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBvcnRzVGV4dCh1c2Vy
KSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBbYEh5MiAke3VzZXIuaHlzdGVyaWEyX3BvcnR9YF07
CiAgICAgICAgaWYgKHVzZXIudHVpY19wb3J0KSBwYXJ0cy5wdXNoKGBUVUlDICR7dXNlci50dWlj
X3BvcnR9YCk7CiAgICAgICAgcmV0dXJuIHBhcnRzLmpvaW4oJyDCtyAnKTsKICAgICAgfQoKICAg
ICAgZnVuY3Rpb24gcXVvdGFQYXJ0cyh1c2VyKSB7CiAgICAgICAgY29uc3QgdG90YWwgPSBOdW1i
ZXIodXNlci5kaXNwbGF5X3RvdGFsX2J5dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHVzZWQgPSBO
dW1iZXIodXNlci5kaXNwbGF5X3VzZWRfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3QgcGN0ID0g
dG90YWwgPiAwID8gTWF0aC5taW4oMTAwLCAodXNlZCAvIHRvdGFsKSAqIDEwMCkgOiAwOwogICAg
ICAgIGNvbnN0IGxldmVsID0gcGN0ID49IDEwMCA/ICdkYW5nZXInIDogcGN0ID49IDgwID8gJ3dh
cm4nIDogJyc7CiAgICAgICAgcmV0dXJuIHsgdG90YWwsIHVzZWQsIHBjdCwgbGV2ZWwgfTsKICAg
ICAgfQoKICAgICAgZnVuY3Rpb24gdG9hc3QobXNnLCBpc0Vycm9yID0gZmFsc2UpIHsKICAgICAg
ICBjb25zdCBlbCA9ICQoJyN0b2FzdCcpOwogICAgICAgIGVsLnRleHRDb250ZW50ID0gbXNnOwog
ICAgICAgIGVsLmNsYXNzTmFtZSA9IGB0b2FzdCBzaG93JHtpc0Vycm9yID8gJyBlcnJvcicgOiAn
J31gOwogICAgICAgIGNsZWFyVGltZW91dCh0b2FzdFRpbWVyKTsKICAgICAgICB0b2FzdFRpbWVy
ID0gc2V0VGltZW91dCgoKSA9PiB7IGVsLmNsYXNzTmFtZSA9ICd0b2FzdCc7IH0sIDI4MDApOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiBzZXRFcnJvcihtc2cgPSAnJykgewogICAgICAgIGNvbnN0
IHBhbmVsID0gJCgnI2Vycm9yLXBhbmVsJyk7CiAgICAgICAgY29uc3QgZG90ID0gJCgnI2Nvbm4t
ZG90Jyk7CiAgICAgICAgcGFuZWwudGV4dENvbnRlbnQgPSBtc2c7CiAgICAgICAgcGFuZWwuc3R5
bGUuZGlzcGxheSA9IG1zZyA/ICdibG9jaycgOiAnbm9uZSc7CiAgICAgICAgZG90LmNsYXNzTGlz
dC50b2dnbGUoJ2Vycm9yJywgQm9vbGVhbihtc2cpKTsKICAgICAgfQoKICAgICAgYXN5bmMgZnVu
Y3Rpb24gY29weVRleHQodGV4dCwgc3VjY2Vzc01zZykgewogICAgICAgIHRyeSB7CiAgICAgICAg
ICBpZiAobmF2aWdhdG9yLmNsaXBib2FyZCAmJiBuYXZpZ2F0b3IuY2xpcGJvYXJkLndyaXRlVGV4
dCkgewogICAgICAgICAgICBhd2FpdCBuYXZpZ2F0b3IuY2xpcGJvYXJkLndyaXRlVGV4dCh0ZXh0
KTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHRocm93IG5ldyBFcnJvcignZmFsbGJh
Y2snKTsKICAgICAgICAgIH0KICAgICAgICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNz
TXNnKTsKICAgICAgICAgIHJldHVybiB0cnVlOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAg
ICAgIHRyeSB7CiAgICAgICAgICAgIGNvbnN0IGFyZWEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50
KCd0ZXh0YXJlYScpOwogICAgICAgICAgICBhcmVhLnZhbHVlID0gdGV4dDsKICAgICAgICAgICAg
YXJlYS5zdHlsZS5wb3NpdGlvbiA9ICdmaXhlZCc7CiAgICAgICAgICAgIGFyZWEuc3R5bGUub3Bh
Y2l0eSA9ICcwJzsKICAgICAgICAgICAgZG9jdW1lbnQuYm9keS5hcHBlbmRDaGlsZChhcmVhKTsK
ICAgICAgICAgICAgYXJlYS5zZWxlY3QoKTsKICAgICAgICAgICAgZG9jdW1lbnQuZXhlY0NvbW1h
bmQoJ2NvcHknKTsKICAgICAgICAgICAgYXJlYS5yZW1vdmUoKTsKICAgICAgICAgICAgaWYgKHN1
Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAg
ICAgICAgIH0gY2F0Y2ggKF9fKSB7CiAgICAgICAgICAgIHRvYXN0KCflpI3liLblpLHotKXvvIzo
r7fmiYvliqjlpI3liLYnLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJuIGZhbHNlOwogICAgICAg
ICAgfQogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gcmVxdWVzdChwYXRo
LCBvcHRpb25zID0ge30pIHsKICAgICAgICBjb25zdCBoZWFkZXJzID0geyBBY2NlcHQ6ICdhcHBs
aWNhdGlvbi9qc29uJywgLi4uKG9wdGlvbnMuaGVhZGVycyB8fCB7fSkgfTsKICAgICAgICBpZiAo
b3B0aW9ucy5tZXRob2QgJiYgb3B0aW9ucy5tZXRob2QgIT09ICdHRVQnKSB7CiAgICAgICAgICBo
ZWFkZXJzWydYLVNCLUFkbWluJ10gPSAnMSc7CiAgICAgICAgICBoZWFkZXJzWydDb250ZW50LVR5
cGUnXSA9ICdhcHBsaWNhdGlvbi9qc29uJzsKICAgICAgICB9CiAgICAgICAgY29uc3QgcmVzcCA9
IGF3YWl0IGZldGNoKGAvYWRtaW4vYXBpJHtwYXRofWAsIHsKICAgICAgICAgIGNhY2hlOiAnbm8t
c3RvcmUnLAogICAgICAgICAgY3JlZGVudGlhbHM6ICdzYW1lLW9yaWdpbicsCiAgICAgICAgICAu
Li5vcHRpb25zLAogICAgICAgICAgaGVhZGVycwogICAgICAgIH0pOwogICAgICAgIGxldCBkYXRh
ID0ge307CiAgICAgICAgdHJ5IHsgZGF0YSA9IGF3YWl0IHJlc3AuanNvbigpOyB9IGNhdGNoIChf
KSB7fQogICAgICAgIGlmICghcmVzcC5vaykgdGhyb3cgbmV3IEVycm9yKGRhdGEuZXJyb3IgfHwg
YOivt+axguWksei0pe+8iCR7cmVzcC5zdGF0dXN977yJYCk7CiAgICAgICAgcmV0dXJuIGRhdGE7
CiAgICAgIH0KCiAgICAgIC8qIFJlbmRlciA2MC1zZWNvbmQgV2F2ZWZvcm0gU1ZHICovCiAgICAg
IGZ1bmN0aW9uIGRyYXdXYXZlKCkgewogICAgICAgIGNvbnN0IHN2ZyA9ICQoJyNtaW5pLXdhdmUn
KTsKICAgICAgICBjb25zdCB3ID0gNDgwLCBoID0gNTgsIHBhZFRvcCA9IDYsIHBhZEJvdCA9IDQ7
CiAgICAgICAgY29uc3QgcGVhayA9IE1hdGgubWF4KDEwMjQsIC4uLnN0YXRlLndhdmUpOwogICAg
ICAgIGNvbnN0IHB0cyA9IHN0YXRlLndhdmUubWFwKCh2LCBpKSA9PiB7CiAgICAgICAgICBjb25z
dCB4ID0gKGkgKiB3IC8gKHN0YXRlLndhdmUubGVuZ3RoIC0gMSkpLnRvRml4ZWQoMSk7CiAgICAg
ICAgICBjb25zdCB5ID0gKGggLSBwYWRCb3QgLSAoTWF0aC5tYXgoMCwgdikgLyBwZWFrKSAqICho
IC0gcGFkVG9wIC0gcGFkQm90KSkudG9GaXhlZCgxKTsKICAgICAgICAgIHJldHVybiBbeCwgeV07
CiAgICAgICAgfSk7CiAgICAgICAgY29uc3QgZCA9IHB0cy5tYXAoKHAsIGkpID0+IGAke2kgPyAn
TCcgOiAnTSd9JHtwWzBdfSwke3BbMV19YCkuam9pbignICcpOwogICAgICAgIGNvbnN0IGFyZWEg
PSBgJHtkfSBMJHt3fSwke2h9IEwwLCR7aH0gWmA7CiAgICAgICAgc3ZnLmlubmVySFRNTCA9IGA8
cGF0aCBkPSIke2FyZWF9IiBmaWxsPSJ2YXIoLS1hY2NlbnQpIiBvcGFjaXR5PSIwLjEyIi8+PHBh
dGggZD0iJHtkfSIgZmlsbD0ibm9uZSIgc3Ryb2tlPSJ2YXIoLS1hY2NlbnQpIiBzdHJva2Utd2lk
dGg9IjIiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIgc3Ryb2tlLWxpbmVqb2luPSJyb3VuZCIvPmA7
CiAgICAgICAgY29uc3QgbWF4T2JzZXJ2ZWQgPSBNYXRoLm1heCguLi5zdGF0ZS53YXZlKTsKICAg
ICAgICAkKCcjd2F2ZS1tZXRhJykudGV4dENvbnRlbnQgPSBg5YWo5L2T55So5oi35LiK5Lyg5LiO
5LiL6L295ZCI6K6hIMK3IDYw56eS5bOw5YC8ICR7Zm9ybWF0U3BlZWQobWF4T2JzZXJ2ZWQpfWA7
CiAgICAgIH0KCiAgICAgIC8qIDMwLWRheSBEYWlseSBUcmFmZmljIEhpc3RvcnkgU1ZHIEJhciBD
aGFydCAoNjBzIHBvbGxpbmcpICovCiAgICAgIGZ1bmN0aW9uIHN5bmNIaXN0b3J5VXNlck9wdGlv
bnMoKSB7CiAgICAgICAgY29uc3Qgc2VsZWN0ID0gJCgnI2hpc3QtdXNlci1zZWxlY3QnKTsKICAg
ICAgICBjb25zdCBzaWcgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiBgJHt1LnVzZXJuYW1lfToke3Uu
bm90ZSB8fCAnJ31gKS5qb2luKCd8Jyk7CiAgICAgICAgaWYgKHNpZyA9PT0gc3RhdGUuaGlzdFVz
ZXJTaWcpIHJldHVybjsKICAgICAgICBzdGF0ZS5oaXN0VXNlclNpZyA9IHNpZzsKICAgICAgICBj
b25zdCBwcmV2ID0gc3RhdGUuaGlzdFVzZXI7CiAgICAgICAgY29uc3Qgc3RpbGxFeGlzdHMgPSAh
cHJldiB8fCBzdGF0ZS51c2Vycy5zb21lKHUgPT4gdS51c2VybmFtZSA9PT0gcHJldik7CiAgICAg
ICAgY29uc3QgbmV4dFZhbCA9IHN0aWxsRXhpc3RzID8gcHJldiA6ICcnOwogICAgICAgIHNlbGVj
dC5pbm5lckhUTUwgPSAnPG9wdGlvbiB2YWx1ZT0iIj7lhajmnI3mgLvorqE8L29wdGlvbj4nICsg
c3RhdGUudXNlcnMubWFwKHUgPT4gewogICAgICAgICAgY29uc3QgbGFiZWwgPSB1Lm5vdGUgPyBg
JHt1LnVzZXJuYW1lfe+8iCR7dS5ub3Rlfe+8iWAgOiB1LnVzZXJuYW1lOwogICAgICAgICAgcmV0
dXJuIGA8b3B0aW9uIHZhbHVlPSIke2VzY2FwZUh0bWwodS51c2VybmFtZSl9Ij4ke2VzY2FwZUh0
bWwobGFiZWwpfTwvb3B0aW9uPmA7CiAgICAgICAgfSkuam9pbignJyk7CiAgICAgICAgc3RhdGUu
aGlzdFVzZXIgPSBuZXh0VmFsOwogICAgICAgIHNlbGVjdC52YWx1ZSA9IG5leHRWYWw7CiAgICAg
ICAgaWYgKCFzdGlsbEV4aXN0cykgbG9hZEhpc3RvcnkoKTsKICAgICAgfQoKICAgICAgZnVuY3Rp
b24gcmVuZGVySGlzdG9yeUNoYXJ0KGRhdGEpIHsKICAgICAgICBjb25zdCBzZXJpZXMgPSBBcnJh
eS5pc0FycmF5KGRhdGEuc2VyaWVzKSA/IGRhdGEuc2VyaWVzIDogW107CiAgICAgICAgc3RhdGUu
aGlzdFNlcmllcyA9IHNlcmllczsKICAgICAgICAkKCcjaGlzdC10b3RhbC1iYWRnZScpLnRleHRD
b250ZW50ID0gYOWQiOiuoSAke2Zvcm1hdEJ5dGVzKGRhdGEudG90YWxfdXNlZF9ieXRlcyB8fCAw
KX1gOwogICAgICAgIGNvbnN0IHN2ZyA9ICQoJyNoaXN0LXN2ZycpOwogICAgICAgIGNvbnN0IHRp
cCA9ICQoJyNoaXN0LXRvb2x0aXAnKTsKICAgICAgICB0aXAuY2xhc3NMaXN0LnJlbW92ZSgnc2hv
dycpOwoKICAgICAgICBjb25zdCB3ID0gNDgwLCBoID0gMTEyLCBwYWRMID0gNDYsIHBhZFIgPSA2
LCBwYWRUID0gMTAsIHBhZEIgPSAxODsKICAgICAgICBjb25zdCBwbG90VyA9IHcgLSBwYWRMIC0g
cGFkUjsKICAgICAgICBjb25zdCBwbG90SCA9IGggLSBwYWRUIC0gcGFkQjsKICAgICAgICBjb25z
dCBiYXNlWSA9IHBhZFQgKyBwbG90SDsKCiAgICAgICAgaWYgKCFzZXJpZXMubGVuZ3RoKSB7CiAg
ICAgICAgICBzdmcuaW5uZXJIVE1MID0gYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHtiYXNlWX0i
IHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7YmFzZVl9IiBzdHJva2U9InZhcigtLWxpbmUpIiBzdHJv
a2Utd2lkdGg9IjEiLz4KICAgICAgICAgICAgPHRleHQgeD0iJHtwYWRMICsgcGxvdFcgLyAyfSIg
eT0iJHtwYWRUICsgcGxvdEggLyAyfSIgdGV4dC1hbmNob3I9Im1pZGRsZSIgZmlsbD0idmFyKC0t
bXV0ZWQpIiBmb250LXNpemU9IjExIj7ov5EgMzAg5aSp5pqC5peg5rWB6YeP6K6w5b2VPC90ZXh0
PmA7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjb25zdCBtYXhWYWwgPSBN
YXRoLm1heCgwLCAuLi5zZXJpZXMubWFwKGQgPT4gTnVtYmVyKGQudXNlZF9ieXRlcyB8fCAwKSkp
OwogICAgICAgIGNvbnN0IGFsbFplcm8gPSBtYXhWYWwgPD0gMDsKICAgICAgICBjb25zdCBuID0g
c2VyaWVzLmxlbmd0aDsKICAgICAgICBjb25zdCBzbG90ID0gcGxvdFcgLyBuOwogICAgICAgIGNv
bnN0IGJhclcgPSBNYXRoLm1heCg1LCBNYXRoLm1pbigxMCwgc2xvdCAtIDQpKTsKCiAgICAgICAg
Y29uc3QgZ3VpZGVzID0gWwogICAgICAgICAgYDxsaW5lIHgxPSIke3BhZEx9IiB5MT0iJHtwYWRU
fSIgeDI9IiR7dyAtIHBhZFJ9IiB5Mj0iJHtwYWRUfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ry
b2tlLWRhc2hhcnJheT0iMyAzIiBzdHJva2Utd2lkdGg9IjEiLz5gLAogICAgICAgICAgYDxsaW5l
IHgxPSIke3BhZEx9IiB5MT0iJHtwYWRUICsgcGxvdEggLyAyfSIgeDI9IiR7dyAtIHBhZFJ9IiB5
Mj0iJHtwYWRUICsgcGxvdEggLyAyfSIgc3Ryb2tlPSJ2YXIoLS1saW5lKSIgc3Ryb2tlLWRhc2hh
cnJheT0iMyAzIiBzdHJva2Utd2lkdGg9IjEiLz5gLAogICAgICAgICAgYDxsaW5lIHgxPSIke3Bh
ZEx9IiB5MT0iJHtiYXNlWX0iIHgyPSIke3cgLSBwYWRSfSIgeTI9IiR7YmFzZVl9IiBzdHJva2U9
InZhcigtLWxpbmUpIiBzdHJva2Utd2lkdGg9IjEiLz5gCiAgICAgICAgXTsKCiAgICAgICAgY29u
c3QgeUxhYmVscyA9IGFsbFplcm8KICAgICAgICAgID8gYDx0ZXh0IHg9IiR7cGFkTCAtIDV9IiB5
PSIke2Jhc2VZICsgM30iIHRleHQtYW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9u
dC1zaXplPSIxMCI+MCBCPC90ZXh0PmAKICAgICAgICAgIDogYDx0ZXh0IHg9IiR7cGFkTCAtIDV9
IiB5PSIke3BhZFQgKyA0fSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBm
b250LXNpemU9IjEwIj4ke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMobWF4VmFsKSl9PC90ZXh0Pgog
ICAgICAgICAgICAgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7cGFkVCArIHBsb3RIIC8gMiAr
IDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAi
PiR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhtYXhWYWwgLyAyKSl9PC90ZXh0PgogICAgICAgICAg
ICAgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7YmFzZVkgKyAzfSIgdGV4dC1hbmNob3I9ImVu
ZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4wPC90ZXh0PmA7CgogICAgICAg
IGNvbnN0IHhJbmRpY2VzID0gQXJyYXkuZnJvbShuZXcgU2V0KFswLCBNYXRoLmZsb29yKChuIC0g
MSkgLyAyKSwgbiAtIDFdKSk7CiAgICAgICAgY29uc3QgeExhYmVscyA9IHhJbmRpY2VzLm1hcChp
ZHggPT4gewogICAgICAgICAgY29uc3QgY3ggPSBwYWRMICsgaWR4ICogc2xvdCArIHNsb3QgLyAy
OwogICAgICAgICAgY29uc3QgYW5jaG9yID0gaWR4ID09PSAwID8gJ3N0YXJ0JyA6IGlkeCA9PT0g
biAtIDEgPyAnZW5kJyA6ICdtaWRkbGUnOwogICAgICAgICAgY29uc3QgeFBvcyA9IGlkeCA9PT0g
MCA/IHBhZEwgOiBpZHggPT09IG4gLSAxID8gKHcgLSBwYWRSKSA6IGN4OwogICAgICAgICAgY29u
c3QgbGFiZWwgPSBTdHJpbmcoc2VyaWVzW2lkeF0uZGF5IHx8ICcnKS5zbGljZSg1KTsKICAgICAg
ICAgIHJldHVybiBgPHRleHQgeD0iJHt4UG9zLnRvRml4ZWQoMSl9IiB5PSIke2ggLSAzfSIgdGV4
dC1hbmNob3I9IiR7YW5jaG9yfSIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEwIj4k
e2VzY2FwZUh0bWwobGFiZWwpfTwvdGV4dD5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAg
ICBjb25zdCBiYXJzID0gc2VyaWVzLm1hcCgoaXRlbSwgaSkgPT4gewogICAgICAgICAgY29uc3Qg
dmFsID0gTnVtYmVyKGl0ZW0udXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICAgIGNvbnN0IHggPSBw
YWRMICsgaSAqIHNsb3QgKyAoc2xvdCAtIGJhclcpIC8gMjsKICAgICAgICAgIGNvbnN0IGJoID0g
YWxsWmVybyA/IDIgOiAodmFsID4gMCA/IE1hdGgubWF4KDMsICh2YWwgLyBtYXhWYWwpICogKHBs
b3RIIC0gMikpIDogMik7CiAgICAgICAgICBjb25zdCB5ID0gYmFzZVkgLSBiaDsKICAgICAgICAg
IGNvbnN0IGlzWmVybyA9IHZhbCA8PSAwOwogICAgICAgICAgY29uc3QgcnggPSBpc1plcm8gPyAx
IDogMi41OwogICAgICAgICAgcmV0dXJuIGA8cmVjdCBjbGFzcz0iaGlzdC1iYXIke2lzWmVybyA/
ICcgemVybycgOiAnJ30iIGRhdGEtaGlzdC1iYXI9IiR7aX0iIHg9IiR7eC50b0ZpeGVkKDEpfSIg
eT0iJHt5LnRvRml4ZWQoMSl9IiB3aWR0aD0iJHtiYXJXLnRvRml4ZWQoMSl9IiBoZWlnaHQ9IiR7
YmgudG9GaXhlZCgxKX0iIHJ4PSIke3J4fSIvPgogICAgICAgICAgICA8cmVjdCBjbGFzcz0iaGlz
dC1oaXQiIGRhdGEtaGlzdC1pZHg9IiR7aX0iIHg9IiR7KHBhZEwgKyBpICogc2xvdCkudG9GaXhl
ZCgxKX0iIHk9IiR7cGFkVH0iIHdpZHRoPSIke3Nsb3QudG9GaXhlZCgxKX0iIGhlaWdodD0iJHtw
bG90SH0iLz5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBlbXB0eUhpbnQg
PSBhbGxaZXJvCiAgICAgICAgICA/IGA8dGV4dCB4PSIke3BhZEwgKyBwbG90VyAvIDJ9IiB5PSIk
e3BhZFQgKyBwbG90SCAvIDIgLSAyfSIgdGV4dC1hbmNob3I9Im1pZGRsZSIgZmlsbD0idmFyKC0t
bXV0ZWQpIiBmb250LXNpemU9IjExIj7ov5EgMzAg5aSp5pqC5peg5rWB6YeP6K6w5b2VPC90ZXh0
PmAKICAgICAgICAgIDogJyc7CgogICAgICAgIHN2Zy5pbm5lckhUTUwgPSBgJHtndWlkZXMuam9p
bignJyl9JHt5TGFiZWxzfSR7eExhYmVsc30ke2JhcnN9JHtlbXB0eUhpbnR9YDsKICAgICAgfQoK
ICAgICAgbGV0IGhpc3RSZXFTZXEgPSAwOwogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkSGlzdG9y
eShmb3JjZSA9IGZhbHNlKSB7CiAgICAgICAgaWYgKHN0YXRlLmhpc3RMb2FkaW5nICYmICFmb3Jj
ZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IHNlcSA9ICsraGlzdFJlcVNlcTsKICAgICAgICBzdGF0
ZS5oaXN0TG9hZGluZyA9IHRydWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IHEgPSBz
dGF0ZS5oaXN0VXNlciA/IGAmdXNlcm5hbWU9JHtlbmNvZGVVUklDb21wb25lbnQoc3RhdGUuaGlz
dFVzZXIpfWAgOiAnJzsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KGAvaGlz
dG9yeT9kYXlzPTMwJHtxfWApOwogICAgICAgICAgaWYgKHNlcSA9PT0gaGlzdFJlcVNlcSkgcmVu
ZGVySGlzdG9yeUNoYXJ0KGRhdGEpOwogICAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICAgIGlm
IChzZXEgPT09IGhpc3RSZXFTZXEpICQoJyNoaXN0LXRvdGFsLWJhZGdlJykudGV4dENvbnRlbnQg
PSAn5Yqg6L295aSx6LSlJzsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgaWYgKHNlcSA9
PT0gaGlzdFJlcVNlcSkgc3RhdGUuaGlzdExvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAg
IH0KCiAgICAgICQoJyNoaXN0LXVzZXItc2VsZWN0JykuYWRkRXZlbnRMaXN0ZW5lcignY2hhbmdl
JywgZSA9PiB7CiAgICAgICAgc3RhdGUuaGlzdFVzZXIgPSBlLnRhcmdldC52YWx1ZTsKICAgICAg
ICBsb2FkSGlzdG9yeSh0cnVlKTsKICAgICAgfSk7CgogICAgICAkKCcjaGlzdC1zdmcnKS5hZGRF
dmVudExpc3RlbmVyKCdtb3VzZW1vdmUnLCBlID0+IHsKICAgICAgICBjb25zdCBoaXQgPSBlLnRh
cmdldC5jbG9zZXN0KCdbZGF0YS1oaXN0LWlkeF0nKTsKICAgICAgICBjb25zdCB0aXAgPSAkKCcj
aGlzdC10b29sdGlwJyk7CiAgICAgICAgaWYgKCFoaXQpIHsKICAgICAgICAgIHRpcC5jbGFzc0xp
c3QucmVtb3ZlKCdzaG93Jyk7CiAgICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0LWJhci5hY3Rp
dmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGlkeCA9IE51bWJlcihoaXQuZGF0YXNl
dC5oaXN0SWR4KTsKICAgICAgICBjb25zdCBpdGVtID0gc3RhdGUuaGlzdFNlcmllc1tpZHhdOwog
ICAgICAgIGlmICghaXRlbSkgcmV0dXJuOwogICAgICAgICQkKCcjaGlzdC1zdmcgLmhpc3QtYmFy
LmFjdGl2ZScpLmZvckVhY2goYiA9PiBiLmNsYXNzTGlzdC5yZW1vdmUoJ2FjdGl2ZScpKTsKICAg
ICAgICBjb25zdCBiYXIgPSAkKGAjaGlzdC1zdmcgW2RhdGEtaGlzdC1iYXI9IiR7aWR4fSJdYCk7
CiAgICAgICAgaWYgKGJhcikgYmFyLmNsYXNzTGlzdC5hZGQoJ2FjdGl2ZScpOwogICAgICAgIHRp
cC5pbm5lckhUTUwgPSBgPGRpdiBzdHlsZT0iZm9udC13ZWlnaHQ6NzAwO21hcmdpbi1ib3R0b206
MnB4Ij4ke2VzY2FwZUh0bWwoaXRlbS5kYXkpfTwvZGl2PgogICAgICAgICAgPGRpdj7mgLvorqHv
vJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS51c2VkX2J5dGVzKSl9PC9kaXY+CiAgICAg
ICAgICA8ZGl2PuS4iuS8oO+8miR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhpdGVtLnVwbG9hZF9i
eXRlcykpfSDCtyDkuIvovb3vvJoke2VzY2FwZUh0bWwoZm9ybWF0Qnl0ZXMoaXRlbS5kb3dubG9h
ZF9ieXRlcykpfTwvZGl2PmA7CiAgICAgICAgdGlwLmNsYXNzTGlzdC5hZGQoJ3Nob3cnKTsKICAg
ICAgICBjb25zdCB3cmFwUmVjdCA9ICQoJyNoaXN0LXdyYXAnKS5nZXRCb3VuZGluZ0NsaWVudFJl
Y3QoKTsKICAgICAgICBjb25zdCB0aXBXID0gdGlwLm9mZnNldFdpZHRoIHx8IDE2MDsKICAgICAg
ICBjb25zdCByYXRpbyA9IChpZHggKyAwLjUpIC8gTWF0aC5tYXgoMSwgc3RhdGUuaGlzdFNlcmll
cy5sZW5ndGgpOwogICAgICAgIGNvbnN0IGFwcHJveFggPSA0NiArIHJhdGlvICogKHdyYXBSZWN0
LndpZHRoIC0gNTIpOwogICAgICAgIGNvbnN0IGxlZnQgPSByYXRpbyA+IDAuNTUKICAgICAgICAg
ID8gTWF0aC5tYXgoNCwgYXBwcm94WCAtIHRpcFcgLSAxMCkKICAgICAgICAgIDogTWF0aC5tYXgo
NCwgTWF0aC5taW4od3JhcFJlY3Qud2lkdGggLSB0aXBXIC0gNCwgYXBwcm94WCArIDEwKSk7CiAg
ICAgICAgdGlwLnN0eWxlLmxlZnQgPSBgJHtNYXRoLnJvdW5kKGxlZnQpfXB4YDsKICAgICAgfSk7
CgogICAgICAkKCcjaGlzdC1zdmcnKS5hZGRFdmVudExpc3RlbmVyKCdtb3VzZWxlYXZlJywgKCkg
PT4gewogICAgICAgICQoJyNoaXN0LXRvb2x0aXAnKS5jbGFzc0xpc3QucmVtb3ZlKCdzaG93Jyk7
CiAgICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJykuZm9yRWFjaChiID0+IGIu
Y2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICB9KTsKCiAgICAgIGRyYXdXYXZlKCk7
CgogICAgICAvKiBVcGRhdGUgZHluYW1pYyBtZXRyaWNzIGluc2lkZSBleGlzdGluZyBjYXJkL3Jv
dyAqLwogICAgICBmdW5jdGlvbiB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIpIHsKICAg
ICAgICBjb25zdCBlbCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCdbZGF0YS1maWVsZD0ibmV0
LWJhZGdlIl0nKTsKICAgICAgICBpZiAoIWVsKSByZXR1cm47CiAgICAgICAgY29uc3Qgc3RhY2sg
PSB1c2VyLmFjY2Vzc19zdGFjayB8fCAnaWRsZSc7CiAgICAgICAgY29uc3QgbGFzdCA9IHVzZXIu
bGFzdF9hY2Nlc3Nfc3RhY2sgfHwgJyc7CiAgICAgICAgY29uc3Qga2V5ID0gYCR7c3RhY2t9OiR7
bGFzdH1gOwogICAgICAgIGlmIChlbC5kYXRhc2V0Lm5ldEtleSA9PT0ga2V5KSByZXR1cm47CiAg
ICAgICAgZWwuZGF0YXNldC5uZXRLZXkgPSBrZXk7CiAgICAgICAgaWYgKHN0YWNrID09PSAnaXB2
NicpIHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY2JzsKICAgICAg
ICAgIGVsLnRleHRDb250ZW50ID0gJ0lQdjYnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN
6YCa6L+HIElQdjYg5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnaXB2NCcp
IHsKICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LXY0JzsKICAgICAgICAg
IGVsLnRleHRDb250ZW50ID0gJ0lQdjQnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN6YCa
6L+HIElQdjQg5o6l5YWlJzsKICAgICAgICB9IGVsc2UgaWYgKHN0YWNrID09PSAnZHVhbCcpIHsK
ICAgICAgICAgIGVsLmNsYXNzTmFtZSA9ICduZXQtYmFkZ2UgbmV0LWR1YWwnOwogICAgICAgICAg
ZWwudGV4dENvbnRlbnQgPSAn5Y+M5qCIIHY0K3Y2JzsKICAgICAgICAgIGVsLnRpdGxlID0gJ+W9
k+WJjeWQjOaXtuWtmOWcqCBJUHY0IOS4jiBJUHY2IOa1gemHjyc7CiAgICAgICAgfSBlbHNlIHsK
ICAgICAgICAgIGNvbnN0IGxhc3RNYXAgPSB7IGlwdjY6ICdJUHY2JywgaXB2NDogJ0lQdjQnLCBk
dWFsOiAn5Y+M5qCIJyB9OwogICAgICAgICAgZWwuY2xhc3NOYW1lID0gJ25ldC1iYWRnZSBuZXQt
aWRsZSc7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICfnqbrpl7InOwogICAgICAgICAgZWwu
dGl0bGUgPSBg6LaF6L+HIDYwIOenkuaXoOa1gemHjyDCtyDkuIrmrKHmjqXlhaXvvJoke2xhc3RN
YXBbbGFzdF0gfHwgJ+aaguaXoOiusOW9lSd9YDsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1
bmN0aW9uIGZpbGxVc2VyTm9kZShjb250YWluZXIsIHVzZXIpIHsKICAgICAgICBjb25zdCBxID0g
cXVvdGFQYXJ0cyh1c2VyKTsKICAgICAgICBjb25zdCBzZXRUeHQgPSAoZmllbGQsIHZhbCkgPT4g
ewogICAgICAgICAgY29uc3QgZWwgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcihgW2RhdGEtZmll
bGQ9IiR7ZmllbGR9Il1gKTsKICAgICAgICAgIGlmIChlbCkgZWwudGV4dENvbnRlbnQgPSB2YWw7
CiAgICAgICAgfTsKICAgICAgICB1cGRhdGVOZXRCYWRnZShjb250YWluZXIsIHVzZXIpOwogICAg
ICAgIHNldFR4dCgnc3BlZWQnLCBmb3JtYXRTcGVlZCh1c2VyLnNwZWVkX2JwcykpOwogICAgICAg
IHNldFR4dCgndXBsb2FkJywgZm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMpKTsKICAgICAg
ICBzZXRUeHQoJ2Rvd25sb2FkJywgZm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcykpOwog
ICAgICAgIHNldFR4dCgndXBkb3duJywgYCR7Zm9ybWF0Qnl0ZXModXNlci51cGxvYWRfYnl0ZXMp
fSAvICR7Zm9ybWF0Qnl0ZXModXNlci5kb3dubG9hZF9ieXRlcyl9YCk7CiAgICAgICAgc2V0VHh0
KCd1c2VkJywgZm9ybWF0Qnl0ZXModXNlci51c2VkX2J5dGVzKSk7CiAgICAgICAgc2V0VHh0KCdx
dW90YS1sZWZ0JywgdXNlci51c2VzX3NlcnZlcl9xdW90YQogICAgICAgICAgPyBg5YWx5Lqr5rGg
5bey55SoICR7Zm9ybWF0Qnl0ZXMocS51c2VkKX1gCiAgICAgICAgICA6IGDmnKzmnIjlt7LnlKgg
JHtmb3JtYXRCeXRlcyhxLnVzZWQpfWApOwogICAgICAgIHNldFR4dCgncXVvdGEtcmlnaHQnLCB1
c2VyLnVzZXNfc2VydmVyX3F1b3RhCiAgICAgICAgICA/IGDlhbHkuqsgJHtmb3JtYXRCeXRlcyhx
LnRvdGFsKX0gwrcg5Ymp5L2ZICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19i
eXRlcyl9YAogICAgICAgICAgOiBg6ZmQ6aKdICR7Zm9ybWF0Qnl0ZXMocS50b3RhbCl9IMK3IOWJ
qeS9mSAke2Zvcm1hdEJ5dGVzKHVzZXIuZGlzcGxheV9yZW1haW5pbmdfYnl0ZXMpfWApOwogICAg
ICAgIHNldFR4dCgndC1xdW90YS11c2VkJywgZm9ybWF0Qnl0ZXMocS51c2VkKSk7CiAgICAgICAg
c2V0VHh0KCd0LXF1b3RhLXRvdGFsJywgZm9ybWF0Qnl0ZXMocS50b3RhbCkpOwogICAgICAgIHNl
dFR4dCgndC1xdW90YS1zdWInLCBgJHt1c2VyLnVzZXNfc2VydmVyX3F1b3RhID8gJ+WFseS6q+ac
jeWKoeWZqOaciOa1gemHjycgOiAn5Liq5Lq66ZmQ6aKdJ30gwrcg5Y+v55SoICR7Zm9ybWF0Qnl0
ZXModXNlci5kaXNwbGF5X3JlbWFpbmluZ19ieXRlcyl9YCk7CiAgICAgICAgY29uc3QgYmFyID0g
Y29udGFpbmVyLnF1ZXJ5U2VsZWN0b3IoJ1tkYXRhLWZpZWxkPSJiYXIiXScpOwogICAgICAgIGlm
IChiYXIpIHsKICAgICAgICAgIGJhci5zdHlsZS53aWR0aCA9IGAke3EucGN0LnRvRml4ZWQoMil9
JWA7CiAgICAgICAgICBiYXIuY2xhc3NOYW1lID0gYGJhciR7cS5sZXZlbCA/ICcgJyArIHEubGV2
ZWwgOiAnJ31gOwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyVXNlcnMo
KSB7CiAgICAgICAgY29uc3QgYWxsVXNlcnMgPSBzdGF0ZS51c2VyczsKICAgICAgICBjb25zdCBh
ZG1pblVzZXIgPSBhbGxVc2Vycy5maW5kKHUgPT4gdS5pc19hZG1pbik7CiAgICAgICAgaWYgKGFk
bWluVXNlcikgewogICAgICAgICAgY29uc3QgaW5pdGlhbCA9IGVzY2FwZUh0bWwoKGFkbWluVXNl
ci51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAg
Y29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKGFkbWluVXNlci51c2VybmFtZSk7CiAgICAgICAgICBj
b25zdCBhZG1pblRpdGxlID0gYWRtaW5Vc2VyLm5vdGUgfHwgJ+euoeeQhuWRmCc7CiAgICAgICAg
ICBjb25zdCBwcmltYXJ5VGl0bGUgPSBlc2NhcGVIdG1sKGFkbWluVGl0bGUpOwogICAgICAgICAg
Y29uc3Qgc2Vjb25kYXJ5TGluZSA9IGAke3VuYW1lfSDCtyAke2VzY2FwZUh0bWwocG9ydHNUZXh0
KGFkbWluVXNlcikpfWA7CiAgICAgICAgICBhZG1pblpvbmUuc3R5bGUuZGlzcGxheSA9ICdibG9j
ayc7CiAgICAgICAgICBhZG1pblpvbmUuaW5uZXJIVE1MID0gYDxhcnRpY2xlIGNsYXNzPSJhZG1p
bi1jYXJkIiBkYXRhLWFkbWluLXVzZXI9IiR7dW5hbWV9Ij4KICAgICAgICAgICAgPGRpdiBjbGFz
cz0iYWRtaW4tY2FyZC1oZWFkIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1jYXJk
LXRpdGxlIj48c3Bhbj7nrqHnkIblkZjpnaLmnb88L3NwYW4+PC9kaXY+CiAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0idS1iYWRnZXMiPgogICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9Im5ldC1i
YWRnZSBuZXQtaWRsZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdlIj7nqbrpl7I8L3NwYW4+CiAgICAg
ICAgICAgICAgICA8c3BhbiBjbGFzcz0iYmFkZ2UgcHJpby1hZG1pbiIgdGl0bGU9IuacgOmrmOS8
mOWFiOe6p++8iHByaW8gMO+8iSI+8J+RkTwvc3Bhbj4KICAgICAgICAgICAgICAgICR7bW9kZUJh
ZGdlSHRtbChhZG1pblVzZXIpfQogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rp
dj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tY2FyZC1tYWluIj4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJ1LWlkIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImF2YXRhciBh
ZG0iPiR7aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0
aDowIj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1uYW1lLXJvdyI+CiAgICAgICAg
ICAgICAgICAgICAgPHNwYW4gY2xhc3M9InUtbmFtZSI+JHtwcmltYXJ5VGl0bGV9PC9zcGFuPgog
ICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1w
b3J0cyI+JHtzZWNvbmRhcnlMaW5lfTwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tbWV0cmljcyI+
CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1zdGF0cyI+CiAgICAgICAgICAgICAg
ICAgIDxkaXY+PHNwYW4+5a6e5pe26YCf5bqmPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0ic3Bl
ZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4iuS8
oDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVwbG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAg
ICAgICAgICAgICAgICAgIDxkaXY+PHNwYW4+5LiL6L29PC9zcGFuPjxzdHJvbmcgZGF0YS1maWVs
ZD0iZG93bmxvYWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2Pjxz
cGFuPuacrOaciOW3sueUqDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwvc3Ry
b25nPjwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2Pgog
ICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIiBzdHlsZT0iZm9udC1zaXplOjEx
cHgiPgogICAgICAgICAgICAgICAgICAgIDxzcGFuIGRhdGEtZmllbGQ9InF1b3RhLWxlZnQiPjwv
c3Bhbj4KICAgICAgICAgICAgICAgICAgICA8c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1yaWdodCI+
PC9zcGFuPgogICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBj
bGFzcz0idHJhY2siIHN0eWxlPSJtYXJnaW46NHB4IDAgMDtoZWlnaHQ6NXB4Ij48ZGl2IGNsYXNz
PSJiYXIiIGRhdGEtZmllbGQ9ImJhciIgc3R5bGU9IndpZHRoOjAlIj48L2Rpdj48L2Rpdj4KICAg
ICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImFkbWluLWFjdGlvbnMiPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
YnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJjb3B5IiBkYXRhLXVzZXI9IiR7dW5h
bWV9Ij7lpI3liLborqLpmIU8L2J1dHRvbj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBzbSBwcmltYXJ5IiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJtYW5hZ2UiIGRhdGEt
dXNlcj0iJHt1bmFtZX0iPueuoeeQhuWRmOiuvue9rjwvYnV0dG9uPgogICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvYXJ0aWNsZT5gOwogICAgICAgIH0g
ZWxzZSB7CiAgICAgICAgICBhZG1pblpvbmUuc3R5bGUuZGlzcGxheSA9ICdub25lJzsKICAgICAg
ICAgIGFkbWluWm9uZS5pbm5lckhUTUwgPSAnJzsKICAgICAgICB9CgogICAgICAgIGNvbnN0IG5v
cm1hbFVzZXJzID0gYWxsVXNlcnMKICAgICAgICAgIC5maWx0ZXIodSA9PiAhdS5pc19hZG1pbikK
ICAgICAgICAgIC5tYXAoKHUsIGlkeCkgPT4gKHsgdSwgaWR4IH0pKQogICAgICAgICAgLnNvcnQo
KGEsIGIpID0+IHsKICAgICAgICAgICAgY29uc3QgcGEgPSBhLnUucHJpb3JpdHkgPT09ICd2aXAn
ID8gMCA6IDE7CiAgICAgICAgICAgIGNvbnN0IHBiID0gYi51LnByaW9yaXR5ID09PSAndmlwJyA/
IDAgOiAxOwogICAgICAgICAgICByZXR1cm4gcGEgIT09IHBiID8gcGEgLSBwYiA6IGEuaWR4IC0g
Yi5pZHg7CiAgICAgICAgICB9KQogICAgICAgICAgLm1hcCh4ID0+IHgudSk7CgogICAgICAgIGNv
bnN0IGZpbHRlcmVkID0gc3RhdGUucHJpb3JpdHlGaWx0ZXIgPT09ICdhbGwnCiAgICAgICAgICA/
IG5vcm1hbFVzZXJzCiAgICAgICAgICA6IG5vcm1hbFVzZXJzLmZpbHRlcih1ID0+ICh1LnByaW9y
aXR5ID09PSAndmlwJyA/ICd2aXAnIDogJ3N0YW5kYXJkJykgPT09IHN0YXRlLnByaW9yaXR5Rmls
dGVyKTsKCiAgICAgICAgJCgnI3VzZXJzLXRpdGxlJykudGV4dENvbnRlbnQgPSAn55So5oi36Z2i
5p2/JzsKCiAgICAgICAgaWYgKCFub3JtYWxVc2Vycy5sZW5ndGgpIHsKICAgICAgICAgIGNhcmRz
Qm94LmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJlbXB0eS1ib3giIHN0eWxlPSJncmlkLWNvbHVt
bjoxIC8gLTEiPuaaguaXoOaZrumAmueUqOaIt++8jOeCueWHu+WPs+S4iuinkuOAjO+8iyDmlrDl
u7rnlKjmiLfjgI3lvIDlp4vmt7vliqA8L2Rpdj4nOwogICAgICAgICAgdGFibGVCb2R5LmlubmVy
SFRNTCA9ICc8dHI+PHRkIGNvbHNwYW49IjkiIHN0eWxlPSJ0ZXh0LWFsaWduOmNlbnRlcjtjb2xv
cjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7mmoLml6Dmma7pgJrnlKjmiLc8L3RkPjwvdHI+
JzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKCFmaWx0ZXJlZC5sZW5n
dGgpIHsKICAgICAgICAgIGNhcmRzQm94LmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJlbXB0eS1i
b3giIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuW9k+WJjeS8mOWFiOe6p+etm+mAieadoeS7
tuS4i+aaguaXoOeUqOaItzwvZGl2Pic7CiAgICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0g
Jzx0cj48dGQgY29sc3Bhbj0iOSIgc3R5bGU9InRleHQtYWxpZ246Y2VudGVyO2NvbG9yOnZhcigt
LW11dGVkKTtwYWRkaW5nOjQwcHgiPuW9k+WJjeS8mOWFiOe6p+etm+mAieadoeS7tuS4i+aaguaX
oOeUqOaItzwvdGQ+PC90cj4nOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KCiAgICAgICAg
Y2FyZHNCb3guaW5uZXJIVE1MID0gZmlsdGVyZWQubWFwKHUgPT4gewogICAgICAgICAgY29uc3Qg
aW5pdGlhbCA9IGVzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1Vw
cGVyQ2FzZSgpKTsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNjYXBlSHRtbCh1LnVzZXJuYW1l
KTsKICAgICAgICAgIGNvbnN0IGhhc05vdGUgPSBCb29sZWFuKHUubm90ZSk7CiAgICAgICAgICBj
b25zdCBwcmltYXJ5VGl0bGUgPSBoYXNOb3RlID8gZXNjYXBlSHRtbCh1Lm5vdGUpIDogdW5hbWU7
CiAgICAgICAgICBjb25zdCBzZWNvbmRhcnlMaW5lID0gaGFzTm90ZQogICAgICAgICAgICA/IGAk
e3VuYW1lfSDCtyAke2VzY2FwZUh0bWwocG9ydHNUZXh0KHUpKX1gCiAgICAgICAgICAgIDogZXNj
YXBlSHRtbChwb3J0c1RleHQodSkpOwogICAgICAgICAgcmV0dXJuIGA8YXJ0aWNsZSBjbGFzcz0i
dS1jYXJkJHt1LmVuYWJsZWQgPyAnJyA6ICcgaXMtZGlzYWJsZWQnfSIgZGF0YS1jYXJkLXVzZXI9
IiR7dW5hbWV9Ij4KICAgICAgICAgICAgPGRpdiBjbGFzcz0idS10b3AiPgogICAgICAgICAgICAg
IDxkaXYgY2xhc3M9InUtaWQiPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyIj4k
e2luaXRpYWx9PC9kaXY+CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+
CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtbmFtZS1yb3ciPgogICAgICAgICAgICAg
ICAgICAgIDxzcGFuIGNsYXNzPSJ1LW5hbWUiPiR7cHJpbWFyeVRpdGxlfTwvc3Bhbj4KICAgICAg
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtcG9ydHMi
PiR7c2Vjb25kYXJ5TGluZX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtYmFkZ2VzIj4KICAgICAgICAg
ICAgICAgIDxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1i
YWRnZSI+56m66ZeyPC9zcGFuPgogICAgICAgICAgICAgICAgJHtwcmlvcml0eUJhZGdlSHRtbCh1
KX0KICAgICAgICAgICAgICAgICR7c3RhdHVzQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAg
JHttb2RlQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHtzcGVlZEJhZGdlSHRtbCh1KX0K
ICAgICAgICAgICAgICAgICR7aXBCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke2V4cGly
eUJhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+Cgog
ICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAg
ICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtbGVmdCI+PC9zcGFuPgogICAgICAg
ICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtcmlnaHQiPjwvc3Bhbj4KICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdp
bjo2cHggMCAwIj48ZGl2IGNsYXNzPSJiYXIiIGRhdGEtZmllbGQ9ImJhciIgc3R5bGU9IndpZHRo
OjAlIj48L2Rpdj48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ1LXN0YXRzIj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuWunuaXtumAn+W6pjwvc3Bh
bj48c3Ryb25nIGRhdGEtZmllbGQ9InNwZWVkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAg
ICAgICA8ZGl2PjxzcGFuPuS4iuS8oDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVwbG9hZCI+
4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdj48c3Bhbj7kuIvovb08L3NwYW4+
PHN0cm9uZyBkYXRhLWZpZWxkPSJkb3dubG9hZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAg
ICAgICAgPGRpdj48c3Bhbj7kuKrkurrlt7LnlKg8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJ1
c2VkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CgogICAgICAgICAgICA8
ZGl2IGNsYXNzPSJ1LWZvb3QiPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIg
dHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3VuYW1lfSI+5aSN
5Yi26K6i6ZiFPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHBy
aW1hcnkiIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3Vu
YW1lfSI+566h55CGPC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9hcnRp
Y2xlPmA7CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwg
PSBmaWx0ZXJlZC5tYXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRt
bCgodS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAg
ICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgY29uc3Qg
aGFzTm90ZSA9IEJvb2xlYW4odS5ub3RlKTsKICAgICAgICAgIGNvbnN0IHByaW1hcnlUaXRsZSA9
IGhhc05vdGUgPyBlc2NhcGVIdG1sKHUubm90ZSkgOiB1bmFtZTsKICAgICAgICAgIGNvbnN0IHNl
Y29uZGFyeUxpbmUgPSBoYXNOb3RlCiAgICAgICAgICAgID8gYCR7dW5hbWV9IMK3ICR7ZXNjYXBl
SHRtbChwb3J0c1RleHQodSkpfWAKICAgICAgICAgICAgOiBlc2NhcGVIdG1sKHBvcnRzVGV4dCh1
KSk7CiAgICAgICAgICByZXR1cm4gYDx0ciBkYXRhLXJvdy11c2VyPSIke3VuYW1lfSI+CiAgICAg
ICAgICAgIDx0ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXVzZXIiPgogICAgICAgICAg
ICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyIj4ke2luaXRpYWx9PC9kaXY+CiAgICAgICAgICAgICAg
ICA8ZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJmb250LXdlaWdodDo2NTAiPiR7
cHJpbWFyeVRpdGxlfTwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIg
c3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4ke3NlY29uZGFyeUxpbmV9PC9kaXY+CiAgICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC90ZD4KICAgICAg
ICAgICAgPHRkPiR7c3RhdHVzQmFkZ2VIdG1sKHUpfTwvdGQ+CiAgICAgICAgICAgIDx0ZD48c3Bh
biBjbGFzcz0ibmV0LWJhZGdlIG5ldC1pZGxlIiBkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiPuepuumX
sjwvc3Bhbj48L3RkPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
dC1tZXRhLWNvbCI+CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2Fw
OjVweDtmbGV4LXdyYXA6d3JhcCI+JHtwcmlvcml0eUJhZGdlSHRtbCh1KX0ke21vZGVCYWRnZUh0
bWwodSl9JHtzcGVlZEJhZGdlSHRtbCh1KX0ke2lwQmFkZ2VIdG1sKHUpfSR7ZXhwaXJ5QmFkZ2VI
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
YXRlLmF2YWlsYWJsZUlwcyA9IEFycmF5LmlzQXJyYXkoZGF0YS5hdmFpbGFibGVfaXBzKSA/IGRh
dGEuYXZhaWxhYmxlX2lwcyA6IFtdOwogICAgICAgIHN0YXRlLnRjU3VwcG9ydGVkID0gQm9vbGVh
bihkYXRhLnRjX3N1cHBvcnRlZCk7CiAgICAgICAgc3RhdGUudG9kYXlDbiA9IGRhdGEudG9kYXlf
Y24gfHwgJyc7CgogICAgICAgIGNvbnN0IHRvdGFscyA9IGRhdGEudG90YWxzIHx8IHt9OwogICAg
ICAgIGNvbnN0IGVuYWJsZWRDb3VudCA9IHN0YXRlLnVzZXJzLmZpbHRlcih1ID0+IHUuZW5hYmxl
ZCkubGVuZ3RoOwoKICAgICAgICAkKCcjYWRtaW4tbmFtZScpLnRleHRDb250ZW50ID0gYOeuoeeQ
huWRmCAke2RhdGEuYWRtaW4gfHwgJ2FkbWluJ31gOwogICAgICAgICQoJyN1cGRhdGVkJykudGV4
dENvbnRlbnQgPSBkYXRhLnJlZnJlc2hlZF9hdAogICAgICAgICAgPyBg5pu05paw5LqOICR7bmV3
IERhdGUoZGF0YS5yZWZyZXNoZWRfYXQpLnRvTG9jYWxlVGltZVN0cmluZygpfWAKICAgICAgICAg
IDogJ+W3sui/nuaOpSc7CgogICAgICAgIC8qIFRvcC1sZWZ0OiBsaXZlIHNwZWVkICsgd2F2ZWZv
cm0gKi8KICAgICAgICBjb25zdCBzcGVlZEJwcyA9IE51bWJlcih0b3RhbHMuc3BlZWRfYnBzIHx8
IDApOwogICAgICAgICQoJyNsaXZlLXNwZWVkJykudGV4dENvbnRlbnQgPSBmb3JtYXRTcGVlZCh0
b3RhbHMuc3BlZWRfYnBzKTsKICAgICAgICAkKCcjYWN0aXZlLXVzZXJzLWJhZGdlJykudGV4dENv
bnRlbnQgPSBg5ZCv55SoICR7ZW5hYmxlZENvdW50fSAvICR7dG90YWxzLnVzZXJfY291bnQgPz8g
c3RhdGUudXNlcnMubGVuZ3RofSDkurpgOwogICAgICAgIHN0YXRlLndhdmUuc2hpZnQoKTsKICAg
ICAgICBzdGF0ZS53YXZlLnB1c2goTnVtYmVyLmlzRmluaXRlKHNwZWVkQnBzKSAmJiBzcGVlZEJw
cyA+PSAwID8gc3BlZWRCcHMgOiAwKTsKICAgICAgICBkcmF3V2F2ZSgpOwoKICAgICAgICAvKiBC
b3R0b20tbGVmdDogc2VydmVyIG1vbnRobHkgcXVvdGEgZG9udXQgKyA0LXJvdyBLViAqLwogICAg
ICAgIGNvbnN0IHNydlRvdGFsID0gTnVtYmVyKGRhdGEuc2VydmVyX21vbnRobHlfcXVvdGFfYnl0
ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2VXNlZCA9IE51bWJlcih0b3RhbHMudXNlZF9ieXRl
cyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZSZW0gPSBOdW1iZXIoZGF0YS5zZXJ2ZXJfbW9udGhs
eV9yZW1haW5pbmdfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3Qgc3J2UGN0ID0gc3J2VG90YWwg
PiAwID8gTWF0aC5taW4oMTAwLCAoc3J2VXNlZCAvIHNydlRvdGFsKSAqIDEwMCkgOiAwOwogICAg
ICAgIGNvbnN0IHJlc2V0RGF5ID0gTWF0aC5tYXgoMSwgTWF0aC5taW4oMzEsIE51bWJlcihkYXRh
LmJpbGxpbmdfcmVzZXRfZGF5IHx8IDEpKSk7CiAgICAgICAgY29uc3QgdHJhZmZpY01vbnRoID0g
ZGF0YS50cmFmZmljX21vbnRoIHx8ICfigJQnOwoKICAgICAgICBjb25zdCB0b2RheVBhcnRzID0g
cGFyc2VZbWRQYXJ0cyhnZXRUb2RheUNuKCkpOwogICAgICAgIGxldCBkYXlzVG9SZXNldCA9IG51
bGw7CiAgICAgICAgbGV0IG5leHRSZXNldFN0ciA9ICcnOwogICAgICAgIGlmICh0b2RheVBhcnRz
KSB7CiAgICAgICAgICBjb25zdCBbdHksIHRtLCB0ZF0gPSB0b2RheVBhcnRzOwogICAgICAgICAg
Y29uc3QgY3VyUmVzZXQgPSBNYXRoLm1pbihyZXNldERheSwgZGF5c0luTW9udGgodHksIHRtKSk7
CiAgICAgICAgICBsZXQgcnkgPSB0eSwgcm0gPSB0bSwgcmQgPSBjdXJSZXNldDsKICAgICAgICAg
IGlmICh0ZCA+PSBjdXJSZXNldCkgewogICAgICAgICAgICBpZiAodG0gPT09IDEyKSB7IHJ5ID0g
dHkgKyAxOyBybSA9IDE7IH0gZWxzZSB7IHJtID0gdG0gKyAxOyB9CiAgICAgICAgICAgIHJkID0g
TWF0aC5taW4ocmVzZXREYXksIGRheXNJbk1vbnRoKHJ5LCBybSkpOwogICAgICAgICAgfQogICAg
ICAgICAgZGF5c1RvUmVzZXQgPSBNYXRoLnJvdW5kKChEYXRlLlVUQyhyeSwgcm0gLSAxLCByZCkg
LSBEYXRlLlVUQyh0eSwgdG0gLSAxLCB0ZCkpIC8gODY0MDAwMDApOwogICAgICAgICAgbmV4dFJl
c2V0U3RyID0gZm10WW1kKHJ5LCBybSwgcmQpOwogICAgICAgIH0KCiAgICAgICAgY29uc3QgcmVz
ZXRCdG4gPSAkKCcjZ290by1zZXR0aW5ncy1idG4nKTsKICAgICAgICByZXNldEJ0bi50ZXh0Q29u
dGVudCA9IGRheXNUb1Jlc2V0ICE9PSBudWxsID8gYOWJqeS9mSAke2RheXNUb1Jlc2V0fSDlpKnp
h43nva5gIDogJ+i0puWNleS4juiuvue9ric7CiAgICAgICAgcmVzZXRCdG4udGl0bGUgPSBuZXh0
UmVzZXRTdHIKICAgICAgICAgID8gYOS4i+asoemHjee9ru+8miR7bmV4dFJlc2V0U3Ryfe+8iFVU
Qys477yM5q+P5pyIICR7cmVzZXREYXl9IOaXpe+8icK3IOW9k+WJjeWRqOacn++8miR7dHJhZmZp
Y01vbnRofSDCtyDngrnlh7vliY3lvoDotKbljZXkuI7orr7nva5gCiAgICAgICAgICA6IGDmr4/m
nIggJHtyZXNldERheX0g5pel77yIVVRDKzjvvInph43nva4gwrcg54K55Ye75YmN5b6A6LSm5Y2V
5LiO6K6+572uYDsKCiAgICAgICAgY29uc3QgcmluZ0NpcmMgPSAyICogTWF0aC5QSSAqIDQ4Owog
ICAgICAgIGNvbnN0IHJpbmdFbCA9ICQoJyNzZXJ2ZXItcXVvdGEtcmluZycpOwogICAgICAgIHJp
bmdFbC5zZXRBdHRyaWJ1dGUoJ3N0cm9rZS1kYXNoYXJyYXknLCByaW5nQ2lyYy50b0ZpeGVkKDIp
KTsKICAgICAgICBpZiAoc3J2UGN0IDw9IDApIHsKICAgICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1
dGUoJ3N0cm9rZS1kYXNob2Zmc2V0JywgcmluZ0NpcmMudG9GaXhlZCgyKSk7CiAgICAgICAgICBy
aW5nRWwuc3R5bGUub3BhY2l0eSA9ICcwJzsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgcmlu
Z0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tlLWRhc2hvZmZzZXQnLCAocmluZ0NpcmMgKiAoMSAtIHNy
dlBjdCAvIDEwMCkpLnRvRml4ZWQoMikpOwogICAgICAgICAgcmluZ0VsLnN0eWxlLm9wYWNpdHkg
PSAnMSc7CiAgICAgICAgfQogICAgICAgIHJpbmdFbC5zZXRBdHRyaWJ1dGUoJ2NsYXNzJywgYGRv
bnV0LWFyYyR7c3J2UGN0ID49IDEwMCA/ICcgZGFuZ2VyJyA6IHNydlBjdCA+PSA4MCA/ICcgd2Fy
bicgOiAnJ31gKTsKCiAgICAgICAgJCgnI3NlcnZlci1xdW90YS1wY3QnKS50ZXh0Q29udGVudCA9
IGAke3NydlBjdC50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNzZXJ2ZXItcXVvdGEnKS50ZXh0
Q29udGVudCA9IGZvcm1hdEJ5dGVzKHNydlRvdGFsKTsKICAgICAgICAkKCcjdG90YWwtdXNlZCcp
LnRleHRDb250ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2VXNlZCk7CiAgICAgICAgJCgnI3NlcnZlci11
cGRvd24nKS50ZXh0Q29udGVudCA9IGAke2Zvcm1hdEJ5dGVzKHRvdGFscy51cGxvYWRfYnl0ZXMp
fSAvICR7Zm9ybWF0Qnl0ZXModG90YWxzLmRvd25sb2FkX2J5dGVzKX1gOwogICAgICAgIGNvbnN0
IHJlbUVsID0gJCgnI3NlcnZlci1yZW1haW5pbmcnKTsKICAgICAgICByZW1FbC50ZXh0Q29udGVu
dCA9IGZvcm1hdEJ5dGVzKHNydlJlbSk7CiAgICAgICAgcmVtRWwuY2xhc3NOYW1lID0gc3J2UmVt
IDw9IDAgPyAnZGFuZ2VyJyA6ICdnb29kJzsKCiAgICAgICAgLyogU2V0dGluZ3MgJiBRb1MgdGFi
IGh5ZHJhdGlvbiAob25seSB3aGVuIG5vdCBkaXJ0eSkgKi8KICAgICAgICAkKCcjc2V0dGluZ3Mt
Y3ljbGUtbm90ZScpLnRleHRDb250ZW50ID0gYOW9k+WJjeWRqOacn++8miR7dHJhZmZpY01vbnRo
fe+8iFVUQys477yJYDsKICAgICAgICBpZiAoIXN0YXRlLnNldHRpbmdzRGlydHkpIHsKICAgICAg
ICAgICQoJyNzZXQtcXVvdGEtdGInKS52YWx1ZSA9IGRhdGEuc2VydmVyX21vbnRobHlfcXVvdGFf
dGIgPz8gNDsKICAgICAgICAgICQoJyNzZXQtcmVzZXQtZGF5JykudmFsdWUgPSByZXNldERheTsK
ICAgICAgICAgIHN0YXRlLmF1dG9EaXNhYmxlID0gQm9vbGVhbihkYXRhLmF1dG9fZGlzYWJsZV9v
dmVyX3F1b3RhKTsKICAgICAgICAgIHN5bmNBdXRvRGlzYWJsZVN3aXRjaCgpOwogICAgICAgICAg
c3RhdGUuc2V0dGluZ3NIeWRyYXRlZCA9IHRydWU7CiAgICAgICAgfQogICAgICAgIGlmICghc3Rh
dGUucW9zRGlydHkpIHsKICAgICAgICAgIGlmIChkYXRhLnFvc19lbmFibGVkICE9PSB1bmRlZmlu
ZWQpIHN0YXRlLnFvc0VuYWJsZWQgPSBCb29sZWFuKGRhdGEucW9zX2VuYWJsZWQpOwogICAgICAg
ICAgaWYgKGRhdGEucW9zX3RvdGFsX21icHMgIT09IHVuZGVmaW5lZCkgc3RhdGUucW9zVG90YWxN
YnBzID0gTnVtYmVyKGRhdGEucW9zX3RvdGFsX21icHMpIHx8IDUwMDsKICAgICAgICAgIGlmIChk
YXRhLnFvc19wcm9maWxlICYmIFFPU19QUk9GSUxFU1tkYXRhLnFvc19wcm9maWxlXSkgewogICAg
ICAgICAgICBzdGF0ZS5xb3NQcm9maWxlID0gZGF0YS5xb3NfcHJvZmlsZTsKICAgICAgICAgIH0K
ICAgICAgICAgIGlmIChkYXRhLnFvc193ZWlnaHRzICYmIHR5cGVvZiBkYXRhLnFvc193ZWlnaHRz
ID09PSAnb2JqZWN0JykgewogICAgICAgICAgICBzdGF0ZS5xb3NXZWlnaHRzID0gewogICAgICAg
ICAgICAgIGFkbWluOiBOdW1iZXIoZGF0YS5xb3Nfd2VpZ2h0cy5hZG1pbiB8fCA0NSksCiAgICAg
ICAgICAgICAgdmlwOiBOdW1iZXIoZGF0YS5xb3Nfd2VpZ2h0cy52aXAgfHwgMzUpLAogICAgICAg
ICAgICAgIHN0YW5kYXJkOiBOdW1iZXIoZGF0YS5xb3Nfd2VpZ2h0cy5zdGFuZGFyZCB8fCAyMCkK
ICAgICAgICAgICAgfTsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGNvbnN0IHAgPSBR
T1NfUFJPRklMRVNbc3RhdGUucW9zUHJvZmlsZV0gfHwgUU9TX1BST0ZJTEVTLmJhbGFuY2VkOwog
ICAgICAgICAgICBzdGF0ZS5xb3NXZWlnaHRzID0geyBhZG1pbjogcC5hZG1pbiwgdmlwOiBwLnZp
cCwgc3RhbmRhcmQ6IHAuc3RhbmRhcmQgfTsKICAgICAgICAgIH0KICAgICAgICAgICQoJyNzZXQt
cW9zLW1icHMnKS52YWx1ZSA9IHN0YXRlLnFvc1RvdGFsTWJwczsKICAgICAgICAgIHN5bmNRb3NT
d2l0Y2goKTsKICAgICAgICAgIHN5bmNRb3NQcm9maWxlQnV0dG9ucygpOwogICAgICAgIH0KICAg
ICAgICBzeW5jUW9zVmlzdWFscygpOwoKICAgICAgICBjb25zdCBuZiA9IChkYXRhLm5pZ2h0X2Zy
ZWUgJiYgdHlwZW9mIGRhdGEubmlnaHRfZnJlZSA9PT0gJ29iamVjdCcpID8gZGF0YS5uaWdodF9m
cmVlIDogbnVsbDsKICAgICAgICBpZiAobmYpIHsKICAgICAgICAgIHN0YXRlLm5pZ2h0RnJlZUFj
dGl2ZU5vdyA9IEJvb2xlYW4obmYuYWN0aXZlX25vdyk7CiAgICAgICAgICBzdGF0ZS5uaWdodEZy
ZWVFZmZlY3RpdmVTdGFydCA9IG5mLmVmZmVjdGl2ZV9zdGFydCB8fCAnMDA6MDEnOwogICAgICAg
ICAgc3RhdGUubmlnaHRGcmVlRWZmZWN0aXZlRW5kID0gbmYuZWZmZWN0aXZlX2VuZCB8fCAnMDQ6
NTcnOwogICAgICAgICAgaWYgKCFzdGF0ZS5uaWdodEZyZWVEaXJ0eSkgewogICAgICAgICAgICBz
dGF0ZS5uaWdodEZyZWVFbmFibGVkID0gQm9vbGVhbihuZi5lbmFibGVkKTsKICAgICAgICAgICAg
c3RhdGUubmlnaHRGcmVlU3RhcnQgPSBuZi5zdGFydF90aW1lIHx8ICcwMDowMCc7CiAgICAgICAg
ICAgIHN0YXRlLm5pZ2h0RnJlZUVuZCA9IG5mLmVuZF90aW1lIHx8ICcwNTowMCc7CiAgICAgICAg
ICAgICQoJyNzZXQtbmlnaHQtc3RhcnQnKS52YWx1ZSA9IHN0YXRlLm5pZ2h0RnJlZVN0YXJ0Owog
ICAgICAgICAgICAkKCcjc2V0LW5pZ2h0LWVuZCcpLnZhbHVlID0gc3RhdGUubmlnaHRGcmVlRW5k
OwogICAgICAgICAgICBzeW5jTmlnaHRGcmVlU3dpdGNoKCk7CiAgICAgICAgICB9CiAgICAgICAg
fQogICAgICAgIHN5bmNOaWdodEZyZWVWaXN1YWxzKCk7CgogICAgICAgIC8qIFVzZXJzIHNlY3Rp
b24gKi8KICAgICAgICBzeW5jSGlzdG9yeVVzZXJPcHRpb25zKCk7CiAgICAgICAgY29uc3Qgc2ln
ID0gYCR7c3RhdGUudG9kYXlDbn06OiR7c3RhdGUucHJpb3JpdHlGaWx0ZXJ9OjpgICsgc3RhdGUu
dXNlcnMubWFwKHUgPT4gWwogICAgICAgICAgdS51c2VybmFtZSwgdS5pc19hZG1pbiA/IDEgOiAw
LCB1LmVuYWJsZWQgPyAxIDogMCwgdS5kaXNhYmxlZF9yZWFzb24gfHwgJycsCiAgICAgICAgICB1
Lm5vdGUgfHwgJycsIHUuZXhwaXJlc19hdCB8fCAnJywgdS5zdWJfbW9kZSB8fCAnY2FtcHVzJywg
dS5wcmlvcml0eSB8fCAnc3RhbmRhcmQnLAogICAgICAgICAgKHUuYXNzaWduZWRfaXBzIHx8IFtd
KS5qb2luKCcsJyksIHUuZG93bl9tYnBzIHx8IDAsIHUudXBfbWJwcyB8fCAwLAogICAgICAgICAg
dS5oeXN0ZXJpYTJfcG9ydCwgdS50dWljX3BvcnQgfHwgJycsIHUudXNlc19zZXJ2ZXJfcXVvdGEg
PyAxIDogMAogICAgICAgIF0uam9pbignOicpKS5qb2luKCd8Jyk7CgogICAgICAgIGlmIChzaWcg
IT09IHN0YXRlLnNpZ25hdHVyZSkgewogICAgICAgICAgc3RhdGUuc2lnbmF0dXJlID0gc2lnOwog
ICAgICAgICAgcmVuZGVyVXNlcnMoKTsKICAgICAgICB9CgogICAgICAgIHN0YXRlLnVzZXJzLmZv
ckVhY2godSA9PiB7CiAgICAgICAgICBjb25zdCBlc2NOYW1lID0gQ1NTLmVzY2FwZSh1LnVzZXJu
YW1lKTsKICAgICAgICAgIGlmICh1LmlzX2FkbWluKSB7CiAgICAgICAgICAgIGNvbnN0IGFkbWlu
Q2FyZCA9IGFkbWluWm9uZS5xdWVyeVNlbGVjdG9yKGBbZGF0YS1hZG1pbi11c2VyPSIke2VzY05h
bWV9Il1gKTsKICAgICAgICAgICAgaWYgKGFkbWluQ2FyZCkgZmlsbFVzZXJOb2RlKGFkbWluQ2Fy
ZCwgdSk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBjb25zdCBjYXJkID0gY2FyZHNC
b3gucXVlcnlTZWxlY3RvcihgW2RhdGEtY2FyZC11c2VyPSIke2VzY05hbWV9Il1gKTsKICAgICAg
ICAgICAgaWYgKGNhcmQpIGZpbGxVc2VyTm9kZShjYXJkLCB1KTsKICAgICAgICAgICAgY29uc3Qg
cm93ID0gdGFibGVCb2R5LnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLXJvdy11c2VyPSIke2VzY05hbWV9
Il1gKTsKICAgICAgICAgICAgaWYgKHJvdykgZmlsbFVzZXJOb2RlKHJvdywgdSk7CiAgICAgICAg
ICB9CiAgICAgICAgfSk7CgogICAgICAgIGNvbnN0IGRyU2lnID0gc3RhdGUudXNlcnMubWFwKHUg
PT4gYCR7dS51c2VybmFtZX06JHsodS5kaXJlY3RfcnVsZV9ncm91cHMgfHwgW10pLmpvaW4oJywn
KX1gKS5qb2luKCd8Jyk7CiAgICAgICAgaWYgKGRyU2lnICE9PSBzdGF0ZS51c2Vyc0RpcmVjdFNp
ZykgewogICAgICAgICAgc3RhdGUudXNlcnNEaXJlY3RTaWcgPSBkclNpZzsKICAgICAgICAgIGlm
IChzdGF0ZS5hY3RpdmVUYWIgPT09ICdydWxlcycgJiYgc3RhdGUuZHJMb2FkZWQpIHJlbmRlckRp
cmVjdFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBsb2Fk
KHNob3dFcnJvciA9IHRydWUpIHsKICAgICAgICBpZiAoc3RhdGUubG9hZGluZykgcmV0dXJuOwog
ICAgICAgIHN0YXRlLmxvYWRpbmcgPSB0cnVlOwogICAgICAgIHRyeSB7CiAgICAgICAgICBjb25z
dCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL3VzZXJzJyk7CiAgICAgICAgICBzZXRFcnJvcignJyk7
CiAgICAgICAgICByZW5kZXIoZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAg
ICBpZiAoc2hvd0Vycm9yKSBzZXRFcnJvcihlcnIubWVzc2FnZSk7CiAgICAgICAgfSBmaW5hbGx5
IHsKICAgICAgICAgIHN0YXRlLmxvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAg
ICAgIGNvbnN0IHNsZWVwID0gbXMgPT4gbmV3IFByb21pc2UocmVzb2x2ZSA9PiBzZXRUaW1lb3V0
KHJlc29sdmUsIG1zKSk7CgogICAgICBhc3luYyBmdW5jdGlvbiBzbW9vdGhDbG9zZURpYWxvZyhk
bGcpIHsKICAgICAgICBpZiAoIWRsZyB8fCAhZGxnLm9wZW4pIHJldHVybjsKICAgICAgICBkbGcu
Y2xhc3NMaXN0LmFkZCgnZGxnLWNsb3NpbmcnKTsKICAgICAgICBhd2FpdCBzbGVlcCgxOTApOwog
ICAgICAgIGRsZy5jbGFzc0xpc3QucmVtb3ZlKCdkbGctY2xvc2luZycpOwogICAgICAgIGlmIChk
bGcub3BlbikgZGxnLmNsb3NlKCk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNob3dBc3luY092
ZXJsYXkoY29udGFpbmVyKSB7CiAgICAgICAgaWYgKCFjb250YWluZXIpIHJldHVybiBudWxsOwog
ICAgICAgIGNvbnN0IG9sZCA9IGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yKCc6c2NvcGUgPiAuYXN5
bmMtb3ZlcmxheScpOwogICAgICAgIGlmIChvbGQpIG9sZC5yZW1vdmUoKTsKICAgICAgICBjb25z
dCBlbCA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICAgIGVsLmNsYXNzTmFt
ZSA9ICdhc3luYy1vdmVybGF5JzsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtbGl2ZScs
ICdwb2xpdGUnKTsKICAgICAgICBlbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtYnVzeScsICd0cnVlJyk7
CiAgICAgICAgZWwuaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImFzeW5jLXNwaW5uZXIiIGFyaWEt
bGFiZWw9IuWkhOeQhuS4rSI+PC9kaXY+JzsKICAgICAgICBpZiAoY29udGFpbmVyLnNjcm9sbEhl
aWdodCA+IGNvbnRhaW5lci5jbGllbnRIZWlnaHQpIHsKICAgICAgICAgIGVsLnN0eWxlLnRvcCA9
IGAke2NvbnRhaW5lci5zY3JvbGxUb3B9cHhgOwogICAgICAgICAgZWwuc3R5bGUuaGVpZ2h0ID0g
YCR7Y29udGFpbmVyLmNsaWVudEhlaWdodH1weGA7CiAgICAgICAgICBlbC5zdHlsZS5ib3R0b20g
PSAnYXV0byc7CiAgICAgICAgICBjb250YWluZXIuZGF0YXNldC5wcmV2T3ZlcmZsb3dZID0gY29u
dGFpbmVyLnN0eWxlLm92ZXJmbG93WSB8fCAnJzsKICAgICAgICAgIGNvbnRhaW5lci5zdHlsZS5v
dmVyZmxvd1kgPSAnaGlkZGVuJzsKICAgICAgICB9CiAgICAgICAgY29udGFpbmVyLmFwcGVuZENo
aWxkKGVsKTsKICAgICAgICByZXF1ZXN0QW5pbWF0aW9uRnJhbWUoKCkgPT4gZWwuY2xhc3NMaXN0
LmFkZCgnc2hvdycpKTsKICAgICAgICByZXR1cm4gZWw7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9u
IG1hcmtPdmVybGF5U3VjY2VzcyhvdmVybGF5RWwpIHsKICAgICAgICBpZiAoIW92ZXJsYXlFbCkg
cmV0dXJuOwogICAgICAgIG92ZXJsYXlFbC5zZXRBdHRyaWJ1dGUoJ2FyaWEtYnVzeScsICdmYWxz
ZScpOwogICAgICAgIG92ZXJsYXlFbC5pbm5lckhUTUwgPSAnPGRpdiBjbGFzcz0iYXN5bmMtY2hl
Y2siIGFyaWEtbGFiZWw9IuW3suWujOaIkCI+PHN2ZyB2aWV3Qm94PSIwIDAgMjQgMjQiIGZpbGw9
Im5vbmUiIHN0cm9rZT0iY3VycmVudENvbG9yIiBzdHJva2Utd2lkdGg9IjIuOCIgc3Ryb2tlLWxp
bmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIj48cGF0aCBkPSJNNSAxM2w0IDRM
MTkgNyIvPjwvc3ZnPjwvZGl2Pic7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbW92ZUFzeW5j
T3ZlcmxheShvdmVybGF5RWwsIGNvbnRhaW5lciwgc2hha2UgPSBmYWxzZSkgewogICAgICAgIGlm
IChvdmVybGF5RWwpIG92ZXJsYXlFbC5yZW1vdmUoKTsKICAgICAgICBpZiAoY29udGFpbmVyICYm
ICdwcmV2T3ZlcmZsb3dZJyBpbiBjb250YWluZXIuZGF0YXNldCkgewogICAgICAgICAgY29udGFp
bmVyLnN0eWxlLm92ZXJmbG93WSA9IGNvbnRhaW5lci5kYXRhc2V0LnByZXZPdmVyZmxvd1k7CiAg
ICAgICAgICBkZWxldGUgY29udGFpbmVyLmRhdGFzZXQucHJldk92ZXJmbG93WTsKICAgICAgICB9
CiAgICAgICAgaWYgKHNoYWtlICYmIGNvbnRhaW5lcikgewogICAgICAgICAgY29udGFpbmVyLmNs
YXNzTGlzdC5yZW1vdmUoJ2RsZy1zaGFrZScpOwogICAgICAgICAgdm9pZCBjb250YWluZXIub2Zm
c2V0V2lkdGg7CiAgICAgICAgICBjb250YWluZXIuY2xhc3NMaXN0LmFkZCgnZGxnLXNoYWtlJyk7
CiAgICAgICAgICBzZXRUaW1lb3V0KCgpID0+IGNvbnRhaW5lci5jbGFzc0xpc3QucmVtb3ZlKCdk
bGctc2hha2UnKSwgMzUwKTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9u
IG11dGF0ZShwYXRoLCBtZXRob2QsIGJvZHksIHN1Y2Nlc3NNc2csIG9wdHMgPSB7fSkgewogICAg
ICAgIGlmIChzdGF0ZS5idXN5KSByZXR1cm4gbnVsbDsKICAgICAgICBzdGF0ZS5idXN5ID0gdHJ1
ZTsKICAgICAgICBjb25zdCBidG4gPSBvcHRzLmJ0biB8fCBudWxsOwogICAgICAgIGNvbnN0IHBy
ZXZUZXh0ID0gYnRuID8gYnRuLnRleHRDb250ZW50IDogJyc7CiAgICAgICAgaWYgKGJ0bikgewog
ICAgICAgICAgYnRuLmRpc2FibGVkID0gdHJ1ZTsKICAgICAgICAgIGlmIChvcHRzLmxvYWRpbmdU
ZXh0KSBidG4udGV4dENvbnRlbnQgPSBvcHRzLmxvYWRpbmdUZXh0OwogICAgICAgIH0KICAgICAg
ICBjb25zdCBvdmVybGF5ID0gb3B0cy5vdmVybGF5Q29udGFpbmVyCiAgICAgICAgICA/IHNob3dB
c3luY092ZXJsYXkob3B0cy5vdmVybGF5Q29udGFpbmVyLCBvcHRzLmxvYWRpbmdUaXRsZSB8fCBv
cHRzLmxvYWRpbmdUZXh0IHx8ICflpITnkIbkuK3igKYnLCBvcHRzLmxvYWRpbmdTdWIgfHwgJycp
CiAgICAgICAgICA6IG51bGw7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IHJlcyA9IGF3
YWl0IHJlcXVlc3QocGF0aCwgewogICAgICAgICAgICBtZXRob2QsCiAgICAgICAgICAgIGJvZHk6
IGJvZHkgPT09IHVuZGVmaW5lZCA/IHVuZGVmaW5lZCA6IEpTT04uc3RyaW5naWZ5KGJvZHkpCiAg
ICAgICAgICB9KTsKICAgICAgICAgIGNvbnN0IHJlc3VsdCA9IHJlcyB8fCB7IG9rOiB0cnVlIH07
CiAgICAgICAgICBpZiAob3ZlcmxheSkgewogICAgICAgICAgICBtYXJrT3ZlcmxheVN1Y2Nlc3Mo
b3ZlcmxheSwgb3B0cy5zdWNjZXNzVGl0bGUgfHwgJ+aTjeS9nOWujOaIkCcsIG9wdHMuc3VjY2Vz
c1N1YiB8fCAnJyk7CiAgICAgICAgICAgIGF3YWl0IHNsZWVwKDQ1MCk7CiAgICAgICAgICB9CiAg
ICAgICAgICBpZiAodHlwZW9mIG9wdHMub25TdWNjZXNzID09PSAnZnVuY3Rpb24nKSB7CiAgICAg
ICAgICAgIGF3YWl0IG9wdHMub25TdWNjZXNzKHJlc3VsdCk7CiAgICAgICAgICB9CiAgICAgICAg
ICByZW1vdmVBc3luY092ZXJsYXkob3ZlcmxheSwgb3B0cy5vdmVybGF5Q29udGFpbmVyLCBmYWxz
ZSk7CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAg
ICBhd2FpdCBsb2FkKHRydWUpOwogICAgICAgICAgcmV0dXJuIHJlc3VsdDsKICAgICAgICB9IGNh
dGNoIChlcnIpIHsKICAgICAgICAgIHJlbW92ZUFzeW5jT3ZlcmxheShvdmVybGF5LCBvcHRzLm92
ZXJsYXlDb250YWluZXIsIHRydWUpOwogICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUp
OwogICAgICAgICAgcmV0dXJuIG51bGw7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0
YXRlLmJ1c3kgPSBmYWxzZTsKICAgICAgICAgIGlmIChidG4pIHsKICAgICAgICAgICAgYnRuLmRp
c2FibGVkID0gZmFsc2U7CiAgICAgICAgICAgIGJ0bi50ZXh0Q29udGVudCA9IHByZXZUZXh0Owog
ICAgICAgICAgfQogICAgICAgIH0KICAgICAgfQoKICAgICAgLyogVmlldyBNb2RlICYgUHJpb3Jp
dHkgRmlsdGVyICovCiAgICAgIGZ1bmN0aW9uIHNldFZpZXdNb2RlKG1vZGUpIHsKICAgICAgICBz
dGF0ZS52aWV3TW9kZSA9IG1vZGU7CiAgICAgICAgY2FyZHNCb3guc3R5bGUuZGlzcGxheSA9IG1v
ZGUgPT09ICdjYXJkJyA/ICdncmlkJyA6ICdub25lJzsKICAgICAgICB0YWJsZUJveC5zdHlsZS5k
aXNwbGF5ID0gbW9kZSA9PT0gJ3RhYmxlJyA/ICdibG9jaycgOiAnbm9uZSc7CiAgICAgICAgJCgn
I21vZGUtY2FyZCcpLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIG1vZGUgPT09ICdjYXJkJyk7
CiAgICAgICAgJCgnI21vZGUtdGFibGUnKS5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBtb2Rl
ID09PSAndGFibGUnKTsKICAgICAgfQogICAgICAkKCcjbW9kZS1jYXJkJykuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCAoKSA9PiBzZXRWaWV3TW9kZSgnY2FyZCcpKTsKICAgICAgJCgnI21vZGUt
dGFibGUnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHNldFZpZXdNb2RlKCd0YWJs
ZScpKTsKCiAgICAgICQoJyNwcmlvLWZpbHRlcicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
ZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uW2RhdGEt
cHJpb10nKTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIHN0YXRlLnByaW9yaXR5
RmlsdGVyID0gYnRuLmRhdGFzZXQucHJpbyB8fCAnYWxsJzsKICAgICAgICAkJCgnI3ByaW8tZmls
dGVyIGJ1dHRvbicpLmZvckVhY2goYiA9PiBiLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIGIg
PT09IGJ0bikpOwogICAgICAgIHN0YXRlLnNpZ25hdHVyZSA9ICcnOwogICAgICAgIHJlbmRlclVz
ZXJzKCk7CiAgICAgICAgc3RhdGUudXNlcnMuZm9yRWFjaCh1ID0+IHsKICAgICAgICAgIGNvbnN0
IGVzY05hbWUgPSBDU1MuZXNjYXBlKHUudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHUuaXNfYWRt
aW4pIHsKICAgICAgICAgICAgY29uc3QgYWRtaW5DYXJkID0gYWRtaW5ab25lLnF1ZXJ5U2VsZWN0
b3IoYFtkYXRhLWFkbWluLXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAoYWRt
aW5DYXJkKSBmaWxsVXNlck5vZGUoYWRtaW5DYXJkLCB1KTsKICAgICAgICAgIH0gZWxzZSB7CiAg
ICAgICAgICAgIGNvbnN0IGNhcmQgPSBjYXJkc0JveC5xdWVyeVNlbGVjdG9yKGBbZGF0YS1jYXJk
LXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAoY2FyZCkgZmlsbFVzZXJOb2Rl
KGNhcmQsIHUpOwogICAgICAgICAgICBjb25zdCByb3cgPSB0YWJsZUJvZHkucXVlcnlTZWxlY3Rv
cihgW2RhdGEtcm93LXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAocm93KSBm
aWxsVXNlck5vZGUocm93LCB1KTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgfSk7Cgog
ICAgICAvKiBNYW5hZ2UgRHJhd2VyICovCiAgICAgIGZ1bmN0aW9uIG9wZW5EcmF3ZXIodXNlcikg
ewogICAgICAgIGNvbnN0IGlzQWRtaW4gPSBCb29sZWFuKHVzZXIuaXNfYWRtaW4pOwogICAgICAg
IGNvbnN0IGRpc3BsYXlOb3RlID0gdXNlci5ub3RlIHx8IChpc0FkbWluID8gJ+euoeeQhuWRmCcg
OiAnJyk7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNlciA9IHVzZXIudXNlcm5hbWU7CiAgICAgICAg
JCgnI2QtbmFtZScpLnRleHRDb250ZW50ID0gZGlzcGxheU5vdGUgPyBkaXNwbGF5Tm90ZSA6IHVz
ZXIudXNlcm5hbWU7CiAgICAgICAgJCgnI2Qtcm9sZScpLnRleHRDb250ZW50ID0gZGlzcGxheU5v
dGUKICAgICAgICAgID8gYCR7dXNlci51c2VybmFtZX0gwrcgJHtpc0FkbWluID8gJ+euoeeQhuWR
mCcgOiAn5pmu6YCa55So5oi3J30gwrcgJHtwb3J0c1RleHQodXNlcil9YAogICAgICAgICAgOiBg
JHtpc0FkbWluID8gJ+euoeeQhuWRmCcgOiAn5pmu6YCa55So5oi3J30gwrcgJHtwb3J0c1RleHQo
dXNlcil9YDsKICAgICAgICAkKCcjZC1ub3RlJykudmFsdWUgPSBkaXNwbGF5Tm90ZTsKICAgICAg
ICAkKCcjZC1tb2RlJykudmFsdWUgPSB1c2VyLnN1Yl9tb2RlID09PSAnbm9ybWFsJyA/ICdub3Jt
YWwnIDogJ2NhbXB1cyc7CgogICAgICAgICQoJyNkLWFkbWluLW5vdGljZScpLnN0eWxlLmRpc3Bs
YXkgPSBpc0FkbWluID8gJ2Jsb2NrJyA6ICdub25lJzsKICAgICAgICAkKCcjZC1xdW90YS1maWVs
ZCcpLnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAgICAgICQo
JyNkLXByaW9yaXR5LWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScgOiAn
ZmxleCc7CiAgICAgICAgJCgnI2QtZXhwLWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4g
PyAnbm9uZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2Qtc3BlZWQtZmllbGQnKS5zdHlsZS5kaXNw
bGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1pcC1maWVsZCcp
LnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAgICAgICQoJyNk
LWRhbmdlci16b25lJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScgOiAnZ3JpZCc7
CiAgICAgICAgJCgnI2QtcXVvdGEnKS5yZXF1aXJlZCA9ICFpc0FkbWluOwoKICAgICAgICBpZiAo
IWlzQWRtaW4pIHsKICAgICAgICAgICQoJyNkLXF1b3RhJykudmFsdWUgPSB1c2VyLnF1b3RhX2di
ID8/IDA7CiAgICAgICAgICAkKCcjZC1wcmlvcml0eScpLnZhbHVlID0gdXNlci5wcmlvcml0eSA9
PT0gJ3ZpcCcgPyAndmlwJyA6ICdzdGFuZGFyZCc7CiAgICAgICAgICAkKCcjZC1leHAnKS52YWx1
ZSA9IHVzZXIuZXhwaXJlc19hdCB8fCAnJzsKICAgICAgICAgICQoJyNkLWRvd24tbWJwcycpLnZh
bHVlID0gTnVtYmVyKHVzZXIuZG93bl9tYnBzIHx8IDApOwogICAgICAgICAgJCgnI2QtdXAtbWJw
cycpLnZhbHVlID0gTnVtYmVyKHVzZXIudXBfbWJwcyB8fCAwKTsKICAgICAgICAgICQoJyNkLXNw
ZWVkLWhlbHAnKS50ZXh0Q29udGVudCA9IHN0YXRlLnRjU3VwcG9ydGVkCiAgICAgICAgICAgID8g
J0h5c3RlcmlhMiDkuIrkuIvooYzljp/nlJ/noazpmZDpgJ/vvJtUVUlDIOS4i+i9veaWueWQkeW3
suWQr+eUqCBMaW51eCB0YyDnvZHljaHpmZDpgJ/jgIInCiAgICAgICAgICAgIDogJ0h5c3Rlcmlh
MiDkuIrkuIvooYzljp/nlJ/noazpmZDpgJ/vvJvlvZPliY3njq/looPmnKrmo4DmtYvliLAgTGlu
dXggdGPvvIxUVUlDIOaaguS4jemZkOmAn+OAgic7CiAgICAgICAgICByZW5kZXJJcFBpY2tlcigk
KCcjZC1pcC1saXN0JyksIHVzZXIuYXNzaWduZWRfaXBzIHx8IFtdKTsKICAgICAgICAgICQoJyNk
LXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVzZXIuZW5hYmxlZCA/ICflgZznlKjor6XnlKjm
iLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CiAgICAgICAgfQoKICAgICAgICBkcmF3ZXJNYXNrLmNs
YXNzTGlzdC5hZGQoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuY2xhc3NMaXN0LmFkZCgnb3Blbicp
OwogICAgICAgIGRyYXdlci5zZXRBdHRyaWJ1dGUoJ2FyaWEtaGlkZGVuJywgJ2ZhbHNlJyk7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNsb3NlRHJhd2VyKCkgewogICAgICAgIGNsb3NlRGF0ZVBp
Y2tlcigpOwogICAgICAgIHN0YXRlLmRyYXdlclVzZXIgPSBudWxsOwogICAgICAgIGRyYXdlck1h
c2suY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRyYXdlci5jbGFzc0xpc3QucmVt
b3ZlKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1oaWRkZW4nLCAn
dHJ1ZScpOwogICAgICB9CgogICAgICAvKiBDdXN0b20gMy1TdGVwIENhbGVuZGFyIFBpY2tlciAo
WWVhciAyMDI1LTk5OTkgLT4gTW9udGggLT4gRGF5KSAqLwogICAgICBjb25zdCBEUF9NSU5fWUVB
UiA9IDIwMjU7CiAgICAgIGNvbnN0IERQX01BWF9ZRUFSID0gOTk5OTsKICAgICAgY29uc3QgZHBN
YXNrID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAgIGRwTWFzay5jbGFzc05h
bWUgPSAnZHAtbWFzayc7CiAgICAgIGNvbnN0IGRwRWwgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50
KCdkaXYnKTsKICAgICAgZHBFbC5jbGFzc05hbWUgPSAnZHAtcG9wb3Zlcic7CiAgICAgIGRwRWwu
c2V0QXR0cmlidXRlKCdyb2xlJywgJ2RpYWxvZycpOwogICAgICBkcEVsLnNldEF0dHJpYnV0ZSgn
YXJpYS1sYWJlbCcsICfpgInmi6nliLDmnJ/ml6XmnJ8nKTsKICAgICAgY29uc3QgZHAgPSB7IG9w
ZW46IGZhbHNlLCB0YXJnZXQ6IG51bGwsIG1vZGU6ICdkYXknLCB2aWV3WWVhcjogMjAyNSwgdmll
d01vbnRoOiAxLCB5ZWFyUGFnZVN0YXJ0OiAyMDI1IH07CgogICAgICBmdW5jdGlvbiBwYXJzZVlt
ZFBhcnRzKHN0cikgewogICAgICAgIGNvbnN0IG0gPSAvXihcZHs0fSktKFxkezJ9KS0oXGR7Mn0p
JC8uZXhlYyhzdHIgfHwgJycpOwogICAgICAgIGlmICghbSkgcmV0dXJuIG51bGw7CiAgICAgICAg
cmV0dXJuIFtOdW1iZXIobVsxXSksIE51bWJlcihtWzJdKSwgTnVtYmVyKG1bM10pXTsKICAgICAg
fQogICAgICBmdW5jdGlvbiBmbXRZbWQoeSwgbSwgZCkgewogICAgICAgIHJldHVybiBgJHtTdHJp
bmcoeSkucGFkU3RhcnQoNCwgJzAnKX0tJHtTdHJpbmcobSkucGFkU3RhcnQoMiwgJzAnKX0tJHtT
dHJpbmcoZCkucGFkU3RhcnQoMiwgJzAnKX1gOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGRheXNJ
bk1vbnRoKHksIG0pIHsKICAgICAgICByZXR1cm4gbmV3IERhdGUoRGF0ZS5VVEMoeSwgbSwgMCkp
LmdldFVUQ0RhdGUoKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBhZGREYXlzQ2xhbXBlZCh5bWQs
IGRlbHRhRGF5cykgewogICAgICAgIGNvbnN0IHBhcnRzID0gcGFyc2VZbWRQYXJ0cyh5bWQpOwog
ICAgICAgIGlmICghcGFydHMpIHJldHVybiB5bWQ7CiAgICAgICAgY29uc3QgZHQgPSBuZXcgRGF0
ZShEYXRlLlVUQyhwYXJ0c1swXSwgcGFydHNbMV0gLSAxLCBwYXJ0c1syXSArIGRlbHRhRGF5cykp
OwogICAgICAgIGlmIChkdC5nZXRVVENGdWxsWWVhcigpID4gRFBfTUFYX1lFQVIpIHJldHVybiAn
OTk5OS0xMi0zMSc7CiAgICAgICAgcmV0dXJuIGZtdFltZChkdC5nZXRVVENGdWxsWWVhcigpLCBk
dC5nZXRVVENNb250aCgpICsgMSwgZHQuZ2V0VVRDRGF0ZSgpKTsKICAgICAgfQogICAgICBmdW5j
dGlvbiBhZGRZZWFyc0NsYW1wZWQoeW1kLCBkZWx0YVllYXJzKSB7CiAgICAgICAgY29uc3QgcGFy
dHMgPSBwYXJzZVltZFBhcnRzKHltZCk7CiAgICAgICAgaWYgKCFwYXJ0cykgcmV0dXJuIHltZDsK
ICAgICAgICBjb25zdCBueSA9IHBhcnRzWzBdICsgZGVsdGFZZWFyczsKICAgICAgICBpZiAobnkg
PiBEUF9NQVhfWUVBUikgcmV0dXJuICc5OTk5LTEyLTMxJzsKICAgICAgICBjb25zdCBuZCA9IE1h
dGgubWluKHBhcnRzWzJdLCBkYXlzSW5Nb250aChueSwgcGFydHNbMV0pKTsKICAgICAgICByZXR1
cm4gZm10WW1kKG55LCBwYXJ0c1sxXSwgbmQpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIHllYXJQ
YWdlU3RhcnRGb3IoeWVhcikgewogICAgICAgIGNvbnN0IGNsYW1wZWQgPSBNYXRoLm1heChEUF9N
SU5fWUVBUiwgTWF0aC5taW4oRFBfTUFYX1lFQVIsIHllYXIpKTsKICAgICAgICBjb25zdCBzdGFy
dCA9IERQX01JTl9ZRUFSICsgTWF0aC5mbG9vcigoY2xhbXBlZCAtIERQX01JTl9ZRUFSKSAvIDEy
KSAqIDEyOwogICAgICAgIHJldHVybiBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBzdGFydCk7
CiAgICAgIH0KICAgICAgZnVuY3Rpb24gcG9zaXRpb25EYXRlUGlja2VyKCkgewogICAgICAgIGlm
ICghZHAub3BlbiB8fCAhZHAudGFyZ2V0KSByZXR1cm47CiAgICAgICAgY29uc3QgcmVjdCA9IGRw
LnRhcmdldC5nZXRCb3VuZGluZ0NsaWVudFJlY3QoKTsKICAgICAgICBjb25zdCBwdyA9IDI5NjsK
ICAgICAgICBjb25zdCBwaCA9IGRwRWwub2Zmc2V0SGVpZ2h0IHx8IDMyMDsKICAgICAgICBjb25z
dCBsZWZ0ID0gTWF0aC5tYXgoMTIsIE1hdGgubWluKHdpbmRvdy5pbm5lcldpZHRoIC0gcHcgLSAx
MiwgcmVjdC5sZWZ0KSk7CiAgICAgICAgY29uc3Qgc3BhY2VCZWxvdyA9IHdpbmRvdy5pbm5lckhl
aWdodCAtIHJlY3QuYm90dG9tOwogICAgICAgIGNvbnN0IHRvcCA9IHNwYWNlQmVsb3cgPj0gcGgg
KyAxMAogICAgICAgICAgPyByZWN0LmJvdHRvbSArIDYKICAgICAgICAgIDogTWF0aC5tYXgoMTIs
IHJlY3QudG9wIC0gcGggLSA2KTsKICAgICAgICBkcEVsLnN0eWxlLmxlZnQgPSBgJHtNYXRoLnJv
dW5kKGxlZnQpfXB4YDsKICAgICAgICBkcEVsLnN0eWxlLnRvcCA9IGAke01hdGgucm91bmQodG9w
KX1weGA7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gcmVuZGVyRGF0ZVBpY2tlcigpIHsKICAgICAg
ICBjb25zdCB0b2RheUNuID0gZ2V0VG9kYXlDbigpOwogICAgICAgIGNvbnN0IHRQYXJ0cyA9IHBh
cnNlWW1kUGFydHModG9kYXlDbikgfHwgWzIwMjUsIDEsIDFdOwogICAgICAgIGNvbnN0IFt0WSwg
dE1dID0gdFBhcnRzOwogICAgICAgIGNvbnN0IG1pbkFjdGl2ZVllYXIgPSBNYXRoLm1heChEUF9N
SU5fWUVBUiwgdFkpOwogICAgICAgIGNvbnN0IHNlbFZhbCA9IGRwLnRhcmdldCA/IGRwLnRhcmdl
dC52YWx1ZS50cmltKCkgOiAnJzsKICAgICAgICBjb25zdCBzZWxQYXJ0cyA9IHBhcnNlWW1kUGFy
dHMoc2VsVmFsKTsKICAgICAgICBsZXQgaGVhZEh0bWwgPSAnJzsKICAgICAgICBsZXQgYm9keUh0
bWwgPSAnJzsKCiAgICAgICAgaWYgKGRwLm1vZGUgPT09ICd5ZWFyJykgewogICAgICAgICAgY29u
c3Qgc3RhcnQgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgTWF0aC5taW4oRFBfTUFYX1lFQVIgLSAx
MSwgZHAueWVhclBhZ2VTdGFydCkpOwogICAgICAgICAgZHAueWVhclBhZ2VTdGFydCA9IHN0YXJ0
OwogICAgICAgICAgY29uc3QgZW5kID0gc3RhcnQgKyAxMTsKICAgICAgICAgIGhlYWRIdG1sID0g
YAogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1uYXYtZ3JvdXAiPgogICAgICAgICAgICAgIDxi
dXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InktMTAwIiB0
aXRsZT0i5YmNIDEwMCDlubQiICR7c3RhcnQgPD0gRFBfTUlOX1lFQVIgPyAnZGlzYWJsZWQnIDog
Jyd9PsKrPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieS0xMiIgdGl0bGU9IuS4iuS4gOmhtSIgJHtzdGFydCA8
PSBEUF9NSU5fWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8c3BhbiBjbGFzcz0iZHAtcmFuZ2UtbGFiZWwiPiR7c3RhcnR9
4oCTJHtlbmR9PC9zcGFuPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1uYXYtZ3JvdXAiPgog
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRh
dGEtZHA9InkrMTIiIHRpdGxlPSLkuIvkuIDpobUiICR7ZW5kID49IERQX01BWF9ZRUFSID8gJ2Rp
c2FibGVkJyA6ICcnfT7igLo8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJk
cC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5KzEwMCIgdGl0bGU9IuWQjiAxMDAg
5bm0IiAke2VuZCA+PSBEUF9NQVhfWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+wrs8L2J1dHRvbj4K
ICAgICAgICAgICAgPC9kaXY+YDsKICAgICAgICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAg
ICBmb3IgKGxldCB5ID0gc3RhcnQ7IHkgPD0gZW5kOyB5KyspIHsKICAgICAgICAgICAgY29uc3Qg
ZGlzYWJsZWQgPSB5IDwgdFk7CiAgICAgICAgICAgIGNvbnN0IGlzU2VsID0gc2VsUGFydHMgJiYg
c2VsUGFydHNbMF0gPT09IHk7CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSB5ID09PSB0WTsK
ICAgICAgICAgICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/
ICcgaXMtdG9kYXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJi
dXR0b24iIGRhdGEtZHAteWVhcj0iJHt5fSIgJHtkaXNhYmxlZCA/ICdkaXNhYmxlZCcgOiAnJ30+
JHt5fTwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAgICAgYm9keUh0bWwgPSBgPGRpdiBj
bGFzcz0iZHAtZ3JpZC00eDMiPiR7Y2VsbHMuam9pbignJyl9PC9kaXY+YDsKICAgICAgICB9IGVs
c2UgaWYgKGRwLm1vZGUgPT09ICdtb250aCcpIHsKICAgICAgICAgIGNvbnN0IGNhblByZXZZZWFy
ID0gZHAudmlld1llYXIgPiBtaW5BY3RpdmVZZWFyOwogICAgICAgICAgY29uc3QgY2FuTmV4dFll
YXIgPSBkcC52aWV3WWVhciA8IERQX01BWF9ZRUFSOwogICAgICAgICAgaGVhZEh0bWwgPSBgCiAg
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHA9Im15LXByZXYiIHRpdGxlPSLkuIrkuIDlubQiICR7Y2FuUHJldlllYXIgPyAnJyA6ICdkaXNh
YmxlZCd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC10aXRsZS1i
dG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0idG8teWVhciIgdGl0bGU9IumAieaLqeW5tOS7vSI+
JHtkcC52aWV3WWVhcn3lubQ8L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAt
aWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibXktbmV4dCIgdGl0bGU9IuS4i+S4gOW5
tCIgJHtjYW5OZXh0WWVhciA/ICcnIDogJ2Rpc2FibGVkJ30+4oC6PC9idXR0b24+YDsKICAgICAg
ICAgIGNvbnN0IGNlbGxzID0gW107CiAgICAgICAgICBmb3IgKGxldCBtID0gMTsgbSA8PSAxMjsg
bSsrKSB7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0gZHAudmlld1llYXIgPCB0WSB8fCAo
ZHAudmlld1llYXIgPT09IHRZICYmIG0gPCB0TSk7CiAgICAgICAgICAgIGNvbnN0IGlzU2VsID0g
c2VsUGFydHMgJiYgc2VsUGFydHNbMF0gPT09IGRwLnZpZXdZZWFyICYmIHNlbFBhcnRzWzFdID09
PSBtOwogICAgICAgICAgICBjb25zdCBpc1RvZGF5ID0gZHAudmlld1llYXIgPT09IHRZICYmIG0g
PT09IHRNOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJkcC1jZWxsJHtp
c1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3RlZCcgOiAnJ30i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1tb250aD0iJHttfSIgJHtkaXNhYmxlZCA/ICdkaXNhYmxl
ZCcgOiAnJ30+JHttfeaciDwvYnV0dG9uPmApOwogICAgICAgICAgfQogICAgICAgICAgYm9keUh0
bWwgPSBgPGRpdiBjbGFzcz0iZHAtZ3JpZC00eDMiPiR7Y2VsbHMuam9pbignJyl9PC9kaXY+YDsK
ICAgICAgICB9IGVsc2UgewogICAgICAgICAgY29uc3QgYXRNaW5Nb250aCA9IGRwLnZpZXdZZWFy
IDwgdFkgfHwgKGRwLnZpZXdZZWFyID09PSB0WSAmJiBkcC52aWV3TW9udGggPD0gdE0pIHx8IChk
cC52aWV3WWVhciA8PSBEUF9NSU5fWUVBUiAmJiBkcC52aWV3TW9udGggPD0gMSk7CiAgICAgICAg
ICBjb25zdCBhdE1heE1vbnRoID0gZHAudmlld1llYXIgPj0gRFBfTUFYX1lFQVIgJiYgZHAudmll
d01vbnRoID49IDEyOwogICAgICAgICAgaGVhZEh0bWwgPSBgCiAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0tcHJldiIgdGl0bGU9
IuS4iuS4quaciCIgJHthdE1pbk1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8L2J1dHRvbj4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtdGl0bGUtZ3JvdXAiPgogICAgICAgICAgICAgIDxi
dXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ0by15ZWFy
IiB0aXRsZT0i6YCJ5oup5bm05Lu9Ij4ke2RwLnZpZXdZZWFyfeW5tDwvYnV0dG9uPgogICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRw
PSJ0by1tb250aCIgdGl0bGU9IumAieaLqeaciOS7vSI+JHtkcC52aWV3TW9udGh95pyIPC9idXR0
b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29u
LWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJtLW5leHQiIHRpdGxlPSLkuIvkuKrmnIgiICR7
YXRNYXhNb250aCA/ICdkaXNhYmxlZCcgOiAnJ30+4oC6PC9idXR0b24+YDsKICAgICAgICAgIGNv
bnN0IGZpcnN0RGF5ID0gbmV3IERhdGUoRGF0ZS5VVEMoZHAudmlld1llYXIsIGRwLnZpZXdNb250
aCAtIDEsIDEpKS5nZXRVVENEYXkoKTsKICAgICAgICAgIGNvbnN0IHRvdGFsRGF5cyA9IGRheXNJ
bk1vbnRoKGRwLnZpZXdZZWFyLCBkcC52aWV3TW9udGgpOwogICAgICAgICAgY29uc3QgY2VsbHMg
PSBbXTsKICAgICAgICAgIGZvciAobGV0IGkgPSAwOyBpIDwgZmlyc3REYXk7IGkrKykgY2VsbHMu
cHVzaCgnPHNwYW4+PC9zcGFuPicpOwogICAgICAgICAgZm9yIChsZXQgZCA9IDE7IGQgPD0gdG90
YWxEYXlzOyBkKyspIHsKICAgICAgICAgICAgY29uc3QgeW1kID0gZm10WW1kKGRwLnZpZXdZZWFy
LCBkcC52aWV3TW9udGgsIGQpOwogICAgICAgICAgICBjb25zdCBkaXNhYmxlZCA9IHltZCA8IHRv
ZGF5Q247CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSB5bWQgPT09IHRvZGF5Q247CiAgICAg
ICAgICAgIGNvbnN0IGlzU2VsID0geW1kID09PSBzZWxWYWw7CiAgICAgICAgICAgIGNlbGxzLnB1
c2goYDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7
aXNTZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLWRheT0i
JHt5bWR9IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke2R9PC9idXR0b24+YCk7CiAg
ICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9IGAKICAgICAgICAgICAgPGRpdiBjbGFzcz0i
ZHAtd2Vla2RheXMiPjxzcGFuPuaXpTwvc3Bhbj48c3Bhbj7kuIA8L3NwYW4+PHNwYW4+5LqMPC9z
cGFuPjxzcGFuPuS4iTwvc3Bhbj48c3Bhbj7lm5s8L3NwYW4+PHNwYW4+5LqUPC9zcGFuPjxzcGFu
PuWFrTwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHAtZGF5cyI+JHtjZWxs
cy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0KCiAgICAgICAgZHBFbC5pbm5lckhUTUwgPSBg
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1oZWFkIj4ke2hlYWRIdG1sfTwvZGl2PgogICAgICAg
ICAgJHtib2R5SHRtbH0KICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWZvb3QiPgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJkcC1xdWljay1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9IjMwIj4rMzDlpKk8
L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4iIHR5cGU9
ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iOTAiPis5MOWkqTwvYnV0dG9uPgogICAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNr
PSIxeSI+KzHlubQ8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0
b24gY2xhc3M9ImRwLXF1aWNrLWJ0biBjbGVhciIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNr
PSJjbGVhciI+5rC45LiN6L+H5pyfPC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAg
IHBvc2l0aW9uRGF0ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIG9wZW5EYXRlUGlj
a2VyKGlucHV0RWwpIHsKICAgICAgICBjb25zdCB0b2RheVBhcnRzID0gcGFyc2VZbWRQYXJ0cyhn
ZXRUb2RheUNuKCkpIHx8IFsyMDI1LCAxLCAxXTsKICAgICAgICBjb25zdCBzZWxQYXJ0cyA9IHBh
cnNlWW1kUGFydHMoaW5wdXRFbC52YWx1ZS50cmltKCkpOwogICAgICAgIGNvbnN0IGJhc2UgPSBz
ZWxQYXJ0cyB8fCB0b2RheVBhcnRzOwogICAgICAgIGRwLnRhcmdldCA9IGlucHV0RWw7CiAgICAg
ICAgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgTWF0aC5taW4oRFBfTUFYX1lF
QVIsIGJhc2VbMF0pKTsKICAgICAgICBkcC52aWV3TW9udGggPSBNYXRoLm1heCgxLCBNYXRoLm1p
bigxMiwgYmFzZVsxXSkpOwogICAgICAgIGRwLnllYXJQYWdlU3RhcnQgPSB5ZWFyUGFnZVN0YXJ0
Rm9yKGRwLnZpZXdZZWFyKTsKICAgICAgICBkcC5tb2RlID0gJ2RheSc7CiAgICAgICAgZHAub3Bl
biA9IHRydWU7CgogICAgICAgIGNvbnN0IGhvc3QgPSBpbnB1dEVsLmNsb3Nlc3QoJ2RpYWxvZycp
IHx8IGRvY3VtZW50LmJvZHk7CiAgICAgICAgaWYgKGRwTWFzay5wYXJlbnROb2RlICE9PSBob3N0
KSBob3N0LmFwcGVuZENoaWxkKGRwTWFzayk7CiAgICAgICAgaWYgKGRwRWwucGFyZW50Tm9kZSAh
PT0gaG9zdCkgaG9zdC5hcHBlbmRDaGlsZChkcEVsKTsKICAgICAgICBkcE1hc2suY2xhc3NMaXN0
LmFkZCgnb3BlbicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0LmFkZCgnb3BlbicpOwogICAgICAg
IHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBjbG9zZURhdGVQaWNr
ZXIoKSB7CiAgICAgICAgaWYgKCFkcC5vcGVuKSByZXR1cm47CiAgICAgICAgZHAub3BlbiA9IGZh
bHNlOwogICAgICAgIGRwLnRhcmdldCA9IG51bGw7CiAgICAgICAgZHBNYXNrLmNsYXNzTGlzdC5y
ZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcEVsLmNsYXNzTGlzdC5yZW1vdmUoJ29wZW4nKTsKICAg
ICAgfQoKICAgICAgZHBNYXNrLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgY2xvc2VEYXRlUGlj
a2VyKTsKICAgICAgd2luZG93LmFkZEV2ZW50TGlzdGVuZXIoJ3Jlc2l6ZScsIHBvc2l0aW9uRGF0
ZVBpY2tlcik7CiAgICAgIGRwRWwuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAg
ICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b24nKTsKICAgICAgICBpZiAo
IWJ0biB8fCBidG4uZGlzYWJsZWQpIHJldHVybjsKICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHAp
IHsKICAgICAgICAgIGNvbnN0IGFjdCA9IGJ0bi5kYXRhc2V0LmRwOwogICAgICAgICAgaWYgKGFj
dCA9PT0gJ3RvLXllYXInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSB5ZWFyUGFnZVN0YXJ0Rm9yKGRw
LnZpZXdZZWFyKTsgZHAubW9kZSA9ICd5ZWFyJzsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09
PSAndG8tbW9udGgnKSB7IGRwLm1vZGUgPSAnbW9udGgnOyB9CiAgICAgICAgICBlbHNlIGlmIChh
Y3QgPT09ICd5LTEwMCcpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFS
LCBkcC55ZWFyUGFnZVN0YXJ0IC0gMTAwKTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAn
eS0xMicpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBkcC55ZWFy
UGFnZVN0YXJ0IC0gMTIpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5KzEyJykgeyBk
cC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5taW4oRFBfTUFYX1lFQVIgLSAxMSwgZHAueWVhclBhZ2VT
dGFydCArIDEyKTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAneSsxMDAnKSB7IGRwLnll
YXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0
ICsgMTAwKTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09PSAnbXktcHJldicpIHsgZHAudmll
d1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmlld1llYXIgLSAxKTsgfQogICAgICAg
ICAgZWxzZSBpZiAoYWN0ID09PSAnbXktbmV4dCcpIHsgZHAudmlld1llYXIgPSBNYXRoLm1pbihE
UF9NQVhfWUVBUiwgZHAudmlld1llYXIgKyAxKTsgfQogICAgICAgICAgZWxzZSBpZiAoYWN0ID09
PSAnbS1wcmV2JykgewogICAgICAgICAgICBpZiAoZHAudmlld01vbnRoID09PSAxKSB7IGRwLnZp
ZXdZZWFyID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnZpZXdZZWFyIC0gMSk7IGRwLnZpZXdN
b250aCA9IDEyOyB9CiAgICAgICAgICAgIGVsc2UgZHAudmlld01vbnRoIC09IDE7CiAgICAgICAg
ICB9IGVsc2UgaWYgKGFjdCA9PT0gJ20tbmV4dCcpIHsKICAgICAgICAgICAgaWYgKGRwLnZpZXdN
b250aCA9PT0gMTIpIHsgZHAudmlld1llYXIgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiwgZHAudmll
d1llYXIgKyAxKTsgZHAudmlld01vbnRoID0gMTsgfQogICAgICAgICAgICBlbHNlIGRwLnZpZXdN
b250aCArPSAxOwogICAgICAgICAgfQogICAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBZZWFyKSB7
CiAgICAgICAgICBkcC52aWV3WWVhciA9IE51bWJlcihidG4uZGF0YXNldC5kcFllYXIpOwogICAg
ICAgICAgZHAubW9kZSA9ICdtb250aCc7CiAgICAgICAgICByZW5kZXJEYXRlUGlja2VyKCk7CiAg
ICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kcE1vbnRo
KSB7CiAgICAgICAgICBkcC52aWV3TW9udGggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHBNb250aCk7
CiAgICAgICAgICBkcC5tb2RlID0gJ2RheSc7CiAgICAgICAgICByZW5kZXJEYXRlUGlja2VyKCk7
CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kcERh
eSkgewogICAgICAgICAgaWYgKGRwLnRhcmdldCkgZHAudGFyZ2V0LnZhbHVlID0gYnRuLmRhdGFz
ZXQuZHBEYXk7CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsK
ICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwUXVpY2spIHsKICAgICAgICAgIGNv
bnN0IHEgPSBidG4uZGF0YXNldC5kcFF1aWNrOwogICAgICAgICAgY29uc3QgdG9kYXlDbiA9IGdl
dFRvZGF5Q24oKTsKICAgICAgICAgIGlmIChkcC50YXJnZXQpIHsKICAgICAgICAgICAgaWYgKHEg
PT09ICdjbGVhcicpIGRwLnRhcmdldC52YWx1ZSA9ICcnOwogICAgICAgICAgICBlbHNlIGlmIChx
ID09PSAnMzAnKSBkcC50YXJnZXQudmFsdWUgPSBhZGREYXlzQ2xhbXBlZCh0b2RheUNuLCAzMCk7
CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICc5MCcpIGRwLnRhcmdldC52YWx1ZSA9IGFkZERh
eXNDbGFtcGVkKHRvZGF5Q24sIDkwKTsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzF5Jykg
ZHAudGFyZ2V0LnZhbHVlID0gYWRkWWVhcnNDbGFtcGVkKHRvZGF5Q24sIDEpOwogICAgICAgICAg
fQogICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAg
IFsnI2QtZXhwJywgJyNjLWV4cCddLmZvckVhY2goc2VsID0+IHsKICAgICAgICBjb25zdCBlbCA9
ICQoc2VsKTsKICAgICAgICBlbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IG9wZW5E
YXRlUGlja2VyKGVsKSk7CiAgICAgICAgZWwuYWRkRXZlbnRMaXN0ZW5lcigna2V5ZG93bicsIGUg
PT4gewogICAgICAgICAgaWYgKGUua2V5ID09PSAnRW50ZXInIHx8IGUua2V5ID09PSAnICcpIHsK
ICAgICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgICBvcGVuRGF0ZVBpY2tl
cihlbCk7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgY3JlYXRlRGlh
bG9nLmFkZEV2ZW50TGlzdGVuZXIoJ2NhbmNlbCcsIGUgPT4gewogICAgICAgIGlmIChzdGF0ZS5i
dXN5KSB7IGUucHJldmVudERlZmF1bHQoKTsgcmV0dXJuOyB9CiAgICAgICAgaWYgKGRwLm9wZW4p
IHsKICAgICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICAgIGNsb3NlRGF0ZVBpY2tl
cigpOwogICAgICAgIH0KICAgICAgfSk7CiAgICAgIFtkZWxldGVEaWFsb2csIHJlc2V0RGlhbG9n
XS5mb3JFYWNoKGRsZyA9PiB7CiAgICAgICAgZGxnLmFkZEV2ZW50TGlzdGVuZXIoJ2NhbmNlbCcs
IGUgPT4gewogICAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIGUucHJldmVudERlZmF1bHQoKTsKICAg
ICAgICB9KTsKICAgICAgfSk7CiAgICAgIGNyZWF0ZURpYWxvZy5hZGRFdmVudExpc3RlbmVyKCdj
bG9zZScsIGNsb3NlRGF0ZVBpY2tlcik7CgogICAgICBkcmF3ZXJNYXNrLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgKCkgPT4geyBpZiAoIXN0YXRlLmJ1c3kpIGNsb3NlRHJhd2VyKCk7IH0pOwog
ICAgICAkKCcjZC1jbG9zZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyBpZiAo
IXN0YXRlLmJ1c3kpIGNsb3NlRHJhd2VyKCk7IH0pOwogICAgICAkKCcjZC1leHAtY2xlYXInKS5h
ZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgJCgnI2QtZXhwJykudmFsdWUgPSAnJzsg
Y2xvc2VEYXRlUGlja2VyKCk7IH0pOwogICAgICBkb2N1bWVudC5hZGRFdmVudExpc3RlbmVyKCdr
ZXlkb3duJywgZSA9PiB7CiAgICAgICAgaWYgKGUua2V5ID09PSAnRXNjYXBlJykgewogICAgICAg
ICAgaWYgKGRwLm9wZW4pIHsKICAgICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAg
ICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgICAgfQog
ICAgICAgICAgaWYgKCFzdGF0ZS5idXN5ICYmIHN0YXRlLmRyYXdlclVzZXIgIT09IG51bGwgJiYg
IXJlc2V0RGlhbG9nLm9wZW4gJiYgIWRlbGV0ZURpYWxvZy5vcGVuICYmICFyZXNldFJlc3VsdERp
YWxvZy5vcGVuKSB7CiAgICAgICAgICAgIGNsb3NlRHJhd2VyKCk7CiAgICAgICAgICB9CiAgICAg
ICAgfQogICAgICB9KTsKCiAgICAgIGZ1bmN0aW9uIHBhcnNlTWJwc0lucHV0KHJhdykgewogICAg
ICAgIGNvbnN0IHMgPSBTdHJpbmcocmF3ID8/ICcnKS50cmltKCk7CiAgICAgICAgaWYgKCFzKSBy
ZXR1cm4gMDsKICAgICAgICBpZiAoIS9eXGQrJC8udGVzdChzKSkgcmV0dXJuIG51bGw7CiAgICAg
ICAgY29uc3QgbiA9IE51bWJlcihzKTsKICAgICAgICBpZiAoIU51bWJlci5pc1NhZmVJbnRlZ2Vy
KG4pIHx8IG4gPCAwIHx8IG4gPiAxMDAwMDApIHJldHVybiBudWxsOwogICAgICAgIHJldHVybiBu
OwogICAgICB9CgogICAgICAkKCcjZHJhd2VyLWZvcm0nKS5hZGRFdmVudExpc3RlbmVyKCdzdWJt
aXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgY29u
c3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3
ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICBsZXQgcGF5bG9hZDsK
ICAgICAgICBpZiAodXNlci5pc19hZG1pbikgewogICAgICAgICAgcGF5bG9hZCA9IHsKICAgICAg
ICAgICAgbm90ZTogJCgnI2Qtbm90ZScpLnZhbHVlLnRyaW0oKSwKICAgICAgICAgICAgc3ViX21v
ZGU6ICQoJyNkLW1vZGUnKS52YWx1ZQogICAgICAgICAgfTsKICAgICAgICB9IGVsc2UgewogICAg
ICAgICAgY29uc3QgZXhwaXJlc0F0ID0gJCgnI2QtZXhwJykudmFsdWUudHJpbSgpOwogICAgICAg
ICAgaWYgKGV4cGlyZXNBdCAmJiAhL15cZHs0fS1cZHsyfS1cZHsyfSQvLnRlc3QoZXhwaXJlc0F0
KSkgewogICAgICAgICAgICB0b2FzdCgn5Yiw5pyf5pel5pyf5qC85byP5LiN5q2j56Gu77yM6K+3
6L6T5YWlIDQg5L2N5bm05Lu977yIWVlZWS1NTS1ERO+8iScsIHRydWUpOwogICAgICAgICAgICBy
ZXR1cm47CiAgICAgICAgICB9CiAgICAgICAgICBjb25zdCBxdW90YUdiID0gTnVtYmVyKCQoJyNk
LXF1b3RhJykudmFsdWUpOwogICAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocXVvdGFHYikg
fHwgcXVvdGFHYiA8IDApIHsKICAgICAgICAgICAgdG9hc3QoJ+a1gemHj+mZkOmineW/hemhu+S4
uuS4jeWwj+S6jiAwIOeahOaVsOWtlycsIHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAg
ICAgICB9CiAgICAgICAgICBjb25zdCBkb3duTWJwcyA9IHBhcnNlTWJwc0lucHV0KCQoJyNkLWRv
d24tbWJwcycpLnZhbHVlKTsKICAgICAgICAgIGNvbnN0IHVwTWJwcyA9IHBhcnNlTWJwc0lucHV0
KCQoJyNkLXVwLW1icHMnKS52YWx1ZSk7CiAgICAgICAgICBpZiAoZG93bk1icHMgPT09IG51bGwg
fHwgdXBNYnBzID09PSBudWxsKSB7CiAgICAgICAgICAgIHRvYXN0KCfnvZHpgJ/kuIrpmZDor7fl
oavlhpkgMOKAkzEwMDAwMCDkuYvpl7TnmoTmlbTmlbDvvIgwIOihqOekuuS4jemZkOmAn++8iScs
IHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CiAgICAgICAgICBwYXlsb2Fk
ID0gewogICAgICAgICAgICBxdW90YV9nYjogcXVvdGFHYiwKICAgICAgICAgICAgbm90ZTogJCgn
I2Qtbm90ZScpLnZhbHVlLnRyaW0oKSwKICAgICAgICAgICAgZXhwaXJlc19hdDogZXhwaXJlc0F0
LAogICAgICAgICAgICBzdWJfbW9kZTogJCgnI2QtbW9kZScpLnZhbHVlLAogICAgICAgICAgICBw
cmlvcml0eTogJCgnI2QtcHJpb3JpdHknKS52YWx1ZSA9PT0gJ3ZpcCcgPyAndmlwJyA6ICdzdGFu
ZGFyZCcsCiAgICAgICAgICAgIGRvd25fbWJwczogZG93bk1icHMsCiAgICAgICAgICAgIHVwX21i
cHM6IHVwTWJwcywKICAgICAgICAgICAgYXNzaWduZWRfaXBzOiByZWFkSXBQaWNrZXIoJCgnI2Qt
aXAtbGlzdCcpKQogICAgICAgICAgfTsKICAgICAgICB9CiAgICAgICAgYXdhaXQgbXV0YXRlKAog
ICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VyLnVzZXJuYW1lKX0vcHJv
ZmlsZWAsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgcGF5bG9hZCwKICAgICAgICAgIGDl
t7Lmm7TmlrAgJHt1c2VyLnVzZXJuYW1lfSDnmoTotYTmlplgLAogICAgICAgICAgewogICAgICAg
ICAgICBidG46ICQoJyNkLXNhdmUnKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfkv53lrZjk
uK3igKYnLAogICAgICAgICAgICBvdmVybGF5Q29udGFpbmVyOiBkcmF3ZXIsCiAgICAgICAgICAg
IGxvYWRpbmdUaXRsZTogJ+ato+WcqOS/neWtmOi1hOaWmeKApicsCiAgICAgICAgICAgIGxvYWRp
bmdTdWI6ICfmraPlnKjlhpnlhaXmlbDmja7lupPlubbmm7TmlrDnlKjmiLforqLpmIUnLAogICAg
ICAgICAgICBzdWNjZXNzVGl0bGU6ICfotYTmlpnlt7Lkv53lrZgnLAogICAgICAgICAgICBvblN1
Y2Nlc3M6ICgpID0+IGNsb3NlRHJhd2VyKCkKICAgICAgICAgIH0KICAgICAgICApOwogICAgICB9
KTsKCiAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFz
eW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUu
dXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlciB8fCB1c2Vy
LmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgY29uc3QgbmV4dEVuYWJsZWQgPSAhdXNlci5lbmFi
bGVkOwogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMv
JHtlbmNvZGVVUklDb21wb25lbnQodXNlci51c2VybmFtZSl9L3N0YXR1c2AsCiAgICAgICAgICAn
UEFUQ0gnLAogICAgICAgICAgeyBlbmFibGVkOiBuZXh0RW5hYmxlZCB9LAogICAgICAgICAgYOeU
qOaItyAke3VzZXIudXNlcm5hbWV9IOW3siR7bmV4dEVuYWJsZWQgPyAn5ZCv55SoJyA6ICflgZzn
lKgnfWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2QtdG9nZ2xlLWJ0bicpLAog
ICAgICAgICAgICBsb2FkaW5nVGV4dDogbmV4dEVuYWJsZWQgPyAn5ZCv55So5Lit4oCmJyA6ICfl
gZznlKjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSB7CiAg
ICAgICAgICBjb25zdCB1cGRhdGVkID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUg
PT09IHVzZXIudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHVwZGF0ZWQpICQoJyNkLXRvZ2dsZS1i
dG4nKS50ZXh0Q29udGVudCA9IHVwZGF0ZWQuZW5hYmxlZCA/ICflgZznlKjor6XnlKjmiLcnIDog
J+WQr+eUqOivpeeUqOaItyc7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgICQoJyNkLXJlc2V0
LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IHVz
ZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNl
cik7CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVybjsKICAgICAgICAk
KCcjcmVzZXQtY29weScpLnRleHRDb250ZW50ID0gYOehruiupOmHjee9riAke3VzZXIudXNlcm5h
bWV9IOeahOiuoumYheWcsOWdgOS4juiKgueCueWvhueggeWQl++8n+mHjee9ruWQjuaXp+iuoumY
hemTvuaOpeWSjOaXp+WvhueggeWwhueri+WNs+WkseaViO+8jOW3sui/nuaOpeiuvuWkh+S8mump
rOS4iuaWree9keOAgmA7CiAgICAgICAgcmVzZXREaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgIH0p
OwoKICAgICAgJCgnI3Jlc2V0LWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFz
eW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRyYXdlclVzZXI7CiAg
ICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGF3YWl0IG11dGF0ZSgKICAgICAg
ICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfS9yZXNldC1jcmVkZW50
aWFsc2AsCiAgICAgICAgICAnUE9TVCcsCiAgICAgICAgICB7fSwKICAgICAgICAgICcnLAogICAg
ICAgICAgewogICAgICAgICAgICBidG46ICQoJyNyZXNldC1jb25maXJtJyksCiAgICAgICAgICAg
IGxvYWRpbmdUZXh0OiAn6YeN572u5Lit4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5l
cjogcmVzZXREaWFsb2csCiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogJ+ato+WcqOmHjee9ruWH
reaNruKApicsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjova7mjaLorqLpmIXku6Tn
iYzkuI7oioLngrnlr4bnoIEnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICflh63mja7lt7Lp
h43nva4nLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5jIHJlcyA9PiB7CiAgICAgICAgICAg
ICAgYXdhaXQgc21vb3RoQ2xvc2VEaWFsb2cocmVzZXREaWFsb2cpOwogICAgICAgICAgICAgIHN0
YXRlLnJlc2V0UmVzdWx0VXJsID0gcmVzLnN1YnNjcmlwdGlvbiB8fCAnJzsKICAgICAgICAgICAg
ICAkKCcjcmVzZXQtcmVzdWx0LWNvcHknKS50ZXh0Q29udGVudCA9IGDlt7Lph43nva4gJHt1c2Vy
bmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB77yM5pen5Yet6K+B5bey56uL5Y2z
5aSx5pWI44CCYDsKICAgICAgICAgICAgICAkKCcjcmVzZXQtcmVzdWx0LXVybCcpLnRleHRDb250
ZW50ID0gc3RhdGUucmVzZXRSZXN1bHRVcmw7CiAgICAgICAgICAgICAgaWYgKHN0YXRlLnJlc2V0
UmVzdWx0VXJsKSB7CiAgICAgICAgICAgICAgICBhd2FpdCBjb3B5VGV4dChzdGF0ZS5yZXNldFJl
c3VsdFVybCwgYCR7dXNlcm5hbWV9IOeahOaWsOiuoumYheWcsOWdgOW3suiHquWKqOWkjeWItmAp
OwogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICB0b2FzdChgJHt1c2VybmFt
ZX0g55qE6K6i6ZiF5LiO5a+G56CB5bey6YeN572uYCk7CiAgICAgICAgICAgICAgfQogICAgICAg
ICAgICAgIHJlc2V0UmVzdWx0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAgICAgICB9CiAgICAg
ICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAkKCcjcmVzZXQtcmVzdWx0LWNvcHkt
YnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgaWYgKHN0YXRl
LnJlc2V0UmVzdWx0VXJsKSBjb3B5VGV4dChzdGF0ZS5yZXNldFJlc3VsdFVybCwgJ+aWsOiuoumY
heWcsOWdgOW3suWkjeWIticpOwogICAgICB9KTsKCiAgICAgICQoJyNkLWRlbGV0ZS1idG4nKS5h
ZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3Rh
dGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAg
ICAgIGlmICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgJCgnI2RlbGV0
ZS1jb3B5JykudGV4dENvbnRlbnQgPSBg5Yig6ZmkICR7dXNlci51c2VybmFtZX0g5ZCO77yM5YW2
6K6i6ZiF5Zyw5Z2A5ZKMIEh5c3RlcmlhMiAvIFRVSUMg5Yet5o2u5bCG56uL5Y2z5aSx5pWI77yM
5q2k5pON5L2c5LiN5Y+v5pKk6ZSA44CCYDsKICAgICAgICBkZWxldGVEaWFsb2cuc2hvd01vZGFs
KCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RlbGV0ZS1jb25maXJtJykuYWRkRXZlbnRMaXN0ZW5l
cignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlcm5hbWUgPSBzdGF0ZS5k
cmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNlcm5hbWUpIHJldHVybjsKICAgICAgICBhd2FpdCBt
dXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXJuYW1lKX1g
LAogICAgICAgICAgJ0RFTEVURScsCiAgICAgICAgICB1bmRlZmluZWQsCiAgICAgICAgICBg55So
5oi3ICR7dXNlcm5hbWV9IOW3suWIoOmZpGAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjog
JCgnI2RlbGV0ZS1jb25maXJtJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5Yig6Zmk5Lit
4oCmJywKICAgICAgICAgICAgb3ZlcmxheUNvbnRhaW5lcjogZGVsZXRlRGlhbG9nLAogICAgICAg
ICAgICBsb2FkaW5nVGl0bGU6IGDmraPlnKjliKDpmaQgJHt1c2VybmFtZX3igKZgLAogICAgICAg
ICAgICBsb2FkaW5nU3ViOiAn5q2j5Zyo5riF55CG5pWw5o2u5bqT6K6w5b2V5bm25Zue5pS256uv
5Y+jJywKICAgICAgICAgICAgc3VjY2Vzc1RpdGxlOiAn55So5oi35bey5Yig6ZmkJywKICAgICAg
ICAgICAgb25TdWNjZXNzOiBhc3luYyAoKSA9PiB7CiAgICAgICAgICAgICAgYXdhaXQgc21vb3Ro
Q2xvc2VEaWFsb2coZGVsZXRlRGlhbG9nKTsKICAgICAgICAgICAgICBjbG9zZURyYXdlcigpOwog
ICAgICAgICAgICB9CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAvKiBD
YXJkICYgVGFibGUgQ2xpY2sgRGVsZWdhdGlvbiAqLwogICAgICBmdW5jdGlvbiBoYW5kbGVVc2Vy
QWN0aW9uKGUpIHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0YS1h
Y3Rpb25dJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBjb25zdCB1c2VyID0g
c3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IGJ0bi5kYXRhc2V0LnVzZXIpOwog
ICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0YXNldC5hY3Rpb24g
PT09ICdjb3B5JykgewogICAgICAgICAgY29weVRleHQodXNlci5zdWJzY3JpcHRpb24sIGAke3Vz
ZXIudXNlcm5hbWV9IOeahOiuoumYheWcsOWdgOW3suWkjeWItmApOwogICAgICAgIH0gZWxzZSBp
ZiAoYnRuLmRhdGFzZXQuYWN0aW9uID09PSAnbWFuYWdlJykgewogICAgICAgICAgb3BlbkRyYXdl
cih1c2VyKTsKICAgICAgICB9CiAgICAgIH0KICAgICAgYWRtaW5ab25lLmFkZEV2ZW50TGlzdGVu
ZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CiAgICAgIGNhcmRzQm94LmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CiAgICAgIHRhYmxlQm9keS5hZGRFdmVu
dExpc3RlbmVyKCdjbGljaycsIGhhbmRsZVVzZXJBY3Rpb24pOwoKICAgICAgLyogQ3JlYXRlIFVz
ZXIgRGlhbG9nICovCiAgICAgICQkKCcucHJlc2V0LXJvd1tkYXRhLXNwZWVkLXRhcmdldF0nKS5m
b3JFYWNoKHJvdyA9PiB7CiAgICAgICAgcm93LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgZSA9
PiB7CiAgICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCcucHJlc2V0LWNoaXAn
KTsKICAgICAgICAgIGlmICghYnRuKSByZXR1cm47CiAgICAgICAgICBjb25zdCBwcmVmaXggPSBy
b3cuZGF0YXNldC5zcGVlZFRhcmdldDsKICAgICAgICAgIGNvbnN0IGRvd25FbCA9ICQoYCMke3By
ZWZpeH0tZG93bi1tYnBzYCk7CiAgICAgICAgICBjb25zdCB1cEVsID0gJChgIyR7cHJlZml4fS11
cC1tYnBzYCk7CiAgICAgICAgICBpZiAoZG93bkVsKSBkb3duRWwudmFsdWUgPSBidG4uZGF0YXNl
dC5kb3duIHx8ICcwJzsKICAgICAgICAgIGlmICh1cEVsKSB1cEVsLnZhbHVlID0gYnRuLmRhdGFz
ZXQudXAgfHwgJzAnOwogICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgICQoJyNhZGQtdXNlci1i
dG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICAkKCcjYy11c2Vy
bmFtZScpLnZhbHVlID0gJyc7CiAgICAgICAgJCgnI2MtcXVvdGEnKS52YWx1ZSA9ICcxMDAnOwog
ICAgICAgICQoJyNjLW5vdGUnKS52YWx1ZSA9ICcnOwogICAgICAgICQoJyNjLW1vZGUnKS52YWx1
ZSA9ICdjYW1wdXMnOwogICAgICAgICQoJyNjLXByaW9yaXR5JykudmFsdWUgPSAnc3RhbmRhcmQn
OwogICAgICAgICQoJyNjLWV4cCcpLnZhbHVlID0gJyc7CiAgICAgICAgJCgnI2MtZG93bi1tYnBz
JykudmFsdWUgPSAnMCc7CiAgICAgICAgJCgnI2MtdXAtbWJwcycpLnZhbHVlID0gJzAnOwogICAg
ICAgIHJlbmRlcklwUGlja2VyKCQoJyNjLWlwLWxpc3QnKSwgW10pOwogICAgICAgIGNyZWF0ZURp
YWxvZy5zaG93TW9kYWwoKTsKICAgICAgICAkKCcjYy11c2VybmFtZScpLmZvY3VzKCk7CiAgICAg
IH0pOwogICAgICAkKCcjYy1leHAtY2xlYXInKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgp
ID0+IHsgJCgnI2MtZXhwJykudmFsdWUgPSAnJzsgY2xvc2VEYXRlUGlja2VyKCk7IH0pOwogICAg
ICAkKCcjY3JlYXRlLWZvcm0nKS5hZGRFdmVudExpc3RlbmVyKCdzdWJtaXQnLCBhc3luYyBlID0+
IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgY29uc3QgdXNlcm5hbWUgPSAk
KCcjYy11c2VybmFtZScpLnZhbHVlLnRyaW0oKTsKICAgICAgICBjb25zdCBleHBpcmVzQXQgPSAk
KCcjYy1leHAnKS52YWx1ZS50cmltKCk7CiAgICAgICAgaWYgKGV4cGlyZXNBdCAmJiAhL15cZHs0
fS1cZHsyfS1cZHsyfSQvLnRlc3QoZXhwaXJlc0F0KSkgewogICAgICAgICAgdG9hc3QoJ+WIsOac
n+aXpeacn+agvOW8j+S4jeato+ehru+8jOivt+i+k+WFpSA0IOS9jeW5tOS7ve+8iFlZWVktTU0t
RETvvIknLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3Qg
cXVvdGFHYiA9IE51bWJlcigkKCcjYy1xdW90YScpLnZhbHVlKTsKICAgICAgICBpZiAoIU51bWJl
ci5pc0Zpbml0ZShxdW90YUdiKSB8fCBxdW90YUdiIDwgMCkgewogICAgICAgICAgdG9hc3QoJ+a1
gemHj+mZkOmineW/hemhu+S4uuS4jeWwj+S6jiAwIOeahOaVsOWtlycsIHRydWUpOwogICAgICAg
ICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBkb3duTWJwcyA9IHBhcnNlTWJwc0lu
cHV0KCQoJyNjLWRvd24tbWJwcycpLnZhbHVlKTsKICAgICAgICBjb25zdCB1cE1icHMgPSBwYXJz
ZU1icHNJbnB1dCgkKCcjYy11cC1tYnBzJykudmFsdWUpOwogICAgICAgIGlmIChkb3duTWJwcyA9
PT0gbnVsbCB8fCB1cE1icHMgPT09IG51bGwpIHsKICAgICAgICAgIHRvYXN0KCfnvZHpgJ/kuIrp
mZDor7floavlhpkgMOKAkzEwMDAwMCDkuYvpl7TnmoTmlbTmlbDvvIgwIOihqOekuuS4jemZkOmA
n++8iScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBw
YXlsb2FkID0gewogICAgICAgICAgdXNlcm5hbWUsCiAgICAgICAgICBxdW90YV9nYjogcXVvdGFH
YiwKICAgICAgICAgIG5vdGU6ICQoJyNjLW5vdGUnKS52YWx1ZS50cmltKCksCiAgICAgICAgICBl
eHBpcmVzX2F0OiBleHBpcmVzQXQsCiAgICAgICAgICBzdWJfbW9kZTogJCgnI2MtbW9kZScpLnZh
bHVlLAogICAgICAgICAgcHJpb3JpdHk6ICQoJyNjLXByaW9yaXR5JykudmFsdWUgPT09ICd2aXAn
ID8gJ3ZpcCcgOiAnc3RhbmRhcmQnLAogICAgICAgICAgZG93bl9tYnBzOiBkb3duTWJwcywKICAg
ICAgICAgIHVwX21icHM6IHVwTWJwcywKICAgICAgICAgIGFzc2lnbmVkX2lwczogcmVhZElwUGlj
a2VyKCQoJyNjLWlwLWxpc3QnKSkKICAgICAgICB9OwogICAgICAgIGF3YWl0IG11dGF0ZSgKICAg
ICAgICAgICcvdXNlcnMnLAogICAgICAgICAgJ1BPU1QnLAogICAgICAgICAgcGF5bG9hZCwKICAg
ICAgICAgIGDnlKjmiLcgJHt1c2VybmFtZX0g5bey5Yib5bu6YCwKICAgICAgICAgIHsKICAgICAg
ICAgICAgYnRuOiAkKCcjYy1zdWJtaXQnKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfliJvl
u7rkuK3igKYnLAogICAgICAgICAgICBvdmVybGF5Q29udGFpbmVyOiBjcmVhdGVEaWFsb2csCiAg
ICAgICAgICAgIGxvYWRpbmdUaXRsZTogYOato+WcqOWIm+W7uiAke3VzZXJuYW1lfeKApmAsCiAg
ICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjlhpnlhaXmlbDmja7lupPlubbnlJ/miJDlj4zl
jY/orq7oioLngrnkuI7orqLpmIUnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6ICfnlKjmiLfl
t7LliJvlu7onLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5jICgpID0+IHsKICAgICAgICAg
ICAgICBhd2FpdCBzbW9vdGhDbG9zZURpYWxvZyhjcmVhdGVEaWFsb2cpOwogICAgICAgICAgICB9
CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgfSk7CgogICAgICAvKiBEaWFsb2cgY2xvc2Ug
YnV0dG9ucyAqLwogICAgICAkJCgnW2RhdGEtY2xvc2VdJykuZm9yRWFjaChidG4gPT4gewogICAg
ICAgIGJ0bi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICAgIGlmIChz
dGF0ZS5idXN5KSByZXR1cm47CiAgICAgICAgICBjb25zdCBkbGcgPSAkKGAjJHtidG4uZGF0YXNl
dC5jbG9zZX1gKTsKICAgICAgICAgIGlmIChkbGcgJiYgZGxnLm9wZW4pIGRsZy5jbG9zZSgpOwog
ICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgIC8qIFNldHRpbmdzIEZvcm0gKi8KICAgICAgZnVu
Y3Rpb24gc3luY0F1dG9EaXNhYmxlU3dpdGNoKCkgewogICAgICAgIGNvbnN0IHN3ID0gJCgnI3Nl
dC1hdXRvLWRpc2FibGUnKTsKICAgICAgICBzdy5jbGFzc0xpc3QudG9nZ2xlKCdvbicsIHN0YXRl
LmF1dG9EaXNhYmxlKTsKICAgICAgICBzdy5zZXRBdHRyaWJ1dGUoJ2FyaWEtY2hlY2tlZCcsIFN0
cmluZyhzdGF0ZS5hdXRvRGlzYWJsZSkpOwogICAgICB9CiAgICAgICQoJyNzZXQtYXV0by1kaXNh
YmxlJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgc3RhdGUuYXV0
b0Rpc2FibGUgPSAhc3RhdGUuYXV0b0Rpc2FibGU7CiAgICAgICAgc3RhdGUuc2V0dGluZ3NEaXJ0
eSA9IHRydWU7CiAgICAgICAgc3luY0F1dG9EaXNhYmxlU3dpdGNoKCk7CiAgICAgIH0pOwogICAg
ICAkKCcjc2V0LXF1b3RhLXRiJykuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7IHN0
YXRlLnNldHRpbmdzRGlydHkgPSB0cnVlOyB9KTsKICAgICAgJCgnI3NldC1yZXNldC1kYXknKS5h
ZGRFdmVudExpc3RlbmVyKCdpbnB1dCcsICgpID0+IHsgc3RhdGUuc2V0dGluZ3NEaXJ0eSA9IHRy
dWU7IH0pOwoKICAgICAgJCgnI3NldHRpbmdzLWZvcm0nKS5hZGRFdmVudExpc3RlbmVyKCdzdWJt
aXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgY29u
c3QgcXVvdGFUYiA9IE51bWJlcigkKCcjc2V0LXF1b3RhLXRiJykudmFsdWUpOwogICAgICAgIGNv
bnN0IHJlc2V0RGF5UmF3ID0gJCgnI3NldC1yZXNldC1kYXknKS52YWx1ZS50cmltKCk7CiAgICAg
ICAgY29uc3QgcmVzZXREYXkgPSAvXlxkKyQvLnRlc3QocmVzZXREYXlSYXcpID8gTnVtYmVyKHJl
c2V0RGF5UmF3KSA6IE5hTjsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShxdW90YVRiKSB8
fCBxdW90YVRiIDw9IDApIHsKICAgICAgICAgIHRvYXN0KCfmnI3liqHlmajmnIjmtYHph4/kuIrp
mZDlv4XpobvlpKfkuo4gMCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBpZiAoIU51bWJlci5pc0ludGVnZXIocmVzZXREYXkpIHx8IHJlc2V0RGF5IDwgMSB8fCBy
ZXNldERheSA+IDMxKSB7CiAgICAgICAgICB0b2FzdCgn6LSm5Y2V6YeN572u5pel5b+F6aG75Li6
IDHigJMzMSDkuYvpl7TnmoTmlbTmlbAnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy9zZXJ2ZXIt
cXVvdGEnLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsKICAgICAgICAgICAgcXVvdGFf
dGI6IHF1b3RhVGIsCiAgICAgICAgICAgIGJpbGxpbmdfcmVzZXRfZGF5OiByZXNldERheSwKICAg
ICAgICAgICAgYXV0b19kaXNhYmxlX292ZXJfcXVvdGE6IHN0YXRlLmF1dG9EaXNhYmxlCiAgICAg
ICAgICB9LAogICAgICAgICAgJ+i0puWNleS4jumFjemineiuvue9ruW3suS/neWtmCcsCiAgICAg
ICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI3NldHRpbmdzLXN1Ym1pdCcpLAogICAgICAgICAg
ICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4reKApicKICAgICAgICAgIH0KICAgICAgICApOwogICAg
ICAgIGlmIChyZXMpIHN0YXRlLnNldHRpbmdzRGlydHkgPSBmYWxzZTsKICAgICAgfSk7CgogICAg
ICAvKiBRb1MgU2V0dGluZ3MgRm9ybSAqLwogICAgICBmdW5jdGlvbiBzeW5jUW9zU3dpdGNoKCkg
ewogICAgICAgIGNvbnN0IHN3ID0gJCgnI3NldC1xb3MtZW5hYmxlZCcpOwogICAgICAgIGlmICgh
c3cpIHJldHVybjsKICAgICAgICBzdy5jbGFzc0xpc3QudG9nZ2xlKCdvbicsIHN0YXRlLnFvc0Vu
YWJsZWQpOwogICAgICAgIHN3LnNldEF0dHJpYnV0ZSgnYXJpYS1jaGVja2VkJywgU3RyaW5nKHN0
YXRlLnFvc0VuYWJsZWQpKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBzeW5jUW9zUHJvZmlsZUJ1
dHRvbnMoKSB7CiAgICAgICAgJCQoJyNxb3MtcHJvZmlsZXMgYnV0dG9uW2RhdGEtcW9zLXByb2Zp
bGVdJykuZm9yRWFjaChidG4gPT4gewogICAgICAgICAgYnRuLmNsYXNzTGlzdC50b2dnbGUoJ2Fj
dGl2ZScsIGJ0bi5kYXRhc2V0LnFvc1Byb2ZpbGUgPT09IHN0YXRlLnFvc1Byb2ZpbGUpOwogICAg
ICAgIH0pOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIHN5bmNRb3NWaXN1YWxzKCkgewogICAgICAg
IGNvbnN0IGJhZGdlID0gJCgnI3Fvcy10Yy1iYWRnZScpOwogICAgICAgIGlmIChiYWRnZSkgewog
ICAgICAgICAgaWYgKHN0YXRlLnRjU3VwcG9ydGVkKSB7CiAgICAgICAgICAgIGJhZGdlLmNsYXNz
TmFtZSA9ICdiYWRnZSBnb29kJzsKICAgICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5YaF
5qC4IHRjIOW3suWwsee7qic7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBiYWRnZS5j
bGFzc05hbWUgPSAnYmFkZ2Ugd2Fybic7CiAgICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0g
J+S7heaUr+aMgSBIeTIg5Y2P6K6u6ZmQ6YCfJzsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAg
ICAgY29uc3QgdyA9IHN0YXRlLnFvc1dlaWdodHMgfHwgeyBhZG1pbjogNDUsIHZpcDogMzUsIHN0
YW5kYXJkOiAyMCB9OwogICAgICAgIGNvbnN0IGEgPSBNYXRoLm1heCgwLCBOdW1iZXIody5hZG1p
biB8fCA0NSkpOwogICAgICAgIGNvbnN0IHYgPSBNYXRoLm1heCgwLCBOdW1iZXIody52aXAgfHwg
MzUpKTsKICAgICAgICBjb25zdCBzID0gTWF0aC5tYXgoMCwgTnVtYmVyKHcuc3RhbmRhcmQgfHwg
MjApKTsKICAgICAgICBjb25zdCBzdW0gPSBNYXRoLm1heCgxLCBhICsgdiArIHMpOwogICAgICAg
ICQoJyNxb3Mtc2VnLWFkbWluJykuc3R5bGUud2lkdGggPSBgJHsoYSAvIHN1bSAqIDEwMCkudG9G
aXhlZCgxKX0lYDsKICAgICAgICAkKCcjcW9zLXNlZy12aXAnKS5zdHlsZS53aWR0aCA9IGAkeyh2
IC8gc3VtICogMTAwKS50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNxb3Mtc2VnLXN0ZCcpLnN0
eWxlLndpZHRoID0gYCR7KHMgLyBzdW0gKiAxMDApLnRvRml4ZWQoMSl9JWA7CiAgICAgICAgJCgn
I3Fvcy1sYmwtYWRtaW4nKS50ZXh0Q29udGVudCA9IGDnrqHnkIblkZggJHthfSUgKHByaW8gMClg
OwogICAgICAgICQoJyNxb3MtbGJsLXZpcCcpLnRleHRDb250ZW50ID0gYOmrmOe6pyAke3Z9JSAo
cHJpbyAxKWA7CiAgICAgICAgJCgnI3Fvcy1sYmwtc3RkJykudGV4dENvbnRlbnQgPSBg5pmu6YCa
ICR7c30lIChwcmlvIDIpYDsKICAgICAgfQogICAgICAkKCcjc2V0LXFvcy1lbmFibGVkJykuYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgc3RhdGUucW9zRW5hYmxlZCA9
ICFzdGF0ZS5xb3NFbmFibGVkOwogICAgICAgIHN0YXRlLnFvc0RpcnR5ID0gdHJ1ZTsKICAgICAg
ICBzeW5jUW9zU3dpdGNoKCk7CiAgICAgIH0pOwogICAgICAkKCcjc2V0LXFvcy1tYnBzJykuYWRk
RXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7IHN0YXRlLnFvc0RpcnR5ID0gdHJ1ZTsgfSk7
CiAgICAgICQoJyNxb3MtcHJlc2V0cycpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgZSA9PiB7
CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uW2RhdGEtcW9zLW1i
cHNdJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICAkKCcjc2V0LXFvcy1tYnBz
JykudmFsdWUgPSBidG4uZGF0YXNldC5xb3NNYnBzOwogICAgICAgIHN0YXRlLnFvc0RpcnR5ID0g
dHJ1ZTsKICAgICAgfSk7CiAgICAgICQoJyNxb3MtcHJvZmlsZXMnKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1
dHRvbltkYXRhLXFvcy1wcm9maWxlXScpOwogICAgICAgIGlmICghYnRuKSByZXR1cm47CiAgICAg
ICAgY29uc3QgcHJvZiA9IGJ0bi5kYXRhc2V0LnFvc1Byb2ZpbGU7CiAgICAgICAgaWYgKCFRT1Nf
UFJPRklMRVNbcHJvZl0pIHJldHVybjsKICAgICAgICBzdGF0ZS5xb3NQcm9maWxlID0gcHJvZjsK
ICAgICAgICBzdGF0ZS5xb3NXZWlnaHRzID0gewogICAgICAgICAgYWRtaW46IFFPU19QUk9GSUxF
U1twcm9mXS5hZG1pbiwKICAgICAgICAgIHZpcDogUU9TX1BST0ZJTEVTW3Byb2ZdLnZpcCwKICAg
ICAgICAgIHN0YW5kYXJkOiBRT1NfUFJPRklMRVNbcHJvZl0uc3RhbmRhcmQKICAgICAgICB9Owog
ICAgICAgIHN0YXRlLnFvc0RpcnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jUW9zUHJvZmlsZUJ1dHRv
bnMoKTsKICAgICAgICBzeW5jUW9zVmlzdWFscygpOwogICAgICB9KTsKICAgICAgJCgnI3Fvcy1m
b3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5w
cmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHJhdyA9ICQoJyNzZXQtcW9zLW1icHMnKS52
YWx1ZS50cmltKCk7CiAgICAgICAgY29uc3QgcW9zTWJwcyA9IC9eXGQrJC8udGVzdChyYXcpID8g
TnVtYmVyKHJhdykgOiBOYU47CiAgICAgICAgaWYgKCFOdW1iZXIuaXNJbnRlZ2VyKHFvc01icHMp
IHx8IHFvc01icHMgPCAxMCB8fCBxb3NNYnBzID4gMTAwMDApIHsKICAgICAgICAgIHRvYXN0KCfm
nI3liqHlmajlh7rnq5nmgLvluKblrr3ln7rlh4blv4XpobvkuLogMTDigJMxMDAwMCDkuYvpl7Tn
moTmlbTmlbDvvIhNYnBz77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQog
ICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgICcvc2VydmVyLXF1b3Rh
JywKICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7CiAgICAgICAgICAgIHFvc19lbmFibGVk
OiBzdGF0ZS5xb3NFbmFibGVkLAogICAgICAgICAgICBxb3NfdG90YWxfbWJwczogcW9zTWJwcywK
ICAgICAgICAgICAgcW9zX3Byb2ZpbGU6IHN0YXRlLnFvc1Byb2ZpbGUKICAgICAgICAgIH0sCiAg
ICAgICAgICAnUW9TIOa1gemHj+WIhue6p+iuvue9ruW3suS/neWtmCcsCiAgICAgICAgICB7CiAg
ICAgICAgICAgIGJ0bjogJCgnI3Fvcy1zdWJtaXQnKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6
ICfkv53lrZjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSBz
dGF0ZS5xb3NEaXJ0eSA9IGZhbHNlOwogICAgICB9KTsKCiAgICAgIC8qIE5pZ2h0IENhbXB1cyBG
cmVlIFdpbmRvdyBGb3JtICovCiAgICAgIGZ1bmN0aW9uIG5vcm1hbGl6ZUhobW1JbnB1dChyYXcp
IHsKICAgICAgICBjb25zdCBjbGVhbmVkID0gU3RyaW5nKHJhdyB8fCAnJykudHJpbSgpLnJlcGxh
Y2UoL++8mi9nLCAnOicpOwogICAgICAgIGNvbnN0IG0gPSAvXihcZHsxLDJ9KTooWzAtNV1cZCkk
Ly5leGVjKGNsZWFuZWQpOwogICAgICAgIGlmICghbSkgcmV0dXJuIG51bGw7CiAgICAgICAgY29u
c3QgaCA9IE51bWJlcihtWzFdKTsKICAgICAgICBjb25zdCBtaW4gPSBOdW1iZXIobVsyXSk7CiAg
ICAgICAgaWYgKGggPT09IDI0ICYmIG1pbiA9PT0gMCkgcmV0dXJuICcwMDowMCc7CiAgICAgICAg
aWYgKGggPCAwIHx8IGggPiAyMykgcmV0dXJuIG51bGw7CiAgICAgICAgcmV0dXJuIGAke1N0cmlu
ZyhoKS5wYWRTdGFydCgyLCAnMCcpfToke1N0cmluZyhtaW4pLnBhZFN0YXJ0KDIsICcwJyl9YDsK
ICAgICAgfQogICAgICBmdW5jdGlvbiBjb21wdXRlTmlnaHRQcmV2aWV3KHN0YXJ0U3RyLCBlbmRT
dHIpIHsKICAgICAgICBjb25zdCBzID0gbm9ybWFsaXplSGhtbUlucHV0KHN0YXJ0U3RyKTsKICAg
ICAgICBjb25zdCBlID0gbm9ybWFsaXplSGhtbUlucHV0KGVuZFN0cik7CiAgICAgICAgaWYgKCFz
IHx8ICFlKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBbc2gsIHNtXSA9IHMuc3BsaXQoJzon
KS5tYXAoTnVtYmVyKTsKICAgICAgICBjb25zdCBbZWgsIGVtXSA9IGUuc3BsaXQoJzonKS5tYXAo
TnVtYmVyKTsKICAgICAgICBjb25zdCBzTWluID0gc2ggKiA2MCArIHNtOwogICAgICAgIGNvbnN0
IGVNaW4gPSBlaCAqIDYwICsgZW07CiAgICAgICAgaWYgKHNNaW4gPT09IGVNaW4pIHJldHVybiBu
dWxsOwogICAgICAgIGNvbnN0IGR1ciA9IChlTWluIC0gc01pbiArIDE0NDApICUgMTQ0MDsKICAg
ICAgICBpZiAoZHVyIDwgMTAgfHwgZHVyID4gMTQzMCkgcmV0dXJuIG51bGw7CiAgICAgICAgY29u
c3QgZWZmUyA9IChzTWluICsgMSkgJSAxNDQwOwogICAgICAgIGNvbnN0IGVmZkUgPSAoZU1pbiAt
IDMgKyAxNDQwKSAlIDE0NDA7CiAgICAgICAgY29uc3QgZm10ID0gbSA9PiBgJHtTdHJpbmcoTWF0
aC5mbG9vcihtIC8gNjApKS5wYWRTdGFydCgyLCAnMCcpfToke1N0cmluZyhtICUgNjApLnBhZFN0
YXJ0KDIsICcwJyl9YDsKICAgICAgICByZXR1cm4geyBzdGFydDogcywgZW5kOiBlLCBlZmZTdGFy
dDogZm10KGVmZlMpLCBlZmZFbmQ6IGZtdChlZmZFKSB9OwogICAgICB9CiAgICAgIGZ1bmN0aW9u
IHN5bmNOaWdodEZyZWVTd2l0Y2goKSB7CiAgICAgICAgY29uc3Qgc3cgPSAkKCcjc2V0LW5pZ2h0
LWVuYWJsZWQnKTsKICAgICAgICBpZiAoIXN3KSByZXR1cm47CiAgICAgICAgc3cuY2xhc3NMaXN0
LnRvZ2dsZSgnb24nLCBzdGF0ZS5uaWdodEZyZWVFbmFibGVkKTsKICAgICAgICBzdy5zZXRBdHRy
aWJ1dGUoJ2FyaWEtY2hlY2tlZCcsIFN0cmluZyhzdGF0ZS5uaWdodEZyZWVFbmFibGVkKSk7CiAg
ICAgIH0KICAgICAgZnVuY3Rpb24gc3luY05pZ2h0RnJlZVZpc3VhbHMoKSB7CiAgICAgICAgY29u
c3QgYmFkZ2UgPSAkKCcjbmlnaHQtZnJlZS1iYWRnZScpOwogICAgICAgIGNvbnN0IGhlbHBFbCA9
ICQoJyNuaWdodC1mcmVlLWhlbHAnKTsKICAgICAgICBjb25zdCBwcmV2aWV3ID0gY29tcHV0ZU5p
Z2h0UHJldmlldygkKCcjc2V0LW5pZ2h0LXN0YXJ0JykudmFsdWUsICQoJyNzZXQtbmlnaHQtZW5k
JykudmFsdWUpOwogICAgICAgIGNvbnN0IGVmZlN0YXJ0ID0gcHJldmlldyA/IHByZXZpZXcuZWZm
U3RhcnQgOiAoc3RhdGUubmlnaHRGcmVlRWZmZWN0aXZlU3RhcnQgfHwgJzAwOjAxJyk7CiAgICAg
ICAgY29uc3QgZWZmRW5kID0gcHJldmlldyA/IHByZXZpZXcuZWZmRW5kIDogKHN0YXRlLm5pZ2h0
RnJlZUVmZmVjdGl2ZUVuZCB8fCAnMDQ6NTcnKTsKICAgICAgICBjb25zdCByYXdFbmQgPSBwcmV2
aWV3ID8gcHJldmlldy5lbmQgOiAoc3RhdGUubmlnaHRGcmVlRW5kIHx8ICcwNTowMCcpOwogICAg
ICAgIGlmIChiYWRnZSkgewogICAgICAgICAgaWYgKCFzdGF0ZS5uaWdodEZyZWVFbmFibGVkKSB7
CiAgICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSc7CiAgICAgICAgICAgIGJhZGdl
LnRleHRDb250ZW50ID0gJ+W3suWFs+mXrSc7CiAgICAgICAgICB9IGVsc2UgaWYgKHN0YXRlLm5p
Z2h0RnJlZUFjdGl2ZU5vdyAmJiAhc3RhdGUubmlnaHRGcmVlRGlydHkpIHsKICAgICAgICAgICAg
YmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIGdvb2QnOwogICAgICAgICAgICBiYWRnZS50ZXh0Q29u
dGVudCA9IGDwn4yZIOeUn+aViOS4re+8iCR7ZWZmU3RhcnR94oCTJHtlZmZFbmR977yJYDsKICAg
ICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSB3YXJu
JzsKICAgICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSBg5b6F5ZG95Lit77yIJHtlZmZTdGFy
dH3igJMke2VmZkVuZH3nlJ/mlYjvvIlgOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBp
ZiAoaGVscEVsKSB7CiAgICAgICAgICBoZWxwRWwudGV4dENvbnRlbnQgPSBg6Ziy6K6h6LS55a6J
5YWo57yT5Yay77ya5a6i5oi356uv5q+PNjDnp5Loh6rliqjlkIzmraXvvIzmnI3liqHnq6/lrp7p
mYXkuo4ke2VmZlN0YXJ0feW8gOWQr+ebtOi/nuOAgSR7ZWZmRW5kfeaPkOWJjTPliIbpkp/liIfl
m57nuq9JUHY25YWN5rWB77yM6Ziy5q2iJHtyYXdFbmR96K6h6LS55oGi5aSN5ZCO5YG36LeR5qCh
5Zut572R5rWB6YeP44CC6aaW5qyh5Y2H57qn5ZCO6K+36K6p5bey5a+85YWl5pen6K6i6ZiF55qE
5a6i5oi356uv54K55LiA5qyh44CM5Yi35paw6K6i6ZiF44CN77yI5q2k5ZCO5q+P5aSp5Yiw54K5
6Ieq5Yqo5YiH5o2i77yJ77yb5YiH5Zue5pe2Q2xhc2jkuI3kvJrkuLvliqjmlq3lvIDlt7Llu7rn
q4vnmoTmjIHnu63ov57mjqXvvIzor7fli7/ot6gke3Jhd0VuZH3mjILljZXov57mjqXnm7Tov57l
pKfmlofku7bkuIvovb3jgIJgOwogICAgICAgIH0KICAgICAgfQogICAgICAkKCcjc2V0LW5pZ2h0
LWVuYWJsZWQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBzdGF0
ZS5uaWdodEZyZWVFbmFibGVkID0gIXN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQ7CiAgICAgICAgc3Rh
dGUubmlnaHRGcmVlRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNOaWdodEZyZWVTd2l0Y2goKTsK
ICAgICAgICBzeW5jTmlnaHRGcmVlVmlzdWFscygpOwogICAgICB9KTsKICAgICAgJCgnI3NldC1u
aWdodC1zdGFydCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4gewogICAgICAgIHN0
YXRlLm5pZ2h0RnJlZURpcnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jTmlnaHRGcmVlVmlzdWFscygp
OwogICAgICB9KTsKICAgICAgJCgnI3NldC1uaWdodC1lbmQnKS5hZGRFdmVudExpc3RlbmVyKCdp
bnB1dCcsICgpID0+IHsKICAgICAgICBzdGF0ZS5uaWdodEZyZWVEaXJ0eSA9IHRydWU7CiAgICAg
ICAgc3luY05pZ2h0RnJlZVZpc3VhbHMoKTsKICAgICAgfSk7CiAgICAgICQoJyNuaWdodC1wcmVz
ZXRzJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAgICBjb25zdCBidG4g
PSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b25bZGF0YS1uaWdodC1zdGFydF0nKTsKICAgICAgICBp
ZiAoIWJ0bikgcmV0dXJuOwogICAgICAgICQoJyNzZXQtbmlnaHQtc3RhcnQnKS52YWx1ZSA9IGJ0
bi5kYXRhc2V0Lm5pZ2h0U3RhcnQ7CiAgICAgICAgJCgnI3NldC1uaWdodC1lbmQnKS52YWx1ZSA9
IGJ0bi5kYXRhc2V0Lm5pZ2h0RW5kOwogICAgICAgIHN0YXRlLm5pZ2h0RnJlZURpcnR5ID0gdHJ1
ZTsKICAgICAgICBzeW5jTmlnaHRGcmVlVmlzdWFscygpOwogICAgICB9KTsKICAgICAgJCgnI25p
Z2h0LWZyZWUtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewog
ICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCBzID0gbm9ybWFsaXplSGht
bUlucHV0KCQoJyNzZXQtbmlnaHQtc3RhcnQnKS52YWx1ZSk7CiAgICAgICAgY29uc3QgZW5kVmFs
ID0gbm9ybWFsaXplSGhtbUlucHV0KCQoJyNzZXQtbmlnaHQtZW5kJykudmFsdWUpOwogICAgICAg
IGlmICghcyB8fCAhZW5kVmFsKSB7CiAgICAgICAgICB0b2FzdCgn6K+35oyJMjTlsI/ml7bliLZI
SDpNTeWhq+WGmei1t+atouaXtumXtO+8iOS+i+WmgjAwOjAw5LiOMDU6MDDvvIknLCB0cnVlKTsK
ICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcHJldmlldyA9IGNvbXB1
dGVOaWdodFByZXZpZXcocywgZW5kVmFsKTsKICAgICAgICBpZiAoIXByZXZpZXcpIHsKICAgICAg
ICAgIHRvYXN0KCflhY3otLnml7bmrrXmgLvml7bplb/pnIDlnKgxMOWIhumSn+iHszIz5bCP5pe2
NTDliIbpkp/kuYvpl7TvvIzkuJTotbfmraLml7bpl7TkuI3og73nm7jlkIwnLCB0cnVlKTsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgJCgnI3NldC1uaWdodC1zdGFydCcpLnZh
bHVlID0gczsKICAgICAgICAkKCcjc2V0LW5pZ2h0LWVuZCcpLnZhbHVlID0gZW5kVmFsOwogICAg
ICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgICcvc2VydmVyLXF1b3RhJywK
ICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7CiAgICAgICAgICAgIG5pZ2h0X2ZyZWVfZW5h
YmxlZDogc3RhdGUubmlnaHRGcmVlRW5hYmxlZCwKICAgICAgICAgICAgbmlnaHRfZnJlZV9zdGFy
dDogcywKICAgICAgICAgICAgbmlnaHRfZnJlZV9lbmQ6IGVuZFZhbAogICAgICAgICAgfSwKICAg
ICAgICAgIHN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQKICAgICAgICAgICAgPyBg5aSc6Ze05YWN6LS5
55u06L+e5bey5byA5ZCv77yI5a6e6ZmF55Sf5pWI56qX5Y+jICR7cHJldmlldy5lZmZTdGFydH3i
gJMke3ByZXZpZXcuZWZmRW5kfe+8iWAKICAgICAgICAgICAgOiAn5aSc6Ze05YWN6LS555u06L+e
6K6+572u5bey5L+d5a2Y77yI5b2T5YmN5YWz6Zet77yJJywKICAgICAgICAgIHsKICAgICAgICAg
ICAgYnRuOiAkKCcjbmlnaHQtc3VibWl0JyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d
5a2Y5Lit4oCmJwogICAgICAgICAgfQogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgewogICAg
ICAgICAgc3RhdGUubmlnaHRGcmVlRGlydHkgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0pOwoK
ICAgICAgLyogU2VydmVyIEhlYWx0aCAoNXMgaW5kZXBlbmRlbnQgcG9sbGluZyB2aWEgR0VUIGFw
aS9zeXN0ZW0pICovCiAgICAgIGZ1bmN0aW9uIGZvcm1hdFVwdGltZShzZWMpIHsKICAgICAgICBp
ZiAoc2VjID09PSBudWxsIHx8IHNlYyA9PT0gdW5kZWZpbmVkIHx8ICFOdW1iZXIuaXNGaW5pdGUo
TnVtYmVyKHNlYykpIHx8IE51bWJlcihzZWMpIDwgMCkgcmV0dXJuICfigJQnOwogICAgICAgIGNv
bnN0IHRvdGFsID0gTWF0aC5mbG9vcihOdW1iZXIoc2VjKSk7CiAgICAgICAgY29uc3QgZCA9IE1h
dGguZmxvb3IodG90YWwgLyA4NjQwMCk7CiAgICAgICAgY29uc3QgaCA9IE1hdGguZmxvb3IoKHRv
dGFsICUgODY0MDApIC8gMzYwMCk7CiAgICAgICAgY29uc3QgbSA9IE1hdGguZmxvb3IoKHRvdGFs
ICUgMzYwMCkgLyA2MCk7CiAgICAgICAgY29uc3QgcyA9IHRvdGFsICUgNjA7CiAgICAgICAgaWYg
KGQgPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2R95aSpICR7aH3lsI/ml7YgJHttfeWIhmA7CiAg
ICAgICAgaWYgKGggPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2h95bCP5pe2ICR7bX3liIZgOwog
ICAgICAgIGlmIChtID4gMCkgcmV0dXJuIGDlt7Lov5DooYwgJHttfeWIhiAke3N956eSYDsKICAg
ICAgICByZXR1cm4gYOW3sui/kOihjCAke3N956eSYDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
c2V0U3lzQmFyKHZhbElkLCBiYXJJZCwgcGN0KSB7CiAgICAgICAgY29uc3QgdmFsRWwgPSAkKHZh
bElkKTsKICAgICAgICBjb25zdCBiYXJFbCA9ICQoYmFySWQpOwogICAgICAgIGlmIChwY3QgPT09
IG51bGwgfHwgcGN0ID09PSB1bmRlZmluZWQgfHwgIU51bWJlci5pc0Zpbml0ZShOdW1iZXIocGN0
KSkpIHsKICAgICAgICAgIHZhbEVsLnRleHRDb250ZW50ID0gJ+KAlCc7CiAgICAgICAgICBiYXJF
bC5zdHlsZS53aWR0aCA9ICcwJSc7CiAgICAgICAgICBiYXJFbC5jbGFzc05hbWUgPSAnJzsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgbiA9IE1hdGgubWF4KDAsIE1h
dGgubWluKDEwMCwgTnVtYmVyKHBjdCkpKTsKICAgICAgICB2YWxFbC50ZXh0Q29udGVudCA9IGAk
e24udG9GaXhlZCgxKX0lYDsKICAgICAgICBiYXJFbC5zdHlsZS53aWR0aCA9IGAke24udG9GaXhl
ZCgxKX0lYDsKICAgICAgICBiYXJFbC5jbGFzc05hbWUgPSBuID49IDkwID8gJ2RhbmdlcicgOiBu
ID49IDc1ID8gJ3dhcm4nIDogJyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlclN5c3Rl
bShkYXRhKSB7CiAgICAgICAgY29uc3Qgc2IgPSBkYXRhLnNpbmdfYm94IHx8IHt9OwogICAgICAg
IGNvbnN0IGJhZGdlID0gJCgnI3N5cy1zdGF0dXMtYmFkZ2UnKTsKICAgICAgICBjb25zdCBzdCA9
IFN0cmluZyhzYi5hY3RpdmVfc3RhdGUgfHwgJ3Vua25vd24nKTsKICAgICAgICBpZiAoc3QgPT09
ICdhY3RpdmUnKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZ29vZCc7CiAg
ICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfov5DooYzkuK0nOwogICAgICAgIH0gZWxzZSBp
ZiAoc3QgPT09ICdkcnktcnVuJykgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdl
IGFjY2VudCc7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfmspnnm5LpooTop4gnOwog
ICAgICAgIH0gZWxzZSBpZiAoc3QgPT09ICdpbmFjdGl2ZScgfHwgc3QgPT09ICdmYWlsZWQnIHx8
IHN0ID09PSAnZGVhY3RpdmF0aW5nJykgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2Jh
ZGdlIGRhbmdlcic7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICflt7LlgZzmraInOwog
ICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UnOwogICAg
ICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSBzdCA9PT0gJ3Vua25vd24nID8gJ+eKtuaAgeacquef
pScgOiBzdDsKICAgICAgICB9CiAgICAgICAgJCgnI3N5cy11cHRpbWUnKS50ZXh0Q29udGVudCA9
IGZvcm1hdFVwdGltZShzYi51cHRpbWVfc2Vjb25kcyk7CiAgICAgICAgc2V0U3lzQmFyKCcjc3lz
LWNwdS12YWwnLCAnI3N5cy1jcHUtYmFyJywgZGF0YS5jcHVfcGVyY2VudCk7CiAgICAgICAgc2V0
U3lzQmFyKCcjc3lzLW1lbS12YWwnLCAnI3N5cy1tZW0tYmFyJywgZGF0YS5tZW1vcnkgPyBkYXRh
Lm1lbW9yeS5wZXJjZW50IDogbnVsbCk7CiAgICAgICAgc2V0U3lzQmFyKCcjc3lzLWRpc2stdmFs
JywgJyNzeXMtZGlzay1iYXInLCBkYXRhLmRpc2sgPyBkYXRhLmRpc2sucGVyY2VudCA6IG51bGwp
OwoKICAgICAgICBjb25zdCBwYXJ0cyA9IFtdOwogICAgICAgIGlmIChkYXRhLm1lbW9yeSAmJiBk
YXRhLm1lbW9yeS50b3RhbF9ieXRlcykgewogICAgICAgICAgcGFydHMucHVzaChg5YaF5a2YICR7
Zm9ybWF0Qnl0ZXMoZGF0YS5tZW1vcnkudXNlZF9ieXRlcyl9IC8gJHtmb3JtYXRCeXRlcyhkYXRh
Lm1lbW9yeS50b3RhbF9ieXRlcyl9YCk7CiAgICAgICAgfQogICAgICAgIGlmIChkYXRhLmRpc2sg
JiYgZGF0YS5kaXNrLnRvdGFsX2J5dGVzKSB7CiAgICAgICAgICBwYXJ0cy5wdXNoKGDno4Hnm5gg
JHtmb3JtYXRCeXRlcyhkYXRhLmRpc2sudXNlZF9ieXRlcyl9IC8gJHtmb3JtYXRCeXRlcyhkYXRh
LmRpc2sudG90YWxfYnl0ZXMpfWApOwogICAgICAgIH0KICAgICAgICAkKCcjc3lzLWRldGFpbCcp
LnRleHRDb250ZW50ID0gcGFydHMubGVuZ3RoCiAgICAgICAgICA/IGAke3BhcnRzLmpvaW4oJyDC
tyAnKX0gwrcg5q+PIDUg56eS5Yi35pawYAogICAgICAgICAgOiAoc3QgPT09ICdkcnktcnVuJyA/
ICfmspnnm5LpooTop4jmqKHlvI/vvIjml6Dlrr/kuLvmnLrotYTmupDmlbDmja7vvIknIDogJ+W9
k+WJjeeOr+Wig+aaguS4jeaUr+aMgeS4u+acuui1hOa6kOmHh+mbhicpOwogICAgICB9CgogICAg
ICBhc3luYyBmdW5jdGlvbiBsb2FkU3lzdGVtKCkgewogICAgICAgIGlmIChzdGF0ZS5zeXNMb2Fk
aW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUuc3lzTG9hZGluZyA9IHRydWU7CiAgICAgICAgdHJ5
IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvc3lzdGVtJyk7CiAgICAg
ICAgICByZW5kZXJTeXN0ZW0oZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoXykgewogICAgICAgICAg
JCgnI3N5cy1kZXRhaWwnKS50ZXh0Q29udGVudCA9ICflgaXlurfnm5HmjqfmmoLml7bkuI3lj6/n
lKjvvIzlsIboh6rliqjph43or5XigKYnOwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBz
dGF0ZS5zeXNMb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICAvKiBEaXJl
Y3QgUnVsZXMgKExlZnQtUmlnaHQgU3BsaXQgUGFuZSArIGVUTEQrMSBOb3JtYWxpemF0aW9uKSAq
LwogICAgICBjb25zdCBNVUxUSV9QQVJUX1NVRkZJWEVTID0gbmV3IFNldChbCiAgICAgICAgJ2Vk
dS5jbicsICdnb3YuY24nLCAnY29tLmNuJywgJ25ldC5jbicsICdvcmcuY24nLCAnYWMuY24nLCAn
bWlsLmNuJywKICAgICAgICAnY28udWsnLCAnYWMudWsnLCAnb3JnLnVrJywgJ2dvdi51aycsCiAg
ICAgICAgJ2NvLmpwJywgJ2FjLmpwJywgJ25lLmpwJywgJ29yLmpwJywgJ2dvLmpwJywKICAgICAg
ICAnY29tLmhrJywgJ2VkdS5oaycsICdnb3YuaGsnLCAnb3JnLmhrJywKICAgICAgICAnY29tLnR3
JywgJ2VkdS50dycsICdnb3YudHcnLCAnb3JnLnR3JywKICAgICAgICAnY29tLmF1JywgJ2VkdS5h
dScsICdnb3YuYXUnLAogICAgICAgICdjb20uc2cnLCAnZWR1LnNnJywKICAgICAgICAnY28ua3In
LCAnYWMua3InCiAgICAgIF0pOwoKICAgICAgY29uc3QgRFJfR1JPVVBfTUVUQSA9IHsKICAgICAg
ICBjbl9wYXBlcnM6IHsgdGl0bGU6ICfkuK3mloforrrmloflupMnLCBkZXNjOiAn55+l572RIC8g
5LiH5pa5IC8g57u05pmuIC8g6LaF5pif562JJyB9LAogICAgICAgIGVuX3BhcGVyczogeyB0aXRs
ZTogJ+iLseaWh+iuuuaWh+W6kycsIGRlc2M6ICdJRUVFIC8gRWxzZXZpZXIgLyBTcHJpbmdlciAv
IE5hdHVyZSDnrYknIH0sCiAgICAgICAgY2FtcHVzX2NvbW1vbjogeyB0aXRsZTogJ+aVmeiCsue9
kSBlZHUuY24nLCBkZXNjOiAn5YWo5Zu96auY5qCh5Y+K56eR56CU6Zmi5omA5Z+f5ZCNJyB9LAog
ICAgICAgIGN1c3RvbTogeyB0aXRsZTogJ+iHquWumuS5ieebtOi/nue9keermScsIGRlc2M6ICfm
iYvliqjmt7vliqDnmoTlhbbku5borrrmlofmiJbmoKHlm63nq5nngrknIH0KICAgICAgfTsKCiAg
ICAgIGZ1bmN0aW9uIG5vcm1hbGl6ZVJvb3REb21haW4ocmF3KSB7CiAgICAgICAgbGV0IHMgPSBT
dHJpbmcocmF3IHx8ICcnKS50cmltKCk7CiAgICAgICAgaWYgKCFzKSByZXR1cm4gJyc7CiAgICAg
ICAgcyA9IHMucmVwbGFjZSgvXi1ccyovLCAnJykudHJpbSgpOwogICAgICAgIGNvbnN0IHJ1bGVN
YXRjaCA9IC9eRE9NQUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHMpOwog
ICAgICAgIGlmIChydWxlTWF0Y2gpIHMgPSBydWxlTWF0Y2hbMV0udHJpbSgpOwogICAgICAgIHMg
PSBzLnJlcGxhY2UoL15bYS16QS1aXVthLXpBLVowLTkrLi1dKjpcL1wvLywgJycpOwogICAgICAg
IHMgPSBzLnNwbGl0KC9bLz8jXS8pWzBdOwogICAgICAgIGlmIChzLmluY2x1ZGVzKCdAJykpIHMg
PSBzLnNwbGl0KCdAJykucG9wKCk7CiAgICAgICAgaWYgKHMuc3RhcnRzV2l0aCgnWycpKSByZXR1
cm4gJyc7CiAgICAgICAgcyA9IHMuc3BsaXQoJzonKVswXS50b0xvd2VyQ2FzZSgpLnJlcGxhY2Uo
L15cLit8XC4rJC9nLCAnJyk7CiAgICAgICAgaWYgKCFzIHx8IHMubGVuZ3RoID4gMjUzIHx8ICFz
LmluY2x1ZGVzKCcuJykpIHJldHVybiAnJzsKICAgICAgICBpZiAoL15cZCsoPzpcLlxkKyl7M30k
Ly50ZXN0KHMpKSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgbGFiZWxzID0gcy5zcGxpdCgnLicp
OwogICAgICAgIGZvciAoY29uc3QgbGJsIG9mIGxhYmVscykgewogICAgICAgICAgaWYgKCEvXlth
LXowLTldKD86W2EtejAtOS1dezAsNjF9W2EtejAtOV0pPyQvLnRlc3QobGJsKSkgcmV0dXJuICcn
OwogICAgICAgIH0KICAgICAgICBpZiAoIS9bYS16XS8udGVzdChsYWJlbHNbbGFiZWxzLmxlbmd0
aCAtIDFdKSkgcmV0dXJuICcnOwogICAgICAgIGlmIChNVUxUSV9QQVJUX1NVRkZJWEVTLmhhcyhz
KSkgcmV0dXJuIHM7CiAgICAgICAgaWYgKGxhYmVscy5sZW5ndGggPj0gMyAmJiBNVUxUSV9QQVJU
X1NVRkZJWEVTLmhhcyhsYWJlbHMuc2xpY2UoLTIpLmpvaW4oJy4nKSkpIHsKICAgICAgICAgIHJl
dHVybiBsYWJlbHMuc2xpY2UoLTMpLmpvaW4oJy4nKTsKICAgICAgICB9CiAgICAgICAgcmV0dXJu
IGxhYmVscy5zbGljZSgtMikuam9pbignLicpOwogICAgICB9CgogICAgICBmdW5jdGlvbiBnZXRH
cm91cElkcygpIHsKICAgICAgICBjb25zdCBpZHMgPSBBcnJheS5pc0FycmF5KHN0YXRlLmRyRGF0
YS5hbGxfZ3JvdXBzKSAmJiBzdGF0ZS5kckRhdGEuYWxsX2dyb3Vwcy5sZW5ndGgKICAgICAgICAg
ID8gc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMKICAgICAgICAgIDogWydjbl9wYXBlcnMnLCAnZW5f
cGFwZXJzJywgJ2NhbXB1c19jb21tb24nLCAnY3VzdG9tJ107CiAgICAgICAgcmV0dXJuIGlkczsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0UHJlc2V0SW5mbyhnaWQpIHsKICAgICAgICBjb25z
dCBwcmVzZXRzID0gc3RhdGUuZHJEYXRhLnByZXNldHMgfHwge307CiAgICAgICAgbGV0IGVudHJ5
ID0gbnVsbDsKICAgICAgICBpZiAoQXJyYXkuaXNBcnJheShwcmVzZXRzKSkgewogICAgICAgICAg
ZW50cnkgPSBwcmVzZXRzLmZpbmQocCA9PiBwICYmIHAuaWQgPT09IGdpZCkgfHwgbnVsbDsKICAg
ICAgICB9IGVsc2UgaWYgKHByZXNldHMgJiYgdHlwZW9mIHByZXNldHMgPT09ICdvYmplY3QnKSB7
CiAgICAgICAgICBlbnRyeSA9IHByZXNldHNbZ2lkXSB8fCBudWxsOwogICAgICAgIH0KICAgICAg
ICBjb25zdCBmYWxsYmFjayA9IERSX0dST1VQX01FVEFbZ2lkXSB8fCB7IHRpdGxlOiBnaWQsIGRl
c2M6ICcnIH07CiAgICAgICAgbGV0IHJhd0RvbWFpbnMgPSBbXTsKICAgICAgICBpZiAoQXJyYXku
aXNBcnJheShlbnRyeSkpIHJhd0RvbWFpbnMgPSBlbnRyeTsKICAgICAgICBlbHNlIGlmIChlbnRy
eSAmJiB0eXBlb2YgZW50cnkgPT09ICdvYmplY3QnKSByYXdEb21haW5zID0gZW50cnkuZG9tYWlu
cyB8fCBlbnRyeS5zaXRlcyB8fCBbXTsKICAgICAgICBjb25zdCBkb21haW5zID0gcmF3RG9tYWlu
cy5tYXAoaXRlbSA9PiB7CiAgICAgICAgICBpZiAodHlwZW9mIGl0ZW0gPT09ICdzdHJpbmcnKSBy
ZXR1cm4geyBkb21haW46IGl0ZW0sIGxhYmVsOiBpdGVtIH07CiAgICAgICAgICByZXR1cm4geyBk
b21haW46IFN0cmluZyhpdGVtLmRvbWFpbiB8fCAnJyksIGxhYmVsOiBTdHJpbmcoaXRlbS5sYWJl
bCB8fCBpdGVtLm5hbWUgfHwgaXRlbS5kb21haW4gfHwgJycpIH07CiAgICAgICAgfSkuZmlsdGVy
KGl0ZW0gPT4gaXRlbS5kb21haW4pOwogICAgICAgIHJldHVybiB7CiAgICAgICAgICBpZDogZ2lk
LAogICAgICAgICAgdGl0bGU6IChlbnRyeSAmJiAhQXJyYXkuaXNBcnJheShlbnRyeSkgJiYgKGVu
dHJ5LnRpdGxlIHx8IGVudHJ5Lm5hbWUpKSB8fCBmYWxsYmFjay50aXRsZSwKICAgICAgICAgIGRl
c2M6IChlbnRyeSAmJiAhQXJyYXkuaXNBcnJheShlbnRyeSkgJiYgZW50cnkuZGVzYykgfHwgZmFs
bGJhY2suZGVzYywKICAgICAgICAgIGRvbWFpbnMKICAgICAgICB9OwogICAgICB9CgogICAgICBh
c3luYyBmdW5jdGlvbiBsb2FkRGlyZWN0UnVsZXMoKSB7CiAgICAgICAgaWYgKHN0YXRlLmRyTG9h
ZGluZykgcmV0dXJuOwogICAgICAgIHN0YXRlLmRyTG9hZGluZyA9IHRydWU7CiAgICAgICAgdHJ5
IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvZGlyZWN0LXJ1bGVzJyk7
CiAgICAgICAgICBzdGF0ZS5kckRhdGEgPSB7CiAgICAgICAgICAgIHByZXNldHM6IGRhdGEucHJl
c2V0cyB8fCB7fSwKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFycmF5LmlzQXJyYXkoZGF0
YS5lbmFibGVkX2dyb3VwcykgPyBkYXRhLmVuYWJsZWRfZ3JvdXBzIDogWydjdXN0b20nXSwKICAg
ICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXkuaXNBcnJheShkYXRhLmRpc2FibGVkX2Rv
bWFpbnMpID8gZGF0YS5kaXNhYmxlZF9kb21haW5zIDogW10sCiAgICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBBcnJheS5pc0FycmF5KGRhdGEuY3VzdG9tX2VudHJpZXMpID8gZGF0YS5jdXN0b21f
ZW50cmllcyA6IFtdLAogICAgICAgICAgICBhbGxfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEu
YWxsX2dyb3VwcykgJiYgZGF0YS5hbGxfZ3JvdXBzLmxlbmd0aAogICAgICAgICAgICAgID8gZGF0
YS5hbGxfZ3JvdXBzCiAgICAgICAgICAgICAgOiBbJ2NuX3BhcGVycycsICdlbl9wYXBlcnMnLCAn
Y2FtcHVzX2NvbW1vbicsICdjdXN0b20nXQogICAgICAgICAgfTsKICAgICAgICAgIHN0YXRlLmRy
TG9hZGVkID0gdHJ1ZTsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgfSBj
YXRjaCAoZXJyKSB7CiAgICAgICAgICBydWxlc05hdi5pbm5lckhUTUwgPSBgPGRpdiBjbGFzcz0i
di1zdWIiIHN0eWxlPSJwYWRkaW5nOjEycHg7Y29sb3I6dmFyKC0tZGFuZ2VyKSI+5Yqg6L295aSx
6LSl77yaJHtlc2NhcGVIdG1sKGVyci5tZXNzYWdlKX08L2Rpdj5gOwogICAgICAgIH0gZmluYWxs
eSB7CiAgICAgICAgICBzdGF0ZS5kckxvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0K
CiAgICAgIGFzeW5jIGZ1bmN0aW9uIHNhdmVEaXJlY3RSdWxlcyhuZXh0UGF5bG9hZCwgc3VjY2Vz
c01zZykgewogICAgICAgIGlmIChzdGF0ZS5kclNhdmluZykgcmV0dXJuIGZhbHNlOwogICAgICAg
IHN0YXRlLmRyU2F2aW5nID0gdHJ1ZTsKICAgICAgICBjb25zdCBhZGRCdG4gPSAkKCcjZHItYWRk
LWJ0bicpOwogICAgICAgIGlmIChhZGRCdG4pIGFkZEJ0bi5kaXNhYmxlZCA9IHRydWU7CiAgICAg
ICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvZGlyZWN0LXJ1
bGVzJywgewogICAgICAgICAgICBtZXRob2Q6ICdQVVQnLAogICAgICAgICAgICBib2R5OiBKU09O
LnN0cmluZ2lmeSh7CiAgICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IG5leHRQYXlsb2FkLmVu
YWJsZWRfZ3JvdXBzLAogICAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IG5leHRQYXlsb2Fk
LmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHRQYXls
b2FkLmN1c3RvbV9lbnRyaWVzCiAgICAgICAgICAgIH0pCiAgICAgICAgICB9KTsKICAgICAgICAg
IHN0YXRlLmRyRGF0YSA9IHsKICAgICAgICAgICAgcHJlc2V0czogZGF0YS5wcmVzZXRzIHx8IHN0
YXRlLmRyRGF0YS5wcmVzZXRzLAogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuaXNB
cnJheShkYXRhLmVuYWJsZWRfZ3JvdXBzKSA/IGRhdGEuZW5hYmxlZF9ncm91cHMgOiBuZXh0UGF5
bG9hZC5lbmFibGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXku
aXNBcnJheShkYXRhLmRpc2FibGVkX2RvbWFpbnMpID8gZGF0YS5kaXNhYmxlZF9kb21haW5zIDog
bmV4dFBheWxvYWQuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6
IEFycmF5LmlzQXJyYXkoZGF0YS5jdXN0b21fZW50cmllcykgPyBkYXRhLmN1c3RvbV9lbnRyaWVz
IDogbmV4dFBheWxvYWQuY3VzdG9tX2VudHJpZXMsCiAgICAgICAgICAgIGFsbF9ncm91cHM6IEFy
cmF5LmlzQXJyYXkoZGF0YS5hbGxfZ3JvdXBzKSAmJiBkYXRhLmFsbF9ncm91cHMubGVuZ3RoID8g
ZGF0YS5hbGxfZ3JvdXBzIDogc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMKICAgICAgICAgIH07CiAg
ICAgICAgICBzdGF0ZS5kckxvYWRlZCA9IHRydWU7CiAgICAgICAgICByZW5kZXJEaXJlY3RSdWxl
cygpOwogICAgICAgICAgaWYgKHN1Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAg
ICAgcmV0dXJuIHRydWU7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICB0b2FzdChl
cnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgICByZXR1cm4gZmFsc2U7CiAgICAgICAgfSBmaW5h
bGx5IHsKICAgICAgICAgIHN0YXRlLmRyU2F2aW5nID0gZmFsc2U7CiAgICAgICAgICBjb25zdCBi
dG5BZnRlciA9ICQoJyNkci1hZGQtYnRuJyk7CiAgICAgICAgICBpZiAoYnRuQWZ0ZXIpIGJ0bkFm
dGVyLmRpc2FibGVkID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAgICBmdW5jdGlvbiBs
YXRlbmN5Q2xhc3MobXMpIHsKICAgICAgICBpZiAobXMgPT09IG51bGwgfHwgbXMgPT09IHVuZGVm
aW5lZCkgcmV0dXJuICdmYXN0JzsKICAgICAgICBpZiAobXMgPCAxNTApIHJldHVybiAnZmFzdCc7
CiAgICAgICAgaWYgKG1zIDw9IDQwMCkgcmV0dXJuICdtaWQnOwogICAgICAgIHJldHVybiAnc2xv
dyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlbmRlckRvbWFpbkNoZWNrQmFkZ2UoZG9tYWlu
KSB7CiAgICAgICAgY29uc3QgcmVzID0gc3RhdGUuZHJDaGVja3NbZG9tYWluXTsKICAgICAgICBp
ZiAoIXJlcykgcmV0dXJuICcnOwogICAgICAgIGlmIChyZXMub2spIHsKICAgICAgICAgIGNvbnN0
IGxhdEh0bWwgPSByZXMuc3RhdHVzID09PSAnc3VmZml4JwogICAgICAgICAgICA/ICc8c3BhbiBj
bGFzcz0iZHItbGF0IGZhc3QiPuWQjue8gDwvc3Bhbj4nCiAgICAgICAgICAgIDogKHR5cGVvZiBy
ZXMubGF0ZW5jeV9tcyA9PT0gJ251bWJlcicKICAgICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0i
ZHItbGF0ICR7bGF0ZW5jeUNsYXNzKHJlcy5sYXRlbmN5X21zKX0iPiR7cmVzLmxhdGVuY3lfbXN9
bXM8L3NwYW4+YAogICAgICAgICAgICAgIDogJycpOwogICAgICAgICAgcmV0dXJuIGA8c3BhbiBj
bGFzcz0iZHItc3RhdHVzIiB0aXRsZT0iJHtlc2NhcGVIdG1sKHJlcy5tZXNzYWdlIHx8ICflj6/m
raPluLjov57mjqUnKX0iPjxzcGFuIGNsYXNzPSJkci1tYXJrLW9rIj7inJM8L3NwYW4+JHtsYXRI
dG1sfTwvc3Bhbj5gOwogICAgICAgIH0KICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJkci1z
dGF0dXMiIHRpdGxlPSIke2VzY2FwZUh0bWwocmVzLm1lc3NhZ2UgfHwgJ+aXoOazlei/nuaOpScp
fSI+PHNwYW4gY2xhc3M9ImRyLW1hcmstZmFpbCI+4pyVPC9zcGFuPjwvc3Bhbj5gOwogICAgICB9
CgogICAgICBmdW5jdGlvbiBjb2xsZWN0R3JvdXBEb21haW5zKGdpZCkgewogICAgICAgIGNvbnN0
IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgY29uc3QgbGlzdCA9IGluZm8uZG9t
YWlucy5tYXAoZCA9PiBkLmRvbWFpbik7CiAgICAgICAgKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50
cmllcyB8fCBbXSkuZm9yRWFjaChlID0+IHsKICAgICAgICAgIGlmIChlLmdyb3VwID09PSBnaWQg
JiYgIWxpc3QuaW5jbHVkZXMoZS5kb21haW4pKSBsaXN0LnB1c2goZS5kb21haW4pOwogICAgICAg
IH0pOwogICAgICAgIHJldHVybiBsaXN0OwogICAgICB9CgogICAgICBmdW5jdGlvbiBjb2xsZWN0
QWxsRGlyZWN0RG9tYWlucygpIHsKICAgICAgICBjb25zdCBhbGwgPSBbXTsKICAgICAgICBjb25z
dCBzZWVuID0gbmV3IFNldCgpOwogICAgICAgIGdldEdyb3VwSWRzKCkuZm9yRWFjaChnaWQgPT4g
ewogICAgICAgICAgY29sbGVjdEdyb3VwRG9tYWlucyhnaWQpLmZvckVhY2goZCA9PiB7CiAgICAg
ICAgICAgIGlmICghc2Vlbi5oYXMoZCkpIHsgc2Vlbi5hZGQoZCk7IGFsbC5wdXNoKGQpOyB9CiAg
ICAgICAgICB9KTsKICAgICAgICB9KTsKICAgICAgICByZXR1cm4gYWxsOwogICAgICB9CgogICAg
ICBmdW5jdGlvbiBzdW1tYXJpemVDaGVja3MoZG9tYWlucykgewogICAgICAgIGxldCBjaGVja2Vk
ID0gMCwgb2sgPSAwLCBmYWlsID0gMDsKICAgICAgICBjb25zdCBsYXRzID0gW107CiAgICAgICAg
ZG9tYWlucy5mb3JFYWNoKGQgPT4gewogICAgICAgICAgY29uc3QgciA9IHN0YXRlLmRyQ2hlY2tz
W2RdOwogICAgICAgICAgaWYgKCFyKSByZXR1cm47CiAgICAgICAgICBjaGVja2VkICs9IDE7CiAg
ICAgICAgICBpZiAoci5vaykgewogICAgICAgICAgICBvayArPSAxOwogICAgICAgICAgICBpZiAo
dHlwZW9mIHIubGF0ZW5jeV9tcyA9PT0gJ251bWJlcicpIGxhdHMucHVzaChyLmxhdGVuY3lfbXMp
OwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgZmFpbCArPSAxOwogICAgICAgICAgfQog
ICAgICAgIH0pOwogICAgICAgIGNvbnN0IGF2ZyA9IGxhdHMubGVuZ3RoID8gTWF0aC5yb3VuZChs
YXRzLnJlZHVjZSgoYSwgYikgPT4gYSArIGIsIDApIC8gbGF0cy5sZW5ndGgpIDogbnVsbDsKICAg
ICAgICByZXR1cm4geyB0b3RhbDogZG9tYWlucy5sZW5ndGgsIGNoZWNrZWQsIG9rLCBmYWlsLCBh
dmcgfTsKICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gcnVuRGlyZWN0RG9tYWluQ2hlY2so
ZG9tYWlucywgbGFiZWwpIHsKICAgICAgICBpZiAoc3RhdGUuZHJDaGVja2luZykgcmV0dXJuOwog
ICAgICAgIGlmICghZG9tYWlucy5sZW5ndGgpIHsKICAgICAgICAgIHRvYXN0KCflvZPliY3msqHm
nInlj6/mo4DmtYvnmoTnvZHnq5knLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9
CiAgICAgICAgc3RhdGUuZHJDaGVja2luZyA9IHRydWU7CiAgICAgICAgcmVuZGVyRGlyZWN0UnVs
ZXMoKTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3Qo
Jy9kaXJlY3QtcnVsZXMvY2hlY2snLCB7CiAgICAgICAgICAgIG1ldGhvZDogJ1BPU1QnLAogICAg
ICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IGRvbWFpbnMgfSkKICAgICAgICAgIH0pOwog
ICAgICAgICAgKGRhdGEucmVzdWx0cyB8fCBbXSkuZm9yRWFjaChpdGVtID0+IHsKICAgICAgICAg
ICAgaWYgKGl0ZW0gJiYgaXRlbS5kb21haW4pIHN0YXRlLmRyQ2hlY2tzW2l0ZW0uZG9tYWluXSA9
IGl0ZW07CiAgICAgICAgICB9KTsKICAgICAgICAgIGNvbnN0IHMgPSBkYXRhLnN1bW1hcnkgfHwg
eyBvazogMCwgZmFpbDogMCB9OwogICAgICAgICAgdG9hc3QoYCR7bGFiZWx95a6M5oiQ77ya6L+e
6YCaICR7cy5va33vvIzlpLHotKUgJHtzLmZhaWx9YCk7CiAgICAgICAgfSBjYXRjaCAoZXJyKSB7
CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgfSBmaW5hbGx5IHsK
ICAgICAgICAgIHN0YXRlLmRyQ2hlY2tpbmcgPSBmYWxzZTsKICAgICAgICAgIHJlbmRlckRpcmVj
dFJ1bGVzKCk7CiAgICAgICAgfQogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJEaXJlY3RS
dWxlcygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAg
Y29uc3QgZW5hYmxlZFNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzIHx8
IFtdKTsKICAgICAgICBjb25zdCBkaXNhYmxlZFNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRp
c2FibGVkX2RvbWFpbnMgfHwgW10pOwogICAgICAgIGNvbnN0IGN1c3RvbUVudHJpZXMgPSBzdGF0
ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW107CiAgICAgICAgY29uc3QgYWN0aXZlQ2F0ID0g
c3RhdGUuZHJBY3RpdmVDYXQ7CgogICAgICAgIGNvbnN0IGNvbmZpZ3VyZWRVc2VycyA9IHN0YXRl
LnVzZXJzLmZpbHRlcih1ID0+IEFycmF5LmlzQXJyYXkodS5kaXJlY3RfcnVsZV9ncm91cHMpICYm
IHUuZGlyZWN0X3J1bGVfZ3JvdXBzLmxlbmd0aCA+IDApLmxlbmd0aDsKICAgICAgICBjb25zdCBn
bG9iYWxTdW1tYXJ5ID0gc3VtbWFyaXplQ2hlY2tzKGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCkp
OwogICAgICAgIGNvbnN0IGdsb2JhbEF2Z0h0bWwgPSBnbG9iYWxTdW1tYXJ5LmF2ZyAhPT0gbnVs
bAogICAgICAgICAgPyBgPHNwYW4gY2xhc3M9ImRyLWxhdCAke2xhdGVuY3lDbGFzcyhnbG9iYWxT
dW1tYXJ5LmF2Zyl9Ij7lnYcgJHtnbG9iYWxTdW1tYXJ5LmF2Z31tczwvc3Bhbj5gCiAgICAgICAg
ICA6ICcnOwogICAgICAgIGNvbnN0IGdsb2JhbFN0YXR1c0h0bWwgPSBzdGF0ZS5kckNoZWNraW5n
CiAgICAgICAgICA/ICc8c3BhbiBjbGFzcz0iZHItbWluaS1zcGluIj48L3NwYW4+PHNwYW4gY2xh
c3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luOjAiPuajgOa1i+S4reKApjwvc3Bhbj4nCiAgICAgICAg
ICA6IChnbG9iYWxTdW1tYXJ5LmNoZWNrZWQKICAgICAgICAgICAgPyBgPHNwYW4gY2xhc3M9ImRy
LXN0YXQtb2siPuKckyAke2dsb2JhbFN1bW1hcnkub2t9PC9zcGFuPjxzcGFuIGNsYXNzPSJkci1z
dGF0LWZhaWwiPuKclSAke2dsb2JhbFN1bW1hcnkuZmFpbH08L3NwYW4+JHtnbG9iYWxBdmdIdG1s
fWAKICAgICAgICAgICAgOiBgPHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0ibWFyZ2luOjAiPuWF
sSAke2dsb2JhbFN1bW1hcnkudG90YWx9IOermSDCtyDmnKrmo4DmtYs8L3NwYW4+YCk7CgogICAg
ICAgIHJ1bGVzTmF2LmlubmVySFRNTCA9IGdyb3VwSWRzLm1hcChnaWQgPT4gewogICAgICAgICAg
Y29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICAgIGNvbnN0IGlzR3JvdXBP
biA9IGVuYWJsZWRTZXQuaGFzKGdpZCk7CiAgICAgICAgICBjb25zdCBjdXN0b21Jbkdyb3VwID0g
Y3VzdG9tRW50cmllcy5maWx0ZXIoZSA9PiBlLmdyb3VwID09PSBnaWQpOwogICAgICAgICAgY29u
c3QgdG90YWxDb3VudCA9IGluZm8uZG9tYWlucy5sZW5ndGggKyBjdXN0b21Jbkdyb3VwLmxlbmd0
aDsKICAgICAgICAgIGNvbnN0IG9uQ291bnQgPSBpbmZvLmRvbWFpbnMuZmlsdGVyKGQgPT4gIWRp
c2FibGVkU2V0LmhhcyhkLmRvbWFpbikpLmxlbmd0aAogICAgICAgICAgICArIGN1c3RvbUluR3Jv
dXAuZmlsdGVyKGUgPT4gZS5lbmFibGVkICE9PSBmYWxzZSkubGVuZ3RoOwogICAgICAgICAgcmV0
dXJuIGA8ZGl2IGNsYXNzPSJydWxlLWNhdCR7YWN0aXZlQ2F0ID09PSBnaWQgPyAnIGFjdGl2ZScg
OiAnJ30iIGRhdGEtZHItY2F0PSIke2VzY2FwZUh0bWwoZ2lkKX0iPgogICAgICAgICAgICA8ZGl2
IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQt
dGl0bGUiPiR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX08L2Rpdj4KICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJydWxlLWNhdC1zdWIiPiR7aXNHcm91cE9uID8gYOW3suWQr+eUqCAke29uQ291bnR9
LyR7dG90YWxDb3VudH0g5Liq572R56uZYCA6ICfmlbTnu4Tlt7LlhbPpl60nfTwvZGl2PgogICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoJHtpc0dyb3Vw
T24gPyAnIG9uJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tl
ZD0iJHtpc0dyb3VwT259IiBkYXRhLWRyLXRvZ2dsZS1ncm91cD0iJHtlc2NhcGVIdG1sKGdpZCl9
IiBhcmlhLWxhYmVsPSLliIfmjaIgJHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfSDlhajlsYDlvIDl
hbMiPjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+YDsKICAgICAgICB9KS5qb2luKCcnKSArIGAK
ICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWRpdmlkZXIiPjwvZGl2PgogICAgICAgICAgPGRp
diBjbGFzcz0iZHItZ2xvYmFsLWNoZWNrIj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHItZ2xv
YmFsLXJvdyI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQtdGl0bGUiPuWFqOWx
gOi/numAmuaApzwvZGl2PgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWRyLWNoZWNrLWFsbD0iMSIgJHtzdGF0ZS5kckNoZWNraW5nID8gJ2Rp
c2FibGVkJyA6ICcnfT4ke3N0YXRlLmRyQ2hlY2tpbmcgPyAn5qOA5rWL5Lit4oCmJyA6ICflhajp
g6jmo4DmtYsnfTwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0iZHItZ2xvYmFsLXN0YXRzIj4ke2dsb2JhbFN0YXR1c0h0bWx9PC9kaXY+CiAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0JHthY3RpdmVDYXQgPT09ICd1
c2VycycgPyAnIGFjdGl2ZScgOiAnJ30iIGRhdGEtZHItY2F0PSJ1c2VycyI+CiAgICAgICAgICAg
IDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxl
LWNhdC10aXRsZSI+55Sf5pWI55So5oi3PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
cnVsZS1jYXQtc3ViIj7lt7LphY3nva4gJHtjb25maWd1cmVkVXNlcnN9LyR7c3RhdGUudXNlcnMu
bGVuZ3RofSDkuro8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNs
YXNzPSJiYWRnZSR7Y29uZmlndXJlZFVzZXJzID8gJyBnb29kJyA6ICcnfSI+JHtjb25maWd1cmVk
VXNlcnN95Lq6PC9zcGFuPgogICAgICAgICAgPC9kaXY+YDsKCiAgICAgICAgaWYgKGFjdGl2ZUNh
dCA9PT0gJ3VzZXJzJykgewogICAgICAgICAgY29uc3QgdXNlclJvd3MgPSBzdGF0ZS51c2Vycy5t
YXAodSA9PiB7CiAgICAgICAgICAgIGNvbnN0IHVHcm91cHMgPSBBcnJheS5pc0FycmF5KHUuZGly
ZWN0X3J1bGVfZ3JvdXBzKSA/IHUuZGlyZWN0X3J1bGVfZ3JvdXBzIDogW107CiAgICAgICAgICAg
IGNvbnN0IHVuYW1lID0gZXNjYXBlSHRtbCh1LnVzZXJuYW1lKTsKICAgICAgICAgICAgY29uc3Qg
YWxsT24gPSBncm91cElkcy5ldmVyeShnaWQgPT4gdUdyb3Vwcy5pbmNsdWRlcyhnaWQpKTsKICAg
ICAgICAgICAgY29uc3QgcGlsbHMgPSBncm91cElkcy5tYXAoZ2lkID0+IHsKICAgICAgICAgICAg
ICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgICAgIGNvbnN0IGNo
ZWNrZWQgPSB1R3JvdXBzLmluY2x1ZGVzKGdpZCk7CiAgICAgICAgICAgICAgY29uc3QgZ09mZiA9
ICFlbmFibGVkU2V0LmhhcyhnaWQpOwogICAgICAgICAgICAgIHJldHVybiBgPGJ1dHRvbiBjbGFz
cz0iZ3JwLXBpbGwke2NoZWNrZWQgPyAnIG9uJyA6ICcnfSR7Z09mZiA/ICcgZ2xvYmFsLW9mZicg
OiAnJ30iIHR5cGU9ImJ1dHRvbiIKICAgICAgICAgICAgICAgIHRpdGxlPSIke2dPZmYgPyAn6K+l
5YiG57uE5Zyo5bem5L6n5YWo5bGA5bey5YWz6Zet77yI5Y+W5Lqk6ZuG5pqC5LiN55Sf5pWI77yJ
JyA6ICfngrnlh7vliIfmjaLor6XnlKjmiLfmmK/lkKblkK/nlKjmraTliIbnu4QnfSIKICAgICAg
ICAgICAgICAgIGRhdGEtZHItdXNlci1waWxsPSIke3VuYW1lfSIgZGF0YS1kci1naWQ9IiR7ZXNj
YXBlSHRtbChnaWQpfSI+JHtjaGVja2VkID8gJ+KckyAnIDogJyd9JHtlc2NhcGVIdG1sKGluZm8u
dGl0bGUpfSR7Z09mZiA/ICfvvIjlhajlsYDlhbPvvIknIDogJyd9PC9idXR0b24+YDsKICAgICAg
ICAgICAgfSkuam9pbignJyk7CiAgICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1p
dGVtIiBzdHlsZT0iZmxleC1kaXJlY3Rpb246Y29sdW1uO2FsaWduLWl0ZW1zOnN0cmV0Y2g7Z2Fw
OjZweCI+CiAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1z
OmNlbnRlcjtqdXN0aWZ5LWNvbnRlbnQ6c3BhY2UtYmV0d2VlbjtnYXA6MTBweCI+CiAgICAgICAg
ICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDox
MHB4O21pbi13aWR0aDowIj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyJHt1
LmlzX2FkbWluID8gJyBhZG0nIDogJyd9IiBzdHlsZT0id2lkdGg6MzBweDtoZWlnaHQ6MzBweDtm
b250LXNpemU6MTJweDtib3JkZXItcmFkaXVzOjhweCI+JHtlc2NhcGVIdG1sKCh1LnVzZXJuYW1l
IHx8ICc/Jykuc2xpY2UoMCwgMSkudG9VcHBlckNhc2UoKSl9PC9kaXY+CiAgICAgICAgICAgICAg
ICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJzaXRlLW5hbWUiPiR7dW5hbWV9JHt1Lm5vdGUgPyBgIDxzcGFuIGNsYXNzPSJ2LXN1YiIg
c3R5bGU9ImZvbnQtd2VpZ2h0OjQwMCI+wrcgJHtlc2NhcGVIdG1sKHUubm90ZSl9PC9zcGFuPmAg
OiAnJ308L2Rpdj4KICAgICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9
ImZvbnQtc2l6ZToxMXB4Ij4ke3Uuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ+W4uOinhOWIhua1
gScgOiAn5qCh5Zut5YWN5rWBJ30gwrcg5bey6YCJICR7dUdyb3Vwcy5sZW5ndGh9LyR7Z3JvdXBJ
ZHMubGVuZ3RofSDnu4Q8L2Rpdj4KICAgICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBkYXRhLWRyLXVzZXItYWxsPSIke3VuYW1lfSI+JHthbGxPbiA/ICfmuIXnqbonIDog
J+WFqOmAiSd9PC9idXR0b24+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRp
diBjbGFzcz0iZ3JwLXBpbGxzIj4ke3BpbGxzfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj5gOwog
ICAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgICAgcnVsZXNEZXRhaWwuaW5uZXJIVE1MID0g
YAogICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kZXRhaWwtaGVhZCI+CiAgICAgICAgICAg
ICAgPGRpdj4KICAgICAgICAgICAgICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxNnB4Ij7n
lJ/mlYjnlKjmiLfkuI7liIbnu4TphY3nva48L3N0cm9uZz4KICAgICAgICAgICAgICAgIDxkaXYg
Y2xhc3M9InYtc3ViIj7mjInnlKjmiLfli77pgInopoHlkK/nlKjnmoTnm7Tov57liIbnu4TvvJvk
uI7lt6bkvqfliIbnu4TnmoTlhajlsYDlvIDlhbPlj5bkuqTpm4bnlJ/mlYg8L2Rpdj4KICAgICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2Fw
OjhweCI+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kci1idWxrLXVzZXJzPSJhbGwiPuWFqOWRmOWFqOmAiTwvYnV0dG9uPgogICAgICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItYnVs
ay11c2Vycz0ibm9uZSI+5YWo5ZGY5riF56m6PC9idXR0b24+CiAgICAgICAgICAgICAgPC9kaXY+
CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7
Z2FwOjEwcHgiPiR7dXNlclJvd3MgfHwgJzxkaXYgY2xhc3M9InYtc3ViIj7mmoLml6DnlKjmiLc8
L2Rpdj4nfTwvZGl2PmA7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjb25z
dCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhhY3RpdmVDYXQpOwogICAgICAgIGNvbnN0IGlzR3JvdXBP
biA9IGVuYWJsZWRTZXQuaGFzKGFjdGl2ZUNhdCk7CiAgICAgICAgY29uc3QgY3VzdG9tSW5Hcm91
cCA9IGN1c3RvbUVudHJpZXMKICAgICAgICAgIC5tYXAoKGVudHJ5LCBpZHgpID0+ICh7IGVudHJ5
LCBpZHggfSkpCiAgICAgICAgICAuZmlsdGVyKGl0ZW0gPT4gaXRlbS5lbnRyeS5ncm91cCA9PT0g
YWN0aXZlQ2F0KTsKCiAgICAgICAgY29uc3QgY3VzdG9tQ2FyZHMgPSBjdXN0b21Jbkdyb3VwLm1h
cCgoeyBlbnRyeSwgaWR4IH0pID0+IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSBlbnRyeS5lbmFi
bGVkICE9PSBmYWxzZTsKICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHsh
aXNHcm91cE9uIHx8ICFpc09uID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBzdHls
ZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHtl
c2NhcGVIdG1sKGVudHJ5LmxhYmVsIHx8IGVudHJ5LmRvbWFpbil9IDxzcGFuIGNsYXNzPSJiYWRn
ZSBhY2NlbnQiIHN0eWxlPSJmb250LXNpemU6MTBweDtwYWRkaW5nOjFweCA2cHg7bWFyZ2luLWxl
ZnQ6NHB4Ij7mlrDlop48L3NwYW4+PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0
ZS1kb21haW4iPkRPTUFJTi1TVUZGSVgsJHtlc2NhcGVIdG1sKGVudHJ5LmRvbWFpbil9PC9kaXY+
CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7
YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo2cHg7ZmxleDowIDAgYXV0byI+CiAgICAgICAgICAgICAg
JHtyZW5kZXJEb21haW5DaGVja0JhZGdlKGVudHJ5LmRvbWFpbil9CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0ic3dpdGNoJHtpc09uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9s
ZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9nZ2xlLWN1c3RvbT0i
JHtpZHh9IiBhcmlhLWxhYmVsPSLlvIDlhbMgJHtlc2NhcGVIdG1sKGVudHJ5LmRvbWFpbil9Ij48
L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBl
PSJidXR0b24iIGRhdGEtZHItZGVsLWN1c3RvbT0iJHtpZHh9Ij7liKA8L2J1dHRvbj4KICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAg
ICAgICBjb25zdCBwcmVzZXRDYXJkcyA9IGluZm8uZG9tYWlucy5tYXAoaXRlbSA9PiB7CiAgICAg
ICAgICBjb25zdCBpc09uID0gIWRpc2FibGVkU2V0LmhhcyhpdGVtLmRvbWFpbik7CiAgICAgICAg
ICByZXR1cm4gYDxkaXYgY2xhc3M9InNpdGUtaXRlbSR7IWlzR3JvdXBPbiB8fCAhaXNPbiA/ICcg
b2ZmJyA6ICcnfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLW5hbWUiPiR7ZXNjYXBlSHRtbChpdGVtLmxhYmVsIHx8
IGl0ZW0uZG9tYWluKX08L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFp
biI+RE9NQUlOLVNVRkZJWCwke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0
ZW1zOmNlbnRlcjtnYXA6NnB4O2ZsZXg6MCAwIGF1dG8iPgogICAgICAgICAgICAgICR7cmVuZGVy
RG9tYWluQ2hlY2tCYWRnZShpdGVtLmRvbWFpbil9CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0ic3dpdGNoJHtpc09uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNo
IiBhcmlhLWNoZWNrZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9nZ2xlLXByZXNldD0iJHtlc2NhcGVI
dG1sKGl0ZW0uZG9tYWluKX0iIGFyaWEtbGFiZWw9IuW8gOWFsyAke2VzY2FwZUh0bWwoaXRlbS5k
b21haW4pfSI+PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+YDsK
ICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgY29uc3QgZ3JvdXBEb21haW5zID0gY29sbGVj
dEdyb3VwRG9tYWlucyhhY3RpdmVDYXQpOwogICAgICAgIGNvbnN0IGdyb3VwU3VtbWFyeSA9IHN1
bW1hcml6ZUNoZWNrcyhncm91cERvbWFpbnMpOwogICAgICAgIGNvbnN0IGdyb3VwQXZnSHRtbCA9
IGdyb3VwU3VtbWFyeS5hdmcgIT09IG51bGwKICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1s
YXQgJHtsYXRlbmN5Q2xhc3MoZ3JvdXBTdW1tYXJ5LmF2Zyl9Ij7lubPlnYcgJHtncm91cFN1bW1h
cnkuYXZnfW1zPC9zcGFuPmAKICAgICAgICAgIDogJyc7CiAgICAgICAgY29uc3QgYmF0Y2hTdW1t
YXJ5SHRtbCA9IHN0YXRlLmRyQ2hlY2tpbmcKICAgICAgICAgID8gJzxzcGFuIGNsYXNzPSJkci1t
aW5pLXNwaW4iPjwvc3Bhbj48c3Bhbj7mraPlnKjmo4DmtYvnvZHnq5nov57pgJrmgKfkuI7lu7bo
v5/igKY8L3NwYW4+JwogICAgICAgICAgOiAoZ3JvdXBTdW1tYXJ5LmNoZWNrZWQKICAgICAgICAg
ICAgPyBgPHNwYW4gY2xhc3M9ImRyLXN0YXQtb2siPuKckyDov57pgJogJHtncm91cFN1bW1hcnku
b2t9PC9zcGFuPjxzcGFuIGNsYXNzPSJkci1zdGF0LWZhaWwiPuKclSDlpLHotKUgJHtncm91cFN1
bW1hcnkuZmFpbH08L3NwYW4+JHtncm91cEF2Z0h0bWx9YAogICAgICAgICAgICA6IGA8c3BhbiBj
bGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW46MCI+5pys57uE5YWxICR7Z3JvdXBTdW1tYXJ5LnRv
dGFsfSDkuKrnvZHnq5kgwrcg54K55Ye75Y+z5L6n5oyJ6ZKu5om56YeP5qOA5rWL6L+e6YCa5oCn
5LiO5bu26L+fPC9zcGFuPmApOwoKICAgICAgICBydWxlc0RldGFpbC5pbm5lckhUTUwgPSBgCiAg
ICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kZXRhaWwtaGVhZCI+CiAgICAgICAgICAgIDxkaXY+
CiAgICAgICAgICAgICAgPHN0cm9uZyBzdHlsZT0iZm9udC1zaXplOjE2cHgiPiR7ZXNjYXBlSHRt
bChpbmZvLnRpdGxlKX08L3N0cm9uZz4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+
JHtlc2NhcGVIdG1sKGluZm8uZGVzYyl9IMK3IOWPr+WNleeLrOW8gOWFs+S7u+aEj+e9keerme+8
jOaIluebtOaOpeWQkeacrOe7hOaWsOWinue9keermTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlJHtpc0dyb3VwT24gPyAnIGdvb2QnIDogJyd9
Ij4ke2lzR3JvdXBPbiA/ICfmnKznu4TnlJ/mlYjkuK0nIDogJ+acrOe7hOW3suWFs+mXrSd9PC9z
cGFuPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJhZGQtYmFyIj4KICAg
ICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImRyLW5ldy1kb21haW4iIHBsYWNlaG9s
ZGVyPSLnspjotLTnvZHlnYDmiJbln5/lkI3mt7vliqDliLDjgIwke2VzY2FwZUh0bWwoaW5mby50
aXRsZSl944CN77yM5aaCIGh0dHBzOi8vbGliLm5ldS5lZHUuY24vcGF0aCIgYXV0b2NvbXBsZXRl
PSJvZmYiPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZHItbmV3LWxhYmVs
IiBtYXhsZW5ndGg9IjY0IiBwbGFjZWhvbGRlcj0i5aSH5rOo5ZCN77yI5Y+v6YCJ77yJIiBhdXRv
Y29tcGxldGU9Im9mZiI+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBwcmltYXJ5IiB0
eXBlPSJidXR0b24iIGlkPSJkci1hZGQtYnRuIj7vvIsg5re75Yqg5Yiw5q2k5YiG57uEPC9idXR0
b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9ImFkZC1wcmV2aWV3IiBp
ZD0iZHItYWRkLXByZXZpZXciPuiHquWKqOaPkOWPluagueWfn+WQje+8iOWmgiBsaWIubmV1LmVk
dS5jbiDihpIgbmV1LmVkdS5jbu+8jGVkdS5jbiDkv53mjIHkuI3lj5jvvIk8L2Rpdj4KICAgICAg
ICAgIDxkaXYgY2xhc3M9ImRyLWJhdGNoLWJhciI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRy
LWJhdGNoLXN0YXRzIj4ke2JhdGNoU3VtbWFyeUh0bWx9PC9kaXY+CiAgICAgICAgICAgIDxidXR0
b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZHItY2hlY2stZ3JvdXAtYnRuIiAk
e3N0YXRlLmRyQ2hlY2tpbmcgfHwgIWdyb3VwRG9tYWlucy5sZW5ndGggPyAnZGlzYWJsZWQnIDog
Jyd9PiR7c3RhdGUuZHJDaGVja2luZyA/ICfmo4DmtYvkuK3igKYnIDogJ+aJuemHj+ajgOa1i+ac
rOe7hCd9PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNp
dGUtbGlzdCI+JHtjdXN0b21DYXJkc30ke3ByZXNldENhcmRzIHx8ICghY3VzdG9tQ2FyZHMgPyAn
PGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJncmlkLWNvbHVtbjoxIC8gLTEiPuaaguaXoOe9keer
me+8jOWcqOS4iuaWuei+k+WFpee9keWdgOaIluWfn+WQjeWNs+WPr+a3u+WKoDwvZGl2PicgOiAn
Jyl9PC9kaXY+YDsKICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gYWRkRGlyZWN0UnVsZUZy
b21CYXIoKSB7CiAgICAgICAgY29uc3QgZG9tYWluSW5wdXQgPSAkKCcjZHItbmV3LWRvbWFpbicp
OwogICAgICAgIGNvbnN0IGxhYmVsSW5wdXQgPSAkKCcjZHItbmV3LWxhYmVsJyk7CiAgICAgICAg
aWYgKCFkb21haW5JbnB1dCkgcmV0dXJuOwogICAgICAgIGNvbnN0IGRvbWFpbiA9IG5vcm1hbGl6
ZVJvb3REb21haW4oZG9tYWluSW5wdXQudmFsdWUpOwogICAgICAgIGlmICghZG9tYWluKSB7CiAg
ICAgICAgICB0b2FzdCgn6K+36L6T5YWl5pyJ5pWI55qE5Z+f5ZCN5oiW572R5Z2AJywgdHJ1ZSk7
CiAgICAgICAgICBkb21haW5JbnB1dC5mb2N1cygpOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KICAgICAgICBjb25zdCBnaWQgPSBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICBjb25zdCBp
bmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgIGlmIChpbmZvLmRvbWFpbnMuc29tZShk
ID0+IGQuZG9tYWluID09PSBkb21haW4pKSB7CiAgICAgICAgICB0b2FzdChgJHtkb21haW59IOW3
suWcqOacrOe7hOWGhee9ruWQjeWNleS4rWAsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAg
ICAgIH0KICAgICAgICBpZiAoKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkuc29t
ZShlID0+IGUuZ3JvdXAgPT09IGdpZCAmJiBlLmRvbWFpbiA9PT0gZG9tYWluKSkgewogICAgICAg
ICAgdG9hc3QoYCR7ZG9tYWlufSDlt7LlrZjlnKjkuo7mnKznu4RgLCB0cnVlKTsKICAgICAgICAg
IHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgbGFiZWwgPSAobGFiZWxJbnB1dCA/IGxh
YmVsSW5wdXQudmFsdWUudHJpbSgpIDogJycpIHx8IGRvbWFpbjsKICAgICAgICBjb25zdCBuZXh0
RW50cmllcyA9IFt7IGdyb3VwOiBnaWQsIGRvbWFpbiwgbGFiZWwsIGVuYWJsZWQ6IHRydWUgfSwg
Li4uKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSldOwogICAgICAgIGNvbnN0IG9r
ID0gYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0
ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0
ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0
RW50cmllcwogICAgICAgIH0sIGDlt7Lmt7vliqAgRE9NQUlOLVNVRkZJWCwke2RvbWFpbn1gKTsK
ICAgICAgICBpZiAob2sgJiYgJCgnI2RyLW5ldy1kb21haW4nKSkgewogICAgICAgICAgJCgnI2Ry
LW5ldy1kb21haW4nKS52YWx1ZSA9ICcnOwogICAgICAgICAgaWYgKCQoJyNkci1uZXctbGFiZWwn
KSkgJCgnI2RyLW5ldy1sYWJlbCcpLnZhbHVlID0gJyc7CiAgICAgICAgfQogICAgICB9CgogICAg
ICBhc3luYyBmdW5jdGlvbiBwYXRjaFVzZXJEaXJlY3RHcm91cHModXNlcm5hbWUsIGdyb3Vwcywg
bXNnKSB7CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vy
cy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9L2RpcmVjdC1ydWxlc2AsCiAgICAgICAg
ICAnUEFUQ0gnLAogICAgICAgICAgeyBncm91cHMgfSwKICAgICAgICAgIG1zZwogICAgICAgICk7
CiAgICAgICAgaWYgKHJlcykgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgfQoKICAgICAgcnVs
ZXNOYXYuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyBlID0+IHsKICAgICAgICBjb25z
dCBjaGVja0FsbEJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLWNoZWNrLWFsbF0nKTsK
ICAgICAgICBpZiAoY2hlY2tBbGxCdG4pIHsKICAgICAgICAgIGUuc3RvcFByb3BhZ2F0aW9uKCk7
CiAgICAgICAgICBhd2FpdCBydW5EaXJlY3REb21haW5DaGVjayhjb2xsZWN0QWxsRGlyZWN0RG9t
YWlucygpLCAn5YWo6YOo572R56uZ5qOA5rWLJyk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAg
fQogICAgICAgIGNvbnN0IHN3ID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtZHItdG9nZ2xlLWdy
b3VwXScpOwogICAgICAgIGlmIChzdykgewogICAgICAgICAgZS5zdG9wUHJvcGFnYXRpb24oKTsK
ICAgICAgICAgIGNvbnN0IGdpZCA9IHN3LmRhdGFzZXQuZHJUb2dnbGVHcm91cDsKICAgICAgICAg
IGNvbnN0IHNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzIHx8IFtdKTsK
ICAgICAgICAgIGNvbnN0IHR1cm5pbmdPbiA9ICFzZXQuaGFzKGdpZCk7CiAgICAgICAgICBpZiAo
dHVybmluZ09uKSBzZXQuYWRkKGdpZCk7IGVsc2Ugc2V0LmRlbGV0ZShnaWQpOwogICAgICAgICAg
Y29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJl
Y3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5mcm9tKHNldCksCiAg
ICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5z
LAogICAgICAgICAgICBjdXN0b21fZW50cmllczogc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVz
CiAgICAgICAgICB9LCBg5beyJHt0dXJuaW5nT24gPyAn5byA5ZCvJyA6ICflhbPpl60nfeOAjCR7
aW5mby50aXRsZX3jgI1gKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29u
c3QgY2F0ID0gZS50YXJnZXQuY2xvc2VzdCgnW2RhdGEtZHItY2F0XScpOwogICAgICAgIGlmIChj
YXQpIHsKICAgICAgICAgIHN0YXRlLmRyQWN0aXZlQ2F0ID0gY2F0LmRhdGFzZXQuZHJDYXQ7CiAg
ICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBy
dWxlc0RldGFpbC5hZGRFdmVudExpc3RlbmVyKCdpbnB1dCcsIGUgPT4gewogICAgICAgIGlmIChl
LnRhcmdldC5pZCAhPT0gJ2RyLW5ldy1kb21haW4nKSByZXR1cm47CiAgICAgICAgY29uc3QgcHJl
dmlldyA9ICQoJyNkci1hZGQtcHJldmlldycpOwogICAgICAgIGlmICghcHJldmlldykgcmV0dXJu
OwogICAgICAgIGNvbnN0IHJhdyA9IGUudGFyZ2V0LnZhbHVlLnRyaW0oKTsKICAgICAgICBpZiAo
IXJhdykgewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcnOwogICAg
ICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9ICfoh6rliqjmj5Dlj5bmoLnln5/lkI3vvIjlpoIg
bGliLm5ldS5lZHUuY24g4oaSIG5ldS5lZHUuY27vvIxlZHUuY24g5L+d5oyB5LiN5Y+Y77yJJzsK
ICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXpl
Um9vdERvbWFpbihyYXcpOwogICAgICAgIGlmIChkb20pIHsKICAgICAgICAgIHByZXZpZXcuY2xh
c3NOYW1lID0gJ2FkZC1wcmV2aWV3IG9rJzsKICAgICAgICAgIHByZXZpZXcudGV4dENvbnRlbnQg
PSBg5bCG5re75Yqg77yaRE9NQUlOLVNVRkZJWCwke2RvbX1gOwogICAgICAgIH0gZWxzZSB7CiAg
ICAgICAgICBwcmV2aWV3LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyBlcnInOwogICAgICAgICAg
cHJldmlldy50ZXh0Q29udGVudCA9ICfor7fovpPlhaXmnInmlYjln5/lkI3miJbnvZHlnYDvvIjk
uI3mlK/mjIHnuq8gSVAg5oiW6Z2e5rOV5a2X56ym77yJJzsKICAgICAgICB9CiAgICAgIH0pOwoK
ICAgICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcigna2V5ZG93bicsIGUgPT4gewogICAg
ICAgIGlmIChlLmtleSA9PT0gJ0VudGVyJyAmJiAoZS50YXJnZXQuaWQgPT09ICdkci1uZXctZG9t
YWluJyB8fCBlLnRhcmdldC5pZCA9PT0gJ2RyLW5ldy1sYWJlbCcpKSB7CiAgICAgICAgICBlLnBy
ZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICBhZGREaXJlY3RSdWxlRnJvbUJhcigpOwogICAgICAg
IH0KICAgICAgfSk7CgogICAgICBydWxlc0RldGFpbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
IGFzeW5jIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRv
bicpOwogICAgICAgIGlmICghYnRuKSByZXR1cm47CiAgICAgICAgaWYgKGJ0bi5pZCA9PT0gJ2Ry
LWFkZC1idG4nKSB7CiAgICAgICAgICBhd2FpdCBhZGREaXJlY3RSdWxlRnJvbUJhcigpOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmlkID09PSAnZHItY2hlY2st
Z3JvdXAtYnRuJykgewogICAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oc3RhdGUu
ZHJBY3RpdmVDYXQpOwogICAgICAgICAgYXdhaXQgcnVuRGlyZWN0RG9tYWluQ2hlY2soY29sbGVj
dEdyb3VwRG9tYWlucyhzdGF0ZS5kckFjdGl2ZUNhdCksIGDjgIwke2luZm8udGl0bGV944CN5qOA
5rWLYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNl
dC5kclRvZ2dsZVByZXNldCkgewogICAgICAgICAgY29uc3QgZG9tID0gYnRuLmRhdGFzZXQuZHJU
b2dnbGVQcmVzZXQ7CiAgICAgICAgICBjb25zdCBzZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5k
aXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICAgIGNvbnN0IHR1cm5pbmdPbiA9IHNldC5o
YXMoZG9tKTsKICAgICAgICAgIGlmICh0dXJuaW5nT24pIHNldC5kZWxldGUoZG9tKTsgZWxzZSBz
ZXQuYWRkKGRvbSk7CiAgICAgICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAg
ICBlbmFibGVkX2dyb3Vwczogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAg
ICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5mcm9tKHNldCksCiAgICAgICAgICAgIGN1c3RvbV9l
bnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMKICAgICAgICAgIH0sIGAke2RvbX0g
5beyJHt0dXJuaW5nT24gPyAn5ZCv55SoJyA6ICflgZznlKgnfWApOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJUb2dnbGVDdXN0b20gIT09IHVu
ZGVmaW5lZCkgewogICAgICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyVG9n
Z2xlQ3VzdG9tKTsKICAgICAgICAgIGNvbnN0IG5leHQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9l
bnRyaWVzIHx8IFtdKS5tYXAoKGl0ZW0sIGkpID0+ICgKICAgICAgICAgICAgaSA9PT0gaWR4ID8g
eyAuLi5pdGVtLCBlbmFibGVkOiBpdGVtLmVuYWJsZWQgPT09IGZhbHNlIH0gOiBpdGVtCiAgICAg
ICAgICApKTsKICAgICAgICAgIGNvbnN0IHRhcmdldCA9IG5leHRbaWR4XTsKICAgICAgICAgIGF3
YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5k
ckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRl
LmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4
dAogICAgICAgICAgfSwgdGFyZ2V0ID8gYCR7dGFyZ2V0LmRvbWFpbn0g5beyJHt0YXJnZXQuZW5h
YmxlZCA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCA6ICflt7Lmm7TmlrAnKTsKICAgICAgICAgIHJl
dHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyRGVsQ3VzdG9tICE9PSB1
bmRlZmluZWQpIHsKICAgICAgICAgIGNvbnN0IGlkeCA9IE51bWJlcihidG4uZGF0YXNldC5kckRl
bEN1c3RvbSk7CiAgICAgICAgICBjb25zdCByZW1vdmVkID0gKHN0YXRlLmRyRGF0YS5jdXN0b21f
ZW50cmllcyB8fCBbXSlbaWR4XTsKICAgICAgICAgIGNvbnN0IG5leHQgPSAoc3RhdGUuZHJEYXRh
LmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5maWx0ZXIoKF8sIGkpID0+IGkgIT09IGlkeCk7CiAgICAg
ICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3Vwczog
c3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5z
OiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAgY3VzdG9tX2VudHJp
ZXM6IG5leHQKICAgICAgICAgIH0sIHJlbW92ZWQgPyBg5bey5Yig6ZmkICR7cmVtb3ZlZC5kb21h
aW59YCA6ICflt7LliKDpmaQnKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAg
aWYgKGJ0bi5kYXRhc2V0LmRyVXNlclBpbGwpIHsKICAgICAgICAgIGNvbnN0IHVuYW1lID0gYnRu
LmRhdGFzZXQuZHJVc2VyUGlsbDsKICAgICAgICAgIGNvbnN0IGdpZCA9IGJ0bi5kYXRhc2V0LmRy
R2lkOwogICAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJu
YW1lID09PSB1bmFtZSk7CiAgICAgICAgICBpZiAoIXVzZXIpIHJldHVybjsKICAgICAgICAgIGNv
bnN0IHNldCA9IG5ldyBTZXQoQXJyYXkuaXNBcnJheSh1c2VyLmRpcmVjdF9ydWxlX2dyb3Vwcykg
PyB1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcyA6IFtdKTsKICAgICAgICAgIGlmIChzZXQuaGFzKGdp
ZCkpIHNldC5kZWxldGUoZ2lkKTsgZWxzZSBzZXQuYWRkKGdpZCk7CiAgICAgICAgICBhd2FpdCBw
YXRjaFVzZXJEaXJlY3RHcm91cHModW5hbWUsIEFycmF5LmZyb20oc2V0KSwgYOW3suabtOaWsCAk
e3VuYW1lfSDnmoTnm7Tov57liIbnu4RgKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
ICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyVXNlckFsbCkgewogICAgICAgICAgY29uc3QgdW5hbWUg
PSBidG4uZGF0YXNldC5kclVzZXJBbGw7CiAgICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNl
cnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHVuYW1lKTsKICAgICAgICAgIGlmICghdXNlcikg
cmV0dXJuOwogICAgICAgICAgY29uc3QgYWxsSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICAg
IGNvbnN0IGN1ciA9IEFycmF5LmlzQXJyYXkodXNlci5kaXJlY3RfcnVsZV9ncm91cHMpID8gdXNl
ci5kaXJlY3RfcnVsZV9ncm91cHMgOiBbXTsKICAgICAgICAgIGNvbnN0IG5leHQgPSBhbGxJZHMu
ZXZlcnkoaWQgPT4gY3VyLmluY2x1ZGVzKGlkKSkgPyBbXSA6IFsuLi5hbGxJZHNdOwogICAgICAg
ICAgYXdhaXQgcGF0Y2hVc2VyRGlyZWN0R3JvdXBzKHVuYW1lLCBuZXh0LCBg5beyJHtuZXh0Lmxl
bmd0aCA/ICflhajpgIknIDogJ+a4heepuid9ICR7dW5hbWV9IOeahOebtOi/nuWIhue7hGApOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJCdWxr
VXNlcnMpIHsKICAgICAgICAgIGNvbnN0IHNlbGVjdEFsbCA9IGJ0bi5kYXRhc2V0LmRyQnVsa1Vz
ZXJzID09PSAnYWxsJzsKICAgICAgICAgIGNvbnN0IHRhcmdldEdyb3VwcyA9IHNlbGVjdEFsbCA/
IFsuLi5nZXRHcm91cElkcygpXSA6IFtdOwogICAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHJldHVy
bjsKICAgICAgICAgIHN0YXRlLmJ1c3kgPSB0cnVlOwogICAgICAgICAgdHJ5IHsKICAgICAgICAg
ICAgZm9yIChjb25zdCB1IG9mIHN0YXRlLnVzZXJzKSB7CiAgICAgICAgICAgICAgYXdhaXQgcmVx
dWVzdChgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHUudXNlcm5hbWUpfS9kaXJlY3QtcnVs
ZXNgLCB7CiAgICAgICAgICAgICAgICBtZXRob2Q6ICdQQVRDSCcsCiAgICAgICAgICAgICAgICBi
b2R5OiBKU09OLnN0cmluZ2lmeSh7IGdyb3VwczogdGFyZ2V0R3JvdXBzIH0pCiAgICAgICAgICAg
ICAgfSk7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgdG9hc3Qoc2VsZWN0QWxsID8gJ+W3suS4
uuWFqOmDqOeUqOaIt+WFqOmAieebtOi/nuWIhue7hCcgOiAn5bey5Li65YWo6YOo55So5oi35riF
56m655u06L+e5YiG57uEJyk7CiAgICAgICAgICAgIGF3YWl0IGxvYWQodHJ1ZSk7CiAgICAgICAg
ICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAg
ICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAgfSBmaW5hbGx5IHsKICAg
ICAgICAgICAgc3RhdGUuYnVzeSA9IGZhbHNlOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAg
fSk7CgogICAgICAvKiBEaXJlY3QgUnVsZXMgVW5pZmllZCBDcm9zcy1Hcm91cCBJbXBvcnQgLyBF
eHBvcnQgKi8KICAgICAgY29uc3QgR1JPVVBfQUxJQVNfTUFQID0gewogICAgICAgIGNuX3BhcGVy
czogJ2NuX3BhcGVycycsICfkuK3mloforrrmloflupMnOiAnY25fcGFwZXJzJywgJ+S4reaWh+iu
uuaWhyc6ICdjbl9wYXBlcnMnLAogICAgICAgIGVuX3BhcGVyczogJ2VuX3BhcGVycycsICfoi7Hm
loforrrmloflupMnOiAnZW5fcGFwZXJzJywgJ+iLseaWh+iuuuaWhyc6ICdlbl9wYXBlcnMnLAog
ICAgICAgIGNhbXB1c19jb21tb246ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kSBlZHUuY24n
OiAnY2FtcHVzX2NvbW1vbicsICfmlZnogrLnvZFlZHUuY24nOiAnY2FtcHVzX2NvbW1vbicsICfm
lZnogrLnvZEnOiAnY2FtcHVzX2NvbW1vbicsICfmoKHlm63nvZEnOiAnY2FtcHVzX2NvbW1vbics
CiAgICAgICAgY3VzdG9tOiAnY3VzdG9tJywgJ+iHquWumuS5ieebtOi/nue9keermSc6ICdjdXN0
b20nLCAn6Ieq5a6a5LmJ55u06L+eJzogJ2N1c3RvbScsICfoh6rlrprkuYknOiAnY3VzdG9tJwog
ICAgICB9OwoKICAgICAgZnVuY3Rpb24gcmVzb2x2ZUdyb3VwSWQocmF3KSB7CiAgICAgICAgY29u
c3Qga2V5ID0gU3RyaW5nKHJhdyB8fCAnJykudHJpbSgpLnRvTG93ZXJDYXNlKCk7CiAgICAgICAg
cmV0dXJuIEdST1VQX0FMSUFTX01BUFtrZXldIHx8ICcnOwogICAgICB9CgogICAgICBmdW5jdGlv
biBwYXJzZUVuYWJsZWRGbGFnKHZhbCwgZmFsbGJhY2sgPSB0cnVlKSB7CiAgICAgICAgaWYgKHZh
bCA9PT0gdW5kZWZpbmVkIHx8IHZhbCA9PT0gbnVsbCB8fCB2YWwgPT09ICcnKSByZXR1cm4gZmFs
bGJhY2s7CiAgICAgICAgaWYgKHR5cGVvZiB2YWwgPT09ICdib29sZWFuJykgcmV0dXJuIHZhbDsK
ICAgICAgICBjb25zdCBzID0gU3RyaW5nKHZhbCkudHJpbSgpLnRvTG93ZXJDYXNlKCk7CiAgICAg
ICAgaWYgKFsnMCcsICdmYWxzZScsICdubycsICdvZmYnLCAnbicsICflgZznlKgnLCAn5YWz6Zet
JywgJ+WFsyddLmluY2x1ZGVzKHMpKSByZXR1cm4gZmFsc2U7CiAgICAgICAgaWYgKFsnMScsICd0
cnVlJywgJ3llcycsICdvbicsICd5JywgJ+WQr+eUqCcsICflvIDlkK8nLCAn5byAJ10uaW5jbHVk
ZXMocykpIHJldHVybiB0cnVlOwogICAgICAgIHJldHVybiBmYWxsYmFjazsKICAgICAgfQoKICAg
ICAgZnVuY3Rpb24gY3N2RXNjYXBlKHZhbCkgewogICAgICAgIGNvbnN0IHMgPSBTdHJpbmcodmFs
ID8/ICcnKTsKICAgICAgICByZXR1cm4gL1siLFxyXG5dLy50ZXN0KHMpID8gYCIke3MucmVwbGFj
ZSgvIi9nLCAnIiInKX0iYCA6IHM7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlQ3N2TGlu
ZShsaW5lKSB7CiAgICAgICAgY29uc3Qgb3V0ID0gW107CiAgICAgICAgbGV0IGN1ciA9ICcnOwog
ICAgICAgIGxldCBpblF1b3RlcyA9IGZhbHNlOwogICAgICAgIGZvciAobGV0IGkgPSAwOyBpIDwg
bGluZS5sZW5ndGg7IGkrKykgewogICAgICAgICAgY29uc3QgY2ggPSBsaW5lW2ldOwogICAgICAg
ICAgaWYgKGluUXVvdGVzKSB7CiAgICAgICAgICAgIGlmIChjaCA9PT0gJyInICYmIGxpbmVbaSAr
IDFdID09PSAnIicpIHsgY3VyICs9ICciJzsgaSsrOyB9CiAgICAgICAgICAgIGVsc2UgaWYgKGNo
ID09PSAnIicpIGluUXVvdGVzID0gZmFsc2U7CiAgICAgICAgICAgIGVsc2UgY3VyICs9IGNoOwog
ICAgICAgICAgfSBlbHNlIGlmIChjaCA9PT0gJyInKSB7CiAgICAgICAgICAgIGluUXVvdGVzID0g
dHJ1ZTsKICAgICAgICAgIH0gZWxzZSBpZiAoY2ggPT09ICcsJykgewogICAgICAgICAgICBvdXQu
cHVzaChjdXIudHJpbSgpKTsKICAgICAgICAgICAgY3VyID0gJyc7CiAgICAgICAgICB9IGVsc2Ug
ewogICAgICAgICAgICBjdXIgKz0gY2g7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIG91
dC5wdXNoKGN1ci50cmltKCkpOwogICAgICAgIHJldHVybiBvdXQ7CiAgICAgIH0KCiAgICAgIGZ1
bmN0aW9uIGNvbGxlY3RBbGxEaXJlY3RSdWxlSXRlbXMoKSB7CiAgICAgICAgY29uc3QgZ3JvdXBJ
ZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgIGNvbnN0IGRpc2FibGVkU2V0ID0gbmV3IFNldChz
dGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgY29uc3QgY3VzdG9t
RW50cmllcyA9IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXTsKICAgICAgICBjb25z
dCBpdGVtcyA9IFtdOwogICAgICAgIGZvciAoY29uc3QgZ2lkIG9mIGdyb3VwSWRzKSB7CiAgICAg
ICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgICAgZm9yIChjb25z
dCBkIG9mIGluZm8uZG9tYWlucykgewogICAgICAgICAgICBpdGVtcy5wdXNoKHsKICAgICAgICAg
ICAgICBncm91cDogZ2lkLAogICAgICAgICAgICAgIGdyb3VwVGl0bGU6IGluZm8udGl0bGUsCiAg
ICAgICAgICAgICAgZG9tYWluOiBkLmRvbWFpbiwKICAgICAgICAgICAgICBsYWJlbDogZC5sYWJl
bCB8fCBkLmRvbWFpbiwKICAgICAgICAgICAgICBlbmFibGVkOiAhZGlzYWJsZWRTZXQuaGFzKGQu
ZG9tYWluKQogICAgICAgICAgICB9KTsKICAgICAgICAgIH0KICAgICAgICAgIGZvciAoY29uc3Qg
YyBvZiBjdXN0b21FbnRyaWVzKSB7CiAgICAgICAgICAgIGlmIChjLmdyb3VwICE9PSBnaWQpIGNv
bnRpbnVlOwogICAgICAgICAgICBpdGVtcy5wdXNoKHsKICAgICAgICAgICAgICBncm91cDogZ2lk
LAogICAgICAgICAgICAgIGdyb3VwVGl0bGU6IGluZm8udGl0bGUsCiAgICAgICAgICAgICAgZG9t
YWluOiBjLmRvbWFpbiwKICAgICAgICAgICAgICBsYWJlbDogYy5sYWJlbCB8fCBjLmRvbWFpbiwK
ICAgICAgICAgICAgICBlbmFibGVkOiBjLmVuYWJsZWQgIT09IGZhbHNlCiAgICAgICAgICAgIH0p
OwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgICByZXR1cm4gaXRlbXM7CiAgICAgIH0KCiAg
ICAgICQoJyNkci1pbXBvcnQtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7
CiAgICAgICAgY29uc3QgZmFsbGJhY2tHaWQgPSBzdGF0ZS5kckFjdGl2ZUNhdCA9PT0gJ3VzZXJz
JyA/ICdjdXN0b20nIDogc3RhdGUuZHJBY3RpdmVDYXQ7CiAgICAgICAgY29uc3QgaW5mbyA9IGdl
dFByZXNldEluZm8oZmFsbGJhY2tHaWQpOwogICAgICAgICQoJyNpbXAtdGl0bGUnKS50ZXh0Q29u
dGVudCA9ICflr7zlhaXnm7Tov57op4TliJnvvIjmlK/mjIHot6jliIbnu4TvvIknOwogICAgICAg
ICQoJyNpbXAtZGVzYycpLnRleHRDb250ZW50ID0gYOaUr+aMgeS4gOasoeWvvOWFpeWFqOmDqCA0
IOS4quWIhue7hO+8jOiHquWKqOaPkOWPluagueWfn+WQjeWOu+mHje+8m+ecgeeVpeWIhue7hOWI
l+aXtum7mOiupOW9kuWFpeOAjCR7aW5mby50aXRsZX3jgI3jgIJgOwogICAgICAgICQoJyNpbXAt
b3ZlcndyaXRlJykuY2hlY2tlZCA9IGZhbHNlOwogICAgICAgIGltcG9ydERpYWxvZy5zaG93TW9k
YWwoKTsKICAgICAgfSk7CgogICAgICAkKCcjaW1wLWNzdi10cGwtYnRuJykuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgbGluZXMgPSBbCiAgICAgICAgICAn
Z3JvdXAsZG9tYWluLGxhYmVsLGVuYWJsZWQnLAogICAgICAgICAgJ+S4reaWh+iuuuaWh+W6kyxo
dHRwczovL3d3dy5jbmtpLm5ldCzkuK3lm73nn6XnvZEsMScsCiAgICAgICAgICAn6Iux5paH6K66
5paH5bqTLGh0dHBzOi8vaWVlZXhwbG9yZS5pZWVlLm9yZy9kb2N1bWVudC8xMjMsSUVFRSBYcGxv
cmUsMScsCiAgICAgICAgICAn5pWZ6IKy572RIGVkdS5jbixlZHUuY24s5Lit5Zu95pWZ6IKy56eR
56CU572RLDEnLAogICAgICAgICAgJ+iHquWumuS5ieebtOi/nue9keermSxodHRwczovL2xpYi5u
ZXUuZWR1LmNuLOS4nOWMl+Wkp+WtpuWbvuS5pummhiwxJwogICAgICAgIF07CiAgICAgICAgY29u
c3QgY3N2ID0gJ1x1RkVGRicgKyBsaW5lcy5qb2luKCdcclxuJykgKyAnXHJcbic7CiAgICAgICAg
Y29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAn
dGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwogICAgICAgIGNvbnN0IGEgPSBkb2N1bWVudC5j
cmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAgICAgIGEuZG93bmxv
YWQgPSAnZGlyZWN0LXJ1bGVzLXRlbXBsYXRlLmNzdic7CiAgICAgICAgYS5jbGljaygpOwogICAg
ICAgIHNldFRpbWVvdXQoKCkgPT4gVVJMLnJldm9rZU9iamVjdFVSTCh1cmwpLCAxMDAwKTsKICAg
ICAgfSk7CgogICAgICAkKCcjaW1wLXBpY2stZmlsZS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdj
bGljaycsICgpID0+IHsKICAgICAgICBpbXBvcnREaWFsb2cuY2xvc2UoKTsKICAgICAgICAkKCcj
ZHItZmlsZS1pbnB1dCcpLmNsaWNrKCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWZpbGUtaW5w
dXQnKS5hZGRFdmVudExpc3RlbmVyKCdjaGFuZ2UnLCBlID0+IHsKICAgICAgICBjb25zdCBpbnB1
dCA9IGUudGFyZ2V0OwogICAgICAgIGNvbnN0IGZpbGUgPSBpbnB1dC5maWxlcyAmJiBpbnB1dC5m
aWxlc1swXTsKICAgICAgICBpZiAoIWZpbGUpIHJldHVybjsKICAgICAgICBjb25zdCBvdmVyd3Jp
dGUgPSBCb29sZWFuKCQoJyNpbXAtb3ZlcndyaXRlJykgJiYgJCgnI2ltcC1vdmVyd3JpdGUnKS5j
aGVja2VkKTsKICAgICAgICBjb25zdCByZWFkZXIgPSBuZXcgRmlsZVJlYWRlcigpOwogICAgICAg
IHJlYWRlci5vbmxvYWQgPSBhc3luYyAoKSA9PiB7CiAgICAgICAgICBjb25zdCB0ZXh0ID0gU3Ry
aW5nKHJlYWRlci5yZXN1bHQgfHwgJycpOwogICAgICAgICAgY29uc3QgZmFsbGJhY2tHaWQgPSBz
dGF0ZS5kckFjdGl2ZUNhdCA9PT0gJ3VzZXJzJyA/ICdjdXN0b20nIDogc3RhdGUuZHJBY3RpdmVD
YXQ7CiAgICAgICAgICBjb25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgICBj
b25zdCB2YWxpZEdyb3VwU2V0ID0gbmV3IFNldChncm91cElkcyk7CgogICAgICAgICAgY29uc3Qg
cmF3UmVjb3JkcyA9IFtdOwogICAgICAgICAgbGV0IGZpbGVFbmFibGVkR3JvdXBzID0gbnVsbDsK
ICAgICAgICAgIGxldCBmaWxlRGlzYWJsZWREb21haW5zID0gbnVsbDsKCiAgICAgICAgICBjb25z
dCBmbmFtZSA9IGZpbGUubmFtZS50b0xvd2VyQ2FzZSgpOwogICAgICAgICAgaWYgKGZuYW1lLmVu
ZHNXaXRoKCcuanNvbicpKSB7CiAgICAgICAgICAgIHRyeSB7CiAgICAgICAgICAgICAgY29uc3Qg
b2JqID0gSlNPTi5wYXJzZSh0ZXh0KTsKICAgICAgICAgICAgICBpZiAob2JqICYmICFBcnJheS5p
c0FycmF5KG9iaikpIHsKICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0FycmF5KG9iai5lbmFi
bGVkX2dyb3VwcykpIHsKICAgICAgICAgICAgICAgICAgZmlsZUVuYWJsZWRHcm91cHMgPSBvYmou
ZW5hYmxlZF9ncm91cHMubWFwKHJlc29sdmVHcm91cElkKS5maWx0ZXIoZyA9PiB2YWxpZEdyb3Vw
U2V0LmhhcyhnKSk7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICBpZiAoQXJyYXku
aXNBcnJheShvYmouZGlzYWJsZWRfZG9tYWlucykpIHsKICAgICAgICAgICAgICAgICAgZmlsZURp
c2FibGVkRG9tYWlucyA9IG9iai5kaXNhYmxlZF9kb21haW5zLm1hcChub3JtYWxpemVSb290RG9t
YWluKS5maWx0ZXIoQm9vbGVhbik7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgfQog
ICAgICAgICAgICAgIGNvbnN0IGxpc3QgPSBBcnJheS5pc0FycmF5KG9iaikKICAgICAgICAgICAg
ICAgID8gb2JqCiAgICAgICAgICAgICAgICA6IChBcnJheS5pc0FycmF5KG9iai5pdGVtcykgPyBv
YmouaXRlbXMgOiAob2JqLmN1c3RvbV9lbnRyaWVzIHx8IG9iai5zaXRlcyB8fCBvYmouZG9tYWlu
cyB8fCBbXSkpOwogICAgICAgICAgICAgIGxpc3QuZm9yRWFjaChpdGVtID0+IHsKICAgICAgICAg
ICAgICAgIGlmICh0eXBlb2YgaXRlbSA9PT0gJ3N0cmluZycpIHsKICAgICAgICAgICAgICAgICAg
cmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGl0ZW0sIGxhYmVs
OiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgICAgIH0gZWxzZSBpZiAoaXRlbSAm
JiB0eXBlb2YgaXRlbSA9PT0gJ29iamVjdCcpIHsKICAgICAgICAgICAgICAgICAgY29uc3QgZyA9
IHJlc29sdmVHcm91cElkKGl0ZW0uZ3JvdXApIHx8IGZhbGxiYWNrR2lkOwogICAgICAgICAgICAg
ICAgICByYXdSZWNvcmRzLnB1c2goewogICAgICAgICAgICAgICAgICAgIGdyb3VwOiBnLAogICAg
ICAgICAgICAgICAgICAgIGRvbWFpbjogaXRlbS5kb21haW4sCiAgICAgICAgICAgICAgICAgICAg
bGFiZWw6IGl0ZW0ubGFiZWwgfHwgaXRlbS5uYW1lIHx8ICcnLAogICAgICAgICAgICAgICAgICAg
IGVuYWJsZWQ6IHBhcnNlRW5hYmxlZEZsYWcoaXRlbS5lbmFibGVkLCB0cnVlKQogICAgICAgICAg
ICAgICAgICB9KTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9KTsKICAgICAgICAg
ICAgfSBjYXRjaCAoXykgewogICAgICAgICAgICAgIHRvYXN0KCdKU09OIOaWh+S7tuino+aekOWk
sei0pScsIHRydWUpOwogICAgICAgICAgICAgIGlucHV0LnZhbHVlID0gJyc7CiAgICAgICAgICAg
ICAgcmV0dXJuOwogICAgICAgICAgICB9CiAgICAgICAgICB9IGVsc2UgaWYgKGZuYW1lLmVuZHNX
aXRoKCcuY3N2JykpIHsKICAgICAgICAgICAgdGV4dC5yZXBsYWNlKC9eXHVGRUZGLywgJycpLnNw
bGl0KC9ccj9cbi8pLmZvckVhY2gobGluZSA9PiB7CiAgICAgICAgICAgICAgY29uc3QgdHJpbW1l
ZCA9IGxpbmUudHJpbSgpOwogICAgICAgICAgICAgIGlmICghdHJpbW1lZCkgcmV0dXJuOwogICAg
ICAgICAgICAgIGNvbnN0IGNvbHMgPSBwYXJzZUNzdkxpbmUodHJpbW1lZCk7CiAgICAgICAgICAg
ICAgaWYgKCFjb2xzLmxlbmd0aCB8fCAhY29sc1swXSkgcmV0dXJuOwogICAgICAgICAgICAgIGlm
ICgvXihncm91cHzliIbnu4R857uEfGRvbWFpbnzln5/lkI18572R56uZKSQvaS50ZXN0KGNvbHNb
MF0pICYmICghY29sc1sxXSB8fCAvXihkb21haW585Z+f5ZCNfOe9keermXxsYWJlbHzlpIfms6gp
JC9pLnRlc3QoY29sc1sxXSkpKSB7CiAgICAgICAgICAgICAgICByZXR1cm47CiAgICAgICAgICAg
ICAgfQogICAgICAgICAgICAgIGlmIChjb2xzLmxlbmd0aCA+PSA0KSB7CiAgICAgICAgICAgICAg
ICBjb25zdCBnID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSkgfHwgZmFsbGJhY2tHaWQ7CiAgICAg
ICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZywgZG9tYWluOiBjb2xzWzFdLCBs
YWJlbDogY29sc1syXSB8fCAnJywgZW5hYmxlZDogcGFyc2VFbmFibGVkRmxhZyhjb2xzWzNdLCB0
cnVlKSB9KTsKICAgICAgICAgICAgICB9IGVsc2UgaWYgKGNvbHMubGVuZ3RoID09PSAzKSB7CiAg
ICAgICAgICAgICAgICBjb25zdCBnMCA9IHJlc29sdmVHcm91cElkKGNvbHNbMF0pOwogICAgICAg
ICAgICAgICAgaWYgKGcwKSB7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdy
b3VwOiBnMCwgZG9tYWluOiBjb2xzWzFdLCBsYWJlbDogY29sc1syXSB8fCAnJywgZW5hYmxlZDog
dHJ1ZSB9KTsKICAgICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICAgIHJhd1Jl
Y29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBjb2xzWzBdLCBsYWJlbDog
Y29sc1sxXSB8fCAnJywgZW5hYmxlZDogcGFyc2VFbmFibGVkRmxhZyhjb2xzWzJdLCB0cnVlKSB9
KTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9IGVsc2UgaWYgKGNvbHMubGVuZ3Ro
ID09PSAyKSB7CiAgICAgICAgICAgICAgICBjb25zdCBnMCA9IHJlc29sdmVHcm91cElkKGNvbHNb
MF0pOwogICAgICAgICAgICAgICAgaWYgKGcwICYmIG5vcm1hbGl6ZVJvb3REb21haW4oY29sc1sx
XSkpIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcwLCBkb21h
aW46IGNvbHNbMV0sIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgICAg
IH0gZWxzZSB7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxs
YmFja0dpZCwgZG9tYWluOiBjb2xzWzBdLCBsYWJlbDogY29sc1sxXSB8fCAnJywgZW5hYmxlZDog
dHJ1ZSB9KTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9IGVsc2UgewogICAgICAg
ICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNv
bHNbMF0sIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgICB9CiAgICAg
ICAgICAgIH0pOwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgdGV4dC5zcGxpdCgvXHI/
XG4vKS5mb3JFYWNoKGxpbmUgPT4gewogICAgICAgICAgICAgIGNvbnN0IHRyaW1tZWQgPSBsaW5l
LnRyaW0oKTsKICAgICAgICAgICAgICBpZiAoIXRyaW1tZWQgfHwgdHJpbW1lZC5zdGFydHNXaXRo
KCcjJykgfHwgL15wYXlsb2FkXHMqOi9pLnRlc3QodHJpbW1lZCkpIHJldHVybjsKICAgICAgICAg
ICAgICBjb25zdCBtID0gL0RPTUFJTig/Oi1TVUZGSVgpP1xzKixccyooW14sXHMjXSspL2kuZXhl
Yyh0cmltbWVkKTsKICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJh
Y2tHaWQsIGRvbWFpbjogbSA/IG1bMV0gOiB0cmltbWVkLCBsYWJlbDogJycsIGVuYWJsZWQ6IHRy
dWUgfSk7CiAgICAgICAgICAgIH0pOwogICAgICAgICAgfQoKICAgICAgICAgIGlucHV0LnZhbHVl
ID0gJyc7CgogICAgICAgICAgY29uc3QgcHJlc2V0TWFwID0ge307CiAgICAgICAgICBmb3IgKGNv
bnN0IGdpZCBvZiBncm91cElkcykgewogICAgICAgICAgICBwcmVzZXRNYXBbZ2lkXSA9IG5ldyBT
ZXQoZ2V0UHJlc2V0SW5mbyhnaWQpLmRvbWFpbnMubWFwKGQgPT4gZC5kb21haW4udG9Mb3dlckNh
c2UoKSkpOwogICAgICAgICAgfQoKICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkR3JvdXBzID0g
KG92ZXJ3cml0ZSAmJiBmaWxlRW5hYmxlZEdyb3VwcyAhPT0gbnVsbCkKICAgICAgICAgICAgPyBm
aWxlRW5hYmxlZEdyb3VwcwogICAgICAgICAgICA6IFsuLi4oc3RhdGUuZHJEYXRhLmVuYWJsZWRf
Z3JvdXBzIHx8IFtdKV07CiAgICAgICAgICBjb25zdCBuZXh0RGlzYWJsZWRTZXQgPSBuZXcgU2V0
KChvdmVyd3JpdGUgJiYgZmlsZURpc2FibGVkRG9tYWlucyAhPT0gbnVsbCkKICAgICAgICAgICAg
PyBmaWxlRGlzYWJsZWREb21haW5zCiAgICAgICAgICAgIDogKHN0YXRlLmRyRGF0YS5kaXNhYmxl
ZF9kb21haW5zIHx8IFtdKSk7CgogICAgICAgICAgY29uc3QgY3VzdG9tTWFwID0gbmV3IE1hcCgp
OwogICAgICAgICAgaWYgKCFvdmVyd3JpdGUpIHsKICAgICAgICAgICAgZm9yIChjb25zdCBjIG9m
IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pKSB7CiAgICAgICAgICAgICAgY3Vz
dG9tTWFwLnNldChgJHtjLmdyb3VwfTo6JHtjLmRvbWFpbn1gLCB7IC4uLmMgfSk7CiAgICAgICAg
ICAgIH0KICAgICAgICAgIH0KCiAgICAgICAgICBsZXQgYWRkZWRDb3VudCA9IDA7CiAgICAgICAg
ICBsZXQgdXBkYXRlZENvdW50ID0gMDsKICAgICAgICAgIGxldCBza2lwcGVkQ291bnQgPSAwOwog
ICAgICAgICAgY29uc3QgdG91Y2hlZEdyb3VwcyA9IG5ldyBTZXQoKTsKCiAgICAgICAgICBmb3Ig
KGNvbnN0IHJlYyBvZiByYXdSZWNvcmRzKSB7CiAgICAgICAgICAgIGNvbnN0IGRvbSA9IG5vcm1h
bGl6ZVJvb3REb21haW4ocmVjLmRvbWFpbik7CiAgICAgICAgICAgIGNvbnN0IGdpZCA9IHZhbGlk
R3JvdXBTZXQuaGFzKHJlYy5ncm91cCkgPyByZWMuZ3JvdXAgOiBmYWxsYmFja0dpZDsKICAgICAg
ICAgICAgaWYgKCFkb20pIHsgc2tpcHBlZENvdW50Kys7IGNvbnRpbnVlOyB9CiAgICAgICAgICAg
IHRvdWNoZWRHcm91cHMuYWRkKGdpZCk7CiAgICAgICAgICAgIGlmIChwcmVzZXRNYXBbZ2lkXSAm
JiBwcmVzZXRNYXBbZ2lkXS5oYXMoZG9tKSkgewogICAgICAgICAgICAgIGNvbnN0IHdhc0Rpc2Fi
bGVkID0gbmV4dERpc2FibGVkU2V0Lmhhcyhkb20pOwogICAgICAgICAgICAgIGlmIChyZWMuZW5h
YmxlZCkgbmV4dERpc2FibGVkU2V0LmRlbGV0ZShkb20pOwogICAgICAgICAgICAgIGVsc2UgbmV4
dERpc2FibGVkU2V0LmFkZChkb20pOwogICAgICAgICAgICAgIGlmICh3YXNEaXNhYmxlZCA9PT0g
cmVjLmVuYWJsZWQpIHVwZGF0ZWRDb3VudCsrOwogICAgICAgICAgICAgIGNvbnRpbnVlOwogICAg
ICAgICAgICB9CiAgICAgICAgICAgIGNvbnN0IGtleSA9IGAke2dpZH06OiR7ZG9tfWA7CiAgICAg
ICAgICAgIGNvbnN0IGxhYmVsID0gU3RyaW5nKHJlYy5sYWJlbCB8fCAnJykudHJpbSgpOwogICAg
ICAgICAgICBpZiAoY3VzdG9tTWFwLmhhcyhrZXkpKSB7CiAgICAgICAgICAgICAgY29uc3QgcHJl
diA9IGN1c3RvbU1hcC5nZXQoa2V5KTsKICAgICAgICAgICAgICBjb25zdCBuZXh0TGFiZWwgPSBs
YWJlbCB8fCBwcmV2LmxhYmVsIHx8IGRvbTsKICAgICAgICAgICAgICBjb25zdCBuZXh0RW5hYmxl
ZCA9IHJlYy5lbmFibGVkICE9PSBmYWxzZTsKICAgICAgICAgICAgICBpZiAocHJldi5sYWJlbCAh
PT0gbmV4dExhYmVsIHx8IChwcmV2LmVuYWJsZWQgIT09IGZhbHNlKSAhPT0gbmV4dEVuYWJsZWQp
IHsKICAgICAgICAgICAgICAgIGN1c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFp
bjogZG9tLCBsYWJlbDogbmV4dExhYmVsLCBlbmFibGVkOiBuZXh0RW5hYmxlZCB9KTsKICAgICAg
ICAgICAgICAgIHVwZGF0ZWRDb3VudCsrOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgICAgICBjdXN0b21NYXAuc2V0KGtleSwgeyBncm91cDogZ2lkLCBkb21h
aW46IGRvbSwgbGFiZWw6IGxhYmVsIHx8IGRvbSwgZW5hYmxlZDogcmVjLmVuYWJsZWQgIT09IGZh
bHNlIH0pOwogICAgICAgICAgICAgIGFkZGVkQ291bnQrKzsKICAgICAgICAgICAgfQogICAgICAg
ICAgfQoKICAgICAgICAgIGlmICghb3ZlcndyaXRlICYmIGFkZGVkQ291bnQgPT09IDAgJiYgdXBk
YXRlZENvdW50ID09PSAwKSB7CiAgICAgICAgICAgIHRvYXN0KGDmnKrlj5HnjrDlj6/mlrDlop7m
iJbmm7TmlrDnmoTmnInmlYjop4TliJkke3NraXBwZWRDb3VudCA/IGDvvIjot7Pov4cgJHtza2lw
cGVkQ291bnR9IOadoeaXoOaViO+8iWAgOiAnJ31gLCB0cnVlKTsKICAgICAgICAgICAgcmV0dXJu
OwogICAgICAgICAgfQoKICAgICAgICAgIGNvbnN0IHN1bW1hcnkgPSBvdmVyd3JpdGUKICAgICAg
ICAgICAgPyBg5bey5pW05py66L+Y5Y6f77ya5paw5aKeICR7YWRkZWRDb3VudH0g5p2h44CB5pu0
5pawICR7dXBkYXRlZENvdW50fSDmnaHvvIjmtonlj4ogJHt0b3VjaGVkR3JvdXBzLnNpemV9IOS4
quWIhue7hO+8iWAKICAgICAgICAgICAgOiBg5bey5a+85YWl77ya5paw5aKeICR7YWRkZWRDb3Vu
dH0g5p2h44CB5pu05pawICR7dXBkYXRlZENvdW50fSDmnaHvvIjmtonlj4ogJHt0b3VjaGVkR3Jv
dXBzLnNpemV9IOS4quWIhue7hO+8iWA7CiAgICAgICAgICBhd2FpdCBzYXZlRGlyZWN0UnVsZXMo
ewogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogbmV4dEVuYWJsZWRHcm91cHMsCiAgICAgICAg
ICAgIGRpc2FibGVkX2RvbWFpbnM6IEFycmF5LmZyb20obmV4dERpc2FibGVkU2V0KSwKICAgICAg
ICAgICAgY3VzdG9tX2VudHJpZXM6IEFycmF5LmZyb20oY3VzdG9tTWFwLnZhbHVlcygpKQogICAg
ICAgICAgfSwgc2tpcHBlZENvdW50ID8gYCR7c3VtbWFyeX3vvIzot7Pov4cgJHtza2lwcGVkQ291
bnR9IOadoeaXoOaViGAgOiBzdW1tYXJ5KTsKICAgICAgICB9OwogICAgICAgIHJlYWRlci5yZWFk
QXNUZXh0KGZpbGUpOwogICAgICB9KTsKCiAgICAgICQoJyNkci1leHBvcnQtY3N2LWJ0bicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGl0ZW1zID0gY29s
bGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpOwogICAgICAgIGNvbnN0IHJvd3MgPSBbJ2dyb3VwLGRv
bWFpbixsYWJlbCxlbmFibGVkJ107CiAgICAgICAgZm9yIChjb25zdCBpdCBvZiBpdGVtcykgewog
ICAgICAgICAgcm93cy5wdXNoKFsKICAgICAgICAgICAgY3N2RXNjYXBlKGl0Lmdyb3VwVGl0bGUp
LAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQuZG9tYWluKSwKICAgICAgICAgICAgY3N2RXNjYXBl
KGl0LmxhYmVsKSwKICAgICAgICAgICAgaXQuZW5hYmxlZCA/ICcxJyA6ICcwJwogICAgICAgICAg
XS5qb2luKCcsJykpOwogICAgICAgIH0KICAgICAgICBjb25zdCBjc3YgPSAnXHVGRUZGJyArIHJv
d3Muam9pbignXHJcbicpICsgJ1xyXG4nOwogICAgICAgIGNvbnN0IHVybCA9IFVSTC5jcmVhdGVP
YmplY3RVUkwobmV3IEJsb2IoW2Nzdl0sIHsgdHlwZTogJ3RleHQvY3N2O2NoYXJzZXQ9dXRmLTgn
IH0pKTsKICAgICAgICBjb25zdCBhID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnYScpOwogICAg
ICAgIGEuaHJlZiA9IHVybDsKICAgICAgICBhLmRvd25sb2FkID0gJ2RpcmVjdC1ydWxlcy1hbGwu
Y3N2JzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9PiBVUkwucmV2
b2tlT2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICAgIHRvYXN0KGDlt7Llr7zlh7rlhajpg6gg
NCDkuKrliIbnu4TlhbEgJHtpdGVtcy5sZW5ndGh9IOadoeinhOWIme+8iENTVu+8iWApOwogICAg
ICB9KTsKCiAgICAgICQoJyNkci1leHBvcnQtanNvbi1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdj
bGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBpdGVtcyA9IGNvbGxlY3RBbGxEaXJlY3RSdWxl
SXRlbXMoKTsKICAgICAgICBjb25zdCBwYXlsb2FkID0gewogICAgICAgICAgdmVyc2lvbjogMiwK
ICAgICAgICAgIGV4cG9ydGVkX2F0OiBuZXcgRGF0ZSgpLnRvSVNPU3RyaW5nKCksCiAgICAgICAg
ICBlbmFibGVkX2dyb3Vwczogc3RhdGUuZHJEYXRhLmVuYWJsZWRfZ3JvdXBzIHx8IFtdLAogICAg
ICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwg
W10sCiAgICAgICAgICBjdXN0b21fZW50cmllczogc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVz
IHx8IFtdLAogICAgICAgICAgaXRlbXM6IGl0ZW1zLm1hcCgoeyBncm91cCwgZG9tYWluLCBsYWJl
bCwgZW5hYmxlZCB9KSA9PiAoeyBncm91cCwgZG9tYWluLCBsYWJlbCwgZW5hYmxlZCB9KSkKICAg
ICAgICB9OwogICAgICAgIGNvbnN0IHVybCA9IFVSTC5jcmVhdGVPYmplY3RVUkwobmV3IEJsb2Io
W0pTT04uc3RyaW5naWZ5KHBheWxvYWQsIG51bGwsIDIpXSwgeyB0eXBlOiAnYXBwbGljYXRpb24v
anNvbicgfSkpOwogICAgICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7
CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVz
LWJhY2t1cC5qc29uJzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9
PiBVUkwucmV2b2tlT2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICAgIHRvYXN0KGDlt7Llr7zl
h7rlhajpg6ggNCDkuKrliIbnu4TlhbEgJHtpdGVtcy5sZW5ndGh9IOadoeinhOWIme+8iEpTT07v
vIlgKTsKICAgICAgfSk7CgogICAgICAvKiBJbml0aWFsIExvYWQgJiBJbmRlcGVuZGVudCBQb2xs
aW5nICgxcyB1c2VycywgNXMgc3lzdGVtIGhlYWx0aCwgNjBzIGhpc3RvcnkpICovCiAgICAgIGxv
YWQodHJ1ZSk7CiAgICAgIGxvYWRTeXN0ZW0oKTsKICAgICAgbG9hZEhpc3RvcnkoKTsKICAgICAg
bG9hZERpcmVjdFJ1bGVzKCk7CiAgICAgIHNldEludGVydmFsKCgpID0+IHsKICAgICAgICBjb25z
dCBtb2RhbE9wZW4gPSBzdGF0ZS5kcmF3ZXJVc2VyICE9PSBudWxsIHx8IGNyZWF0ZURpYWxvZy5v
cGVuIHx8IHJlc2V0RGlhbG9nLm9wZW4gfHwgcmVzZXRSZXN1bHREaWFsb2cub3BlbiB8fCBkZWxl
dGVEaWFsb2cub3BlbiB8fCBpbXBvcnREaWFsb2cub3BlbjsKICAgICAgICBpZiAoIXN0YXRlLmJ1
c3kgJiYgIW1vZGFsT3BlbikgbG9hZChmYWxzZSk7CiAgICAgIH0sIDEwMDApOwogICAgICBzZXRJ
bnRlcnZhbCgoKSA9PiB7IGxvYWRTeXN0ZW0oKTsgfSwgNTAwMCk7CiAgICAgIHNldEludGVydmFs
KCgpID0+IHsgbG9hZEhpc3RvcnkoKTsgfSwgNjAwMDApOwogICAgfSkoKTsKICA8L3NjcmlwdD4K
PC9ib2R5Pgo8L2h0bWw+Cg==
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
