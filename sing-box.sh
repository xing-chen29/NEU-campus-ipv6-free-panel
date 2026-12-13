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
IG9iamVjdF06CiAgICBzaGFyZWQgPSBib29sKHJvd1siaXNfYWRtaW4iXSkgb3Igcm93WyJxdW90
YV9ieXRlcyJdID09IDAKICAgIGlmIHNoYXJlZDoKICAgICAgICB1cGxvYWQgPSBzdW0oaXRlbVsi
dXBsb2FkX2J5dGVzIl0gZm9yIGl0ZW0gaW4gZXZlcnlvbmUpCiAgICAgICAgZG93bmxvYWQgPSBz
dW0oaXRlbVsiZG93bmxvYWRfYnl0ZXMiXSBmb3IgaXRlbSBpbiBldmVyeW9uZSkKICAgICAgICB0
b3RhbCA9IHNlcnZlcl9xdW90YQogICAgZWxzZToKICAgICAgICB1cGxvYWQgPSByb3dbInVwbG9h
ZF9ieXRlcyJdCiAgICAgICAgZG93bmxvYWQgPSByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgICAg
ICB0b3RhbCA9IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgdXNlZCA9IHVwbG9hZCArIGRvd25sb2Fk
CiAgICByZXR1cm4gewogICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1cGxvYWQsCiAgICAgICAgImRv
d25sb2FkX2J5dGVzIjogZG93bmxvYWQsCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAg
ICAgICJ0b3RhbF9ieXRlcyI6IHRvdGFsLAogICAgICAgICJyZW1haW5pbmdfYnl0ZXMiOiBtYXgo
dG90YWwgLSB1c2VkLCAwKSwKICAgICAgICAidXNlc19zZXJ2ZXJfcXVvdGEiOiBzaGFyZWQsCiAg
ICB9CgoKZGVmIHN1YnNjcmlwdGlvbl91c2VyaW5mb19oZWFkZXIocm93OiBzcWxpdGUzLlJvdywg
ZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6IGludCkgLT4gc3RyOgog
ICAgdXNhZ2UgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwgc2VydmVyX3F1b3Rh
KQogICAgaGVhZGVyID0gKAogICAgICAgIGYidXBsb2FkPXt1c2FnZVsndXBsb2FkX2J5dGVzJ119
OyBkb3dubG9hZD17dXNhZ2VbJ2Rvd25sb2FkX2J5dGVzJ119OyAiCiAgICAgICAgZiJ0b3RhbD17
dXNhZ2VbJ3RvdGFsX2J5dGVzJ119IgogICAgKQogICAgZXhwaXJlX3RzID0gZXhwaXJlc19hdF91
bml4X3RzKHJvd1siZXhwaXJlc19hdCJdKSBpZiBub3Qgcm93WyJpc19hZG1pbiJdIGVsc2UgTm9u
ZQogICAgaWYgZXhwaXJlX3RzIGlzIG5vdCBOb25lOgogICAgICAgIGhlYWRlciArPSBmIjsgZXhw
aXJlPXtleHBpcmVfdHN9IgogICAgcmV0dXJuIGhlYWRlcgoKCmRlZiBzdWJzY3JpcHRpb25fY29u
dGVudF9kaXNwb3NpdGlvbihyb3c6IHNxbGl0ZTMuUm93KSAtPiBzdHI6CiAgICAiIiJSZXR1cm4g
UkZDIDU5ODcgQ29udGVudC1EaXNwb3NpdGlvbiBmaWxlbmFtZSBzbyBDbGFzaCBjbGllbnRzIHNo
b3cgY2xlYW4gbW9kZS1zcGVjaWZpYyBuYW1lcy4iIiIKICAgIHN1Yl9tb2RlID0gcm93WyJzdWJf
bW9kZSJdIGlmICJzdWJfbW9kZSIgaW4gcm93LmtleXMoKSBlbHNlICJjYW1wdXMiCiAgICBpZiBz
dWJfbW9kZSA9PSAibm9ybWFsIjoKICAgICAgICBhc2NpaV9uYW1lID0gIm5vcm1hbC1wcm94eSIK
ICAgICAgICB1dGY4X25hbWUgPSAi5bi46KeE5Luj55CGIgogICAgZWxzZToKICAgICAgICBhc2Np
aV9uYW1lID0gImNhbXB1cy1mcmVlIgogICAgICAgIHV0ZjhfbmFtZSA9ICLmoKHlm63lhY3mtYEi
CiAgICBlbmNvZGVkID0gdXJsbGliLnBhcnNlLnF1b3RlKHV0ZjhfbmFtZSwgc2FmZT0iIikKICAg
IHJldHVybiBmJ2F0dGFjaG1lbnQ7IGZpbGVuYW1lPSJ7YXNjaWlfbmFtZX0iOyBmaWxlbmFtZSo9
VVRGLThcJ1wne2VuY29kZWR9JwoKCmRlZiB1c2FnZV9zdGF0dXMocm93OiBzcWxpdGUzLlJvdywg
KiwgY29tcGFjdDogYm9vbCA9IEZhbHNlKSAtPiBzdHI6CiAgICB1c2VkID0gcm93WyJ1cGxvYWRf
Ynl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgaWYgbm90IHJvd1siZW5hYmxlZCJd
OgogICAgICAgIHJldHVybiBmIntyb3dbJ3VzZXJuYW1lJ119IOW3suWBnOeUqCDlt7LnlKh7Zm10
X2diKHVzZWQpfSIKICAgIHF1b3RhID0gcm93WyJxdW90YV9ieXRlcyJdCiAgICBpZiBxdW90YSA9
PSAwOgogICAgICAgIHJldHVybiBmIntyb3dbJ3VzZXJuYW1lJ119IOW3sueUqHtmbXRfZ2IodXNl
ZCl9IOWPr+eUqOS4jemZkOmHjyIKICAgIHJlbWFpbmluZyA9IG1heChxdW90YSAtIHVzZWQsIDAp
CiAgICBwcmVmaXggPSAi4pqg77iP6LaF6aKdICIgaWYgdXNlZCA+PSBxdW90YSBlbHNlICIiCiAg
ICBpZiBjb21wYWN0OgogICAgICAgIHJldHVybiBmIntwcmVmaXh9e3Jvd1sndXNlcm5hbWUnXX0g
5bey55Soe2ZtdF9nYih1c2VkKX0g5Y+v55Soe2ZtdF9nYihyZW1haW5pbmcpfSDpmZDpop17Zm10
X2diKHF1b3RhKX0iCiAgICByZXR1cm4gZiJ7cHJlZml4fXtyb3dbJ3VzZXJuYW1lJ119IOW3sueU
qHtmbXRfZ2IodXNlZCl9IOWJqeS9mXtmbXRfZ2IocmVtYWluaW5nKX0g6ZmQ6aKde2ZtdF9nYihx
dW90YSl9IgoKCmRlZiBhY3RpdmVfdXNlcnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBs
aXN0W3NxbGl0ZTMuUm93XToKICAgIHJldHVybiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00g
dXNlcnMgV0hFUkUgZW5hYmxlZD0xIE9SREVSIEJZIGlkIikuZmV0Y2hhbGwoKQoKCmRlZiBhbGxf
dXNlcnMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBsaXN0W3NxbGl0ZTMuUm93XToKICAg
IHJldHVybiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgT1JERVIgQlkgaWQiKS5m
ZXRjaGFsbCgpCgoKZGVmIGZpbmRfYmFzZV9oeTJfY29uZmlnKCkgLT4gdHVwbGVbUGF0aCwgZGlj
dF06CiAgICBwcmVmZXJyZWQgPSBDT05GX0RJUiAvICIxMl9oeXN0ZXJpYTJfaW5ib3VuZHMuanNv
biIKICAgIGNhbmRpZGF0ZXMgPSBbcHJlZmVycmVkXSBpZiBwcmVmZXJyZWQuZXhpc3RzKCkgZWxz
ZSBbXQogICAgY2FuZGlkYXRlcy5leHRlbmQoCiAgICAgICAgcCBmb3IgcCBpbiBzb3J0ZWQoQ09O
Rl9ESVIuZ2xvYigiKmh5c3RlcmlhMl9pbmJvdW5kcy5qc29uIikpCiAgICAgICAgaWYgcCAhPSBw
cmVmZXJyZWQgYW5kIG5vdCBwLm5hbWUuc3RhcnRzd2l0aCgiMzBfc2J1c2VyXyIpCiAgICApCiAg
ICBmb3IgcGF0aCBpbiBjYW5kaWRhdGVzOgogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9
IGpzb24ubG9hZHMocGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IikpCiAgICAgICAgICAg
IGluYm91bmQgPSBkYXRhLmdldCgiaW5ib3VuZHMiLCBbXSlbMF0KICAgICAgICAgICAgaWYgaW5i
b3VuZC5nZXQoInR5cGUiKSA9PSAiaHlzdGVyaWEyIjoKICAgICAgICAgICAgICAgIHJldHVybiBw
YXRoLCBpbmJvdW5kCiAgICAgICAgZXhjZXB0IChPU0Vycm9yLCBqc29uLkpTT05EZWNvZGVFcnJv
ciwgSW5kZXhFcnJvciwgVHlwZUVycm9yKToKICAgICAgICAgICAgY29udGludWUKICAgIHJhaXNl
IE1hbmFnZXJFcnJvcigi5pyq5om+5Yiw5Z+656GAIEh5c3RlcmlhMiDlhaXnq5nphY3nva7vvIzo
r7flhYjnlKjkuLvohJrmnKzlronoo4UgSHlzdGVyaWEy44CCIikKCgpkZWYgZmluZF9iYXNlX3R1
aWNfY29uZmlnKCkgLT4gdHVwbGVbUGF0aCwgZGljdF0gfCBOb25lOgogICAgcHJlZmVycmVkID0g
Q09ORl9ESVIgLyAiMTNfdHVpY19pbmJvdW5kcy5qc29uIgogICAgY2FuZGlkYXRlcyA9IFtwcmVm
ZXJyZWRdIGlmIHByZWZlcnJlZC5leGlzdHMoKSBlbHNlIFtdCiAgICBjYW5kaWRhdGVzLmV4dGVu
ZCgKICAgICAgICBwIGZvciBwIGluIHNvcnRlZChDT05GX0RJUi5nbG9iKCIqdHVpY19pbmJvdW5k
cy5qc29uIikpCiAgICAgICAgaWYgcCAhPSBwcmVmZXJyZWQgYW5kIG5vdCBwLm5hbWUuc3RhcnRz
d2l0aCgiMzFfc2J1c2VyXyIpCiAgICApCiAgICBmb3IgcGF0aCBpbiBjYW5kaWRhdGVzOgogICAg
ICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMocGF0aC5yZWFkX3RleHQoZW5j
b2Rpbmc9InV0Zi04IikpCiAgICAgICAgICAgIGluYm91bmQgPSBkYXRhLmdldCgiaW5ib3VuZHMi
LCBbXSlbMF0KICAgICAgICAgICAgaWYgaW5ib3VuZC5nZXQoInR5cGUiKSA9PSAidHVpYyI6CiAg
ICAgICAgICAgICAgICByZXR1cm4gcGF0aCwgaW5ib3VuZAogICAgICAgIGV4Y2VwdCAoT1NFcnJv
ciwganNvbi5KU09ORGVjb2RlRXJyb3IsIEluZGV4RXJyb3IsIFR5cGVFcnJvcik6CiAgICAgICAg
ICAgIGNvbnRpbnVlCiAgICByZXR1cm4gTm9uZQoKCmRlZiBiYXNlX3Byb3h5X2xpbmVzKCkgLT4g
bGlzdFtzdHJdOgogICAgcGF0aCA9IFNVQlNDUklCRV9ESVIgLyAicHJveGllcyIKICAgIGlmIG5v
dCBwYXRoLmV4aXN0cygpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5YiwIHN1
YnNjcmliZS9wcm94aWVz77yM6K+35YWI5ZCv55So6K6i6ZiF5bm255Sf5oiQ6IqC54K55L+h5oGv
44CCIikKICAgIHJlc3VsdCA9IFsKICAgICAgICBsaW5lIGZvciBsaW5lIGluIHBhdGgucmVhZF90
ZXh0KGVuY29kaW5nPSJ1dGYtOCIpLnNwbGl0bGluZXMoKQogICAgICAgIGlmICgidHlwZTogaHlz
dGVyaWEyIiBpbiBsaW5lIG9yICJ0eXBlOiB0dWljIiBpbiBsaW5lKQogICAgICAgIGFuZCBsaW5l
LmxzdHJpcCgpLnN0YXJ0c3dpdGgoIi0iKQogICAgXQogICAgaWYgbm90IGFueSgidHlwZTogaHlz
dGVyaWEyIiBpbiBsaW5lIGZvciBsaW5lIGluIHJlc3VsdCk6CiAgICAgICAgcmFpc2UgTWFuYWdl
ckVycm9yKCLln7rnoYDorqLpmIXkuK3msqHmnIkgSHlzdGVyaWEyIOiKgueCueOAgiIpCiAgICBp
ZiBmaW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZSBhbmQgbm90IGFueSgidHlwZTog
dHVpYyIgaW4gbGluZSBmb3IgbGluZSBpbiByZXN1bHQpOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi5bey5a6J6KOFIFRVSUPvvIzkvYbln7rnoYDorqLpmIXkuK3msqHmnIkgVFVJQyDoioLn
grnjgIIiKQoKICAgICMgQ2xhc2gg5Lya6buY6K6k6YCJ5LitIHNlbGVjdCDnu4Tph4znmoTnrKzk
uIDkuKroioLngrnjgILml6Dorrrlronoo4Xml7bnvZHljaHlnLDlnYDnmoQKICAgICMg5Y6f5aeL
6aG65bqP5aaC5L2V77yM6YO95oqK5Y+M5Y2P6K6u55qEIElQdjYg6IqC54K55pS+5ZyoIElQdjQg
6IqC54K55YmN6Z2i77yb5ZCM5LiACiAgICAjIOWcsOWdgOaXj+WGheS7jeS/neaMgSBIeXN0ZXJp
YTIvVFVJQyDlkozlkITlnLDlnYDljp/mnInnmoTnqLPlrprpobrluo/jgIIKICAgIGRlZiBpc19p
cHY2X3Byb3h5KGxpbmU6IHN0cikgLT4gYm9vbDoKICAgICAgICBtYXRjaCA9IHJlLnNlYXJjaChy
Iig/Ol58LFxzKilzZXJ2ZXI6XHMqKFwiW15cIl0qXCJ8J1teJ10qJ3xbXix9XHNdKykiLCBsaW5l
KQogICAgICAgIGlmIG1hdGNoIGlzIE5vbmU6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAg
ICAgIHNlcnZlciA9IG1hdGNoLmdyb3VwKDEpLnN0cmlwKCJcIidbXSIpCiAgICAgICAgcmV0dXJu
ICI6IiBpbiBzZXJ2ZXIKCiAgICByZXR1cm4gKAogICAgICAgIFtsaW5lIGZvciBsaW5lIGluIHJl
c3VsdCBpZiBpc19pcHY2X3Byb3h5KGxpbmUpXQogICAgICAgICsgW2xpbmUgZm9yIGxpbmUgaW4g
cmVzdWx0IGlmIG5vdCBpc19pcHY2X3Byb3h5KGxpbmUpXQogICAgKQoKCmRlZiBiYXNlX2h5Ml9w
cm94eV9saW5lcygpIC0+IGxpc3Rbc3RyXToKICAgIHJldHVybiBbbGluZSBmb3IgbGluZSBpbiBi
YXNlX3Byb3h5X2xpbmVzKCkgaWYgInR5cGU6IGh5c3RlcmlhMiIgaW4gbGluZV0KCgpkZWYgc3Vi
c2NyaXB0aW9uX2Jhc2VfdXJsX3N0YXRlX3BhdGgoKSAtPiBQYXRoOgogICAgIiIiUmV0dXJuIHRo
ZSByb290LW9ubHkgc3RhdGUgZmlsZSB3cml0dGVuIGJ5IHRoZSBpbnN0YWxsZXIuCgogICAgU3Ry
aWN0IG11bHRpLXVzZXIgaW5zdGFsbGF0aW9ucyBpbnRlbnRpb25hbGx5IGhhdmUgbm8gcHVibGlj
IHN1YnNjcmlwdGlvbgogICAgVVJMLCBzbyB0aGUgbWFuYWdlciBtdXN0IG5vdCB0cnkgdG8gcmVj
b25zdHJ1Y3QgaXRzIG93biBhZGRyZXNzIGZyb20gYW4KICAgIGV4dGVybmFsbHkgcmVhY2hhYmxl
IHN1YnNjcmlwdGlvbiBwYXRoLgogICAgIiIiCiAgICByZXR1cm4gVVNFUlNfRElSIC8gInN1YnNj
cmlwdGlvbi1iYXNlLXVybCIKCgpkZWYgc3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkgLT4gc3RyOgog
ICAgc3RhdGVfcGF0aCA9IHN1YnNjcmlwdGlvbl9iYXNlX3VybF9zdGF0ZV9wYXRoKCkKICAgIGlm
IHN0YXRlX3BhdGguZXhpc3RzKCk6CiAgICAgICAgdmFsdWUgPSBzdGF0ZV9wYXRoLnJlYWRfdGV4
dChlbmNvZGluZz0idXRmLTgiLCBlcnJvcnM9InN0cmljdCIpLnN0cmlwKCkucnN0cmlwKCIvIikK
ICAgICAgICBpZiByZS5mdWxsbWF0Y2gociJodHRwcz86Ly8oPzpcW1teXS9cc10rXF18W0EtWmEt
ejAtOS4tXSspKD86OlswLTldezEsNX0pPyIsIHZhbHVlKToKICAgICAgICAgICAgcmV0dXJuIHZh
bHVlCiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi6K6i6ZiF5pyN5Yqh5Zmo5Zyw5Z2A54q2
5oCB5paH5Lu25peg5pWI77yae3N0YXRlX3BhdGh9IikKCiAgICAjIENvbXBhdGliaWxpdHkgd2l0
aCBpbnN0YWxsYXRpb25zIGNyZWF0ZWQgYmVmb3JlIHN0cmljdCBtdWx0aS11c2VyIG1vZGUuCiAg
ICBzb3VyY2VzID0gW1dPUktfRElSIC8gImxpc3QiLCBTVUJTQ1JJQkVfRElSIC8gImNsYXNoLWNh
bXB1cy1mcmVlIiwgU1VCU0NSSUJFX0RJUiAvICJjbGFzaCJdCiAgICBwYXR0ZXJucyA9IFsKICAg
ICAgICByZS5jb21waWxlKHIiKGh0dHBzPzovLyg/OlxbW15dXStcXXxbXi9cc10rPykoPzo6XGQr
KT8pL1teL1xzXSsvY2xhc2gtY2FtcHVzLWZyZWUiKSwKICAgICAgICByZS5jb21waWxlKHIidXJs
OlxzKihodHRwcz86Ly8oPzpcW1teXV0rXF18W14vXHNdKz8pKD86OlxkKyk/KS9bXi9cc10rL3By
b3hpZXMiKSwKICAgIF0KICAgIGZvciBwYXRoIGluIHNvdXJjZXM6CiAgICAgICAgaWYgbm90IHBh
dGguZXhpc3RzKCk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdGV4dCA9IEFOU0lfUkUu
c3ViKCIiLCBwYXRoLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiLCBlcnJvcnM9Imlnbm9yZSIp
KQogICAgICAgIGZvciBwYXR0ZXJuIGluIHBhdHRlcm5zOgogICAgICAgICAgICBtYXRjaCA9IHBh
dHRlcm4uc2VhcmNoKHRleHQpCiAgICAgICAgICAgIGlmIG1hdGNoOgogICAgICAgICAgICAgICAg
cmV0dXJuIG1hdGNoLmdyb3VwKDEpLnJzdHJpcCgiLyIpCiAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
IuaXoOazleS7jueOsOacieiuoumYheaWh+S7tuehruWumuiuoumYheacjeWKoeWZqOWcsOWdgOOA
guivt+WFiOi/kOihjOS4u+iEmuacrOafpeeci+iKgueCueS/oeaBr+OAgiIpCgoKZGVmIGF0b21p
Y193cml0ZShwYXRoOiBQYXRoLCBjb250ZW50OiBzdHIsIG1vZGU6IGludCA9IDBvNjAwKSAtPiBO
b25lOgogICAgcGF0aC5wYXJlbnQubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQog
ICAgdGVtcCA9IHBhdGgud2l0aF9uYW1lKGYiLntwYXRoLm5hbWV9Lntvcy5nZXRwaWQoKX0udG1w
IikKICAgIHRlbXAud3JpdGVfdGV4dChjb250ZW50LCBlbmNvZGluZz0idXRmLTgiKQogICAgb3Mu
Y2htb2QodGVtcCwgbW9kZSkKICAgIG9zLnJlcGxhY2UodGVtcCwgcGF0aCkKCgpkZWYgeWFtbF9x
dW90ZSh2YWx1ZTogc3RyKSAtPiBzdHI6CiAgICByZXR1cm4ganNvbi5kdW1wcyh2YWx1ZSwgZW5z
dXJlX2FzY2lpPUZhbHNlKQoKCmRlZiB0dWljX3V1aWQocm93OiBzcWxpdGUzLlJvdykgLT4gc3Ry
OgogICAgIiIiRGVyaXZlIGEgc3RhYmxlIG5vbi1zZWNyZXQgVFVJQyBVVUlEIGZyb20gdGhlIHJv
dGF0YWJsZSB1c2VyIHBhc3N3b3JkLiIiIgogICAgcmV0dXJuIHN0cih1dWlkLnV1aWQ1KHV1aWQu
TkFNRVNQQUNFX1VSTCwgZiJzYi11c2VyLXR1aWM6e3Jvd1sncGFzc3dvcmQnXX0iKSkKCgpkZWYg
Y3VzdG9taXplX3Byb3h5X2xpbmUobGluZTogc3RyLCByb3c6IHNxbGl0ZTMuUm93LCBuYW1lOiBz
dHIpIC0+IHN0cjoKICAgIHVwZGF0ZWQgPSByZS5zdWIociduYW1lOlxzKiJbXiJdKiInLCBmIm5h
bWU6IHt5YW1sX3F1b3RlKG5hbWUpfSIsIGxpbmUsIGNvdW50PTEpCiAgICBpZiAidHlwZTogdHVp
YyIgaW4gbGluZToKICAgICAgICBpZiBub3Qgcm93WyJ0dWljX3BvcnQiXToKICAgICAgICAgICAg
cmFpc2UgTWFuYWdlckVycm9yKGYi55So5oi3IHtyb3dbJ3VzZXJuYW1lJ119IOWwmuacquWIhumF
jSBUVUlDIOerr+WPo+OAgiIpCiAgICAgICAgdXBkYXRlZCA9IHJlLnN1YihyInBvcnQ6XHMqWzAt
OV0rIiwgZiJwb3J0OiB7cm93Wyd0dWljX3BvcnQnXX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAg
ICAgIHVwZGF0ZWQgPSByZS5zdWIociJ1dWlkOlxzKlteLH1dKyIsIGYidXVpZDoge3lhbWxfcXVv
dGUodHVpY191dWlkKHJvdykpfSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICBlbHNlOgogICAgICAg
IHVwZGF0ZWQgPSByZS5zdWIociJwb3J0OlxzKlswLTldKyIsIGYicG9ydDoge3Jvd1sncG9ydCdd
fSIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICAgICAgaWYgbm90IHJvd1siaXNfYWRtaW4iXToKICAg
ICAgICAgICAgdXNlcl91cCA9IGludChyb3dbInVwX21icHMiXSkgaWYgInVwX21icHMiIGluIHJv
dy5rZXlzKCkgZWxzZSAwCiAgICAgICAgICAgIHVzZXJfZG93biA9IGludChyb3dbImRvd25fbWJw
cyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMAogICAgICAgICAgICBpZiB1
c2VyX3VwID4gMDoKICAgICAgICAgICAgICAgIHVwZGF0ZWQsIHVwX24gPSByZS5zdWJuKAogICAg
ICAgICAgICAgICAgICAgIHIndXA6XHMqKD86IlteIl0qInxcJ1teXCddKlwnfFteLH1dKyknLAog
ICAgICAgICAgICAgICAgICAgIGYndXA6ICJ7dXNlcl91cH0gTWJwcyInLAogICAgICAgICAgICAg
ICAgICAgIHVwZGF0ZWQsCiAgICAgICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAg
ICAgICkKICAgICAgICAgICAgICAgIGlmIHVwX24gPT0gMCBhbmQgdXBkYXRlZC5yc3RyaXAoKS5l
bmRzd2l0aCgifSIpOgogICAgICAgICAgICAgICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJcfVxz
KiQiLCBmJywgdXA6ICJ7dXNlcl91cH0gTWJwcyJ9fScsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICAg
ICAgICAgIGlmIHVzZXJfZG93biA+IDA6CiAgICAgICAgICAgICAgICB1cGRhdGVkLCBkb3duX24g
PSByZS5zdWJuKAogICAgICAgICAgICAgICAgICAgIHInZG93bjpccyooPzoiW14iXSoifFwnW15c
J10qXCd8W14sfV0rKScsCiAgICAgICAgICAgICAgICAgICAgZidkb3duOiAie3VzZXJfZG93bn0g
TWJwcyInLAogICAgICAgICAgICAgICAgICAgIHVwZGF0ZWQsCiAgICAgICAgICAgICAgICAgICAg
Y291bnQ9MSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAgIGlmIGRvd25fbiA9PSAw
IGFuZCB1cGRhdGVkLnJzdHJpcCgpLmVuZHN3aXRoKCJ9Iik6CiAgICAgICAgICAgICAgICAgICAg
dXBkYXRlZCA9IHJlLnN1YihyIlx9XHMqJCIsIGYnLCBkb3duOiAie3VzZXJfZG93bn0gTWJwcyJ9
fScsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRhdGVkID0gcmUuc3ViKHIicGFzc3dvcmQ6XHMq
W14sfV0rIiwgZiJwYXNzd29yZDoge3lhbWxfcXVvdGUocm93WydwYXNzd29yZCddKX0iLCB1cGRh
dGVkLCBjb3VudD0xKQogICAgdXBkYXRlZCA9IHJlLnN1YihyIiw/XHMqcG9ydHM6XHMqW14sXSss
XHMqaG9wLWludGVydmFsOlxzKlteLF0rIiwgIiIsIHVwZGF0ZWQsIGNvdW50PTEpCiAgICB1cGRh
dGVkID0gcmUuc3ViKHIiLFxzKnJlYWxtLW9wdHM6XHMqXHsuKlx9KD89XH0pIiwgIiIsIHVwZGF0
ZWQsIGNvdW50PTEpCiAgICByZXR1cm4gdXBkYXRlZAoKCmRlZiBfc3ludGhlc2l6ZV9wcm94eV9s
aW5lX2Zvcl9pcCh0ZW1wbGF0ZV9saW5lOiBzdHIsIGlwX3N0cjogc3RyKSAtPiBzdHI6CiAgICAi
IiJDbG9uZSBhIGJhc2UgcHJveHkgbGluZSBmb3IgYW4gYXNzaWduZWQgTklDIElQIHRoYXQgaXNu
J3QgbGlzdGVkIGluIHN1YnNjcmliZS9wcm94aWVzLiIiIgogICAgdXBkYXRlZCA9IHJlLnN1YigK
ICAgICAgICByIihzZXJ2ZXI6XHMqKSg/OlwiW15cIl0qXCJ8J1teJ10qJ3xbXix9XHNdKykiLAog
ICAgICAgIGxhbWJkYSBtOiBmInttLmdyb3VwKDEpfXtpcF9zdHJ9IiwKICAgICAgICB0ZW1wbGF0
ZV9saW5lLAogICAgICAgIGNvdW50PTEsCiAgICApCiAgICBuYW1lX21hdGNoID0gcmUuc2VhcmNo
KHInbmFtZTpccyoiKFteIl0qKSInLCB1cGRhdGVkKQogICAgaWYgbmFtZV9tYXRjaDoKICAgICAg
ICBvbGRfbmFtZSA9IG5hbWVfbWF0Y2guZ3JvdXAoMSkKICAgICAgICBpZiByZS5zZWFyY2gociJc
W1teXF1dK1xdIiwgb2xkX25hbWUpOgogICAgICAgICAgICBuZXdfbmFtZSA9IHJlLnN1YihyIlxb
W15cXV0rXF0iLCBmIlt7aXBfc3RyfV0iLCBvbGRfbmFtZSwgY291bnQ9MSkKICAgICAgICBlbHNl
OgogICAgICAgICAgICBuZXdfbmFtZSA9IGYie29sZF9uYW1lfSBbe2lwX3N0cn1dIgogICAgICAg
IHVwZGF0ZWQgPSByZS5zdWIociduYW1lOlxzKiJbXiJdKiInLCBmIm5hbWU6IHt5YW1sX3F1b3Rl
KG5ld19uYW1lKX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgcmV0dXJuIHVwZGF0ZWQKCgpkZWYg
dXNlcl9wcm94eV9saW5lcyhyb3c6IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUz
LlJvd10pIC0+IGxpc3Rbc3RyXToKICAgIGJhc2VfbGluZXMgPSBiYXNlX3Byb3h5X2xpbmVzKCkK
ICAgIGFzc2lnbmVkX3JhdyA9ICJbXSIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKHJvd1siYXNz
aWduZWRfaXBzIl0gaWYgImFzc2lnbmVkX2lwcyIgaW4gcm93LmtleXMoKSBlbHNlICJbXSIpCiAg
ICBhc3NpZ25lZF9saXN0ID0gcGFyc2VfdXNlcl9hc3NpZ25lZF9pcHMoYXNzaWduZWRfcmF3KQog
ICAgaWYgYXNzaWduZWRfbGlzdDoKICAgICAgICBhc3NpZ25lZF9zZXQgPSBzZXQoYXNzaWduZWRf
bGlzdCkKICAgICAgICBmaWx0ZXJlZCA9IFtsaW5lIGZvciBsaW5lIGluIGJhc2VfbGluZXMgaWYg
ZXh0cmFjdF9wcm94eV9zZXJ2ZXJfaXAobGluZSkgaW4gYXNzaWduZWRfc2V0XQogICAgICAgIGNv
dmVyZWRfaXBzID0gewogICAgICAgICAgICBpcCBmb3IgbGluZSBpbiBmaWx0ZXJlZCBmb3IgaXAg
aW4gKGV4dHJhY3RfcHJveHlfc2VydmVyX2lwKGxpbmUpLCkgaWYgaXAgaXMgbm90IE5vbmUKICAg
ICAgICB9CiAgICAgICAgbWlzc2luZ19pcHMgPSBbaXAgZm9yIGlwIGluIGFzc2lnbmVkX2xpc3Qg
aWYgaXAgbm90IGluIGNvdmVyZWRfaXBzXQogICAgICAgIGlmIG1pc3NpbmdfaXBzOgogICAgICAg
ICAgICBoeTJfdHBsID0gbmV4dCgobGluZSBmb3IgbGluZSBpbiBiYXNlX2xpbmVzIGlmICJ0eXBl
OiBoeXN0ZXJpYTIiIGluIGxpbmUpLCBOb25lKQogICAgICAgICAgICB0dWljX3RwbCA9IG5leHQo
KGxpbmUgZm9yIGxpbmUgaW4gYmFzZV9saW5lcyBpZiAidHlwZTogdHVpYyIgaW4gbGluZSksIE5v
bmUpCiAgICAgICAgICAgIGZvciBpcF9zdHIgaW4gbWlzc2luZ19pcHM6CiAgICAgICAgICAgICAg
ICBpZiBoeTJfdHBsIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIGZpbHRlcmVkLmFw
cGVuZChfc3ludGhlc2l6ZV9wcm94eV9saW5lX2Zvcl9pcChoeTJfdHBsLCBpcF9zdHIpKQogICAg
ICAgICAgICAgICAgaWYgdHVpY190cGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAg
ZmlsdGVyZWQuYXBwZW5kKF9zeW50aGVzaXplX3Byb3h5X2xpbmVfZm9yX2lwKHR1aWNfdHBsLCBp
cF9zdHIpKQogICAgICAgIGlmIGZpbHRlcmVkOgogICAgICAgICAgICB2Nl9saW5lcyA9IFsKICAg
ICAgICAgICAgICAgIGxpbmUgZm9yIGxpbmUgaW4gZmlsdGVyZWQKICAgICAgICAgICAgICAgIGlm
IChleHRyYWN0X3Byb3h5X3NlcnZlcl9pcChsaW5lKSBvciAiIikuZmluZCgiOiIpICE9IC0xCiAg
ICAgICAgICAgIF0KICAgICAgICAgICAgdjRfbGluZXMgPSBbCiAgICAgICAgICAgICAgICBsaW5l
IGZvciBsaW5lIGluIGZpbHRlcmVkCiAgICAgICAgICAgICAgICBpZiAoZXh0cmFjdF9wcm94eV9z
ZXJ2ZXJfaXAobGluZSkgb3IgIiIpLmZpbmQoIjoiKSA9PSAtMQogICAgICAgICAgICBdCiAgICAg
ICAgICAgIGJhc2VfbGluZXMgPSB2Nl9saW5lcyArIHY0X2xpbmVzCiAgICByZXN1bHQgPSBbXQog
ICAgZm9yIGluZGV4LCBsaW5lIGluIGVudW1lcmF0ZShiYXNlX2xpbmVzLCAxKToKICAgICAgICBt
YXRjaCA9IHJlLnNlYXJjaChyJ25hbWU6XHMqIihbXiJdKikiJywgbGluZSkKICAgICAgICBwcm90
b2NvbCA9ICJUVUlDIiBpZiAidHlwZTogdHVpYyIgaW4gbGluZSBlbHNlICJIeXN0ZXJpYTIiCiAg
ICAgICAgb3JpZ2luYWxfbmFtZSA9IG1hdGNoLmdyb3VwKDEpIGlmIG1hdGNoIGVsc2UgZiJ7cHJv
dG9jb2x9ICN7aW5kZXh9IgogICAgICAgICMg55yf5a6e6IqC54K55Y+q5L+d55WZ5q2j5bi45ZCN
56ew44CC5rWB6YeP5L+h5oGv5Y2V54us5pS+5YWl5LiA5Liq5LiN5Y+C5LiO5rWL6YCf5oiW5YiG
5rWB55qE5Luj55CG57uE44CCCiAgICAgICAgcmVzdWx0LmFwcGVuZChjdXN0b21pemVfcHJveHlf
bGluZShsaW5lLCByb3csIG9yaWdpbmFsX25hbWUpKQogICAgcmV0dXJuIHJlc3VsdAoKCmRlZiB1
c2FnZV9wcm94eV9uYW1lKHJvdzogc3FsaXRlMy5Sb3csIHNlcnZlcl9xdW90YTogaW50LCBzZXJ2
ZXJfcmVtYWluaW5nOiBpbnQpIC0+IHN0cjoKICAgICIiIlJldHVybiBvbmUgZGlzcGxheS1vbmx5
IHByb3h5IG5hbWUgZm9yIG9uZSB2aXNpYmxlIHVzZXIncyB1c2FnZS4iIiIKICAgIHJvbGUgPSAi
566h55CG5ZGYIiBpZiByb3dbImlzX2FkbWluIl0gZWxzZSAi55So5oi3IgogICAgaWYgcm93WyJx
dW90YV9ieXRlcyJdID09IDA6CiAgICAgICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyBy
b3dbImRvd25sb2FkX2J5dGVzIl0KICAgICAgICBzdGF0ZSA9ICLlt7LlgZznlKggIiBpZiBub3Qg
cm93WyJlbmFibGVkIl0gZWxzZSAiIgogICAgICAgIHJldHVybiAoCiAgICAgICAgICAgIGYi8J+T
iiB7cm9sZX0ge3Jvd1sndXNlcm5hbWUnXX0ge3N0YXRlfeW3sueUqHtmbXRfdHJhZmZpYyh1c2Vk
KX0gIgogICAgICAgICAgICBmIuWFseS6q+WPr+eUqHtmbXRfdHJhZmZpYyhzZXJ2ZXJfcmVtYWlu
aW5nKX0g5pyI5LiK6ZmQe2ZtdF90cmFmZmljKHNlcnZlcl9xdW90YSl9IgogICAgICAgICkKICAg
IHJldHVybiBmIvCfk4oge3JvbGV9IHt1c2FnZV9zdGF0dXMocm93LCBjb21wYWN0PVRydWUpfSIK
CgpkZWYgc3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJveHlfbmFtZSgKICAgIHJvdzogc3FsaXRlMy5S
b3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwgc2VydmVyX3F1b3RhOiBpbnQKKSAtPiBz
dHI6CiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJf
cXVvdGEpCiAgICBpZiB1c2FnZVsidXNlc19zZXJ2ZXJfcXVvdGEiXToKICAgICAgICByZXR1cm4g
KAogICAgICAgICAgICBmIvCfk4og5pyI5rWB6YeP5oC76K6hIOW3sueUqHtmbXRfdHJhZmZpYyh1
c2FnZVsndXNlZF9ieXRlcyddKX0gIgogICAgICAgICAgICBmIuWPr+eUqHtmbXRfdHJhZmZpYyh1
c2FnZVsncmVtYWluaW5nX2J5dGVzJ10pfSDkuIrpmZB7Zm10X3RyYWZmaWModXNhZ2VbJ3RvdGFs
X2J5dGVzJ10pfSIKICAgICAgICApCiAgICByZXR1cm4gdXNhZ2VfcHJveHlfbmFtZShyb3csIHNl
cnZlcl9xdW90YSwgbWF4KHNlcnZlcl9xdW90YSAtIHVzYWdlWyJ1c2VkX2J5dGVzIl0sIDApKQoK
CmRlZiBhZGRfdXNhZ2VfcHJveHlfZ3JvdXAoCiAgICBjb25maWc6IHN0ciwgcm93OiBzcWxpdGUz
LlJvdywgZXZlcnlvbmU6IGxpc3Rbc3FsaXRlMy5Sb3ddLCBzZXJ2ZXJfcXVvdGE6IGludAopIC0+
IHN0cjoKICAgICIiIkluc2VydCBvbmUgZml4ZWQgdXNhZ2UgZ3JvdXAgYmFja2VkIG9ubHkgYnkg
bG9jYWwgZGlyZWN0IGRpc3BsYXkgaXRlbXMuIiIiCiAgICB1c2FnZSA9IHN1YnNjcmlwdGlvbl91
c2FnZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpCiAgICBpZiB1c2FnZVsidXNlc19zZXJ2
ZXJfcXVvdGEiXToKICAgICAgICBuYW1lcyA9IFtzdWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9u
YW1lKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSldCiAgICAgICAgbmFtZXMuZXh0ZW5kKAog
ICAgICAgICAgICB1c2FnZV9wcm94eV9uYW1lKGl0ZW0sIHNlcnZlcl9xdW90YSwgdXNhZ2VbInJl
bWFpbmluZ19ieXRlcyJdKQogICAgICAgICAgICBmb3IgaXRlbSBpbiBldmVyeW9uZQogICAgICAg
ICkKICAgIGVsc2U6CiAgICAgICAgbmFtZXMgPSBbc3Vic2NyaXB0aW9uX3N1bW1hcnlfcHJveHlf
bmFtZShyb3csIGV2ZXJ5b25lLCBzZXJ2ZXJfcXVvdGEpXQogICAgZGlzcGxheV9wcm94aWVzID0g
IiIuam9pbigKICAgICAgICBmIiAgLSBuYW1lOiB7eWFtbF9xdW90ZShuYW1lKX1cbiIKICAgICAg
ICAiICAgIHR5cGU6IGRpcmVjdFxuIgogICAgICAgICIgICAgdWRwOiB0cnVlXG4iCiAgICAgICAg
Zm9yIG5hbWUgaW4gbmFtZXMKICAgICkKICAgIGdyb3VwID0gKAogICAgICAgIGYiICAtIG5hbWU6
IHt5YW1sX3F1b3RlKCfwn5OKIOaVtOS9k+a1gemHj+ajgOa1iycpfVxuIgogICAgICAgICIgICAg
dHlwZTogc2VsZWN0XG4iCiAgICAgICAgIiAgICBwcm94aWVzOlxuIgogICAgICAgICsgIiIuam9p
bihmIiAgICAgIC0ge3lhbWxfcXVvdGUobmFtZSl9XG4iIGZvciBuYW1lIGluIG5hbWVzKQogICAg
KQogICAgdXBkYXRlZCwgcHJveGllc19jb3VudCA9IHJlLnN1Ym4oCiAgICAgICAgciIoP20pXnBy
b3hpZXM6WyBcdF0qJCIsIGYicHJveGllczpcbntkaXNwbGF5X3Byb3hpZXN9IiwgY29uZmlnLCBj
b3VudD0xCiAgICApCiAgICBpZiBwcm94aWVzX2NvdW50ICE9IDE6CiAgICAgICAgcmFpc2UgTWFu
YWdlckVycm9yKCLorqLpmIXmqKHmnb/nvLrlsJEgcHJveGllc++8jOaXoOazleWKoOWFpea1gemH
j+S/oeaBr+WxleekuumhueOAgiIpCiAgICB1cGRhdGVkLCBncm91cHNfY291bnQgPSByZS5zdWJu
KAogICAgICAgIHIiKD9tKV5wcm94eS1ncm91cHM6WyBcdF0qJCIsIGYicHJveHktZ3JvdXBzOlxu
e2dyb3VwfSIsIHVwZGF0ZWQsIGNvdW50PTEKICAgICkKICAgIGlmIGdyb3Vwc19jb3VudCAhPSAx
OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi6K6i6ZiF5qih5p2/57y65bCRIHByb3h5LWdy
b3Vwc++8jOaXoOazleWKoOWFpea1gemHj+S/oeaBr+S7o+eQhue7hOOAgiIpCiAgICByZXR1cm4g
dXBkYXRlZAoKCmRlZiBhcHBseV9jYW1wdXNfbW9kZSgKICAgIGNvbmZpZzogc3RyLAogICAgcHJv
dmlkZXJfdXJsOiBzdHIgfCBOb25lID0gTm9uZSwKICAgIGRpcmVjdF9ydWxlc191cmw6IHN0ciB8
IE5vbmUgPSBOb25lLAopIC0+IHN0cjoKICAgICIiIklkZW1wb3RlbnRseSBjb25maWd1cmUgY2Ft
cHVzIG1vZGU6IFFRL1dlQ2hhdCBzcGxpdCwgZHluYW1pYyBhdXRvLXBvb2wgJiBuaWdodC1mcmVl
IGRpcmVjdCBydWxlcy4iIiIKICAgIGlmIG5vdCBwcm92aWRlcl91cmw6CiAgICAgICAgdXJsX21h
dGNoID0gcmUuc2VhcmNoKHIiKD9tKV5ccyp1cmw6XHMqKFxTKy91c2VyL1thLWYwLTldezY0fS9w
cm94aWVzKSg/Olw/XFMrKT9ccyokIiwgY29uZmlnKQogICAgICAgIGlmIHVybF9tYXRjaDoKICAg
ICAgICAgICAgcHJvdmlkZXJfdXJsID0gdXJsX21hdGNoLmdyb3VwKDEpCiAgICBpZiBub3QgZGly
ZWN0X3J1bGVzX3VybCBhbmQgcHJvdmlkZXJfdXJsIGFuZCBwcm92aWRlcl91cmwuZW5kc3dpdGgo
Ii9wcm94aWVzIik6CiAgICAgICAgZGlyZWN0X3J1bGVzX3VybCA9IHByb3ZpZGVyX3VybFs6LWxl
bigiL3Byb3hpZXMiKV0gKyAiL2RpcmVjdC1ydWxlcyIKCiAgICBpZiBwcm92aWRlcl91cmw6CiAg
ICAgICAgYXV0b19wb29sX3VybCA9IGYie3Byb3ZpZGVyX3VybH0/cG9vbD1hdXRvIgoKICAgICAg
ICBkZWYgX3Jld3JpdGVfdjZfcHJvdmlkZXIobWF0Y2g6IHJlLk1hdGNoKSAtPiBzdHI6CiAgICAg
ICAgICAgIGhlYWRlciA9IG1hdGNoLmdyb3VwKDEpCiAgICAgICAgICAgIGJvZHkgPSBtYXRjaC5n
cm91cCgyKQogICAgICAgICAgICBib2R5ID0gcmUuc3ViKAogICAgICAgICAgICAgICAgciIoP20p
XihbIFx0XXs0fXVybDpbIFx0XSopXFMrWyBcdF0qJCIsCiAgICAgICAgICAgICAgICBsYW1iZGEg
bTogZiJ7bS5ncm91cCgxKX17YXV0b19wb29sX3VybH0iLAogICAgICAgICAgICAgICAgYm9keSwK
ICAgICAgICAgICAgKQogICAgICAgICAgICBib2R5ID0gcmUuc3ViKHIiKD9tKV4oWyBcdF17NH1p
bnRlcnZhbDopWyBcdF0qXGQrWyBcdF0qJCIsIHIiXDEgNjAiLCBib2R5KQogICAgICAgICAgICBi
b2R5ID0gcmUuc3ViKHIiKD9tKV5bIFx0XXs0fSNbXlxuXSrov4fmu6Tlj5HnlJ/lnKjliqDlkI7n
vIDkuYvliY1bXlxuXSpcbiIsICIiLCBib2R5KQogICAgICAgICAgICBib2R5ID0gcmUuc3ViKHIi
KD9tKV5bIFx0XXs0fWZpbHRlcjpbIFx0XSpbXlxuXSpcbiIsICIiLCBib2R5KQogICAgICAgICAg
ICBib2R5ID0gcmUuc3ViKAogICAgICAgICAgICAgICAgcicoP20pXihbIFx0XXs2fWFkZGl0aW9u
YWwtc3VmZml4OlsgXHRdKikiIFx8djYiWyBcdF0qJCcsCiAgICAgICAgICAgICAgICByJ1wxIiB8
YXV0byInLAogICAgICAgICAgICAgICAgYm9keSwKICAgICAgICAgICAgKQogICAgICAgICAgICBy
ZXR1cm4gaGVhZGVyICsgYm9keQoKICAgICAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgICAg
IHIiKD9tKV4oWyBcdF17Mn3ku4VJUHY26IqC54K5OlsgXHRdKlxuKSgoPzpbIFx0XXs0LH1bXlxu
XSpcbikqKSIsCiAgICAgICAgICAgIF9yZXdyaXRlX3Y2X3Byb3ZpZGVyLAogICAgICAgICAgICBj
b25maWcsCiAgICAgICAgICAgIGNvdW50PTEsCiAgICAgICAgKQoKICAgIGNvbmZpZyA9IHJlLnN1
YigKICAgICAgICByIig/bSleWyBcdF17Mn1uaWdodC1jbi1kaXJlY3Q6WyBcdF0qXG4oPzpbIFx0
XXs0LH1bXlxuXSpcbikqIiwKICAgICAgICAiIiwKICAgICAgICBjb25maWcsCiAgICApCiAgICBp
ZiBkaXJlY3RfcnVsZXNfdXJsOgogICAgICAgIG5pZ2h0X3Byb3ZpZGVyX2Jsb2NrID0gKAogICAg
ICAgICAgICAiICBuaWdodC1jbi1kaXJlY3Q6XG4iCiAgICAgICAgICAgICIgICAgdHlwZTogaHR0
cFxuIgogICAgICAgICAgICAiICAgIGJlaGF2aW9yOiBjbGFzc2ljYWxcbiIKICAgICAgICAgICAg
IiAgICBmb3JtYXQ6IHlhbWxcbiIKICAgICAgICAgICAgZiIgICAgdXJsOiB7eWFtbF9xdW90ZShk
aXJlY3RfcnVsZXNfdXJsICsgJz9tb2RlPW5pZ2h0LWNuJyl9XG4iCiAgICAgICAgICAgICIgICAg
cGF0aDogLi9ydWxlc2V0L25pZ2h0LWNuLWRpcmVjdC55YW1sXG4iCiAgICAgICAgICAgICIgICAg
aW50ZXJ2YWw6IDYwXG4iCiAgICAgICAgKQogICAgICAgIGlmIHJlLnNlYXJjaChyIig/bSlecnVs
ZS1wcm92aWRlcnM6WyBcdF0qJCIsIGNvbmZpZyk6CiAgICAgICAgICAgIGRlZiBfYXBwZW5kX25p
Z2h0X3Byb3ZpZGVyKG1hdGNoOiByZS5NYXRjaCkgLT4gc3RyOgogICAgICAgICAgICAgICAgc2Vj
dGlvbiA9IG1hdGNoLmdyb3VwKDEpCiAgICAgICAgICAgICAgICBzdHJpcHBlZCA9IHNlY3Rpb24u
cnN0cmlwKCJcbiIpCiAgICAgICAgICAgICAgICB0cmFpbGluZ19uZXdsaW5lcyA9IHNlY3Rpb25b
bGVuKHN0cmlwcGVkKTpdIG9yICJcbiIKICAgICAgICAgICAgICAgIHJldHVybiBmIntzdHJpcHBl
ZH1cbntuaWdodF9wcm92aWRlcl9ibG9jay5yc3RyaXAoKX17dHJhaWxpbmdfbmV3bGluZXN9IgoK
ICAgICAgICAgICAgY29uZmlnLCBjb3VudCA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICByIig/
bXMpKF5ydWxlLXByb3ZpZGVyczpbIFx0XSpcbi4qPykoPz1eW0EtWmEtejAtOV8tXSs6WyBcdF0q
KD86XG58JCkpIiwKICAgICAgICAgICAgICAgIF9hcHBlbmRfbmlnaHRfcHJvdmlkZXIsCiAgICAg
ICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICAp
CiAgICAgICAgICAgIGlmIGNvdW50ID09IDA6CiAgICAgICAgICAgICAgICBjb25maWcgPSBjb25m
aWcucnN0cmlwKCJcbiIpICsgIlxuIiArIG5pZ2h0X3Byb3ZpZGVyX2Jsb2NrCiAgICAgICAgZWxz
ZToKICAgICAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgICAgIHIiKD9t
KV5wcm94aWVzOlsgXHRdKiQiLAogICAgICAgICAgICAgICAgZiJydWxlLXByb3ZpZGVyczpcbntu
aWdodF9wcm92aWRlcl9ibG9ja31wcm94aWVzOiIsCiAgICAgICAgICAgICAgICBjb25maWcsCiAg
ICAgICAgICAgICAgICBjb3VudD0xLAogICAgICAgICAgICApCgogICAgZGVmIF9lbnN1cmVfYXV0
b19zZWxlY3RfZWFnZXIobWF0Y2g6IHJlLk1hdGNoKSAtPiBzdHI6CiAgICAgICAgYmxvY2sgPSBt
YXRjaC5ncm91cCgwKQogICAgICAgIGlmIHJlLnNlYXJjaChyIig/bSleWyBcdF17NH1sYXp5Olsg
XHRdKiIsIGJsb2NrKToKICAgICAgICAgICAgcmV0dXJuIGJsb2NrCiAgICAgICAgaWYgcmUuc2Vh
cmNoKHIiKD9tKV5bIFx0XXs0fXVzZTpbIFx0XSoiLCBibG9jayk6CiAgICAgICAgICAgIHJldHVy
biByZS5zdWIoCiAgICAgICAgICAgICAgICByIig/bSleKFsgXHRdezR9dXNlOlsgXHRdKikiLAog
ICAgICAgICAgICAgICAgciIgICAgbGF6eTogZmFsc2VcblwxIiwKICAgICAgICAgICAgICAgIGJs
b2NrLAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQogICAgICAgIHJldHVy
biBibG9jawoKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBcdF17Mn0tWyBc
dF0qbmFtZTpbIFx0XSpbJ1wiXT/imbvvuI8g6Ieq5Yqo6YCJ5oupWydcIl0/WyBcdF0qXG4oPzpb
IFx0XXs0LH1bXlxuXSpcbikqIiwKICAgICAgICBfZW5zdXJlX2F1dG9fc2VsZWN0X2VhZ2VyLAog
ICAgICAgIGNvbmZpZywKICAgICAgICBjb3VudD0xLAogICAgKQoKICAgIGlmIG5vdCByZS5zZWFy
Y2gociIoP20pXlxzKi1ccypuYW1lOlxzKlsnXCJdP/CfkqwgUVEv5b6u5L+h5YiG5rWBWydcIl0/
XHMqJCIsIGNvbmZpZyk6CiAgICAgICAgcXFfZ3JvdXAgPSAoCiAgICAgICAgICAgICIgIC0gbmFt
ZTog8J+SrCBRUS/lvq7kv6HliIbmtYFcbiIKICAgICAgICAgICAgIiAgICB0eXBlOiBzZWxlY3Rc
biIKICAgICAgICAgICAgIiAgICBwcm94aWVzOiBbJ/CfhpMg5YWN5rWB6IqC54K5JywgRElSRUNU
XVxuIgogICAgICAgICkKICAgICAgICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAgICBy
Iig/bSlecHJveHktZ3JvdXBzOlsgXHRdKiQiLAogICAgICAgICAgICBmInByb3h5LWdyb3Vwczpc
bntxcV9ncm91cC5yc3RyaXAoKX0iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgIGNv
dW50PTEsCiAgICAgICAgKQoKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBc
dF0qLVsgXHRdKlJVTEUtU0VULG5pZ2h0LWNuLWRpcmVjdCxESVJFQ1RbIFx0XSpcbj8iLAogICAg
ICAgICIiLAogICAgICAgIGNvbmZpZywKICAgICkKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAg
ICByIig/bSleWyBcdF0qLVsgXHRdKlBST0NFU1MtTkFNRSxRUVwuZXhlLPCfkqwgUVEv5b6u5L+h
5YiG5rWBWyBcdF0qXG4/IiwKICAgICAgICAiIiwKICAgICAgICBjb25maWcsCiAgICApCiAgICBj
b25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRdKi1bIFx0XSpQUk9DRVNTLU5BTUUs
V2VpeGluXC5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYFbIFx0XSpcbj8iLAogICAgICAgICIiLAog
ICAgICAgIGNvbmZpZywKICAgICkKICAgIHRhaWxfcnVsZXM6IGxpc3Rbc3RyXSA9IFtdCiAgICBp
ZiBkaXJlY3RfcnVsZXNfdXJsIG9yICJuaWdodC1jbi1kaXJlY3Q6IiBpbiBjb25maWc6CiAgICAg
ICAgdGFpbF9ydWxlcy5hcHBlbmQoIiAgLSBSVUxFLVNFVCxuaWdodC1jbi1kaXJlY3QsRElSRUNU
IikKICAgIHRhaWxfcnVsZXMuYXBwZW5kKCIgIC0gUFJPQ0VTUy1OQU1FLFFRLmV4ZSzwn5KsIFFR
L+W+ruS/oeWIhua1gSIpCiAgICB0YWlsX3J1bGVzLmFwcGVuZCgiICAtIFBST0NFU1MtTkFNRSxX
ZWl4aW4uZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIikKICAgIHRhaWxfYmxvY2sgPSAiXG4iLmpv
aW4odGFpbF9ydWxlcykKICAgIGlmIHJlLnNlYXJjaChyIig/bSleWyBcdF0qLVsgXHRdKk1BVENI
LCIsIGNvbmZpZyk6CiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigKICAgICAgICAgICAgciIo
P20pXihbIFx0XSotWyBcdF0qTUFUQ0gsKSIsCiAgICAgICAgICAgIGxhbWJkYSBtOiBmInt0YWls
X2Jsb2NrfVxue20uZ3JvdXAoMSl9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBj
b3VudD0xLAogICAgICAgICkKICAgIGVsc2U6CiAgICAgICAgY29uZmlnLCBfID0gcmUuc3VibigK
ICAgICAgICAgICAgciIoP20pXnJ1bGVzOlsgXHRdKiQiLAogICAgICAgICAgICBmInJ1bGVzOlxu
e3RhaWxfYmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICBjb3VudD0xLAog
ICAgICAgICkKICAgIHJldHVybiBjb25maWcKCgpkZWYgYXBwbHlfbm9ybWFsX21vZGUoY29uZmln
OiBzdHIpIC0+IHN0cjoKICAgICIiIlJlbmRlciBkeW5hbWljIG5vcm1hbCBzcGxpdC1yb3V0aW5n
IGNvbmZpZyB3aXRoIHNpbXBsaWZpZWQgNC1ncm91cCBsYXlvdXQuIiIiCiAgICAjIFJlbW92ZSB1
bnVzZWQgSVB2Ni1vbmx5IHByb3h5IHByb3ZpZGVyIGFuZCBjYW1wdXMgbmlnaHQtY24tZGlyZWN0
IHByb3ZpZGVyIGluIG5vcm1hbCBtb2RlLgogICAgY29uZmlnID0gcmUuc3ViKAogICAgICAgIHIi
KD9tKV5bIFx0XXsyfeS7hUlQdjboioLngrk6WyBcdF0qXG4oPzooPzpbIFx0XXs0LH0uKnxbIFx0
XSopXG4pKiIsCiAgICAgICAgIiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgY29uZmlnID0g
cmUuc3ViKAogICAgICAgIHIiKD9tKV5bIFx0XXsyfW5pZ2h0LWNuLWRpcmVjdDpbIFx0XSpcbig/
OlsgXHRdezQsfVteXG5dKlxuKSoiLAogICAgICAgICIiLAogICAgICAgIGNvbmZpZywKICAgICkK
ICAgIG5vcm1hbF9ncm91cHMgPSAoCiAgICAgICAgInByb3h5LWdyb3VwczpcbiIKICAgICAgICAi
ICAtIG5hbWU6IPCfmoAg6IqC54K56YCJ5oupXG4iCiAgICAgICAgIiAgICB0eXBlOiBzZWxlY3Rc
biIKICAgICAgICAiICAgIHByb3hpZXM6IFsn4pm777iPIOiHquWKqOmAieaLqScsIERJUkVDVF1c
biIKICAgICAgICAiICAgIHVzZTogWyfmiYDmnInoioLngrknXVxuIgogICAgICAgICJcbiIKICAg
ICAgICAiICAtIG5hbWU6IOKZu++4jyDoh6rliqjpgInmi6lcbiIKICAgICAgICAiICAgIHR5cGU6
IHVybC10ZXN0XG4iCiAgICAgICAgIiAgICB1cmw6IGh0dHA6Ly93d3cuZ3N0YXRpYy5jb20vZ2Vu
ZXJhdGVfMjA0XG4iCiAgICAgICAgIiAgICBpbnRlcnZhbDogMzAwXG4iCiAgICAgICAgIiAgICB0
b2xlcmFuY2U6IDUwXG4iCiAgICAgICAgIiAgICBsYXp5OiBmYWxzZVxuIgogICAgICAgICIgICAg
dXNlOiBbJ+aJgOacieiKgueCuSddXG4iCiAgICAgICAgIlxuIgogICAgICAgICIgIC0gbmFtZTog
8J+bkSDlhajnkIPmi6bmiKpcbiIKICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAg
ICIgICAgcHJveGllczogW1JFSkVDVCwgRElSRUNUXVxuIgogICAgICAgICJcbiIKICAgICkKICAg
IGNvbmZpZywgcmVwbGFjZWRfZ3JvdXBzID0gcmUuc3VibigKICAgICAgICByIig/bXMpXnByb3h5
LWdyb3VwczpbIFx0XSpcbi4qPyg/PV5bQS1aYS16MC05Xy1dKzpbIFx0XSooPzpcbnwkKSkiLAog
ICAgICAgIG5vcm1hbF9ncm91cHMsCiAgICAgICAgY29uZmlnLAogICAgICAgIGNvdW50PTEsCiAg
ICApCiAgICBpZiByZXBsYWNlZF9ncm91cHMgPT0gMDoKICAgICAgICBjb25maWcsIF8gPSByZS5z
dWJuKAogICAgICAgICAgICByIig/bXMpXnByb3h5LWdyb3VwczpbIFx0XSooPzpcbi4qKT8kIiwK
ICAgICAgICAgICAgbm9ybWFsX2dyb3VwcywKICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAg
ICBjb3VudD0xLAogICAgICAgICkKICAgIG5vcm1hbF9ydWxlczogbGlzdFtzdHJdID0gW10KICAg
IGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1kaXJlY3Qtd2hpdGVsaXN0OlxzKiQiLCBjb25maWcp
OgogICAgICAgIG5vcm1hbF9ydWxlcy5hcHBlbmQoIiAgLSBSVUxFLVNFVCxkaXJlY3Qtd2hpdGVs
aXN0LERJUkVDVCIpCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzezJ9cmVqZWN0OlxzKiQiLCBj
b25maWcpOgogICAgICAgIG5vcm1hbF9ydWxlcy5hcHBlbmQoIiAgLSBSVUxFLVNFVCxyZWplY3Qs
8J+bkSDlhajnkIPmi6bmiKoiKQogICAgbm9ybWFsX3J1bGVzLmV4dGVuZChbCiAgICAgICAgIiAg
LSBJUC1DSURSLDE3Mi4xNi4wLjAvMTIsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0g
SVAtQ0lEUiwxMDAuNjQuMC4wLzEwLERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQ
LUNJRFIsMTkyLjE2OC4wLjAvMTYsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAt
Q0lEUiwxMC4wLjAuMC84LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIs
MTI3LjAuMC4wLzgsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwxNjku
MjU0LjAuMC8xNixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDIyNC4w
LjAuMC80LERJUkVDVCxuby1yZXNvbHZlIiwKICAgICAgICAiICAtIEdFT1NJVEUsY24sRElSRUNU
IiwKICAgICAgICAiICAtIEdFT0lQLENOLERJUkVDVCIsCiAgICAgICAgIiAgLSBNQVRDSCzwn5qA
IOiKgueCuemAieaLqSIsCiAgICBdKQogICAgcnVsZXNfYmxvY2sgPSAicnVsZXM6XG4iICsgIlxu
Ii5qb2luKG5vcm1hbF9ydWxlcykgKyAiXG4iCiAgICBjb25maWcsIF8gPSByZS5zdWJuKHIiKD9t
cylecnVsZXM6WyBcdF0qKD86XG4uKik/JCIsIHJ1bGVzX2Jsb2NrLCBjb25maWcsIGNvdW50PTEp
CiAgICByZXR1cm4gY29uZmlnCgoKZGVmIGlubGluZV9kaXJlY3RfcnVsZXMoY29uZmlnOiBzdHIs
IGRvbWFpbnM6IGxpc3Rbc3RyXSkgLT4gc3RyOgogICAgIiIiU3RyaXAgYW55IGxlZ2FjeSBjdXN0
b20tZGlyZWN0IHByb3ZpZGVyL3J1bGUgYW5kIGlubGluZSBET01BSU4tU1VGRklYIGRpcmVjdCBy
dWxlcy4iIiIKICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSleWyBcdF17Mn1jdXN0
b20tZGlyZWN0OlsgXHRdKlxuKD86WyBcdF17NCx9LipcbikqIiwKICAgICAgICAiIiwKICAgICAg
ICBjb25maWcsCiAgICApCiAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgciIoP20pXlsgXHRd
Ki1bIFx0XSpSVUxFLVNFVCxjdXN0b20tZGlyZWN0LERJUkVDVFsgXHRdKlxuPyIsCiAgICAgICAg
IiIsCiAgICAgICAgY29uZmlnLAogICAgKQogICAgdG9faW5zZXJ0ID0gWwogICAgICAgIGYiICAt
IERPTUFJTi1TVUZGSVgse2RvbX0sRElSRUNUIgogICAgICAgIGZvciBkb20gaW4gZG9tYWlucwog
ICAgICAgIGlmIGYiRE9NQUlOLVNVRkZJWCx7ZG9tfSxESVJFQ1QiIG5vdCBpbiBjb25maWcKICAg
IF0KICAgIGlmIG5vdCB0b19pbnNlcnQ6CiAgICAgICAgcmV0dXJuIGNvbmZpZwogICAgYmxvY2sg
PSAiXG4iLmpvaW4odG9faW5zZXJ0KQogICAgaWYgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqUlVM
RS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1RccyokIiwgY29uZmlnKToKICAgICAgICBjb25m
aWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMqLVxzKlJVTEUtU0VULGRpcmVjdC13
aGl0ZWxpc3QsRElSRUNUWyBcdF0qKSQiLAogICAgICAgICAgICBsYW1iZGEgbWF0Y2g6IGYie21h
dGNoLmdyb3VwKDEpfVxue2Jsb2NrfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAg
Y291bnQ9MSwKICAgICAgICApCiAgICBlbHNlOgogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4o
CiAgICAgICAgICAgIHIiKD9tKV5ydWxlczpbIFx0XSokIiwKICAgICAgICAgICAgbGFtYmRhIF9t
YXRjaDogZiJydWxlczpcbntibG9ja30iLAogICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAg
IGNvdW50PTEsCiAgICAgICAgKQogICAgcmV0dXJuIGNvbmZpZwoKCmRlZiByZW5kZXJfc3Vic2Ny
aXB0aW9ucyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IE5vbmU6CiAgICB0ZW1wbGF0ZV9w
YXRoID0gU1VCU0NSSUJFX0RJUiAvICJjbGFzaC1jYW1wdXMtZnJlZSIKICAgIGlmIG5vdCB0ZW1w
bGF0ZV9wYXRoLmV4aXN0cygpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+5Yiw
IGNsYXNoLWNhbXB1cy1mcmVlIOaooeadv++8jOivt+WFiOWQr+eUqOiuoumYheOAgiIpCiAgICBl
bnN1cmVfdHVpY19wb3J0cyhjb25uKQogICAgdGVtcGxhdGUgPSB0ZW1wbGF0ZV9wYXRoLnJlYWRf
dGV4dChlbmNvZGluZz0idXRmLTgiKQogICAgYmFzZV91cmwgPSBzdWJzY3JpcHRpb25fYmFzZV91
cmwoKQogICAgZXZlcnlvbmUgPSBhbGxfdXNlcnMoY29ubikKICAgIG1vbnRobHlfcXVvdGEgPSBz
ZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgZGlyZWN0X3J1bGVzX2NmZyA9IGxvYWRfZGly
ZWN0X3J1bGVzX2NvbmZpZyhjb25uKQogICAgVVNFUlNfRElSLm1rZGlyKHBhcmVudHM9VHJ1ZSwg
ZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9kKFVTRVJTX0RJUiwgMG83MDApCiAgICB2YWxpZF90
b2tlbnMgPSB7cm93WyJ0b2tlbiJdIGZvciByb3cgaW4gZXZlcnlvbmV9CgogICAgZm9yIGVudHJ5
IGluIFVTRVJTX0RJUi5pdGVyZGlyKCk6CiAgICAgICAgaWYgZW50cnkuaXNfZGlyKCkgYW5kIFRP
S0VOX1JFLmZ1bGxtYXRjaChlbnRyeS5uYW1lKSBhbmQgZW50cnkubmFtZSBub3QgaW4gdmFsaWRf
dG9rZW5zOgogICAgICAgICAgICBzaHV0aWwucm10cmVlKGVudHJ5KQoKICAgIGZvciByb3cgaW4g
ZXZlcnlvbmU6CiAgICAgICAgdXNlcl9kaXIgPSBVU0VSU19ESVIgLyByb3dbInRva2VuIl0KICAg
ICAgICB1c2VyX2Rpci5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAgICAg
b3MuY2htb2QodXNlcl9kaXIsIDBvNzAwKQogICAgICAgIHByb3ZpZGVyX3VybCA9IGYie2Jhc2Vf
dXJsfS91c2VyL3tyb3dbJ3Rva2VuJ119L3Byb3hpZXMiCiAgICAgICAgZGlyZWN0X3J1bGVzX3Vy
bCA9IGYie2Jhc2VfdXJsfS91c2VyL3tyb3dbJ3Rva2VuJ119L2RpcmVjdC1ydWxlcyIKICAgICAg
ICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMqdXJsOlxzKilcUysvcHJv
eGllcyg/Olw/cG9vbD1hdXRvKT9ccyokIiwKICAgICAgICAgICAgbGFtYmRhIG1hdGNoOiBmIntt
YXRjaC5ncm91cCgxKX17cHJvdmlkZXJfdXJsfSIsCiAgICAgICAgICAgIHRlbXBsYXRlLAogICAg
ICAgICkKICAgICAgICBjb25maWcgPSByZS5zdWIociIoP20pXihccyppbnRlcnZhbDopXHMqMzYw
MFxzKiQiLCByIlwxIDMwMCIsIGNvbmZpZykKICAgICAgICBzdWJfbW9kZSA9IHJvd1sic3ViX21v
ZGUiXSBpZiAic3ViX21vZGUiIGluIHJvdy5rZXlzKCkgZWxzZSAiY2FtcHVzIgogICAgICAgIGlm
IHN1Yl9tb2RlID09ICJub3JtYWwiOgogICAgICAgICAgICBjb25maWcgPSBhcHBseV9ub3JtYWxf
bW9kZShjb25maWcpCiAgICAgICAgZWxzZToKICAgICAgICAgICAgY29uZmlnID0gYXBwbHlfY2Ft
cHVzX21vZGUoCiAgICAgICAgICAgICAgICBjb25maWcsCiAgICAgICAgICAgICAgICBwcm92aWRl
cl91cmw9cHJvdmlkZXJfdXJsLAogICAgICAgICAgICAgICAgZGlyZWN0X3J1bGVzX3VybD1kaXJl
Y3RfcnVsZXNfdXJsLAogICAgICAgICAgICApCiAgICAgICAgZGlyZWN0X2RvbWFpbnMgPSB1c2Vy
X2VmZmVjdGl2ZV9kaXJlY3RfZG9tYWlucyhjb25uLCByb3csIGRpcmVjdF9ydWxlc19jZmcpCiAg
ICAgICAgY29uZmlnID0gaW5saW5lX2RpcmVjdF9ydWxlcyhjb25maWcsIGRpcmVjdF9kb21haW5z
KQogICAgICAgIGNvbmZpZyA9IGFkZF91c2FnZV9wcm94eV9ncm91cChjb25maWcsIHJvdywgZXZl
cnlvbmUsIG1vbnRobHlfcXVvdGEpCiAgICAgICAgcHJveGllcyA9ICJwcm94aWVzOlxuIiArICJc
biIuam9pbih1c2VyX3Byb3h5X2xpbmVzKHJvdywgZXZlcnlvbmUpKSArICJcbiIKICAgICAgICBh
dG9taWNfd3JpdGUodXNlcl9kaXIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBjb25maWcpCiAgICAg
ICAgYXRvbWljX3dyaXRlKHVzZXJfZGlyIC8gInByb3hpZXMiLCBwcm94aWVzKQoKCmRlZiByZW5k
ZXJfaW5ib3VuZHMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgXywgYmFz
ZSA9IGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIHR1aWNfYmFzZV9yZXN1bHQgPSBmaW5kX2Jh
c2VfdHVpY19jb25maWcoKQogICAgdHVpY19iYXNlID0gdHVpY19iYXNlX3Jlc3VsdFsxXSBpZiB0
dWljX2Jhc2VfcmVzdWx0IGlzIG5vdCBOb25lIGVsc2UgTm9uZQogICAgZXhwZWN0ZWQ6IHNldFtQ
YXRoXSA9IHNldCgpCiAgICBjdXN0b21fb3V0Ym91bmRzOiBsaXN0W2RpY3Rbc3RyLCBvYmplY3Rd
XSA9IFtdCiAgICBjdXN0b21fcm91dGVfcnVsZXM6IGxpc3RbZGljdFtzdHIsIG9iamVjdF1dID0g
W10KICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGh5Ml90YWcgPSBm
InNiLXVzZXIte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgaW5ib3VuZCA9
IGNvcHkuZGVlcGNvcHkoYmFzZSkKICAgICAgICBpbmJvdW5kWyJ0YWciXSA9IGh5Ml90YWcKICAg
ICAgICAjIFRoZSBiYXNlIGluYm91bmQgaXMga2VwdCBvbiBsb29wYmFjayBhcyBhbiBpbnRlcm5h
bCB0ZW1wbGF0ZSBpbgogICAgICAgICMgc3RyaWN0IG1vZGUuICBNYW5hZ2VkIHVzZXJzIG11c3Qg
ZXhwbGljaXRseSBsaXN0ZW4gb24gdGhlIHB1YmxpYwogICAgICAgICMgZHVhbC1zdGFjayBhZGRy
ZXNzOyBvbWl0dGluZyBgbGlzdGVuYCBtYWtlcyBzaW5nLWJveCB1c2UgbG9vcGJhY2suCiAgICAg
ICAgaW5ib3VuZFsibGlzdGVuIl0gPSAiOjoiCiAgICAgICAgaW5ib3VuZFsibGlzdGVuX3BvcnQi
XSA9IHJvd1sicG9ydCJdCiAgICAgICAgaW5ib3VuZFsidXNlcnMiXSA9IFt7Im5hbWUiOiByb3db
InVzZXJuYW1lIl0sICJwYXNzd29yZCI6IHJvd1sicGFzc3dvcmQiXX1dCiAgICAgICAgaW5ib3Vu
ZC5wb3AoInJlYWxtIiwgTm9uZSkKICAgICAgICAjIEh5c3RlcmlhMiBzZXJ2ZXIgYmFuZHdpZHRo
IGRpcmVjdGlvbjoKICAgICAgICAjIHNlcnZlciB1cF9tYnBzIGNhcHMgY2xpZW50IGRvd25sb2Fk
OyBzZXJ2ZXIgZG93bl9tYnBzIGNhcHMgY2xpZW50IHVwbG9hZC4KICAgICAgICAjIEFkbWluIGFs
d2F5cyBlbmpveXMgdW5saW1pdGVkIHNwZWVkIGFuZCB1bnJlc3RyaWN0ZWQgSVBzLgogICAgICAg
IHVzZXJfZG93biA9IDAgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKGludChyb3dbImRvd25fbWJw
cyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMCkKICAgICAgICB1c2VyX3Vw
ID0gMCBpZiByb3dbImlzX2FkbWluIl0gZWxzZSAoaW50KHJvd1sidXBfbWJwcyJdKSBpZiAidXBf
bWJwcyIgaW4gcm93LmtleXMoKSBlbHNlIDApCiAgICAgICAgaWYgdXNlcl9kb3duID4gMCBvciB1
c2VyX3VwID4gMDoKICAgICAgICAgICAgaW5ib3VuZFsiaWdub3JlX2NsaWVudF9iYW5kd2lkdGgi
XSA9IEZhbHNlCiAgICAgICAgICAgIGlmIHVzZXJfZG93biA+IDA6CiAgICAgICAgICAgICAgICBp
bmJvdW5kWyJ1cF9tYnBzIl0gPSB1c2VyX2Rvd24KICAgICAgICAgICAgZWxzZToKICAgICAgICAg
ICAgICAgIGluYm91bmQucG9wKCJ1cF9tYnBzIiwgTm9uZSkKICAgICAgICAgICAgaWYgdXNlcl91
cCA+IDA6CiAgICAgICAgICAgICAgICBpbmJvdW5kWyJkb3duX21icHMiXSA9IHVzZXJfdXAKICAg
ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGluYm91bmQucG9wKCJkb3duX21icHMiLCBO
b25lKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIGluYm91bmQucG9wKCJ1cF9tYnBzIiwgTm9u
ZSkKICAgICAgICAgICAgaW5ib3VuZC5wb3AoImRvd25fbWJwcyIsIE5vbmUpCiAgICAgICAgdGFy
Z2V0ID0gQ09ORl9ESVIgLyBmIjMwX3NidXNlcl97cm93WydpZCddfV9oeXN0ZXJpYTJfaW5ib3Vu
ZHMuanNvbiIKICAgICAgICBleHBlY3RlZC5hZGQodGFyZ2V0KQogICAgICAgIGF0b21pY193cml0
ZSh0YXJnZXQsIGpzb24uZHVtcHMoeyJpbmJvdW5kcyI6IFtpbmJvdW5kXX0sIGVuc3VyZV9hc2Np
aT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIikKICAgICAgICBpbmJvdW5kX3RhZ3MgPSBbaHkyX3Rh
Z10KICAgICAgICBpZiB0dWljX2Jhc2UgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHR1aWNfdGFn
ID0gZiJzYi11c2VyLXR1aWMte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAg
ICAgIHR1aWNfaW5ib3VuZCA9IGNvcHkuZGVlcGNvcHkodHVpY19iYXNlKQogICAgICAgICAgICB0
dWljX2luYm91bmRbInRhZyJdID0gdHVpY190YWcKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJs
aXN0ZW4iXSA9ICI6OiIKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJsaXN0ZW5fcG9ydCJdID0g
cm93WyJ0dWljX3BvcnQiXQogICAgICAgICAgICB0dWljX2luYm91bmRbInVzZXJzIl0gPSBbewog
ICAgICAgICAgICAgICAgIm5hbWUiOiByb3dbInVzZXJuYW1lIl0sCiAgICAgICAgICAgICAgICAi
dXVpZCI6IHR1aWNfdXVpZChyb3cpLAogICAgICAgICAgICAgICAgInBhc3N3b3JkIjogcm93WyJw
YXNzd29yZCJdLAogICAgICAgICAgICB9XQogICAgICAgICAgICB0dWljX3RhcmdldCA9IENPTkZf
RElSIC8gZiIzMV9zYnVzZXJfe3Jvd1snaWQnXX1fdHVpY19pbmJvdW5kcy5qc29uIgogICAgICAg
ICAgICBleHBlY3RlZC5hZGQodHVpY190YXJnZXQpCiAgICAgICAgICAgIGF0b21pY193cml0ZSgK
ICAgICAgICAgICAgICAgIHR1aWNfdGFyZ2V0LAogICAgICAgICAgICAgICAganNvbi5kdW1wcyh7
ImluYm91bmRzIjogW3R1aWNfaW5ib3VuZF19LCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0y
KSArICJcbiIsCiAgICAgICAgICAgICkKICAgICAgICAgICAgaW5ib3VuZF90YWdzLmFwcGVuZCh0
dWljX3RhZykKICAgICAgICBhc3NpZ25lZF9pcHMgPSAoCiAgICAgICAgICAgIFtdCiAgICAgICAg
ICAgIGlmIHJvd1siaXNfYWRtaW4iXQogICAgICAgICAgICBlbHNlIHBhcnNlX3VzZXJfYXNzaWdu
ZWRfaXBzKAogICAgICAgICAgICAgICAgcm93WyJhc3NpZ25lZF9pcHMiXSBpZiAiYXNzaWduZWRf
aXBzIiBpbiByb3cua2V5cygpIGVsc2UgIltdIgogICAgICAgICAgICApCiAgICAgICAgKQogICAg
ICAgIGlmIGFzc2lnbmVkX2lwczoKICAgICAgICAgICAgdjRfYmluZCA9IG5leHQoKGlwIGZvciBp
cCBpbiBhc3NpZ25lZF9pcHMgaWYgaXBhZGRyZXNzLmlwX2FkZHJlc3MoaXApLnZlcnNpb24gPT0g
NCksIE5vbmUpCiAgICAgICAgICAgIHY2X2JpbmQgPSBuZXh0KChpcCBmb3IgaXAgaW4gYXNzaWdu
ZWRfaXBzIGlmIGlwYWRkcmVzcy5pcF9hZGRyZXNzKGlwKS52ZXJzaW9uID09IDYpLCBOb25lKQog
ICAgICAgICAgICBpZiB2NF9iaW5kIG9yIHY2X2JpbmQ6CiAgICAgICAgICAgICAgICBvdXRfdGFn
ID0gZiJzYi1vdXQte3Jvd1snaWQnXX0te3Jvd1sndXNlcm5hbWUnXX0iCiAgICAgICAgICAgICAg
ICBvdXRfb2JqOiBkaWN0W3N0ciwgb2JqZWN0XSA9IHsidHlwZSI6ICJkaXJlY3QiLCAidGFnIjog
b3V0X3RhZ30KICAgICAgICAgICAgICAgIGlmIHY0X2JpbmQ6CiAgICAgICAgICAgICAgICAgICAg
b3V0X29ialsiaW5ldDRfYmluZF9hZGRyZXNzIl0gPSB2NF9iaW5kCiAgICAgICAgICAgICAgICBp
ZiB2Nl9iaW5kOgogICAgICAgICAgICAgICAgICAgIG91dF9vYmpbImluZXQ2X2JpbmRfYWRkcmVz
cyJdID0gdjZfYmluZAogICAgICAgICAgICAgICAgY3VzdG9tX291dGJvdW5kcy5hcHBlbmQob3V0
X29iaikKICAgICAgICAgICAgICAgIGN1c3RvbV9yb3V0ZV9ydWxlcy5hcHBlbmQoeyJpbmJvdW5k
IjogaW5ib3VuZF90YWdzLCAib3V0Ym91bmQiOiBvdXRfdGFnfSkKICAgIG91dF9yb3V0ZXNfcGF0
aCA9IENPTkZfRElSIC8gT1VUQk9VTkRfUk9VVEVTX0NPTkZfTkFNRQogICAgaWYgY3VzdG9tX291
dGJvdW5kczoKICAgICAgICBleHBlY3RlZC5hZGQob3V0X3JvdXRlc19wYXRoKQogICAgICAgIGF0
b21pY193cml0ZSgKICAgICAgICAgICAgb3V0X3JvdXRlc19wYXRoLAogICAgICAgICAgICBqc29u
LmR1bXBzKAogICAgICAgICAgICAgICAgeyJvdXRib3VuZHMiOiBjdXN0b21fb3V0Ym91bmRzLCAi
cm91dGUiOiB7InJ1bGVzIjogY3VzdG9tX3JvdXRlX3J1bGVzfX0sCiAgICAgICAgICAgICAgICBl
bnN1cmVfYXNjaWk9RmFsc2UsCiAgICAgICAgICAgICAgICBpbmRlbnQ9MiwKICAgICAgICAgICAg
KQogICAgICAgICAgICArICJcbiIsCiAgICAgICAgKQogICAgZWxzZToKICAgICAgICBvdXRfcm91
dGVzX3BhdGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKICAgIGZvciBwYXR0ZXJuIGluIE1BTkFH
RURfQ09ORl9HTE9CUzoKICAgICAgICBmb3IgcGF0aCBpbiBDT05GX0RJUi5nbG9iKHBhdHRlcm4p
OgogICAgICAgICAgICBpZiBwYXRoIG5vdCBpbiBleHBlY3RlZDoKICAgICAgICAgICAgICAgIHBh
dGgudW5saW5rKG1pc3Npbmdfb2s9VHJ1ZSkKCgpkZWYgbG9ja19iYXNlX2luYm91bmQocHJvdG9j
b2w6IHN0cikgLT4gTm9uZToKICAgICIiIk1ha2UgYW4gb3JpZ2luYWwgcHJvdG9jb2wgaW5ib3Vu
ZCBhbiBpbnRlcm5hbC1vbmx5IHRlbXBsYXRlLgoKICAgIFRoaXMgaW52YWxpZGF0ZXMgY2FjaGVk
IGxlZ2FjeSBwdWJsaWMgbm9kZXM6IHVzZXItc3BlY2lmaWMgaW5ib3VuZHMgYXJlCiAgICB0aGUg
b25seSBtYW5hZ2VkIHByb3RvY29sIGVuZHBvaW50cyByZWFjaGFibGUgZnJvbSB0aGUgSW50ZXJu
ZXQuCiAgICAiIiIKICAgIGlmIHByb3RvY29sID09ICJoeXN0ZXJpYTIiOgogICAgICAgIHBhdGgs
IGluYm91bmQgPSBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpCiAgICBlbHNlOgogICAgICAgIHJlc3Vs
dCA9IGZpbmRfYmFzZV90dWljX2NvbmZpZygpCiAgICAgICAgaWYgcmVzdWx0IGlzIE5vbmU6CiAg
ICAgICAgICAgIHJldHVybgogICAgICAgIHBhdGgsIGluYm91bmQgPSByZXN1bHQKICAgIGlmIGlu
Ym91bmQuZ2V0KCJsaXN0ZW4iKSA9PSAiMTI3LjAuMC4xIjoKICAgICAgICByZXR1cm4KICAgIGRh
dGEgPSBqc29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpKQogICAgZm9y
IGNhbmRpZGF0ZSBpbiBkYXRhLmdldCgiaW5ib3VuZHMiLCBbXSk6CiAgICAgICAgaWYgY2FuZGlk
YXRlLmdldCgidHlwZSIpID09IHByb3RvY29sIGFuZCBjYW5kaWRhdGUuZ2V0KCJ0YWciKSA9PSBp
bmJvdW5kLmdldCgidGFnIik6CiAgICAgICAgICAgIGNhbmRpZGF0ZVsibGlzdGVuIl0gPSAiMTI3
LjAuMC4xIgogICAgICAgICAgICBhdG9taWNfd3JpdGUocGF0aCwganNvbi5kdW1wcyhkYXRhLCBl
bnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIpCiAgICAgICAgICAgIHJldHVybgog
ICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5rOV6ZSB5a6a5Z+656GAIHtwcm90b2NvbH0g5YWl
56uZ77yae3BhdGh9IikKCgpkZWYgbG9ja19iYXNlX2h5Ml9pbmJvdW5kKCkgLT4gTm9uZToKICAg
IGxvY2tfYmFzZV9pbmJvdW5kKCJoeXN0ZXJpYTIiKQoKCmRlZiBsb2NrX2Jhc2VfdHVpY19pbmJv
dW5kKCkgLT4gTm9uZToKICAgIGxvY2tfYmFzZV9pbmJvdW5kKCJ0dWljIikKCgpkZWYgaXNfcG9y
dF9hdmFpbGFibGUocG9ydDogaW50KSAtPiBib29sOgogICAgd2l0aCBzb2NrZXQuc29ja2V0KHNv
Y2tldC5BRl9JTkVUNiwgc29ja2V0LlNPQ0tfREdSQU0pIGFzIHNvY2s6CiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICBzb2NrLnNldHNvY2tvcHQoc29ja2V0LklQUFJPVE9fSVBWNiwgc29ja2V0LklQ
VjZfVjZPTkxZLCAwKQogICAgICAgICAgICBzb2NrLmJpbmQoKCI6OiIsIHBvcnQpKQogICAgICAg
ICAgICByZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICByZXR1
cm4gRmFsc2UKCgpkZWYgYWxsb2NhdGVfcG9ydChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+
IGludDoKICAgIHVzZWQgPSB7CiAgICAgICAgdmFsdWUKICAgICAgICBmb3Igcm93IGluIGNvbm4u
ZXhlY3V0ZSgiU0VMRUNUIHBvcnQsdHVpY19wb3J0IEZST00gdXNlcnMiKQogICAgICAgIGZvciB2
YWx1ZSBpbiByb3cKICAgICAgICBpZiB2YWx1ZQogICAgfQogICAgZm9yIHBvcnQgaW4gcmFuZ2Uo
UE9SVF9NSU4sIFBPUlRfTUFYICsgMSk6CiAgICAgICAgaWYgcG9ydCBub3QgaW4gdXNlZCBhbmQg
aXNfcG9ydF9hdmFpbGFibGUocG9ydCk6CiAgICAgICAgICAgIHJldHVybiBwb3J0CiAgICByYWlz
ZSBNYW5hZ2VyRXJyb3IoZiJ7UE9SVF9NSU59LXtQT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v
55SoIFVEUCDnq6/lj6PjgIIiKQoKCmRlZiBhbGxvY2F0ZV90dWljX3BvcnQoY29ubjogc3FsaXRl
My5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICB1c2VkID0gewogICAgICAgIHZhbHVlCiAgICAgICAg
Zm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBwb3J0LHR1aWNfcG9ydCBGUk9NIHVzZXJz
IikKICAgICAgICBmb3IgdmFsdWUgaW4gcm93CiAgICAgICAgaWYgdmFsdWUKICAgIH0KICAgIGZv
ciBwb3J0IGluIHJhbmdlKFRVSUNfUE9SVF9NSU4sIFRVSUNfUE9SVF9NQVggKyAxKToKICAgICAg
ICBpZiBwb3J0IG5vdCBpbiB1c2VkIGFuZCBpc19wb3J0X2F2YWlsYWJsZShwb3J0KToKICAgICAg
ICAgICAgcmV0dXJuIHBvcnQKICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntUVUlDX1BPUlRfTUlO
fS17VFVJQ19QT1JUX01BWH0g6IyD5Zu05YaF5rKh5pyJ5Y+v55SoIFRVSUMgVURQIOerr+WPo+OA
giIpCgoKZGVmIGVuc3VyZV90dWljX3BvcnRzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4g
Ym9vbDoKICAgICIiIkFsbG9jYXRlIFRVSUMgcG9ydHMgbGF6aWx5IHNvIGV4aXN0aW5nIEh5c3Rl
cmlhMi1vbmx5IGRhdGFiYXNlcyBtaWdyYXRlIHNhZmVseS4iIiIKICAgIGlmIGZpbmRfYmFzZV90
dWljX2NvbmZpZygpIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBjaGFuZ2VkID0g
RmFsc2UKICAgIGZvciByb3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIFdI
RVJFIHR1aWNfcG9ydD0wIE9SREVSIEJZIGlkIikuZmV0Y2hhbGwoKToKICAgICAgICBjb25uLmV4
ZWN1dGUoCiAgICAgICAgICAgICJVUERBVEUgdXNlcnMgU0VUIHR1aWNfcG9ydD0/LHVwZGF0ZWRf
YXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgKGFsbG9jYXRlX3R1aWNfcG9ydChjb25uKSwg
bm93X2lzbygpLCByb3dbImlkIl0pLAogICAgICAgICkKICAgICAgICBjaGFuZ2VkID0gVHJ1ZQog
ICAgaWYgY2hhbmdlZDoKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gVHJ1ZQoKCmRl
ZiB1c2VyX3BvcnRzKHJvdzogc3FsaXRlMy5Sb3csICosIGluY2x1ZGVfc3RhbGVfdHVpYzogYm9v
bCA9IEZhbHNlKSAtPiBsaXN0W2ludF06CiAgICBwb3J0cyA9IFtyb3dbInBvcnQiXV0KICAgIGlm
IHJvd1sidHVpY19wb3J0Il0gYW5kIChpbmNsdWRlX3N0YWxlX3R1aWMgb3IgZmluZF9iYXNlX3R1
aWNfY29uZmlnKCkgaXMgbm90IE5vbmUpOgogICAgICAgIHBvcnRzLmFwcGVuZChyb3dbInR1aWNf
cG9ydCJdKQogICAgcmV0dXJuIHBvcnRzCgoKZGVmIGZpcmV3YWxsX2JhY2tlbmQoKSAtPiBzdHI6
CiAgICBpZiBjb21tYW5kX2V4aXN0cygidWZ3Iik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsidWZ3
IiwgInN0YXR1cyJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmIHJlLnNl
YXJjaChyIl5TdGF0dXM6XHMrYWN0aXZlIiwgcmVzdWx0LnN0ZG91dCwgcmUuTVVMVElMSU5FIHwg
cmUuSUdOT1JFQ0FTRSk6CiAgICAgICAgICAgIHJldHVybiAidWZ3IgogICAgaWYgY29tbWFuZF9l
eGlzdHMoImZpcmV3YWxsLWNtZCIpOgogICAgICAgIHJlc3VsdCA9IHJ1bihbImZpcmV3YWxsLWNt
ZCIsICItLXN0YXRlIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgaWYgcmVz
dWx0LnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgcmV0dXJuICJmaXJld2FsbGQiCiAgICBy
ZXR1cm4gImlwdGFibGVzIgoKCmRlZiBmaXJld2FsbF9vcGVuKHBvcnQ6IGludCkgLT4gTm9uZToK
ICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxfYmFj
a2VuZCgpCiAgICBpZiBiYWNrZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICJhbGxv
dyIsIGYie3BvcnR9L3VkcCIsICJjb21tZW50IiwgZiJTaW5nLWJveCBtdWx0aS11c2VyIHtwb3J0
fSJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9PSAiZmlyZXdhbGxkIjoKICAgICAg
ICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1YmxpYyIsIGYiLS1hZGQtcG9ydD17cG9y
dH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bihbImZpcmV3
YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsc2U6CiAgICAgICAgZm9y
IHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToKICAgICAgICAgICAgaWYgbm90IGNv
bW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAg
Y29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9ydH0iCiAgICAgICAgICAgIHJ1bGUg
PSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwgc3RyKHBvcnQpLCAiLW0iLCAiY29t
bWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAiQUNDRVBUIl0KICAgICAgICAgICAg
aWYgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6
CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItQSIsICpydWxlXSwgY2hlY2s9RmFsc2UpCgoK
ZGVmIGZpcmV3YWxsX2Nsb3NlKHBvcnQ6IGludCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAg
ICAgICAgcmV0dXJuCiAgICBiYWNrZW5kID0gZmlyZXdhbGxfYmFja2VuZCgpCiAgICBpZiBiYWNr
ZW5kID09ICJ1ZnciOgogICAgICAgIHJ1bihbInVmdyIsICItLWZvcmNlIiwgImRlbGV0ZSIsICJh
bGxvdyIsIGYie3BvcnR9L3VkcCJdLCBjaGVjaz1GYWxzZSkKICAgIGVsaWYgYmFja2VuZCA9PSAi
ZmlyZXdhbGxkIjoKICAgICAgICBydW4oWyJmaXJld2FsbC1jbWQiLCAiLS16b25lPXB1YmxpYyIs
IGYiLS1yZW1vdmUtcG9ydD17cG9ydH0vdWRwIiwgIi0tcGVybWFuZW50Il0sIGNoZWNrPUZhbHNl
KQogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXJlbG9hZCJdLCBjaGVjaz1GYWxzZSkK
ICAgIGVsc2U6CiAgICAgICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxlcyIsICJpcDZ0YWJsZXMiKToK
ICAgICAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICAgICAg
Y29udGludWUKICAgICAgICAgICAgY29tbWVudCA9IGYiU2luZy1ib3ggbXVsdGktdXNlciB7cG9y
dH0iCiAgICAgICAgICAgIHJ1bGUgPSBbIklOUFVUIiwgIi1wIiwgInVkcCIsICItLWRwb3J0Iiwg
c3RyKHBvcnQpLCAiLW0iLCAiY29tbWVudCIsICItLWNvbW1lbnQiLCBjb21tZW50LCAiLWoiLCAi
QUNDRVBUIl0KICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoNjQpOgogICAgICAgICAgICAgICAg
aWYgcnVuKFt0b29sLCAiLUMiLCAqcnVsZV0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6
CiAgICAgICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1E
IiwgKnJ1bGVdLCBjaGVjaz1GYWxzZSkKCgpkZWYgZW5zdXJlX2NoYWluKHRvb2w6IHN0ciwgY2hh
aW46IHN0ciwgaG9vazogc3RyKSAtPiBOb25lOgogICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRv
b2wpOgogICAgICAgIHJldHVybgogICAgaWYgcnVuKFt0b29sLCAiLW5MIiwgY2hhaW5dLCBjaGVj
az1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAgIHJ1bihbdG9vbCwgIi1OIiwgY2hhaW5d
KQogICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNl
KS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcnVuKFt0b29sLCAiLUkiLCBob29rLCAiMSIsICIt
aiIsIGNoYWluXSkKICAgIHJ1bihbdG9vbCwgIi1GIiwgY2hhaW5dKQoKCmRlZiBzeW5jX2NvdW50
ZXJfcnVsZXMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgdXNlcnMgPSBh
Y3RpdmVfdXNlcnMoY29ubikKICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAiaXA2dGFibGVz
Iik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAgICAgICBjb250
aW51ZQogICAgICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX0lOLCAiSU5QVVQiKQogICAg
ICAgIGVuc3VyZV9jaGFpbih0b29sLCBDT1VOVEVSX09VVCwgIk9VVFBVVCIpCiAgICAgICAgZm9y
IHJvdyBpbiB1c2VyczoKICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgog
ICAgICAgICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAiLUEiLCBDT1VO
VEVSX0lOLCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBzdHIocG9ydCksCiAgICAgICAgICAgICAg
ICAgICAgIi1tIiwgImNvbW1lbnQiLCAiLS1jb21tZW50IiwgZiJ7Q09VTlRFUl9QUkVGSVh9Onty
b3dbJ2lkJ119OnVwIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAgICAgICAgICBdKQogICAgICAg
ICAgICAgICAgcnVuKFsKICAgICAgICAgICAgICAgICAgICB0b29sLCAiLUEiLCBDT1VOVEVSX09V
VCwgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwgc3RyKHBvcnQpLAogICAgICAgICAgICAgICAgICAg
ICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGYie0NPVU5URVJfUFJFRklYfTp7cm93Wydp
ZCddfTpkb3duIiwgIi1qIiwgIlJFVFVSTiIsCiAgICAgICAgICAgICAgICBdKQogICAgY29ubi5l
eGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCwgbGFzdF9kb3du
bG9hZF9jb3VudGVyPTAgV0hFUkUgZW5hYmxlZD0xIikKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYg
cmVtb3ZlX2NvdW50ZXJfcnVsZXMoKSAtPiBOb25lOgogICAgZm9yIHRvb2wgaW4gKCJpcHRhYmxl
cyIsICJpcDZ0YWJsZXMiKToKICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAg
ICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZm9yIGhvb2ssIGNoYWluIGluICgoIklOUFVUIiwg
Q09VTlRFUl9JTiksICgiT1VUUFVUIiwgQ09VTlRFUl9PVVQpKToKICAgICAgICAgICAgZm9yIF8g
aW4gcmFuZ2UoNjQpOgogICAgICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLUMiLCBob29rLCAi
LWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAg
ICAgICAgYnJlYWsKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1EIiwgaG9vaywgIi1qIiwg
Y2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVuKFt0b29sLCAiLUYiLCBjaGFpbl0s
IGNoZWNrPUZhbHNlKQogICAgICAgICAgICBydW4oW3Rvb2wsICItWCIsIGNoYWluXSwgY2hlY2s9
RmFsc2UpCgoKZGVmIGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKSAtPiBzdHIgfCBOb25lOgog
ICAgaWYgRFJZX1JVTiBvciBub3QgY29tbWFuZF9leGlzdHMoImlwIik6CiAgICAgICAgcmV0dXJu
IE5vbmUKICAgIGZvciBjbWQgaW4gKFsiaXAiLCAicm91dGUiLCAic2hvdyIsICJkZWZhdWx0Il0s
IFsiaXAiLCAiLTYiLCAicm91dGUiLCAic2hvdyIsICJkZWZhdWx0Il0pOgogICAgICAgIHJlcyA9
IHJ1bihjbWQsIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAgICAgbWF0Y2ggPSByZS5z
ZWFyY2gociJcYmRldlxzKyhbXlxzXSspIiwgcmVzLnN0ZG91dCkKICAgICAgICBpZiBtYXRjaCBh
bmQgSUZBQ0VfUkUuZnVsbG1hdGNoKG1hdGNoLmdyb3VwKDEpKToKICAgICAgICAgICAgcmV0dXJu
IG1hdGNoLmdyb3VwKDEpCiAgICByZXR1cm4gTm9uZQoKCmRlZiB0Y19zdXBwb3J0ZWQoKSAtPiBi
b29sOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHJldHVybiBjb21t
YW5kX2V4aXN0cygidGMiKSBhbmQgY29tbWFuZF9leGlzdHMoImlwIikgYW5kIGRlZmF1bHRfbmV0
d29ya19pbnRlcmZhY2UoKSBpcyBub3QgTm9uZQoKCmRlZiByZW1vdmVfdHVpY190Y19saW1pdHMo
KSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGZvciB0b29sIGlu
ICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3Rz
KHRvb2wpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZvciBfIGluIHJhbmdlKDY0KToK
ICAgICAgICAgICAgaWYgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1DIiwgIk9VVFBVVCIs
ICItaiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAg
ICAgICAgICAgICAgICBicmVhawogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUi
LCAiLUQiLCAiT1VUUFVUIiwgIi1qIiwgVENfTUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAg
ICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1GIiwgVENfTUFOR0xFX0NIQUlOXSwg
Y2hlY2s9RmFsc2UpCiAgICAgICAgcnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1YIiwgVENf
TUFOR0xFX0NIQUlOXSwgY2hlY2s9RmFsc2UpCiAgICBpZmFjZSA9IGRlZmF1bHRfbmV0d29ya19p
bnRlcmZhY2UoKQogICAgaWYgaWZhY2UgYW5kIGNvbW1hbmRfZXhpc3RzKCJ0YyIpOgogICAgICAg
IGN1ciA9IHJ1bihbInRjIiwgInFkaXNjIiwgInNob3ciLCAiZGV2IiwgaWZhY2VdLCBjaGVjaz1G
YWxzZSwgY2FwdHVyZT1UcnVlKQogICAgICAgIGlmICJxZGlzYyBodGIgMToiIGluIGN1ci5zdGRv
dXQ6CiAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImRlbCIsICJkZXYiLCBpZmFjZSwg
InJvb3QiXSwgY2hlY2s9RmFsc2UpCgoKZGVmIHN5bmNfcW9zX2FuZF90Y19saW1pdHMoY29ubjog
c3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25lOgogICAgIiIiQXBwbHkgMy10aWVyIEhUQiArIHBy
aW8gMC8xLzIgKyBmcV9jb2RlbCBRb1MgYWNyb3NzIEh5Mi9UVUlDIHBvcnRzIChvciBUVUlDLW9u
bHkgY2FwcyB3aGVuIFFvUyBpcyBvZmYpLiIiIgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1
cm4KICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAgICBpZiBxb3NfZW5hYmxlZChjb25u
KToKICAgICAgICBpZmFjZSA9IGRlZmF1bHRfbmV0d29ya19pbnRlcmZhY2UoKQogICAgICAgIGlm
IG5vdCBpZmFjZSBvciBub3QgY29tbWFuZF9leGlzdHMoInRjIik6CiAgICAgICAgICAgIHJldHVy
bgogICAgICAgIHRvdGFsID0gcW9zX3RvdGFsX21icHMoY29ubikKICAgICAgICBhZG1pbl91c2Vy
cyA9IFtyb3cgZm9yIHJvdyBpbiB1c2VycyBpZiByb3dbImlzX2FkbWluIl1dCiAgICAgICAgdmlw
X3VzZXJzID0gWwogICAgICAgICAgICByb3cgZm9yIHJvdyBpbiB1c2VycwogICAgICAgICAgICBp
ZiBub3Qgcm93WyJpc19hZG1pbiJdCiAgICAgICAgICAgIGFuZCAocm93WyJwcmlvcml0eSJdIGlm
ICJwcmlvcml0eSIgaW4gcm93LmtleXMoKSBlbHNlICJzdGFuZGFyZCIpID09ICJ2aXAiCiAgICAg
ICAgXQogICAgICAgIHN0ZF91c2VycyA9IFsKICAgICAgICAgICAgcm93IGZvciByb3cgaW4gdXNl
cnMKICAgICAgICAgICAgaWYgbm90IHJvd1siaXNfYWRtaW4iXQogICAgICAgICAgICBhbmQgKHJv
d1sicHJpb3JpdHkiXSBpZiAicHJpb3JpdHkiIGluIHJvdy5rZXlzKCkgZWxzZSAic3RhbmRhcmQi
KSAhPSAidmlwIgogICAgICAgIF0KICAgICAgICB3ZWlnaHRzID0gcW9zX3dlaWdodHNfZm9yKHFv
c19wcm9maWxlKGNvbm4pKQogICAgICAgIHN5c19yYXRlID0gbWF4KDEwLCB0b3RhbCAvLyAxMCkK
ICAgICAgICBhZG1pbl9yYXRlID0gbWF4KDEsICh0b3RhbCAqIHdlaWdodHNbImFkbWluIl0pIC8v
IDEwMCkKICAgICAgICB2aXBfcmF0ZSA9IG1heCgxLCAodG90YWwgKiB3ZWlnaHRzWyJ2aXAiXSkg
Ly8gMTAwKQogICAgICAgIHN0ZF9yYXRlID0gbWF4KDEsIHRvdGFsIC0gYWRtaW5fcmF0ZSAtIHZp
cF9yYXRlKQoKICAgICAgICBtYXJrX3J1bGVzOiBsaXN0W3R1cGxlW2xpc3RbaW50XSwgc3RyXV0g
PSBbXQogICAgICAgIGFkbWluX3BvcnRzOiBsaXN0W2ludF0gPSBbXQogICAgICAgIGZvciByb3cg
aW4gYWRtaW5fdXNlcnM6CiAgICAgICAgICAgIGFkbWluX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRz
KHJvdykpCiAgICAgICAgaWYgYWRtaW5fcG9ydHM6CiAgICAgICAgICAgIG1hcmtfcnVsZXMuYXBw
ZW5kKChhZG1pbl9wb3J0cywgIjB4MjAwMCIpKQogICAgICAgIGZvciBpZHgsIHJvdyBpbiBlbnVt
ZXJhdGUodmlwX3VzZXJzKToKICAgICAgICAgICAgbWFya19ydWxlcy5hcHBlbmQoKHVzZXJfcG9y
dHMocm93KSwgZiIweHsweDIxMDAgKyBpZHg6eH0iKSkKICAgICAgICBmb3IgaWR4LCByb3cgaW4g
ZW51bWVyYXRlKHN0ZF91c2Vycyk6CiAgICAgICAgICAgIG1hcmtfcnVsZXMuYXBwZW5kKCh1c2Vy
X3BvcnRzKHJvdyksIGYiMHh7MHgyMjAwICsgaWR4Onh9IikpCgogICAgICAgIGZvciB0b29sIGlu
ICgiaXB0YWJsZXMiLCAiaXA2dGFibGVzIik6CiAgICAgICAgICAgIGlmIG5vdCBjb21tYW5kX2V4
aXN0cyh0b29sKToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGlmIHJ1bihb
dG9vbCwgIi10IiwgIm1hbmdsZSIsICItTiIsIFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNl
KS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5n
bGUiLCAiLUYiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgaWYg
cnVuKFt0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1DIiwgIk9VVFBVVCIsICItaiIsIFRDX01BTkdM
RV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICBy
dW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUkiLCAiT1VUUFVUIiwgIjEiLCAiLWoiLCBUQ19N
QU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgZm9yIHBvcnRzLCBtYXJrX2hl
eCBpbiBtYXJrX3J1bGVzOgogICAgICAgICAgICAgICAgZm9yIHBvcnQgaW4gcG9ydHM6CiAgICAg
ICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgICAgICBbCiAgICAgICAgICAg
ICAgICAgICAgICAgICAgICB0b29sLCAiLXQiLCAibWFuZ2xlIiwgIi1BIiwgVENfTUFOR0xFX0NI
QUlOLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIi1wIiwgInVkcCIsICItLXNwb3J0Iiwg
c3RyKHBvcnQpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIi1qIiwgIk1BUksiLCAiLS1z
ZXQtbWFyayIsIG1hcmtfaGV4LAogICAgICAgICAgICAgICAgICAgICAgICBdLAogICAgICAgICAg
ICAgICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICAgICApCgogICAgICAg
IHJ1bihbInRjIiwgInFkaXNjIiwgImRlbCIsICJkZXYiLCBpZmFjZSwgInJvb3QiXSwgY2hlY2s9
RmFsc2UpCiAgICAgICAgaWYgcnVuKFsidGMiLCAicWRpc2MiLCAiYWRkIiwgImRldiIsIGlmYWNl
LCAicm9vdCIsICJoYW5kbGUiLCAiMToiLCAiaHRiIiwgImRlZmF1bHQiLCAiOTkiXSwgY2hlY2s9
RmFsc2UpLnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgcmVtb3ZlX3R1aWNfdGNfbGltaXRz
KCkKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgcnVuKAogICAgICAgICAgICBbInRjIiwgImNs
YXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJjbGFzc2lkIiwgIjE6
MSIsICJodGIiLCAicmF0ZSIsIGYie3RvdGFsfW1iaXQiLCAiY2VpbCIsIGYie3RvdGFsfW1iaXQi
XSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQogICAgICAgIHJ1bigKICAgICAg
ICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMTox
IiwgImNsYXNzaWQiLCAiMTo5OSIsICJodGIiLCAicHJpbyIsICIwIiwgInJhdGUiLCBmIntzeXNf
cmF0ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0sCiAgICAgICAgICAgIGNoZWNrPUZh
bHNlLAogICAgICAgICkKICAgICAgICAjIFRpZXIgMDogQWRtaW4gKHByaW8gMCkKICAgICAgICBy
dW4oCiAgICAgICAgICAgIFsidGMiLCAiY2xhc3MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFy
ZW50IiwgIjE6MSIsICJjbGFzc2lkIiwgIjE6MTAiLCAiaHRiIiwgInByaW8iLCAiMCIsICJyYXRl
IiwgZiJ7YWRtaW5fcmF0ZX1tYml0IiwgImNlaWwiLCBmInt0b3RhbH1tYml0Il0sCiAgICAgICAg
ICAgIGNoZWNrPUZhbHNlLAogICAgICAgICkKICAgICAgICBydW4oWyJ0YyIsICJxZGlzYyIsICJh
ZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToxMCIsICJoYW5kbGUiLCAiMTA6IiwgImZx
X2NvZGVsIl0sIGNoZWNrPUZhbHNlKQogICAgICAgIHJ1bigKICAgICAgICAgICAgWyJ0YyIsICJm
aWx0ZXIiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicGFyZW50IiwgIjE6IiwgInByb3RvY29sIiwg
ImFsbCIsICJwcmlvIiwgIjEiLCAiaGFuZGxlIiwgIjB4MjAwMCIsICJmdyIsICJmbG93aWQiLCAi
MToxMCJdLAogICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICApCiAgICAgICAgIyBUaWVy
IDE6IFZJUCBwb29sIChwcmlvIDEpCiAgICAgICAgcnVuKAogICAgICAgICAgICBbInRjIiwgImNs
YXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOjEiLCAiY2xhc3NpZCIsICIx
OjIwIiwgImh0YiIsICJwcmlvIiwgIjEiLCAicmF0ZSIsIGYie3ZpcF9yYXRlfW1iaXQiLCAiY2Vp
bCIsIGYie3RvdGFsfW1iaXQiXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQog
ICAgICAgIGlmIHZpcF91c2VyczoKICAgICAgICAgICAgcGVyX3ZpcF9yYXRlID0gbWF4KDEsIHZp
cF9yYXRlIC8vIGxlbih2aXBfdXNlcnMpKQogICAgICAgICAgICBmb3IgaWR4LCByb3cgaW4gZW51
bWVyYXRlKHZpcF91c2Vycyk6CiAgICAgICAgICAgICAgICBtaW5vciA9IDB4MTAwICsgaWR4CiAg
ICAgICAgICAgICAgICBjbGFzc19pZCA9IGYiMTp7bWlub3I6eH0iCiAgICAgICAgICAgICAgICBt
YXJrX2hleCA9IGYiMHh7MHgyMTAwICsgaWR4Onh9IgogICAgICAgICAgICAgICAgZG93bl9tYnBz
ID0gaW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGluIHJvdy5rZXlzKCkgZWxz
ZSAwCiAgICAgICAgICAgICAgICBjZWlsX21icHMgPSBtaW4oZG93bl9tYnBzLCB0b3RhbCkgaWYg
ZG93bl9tYnBzID4gMCBlbHNlIHRvdGFsCiAgICAgICAgICAgICAgICB1c2VyX3JhdGUgPSBtaW4o
cGVyX3ZpcF9yYXRlLCBjZWlsX21icHMpCiAgICAgICAgICAgICAgICBydW4oCiAgICAgICAgICAg
ICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAi
MToyMCIsICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAicHJpbyIsICIxIiwgInJhdGUiLCBm
Int1c2VyX3JhdGV9bWJpdCIsICJjZWlsIiwgZiJ7Y2VpbF9tYnBzfW1iaXQiXSwKICAgICAgICAg
ICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgICAg
IHJ1bihbInRjIiwgInFkaXNjIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsIGNsYXNz
X2lkLCAiaGFuZGxlIiwgZiJ7bWlub3I6eH06IiwgImZxX2NvZGVsIl0sIGNoZWNrPUZhbHNlKQog
ICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgIFsidGMiLCAiZmlsdGVyIiwg
ImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJwcm90b2NvbCIsICJhbGwiLCAi
cHJpbyIsICIxIiwgImhhbmRsZSIsIG1hcmtfaGV4LCAiZnciLCAiZmxvd2lkIiwgY2xhc3NfaWRd
LAogICAgICAgICAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgICAgICAgICAgKQogICAg
ICAgICMgVGllciAyOiBTdGFuZGFyZCBwb29sIChwcmlvIDIpCiAgICAgICAgcnVuKAogICAgICAg
ICAgICBbInRjIiwgImNsYXNzIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOjEi
LCAiY2xhc3NpZCIsICIxOjMwIiwgImh0YiIsICJwcmlvIiwgIjIiLCAicmF0ZSIsIGYie3N0ZF9y
YXRlfW1iaXQiLCAiY2VpbCIsIGYie3RvdGFsfW1iaXQiXSwKICAgICAgICAgICAgY2hlY2s9RmFs
c2UsCiAgICAgICAgKQogICAgICAgIGlmIHN0ZF91c2VyczoKICAgICAgICAgICAgcGVyX3N0ZF9y
YXRlID0gbWF4KDEsIHN0ZF9yYXRlIC8vIGxlbihzdGRfdXNlcnMpKQogICAgICAgICAgICBmb3Ig
aWR4LCByb3cgaW4gZW51bWVyYXRlKHN0ZF91c2Vycyk6CiAgICAgICAgICAgICAgICBtaW5vciA9
IDB4MjAwICsgaWR4CiAgICAgICAgICAgICAgICBjbGFzc19pZCA9IGYiMTp7bWlub3I6eH0iCiAg
ICAgICAgICAgICAgICBtYXJrX2hleCA9IGYiMHh7MHgyMjAwICsgaWR4Onh9IgogICAgICAgICAg
ICAgICAgZG93bl9tYnBzID0gaW50KHJvd1siZG93bl9tYnBzIl0pIGlmICJkb3duX21icHMiIGlu
IHJvdy5rZXlzKCkgZWxzZSAwCiAgICAgICAgICAgICAgICBjZWlsX21icHMgPSBtaW4oZG93bl9t
YnBzLCB0b3RhbCkgaWYgZG93bl9tYnBzID4gMCBlbHNlIHRvdGFsCiAgICAgICAgICAgICAgICB1
c2VyX3JhdGUgPSBtaW4ocGVyX3N0ZF9yYXRlLCBjZWlsX21icHMpCiAgICAgICAgICAgICAgICBy
dW4oCiAgICAgICAgICAgICAgICAgICAgWyJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZh
Y2UsICJwYXJlbnQiLCAiMTozMCIsICJjbGFzc2lkIiwgY2xhc3NfaWQsICJodGIiLCAicHJpbyIs
ICIyIiwgInJhdGUiLCBmInt1c2VyX3JhdGV9bWJpdCIsICJjZWlsIiwgZiJ7Y2VpbF9tYnBzfW1i
aXQiXSwKICAgICAgICAgICAgICAgICAgICBjaGVjaz1GYWxzZSwKICAgICAgICAgICAgICAgICkK
ICAgICAgICAgICAgICAgIHJ1bihbInRjIiwgInFkaXNjIiwgImFkZCIsICJkZXYiLCBpZmFjZSwg
InBhcmVudCIsIGNsYXNzX2lkLCAiaGFuZGxlIiwgZiJ7bWlub3I6eH06IiwgImZxX2NvZGVsIl0s
IGNoZWNrPUZhbHNlKQogICAgICAgICAgICAgICAgcnVuKAogICAgICAgICAgICAgICAgICAgIFsi
dGMiLCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIsICIxOiIsICJwcm90
b2NvbCIsICJhbGwiLCAicHJpbyIsICIxIiwgImhhbmRsZSIsIG1hcmtfaGV4LCAiZnciLCAiZmxv
d2lkIiwgY2xhc3NfaWRdLAogICAgICAgICAgICAgICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAg
ICAgICAgICAgKQogICAgICAgIHJldHVybgoKICAgICMgUW9TIGRpc2FibGVkOiBkZWdyYWRlIHRv
IHBlci11c2VyIFRVSUMgSFRCIGNhcHMgb25seSBmb3Igbm9uLWFkbWluIHVzZXJzIHdpdGggZG93
bl9tYnBzID4gMC4KICAgIGxpbWl0ZWQgPSBbCiAgICAgICAgcm93CiAgICAgICAgZm9yIHJvdyBp
biB1c2VycwogICAgICAgIGlmIG5vdCByb3dbImlzX2FkbWluIl0KICAgICAgICBhbmQgcm93WyJ0
dWljX3BvcnQiXQogICAgICAgIGFuZCAoImRvd25fbWJwcyIgaW4gcm93LmtleXMoKSBhbmQgaW50
KHJvd1siZG93bl9tYnBzIl0pID4gMCkKICAgIF0KICAgIGlmIG5vdCBsaW1pdGVkOgogICAgICAg
IHJlbW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgcmV0dXJuCiAgICBpZmFjZSA9IGRlZmF1
bHRfbmV0d29ya19pbnRlcmZhY2UoKQogICAgaWYgbm90IGlmYWNlIG9yIG5vdCBjb21tYW5kX2V4
aXN0cygidGMiKToKICAgICAgICByZXR1cm4KICAgIGZvciB0b29sIGluICgiaXB0YWJsZXMiLCAi
aXA2dGFibGVzIik6CiAgICAgICAgaWYgbm90IGNvbW1hbmRfZXhpc3RzKHRvb2wpOgogICAgICAg
ICAgICBjb250aW51ZQogICAgICAgIGlmIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItTiIs
IFRDX01BTkdMRV9DSEFJTl0sIGNoZWNrPUZhbHNlKS5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAg
ICAgIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItRiIsIFRDX01BTkdMRV9DSEFJTl0sIGNo
ZWNrPUZhbHNlKQogICAgICAgIGlmIHJ1bihbdG9vbCwgIi10IiwgIm1hbmdsZSIsICItQyIsICJP
VVRQVVQiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAh
PSAwOgogICAgICAgICAgICBydW4oW3Rvb2wsICItdCIsICJtYW5nbGUiLCAiLUkiLCAiT1VUUFVU
IiwgIjEiLCAiLWoiLCBUQ19NQU5HTEVfQ0hBSU5dLCBjaGVjaz1GYWxzZSkKICAgICAgICBmb3Ig
aWR4LCByb3cgaW4gZW51bWVyYXRlKGxpbWl0ZWQpOgogICAgICAgICAgICBtYXJrX2hleCA9IGYi
MHh7VENfTUFSS19CQVNFICsgaWR4Onh9IgogICAgICAgICAgICBydW4oCiAgICAgICAgICAgICAg
ICBbCiAgICAgICAgICAgICAgICAgICAgdG9vbCwgIi10IiwgIm1hbmdsZSIsICItQSIsIFRDX01B
TkdMRV9DSEFJTiwKICAgICAgICAgICAgICAgICAgICAiLXAiLCAidWRwIiwgIi0tc3BvcnQiLCBz
dHIocm93WyJ0dWljX3BvcnQiXSksCiAgICAgICAgICAgICAgICAgICAgIi1qIiwgIk1BUksiLCAi
LS1zZXQtbWFyayIsIG1hcmtfaGV4LAogICAgICAgICAgICAgICAgXSwKICAgICAgICAgICAgICAg
IGNoZWNrPUZhbHNlLAogICAgICAgICAgICApCiAgICBydW4oWyJ0YyIsICJxZGlzYyIsICJkZWwi
LCAiZGV2IiwgaWZhY2UsICJyb290Il0sIGNoZWNrPUZhbHNlKQogICAgaWYgcnVuKFsidGMiLCAi
cWRpc2MiLCAiYWRkIiwgImRldiIsIGlmYWNlLCAicm9vdCIsICJoYW5kbGUiLCAiMToiLCAiaHRi
IiwgImRlZmF1bHQiLCAiMSJdLCBjaGVjaz1GYWxzZSkucmV0dXJuY29kZSAhPSAwOgogICAgICAg
IHJlbW92ZV90dWljX3RjX2xpbWl0cygpCiAgICAgICAgcmV0dXJuCiAgICBydW4oWyJ0YyIsICJj
bGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2UsICJwYXJlbnQiLCAiMToiLCAiY2xhc3NpZCIsICIx
OjEiLCAiaHRiIiwgInJhdGUiLCAiMTBnYml0IiwgImNlaWwiLCAiMTBnYml0Il0sIGNoZWNrPUZh
bHNlKQogICAgZm9yIGlkeCwgcm93IGluIGVudW1lcmF0ZShsaW1pdGVkKToKICAgICAgICBkb3du
X21icHMgPSBpbnQocm93WyJkb3duX21icHMiXSkKICAgICAgICBjbGFzc19pZCA9IGYiMTp7MHgx
MCArIGlkeDp4fSIKICAgICAgICBtYXJrX2hleCA9IGYiMHh7VENfTUFSS19CQVNFICsgaWR4Onh9
IgogICAgICAgIHJhdGUgPSBmIntkb3duX21icHN9bWJpdCIKICAgICAgICBydW4oCiAgICAgICAg
ICAgIFsKICAgICAgICAgICAgICAgICJ0YyIsICJjbGFzcyIsICJhZGQiLCAiZGV2IiwgaWZhY2Us
ICJwYXJlbnQiLCAiMToiLAogICAgICAgICAgICAgICAgImNsYXNzaWQiLCBjbGFzc19pZCwgImh0
YiIsICJyYXRlIiwgcmF0ZSwgImNlaWwiLCByYXRlLAogICAgICAgICAgICBdLAogICAgICAgICAg
ICBjaGVjaz1GYWxzZSwKICAgICAgICApCiAgICAgICAgcnVuKAogICAgICAgICAgICBbCiAgICAg
ICAgICAgICAgICAidGMiLCAiZmlsdGVyIiwgImFkZCIsICJkZXYiLCBpZmFjZSwgInBhcmVudCIs
ICIxOiIsCiAgICAgICAgICAgICAgICAicHJvdG9jb2wiLCAiYWxsIiwgInByaW8iLCAiMSIsICJo
YW5kbGUiLCBtYXJrX2hleCwKICAgICAgICAgICAgICAgICJmdyIsICJmbG93aWQiLCBjbGFzc19p
ZCwKICAgICAgICAgICAgXSwKICAgICAgICAgICAgY2hlY2s9RmFsc2UsCiAgICAgICAgKQoKCnN5
bmNfdHVpY190Y19saW1pdHMgPSBzeW5jX3Fvc19hbmRfdGNfbGltaXRzCgoKZGVmIHJlYWRfY291
bnRlcnMoKSAtPiB0dXBsZVtkaWN0W2ludCwgZGljdFtzdHIsIGludF1dLCBzZXRbdHVwbGVbaW50
LCBzdHJdXV06CiAgICBnbG9iYWwgX2xhc3RfZmFtaWx5X2NvdW50ZXJzCiAgICB0b3RhbHM6IGRp
Y3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQogICAgZmFtaWx5X3RvdGFsczogZGljdFtpbnQs
IGRpY3Rbc3RyLCBpbnRdXSA9IHt9CiAgICBzZWVuOiBzZXRbdHVwbGVbaW50LCBzdHJdXSA9IHNl
dCgpCiAgICBwYXR0ZXJuID0gcmUuY29tcGlsZShyIl5cW1swLTldKzooWzAtOV0rKVxdLiotLWNv
bW1lbnRccytcIj9TQlU6KFswLTldKyk6KHVwfGRvd24pXCI/IikKICAgIGZvciB0b29sIGluICgi
aXB0YWJsZXMtc2F2ZSIsICJpcDZ0YWJsZXMtc2F2ZSIpOgogICAgICAgIGlmIG5vdCBjb21tYW5k
X2V4aXN0cyh0b29sKToKICAgICAgICAgICAgY29udGludWUKICAgICAgICBmYW1pbHkgPSAidjQi
IGlmIHRvb2wgPT0gImlwdGFibGVzLXNhdmUiIGVsc2UgInY2IgogICAgICAgIHJlc3VsdCA9IHJ1
bihbdG9vbCwgIi1jIiwgIi10IiwgImZpbHRlciJdLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVl
KQogICAgICAgIGZvciBsaW5lIGluIHJlc3VsdC5zdGRvdXQuc3BsaXRsaW5lcygpOgogICAgICAg
ICAgICBtYXRjaCA9IHBhdHRlcm4uc2VhcmNoKGxpbmUpCiAgICAgICAgICAgIGlmIG5vdCBtYXRj
aDoKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGNvdW50LCB1c2VyX2lkLCBk
aXJlY3Rpb24gPSBpbnQobWF0Y2guZ3JvdXAoMSkpLCBpbnQobWF0Y2guZ3JvdXAoMikpLCBtYXRj
aC5ncm91cCgzKQogICAgICAgICAgICB0b3RhbHMuc2V0ZGVmYXVsdCh1c2VyX2lkLCB7InVwIjog
MCwgImRvd24iOiAwfSlbZGlyZWN0aW9uXSArPSBjb3VudAogICAgICAgICAgICBmYW1pbHlfdG90
YWxzLnNldGRlZmF1bHQodXNlcl9pZCwgeyJ2NCI6IDAsICJ2NiI6IDB9KVtmYW1pbHldICs9IGNv
dW50CiAgICAgICAgICAgIHNlZW4uYWRkKCh1c2VyX2lkLCBkaXJlY3Rpb24pKQogICAgX2xhc3Rf
ZmFtaWx5X2NvdW50ZXJzID0gZmFtaWx5X3RvdGFscwogICAgcmV0dXJuIHRvdGFscywgc2VlbgoK
CmRlZiB1cGRhdGVfYWNjZXNzX3N0YWNrcygKICAgIGZhbWlseV9jb3VudGVyczogZGljdFtpbnQs
IGRpY3Rbc3RyLCBpbnRdXSwKICAgIHVzZXJfaWRzOiBsaXN0W2ludF0sCiAgICBub3c6IGZsb2F0
IHwgTm9uZSA9IE5vbmUsCikgLT4gTm9uZToKICAgIG1vbWVudCA9IHRpbWUubW9ub3RvbmljKCkg
aWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9mZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRP
V19TRUNPTkRTCiAgICBmb3IgdWlkIGluIHVzZXJfaWRzOgogICAgICAgIGN1ciA9IGZhbWlseV9j
b3VudGVycy5nZXQodWlkLCB7InY0IjogMCwgInY2IjogMH0pCiAgICAgICAgY3VyX3Y0ID0gaW50
KGN1ci5nZXQoInY0IiwgMCkpCiAgICAgICAgY3VyX3Y2ID0gaW50KGN1ci5nZXQoInY2IiwgMCkp
CiAgICAgICAgcHJldiA9IF9zdGFja19wcmV2X2NvdW50ZXJzLmdldCh1aWQpCiAgICAgICAgaWYg
cHJldiBpcyBub3QgTm9uZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0IC0gcHJldlsidjQiXSBp
ZiBjdXJfdjQgPj0gcHJldlsidjQiXSBlbHNlIGN1cl92NAogICAgICAgICAgICBkdjYgPSBjdXJf
djYgLSBwcmV2WyJ2NiJdIGlmIGN1cl92NiA+PSBwcmV2WyJ2NiJdIGVsc2UgY3VyX3Y2CiAgICAg
ICAgZWxzZToKICAgICAgICAgICAgZHY0ID0gY3VyX3Y0CiAgICAgICAgICAgIGR2NiA9IGN1cl92
NgogICAgICAgIF9zdGFja19wcmV2X2NvdW50ZXJzW3VpZF0gPSB7InY0IjogY3VyX3Y0LCAidjYi
OiBjdXJfdjZ9CiAgICAgICAgZW50cmllcyA9IFtpdGVtIGZvciBpdGVtIGluIF9zdGFja193aW5k
b3cuZ2V0KHVpZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0b2ZmXQogICAgICAgIGlmIGR2NCA+IDAg
b3IgZHY2ID4gMDoKICAgICAgICAgICAgZW50cmllcy5hcHBlbmQoKG1vbWVudCwgZHY0LCBkdjYp
KQogICAgICAgIF9zdGFja193aW5kb3dbdWlkXSA9IGVudHJpZXMKICAgICAgICBzdW1fdjQgPSBz
dW0oaXRlbVsxXSBmb3IgaXRlbSBpbiBlbnRyaWVzKQogICAgICAgIHN1bV92NiA9IHN1bShpdGVt
WzJdIGZvciBpdGVtIGluIGVudHJpZXMpCiAgICAgICAgaWYgc3VtX3Y0ID4gMCBhbmQgc3VtX3Y2
ID4gMDoKICAgICAgICAgICAgX2xhc3RfYWNjZXNzX3N0YWNrW3VpZF0gPSAiZHVhbCIKICAgICAg
ICBlbGlmIHN1bV92NiA+IDA6CiAgICAgICAgICAgIF9sYXN0X2FjY2Vzc19zdGFja1t1aWRdID0g
ImlwdjYiCiAgICAgICAgZWxpZiBzdW1fdjQgPiAwOgogICAgICAgICAgICBfbGFzdF9hY2Nlc3Nf
c3RhY2tbdWlkXSA9ICJpcHY0IgoKCmRlZiBnZXRfdXNlcl9hY2Nlc3Nfc3RhY2sodXNlcl9pZDog
aW50LCBub3c6IGZsb2F0IHwgTm9uZSA9IE5vbmUpIC0+IHR1cGxlW3N0ciwgc3RyXToKICAgIG1v
bWVudCA9IHRpbWUubW9ub3RvbmljKCkgaWYgbm93IGlzIE5vbmUgZWxzZSBub3cKICAgIGN1dG9m
ZiA9IG1vbWVudCAtIFNUQUNLX1dJTkRPV19TRUNPTkRTCiAgICBlbnRyaWVzID0gW2l0ZW0gZm9y
IGl0ZW0gaW4gX3N0YWNrX3dpbmRvdy5nZXQodXNlcl9pZCwgW10pIGlmIGl0ZW1bMF0gPj0gY3V0
b2ZmXQogICAgaWYgdXNlcl9pZCBpbiBfc3RhY2tfd2luZG93OgogICAgICAgIF9zdGFja193aW5k
b3dbdXNlcl9pZF0gPSBlbnRyaWVzCiAgICBzdW1fdjQgPSBzdW0oaXRlbVsxXSBmb3IgaXRlbSBp
biBlbnRyaWVzKQogICAgc3VtX3Y2ID0gc3VtKGl0ZW1bMl0gZm9yIGl0ZW0gaW4gZW50cmllcykK
ICAgIGlmIHN1bV92NCA+IDAgYW5kIHN1bV92NiA+IDA6CiAgICAgICAgc3RhY2sgPSAiZHVhbCIK
ICAgIGVsaWYgc3VtX3Y2ID4gMDoKICAgICAgICBzdGFjayA9ICJpcHY2IgogICAgZWxpZiBzdW1f
djQgPiAwOgogICAgICAgIHN0YWNrID0gImlwdjQiCiAgICBlbHNlOgogICAgICAgIHN0YWNrID0g
ImlkbGUiCiAgICByZXR1cm4gc3RhY2ssIF9sYXN0X2FjY2Vzc19zdGFjay5nZXQodXNlcl9pZCwg
IiIpCgoKZGVmIHJvbGxvdmVyX21vbnRobHlfdXNhZ2UoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
KSAtPiB0dXBsZVtib29sLCBib29sXToKICAgICIiIlJlc2V0IG1vbnRobHkgdXNhZ2Ugb25jZSB3
aGVuIHRoZSBVVEMrOCBiaWxsaW5nIGN5Y2xlIGNoYW5nZXMuCgogICAgUmV0dXJucyAocm9sbGVk
X292ZXIsIHVzZXJzX3N0YXRlX2NoYW5nZWQpLgogICAgIiIiCiAgICBjdXJyZW50ID0gY3VycmVu
dF9iaWxsaW5nX2N5Y2xlKGNvbm4pCiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCB2YWx1
ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwpKS5mZXRj
aG9uZSgpCiAgICBwcmV2aW91cyA9IHJvd1sidmFsdWUiXSBpZiByb3cgaXMgbm90IE5vbmUgZWxz
ZSBjdXJyZW50CiAgICBpZiBwcmV2aW91cyA9PSBjdXJyZW50OgogICAgICAgIHJldHVybiBGYWxz
ZSwgRmFsc2UKICAgIHN0YW1wID0gbm93X2lzbygpCiAgICB0b2RheSA9IHRvZGF5X2NuX3N0cigp
CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0
ZXM9MCxkb3dubG9hZF9ieXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxs
YXN0X2Rvd25sb2FkX2NvdW50ZXI9MCx1cGRhdGVkX2F0PT8iIiIsCiAgICAgICAgKHN0YW1wLCks
CiAgICApCiAgICAjIEF1dG8tcmVlbmFibGUgT05MWSBub24tYWRtaW4gdXNlcnMgZGlzYWJsZWQg
ZHVlIHRvIHF1b3RhIHdobyBhcmUgbm90IGV4cGlyZWQuCiAgICBjdXJzb3IgPSBjb25uLmV4ZWN1
dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTEsIGRpc2FibGVkX3JlYXNv
bj0nJywgdXBkYXRlZF9hdD0/CiAgICAgICAgICAgV0hFUkUgaXNfYWRtaW49MCBBTkQgZW5hYmxl
ZD0wIEFORCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJwogICAgICAgICAgICAgQU5EIChleHBpcmVz
X2F0PScnIE9SIGV4cGlyZXNfYXQ+PT8pIiIiLAogICAgICAgIChzdGFtcCwgdG9kYXkpLAogICAg
KQogICAgcmVlbmFibGVkID0gY3Vyc29yLnJvd2NvdW50ID4gMAogICAgY29ubi5leGVjdXRlKAog
ICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAg
ICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwK
ICAgICAgICAoVFJBRkZJQ19NT05USF9NRVRBX0tFWSwgY3VycmVudCksCiAgICApCiAgICBjb25u
LmNvbW1pdCgpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHJldHVybiBUcnVlLCBy
ZWVuYWJsZWQKCgpkZWYgZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbikgLT4gdHVwbGVbYm9vbCwgbGlzdFtpbnRdXToKICAgICIiIkVuZm9yY2UgZXhwaXJ5IGFu
ZCBvdmVyLXF1b3RhIGF1dG8tZGlzYWJsZSBwb2xpY2llcyBvbiBub24tYWRtaW4gdXNlcnMuIiIi
CiAgICB0b2RheSA9IHRvZGF5X2NuX3N0cigpCiAgICBhdXRvX2Rpc2FibGUgPSBhdXRvX2Rpc2Fi
bGVfb3Zlcl9xdW90YShjb25uKQogICAgc3RhbXAgPSBub3dfaXNvKCkKICAgIGNoYW5nZWQgPSBG
YWxzZQogICAgcmVtb3ZlZF9wb3J0czogbGlzdFtpbnRdID0gW10KICAgIGZvciByb3cgaW4gYWxs
X3VzZXJzKGNvbm4pOgogICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXSBvciBub3Qgcm93WyJlbmFi
bGVkIl06CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaWYgaXNfdXNlcl9leHBpcmVkKHJv
dywgdG9kYXkpOgogICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAiVVBE
QVRFIHVzZXJzIFNFVCBlbmFibGVkPTAsIGRpc2FibGVkX3JlYXNvbj0nZXhwaXJlZCcsIHVwZGF0
ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgIChzdGFtcCwgcm93WyJpZCJdKSwK
ICAgICAgICAgICAgKQogICAgICAgICAgICBjaGFuZ2VkID0gVHJ1ZQogICAgICAgICAgICByZW1v
dmVkX3BvcnRzLmV4dGVuZCh1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWljPVRydWUp
KQogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJd
ICsgcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAgICAgaWYgYXV0b19kaXNhYmxlIGFuZCByb3db
InF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXToKICAgICAg
ICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5h
YmxlZD0wLCBkaXNhYmxlZF9yZWFzb249J3F1b3RhJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8i
LAogICAgICAgICAgICAgICAgKHN0YW1wLCByb3dbImlkIl0pLAogICAgICAgICAgICApCiAgICAg
ICAgICAgIGNoYW5nZWQgPSBUcnVlCiAgICAgICAgICAgIHJlbW92ZWRfcG9ydHMuZXh0ZW5kKHVz
ZXJfcG9ydHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSkpCiAgICBpZiBjaGFuZ2VkOgog
ICAgICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiBjaGFuZ2VkLCByZW1vdmVkX3BvcnRzCgoK
ZGVmIG1heWJlX3JlY292ZXJfdXNlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJvdzogc3Fs
aXRlMy5Sb3cpIC0+IGJvb2w6CiAgICAiIiJBdXRvLXJlZW5hYmxlIGEgdXNlciBkaXNhYmxlZCBi
eSBxdW90YS9leHBpcnkgb25jZSB0aGUgYmxvY2tpbmcgY29uZGl0aW9uIGlzIHJlc29sdmVkLiIi
IgogICAgaWYgcm93WyJpc19hZG1pbiJdIG9yIHJvd1siZW5hYmxlZCJdOgogICAgICAgIHJldHVy
biBGYWxzZQogICAgcmVhc29uID0gcm93WyJkaXNhYmxlZF9yZWFzb24iXQogICAgaWYgcmVhc29u
IG5vdCBpbiB7InF1b3RhIiwgImV4cGlyZWQifToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlm
IGlzX3VzZXJfZXhwaXJlZChyb3cpOgogICAgICAgIHJldHVybiBGYWxzZQogICAgdXNlZCA9IHJv
d1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIG92ZXJfcXVvdGEg
PSByb3dbInF1b3RhX2J5dGVzIl0gPiAwIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXQog
ICAgaWYgcmVhc29uID09ICJxdW90YSIgYW5kIG92ZXJfcXVvdGE6CiAgICAgICAgcmV0dXJuIEZh
bHNlCiAgICBpZiByZWFzb24gPT0gImV4cGlyZWQiIGFuZCBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90
YShjb25uKSBhbmQgb3Zlcl9xdW90YToKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAg
ICJVUERBVEUgdXNlcnMgU0VUIGRpc2FibGVkX3JlYXNvbj0ncXVvdGEnLCB1cGRhdGVkX2F0PT8g
V0hFUkUgaWQ9PyIsCiAgICAgICAgICAgIChub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAg
KQogICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFibGVkPTEsIGRpc2FibGVkX3JlYXNv
bj0nJywgdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgIChub3dfaXNvKCksIHJvd1si
aWQiXSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBjb2xs
ZWN0X3VzYWdlKAogICAgY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCAqLCByZW5kZXI6IGJvb2wg
PSBUcnVlLCBlbmZvcmNlX3BvbGljeTogYm9vbCA9IFRydWUKKSAtPiBOb25lOgogICAgc3RhdGVf
Y2hhbmdlZCA9IEZhbHNlCiAgICByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gPSBbXQogICAgaWYg
ZW5mb3JjZV9wb2xpY3k6CiAgICAgICAgX3JvbGxlZF9vdmVyLCByZWVuYWJsZWQgPSByb2xsb3Zl
cl9tb250aGx5X3VzYWdlKGNvbm4pCiAgICAgICAgaWYgcmVlbmFibGVkOgogICAgICAgICAgICBz
dGF0ZV9jaGFuZ2VkID0gVHJ1ZQogICAgY291bnRlcnMsIHNlZW4gPSByZWFkX2NvdW50ZXJzKCkK
ICAgIHVzZXJzID0gYWN0aXZlX3VzZXJzKGNvbm4pCiAgICB1cGRhdGVfYWNjZXNzX3N0YWNrcyhf
bGFzdF9mYW1pbHlfY291bnRlcnMsIFtpbnQocm93WyJpZCJdKSBmb3Igcm93IGluIHVzZXJzXSkK
ICAgIHdyb3RlX3VzYWdlID0gRmFsc2UKICAgIHRvZGF5X2NuID0gdG9kYXlfY25fc3RyKCkKICAg
IGZvciByb3cgaW4gdXNlcnM6CiAgICAgICAgY3VycmVudCA9IGNvdW50ZXJzLmdldChyb3dbImlk
Il0sIHsidXAiOiAwLCAiZG93biI6IDB9KQogICAgICAgIG9sZF91cCA9IHJvd1sibGFzdF91cGxv
YWRfY291bnRlciJdCiAgICAgICAgb2xkX2Rvd24gPSByb3dbImxhc3RfZG93bmxvYWRfY291bnRl
ciJdCiAgICAgICAgZGVsdGFfdXAgPSBjdXJyZW50WyJ1cCJdIC0gb2xkX3VwIGlmIGN1cnJlbnRb
InVwIl0gPj0gb2xkX3VwIGVsc2UgY3VycmVudFsidXAiXQogICAgICAgIGRlbHRhX2Rvd24gPSBj
dXJyZW50WyJkb3duIl0gLSBvbGRfZG93biBpZiBjdXJyZW50WyJkb3duIl0gPj0gb2xkX2Rvd24g
ZWxzZSBjdXJyZW50WyJkb3duIl0KICAgICAgICBpZiBkZWx0YV91cCA9PSAwIGFuZCBkZWx0YV9k
b3duID09IDAgYW5kIGN1cnJlbnRbInVwIl0gPT0gb2xkX3VwIGFuZCBjdXJyZW50WyJkb3duIl0g
PT0gb2xkX2Rvd246CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgY29ubi5leGVjdXRlKAog
ICAgICAgICAgICAiIiJVUERBVEUgdXNlcnMgU0VUIHVwbG9hZF9ieXRlcz11cGxvYWRfYnl0ZXMr
PywgZG93bmxvYWRfYnl0ZXM9ZG93bmxvYWRfYnl0ZXMrPywKICAgICAgICAgICAgICAgbGFzdF91
cGxvYWRfY291bnRlcj0/LCBsYXN0X2Rvd25sb2FkX2NvdW50ZXI9PywgdXBkYXRlZF9hdD0/IFdI
RVJFIGlkPT8iIiIsCiAgICAgICAgICAgIChkZWx0YV91cCwgZGVsdGFfZG93biwgY3VycmVudFsi
dXAiXSwgY3VycmVudFsiZG93biJdLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgKQog
ICAgICAgIGlmIGRlbHRhX3VwID4gMCBvciBkZWx0YV9kb3duID4gMDoKICAgICAgICAgICAgY29u
bi5leGVjdXRlKAogICAgICAgICAgICAgICAgIiIiSU5TRVJUIElOVE8gZGFpbHlfdXNhZ2UoZGF5
LCB1c2VyX2lkLCB1cGxvYWRfYnl0ZXMsIGRvd25sb2FkX2J5dGVzKQogICAgICAgICAgICAgICAg
ICAgVkFMVUVTICg/LCA/LCA/LCA/KQogICAgICAgICAgICAgICAgICAgT04gQ09ORkxJQ1QoZGF5
LCB1c2VyX2lkKSBETyBVUERBVEUgU0VUCiAgICAgICAgICAgICAgICAgICAgICAgdXBsb2FkX2J5
dGVzID0gdXBsb2FkX2J5dGVzICsgZXhjbHVkZWQudXBsb2FkX2J5dGVzLAogICAgICAgICAgICAg
ICAgICAgICAgIGRvd25sb2FkX2J5dGVzID0gZG93bmxvYWRfYnl0ZXMgKyBleGNsdWRlZC5kb3du
bG9hZF9ieXRlcyIiIiwKICAgICAgICAgICAgICAgICh0b2RheV9jbiwgcm93WyJpZCJdLCBkZWx0
YV91cCwgZGVsdGFfZG93biksCiAgICAgICAgICAgICkKICAgICAgICB3cm90ZV91c2FnZSA9IFRy
dWUKICAgIGlmIHdyb3RlX3VzYWdlOgogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIGlmIGVuZm9y
Y2VfcG9saWN5OgogICAgICAgIGN1dG9mZl9kYXkgPSAoCiAgICAgICAgICAgIGR0LmRhdGUuZnJv
bWlzb2Zvcm1hdCh0b2RheV9jbikgLSBkdC50aW1lZGVsdGEoZGF5cz1EQUlMWV9VU0FHRV9SRVRF
TlRJT05fREFZUykKICAgICAgICApLmlzb2Zvcm1hdCgpCiAgICAgICAgcHJ1bmVkID0gY29ubi5l
eGVjdXRlKCJERUxFVEUgRlJPTSBkYWlseV91c2FnZSBXSEVSRSBkYXkgPCA/IiwgKGN1dG9mZl9k
YXksKSkKICAgICAgICBpZiBwcnVuZWQucm93Y291bnQgPiAwOgogICAgICAgICAgICBjb25uLmNv
bW1pdCgpCiAgICAgICAgZXhwZWN0ZWQgPSB7KHJvd1siaWQiXSwgZGlyZWN0aW9uKSBmb3Igcm93
IGluIHVzZXJzIGZvciBkaXJlY3Rpb24gaW4gKCJ1cCIsICJkb3duIil9CiAgICAgICAgaWYgbm90
IGV4cGVjdGVkLmlzc3Vic2V0KHNlZW4pOgogICAgICAgICAgICBmb3Igcm93IGluIHVzZXJzOgog
ICAgICAgICAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICAg
ICAgICAgIGZpcmV3YWxsX29wZW4ocG9ydCkKICAgICAgICAgICAgc3luY19jb3VudGVyX3J1bGVz
KGNvbm4pCiAgICAgICAgICAgIHN5bmNfcW9zX2FuZF90Y19saW1pdHMoY29ubikKICAgICAgICBw
b2xpY3lfY2hhbmdlZCwgcG9saWN5X3JlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNp
ZXMoY29ubikKICAgICAgICBpZiBwb2xpY3lfY2hhbmdlZDoKICAgICAgICAgICAgc3RhdGVfY2hh
bmdlZCA9IFRydWUKICAgICAgICAgICAgcmVtb3ZlZF9wb3J0cy5leHRlbmQocG9saWN5X3JlbW92
ZWRfcG9ydHMpCiAgICBpZiBzdGF0ZV9jaGFuZ2VkOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29u
biwgcmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICBlbGlmIHJlbmRlciBh
bmQgYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCgoK
X3JlbG9hZF9sb2NhbCA9IHRocmVhZGluZy5sb2NhbCgpCl9yZWxvYWRfdGltZXJfbG9jayA9IHRo
cmVhZGluZy5Mb2NrKCkKX3JlbG9hZF90aW1lcjogdGhyZWFkaW5nLlRpbWVyIHwgTm9uZSA9IE5v
bmUKCgpkZWYgcmVsb2FkX3NpbmdfYm94KCkgLT4gTm9uZToKICAgIGlmIERSWV9SVU46CiAgICAg
ICAgcmV0dXJuCiAgICBpZiBjb21tYW5kX2V4aXN0cygic3lzdGVtY3RsIik6CiAgICAgICAgcmVz
dWx0ID0gcnVuKFsic3lzdGVtY3RsIiwgInJlbG9hZCIsICJzaW5nLWJveCJdLCBjaGVjaz1GYWxz
ZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oWyJz
eXN0ZW1jdGwiLCAicmVzdGFydCIsICJzaW5nLWJveCJdKQogICAgZWxzZToKICAgICAgICByZXN1
bHQgPSBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmctYm94IiwgInJlbG9hZCJdLCBjaGVjaz1GYWxz
ZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICBydW4oWyJy
Yy1zZXJ2aWNlIiwgInNpbmctYm94IiwgInJlc3RhcnQiXSkKCgpkZWYgc2NoZWR1bGVfZGVmZXJy
ZWRfc2luZ19ib3hfcmVsb2FkKGRlbGF5X3NlY29uZHM6IGZsb2F0ID0gMC4zNSkgLT4gTm9uZToK
ICAgICIiIlJlbG9hZCBzaW5nLWJveCBzaG9ydGx5IGFmdGVyIEhUVFAgcmVzcG9uc2UgZmluaXNo
ZXMgZmx1c2hpbmcuCgogICAgV2hlbiBhbiBhZG1pbmlzdHJhdG9yIGFjY2Vzc2VzIHRoZSB3ZWIg
Y29uc29sZSB0aHJvdWdoIHRoZSBWUFMncyBvd24gcHJveHksCiAgICByZWxvYWRpbmcgc2luZy1i
b3ggc3luY2hyb25vdXNseSBpbnNpZGUgYSB3cml0ZSBoYW5kbGVyIGRyb3BzIHRoZSBpbi1mbGln
aHQKICAgIEhUVFAgcmVzcG9uc2UgYW5kIGNhdXNlcyB0aGUgYnJvd3Nlci9wcm94eSB0byB0cmFu
c3BhcmVudGx5IHJlcGxheSBQT1NUL0RFTEVURQogICAgcmVxdWVzdHMgKG1hbmlmZXN0aW5nIGFz
IHNwdXJpb3VzIDQwOS80MDQgZXJyb3JzKS4KICAgICIiIgogICAgZ2xvYmFsIF9yZWxvYWRfdGlt
ZXIKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuCgogICAgZGVmIF9ydW5fcmVsb2FkKCkg
LT4gTm9uZToKICAgICAgICBnbG9iYWwgX3JlbG9hZF90aW1lcgogICAgICAgIHdpdGggX3JlbG9h
ZF90aW1lcl9sb2NrOgogICAgICAgICAgICBfcmVsb2FkX3RpbWVyID0gTm9uZQogICAgICAgIHRy
eToKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHJlbG9h
ZF9zaW5nX2JveCgpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwoK
ICAgIHdpdGggX3JlbG9hZF90aW1lcl9sb2NrOgogICAgICAgIGlmIF9yZWxvYWRfdGltZXIgaXMg
bm90IE5vbmU6CiAgICAgICAgICAgIF9yZWxvYWRfdGltZXIuY2FuY2VsKCkKICAgICAgICB0aW1l
ciA9IHRocmVhZGluZy5UaW1lcihkZWxheV9zZWNvbmRzLCBfcnVuX3JlbG9hZCkKICAgICAgICB0
aW1lci5kYWVtb24gPSBUcnVlCiAgICAgICAgX3JlbG9hZF90aW1lciA9IHRpbWVyCiAgICAgICAg
dGltZXIuc3RhcnQoKQoKCmRlZiB2YWxpZGF0ZV9hbmRfcmVsb2FkKCkgLT4gTm9uZToKICAgIGlm
IERSWV9SVU46CiAgICAgICAgcmV0dXJuCiAgICByZXN1bHQgPSBydW4oW3N0cihTSU5HX0JPWCks
ICJjaGVjayIsICItQyIsIHN0cihDT05GX0RJUildLCBjaGVjaz1GYWxzZSwgY2FwdHVyZT1UcnVl
KQogICAgaWYgcmVzdWx0LnJldHVybmNvZGUgIT0gMDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoZiJzaW5nLWJveCDphY3nva7mo4Dmn6XlpLHotKXvvJpcbntyZXN1bHQuc3RkZXJyLnN0cmlw
KCl9IikKICAgIGlmIGdldGF0dHIoX3JlbG9hZF9sb2NhbCwgImRlZmVyIiwgRmFsc2UpOgogICAg
ICAgIF9yZWxvYWRfbG9jYWwucGVuZGluZyA9IFRydWUKICAgICAgICByZXR1cm4KICAgIHJlbG9h
ZF9zaW5nX2JveCgpCgoKZGVmIGFwcGx5X3J1bnRpbWUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCByZW1vdmVkX3BvcnRzOiBsaXN0W2ludF0gfCBOb25lID0gTm9uZSkgLT4gTm9uZToKICAgIGVu
c3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICByZW5kZXJfaW5ib3VuZHMoY29ubikKICAgIHJlbmRl
cl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICB2YWxpZGF0ZV9hbmRfcmVsb2FkKCkKICAgIGZvciBw
b3J0IGluIHJlbW92ZWRfcG9ydHMgb3IgW106CiAgICAgICAgZmlyZXdhbGxfY2xvc2UocG9ydCkK
ICAgIGZvciByb3cgaW4gYWN0aXZlX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVz
ZXJfcG9ydHMocm93KToKICAgICAgICAgICAgZmlyZXdhbGxfb3Blbihwb3J0KQogICAgc3luY19j
b3VudGVyX3J1bGVzKGNvbm4pCiAgICBzeW5jX3Fvc19hbmRfdGNfbGltaXRzKGNvbm4pCgoKZGVm
IGdldF91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdXNlcm5hbWU6IHN0cikgLT4gc3Fs
aXRlMy5Sb3c6CiAgICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hF
UkUgdXNlcm5hbWU9PyIsICh1c2VybmFtZSwpKS5mZXRjaG9uZSgpCiAgICBpZiByb3cgaXMgTm9u
ZToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjmiLfkuI3lrZjlnKjvvJp7dXNlcm5h
bWV9IikKICAgIHJldHVybiByb3cKCgpkZWYgdXNlcl9saW5rKHJvdzogc3FsaXRlMy5Sb3cpIC0+
IHN0cjoKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0vdXNlci97cm93Wyd0
b2tlbiddfS9jbGFzaC1jYW1wdXMtZnJlZSIKCgpBRE1JTl9MT0dJTl9UVExfU0VDT05EUyA9IDMw
MApBRE1JTl9TRVNTSU9OX1RUTF9TRUNPTkRTID0gMzAgKiA4NjQwMApBRE1JTl9TRVNTSU9OX0NP
T0tJRSA9ICJzYl9hZG1pbl9zZXNzaW9uIgoKCmRlZiBhZG1pbl9wYWdlX2xpbmsoX3Jvdzogc3Fs
aXRlMy5Sb3cgfCBOb25lID0gTm9uZSkgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlwdGlv
bl9iYXNlX3VybCgpfS9hZG1pbiIKCgpkZWYgY3JlYXRlX2FkbWluX2xvZ2luX3Rva2VuKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbiwgdHRsX3NlY29uZHM6IGludCA9IEFETUlOX0xPR0lOX1RUTF9T
RUNPTkRTKSAtPiBzdHI6CiAgICBub3dfdHMgPSBpbnQodGltZS50aW1lKCkpCiAgICBjb25uLmV4
ZWN1dGUoIkRFTEVURSBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSBleHBpcmVzX2F0IDw9
ID8iLCAobm93X3RzLCkpCiAgICB0b2tlbiA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29u
bi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBhZG1pbl9sb2dpbl90b2tlbnModG9rZW4s
IGV4cGlyZXNfYXQsIGNyZWF0ZWRfYXQpIFZBTFVFUyAoPywgPywgPykiLAogICAgICAgICh0b2tl
biwgbm93X3RzICsgdHRsX3NlY29uZHMsIG5vd19pc28oKSksCiAgICApCiAgICBjb25uLmNvbW1p
dCgpCiAgICByZXR1cm4gdG9rZW4KCgpkZWYgY29uc3VtZV9hZG1pbl9sb2dpbl90b2tlbihjb25u
OiBzcWxpdGUzLkNvbm5lY3Rpb24sIHRva2VuOiBzdHIpIC0+IHN0ciB8IE5vbmU6CiAgICBpZiBu
b3QgVE9LRU5fUkUuZnVsbG1hdGNoKHRva2VuKToKICAgICAgICByZXR1cm4gTm9uZQogICAgbm93
X3RzID0gaW50KHRpbWUudGltZSgpKQogICAgY29ubi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1p
bl9sb2dpbl90b2tlbnMgV0hFUkUgZXhwaXJlc19hdCA8PSA/IiwgKG5vd190cywpKQogICAgY29u
bi5leGVjdXRlKCJERUxFVEUgRlJPTSBhZG1pbl9zZXNzaW9ucyBXSEVSRSBleHBpcmVzX2F0IDw9
ID8iLCAobm93X3RzLCkpCiAgICByb3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB0
b2tlbiBGUk9NIGFkbWluX2xvZ2luX3Rva2VucyBXSEVSRSB0b2tlbj0/IEFORCBleHBpcmVzX2F0
ID4gPyIsCiAgICAgICAgKHRva2VuLCBub3dfdHMpLAogICAgKS5mZXRjaG9uZSgpCiAgICBpZiBy
b3cgaXMgTm9uZToKICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgcmV0dXJuIE5vbmUKICAg
IGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gYWRtaW5fbG9naW5fdG9rZW5zIFdIRVJFIHRva2Vu
PT8iLCAodG9rZW4sKSkKICAgIHNlc3Npb25faWQgPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAg
IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5TRVJUIElOVE8gYWRtaW5fc2Vzc2lvbnMoc2Vzc2lv
bl9pZCwgZXhwaXJlc19hdCwgY3JlYXRlZF9hdCkgVkFMVUVTICg/LCA/LCA/KSIsCiAgICAgICAg
KHNlc3Npb25faWQsIG5vd190cyArIEFETUlOX1NFU1NJT05fVFRMX1NFQ09ORFMsIG5vd19pc28o
KSksCiAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICByZXR1cm4gc2Vzc2lvbl9pZAoKCmRlZiBp
c192YWxpZF9hZG1pbl9zZXNzaW9uKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgc2Vzc2lvbl9p
ZDogc3RyKSAtPiBib29sOgogICAgaWYgbm90IHNlc3Npb25faWQgb3Igbm90IFRPS0VOX1JFLmZ1
bGxtYXRjaChzZXNzaW9uX2lkKToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIG5vd190cyA9IGlu
dCh0aW1lLnRpbWUoKSkKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAgICAgICAiU0VMRUNUIDEg
RlJPTSBhZG1pbl9zZXNzaW9ucyBXSEVSRSBzZXNzaW9uX2lkPT8gQU5EIGV4cGlyZXNfYXQgPiA/
IiwKICAgICAgICAoc2Vzc2lvbl9pZCwgbm93X3RzKSwKICAgICkuZmV0Y2hvbmUoKQogICAgcmV0
dXJuIHJvdyBpcyBub3QgTm9uZQoKCmRlZiByZXZva2VfYWRtaW5fc2Vzc2lvbihjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIHNlc3Npb25faWQ6IHN0cikgLT4gTm9uZToKICAgIGlmIHNlc3Npb25f
aWQgYW5kIFRPS0VOX1JFLmZ1bGxtYXRjaChzZXNzaW9uX2lkKToKICAgICAgICBjb25uLmV4ZWN1
dGUoIkRFTEVURSBGUk9NIGFkbWluX3Nlc3Npb25zIFdIRVJFIHNlc3Npb25faWQ9PyIsIChzZXNz
aW9uX2lkLCkpCiAgICAgICAgY29ubi5jb21taXQoKQoKCmRlZiBhZG1pbl9sb2dpbl9saW5rKGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3RyOgogICAgdG9rZW4gPSBjcmVhdGVfYWRtaW5f
bG9naW5fdG9rZW4oY29ubikKICAgIHJldHVybiBmIntzdWJzY3JpcHRpb25fYmFzZV91cmwoKX0v
YWRtaW4vbG9naW4ve3Rva2VufSIKCgpkZWYgY21kX2xvZ2luX3VybChjb25uOiBzcWxpdGUzLkNv
bm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICByb3cgPSBj
b25uLmV4ZWN1dGUoIlNFTEVDVCB1c2VybmFtZSBGUk9NIHVzZXJzIFdIRVJFIGlzX2FkbWluPTEg
T1JERVIgQlkgaWQgTElNSVQgMSIpLmZldGNob25lKCkKICAgIGlmIHJvdyBpcyBOb25lOgogICAg
ICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5bCa5pyq5Yib5bu6566h55CG5ZGY6LSm5Y+377yM6K+3
5YWI6L+Q6KGMIHNiLXVzZXIgYWRkIGFkbWluIDDjgIIiKQogICAgbG9naW5fdXJsID0gYWRtaW5f
bG9naW5fbGluayhjb25uKQogICAgcHJpbnQoZiLkuIDmrKHmgKfnmbvlvZXpk77mjqXvvIg1IOWI
humSn+WGheacieaViO+8jOeCueWHu+S4gOasoeWNs+S9nOW6n++8ie+8mntsb2dpbl91cmx9IikK
ICAgIHByaW50KGYi55m75b2V5oiQ5Yqf5ZCO5Zu65a6a6K6/6Zeu5Zyw5Z2A77yIMzAg5aSp5YWN
5a+G77yJ77yae2FkbWluX3BhZ2VfbGluaygpfSIpCgoKZGVmIGNtZF9pbml0KGNvbm46IHNxbGl0
ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGZp
bmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIGJhc2VfcHJveHlfbGluZXMoKQogICAgc3Vic2NyaXB0
aW9uX2Jhc2VfdXJsKCkKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICBsb2NrX2Jhc2Vf
aHkyX2luYm91bmQoKQogICAgbG9ja19iYXNlX3R1aWNfaW5ib3VuZCgpCiAgICBpZiBub3QgRFJZ
X1JVTiBhbmQgbm90IGNvbW1hbmRfZXhpc3RzKCJpcHRhYmxlcy1zYXZlIik6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKCLmnKrmib7liLAgaXB0YWJsZXMtc2F2Ze+8jOaXoOazlei/m+ihjOaM
ieeUqOaIt+a1gemHj+e7n+iuoeOAgiIpCiAgICBVU0VSU19ESVIubWtkaXIocGFyZW50cz1UcnVl
LCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoVVNFUlNfRElSLCAwbzcwMCkKICAgIGlmIGFs
bF91c2Vycyhjb25uKToKICAgICAgICByZW5kZXJfaW5ib3VuZHMoY29ubikKICAgICAgICByZW5k
ZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNlcnMoY29ubik6
CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAgICBmaXJld2Fs
bF9vcGVuKHBvcnQpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHN5bmNfcW9zX2Fu
ZF90Y19saW1pdHMoY29ubikKICAgIHZhbGlkYXRlX2FuZF9yZWxvYWQoKQogICAgcHJpbnQoZiLl
pJrnlKjmiLfmlbDmja7lupPlt7LlsLHnu6rvvJp7REJfUEFUSH0iKQoKCmRlZiBjbWRfYWRkKGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25l
OgogICAgaWYgbm90IFVTRVJOQU1FX1JFLmZ1bGxtYXRjaChhcmdzLnVzZXJuYW1lKToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIueUqOaIt+WQjeWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWt
l+OAgeS4i+WIkue6v+WSjOi/nuWtl+espu+8jOmVv+W6piAxLTMy44CCIikKICAgIGNvbGxlY3Rf
dXNhZ2UoY29ubikKICAgIGlzX2FkbWluID0gMSBpZiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBDT1VO
VCgqKSBGUk9NIHVzZXJzIikuZmV0Y2hvbmUoKVswXSA9PSAwIGVsc2UgMAogICAgbm90ZSA9IHBh
cnNlX25vdGUoZ2V0YXR0cihhcmdzLCAibm90ZSIsICIiKSkKICAgIGlmIGlzX2FkbWluIGFuZCBu
b3Qgbm90ZToKICAgICAgICBub3RlID0gIueuoeeQhuWRmCIKICAgIGV4cGlyZXNfYXQgPSAiIiBp
ZiBpc19hZG1pbiBlbHNlIHBhcnNlX2V4cGlyZXNfYXQoZ2V0YXR0cihhcmdzLCAiZXhwaXJlc19h
dCIsICIiKSkKICAgIHN1Yl9tb2RlID0gcGFyc2Vfc3ViX21vZGUoZ2V0YXR0cihhcmdzLCAic3Vi
X21vZGUiLCAiY2FtcHVzIikpCiAgICBpZiBpc19hZG1pbjoKICAgICAgICBwcmlvcml0eSA9ICJh
ZG1pbiIKICAgICAgICBhc3NpZ25lZF9pcHM6IGxpc3Rbc3RyXSA9IFtdCiAgICAgICAgZG93bl9t
YnBzID0gMAogICAgICAgIHVwX21icHMgPSAwCiAgICBlbHNlOgogICAgICAgIHByaW9yaXR5ID0g
cGFyc2VfcHJpb3JpdHkoZ2V0YXR0cihhcmdzLCAicHJpb3JpdHkiLCAic3RhbmRhcmQiKSwgaXNf
YWRtaW49RmFsc2UpCiAgICAgICAgYXNzaWduZWRfaXBzID0gcGFyc2VfYXNzaWduZWRfaXBzKAog
ICAgICAgICAgICBnZXRhdHRyKGFyZ3MsICJhc3NpZ25lZF9pcHMiLCBbXSksCiAgICAgICAgICAg
IHZhbGlkYXRlX2F2YWlsYWJsZT1ib29sKGdldGF0dHIoYXJncywgInZhbGlkYXRlX2Fzc2lnbmVk
X2lwcyIsIEZhbHNlKSksCiAgICAgICAgKQogICAgICAgIGRvd25fbWJwcyA9IHBhcnNlX3NwZWVk
X21icHMoZ2V0YXR0cihhcmdzLCAiZG93bl9tYnBzIiwgMCksICLkuIvovb3kuIrpmZAiKQogICAg
ICAgIHVwX21icHMgPSBwYXJzZV9zcGVlZF9tYnBzKGdldGF0dHIoYXJncywgInVwX21icHMiLCAw
KSwgIuS4iuS8oOS4iumZkCIpCiAgICBlbmFibGVkID0gMCBpZiAobm90IGlzX2FkbWluIGFuZCBl
eHBpcmVzX2F0IGFuZCB0b2RheV9jbl9zdHIoKSA+IGV4cGlyZXNfYXQpIGVsc2UgMQogICAgZGlz
YWJsZWRfcmVhc29uID0gImV4cGlyZWQiIGlmIGVuYWJsZWQgPT0gMCBlbHNlICIiCiAgICBzdGFt
cCA9IG5vd19pc28oKQogICAgdHJ5OgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAg
IiIiSU5TRVJUIElOVE8gdXNlcnMKICAgICAgICAgICAgICAgKHVzZXJuYW1lLGlzX2FkbWluLHRv
a2VuLHBhc3N3b3JkLHBvcnQscXVvdGFfYnl0ZXMsZW5hYmxlZCxkaXNhYmxlZF9yZWFzb24sCiAg
ICAgICAgICAgICAgICBub3RlLGV4cGlyZXNfYXQsc3ViX21vZGUsYXNzaWduZWRfaXBzLGRvd25f
bWJwcyx1cF9tYnBzLHByaW9yaXR5LGNyZWF0ZWRfYXQsdXBkYXRlZF9hdCkKICAgICAgICAgICAg
ICAgVkFMVUVTICg/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8pIiIiLAogICAgICAg
ICAgICAoCiAgICAgICAgICAgICAgICBhcmdzLnVzZXJuYW1lLAogICAgICAgICAgICAgICAgaXNf
YWRtaW4sCiAgICAgICAgICAgICAgICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAg
ICAgICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAgICAgICBhbGxvY2F0ZV9wb3J0
KGNvbm4pLAogICAgICAgICAgICAgICAgMCBpZiBpc19hZG1pbiBlbHNlIHBhcnNlX3F1b3RhX2di
KGFyZ3MucXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgZW5hYmxlZCwKICAgICAgICAgICAgICAg
IGRpc2FibGVkX3JlYXNvbiwKICAgICAgICAgICAgICAgIG5vdGUsCiAgICAgICAgICAgICAgICBl
eHBpcmVzX2F0LAogICAgICAgICAgICAgICAgc3ViX21vZGUsCiAgICAgICAgICAgICAgICBqc29u
LmR1bXBzKGFzc2lnbmVkX2lwcywgc2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwKICAgICAgICAgICAg
ICAgIGRvd25fbWJwcywKICAgICAgICAgICAgICAgIHVwX21icHMsCiAgICAgICAgICAgICAgICBw
cmlvcml0eSwKICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAgICAgICAgc3RhbXAsCiAg
ICAgICAgICAgICksCiAgICAgICAgKQogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIGV4Y2VwdCBz
cWxpdGUzLkludGVncml0eUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
ZiLnlKjmiLflt7LlrZjlnKjmiJbpmo/mnLrlh63mja7lj5HnlJ/lhrLnqoHvvJp7YXJncy51c2Vy
bmFtZX0iKSBmcm9tIGV4YwogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcm93ID0gZ2V0X3Vz
ZXIoY29ubiwgYXJncy51c2VybmFtZSkKICAgIHByaW50KGYi55So5oi377yae3Jvd1sndXNlcm5h
bWUnXX0gKHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn5pmu6YCa55So5oi3
J30pIikKICAgIHByaW50KGYiSHlzdGVyaWEyIOerr+WPo++8mntyb3dbJ3BvcnQnXX0vdWRwIikK
ICAgIGlmIHJvd1sidHVpY19wb3J0Il06CiAgICAgICAgcHJpbnQoZiJUVUlDIOerr+WPo++8mnty
b3dbJ3R1aWNfcG9ydCddfS91ZHAiKQogICAgICAgIHByaW50KGYiVFVJQyBVVUlE77yae3R1aWNf
dXVpZChyb3cpfSIpCiAgICBwcmludChmIuWNj+iuruWvhuegge+8mntyb3dbJ3Bhc3N3b3JkJ119
IikKICAgIHByaW50KGYi6aKd5bqm77yaeyfkuI3pmZDph48nIGlmIHJvd1sncXVvdGFfYnl0ZXMn
XSA9PSAwIGVsc2UgZm10X2diKHJvd1sncXVvdGFfYnl0ZXMnXSl9IikKICAgIHByaW50KGYi6K6i
6ZiF77yae3VzZXJfbGluayhyb3cpfSIpCiAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAg
cHJpbnQoZiLnrqHnkIbnvZHpobXvvIgzMOWkqeWFjeWvhuWbuuWumuWcsOWdgO+8ie+8mnthZG1p
bl9wYWdlX2xpbmsocm93KX0iKQogICAgICAgIHByaW50KGYi6aaW5qyh5LiA5qyh5oCn55m75b2V
6ZO+5o6l77yINeWIhumSn+acieaViO+8ie+8mnthZG1pbl9sb2dpbl9saW5rKGNvbm4pfSIpCgoK
ZGVmIHByaW50X3VzZXIocm93OiBzcWxpdGUzLlJvdywgKiwgaW5jbHVkZV9zZWNyZXQ6IGJvb2wg
PSBGYWxzZSkgLT4gTm9uZToKICAgIHVzZWQgPSByb3dbInVwbG9hZF9ieXRlcyJdICsgcm93WyJk
b3dubG9hZF9ieXRlcyJdCiAgICBxdW90YSA9ICLkuI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0
ZXMiXSA9PSAwIGVsc2UgZm10X2diKHJvd1sicXVvdGFfYnl0ZXMiXSkKICAgIHJlbWFpbmluZyA9
ICLkuI3pmZDph48iIGlmIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwIGVsc2UgZm10X2diKG1heChy
b3dbInF1b3RhX2J5dGVzIl0gLSB1c2VkLCAwKSkKICAgIHN0YXRlID0gIuWQr+eUqCIKICAgIGlm
IG5vdCByb3dbImVuYWJsZWQiXToKICAgICAgICBzdGF0ZSA9ICLlgZznlKgiCiAgICBlbGlmIHJv
d1sicXVvdGFfYnl0ZXMiXSBhbmQgdXNlZCA+PSByb3dbInF1b3RhX2J5dGVzIl06CiAgICAgICAg
c3RhdGUgPSAi5bey6LaF6aKd77yI5LuF5o+Q56S677yJIgogICAgcHJvdG9jb2xfcG9ydHMgPSBm
Ikh5c3RlcmlhMiB7cm93Wydwb3J0J119IgogICAgaWYgcm93WyJ0dWljX3BvcnQiXSBhbmQgZmlu
ZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAgICAgICAgcHJvdG9jb2xfcG9ydHMg
Kz0gZiIgLyBUVUlDIHtyb3dbJ3R1aWNfcG9ydCddfSIKICAgIHByaW50KAogICAgICAgIGYie3Jv
d1snaWQnXTo+M30gIHtyb3dbJ3VzZXJuYW1lJ106PDE2fSAgeyfnrqHnkIblkZgnIGlmIHJvd1sn
aXNfYWRtaW4nXSBlbHNlICfnlKjmiLcnOjw0fSAgIgogICAgICAgIGYie3N0YXRlOjwxMn0gIOer
r+WPoyB7cHJvdG9jb2xfcG9ydHN9ICDkuIrkvKAge2ZtdF9nYihyb3dbJ3VwbG9hZF9ieXRlcydd
KX0gICIKICAgICAgICBmIuS4i+i9vSB7Zm10X2diKHJvd1snZG93bmxvYWRfYnl0ZXMnXSl9ICDl
t7LnlKgge2ZtdF9nYih1c2VkKX0gIOWPr+eUqCB7cmVtYWluaW5nfSAg6ZmQ6aKdIHtxdW90YX0i
CiAgICApCiAgICBpZiBpbmNsdWRlX3NlY3JldDoKICAgICAgICBwcmludChmIiAgICAg5Y2P6K6u
5a+G56CB77yae3Jvd1sncGFzc3dvcmQnXX0iKQogICAgICAgIGlmIHJvd1sidHVpY19wb3J0Il0g
YW5kIGZpbmRfYmFzZV90dWljX2NvbmZpZygpIGlzIG5vdCBOb25lOgogICAgICAgICAgICBwcmlu
dChmIiAgICAgVFVJQyBVVUlE77yae3R1aWNfdXVpZChyb3cpfSIpCiAgICAgICAgcHJpbnQoZiIg
ICAgIOiuoumYhe+8mnt1c2VyX2xpbmsocm93KX0iKQogICAgICAgIGlmIHJvd1siaXNfYWRtaW4i
XToKICAgICAgICAgICAgcHJpbnQoZiIgICAgIOeuoeeQhue9kemhte+8iDMw5aSp5YWN5a+G5Zu6
5a6a5Zyw5Z2A77yJ77yae2FkbWluX3BhZ2VfbGluayhyb3cpfSIpCiAgICAgICAgICAgIHByaW50
KCIgICAgIOiOt+WPluS4gOasoeaAp+eZu+W9lemTvuaOpe+8mnNiLXVzZXIgbG9naW4tdXJsIikK
CgpkZWYgY21kX2xpc3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBfYXJnczogYXJncGFyc2Uu
TmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uKQogICAgcm93cyA9IGFs
bF91c2Vycyhjb25uKQogICAgaWYgbm90IHJvd3M6CiAgICAgICAgcHJpbnQoIui/mOayoeacieeU
qOaIt+OAguesrOS4gOS4quWIm+W7uueahOeUqOaIt+WwhuaIkOS4uueuoeeQhuWRmOOAgiIpCiAg
ICAgICAgcmV0dXJuCiAgICBmb3Igcm93IGluIHJvd3M6CiAgICAgICAgcHJpbnRfdXNlcihyb3cp
CiAgICB0b3RhbF91cCA9IHN1bShyb3dbInVwbG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93cykK
ICAgIHRvdGFsX2Rvd24gPSBzdW0ocm93WyJkb3dubG9hZF9ieXRlcyJdIGZvciByb3cgaW4gcm93
cykKICAgIHByaW50KGYi5oC76K6h77ya55So5oi3IHtsZW4ocm93cyl977yM5LiK5LygIHtmbXRf
Z2IodG90YWxfdXApfe+8jOS4i+i9vSB7Zm10X2diKHRvdGFsX2Rvd24pfe+8jOW3sueUqCB7Zm10
X2diKHRvdGFsX3VwICsgdG90YWxfZG93bil9IikKCgpkZWYgY21kX3Nob3coY29ubjogc3FsaXRl
My5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xs
ZWN0X3VzYWdlKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5h
bWUpLCBpbmNsdWRlX3NlY3JldD1UcnVlKQoKCmRlZiBjbWRfcXVvdGEoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0
X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3Mu
dXNlcm5hbWUpCiAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3F1b3RhX2diKGFyZ3MucXVvdGFfZ2Ip
CiAgICBjb25uLmV4ZWN1dGUoIlVQREFURSB1c2VycyBTRVQgcXVvdGFfYnl0ZXM9Pyx1cGRhdGVk
X2F0PT8gV0hFUkUgaWQ9PyIsIChxdW90YV9ieXRlcywgbm93X2lzbygpLCByb3dbImlkIl0pKQog
ICAgY29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5h
bWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwgdXBkYXRlZCk6CiAgICAgICAgYXBw
bHlfcnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3Zl
ZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgIGlmIHBvbGljeV9j
aGFuZ2VkOgogICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVt
b3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIHJlbmRlcl9zdWJz
Y3JpcHRpb25zKGNvbm4pCiAgICBwcmludF91c2VyKGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5h
bWUpKQoKCmRlZiBjbWRfcmVzZXQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdw
YXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1G
YWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBjb25uLmV4
ZWN1dGUoCiAgICAgICAgIiIiVVBEQVRFIHVzZXJzIFNFVCB1cGxvYWRfYnl0ZXM9MCxkb3dubG9h
ZF9ieXRlcz0wLAogICAgICAgICAgIGxhc3RfdXBsb2FkX2NvdW50ZXI9MCxsYXN0X2Rvd25sb2Fk
X2NvdW50ZXI9MCx1cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIiIiwKICAgICAgICAobm93X2lzbygp
LCByb3dbImlkIl0pLAogICAgKQogICAgY29ubi5jb21taXQoKQogICAgdXBkYXRlZCA9IGdldF91
c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICBpZiBtYXliZV9yZWNvdmVyX3VzZXIoY29ubiwg
dXBkYXRlZCk6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgZWxzZToKICAgICAgICBz
eW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25u
KQogICAgcHJpbnQoZiLlt7LmuIXpm7bnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOeahOS4iuS8oOWS
jOS4i+i9vee0r+iuoea1gemHj+OAgiIpCgoKZGVmIGNtZF90b2dnbGUoY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsIGVuYWJsZWQ6IGJvb2wpIC0+IE5v
bmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91
c2VyKGNvbm4sIGFyZ3MudXNlcm5hbWUpCiAgICByZWFzb24gPSAiIiBpZiBlbmFibGVkIGVsc2Ug
Im1hbnVhbCIKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCBlbmFi
bGVkPT8sZGlzYWJsZWRfcmVhc29uPT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAg
ICgxIGlmIGVuYWJsZWQgZWxzZSAwLCByZWFzb24sIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAg
ICkKICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0
cz1Ob25lIGlmIGVuYWJsZWQgZWxzZSB1c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFsZV90dWlj
PVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3snsn5ZCv55SoJyBp
ZiBlbmFibGVkIGVsc2UgJ+WBnOeUqCd944CCIikKCgpkZWYgY21kX2RlbGV0ZShjb25uOiBzcWxp
dGUzLkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGlm
IG5vdCBhcmdzLnllczoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuWIoOmZpOeUqOaIt+S8
muS9v+WFtuWHreaNruWSjOiuoumYheWkseaViO+8m+ivt+i/veWKoCAtLXllcyDnoa7orqTjgIIi
KQogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNl
cihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgIHN1
Y2Nlc3NvciA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgaWQ8Pj8g
T1JERVIgQlkgaWQgTElNSVQgMSIsIChyb3dbImlkIl0sKSkuZmV0Y2hvbmUoKQogICAgICAgIGlm
IHN1Y2Nlc3NvciBpcyBub3QgTm9uZToKICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAg
ICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgaXNfYWRtaW49MSxwcmlvcml0eT0nYWRtaW4nLGV4
cGlyZXNfYXQ9JycsZG93bl9tYnBzPTAsdXBfbWJwcz0wLGFzc2lnbmVkX2lwcz0nW10nLHVwZGF0
ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgIChub3dfaXNvKCksIHN1Y2Nlc3Nv
clsiaWQiXSksCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhlY3V0ZSgiREVMRVRFIEZST00gdXNl
cnMgV0hFUkUgaWQ9PyIsIChyb3dbImlkIl0sKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIGFwcGx5
X3J1bnRpbWUoY29ubiwgcmVtb3ZlZF9wb3J0cz11c2VyX3BvcnRzKHJvdywgaW5jbHVkZV9zdGFs
ZV90dWljPVRydWUpKQogICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9IOW3suWIoOmZ
pOOAgiIpCgoKZGVmIGNtZF9yb3RhdGUoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBh
cmdwYXJzZS5OYW1lc3BhY2UsIGZpZWxkOiBzdHIpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdl
KGNvbm4sIHJlbmRlcj1GYWxzZSkKICAgIHJvdyA9IGdldF91c2VyKGNvbm4sIGFyZ3MudXNlcm5h
bWUpCiAgICB2YWx1ZSA9IHNlY3JldHMudG9rZW5faGV4KDMyKQogICAgY29ubi5leGVjdXRlKGYi
VVBEQVRFIHVzZXJzIFNFVCB7ZmllbGR9PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLCAodmFs
dWUsIG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAgIGNvbm4uY29tbWl0KCkKICAgIGlmIGZpZWxk
ID09ICJwYXNzd29yZCI6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uKQogICAgICAgIHByaW50
KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoQgSHlzdGVyaWEyL1RVSUMg5a+G56CB5bey6L2u
5o2i77yM5pen6IqC54K556uL5Y2z5aSx5pWI44CCIikKICAgIGVsc2U6CiAgICAgICAgcmVuZGVy
X3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICBwcmludChmIueUqOaItyB7YXJncy51c2VybmFt
ZX0g55qE6K6i6ZiF5Luk54mM5bey6L2u5o2i77yM5pen6K6i6ZiFIFVSTCDnq4vljbPlpLHmlYjj
gIIiKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKSwgaW5jbHVk
ZV9zZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX2NvbGxlY3QoY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCBfYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShj
b25uKQoKCmRlZiBjbWRfcmVuZGVyKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFy
Z3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVy
PUZhbHNlKQogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcHJpbnQoIueUqOaIt+mFjee9ruOA
geiuoumYheOAgeerr+WPo+WSjOiuoeaVsOinhOWImeW3sumHjeaWsOeUn+aIkOOAgiIpCgoKZGVm
IGNtZF9jbGVhbnVwKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5h
bWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQog
ICAgZm9yIHJvdyBpbiBhbGxfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9w
b3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1UcnVlKToKICAgICAgICAgICAgZmlyZXdhbGxf
Y2xvc2UocG9ydCkKICAgIHJlbW92ZV9jb3VudGVyX3J1bGVzKCkKICAgIHJlbW92ZV90dWljX3Rj
X2xpbWl0cygpCgoKZGVmIG1lYXN1cmVfc3BlZWRzKAogICAgcm93czogbGlzdFtzcWxpdGUzLlJv
d10sIG5vdzogZmxvYXQgfCBOb25lID0gTm9uZQopIC0+IHR1cGxlW2ludCB8IE5vbmUsIGRpY3Rb
aW50LCBpbnQgfCBOb25lXV06CiAgICAiIiJCeXRlcyBwZXIgc2Vjb25kIG9mIHVwbG9hZCBwbHVz
IGRvd25sb2FkIHNpbmNlIHRoZSBwcmV2aW91cyBzYW1wbGUuIiIiCiAgICBnbG9iYWwgX3NwZWVk
X3NhbXBsZQogICAgbW9tZW50ID0gdGltZS5tb25vdG9uaWMoKSBpZiBub3cgaXMgTm9uZSBlbHNl
IG5vdwogICAgY3VycmVudCA9IHsKICAgICAgICBpbnQocm93WyJpZCJdKTogaW50KHJvd1sidXBs
b2FkX2J5dGVzIl0pICsgaW50KHJvd1siZG93bmxvYWRfYnl0ZXMiXSkgZm9yIHJvdyBpbiByb3dz
CiAgICB9CiAgICBwZXJfdXNlcjogZGljdFtpbnQsIGludCB8IE5vbmVdID0ge3VzZXJfaWQ6IE5v
bmUgZm9yIHVzZXJfaWQgaW4gY3VycmVudH0KICAgIHRvdGFsOiBpbnQgfCBOb25lID0gTm9uZQog
ICAgaWYgX3NwZWVkX3NhbXBsZSBpcyBub3QgTm9uZToKICAgICAgICBwcmV2aW91c19hdCwgcHJl
dmlvdXMgPSBfc3BlZWRfc2FtcGxlCiAgICAgICAgZWxhcHNlZCA9IG1vbWVudCAtIHByZXZpb3Vz
X2F0CiAgICAgICAgY29tbW9uID0gW3VzZXJfaWQgZm9yIHVzZXJfaWQgaW4gY3VycmVudCBpZiB1
c2VyX2lkIGluIHByZXZpb3VzXQogICAgICAgIGlmIGVsYXBzZWQgPj0gMC4yIGFuZCBjb21tb246
CiAgICAgICAgICAgIGRlbHRhcyA9IFttYXgoMCwgY3VycmVudFt1c2VyX2lkXSAtIHByZXZpb3Vz
W3VzZXJfaWRdKSBmb3IgdXNlcl9pZCBpbiBjb21tb25dCiAgICAgICAgICAgIHRvdGFsID0gaW50
KHN1bShkZWx0YXMpIC8gZWxhcHNlZCkKICAgICAgICAgICAgZm9yIHVzZXJfaWQsIGRlbHRhIGlu
IHppcChjb21tb24sIGRlbHRhcyk6CiAgICAgICAgICAgICAgICBwZXJfdXNlclt1c2VyX2lkXSA9
IGludChkZWx0YSAvIGVsYXBzZWQpCiAgICBfc3BlZWRfc2FtcGxlID0gKG1vbWVudCwgY3VycmVu
dCkKICAgIHJldHVybiB0b3RhbCwgcGVyX3VzZXIKCgpkZWYgcmVhZF9zaW5nX2JveF9zdGF0dXMo
KSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlmIERSWV9SVU46CiAgICAgICAgcmV0dXJuIHsi
YWN0aXZlX3N0YXRlIjogImRyeS1ydW4iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxh
YmxlIjogRmFsc2V9CiAgICBpZiBub3QgY29tbWFuZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAg
ICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1bmtub3duIiwgInVwdGltZV9zZWNvbmRzIjog
Tm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAgcmVzdWx0ID0gcnVuKAogICAgICAgIFsKICAg
ICAgICAgICAgInN5c3RlbWN0bCIsCiAgICAgICAgICAgICJzaG93IiwKICAgICAgICAgICAgIi1w
IiwKICAgICAgICAgICAgIkFjdGl2ZVN0YXRlIiwKICAgICAgICAgICAgIi1wIiwKICAgICAgICAg
ICAgIkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3RvbmljIiwKICAgICAgICAgICAgInNpbmctYm94
IiwKICAgICAgICBdLAogICAgICAgIGNoZWNrPUZhbHNlLAogICAgICAgIGNhcHR1cmU9VHJ1ZSwK
ICAgICkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgcmV0dXJuIHsiYWN0
aXZlX3N0YXRlIjogInVua25vd24iLCAidXB0aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxl
IjogRmFsc2V9CiAgICBwcm9wczogZGljdFtzdHIsIHN0cl0gPSB7fQogICAgZm9yIGxpbmUgaW4g
cmVzdWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYgIj0iIGluIGxpbmU6CiAgICAg
ICAgICAgIGssIHYgPSBsaW5lLnNwbGl0KCI9IiwgMSkKICAgICAgICAgICAgcHJvcHNbay5zdHJp
cCgpXSA9IHYuc3RyaXAoKQogICAgYWN0aXZlX3N0YXRlID0gcHJvcHMuZ2V0KCJBY3RpdmVTdGF0
ZSIsICJ1bmtub3duIikgb3IgInVua25vd24iCiAgICB1cHRpbWVfc2Vjb25kczogaW50IHwgTm9u
ZSA9IE5vbmUKICAgIHRyeToKICAgICAgICBlbnRlcl9tb25vX3VzID0gaW50KHByb3BzLmdldCgi
QWN0aXZlRW50ZXJUaW1lc3RhbXBNb25vdG9uaWMiLCAiMCIpIG9yICIwIikKICAgIGV4Y2VwdCBW
YWx1ZUVycm9yOgogICAgICAgIGVudGVyX21vbm9fdXMgPSAwCiAgICBpZiBhY3RpdmVfc3RhdGUg
PT0gImFjdGl2ZSIgYW5kIGVudGVyX21vbm9fdXMgPiAwOgogICAgICAgIHVwdGltZV9zZWNvbmRz
ID0gbWF4KDAsIGludCh0aW1lLm1vbm90b25pYygpIC0gZW50ZXJfbW9ub191cyAvIDFfMDAwXzAw
MCkpCiAgICByZXR1cm4gewogICAgICAgICJhY3RpdmVfc3RhdGUiOiBhY3RpdmVfc3RhdGUsCiAg
ICAgICAgInVwdGltZV9zZWNvbmRzIjogdXB0aW1lX3NlY29uZHMsCiAgICAgICAgImF2YWlsYWJs
ZSI6IFRydWUsCiAgICB9CgoKZGVmIHJlYWRfY3B1X3BlcmNlbnQoKSAtPiBmbG9hdCB8IE5vbmU6
CiAgICBnbG9iYWwgX2NwdV9zYW1wbGUKICAgIHRyeToKICAgICAgICB3aXRoIG9wZW4oIi9wcm9j
L3N0YXQiLCBlbmNvZGluZz0idXRmLTgiKSBhcyBmaDoKICAgICAgICAgICAgZmlyc3RfbGluZSA9
IGZoLnJlYWRsaW5lKCkKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCiAg
ICBwYXJ0cyA9IGZpcnN0X2xpbmUuc3BsaXQoKQogICAgaWYgbGVuKHBhcnRzKSA8IDUgb3IgcGFy
dHNbMF0gIT0gImNwdSI6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHRyeToKICAgICAgICBmaWVs
ZHMgPSBbaW50KHgpIGZvciB4IGluIHBhcnRzWzE6XV0KICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgog
ICAgICAgIHJldHVybiBOb25lCiAgICBpZGxlID0gZmllbGRzWzNdICsgKGZpZWxkc1s0XSBpZiBs
ZW4oZmllbGRzKSA+IDQgZWxzZSAwKQogICAgdG90YWwgPSBzdW0oZmllbGRzKQogICAgaWYgX2Nw
dV9zYW1wbGUgaXMgTm9uZToKICAgICAgICBfY3B1X3NhbXBsZSA9IChpZGxlLCB0b3RhbCkKICAg
ICAgICByZXR1cm4gTm9uZQogICAgcHJldl9pZGxlLCBwcmV2X3RvdGFsID0gX2NwdV9zYW1wbGUK
ICAgIF9jcHVfc2FtcGxlID0gKGlkbGUsIHRvdGFsKQogICAgdG90YWxfZGVsdGEgPSB0b3RhbCAt
IHByZXZfdG90YWwKICAgIGlkbGVfZGVsdGEgPSBpZGxlIC0gcHJldl9pZGxlCiAgICBpZiB0b3Rh
bF9kZWx0YSA8PSAwOgogICAgICAgIHJldHVybiBOb25lCiAgICBwY3QgPSBtYXgoMC4wLCBtaW4o
MTAwLjAsICgxLjAgLSBpZGxlX2RlbHRhIC8gdG90YWxfZGVsdGEpICogMTAwLjApKQogICAgcmV0
dXJuIHJvdW5kKHBjdCwgMSkKCgpkZWYgcmVhZF9tZW1vcnlfaW5mbygpIC0+IGRpY3Rbc3RyLCBv
YmplY3RdIHwgTm9uZToKICAgIHRyeToKICAgICAgICB0ZXh0ID0gUGF0aCgiL3Byb2MvbWVtaW5m
byIpLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgiKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAg
ICAgcmV0dXJuIE5vbmUKICAgIHZhbHVlczogZGljdFtzdHIsIGludF0gPSB7fQogICAgZm9yIGxp
bmUgaW4gdGV4dC5zcGxpdGxpbmVzKCk6CiAgICAgICAgaWYgIjoiIG5vdCBpbiBsaW5lOgogICAg
ICAgICAgICBjb250aW51ZQogICAgICAgIGtleSwgcmVzdCA9IGxpbmUuc3BsaXQoIjoiLCAxKQog
ICAgICAgIHRva2VucyA9IHJlc3Quc3BsaXQoKQogICAgICAgIGlmIG5vdCB0b2tlbnM6CiAgICAg
ICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICB2YWx1ZXNba2V5LnN0cmlw
KCldID0gaW50KHRva2Vuc1swXSkgKiAxMDI0CiAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAg
ICAgICAgICAgIGNvbnRpbnVlCiAgICB0b3RhbCA9IHZhbHVlcy5nZXQoIk1lbVRvdGFsIikKICAg
IGF2YWlsYWJsZSA9IHZhbHVlcy5nZXQoIk1lbUF2YWlsYWJsZSIpCiAgICBpZiBub3QgdG90YWwg
b3IgYXZhaWxhYmxlIGlzIE5vbmUgb3IgdG90YWwgPD0gMDoKICAgICAgICByZXR1cm4gTm9uZQog
ICAgdXNlZCA9IG1heCgwLCB0b3RhbCAtIGF2YWlsYWJsZSkKICAgIHJldHVybiB7CiAgICAgICAg
InRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAg
ICJhdmFpbGFibGVfYnl0ZXMiOiBhdmFpbGFibGUsCiAgICAgICAgInBlcmNlbnQiOiByb3VuZCh1
c2VkIC8gdG90YWwgKiAxMDAuMCwgMSksCiAgICB9CgoKZGVmIHJlYWRfZGlza19pbmZvKCkgLT4g
ZGljdFtzdHIsIG9iamVjdF0gfCBOb25lOgogICAgdHJ5OgogICAgICAgIHVzYWdlID0gc2h1dGls
LmRpc2tfdXNhZ2UoIi8iKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUK
ICAgIHBlcmNlbnQgPSByb3VuZCh1c2FnZS51c2VkIC8gdXNhZ2UudG90YWwgKiAxMDAuMCwgMSkg
aWYgdXNhZ2UudG90YWwgPiAwIGVsc2UgMC4wCiAgICByZXR1cm4gewogICAgICAgICJ0b3RhbF9i
eXRlcyI6IHVzYWdlLnRvdGFsLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNhZ2UudXNlZCwKICAg
ICAgICAiZnJlZV9ieXRlcyI6IHVzYWdlLmZyZWUsCiAgICAgICAgInBlcmNlbnQiOiBwZXJjZW50
LAogICAgfQoKCmRlZiB3ZWJfc3lzdGVtX3BheWxvYWQoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToK
ICAgIHJldHVybiB7CiAgICAgICAgInNpbmdfYm94IjogcmVhZF9zaW5nX2JveF9zdGF0dXMoKSwK
ICAgICAgICAiY3B1X3BlcmNlbnQiOiByZWFkX2NwdV9wZXJjZW50KCksCiAgICAgICAgIm1lbW9y
eSI6IHJlYWRfbWVtb3J5X2luZm8oKSwKICAgICAgICAiZGlzayI6IHJlYWRfZGlza19pbmZvKCks
CiAgICAgICAgInJlZnJlc2hlZF9hdCI6IG5vd19pc28oKSwKICAgIH0KCgpkZWYgd2ViX2hpc3Rv
cnlfcGF5bG9hZCgKICAgIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgKiwgZGF5czogaW50ID0g
MzAsIHVzZXJuYW1lOiBzdHIgPSAiIgopIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgaWYgbm90
IDEgPD0gZGF5cyA8PSBEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZUzoKICAgICAgICByYWlzZSBX
ZWJSZXF1ZXN0RXJyb3IoNDAwLCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlMWV9VU0FHRV9S
RVRFTlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw44CCIikKICAgIHRvZGF5X2NuID0gdG9kYXlf
Y25fc3RyKCkKICAgIGVuZF9kYXRlID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KHRvZGF5X2NuKQog
ICAgc3RhcnRfZGF0ZSA9IGVuZF9kYXRlIC0gZHQudGltZWRlbHRhKGRheXM9ZGF5cyAtIDEpCiAg
ICBzdGFydF9zdHIgPSBzdGFydF9kYXRlLmlzb2Zvcm1hdCgpCiAgICBjbGVhbmVkX3VzZXIgPSB1
c2VybmFtZS5zdHJpcCgpCiAgICBieV9kYXk6IGRpY3Rbc3RyLCB0dXBsZVtpbnQsIGludF1dID0g
e30KICAgIGlmIGNsZWFuZWRfdXNlcjoKICAgICAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1h
dGNoKGNsZWFuZWRfdXNlcik6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAs
ICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQogICAgICAgIHVzZXJfcm93ID0gY29ubi5leGVj
dXRlKAogICAgICAgICAgICAiU0VMRUNUIGlkIEZST00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9PyIs
IChjbGVhbmVkX3VzZXIsKQogICAgICAgICkuZmV0Y2hvbmUoKQogICAgICAgIGlmIHVzZXJfcm93
IGlzIE5vbmU6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLnlKjmiLfk
uI3lrZjlnKjjgIIiKQogICAgICAgIHJvd3MgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIi
IlNFTEVDVCBkYXksIHVwbG9hZF9ieXRlcywgZG93bmxvYWRfYnl0ZXMgRlJPTSBkYWlseV91c2Fn
ZQogICAgICAgICAgICAgICBXSEVSRSB1c2VyX2lkPT8gQU5EIGRheT49PyBBTkQgZGF5PD0/IiIi
LAogICAgICAgICAgICAodXNlcl9yb3dbImlkIl0sIHN0YXJ0X3N0ciwgdG9kYXlfY24pLAogICAg
ICAgICkuZmV0Y2hhbGwoKQogICAgZWxzZToKICAgICAgICByb3dzID0gY29ubi5leGVjdXRlKAog
ICAgICAgICAgICAiIiJTRUxFQ1QgZGF5LCBDT0FMRVNDRShTVU0odXBsb2FkX2J5dGVzKSwgMCkg
QVMgdXBsb2FkX2J5dGVzLAogICAgICAgICAgICAgICAgICAgICAgQ09BTEVTQ0UoU1VNKGRvd25s
b2FkX2J5dGVzKSwgMCkgQVMgZG93bmxvYWRfYnl0ZXMKICAgICAgICAgICAgICAgRlJPTSBkYWls
eV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSBkYXk+PT8gQU5EIGRheTw9PwogICAgICAgICAg
ICAgICBHUk9VUCBCWSBkYXkiIiIsCiAgICAgICAgICAgIChzdGFydF9zdHIsIHRvZGF5X2NuKSwK
ICAgICAgICApLmZldGNoYWxsKCkKICAgIGZvciByb3cgaW4gcm93czoKICAgICAgICBieV9kYXlb
cm93WyJkYXkiXV0gPSAoaW50KHJvd1sidXBsb2FkX2J5dGVzIl0pLCBpbnQocm93WyJkb3dubG9h
ZF9ieXRlcyJdKSkKICAgIHNlcmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAg
dG90YWxfdXAgPSAwCiAgICB0b3RhbF9kb3duID0gMAogICAgZm9yIG9mZnNldCBpbiByYW5nZShk
YXlzKToKICAgICAgICBkYXlfc3RyID0gKHN0YXJ0X2RhdGUgKyBkdC50aW1lZGVsdGEoZGF5cz1v
ZmZzZXQpKS5pc29mb3JtYXQoKQogICAgICAgIHVwLCBkb3duID0gYnlfZGF5LmdldChkYXlfc3Ry
LCAoMCwgMCkpCiAgICAgICAgdG90YWxfdXAgKz0gdXAKICAgICAgICB0b3RhbF9kb3duICs9IGRv
d24KICAgICAgICBzZXJpZXMuYXBwZW5kKHsKICAgICAgICAgICAgImRheSI6IGRheV9zdHIsCiAg
ICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1cCwKICAgICAgICAgICAgImRvd25sb2FkX2J5dGVz
IjogZG93biwKICAgICAgICAgICAgInVzZWRfYnl0ZXMiOiB1cCArIGRvd24sCiAgICAgICAgfSkK
ICAgIHJldHVybiB7CiAgICAgICAgImRheXMiOiBkYXlzLAogICAgICAgICJ1c2VybmFtZSI6IGNs
ZWFuZWRfdXNlciwKICAgICAgICAidG9kYXlfY24iOiB0b2RheV9jbiwKICAgICAgICAidG90YWxf
dXBsb2FkX2J5dGVzIjogdG90YWxfdXAsCiAgICAgICAgInRvdGFsX2Rvd25sb2FkX2J5dGVzIjog
dG90YWxfZG93biwKICAgICAgICAidG90YWxfdXNlZF9ieXRlcyI6IHRvdGFsX3VwICsgdG90YWxf
ZG93biwKICAgICAgICAic2VyaWVzIjogc2VyaWVzLAogICAgfQoKCmRlZiB3ZWJfdXNlcl9wYXls
b2FkKAogICAgcm93OiBzcWxpdGUzLlJvdywKICAgIGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93
XSwKICAgIG1vbnRobHlfcXVvdGE6IGludCwKICAgIHNwZWVkX2JwczogaW50IHwgTm9uZSA9IE5v
bmUsCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMi
XSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAgcXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0K
ICAgIGRpc3BsYXkgPSBzdWJzY3JpcHRpb25fdXNhZ2Uocm93LCBldmVyeW9uZSwgbW9udGhseV9x
dW90YSkKICAgIGFjY2Vzc19zdGFjaywgbGFzdF9hY2Nlc3Nfc3RhY2sgPSBnZXRfdXNlcl9hY2Nl
c3Nfc3RhY2soaW50KHJvd1siaWQiXSkpCiAgICBkaXJlY3RfZ3JvdXBzX3JhdyA9ICgKICAgICAg
ICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAgICAgICAgaWYgImRpcmVjdF9ydWxlX2dyb3Vw
cyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2UgREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dS
T1VQU19KU09OCiAgICApCiAgICByZXR1cm4gewogICAgICAgICJ1c2VybmFtZSI6IHJvd1sidXNl
cm5hbWUiXSwKICAgICAgICAiaXNfYWRtaW4iOiBib29sKHJvd1siaXNfYWRtaW4iXSksCiAgICAg
ICAgImVuYWJsZWQiOiBib29sKHJvd1siZW5hYmxlZCJdKSwKICAgICAgICAiZGlzYWJsZWRfcmVh
c29uIjogcm93WyJkaXNhYmxlZF9yZWFzb24iXSwKICAgICAgICAibm90ZSI6IHJvd1sibm90ZSJd
LAogICAgICAgICJleHBpcmVzX2F0IjogIiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2Ugcm93WyJl
eHBpcmVzX2F0Il0sCiAgICAgICAgInN1Yl9tb2RlIjogcm93WyJzdWJfbW9kZSJdLAogICAgICAg
ICJwcmlvcml0eSI6ICJhZG1pbiIgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKHJvd1sicHJpb3Jp
dHkiXSBpZiAicHJpb3JpdHkiIGluIHJvdy5rZXlzKCkgZWxzZSAic3RhbmRhcmQiKSwKICAgICAg
ICAiZGlyZWN0X3J1bGVfZ3JvdXBzIjogcGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91cHMoZGly
ZWN0X2dyb3Vwc19yYXcpLAogICAgICAgICJhc3NpZ25lZF9pcHMiOiBbXSBpZiByb3dbImlzX2Fk
bWluIl0gZWxzZSBwYXJzZV91c2VyX2Fzc2lnbmVkX2lwcygKICAgICAgICAgICAgcm93WyJhc3Np
Z25lZF9pcHMiXSBpZiAiYXNzaWduZWRfaXBzIiBpbiByb3cua2V5cygpIGVsc2UgIltdIgogICAg
ICAgICksCiAgICAgICAgImRvd25fbWJwcyI6IDAgaWYgcm93WyJpc19hZG1pbiJdIGVsc2UgKGlu
dChyb3dbImRvd25fbWJwcyJdKSBpZiAiZG93bl9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMCks
CiAgICAgICAgInVwX21icHMiOiAwIGlmIHJvd1siaXNfYWRtaW4iXSBlbHNlIChpbnQocm93WyJ1
cF9tYnBzIl0pIGlmICJ1cF9tYnBzIiBpbiByb3cua2V5cygpIGVsc2UgMCksCiAgICAgICAgImFj
Y2Vzc19zdGFjayI6IGFjY2Vzc19zdGFjaywKICAgICAgICAibGFzdF9hY2Nlc3Nfc3RhY2siOiBs
YXN0X2FjY2Vzc19zdGFjaywKICAgICAgICAiaHlzdGVyaWEyX3BvcnQiOiByb3dbInBvcnQiXSwK
ICAgICAgICAidHVpY19wb3J0Ijogcm93WyJ0dWljX3BvcnQiXSwKICAgICAgICAidXBsb2FkX2J5
dGVzIjogcm93WyJ1cGxvYWRfYnl0ZXMiXSwKICAgICAgICAiZG93bmxvYWRfYnl0ZXMiOiByb3db
ImRvd25sb2FkX2J5dGVzIl0sCiAgICAgICAgInVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJx
dW90YV9ieXRlcyI6IHF1b3RhLAogICAgICAgICJyZW1haW5pbmdfYnl0ZXMiOiBtYXgocXVvdGEg
LSB1c2VkLCAwKSBpZiBxdW90YSBlbHNlIDAsCiAgICAgICAgInF1b3RhX2diIjogcm91bmQocXVv
dGEgLyBHSUIsIDYpLAogICAgICAgICJkaXNwbGF5X3VzZWRfYnl0ZXMiOiBkaXNwbGF5WyJ1c2Vk
X2J5dGVzIl0sCiAgICAgICAgImRpc3BsYXlfdG90YWxfYnl0ZXMiOiBkaXNwbGF5WyJ0b3RhbF9i
eXRlcyJdLAogICAgICAgICJkaXNwbGF5X3JlbWFpbmluZ19ieXRlcyI6IGRpc3BsYXlbInJlbWFp
bmluZ19ieXRlcyJdLAogICAgICAgICJ1c2VzX3NlcnZlcl9xdW90YSI6IGRpc3BsYXlbInVzZXNf
c2VydmVyX3F1b3RhIl0sCiAgICAgICAgInNwZWVkX2JwcyI6IHNwZWVkX2JwcywKICAgICAgICAi
c3Vic2NyaXB0aW9uIjogdXNlcl9saW5rKHJvdyksCiAgICB9CgoKZGVmIHdlYl91c2Vyc19wYXls
b2FkKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYWRtaW46IHNxbGl0ZTMuUm93KSAtPiBkaWN0
W3N0ciwgb2JqZWN0XToKICAgICMgVGhlIHBhZ2UgcG9sbHMgb25jZSBhIHNlY29uZC4gS2VlcCBj
b3VudGVycyBjdXJyZW50IHdpdGhvdXQgcmV3cml0aW5nCiAgICAjIGV2ZXJ5IHN1YnNjcmlwdGlv
biBmaWxlIG9yIHJ1bm5pbmcgcG9saWN5IHJlbG9hZHMuCiAgICBjb2xsZWN0X3VzYWdlKGNvbm4s
IHJlbmRlcj1GYWxzZSwgZW5mb3JjZV9wb2xpY3k9RmFsc2UpCiAgICByb3dzID0gYWxsX3VzZXJz
KGNvbm4pCiAgICB0b3RhbF9zcGVlZCwgc3BlZWRzID0gbWVhc3VyZV9zcGVlZHMocm93cykKICAg
IG1vbnRobHlfcXVvdGEgPSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgdG90YWxfdXAg
PSBzdW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF9kb3du
ID0gc3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAgICB0b3RhbF91
c2VkID0gdG90YWxfdXAgKyB0b3RhbF9kb3duCiAgICByZXR1cm4gewogICAgICAgICJhZG1pbiI6
IGFkbWluWyJ1c2VybmFtZSJdLAogICAgICAgICJyZWZyZXNoZWRfYXQiOiBub3dfaXNvKCksCiAg
ICAgICAgInRvZGF5X2NuIjogdG9kYXlfY25fc3RyKCksCiAgICAgICAgInRyYWZmaWNfbW9udGgi
OiBjdXJyZW50X2JpbGxpbmdfY3ljbGUoY29ubiksCiAgICAgICAgImJpbGxpbmdfcmVzZXRfZGF5
IjogYmlsbGluZ19yZXNldF9kYXkoY29ubiksCiAgICAgICAgImF1dG9fZGlzYWJsZV9vdmVyX3F1
b3RhIjogYXV0b19kaXNhYmxlX292ZXJfcXVvdGEoY29ubiksCiAgICAgICAgInNlcnZlcl9tb250
aGx5X3F1b3RhX2J5dGVzIjogbW9udGhseV9xdW90YSwKICAgICAgICAic2VydmVyX21vbnRobHlf
cXVvdGFfdGIiOiByb3VuZChtb250aGx5X3F1b3RhIC8gVElCLCA2KSwKICAgICAgICAic2VydmVy
X21vbnRobHlfcmVtYWluaW5nX2J5dGVzIjogbWF4KG1vbnRobHlfcXVvdGEgLSB0b3RhbF91c2Vk
LCAwKSwKICAgICAgICAiYXZhaWxhYmxlX2lwcyI6IGF2YWlsYWJsZV9zZXJ2ZXJfaXBzKCksCiAg
ICAgICAgInRjX3N1cHBvcnRlZCI6IHRjX3N1cHBvcnRlZCgpLAogICAgICAgICJxb3NfZW5hYmxl
ZCI6IHFvc19lbmFibGVkKGNvbm4pLAogICAgICAgICJxb3NfdG90YWxfbWJwcyI6IHFvc190b3Rh
bF9tYnBzKGNvbm4pLAogICAgICAgICJxb3NfcHJvZmlsZSI6IHFvc19wcm9maWxlKGNvbm4pLAog
ICAgICAgICJxb3Nfd2VpZ2h0cyI6IHFvc193ZWlnaHRzX2Zvcihxb3NfcHJvZmlsZShjb25uKSks
CiAgICAgICAgIm5pZ2h0X2ZyZWUiOiBuaWdodF9mcmVlX3N0YXR1cyhjb25uKSwKICAgICAgICAi
dG90YWxzIjogewogICAgICAgICAgICAidXNlcl9jb3VudCI6IGxlbihyb3dzKSwKICAgICAgICAg
ICAgInVwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAgICAgICAgICAiZG93bmxvYWRfYnl0ZXMi
OiB0b3RhbF9kb3duLAogICAgICAgICAgICAidXNlZF9ieXRlcyI6IHRvdGFsX3VzZWQsCiAgICAg
ICAgICAgICJzcGVlZF9icHMiOiB0b3RhbF9zcGVlZCwKICAgICAgICB9LAogICAgICAgICJ1c2Vy
cyI6IFsKICAgICAgICAgICAgd2ViX3VzZXJfcGF5bG9hZChyb3csIHJvd3MsIG1vbnRobHlfcXVv
dGEsIHNwZWVkcy5nZXQoaW50KHJvd1siaWQiXSkpKQogICAgICAgICAgICBmb3Igcm93IGluIHJv
d3MKICAgICAgICBdLAogICAgfQoKCmNsYXNzIFNiVXNlcldlYlNlcnZlcihodHRwLnNlcnZlci5U
aHJlYWRpbmdIVFRQU2VydmVyKToKICAgIGFsbG93X3JldXNlX2FkZHJlc3MgPSBUcnVlCiAgICBk
YWVtb25fdGhyZWFkcyA9IFRydWUKCgpjbGFzcyBBZG1pbldlYkhhbmRsZXIoaHR0cC5zZXJ2ZXIu
QmFzZUhUVFBSZXF1ZXN0SGFuZGxlcik6CiAgICBzZXJ2ZXJfdmVyc2lvbiA9ICJzYi11c2VyLWFk
bWluIgogICAgc3lzX3ZlcnNpb24gPSAiIgogICAgbWF4X2JvZHlfYnl0ZXMgPSA2NTUzNgogICAg
c3ViX3JvdXRlX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vdXNlci8oW2EtZjAtOV17NjR9
KS8oY2xhc2gtY2FtcHVzLWZyZWV8cHJveGllc3xkaXJlY3QtcnVsZXMpJCIKICAgICkKICAgIGFk
bWluX2xvZ2luX3JlID0gcmUuY29tcGlsZSgKICAgICAgICByIl4vYWRtaW4vbG9naW4vKFthLWYw
LTldezY0fSkvPyQiCiAgICApCiAgICBhZG1pbl9yb3V0ZV9yZSA9IHJlLmNvbXBpbGUoCiAgICAg
ICAgciJeL2FkbWluKD86LyhhcGkoPzovLiopPykpPy8/JCIKICAgICkKICAgIHByb3h5X2hlYWRl
cnMgPSAoIlgtRm9yd2FyZGVkLUZvciIsICJYLVJlYWwtSVAiLCAiRm9yd2FyZGVkIikKCiAgICBk
ZWYgbG9nX21lc3NhZ2Uoc2VsZiwgX2Zvcm1hdDogc3RyLCAqX2FyZ3M6IG9iamVjdCkgLT4gTm9u
ZToKICAgICAgICAjIFVSTCBwYXRocyBjb250YWluIGFkbWluaXN0cmF0b3IgY3JlZGVudGlhbHMu
IE5ldmVyIGNvcHkgdGhlbSB0byBsb2dzLgogICAgICAgIHJldHVybgoKICAgIGRlZiBfc2VjdXJp
dHlfaGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIkNhY2hl
LUNvbnRyb2wiLCAibm8tc3RvcmUsIG1heC1hZ2U9MCIpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRl
cigiUHJhZ21hIiwgIm5vLWNhY2hlIikKICAgICAgICBzZWxmLnNlbmRfaGVhZGVyKCJSZWZlcnJl
ci1Qb2xpY3kiLCAibm8tcmVmZXJyZXIiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIlgtQ29u
dGVudC1UeXBlLU9wdGlvbnMiLCAibm9zbmlmZiIpCiAgICAgICAgc2VsZi5zZW5kX2hlYWRlcigi
WC1GcmFtZS1PcHRpb25zIiwgIkRFTlkiKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoCiAgICAg
ICAgICAgICJDb250ZW50LVNlY3VyaXR5LVBvbGljeSIsCiAgICAgICAgICAgICJkZWZhdWx0LXNy
YyAnbm9uZSc7IHNjcmlwdC1zcmMgJ3Vuc2FmZS1pbmxpbmUnOyBzdHlsZS1zcmMgJ3Vuc2FmZS1p
bmxpbmUnOyAiCiAgICAgICAgICAgICJjb25uZWN0LXNyYyAnc2VsZic7IGltZy1zcmMgJ3NlbGYn
IGRhdGE6OyBiYXNlLXVyaSAnbm9uZSc7IGZvcm0tYWN0aW9uICdzZWxmJzsgIgogICAgICAgICAg
ICAiZnJhbWUtYW5jZXN0b3JzICdub25lJyIsCiAgICAgICAgKQoKICAgIGRlZiBfc2VuZF9ieXRl
cygKICAgICAgICBzZWxmLAogICAgICAgIHN0YXR1czogaW50LAogICAgICAgIGJvZHk6IGJ5dGVz
LAogICAgICAgIGNvbnRlbnRfdHlwZTogc3RyLAogICAgICAgIGhlYWRlcnM6IGRpY3Rbc3RyLCBz
dHJdIHwgTm9uZSA9IE5vbmUsCiAgICApIC0+IE5vbmU6CiAgICAgICAgc2VsZi5zZW5kX3Jlc3Bv
bnNlKHN0YXR1cykKICAgICAgICBzZWxmLl9zZWN1cml0eV9oZWFkZXJzKCkKICAgICAgICBzZWxm
LnNlbmRfaGVhZGVyKCJDb250ZW50LVR5cGUiLCBjb250ZW50X3R5cGUpCiAgICAgICAgZm9yIG5h
bWUsIHZhbHVlIGluIChoZWFkZXJzIG9yIHt9KS5pdGVtcygpOgogICAgICAgICAgICBzZWxmLnNl
bmRfaGVhZGVyKG5hbWUsIHZhbHVlKQogICAgICAgIHNlbGYuc2VuZF9oZWFkZXIoIkNvbnRlbnQt
TGVuZ3RoIiwgc3RyKGxlbihib2R5KSkpCiAgICAgICAgc2VsZi5lbmRfaGVhZGVycygpCiAgICAg
ICAgc2VsZi53ZmlsZS53cml0ZShib2R5KQoKICAgIGRlZiBfc2VuZF9qc29uKHNlbGYsIHN0YXR1
czogaW50LCBwYXlsb2FkOiBkaWN0W3N0ciwgb2JqZWN0XSkgLT4gTm9uZToKICAgICAgICBib2R5
ID0ganNvbi5kdW1wcyhwYXlsb2FkLCBlbnN1cmVfYXNjaWk9RmFsc2UsIHNlcGFyYXRvcnM9KCIs
IiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgc2VsZi5fc2VuZF9ieXRlcyhzdGF0dXMs
IGJvZHksICJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0PXV0Zi04IikKCiAgICBkZWYgX2Vycm9y
KHNlbGYsIHN0YXR1czogaW50LCBtZXNzYWdlOiBzdHIpIC0+IE5vbmU6CiAgICAgICAgc2VsZi5f
c2VuZF9qc29uKHN0YXR1cywgeyJlcnJvciI6IG1lc3NhZ2V9KQoKICAgIGRlZiBfcm91dGUoc2Vs
ZikgLT4gdHVwbGVbc3RyIHwgTm9uZSwgc3RyXToKICAgICAgICBwYXRoID0gdXJsbGliLnBhcnNl
LnVybHNwbGl0KHNlbGYucGF0aCkucGF0aAogICAgICAgIHN1Yl9tYXRjaCA9IHNlbGYuc3ViX3Jv
dXRlX3JlLmZ1bGxtYXRjaChwYXRoKQogICAgICAgIGlmIHN1Yl9tYXRjaCBpcyBub3QgTm9uZToK
ICAgICAgICAgICAgcmV0dXJuIHN1Yl9tYXRjaC5ncm91cCgxKSwgc3ViX21hdGNoLmdyb3VwKDIp
CiAgICAgICAgbG9naW5fbWF0Y2ggPSBzZWxmLmFkbWluX2xvZ2luX3JlLmZ1bGxtYXRjaChwYXRo
KQogICAgICAgIGlmIGxvZ2luX21hdGNoIGlzIG5vdCBOb25lOgogICAgICAgICAgICByZXR1cm4g
bG9naW5fbWF0Y2guZ3JvdXAoMSksICJhZG1pbl9sb2dpbiIKICAgICAgICBpZiBwYXRoID09ICIv
IjoKICAgICAgICAgICAgcmV0dXJuIE5vbmUsICJyZWRpcmVjdF9hZG1pbiIKICAgICAgICBhZG1p
bl9tYXRjaCA9IHNlbGYuYWRtaW5fcm91dGVfcmUuZnVsbG1hdGNoKHBhdGgpCiAgICAgICAgaWYg
YWRtaW5fbWF0Y2ggaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHJldHVybiBOb25lLCBhZG1pbl9t
YXRjaC5ncm91cCgxKSBvciAicGFnZSIKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0
LCAi6aG16Z2i5oiW5o6l5Y+j5LiN5a2Y5Zyo44CCIikKCiAgICBkZWYgX2lzX2RpcmVjdF9sb2Nh
bF90dW5uZWwoc2VsZikgLT4gYm9vbDoKICAgICAgICBjbGllbnRfaXAgPSAoc2VsZi5jbGllbnRf
YWRkcmVzc1swXSBvciAiIikgaWYgc2VsZi5jbGllbnRfYWRkcmVzcyBlbHNlICIiCiAgICAgICAg
aWYgY2xpZW50X2lwIG5vdCBpbiB7IjEyNy4wLjAuMSIsICI6OjEiLCAiOjpmZmZmOjEyNy4wLjAu
MSJ9OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICByZXR1cm4gbm90IGFueShzZWxm
LmhlYWRlcnMuZ2V0KGhlYWRlcikgZm9yIGhlYWRlciBpbiBzZWxmLnByb3h5X2hlYWRlcnMpCgog
ICAgZGVmIF9pc19odHRwc19yZXF1ZXN0KHNlbGYpIC0+IGJvb2w6CiAgICAgICAgcmV0dXJuIChz
ZWxmLmhlYWRlcnMuZ2V0KCJYLUZvcndhcmRlZC1Qcm90byIpIG9yICIiKS5zdHJpcCgpLmxvd2Vy
KCkgPT0gImh0dHBzIgoKICAgIGRlZiBfc2Vzc2lvbl9jb29raWUoc2VsZikgLT4gc3RyOgogICAg
ICAgIHJhd19jb29raWUgPSBzZWxmLmhlYWRlcnMuZ2V0KCJDb29raWUiKSBvciAiIgogICAgICAg
IGZvciBwYXJ0IGluIHJhd19jb29raWUuc3BsaXQoIjsiKToKICAgICAgICAgICAgbmFtZSwgc2Vw
LCB2YWx1ZSA9IHBhcnQuc3RyaXAoKS5wYXJ0aXRpb24oIj0iKQogICAgICAgICAgICBpZiBzZXAg
YW5kIG5hbWUgPT0gQURNSU5fU0VTU0lPTl9DT09LSUU6CiAgICAgICAgICAgICAgICByZXR1cm4g
dmFsdWUuc3RyaXAoKQogICAgICAgIHJldHVybiAiIgoKICAgIGRlZiBfYXV0aG9yaXplX2FkbWlu
KHNlbGYsIGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gc3FsaXRlMy5Sb3c6CiAgICAgICAg
aWYgbm90IHNlbGYuX2lzX2RpcmVjdF9sb2NhbF90dW5uZWwoKToKICAgICAgICAgICAgaWYgbm90
IGlzX3ZhbGlkX2FkbWluX3Nlc3Npb24oY29ubiwgc2VsZi5fc2Vzc2lvbl9jb29raWUoKSk6CiAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi55m75b2V5bey5aSx5pWI
5oiW5pyq5o6I5p2D77yM6K+35Zyo5pyN5Yqh5Zmo6L+Q6KGMIHNiLXVzZXIgbG9naW4tdXJsIOiO
t+WPlueZu+W9lemTvuaOpeOAgiIpCiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJTRUxFQ1Qg
KiBGUk9NIHVzZXJzIFdIRVJFIGlzX2FkbWluPTEgT1JERVIgQlkgaWQgTElNSVQgMSIpLmZldGNo
b25lKCkKICAgICAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVz
dEVycm9yKDUwMywgIuWwmuacquWIm+W7uueuoeeQhuWRmOi0puWPt++8jOivt+WFiOWcqOacjeWK
oeWZqOi/kOihjCBzYi11c2VyIGFkZCBhZG1pbiAw44CCIikKICAgICAgICByZXR1cm4gcm93Cgog
ICAgZGVmIF9zZW5kX2xvZ2luX3JlcXVpcmVkX3BhZ2Uoc2VsZiwgbWVzc2FnZTogc3RyKSAtPiBO
b25lOgogICAgICAgIHBhZ2VfaHRtbCA9ICgKICAgICAgICAgICAgIjwhZG9jdHlwZSBodG1sPjxo
dG1sIGxhbmc9J3poLUNOJz48aGVhZD48bWV0YSBjaGFyc2V0PSd1dGYtOCc+IgogICAgICAgICAg
ICAiPG1ldGEgbmFtZT0ndmlld3BvcnQnIGNvbnRlbnQ9J3dpZHRoPWRldmljZS13aWR0aCxpbml0
aWFsLXNjYWxlPTEnPiIKICAgICAgICAgICAgIjx0aXRsZT7pnIDopoHnrqHnkIblkZjmjojmnYM8
L3RpdGxlPjxzdHlsZT4iCiAgICAgICAgICAgICJib2R5e21hcmdpbjowO21pbi1oZWlnaHQ6MTAw
dmg7ZGlzcGxheTpncmlkO3BsYWNlLWl0ZW1zOmNlbnRlcjtiYWNrZ3JvdW5kOiNGNkY2RjM7Y29s
b3I6IzE4MTgxQjsiCiAgICAgICAgICAgICJmb250LWZhbWlseTpJbnRlciwnUGluZ0ZhbmcgU0Mn
LCdNaWNyb3NvZnQgWWFIZWknLHN5c3RlbS11aSxzYW5zLXNlcmlmO3BhZGRpbmc6MjBweDt9Igog
ICAgICAgICAgICAiLmNhcmR7bWF4LXdpZHRoOjQ2MHB4O3dpZHRoOjEwMCU7YmFja2dyb3VuZDoj
ZmZmO2JvcmRlcjoxcHggc29saWQgI0U0RTRFMDtib3JkZXItcmFkaXVzOjE2cHg7IgogICAgICAg
ICAgICAicGFkZGluZzoyOHB4O2JveC1zaGFkb3c6MCA4cHggMjRweCByZ2JhKDI0LDI0LDI3LC4w
Nik7fSIKICAgICAgICAgICAgImgxe21hcmdpbjowIDAgMTBweDtmb250LXNpemU6MjBweDt9cHtt
YXJnaW46MCAwIDE0cHg7Y29sb3I6IzUyNTI1Qjtmb250LXNpemU6MTRweDtsaW5lLWhlaWdodDox
LjY7fSIKICAgICAgICAgICAgImNvZGV7ZGlzcGxheTpibG9jaztwYWRkaW5nOjEwcHggMTJweDti
b3JkZXItcmFkaXVzOjEwcHg7YmFja2dyb3VuZDojRjRGNEYwO2NvbG9yOiMwRjc2NkU7IgogICAg
ICAgICAgICAiZm9udC1mYW1pbHk6dWktbW9ub3NwYWNlLFNGTW9uby1SZWd1bGFyLENvbnNvbGFz
LG1vbm9zcGFjZTtmb250LXNpemU6MTNweDt9IgogICAgICAgICAgICAiPC9zdHlsZT48L2hlYWQ+
PGJvZHk+PGRpdiBjbGFzcz0nY2FyZCc+IgogICAgICAgICAgICAiPGgxPueuoeeQhuaOp+WItuWP
sOacqueZu+W9lTwvaDE+IgogICAgICAgICAgICBmIjxwPntodG1sLmVzY2FwZShtZXNzYWdlKX08
L3A+IgogICAgICAgICAgICAiPHA+6K+35ZyoIFZQUyDnu4jnq6/miafooYzku6XkuIvlkb3ku6To
jrflj5bkuIDmrKHmgKfnmbvlvZXpk77mjqXvvIjngrnlh7vlkI7mnKzmtY/op4jlmajlsIbkv53m
jIEgMzAg5aSp5YWN5a+G6K6/6ZeuIDxjb2RlPi9hZG1pbjwvY29kZT7vvInvvJo8L3A+IgogICAg
ICAgICAgICAiPGNvZGU+c2ItdXNlciBsb2dpbi11cmw8L2NvZGU+IgogICAgICAgICAgICAiPC9k
aXY+PC9ib2R5PjwvaHRtbD4iCiAgICAgICAgKS5lbmNvZGUoInV0Zi04IikKICAgICAgICBzZWxm
Ll9zZW5kX2J5dGVzKDQwMywgcGFnZV9odG1sLCAidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04IikK
CiAgICBkZWYgX2F1dGhlbnRpY2F0ZV9zdWJzY3JpcHRpb24oc2VsZiwgY29ubjogc3FsaXRlMy5D
b25uZWN0aW9uLCB0b2tlbjogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICByb3cgPSBjb25u
LmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdG9rZW49PyIsICh0b2tlbiwpKS5m
ZXRjaG9uZSgpCiAgICAgICAgaWYgcm93IGlzIE5vbmUgb3Igbm90IHJvd1siZW5hYmxlZCJdOgog
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi6K6i6ZiF5Luk54mM5peg5pWI
5oiW55So5oi35bey5YGc55So44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAgZGVmIF9qc29u
X2JvZHkoc2VsZikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICAgICAgc2VsZi5fcmVxdWlyZV93
cml0ZV9oZWFkZXJzKCkKICAgICAgICByYXdfbGVuZ3RoID0gc2VsZi5oZWFkZXJzLmdldCgiQ29u
dGVudC1MZW5ndGgiKQogICAgICAgIHRyeToKICAgICAgICAgICAgbGVuZ3RoID0gaW50KHJhd19s
ZW5ndGggb3IgIiIpCiAgICAgICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhjOgogICAgICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+35rGC6ZW/5bqm5peg5pWI44CCIikgZnJv
bSBleGMKICAgICAgICBpZiBsZW5ndGggPCAwIG9yIGxlbmd0aCA+IHNlbGYubWF4X2JvZHlfYnl0
ZXM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MTMsICLor7fmsYLlhoXlrrno
v4flpKfjgIIiKQogICAgICAgIHRyeToKICAgICAgICAgICAgZGF0YSA9IGpzb24ubG9hZHMoc2Vs
Zi5yZmlsZS5yZWFkKGxlbmd0aCkpCiAgICAgICAgZXhjZXB0IChqc29uLkpTT05EZWNvZGVFcnJv
ciwgVW5pY29kZURlY29kZUVycm9yKSBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDAsICJKU09OIOWGheWuueaXoOaViOOAgiIpIGZyb20gZXhjCiAgICAgICAgaWYg
bm90IGlzaW5zdGFuY2UoZGF0YSwgZGljdCk6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDAsICJKU09OIOmhtuWxguW/hemhu+aYr+WvueixoeOAgiIpCiAgICAgICAgcmV0dXJu
IGRhdGEKCiAgICBkZWYgX3JlcXVpcmVfd3JpdGVfaGVhZGVycyhzZWxmKSAtPiBOb25lOgogICAg
ICAgIGlmIHNlbGYuaGVhZGVycy5nZXQoIlgtU0ItQWRtaW4iKSAhPSAiMSI6CiAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLnvLrlsJHnrqHnkIbmk43kvZznoa7orqTmoIfl
pLTjgIIiKQogICAgICAgIGlmIG5vdCBzZWxmLmhlYWRlcnMuZ2V0KCJDb250ZW50LVR5cGUiLCAi
IikubG93ZXIoKS5zdGFydHN3aXRoKCJhcHBsaWNhdGlvbi9qc29uIik6CiAgICAgICAgICAgIHJh
aXNlIFdlYlJlcXVlc3RFcnJvcig0MTUsICLor7fmsYLlhoXlrrnlv4XpobvmmK8gSlNPTuOAgiIp
CgogICAgQGNvbnRleHRsaWIuY29udGV4dG1hbmFnZXIKICAgIGRlZiBfYWRtaW5fY29ubmVjdGlv
bihzZWxmKToKICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICB3aXRoIGNv
bnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICB5aWVs
ZCBjb25uLCBzZWxmLl9hdXRob3JpemVfYWRtaW4oY29ubikKCiAgICBAY29udGV4dGxpYi5jb250
ZXh0bWFuYWdlcgogICAgZGVmIF9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKHNlbGYpOgogICAg
ICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3RfcmVhZG9ubHkoKSkgYXMgY29ubjoK
ICAgICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5fYXV0aG9yaXplX2FkbWluKGNvbm4pCgogICAg
QHN0YXRpY21ldGhvZAogICAgZGVmIF9xdWlldF9jYWxsKGZ1bmN0aW9uLCBjb25uOiBzcWxpdGUz
LkNvbm5lY3Rpb24sIGFyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSwgKmV4dHJhOiBvYmplY3QpIC0+
IE5vbmU6CiAgICAgICAgd2l0aCBjb250ZXh0bGliLnJlZGlyZWN0X3N0ZG91dChpby5TdHJpbmdJ
TygpKToKICAgICAgICAgICAgZnVuY3Rpb24oY29ubiwgYXJncywgKmV4dHJhKQoKICAgIEBzdGF0
aWNtZXRob2QKICAgIGRlZiBfd2ViX3VzZXIoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB1c2Vy
bmFtZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICBpZiBub3QgVVNFUk5BTUVfUkUuZnVs
bG1hdGNoKHVzZXJuYW1lKToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwg
IueUqOaIt+WQjeagvOW8j+aXoOaViOOAgiIpCiAgICAgICAgcm93ID0gY29ubi5leGVjdXRlKCJT
RUxFQ1QgKiBGUk9NIHVzZXJzIFdIRVJFIHVzZXJuYW1lPT8iLCAodXNlcm5hbWUsKSkuZmV0Y2hv
bmUoKQogICAgICAgIGlmIHJvdyBpcyBOb25lOgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDA0LCAi55So5oi35LiN5a2Y5Zyo44CCIikKICAgICAgICByZXR1cm4gcm93CgogICAg
ZGVmIF9kaXNwYXRjaChzZWxmKSAtPiBOb25lOgogICAgICAgIHRva2VuLCByZXNvdXJjZSA9IHNl
bGYuX3JvdXRlKCkKICAgICAgICBxdWVyeV9wYXJhbXMgPSB1cmxsaWIucGFyc2UucGFyc2VfcXMo
dXJsbGliLnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucXVlcnkpCiAgICAgICAgaWYgKAogICAg
ICAgICAgICBzZWxmLmNvbW1hbmQgPT0gIkdFVCIKICAgICAgICAgICAgYW5kIHJlc291cmNlID09
ICJwcm94aWVzIgogICAgICAgICAgICBhbmQgKHF1ZXJ5X3BhcmFtcy5nZXQoInBvb2wiKSBvciBb
IiJdKVswXSA9PSAiYXV0byIKICAgICAgICApOgogICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIu
Y2xvc2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46CiAgICAgICAgICAgICAgICByb3cg
PSBzZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAg
ICAgICAgeWFtbF9ib2R5ID0gcmVuZGVyX3VzZXJfYXV0b19wb29sX3Byb3hpZXNfeWFtbChjb25u
LCByb3cpLmVuY29kZSgidXRmLTgiKQogICAgICAgICAgICBzZWxmLl9zZW5kX2J5dGVzKDIwMCwg
eWFtbF9ib2R5LCAidGV4dC95YW1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgaW4geyJjbGFz
aC1jYW1wdXMtZnJlZSIsICJwcm94aWVzIn06CiAgICAgICAgICAgIHdpdGggcHJvY2Vzc19sb2Nr
KCk6CiAgICAgICAgICAgICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0KCkpIGFz
IGNvbm46CiAgICAgICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRlX3N1YnNj
cmlwdGlvbihjb25uLCB0b2tlbikKICAgICAgICAgICAgICAgICAgICBjb2xsZWN0X3VzYWdlKGNv
bm4sIHJlbmRlcj1UcnVlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAg
ICByb3cgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgaWQ9PyIsIChy
b3dbImlkIl0sKSkuZmV0Y2hvbmUoKQogICAgICAgICAgICAgICAgICAgIGV2ZXJ5b25lID0gYWxs
X3VzZXJzKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgbW9udGhseV9xdW90YSA9IHNlcnZlcl9t
b250aGx5X3F1b3RhKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgdGFyZ2V0ID0gVVNFUlNfRElS
IC8gdG9rZW4gLyByZXNvdXJjZQogICAgICAgICAgICAgICAgICAgIGlmIG5vdCB0YXJnZXQuaXNf
ZmlsZSgpOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0
LCAi6K6i6ZiF5paH5Lu25LiN5a2Y5Zyo77yM6K+36L+Q6KGMIHNiLXVzZXIgcmVuZGVy44CCIikK
ICAgICAgICAgICAgICAgICAgICBoZWFkZXJzID0gewogICAgICAgICAgICAgICAgICAgICAgICAi
U3Vic2NyaXB0aW9uLVVzZXJpbmZvIjogc3Vic2NyaXB0aW9uX3VzZXJpbmZvX2hlYWRlcigKICAg
ICAgICAgICAgICAgICAgICAgICAgICAgIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEKICAg
ICAgICAgICAgICAgICAgICAgICAgKSwKICAgICAgICAgICAgICAgICAgICAgICAgIlByb2ZpbGUt
VXBkYXRlLUludGVydmFsIjogIjEiLAogICAgICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAg
ICAgICAgICBpZiByZXNvdXJjZSA9PSAiY2xhc2gtY2FtcHVzLWZyZWUiOgogICAgICAgICAgICAg
ICAgICAgICAgICBoZWFkZXJzWyJDb250ZW50LURpc3Bvc2l0aW9uIl0gPSBzdWJzY3JpcHRpb25f
Y29udGVudF9kaXNwb3NpdGlvbihyb3cpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5fc2VuZF9i
eXRlcygKICAgICAgICAgICAgICAgICAgICAgICAgMjAwLAogICAgICAgICAgICAgICAgICAgICAg
ICB0YXJnZXQucmVhZF9ieXRlcygpLAogICAgICAgICAgICAgICAgICAgICAgICAidGV4dC95YW1s
OyBjaGFyc2V0PXV0Zi04IiwKICAgICAgICAgICAgICAgICAgICAgICAgaGVhZGVycywKICAgICAg
ICAgICAgICAgICAgICApCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1h
bmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJkaXJlY3QtcnVsZXMiOgogICAgICAgICAgICBt
b2RlX3BhcmFtID0gKHF1ZXJ5X3BhcmFtcy5nZXQoIm1vZGUiKSBvciBbIiJdKVswXQogICAgICAg
ICAgICB3aXRoIGNvbnRleHRsaWIuY2xvc2luZyhjb25uZWN0X3JlYWRvbmx5KCkpIGFzIGNvbm46
CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNv
bm4sIHRva2VuKQogICAgICAgICAgICAgICAgaWYgbW9kZV9wYXJhbSA9PSAibmlnaHQtY24iOgog
ICAgICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJlbmRlcl91c2VyX25pZ2h0X2NuX3J1bGVz
X3lhbWwoY29ubiwgcm93KS5lbmNvZGUoInV0Zi04IikKICAgICAgICAgICAgICAgIGVsc2U6CiAg
ICAgICAgICAgICAgICAgICAgeWFtbF9ib2R5ID0gcmVuZGVyX3VzZXJfZGlyZWN0X3J1bGVzX3lh
bWwoY29ubiwgcm93KS5lbmNvZGUoInV0Zi04IikKICAgICAgICAgICAgc2VsZi5fc2VuZF9ieXRl
cygyMDAsIHlhbWxfYm9keSwgInRleHQveWFtbDsgY2hhcnNldD11dGYtOCIpCiAgICAgICAgICAg
IHJldHVybgoKICAgICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09
ICJhZG1pbl9sb2dpbiI6CiAgICAgICAgICAgIGFzc2VydCB0b2tlbiBpcyBub3QgTm9uZQogICAg
ICAgICAgICB3aXRoIHByb2Nlc3NfbG9jaygpOgogICAgICAgICAgICAgICAgd2l0aCBjb250ZXh0
bGliLmNsb3NpbmcoY29ubmVjdCgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgICAgIHNlc3Np
b25faWQgPSBjb25zdW1lX2FkbWluX2xvZ2luX3Rva2VuKGNvbm4sIHRva2VuKQogICAgICAgICAg
ICBpZiBub3Qgc2Vzc2lvbl9pZDoKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfbG9naW5fcmVx
dWlyZWRfcGFnZSgi6K+l5LiA5qyh5oCn55m75b2V6ZO+5o6l5bey6L+H5pyf5oiW5bey6KKr5L2/
55So77yM6K+36YeN5paw55Sf5oiQ44CCIikKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAg
ICAgICBzZWN1cmVfYXR0ciA9ICI7IFNlY3VyZSIgaWYgc2VsZi5faXNfaHR0cHNfcmVxdWVzdCgp
IGVsc2UgIiIKICAgICAgICAgICAgY29va2llX3ZhbCA9ICgKICAgICAgICAgICAgICAgIGYie0FE
TUlOX1NFU1NJT05fQ09PS0lFfT17c2Vzc2lvbl9pZH07IFBhdGg9L2FkbWluOyAiCiAgICAgICAg
ICAgICAgICBmIkh0dHBPbmx5OyBTYW1lU2l0ZT1MYXh7c2VjdXJlX2F0dHJ9OyBNYXgtQWdlPXtB
RE1JTl9TRVNTSU9OX1RUTF9TRUNPTkRTfSIKICAgICAgICAgICAgKQogICAgICAgICAgICBzZWxm
Ll9zZW5kX2J5dGVzKAogICAgICAgICAgICAgICAgMzAyLAogICAgICAgICAgICAgICAgYiIiLAog
ICAgICAgICAgICAgICAgInRleHQvcGxhaW47IGNoYXJzZXQ9dXRmLTgiLAogICAgICAgICAgICAg
ICAgeyJMb2NhdGlvbiI6ICIvYWRtaW4iLCAiU2V0LUNvb2tpZSI6IGNvb2tpZV92YWx9LAogICAg
ICAgICAgICApCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBp
L2xvZ291dCIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIHNlbGYuX3Jl
cXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAgICAgICAgIHNpZCA9IHNlbGYuX3Nlc3Npb25fY29v
a2llKCkKICAgICAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHdp
dGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAg
ICAgICByZXZva2VfYWRtaW5fc2Vzc2lvbihjb25uLCBzaWQpCiAgICAgICAgICAgIHNlY3VyZV9h
dHRyID0gIjsgU2VjdXJlIiBpZiBzZWxmLl9pc19odHRwc19yZXF1ZXN0KCkgZWxzZSAiIgogICAg
ICAgICAgICBjbGVhcl9jb29raWUgPSBmIntBRE1JTl9TRVNTSU9OX0NPT0tJRX09OyBQYXRoPS9h
ZG1pbjsgSHR0cE9ubHk7IFNhbWVTaXRlPUxheHtzZWN1cmVfYXR0cn07IE1heC1BZ2U9MCIKICAg
ICAgICAgICAgYm9keSA9IGpzb24uZHVtcHMoeyJvayI6IFRydWV9LCBlbnN1cmVfYXNjaWk9RmFs
c2UsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkuZW5jb2RlKCJ1dGYtOCIpCiAgICAgICAgICAgIHNl
bGYuX3NlbmRfYnl0ZXMoMjAwLCBib2R5LCAiYXBwbGljYXRpb24vanNvbjsgY2hhcnNldD11dGYt
OCIsIHsiU2V0LUNvb2tpZSI6IGNsZWFyX2Nvb2tpZX0pCiAgICAgICAgICAgIHJldHVybgoKICAg
ICAgICBpZiBzZWxmLmNvbW1hbmQgPT0gIkdFVCIgYW5kIHJlc291cmNlID09ICJyZWRpcmVjdF9h
ZG1pbiI6CiAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMzAyLCBiIiIsICJ0ZXh0L3BsYWlu
OyBjaGFyc2V0PXV0Zi04IiwgeyJMb2NhdGlvbiI6ICIvYWRtaW4ifSkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHNlbGYuY29tbWFuZCA9PSAiR0VUIiBhbmQgcmVzb3VyY2UgPT0gInBh
Z2UiOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX3Jl
YWRvbmx5X2Nvbm5lY3Rpb24oKToKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAg
ICAgICBpZiBub3QgQURNSU5fUEFHRV9QQVRILmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNTAzLCAi566h55CG5ZGY6aG16Z2i5bCa5pyq5a6J6KOF
44CCIikKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMjAwLCBBRE1JTl9QQUdFX1BB
VEgucmVhZF9ieXRlcygpLCAidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAg
ZXhjZXB0IFdlYlJlcXVlc3RFcnJvciBhcyBleGM6CiAgICAgICAgICAgICAgICBpZiBleGMuc3Rh
dHVzID09IDQwMzoKICAgICAgICAgICAgICAgICAgICBzZWxmLl9zZW5kX2xvZ2luX3JlcXVpcmVk
X3BhZ2Uoc3RyKGV4YykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAg
ICByYWlzZQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9z
eXN0ZW0iIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5f
YWRtaW5fcmVhZG9ubHlfY29ubmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAg
ICAgICBwYXlsb2FkID0gd2ViX3N5c3RlbV9wYXlsb2FkKCkKICAgICAgICAgICAgc2VsZi5fc2Vu
ZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291
cmNlID09ICJhcGkvaGlzdG9yeSIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAg
ICAgcGFyYW1zID0gdXJsbGliLnBhcnNlLnBhcnNlX3FzKAogICAgICAgICAgICAgICAgdXJsbGli
LnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucXVlcnksIGtlZXBfYmxhbmtfdmFsdWVzPVRydWUK
ICAgICAgICAgICAgKQogICAgICAgICAgICByYXdfZGF5cyA9IHBhcmFtcy5nZXQoImRheXMiLCBb
IjMwIl0pWzBdLnN0cmlwKCkKICAgICAgICAgICAgaWYgbm90IHJhd19kYXlzOgogICAgICAgICAg
ICAgICAgZGF5cyA9IDMwCiAgICAgICAgICAgIGVsaWYgcmF3X2RheXMuaXNkaWdpdCgpOgogICAg
ICAgICAgICAgICAgZGF5cyA9IGludChyYXdfZGF5cykKICAgICAgICAgICAgZWxzZToKICAgICAg
ICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcigKICAgICAgICAgICAgICAgICAgICA0MDAs
IGYiZGF5cyDlv4XpobvmmK8gMSDliLAge0RBSUxZX1VTQUdFX1JFVEVOVElPTl9EQVlTfSDkuYvp
l7TnmoTmlbTmlbDjgIIiCiAgICAgICAgICAgICAgICApCiAgICAgICAgICAgIHVzZXJuYW1lID0g
cGFyYW1zLmdldCgidXNlcm5hbWUiLCBbIiJdKVswXQogICAgICAgICAgICB3aXRoIHNlbGYuX2Fk
bWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAg
ICAgIHBheWxvYWQgPSB3ZWJfaGlzdG9yeV9wYXlsb2FkKGNvbm4sIGRheXM9ZGF5cywgdXNlcm5h
bWU9dXNlcm5hbWUpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAg
ICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2RpcmVjdC1ydWxl
cy9jaGVjayIgYW5kIHNlbGYuY29tbWFuZCA9PSAiUE9TVCI6CiAgICAgICAgICAgIGRhdGEgPSBz
ZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAgICBkb21haW5zID0gZGF0YS5nZXQoImRvbWFpbnMi
KQogICAgICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShkb21haW5zLCBsaXN0KToKICAgICAgICAg
ICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJkb21haW5zIOW/hemhu+aYr+Wtl+es
puS4suWIl+ihqOOAgiIpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fcmVhZG9ubHlfY29u
bmVjdGlvbigpOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBwYXlsb2FkID0gY2hl
Y2tfZGlyZWN0X2RvbWFpbnMoZG9tYWlucykKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIw
MCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJh
cGkvZGlyZWN0LXJ1bGVzIiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAgICAgICB3
aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToK
ICAgICAgICAgICAgICAgIHBheWxvYWQgPSBkaXJlY3RfcnVsZXNfYXBpX3BheWxvYWQoY29ubikK
ICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvZGlyZWN0LXJ1bGVzIiBhbmQgc2VsZi5j
b21tYW5kID09ICJQVVQiOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAg
ICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9hZG1pbik6
CiAgICAgICAgICAgICAgICBwYXlsb2FkID0gc2F2ZV9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm4s
IGRhdGEpCiAgICAgICAgICAgICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgICAg
ICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCBwYXlsb2FkKQogICAgICAgICAgICByZXR1cm4KCiAg
ICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS91c2VycyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VU
IjoKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIGFk
bWluKToKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHdlYl91c2Vyc19wYXls
b2FkKGNvbm4sIGFkbWluKSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNl
ID09ICJhcGkvdXNlcnMiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBPU1QiOgogICAgICAgICAgICBk
YXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAgICAgdXNlcm5hbWUgPSBkYXRhLmdldCgi
dXNlcm5hbWUiKQogICAgICAgICAgICBxdW90YV9nYiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAg
ICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHVzZXJuYW1lLCBzdHIpIG9yIG5vdCBVU0VSTkFN
RV9SRS5mdWxsbWF0Y2godXNlcm5hbWUpOgogICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVz
dEVycm9yKDQwMCwgIueUqOaIt+WQjeWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WI
kue6v+WSjOi/nuWtl+espu+8jOmVv+W6piAxLTMy44CCIikKICAgICAgICAgICAgaWYgaXNpbnN0
YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGlu
dCwgZmxvYXQpKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLm
tYHph4/pop3luqblv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0LjgIIiKQogICAgICAgICAg
ICBub3RlID0gcGFyc2Vfbm90ZShkYXRhLmdldCgibm90ZSIsICIiKSkgaWYgIm5vdGUiIGluIGRh
dGEgZWxzZSAiIgogICAgICAgICAgICBleHBpcmVzX2F0ID0gcGFyc2VfZXhwaXJlc19hdChkYXRh
LmdldCgiZXhwaXJlc19hdCIsICIiKSkgaWYgImV4cGlyZXNfYXQiIGluIGRhdGEgZWxzZSAiIgog
ICAgICAgICAgICBzdWJfbW9kZSA9IHBhcnNlX3N1Yl9tb2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIs
ICJjYW1wdXMiKSkgaWYgInN1Yl9tb2RlIiBpbiBkYXRhIGVsc2UgImNhbXB1cyIKICAgICAgICAg
ICAgcHJpb3JpdHkgPSBwYXJzZV9wcmlvcml0eShkYXRhLmdldCgicHJpb3JpdHkiLCAic3RhbmRh
cmQiKSwgaXNfYWRtaW49RmFsc2UpIGlmICJwcmlvcml0eSIgaW4gZGF0YSBlbHNlICJzdGFuZGFy
ZCIKICAgICAgICAgICAgYXNzaWduZWRfaXBzID0gKAogICAgICAgICAgICAgICAgcGFyc2VfYXNz
aWduZWRfaXBzKGRhdGEuZ2V0KCJhc3NpZ25lZF9pcHMiLCBbXSksIHZhbGlkYXRlX2F2YWlsYWJs
ZT1UcnVlKQogICAgICAgICAgICAgICAgaWYgImFzc2lnbmVkX2lwcyIgaW4gZGF0YQogICAgICAg
ICAgICAgICAgZWxzZSBbXQogICAgICAgICAgICApCiAgICAgICAgICAgIGRvd25fbWJwcyA9IHBh
cnNlX3NwZWVkX21icHMoZGF0YS5nZXQoImRvd25fbWJwcyIsIDApLCAi5LiL6L295LiK6ZmQIikg
aWYgImRvd25fbWJwcyIgaW4gZGF0YSBlbHNlIDAKICAgICAgICAgICAgdXBfbWJwcyA9IHBhcnNl
X3NwZWVkX21icHMoZGF0YS5nZXQoInVwX21icHMiLCAwKSwgIuS4iuS8oOS4iumZkCIpIGlmICJ1
cF9tYnBzIiBpbiBkYXRhIGVsc2UgMAogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5l
Y3Rpb24oKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIGlmIGNvbm4uZXhlY3V0
ZSgiU0VMRUNUIDEgRlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZl
dGNob25lKCk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwOSwg
IueUqOaIt+W3suWtmOWcqOOAgiIpCiAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKAog
ICAgICAgICAgICAgICAgICAgIGNtZF9hZGQsCiAgICAgICAgICAgICAgICAgICAgY29ubiwKICAg
ICAgICAgICAgICAgICAgICBhcmdwYXJzZS5OYW1lc3BhY2UoCiAgICAgICAgICAgICAgICAgICAg
ICAgIHVzZXJuYW1lPXVzZXJuYW1lLAogICAgICAgICAgICAgICAgICAgICAgICBxdW90YV9nYj1z
dHIocXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgICAgICAgICBub3RlPW5vdGUsCiAgICAgICAg
ICAgICAgICAgICAgICAgIGV4cGlyZXNfYXQ9ZXhwaXJlc19hdCwKICAgICAgICAgICAgICAgICAg
ICAgICAgc3ViX21vZGU9c3ViX21vZGUsCiAgICAgICAgICAgICAgICAgICAgICAgIHByaW9yaXR5
PXByaW9yaXR5LAogICAgICAgICAgICAgICAgICAgICAgICBhc3NpZ25lZF9pcHM9YXNzaWduZWRf
aXBzLAogICAgICAgICAgICAgICAgICAgICAgICBkb3duX21icHM9ZG93bl9tYnBzLAogICAgICAg
ICAgICAgICAgICAgICAgICB1cF9tYnBzPXVwX21icHMsCiAgICAgICAgICAgICAgICAgICAgKSwK
ICAgICAgICAgICAgICAgICkKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMSwgeyJvayI6
IFRydWV9KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9z
ZXJ2ZXItcXVvdGEiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBBVENIIjoKICAgICAgICAgICAgZGF0
YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIGhhc19xdW90YSA9ICJxdW90YV90YiIg
aW4gZGF0YQogICAgICAgICAgICBoYXNfcmVzZXRfZGF5ID0gImJpbGxpbmdfcmVzZXRfZGF5IiBp
biBkYXRhCiAgICAgICAgICAgIGhhc19hdXRvX2Rpc2FibGUgPSAiYXV0b19kaXNhYmxlX292ZXJf
cXVvdGEiIGluIGRhdGEKICAgICAgICAgICAgaGFzX3Fvc19lbmFibGVkID0gInFvc19lbmFibGVk
IiBpbiBkYXRhCiAgICAgICAgICAgIGhhc19xb3NfdG90YWwgPSAicW9zX3RvdGFsX21icHMiIGlu
IGRhdGEKICAgICAgICAgICAgaGFzX3Fvc19wcm9maWxlID0gInFvc19wcm9maWxlIiBpbiBkYXRh
CiAgICAgICAgICAgIGhhc19uaWdodF9lbmFibGVkID0gIm5pZ2h0X2ZyZWVfZW5hYmxlZCIgaW4g
ZGF0YQogICAgICAgICAgICBoYXNfbmlnaHRfc3RhcnQgPSAibmlnaHRfZnJlZV9zdGFydCIgaW4g
ZGF0YQogICAgICAgICAgICBoYXNfbmlnaHRfZW5kID0gIm5pZ2h0X2ZyZWVfZW5kIiBpbiBkYXRh
CiAgICAgICAgICAgIGlmIG5vdCAoCiAgICAgICAgICAgICAgICBoYXNfcXVvdGEKICAgICAgICAg
ICAgICAgIG9yIGhhc19yZXNldF9kYXkKICAgICAgICAgICAgICAgIG9yIGhhc19hdXRvX2Rpc2Fi
bGUKICAgICAgICAgICAgICAgIG9yIGhhc19xb3NfZW5hYmxlZAogICAgICAgICAgICAgICAgb3Ig
aGFzX3Fvc190b3RhbAogICAgICAgICAgICAgICAgb3IgaGFzX3Fvc19wcm9maWxlCiAgICAgICAg
ICAgICAgICBvciBoYXNfbmlnaHRfZW5hYmxlZAogICAgICAgICAgICAgICAgb3IgaGFzX25pZ2h0
X3N0YXJ0CiAgICAgICAgICAgICAgICBvciBoYXNfbmlnaHRfZW5kCiAgICAgICAgICAgICk6CiAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b
5LiA5Liq5pyJ5pWI55qE5pyN5Yqh5Zmo6YWN6aKd44CB6LSm5Y2V44CBUW9T5oiW5aSc6Ze05YWN
6LS55pe25q616K6+572u5a2X5q6144CCIikKICAgICAgICAgICAgcXVvdGFfYnl0ZXM6IGludCB8
IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlmIGhhc19xdW90YToKICAgICAgICAgICAgICAgIHF1
b3RhX3RiID0gZGF0YS5nZXQoInF1b3RhX3RiIikKICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFu
Y2UocXVvdGFfdGIsIGJvb2wpIG9yIG5vdCBpc2luc3RhbmNlKHF1b3RhX3RiLCAoc3RyLCBpbnQs
IGZsb2F0KSk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwg
IuacjeWKoeWZqOaciOa1gemHj+W/hemhu+aYr+aVsOWtl++8jOWNleS9jeS4uiBUQuOAgiIpCiAg
ICAgICAgICAgICAgICBxdW90YV9ieXRlcyA9IHBhcnNlX3NlcnZlcl9xdW90YV90YihzdHIocXVv
dGFfdGIpKQogICAgICAgICAgICByZXNldF9kYXk6IGludCB8IE5vbmUgPSBOb25lCiAgICAgICAg
ICAgIGlmIGhhc19yZXNldF9kYXk6CiAgICAgICAgICAgICAgICByZXNldF9kYXkgPSBwYXJzZV9i
aWxsaW5nX3Jlc2V0X2RheShkYXRhLmdldCgiYmlsbGluZ19yZXNldF9kYXkiKSkKICAgICAgICAg
ICAgYXV0b19kaXNhYmxlOiBib29sIHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX2F1
dG9fZGlzYWJsZToKICAgICAgICAgICAgICAgIHJhd19hdXRvID0gZGF0YS5nZXQoImF1dG9fZGlz
YWJsZV9vdmVyX3F1b3RhIikKICAgICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhd19h
dXRvLCBib29sKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAw
LCAiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEg5b+F6aG75piv5biD5bCU5YC844CCIikKICAgICAg
ICAgICAgICAgIGF1dG9fZGlzYWJsZSA9IHJhd19hdXRvCiAgICAgICAgICAgIG5ld19xb3NfZW5h
YmxlZDogYm9vbCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlmIGhhc19xb3NfZW5hYmxlZDoK
ICAgICAgICAgICAgICAgIHJhd19xb3MgPSBkYXRhLmdldCgicW9zX2VuYWJsZWQiKQogICAgICAg
ICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X3FvcywgYm9vbCk6CiAgICAgICAgICAgICAg
ICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgInFvc19lbmFibGVkIOW/hemhu+aYr+W4
g+WwlOWAvOOAgiIpCiAgICAgICAgICAgICAgICBuZXdfcW9zX2VuYWJsZWQgPSByYXdfcW9zCiAg
ICAgICAgICAgIG5ld19xb3NfdG90YWw6IGludCB8IE5vbmUgPSBOb25lCiAgICAgICAgICAgIGlm
IGhhc19xb3NfdG90YWw6CiAgICAgICAgICAgICAgICBuZXdfcW9zX3RvdGFsID0gcGFyc2VfcW9z
X3RvdGFsX21icHMoZGF0YS5nZXQoInFvc190b3RhbF9tYnBzIikpCiAgICAgICAgICAgIG5ld19x
b3NfcHJvZmlsZTogc3RyIHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX3Fvc19wcm9m
aWxlOgogICAgICAgICAgICAgICAgbmV3X3Fvc19wcm9maWxlID0gcGFyc2VfcW9zX3Byb2ZpbGUo
ZGF0YS5nZXQoInFvc19wcm9maWxlIikpCiAgICAgICAgICAgIG5ld19uaWdodF9lbmFibGVkOiBi
b29sIHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFzX25pZ2h0X2VuYWJsZWQ6CiAgICAg
ICAgICAgICAgICByYXdfbmlnaHQgPSBkYXRhLmdldCgibmlnaHRfZnJlZV9lbmFibGVkIikKICAg
ICAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHJhd19uaWdodCwgYm9vbCk6CiAgICAgICAg
ICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIm5pZ2h0X2ZyZWVfZW5hYmxl
ZCDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAgbmV3X25pZ2h0X2VuYWJs
ZWQgPSByYXdfbmlnaHQKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkg
YXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICBpZiBoYXNfbmlnaHRfc3RhcnQgb3Ig
aGFzX25pZ2h0X2VuZDoKICAgICAgICAgICAgICAgICAgICBjdXJfc3RhcnQsIGN1cl9lbmQgPSBu
aWdodF9mcmVlX3dpbmRvdyhjb25uKQogICAgICAgICAgICAgICAgICAgIHJlcV9zdGFydCA9IGRh
dGEuZ2V0KCJuaWdodF9mcmVlX3N0YXJ0IikgaWYgaGFzX25pZ2h0X3N0YXJ0IGVsc2UgY3VyX3N0
YXJ0CiAgICAgICAgICAgICAgICAgICAgcmVxX2VuZCA9IGRhdGEuZ2V0KCJuaWdodF9mcmVlX2Vu
ZCIpIGlmIGhhc19uaWdodF9lbmQgZWxzZSBjdXJfZW5kCiAgICAgICAgICAgICAgICAgICAgdmFs
aWRhdGVfbmlnaHRfZnJlZV93aW5kb3cocmVxX3N0YXJ0LCByZXFfZW5kKQogICAgICAgICAgICAg
ICAgaWYgcXVvdGFfYnl0ZXMgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0X3Nl
cnZlcl9tb250aGx5X3F1b3RhKGNvbm4sIHF1b3RhX2J5dGVzKQogICAgICAgICAgICAgICAgaWYg
cmVzZXRfZGF5IGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9iaWxsaW5nX3Jl
c2V0X2RheShjb25uLCByZXNldF9kYXkpCiAgICAgICAgICAgICAgICBpZiBhdXRvX2Rpc2FibGUg
aXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2V0X2F1dG9fZGlzYWJsZV9vdmVyX3F1
b3RhKGNvbm4sIGF1dG9fZGlzYWJsZSkKICAgICAgICAgICAgICAgIGlmIG5ld19xb3NfZW5hYmxl
ZCBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRfcW9zX2VuYWJsZWQoY29ubiwg
bmV3X3Fvc19lbmFibGVkKQogICAgICAgICAgICAgICAgaWYgbmV3X3Fvc190b3RhbCBpcyBub3Qg
Tm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRfcW9zX3RvdGFsX21icHMoY29ubiwgbmV3X3Fv
c190b3RhbCkKICAgICAgICAgICAgICAgIGlmIG5ld19xb3NfcHJvZmlsZSBpcyBub3QgTm9uZToK
ICAgICAgICAgICAgICAgICAgICBzZXRfcW9zX3Byb2ZpbGUoY29ubiwgbmV3X3Fvc19wcm9maWxl
KQogICAgICAgICAgICAgICAgaWYgaGFzX25pZ2h0X3N0YXJ0IG9yIGhhc19uaWdodF9lbmQ6CiAg
ICAgICAgICAgICAgICAgICAgc2V0X25pZ2h0X2ZyZWVfd2luZG93KGNvbm4sIHJlcV9zdGFydCwg
cmVxX2VuZCkKICAgICAgICAgICAgICAgIGlmIG5ld19uaWdodF9lbmFibGVkIGlzIG5vdCBOb25l
OgogICAgICAgICAgICAgICAgICAgIHNldF9uaWdodF9mcmVlX2VuYWJsZWQoY29ubiwgbmV3X25p
Z2h0X2VuYWJsZWQpCiAgICAgICAgICAgICAgICByYW5fcnVudGltZSA9IEZhbHNlCiAgICAgICAg
ICAgICAgICBuZWVkc19zdWJfcmVuZGVyID0gKAogICAgICAgICAgICAgICAgICAgIHF1b3RhX2J5
dGVzIGlzIG5vdCBOb25lCiAgICAgICAgICAgICAgICAgICAgb3IgbmV3X25pZ2h0X2VuYWJsZWQg
aXMgbm90IE5vbmUKICAgICAgICAgICAgICAgICAgICBvciBoYXNfbmlnaHRfc3RhcnQKICAgICAg
ICAgICAgICAgICAgICBvciBoYXNfbmlnaHRfZW5kCiAgICAgICAgICAgICAgICApCiAgICAgICAg
ICAgICAgICBpZiBhdXRvX2Rpc2FibGUgaXMgVHJ1ZToKICAgICAgICAgICAgICAgICAgICBwb2xp
Y3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQog
ICAgICAgICAgICAgICAgICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICAgICAgICAg
ICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9cmVtb3ZlZF9wb3J0cyBvciBO
b25lKQogICAgICAgICAgICAgICAgICAgICAgICByYW5fcnVudGltZSA9IFRydWUKICAgICAgICAg
ICAgICAgICAgICBlbGlmIG5lZWRzX3N1Yl9yZW5kZXIgYW5kIGFsbF91c2Vycyhjb25uKToKICAg
ICAgICAgICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKICAgICAgICAg
ICAgICAgIGVsaWYgbmVlZHNfc3ViX3JlbmRlciBhbmQgYWxsX3VzZXJzKGNvbm4pOgogICAgICAg
ICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgICAgICAgICBp
ZiAobmV3X3Fvc19lbmFibGVkIGlzIG5vdCBOb25lIG9yIG5ld19xb3NfdG90YWwgaXMgbm90IE5v
bmUgb3IgbmV3X3Fvc19wcm9maWxlIGlzIG5vdCBOb25lKSBhbmQgbm90IHJhbl9ydW50aW1lOgog
ICAgICAgICAgICAgICAgICAgIHN5bmNfcW9zX2FuZF90Y19saW1pdHMoY29ubikKICAgICAgICAg
ICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9KQogICAgICAgICAgICByZXR1cm4K
CiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10rKS9yZXNldC1j
cmVkZW50aWFscyIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQg
PT0gIlBPU1QiOgogICAgICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAg
ICAgICAgICB1c2VybmFtZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQog
ICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29ubiwgX2FkbWlu
KToKICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJuYW1lKQog
ICAgICAgICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAgICAgICAgICAgIHJh
aXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLkuI3og73lnKjnvZHpobXkuK3ph43nva7nrqHnkIbl
kZjlh63mja7jgIIiKQogICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9
RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgbmV3X3Rva2VuID0g
c2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICAgICAgICAgICAgICBuZXdfcGFzc3dvcmQgPSBzZWNy
ZXRzLnRva2VuX2hleCgzMikKICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAg
ICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCB0b2tlbj0/LCBwYXNzd29yZD0/LCB1cGRhdGVk
X2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgKG5ld190b2tlbiwgbmV3X3Bh
c3N3b3JkLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICApCiAgICAgICAg
ICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4p
CiAgICAgICAgICAgICAgICB1cGRhdGVkX3JvdyA9IGdldF91c2VyKGNvbm4sIHVzZXJuYW1lKQog
ICAgICAgICAgICAgICAgc3Vic2NyaXB0aW9uID0gdXNlcl9saW5rKHVwZGF0ZWRfcm93KQogICAg
ICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZSwgInVzZXJuYW1lIjogdXNl
cm5hbWUsICJzdWJzY3JpcHRpb24iOiBzdWJzY3JpcHRpb259KQogICAgICAgICAgICByZXR1cm4K
CiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10rKS9kaXJlY3Qt
cnVsZXMiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5kID09ICJQ
QVRDSCI6CiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVvdGUobWF0Y2gu
Z3JvdXAoMSkpCiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAgICAgICAg
ICBncm91cHMgPSB2YWxpZGF0ZV9kaXJlY3RfcnVsZV9ncm91cHNfaW5wdXQoZGF0YS5nZXQoImdy
b3VwcyIpKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24oKSBhcyAoY29u
biwgX2FkbWluKToKICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVz
ZXJuYW1lKQogICAgICAgICAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAgICAgICAg
ICJVUERBVEUgdXNlcnMgU0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0/LCB1cGRhdGVkX2F0PT8gV0hF
UkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgKGpzb24uZHVtcHMoZ3JvdXBzLCBzZXBhcmF0
b3JzPSgiLCIsICI6IikpLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICAp
CiAgICAgICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICByZW5kZXJfc3Vi
c2NyaXB0aW9ucyhjb25uKQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjog
VHJ1ZSwgInVzZXJuYW1lIjogdXNlcm5hbWUsICJkaXJlY3RfcnVsZV9ncm91cHMiOiBncm91cHN9
KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkv
dXNlcnMvKFteL10rKS8ocXVvdGF8c3RhdHVzfHByb2ZpbGUpIiwgcmVzb3VyY2UpCiAgICAgICAg
aWYgbWF0Y2ggYW5kIHNlbGYuY29tbWFuZCA9PSAiUEFUQ0giOgogICAgICAgICAgICB1c2VybmFt
ZSA9IHVybGxpYi5wYXJzZS51bnF1b3RlKG1hdGNoLmdyb3VwKDEpKQogICAgICAgICAgICBvcGVy
YXRpb24gPSBtYXRjaC5ncm91cCgyKQogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5
KCkKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKCkgYXMgKGNvbm4sIF9h
ZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFt
ZSkKICAgICAgICAgICAgICAgIGlmIG9wZXJhdGlvbiA9PSAicXVvdGEiOgogICAgICAgICAgICAg
ICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAgICAgICAgICAgICAgICAg
ICBpZiBpc2luc3RhbmNlKHF1b3RhX2diLCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV9n
YiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJS
ZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6
IEdC44CCIikKICAgICAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKGNtZF9xdW90YSwg
Y29ubiwgYXJncGFyc2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1lLCBxdW90YV9nYj1zdHIo
cXVvdGFfZ2IpKSkKICAgICAgICAgICAgICAgIGVsaWYgb3BlcmF0aW9uID09ICJzdGF0dXMiOgog
ICAgICAgICAgICAgICAgICAgIGVuYWJsZWQgPSBkYXRhLmdldCgiZW5hYmxlZCIpCiAgICAgICAg
ICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UoZW5hYmxlZCwgYm9vbCk6CiAgICAgICAgICAg
ICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJlbmFibGVkIOW/hemhu+aY
r+W4g+WwlOWAvOOAgiIpCiAgICAgICAgICAgICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgog
ICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO9
5Zyo572R6aG15Lit5YGc55So566h55CG5ZGY44CCIikKICAgICAgICAgICAgICAgICAgICBzZWxm
Ll9xdWlldF9jYWxsKGNtZF90b2dnbGUsIGNvbm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFt
ZT11c2VybmFtZSksIGVuYWJsZWQpCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAg
ICAgICAgIHVwZGF0ZXM6IGRpY3Rbc3RyLCBvYmplY3RdID0ge30KICAgICAgICAgICAgICAgICAg
ICBpZ25vcmVkX2FkbWluX2RlZmF1bHRzID0gRmFsc2UKICAgICAgICAgICAgICAgICAgICBhZG1p
bl9ndWFyZF9tc2cgPSAi566h55CG5ZGY5Lqr5pyJ5pyA6auY5LyY5YWI57qn77yM5LiN5Y+X6ZmQ
6YCf44CBSVAg5YiG6YWN44CB5YiG57qn5oiW5Yiw5pyf6ZmQ5Yi244CCIgogICAgICAgICAgICAg
ICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgIm5v
dGUiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVzWyJub3RlIl0g
PSBwYXJzZV9ub3RlKGRhdGEuZ2V0KCJub3RlIikpCiAgICAgICAgICAgICAgICAgICAgICAgIGlm
ICJzdWJfbW9kZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNb
InN1Yl9tb2RlIl0gPSBwYXJzZV9zdWJfbW9kZShkYXRhLmdldCgic3ViX21vZGUiKSkKICAgICAg
ICAgICAgICAgICAgICAgICAgaWYgInF1b3RhX2diIiBpbiBkYXRhOgogICAgICAgICAgICAgICAg
ICAgICAgICAgICAgcXVvdGFfZ2IgPSBkYXRhLmdldCgicXVvdGFfZ2IiKQogICAgICAgICAgICAg
ICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5z
dGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd5bqm5b+F6aG7
5piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgICAgICAgICAgICAgICAg
IGlmIHBhcnNlX3F1b3RhX2diKHN0cihxdW90YV9nYikpICE9IDA6CiAgICAgICAgICAgICAgICAg
ICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgYWRtaW5fZ3VhcmRfbXNn
KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IFRy
dWUKICAgICAgICAgICAgICAgICAgICAgICAgaWYgImRvd25fbWJwcyIgaW4gZGF0YToKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIGlmIHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoImRvd25f
bWJwcyIpLCAi5LiL6L295LiK6ZmQIikgIT0gMDoKICAgICAgICAgICAgICAgICAgICAgICAgICAg
ICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBhZG1pbl9ndWFyZF9tc2cpCiAgICAgICAg
ICAgICAgICAgICAgICAgICAgICBpZ25vcmVkX2FkbWluX2RlZmF1bHRzID0gVHJ1ZQogICAgICAg
ICAgICAgICAgICAgICAgICBpZiAidXBfbWJwcyIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgIGlmIHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoInVwX21icHMiKSwgIuS4iuS8
oOS4iumZkCIpICE9IDA6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2Vi
UmVxdWVzdEVycm9yKDQwMCwgYWRtaW5fZ3VhcmRfbXNnKQogICAgICAgICAgICAgICAgICAgICAg
ICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IFRydWUKICAgICAgICAgICAgICAgICAgICAg
ICAgaWYgImFzc2lnbmVkX2lwcyIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAg
IGlmIHBhcnNlX2Fzc2lnbmVkX2lwcyhkYXRhLmdldCgiYXNzaWduZWRfaXBzIiksIHZhbGlkYXRl
X2F2YWlsYWJsZT1GYWxzZSk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwMCwgYWRtaW5fZ3VhcmRfbXNnKQogICAgICAgICAgICAgICAgICAg
ICAgICAgICAgaWdub3JlZF9hZG1pbl9kZWZhdWx0cyA9IFRydWUKICAgICAgICAgICAgICAgICAg
ICAgICAgaWYgImV4cGlyZXNfYXQiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAg
ICBpZiBwYXJzZV9leHBpcmVzX2F0KGRhdGEuZ2V0KCJleHBpcmVzX2F0IikpICE9ICIiOgogICAg
ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsIGFk
bWluX2d1YXJkX21zZykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlnbm9yZWRfYWRtaW5f
ZGVmYXVsdHMgPSBUcnVlCiAgICAgICAgICAgICAgICAgICAgICAgIGlmICJwcmlvcml0eSIgaW4g
ZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhd19wcmlvID0gZGF0YS5nZXQoInBy
aW9yaXR5IikKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIHJhd19wcmlvIG5vdCBpbiAo
Tm9uZSwgIiIsICJhZG1pbiIpOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MDAsIGFkbWluX2d1YXJkX21zZykKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgIGlnbm9yZWRfYWRtaW5fZGVmYXVsdHMgPSBUcnVlCiAgICAgICAgICAgICAgICAg
ICAgICAgIGlmIG5vdCB1cGRhdGVzOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgaWdu
b3JlZF9hZG1pbl9kZWZhdWx0czoKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxm
Ll9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgICAgICAgICAgICAgICAg
ICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0
RXJyb3IoNDAwLCAi6K+36Iez5bCR5o+Q5L6b5LiA5Liq6KaB5L+u5pS555qE55So5oi35bGe5oCn
44CCIikKICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICBp
ZiAicXVvdGFfZ2IiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBxdW90YV9n
YiA9IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBp
c2luc3RhbmNlKHF1b3RhX2diLCBib29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV9nYiwgKHN0
ciwgaW50LCBmbG9hdCkpOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/pop3luqblv4XpobvmmK/mlbDlrZfvvIzljZXkvY3k
uLogR0LjgIIiKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sicXVvdGFfYnl0
ZXMiXSA9IHBhcnNlX3F1b3RhX2diKHN0cihxdW90YV9nYikpCiAgICAgICAgICAgICAgICAgICAg
ICAgIGlmICJub3RlIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRl
c1sibm90ZSJdID0gcGFyc2Vfbm90ZShkYXRhLmdldCgibm90ZSIpKQogICAgICAgICAgICAgICAg
ICAgICAgICBpZiAiZXhwaXJlc19hdCIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAg
ICAgIHVwZGF0ZXNbImV4cGlyZXNfYXQiXSA9IHBhcnNlX2V4cGlyZXNfYXQoZGF0YS5nZXQoImV4
cGlyZXNfYXQiKSkKICAgICAgICAgICAgICAgICAgICAgICAgaWYgInN1Yl9tb2RlIiBpbiBkYXRh
OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1sic3ViX21vZGUiXSA9IHBhcnNl
X3N1Yl9tb2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIpKQogICAgICAgICAgICAgICAgICAgICAgICBp
ZiAicHJpb3JpdHkiIGluIGRhdGE6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJwcmlvcml0eSJdID0gcGFyc2VfcHJpb3JpdHkoZGF0YS5nZXQoInByaW9yaXR5IiksIGlzX2Fk
bWluPUZhbHNlKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAiYXNzaWduZWRfaXBzIiBpbiBk
YXRhOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFyc2VkX2lwcyA9IHBhcnNlX2Fzc2ln
bmVkX2lwcyhkYXRhLmdldCgiYXNzaWduZWRfaXBzIiksIHZhbGlkYXRlX2F2YWlsYWJsZT1UcnVl
KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgdXBkYXRlc1siYXNzaWduZWRfaXBzIl0gPSBq
c29uLmR1bXBzKHBhcnNlZF9pcHMsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSkKICAgICAgICAgICAg
ICAgICAgICAgICAgaWYgImRvd25fbWJwcyIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAg
ICAgICAgIHVwZGF0ZXNbImRvd25fbWJwcyJdID0gcGFyc2Vfc3BlZWRfbWJwcyhkYXRhLmdldCgi
ZG93bl9tYnBzIiksICLkuIvovb3kuIrpmZAiKQogICAgICAgICAgICAgICAgICAgICAgICBpZiAi
dXBfbWJwcyIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbInVw
X21icHMiXSA9IHBhcnNlX3NwZWVkX21icHMoZGF0YS5nZXQoInVwX21icHMiKSwgIuS4iuS8oOS4
iumZkCIpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIG5vdCB1cGRhdGVzOgogICAgICAgICAg
ICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIuivt+iHs+WwkeaP
kOS+m+S4gOS4quimgeS/ruaUueeahOeUqOaIt+WxnuaAp+OAgiIpCiAgICAgICAgICAgICAgICAg
ICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNl
KQogICAgICAgICAgICAgICAgICAgIHVwZGF0ZXNbInVwZGF0ZWRfYXQiXSA9IG5vd19pc28oKQog
ICAgICAgICAgICAgICAgICAgIGFzc2lnbm1lbnRzID0gIiwgIi5qb2luKGYie2NvbH09PyIgZm9y
IGNvbCBpbiB1cGRhdGVzKQogICAgICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAg
ICAgICAgICAgICAgICAgICAgZiJVUERBVEUgdXNlcnMgU0VUIHthc3NpZ25tZW50c30gV0hFUkUg
aWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgICAgICgqdXBkYXRlcy52YWx1ZXMoKSwgcm93WyJp
ZCJdKSwKICAgICAgICAgICAgICAgICAgICApCiAgICAgICAgICAgICAgICAgICAgY29ubi5jb21t
aXQoKQogICAgICAgICAgICAgICAgICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25uLCB1c2VybmFt
ZSkKICAgICAgICAgICAgICAgICAgICByZWNvdmVyZWQgPSBtYXliZV9yZWNvdmVyX3VzZXIoY29u
biwgdXBkYXRlZCkKICAgICAgICAgICAgICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9w
b3J0cyA9ICgKICAgICAgICAgICAgICAgICAgICAgICAgKEZhbHNlLCBbXSkgaWYgcmVjb3ZlcmVk
IGVsc2UgZW5mb3JjZV91c2VyX3BvbGljaWVzKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgKQog
ICAgICAgICAgICAgICAgICAgIG5lZWRzX3J1bnRpbWUgPSBhbnkoayBpbiB1cGRhdGVzIGZvciBr
IGluICgiYXNzaWduZWRfaXBzIiwgImRvd25fbWJwcyIsICJ1cF9tYnBzIiwgInByaW9yaXR5Iikp
CiAgICAgICAgICAgICAgICAgICAgaWYgcmVjb3ZlcmVkIG9yIHBvbGljeV9jaGFuZ2VkIG9yIG5l
ZWRzX3J1bnRpbWU6CiAgICAgICAgICAgICAgICAgICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubiwg
cmVtb3ZlZF9wb3J0cz1yZW1vdmVkX3BvcnRzIG9yIE5vbmUpCiAgICAgICAgICAgICAgICAgICAg
ZWxpZiBhbnkoayBpbiB1cGRhdGVzIGZvciBrIGluICgicXVvdGFfYnl0ZXMiLCAiZXhwaXJlc19h
dCIsICJzdWJfbW9kZSIpKToKICAgICAgICAgICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlw
dGlvbnMoY29ubikKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9
KQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkv
dXNlcnMvKFteL10rKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1h
bmQgPT0gIkRFTEVURSI6CiAgICAgICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygp
CiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVvdGUobWF0Y2guZ3JvdXAo
MSkpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbigpIGFzIChjb25uLCBf
YWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3VzZXIoY29ubiwgdXNlcm5h
bWUpCiAgICAgICAgICAgICAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgICAgICAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIuS4jeiDveWIoOmZpOW9k+WJjeeuoeeQhuWR
mOOAgiIpCiAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKGNtZF9kZWxldGUsIGNvbm4s
IGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFtZT11c2VybmFtZSwgeWVzPVRydWUpKQogICAgICAg
ICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZX0pCiAgICAgICAgICAgIHJldHVy
bgoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi6aG16Z2i5oiW5o6l5Y+j5LiN
5a2Y5Zyo44CCIikKCiAgICBkZWYgX2hhbmRsZShzZWxmKSAtPiBOb25lOgogICAgICAgIF9yZWxv
YWRfbG9jYWwuZGVmZXIgPSBUcnVlCiAgICAgICAgX3JlbG9hZF9sb2NhbC5wZW5kaW5nID0gRmFs
c2UKICAgICAgICB0cnk6CiAgICAgICAgICAgIHNlbGYuX2Rpc3BhdGNoKCkKICAgICAgICBleGNl
cHQgV2ViUmVxdWVzdEVycm9yIGFzIGV4YzoKICAgICAgICAgICAgc2VsZi5fZXJyb3IoZXhjLnN0
YXR1cywgc3RyKGV4YykpCiAgICAgICAgZXhjZXB0IE1hbmFnZXJFcnJvciBhcyBleGM6CiAgICAg
ICAgICAgIHNlbGYuX2Vycm9yKDQwMCwgc3RyKGV4YykpCiAgICAgICAgZXhjZXB0IChPU0Vycm9y
LCBzcWxpdGUzLkVycm9yLCBzdWJwcm9jZXNzLlN1YnByb2Nlc3NFcnJvcik6CiAgICAgICAgICAg
IHNlbGYuX2Vycm9yKDUwMCwgIuacjeWKoeWZqOWkhOeQhuivt+axguWksei0peOAguivt+afpeec
iyBzYi11c2VyLXdlYiDmnI3liqHml6Xlv5fjgIIiKQogICAgICAgIGZpbmFsbHk6CiAgICAgICAg
ICAgIHBlbmRpbmcgPSBib29sKGdldGF0dHIoX3JlbG9hZF9sb2NhbCwgInBlbmRpbmciLCBGYWxz
ZSkpCiAgICAgICAgICAgIF9yZWxvYWRfbG9jYWwuZGVmZXIgPSBGYWxzZQogICAgICAgICAgICBf
cmVsb2FkX2xvY2FsLnBlbmRpbmcgPSBGYWxzZQogICAgICAgICAgICBpZiBwZW5kaW5nOgogICAg
ICAgICAgICAgICAgc2NoZWR1bGVfZGVmZXJyZWRfc2luZ19ib3hfcmVsb2FkKCkKCiAgICBkb19H
RVQgPSBfaGFuZGxlCiAgICBkb19QT1NUID0gX2hhbmRsZQogICAgZG9fUFVUID0gX2hhbmRsZQog
ICAgZG9fUEFUQ0ggPSBfaGFuZGxlCiAgICBkb19ERUxFVEUgPSBfaGFuZGxlCgoKZGVmIGNyZWF0
ZV93ZWJfc2VydmVyKHBvcnQ6IGludCA9IFdFQl9QT1JULCBob3N0OiBzdHIgPSBXRUJfSE9TVCkg
LT4gU2JVc2VyV2ViU2VydmVyOgogICAgcmV0dXJuIFNiVXNlcldlYlNlcnZlcigoaG9zdCwgcG9y
dCksIEFkbWluV2ViSGFuZGxlcikKCgpkZWYgY21kX3dlYihhcmdzOiBhcmdwYXJzZS5OYW1lc3Bh
Y2UpIC0+IE5vbmU6CiAgICBpZiBub3QgMSA8PSBhcmdzLnBvcnQgPD0gNjU1MzU6CiAgICAgICAg
cmFpc2UgTWFuYWdlckVycm9yKCLnvZHpobXmnI3liqHnq6/lj6Plv4XpobvlnKggMS02NTUzNSDk
uYvpl7TjgIIiKQogICAgaWYgbm90IEFETUlOX1BBR0VfUEFUSC5pc19maWxlKCk6CiAgICAgICAg
cmFpc2UgTWFuYWdlckVycm9yKGYi566h55CG5ZGY6aG16Z2i5paH5Lu25LiN5a2Y5Zyo77yae0FE
TUlOX1BBR0VfUEFUSH0iKQogICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdCgpKToK
ICAgICAgICBwYXNzCiAgICBzZXJ2ZXIgPSBjcmVhdGVfd2ViX3NlcnZlcihhcmdzLnBvcnQpCiAg
ICBwcmludChmIueuoeeQhuWRmOe9kemhteacjeWKoeato+WcqOebkeWQrCB7V0VCX0hPU1R9Onth
cmdzLnBvcnR9IiwgZmx1c2g9VHJ1ZSkKICAgIHRyeToKICAgICAgICBzZXJ2ZXIuc2VydmVfZm9y
ZXZlcihwb2xsX2ludGVydmFsPTAuNSkKICAgIGV4Y2VwdCBLZXlib2FyZEludGVycnVwdDoKICAg
ICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAgICAgIHNlcnZlci5zZXJ2ZXJfY2xvc2UoKQogICAg
ICAgIHBlbmRpbmdfdGltZXI6IHRocmVhZGluZy5UaW1lciB8IE5vbmUgPSBOb25lCiAgICAgICAg
d2l0aCBfcmVsb2FkX3RpbWVyX2xvY2s6CiAgICAgICAgICAgIGlmIF9yZWxvYWRfdGltZXIgaXMg
bm90IE5vbmU6CiAgICAgICAgICAgICAgICBwZW5kaW5nX3RpbWVyID0gX3JlbG9hZF90aW1lcgog
ICAgICAgICAgICAgICAgX3JlbG9hZF90aW1lciA9IE5vbmUKICAgICAgICAgICAgICAgIHBlbmRp
bmdfdGltZXIuY2FuY2VsKCkKICAgICAgICBpZiBwZW5kaW5nX3RpbWVyIGlzIG5vdCBOb25lIGFu
ZCBub3QgRFJZX1JVTjoKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgd2l0aCBwcm9j
ZXNzX2xvY2soKToKICAgICAgICAgICAgICAgICAgICByZWxvYWRfc2luZ19ib3goKQogICAgICAg
ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcGFzcwoKCmRlZiBidWlsZF9w
YXJzZXIoKSAtPiBhcmdwYXJzZS5Bcmd1bWVudFBhcnNlcjoKICAgIHBhcnNlciA9IGFyZ3BhcnNl
LkFyZ3VtZW50UGFyc2VyKHByb2c9InNiLXVzZXIiLCBkZXNjcmlwdGlvbj0ic2luZy1ib3ggSHlz
dGVyaWEyL1RVSUMg5aSa55So5oi35LiO5rWB6YeP566h55CGIikKICAgIHN1YiA9IHBhcnNlci5h
ZGRfc3VicGFyc2VycyhkZXN0PSJjb21tYW5kIiwgcmVxdWlyZWQ9VHJ1ZSkKICAgIHN1Yi5hZGRf
cGFyc2VyKCJpbml0IiwgaGVscD0i5Yid5aeL5YyW5pWw5o2u5bqT5LiO6K6h5pWw6KeE5YiZIikK
ICAgIGFkZCA9IHN1Yi5hZGRfcGFyc2VyKCJhZGQiLCBoZWxwPSLliJvlu7rnlKjmiLfvvJvnrKzk
uIDkuKrnlKjmiLfoh6rliqjmiJDkuLrnrqHnkIblkZgiKQogICAgYWRkLmFkZF9hcmd1bWVudCgi
dXNlcm5hbWUiKQogICAgYWRkLmFkZF9hcmd1bWVudCgicXVvdGFfZ2IiLCBoZWxwPSLmtYHph4/p
op3luqbvvIzljZXkvY0gR0LvvJswIOihqOekuuS4jemZkOmHjyIpCiAgICBzdWIuYWRkX3BhcnNl
cigibGlzdCIsIGhlbHA9IuWIl+WHuuWFqOmDqOeUqOaIt+WSjOaAu+a1gemHjyIpCiAgICBzaG93
ID0gc3ViLmFkZF9wYXJzZXIoInNob3ciLCBoZWxwPSLmn6XnnIvnlKjmiLfjgIHlr4bnoIHlkozo
rqLpmIUgVVJMIikKICAgIHNob3cuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YSA9
IHN1Yi5hZGRfcGFyc2VyKCJxdW90YSIsIGhlbHA9IuS/ruaUueeUqOaIt+a1gemHj+mineW6piIp
CiAgICBxdW90YS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIHF1b3RhLmFkZF9hcmd1bWVu
dCgicXVvdGFfZ2IiKQogICAgcmVzZXQgPSBzdWIuYWRkX3BhcnNlcigicmVzZXQiLCBoZWxwPSLm
uIXpm7bnlKjmiLfntK/orqHmtYHph48iKQogICAgcmVzZXQuYWRkX2FyZ3VtZW50KCJ1c2VybmFt
ZSIpCiAgICBlbmFibGUgPSBzdWIuYWRkX3BhcnNlcigiZW5hYmxlIiwgaGVscD0i5ZCv55So55So
5oi3IikKICAgIGVuYWJsZS5hZGRfYXJndW1lbnQoInVzZXJuYW1lIikKICAgIGRpc2FibGUgPSBz
dWIuYWRkX3BhcnNlcigiZGlzYWJsZSIsIGhlbHA9IuWBnOeUqOeUqOaItyIpCiAgICBkaXNhYmxl
LmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgZGVsZXRlID0gc3ViLmFkZF9wYXJzZXIoImRl
bGV0ZSIsIGhlbHA9IuWIoOmZpOeUqOaItyIpCiAgICBkZWxldGUuYWRkX2FyZ3VtZW50KCJ1c2Vy
bmFtZSIpCiAgICBkZWxldGUuYWRkX2FyZ3VtZW50KCItLXllcyIsIGFjdGlvbj0ic3RvcmVfdHJ1
ZSIpCiAgICByb3RhdGVfdG9rZW4gPSBzdWIuYWRkX3BhcnNlcigicm90YXRlLXRva2VuIiwgaGVs
cD0i6L2u5o2i6K6i6ZiFIFVSTCIpCiAgICByb3RhdGVfdG9rZW4uYWRkX2FyZ3VtZW50KCJ1c2Vy
bmFtZSIpCiAgICByb3RhdGVfcGFzc3dvcmQgPSBzdWIuYWRkX3BhcnNlcigicm90YXRlLXBhc3N3
b3JkIiwgaGVscD0i6L2u5o2iIEh5c3RlcmlhMi9UVUlDIOWvhueggSIpCiAgICByb3RhdGVfcGFz
c3dvcmQuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBzdWIuYWRkX3BhcnNlcigiY29sbGVj
dCIsIGhlbHA9YXJncGFyc2UuU1VQUFJFU1MpCiAgICBzdWIuYWRkX3BhcnNlcigiY2xlYW51cCIs
IGhlbHA9YXJncGFyc2UuU1VQUFJFU1MpCiAgICBzdWIuYWRkX3BhcnNlcigicmVuZGVyIiwgaGVs
cD0i6YeN5bu65YWo6YOo55So5oi36YWN572uIikKICAgIHN1Yi5hZGRfcGFyc2VyKCJsb2dpbi11
cmwiLCBoZWxwPSLnlJ/miJAgNSDliIbpkp/mnInmlYjnmoTkuIDmrKHmgKfnrqHnkIblkZjnvZHp
obXnmbvlvZXpk77mjqUiKQogICAgd2ViID0gc3ViLmFkZF9wYXJzZXIoIndlYiIsIGhlbHA9Iui/
kOihjOS7hemZkOacrOacuuiuv+mXrueahOeuoeeQhuWRmOe9kemhteWQjuerryIpCiAgICB3ZWIu
YWRkX2FyZ3VtZW50KCItLXBvcnQiLCB0eXBlPWludCwgZGVmYXVsdD1XRUJfUE9SVCkKICAgIHJl
dHVybiBwYXJzZXIKCgpkZWYgbWFpbigpIC0+IGludDoKICAgIG9zLnVtYXNrKDBvMDc3KQogICAg
cGFyc2VyID0gYnVpbGRfcGFyc2VyKCkKICAgIGFyZ3MgPSBwYXJzZXIucGFyc2VfYXJncygpCiAg
ICB0cnk6CiAgICAgICAgaWYgYXJncy5jb21tYW5kID09ICJ3ZWIiOgogICAgICAgICAgICBjbWRf
d2ViKGFyZ3MpCiAgICAgICAgICAgIHJldHVybiAwCiAgICAgICAgd2l0aCBwcm9jZXNzX2xvY2so
KToKICAgICAgICAgICAgd2l0aCBjb25uZWN0KCkgYXMgY29ubjoKICAgICAgICAgICAgICAgIGhh
bmRsZXJzID0gewogICAgICAgICAgICAgICAgICAgICJpbml0IjogY21kX2luaXQsCiAgICAgICAg
ICAgICAgICAgICAgImFkZCI6IGNtZF9hZGQsCiAgICAgICAgICAgICAgICAgICAgImxpc3QiOiBj
bWRfbGlzdCwKICAgICAgICAgICAgICAgICAgICAic2hvdyI6IGNtZF9zaG93LAogICAgICAgICAg
ICAgICAgICAgICJxdW90YSI6IGNtZF9xdW90YSwKICAgICAgICAgICAgICAgICAgICAicmVzZXQi
OiBjbWRfcmVzZXQsCiAgICAgICAgICAgICAgICAgICAgImVuYWJsZSI6IGxhbWJkYSBjLCBhOiBj
bWRfdG9nZ2xlKGMsIGEsIFRydWUpLAogICAgICAgICAgICAgICAgICAgICJkaXNhYmxlIjogbGFt
YmRhIGMsIGE6IGNtZF90b2dnbGUoYywgYSwgRmFsc2UpLAogICAgICAgICAgICAgICAgICAgICJk
ZWxldGUiOiBjbWRfZGVsZXRlLAogICAgICAgICAgICAgICAgICAgICJyb3RhdGUtdG9rZW4iOiBs
YW1iZGEgYywgYTogY21kX3JvdGF0ZShjLCBhLCAidG9rZW4iKSwKICAgICAgICAgICAgICAgICAg
ICAicm90YXRlLXBhc3N3b3JkIjogbGFtYmRhIGMsIGE6IGNtZF9yb3RhdGUoYywgYSwgInBhc3N3
b3JkIiksCiAgICAgICAgICAgICAgICAgICAgImNvbGxlY3QiOiBjbWRfY29sbGVjdCwKICAgICAg
ICAgICAgICAgICAgICAiY2xlYW51cCI6IGNtZF9jbGVhbnVwLAogICAgICAgICAgICAgICAgICAg
ICJyZW5kZXIiOiBjbWRfcmVuZGVyLAogICAgICAgICAgICAgICAgICAgICJsb2dpbi11cmwiOiBj
bWRfbG9naW5fdXJsLAogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgaGFuZGxlcnNb
YXJncy5jb21tYW5kXShjb25uLCBhcmdzKQogICAgICAgIHJldHVybiAwCiAgICBleGNlcHQgKE1h
bmFnZXJFcnJvciwgT1NFcnJvciwgc3FsaXRlMy5FcnJvciwgc3VicHJvY2Vzcy5TdWJwcm9jZXNz
RXJyb3IpIGFzIGV4YzoKICAgICAgICBwcmludChmIumUmeivr++8mntleGN9IiwgZmlsZT1zeXMu
c3RkZXJyKQogICAgICAgIHJldHVybiAxCgoKaWYgX19uYW1lX18gPT0gIl9fbWFpbl9fIjoKICAg
IHJhaXNlIFN5c3RlbUV4aXQobWFpbigpKQo=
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
ICAgICAgPC9mb3JtPgoKICAgICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9Im5pZ2h0
LWZyZWUtZm9ybSIgc3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6MTZweCI+CiAgICAgICAgICA8ZGl2
IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6ZmxleC1zdGFydDtqdXN0aWZ5LWNvbnRl
bnQ6c3BhY2UtYmV0d2VlbjtnYXA6MTJweDtmbGV4LXdyYXA6d3JhcCI+CiAgICAgICAgICAgIDxk
aXY+CiAgICAgICAgICAgICAgPGgyIHN0eWxlPSJtYXJnaW46MDtmb250LXNpemU6MTdweCI+5aSc
6Ze05qCh5Zut572R5YWN6LS55pe25q6155u06L+ePC9oMj4KICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbi10b3A6NHB4Ij7lr7nmiYDmnInjgIzmoKHlm63lhY3m
tYHjgI3orqLpmIXnu5/kuIDnlJ/mlYjvvIjljJfkuqzml7bpl7RVVEMrOO+8ie+8m+OAjOW4uOin
hOWIhua1geOAjeeUqOaIt+WFqOWkqeWbveWGheebtOi/nuS4jeWPl+W9seWTjTwvZGl2PgogICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlIiBpZD0ibmlnaHQt
ZnJlZS1iYWRnZSI+5bey5YWz6ZetPC9zcGFuPgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAg
PGRpdiBjbGFzcz0ic3dpdGNoLXJvdyI+CiAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAg
PGRpdiBzdHlsZT0iZm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NjAwIj7lkK/nlKjlpJzpl7Tl
hY3otLnml7bmrrXoh6rliqjnm7Tov57kuI7lpJbnvZHlj4zmoIjmi6nkvJg8L2Rpdj4KICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+5YWN6LS55pe25q615YaF5Zu95YaF572R56uZ5LiO
UVEv5b6u5L+h6Ieq5Yqo6LWw5pys5ZywRElSRUNU55u06L+e77yM5aSW572R6Ieq5Yqo5pS+5byA
SVB2NCtJUHY26IqC54K55rWL6YCf5oup5LyYPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2giIHR5cGU9ImJ1dHRvbiIgaWQ9InNldC1uaWdo
dC1lbmFibGVkIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iZmFsc2UiIGFyaWEtbGFiZWw9
IuWQr+eUqOWknOmXtOWFjei0ueaXtuauteiHquWKqOebtOi/nuS4juWklue9keWPjOagiOaLqeS8
mCI+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJmaWVs
ZCI+CiAgICAgICAgICAgIDxsYWJlbD7moKHlm63nvZHlhY3otLnml7bpl7TmrrXvvIgyNOWwj+aX
tuWItiBISDpNTe+8jOaUr+aMgei3qOWNiOWknO+8jOWMl+S6rOaXtumXtFVUQys477yJPC9sYWJl
bD4KICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtZ3JpZCI+CiAgICAgICAgICAgICAgPGRp
diBjbGFzcz0ic3BlZWQtc3ViIj4KICAgICAgICAgICAgICAgIDxzcGFuPuW8gOWni+aXtumXtDwv
c3Bhbj4KICAgICAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJzZXQtbmlnaHQt
c3RhcnQiIHR5cGU9InRleHQiIG1heGxlbmd0aD0iNSIgdmFsdWU9IjAwOjAwIiBwbGFjZWhvbGRl
cj0iMDA6MDAiIGlucHV0bW9kZT0ibnVtZXJpYyIgYXV0b2NvbXBsZXRlPSJvZmYiIHJlcXVpcmVk
PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1
YiI+CiAgICAgICAgICAgICAgICA8c3Bhbj7nu5PmnZ/ml7bpl7Q8L3NwYW4+CiAgICAgICAgICAg
ICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0ic2V0LW5pZ2h0LWVuZCIgdHlwZT0idGV4dCIg
bWF4bGVuZ3RoPSI1IiB2YWx1ZT0iMDU6MDAiIHBsYWNlaG9sZGVyPSIwNTowMCIgaW5wdXRtb2Rl
PSJudW1lcmljIiBhdXRvY29tcGxldGU9Im9mZiIgcmVxdWlyZWQ+CiAgICAgICAgICAgICAgPC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJwcmVzZXQtcm93
IiBpZD0ibmlnaHQtcHJlc2V0cyI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0
LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1uaWdodC1zdGFydD0iMDA6MDAiIGRhdGEtbmlnaHQt
ZW5kPSIwNTowMCI+MDA6MDDigJMwNTowMO+8iOm7mOiupO+8iTwvYnV0dG9uPgogICAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtbmlnaHQt
c3RhcnQ9IjIzOjMwIiBkYXRhLW5pZ2h0LWVuZD0iMDU6MzAiPjIzOjMw4oCTMDU6MzA8L2J1dHRv
bj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9u
IiBkYXRhLW5pZ2h0LXN0YXJ0PSIyMzowMCIgZGF0YS1uaWdodC1lbmQ9IjA2OjAwIj4yMzowMOKA
kzA2OjAwPC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CgogICAg
ICAgICAgPGRpdiBjbGFzcz0iaGVscCIgaWQ9Im5pZ2h0LWZyZWUtaGVscCI+6Ziy6K6h6LS55a6J
5YWo57yT5Yay77ya5a6i5oi356uv5q+PNjDnp5Loh6rliqjlkIzmraXvvIzmnI3liqHnq6/lrp7p
mYXkuo4wMDowMeW8gOWQr+ebtOi/nuOAgTA0OjU35o+Q5YmNM+WIhumSn+WIh+Wbnue6r0lQdjbl
hY3mtYHvvIzpmLLmraIwNTowMOiuoei0ueaBouWkjeWQjuWBt+i3keagoeWbree9kea1gemHj+OA
gummluasoeWNh+e6p+WQjuivt+iuqeW3suWvvOWFpeaXp+iuoumYheeahOWuouaIt+err+eCueS4
gOasoeOAjOWIt+aWsOiuoumYheOAje+8iOatpOWQjuavj+WkqeWIsOeCueiHquWKqOWIh+aNou+8
ie+8m+WIh+WbnuaXtkNsYXNo5LiN5Lya5Li75Yqo5pat5byA5bey5bu656uL55qE5oyB57ut6L+e
5o6l77yM6K+35Yu/6LeoMDU6MDDmjILljZXov57mjqXnm7Tov57lpKfmlofku7bkuIvovb3jgII8
L2Rpdj4KCiAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2Vu
dGVyO2p1c3RpZnktY29udGVudDpmbGV4LWVuZCI+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBwcmltYXJ5IiB0eXBlPSJzdWJtaXQiIGlkPSJuaWdodC1zdWJtaXQiPuS/neWtmOWknOmX
tOebtOi/nuiuvue9rjwvYnV0dG9uPgogICAgICAgICAgPC9kaXY+CiAgICAgICAgPC9mb3JtPgoK
ICAgICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9InFvcy1mb3JtIiBzdHlsZT0iZGlz
cGxheTpncmlkO2dhcDoxNnB4Ij4KICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDth
bGlnbi1pdGVtczpmbGV4LXN0YXJ0O2p1c3RpZnktY29udGVudDpzcGFjZS1iZXR3ZWVuO2dhcDox
MnB4O2ZsZXgtd3JhcDp3cmFwIj4KICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAgICA8aDIg
c3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxN3B4Ij5Rb1Mg5rWB6YeP5YiG57qn5L+d6ZqcPC9o
Mj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbi10b3A6NHB4
Ij7ln7rkuo4gTGludXggSFRCICsgcHJpbyArIGZxX2NvZGVs77yM5a+5IEh5c3RlcmlhMiDkuI4g
VFVJQyDlj4zljY/orq7nu5/kuIDosIPluqY8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAg
ICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSIgaWQ9InFvcy10Yy1iYWRnZSI+5qOA5rWL5LitPC9z
cGFuPgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAgPGRpdiBjbGFzcz0ic3dpdGNoLXJvdyI+
CiAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC1zaXplOjEz
cHg7Zm9udC13ZWlnaHQ6NjAwIj7lkK/nlKjkuInnuqcgUW9TIOa1gemHj+WIhue6pzwvZGl2Pgog
ICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7lvIDlkK/lkI7mi6XloLXml7bkuKXmoLzm
jIkg566h55CG5ZGYICZndDsg6auY57qnICZndDsg5pmu6YCaIOS8mOWFiOWPkeWMhe+8m+WFs+mX
reWImeS7heS/neeVmeWNleeUqOaIt+mZkOmAnzwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoIG9uIiB0eXBlPSJidXR0b24iIGlkPSJzZXQt
cW9zLWVuYWJsZWQiIHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSJ0cnVlIiBhcmlhLWxhYmVs
PSLlkK/nlKjkuInnuqcgUW9TIOa1gemHj+WIhue6pyI+PC9idXR0b24+CiAgICAgICAgICA8L2Rp
dj4KCiAgICAgICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgICAgIDxsYWJlbCBmb3I9
InNldC1xb3MtbWJwcyI+5pyN5Yqh5Zmo5Ye656uZ5oC75bim5a695Z+65YeG77yITWJwc++8jDEw
4oCTMTAwMDDvvIk8L2xhYmVsPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0i
c2V0LXFvcy1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMTAiIG1heD0iMTAwMDAiIHN0ZXA9IjEi
IHZhbHVlPSI1MDAiIGlucHV0bW9kZT0ibnVtZXJpYyIgcmVxdWlyZWQ+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9InByZXNldC1yb3ciIGlkPSJxb3MtcHJlc2V0cyI+CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iMjAw
Ij4yMDBNPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAi
IHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iMzAwIj4zMDBNPC9idXR0b24+CiAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3Mt
bWJwcz0iNTAwIj41MDBNPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJl
c2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1xb3MtbWJwcz0iMTAwMCI+MTAwME08L2J1dHRv
bj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICA8ZGl2IGNs
YXNzPSJmaWVsZCI+CiAgICAgICAgICAgIDxsYWJlbD7mtYHph4/liIbphY3mnYPph43mjKHkvY3v
vIjpq5jls7Dlubblj5Hkv53lupXmr5TkvovvvIk8L2xhYmVsPgogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJxb3MtcHJvZi1ncmlkIiBpZD0icW9zLXByb2ZpbGVzIiByb2xlPSJncm91cCIgYXJpYS1s
YWJlbD0i6YCJ5oup5rWB6YeP5YiG6YWN5oyh5L2NIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJxb3MtcHJvZi1idG4gYWN0aXZlIiB0eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9
ImJhbGFuY2VkIj48c3Ryb25nPuWdh+ihoTwvc3Ryb25nPjxzcGFuPjQ1IC8gMzUgLyAyMCU8L3Nw
YW4+PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icW9zLXByb2YtYnRuIiB0
eXBlPSJidXR0b24iIGRhdGEtcW9zLXByb2ZpbGU9ImFkbWluX2ZpcnN0Ij48c3Ryb25nPueuoeeQ
huWRmOS8mOWFiDwvc3Ryb25nPjxzcGFuPjYwIC8gMjUgLyAxNSU8L3NwYW4+PC9idXR0b24+CiAg
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icW9zLXByb2YtYnRuIiB0eXBlPSJidXR0b24iIGRh
dGEtcW9zLXByb2ZpbGU9ImR1YWxfaGlnaCI+PHN0cm9uZz7pq5jkvJjlj4zkv508L3N0cm9uZz48
c3Bhbj40MCAvIDQ1IC8gMTUlPC9zcGFuPjwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9InFvcy1wcm9mLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLXFvcy1wcm9maWxlPSJmYWly
Ij48c3Ryb25nPuWkmuS6uuW5s+WIhjwvc3Ryb25nPjxzcGFuPjM0IC8gMzMgLyAzMyU8L3NwYW4+
PC9idXR0b24+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CgogICAgICAgICAg
PGRpdiBzdHlsZT0iZGlzcGxheTpncmlkO2dhcDo4cHgiPgogICAgICAgICAgICA8ZGl2IGNsYXNz
PSJxb3MtYmFyIiBhcmlhLWxhYmVsPSLkuInnuqcgUW9TIOS/neW6leW4puWuveadg+mHjSI+CiAg
ICAgICAgICAgICAgPGRpdiBjbGFzcz0icW9zLXNlZyBhZG1pbiIgaWQ9InFvcy1zZWctYWRtaW4i
IHN0eWxlPSJ3aWR0aDo0NSUiPjwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InFvcy1z
ZWcgdmlwIiBpZD0icW9zLXNlZy12aXAiIHN0eWxlPSJ3aWR0aDozNSUiPjwvZGl2PgogICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InFvcy1zZWcgc3RkIiBpZD0icW9zLXNlZy1zdGQiIHN0eWxlPSJ3
aWR0aDoyMCUiPjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFz
cz0icW9zLWxlZ2VuZCI+CiAgICAgICAgICAgICAgPHNwYW4+PGkgY2xhc3M9InFvcy1kb3QgYWRt
aW4iPjwvaT48c3BhbiBpZD0icW9zLWxibC1hZG1pbiI+566h55CG5ZGYIDQ1JSAocHJpbyAwKTwv
c3Bhbj48L3NwYW4+CiAgICAgICAgICAgICAgPHNwYW4+PGkgY2xhc3M9InFvcy1kb3QgdmlwIj48
L2k+PHNwYW4gaWQ9InFvcy1sYmwtdmlwIj7pq5jnuqcgMzUlIChwcmlvIDEpPC9zcGFuPjwvc3Bh
bj4KICAgICAgICAgICAgICA8c3Bhbj48aSBjbGFzcz0icW9zLWRvdCBzdGQiPjwvaT48c3BhbiBp
ZD0icW9zLWxibC1zdGQiPuaZrumAmiAyMCUgKHByaW8gMik8L3NwYW4+PC9zcGFuPgogICAgICAg
ICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5pyq5Y2V54us6ZmQ6YCf
55qE5omA5pyJ55So5oi377yI566h55CG5ZGYIC8g6auY57qnIC8g5pmu6YCa77yJ5Zyo56m66Zey
5pe25q615Z2H5Y+v5peg6ZmQ5Yi26LeR5ruh5oC75bim5a6977yb5pma6auY5bOw5bm25Y+R5pe2
5oyJIOeuoeeQhuWRmCAmZ3Q7IOmrmOe6pyAmZ3Q7IOaZrumAmiDkuKXmoLzkvJjlhYjlj5HljIXv
vJvljZXni6zorr7nva7kuobkuKrkurrnvZHpgJ/kuIrpmZDnmoTnlKjmiLflhajlpKnlgJnkuI3o
toXov4for6XkuIrpmZDjgII8L2Rpdj4KICAgICAgICAgIDwvZGl2PgoKICAgICAgICAgIDxkaXYg
c3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OmZs
ZXgtZW5kIj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1
Ym1pdCIgaWQ9InFvcy1zdWJtaXQiPuS/neWtmCBRb1Mg6K6+572uPC9idXR0b24+CiAgICAgICAg
ICA8L2Rpdj4KICAgICAgICA8L2Zvcm0+CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgogIDwv
ZGl2PgoKICA8IS0tIFJpZ2h0IFNsaWRlLW92ZXIgTWFuYWdlIERyYXdlciAtLT4KICA8ZGl2IGNs
YXNzPSJkcmF3ZXItbWFzayIgaWQ9ImRyYXdlci1tYXNrIj48L2Rpdj4KICA8YXNpZGUgY2xhc3M9
ImRyYXdlciIgaWQ9ImRyYXdlciIgYXJpYS1sYWJlbD0i566h55CG55So5oi3IiBhcmlhLWhpZGRl
bj0idHJ1ZSI+CiAgICA8ZGl2IGNsYXNzPSJkcmF3ZXItaGVhZCI+CiAgICAgIDxkaXYgc3R5bGU9
Im1pbi13aWR0aDowIj4KICAgICAgICA8c3Ryb25nIHN0eWxlPSJmb250LXNpemU6MTdweDt3b3Jk
LWJyZWFrOmJyZWFrLWFsbCIgaWQ9ImQtbmFtZSI+4oCUPC9zdHJvbmc+CiAgICAgICAgPGRpdiBj
bGFzcz0idi1zdWIiIGlkPSJkLXJvbGUiPuKAlDwvZGl2PgogICAgICA8L2Rpdj4KICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkLWNsb3NlIj7lhbPpl608L2J1
dHRvbj4KICAgIDwvZGl2PgoKICAgIDxmb3JtIGNsYXNzPSJkcmF3ZXItZm9ybSIgaWQ9ImRyYXdl
ci1mb3JtIj4KICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tbm90aWNlIiBpZD0iZC1hZG1pbi1ub3Rp
Y2UiIHN0eWxlPSJkaXNwbGF5Om5vbmUiPgogICAgICAgIPCfkZEg566h55CG5ZGY5Lqr5pyJ5pyA
6auY572R57uc5LyY5YWI57qn77yIcHJpbyAw77yJ77yM5LiN5Y+X572R6YCf5LiK6ZmQ44CBSVAg
5YiG6YWN44CB6YWN6aKd5LiO5Yiw5pyf6ZmQ5Yi244CCCiAgICAgIDwvZGl2PgoKICAgICAgPGRp
diBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImQtbm90ZSI+5aSH5rOo77yI5pyA
5aSaIDY0IOWtl++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9ImQt
bm90ZSIgbWF4bGVuZ3RoPSI2NCIgcGxhY2Vob2xkZXI9IuS+i+Wmgu+8muiIjeWPi+Wwj+adjiI+
CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLXF1b3RhLWZpZWxk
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
IDwvc2VsZWN0PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1w
cmlvcml0eS1maWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iZC1wcmlvcml0eSI+5rWB6YeP5LyY
5YWI57qnPC9sYWJlbD4KICAgICAgICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImQtcHJpb3Jp
dHkiPgogICAgICAgICAgPG9wdGlvbiB2YWx1ZT0ic3RhbmRhcmQiPuaZrumAmueUqOaIt++8iOmX
suaXtuaXoOmZkOWItu+8jOmrmOWzsOaMieadg+mHjeiuqei3r++8iTwvb3B0aW9uPgogICAgICAg
ICAgPG9wdGlvbiB2YWx1ZT0idmlwIj7imqEg6auY57qn55So5oi377yI6Zey5pe25peg6ZmQ5Yi2
77yM6auY5bOw5LyY5YWI5L+d6Zqc77yJPC9vcHRpb24+CiAgICAgICAgPC9zZWxlY3Q+CiAgICAg
IDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0iZmllbGQiIGlkPSJkLWV4cC1maWVsZCI+CiAgICAg
ICAgPGxhYmVsIGZvcj0iZC1leHAiPuWIsOacn+aXpeacn++8iOWMl+S6rOaXtumXtCBVVEMrOO+8
jOWQq+W9k+Wkqe+8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0iaW5wdXQtcm93Ij4KICAg
ICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQgZGF0ZS10cmlnZ2VyIiBpZD0iZC1leHAiIHR5cGU9
InRleHQiIHJlYWRvbmx5IHBsYWNlaG9sZGVyPSLmsLjkuI3ov4fmnJ/vvIjngrnlh7vpgInmi6nm
l6XmnJ/vvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0
biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iZC1leHAtY2xlYXIiPua4hemZpDwvYnV0dG9uPgogICAg
ICAgIDwvZGl2PgogICAgICAgIDxkaXYgY2xhc3M9ImhlbHAiPueVmeepuuihqOekuuawuOS4jei/
h+acn++8m+W7tumVv+WIsOacn+aXpeWQjuWboOWIsOacn+WBnOeUqOeahOeUqOaIt+WwhuiHquWK
qOaBouWkjeOAgjwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIiBp
ZD0iZC1zcGVlZC1maWVsZCI+CiAgICAgICAgPGxhYmVsPue9kemAn+S4iumZkO+8iE1icHPvvIww
IOihqOekuuS4jemZkOmAn++8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtZ3Jp
ZCI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAgICAgICAgICA8c3Bhbj7k
uIvovb3kuIrpmZDvvIhNYnBz77yJPC9zcGFuPgogICAgICAgICAgICA8aW5wdXQgY2xhc3M9Imlu
cHV0IiBpZD0iZC1kb3duLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIwIiBtYXg9IjEwMDAwMCIg
c3RlcD0iMSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyI+CiAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgIDxkaXYgY2xhc3M9InNwZWVkLXN1YiI+CiAgICAgICAgICAgIDxzcGFuPuS4iuS8
oOS4iumZkO+8iE1icHPvvIk8L3NwYW4+CiAgICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQi
IGlkPSJkLXVwLW1icHMiIHR5cGU9Im51bWJlciIgbWluPSIwIiBtYXg9IjEwMDAwMCIgc3RlcD0i
MSIgdmFsdWU9IjAiIGlucHV0bW9kZT0ibnVtZXJpYyI+CiAgICAgICAgICA8L2Rpdj4KICAgICAg
ICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJwcmVzZXQtcm93IiBkYXRhLXNwZWVkLXRhcmdl
dD0iZCI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIgdHlwZT0iYnV0dG9u
IiBkYXRhLWRvd249IjAiIGRhdGEtdXA9IjAiPuS4jemZkOmAnzwvYnV0dG9uPgogICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSI1MCIg
ZGF0YS11cD0iMjAiPjUwTSAvIDIwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
cHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIxMDAiIGRhdGEtdXA9IjUwIj4x
MDBNIC8gNTBNPC9idXR0b24+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJwcmVzZXQtY2hpcCIg
dHlwZT0iYnV0dG9uIiBkYXRhLWRvd249IjIwMCIgZGF0YS11cD0iMTAwIj4yMDBNIC8gMTAwTTwv
YnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5cGU9ImJ1dHRv
biIgZGF0YS1kb3duPSI1MDAiIGRhdGEtdXA9IjIwMCI+NTAwTSAvIDIwME08L2J1dHRvbj4KICAg
ICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNzPSJoZWxwIiBpZD0iZC1zcGVlZC1oZWxwIj5I
eXN0ZXJpYTIg5pyN5Yqh56uv5Y6f55Sf56Gs6ZmQ6YCf77ybVFVJQyDkuIvovb3mlrnlkJHpgJro
v4cgTGludXggdGMg6ZmQ6YCf44CCPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFz
cz0iZmllbGQiIGlkPSJkLWlwLWZpZWxkIj4KICAgICAgICA8bGFiZWw+5YiG6YWNIElQ77yI5aSa
6YCJ77yM5YWo5LiN6YCJID0g5L2/55So5YWo6YOoIElQ77yJPC9sYWJlbD4KICAgICAgICA8ZGl2
IGNsYXNzPSJpcC1waWNrLWxpc3QiIGlkPSJkLWlwLWxpc3QiPjwvZGl2PgogICAgICAgIDxkaXYg
Y2xhc3M9ImhlbHAiPuWLvumAieWQjuS7heWQkeivpeeUqOaIt+S4i+WPkeaJgOmAiSBJUCDoioLn
grnvvIzlubboh6rliqjlsIbpppbkuKogSVB2NCAvIElQdjYg57uR5a6a5Li654us56uL5Ye656uZ
5Zyw5Z2A44CCPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHBy
aW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9ImQtc2F2ZSI+5L+d5a2Y6LWE5paZ5L+u5pS5PC9idXR0
b24+CiAgICA8L2Zvcm0+CgogICAgPGRpdiBjbGFzcz0iZGFuZ2VyLXpvbmUiIGlkPSJkLWRhbmdl
ci16b25lIj4KICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250LXdlaWdodDo2MDA7
Y29sb3I6dmFyKC0tdGV4dCkiPui0puWPt+S4juWHreivgeaTjeS9nDwvZGl2PgogICAgICA8ZGl2
IGNsYXNzPSJoZWxwIiBzdHlsZT0ibWFyZ2luLXRvcDotNHB4Ij7ph43nva7lkI7ml6forqLpmIXp
k77mjqXkuI7ml6foioLngrnlr4bnoIHlkIzml7bkvZzlup/vvIzlpJbkurrlsIbnq4vliLvmlq3n
vZHjgII8L2Rpdj4KICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlk
PSJkLXJlc2V0LWJ0biI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9idXR0b24+CiAgICAgIDxkaXYg
Y2xhc3M9ImRhbmdlci1yb3ciPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBpZD0iZC10b2dnbGUtYnRuIj7lgZznlKjor6XnlKjmiLc8L2J1dHRvbj4KICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGlkPSJkLWRlbGV0
ZS1idG4iPuWIoOmZpOivpeeUqOaItzwvYnV0dG9uPgogICAgICA8L2Rpdj4KICAgIDwvZGl2Pgog
IDwvYXNpZGU+CgogIDwhLS0gQ3JlYXRlIFVzZXIgRGlhbG9nIC0tPgogIDxkaWFsb2cgaWQ9ImNy
ZWF0ZS1kaWFsb2ciPgogICAgPGZvcm0gY2xhc3M9ImRpYWxvZy1ib2R5IiBpZD0iY3JlYXRlLWZv
cm0iPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRsZSI+5paw5bu655So5oi3PC9oMj4KICAg
ICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5Ij7liJvlu7rmiJDlip/lkI7kvJroh6rliqjnlJ/miJDn
i6znq4vorqLpmIXlnLDlnYDjgIFIeXN0ZXJpYTIg5LiOIFRVSUMg56uv5Y+j44CCPC9wPgogICAg
ICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy11c2VybmFtZSI+55So
5oi35ZCNPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iYy11c2VybmFt
ZSIgbWF4bGVuZ3RoPSIzMiIgcGF0dGVybj0iW0EtWmEtejAtOV9cLV17MSwzMn0iIGF1dG9jb21w
bGV0ZT0ib2ZmIiBwbGFjZWhvbGRlcj0i5L6L5aaCIGFsaWNlIiByZXF1aXJlZD4KICAgICAgICA8
ZGl2IGNsYXNzPSJoZWxwIj7lj6rog73ljIXlkKvlrZfmr43jgIHmlbDlrZfjgIHkuIvliJLnur/l
kozov57lrZfnrKbvvIgx4oCTMzIg5L2N77yJ44CCPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8
ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1xdW90YSI+5rWB6YeP6ZmQ
6aKd77yIR0LvvIwwIOihqOekuuS4jemZkOmHj++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNs
YXNzPSJpbnB1dCIgaWQ9ImMtcXVvdGEiIHR5cGU9Im51bWJlciIgbWluPSIwIiBzdGVwPSIwLjEi
IHZhbHVlPSIxMDAiIGlucHV0bW9kZT0iZGVjaW1hbCIgcmVxdWlyZWQ+CiAgICAgIDwvZGl2Pgog
ICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1ub3RlIj7lpIfm
s6jvvIjlj6/pgInvvIzmnIDlpJogNjQg5a2X77yJPC9sYWJlbD4KICAgICAgICA8aW5wdXQgY2xh
c3M9ImlucHV0IiBpZD0iYy1ub3RlIiBtYXhsZW5ndGg9IjY0IiBwbGFjZWhvbGRlcj0i5L6L5aaC
77ya6IiN5Y+L5bCP5p2OIj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4K
ICAgICAgICA8bGFiZWwgZm9yPSJjLW1vZGUiPuiuoumYheaooeW8jzwvbGFiZWw+CiAgICAgICAg
PHNlbGVjdCBjbGFzcz0iaW5wdXQiIGlkPSJjLW1vZGUiPgogICAgICAgICAgPG9wdGlvbiB2YWx1
ZT0iY2FtcHVzIj7moKHlm63lhY3mtYHvvIjkvJjlhYggSVB2NiArIFFRL+W+ruS/oeWIhua1ge+8
iTwvb3B0aW9uPgogICAgICAgICAgPG9wdGlvbiB2YWx1ZT0ibm9ybWFsIj7luLjop4TliIbmtYHv
vIjlhajoioLngrkgKyDlm73lhoXnm7Tov54v5Zu95aSW5Luj55CG77yJPC9vcHRpb24+CiAgICAg
ICAgPC9zZWxlY3Q+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAg
ICAgPGxhYmVsIGZvcj0iYy1wcmlvcml0eSI+5rWB6YeP5LyY5YWI57qnPC9sYWJlbD4KICAgICAg
ICA8c2VsZWN0IGNsYXNzPSJpbnB1dCIgaWQ9ImMtcHJpb3JpdHkiPgogICAgICAgICAgPG9wdGlv
biB2YWx1ZT0ic3RhbmRhcmQiPuaZrumAmueUqOaIt++8iOmXsuaXtuaXoOmZkOWItu+8jOmrmOWz
sOaMieadg+mHjeiuqei3r++8iTwvb3B0aW9uPgogICAgICAgICAgPG9wdGlvbiB2YWx1ZT0idmlw
Ij7imqEg6auY57qn55So5oi377yI6Zey5pe25peg6ZmQ5Yi277yM6auY5bOw5LyY5YWI5L+d6Zqc
77yJPC9vcHRpb24+CiAgICAgICAgPC9zZWxlY3Q+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNs
YXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZvcj0iYy1leHAiPuWIsOacn+aXpeacn++8iOWP
r+mAie+8jOWMl+S6rOaXtumXtCBVVEMrOO+8jOWQq+W9k+Wkqe+8iTwvbGFiZWw+CiAgICAgICAg
PGRpdiBjbGFzcz0iaW5wdXQtcm93Ij4KICAgICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQgZGF0
ZS10cmlnZ2VyIiBpZD0iYy1leHAiIHR5cGU9InRleHQiIHJlYWRvbmx5IHBsYWNlaG9sZGVyPSLm
sLjkuI3ov4fmnJ/vvIjngrnlh7vpgInmi6nml6XmnJ/vvIkiIGF1dG9jb21wbGV0ZT0ib2ZmIj4K
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBpZD0iYy1leHAt
Y2xlYXIiPua4hemZpDwvYnV0dG9uPgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KICAgICAg
PGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbD7nvZHpgJ/kuIrpmZDvvIjlj6/pgInv
vIxNYnBz77yMMCDooajnpLrkuI3pmZDpgJ/vvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9
InNwZWVkLWdyaWQiPgogICAgICAgICAgPGRpdiBjbGFzcz0ic3BlZWQtc3ViIj4KICAgICAgICAg
ICAgPHNwYW4+5LiL6L295LiK6ZmQ77yITWJwc++8iTwvc3Bhbj4KICAgICAgICAgICAgPGlucHV0
IGNsYXNzPSJpbnB1dCIgaWQ9ImMtZG93bi1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgbWF4
PSIxMDAwMDAiIHN0ZXA9IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMiPgogICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJzcGVlZC1zdWIiPgogICAgICAgICAgICA8
c3Bhbj7kuIrkvKDkuIrpmZDvvIhNYnBz77yJPC9zcGFuPgogICAgICAgICAgICA8aW5wdXQgY2xh
c3M9ImlucHV0IiBpZD0iYy11cC1tYnBzIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgbWF4PSIxMDAw
MDAiIHN0ZXA9IjEiIHZhbHVlPSIwIiBpbnB1dG1vZGU9Im51bWVyaWMiPgogICAgICAgICAgPC9k
aXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0icHJlc2V0LXJvdyIgZGF0YS1z
cGVlZC10YXJnZXQ9ImMiPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJlc2V0LWNoaXAiIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIwIiBkYXRhLXVwPSIwIj7kuI3pmZDpgJ88L2J1dHRvbj4K
ICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEt
ZG93bj0iNTAiIGRhdGEtdXA9IjIwIj41ME0gLyAyME08L2J1dHRvbj4KICAgICAgICAgIDxidXR0
b24gY2xhc3M9InByZXNldC1jaGlwIiB0eXBlPSJidXR0b24iIGRhdGEtZG93bj0iMTAwIiBkYXRh
LXVwPSI1MCI+MTAwTSAvIDUwTTwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0icHJl
c2V0LWNoaXAiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kb3duPSIyMDAiIGRhdGEtdXA9IjEwMCI+MjAw
TSAvIDEwME08L2J1dHRvbj4KICAgICAgICAgIDxidXR0b24gY2xhc3M9InByZXNldC1jaGlwIiB0
eXBlPSJidXR0b24iIGRhdGEtZG93bj0iNTAwIiBkYXRhLXVwPSIyMDAiPjUwME0gLyAyMDBNPC9i
dXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJmaWVs
ZCI+CiAgICAgICAgPGxhYmVsPuWIhumFjSBJUO+8iOWPr+mAie+8jOWFqOS4jemAiSA9IOS9v+eU
qOWFqOmDqCBJUO+8iTwvbGFiZWw+CiAgICAgICAgPGRpdiBjbGFzcz0iaXAtcGljay1saXN0IiBp
ZD0iYy1pcC1saXN0Ij48L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxv
Zy1hY3Rpb25zIj4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0
YS1jbG9zZT0iY3JlYXRlLWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9ImMtc3VibWl0Ij7liJvlu7rnlKjm
iLc8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Zvcm0+CiAgPC9kaWFsb2c+CgogIDwhLS0g
UmVzZXQgQ3JlZGVudGlhbHMgQ29uZmlybWF0aW9uIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJy
ZXNldC1kaWFsb2ciPgogICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8aDIgY2xh
c3M9ImRpYWxvZy10aXRsZSI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9oMj4KICAgICAgPHAgY2xh
c3M9ImRpYWxvZy1jb3B5IiBpZD0icmVzZXQtY29weSI+PC9wPgogICAgICA8ZGl2IGNsYXNzPSJk
aWFsb2ctYWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtY2xvc2U9InJlc2V0LWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRv
biBjbGFzcz0iYnRuIGRhbmdlciIgdHlwZT0iYnV0dG9uIiBpZD0icmVzZXQtY29uZmlybSI+56Gu
6K6k6YeN572uPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+Cgog
IDwhLS0gUmVzZXQgQ3JlZGVudGlhbHMgUmVzdWx0IERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJy
ZXNldC1yZXN1bHQtZGlhbG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAg
PGgyIGNsYXNzPSJkaWFsb2ctdGl0bGUiPuaWsOiuoumYheW3sueUn+aIkDwvaDI+CiAgICAgIDxw
IGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5Ij7ml6forqLpmIXlnLDl
nYDkuI7oioLngrnlr4bnoIHlt7Lnq4vljbPlpLHmlYjvvIzor7flsIbkuIvmlrnmlrDorqLpmIXl
nLDlnYDlj5Hnu5nnlKjmiLfjgII8L3A+CiAgICAgIDxkaXYgY2xhc3M9Im1vbm8tYm94IiBpZD0i
cmVzZXQtcmVzdWx0LXVybCI+PC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25z
Ij4KICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0i
cmVzZXQtcmVzdWx0LWRpYWxvZyI+5YWz6ZetPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHByaW1hcnkiIHR5cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5LWJ0biI+
5aSN5Yi25paw6K6i6ZiFPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFs
b2c+CgogIDwhLS0gRGVsZXRlIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0i
ZGVsZXRlLWRpYWxvZyI+CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBj
bGFzcz0iZGlhbG9nLXRpdGxlIj7liKDpmaTnlKjmiLc8L2gyPgogICAgICA8cCBjbGFzcz0iZGlh
bG9nLWNvcHkiIGlkPSJkZWxldGUtY29weSI+PC9wPgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ct
YWN0aW9ucyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
Y2xvc2U9ImRlbGV0ZS1kaWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9ImRlbGV0ZS1jb25maXJtIj7noa7orqTl
iKDpmaQ8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8L2RpYWxvZz4KCiAgPCEt
LSBJbXBvcnQgRGlyZWN0IFJ1bGVzIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJpbXBvcnQtZGlh
bG9nIiBzdHlsZT0id2lkdGg6bWluKDQ4MHB4LCBjYWxjKDEwMCUgLSAyOHB4KSkiPgogICAgPGRp
diBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7anVz
dGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo4cHgiPgog
ICAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRpdGxlIiBpZD0iaW1wLXRpdGxlIj7lr7zlhaXnm7To
v57op4TliJnvvIjmlK/mjIHot6jliIbnu4TvvIk8L2gyPgogICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWNsb3NlPSJpbXBvcnQtZGlhbG9nIj7lhbPpl608
L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9Imlt
cC1kZXNjIj7mlK/mjIHkuIDmrKHlr7zlhaXlhajpg6ggNCDkuKrliIbnu4TvvIzoh6rliqjmj5Dl
j5bmoLnln5/lkI3ljrvph43vvJvliIbnu4TlkI3lj6/loavkuK3mlofmiJboi7HmlocgSUTvvIzn
nIHnlaXliIbnu4Tml7bpu5jorqTlvZLlhaXlvZPliY3liIbnu4TjgII8L3A+CiAgICAgIDxkaXYg
c3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6OHB4Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJpbXAtYm94
Ij4KICAgICAgICAgIDxzdHJvbmc+LmNzdu+8iOaOqOiNkCDCtyDot6jliIbnu4Tlhajph4/moLzl
vI/vvIk8L3N0cm9uZz4KICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0i
bWFyZ2luLXRvcDozcHgiPmdyb3VwLGRvbWFpbixsYWJlbCxlbmFibGVkPGJyPuS4reaWh+iuuuaW
h+W6kyxodHRwczovL3d3dy5jbmtpLm5ldCzkuK3lm73nn6XnvZEsMTxicj5jdXN0b20sbGliLm5l
dS5lZHUuY24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDE8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAg
ICAgICA8ZGl2IGNsYXNzPSJpbXAtYm94Ij4KICAgICAgICAgIDxzdHJvbmc+Lmpzb27vvIjmnKzm
jqfliLblj7DjgIzlr7zlh7ogSlNPTuOAjeWFqOmHj+Wkh+S7ve+8iTwvc3Ryb25nPgogICAgICAg
ICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+5YyF5ZCr
IDQg5Liq5YiG57uE55qE6aKE6K6+5byA5YWz54q25oCB5LiO5YWo6YOo5paw5aKe6KeE5YiZ77yM
5Y+v55u05o6l5LiA6ZSu5Zue5a+8PC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBj
bGFzcz0iaW1wLWJveCI+CiAgICAgICAgICA8c3Ryb25nPi55YW1sIC8gLnltbO+8iENsYXNoIOin
hOWImeaWh+S7tu+8jOW9kuWFpeW9k+WJjeWIhue7hO+8iTwvc3Ryb25nPgogICAgICAgICAgPGRp
diBjbGFzcz0ic2l0ZS1kb21haW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+LSBET01BSU4tU1VG
RklYLGNua2kubmV0PGJyPi0gRE9NQUlOLGllZWV4cGxvcmUuaWVlZS5vcmc8L2Rpdj4KICAgICAg
ICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxsYWJlbCBzdHlsZT0iZGlzcGxheTpmbGV4O2Fs
aWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4O2ZvbnQtc2l6ZToxMnB4O2NvbG9yOnZhcigtLXRleHQp
O2N1cnNvcjpwb2ludGVyO3BhZGRpbmc6OHB4IDEwcHg7Ym9yZGVyLXJhZGl1czoxMHB4O2JhY2tn
cm91bmQ6dmFyKC0tc3VyZmFjZS0yKSI+CiAgICAgICAgPGlucHV0IHR5cGU9ImNoZWNrYm94IiBp
ZD0iaW1wLW92ZXJ3cml0ZSIgc3R5bGU9IndpZHRoOjE1cHg7aGVpZ2h0OjE1cHg7bWFyZ2luOjA7
YWNjZW50LWNvbG9yOnZhcigtLWFjY2VudCkiPgogICAgICAgIDxzcGFuPjxzdHJvbmc+6KaG55uW
546w5pyJ5paw5aKe6KeE5YiZ77yI5pW05py66L+Y5Y6f77yJPC9zdHJvbmc+PHNwYW4gY2xhc3M9
InYtc3ViIiBzdHlsZT0iZGlzcGxheTpibG9jaztmb250LXNpemU6MTFweCI+5LiN5Yu+6YCJ5YiZ
5aKe6YeP5ZCI5bm25bm25pu05paw5ZCM5Z+f5ZCN5p2h55uu77yb5Yu+6YCJ5bCG5riF56m65Y6f
5pyJ5paw5aKe6KeE5YiZ5bm25oyJ5paH5Lu26L+Y5Y6fPC9zcGFuPjwvc3Bhbj4KICAgICAgPC9s
YWJlbD4KICAgICAgPGRpdiBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiIHN0eWxlPSJqdXN0aWZ5LWNv
bnRlbnQ6c3BhY2UtYmV0d2VlbiI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBl
PSJidXR0b24iIGlkPSJpbXAtY3N2LXRwbC1idG4iPuS4i+i9vSBDU1Yg5qih5p2/PC9idXR0b24+
CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9
ImltcC1waWNrLWZpbGUtYnRuIj7pgInmi6nmlofku7blr7zlhaU8L2J1dHRvbj4KICAgICAgPC9k
aXY+CiAgICA8L2Rpdj4KICA8L2RpYWxvZz4KCiAgPGRpdiBjbGFzcz0idG9hc3QiIGlkPSJ0b2Fz
dCIgYXJpYS1saXZlPSJwb2xpdGUiPjwvZGl2PgoKICA8c2NyaXB0PgogICAgKCgpID0+IHsKICAg
ICAgJ3VzZSBzdHJpY3QnOwoKICAgICAgY29uc3QgJCA9IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNl
bGVjdG9yKHNlbCk7CiAgICAgIGNvbnN0ICQkID0gc2VsID0+IGRvY3VtZW50LnF1ZXJ5U2VsZWN0
b3JBbGwoc2VsKTsKCiAgICAgIGNvbnN0IGFkbWluWm9uZSA9ICQoJyNhZG1pbi16b25lJyk7CiAg
ICAgIGNvbnN0IGNhcmRzQm94ID0gJCgnI2NhcmRzLWJveCcpOwogICAgICBjb25zdCB0YWJsZUJv
eCA9ICQoJyN0YWJsZS1ib3gnKTsKICAgICAgY29uc3QgdGFibGVCb2R5ID0gJCgnI3RhYmxlLWJv
ZHknKTsKICAgICAgY29uc3QgZHJhd2VyTWFzayA9ICQoJyNkcmF3ZXItbWFzaycpOwogICAgICBj
b25zdCBkcmF3ZXIgPSAkKCcjZHJhd2VyJyk7CiAgICAgIGNvbnN0IGNyZWF0ZURpYWxvZyA9ICQo
JyNjcmVhdGUtZGlhbG9nJyk7CiAgICAgIGNvbnN0IHJlc2V0RGlhbG9nID0gJCgnI3Jlc2V0LWRp
YWxvZycpOwogICAgICBjb25zdCByZXNldFJlc3VsdERpYWxvZyA9ICQoJyNyZXNldC1yZXN1bHQt
ZGlhbG9nJyk7CiAgICAgIGNvbnN0IGRlbGV0ZURpYWxvZyA9ICQoJyNkZWxldGUtZGlhbG9nJyk7
CiAgICAgIGNvbnN0IGltcG9ydERpYWxvZyA9ICQoJyNpbXBvcnQtZGlhbG9nJyk7CiAgICAgIGNv
bnN0IHJ1bGVzTmF2ID0gJCgnI3J1bGVzLW5hdicpOwogICAgICBjb25zdCBydWxlc0RldGFpbCA9
ICQoJyNydWxlcy1kZXRhaWwnKTsKCiAgICAgIGNvbnN0IFFPU19QUk9GSUxFUyA9IHsKICAgICAg
ICBiYWxhbmNlZDogeyBsYWJlbDogJ+Wdh+ihoScsIGFkbWluOiA0NSwgdmlwOiAzNSwgc3RhbmRh
cmQ6IDIwIH0sCiAgICAgICAgYWRtaW5fZmlyc3Q6IHsgbGFiZWw6ICfnrqHnkIblkZjkvJjlhYgn
LCBhZG1pbjogNjAsIHZpcDogMjUsIHN0YW5kYXJkOiAxNSB9LAogICAgICAgIGR1YWxfaGlnaDog
eyBsYWJlbDogJ+mrmOS8mOWPjOS/nScsIGFkbWluOiA0MCwgdmlwOiA0NSwgc3RhbmRhcmQ6IDE1
IH0sCiAgICAgICAgZmFpcjogeyBsYWJlbDogJ+WkmuS6uuW5s+WIhicsIGFkbWluOiAzNCwgdmlw
OiAzMywgc3RhbmRhcmQ6IDMzIH0KICAgICAgfTsKCiAgICAgIGNvbnN0IHN0YXRlID0gewogICAg
ICAgIHVzZXJzOiBbXSwKICAgICAgICBhdmFpbGFibGVJcHM6IFtdLAogICAgICAgIHRjU3VwcG9y
dGVkOiBmYWxzZSwKICAgICAgICB0b2RheUNuOiAnJywKICAgICAgICBhY3RpdmVUYWI6ICdtYWlu
JywKICAgICAgICB2aWV3TW9kZTogJ2NhcmQnLAogICAgICAgIHByaW9yaXR5RmlsdGVyOiAnYWxs
JywKICAgICAgICBkcmF3ZXJVc2VyOiBudWxsLAogICAgICAgIHJlc2V0UmVzdWx0VXJsOiAnJywK
ICAgICAgICBidXN5OiBmYWxzZSwKICAgICAgICBsb2FkaW5nOiBmYWxzZSwKICAgICAgICBzeXNM
b2FkaW5nOiBmYWxzZSwKICAgICAgICBzaWduYXR1cmU6ICcnLAogICAgICAgIHVzZXJzRGlyZWN0
U2lnOiAnJywKICAgICAgICBzZXR0aW5nc0h5ZHJhdGVkOiBmYWxzZSwKICAgICAgICBzZXR0aW5n
c0RpcnR5OiBmYWxzZSwKICAgICAgICBhdXRvRGlzYWJsZTogZmFsc2UsCiAgICAgICAgcW9zRW5h
YmxlZDogdHJ1ZSwKICAgICAgICBxb3NUb3RhbE1icHM6IDUwMCwKICAgICAgICBxb3NQcm9maWxl
OiAnYmFsYW5jZWQnLAogICAgICAgIHFvc1dlaWdodHM6IHsgYWRtaW46IDQ1LCB2aXA6IDM1LCBz
dGFuZGFyZDogMjAgfSwKICAgICAgICBxb3NEaXJ0eTogZmFsc2UsCiAgICAgICAgbmlnaHRGcmVl
RW5hYmxlZDogZmFsc2UsCiAgICAgICAgbmlnaHRGcmVlU3RhcnQ6ICcwMDowMCcsCiAgICAgICAg
bmlnaHRGcmVlRW5kOiAnMDU6MDAnLAogICAgICAgIG5pZ2h0RnJlZUVmZmVjdGl2ZVN0YXJ0OiAn
MDA6MDEnLAogICAgICAgIG5pZ2h0RnJlZUVmZmVjdGl2ZUVuZDogJzA0OjU3JywKICAgICAgICBu
aWdodEZyZWVBY3RpdmVOb3c6IGZhbHNlLAogICAgICAgIG5pZ2h0RnJlZURpcnR5OiBmYWxzZSwK
ICAgICAgICB3YXZlOiBBcnJheSg2MCkuZmlsbCgwKSwKICAgICAgICBoaXN0VXNlcjogJycsCiAg
ICAgICAgaGlzdFVzZXJTaWc6ICcnLAogICAgICAgIGhpc3RMb2FkaW5nOiBmYWxzZSwKICAgICAg
ICBoaXN0U2VyaWVzOiBbXSwKICAgICAgICBkckxvYWRlZDogZmFsc2UsCiAgICAgICAgZHJMb2Fk
aW5nOiBmYWxzZSwKICAgICAgICBkclNhdmluZzogZmFsc2UsCiAgICAgICAgZHJDaGVja2luZzog
ZmFsc2UsCiAgICAgICAgZHJDaGVja3M6IHt9LAogICAgICAgIGRyQWN0aXZlQ2F0OiAnY25fcGFw
ZXJzJywKICAgICAgICBkckRhdGE6IHsKICAgICAgICAgIHByZXNldHM6IHt9LAogICAgICAgICAg
ZW5hYmxlZF9ncm91cHM6IFsnY3VzdG9tJ10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBb
XSwKICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBbXSwKICAgICAgICAgIGFsbF9ncm91cHM6IFsn
Y25fcGFwZXJzJywgJ2VuX3BhcGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddCiAgICAg
ICAgfQogICAgICB9OwoKICAgICAgbGV0IHRvYXN0VGltZXIgPSBudWxsOwoKICAgICAgLyogVGhl
bWUgcGVyc2lzdGVuY2UgKi8KICAgICAgZnVuY3Rpb24gYXBwbHlUaGVtZSh0aGVtZSkgewogICAg
ICAgIGNvbnN0IGlzRGFyayA9IHRoZW1lID09PSAnZGFyayc7CiAgICAgICAgaWYgKGlzRGFyaykg
ZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LnNldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScsICdkYXJr
Jyk7CiAgICAgICAgZWxzZSBkb2N1bWVudC5kb2N1bWVudEVsZW1lbnQucmVtb3ZlQXR0cmlidXRl
KCdkYXRhLXRoZW1lJyk7CiAgICAgICAgJCgnI3RoZW1lLWJ0bicpLnRleHRDb250ZW50ID0gaXNE
YXJrID8gJ+a1heiJsicgOiAn5rex6ImyJzsKICAgICAgICB0cnkgeyBsb2NhbFN0b3JhZ2Uuc2V0
SXRlbSgnc2JfYWRtaW5fdGhlbWUnLCBpc0RhcmsgPyAnZGFyaycgOiAnbGlnaHQnKTsgfSBjYXRj
aCAoXykge30KICAgICAgfQogICAgICB0cnkgewogICAgICAgIGFwcGx5VGhlbWUobG9jYWxTdG9y
YWdlLmdldEl0ZW0oJ3NiX2FkbWluX3RoZW1lJykgPT09ICdkYXJrJyA/ICdkYXJrJyA6ICdsaWdo
dCcpOwogICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgYXBwbHlUaGVtZSgnbGlnaHQnKTsKICAg
ICAgfQogICAgICAkKCcjdGhlbWUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9
PiB7CiAgICAgICAgY29uc3QgaXNEYXJrID0gZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LmdldEF0
dHJpYnV0ZSgnZGF0YS10aGVtZScpID09PSAnZGFyayc7CiAgICAgICAgYXBwbHlUaGVtZShpc0Rh
cmsgPyAnbGlnaHQnIDogJ2RhcmsnKTsKICAgICAgfSk7CiAgICAgICQoJyNsb2dvdXQtYnRuJyku
YWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgdHJ5IHsKICAg
ICAgICAgIGF3YWl0IHJlcXVlc3QoJy9sb2dvdXQnLCB7IG1ldGhvZDogJ1BPU1QnLCBib2R5OiAn
e30nIH0pOwogICAgICAgICAgdG9hc3QoJ+W3sumAgOWHuuW9k+WJjea1j+iniOWZqOS8muivnScp
OwogICAgICAgICAgc2V0VGltZW91dCgoKSA9PiBsb2NhdGlvbi5yZWxvYWQoKSwgNDAwKTsKICAg
ICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsK
ICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgLyogVGFiIG5hdmlnYXRpb24gKi8KICAgICAgZnVu
Y3Rpb24gc3dpdGNoVGFiKHRhYklkKSB7CiAgICAgICAgc3RhdGUuYWN0aXZlVGFiID0gdGFiSWQ7
CiAgICAgICAgJCQoJy5waWxsLXRhYicpLmZvckVhY2goYnRuID0+IGJ0bi5jbGFzc0xpc3QudG9n
Z2xlKCdhY3RpdmUnLCBidG4uZGF0YXNldC50YWIgPT09IHRhYklkKSk7CiAgICAgICAgJCQoJy52
aWV3JykuZm9yRWFjaCh2aWV3ID0+IHZpZXcuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgdmll
dy5pZCA9PT0gYHRhYi0ke3RhYklkfWApKTsKICAgICAgICBpZiAodGFiSWQgPT09ICdydWxlcycp
IHsKICAgICAgICAgIGlmICghc3RhdGUuZHJMb2FkZWQpIGxvYWREaXJlY3RSdWxlcygpOwogICAg
ICAgICAgZWxzZSByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIH0KICAgICAgfQogICAgICAk
JCgnLnBpbGwtdGFiJykuZm9yRWFjaChidG4gPT4gYnRuLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgKCkgPT4gc3dpdGNoVGFiKGJ0bi5kYXRhc2V0LnRhYikpKTsKICAgICAgJCgnI2dvdG8tc2V0
dGluZ3MtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzd2l0Y2hUYWIoJ3Nl
dHRpbmdzJykpOwoKICAgICAgLyogSGVscGVycyAqLwogICAgICBjb25zdCBlc2NhcGVIdG1sID0g
dmFsID0+IFN0cmluZyh2YWwgPz8gJycpLnJlcGxhY2UoL1smPD4iJ10vZywgY2ggPT4gKAogICAg
ICAgIHsgJyYnOiAnJmFtcDsnLCAnPCc6ICcmbHQ7JywgJz4nOiAnJmd0OycsICciJzogJyZxdW90
OycsICInIjogJyYjMzk7JyB9W2NoXQogICAgICApKTsKCiAgICAgIGZ1bmN0aW9uIGZvcm1hdEJ5
dGVzKHZhbCkgewogICAgICAgIGNvbnN0IGJ5dGVzID0gTnVtYmVyKHZhbCB8fCAwKTsKICAgICAg
ICBjb25zdCB1bml0cyA9IFsnQicsICdLQicsICdNQicsICdHQicsICdUQiddOwogICAgICAgIGlm
ICghTnVtYmVyLmlzRmluaXRlKGJ5dGVzKSB8fCBieXRlcyA8PSAwKSByZXR1cm4gJzAgQic7CiAg
ICAgICAgY29uc3QgaWR4ID0gTWF0aC5taW4oTWF0aC5mbG9vcihNYXRoLmxvZyhieXRlcykgLyBN
YXRoLmxvZygxMDI0KSksIHVuaXRzLmxlbmd0aCAtIDEpOwogICAgICAgIHJldHVybiBgJHsoYnl0
ZXMgLyAoMTAyNCAqKiBpZHgpKS50b0ZpeGVkKGlkeCA8IDMgPyAxIDogMil9ICR7dW5pdHNbaWR4
XX1gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBmb3JtYXRTcGVlZCh2YWwpIHsKICAgICAgICBp
ZiAodmFsID09PSBudWxsIHx8IHZhbCA9PT0gdW5kZWZpbmVkKSByZXR1cm4gJ+KAlCc7CiAgICAg
ICAgY29uc3QgYnBzID0gTnVtYmVyKHZhbCk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUo
YnBzKSB8fCBicHMgPCAwKSByZXR1cm4gJ+KAlCc7CiAgICAgICAgaWYgKGJwcyA8IDEwMjQpIHJl
dHVybiBgJHtNYXRoLnJvdW5kKGJwcyl9IEIvc2A7CiAgICAgICAgcmV0dXJuIGAke2Zvcm1hdEJ5
dGVzKGJwcyl9L3NgOwogICAgICB9CgogICAgICBmdW5jdGlvbiBnZXRUb2RheUNuKCkgewogICAg
ICAgIGlmIChzdGF0ZS50b2RheUNuICYmIC9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KHN0YXRl
LnRvZGF5Q24pKSByZXR1cm4gc3RhdGUudG9kYXlDbjsKICAgICAgICByZXR1cm4gbmV3IERhdGUo
RGF0ZS5ub3coKSArIDggKiAzNjAwICogMTAwMCkudG9JU09TdHJpbmcoKS5zbGljZSgwLCAxMCk7
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlWW1kVXRjKHN0cikgewogICAgICAgIGNvbnN0
IG0gPSAvXihcZHs0fSktKFxkezJ9KS0oXGR7Mn0pJC8uZXhlYyhzdHIgfHwgJycpOwogICAgICAg
IGlmICghbSkgcmV0dXJuIG51bGw7CiAgICAgICAgcmV0dXJuIERhdGUuVVRDKE51bWJlcihtWzFd
KSwgTnVtYmVyKG1bMl0pIC0gMSwgTnVtYmVyKG1bM10pKTsKICAgICAgfQoKICAgICAgZnVuY3Rp
b24gZXhwaXJ5QmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5pc19hZG1pbiB8fCAh
dXNlci5leHBpcmVzX2F0KSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgZXhwTXMgPSBwYXJzZVlt
ZFV0Yyh1c2VyLmV4cGlyZXNfYXQpOwogICAgICAgIGNvbnN0IHRvZGF5TXMgPSBwYXJzZVltZFV0
YyhnZXRUb2RheUNuKCkpOwogICAgICAgIGlmIChleHBNcyA9PT0gbnVsbCB8fCB0b2RheU1zID09
PSBudWxsKSB7CiAgICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSI+5Yiw5pyfICR7
ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIH0KICAgICAgICBj
b25zdCBkYXlzID0gTWF0aC5yb3VuZCgoZXhwTXMgLSB0b2RheU1zKSAvIDg2NDAwMDAwKTsKICAg
ICAgICBpZiAoZGF5cyA8IDApIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIGRhbmdlciI+5bey
6L+H5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIGlm
IChkYXlzID09PSAwKSByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3YXJuIj7ku4rml6XliLDm
nJ8gJHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgICAgaWYgKGRh
eXMgPD0gNykgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2Ugd2FybiI+JHtlc2NhcGVIdG1sKHVz
ZXIuZXhwaXJlc19hdCl9IMK3IOWJqSR7ZGF5c33lpKk8L3NwYW4+YDsKICAgICAgICByZXR1cm4g
YDxzcGFuIGNsYXNzPSJiYWRnZSI+5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQp
fTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBzdGF0dXNCYWRnZUh0bWwodXNlcikg
ewogICAgICAgIGlmICh1c2VyLmVuYWJsZWQpIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIGdv
b2QiPuWQr+eUqOS4rTwvc3Bhbj4nOwogICAgICAgIGNvbnN0IHJlYXNvbk1hcCA9IHsgbWFudWFs
OiAn5omL5Yqo5YGc55SoJywgcXVvdGE6ICfotoXpop3lgZznlKgnLCBleHBpcmVkOiAn5Yiw5pyf
5YGc55SoJyB9OwogICAgICAgIGNvbnN0IGxhYmVsID0gcmVhc29uTWFwW3VzZXIuZGlzYWJsZWRf
cmVhc29uXSB8fCAn5bey5YGc55SoJzsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRn
ZSBkYW5nZXIiPiR7bGFiZWx9PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIG1vZGVC
YWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1c2VyLnN1Yl9tb2RlID09PSAnbm9ybWFsJykg
cmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UgbW9kZS1ub3JtYWwiPuW4uOinhOWIhua1gTwvc3Bh
bj4nOwogICAgICAgIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIG1vZGUtY2FtcHVzIj7moKHl
m63lhY3mtYE8L3NwYW4+JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcHJpb3JpdHlCYWRnZUh0
bWwodXNlcikgewogICAgICAgIGlmICh1c2VyLnByaW9yaXR5ID09PSAndmlwJykgewogICAgICAg
ICAgcmV0dXJuICc8c3BhbiBjbGFzcz0iYmFkZ2UgcHJpby12aXAiIHRpdGxlPSLpq5jnuqfkvJjl
hYjnuqfvvIhwcmlvIDHvvIkiPuKaoTwvc3Bhbj4nOwogICAgICAgIH0KICAgICAgICByZXR1cm4g
Jyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHNwZWVkQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAg
ICBjb25zdCBkb3duID0gTnVtYmVyKHVzZXIuZG93bl9tYnBzIHx8IDApOwogICAgICAgIGNvbnN0
IHVwID0gTnVtYmVyKHVzZXIudXBfbWJwcyB8fCAwKTsKICAgICAgICBpZiAoZG93biA8PSAwICYm
IHVwIDw9IDApIHJldHVybiAnJzsKICAgICAgICBjb25zdCBwYXJ0cyA9IFtdOwogICAgICAgIGlm
IChkb3duID4gMCkgcGFydHMucHVzaChg4oaTJHtkb3dufU1gKTsKICAgICAgICBpZiAodXAgPiAw
KSBwYXJ0cy5wdXNoKGDihpEke3VwfU1gKTsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJi
YWRnZSB3YXJuIiB0aXRsZT0i572R6YCf5LiK6ZmQ77yITWJwc++8iSI+JHtwYXJ0cy5qb2luKCcg
Jyl9PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGlwQmFkZ2VIdG1sKHVzZXIpIHsK
ICAgICAgICBjb25zdCBpcHMgPSBBcnJheS5pc0FycmF5KHVzZXIuYXNzaWduZWRfaXBzKSA/IHVz
ZXIuYXNzaWduZWRfaXBzIDogW107CiAgICAgICAgaWYgKCFpcHMubGVuZ3RoKSByZXR1cm4gJyc7
CiAgICAgICAgY29uc3QgdGl0bGUgPSBlc2NhcGVIdG1sKGDlt7Lnu5HlrpogSVDvvJoke2lwcy5q
b2luKCcsICcpfWApOwogICAgICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCIg
dGl0bGU9IiR7dGl0bGV9Ij5JUOWIhumFjcOXJHtpcHMubGVuZ3RofTwvc3Bhbj5gOwogICAgICB9
CgogICAgICBmdW5jdGlvbiByZW5kZXJJcFBpY2tlcihjb250YWluZXIsIHNlbGVjdGVkSXBzKSB7
CiAgICAgICAgaWYgKCFjb250YWluZXIpIHJldHVybjsKICAgICAgICBjb25zdCBzZWxlY3RlZFNl
dCA9IG5ldyBTZXQoQXJyYXkuaXNBcnJheShzZWxlY3RlZElwcykgPyBzZWxlY3RlZElwcyA6IFtd
KTsKICAgICAgICBjb25zdCBsaXN0ID0gW107CiAgICAgICAgY29uc3Qgc2VlbiA9IG5ldyBTZXQo
KTsKICAgICAgICAoc3RhdGUuYXZhaWxhYmxlSXBzIHx8IFtdKS5mb3JFYWNoKGl0ZW0gPT4gewog
ICAgICAgICAgaWYgKGl0ZW0gJiYgaXRlbS5pcCAmJiAhc2Vlbi5oYXMoaXRlbS5pcCkpIHsKICAg
ICAgICAgICAgc2Vlbi5hZGQoaXRlbS5pcCk7CiAgICAgICAgICAgIGxpc3QucHVzaCh7IGlwOiBp
dGVtLmlwLCBmYW1pbHk6IGl0ZW0uZmFtaWx5ID09PSAnaXB2NicgPyAnaXB2NicgOiAnaXB2NCcg
fSk7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgICAgc2VsZWN0ZWRTZXQuZm9yRWFjaChp
cCA9PiB7CiAgICAgICAgICBpZiAoIXNlZW4uaGFzKGlwKSkgewogICAgICAgICAgICBzZWVuLmFk
ZChpcCk7CiAgICAgICAgICAgIGxpc3QucHVzaCh7IGlwLCBmYW1pbHk6IGlwLmluY2x1ZGVzKCc6
JykgPyAnaXB2NicgOiAnaXB2NCcgfSk7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgICAg
aWYgKCFsaXN0Lmxlbmd0aCkgewogICAgICAgICAgY29udGFpbmVyLmlubmVySFRNTCA9ICc8ZGl2
IGNsYXNzPSJpcC1lbXB0eSI+5pyq5qOA5rWL5Yiw5Y+v55So5YWs572RIElQ77yM5bCG5L2/55So
6buY6K6k5YWo6YOo6IqC54K5PC9kaXY+JzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
ICAgICAgY29udGFpbmVyLmlubmVySFRNTCA9IGxpc3QubWFwKGl0ZW0gPT4gewogICAgICAgICAg
Y29uc3QgY2hlY2tlZCA9IHNlbGVjdGVkU2V0LmhhcyhpdGVtLmlwKSA/ICcgY2hlY2tlZCcgOiAn
JzsKICAgICAgICAgIGNvbnN0IGZhbUNsYXNzID0gaXRlbS5mYW1pbHkgPT09ICdpcHY2JyA/ICdp
cC1mYW0gdjYnIDogJ2lwLWZhbSc7CiAgICAgICAgICBjb25zdCBmYW1MYWJlbCA9IGl0ZW0uZmFt
aWx5ID09PSAnaXB2NicgPyAnSVB2NicgOiAnSVB2NCc7CiAgICAgICAgICByZXR1cm4gYDxsYWJl
bCBjbGFzcz0iaXAtcGljay1pdGVtIj48aW5wdXQgdHlwZT0iY2hlY2tib3giIHZhbHVlPSIke2Vz
Y2FwZUh0bWwoaXRlbS5pcCl9IiR7Y2hlY2tlZH0+PHNwYW4gY2xhc3M9IiR7ZmFtQ2xhc3N9Ij4k
e2ZhbUxhYmVsfTwvc3Bhbj48c3BhbiBjbGFzcz0iaXAtYWRkciI+JHtlc2NhcGVIdG1sKGl0ZW0u
aXApfTwvc3Bhbj48L2xhYmVsPmA7CiAgICAgICAgfSkuam9pbignJyk7CiAgICAgIH0KCiAgICAg
IGZ1bmN0aW9uIHJlYWRJcFBpY2tlcihjb250YWluZXIpIHsKICAgICAgICBpZiAoIWNvbnRhaW5l
cikgcmV0dXJuIFtdOwogICAgICAgIHJldHVybiBBcnJheS5mcm9tKGNvbnRhaW5lci5xdWVyeVNl
bGVjdG9yQWxsKCdpbnB1dFt0eXBlPSJjaGVja2JveCJdOmNoZWNrZWQnKSkubWFwKGVsID0+IGVs
LnZhbHVlKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcG9ydHNUZXh0KHVzZXIpIHsKICAgICAg
ICBjb25zdCBwYXJ0cyA9IFtgSHkyICR7dXNlci5oeXN0ZXJpYTJfcG9ydH1gXTsKICAgICAgICBp
ZiAodXNlci50dWljX3BvcnQpIHBhcnRzLnB1c2goYFRVSUMgJHt1c2VyLnR1aWNfcG9ydH1gKTsK
ICAgICAgICByZXR1cm4gcGFydHMuam9pbignIMK3ICcpOwogICAgICB9CgogICAgICBmdW5jdGlv
biBxdW90YVBhcnRzKHVzZXIpIHsKICAgICAgICBjb25zdCB0b3RhbCA9IE51bWJlcih1c2VyLmRp
c3BsYXlfdG90YWxfYnl0ZXMgfHwgMCk7CiAgICAgICAgY29uc3QgdXNlZCA9IE51bWJlcih1c2Vy
LmRpc3BsYXlfdXNlZF9ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBwY3QgPSB0b3RhbCA+IDAg
PyBNYXRoLm1pbigxMDAsICh1c2VkIC8gdG90YWwpICogMTAwKSA6IDA7CiAgICAgICAgY29uc3Qg
bGV2ZWwgPSBwY3QgPj0gMTAwID8gJ2RhbmdlcicgOiBwY3QgPj0gODAgPyAnd2FybicgOiAnJzsK
ICAgICAgICByZXR1cm4geyB0b3RhbCwgdXNlZCwgcGN0LCBsZXZlbCB9OwogICAgICB9CgogICAg
ICBmdW5jdGlvbiB0b2FzdChtc2csIGlzRXJyb3IgPSBmYWxzZSkgewogICAgICAgIGNvbnN0IGVs
ID0gJCgnI3RvYXN0Jyk7CiAgICAgICAgZWwudGV4dENvbnRlbnQgPSBtc2c7CiAgICAgICAgZWwu
Y2xhc3NOYW1lID0gYHRvYXN0IHNob3cke2lzRXJyb3IgPyAnIGVycm9yJyA6ICcnfWA7CiAgICAg
ICAgY2xlYXJUaW1lb3V0KHRvYXN0VGltZXIpOwogICAgICAgIHRvYXN0VGltZXIgPSBzZXRUaW1l
b3V0KCgpID0+IHsgZWwuY2xhc3NOYW1lID0gJ3RvYXN0JzsgfSwgMjgwMCk7CiAgICAgIH0KCiAg
ICAgIGZ1bmN0aW9uIHNldEVycm9yKG1zZyA9ICcnKSB7CiAgICAgICAgY29uc3QgcGFuZWwgPSAk
KCcjZXJyb3ItcGFuZWwnKTsKICAgICAgICBjb25zdCBkb3QgPSAkKCcjY29ubi1kb3QnKTsKICAg
ICAgICBwYW5lbC50ZXh0Q29udGVudCA9IG1zZzsKICAgICAgICBwYW5lbC5zdHlsZS5kaXNwbGF5
ID0gbXNnID8gJ2Jsb2NrJyA6ICdub25lJzsKICAgICAgICBkb3QuY2xhc3NMaXN0LnRvZ2dsZSgn
ZXJyb3InLCBCb29sZWFuKG1zZykpOwogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBjb3B5
VGV4dCh0ZXh0LCBzdWNjZXNzTXNnKSB7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGlmIChuYXZp
Z2F0b3IuY2xpcGJvYXJkICYmIG5hdmlnYXRvci5jbGlwYm9hcmQud3JpdGVUZXh0KSB7CiAgICAg
ICAgICAgIGF3YWl0IG5hdmlnYXRvci5jbGlwYm9hcmQud3JpdGVUZXh0KHRleHQpOwogICAgICAg
ICAgfSBlbHNlIHsKICAgICAgICAgICAgdGhyb3cgbmV3IEVycm9yKCdmYWxsYmFjaycpOwogICAg
ICAgICAgfQogICAgICAgICAgaWYgKHN1Y2Nlc3NNc2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAg
ICAgICAgcmV0dXJuIHRydWU7CiAgICAgICAgfSBjYXRjaCAoXykgewogICAgICAgICAgdHJ5IHsK
ICAgICAgICAgICAgY29uc3QgYXJlYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ3RleHRhcmVh
Jyk7CiAgICAgICAgICAgIGFyZWEudmFsdWUgPSB0ZXh0OwogICAgICAgICAgICBhcmVhLnN0eWxl
LnBvc2l0aW9uID0gJ2ZpeGVkJzsKICAgICAgICAgICAgYXJlYS5zdHlsZS5vcGFjaXR5ID0gJzAn
OwogICAgICAgICAgICBkb2N1bWVudC5ib2R5LmFwcGVuZENoaWxkKGFyZWEpOwogICAgICAgICAg
ICBhcmVhLnNlbGVjdCgpOwogICAgICAgICAgICBkb2N1bWVudC5leGVjQ29tbWFuZCgnY29weScp
OwogICAgICAgICAgICBhcmVhLnJlbW92ZSgpOwogICAgICAgICAgICBpZiAoc3VjY2Vzc01zZykg
dG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICAgIHJldHVybiB0cnVlOwogICAgICAgICAgfSBj
YXRjaCAoX18pIHsKICAgICAgICAgICAgdG9hc3QoJ+WkjeWItuWksei0pe+8jOivt+aJi+WKqOWk
jeWIticsIHRydWUpOwogICAgICAgICAgICByZXR1cm4gZmFsc2U7CiAgICAgICAgICB9CiAgICAg
ICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiByZXF1ZXN0KHBhdGgsIG9wdGlvbnMg
PSB7fSkgewogICAgICAgIGNvbnN0IGhlYWRlcnMgPSB7IEFjY2VwdDogJ2FwcGxpY2F0aW9uL2pz
b24nLCAuLi4ob3B0aW9ucy5oZWFkZXJzIHx8IHt9KSB9OwogICAgICAgIGlmIChvcHRpb25zLm1l
dGhvZCAmJiBvcHRpb25zLm1ldGhvZCAhPT0gJ0dFVCcpIHsKICAgICAgICAgIGhlYWRlcnNbJ1gt
U0ItQWRtaW4nXSA9ICcxJzsKICAgICAgICAgIGhlYWRlcnNbJ0NvbnRlbnQtVHlwZSddID0gJ2Fw
cGxpY2F0aW9uL2pzb24nOwogICAgICAgIH0KICAgICAgICBjb25zdCByZXNwID0gYXdhaXQgZmV0
Y2goYC9hZG1pbi9hcGkke3BhdGh9YCwgewogICAgICAgICAgY2FjaGU6ICduby1zdG9yZScsCiAg
ICAgICAgICBjcmVkZW50aWFsczogJ3NhbWUtb3JpZ2luJywKICAgICAgICAgIC4uLm9wdGlvbnMs
CiAgICAgICAgICBoZWFkZXJzCiAgICAgICAgfSk7CiAgICAgICAgbGV0IGRhdGEgPSB7fTsKICAg
ICAgICB0cnkgeyBkYXRhID0gYXdhaXQgcmVzcC5qc29uKCk7IH0gY2F0Y2ggKF8pIHt9CiAgICAg
ICAgaWYgKCFyZXNwLm9rKSB0aHJvdyBuZXcgRXJyb3IoZGF0YS5lcnJvciB8fCBg6K+35rGC5aSx
6LSl77yIJHtyZXNwLnN0YXR1c33vvIlgKTsKICAgICAgICByZXR1cm4gZGF0YTsKICAgICAgfQoK
ICAgICAgLyogUmVuZGVyIDYwLXNlY29uZCBXYXZlZm9ybSBTVkcgKi8KICAgICAgZnVuY3Rpb24g
ZHJhd1dhdmUoKSB7CiAgICAgICAgY29uc3Qgc3ZnID0gJCgnI21pbmktd2F2ZScpOwogICAgICAg
IGNvbnN0IHcgPSA0ODAsIGggPSA1OCwgcGFkVG9wID0gNiwgcGFkQm90ID0gNDsKICAgICAgICBj
b25zdCBwZWFrID0gTWF0aC5tYXgoMTAyNCwgLi4uc3RhdGUud2F2ZSk7CiAgICAgICAgY29uc3Qg
cHRzID0gc3RhdGUud2F2ZS5tYXAoKHYsIGkpID0+IHsKICAgICAgICAgIGNvbnN0IHggPSAoaSAq
IHcgLyAoc3RhdGUud2F2ZS5sZW5ndGggLSAxKSkudG9GaXhlZCgxKTsKICAgICAgICAgIGNvbnN0
IHkgPSAoaCAtIHBhZEJvdCAtIChNYXRoLm1heCgwLCB2KSAvIHBlYWspICogKGggLSBwYWRUb3Ag
LSBwYWRCb3QpKS50b0ZpeGVkKDEpOwogICAgICAgICAgcmV0dXJuIFt4LCB5XTsKICAgICAgICB9
KTsKICAgICAgICBjb25zdCBkID0gcHRzLm1hcCgocCwgaSkgPT4gYCR7aSA/ICdMJyA6ICdNJ30k
e3BbMF19LCR7cFsxXX1gKS5qb2luKCcgJyk7CiAgICAgICAgY29uc3QgYXJlYSA9IGAke2R9IEwk
e3d9LCR7aH0gTDAsJHtofSBaYDsKICAgICAgICBzdmcuaW5uZXJIVE1MID0gYDxwYXRoIGQ9IiR7
YXJlYX0iIGZpbGw9InZhcigtLWFjY2VudCkiIG9wYWNpdHk9IjAuMTIiLz48cGF0aCBkPSIke2R9
IiBmaWxsPSJub25lIiBzdHJva2U9InZhcigtLWFjY2VudCkiIHN0cm9rZS13aWR0aD0iMiIgc3Ry
b2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8+YDsKICAgICAgICBj
b25zdCBtYXhPYnNlcnZlZCA9IE1hdGgubWF4KC4uLnN0YXRlLndhdmUpOwogICAgICAgICQoJyN3
YXZlLW1ldGEnKS50ZXh0Q29udGVudCA9IGDlhajkvZPnlKjmiLfkuIrkvKDkuI7kuIvovb3lkIjo
rqEgwrcgNjDnp5Lls7DlgLwgJHtmb3JtYXRTcGVlZChtYXhPYnNlcnZlZCl9YDsKICAgICAgfQoK
ICAgICAgLyogMzAtZGF5IERhaWx5IFRyYWZmaWMgSGlzdG9yeSBTVkcgQmFyIENoYXJ0ICg2MHMg
cG9sbGluZykgKi8KICAgICAgZnVuY3Rpb24gc3luY0hpc3RvcnlVc2VyT3B0aW9ucygpIHsKICAg
ICAgICBjb25zdCBzZWxlY3QgPSAkKCcjaGlzdC11c2VyLXNlbGVjdCcpOwogICAgICAgIGNvbnN0
IHNpZyA9IHN0YXRlLnVzZXJzLm1hcCh1ID0+IGAke3UudXNlcm5hbWV9OiR7dS5ub3RlIHx8ICcn
fWApLmpvaW4oJ3wnKTsKICAgICAgICBpZiAoc2lnID09PSBzdGF0ZS5oaXN0VXNlclNpZykgcmV0
dXJuOwogICAgICAgIHN0YXRlLmhpc3RVc2VyU2lnID0gc2lnOwogICAgICAgIGNvbnN0IHByZXYg
PSBzdGF0ZS5oaXN0VXNlcjsKICAgICAgICBjb25zdCBzdGlsbEV4aXN0cyA9ICFwcmV2IHx8IHN0
YXRlLnVzZXJzLnNvbWUodSA9PiB1LnVzZXJuYW1lID09PSBwcmV2KTsKICAgICAgICBjb25zdCBu
ZXh0VmFsID0gc3RpbGxFeGlzdHMgPyBwcmV2IDogJyc7CiAgICAgICAgc2VsZWN0LmlubmVySFRN
TCA9ICc8b3B0aW9uIHZhbHVlPSIiPuWFqOacjeaAu+iuoTwvb3B0aW9uPicgKyBzdGF0ZS51c2Vy
cy5tYXAodSA9PiB7CiAgICAgICAgICBjb25zdCBsYWJlbCA9IHUubm90ZSA/IGAke3UudXNlcm5h
bWV977yIJHt1Lm5vdGV977yJYCA6IHUudXNlcm5hbWU7CiAgICAgICAgICByZXR1cm4gYDxvcHRp
b24gdmFsdWU9IiR7ZXNjYXBlSHRtbCh1LnVzZXJuYW1lKX0iPiR7ZXNjYXBlSHRtbChsYWJlbCl9
PC9vcHRpb24+YDsKICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgICBzdGF0ZS5oaXN0VXNlciA9
IG5leHRWYWw7CiAgICAgICAgc2VsZWN0LnZhbHVlID0gbmV4dFZhbDsKICAgICAgICBpZiAoIXN0
aWxsRXhpc3RzKSBsb2FkSGlzdG9yeSgpOwogICAgICB9CgogICAgICBmdW5jdGlvbiByZW5kZXJI
aXN0b3J5Q2hhcnQoZGF0YSkgewogICAgICAgIGNvbnN0IHNlcmllcyA9IEFycmF5LmlzQXJyYXko
ZGF0YS5zZXJpZXMpID8gZGF0YS5zZXJpZXMgOiBbXTsKICAgICAgICBzdGF0ZS5oaXN0U2VyaWVz
ID0gc2VyaWVzOwogICAgICAgICQoJyNoaXN0LXRvdGFsLWJhZGdlJykudGV4dENvbnRlbnQgPSBg
5ZCI6K6hICR7Zm9ybWF0Qnl0ZXMoZGF0YS50b3RhbF91c2VkX2J5dGVzIHx8IDApfWA7CiAgICAg
ICAgY29uc3Qgc3ZnID0gJCgnI2hpc3Qtc3ZnJyk7CiAgICAgICAgY29uc3QgdGlwID0gJCgnI2hp
c3QtdG9vbHRpcCcpOwogICAgICAgIHRpcC5jbGFzc0xpc3QucmVtb3ZlKCdzaG93Jyk7CgogICAg
ICAgIGNvbnN0IHcgPSA0ODAsIGggPSAxMTIsIHBhZEwgPSA0NiwgcGFkUiA9IDYsIHBhZFQgPSAx
MCwgcGFkQiA9IDE4OwogICAgICAgIGNvbnN0IHBsb3RXID0gdyAtIHBhZEwgLSBwYWRSOwogICAg
ICAgIGNvbnN0IHBsb3RIID0gaCAtIHBhZFQgLSBwYWRCOwogICAgICAgIGNvbnN0IGJhc2VZID0g
cGFkVCArIHBsb3RIOwoKICAgICAgICBpZiAoIXNlcmllcy5sZW5ndGgpIHsKICAgICAgICAgIHN2
Zy5pbm5lckhUTUwgPSBgPGxpbmUgeDE9IiR7cGFkTH0iIHkxPSIke2Jhc2VZfSIgeDI9IiR7dyAt
IHBhZFJ9IiB5Mj0iJHtiYXNlWX0iIHN0cm9rZT0idmFyKC0tbGluZSkiIHN0cm9rZS13aWR0aD0i
MSIvPgogICAgICAgICAgICA8dGV4dCB4PSIke3BhZEwgKyBwbG90VyAvIDJ9IiB5PSIke3BhZFQg
KyBwbG90SCAvIDJ9IiB0ZXh0LWFuY2hvcj0ibWlkZGxlIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZv
bnQtc2l6ZT0iMTEiPui/kSAzMCDlpKnmmoLml6DmtYHph4/orrDlvZU8L3RleHQ+YDsKICAgICAg
ICAgIHJldHVybjsKICAgICAgICB9CgogICAgICAgIGNvbnN0IG1heFZhbCA9IE1hdGgubWF4KDAs
IC4uLnNlcmllcy5tYXAoZCA9PiBOdW1iZXIoZC51c2VkX2J5dGVzIHx8IDApKSk7CiAgICAgICAg
Y29uc3QgYWxsWmVybyA9IG1heFZhbCA8PSAwOwogICAgICAgIGNvbnN0IG4gPSBzZXJpZXMubGVu
Z3RoOwogICAgICAgIGNvbnN0IHNsb3QgPSBwbG90VyAvIG47CiAgICAgICAgY29uc3QgYmFyVyA9
IE1hdGgubWF4KDUsIE1hdGgubWluKDEwLCBzbG90IC0gNCkpOwoKICAgICAgICBjb25zdCBndWlk
ZXMgPSBbCiAgICAgICAgICBgPGxpbmUgeDE9IiR7cGFkTH0iIHkxPSIke3BhZFR9IiB4Mj0iJHt3
IC0gcGFkUn0iIHkyPSIke3BhZFR9IiBzdHJva2U9InZhcigtLWxpbmUpIiBzdHJva2UtZGFzaGFy
cmF5PSIzIDMiIHN0cm9rZS13aWR0aD0iMSIvPmAsCiAgICAgICAgICBgPGxpbmUgeDE9IiR7cGFk
TH0iIHkxPSIke3BhZFQgKyBwbG90SCAvIDJ9IiB4Mj0iJHt3IC0gcGFkUn0iIHkyPSIke3BhZFQg
KyBwbG90SCAvIDJ9IiBzdHJva2U9InZhcigtLWxpbmUpIiBzdHJva2UtZGFzaGFycmF5PSIzIDMi
IHN0cm9rZS13aWR0aD0iMSIvPmAsCiAgICAgICAgICBgPGxpbmUgeDE9IiR7cGFkTH0iIHkxPSIk
e2Jhc2VZfSIgeDI9IiR7dyAtIHBhZFJ9IiB5Mj0iJHtiYXNlWX0iIHN0cm9rZT0idmFyKC0tbGlu
ZSkiIHN0cm9rZS13aWR0aD0iMSIvPmAKICAgICAgICBdOwoKICAgICAgICBjb25zdCB5TGFiZWxz
ID0gYWxsWmVybwogICAgICAgICAgPyBgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7YmFzZVkg
KyAzfSIgdGV4dC1hbmNob3I9ImVuZCIgZmlsbD0idmFyKC0tbXV0ZWQpIiBmb250LXNpemU9IjEw
Ij4wIEI8L3RleHQ+YAogICAgICAgICAgOiBgPHRleHQgeD0iJHtwYWRMIC0gNX0iIHk9IiR7cGFk
VCArIDR9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0i
MTAiPiR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhtYXhWYWwpKX08L3RleHQ+CiAgICAgICAgICAg
ICA8dGV4dCB4PSIke3BhZEwgLSA1fSIgeT0iJHtwYWRUICsgcGxvdEggLyAyICsgM30iIHRleHQt
YW5jaG9yPSJlbmQiIGZpbGw9InZhcigtLW11dGVkKSIgZm9udC1zaXplPSIxMCI+JHtlc2NhcGVI
dG1sKGZvcm1hdEJ5dGVzKG1heFZhbCAvIDIpKX08L3RleHQ+CiAgICAgICAgICAgICA8dGV4dCB4
PSIke3BhZEwgLSA1fSIgeT0iJHtiYXNlWSArIDN9IiB0ZXh0LWFuY2hvcj0iZW5kIiBmaWxsPSJ2
YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPjA8L3RleHQ+YDsKCiAgICAgICAgY29uc3QgeElu
ZGljZXMgPSBBcnJheS5mcm9tKG5ldyBTZXQoWzAsIE1hdGguZmxvb3IoKG4gLSAxKSAvIDIpLCBu
IC0gMV0pKTsKICAgICAgICBjb25zdCB4TGFiZWxzID0geEluZGljZXMubWFwKGlkeCA9PiB7CiAg
ICAgICAgICBjb25zdCBjeCA9IHBhZEwgKyBpZHggKiBzbG90ICsgc2xvdCAvIDI7CiAgICAgICAg
ICBjb25zdCBhbmNob3IgPSBpZHggPT09IDAgPyAnc3RhcnQnIDogaWR4ID09PSBuIC0gMSA/ICdl
bmQnIDogJ21pZGRsZSc7CiAgICAgICAgICBjb25zdCB4UG9zID0gaWR4ID09PSAwID8gcGFkTCA6
IGlkeCA9PT0gbiAtIDEgPyAodyAtIHBhZFIpIDogY3g7CiAgICAgICAgICBjb25zdCBsYWJlbCA9
IFN0cmluZyhzZXJpZXNbaWR4XS5kYXkgfHwgJycpLnNsaWNlKDUpOwogICAgICAgICAgcmV0dXJu
IGA8dGV4dCB4PSIke3hQb3MudG9GaXhlZCgxKX0iIHk9IiR7aCAtIDN9IiB0ZXh0LWFuY2hvcj0i
JHthbmNob3J9IiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZvbnQtc2l6ZT0iMTAiPiR7ZXNjYXBlSHRt
bChsYWJlbCl9PC90ZXh0PmA7CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IGJh
cnMgPSBzZXJpZXMubWFwKChpdGVtLCBpKSA9PiB7CiAgICAgICAgICBjb25zdCB2YWwgPSBOdW1i
ZXIoaXRlbS51c2VkX2J5dGVzIHx8IDApOwogICAgICAgICAgY29uc3QgeCA9IHBhZEwgKyBpICog
c2xvdCArIChzbG90IC0gYmFyVykgLyAyOwogICAgICAgICAgY29uc3QgYmggPSBhbGxaZXJvID8g
MiA6ICh2YWwgPiAwID8gTWF0aC5tYXgoMywgKHZhbCAvIG1heFZhbCkgKiAocGxvdEggLSAyKSkg
OiAyKTsKICAgICAgICAgIGNvbnN0IHkgPSBiYXNlWSAtIGJoOwogICAgICAgICAgY29uc3QgaXNa
ZXJvID0gdmFsIDw9IDA7CiAgICAgICAgICBjb25zdCByeCA9IGlzWmVybyA/IDEgOiAyLjU7CiAg
ICAgICAgICByZXR1cm4gYDxyZWN0IGNsYXNzPSJoaXN0LWJhciR7aXNaZXJvID8gJyB6ZXJvJyA6
ICcnfSIgZGF0YS1oaXN0LWJhcj0iJHtpfSIgeD0iJHt4LnRvRml4ZWQoMSl9IiB5PSIke3kudG9G
aXhlZCgxKX0iIHdpZHRoPSIke2JhclcudG9GaXhlZCgxKX0iIGhlaWdodD0iJHtiaC50b0ZpeGVk
KDEpfSIgcng9IiR7cnh9Ii8+CiAgICAgICAgICAgIDxyZWN0IGNsYXNzPSJoaXN0LWhpdCIgZGF0
YS1oaXN0LWlkeD0iJHtpfSIgeD0iJHsocGFkTCArIGkgKiBzbG90KS50b0ZpeGVkKDEpfSIgeT0i
JHtwYWRUfSIgd2lkdGg9IiR7c2xvdC50b0ZpeGVkKDEpfSIgaGVpZ2h0PSIke3Bsb3RIfSIvPmA7
CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IGVtcHR5SGludCA9IGFsbFplcm8K
ICAgICAgICAgID8gYDx0ZXh0IHg9IiR7cGFkTCArIHBsb3RXIC8gMn0iIHk9IiR7cGFkVCArIHBs
b3RIIC8gMiAtIDJ9IiB0ZXh0LWFuY2hvcj0ibWlkZGxlIiBmaWxsPSJ2YXIoLS1tdXRlZCkiIGZv
bnQtc2l6ZT0iMTEiPui/kSAzMCDlpKnmmoLml6DmtYHph4/orrDlvZU8L3RleHQ+YAogICAgICAg
ICAgOiAnJzsKCiAgICAgICAgc3ZnLmlubmVySFRNTCA9IGAke2d1aWRlcy5qb2luKCcnKX0ke3lM
YWJlbHN9JHt4TGFiZWxzfSR7YmFyc30ke2VtcHR5SGludH1gOwogICAgICB9CgogICAgICBsZXQg
aGlzdFJlcVNlcSA9IDA7CiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWRIaXN0b3J5KGZvcmNlID0g
ZmFsc2UpIHsKICAgICAgICBpZiAoc3RhdGUuaGlzdExvYWRpbmcgJiYgIWZvcmNlKSByZXR1cm47
CiAgICAgICAgY29uc3Qgc2VxID0gKytoaXN0UmVxU2VxOwogICAgICAgIHN0YXRlLmhpc3RMb2Fk
aW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgcSA9IHN0YXRlLmhpc3RV
c2VyID8gYCZ1c2VybmFtZT0ke2VuY29kZVVSSUNvbXBvbmVudChzdGF0ZS5oaXN0VXNlcil9YCA6
ICcnOwogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoYC9oaXN0b3J5P2RheXM9
MzAke3F9YCk7CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0UmVxU2VxKSByZW5kZXJIaXN0b3J5
Q2hhcnQoZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoXykgewogICAgICAgICAgaWYgKHNlcSA9PT0g
aGlzdFJlcVNlcSkgJCgnI2hpc3QtdG90YWwtYmFkZ2UnKS50ZXh0Q29udGVudCA9ICfliqDovb3l
pLHotKUnOwogICAgICAgIH0gZmluYWxseSB7CiAgICAgICAgICBpZiAoc2VxID09PSBoaXN0UmVx
U2VxKSBzdGF0ZS5oaXN0TG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAg
JCgnI2hpc3QtdXNlci1zZWxlY3QnKS5hZGRFdmVudExpc3RlbmVyKCdjaGFuZ2UnLCBlID0+IHsK
ICAgICAgICBzdGF0ZS5oaXN0VXNlciA9IGUudGFyZ2V0LnZhbHVlOwogICAgICAgIGxvYWRIaXN0
b3J5KHRydWUpOwogICAgICB9KTsKCiAgICAgICQoJyNoaXN0LXN2ZycpLmFkZEV2ZW50TGlzdGVu
ZXIoJ21vdXNlbW92ZScsIGUgPT4gewogICAgICAgIGNvbnN0IGhpdCA9IGUudGFyZ2V0LmNsb3Nl
c3QoJ1tkYXRhLWhpc3QtaWR4XScpOwogICAgICAgIGNvbnN0IHRpcCA9ICQoJyNoaXN0LXRvb2x0
aXAnKTsKICAgICAgICBpZiAoIWhpdCkgewogICAgICAgICAgdGlwLmNsYXNzTGlzdC5yZW1vdmUo
J3Nob3cnKTsKICAgICAgICAgICQkKCcjaGlzdC1zdmcgLmhpc3QtYmFyLmFjdGl2ZScpLmZvckVh
Y2goYiA9PiBiLmNsYXNzTGlzdC5yZW1vdmUoJ2FjdGl2ZScpKTsKICAgICAgICAgIHJldHVybjsK
ICAgICAgICB9CiAgICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGhpdC5kYXRhc2V0Lmhpc3RJZHgp
OwogICAgICAgIGNvbnN0IGl0ZW0gPSBzdGF0ZS5oaXN0U2VyaWVzW2lkeF07CiAgICAgICAgaWYg
KCFpdGVtKSByZXR1cm47CiAgICAgICAgJCQoJyNoaXN0LXN2ZyAuaGlzdC1iYXIuYWN0aXZlJyku
Zm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnJlbW92ZSgnYWN0aXZlJykpOwogICAgICAgIGNvbnN0
IGJhciA9ICQoYCNoaXN0LXN2ZyBbZGF0YS1oaXN0LWJhcj0iJHtpZHh9Il1gKTsKICAgICAgICBp
ZiAoYmFyKSBiYXIuY2xhc3NMaXN0LmFkZCgnYWN0aXZlJyk7CiAgICAgICAgdGlwLmlubmVySFRN
TCA9IGA8ZGl2IHN0eWxlPSJmb250LXdlaWdodDo3MDA7bWFyZ2luLWJvdHRvbToycHgiPiR7ZXNj
YXBlSHRtbChpdGVtLmRheSl9PC9kaXY+CiAgICAgICAgICA8ZGl2PuaAu+iuoe+8miR7ZXNjYXBl
SHRtbChmb3JtYXRCeXRlcyhpdGVtLnVzZWRfYnl0ZXMpKX08L2Rpdj4KICAgICAgICAgIDxkaXY+
5LiK5Lyg77yaJHtlc2NhcGVIdG1sKGZvcm1hdEJ5dGVzKGl0ZW0udXBsb2FkX2J5dGVzKSl9IMK3
IOS4i+i9ve+8miR7ZXNjYXBlSHRtbChmb3JtYXRCeXRlcyhpdGVtLmRvd25sb2FkX2J5dGVzKSl9
PC9kaXY+YDsKICAgICAgICB0aXAuY2xhc3NMaXN0LmFkZCgnc2hvdycpOwogICAgICAgIGNvbnN0
IHdyYXBSZWN0ID0gJCgnI2hpc3Qtd3JhcCcpLmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAg
ICAgIGNvbnN0IHRpcFcgPSB0aXAub2Zmc2V0V2lkdGggfHwgMTYwOwogICAgICAgIGNvbnN0IHJh
dGlvID0gKGlkeCArIDAuNSkgLyBNYXRoLm1heCgxLCBzdGF0ZS5oaXN0U2VyaWVzLmxlbmd0aCk7
CiAgICAgICAgY29uc3QgYXBwcm94WCA9IDQ2ICsgcmF0aW8gKiAod3JhcFJlY3Qud2lkdGggLSA1
Mik7CiAgICAgICAgY29uc3QgbGVmdCA9IHJhdGlvID4gMC41NQogICAgICAgICAgPyBNYXRoLm1h
eCg0LCBhcHByb3hYIC0gdGlwVyAtIDEwKQogICAgICAgICAgOiBNYXRoLm1heCg0LCBNYXRoLm1p
bih3cmFwUmVjdC53aWR0aCAtIHRpcFcgLSA0LCBhcHByb3hYICsgMTApKTsKICAgICAgICB0aXAu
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
ICBjb25zdCBhbGxVc2VycyA9IHN0YXRlLnVzZXJzOwogICAgICAgIGNvbnN0IGFkbWluVXNlciA9
IGFsbFVzZXJzLmZpbmQodSA9PiB1LmlzX2FkbWluKTsKICAgICAgICBpZiAoYWRtaW5Vc2VyKSB7
CiAgICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgoYWRtaW5Vc2VyLnVzZXJuYW1l
IHx8ICc/Jykuc2xpY2UoMCwgMSkudG9VcHBlckNhc2UoKSk7CiAgICAgICAgICBjb25zdCB1bmFt
ZSA9IGVzY2FwZUh0bWwoYWRtaW5Vc2VyLnVzZXJuYW1lKTsKICAgICAgICAgIGNvbnN0IGFkbWlu
VGl0bGUgPSBhZG1pblVzZXIubm90ZSB8fCAn566h55CG5ZGYJzsKICAgICAgICAgIGNvbnN0IHBy
aW1hcnlUaXRsZSA9IGVzY2FwZUh0bWwoYWRtaW5UaXRsZSk7CiAgICAgICAgICBjb25zdCBzZWNv
bmRhcnlMaW5lID0gYCR7dW5hbWV9IMK3ICR7ZXNjYXBlSHRtbChwb3J0c1RleHQoYWRtaW5Vc2Vy
KSl9YDsKICAgICAgICAgIGFkbWluWm9uZS5zdHlsZS5kaXNwbGF5ID0gJ2Jsb2NrJzsKICAgICAg
ICAgIGFkbWluWm9uZS5pbm5lckhUTUwgPSBgPGFydGljbGUgY2xhc3M9ImFkbWluLWNhcmQiIGRh
dGEtYWRtaW4tdXNlcj0iJHt1bmFtZX0iPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1j
YXJkLWhlYWQiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9ImFkbWluLWNhcmQtdGl0bGUiPjxz
cGFuPueuoeeQhuWRmOmdouadvzwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJ1LWJhZGdlcyI+CiAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0ibmV0LWJhZGdlIG5ldC1p
ZGxlIiBkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiPuepuumXsjwvc3Bhbj4KICAgICAgICAgICAgICAg
IDxzcGFuIGNsYXNzPSJiYWRnZSBwcmlvLWFkbWluIiB0aXRsZT0i5pyA6auY5LyY5YWI57qn77yI
cHJpbyAw77yJIj7wn5GRPC9zcGFuPgogICAgICAgICAgICAgICAgJHttb2RlQmFkZ2VIdG1sKGFk
bWluVXNlcil9CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1jYXJkLW1haW4iPgogICAgICAgICAgICAgIDxkaXYgY2xh
c3M9InUtaWQiPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyIGFkbSI+JHtpbml0
aWFsfTwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LW5hbWUtcm93Ij4KICAgICAgICAgICAgICAgICAg
ICA8c3BhbiBjbGFzcz0idS1uYW1lIj4ke3ByaW1hcnlUaXRsZX08L3NwYW4+CiAgICAgICAgICAg
ICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXBvcnRzIj4ke3Nl
Y29uZGFyeUxpbmV9PC9kaXY+CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1tZXRyaWNzIj4KICAgICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9ImFkbWluLXN0YXRzIj4KICAgICAgICAgICAgICAgICAgPGRpdj48
c3Bhbj7lrp7ml7bpgJ/luqY8L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJzcGVlZCI+4oCUPC9z
dHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXY+PHNwYW4+5LiK5LygPC9zcGFuPjxz
dHJvbmcgZGF0YS1maWVsZD0idXBsb2FkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAg
ICAgICAgPGRpdj48c3Bhbj7kuIvovb08L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJkb3dubG9h
ZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXY+PHNwYW4+5pys5pyI
5bey55SoPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0idXNlZCI+4oCUPC9zdHJvbmc+PC9kaXY+
CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiIHN0eWxlPSJmb250LXNpemU6MTFweCI+CiAgICAg
ICAgICAgICAgICAgICAgPHNwYW4gZGF0YS1maWVsZD0icXVvdGEtbGVmdCI+PC9zcGFuPgogICAg
ICAgICAgICAgICAgICAgIDxzcGFuIGRhdGEtZmllbGQ9InF1b3RhLXJpZ2h0Ij48L3NwYW4+CiAg
ICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFj
ayIgc3R5bGU9Im1hcmdpbjo0cHggMCAwO2hlaWdodDo1cHgiPjxkaXYgY2xhc3M9ImJhciIgZGF0
YS1maWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvZGl2PjwvZGl2PgogICAgICAgICAgICAg
ICAgPC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0i
YWRtaW4tYWN0aW9ucyI+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5
cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249ImNvcHkiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWI
tuiuoumYhTwvYnV0dG9uPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHBy
aW1hcnkiIHR5cGU9ImJ1dHRvbiIgZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3Vu
YW1lfSI+566h55CG5ZGY6K6+572uPC9idXR0b24+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAg
ICAgICAgIDwvZGl2PgogICAgICAgICAgPC9hcnRpY2xlPmA7CiAgICAgICAgfSBlbHNlIHsKICAg
ICAgICAgIGFkbWluWm9uZS5zdHlsZS5kaXNwbGF5ID0gJ25vbmUnOwogICAgICAgICAgYWRtaW5a
b25lLmlubmVySFRNTCA9ICcnOwogICAgICAgIH0KCiAgICAgICAgY29uc3Qgbm9ybWFsVXNlcnMg
PSBhbGxVc2VycwogICAgICAgICAgLmZpbHRlcih1ID0+ICF1LmlzX2FkbWluKQogICAgICAgICAg
Lm1hcCgodSwgaWR4KSA9PiAoeyB1LCBpZHggfSkpCiAgICAgICAgICAuc29ydCgoYSwgYikgPT4g
ewogICAgICAgICAgICBjb25zdCBwYSA9IGEudS5wcmlvcml0eSA9PT0gJ3ZpcCcgPyAwIDogMTsK
ICAgICAgICAgICAgY29uc3QgcGIgPSBiLnUucHJpb3JpdHkgPT09ICd2aXAnID8gMCA6IDE7CiAg
ICAgICAgICAgIHJldHVybiBwYSAhPT0gcGIgPyBwYSAtIHBiIDogYS5pZHggLSBiLmlkeDsKICAg
ICAgICAgIH0pCiAgICAgICAgICAubWFwKHggPT4geC51KTsKCiAgICAgICAgY29uc3QgZmlsdGVy
ZWQgPSBzdGF0ZS5wcmlvcml0eUZpbHRlciA9PT0gJ2FsbCcKICAgICAgICAgID8gbm9ybWFsVXNl
cnMKICAgICAgICAgIDogbm9ybWFsVXNlcnMuZmlsdGVyKHUgPT4gKHUucHJpb3JpdHkgPT09ICd2
aXAnID8gJ3ZpcCcgOiAnc3RhbmRhcmQnKSA9PT0gc3RhdGUucHJpb3JpdHlGaWx0ZXIpOwoKICAg
ICAgICAkKCcjdXNlcnMtdGl0bGUnKS50ZXh0Q29udGVudCA9ICfnlKjmiLfpnaLmnb8nOwoKICAg
ICAgICBpZiAoIW5vcm1hbFVzZXJzLmxlbmd0aCkgewogICAgICAgICAgY2FyZHNCb3guaW5uZXJI
VE1MID0gJzxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+
5pqC5peg5pmu6YCa55So5oi377yM54K55Ye75Y+z5LiK6KeS44CM77yLIOaWsOW7uueUqOaIt+OA
jeW8gOWni+a3u+WKoDwvZGl2Pic7CiAgICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gJzx0
cj48dGQgY29sc3Bhbj0iOSIgc3R5bGU9InRleHQtYWxpZ246Y2VudGVyO2NvbG9yOnZhcigtLW11
dGVkKTtwYWRkaW5nOjQwcHgiPuaaguaXoOaZrumAmueUqOaItzwvdGQ+PC90cj4nOwogICAgICAg
ICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoIWZpbHRlcmVkLmxlbmd0aCkgewogICAg
ICAgICAgY2FyZHNCb3guaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9
ImdyaWQtY29sdW1uOjEgLyAtMSI+5b2T5YmN5LyY5YWI57qn562b6YCJ5p2h5Lu25LiL5pqC5peg
55So5oi3PC9kaXY+JzsKICAgICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSAnPHRyPjx0ZCBj
b2xzcGFuPSI5IiBzdHlsZT0idGV4dC1hbGlnbjpjZW50ZXI7Y29sb3I6dmFyKC0tbXV0ZWQpO3Bh
ZGRpbmc6NDBweCI+5b2T5YmN5LyY5YWI57qn562b6YCJ5p2h5Lu25LiL5pqC5peg55So5oi3PC90
ZD48L3RyPic7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjYXJkc0JveC5p
bm5lckhUTUwgPSBmaWx0ZXJlZC5tYXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFsID0g
ZXNjYXBlSHRtbCgodS51c2VybmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkp
OwogICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAg
ICAgY29uc3QgaGFzTm90ZSA9IEJvb2xlYW4odS5ub3RlKTsKICAgICAgICAgIGNvbnN0IHByaW1h
cnlUaXRsZSA9IGhhc05vdGUgPyBlc2NhcGVIdG1sKHUubm90ZSkgOiB1bmFtZTsKICAgICAgICAg
IGNvbnN0IHNlY29uZGFyeUxpbmUgPSBoYXNOb3RlCiAgICAgICAgICAgID8gYCR7dW5hbWV9IMK3
ICR7ZXNjYXBlSHRtbChwb3J0c1RleHQodSkpfWAKICAgICAgICAgICAgOiBlc2NhcGVIdG1sKHBv
cnRzVGV4dCh1KSk7CiAgICAgICAgICByZXR1cm4gYDxhcnRpY2xlIGNsYXNzPSJ1LWNhcmQke3Uu
ZW5hYmxlZCA/ICcnIDogJyBpcy1kaXNhYmxlZCd9IiBkYXRhLWNhcmQtdXNlcj0iJHt1bmFtZX0i
PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXRvcCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFz
cz0idS1pZCI+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIiPiR7aW5pdGlhbH08
L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0idS1uYW1lLXJvdyI+CiAgICAgICAgICAgICAgICAgICAgPHNw
YW4gY2xhc3M9InUtbmFtZSI+JHtwcmltYXJ5VGl0bGV9PC9zcGFuPgogICAgICAgICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1wb3J0cyI+JHtzZWNvbmRh
cnlMaW5lfTwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+
CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1iYWRnZXMiPgogICAgICAgICAgICAgICAgPHNw
YW4gY2xhc3M9Im5ldC1iYWRnZSBuZXQtaWRsZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdlIj7nqbrp
l7I8L3NwYW4+CiAgICAgICAgICAgICAgICAke3ByaW9yaXR5QmFkZ2VIdG1sKHUpfQogICAgICAg
ICAgICAgICAgJHtzdGF0dXNCYWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke21vZGVCYWRn
ZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke3NwZWVkQmFkZ2VIdG1sKHUpfQogICAgICAgICAg
ICAgICAgJHtpcEJhZGdlSHRtbCh1KX0KICAgICAgICAgICAgICAgICR7ZXhwaXJ5QmFkZ2VIdG1s
KHUpfQogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAg
IDxkaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAgICAgICAg
ICA8c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1sZWZ0Ij48L3NwYW4+CiAgICAgICAgICAgICAgICA8
c3BhbiBkYXRhLWZpZWxkPSJxdW90YS1yaWdodCI+PC9zcGFuPgogICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InRyYWNrIiBzdHlsZT0ibWFyZ2luOjZweCAwIDAi
PjxkaXYgY2xhc3M9ImJhciIgZGF0YS1maWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvZGl2
PjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtc3Rh
dHMiPgogICAgICAgICAgICAgIDxkaXY+PHNwYW4+5a6e5pe26YCf5bqmPC9zcGFuPjxzdHJvbmcg
ZGF0YS1maWVsZD0ic3BlZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgIDxkaXY+
PHNwYW4+5LiK5LygPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0idXBsb2FkIj7igJQ8L3N0cm9u
Zz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4i+i9vTwvc3Bhbj48c3Ryb25nIGRh
dGEtZmllbGQ9ImRvd25sb2FkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2
PjxzcGFuPuS4quS6uuW3sueUqDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwv
c3Ryb25nPjwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAgIDxkaXYgY2xhc3M9
InUtZm9vdCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0
b24iIGRhdGEtYWN0aW9uPSJjb3B5IiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7lpI3liLborqLpmIU8
L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gcHJpbWFyeSIgdHlw
ZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7nrqHn
kIY8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICA8L2FydGljbGU+YDsKICAg
ICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9IGZpbHRlcmVk
Lm1hcCh1ID0+IHsKICAgICAgICAgIGNvbnN0IGluaXRpYWwgPSBlc2NhcGVIdG1sKCh1LnVzZXJu
YW1lIHx8ICc/Jykuc2xpY2UoMCwgMSkudG9VcHBlckNhc2UoKSk7CiAgICAgICAgICBjb25zdCB1
bmFtZSA9IGVzY2FwZUh0bWwodS51c2VybmFtZSk7CiAgICAgICAgICBjb25zdCBoYXNOb3RlID0g
Qm9vbGVhbih1Lm5vdGUpOwogICAgICAgICAgY29uc3QgcHJpbWFyeVRpdGxlID0gaGFzTm90ZSA/
IGVzY2FwZUh0bWwodS5ub3RlKSA6IHVuYW1lOwogICAgICAgICAgY29uc3Qgc2Vjb25kYXJ5TGlu
ZSA9IGhhc05vdGUKICAgICAgICAgICAgPyBgJHt1bmFtZX0gwrcgJHtlc2NhcGVIdG1sKHBvcnRz
VGV4dCh1KSl9YAogICAgICAgICAgICA6IGVzY2FwZUh0bWwocG9ydHNUZXh0KHUpKTsKICAgICAg
ICAgIHJldHVybiBgPHRyIGRhdGEtcm93LXVzZXI9IiR7dW5hbWV9Ij4KICAgICAgICAgICAgPHRk
PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InQtdXNlciI+CiAgICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJhdmF0YXIiPiR7aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXY+CiAg
ICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImZvbnQtd2VpZ2h0OjY1MCI+JHtwcmltYXJ5VGl0
bGV9PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9u
dC1zaXplOjExcHgiPiR7c2Vjb25kYXJ5TGluZX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+
JHtzdGF0dXNCYWRnZUh0bWwodSl9PC90ZD4KICAgICAgICAgICAgPHRkPjxzcGFuIGNsYXNzPSJu
ZXQtYmFkZ2UgbmV0LWlkbGUiIGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPjwv
dGQ+CiAgICAgICAgICAgIDx0ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LW1ldGEtY29s
Ij4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6NXB4O2ZsZXgt
d3JhcDp3cmFwIj4ke3ByaW9yaXR5QmFkZ2VIdG1sKHUpfSR7bW9kZUJhZGdlSHRtbCh1KX0ke3Nw
ZWVkQmFkZ2VIdG1sKHUpfSR7aXBCYWRnZUh0bWwodSl9JHtleHBpcnlCYWRnZUh0bWwodSl9PC9k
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
ICAgICBzdGF0ZS51c2VycyA9IGRhdGEudXNlcnMgfHwgW107CiAgICAgICAgc3RhdGUuYXZhaWxh
YmxlSXBzID0gQXJyYXkuaXNBcnJheShkYXRhLmF2YWlsYWJsZV9pcHMpID8gZGF0YS5hdmFpbGFi
bGVfaXBzIDogW107CiAgICAgICAgc3RhdGUudGNTdXBwb3J0ZWQgPSBCb29sZWFuKGRhdGEudGNf
c3VwcG9ydGVkKTsKICAgICAgICBzdGF0ZS50b2RheUNuID0gZGF0YS50b2RheV9jbiB8fCAnJzsK
CiAgICAgICAgY29uc3QgdG90YWxzID0gZGF0YS50b3RhbHMgfHwge307CiAgICAgICAgY29uc3Qg
ZW5hYmxlZENvdW50ID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gdS5lbmFibGVkKS5sZW5ndGg7
CgogICAgICAgICQoJyNhZG1pbi1uYW1lJykudGV4dENvbnRlbnQgPSBg566h55CG5ZGYICR7ZGF0
YS5hZG1pbiB8fCAnYWRtaW4nfWA7CiAgICAgICAgJCgnI3VwZGF0ZWQnKS50ZXh0Q29udGVudCA9
IGRhdGEucmVmcmVzaGVkX2F0CiAgICAgICAgICA/IGDmm7TmlrDkuo4gJHtuZXcgRGF0ZShkYXRh
LnJlZnJlc2hlZF9hdCkudG9Mb2NhbGVUaW1lU3RyaW5nKCl9YAogICAgICAgICAgOiAn5bey6L+e
5o6lJzsKCiAgICAgICAgLyogVG9wLWxlZnQ6IGxpdmUgc3BlZWQgKyB3YXZlZm9ybSAqLwogICAg
ICAgIGNvbnN0IHNwZWVkQnBzID0gTnVtYmVyKHRvdGFscy5zcGVlZF9icHMgfHwgMCk7CiAgICAg
ICAgJCgnI2xpdmUtc3BlZWQnKS50ZXh0Q29udGVudCA9IGZvcm1hdFNwZWVkKHRvdGFscy5zcGVl
ZF9icHMpOwogICAgICAgICQoJyNhY3RpdmUtdXNlcnMtYmFkZ2UnKS50ZXh0Q29udGVudCA9IGDl
kK/nlKggJHtlbmFibGVkQ291bnR9IC8gJHt0b3RhbHMudXNlcl9jb3VudCA/PyBzdGF0ZS51c2Vy
cy5sZW5ndGh9IOS6umA7CiAgICAgICAgc3RhdGUud2F2ZS5zaGlmdCgpOwogICAgICAgIHN0YXRl
LndhdmUucHVzaChOdW1iZXIuaXNGaW5pdGUoc3BlZWRCcHMpICYmIHNwZWVkQnBzID49IDAgPyBz
cGVlZEJwcyA6IDApOwogICAgICAgIGRyYXdXYXZlKCk7CgogICAgICAgIC8qIEJvdHRvbS1sZWZ0
OiBzZXJ2ZXIgbW9udGhseSBxdW90YSBkb251dCArIDQtcm93IEtWICovCiAgICAgICAgY29uc3Qg
c3J2VG90YWwgPSBOdW1iZXIoZGF0YS5zZXJ2ZXJfbW9udGhseV9xdW90YV9ieXRlcyB8fCAwKTsK
ICAgICAgICBjb25zdCBzcnZVc2VkID0gTnVtYmVyKHRvdGFscy51c2VkX2J5dGVzIHx8IDApOwog
ICAgICAgIGNvbnN0IHNydlJlbSA9IE51bWJlcihkYXRhLnNlcnZlcl9tb250aGx5X3JlbWFpbmlu
Z19ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZQY3QgPSBzcnZUb3RhbCA+IDAgPyBNYXRo
Lm1pbigxMDAsIChzcnZVc2VkIC8gc3J2VG90YWwpICogMTAwKSA6IDA7CiAgICAgICAgY29uc3Qg
cmVzZXREYXkgPSBNYXRoLm1heCgxLCBNYXRoLm1pbigzMSwgTnVtYmVyKGRhdGEuYmlsbGluZ19y
ZXNldF9kYXkgfHwgMSkpKTsKICAgICAgICBjb25zdCB0cmFmZmljTW9udGggPSBkYXRhLnRyYWZm
aWNfbW9udGggfHwgJ+KAlCc7CgogICAgICAgIGNvbnN0IHRvZGF5UGFydHMgPSBwYXJzZVltZFBh
cnRzKGdldFRvZGF5Q24oKSk7CiAgICAgICAgbGV0IGRheXNUb1Jlc2V0ID0gbnVsbDsKICAgICAg
ICBsZXQgbmV4dFJlc2V0U3RyID0gJyc7CiAgICAgICAgaWYgKHRvZGF5UGFydHMpIHsKICAgICAg
ICAgIGNvbnN0IFt0eSwgdG0sIHRkXSA9IHRvZGF5UGFydHM7CiAgICAgICAgICBjb25zdCBjdXJS
ZXNldCA9IE1hdGgubWluKHJlc2V0RGF5LCBkYXlzSW5Nb250aCh0eSwgdG0pKTsKICAgICAgICAg
IGxldCByeSA9IHR5LCBybSA9IHRtLCByZCA9IGN1clJlc2V0OwogICAgICAgICAgaWYgKHRkID49
IGN1clJlc2V0KSB7CiAgICAgICAgICAgIGlmICh0bSA9PT0gMTIpIHsgcnkgPSB0eSArIDE7IHJt
ID0gMTsgfSBlbHNlIHsgcm0gPSB0bSArIDE7IH0KICAgICAgICAgICAgcmQgPSBNYXRoLm1pbihy
ZXNldERheSwgZGF5c0luTW9udGgocnksIHJtKSk7CiAgICAgICAgICB9CiAgICAgICAgICBkYXlz
VG9SZXNldCA9IE1hdGgucm91bmQoKERhdGUuVVRDKHJ5LCBybSAtIDEsIHJkKSAtIERhdGUuVVRD
KHR5LCB0bSAtIDEsIHRkKSkgLyA4NjQwMDAwMCk7CiAgICAgICAgICBuZXh0UmVzZXRTdHIgPSBm
bXRZbWQocnksIHJtLCByZCk7CiAgICAgICAgfQoKICAgICAgICBjb25zdCByZXNldEJ0biA9ICQo
JyNnb3RvLXNldHRpbmdzLWJ0bicpOwogICAgICAgIHJlc2V0QnRuLnRleHRDb250ZW50ID0gZGF5
c1RvUmVzZXQgIT09IG51bGwgPyBg5Ymp5L2ZICR7ZGF5c1RvUmVzZXR9IOWkqemHjee9rmAgOiAn
6LSm5Y2V5LiO6K6+572uJzsKICAgICAgICByZXNldEJ0bi50aXRsZSA9IG5leHRSZXNldFN0cgog
ICAgICAgICAgPyBg5LiL5qyh6YeN572u77yaJHtuZXh0UmVzZXRTdHJ977yIVVRDKzjvvIzmr4/m
nIggJHtyZXNldERheX0g5pel77yJwrcg5b2T5YmN5ZGo5pyf77yaJHt0cmFmZmljTW9udGh9IMK3
IOeCueWHu+WJjeW+gOi0puWNleS4juiuvue9rmAKICAgICAgICAgIDogYOavj+aciCAke3Jlc2V0
RGF5fSDml6XvvIhVVEMrOO+8iemHjee9riDCtyDngrnlh7vliY3lvoDotKbljZXkuI7orr7nva5g
OwoKICAgICAgICBjb25zdCByaW5nQ2lyYyA9IDIgKiBNYXRoLlBJICogNDg7CiAgICAgICAgY29u
c3QgcmluZ0VsID0gJCgnI3NlcnZlci1xdW90YS1yaW5nJyk7CiAgICAgICAgcmluZ0VsLnNldEF0
dHJpYnV0ZSgnc3Ryb2tlLWRhc2hhcnJheScsIHJpbmdDaXJjLnRvRml4ZWQoMikpOwogICAgICAg
IGlmIChzcnZQY3QgPD0gMCkgewogICAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tl
LWRhc2hvZmZzZXQnLCByaW5nQ2lyYy50b0ZpeGVkKDIpKTsKICAgICAgICAgIHJpbmdFbC5zdHls
ZS5vcGFjaXR5ID0gJzAnOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICByaW5nRWwuc2V0QXR0
cmlidXRlKCdzdHJva2UtZGFzaG9mZnNldCcsIChyaW5nQ2lyYyAqICgxIC0gc3J2UGN0IC8gMTAw
KSkudG9GaXhlZCgyKSk7CiAgICAgICAgICByaW5nRWwuc3R5bGUub3BhY2l0eSA9ICcxJzsKICAg
ICAgICB9CiAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnY2xhc3MnLCBgZG9udXQtYXJjJHtz
cnZQY3QgPj0gMTAwID8gJyBkYW5nZXInIDogc3J2UGN0ID49IDgwID8gJyB3YXJuJyA6ICcnfWAp
OwoKICAgICAgICAkKCcjc2VydmVyLXF1b3RhLXBjdCcpLnRleHRDb250ZW50ID0gYCR7c3J2UGN0
LnRvRml4ZWQoMSl9JWA7CiAgICAgICAgJCgnI3NlcnZlci1xdW90YScpLnRleHRDb250ZW50ID0g
Zm9ybWF0Qnl0ZXMoc3J2VG90YWwpOwogICAgICAgICQoJyN0b3RhbC11c2VkJykudGV4dENvbnRl
bnQgPSBmb3JtYXRCeXRlcyhzcnZVc2VkKTsKICAgICAgICAkKCcjc2VydmVyLXVwZG93bicpLnRl
eHRDb250ZW50ID0gYCR7Zm9ybWF0Qnl0ZXModG90YWxzLnVwbG9hZF9ieXRlcyl9IC8gJHtmb3Jt
YXRCeXRlcyh0b3RhbHMuZG93bmxvYWRfYnl0ZXMpfWA7CiAgICAgICAgY29uc3QgcmVtRWwgPSAk
KCcjc2VydmVyLXJlbWFpbmluZycpOwogICAgICAgIHJlbUVsLnRleHRDb250ZW50ID0gZm9ybWF0
Qnl0ZXMoc3J2UmVtKTsKICAgICAgICByZW1FbC5jbGFzc05hbWUgPSBzcnZSZW0gPD0gMCA/ICdk
YW5nZXInIDogJ2dvb2QnOwoKICAgICAgICAvKiBTZXR0aW5ncyAmIFFvUyB0YWIgaHlkcmF0aW9u
IChvbmx5IHdoZW4gbm90IGRpcnR5KSAqLwogICAgICAgICQoJyNzZXR0aW5ncy1jeWNsZS1ub3Rl
JykudGV4dENvbnRlbnQgPSBg5b2T5YmN5ZGo5pyf77yaJHt0cmFmZmljTW9udGh977yIVVRDKzjv
vIlgOwogICAgICAgIGlmICghc3RhdGUuc2V0dGluZ3NEaXJ0eSkgewogICAgICAgICAgJCgnI3Nl
dC1xdW90YS10YicpLnZhbHVlID0gZGF0YS5zZXJ2ZXJfbW9udGhseV9xdW90YV90YiA/PyA0Owog
ICAgICAgICAgJCgnI3NldC1yZXNldC1kYXknKS52YWx1ZSA9IHJlc2V0RGF5OwogICAgICAgICAg
c3RhdGUuYXV0b0Rpc2FibGUgPSBCb29sZWFuKGRhdGEuYXV0b19kaXNhYmxlX292ZXJfcXVvdGEp
OwogICAgICAgICAgc3luY0F1dG9EaXNhYmxlU3dpdGNoKCk7CiAgICAgICAgICBzdGF0ZS5zZXR0
aW5nc0h5ZHJhdGVkID0gdHJ1ZTsKICAgICAgICB9CiAgICAgICAgaWYgKCFzdGF0ZS5xb3NEaXJ0
eSkgewogICAgICAgICAgaWYgKGRhdGEucW9zX2VuYWJsZWQgIT09IHVuZGVmaW5lZCkgc3RhdGUu
cW9zRW5hYmxlZCA9IEJvb2xlYW4oZGF0YS5xb3NfZW5hYmxlZCk7CiAgICAgICAgICBpZiAoZGF0
YS5xb3NfdG90YWxfbWJwcyAhPT0gdW5kZWZpbmVkKSBzdGF0ZS5xb3NUb3RhbE1icHMgPSBOdW1i
ZXIoZGF0YS5xb3NfdG90YWxfbWJwcykgfHwgNTAwOwogICAgICAgICAgaWYgKGRhdGEucW9zX3By
b2ZpbGUgJiYgUU9TX1BST0ZJTEVTW2RhdGEucW9zX3Byb2ZpbGVdKSB7CiAgICAgICAgICAgIHN0
YXRlLnFvc1Byb2ZpbGUgPSBkYXRhLnFvc19wcm9maWxlOwogICAgICAgICAgfQogICAgICAgICAg
aWYgKGRhdGEucW9zX3dlaWdodHMgJiYgdHlwZW9mIGRhdGEucW9zX3dlaWdodHMgPT09ICdvYmpl
Y3QnKSB7CiAgICAgICAgICAgIHN0YXRlLnFvc1dlaWdodHMgPSB7CiAgICAgICAgICAgICAgYWRt
aW46IE51bWJlcihkYXRhLnFvc193ZWlnaHRzLmFkbWluIHx8IDQ1KSwKICAgICAgICAgICAgICB2
aXA6IE51bWJlcihkYXRhLnFvc193ZWlnaHRzLnZpcCB8fCAzNSksCiAgICAgICAgICAgICAgc3Rh
bmRhcmQ6IE51bWJlcihkYXRhLnFvc193ZWlnaHRzLnN0YW5kYXJkIHx8IDIwKQogICAgICAgICAg
ICB9OwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgY29uc3QgcCA9IFFPU19QUk9GSUxF
U1tzdGF0ZS5xb3NQcm9maWxlXSB8fCBRT1NfUFJPRklMRVMuYmFsYW5jZWQ7CiAgICAgICAgICAg
IHN0YXRlLnFvc1dlaWdodHMgPSB7IGFkbWluOiBwLmFkbWluLCB2aXA6IHAudmlwLCBzdGFuZGFy
ZDogcC5zdGFuZGFyZCB9OwogICAgICAgICAgfQogICAgICAgICAgJCgnI3NldC1xb3MtbWJwcycp
LnZhbHVlID0gc3RhdGUucW9zVG90YWxNYnBzOwogICAgICAgICAgc3luY1Fvc1N3aXRjaCgpOwog
ICAgICAgICAgc3luY1Fvc1Byb2ZpbGVCdXR0b25zKCk7CiAgICAgICAgfQogICAgICAgIHN5bmNR
b3NWaXN1YWxzKCk7CgogICAgICAgIGNvbnN0IG5mID0gKGRhdGEubmlnaHRfZnJlZSAmJiB0eXBl
b2YgZGF0YS5uaWdodF9mcmVlID09PSAnb2JqZWN0JykgPyBkYXRhLm5pZ2h0X2ZyZWUgOiBudWxs
OwogICAgICAgIGlmIChuZikgewogICAgICAgICAgc3RhdGUubmlnaHRGcmVlQWN0aXZlTm93ID0g
Qm9vbGVhbihuZi5hY3RpdmVfbm93KTsKICAgICAgICAgIHN0YXRlLm5pZ2h0RnJlZUVmZmVjdGl2
ZVN0YXJ0ID0gbmYuZWZmZWN0aXZlX3N0YXJ0IHx8ICcwMDowMSc7CiAgICAgICAgICBzdGF0ZS5u
aWdodEZyZWVFZmZlY3RpdmVFbmQgPSBuZi5lZmZlY3RpdmVfZW5kIHx8ICcwNDo1Nyc7CiAgICAg
ICAgICBpZiAoIXN0YXRlLm5pZ2h0RnJlZURpcnR5KSB7CiAgICAgICAgICAgIHN0YXRlLm5pZ2h0
RnJlZUVuYWJsZWQgPSBCb29sZWFuKG5mLmVuYWJsZWQpOwogICAgICAgICAgICBzdGF0ZS5uaWdo
dEZyZWVTdGFydCA9IG5mLnN0YXJ0X3RpbWUgfHwgJzAwOjAwJzsKICAgICAgICAgICAgc3RhdGUu
bmlnaHRGcmVlRW5kID0gbmYuZW5kX3RpbWUgfHwgJzA1OjAwJzsKICAgICAgICAgICAgJCgnI3Nl
dC1uaWdodC1zdGFydCcpLnZhbHVlID0gc3RhdGUubmlnaHRGcmVlU3RhcnQ7CiAgICAgICAgICAg
ICQoJyNzZXQtbmlnaHQtZW5kJykudmFsdWUgPSBzdGF0ZS5uaWdodEZyZWVFbmQ7CiAgICAgICAg
ICAgIHN5bmNOaWdodEZyZWVTd2l0Y2goKTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAg
c3luY05pZ2h0RnJlZVZpc3VhbHMoKTsKCiAgICAgICAgLyogVXNlcnMgc2VjdGlvbiAqLwogICAg
ICAgIHN5bmNIaXN0b3J5VXNlck9wdGlvbnMoKTsKICAgICAgICBjb25zdCBzaWcgPSBgJHtzdGF0
ZS50b2RheUNufTo6JHtzdGF0ZS5wcmlvcml0eUZpbHRlcn06OmAgKyBzdGF0ZS51c2Vycy5tYXAo
dSA9PiBbCiAgICAgICAgICB1LnVzZXJuYW1lLCB1LmlzX2FkbWluID8gMSA6IDAsIHUuZW5hYmxl
ZCA/IDEgOiAwLCB1LmRpc2FibGVkX3JlYXNvbiB8fCAnJywKICAgICAgICAgIHUubm90ZSB8fCAn
JywgdS5leHBpcmVzX2F0IHx8ICcnLCB1LnN1Yl9tb2RlIHx8ICdjYW1wdXMnLCB1LnByaW9yaXR5
IHx8ICdzdGFuZGFyZCcsCiAgICAgICAgICAodS5hc3NpZ25lZF9pcHMgfHwgW10pLmpvaW4oJywn
KSwgdS5kb3duX21icHMgfHwgMCwgdS51cF9tYnBzIHx8IDAsCiAgICAgICAgICB1Lmh5c3Rlcmlh
Ml9wb3J0LCB1LnR1aWNfcG9ydCB8fCAnJywgdS51c2VzX3NlcnZlcl9xdW90YSA/IDEgOiAwCiAg
ICAgICAgXS5qb2luKCc6JykpLmpvaW4oJ3wnKTsKCiAgICAgICAgaWYgKHNpZyAhPT0gc3RhdGUu
c2lnbmF0dXJlKSB7CiAgICAgICAgICBzdGF0ZS5zaWduYXR1cmUgPSBzaWc7CiAgICAgICAgICBy
ZW5kZXJVc2VycygpOwogICAgICAgIH0KCiAgICAgICAgc3RhdGUudXNlcnMuZm9yRWFjaCh1ID0+
IHsKICAgICAgICAgIGNvbnN0IGVzY05hbWUgPSBDU1MuZXNjYXBlKHUudXNlcm5hbWUpOwogICAg
ICAgICAgaWYgKHUuaXNfYWRtaW4pIHsKICAgICAgICAgICAgY29uc3QgYWRtaW5DYXJkID0gYWRt
aW5ab25lLnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLWFkbWluLXVzZXI9IiR7ZXNjTmFtZX0iXWApOwog
ICAgICAgICAgICBpZiAoYWRtaW5DYXJkKSBmaWxsVXNlck5vZGUoYWRtaW5DYXJkLCB1KTsKICAg
ICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGNvbnN0IGNhcmQgPSBjYXJkc0JveC5xdWVyeVNl
bGVjdG9yKGBbZGF0YS1jYXJkLXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAo
Y2FyZCkgZmlsbFVzZXJOb2RlKGNhcmQsIHUpOwogICAgICAgICAgICBjb25zdCByb3cgPSB0YWJs
ZUJvZHkucXVlcnlTZWxlY3RvcihgW2RhdGEtcm93LXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAg
ICAgICAgICBpZiAocm93KSBmaWxsVXNlck5vZGUocm93LCB1KTsKICAgICAgICAgIH0KICAgICAg
ICB9KTsKCiAgICAgICAgY29uc3QgZHJTaWcgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiBgJHt1LnVz
ZXJuYW1lfTokeyh1LmRpcmVjdF9ydWxlX2dyb3VwcyB8fCBbXSkuam9pbignLCcpfWApLmpvaW4o
J3wnKTsKICAgICAgICBpZiAoZHJTaWcgIT09IHN0YXRlLnVzZXJzRGlyZWN0U2lnKSB7CiAgICAg
ICAgICBzdGF0ZS51c2Vyc0RpcmVjdFNpZyA9IGRyU2lnOwogICAgICAgICAgaWYgKHN0YXRlLmFj
dGl2ZVRhYiA9PT0gJ3J1bGVzJyAmJiBzdGF0ZS5kckxvYWRlZCkgcmVuZGVyRGlyZWN0UnVsZXMo
KTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWQoc2hvd0Vycm9y
ID0gdHJ1ZSkgewogICAgICAgIGlmIChzdGF0ZS5sb2FkaW5nKSByZXR1cm47CiAgICAgICAgc3Rh
dGUubG9hZGluZyA9IHRydWU7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBh
d2FpdCByZXF1ZXN0KCcvdXNlcnMnKTsKICAgICAgICAgIHNldEVycm9yKCcnKTsKICAgICAgICAg
IHJlbmRlcihkYXRhKTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIGlmIChzaG93
RXJyb3IpIHNldEVycm9yKGVyci5tZXNzYWdlKTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAg
ICAgc3RhdGUubG9hZGluZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgY29uc3Qg
c2xlZXAgPSBtcyA9PiBuZXcgUHJvbWlzZShyZXNvbHZlID0+IHNldFRpbWVvdXQocmVzb2x2ZSwg
bXMpKTsKCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHNtb290aENsb3NlRGlhbG9nKGRsZykgewogICAg
ICAgIGlmICghZGxnIHx8ICFkbGcub3BlbikgcmV0dXJuOwogICAgICAgIGRsZy5jbGFzc0xpc3Qu
YWRkKCdkbGctY2xvc2luZycpOwogICAgICAgIGF3YWl0IHNsZWVwKDE5MCk7CiAgICAgICAgZGxn
LmNsYXNzTGlzdC5yZW1vdmUoJ2RsZy1jbG9zaW5nJyk7CiAgICAgICAgaWYgKGRsZy5vcGVuKSBk
bGcuY2xvc2UoKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc2hvd0FzeW5jT3ZlcmxheShjb250
YWluZXIpIHsKICAgICAgICBpZiAoIWNvbnRhaW5lcikgcmV0dXJuIG51bGw7CiAgICAgICAgY29u
c3Qgb2xkID0gY29udGFpbmVyLnF1ZXJ5U2VsZWN0b3IoJzpzY29wZSA+IC5hc3luYy1vdmVybGF5
Jyk7CiAgICAgICAgaWYgKG9sZCkgb2xkLnJlbW92ZSgpOwogICAgICAgIGNvbnN0IGVsID0gZG9j
dW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7CiAgICAgICAgZWwuY2xhc3NOYW1lID0gJ2FzeW5j
LW92ZXJsYXknOwogICAgICAgIGVsLnNldEF0dHJpYnV0ZSgnYXJpYS1saXZlJywgJ3BvbGl0ZScp
OwogICAgICAgIGVsLnNldEF0dHJpYnV0ZSgnYXJpYS1idXN5JywgJ3RydWUnKTsKICAgICAgICBl
bC5pbm5lckhUTUwgPSAnPGRpdiBjbGFzcz0iYXN5bmMtc3Bpbm5lciIgYXJpYS1sYWJlbD0i5aSE
55CG5LitIj48L2Rpdj4nOwogICAgICAgIGlmIChjb250YWluZXIuc2Nyb2xsSGVpZ2h0ID4gY29u
dGFpbmVyLmNsaWVudEhlaWdodCkgewogICAgICAgICAgZWwuc3R5bGUudG9wID0gYCR7Y29udGFp
bmVyLnNjcm9sbFRvcH1weGA7CiAgICAgICAgICBlbC5zdHlsZS5oZWlnaHQgPSBgJHtjb250YWlu
ZXIuY2xpZW50SGVpZ2h0fXB4YDsKICAgICAgICAgIGVsLnN0eWxlLmJvdHRvbSA9ICdhdXRvJzsK
ICAgICAgICAgIGNvbnRhaW5lci5kYXRhc2V0LnByZXZPdmVyZmxvd1kgPSBjb250YWluZXIuc3R5
bGUub3ZlcmZsb3dZIHx8ICcnOwogICAgICAgICAgY29udGFpbmVyLnN0eWxlLm92ZXJmbG93WSA9
ICdoaWRkZW4nOwogICAgICAgIH0KICAgICAgICBjb250YWluZXIuYXBwZW5kQ2hpbGQoZWwpOwog
ICAgICAgIHJlcXVlc3RBbmltYXRpb25GcmFtZSgoKSA9PiBlbC5jbGFzc0xpc3QuYWRkKCdzaG93
JykpOwogICAgICAgIHJldHVybiBlbDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gbWFya092ZXJs
YXlTdWNjZXNzKG92ZXJsYXlFbCkgewogICAgICAgIGlmICghb3ZlcmxheUVsKSByZXR1cm47CiAg
ICAgICAgb3ZlcmxheUVsLnNldEF0dHJpYnV0ZSgnYXJpYS1idXN5JywgJ2ZhbHNlJyk7CiAgICAg
ICAgb3ZlcmxheUVsLmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJhc3luYy1jaGVjayIgYXJpYS1s
YWJlbD0i5bey5a6M5oiQIj48c3ZnIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ry
b2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMi44IiBzdHJva2UtbGluZWNhcD0icm91
bmQiIHN0cm9rZS1saW5lam9pbj0icm91bmQiPjxwYXRoIGQ9Ik01IDEzbDQgNEwxOSA3Ii8+PC9z
dmc+PC9kaXY+JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVtb3ZlQXN5bmNPdmVybGF5KG92
ZXJsYXlFbCwgY29udGFpbmVyLCBzaGFrZSA9IGZhbHNlKSB7CiAgICAgICAgaWYgKG92ZXJsYXlF
bCkgb3ZlcmxheUVsLnJlbW92ZSgpOwogICAgICAgIGlmIChjb250YWluZXIgJiYgJ3ByZXZPdmVy
Zmxvd1knIGluIGNvbnRhaW5lci5kYXRhc2V0KSB7CiAgICAgICAgICBjb250YWluZXIuc3R5bGUu
b3ZlcmZsb3dZID0gY29udGFpbmVyLmRhdGFzZXQucHJldk92ZXJmbG93WTsKICAgICAgICAgIGRl
bGV0ZSBjb250YWluZXIuZGF0YXNldC5wcmV2T3ZlcmZsb3dZOwogICAgICAgIH0KICAgICAgICBp
ZiAoc2hha2UgJiYgY29udGFpbmVyKSB7CiAgICAgICAgICBjb250YWluZXIuY2xhc3NMaXN0LnJl
bW92ZSgnZGxnLXNoYWtlJyk7CiAgICAgICAgICB2b2lkIGNvbnRhaW5lci5vZmZzZXRXaWR0aDsK
ICAgICAgICAgIGNvbnRhaW5lci5jbGFzc0xpc3QuYWRkKCdkbGctc2hha2UnKTsKICAgICAgICAg
IHNldFRpbWVvdXQoKCkgPT4gY29udGFpbmVyLmNsYXNzTGlzdC5yZW1vdmUoJ2RsZy1zaGFrZScp
LCAzNTApOwogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gbXV0YXRlKHBh
dGgsIG1ldGhvZCwgYm9keSwgc3VjY2Vzc01zZywgb3B0cyA9IHt9KSB7CiAgICAgICAgaWYgKHN0
YXRlLmJ1c3kpIHJldHVybiBudWxsOwogICAgICAgIHN0YXRlLmJ1c3kgPSB0cnVlOwogICAgICAg
IGNvbnN0IGJ0biA9IG9wdHMuYnRuIHx8IG51bGw7CiAgICAgICAgY29uc3QgcHJldlRleHQgPSBi
dG4gPyBidG4udGV4dENvbnRlbnQgOiAnJzsKICAgICAgICBpZiAoYnRuKSB7CiAgICAgICAgICBi
dG4uZGlzYWJsZWQgPSB0cnVlOwogICAgICAgICAgaWYgKG9wdHMubG9hZGluZ1RleHQpIGJ0bi50
ZXh0Q29udGVudCA9IG9wdHMubG9hZGluZ1RleHQ7CiAgICAgICAgfQogICAgICAgIGNvbnN0IG92
ZXJsYXkgPSBvcHRzLm92ZXJsYXlDb250YWluZXIKICAgICAgICAgID8gc2hvd0FzeW5jT3Zlcmxh
eShvcHRzLm92ZXJsYXlDb250YWluZXIsIG9wdHMubG9hZGluZ1RpdGxlIHx8IG9wdHMubG9hZGlu
Z1RleHQgfHwgJ+WkhOeQhuS4reKApicsIG9wdHMubG9hZGluZ1N1YiB8fCAnJykKICAgICAgICAg
IDogbnVsbDsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgcmVxdWVz
dChwYXRoLCB7CiAgICAgICAgICAgIG1ldGhvZCwKICAgICAgICAgICAgYm9keTogYm9keSA9PT0g
dW5kZWZpbmVkID8gdW5kZWZpbmVkIDogSlNPTi5zdHJpbmdpZnkoYm9keSkKICAgICAgICAgIH0p
OwogICAgICAgICAgY29uc3QgcmVzdWx0ID0gcmVzIHx8IHsgb2s6IHRydWUgfTsKICAgICAgICAg
IGlmIChvdmVybGF5KSB7CiAgICAgICAgICAgIG1hcmtPdmVybGF5U3VjY2VzcyhvdmVybGF5LCBv
cHRzLnN1Y2Nlc3NUaXRsZSB8fCAn5pON5L2c5a6M5oiQJywgb3B0cy5zdWNjZXNzU3ViIHx8ICcn
KTsKICAgICAgICAgICAgYXdhaXQgc2xlZXAoNDUwKTsKICAgICAgICAgIH0KICAgICAgICAgIGlm
ICh0eXBlb2Ygb3B0cy5vblN1Y2Nlc3MgPT09ICdmdW5jdGlvbicpIHsKICAgICAgICAgICAgYXdh
aXQgb3B0cy5vblN1Y2Nlc3MocmVzdWx0KTsKICAgICAgICAgIH0KICAgICAgICAgIHJlbW92ZUFz
eW5jT3ZlcmxheShvdmVybGF5LCBvcHRzLm92ZXJsYXlDb250YWluZXIsIGZhbHNlKTsKICAgICAg
ICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAgICAgIGF3YWl0IGxv
YWQodHJ1ZSk7CiAgICAgICAgICByZXR1cm4gcmVzdWx0OwogICAgICAgIH0gY2F0Y2ggKGVycikg
ewogICAgICAgICAgcmVtb3ZlQXN5bmNPdmVybGF5KG92ZXJsYXksIG9wdHMub3ZlcmxheUNvbnRh
aW5lciwgdHJ1ZSk7CiAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAg
ICByZXR1cm4gbnVsbDsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuYnVzeSA9
IGZhbHNlOwogICAgICAgICAgaWYgKGJ0bikgewogICAgICAgICAgICBidG4uZGlzYWJsZWQgPSBm
YWxzZTsKICAgICAgICAgICAgYnRuLnRleHRDb250ZW50ID0gcHJldlRleHQ7CiAgICAgICAgICB9
CiAgICAgICAgfQogICAgICB9CgogICAgICAvKiBWaWV3IE1vZGUgJiBQcmlvcml0eSBGaWx0ZXIg
Ki8KICAgICAgZnVuY3Rpb24gc2V0Vmlld01vZGUobW9kZSkgewogICAgICAgIHN0YXRlLnZpZXdN
b2RlID0gbW9kZTsKICAgICAgICBjYXJkc0JveC5zdHlsZS5kaXNwbGF5ID0gbW9kZSA9PT0gJ2Nh
cmQnID8gJ2dyaWQnIDogJ25vbmUnOwogICAgICAgIHRhYmxlQm94LnN0eWxlLmRpc3BsYXkgPSBt
b2RlID09PSAndGFibGUnID8gJ2Jsb2NrJyA6ICdub25lJzsKICAgICAgICAkKCcjbW9kZS1jYXJk
JykuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgbW9kZSA9PT0gJ2NhcmQnKTsKICAgICAgICAk
KCcjbW9kZS10YWJsZScpLmNsYXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIG1vZGUgPT09ICd0YWJs
ZScpOwogICAgICB9CiAgICAgICQoJyNtb2RlLWNhcmQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGlj
aycsICgpID0+IHNldFZpZXdNb2RlKCdjYXJkJykpOwogICAgICAkKCcjbW9kZS10YWJsZScpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc2V0Vmlld01vZGUoJ3RhYmxlJykpOwoKICAg
ICAgJCgnI3ByaW8tZmlsdGVyJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAg
ICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b25bZGF0YS1wcmlvXScpOwog
ICAgICAgIGlmICghYnRuKSByZXR1cm47CiAgICAgICAgc3RhdGUucHJpb3JpdHlGaWx0ZXIgPSBi
dG4uZGF0YXNldC5wcmlvIHx8ICdhbGwnOwogICAgICAgICQkKCcjcHJpby1maWx0ZXIgYnV0dG9u
JykuZm9yRWFjaChiID0+IGIuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYiA9PT0gYnRuKSk7
CiAgICAgICAgc3RhdGUuc2lnbmF0dXJlID0gJyc7CiAgICAgICAgcmVuZGVyVXNlcnMoKTsKICAg
ICAgICBzdGF0ZS51c2Vycy5mb3JFYWNoKHUgPT4gewogICAgICAgICAgY29uc3QgZXNjTmFtZSA9
IENTUy5lc2NhcGUodS51c2VybmFtZSk7CiAgICAgICAgICBpZiAodS5pc19hZG1pbikgewogICAg
ICAgICAgICBjb25zdCBhZG1pbkNhcmQgPSBhZG1pblpvbmUucXVlcnlTZWxlY3RvcihgW2RhdGEt
YWRtaW4tdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChhZG1pbkNhcmQpIGZp
bGxVc2VyTm9kZShhZG1pbkNhcmQsIHUpOwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAg
Y29uc3QgY2FyZCA9IGNhcmRzQm94LnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLWNhcmQtdXNlcj0iJHtl
c2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChjYXJkKSBmaWxsVXNlck5vZGUoY2FyZCwgdSk7
CiAgICAgICAgICAgIGNvbnN0IHJvdyA9IHRhYmxlQm9keS5xdWVyeVNlbGVjdG9yKGBbZGF0YS1y
b3ctdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChyb3cpIGZpbGxVc2VyTm9k
ZShyb3csIHUpOwogICAgICAgICAgfQogICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgIC8qIE1h
bmFnZSBEcmF3ZXIgKi8KICAgICAgZnVuY3Rpb24gb3BlbkRyYXdlcih1c2VyKSB7CiAgICAgICAg
Y29uc3QgaXNBZG1pbiA9IEJvb2xlYW4odXNlci5pc19hZG1pbik7CiAgICAgICAgY29uc3QgZGlz
cGxheU5vdGUgPSB1c2VyLm5vdGUgfHwgKGlzQWRtaW4gPyAn566h55CG5ZGYJyA6ICcnKTsKICAg
ICAgICBzdGF0ZS5kcmF3ZXJVc2VyID0gdXNlci51c2VybmFtZTsKICAgICAgICAkKCcjZC1uYW1l
JykudGV4dENvbnRlbnQgPSBkaXNwbGF5Tm90ZSA/IGRpc3BsYXlOb3RlIDogdXNlci51c2VybmFt
ZTsKICAgICAgICAkKCcjZC1yb2xlJykudGV4dENvbnRlbnQgPSBkaXNwbGF5Tm90ZQogICAgICAg
ICAgPyBgJHt1c2VyLnVzZXJuYW1lfSDCtyAke2lzQWRtaW4gPyAn566h55CG5ZGYJyA6ICfmma7p
gJrnlKjmiLcnfSDCtyAke3BvcnRzVGV4dCh1c2VyKX1gCiAgICAgICAgICA6IGAke2lzQWRtaW4g
PyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke3BvcnRzVGV4dCh1c2VyKX1gOwog
ICAgICAgICQoJyNkLW5vdGUnKS52YWx1ZSA9IGRpc3BsYXlOb3RlOwogICAgICAgICQoJyNkLW1v
ZGUnKS52YWx1ZSA9IHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ25vcm1hbCcgOiAnY2Ft
cHVzJzsKCiAgICAgICAgJCgnI2QtYWRtaW4tbm90aWNlJykuc3R5bGUuZGlzcGxheSA9IGlzQWRt
aW4gPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgICQoJyNkLXF1b3RhLWZpZWxkJykuc3R5bGUu
ZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2QtcHJpb3Jp
dHktZmllbGQnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAg
ICAgICAkKCcjZC1leHAtZmllbGQnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6
ICdmbGV4JzsKICAgICAgICAkKCcjZC1zcGVlZC1maWVsZCcpLnN0eWxlLmRpc3BsYXkgPSBpc0Fk
bWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAgICAgICQoJyNkLWlwLWZpZWxkJykuc3R5bGUuZGlz
cGxheSA9IGlzQWRtaW4gPyAnbm9uZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2QtZGFuZ2VyLXpv
bmUnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdncmlkJzsKICAgICAgICAk
KCcjZC1xdW90YScpLnJlcXVpcmVkID0gIWlzQWRtaW47CgogICAgICAgIGlmICghaXNBZG1pbikg
ewogICAgICAgICAgJCgnI2QtcXVvdGEnKS52YWx1ZSA9IHVzZXIucXVvdGFfZ2IgPz8gMDsKICAg
ICAgICAgICQoJyNkLXByaW9yaXR5JykudmFsdWUgPSB1c2VyLnByaW9yaXR5ID09PSAndmlwJyA/
ICd2aXAnIDogJ3N0YW5kYXJkJzsKICAgICAgICAgICQoJyNkLWV4cCcpLnZhbHVlID0gdXNlci5l
eHBpcmVzX2F0IHx8ICcnOwogICAgICAgICAgJCgnI2QtZG93bi1tYnBzJykudmFsdWUgPSBOdW1i
ZXIodXNlci5kb3duX21icHMgfHwgMCk7CiAgICAgICAgICAkKCcjZC11cC1tYnBzJykudmFsdWUg
PSBOdW1iZXIodXNlci51cF9tYnBzIHx8IDApOwogICAgICAgICAgJCgnI2Qtc3BlZWQtaGVscCcp
LnRleHRDb250ZW50ID0gc3RhdGUudGNTdXBwb3J0ZWQKICAgICAgICAgICAgPyAnSHlzdGVyaWEy
IOS4iuS4i+ihjOWOn+eUn+ehrOmZkOmAn++8m1RVSUMg5LiL6L295pa55ZCR5bey5ZCv55SoIExp
bnV4IHRjIOe9keWNoemZkOmAn+OAgicKICAgICAgICAgICAgOiAnSHlzdGVyaWEyIOS4iuS4i+ih
jOWOn+eUn+ehrOmZkOmAn++8m+W9k+WJjeeOr+Wig+acquajgOa1i+WIsCBMaW51eCB0Y++8jFRV
SUMg5pqC5LiN6ZmQ6YCf44CCJzsKICAgICAgICAgIHJlbmRlcklwUGlja2VyKCQoJyNkLWlwLWxp
c3QnKSwgdXNlci5hc3NpZ25lZF9pcHMgfHwgW10pOwogICAgICAgICAgJCgnI2QtdG9nZ2xlLWJ0
bicpLnRleHRDb250ZW50ID0gdXNlci5lbmFibGVkID8gJ+WBnOeUqOivpeeUqOaItycgOiAn5ZCv
55So6K+l55So5oi3JzsKICAgICAgICB9CgogICAgICAgIGRyYXdlck1hc2suY2xhc3NMaXN0LmFk
ZCgnb3BlbicpOwogICAgICAgIGRyYXdlci5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAg
ZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1oaWRkZW4nLCAnZmFsc2UnKTsKICAgICAgfQoKICAg
ICAgZnVuY3Rpb24gY2xvc2VEcmF3ZXIoKSB7CiAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAg
ICAgICAgc3RhdGUuZHJhd2VyVXNlciA9IG51bGw7CiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xp
c3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLmNsYXNzTGlzdC5yZW1vdmUoJ29wZW4n
KTsKICAgICAgICBkcmF3ZXIuc2V0QXR0cmlidXRlKCdhcmlhLWhpZGRlbicsICd0cnVlJyk7CiAg
ICAgIH0KCiAgICAgIC8qIEN1c3RvbSAzLVN0ZXAgQ2FsZW5kYXIgUGlja2VyIChZZWFyIDIwMjUt
OTk5OSAtPiBNb250aCAtPiBEYXkpICovCiAgICAgIGNvbnN0IERQX01JTl9ZRUFSID0gMjAyNTsK
ICAgICAgY29uc3QgRFBfTUFYX1lFQVIgPSA5OTk5OwogICAgICBjb25zdCBkcE1hc2sgPSBkb2N1
bWVudC5jcmVhdGVFbGVtZW50KCdkaXYnKTsKICAgICAgZHBNYXNrLmNsYXNzTmFtZSA9ICdkcC1t
YXNrJzsKICAgICAgY29uc3QgZHBFbCA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwog
ICAgICBkcEVsLmNsYXNzTmFtZSA9ICdkcC1wb3BvdmVyJzsKICAgICAgZHBFbC5zZXRBdHRyaWJ1
dGUoJ3JvbGUnLCAnZGlhbG9nJyk7CiAgICAgIGRwRWwuc2V0QXR0cmlidXRlKCdhcmlhLWxhYmVs
JywgJ+mAieaLqeWIsOacn+aXpeacnycpOwogICAgICBjb25zdCBkcCA9IHsgb3BlbjogZmFsc2Us
IHRhcmdldDogbnVsbCwgbW9kZTogJ2RheScsIHZpZXdZZWFyOiAyMDI1LCB2aWV3TW9udGg6IDEs
IHllYXJQYWdlU3RhcnQ6IDIwMjUgfTsKCiAgICAgIGZ1bmN0aW9uIHBhcnNlWW1kUGFydHMoc3Ry
KSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0
ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gW051
bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pLCBOdW1iZXIobVszXSldOwogICAgICB9CiAgICAgIGZ1
bmN0aW9uIGZtdFltZCh5LCBtLCBkKSB7CiAgICAgICAgcmV0dXJuIGAke1N0cmluZyh5KS5wYWRT
dGFydCg0LCAnMCcpfS0ke1N0cmluZyhtKS5wYWRTdGFydCgyLCAnMCcpfS0ke1N0cmluZyhkKS5w
YWRTdGFydCgyLCAnMCcpfWA7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gZGF5c0luTW9udGgoeSwg
bSkgewogICAgICAgIHJldHVybiBuZXcgRGF0ZShEYXRlLlVUQyh5LCBtLCAwKSkuZ2V0VVRDRGF0
ZSgpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZERheXNDbGFtcGVkKHltZCwgZGVsdGFEYXlz
KSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBwYXJzZVltZFBhcnRzKHltZCk7CiAgICAgICAgaWYg
KCFwYXJ0cykgcmV0dXJuIHltZDsKICAgICAgICBjb25zdCBkdCA9IG5ldyBEYXRlKERhdGUuVVRD
KHBhcnRzWzBdLCBwYXJ0c1sxXSAtIDEsIHBhcnRzWzJdICsgZGVsdGFEYXlzKSk7CiAgICAgICAg
aWYgKGR0LmdldFVUQ0Z1bGxZZWFyKCkgPiBEUF9NQVhfWUVBUikgcmV0dXJuICc5OTk5LTEyLTMx
JzsKICAgICAgICByZXR1cm4gZm10WW1kKGR0LmdldFVUQ0Z1bGxZZWFyKCksIGR0LmdldFVUQ01v
bnRoKCkgKyAxLCBkdC5nZXRVVENEYXRlKCkpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZFll
YXJzQ2xhbXBlZCh5bWQsIGRlbHRhWWVhcnMpIHsKICAgICAgICBjb25zdCBwYXJ0cyA9IHBhcnNl
WW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBhcnRzKSByZXR1cm4geW1kOwogICAgICAgIGNv
bnN0IG55ID0gcGFydHNbMF0gKyBkZWx0YVllYXJzOwogICAgICAgIGlmIChueSA+IERQX01BWF9Z
RUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAgICAgIGNvbnN0IG5kID0gTWF0aC5taW4ocGFy
dHNbMl0sIGRheXNJbk1vbnRoKG55LCBwYXJ0c1sxXSkpOwogICAgICAgIHJldHVybiBmbXRZbWQo
bnksIHBhcnRzWzFdLCBuZCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24geWVhclBhZ2VTdGFydEZv
cih5ZWFyKSB7CiAgICAgICAgY29uc3QgY2xhbXBlZCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBN
YXRoLm1pbihEUF9NQVhfWUVBUiwgeWVhcikpOwogICAgICAgIGNvbnN0IHN0YXJ0ID0gRFBfTUlO
X1lFQVIgKyBNYXRoLmZsb29yKChjbGFtcGVkIC0gRFBfTUlOX1lFQVIpIC8gMTIpICogMTI7CiAg
ICAgICAgcmV0dXJuIE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIHN0YXJ0KTsKICAgICAgfQog
ICAgICBmdW5jdGlvbiBwb3NpdGlvbkRhdGVQaWNrZXIoKSB7CiAgICAgICAgaWYgKCFkcC5vcGVu
IHx8ICFkcC50YXJnZXQpIHJldHVybjsKICAgICAgICBjb25zdCByZWN0ID0gZHAudGFyZ2V0Lmdl
dEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAgICAgIGNvbnN0IHB3ID0gMjk2OwogICAgICAgIGNv
bnN0IHBoID0gZHBFbC5vZmZzZXRIZWlnaHQgfHwgMzIwOwogICAgICAgIGNvbnN0IGxlZnQgPSBN
YXRoLm1heCgxMiwgTWF0aC5taW4od2luZG93LmlubmVyV2lkdGggLSBwdyAtIDEyLCByZWN0Lmxl
ZnQpKTsKICAgICAgICBjb25zdCBzcGFjZUJlbG93ID0gd2luZG93LmlubmVySGVpZ2h0IC0gcmVj
dC5ib3R0b207CiAgICAgICAgY29uc3QgdG9wID0gc3BhY2VCZWxvdyA+PSBwaCArIDEwCiAgICAg
ICAgICA/IHJlY3QuYm90dG9tICsgNgogICAgICAgICAgOiBNYXRoLm1heCgxMiwgcmVjdC50b3Ag
LSBwaCAtIDYpOwogICAgICAgIGRwRWwuc3R5bGUubGVmdCA9IGAke01hdGgucm91bmQobGVmdCl9
cHhgOwogICAgICAgIGRwRWwuc3R5bGUudG9wID0gYCR7TWF0aC5yb3VuZCh0b3ApfXB4YDsKICAg
ICAgfQogICAgICBmdW5jdGlvbiByZW5kZXJEYXRlUGlja2VyKCkgewogICAgICAgIGNvbnN0IHRv
ZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAgICAgY29uc3QgdFBhcnRzID0gcGFyc2VZbWRQYXJ0
cyh0b2RheUNuKSB8fCBbMjAyNSwgMSwgMV07CiAgICAgICAgY29uc3QgW3RZLCB0TV0gPSB0UGFy
dHM7CiAgICAgICAgY29uc3QgbWluQWN0aXZlWWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCB0
WSk7CiAgICAgICAgY29uc3Qgc2VsVmFsID0gZHAudGFyZ2V0ID8gZHAudGFyZ2V0LnZhbHVlLnRy
aW0oKSA6ICcnOwogICAgICAgIGNvbnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhzZWxWYWwp
OwogICAgICAgIGxldCBoZWFkSHRtbCA9ICcnOwogICAgICAgIGxldCBib2R5SHRtbCA9ICcnOwoK
ICAgICAgICBpZiAoZHAubW9kZSA9PT0gJ3llYXInKSB7CiAgICAgICAgICBjb25zdCBzdGFydCA9
IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFy
UGFnZVN0YXJ0KSk7CiAgICAgICAgICBkcC55ZWFyUGFnZVN0YXJ0ID0gc3RhcnQ7CiAgICAgICAg
ICBjb25zdCBlbmQgPSBzdGFydCArIDExOwogICAgICAgICAgaGVhZEh0bWwgPSBgCiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieS0xMDAiIHRpdGxlPSLliY0g
MTAwIOW5tCIgJHtzdGFydCA8PSBEUF9NSU5fWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+wqs8L2J1
dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0
dG9uIiBkYXRhLWRwPSJ5LTEyIiB0aXRsZT0i5LiK5LiA6aG1IiAke3N0YXJ0IDw9IERQX01JTl9Z
RUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAg
ICAgICAgICAgIDxzcGFuIGNsYXNzPSJkcC1yYW5nZS1sYWJlbCI+JHtzdGFydH3igJMke2VuZH08
L3NwYW4+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+CiAgICAgICAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieSsx
MiIgdGl0bGU9IuS4i+S4gOmhtSIgJHtlbmQgPj0gRFBfTUFYX1lFQVIgPyAnZGlzYWJsZWQnIDog
Jyd9PuKAujwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRu
IiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InkrMTAwIiB0aXRsZT0i5ZCOIDEwMCDlubQiICR7ZW5k
ID49IERQX01BWF9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7CuzwvYnV0dG9uPgogICAgICAgICAg
ICA8L2Rpdj5gOwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0
IHkgPSBzdGFydDsgeSA8PSBlbmQ7IHkrKykgewogICAgICAgICAgICBjb25zdCBkaXNhYmxlZCA9
IHkgPCB0WTsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1sw
XSA9PT0geTsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHkgPT09IHRZOwogICAgICAgICAg
ICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJkcC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2Rh
eScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3RlZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0
YS1kcC15ZWFyPSIke3l9IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke3l9PC9idXR0
b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1n
cmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0gZWxzZSBpZiAoZHAu
bW9kZSA9PT0gJ21vbnRoJykgewogICAgICAgICAgY29uc3QgY2FuUHJldlllYXIgPSBkcC52aWV3
WWVhciA+IG1pbkFjdGl2ZVllYXI7CiAgICAgICAgICBjb25zdCBjYW5OZXh0WWVhciA9IGRwLnZp
ZXdZZWFyIDwgRFBfTUFYX1lFQVI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibXktcHJl
diIgdGl0bGU9IuS4iuS4gOW5tCIgJHtjYW5QcmV2WWVhciA/ICcnIDogJ2Rpc2FibGVkJ30+4oC5
PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0i
YnV0dG9uIiBkYXRhLWRwPSJ0by15ZWFyIiB0aXRsZT0i6YCJ5oup5bm05Lu9Ij4ke2RwLnZpZXdZ
ZWFyfeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIg
dHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1uZXh0IiB0aXRsZT0i5LiL5LiA5bm0IiAke2Nhbk5l
eHRZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLo8L2J1dHRvbj5gOwogICAgICAgICAgY29uc3Qg
Y2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IG0gPSAxOyBtIDw9IDEyOyBtKyspIHsKICAg
ICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52aWV3WWVh
ciA9PT0gdFkgJiYgbSA8IHRNKTsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAm
JiBzZWxQYXJ0c1swXSA9PT0gZHAudmlld1llYXIgJiYgc2VsUGFydHNbMV0gPT09IG07CiAgICAg
ICAgICAgIGNvbnN0IGlzVG9kYXkgPSBkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA9PT0gdE07CiAg
ICAgICAgICAgIGNlbGxzLnB1c2goYDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAn
IGlzLXRvZGF5JyA6ICcnfSR7aXNTZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0
dG9uIiBkYXRhLWRwLW1vbnRoPSIke219IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4k
e2195pyIPC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9IGA8ZGl2
IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0g
ZWxzZSB7CiAgICAgICAgICBjb25zdCBhdE1pbk1vbnRoID0gZHAudmlld1llYXIgPCB0WSB8fCAo
ZHAudmlld1llYXIgPT09IHRZICYmIGRwLnZpZXdNb250aCA8PSB0TSkgfHwgKGRwLnZpZXdZZWFy
IDw9IERQX01JTl9ZRUFSICYmIGRwLnZpZXdNb250aCA8PSAxKTsKICAgICAgICAgIGNvbnN0IGF0
TWF4TW9udGggPSBkcC52aWV3WWVhciA+PSBEUF9NQVhfWUVBUiAmJiBkcC52aWV3TW9udGggPj0g
MTI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAt
aWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibS1wcmV2IiB0aXRsZT0i5LiK5Liq5pyI
IiAke2F0TWluTW9udGggPyAnZGlzYWJsZWQnIDogJyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJkcC10aXRsZS1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InRvLXllYXIiIHRpdGxlPSLp
gInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InRvLW1vbnRo
IiB0aXRsZT0i6YCJ5oup5pyI5Lu9Ij4ke2RwLnZpZXdNb250aH3mnIg8L2J1dHRvbj4KICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBl
PSJidXR0b24iIGRhdGEtZHA9Im0tbmV4dCIgdGl0bGU9IuS4i+S4quaciCIgJHthdE1heE1vbnRo
ID8gJ2Rpc2FibGVkJyA6ICcnfT7igLo8L2J1dHRvbj5gOwogICAgICAgICAgY29uc3QgZmlyc3RE
YXkgPSBuZXcgRGF0ZShEYXRlLlVUQyhkcC52aWV3WWVhciwgZHAudmlld01vbnRoIC0gMSwgMSkp
LmdldFVUQ0RheSgpOwogICAgICAgICAgY29uc3QgdG90YWxEYXlzID0gZGF5c0luTW9udGgoZHAu
dmlld1llYXIsIGRwLnZpZXdNb250aCk7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAg
ICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBmaXJzdERheTsgaSsrKSBjZWxscy5wdXNoKCc8c3Bh
bj48L3NwYW4+Jyk7CiAgICAgICAgICBmb3IgKGxldCBkID0gMTsgZCA8PSB0b3RhbERheXM7IGQr
KykgewogICAgICAgICAgICBjb25zdCB5bWQgPSBmbXRZbWQoZHAudmlld1llYXIsIGRwLnZpZXdN
b250aCwgZCk7CiAgICAgICAgICAgIGNvbnN0IGRpc2FibGVkID0geW1kIDwgdG9kYXlDbjsKICAg
ICAgICAgICAgY29uc3QgaXNUb2RheSA9IHltZCA9PT0gdG9kYXlDbjsKICAgICAgICAgICAgY29u
c3QgaXNTZWwgPSB5bWQgPT09IHNlbFZhbDsKICAgICAgICAgICAgY2VsbHMucHVzaChgPGJ1dHRv
biBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcgaXMtdG9kYXknIDogJyd9JHtpc1NlbCA/ICcg
aXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0b24iIGRhdGEtZHAtZGF5PSIke3ltZH0iICR7
ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7ZH08L2J1dHRvbj5gKTsKICAgICAgICAgIH0K
ICAgICAgICAgIGJvZHlIdG1sID0gYAogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC13ZWVrZGF5
cyI+PHNwYW4+5pelPC9zcGFuPjxzcGFuPuS4gDwvc3Bhbj48c3Bhbj7kuow8L3NwYW4+PHNwYW4+
5LiJPC9zcGFuPjxzcGFuPuWbmzwvc3Bhbj48c3Bhbj7kupQ8L3NwYW4+PHNwYW4+5YWtPC9zcGFu
PjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC1kYXlzIj4ke2NlbGxzLmpvaW4oJycp
fTwvZGl2PmA7CiAgICAgICAgfQoKICAgICAgICBkcEVsLmlubmVySFRNTCA9IGAKICAgICAgICAg
IDxkaXYgY2xhc3M9ImRwLWhlYWQiPiR7aGVhZEh0bWx9PC9kaXY+CiAgICAgICAgICAke2JvZHlI
dG1sfQogICAgICAgICAgPGRpdiBjbGFzcz0iZHAtZm9vdCI+CiAgICAgICAgICAgIDxkaXYgY2xh
c3M9ImRwLXF1aWNrLWdyb3VwIj4KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWlj
ay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1xdWljaz0iMzAiPiszMOWkqTwvYnV0dG9uPgog
ICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBk
YXRhLWRwLXF1aWNrPSI5MCI+Kzkw5aSpPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBj
bGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9IjF5Ij4rMeW5
tDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0i
ZHAtcXVpY2stYnRuIGNsZWFyIiB0eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9ImNsZWFyIj7m
sLjkuI3ov4fmnJ88L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgcG9zaXRpb25E
YXRlUGlja2VyKCk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24gb3BlbkRhdGVQaWNrZXIoaW5wdXRF
bCkgewogICAgICAgIGNvbnN0IHRvZGF5UGFydHMgPSBwYXJzZVltZFBhcnRzKGdldFRvZGF5Q24o
KSkgfHwgWzIwMjUsIDEsIDFdOwogICAgICAgIGNvbnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0
cyhpbnB1dEVsLnZhbHVlLnRyaW0oKSk7CiAgICAgICAgY29uc3QgYmFzZSA9IHNlbFBhcnRzIHx8
IHRvZGF5UGFydHM7CiAgICAgICAgZHAudGFyZ2V0ID0gaW5wdXRFbDsKICAgICAgICBkcC52aWV3
WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgYmFzZVsw
XSkpOwogICAgICAgIGRwLnZpZXdNb250aCA9IE1hdGgubWF4KDEsIE1hdGgubWluKDEyLCBiYXNl
WzFdKSk7CiAgICAgICAgZHAueWVhclBhZ2VTdGFydCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmll
d1llYXIpOwogICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICBkcC5vcGVuID0gdHJ1ZTsK
CiAgICAgICAgY29uc3QgaG9zdCA9IGlucHV0RWwuY2xvc2VzdCgnZGlhbG9nJykgfHwgZG9jdW1l
bnQuYm9keTsKICAgICAgICBpZiAoZHBNYXNrLnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBw
ZW5kQ2hpbGQoZHBNYXNrKTsKICAgICAgICBpZiAoZHBFbC5wYXJlbnROb2RlICE9PSBob3N0KSBo
b3N0LmFwcGVuZENoaWxkKGRwRWwpOwogICAgICAgIGRwTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVu
Jyk7CiAgICAgICAgZHBFbC5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgcmVuZGVyRGF0
ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGNsb3NlRGF0ZVBpY2tlcigpIHsKICAg
ICAgICBpZiAoIWRwLm9wZW4pIHJldHVybjsKICAgICAgICBkcC5vcGVuID0gZmFsc2U7CiAgICAg
ICAgZHAudGFyZ2V0ID0gbnVsbDsKICAgICAgICBkcE1hc2suY2xhc3NMaXN0LnJlbW92ZSgnb3Bl
bicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICB9CgogICAg
ICBkcE1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBjbG9zZURhdGVQaWNrZXIpOwogICAg
ICB3aW5kb3cuYWRkRXZlbnRMaXN0ZW5lcigncmVzaXplJywgcG9zaXRpb25EYXRlUGlja2VyKTsK
ICAgICAgZHBFbC5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0
IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbicpOwogICAgICAgIGlmICghYnRuIHx8IGJ0
bi5kaXNhYmxlZCkgcmV0dXJuOwogICAgICAgIGlmIChidG4uZGF0YXNldC5kcCkgewogICAgICAg
ICAgY29uc3QgYWN0ID0gYnRuLmRhdGFzZXQuZHA7CiAgICAgICAgICBpZiAoYWN0ID09PSAndG8t
eWVhcicpIHsgZHAueWVhclBhZ2VTdGFydCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIp
OyBkcC5tb2RlID0gJ3llYXInOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd0by1tb250
aCcpIHsgZHAubW9kZSA9ICdtb250aCc7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3kt
MTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQ
YWdlU3RhcnQgLSAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5LTEyJykgeyBk
cC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQg
LSAxMik7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3krMTInKSB7IGRwLnllYXJQYWdl
U3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0ICsgMTIp
OyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5KzEwMCcpIHsgZHAueWVhclBhZ2VTdGFy
dCA9IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMDApOyB9
CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1wcmV2JykgeyBkcC52aWV3WWVhciA9IE1h
dGgubWF4KERQX01JTl9ZRUFSLCBkcC52aWV3WWVhciAtIDEpOyB9CiAgICAgICAgICBlbHNlIGlm
IChhY3QgPT09ICdteS1uZXh0JykgeyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFS
LCBkcC52aWV3WWVhciArIDEpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdtLXByZXYn
KSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9udGggPT09IDEpIHsgZHAudmlld1llYXIgPSBN
YXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmlld1llYXIgLSAxKTsgZHAudmlld01vbnRoID0gMTI7
IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9udGggLT0gMTsKICAgICAgICAgIH0gZWxzZSBp
ZiAoYWN0ID09PSAnbS1uZXh0JykgewogICAgICAgICAgICBpZiAoZHAudmlld01vbnRoID09PSAx
MikgeyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEp
OyBkcC52aWV3TW9udGggPSAxOyB9CiAgICAgICAgICAgIGVsc2UgZHAudmlld01vbnRoICs9IDE7
CiAgICAgICAgICB9CiAgICAgICAgICByZW5kZXJEYXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1
cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kcFllYXIpIHsKICAgICAgICAg
IGRwLnZpZXdZZWFyID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRwWWVhcik7CiAgICAgICAgICBkcC5t
b2RlID0gJ21vbnRoJzsKICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJl
dHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwTW9udGgpIHsKICAgICAg
ICAgIGRwLnZpZXdNb250aCA9IE51bWJlcihidG4uZGF0YXNldC5kcE1vbnRoKTsKICAgICAgICAg
IGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAg
IHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwRGF5KSB7CiAgICAg
ICAgICBpZiAoZHAudGFyZ2V0KSBkcC50YXJnZXQudmFsdWUgPSBidG4uZGF0YXNldC5kcERheTsK
ICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
ICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBRdWljaykgewogICAgICAgICAgY29uc3QgcSA9IGJ0
bi5kYXRhc2V0LmRwUXVpY2s7CiAgICAgICAgICBjb25zdCB0b2RheUNuID0gZ2V0VG9kYXlDbigp
OwogICAgICAgICAgaWYgKGRwLnRhcmdldCkgewogICAgICAgICAgICBpZiAocSA9PT0gJ2NsZWFy
JykgZHAudGFyZ2V0LnZhbHVlID0gJyc7CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICczMCcp
IGRwLnRhcmdldC52YWx1ZSA9IGFkZERheXNDbGFtcGVkKHRvZGF5Q24sIDMwKTsKICAgICAgICAg
ICAgZWxzZSBpZiAocSA9PT0gJzkwJykgZHAudGFyZ2V0LnZhbHVlID0gYWRkRGF5c0NsYW1wZWQo
dG9kYXlDbiwgOTApOwogICAgICAgICAgICBlbHNlIGlmIChxID09PSAnMXknKSBkcC50YXJnZXQu
dmFsdWUgPSBhZGRZZWFyc0NsYW1wZWQodG9kYXlDbiwgMSk7CiAgICAgICAgICB9CiAgICAgICAg
ICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgWycjZC1leHAn
LCAnI2MtZXhwJ10uZm9yRWFjaChzZWwgPT4gewogICAgICAgIGNvbnN0IGVsID0gJChzZWwpOwog
ICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gb3BlbkRhdGVQaWNrZXIo
ZWwpKTsKICAgICAgICBlbC5hZGRFdmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAg
ICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicgfHwgZS5rZXkgPT09ICcgJykgewogICAgICAgICAg
ICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAgIG9wZW5EYXRlUGlja2VyKGVsKTsKICAg
ICAgICAgIH0KICAgICAgICB9KTsKICAgICAgfSk7CgogICAgICBjcmVhdGVEaWFsb2cuYWRkRXZl
bnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHsgZS5w
cmV2ZW50RGVmYXVsdCgpOyByZXR1cm47IH0KICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAg
ICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAg
ICAgfQogICAgICB9KTsKICAgICAgW2RlbGV0ZURpYWxvZywgcmVzZXREaWFsb2ddLmZvckVhY2go
ZGxnID0+IHsKICAgICAgICBkbGcuYWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAg
ICAgICAgICBpZiAoc3RhdGUuYnVzeSkgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIH0pOwog
ICAgICB9KTsKICAgICAgY3JlYXRlRGlhbG9nLmFkZEV2ZW50TGlzdGVuZXIoJ2Nsb3NlJywgY2xv
c2VEYXRlUGlja2VyKTsKCiAgICAgIGRyYXdlck1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiB7IGlmICghc3RhdGUuYnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAgICQoJyNk
LWNsb3NlJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUuYnVz
eSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAgICQoJyNkLWV4cC1jbGVhcicpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcjZC1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURhdGVQ
aWNrZXIoKTsgfSk7CiAgICAgIGRvY3VtZW50LmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBl
ID0+IHsKICAgICAgICBpZiAoZS5rZXkgPT09ICdFc2NhcGUnKSB7CiAgICAgICAgICBpZiAoZHAu
b3BlbikgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAgIGNsb3Nl
RGF0ZVBpY2tlcigpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CiAgICAgICAgICBp
ZiAoIXN0YXRlLmJ1c3kgJiYgc3RhdGUuZHJhd2VyVXNlciAhPT0gbnVsbCAmJiAhcmVzZXREaWFs
b2cub3BlbiAmJiAhZGVsZXRlRGlhbG9nLm9wZW4gJiYgIXJlc2V0UmVzdWx0RGlhbG9nLm9wZW4p
IHsKICAgICAgICAgICAgY2xvc2VEcmF3ZXIoKTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAg
IH0pOwoKICAgICAgZnVuY3Rpb24gcGFyc2VNYnBzSW5wdXQocmF3KSB7CiAgICAgICAgY29uc3Qg
cyA9IFN0cmluZyhyYXcgPz8gJycpLnRyaW0oKTsKICAgICAgICBpZiAoIXMpIHJldHVybiAwOwog
ICAgICAgIGlmICghL15cZCskLy50ZXN0KHMpKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBu
ID0gTnVtYmVyKHMpOwogICAgICAgIGlmICghTnVtYmVyLmlzU2FmZUludGVnZXIobikgfHwgbiA8
IDAgfHwgbiA+IDEwMDAwMCkgcmV0dXJuIG51bGw7CiAgICAgICAgcmV0dXJuIG47CiAgICAgIH0K
CiAgICAgICQoJyNkcmF3ZXItZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5j
IGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCB1c2VyID0g
c3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwog
ICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGxldCBwYXlsb2FkOwogICAgICAgIGlm
ICh1c2VyLmlzX2FkbWluKSB7CiAgICAgICAgICBwYXlsb2FkID0gewogICAgICAgICAgICBub3Rl
OiAkKCcjZC1ub3RlJykudmFsdWUudHJpbSgpLAogICAgICAgICAgICBzdWJfbW9kZTogJCgnI2Qt
bW9kZScpLnZhbHVlCiAgICAgICAgICB9OwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25z
dCBleHBpcmVzQXQgPSAkKCcjZC1leHAnKS52YWx1ZS50cmltKCk7CiAgICAgICAgICBpZiAoZXhw
aXJlc0F0ICYmICEvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVzdChleHBpcmVzQXQpKSB7CiAgICAg
ICAgICAgIHRvYXN0KCfliLDmnJ/ml6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDk
vY3lubTku73vvIhZWVlZLU1NLURE77yJJywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybjsKICAg
ICAgICAgIH0KICAgICAgICAgIGNvbnN0IHF1b3RhR2IgPSBOdW1iZXIoJCgnI2QtcXVvdGEnKS52
YWx1ZSk7CiAgICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShxdW90YUdiKSB8fCBxdW90YUdi
IDwgMCkgewogICAgICAgICAgICB0b2FzdCgn5rWB6YeP6ZmQ6aKd5b+F6aG75Li65LiN5bCP5LqO
IDAg55qE5pWw5a2XJywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAg
ICAgICAgIGNvbnN0IGRvd25NYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2QtZG93bi1tYnBzJyku
dmFsdWUpOwogICAgICAgICAgY29uc3QgdXBNYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2QtdXAt
bWJwcycpLnZhbHVlKTsKICAgICAgICAgIGlmIChkb3duTWJwcyA9PT0gbnVsbCB8fCB1cE1icHMg
PT09IG51bGwpIHsKICAgICAgICAgICAgdG9hc3QoJ+e9kemAn+S4iumZkOivt+Whq+WGmSAw4oCT
MTAwMDAwIOS5i+mXtOeahOaVtOaVsO+8iDAg6KGo56S65LiN6ZmQ6YCf77yJJywgdHJ1ZSk7CiAg
ICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIHBheWxvYWQgPSB7CiAgICAg
ICAgICAgIHF1b3RhX2diOiBxdW90YUdiLAogICAgICAgICAgICBub3RlOiAkKCcjZC1ub3RlJyku
dmFsdWUudHJpbSgpLAogICAgICAgICAgICBleHBpcmVzX2F0OiBleHBpcmVzQXQsCiAgICAgICAg
ICAgIHN1Yl9tb2RlOiAkKCcjZC1tb2RlJykudmFsdWUsCiAgICAgICAgICAgIHByaW9yaXR5OiAk
KCcjZC1wcmlvcml0eScpLnZhbHVlID09PSAndmlwJyA/ICd2aXAnIDogJ3N0YW5kYXJkJywKICAg
ICAgICAgICAgZG93bl9tYnBzOiBkb3duTWJwcywKICAgICAgICAgICAgdXBfbWJwczogdXBNYnBz
LAogICAgICAgICAgICBhc3NpZ25lZF9pcHM6IHJlYWRJcFBpY2tlcigkKCcjZC1pcC1saXN0Jykp
CiAgICAgICAgICB9OwogICAgICAgIH0KICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBg
L3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXIudXNlcm5hbWUpfS9wcm9maWxlYCwKICAg
ICAgICAgICdQQVRDSCcsCiAgICAgICAgICBwYXlsb2FkLAogICAgICAgICAgYOW3suabtOaWsCAk
e3VzZXIudXNlcm5hbWV9IOeahOi1hOaWmWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjog
JCgnI2Qtc2F2ZScpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4reKApicsCiAg
ICAgICAgICAgIG92ZXJsYXlDb250YWluZXI6IGRyYXdlciwKICAgICAgICAgICAgbG9hZGluZ1Rp
dGxlOiAn5q2j5Zyo5L+d5a2Y6LWE5paZ4oCmJywKICAgICAgICAgICAgbG9hZGluZ1N1YjogJ+at
o+WcqOWGmeWFpeaVsOaNruW6k+W5tuabtOaWsOeUqOaIt+iuoumYhScsCiAgICAgICAgICAgIHN1
Y2Nlc3NUaXRsZTogJ+i1hOaWmeW3suS/neWtmCcsCiAgICAgICAgICAgIG9uU3VjY2VzczogKCkg
PT4gY2xvc2VEcmF3ZXIoKQogICAgICAgICAgfQogICAgICAgICk7CiAgICAgIH0pOwoKICAgICAg
JCgnI2QtdG9nZ2xlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4g
ewogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9
PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4p
IHJldHVybjsKICAgICAgICBjb25zdCBuZXh0RW5hYmxlZCA9ICF1c2VyLmVuYWJsZWQ7CiAgICAg
ICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVS
SUNvbXBvbmVudCh1c2VyLnVzZXJuYW1lKX0vc3RhdHVzYCwKICAgICAgICAgICdQQVRDSCcsCiAg
ICAgICAgICB7IGVuYWJsZWQ6IG5leHRFbmFibGVkIH0sCiAgICAgICAgICBg55So5oi3ICR7dXNl
ci51c2VybmFtZX0g5beyJHtuZXh0RW5hYmxlZCA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCwKICAg
ICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjZC10b2dnbGUtYnRuJyksCiAgICAgICAgICAg
IGxvYWRpbmdUZXh0OiBuZXh0RW5hYmxlZCA/ICflkK/nlKjkuK3igKYnIDogJ+WBnOeUqOS4reKA
picKICAgICAgICAgIH0KICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHsKICAgICAgICAgIGNv
bnN0IHVwZGF0ZWQgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdXNlci51
c2VybmFtZSk7CiAgICAgICAgICBpZiAodXBkYXRlZCkgJCgnI2QtdG9nZ2xlLWJ0bicpLnRleHRD
b250ZW50ID0gdXBkYXRlZC5lbmFibGVkID8gJ+WBnOeUqOivpeeUqOaItycgOiAn5ZCv55So6K+l
55So5oi3JzsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgJCgnI2QtcmVzZXQtYnRuJykuYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRl
LnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJVc2VyKTsKICAgICAg
ICBpZiAoIXVzZXIgfHwgdXNlci5pc19hZG1pbikgcmV0dXJuOwogICAgICAgICQoJyNyZXNldC1j
b3B5JykudGV4dENvbnRlbnQgPSBg56Gu6K6k6YeN572uICR7dXNlci51c2VybmFtZX0g55qE6K6i
6ZiF5Zyw5Z2A5LiO6IqC54K55a+G56CB5ZCX77yf6YeN572u5ZCO5pen6K6i6ZiF6ZO+5o6l5ZKM
5pen5a+G56CB5bCG56uL5Y2z5aSx5pWI77yM5bey6L+e5o6l6K6+5aSH5Lya6ams5LiK5pat572R
44CCYDsKICAgICAgICByZXNldERpYWxvZy5zaG93TW9kYWwoKTsKICAgICAgfSk7CgogICAgICAk
KCcjcmVzZXQtY29uZmlybScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4g
ewogICAgICAgIGNvbnN0IHVzZXJuYW1lID0gc3RhdGUuZHJhd2VyVXNlcjsKICAgICAgICBpZiAo
IXVzZXJuYW1lKSByZXR1cm47CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vy
cy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9L3Jlc2V0LWNyZWRlbnRpYWxzYCwKICAg
ICAgICAgICdQT1NUJywKICAgICAgICAgIHt9LAogICAgICAgICAgJycsCiAgICAgICAgICB7CiAg
ICAgICAgICAgIGJ0bjogJCgnI3Jlc2V0LWNvbmZpcm0nKSwKICAgICAgICAgICAgbG9hZGluZ1Rl
eHQ6ICfph43nva7kuK3igKYnLAogICAgICAgICAgICBvdmVybGF5Q29udGFpbmVyOiByZXNldERp
YWxvZywKICAgICAgICAgICAgbG9hZGluZ1RpdGxlOiAn5q2j5Zyo6YeN572u5Yet5o2u4oCmJywK
ICAgICAgICAgICAgbG9hZGluZ1N1YjogJ+ato+WcqOi9ruaNouiuoumYheS7pOeJjOS4juiKgueC
ueWvhueggScsCiAgICAgICAgICAgIHN1Y2Nlc3NUaXRsZTogJ+WHreaNruW3sumHjee9ricsCiAg
ICAgICAgICAgIG9uU3VjY2VzczogYXN5bmMgcmVzID0+IHsKICAgICAgICAgICAgICBhd2FpdCBz
bW9vdGhDbG9zZURpYWxvZyhyZXNldERpYWxvZyk7CiAgICAgICAgICAgICAgc3RhdGUucmVzZXRS
ZXN1bHRVcmwgPSByZXMuc3Vic2NyaXB0aW9uIHx8ICcnOwogICAgICAgICAgICAgICQoJyNyZXNl
dC1yZXN1bHQtY29weScpLnRleHRDb250ZW50ID0gYOW3sumHjee9riAke3VzZXJuYW1lfSDnmoTo
rqLpmIXlnLDlnYDkuI7oioLngrnlr4bnoIHvvIzml6flh63or4Hlt7Lnq4vljbPlpLHmlYjjgIJg
OwogICAgICAgICAgICAgICQoJyNyZXNldC1yZXN1bHQtdXJsJykudGV4dENvbnRlbnQgPSBzdGF0
ZS5yZXNldFJlc3VsdFVybDsKICAgICAgICAgICAgICBpZiAoc3RhdGUucmVzZXRSZXN1bHRVcmwp
IHsKICAgICAgICAgICAgICAgIGF3YWl0IGNvcHlUZXh0KHN0YXRlLnJlc2V0UmVzdWx0VXJsLCBg
JHt1c2VybmFtZX0g55qE5paw6K6i6ZiF5Zyw5Z2A5bey6Ieq5Yqo5aSN5Yi2YCk7CiAgICAgICAg
ICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgIHRvYXN0KGAke3VzZXJuYW1lfSDnmoTorqLp
mIXkuI7lr4bnoIHlt7Lph43nva5gKTsKICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgcmVz
ZXRSZXN1bHREaWFsb2cuc2hvd01vZGFsKCk7CiAgICAgICAgICAgIH0KICAgICAgICAgIH0KICAg
ICAgICApOwogICAgICB9KTsKCiAgICAgICQoJyNyZXNldC1yZXN1bHQtY29weS1idG4nKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBpZiAoc3RhdGUucmVzZXRSZXN1
bHRVcmwpIGNvcHlUZXh0KHN0YXRlLnJlc2V0UmVzdWx0VXJsLCAn5paw6K6i6ZiF5Zyw5Z2A5bey
5aSN5Yi2Jyk7CiAgICAgIH0pOwoKICAgICAgJCgnI2QtZGVsZXRlLWJ0bicpLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5m
aW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1
c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVybjsKICAgICAgICAkKCcjZGVsZXRlLWNvcHknKS50
ZXh0Q29udGVudCA9IGDliKDpmaQgJHt1c2VyLnVzZXJuYW1lfSDlkI7vvIzlhbborqLpmIXlnLDl
nYDlkowgSHlzdGVyaWEyIC8gVFVJQyDlh63mja7lsIbnq4vljbPlpLHmlYjvvIzmraTmk43kvZzk
uI3lj6/mkqTplIDjgIJgOwogICAgICAgIGRlbGV0ZURpYWxvZy5zaG93TW9kYWwoKTsKICAgICAg
fSk7CgogICAgICAkKCcjZGVsZXRlLWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
IGFzeW5jICgpID0+IHsKICAgICAgICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRyYXdlclVzZXI7
CiAgICAgICAgaWYgKCF1c2VybmFtZSkgcmV0dXJuOwogICAgICAgIGF3YWl0IG11dGF0ZSgKICAg
ICAgICAgIGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodXNlcm5hbWUpfWAsCiAgICAgICAg
ICAnREVMRVRFJywKICAgICAgICAgIHVuZGVmaW5lZCwKICAgICAgICAgIGDnlKjmiLcgJHt1c2Vy
bmFtZX0g5bey5Yig6ZmkYCwKICAgICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjZGVsZXRl
LWNvbmZpcm0nKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfliKDpmaTkuK3igKYnLAogICAg
ICAgICAgICBvdmVybGF5Q29udGFpbmVyOiBkZWxldGVEaWFsb2csCiAgICAgICAgICAgIGxvYWRp
bmdUaXRsZTogYOato+WcqOWIoOmZpCAke3VzZXJuYW1lfeKApmAsCiAgICAgICAgICAgIGxvYWRp
bmdTdWI6ICfmraPlnKjmuIXnkIbmlbDmja7lupPorrDlvZXlubblm57mlLbnq6/lj6MnLAogICAg
ICAgICAgICBzdWNjZXNzVGl0bGU6ICfnlKjmiLflt7LliKDpmaQnLAogICAgICAgICAgICBvblN1
Y2Nlc3M6IGFzeW5jICgpID0+IHsKICAgICAgICAgICAgICBhd2FpdCBzbW9vdGhDbG9zZURpYWxv
ZyhkZWxldGVEaWFsb2cpOwogICAgICAgICAgICAgIGNsb3NlRHJhd2VyKCk7CiAgICAgICAgICAg
IH0KICAgICAgICAgIH0KICAgICAgICApOwogICAgICB9KTsKCiAgICAgIC8qIENhcmQgJiBUYWJs
ZSBDbGljayBEZWxlZ2F0aW9uICovCiAgICAgIGZ1bmN0aW9uIGhhbmRsZVVzZXJBY3Rpb24oZSkg
ewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWFjdGlvbl0nKTsK
ICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vy
cy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gYnRuLmRhdGFzZXQudXNlcik7CiAgICAgICAgaWYg
KCF1c2VyKSByZXR1cm47CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmFjdGlvbiA9PT0gJ2NvcHkn
KSB7CiAgICAgICAgICBjb3B5VGV4dCh1c2VyLnN1YnNjcmlwdGlvbiwgYCR7dXNlci51c2VybmFt
ZX0g55qE6K6i6ZiF5Zyw5Z2A5bey5aSN5Yi2YCk7CiAgICAgICAgfSBlbHNlIGlmIChidG4uZGF0
YXNldC5hY3Rpb24gPT09ICdtYW5hZ2UnKSB7CiAgICAgICAgICBvcGVuRHJhd2VyKHVzZXIpOwog
ICAgICAgIH0KICAgICAgfQogICAgICBhZG1pblpvbmUuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCBoYW5kbGVVc2VyQWN0aW9uKTsKICAgICAgY2FyZHNCb3guYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCBoYW5kbGVVc2VyQWN0aW9uKTsKICAgICAgdGFibGVCb2R5LmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgaGFuZGxlVXNlckFjdGlvbik7CgogICAgICAvKiBDcmVhdGUgVXNlciBEaWFsb2cg
Ki8KICAgICAgJCQoJy5wcmVzZXQtcm93W2RhdGEtc3BlZWQtdGFyZ2V0XScpLmZvckVhY2gocm93
ID0+IHsKICAgICAgICByb3cuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAg
ICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJy5wcmVzZXQtY2hpcCcpOwogICAgICAg
ICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICAgIGNvbnN0IHByZWZpeCA9IHJvdy5kYXRhc2V0
LnNwZWVkVGFyZ2V0OwogICAgICAgICAgY29uc3QgZG93bkVsID0gJChgIyR7cHJlZml4fS1kb3du
LW1icHNgKTsKICAgICAgICAgIGNvbnN0IHVwRWwgPSAkKGAjJHtwcmVmaXh9LXVwLW1icHNgKTsK
ICAgICAgICAgIGlmIChkb3duRWwpIGRvd25FbC52YWx1ZSA9IGJ0bi5kYXRhc2V0LmRvd24gfHwg
JzAnOwogICAgICAgICAgaWYgKHVwRWwpIHVwRWwudmFsdWUgPSBidG4uZGF0YXNldC51cCB8fCAn
MCc7CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2FkZC11c2VyLWJ0bicpLmFkZEV2
ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICQoJyNjLXVzZXJuYW1lJykudmFs
dWUgPSAnJzsKICAgICAgICAkKCcjYy1xdW90YScpLnZhbHVlID0gJzEwMCc7CiAgICAgICAgJCgn
I2Mtbm90ZScpLnZhbHVlID0gJyc7CiAgICAgICAgJCgnI2MtbW9kZScpLnZhbHVlID0gJ2NhbXB1
cyc7CiAgICAgICAgJCgnI2MtcHJpb3JpdHknKS52YWx1ZSA9ICdzdGFuZGFyZCc7CiAgICAgICAg
JCgnI2MtZXhwJykudmFsdWUgPSAnJzsKICAgICAgICAkKCcjYy1kb3duLW1icHMnKS52YWx1ZSA9
ICcwJzsKICAgICAgICAkKCcjYy11cC1tYnBzJykudmFsdWUgPSAnMCc7CiAgICAgICAgcmVuZGVy
SXBQaWNrZXIoJCgnI2MtaXAtbGlzdCcpLCBbXSk7CiAgICAgICAgY3JlYXRlRGlhbG9nLnNob3dN
b2RhbCgpOwogICAgICAgICQoJyNjLXVzZXJuYW1lJykuZm9jdXMoKTsKICAgICAgfSk7CiAgICAg
ICQoJyNjLWV4cC1jbGVhcicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcj
Yy1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgICQoJyNjcmVh
dGUtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAg
IGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCB1c2VybmFtZSA9ICQoJyNjLXVzZXJu
YW1lJykudmFsdWUudHJpbSgpOwogICAgICAgIGNvbnN0IGV4cGlyZXNBdCA9ICQoJyNjLWV4cCcp
LnZhbHVlLnRyaW0oKTsKICAgICAgICBpZiAoZXhwaXJlc0F0ICYmICEvXlxkezR9LVxkezJ9LVxk
ezJ9JC8udGVzdChleHBpcmVzQXQpKSB7CiAgICAgICAgICB0b2FzdCgn5Yiw5pyf5pel5pyf5qC8
5byP5LiN5q2j56Gu77yM6K+36L6T5YWlIDQg5L2N5bm05Lu977yIWVlZWS1NTS1ERO+8iScsIHRy
dWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBxdW90YUdiID0g
TnVtYmVyKCQoJyNjLXF1b3RhJykudmFsdWUpOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRl
KHF1b3RhR2IpIHx8IHF1b3RhR2IgPCAwKSB7CiAgICAgICAgICB0b2FzdCgn5rWB6YeP6ZmQ6aKd
5b+F6aG75Li65LiN5bCP5LqOIDAg55qE5pWw5a2XJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47
CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRvd25NYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2Mt
ZG93bi1tYnBzJykudmFsdWUpOwogICAgICAgIGNvbnN0IHVwTWJwcyA9IHBhcnNlTWJwc0lucHV0
KCQoJyNjLXVwLW1icHMnKS52YWx1ZSk7CiAgICAgICAgaWYgKGRvd25NYnBzID09PSBudWxsIHx8
IHVwTWJwcyA9PT0gbnVsbCkgewogICAgICAgICAgdG9hc3QoJ+e9kemAn+S4iumZkOivt+Whq+WG
mSAw4oCTMTAwMDAwIOS5i+mXtOeahOaVtOaVsO+8iDAg6KGo56S65LiN6ZmQ6YCf77yJJywgdHJ1
ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7
CiAgICAgICAgICB1c2VybmFtZSwKICAgICAgICAgIHF1b3RhX2diOiBxdW90YUdiLAogICAgICAg
ICAgbm90ZTogJCgnI2Mtbm90ZScpLnZhbHVlLnRyaW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6
IGV4cGlyZXNBdCwKICAgICAgICAgIHN1Yl9tb2RlOiAkKCcjYy1tb2RlJykudmFsdWUsCiAgICAg
ICAgICBwcmlvcml0eTogJCgnI2MtcHJpb3JpdHknKS52YWx1ZSA9PT0gJ3ZpcCcgPyAndmlwJyA6
ICdzdGFuZGFyZCcsCiAgICAgICAgICBkb3duX21icHM6IGRvd25NYnBzLAogICAgICAgICAgdXBf
bWJwczogdXBNYnBzLAogICAgICAgICAgYXNzaWduZWRfaXBzOiByZWFkSXBQaWNrZXIoJCgnI2Mt
aXAtbGlzdCcpKQogICAgICAgIH07CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy91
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
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgICAgaWYgKHN0YXRlLmJ1c3kp
IHJldHVybjsKICAgICAgICAgIGNvbnN0IGRsZyA9ICQoYCMke2J0bi5kYXRhc2V0LmNsb3NlfWAp
OwogICAgICAgICAgaWYgKGRsZyAmJiBkbGcub3BlbikgZGxnLmNsb3NlKCk7CiAgICAgICAgfSk7
CiAgICAgIH0pOwoKICAgICAgLyogU2V0dGluZ3MgRm9ybSAqLwogICAgICBmdW5jdGlvbiBzeW5j
QXV0b0Rpc2FibGVTd2l0Y2goKSB7CiAgICAgICAgY29uc3Qgc3cgPSAkKCcjc2V0LWF1dG8tZGlz
YWJsZScpOwogICAgICAgIHN3LmNsYXNzTGlzdC50b2dnbGUoJ29uJywgc3RhdGUuYXV0b0Rpc2Fi
bGUpOwogICAgICAgIHN3LnNldEF0dHJpYnV0ZSgnYXJpYS1jaGVja2VkJywgU3RyaW5nKHN0YXRl
LmF1dG9EaXNhYmxlKSk7CiAgICAgIH0KICAgICAgJCgnI3NldC1hdXRvLWRpc2FibGUnKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBzdGF0ZS5hdXRvRGlzYWJsZSA9
ICFzdGF0ZS5hdXRvRGlzYWJsZTsKICAgICAgICBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsK
ICAgICAgICBzeW5jQXV0b0Rpc2FibGVTd2l0Y2goKTsKICAgICAgfSk7CiAgICAgICQoJyNzZXQt
cXVvdGEtdGInKS5hZGRFdmVudExpc3RlbmVyKCdpbnB1dCcsICgpID0+IHsgc3RhdGUuc2V0dGlu
Z3NEaXJ0eSA9IHRydWU7IH0pOwogICAgICAkKCcjc2V0LXJlc2V0LWRheScpLmFkZEV2ZW50TGlz
dGVuZXIoJ2lucHV0JywgKCkgPT4geyBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7Cgog
ICAgICAkKCcjc2V0dGluZ3MtZm9ybScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5j
IGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCBxdW90YVRi
ID0gTnVtYmVyKCQoJyNzZXQtcXVvdGEtdGInKS52YWx1ZSk7CiAgICAgICAgY29uc3QgcmVzZXRE
YXlSYXcgPSAkKCcjc2V0LXJlc2V0LWRheScpLnZhbHVlLnRyaW0oKTsKICAgICAgICBjb25zdCBy
ZXNldERheSA9IC9eXGQrJC8udGVzdChyZXNldERheVJhdykgPyBOdW1iZXIocmVzZXREYXlSYXcp
IDogTmFOOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhVGIpIHx8IHF1b3RhVGIg
PD0gMCkgewogICAgICAgICAgdG9hc3QoJ+acjeWKoeWZqOaciOa1gemHj+S4iumZkOW/hemhu+Wk
p+S6jiAwJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmICgh
TnVtYmVyLmlzSW50ZWdlcihyZXNldERheSkgfHwgcmVzZXREYXkgPCAxIHx8IHJlc2V0RGF5ID4g
MzEpIHsKICAgICAgICAgIHRvYXN0KCfotKbljZXph43nva7ml6Xlv4XpobvkuLogMeKAkzMxIOS5
i+mXtOeahOaVtOaVsCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICAnL3NlcnZlci1xdW90YScsCiAg
ICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgewogICAgICAgICAgICBxdW90YV90YjogcXVvdGFU
YiwKICAgICAgICAgICAgYmlsbGluZ19yZXNldF9kYXk6IHJlc2V0RGF5LAogICAgICAgICAgICBh
dXRvX2Rpc2FibGVfb3Zlcl9xdW90YTogc3RhdGUuYXV0b0Rpc2FibGUKICAgICAgICAgIH0sCiAg
ICAgICAgICAn6LSm5Y2V5LiO6YWN6aKd6K6+572u5bey5L+d5a2YJywKICAgICAgICAgIHsKICAg
ICAgICAgICAgYnRuOiAkKCcjc2V0dGluZ3Mtc3VibWl0JyksCiAgICAgICAgICAgIGxvYWRpbmdU
ZXh0OiAn5L+d5a2Y5Lit4oCmJwogICAgICAgICAgfQogICAgICAgICk7CiAgICAgICAgaWYgKHJl
cykgc3RhdGUuc2V0dGluZ3NEaXJ0eSA9IGZhbHNlOwogICAgICB9KTsKCiAgICAgIC8qIFFvUyBT
ZXR0aW5ncyBGb3JtICovCiAgICAgIGZ1bmN0aW9uIHN5bmNRb3NTd2l0Y2goKSB7CiAgICAgICAg
Y29uc3Qgc3cgPSAkKCcjc2V0LXFvcy1lbmFibGVkJyk7CiAgICAgICAgaWYgKCFzdykgcmV0dXJu
OwogICAgICAgIHN3LmNsYXNzTGlzdC50b2dnbGUoJ29uJywgc3RhdGUucW9zRW5hYmxlZCk7CiAg
ICAgICAgc3cuc2V0QXR0cmlidXRlKCdhcmlhLWNoZWNrZWQnLCBTdHJpbmcoc3RhdGUucW9zRW5h
YmxlZCkpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIHN5bmNRb3NQcm9maWxlQnV0dG9ucygpIHsK
ICAgICAgICAkJCgnI3Fvcy1wcm9maWxlcyBidXR0b25bZGF0YS1xb3MtcHJvZmlsZV0nKS5mb3JF
YWNoKGJ0biA9PiB7CiAgICAgICAgICBidG4uY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYnRu
LmRhdGFzZXQucW9zUHJvZmlsZSA9PT0gc3RhdGUucW9zUHJvZmlsZSk7CiAgICAgICAgfSk7CiAg
ICAgIH0KICAgICAgZnVuY3Rpb24gc3luY1Fvc1Zpc3VhbHMoKSB7CiAgICAgICAgY29uc3QgYmFk
Z2UgPSAkKCcjcW9zLXRjLWJhZGdlJyk7CiAgICAgICAgaWYgKGJhZGdlKSB7CiAgICAgICAgICBp
ZiAoc3RhdGUudGNTdXBwb3J0ZWQpIHsKICAgICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2Jh
ZGdlIGdvb2QnOwogICAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICflhoXmoLggdGMg5bey
5bCx57uqJzsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9
ICdiYWRnZSB3YXJuJzsKICAgICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5LuF5pSv5oyB
IEh5MiDljY/orq7pmZDpgJ8nOwogICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBjb25zdCB3
ID0gc3RhdGUucW9zV2VpZ2h0cyB8fCB7IGFkbWluOiA0NSwgdmlwOiAzNSwgc3RhbmRhcmQ6IDIw
IH07CiAgICAgICAgY29uc3QgYSA9IE1hdGgubWF4KDAsIE51bWJlcih3LmFkbWluIHx8IDQ1KSk7
CiAgICAgICAgY29uc3QgdiA9IE1hdGgubWF4KDAsIE51bWJlcih3LnZpcCB8fCAzNSkpOwogICAg
ICAgIGNvbnN0IHMgPSBNYXRoLm1heCgwLCBOdW1iZXIody5zdGFuZGFyZCB8fCAyMCkpOwogICAg
ICAgIGNvbnN0IHN1bSA9IE1hdGgubWF4KDEsIGEgKyB2ICsgcyk7CiAgICAgICAgJCgnI3Fvcy1z
ZWctYWRtaW4nKS5zdHlsZS53aWR0aCA9IGAkeyhhIC8gc3VtICogMTAwKS50b0ZpeGVkKDEpfSVg
OwogICAgICAgICQoJyNxb3Mtc2VnLXZpcCcpLnN0eWxlLndpZHRoID0gYCR7KHYgLyBzdW0gKiAx
MDApLnRvRml4ZWQoMSl9JWA7CiAgICAgICAgJCgnI3Fvcy1zZWctc3RkJykuc3R5bGUud2lkdGgg
PSBgJHsocyAvIHN1bSAqIDEwMCkudG9GaXhlZCgxKX0lYDsKICAgICAgICAkKCcjcW9zLWxibC1h
ZG1pbicpLnRleHRDb250ZW50ID0gYOeuoeeQhuWRmCAke2F9JSAocHJpbyAwKWA7CiAgICAgICAg
JCgnI3Fvcy1sYmwtdmlwJykudGV4dENvbnRlbnQgPSBg6auY57qnICR7dn0lIChwcmlvIDEpYDsK
ICAgICAgICAkKCcjcW9zLWxibC1zdGQnKS50ZXh0Q29udGVudCA9IGDmma7pgJogJHtzfSUgKHBy
aW8gMilgOwogICAgICB9CiAgICAgICQoJyNzZXQtcW9zLWVuYWJsZWQnKS5hZGRFdmVudExpc3Rl
bmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBzdGF0ZS5xb3NFbmFibGVkID0gIXN0YXRlLnFv
c0VuYWJsZWQ7CiAgICAgICAgc3RhdGUucW9zRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNRb3NT
d2l0Y2goKTsKICAgICAgfSk7CiAgICAgICQoJyNzZXQtcW9zLW1icHMnKS5hZGRFdmVudExpc3Rl
bmVyKCdpbnB1dCcsICgpID0+IHsgc3RhdGUucW9zRGlydHkgPSB0cnVlOyB9KTsKICAgICAgJCgn
I3Fvcy1wcmVzZXRzJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAgICBj
b25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdidXR0b25bZGF0YS1xb3MtbWJwc10nKTsKICAg
ICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgICQoJyNzZXQtcW9zLW1icHMnKS52YWx1ZSA9
IGJ0bi5kYXRhc2V0LnFvc01icHM7CiAgICAgICAgc3RhdGUucW9zRGlydHkgPSB0cnVlOwogICAg
ICB9KTsKICAgICAgJCgnI3Fvcy1wcm9maWxlcycpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
ZSA9PiB7CiAgICAgICAgY29uc3QgYnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uW2RhdGEt
cW9zLXByb2ZpbGVdJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBjb25zdCBw
cm9mID0gYnRuLmRhdGFzZXQucW9zUHJvZmlsZTsKICAgICAgICBpZiAoIVFPU19QUk9GSUxFU1tw
cm9mXSkgcmV0dXJuOwogICAgICAgIHN0YXRlLnFvc1Byb2ZpbGUgPSBwcm9mOwogICAgICAgIHN0
YXRlLnFvc1dlaWdodHMgPSB7CiAgICAgICAgICBhZG1pbjogUU9TX1BST0ZJTEVTW3Byb2ZdLmFk
bWluLAogICAgICAgICAgdmlwOiBRT1NfUFJPRklMRVNbcHJvZl0udmlwLAogICAgICAgICAgc3Rh
bmRhcmQ6IFFPU19QUk9GSUxFU1twcm9mXS5zdGFuZGFyZAogICAgICAgIH07CiAgICAgICAgc3Rh
dGUucW9zRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNRb3NQcm9maWxlQnV0dG9ucygpOwogICAg
ICAgIHN5bmNRb3NWaXN1YWxzKCk7CiAgICAgIH0pOwogICAgICAkKCcjcW9zLWZvcm0nKS5hZGRF
dmVudExpc3RlbmVyKCdzdWJtaXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZh
dWx0KCk7CiAgICAgICAgY29uc3QgcmF3ID0gJCgnI3NldC1xb3MtbWJwcycpLnZhbHVlLnRyaW0o
KTsKICAgICAgICBjb25zdCBxb3NNYnBzID0gL15cZCskLy50ZXN0KHJhdykgPyBOdW1iZXIocmF3
KSA6IE5hTjsKICAgICAgICBpZiAoIU51bWJlci5pc0ludGVnZXIocW9zTWJwcykgfHwgcW9zTWJw
cyA8IDEwIHx8IHFvc01icHMgPiAxMDAwMCkgewogICAgICAgICAgdG9hc3QoJ+acjeWKoeWZqOWH
uuermeaAu+W4puWuveWfuuWHhuW/hemhu+S4uiAxMOKAkzEwMDAwIOS5i+mXtOeahOaVtOaVsO+8
iE1icHPvvIknLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29u
c3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy9zZXJ2ZXItcXVvdGEnLAogICAgICAg
ICAgJ1BBVENIJywKICAgICAgICAgIHsKICAgICAgICAgICAgcW9zX2VuYWJsZWQ6IHN0YXRlLnFv
c0VuYWJsZWQsCiAgICAgICAgICAgIHFvc190b3RhbF9tYnBzOiBxb3NNYnBzLAogICAgICAgICAg
ICBxb3NfcHJvZmlsZTogc3RhdGUucW9zUHJvZmlsZQogICAgICAgICAgfSwKICAgICAgICAgICdR
b1Mg5rWB6YeP5YiG57qn6K6+572u5bey5L+d5a2YJywKICAgICAgICAgIHsKICAgICAgICAgICAg
YnRuOiAkKCcjcW9zLXN1Ym1pdCcpLAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4
reKApicKICAgICAgICAgIH0KICAgICAgICApOwogICAgICAgIGlmIChyZXMpIHN0YXRlLnFvc0Rp
cnR5ID0gZmFsc2U7CiAgICAgIH0pOwoKICAgICAgLyogTmlnaHQgQ2FtcHVzIEZyZWUgV2luZG93
IEZvcm0gKi8KICAgICAgZnVuY3Rpb24gbm9ybWFsaXplSGhtbUlucHV0KHJhdykgewogICAgICAg
IGNvbnN0IGNsZWFuZWQgPSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCkucmVwbGFjZSgv77yaL2cs
ICc6Jyk7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezEsMn0pOihbMC01XVxkKSQvLmV4ZWMoY2xl
YW5lZCk7CiAgICAgICAgaWYgKCFtKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBoID0gTnVt
YmVyKG1bMV0pOwogICAgICAgIGNvbnN0IG1pbiA9IE51bWJlcihtWzJdKTsKICAgICAgICBpZiAo
aCA9PT0gMjQgJiYgbWluID09PSAwKSByZXR1cm4gJzAwOjAwJzsKICAgICAgICBpZiAoaCA8IDAg
fHwgaCA+IDIzKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gYCR7U3RyaW5nKGgpLnBhZFN0
YXJ0KDIsICcwJyl9OiR7U3RyaW5nKG1pbikucGFkU3RhcnQoMiwgJzAnKX1gOwogICAgICB9CiAg
ICAgIGZ1bmN0aW9uIGNvbXB1dGVOaWdodFByZXZpZXcoc3RhcnRTdHIsIGVuZFN0cikgewogICAg
ICAgIGNvbnN0IHMgPSBub3JtYWxpemVIaG1tSW5wdXQoc3RhcnRTdHIpOwogICAgICAgIGNvbnN0
IGUgPSBub3JtYWxpemVIaG1tSW5wdXQoZW5kU3RyKTsKICAgICAgICBpZiAoIXMgfHwgIWUpIHJl
dHVybiBudWxsOwogICAgICAgIGNvbnN0IFtzaCwgc21dID0gcy5zcGxpdCgnOicpLm1hcChOdW1i
ZXIpOwogICAgICAgIGNvbnN0IFtlaCwgZW1dID0gZS5zcGxpdCgnOicpLm1hcChOdW1iZXIpOwog
ICAgICAgIGNvbnN0IHNNaW4gPSBzaCAqIDYwICsgc207CiAgICAgICAgY29uc3QgZU1pbiA9IGVo
ICogNjAgKyBlbTsKICAgICAgICBpZiAoc01pbiA9PT0gZU1pbikgcmV0dXJuIG51bGw7CiAgICAg
ICAgY29uc3QgZHVyID0gKGVNaW4gLSBzTWluICsgMTQ0MCkgJSAxNDQwOwogICAgICAgIGlmIChk
dXIgPCAxMCB8fCBkdXIgPiAxNDMwKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBlZmZTID0g
KHNNaW4gKyAxKSAlIDE0NDA7CiAgICAgICAgY29uc3QgZWZmRSA9IChlTWluIC0gMyArIDE0NDAp
ICUgMTQ0MDsKICAgICAgICBjb25zdCBmbXQgPSBtID0+IGAke1N0cmluZyhNYXRoLmZsb29yKG0g
LyA2MCkpLnBhZFN0YXJ0KDIsICcwJyl9OiR7U3RyaW5nKG0gJSA2MCkucGFkU3RhcnQoMiwgJzAn
KX1gOwogICAgICAgIHJldHVybiB7IHN0YXJ0OiBzLCBlbmQ6IGUsIGVmZlN0YXJ0OiBmbXQoZWZm
UyksIGVmZkVuZDogZm10KGVmZkUpIH07CiAgICAgIH0KICAgICAgZnVuY3Rpb24gc3luY05pZ2h0
RnJlZVN3aXRjaCgpIHsKICAgICAgICBjb25zdCBzdyA9ICQoJyNzZXQtbmlnaHQtZW5hYmxlZCcp
OwogICAgICAgIGlmICghc3cpIHJldHVybjsKICAgICAgICBzdy5jbGFzc0xpc3QudG9nZ2xlKCdv
bicsIHN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQpOwogICAgICAgIHN3LnNldEF0dHJpYnV0ZSgnYXJp
YS1jaGVja2VkJywgU3RyaW5nKHN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQpKTsKICAgICAgfQogICAg
ICBmdW5jdGlvbiBzeW5jTmlnaHRGcmVlVmlzdWFscygpIHsKICAgICAgICBjb25zdCBiYWRnZSA9
ICQoJyNuaWdodC1mcmVlLWJhZGdlJyk7CiAgICAgICAgY29uc3QgaGVscEVsID0gJCgnI25pZ2h0
LWZyZWUtaGVscCcpOwogICAgICAgIGNvbnN0IHByZXZpZXcgPSBjb21wdXRlTmlnaHRQcmV2aWV3
KCQoJyNzZXQtbmlnaHQtc3RhcnQnKS52YWx1ZSwgJCgnI3NldC1uaWdodC1lbmQnKS52YWx1ZSk7
CiAgICAgICAgY29uc3QgZWZmU3RhcnQgPSBwcmV2aWV3ID8gcHJldmlldy5lZmZTdGFydCA6IChz
dGF0ZS5uaWdodEZyZWVFZmZlY3RpdmVTdGFydCB8fCAnMDA6MDEnKTsKICAgICAgICBjb25zdCBl
ZmZFbmQgPSBwcmV2aWV3ID8gcHJldmlldy5lZmZFbmQgOiAoc3RhdGUubmlnaHRGcmVlRWZmZWN0
aXZlRW5kIHx8ICcwNDo1NycpOwogICAgICAgIGNvbnN0IHJhd0VuZCA9IHByZXZpZXcgPyBwcmV2
aWV3LmVuZCA6IChzdGF0ZS5uaWdodEZyZWVFbmQgfHwgJzA1OjAwJyk7CiAgICAgICAgaWYgKGJh
ZGdlKSB7CiAgICAgICAgICBpZiAoIXN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQpIHsKICAgICAgICAg
ICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlJzsKICAgICAgICAgICAgYmFkZ2UudGV4dENvbnRl
bnQgPSAn5bey5YWz6ZetJzsKICAgICAgICAgIH0gZWxzZSBpZiAoc3RhdGUubmlnaHRGcmVlQWN0
aXZlTm93ICYmICFzdGF0ZS5uaWdodEZyZWVEaXJ0eSkgewogICAgICAgICAgICBiYWRnZS5jbGFz
c05hbWUgPSAnYmFkZ2UgZ29vZCc7CiAgICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gYPCf
jJkg55Sf5pWI5Lit77yIJHtlZmZTdGFydH3igJMke2VmZkVuZH3vvIlgOwogICAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIHdhcm4nOwogICAgICAg
ICAgICBiYWRnZS50ZXh0Q29udGVudCA9IGDlvoXlkb3kuK3vvIgke2VmZlN0YXJ0feKAkyR7ZWZm
RW5kfeeUn+aViO+8iWA7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIGlmIChoZWxwRWwp
IHsKICAgICAgICAgIGhlbHBFbC50ZXh0Q29udGVudCA9IGDpmLLorqHotLnlronlhajnvJPlhrLv
vJrlrqLmiLfnq6/mr482MOenkuiHquWKqOWQjOatpe+8jOacjeWKoeerr+WunumZheS6jiR7ZWZm
U3RhcnR95byA5ZCv55u06L+e44CBJHtlZmZFbmR95o+Q5YmNM+WIhumSn+WIh+Wbnue6r0lQdjbl
hY3mtYHvvIzpmLLmraIke3Jhd0VuZH3orqHotLnmgaLlpI3lkI7lgbfot5HmoKHlm63nvZHmtYHp
h4/jgILpppbmrKHljYfnuqflkI7or7forqnlt7Llr7zlhaXml6forqLpmIXnmoTlrqLmiLfnq6/n
grnkuIDmrKHjgIzliLfmlrDorqLpmIXjgI3vvIjmraTlkI7mr4/lpKnliLDngrnoh6rliqjliIfm
jaLvvInvvJvliIflm57ml7ZDbGFzaOS4jeS8muS4u+WKqOaWreW8gOW3suW7uueri+eahOaMgee7
rei/nuaOpe+8jOivt+WLv+i3qCR7cmF3RW5kfeaMguWNlei/nuaOpeebtOi/nuWkp+aWh+S7tuS4
i+i9veOAgmA7CiAgICAgICAgfQogICAgICB9CiAgICAgICQoJyNzZXQtbmlnaHQtZW5hYmxlZCcp
LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLm5pZ2h0RnJl
ZUVuYWJsZWQgPSAhc3RhdGUubmlnaHRGcmVlRW5hYmxlZDsKICAgICAgICBzdGF0ZS5uaWdodEZy
ZWVEaXJ0eSA9IHRydWU7CiAgICAgICAgc3luY05pZ2h0RnJlZVN3aXRjaCgpOwogICAgICAgIHN5
bmNOaWdodEZyZWVWaXN1YWxzKCk7CiAgICAgIH0pOwogICAgICAkKCcjc2V0LW5pZ2h0LXN0YXJ0
JykuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCAoKSA9PiB7CiAgICAgICAgc3RhdGUubmlnaHRG
cmVlRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNOaWdodEZyZWVWaXN1YWxzKCk7CiAgICAgIH0p
OwogICAgICAkKCcjc2V0LW5pZ2h0LWVuZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkg
PT4gewogICAgICAgIHN0YXRlLm5pZ2h0RnJlZURpcnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jTmln
aHRGcmVlVmlzdWFscygpOwogICAgICB9KTsKICAgICAgJCgnI25pZ2h0LXByZXNldHMnKS5hZGRF
dmVudExpc3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0
LmNsb3Nlc3QoJ2J1dHRvbltkYXRhLW5pZ2h0LXN0YXJ0XScpOwogICAgICAgIGlmICghYnRuKSBy
ZXR1cm47CiAgICAgICAgJCgnI3NldC1uaWdodC1zdGFydCcpLnZhbHVlID0gYnRuLmRhdGFzZXQu
bmlnaHRTdGFydDsKICAgICAgICAkKCcjc2V0LW5pZ2h0LWVuZCcpLnZhbHVlID0gYnRuLmRhdGFz
ZXQubmlnaHRFbmQ7CiAgICAgICAgc3RhdGUubmlnaHRGcmVlRGlydHkgPSB0cnVlOwogICAgICAg
IHN5bmNOaWdodEZyZWVWaXN1YWxzKCk7CiAgICAgIH0pOwogICAgICAkKCcjbmlnaHQtZnJlZS1m
b3JtJykuYWRkRXZlbnRMaXN0ZW5lcignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5w
cmV2ZW50RGVmYXVsdCgpOwogICAgICAgIGNvbnN0IHMgPSBub3JtYWxpemVIaG1tSW5wdXQoJCgn
I3NldC1uaWdodC1zdGFydCcpLnZhbHVlKTsKICAgICAgICBjb25zdCBlbmRWYWwgPSBub3JtYWxp
emVIaG1tSW5wdXQoJCgnI3NldC1uaWdodC1lbmQnKS52YWx1ZSk7CiAgICAgICAgaWYgKCFzIHx8
ICFlbmRWYWwpIHsKICAgICAgICAgIHRvYXN0KCfor7fmjIkyNOWwj+aXtuWItkhIOk1N5aGr5YaZ
6LW35q2i5pe26Ze077yI5L6L5aaCMDA6MDDkuI4wNTowMO+8iScsIHRydWUpOwogICAgICAgICAg
cmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBwcmV2aWV3ID0gY29tcHV0ZU5pZ2h0UHJl
dmlldyhzLCBlbmRWYWwpOwogICAgICAgIGlmICghcHJldmlldykgewogICAgICAgICAgdG9hc3Qo
J+WFjei0ueaXtuauteaAu+aXtumVv+mcgOWcqDEw5YiG6ZKf6IezMjPlsI/ml7Y1MOWIhumSn+S5
i+mXtO+8jOS4lOi1t+atouaXtumXtOS4jeiDveebuOWQjCcsIHRydWUpOwogICAgICAgICAgcmV0
dXJuOwogICAgICAgIH0KICAgICAgICAkKCcjc2V0LW5pZ2h0LXN0YXJ0JykudmFsdWUgPSBzOwog
ICAgICAgICQoJyNzZXQtbmlnaHQtZW5kJykudmFsdWUgPSBlbmRWYWw7CiAgICAgICAgY29uc3Qg
cmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy9zZXJ2ZXItcXVvdGEnLAogICAgICAgICAg
J1BBVENIJywKICAgICAgICAgIHsKICAgICAgICAgICAgbmlnaHRfZnJlZV9lbmFibGVkOiBzdGF0
ZS5uaWdodEZyZWVFbmFibGVkLAogICAgICAgICAgICBuaWdodF9mcmVlX3N0YXJ0OiBzLAogICAg
ICAgICAgICBuaWdodF9mcmVlX2VuZDogZW5kVmFsCiAgICAgICAgICB9LAogICAgICAgICAgc3Rh
dGUubmlnaHRGcmVlRW5hYmxlZAogICAgICAgICAgICA/IGDlpJzpl7TlhY3otLnnm7Tov57lt7Ll
vIDlkK/vvIjlrp7pmYXnlJ/mlYjnqpflj6MgJHtwcmV2aWV3LmVmZlN0YXJ0feKAkyR7cHJldmll
dy5lZmZFbmR977yJYAogICAgICAgICAgICA6ICflpJzpl7TlhY3otLnnm7Tov57orr7nva7lt7Lk
v53lrZjvvIjlvZPliY3lhbPpl63vvIknLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQo
JyNuaWdodC1zdWJtaXQnKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfkv53lrZjkuK3igKYn
CiAgICAgICAgICB9CiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSB7CiAgICAgICAgICBzdGF0
ZS5uaWdodEZyZWVEaXJ0eSA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICAvKiBT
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
