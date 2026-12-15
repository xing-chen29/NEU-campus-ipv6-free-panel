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
ICAgIHV0ZjhfbmFtZSA9ICLnp5HlrabkuIrnvZEiCiAgICBlbHNlOgogICAgICAgIGFzY2lpX25h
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
cGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddCiAgICAgICAgfQogICAgICB9OwoKICAg
ICAgbGV0IHRvYXN0VGltZXIgPSBudWxsOwoKICAgICAgLyogVGhlbWUgcGVyc2lzdGVuY2UgKi8K
ICAgICAgZnVuY3Rpb24gYXBwbHlUaGVtZSh0aGVtZSkgewogICAgICAgIGNvbnN0IGlzRGFyayA9
IHRoZW1lID09PSAnZGFyayc7CiAgICAgICAgaWYgKGlzRGFyaykgZG9jdW1lbnQuZG9jdW1lbnRF
bGVtZW50LnNldEF0dHJpYnV0ZSgnZGF0YS10aGVtZScsICdkYXJrJyk7CiAgICAgICAgZWxzZSBk
b2N1bWVudC5kb2N1bWVudEVsZW1lbnQucmVtb3ZlQXR0cmlidXRlKCdkYXRhLXRoZW1lJyk7CiAg
ICAgICAgJCgnI3RoZW1lLWJ0bicpLnRleHRDb250ZW50ID0gaXNEYXJrID8gJ+a1heiJsicgOiAn
5rex6ImyJzsKICAgICAgICB0cnkgeyBsb2NhbFN0b3JhZ2Uuc2V0SXRlbSgnc2JfYWRtaW5fdGhl
bWUnLCBpc0RhcmsgPyAnZGFyaycgOiAnbGlnaHQnKTsgfSBjYXRjaCAoXykge30KICAgICAgfQog
ICAgICB0cnkgewogICAgICAgIGFwcGx5VGhlbWUobG9jYWxTdG9yYWdlLmdldEl0ZW0oJ3NiX2Fk
bWluX3RoZW1lJykgPT09ICdkYXJrJyA/ICdkYXJrJyA6ICdsaWdodCcpOwogICAgICB9IGNhdGNo
IChfKSB7CiAgICAgICAgYXBwbHlUaGVtZSgnbGlnaHQnKTsKICAgICAgfQogICAgICAkKCcjdGhl
bWUtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3Qg
aXNEYXJrID0gZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LmdldEF0dHJpYnV0ZSgnZGF0YS10aGVt
ZScpID09PSAnZGFyayc7CiAgICAgICAgYXBwbHlUaGVtZShpc0RhcmsgPyAnbGlnaHQnIDogJ2Rh
cmsnKTsKICAgICAgfSk7CiAgICAgICQoJyNsb2dvdXQtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBhc3luYyAoKSA9PiB7CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGF3YWl0IHJlcXVl
c3QoJy9sb2dvdXQnLCB7IG1ldGhvZDogJ1BPU1QnLCBib2R5OiAne30nIH0pOwogICAgICAgICAg
dG9hc3QoJ+W3sumAgOWHuuW9k+WJjea1j+iniOWZqOS8muivnScpOwogICAgICAgICAgc2V0VGlt
ZW91dCgoKSA9PiBsb2NhdGlvbi5yZWxvYWQoKSwgNDAwKTsKICAgICAgICB9IGNhdGNoIChlcnIp
IHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICB9CiAgICAgIH0p
OwoKICAgICAgLyogVGFiIG5hdmlnYXRpb24gKi8KICAgICAgZnVuY3Rpb24gc3dpdGNoVGFiKHRh
YklkKSB7CiAgICAgICAgc3RhdGUuYWN0aXZlVGFiID0gdGFiSWQ7CiAgICAgICAgJCQoJy5waWxs
LXRhYicpLmZvckVhY2goYnRuID0+IGJ0bi5jbGFzc0xpc3QudG9nZ2xlKCdhY3RpdmUnLCBidG4u
ZGF0YXNldC50YWIgPT09IHRhYklkKSk7CiAgICAgICAgJCQoJy52aWV3JykuZm9yRWFjaCh2aWV3
ID0+IHZpZXcuY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgdmlldy5pZCA9PT0gYHRhYi0ke3Rh
YklkfWApKTsKICAgICAgICBpZiAodGFiSWQgPT09ICdydWxlcycpIHsKICAgICAgICAgIGlmICgh
c3RhdGUuZHJMb2FkZWQpIGxvYWREaXJlY3RSdWxlcygpOwogICAgICAgICAgZWxzZSByZW5kZXJE
aXJlY3RSdWxlcygpOwogICAgICAgIH0KICAgICAgfQogICAgICAkJCgnLnBpbGwtdGFiJykuZm9y
RWFjaChidG4gPT4gYnRuLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gc3dpdGNoVGFi
KGJ0bi5kYXRhc2V0LnRhYikpKTsKICAgICAgJCgnI2dvdG8tc2V0dGluZ3MtYnRuJykuYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiBzd2l0Y2hUYWIoJ3NldHRpbmdzJykpOwoKICAgICAg
LyogSGVscGVycyAqLwogICAgICBjb25zdCBlc2NhcGVIdG1sID0gdmFsID0+IFN0cmluZyh2YWwg
Pz8gJycpLnJlcGxhY2UoL1smPD4iJ10vZywgY2ggPT4gKAogICAgICAgIHsgJyYnOiAnJmFtcDsn
LCAnPCc6ICcmbHQ7JywgJz4nOiAnJmd0OycsICciJzogJyZxdW90OycsICInIjogJyYjMzk7JyB9
W2NoXQogICAgICApKTsKCiAgICAgIGZ1bmN0aW9uIGZvcm1hdEJ5dGVzKHZhbCkgewogICAgICAg
IGNvbnN0IGJ5dGVzID0gTnVtYmVyKHZhbCB8fCAwKTsKICAgICAgICBjb25zdCB1bml0cyA9IFsn
QicsICdLQicsICdNQicsICdHQicsICdUQiddOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRl
KGJ5dGVzKSB8fCBieXRlcyA8PSAwKSByZXR1cm4gJzAgQic7CiAgICAgICAgY29uc3QgaWR4ID0g
TWF0aC5taW4oTWF0aC5mbG9vcihNYXRoLmxvZyhieXRlcykgLyBNYXRoLmxvZygxMDI0KSksIHVu
aXRzLmxlbmd0aCAtIDEpOwogICAgICAgIHJldHVybiBgJHsoYnl0ZXMgLyAoMTAyNCAqKiBpZHgp
KS50b0ZpeGVkKGlkeCA8IDMgPyAxIDogMil9ICR7dW5pdHNbaWR4XX1gOwogICAgICB9CgogICAg
ICBmdW5jdGlvbiBmb3JtYXRTcGVlZCh2YWwpIHsKICAgICAgICBpZiAodmFsID09PSBudWxsIHx8
IHZhbCA9PT0gdW5kZWZpbmVkKSByZXR1cm4gJ+KAlCc7CiAgICAgICAgY29uc3QgYnBzID0gTnVt
YmVyKHZhbCk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUoYnBzKSB8fCBicHMgPCAwKSBy
ZXR1cm4gJ+KAlCc7CiAgICAgICAgaWYgKGJwcyA8IDEwMjQpIHJldHVybiBgJHtNYXRoLnJvdW5k
KGJwcyl9IEIvc2A7CiAgICAgICAgcmV0dXJuIGAke2Zvcm1hdEJ5dGVzKGJwcyl9L3NgOwogICAg
ICB9CgogICAgICBmdW5jdGlvbiBnZXRUb2RheUNuKCkgewogICAgICAgIGlmIChzdGF0ZS50b2Rh
eUNuICYmIC9eXGR7NH0tXGR7Mn0tXGR7Mn0kLy50ZXN0KHN0YXRlLnRvZGF5Q24pKSByZXR1cm4g
c3RhdGUudG9kYXlDbjsKICAgICAgICByZXR1cm4gbmV3IERhdGUoRGF0ZS5ub3coKSArIDggKiAz
NjAwICogMTAwMCkudG9JU09TdHJpbmcoKS5zbGljZSgwLCAxMCk7CiAgICAgIH0KCiAgICAgIGZ1
bmN0aW9uIHBhcnNlWW1kVXRjKHN0cikgewogICAgICAgIGNvbnN0IG0gPSAvXihcZHs0fSktKFxk
ezJ9KS0oXGR7Mn0pJC8uZXhlYyhzdHIgfHwgJycpOwogICAgICAgIGlmICghbSkgcmV0dXJuIG51
bGw7CiAgICAgICAgcmV0dXJuIERhdGUuVVRDKE51bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pIC0g
MSwgTnVtYmVyKG1bM10pKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZXhwaXJ5QmFkZ2VIdG1s
KHVzZXIpIHsKICAgICAgICBpZiAodXNlci5pc19hZG1pbiB8fCAhdXNlci5leHBpcmVzX2F0KSBy
ZXR1cm4gJyc7CiAgICAgICAgY29uc3QgZXhwTXMgPSBwYXJzZVltZFV0Yyh1c2VyLmV4cGlyZXNf
YXQpOwogICAgICAgIGNvbnN0IHRvZGF5TXMgPSBwYXJzZVltZFV0YyhnZXRUb2RheUNuKCkpOwog
ICAgICAgIGlmIChleHBNcyA9PT0gbnVsbCB8fCB0b2RheU1zID09PSBudWxsKSB7CiAgICAgICAg
ICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSI+5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4
cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIH0KICAgICAgICBjb25zdCBkYXlzID0gTWF0aC5y
b3VuZCgoZXhwTXMgLSB0b2RheU1zKSAvIDg2NDAwMDAwKTsKICAgICAgICBpZiAoZGF5cyA8IDAp
IHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIGRhbmdlciI+5bey6L+H5pyfICR7ZXNjYXBlSHRt
bCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICAgIGlmIChkYXlzID09PSAwKSByZXR1
cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3YXJuIj7ku4rml6XliLDmnJ8gJHtlc2NhcGVIdG1sKHVz
ZXIuZXhwaXJlc19hdCl9PC9zcGFuPmA7CiAgICAgICAgaWYgKGRheXMgPD0gNykgcmV0dXJuIGA8
c3BhbiBjbGFzcz0iYmFkZ2Ugd2FybiI+JHtlc2NhcGVIdG1sKHVzZXIuZXhwaXJlc19hdCl9IMK3
IOWJqSR7ZGF5c33lpKk8L3NwYW4+YDsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRn
ZSI+5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfTwvc3Bhbj5gOwogICAgICB9
CgogICAgICBmdW5jdGlvbiBzdGF0dXNCYWRnZUh0bWwodXNlcikgewogICAgICAgIGlmICh1c2Vy
LmVuYWJsZWQpIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIGdvb2QiPuWQr+eUqOS4rTwvc3Bh
bj4nOwogICAgICAgIGNvbnN0IHJlYXNvbk1hcCA9IHsgbWFudWFsOiAn5omL5Yqo5YGc55SoJywg
cXVvdGE6ICfotoXpop3lgZznlKgnLCBleHBpcmVkOiAn5Yiw5pyf5YGc55SoJyB9OwogICAgICAg
IGNvbnN0IGxhYmVsID0gcmVhc29uTWFwW3VzZXIuZGlzYWJsZWRfcmVhc29uXSB8fCAn5bey5YGc
55SoJzsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSBkYW5nZXIiPiR7bGFiZWx9
PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIG1vZGVCYWRnZUh0bWwodXNlcikgewog
ICAgICAgIGlmICh1c2VyLnN1Yl9tb2RlID09PSAnbm9ybWFsJykgcmV0dXJuICc8c3BhbiBjbGFz
cz0iYmFkZ2UgbW9kZS1ub3JtYWwiPuenkeWtpuS4iue9kTwvc3Bhbj4nOwogICAgICAgIHJldHVy
biAnPHNwYW4gY2xhc3M9ImJhZGdlIG1vZGUtY2FtcHVzIj7moKHlm63lhY3mtYE8L3NwYW4+JzsK
ICAgICAgfQoKICAgICAgZnVuY3Rpb24gcHJpb3JpdHlCYWRnZUh0bWwodXNlcikgewogICAgICAg
IGlmICh1c2VyLnByaW9yaXR5ID09PSAndmlwJykgewogICAgICAgICAgcmV0dXJuICc8c3BhbiBj
bGFzcz0iYmFkZ2UgcHJpby12aXAiIHRpdGxlPSLpq5jnuqfkvJjlhYjnuqfvvIhwcmlvIDHvvIki
PuKaoTwvc3Bhbj4nOwogICAgICAgIH0KICAgICAgICByZXR1cm4gJyc7CiAgICAgIH0KCiAgICAg
IGZ1bmN0aW9uIHNwZWVkQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBjb25zdCBkb3duID0gTnVt
YmVyKHVzZXIuZG93bl9tYnBzIHx8IDApOwogICAgICAgIGNvbnN0IHVwID0gTnVtYmVyKHVzZXIu
dXBfbWJwcyB8fCAwKTsKICAgICAgICBpZiAoZG93biA8PSAwICYmIHVwIDw9IDApIHJldHVybiAn
JzsKICAgICAgICBjb25zdCBwYXJ0cyA9IFtdOwogICAgICAgIGlmIChkb3duID4gMCkgcGFydHMu
cHVzaChg4oaTJHtkb3dufU1gKTsKICAgICAgICBpZiAodXAgPiAwKSBwYXJ0cy5wdXNoKGDihpEk
e3VwfU1gKTsKICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJiYWRnZSB3YXJuIiB0aXRsZT0i
572R6YCf5LiK6ZmQ77yITWJwc++8iSI+JHtwYXJ0cy5qb2luKCcgJyl9PC9zcGFuPmA7CiAgICAg
IH0KCiAgICAgIGZ1bmN0aW9uIGlwQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBjb25zdCBpcHMg
PSBBcnJheS5pc0FycmF5KHVzZXIuYXNzaWduZWRfaXBzKSA/IHVzZXIuYXNzaWduZWRfaXBzIDog
W107CiAgICAgICAgaWYgKCFpcHMubGVuZ3RoKSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgdGl0
bGUgPSBlc2NhcGVIdG1sKGDlt7Lnu5HlrpogSVDvvJoke2lwcy5qb2luKCcsICcpfWApOwogICAg
ICAgIHJldHVybiBgPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCIgdGl0bGU9IiR7dGl0bGV9Ij5J
UOWIhumFjcOXJHtpcHMubGVuZ3RofTwvc3Bhbj5gOwogICAgICB9CgogICAgICBmdW5jdGlvbiBy
ZW5kZXJJcFBpY2tlcihjb250YWluZXIsIHNlbGVjdGVkSXBzKSB7CiAgICAgICAgaWYgKCFjb250
YWluZXIpIHJldHVybjsKICAgICAgICBjb25zdCBzZWxlY3RlZFNldCA9IG5ldyBTZXQoQXJyYXku
aXNBcnJheShzZWxlY3RlZElwcykgPyBzZWxlY3RlZElwcyA6IFtdKTsKICAgICAgICBjb25zdCBs
aXN0ID0gW107CiAgICAgICAgY29uc3Qgc2VlbiA9IG5ldyBTZXQoKTsKICAgICAgICAoc3RhdGUu
YXZhaWxhYmxlSXBzIHx8IFtdKS5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgaWYgKGl0ZW0g
JiYgaXRlbS5pcCAmJiAhc2Vlbi5oYXMoaXRlbS5pcCkpIHsKICAgICAgICAgICAgc2Vlbi5hZGQo
aXRlbS5pcCk7CiAgICAgICAgICAgIGxpc3QucHVzaCh7IGlwOiBpdGVtLmlwLCBmYW1pbHk6IGl0
ZW0uZmFtaWx5ID09PSAnaXB2NicgPyAnaXB2NicgOiAnaXB2NCcgfSk7CiAgICAgICAgICB9CiAg
ICAgICAgfSk7CiAgICAgICAgc2VsZWN0ZWRTZXQuZm9yRWFjaChpcCA9PiB7CiAgICAgICAgICBp
ZiAoIXNlZW4uaGFzKGlwKSkgewogICAgICAgICAgICBzZWVuLmFkZChpcCk7CiAgICAgICAgICAg
IGxpc3QucHVzaCh7IGlwLCBmYW1pbHk6IGlwLmluY2x1ZGVzKCc6JykgPyAnaXB2NicgOiAnaXB2
NCcgfSk7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgICAgaWYgKCFsaXN0Lmxlbmd0aCkg
ewogICAgICAgICAgY29udGFpbmVyLmlubmVySFRNTCA9ICc8ZGl2IGNsYXNzPSJpcC1lbXB0eSI+
5pyq5qOA5rWL5Yiw5Y+v55So5YWs572RIElQ77yM5bCG5L2/55So6buY6K6k5YWo6YOo6IqC54K5
PC9kaXY+JzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29udGFpbmVyLmlu
bmVySFRNTCA9IGxpc3QubWFwKGl0ZW0gPT4gewogICAgICAgICAgY29uc3QgY2hlY2tlZCA9IHNl
bGVjdGVkU2V0LmhhcyhpdGVtLmlwKSA/ICcgY2hlY2tlZCcgOiAnJzsKICAgICAgICAgIGNvbnN0
IGZhbUNsYXNzID0gaXRlbS5mYW1pbHkgPT09ICdpcHY2JyA/ICdpcC1mYW0gdjYnIDogJ2lwLWZh
bSc7CiAgICAgICAgICBjb25zdCBmYW1MYWJlbCA9IGl0ZW0uZmFtaWx5ID09PSAnaXB2NicgPyAn
SVB2NicgOiAnSVB2NCc7CiAgICAgICAgICByZXR1cm4gYDxsYWJlbCBjbGFzcz0iaXAtcGljay1p
dGVtIj48aW5wdXQgdHlwZT0iY2hlY2tib3giIHZhbHVlPSIke2VzY2FwZUh0bWwoaXRlbS5pcCl9
IiR7Y2hlY2tlZH0+PHNwYW4gY2xhc3M9IiR7ZmFtQ2xhc3N9Ij4ke2ZhbUxhYmVsfTwvc3Bhbj48
c3BhbiBjbGFzcz0iaXAtYWRkciI+JHtlc2NhcGVIdG1sKGl0ZW0uaXApfTwvc3Bhbj48L2xhYmVs
PmA7CiAgICAgICAgfSkuam9pbignJyk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJlYWRJcFBp
Y2tlcihjb250YWluZXIpIHsKICAgICAgICBpZiAoIWNvbnRhaW5lcikgcmV0dXJuIFtdOwogICAg
ICAgIHJldHVybiBBcnJheS5mcm9tKGNvbnRhaW5lci5xdWVyeVNlbGVjdG9yQWxsKCdpbnB1dFt0
eXBlPSJjaGVja2JveCJdOmNoZWNrZWQnKSkubWFwKGVsID0+IGVsLnZhbHVlKTsKICAgICAgfQoK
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
VyAtIDEwKQogICAgICAgICAgOiBNYXRoLm1heCg0LCBNYXRoLm1pbih3cmFwUmVjdC53aWR0aCAt
IHRpcFcgLSA0LCBhcHByb3hYICsgMTApKTsKICAgICAgICB0aXAuc3R5bGUubGVmdCA9IGAke01h
dGgucm91bmQobGVmdCl9cHhgOwogICAgICB9KTsKCiAgICAgICQoJyNoaXN0LXN2ZycpLmFkZEV2
ZW50TGlzdGVuZXIoJ21vdXNlbGVhdmUnLCAoKSA9PiB7CiAgICAgICAgJCgnI2hpc3QtdG9vbHRp
cCcpLmNsYXNzTGlzdC5yZW1vdmUoJ3Nob3cnKTsKICAgICAgICAkJCgnI2hpc3Qtc3ZnIC5oaXN0
LWJhci5hY3RpdmUnKS5mb3JFYWNoKGIgPT4gYi5jbGFzc0xpc3QucmVtb3ZlKCdhY3RpdmUnKSk7
CiAgICAgIH0pOwoKICAgICAgZHJhd1dhdmUoKTsKCiAgICAgIC8qIFVwZGF0ZSBkeW5hbWljIG1l
dHJpY3MgaW5zaWRlIGV4aXN0aW5nIGNhcmQvcm93ICovCiAgICAgIGZ1bmN0aW9uIHVwZGF0ZU5l
dEJhZGdlKGNvbnRhaW5lciwgdXNlcikgewogICAgICAgIGNvbnN0IGVsID0gY29udGFpbmVyLnF1
ZXJ5U2VsZWN0b3IoJ1tkYXRhLWZpZWxkPSJuZXQtYmFkZ2UiXScpOwogICAgICAgIGlmICghZWwp
IHJldHVybjsKICAgICAgICBjb25zdCBzdGFjayA9IHVzZXIuYWNjZXNzX3N0YWNrIHx8ICdpZGxl
JzsKICAgICAgICBjb25zdCBsYXN0ID0gdXNlci5sYXN0X2FjY2Vzc19zdGFjayB8fCAnJzsKICAg
ICAgICBjb25zdCBrZXkgPSBgJHtzdGFja306JHtsYXN0fWA7CiAgICAgICAgaWYgKGVsLmRhdGFz
ZXQubmV0S2V5ID09PSBrZXkpIHJldHVybjsKICAgICAgICBlbC5kYXRhc2V0Lm5ldEtleSA9IGtl
eTsKICAgICAgICBpZiAoc3RhY2sgPT09ICdpcHY2JykgewogICAgICAgICAgZWwuY2xhc3NOYW1l
ID0gJ25ldC1iYWRnZSBuZXQtdjYnOwogICAgICAgICAgZWwudGV4dENvbnRlbnQgPSAnSVB2Nic7
CiAgICAgICAgICBlbC50aXRsZSA9ICflvZPliY3pgJrov4cgSVB2NiDmjqXlhaUnOwogICAgICAg
IH0gZWxzZSBpZiAoc3RhY2sgPT09ICdpcHY0JykgewogICAgICAgICAgZWwuY2xhc3NOYW1lID0g
J25ldC1iYWRnZSBuZXQtdjQnOwogICAgICAgICAgZWwudGV4dENvbnRlbnQgPSAnSVB2NCc7CiAg
ICAgICAgICBlbC50aXRsZSA9ICflvZPliY3pgJrov4cgSVB2NCDmjqXlhaUnOwogICAgICAgIH0g
ZWxzZSBpZiAoc3RhY2sgPT09ICdkdWFsJykgewogICAgICAgICAgZWwuY2xhc3NOYW1lID0gJ25l
dC1iYWRnZSBuZXQtZHVhbCc7CiAgICAgICAgICBlbC50ZXh0Q29udGVudCA9ICflj4zmoIggdjQr
djYnOwogICAgICAgICAgZWwudGl0bGUgPSAn5b2T5YmN5ZCM5pe25a2Y5ZyoIElQdjQg5LiOIElQ
djYg5rWB6YePJzsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgY29uc3QgbGFzdE1hcCA9IHsg
aXB2NjogJ0lQdjYnLCBpcHY0OiAnSVB2NCcsIGR1YWw6ICflj4zmoIgnIH07CiAgICAgICAgICBl
bC5jbGFzc05hbWUgPSAnbmV0LWJhZGdlIG5ldC1pZGxlJzsKICAgICAgICAgIGVsLnRleHRDb250
ZW50ID0gJ+epuumXsic7CiAgICAgICAgICBlbC50aXRsZSA9IGDotoXov4cgNjAg56eS5peg5rWB
6YePIMK3IOS4iuasoeaOpeWFpe+8miR7bGFzdE1hcFtsYXN0XSB8fCAn5pqC5peg6K6w5b2VJ31g
OwogICAgICAgIH0KICAgICAgfQoKICAgICAgZnVuY3Rpb24gZmlsbFVzZXJOb2RlKGNvbnRhaW5l
ciwgdXNlcikgewogICAgICAgIGNvbnN0IHEgPSBxdW90YVBhcnRzKHVzZXIpOwogICAgICAgIGNv
bnN0IHNldFR4dCA9IChmaWVsZCwgdmFsKSA9PiB7CiAgICAgICAgICBjb25zdCBlbCA9IGNvbnRh
aW5lci5xdWVyeVNlbGVjdG9yKGBbZGF0YS1maWVsZD0iJHtmaWVsZH0iXWApOwogICAgICAgICAg
aWYgKGVsKSBlbC50ZXh0Q29udGVudCA9IHZhbDsKICAgICAgICB9OwogICAgICAgIHVwZGF0ZU5l
dEJhZGdlKGNvbnRhaW5lciwgdXNlcik7CiAgICAgICAgc2V0VHh0KCdzcGVlZCcsIGZvcm1hdFNw
ZWVkKHVzZXIuc3BlZWRfYnBzKSk7CiAgICAgICAgc2V0VHh0KCd1cGxvYWQnLCBmb3JtYXRCeXRl
cyh1c2VyLnVwbG9hZF9ieXRlcykpOwogICAgICAgIHNldFR4dCgnZG93bmxvYWQnLCBmb3JtYXRC
eXRlcyh1c2VyLmRvd25sb2FkX2J5dGVzKSk7CiAgICAgICAgc2V0VHh0KCd1cGRvd24nLCBgJHtm
b3JtYXRCeXRlcyh1c2VyLnVwbG9hZF9ieXRlcyl9IC8gJHtmb3JtYXRCeXRlcyh1c2VyLmRvd25s
b2FkX2J5dGVzKX1gKTsKICAgICAgICBzZXRUeHQoJ3VzZWQnLCBmb3JtYXRCeXRlcyh1c2VyLnVz
ZWRfYnl0ZXMpKTsKICAgICAgICBzZXRUeHQoJ3F1b3RhLWxlZnQnLCB1c2VyLnVzZXNfc2VydmVy
X3F1b3RhCiAgICAgICAgICA/IGDlhbHkuqvmsaDlt7LnlKggJHtmb3JtYXRCeXRlcyhxLnVzZWQp
fWAKICAgICAgICAgIDogYOacrOaciOW3sueUqCAke2Zvcm1hdEJ5dGVzKHEudXNlZCl9YCk7CiAg
ICAgICAgc2V0VHh0KCdxdW90YS1yaWdodCcsIHVzZXIudXNlc19zZXJ2ZXJfcXVvdGEKICAgICAg
ICAgID8gYOWFseS6qyAke2Zvcm1hdEJ5dGVzKHEudG90YWwpfSDCtyDliankvZkgJHtmb3JtYXRC
eXRlcyh1c2VyLmRpc3BsYXlfcmVtYWluaW5nX2J5dGVzKX1gCiAgICAgICAgICA6IGDpmZDpop0g
JHtmb3JtYXRCeXRlcyhxLnRvdGFsKX0gwrcg5Ymp5L2ZICR7Zm9ybWF0Qnl0ZXModXNlci5kaXNw
bGF5X3JlbWFpbmluZ19ieXRlcyl9YCk7CiAgICAgICAgc2V0VHh0KCd0LXF1b3RhLXVzZWQnLCBm
b3JtYXRCeXRlcyhxLnVzZWQpKTsKICAgICAgICBzZXRUeHQoJ3QtcXVvdGEtdG90YWwnLCBmb3Jt
YXRCeXRlcyhxLnRvdGFsKSk7CiAgICAgICAgc2V0VHh0KCd0LXF1b3RhLXN1YicsIGAke3VzZXIu
dXNlc19zZXJ2ZXJfcXVvdGEgPyAn5YWx5Lqr5pyN5Yqh5Zmo5pyI5rWB6YePJyA6ICfkuKrkurrp
mZDpop0nfSDCtyDlj6/nlKggJHtmb3JtYXRCeXRlcyh1c2VyLmRpc3BsYXlfcmVtYWluaW5nX2J5
dGVzKX1gKTsKICAgICAgICBjb25zdCBiYXIgPSBjb250YWluZXIucXVlcnlTZWxlY3RvcignW2Rh
dGEtZmllbGQ9ImJhciJdJyk7CiAgICAgICAgaWYgKGJhcikgewogICAgICAgICAgYmFyLnN0eWxl
LndpZHRoID0gYCR7cS5wY3QudG9GaXhlZCgyKX0lYDsKICAgICAgICAgIGJhci5jbGFzc05hbWUg
PSBgYmFyJHtxLmxldmVsID8gJyAnICsgcS5sZXZlbCA6ICcnfWA7CiAgICAgICAgfQogICAgICB9
CgogICAgICBmdW5jdGlvbiByZW5kZXJVc2VycygpIHsKICAgICAgICBjb25zdCBhbGxVc2VycyA9
IHN0YXRlLnVzZXJzOwogICAgICAgIGNvbnN0IGFkbWluVXNlciA9IGFsbFVzZXJzLmZpbmQodSA9
PiB1LmlzX2FkbWluKTsKICAgICAgICBpZiAoYWRtaW5Vc2VyKSB7CiAgICAgICAgICBjb25zdCBp
bml0aWFsID0gZXNjYXBlSHRtbCgoYWRtaW5Vc2VyLnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwg
MSkudG9VcHBlckNhc2UoKSk7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwoYWRt
aW5Vc2VyLnVzZXJuYW1lKTsKICAgICAgICAgIGNvbnN0IGFkbWluVGl0bGUgPSBhZG1pblVzZXIu
bm90ZSB8fCAn566h55CG5ZGYJzsKICAgICAgICAgIGNvbnN0IHByaW1hcnlUaXRsZSA9IGVzY2Fw
ZUh0bWwoYWRtaW5UaXRsZSk7CiAgICAgICAgICBjb25zdCBzZWNvbmRhcnlMaW5lID0gYCR7dW5h
bWV9IMK3ICR7ZXNjYXBlSHRtbChwb3J0c1RleHQoYWRtaW5Vc2VyKSl9YDsKICAgICAgICAgIGFk
bWluWm9uZS5zdHlsZS5kaXNwbGF5ID0gJ2Jsb2NrJzsKICAgICAgICAgIGFkbWluWm9uZS5pbm5l
ckhUTUwgPSBgPGFydGljbGUgY2xhc3M9ImFkbWluLWNhcmQiIGRhdGEtYWRtaW4tdXNlcj0iJHt1
bmFtZX0iPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJhZG1pbi1jYXJkLWhlYWQiPgogICAgICAg
ICAgICAgIDxkaXYgY2xhc3M9ImFkbWluLWNhcmQtdGl0bGUiPjxzcGFuPueuoeeQhuWRmOmdouad
vzwvc3Bhbj48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LWJhZGdlcyI+CiAgICAg
ICAgICAgICAgICA8c3BhbiBjbGFzcz0ibmV0LWJhZGdlIG5ldC1pZGxlIiBkYXRhLWZpZWxkPSJu
ZXQtYmFkZ2UiPuepuumXsjwvc3Bhbj4KICAgICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRn
ZSBwcmlvLWFkbWluIiB0aXRsZT0i5pyA6auY5LyY5YWI57qn77yIcHJpbyAw77yJIj7wn5GRPC9z
cGFuPgogICAgICAgICAgICAgICAgJHttb2RlQmFkZ2VIdG1sKGFkbWluVXNlcil9CiAgICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJh
ZG1pbi1jYXJkLW1haW4iPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtaWQiPgogICAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyIGFkbSI+JHtpbml0aWFsfTwvZGl2PgogICAgICAg
ICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgICAgICA8ZGl2
IGNsYXNzPSJ1LW5hbWUtcm93Ij4KICAgICAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0idS1u
YW1lIj4ke3ByaW1hcnlUaXRsZX08L3NwYW4+CiAgICAgICAgICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ1LXBvcnRzIj4ke3NlY29uZGFyeUxpbmV9PC9kaXY+
CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJhZG1pbi1tZXRyaWNzIj4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9
ImFkbWluLXN0YXRzIj4KICAgICAgICAgICAgICAgICAgPGRpdj48c3Bhbj7lrp7ml7bpgJ/luqY8
L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJzcGVlZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAg
ICAgICAgICAgICAgIDxkaXY+PHNwYW4+5LiK5LygPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0i
dXBsb2FkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdj48c3Bhbj7k
uIvovb08L3NwYW4+PHN0cm9uZyBkYXRhLWZpZWxkPSJkb3dubG9hZCI+4oCUPC9zdHJvbmc+PC9k
aXY+CiAgICAgICAgICAgICAgICAgIDxkaXY+PHNwYW4+5pys5pyI5bey55SoPC9zcGFuPjxzdHJv
bmcgZGF0YS1maWVsZD0idXNlZCI+4oCUPC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9
InYtbGFiZWwiIHN0eWxlPSJmb250LXNpemU6MTFweCI+CiAgICAgICAgICAgICAgICAgICAgPHNw
YW4gZGF0YS1maWVsZD0icXVvdGEtbGVmdCI+PC9zcGFuPgogICAgICAgICAgICAgICAgICAgIDxz
cGFuIGRhdGEtZmllbGQ9InF1b3RhLXJpZ2h0Ij48L3NwYW4+CiAgICAgICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo0
cHggMCAwO2hlaWdodDo1cHgiPjxkaXYgY2xhc3M9ImJhciIgZGF0YS1maWVsZD0iYmFyIiBzdHls
ZT0id2lkdGg6MCUiPjwvZGl2PjwvZGl2PgogICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYWRtaW4tYWN0aW9ucyI+CiAg
ICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1h
Y3Rpb249ImNvcHkiIGRhdGEtdXNlcj0iJHt1bmFtZX0iPuWkjeWItuiuoumYhTwvYnV0dG9uPgog
ICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIHByaW1hcnkiIHR5cGU9ImJ1dHRv
biIgZGF0YS1hY3Rpb249Im1hbmFnZSIgZGF0YS11c2VyPSIke3VuYW1lfSI+566h55CG5ZGY6K6+
572uPC9idXR0b24+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgPC9hcnRpY2xlPmA7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGFkbWluWm9uZS5z
dHlsZS5kaXNwbGF5ID0gJ25vbmUnOwogICAgICAgICAgYWRtaW5ab25lLmlubmVySFRNTCA9ICcn
OwogICAgICAgIH0KCiAgICAgICAgY29uc3Qgbm9ybWFsVXNlcnMgPSBhbGxVc2VycwogICAgICAg
ICAgLmZpbHRlcih1ID0+ICF1LmlzX2FkbWluKQogICAgICAgICAgLm1hcCgodSwgaWR4KSA9PiAo
eyB1LCBpZHggfSkpCiAgICAgICAgICAuc29ydCgoYSwgYikgPT4gewogICAgICAgICAgICBjb25z
dCBwYSA9IGEudS5wcmlvcml0eSA9PT0gJ3ZpcCcgPyAwIDogMTsKICAgICAgICAgICAgY29uc3Qg
cGIgPSBiLnUucHJpb3JpdHkgPT09ICd2aXAnID8gMCA6IDE7CiAgICAgICAgICAgIHJldHVybiBw
YSAhPT0gcGIgPyBwYSAtIHBiIDogYS5pZHggLSBiLmlkeDsKICAgICAgICAgIH0pCiAgICAgICAg
ICAubWFwKHggPT4geC51KTsKCiAgICAgICAgY29uc3QgZmlsdGVyZWQgPSBzdGF0ZS5wcmlvcml0
eUZpbHRlciA9PT0gJ2FsbCcKICAgICAgICAgID8gbm9ybWFsVXNlcnMKICAgICAgICAgIDogbm9y
bWFsVXNlcnMuZmlsdGVyKHUgPT4gKHUucHJpb3JpdHkgPT09ICd2aXAnID8gJ3ZpcCcgOiAnc3Rh
bmRhcmQnKSA9PT0gc3RhdGUucHJpb3JpdHlGaWx0ZXIpOwoKICAgICAgICAkKCcjdXNlcnMtdGl0
bGUnKS50ZXh0Q29udGVudCA9ICfnlKjmiLfpnaLmnb8nOwoKICAgICAgICBpZiAoIW5vcm1hbFVz
ZXJzLmxlbmd0aCkgewogICAgICAgICAgY2FyZHNCb3guaW5uZXJIVE1MID0gJzxkaXYgY2xhc3M9
ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAtMSI+5pqC5peg5pmu6YCa55So5oi3
77yM54K55Ye75Y+z5LiK6KeS44CM77yLIOaWsOW7uueUqOaIt+OAjeW8gOWni+a3u+WKoDwvZGl2
Pic7CiAgICAgICAgICB0YWJsZUJvZHkuaW5uZXJIVE1MID0gJzx0cj48dGQgY29sc3Bhbj0iOSIg
c3R5bGU9InRleHQtYWxpZ246Y2VudGVyO2NvbG9yOnZhcigtLW11dGVkKTtwYWRkaW5nOjQwcHgi
PuaaguaXoOaZrumAmueUqOaItzwvdGQ+PC90cj4nOwogICAgICAgICAgcmV0dXJuOwogICAgICAg
IH0KICAgICAgICBpZiAoIWZpbHRlcmVkLmxlbmd0aCkgewogICAgICAgICAgY2FyZHNCb3guaW5u
ZXJIVE1MID0gJzxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAt
MSI+5b2T5YmN5LyY5YWI57qn562b6YCJ5p2h5Lu25LiL5pqC5peg55So5oi3PC9kaXY+JzsKICAg
ICAgICAgIHRhYmxlQm9keS5pbm5lckhUTUwgPSAnPHRyPjx0ZCBjb2xzcGFuPSI5IiBzdHlsZT0i
dGV4dC1hbGlnbjpjZW50ZXI7Y29sb3I6dmFyKC0tbXV0ZWQpO3BhZGRpbmc6NDBweCI+5b2T5YmN
5LyY5YWI57qn562b6YCJ5p2h5Lu25LiL5pqC5peg55So5oi3PC90ZD48L3RyPic7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjYXJkc0JveC5pbm5lckhUTUwgPSBmaWx0ZXJl
ZC5tYXAodSA9PiB7CiAgICAgICAgICBjb25zdCBpbml0aWFsID0gZXNjYXBlSHRtbCgodS51c2Vy
bmFtZSB8fCAnPycpLnNsaWNlKDAsIDEpLnRvVXBwZXJDYXNlKCkpOwogICAgICAgICAgY29uc3Qg
dW5hbWUgPSBlc2NhcGVIdG1sKHUudXNlcm5hbWUpOwogICAgICAgICAgY29uc3QgaGFzTm90ZSA9
IEJvb2xlYW4odS5ub3RlKTsKICAgICAgICAgIGNvbnN0IHByaW1hcnlUaXRsZSA9IGhhc05vdGUg
PyBlc2NhcGVIdG1sKHUubm90ZSkgOiB1bmFtZTsKICAgICAgICAgIGNvbnN0IHNlY29uZGFyeUxp
bmUgPSBoYXNOb3RlCiAgICAgICAgICAgID8gYCR7dW5hbWV9IMK3ICR7ZXNjYXBlSHRtbChwb3J0
c1RleHQodSkpfWAKICAgICAgICAgICAgOiBlc2NhcGVIdG1sKHBvcnRzVGV4dCh1KSk7CiAgICAg
ICAgICByZXR1cm4gYDxhcnRpY2xlIGNsYXNzPSJ1LWNhcmQke3UuZW5hYmxlZCA/ICcnIDogJyBp
cy1kaXNhYmxlZCd9IiBkYXRhLWNhcmQtdXNlcj0iJHt1bmFtZX0iPgogICAgICAgICAgICA8ZGl2
IGNsYXNzPSJ1LXRvcCI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idS1pZCI+CiAgICAgICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIiPiR7aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAg
ICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICAgICAgPGRpdiBjbGFz
cz0idS1uYW1lLXJvdyI+CiAgICAgICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9InUtbmFtZSI+
JHtwcmltYXJ5VGl0bGV9PC9zcGFuPgogICAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgICAgICAgPGRpdiBjbGFzcz0idS1wb3J0cyI+JHtzZWNvbmRhcnlMaW5lfTwvZGl2PgogICAg
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRp
diBjbGFzcz0idS1iYWRnZXMiPgogICAgICAgICAgICAgICAgPHNwYW4gY2xhc3M9Im5ldC1iYWRn
ZSBuZXQtaWRsZSIgZGF0YS1maWVsZD0ibmV0LWJhZGdlIj7nqbrpl7I8L3NwYW4+CiAgICAgICAg
ICAgICAgICAke3ByaW9yaXR5QmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHtzdGF0dXNC
YWRnZUh0bWwodSl9CiAgICAgICAgICAgICAgICAke21vZGVCYWRnZUh0bWwodSl9CiAgICAgICAg
ICAgICAgICAke3NwZWVkQmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAgICAgJHtpcEJhZGdlSHRt
bCh1KX0KICAgICAgICAgICAgICAgICR7ZXhwaXJ5QmFkZ2VIdG1sKHUpfQogICAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAgICAgICAgICA8c3BhbiBkYXRhLWZpZWxk
PSJxdW90YS1sZWZ0Ij48L3NwYW4+CiAgICAgICAgICAgICAgICA8c3BhbiBkYXRhLWZpZWxkPSJx
dW90YS1yaWdodCI+PC9zcGFuPgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InRyYWNrIiBzdHlsZT0ibWFyZ2luOjZweCAwIDAiPjxkaXYgY2xhc3M9ImJhciIg
ZGF0YS1maWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwvZGl2PjwvZGl2PgogICAgICAgICAg
ICA8L2Rpdj4KCiAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtc3RhdHMiPgogICAgICAgICAgICAg
IDxkaXY+PHNwYW4+5a6e5pe26YCf5bqmPC9zcGFuPjxzdHJvbmcgZGF0YS1maWVsZD0ic3BlZWQi
PuKAlDwvc3Ryb25nPjwvZGl2PgogICAgICAgICAgICAgIDxkaXY+PHNwYW4+5LiK5LygPC9zcGFu
PjxzdHJvbmcgZGF0YS1maWVsZD0idXBsb2FkIj7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAg
ICAgICA8ZGl2PjxzcGFuPuS4i+i9vTwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9ImRvd25sb2Fk
Ij7igJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2PjxzcGFuPuS4quS6uuW3sueU
qDwvc3Bhbj48c3Ryb25nIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwvc3Ryb25nPjwvZGl2PgogICAg
ICAgICAgICA8L2Rpdj4KCiAgICAgICAgICAgIDxkaXYgY2xhc3M9InUtZm9vdCI+CiAgICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtYWN0aW9uPSJj
b3B5IiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7lpI3liLborqLpmIU8L2J1dHRvbj4KICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gcHJpbWFyeSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFj
dGlvbj0ibWFuYWdlIiBkYXRhLXVzZXI9IiR7dW5hbWV9Ij7nrqHnkIY8L2J1dHRvbj4KICAgICAg
ICAgICAgPC9kaXY+CiAgICAgICAgICA8L2FydGljbGU+YDsKICAgICAgICB9KS5qb2luKCcnKTsK
CiAgICAgICAgdGFibGVCb2R5LmlubmVySFRNTCA9IGZpbHRlcmVkLm1hcCh1ID0+IHsKICAgICAg
ICAgIGNvbnN0IGluaXRpYWwgPSBlc2NhcGVIdG1sKCh1LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2Uo
MCwgMSkudG9VcHBlckNhc2UoKSk7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGVzY2FwZUh0bWwo
dS51c2VybmFtZSk7CiAgICAgICAgICBjb25zdCBoYXNOb3RlID0gQm9vbGVhbih1Lm5vdGUpOwog
ICAgICAgICAgY29uc3QgcHJpbWFyeVRpdGxlID0gaGFzTm90ZSA/IGVzY2FwZUh0bWwodS5ub3Rl
KSA6IHVuYW1lOwogICAgICAgICAgY29uc3Qgc2Vjb25kYXJ5TGluZSA9IGhhc05vdGUKICAgICAg
ICAgICAgPyBgJHt1bmFtZX0gwrcgJHtlc2NhcGVIdG1sKHBvcnRzVGV4dCh1KSl9YAogICAgICAg
ICAgICA6IGVzY2FwZUh0bWwocG9ydHNUZXh0KHUpKTsKICAgICAgICAgIHJldHVybiBgPHRyIGRh
dGEtcm93LXVzZXI9IiR7dW5hbWV9Ij4KICAgICAgICAgICAgPHRkPgogICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InQtdXNlciI+CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIiPiR7
aW5pdGlhbH08L2Rpdj4KICAgICAgICAgICAgICAgIDxkaXY+CiAgICAgICAgICAgICAgICAgIDxk
aXYgc3R5bGU9ImZvbnQtd2VpZ2h0OjY1MCI+JHtwcmltYXJ5VGl0bGV9PC9kaXY+CiAgICAgICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiPiR7c2Vj
b25kYXJ5TGluZX08L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDwv
ZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+JHtzdGF0dXNCYWRnZUh0bWwo
dSl9PC90ZD4KICAgICAgICAgICAgPHRkPjxzcGFuIGNsYXNzPSJuZXQtYmFkZ2UgbmV0LWlkbGUi
IGRhdGEtZmllbGQ9Im5ldC1iYWRnZSI+56m66ZeyPC9zcGFuPjwvdGQ+CiAgICAgICAgICAgIDx0
ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LW1ldGEtY29sIj4KICAgICAgICAgICAgICAg
IDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6NXB4O2ZsZXgtd3JhcDp3cmFwIj4ke3ByaW9y
aXR5QmFkZ2VIdG1sKHUpfSR7bW9kZUJhZGdlSHRtbCh1KX0ke3NwZWVkQmFkZ2VIdG1sKHUpfSR7
aXBCYWRnZUh0bWwodSl9JHtleHBpcnlCYWRnZUh0bWwodSl9PC9kaXY+CiAgICAgICAgICAgICAg
PC9kaXY+CiAgICAgICAgICAgIDwvdGQ+CiAgICAgICAgICAgIDx0ZCBkYXRhLWZpZWxkPSJzcGVl
ZCI+4oCUPC90ZD4KICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9InVwZG93biI+4oCUPC90ZD4K
ICAgICAgICAgICAgPHRkIGRhdGEtZmllbGQ9InVzZWQiPuKAlDwvdGQ+CiAgICAgICAgICAgIDx0
ZD4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0LXF1b3RhIj4KICAgICAgICAgICAgICAgIDxk
aXYgY2xhc3M9InQtcXVvdGEtdG9wIj48c3BhbiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXVzZWQiPuKA
lDwvc3Bhbj48c3BhbiBkYXRhLWZpZWxkPSJ0LXF1b3RhLXRvdGFsIj7igJQ8L3NwYW4+PC9kaXY+
CiAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJ0cmFjayIgc3R5bGU9Im1hcmdpbjo1cHggMCA0
cHgiPjxkaXYgY2xhc3M9ImJhciIgZGF0YS1maWVsZD0iYmFyIiBzdHlsZT0id2lkdGg6MCUiPjwv
ZGl2PjwvZGl2PgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJmb250
LXNpemU6MTFweCIgZGF0YS1maWVsZD0idC1xdW90YS1zdWIiPuKAlDwvZGl2PgogICAgICAgICAg
ICAgIDwvZGl2PgogICAgICAgICAgICA8L3RkPgogICAgICAgICAgICA8dGQ+CiAgICAgICAgICAg
ICAgPGRpdiBjbGFzcz0idC1hY3Rpb25zIj4KICAgICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9
ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0iY29weSIgZGF0YS11c2VyPSIke3Vu
YW1lfSI+5aSN5Yi26K6i6ZiFPC9idXR0b24+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNz
PSJidG4gc20gcHJpbWFyeSIgdHlwZT0iYnV0dG9uIiBkYXRhLWFjdGlvbj0ibWFuYWdlIiBkYXRh
LXVzZXI9IiR7dW5hbWV9Ij7nrqHnkIY8L2J1dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAg
ICAgICAgICAgPC90ZD4KICAgICAgICAgIDwvdHI+YDsKICAgICAgICB9KS5qb2luKCcnKTsKICAg
ICAgfQoKICAgICAgZnVuY3Rpb24gcmVuZGVyKGRhdGEpIHsKICAgICAgICBzdGF0ZS51c2VycyA9
IGRhdGEudXNlcnMgfHwgW107CiAgICAgICAgc3RhdGUuYXZhaWxhYmxlSXBzID0gQXJyYXkuaXNB
cnJheShkYXRhLmF2YWlsYWJsZV9pcHMpID8gZGF0YS5hdmFpbGFibGVfaXBzIDogW107CiAgICAg
ICAgc3RhdGUudGNTdXBwb3J0ZWQgPSBCb29sZWFuKGRhdGEudGNfc3VwcG9ydGVkKTsKICAgICAg
ICBzdGF0ZS50b2RheUNuID0gZGF0YS50b2RheV9jbiB8fCAnJzsKCiAgICAgICAgY29uc3QgdG90
YWxzID0gZGF0YS50b3RhbHMgfHwge307CiAgICAgICAgY29uc3QgZW5hYmxlZENvdW50ID0gc3Rh
dGUudXNlcnMuZmlsdGVyKHUgPT4gdS5lbmFibGVkKS5sZW5ndGg7CgogICAgICAgICQoJyNhZG1p
bi1uYW1lJykudGV4dENvbnRlbnQgPSBg566h55CG5ZGYICR7ZGF0YS5hZG1pbiB8fCAnYWRtaW4n
fWA7CiAgICAgICAgJCgnI3VwZGF0ZWQnKS50ZXh0Q29udGVudCA9IGRhdGEucmVmcmVzaGVkX2F0
CiAgICAgICAgICA/IGDmm7TmlrDkuo4gJHtuZXcgRGF0ZShkYXRhLnJlZnJlc2hlZF9hdCkudG9M
b2NhbGVUaW1lU3RyaW5nKCl9YAogICAgICAgICAgOiAn5bey6L+e5o6lJzsKCiAgICAgICAgLyog
VG9wLWxlZnQ6IGxpdmUgc3BlZWQgKyB3YXZlZm9ybSAqLwogICAgICAgIGNvbnN0IHNwZWVkQnBz
ID0gTnVtYmVyKHRvdGFscy5zcGVlZF9icHMgfHwgMCk7CiAgICAgICAgJCgnI2xpdmUtc3BlZWQn
KS50ZXh0Q29udGVudCA9IGZvcm1hdFNwZWVkKHRvdGFscy5zcGVlZF9icHMpOwogICAgICAgICQo
JyNhY3RpdmUtdXNlcnMtYmFkZ2UnKS50ZXh0Q29udGVudCA9IGDlkK/nlKggJHtlbmFibGVkQ291
bnR9IC8gJHt0b3RhbHMudXNlcl9jb3VudCA/PyBzdGF0ZS51c2Vycy5sZW5ndGh9IOS6umA7CiAg
ICAgICAgc3RhdGUud2F2ZS5zaGlmdCgpOwogICAgICAgIHN0YXRlLndhdmUucHVzaChOdW1iZXIu
aXNGaW5pdGUoc3BlZWRCcHMpICYmIHNwZWVkQnBzID49IDAgPyBzcGVlZEJwcyA6IDApOwogICAg
ICAgIGRyYXdXYXZlKCk7CgogICAgICAgIC8qIEJvdHRvbS1sZWZ0OiBzZXJ2ZXIgbW9udGhseSBx
dW90YSBkb251dCArIDQtcm93IEtWICovCiAgICAgICAgY29uc3Qgc3J2VG90YWwgPSBOdW1iZXIo
ZGF0YS5zZXJ2ZXJfbW9udGhseV9xdW90YV9ieXRlcyB8fCAwKTsKICAgICAgICBjb25zdCBzcnZV
c2VkID0gTnVtYmVyKHRvdGFscy51c2VkX2J5dGVzIHx8IDApOwogICAgICAgIGNvbnN0IHNydlJl
bSA9IE51bWJlcihkYXRhLnNlcnZlcl9tb250aGx5X3JlbWFpbmluZ19ieXRlcyB8fCAwKTsKICAg
ICAgICBjb25zdCBzcnZQY3QgPSBzcnZUb3RhbCA+IDAgPyBNYXRoLm1pbigxMDAsIChzcnZVc2Vk
IC8gc3J2VG90YWwpICogMTAwKSA6IDA7CiAgICAgICAgY29uc3QgcmVzZXREYXkgPSBNYXRoLm1h
eCgxLCBNYXRoLm1pbigzMSwgTnVtYmVyKGRhdGEuYmlsbGluZ19yZXNldF9kYXkgfHwgMSkpKTsK
ICAgICAgICBjb25zdCB0cmFmZmljTW9udGggPSBkYXRhLnRyYWZmaWNfbW9udGggfHwgJ+KAlCc7
CgogICAgICAgIGNvbnN0IHRvZGF5UGFydHMgPSBwYXJzZVltZFBhcnRzKGdldFRvZGF5Q24oKSk7
CiAgICAgICAgbGV0IGRheXNUb1Jlc2V0ID0gbnVsbDsKICAgICAgICBsZXQgbmV4dFJlc2V0U3Ry
ID0gJyc7CiAgICAgICAgaWYgKHRvZGF5UGFydHMpIHsKICAgICAgICAgIGNvbnN0IFt0eSwgdG0s
IHRkXSA9IHRvZGF5UGFydHM7CiAgICAgICAgICBjb25zdCBjdXJSZXNldCA9IE1hdGgubWluKHJl
c2V0RGF5LCBkYXlzSW5Nb250aCh0eSwgdG0pKTsKICAgICAgICAgIGxldCByeSA9IHR5LCBybSA9
IHRtLCByZCA9IGN1clJlc2V0OwogICAgICAgICAgaWYgKHRkID49IGN1clJlc2V0KSB7CiAgICAg
ICAgICAgIGlmICh0bSA9PT0gMTIpIHsgcnkgPSB0eSArIDE7IHJtID0gMTsgfSBlbHNlIHsgcm0g
PSB0bSArIDE7IH0KICAgICAgICAgICAgcmQgPSBNYXRoLm1pbihyZXNldERheSwgZGF5c0luTW9u
dGgocnksIHJtKSk7CiAgICAgICAgICB9CiAgICAgICAgICBkYXlzVG9SZXNldCA9IE1hdGgucm91
bmQoKERhdGUuVVRDKHJ5LCBybSAtIDEsIHJkKSAtIERhdGUuVVRDKHR5LCB0bSAtIDEsIHRkKSkg
LyA4NjQwMDAwMCk7CiAgICAgICAgICBuZXh0UmVzZXRTdHIgPSBmbXRZbWQocnksIHJtLCByZCk7
CiAgICAgICAgfQoKICAgICAgICBjb25zdCByZXNldEJ0biA9ICQoJyNnb3RvLXNldHRpbmdzLWJ0
bicpOwogICAgICAgIHJlc2V0QnRuLnRleHRDb250ZW50ID0gZGF5c1RvUmVzZXQgIT09IG51bGwg
PyBg5Ymp5L2ZICR7ZGF5c1RvUmVzZXR9IOWkqemHjee9rmAgOiAn6LSm5Y2V5LiO6K6+572uJzsK
ICAgICAgICByZXNldEJ0bi50aXRsZSA9IG5leHRSZXNldFN0cgogICAgICAgICAgPyBg5LiL5qyh
6YeN572u77yaJHtuZXh0UmVzZXRTdHJ977yIVVRDKzjvvIzmr4/mnIggJHtyZXNldERheX0g5pel
77yJwrcg5b2T5YmN5ZGo5pyf77yaJHt0cmFmZmljTW9udGh9IMK3IOeCueWHu+WJjeW+gOi0puWN
leS4juiuvue9rmAKICAgICAgICAgIDogYOavj+aciCAke3Jlc2V0RGF5fSDml6XvvIhVVEMrOO+8
iemHjee9riDCtyDngrnlh7vliY3lvoDotKbljZXkuI7orr7nva5gOwoKICAgICAgICBjb25zdCBy
aW5nQ2lyYyA9IDIgKiBNYXRoLlBJICogNDg7CiAgICAgICAgY29uc3QgcmluZ0VsID0gJCgnI3Nl
cnZlci1xdW90YS1yaW5nJyk7CiAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tlLWRh
c2hhcnJheScsIHJpbmdDaXJjLnRvRml4ZWQoMikpOwogICAgICAgIGlmIChzcnZQY3QgPD0gMCkg
ewogICAgICAgICAgcmluZ0VsLnNldEF0dHJpYnV0ZSgnc3Ryb2tlLWRhc2hvZmZzZXQnLCByaW5n
Q2lyYy50b0ZpeGVkKDIpKTsKICAgICAgICAgIHJpbmdFbC5zdHlsZS5vcGFjaXR5ID0gJzAnOwog
ICAgICAgIH0gZWxzZSB7CiAgICAgICAgICByaW5nRWwuc2V0QXR0cmlidXRlKCdzdHJva2UtZGFz
aG9mZnNldCcsIChyaW5nQ2lyYyAqICgxIC0gc3J2UGN0IC8gMTAwKSkudG9GaXhlZCgyKSk7CiAg
ICAgICAgICByaW5nRWwuc3R5bGUub3BhY2l0eSA9ICcxJzsKICAgICAgICB9CiAgICAgICAgcmlu
Z0VsLnNldEF0dHJpYnV0ZSgnY2xhc3MnLCBgZG9udXQtYXJjJHtzcnZQY3QgPj0gMTAwID8gJyBk
YW5nZXInIDogc3J2UGN0ID49IDgwID8gJyB3YXJuJyA6ICcnfWApOwoKICAgICAgICAkKCcjc2Vy
dmVyLXF1b3RhLXBjdCcpLnRleHRDb250ZW50ID0gYCR7c3J2UGN0LnRvRml4ZWQoMSl9JWA7CiAg
ICAgICAgJCgnI3NlcnZlci1xdW90YScpLnRleHRDb250ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2VG90
YWwpOwogICAgICAgICQoJyN0b3RhbC11c2VkJykudGV4dENvbnRlbnQgPSBmb3JtYXRCeXRlcyhz
cnZVc2VkKTsKICAgICAgICAkKCcjc2VydmVyLXVwZG93bicpLnRleHRDb250ZW50ID0gYCR7Zm9y
bWF0Qnl0ZXModG90YWxzLnVwbG9hZF9ieXRlcyl9IC8gJHtmb3JtYXRCeXRlcyh0b3RhbHMuZG93
bmxvYWRfYnl0ZXMpfWA7CiAgICAgICAgY29uc3QgcmVtRWwgPSAkKCcjc2VydmVyLXJlbWFpbmlu
ZycpOwogICAgICAgIHJlbUVsLnRleHRDb250ZW50ID0gZm9ybWF0Qnl0ZXMoc3J2UmVtKTsKICAg
ICAgICByZW1FbC5jbGFzc05hbWUgPSBzcnZSZW0gPD0gMCA/ICdkYW5nZXInIDogJ2dvb2QnOwoK
ICAgICAgICAvKiBTZXR0aW5ncyAmIFFvUyB0YWIgaHlkcmF0aW9uIChvbmx5IHdoZW4gbm90IGRp
cnR5KSAqLwogICAgICAgICQoJyNzZXR0aW5ncy1jeWNsZS1ub3RlJykudGV4dENvbnRlbnQgPSBg
5b2T5YmN5ZGo5pyf77yaJHt0cmFmZmljTW9udGh977yIVVRDKzjvvIlgOwogICAgICAgIGlmICgh
c3RhdGUuc2V0dGluZ3NEaXJ0eSkgewogICAgICAgICAgJCgnI3NldC1xdW90YS10YicpLnZhbHVl
ID0gZGF0YS5zZXJ2ZXJfbW9udGhseV9xdW90YV90YiA/PyA0OwogICAgICAgICAgJCgnI3NldC1y
ZXNldC1kYXknKS52YWx1ZSA9IHJlc2V0RGF5OwogICAgICAgICAgc3RhdGUuYXV0b0Rpc2FibGUg
PSBCb29sZWFuKGRhdGEuYXV0b19kaXNhYmxlX292ZXJfcXVvdGEpOwogICAgICAgICAgc3luY0F1
dG9EaXNhYmxlU3dpdGNoKCk7CiAgICAgICAgICBzdGF0ZS5zZXR0aW5nc0h5ZHJhdGVkID0gdHJ1
ZTsKICAgICAgICB9CiAgICAgICAgaWYgKCFzdGF0ZS5xb3NEaXJ0eSkgewogICAgICAgICAgaWYg
KGRhdGEucW9zX2VuYWJsZWQgIT09IHVuZGVmaW5lZCkgc3RhdGUucW9zRW5hYmxlZCA9IEJvb2xl
YW4oZGF0YS5xb3NfZW5hYmxlZCk7CiAgICAgICAgICBpZiAoZGF0YS5xb3NfdG90YWxfbWJwcyAh
PT0gdW5kZWZpbmVkKSBzdGF0ZS5xb3NUb3RhbE1icHMgPSBOdW1iZXIoZGF0YS5xb3NfdG90YWxf
bWJwcykgfHwgNTAwOwogICAgICAgICAgaWYgKGRhdGEucW9zX3Byb2ZpbGUgJiYgUU9TX1BST0ZJ
TEVTW2RhdGEucW9zX3Byb2ZpbGVdKSB7CiAgICAgICAgICAgIHN0YXRlLnFvc1Byb2ZpbGUgPSBk
YXRhLnFvc19wcm9maWxlOwogICAgICAgICAgfQogICAgICAgICAgaWYgKGRhdGEucW9zX3dlaWdo
dHMgJiYgdHlwZW9mIGRhdGEucW9zX3dlaWdodHMgPT09ICdvYmplY3QnKSB7CiAgICAgICAgICAg
IHN0YXRlLnFvc1dlaWdodHMgPSB7CiAgICAgICAgICAgICAgYWRtaW46IE51bWJlcihkYXRhLnFv
c193ZWlnaHRzLmFkbWluIHx8IDQ1KSwKICAgICAgICAgICAgICB2aXA6IE51bWJlcihkYXRhLnFv
c193ZWlnaHRzLnZpcCB8fCAzNSksCiAgICAgICAgICAgICAgc3RhbmRhcmQ6IE51bWJlcihkYXRh
LnFvc193ZWlnaHRzLnN0YW5kYXJkIHx8IDIwKQogICAgICAgICAgICB9OwogICAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgICAgY29uc3QgcCA9IFFPU19QUk9GSUxFU1tzdGF0ZS5xb3NQcm9maWxl
XSB8fCBRT1NfUFJPRklMRVMuYmFsYW5jZWQ7CiAgICAgICAgICAgIHN0YXRlLnFvc1dlaWdodHMg
PSB7IGFkbWluOiBwLmFkbWluLCB2aXA6IHAudmlwLCBzdGFuZGFyZDogcC5zdGFuZGFyZCB9Owog
ICAgICAgICAgfQogICAgICAgICAgJCgnI3NldC1xb3MtbWJwcycpLnZhbHVlID0gc3RhdGUucW9z
VG90YWxNYnBzOwogICAgICAgICAgc3luY1Fvc1N3aXRjaCgpOwogICAgICAgICAgc3luY1Fvc1By
b2ZpbGVCdXR0b25zKCk7CiAgICAgICAgfQogICAgICAgIHN5bmNRb3NWaXN1YWxzKCk7CgogICAg
ICAgIGNvbnN0IG5mID0gKGRhdGEubmlnaHRfZnJlZSAmJiB0eXBlb2YgZGF0YS5uaWdodF9mcmVl
ID09PSAnb2JqZWN0JykgPyBkYXRhLm5pZ2h0X2ZyZWUgOiBudWxsOwogICAgICAgIGlmIChuZikg
ewogICAgICAgICAgc3RhdGUubmlnaHRGcmVlQWN0aXZlTm93ID0gQm9vbGVhbihuZi5hY3RpdmVf
bm93KTsKICAgICAgICAgIHN0YXRlLm5pZ2h0RnJlZUVmZmVjdGl2ZVN0YXJ0ID0gbmYuZWZmZWN0
aXZlX3N0YXJ0IHx8ICcwMDowMSc7CiAgICAgICAgICBzdGF0ZS5uaWdodEZyZWVFZmZlY3RpdmVF
bmQgPSBuZi5lZmZlY3RpdmVfZW5kIHx8ICcwNDo1Nyc7CiAgICAgICAgICBpZiAoIXN0YXRlLm5p
Z2h0RnJlZURpcnR5KSB7CiAgICAgICAgICAgIHN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQgPSBCb29s
ZWFuKG5mLmVuYWJsZWQpOwogICAgICAgICAgICBzdGF0ZS5uaWdodEZyZWVTdGFydCA9IG5mLnN0
YXJ0X3RpbWUgfHwgJzAwOjAwJzsKICAgICAgICAgICAgc3RhdGUubmlnaHRGcmVlRW5kID0gbmYu
ZW5kX3RpbWUgfHwgJzA1OjAwJzsKICAgICAgICAgICAgJCgnI3NldC1uaWdodC1zdGFydCcpLnZh
bHVlID0gc3RhdGUubmlnaHRGcmVlU3RhcnQ7CiAgICAgICAgICAgICQoJyNzZXQtbmlnaHQtZW5k
JykudmFsdWUgPSBzdGF0ZS5uaWdodEZyZWVFbmQ7CiAgICAgICAgICAgIHN5bmNOaWdodEZyZWVT
d2l0Y2goKTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgc3luY05pZ2h0RnJlZVZpc3Vh
bHMoKTsKCiAgICAgICAgLyogVXNlcnMgc2VjdGlvbiAqLwogICAgICAgIHN5bmNIaXN0b3J5VXNl
ck9wdGlvbnMoKTsKICAgICAgICBjb25zdCBzaWcgPSBgJHtzdGF0ZS50b2RheUNufTo6JHtzdGF0
ZS5wcmlvcml0eUZpbHRlcn06OmAgKyBzdGF0ZS51c2Vycy5tYXAodSA9PiBbCiAgICAgICAgICB1
LnVzZXJuYW1lLCB1LmlzX2FkbWluID8gMSA6IDAsIHUuZW5hYmxlZCA/IDEgOiAwLCB1LmRpc2Fi
bGVkX3JlYXNvbiB8fCAnJywKICAgICAgICAgIHUubm90ZSB8fCAnJywgdS5leHBpcmVzX2F0IHx8
ICcnLCB1LnN1Yl9tb2RlIHx8ICdjYW1wdXMnLCB1LnByaW9yaXR5IHx8ICdzdGFuZGFyZCcsCiAg
ICAgICAgICAodS5hc3NpZ25lZF9pcHMgfHwgW10pLmpvaW4oJywnKSwgdS5kb3duX21icHMgfHwg
MCwgdS51cF9tYnBzIHx8IDAsCiAgICAgICAgICB1Lmh5c3RlcmlhMl9wb3J0LCB1LnR1aWNfcG9y
dCB8fCAnJywgdS51c2VzX3NlcnZlcl9xdW90YSA/IDEgOiAwCiAgICAgICAgXS5qb2luKCc6Jykp
LmpvaW4oJ3wnKTsKCiAgICAgICAgaWYgKHNpZyAhPT0gc3RhdGUuc2lnbmF0dXJlKSB7CiAgICAg
ICAgICBzdGF0ZS5zaWduYXR1cmUgPSBzaWc7CiAgICAgICAgICByZW5kZXJVc2VycygpOwogICAg
ICAgIH0KCiAgICAgICAgc3RhdGUudXNlcnMuZm9yRWFjaCh1ID0+IHsKICAgICAgICAgIGNvbnN0
IGVzY05hbWUgPSBDU1MuZXNjYXBlKHUudXNlcm5hbWUpOwogICAgICAgICAgaWYgKHUuaXNfYWRt
aW4pIHsKICAgICAgICAgICAgY29uc3QgYWRtaW5DYXJkID0gYWRtaW5ab25lLnF1ZXJ5U2VsZWN0
b3IoYFtkYXRhLWFkbWluLXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAoYWRt
aW5DYXJkKSBmaWxsVXNlck5vZGUoYWRtaW5DYXJkLCB1KTsKICAgICAgICAgIH0gZWxzZSB7CiAg
ICAgICAgICAgIGNvbnN0IGNhcmQgPSBjYXJkc0JveC5xdWVyeVNlbGVjdG9yKGBbZGF0YS1jYXJk
LXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAoY2FyZCkgZmlsbFVzZXJOb2Rl
KGNhcmQsIHUpOwogICAgICAgICAgICBjb25zdCByb3cgPSB0YWJsZUJvZHkucXVlcnlTZWxlY3Rv
cihgW2RhdGEtcm93LXVzZXI9IiR7ZXNjTmFtZX0iXWApOwogICAgICAgICAgICBpZiAocm93KSBm
aWxsVXNlck5vZGUocm93LCB1KTsKICAgICAgICAgIH0KICAgICAgICB9KTsKCiAgICAgICAgY29u
c3QgZHJTaWcgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiBgJHt1LnVzZXJuYW1lfTokeyh1LmRpcmVj
dF9ydWxlX2dyb3VwcyB8fCBbXSkuam9pbignLCcpfWApLmpvaW4oJ3wnKTsKICAgICAgICBpZiAo
ZHJTaWcgIT09IHN0YXRlLnVzZXJzRGlyZWN0U2lnKSB7CiAgICAgICAgICBzdGF0ZS51c2Vyc0Rp
cmVjdFNpZyA9IGRyU2lnOwogICAgICAgICAgaWYgKHN0YXRlLmFjdGl2ZVRhYiA9PT0gJ3J1bGVz
JyAmJiBzdGF0ZS5kckxvYWRlZCkgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAg
IH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWQoc2hvd0Vycm9yID0gdHJ1ZSkgewogICAgICAg
IGlmIChzdGF0ZS5sb2FkaW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUubG9hZGluZyA9IHRydWU7
CiAgICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvdXNl
cnMnKTsKICAgICAgICAgIHNldEVycm9yKCcnKTsKICAgICAgICAgIHJlbmRlcihkYXRhKTsKICAg
ICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIGlmIChzaG93RXJyb3IpIHNldEVycm9yKGVy
ci5tZXNzYWdlKTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUubG9hZGluZyA9
IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgY29uc3Qgc2xlZXAgPSBtcyA9PiBuZXcg
UHJvbWlzZShyZXNvbHZlID0+IHNldFRpbWVvdXQocmVzb2x2ZSwgbXMpKTsKCiAgICAgIGFzeW5j
IGZ1bmN0aW9uIHNtb290aENsb3NlRGlhbG9nKGRsZykgewogICAgICAgIGlmICghZGxnIHx8ICFk
bGcub3BlbikgcmV0dXJuOwogICAgICAgIGRsZy5jbGFzc0xpc3QuYWRkKCdkbGctY2xvc2luZycp
OwogICAgICAgIGF3YWl0IHNsZWVwKDE5MCk7CiAgICAgICAgZGxnLmNsYXNzTGlzdC5yZW1vdmUo
J2RsZy1jbG9zaW5nJyk7CiAgICAgICAgaWYgKGRsZy5vcGVuKSBkbGcuY2xvc2UoKTsKICAgICAg
fQoKICAgICAgZnVuY3Rpb24gc2hvd0FzeW5jT3ZlcmxheShjb250YWluZXIpIHsKICAgICAgICBp
ZiAoIWNvbnRhaW5lcikgcmV0dXJuIG51bGw7CiAgICAgICAgY29uc3Qgb2xkID0gY29udGFpbmVy
LnF1ZXJ5U2VsZWN0b3IoJzpzY29wZSA+IC5hc3luYy1vdmVybGF5Jyk7CiAgICAgICAgaWYgKG9s
ZCkgb2xkLnJlbW92ZSgpOwogICAgICAgIGNvbnN0IGVsID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVu
dCgnZGl2Jyk7CiAgICAgICAgZWwuY2xhc3NOYW1lID0gJ2FzeW5jLW92ZXJsYXknOwogICAgICAg
IGVsLnNldEF0dHJpYnV0ZSgnYXJpYS1saXZlJywgJ3BvbGl0ZScpOwogICAgICAgIGVsLnNldEF0
dHJpYnV0ZSgnYXJpYS1idXN5JywgJ3RydWUnKTsKICAgICAgICBlbC5pbm5lckhUTUwgPSAnPGRp
diBjbGFzcz0iYXN5bmMtc3Bpbm5lciIgYXJpYS1sYWJlbD0i5aSE55CG5LitIj48L2Rpdj4nOwog
ICAgICAgIGlmIChjb250YWluZXIuc2Nyb2xsSGVpZ2h0ID4gY29udGFpbmVyLmNsaWVudEhlaWdo
dCkgewogICAgICAgICAgZWwuc3R5bGUudG9wID0gYCR7Y29udGFpbmVyLnNjcm9sbFRvcH1weGA7
CiAgICAgICAgICBlbC5zdHlsZS5oZWlnaHQgPSBgJHtjb250YWluZXIuY2xpZW50SGVpZ2h0fXB4
YDsKICAgICAgICAgIGVsLnN0eWxlLmJvdHRvbSA9ICdhdXRvJzsKICAgICAgICAgIGNvbnRhaW5l
ci5kYXRhc2V0LnByZXZPdmVyZmxvd1kgPSBjb250YWluZXIuc3R5bGUub3ZlcmZsb3dZIHx8ICcn
OwogICAgICAgICAgY29udGFpbmVyLnN0eWxlLm92ZXJmbG93WSA9ICdoaWRkZW4nOwogICAgICAg
IH0KICAgICAgICBjb250YWluZXIuYXBwZW5kQ2hpbGQoZWwpOwogICAgICAgIHJlcXVlc3RBbmlt
YXRpb25GcmFtZSgoKSA9PiBlbC5jbGFzc0xpc3QuYWRkKCdzaG93JykpOwogICAgICAgIHJldHVy
biBlbDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gbWFya092ZXJsYXlTdWNjZXNzKG92ZXJsYXlF
bCkgewogICAgICAgIGlmICghb3ZlcmxheUVsKSByZXR1cm47CiAgICAgICAgb3ZlcmxheUVsLnNl
dEF0dHJpYnV0ZSgnYXJpYS1idXN5JywgJ2ZhbHNlJyk7CiAgICAgICAgb3ZlcmxheUVsLmlubmVy
SFRNTCA9ICc8ZGl2IGNsYXNzPSJhc3luYy1jaGVjayIgYXJpYS1sYWJlbD0i5bey5a6M5oiQIj48
c3ZnIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3Ii
IHN0cm9rZS13aWR0aD0iMi44IiBzdHJva2UtbGluZWNhcD0icm91bmQiIHN0cm9rZS1saW5lam9p
bj0icm91bmQiPjxwYXRoIGQ9Ik01IDEzbDQgNEwxOSA3Ii8+PC9zdmc+PC9kaXY+JzsKICAgICAg
fQoKICAgICAgZnVuY3Rpb24gcmVtb3ZlQXN5bmNPdmVybGF5KG92ZXJsYXlFbCwgY29udGFpbmVy
LCBzaGFrZSA9IGZhbHNlKSB7CiAgICAgICAgaWYgKG92ZXJsYXlFbCkgb3ZlcmxheUVsLnJlbW92
ZSgpOwogICAgICAgIGlmIChjb250YWluZXIgJiYgJ3ByZXZPdmVyZmxvd1knIGluIGNvbnRhaW5l
ci5kYXRhc2V0KSB7CiAgICAgICAgICBjb250YWluZXIuc3R5bGUub3ZlcmZsb3dZID0gY29udGFp
bmVyLmRhdGFzZXQucHJldk92ZXJmbG93WTsKICAgICAgICAgIGRlbGV0ZSBjb250YWluZXIuZGF0
YXNldC5wcmV2T3ZlcmZsb3dZOwogICAgICAgIH0KICAgICAgICBpZiAoc2hha2UgJiYgY29udGFp
bmVyKSB7CiAgICAgICAgICBjb250YWluZXIuY2xhc3NMaXN0LnJlbW92ZSgnZGxnLXNoYWtlJyk7
CiAgICAgICAgICB2b2lkIGNvbnRhaW5lci5vZmZzZXRXaWR0aDsKICAgICAgICAgIGNvbnRhaW5l
ci5jbGFzc0xpc3QuYWRkKCdkbGctc2hha2UnKTsKICAgICAgICAgIHNldFRpbWVvdXQoKCkgPT4g
Y29udGFpbmVyLmNsYXNzTGlzdC5yZW1vdmUoJ2RsZy1zaGFrZScpLCAzNTApOwogICAgICAgIH0K
ICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gbXV0YXRlKHBhdGgsIG1ldGhvZCwgYm9keSwg
c3VjY2Vzc01zZywgb3B0cyA9IHt9KSB7CiAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHJldHVybiBu
dWxsOwogICAgICAgIHN0YXRlLmJ1c3kgPSB0cnVlOwogICAgICAgIGNvbnN0IGJ0biA9IG9wdHMu
YnRuIHx8IG51bGw7CiAgICAgICAgY29uc3QgcHJldlRleHQgPSBidG4gPyBidG4udGV4dENvbnRl
bnQgOiAnJzsKICAgICAgICBpZiAoYnRuKSB7CiAgICAgICAgICBidG4uZGlzYWJsZWQgPSB0cnVl
OwogICAgICAgICAgaWYgKG9wdHMubG9hZGluZ1RleHQpIGJ0bi50ZXh0Q29udGVudCA9IG9wdHMu
bG9hZGluZ1RleHQ7CiAgICAgICAgfQogICAgICAgIGNvbnN0IG92ZXJsYXkgPSBvcHRzLm92ZXJs
YXlDb250YWluZXIKICAgICAgICAgID8gc2hvd0FzeW5jT3ZlcmxheShvcHRzLm92ZXJsYXlDb250
YWluZXIsIG9wdHMubG9hZGluZ1RpdGxlIHx8IG9wdHMubG9hZGluZ1RleHQgfHwgJ+WkhOeQhuS4
reKApicsIG9wdHMubG9hZGluZ1N1YiB8fCAnJykKICAgICAgICAgIDogbnVsbDsKICAgICAgICB0
cnkgewogICAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgcmVxdWVzdChwYXRoLCB7CiAgICAgICAg
ICAgIG1ldGhvZCwKICAgICAgICAgICAgYm9keTogYm9keSA9PT0gdW5kZWZpbmVkID8gdW5kZWZp
bmVkIDogSlNPTi5zdHJpbmdpZnkoYm9keSkKICAgICAgICAgIH0pOwogICAgICAgICAgY29uc3Qg
cmVzdWx0ID0gcmVzIHx8IHsgb2s6IHRydWUgfTsKICAgICAgICAgIGlmIChvdmVybGF5KSB7CiAg
ICAgICAgICAgIG1hcmtPdmVybGF5U3VjY2VzcyhvdmVybGF5LCBvcHRzLnN1Y2Nlc3NUaXRsZSB8
fCAn5pON5L2c5a6M5oiQJywgb3B0cy5zdWNjZXNzU3ViIHx8ICcnKTsKICAgICAgICAgICAgYXdh
aXQgc2xlZXAoNDUwKTsKICAgICAgICAgIH0KICAgICAgICAgIGlmICh0eXBlb2Ygb3B0cy5vblN1
Y2Nlc3MgPT09ICdmdW5jdGlvbicpIHsKICAgICAgICAgICAgYXdhaXQgb3B0cy5vblN1Y2Nlc3Mo
cmVzdWx0KTsKICAgICAgICAgIH0KICAgICAgICAgIHJlbW92ZUFzeW5jT3ZlcmxheShvdmVybGF5
LCBvcHRzLm92ZXJsYXlDb250YWluZXIsIGZhbHNlKTsKICAgICAgICAgIGlmIChzdWNjZXNzTXNn
KSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAgICAgIGF3YWl0IGxvYWQodHJ1ZSk7CiAgICAgICAg
ICByZXR1cm4gcmVzdWx0OwogICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgcmVtb3Zl
QXN5bmNPdmVybGF5KG92ZXJsYXksIG9wdHMub3ZlcmxheUNvbnRhaW5lciwgdHJ1ZSk7CiAgICAg
ICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgICByZXR1cm4gbnVsbDsKICAg
ICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuYnVzeSA9IGZhbHNlOwogICAgICAgICAg
aWYgKGJ0bikgewogICAgICAgICAgICBidG4uZGlzYWJsZWQgPSBmYWxzZTsKICAgICAgICAgICAg
YnRuLnRleHRDb250ZW50ID0gcHJldlRleHQ7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICB9
CgogICAgICAvKiBWaWV3IE1vZGUgJiBQcmlvcml0eSBGaWx0ZXIgKi8KICAgICAgZnVuY3Rpb24g
c2V0Vmlld01vZGUobW9kZSkgewogICAgICAgIHN0YXRlLnZpZXdNb2RlID0gbW9kZTsKICAgICAg
ICBjYXJkc0JveC5zdHlsZS5kaXNwbGF5ID0gbW9kZSA9PT0gJ2NhcmQnID8gJ2dyaWQnIDogJ25v
bmUnOwogICAgICAgIHRhYmxlQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAndGFibGUnID8g
J2Jsb2NrJyA6ICdub25lJzsKICAgICAgICAkKCcjbW9kZS1jYXJkJykuY2xhc3NMaXN0LnRvZ2ds
ZSgnYWN0aXZlJywgbW9kZSA9PT0gJ2NhcmQnKTsKICAgICAgICAkKCcjbW9kZS10YWJsZScpLmNs
YXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIG1vZGUgPT09ICd0YWJsZScpOwogICAgICB9CiAgICAg
ICQoJyNtb2RlLWNhcmQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHNldFZpZXdN
b2RlKCdjYXJkJykpOwogICAgICAkKCcjbW9kZS10YWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgKCkgPT4gc2V0Vmlld01vZGUoJ3RhYmxlJykpOwoKICAgICAgJCgnI3ByaW8tZmlsdGVy
JykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAgICBjb25zdCBidG4gPSBl
LnRhcmdldC5jbG9zZXN0KCdidXR0b25bZGF0YS1wcmlvXScpOwogICAgICAgIGlmICghYnRuKSBy
ZXR1cm47CiAgICAgICAgc3RhdGUucHJpb3JpdHlGaWx0ZXIgPSBidG4uZGF0YXNldC5wcmlvIHx8
ICdhbGwnOwogICAgICAgICQkKCcjcHJpby1maWx0ZXIgYnV0dG9uJykuZm9yRWFjaChiID0+IGIu
Y2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYiA9PT0gYnRuKSk7CiAgICAgICAgc3RhdGUuc2ln
bmF0dXJlID0gJyc7CiAgICAgICAgcmVuZGVyVXNlcnMoKTsKICAgICAgICBzdGF0ZS51c2Vycy5m
b3JFYWNoKHUgPT4gewogICAgICAgICAgY29uc3QgZXNjTmFtZSA9IENTUy5lc2NhcGUodS51c2Vy
bmFtZSk7CiAgICAgICAgICBpZiAodS5pc19hZG1pbikgewogICAgICAgICAgICBjb25zdCBhZG1p
bkNhcmQgPSBhZG1pblpvbmUucXVlcnlTZWxlY3RvcihgW2RhdGEtYWRtaW4tdXNlcj0iJHtlc2NO
YW1lfSJdYCk7CiAgICAgICAgICAgIGlmIChhZG1pbkNhcmQpIGZpbGxVc2VyTm9kZShhZG1pbkNh
cmQsIHUpOwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgY29uc3QgY2FyZCA9IGNhcmRz
Qm94LnF1ZXJ5U2VsZWN0b3IoYFtkYXRhLWNhcmQtdXNlcj0iJHtlc2NOYW1lfSJdYCk7CiAgICAg
ICAgICAgIGlmIChjYXJkKSBmaWxsVXNlck5vZGUoY2FyZCwgdSk7CiAgICAgICAgICAgIGNvbnN0
IHJvdyA9IHRhYmxlQm9keS5xdWVyeVNlbGVjdG9yKGBbZGF0YS1yb3ctdXNlcj0iJHtlc2NOYW1l
fSJdYCk7CiAgICAgICAgICAgIGlmIChyb3cpIGZpbGxVc2VyTm9kZShyb3csIHUpOwogICAgICAg
ICAgfQogICAgICAgIH0pOwogICAgICB9KTsKCiAgICAgIC8qIE1hbmFnZSBEcmF3ZXIgKi8KICAg
ICAgZnVuY3Rpb24gb3BlbkRyYXdlcih1c2VyKSB7CiAgICAgICAgY29uc3QgaXNBZG1pbiA9IEJv
b2xlYW4odXNlci5pc19hZG1pbik7CiAgICAgICAgY29uc3QgZGlzcGxheU5vdGUgPSB1c2VyLm5v
dGUgfHwgKGlzQWRtaW4gPyAn566h55CG5ZGYJyA6ICcnKTsKICAgICAgICBzdGF0ZS5kcmF3ZXJV
c2VyID0gdXNlci51c2VybmFtZTsKICAgICAgICAkKCcjZHJhd2VyLWZvcm0nKS5jbGFzc0xpc3Qu
dG9nZ2xlKCdpcy1hZG1pbicsIGlzQWRtaW4pOwogICAgICAgICQoJyNkLW5hbWUnKS50ZXh0Q29u
dGVudCA9IGRpc3BsYXlOb3RlID8gZGlzcGxheU5vdGUgOiB1c2VyLnVzZXJuYW1lOwogICAgICAg
ICQoJyNkLXJvbGUnKS50ZXh0Q29udGVudCA9IGRpc3BsYXlOb3RlCiAgICAgICAgICA/IGAke3Vz
ZXIudXNlcm5hbWV9IMK3ICR7aXNBZG1pbiA/ICfnrqHnkIblkZgnIDogJ+aZrumAmueUqOaItyd9
IMK3ICR7cG9ydHNUZXh0KHVzZXIpfWAKICAgICAgICAgIDogYCR7aXNBZG1pbiA/ICfnrqHnkIbl
kZgnIDogJ+aZrumAmueUqOaItyd9IMK3ICR7cG9ydHNUZXh0KHVzZXIpfWA7CiAgICAgICAgJCgn
I2Qtbm90ZScpLnZhbHVlID0gZGlzcGxheU5vdGU7CiAgICAgICAgJCgnI2QtbW9kZScpLnZhbHVl
ID0gdXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcgPyAnbm9ybWFsJyA6ICdjYW1wdXMnOwoKICAg
ICAgICAkKCcjZC1hZG1pbi1ub3RpY2UnKS5zdHlsZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdibG9j
aycgOiAnbm9uZSc7CiAgICAgICAgJCgnI2Qtc2VjLXF1b3RhJykuc3R5bGUuZGlzcGxheSA9IGlz
QWRtaW4gPyAnbm9uZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2Qtc2VjLW5ldHdvcmsnKS5zdHls
ZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1xdW90
YS1maWVsZCcpLnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAg
ICAgICQoJyNkLXByaW9yaXR5LWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9u
ZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2QtZXhwLWZpZWxkJykuc3R5bGUuZGlzcGxheSA9IGlz
QWRtaW4gPyAnbm9uZScgOiAnZmxleCc7CiAgICAgICAgJCgnI2Qtc3BlZWQtZmllbGQnKS5zdHls
ZS5kaXNwbGF5ID0gaXNBZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAgICAkKCcjZC1pcC1m
aWVsZCcpLnN0eWxlLmRpc3BsYXkgPSBpc0FkbWluID8gJ25vbmUnIDogJ2ZsZXgnOwogICAgICAg
ICQoJyNkLWRhbmdlci16b25lJykuc3R5bGUuZGlzcGxheSA9IGlzQWRtaW4gPyAnbm9uZScgOiAn
Z3JpZCc7CiAgICAgICAgJCgnI2QtcXVvdGEnKS5yZXF1aXJlZCA9ICFpc0FkbWluOwoKICAgICAg
ICBpZiAoIWlzQWRtaW4pIHsKICAgICAgICAgICQoJyNkLXF1b3RhJykudmFsdWUgPSB1c2VyLnF1
b3RhX2diID8/IDA7CiAgICAgICAgICAkKCcjZC1wcmlvcml0eScpLnZhbHVlID0gdXNlci5wcmlv
cml0eSA9PT0gJ3ZpcCcgPyAndmlwJyA6ICdzdGFuZGFyZCc7CiAgICAgICAgICAkKCcjZC1leHAn
KS52YWx1ZSA9IHVzZXIuZXhwaXJlc19hdCB8fCAnJzsKICAgICAgICAgICQoJyNkLWRvd24tbWJw
cycpLnZhbHVlID0gTnVtYmVyKHVzZXIuZG93bl9tYnBzIHx8IDApOwogICAgICAgICAgJCgnI2Qt
dXAtbWJwcycpLnZhbHVlID0gTnVtYmVyKHVzZXIudXBfbWJwcyB8fCAwKTsKICAgICAgICAgICQo
JyNkLXNwZWVkLWhlbHAnKS50ZXh0Q29udGVudCA9IHN0YXRlLnRjU3VwcG9ydGVkCiAgICAgICAg
ICAgID8gJ0h5c3RlcmlhMuS4iuS4i+ihjOWOn+eUn+ehrOmZkOmAn++8jFRVSUPkuIvovb3nlLFM
aW51eCB0Y+mZkOmAnycKICAgICAgICAgICAgOiAnSHlzdGVyaWEy5LiK5LiL6KGM5Y6f55Sf56Gs
6ZmQ6YCf77yM5b2T5YmN5pyq5qOA5rWL5YiwTGludXggdGPjgIFUVUlD5pqC5LiN6ZmQ6YCfJzsK
ICAgICAgICAgIHJlbmRlcklwUGlja2VyKCQoJyNkLWlwLWxpc3QnKSwgdXNlci5hc3NpZ25lZF9p
cHMgfHwgW10pOwogICAgICAgICAgJCgnI2QtdG9nZ2xlLWJ0bicpLnRleHRDb250ZW50ID0gdXNl
ci5lbmFibGVkID8gJ+WBnOeUqOivpeeUqOaItycgOiAn5ZCv55So6K+l55So5oi3JzsKICAgICAg
ICB9CgogICAgICAgIGRyYXdlck1hc2suY2xhc3NMaXN0LmFkZCgnb3BlbicpOwogICAgICAgIGRy
YXdlci5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgn
YXJpYS1oaWRkZW4nLCAnZmFsc2UnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY2xvc2VEcmF3
ZXIoKSB7CiAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNl
ciA9IG51bGw7CiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAg
ICAgICAgZHJhd2VyLmNsYXNzTGlzdC5yZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0
QXR0cmlidXRlKCdhcmlhLWhpZGRlbicsICd0cnVlJyk7CiAgICAgIH0KCiAgICAgIC8qIEN1c3Rv
bSAzLVN0ZXAgQ2FsZW5kYXIgUGlja2VyIChZZWFyIDIwMjUtOTk5OSAtPiBNb250aCAtPiBEYXkp
ICovCiAgICAgIGNvbnN0IERQX01JTl9ZRUFSID0gMjAyNTsKICAgICAgY29uc3QgRFBfTUFYX1lF
QVIgPSA5OTk5OwogICAgICBjb25zdCBkcE1hc2sgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdk
aXYnKTsKICAgICAgZHBNYXNrLmNsYXNzTmFtZSA9ICdkcC1tYXNrJzsKICAgICAgY29uc3QgZHBF
bCA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICBkcEVsLmNsYXNzTmFtZSA9
ICdkcC1wb3BvdmVyJzsKICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ3JvbGUnLCAnZGlhbG9nJyk7
CiAgICAgIGRwRWwuc2V0QXR0cmlidXRlKCdhcmlhLWxhYmVsJywgJ+mAieaLqeWIsOacn+aXpeac
nycpOwogICAgICBjb25zdCBkcCA9IHsgb3BlbjogZmFsc2UsIHRhcmdldDogbnVsbCwgbW9kZTog
J2RheScsIHZpZXdZZWFyOiAyMDI1LCB2aWV3TW9udGg6IDEsIHllYXJQYWdlU3RhcnQ6IDIwMjUg
fTsKCiAgICAgIGZ1bmN0aW9uIHBhcnNlWW1kUGFydHMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9
IC9eKFxkezR9KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYg
KCFtKSByZXR1cm4gbnVsbDsKICAgICAgICByZXR1cm4gW051bWJlcihtWzFdKSwgTnVtYmVyKG1b
Ml0pLCBOdW1iZXIobVszXSldOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGZtdFltZCh5LCBtLCBk
KSB7CiAgICAgICAgcmV0dXJuIGAke1N0cmluZyh5KS5wYWRTdGFydCg0LCAnMCcpfS0ke1N0cmlu
ZyhtKS5wYWRTdGFydCgyLCAnMCcpfS0ke1N0cmluZyhkKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAg
ICAgIH0KICAgICAgZnVuY3Rpb24gZGF5c0luTW9udGgoeSwgbSkgewogICAgICAgIHJldHVybiBu
ZXcgRGF0ZShEYXRlLlVUQyh5LCBtLCAwKSkuZ2V0VVRDRGF0ZSgpOwogICAgICB9CiAgICAgIGZ1
bmN0aW9uIGFkZERheXNDbGFtcGVkKHltZCwgZGVsdGFEYXlzKSB7CiAgICAgICAgY29uc3QgcGFy
dHMgPSBwYXJzZVltZFBhcnRzKHltZCk7CiAgICAgICAgaWYgKCFwYXJ0cykgcmV0dXJuIHltZDsK
ICAgICAgICBjb25zdCBkdCA9IG5ldyBEYXRlKERhdGUuVVRDKHBhcnRzWzBdLCBwYXJ0c1sxXSAt
IDEsIHBhcnRzWzJdICsgZGVsdGFEYXlzKSk7CiAgICAgICAgaWYgKGR0LmdldFVUQ0Z1bGxZZWFy
KCkgPiBEUF9NQVhfWUVBUikgcmV0dXJuICc5OTk5LTEyLTMxJzsKICAgICAgICByZXR1cm4gZm10
WW1kKGR0LmdldFVUQ0Z1bGxZZWFyKCksIGR0LmdldFVUQ01vbnRoKCkgKyAxLCBkdC5nZXRVVENE
YXRlKCkpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZFllYXJzQ2xhbXBlZCh5bWQsIGRlbHRh
WWVhcnMpIHsKICAgICAgICBjb25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAg
ICBpZiAoIXBhcnRzKSByZXR1cm4geW1kOwogICAgICAgIGNvbnN0IG55ID0gcGFydHNbMF0gKyBk
ZWx0YVllYXJzOwogICAgICAgIGlmIChueSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTIt
MzEnOwogICAgICAgIGNvbnN0IG5kID0gTWF0aC5taW4ocGFydHNbMl0sIGRheXNJbk1vbnRoKG55
LCBwYXJ0c1sxXSkpOwogICAgICAgIHJldHVybiBmbXRZbWQobnksIHBhcnRzWzFdLCBuZCk7CiAg
ICAgIH0KICAgICAgZnVuY3Rpb24geWVhclBhZ2VTdGFydEZvcih5ZWFyKSB7CiAgICAgICAgY29u
c3QgY2xhbXBlZCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwg
eWVhcikpOwogICAgICAgIGNvbnN0IHN0YXJ0ID0gRFBfTUlOX1lFQVIgKyBNYXRoLmZsb29yKChj
bGFtcGVkIC0gRFBfTUlOX1lFQVIpIC8gMTIpICogMTI7CiAgICAgICAgcmV0dXJuIE1hdGgubWlu
KERQX01BWF9ZRUFSIC0gMTEsIHN0YXJ0KTsKICAgICAgfQogICAgICBmdW5jdGlvbiBwb3NpdGlv
bkRhdGVQaWNrZXIoKSB7CiAgICAgICAgaWYgKCFkcC5vcGVuIHx8ICFkcC50YXJnZXQpIHJldHVy
bjsKICAgICAgICBjb25zdCByZWN0ID0gZHAudGFyZ2V0LmdldEJvdW5kaW5nQ2xpZW50UmVjdCgp
OwogICAgICAgIGNvbnN0IHB3ID0gMjk2OwogICAgICAgIGNvbnN0IHBoID0gZHBFbC5vZmZzZXRI
ZWlnaHQgfHwgMzIwOwogICAgICAgIGNvbnN0IGxlZnQgPSBNYXRoLm1heCgxMiwgTWF0aC5taW4o
d2luZG93LmlubmVyV2lkdGggLSBwdyAtIDEyLCByZWN0LmxlZnQpKTsKICAgICAgICBjb25zdCBz
cGFjZUJlbG93ID0gd2luZG93LmlubmVySGVpZ2h0IC0gcmVjdC5ib3R0b207CiAgICAgICAgY29u
c3QgdG9wID0gc3BhY2VCZWxvdyA+PSBwaCArIDEwCiAgICAgICAgICA/IHJlY3QuYm90dG9tICsg
NgogICAgICAgICAgOiBNYXRoLm1heCgxMiwgcmVjdC50b3AgLSBwaCAtIDYpOwogICAgICAgIGRw
RWwuc3R5bGUubGVmdCA9IGAke01hdGgucm91bmQobGVmdCl9cHhgOwogICAgICAgIGRwRWwuc3R5
bGUudG9wID0gYCR7TWF0aC5yb3VuZCh0b3ApfXB4YDsKICAgICAgfQogICAgICBmdW5jdGlvbiBy
ZW5kZXJEYXRlUGlja2VyKCkgewogICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7
CiAgICAgICAgY29uc3QgdFBhcnRzID0gcGFyc2VZbWRQYXJ0cyh0b2RheUNuKSB8fCBbMjAyNSwg
MSwgMV07CiAgICAgICAgY29uc3QgW3RZLCB0TV0gPSB0UGFydHM7CiAgICAgICAgY29uc3QgbWlu
QWN0aXZlWWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCB0WSk7CiAgICAgICAgY29uc3Qgc2Vs
VmFsID0gZHAudGFyZ2V0ID8gZHAudGFyZ2V0LnZhbHVlLnRyaW0oKSA6ICcnOwogICAgICAgIGNv
bnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhzZWxWYWwpOwogICAgICAgIGxldCBoZWFkSHRt
bCA9ICcnOwogICAgICAgIGxldCBib2R5SHRtbCA9ICcnOwoKICAgICAgICBpZiAoZHAubW9kZSA9
PT0gJ3llYXInKSB7CiAgICAgICAgICBjb25zdCBzdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFS
LCBNYXRoLm1pbihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0KSk7CiAgICAgICAg
ICBkcC55ZWFyUGFnZVN0YXJ0ID0gc3RhcnQ7CiAgICAgICAgICBjb25zdCBlbmQgPSBzdGFydCAr
IDExOwogICAgICAgICAgaGVhZEh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5h
di1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9
ImJ1dHRvbiIgZGF0YS1kcD0ieS0xMDAiIHRpdGxlPSLliY0gMTAwIOW5tCIgJHtzdGFydCA8PSBE
UF9NSU5fWUVBUiA/ICdkaXNhYmxlZCcgOiAnJ30+wqs8L2J1dHRvbj4KICAgICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEyIiB0
aXRsZT0i5LiK5LiA6aG1IiAke3N0YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcn
fT7igLk8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNz
PSJkcC1yYW5nZS1sYWJlbCI+JHtzdGFydH3igJMke2VuZH08L3NwYW4+CiAgICAgICAgICAgIDxk
aXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAt
aWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieSsxMiIgdGl0bGU9IuS4i+S4gOmhtSIg
JHtlbmQgPj0gRFBfTUFYX1lFQVIgPyAnZGlzYWJsZWQnIDogJyd9PuKAujwvYnV0dG9uPgogICAg
ICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEt
ZHA9InkrMTAwIiB0aXRsZT0i5ZCOIDEwMCDlubQiICR7ZW5kID49IERQX01BWF9ZRUFSID8gJ2Rp
c2FibGVkJyA6ICcnfT7CuzwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj5gOwogICAgICAgICAg
Y29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IHkgPSBzdGFydDsgeSA8PSBlbmQ7
IHkrKykgewogICAgICAgICAgICBjb25zdCBkaXNhYmxlZCA9IHkgPCB0WTsKICAgICAgICAgICAg
Y29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0geTsKICAgICAgICAgICAg
Y29uc3QgaXNUb2RheSA9IHkgPT09IHRZOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9u
IGNsYXNzPSJkcC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBp
cy1zZWxlY3RlZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC15ZWFyPSIke3l9IiAke2Rp
c2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke3l9PC9idXR0b24+YCk7CiAgICAgICAgICB9CiAg
ICAgICAgICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2lu
KCcnKX08L2Rpdj5gOwogICAgICAgIH0gZWxzZSBpZiAoZHAubW9kZSA9PT0gJ21vbnRoJykgewog
ICAgICAgICAgY29uc3QgY2FuUHJldlllYXIgPSBkcC52aWV3WWVhciA+IG1pbkFjdGl2ZVllYXI7
CiAgICAgICAgICBjb25zdCBjYW5OZXh0WWVhciA9IGRwLnZpZXdZZWFyIDwgRFBfTUFYX1lFQVI7
CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNv
bi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibXktcHJldiIgdGl0bGU9IuS4iuS4gOW5tCIg
JHtjYW5QcmV2WWVhciA/ICcnIDogJ2Rpc2FibGVkJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ0by15
ZWFyIiB0aXRsZT0i6YCJ5oup5bm05Lu9Ij4ke2RwLnZpZXdZZWFyfeW5tDwvYnV0dG9uPgogICAg
ICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRw
PSJteS1uZXh0IiB0aXRsZT0i5LiL5LiA5bm0IiAke2Nhbk5leHRZZWFyID8gJycgOiAnZGlzYWJs
ZWQnfT7igLo8L2J1dHRvbj5gOwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAg
IGZvciAobGV0IG0gPSAxOyBtIDw9IDEyOyBtKyspIHsKICAgICAgICAgICAgY29uc3QgZGlzYWJs
ZWQgPSBkcC52aWV3WWVhciA8IHRZIHx8IChkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA8IHRNKTsK
ICAgICAgICAgICAgY29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0gZHAu
dmlld1llYXIgJiYgc2VsUGFydHNbMV0gPT09IG07CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkg
PSBkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA9PT0gdE07CiAgICAgICAgICAgIGNlbGxzLnB1c2go
YDxidXR0b24gY2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNT
ZWwgPyAnIGlzLXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLW1vbnRoPSIk
e219IiAke2Rpc2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke2195pyIPC9idXR0b24+YCk7CiAg
ICAgICAgICB9CiAgICAgICAgICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+
JHtjZWxscy5qb2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25z
dCBhdE1pbk1vbnRoID0gZHAudmlld1llYXIgPCB0WSB8fCAoZHAudmlld1llYXIgPT09IHRZICYm
IGRwLnZpZXdNb250aCA8PSB0TSkgfHwgKGRwLnZpZXdZZWFyIDw9IERQX01JTl9ZRUFSICYmIGRw
LnZpZXdNb250aCA8PSAxKTsKICAgICAgICAgIGNvbnN0IGF0TWF4TW9udGggPSBkcC52aWV3WWVh
ciA+PSBEUF9NQVhfWUVBUiAmJiBkcC52aWV3TW9udGggPj0gMTI7CiAgICAgICAgICBoZWFkSHRt
bCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRv
biIgZGF0YS1kcD0ibS1wcmV2IiB0aXRsZT0i5LiK5Liq5pyIIiAke2F0TWluTW9udGggPyAnZGlz
YWJsZWQnIDogJyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC10aXRs
ZS1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBl
PSJidXR0b24iIGRhdGEtZHA9InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmll
d1llYXJ95bm0PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUt
YnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InRvLW1vbnRoIiB0aXRsZT0i6YCJ5oup5pyI5Lu9
Ij4ke2RwLnZpZXdNb250aH3mnIg8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAg
ICAgIDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0t
bmV4dCIgdGl0bGU9IuS4i+S4quaciCIgJHthdE1heE1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7i
gLo8L2J1dHRvbj5gOwogICAgICAgICAgY29uc3QgZmlyc3REYXkgPSBuZXcgRGF0ZShEYXRlLlVU
QyhkcC52aWV3WWVhciwgZHAudmlld01vbnRoIC0gMSwgMSkpLmdldFVUQ0RheSgpOwogICAgICAg
ICAgY29uc3QgdG90YWxEYXlzID0gZGF5c0luTW9udGgoZHAudmlld1llYXIsIGRwLnZpZXdNb250
aCk7CiAgICAgICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgaSA9IDA7
IGkgPCBmaXJzdERheTsgaSsrKSBjZWxscy5wdXNoKCc8c3Bhbj48L3NwYW4+Jyk7CiAgICAgICAg
ICBmb3IgKGxldCBkID0gMTsgZCA8PSB0b3RhbERheXM7IGQrKykgewogICAgICAgICAgICBjb25z
dCB5bWQgPSBmbXRZbWQoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCwgZCk7CiAgICAgICAgICAg
IGNvbnN0IGRpc2FibGVkID0geW1kIDwgdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNUb2Rh
eSA9IHltZCA9PT0gdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSB5bWQgPT09IHNl
bFZhbDsKICAgICAgICAgICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNU
b2RheSA/ICcgaXMtdG9kYXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0
eXBlPSJidXR0b24iIGRhdGEtZHAtZGF5PSIke3ltZH0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQn
IDogJyd9PiR7ZH08L2J1dHRvbj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0g
YAogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC13ZWVrZGF5cyI+PHNwYW4+5pelPC9zcGFuPjxz
cGFuPuS4gDwvc3Bhbj48c3Bhbj7kuow8L3NwYW4+PHNwYW4+5LiJPC9zcGFuPjxzcGFuPuWbmzwv
c3Bhbj48c3Bhbj7kupQ8L3NwYW4+PHNwYW4+5YWtPC9zcGFuPjwvZGl2PgogICAgICAgICAgICA8
ZGl2IGNsYXNzPSJkcC1kYXlzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfQoK
ICAgICAgICBkcEVsLmlubmVySFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWhlYWQi
PiR7aGVhZEh0bWx9PC9kaXY+CiAgICAgICAgICAke2JvZHlIdG1sfQogICAgICAgICAgPGRpdiBj
bGFzcz0iZHAtZm9vdCI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXF1aWNrLWdyb3VwIj4K
ICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1kcC1xdWljaz0iMzAiPiszMOWkqTwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImRwLXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNrPSI5MCI+Kzkw
5aSpPC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0
eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9IjF5Ij4rMeW5tDwvYnV0dG9uPgogICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIGNsZWFyIiB0
eXBlPSJidXR0b24iIGRhdGEtZHAtcXVpY2s9ImNsZWFyIj7msLjkuI3ov4fmnJ88L2J1dHRvbj4K
ICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgcG9zaXRpb25EYXRlUGlja2VyKCk7CiAgICAgIH0K
ICAgICAgZnVuY3Rpb24gb3BlbkRhdGVQaWNrZXIoaW5wdXRFbCkgewogICAgICAgIGNvbnN0IHRv
ZGF5UGFydHMgPSBwYXJzZVltZFBhcnRzKGdldFRvZGF5Q24oKSkgfHwgWzIwMjUsIDEsIDFdOwog
ICAgICAgIGNvbnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhpbnB1dEVsLnZhbHVlLnRyaW0o
KSk7CiAgICAgICAgY29uc3QgYmFzZSA9IHNlbFBhcnRzIHx8IHRvZGF5UGFydHM7CiAgICAgICAg
ZHAudGFyZ2V0ID0gaW5wdXRFbDsKICAgICAgICBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01J
Tl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgYmFzZVswXSkpOwogICAgICAgIGRwLnZpZXdN
b250aCA9IE1hdGgubWF4KDEsIE1hdGgubWluKDEyLCBiYXNlWzFdKSk7CiAgICAgICAgZHAueWVh
clBhZ2VTdGFydCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIpOwogICAgICAgIGRwLm1v
ZGUgPSAnZGF5JzsKICAgICAgICBkcC5vcGVuID0gdHJ1ZTsKCiAgICAgICAgY29uc3QgaG9zdCA9
IGlucHV0RWwuY2xvc2VzdCgnZGlhbG9nJykgfHwgZG9jdW1lbnQuYm9keTsKICAgICAgICBpZiAo
ZHBNYXNrLnBhcmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBwZW5kQ2hpbGQoZHBNYXNrKTsKICAg
ICAgICBpZiAoZHBFbC5wYXJlbnROb2RlICE9PSBob3N0KSBob3N0LmFwcGVuZENoaWxkKGRwRWwp
OwogICAgICAgIGRwTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHBFbC5jbGFz
c0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICB9CiAg
ICAgIGZ1bmN0aW9uIGNsb3NlRGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4pIHJl
dHVybjsKICAgICAgICBkcC5vcGVuID0gZmFsc2U7CiAgICAgICAgZHAudGFyZ2V0ID0gbnVsbDsK
ICAgICAgICBkcE1hc2suY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRwRWwuY2xh
c3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICB9CgogICAgICBkcE1hc2suYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCBjbG9zZURhdGVQaWNrZXIpOwogICAgICB3aW5kb3cuYWRkRXZlbnRMaXN0
ZW5lcigncmVzaXplJywgcG9zaXRpb25EYXRlUGlja2VyKTsKICAgICAgZHBFbC5hZGRFdmVudExp
c3RlbmVyKCdjbGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nl
c3QoJ2J1dHRvbicpOwogICAgICAgIGlmICghYnRuIHx8IGJ0bi5kaXNhYmxlZCkgcmV0dXJuOwog
ICAgICAgIGlmIChidG4uZGF0YXNldC5kcCkgewogICAgICAgICAgY29uc3QgYWN0ID0gYnRuLmRh
dGFzZXQuZHA7CiAgICAgICAgICBpZiAoYWN0ID09PSAndG8teWVhcicpIHsgZHAueWVhclBhZ2VT
dGFydCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIpOyBkcC5tb2RlID0gJ3llYXInOyB9
CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd0by1tb250aCcpIHsgZHAubW9kZSA9ICdtb250
aCc7IH0KICAgICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTAwJykgeyBkcC55ZWFyUGFnZVN0
YXJ0ID0gTWF0aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMDApOyB9CiAg
ICAgICAgICBlbHNlIGlmIChhY3QgPT09ICd5LTEyJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0
aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMik7IH0KICAgICAgICAgIGVs
c2UgaWYgKGFjdCA9PT0gJ3krMTInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9N
QVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0ICsgMTIpOyB9CiAgICAgICAgICBlbHNlIGlm
IChhY3QgPT09ICd5KzEwMCcpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWluKERQX01BWF9Z
RUFSIC0gMTEsIGRwLnllYXJQYWdlU3RhcnQgKyAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChh
Y3QgPT09ICdteS1wcmV2JykgeyBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBk
cC52aWV3WWVhciAtIDEpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1uZXh0Jykg
eyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyB9
CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdtLXByZXYnKSB7CiAgICAgICAgICAgIGlmIChk
cC52aWV3TW9udGggPT09IDEpIHsgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwg
ZHAudmlld1llYXIgLSAxKTsgZHAudmlld01vbnRoID0gMTI7IH0KICAgICAgICAgICAgZWxzZSBk
cC52aWV3TW9udGggLT0gMTsKICAgICAgICAgIH0gZWxzZSBpZiAoYWN0ID09PSAnbS1uZXh0Jykg
ewogICAgICAgICAgICBpZiAoZHAudmlld01vbnRoID09PSAxMikgeyBkcC52aWV3WWVhciA9IE1h
dGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyBkcC52aWV3TW9udGggPSAxOyB9
CiAgICAgICAgICAgIGVsc2UgZHAudmlld01vbnRoICs9IDE7CiAgICAgICAgICB9CiAgICAgICAg
ICByZW5kZXJEYXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGlmIChidG4uZGF0YXNldC5kcFllYXIpIHsKICAgICAgICAgIGRwLnZpZXdZZWFyID0gTnVtYmVy
KGJ0bi5kYXRhc2V0LmRwWWVhcik7CiAgICAgICAgICBkcC5tb2RlID0gJ21vbnRoJzsKICAgICAg
ICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAg
ICAgaWYgKGJ0bi5kYXRhc2V0LmRwTW9udGgpIHsKICAgICAgICAgIGRwLnZpZXdNb250aCA9IE51
bWJlcihidG4uZGF0YXNldC5kcE1vbnRoKTsKICAgICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAg
ICAgICAgIHJlbmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAg
ICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRwRGF5KSB7CiAgICAgICAgICBpZiAoZHAudGFyZ2V0KSBk
cC50YXJnZXQudmFsdWUgPSBidG4uZGF0YXNldC5kcERheTsKICAgICAgICAgIGNsb3NlRGF0ZVBp
Y2tlcigpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFz
ZXQuZHBRdWljaykgewogICAgICAgICAgY29uc3QgcSA9IGJ0bi5kYXRhc2V0LmRwUXVpY2s7CiAg
ICAgICAgICBjb25zdCB0b2RheUNuID0gZ2V0VG9kYXlDbigpOwogICAgICAgICAgaWYgKGRwLnRh
cmdldCkgewogICAgICAgICAgICBpZiAocSA9PT0gJ2NsZWFyJykgZHAudGFyZ2V0LnZhbHVlID0g
Jyc7CiAgICAgICAgICAgIGVsc2UgaWYgKHEgPT09ICczMCcpIGRwLnRhcmdldC52YWx1ZSA9IGFk
ZERheXNDbGFtcGVkKHRvZGF5Q24sIDMwKTsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzkw
JykgZHAudGFyZ2V0LnZhbHVlID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgOTApOwogICAgICAg
ICAgICBlbHNlIGlmIChxID09PSAnMXknKSBkcC50YXJnZXQudmFsdWUgPSBhZGRZZWFyc0NsYW1w
ZWQodG9kYXlDbiwgMSk7CiAgICAgICAgICB9CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsK
ICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgWycjZC1leHAnLCAnI2MtZXhwJ10uZm9yRWFjaChz
ZWwgPT4gewogICAgICAgIGNvbnN0IGVsID0gJChzZWwpOwogICAgICAgIGVsLmFkZEV2ZW50TGlz
dGVuZXIoJ2NsaWNrJywgKCkgPT4gb3BlbkRhdGVQaWNrZXIoZWwpKTsKICAgICAgICBlbC5hZGRF
dmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgICBpZiAoZS5rZXkgPT09ICdF
bnRlcicgfHwgZS5rZXkgPT09ICcgJykgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7
CiAgICAgICAgICAgIG9wZW5EYXRlUGlja2VyKGVsKTsKICAgICAgICAgIH0KICAgICAgICB9KTsK
ICAgICAgfSk7CgogICAgICBjcmVhdGVEaWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywg
ZSA9PiB7CiAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHsgZS5wcmV2ZW50RGVmYXVsdCgpOyByZXR1
cm47IH0KICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgp
OwogICAgICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgfQogICAgICB9KTsKICAgICAg
W2RlbGV0ZURpYWxvZywgcmVzZXREaWFsb2ddLmZvckVhY2goZGxnID0+IHsKICAgICAgICBkbGcu
YWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAgICAgICAgICBpZiAoc3RhdGUuYnVz
eSkgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgIH0pOwogICAgICB9KTsKICAgICAgY3JlYXRl
RGlhbG9nLmFkZEV2ZW50TGlzdGVuZXIoJ2Nsb3NlJywgY2xvc2VEYXRlUGlja2VyKTsKCiAgICAg
IGRyYXdlck1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUu
YnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7CiAgICAgICQoJyNkLWNsb3NlJykuYWRkRXZlbnRMaXN0
ZW5lcignY2xpY2snLCAoKSA9PiB7IGlmICghc3RhdGUuYnVzeSkgY2xvc2VEcmF3ZXIoKTsgfSk7
CiAgICAgICQoJyNkLWV4cC1jbGVhcicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4g
eyAkKCcjZC1leHAnKS52YWx1ZSA9ICcnOyBjbG9zZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgIGRv
Y3VtZW50LmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsKICAgICAgICBpZiAoZS5r
ZXkgPT09ICdFc2NhcGUnKSB7CiAgICAgICAgICBpZiAoZHAub3BlbikgewogICAgICAgICAgICBl
LnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAg
ICAgICByZXR1cm47CiAgICAgICAgICB9CiAgICAgICAgICBpZiAoIXN0YXRlLmJ1c3kgJiYgc3Rh
dGUuZHJhd2VyVXNlciAhPT0gbnVsbCAmJiAhcmVzZXREaWFsb2cub3BlbiAmJiAhZGVsZXRlRGlh
bG9nLm9wZW4gJiYgIXJlc2V0UmVzdWx0RGlhbG9nLm9wZW4pIHsKICAgICAgICAgICAgY2xvc2VE
cmF3ZXIoKTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgZnVuY3Rpb24g
cGFyc2VNYnBzSW5wdXQocmF3KSB7CiAgICAgICAgY29uc3QgcyA9IFN0cmluZyhyYXcgPz8gJycp
LnRyaW0oKTsKICAgICAgICBpZiAoIXMpIHJldHVybiAwOwogICAgICAgIGlmICghL15cZCskLy50
ZXN0KHMpKSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBuID0gTnVtYmVyKHMpOwogICAgICAg
IGlmICghTnVtYmVyLmlzU2FmZUludGVnZXIobikgfHwgbiA8IDAgfHwgbiA+IDEwMDAwMCkgcmV0
dXJuIG51bGw7CiAgICAgICAgcmV0dXJuIG47CiAgICAgIH0KCiAgICAgICQoJyNkcmF3ZXItZm9y
bScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJl
dmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+
IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlcikgcmV0
dXJuOwogICAgICAgIGxldCBwYXlsb2FkOwogICAgICAgIGlmICh1c2VyLmlzX2FkbWluKSB7CiAg
ICAgICAgICBwYXlsb2FkID0gewogICAgICAgICAgICBub3RlOiAkKCcjZC1ub3RlJykudmFsdWUu
dHJpbSgpLAogICAgICAgICAgICBzdWJfbW9kZTogJCgnI2QtbW9kZScpLnZhbHVlCiAgICAgICAg
ICB9OwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBleHBpcmVzQXQgPSAkKCcjZC1l
eHAnKS52YWx1ZS50cmltKCk7CiAgICAgICAgICBpZiAoZXhwaXJlc0F0ICYmICEvXlxkezR9LVxk
ezJ9LVxkezJ9JC8udGVzdChleHBpcmVzQXQpKSB7CiAgICAgICAgICAgIHRvYXN0KCfliLDmnJ/m
l6XmnJ/moLzlvI/kuI3mraPnoa7vvIzor7fovpPlhaUgNCDkvY3lubTku73vvIhZWVlZLU1NLURE
77yJJywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIGNv
bnN0IHF1b3RhR2IgPSBOdW1iZXIoJCgnI2QtcXVvdGEnKS52YWx1ZSk7CiAgICAgICAgICBpZiAo
IU51bWJlci5pc0Zpbml0ZShxdW90YUdiKSB8fCBxdW90YUdiIDwgMCkgewogICAgICAgICAgICB0
b2FzdCgn5rWB6YeP6ZmQ6aKd5b+F6aG75Li65LiN5bCP5LqOIDAg55qE5pWw5a2XJywgdHJ1ZSk7
CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgIH0KICAgICAgICAgIGNvbnN0IGRvd25NYnBz
ID0gcGFyc2VNYnBzSW5wdXQoJCgnI2QtZG93bi1tYnBzJykudmFsdWUpOwogICAgICAgICAgY29u
c3QgdXBNYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2QtdXAtbWJwcycpLnZhbHVlKTsKICAgICAg
ICAgIGlmIChkb3duTWJwcyA9PT0gbnVsbCB8fCB1cE1icHMgPT09IG51bGwpIHsKICAgICAgICAg
ICAgdG9hc3QoJ+e9kemAn+S4iumZkOivt+Whq+WGmSAw4oCTMTAwMDAwIOS5i+mXtOeahOaVtOaV
sO+8iDAg6KGo56S65LiN6ZmQ6YCf77yJJywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybjsKICAg
ICAgICAgIH0KICAgICAgICAgIHBheWxvYWQgPSB7CiAgICAgICAgICAgIHF1b3RhX2diOiBxdW90
YUdiLAogICAgICAgICAgICBub3RlOiAkKCcjZC1ub3RlJykudmFsdWUudHJpbSgpLAogICAgICAg
ICAgICBleHBpcmVzX2F0OiBleHBpcmVzQXQsCiAgICAgICAgICAgIHN1Yl9tb2RlOiAkKCcjZC1t
b2RlJykudmFsdWUsCiAgICAgICAgICAgIHByaW9yaXR5OiAkKCcjZC1wcmlvcml0eScpLnZhbHVl
ID09PSAndmlwJyA/ICd2aXAnIDogJ3N0YW5kYXJkJywKICAgICAgICAgICAgZG93bl9tYnBzOiBk
b3duTWJwcywKICAgICAgICAgICAgdXBfbWJwczogdXBNYnBzLAogICAgICAgICAgICBhc3NpZ25l
ZF9pcHM6IHJlYWRJcFBpY2tlcigkKCcjZC1pcC1saXN0JykpCiAgICAgICAgICB9OwogICAgICAg
IH0KICAgICAgICBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29t
cG9uZW50KHVzZXIudXNlcm5hbWUpfS9wcm9maWxlYCwKICAgICAgICAgICdQQVRDSCcsCiAgICAg
ICAgICBwYXlsb2FkLAogICAgICAgICAgYOW3suabtOaWsCAke3VzZXIudXNlcm5hbWV9IOeahOi1
hOaWmWAsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI2Qtc2F2ZScpLAogICAgICAg
ICAgICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4reKApicsCiAgICAgICAgICAgIG92ZXJsYXlDb250
YWluZXI6IGRyYXdlciwKICAgICAgICAgICAgbG9hZGluZ1RpdGxlOiAn5q2j5Zyo5L+d5a2Y6LWE
5paZ4oCmJywKICAgICAgICAgICAgbG9hZGluZ1N1YjogJ+ato+WcqOWGmeWFpeaVsOaNruW6k+W5
tuabtOaWsOeUqOaIt+iuoumYhScsCiAgICAgICAgICAgIHN1Y2Nlc3NUaXRsZTogJ+i1hOaWmeW3
suS/neWtmCcsCiAgICAgICAgICAgIG9uU3VjY2VzczogKCkgPT4gY2xvc2VEcmF3ZXIoKQogICAg
ICAgICAgfQogICAgICAgICk7CiAgICAgIH0pOwoKICAgICAgJCgnI2QtdG9nZ2xlLWJ0bicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXIg
PSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7
CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4pIHJldHVybjsKICAgICAgICBjb25z
dCBuZXh0RW5hYmxlZCA9ICF1c2VyLmVuYWJsZWQ7CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQg
bXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VyLnVzZXJu
YW1lKX0vc3RhdHVzYCwKICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7IGVuYWJsZWQ6IG5l
eHRFbmFibGVkIH0sCiAgICAgICAgICBg55So5oi3ICR7dXNlci51c2VybmFtZX0g5beyJHtuZXh0
RW5hYmxlZCA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCwKICAgICAgICAgIHsKICAgICAgICAgICAg
YnRuOiAkKCcjZC10b2dnbGUtYnRuJyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiBuZXh0RW5h
YmxlZCA/ICflkK/nlKjkuK3igKYnIDogJ+WBnOeUqOS4reKApicKICAgICAgICAgIH0KICAgICAg
ICApOwogICAgICAgIGlmIChyZXMpIHsKICAgICAgICAgIGNvbnN0IHVwZGF0ZWQgPSBzdGF0ZS51
c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdXNlci51c2VybmFtZSk7CiAgICAgICAgICBp
ZiAodXBkYXRlZCkgJCgnI2QtdG9nZ2xlLWJ0bicpLnRleHRDb250ZW50ID0gdXBkYXRlZC5lbmFi
bGVkID8gJ+WBnOeUqOivpeeUqOaItycgOiAn5ZCv55So6K+l55So5oi3JzsKICAgICAgICB9CiAg
ICAgIH0pOwoKICAgICAgJCgnI2QtcmVzZXQtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2sn
LCAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNlciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVz
ZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJVc2VyKTsKICAgICAgICBpZiAoIXVzZXIgfHwgdXNlci5p
c19hZG1pbikgcmV0dXJuOwogICAgICAgICQoJyNyZXNldC1jb3B5JykudGV4dENvbnRlbnQgPSBg
56Gu6K6k6YeN572uICR7dXNlci51c2VybmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5LiO6IqC54K55a+G
56CB5ZCX77yf6YeN572u5ZCO5pen6K6i6ZiF6ZO+5o6l5ZKM5pen5a+G56CB5bCG56uL5Y2z5aSx
5pWI77yM5bey6L+e5o6l6K6+5aSH5Lya6ams5LiK5pat572R44CCYDsKICAgICAgICByZXNldERp
YWxvZy5zaG93TW9kYWwoKTsKICAgICAgfSk7CgogICAgICAkKCcjcmVzZXQtY29uZmlybScpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXJu
YW1lID0gc3RhdGUuZHJhd2VyVXNlcjsKICAgICAgICBpZiAoIXVzZXJuYW1lKSByZXR1cm47CiAg
ICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVu
dCh1c2VybmFtZSl9L3Jlc2V0LWNyZWRlbnRpYWxzYCwKICAgICAgICAgICdQT1NUJywKICAgICAg
ICAgIHt9LAogICAgICAgICAgJycsCiAgICAgICAgICB7CiAgICAgICAgICAgIGJ0bjogJCgnI3Jl
c2V0LWNvbmZpcm0nKSwKICAgICAgICAgICAgbG9hZGluZ1RleHQ6ICfph43nva7kuK3igKYnLAog
ICAgICAgICAgICBvdmVybGF5Q29udGFpbmVyOiByZXNldERpYWxvZywKICAgICAgICAgICAgbG9h
ZGluZ1RpdGxlOiAn5q2j5Zyo6YeN572u5Yet5o2u4oCmJywKICAgICAgICAgICAgbG9hZGluZ1N1
YjogJ+ato+WcqOi9ruaNouiuoumYheS7pOeJjOS4juiKgueCueWvhueggScsCiAgICAgICAgICAg
IHN1Y2Nlc3NUaXRsZTogJ+WHreaNruW3sumHjee9ricsCiAgICAgICAgICAgIG9uU3VjY2Vzczog
YXN5bmMgcmVzID0+IHsKICAgICAgICAgICAgICBhd2FpdCBzbW9vdGhDbG9zZURpYWxvZyhyZXNl
dERpYWxvZyk7CiAgICAgICAgICAgICAgc3RhdGUucmVzZXRSZXN1bHRVcmwgPSByZXMuc3Vic2Ny
aXB0aW9uIHx8ICcnOwogICAgICAgICAgICAgICQoJyNyZXNldC1yZXN1bHQtY29weScpLnRleHRD
b250ZW50ID0gYOW3sumHjee9riAke3VzZXJuYW1lfSDnmoTorqLpmIXlnLDlnYDkuI7oioLngrnl
r4bnoIHvvIzml6flh63or4Hlt7Lnq4vljbPlpLHmlYjjgIJgOwogICAgICAgICAgICAgICQoJyNy
ZXNldC1yZXN1bHQtdXJsJykudGV4dENvbnRlbnQgPSBzdGF0ZS5yZXNldFJlc3VsdFVybDsKICAg
ICAgICAgICAgICBpZiAoc3RhdGUucmVzZXRSZXN1bHRVcmwpIHsKICAgICAgICAgICAgICAgIGF3
YWl0IGNvcHlUZXh0KHN0YXRlLnJlc2V0UmVzdWx0VXJsLCBgJHt1c2VybmFtZX0g55qE5paw6K6i
6ZiF5Zyw5Z2A5bey6Ieq5Yqo5aSN5Yi2YCk7CiAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAg
ICAgICAgICAgIHRvYXN0KGAke3VzZXJuYW1lfSDnmoTorqLpmIXkuI7lr4bnoIHlt7Lph43nva5g
KTsKICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgcmVzZXRSZXN1bHREaWFsb2cuc2hvd01v
ZGFsKCk7CiAgICAgICAgICAgIH0KICAgICAgICAgIH0KICAgICAgICApOwogICAgICB9KTsKCiAg
ICAgICQoJyNyZXNldC1yZXN1bHQtY29weS1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
ICgpID0+IHsKICAgICAgICBpZiAoc3RhdGUucmVzZXRSZXN1bHRVcmwpIGNvcHlUZXh0KHN0YXRl
LnJlc2V0UmVzdWx0VXJsLCAn5paw6K6i6ZiF5Zyw5Z2A5bey5aSN5Yi2Jyk7CiAgICAgIH0pOwoK
ICAgICAgJCgnI2QtZGVsZXRlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4g
ewogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9
PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyIHx8IHVzZXIuaXNfYWRtaW4p
IHJldHVybjsKICAgICAgICAkKCcjZGVsZXRlLWNvcHknKS50ZXh0Q29udGVudCA9IGDliKDpmaQg
JHt1c2VyLnVzZXJuYW1lfSDlkI7vvIzlhbborqLpmIXlnLDlnYDlkowgSHlzdGVyaWEyIC8gVFVJ
QyDlh63mja7lsIbnq4vljbPlpLHmlYjvvIzmraTmk43kvZzkuI3lj6/mkqTplIDjgIJgOwogICAg
ICAgIGRlbGV0ZURpYWxvZy5zaG93TW9kYWwoKTsKICAgICAgfSk7CgogICAgICAkKCcjZGVsZXRl
LWNvbmZpcm0nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGFzeW5jICgpID0+IHsKICAgICAg
ICBjb25zdCB1c2VybmFtZSA9IHN0YXRlLmRyYXdlclVzZXI7CiAgICAgICAgaWYgKCF1c2VybmFt
ZSkgcmV0dXJuOwogICAgICAgIGF3YWl0IG11dGF0ZSgKICAgICAgICAgIGAvdXNlcnMvJHtlbmNv
ZGVVUklDb21wb25lbnQodXNlcm5hbWUpfWAsCiAgICAgICAgICAnREVMRVRFJywKICAgICAgICAg
IHVuZGVmaW5lZCwKICAgICAgICAgIGDnlKjmiLcgJHt1c2VybmFtZX0g5bey5Yig6ZmkYCwKICAg
ICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjZGVsZXRlLWNvbmZpcm0nKSwKICAgICAgICAg
ICAgbG9hZGluZ1RleHQ6ICfliKDpmaTkuK3igKYnLAogICAgICAgICAgICBvdmVybGF5Q29udGFp
bmVyOiBkZWxldGVEaWFsb2csCiAgICAgICAgICAgIGxvYWRpbmdUaXRsZTogYOato+WcqOWIoOmZ
pCAke3VzZXJuYW1lfeKApmAsCiAgICAgICAgICAgIGxvYWRpbmdTdWI6ICfmraPlnKjmuIXnkIbm
lbDmja7lupPorrDlvZXlubblm57mlLbnq6/lj6MnLAogICAgICAgICAgICBzdWNjZXNzVGl0bGU6
ICfnlKjmiLflt7LliKDpmaQnLAogICAgICAgICAgICBvblN1Y2Nlc3M6IGFzeW5jICgpID0+IHsK
ICAgICAgICAgICAgICBhd2FpdCBzbW9vdGhDbG9zZURpYWxvZyhkZWxldGVEaWFsb2cpOwogICAg
ICAgICAgICAgIGNsb3NlRHJhd2VyKCk7CiAgICAgICAgICAgIH0KICAgICAgICAgIH0KICAgICAg
ICApOwogICAgICB9KTsKCiAgICAgIC8qIENhcmQgJiBUYWJsZSBDbGljayBEZWxlZ2F0aW9uICov
CiAgICAgIGZ1bmN0aW9uIGhhbmRsZVVzZXJBY3Rpb24oZSkgewogICAgICAgIGNvbnN0IGJ0biA9
IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWFjdGlvbl0nKTsKICAgICAgICBpZiAoIWJ0bikgcmV0
dXJuOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFt
ZSA9PT0gYnRuLmRhdGFzZXQudXNlcik7CiAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAg
ICAgaWYgKGJ0bi5kYXRhc2V0LmFjdGlvbiA9PT0gJ2NvcHknKSB7CiAgICAgICAgICBjb3B5VGV4
dCh1c2VyLnN1YnNjcmlwdGlvbiwgYCR7dXNlci51c2VybmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5bey
5aSN5Yi2YCk7CiAgICAgICAgfSBlbHNlIGlmIChidG4uZGF0YXNldC5hY3Rpb24gPT09ICdtYW5h
Z2UnKSB7CiAgICAgICAgICBvcGVuRHJhd2VyKHVzZXIpOwogICAgICAgIH0KICAgICAgfQogICAg
ICBhZG1pblpvbmUuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBoYW5kbGVVc2VyQWN0aW9uKTsK
ICAgICAgY2FyZHNCb3guYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBoYW5kbGVVc2VyQWN0aW9u
KTsKICAgICAgdGFibGVCb2R5LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgaGFuZGxlVXNlckFj
dGlvbik7CgogICAgICAvKiBDcmVhdGUgVXNlciBEaWFsb2cgKi8KICAgICAgJCQoJy5wcmVzZXQt
cm93W2RhdGEtc3BlZWQtdGFyZ2V0XScpLmZvckVhY2gocm93ID0+IHsKICAgICAgICByb3cuYWRk
RXZlbnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAgICAgIGNvbnN0IGJ0biA9IGUudGFy
Z2V0LmNsb3Nlc3QoJy5wcmVzZXQtY2hpcCcpOwogICAgICAgICAgaWYgKCFidG4pIHJldHVybjsK
ICAgICAgICAgIGNvbnN0IHByZWZpeCA9IHJvdy5kYXRhc2V0LnNwZWVkVGFyZ2V0OwogICAgICAg
ICAgY29uc3QgZG93bkVsID0gJChgIyR7cHJlZml4fS1kb3duLW1icHNgKTsKICAgICAgICAgIGNv
bnN0IHVwRWwgPSAkKGAjJHtwcmVmaXh9LXVwLW1icHNgKTsKICAgICAgICAgIGlmIChkb3duRWwp
IGRvd25FbC52YWx1ZSA9IGJ0bi5kYXRhc2V0LmRvd24gfHwgJzAnOwogICAgICAgICAgaWYgKHVw
RWwpIHVwRWwudmFsdWUgPSBidG4uZGF0YXNldC51cCB8fCAnMCc7CiAgICAgICAgfSk7CiAgICAg
IH0pOwoKICAgICAgJCgnI2FkZC11c2VyLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gewogICAgICAgICQoJyNjLXVzZXJuYW1lJykudmFsdWUgPSAnJzsKICAgICAgICAkKCcj
Yy1xdW90YScpLnZhbHVlID0gJzEwMCc7CiAgICAgICAgJCgnI2Mtbm90ZScpLnZhbHVlID0gJyc7
CiAgICAgICAgJCgnI2MtbW9kZScpLnZhbHVlID0gJ2NhbXB1cyc7CiAgICAgICAgJCgnI2MtcHJp
b3JpdHknKS52YWx1ZSA9ICdzdGFuZGFyZCc7CiAgICAgICAgJCgnI2MtZXhwJykudmFsdWUgPSAn
JzsKICAgICAgICAkKCcjYy1kb3duLW1icHMnKS52YWx1ZSA9ICcwJzsKICAgICAgICAkKCcjYy11
cC1tYnBzJykudmFsdWUgPSAnMCc7CiAgICAgICAgcmVuZGVySXBQaWNrZXIoJCgnI2MtaXAtbGlz
dCcpLCBbXSk7CiAgICAgICAgY3JlYXRlRGlhbG9nLnNob3dNb2RhbCgpOwogICAgICAgICQoJyNj
LXVzZXJuYW1lJykuZm9jdXMoKTsKICAgICAgfSk7CiAgICAgICQoJyNjLWV4cC1jbGVhcicpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4geyAkKCcjYy1leHAnKS52YWx1ZSA9ICcnOyBj
bG9zZURhdGVQaWNrZXIoKTsgfSk7CiAgICAgICQoJyNjcmVhdGUtZm9ybScpLmFkZEV2ZW50TGlz
dGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsK
ICAgICAgICBjb25zdCB1c2VybmFtZSA9ICQoJyNjLXVzZXJuYW1lJykudmFsdWUudHJpbSgpOwog
ICAgICAgIGNvbnN0IGV4cGlyZXNBdCA9ICQoJyNjLWV4cCcpLnZhbHVlLnRyaW0oKTsKICAgICAg
ICBpZiAoZXhwaXJlc0F0ICYmICEvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVzdChleHBpcmVzQXQp
KSB7CiAgICAgICAgICB0b2FzdCgn5Yiw5pyf5pel5pyf5qC85byP5LiN5q2j56Gu77yM6K+36L6T
5YWlIDQg5L2N5bm05Lu977yIWVlZWS1NTS1ERO+8iScsIHRydWUpOwogICAgICAgICAgcmV0dXJu
OwogICAgICAgIH0KICAgICAgICBjb25zdCBxdW90YUdiID0gTnVtYmVyKCQoJyNjLXF1b3RhJyku
dmFsdWUpOwogICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKHF1b3RhR2IpIHx8IHF1b3RhR2Ig
PCAwKSB7CiAgICAgICAgICB0b2FzdCgn5rWB6YeP6ZmQ6aKd5b+F6aG75Li65LiN5bCP5LqOIDAg
55qE5pWw5a2XJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNv
bnN0IGRvd25NYnBzID0gcGFyc2VNYnBzSW5wdXQoJCgnI2MtZG93bi1tYnBzJykudmFsdWUpOwog
ICAgICAgIGNvbnN0IHVwTWJwcyA9IHBhcnNlTWJwc0lucHV0KCQoJyNjLXVwLW1icHMnKS52YWx1
ZSk7CiAgICAgICAgaWYgKGRvd25NYnBzID09PSBudWxsIHx8IHVwTWJwcyA9PT0gbnVsbCkgewog
ICAgICAgICAgdG9hc3QoJ+e9kemAn+S4iumZkOivt+Whq+WGmSAw4oCTMTAwMDAwIOS5i+mXtOea
hOaVtOaVsO+8iDAg6KGo56S65LiN6ZmQ6YCf77yJJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47
CiAgICAgICAgfQogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB1c2VybmFtZSwK
ICAgICAgICAgIHF1b3RhX2diOiBxdW90YUdiLAogICAgICAgICAgbm90ZTogJCgnI2Mtbm90ZScp
LnZhbHVlLnRyaW0oKSwKICAgICAgICAgIGV4cGlyZXNfYXQ6IGV4cGlyZXNBdCwKICAgICAgICAg
IHN1Yl9tb2RlOiAkKCcjYy1tb2RlJykudmFsdWUsCiAgICAgICAgICBwcmlvcml0eTogJCgnI2Mt
cHJpb3JpdHknKS52YWx1ZSA9PT0gJ3ZpcCcgPyAndmlwJyA6ICdzdGFuZGFyZCcsCiAgICAgICAg
ICBkb3duX21icHM6IGRvd25NYnBzLAogICAgICAgICAgdXBfbWJwczogdXBNYnBzLAogICAgICAg
ICAgYXNzaWduZWRfaXBzOiByZWFkSXBQaWNrZXIoJCgnI2MtaXAtbGlzdCcpKQogICAgICAgIH07
CiAgICAgICAgYXdhaXQgbXV0YXRlKAogICAgICAgICAgJy91c2VycycsCiAgICAgICAgICAnUE9T
VCcsCiAgICAgICAgICBwYXlsb2FkLAogICAgICAgICAgYOeUqOaItyAke3VzZXJuYW1lfSDlt7Ll
iJvlu7pgLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNjLXN1Ym1pdCcpLAogICAg
ICAgICAgICBsb2FkaW5nVGV4dDogJ+WIm+W7uuS4reKApicsCiAgICAgICAgICAgIG92ZXJsYXlD
b250YWluZXI6IGNyZWF0ZURpYWxvZywKICAgICAgICAgICAgbG9hZGluZ1RpdGxlOiBg5q2j5Zyo
5Yib5bu6ICR7dXNlcm5hbWV94oCmYCwKICAgICAgICAgICAgbG9hZGluZ1N1YjogJ+ato+WcqOWG
meWFpeaVsOaNruW6k+W5tueUn+aIkOWPjOWNj+iuruiKgueCueS4juiuoumYhScsCiAgICAgICAg
ICAgIHN1Y2Nlc3NUaXRsZTogJ+eUqOaIt+W3suWIm+W7uicsCiAgICAgICAgICAgIG9uU3VjY2Vz
czogYXN5bmMgKCkgPT4gewogICAgICAgICAgICAgIGF3YWl0IHNtb290aENsb3NlRGlhbG9nKGNy
ZWF0ZURpYWxvZyk7CiAgICAgICAgICAgIH0KICAgICAgICAgIH0KICAgICAgICApOwogICAgICB9
KTsKCiAgICAgIC8qIERpYWxvZyBjbG9zZSBidXR0b25zICovCiAgICAgICQkKCdbZGF0YS1jbG9z
ZV0nKS5mb3JFYWNoKGJ0biA9PiB7CiAgICAgICAgYnRuLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgKCkgPT4gewogICAgICAgICAgaWYgKHN0YXRlLmJ1c3kpIHJldHVybjsKICAgICAgICAgIGNv
bnN0IGRsZyA9ICQoYCMke2J0bi5kYXRhc2V0LmNsb3NlfWApOwogICAgICAgICAgaWYgKGRsZyAm
JiBkbGcub3BlbikgZGxnLmNsb3NlKCk7CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgLyog
U2V0dGluZ3MgRm9ybSAqLwogICAgICBmdW5jdGlvbiBzeW5jQXV0b0Rpc2FibGVTd2l0Y2goKSB7
CiAgICAgICAgY29uc3Qgc3cgPSAkKCcjc2V0LWF1dG8tZGlzYWJsZScpOwogICAgICAgIHN3LmNs
YXNzTGlzdC50b2dnbGUoJ29uJywgc3RhdGUuYXV0b0Rpc2FibGUpOwogICAgICAgIHN3LnNldEF0
dHJpYnV0ZSgnYXJpYS1jaGVja2VkJywgU3RyaW5nKHN0YXRlLmF1dG9EaXNhYmxlKSk7CiAgICAg
IH0KICAgICAgJCgnI3NldC1hdXRvLWRpc2FibGUnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
ICgpID0+IHsKICAgICAgICBzdGF0ZS5hdXRvRGlzYWJsZSA9ICFzdGF0ZS5hdXRvRGlzYWJsZTsK
ICAgICAgICBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jQXV0b0Rpc2Fi
bGVTd2l0Y2goKTsKICAgICAgfSk7CiAgICAgICQoJyNzZXQtcXVvdGEtdGInKS5hZGRFdmVudExp
c3RlbmVyKCdpbnB1dCcsICgpID0+IHsgc3RhdGUuc2V0dGluZ3NEaXJ0eSA9IHRydWU7IH0pOwog
ICAgICAkKCcjc2V0LXJlc2V0LWRheScpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4g
eyBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7CgogICAgICAkKCcjc2V0dGluZ3MtZm9y
bScpLmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJl
dmVudERlZmF1bHQoKTsKICAgICAgICBjb25zdCBxdW90YVRiID0gTnVtYmVyKCQoJyNzZXQtcXVv
dGEtdGInKS52YWx1ZSk7CiAgICAgICAgY29uc3QgcmVzZXREYXlSYXcgPSAkKCcjc2V0LXJlc2V0
LWRheScpLnZhbHVlLnRyaW0oKTsKICAgICAgICBjb25zdCByZXNldERheSA9IC9eXGQrJC8udGVz
dChyZXNldERheVJhdykgPyBOdW1iZXIocmVzZXREYXlSYXcpIDogTmFOOwogICAgICAgIGlmICgh
TnVtYmVyLmlzRmluaXRlKHF1b3RhVGIpIHx8IHF1b3RhVGIgPD0gMCkgewogICAgICAgICAgdG9h
c3QoJ+acjeWKoeWZqOaciOa1gemHj+S4iumZkOW/hemhu+Wkp+S6jiAwJywgdHJ1ZSk7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmICghTnVtYmVyLmlzSW50ZWdlcihyZXNl
dERheSkgfHwgcmVzZXREYXkgPCAxIHx8IHJlc2V0RGF5ID4gMzEpIHsKICAgICAgICAgIHRvYXN0
KCfotKbljZXph43nva7ml6Xlv4XpobvkuLogMeKAkzMxIOS5i+mXtOeahOaVtOaVsCcsIHRydWUp
OwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBt
dXRhdGUoCiAgICAgICAgICAnL3NlcnZlci1xdW90YScsCiAgICAgICAgICAnUEFUQ0gnLAogICAg
ICAgICAgewogICAgICAgICAgICBxdW90YV90YjogcXVvdGFUYiwKICAgICAgICAgICAgYmlsbGlu
Z19yZXNldF9kYXk6IHJlc2V0RGF5LAogICAgICAgICAgICBhdXRvX2Rpc2FibGVfb3Zlcl9xdW90
YTogc3RhdGUuYXV0b0Rpc2FibGUKICAgICAgICAgIH0sCiAgICAgICAgICAn6LSm5Y2V5LiO6YWN
6aKd6K6+572u5bey5L+d5a2YJywKICAgICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjc2V0
dGluZ3Mtc3VibWl0JyksCiAgICAgICAgICAgIGxvYWRpbmdUZXh0OiAn5L+d5a2Y5Lit4oCmJwog
ICAgICAgICAgfQogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgc3RhdGUuc2V0dGluZ3NEaXJ0
eSA9IGZhbHNlOwogICAgICB9KTsKCiAgICAgIC8qIFFvUyBTZXR0aW5ncyBGb3JtICovCiAgICAg
IGZ1bmN0aW9uIHN5bmNRb3NTd2l0Y2goKSB7CiAgICAgICAgY29uc3Qgc3cgPSAkKCcjc2V0LXFv
cy1lbmFibGVkJyk7CiAgICAgICAgaWYgKCFzdykgcmV0dXJuOwogICAgICAgIHN3LmNsYXNzTGlz
dC50b2dnbGUoJ29uJywgc3RhdGUucW9zRW5hYmxlZCk7CiAgICAgICAgc3cuc2V0QXR0cmlidXRl
KCdhcmlhLWNoZWNrZWQnLCBTdHJpbmcoc3RhdGUucW9zRW5hYmxlZCkpOwogICAgICB9CiAgICAg
IGZ1bmN0aW9uIHN5bmNRb3NQcm9maWxlQnV0dG9ucygpIHsKICAgICAgICAkJCgnI3Fvcy1wcm9m
aWxlcyBidXR0b25bZGF0YS1xb3MtcHJvZmlsZV0nKS5mb3JFYWNoKGJ0biA9PiB7CiAgICAgICAg
ICBidG4uY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYnRuLmRhdGFzZXQucW9zUHJvZmlsZSA9
PT0gc3RhdGUucW9zUHJvZmlsZSk7CiAgICAgICAgfSk7CiAgICAgIH0KICAgICAgZnVuY3Rpb24g
c3luY1Fvc1Zpc3VhbHMoKSB7CiAgICAgICAgY29uc3QgYmFkZ2UgPSAkKCcjcW9zLXRjLWJhZGdl
Jyk7CiAgICAgICAgaWYgKGJhZGdlKSB7CiAgICAgICAgICBpZiAoc3RhdGUudGNTdXBwb3J0ZWQp
IHsKICAgICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0gJ2JhZGdlIGdvb2QnOwogICAgICAgICAg
ICBiYWRnZS50ZXh0Q29udGVudCA9ICflhoXmoLggdGMg5bey5bCx57uqJzsKICAgICAgICAgIH0g
ZWxzZSB7CiAgICAgICAgICAgIGJhZGdlLmNsYXNzTmFtZSA9ICdiYWRnZSB3YXJuJzsKICAgICAg
ICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5LuF5pSv5oyBIEh5MiDljY/orq7pmZDpgJ8nOwog
ICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBjb25zdCB3ID0gc3RhdGUucW9zV2VpZ2h0cyB8
fCB7IGFkbWluOiA0NSwgdmlwOiAzNSwgc3RhbmRhcmQ6IDIwIH07CiAgICAgICAgY29uc3QgYSA9
IE1hdGgubWF4KDAsIE51bWJlcih3LmFkbWluIHx8IDQ1KSk7CiAgICAgICAgY29uc3QgdiA9IE1h
dGgubWF4KDAsIE51bWJlcih3LnZpcCB8fCAzNSkpOwogICAgICAgIGNvbnN0IHMgPSBNYXRoLm1h
eCgwLCBOdW1iZXIody5zdGFuZGFyZCB8fCAyMCkpOwogICAgICAgIGNvbnN0IHN1bSA9IE1hdGgu
bWF4KDEsIGEgKyB2ICsgcyk7CiAgICAgICAgJCgnI3Fvcy1zZWctYWRtaW4nKS5zdHlsZS53aWR0
aCA9IGAkeyhhIC8gc3VtICogMTAwKS50b0ZpeGVkKDEpfSVgOwogICAgICAgICQoJyNxb3Mtc2Vn
LXZpcCcpLnN0eWxlLndpZHRoID0gYCR7KHYgLyBzdW0gKiAxMDApLnRvRml4ZWQoMSl9JWA7CiAg
ICAgICAgJCgnI3Fvcy1zZWctc3RkJykuc3R5bGUud2lkdGggPSBgJHsocyAvIHN1bSAqIDEwMCku
dG9GaXhlZCgxKX0lYDsKICAgICAgICAkKCcjcW9zLWxibC1hZG1pbicpLnRleHRDb250ZW50ID0g
YOeuoeeQhuWRmCAke2F9JSAocHJpbyAwKWA7CiAgICAgICAgJCgnI3Fvcy1sYmwtdmlwJykudGV4
dENvbnRlbnQgPSBg6auY57qnICR7dn0lIChwcmlvIDEpYDsKICAgICAgICAkKCcjcW9zLWxibC1z
dGQnKS50ZXh0Q29udGVudCA9IGDmma7pgJogJHtzfSUgKHByaW8gMilgOwogICAgICB9CiAgICAg
ICQoJyNzZXQtcW9zLWVuYWJsZWQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsK
ICAgICAgICBzdGF0ZS5xb3NFbmFibGVkID0gIXN0YXRlLnFvc0VuYWJsZWQ7CiAgICAgICAgc3Rh
dGUucW9zRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNRb3NTd2l0Y2goKTsKICAgICAgfSk7CiAg
ICAgICQoJyNzZXQtcW9zLW1icHMnKS5hZGRFdmVudExpc3RlbmVyKCdpbnB1dCcsICgpID0+IHsg
c3RhdGUucW9zRGlydHkgPSB0cnVlOyB9KTsKICAgICAgJCgnI3Fvcy1wcmVzZXRzJykuYWRkRXZl
bnRMaXN0ZW5lcignY2xpY2snLCBlID0+IHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5j
bG9zZXN0KCdidXR0b25bZGF0YS1xb3MtbWJwc10nKTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJu
OwogICAgICAgICQoJyNzZXQtcW9zLW1icHMnKS52YWx1ZSA9IGJ0bi5kYXRhc2V0LnFvc01icHM7
CiAgICAgICAgc3RhdGUucW9zRGlydHkgPSB0cnVlOwogICAgICB9KTsKICAgICAgJCgnI3Fvcy1w
cm9maWxlcycpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgZSA9PiB7CiAgICAgICAgY29uc3Qg
YnRuID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uW2RhdGEtcW9zLXByb2ZpbGVdJyk7CiAgICAg
ICAgaWYgKCFidG4pIHJldHVybjsKICAgICAgICBjb25zdCBwcm9mID0gYnRuLmRhdGFzZXQucW9z
UHJvZmlsZTsKICAgICAgICBpZiAoIVFPU19QUk9GSUxFU1twcm9mXSkgcmV0dXJuOwogICAgICAg
IHN0YXRlLnFvc1Byb2ZpbGUgPSBwcm9mOwogICAgICAgIHN0YXRlLnFvc1dlaWdodHMgPSB7CiAg
ICAgICAgICBhZG1pbjogUU9TX1BST0ZJTEVTW3Byb2ZdLmFkbWluLAogICAgICAgICAgdmlwOiBR
T1NfUFJPRklMRVNbcHJvZl0udmlwLAogICAgICAgICAgc3RhbmRhcmQ6IFFPU19QUk9GSUxFU1tw
cm9mXS5zdGFuZGFyZAogICAgICAgIH07CiAgICAgICAgc3RhdGUucW9zRGlydHkgPSB0cnVlOwog
ICAgICAgIHN5bmNRb3NQcm9maWxlQnV0dG9ucygpOwogICAgICAgIHN5bmNRb3NWaXN1YWxzKCk7
CiAgICAgIH0pOwogICAgICAkKCcjcW9zLWZvcm0nKS5hZGRFdmVudExpc3RlbmVyKCdzdWJtaXQn
LCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAgY29uc3Qg
cmF3ID0gJCgnI3NldC1xb3MtbWJwcycpLnZhbHVlLnRyaW0oKTsKICAgICAgICBjb25zdCBxb3NN
YnBzID0gL15cZCskLy50ZXN0KHJhdykgPyBOdW1iZXIocmF3KSA6IE5hTjsKICAgICAgICBpZiAo
IU51bWJlci5pc0ludGVnZXIocW9zTWJwcykgfHwgcW9zTWJwcyA8IDEwIHx8IHFvc01icHMgPiAx
MDAwMCkgewogICAgICAgICAgdG9hc3QoJ+acjeWKoeWZqOWHuuermeaAu+W4puWuveWfuuWHhuW/
hemhu+S4uiAxMOKAkzEwMDAwIOS5i+mXtOeahOaVtOaVsO+8iE1icHPvvIknLCB0cnVlKTsKICAg
ICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRl
KAogICAgICAgICAgJy9zZXJ2ZXItcXVvdGEnLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAg
IHsKICAgICAgICAgICAgcW9zX2VuYWJsZWQ6IHN0YXRlLnFvc0VuYWJsZWQsCiAgICAgICAgICAg
IHFvc190b3RhbF9tYnBzOiBxb3NNYnBzLAogICAgICAgICAgICBxb3NfcHJvZmlsZTogc3RhdGUu
cW9zUHJvZmlsZQogICAgICAgICAgfSwKICAgICAgICAgICdRb1Mg5rWB6YeP5YiG57qn6K6+572u
5bey5L+d5a2YJywKICAgICAgICAgIHsKICAgICAgICAgICAgYnRuOiAkKCcjcW9zLXN1Ym1pdCcp
LAogICAgICAgICAgICBsb2FkaW5nVGV4dDogJ+S/neWtmOS4reKApicKICAgICAgICAgIH0KICAg
ICAgICApOwogICAgICAgIGlmIChyZXMpIHN0YXRlLnFvc0RpcnR5ID0gZmFsc2U7CiAgICAgIH0p
OwoKICAgICAgLyogTmlnaHQgQ2FtcHVzIEZyZWUgV2luZG93IEZvcm0gKi8KICAgICAgZnVuY3Rp
b24gbm9ybWFsaXplSGhtbUlucHV0KHJhdykgewogICAgICAgIGNvbnN0IGNsZWFuZWQgPSBTdHJp
bmcocmF3IHx8ICcnKS50cmltKCkucmVwbGFjZSgv77yaL2csICc6Jyk7CiAgICAgICAgY29uc3Qg
bSA9IC9eKFxkezEsMn0pOihbMC01XVxkKSQvLmV4ZWMoY2xlYW5lZCk7CiAgICAgICAgaWYgKCFt
KSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBoID0gTnVtYmVyKG1bMV0pOwogICAgICAgIGNv
bnN0IG1pbiA9IE51bWJlcihtWzJdKTsKICAgICAgICBpZiAoaCA9PT0gMjQgJiYgbWluID09PSAw
KSByZXR1cm4gJzAwOjAwJzsKICAgICAgICBpZiAoaCA8IDAgfHwgaCA+IDIzKSByZXR1cm4gbnVs
bDsKICAgICAgICByZXR1cm4gYCR7U3RyaW5nKGgpLnBhZFN0YXJ0KDIsICcwJyl9OiR7U3RyaW5n
KG1pbikucGFkU3RhcnQoMiwgJzAnKX1gOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGNvbXB1dGVO
aWdodFByZXZpZXcoc3RhcnRTdHIsIGVuZFN0cikgewogICAgICAgIGNvbnN0IHMgPSBub3JtYWxp
emVIaG1tSW5wdXQoc3RhcnRTdHIpOwogICAgICAgIGNvbnN0IGUgPSBub3JtYWxpemVIaG1tSW5w
dXQoZW5kU3RyKTsKICAgICAgICBpZiAoIXMgfHwgIWUpIHJldHVybiBudWxsOwogICAgICAgIGNv
bnN0IFtzaCwgc21dID0gcy5zcGxpdCgnOicpLm1hcChOdW1iZXIpOwogICAgICAgIGNvbnN0IFtl
aCwgZW1dID0gZS5zcGxpdCgnOicpLm1hcChOdW1iZXIpOwogICAgICAgIGNvbnN0IHNNaW4gPSBz
aCAqIDYwICsgc207CiAgICAgICAgY29uc3QgZU1pbiA9IGVoICogNjAgKyBlbTsKICAgICAgICBp
ZiAoc01pbiA9PT0gZU1pbikgcmV0dXJuIG51bGw7CiAgICAgICAgY29uc3QgZHVyID0gKGVNaW4g
LSBzTWluICsgMTQ0MCkgJSAxNDQwOwogICAgICAgIGlmIChkdXIgPCAxMCB8fCBkdXIgPiAxNDMw
KSByZXR1cm4gbnVsbDsKICAgICAgICBjb25zdCBlZmZTID0gKHNNaW4gKyAxKSAlIDE0NDA7CiAg
ICAgICAgY29uc3QgZWZmRSA9IChlTWluIC0gMyArIDE0NDApICUgMTQ0MDsKICAgICAgICBjb25z
dCBmbXQgPSBtID0+IGAke1N0cmluZyhNYXRoLmZsb29yKG0gLyA2MCkpLnBhZFN0YXJ0KDIsICcw
Jyl9OiR7U3RyaW5nKG0gJSA2MCkucGFkU3RhcnQoMiwgJzAnKX1gOwogICAgICAgIHJldHVybiB7
IHN0YXJ0OiBzLCBlbmQ6IGUsIGVmZlN0YXJ0OiBmbXQoZWZmUyksIGVmZkVuZDogZm10KGVmZkUp
IH07CiAgICAgIH0KICAgICAgZnVuY3Rpb24gc3luY05pZ2h0RnJlZVN3aXRjaCgpIHsKICAgICAg
ICBjb25zdCBzdyA9ICQoJyNzZXQtbmlnaHQtZW5hYmxlZCcpOwogICAgICAgIGlmICghc3cpIHJl
dHVybjsKICAgICAgICBzdy5jbGFzc0xpc3QudG9nZ2xlKCdvbicsIHN0YXRlLm5pZ2h0RnJlZUVu
YWJsZWQpOwogICAgICAgIHN3LnNldEF0dHJpYnV0ZSgnYXJpYS1jaGVja2VkJywgU3RyaW5nKHN0
YXRlLm5pZ2h0RnJlZUVuYWJsZWQpKTsKICAgICAgfQogICAgICBmdW5jdGlvbiBzeW5jTmlnaHRG
cmVlVmlzdWFscygpIHsKICAgICAgICBjb25zdCBiYWRnZSA9ICQoJyNuaWdodC1mcmVlLWJhZGdl
Jyk7CiAgICAgICAgY29uc3QgaGVscEVsID0gJCgnI25pZ2h0LWZyZWUtaGVscCcpOwogICAgICAg
IGNvbnN0IHByZXZpZXcgPSBjb21wdXRlTmlnaHRQcmV2aWV3KCQoJyNzZXQtbmlnaHQtc3RhcnQn
KS52YWx1ZSwgJCgnI3NldC1uaWdodC1lbmQnKS52YWx1ZSk7CiAgICAgICAgY29uc3QgZWZmU3Rh
cnQgPSBwcmV2aWV3ID8gcHJldmlldy5lZmZTdGFydCA6IChzdGF0ZS5uaWdodEZyZWVFZmZlY3Rp
dmVTdGFydCB8fCAnMDA6MDEnKTsKICAgICAgICBjb25zdCBlZmZFbmQgPSBwcmV2aWV3ID8gcHJl
dmlldy5lZmZFbmQgOiAoc3RhdGUubmlnaHRGcmVlRWZmZWN0aXZlRW5kIHx8ICcwNDo1NycpOwog
ICAgICAgIGNvbnN0IHJhd0VuZCA9IHByZXZpZXcgPyBwcmV2aWV3LmVuZCA6IChzdGF0ZS5uaWdo
dEZyZWVFbmQgfHwgJzA1OjAwJyk7CiAgICAgICAgaWYgKGJhZGdlKSB7CiAgICAgICAgICBpZiAo
IXN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQpIHsKICAgICAgICAgICAgYmFkZ2UuY2xhc3NOYW1lID0g
J2JhZGdlJzsKICAgICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSAn5bey5YWz6ZetJzsKICAg
ICAgICAgIH0gZWxzZSBpZiAoc3RhdGUubmlnaHRGcmVlQWN0aXZlTm93ICYmICFzdGF0ZS5uaWdo
dEZyZWVEaXJ0eSkgewogICAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZ29vZCc7
CiAgICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gYPCfjJkg55Sf5pWI5Lit77yIJHtlZmZT
dGFydH3igJMke2VmZkVuZH3vvIlgOwogICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgYmFk
Z2UuY2xhc3NOYW1lID0gJ2JhZGdlIHdhcm4nOwogICAgICAgICAgICBiYWRnZS50ZXh0Q29udGVu
dCA9IGDlvoXlkb3kuK3vvIgke2VmZlN0YXJ0feKAkyR7ZWZmRW5kfeeUn+aViO+8iWA7CiAgICAg
ICAgICB9CiAgICAgICAgfQogICAgICAgIGlmIChoZWxwRWwpIHsKICAgICAgICAgIGhlbHBFbC50
ZXh0Q29udGVudCA9IGDpmLLorqHotLnlronlhajnvJPlhrLvvJrlrqLmiLfnq6/mr482MOenkuiH
quWKqOWQjOatpe+8jOacjeWKoeerr+WunumZheS6jiR7ZWZmU3RhcnR95byA5ZCv55u06L+e44CB
JHtlZmZFbmR95o+Q5YmNM+WIhumSn+WIh+Wbnue6r0lQdjblhY3mtYHvvIzpmLLmraIke3Jhd0Vu
ZH3orqHotLnmgaLlpI3lkI7lgbfot5HmoKHlm63nvZHmtYHph4/jgILpppbmrKHljYfnuqflkI7o
r7forqnlt7Llr7zlhaXml6forqLpmIXnmoTlrqLmiLfnq6/ngrnkuIDmrKHjgIzliLfmlrDorqLp
mIXjgI3vvIjmraTlkI7mr4/lpKnliLDngrnoh6rliqjliIfmjaLvvInvvJvliIflm57ml7ZDbGFz
aOS4jeS8muS4u+WKqOaWreW8gOW3suW7uueri+eahOaMgee7rei/nuaOpe+8jOivt+WLv+i3qCR7
cmF3RW5kfeaMguWNlei/nuaOpeebtOi/nuWkp+aWh+S7tuS4i+i9veOAgmA7CiAgICAgICAgfQog
ICAgICB9CiAgICAgICQoJyNzZXQtbmlnaHQtZW5hYmxlZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgKCkgPT4gewogICAgICAgIHN0YXRlLm5pZ2h0RnJlZUVuYWJsZWQgPSAhc3RhdGUubmln
aHRGcmVlRW5hYmxlZDsKICAgICAgICBzdGF0ZS5uaWdodEZyZWVEaXJ0eSA9IHRydWU7CiAgICAg
ICAgc3luY05pZ2h0RnJlZVN3aXRjaCgpOwogICAgICAgIHN5bmNOaWdodEZyZWVWaXN1YWxzKCk7
CiAgICAgIH0pOwogICAgICAkKCcjc2V0LW5pZ2h0LXN0YXJ0JykuYWRkRXZlbnRMaXN0ZW5lcign
aW5wdXQnLCAoKSA9PiB7CiAgICAgICAgc3RhdGUubmlnaHRGcmVlRGlydHkgPSB0cnVlOwogICAg
ICAgIHN5bmNOaWdodEZyZWVWaXN1YWxzKCk7CiAgICAgIH0pOwogICAgICAkKCcjc2V0LW5pZ2h0
LWVuZCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4gewogICAgICAgIHN0YXRlLm5p
Z2h0RnJlZURpcnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jTmlnaHRGcmVlVmlzdWFscygpOwogICAg
ICB9KTsKICAgICAgJCgnI25pZ2h0LXByZXNldHMnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
IGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRvbltkYXRh
LW5pZ2h0LXN0YXJ0XScpOwogICAgICAgIGlmICghYnRuKSByZXR1cm47CiAgICAgICAgJCgnI3Nl
dC1uaWdodC1zdGFydCcpLnZhbHVlID0gYnRuLmRhdGFzZXQubmlnaHRTdGFydDsKICAgICAgICAk
KCcjc2V0LW5pZ2h0LWVuZCcpLnZhbHVlID0gYnRuLmRhdGFzZXQubmlnaHRFbmQ7CiAgICAgICAg
c3RhdGUubmlnaHRGcmVlRGlydHkgPSB0cnVlOwogICAgICAgIHN5bmNOaWdodEZyZWVWaXN1YWxz
KCk7CiAgICAgIH0pOwogICAgICAkKCcjbmlnaHQtZnJlZS1mb3JtJykuYWRkRXZlbnRMaXN0ZW5l
cignc3VibWl0JywgYXN5bmMgZSA9PiB7CiAgICAgICAgZS5wcmV2ZW50RGVmYXVsdCgpOwogICAg
ICAgIGNvbnN0IHMgPSBub3JtYWxpemVIaG1tSW5wdXQoJCgnI3NldC1uaWdodC1zdGFydCcpLnZh
bHVlKTsKICAgICAgICBjb25zdCBlbmRWYWwgPSBub3JtYWxpemVIaG1tSW5wdXQoJCgnI3NldC1u
aWdodC1lbmQnKS52YWx1ZSk7CiAgICAgICAgaWYgKCFzIHx8ICFlbmRWYWwpIHsKICAgICAgICAg
IHRvYXN0KCfor7fmjIkyNOWwj+aXtuWItkhIOk1N5aGr5YaZ6LW35q2i5pe26Ze077yI5L6L5aaC
MDA6MDDkuI4wNTowMO+8iScsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBjb25zdCBwcmV2aWV3ID0gY29tcHV0ZU5pZ2h0UHJldmlldyhzLCBlbmRWYWwpOwogICAg
ICAgIGlmICghcHJldmlldykgewogICAgICAgICAgdG9hc3QoJ+WFjei0ueaXtuauteaAu+aXtumV
v+mcgOWcqDEw5YiG6ZKf6IezMjPlsI/ml7Y1MOWIhumSn+S5i+mXtO+8jOS4lOi1t+atouaXtumX
tOS4jeiDveebuOWQjCcsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICAkKCcjc2V0LW5pZ2h0LXN0YXJ0JykudmFsdWUgPSBzOwogICAgICAgICQoJyNzZXQtbmlnaHQt
ZW5kJykudmFsdWUgPSBlbmRWYWw7CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAog
ICAgICAgICAgJy9zZXJ2ZXItcXVvdGEnLAogICAgICAgICAgJ1BBVENIJywKICAgICAgICAgIHsK
ICAgICAgICAgICAgbmlnaHRfZnJlZV9lbmFibGVkOiBzdGF0ZS5uaWdodEZyZWVFbmFibGVkLAog
ICAgICAgICAgICBuaWdodF9mcmVlX3N0YXJ0OiBzLAogICAgICAgICAgICBuaWdodF9mcmVlX2Vu
ZDogZW5kVmFsCiAgICAgICAgICB9LAogICAgICAgICAgc3RhdGUubmlnaHRGcmVlRW5hYmxlZAog
ICAgICAgICAgICA/IGDlpJzpl7TlhY3otLnnm7Tov57lt7LlvIDlkK/vvIjlrp7pmYXnlJ/mlYjn
qpflj6MgJHtwcmV2aWV3LmVmZlN0YXJ0feKAkyR7cHJldmlldy5lZmZFbmR977yJYAogICAgICAg
ICAgICA6ICflpJzpl7TlhY3otLnnm7Tov57orr7nva7lt7Lkv53lrZjvvIjlvZPliY3lhbPpl63v
vIknLAogICAgICAgICAgewogICAgICAgICAgICBidG46ICQoJyNuaWdodC1zdWJtaXQnKSwKICAg
ICAgICAgICAgbG9hZGluZ1RleHQ6ICfkv53lrZjkuK3igKYnCiAgICAgICAgICB9CiAgICAgICAg
KTsKICAgICAgICBpZiAocmVzKSB7CiAgICAgICAgICBzdGF0ZS5uaWdodEZyZWVEaXJ0eSA9IGZh
bHNlOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICAvKiBTZXJ2ZXIgSGVhbHRoICg1cyBpbmRl
cGVuZGVudCBwb2xsaW5nIHZpYSBHRVQgYXBpL3N5c3RlbSkgKi8KICAgICAgZnVuY3Rpb24gZm9y
bWF0VXB0aW1lKHNlYykgewogICAgICAgIGlmIChzZWMgPT09IG51bGwgfHwgc2VjID09PSB1bmRl
ZmluZWQgfHwgIU51bWJlci5pc0Zpbml0ZShOdW1iZXIoc2VjKSkgfHwgTnVtYmVyKHNlYykgPCAw
KSByZXR1cm4gJ+KAlCc7CiAgICAgICAgY29uc3QgdG90YWwgPSBNYXRoLmZsb29yKE51bWJlcihz
ZWMpKTsKICAgICAgICBjb25zdCBkID0gTWF0aC5mbG9vcih0b3RhbCAvIDg2NDAwKTsKICAgICAg
ICBjb25zdCBoID0gTWF0aC5mbG9vcigodG90YWwgJSA4NjQwMCkgLyAzNjAwKTsKICAgICAgICBj
b25zdCBtID0gTWF0aC5mbG9vcigodG90YWwgJSAzNjAwKSAvIDYwKTsKICAgICAgICBjb25zdCBz
ID0gdG90YWwgJSA2MDsKICAgICAgICBpZiAoZCA+IDApIHJldHVybiBg5bey6L+Q6KGMICR7ZH3l
pKkgJHtofeWwj+aXtiAke2195YiGYDsKICAgICAgICBpZiAoaCA+IDApIHJldHVybiBg5bey6L+Q
6KGMICR7aH3lsI/ml7YgJHttfeWIhmA7CiAgICAgICAgaWYgKG0gPiAwKSByZXR1cm4gYOW3sui/
kOihjCAke2195YiGICR7c33np5JgOwogICAgICAgIHJldHVybiBg5bey6L+Q6KGMICR7c33np5Jg
OwogICAgICB9CgogICAgICBmdW5jdGlvbiBzZXRTeXNCYXIodmFsSWQsIGJhcklkLCBwY3QpIHsK
ICAgICAgICBjb25zdCB2YWxFbCA9ICQodmFsSWQpOwogICAgICAgIGNvbnN0IGJhckVsID0gJChi
YXJJZCk7CiAgICAgICAgaWYgKHBjdCA9PT0gbnVsbCB8fCBwY3QgPT09IHVuZGVmaW5lZCB8fCAh
TnVtYmVyLmlzRmluaXRlKE51bWJlcihwY3QpKSkgewogICAgICAgICAgdmFsRWwudGV4dENvbnRl
bnQgPSAn4oCUJzsKICAgICAgICAgIGJhckVsLnN0eWxlLndpZHRoID0gJzAlJzsKICAgICAgICAg
IGJhckVsLmNsYXNzTmFtZSA9ICcnOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAg
ICBjb25zdCBuID0gTWF0aC5tYXgoMCwgTWF0aC5taW4oMTAwLCBOdW1iZXIocGN0KSkpOwogICAg
ICAgIHZhbEVsLnRleHRDb250ZW50ID0gYCR7bi50b0ZpeGVkKDEpfSVgOwogICAgICAgIGJhckVs
LnN0eWxlLndpZHRoID0gYCR7bi50b0ZpeGVkKDEpfSVgOwogICAgICAgIGJhckVsLmNsYXNzTmFt
ZSA9IG4gPj0gOTAgPyAnZGFuZ2VyJyA6IG4gPj0gNzUgPyAnd2FybicgOiAnJzsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcmVuZGVyU3lzdGVtKGRhdGEpIHsKICAgICAgICBjb25zdCBzYiA9IGRh
dGEuc2luZ19ib3ggfHwge307CiAgICAgICAgY29uc3QgYmFkZ2UgPSAkKCcjc3lzLXN0YXR1cy1i
YWRnZScpOwogICAgICAgIGNvbnN0IHN0ID0gU3RyaW5nKHNiLmFjdGl2ZV9zdGF0ZSB8fCAndW5r
bm93bicpOwogICAgICAgIGlmIChzdCA9PT0gJ2FjdGl2ZScpIHsKICAgICAgICAgIGJhZGdlLmNs
YXNzTmFtZSA9ICdiYWRnZSBnb29kJzsKICAgICAgICAgIGJhZGdlLnRleHRDb250ZW50ID0gJ+i/
kOihjOS4rSc7CiAgICAgICAgfSBlbHNlIGlmIChzdCA9PT0gJ2RyeS1ydW4nKSB7CiAgICAgICAg
ICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgYWNjZW50JzsKICAgICAgICAgIGJhZGdlLnRleHRD
b250ZW50ID0gJ+aymeebkumihOiniCc7CiAgICAgICAgfSBlbHNlIGlmIChzdCA9PT0gJ2luYWN0
aXZlJyB8fCBzdCA9PT0gJ2ZhaWxlZCcgfHwgc3QgPT09ICdkZWFjdGl2YXRpbmcnKSB7CiAgICAg
ICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2UgZGFuZ2VyJzsKICAgICAgICAgIGJhZGdlLnRl
eHRDb250ZW50ID0gJ+W3suWBnOatoic7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIGJhZGdl
LmNsYXNzTmFtZSA9ICdiYWRnZSc7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9IHN0ID09
PSAndW5rbm93bicgPyAn54q25oCB5pyq55+lJyA6IHN0OwogICAgICAgIH0KICAgICAgICAkKCcj
c3lzLXVwdGltZScpLnRleHRDb250ZW50ID0gZm9ybWF0VXB0aW1lKHNiLnVwdGltZV9zZWNvbmRz
KTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtY3B1LXZhbCcsICcjc3lzLWNwdS1iYXInLCBkYXRh
LmNwdV9wZXJjZW50KTsKICAgICAgICBzZXRTeXNCYXIoJyNzeXMtbWVtLXZhbCcsICcjc3lzLW1l
bS1iYXInLCBkYXRhLm1lbW9yeSA/IGRhdGEubWVtb3J5LnBlcmNlbnQgOiBudWxsKTsKICAgICAg
ICBzZXRTeXNCYXIoJyNzeXMtZGlzay12YWwnLCAnI3N5cy1kaXNrLWJhcicsIGRhdGEuZGlzayA/
IGRhdGEuZGlzay5wZXJjZW50IDogbnVsbCk7CgogICAgICAgIGNvbnN0IHBhcnRzID0gW107CiAg
ICAgICAgaWYgKGRhdGEubWVtb3J5ICYmIGRhdGEubWVtb3J5LnRvdGFsX2J5dGVzKSB7CiAgICAg
ICAgICBwYXJ0cy5wdXNoKGDlhoXlrZggJHtmb3JtYXRCeXRlcyhkYXRhLm1lbW9yeS51c2VkX2J5
dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRhdGEubWVtb3J5LnRvdGFsX2J5dGVzKX1gKTsKICAgICAg
ICB9CiAgICAgICAgaWYgKGRhdGEuZGlzayAmJiBkYXRhLmRpc2sudG90YWxfYnl0ZXMpIHsKICAg
ICAgICAgIHBhcnRzLnB1c2goYOejgeebmCAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlzay51c2VkX2J5
dGVzKX0gLyAke2Zvcm1hdEJ5dGVzKGRhdGEuZGlzay50b3RhbF9ieXRlcyl9YCk7CiAgICAgICAg
fQogICAgICAgICQoJyNzeXMtZGV0YWlsJykudGV4dENvbnRlbnQgPSBwYXJ0cy5sZW5ndGgKICAg
ICAgICAgID8gYCR7cGFydHMuam9pbignIMK3ICcpfSDCtyDmr48gNSDnp5LliLfmlrBgCiAgICAg
ICAgICA6IChzdCA9PT0gJ2RyeS1ydW4nID8gJ+aymeebkumihOiniOaooeW8j++8iOaXoOWuv+S4
u+acuui1hOa6kOaVsOaNru+8iScgOiAn5b2T5YmN546v5aKD5pqC5LiN5pSv5oyB5Li75py66LWE
5rqQ6YeH6ZuGJyk7CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWRTeXN0ZW0oKSB7
CiAgICAgICAgaWYgKHN0YXRlLnN5c0xvYWRpbmcpIHJldHVybjsKICAgICAgICBzdGF0ZS5zeXNM
b2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0
IHJlcXVlc3QoJy9zeXN0ZW0nKTsKICAgICAgICAgIHJlbmRlclN5c3RlbShkYXRhKTsKICAgICAg
ICB9IGNhdGNoIChfKSB7CiAgICAgICAgICAkKCcjc3lzLWRldGFpbCcpLnRleHRDb250ZW50ID0g
J+WBpeW6t+ebkeaOp+aaguaXtuS4jeWPr+eUqO+8jOWwhuiHquWKqOmHjeivleKApic7CiAgICAg
ICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLnN5c0xvYWRpbmcgPSBmYWxzZTsKICAgICAg
ICB9CiAgICAgIH0KCiAgICAgIC8qIERpcmVjdCBSdWxlcyAoTGVmdC1SaWdodCBTcGxpdCBQYW5l
ICsgZVRMRCsxIE5vcm1hbGl6YXRpb24pICovCiAgICAgIGNvbnN0IE1VTFRJX1BBUlRfU1VGRklY
RVMgPSBuZXcgU2V0KFsKICAgICAgICAnZWR1LmNuJywgJ2dvdi5jbicsICdjb20uY24nLCAnbmV0
LmNuJywgJ29yZy5jbicsICdhYy5jbicsICdtaWwuY24nLAogICAgICAgICdjby51aycsICdhYy51
aycsICdvcmcudWsnLCAnZ292LnVrJywKICAgICAgICAnY28uanAnLCAnYWMuanAnLCAnbmUuanAn
LCAnb3IuanAnLCAnZ28uanAnLAogICAgICAgICdjb20uaGsnLCAnZWR1LmhrJywgJ2dvdi5oaycs
ICdvcmcuaGsnLAogICAgICAgICdjb20udHcnLCAnZWR1LnR3JywgJ2dvdi50dycsICdvcmcudHcn
LAogICAgICAgICdjb20uYXUnLCAnZWR1LmF1JywgJ2dvdi5hdScsCiAgICAgICAgJ2NvbS5zZycs
ICdlZHUuc2cnLAogICAgICAgICdjby5rcicsICdhYy5rcicKICAgICAgXSk7CgogICAgICBjb25z
dCBEUl9HUk9VUF9NRVRBID0gewogICAgICAgIGNuX3BhcGVyczogeyB0aXRsZTogJ+S4reaWh+iu
uuaWh+W6kycsIGRlc2M6ICfnn6XnvZEgLyDkuIfmlrkgLyDnu7Tmma4gLyDotoXmmJ/nrYknIH0s
CiAgICAgICAgZW5fcGFwZXJzOiB7IHRpdGxlOiAn6Iux5paH6K665paH5bqTJywgZGVzYzogJ0lF
RUUgLyBFbHNldmllciAvIFNwcmluZ2VyIC8gTmF0dXJlIOetiScgfSwKICAgICAgICBjYW1wdXNf
Y29tbW9uOiB7IHRpdGxlOiAn5pWZ6IKy572RIGVkdS5jbicsIGRlc2M6ICflhajlm73pq5jmoKHl
j4rnp5HnoJTpmaLmiYDln5/lkI0nIH0sCiAgICAgICAgY3VzdG9tOiB7IHRpdGxlOiAn6Ieq5a6a
5LmJ55u06L+e572R56uZJywgZGVzYzogJ+aJi+WKqOa3u+WKoOeahOWFtuS7luiuuuaWh+aIluag
oeWbreermeeCuScgfQogICAgICB9OwoKICAgICAgZnVuY3Rpb24gbm9ybWFsaXplUm9vdERvbWFp
bihyYXcpIHsKICAgICAgICBsZXQgcyA9IFN0cmluZyhyYXcgfHwgJycpLnRyaW0oKTsKICAgICAg
ICBpZiAoIXMpIHJldHVybiAnJzsKICAgICAgICBzID0gcy5yZXBsYWNlKC9eLVxzKi8sICcnKS50
cmltKCk7CiAgICAgICAgY29uc3QgcnVsZU1hdGNoID0gL15ET01BSU4oPzotU1VGRklYKT9ccyos
XHMqKFteLFxzI10rKS9pLmV4ZWMocyk7CiAgICAgICAgaWYgKHJ1bGVNYXRjaCkgcyA9IHJ1bGVN
YXRjaFsxXS50cmltKCk7CiAgICAgICAgcyA9IHMucmVwbGFjZSgvXlthLXpBLVpdW2EtekEtWjAt
OSsuLV0qOlwvXC8vLCAnJyk7CiAgICAgICAgcyA9IHMuc3BsaXQoL1svPyNdLylbMF07CiAgICAg
ICAgaWYgKHMuaW5jbHVkZXMoJ0AnKSkgcyA9IHMuc3BsaXQoJ0AnKS5wb3AoKTsKICAgICAgICBp
ZiAocy5zdGFydHNXaXRoKCdbJykpIHJldHVybiAnJzsKICAgICAgICBzID0gcy5zcGxpdCgnOicp
WzBdLnRvTG93ZXJDYXNlKCkucmVwbGFjZSgvXlwuK3xcLiskL2csICcnKTsKICAgICAgICBpZiAo
IXMgfHwgcy5sZW5ndGggPiAyNTMgfHwgIXMuaW5jbHVkZXMoJy4nKSkgcmV0dXJuICcnOwogICAg
ICAgIGlmICgvXlxkKyg/OlwuXGQrKXszfSQvLnRlc3QocykpIHJldHVybiAnJzsKICAgICAgICBj
b25zdCBsYWJlbHMgPSBzLnNwbGl0KCcuJyk7CiAgICAgICAgZm9yIChjb25zdCBsYmwgb2YgbGFi
ZWxzKSB7CiAgICAgICAgICBpZiAoIS9eW2EtejAtOV0oPzpbYS16MC05LV17MCw2MX1bYS16MC05
XSk/JC8udGVzdChsYmwpKSByZXR1cm4gJyc7CiAgICAgICAgfQogICAgICAgIGlmICghL1thLXpd
Ly50ZXN0KGxhYmVsc1tsYWJlbHMubGVuZ3RoIC0gMV0pKSByZXR1cm4gJyc7CiAgICAgICAgaWYg
KE1VTFRJX1BBUlRfU1VGRklYRVMuaGFzKHMpKSByZXR1cm4gczsKICAgICAgICBpZiAobGFiZWxz
Lmxlbmd0aCA+PSAzICYmIE1VTFRJX1BBUlRfU1VGRklYRVMuaGFzKGxhYmVscy5zbGljZSgtMiku
am9pbignLicpKSkgewogICAgICAgICAgcmV0dXJuIGxhYmVscy5zbGljZSgtMykuam9pbignLicp
OwogICAgICAgIH0KICAgICAgICByZXR1cm4gbGFiZWxzLnNsaWNlKC0yKS5qb2luKCcuJyk7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIGdldEdyb3VwSWRzKCkgewogICAgICAgIGNvbnN0IGlkcyA9
IEFycmF5LmlzQXJyYXkoc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMpICYmIHN0YXRlLmRyRGF0YS5h
bGxfZ3JvdXBzLmxlbmd0aAogICAgICAgICAgPyBzdGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAg
ICAgICAgOiBbJ2NuX3BhcGVycycsICdlbl9wYXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0
b20nXTsKICAgICAgICByZXR1cm4gaWRzOwogICAgICB9CgogICAgICBmdW5jdGlvbiBnZXRQcmVz
ZXRJbmZvKGdpZCkgewogICAgICAgIGNvbnN0IHByZXNldHMgPSBzdGF0ZS5kckRhdGEucHJlc2V0
cyB8fCB7fTsKICAgICAgICBsZXQgZW50cnkgPSBudWxsOwogICAgICAgIGlmIChBcnJheS5pc0Fy
cmF5KHByZXNldHMpKSB7CiAgICAgICAgICBlbnRyeSA9IHByZXNldHMuZmluZChwID0+IHAgJiYg
cC5pZCA9PT0gZ2lkKSB8fCBudWxsOwogICAgICAgIH0gZWxzZSBpZiAocHJlc2V0cyAmJiB0eXBl
b2YgcHJlc2V0cyA9PT0gJ29iamVjdCcpIHsKICAgICAgICAgIGVudHJ5ID0gcHJlc2V0c1tnaWRd
IHx8IG51bGw7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGZhbGxiYWNrID0gRFJfR1JPVVBfTUVU
QVtnaWRdIHx8IHsgdGl0bGU6IGdpZCwgZGVzYzogJycgfTsKICAgICAgICBsZXQgcmF3RG9tYWlu
cyA9IFtdOwogICAgICAgIGlmIChBcnJheS5pc0FycmF5KGVudHJ5KSkgcmF3RG9tYWlucyA9IGVu
dHJ5OwogICAgICAgIGVsc2UgaWYgKGVudHJ5ICYmIHR5cGVvZiBlbnRyeSA9PT0gJ29iamVjdCcp
IHJhd0RvbWFpbnMgPSBlbnRyeS5kb21haW5zIHx8IGVudHJ5LnNpdGVzIHx8IFtdOwogICAgICAg
IGNvbnN0IGRvbWFpbnMgPSByYXdEb21haW5zLm1hcChpdGVtID0+IHsKICAgICAgICAgIGlmICh0
eXBlb2YgaXRlbSA9PT0gJ3N0cmluZycpIHJldHVybiB7IGRvbWFpbjogaXRlbSwgbGFiZWw6IGl0
ZW0gfTsKICAgICAgICAgIHJldHVybiB7IGRvbWFpbjogU3RyaW5nKGl0ZW0uZG9tYWluIHx8ICcn
KSwgbGFiZWw6IFN0cmluZyhpdGVtLmxhYmVsIHx8IGl0ZW0ubmFtZSB8fCBpdGVtLmRvbWFpbiB8
fCAnJykgfTsKICAgICAgICB9KS5maWx0ZXIoaXRlbSA9PiBpdGVtLmRvbWFpbik7CiAgICAgICAg
cmV0dXJuIHsKICAgICAgICAgIGlkOiBnaWQsCiAgICAgICAgICB0aXRsZTogKGVudHJ5ICYmICFB
cnJheS5pc0FycmF5KGVudHJ5KSAmJiAoZW50cnkudGl0bGUgfHwgZW50cnkubmFtZSkpIHx8IGZh
bGxiYWNrLnRpdGxlLAogICAgICAgICAgZGVzYzogKGVudHJ5ICYmICFBcnJheS5pc0FycmF5KGVu
dHJ5KSAmJiBlbnRyeS5kZXNjKSB8fCBmYWxsYmFjay5kZXNjLAogICAgICAgICAgZG9tYWlucwog
ICAgICAgIH07CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIGxvYWREaXJlY3RSdWxlcygp
IHsKICAgICAgICBpZiAoc3RhdGUuZHJMb2FkaW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUuZHJM
b2FkaW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9IGF3YWl0
IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnKTsKICAgICAgICAgIHN0YXRlLmRyRGF0YSA9IHsKICAg
ICAgICAgICAgcHJlc2V0czogZGF0YS5wcmVzZXRzIHx8IHt9LAogICAgICAgICAgICBlbmFibGVk
X2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmVuYWJsZWRfZ3JvdXBzKSA/IGRhdGEuZW5hYmxl
ZF9ncm91cHMgOiBbJ2N1c3RvbSddLAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJh
eS5pc0FycmF5KGRhdGEuZGlzYWJsZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMg
OiBbXSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IEFycmF5LmlzQXJyYXkoZGF0YS5jdXN0
b21fZW50cmllcykgPyBkYXRhLmN1c3RvbV9lbnRyaWVzIDogW10sCiAgICAgICAgICAgIGFsbF9n
cm91cHM6IEFycmF5LmlzQXJyYXkoZGF0YS5hbGxfZ3JvdXBzKSAmJiBkYXRhLmFsbF9ncm91cHMu
bGVuZ3RoCiAgICAgICAgICAgICAgPyBkYXRhLmFsbF9ncm91cHMKICAgICAgICAgICAgICA6IFsn
Y25fcGFwZXJzJywgJ2VuX3BhcGVycycsICdjYW1wdXNfY29tbW9uJywgJ2N1c3RvbSddCiAgICAg
ICAgICB9OwogICAgICAgICAgc3RhdGUuZHJMb2FkZWQgPSB0cnVlOwogICAgICAgICAgcmVuZGVy
RGlyZWN0UnVsZXMoKTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHJ1bGVzTmF2
LmlubmVySFRNTCA9IGA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJweDtjb2xv
cjp2YXIoLS1kYW5nZXIpIj7liqDovb3lpLHotKXvvJoke2VzY2FwZUh0bWwoZXJyLm1lc3NhZ2Up
fTwvZGl2PmA7CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmRyTG9hZGluZyA9
IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gc2F2ZURpcmVj
dFJ1bGVzKG5leHRQYXlsb2FkLCBzdWNjZXNzTXNnKSB7CiAgICAgICAgaWYgKHN0YXRlLmRyU2F2
aW5nKSByZXR1cm4gZmFsc2U7CiAgICAgICAgc3RhdGUuZHJTYXZpbmcgPSB0cnVlOwogICAgICAg
IGNvbnN0IGFkZEJ0biA9ICQoJyNkci1hZGQtYnRuJyk7CiAgICAgICAgaWYgKGFkZEJ0bikgYWRk
QnRuLmRpc2FibGVkID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAgY29uc3QgZGF0YSA9
IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnLCB7CiAgICAgICAgICAgIG1ldGhvZDogJ1BV
VCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsKICAgICAgICAgICAgICBlbmFi
bGVkX2dyb3VwczogbmV4dFBheWxvYWQuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgICAgZGlz
YWJsZWRfZG9tYWluczogbmV4dFBheWxvYWQuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgICAg
ICBjdXN0b21fZW50cmllczogbmV4dFBheWxvYWQuY3VzdG9tX2VudHJpZXMKICAgICAgICAgICAg
fSkKICAgICAgICAgIH0pOwogICAgICAgICAgc3RhdGUuZHJEYXRhID0gewogICAgICAgICAgICBw
cmVzZXRzOiBkYXRhLnByZXNldHMgfHwgc3RhdGUuZHJEYXRhLnByZXNldHMsCiAgICAgICAgICAg
IGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEuZW5hYmxlZF9ncm91cHMpID8gZGF0
YS5lbmFibGVkX2dyb3VwcyA6IG5leHRQYXlsb2FkLmVuYWJsZWRfZ3JvdXBzLAogICAgICAgICAg
ICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJsZWRfZG9tYWlucykg
PyBkYXRhLmRpc2FibGVkX2RvbWFpbnMgOiBuZXh0UGF5bG9hZC5kaXNhYmxlZF9kb21haW5zLAog
ICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXkuaXNBcnJheShkYXRhLmN1c3RvbV9lbnRy
aWVzKSA/IGRhdGEuY3VzdG9tX2VudHJpZXMgOiBuZXh0UGF5bG9hZC5jdXN0b21fZW50cmllcywK
ICAgICAgICAgICAgYWxsX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmFsbF9ncm91cHMpICYm
IGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGggPyBkYXRhLmFsbF9ncm91cHMgOiBzdGF0ZS5kckRhdGEu
YWxsX2dyb3VwcwogICAgICAgICAgfTsKICAgICAgICAgIHN0YXRlLmRyTG9hZGVkID0gdHJ1ZTsK
ICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykg
dG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICB9IGNhdGNo
IChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsKICAgICAgICAgIHJl
dHVybiBmYWxzZTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuZHJTYXZpbmcg
PSBmYWxzZTsKICAgICAgICAgIGNvbnN0IGJ0bkFmdGVyID0gJCgnI2RyLWFkZC1idG4nKTsKICAg
ICAgICAgIGlmIChidG5BZnRlcikgYnRuQWZ0ZXIuZGlzYWJsZWQgPSBmYWxzZTsKICAgICAgICB9
CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGxhdGVuY3lDbGFzcyhtcykgewogICAgICAgIGlmICht
cyA9PT0gbnVsbCB8fCBtcyA9PT0gdW5kZWZpbmVkKSByZXR1cm4gJ2Zhc3QnOwogICAgICAgIGlm
IChtcyA8IDE1MCkgcmV0dXJuICdmYXN0JzsKICAgICAgICBpZiAobXMgPD0gNDAwKSByZXR1cm4g
J21pZCc7CiAgICAgICAgcmV0dXJuICdzbG93JzsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcmVu
ZGVyRG9tYWluQ2hlY2tCYWRnZShkb21haW4pIHsKICAgICAgICBjb25zdCByZXMgPSBzdGF0ZS5k
ckNoZWNrc1tkb21haW5dOwogICAgICAgIGlmICghcmVzKSByZXR1cm4gJyc7CiAgICAgICAgaWYg
KHJlcy5vaykgewogICAgICAgICAgY29uc3QgbGF0SHRtbCA9IHJlcy5zdGF0dXMgPT09ICdzdWZm
aXgnCiAgICAgICAgICAgID8gJzxzcGFuIGNsYXNzPSJkci1sYXQgZmFzdCI+5ZCO57yAPC9zcGFu
PicKICAgICAgICAgICAgOiAodHlwZW9mIHJlcy5sYXRlbmN5X21zID09PSAnbnVtYmVyJwogICAg
ICAgICAgICAgID8gYDxzcGFuIGNsYXNzPSJkci1sYXQgJHtsYXRlbmN5Q2xhc3MocmVzLmxhdGVu
Y3lfbXMpfSI+JHtyZXMubGF0ZW5jeV9tc31tczwvc3Bhbj5gCiAgICAgICAgICAgICAgOiAnJyk7
CiAgICAgICAgICByZXR1cm4gYDxzcGFuIGNsYXNzPSJkci1zdGF0dXMiIHRpdGxlPSIke2VzY2Fw
ZUh0bWwocmVzLm1lc3NhZ2UgfHwgJ+WPr+ato+W4uOi/nuaOpScpfSI+PHNwYW4gY2xhc3M9ImRy
LW1hcmstb2siPuKckzwvc3Bhbj4ke2xhdEh0bWx9PC9zcGFuPmA7CiAgICAgICAgfQogICAgICAg
IHJldHVybiBgPHNwYW4gY2xhc3M9ImRyLXN0YXR1cyIgdGl0bGU9IiR7ZXNjYXBlSHRtbChyZXMu
bWVzc2FnZSB8fCAn5peg5rOV6L+e5o6lJyl9Ij48c3BhbiBjbGFzcz0iZHItbWFyay1mYWlsIj7i
nJU8L3NwYW4+PC9zcGFuPmA7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxlY3RHcm91cERv
bWFpbnMoZ2lkKSB7CiAgICAgICAgY29uc3QgaW5mbyA9IGdldFByZXNldEluZm8oZ2lkKTsKICAg
ICAgICBjb25zdCBsaXN0ID0gaW5mby5kb21haW5zLm1hcChkID0+IGQuZG9tYWluKTsKICAgICAg
ICAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5mb3JFYWNoKGUgPT4gewogICAg
ICAgICAgaWYgKGUuZ3JvdXAgPT09IGdpZCAmJiAhbGlzdC5pbmNsdWRlcyhlLmRvbWFpbikpIGxp
c3QucHVzaChlLmRvbWFpbik7CiAgICAgICAgfSk7CiAgICAgICAgcmV0dXJuIGxpc3Q7CiAgICAg
IH0KCiAgICAgIGZ1bmN0aW9uIGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCkgewogICAgICAgIGNv
bnN0IGFsbCA9IFtdOwogICAgICAgIGNvbnN0IHNlZW4gPSBuZXcgU2V0KCk7CiAgICAgICAgZ2V0
R3JvdXBJZHMoKS5mb3JFYWNoKGdpZCA9PiB7CiAgICAgICAgICBjb2xsZWN0R3JvdXBEb21haW5z
KGdpZCkuZm9yRWFjaChkID0+IHsKICAgICAgICAgICAgaWYgKCFzZWVuLmhhcyhkKSkgeyBzZWVu
LmFkZChkKTsgYWxsLnB1c2goZCk7IH0KICAgICAgICAgIH0pOwogICAgICAgIH0pOwogICAgICAg
IHJldHVybiBhbGw7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHN1bW1hcml6ZUNoZWNrcyhkb21h
aW5zKSB7CiAgICAgICAgbGV0IGNoZWNrZWQgPSAwLCBvayA9IDAsIGZhaWwgPSAwOwogICAgICAg
IGNvbnN0IGxhdHMgPSBbXTsKICAgICAgICBkb21haW5zLmZvckVhY2goZCA9PiB7CiAgICAgICAg
ICBjb25zdCByID0gc3RhdGUuZHJDaGVja3NbZF07CiAgICAgICAgICBpZiAoIXIpIHJldHVybjsK
ICAgICAgICAgIGNoZWNrZWQgKz0gMTsKICAgICAgICAgIGlmIChyLm9rKSB7CiAgICAgICAgICAg
IG9rICs9IDE7CiAgICAgICAgICAgIGlmICh0eXBlb2Ygci5sYXRlbmN5X21zID09PSAnbnVtYmVy
JykgbGF0cy5wdXNoKHIubGF0ZW5jeV9tcyk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAg
ICBmYWlsICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgfSk7CiAgICAgICAgY29uc3QgYXZnID0g
bGF0cy5sZW5ndGggPyBNYXRoLnJvdW5kKGxhdHMucmVkdWNlKChhLCBiKSA9PiBhICsgYiwgMCkg
LyBsYXRzLmxlbmd0aCkgOiBudWxsOwogICAgICAgIHJldHVybiB7IHRvdGFsOiBkb21haW5zLmxl
bmd0aCwgY2hlY2tlZCwgb2ssIGZhaWwsIGF2ZyB9OwogICAgICB9CgogICAgICBhc3luYyBmdW5j
dGlvbiBydW5EaXJlY3REb21haW5DaGVjayhkb21haW5zLCBsYWJlbCkgewogICAgICAgIGlmIChz
dGF0ZS5kckNoZWNraW5nKSByZXR1cm47CiAgICAgICAgaWYgKCFkb21haW5zLmxlbmd0aCkgewog
ICAgICAgICAgdG9hc3QoJ+W9k+WJjeayoeacieWPr+ajgOa1i+eahOe9keermScsIHRydWUpOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBzdGF0ZS5kckNoZWNraW5nID0gdHJ1
ZTsKICAgICAgICByZW5kZXJEaXJlY3RSdWxlcygpOwogICAgICAgIHRyeSB7CiAgICAgICAgICBj
b25zdCBkYXRhID0gYXdhaXQgcmVxdWVzdCgnL2RpcmVjdC1ydWxlcy9jaGVjaycsIHsKICAgICAg
ICAgICAgbWV0aG9kOiAnUE9TVCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsg
ZG9tYWlucyB9KQogICAgICAgICAgfSk7CiAgICAgICAgICAoZGF0YS5yZXN1bHRzIHx8IFtdKS5m
b3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICBpZiAoaXRlbSAmJiBpdGVtLmRvbWFpbikgc3Rh
dGUuZHJDaGVja3NbaXRlbS5kb21haW5dID0gaXRlbTsKICAgICAgICAgIH0pOwogICAgICAgICAg
Y29uc3QgcyA9IGRhdGEuc3VtbWFyeSB8fCB7IG9rOiAwLCBmYWlsOiAwIH07CiAgICAgICAgICB0
b2FzdChgJHtsYWJlbH3lrozmiJDvvJrov57pgJogJHtzLm9rfe+8jOWksei0pSAke3MuZmFpbH1g
KTsKICAgICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0
cnVlKTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3RhdGUuZHJDaGVja2luZyA9IGZh
bHNlOwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0KCiAg
ICAgIGZ1bmN0aW9uIHJlbmRlckRpcmVjdFJ1bGVzKCkgewogICAgICAgIGNvbnN0IGdyb3VwSWRz
ID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICBjb25zdCBlbmFibGVkU2V0ID0gbmV3IFNldChzdGF0
ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAgICAgIGNvbnN0IGRpc2FibGVkU2V0
ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAg
Y29uc3QgY3VzdG9tRW50cmllcyA9IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXTsK
ICAgICAgICBjb25zdCBhY3RpdmVDYXQgPSBzdGF0ZS5kckFjdGl2ZUNhdDsKCiAgICAgICAgY29u
c3QgY29uZmlndXJlZFVzZXJzID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gQXJyYXkuaXNBcnJh
eSh1LmRpcmVjdF9ydWxlX2dyb3VwcykgJiYgdS5kaXJlY3RfcnVsZV9ncm91cHMubGVuZ3RoID4g
MCkubGVuZ3RoOwogICAgICAgIGNvbnN0IGdsb2JhbFN1bW1hcnkgPSBzdW1tYXJpemVDaGVja3Mo
Y29sbGVjdEFsbERpcmVjdERvbWFpbnMoKSk7CiAgICAgICAgY29uc3QgZ2xvYmFsQXZnSHRtbCA9
IGdsb2JhbFN1bW1hcnkuYXZnICE9PSBudWxsCiAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHIt
bGF0ICR7bGF0ZW5jeUNsYXNzKGdsb2JhbFN1bW1hcnkuYXZnKX0iPuWdhyAke2dsb2JhbFN1bW1h
cnkuYXZnfW1zPC9zcGFuPmAKICAgICAgICAgIDogJyc7CiAgICAgICAgY29uc3QgZ2xvYmFsU3Rh
dHVzSHRtbCA9IHN0YXRlLmRyQ2hlY2tpbmcKICAgICAgICAgID8gJzxzcGFuIGNsYXNzPSJkci1t
aW5pLXNwaW4iPjwvc3Bhbj48c3BhbiBjbGFzcz0idi1zdWIiIHN0eWxlPSJtYXJnaW46MCI+5qOA
5rWL5Lit4oCmPC9zcGFuPicKICAgICAgICAgIDogKGdsb2JhbFN1bW1hcnkuY2hlY2tlZAogICAg
ICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItc3RhdC1vayI+4pyTICR7Z2xvYmFsU3VtbWFyeS5v
a308L3NwYW4+PHNwYW4gY2xhc3M9ImRyLXN0YXQtZmFpbCI+4pyVICR7Z2xvYmFsU3VtbWFyeS5m
YWlsfTwvc3Bhbj4ke2dsb2JhbEF2Z0h0bWx9YAogICAgICAgICAgICA6IGA8c3BhbiBjbGFzcz0i
di1zdWIiIHN0eWxlPSJtYXJnaW46MCI+5YWxICR7Z2xvYmFsU3VtbWFyeS50b3RhbH0g56uZIMK3
IOacquajgOa1izwvc3Bhbj5gKTsKCiAgICAgICAgcnVsZXNOYXYuaW5uZXJIVE1MID0gZ3JvdXBJ
ZHMubWFwKGdpZCA9PiB7CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQp
OwogICAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5hYmxlZFNldC5oYXMoZ2lkKTsKICAgICAg
ICAgIGNvbnN0IGN1c3RvbUluR3JvdXAgPSBjdXN0b21FbnRyaWVzLmZpbHRlcihlID0+IGUuZ3Jv
dXAgPT09IGdpZCk7CiAgICAgICAgICBjb25zdCB0b3RhbENvdW50ID0gaW5mby5kb21haW5zLmxl
bmd0aCArIGN1c3RvbUluR3JvdXAubGVuZ3RoOwogICAgICAgICAgY29uc3Qgb25Db3VudCA9IGlu
Zm8uZG9tYWlucy5maWx0ZXIoZCA9PiAhZGlzYWJsZWRTZXQuaGFzKGQuZG9tYWluKSkubGVuZ3Ro
CiAgICAgICAgICAgICsgY3VzdG9tSW5Hcm91cC5maWx0ZXIoZSA9PiBlLmVuYWJsZWQgIT09IGZh
bHNlKS5sZW5ndGg7CiAgICAgICAgICByZXR1cm4gYDxkaXYgY2xhc3M9InJ1bGUtY2F0JHthY3Rp
dmVDYXQgPT09IGdpZCA/ICcgYWN0aXZlJyA6ICcnfSIgZGF0YS1kci1jYXQ9IiR7ZXNjYXBlSHRt
bChnaWQpfSI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+JHtlc2NhcGVIdG1sKGluZm8udGl0bGUp
fTwvZGl2PgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXN1YiI+JHtpc0dyb3Vw
T24gPyBg5bey5ZCv55SoICR7b25Db3VudH0vJHt0b3RhbENvdW50fSDkuKrnvZHnq5lgIDogJ+aV
tOe7hOW3suWFs+mXrSd9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8YnV0
dG9uIGNsYXNzPSJzd2l0Y2gke2lzR3JvdXBPbiA/ICcgb24nIDogJyd9IiB0eXBlPSJidXR0b24i
IHJvbGU9InN3aXRjaCIgYXJpYS1jaGVja2VkPSIke2lzR3JvdXBPbn0iIGRhdGEtZHItdG9nZ2xl
LWdyb3VwPSIke2VzY2FwZUh0bWwoZ2lkKX0iIGFyaWEtbGFiZWw9IuWIh+aNoiAke2VzY2FwZUh0
bWwoaW5mby50aXRsZSl9IOWFqOWxgOW8gOWFsyI+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5g
OwogICAgICAgIH0pLmpvaW4oJycpICsgYAogICAgICAgICAgPGRpdiBjbGFzcz0icnVsZXMtZGl2
aWRlciI+PC9kaXY+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtY2hlY2siPgogICAg
ICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtcm93Ij4KICAgICAgICAgICAgICA8ZGl2IGNs
YXNzPSJydWxlLWNhdC10aXRsZSI+5YWo5bGA6L+e6YCa5oCnPC9kaXY+CiAgICAgICAgICAgICAg
PGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItY2hlY2stYWxsPSIx
IiAke3N0YXRlLmRyQ2hlY2tpbmcgPyAnZGlzYWJsZWQnIDogJyd9PiR7c3RhdGUuZHJDaGVja2lu
ZyA/ICfmo4DmtYvkuK3igKYnIDogJ+WFqOmDqOajgOa1iyd9PC9idXR0b24+CiAgICAgICAgICAg
IDwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkci1nbG9iYWwtc3RhdHMiPiR7Z2xvYmFs
U3RhdHVzSHRtbH08L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0i
cnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0gJ3VzZXJzJyA/ICcgYWN0aXZlJyA6ICcnfSIgZGF0YS1k
ci1jYXQ9InVzZXJzIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0LXRpdGxlIj7nlJ/mlYjnlKjmiLc8L2Rpdj4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC1zdWIiPuW3sumFjee9riAke2NvbmZp
Z3VyZWRVc2Vyc30vJHtzdGF0ZS51c2Vycy5sZW5ndGh9IOS6ujwvZGl2PgogICAgICAgICAgICA8
L2Rpdj4KICAgICAgICAgICAgPHNwYW4gY2xhc3M9ImJhZGdlJHtjb25maWd1cmVkVXNlcnMgPyAn
IGdvb2QnIDogJyd9Ij4ke2NvbmZpZ3VyZWRVc2Vyc33kuro8L3NwYW4+CiAgICAgICAgICA8L2Rp
dj5gOwoKICAgICAgICBpZiAoYWN0aXZlQ2F0ID09PSAndXNlcnMnKSB7CiAgICAgICAgICBjb25z
dCB1c2VyUm93cyA9IHN0YXRlLnVzZXJzLm1hcCh1ID0+IHsKICAgICAgICAgICAgY29uc3QgdUdy
b3VwcyA9IEFycmF5LmlzQXJyYXkodS5kaXJlY3RfcnVsZV9ncm91cHMpID8gdS5kaXJlY3RfcnVs
ZV9ncm91cHMgOiBbXTsKICAgICAgICAgICAgY29uc3QgdW5hbWUgPSBlc2NhcGVIdG1sKHUudXNl
cm5hbWUpOwogICAgICAgICAgICBjb25zdCBhbGxPbiA9IGdyb3VwSWRzLmV2ZXJ5KGdpZCA9PiB1
R3JvdXBzLmluY2x1ZGVzKGdpZCkpOwogICAgICAgICAgICBjb25zdCBwaWxscyA9IGdyb3VwSWRz
Lm1hcChnaWQgPT4gewogICAgICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdp
ZCk7CiAgICAgICAgICAgICAgY29uc3QgY2hlY2tlZCA9IHVHcm91cHMuaW5jbHVkZXMoZ2lkKTsK
ICAgICAgICAgICAgICBjb25zdCBnT2ZmID0gIWVuYWJsZWRTZXQuaGFzKGdpZCk7CiAgICAgICAg
ICAgICAgcmV0dXJuIGA8YnV0dG9uIGNsYXNzPSJncnAtcGlsbCR7Y2hlY2tlZCA/ICcgb24nIDog
Jyd9JHtnT2ZmID8gJyBnbG9iYWwtb2ZmJyA6ICcnfSIgdHlwZT0iYnV0dG9uIgogICAgICAgICAg
ICAgICAgdGl0bGU9IiR7Z09mZiA/ICfor6XliIbnu4TlnKjlt6bkvqflhajlsYDlt7LlhbPpl63v
vIjlj5bkuqTpm4bmmoLkuI3nlJ/mlYjvvIknIDogJ+eCueWHu+WIh+aNouivpeeUqOaIt+aYr+WQ
puWQr+eUqOatpOWIhue7hCd9IgogICAgICAgICAgICAgICAgZGF0YS1kci11c2VyLXBpbGw9IiR7
dW5hbWV9IiBkYXRhLWRyLWdpZD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4ke2NoZWNrZWQgPyAn4pyT
ICcgOiAnJ30ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9JHtnT2ZmID8gJ++8iOWFqOWxgOWFs++8
iScgOiAnJ308L2J1dHRvbj5gOwogICAgICAgICAgICB9KS5qb2luKCcnKTsKICAgICAgICAgICAg
cmV0dXJuIGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0iIHN0eWxlPSJmbGV4LWRpcmVjdGlvbjpjb2x1
bW47YWxpZ24taXRlbXM6c3RyZXRjaDtnYXA6NnB4Ij4KICAgICAgICAgICAgICA8ZGl2IHN0eWxl
PSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2p1c3RpZnktY29udGVudDpzcGFjZS1i
ZXR3ZWVuO2dhcDoxMHB4Ij4KICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6Zmxl
eDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjEwcHg7bWluLXdpZHRoOjAiPgogICAgICAgICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJhdmF0YXIke3UuaXNfYWRtaW4gPyAnIGFkbScgOiAnJ30iIHN0eWxl
PSJ3aWR0aDozMHB4O2hlaWdodDozMHB4O2ZvbnQtc2l6ZToxMnB4O2JvcmRlci1yYWRpdXM6OHB4
Ij4ke2VzY2FwZUh0bWwoKHUudXNlcm5hbWUgfHwgJz8nKS5zbGljZSgwLCAxKS50b1VwcGVyQ2Fz
ZSgpKX08L2Rpdj4KICAgICAgICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgog
ICAgICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHt1bmFtZX0ke3Uubm90
ZSA/IGAgPHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC13ZWlnaHQ6NDAwIj7CtyAke2Vz
Y2FwZUh0bWwodS5ub3RlKX08L3NwYW4+YCA6ICcnfTwvZGl2PgogICAgICAgICAgICAgICAgICAg
IDxkaXYgY2xhc3M9InYtc3ViIiBzdHlsZT0iZm9udC1zaXplOjExcHgiPiR7dS5zdWJfbW9kZSA9
PT0gJ25vcm1hbCcgPyAn56eR5a2m5LiK572RJyA6ICfmoKHlm63lhY3mtYEnfSDCtyDlt7LpgIkg
JHt1R3JvdXBzLmxlbmd0aH0vJHtncm91cElkcy5sZW5ndGh9IOe7hDwvZGl2PgogICAgICAgICAg
ICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItdXNlci1hbGw9IiR7dW5h
bWV9Ij4ke2FsbE9uID8gJ+a4heepuicgOiAn5YWo6YCJJ308L2J1dHRvbj4KICAgICAgICAgICAg
ICA8L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJncnAtcGlsbHMiPiR7cGlsbHN9PC9k
aXY+CiAgICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgICB9KS5qb2luKCcnKTsKCiAgICAgICAg
ICBydWxlc0RldGFpbC5pbm5lckhUTUwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGVz
LWRldGFpbC1oZWFkIj4KICAgICAgICAgICAgICA8ZGl2PgogICAgICAgICAgICAgICAgPHN0cm9u
ZyBzdHlsZT0iZm9udC1zaXplOjE2cHgiPueUn+aViOeUqOaIt+S4juWIhue7hOmFjee9rjwvc3Ry
b25nPgogICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0idi1zdWIiPuaMieeUqOaIt+WLvumAieim
geWQr+eUqOeahOebtOi/nuWIhue7hO+8m+S4juW3puS+p+WIhue7hOeahOWFqOWxgOW8gOWFs+WP
luS6pOmbhueUn+aViDwvZGl2PgogICAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICAgIDxk
aXYgc3R5bGU9ImRpc3BsYXk6ZmxleDtnYXA6OHB4Ij4KICAgICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLWJ1bGstdXNlcnM9ImFsbCI+5YWo
5ZGY5YWo6YCJPC9idXR0b24+CiAgICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1idWxrLXVzZXJzPSJub25lIj7lhajlkZjmuIXnqbo8L2J1
dHRvbj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAg
IDxkaXYgc3R5bGU9ImRpc3BsYXk6Z3JpZDtnYXA6MTBweCI+JHt1c2VyUm93cyB8fCAnPGRpdiBj
bGFzcz0idi1zdWIiPuaaguaXoOeUqOaItzwvZGl2Pid9PC9kaXY+YDsKICAgICAgICAgIHJldHVy
bjsKICAgICAgICB9CgogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGFjdGl2ZUNh
dCk7CiAgICAgICAgY29uc3QgaXNHcm91cE9uID0gZW5hYmxlZFNldC5oYXMoYWN0aXZlQ2F0KTsK
ICAgICAgICBjb25zdCBjdXN0b21Jbkdyb3VwID0gY3VzdG9tRW50cmllcwogICAgICAgICAgLm1h
cCgoZW50cnksIGlkeCkgPT4gKHsgZW50cnksIGlkeCB9KSkKICAgICAgICAgIC5maWx0ZXIoaXRl
bSA9PiBpdGVtLmVudHJ5Lmdyb3VwID09PSBhY3RpdmVDYXQpOwoKICAgICAgICBjb25zdCBjdXN0
b21DYXJkcyA9IGN1c3RvbUluR3JvdXAubWFwKCh7IGVudHJ5LCBpZHggfSkgPT4gewogICAgICAg
ICAgY29uc3QgaXNPbiA9IGVudHJ5LmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgcmV0dXJu
IGA8ZGl2IGNsYXNzPSJzaXRlLWl0ZW0keyFpc0dyb3VwT24gfHwgIWlzT24gPyAnIG9mZicgOiAn
J30iPgogICAgICAgICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgICAgICAg
PGRpdiBjbGFzcz0ic2l0ZS1uYW1lIj4ke2VzY2FwZUh0bWwoZW50cnkubGFiZWwgfHwgZW50cnku
ZG9tYWluKX0gPHNwYW4gY2xhc3M9ImJhZGdlIGFjY2VudCIgc3R5bGU9ImZvbnQtc2l6ZToxMHB4
O3BhZGRpbmc6MXB4IDZweDttYXJnaW4tbGVmdDo0cHgiPuaWsOWinjwvc3Bhbj48L2Rpdj4KICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiI+RE9NQUlOLVNVRkZJWCwke2VzY2Fw
ZUh0bWwoZW50cnkuZG9tYWluKX08L2Rpdj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAg
IDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjZweDtmbGV4
OjAgMCBhdXRvIj4KICAgICAgICAgICAgICAke3JlbmRlckRvbWFpbkNoZWNrQmFkZ2UoZW50cnku
ZG9tYWluKX0KICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9u
JyA6ICcnfSIgdHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09u
fSIgZGF0YS1kci10b2dnbGUtY3VzdG9tPSIke2lkeH0iIGFyaWEtbGFiZWw9IuW8gOWFsyAke2Vz
Y2FwZUh0bWwoZW50cnkuZG9tYWluKX0iPjwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1kZWwtY3VzdG9tPSIk
e2lkeH0iPuWIoDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PmA7
CiAgICAgICAgfSkuam9pbignJyk7CgogICAgICAgIGNvbnN0IHByZXNldENhcmRzID0gaW5mby5k
b21haW5zLm1hcChpdGVtID0+IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSAhZGlzYWJsZWRTZXQu
aGFzKGl0ZW0uZG9tYWluKTsKICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVt
JHshaXNHcm91cE9uIHx8ICFpc09uID8gJyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBz
dHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+
JHtlc2NhcGVIdG1sKGl0ZW0ubGFiZWwgfHwgaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIj5ET01BSU4tU1VGRklYLCR7ZXNjYXBlSHRtbChp
dGVtLmRvbWFpbil9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8ZGl2IHN0
eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo2cHg7ZmxleDowIDAgYXV0
byI+CiAgICAgICAgICAgICAgJHtyZW5kZXJEb21haW5DaGVja0JhZGdlKGl0ZW0uZG9tYWluKX0K
ICAgICAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJzd2l0Y2gke2lzT24gPyAnIG9uJyA6ICcnfSIg
dHlwZT0iYnV0dG9uIiByb2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iJHtpc09ufSIgZGF0YS1k
ci10b2dnbGUtcHJlc2V0PSIke2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfSIgYXJpYS1sYWJlbD0i
5byA5YWzICR7ZXNjYXBlSHRtbChpdGVtLmRvbWFpbil9Ij48L2J1dHRvbj4KICAgICAgICAgICAg
PC9kaXY+CiAgICAgICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBj
b25zdCBncm91cERvbWFpbnMgPSBjb2xsZWN0R3JvdXBEb21haW5zKGFjdGl2ZUNhdCk7CiAgICAg
ICAgY29uc3QgZ3JvdXBTdW1tYXJ5ID0gc3VtbWFyaXplQ2hlY2tzKGdyb3VwRG9tYWlucyk7CiAg
ICAgICAgY29uc3QgZ3JvdXBBdmdIdG1sID0gZ3JvdXBTdW1tYXJ5LmF2ZyAhPT0gbnVsbAogICAg
ICAgICAgPyBgPHNwYW4gY2xhc3M9ImRyLWxhdCAke2xhdGVuY3lDbGFzcyhncm91cFN1bW1hcnku
YXZnKX0iPuW5s+WdhyAke2dyb3VwU3VtbWFyeS5hdmd9bXM8L3NwYW4+YAogICAgICAgICAgOiAn
JzsKICAgICAgICBjb25zdCBiYXRjaFN1bW1hcnlIdG1sID0gc3RhdGUuZHJDaGVja2luZwogICAg
ICAgICAgPyAnPHNwYW4gY2xhc3M9ImRyLW1pbmktc3BpbiI+PC9zcGFuPjxzcGFuPuato+WcqOaj
gOa1i+e9keermei/numAmuaAp+S4juW7tui/n+KApjwvc3Bhbj4nCiAgICAgICAgICA6IChncm91
cFN1bW1hcnkuY2hlY2tlZAogICAgICAgICAgICA/IGA8c3BhbiBjbGFzcz0iZHItc3RhdC1vayI+
4pyTIOi/numAmiAke2dyb3VwU3VtbWFyeS5va308L3NwYW4+PHNwYW4gY2xhc3M9ImRyLXN0YXQt
ZmFpbCI+4pyVIOWksei0pSAke2dyb3VwU3VtbWFyeS5mYWlsfTwvc3Bhbj4ke2dyb3VwQXZnSHRt
bH1gCiAgICAgICAgICAgIDogYDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9Im1hcmdpbjowIj7m
nKznu4TlhbEgJHtncm91cFN1bW1hcnkudG90YWx9IOS4que9keermSDCtyDngrnlh7vlj7Pkvqfm
jInpkq7mibnph4/mo4DmtYvov57pgJrmgKfkuI7lu7bov588L3NwYW4+YCk7CgogICAgICAgIHJ1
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
neaMgeS4jeWPmO+8iTwvZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iZHItYmF0Y2gtYmFyIj4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0iZHItYmF0Y2gtc3RhdHMiPiR7YmF0Y2hTdW1tYXJ5SHRt
bH08L2Rpdj4KICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24i
IGlkPSJkci1jaGVjay1ncm91cC1idG4iICR7c3RhdGUuZHJDaGVja2luZyB8fCAhZ3JvdXBEb21h
aW5zLmxlbmd0aCA/ICdkaXNhYmxlZCcgOiAnJ30+JHtzdGF0ZS5kckNoZWNraW5nID8gJ+ajgOa1
i+S4reKApicgOiAn5om56YeP5qOA5rWL5pys57uEJ308L2J1dHRvbj4KICAgICAgICAgIDwvZGl2
PgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1saXN0Ij4ke2N1c3RvbUNhcmRzfSR7cHJlc2V0
Q2FyZHMgfHwgKCFjdXN0b21DYXJkcyA/ICc8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImdyaWQt
Y29sdW1uOjEgLyAtMSI+5pqC5peg572R56uZ77yM5Zyo5LiK5pa56L6T5YWl572R5Z2A5oiW5Z+f
5ZCN5Y2z5Y+v5re75YqgPC9kaXY+JyA6ICcnKX08L2Rpdj5gOwogICAgICB9CgogICAgICBhc3lu
YyBmdW5jdGlvbiBhZGREaXJlY3RSdWxlRnJvbUJhcigpIHsKICAgICAgICBjb25zdCBkb21haW5J
bnB1dCA9ICQoJyNkci1uZXctZG9tYWluJyk7CiAgICAgICAgY29uc3QgbGFiZWxJbnB1dCA9ICQo
JyNkci1uZXctbGFiZWwnKTsKICAgICAgICBpZiAoIWRvbWFpbklucHV0KSByZXR1cm47CiAgICAg
ICAgY29uc3QgZG9tYWluID0gbm9ybWFsaXplUm9vdERvbWFpbihkb21haW5JbnB1dC52YWx1ZSk7
CiAgICAgICAgaWYgKCFkb21haW4pIHsKICAgICAgICAgIHRvYXN0KCfor7fovpPlhaXmnInmlYjn
moTln5/lkI3miJbnvZHlnYAnLCB0cnVlKTsKICAgICAgICAgIGRvbWFpbklucHV0LmZvY3VzKCk7
CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGdpZCA9IHN0YXRlLmRy
QWN0aXZlQ2F0OwogICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAg
ICAgaWYgKGluZm8uZG9tYWlucy5zb21lKGQgPT4gZC5kb21haW4gPT09IGRvbWFpbikpIHsKICAg
ICAgICAgIHRvYXN0KGAke2RvbWFpbn0g5bey5Zyo5pys57uE5YaF572u5ZCN5Y2V5LitYCwgdHJ1
ZSk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmICgoc3RhdGUuZHJEYXRh
LmN1c3RvbV9lbnRyaWVzIHx8IFtdKS5zb21lKGUgPT4gZS5ncm91cCA9PT0gZ2lkICYmIGUuZG9t
YWluID09PSBkb21haW4pKSB7CiAgICAgICAgICB0b2FzdChgJHtkb21haW59IOW3suWtmOWcqOS6
juacrOe7hGAsIHRydWUpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25z
dCBsYWJlbCA9IChsYWJlbElucHV0ID8gbGFiZWxJbnB1dC52YWx1ZS50cmltKCkgOiAnJykgfHwg
ZG9tYWluOwogICAgICAgIGNvbnN0IG5leHRFbnRyaWVzID0gW3sgZ3JvdXA6IGdpZCwgZG9tYWlu
LCBsYWJlbCwgZW5hYmxlZDogdHJ1ZSB9LCAuLi4oc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVz
IHx8IFtdKV07CiAgICAgICAgY29uc3Qgb2sgPSBhd2FpdCBzYXZlRGlyZWN0UnVsZXMoewogICAg
ICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAg
ICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAg
ICAgICAgY3VzdG9tX2VudHJpZXM6IG5leHRFbnRyaWVzCiAgICAgICAgfSwgYOW3sua3u+WKoCBE
T01BSU4tU1VGRklYLCR7ZG9tYWlufWApOwogICAgICAgIGlmIChvayAmJiAkKCcjZHItbmV3LWRv
bWFpbicpKSB7CiAgICAgICAgICAkKCcjZHItbmV3LWRvbWFpbicpLnZhbHVlID0gJyc7CiAgICAg
ICAgICBpZiAoJCgnI2RyLW5ldy1sYWJlbCcpKSAkKCcjZHItbmV3LWxhYmVsJykudmFsdWUgPSAn
JzsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHBhdGNoVXNlckRpcmVj
dEdyb3Vwcyh1c2VybmFtZSwgZ3JvdXBzLCBtc2cpIHsKICAgICAgICBjb25zdCByZXMgPSBhd2Fp
dCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXJuYW1l
KX0vZGlyZWN0LXJ1bGVzYCwKICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7IGdyb3VwcyB9
LAogICAgICAgICAgbXNnCiAgICAgICAgKTsKICAgICAgICBpZiAocmVzKSByZW5kZXJEaXJlY3RS
dWxlcygpOwogICAgICB9CgogICAgICBydWxlc05hdi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycs
IGFzeW5jIGUgPT4gewogICAgICAgIGNvbnN0IGNoZWNrQWxsQnRuID0gZS50YXJnZXQuY2xvc2Vz
dCgnW2RhdGEtZHItY2hlY2stYWxsXScpOwogICAgICAgIGlmIChjaGVja0FsbEJ0bikgewogICAg
ICAgICAgZS5zdG9wUHJvcGFnYXRpb24oKTsKICAgICAgICAgIGF3YWl0IHJ1bkRpcmVjdERvbWFp
bkNoZWNrKGNvbGxlY3RBbGxEaXJlY3REb21haW5zKCksICflhajpg6jnvZHnq5nmo4DmtYsnKTsK
ICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3Qgc3cgPSBlLnRhcmdldC5j
bG9zZXN0KCdbZGF0YS1kci10b2dnbGUtZ3JvdXBdJyk7CiAgICAgICAgaWYgKHN3KSB7CiAgICAg
ICAgICBlLnN0b3BQcm9wYWdhdGlvbigpOwogICAgICAgICAgY29uc3QgZ2lkID0gc3cuZGF0YXNl
dC5kclRvZ2dsZUdyb3VwOwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChzdGF0ZS5kckRh
dGEuZW5hYmxlZF9ncm91cHMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmluZ09uID0gIXNl
dC5oYXMoZ2lkKTsKICAgICAgICAgIGlmICh0dXJuaW5nT24pIHNldC5hZGQoZ2lkKTsgZWxzZSBz
ZXQuZGVsZXRlKGdpZCk7CiAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQp
OwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9n
cm91cHM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3Rh
dGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBz
dGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMKICAgICAgICAgIH0sIGDlt7Ike3R1cm5pbmdPbiA/
ICflvIDlkK8nIDogJ+WFs+mXrSd944CMJHtpbmZvLnRpdGxlfeOAjWApOwogICAgICAgICAgcmV0
dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBjYXQgPSBlLnRhcmdldC5jbG9zZXN0KCdbZGF0
YS1kci1jYXRdJyk7CiAgICAgICAgaWYgKGNhdCkgewogICAgICAgICAgc3RhdGUuZHJBY3RpdmVD
YXQgPSBjYXQuZGF0YXNldC5kckNhdDsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAg
ICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2lu
cHV0JywgZSA9PiB7CiAgICAgICAgaWYgKGUudGFyZ2V0LmlkICE9PSAnZHItbmV3LWRvbWFpbicp
IHJldHVybjsKICAgICAgICBjb25zdCBwcmV2aWV3ID0gJCgnI2RyLWFkZC1wcmV2aWV3Jyk7CiAg
ICAgICAgaWYgKCFwcmV2aWV3KSByZXR1cm47CiAgICAgICAgY29uc3QgcmF3ID0gZS50YXJnZXQu
dmFsdWUudHJpbSgpOwogICAgICAgIGlmICghcmF3KSB7CiAgICAgICAgICBwcmV2aWV3LmNsYXNz
TmFtZSA9ICdhZGQtcHJldmlldyc7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250ZW50ID0gJ+iH
quWKqOaPkOWPluagueWfn+WQje+8iOWmgiBsaWIubmV1LmVkdS5jbiDihpIgbmV1LmVkdS5jbu+8
jGVkdS5jbiDkv53mjIHkuI3lj5jvvIknOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAg
ICAgICBjb25zdCBkb20gPSBub3JtYWxpemVSb290RG9tYWluKHJhdyk7CiAgICAgICAgaWYgKGRv
bSkgewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcgb2snOwogICAg
ICAgICAgcHJldmlldy50ZXh0Q29udGVudCA9IGDlsIbmt7vliqDvvJpET01BSU4tU1VGRklYLCR7
ZG9tfWA7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2Fk
ZC1wcmV2aWV3IGVycic7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250ZW50ID0gJ+ivt+i+k+WF
peacieaViOWfn+WQjeaIlue9keWdgO+8iOS4jeaUr+aMgee6ryBJUCDmiJbpnZ7ms5XlrZfnrKbv
vIknOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICBydWxlc0RldGFpbC5hZGRFdmVudExpc3Rl
bmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgaWYgKGUua2V5ID09PSAnRW50ZXInICYmIChl
LnRhcmdldC5pZCA9PT0gJ2RyLW5ldy1kb21haW4nIHx8IGUudGFyZ2V0LmlkID09PSAnZHItbmV3
LWxhYmVsJykpIHsKICAgICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAgICAgIGFkZERp
cmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIHJ1bGVzRGV0YWls
LmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgZSA9PiB7CiAgICAgICAgY29uc3QgYnRu
ID0gZS50YXJnZXQuY2xvc2VzdCgnYnV0dG9uJyk7CiAgICAgICAgaWYgKCFidG4pIHJldHVybjsK
ICAgICAgICBpZiAoYnRuLmlkID09PSAnZHItYWRkLWJ0bicpIHsKICAgICAgICAgIGF3YWl0IGFk
ZERpcmVjdFJ1bGVGcm9tQmFyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGlmIChidG4uaWQgPT09ICdkci1jaGVjay1ncm91cC1idG4nKSB7CiAgICAgICAgICBjb25zdCBp
bmZvID0gZ2V0UHJlc2V0SW5mbyhzdGF0ZS5kckFjdGl2ZUNhdCk7CiAgICAgICAgICBhd2FpdCBy
dW5EaXJlY3REb21haW5DaGVjayhjb2xsZWN0R3JvdXBEb21haW5zKHN0YXRlLmRyQWN0aXZlQ2F0
KSwgYOOAjCR7aW5mby50aXRsZX3jgI3mo4DmtYtgKTsKICAgICAgICAgIHJldHVybjsKICAgICAg
ICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyVG9nZ2xlUHJlc2V0KSB7CiAgICAgICAgICBj
b25zdCBkb20gPSBidG4uZGF0YXNldC5kclRvZ2dsZVByZXNldDsKICAgICAgICAgIGNvbnN0IHNl
dCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pOwogICAgICAg
ICAgY29uc3QgdHVybmluZ09uID0gc2V0Lmhhcyhkb20pOwogICAgICAgICAgaWYgKHR1cm5pbmdP
bikgc2V0LmRlbGV0ZShkb20pOyBlbHNlIHNldC5hZGQoZG9tKTsKICAgICAgICAgIGF3YWl0IHNh
dmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEu
ZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IEFycmF5LmZyb20o
c2V0KSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50
cmllcwogICAgICAgICAgfSwgYCR7ZG9tfSDlt7Ike3R1cm5pbmdPbiA/ICflkK/nlKgnIDogJ+WB
nOeUqCd9YCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0
YXNldC5kclRvZ2dsZUN1c3RvbSAhPT0gdW5kZWZpbmVkKSB7CiAgICAgICAgICBjb25zdCBpZHgg
PSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJUb2dnbGVDdXN0b20pOwogICAgICAgICAgY29uc3QgbmV4
dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLm1hcCgoaXRlbSwgaSkgPT4g
KAogICAgICAgICAgICBpID09PSBpZHggPyB7IC4uLml0ZW0sIGVuYWJsZWQ6IGl0ZW0uZW5hYmxl
ZCA9PT0gZmFsc2UgfSA6IGl0ZW0KICAgICAgICAgICkpOwogICAgICAgICAgY29uc3QgdGFyZ2V0
ID0gbmV4dFtpZHhdOwogICAgICAgICAgYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAg
ICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcywKICAgICAgICAg
ICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMsCiAgICAg
ICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAgICAgICAgICB9LCB0YXJnZXQgPyBgJHt0YXJn
ZXQuZG9tYWlufSDlt7Ike3RhcmdldC5lbmFibGVkID8gJ+WQr+eUqCcgOiAn5YGc55SoJ31gIDog
J+W3suabtOaWsCcpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRu
LmRhdGFzZXQuZHJEZWxDdXN0b20gIT09IHVuZGVmaW5lZCkgewogICAgICAgICAgY29uc3QgaWR4
ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyRGVsQ3VzdG9tKTsKICAgICAgICAgIGNvbnN0IHJlbW92
ZWQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdKVtpZHhdOwogICAgICAgICAg
Y29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10pLmZpbHRlcigo
XywgaSkgPT4gaSAhPT0gaWR4KTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAg
ICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAg
ICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5z
LAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dAogICAgICAgICAgfSwgcmVtb3ZlZCA/
IGDlt7LliKDpmaQgJHtyZW1vdmVkLmRvbWFpbn1gIDogJ+W3suWIoOmZpCcpOwogICAgICAgICAg
cmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJVc2VyUGlsbCkgewog
ICAgICAgICAgY29uc3QgdW5hbWUgPSBidG4uZGF0YXNldC5kclVzZXJQaWxsOwogICAgICAgICAg
Y29uc3QgZ2lkID0gYnRuLmRhdGFzZXQuZHJHaWQ7CiAgICAgICAgICBjb25zdCB1c2VyID0gc3Rh
dGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHVuYW1lKTsKICAgICAgICAgIGlmICgh
dXNlcikgcmV0dXJuOwogICAgICAgICAgY29uc3Qgc2V0ID0gbmV3IFNldChBcnJheS5pc0FycmF5
KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzIDogW10p
OwogICAgICAgICAgaWYgKHNldC5oYXMoZ2lkKSkgc2V0LmRlbGV0ZShnaWQpOyBlbHNlIHNldC5h
ZGQoZ2lkKTsKICAgICAgICAgIGF3YWl0IHBhdGNoVXNlckRpcmVjdEdyb3Vwcyh1bmFtZSwgQXJy
YXkuZnJvbShzZXQpLCBg5bey5pu05pawICR7dW5hbWV9IOeahOebtOi/nuWIhue7hGApOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJVc2VyQWxs
KSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0bi5kYXRhc2V0LmRyVXNlckFsbDsKICAgICAg
ICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gdW5h
bWUpOwogICAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgICBjb25zdCBhbGxJZHMg
PSBnZXRHcm91cElkcygpOwogICAgICAgICAgY29uc3QgY3VyID0gQXJyYXkuaXNBcnJheSh1c2Vy
LmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcyA6IFtdOwogICAg
ICAgICAgY29uc3QgbmV4dCA9IGFsbElkcy5ldmVyeShpZCA9PiBjdXIuaW5jbHVkZXMoaWQpKSA/
IFtdIDogWy4uLmFsbElkc107CiAgICAgICAgICBhd2FpdCBwYXRjaFVzZXJEaXJlY3RHcm91cHMo
dW5hbWUsIG5leHQsIGDlt7Ike25leHQubGVuZ3RoID8gJ+WFqOmAiScgOiAn5riF56m6J30gJHt1
bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAg
ICAgIGlmIChidG4uZGF0YXNldC5kckJ1bGtVc2VycykgewogICAgICAgICAgY29uc3Qgc2VsZWN0
QWxsID0gYnRuLmRhdGFzZXQuZHJCdWxrVXNlcnMgPT09ICdhbGwnOwogICAgICAgICAgY29uc3Qg
dGFyZ2V0R3JvdXBzID0gc2VsZWN0QWxsID8gWy4uLmdldEdyb3VwSWRzKCldIDogW107CiAgICAg
ICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuOwogICAgICAgICAgc3RhdGUuYnVzeSA9IHRydWU7
CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBmb3IgKGNvbnN0IHUgb2Ygc3RhdGUudXNlcnMp
IHsKICAgICAgICAgICAgICBhd2FpdCByZXF1ZXN0KGAvdXNlcnMvJHtlbmNvZGVVUklDb21wb25l
bnQodS51c2VybmFtZSl9L2RpcmVjdC1ydWxlc2AsIHsKICAgICAgICAgICAgICAgIG1ldGhvZDog
J1BBVENIJywKICAgICAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgZ3JvdXBzOiB0
YXJnZXRHcm91cHMgfSkKICAgICAgICAgICAgICB9KTsKICAgICAgICAgICAgfQogICAgICAgICAg
ICB0b2FzdChzZWxlY3RBbGwgPyAn5bey5Li65YWo6YOo55So5oi35YWo6YCJ55u06L+e5YiG57uE
JyA6ICflt7LkuLrlhajpg6jnlKjmiLfmuIXnqbrnm7Tov57liIbnu4QnKTsKICAgICAgICAgICAg
YXdhaXQgbG9hZCh0cnVlKTsKICAgICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAg
ICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgICB0b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7
CiAgICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAg
ICAgICAgICB9CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIC8qIERpcmVjdCBSdWxlcyBVbmlm
aWVkIENyb3NzLUdyb3VwIEltcG9ydCAvIEV4cG9ydCAqLwogICAgICBjb25zdCBHUk9VUF9BTElB
U19NQVAgPSB7CiAgICAgICAgY25fcGFwZXJzOiAnY25fcGFwZXJzJywgJ+S4reaWh+iuuuaWh+W6
kyc6ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paHJzogJ2NuX3BhcGVycycsCiAgICAgICAgZW5f
cGFwZXJzOiAnZW5fcGFwZXJzJywgJ+iLseaWh+iuuuaWh+W6kyc6ICdlbl9wYXBlcnMnLCAn6Iux
5paH6K665paHJzogJ2VuX3BhcGVycycsCiAgICAgICAgY2FtcHVzX2NvbW1vbjogJ2NhbXB1c19j
b21tb24nLCAn5pWZ6IKy572RIGVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kWVk
dS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9kSc6ICdjYW1wdXNfY29tbW9uJywgJ+ag
oeWbree9kSc6ICdjYW1wdXNfY29tbW9uJywKICAgICAgICBjdXN0b206ICdjdXN0b20nLCAn6Ieq
5a6a5LmJ55u06L+e572R56uZJzogJ2N1c3RvbScsICfoh6rlrprkuYnnm7Tov54nOiAnY3VzdG9t
JywgJ+iHquWumuS5iSc6ICdjdXN0b20nCiAgICAgIH07CgogICAgICBmdW5jdGlvbiByZXNvbHZl
R3JvdXBJZChyYXcpIHsKICAgICAgICBjb25zdCBrZXkgPSBTdHJpbmcocmF3IHx8ICcnKS50cmlt
KCkudG9Mb3dlckNhc2UoKTsKICAgICAgICByZXR1cm4gR1JPVVBfQUxJQVNfTUFQW2tleV0gfHwg
Jyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNlRW5hYmxlZEZsYWcodmFsLCBmYWxsYmFj
ayA9IHRydWUpIHsKICAgICAgICBpZiAodmFsID09PSB1bmRlZmluZWQgfHwgdmFsID09PSBudWxs
IHx8IHZhbCA9PT0gJycpIHJldHVybiBmYWxsYmFjazsKICAgICAgICBpZiAodHlwZW9mIHZhbCA9
PT0gJ2Jvb2xlYW4nKSByZXR1cm4gdmFsOwogICAgICAgIGNvbnN0IHMgPSBTdHJpbmcodmFsKS50
cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICBpZiAoWycwJywgJ2ZhbHNlJywgJ25vJywgJ29m
ZicsICduJywgJ+WBnOeUqCcsICflhbPpl60nLCAn5YWzJ10uaW5jbHVkZXMocykpIHJldHVybiBm
YWxzZTsKICAgICAgICBpZiAoWycxJywgJ3RydWUnLCAneWVzJywgJ29uJywgJ3knLCAn5ZCv55So
JywgJ+W8gOWQrycsICflvIAnXS5pbmNsdWRlcyhzKSkgcmV0dXJuIHRydWU7CiAgICAgICAgcmV0
dXJuIGZhbGxiYWNrOwogICAgICB9CgogICAgICBmdW5jdGlvbiBjc3ZFc2NhcGUodmFsKSB7CiAg
ICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwgPz8gJycpOwogICAgICAgIHJldHVybiAvWyIsXHJc
bl0vLnRlc3QocykgPyBgIiR7cy5yZXBsYWNlKC8iL2csICciIicpfSJgIDogczsKICAgICAgfQoK
ICAgICAgZnVuY3Rpb24gcGFyc2VDc3ZMaW5lKGxpbmUpIHsKICAgICAgICBjb25zdCBvdXQgPSBb
XTsKICAgICAgICBsZXQgY3VyID0gJyc7CiAgICAgICAgbGV0IGluUXVvdGVzID0gZmFsc2U7CiAg
ICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBsaW5lLmxlbmd0aDsgaSsrKSB7CiAgICAgICAgICBj
b25zdCBjaCA9IGxpbmVbaV07CiAgICAgICAgICBpZiAoaW5RdW90ZXMpIHsKICAgICAgICAgICAg
aWYgKGNoID09PSAnIicgJiYgbGluZVtpICsgMV0gPT09ICciJykgeyBjdXIgKz0gJyInOyBpKys7
IH0KICAgICAgICAgICAgZWxzZSBpZiAoY2ggPT09ICciJykgaW5RdW90ZXMgPSBmYWxzZTsKICAg
ICAgICAgICAgZWxzZSBjdXIgKz0gY2g7CiAgICAgICAgICB9IGVsc2UgaWYgKGNoID09PSAnIicp
IHsKICAgICAgICAgICAgaW5RdW90ZXMgPSB0cnVlOwogICAgICAgICAgfSBlbHNlIGlmIChjaCA9
PT0gJywnKSB7CiAgICAgICAgICAgIG91dC5wdXNoKGN1ci50cmltKCkpOwogICAgICAgICAgICBj
dXIgPSAnJzsKICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGN1ciArPSBjaDsKICAgICAg
ICAgIH0KICAgICAgICB9CiAgICAgICAgb3V0LnB1c2goY3VyLnRyaW0oKSk7CiAgICAgICAgcmV0
dXJuIG91dDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVt
cygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9IGdldEdyb3VwSWRzKCk7CiAgICAgICAgY29u
c3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5kaXNhYmxlZF9kb21haW5zIHx8
IFtdKTsKICAgICAgICBjb25zdCBjdXN0b21FbnRyaWVzID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9l
bnRyaWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGl0ZW1zID0gW107CiAgICAgICAgZm9yIChjb25z
dCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZv
KGdpZCk7CiAgICAgICAgICBmb3IgKGNvbnN0IGQgb2YgaW5mby5kb21haW5zKSB7CiAgICAgICAg
ICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAg
Z3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGQuZG9tYWluLAog
ICAgICAgICAgICAgIGxhYmVsOiBkLmxhYmVsIHx8IGQuZG9tYWluLAogICAgICAgICAgICAgIGVu
YWJsZWQ6ICFkaXNhYmxlZFNldC5oYXMoZC5kb21haW4pCiAgICAgICAgICAgIH0pOwogICAgICAg
ICAgfQogICAgICAgICAgZm9yIChjb25zdCBjIG9mIGN1c3RvbUVudHJpZXMpIHsKICAgICAgICAg
ICAgaWYgKGMuZ3JvdXAgIT09IGdpZCkgY29udGludWU7CiAgICAgICAgICAgIGl0ZW1zLnB1c2go
ewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5m
by50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGMuZG9tYWluLAogICAgICAgICAgICAgIGxh
YmVsOiBjLmxhYmVsIHx8IGMuZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6IGMuZW5hYmxl
ZCAhPT0gZmFsc2UKICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICAg
IHJldHVybiBpdGVtczsKICAgICAgfQoKICAgICAgJCgnI2RyLWltcG9ydC1idG4nKS5hZGRFdmVu
dExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0
YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNh
dDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhmYWxsYmFja0dpZCk7CiAgICAg
ICAgJCgnI2ltcC10aXRsZScpLnRleHRDb250ZW50ID0gJ+WvvOWFpeebtOi/nuinhOWIme+8iOaU
r+aMgei3qOWIhue7hO+8iSc7CiAgICAgICAgJCgnI2ltcC1kZXNjJykudGV4dENvbnRlbnQgPSBg
5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f
5ZCN5Y676YeN77yb55yB55Wl5YiG57uE5YiX5pe26buY6K6k5b2S5YWl44CMJHtpbmZvLnRpdGxl
feOAjeOAgmA7CiAgICAgICAgJCgnI2ltcC1vdmVyd3JpdGUnKS5jaGVja2VkID0gZmFsc2U7CiAg
ICAgICAgaW1wb3J0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNpbXAt
Y3N2LXRwbC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBj
b25zdCBsaW5lcyA9IFsKICAgICAgICAgICdncm91cCxkb21haW4sbGFiZWwsZW5hYmxlZCcsCiAg
ICAgICAgICAn5Lit5paH6K665paH5bqTLGh0dHBzOi8vd3d3LmNua2kubmV0LOS4reWbveefpee9
kSwxJywKICAgICAgICAgICfoi7HmloforrrmloflupMsaHR0cHM6Ly9pZWVleHBsb3JlLmllZWUu
b3JnL2RvY3VtZW50LzEyMyxJRUVFIFhwbG9yZSwxJywKICAgICAgICAgICfmlZnogrLnvZEgZWR1
LmNuLGVkdS5jbizkuK3lm73mlZnogrLnp5HnoJTnvZEsMScsCiAgICAgICAgICAn6Ieq5a6a5LmJ
55u06L+e572R56uZLGh0dHBzOi8vbGliLm5ldS5lZHUuY24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaG
LDEnCiAgICAgICAgXTsKICAgICAgICBjb25zdCBjc3YgPSAnXHVGRUZGJyArIGxpbmVzLmpvaW4o
J1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25zdCB1cmwgPSBVUkwuY3JlYXRlT2JqZWN0VVJM
KG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0L2NzdjtjaGFyc2V0PXV0Zi04JyB9KSk7CiAg
ICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhy
ZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtdGVtcGxhdGUuY3N2
JzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0VGltZW91dCgoKSA9PiBVUkwucmV2b2tl
T2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICB9KTsKCiAgICAgICQoJyNpbXAtcGljay1maWxl
LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGltcG9ydERp
YWxvZy5jbG9zZSgpOwogICAgICAgICQoJyNkci1maWxlLWlucHV0JykuY2xpY2soKTsKICAgICAg
fSk7CgogICAgICAkKCcjZHItZmlsZS1pbnB1dCcpLmFkZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScs
IGUgPT4gewogICAgICAgIGNvbnN0IGlucHV0ID0gZS50YXJnZXQ7CiAgICAgICAgY29uc3QgZmls
ZSA9IGlucHV0LmZpbGVzICYmIGlucHV0LmZpbGVzWzBdOwogICAgICAgIGlmICghZmlsZSkgcmV0
dXJuOwogICAgICAgIGNvbnN0IG92ZXJ3cml0ZSA9IEJvb2xlYW4oJCgnI2ltcC1vdmVyd3JpdGUn
KSAmJiAkKCcjaW1wLW92ZXJ3cml0ZScpLmNoZWNrZWQpOwogICAgICAgIGNvbnN0IHJlYWRlciA9
IG5ldyBGaWxlUmVhZGVyKCk7CiAgICAgICAgcmVhZGVyLm9ubG9hZCA9IGFzeW5jICgpID0+IHsK
ICAgICAgICAgIGNvbnN0IHRleHQgPSBTdHJpbmcocmVhZGVyLnJlc3VsdCB8fCAnJyk7CiAgICAg
ICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8g
J2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICAgIGNvbnN0IGdyb3VwSWRzID0g
Z2V0R3JvdXBJZHMoKTsKICAgICAgICAgIGNvbnN0IHZhbGlkR3JvdXBTZXQgPSBuZXcgU2V0KGdy
b3VwSWRzKTsKCiAgICAgICAgICBjb25zdCByYXdSZWNvcmRzID0gW107CiAgICAgICAgICBsZXQg
ZmlsZUVuYWJsZWRHcm91cHMgPSBudWxsOwogICAgICAgICAgbGV0IGZpbGVEaXNhYmxlZERvbWFp
bnMgPSBudWxsOwoKICAgICAgICAgIGNvbnN0IGZuYW1lID0gZmlsZS5uYW1lLnRvTG93ZXJDYXNl
KCk7CiAgICAgICAgICBpZiAoZm5hbWUuZW5kc1dpdGgoJy5qc29uJykpIHsKICAgICAgICAgICAg
dHJ5IHsKICAgICAgICAgICAgICBjb25zdCBvYmogPSBKU09OLnBhcnNlKHRleHQpOwogICAgICAg
ICAgICAgIGlmIChvYmogJiYgIUFycmF5LmlzQXJyYXkob2JqKSkgewogICAgICAgICAgICAgICAg
aWYgKEFycmF5LmlzQXJyYXkob2JqLmVuYWJsZWRfZ3JvdXBzKSkgewogICAgICAgICAgICAgICAg
ICBmaWxlRW5hYmxlZEdyb3VwcyA9IG9iai5lbmFibGVkX2dyb3Vwcy5tYXAocmVzb2x2ZUdyb3Vw
SWQpLmZpbHRlcihnID0+IHZhbGlkR3JvdXBTZXQuaGFzKGcpKTsKICAgICAgICAgICAgICAgIH0K
ICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0FycmF5KG9iai5kaXNhYmxlZF9kb21haW5zKSkg
ewogICAgICAgICAgICAgICAgICBmaWxlRGlzYWJsZWREb21haW5zID0gb2JqLmRpc2FibGVkX2Rv
bWFpbnMubWFwKG5vcm1hbGl6ZVJvb3REb21haW4pLmZpbHRlcihCb29sZWFuKTsKICAgICAgICAg
ICAgICAgIH0KICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgY29uc3QgbGlzdCA9IEFycmF5
LmlzQXJyYXkob2JqKQogICAgICAgICAgICAgICAgPyBvYmoKICAgICAgICAgICAgICAgIDogKEFy
cmF5LmlzQXJyYXkob2JqLml0ZW1zKSA/IG9iai5pdGVtcyA6IChvYmouY3VzdG9tX2VudHJpZXMg
fHwgb2JqLnNpdGVzIHx8IG9iai5kb21haW5zIHx8IFtdKSk7CiAgICAgICAgICAgICAgbGlzdC5m
b3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICAgICAgaWYgKHR5cGVvZiBpdGVtID09PSAnc3Ry
aW5nJykgewogICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJh
Y2tHaWQsIGRvbWFpbjogaXRlbSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAg
ICAgICAgICAgfSBlbHNlIGlmIChpdGVtICYmIHR5cGVvZiBpdGVtID09PSAnb2JqZWN0Jykgewog
ICAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVzb2x2ZUdyb3VwSWQoaXRlbS5ncm91cCkgfHwg
ZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7CiAgICAgICAg
ICAgICAgICAgICAgZ3JvdXA6IGcsCiAgICAgICAgICAgICAgICAgICAgZG9tYWluOiBpdGVtLmRv
bWFpbiwKICAgICAgICAgICAgICAgICAgICBsYWJlbDogaXRlbS5sYWJlbCB8fCBpdGVtLm5hbWUg
fHwgJycsCiAgICAgICAgICAgICAgICAgICAgZW5hYmxlZDogcGFyc2VFbmFibGVkRmxhZyhpdGVt
LmVuYWJsZWQsIHRydWUpCiAgICAgICAgICAgICAgICAgIH0pOwogICAgICAgICAgICAgICAgfQog
ICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9IGNhdGNoIChfKSB7CiAgICAgICAgICAgICAg
dG9hc3QoJ0pTT04g5paH5Lu26Kej5p6Q5aSx6LSlJywgdHJ1ZSk7CiAgICAgICAgICAgICAgaW5w
dXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgICByZXR1cm47CiAgICAgICAgICAgIH0KICAgICAg
ICAgIH0gZWxzZSBpZiAoZm5hbWUuZW5kc1dpdGgoJy5jc3YnKSkgewogICAgICAgICAgICB0ZXh0
LnJlcGxhY2UoL15cdUZFRkYvLCAnJykuc3BsaXQoL1xyP1xuLykuZm9yRWFjaChsaW5lID0+IHsK
ICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0gbGluZS50cmltKCk7CiAgICAgICAgICAgICAg
aWYgKCF0cmltbWVkKSByZXR1cm47CiAgICAgICAgICAgICAgY29uc3QgY29scyA9IHBhcnNlQ3N2
TGluZSh0cmltbWVkKTsKICAgICAgICAgICAgICBpZiAoIWNvbHMubGVuZ3RoIHx8ICFjb2xzWzBd
KSByZXR1cm47CiAgICAgICAgICAgICAgaWYgKC9eKGdyb3VwfOWIhue7hHznu4R8ZG9tYWlufOWf
n+WQjXznvZHnq5kpJC9pLnRlc3QoY29sc1swXSkgJiYgKCFjb2xzWzFdIHx8IC9eKGRvbWFpbnzl
n5/lkI18572R56uZfGxhYmVsfOWkh+azqCkkL2kudGVzdChjb2xzWzFdKSkpIHsKICAgICAgICAg
ICAgICAgIHJldHVybjsKICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgaWYgKGNvbHMubGVu
Z3RoID49IDQpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcgPSByZXNvbHZlR3JvdXBJZChjb2xz
WzBdKSB8fCBmYWxsYmFja0dpZDsKICAgICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdy
b3VwOiBnLCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiBw
YXJzZUVuYWJsZWRGbGFnKGNvbHNbM10sIHRydWUpIH0pOwogICAgICAgICAgICAgIH0gZWxzZSBp
ZiAoY29scy5sZW5ndGggPT09IDMpIHsKICAgICAgICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2
ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAgICBpZiAoZzApIHsKICAgICAgICAgICAg
ICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcwLCBkb21haW46IGNvbHNbMV0sIGxhYmVs
OiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNl
IHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lk
LCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVu
YWJsZWRGbGFnKGNvbHNbMl0sIHRydWUpIH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAg
ICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDIpIHsKICAgICAgICAgICAgICAgIGNvbnN0
IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAgICBpZiAoZzAgJiYg
bm9ybWFsaXplUm9vdERvbWFpbihjb2xzWzFdKSkgewogICAgICAgICAgICAgICAgICByYXdSZWNv
cmRzLnB1c2goeyBncm91cDogZzAsIGRvbWFpbjogY29sc1sxXSwgbGFiZWw6ICcnLCBlbmFibGVk
OiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgcmF3
UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVs
OiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfQogICAg
ICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91
cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1swXSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVl
IH0pOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAgfSk7CiAgICAgICAgICB9IGVsc2Ugewog
ICAgICAgICAgICB0ZXh0LnNwbGl0KC9ccj9cbi8pLmZvckVhY2gobGluZSA9PiB7CiAgICAgICAg
ICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJpbSgpOwogICAgICAgICAgICAgIGlmICghdHJp
bW1lZCB8fCB0cmltbWVkLnN0YXJ0c1dpdGgoJyMnKSB8fCAvXnBheWxvYWRccyo6L2kudGVzdCh0
cmltbWVkKSkgcmV0dXJuOwogICAgICAgICAgICAgIGNvbnN0IG0gPSAvRE9NQUlOKD86LVNVRkZJ
WCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHRyaW1tZWQpOwogICAgICAgICAgICAgIHJhd1Jl
Y29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwgZG9tYWluOiBtID8gbVsxXSA6IHRyaW1t
ZWQsIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsKICAgICAgICAgICAgfSk7CiAgICAgICAg
ICB9CgogICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsKCiAgICAgICAgICBjb25zdCBwcmVzZXRN
YXAgPSB7fTsKICAgICAgICAgIGZvciAoY29uc3QgZ2lkIG9mIGdyb3VwSWRzKSB7CiAgICAgICAg
ICAgIHByZXNldE1hcFtnaWRdID0gbmV3IFNldChnZXRQcmVzZXRJbmZvKGdpZCkuZG9tYWlucy5t
YXAoZCA9PiBkLmRvbWFpbi50b0xvd2VyQ2FzZSgpKSk7CiAgICAgICAgICB9CgogICAgICAgICAg
Y29uc3QgbmV4dEVuYWJsZWRHcm91cHMgPSAob3ZlcndyaXRlICYmIGZpbGVFbmFibGVkR3JvdXBz
ICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVFbmFibGVkR3JvdXBzCiAgICAgICAgICAgIDog
Wy4uLihzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10pXTsKICAgICAgICAgIGNvbnN0
IG5leHREaXNhYmxlZFNldCA9IG5ldyBTZXQoKG92ZXJ3cml0ZSAmJiBmaWxlRGlzYWJsZWREb21h
aW5zICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVEaXNhYmxlZERvbWFpbnMKICAgICAgICAg
ICAgOiAoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFpbnMgfHwgW10pKTsKCiAgICAgICAgICBj
b25zdCBjdXN0b21NYXAgPSBuZXcgTWFwKCk7CiAgICAgICAgICBpZiAoIW92ZXJ3cml0ZSkgewog
ICAgICAgICAgICBmb3IgKGNvbnN0IGMgb2YgKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8
fCBbXSkpIHsKICAgICAgICAgICAgICBjdXN0b21NYXAuc2V0KGAke2MuZ3JvdXB9Ojoke2MuZG9t
YWlufWAsIHsgLi4uYyB9KTsKICAgICAgICAgICAgfQogICAgICAgICAgfQoKICAgICAgICAgIGxl
dCBhZGRlZENvdW50ID0gMDsKICAgICAgICAgIGxldCB1cGRhdGVkQ291bnQgPSAwOwogICAgICAg
ICAgbGV0IHNraXBwZWRDb3VudCA9IDA7CiAgICAgICAgICBjb25zdCB0b3VjaGVkR3JvdXBzID0g
bmV3IFNldCgpOwoKICAgICAgICAgIGZvciAoY29uc3QgcmVjIG9mIHJhd1JlY29yZHMpIHsKICAg
ICAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXplUm9vdERvbWFpbihyZWMuZG9tYWluKTsKICAg
ICAgICAgICAgY29uc3QgZ2lkID0gdmFsaWRHcm91cFNldC5oYXMocmVjLmdyb3VwKSA/IHJlYy5n
cm91cCA6IGZhbGxiYWNrR2lkOwogICAgICAgICAgICBpZiAoIWRvbSkgeyBza2lwcGVkQ291bnQr
KzsgY29udGludWU7IH0KICAgICAgICAgICAgdG91Y2hlZEdyb3Vwcy5hZGQoZ2lkKTsKICAgICAg
ICAgICAgaWYgKHByZXNldE1hcFtnaWRdICYmIHByZXNldE1hcFtnaWRdLmhhcyhkb20pKSB7CiAg
ICAgICAgICAgICAgY29uc3Qgd2FzRGlzYWJsZWQgPSBuZXh0RGlzYWJsZWRTZXQuaGFzKGRvbSk7
CiAgICAgICAgICAgICAgaWYgKHJlYy5lbmFibGVkKSBuZXh0RGlzYWJsZWRTZXQuZGVsZXRlKGRv
bSk7CiAgICAgICAgICAgICAgZWxzZSBuZXh0RGlzYWJsZWRTZXQuYWRkKGRvbSk7CiAgICAgICAg
ICAgICAgaWYgKHdhc0Rpc2FibGVkID09PSByZWMuZW5hYmxlZCkgdXBkYXRlZENvdW50Kys7CiAg
ICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgY29uc3Qga2V5
ID0gYCR7Z2lkfTo6JHtkb219YDsKICAgICAgICAgICAgY29uc3QgbGFiZWwgPSBTdHJpbmcocmVj
LmxhYmVsIHx8ICcnKS50cmltKCk7CiAgICAgICAgICAgIGlmIChjdXN0b21NYXAuaGFzKGtleSkp
IHsKICAgICAgICAgICAgICBjb25zdCBwcmV2ID0gY3VzdG9tTWFwLmdldChrZXkpOwogICAgICAg
ICAgICAgIGNvbnN0IG5leHRMYWJlbCA9IGxhYmVsIHx8IHByZXYubGFiZWwgfHwgZG9tOwogICAg
ICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0gcmVjLmVuYWJsZWQgIT09IGZhbHNlOwogICAg
ICAgICAgICAgIGlmIChwcmV2LmxhYmVsICE9PSBuZXh0TGFiZWwgfHwgKHByZXYuZW5hYmxlZCAh
PT0gZmFsc2UpICE9PSBuZXh0RW5hYmxlZCkgewogICAgICAgICAgICAgICAgY3VzdG9tTWFwLnNl
dChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBkb20sIGxhYmVsOiBuZXh0TGFiZWwsIGVuYWJs
ZWQ6IG5leHRFbmFibGVkIH0pOwogICAgICAgICAgICAgICAgdXBkYXRlZENvdW50Kys7CiAgICAg
ICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgIGN1c3RvbU1hcC5z
ZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjogZG9tLCBsYWJlbDogbGFiZWwgfHwgZG9tLCBl
bmFibGVkOiByZWMuZW5hYmxlZCAhPT0gZmFsc2UgfSk7CiAgICAgICAgICAgICAgYWRkZWRDb3Vu
dCsrOwogICAgICAgICAgICB9CiAgICAgICAgICB9CgogICAgICAgICAgaWYgKCFvdmVyd3JpdGUg
JiYgYWRkZWRDb3VudCA9PT0gMCAmJiB1cGRhdGVkQ291bnQgPT09IDApIHsKICAgICAgICAgICAg
dG9hc3QoYOacquWPkeeOsOWPr+aWsOWinuaIluabtOaWsOeahOacieaViOinhOWImSR7c2tpcHBl
ZENvdW50ID8gYO+8iOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWI77yJYCA6ICcnfWAs
IHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAgICB9CgogICAgICAgICAgY29uc3Qg
c3VtbWFyeSA9IG92ZXJ3cml0ZQogICAgICAgICAgICA/IGDlt7LmlbTmnLrov5jljp/vvJrmlrDl
op4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWP
iiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJYAogICAgICAgICAgICA6IGDlt7Ll
r7zlhaXvvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9
IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE77yJYDsKICAgICAg
ICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBu
ZXh0RW5hYmxlZEdyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXkuZnJv
bShuZXh0RGlzYWJsZWRTZXQpLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXkuZnJv
bShjdXN0b21NYXAudmFsdWVzKCkpCiAgICAgICAgICB9LCBza2lwcGVkQ291bnQgPyBgJHtzdW1t
YXJ5fe+8jOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h5peg5pWIYCA6IHN1bW1hcnkpOwogICAg
ICAgIH07CiAgICAgICAgcmVhZGVyLnJlYWRBc1RleHQoZmlsZSk7CiAgICAgIH0pOwoKICAgICAg
JCgnI2RyLWV4cG9ydC1jc3YtYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7
CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0QWxsRGlyZWN0UnVsZUl0ZW1zKCk7CiAgICAg
ICAgY29uc3Qgcm93cyA9IFsnZ3JvdXAsZG9tYWluLGxhYmVsLGVuYWJsZWQnXTsKICAgICAgICBm
b3IgKGNvbnN0IGl0IG9mIGl0ZW1zKSB7CiAgICAgICAgICByb3dzLnB1c2goWwogICAgICAgICAg
ICBjc3ZFc2NhcGUoaXQuZ3JvdXBUaXRsZSksCiAgICAgICAgICAgIGNzdkVzY2FwZShpdC5kb21h
aW4pLAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQubGFiZWwpLAogICAgICAgICAgICBpdC5lbmFi
bGVkID8gJzEnIDogJzAnCiAgICAgICAgICBdLmpvaW4oJywnKSk7CiAgICAgICAgfQogICAgICAg
IGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgcm93cy5qb2luKCdcclxuJykgKyAnXHJcbic7CiAgICAg
ICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbY3N2XSwgeyB0eXBl
OiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwogICAgICAgIGNvbnN0IGEgPSBkb2N1bWVu
dC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5ocmVmID0gdXJsOwogICAgICAgIGEuZG93
bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWFsbC5jc3YnOwogICAgICAgIGEuY2xpY2soKTsKICAgICAg
ICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAg
ICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g
5p2h6KeE5YiZ77yIQ1NW77yJYCk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1qc29u
LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGNvbnN0IGl0
ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpOwogICAgICAgIGNvbnN0IHBheWxvYWQg
PSB7CiAgICAgICAgICB2ZXJzaW9uOiAyLAogICAgICAgICAgZXhwb3J0ZWRfYXQ6IG5ldyBEYXRl
KCkudG9JU09TdHJpbmcoKSwKICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEu
ZW5hYmxlZF9ncm91cHMgfHwgW10sCiAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5k
ckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSwKICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBz
dGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10sCiAgICAgICAgICBpdGVtczogaXRlbXMu
bWFwKCh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pID0+ICh7IGdyb3VwLCBkb21h
aW4sIGxhYmVsLCBlbmFibGVkIH0pKQogICAgICAgIH07CiAgICAgICAgY29uc3QgdXJsID0gVVJM
LmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbSlNPTi5zdHJpbmdpZnkocGF5bG9hZCwgbnVsbCwg
MildLCB7IHR5cGU6ICdhcHBsaWNhdGlvbi9qc29uJyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRv
Y3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAg
YS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYmFja3VwLmpzb24nOwogICAgICAgIGEuY2xpY2so
KTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmplY3RVUkwodXJsKSwgMTAw
MCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWIhue7hOWFsSAke2l0ZW1z
Lmxlbmd0aH0g5p2h6KeE5YiZ77yISlNPTu+8iWApOwogICAgICB9KTsKCiAgICAgIC8qIEluaXRp
YWwgTG9hZCAmIEluZGVwZW5kZW50IFBvbGxpbmcgKDFzIHVzZXJzLCA1cyBzeXN0ZW0gaGVhbHRo
LCA2MHMgaGlzdG9yeSkgKi8KICAgICAgbG9hZCh0cnVlKTsKICAgICAgbG9hZFN5c3RlbSgpOwog
ICAgICBsb2FkSGlzdG9yeSgpOwogICAgICBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAgc2V0SW50
ZXJ2YWwoKCkgPT4gewogICAgICAgIGNvbnN0IG1vZGFsT3BlbiA9IHN0YXRlLmRyYXdlclVzZXIg
IT09IG51bGwgfHwgY3JlYXRlRGlhbG9nLm9wZW4gfHwgcmVzZXREaWFsb2cub3BlbiB8fCByZXNl
dFJlc3VsdERpYWxvZy5vcGVuIHx8IGRlbGV0ZURpYWxvZy5vcGVuIHx8IGltcG9ydERpYWxvZy5v
cGVuOwogICAgICAgIGlmICghc3RhdGUuYnVzeSAmJiAhbW9kYWxPcGVuKSBsb2FkKGZhbHNlKTsK
ICAgICAgfSwgMTAwMCk7CiAgICAgIHNldEludGVydmFsKCgpID0+IHsgbG9hZFN5c3RlbSgpOyB9
LCA1MDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4geyBsb2FkSGlzdG9yeSgpOyB9LCA2MDAw
MCk7CiAgICB9KSgpOwogIDwvc2NyaXB0Pgo8L2JvZHk+CjwvaHRtbD4K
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
