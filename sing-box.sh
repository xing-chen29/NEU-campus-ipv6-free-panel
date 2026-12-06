#!/usr/bin/env bash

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
Zy1ib3ggdjJyYXlfYXBpIGJ1aWxkIHRhZy4KIiIiCgpmcm9tIF9fZnV0dXJlX18gaW1wb3J0IGFu
bm90YXRpb25zCgppbXBvcnQgYXJncGFyc2UKaW1wb3J0IGNhbGVuZGFyCmltcG9ydCBjb3B5Cmlt
cG9ydCBjb250ZXh0bGliCmltcG9ydCBkYXRldGltZSBhcyBkdAppbXBvcnQgZGVjaW1hbAppbXBv
cnQgaHR0cC5zZXJ2ZXIKaW1wb3J0IGlvCmltcG9ydCBqc29uCmltcG9ydCBvcwppbXBvcnQgcmUK
aW1wb3J0IHNlY3JldHMKaW1wb3J0IHNodXRpbAppbXBvcnQgc29ja2V0CmltcG9ydCBzcWxpdGUz
CmltcG9ydCBzdWJwcm9jZXNzCmltcG9ydCBzeXMKaW1wb3J0IHRpbWUKaW1wb3J0IHVybGxpYi5w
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
IHJlLmNvbXBpbGUociJeXGR7NH0tXGR7Mn0kIikKTUFYX05PVEVfTEVOR1RIID0gNjQKVkFMSURf
U1VCX01PREVTID0gKCJjYW1wdXMiLCAibm9ybWFsIikKUE9SVF9NSU4gPSAzMDAwMApQT1JUX01B
WCA9IDM5OTk5ClRVSUNfUE9SVF9NSU4gPSA0MDAwMApUVUlDX1BPUlRfTUFYID0gNDk5OTkKQ09V
TlRFUl9JTiA9ICJTQlVfSU4iCkNPVU5URVJfT1VUID0gIlNCVV9PVVQiCkNPVU5URVJfUFJFRklY
ID0gIlNCVSIKTUFOQUdFRF9DT05GX0dMT0JTID0gKAogICAgIjMwX3NidXNlcl8qX2h5c3Rlcmlh
Ml9pbmJvdW5kcy5qc29uIiwKICAgICIzMV9zYnVzZXJfKl90dWljX2luYm91bmRzLmpzb24iLAop
ClVTRVJOQU1FX1JFID0gcmUuY29tcGlsZShyIl5bQS1aYS16MC05Xy1dezEsMzJ9JCIpClRPS0VO
X1JFID0gcmUuY29tcGlsZShyIl5bYS1mMC05XXs2NH0kIikKQU5TSV9SRSA9IHJlLmNvbXBpbGUo
ciJceDFiXFtbMC05O10qbSIpCkRJUkVDVF9SVUxFU19NRVRBX0tFWSA9ICJkaXJlY3RfcnVsZXNf
anNvbiIKRElSRUNUX1JVTEVfR1JPVVBfSURTID0gKCJjbl9wYXBlcnMiLCAiZW5fcGFwZXJzIiwg
ImNhbXB1c19jb21tb24iLCAiY3VzdG9tIikKREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQ
U19KU09OID0ganNvbi5kdW1wcygKICAgIGxpc3QoRElSRUNUX1JVTEVfR1JPVVBfSURTKSwgc2Vw
YXJhdG9ycz0oIiwiLCAiOiIpCikKREVGQVVMVF9HTE9CQUxfRElSRUNUX1JVTEVTOiBkaWN0W3N0
ciwgb2JqZWN0XSA9IHsKICAgICJlbmFibGVkX2dyb3VwcyI6IFsiY3VzdG9tIl0sCiAgICAiZGlz
YWJsZWRfZG9tYWlucyI6IFtdLAogICAgImN1c3RvbV9lbnRyaWVzIjogW10sCn0KRElSRUNUX1JV
TEVfUFJFU0VUUzogZGljdFtzdHIsIGRpY3Rbc3RyLCBvYmplY3RdXSA9IHsKICAgICJjbl9wYXBl
cnMiOiB7CiAgICAgICAgImlkIjogImNuX3BhcGVycyIsCiAgICAgICAgIm5hbWUiOiAi5Lit5paH
6K665paH5bqTIiwKICAgICAgICAiZG9tYWlucyI6IFsKICAgICAgICAgICAgeyJkb21haW4iOiAi
Y25raS5uZXQiLCAibGFiZWwiOiAi5Lit5Zu955+l572RIn0sCiAgICAgICAgICAgIHsiZG9tYWlu
IjogIndhbmZhbmdkYXRhLmNvbS5jbiIsICJsYWJlbCI6ICLkuIfmlrnmlbDmja4ifSwKICAgICAg
ICAgICAgeyJkb21haW4iOiAiY3F2aXAuY29tIiwgImxhYmVsIjogIue7tOaZruacn+WIiiJ9LAog
ICAgICAgICAgICB7ImRvbWFpbiI6ICJjaGFveGluZy5jb20iLCAibGFiZWwiOiAi6LaF5pif5Y+R
546wIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImR1eGl1LmNvbSIsICJsYWJlbCI6ICLor7vn
p4DlrabmnK8ifSwKICAgICAgICAgICAgeyJkb21haW4iOiAibnN0bC5nb3YuY24iLCAibGFiZWwi
OiAi5Zu95a6256eR5oqA5Zu+5Lmm5paH54yu5Lit5b+DIn0sCiAgICAgICAgXSwKICAgIH0sCiAg
ICAiZW5fcGFwZXJzIjogewogICAgICAgICJpZCI6ICJlbl9wYXBlcnMiLAogICAgICAgICJuYW1l
IjogIuiLseaWh+iuuuaWh+W6kyIsCiAgICAgICAgImRvbWFpbnMiOiBbCiAgICAgICAgICAgIHsi
ZG9tYWluIjogImllZWUub3JnIiwgImxhYmVsIjogIklFRUUgWHBsb3JlIn0sCiAgICAgICAgICAg
IHsiZG9tYWluIjogInNjaWVuY2VkaXJlY3QuY29tIiwgImxhYmVsIjogIlNjaWVuY2VEaXJlY3Qi
fSwKICAgICAgICAgICAgeyJkb21haW4iOiAiZWxzZXZpZXIuY29tIiwgImxhYmVsIjogIkVsc2V2
aWVyIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInNwcmluZ2VyLmNvbSIsICJsYWJlbCI6ICJT
cHJpbmdlciJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJzcHJpbmdlcmxpbmsuY29tIiwgImxh
YmVsIjogIlNwcmluZ2VyTGluayJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJ3ZWJvZnNjaWVu
Y2UuY29tIiwgImxhYmVsIjogIldlYiBvZiBTY2llbmNlIn0sCiAgICAgICAgICAgIHsiZG9tYWlu
IjogImNsYXJpdmF0ZS5jb20iLCAibGFiZWwiOiAiQ2xhcml2YXRlIOenkeedv+WUr+WuiSJ9LAog
ICAgICAgICAgICB7ImRvbWFpbiI6ICJhY20ub3JnIiwgImxhYmVsIjogIkFDTSBEaWdpdGFsIExp
YnJhcnkifSwKICAgICAgICAgICAgeyJkb21haW4iOiAibmF0dXJlLmNvbSIsICJsYWJlbCI6ICJO
YXR1cmUifSwKICAgICAgICAgICAgeyJkb21haW4iOiAid2lsZXkuY29tIiwgImxhYmVsIjogIldp
bGV5In0sCiAgICAgICAgICAgIHsiZG9tYWluIjogInRhbmRmb25saW5lLmNvbSIsICJsYWJlbCI6
ICJUYXlsb3IgJiBGcmFuY2lzIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogIm1kcGkuY29tIiwg
ImxhYmVsIjogIk1EUEkifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiYWNzLm9yZyIsICJsYWJl
bCI6ICJBQ1Mg576O5Zu95YyW5a2m5LyaIn0sCiAgICAgICAgICAgIHsiZG9tYWluIjogImFwcy5v
cmciLCAibGFiZWwiOiAiQVBTIOe+juWbveeJqeeQhuWtpuS8miJ9LAogICAgICAgICAgICB7ImRv
bWFpbiI6ICJpb3Aub3JnIiwgImxhYmVsIjogIklPUCDoi7Hlm73niannkIblrabkvJoifSwKICAg
ICAgICAgICAgeyJkb21haW4iOiAib3hmb3Jkam91cm5hbHMub3JnIiwgImxhYmVsIjogIk94Zm9y
ZCBKb3VybmFscyJ9LAogICAgICAgICAgICB7ImRvbWFpbiI6ICJvdXAuY29tIiwgImxhYmVsIjog
IueJm+a0peWkp+WtpuWHuueJiOekviBPVVAifSwKICAgICAgICAgICAgeyJkb21haW4iOiAiY2Ft
YnJpZGdlLm9yZyIsICJsYWJlbCI6ICLliZHmoaXlpKflrablh7rniYjnpL4ifSwKICAgICAgICAg
ICAgeyJkb21haW4iOiAic2FnZXB1Yi5jb20iLCAibGFiZWwiOiAiU0FHRSBQdWJsaWNhdGlvbnMi
fSwKICAgICAgICAgICAgeyJkb21haW4iOiAic2NpZW5jZWRpcmVjdGFzc2V0cy5jb20iLCAibGFi
ZWwiOiAiU2NpZW5jZURpcmVjdCDpnZnmgIHotYTmupAifSwKICAgICAgICBdLAogICAgfSwKICAg
ICJjYW1wdXNfY29tbW9uIjogewogICAgICAgICJpZCI6ICJjYW1wdXNfY29tbW9uIiwKICAgICAg
ICAibmFtZSI6ICLmlZnogrLnvZEgZWR1LmNuIiwKICAgICAgICAiZG9tYWlucyI6IFsKICAgICAg
ICAgICAgeyJkb21haW4iOiAiZWR1LmNuIiwgImxhYmVsIjogIuWFqOWbvemrmOagoeWPiuenkeeg
lOmZouaJgOWfn+WQjSJ9LAogICAgICAgIF0sCiAgICB9LAogICAgImN1c3RvbSI6IHsKICAgICAg
ICAiaWQiOiAiY3VzdG9tIiwKICAgICAgICAibmFtZSI6ICLoh6rlrprkuYnnm7Tov57nvZHnq5ki
LAogICAgICAgICJkb21haW5zIjogW10sCiAgICB9LAp9Ck1VTFRJX1BBUlRfUFVCTElDX1NVRkZJ
WEVTID0gZnJvemVuc2V0KHsKICAgICJlZHUuY24iLCAiZ292LmNuIiwgImNvbS5jbiIsICJuZXQu
Y24iLCAib3JnLmNuIiwgImFjLmNuIiwgIm1pbC5jbiIsCiAgICAiY28udWsiLCAiYWMudWsiLCAi
b3JnLnVrIiwgImdvdi51ayIsCiAgICAiY28uanAiLCAiYWMuanAiLCAibmUuanAiLCAib3IuanAi
LCAiZ28uanAiLAogICAgImNvbS5oayIsICJlZHUuaGsiLCAiZ292LmhrIiwgIm9yZy5oayIsCiAg
ICAiY29tLnR3IiwgImVkdS50dyIsICJnb3YudHciLCAib3JnLnR3IiwKICAgICJjb20uYXUiLCAi
ZWR1LmF1IiwgImdvdi5hdSIsCiAgICAiY29tLnNnIiwgImVkdS5zZyIsCiAgICAiY28ua3IiLCAi
YWMua3IiLAp9KQpET01BSU5fTEFCRUxfUkUgPSByZS5jb21waWxlKHIiXlthLXowLTldKD86W2Et
ejAtOS1dezAsNjF9W2EtejAtOV0pPyQiKQpTVEFDS19XSU5ET1dfU0VDT05EUyA9IDYwLjAKREFJ
TFlfVVNBR0VfUkVURU5USU9OX0RBWVMgPSAzNQojIHVzZXIgaWQgLT4gY29tYmluZWQgdXBsb2Fk
K2Rvd25sb2FkIGJ5dGVzIGF0IHRoZSBwcmV2aW91cyBhZG1pbiBwb2xsCl9zcGVlZF9zYW1wbGU6
IHR1cGxlW2Zsb2F0LCBkaWN0W2ludCwgaW50XV0gfCBOb25lID0gTm9uZQojIChpZGxlX3RpY2tz
LCB0b3RhbF90aWNrcykgZnJvbSAvcHJvYy9zdGF0Cl9jcHVfc2FtcGxlOiB0dXBsZVtpbnQsIGlu
dF0gfCBOb25lID0gTm9uZQojIFBlci1mYW1pbHkgYnl0ZSB0b3RhbHMgY2FwdHVyZWQgZHVyaW5n
IHRoZSBsYXRlc3QgcmVhZF9jb3VudGVycygpIGNhbGwKX2xhc3RfZmFtaWx5X2NvdW50ZXJzOiBk
aWN0W2ludCwgZGljdFtzdHIsIGludF1dID0ge30KIyA2MC1zZWNvbmQgc2xpZGluZyB3aW5kb3cg
c3RhdGUgZm9yIHJlYWwtdGltZSBhY2Nlc3Nfc3RhY2sgdHJhY2tpbmcKX3N0YWNrX3ByZXZfY291
bnRlcnM6IGRpY3RbaW50LCBkaWN0W3N0ciwgaW50XV0gPSB7fQpfc3RhY2tfd2luZG93OiBkaWN0
W2ludCwgbGlzdFt0dXBsZVtmbG9hdCwgaW50LCBpbnRdXV0gPSB7fQpfbGFzdF9hY2Nlc3Nfc3Rh
Y2s6IGRpY3RbaW50LCBzdHJdID0ge30KCgpjbGFzcyBNYW5hZ2VyRXJyb3IoUnVudGltZUVycm9y
KToKICAgIHBhc3MKCgpjbGFzcyBXZWJSZXF1ZXN0RXJyb3IoTWFuYWdlckVycm9yKToKICAgIGRl
ZiBfX2luaXRfXyhzZWxmLCBzdGF0dXM6IGludCwgbWVzc2FnZTogc3RyKToKICAgICAgICBzdXBl
cigpLl9faW5pdF9fKG1lc3NhZ2UpCiAgICAgICAgc2VsZi5zdGF0dXMgPSBzdGF0dXMKCgpkZWYg
bm93X2lzbygpIC0+IHN0cjoKICAgIHJldHVybiBkdC5kYXRldGltZS5ub3coZHQudGltZXpvbmUu
dXRjKS5yZXBsYWNlKG1pY3Jvc2Vjb25kPTApLmlzb2Zvcm1hdCgpCgoKZGVmIHJ1bihjbWQ6IGxp
c3Rbc3RyXSwgKiwgY2hlY2s6IGJvb2wgPSBUcnVlLCBjYXB0dXJlOiBib29sID0gRmFsc2UpIC0+
IHN1YnByb2Nlc3MuQ29tcGxldGVkUHJvY2Vzc1tzdHJdOgogICAgaWYgRFJZX1JVTjoKICAgICAg
ICByZXR1cm4gc3VicHJvY2Vzcy5Db21wbGV0ZWRQcm9jZXNzKGNtZCwgMCwgIiIsICIiKQogICAg
cmV0dXJuIHN1YnByb2Nlc3MucnVuKAogICAgICAgIGNtZCwKICAgICAgICBjaGVjaz1jaGVjaywK
ICAgICAgICB0ZXh0PVRydWUsCiAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSBpZiBjYXB0
dXJlIGVsc2Ugc3VicHJvY2Vzcy5ERVZOVUxMLAogICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLlBJ
UEUgaWYgY2FwdHVyZSBlbHNlIHN1YnByb2Nlc3MuREVWTlVMTCwKICAgICkKCgpkZWYgY29tbWFu
ZF9leGlzdHMobmFtZTogc3RyKSAtPiBib29sOgogICAgcmV0dXJuIHNodXRpbC53aGljaChuYW1l
KSBpcyBub3QgTm9uZQoKCmRlZiBjb25uZWN0KCkgLT4gc3FsaXRlMy5Db25uZWN0aW9uOgogICAg
V09SS19ESVIubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2Qo
V09SS19ESVIsIDBvNzU1KQogICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChEQl9QQVRILCB0aW1l
b3V0PTMwKQogICAgY29ubi5yb3dfZmFjdG9yeSA9IHNxbGl0ZTMuUm93CiAgICBjb25uLmV4ZWN1
dGUoIlBSQUdNQSBqb3VybmFsX21vZGU9V0FMIikKICAgIGNvbm4uZXhlY3V0ZSgiUFJBR01BIGZv
cmVpZ25fa2V5cz1PTiIpCiAgICBjb25uLmV4ZWN1dGVzY3JpcHQoCiAgICAgICAgIiIiCiAgICAg
ICAgQ1JFQVRFIFRBQkxFIElGIE5PVCBFWElTVFMgdXNlcnMgKAogICAgICAgICAgICBpZCBJTlRF
R0VSIFBSSU1BUlkgS0VZIEFVVE9JTkNSRU1FTlQsCiAgICAgICAgICAgIHVzZXJuYW1lIFRFWFQg
Tk9UIE5VTEwgVU5JUVVFLAogICAgICAgICAgICBpc19hZG1pbiBJTlRFR0VSIE5PVCBOVUxMIERF
RkFVTFQgMCBDSEVDSyAoaXNfYWRtaW4gSU4gKDAsIDEpKSwKICAgICAgICAgICAgdG9rZW4gVEVY
VCBOT1QgTlVMTCBVTklRVUUsCiAgICAgICAgICAgIHBhc3N3b3JkIFRFWFQgTk9UIE5VTEwsCiAg
ICAgICAgICAgIHBvcnQgSU5URUdFUiBOT1QgTlVMTCBVTklRVUUsCiAgICAgICAgICAgIHF1b3Rh
X2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLIChxdW90YV9ieXRlcyA+PSAw
KSwKICAgICAgICAgICAgdXBsb2FkX2J5dGVzIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAwIENI
RUNLICh1cGxvYWRfYnl0ZXMgPj0gMCksCiAgICAgICAgICAgIGRvd25sb2FkX2J5dGVzIElOVEVH
RVIgTk9UIE5VTEwgREVGQVVMVCAwIENIRUNLIChkb3dubG9hZF9ieXRlcyA+PSAwKSwKICAgICAg
ICAgICAgbGFzdF91cGxvYWRfY291bnRlciBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCwKICAg
ICAgICAgICAgbGFzdF9kb3dubG9hZF9jb3VudGVyIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAw
LAogICAgICAgICAgICBlbmFibGVkIElOVEVHRVIgTk9UIE5VTEwgREVGQVVMVCAxIENIRUNLIChl
bmFibGVkIElOICgwLCAxKSksCiAgICAgICAgICAgIGRpc2FibGVkX3JlYXNvbiBURVhUIE5PVCBO
VUxMIERFRkFVTFQgJycsCiAgICAgICAgICAgIG5vdGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICcn
LAogICAgICAgICAgICBleHBpcmVzX2F0IFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJywKICAgICAg
ICAgICAgc3ViX21vZGUgVEVYVCBOT1QgTlVMTCBERUZBVUxUICdjYW1wdXMnIENIRUNLIChzdWJf
bW9kZSBJTiAoJ2NhbXB1cycsICdub3JtYWwnKSksCiAgICAgICAgICAgIGRpcmVjdF9ydWxlX2dy
b3VwcyBURVhUIE5PVCBOVUxMIERFRkFVTFQgJ1siY25fcGFwZXJzIiwiZW5fcGFwZXJzIiwiY2Ft
cHVzX2NvbW1vbiIsImN1c3RvbSJdJywKICAgICAgICAgICAgY3JlYXRlZF9hdCBURVhUIE5PVCBO
VUxMLAogICAgICAgICAgICB1cGRhdGVkX2F0IFRFWFQgTk9UIE5VTEwKICAgICAgICApOwogICAg
ICAgIENSRUFURSBUQUJMRSBJRiBOT1QgRVhJU1RTIG1ldGEgKAogICAgICAgICAgICBrZXkgVEVY
VCBQUklNQVJZIEtFWSwKICAgICAgICAgICAgdmFsdWUgVEVYVCBOT1QgTlVMTAogICAgICAgICk7
CiAgICAgICAgQ1JFQVRFIFRBQkxFIElGIE5PVCBFWElTVFMgZGFpbHlfdXNhZ2UgKAogICAgICAg
ICAgICBkYXkgVEVYVCBOT1QgTlVMTCwKICAgICAgICAgICAgdXNlcl9pZCBJTlRFR0VSIE5PVCBO
VUxMLAogICAgICAgICAgICB1cGxvYWRfYnl0ZXMgSU5URUdFUiBOT1QgTlVMTCBERUZBVUxUIDAg
Q0hFQ0sgKHVwbG9hZF9ieXRlcyA+PSAwKSwKICAgICAgICAgICAgZG93bmxvYWRfYnl0ZXMgSU5U
RUdFUiBOT1QgTlVMTCBERUZBVUxUIDAgQ0hFQ0sgKGRvd25sb2FkX2J5dGVzID49IDApLAogICAg
ICAgICAgICBQUklNQVJZIEtFWSAoZGF5LCB1c2VyX2lkKQogICAgICAgICk7CiAgICAgICAgIiIi
CiAgICApCiAgICBjb2x1bW5zID0ge3Jvd1sxXSBmb3Igcm93IGluIGNvbm4uZXhlY3V0ZSgiUFJB
R01BIHRhYmxlX2luZm8odXNlcnMpIil9CiAgICBpZiAidHVpY19wb3J0IiBub3QgaW4gY29sdW1u
czoKICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICJBTFRFUiBUQUJMRSB1c2VycyBB
REQgQ09MVU1OIHR1aWNfcG9ydCBJTlRFR0VSIE5PVCBOVUxMIERFRkFVTFQgMCBDSEVDSyAodHVp
Y19wb3J0ID49IDApIgogICAgICAgICkKICAgIGlmICJkaXNhYmxlZF9yZWFzb24iIG5vdCBpbiBj
b2x1bW5zOgogICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVz
ZXJzIEFERCBDT0xVTU4gZGlzYWJsZWRfcmVhc29uIFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJyIK
ICAgICAgICApCiAgICBpZiAibm90ZSIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVj
dXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBub3RlIFRFWFQg
Tk9UIE5VTEwgREVGQVVMVCAnJyIKICAgICAgICApCiAgICBpZiAiZXhwaXJlc19hdCIgbm90IGlu
IGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiQUxURVIgVEFCTEUg
dXNlcnMgQUREIENPTFVNTiBleHBpcmVzX2F0IFRFWFQgTk9UIE5VTEwgREVGQVVMVCAnJyIKICAg
ICAgICApCiAgICBpZiAic3ViX21vZGUiIG5vdCBpbiBjb2x1bW5zOgogICAgICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAgICAgIkFMVEVSIFRBQkxFIHVzZXJzIEFERCBDT0xVTU4gc3ViX21vZGUg
VEVYVCBOT1QgTlVMTCBERUZBVUxUICdjYW1wdXMnICIKICAgICAgICAgICAgIkNIRUNLIChzdWJf
bW9kZSBJTiAoJ2NhbXB1cycsICdub3JtYWwnKSkiCiAgICAgICAgKQogICAgaWYgImRpcmVjdF9y
dWxlX2dyb3VwcyIgbm90IGluIGNvbHVtbnM6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAg
ICAgICAiQUxURVIgVEFCTEUgdXNlcnMgQUREIENPTFVNTiBkaXJlY3RfcnVsZV9ncm91cHMgVEVY
VCBOT1QgTlVMTCAiCiAgICAgICAgICAgIGYiREVGQVVMVCAne0RFRkFVTFRfVVNFUl9ESVJFQ1Rf
UlVMRV9HUk9VUFNfSlNPTn0nIgogICAgICAgICkKICAgICAgICBpZiAiZGlyZWN0X3J1bGVzX2Vu
YWJsZWQiIGluIGNvbHVtbnM6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAg
ICAgICJVUERBVEUgdXNlcnMgU0VUIGRpcmVjdF9ydWxlX2dyb3Vwcz0nW10nIFdIRVJFIGRpcmVj
dF9ydWxlc19lbmFibGVkPTAiCiAgICAgICAgICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAgICAg
ICAiQ1JFQVRFIFVOSVFVRSBJTkRFWCBJRiBOT1QgRVhJU1RTIGlkeF91c2Vyc190dWljX3BvcnQg
IgogICAgICAgICJPTiB1c2Vycyh0dWljX3BvcnQpIFdIRVJFIHR1aWNfcG9ydCA+IDAiCiAgICAp
CiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBPUiBJR05PUkUgSU5UTyBtZXRhKGtl
eSx2YWx1ZSkgVkFMVUVTICg/LD8pIiwKICAgICAgICAoU0VSVkVSX1FVT1RBX01FVEFfS0VZLCBz
dHIoREVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQSkpLAogICAgKQogICAgY29ubi5leGVjdXRl
KAogICAgICAgICJJTlNFUlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAo
Pyw/KSIsCiAgICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBzdHIoREVGQVVMVF9C
SUxMSU5HX1JFU0VUX0RBWSkpLAogICAgKQogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNF
UlQgT1IgSUdOT1JFIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAg
KEFVVE9fRElTQUJMRV9NRVRBX0tFWSwgIjAiKSwKICAgICkKICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiSU5TRVJUIE9SIElHTk9SRSBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8sPyki
LAogICAgICAgICgKICAgICAgICAgICAgRElSRUNUX1JVTEVTX01FVEFfS0VZLAogICAgICAgICAg
ICBqc29uLmR1bXBzKERFRkFVTFRfR0xPQkFMX0RJUkVDVF9SVUxFUywgZW5zdXJlX2FzY2lpPUZh
bHNlLCBzZXBhcmF0b3JzPSgiLCIsICI6IikpLAogICAgICAgICksCiAgICApCiAgICBjeWNsZV9p
ZCA9IGN1cnJlbnRfYmlsbGluZ19jeWNsZShjb25uKQogICAgZXhpc3RpbmdfY3ljbGUgPSBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAo
VFJBRkZJQ19NT05USF9NRVRBX0tFWSwpCiAgICApLmZldGNob25lKCkKICAgIGlmIGV4aXN0aW5n
X2N5Y2xlIGlzIE5vbmU6CiAgICAgICAgY29ubi5leGVjdXRlKAogICAgICAgICAgICAiSU5TRVJU
IElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSIsCiAgICAgICAgICAgIChUUkFGRklD
X01PTlRIX01FVEFfS0VZLCBjeWNsZV9pZCksCiAgICAgICAgKQogICAgZWxpZiBMRUdBQ1lfTU9O
VEhfUkUuZnVsbG1hdGNoKGV4aXN0aW5nX2N5Y2xlWyJ2YWx1ZSJdKToKICAgICAgICAjIFNtb290
aCBtaWdyYXRpb24gZnJvbSBsZWdhY3kgWVlZWS1NTSB0byBZWVlZLU1NLUREIHdpdGhvdXQgemVy
b2luZyB1c2FnZS4KICAgICAgICBpZiBleGlzdGluZ19jeWNsZVsidmFsdWUiXSBpbiB7bm93X2Nu
KCkuc3RyZnRpbWUoIiVZLSVtIiksIGN5Y2xlX2lkWzo3XX06CiAgICAgICAgICAgIGNvbm4uZXhl
Y3V0ZSgKICAgICAgICAgICAgICAgICJVUERBVEUgbWV0YSBTRVQgdmFsdWU9PyBXSEVSRSBrZXk9
PyIsCiAgICAgICAgICAgICAgICAoY3ljbGVfaWQsIFRSQUZGSUNfTU9OVEhfTUVUQV9LRVkpLAog
ICAgICAgICAgICApCiAgICBjb25uLmNvbW1pdCgpCiAgICB0cnk6CiAgICAgICAgb3MuY2htb2Qo
REJfUEFUSCwgMG82MDApCiAgICBleGNlcHQgRmlsZU5vdEZvdW5kRXJyb3I6CiAgICAgICAgcGFz
cwogICAgcmV0dXJuIGNvbm4KCgpkZWYgY29ubmVjdF9yZWFkb25seSgpIC0+IHNxbGl0ZTMuQ29u
bmVjdGlvbjoKICAgICIiIk9wZW4gU1FMaXRlIGluIHJlYWQtb25seSBtb2RlIChXQUwtc2FmZSwg
bmV2ZXIgYWNxdWlyZXMgYSB3cml0ZSBsb2NrKS4iIiIKICAgIGlmIG5vdCBEQl9QQVRILmV4aXN0
cygpOgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig1MDMsICLmlbDmja7lupPlsJrmnKrl
iJ3lp4vljJbjgIIiKQogICAgY29ubiA9IHNxbGl0ZTMuY29ubmVjdChmIntEQl9QQVRILnJlc29s
dmUoKS5hc191cmkoKX0/bW9kZT1ybyIsIHVyaT1UcnVlLCB0aW1lb3V0PTEwKQogICAgY29ubi5y
b3dfZmFjdG9yeSA9IHNxbGl0ZTMuUm93CiAgICByZXR1cm4gY29ubgoKCkBjb250ZXh0bGliLmNv
bnRleHRtYW5hZ2VyCmRlZiBwcm9jZXNzX2xvY2soKToKICAgIFdPUktfRElSLm1rZGlyKHBhcmVu
dHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIGxvY2tfcGF0aCA9IFdPUktfRElSIC8gInNiLXVz
ZXIubG9jayIKICAgIHdpdGggbG9ja19wYXRoLm9wZW4oImErIiwgZW5jb2Rpbmc9InV0Zi04Iikg
YXMgbG9ja19maWxlOgogICAgICAgIG9zLmNobW9kKGxvY2tfcGF0aCwgMG82MDApCiAgICAgICAg
aWYgZmNudGwgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGZjbnRsLmZsb2NrKGxvY2tfZmlsZS5m
aWxlbm8oKSwgZmNudGwuTE9DS19FWCkKICAgICAgICB5aWVsZAoKCmRlZiBwYXJzZV9xdW90YV9n
Yih2YWx1ZTogc3RyKSAtPiBpbnQ6CiAgICB0cnk6CiAgICAgICAgYW1vdW50ID0gZGVjaW1hbC5E
ZWNpbWFsKHZhbHVlKQogICAgZXhjZXB0IGRlY2ltYWwuSW52YWxpZE9wZXJhdGlvbiBhcyBleGM6
CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqblv4XpobvmmK/mlbDlrZfv
vIzljZXkvY3kuLogR0LvvJswIOihqOekuuS4jemZkOmHj+OAgiIpIGZyb20gZXhjCiAgICBpZiBu
b3QgYW1vdW50LmlzX2Zpbml0ZSgpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5rWB6YeP
6aKd5bqm5b+F6aG75piv5pyJ6ZmQ5pWw5a2X77yM5Y2V5L2N5Li6IEdC77ybMCDooajnpLrkuI3p
mZDph4/jgIIiKQogICAgaWYgYW1vdW50IDwgMDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3Io
Iua1gemHj+mineW6puS4jeiDveWwj+S6jiAw44CCIikKICAgIHF1b3RhX2J5dGVzID0gaW50KGFt
b3VudCAqIEdJQikKICAgIGlmIHF1b3RhX2J5dGVzID4gMiAqKiA2MyAtIDE6CiAgICAgICAgcmFp
c2UgTWFuYWdlckVycm9yKCLmtYHph4/pop3luqbov4flpKfjgIIiKQogICAgcmV0dXJuIHF1b3Rh
X2J5dGVzCgoKZGVmIHBhcnNlX3NlcnZlcl9xdW90YV90Yih2YWx1ZTogc3RyKSAtPiBpbnQ6CiAg
ICB0cnk6CiAgICAgICAgYW1vdW50ID0gZGVjaW1hbC5EZWNpbWFsKHZhbHVlKQogICAgZXhjZXB0
IGRlY2ltYWwuSW52YWxpZE9wZXJhdGlvbiBhcyBleGM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVy
cm9yKCLmnI3liqHlmajmnIjmtYHph4/lv4XpobvmmK/mlbDlrZfvvIzljZXkvY3kuLogVELjgIIi
KSBmcm9tIGV4YwogICAgaWYgbm90IGFtb3VudC5pc19maW5pdGUoKSBvciBhbW91bnQgPD0gMDoK
ICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacjeWKoeWZqOaciOa1gemHj+W/hemhu+aYr+Wk
p+S6jiAwIOeahOaciemZkOaVsOWtl++8jOWNleS9jeS4uiBUQuOAgiIpCiAgICBxdW90YV9ieXRl
cyA9IGludChhbW91bnQgKiBUSUIpCiAgICBpZiBxdW90YV9ieXRlcyA+IDIgKiogNjMgLSAxOgog
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ6L+H5aSn
44CCIikKICAgIHJldHVybiBxdW90YV9ieXRlcwoKCmRlZiBmbXRfZ2IodmFsdWU6IGludCkgLT4g
c3RyOgogICAgcmV0dXJuIGYie3ZhbHVlIC8gR0lCOi4yZn0gR0IiCgoKZGVmIGZtdF90cmFmZmlj
KHZhbHVlOiBpbnQpIC0+IHN0cjoKICAgIGlmIHZhbHVlID49IFRJQjoKICAgICAgICByZXR1cm4g
ZiJ7dmFsdWUgLyBUSUI6LjJmfSBUQiIKICAgIHJldHVybiBmbXRfZ2IodmFsdWUpCgoKZGVmIG5v
d19jbigpIC0+IGR0LmRhdGV0aW1lOgogICAgcmV0dXJuIGR0LmRhdGV0aW1lLm5vdyhUWl9DTikK
CgpkZWYgdG9kYXlfY25fc3RyKCkgLT4gc3RyOgogICAgcmV0dXJuIG5vd19jbigpLnN0cmZ0aW1l
KCIlWS0lbS0lZCIpCgoKZGVmIHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KHZhbHVlOiBvYmplY3Qp
IC0+IGludDoKICAgIGlmIGlzaW5zdGFuY2UodmFsdWUsIGJvb2wpOgogICAgICAgIHJhaXNlIE1h
bmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5YiwIDMxIOS5i+mXtOeahOaV
tOaVsOOAgiIpCiAgICBpZiBpc2luc3RhbmNlKHZhbHVlLCBpbnQpOgogICAgICAgIGRheSA9IHZh
bHVlCiAgICBlbGlmIGlzaW5zdGFuY2UodmFsdWUsIHN0cikgYW5kIHZhbHVlLnN0cmlwKCkuaXNk
aWdpdCgpOgogICAgICAgIGRheSA9IGludCh2YWx1ZS5zdHJpcCgpKQogICAgZWxzZToKICAgICAg
ICByYWlzZSBNYW5hZ2VyRXJyb3IoIui0puWNlemHjee9ruaXpeW/hemhu+aYryAxIOWIsCAzMSDk
uYvpl7TnmoTmlbTmlbDjgIIiKQogICAgaWYgbm90IDEgPD0gZGF5IDw9IDMxOgogICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcigi6LSm5Y2V6YeN572u5pel5b+F6aG75pivIDEg5YiwIDMxIOS5i+mX
tOeahOaVtOaVsOOAgiIpCiAgICByZXR1cm4gZGF5CgoKZGVmIHBhcnNlX25vdGUodmFsdWU6IG9i
amVjdCkgLT4gc3RyOgogICAgaWYgdmFsdWUgaXMgTm9uZToKICAgICAgICByZXR1cm4gIiIKICAg
IGlmIG5vdCBpc2luc3RhbmNlKHZhbHVlLCBzdHIpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJv
cigi5aSH5rOo5b+F6aG75piv5a2X56ym5Liy44CCIikKICAgIGNsZWFuZWQgPSB2YWx1ZS5zdHJp
cCgpCiAgICBpZiBsZW4oY2xlYW5lZCkgPiBNQVhfTk9URV9MRU5HVEg6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKGYi5aSH5rOo6ZW/5bqm5LiN6IO96LaF6L+HIHtNQVhfTk9URV9MRU5HVEh9
IOS4quWtl+espuOAgiIpCiAgICByZXR1cm4gY2xlYW5lZAoKCmRlZiBwYXJzZV9leHBpcmVzX2F0
KHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIHZhbHVlIGlzIE5vbmU6CiAgICAgICAgcmV0
dXJuICIiCiAgICBpZiBub3QgaXNpbnN0YW5jZSh2YWx1ZSwgc3RyKToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoIuWIsOacn+aXpeacn+agvOW8j+aXoOaViO+8jOW6lOS4uiBZWVlZLU1NLURE
IOaIlueVmeepuuOAgiIpCiAgICBjbGVhbmVkID0gdmFsdWUuc3RyaXAoKQogICAgaWYgbm90IGNs
ZWFuZWQ6CiAgICAgICAgcmV0dXJuICIiCiAgICBpZiBub3QgREFURV9SRS5mdWxsbWF0Y2goY2xl
YW5lZCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliLDmnJ/ml6XmnJ/moLzlvI/ml6Dm
lYjvvIzlupTkuLogWVlZWS1NTS1ERCDmiJbnlZnnqbrjgIIiKQogICAgdHJ5OgogICAgICAgIGR0
LmRhdGUuZnJvbWlzb2Zvcm1hdChjbGVhbmVkKQogICAgZXhjZXB0IFZhbHVlRXJyb3IgYXMgZXhj
OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5Yiw5pyf5pel5pyf5LiN5piv5pyJ5pWI55qE
5YWs5Y6G5pel5pyf44CCIikgZnJvbSBleGMKICAgIHJldHVybiBjbGVhbmVkCgoKZGVmIHBhcnNl
X3N1Yl9tb2RlKHZhbHVlOiBvYmplY3QpIC0+IHN0cjoKICAgIGlmIG5vdCBpc2luc3RhbmNlKHZh
bHVlLCBzdHIpIG9yIHZhbHVlIG5vdCBpbiBWQUxJRF9TVUJfTU9ERVM6CiAgICAgICAgcmFpc2Ug
TWFuYWdlckVycm9yKCLorqLpmIXmqKHlvI/lj6rog73mmK8gY2FtcHVzIOaIliBub3JtYWzjgIIi
KQogICAgcmV0dXJuIHZhbHVlCgoKZGVmIGlzX3VzZXJfZXhwaXJlZChyb3c6IHNxbGl0ZTMuUm93
LCB0b2RheTogc3RyIHwgTm9uZSA9IE5vbmUpIC0+IGJvb2w6CiAgICBpZiByb3dbImlzX2FkbWlu
Il06CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBleHBpcmVzX2F0ID0gcm93WyJleHBpcmVzX2F0
Il0KICAgIGlmIG5vdCBleHBpcmVzX2F0OgogICAgICAgIHJldHVybiBGYWxzZQogICAgcmVmID0g
dG9kYXlfY25fc3RyKCkgaWYgdG9kYXkgaXMgTm9uZSBlbHNlIHRvZGF5CiAgICByZXR1cm4gcmVm
ID4gZXhwaXJlc19hdAoKCmRlZiBleHBpcmVzX2F0X3VuaXhfdHMoZXhwaXJlc19hdDogc3RyKSAt
PiBpbnQgfCBOb25lOgogICAgaWYgbm90IGV4cGlyZXNfYXQ6CiAgICAgICAgcmV0dXJuIE5vbmUK
ICAgIGRhdGVfb2JqID0gZHQuZGF0ZS5mcm9taXNvZm9ybWF0KGV4cGlyZXNfYXQpCiAgICBlbmRf
b2ZfZGF5ID0gZHQuZGF0ZXRpbWUoCiAgICAgICAgZGF0ZV9vYmoueWVhciwgZGF0ZV9vYmoubW9u
dGgsIGRhdGVfb2JqLmRheSwgMjMsIDU5LCA1OSwgdHppbmZvPVRaX0NOCiAgICApCiAgICByZXR1
cm4gaW50KGVuZF9vZl9kYXkudGltZXN0YW1wKCkpCgoKZGVmIGJpbGxpbmdfY3ljbGVfc3RhcnQo
cmVzZXRfZGF5OiBpbnQsIHRvZGF5OiBkdC5kYXRlIHwgTm9uZSA9IE5vbmUpIC0+IHN0cjoKICAg
IHJlZiA9IG5vd19jbigpLmRhdGUoKSBpZiB0b2RheSBpcyBOb25lIGVsc2UgdG9kYXkKICAgIGNs
YW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxlbmRhci5tb250aHJhbmdlKHJlZi55ZWFyLCByZWYu
bW9udGgpWzFdKQogICAgaWYgcmVmLmRheSA+PSBjbGFtcGVkOgogICAgICAgIHJldHVybiBkdC5k
YXRlKHJlZi55ZWFyLCByZWYubW9udGgsIGNsYW1wZWQpLmlzb2Zvcm1hdCgpCiAgICBpZiByZWYu
bW9udGggPT0gMToKICAgICAgICBwcmV2X3llYXIsIHByZXZfbW9udGggPSByZWYueWVhciAtIDEs
IDEyCiAgICBlbHNlOgogICAgICAgIHByZXZfeWVhciwgcHJldl9tb250aCA9IHJlZi55ZWFyLCBy
ZWYubW9udGggLSAxCiAgICBwcmV2X2NsYW1wZWQgPSBtaW4ocmVzZXRfZGF5LCBjYWxlbmRhci5t
b250aHJhbmdlKHByZXZfeWVhciwgcHJldl9tb250aClbMV0pCiAgICByZXR1cm4gZHQuZGF0ZShw
cmV2X3llYXIsIHByZXZfbW9udGgsIHByZXZfY2xhbXBlZCkuaXNvZm9ybWF0KCkKCgpkZWYgY3Vy
cmVudF90cmFmZmljX21vbnRoKHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5vbmUpIC0+IHN0cjoK
ICAgIGRheSA9IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVkgaWYgcmVzZXRfZGF5IGlzIE5vbmUg
ZWxzZSByZXNldF9kYXkKICAgIHJldHVybiBiaWxsaW5nX2N5Y2xlX3N0YXJ0KGRheSkKCgpkZWYg
YmlsbGluZ19yZXNldF9kYXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBpbnQ6CiAgICBy
b3cgPSBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUg
a2V5PT8iLCAoQklMTElOR19SRVNFVF9EQVlfTUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAg
ICB0cnk6CiAgICAgICAgdmFsdWUgPSBpbnQocm93WyJ2YWx1ZSJdKSBpZiByb3cgaXMgbm90IE5v
bmUgZWxzZSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAgICBleGNlcHQgKFR5cGVFcnJvciwg
VmFsdWVFcnJvcik6CiAgICAgICAgdmFsdWUgPSBERUZBVUxUX0JJTExJTkdfUkVTRVRfREFZCiAg
ICBpZiBub3QgMSA8PSB2YWx1ZSA8PSAzMToKICAgICAgICB2YWx1ZSA9IERFRkFVTFRfQklMTElO
R19SRVNFVF9EQVkKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBjdXJyZW50X2JpbGxpbmdfY3ljbGUo
Y29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBzdHI6CiAgICBkYXkgPSBiaWxsaW5nX3Jlc2V0
X2RheShjb25uKQogICAgaWYgZGF5ID09IERFRkFVTFRfQklMTElOR19SRVNFVF9EQVk6CiAgICAg
ICAgcmV0dXJuIGN1cnJlbnRfdHJhZmZpY19tb250aCgpCiAgICB0cnk6CiAgICAgICAgcmV0dXJu
IGN1cnJlbnRfdHJhZmZpY19tb250aChkYXkpCiAgICBleGNlcHQgVHlwZUVycm9yOgogICAgICAg
IHJldHVybiBjdXJyZW50X3RyYWZmaWNfbW9udGgoKQoKCmRlZiBzZXRfYmlsbGluZ19yZXNldF9k
YXkoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBkYXk6IGludCkgLT4gTm9uZToKICAgIHZhbGlk
X2RheSA9IHBhcnNlX2JpbGxpbmdfcmVzZXRfZGF5KGRheSkKICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiSU5TRVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAg
Ik9OIENPTkZMSUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAg
ICAgICAgKEJJTExJTkdfUkVTRVRfREFZX01FVEFfS0VZLCBzdHIodmFsaWRfZGF5KSksCiAgICAp
CiAgICAjIFByb3RlY3QgY3VycmVudCBtb250aCB1c2FnZSBmcm9tIGFjY2lkZW50YWwgcmVzZXQg
d2hlbiBjaGFuZ2luZyBiaWxsaW5nIGRheS4KICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAiSU5T
RVJUIElOVE8gbWV0YShrZXksdmFsdWUpIFZBTFVFUyAoPyw/KSAiCiAgICAgICAgIk9OIENPTkZM
SUNUKGtleSkgRE8gVVBEQVRFIFNFVCB2YWx1ZT1leGNsdWRlZC52YWx1ZSIsCiAgICAgICAgKFRS
QUZGSUNfTU9OVEhfTUVUQV9LRVksIGJpbGxpbmdfY3ljbGVfc3RhcnQodmFsaWRfZGF5KSksCiAg
ICApCiAgICBjb25uLmNvbW1pdCgpCgoKZGVmIGF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gYm9vbDoKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAiU0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChBVVRPX0RJU0FCTEVf
TUVUQV9LRVksKQogICAgKS5mZXRjaG9uZSgpCiAgICByZXR1cm4gcm93IGlzIG5vdCBOb25lIGFu
ZCByb3dbInZhbHVlIl0gPT0gIjEiCgoKZGVmIHNldF9hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGVuYWJsZWQ6IGJvb2wpIC0+IE5vbmU6CiAgICBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMgKD8s
PykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhjbHVk
ZWQudmFsdWUiLAogICAgICAgIChBVVRPX0RJU0FCTEVfTUVUQV9LRVksICIxIiBpZiBlbmFibGVk
IGVsc2UgIjAiKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYgbm9ybWFsaXplX2RpcmVj
dF9kb21haW4ocmF3OiBvYmplY3QpIC0+IHN0cjoKICAgICIiIkV4dHJhY3QgYW5kIG5vcm1hbGl6
ZSBhbiBlVExEKzEgcm9vdCBkb21haW4gZnJvbSBhIFVSTCwgcnVsZSBsaW5lLCBvciBob3N0LiIi
IgogICAgaWYgbm90IGlzaW5zdGFuY2UocmF3LCBzdHIpOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi5Z+f5ZCN5b+F6aG75piv5a2X56ym5Liy44CCIikKICAgIHRleHQgPSByYXcuc3RyaXAo
KQogICAgaWYgbm90IHRleHQ6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLln5/lkI3kuI3o
g73kuLrnqbrjgIIiKQogICAgaWYgdGV4dC5zdGFydHN3aXRoKCItICIpOgogICAgICAgIHRleHQg
PSB0ZXh0WzI6XS5zdHJpcCgpCiAgICB1cHBlciA9IHRleHQudXBwZXIoKQogICAgaWYgdXBwZXIu
c3RhcnRzd2l0aCgiRE9NQUlOLVNVRkZJWCwiKSBvciB1cHBlci5zdGFydHN3aXRoKCJET01BSU4s
Iik6CiAgICAgICAgcGFydHMgPSB0ZXh0LnNwbGl0KCIsIiwgMikKICAgICAgICB0ZXh0ID0gcGFy
dHNbMV0uc3RyaXAoKS5zdHJpcCgiXCInIikgaWYgbGVuKHBhcnRzKSA+PSAyIGVsc2UgIiIKICAg
IGlmIG5vdCB0ZXh0OgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuaXoOaViOeahOWfn+WQ
jeaIlue9keWdgO+8mntyYXd9IikKICAgIGlmICI6Ly8iIGluIHRleHQ6CiAgICAgICAgcGFyc2Vk
ID0gdXJsbGliLnBhcnNlLnVybHNwbGl0KHRleHQpCiAgICBlbHNlOgogICAgICAgIHBhcnNlZCA9
IHVybGxpYi5wYXJzZS51cmxzcGxpdCgiaHR0cDovLyIgKyB0ZXh0KQogICAgaG9zdCA9IChwYXJz
ZWQuaG9zdG5hbWUgb3IgIiIpLnN0cmlwKCkubG93ZXIoKS5yc3RyaXAoIi4iKQogICAgaWYgbm90
IGhvc3Qgb3IgbGVuKGhvc3QpID4gMjUzIG9yICIuIiBub3QgaW4gaG9zdCBvciAiOiIgaW4gaG9z
dDoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTln5/lkI3miJbnvZHlnYDv
vJp7cmF3fSIpCiAgICBsYWJlbHMgPSBob3N0LnNwbGl0KCIuIikKICAgIGlmIGFueShub3QgRE9N
QUlOX0xBQkVMX1JFLmZ1bGxtYXRjaChsYWJlbCkgZm9yIGxhYmVsIGluIGxhYmVscyk6CiAgICAg
ICAgcmFpc2UgTWFuYWdlckVycm9yKGYi5peg5pWI55qE5Z+f5ZCN5oiW572R5Z2A77yae3Jhd30i
KQogICAgaWYgbGFiZWxzWy0xXS5pc2RpZ2l0KCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9y
KGYi5LuF5pSv5oyB5Z+f5ZCN77yM5LiN5pSv5oyBIElQIOWcsOWdgO+8mntyYXd9IikKICAgIGlm
IGhvc3QgaW4gTVVMVElfUEFSVF9QVUJMSUNfU1VGRklYRVM6CiAgICAgICAgcmV0dXJuIGhvc3QK
ICAgIGlmIGxlbihsYWJlbHMpID49IDMgYW5kICIuIi5qb2luKGxhYmVsc1stMjpdKSBpbiBNVUxU
SV9QQVJUX1BVQkxJQ19TVUZGSVhFUzoKICAgICAgICByZXR1cm4gIi4iLmpvaW4obGFiZWxzWy0z
Ol0pCiAgICByZXR1cm4gIi4iLmpvaW4obGFiZWxzWy0yOl0pCgoKZGVmIHBhcnNlX3VzZXJfZGly
ZWN0X3J1bGVfZ3JvdXBzKHJhdzogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAgICBpZiBpc2luc3Rh
bmNlKHJhdywgbGlzdCk6CiAgICAgICAgaXRlbXMgPSByYXcKICAgIGVsaWYgaXNpbnN0YW5jZShy
YXcsIHN0cik6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBwYXJzZWQgPSBqc29uLmxvYWRzKHJh
dykKICAgICAgICBleGNlcHQganNvbi5KU09ORGVjb2RlRXJyb3I6CiAgICAgICAgICAgIHJldHVy
biBsaXN0KERJUkVDVF9SVUxFX0dST1VQX0lEUykKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShw
YXJzZWQsIGxpc3QpOgogICAgICAgICAgICByZXR1cm4gbGlzdChESVJFQ1RfUlVMRV9HUk9VUF9J
RFMpCiAgICAgICAgaXRlbXMgPSBwYXJzZWQKICAgIGVsc2U6CiAgICAgICAgcmV0dXJuIGxpc3Qo
RElSRUNUX1JVTEVfR1JPVVBfSURTKQogICAgYWxsb3dlZCA9IHtpdGVtIGZvciBpdGVtIGluIGl0
ZW1zIGlmIGlzaW5zdGFuY2UoaXRlbSwgc3RyKSBhbmQgaXRlbSBpbiBESVJFQ1RfUlVMRV9HUk9V
UF9JRFN9CiAgICByZXR1cm4gW2dpZCBmb3IgZ2lkIGluIERJUkVDVF9SVUxFX0dST1VQX0lEUyBp
ZiBnaWQgaW4gYWxsb3dlZF0KCgpkZWYgdmFsaWRhdGVfZGlyZWN0X3J1bGVfZ3JvdXBzX2lucHV0
KGdyb3Vwczogb2JqZWN0KSAtPiBsaXN0W3N0cl06CiAgICBpZiBub3QgaXNpbnN0YW5jZShncm91
cHMsIGxpc3QpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiZ3JvdXBzIOW/hemhu+aYr+WI
hue7hCBJRCDmlbDnu4TjgIIiKQogICAgc2Vlbjogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIGl0
ZW0gaW4gZ3JvdXBzOgogICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKGl0ZW0sIHN0cikgb3IgaXRl
bSBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgogICAgICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoZiLml6DmlYjnmoTnm7Tov57op4TliJnliIbnu4TvvJp7aXRlbX0iKQogICAgICAgIHNl
ZW4uYWRkKGl0ZW0pCiAgICByZXR1cm4gW2dpZCBmb3IgZ2lkIGluIERJUkVDVF9SVUxFX0dST1VQ
X0lEUyBpZiBnaWQgaW4gc2Vlbl0KCgpkZWYgbG9hZF9kaXJlY3RfcnVsZXNfY29uZmlnKGNvbm46
IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICByb3cgPSBjb25u
LmV4ZWN1dGUoCiAgICAgICAgIlNFTEVDVCB2YWx1ZSBGUk9NIG1ldGEgV0hFUkUga2V5PT8iLCAo
RElSRUNUX1JVTEVTX01FVEFfS0VZLCkKICAgICkuZmV0Y2hvbmUoKQogICAgcmF3OiBkaWN0W3N0
ciwgb2JqZWN0XSA9IHt9CiAgICBpZiByb3cgaXMgbm90IE5vbmU6CiAgICAgICAgdHJ5OgogICAg
ICAgICAgICBwYXJzZWQgPSBqc29uLmxvYWRzKHJvd1sidmFsdWUiXSkKICAgICAgICAgICAgaWYg
aXNpbnN0YW5jZShwYXJzZWQsIGRpY3QpOgogICAgICAgICAgICAgICAgcmF3ID0gcGFyc2VkCiAg
ICAgICAgZXhjZXB0IGpzb24uSlNPTkRlY29kZUVycm9yOgogICAgICAgICAgICByYXcgPSB7fQog
ICAgcmF3X2VuYWJsZWQgPSByYXcuZ2V0KCJlbmFibGVkX2dyb3VwcyIsIERFRkFVTFRfR0xPQkFM
X0RJUkVDVF9SVUxFU1siZW5hYmxlZF9ncm91cHMiXSkKICAgIGlmIGlzaW5zdGFuY2UocmF3X2Vu
YWJsZWQsIGxpc3QpOgogICAgICAgIGVuYWJsZWRfc2V0ID0ge2cgZm9yIGcgaW4gcmF3X2VuYWJs
ZWQgaWYgaXNpbnN0YW5jZShnLCBzdHIpIGFuZCBnIGluIERJUkVDVF9SVUxFX0dST1VQX0lEU30K
ICAgICAgICBlbmFibGVkX2dyb3VwcyA9IFtnaWQgZm9yIGdpZCBpbiBESVJFQ1RfUlVMRV9HUk9V
UF9JRFMgaWYgZ2lkIGluIGVuYWJsZWRfc2V0XQogICAgZWxzZToKICAgICAgICBlbmFibGVkX2dy
b3VwcyA9IFsiY3VzdG9tIl0KICAgIHJhd19kaXNhYmxlZCA9IHJhdy5nZXQoImRpc2FibGVkX2Rv
bWFpbnMiLCBbXSkKICAgIGRpc2FibGVkX2RvbWFpbnM6IGxpc3Rbc3RyXSA9IFtdCiAgICBpZiBp
c2luc3RhbmNlKHJhd19kaXNhYmxlZCwgbGlzdCk6CiAgICAgICAgc2Vlbl9kaXNhYmxlZDogc2V0
W3N0cl0gPSBzZXQoKQogICAgICAgIGZvciBpdGVtIGluIHJhd19kaXNhYmxlZDoKICAgICAgICAg
ICAgaWYgaXNpbnN0YW5jZShpdGVtLCBzdHIpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAg
ICAgICAgICAgICAgIGRvbSA9IG5vcm1hbGl6ZV9kaXJlY3RfZG9tYWluKGl0ZW0pCiAgICAgICAg
ICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVl
CiAgICAgICAgICAgICAgICBpZiBkb20gbm90IGluIHNlZW5fZGlzYWJsZWQ6CiAgICAgICAgICAg
ICAgICAgICAgc2Vlbl9kaXNhYmxlZC5hZGQoZG9tKQogICAgICAgICAgICAgICAgICAgIGRpc2Fi
bGVkX2RvbWFpbnMuYXBwZW5kKGRvbSkKICAgICAgICBkaXNhYmxlZF9kb21haW5zLnNvcnQoKQog
ICAgcmF3X2N1c3RvbSA9IHJhdy5nZXQoImN1c3RvbV9lbnRyaWVzIiwgW10pCiAgICBjdXN0b21f
ZW50cmllczogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgaWYgaXNpbnN0YW5jZShy
YXdfY3VzdG9tLCBsaXN0KToKICAgICAgICBzZWVuX3BhaXJzOiBzZXRbdHVwbGVbc3RyLCBzdHJd
XSA9IHNldCgpCiAgICAgICAgZm9yIGVudHJ5IGluIHJhd19jdXN0b206CiAgICAgICAgICAgIGlm
IG5vdCBpc2luc3RhbmNlKGVudHJ5LCBkaWN0KToKICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAg
ICAgICAgICAgIGdyb3VwID0gZW50cnkuZ2V0KCJncm91cCIpCiAgICAgICAgICAgIGlmIG5vdCBp
c2luc3RhbmNlKGdyb3VwLCBzdHIpIG9yIGdyb3VwIG5vdCBpbiBESVJFQ1RfUlVMRV9HUk9VUF9J
RFM6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
ICAgICBkb21haW4gPSBub3JtYWxpemVfZGlyZWN0X2RvbWFpbihlbnRyeS5nZXQoImRvbWFpbiIp
KQogICAgICAgICAgICBleGNlcHQgTWFuYWdlckVycm9yOgogICAgICAgICAgICAgICAgY29udGlu
dWUKICAgICAgICAgICAgcGFpciA9IChncm91cCwgZG9tYWluKQogICAgICAgICAgICBpZiBwYWly
IGluIHNlZW5fcGFpcnM6CiAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBzZWVu
X3BhaXJzLmFkZChwYWlyKQogICAgICAgICAgICBsYWJlbCA9IGVudHJ5LmdldCgibGFiZWwiLCAi
IikKICAgICAgICAgICAgbGFiZWxfc3RyID0gbGFiZWwuc3RyaXAoKVs6TUFYX05PVEVfTEVOR1RI
XSBpZiBpc2luc3RhbmNlKGxhYmVsLCBzdHIpIGVsc2UgIiIKICAgICAgICAgICAgZW5hYmxlZF92
YWwgPSBlbnRyeS5nZXQoImVuYWJsZWQiLCBUcnVlKQogICAgICAgICAgICBjdXN0b21fZW50cmll
cy5hcHBlbmQoewogICAgICAgICAgICAgICAgImdyb3VwIjogZ3JvdXAsCiAgICAgICAgICAgICAg
ICAiZG9tYWluIjogZG9tYWluLAogICAgICAgICAgICAgICAgImxhYmVsIjogbGFiZWxfc3RyLAog
ICAgICAgICAgICAgICAgImVuYWJsZWQiOiBib29sKGVuYWJsZWRfdmFsKSwKICAgICAgICAgICAg
fSkKICAgIHJldHVybiB7CiAgICAgICAgImVuYWJsZWRfZ3JvdXBzIjogZW5hYmxlZF9ncm91cHMs
CiAgICAgICAgImRpc2FibGVkX2RvbWFpbnMiOiBkaXNhYmxlZF9kb21haW5zLAogICAgICAgICJj
dXN0b21fZW50cmllcyI6IGN1c3RvbV9lbnRyaWVzLAogICAgfQoKCmRlZiBkaXJlY3RfcnVsZXNf
YXBpX3BheWxvYWQoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBkaWN0W3N0ciwgb2JqZWN0
XToKICAgIGNmZyA9IGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25uKQogICAgcmV0dXJuIHsK
ICAgICAgICAicHJlc2V0cyI6IGNvcHkuZGVlcGNvcHkoRElSRUNUX1JVTEVfUFJFU0VUUyksCiAg
ICAgICAgImVuYWJsZWRfZ3JvdXBzIjogY2ZnWyJlbmFibGVkX2dyb3VwcyJdLAogICAgICAgICJk
aXNhYmxlZF9kb21haW5zIjogY2ZnWyJkaXNhYmxlZF9kb21haW5zIl0sCiAgICAgICAgImN1c3Rv
bV9lbnRyaWVzIjogY2ZnWyJjdXN0b21fZW50cmllcyJdLAogICAgICAgICJhbGxfZ3JvdXBzIjog
bGlzdChESVJFQ1RfUlVMRV9HUk9VUF9JRFMpLAogICAgfQoKCmRlZiBzYXZlX2RpcmVjdF9ydWxl
c19jb25maWcoCiAgICBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIGRhdGE6IGRpY3Rbc3RyLCBv
YmplY3RdCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAgICBlbmFibGVkX2dyb3VwcyA9IHZhbGlk
YXRlX2RpcmVjdF9ydWxlX2dyb3Vwc19pbnB1dChkYXRhLmdldCgiZW5hYmxlZF9ncm91cHMiLCBb
XSkpCiAgICByYXdfZGlzYWJsZWQgPSBkYXRhLmdldCgiZGlzYWJsZWRfZG9tYWlucyIsIFtdKQog
ICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2Rpc2FibGVkLCBsaXN0KToKICAgICAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoImRpc2FibGVkX2RvbWFpbnMg5b+F6aG75piv5Z+f5ZCN5pWw57uE44CCIikK
ICAgIGRpc2FibGVkX3NldDogc2V0W3N0cl0gPSBzZXQoKQogICAgZm9yIGl0ZW0gaW4gcmF3X2Rp
c2FibGVkOgogICAgICAgIGRpc2FibGVkX3NldC5hZGQobm9ybWFsaXplX2RpcmVjdF9kb21haW4o
aXRlbSkpCiAgICBkaXNhYmxlZF9kb21haW5zID0gc29ydGVkKGRpc2FibGVkX3NldCkKCiAgICBy
YXdfY3VzdG9tID0gZGF0YS5nZXQoImN1c3RvbV9lbnRyaWVzIiwgW10pCiAgICBpZiBub3QgaXNp
bnN0YW5jZShyYXdfY3VzdG9tLCBsaXN0KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoImN1
c3RvbV9lbnRyaWVzIOW/hemhu+aYr+adoeebruaVsOe7hOOAgiIpCiAgICBjdXN0b21fZW50cmll
czogbGlzdFtkaWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgc2Vlbl9wYWlyczogc2V0W3R1cGxl
W3N0ciwgc3RyXV0gPSBzZXQoKQogICAgZm9yIGVudHJ5IGluIHJhd19jdXN0b206CiAgICAgICAg
aWYgbm90IGlzaW5zdGFuY2UoZW50cnksIGRpY3QpOgogICAgICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoImN1c3RvbV9lbnRyaWVzIOS4reeahOavj+S4gOmhueW/hemhu+aYr+WvueixoeOAgiIp
CiAgICAgICAgZ3JvdXAgPSBlbnRyeS5nZXQoImdyb3VwIikKICAgICAgICBpZiBub3QgaXNpbnN0
YW5jZShncm91cCwgc3RyKSBvciBncm91cCBub3QgaW4gRElSRUNUX1JVTEVfR1JPVVBfSURTOgog
ICAgICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6DmlYjnmoTnm7Tov57op4TliJnliIbn
u4TvvJp7Z3JvdXB9IikKICAgICAgICBkb21haW4gPSBub3JtYWxpemVfZGlyZWN0X2RvbWFpbihl
bnRyeS5nZXQoImRvbWFpbiIpKQogICAgICAgIGxhYmVsID0gcGFyc2Vfbm90ZShlbnRyeS5nZXQo
ImxhYmVsIiwgIiIpKQogICAgICAgIGVuYWJsZWRfdmFsID0gZW50cnkuZ2V0KCJlbmFibGVkIiwg
VHJ1ZSkKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShlbmFibGVkX3ZhbCwgYm9vbCk6CiAgICAg
ICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigiY3VzdG9tX2VudHJpZXNbXS5lbmFibGVkIOW/hemh
u+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgcGFpciA9IChncm91cCwgZG9tYWluKQogICAgICAg
IGlmIHBhaXIgaW4gc2Vlbl9wYWlyczoKICAgICAgICAgICAgY29udGludWUKICAgICAgICBzZWVu
X3BhaXJzLmFkZChwYWlyKQogICAgICAgIGN1c3RvbV9lbnRyaWVzLmFwcGVuZCh7CiAgICAgICAg
ICAgICJncm91cCI6IGdyb3VwLAogICAgICAgICAgICAiZG9tYWluIjogZG9tYWluLAogICAgICAg
ICAgICAibGFiZWwiOiBsYWJlbCwKICAgICAgICAgICAgImVuYWJsZWQiOiBlbmFibGVkX3ZhbCwK
ICAgICAgICB9KQogICAgbm9ybWFsaXplZCA9IHsKICAgICAgICAiZW5hYmxlZF9ncm91cHMiOiBl
bmFibGVkX2dyb3VwcywKICAgICAgICAiZGlzYWJsZWRfZG9tYWlucyI6IGRpc2FibGVkX2RvbWFp
bnMsCiAgICAgICAgImN1c3RvbV9lbnRyaWVzIjogY3VzdG9tX2VudHJpZXMsCiAgICB9CiAgICBj
b25uLmV4ZWN1dGUoCiAgICAgICAgIklOU0VSVCBJTlRPIG1ldGEoa2V5LHZhbHVlKSBWQUxVRVMg
KD8sPykgIgogICAgICAgICJPTiBDT05GTElDVChrZXkpIERPIFVQREFURSBTRVQgdmFsdWU9ZXhj
bHVkZWQudmFsdWUiLAogICAgICAgICgKICAgICAgICAgICAgRElSRUNUX1JVTEVTX01FVEFfS0VZ
LAogICAgICAgICAgICBqc29uLmR1bXBzKG5vcm1hbGl6ZWQsIGVuc3VyZV9hc2NpaT1GYWxzZSwg
c2VwYXJhdG9ycz0oIiwiLCAiOiIpKSwKICAgICAgICApLAogICAgKQogICAgY29ubi5jb21taXQo
KQogICAgcmV0dXJuIGRpcmVjdF9ydWxlc19hcGlfcGF5bG9hZChjb25uKQoKCmRlZiByZW5kZXJf
dXNlcl9kaXJlY3RfcnVsZXNfeWFtbChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJvdzogc3Fs
aXRlMy5Sb3cpIC0+IHN0cjoKICAgIGNmZyA9IGxvYWRfZGlyZWN0X3J1bGVzX2NvbmZpZyhjb25u
KQogICAgZ2xvYmFsX2VuYWJsZWQgPSBzZXQoY2ZnWyJlbmFibGVkX2dyb3VwcyJdKQogICAgdXNl
cl9ncm91cHNfcmF3ID0gcm93WyJkaXJlY3RfcnVsZV9ncm91cHMiXSBpZiAiZGlyZWN0X3J1bGVf
Z3JvdXBzIiBpbiByb3cua2V5cygpIGVsc2UgREVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQ
U19KU09OCiAgICB1c2VyX2VuYWJsZWQgPSBzZXQocGFyc2VfdXNlcl9kaXJlY3RfcnVsZV9ncm91
cHModXNlcl9ncm91cHNfcmF3KSkKICAgIGFjdGl2ZV9ncm91cHMgPSBnbG9iYWxfZW5hYmxlZCAm
IHVzZXJfZW5hYmxlZAogICAgZGlzYWJsZWRfZG9tYWlucyA9IHNldChjZmdbImRpc2FibGVkX2Rv
bWFpbnMiXSkKICAgIGRvbWFpbnM6IHNldFtzdHJdID0gc2V0KCkKICAgIGZvciBnaWQgaW4gYWN0
aXZlX2dyb3VwczoKICAgICAgICBwcmVzZXQgPSBESVJFQ1RfUlVMRV9QUkVTRVRTLmdldChnaWQp
CiAgICAgICAgaWYgbm90IHByZXNldDoKICAgICAgICAgICAgY29udGludWUKICAgICAgICBmb3Ig
aXRlbSBpbiBwcmVzZXRbImRvbWFpbnMiXToKICAgICAgICAgICAgZG9tID0gaXRlbVsiZG9tYWlu
Il0KICAgICAgICAgICAgaWYgZG9tIG5vdCBpbiBkaXNhYmxlZF9kb21haW5zOgogICAgICAgICAg
ICAgICAgZG9tYWlucy5hZGQoZG9tKQogICAgZm9yIGVudHJ5IGluIGNmZ1siY3VzdG9tX2VudHJp
ZXMiXToKICAgICAgICBpZiBlbnRyeVsiZW5hYmxlZCJdIGFuZCBlbnRyeVsiZ3JvdXAiXSBpbiBh
Y3RpdmVfZ3JvdXBzOgogICAgICAgICAgICBkb21haW5zLmFkZChlbnRyeVsiZG9tYWluIl0pCiAg
ICBpZiBub3QgZG9tYWluczoKICAgICAgICByZXR1cm4gInBheWxvYWQ6IFtdXG4iCiAgICByZXR1
cm4gInBheWxvYWQ6XG4iICsgIlxuIi5qb2luKGYiICAtIERPTUFJTi1TVUZGSVgse2R9IiBmb3Ig
ZCBpbiBzb3J0ZWQoZG9tYWlucykpICsgIlxuIgoKCmRlZiBzZXJ2ZXJfbW9udGhseV9xdW90YShj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgi
U0VMRUNUIHZhbHVlIEZST00gbWV0YSBXSEVSRSBrZXk9PyIsIChTRVJWRVJfUVVPVEFfTUVUQV9L
RVksKSkuZmV0Y2hvbmUoKQogICAgdHJ5OgogICAgICAgIHZhbHVlID0gaW50KHJvd1sidmFsdWUi
XSkgaWYgcm93IGlzIG5vdCBOb25lIGVsc2UgREVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQQog
ICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgIHZhbHVlID0gREVGQVVM
VF9TRVJWRVJfTU9OVEhMWV9RVU9UQQogICAgaWYgdmFsdWUgPD0gMCBvciB2YWx1ZSA+IDIgKiog
NjMgLSAxOgogICAgICAgIHZhbHVlID0gREVGQVVMVF9TRVJWRVJfTU9OVEhMWV9RVU9UQQogICAg
Y29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRhKGtleSx2YWx1ZSkgVkFMVUVT
ICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBVUERBVEUgU0VUIHZhbHVlPWV4
Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoU0VSVkVSX1FVT1RBX01FVEFfS0VZLCBzdHIodmFsdWUp
KSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVybiB2YWx1ZQoKCmRlZiBzZXRfc2Vy
dmVyX21vbnRobHlfcXVvdGEoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCBxdW90YV9ieXRlczog
aW50KSAtPiBOb25lOgogICAgY29ubi5leGVjdXRlKAogICAgICAgICJJTlNFUlQgSU5UTyBtZXRh
KGtleSx2YWx1ZSkgVkFMVUVTICg/LD8pICIKICAgICAgICAiT04gQ09ORkxJQ1Qoa2V5KSBETyBV
UERBVEUgU0VUIHZhbHVlPWV4Y2x1ZGVkLnZhbHVlIiwKICAgICAgICAoU0VSVkVSX1FVT1RBX01F
VEFfS0VZLCBzdHIocXVvdGFfYnl0ZXMpKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKCgpkZWYg
c3Vic2NyaXB0aW9uX3VzYWdlKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3NxbGl0
ZTMuUm93XSwgc2VydmVyX3F1b3RhOiBpbnQpIC0+IGRpY3Rbc3RyLCBvYmplY3RdOgogICAgc2hh
cmVkID0gYm9vbChyb3dbImlzX2FkbWluIl0pIG9yIHJvd1sicXVvdGFfYnl0ZXMiXSA9PSAwCiAg
ICBpZiBzaGFyZWQ6CiAgICAgICAgdXBsb2FkID0gc3VtKGl0ZW1bInVwbG9hZF9ieXRlcyJdIGZv
ciBpdGVtIGluIGV2ZXJ5b25lKQogICAgICAgIGRvd25sb2FkID0gc3VtKGl0ZW1bImRvd25sb2Fk
X2J5dGVzIl0gZm9yIGl0ZW0gaW4gZXZlcnlvbmUpCiAgICAgICAgdG90YWwgPSBzZXJ2ZXJfcXVv
dGEKICAgIGVsc2U6CiAgICAgICAgdXBsb2FkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXQogICAgICAg
IGRvd25sb2FkID0gcm93WyJkb3dubG9hZF9ieXRlcyJdCiAgICAgICAgdG90YWwgPSByb3dbInF1
b3RhX2J5dGVzIl0KICAgIHVzZWQgPSB1cGxvYWQgKyBkb3dubG9hZAogICAgcmV0dXJuIHsKICAg
ICAgICAidXBsb2FkX2J5dGVzIjogdXBsb2FkLAogICAgICAgICJkb3dubG9hZF9ieXRlcyI6IGRv
d25sb2FkLAogICAgICAgICJ1c2VkX2J5dGVzIjogdXNlZCwKICAgICAgICAidG90YWxfYnl0ZXMi
OiB0b3RhbCwKICAgICAgICAicmVtYWluaW5nX2J5dGVzIjogbWF4KHRvdGFsIC0gdXNlZCwgMCks
CiAgICAgICAgInVzZXNfc2VydmVyX3F1b3RhIjogc2hhcmVkLAogICAgfQoKCmRlZiBzdWJzY3Jp
cHRpb25fdXNlcmluZm9faGVhZGVyKHJvdzogc3FsaXRlMy5Sb3csIGV2ZXJ5b25lOiBsaXN0W3Nx
bGl0ZTMuUm93XSwgc2VydmVyX3F1b3RhOiBpbnQpIC0+IHN0cjoKICAgIHVzYWdlID0gc3Vic2Ny
aXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSkKICAgIGhlYWRlciA9ICgK
ICAgICAgICBmInVwbG9hZD17dXNhZ2VbJ3VwbG9hZF9ieXRlcyddfTsgZG93bmxvYWQ9e3VzYWdl
Wydkb3dubG9hZF9ieXRlcyddfTsgIgogICAgICAgIGYidG90YWw9e3VzYWdlWyd0b3RhbF9ieXRl
cyddfSIKICAgICkKICAgIGV4cGlyZV90cyA9IGV4cGlyZXNfYXRfdW5peF90cyhyb3dbImV4cGly
ZXNfYXQiXSkgaWYgbm90IHJvd1siaXNfYWRtaW4iXSBlbHNlIE5vbmUKICAgIGlmIGV4cGlyZV90
cyBpcyBub3QgTm9uZToKICAgICAgICBoZWFkZXIgKz0gZiI7IGV4cGlyZT17ZXhwaXJlX3RzfSIK
ICAgIHJldHVybiBoZWFkZXIKCgpkZWYgdXNhZ2Vfc3RhdHVzKHJvdzogc3FsaXRlMy5Sb3csICos
IGNvbXBhY3Q6IGJvb2wgPSBGYWxzZSkgLT4gc3RyOgogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5
dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVzIl0KICAgIGlmIG5vdCByb3dbImVuYWJsZWQiXToK
ICAgICAgICByZXR1cm4gZiJ7cm93Wyd1c2VybmFtZSddfSDlt7LlgZznlKgg5bey55Soe2ZtdF9n
Yih1c2VkKX0iCiAgICBxdW90YSA9IHJvd1sicXVvdGFfYnl0ZXMiXQogICAgaWYgcXVvdGEgPT0g
MDoKICAgICAgICByZXR1cm4gZiJ7cm93Wyd1c2VybmFtZSddfSDlt7LnlKh7Zm10X2diKHVzZWQp
fSDlj6/nlKjkuI3pmZDph48iCiAgICByZW1haW5pbmcgPSBtYXgocXVvdGEgLSB1c2VkLCAwKQog
ICAgcHJlZml4ID0gIuKaoO+4j+i2heminSAiIGlmIHVzZWQgPj0gcXVvdGEgZWxzZSAiIgogICAg
aWYgY29tcGFjdDoKICAgICAgICByZXR1cm4gZiJ7cHJlZml4fXtyb3dbJ3VzZXJuYW1lJ119IOW3
sueUqHtmbXRfZ2IodXNlZCl9IOWPr+eUqHtmbXRfZ2IocmVtYWluaW5nKX0g6ZmQ6aKde2ZtdF9n
YihxdW90YSl9IgogICAgcmV0dXJuIGYie3ByZWZpeH17cm93Wyd1c2VybmFtZSddfSDlt7LnlKh7
Zm10X2diKHVzZWQpfSDliankvZl7Zm10X2diKHJlbWFpbmluZyl9IOmZkOminXtmbXRfZ2IocXVv
dGEpfSIKCgpkZWYgYWN0aXZlX3VzZXJzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gbGlz
dFtzcWxpdGUzLlJvd106CiAgICByZXR1cm4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVz
ZXJzIFdIRVJFIGVuYWJsZWQ9MSBPUkRFUiBCWSBpZCIpLmZldGNoYWxsKCkKCgpkZWYgYWxsX3Vz
ZXJzKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbikgLT4gbGlzdFtzcWxpdGUzLlJvd106CiAgICBy
ZXR1cm4gY29ubi5leGVjdXRlKCJTRUxFQ1QgKiBGUk9NIHVzZXJzIE9SREVSIEJZIGlkIikuZmV0
Y2hhbGwoKQoKCmRlZiBmaW5kX2Jhc2VfaHkyX2NvbmZpZygpIC0+IHR1cGxlW1BhdGgsIGRpY3Rd
OgogICAgcHJlZmVycmVkID0gQ09ORl9ESVIgLyAiMTJfaHlzdGVyaWEyX2luYm91bmRzLmpzb24i
CiAgICBjYW5kaWRhdGVzID0gW3ByZWZlcnJlZF0gaWYgcHJlZmVycmVkLmV4aXN0cygpIGVsc2Ug
W10KICAgIGNhbmRpZGF0ZXMuZXh0ZW5kKAogICAgICAgIHAgZm9yIHAgaW4gc29ydGVkKENPTkZf
RElSLmdsb2IoIipoeXN0ZXJpYTJfaW5ib3VuZHMuanNvbiIpKQogICAgICAgIGlmIHAgIT0gcHJl
ZmVycmVkIGFuZCBub3QgcC5uYW1lLnN0YXJ0c3dpdGgoIjMwX3NidXNlcl8iKQogICAgKQogICAg
Zm9yIHBhdGggaW4gY2FuZGlkYXRlczoKICAgICAgICB0cnk6CiAgICAgICAgICAgIGRhdGEgPSBq
c29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29kaW5nPSJ1dGYtOCIpKQogICAgICAgICAgICBp
bmJvdW5kID0gZGF0YS5nZXQoImluYm91bmRzIiwgW10pWzBdCiAgICAgICAgICAgIGlmIGluYm91
bmQuZ2V0KCJ0eXBlIikgPT0gImh5c3RlcmlhMiI6CiAgICAgICAgICAgICAgICByZXR1cm4gcGF0
aCwgaW5ib3VuZAogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwganNvbi5KU09ORGVjb2RlRXJyb3Is
IEluZGV4RXJyb3IsIFR5cGVFcnJvcik6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICByYWlzZSBN
YW5hZ2VyRXJyb3IoIuacquaJvuWIsOWfuuehgCBIeXN0ZXJpYTIg5YWl56uZ6YWN572u77yM6K+3
5YWI55So5Li76ISa5pys5a6J6KOFIEh5c3RlcmlhMuOAgiIpCgoKZGVmIGZpbmRfYmFzZV90dWlj
X2NvbmZpZygpIC0+IHR1cGxlW1BhdGgsIGRpY3RdIHwgTm9uZToKICAgIHByZWZlcnJlZCA9IENP
TkZfRElSIC8gIjEzX3R1aWNfaW5ib3VuZHMuanNvbiIKICAgIGNhbmRpZGF0ZXMgPSBbcHJlZmVy
cmVkXSBpZiBwcmVmZXJyZWQuZXhpc3RzKCkgZWxzZSBbXQogICAgY2FuZGlkYXRlcy5leHRlbmQo
CiAgICAgICAgcCBmb3IgcCBpbiBzb3J0ZWQoQ09ORl9ESVIuZ2xvYigiKnR1aWNfaW5ib3VuZHMu
anNvbiIpKQogICAgICAgIGlmIHAgIT0gcHJlZmVycmVkIGFuZCBub3QgcC5uYW1lLnN0YXJ0c3dp
dGgoIjMxX3NidXNlcl8iKQogICAgKQogICAgZm9yIHBhdGggaW4gY2FuZGlkYXRlczoKICAgICAg
ICB0cnk6CiAgICAgICAgICAgIGRhdGEgPSBqc29uLmxvYWRzKHBhdGgucmVhZF90ZXh0KGVuY29k
aW5nPSJ1dGYtOCIpKQogICAgICAgICAgICBpbmJvdW5kID0gZGF0YS5nZXQoImluYm91bmRzIiwg
W10pWzBdCiAgICAgICAgICAgIGlmIGluYm91bmQuZ2V0KCJ0eXBlIikgPT0gInR1aWMiOgogICAg
ICAgICAgICAgICAgcmV0dXJuIHBhdGgsIGluYm91bmQKICAgICAgICBleGNlcHQgKE9TRXJyb3Is
IGpzb24uSlNPTkRlY29kZUVycm9yLCBJbmRleEVycm9yLCBUeXBlRXJyb3IpOgogICAgICAgICAg
ICBjb250aW51ZQogICAgcmV0dXJuIE5vbmUKCgpkZWYgYmFzZV9wcm94eV9saW5lcygpIC0+IGxp
c3Rbc3RyXToKICAgIHBhdGggPSBTVUJTQ1JJQkVfRElSIC8gInByb3hpZXMiCiAgICBpZiBub3Qg
cGF0aC5leGlzdHMoKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIuacquaJvuWIsCBzdWJz
Y3JpYmUvcHJveGllc++8jOivt+WFiOWQr+eUqOiuoumYheW5tueUn+aIkOiKgueCueS/oeaBr+OA
giIpCiAgICByZXN1bHQgPSBbCiAgICAgICAgbGluZSBmb3IgbGluZSBpbiBwYXRoLnJlYWRfdGV4
dChlbmNvZGluZz0idXRmLTgiKS5zcGxpdGxpbmVzKCkKICAgICAgICBpZiAoInR5cGU6IGh5c3Rl
cmlhMiIgaW4gbGluZSBvciAidHlwZTogdHVpYyIgaW4gbGluZSkKICAgICAgICBhbmQgbGluZS5s
c3RyaXAoKS5zdGFydHN3aXRoKCItIikKICAgIF0KICAgIGlmIG5vdCBhbnkoInR5cGU6IGh5c3Rl
cmlhMiIgaW4gbGluZSBmb3IgbGluZSBpbiByZXN1bHQpOgogICAgICAgIHJhaXNlIE1hbmFnZXJF
cnJvcigi5Z+656GA6K6i6ZiF5Lit5rKh5pyJIEh5c3RlcmlhMiDoioLngrnjgIIiKQogICAgaWYg
ZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmUgYW5kIG5vdCBhbnkoInR5cGU6IHR1
aWMiIGluIGxpbmUgZm9yIGxpbmUgaW4gcmVzdWx0KToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJy
b3IoIuW3suWuieijhSBUVUlD77yM5L2G5Z+656GA6K6i6ZiF5Lit5rKh5pyJIFRVSUMg6IqC54K5
44CCIikKCiAgICAjIENsYXNoIOS8mum7mOiupOmAieS4rSBzZWxlY3Qg57uE6YeM55qE56ys5LiA
5Liq6IqC54K544CC5peg6K665a6J6KOF5pe2572R5Y2h5Zyw5Z2A55qECiAgICAjIOWOn+Wni+mh
uuW6j+WmguS9le+8jOmDveaKiuWPjOWNj+iurueahCBJUHY2IOiKgueCueaUvuWcqCBJUHY0IOiK
gueCueWJjemdou+8m+WQjOS4gAogICAgIyDlnLDlnYDml4/lhoXku43kv53mjIEgSHlzdGVyaWEy
L1RVSUMg5ZKM5ZCE5Zyw5Z2A5Y6f5pyJ55qE56iz5a6a6aG65bqP44CCCiAgICBkZWYgaXNfaXB2
Nl9wcm94eShsaW5lOiBzdHIpIC0+IGJvb2w6CiAgICAgICAgbWF0Y2ggPSByZS5zZWFyY2gociIo
PzpefCxccyopc2VydmVyOlxzKihcIlteXCJdKlwifCdbXiddKid8W14sfVxzXSspIiwgbGluZSkK
ICAgICAgICBpZiBtYXRjaCBpcyBOb25lOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAg
ICBzZXJ2ZXIgPSBtYXRjaC5ncm91cCgxKS5zdHJpcCgiXCInW10iKQogICAgICAgIHJldHVybiAi
OiIgaW4gc2VydmVyCgogICAgcmV0dXJuICgKICAgICAgICBbbGluZSBmb3IgbGluZSBpbiByZXN1
bHQgaWYgaXNfaXB2Nl9wcm94eShsaW5lKV0KICAgICAgICArIFtsaW5lIGZvciBsaW5lIGluIHJl
c3VsdCBpZiBub3QgaXNfaXB2Nl9wcm94eShsaW5lKV0KICAgICkKCgpkZWYgYmFzZV9oeTJfcHJv
eHlfbGluZXMoKSAtPiBsaXN0W3N0cl06CiAgICByZXR1cm4gW2xpbmUgZm9yIGxpbmUgaW4gYmFz
ZV9wcm94eV9saW5lcygpIGlmICJ0eXBlOiBoeXN0ZXJpYTIiIGluIGxpbmVdCgoKZGVmIHN1YnNj
cmlwdGlvbl9iYXNlX3VybF9zdGF0ZV9wYXRoKCkgLT4gUGF0aDoKICAgICIiIlJldHVybiB0aGUg
cm9vdC1vbmx5IHN0YXRlIGZpbGUgd3JpdHRlbiBieSB0aGUgaW5zdGFsbGVyLgoKICAgIFN0cmlj
dCBtdWx0aS11c2VyIGluc3RhbGxhdGlvbnMgaW50ZW50aW9uYWxseSBoYXZlIG5vIHB1YmxpYyBz
dWJzY3JpcHRpb24KICAgIFVSTCwgc28gdGhlIG1hbmFnZXIgbXVzdCBub3QgdHJ5IHRvIHJlY29u
c3RydWN0IGl0cyBvd24gYWRkcmVzcyBmcm9tIGFuCiAgICBleHRlcm5hbGx5IHJlYWNoYWJsZSBz
dWJzY3JpcHRpb24gcGF0aC4KICAgICIiIgogICAgcmV0dXJuIFVTRVJTX0RJUiAvICJzdWJzY3Jp
cHRpb24tYmFzZS11cmwiCgoKZGVmIHN1YnNjcmlwdGlvbl9iYXNlX3VybCgpIC0+IHN0cjoKICAg
IHN0YXRlX3BhdGggPSBzdWJzY3JpcHRpb25fYmFzZV91cmxfc3RhdGVfcGF0aCgpCiAgICBpZiBz
dGF0ZV9wYXRoLmV4aXN0cygpOgogICAgICAgIHZhbHVlID0gc3RhdGVfcGF0aC5yZWFkX3RleHQo
ZW5jb2Rpbmc9InV0Zi04IiwgZXJyb3JzPSJzdHJpY3QiKS5zdHJpcCgpLnJzdHJpcCgiLyIpCiAg
ICAgICAgaWYgcmUuZnVsbG1hdGNoKHIiaHR0cHM/Oi8vKD86XFtbXl0vXHNdK1xdfFtBLVphLXow
LTkuLV0rKSg/OjpbMC05XXsxLDV9KT8iLCB2YWx1ZSk6CiAgICAgICAgICAgIHJldHVybiB2YWx1
ZQogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIuiuoumYheacjeWKoeWZqOWcsOWdgOeKtuaA
geaWh+S7tuaXoOaViO+8mntzdGF0ZV9wYXRofSIpCgogICAgIyBDb21wYXRpYmlsaXR5IHdpdGgg
aW5zdGFsbGF0aW9ucyBjcmVhdGVkIGJlZm9yZSBzdHJpY3QgbXVsdGktdXNlciBtb2RlLgogICAg
c291cmNlcyA9IFtXT1JLX0RJUiAvICJsaXN0IiwgU1VCU0NSSUJFX0RJUiAvICJjbGFzaC1jYW1w
dXMtZnJlZSIsIFNVQlNDUklCRV9ESVIgLyAiY2xhc2giXQogICAgcGF0dGVybnMgPSBbCiAgICAg
ICAgcmUuY29tcGlsZShyIihodHRwcz86Ly8oPzpcW1teXV0rXF18W14vXHNdKz8pKD86OlxkKyk/
KS9bXi9cc10rL2NsYXNoLWNhbXB1cy1mcmVlIiksCiAgICAgICAgcmUuY29tcGlsZShyInVybDpc
cyooaHR0cHM/Oi8vKD86XFtbXl1dK1xdfFteL1xzXSs/KSg/OjpcZCspPykvW14vXHNdKy9wcm94
aWVzIiksCiAgICBdCiAgICBmb3IgcGF0aCBpbiBzb3VyY2VzOgogICAgICAgIGlmIG5vdCBwYXRo
LmV4aXN0cygpOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHRleHQgPSBBTlNJX1JFLnN1
YigiIiwgcGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04IiwgZXJyb3JzPSJpZ25vcmUiKSkK
ICAgICAgICBmb3IgcGF0dGVybiBpbiBwYXR0ZXJuczoKICAgICAgICAgICAgbWF0Y2ggPSBwYXR0
ZXJuLnNlYXJjaCh0ZXh0KQogICAgICAgICAgICBpZiBtYXRjaDoKICAgICAgICAgICAgICAgIHJl
dHVybiBtYXRjaC5ncm91cCgxKS5yc3RyaXAoIi8iKQogICAgcmFpc2UgTWFuYWdlckVycm9yKCLm
l6Dms5Xku47njrDmnInorqLpmIXmlofku7bnoa7lrprorqLpmIXmnI3liqHlmajlnLDlnYDjgILo
r7flhYjov5DooYzkuLvohJrmnKzmn6XnnIvoioLngrnkv6Hmga/jgIIiKQoKCmRlZiBhdG9taWNf
d3JpdGUocGF0aDogUGF0aCwgY29udGVudDogc3RyLCBtb2RlOiBpbnQgPSAwbzYwMCkgLT4gTm9u
ZToKICAgIHBhdGgucGFyZW50Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAg
IHRlbXAgPSBwYXRoLndpdGhfbmFtZShmIi57cGF0aC5uYW1lfS57b3MuZ2V0cGlkKCl9LnRtcCIp
CiAgICB0ZW1wLndyaXRlX3RleHQoY29udGVudCwgZW5jb2Rpbmc9InV0Zi04IikKICAgIG9zLmNo
bW9kKHRlbXAsIG1vZGUpCiAgICBvcy5yZXBsYWNlKHRlbXAsIHBhdGgpCgoKZGVmIHlhbWxfcXVv
dGUodmFsdWU6IHN0cikgLT4gc3RyOgogICAgcmV0dXJuIGpzb24uZHVtcHModmFsdWUsIGVuc3Vy
ZV9hc2NpaT1GYWxzZSkKCgpkZWYgdHVpY191dWlkKHJvdzogc3FsaXRlMy5Sb3cpIC0+IHN0cjoK
ICAgICIiIkRlcml2ZSBhIHN0YWJsZSBub24tc2VjcmV0IFRVSUMgVVVJRCBmcm9tIHRoZSByb3Rh
dGFibGUgdXNlciBwYXNzd29yZC4iIiIKICAgIHJldHVybiBzdHIodXVpZC51dWlkNSh1dWlkLk5B
TUVTUEFDRV9VUkwsIGYic2ItdXNlci10dWljOntyb3dbJ3Bhc3N3b3JkJ119IikpCgoKZGVmIGN1
c3RvbWl6ZV9wcm94eV9saW5lKGxpbmU6IHN0ciwgcm93OiBzcWxpdGUzLlJvdywgbmFtZTogc3Ry
KSAtPiBzdHI6CiAgICB1cGRhdGVkID0gcmUuc3ViKHInbmFtZTpccyoiW14iXSoiJywgZiJuYW1l
OiB7eWFtbF9xdW90ZShuYW1lKX0iLCBsaW5lLCBjb3VudD0xKQogICAgaWYgInR5cGU6IHR1aWMi
IGluIGxpbmU6CiAgICAgICAgaWYgbm90IHJvd1sidHVpY19wb3J0Il06CiAgICAgICAgICAgIHJh
aXNlIE1hbmFnZXJFcnJvcihmIueUqOaItyB7cm93Wyd1c2VybmFtZSddfSDlsJrmnKrliIbphY0g
VFVJQyDnq6/lj6PjgIIiKQogICAgICAgIHVwZGF0ZWQgPSByZS5zdWIociJwb3J0OlxzKlswLTld
KyIsIGYicG9ydDoge3Jvd1sndHVpY19wb3J0J119IiwgdXBkYXRlZCwgY291bnQ9MSkKICAgICAg
ICB1cGRhdGVkID0gcmUuc3ViKHIidXVpZDpccypbXix9XSsiLCBmInV1aWQ6IHt5YW1sX3F1b3Rl
KHR1aWNfdXVpZChyb3cpKX0iLCB1cGRhdGVkLCBjb3VudD0xKQogICAgZWxzZToKICAgICAgICB1
cGRhdGVkID0gcmUuc3ViKHIicG9ydDpccypbMC05XSsiLCBmInBvcnQ6IHtyb3dbJ3BvcnQnXX0i
LCB1cGRhdGVkLCBjb3VudD0xKQogICAgdXBkYXRlZCA9IHJlLnN1YihyInBhc3N3b3JkOlxzKlte
LH1dKyIsIGYicGFzc3dvcmQ6IHt5YW1sX3F1b3RlKHJvd1sncGFzc3dvcmQnXSl9IiwgdXBkYXRl
ZCwgY291bnQ9MSkKICAgIHVwZGF0ZWQgPSByZS5zdWIociIsP1xzKnBvcnRzOlxzKlteLF0rLFxz
KmhvcC1pbnRlcnZhbDpccypbXixdKyIsICIiLCB1cGRhdGVkLCBjb3VudD0xKQogICAgdXBkYXRl
ZCA9IHJlLnN1YihyIixccypyZWFsbS1vcHRzOlxzKlx7LipcfSg/PVx9KSIsICIiLCB1cGRhdGVk
LCBjb3VudD0xKQogICAgcmV0dXJuIHVwZGF0ZWQKCgpkZWYgdXNlcl9wcm94eV9saW5lcyhyb3c6
IHNxbGl0ZTMuUm93LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10pIC0+IGxpc3Rbc3RyXToK
ICAgIGJhc2VfbGluZXMgPSBiYXNlX3Byb3h5X2xpbmVzKCkKICAgIHJlc3VsdCA9IFtdCiAgICBm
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
ICAgIHVzYWdlID0gc3Vic2NyaXB0aW9uX3VzYWdlKHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90
YSkKICAgIGlmIHVzYWdlWyJ1c2VzX3NlcnZlcl9xdW90YSJdOgogICAgICAgIHJldHVybiAoCiAg
ICAgICAgICAgIGYi8J+TiiDmnIjmtYHph4/mgLvorqEg5bey55Soe2ZtdF90cmFmZmljKHVzYWdl
Wyd1c2VkX2J5dGVzJ10pfSAiCiAgICAgICAgICAgIGYi5Y+v55Soe2ZtdF90cmFmZmljKHVzYWdl
WydyZW1haW5pbmdfYnl0ZXMnXSl9IOS4iumZkHtmbXRfdHJhZmZpYyh1c2FnZVsndG90YWxfYnl0
ZXMnXSl9IgogICAgICAgICkKICAgIHJldHVybiB1c2FnZV9wcm94eV9uYW1lKHJvdywgc2VydmVy
X3F1b3RhLCBtYXgoc2VydmVyX3F1b3RhIC0gdXNhZ2VbInVzZWRfYnl0ZXMiXSwgMCkpCgoKZGVm
IGFkZF91c2FnZV9wcm94eV9ncm91cCgKICAgIGNvbmZpZzogc3RyLCByb3c6IHNxbGl0ZTMuUm93
LCBldmVyeW9uZTogbGlzdFtzcWxpdGUzLlJvd10sIHNlcnZlcl9xdW90YTogaW50CikgLT4gc3Ry
OgogICAgIiIiSW5zZXJ0IG9uZSBmaXhlZCB1c2FnZSBncm91cCBiYWNrZWQgb25seSBieSBsb2Nh
bCBkaXJlY3QgZGlzcGxheSBpdGVtcy4iIiIKICAgIHVzYWdlID0gc3Vic2NyaXB0aW9uX3VzYWdl
KHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSkKICAgIGlmIHVzYWdlWyJ1c2VzX3NlcnZlcl9x
dW90YSJdOgogICAgICAgIG5hbWVzID0gW3N1YnNjcmlwdGlvbl9zdW1tYXJ5X3Byb3h5X25hbWUo
cm93LCBldmVyeW9uZSwgc2VydmVyX3F1b3RhKV0KICAgICAgICBuYW1lcy5leHRlbmQoCiAgICAg
ICAgICAgIHVzYWdlX3Byb3h5X25hbWUoaXRlbSwgc2VydmVyX3F1b3RhLCB1c2FnZVsicmVtYWlu
aW5nX2J5dGVzIl0pCiAgICAgICAgICAgIGZvciBpdGVtIGluIGV2ZXJ5b25lCiAgICAgICAgKQog
ICAgZWxzZToKICAgICAgICBuYW1lcyA9IFtzdWJzY3JpcHRpb25fc3VtbWFyeV9wcm94eV9uYW1l
KHJvdywgZXZlcnlvbmUsIHNlcnZlcl9xdW90YSldCiAgICBkaXNwbGF5X3Byb3hpZXMgPSAiIi5q
b2luKAogICAgICAgIGYiICAtIG5hbWU6IHt5YW1sX3F1b3RlKG5hbWUpfVxuIgogICAgICAgICIg
ICAgdHlwZTogZGlyZWN0XG4iCiAgICAgICAgIiAgICB1ZHA6IHRydWVcbiIKICAgICAgICBmb3Ig
bmFtZSBpbiBuYW1lcwogICAgKQogICAgZ3JvdXAgPSAoCiAgICAgICAgZiIgIC0gbmFtZToge3lh
bWxfcXVvdGUoJ/Cfk4og5pW05L2T5rWB6YeP5qOA5rWLJyl9XG4iCiAgICAgICAgIiAgICB0eXBl
OiBzZWxlY3RcbiIKICAgICAgICAiICAgIHByb3hpZXM6XG4iCiAgICAgICAgKyAiIi5qb2luKGYi
ICAgICAgLSB7eWFtbF9xdW90ZShuYW1lKX1cbiIgZm9yIG5hbWUgaW4gbmFtZXMpCiAgICApCiAg
ICB1cGRhdGVkLCBwcm94aWVzX2NvdW50ID0gcmUuc3VibigKICAgICAgICByIig/bSlecHJveGll
czpbIFx0XSokIiwgZiJwcm94aWVzOlxue2Rpc3BsYXlfcHJveGllc30iLCBjb25maWcsIGNvdW50
PTEKICAgICkKICAgIGlmIHByb3hpZXNfY291bnQgIT0gMToKICAgICAgICByYWlzZSBNYW5hZ2Vy
RXJyb3IoIuiuoumYheaooeadv+e8uuWwkSBwcm94aWVz77yM5peg5rOV5Yqg5YWl5rWB6YeP5L+h
5oGv5bGV56S66aG544CCIikKICAgIHVwZGF0ZWQsIGdyb3Vwc19jb3VudCA9IHJlLnN1Ym4oCiAg
ICAgICAgciIoP20pXnByb3h5LWdyb3VwczpbIFx0XSokIiwgZiJwcm94eS1ncm91cHM6XG57Z3Jv
dXB9IiwgdXBkYXRlZCwgY291bnQ9MQogICAgKQogICAgaWYgZ3JvdXBzX2NvdW50ICE9IDE6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLorqLpmIXmqKHmnb/nvLrlsJEgcHJveHktZ3JvdXBz
77yM5peg5rOV5Yqg5YWl5rWB6YeP5L+h5oGv5Luj55CG57uE44CCIikKICAgIHJldHVybiB1cGRh
dGVkCgoKZGVmIGFwcGx5X2NhbXB1c19tb2RlKGNvbmZpZzogc3RyKSAtPiBzdHI6CiAgICAiIiJJ
ZGVtcG90ZW50bHkgaW5qZWN0IFFRL1dlQ2hhdCBzcGxpdCBncm91cCBhbmQgdG9wIHByb2Nlc3Mg
cnVsZXMgZm9yIGNhbXB1cyBtb2RlLiIiIgogICAgaWYgbm90IHJlLnNlYXJjaChyIig/bSleXHMq
LVxzKm5hbWU6XHMqWydcIl0/8J+SrCBRUS/lvq7kv6HliIbmtYFbJ1wiXT9ccyokIiwgY29uZmln
KToKICAgICAgICBxcV9ncm91cCA9ICgKICAgICAgICAgICAgIiAgLSBuYW1lOiDwn5KsIFFRL+W+
ruS/oeWIhua1gVxuIgogICAgICAgICAgICAiICAgIHR5cGU6IHNlbGVjdFxuIgogICAgICAgICAg
ICAiICAgIHByb3hpZXM6IFsn8J+GkyDlhY3mtYHoioLngrknLCBESVJFQ1RdXG4iCiAgICAgICAg
KQogICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgIHIiKD9tKV5wcm94eS1n
cm91cHM6WyBcdF0qJCIsCiAgICAgICAgICAgIGYicHJveHktZ3JvdXBzOlxue3FxX2dyb3VwLnJz
dHJpcCgpfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgY291bnQ9MSwKICAgICAg
ICApCiAgICBwcmVwZW5kX3J1bGVzOiBsaXN0W3N0cl0gPSBbXQogICAgaWYgIlBST0NFU1MtTkFN
RSxRUS5leGUs8J+SrCBRUS/lvq7kv6HliIbmtYEiIG5vdCBpbiBjb25maWc6CiAgICAgICAgcHJl
cGVuZF9ydWxlcy5hcHBlbmQoIiAgLSBQUk9DRVNTLU5BTUUsUVEuZXhlLPCfkqwgUVEv5b6u5L+h
5YiG5rWBIikKICAgIGlmICJQUk9DRVNTLU5BTUUsV2VpeGluLmV4ZSzwn5KsIFFRL+W+ruS/oeWI
hua1gSIgbm90IGluIGNvbmZpZzoKICAgICAgICBwcmVwZW5kX3J1bGVzLmFwcGVuZCgiICAtIFBS
T0NFU1MtTkFNRSxXZWl4aW4uZXhlLPCfkqwgUVEv5b6u5L+h5YiG5rWBIikKICAgIGlmIHByZXBl
bmRfcnVsZXM6CiAgICAgICAgYmxvY2sgPSAiXG4iLmpvaW4ocHJlcGVuZF9ydWxlcykKICAgICAg
ICBjb25maWcsIF8gPSByZS5zdWJuKAogICAgICAgICAgICByIig/bSlecnVsZXM6WyBcdF0qJCIs
CiAgICAgICAgICAgIGYicnVsZXM6XG57YmxvY2t9IiwKICAgICAgICAgICAgY29uZmlnLAogICAg
ICAgICAgICBjb3VudD0xLAogICAgICAgICkKICAgIHJldHVybiBjb25maWcKCgpkZWYgYXBwbHlf
bm9ybWFsX21vZGUoY29uZmlnOiBzdHIpIC0+IHN0cjoKICAgICIiIlJlbmRlciBkeW5hbWljIG5v
cm1hbCBzcGxpdC1yb3V0aW5nIGNvbmZpZyBmcm9tIHRoZSBiYXNlIHRlbXBsYXRlLiIiIgogICAg
IyBBbGxvdyBhdXRvLXNlbGVjdCBncm91cCB0byB0ZXN0IGJvdGggSVB2NCBhbmQgSVB2NiBub2Rl
cy4KICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICByIig/bSkoXlxzKi1ccypuYW1lOlxzKlsn
XCJdP+KZu++4jyDoh6rliqjpgInmi6lbJ1wiXT8oPzpcbig/IVxzKi1ccypuYW1lOikuKikqP1xu
XHMqdXNlOlxzKilcWyfku4VJUHY26IqC54K5J1xdIiwKICAgICAgICByIlwxWyfmiYDmnInoioLn
grknXSIsCiAgICAgICAgY29uZmlnLAogICAgICAgIGNvdW50PTEsCiAgICApCiAgICBub3JtYWxf
cnVsZXM6IGxpc3Rbc3RyXSA9IFtdCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzezJ9ZGlyZWN0
LXdoaXRlbGlzdDpccyokIiwgY29uZmlnKToKICAgICAgICBub3JtYWxfcnVsZXMuYXBwZW5kKCIg
IC0gUlVMRS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1QiKQogICAgaWYgcmUuc2VhcmNoKHIi
KD9tKV5cc3syfXJlamVjdDpccyokIiwgY29uZmlnKToKICAgICAgICByZWplY3RfdGFyZ2V0ID0g
KAogICAgICAgICAgICAi8J+bkSDlhajnkIPmi6bmiKoiCiAgICAgICAgICAgIGlmIHJlLnNlYXJj
aChyIig/bSleXHMqLVxzKm5hbWU6XHMqWydcIl0/8J+bkSDlhajnkIPmi6bmiKpbJ1wiXT9ccyok
IiwgY29uZmlnKQogICAgICAgICAgICBlbHNlICJSRUpFQ1QiCiAgICAgICAgKQogICAgICAgIG5v
cm1hbF9ydWxlcy5hcHBlbmQoZiIgIC0gUlVMRS1TRVQscmVqZWN0LHtyZWplY3RfdGFyZ2V0fSIp
CiAgICBub3JtYWxfcnVsZXMuZXh0ZW5kKFsKICAgICAgICAiICAtIElQLUNJRFIsMTcyLjE2LjAu
MC8xMixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDEwMC42NC4wLjAv
MTAsRElSRUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwxOTIuMTY4LjAuMC8x
NixESVJFQ1Qsbm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDEwLjAuMC4wLzgsRElS
RUNULG5vLXJlc29sdmUiLAogICAgICAgICIgIC0gSVAtQ0lEUiwxMjcuMC4wLjAvOCxESVJFQ1Qs
bm8tcmVzb2x2ZSIsCiAgICAgICAgIiAgLSBJUC1DSURSLDE2OS4yNTQuMC4wLzE2LERJUkVDVCxu
by1yZXNvbHZlIiwKICAgICAgICAiICAtIElQLUNJRFIsMjI0LjAuMC4wLzQsRElSRUNULG5vLXJl
c29sdmUiLAogICAgICAgICIgIC0gR0VPU0lURSxjbixESVJFQ1QiLAogICAgICAgICIgIC0gR0VP
SVAsQ04sRElSRUNUIiwKICAgIF0pCiAgICBpZiByZS5zZWFyY2gociIoP20pXlxzKi1ccypuYW1l
OlxzKlsnXCJdP/CfhpMg5YWN5rWB6IqC54K5WydcIl0/XHMqJCIsIGNvbmZpZyk6CiAgICAgICAg
bWF0Y2hfdGFyZ2V0ID0gIvCfhpMg5YWN5rWB6IqC54K5IgogICAgZWxzZToKICAgICAgICBleGlz
dGluZ19tYXRjaCA9IHJlLnNlYXJjaChyIig/bSleXHMqLVxzKk1BVENILChbXlxzI10rKSIsIGNv
bmZpZykKICAgICAgICBtYXRjaF90YXJnZXQgPSBleGlzdGluZ19tYXRjaC5ncm91cCgxKSBpZiBl
eGlzdGluZ19tYXRjaCBlbHNlICLwn4aTIOWFjea1geiKgueCuSIKICAgIG5vcm1hbF9ydWxlcy5h
cHBlbmQoZiIgIC0gTUFUQ0gse21hdGNoX3RhcmdldH0iKQogICAgcnVsZXNfYmxvY2sgPSAicnVs
ZXM6XG4iICsgIlxuIi5qb2luKG5vcm1hbF9ydWxlcykgKyAiXG4iCiAgICBjb25maWcsIF8gPSBy
ZS5zdWJuKHIiKD9tcylecnVsZXM6WyBcdF0qKD86XG4uKik/JCIsIHJ1bGVzX2Jsb2NrLCBjb25m
aWcsIGNvdW50PTEpCiAgICByZXR1cm4gY29uZmlnCgoKZGVmIGluamVjdF9jdXN0b21fZGlyZWN0
KGNvbmZpZzogc3RyLCBkaXJlY3RfcnVsZXNfdXJsOiBzdHIpIC0+IHN0cjoKICAgICIiIklkZW1w
b3RlbnRseSBpbmplY3Qgc2VsZi1ob3N0ZWQgY3VzdG9tLWRpcmVjdCBydWxlLXByb3ZpZGVyIGFu
ZCB0b3AgcnVsZS4iIiIKICAgIGlmIHJlLnNlYXJjaChyIig/bSleXHN7Mn1jdXN0b20tZGlyZWN0
OlxzKiQiLCBjb25maWcpOgogICAgICAgIGNvbmZpZyA9IHJlLnN1YigKICAgICAgICAgICAgciIo
P20pKF5cc3syfWN1c3RvbS1kaXJlY3Q6XHMqKD86XG4oPyFcc3swLDJ9XFMpLiopKj9cblxzezR9
dXJsOlxzKikuKiQiLAogICAgICAgICAgICBsYW1iZGEgbWF0Y2g6IGYie21hdGNoLmdyb3VwKDEp
fXt5YW1sX3F1b3RlKGRpcmVjdF9ydWxlc191cmwpfSIsCiAgICAgICAgICAgIGNvbmZpZywKICAg
ICAgICAgICAgY291bnQ9MSwKICAgICAgICApCiAgICBlbHNlOgogICAgICAgIHByb3ZpZGVyX2Js
b2NrID0gKAogICAgICAgICAgICAiICBjdXN0b20tZGlyZWN0OlxuIgogICAgICAgICAgICAiICAg
IHR5cGU6IGh0dHBcbiIKICAgICAgICAgICAgIiAgICBiZWhhdmlvcjogY2xhc3NpY2FsXG4iCiAg
ICAgICAgICAgICIgICAgZm9ybWF0OiB5YW1sXG4iCiAgICAgICAgICAgIGYiICAgIHVybDoge3lh
bWxfcXVvdGUoZGlyZWN0X3J1bGVzX3VybCl9XG4iCiAgICAgICAgICAgICIgICAgcGF0aDogLi9y
dWxlc2V0L2N1c3RvbS1kaXJlY3QueWFtbFxuIgogICAgICAgICAgICAiICAgIGludGVydmFsOiAz
MDAiCiAgICAgICAgKQogICAgICAgIGlmIHJlLnNlYXJjaChyIig/bSlecnVsZS1wcm92aWRlcnM6
WyBcdF0qJCIsIGNvbmZpZyk6CiAgICAgICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAg
ICAgICAgICAgICByIig/bSlecHJveGllczpbIFx0XSokIiwKICAgICAgICAgICAgICAgIGYie3By
b3ZpZGVyX2Jsb2NrfVxucHJveGllczoiLAogICAgICAgICAgICAgICAgY29uZmlnLAogICAgICAg
ICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQogICAgICAgIGVsc2U6CiAgICAgICAgICAg
IGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICByIig/bSlecHJveGllczpbIFx0
XSokIiwKICAgICAgICAgICAgICAgIGYicnVsZS1wcm92aWRlcnM6XG57cHJvdmlkZXJfYmxvY2t9
XG5cbnByb3hpZXM6IiwKICAgICAgICAgICAgICAgIGNvbmZpZywKICAgICAgICAgICAgICAgIGNv
dW50PTEsCiAgICAgICAgICAgICkKCiAgICBpZiAiUlVMRS1TRVQsY3VzdG9tLWRpcmVjdCxESVJF
Q1QiIG5vdCBpbiBjb25maWc6CiAgICAgICAgaWYgcmUuc2VhcmNoKHIiKD9tKV5ccyotXHMqUlVM
RS1TRVQsZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1RccyokIiwgY29uZmlnKToKICAgICAgICAgICAg
Y29uZmlnID0gcmUuc3ViKAogICAgICAgICAgICAgICAgciIoP20pXihccyotXHMqUlVMRS1TRVQs
ZGlyZWN0LXdoaXRlbGlzdCxESVJFQ1RbIFx0XSopJCIsCiAgICAgICAgICAgICAgICByIlwxXG4g
IC0gUlVMRS1TRVQsY3VzdG9tLWRpcmVjdCxESVJFQ1QiLAogICAgICAgICAgICAgICAgY29uZmln
LAogICAgICAgICAgICAgICAgY291bnQ9MSwKICAgICAgICAgICAgKQogICAgICAgIGVsc2U6CiAg
ICAgICAgICAgIGNvbmZpZywgXyA9IHJlLnN1Ym4oCiAgICAgICAgICAgICAgICByIig/bSlecnVs
ZXM6WyBcdF0qJCIsCiAgICAgICAgICAgICAgICAicnVsZXM6XG4gIC0gUlVMRS1TRVQsY3VzdG9t
LWRpcmVjdCxESVJFQ1QiLAogICAgICAgICAgICAgICAgY29uZmlnLAogICAgICAgICAgICAgICAg
Y291bnQ9MSwKICAgICAgICAgICAgKQogICAgcmV0dXJuIGNvbmZpZwoKCmRlZiByZW5kZXJfc3Vi
c2NyaXB0aW9ucyhjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IE5vbmU6CiAgICB0ZW1wbGF0
ZV9wYXRoID0gU1VCU0NSSUJFX0RJUiAvICJjbGFzaC1jYW1wdXMtZnJlZSIKICAgIGlmIG5vdCB0
ZW1wbGF0ZV9wYXRoLmV4aXN0cygpOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcigi5pyq5om+
5YiwIGNsYXNoLWNhbXB1cy1mcmVlIOaooeadv++8jOivt+WFiOWQr+eUqOiuoumYheOAgiIpCiAg
ICBlbnN1cmVfdHVpY19wb3J0cyhjb25uKQogICAgdGVtcGxhdGUgPSB0ZW1wbGF0ZV9wYXRoLnJl
YWRfdGV4dChlbmNvZGluZz0idXRmLTgiKQogICAgYmFzZV91cmwgPSBzdWJzY3JpcHRpb25fYmFz
ZV91cmwoKQogICAgZXZlcnlvbmUgPSBhbGxfdXNlcnMoY29ubikKICAgIG1vbnRobHlfcXVvdGEg
PSBzZXJ2ZXJfbW9udGhseV9xdW90YShjb25uKQogICAgVVNFUlNfRElSLm1rZGlyKHBhcmVudHM9
VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG9zLmNobW9kKFVTRVJTX0RJUiwgMG83MDApCiAgICB2
YWxpZF90b2tlbnMgPSB7cm93WyJ0b2tlbiJdIGZvciByb3cgaW4gZXZlcnlvbmV9CgogICAgZm9y
IGVudHJ5IGluIFVTRVJTX0RJUi5pdGVyZGlyKCk6CiAgICAgICAgaWYgZW50cnkuaXNfZGlyKCkg
YW5kIFRPS0VOX1JFLmZ1bGxtYXRjaChlbnRyeS5uYW1lKSBhbmQgZW50cnkubmFtZSBub3QgaW4g
dmFsaWRfdG9rZW5zOgogICAgICAgICAgICBzaHV0aWwucm10cmVlKGVudHJ5KQoKICAgIGZvciBy
b3cgaW4gZXZlcnlvbmU6CiAgICAgICAgdXNlcl9kaXIgPSBVU0VSU19ESVIgLyByb3dbInRva2Vu
Il0KICAgICAgICB1c2VyX2Rpci5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAg
ICAgICAgb3MuY2htb2QodXNlcl9kaXIsIDBvNzAwKQogICAgICAgIHByb3ZpZGVyX3VybCA9IGYi
e2Jhc2VfdXJsfS91c2VyL3tyb3dbJ3Rva2VuJ119L3Byb3hpZXMiCiAgICAgICAgZGlyZWN0X3J1
bGVzX3VybCA9IGYie2Jhc2VfdXJsfS91c2VyL3tyb3dbJ3Rva2VuJ119L2RpcmVjdC1ydWxlcyIK
ICAgICAgICBjb25maWcgPSByZS5zdWIoCiAgICAgICAgICAgIHIiKD9tKV4oXHMqdXJsOlxzKilc
UysvcHJveGllc1xzKiQiLAogICAgICAgICAgICBsYW1iZGEgbWF0Y2g6IGYie21hdGNoLmdyb3Vw
KDEpfXtwcm92aWRlcl91cmx9IiwKICAgICAgICAgICAgdGVtcGxhdGUsCiAgICAgICAgKQogICAg
ICAgIGNvbmZpZyA9IHJlLnN1YihyIig/bSleKFxzKmludGVydmFsOilccyozNjAwXHMqJCIsIHIi
XDEgMzAwIiwgY29uZmlnKQogICAgICAgIHN1Yl9tb2RlID0gcm93WyJzdWJfbW9kZSJdIGlmICJz
dWJfbW9kZSIgaW4gcm93LmtleXMoKSBlbHNlICJjYW1wdXMiCiAgICAgICAgaWYgc3ViX21vZGUg
PT0gIm5vcm1hbCI6CiAgICAgICAgICAgIGNvbmZpZyA9IGFwcGx5X25vcm1hbF9tb2RlKGNvbmZp
ZykKICAgICAgICBlbHNlOgogICAgICAgICAgICBjb25maWcgPSBhcHBseV9jYW1wdXNfbW9kZShj
b25maWcpCiAgICAgICAgY29uZmlnID0gaW5qZWN0X2N1c3RvbV9kaXJlY3QoY29uZmlnLCBkaXJl
Y3RfcnVsZXNfdXJsKQogICAgICAgIGNvbmZpZyA9IGFkZF91c2FnZV9wcm94eV9ncm91cChjb25m
aWcsIHJvdywgZXZlcnlvbmUsIG1vbnRobHlfcXVvdGEpCiAgICAgICAgcHJveGllcyA9ICJwcm94
aWVzOlxuIiArICJcbiIuam9pbih1c2VyX3Byb3h5X2xpbmVzKHJvdywgZXZlcnlvbmUpKSArICJc
biIKICAgICAgICBhdG9taWNfd3JpdGUodXNlcl9kaXIgLyAiY2xhc2gtY2FtcHVzLWZyZWUiLCBj
b25maWcpCiAgICAgICAgYXRvbWljX3dyaXRlKHVzZXJfZGlyIC8gInByb3hpZXMiLCBwcm94aWVz
KQoKCmRlZiByZW5kZXJfaW5ib3VuZHMoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uKSAtPiBOb25l
OgogICAgXywgYmFzZSA9IGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIHR1aWNfYmFzZV9yZXN1
bHQgPSBmaW5kX2Jhc2VfdHVpY19jb25maWcoKQogICAgdHVpY19iYXNlID0gdHVpY19iYXNlX3Jl
c3VsdFsxXSBpZiB0dWljX2Jhc2VfcmVzdWx0IGlzIG5vdCBOb25lIGVsc2UgTm9uZQogICAgZXhw
ZWN0ZWQ6IHNldFtQYXRoXSA9IHNldCgpCiAgICBmb3Igcm93IGluIGFjdGl2ZV91c2Vycyhjb25u
KToKICAgICAgICBpbmJvdW5kID0gY29weS5kZWVwY29weShiYXNlKQogICAgICAgIGluYm91bmRb
InRhZyJdID0gZiJzYi11c2VyLXtyb3dbJ2lkJ119LXtyb3dbJ3VzZXJuYW1lJ119IgogICAgICAg
ICMgVGhlIGJhc2UgaW5ib3VuZCBpcyBrZXB0IG9uIGxvb3BiYWNrIGFzIGFuIGludGVybmFsIHRl
bXBsYXRlIGluCiAgICAgICAgIyBzdHJpY3QgbW9kZS4gIE1hbmFnZWQgdXNlcnMgbXVzdCBleHBs
aWNpdGx5IGxpc3RlbiBvbiB0aGUgcHVibGljCiAgICAgICAgIyBkdWFsLXN0YWNrIGFkZHJlc3M7
IG9taXR0aW5nIGBsaXN0ZW5gIG1ha2VzIHNpbmctYm94IHVzZSBsb29wYmFjay4KICAgICAgICBp
bmJvdW5kWyJsaXN0ZW4iXSA9ICI6OiIKICAgICAgICBpbmJvdW5kWyJsaXN0ZW5fcG9ydCJdID0g
cm93WyJwb3J0Il0KICAgICAgICBpbmJvdW5kWyJ1c2VycyJdID0gW3sibmFtZSI6IHJvd1sidXNl
cm5hbWUiXSwgInBhc3N3b3JkIjogcm93WyJwYXNzd29yZCJdfV0KICAgICAgICBpbmJvdW5kLnBv
cCgicmVhbG0iLCBOb25lKQogICAgICAgIHRhcmdldCA9IENPTkZfRElSIC8gZiIzMF9zYnVzZXJf
e3Jvd1snaWQnXX1faHlzdGVyaWEyX2luYm91bmRzLmpzb24iCiAgICAgICAgZXhwZWN0ZWQuYWRk
KHRhcmdldCkKICAgICAgICBhdG9taWNfd3JpdGUodGFyZ2V0LCBqc29uLmR1bXBzKHsiaW5ib3Vu
ZHMiOiBbaW5ib3VuZF19LCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSArICJcbiIpCiAg
ICAgICAgaWYgdHVpY19iYXNlIGlzIG5vdCBOb25lOgogICAgICAgICAgICB0dWljX2luYm91bmQg
PSBjb3B5LmRlZXBjb3B5KHR1aWNfYmFzZSkKICAgICAgICAgICAgdHVpY19pbmJvdW5kWyJ0YWci
XSA9IGYic2ItdXNlci10dWljLXtyb3dbJ2lkJ119LXtyb3dbJ3VzZXJuYW1lJ119IgogICAgICAg
ICAgICB0dWljX2luYm91bmRbImxpc3RlbiJdID0gIjo6IgogICAgICAgICAgICB0dWljX2luYm91
bmRbImxpc3Rlbl9wb3J0Il0gPSByb3dbInR1aWNfcG9ydCJdCiAgICAgICAgICAgIHR1aWNfaW5i
b3VuZFsidXNlcnMiXSA9IFt7CiAgICAgICAgICAgICAgICAibmFtZSI6IHJvd1sidXNlcm5hbWUi
XSwKICAgICAgICAgICAgICAgICJ1dWlkIjogdHVpY191dWlkKHJvdyksCiAgICAgICAgICAgICAg
ICAicGFzc3dvcmQiOiByb3dbInBhc3N3b3JkIl0sCiAgICAgICAgICAgIH1dCiAgICAgICAgICAg
IHR1aWNfdGFyZ2V0ID0gQ09ORl9ESVIgLyBmIjMxX3NidXNlcl97cm93WydpZCddfV90dWljX2lu
Ym91bmRzLmpzb24iCiAgICAgICAgICAgIGV4cGVjdGVkLmFkZCh0dWljX3RhcmdldCkKICAgICAg
ICAgICAgYXRvbWljX3dyaXRlKAogICAgICAgICAgICAgICAgdHVpY190YXJnZXQsCiAgICAgICAg
ICAgICAgICBqc29uLmR1bXBzKHsiaW5ib3VuZHMiOiBbdHVpY19pbmJvdW5kXX0sIGVuc3VyZV9h
c2NpaT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIiwKICAgICAgICAgICAgKQogICAgZm9yIHBhdHRl
cm4gaW4gTUFOQUdFRF9DT05GX0dMT0JTOgogICAgICAgIGZvciBwYXRoIGluIENPTkZfRElSLmds
b2IocGF0dGVybik6CiAgICAgICAgICAgIGlmIHBhdGggbm90IGluIGV4cGVjdGVkOgogICAgICAg
ICAgICAgICAgcGF0aC51bmxpbmsobWlzc2luZ19vaz1UcnVlKQoKCmRlZiBsb2NrX2Jhc2VfaW5i
b3VuZChwcm90b2NvbDogc3RyKSAtPiBOb25lOgogICAgIiIiTWFrZSBhbiBvcmlnaW5hbCBwcm90
b2NvbCBpbmJvdW5kIGFuIGludGVybmFsLW9ubHkgdGVtcGxhdGUuCgogICAgVGhpcyBpbnZhbGlk
YXRlcyBjYWNoZWQgbGVnYWN5IHB1YmxpYyBub2RlczogdXNlci1zcGVjaWZpYyBpbmJvdW5kcyBh
cmUKICAgIHRoZSBvbmx5IG1hbmFnZWQgcHJvdG9jb2wgZW5kcG9pbnRzIHJlYWNoYWJsZSBmcm9t
IHRoZSBJbnRlcm5ldC4KICAgICIiIgogICAgaWYgcHJvdG9jb2wgPT0gImh5c3RlcmlhMiI6CiAg
ICAgICAgcGF0aCwgaW5ib3VuZCA9IGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIGVsc2U6CiAg
ICAgICAgcmVzdWx0ID0gZmluZF9iYXNlX3R1aWNfY29uZmlnKCkKICAgICAgICBpZiByZXN1bHQg
aXMgTm9uZToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgcGF0aCwgaW5ib3VuZCA9IHJlc3Vs
dAogICAgaWYgaW5ib3VuZC5nZXQoImxpc3RlbiIpID09ICIxMjcuMC4wLjEiOgogICAgICAgIHJl
dHVybgogICAgZGF0YSA9IGpzb24ubG9hZHMocGF0aC5yZWFkX3RleHQoZW5jb2Rpbmc9InV0Zi04
IikpCiAgICBmb3IgY2FuZGlkYXRlIGluIGRhdGEuZ2V0KCJpbmJvdW5kcyIsIFtdKToKICAgICAg
ICBpZiBjYW5kaWRhdGUuZ2V0KCJ0eXBlIikgPT0gcHJvdG9jb2wgYW5kIGNhbmRpZGF0ZS5nZXQo
InRhZyIpID09IGluYm91bmQuZ2V0KCJ0YWciKToKICAgICAgICAgICAgY2FuZGlkYXRlWyJsaXN0
ZW4iXSA9ICIxMjcuMC4wLjEiCiAgICAgICAgICAgIGF0b21pY193cml0ZShwYXRoLCBqc29uLmR1
bXBzKGRhdGEsIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpICsgIlxuIikKICAgICAgICAg
ICAgcmV0dXJuCiAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLml6Dms5XplIHlrprln7rnoYAge3By
b3RvY29sfSDlhaXnq5nvvJp7cGF0aH0iKQoKCmRlZiBsb2NrX2Jhc2VfaHkyX2luYm91bmQoKSAt
PiBOb25lOgogICAgbG9ja19iYXNlX2luYm91bmQoImh5c3RlcmlhMiIpCgoKZGVmIGxvY2tfYmFz
ZV90dWljX2luYm91bmQoKSAtPiBOb25lOgogICAgbG9ja19iYXNlX2luYm91bmQoInR1aWMiKQoK
CmRlZiBpc19wb3J0X2F2YWlsYWJsZShwb3J0OiBpbnQpIC0+IGJvb2w6CiAgICB3aXRoIHNvY2tl
dC5zb2NrZXQoc29ja2V0LkFGX0lORVQ2LCBzb2NrZXQuU09DS19ER1JBTSkgYXMgc29jazoKICAg
ICAgICB0cnk6CiAgICAgICAgICAgIHNvY2suc2V0c29ja29wdChzb2NrZXQuSVBQUk9UT19JUFY2
LCBzb2NrZXQuSVBWNl9WNk9OTFksIDApCiAgICAgICAgICAgIHNvY2suYmluZCgoIjo6IiwgcG9y
dCkpCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAg
ICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBhbGxvY2F0ZV9wb3J0KGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbikgLT4gaW50OgogICAgdXNlZCA9IHsKICAgICAgICB2YWx1ZQogICAgICAgIGZvciBy
b3cgaW4gY29ubi5leGVjdXRlKCJTRUxFQ1QgcG9ydCx0dWljX3BvcnQgRlJPTSB1c2VycyIpCiAg
ICAgICAgZm9yIHZhbHVlIGluIHJvdwogICAgICAgIGlmIHZhbHVlCiAgICB9CiAgICBmb3IgcG9y
dCBpbiByYW5nZShQT1JUX01JTiwgUE9SVF9NQVggKyAxKToKICAgICAgICBpZiBwb3J0IG5vdCBp
biB1c2VkIGFuZCBpc19wb3J0X2F2YWlsYWJsZShwb3J0KToKICAgICAgICAgICAgcmV0dXJuIHBv
cnQKICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIntQT1JUX01JTn0te1BPUlRfTUFYfSDojIPlm7Tl
hoXmsqHmnInlj6/nlKggVURQIOerr+WPo+OAgiIpCgoKZGVmIGFsbG9jYXRlX3R1aWNfcG9ydChj
b25uOiBzcWxpdGUzLkNvbm5lY3Rpb24pIC0+IGludDoKICAgIHVzZWQgPSB7CiAgICAgICAgdmFs
dWUKICAgICAgICBmb3Igcm93IGluIGNvbm4uZXhlY3V0ZSgiU0VMRUNUIHBvcnQsdHVpY19wb3J0
IEZST00gdXNlcnMiKQogICAgICAgIGZvciB2YWx1ZSBpbiByb3cKICAgICAgICBpZiB2YWx1ZQog
ICAgfQogICAgZm9yIHBvcnQgaW4gcmFuZ2UoVFVJQ19QT1JUX01JTiwgVFVJQ19QT1JUX01BWCAr
IDEpOgogICAgICAgIGlmIHBvcnQgbm90IGluIHVzZWQgYW5kIGlzX3BvcnRfYXZhaWxhYmxlKHBv
cnQpOgogICAgICAgICAgICByZXR1cm4gcG9ydAogICAgcmFpc2UgTWFuYWdlckVycm9yKGYie1RV
SUNfUE9SVF9NSU59LXtUVUlDX1BPUlRfTUFYfSDojIPlm7TlhoXmsqHmnInlj6/nlKggVFVJQyBV
RFAg56uv5Y+j44CCIikKCgpkZWYgZW5zdXJlX3R1aWNfcG9ydHMoY29ubjogc3FsaXRlMy5Db25u
ZWN0aW9uKSAtPiBib29sOgogICAgIiIiQWxsb2NhdGUgVFVJQyBwb3J0cyBsYXppbHkgc28gZXhp
c3RpbmcgSHlzdGVyaWEyLW9ubHkgZGF0YWJhc2VzIG1pZ3JhdGUgc2FmZWx5LiIiIgogICAgaWYg
ZmluZF9iYXNlX3R1aWNfY29uZmlnKCkgaXMgTm9uZToKICAgICAgICByZXR1cm4gRmFsc2UKICAg
IGNoYW5nZWQgPSBGYWxzZQogICAgZm9yIHJvdyBpbiBjb25uLmV4ZWN1dGUoIlNFTEVDVCAqIEZS
T00gdXNlcnMgV0hFUkUgdHVpY19wb3J0PTAgT1JERVIgQlkgaWQiKS5mZXRjaGFsbCgpOgogICAg
ICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgdHVpY19wb3J0
PT8sdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAoYWxsb2NhdGVfdHVpY19w
b3J0KGNvbm4pLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgKQogICAgICAgIGNoYW5n
ZWQgPSBUcnVlCiAgICBpZiBjaGFuZ2VkOgogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIHJldHVy
biBUcnVlCgoKZGVmIHVzZXJfcG9ydHMocm93OiBzcWxpdGUzLlJvdywgKiwgaW5jbHVkZV9zdGFs
ZV90dWljOiBib29sID0gRmFsc2UpIC0+IGxpc3RbaW50XToKICAgIHBvcnRzID0gW3Jvd1sicG9y
dCJdXQogICAgaWYgcm93WyJ0dWljX3BvcnQiXSBhbmQgKGluY2x1ZGVfc3RhbGVfdHVpYyBvciBm
aW5kX2Jhc2VfdHVpY19jb25maWcoKSBpcyBub3QgTm9uZSk6CiAgICAgICAgcG9ydHMuYXBwZW5k
KHJvd1sidHVpY19wb3J0Il0pCiAgICByZXR1cm4gcG9ydHMKCgpkZWYgZmlyZXdhbGxfYmFja2Vu
ZCgpIC0+IHN0cjoKICAgIGlmIGNvbW1hbmRfZXhpc3RzKCJ1ZnciKToKICAgICAgICByZXN1bHQg
PSBydW4oWyJ1ZnciLCAic3RhdHVzIl0sIGNoZWNrPUZhbHNlLCBjYXB0dXJlPVRydWUpCiAgICAg
ICAgaWYgcmUuc2VhcmNoKHIiXlN0YXR1czpccythY3RpdmUiLCByZXN1bHQuc3Rkb3V0LCByZS5N
VUxUSUxJTkUgfCByZS5JR05PUkVDQVNFKToKICAgICAgICAgICAgcmV0dXJuICJ1ZnciCiAgICBp
ZiBjb21tYW5kX2V4aXN0cygiZmlyZXdhbGwtY21kIik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsi
ZmlyZXdhbGwtY21kIiwgIi0tc3RhdGUiXSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAg
ICAgICBpZiByZXN1bHQucmV0dXJuY29kZSA9PSAwOgogICAgICAgICAgICByZXR1cm4gImZpcmV3
YWxsZCIKICAgIHJldHVybiAiaXB0YWJsZXMiCgoKZGVmIGZpcmV3YWxsX29wZW4ocG9ydDogaW50
KSAtPiBOb25lOgogICAgaWYgRFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGJhY2tlbmQgPSBm
aXJld2FsbF9iYWNrZW5kKCkKICAgIGlmIGJhY2tlbmQgPT0gInVmdyI6CiAgICAgICAgcnVuKFsi
dWZ3IiwgImFsbG93IiwgZiJ7cG9ydH0vdWRwIiwgImNvbW1lbnQiLCBmIlNpbmctYm94IG11bHRp
LXVzZXIge3BvcnR9Il0sIGNoZWNrPUZhbHNlKQogICAgZWxpZiBiYWNrZW5kID09ICJmaXJld2Fs
bGQiOgogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXpvbmU9cHVibGljIiwgZiItLWFk
ZC1wb3J0PXtwb3J0fS91ZHAiLCAiLS1wZXJtYW5lbnQiXSwgY2hlY2s9RmFsc2UpCiAgICAgICAg
cnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tcmVsb2FkIl0sIGNoZWNrPUZhbHNlKQogICAgZWxzZToK
ICAgICAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlwNnRhYmxlcyIpOgogICAgICAgICAg
ICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAgICAgICAgICAgICBjb250aW51ZQog
ICAgICAgICAgICBjb21tZW50ID0gZiJTaW5nLWJveCBtdWx0aS11c2VyIHtwb3J0fSIKICAgICAg
ICAgICAgcnVsZSA9IFsiSU5QVVQiLCAiLXAiLCAidWRwIiwgIi0tZHBvcnQiLCBzdHIocG9ydCks
ICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGNvbW1lbnQsICItaiIsICJBQ0NFUFQiXQog
ICAgICAgICAgICBpZiBydW4oW3Rvb2wsICItQyIsICpydWxlXSwgY2hlY2s9RmFsc2UpLnJldHVy
bmNvZGUgIT0gMDoKICAgICAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1BIiwgKnJ1bGVdLCBjaGVj
az1GYWxzZSkKCgpkZWYgZmlyZXdhbGxfY2xvc2UocG9ydDogaW50KSAtPiBOb25lOgogICAgaWYg
RFJZX1JVTjoKICAgICAgICByZXR1cm4KICAgIGJhY2tlbmQgPSBmaXJld2FsbF9iYWNrZW5kKCkK
ICAgIGlmIGJhY2tlbmQgPT0gInVmdyI6CiAgICAgICAgcnVuKFsidWZ3IiwgIi0tZm9yY2UiLCAi
ZGVsZXRlIiwgImFsbG93IiwgZiJ7cG9ydH0vdWRwIl0sIGNoZWNrPUZhbHNlKQogICAgZWxpZiBi
YWNrZW5kID09ICJmaXJld2FsbGQiOgogICAgICAgIHJ1bihbImZpcmV3YWxsLWNtZCIsICItLXpv
bmU9cHVibGljIiwgZiItLXJlbW92ZS1wb3J0PXtwb3J0fS91ZHAiLCAiLS1wZXJtYW5lbnQiXSwg
Y2hlY2s9RmFsc2UpCiAgICAgICAgcnVuKFsiZmlyZXdhbGwtY21kIiwgIi0tcmVsb2FkIl0sIGNo
ZWNrPUZhbHNlKQogICAgZWxzZToKICAgICAgICBmb3IgdG9vbCBpbiAoImlwdGFibGVzIiwgImlw
NnRhYmxlcyIpOgogICAgICAgICAgICBpZiBub3QgY29tbWFuZF9leGlzdHModG9vbCk6CiAgICAg
ICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBjb21tZW50ID0gZiJTaW5nLWJveCBtdWx0
aS11c2VyIHtwb3J0fSIKICAgICAgICAgICAgcnVsZSA9IFsiSU5QVVQiLCAiLXAiLCAidWRwIiwg
Ii0tZHBvcnQiLCBzdHIocG9ydCksICItbSIsICJjb21tZW50IiwgIi0tY29tbWVudCIsIGNvbW1l
bnQsICItaiIsICJBQ0NFUFQiXQogICAgICAgICAgICB3aGlsZSBydW4oW3Rvb2wsICItQyIsICpy
dWxlXSwgY2hlY2s9RmFsc2UpLnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgICAgIHJ1bihb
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
ICAgd2hpbGUgcnVuKFt0b29sLCAiLUMiLCBob29rLCAiLWoiLCBjaGFpbl0sIGNoZWNrPUZhbHNl
KS5yZXR1cm5jb2RlID09IDA6CiAgICAgICAgICAgICAgICBydW4oW3Rvb2wsICItRCIsIGhvb2ss
ICItaiIsIGNoYWluXSwgY2hlY2s9RmFsc2UpCiAgICAgICAgICAgIHJ1bihbdG9vbCwgIi1GIiwg
Y2hhaW5dLCBjaGVjaz1GYWxzZSkKICAgICAgICAgICAgcnVuKFt0b29sLCAiLVgiLCBjaGFpbl0s
IGNoZWNrPUZhbHNlKQoKCmRlZiByZWFkX2NvdW50ZXJzKCkgLT4gdHVwbGVbZGljdFtpbnQsIGRp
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
ICAgICAgICAgIHN5bmNfY291bnRlcl9ydWxlcyhjb25uKQogICAgICAgIHBvbGljeV9jaGFuZ2Vk
LCBwb2xpY3lfcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2VfdXNlcl9wb2xpY2llcyhjb25uKQogICAg
ICAgIGlmIHBvbGljeV9jaGFuZ2VkOgogICAgICAgICAgICBzdGF0ZV9jaGFuZ2VkID0gVHJ1ZQog
ICAgICAgICAgICByZW1vdmVkX3BvcnRzLmV4dGVuZChwb2xpY3lfcmVtb3ZlZF9wb3J0cykKICAg
IGlmIHN0YXRlX2NoYW5nZWQ6CiAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3Bv
cnRzPXJlbW92ZWRfcG9ydHMgb3IgTm9uZSkKICAgIGVsaWYgcmVuZGVyIGFuZCBhbGxfdXNlcnMo
Y29ubik6CiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikKCgpkZWYgdmFsaWRhdGVf
YW5kX3JlbG9hZCgpIC0+IE5vbmU6CiAgICBpZiBEUllfUlVOOgogICAgICAgIHJldHVybgogICAg
cmVzdWx0ID0gcnVuKFtzdHIoU0lOR19CT1gpLCAiY2hlY2siLCAiLUMiLCBzdHIoQ09ORl9ESVIp
XSwgY2hlY2s9RmFsc2UsIGNhcHR1cmU9VHJ1ZSkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2RlICE9
IDA6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYic2luZy1ib3gg6YWN572u5qOA5p+l5aSx
6LSl77yaXG57cmVzdWx0LnN0ZGVyci5zdHJpcCgpfSIpCiAgICBpZiBjb21tYW5kX2V4aXN0cygi
c3lzdGVtY3RsIik6CiAgICAgICAgcmVzdWx0ID0gcnVuKFsic3lzdGVtY3RsIiwgInJlbG9hZCIs
ICJzaW5nLWJveCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAh
PSAwOgogICAgICAgICAgICBydW4oWyJzeXN0ZW1jdGwiLCAicmVzdGFydCIsICJzaW5nLWJveCJd
KQogICAgZWxzZToKICAgICAgICByZXN1bHQgPSBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmctYm94
IiwgInJlbG9hZCJdLCBjaGVjaz1GYWxzZSkKICAgICAgICBpZiByZXN1bHQucmV0dXJuY29kZSAh
PSAwOgogICAgICAgICAgICBydW4oWyJyYy1zZXJ2aWNlIiwgInNpbmctYm94IiwgInJlc3RhcnQi
XSkKCgpkZWYgYXBwbHlfcnVudGltZShjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHJlbW92ZWRf
cG9ydHM6IGxpc3RbaW50XSB8IE5vbmUgPSBOb25lKSAtPiBOb25lOgogICAgZW5zdXJlX3R1aWNf
cG9ydHMoY29ubikKICAgIHJlbmRlcl9pbmJvdW5kcyhjb25uKQogICAgcmVuZGVyX3N1YnNjcmlw
dGlvbnMoY29ubikKICAgIHZhbGlkYXRlX2FuZF9yZWxvYWQoKQogICAgZm9yIHBvcnQgaW4gcmVt
b3ZlZF9wb3J0cyBvciBbXToKICAgICAgICBmaXJld2FsbF9jbG9zZShwb3J0KQogICAgZm9yIHJv
dyBpbiBhY3RpdmVfdXNlcnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhy
b3cpOgogICAgICAgICAgICBmaXJld2FsbF9vcGVuKHBvcnQpCiAgICBzeW5jX2NvdW50ZXJfcnVs
ZXMoY29ubikKCgpkZWYgZ2V0X3VzZXIoY29ubjogc3FsaXRlMy5Db25uZWN0aW9uLCB1c2VybmFt
ZTogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICog
RlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNob25lKCkKICAg
IGlmIHJvdyBpcyBOb25lOgogICAgICAgIHJhaXNlIE1hbmFnZXJFcnJvcihmIueUqOaIt+S4jeWt
mOWcqO+8mnt1c2VybmFtZX0iKQogICAgcmV0dXJuIHJvdwoKCmRlZiB1c2VyX2xpbmsocm93OiBz
cWxpdGUzLlJvdykgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlwdGlvbl9iYXNlX3VybCgp
fS91c2VyL3tyb3dbJ3Rva2VuJ119L2NsYXNoLWNhbXB1cy1mcmVlIgoKCmRlZiBhZG1pbl9wYWdl
X2xpbmsocm93OiBzcWxpdGUzLlJvdykgLT4gc3RyOgogICAgcmV0dXJuIGYie3N1YnNjcmlwdGlv
bl9iYXNlX3VybCgpfS91c2VyL3tyb3dbJ3Rva2VuJ119L3BhZ2UiCgoKZGVmIGNtZF9pbml0KGNv
bm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9u
ZToKICAgIGZpbmRfYmFzZV9oeTJfY29uZmlnKCkKICAgIGJhc2VfcHJveHlfbGluZXMoKQogICAg
c3Vic2NyaXB0aW9uX2Jhc2VfdXJsKCkKICAgIGVuc3VyZV90dWljX3BvcnRzKGNvbm4pCiAgICBs
b2NrX2Jhc2VfaHkyX2luYm91bmQoKQogICAgbG9ja19iYXNlX3R1aWNfaW5ib3VuZCgpCiAgICBp
ZiBub3QgRFJZX1JVTiBhbmQgbm90IGNvbW1hbmRfZXhpc3RzKCJpcHRhYmxlcy1zYXZlIik6CiAg
ICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLmnKrmib7liLAgaXB0YWJsZXMtc2F2Ze+8jOaXoOaz
lei/m+ihjOaMieeUqOaIt+a1gemHj+e7n+iuoeOAgiIpCiAgICBVU0VSU19ESVIubWtkaXIocGFy
ZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgb3MuY2htb2QoVVNFUlNfRElSLCAwbzcwMCkK
ICAgIGlmIGFsbF91c2Vycyhjb25uKToKICAgICAgICByZW5kZXJfaW5ib3VuZHMoY29ubikKICAg
ICAgICByZW5kZXJfc3Vic2NyaXB0aW9ucyhjb25uKQogICAgZm9yIHJvdyBpbiBhY3RpdmVfdXNl
cnMoY29ubik6CiAgICAgICAgZm9yIHBvcnQgaW4gdXNlcl9wb3J0cyhyb3cpOgogICAgICAgICAg
ICBmaXJld2FsbF9vcGVuKHBvcnQpCiAgICBzeW5jX2NvdW50ZXJfcnVsZXMoY29ubikKICAgIHZh
bGlkYXRlX2FuZF9yZWxvYWQoKQogICAgcHJpbnQoZiLlpJrnlKjmiLfmlbDmja7lupPlt7LlsLHn
u6rvvJp7REJfUEFUSH0iKQoKCmRlZiBjbWRfYWRkKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwg
YXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgaWYgbm90IFVTRVJOQU1FX1JF
LmZ1bGxtYXRjaChhcmdzLnVzZXJuYW1lKToKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoIueU
qOaIt+WQjeWPquiDveWMheWQq+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+es
pu+8jOmVv+W6piAxLTMy44CCIikKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAgIGlzX2FkbWlu
ID0gMSBpZiBjb25uLmV4ZWN1dGUoIlNFTEVDVCBDT1VOVCgqKSBGUk9NIHVzZXJzIikuZmV0Y2hv
bmUoKVswXSA9PSAwIGVsc2UgMAogICAgbm90ZSA9IHBhcnNlX25vdGUoZ2V0YXR0cihhcmdzLCAi
bm90ZSIsICIiKSkKICAgIGV4cGlyZXNfYXQgPSAiIiBpZiBpc19hZG1pbiBlbHNlIHBhcnNlX2V4
cGlyZXNfYXQoZ2V0YXR0cihhcmdzLCAiZXhwaXJlc19hdCIsICIiKSkKICAgIHN1Yl9tb2RlID0g
cGFyc2Vfc3ViX21vZGUoZ2V0YXR0cihhcmdzLCAic3ViX21vZGUiLCAiY2FtcHVzIikpCiAgICBl
bmFibGVkID0gMCBpZiAobm90IGlzX2FkbWluIGFuZCBleHBpcmVzX2F0IGFuZCB0b2RheV9jbl9z
dHIoKSA+IGV4cGlyZXNfYXQpIGVsc2UgMQogICAgZGlzYWJsZWRfcmVhc29uID0gImV4cGlyZWQi
IGlmIGVuYWJsZWQgPT0gMCBlbHNlICIiCiAgICBzdGFtcCA9IG5vd19pc28oKQogICAgdHJ5Ogog
ICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAgICAgIiIiSU5TRVJUIElOVE8gdXNlcnMKICAg
ICAgICAgICAgICAgKHVzZXJuYW1lLGlzX2FkbWluLHRva2VuLHBhc3N3b3JkLHBvcnQscXVvdGFf
Ynl0ZXMsZW5hYmxlZCxkaXNhYmxlZF9yZWFzb24sCiAgICAgICAgICAgICAgICBub3RlLGV4cGly
ZXNfYXQsc3ViX21vZGUsY3JlYXRlZF9hdCx1cGRhdGVkX2F0KQogICAgICAgICAgICAgICBWQUxV
RVMgKD8sPyw/LD8sPyw/LD8sPyw/LD8sPyw/LD8pIiIiLAogICAgICAgICAgICAoCiAgICAgICAg
ICAgICAgICBhcmdzLnVzZXJuYW1lLAogICAgICAgICAgICAgICAgaXNfYWRtaW4sCiAgICAgICAg
ICAgICAgICBzZWNyZXRzLnRva2VuX2hleCgzMiksCiAgICAgICAgICAgICAgICBzZWNyZXRzLnRv
a2VuX2hleCgzMiksCiAgICAgICAgICAgICAgICBhbGxvY2F0ZV9wb3J0KGNvbm4pLAogICAgICAg
ICAgICAgICAgcGFyc2VfcXVvdGFfZ2IoYXJncy5xdW90YV9nYiksCiAgICAgICAgICAgICAgICBl
bmFibGVkLAogICAgICAgICAgICAgICAgZGlzYWJsZWRfcmVhc29uLAogICAgICAgICAgICAgICAg
bm90ZSwKICAgICAgICAgICAgICAgIGV4cGlyZXNfYXQsCiAgICAgICAgICAgICAgICBzdWJfbW9k
ZSwKICAgICAgICAgICAgICAgIHN0YW1wLAogICAgICAgICAgICAgICAgc3RhbXAsCiAgICAgICAg
ICAgICksCiAgICAgICAgKQogICAgICAgIGNvbm4uY29tbWl0KCkKICAgIGV4Y2VwdCBzcWxpdGUz
LkludGVncml0eUVycm9yIGFzIGV4YzoKICAgICAgICByYWlzZSBNYW5hZ2VyRXJyb3IoZiLnlKjm
iLflt7LlrZjlnKjmiJbpmo/mnLrlh63mja7lj5HnlJ/lhrLnqoHvvJp7YXJncy51c2VybmFtZX0i
KSBmcm9tIGV4YwogICAgYXBwbHlfcnVudGltZShjb25uKQogICAgcm93ID0gZ2V0X3VzZXIoY29u
biwgYXJncy51c2VybmFtZSkKICAgIHByaW50KGYi55So5oi377yae3Jvd1sndXNlcm5hbWUnXX0g
KHsn566h55CG5ZGYJyBpZiByb3dbJ2lzX2FkbWluJ10gZWxzZSAn5pmu6YCa55So5oi3J30pIikK
ICAgIHByaW50KGYiSHlzdGVyaWEyIOerr+WPo++8mntyb3dbJ3BvcnQnXX0vdWRwIikKICAgIGlm
IHJvd1sidHVpY19wb3J0Il06CiAgICAgICAgcHJpbnQoZiJUVUlDIOerr+WPo++8mntyb3dbJ3R1
aWNfcG9ydCddfS91ZHAiKQogICAgICAgIHByaW50KGYiVFVJQyBVVUlE77yae3R1aWNfdXVpZChy
b3cpfSIpCiAgICBwcmludChmIuWNj+iuruWvhuegge+8mntyb3dbJ3Bhc3N3b3JkJ119IikKICAg
IHByaW50KGYi6aKd5bqm77yaeyfkuI3pmZDph48nIGlmIHJvd1sncXVvdGFfYnl0ZXMnXSA9PSAw
IGVsc2UgZm10X2diKHJvd1sncXVvdGFfYnl0ZXMnXSl9IikKICAgIHByaW50KGYi6K6i6ZiF77ya
e3VzZXJfbGluayhyb3cpfSIpCiAgICBpZiByb3dbImlzX2FkbWluIl06CiAgICAgICAgcHJpbnQo
ZiLnrqHnkIbnvZHpobXvvJp7YWRtaW5fcGFnZV9saW5rKHJvdyl9IikKCgpkZWYgcHJpbnRfdXNl
cihyb3c6IHNxbGl0ZTMuUm93LCAqLCBpbmNsdWRlX3NlY3JldDogYm9vbCA9IEZhbHNlKSAtPiBO
b25lOgogICAgdXNlZCA9IHJvd1sidXBsb2FkX2J5dGVzIl0gKyByb3dbImRvd25sb2FkX2J5dGVz
Il0KICAgIHF1b3RhID0gIuS4jemZkOmHjyIgaWYgcm93WyJxdW90YV9ieXRlcyJdID09IDAgZWxz
ZSBmbXRfZ2Iocm93WyJxdW90YV9ieXRlcyJdKQogICAgcmVtYWluaW5nID0gIuS4jemZkOmHjyIg
aWYgcm93WyJxdW90YV9ieXRlcyJdID09IDAgZWxzZSBmbXRfZ2IobWF4KHJvd1sicXVvdGFfYnl0
ZXMiXSAtIHVzZWQsIDApKQogICAgc3RhdGUgPSAi5ZCv55SoIgogICAgaWYgbm90IHJvd1siZW5h
YmxlZCJdOgogICAgICAgIHN0YXRlID0gIuWBnOeUqCIKICAgIGVsaWYgcm93WyJxdW90YV9ieXRl
cyJdIGFuZCB1c2VkID49IHJvd1sicXVvdGFfYnl0ZXMiXToKICAgICAgICBzdGF0ZSA9ICLlt7Lo
toXpop3vvIjku4Xmj5DnpLrvvIkiCiAgICBwcm90b2NvbF9wb3J0cyA9IGYiSHlzdGVyaWEyIHty
b3dbJ3BvcnQnXX0iCiAgICBpZiByb3dbInR1aWNfcG9ydCJdIGFuZCBmaW5kX2Jhc2VfdHVpY19j
b25maWcoKSBpcyBub3QgTm9uZToKICAgICAgICBwcm90b2NvbF9wb3J0cyArPSBmIiAvIFRVSUMg
e3Jvd1sndHVpY19wb3J0J119IgogICAgcHJpbnQoCiAgICAgICAgZiJ7cm93WydpZCddOj4zfSAg
e3Jvd1sndXNlcm5hbWUnXTo8MTZ9ICB7J+euoeeQhuWRmCcgaWYgcm93Wydpc19hZG1pbiddIGVs
c2UgJ+eUqOaItyc6PDR9ICAiCiAgICAgICAgZiJ7c3RhdGU6PDEyfSAg56uv5Y+jIHtwcm90b2Nv
bF9wb3J0c30gIOS4iuS8oCB7Zm10X2diKHJvd1sndXBsb2FkX2J5dGVzJ10pfSAgIgogICAgICAg
IGYi5LiL6L29IHtmbXRfZ2Iocm93Wydkb3dubG9hZF9ieXRlcyddKX0gIOW3sueUqCB7Zm10X2di
KHVzZWQpfSAg5Y+v55SoIHtyZW1haW5pbmd9ICDpmZDpop0ge3F1b3RhfSIKICAgICkKICAgIGlm
IGluY2x1ZGVfc2VjcmV0OgogICAgICAgIHByaW50KGYiICAgICDljY/orq7lr4bnoIHvvJp7cm93
WydwYXNzd29yZCddfSIpCiAgICAgICAgaWYgcm93WyJ0dWljX3BvcnQiXSBhbmQgZmluZF9iYXNl
X3R1aWNfY29uZmlnKCkgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIHByaW50KGYiICAgICBUVUlD
IFVVSUTvvJp7dHVpY191dWlkKHJvdyl9IikKICAgICAgICBwcmludChmIiAgICAg6K6i6ZiF77ya
e3VzZXJfbGluayhyb3cpfSIpCiAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAg
ICBwcmludChmIiAgICAg566h55CG572R6aG177yae2FkbWluX3BhZ2VfbGluayhyb3cpfSIpCgoK
ZGVmIGNtZF9saXN0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgX2FyZ3M6IGFyZ3BhcnNlLk5h
bWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29ubikKICAgIHJvd3MgPSBhbGxf
dXNlcnMoY29ubikKICAgIGlmIG5vdCByb3dzOgogICAgICAgIHByaW50KCLov5jmsqHmnInnlKjm
iLfjgILnrKzkuIDkuKrliJvlu7rnmoTnlKjmiLflsIbmiJDkuLrnrqHnkIblkZjjgIIiKQogICAg
ICAgIHJldHVybgogICAgZm9yIHJvdyBpbiByb3dzOgogICAgICAgIHByaW50X3VzZXIocm93KQog
ICAgdG90YWxfdXAgPSBzdW0ocm93WyJ1cGxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3MpCiAg
ICB0b3RhbF9kb3duID0gc3VtKHJvd1siZG93bmxvYWRfYnl0ZXMiXSBmb3Igcm93IGluIHJvd3Mp
CiAgICBwcmludChmIuaAu+iuoe+8mueUqOaItyB7bGVuKHJvd3Mpfe+8jOS4iuS8oCB7Zm10X2di
KHRvdGFsX3VwKX3vvIzkuIvovb0ge2ZtdF9nYih0b3RhbF9kb3duKX3vvIzlt7LnlKgge2ZtdF9n
Yih0b3RhbF91cCArIHRvdGFsX2Rvd24pfSIpCgoKZGVmIGNtZF9zaG93KGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVj
dF91c2FnZShjb25uKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1l
KSwgaW5jbHVkZV9zZWNyZXQ9VHJ1ZSkKCgpkZWYgY21kX3F1b3RhKGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91
c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVz
ZXJuYW1lKQogICAgcXVvdGFfYnl0ZXMgPSBwYXJzZV9xdW90YV9nYihhcmdzLnF1b3RhX2diKQog
ICAgY29ubi5leGVjdXRlKCJVUERBVEUgdXNlcnMgU0VUIHF1b3RhX2J5dGVzPT8sdXBkYXRlZF9h
dD0/IFdIRVJFIGlkPT8iLCAocXVvdGFfYnl0ZXMsIG5vd19pc28oKSwgcm93WyJpZCJdKSkKICAg
IGNvbm4uY29tbWl0KCkKICAgIHVwZGF0ZWQgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1l
KQogICAgaWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpOgogICAgICAgIGFwcGx5
X3J1bnRpbWUoY29ubikKICAgIGVsc2U6CiAgICAgICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRf
cG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNpZXMoY29ubikKICAgICAgICBpZiBwb2xpY3lfY2hh
bmdlZDoKICAgICAgICAgICAgYXBwbHlfcnVudGltZShjb25uLCByZW1vdmVkX3BvcnRzPXJlbW92
ZWRfcG9ydHMgb3IgTm9uZSkKICAgICAgICBlbHNlOgogICAgICAgICAgICByZW5kZXJfc3Vic2Ny
aXB0aW9ucyhjb25uKQogICAgcHJpbnRfdXNlcihnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1l
KSkKCgpkZWYgY21kX3Jlc2V0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJncGFy
c2UuTmFtZXNwYWNlKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFs
c2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgY29ubi5leGVj
dXRlKAogICAgICAgICIiIlVQREFURSB1c2VycyBTRVQgdXBsb2FkX2J5dGVzPTAsZG93bmxvYWRf
Ynl0ZXM9MCwKICAgICAgICAgICBsYXN0X3VwbG9hZF9jb3VudGVyPTAsbGFzdF9kb3dubG9hZF9j
b3VudGVyPTAsdXBkYXRlZF9hdD0/IFdIRVJFIGlkPT8iIiIsCiAgICAgICAgKG5vd19pc28oKSwg
cm93WyJpZCJdKSwKICAgICkKICAgIGNvbm4uY29tbWl0KCkKICAgIHVwZGF0ZWQgPSBnZXRfdXNl
cihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgaWYgbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVw
ZGF0ZWQpOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIGVsc2U6CiAgICAgICAgc3lu
Y19jb3VudGVyX3J1bGVzKGNvbm4pCiAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMoY29ubikK
ICAgIHByaW50KGYi5bey5riF6Zu255So5oi3IHthcmdzLnVzZXJuYW1lfSDnmoTkuIrkvKDlkozk
uIvovb3ntK/orqHmtYHph4/jgIIiKQoKCmRlZiBjbWRfdG9nZ2xlKGNvbm46IHNxbGl0ZTMuQ29u
bmVjdGlvbiwgYXJnczogYXJncGFyc2UuTmFtZXNwYWNlLCBlbmFibGVkOiBib29sKSAtPiBOb25l
OgogICAgY29sbGVjdF91c2FnZShjb25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNl
cihjb25uLCBhcmdzLnVzZXJuYW1lKQogICAgcmVhc29uID0gIiIgaWYgZW5hYmxlZCBlbHNlICJt
YW51YWwiCiAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZW5hYmxl
ZD0/LGRpc2FibGVkX3JlYXNvbj0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAo
MSBpZiBlbmFibGVkIGVsc2UgMCwgcmVhc29uLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAp
CiAgICBjb25uLmNvbW1pdCgpCiAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9
Tm9uZSBpZiBlbmFibGVkIGVsc2UgdXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVfdHVpYz1U
cnVlKSkKICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDlt7J7J+WQr+eUqCcgaWYg
ZW5hYmxlZCBlbHNlICflgZznlKgnfeOAgiIpCgoKZGVmIGNtZF9kZWxldGUoY29ubjogc3FsaXRl
My5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBu
b3QgYXJncy55ZXM6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLliKDpmaTnlKjmiLfkvJrk
vb/lhbblh63mja7lkozorqLpmIXlpLHmlYjvvJvor7fov73liqAgLS15ZXMg56Gu6K6k44CCIikK
ICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPUZhbHNlKQogICAgcm93ID0gZ2V0X3VzZXIo
Y29ubiwgYXJncy51c2VybmFtZSkKICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICBzdWNj
ZXNzb3IgPSBjb25uLmV4ZWN1dGUoIlNFTEVDVCBpZCBGUk9NIHVzZXJzIFdIRVJFIGlkPD4/IE9S
REVSIEJZIGlkIExJTUlUIDEiLCAocm93WyJpZCJdLCkpLmZldGNob25lKCkKICAgICAgICBpZiBz
dWNjZXNzb3IgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAgICAgICAg
ICAgICAgICJVUERBVEUgdXNlcnMgU0VUIGlzX2FkbWluPTEsZXhwaXJlc19hdD0nJyx1cGRhdGVk
X2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAobm93X2lzbygpLCBzdWNjZXNzb3Jb
ImlkIl0pLAogICAgICAgICAgICApCiAgICBjb25uLmV4ZWN1dGUoIkRFTEVURSBGUk9NIHVzZXJz
IFdIRVJFIGlkPT8iLCAocm93WyJpZCJdLCkpCiAgICBjb25uLmNvbW1pdCgpCiAgICBhcHBseV9y
dW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9dXNlcl9wb3J0cyhyb3csIGluY2x1ZGVfc3RhbGVf
dHVpYz1UcnVlKSkKICAgIHByaW50KGYi55So5oi3IHthcmdzLnVzZXJuYW1lfSDlt7LliKDpmaTj
gIIiKQoKCmRlZiBjbWRfcm90YXRlKGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwgYXJnczogYXJn
cGFyc2UuTmFtZXNwYWNlLCBmaWVsZDogc3RyKSAtPiBOb25lOgogICAgY29sbGVjdF91c2FnZShj
b25uLCByZW5kZXI9RmFsc2UpCiAgICByb3cgPSBnZXRfdXNlcihjb25uLCBhcmdzLnVzZXJuYW1l
KQogICAgdmFsdWUgPSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgIGNvbm4uZXhlY3V0ZShmIlVQ
REFURSB1c2VycyBTRVQge2ZpZWxkfT0/LHVwZGF0ZWRfYXQ9PyBXSEVSRSBpZD0/IiwgKHZhbHVl
LCBub3dfaXNvKCksIHJvd1siaWQiXSkpCiAgICBjb25uLmNvbW1pdCgpCiAgICBpZiBmaWVsZCA9
PSAicGFzc3dvcmQiOgogICAgICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgICAgICBwcmludChm
IueUqOaItyB7YXJncy51c2VybmFtZX0g55qEIEh5c3RlcmlhMi9UVUlDIOWvhueggeW3sui9ruaN
ou+8jOaXp+iKgueCueeri+WNs+WkseaViOOAgiIpCiAgICBlbHNlOgogICAgICAgIHJlbmRlcl9z
dWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAgcHJpbnQoZiLnlKjmiLcge2FyZ3MudXNlcm5hbWV9
IOeahOiuoumYheS7pOeJjOW3sui9ruaNou+8jOaXp+iuoumYhSBVUkwg56uL5Y2z5aSx5pWI44CC
IikKICAgIHByaW50X3VzZXIoZ2V0X3VzZXIoY29ubiwgYXJncy51c2VybmFtZSksIGluY2x1ZGVf
c2VjcmV0PVRydWUpCgoKZGVmIGNtZF9jb2xsZWN0KGNvbm46IHNxbGl0ZTMuQ29ubmVjdGlvbiwg
X2FyZ3M6IGFyZ3BhcnNlLk5hbWVzcGFjZSkgLT4gTm9uZToKICAgIGNvbGxlY3RfdXNhZ2UoY29u
bikKCgpkZWYgY21kX3JlbmRlcihjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdw
YXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1G
YWxzZSkKICAgIGFwcGx5X3J1bnRpbWUoY29ubikKICAgIHByaW50KCLnlKjmiLfphY3nva7jgIHo
rqLpmIXjgIHnq6/lj6PlkozorqHmlbDop4TliJnlt7Lph43mlrDnlJ/miJDjgIIiKQoKCmRlZiBj
bWRfY2xlYW51cChjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIF9hcmdzOiBhcmdwYXJzZS5OYW1l
c3BhY2UpIC0+IE5vbmU6CiAgICBjb2xsZWN0X3VzYWdlKGNvbm4sIHJlbmRlcj1GYWxzZSkKICAg
IGZvciByb3cgaW4gYWxsX3VzZXJzKGNvbm4pOgogICAgICAgIGZvciBwb3J0IGluIHVzZXJfcG9y
dHMocm93LCBpbmNsdWRlX3N0YWxlX3R1aWM9VHJ1ZSk6CiAgICAgICAgICAgIGZpcmV3YWxsX2Ns
b3NlKHBvcnQpCiAgICByZW1vdmVfY291bnRlcl9ydWxlcygpCgoKZGVmIG1lYXN1cmVfc3BlZWRz
KAogICAgcm93czogbGlzdFtzcWxpdGUzLlJvd10sIG5vdzogZmxvYXQgfCBOb25lID0gTm9uZQop
IC0+IHR1cGxlW2ludCB8IE5vbmUsIGRpY3RbaW50LCBpbnQgfCBOb25lXV06CiAgICAiIiJCeXRl
cyBwZXIgc2Vjb25kIG9mIHVwbG9hZCBwbHVzIGRvd25sb2FkIHNpbmNlIHRoZSBwcmV2aW91cyBz
YW1wbGUuIiIiCiAgICBnbG9iYWwgX3NwZWVkX3NhbXBsZQogICAgbW9tZW50ID0gdGltZS5tb25v
dG9uaWMoKSBpZiBub3cgaXMgTm9uZSBlbHNlIG5vdwogICAgY3VycmVudCA9IHsKICAgICAgICBp
bnQocm93WyJpZCJdKTogaW50KHJvd1sidXBsb2FkX2J5dGVzIl0pICsgaW50KHJvd1siZG93bmxv
YWRfYnl0ZXMiXSkgZm9yIHJvdyBpbiByb3dzCiAgICB9CiAgICBwZXJfdXNlcjogZGljdFtpbnQs
IGludCB8IE5vbmVdID0ge3VzZXJfaWQ6IE5vbmUgZm9yIHVzZXJfaWQgaW4gY3VycmVudH0KICAg
IHRvdGFsOiBpbnQgfCBOb25lID0gTm9uZQogICAgaWYgX3NwZWVkX3NhbXBsZSBpcyBub3QgTm9u
ZToKICAgICAgICBwcmV2aW91c19hdCwgcHJldmlvdXMgPSBfc3BlZWRfc2FtcGxlCiAgICAgICAg
ZWxhcHNlZCA9IG1vbWVudCAtIHByZXZpb3VzX2F0CiAgICAgICAgY29tbW9uID0gW3VzZXJfaWQg
Zm9yIHVzZXJfaWQgaW4gY3VycmVudCBpZiB1c2VyX2lkIGluIHByZXZpb3VzXQogICAgICAgIGlm
IGVsYXBzZWQgPj0gMC4yIGFuZCBjb21tb246CiAgICAgICAgICAgIGRlbHRhcyA9IFttYXgoMCwg
Y3VycmVudFt1c2VyX2lkXSAtIHByZXZpb3VzW3VzZXJfaWRdKSBmb3IgdXNlcl9pZCBpbiBjb21t
b25dCiAgICAgICAgICAgIHRvdGFsID0gaW50KHN1bShkZWx0YXMpIC8gZWxhcHNlZCkKICAgICAg
ICAgICAgZm9yIHVzZXJfaWQsIGRlbHRhIGluIHppcChjb21tb24sIGRlbHRhcyk6CiAgICAgICAg
ICAgICAgICBwZXJfdXNlclt1c2VyX2lkXSA9IGludChkZWx0YSAvIGVsYXBzZWQpCiAgICBfc3Bl
ZWRfc2FtcGxlID0gKG1vbWVudCwgY3VycmVudCkKICAgIHJldHVybiB0b3RhbCwgcGVyX3VzZXIK
CgpkZWYgcmVhZF9zaW5nX2JveF9zdGF0dXMoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIGlm
IERSWV9SVU46CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogImRyeS1ydW4iLCAidXB0
aW1lX3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBpZiBub3QgY29tbWFu
ZF9leGlzdHMoInN5c3RlbWN0bCIpOgogICAgICAgIHJldHVybiB7ImFjdGl2ZV9zdGF0ZSI6ICJ1
bmtub3duIiwgInVwdGltZV9zZWNvbmRzIjogTm9uZSwgImF2YWlsYWJsZSI6IEZhbHNlfQogICAg
cmVzdWx0ID0gcnVuKAogICAgICAgIFsKICAgICAgICAgICAgInN5c3RlbWN0bCIsCiAgICAgICAg
ICAgICJzaG93IiwKICAgICAgICAgICAgIi1wIiwKICAgICAgICAgICAgIkFjdGl2ZVN0YXRlIiwK
ICAgICAgICAgICAgIi1wIiwKICAgICAgICAgICAgIkFjdGl2ZUVudGVyVGltZXN0YW1wTW9ub3Rv
bmljIiwKICAgICAgICAgICAgInNpbmctYm94IiwKICAgICAgICBdLAogICAgICAgIGNoZWNrPUZh
bHNlLAogICAgICAgIGNhcHR1cmU9VHJ1ZSwKICAgICkKICAgIGlmIHJlc3VsdC5yZXR1cm5jb2Rl
ICE9IDA6CiAgICAgICAgcmV0dXJuIHsiYWN0aXZlX3N0YXRlIjogInVua25vd24iLCAidXB0aW1l
X3NlY29uZHMiOiBOb25lLCAiYXZhaWxhYmxlIjogRmFsc2V9CiAgICBwcm9wczogZGljdFtzdHIs
IHN0cl0gPSB7fQogICAgZm9yIGxpbmUgaW4gcmVzdWx0LnN0ZG91dC5zcGxpdGxpbmVzKCk6CiAg
ICAgICAgaWYgIj0iIGluIGxpbmU6CiAgICAgICAgICAgIGssIHYgPSBsaW5lLnNwbGl0KCI9Iiwg
MSkKICAgICAgICAgICAgcHJvcHNbay5zdHJpcCgpXSA9IHYuc3RyaXAoKQogICAgYWN0aXZlX3N0
YXRlID0gcHJvcHMuZ2V0KCJBY3RpdmVTdGF0ZSIsICJ1bmtub3duIikgb3IgInVua25vd24iCiAg
ICB1cHRpbWVfc2Vjb25kczogaW50IHwgTm9uZSA9IE5vbmUKICAgIHRyeToKICAgICAgICBlbnRl
cl9tb25vX3VzID0gaW50KHByb3BzLmdldCgiQWN0aXZlRW50ZXJUaW1lc3RhbXBNb25vdG9uaWMi
LCAiMCIpIG9yICIwIikKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIGVudGVyX21vbm9f
dXMgPSAwCiAgICBpZiBhY3RpdmVfc3RhdGUgPT0gImFjdGl2ZSIgYW5kIGVudGVyX21vbm9fdXMg
PiAwOgogICAgICAgIHVwdGltZV9zZWNvbmRzID0gbWF4KDAsIGludCh0aW1lLm1vbm90b25pYygp
IC0gZW50ZXJfbW9ub191cyAvIDFfMDAwXzAwMCkpCiAgICByZXR1cm4gewogICAgICAgICJhY3Rp
dmVfc3RhdGUiOiBhY3RpdmVfc3RhdGUsCiAgICAgICAgInVwdGltZV9zZWNvbmRzIjogdXB0aW1l
X3NlY29uZHMsCiAgICAgICAgImF2YWlsYWJsZSI6IFRydWUsCiAgICB9CgoKZGVmIHJlYWRfY3B1
X3BlcmNlbnQoKSAtPiBmbG9hdCB8IE5vbmU6CiAgICBnbG9iYWwgX2NwdV9zYW1wbGUKICAgIHRy
eToKICAgICAgICB3aXRoIG9wZW4oIi9wcm9jL3N0YXQiLCBlbmNvZGluZz0idXRmLTgiKSBhcyBm
aDoKICAgICAgICAgICAgZmlyc3RfbGluZSA9IGZoLnJlYWRsaW5lKCkKICAgIGV4Y2VwdCBPU0Vy
cm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBwYXJ0cyA9IGZpcnN0X2xpbmUuc3BsaXQoKQog
ICAgaWYgbGVuKHBhcnRzKSA8IDUgb3IgcGFydHNbMF0gIT0gImNwdSI6CiAgICAgICAgcmV0dXJu
IE5vbmUKICAgIHRyeToKICAgICAgICBmaWVsZHMgPSBbaW50KHgpIGZvciB4IGluIHBhcnRzWzE6
XV0KICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIHJldHVybiBOb25lCiAgICBpZGxlID0g
ZmllbGRzWzNdICsgKGZpZWxkc1s0XSBpZiBsZW4oZmllbGRzKSA+IDQgZWxzZSAwKQogICAgdG90
YWwgPSBzdW0oZmllbGRzKQogICAgaWYgX2NwdV9zYW1wbGUgaXMgTm9uZToKICAgICAgICBfY3B1
X3NhbXBsZSA9IChpZGxlLCB0b3RhbCkKICAgICAgICByZXR1cm4gTm9uZQogICAgcHJldl9pZGxl
LCBwcmV2X3RvdGFsID0gX2NwdV9zYW1wbGUKICAgIF9jcHVfc2FtcGxlID0gKGlkbGUsIHRvdGFs
KQogICAgdG90YWxfZGVsdGEgPSB0b3RhbCAtIHByZXZfdG90YWwKICAgIGlkbGVfZGVsdGEgPSBp
ZGxlIC0gcHJldl9pZGxlCiAgICBpZiB0b3RhbF9kZWx0YSA8PSAwOgogICAgICAgIHJldHVybiBO
b25lCiAgICBwY3QgPSBtYXgoMC4wLCBtaW4oMTAwLjAsICgxLjAgLSBpZGxlX2RlbHRhIC8gdG90
YWxfZGVsdGEpICogMTAwLjApKQogICAgcmV0dXJuIHJvdW5kKHBjdCwgMSkKCgpkZWYgcmVhZF9t
ZW1vcnlfaW5mbygpIC0+IGRpY3Rbc3RyLCBvYmplY3RdIHwgTm9uZToKICAgIHRyeToKICAgICAg
ICB0ZXh0ID0gUGF0aCgiL3Byb2MvbWVtaW5mbyIpLnJlYWRfdGV4dChlbmNvZGluZz0idXRmLTgi
KQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHZhbHVlczogZGlj
dFtzdHIsIGludF0gPSB7fQogICAgZm9yIGxpbmUgaW4gdGV4dC5zcGxpdGxpbmVzKCk6CiAgICAg
ICAgaWYgIjoiIG5vdCBpbiBsaW5lOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGtleSwg
cmVzdCA9IGxpbmUuc3BsaXQoIjoiLCAxKQogICAgICAgIHRva2VucyA9IHJlc3Quc3BsaXQoKQog
ICAgICAgIGlmIG5vdCB0b2tlbnM6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICB2YWx1ZXNba2V5LnN0cmlwKCldID0gaW50KHRva2Vuc1swXSkgKiAxMDI0CiAg
ICAgICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICB0b3RhbCA9
IHZhbHVlcy5nZXQoIk1lbVRvdGFsIikKICAgIGF2YWlsYWJsZSA9IHZhbHVlcy5nZXQoIk1lbUF2
YWlsYWJsZSIpCiAgICBpZiBub3QgdG90YWwgb3IgYXZhaWxhYmxlIGlzIE5vbmUgb3IgdG90YWwg
PD0gMDoKICAgICAgICByZXR1cm4gTm9uZQogICAgdXNlZCA9IG1heCgwLCB0b3RhbCAtIGF2YWls
YWJsZSkKICAgIHJldHVybiB7CiAgICAgICAgInRvdGFsX2J5dGVzIjogdG90YWwsCiAgICAgICAg
InVzZWRfYnl0ZXMiOiB1c2VkLAogICAgICAgICJhdmFpbGFibGVfYnl0ZXMiOiBhdmFpbGFibGUs
CiAgICAgICAgInBlcmNlbnQiOiByb3VuZCh1c2VkIC8gdG90YWwgKiAxMDAuMCwgMSksCiAgICB9
CgoKZGVmIHJlYWRfZGlza19pbmZvKCkgLT4gZGljdFtzdHIsIG9iamVjdF0gfCBOb25lOgogICAg
dHJ5OgogICAgICAgIHVzYWdlID0gc2h1dGlsLmRpc2tfdXNhZ2UoIi8iKQogICAgZXhjZXB0IE9T
RXJyb3I6CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIHBlcmNlbnQgPSByb3VuZCh1c2FnZS51c2Vk
IC8gdXNhZ2UudG90YWwgKiAxMDAuMCwgMSkgaWYgdXNhZ2UudG90YWwgPiAwIGVsc2UgMC4wCiAg
ICByZXR1cm4gewogICAgICAgICJ0b3RhbF9ieXRlcyI6IHVzYWdlLnRvdGFsLAogICAgICAgICJ1
c2VkX2J5dGVzIjogdXNhZ2UudXNlZCwKICAgICAgICAiZnJlZV9ieXRlcyI6IHVzYWdlLmZyZWUs
CiAgICAgICAgInBlcmNlbnQiOiBwZXJjZW50LAogICAgfQoKCmRlZiB3ZWJfc3lzdGVtX3BheWxv
YWQoKSAtPiBkaWN0W3N0ciwgb2JqZWN0XToKICAgIHJldHVybiB7CiAgICAgICAgInNpbmdfYm94
IjogcmVhZF9zaW5nX2JveF9zdGF0dXMoKSwKICAgICAgICAiY3B1X3BlcmNlbnQiOiByZWFkX2Nw
dV9wZXJjZW50KCksCiAgICAgICAgIm1lbW9yeSI6IHJlYWRfbWVtb3J5X2luZm8oKSwKICAgICAg
ICAiZGlzayI6IHJlYWRfZGlza19pbmZvKCksCiAgICAgICAgInJlZnJlc2hlZF9hdCI6IG5vd19p
c28oKSwKICAgIH0KCgpkZWYgd2ViX2hpc3RvcnlfcGF5bG9hZCgKICAgIGNvbm46IHNxbGl0ZTMu
Q29ubmVjdGlvbiwgKiwgZGF5czogaW50ID0gMzAsIHVzZXJuYW1lOiBzdHIgPSAiIgopIC0+IGRp
Y3Rbc3RyLCBvYmplY3RdOgogICAgaWYgbm90IDEgPD0gZGF5cyA8PSBEQUlMWV9VU0FHRV9SRVRF
TlRJT05fREFZUzoKICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCBmImRheXMg5b+F
6aG75pivIDEg5YiwIHtEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZU30g5LmL6Ze055qE5pW05pWw
44CCIikKICAgIHRvZGF5X2NuID0gdG9kYXlfY25fc3RyKCkKICAgIGVuZF9kYXRlID0gZHQuZGF0
ZS5mcm9taXNvZm9ybWF0KHRvZGF5X2NuKQogICAgc3RhcnRfZGF0ZSA9IGVuZF9kYXRlIC0gZHQu
dGltZWRlbHRhKGRheXM9ZGF5cyAtIDEpCiAgICBzdGFydF9zdHIgPSBzdGFydF9kYXRlLmlzb2Zv
cm1hdCgpCiAgICBjbGVhbmVkX3VzZXIgPSB1c2VybmFtZS5zdHJpcCgpCiAgICBieV9kYXk6IGRp
Y3Rbc3RyLCB0dXBsZVtpbnQsIGludF1dID0ge30KICAgIGlmIGNsZWFuZWRfdXNlcjoKICAgICAg
ICBpZiBub3QgVVNFUk5BTUVfUkUuZnVsbG1hdGNoKGNsZWFuZWRfdXNlcik6CiAgICAgICAgICAg
IHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQog
ICAgICAgIHVzZXJfcm93ID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAiU0VMRUNUIGlkIEZS
T00gdXNlcnMgV0hFUkUgdXNlcm5hbWU9PyIsIChjbGVhbmVkX3VzZXIsKQogICAgICAgICkuZmV0
Y2hvbmUoKQogICAgICAgIGlmIHVzZXJfcm93IGlzIE5vbmU6CiAgICAgICAgICAgIHJhaXNlIFdl
YlJlcXVlc3RFcnJvcig0MDQsICLnlKjmiLfkuI3lrZjlnKjjgIIiKQogICAgICAgIHJvd3MgPSBj
b25uLmV4ZWN1dGUoCiAgICAgICAgICAgICIiIlNFTEVDVCBkYXksIHVwbG9hZF9ieXRlcywgZG93
bmxvYWRfYnl0ZXMgRlJPTSBkYWlseV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSB1c2VyX2lk
PT8gQU5EIGRheT49PyBBTkQgZGF5PD0/IiIiLAogICAgICAgICAgICAodXNlcl9yb3dbImlkIl0s
IHN0YXJ0X3N0ciwgdG9kYXlfY24pLAogICAgICAgICkuZmV0Y2hhbGwoKQogICAgZWxzZToKICAg
ICAgICByb3dzID0gY29ubi5leGVjdXRlKAogICAgICAgICAgICAiIiJTRUxFQ1QgZGF5LCBDT0FM
RVNDRShTVU0odXBsb2FkX2J5dGVzKSwgMCkgQVMgdXBsb2FkX2J5dGVzLAogICAgICAgICAgICAg
ICAgICAgICAgQ09BTEVTQ0UoU1VNKGRvd25sb2FkX2J5dGVzKSwgMCkgQVMgZG93bmxvYWRfYnl0
ZXMKICAgICAgICAgICAgICAgRlJPTSBkYWlseV91c2FnZQogICAgICAgICAgICAgICBXSEVSRSBk
YXk+PT8gQU5EIGRheTw9PwogICAgICAgICAgICAgICBHUk9VUCBCWSBkYXkiIiIsCiAgICAgICAg
ICAgIChzdGFydF9zdHIsIHRvZGF5X2NuKSwKICAgICAgICApLmZldGNoYWxsKCkKICAgIGZvciBy
b3cgaW4gcm93czoKICAgICAgICBieV9kYXlbcm93WyJkYXkiXV0gPSAoaW50KHJvd1sidXBsb2Fk
X2J5dGVzIl0pLCBpbnQocm93WyJkb3dubG9hZF9ieXRlcyJdKSkKICAgIHNlcmllczogbGlzdFtk
aWN0W3N0ciwgb2JqZWN0XV0gPSBbXQogICAgdG90YWxfdXAgPSAwCiAgICB0b3RhbF9kb3duID0g
MAogICAgZm9yIG9mZnNldCBpbiByYW5nZShkYXlzKToKICAgICAgICBkYXlfc3RyID0gKHN0YXJ0
X2RhdGUgKyBkdC50aW1lZGVsdGEoZGF5cz1vZmZzZXQpKS5pc29mb3JtYXQoKQogICAgICAgIHVw
LCBkb3duID0gYnlfZGF5LmdldChkYXlfc3RyLCAoMCwgMCkpCiAgICAgICAgdG90YWxfdXAgKz0g
dXAKICAgICAgICB0b3RhbF9kb3duICs9IGRvd24KICAgICAgICBzZXJpZXMuYXBwZW5kKHsKICAg
ICAgICAgICAgImRheSI6IGRheV9zdHIsCiAgICAgICAgICAgICJ1cGxvYWRfYnl0ZXMiOiB1cCwK
ICAgICAgICAgICAgImRvd25sb2FkX2J5dGVzIjogZG93biwKICAgICAgICAgICAgInVzZWRfYnl0
ZXMiOiB1cCArIGRvd24sCiAgICAgICAgfSkKICAgIHJldHVybiB7CiAgICAgICAgImRheXMiOiBk
YXlzLAogICAgICAgICJ1c2VybmFtZSI6IGNsZWFuZWRfdXNlciwKICAgICAgICAidG9kYXlfY24i
OiB0b2RheV9jbiwKICAgICAgICAidG90YWxfdXBsb2FkX2J5dGVzIjogdG90YWxfdXAsCiAgICAg
ICAgInRvdGFsX2Rvd25sb2FkX2J5dGVzIjogdG90YWxfZG93biwKICAgICAgICAidG90YWxfdXNl
ZF9ieXRlcyI6IHRvdGFsX3VwICsgdG90YWxfZG93biwKICAgICAgICAic2VyaWVzIjogc2VyaWVz
LAogICAgfQoKCmRlZiB3ZWJfdXNlcl9wYXlsb2FkKAogICAgcm93OiBzcWxpdGUzLlJvdywKICAg
IGV2ZXJ5b25lOiBsaXN0W3NxbGl0ZTMuUm93XSwKICAgIG1vbnRobHlfcXVvdGE6IGludCwKICAg
IHNwZWVkX2JwczogaW50IHwgTm9uZSA9IE5vbmUsCikgLT4gZGljdFtzdHIsIG9iamVjdF06CiAg
ICB1c2VkID0gcm93WyJ1cGxvYWRfYnl0ZXMiXSArIHJvd1siZG93bmxvYWRfYnl0ZXMiXQogICAg
cXVvdGEgPSByb3dbInF1b3RhX2J5dGVzIl0KICAgIGRpc3BsYXkgPSBzdWJzY3JpcHRpb25fdXNh
Z2Uocm93LCBldmVyeW9uZSwgbW9udGhseV9xdW90YSkKICAgIGFjY2Vzc19zdGFjaywgbGFzdF9h
Y2Nlc3Nfc3RhY2sgPSBnZXRfdXNlcl9hY2Nlc3Nfc3RhY2soaW50KHJvd1siaWQiXSkpCiAgICBk
aXJlY3RfZ3JvdXBzX3JhdyA9ICgKICAgICAgICByb3dbImRpcmVjdF9ydWxlX2dyb3VwcyJdCiAg
ICAgICAgaWYgImRpcmVjdF9ydWxlX2dyb3VwcyIgaW4gcm93LmtleXMoKQogICAgICAgIGVsc2Ug
REVGQVVMVF9VU0VSX0RJUkVDVF9SVUxFX0dST1VQU19KU09OCiAgICApCiAgICByZXR1cm4gewog
ICAgICAgICJ1c2VybmFtZSI6IHJvd1sidXNlcm5hbWUiXSwKICAgICAgICAiaXNfYWRtaW4iOiBi
b29sKHJvd1siaXNfYWRtaW4iXSksCiAgICAgICAgImVuYWJsZWQiOiBib29sKHJvd1siZW5hYmxl
ZCJdKSwKICAgICAgICAiZGlzYWJsZWRfcmVhc29uIjogcm93WyJkaXNhYmxlZF9yZWFzb24iXSwK
ICAgICAgICAibm90ZSI6IHJvd1sibm90ZSJdLAogICAgICAgICJleHBpcmVzX2F0IjogIiIgaWYg
cm93WyJpc19hZG1pbiJdIGVsc2Ugcm93WyJleHBpcmVzX2F0Il0sCiAgICAgICAgInN1Yl9tb2Rl
Ijogcm93WyJzdWJfbW9kZSJdLAogICAgICAgICJkaXJlY3RfcnVsZV9ncm91cHMiOiBwYXJzZV91
c2VyX2RpcmVjdF9ydWxlX2dyb3VwcyhkaXJlY3RfZ3JvdXBzX3JhdyksCiAgICAgICAgImFjY2Vz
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
KSwKICAgICAgICAidG90YWxzIjogewogICAgICAgICAgICAidXNlcl9jb3VudCI6IGxlbihyb3dz
KSwKICAgICAgICAgICAgInVwbG9hZF9ieXRlcyI6IHRvdGFsX3VwLAogICAgICAgICAgICAiZG93
bmxvYWRfYnl0ZXMiOiB0b3RhbF9kb3duLAogICAgICAgICAgICAidXNlZF9ieXRlcyI6IHRvdGFs
X3VzZWQsCiAgICAgICAgICAgICJzcGVlZF9icHMiOiB0b3RhbF9zcGVlZCwKICAgICAgICB9LAog
ICAgICAgICJ1c2VycyI6IFsKICAgICAgICAgICAgd2ViX3VzZXJfcGF5bG9hZChyb3csIHJvd3Ms
IG1vbnRobHlfcXVvdGEsIHNwZWVkcy5nZXQoaW50KHJvd1siaWQiXSkpKQogICAgICAgICAgICBm
b3Igcm93IGluIHJvd3MKICAgICAgICBdLAogICAgfQoKCmNsYXNzIFNiVXNlcldlYlNlcnZlciho
dHRwLnNlcnZlci5UaHJlYWRpbmdIVFRQU2VydmVyKToKICAgIGFsbG93X3JldXNlX2FkZHJlc3Mg
PSBUcnVlCiAgICBkYWVtb25fdGhyZWFkcyA9IFRydWUKCgpjbGFzcyBBZG1pbldlYkhhbmRsZXIo
aHR0cC5zZXJ2ZXIuQmFzZUhUVFBSZXF1ZXN0SGFuZGxlcik6CiAgICBzZXJ2ZXJfdmVyc2lvbiA9
ICJzYi11c2VyLWFkbWluIgogICAgc3lzX3ZlcnNpb24gPSAiIgogICAgbWF4X2JvZHlfYnl0ZXMg
PSA2NTUzNgogICAgcm91dGVfcmUgPSByZS5jb21waWxlKAogICAgICAgIHIiXi91c2VyLyhbYS1m
MC05XXs2NH0pLyhwYWdlfGNsYXNoLWNhbXB1cy1mcmVlfHByb3hpZXN8ZGlyZWN0LXJ1bGVzfGFw
aSg/Oi8uKik/KSQiCiAgICApCgogICAgZGVmIGxvZ19tZXNzYWdlKHNlbGYsIF9mb3JtYXQ6IHN0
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
YWdlfSkKCiAgICBkZWYgX3JvdXRlKHNlbGYpIC0+IHR1cGxlW3N0ciwgc3RyXToKICAgICAgICBw
YXRoID0gdXJsbGliLnBhcnNlLnVybHNwbGl0KHNlbGYucGF0aCkucGF0aAogICAgICAgIG1hdGNo
ID0gc2VsZi5yb3V0ZV9yZS5mdWxsbWF0Y2gocGF0aCkKICAgICAgICBpZiBtYXRjaCBpcyBOb25l
OgogICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDA0LCAi6aG16Z2i5oiW5o6l5Y+j
5LiN5a2Y5Zyo44CCIikKICAgICAgICByZXR1cm4gbWF0Y2guZ3JvdXAoMSksIG1hdGNoLmdyb3Vw
KDIpCgogICAgZGVmIF9hdXRoZW50aWNhdGUoc2VsZiwgY29ubjogc3FsaXRlMy5Db25uZWN0aW9u
LCB0b2tlbjogc3RyKSAtPiBzcWxpdGUzLlJvdzoKICAgICAgICByb3cgPSBjb25uLmV4ZWN1dGUo
IlNFTEVDVCAqIEZST00gdXNlcnMgV0hFUkUgdG9rZW49PyIsICh0b2tlbiwpKS5mZXRjaG9uZSgp
CiAgICAgICAgaWYgcm93IGlzIE5vbmUgb3Igbm90IHJvd1siaXNfYWRtaW4iXToKICAgICAgICAg
ICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMywgIueuoeeQhuWRmOS7pOeJjOaXoOaViOaIluaX
oOadg+iuv+mXruOAgiIpCiAgICAgICAgcmV0dXJuIHJvdwoKICAgIGRlZiBfYXV0aGVudGljYXRl
X3N1YnNjcmlwdGlvbihzZWxmLCBjb25uOiBzcWxpdGUzLkNvbm5lY3Rpb24sIHRva2VuOiBzdHIp
IC0+IHNxbGl0ZTMuUm93OgogICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJP
TSB1c2VycyBXSEVSRSB0b2tlbj0/IiwgKHRva2VuLCkpLmZldGNob25lKCkKICAgICAgICBpZiBy
b3cgaXMgTm9uZSBvciBub3Qgcm93WyJlbmFibGVkIl06CiAgICAgICAgICAgIHJhaXNlIFdlYlJl
cXVlc3RFcnJvcig0MDMsICLorqLpmIXku6TniYzml6DmlYjmiJbnlKjmiLflt7LlgZznlKjjgIIi
KQogICAgICAgIHJldHVybiByb3cKCiAgICBkZWYgX2pzb25fYm9keShzZWxmKSAtPiBkaWN0W3N0
ciwgb2JqZWN0XToKICAgICAgICBzZWxmLl9yZXF1aXJlX3dyaXRlX2hlYWRlcnMoKQogICAgICAg
IHJhd19sZW5ndGggPSBzZWxmLmhlYWRlcnMuZ2V0KCJDb250ZW50LUxlbmd0aCIpCiAgICAgICAg
dHJ5OgogICAgICAgICAgICBsZW5ndGggPSBpbnQocmF3X2xlbmd0aCBvciAiIikKICAgICAgICBl
eGNlcHQgVmFsdWVFcnJvciBhcyBleGM6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJv
cig0MDAsICLor7fmsYLplb/luqbml6DmlYjjgIIiKSBmcm9tIGV4YwogICAgICAgIGlmIGxlbmd0
aCA8IDAgb3IgbGVuZ3RoID4gc2VsZi5tYXhfYm9keV9ieXRlczoKICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQxMywgIuivt+axguWGheWuuei/h+Wkp+OAgiIpCiAgICAgICAgdHJ5
OgogICAgICAgICAgICBkYXRhID0ganNvbi5sb2FkcyhzZWxmLnJmaWxlLnJlYWQobGVuZ3RoKSkK
ICAgICAgICBleGNlcHQgKGpzb24uSlNPTkRlY29kZUVycm9yLCBVbmljb2RlRGVjb2RlRXJyb3Ip
IGFzIGV4YzoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIkpTT04g5YaF
5a655peg5pWI44CCIikgZnJvbSBleGMKICAgICAgICBpZiBub3QgaXNpbnN0YW5jZShkYXRhLCBk
aWN0KToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIkpTT04g6aG25bGC
5b+F6aG75piv5a+56LGh44CCIikKICAgICAgICByZXR1cm4gZGF0YQoKICAgIGRlZiBfcmVxdWly
ZV93cml0ZV9oZWFkZXJzKHNlbGYpIC0+IE5vbmU6CiAgICAgICAgaWYgc2VsZi5oZWFkZXJzLmdl
dCgiWC1TQi1BZG1pbiIpICE9ICIxIjoKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9y
KDQwMywgIue8uuWwkeeuoeeQhuaTjeS9nOehruiupOagh+WktOOAgiIpCiAgICAgICAgaWYgbm90
IHNlbGYuaGVhZGVycy5nZXQoIkNvbnRlbnQtVHlwZSIsICIiKS5sb3dlcigpLnN0YXJ0c3dpdGgo
ImFwcGxpY2F0aW9uL2pzb24iKToKICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQx
NSwgIuivt+axguWGheWuueW/hemhu+aYryBKU09O44CCIikKCiAgICBAY29udGV4dGxpYi5jb250
ZXh0bWFuYWdlcgogICAgZGVmIF9hZG1pbl9jb25uZWN0aW9uKHNlbGYsIHRva2VuOiBzdHIpOgog
ICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5j
bG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgIHlpZWxkIGNvbm4sIHNl
bGYuX2F1dGhlbnRpY2F0ZShjb25uLCB0b2tlbikKCiAgICBAY29udGV4dGxpYi5jb250ZXh0bWFu
YWdlcgogICAgZGVmIF9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKHNlbGYsIHRva2VuOiBzdHIp
OgogICAgICAgIHdpdGggY29udGV4dGxpYi5jbG9zaW5nKGNvbm5lY3RfcmVhZG9ubHkoKSkgYXMg
Y29ubjoKICAgICAgICAgICAgeWllbGQgY29ubiwgc2VsZi5fYXV0aGVudGljYXRlKGNvbm4sIHRv
a2VuKQoKICAgIEBzdGF0aWNtZXRob2QKICAgIGRlZiBfcXVpZXRfY2FsbChmdW5jdGlvbiwgY29u
bjogc3FsaXRlMy5Db25uZWN0aW9uLCBhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UsICpleHRyYTog
b2JqZWN0KSAtPiBOb25lOgogICAgICAgIHdpdGggY29udGV4dGxpYi5yZWRpcmVjdF9zdGRvdXQo
aW8uU3RyaW5nSU8oKSk6CiAgICAgICAgICAgIGZ1bmN0aW9uKGNvbm4sIGFyZ3MsICpleHRyYSkK
CiAgICBAc3RhdGljbWV0aG9kCiAgICBkZWYgX3dlYl91c2VyKGNvbm46IHNxbGl0ZTMuQ29ubmVj
dGlvbiwgdXNlcm5hbWU6IHN0cikgLT4gc3FsaXRlMy5Sb3c6CiAgICAgICAgaWYgbm90IFVTRVJO
QU1FX1JFLmZ1bGxtYXRjaCh1c2VybmFtZSk6CiAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RF
cnJvcig0MDAsICLnlKjmiLflkI3moLzlvI/ml6DmlYjjgIIiKQogICAgICAgIHJvdyA9IGNvbm4u
ZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1l
LCkpLmZldGNob25lKCkKICAgICAgICBpZiByb3cgaXMgTm9uZToKICAgICAgICAgICAgcmFpc2Ug
V2ViUmVxdWVzdEVycm9yKDQwNCwgIueUqOaIt+S4jeWtmOWcqOOAgiIpCiAgICAgICAgcmV0dXJu
IHJvdwoKICAgIGRlZiBfZGlzcGF0Y2goc2VsZikgLT4gTm9uZToKICAgICAgICB0b2tlbiwgcmVz
b3VyY2UgPSBzZWxmLl9yb3V0ZSgpCiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFu
ZCByZXNvdXJjZSBpbiB7ImNsYXNoLWNhbXB1cy1mcmVlIiwgInByb3hpZXMifToKICAgICAgICAg
ICAgd2l0aCBwcm9jZXNzX2xvY2soKToKICAgICAgICAgICAgICAgIHdpdGggY29udGV4dGxpYi5j
bG9zaW5nKGNvbm5lY3QoKSkgYXMgY29ubjoKICAgICAgICAgICAgICAgICAgICByb3cgPSBzZWxm
Ll9hdXRoZW50aWNhdGVfc3Vic2NyaXB0aW9uKGNvbm4sIHRva2VuKQogICAgICAgICAgICAgICAg
ICAgIGNvbGxlY3RfdXNhZ2UoY29ubiwgcmVuZGVyPVRydWUsIGVuZm9yY2VfcG9saWN5PUZhbHNl
KQogICAgICAgICAgICAgICAgICAgIHJvdyA9IGNvbm4uZXhlY3V0ZSgiU0VMRUNUICogRlJPTSB1
c2VycyBXSEVSRSBpZD0/IiwgKHJvd1siaWQiXSwpKS5mZXRjaG9uZSgpCiAgICAgICAgICAgICAg
ICAgICAgZXZlcnlvbmUgPSBhbGxfdXNlcnMoY29ubikKICAgICAgICAgICAgICAgICAgICBtb250
aGx5X3F1b3RhID0gc2VydmVyX21vbnRobHlfcXVvdGEoY29ubikKICAgICAgICAgICAgICAgICAg
ICB0YXJnZXQgPSBVU0VSU19ESVIgLyB0b2tlbiAvIHJlc291cmNlCiAgICAgICAgICAgICAgICAg
ICAgaWYgbm90IHRhcmdldC5pc19maWxlKCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MDQsICLorqLpmIXmlofku7bkuI3lrZjlnKjvvIzor7fov5DooYwg
c2ItdXNlciByZW5kZXLjgIIiKQogICAgICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMo
CiAgICAgICAgICAgICAgICAgICAgICAgIDIwMCwKICAgICAgICAgICAgICAgICAgICAgICAgdGFy
Z2V0LnJlYWRfYnl0ZXMoKSwKICAgICAgICAgICAgICAgICAgICAgICAgInRleHQveWFtbDsgY2hh
cnNldD11dGYtOCIsCiAgICAgICAgICAgICAgICAgICAgICAgIHsKICAgICAgICAgICAgICAgICAg
ICAgICAgICAgICJTdWJzY3JpcHRpb24tVXNlcmluZm8iOiBzdWJzY3JpcHRpb25fdXNlcmluZm9f
aGVhZGVyKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJvdywgZXZlcnlvbmUsIG1v
bnRobHlfcXVvdGEKICAgICAgICAgICAgICAgICAgICAgICAgICAgICksCiAgICAgICAgICAgICAg
ICAgICAgICAgICAgICAiUHJvZmlsZS1VcGRhdGUtSW50ZXJ2YWwiOiAiMSIsCiAgICAgICAgICAg
ICAgICAgICAgICAgIH0sCiAgICAgICAgICAgICAgICAgICAgKQogICAgICAgICAgICByZXR1cm4K
CiAgICAgICAgaWYgc2VsZi5jb21tYW5kID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAiZGlyZWN0
LXJ1bGVzIjoKICAgICAgICAgICAgd2l0aCBjb250ZXh0bGliLmNsb3NpbmcoY29ubmVjdF9yZWFk
b25seSgpKSBhcyBjb25uOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fYXV0aGVudGljYXRl
X3N1YnNjcmlwdGlvbihjb25uLCB0b2tlbikKICAgICAgICAgICAgICAgIHlhbWxfYm9keSA9IHJl
bmRlcl91c2VyX2RpcmVjdF9ydWxlc195YW1sKGNvbm4sIHJvdykuZW5jb2RlKCJ1dGYtOCIpCiAg
ICAgICAgICAgIHNlbGYuX3NlbmRfYnl0ZXMoMjAwLCB5YW1sX2JvZHksICJ0ZXh0L3lhbWw7IGNo
YXJzZXQ9dXRmLTgiKQogICAgICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgc2VsZi5jb21tYW5k
ID09ICJHRVQiIGFuZCByZXNvdXJjZSA9PSAicGFnZSI6CiAgICAgICAgICAgIHdpdGggc2VsZi5f
YWRtaW5fY29ubmVjdGlvbih0b2tlbik6CiAgICAgICAgICAgICAgICBpZiBub3QgQURNSU5fUEFH
RV9QQVRILmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJy
b3IoNTAzLCAi566h55CG5ZGY6aG16Z2i5bCa5pyq5a6J6KOF44CCIikKICAgICAgICAgICAgICAg
IHNlbGYuX3NlbmRfYnl0ZXMoMjAwLCBBRE1JTl9QQUdFX1BBVEgucmVhZF9ieXRlcygpLCAidGV4
dC9odG1sOyBjaGFyc2V0PXV0Zi04IikKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJl
c291cmNlID09ICJhcGkvc3lzdGVtIiBhbmQgc2VsZi5jb21tYW5kID09ICJHRVQiOgogICAgICAg
ICAgICB3aXRoIHNlbGYuX2FkbWluX3JlYWRvbmx5X2Nvbm5lY3Rpb24odG9rZW4pOgogICAgICAg
ICAgICAgICAgcGF5bG9hZCA9IHdlYl9zeXN0ZW1fcGF5bG9hZCgpCiAgICAgICAgICAgIHNlbGYu
X3NlbmRfanNvbigyMDAsIHBheWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiBy
ZXNvdXJjZSA9PSAiYXBpL2hpc3RvcnkiIGFuZCBzZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAg
ICAgICAgIHBhcmFtcyA9IHVybGxpYi5wYXJzZS5wYXJzZV9xcygKICAgICAgICAgICAgICAgIHVy
bGxpYi5wYXJzZS51cmxzcGxpdChzZWxmLnBhdGgpLnF1ZXJ5LCBrZWVwX2JsYW5rX3ZhbHVlcz1U
cnVlCiAgICAgICAgICAgICkKICAgICAgICAgICAgcmF3X2RheXMgPSBwYXJhbXMuZ2V0KCJkYXlz
IiwgWyIzMCJdKVswXS5zdHJpcCgpCiAgICAgICAgICAgIGlmIG5vdCByYXdfZGF5czoKICAgICAg
ICAgICAgICAgIGRheXMgPSAzMAogICAgICAgICAgICBlbGlmIHJhd19kYXlzLmlzZGlnaXQoKToK
ICAgICAgICAgICAgICAgIGRheXMgPSBpbnQocmF3X2RheXMpCiAgICAgICAgICAgIGVsc2U6CiAg
ICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoCiAgICAgICAgICAgICAgICAgICAg
NDAwLCBmImRheXMg5b+F6aG75pivIDEg5YiwIHtEQUlMWV9VU0FHRV9SRVRFTlRJT05fREFZU30g
5LmL6Ze055qE5pW05pWw44CCIgogICAgICAgICAgICAgICAgKQogICAgICAgICAgICB1c2VybmFt
ZSA9IHBhcmFtcy5nZXQoInVzZXJuYW1lIiwgWyIiXSlbMF0KICAgICAgICAgICAgd2l0aCBzZWxm
Ll9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKHRva2VuKSBhcyAoY29ubiwgX2FkbWluKToKICAg
ICAgICAgICAgICAgIHBheWxvYWQgPSB3ZWJfaGlzdG9yeV9wYXlsb2FkKGNvbm4sIGRheXM9ZGF5
cywgdXNlcm5hbWU9dXNlcm5hbWUpCiAgICAgICAgICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHBh
eWxvYWQpCiAgICAgICAgICAgIHJldHVybgoKICAgICAgICBpZiByZXNvdXJjZSA9PSAiYXBpL2Rp
cmVjdC1ydWxlcyIgYW5kIHNlbGYuY29tbWFuZCA9PSAiR0VUIjoKICAgICAgICAgICAgd2l0aCBz
ZWxmLl9hZG1pbl9yZWFkb25seV9jb25uZWN0aW9uKHRva2VuKSBhcyAoY29ubiwgX2FkbWluKToK
ICAgICAgICAgICAgICAgIHBheWxvYWQgPSBkaXJlY3RfcnVsZXNfYXBpX3BheWxvYWQoY29ubikK
ICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvZGlyZWN0LXJ1bGVzIiBhbmQgc2VsZi5j
b21tYW5kID09ICJQVVQiOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAg
ICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKHRva2VuKSBhcyAoY29ubiwgX2Fk
bWluKToKICAgICAgICAgICAgICAgIHBheWxvYWQgPSBzYXZlX2RpcmVjdF9ydWxlc19jb25maWco
Y29ubiwgZGF0YSkKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgcGF5bG9hZCkKICAg
ICAgICAgICAgcmV0dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvdXNlcnMiIGFuZCBz
ZWxmLmNvbW1hbmQgPT0gIkdFVCI6CiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVj
dGlvbih0b2tlbikgYXMgKGNvbm4sIGFkbWluKToKICAgICAgICAgICAgICAgIHNlbGYuX3NlbmRf
anNvbigyMDAsIHdlYl91c2Vyc19wYXlsb2FkKGNvbm4sIGFkbWluKSkKICAgICAgICAgICAgcmV0
dXJuCgogICAgICAgIGlmIHJlc291cmNlID09ICJhcGkvdXNlcnMiIGFuZCBzZWxmLmNvbW1hbmQg
PT0gIlBPU1QiOgogICAgICAgICAgICBkYXRhID0gc2VsZi5fanNvbl9ib2R5KCkKICAgICAgICAg
ICAgdXNlcm5hbWUgPSBkYXRhLmdldCgidXNlcm5hbWUiKQogICAgICAgICAgICBxdW90YV9nYiA9
IGRhdGEuZ2V0KCJxdW90YV9nYiIpCiAgICAgICAgICAgIGlmIG5vdCBpc2luc3RhbmNlKHVzZXJu
YW1lLCBzdHIpIG9yIG5vdCBVU0VSTkFNRV9SRS5mdWxsbWF0Y2godXNlcm5hbWUpOgogICAgICAg
ICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwMCwgIueUqOaIt+WQjeWPquiDveWMheWQ
q+Wtl+avjeOAgeaVsOWtl+OAgeS4i+WIkue6v+WSjOi/nuWtl+espu+8jOmVv+W6piAxLTMy44CC
IikKICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90IGlzaW5z
dGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAgIHJhaXNl
IFdlYlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/pop3luqblv4XpobvmmK/mlbDlrZfvvIzljZXk
vY3kuLogR0LjgIIiKQogICAgICAgICAgICBub3RlID0gcGFyc2Vfbm90ZShkYXRhLmdldCgibm90
ZSIsICIiKSkgaWYgIm5vdGUiIGluIGRhdGEgZWxzZSAiIgogICAgICAgICAgICBleHBpcmVzX2F0
ID0gcGFyc2VfZXhwaXJlc19hdChkYXRhLmdldCgiZXhwaXJlc19hdCIsICIiKSkgaWYgImV4cGly
ZXNfYXQiIGluIGRhdGEgZWxzZSAiIgogICAgICAgICAgICBzdWJfbW9kZSA9IHBhcnNlX3N1Yl9t
b2RlKGRhdGEuZ2V0KCJzdWJfbW9kZSIsICJjYW1wdXMiKSkgaWYgInN1Yl9tb2RlIiBpbiBkYXRh
IGVsc2UgImNhbXB1cyIKICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKHRv
a2VuKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIGlmIGNvbm4uZXhlY3V0ZSgi
U0VMRUNUIDEgRlJPTSB1c2VycyBXSEVSRSB1c2VybmFtZT0/IiwgKHVzZXJuYW1lLCkpLmZldGNo
b25lKCk6CiAgICAgICAgICAgICAgICAgICAgcmFpc2UgV2ViUmVxdWVzdEVycm9yKDQwOSwgIueU
qOaIt+W3suWtmOWcqOOAgiIpCiAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKAogICAg
ICAgICAgICAgICAgICAgIGNtZF9hZGQsCiAgICAgICAgICAgICAgICAgICAgY29ubiwKICAgICAg
ICAgICAgICAgICAgICBhcmdwYXJzZS5OYW1lc3BhY2UoCiAgICAgICAgICAgICAgICAgICAgICAg
IHVzZXJuYW1lPXVzZXJuYW1lLAogICAgICAgICAgICAgICAgICAgICAgICBxdW90YV9nYj1zdHIo
cXVvdGFfZ2IpLAogICAgICAgICAgICAgICAgICAgICAgICBub3RlPW5vdGUsCiAgICAgICAgICAg
ICAgICAgICAgICAgIGV4cGlyZXNfYXQ9ZXhwaXJlc19hdCwKICAgICAgICAgICAgICAgICAgICAg
ICAgc3ViX21vZGU9c3ViX21vZGUsCiAgICAgICAgICAgICAgICAgICAgKSwKICAgICAgICAgICAg
ICAgICkKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMSwgeyJvayI6IFRydWV9KQogICAg
ICAgICAgICByZXR1cm4KCiAgICAgICAgaWYgcmVzb3VyY2UgPT0gImFwaS9zZXJ2ZXItcXVvdGEi
IGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBBVENIIjoKICAgICAgICAgICAgZGF0YSA9IHNlbGYuX2pz
b25fYm9keSgpCiAgICAgICAgICAgIGhhc19xdW90YSA9ICJxdW90YV90YiIgaW4gZGF0YQogICAg
ICAgICAgICBoYXNfcmVzZXRfZGF5ID0gImJpbGxpbmdfcmVzZXRfZGF5IiBpbiBkYXRhCiAgICAg
ICAgICAgIGhhc19hdXRvX2Rpc2FibGUgPSAiYXV0b19kaXNhYmxlX292ZXJfcXVvdGEiIGluIGRh
dGEKICAgICAgICAgICAgaWYgbm90IChoYXNfcXVvdGEgb3IgaGFzX3Jlc2V0X2RheSBvciBoYXNf
YXV0b19kaXNhYmxlKToKICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAs
ICLor7foh7PlsJHmj5DkvpvkuIDkuKrmnInmlYjnmoTmnI3liqHlmajphY3pop3miJbotKbljZXo
rr7nva7lrZfmrrXjgIIiKQogICAgICAgICAgICBxdW90YV9ieXRlczogaW50IHwgTm9uZSA9IE5v
bmUKICAgICAgICAgICAgaWYgaGFzX3F1b3RhOgogICAgICAgICAgICAgICAgcXVvdGFfdGIgPSBk
YXRhLmdldCgicXVvdGFfdGIiKQogICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV90
YiwgYm9vbCkgb3Igbm90IGlzaW5zdGFuY2UocXVvdGFfdGIsIChzdHIsIGludCwgZmxvYXQpKToK
ICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5pyN5Yqh5Zmo
5pyI5rWB6YeP5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IFRC44CCIikKICAgICAgICAgICAg
ICAgIHF1b3RhX2J5dGVzID0gcGFyc2Vfc2VydmVyX3F1b3RhX3RiKHN0cihxdW90YV90YikpCiAg
ICAgICAgICAgIHJlc2V0X2RheTogaW50IHwgTm9uZSA9IE5vbmUKICAgICAgICAgICAgaWYgaGFz
X3Jlc2V0X2RheToKICAgICAgICAgICAgICAgIHJlc2V0X2RheSA9IHBhcnNlX2JpbGxpbmdfcmVz
ZXRfZGF5KGRhdGEuZ2V0KCJiaWxsaW5nX3Jlc2V0X2RheSIpKQogICAgICAgICAgICBhdXRvX2Rp
c2FibGU6IGJvb2wgfCBOb25lID0gTm9uZQogICAgICAgICAgICBpZiBoYXNfYXV0b19kaXNhYmxl
OgogICAgICAgICAgICAgICAgcmF3X2F1dG8gPSBkYXRhLmdldCgiYXV0b19kaXNhYmxlX292ZXJf
cXVvdGEiKQogICAgICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFuY2UocmF3X2F1dG8sIGJvb2wp
OgogICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICJhdXRvX2Rp
c2FibGVfb3Zlcl9xdW90YSDlv4XpobvmmK/luIPlsJTlgLzjgIIiKQogICAgICAgICAgICAgICAg
YXV0b19kaXNhYmxlID0gcmF3X2F1dG8KICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25u
ZWN0aW9uKHRva2VuKSBhcyAoY29ubiwgX2FkbWluKToKICAgICAgICAgICAgICAgIGlmIHF1b3Rh
X2J5dGVzIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHNldF9zZXJ2ZXJfbW9udGhs
eV9xdW90YShjb25uLCBxdW90YV9ieXRlcykKICAgICAgICAgICAgICAgIGlmIHJlc2V0X2RheSBp
cyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICBzZXRfYmlsbGluZ19yZXNldF9kYXkoY29u
biwgcmVzZXRfZGF5KQogICAgICAgICAgICAgICAgaWYgYXV0b19kaXNhYmxlIGlzIG5vdCBOb25l
OgogICAgICAgICAgICAgICAgICAgIHNldF9hdXRvX2Rpc2FibGVfb3Zlcl9xdW90YShjb25uLCBh
dXRvX2Rpc2FibGUpCiAgICAgICAgICAgICAgICBpZiBhdXRvX2Rpc2FibGUgaXMgVHJ1ZToKICAg
ICAgICAgICAgICAgICAgICBwb2xpY3lfY2hhbmdlZCwgcmVtb3ZlZF9wb3J0cyA9IGVuZm9yY2Vf
dXNlcl9wb2xpY2llcyhjb25uKQogICAgICAgICAgICAgICAgICAgIGlmIHBvbGljeV9jaGFuZ2Vk
OgogICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9y
dHM9cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgICAgICAgICAgICAgIGVsaWYgcXVvdGFf
Ynl0ZXMgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3Jp
cHRpb25zKGNvbm4pCiAgICAgICAgICAgICAgICBlbGlmIHF1b3RhX2J5dGVzIGlzIG5vdCBOb25l
OgogICAgICAgICAgICAgICAgICAgIHJlbmRlcl9zdWJzY3JpcHRpb25zKGNvbm4pCiAgICAgICAg
ICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIG1hdGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvcmVzZXQt
Y3JlZGVudGlhbHMiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5k
ID09ICJQT1NUIjoKICAgICAgICAgICAgc2VsZi5fcmVxdWlyZV93cml0ZV9oZWFkZXJzKCkKICAg
ICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5ncm91cCgxKSkK
ICAgICAgICAgICAgd2l0aCBzZWxmLl9hZG1pbl9jb25uZWN0aW9uKHRva2VuKSBhcyAoY29ubiwg
X2FkbWluKToKICAgICAgICAgICAgICAgIHJvdyA9IHNlbGYuX3dlYl91c2VyKGNvbm4sIHVzZXJu
YW1lKQogICAgICAgICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAgICAgICAg
ICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDMsICLkuI3og73lnKjnvZHpobXkuK3ph43nva7n
rqHnkIblkZjlh63mja7jgIIiKQogICAgICAgICAgICAgICAgY29sbGVjdF91c2FnZShjb25uLCBy
ZW5kZXI9RmFsc2UsIGVuZm9yY2VfcG9saWN5PUZhbHNlKQogICAgICAgICAgICAgICAgbmV3X3Rv
a2VuID0gc2VjcmV0cy50b2tlbl9oZXgoMzIpCiAgICAgICAgICAgICAgICBuZXdfcGFzc3dvcmQg
PSBzZWNyZXRzLnRva2VuX2hleCgzMikKICAgICAgICAgICAgICAgIGNvbm4uZXhlY3V0ZSgKICAg
ICAgICAgICAgICAgICAgICAiVVBEQVRFIHVzZXJzIFNFVCB0b2tlbj0/LCBwYXNzd29yZD0/LCB1
cGRhdGVkX2F0PT8gV0hFUkUgaWQ9PyIsCiAgICAgICAgICAgICAgICAgICAgKG5ld190b2tlbiwg
bmV3X3Bhc3N3b3JkLCBub3dfaXNvKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAgICApCiAg
ICAgICAgICAgICAgICBjb25uLmNvbW1pdCgpCiAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1l
KGNvbm4pCiAgICAgICAgICAgICAgICB1cGRhdGVkX3JvdyA9IGdldF91c2VyKGNvbm4sIHVzZXJu
YW1lKQogICAgICAgICAgICAgICAgc3Vic2NyaXB0aW9uID0gdXNlcl9saW5rKHVwZGF0ZWRfcm93
KQogICAgICAgICAgICBzZWxmLl9zZW5kX2pzb24oMjAwLCB7Im9rIjogVHJ1ZSwgInVzZXJuYW1l
IjogdXNlcm5hbWUsICJzdWJzY3JpcHRpb24iOiBzdWJzY3JpcHRpb259KQogICAgICAgICAgICBy
ZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMvKFteL10rKS9k
aXJlY3QtcnVsZXMiLCByZXNvdXJjZSkKICAgICAgICBpZiBtYXRjaCBhbmQgc2VsZi5jb21tYW5k
ID09ICJQQVRDSCI6CiAgICAgICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVvdGUo
bWF0Y2guZ3JvdXAoMSkpCiAgICAgICAgICAgIGRhdGEgPSBzZWxmLl9qc29uX2JvZHkoKQogICAg
ICAgICAgICBncm91cHMgPSB2YWxpZGF0ZV9kaXJlY3RfcnVsZV9ncm91cHNfaW5wdXQoZGF0YS5n
ZXQoImdyb3VwcyIpKQogICAgICAgICAgICB3aXRoIHNlbGYuX2FkbWluX2Nvbm5lY3Rpb24odG9r
ZW4pIGFzIChjb25uLCBfYWRtaW4pOgogICAgICAgICAgICAgICAgcm93ID0gc2VsZi5fd2ViX3Vz
ZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAg
ICAgICAgICAgICAgIlVQREFURSB1c2VycyBTRVQgZGlyZWN0X3J1bGVfZ3JvdXBzPT8sIHVwZGF0
ZWRfYXQ9PyBXSEVSRSBpZD0/IiwKICAgICAgICAgICAgICAgICAgICAoanNvbi5kdW1wcyhncm91
cHMsIHNlcGFyYXRvcnM9KCIsIiwgIjoiKSksIG5vd19pc28oKSwgcm93WyJpZCJdKSwKICAgICAg
ICAgICAgICAgICkKICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICAgICAgc2Vs
Zi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWUsICJ1c2VybmFtZSI6IHVzZXJuYW1lLCAiZGly
ZWN0X3J1bGVfZ3JvdXBzIjogZ3JvdXBzfSkKICAgICAgICAgICAgcmV0dXJuCgogICAgICAgIG1h
dGNoID0gcmUuZnVsbG1hdGNoKHIiYXBpL3VzZXJzLyhbXi9dKykvKHF1b3RhfHN0YXR1c3xwcm9m
aWxlKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0gIlBB
VENIIjoKICAgICAgICAgICAgdXNlcm5hbWUgPSB1cmxsaWIucGFyc2UudW5xdW90ZShtYXRjaC5n
cm91cCgxKSkKICAgICAgICAgICAgb3BlcmF0aW9uID0gbWF0Y2guZ3JvdXAoMikKICAgICAgICAg
ICAgZGF0YSA9IHNlbGYuX2pzb25fYm9keSgpCiAgICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5f
Y29ubmVjdGlvbih0b2tlbikgYXMgKGNvbm4sIF9hZG1pbik6CiAgICAgICAgICAgICAgICByb3cg
PSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFtZSkKICAgICAgICAgICAgICAgIGlmIG9wZXJh
dGlvbiA9PSAicXVvdGEiOgogICAgICAgICAgICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQo
InF1b3RhX2diIikKICAgICAgICAgICAgICAgICAgICBpZiBpc2luc3RhbmNlKHF1b3RhX2diLCBi
b29sKSBvciBub3QgaXNpbnN0YW5jZShxdW90YV9nYiwgKHN0ciwgaW50LCBmbG9hdCkpOgogICAg
ICAgICAgICAgICAgICAgICAgICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAwLCAi5rWB6YeP6aKd
5bqm5b+F6aG75piv5pWw5a2X77yM5Y2V5L2N5Li6IEdC44CCIikKICAgICAgICAgICAgICAgICAg
ICBzZWxmLl9xdWlldF9jYWxsKGNtZF9xdW90YSwgY29ubiwgYXJncGFyc2UuTmFtZXNwYWNlKHVz
ZXJuYW1lPXVzZXJuYW1lLCBxdW90YV9nYj1zdHIocXVvdGFfZ2IpKSkKICAgICAgICAgICAgICAg
IGVsaWYgb3BlcmF0aW9uID09ICJzdGF0dXMiOgogICAgICAgICAgICAgICAgICAgIGVuYWJsZWQg
PSBkYXRhLmdldCgiZW5hYmxlZCIpCiAgICAgICAgICAgICAgICAgICAgaWYgbm90IGlzaW5zdGFu
Y2UoZW5hYmxlZCwgYm9vbCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVl
c3RFcnJvcig0MDAsICJlbmFibGVkIOW/hemhu+aYr+W4g+WwlOWAvOOAgiIpCiAgICAgICAgICAg
ICAgICAgICAgaWYgcm93WyJpc19hZG1pbiJdOgogICAgICAgICAgICAgICAgICAgICAgICByYWlz
ZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO95Zyo572R6aG15Lit5YGc55So566h55CG5ZGY
44CCIikKICAgICAgICAgICAgICAgICAgICBzZWxmLl9xdWlldF9jYWxsKGNtZF90b2dnbGUsIGNv
bm4sIGFyZ3BhcnNlLk5hbWVzcGFjZSh1c2VybmFtZT11c2VybmFtZSksIGVuYWJsZWQpCiAgICAg
ICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIHVwZGF0ZXM6IGRpY3Rbc3RyLCBv
YmplY3RdID0ge30KICAgICAgICAgICAgICAgICAgICBpZiAicXVvdGFfZ2IiIGluIGRhdGE6CiAg
ICAgICAgICAgICAgICAgICAgICAgIHF1b3RhX2diID0gZGF0YS5nZXQoInF1b3RhX2diIikKICAg
ICAgICAgICAgICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShxdW90YV9nYiwgYm9vbCkgb3Igbm90
IGlzaW5zdGFuY2UocXVvdGFfZ2IsIChzdHIsIGludCwgZmxvYXQpKToKICAgICAgICAgICAgICAg
ICAgICAgICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLmtYHph4/pop3luqblv4Xp
obvmmK/mlbDlrZfvvIzljZXkvY3kuLogR0LjgIIiKQogICAgICAgICAgICAgICAgICAgICAgICB1
cGRhdGVzWyJxdW90YV9ieXRlcyJdID0gcGFyc2VfcXVvdGFfZ2Ioc3RyKHF1b3RhX2diKSkKICAg
ICAgICAgICAgICAgICAgICBpZiAibm90ZSIgaW4gZGF0YToKICAgICAgICAgICAgICAgICAgICAg
ICAgdXBkYXRlc1sibm90ZSJdID0gcGFyc2Vfbm90ZShkYXRhLmdldCgibm90ZSIpKQogICAgICAg
ICAgICAgICAgICAgIGlmICJleHBpcmVzX2F0IiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAg
ICAgICB1cGRhdGVzWyJleHBpcmVzX2F0Il0gPSAiIiBpZiByb3dbImlzX2FkbWluIl0gZWxzZSBw
YXJzZV9leHBpcmVzX2F0KGRhdGEuZ2V0KCJleHBpcmVzX2F0IikpCiAgICAgICAgICAgICAgICAg
ICAgaWYgInN1Yl9tb2RlIiBpbiBkYXRhOgogICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVz
WyJzdWJfbW9kZSJdID0gcGFyc2Vfc3ViX21vZGUoZGF0YS5nZXQoInN1Yl9tb2RlIikpCiAgICAg
ICAgICAgICAgICAgICAgaWYgbm90IHVwZGF0ZXM6CiAgICAgICAgICAgICAgICAgICAgICAgIHJh
aXNlIFdlYlJlcXVlc3RFcnJvcig0MDAsICLor7foh7PlsJHmj5DkvpvkuIDkuKropoHkv67mlLnn
moTnlKjmiLflsZ7mgKfjgIIiKQogICAgICAgICAgICAgICAgICAgIGNvbGxlY3RfdXNhZ2UoY29u
biwgcmVuZGVyPUZhbHNlLCBlbmZvcmNlX3BvbGljeT1GYWxzZSkKICAgICAgICAgICAgICAgICAg
ICB1cGRhdGVzWyJ1cGRhdGVkX2F0Il0gPSBub3dfaXNvKCkKICAgICAgICAgICAgICAgICAgICBh
c3NpZ25tZW50cyA9ICIsICIuam9pbihmIntjb2x9PT8iIGZvciBjb2wgaW4gdXBkYXRlcykKICAg
ICAgICAgICAgICAgICAgICBjb25uLmV4ZWN1dGUoCiAgICAgICAgICAgICAgICAgICAgICAgIGYi
VVBEQVRFIHVzZXJzIFNFVCB7YXNzaWdubWVudHN9IFdIRVJFIGlkPT8iLAogICAgICAgICAgICAg
ICAgICAgICAgICAoKnVwZGF0ZXMudmFsdWVzKCksIHJvd1siaWQiXSksCiAgICAgICAgICAgICAg
ICAgICAgKQogICAgICAgICAgICAgICAgICAgIGNvbm4uY29tbWl0KCkKICAgICAgICAgICAgICAg
ICAgICB1cGRhdGVkID0gZ2V0X3VzZXIoY29ubiwgdXNlcm5hbWUpCiAgICAgICAgICAgICAgICAg
ICAgcmVjb3ZlcmVkID0gbWF5YmVfcmVjb3Zlcl91c2VyKGNvbm4sIHVwZGF0ZWQpCiAgICAgICAg
ICAgICAgICAgICAgaWYgcmVjb3ZlcmVkOgogICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9y
dW50aW1lKGNvbm4pCiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAg
ICAgICAgcG9saWN5X2NoYW5nZWQsIHJlbW92ZWRfcG9ydHMgPSBlbmZvcmNlX3VzZXJfcG9saWNp
ZXMoY29ubikKICAgICAgICAgICAgICAgICAgICAgICAgaWYgcG9saWN5X2NoYW5nZWQ6CiAgICAg
ICAgICAgICAgICAgICAgICAgICAgICBhcHBseV9ydW50aW1lKGNvbm4sIHJlbW92ZWRfcG9ydHM9
cmVtb3ZlZF9wb3J0cyBvciBOb25lKQogICAgICAgICAgICAgICAgICAgICAgICBlbGlmIGFueShr
IGluIHVwZGF0ZXMgZm9yIGsgaW4gKCJxdW90YV9ieXRlcyIsICJleHBpcmVzX2F0IiwgInN1Yl9t
b2RlIikpOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVuZGVyX3N1YnNjcmlwdGlvbnMo
Y29ubikKICAgICAgICAgICAgc2VsZi5fc2VuZF9qc29uKDIwMCwgeyJvayI6IFRydWV9KQogICAg
ICAgICAgICByZXR1cm4KCiAgICAgICAgbWF0Y2ggPSByZS5mdWxsbWF0Y2gociJhcGkvdXNlcnMv
KFteL10rKSIsIHJlc291cmNlKQogICAgICAgIGlmIG1hdGNoIGFuZCBzZWxmLmNvbW1hbmQgPT0g
IkRFTEVURSI6CiAgICAgICAgICAgIHNlbGYuX3JlcXVpcmVfd3JpdGVfaGVhZGVycygpCiAgICAg
ICAgICAgIHVzZXJuYW1lID0gdXJsbGliLnBhcnNlLnVucXVvdGUobWF0Y2guZ3JvdXAoMSkpCiAg
ICAgICAgICAgIHdpdGggc2VsZi5fYWRtaW5fY29ubmVjdGlvbih0b2tlbikgYXMgKGNvbm4sIF9h
ZG1pbik6CiAgICAgICAgICAgICAgICByb3cgPSBzZWxmLl93ZWJfdXNlcihjb25uLCB1c2VybmFt
ZSkKICAgICAgICAgICAgICAgIGlmIHJvd1siaXNfYWRtaW4iXToKICAgICAgICAgICAgICAgICAg
ICByYWlzZSBXZWJSZXF1ZXN0RXJyb3IoNDAzLCAi5LiN6IO95Yig6Zmk5b2T5YmN566h55CG5ZGY
44CCIikKICAgICAgICAgICAgICAgIHNlbGYuX3F1aWV0X2NhbGwoY21kX2RlbGV0ZSwgY29ubiwg
YXJncGFyc2UuTmFtZXNwYWNlKHVzZXJuYW1lPXVzZXJuYW1lLCB5ZXM9VHJ1ZSkpCiAgICAgICAg
ICAgIHNlbGYuX3NlbmRfanNvbigyMDAsIHsib2siOiBUcnVlfSkKICAgICAgICAgICAgcmV0dXJu
CgogICAgICAgIHJhaXNlIFdlYlJlcXVlc3RFcnJvcig0MDQsICLpobXpnaLmiJbmjqXlj6PkuI3l
rZjlnKjjgIIiKQoKICAgIGRlZiBfaGFuZGxlKHNlbGYpIC0+IE5vbmU6CiAgICAgICAgdHJ5Ogog
ICAgICAgICAgICBzZWxmLl9kaXNwYXRjaCgpCiAgICAgICAgZXhjZXB0IFdlYlJlcXVlc3RFcnJv
ciBhcyBleGM6CiAgICAgICAgICAgIHNlbGYuX2Vycm9yKGV4Yy5zdGF0dXMsIHN0cihleGMpKQog
ICAgICAgIGV4Y2VwdCBNYW5hZ2VyRXJyb3IgYXMgZXhjOgogICAgICAgICAgICBzZWxmLl9lcnJv
cig0MDAsIHN0cihleGMpKQogICAgICAgIGV4Y2VwdCAoT1NFcnJvciwgc3FsaXRlMy5FcnJvciwg
c3VicHJvY2Vzcy5TdWJwcm9jZXNzRXJyb3IpOgogICAgICAgICAgICBzZWxmLl9lcnJvcig1MDAs
ICLmnI3liqHlmajlpITnkIbor7fmsYLlpLHotKXjgILor7fmn6XnnIsgc2ItdXNlci13ZWIg5pyN
5Yqh5pel5b+X44CCIikKCiAgICBkb19HRVQgPSBfaGFuZGxlCiAgICBkb19QT1NUID0gX2hhbmRs
ZQogICAgZG9fUFVUID0gX2hhbmRsZQogICAgZG9fUEFUQ0ggPSBfaGFuZGxlCiAgICBkb19ERUxF
VEUgPSBfaGFuZGxlCgoKZGVmIGNyZWF0ZV93ZWJfc2VydmVyKHBvcnQ6IGludCA9IFdFQl9QT1JU
LCBob3N0OiBzdHIgPSBXRUJfSE9TVCkgLT4gU2JVc2VyV2ViU2VydmVyOgogICAgcmV0dXJuIFNi
VXNlcldlYlNlcnZlcigoaG9zdCwgcG9ydCksIEFkbWluV2ViSGFuZGxlcikKCgpkZWYgY21kX3dl
YihhcmdzOiBhcmdwYXJzZS5OYW1lc3BhY2UpIC0+IE5vbmU6CiAgICBpZiBub3QgMSA8PSBhcmdz
LnBvcnQgPD0gNjU1MzU6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKCLnvZHpobXmnI3liqHn
q6/lj6Plv4XpobvlnKggMS02NTUzNSDkuYvpl7TjgIIiKQogICAgaWYgbm90IEFETUlOX1BBR0Vf
UEFUSC5pc19maWxlKCk6CiAgICAgICAgcmFpc2UgTWFuYWdlckVycm9yKGYi566h55CG5ZGY6aG1
6Z2i5paH5Lu25LiN5a2Y5Zyo77yae0FETUlOX1BBR0VfUEFUSH0iKQogICAgd2l0aCBjb250ZXh0
bGliLmNsb3NpbmcoY29ubmVjdCgpKToKICAgICAgICBwYXNzCiAgICBzZXJ2ZXIgPSBjcmVhdGVf
d2ViX3NlcnZlcihhcmdzLnBvcnQpCiAgICBwcmludChmIueuoeeQhuWRmOe9kemhteacjeWKoeat
o+WcqOebkeWQrCB7V0VCX0hPU1R9OnthcmdzLnBvcnR9IiwgZmx1c2g9VHJ1ZSkKICAgIHRyeToK
ICAgICAgICBzZXJ2ZXIuc2VydmVfZm9yZXZlcihwb2xsX2ludGVydmFsPTAuNSkKICAgIGV4Y2Vw
dCBLZXlib2FyZEludGVycnVwdDoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAgICAgIHNl
cnZlci5zZXJ2ZXJfY2xvc2UoKQoKCmRlZiBidWlsZF9wYXJzZXIoKSAtPiBhcmdwYXJzZS5Bcmd1
bWVudFBhcnNlcjoKICAgIHBhcnNlciA9IGFyZ3BhcnNlLkFyZ3VtZW50UGFyc2VyKHByb2c9InNi
LXVzZXIiLCBkZXNjcmlwdGlvbj0ic2luZy1ib3ggSHlzdGVyaWEyL1RVSUMg5aSa55So5oi35LiO
5rWB6YeP566h55CGIikKICAgIHN1YiA9IHBhcnNlci5hZGRfc3VicGFyc2VycyhkZXN0PSJjb21t
YW5kIiwgcmVxdWlyZWQ9VHJ1ZSkKICAgIHN1Yi5hZGRfcGFyc2VyKCJpbml0IiwgaGVscD0i5Yid
5aeL5YyW5pWw5o2u5bqT5LiO6K6h5pWw6KeE5YiZIikKICAgIGFkZCA9IHN1Yi5hZGRfcGFyc2Vy
KCJhZGQiLCBoZWxwPSLliJvlu7rnlKjmiLfvvJvnrKzkuIDkuKrnlKjmiLfoh6rliqjmiJDkuLrn
rqHnkIblkZgiKQogICAgYWRkLmFkZF9hcmd1bWVudCgidXNlcm5hbWUiKQogICAgYWRkLmFkZF9h
cmd1bWVudCgicXVvdGFfZ2IiLCBoZWxwPSLmtYHph4/pop3luqbvvIzljZXkvY0gR0LvvJswIOih
qOekuuS4jemZkOmHjyIpCiAgICBzdWIuYWRkX3BhcnNlcigibGlzdCIsIGhlbHA9IuWIl+WHuuWF
qOmDqOeUqOaIt+WSjOaAu+a1gemHjyIpCiAgICBzaG93ID0gc3ViLmFkZF9wYXJzZXIoInNob3ci
LCBoZWxwPSLmn6XnnIvnlKjmiLfjgIHlr4bnoIHlkozorqLpmIUgVVJMIikKICAgIHNob3cuYWRk
X2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBxdW90YSA9IHN1Yi5hZGRfcGFyc2VyKCJxdW90YSIs
IGhlbHA9IuS/ruaUueeUqOaIt+a1gemHj+mineW6piIpCiAgICBxdW90YS5hZGRfYXJndW1lbnQo
InVzZXJuYW1lIikKICAgIHF1b3RhLmFkZF9hcmd1bWVudCgicXVvdGFfZ2IiKQogICAgcmVzZXQg
PSBzdWIuYWRkX3BhcnNlcigicmVzZXQiLCBoZWxwPSLmuIXpm7bnlKjmiLfntK/orqHmtYHph48i
KQogICAgcmVzZXQuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBlbmFibGUgPSBzdWIuYWRk
X3BhcnNlcigiZW5hYmxlIiwgaGVscD0i5ZCv55So55So5oi3IikKICAgIGVuYWJsZS5hZGRfYXJn
dW1lbnQoInVzZXJuYW1lIikKICAgIGRpc2FibGUgPSBzdWIuYWRkX3BhcnNlcigiZGlzYWJsZSIs
IGhlbHA9IuWBnOeUqOeUqOaItyIpCiAgICBkaXNhYmxlLmFkZF9hcmd1bWVudCgidXNlcm5hbWUi
KQogICAgZGVsZXRlID0gc3ViLmFkZF9wYXJzZXIoImRlbGV0ZSIsIGhlbHA9IuWIoOmZpOeUqOaI
tyIpCiAgICBkZWxldGUuYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICBkZWxldGUuYWRkX2Fy
Z3VtZW50KCItLXllcyIsIGFjdGlvbj0ic3RvcmVfdHJ1ZSIpCiAgICByb3RhdGVfdG9rZW4gPSBz
dWIuYWRkX3BhcnNlcigicm90YXRlLXRva2VuIiwgaGVscD0i6L2u5o2i6K6i6ZiFIFVSTCIpCiAg
ICByb3RhdGVfdG9rZW4uYWRkX2FyZ3VtZW50KCJ1c2VybmFtZSIpCiAgICByb3RhdGVfcGFzc3dv
cmQgPSBzdWIuYWRkX3BhcnNlcigicm90YXRlLXBhc3N3b3JkIiwgaGVscD0i6L2u5o2iIEh5c3Rl
cmlhMi9UVUlDIOWvhueggSIpCiAgICByb3RhdGVfcGFzc3dvcmQuYWRkX2FyZ3VtZW50KCJ1c2Vy
bmFtZSIpCiAgICBzdWIuYWRkX3BhcnNlcigiY29sbGVjdCIsIGhlbHA9YXJncGFyc2UuU1VQUFJF
U1MpCiAgICBzdWIuYWRkX3BhcnNlcigiY2xlYW51cCIsIGhlbHA9YXJncGFyc2UuU1VQUFJFU1Mp
CiAgICBzdWIuYWRkX3BhcnNlcigicmVuZGVyIiwgaGVscD0i6YeN5bu65YWo6YOo55So5oi36YWN
572uIikKICAgIHdlYiA9IHN1Yi5hZGRfcGFyc2VyKCJ3ZWIiLCBoZWxwPSLov5DooYzku4XpmZDm
nKzmnLrorr/pl67nmoTnrqHnkIblkZjnvZHpobXlkI7nq68iKQogICAgd2ViLmFkZF9hcmd1bWVu
dCgiLS1wb3J0IiwgdHlwZT1pbnQsIGRlZmF1bHQ9V0VCX1BPUlQpCiAgICByZXR1cm4gcGFyc2Vy
CgoKZGVmIG1haW4oKSAtPiBpbnQ6CiAgICBvcy51bWFzaygwbzA3NykKICAgIHBhcnNlciA9IGJ1
aWxkX3BhcnNlcigpCiAgICBhcmdzID0gcGFyc2VyLnBhcnNlX2FyZ3MoKQogICAgdHJ5OgogICAg
ICAgIGlmIGFyZ3MuY29tbWFuZCA9PSAid2ViIjoKICAgICAgICAgICAgY21kX3dlYihhcmdzKQog
ICAgICAgICAgICByZXR1cm4gMAogICAgICAgIHdpdGggcHJvY2Vzc19sb2NrKCk6CiAgICAgICAg
ICAgIHdpdGggY29ubmVjdCgpIGFzIGNvbm46CiAgICAgICAgICAgICAgICBoYW5kbGVycyA9IHsK
ICAgICAgICAgICAgICAgICAgICAiaW5pdCI6IGNtZF9pbml0LAogICAgICAgICAgICAgICAgICAg
ICJhZGQiOiBjbWRfYWRkLAogICAgICAgICAgICAgICAgICAgICJsaXN0IjogY21kX2xpc3QsCiAg
ICAgICAgICAgICAgICAgICAgInNob3ciOiBjbWRfc2hvdywKICAgICAgICAgICAgICAgICAgICAi
cXVvdGEiOiBjbWRfcXVvdGEsCiAgICAgICAgICAgICAgICAgICAgInJlc2V0IjogY21kX3Jlc2V0
LAogICAgICAgICAgICAgICAgICAgICJlbmFibGUiOiBsYW1iZGEgYywgYTogY21kX3RvZ2dsZShj
LCBhLCBUcnVlKSwKICAgICAgICAgICAgICAgICAgICAiZGlzYWJsZSI6IGxhbWJkYSBjLCBhOiBj
bWRfdG9nZ2xlKGMsIGEsIEZhbHNlKSwKICAgICAgICAgICAgICAgICAgICAiZGVsZXRlIjogY21k
X2RlbGV0ZSwKICAgICAgICAgICAgICAgICAgICAicm90YXRlLXRva2VuIjogbGFtYmRhIGMsIGE6
IGNtZF9yb3RhdGUoYywgYSwgInRva2VuIiksCiAgICAgICAgICAgICAgICAgICAgInJvdGF0ZS1w
YXNzd29yZCI6IGxhbWJkYSBjLCBhOiBjbWRfcm90YXRlKGMsIGEsICJwYXNzd29yZCIpLAogICAg
ICAgICAgICAgICAgICAgICJjb2xsZWN0IjogY21kX2NvbGxlY3QsCiAgICAgICAgICAgICAgICAg
ICAgImNsZWFudXAiOiBjbWRfY2xlYW51cCwKICAgICAgICAgICAgICAgICAgICAicmVuZGVyIjog
Y21kX3JlbmRlciwKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGhhbmRsZXJzW2Fy
Z3MuY29tbWFuZF0oY29ubiwgYXJncykKICAgICAgICByZXR1cm4gMAogICAgZXhjZXB0IChNYW5h
Z2VyRXJyb3IsIE9TRXJyb3IsIHNxbGl0ZTMuRXJyb3IsIHN1YnByb2Nlc3MuU3VicHJvY2Vzc0Vy
cm9yKSBhcyBleGM6CiAgICAgICAgcHJpbnQoZiLplJnor6/vvJp7ZXhjfSIsIGZpbGU9c3lzLnN0
ZGVycikKICAgICAgICByZXR1cm4gMQoKCmlmIF9fbmFtZV9fID09ICJfX21haW5fXyI6CiAgICBy
YWlzZSBTeXN0ZW1FeGl0KG1haW4oKSkK
SB_USER_MANAGER_B64
  python3 -c 'import base64, pathlib, sys; pathlib.Path(sys.argv[1]).write_bytes(base64.b64decode(sys.stdin.buffer.read()))' "${WORK_DIR}/admin-page.html" << 'SB_USER_ADMIN_PAGE_B64'
PCFkb2N0eXBlIGh0bWw+CjxodG1sIGxhbmc9InpoLUNOIj4KPGhlYWQ+CiAgPG1ldGEgY2hhcnNl
dD0idXRmLTgiPgogIDxtZXRhIG5hbWU9InZpZXdwb3J0IiBjb250ZW50PSJ3aWR0aD1kZXZpY2Ut
d2lkdGgsaW5pdGlhbC1zY2FsZT0xIj4KICA8bWV0YSBuYW1lPSJyZWZlcnJlciIgY29udGVudD0i
bm8tcmVmZXJyZXIiPgogIDx0aXRsZT7mtYHph4/nrqHnkIbmjqfliLblj7A8L3RpdGxlPgogIDxz
dHlsZT4KICAgIDpyb290IHsKICAgICAgLS1iZzogI2Y2ZjZmMzsKICAgICAgLS1zdXJmYWNlOiAj
ZmZmZmZmOwogICAgICAtLXN1cmZhY2UtMjogI2YwZjBlYzsKICAgICAgLS10ZXh0OiAjMTgxODFi
OwogICAgICAtLW11dGVkOiAjNzE3MTdhOwogICAgICAtLWxpbmU6ICNlNGU0ZTA7CiAgICAgIC0t
aW5rOiAjMTgxODFiOwogICAgICAtLWluay1mZzogI2ZmZmZmZjsKICAgICAgLS1nb29kOiAjMDU5
NjY5OwogICAgICAtLWdvb2Qtc29mdDogI2U4ZjhmMTsKICAgICAgLS13YXJuOiAjYzI2ZDA2Owog
ICAgICAtLXdhcm4tc29mdDogI2ZlZjRlNjsKICAgICAgLS1kYW5nZXI6ICNkYzI2MjY7CiAgICAg
IC0tZGFuZ2VyLXNvZnQ6ICNmZWVjZWM7CiAgICAgIC0tYWNjZW50OiAjMGY3NjZlOwogICAgICAt
LWFjY2VudC1zb2Z0OiAjZTZmNGYxOwogICAgICAtLXNoYWRvdy1zbTogMCAycHggMTBweCByZ2Jh
KDAsMCwwLC4wNCk7CiAgICAgIC0tc2hhZG93LW1kOiAwIDhweCAyNHB4IHJnYmEoMCwwLDAsLjA2
KTsKICAgICAgLS1zaGFkb3ctbGc6IDAgMjRweCA2NHB4IHJnYmEoMCwwLDAsLjE4KTsKICAgIH0K
ICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0gewogICAgICAtLWJnOiAjMTExMTEzOwogICAgICAtLXN1
cmZhY2U6ICMxODE4MWI7CiAgICAgIC0tc3VyZmFjZS0yOiAjMjIyMjI2OwogICAgICAtLXRleHQ6
ICNmNGY0ZjU7CiAgICAgIC0tbXV0ZWQ6ICNhMWExYWE7CiAgICAgIC0tbGluZTogIzJjMmMzMTsK
ICAgICAgLS1pbms6ICNmNGY0ZjU7CiAgICAgIC0taW5rLWZnOiAjMTExMTEzOwogICAgICAtLWdv
b2Q6ICMzNGQzOTk7CiAgICAgIC0tZ29vZC1zb2Z0OiAjMTAyYTIxOwogICAgICAtLXdhcm46ICNm
YmJmMjQ7CiAgICAgIC0td2Fybi1zb2Z0OiAjMmUyMjBlOwogICAgICAtLWRhbmdlcjogI2Y4NzE3
MTsKICAgICAgLS1kYW5nZXItc29mdDogIzMxMTYxODsKICAgICAgLS1hY2NlbnQ6ICMyZGQ0YmY7
CiAgICAgIC0tYWNjZW50LXNvZnQ6ICMxMjJkMmE7CiAgICAgIC0tc2hhZG93LXNtOiAwIDJweCAx
MHB4IHJnYmEoMCwwLDAsLjIyKTsKICAgICAgLS1zaGFkb3ctbWQ6IDAgMTBweCAyOHB4IHJnYmEo
MCwwLDAsLjMyKTsKICAgICAgLS1zaGFkb3ctbGc6IDAgMjRweCA2NHB4IHJnYmEoMCwwLDAsLjU1
KTsKICAgIH0KICAgICogeyBib3gtc2l6aW5nOiBib3JkZXItYm94OyB9CiAgICA6OnNlbGVjdGlv
biB7IGJhY2tncm91bmQ6IHZhcigtLWFjY2VudC1zb2Z0KTsgY29sb3I6IHZhcigtLWFjY2VudCk7
IH0KICAgIGJvZHkgewogICAgICBtYXJnaW46IDA7CiAgICAgIG1pbi13aWR0aDogMzIwcHg7CiAg
ICAgIGJhY2tncm91bmQ6IHZhcigtLWJnKTsKICAgICAgY29sb3I6IHZhcigtLXRleHQpOwogICAg
ICBmb250LWZhbWlseTogLWFwcGxlLXN5c3RlbSwgQmxpbmtNYWNTeXN0ZW1Gb250LCAiU2Vnb2Ug
VUkiLCAiUGluZ0ZhbmcgU0MiLCAiTWljcm9zb2Z0IFlhSGVpIiwgc3lzdGVtLXVpLCBzYW5zLXNl
cmlmOwogICAgICBmb250LXNpemU6IDE0cHg7CiAgICAgIGxpbmUtaGVpZ2h0OiAxLjU7CiAgICAg
IC13ZWJraXQtZm9udC1zbW9vdGhpbmc6IGFudGlhbGlhc2VkOwogICAgfQogICAgYnV0dG9uLCBp
bnB1dCwgc2VsZWN0IHsgZm9udDogaW5oZXJpdDsgfQogICAgYnV0dG9uIHsgY3Vyc29yOiBwb2lu
dGVyOyB9CiAgICBidXR0b246ZGlzYWJsZWQgeyBvcGFjaXR5OiAuNDU7IGN1cnNvcjogbm90LWFs
bG93ZWQ7IH0KICAgIC5zaGVsbCB7IG1heC13aWR0aDogMTE4MHB4OyBtYXJnaW46IDAgYXV0bzsg
cGFkZGluZzogMjBweCAyNHB4IDU2cHg7IH0KCiAgICAvKiBUb3BiYXIgJiBGbG9hdGluZyBQaWxs
IE5hdiAqLwogICAgLnRvcGJhciB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7CiAgICAgIGdyaWQtdGVt
cGxhdGUtY29sdW1uczogMWZyIGF1dG8gMWZyOwogICAgICBhbGlnbi1pdGVtczogY2VudGVyOwog
ICAgICBnYXA6IDE2cHg7CiAgICAgIG1hcmdpbi1ib3R0b206IDIycHg7CiAgICB9CiAgICAuYnJh
bmQgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6IDEwcHg7IG1pbi13
aWR0aDogMDsgfQogICAgLmJyYW5kLWRvdCB7CiAgICAgIHdpZHRoOiAxMHB4OyBoZWlnaHQ6IDEw
cHg7IGJvcmRlci1yYWRpdXM6IDUwJTsgZmxleDogMCAwIGF1dG87CiAgICAgIGJhY2tncm91bmQ6
IHZhcigtLWdvb2QpOyBib3gtc2hhZG93OiAwIDAgMCA0cHggdmFyKC0tZ29vZC1zb2Z0KTsKICAg
IH0KICAgIC5icmFuZC1kb3QuZXJyb3IgeyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXIpOyBib3gt
c2hhZG93OiAwIDAgMCA0cHggdmFyKC0tZGFuZ2VyLXNvZnQpOyB9CiAgICAuYnJhbmQtdGl0bGUg
eyBmb250LXdlaWdodDogNzAwOyBmb250LXNpemU6IDE2cHg7IGxldHRlci1zcGFjaW5nOiAtMC4w
MmVtOyBsaW5lLWhlaWdodDogMS4yOyB9CiAgICAuYnJhbmQtc3ViIHsgZm9udC1zaXplOiAxMXB4
OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB3aGl0ZS1zcGFjZTogbm93cmFwOyBvdmVyZmxvdzogaGlk
ZGVuOyB0ZXh0LW92ZXJmbG93OiBlbGxpcHNpczsgfQogICAgLnBpbGwtbmF2IHsKICAgICAgZGlz
cGxheTogaW5saW5lLWZsZXg7IHBhZGRpbmc6IDRweDsgYm9yZGVyLXJhZGl1czogOTlweDsKICAg
ICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxp
bmUpOwogICAgICBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctc20pOwogICAgfQogICAgLnBpbGwt
dGFiIHsKICAgICAgYm9yZGVyOiAwOyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6IHZh
cigtLW11dGVkKTsKICAgICAgcGFkZGluZzogN3B4IDE2cHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7
IGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6IDUwMDsKICAgICAgdHJhbnNpdGlvbjogYmFj
a2dyb3VuZCAuMTVzLCBjb2xvciAuMTVzOyB3aGl0ZS1zcGFjZTogbm93cmFwOwogICAgfQogICAg
LnBpbGwtdGFiOmhvdmVyOm5vdCguYWN0aXZlKSB7IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAg
LnBpbGwtdGFiLmFjdGl2ZSB7IGJhY2tncm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2YXIoLS1p
bmstZmcpOyB9CiAgICAudG9wLXJpZ2h0IHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNl
bnRlcjsganVzdGlmeS1jb250ZW50OiBmbGV4LWVuZDsgZ2FwOiA4cHg7IH0KCiAgICAvKiBCdXR0
b25zICYgSW5wdXRzICovCiAgICAuYnRuIHsKICAgICAgZGlzcGxheTogaW5saW5lLWZsZXg7IGFs
aWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogY2VudGVyOyBnYXA6IDZweDsKICAg
ICAgaGVpZ2h0OiAzNXB4OyBwYWRkaW5nOiAwIDEzcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7CiAg
ICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJm
YWNlKTsgY29sb3I6IHZhcigtLXRleHQpOwogICAgICBmb250LXNpemU6IDEzcHg7IGZvbnQtd2Vp
Z2h0OiA1MDA7IHdoaXRlLXNwYWNlOiBub3dyYXA7CiAgICAgIHRyYW5zaXRpb246IGJhY2tncm91
bmQgLjE1cywgYm9yZGVyLWNvbG9yIC4xNXMsIHRyYW5zZm9ybSAuMTJzOwogICAgfQogICAgLmJ0
bjpob3Zlcjpub3QoOmRpc2FibGVkKSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IH0K
ICAgIC5idG46YWN0aXZlOm5vdCg6ZGlzYWJsZWQpIHsgdHJhbnNmb3JtOiB0cmFuc2xhdGVZKDFw
eCk7IH0KICAgIC5idG4ucHJpbWFyeSB7IGJhY2tncm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2
YXIoLS1pbmstZmcpOyBib3JkZXItY29sb3I6IHZhcigtLWluayk7IH0KICAgIC5idG4ucHJpbWFy
eTpob3Zlcjpub3QoOmRpc2FibGVkKSB7IG9wYWNpdHk6IC45OyBiYWNrZ3JvdW5kOiB2YXIoLS1p
bmspOyB9CiAgICAuYnRuLmRhbmdlciB7IGNvbG9yOiB2YXIoLS1kYW5nZXIpOyBib3JkZXItY29s
b3I6IHZhcigtLWxpbmUpOyB9CiAgICAuYnRuLmRhbmdlcjpob3Zlcjpub3QoOmRpc2FibGVkKSB7
IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0KTsgYm9yZGVyLWNvbG9yOiB2YXIoLS1kYW5n
ZXIpOyB9CiAgICAuYnRuLnNtIHsgaGVpZ2h0OiAyOXB4OyBwYWRkaW5nOiAwIDEwcHg7IGZvbnQt
c2l6ZTogMTJweDsgYm9yZGVyLXJhZGl1czogOHB4OyB9CiAgICAuYnRuLmxpbmstYnRuIHsKICAg
ICAgaGVpZ2h0OiBhdXRvOyBwYWRkaW5nOiAycHggOHB4OyBib3JkZXItcmFkaXVzOiA3cHg7IGZv
bnQtc2l6ZTogMTFweDsKICAgICAgY29sb3I6IHZhcigtLWFjY2VudCk7IGJhY2tncm91bmQ6IHZh
cigtLWFjY2VudC1zb2Z0KTsgYm9yZGVyLWNvbG9yOiB0cmFuc3BhcmVudDsKICAgIH0KICAgIC5i
dG4ubGluay1idG46aG92ZXI6bm90KDpkaXNhYmxlZCkgeyBmaWx0ZXI6IGJyaWdodG5lc3MoLjk2
KTsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50LXNvZnQpOyB9CgogICAgLmlucHV0IHsKICAgICAg
d2lkdGg6IDEwMCU7IGhlaWdodDogMzZweDsgcGFkZGluZzogMCAxMXB4OyBib3JkZXItcmFkaXVz
OiA5cHg7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2
YXIoLS1iZyk7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBvdXRs
aW5lOiBub25lOyB0cmFuc2l0aW9uOiBib3JkZXItY29sb3IgLjE1cywgYm94LXNoYWRvdyAuMTVz
OwogICAgfQogICAgLmlucHV0OmZvY3VzIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1hY2NlbnQpOyBi
b3gtc2hhZG93OiAwIDAgMCAzcHggdmFyKC0tYWNjZW50LXNvZnQpOyB9CiAgICAuaW5wdXQtcm93
IHsgZGlzcGxheTogZmxleDsgZ2FwOiA4cHg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IH0KICAgIC5p
bnB1dC1yb3cgLmlucHV0IHsgZmxleDogMSAxIGF1dG87IH0KCiAgICAvKiBBbGVydHMgJiBCYWRn
ZXMgKi8KICAgIC5lcnJvci1wYW5lbCB7CiAgICAgIGRpc3BsYXk6IG5vbmU7IHBhZGRpbmc6IDEx
cHggMTVweDsgbWFyZ2luLWJvdHRvbTogMTZweDsgYm9yZGVyLXJhZGl1czogMTJweDsKICAgICAg
Ym9yZGVyOiAxcHggc29saWQgdmFyKC0tZGFuZ2VyKTsgY29sb3I6IHZhcigtLWRhbmdlcik7IGJh
Y2tncm91bmQ6IHZhcigtLWRhbmdlci1zb2Z0KTsKICAgICAgZm9udC1zaXplOiAxM3B4OyBmb250
LXdlaWdodDogNTAwOwogICAgfQogICAgLmJhZGdlIHsKICAgICAgZGlzcGxheTogaW5saW5lLWZs
ZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OwogICAgICBwYWRkaW5nOiAzcHggOXB4
OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2VpZ2h0OiA2MDA7
CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS1tdXRlZCk7
IHdoaXRlLXNwYWNlOiBub3dyYXA7CiAgICB9CiAgICAuYmFkZ2UuZ29vZCB7IGJhY2tncm91bmQ6
IHZhcigtLWdvb2Qtc29mdCk7IGNvbG9yOiB2YXIoLS1nb29kKTsgfQogICAgLmJhZGdlLndhcm4g
eyBiYWNrZ3JvdW5kOiB2YXIoLS13YXJuLXNvZnQpOyBjb2xvcjogdmFyKC0td2Fybik7IH0KICAg
IC5iYWRnZS5kYW5nZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1kYW5nZXItc29mdCk7IGNvbG9yOiB2
YXIoLS1kYW5nZXIpOyB9CiAgICAuYmFkZ2UuYWNjZW50IHsgYmFja2dyb3VuZDogdmFyKC0tYWNj
ZW50LXNvZnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgfQogICAgLm5ldC1iYWRnZSB7CiAgICAg
IGRpc3BsYXk6IGlubGluZS1mbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOwogICAgICBwYWRkaW5n
OiAzcHggOXB4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBmb250LXNpemU6IDExcHg7IGZvbnQtd2Vp
Z2h0OiA2NTA7CiAgICAgIGxldHRlci1zcGFjaW5nOiAwLjAxZW07IHdoaXRlLXNwYWNlOiBub3dy
YXA7CiAgICB9CiAgICAubmV0LXY2IHsgYmFja2dyb3VuZDogI2RjZmNlNzsgY29sb3I6ICMwNDc4
NTc7IH0KICAgIC5uZXQtdjQgeyBiYWNrZ3JvdW5kOiAjZmVmM2M3OyBjb2xvcjogI2I0NTMwOTsg
fQogICAgLm5ldC1kdWFsIHsgYmFja2dyb3VuZDogI2RiZWFmZTsgY29sb3I6ICMxZDRlZDg7IH0K
ICAgIC5uZXQtaWRsZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IGZvbnQtd2VpZ2h0OiA1MDA7IH0KICAgIFtkYXRhLXRoZW1lPSJkYXJrIl0gLm5l
dC12NiB7IGJhY2tncm91bmQ6ICMwZjJmMjI7IGNvbG9yOiAjMzRkMzk5OyB9CiAgICBbZGF0YS10
aGVtZT0iZGFyayJdIC5uZXQtdjQgeyBiYWNrZ3JvdW5kOiAjMzYyNTBiOyBjb2xvcjogI2ZiYmYy
NDsgfQogICAgW2RhdGEtdGhlbWU9ImRhcmsiXSAubmV0LWR1YWwgeyBiYWNrZ3JvdW5kOiAjMTcy
ODRhOyBjb2xvcjogIzYwYTVmYTsgfQoKICAgIC8qIFZpZXdzICovCiAgICAudmlldyB7IGRpc3Bs
YXk6IG5vbmU7IH0KICAgIC52aWV3LmFjdGl2ZSB7IGRpc3BsYXk6IGJsb2NrOyB9CgogICAgLyog
MngyIE92ZXJ2aWV3IEdyaWQgKi8KICAgIC5vdmVydmlldy1ncmlkIHsKICAgICAgZGlzcGxheTog
Z3JpZDsKICAgICAgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMiwgbWlubWF4KDAsIDFm
cikpOwogICAgICBncmlkLWF1dG8tcm93czogMWZyOwogICAgICBnYXA6IDE2cHg7CiAgICAgIG1h
cmdpbi1ib3R0b206IDI0cHg7CiAgICB9CiAgICAub3YtY2FyZCB7CiAgICAgIGJhY2tncm91bmQ6
IHZhcigtLXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJh
ZGl1czogMTZweDsKICAgICAgcGFkZGluZzogMThweCAyMHB4OyBkaXNwbGF5OiBmbGV4OyBmbGV4
LWRpcmVjdGlvbjogY29sdW1uOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47CiAgICAg
IG1pbi1oZWlnaHQ6IDE4MnB4OyBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctc20pOwogICAgfQog
ICAgLnYtbGFiZWwgewogICAgICBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRlZCk7
CiAgICAgIGRpc3BsYXk6IGZsZXg7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgYWxp
Z24taXRlbXM6IGNlbnRlcjsgZ2FwOiA4cHg7CiAgICB9CiAgICAudi1iaWcgewogICAgICBmb250
LXNpemU6IDI4cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IGxldHRlci1zcGFjaW5nOiAtMC4wM2VtOwog
ICAgICBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyBtYXJnaW46IDRweCAwIDRw
eDsgbGluZS1oZWlnaHQ6IDEuMjsKICAgIH0KICAgIC52LWJpZyAudi11bml0IHsgZm9udC1zaXpl
OiAxNHB4OyBmb250LXdlaWdodDogNTAwOyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBtYXJnaW4tbGVm
dDogNHB4OyB9CiAgICAudi1zdWIgeyBmb250LXNpemU6IDEycHg7IGNvbG9yOiB2YXIoLS1tdXRl
ZCk7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IH0KICAgIC50cmFjayB7IGhl
aWdodDogN3B4OyBib3JkZXItcmFkaXVzOiA5OXB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNl
LTIpOyBvdmVyZmxvdzogaGlkZGVuOyBtYXJnaW46IDEwcHggMCA4cHg7IH0KICAgIC5iYXIgeyBo
ZWlnaHQ6IDEwMCU7IGJvcmRlci1yYWRpdXM6IGluaGVyaXQ7IGJhY2tncm91bmQ6IHZhcigtLWFj
Y2VudCk7IHRyYW5zaXRpb246IHdpZHRoIC4yNXMgZWFzZTsgfQogICAgLmJhci53YXJuIHsgYmFj
a2dyb3VuZDogdmFyKC0td2Fybik7IH0KICAgIC5iYXIuZGFuZ2VyIHsgYmFja2dyb3VuZDogdmFy
KC0tZGFuZ2VyKTsgfQoKICAgIC8qIDMwLWRheSBIaXN0b3J5IENoYXJ0ICovCiAgICAuaGlzdC1o
ZWFkLXJpZ2h0IHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNlbnRlcjsgZ2FwOiA2cHg7
IG1pbi13aWR0aDogMDsgfQogICAgLmhpc3Qtc2VsZWN0IHsKICAgICAgaGVpZ2h0OiAyNXB4OyBt
YXgtd2lkdGg6IDE0OHB4OyBwYWRkaW5nOiAwIDdweDsgYm9yZGVyLXJhZGl1czogN3B4OwogICAg
ICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYmFja2dyb3VuZDogdmFyKC0tYmcpOyBj
b2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGZvbnQtc2l6ZTogMTFweDsgb3V0bGluZTogbm9uZTsK
ICAgIH0KICAgIC5oaXN0LXNlbGVjdDpmb2N1cyB7IGJvcmRlci1jb2xvcjogdmFyKC0tYWNjZW50
KTsgfQogICAgLmhpc3Qtd3JhcCB7IHBvc2l0aW9uOiByZWxhdGl2ZTsgbWFyZ2luLXRvcDogNnB4
OyB9CiAgICAuaGlzdC1zdmcgeyBkaXNwbGF5OiBibG9jazsgd2lkdGg6IDEwMCU7IGhlaWdodDog
MTEycHg7IG92ZXJmbG93OiB2aXNpYmxlOyB9CiAgICAuaGlzdC1iYXIgeyBmaWxsOiB2YXIoLS1p
bmspOyBvcGFjaXR5OiAuNzI7IHRyYW5zaXRpb246IG9wYWNpdHkgLjEycywgZmlsbCAuMTJzOyB9
CiAgICAuaGlzdC1iYXIuemVybyB7IGZpbGw6IHZhcigtLWxpbmUpOyBvcGFjaXR5OiAuODsgfQog
ICAgLmhpc3QtYmFyLmFjdGl2ZSB7IGZpbGw6IHZhcigtLWFjY2VudCk7IG9wYWNpdHk6IDE7IH0K
ICAgIC5oaXN0LWhpdCB7IGZpbGw6IHRyYW5zcGFyZW50OyBjdXJzb3I6IHBvaW50ZXI7IH0KICAg
IC5oaXN0LXRvb2x0aXAgewogICAgICBwb3NpdGlvbjogYWJzb2x1dGU7IHRvcDogNHB4OyB6LWlu
ZGV4OiAxMDsgcG9pbnRlci1ldmVudHM6IG5vbmU7CiAgICAgIHBhZGRpbmc6IDdweCAxMHB4OyBi
b3JkZXItcmFkaXVzOiA5cHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2
YXIoLS1pbmstZmcpOyBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbWQpOwogICAgICBmb250LXNp
emU6IDExcHg7IGxpbmUtaGVpZ2h0OiAxLjQ1OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxh
ci1udW1zOwogICAgICB3aGl0ZS1zcGFjZTogbm93cmFwOyBkaXNwbGF5OiBub25lOwogICAgfQog
ICAgLmhpc3QtdG9vbHRpcC5zaG93IHsgZGlzcGxheTogYmxvY2s7IH0KCiAgICAvKiBTZXJ2ZXIg
TW9udGhseSBRdW90YSBEb251dCBDYXJkICovCiAgICAucXVvdGEtYm9keSB7CiAgICAgIGRpc3Bs
YXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogMjJweDsgbWFyZ2luLXRvcDogMTBw
eDsgZmxleDogMSAxIGF1dG87CiAgICB9CiAgICAuZG9udXQtd3JhcCB7CiAgICAgIHBvc2l0aW9u
OiByZWxhdGl2ZTsgd2lkdGg6IDExOHB4OyBoZWlnaHQ6IDExOHB4OyBmbGV4OiAwIDAgMTE4cHg7
CiAgICAgIGRpc3BsYXk6IGdyaWQ7IHBsYWNlLWl0ZW1zOiBjZW50ZXI7CiAgICB9CiAgICAuZG9u
dXQtc3ZnIHsgd2lkdGg6IDExOHB4OyBoZWlnaHQ6IDExOHB4OyBkaXNwbGF5OiBibG9jazsgfQog
ICAgLmRvbnV0LXRyYWNrIHsgZmlsbDogbm9uZTsgc3Ryb2tlOiB2YXIoLS1zdXJmYWNlLTIpOyBz
dHJva2Utd2lkdGg6IDExOyB9CiAgICAuZG9udXQtYXJjIHsKICAgICAgZmlsbDogbm9uZTsgc3Ry
b2tlOiB2YXIoLS1hY2NlbnQpOyBzdHJva2Utd2lkdGg6IDExOyBzdHJva2UtbGluZWNhcDogcm91
bmQ7CiAgICAgIHRyYW5zaXRpb246IHN0cm9rZS1kYXNob2Zmc2V0IC4zNXMgZWFzZSwgc3Ryb2tl
IC4ycyBlYXNlLCBvcGFjaXR5IC4ycyBlYXNlOwogICAgfQogICAgLmRvbnV0LWFyYy53YXJuIHsg
c3Ryb2tlOiB2YXIoLS13YXJuKTsgfQogICAgLmRvbnV0LWFyYy5kYW5nZXIgeyBzdHJva2U6IHZh
cigtLWRhbmdlcik7IH0KICAgIC5kb251dC1jZW50ZXIgewogICAgICBwb3NpdGlvbjogYWJzb2x1
dGU7IGluc2V0OiAwOyBkaXNwbGF5OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOwogICAg
ICBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IGNlbnRlcjsgdGV4dC1hbGln
bjogY2VudGVyOyBwb2ludGVyLWV2ZW50czogbm9uZTsKICAgIH0KICAgIC5kb251dC1wY3Qgewog
ICAgICBmb250LXNpemU6IDIwcHg7IGZvbnQtd2VpZ2h0OiA3NTA7IGxldHRlci1zcGFjaW5nOiAt
MC4wM2VtOyBsaW5lLWhlaWdodDogMS4xNTsKICAgICAgZm9udC12YXJpYW50LW51bWVyaWM6IHRh
YnVsYXItbnVtczsgY29sb3I6IHZhcigtLXRleHQpOwogICAgfQogICAgLmRvbnV0LXN1YiB7IGZv
bnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLXRvcDogMnB4OyB9CiAg
ICAucXVvdGEta3YgewogICAgICBmbGV4OiAxIDEgYXV0bzsgbWluLXdpZHRoOiAwOyBkaXNwbGF5
OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDhweDsKICAgIH0KICAgIC5xdW90
YS1yb3cgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogYmFzZWxpbmU7IGp1c3Rp
ZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAxMHB4OwogICAgICBmb250LXNpemU6IDEy
cHg7CiAgICB9CiAgICAucXVvdGEtcm93IHNwYW4geyBjb2xvcjogdmFyKC0tbXV0ZWQpOyB3aGl0
ZS1zcGFjZTogbm93cmFwOyB9CiAgICAucXVvdGEtcm93IHN0cm9uZyB7CiAgICAgIGZvbnQtd2Vp
Z2h0OiA2NTA7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IHRleHQtYWxpZ246
IHJpZ2h0OwogICAgICBjb2xvcjogdmFyKC0tdGV4dCk7IHdoaXRlLXNwYWNlOiBub3dyYXA7CiAg
ICB9CiAgICAucXVvdGEtcm93IHN0cm9uZy5nb29kIHsgY29sb3I6IHZhcigtLWdvb2QpOyB9CiAg
ICAucXVvdGEtcm93IHN0cm9uZy5kYW5nZXIgeyBjb2xvcjogdmFyKC0tZGFuZ2VyKTsgfQoKICAg
IC8qIFN5c3RlbSBIZWFsdGggR3JpZCAqLwogICAgLnN5cy1ncmlkIHsgZGlzcGxheTogZ3JpZDsg
Z3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMywgMWZyKTsgZ2FwOiAxMHB4OyBtYXJnaW46
IDEwcHggMDsgfQogICAgLnN5cy1waWxsIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsg
Ym9yZGVyLXJhZGl1czogMTBweDsgcGFkZGluZzogMTBweCAxMnB4OyB9CiAgICAuc3lzLXBpbGwg
c3BhbiB7IGRpc3BsYXk6IGJsb2NrOyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIoLS1tdXRl
ZCk7IH0KICAgIC5zeXMtcGlsbCBzdHJvbmcgeyBmb250LXNpemU6IDE1cHg7IGZvbnQtdmFyaWFu
dC1udW1lcmljOiB0YWJ1bGFyLW51bXM7IGRpc3BsYXk6IGJsb2NrOyBtYXJnaW4tdG9wOiAycHg7
IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLnN5cy1taW5pIHsgaGVpZ2h0OiA0cHg7IGJvcmRl
ci1yYWRpdXM6IDk5cHg7IGJhY2tncm91bmQ6IHZhcigtLWxpbmUpOyBvdmVyZmxvdzogaGlkZGVu
OyBtYXJnaW4tdG9wOiA4cHg7IH0KICAgIC5zeXMtbWluaSBpIHsgZGlzcGxheTogYmxvY2s7IGhl
aWdodDogMTAwJTsgYmFja2dyb3VuZDogdmFyKC0tYWNjZW50KTsgYm9yZGVyLXJhZGl1czogaW5o
ZXJpdDsgdHJhbnNpdGlvbjogd2lkdGggLjI1cyBlYXNlOyB9CiAgICAuc3lzLW1pbmkgaS53YXJu
IHsgYmFja2dyb3VuZDogdmFyKC0td2Fybik7IH0KICAgIC5zeXMtbWluaSBpLmRhbmdlciB7IGJh
Y2tncm91bmQ6IHZhcigtLWRhbmdlcik7IH0KCiAgICAvKiBVc2VycyBTZWN0aW9uICovCiAgICAu
c2VjLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0
aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47CiAgICAgIGdhcDogMTJweDsgZmxleC13cmFwOiB3
cmFwOyBtYXJnaW46IDI0cHggMCAxNHB4OwogICAgfQogICAgLnNlYy1oZWFkIGgyIHsgbWFyZ2lu
OiAwOyBmb250LXNpemU6IDE3cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IH0KICAgIC5zZWMtYWN0aW9u
cyB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogMTBweDsgZmxleC13
cmFwOiB3cmFwOyB9CiAgICAuc2VnIHsKICAgICAgZGlzcGxheTogaW5saW5lLWZsZXg7IHBhZGRp
bmc6IDNweDsgYm9yZGVyLXJhZGl1czogMTBweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3Vy
ZmFjZS0yKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAgICAuc2VnIGJ1
dHRvbiB7CiAgICAgIGJvcmRlcjogMDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2
YXIoLS1tdXRlZCk7CiAgICAgIHBhZGRpbmc6IDRweCAxMXB4OyBib3JkZXItcmFkaXVzOiA3cHg7
IGZvbnQtc2l6ZTogMTJweDsgZm9udC13ZWlnaHQ6IDUwMDsKICAgICAgdHJhbnNpdGlvbjogYmFj
a2dyb3VuZCAuMTVzLCBjb2xvciAuMTVzOwogICAgfQogICAgLnNlZyBidXR0b24uYWN0aXZlIHsg
YmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2YXIoLS10ZXh0KTsgYm94LXNoYWRv
dzogMCAxcHggM3B4IHJnYmEoMCwwLDAsLjA2KTsgfQoKICAgIC8qIFVzZXIgQ2FyZHMgKi8KICAg
IC51c2VyLWNhcmRzIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBl
YXQoMiwgbWlubWF4KDAsIDFmcikpOyBnYXA6IDE2cHg7IH0KICAgIC51LWNhcmQgewogICAgICBi
YWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7
IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAgICAgIHBhZGRpbmc6IDE4cHggMjBweDsgZGlzcGxheTog
ZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiAxM3B4OwogICAgICBib3gtc2hhZG93
OiB2YXIoLS1zaGFkb3ctc20pOwogICAgICB0cmFuc2l0aW9uOiBib3JkZXItY29sb3IgLjE1cywg
Ym94LXNoYWRvdyAuMTVzOwogICAgfQogICAgLnUtY2FyZDpob3ZlciB7IGJvcmRlci1jb2xvcjog
dmFyKC0tbXV0ZWQpOyBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbWQpOyB9CiAgICAudS1jYXJk
LmlzLWRpc2FibGVkIHsgb3BhY2l0eTogLjg4OyB9CiAgICAudS10b3AgeyBkaXNwbGF5OiBmbGV4
OyBhbGlnbi1pdGVtczogZmxleC1zdGFydDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVu
OyBnYXA6IDEycHg7IH0KICAgIC51LWlkIHsgZGlzcGxheTogZmxleDsgYWxpZ24taXRlbXM6IGNl
bnRlcjsgZ2FwOiAxMnB4OyBtaW4td2lkdGg6IDA7IH0KICAgIC5hdmF0YXIgewogICAgICB3aWR0
aDogNDBweDsgaGVpZ2h0OiA0MHB4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBkaXNwbGF5OiBncmlk
OyBwbGFjZS1pdGVtczogY2VudGVyOyBmbGV4OiAwIDAgYXV0bzsKICAgICAgZm9udC13ZWlnaHQ6
IDcwMDsgZm9udC1zaXplOiAxNXB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOyBjb2xv
cjogdmFyKC0tdGV4dCk7CiAgICB9CiAgICAuYXZhdGFyLmFkbSB7IGJhY2tncm91bmQ6IHZhcigt
LWluayk7IGNvbG9yOiB2YXIoLS1pbmstZmcpOyB9CiAgICAudS1uYW1lLXJvdyB7IGRpc3BsYXk6
IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNnB4OyBmbGV4LXdyYXA6IHdyYXA7IH0K
ICAgIC51LW5hbWUgeyBmb250LXNpemU6IDE1cHg7IGZvbnQtd2VpZ2h0OiA3MDA7IHdvcmQtYnJl
YWs6IGJyZWFrLWFsbDsgfQogICAgLnUtcm9sZSB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZh
cigtLW11dGVkKTsgfQogICAgLnUtbm90ZSB7IGZvbnQtc2l6ZTogMTJweDsgY29sb3I6IHZhcigt
LW11dGVkKTsgbWFyZ2luLXRvcDogMXB4OyB3b3JkLWJyZWFrOiBicmVhay13b3JkOyB9CiAgICAu
dS1wb3J0cyB7IGZvbnQtc2l6ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLXRv
cDogMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAudS1iYWRn
ZXMgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6
IGZsZXgtZW5kOyBnYXA6IDZweDsgZmxleC13cmFwOiB3cmFwOyB9CiAgICAudS1zdGF0cyB7CiAg
ICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVwZWF0KDQsIG1pbm1h
eCgwLCAxZnIpKTsgZ2FwOiA4cHg7CiAgICAgIHBhZGRpbmc6IDEwcHggMTJweDsgYm9yZGVyLXJh
ZGl1czogMTJweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsKICAgIH0KICAgIC51LXN0
YXRzIHNwYW4geyBkaXNwbGF5OiBibG9jazsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0t
bXV0ZWQpOyB9CiAgICAudS1zdGF0cyBzdHJvbmcgeyBkaXNwbGF5OiBibG9jazsgZm9udC1zaXpl
OiAxMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxhci1udW1zOyBtYXJnaW4tdG9wOiAy
cHg7IH0KICAgIC51LWZvb3QgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2Vu
dGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IGZsZXgtZW5kOyBnYXA6IDhweDsKICAgICAgcGFkZGluZy10
b3A6IDEwcHg7IGJvcmRlci10b3A6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAgIH0KCiAgICAv
KiBUYWJsZSBWaWV3ICovCiAgICAudGFibGUtd3JhcCB7CiAgICAgIGJhY2tncm91bmQ6IHZhcigt
LXN1cmZhY2UpOyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czog
MTZweDsKICAgICAgb3ZlcmZsb3cteDogYXV0bzsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNt
KTsKICAgIH0KICAgIHRhYmxlIHsgd2lkdGg6IDEwMCU7IG1pbi13aWR0aDogOTgwcHg7IGJvcmRl
ci1jb2xsYXBzZTogY29sbGFwc2U7IH0KICAgIHRoIHsKICAgICAgcGFkZGluZzogMTFweCAxNHB4
OyB0ZXh0LWFsaWduOiBsZWZ0OyBmb250LXNpemU6IDEycHg7IGZvbnQtd2VpZ2h0OiA2MDA7CiAg
ICAgIGNvbG9yOiB2YXIoLS1tdXRlZCk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IHdo
aXRlLXNwYWNlOiBub3dyYXA7CiAgICB9CiAgICB0ZCB7CiAgICAgIHBhZGRpbmc6IDEzcHggMTRw
eDsgYm9yZGVyLXRvcDogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgICBmb250LXNpemU6IDEz
cHg7IHZlcnRpY2FsLWFsaWduOiBtaWRkbGU7IGZvbnQtdmFyaWFudC1udW1lcmljOiB0YWJ1bGFy
LW51bXM7CiAgICB9CiAgICB0Ym9keSB0cjpmaXJzdC1jaGlsZCB0ZCB7IGJvcmRlci10b3A6IDA7
IH0KICAgIC50LXVzZXIgeyBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBnYXA6
IDEwcHg7IH0KICAgIC50LXVzZXIgLmF2YXRhciB7IHdpZHRoOiAzMnB4OyBoZWlnaHQ6IDMycHg7
IGJvcmRlci1yYWRpdXM6IDlweDsgZm9udC1zaXplOiAxM3B4OyB9CiAgICAudC1tZXRhLWNvbCB7
IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1bW47IGdhcDogNHB4OyBhbGlnbi1p
dGVtczogZmxleC1zdGFydDsgfQogICAgLnQtcXVvdGEgeyBtaW4td2lkdGg6IDE3MHB4OyB9CiAg
ICAudC1xdW90YS10b3AgeyBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJl
dHdlZW47IGdhcDogOHB4OyBmb250LXNpemU6IDEycHg7IH0KICAgIC50LWFjdGlvbnMgeyBkaXNw
bGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IGZsZXgtZW5kOyBnYXA6IDZweDsgd2hpdGUtc3Bh
Y2U6IG5vd3JhcDsgfQogICAgLmVtcHR5LWJveCB7CiAgICAgIHBhZGRpbmc6IDQ4cHggMjBweDsg
dGV4dC1hbGlnbjogY2VudGVyOyBjb2xvcjogdmFyKC0tbXV0ZWQpOwogICAgICBiYWNrZ3JvdW5k
OiB2YXIoLS1zdXJmYWNlKTsgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1y
YWRpdXM6IDE2cHg7CiAgICB9CgogICAgLyogUGxhY2Vob2xkZXIgJiBTZXR0aW5ncyBDYXJkcyAq
LwogICAgLmNhcmQtcGFuZWwgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgYm9y
ZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJvcmRlci1yYWRpdXM6IDE2cHg7CiAgICAgIHBh
ZGRpbmc6IDIycHggMjRweDsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LXNtKTsKICAgIH0KICAg
IC5wbGFjZWhvbGRlci1ncmlkIHsKICAgICAgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1j
b2x1bW5zOiByZXBlYXQoMywgbWlubWF4KDAsIDFmcikpOyBnYXA6IDE0cHg7IG1hcmdpbi10b3A6
IDE4cHg7CiAgICB9CiAgICAucGxhY2Vob2xkZXItaXRlbSB7CiAgICAgIHBhZGRpbmc6IDE0cHgg
MTZweDsgYm9yZGVyLXJhZGl1czogMTJweDsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsg
Ym9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7CiAgICB9CiAgICAucGxhY2Vob2xkZXItaXRl
bSBzdHJvbmcgeyBkaXNwbGF5OiBibG9jazsgZm9udC1zaXplOiAxM3B4OyBtYXJnaW4tYm90dG9t
OiA0cHg7IH0KICAgIC5wbGFjZWhvbGRlci1pdGVtIHAgeyBtYXJnaW46IDA7IGZvbnQtc2l6ZTog
MTJweDsgY29sb3I6IHZhcigtLW11dGVkKTsgfQoKICAgIC8qIFN3aXRjaCAqLwogICAgLnN3aXRj
aC1yb3cgewogICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdl
ZW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogMTRweDsKICAgICAgcGFkZGluZzogMTNweCAx
NXB4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIpOwog
ICAgfQogICAgLnN3aXRjaCB7CiAgICAgIHdpZHRoOiAzNnB4OyBoZWlnaHQ6IDIwcHg7IGJvcmRl
ci1yYWRpdXM6IDk5cHg7IGJvcmRlcjogMDsgcGFkZGluZzogMnB4OwogICAgICBiYWNrZ3JvdW5k
OiB2YXIoLS1saW5lKTsgZmxleDogMCAwIGF1dG87IHRyYW5zaXRpb246IGJhY2tncm91bmQgLjE1
czsKICAgIH0KICAgIC5zd2l0Y2gub24geyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQpOyB9CiAg
ICAuc3dpdGNoOjphZnRlciB7CiAgICAgIGNvbnRlbnQ6ICIiOyB3aWR0aDogMTZweDsgaGVpZ2h0
OiAxNnB4OyBib3JkZXItcmFkaXVzOiA1MCU7IGJhY2tncm91bmQ6ICNmZmY7CiAgICAgIGRpc3Bs
YXk6IGJsb2NrOyB0cmFuc2l0aW9uOiB0cmFuc2Zvcm0gLjE1czsgYm94LXNoYWRvdzogMCAxcHgg
MnB4IHJnYmEoMCwwLDAsLjIpOwogICAgfQogICAgLnN3aXRjaC5vbjo6YWZ0ZXIgeyB0cmFuc2Zv
cm06IHRyYW5zbGF0ZVgoMTZweCk7IH0KCiAgICAvKiBGb3JtIEZpZWxkcyAqLwogICAgLmZpZWxk
IHsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiA1cHg7IH0KICAg
IC5maWVsZCBsYWJlbCB7IGZvbnQtc2l6ZTogMTJweDsgZm9udC13ZWlnaHQ6IDYwMDsgY29sb3I6
IHZhcigtLW11dGVkKTsgfQogICAgLmhlbHAgeyBmb250LXNpemU6IDExcHg7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IGxpbmUtaGVpZ2h0OiAxLjQ1OyB9CgogICAgLyogUmlnaHQgU2xpZGUtb3ZlciBE
cmF3ZXIgKi8KICAgIC5kcmF3ZXItbWFzayB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgaW5zZXQ6
IDA7IGJhY2tncm91bmQ6IHJnYmEoMCwwLDAsLjMyKTsgei1pbmRleDogNDA7CiAgICAgIG9wYWNp
dHk6IDA7IHBvaW50ZXItZXZlbnRzOiBub25lOyB0cmFuc2l0aW9uOiBvcGFjaXR5IC4yczsKICAg
IH0KICAgIC5kcmF3ZXItbWFzay5vcGVuIHsgb3BhY2l0eTogMTsgcG9pbnRlci1ldmVudHM6IGF1
dG87IH0KICAgIC5kcmF3ZXIgewogICAgICBwb3NpdGlvbjogZml4ZWQ7IHRvcDogMTJweDsgcmln
aHQ6IDEycHg7IGJvdHRvbTogMTJweDsgd2lkdGg6IDQwMHB4OyBtYXgtd2lkdGg6IGNhbGMoMTAw
dncgLSAyNHB4KTsKICAgICAgei1pbmRleDogNTA7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2Up
OyBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVyLXJhZGl1czogMThweDsKICAg
ICAgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsgcGFkZGluZzogMjJweDsKICAgICAgdHJh
bnNmb3JtOiB0cmFuc2xhdGVYKDExMCUpOyB0cmFuc2l0aW9uOiB0cmFuc2Zvcm0gLjIycyBjdWJp
Yy1iZXppZXIoLjE2LDEsLjMsMSk7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9u
OiBjb2x1bW47IGdhcDogMTRweDsgb3ZlcmZsb3cteTogYXV0bzsKICAgIH0KICAgIC5kcmF3ZXIu
b3BlbiB7IHRyYW5zZm9ybTogdHJhbnNsYXRlWCgwKTsgfQogICAgLmRyYXdlci1oZWFkIHsKICAg
ICAgZGlzcGxheTogZmxleDsganVzdGlmeS1jb250ZW50OiBzcGFjZS1iZXR3ZWVuOyBhbGlnbi1p
dGVtczogZmxleC1zdGFydDsgZ2FwOiAxMnB4OwogICAgICBwYWRkaW5nLWJvdHRvbTogMTJweDsg
Ym9yZGVyLWJvdHRvbTogMXB4IHNvbGlkIHZhcigtLWxpbmUpOwogICAgfQogICAgLmRyYXdlci1m
b3JtIHsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsgZ2FwOiAxNHB4OyB9
CiAgICAuZGFuZ2VyLXpvbmUgewogICAgICBtYXJnaW4tdG9wOiA0cHg7IGJvcmRlci10b3A6IDFw
eCBzb2xpZCB2YXIoLS1saW5lKTsgcGFkZGluZy10b3A6IDE0cHg7CiAgICAgIGRpc3BsYXk6IGdy
aWQ7IGdhcDogOXB4OwogICAgfQogICAgLmRhbmdlci1yb3cgeyBkaXNwbGF5OiBncmlkOyBncmlk
LXRlbXBsYXRlLWNvbHVtbnM6IDFmciAxZnI7IGdhcDogOHB4OyB9CgogICAgLyogRGlhbG9ncyAq
LwogICAgZGlhbG9nIHsKICAgICAgd2lkdGg6IG1pbig0NDBweCwgY2FsYygxMDAlIC0gMjhweCkp
OyBwYWRkaW5nOiAwOwogICAgICBib3JkZXI6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgYm9yZGVy
LXJhZGl1czogMThweDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGNvbG9yOiB2
YXIoLS10ZXh0KTsgYm94LXNoYWRvdzogdmFyKC0tc2hhZG93LWxnKTsKICAgIH0KICAgIGRpYWxv
Zzo6YmFja2Ryb3AgeyBiYWNrZ3JvdW5kOiByZ2JhKDAsMCwwLC4zNik7IGJhY2tkcm9wLWZpbHRl
cjogYmx1cigycHgpOyB9CiAgICAuZGlhbG9nLWJvZHkgeyBwYWRkaW5nOiAyMnB4OyBkaXNwbGF5
OiBmbGV4OyBmbGV4LWRpcmVjdGlvbjogY29sdW1uOyBnYXA6IDE0cHg7IH0KICAgIC5kaWFsb2ct
dGl0bGUgeyBtYXJnaW46IDA7IGZvbnQtc2l6ZTogMTdweDsgZm9udC13ZWlnaHQ6IDcwMDsgfQog
ICAgLmRpYWxvZy1jb3B5IHsgbWFyZ2luOiAwOyBmb250LXNpemU6IDEzcHg7IGNvbG9yOiB2YXIo
LS1tdXRlZCk7IGxpbmUtaGVpZ2h0OiAxLjU1OyB9CiAgICAuZGlhbG9nLWFjdGlvbnMgeyBkaXNw
bGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IGZsZXgtZW5kOyBnYXA6IDhweDsgbWFyZ2luLXRv
cDogNHB4OyB9CiAgICAubW9uby1ib3ggewogICAgICB3aWR0aDogMTAwJTsgcGFkZGluZzogOXB4
IDExcHg7IGJvcmRlci1yYWRpdXM6IDlweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0t
bGluZSk7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS10ZXh0KTsK
ICAgICAgZm9udC1mYW1pbHk6IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFz
LCBtb25vc3BhY2U7IGZvbnQtc2l6ZTogMTJweDsKICAgICAgd29yZC1icmVhazogYnJlYWstYWxs
OwogICAgfQoKICAgIC8qIEN1c3RvbSBEYXRlIFBpY2tlciAqLwogICAgLmRhdGUtdHJpZ2dlciB7
CiAgICAgIGN1cnNvcjogcG9pbnRlcjsgY2FyZXQtY29sb3I6IHRyYW5zcGFyZW50OyB1c2VyLXNl
bGVjdDogbm9uZTsKICAgIH0KICAgIC5kcC1tYXNrIHsKICAgICAgcG9zaXRpb246IGZpeGVkOyBp
bnNldDogMDsgei1pbmRleDogODk7IGJhY2tncm91bmQ6IHRyYW5zcGFyZW50OyBkaXNwbGF5OiBu
b25lOwogICAgfQogICAgLmRwLW1hc2sub3BlbiB7IGRpc3BsYXk6IGJsb2NrOyB9CiAgICAuZHAt
cG9wb3ZlciB7CiAgICAgIHBvc2l0aW9uOiBmaXhlZDsgei1pbmRleDogOTA7IHdpZHRoOiAyOTZw
eDsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZh
cigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxNHB4OwogICAgICBib3gtc2hhZG93OiB2YXIoLS1z
aGFkb3ctbGcpOyBwYWRkaW5nOiAxMnB4OyBkaXNwbGF5OiBub25lOyB1c2VyLXNlbGVjdDogbm9u
ZTsKICAgIH0KICAgIC5kcC1wb3BvdmVyLm9wZW4geyBkaXNwbGF5OiBibG9jazsgfQogICAgLmRw
LWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVyOyBqdXN0aWZ5
LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4tYm90dG9tOiAx
MHB4OwogICAgfQogICAgLmRwLW5hdi1ncm91cCB7IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1z
OiBjZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAtaWNvbi1idG4gewogICAgICB3aWR0aDogMjhw
eDsgaGVpZ2h0OiAyOHB4OyBwYWRkaW5nOiAwOyBib3JkZXItcmFkaXVzOiA4cHg7CiAgICAgIGJv
cmRlcjogMXB4IHNvbGlkIHRyYW5zcGFyZW50OyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlLTIp
OyBjb2xvcjogdmFyKC0tdGV4dCk7CiAgICAgIGRpc3BsYXk6IGlubGluZS1ncmlkOyBwbGFjZS1p
dGVtczogY2VudGVyOyBmb250LXNpemU6IDEzcHg7IGxpbmUtaGVpZ2h0OiAxOwogICAgICB0cmFu
c2l0aW9uOiBib3JkZXItY29sb3IgLjE0cywgYmFja2dyb3VuZCAuMTRzOwogICAgfQogICAgLmRw
LWljb24tYnRuOmhvdmVyOm5vdCg6ZGlzYWJsZWQpIHsgYm9yZGVyLWNvbG9yOiB2YXIoLS1saW5l
KTsgYmFja2dyb3VuZDogdmFyKC0tYmcpOyB9CiAgICAuZHAtaWNvbi1idG46ZGlzYWJsZWQgeyBv
cGFjaXR5OiAuMzI7IGN1cnNvcjogbm90LWFsbG93ZWQ7IH0KICAgIC5kcC10aXRsZS1ncm91cCB7
IGRpc3BsYXk6IGZsZXg7IGFsaWduLWl0ZW1zOiBjZW50ZXI7IGdhcDogNHB4OyB9CiAgICAuZHAt
dGl0bGUtYnRuIHsKICAgICAgYm9yZGVyOiAwOyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29s
b3I6IHZhcigtLXRleHQpOwogICAgICBwYWRkaW5nOiA0cHggOHB4OyBib3JkZXItcmFkaXVzOiA4
cHg7IGZvbnQtc2l6ZTogMTNweDsgZm9udC13ZWlnaHQ6IDY1MDsKICAgICAgZm9udC12YXJpYW50
LW51bWVyaWM6IHRhYnVsYXItbnVtczsgdHJhbnNpdGlvbjogYmFja2dyb3VuZCAuMTRzLCBjb2xv
ciAuMTRzOwogICAgfQogICAgLmRwLXRpdGxlLWJ0bjpob3ZlciB7IGJhY2tncm91bmQ6IHZhcigt
LXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAuZHAtcmFuZ2UtbGFiZWwg
ewogICAgICBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2NTA7IGNvbG9yOiB2YXIoLS10
ZXh0KTsgZm9udC12YXJpYW50LW51bWVyaWM6IHRhYnVsYXItbnVtczsKICAgIH0KICAgIC5kcC13
ZWVrZGF5cyB7CiAgICAgIGRpc3BsYXk6IGdyaWQ7IGdyaWQtdGVtcGxhdGUtY29sdW1uczogcmVw
ZWF0KDcsIDFmcik7IGdhcDogM3B4OwogICAgICBtYXJnaW4tYm90dG9tOiA1cHg7IHRleHQtYWxp
Z246IGNlbnRlcjsgZm9udC1zaXplOiAxMXB4OyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBmb250LXdl
aWdodDogNjAwOwogICAgfQogICAgLmRwLWRheXMgeyBkaXNwbGF5OiBncmlkOyBncmlkLXRlbXBs
YXRlLWNvbHVtbnM6IHJlcGVhdCg3LCAxZnIpOyBnYXA6IDNweDsgfQogICAgLmRwLWdyaWQtNHgz
IHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiByZXBlYXQoMywgMWZyKTsg
Z2FwOiA2cHg7IHBhZGRpbmc6IDRweCAwOyB9CiAgICAuZHAtY2VsbCB7CiAgICAgIGhlaWdodDog
MzJweDsgcGFkZGluZzogMDsgYm9yZGVyLXJhZGl1czogOHB4OwogICAgICBib3JkZXI6IDFweCBz
b2xpZCB0cmFuc3BhcmVudDsgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGNvbG9yOiB2YXIoLS10
ZXh0KTsKICAgICAgZm9udC1zaXplOiAxMnB4OyBmb250LXZhcmlhbnQtbnVtZXJpYzogdGFidWxh
ci1udW1zOwogICAgICB0cmFuc2l0aW9uOiBiYWNrZ3JvdW5kIC4xMnMsIGJvcmRlci1jb2xvciAu
MTJzLCBjb2xvciAuMTJzOwogICAgfQogICAgLmRwLWdyaWQtNHgzIC5kcC1jZWxsIHsgaGVpZ2h0
OiAzOHB4OyBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7IH0KICAgIC5kcC1jZWxs
OmhvdmVyOm5vdCg6ZGlzYWJsZWQpIHsgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFjZS0yKTsgfQog
ICAgLmRwLWNlbGw6ZGlzYWJsZWQgeyBjb2xvcjogdmFyKC0tbXV0ZWQpOyBvcGFjaXR5OiAuMzQ7
IGN1cnNvcjogbm90LWFsbG93ZWQ7IH0KICAgIC5kcC1jZWxsLmlzLXRvZGF5IHsgYm9yZGVyLWNv
bG9yOiB2YXIoLS1hY2NlbnQpOyBjb2xvcjogdmFyKC0tYWNjZW50KTsgZm9udC13ZWlnaHQ6IDcw
MDsgfQogICAgLmRwLWNlbGwuaXMtc2VsZWN0ZWQgewogICAgICBiYWNrZ3JvdW5kOiB2YXIoLS1p
bmspICFpbXBvcnRhbnQ7IGNvbG9yOiB2YXIoLS1pbmstZmcpICFpbXBvcnRhbnQ7CiAgICAgIGJv
cmRlci1jb2xvcjogdmFyKC0taW5rKSAhaW1wb3J0YW50OyBmb250LXdlaWdodDogNzAwOwogICAg
fQogICAgLmRwLWZvb3QgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGlnbi1pdGVtczogY2VudGVy
OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogNnB4OwogICAgICBtYXJnaW4t
dG9wOiAxMHB4OyBwYWRkaW5nLXRvcDogMTBweDsgYm9yZGVyLXRvcDogMXB4IHNvbGlkIHZhcigt
LWxpbmUpOwogICAgfQogICAgLmRwLXF1aWNrLWdyb3VwIHsgZGlzcGxheTogZmxleDsgYWxpZ24t
aXRlbXM6IGNlbnRlcjsgZ2FwOiA1cHg7IGZsZXgtd3JhcDogd3JhcDsgfQogICAgLmRwLXF1aWNr
LWJ0biB7CiAgICAgIGhlaWdodDogMjZweDsgcGFkZGluZzogMCA4cHg7IGJvcmRlci1yYWRpdXM6
IDdweDsKICAgICAgYm9yZGVyOiAxcHggc29saWQgdmFyKC0tbGluZSk7IGJhY2tncm91bmQ6IHZh
cigtLXN1cmZhY2UtMik7IGNvbG9yOiB2YXIoLS10ZXh0KTsKICAgICAgZm9udC1zaXplOiAxMXB4
OyBmb250LXdlaWdodDogNTAwOyB0cmFuc2l0aW9uOiBhbGwgLjEyczsKICAgIH0KICAgIC5kcC1x
dWljay1idG46aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNvbG9yOiB2YXIo
LS1hY2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IH0KICAgIC5kcC1xdWlj
ay1idG4uY2xlYXIgeyBiYWNrZ3JvdW5kOiB0cmFuc3BhcmVudDsgY29sb3I6IHZhcigtLW11dGVk
KTsgfQogICAgLmRwLXF1aWNrLWJ0bi5jbGVhcjpob3ZlciB7IGJvcmRlci1jb2xvcjogdmFyKC0t
ZGFuZ2VyKTsgY29sb3I6IHZhcigtLWRhbmdlcik7IGJhY2tncm91bmQ6IHZhcigtLWRhbmdlci1z
b2Z0KTsgfQoKICAgIC8qIFRvYXN0ICovCiAgICAudG9hc3QgewogICAgICBwb3NpdGlvbjogZml4
ZWQ7IHJpZ2h0OiAyMnB4OyBib3R0b206IDIwcHg7IHotaW5kZXg6IDgwOwogICAgICBtYXgtd2lk
dGg6IG1pbig0MjBweCwgY2FsYygxMDAlIC0gNDRweCkpOyBwYWRkaW5nOiAxMXB4IDE1cHg7IGJv
cmRlci1yYWRpdXM6IDExcHg7CiAgICAgIGJhY2tncm91bmQ6IHZhcigtLWluayk7IGNvbG9yOiB2
YXIoLS1pbmstZmcpOyBib3gtc2hhZG93OiB2YXIoLS1zaGFkb3ctbWQpOwogICAgICBmb250LXNp
emU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA1MDA7CiAgICAgIG9wYWNpdHk6IDA7IHRyYW5zZm9ybTog
dHJhbnNsYXRlWSg4cHgpOyBwb2ludGVyLWV2ZW50czogbm9uZTsgdHJhbnNpdGlvbjogb3BhY2l0
eSAuMnMsIHRyYW5zZm9ybSAuMnM7CiAgICB9CiAgICAudG9hc3Quc2hvdyB7IG9wYWNpdHk6IDE7
IHRyYW5zZm9ybTogdHJhbnNsYXRlWSgwKTsgfQogICAgLnRvYXN0LmVycm9yIHsgYmFja2dyb3Vu
ZDogdmFyKC0tZGFuZ2VyKTsgY29sb3I6ICNmZmY7IH0KCiAgICAvKiBEaXJlY3QgUnVsZXMgTGVm
dC1SaWdodCBTcGxpdCAqLwogICAgLnJ1bGVzLWhlYWQgewogICAgICBkaXNwbGF5OiBmbGV4OyBq
dXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWduLWl0ZW1zOiBjZW50ZXI7CiAgICAg
IGdhcDogMTJweDsgZmxleC13cmFwOiB3cmFwOyBtYXJnaW4tYm90dG9tOiAxNHB4OwogICAgfQog
ICAgLnJ1bGVzLXNwbGl0IHsKICAgICAgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1
bW5zOiAyNzZweCBtaW5tYXgoMCwgMWZyKTsKICAgICAgYmFja2dyb3VuZDogdmFyKC0tc3VyZmFj
ZSk7IGJvcmRlcjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBib3JkZXItcmFkaXVzOiAxOHB4Owog
ICAgICBvdmVyZmxvdzogaGlkZGVuOyBtaW4taGVpZ2h0OiA0NjBweDsgYm94LXNoYWRvdzogdmFy
KC0tc2hhZG93LXNtKTsKICAgIH0KICAgIC5ydWxlcy1uYXYgewogICAgICBiYWNrZ3JvdW5kOiB2
YXIoLS1zdXJmYWNlLTIpOyBib3JkZXItcmlnaHQ6IDFweCBzb2xpZCB2YXIoLS1saW5lKTsKICAg
ICAgcGFkZGluZzogMTRweDsgZGlzcGxheTogZmxleDsgZmxleC1kaXJlY3Rpb246IGNvbHVtbjsg
Z2FwOiA4cHg7CiAgICB9CiAgICAucnVsZS1jYXQgewogICAgICBkaXNwbGF5OiBmbGV4OyBhbGln
bi1pdGVtczogY2VudGVyOyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGdhcDogMTBw
eDsKICAgICAgcGFkZGluZzogMTFweCAxM3B4OyBib3JkZXItcmFkaXVzOiAxMnB4OyBib3JkZXI6
IDFweCBzb2xpZCB0cmFuc3BhcmVudDsKICAgICAgYmFja2dyb3VuZDogdHJhbnNwYXJlbnQ7IGN1
cnNvcjogcG9pbnRlcjsgdGV4dC1hbGlnbjogbGVmdDsgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAg
ICB9CiAgICAucnVsZS1jYXQ6aG92ZXIgeyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgfQog
ICAgLnJ1bGUtY2F0LmFjdGl2ZSB7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZhY2UpOyBib3JkZXIt
Y29sb3I6IHZhcigtLWxpbmUpOyBib3gtc2hhZG93OiAwIDJweCA4cHggcmdiYSgwLDAsMCwuMDQp
OyB9CiAgICAucnVsZS1jYXQtdGl0bGUgeyBmb250LXNpemU6IDEzcHg7IGZvbnQtd2VpZ2h0OiA2
NTA7IGNvbG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLnJ1bGUtY2F0LXN1YiB7IGZvbnQtc2l6ZTog
MTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLXRvcDogMnB4OyBmb250LXZhcmlhbnQt
bnVtZXJpYzogdGFidWxhci1udW1zOyB9CiAgICAucnVsZXMtZGl2aWRlciB7IGJvcmRlci10b3A6
IDFweCBzb2xpZCB2YXIoLS1saW5lKTsgbWFyZ2luOiA0cHg7IH0KICAgIC5ydWxlcy1kZXRhaWwg
eyBwYWRkaW5nOiAyMHB4IDI0cHg7IGRpc3BsYXk6IGZsZXg7IGZsZXgtZGlyZWN0aW9uOiBjb2x1
bW47IGdhcDogMTRweDsgbWluLXdpZHRoOiAwOyB9CiAgICAucnVsZXMtZGV0YWlsLWhlYWQgewog
ICAgICBkaXNwbGF5OiBmbGV4OyBqdXN0aWZ5LWNvbnRlbnQ6IHNwYWNlLWJldHdlZW47IGFsaWdu
LWl0ZW1zOiBmbGV4LXN0YXJ0OyBnYXA6IDEycHg7IGZsZXgtd3JhcDogd3JhcDsKICAgICAgcGFk
ZGluZy1ib3R0b206IDEycHg7IGJvcmRlci1ib3R0b206IDFweCBzb2xpZCB2YXIoLS1saW5lKTsK
ICAgIH0KICAgIC5hZGQtYmFyIHsgZGlzcGxheTogZ3JpZDsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5z
OiAxZnIgMTYwcHggYXV0bzsgZ2FwOiA4cHg7IH0KICAgIC5hZGQtcHJldmlldyB7IGZvbnQtc2l6
ZTogMTFweDsgY29sb3I6IHZhcigtLW11dGVkKTsgbWFyZ2luLXRvcDogLTZweDsgZm9udC1mYW1p
bHk6IHVpLW1vbm9zcGFjZSwgU0ZNb25vLVJlZ3VsYXIsIENvbnNvbGFzLCBtb25vc3BhY2U7IH0K
ICAgIC5hZGQtcHJldmlldy5vayB7IGNvbG9yOiB2YXIoLS1hY2NlbnQpOyB9CiAgICAuYWRkLXBy
ZXZpZXcuZXJyIHsgY29sb3I6IHZhcigtLWRhbmdlcik7IH0KICAgIC5zaXRlLWxpc3QgeyBkaXNw
bGF5OiBncmlkOyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgoMCwgMWZy
KSk7IGdhcDogMTBweDsgfQogICAgLnNpdGUtaXRlbSB7CiAgICAgIGRpc3BsYXk6IGZsZXg7IGFs
aWduLWl0ZW1zOiBjZW50ZXI7IGp1c3RpZnktY29udGVudDogc3BhY2UtYmV0d2VlbjsgZ2FwOiAx
MHB4OwogICAgICBwYWRkaW5nOiAxMHB4IDEycHg7IGJvcmRlci1yYWRpdXM6IDExcHg7IGJvcmRl
cjogMXB4IHNvbGlkIHZhcigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1iZyk7CiAgICAgIG1p
bi13aWR0aDogMDsKICAgIH0KICAgIC5zaXRlLWl0ZW0ub2ZmIHsgb3BhY2l0eTogLjUyOyB9CiAg
ICAuc2l0ZS1uYW1lIHsgZm9udC1zaXplOiAxM3B4OyBmb250LXdlaWdodDogNjAwOyB3b3JkLWJy
ZWFrOiBicmVhay13b3JkOyB9CiAgICAuc2l0ZS1kb21haW4geyBmb250LXNpemU6IDExcHg7IGNv
bG9yOiB2YXIoLS1tdXRlZCk7IGZvbnQtZmFtaWx5OiB1aS1tb25vc3BhY2UsIFNGTW9uby1SZWd1
bGFyLCBDb25zb2xhcywgbW9ub3NwYWNlOyB3b3JkLWJyZWFrOiBicmVhay1hbGw7IH0KICAgIC5n
cnAtcGlsbHMgeyBkaXNwbGF5OiBmbGV4OyBmbGV4LXdyYXA6IHdyYXA7IGdhcDogNnB4OyBtYXJn
aW4tdG9wOiA2cHg7IH0KICAgIC5ncnAtcGlsbCB7CiAgICAgIGJvcmRlcjogMXB4IHNvbGlkIHZh
cigtLWxpbmUpOyBiYWNrZ3JvdW5kOiB2YXIoLS1zdXJmYWNlKTsgY29sb3I6IHZhcigtLW11dGVk
KTsKICAgICAgcGFkZGluZzogNHB4IDEwcHg7IGJvcmRlci1yYWRpdXM6IDk5cHg7IGZvbnQtc2l6
ZTogMTFweDsgZm9udC13ZWlnaHQ6IDUwMDsKICAgICAgdHJhbnNpdGlvbjogYWxsIC4xNHM7CiAg
ICB9CiAgICAuZ3JwLXBpbGw6aG92ZXIgeyBib3JkZXItY29sb3I6IHZhcigtLWFjY2VudCk7IGNv
bG9yOiB2YXIoLS10ZXh0KTsgfQogICAgLmdycC1waWxsLm9uIHsgYm9yZGVyLWNvbG9yOiB2YXIo
LS1hY2NlbnQpOyBiYWNrZ3JvdW5kOiB2YXIoLS1hY2NlbnQtc29mdCk7IGNvbG9yOiB2YXIoLS1h
Y2NlbnQpOyBmb250LXdlaWdodDogNjAwOyB9CiAgICAuZ3JwLXBpbGwuZ2xvYmFsLW9mZiB7IG9w
YWNpdHk6IC41MjsgYm9yZGVyLXN0eWxlOiBkYXNoZWQ7IH0KICAgIC5pbXAtYm94IHsgcGFkZGlu
ZzogOXB4IDExcHg7IGJvcmRlci1yYWRpdXM6IDEwcHg7IGJhY2tncm91bmQ6IHZhcigtLXN1cmZh
Y2UtMik7IGZvbnQtc2l6ZTogMTJweDsgfQoKICAgIEBtZWRpYSAobWF4LXdpZHRoOiA5MjBweCkg
ewogICAgICAudG9wYmFyIHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnI7IGp1c3RpZnktaXRl
bXM6IHN0YXJ0OyB9CiAgICAgIC5waWxsLW5hdiB7IG9yZGVyOiAzOyB9CiAgICAgIC50b3Atcmln
aHQgeyBwb3NpdGlvbjogYWJzb2x1dGU7IHRvcDogMjBweDsgcmlnaHQ6IDI0cHg7IH0KICAgICAg
Lm92ZXJ2aWV3LWdyaWQsIC51c2VyLWNhcmRzLCAucGxhY2Vob2xkZXItZ3JpZCwgLnJ1bGVzLXNw
bGl0LCAuc2l0ZS1saXN0IHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnI7IH0KICAgICAgLnJ1
bGVzLW5hdiB7IGJvcmRlci1yaWdodDogMDsgYm9yZGVyLWJvdHRvbTogMXB4IHNvbGlkIHZhcigt
LWxpbmUpOyB9CiAgICAgIC5hZGQtYmFyIHsgZ3JpZC10ZW1wbGF0ZS1jb2x1bW5zOiAxZnI7IH0K
ICAgICAgLnUtc3RhdHMgeyBncmlkLXRlbXBsYXRlLWNvbHVtbnM6IHJlcGVhdCgyLCBtaW5tYXgo
MCwgMWZyKSk7IH0KICAgIH0KICA8L3N0eWxlPgo8L2hlYWQ+Cjxib2R5PgogIDxkaXYgY2xhc3M9
InNoZWxsIj4KICAgIDxoZWFkZXIgY2xhc3M9InRvcGJhciI+CiAgICAgIDxkaXYgY2xhc3M9ImJy
YW5kIj4KICAgICAgICA8c3BhbiBjbGFzcz0iYnJhbmQtZG90IiBpZD0iY29ubi1kb3QiIGFyaWEt
aGlkZGVuPSJ0cnVlIj48L3NwYW4+CiAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgog
ICAgICAgICAgPGRpdiBjbGFzcz0iYnJhbmQtdGl0bGUiPua1gemHj+euoeeQhuaOp+WItuWPsDwv
ZGl2PgogICAgICAgICAgPGRpdiBjbGFzcz0iYnJhbmQtc3ViIj48c3BhbiBpZD0iYWRtaW4tbmFt
ZSI+566h55CG5ZGY6aqM6K+B5LitPC9zcGFuPiDCtyA8c3BhbiBpZD0idXBkYXRlZCI+5q2j5Zyo
6L+e5o6lPC9zcGFuPjwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICA8L2Rpdj4KCiAgICAgIDxu
YXYgY2xhc3M9InBpbGwtbmF2IiBhcmlhLWxhYmVsPSLkuLvlr7zoiKoiPgogICAgICAgIDxidXR0
b24gY2xhc3M9InBpbGwtdGFiIGFjdGl2ZSIgdHlwZT0iYnV0dG9uIiBkYXRhLXRhYj0ibWFpbiI+
5oC76KeI5LiO55So5oi3PC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0icGlsbC10YWIi
IHR5cGU9ImJ1dHRvbiIgZGF0YS10YWI9InJ1bGVzIj7nm7Tov57op4TliJk8L2J1dHRvbj4KICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJwaWxsLXRhYiIgdHlwZT0iYnV0dG9uIiBkYXRhLXRhYj0ic2V0
dGluZ3MiPui0puWNleS4juiuvue9rjwvYnV0dG9uPgogICAgICA8L25hdj4KCiAgICAgIDxkaXYg
Y2xhc3M9InRvcC1yaWdodCI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJi
dXR0b24iIGlkPSJ0aGVtZS1idG4iIGFyaWEtbGFiZWw9IuWIh+aNoua3sea1heiJsuS4u+mimCI+
5rex6ImyPC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9oZWFkZXI+CgogICAgPGRpdiBjbGFz
cz0iZXJyb3ItcGFuZWwiIGlkPSJlcnJvci1wYW5lbCIgcm9sZT0iYWxlcnQiPjwvZGl2PgoKICAg
IDwhLS0gVEFCIDE6IE9WRVJWSUVXICsgVVNFUlMgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmll
dyBhY3RpdmUiIGlkPSJ0YWItbWFpbiI+CiAgICAgIDxkaXYgY2xhc3M9Im92ZXJ2aWV3LWdyaWQi
PgogICAgICAgIDwhLS0gVG9wLUxlZnQ6IExpdmUgU3BlZWQgKyA2MHMgV2F2ZWZvcm0gLS0+CiAg
ICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuWFqOacjeWunuaXtue9
kemAnyI+CiAgICAgICAgICA8ZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LWxhYmVsIj4K
ICAgICAgICAgICAgICA8c3Bhbj7lhajmnI3lrp7ml7bnvZHpgJ/vvIjov5EgNjAg56eS77yJPC9z
cGFuPgogICAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSBnb29kIiBpZD0iYWN0aXZlLXVz
ZXJzLWJhZGdlIj7liqDovb3kuK08L3NwYW4+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJ2LWJpZyIgaWQ9ImxpdmUtc3BlZWQiPuKAlDwvZGl2PgogICAgICAgICAg
ICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9IndhdmUtbWV0YSI+5YWo5L2T55So5oi35LiK5Lyg5LiO
5LiL6L295ZCI6K6hIMK3IOavj+enkuWIt+aWsDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAg
ICAgICA8c3ZnIGlkPSJtaW5pLXdhdmUiIHZpZXdCb3g9IjAgMCA0ODAgNTgiIHdpZHRoPSIxMDAl
IiBoZWlnaHQ9IjU4IiBwcmVzZXJ2ZUFzcGVjdFJhdGlvPSJub25lIiBhcmlhLWxhYmVsPSLov5Eg
NjAg56eS572R6YCf5rOi5b2iIj48L3N2Zz4KICAgICAgICA8L2FydGljbGU+CgogICAgICAgIDwh
LS0gVG9wLVJpZ2h0OiAzMC1kYXkgRGFpbHkgVHJhZmZpYyBUcmVuZCAoNjBzIHBvbGxpbmcgdmlh
IEdFVCBhcGkvaGlzdG9yeSkgLS0+CiAgICAgICAgPGFydGljbGUgY2xhc3M9Im92LWNhcmQiIGFy
aWEtbGFiZWw9Iui/kSAzMCDlpKnmtYHph4/otovlir8iPgogICAgICAgICAgPGRpdiBjbGFzcz0i
di1sYWJlbCIgc3R5bGU9ImZsZXgtd3JhcDp3cmFwIj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0i
ZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6OHB4Ij4KICAgICAgICAgICAgICA8
c3Bhbj7ov5EgMzAg5aSp5rWB6YeP6LaL5Yq/PC9zcGFuPgogICAgICAgICAgICAgIDxzcGFuIGNs
YXNzPSJiYWRnZSBhY2NlbnQiIGlkPSJoaXN0LXRvdGFsLWJhZGdlIj7lkIjorqEg4oCUPC9zcGFu
PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgICAgPGRpdiBjbGFzcz0iaGlzdC1oZWFkLXJp
Z2h0Ij4KICAgICAgICAgICAgICA8c2VsZWN0IGNsYXNzPSJoaXN0LXNlbGVjdCIgaWQ9Imhpc3Qt
dXNlci1zZWxlY3QiIGFyaWEtbGFiZWw9Iuetm+mAieWOhuWPsua1gemHj+eUqOaItyI+CiAgICAg
ICAgICAgICAgICA8b3B0aW9uIHZhbHVlPSIiPuWFqOacjeaAu+iuoTwvb3B0aW9uPgogICAgICAg
ICAgICAgIDwvc2VsZWN0PgogICAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAg
ICAgICAgPGRpdiBjbGFzcz0iaGlzdC13cmFwIiBpZD0iaGlzdC13cmFwIj4KICAgICAgICAgICAg
PHN2ZyBjbGFzcz0iaGlzdC1zdmciIGlkPSJoaXN0LXN2ZyIgdmlld0JveD0iMCAwIDQ4MCAxMTIi
IHByZXNlcnZlQXNwZWN0UmF0aW89Im5vbmUiIGFyaWEtbGFiZWw9Iui/kSAzMCDlpKnmr4/ml6Xm
tYHph4/mn7Hnirblm74iPjwvc3ZnPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJoaXN0LXRvb2x0
aXAiIGlkPSJoaXN0LXRvb2x0aXAiIHJvbGU9InRvb2x0aXAiPjwvZGl2PgogICAgICAgICAgPC9k
aXY+CiAgICAgICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIEJvdHRvbS1MZWZ0OiBTZXJ2ZXIg
TW9udGhseSBRdW90YSAoRG9udXQgUmluZyArIDQtcm93IEtWKSAtLT4KICAgICAgICA8YXJ0aWNs
ZSBjbGFzcz0ib3YtY2FyZCIgYXJpYS1sYWJlbD0i5pyN5Yqh5Zmo5pyI5rWB6YeP6YWN6aKdIj4K
ICAgICAgICAgIDxkaXYgY2xhc3M9InYtbGFiZWwiPgogICAgICAgICAgICA8c3BhbiBpZD0ic2Vy
dmVyLXF1b3RhLXRpdGxlIiBzdHlsZT0iZm9udC13ZWlnaHQ6NjAwO2NvbG9yOnZhcigtLXRleHQp
Ij7mnI3liqHlmajmnIjmtYHph4/phY3pop08L3NwYW4+CiAgICAgICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBsaW5rLWJ0biIgdHlwZT0iYnV0dG9uIiBpZD0iZ290by1zZXR0aW5ncy1idG4iIHRp
dGxlPSLngrnlh7vliY3lvoDotKbljZXkuI7orr7nva4iPuWJqeS9mSDigJQg5aSp6YeN572uPC9i
dXR0b24+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InF1b3RhLWJvZHki
PgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkb251dC13cmFwIj4KICAgICAgICAgICAgICA8c3Zn
IGNsYXNzPSJkb251dC1zdmciIHZpZXdCb3g9IjAgMCAxMjAgMTIwIiBhcmlhLWhpZGRlbj0idHJ1
ZSI+CiAgICAgICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC10cmFjayIgY3g9IjYwIiBj
eT0iNjAiIHI9IjQ4Ii8+CiAgICAgICAgICAgICAgICA8Y2lyY2xlIGNsYXNzPSJkb251dC1hcmMi
IGlkPSJzZXJ2ZXItcXVvdGEtcmluZyIgY3g9IjYwIiBjeT0iNjAiIHI9IjQ4IiB0cmFuc2Zvcm09
InJvdGF0ZSgtOTAgNjAgNjApIiBzdHJva2UtZGFzaGFycmF5PSIzMDEuNTkiIHN0cm9rZS1kYXNo
b2Zmc2V0PSIzMDEuNTkiIHN0eWxlPSJvcGFjaXR5OjAiLz4KICAgICAgICAgICAgICA8L3N2Zz4K
ICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJkb251dC1jZW50ZXIiPgogICAgICAgICAgICAgICAg
PHN0cm9uZyBjbGFzcz0iZG9udXQtcGN0IiBpZD0ic2VydmVyLXF1b3RhLXBjdCI+4oCUPC9zdHJv
bmc+CiAgICAgICAgICAgICAgICA8c3BhbiBjbGFzcz0iZG9udXQtc3ViIj7lt7LmtojogJc8L3Nw
YW4+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgICA8
ZGl2IGNsYXNzPSJxdW90YS1rdiI+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icXVvdGEtcm93
Ij48c3Bhbj7mnIjmgLvph4/kuIrpmZA8L3NwYW4+PHN0cm9uZyBpZD0ic2VydmVyLXF1b3RhIj7i
gJQ8L3N0cm9uZz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxz
cGFuPuacrOaciOW3sueUqDwvc3Bhbj48c3Ryb25nIGlkPSJ0b3RhbC11c2VkIj7igJQ8L3N0cm9u
Zz48L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuS4iuS8
oCAvIOS4i+i9vTwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItdXBkb3duIj7igJQ8L3N0cm9uZz48
L2Rpdj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJxdW90YS1yb3ciPjxzcGFuPuW9k+WJjeWJ
qeS9mTwvc3Bhbj48c3Ryb25nIGlkPSJzZXJ2ZXItcmVtYWluaW5nIiBjbGFzcz0iZ29vZCI+4oCU
PC9zdHJvbmc+PC9kaXY+CiAgICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPC9kaXY+CiAgICAg
ICAgPC9hcnRpY2xlPgoKICAgICAgICA8IS0tIEJvdHRvbS1SaWdodDogU2VydmVyIEhlYWx0aCAv
IHNpbmctYm94IFN0YXR1cyAoNXMgaW5kZXBlbmRlbnQgcG9sbGluZykgLS0+CiAgICAgICAgPGFy
dGljbGUgY2xhc3M9Im92LWNhcmQiIGFyaWEtbGFiZWw9IuacjeWKoeWZqOWBpeW6t+S4jiBzaW5n
LWJveCDnirbmgIEiPgogICAgICAgICAgPGRpdiBjbGFzcz0idi1sYWJlbCI+CiAgICAgICAgICAg
IDxkaXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweCI+CiAg
ICAgICAgICAgICAgPHNwYW4+c2luZy1ib3gg5pyN5YqhPC9zcGFuPgogICAgICAgICAgICAgIDxz
cGFuIGNsYXNzPSJiYWRnZSIgaWQ9InN5cy1zdGF0dXMtYmFkZ2UiPuajgOa1i+S4rTwvc3Bhbj4K
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGlkPSJzeXMtdXB0aW1lIj7igJQ8
L3NwYW4+CiAgICAgICAgICA8L2Rpdj4KICAgICAgICAgIDxkaXYgY2xhc3M9InN5cy1ncmlkIj4K
ICAgICAgICAgICAgPGRpdiBjbGFzcz0ic3lzLXBpbGwiPjxzcGFuPkNQVTwvc3Bhbj48c3Ryb25n
IGlkPSJzeXMtY3B1LXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlk
PSJzeXMtY3B1LWJhciIgc3R5bGU9IndpZHRoOjAlIj48L2k+PC9kaXY+PC9kaXY+CiAgICAgICAg
ICAgIDxkaXYgY2xhc3M9InN5cy1waWxsIj48c3Bhbj7lhoXlrZg8L3NwYW4+PHN0cm9uZyBpZD0i
c3lzLW1lbS12YWwiPuKAlDwvc3Ryb25nPjxkaXYgY2xhc3M9InN5cy1taW5pIj48aSBpZD0ic3lz
LW1lbS1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgICA8
ZGl2IGNsYXNzPSJzeXMtcGlsbCI+PHNwYW4+56OB55uYPC9zcGFuPjxzdHJvbmcgaWQ9InN5cy1k
aXNrLXZhbCI+4oCUPC9zdHJvbmc+PGRpdiBjbGFzcz0ic3lzLW1pbmkiPjxpIGlkPSJzeXMtZGlz
ay1iYXIiIHN0eWxlPSJ3aWR0aDowJSI+PC9pPjwvZGl2PjwvZGl2PgogICAgICAgICAgPC9kaXY+
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgaWQ9InN5cy1kZXRhaWwiPuato+WcqOmHh+mb
huacjeWKoeWZqOWBpeW6t+eKtuaAge+8iOavjyA1IOenkuWIt+aWsO+8ieKApjwvZGl2PgogICAg
ICAgIDwvYXJ0aWNsZT4KICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJzZWMtaGVhZCI+
CiAgICAgICAgPGRpdj4KICAgICAgICAgIDxoMiBpZD0idXNlcnMtdGl0bGUiPueUqOaIt+S4jumi
neW6pu+8iOKAlO+8iTwvaDI+CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiI+SHlzdGVyaWEy
IOS4jiBUVUlDIOa1gemHj+WQiOW5tue7n+iuoe+8m+mineW6piAwIEdCIOihqOekuuS4jemZkOmH
j++8iOWFseS6q+acjeWKoeWZqOaciOa1gemHj++8iTwvZGl2PgogICAgICAgIDwvZGl2PgogICAg
ICAgIDxkaXYgY2xhc3M9InNlYy1hY3Rpb25zIj4KICAgICAgICAgIDxkaXYgY2xhc3M9InNlZyIg
cm9sZT0iZ3JvdXAiIGFyaWEtbGFiZWw9IueUqOaIt+WIl+ihqOinhuWbvuWIh+aNoiI+CiAgICAg
ICAgICAgIDxidXR0b24gdHlwZT0iYnV0dG9uIiBjbGFzcz0iYWN0aXZlIiBpZD0ibW9kZS1jYXJk
Ij7ljaHniYfop4blm748L2J1dHRvbj4KICAgICAgICAgICAgPGJ1dHRvbiB0eXBlPSJidXR0b24i
IGlkPSJtb2RlLXRhYmxlIj7ooajmoLzop4blm748L2J1dHRvbj4KICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9
ImFkZC11c2VyLWJ0biI+77yLIOaWsOW7uueUqOaItzwvYnV0dG9uPgogICAgICAgIDwvZGl2Pgog
ICAgICA8L2Rpdj4KCiAgICAgIDxkaXYgY2xhc3M9InVzZXItY2FyZHMiIGlkPSJjYXJkcy1ib3gi
PgogICAgICAgIDxkaXYgY2xhc3M9ImVtcHR5LWJveCIgc3R5bGU9ImdyaWQtY29sdW1uOjEgLyAt
MSI+5q2j5Zyo6K+75Y+W55So5oi35pWw5o2u4oCmPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAg
PGRpdiBjbGFzcz0idGFibGUtd3JhcCIgaWQ9InRhYmxlLWJveCIgc3R5bGU9ImRpc3BsYXk6bm9u
ZSI+CiAgICAgICAgPHRhYmxlIGFyaWEtbGFiZWw9IueUqOaIt+a1gemHj+WSjOmZkOminSI+CiAg
ICAgICAgICA8dGhlYWQ+CiAgICAgICAgICAgIDx0cj4KICAgICAgICAgICAgICA8dGg+55So5oi3
PC90aD4KICAgICAgICAgICAgICA8dGg+54q25oCBPC90aD4KICAgICAgICAgICAgICA8dGg+5o6l
5YWl5pa55byPPC90aD4KICAgICAgICAgICAgICA8dGg+5aSH5rOoL+WIsOacny/mqKHlvI88L3Ro
PgogICAgICAgICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35LiK5Lyg5LiO5LiL6L295ZCI6K6h
Ij7lrp7ml7bpgJ/luqY8L3RoPgogICAgICAgICAgICAgIDx0aD7kuIrkvKAgLyDkuIvovb08L3Ro
PgogICAgICAgICAgICAgIDx0aCB0aXRsZT0i6K+l55So5oi35pys5ZGo5pyf5LiK5Lyg5LiO5LiL
6L295LmL5ZKMIj7kuKrkurrlt7LnlKg8L3RoPgogICAgICAgICAgICAgIDx0aD7mgLvmtYHph488
L3RoPgogICAgICAgICAgICAgIDx0aCBzdHlsZT0idGV4dC1hbGlnbjpyaWdodCI+566h55CGPC90
aD4KICAgICAgICAgICAgPC90cj4KICAgICAgICAgIDwvdGhlYWQ+CiAgICAgICAgICA8dGJvZHkg
aWQ9InRhYmxlLWJvZHkiPgogICAgICAgICAgICA8dHI+PHRkIGNvbHNwYW49IjkiIHN0eWxlPSJ0
ZXh0LWFsaWduOmNlbnRlcjtjb2xvcjp2YXIoLS1tdXRlZCk7cGFkZGluZzo0MHB4Ij7mraPlnKjo
r7vlj5bnlKjmiLfmlbDmja7igKY8L3RkPjwvdHI+CiAgICAgICAgICA8L3Rib2R5PgogICAgICAg
IDwvdGFibGU+CiAgICAgIDwvZGl2PgogICAgPC9zZWN0aW9uPgoKICAgIDwhLS0gVEFCIDI6IERJ
UkVDVCBSVUxFUyAoTEVGVC1SSUdIVCBTUExJVCkgLS0+CiAgICA8c2VjdGlvbiBjbGFzcz0idmll
dyIgaWQ9InRhYi1ydWxlcyI+CiAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLWhlYWQiPgogICAgICAg
IDxkaXY+CiAgICAgICAgICA8aDIgc3R5bGU9Im1hcmdpbjowO2ZvbnQtc2l6ZToxOHB4Ij7orrrm
loflupPkuI7moKHlm63nvZHnm7Tov57op4TliJk8L2gyPgogICAgICAgICAgPGRpdiBjbGFzcz0i
di1zdWIiIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+VlBTIOiHquaJmOeuoSBydWxlLXByb3ZpZGVy
IMK3IENsYXNoIFZlcmdlIOavjyA1IOWIhumSn+iHquWKqOeDreabtOaWsO+8jOaXoOmcgOmHjeWv
vOiuoumYhTwvZGl2PgogICAgICAgIDwvZGl2PgogICAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
ZmxleDtnYXA6OHB4O2FsaWduLWl0ZW1zOmNlbnRlcjtmbGV4LXdyYXA6d3JhcCI+CiAgICAgICAg
ICA8aW5wdXQgdHlwZT0iZmlsZSIgaWQ9ImRyLWZpbGUtaW5wdXQiIGFjY2VwdD0iLnlhbWwsLnlt
bCwuY3N2LC5qc29uIiBoaWRkZW4+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5
cGU9ImJ1dHRvbiIgaWQ9ImRyLWltcG9ydC1idG4iPuWvvOWFpeinhOWImTwvYnV0dG9uPgogICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQt
Y3N2LWJ0biI+5a+85Ye6IENTVjwvYnV0dG9uPgogICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRu
IHNtIiB0eXBlPSJidXR0b24iIGlkPSJkci1leHBvcnQtanNvbi1idG4iPuWvvOWHuiBKU09OPC9i
dXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAgIDwvZGl2PgoKICAgICAgPGRpdiBjbGFzcz0icnVs
ZXMtc3BsaXQiPgogICAgICAgIDxkaXYgY2xhc3M9InJ1bGVzLW5hdiIgaWQ9InJ1bGVzLW5hdiI+
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9InBhZGRpbmc6MTJweCI+5q2j5Zyo
5Yqg6L2955u06L+e6KeE5YiZ4oCmPC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBj
bGFzcz0icnVsZXMtZGV0YWlsIiBpZD0icnVsZXMtZGV0YWlsIj4KICAgICAgICAgIDxkaXYgY2xh
c3M9InYtc3ViIj7or7fpgInmi6nlt6bkvqfliIbnu4Tmn6XnnIvmmI7nu4Y8L2Rpdj4KICAgICAg
ICA8L2Rpdj4KICAgICAgPC9kaXY+CiAgICA8L3NlY3Rpb24+CgogICAgPCEtLSBUQUIgMzogQklM
TElORyAmIFNFVFRJTkdTIC0tPgogICAgPHNlY3Rpb24gY2xhc3M9InZpZXciIGlkPSJ0YWItc2V0
dGluZ3MiPgogICAgICA8Zm9ybSBjbGFzcz0iY2FyZC1wYW5lbCIgaWQ9InNldHRpbmdzLWZvcm0i
IHN0eWxlPSJtYXgtd2lkdGg6NTYwcHg7ZGlzcGxheTpncmlkO2dhcDoxNnB4Ij4KICAgICAgICA8
ZGl2PgogICAgICAgICAgPGgyIHN0eWxlPSJtYXJnaW46MDtmb250LXNpemU6MTdweCI+6LSm5Y2V
5ZGo5pyf5LiO6LaF6aKd562W55WlPC9oMj4KICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBz
dHlsZT0ibWFyZ2luLXRvcDo0cHgiPue7n+S4gOaMieWMl+S6rOaXtumXtO+8iFVUQys477yJ5omn
6KGM77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So5rWB6YeP
PC9kaXY+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAg
ICAgIDxsYWJlbCBmb3I9InNldC1xdW90YS10YiI+5pyN5Yqh5Zmo5pyI5rWB6YeP5LiK6ZmQ77yI
VELvvIk8L2xhYmVsPgogICAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9InNldC1xdW90
YS10YiIgdHlwZT0ibnVtYmVyIiBtaW49IjAuMDEiIHN0ZXA9IjAuMDEiIHZhbHVlPSI0IiBpbnB1
dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAgICAgICAgPGRpdiBjbGFzcz0iaGVscCI+5omA
5pyJ5LiN6ZmQ6aKd55So5oi35LiO566h55CG5ZGY5YWx5Lqr5q2k5pyI5rWB6YeP5rGg77yM5L+u
5pS55ZCO56uL5Y2z5pu05paw5o6n5Yi25Y+w5LiO6K6i6ZiF6L+b5bqm5p2h44CCPC9kaXY+CiAg
ICAgICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICAgIDxsYWJl
bCBmb3I9InNldC1yZXNldC1kYXkiPuavj+aciOi0puWNlemHjee9ruaXpe+8iDHigJMzMe+8jOWM
l+S6rOaXtumXtCBVVEMrOO+8iTwvbGFiZWw+CiAgICAgICAgICA8aW5wdXQgY2xhc3M9ImlucHV0
IiBpZD0ic2V0LXJlc2V0LWRheSIgdHlwZT0ibnVtYmVyIiBtaW49IjEiIG1heD0iMzEiIHN0ZXA9
IjEiIHZhbHVlPSIxIiBpbnB1dG1vZGU9Im51bWVyaWMiIHJlcXVpcmVkPgogICAgICAgICAgPGRp
diBjbGFzcz0iaGVscCI+6YGHIDIg5pyI5oiW5bCP5pyI6Ieq5Yqo5oyJ5b2T5pyI5pyA5ZCO5LiA
5aSp5aSE55CG77yb5L+u5pS56LSm5Y2V5pel5LiN5Lya5riF6Zu25b2T5YmN5ZGo5pyf5bey55So
5rWB6YeP77yM5paw6YeN572u5pel5LuO5LiL5Liq5ZGo5pyf55Sf5pWI44CCPC9kaXY+CiAgICAg
ICAgPC9kaXY+CgogICAgICAgIDxkaXYgY2xhc3M9InN3aXRjaC1yb3ciPgogICAgICAgICAgPGRp
dj4KICAgICAgICAgICAgPGRpdiBzdHlsZT0iZm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NjAw
Ij7otoXpop3oh6rliqjlgZznlKjmma7pgJrnlKjmiLc8L2Rpdj4KICAgICAgICAgICAgPGRpdiBj
bGFzcz0idi1zdWIiPuavjyAzMCDnp5Lmo4Dmn6XkuIDmrKHvvJvlvIDlkK/lkI7mma7pgJrnlKjm
iLfotoXpop3oh6rliqjlgZznlKjvvIzkuIvkuKrotKbljZXml6Xoh6rliqjmgaLlpI3vvIjnrqHn
kIblkZjkuI3lj5flvbHlk43vvIk8L2Rpdj4KICAgICAgICAgIDwvZGl2PgogICAgICAgICAgPGJ1
dHRvbiBjbGFzcz0ic3dpdGNoIiB0eXBlPSJidXR0b24iIGlkPSJzZXQtYXV0by1kaXNhYmxlIiBy
b2xlPSJzd2l0Y2giIGFyaWEtY2hlY2tlZD0iZmFsc2UiIGFyaWEtbGFiZWw9Iui2hemineiHquWK
qOWBnOeUqOaZrumAmueUqOaItyI+PC9idXR0b24+CiAgICAgICAgPC9kaXY+CgogICAgICAgIDxk
aXYgc3R5bGU9ImRpc3BsYXk6ZmxleDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50
OnNwYWNlLWJldHdlZW47Z2FwOjEycHgiPgogICAgICAgICAgPHNwYW4gY2xhc3M9InYtc3ViIiBp
ZD0ic2V0dGluZ3MtY3ljbGUtbm90ZSI+5b2T5YmN6LSm5Y2V5ZGo5pyf77ya4oCUPC9zcGFuPgog
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnkiIHR5cGU9InN1Ym1pdCIgaWQ9InNl
dHRpbmdzLXN1Ym1pdCI+5L+d5a2Y6K6+572uPC9idXR0b24+CiAgICAgICAgPC9kaXY+CiAgICAg
IDwvZm9ybT4KICAgIDwvc2VjdGlvbj4KICA8L2Rpdj4KCiAgPCEtLSBSaWdodCBTbGlkZS1vdmVy
IE1hbmFnZSBEcmF3ZXIgLS0+CiAgPGRpdiBjbGFzcz0iZHJhd2VyLW1hc2siIGlkPSJkcmF3ZXIt
bWFzayI+PC9kaXY+CiAgPGFzaWRlIGNsYXNzPSJkcmF3ZXIiIGlkPSJkcmF3ZXIiIGFyaWEtbGFi
ZWw9IueuoeeQhueUqOaItyIgYXJpYS1oaWRkZW49InRydWUiPgogICAgPGRpdiBjbGFzcz0iZHJh
d2VyLWhlYWQiPgogICAgICA8ZGl2IHN0eWxlPSJtaW4td2lkdGg6MCI+CiAgICAgICAgPHN0cm9u
ZyBzdHlsZT0iZm9udC1zaXplOjE3cHg7d29yZC1icmVhazpicmVhay1hbGwiIGlkPSJkLW5hbWUi
PuKAlDwvc3Ryb25nPgogICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIiBpZD0iZC1yb2xlIj7igJQ8
L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0
dG9uIiBpZD0iZC1jbG9zZSI+5YWz6ZetPC9idXR0b24+CiAgICA8L2Rpdj4KCiAgICA8Zm9ybSBj
bGFzcz0iZHJhd2VyLWZvcm0iIGlkPSJkcmF3ZXItZm9ybSI+CiAgICAgIDxkaXYgY2xhc3M9ImZp
ZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLW5vdGUiPuWkh+azqO+8iOacgOWkmiA2NCDlrZfv
vIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJkLW5vdGUiIG1heGxl
bmd0aD0iNjQiIHBsYWNlaG9sZGVyPSLkvovlpoLvvJroiI3lj4vlsI/mnY4iPgogICAgICA8L2Rp
dj4KCiAgICAgIDxkaXYgY2xhc3M9ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJkLXF1b3Rh
Ij7mtYHph4/pmZDpop3vvIhHQu+8jDAg6KGo56S65LiN6ZmQ6YeP77yJPC9sYWJlbD4KICAgICAg
ICA8aW5wdXQgY2xhc3M9ImlucHV0IiBpZD0iZC1xdW90YSIgdHlwZT0ibnVtYmVyIiBtaW49IjAi
IHN0ZXA9IjAuMSIgaW5wdXRtb2RlPSJkZWNpbWFsIiByZXF1aXJlZD4KICAgICAgICA8ZGl2IGNs
YXNzPSJoZWxwIj7kv67mlLnpop3luqbkuI3kvJrmuIXpmaTlt7LnlKjmtYHph4/vvJvosIPpq5jp
op3luqblkI7lm6DotoXpop3lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rpdj4K
ICAgICAgPC9kaXY+CgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVsIGZv
cj0iZC1tb2RlIj7orqLpmIXmqKHlvI/vvIjlkIzkuIDpk77mjqXvvIzliLfmlrDorqLpmIXljbPn
lJ/mlYjvvIk8L2xhYmVsPgogICAgICAgIDxzZWxlY3QgY2xhc3M9ImlucHV0IiBpZD0iZC1tb2Rl
Ij4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh5Zut5YWN5rWB77yI5LyY5YWI
IElQdjYgKyBRUS/lvq7kv6HliIbmtYHvvIk8L29wdGlvbj4KICAgICAgICAgIDxvcHRpb24gdmFs
dWU9Im5vcm1hbCI+5bi46KeE5YiG5rWB77yI5YWo6IqC54K5ICsg5Zu95YaF55u06L+eL+WbveWk
luS7o+eQhu+8iTwvb3B0aW9uPgogICAgICAgIDwvc2VsZWN0PgogICAgICA8L2Rpdj4KCiAgICAg
IDxkaXYgY2xhc3M9ImZpZWxkIiBpZD0iZC1leHAtZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9
ImQtZXhwIj7liLDmnJ/ml6XmnJ/vvIjljJfkuqzml7bpl7QgVVRDKzjvvIzlkKvlvZPlpKnvvIk8
L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAgICA8aW5wdXQg
Y2xhc3M9ImlucHV0IGRhdGUtdHJpZ2dlciIgaWQ9ImQtZXhwIiB0eXBlPSJ0ZXh0IiByZWFkb25s
eSBwbGFjZWhvbGRlcj0i5rC45LiN6L+H5pyf77yI54K55Ye76YCJ5oup5pel5pyf77yJIiBhdXRv
Y29tcGxldGU9Im9mZiI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1
dHRvbiIgaWQ9ImQtZXhwLWNsZWFyIj7muIXpmaQ8L2J1dHRvbj4KICAgICAgICA8L2Rpdj4KICAg
ICAgICA8ZGl2IGNsYXNzPSJoZWxwIj7nlZnnqbrooajnpLrmsLjkuI3ov4fmnJ/vvJvlu7bplb/l
iLDmnJ/ml6XlkI7lm6DliLDmnJ/lgZznlKjnmoTnlKjmiLflsIboh6rliqjmgaLlpI3jgII8L2Rp
dj4KICAgICAgPC9kaXY+CgogICAgICA8YnV0dG9uIGNsYXNzPSJidG4gcHJpbWFyeSIgdHlwZT0i
c3VibWl0IiBpZD0iZC1zYXZlIj7kv53lrZjotYTmlpnkv67mlLk8L2J1dHRvbj4KICAgIDwvZm9y
bT4KCiAgICA8ZGl2IGNsYXNzPSJkYW5nZXItem9uZSIgaWQ9ImQtZGFuZ2VyLXpvbmUiPgogICAg
ICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtd2VpZ2h0OjYwMDtjb2xvcjp2YXIoLS10
ZXh0KSI+6LSm5Y+35LiO5Yet6K+B5pON5L2cPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImhlbHAi
IHN0eWxlPSJtYXJnaW4tdG9wOi00cHgiPumHjee9ruWQjuaXp+iuoumYhemTvuaOpeS4juaXp+iK
gueCueWvhueggeWQjOaXtuS9nOW6n++8jOWkluS6uuWwhueri+WIu+aWree9keOAgjwvZGl2Pgog
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtcmVzZXQtYnRu
Ij7ph43nva7orqLpmIXkuI7lr4bnoIE8L2J1dHRvbj4KICAgICAgPGRpdiBjbGFzcz0iZGFuZ2Vy
LXJvdyI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJk
LXRvZ2dsZS1idG4iPuWBnOeUqOivpeeUqOaItzwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xh
c3M9ImJ0biBzbSBkYW5nZXIiIHR5cGU9ImJ1dHRvbiIgaWQ9ImQtZGVsZXRlLWJ0biI+5Yig6Zmk
6K+l55So5oi3PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9hc2lkZT4KCiAg
PCEtLSBDcmVhdGUgVXNlciBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iY3JlYXRlLWRpYWxvZyI+
CiAgICA8Zm9ybSBjbGFzcz0iZGlhbG9nLWJvZHkiIGlkPSJjcmVhdGUtZm9ybSI+CiAgICAgIDxo
MiBjbGFzcz0iZGlhbG9nLXRpdGxlIj7mlrDlu7rnlKjmiLc8L2gyPgogICAgICA8cCBjbGFzcz0i
ZGlhbG9nLWNvcHkiPuWIm+W7uuaIkOWKn+WQjuS8muiHquWKqOeUn+aIkOeLrOeri+iuoumYheWc
sOWdgOOAgUh5c3RlcmlhMiDkuI4gVFVJQyDnq6/lj6PjgII8L3A+CiAgICAgIDxkaXYgY2xhc3M9
ImZpZWxkIj4KICAgICAgICA8bGFiZWwgZm9yPSJjLXVzZXJuYW1lIj7nlKjmiLflkI08L2xhYmVs
PgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlkPSJjLXVzZXJuYW1lIiBtYXhsZW5ndGg9
IjMyIiBwYXR0ZXJuPSJbQS1aYS16MC05Xy1dezEsMzJ9IiBhdXRvY29tcGxldGU9Im9mZiIgcGxh
Y2Vob2xkZXI9IuS+i+WmgiBhbGljZSIgcmVxdWlyZWQ+CiAgICAgICAgPGRpdiBjbGFzcz0iaGVs
cCI+5Y+q6IO95YyF5ZCr5a2X5q+N44CB5pWw5a2X44CB5LiL5YiS57q/5ZKM6L+e5a2X56ym77yI
MeKAkzMyIOS9je+8ieOAgjwvZGl2PgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmll
bGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtcXVvdGEiPua1gemHj+mZkOmine+8iEdC77yMMCDo
oajnpLrkuI3pmZDph4/vvIk8L2xhYmVsPgogICAgICAgIDxpbnB1dCBjbGFzcz0iaW5wdXQiIGlk
PSJjLXF1b3RhIiB0eXBlPSJudW1iZXIiIG1pbj0iMCIgc3RlcD0iMC4xIiB2YWx1ZT0iMTAwIiBp
bnB1dG1vZGU9ImRlY2ltYWwiIHJlcXVpcmVkPgogICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFz
cz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9ImMtbm90ZSI+5aSH5rOo77yI5Y+v6YCJ77yM
5pyA5aSaIDY0IOWtl++8iTwvbGFiZWw+CiAgICAgICAgPGlucHV0IGNsYXNzPSJpbnB1dCIgaWQ9
ImMtbm90ZSIgbWF4bGVuZ3RoPSI2NCIgcGxhY2Vob2xkZXI9IuS+i+Wmgu+8muiIjeWPi+Wwj+ad
jiI+CiAgICAgIDwvZGl2PgogICAgICA8ZGl2IGNsYXNzPSJmaWVsZCI+CiAgICAgICAgPGxhYmVs
IGZvcj0iYy1tb2RlIj7orqLpmIXmqKHlvI88L2xhYmVsPgogICAgICAgIDxzZWxlY3QgY2xhc3M9
ImlucHV0IiBpZD0iYy1tb2RlIj4KICAgICAgICAgIDxvcHRpb24gdmFsdWU9ImNhbXB1cyI+5qCh
5Zut5YWN5rWB77yI5LyY5YWIIElQdjYgKyBRUS/lvq7kv6HliIbmtYHvvIk8L29wdGlvbj4KICAg
ICAgICAgIDxvcHRpb24gdmFsdWU9Im5vcm1hbCI+5bi46KeE5YiG5rWB77yI5YWo6IqC54K5ICsg
5Zu95YaF55u06L+eL+WbveWkluS7o+eQhu+8iTwvb3B0aW9uPgogICAgICAgIDwvc2VsZWN0Pgog
ICAgICA8L2Rpdj4KICAgICAgPGRpdiBjbGFzcz0iZmllbGQiPgogICAgICAgIDxsYWJlbCBmb3I9
ImMtZXhwIj7liLDmnJ/ml6XmnJ/vvIjlj6/pgInvvIzljJfkuqzml7bpl7QgVVRDKzjvvIzlkKvl
vZPlpKnvvIk8L2xhYmVsPgogICAgICAgIDxkaXYgY2xhc3M9ImlucHV0LXJvdyI+CiAgICAgICAg
ICA8aW5wdXQgY2xhc3M9ImlucHV0IGRhdGUtdHJpZ2dlciIgaWQ9ImMtZXhwIiB0eXBlPSJ0ZXh0
IiByZWFkb25seSBwbGFjZWhvbGRlcj0i5rC45LiN6L+H5pyf77yI54K55Ye76YCJ5oup5pel5pyf
77yJIiBhdXRvY29tcGxldGU9Im9mZiI+CiAgICAgICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20i
IHR5cGU9ImJ1dHRvbiIgaWQ9ImMtZXhwLWNsZWFyIj7muIXpmaQ8L2J1dHRvbj4KICAgICAgICA8
L2Rpdj4KICAgICAgPC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIj4KICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0iY3JlYXRl
LWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1h
cnkiIHR5cGU9InN1Ym1pdCIgaWQ9ImMtc3VibWl0Ij7liJvlu7rnlKjmiLc8L2J1dHRvbj4KICAg
ICAgPC9kaXY+CiAgICA8L2Zvcm0+CiAgPC9kaWFsb2c+CgogIDwhLS0gUmVzZXQgQ3JlZGVudGlh
bHMgQ29uZmlybWF0aW9uIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJyZXNldC1kaWFsb2ciPgog
ICAgPGRpdiBjbGFzcz0iZGlhbG9nLWJvZHkiPgogICAgICA8aDIgY2xhc3M9ImRpYWxvZy10aXRs
ZSI+6YeN572u6K6i6ZiF5LiO5a+G56CBPC9oMj4KICAgICAgPHAgY2xhc3M9ImRpYWxvZy1jb3B5
IiBpZD0icmVzZXQtY29weSI+PC9wPgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+
CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9InJl
c2V0LWRpYWxvZyI+5Y+W5raIPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIGRh
bmdlciIgdHlwZT0iYnV0dG9uIiBpZD0icmVzZXQtY29uZmlybSI+56Gu6K6k6YeN572uPC9idXR0
b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gUmVzZXQgQ3Jl
ZGVudGlhbHMgUmVzdWx0IERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJyZXNldC1yZXN1bHQtZGlh
bG9nIj4KICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1ib2R5Ij4KICAgICAgPGgyIGNsYXNzPSJkaWFs
b2ctdGl0bGUiPuaWsOiuoumYheW3sueUn+aIkDwvaDI+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ct
Y29weSIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5Ij7ml6forqLpmIXlnLDlnYDkuI7oioLngrnlr4bn
oIHlt7Lnq4vljbPlpLHmlYjvvIzor7flsIbkuIvmlrnmlrDorqLpmIXlnLDlnYDlj5Hnu5nnlKjm
iLfjgII8L3A+CiAgICAgIDxkaXYgY2xhc3M9Im1vbm8tYm94IiBpZD0icmVzZXQtcmVzdWx0LXVy
bCI+PC9kaXY+CiAgICAgIDxkaXYgY2xhc3M9ImRpYWxvZy1hY3Rpb25zIj4KICAgICAgICA8YnV0
dG9uIGNsYXNzPSJidG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1jbG9zZT0icmVzZXQtcmVzdWx0LWRp
YWxvZyI+5YWz6ZetPC9idXR0b24+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHByaW1hcnki
IHR5cGU9ImJ1dHRvbiIgaWQ9InJlc2V0LXJlc3VsdC1jb3B5LWJ0biI+5aSN5Yi25paw6K6i6ZiF
PC9idXR0b24+CiAgICAgIDwvZGl2PgogICAgPC9kaXY+CiAgPC9kaWFsb2c+CgogIDwhLS0gRGVs
ZXRlIENvbmZpcm1hdGlvbiBEaWFsb2cgLS0+CiAgPGRpYWxvZyBpZD0iZGVsZXRlLWRpYWxvZyI+
CiAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYm9keSI+CiAgICAgIDxoMiBjbGFzcz0iZGlhbG9nLXRp
dGxlIj7liKDpmaTnlKjmiLc8L2gyPgogICAgICA8cCBjbGFzcz0iZGlhbG9nLWNvcHkiIGlkPSJk
ZWxldGUtY29weSI+PC9wPgogICAgICA8ZGl2IGNsYXNzPSJkaWFsb2ctYWN0aW9ucyI+CiAgICAg
ICAgPGJ1dHRvbiBjbGFzcz0iYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtY2xvc2U9ImRlbGV0ZS1k
aWFsb2ciPuWPlua2iDwvYnV0dG9uPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBkYW5nZXIi
IHR5cGU9ImJ1dHRvbiIgaWQ9ImRlbGV0ZS1jb25maXJtIj7noa7orqTliKDpmaQ8L2J1dHRvbj4K
ICAgICAgPC9kaXY+CiAgICA8L2Rpdj4KICA8L2RpYWxvZz4KCiAgPCEtLSBJbXBvcnQgRGlyZWN0
IFJ1bGVzIERpYWxvZyAtLT4KICA8ZGlhbG9nIGlkPSJpbXBvcnQtZGlhbG9nIiBzdHlsZT0id2lk
dGg6bWluKDQ4MHB4LCBjYWxjKDEwMCUgLSAyOHB4KSkiPgogICAgPGRpdiBjbGFzcz0iZGlhbG9n
LWJvZHkiPgogICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7anVzdGlmeS1jb250ZW50OnNw
YWNlLWJldHdlZW47YWxpZ24taXRlbXM6Y2VudGVyO2dhcDo4cHgiPgogICAgICAgIDxoMiBjbGFz
cz0iZGlhbG9nLXRpdGxlIiBpZD0iaW1wLXRpdGxlIj7lr7zlhaXnm7Tov57op4TliJnvvIjmlK/m
jIHot6jliIbnu4TvvIk8L2gyPgogICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0i
YnV0dG9uIiBkYXRhLWNsb3NlPSJpbXBvcnQtZGlhbG9nIj7lhbPpl608L2J1dHRvbj4KICAgICAg
PC9kaXY+CiAgICAgIDxwIGNsYXNzPSJkaWFsb2ctY29weSIgaWQ9ImltcC1kZXNjIj7mlK/mjIHk
uIDmrKHlr7zlhaXlhajpg6ggNCDkuKrliIbnu4TvvIzoh6rliqjmj5Dlj5bmoLnln5/lkI3ljrvp
h43vvJvliIbnu4TlkI3lj6/loavkuK3mlofmiJboi7HmlocgSUTvvIznnIHnlaXliIbnu4Tml7bp
u5jorqTlvZLlhaXlvZPliY3liIbnu4TjgII8L3A+CiAgICAgIDxkaXYgc3R5bGU9ImRpc3BsYXk6
Z3JpZDtnYXA6OHB4Ij4KICAgICAgICA8ZGl2IGNsYXNzPSJpbXAtYm94Ij4KICAgICAgICAgIDxz
dHJvbmc+LmNzdu+8iOaOqOiNkCDCtyDot6jliIbnu4Tlhajph4/moLzlvI/vvIk8L3N0cm9uZz4K
ICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtZG9tYWluIiBzdHlsZT0ibWFyZ2luLXRvcDozcHgi
Pmdyb3VwLGRvbWFpbixsYWJlbCxlbmFibGVkPGJyPuS4reaWh+iuuuaWh+W6kyxodHRwczovL3d3
dy5jbmtpLm5ldCzkuK3lm73nn6XnvZEsMTxicj5jdXN0b20sbGliLm5ldS5lZHUuY24s5Lic5YyX
5aSn5a2m5Zu+5Lmm6aaGLDE8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAgICA8ZGl2IGNsYXNz
PSJpbXAtYm94Ij4KICAgICAgICAgIDxzdHJvbmc+Lmpzb27vvIjmnKzmjqfliLblj7DjgIzlr7zl
h7ogSlNPTuOAjeWFqOmHj+Wkh+S7ve+8iTwvc3Ryb25nPgogICAgICAgICAgPGRpdiBjbGFzcz0i
c2l0ZS1kb21haW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+5YyF5ZCrIDQg5Liq5YiG57uE55qE
6aKE6K6+5byA5YWz54q25oCB5LiO5YWo6YOo5paw5aKe6KeE5YiZ77yM5Y+v55u05o6l5LiA6ZSu
5Zue5a+8PC9kaXY+CiAgICAgICAgPC9kaXY+CiAgICAgICAgPGRpdiBjbGFzcz0iaW1wLWJveCI+
CiAgICAgICAgICA8c3Ryb25nPi55YW1sIC8gLnltbO+8iENsYXNoIOinhOWImeaWh+S7tu+8jOW9
kuWFpeW9k+WJjeWIhue7hO+8iTwvc3Ryb25nPgogICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1k
b21haW4iIHN0eWxlPSJtYXJnaW4tdG9wOjNweCI+LSBET01BSU4tU1VGRklYLGNua2kubmV0PGJy
Pi0gRE9NQUlOLGllZWV4cGxvcmUuaWVlZS5vcmc8L2Rpdj4KICAgICAgICA8L2Rpdj4KICAgICAg
PC9kaXY+CiAgICAgIDxsYWJlbCBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRl
cjtnYXA6OHB4O2ZvbnQtc2l6ZToxMnB4O2NvbG9yOnZhcigtLXRleHQpO2N1cnNvcjpwb2ludGVy
O3BhZGRpbmc6OHB4IDEwcHg7Ym9yZGVyLXJhZGl1czoxMHB4O2JhY2tncm91bmQ6dmFyKC0tc3Vy
ZmFjZS0yKSI+CiAgICAgICAgPGlucHV0IHR5cGU9ImNoZWNrYm94IiBpZD0iaW1wLW92ZXJ3cml0
ZSIgc3R5bGU9IndpZHRoOjE1cHg7aGVpZ2h0OjE1cHg7bWFyZ2luOjA7YWNjZW50LWNvbG9yOnZh
cigtLWFjY2VudCkiPgogICAgICAgIDxzcGFuPjxzdHJvbmc+6KaG55uW546w5pyJ5paw5aKe6KeE
5YiZ77yI5pW05py66L+Y5Y6f77yJPC9zdHJvbmc+PHNwYW4gY2xhc3M9InYtc3ViIiBzdHlsZT0i
ZGlzcGxheTpibG9jaztmb250LXNpemU6MTFweCI+5LiN5Yu+6YCJ5YiZ5aKe6YeP5ZCI5bm25bm2
5pu05paw5ZCM5Z+f5ZCN5p2h55uu77yb5Yu+6YCJ5bCG5riF56m65Y6f5pyJ5paw5aKe6KeE5YiZ
5bm25oyJ5paH5Lu26L+Y5Y6fPC9zcGFuPjwvc3Bhbj4KICAgICAgPC9sYWJlbD4KICAgICAgPGRp
diBjbGFzcz0iZGlhbG9nLWFjdGlvbnMiIHN0eWxlPSJqdXN0aWZ5LWNvbnRlbnQ6c3BhY2UtYmV0
d2VlbiI+CiAgICAgICAgPGJ1dHRvbiBjbGFzcz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGlkPSJp
bXAtY3N2LXRwbC1idG4iPuS4i+i9vSBDU1Yg5qih5p2/PC9idXR0b24+CiAgICAgICAgPGJ1dHRv
biBjbGFzcz0iYnRuIHByaW1hcnkgc20iIHR5cGU9ImJ1dHRvbiIgaWQ9ImltcC1waWNrLWZpbGUt
YnRuIj7pgInmi6nmlofku7blr7zlhaU8L2J1dHRvbj4KICAgICAgPC9kaXY+CiAgICA8L2Rpdj4K
ICA8L2RpYWxvZz4KCiAgPGRpdiBjbGFzcz0idG9hc3QiIGlkPSJ0b2FzdCIgYXJpYS1saXZlPSJw
b2xpdGUiPjwvZGl2PgoKICA8c2NyaXB0PgogICAgKCgpID0+IHsKICAgICAgJ3VzZSBzdHJpY3Qn
OwoKICAgICAgY29uc3QgJCA9IHNlbCA9PiBkb2N1bWVudC5xdWVyeVNlbGVjdG9yKHNlbCk7CiAg
ICAgIGNvbnN0ICQkID0gc2VsID0+IGRvY3VtZW50LnF1ZXJ5U2VsZWN0b3JBbGwoc2VsKTsKCiAg
ICAgIGNvbnN0IGNhcmRzQm94ID0gJCgnI2NhcmRzLWJveCcpOwogICAgICBjb25zdCB0YWJsZUJv
eCA9ICQoJyN0YWJsZS1ib3gnKTsKICAgICAgY29uc3QgdGFibGVCb2R5ID0gJCgnI3RhYmxlLWJv
ZHknKTsKICAgICAgY29uc3QgZHJhd2VyTWFzayA9ICQoJyNkcmF3ZXItbWFzaycpOwogICAgICBj
b25zdCBkcmF3ZXIgPSAkKCcjZHJhd2VyJyk7CiAgICAgIGNvbnN0IGNyZWF0ZURpYWxvZyA9ICQo
JyNjcmVhdGUtZGlhbG9nJyk7CiAgICAgIGNvbnN0IHJlc2V0RGlhbG9nID0gJCgnI3Jlc2V0LWRp
YWxvZycpOwogICAgICBjb25zdCByZXNldFJlc3VsdERpYWxvZyA9ICQoJyNyZXNldC1yZXN1bHQt
ZGlhbG9nJyk7CiAgICAgIGNvbnN0IGRlbGV0ZURpYWxvZyA9ICQoJyNkZWxldGUtZGlhbG9nJyk7
CiAgICAgIGNvbnN0IGltcG9ydERpYWxvZyA9ICQoJyNpbXBvcnQtZGlhbG9nJyk7CiAgICAgIGNv
bnN0IHJ1bGVzTmF2ID0gJCgnI3J1bGVzLW5hdicpOwogICAgICBjb25zdCBydWxlc0RldGFpbCA9
ICQoJyNydWxlcy1kZXRhaWwnKTsKCiAgICAgIGNvbnN0IHN0YXRlID0gewogICAgICAgIHVzZXJz
OiBbXSwKICAgICAgICB0b2RheUNuOiAnJywKICAgICAgICBhY3RpdmVUYWI6ICdtYWluJywKICAg
ICAgICB2aWV3TW9kZTogJ2NhcmQnLAogICAgICAgIGRyYXdlclVzZXI6IG51bGwsCiAgICAgICAg
cmVzZXRSZXN1bHRVcmw6ICcnLAogICAgICAgIGJ1c3k6IGZhbHNlLAogICAgICAgIGxvYWRpbmc6
IGZhbHNlLAogICAgICAgIHN5c0xvYWRpbmc6IGZhbHNlLAogICAgICAgIHNpZ25hdHVyZTogJycs
CiAgICAgICAgdXNlcnNEaXJlY3RTaWc6ICcnLAogICAgICAgIHNldHRpbmdzSHlkcmF0ZWQ6IGZh
bHNlLAogICAgICAgIHNldHRpbmdzRGlydHk6IGZhbHNlLAogICAgICAgIGF1dG9EaXNhYmxlOiBm
YWxzZSwKICAgICAgICB3YXZlOiBBcnJheSg2MCkuZmlsbCgwKSwKICAgICAgICBoaXN0VXNlcjog
JycsCiAgICAgICAgaGlzdFVzZXJTaWc6ICcnLAogICAgICAgIGhpc3RMb2FkaW5nOiBmYWxzZSwK
ICAgICAgICBoaXN0U2VyaWVzOiBbXSwKICAgICAgICBkckxvYWRlZDogZmFsc2UsCiAgICAgICAg
ZHJMb2FkaW5nOiBmYWxzZSwKICAgICAgICBkclNhdmluZzogZmFsc2UsCiAgICAgICAgZHJBY3Rp
dmVDYXQ6ICdjbl9wYXBlcnMnLAogICAgICAgIGRyRGF0YTogewogICAgICAgICAgcHJlc2V0czog
e30sCiAgICAgICAgICBlbmFibGVkX2dyb3VwczogWydjdXN0b20nXSwKICAgICAgICAgIGRpc2Fi
bGVkX2RvbWFpbnM6IFtdLAogICAgICAgICAgY3VzdG9tX2VudHJpZXM6IFtdLAogICAgICAgICAg
YWxsX2dyb3VwczogWydjbl9wYXBlcnMnLCAnZW5fcGFwZXJzJywgJ2NhbXB1c19jb21tb24nLCAn
Y3VzdG9tJ10KICAgICAgICB9CiAgICAgIH07CgogICAgICBsZXQgdG9hc3RUaW1lciA9IG51bGw7
CgogICAgICAvKiBUaGVtZSBwZXJzaXN0ZW5jZSAqLwogICAgICBmdW5jdGlvbiBhcHBseVRoZW1l
KHRoZW1lKSB7CiAgICAgICAgY29uc3QgaXNEYXJrID0gdGhlbWUgPT09ICdkYXJrJzsKICAgICAg
ICBpZiAoaXNEYXJrKSBkb2N1bWVudC5kb2N1bWVudEVsZW1lbnQuc2V0QXR0cmlidXRlKCdkYXRh
LXRoZW1lJywgJ2RhcmsnKTsKICAgICAgICBlbHNlIGRvY3VtZW50LmRvY3VtZW50RWxlbWVudC5y
ZW1vdmVBdHRyaWJ1dGUoJ2RhdGEtdGhlbWUnKTsKICAgICAgICAkKCcjdGhlbWUtYnRuJykudGV4
dENvbnRlbnQgPSBpc0RhcmsgPyAn5rWF6ImyJyA6ICfmt7HoibInOwogICAgICAgIHRyeSB7IGxv
Y2FsU3RvcmFnZS5zZXRJdGVtKCdzYl9hZG1pbl90aGVtZScsIGlzRGFyayA/ICdkYXJrJyA6ICds
aWdodCcpOyB9IGNhdGNoIChfKSB7fQogICAgICB9CiAgICAgIHRyeSB7CiAgICAgICAgYXBwbHlU
aGVtZShsb2NhbFN0b3JhZ2UuZ2V0SXRlbSgnc2JfYWRtaW5fdGhlbWUnKSA9PT0gJ2RhcmsnID8g
J2RhcmsnIDogJ2xpZ2h0Jyk7CiAgICAgIH0gY2F0Y2ggKF8pIHsKICAgICAgICBhcHBseVRoZW1l
KCdsaWdodCcpOwogICAgICB9CiAgICAgICQoJyN0aGVtZS1idG4nKS5hZGRFdmVudExpc3RlbmVy
KCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBpc0RhcmsgPSBkb2N1bWVudC5kb2N1bWVu
dEVsZW1lbnQuZ2V0QXR0cmlidXRlKCdkYXRhLXRoZW1lJykgPT09ICdkYXJrJzsKICAgICAgICBh
cHBseVRoZW1lKGlzRGFyayA/ICdsaWdodCcgOiAnZGFyaycpOwogICAgICB9KTsKCiAgICAgIC8q
IFRhYiBuYXZpZ2F0aW9uICovCiAgICAgIGZ1bmN0aW9uIHN3aXRjaFRhYih0YWJJZCkgewogICAg
ICAgIHN0YXRlLmFjdGl2ZVRhYiA9IHRhYklkOwogICAgICAgICQkKCcucGlsbC10YWInKS5mb3JF
YWNoKGJ0biA9PiBidG4uY2xhc3NMaXN0LnRvZ2dsZSgnYWN0aXZlJywgYnRuLmRhdGFzZXQudGFi
ID09PSB0YWJJZCkpOwogICAgICAgICQkKCcudmlldycpLmZvckVhY2godmlldyA9PiB2aWV3LmNs
YXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIHZpZXcuaWQgPT09IGB0YWItJHt0YWJJZH1gKSk7CiAg
ICAgICAgaWYgKHRhYklkID09PSAncnVsZXMnKSB7CiAgICAgICAgICBpZiAoIXN0YXRlLmRyTG9h
ZGVkKSBsb2FkRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIGVsc2UgcmVuZGVyRGlyZWN0UnVsZXMo
KTsKICAgICAgICB9CiAgICAgIH0KICAgICAgJCQoJy5waWxsLXRhYicpLmZvckVhY2goYnRuID0+
IGJ0bi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHN3aXRjaFRhYihidG4uZGF0YXNl
dC50YWIpKSk7CiAgICAgICQoJyNnb3RvLXNldHRpbmdzLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIo
J2NsaWNrJywgKCkgPT4gc3dpdGNoVGFiKCdzZXR0aW5ncycpKTsKCiAgICAgIC8qIEhlbHBlcnMg
Ki8KICAgICAgY29uc3QgZXNjYXBlSHRtbCA9IHZhbCA9PiBTdHJpbmcodmFsID8/ICcnKS5yZXBs
YWNlKC9bJjw+IiddL2csIGNoID0+ICgKICAgICAgICB7ICcmJzogJyZhbXA7JywgJzwnOiAnJmx0
OycsICc+JzogJyZndDsnLCAnIic6ICcmcXVvdDsnLCAiJyI6ICcmIzM5OycgfVtjaF0KICAgICAg
KSk7CgogICAgICBmdW5jdGlvbiBmb3JtYXRCeXRlcyh2YWwpIHsKICAgICAgICBjb25zdCBieXRl
cyA9IE51bWJlcih2YWwgfHwgMCk7CiAgICAgICAgY29uc3QgdW5pdHMgPSBbJ0InLCAnS0InLCAn
TUInLCAnR0InLCAnVEInXTsKICAgICAgICBpZiAoIU51bWJlci5pc0Zpbml0ZShieXRlcykgfHwg
Ynl0ZXMgPD0gMCkgcmV0dXJuICcwIEInOwogICAgICAgIGNvbnN0IGlkeCA9IE1hdGgubWluKE1h
dGguZmxvb3IoTWF0aC5sb2coYnl0ZXMpIC8gTWF0aC5sb2coMTAyNCkpLCB1bml0cy5sZW5ndGgg
LSAxKTsKICAgICAgICByZXR1cm4gYCR7KGJ5dGVzIC8gKDEwMjQgKiogaWR4KSkudG9GaXhlZChp
ZHggPCAzID8gMSA6IDIpfSAke3VuaXRzW2lkeF19YDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
Zm9ybWF0U3BlZWQodmFsKSB7CiAgICAgICAgaWYgKHZhbCA9PT0gbnVsbCB8fCB2YWwgPT09IHVu
ZGVmaW5lZCkgcmV0dXJuICfigJQnOwogICAgICAgIGNvbnN0IGJwcyA9IE51bWJlcih2YWwpOwog
ICAgICAgIGlmICghTnVtYmVyLmlzRmluaXRlKGJwcykgfHwgYnBzIDwgMCkgcmV0dXJuICfigJQn
OwogICAgICAgIGlmIChicHMgPCAxMDI0KSByZXR1cm4gYCR7TWF0aC5yb3VuZChicHMpfSBCL3Ng
OwogICAgICAgIHJldHVybiBgJHtmb3JtYXRCeXRlcyhicHMpfS9zYDsKICAgICAgfQoKICAgICAg
ZnVuY3Rpb24gZ2V0VG9kYXlDbigpIHsKICAgICAgICBpZiAoc3RhdGUudG9kYXlDbiAmJiAvXlxk
ezR9LVxkezJ9LVxkezJ9JC8udGVzdChzdGF0ZS50b2RheUNuKSkgcmV0dXJuIHN0YXRlLnRvZGF5
Q247CiAgICAgICAgcmV0dXJuIG5ldyBEYXRlKERhdGUubm93KCkgKyA4ICogMzYwMCAqIDEwMDAp
LnRvSVNPU3RyaW5nKCkuc2xpY2UoMCwgMTApOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwYXJz
ZVltZFV0YyhzdHIpIHsKICAgICAgICBjb25zdCBtID0gL14oXGR7NH0pLShcZHsyfSktKFxkezJ9
KSQvLmV4ZWMoc3RyIHx8ICcnKTsKICAgICAgICBpZiAoIW0pIHJldHVybiBudWxsOwogICAgICAg
IHJldHVybiBEYXRlLlVUQyhOdW1iZXIobVsxXSksIE51bWJlcihtWzJdKSAtIDEsIE51bWJlciht
WzNdKSk7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIGV4cGlyeUJhZGdlSHRtbCh1c2VyKSB7CiAg
ICAgICAgaWYgKHVzZXIuaXNfYWRtaW4gfHwgIXVzZXIuZXhwaXJlc19hdCkgcmV0dXJuICcnOwog
ICAgICAgIGNvbnN0IGV4cE1zID0gcGFyc2VZbWRVdGModXNlci5leHBpcmVzX2F0KTsKICAgICAg
ICBjb25zdCB0b2RheU1zID0gcGFyc2VZbWRVdGMoZ2V0VG9kYXlDbigpKTsKICAgICAgICBpZiAo
ZXhwTXMgPT09IG51bGwgfHwgdG9kYXlNcyA9PT0gbnVsbCkgewogICAgICAgICAgcmV0dXJuIGA8
c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAke2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08
L3NwYW4+YDsKICAgICAgICB9CiAgICAgICAgY29uc3QgZGF5cyA9IE1hdGgucm91bmQoKGV4cE1z
IC0gdG9kYXlNcykgLyA4NjQwMDAwMCk7CiAgICAgICAgaWYgKGRheXMgPCAwKSByZXR1cm4gYDxz
cGFuIGNsYXNzPSJiYWRnZSBkYW5nZXIiPuW3sui/h+acnyAke2VzY2FwZUh0bWwodXNlci5leHBp
cmVzX2F0KX08L3NwYW4+YDsKICAgICAgICBpZiAoZGF5cyA9PT0gMCkgcmV0dXJuIGA8c3BhbiBj
bGFzcz0iYmFkZ2Ugd2FybiI+5LuK5pel5Yiw5pyfICR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNf
YXQpfTwvc3Bhbj5gOwogICAgICAgIGlmIChkYXlzIDw9IDcpIHJldHVybiBgPHNwYW4gY2xhc3M9
ImJhZGdlIHdhcm4iPiR7ZXNjYXBlSHRtbCh1c2VyLmV4cGlyZXNfYXQpfSDCtyDliakke2RheXN9
5aSpPC9zcGFuPmA7CiAgICAgICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UiPuWIsOacnyAk
e2VzY2FwZUh0bWwodXNlci5leHBpcmVzX2F0KX08L3NwYW4+YDsKICAgICAgfQoKICAgICAgZnVu
Y3Rpb24gc3RhdHVzQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAodXNlci5lbmFibGVkKSBy
ZXR1cm4gJzxzcGFuIGNsYXNzPSJiYWRnZSBnb29kIj7lkK/nlKjkuK08L3NwYW4+JzsKICAgICAg
ICBjb25zdCByZWFzb25NYXAgPSB7IG1hbnVhbDogJ+aJi+WKqOWBnOeUqCcsIHF1b3RhOiAn6LaF
6aKd5YGc55SoJywgZXhwaXJlZDogJ+WIsOacn+WBnOeUqCcgfTsKICAgICAgICBjb25zdCBsYWJl
bCA9IHJlYXNvbk1hcFt1c2VyLmRpc2FibGVkX3JlYXNvbl0gfHwgJ+W3suWBnOeUqCc7CiAgICAg
ICAgcmV0dXJuIGA8c3BhbiBjbGFzcz0iYmFkZ2UgZGFuZ2VyIj4ke2xhYmVsfTwvc3Bhbj5gOwog
ICAgICB9CgogICAgICBmdW5jdGlvbiBtb2RlQmFkZ2VIdG1sKHVzZXIpIHsKICAgICAgICBpZiAo
dXNlci5zdWJfbW9kZSA9PT0gJ25vcm1hbCcpIHJldHVybiAnPHNwYW4gY2xhc3M9ImJhZGdlIGFj
Y2VudCI+5bi46KeE5YiG5rWBPC9zcGFuPic7CiAgICAgICAgcmV0dXJuICc8c3BhbiBjbGFzcz0i
YmFkZ2UiPuagoeWbreWFjea1gTwvc3Bhbj4nOwogICAgICB9CgogICAgICBmdW5jdGlvbiBwb3J0
c1RleHQodXNlcikgewogICAgICAgIGNvbnN0IHBhcnRzID0gW2BIeTIgJHt1c2VyLmh5c3Rlcmlh
Ml9wb3J0fWBdOwogICAgICAgIGlmICh1c2VyLnR1aWNfcG9ydCkgcGFydHMucHVzaChgVFVJQyAk
e3VzZXIudHVpY19wb3J0fWApOwogICAgICAgIHJldHVybiBwYXJ0cy5qb2luKCcgwrcgJyk7CiAg
ICAgIH0KCiAgICAgIGZ1bmN0aW9uIHF1b3RhUGFydHModXNlcikgewogICAgICAgIGNvbnN0IHRv
dGFsID0gTnVtYmVyKHVzZXIuZGlzcGxheV90b3RhbF9ieXRlcyB8fCAwKTsKICAgICAgICBjb25z
dCB1c2VkID0gTnVtYmVyKHVzZXIuZGlzcGxheV91c2VkX2J5dGVzIHx8IDApOwogICAgICAgIGNv
bnN0IHBjdCA9IHRvdGFsID4gMCA/IE1hdGgubWluKDEwMCwgKHVzZWQgLyB0b3RhbCkgKiAxMDAp
IDogMDsKICAgICAgICBjb25zdCBsZXZlbCA9IHBjdCA+PSAxMDAgPyAnZGFuZ2VyJyA6IHBjdCA+
PSA4MCA/ICd3YXJuJyA6ICcnOwogICAgICAgIHJldHVybiB7IHRvdGFsLCB1c2VkLCBwY3QsIGxl
dmVsIH07CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHRvYXN0KG1zZywgaXNFcnJvciA9IGZhbHNl
KSB7CiAgICAgICAgY29uc3QgZWwgPSAkKCcjdG9hc3QnKTsKICAgICAgICBlbC50ZXh0Q29udGVu
dCA9IG1zZzsKICAgICAgICBlbC5jbGFzc05hbWUgPSBgdG9hc3Qgc2hvdyR7aXNFcnJvciA/ICcg
ZXJyb3InIDogJyd9YDsKICAgICAgICBjbGVhclRpbWVvdXQodG9hc3RUaW1lcik7CiAgICAgICAg
dG9hc3RUaW1lciA9IHNldFRpbWVvdXQoKCkgPT4geyBlbC5jbGFzc05hbWUgPSAndG9hc3QnOyB9
LCAyODAwKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gc2V0RXJyb3IobXNnID0gJycpIHsKICAg
ICAgICBjb25zdCBwYW5lbCA9ICQoJyNlcnJvci1wYW5lbCcpOwogICAgICAgIGNvbnN0IGRvdCA9
ICQoJyNjb25uLWRvdCcpOwogICAgICAgIHBhbmVsLnRleHRDb250ZW50ID0gbXNnOwogICAgICAg
IHBhbmVsLnN0eWxlLmRpc3BsYXkgPSBtc2cgPyAnYmxvY2snIDogJ25vbmUnOwogICAgICAgIGRv
dC5jbGFzc0xpc3QudG9nZ2xlKCdlcnJvcicsIEJvb2xlYW4obXNnKSk7CiAgICAgIH0KCiAgICAg
IGFzeW5jIGZ1bmN0aW9uIGNvcHlUZXh0KHRleHQsIHN1Y2Nlc3NNc2cpIHsKICAgICAgICB0cnkg
ewogICAgICAgICAgaWYgKG5hdmlnYXRvci5jbGlwYm9hcmQgJiYgbmF2aWdhdG9yLmNsaXBib2Fy
ZC53cml0ZVRleHQpIHsKICAgICAgICAgICAgYXdhaXQgbmF2aWdhdG9yLmNsaXBib2FyZC53cml0
ZVRleHQodGV4dCk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0aHJvdyBuZXcgRXJy
b3IoJ2ZhbGxiYWNrJyk7CiAgICAgICAgICB9CiAgICAgICAgICBpZiAoc3VjY2Vzc01zZykgdG9h
c3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAgICAgICB9IGNhdGNoIChf
KSB7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBjb25zdCBhcmVhID0gZG9jdW1lbnQuY3Jl
YXRlRWxlbWVudCgndGV4dGFyZWEnKTsKICAgICAgICAgICAgYXJlYS52YWx1ZSA9IHRleHQ7CiAg
ICAgICAgICAgIGFyZWEuc3R5bGUucG9zaXRpb24gPSAnZml4ZWQnOwogICAgICAgICAgICBhcmVh
LnN0eWxlLm9wYWNpdHkgPSAnMCc7CiAgICAgICAgICAgIGRvY3VtZW50LmJvZHkuYXBwZW5kQ2hp
bGQoYXJlYSk7CiAgICAgICAgICAgIGFyZWEuc2VsZWN0KCk7CiAgICAgICAgICAgIGRvY3VtZW50
LmV4ZWNDb21tYW5kKCdjb3B5Jyk7CiAgICAgICAgICAgIGFyZWEucmVtb3ZlKCk7CiAgICAgICAg
ICAgIGlmIChzdWNjZXNzTXNnKSB0b2FzdChzdWNjZXNzTXNnKTsKICAgICAgICAgICAgcmV0dXJu
IHRydWU7CiAgICAgICAgICB9IGNhdGNoIChfXykgewogICAgICAgICAgICB0b2FzdCgn5aSN5Yi2
5aSx6LSl77yM6K+35omL5Yqo5aSN5Yi2JywgdHJ1ZSk7CiAgICAgICAgICAgIHJldHVybiBmYWxz
ZTsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHJl
cXVlc3QocGF0aCwgb3B0aW9ucyA9IHt9KSB7CiAgICAgICAgY29uc3QgaGVhZGVycyA9IHsgQWNj
ZXB0OiAnYXBwbGljYXRpb24vanNvbicsIC4uLihvcHRpb25zLmhlYWRlcnMgfHwge30pIH07CiAg
ICAgICAgaWYgKG9wdGlvbnMubWV0aG9kICYmIG9wdGlvbnMubWV0aG9kICE9PSAnR0VUJykgewog
ICAgICAgICAgaGVhZGVyc1snWC1TQi1BZG1pbiddID0gJzEnOwogICAgICAgICAgaGVhZGVyc1sn
Q29udGVudC1UeXBlJ10gPSAnYXBwbGljYXRpb24vanNvbic7CiAgICAgICAgfQogICAgICAgIGNv
bnN0IHJlc3AgPSBhd2FpdCBmZXRjaChgYXBpJHtwYXRofWAsIHsKICAgICAgICAgIGNhY2hlOiAn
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
ZyA9IGZhbHNlOwogICAgICAgIH0KICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rpb24gbXV0YXRl
KHBhdGgsIG1ldGhvZCwgYm9keSwgc3VjY2Vzc01zZykgewogICAgICAgIGlmIChzdGF0ZS5idXN5
KSByZXR1cm4gbnVsbDsKICAgICAgICBzdGF0ZS5idXN5ID0gdHJ1ZTsKICAgICAgICB0cnkgewog
ICAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgcmVxdWVzdChwYXRoLCB7CiAgICAgICAgICAgIG1l
dGhvZCwKICAgICAgICAgICAgYm9keTogYm9keSA9PT0gdW5kZWZpbmVkID8gdW5kZWZpbmVkIDog
SlNPTi5zdHJpbmdpZnkoYm9keSkKICAgICAgICAgIH0pOwogICAgICAgICAgaWYgKHN1Y2Nlc3NN
c2cpIHRvYXN0KHN1Y2Nlc3NNc2cpOwogICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAg
ICAgIHJldHVybiByZXMgfHwgeyBvazogdHJ1ZSB9OwogICAgICAgIH0gY2F0Y2ggKGVycikgewog
ICAgICAgICAgdG9hc3QoZXJyLm1lc3NhZ2UsIHRydWUpOwogICAgICAgICAgcmV0dXJuIG51bGw7
CiAgICAgICAgfSBmaW5hbGx5IHsKICAgICAgICAgIHN0YXRlLmJ1c3kgPSBmYWxzZTsKICAgICAg
ICB9CiAgICAgIH0KCiAgICAgIC8qIFZpZXcgTW9kZSBUb2dnbGUgKi8KICAgICAgZnVuY3Rpb24g
c2V0Vmlld01vZGUobW9kZSkgewogICAgICAgIHN0YXRlLnZpZXdNb2RlID0gbW9kZTsKICAgICAg
ICBjYXJkc0JveC5zdHlsZS5kaXNwbGF5ID0gbW9kZSA9PT0gJ2NhcmQnID8gJ2dyaWQnIDogJ25v
bmUnOwogICAgICAgIHRhYmxlQm94LnN0eWxlLmRpc3BsYXkgPSBtb2RlID09PSAndGFibGUnID8g
J2Jsb2NrJyA6ICdub25lJzsKICAgICAgICAkKCcjbW9kZS1jYXJkJykuY2xhc3NMaXN0LnRvZ2ds
ZSgnYWN0aXZlJywgbW9kZSA9PT0gJ2NhcmQnKTsKICAgICAgICAkKCcjbW9kZS10YWJsZScpLmNs
YXNzTGlzdC50b2dnbGUoJ2FjdGl2ZScsIG1vZGUgPT09ICd0YWJsZScpOwogICAgICB9CiAgICAg
ICQoJyNtb2RlLWNhcmQnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHNldFZpZXdN
b2RlKCdjYXJkJykpOwogICAgICAkKCcjbW9kZS10YWJsZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgKCkgPT4gc2V0Vmlld01vZGUoJ3RhYmxlJykpOwoKICAgICAgLyogTWFuYWdlIERyYXdl
ciAqLwogICAgICBmdW5jdGlvbiBvcGVuRHJhd2VyKHVzZXIpIHsKICAgICAgICBzdGF0ZS5kcmF3
ZXJVc2VyID0gdXNlci51c2VybmFtZTsKICAgICAgICAkKCcjZC1uYW1lJykudGV4dENvbnRlbnQg
PSB1c2VyLnVzZXJuYW1lOwogICAgICAgICQoJyNkLXJvbGUnKS50ZXh0Q29udGVudCA9IGAke3Vz
ZXIuaXNfYWRtaW4gPyAn566h55CG5ZGYJyA6ICfmma7pgJrnlKjmiLcnfSDCtyAke3BvcnRzVGV4
dCh1c2VyKX1gOwogICAgICAgICQoJyNkLW5vdGUnKS52YWx1ZSA9IHVzZXIubm90ZSB8fCAnJzsK
ICAgICAgICAkKCcjZC1xdW90YScpLnZhbHVlID0gdXNlci5xdW90YV9nYiA/PyAwOwogICAgICAg
ICQoJyNkLW1vZGUnKS52YWx1ZSA9IHVzZXIuc3ViX21vZGUgPT09ICdub3JtYWwnID8gJ25vcm1h
bCcgOiAnY2FtcHVzJzsKICAgICAgICAkKCcjZC1leHAnKS52YWx1ZSA9IHVzZXIuaXNfYWRtaW4g
PyAnJyA6ICh1c2VyLmV4cGlyZXNfYXQgfHwgJycpOwoKICAgICAgICAkKCcjZC1leHAtZmllbGQn
KS5zdHlsZS5kaXNwbGF5ID0gdXNlci5pc19hZG1pbiA/ICdub25lJyA6ICdmbGV4JzsKICAgICAg
ICAkKCcjZC1kYW5nZXItem9uZScpLnN0eWxlLmRpc3BsYXkgPSB1c2VyLmlzX2FkbWluID8gJ25v
bmUnIDogJ2dyaWQnOwogICAgICAgICQoJyNkLXRvZ2dsZS1idG4nKS50ZXh0Q29udGVudCA9IHVz
ZXIuZW5hYmxlZCA/ICflgZznlKjor6XnlKjmiLcnIDogJ+WQr+eUqOivpeeUqOaItyc7CgogICAg
ICAgIGRyYXdlck1hc2suY2xhc3NMaXN0LmFkZCgnb3BlbicpOwogICAgICAgIGRyYXdlci5jbGFz
c0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHJhd2VyLnNldEF0dHJpYnV0ZSgnYXJpYS1oaWRk
ZW4nLCAnZmFsc2UnKTsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gY2xvc2VEcmF3ZXIoKSB7CiAg
ICAgICAgY2xvc2VEYXRlUGlja2VyKCk7CiAgICAgICAgc3RhdGUuZHJhd2VyVXNlciA9IG51bGw7
CiAgICAgICAgZHJhd2VyTWFzay5jbGFzc0xpc3QucmVtb3ZlKCdvcGVuJyk7CiAgICAgICAgZHJh
d2VyLmNsYXNzTGlzdC5yZW1vdmUoJ29wZW4nKTsKICAgICAgICBkcmF3ZXIuc2V0QXR0cmlidXRl
KCdhcmlhLWhpZGRlbicsICd0cnVlJyk7CiAgICAgIH0KCiAgICAgIC8qIEN1c3RvbSAzLVN0ZXAg
Q2FsZW5kYXIgUGlja2VyIChZZWFyIDIwMjUtOTk5OSAtPiBNb250aCAtPiBEYXkpICovCiAgICAg
IGNvbnN0IERQX01JTl9ZRUFSID0gMjAyNTsKICAgICAgY29uc3QgRFBfTUFYX1lFQVIgPSA5OTk5
OwogICAgICBjb25zdCBkcE1hc2sgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdkaXYnKTsKICAg
ICAgZHBNYXNrLmNsYXNzTmFtZSA9ICdkcC1tYXNrJzsKICAgICAgY29uc3QgZHBFbCA9IGRvY3Vt
ZW50LmNyZWF0ZUVsZW1lbnQoJ2RpdicpOwogICAgICBkcEVsLmNsYXNzTmFtZSA9ICdkcC1wb3Bv
dmVyJzsKICAgICAgZHBFbC5zZXRBdHRyaWJ1dGUoJ3JvbGUnLCAnZGlhbG9nJyk7CiAgICAgIGRw
RWwuc2V0QXR0cmlidXRlKCdhcmlhLWxhYmVsJywgJ+mAieaLqeWIsOacn+aXpeacnycpOwogICAg
ICBjb25zdCBkcCA9IHsgb3BlbjogZmFsc2UsIHRhcmdldDogbnVsbCwgbW9kZTogJ2RheScsIHZp
ZXdZZWFyOiAyMDI1LCB2aWV3TW9udGg6IDEsIHllYXJQYWdlU3RhcnQ6IDIwMjUgfTsKCiAgICAg
IGZ1bmN0aW9uIHBhcnNlWW1kUGFydHMoc3RyKSB7CiAgICAgICAgY29uc3QgbSA9IC9eKFxkezR9
KS0oXGR7Mn0pLShcZHsyfSkkLy5leGVjKHN0ciB8fCAnJyk7CiAgICAgICAgaWYgKCFtKSByZXR1
cm4gbnVsbDsKICAgICAgICByZXR1cm4gW051bWJlcihtWzFdKSwgTnVtYmVyKG1bMl0pLCBOdW1i
ZXIobVszXSldOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGZtdFltZCh5LCBtLCBkKSB7CiAgICAg
ICAgcmV0dXJuIGAke1N0cmluZyh5KS5wYWRTdGFydCg0LCAnMCcpfS0ke1N0cmluZyhtKS5wYWRT
dGFydCgyLCAnMCcpfS0ke1N0cmluZyhkKS5wYWRTdGFydCgyLCAnMCcpfWA7CiAgICAgIH0KICAg
ICAgZnVuY3Rpb24gZGF5c0luTW9udGgoeSwgbSkgewogICAgICAgIHJldHVybiBuZXcgRGF0ZShE
YXRlLlVUQyh5LCBtLCAwKSkuZ2V0VVRDRGF0ZSgpOwogICAgICB9CiAgICAgIGZ1bmN0aW9uIGFk
ZERheXNDbGFtcGVkKHltZCwgZGVsdGFEYXlzKSB7CiAgICAgICAgY29uc3QgcGFydHMgPSBwYXJz
ZVltZFBhcnRzKHltZCk7CiAgICAgICAgaWYgKCFwYXJ0cykgcmV0dXJuIHltZDsKICAgICAgICBj
b25zdCBkdCA9IG5ldyBEYXRlKERhdGUuVVRDKHBhcnRzWzBdLCBwYXJ0c1sxXSAtIDEsIHBhcnRz
WzJdICsgZGVsdGFEYXlzKSk7CiAgICAgICAgaWYgKGR0LmdldFVUQ0Z1bGxZZWFyKCkgPiBEUF9N
QVhfWUVBUikgcmV0dXJuICc5OTk5LTEyLTMxJzsKICAgICAgICByZXR1cm4gZm10WW1kKGR0Lmdl
dFVUQ0Z1bGxZZWFyKCksIGR0LmdldFVUQ01vbnRoKCkgKyAxLCBkdC5nZXRVVENEYXRlKCkpOwog
ICAgICB9CiAgICAgIGZ1bmN0aW9uIGFkZFllYXJzQ2xhbXBlZCh5bWQsIGRlbHRhWWVhcnMpIHsK
ICAgICAgICBjb25zdCBwYXJ0cyA9IHBhcnNlWW1kUGFydHMoeW1kKTsKICAgICAgICBpZiAoIXBh
cnRzKSByZXR1cm4geW1kOwogICAgICAgIGNvbnN0IG55ID0gcGFydHNbMF0gKyBkZWx0YVllYXJz
OwogICAgICAgIGlmIChueSA+IERQX01BWF9ZRUFSKSByZXR1cm4gJzk5OTktMTItMzEnOwogICAg
ICAgIGNvbnN0IG5kID0gTWF0aC5taW4ocGFydHNbMl0sIGRheXNJbk1vbnRoKG55LCBwYXJ0c1sx
XSkpOwogICAgICAgIHJldHVybiBmbXRZbWQobnksIHBhcnRzWzFdLCBuZCk7CiAgICAgIH0KICAg
ICAgZnVuY3Rpb24geWVhclBhZ2VTdGFydEZvcih5ZWFyKSB7CiAgICAgICAgY29uc3QgY2xhbXBl
ZCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1pbihEUF9NQVhfWUVBUiwgeWVhcikpOwog
ICAgICAgIGNvbnN0IHN0YXJ0ID0gRFBfTUlOX1lFQVIgKyBNYXRoLmZsb29yKChjbGFtcGVkIC0g
RFBfTUlOX1lFQVIpIC8gMTIpICogMTI7CiAgICAgICAgcmV0dXJuIE1hdGgubWluKERQX01BWF9Z
RUFSIC0gMTEsIHN0YXJ0KTsKICAgICAgfQogICAgICBmdW5jdGlvbiBwb3NpdGlvbkRhdGVQaWNr
ZXIoKSB7CiAgICAgICAgaWYgKCFkcC5vcGVuIHx8ICFkcC50YXJnZXQpIHJldHVybjsKICAgICAg
ICBjb25zdCByZWN0ID0gZHAudGFyZ2V0LmdldEJvdW5kaW5nQ2xpZW50UmVjdCgpOwogICAgICAg
IGNvbnN0IHB3ID0gMjk2OwogICAgICAgIGNvbnN0IHBoID0gZHBFbC5vZmZzZXRIZWlnaHQgfHwg
MzIwOwogICAgICAgIGNvbnN0IGxlZnQgPSBNYXRoLm1heCgxMiwgTWF0aC5taW4od2luZG93Lmlu
bmVyV2lkdGggLSBwdyAtIDEyLCByZWN0LmxlZnQpKTsKICAgICAgICBjb25zdCBzcGFjZUJlbG93
ID0gd2luZG93LmlubmVySGVpZ2h0IC0gcmVjdC5ib3R0b207CiAgICAgICAgY29uc3QgdG9wID0g
c3BhY2VCZWxvdyA+PSBwaCArIDEwCiAgICAgICAgICA/IHJlY3QuYm90dG9tICsgNgogICAgICAg
ICAgOiBNYXRoLm1heCgxMiwgcmVjdC50b3AgLSBwaCAtIDYpOwogICAgICAgIGRwRWwuc3R5bGUu
bGVmdCA9IGAke01hdGgucm91bmQobGVmdCl9cHhgOwogICAgICAgIGRwRWwuc3R5bGUudG9wID0g
YCR7TWF0aC5yb3VuZCh0b3ApfXB4YDsKICAgICAgfQogICAgICBmdW5jdGlvbiByZW5kZXJEYXRl
UGlja2VyKCkgewogICAgICAgIGNvbnN0IHRvZGF5Q24gPSBnZXRUb2RheUNuKCk7CiAgICAgICAg
Y29uc3QgdFBhcnRzID0gcGFyc2VZbWRQYXJ0cyh0b2RheUNuKSB8fCBbMjAyNSwgMSwgMV07CiAg
ICAgICAgY29uc3QgW3RZLCB0TV0gPSB0UGFydHM7CiAgICAgICAgY29uc3QgbWluQWN0aXZlWWVh
ciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCB0WSk7CiAgICAgICAgY29uc3Qgc2VsVmFsID0gZHAu
dGFyZ2V0ID8gZHAudGFyZ2V0LnZhbHVlLnRyaW0oKSA6ICcnOwogICAgICAgIGNvbnN0IHNlbFBh
cnRzID0gcGFyc2VZbWRQYXJ0cyhzZWxWYWwpOwogICAgICAgIGxldCBoZWFkSHRtbCA9ICcnOwog
ICAgICAgIGxldCBib2R5SHRtbCA9ICcnOwoKICAgICAgICBpZiAoZHAubW9kZSA9PT0gJ3llYXIn
KSB7CiAgICAgICAgICBjb25zdCBzdGFydCA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBNYXRoLm1p
bihEUF9NQVhfWUVBUiAtIDExLCBkcC55ZWFyUGFnZVN0YXJ0KSk7CiAgICAgICAgICBkcC55ZWFy
UGFnZVN0YXJ0ID0gc3RhcnQ7CiAgICAgICAgICBjb25zdCBlbmQgPSBzdGFydCArIDExOwogICAg
ICAgICAgaGVhZEh0bWwgPSBgCiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLW5hdi1ncm91cCI+
CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIg
ZGF0YS1kcD0ieS0xMDAiIHRpdGxlPSLliY0gMTAwIOW5tCIgJHtzdGFydCA8PSBEUF9NSU5fWUVB
UiA/ICdkaXNhYmxlZCcgOiAnJ30+wqs8L2J1dHRvbj4KICAgICAgICAgICAgICA8YnV0dG9uIGNs
YXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ5LTEyIiB0aXRsZT0i5LiK
5LiA6aG1IiAke3N0YXJ0IDw9IERQX01JTl9ZRUFSID8gJ2Rpc2FibGVkJyA6ICcnfT7igLk8L2J1
dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJkcC1yYW5n
ZS1sYWJlbCI+JHtzdGFydH3igJMke2VuZH08L3NwYW4+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9
ImRwLW5hdi1ncm91cCI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4i
IHR5cGU9ImJ1dHRvbiIgZGF0YS1kcD0ieSsxMiIgdGl0bGU9IuS4i+S4gOmhtSIgJHtlbmQgPj0g
RFBfTUFYX1lFQVIgPyAnZGlzYWJsZWQnIDogJyd9PuKAujwvYnV0dG9uPgogICAgICAgICAgICAg
IDxidXR0b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9InkrMTAw
IiB0aXRsZT0i5ZCOIDEwMCDlubQiICR7ZW5kID49IERQX01BWF9ZRUFSID8gJ2Rpc2FibGVkJyA6
ICcnfT7CuzwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj5gOwogICAgICAgICAgY29uc3QgY2Vs
bHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0IHkgPSBzdGFydDsgeSA8PSBlbmQ7IHkrKykgewog
ICAgICAgICAgICBjb25zdCBkaXNhYmxlZCA9IHkgPCB0WTsKICAgICAgICAgICAgY29uc3QgaXNT
ZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0geTsKICAgICAgICAgICAgY29uc3QgaXNU
b2RheSA9IHkgPT09IHRZOwogICAgICAgICAgICBjZWxscy5wdXNoKGA8YnV0dG9uIGNsYXNzPSJk
cC1jZWxsJHtpc1RvZGF5ID8gJyBpcy10b2RheScgOiAnJ30ke2lzU2VsID8gJyBpcy1zZWxlY3Rl
ZCcgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC15ZWFyPSIke3l9IiAke2Rpc2FibGVkID8g
J2Rpc2FibGVkJyA6ICcnfT4ke3l9PC9idXR0b24+YCk7CiAgICAgICAgICB9CiAgICAgICAgICBi
b2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5qb2luKCcnKX08L2Rp
dj5gOwogICAgICAgIH0gZWxzZSBpZiAoZHAubW9kZSA9PT0gJ21vbnRoJykgewogICAgICAgICAg
Y29uc3QgY2FuUHJldlllYXIgPSBkcC52aWV3WWVhciA+IG1pbkFjdGl2ZVllYXI7CiAgICAgICAg
ICBjb25zdCBjYW5OZXh0WWVhciA9IGRwLnZpZXdZZWFyIDwgRFBfTUFYX1lFQVI7CiAgICAgICAg
ICBoZWFkSHRtbCA9IGAKICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5
cGU9ImJ1dHRvbiIgZGF0YS1kcD0ibXktcHJldiIgdGl0bGU9IuS4iuS4gOW5tCIgJHtjYW5QcmV2
WWVhciA/ICcnIDogJ2Rpc2FibGVkJ30+4oC5PC9idXR0b24+CiAgICAgICAgICAgIDxidXR0b24g
Y2xhc3M9ImRwLXRpdGxlLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJ0by15ZWFyIiB0aXRs
ZT0i6YCJ5oup5bm05Lu9Ij4ke2RwLnZpZXdZZWFyfeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8
YnV0dG9uIGNsYXNzPSJkcC1pY29uLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwPSJteS1uZXh0
IiB0aXRsZT0i5LiL5LiA5bm0IiAke2Nhbk5leHRZZWFyID8gJycgOiAnZGlzYWJsZWQnfT7igLo8
L2J1dHRvbj5gOwogICAgICAgICAgY29uc3QgY2VsbHMgPSBbXTsKICAgICAgICAgIGZvciAobGV0
IG0gPSAxOyBtIDw9IDEyOyBtKyspIHsKICAgICAgICAgICAgY29uc3QgZGlzYWJsZWQgPSBkcC52
aWV3WWVhciA8IHRZIHx8IChkcC52aWV3WWVhciA9PT0gdFkgJiYgbSA8IHRNKTsKICAgICAgICAg
ICAgY29uc3QgaXNTZWwgPSBzZWxQYXJ0cyAmJiBzZWxQYXJ0c1swXSA9PT0gZHAudmlld1llYXIg
JiYgc2VsUGFydHNbMV0gPT09IG07CiAgICAgICAgICAgIGNvbnN0IGlzVG9kYXkgPSBkcC52aWV3
WWVhciA9PT0gdFkgJiYgbSA9PT0gdE07CiAgICAgICAgICAgIGNlbGxzLnB1c2goYDxidXR0b24g
Y2xhc3M9ImRwLWNlbGwke2lzVG9kYXkgPyAnIGlzLXRvZGF5JyA6ICcnfSR7aXNTZWwgPyAnIGlz
LXNlbGVjdGVkJyA6ICcnfSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLW1vbnRoPSIke219IiAke2Rp
c2FibGVkID8gJ2Rpc2FibGVkJyA6ICcnfT4ke2195pyIPC9idXR0b24+YCk7CiAgICAgICAgICB9
CiAgICAgICAgICBib2R5SHRtbCA9IGA8ZGl2IGNsYXNzPSJkcC1ncmlkLTR4MyI+JHtjZWxscy5q
b2luKCcnKX08L2Rpdj5gOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBjb25zdCBhdE1pbk1v
bnRoID0gZHAudmlld1llYXIgPCB0WSB8fCAoZHAudmlld1llYXIgPT09IHRZICYmIGRwLnZpZXdN
b250aCA8PSB0TSkgfHwgKGRwLnZpZXdZZWFyIDw9IERQX01JTl9ZRUFSICYmIGRwLnZpZXdNb250
aCA8PSAxKTsKICAgICAgICAgIGNvbnN0IGF0TWF4TW9udGggPSBkcC52aWV3WWVhciA+PSBEUF9N
QVhfWUVBUiAmJiBkcC52aWV3TW9udGggPj0gMTI7CiAgICAgICAgICBoZWFkSHRtbCA9IGAKICAg
ICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtaWNvbi1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1k
cD0ibS1wcmV2IiB0aXRsZT0i5LiK5Liq5pyIIiAke2F0TWluTW9udGggPyAnZGlzYWJsZWQnIDog
Jyd9PuKAuTwvYnV0dG9uPgogICAgICAgICAgICA8ZGl2IGNsYXNzPSJkcC10aXRsZS1ncm91cCI+
CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBlPSJidXR0b24i
IGRhdGEtZHA9InRvLXllYXIiIHRpdGxlPSLpgInmi6nlubTku70iPiR7ZHAudmlld1llYXJ95bm0
PC9idXR0b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtdGl0bGUtYnRuIiB0eXBl
PSJidXR0b24iIGRhdGEtZHA9InRvLW1vbnRoIiB0aXRsZT0i6YCJ5oup5pyI5Lu9Ij4ke2RwLnZp
ZXdNb250aH3mnIg8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0
b24gY2xhc3M9ImRwLWljb24tYnRuIiB0eXBlPSJidXR0b24iIGRhdGEtZHA9Im0tbmV4dCIgdGl0
bGU9IuS4i+S4quaciCIgJHthdE1heE1vbnRoID8gJ2Rpc2FibGVkJyA6ICcnfT7igLo8L2J1dHRv
bj5gOwogICAgICAgICAgY29uc3QgZmlyc3REYXkgPSBuZXcgRGF0ZShEYXRlLlVUQyhkcC52aWV3
WWVhciwgZHAudmlld01vbnRoIC0gMSwgMSkpLmdldFVUQ0RheSgpOwogICAgICAgICAgY29uc3Qg
dG90YWxEYXlzID0gZGF5c0luTW9udGgoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCk7CiAgICAg
ICAgICBjb25zdCBjZWxscyA9IFtdOwogICAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBmaXJz
dERheTsgaSsrKSBjZWxscy5wdXNoKCc8c3Bhbj48L3NwYW4+Jyk7CiAgICAgICAgICBmb3IgKGxl
dCBkID0gMTsgZCA8PSB0b3RhbERheXM7IGQrKykgewogICAgICAgICAgICBjb25zdCB5bWQgPSBm
bXRZbWQoZHAudmlld1llYXIsIGRwLnZpZXdNb250aCwgZCk7CiAgICAgICAgICAgIGNvbnN0IGRp
c2FibGVkID0geW1kIDwgdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNUb2RheSA9IHltZCA9
PT0gdG9kYXlDbjsKICAgICAgICAgICAgY29uc3QgaXNTZWwgPSB5bWQgPT09IHNlbFZhbDsKICAg
ICAgICAgICAgY2VsbHMucHVzaChgPGJ1dHRvbiBjbGFzcz0iZHAtY2VsbCR7aXNUb2RheSA/ICcg
aXMtdG9kYXknIDogJyd9JHtpc1NlbCA/ICcgaXMtc2VsZWN0ZWQnIDogJyd9IiB0eXBlPSJidXR0
b24iIGRhdGEtZHAtZGF5PSIke3ltZH0iICR7ZGlzYWJsZWQgPyAnZGlzYWJsZWQnIDogJyd9PiR7
ZH08L2J1dHRvbj5gKTsKICAgICAgICAgIH0KICAgICAgICAgIGJvZHlIdG1sID0gYAogICAgICAg
ICAgICA8ZGl2IGNsYXNzPSJkcC13ZWVrZGF5cyI+PHNwYW4+5pelPC9zcGFuPjxzcGFuPuS4gDwv
c3Bhbj48c3Bhbj7kuow8L3NwYW4+PHNwYW4+5LiJPC9zcGFuPjxzcGFuPuWbmzwvc3Bhbj48c3Bh
bj7kupQ8L3NwYW4+PHNwYW4+5YWtPC9zcGFuPjwvZGl2PgogICAgICAgICAgICA8ZGl2IGNsYXNz
PSJkcC1kYXlzIj4ke2NlbGxzLmpvaW4oJycpfTwvZGl2PmA7CiAgICAgICAgfQoKICAgICAgICBk
cEVsLmlubmVySFRNTCA9IGAKICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLWhlYWQiPiR7aGVhZEh0
bWx9PC9kaXY+CiAgICAgICAgICAke2JvZHlIdG1sfQogICAgICAgICAgPGRpdiBjbGFzcz0iZHAt
Zm9vdCI+CiAgICAgICAgICAgIDxkaXYgY2xhc3M9ImRwLXF1aWNrLWdyb3VwIj4KICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJkcC1xdWljay1idG4iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kcC1x
dWljaz0iMzAiPiszMOWkqTwvYnV0dG9uPgogICAgICAgICAgICAgIDxidXR0b24gY2xhc3M9ImRw
LXF1aWNrLWJ0biIgdHlwZT0iYnV0dG9uIiBkYXRhLWRwLXF1aWNrPSI5MCI+Kzkw5aSpPC9idXR0
b24+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIiB0eXBlPSJidXR0
b24iIGRhdGEtZHAtcXVpY2s9IjF5Ij4rMeW5tDwvYnV0dG9uPgogICAgICAgICAgICA8L2Rpdj4K
ICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0iZHAtcXVpY2stYnRuIGNsZWFyIiB0eXBlPSJidXR0
b24iIGRhdGEtZHAtcXVpY2s9ImNsZWFyIj7msLjkuI3ov4fmnJ88L2J1dHRvbj4KICAgICAgICAg
IDwvZGl2PmA7CiAgICAgICAgcG9zaXRpb25EYXRlUGlja2VyKCk7CiAgICAgIH0KICAgICAgZnVu
Y3Rpb24gb3BlbkRhdGVQaWNrZXIoaW5wdXRFbCkgewogICAgICAgIGNvbnN0IHRvZGF5UGFydHMg
PSBwYXJzZVltZFBhcnRzKGdldFRvZGF5Q24oKSkgfHwgWzIwMjUsIDEsIDFdOwogICAgICAgIGNv
bnN0IHNlbFBhcnRzID0gcGFyc2VZbWRQYXJ0cyhpbnB1dEVsLnZhbHVlLnRyaW0oKSk7CiAgICAg
ICAgY29uc3QgYmFzZSA9IHNlbFBhcnRzIHx8IHRvZGF5UGFydHM7CiAgICAgICAgZHAudGFyZ2V0
ID0gaW5wdXRFbDsKICAgICAgICBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBN
YXRoLm1pbihEUF9NQVhfWUVBUiwgYmFzZVswXSkpOwogICAgICAgIGRwLnZpZXdNb250aCA9IE1h
dGgubWF4KDEsIE1hdGgubWluKDEyLCBiYXNlWzFdKSk7CiAgICAgICAgZHAueWVhclBhZ2VTdGFy
dCA9IHllYXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIpOwogICAgICAgIGRwLm1vZGUgPSAnZGF5
JzsKICAgICAgICBkcC5vcGVuID0gdHJ1ZTsKCiAgICAgICAgY29uc3QgaG9zdCA9IGlucHV0RWwu
Y2xvc2VzdCgnZGlhbG9nJykgfHwgZG9jdW1lbnQuYm9keTsKICAgICAgICBpZiAoZHBNYXNrLnBh
cmVudE5vZGUgIT09IGhvc3QpIGhvc3QuYXBwZW5kQ2hpbGQoZHBNYXNrKTsKICAgICAgICBpZiAo
ZHBFbC5wYXJlbnROb2RlICE9PSBob3N0KSBob3N0LmFwcGVuZENoaWxkKGRwRWwpOwogICAgICAg
IGRwTWFzay5jbGFzc0xpc3QuYWRkKCdvcGVuJyk7CiAgICAgICAgZHBFbC5jbGFzc0xpc3QuYWRk
KCdvcGVuJyk7CiAgICAgICAgcmVuZGVyRGF0ZVBpY2tlcigpOwogICAgICB9CiAgICAgIGZ1bmN0
aW9uIGNsb3NlRGF0ZVBpY2tlcigpIHsKICAgICAgICBpZiAoIWRwLm9wZW4pIHJldHVybjsKICAg
ICAgICBkcC5vcGVuID0gZmFsc2U7CiAgICAgICAgZHAudGFyZ2V0ID0gbnVsbDsKICAgICAgICBk
cE1hc2suY2xhc3NMaXN0LnJlbW92ZSgnb3BlbicpOwogICAgICAgIGRwRWwuY2xhc3NMaXN0LnJl
bW92ZSgnb3BlbicpOwogICAgICB9CgogICAgICBkcE1hc2suYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCBjbG9zZURhdGVQaWNrZXIpOwogICAgICB3aW5kb3cuYWRkRXZlbnRMaXN0ZW5lcigncmVz
aXplJywgcG9zaXRpb25EYXRlUGlja2VyKTsKICAgICAgZHBFbC5hZGRFdmVudExpc3RlbmVyKCdj
bGljaycsIGUgPT4gewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ2J1dHRv
bicpOwogICAgICAgIGlmICghYnRuIHx8IGJ0bi5kaXNhYmxlZCkgcmV0dXJuOwogICAgICAgIGlm
IChidG4uZGF0YXNldC5kcCkgewogICAgICAgICAgY29uc3QgYWN0ID0gYnRuLmRhdGFzZXQuZHA7
CiAgICAgICAgICBpZiAoYWN0ID09PSAndG8teWVhcicpIHsgZHAueWVhclBhZ2VTdGFydCA9IHll
YXJQYWdlU3RhcnRGb3IoZHAudmlld1llYXIpOyBkcC5tb2RlID0gJ3llYXInOyB9CiAgICAgICAg
ICBlbHNlIGlmIChhY3QgPT09ICd0by1tb250aCcpIHsgZHAubW9kZSA9ICdtb250aCc7IH0KICAg
ICAgICAgIGVsc2UgaWYgKGFjdCA9PT0gJ3ktMTAwJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0
aC5tYXgoRFBfTUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMDApOyB9CiAgICAgICAgICBl
bHNlIGlmIChhY3QgPT09ICd5LTEyJykgeyBkcC55ZWFyUGFnZVN0YXJ0ID0gTWF0aC5tYXgoRFBf
TUlOX1lFQVIsIGRwLnllYXJQYWdlU3RhcnQgLSAxMik7IH0KICAgICAgICAgIGVsc2UgaWYgKGFj
dCA9PT0gJ3krMTInKSB7IGRwLnllYXJQYWdlU3RhcnQgPSBNYXRoLm1pbihEUF9NQVhfWUVBUiAt
IDExLCBkcC55ZWFyUGFnZVN0YXJ0ICsgMTIpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09
ICd5KzEwMCcpIHsgZHAueWVhclBhZ2VTdGFydCA9IE1hdGgubWluKERQX01BWF9ZRUFSIC0gMTEs
IGRwLnllYXJQYWdlU3RhcnQgKyAxMDApOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdt
eS1wcmV2JykgeyBkcC52aWV3WWVhciA9IE1hdGgubWF4KERQX01JTl9ZRUFSLCBkcC52aWV3WWVh
ciAtIDEpOyB9CiAgICAgICAgICBlbHNlIGlmIChhY3QgPT09ICdteS1uZXh0JykgeyBkcC52aWV3
WWVhciA9IE1hdGgubWluKERQX01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyB9CiAgICAgICAg
ICBlbHNlIGlmIChhY3QgPT09ICdtLXByZXYnKSB7CiAgICAgICAgICAgIGlmIChkcC52aWV3TW9u
dGggPT09IDEpIHsgZHAudmlld1llYXIgPSBNYXRoLm1heChEUF9NSU5fWUVBUiwgZHAudmlld1ll
YXIgLSAxKTsgZHAudmlld01vbnRoID0gMTI7IH0KICAgICAgICAgICAgZWxzZSBkcC52aWV3TW9u
dGggLT0gMTsKICAgICAgICAgIH0gZWxzZSBpZiAoYWN0ID09PSAnbS1uZXh0JykgewogICAgICAg
ICAgICBpZiAoZHAudmlld01vbnRoID09PSAxMikgeyBkcC52aWV3WWVhciA9IE1hdGgubWluKERQ
X01BWF9ZRUFSLCBkcC52aWV3WWVhciArIDEpOyBkcC52aWV3TW9udGggPSAxOyB9CiAgICAgICAg
ICAgIGVsc2UgZHAudmlld01vbnRoICs9IDE7CiAgICAgICAgICB9CiAgICAgICAgICByZW5kZXJE
YXRlUGlja2VyKCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4u
ZGF0YXNldC5kcFllYXIpIHsKICAgICAgICAgIGRwLnZpZXdZZWFyID0gTnVtYmVyKGJ0bi5kYXRh
c2V0LmRwWWVhcik7CiAgICAgICAgICBkcC5tb2RlID0gJ21vbnRoJzsKICAgICAgICAgIHJlbmRl
ckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0
bi5kYXRhc2V0LmRwTW9udGgpIHsKICAgICAgICAgIGRwLnZpZXdNb250aCA9IE51bWJlcihidG4u
ZGF0YXNldC5kcE1vbnRoKTsKICAgICAgICAgIGRwLm1vZGUgPSAnZGF5JzsKICAgICAgICAgIHJl
bmRlckRhdGVQaWNrZXIoKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYg
KGJ0bi5kYXRhc2V0LmRwRGF5KSB7CiAgICAgICAgICBpZiAoZHAudGFyZ2V0KSBkcC50YXJnZXQu
dmFsdWUgPSBidG4uZGF0YXNldC5kcERheTsKICAgICAgICAgIGNsb3NlRGF0ZVBpY2tlcigpOwog
ICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHBRdWlj
aykgewogICAgICAgICAgY29uc3QgcSA9IGJ0bi5kYXRhc2V0LmRwUXVpY2s7CiAgICAgICAgICBj
b25zdCB0b2RheUNuID0gZ2V0VG9kYXlDbigpOwogICAgICAgICAgaWYgKGRwLnRhcmdldCkgewog
ICAgICAgICAgICBpZiAocSA9PT0gJ2NsZWFyJykgZHAudGFyZ2V0LnZhbHVlID0gJyc7CiAgICAg
ICAgICAgIGVsc2UgaWYgKHEgPT09ICczMCcpIGRwLnRhcmdldC52YWx1ZSA9IGFkZERheXNDbGFt
cGVkKHRvZGF5Q24sIDMwKTsKICAgICAgICAgICAgZWxzZSBpZiAocSA9PT0gJzkwJykgZHAudGFy
Z2V0LnZhbHVlID0gYWRkRGF5c0NsYW1wZWQodG9kYXlDbiwgOTApOwogICAgICAgICAgICBlbHNl
IGlmIChxID09PSAnMXknKSBkcC50YXJnZXQudmFsdWUgPSBhZGRZZWFyc0NsYW1wZWQodG9kYXlD
biwgMSk7CiAgICAgICAgICB9CiAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICB9
CiAgICAgIH0pOwoKICAgICAgWycjZC1leHAnLCAnI2MtZXhwJ10uZm9yRWFjaChzZWwgPT4gewog
ICAgICAgIGNvbnN0IGVsID0gJChzZWwpOwogICAgICAgIGVsLmFkZEV2ZW50TGlzdGVuZXIoJ2Ns
aWNrJywgKCkgPT4gb3BlbkRhdGVQaWNrZXIoZWwpKTsKICAgICAgICBlbC5hZGRFdmVudExpc3Rl
bmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicgfHwg
ZS5rZXkgPT09ICcgJykgewogICAgICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7CiAgICAgICAg
ICAgIG9wZW5EYXRlUGlja2VyKGVsKTsKICAgICAgICAgIH0KICAgICAgICB9KTsKICAgICAgfSk7
CgogICAgICBjcmVhdGVEaWFsb2cuYWRkRXZlbnRMaXN0ZW5lcignY2FuY2VsJywgZSA9PiB7CiAg
ICAgICAgaWYgKGRwLm9wZW4pIHsKICAgICAgICAgIGUucHJldmVudERlZmF1bHQoKTsKICAgICAg
ICAgIGNsb3NlRGF0ZVBpY2tlcigpOwogICAgICAgIH0KICAgICAgfSk7CiAgICAgIGNyZWF0ZURp
YWxvZy5hZGRFdmVudExpc3RlbmVyKCdjbG9zZScsIGNsb3NlRGF0ZVBpY2tlcik7CgogICAgICBk
cmF3ZXJNYXNrLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgY2xvc2VEcmF3ZXIpOwogICAgICAk
KCcjZC1jbG9zZScpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgY2xvc2VEcmF3ZXIpOwogICAg
ICAkKCcjZC1leHAtY2xlYXInKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgJCgn
I2QtZXhwJykudmFsdWUgPSAnJzsgY2xvc2VEYXRlUGlja2VyKCk7IH0pOwogICAgICBkb2N1bWVu
dC5hZGRFdmVudExpc3RlbmVyKCdrZXlkb3duJywgZSA9PiB7CiAgICAgICAgaWYgKGUua2V5ID09
PSAnRXNjYXBlJykgewogICAgICAgICAgaWYgKGRwLm9wZW4pIHsKICAgICAgICAgICAgZS5wcmV2
ZW50RGVmYXVsdCgpOwogICAgICAgICAgICBjbG9zZURhdGVQaWNrZXIoKTsKICAgICAgICAgICAg
cmV0dXJuOwogICAgICAgICAgfQogICAgICAgICAgaWYgKHN0YXRlLmRyYXdlclVzZXIgIT09IG51
bGwgJiYgIXJlc2V0RGlhbG9nLm9wZW4gJiYgIWRlbGV0ZURpYWxvZy5vcGVuICYmICFyZXNldFJl
c3VsdERpYWxvZy5vcGVuKSB7CiAgICAgICAgICAgIGNsb3NlRHJhd2VyKCk7CiAgICAgICAgICB9
CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgICQoJyNkcmF3ZXItZm9ybScpLmFkZEV2ZW50TGlz
dGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVudERlZmF1bHQoKTsK
ICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09
IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgIGNv
bnN0IGV4cGlyZXNBdCA9IHVzZXIuaXNfYWRtaW4gPyAnJyA6ICQoJyNkLWV4cCcpLnZhbHVlLnRy
aW0oKTsKICAgICAgICBpZiAoZXhwaXJlc0F0ICYmICEvXlxkezR9LVxkezJ9LVxkezJ9JC8udGVz
dChleHBpcmVzQXQpKSB7CiAgICAgICAgICB0b2FzdCgn5Yiw5pyf5pel5pyf5qC85byP5LiN5q2j
56Gu77yM6K+36L6T5YWlIDQg5L2N5bm05Lu977yIWVlZWS1NTS1ERO+8iScsIHRydWUpOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBwYXlsb2FkID0gewogICAgICAg
ICAgcXVvdGFfZ2I6IE51bWJlcigkKCcjZC1xdW90YScpLnZhbHVlKSwKICAgICAgICAgIG5vdGU6
ICQoJyNkLW5vdGUnKS52YWx1ZS50cmltKCksCiAgICAgICAgICBleHBpcmVzX2F0OiBleHBpcmVz
QXQsCiAgICAgICAgICBzdWJfbW9kZTogJCgnI2QtbW9kZScpLnZhbHVlCiAgICAgICAgfTsKICAg
ICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAgICBgL3VzZXJzLyR7ZW5jb2Rl
VVJJQ29tcG9uZW50KHVzZXIudXNlcm5hbWUpfS9wcm9maWxlYCwKICAgICAgICAgICdQQVRDSCcs
CiAgICAgICAgICBwYXlsb2FkLAogICAgICAgICAgYOW3suabtOaWsCAke3VzZXIudXNlcm5hbWV9
IOeahOi1hOaWmWAKICAgICAgICApOwogICAgICAgIGlmIChyZXMpIGNsb3NlRHJhd2VyKCk7CiAg
ICAgIH0pOwoKICAgICAgJCgnI2QtdG9nZ2xlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgYXN5bmMgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5kKHUg
PT4gdS51c2VybmFtZSA9PT0gc3RhdGUuZHJhd2VyVXNlcik7CiAgICAgICAgaWYgKCF1c2VyIHx8
IHVzZXIuaXNfYWRtaW4pIHJldHVybjsKICAgICAgICBjb25zdCBuZXh0RW5hYmxlZCA9ICF1c2Vy
LmVuYWJsZWQ7CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91
c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VyLnVzZXJuYW1lKX0vc3RhdHVzYCwKICAgICAg
ICAgICdQQVRDSCcsCiAgICAgICAgICB7IGVuYWJsZWQ6IG5leHRFbmFibGVkIH0sCiAgICAgICAg
ICBg55So5oi3ICR7dXNlci51c2VybmFtZX0g5beyJHtuZXh0RW5hYmxlZCA/ICflkK/nlKgnIDog
J+WBnOeUqCd9YAogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgewogICAgICAgICAgY29uc3Qg
dXBkYXRlZCA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSB1c2VyLnVzZXJu
YW1lKTsKICAgICAgICAgIGlmICh1cGRhdGVkKSAkKCcjZC10b2dnbGUtYnRuJykudGV4dENvbnRl
bnQgPSB1cGRhdGVkLmVuYWJsZWQgPyAn5YGc55So6K+l55So5oi3JyA6ICflkK/nlKjor6XnlKjm
iLcnOwogICAgICAgIH0KICAgICAgfSk7CgogICAgICAkKCcjZC1yZXNldC1idG4nKS5hZGRFdmVu
dExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNl
cnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09IHN0YXRlLmRyYXdlclVzZXIpOwogICAgICAgIGlm
ICghdXNlciB8fCB1c2VyLmlzX2FkbWluKSByZXR1cm47CiAgICAgICAgJCgnI3Jlc2V0LWNvcHkn
KS50ZXh0Q29udGVudCA9IGDnoa7orqTph43nva4gJHt1c2VyLnVzZXJuYW1lfSDnmoTorqLpmIXl
nLDlnYDkuI7oioLngrnlr4bnoIHlkJfvvJ/ph43nva7lkI7ml6forqLpmIXpk77mjqXlkozml6fl
r4bnoIHlsIbnq4vljbPlpLHmlYjvvIzlt7Lov57mjqXorr7lpIfkvJrpqazkuIrmlq3nvZHjgIJg
OwogICAgICAgIHJlc2V0RGlhbG9nLnNob3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNy
ZXNldC1jb25maXJtJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyAoKSA9PiB7CiAg
ICAgICAgY29uc3QgdXNlcm5hbWUgPSBzdGF0ZS5kcmF3ZXJVc2VyOwogICAgICAgIGlmICghdXNl
cm5hbWUpIHJldHVybjsKICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoCiAgICAgICAg
ICBgL3VzZXJzLyR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXJuYW1lKX0vcmVzZXQtY3JlZGVudGlh
bHNgLAogICAgICAgICAgJ1BPU1QnLAogICAgICAgICAge30sCiAgICAgICAgICAnJwogICAgICAg
ICk7CiAgICAgICAgaWYgKHJlcykgewogICAgICAgICAgcmVzZXREaWFsb2cuY2xvc2UoKTsKICAg
ICAgICAgIHN0YXRlLnJlc2V0UmVzdWx0VXJsID0gcmVzLnN1YnNjcmlwdGlvbiB8fCAnJzsKICAg
ICAgICAgICQoJyNyZXNldC1yZXN1bHQtY29weScpLnRleHRDb250ZW50ID0gYOW3sumHjee9riAk
e3VzZXJuYW1lfSDnmoTorqLpmIXlnLDlnYDkuI7oioLngrnlr4bnoIHvvIzml6flh63or4Hlt7Ln
q4vljbPlpLHmlYjjgIJgOwogICAgICAgICAgJCgnI3Jlc2V0LXJlc3VsdC11cmwnKS50ZXh0Q29u
dGVudCA9IHN0YXRlLnJlc2V0UmVzdWx0VXJsOwogICAgICAgICAgaWYgKHN0YXRlLnJlc2V0UmVz
dWx0VXJsKSB7CiAgICAgICAgICAgIGF3YWl0IGNvcHlUZXh0KHN0YXRlLnJlc2V0UmVzdWx0VXJs
LCBgJHt1c2VybmFtZX0g55qE5paw6K6i6ZiF5Zyw5Z2A5bey6Ieq5Yqo5aSN5Yi2YCk7CiAgICAg
ICAgICB9IGVsc2UgewogICAgICAgICAgICB0b2FzdChgJHt1c2VybmFtZX0g55qE6K6i6ZiF5LiO
5a+G56CB5bey6YeN572uYCk7CiAgICAgICAgICB9CiAgICAgICAgICByZXNldFJlc3VsdERpYWxv
Zy5zaG93TW9kYWwoKTsKICAgICAgICB9CiAgICAgIH0pOwoKICAgICAgJCgnI3Jlc2V0LXJlc3Vs
dC1jb3B5LWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywgKCkgPT4gewogICAgICAgIGlm
IChzdGF0ZS5yZXNldFJlc3VsdFVybCkgY29weVRleHQoc3RhdGUucmVzZXRSZXN1bHRVcmwsICfm
lrDorqLpmIXlnLDlnYDlt7LlpI3liLYnKTsKICAgICAgfSk7CgogICAgICAkKCcjZC1kZWxldGUt
YnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgdXNl
ciA9IHN0YXRlLnVzZXJzLmZpbmQodSA9PiB1LnVzZXJuYW1lID09PSBzdGF0ZS5kcmF3ZXJVc2Vy
KTsKICAgICAgICBpZiAoIXVzZXIgfHwgdXNlci5pc19hZG1pbikgcmV0dXJuOwogICAgICAgICQo
JyNkZWxldGUtY29weScpLnRleHRDb250ZW50ID0gYOWIoOmZpCAke3VzZXIudXNlcm5hbWV9IOWQ
ju+8jOWFtuiuoumYheWcsOWdgOWSjCBIeXN0ZXJpYTIgLyBUVUlDIOWHreaNruWwhueri+WNs+Wk
seaViO+8jOatpOaTjeS9nOS4jeWPr+aSpOmUgOOAgmA7CiAgICAgICAgZGVsZXRlRGlhbG9nLnNo
b3dNb2RhbCgpOwogICAgICB9KTsKCiAgICAgICQoJyNkZWxldGUtY29uZmlybScpLmFkZEV2ZW50
TGlzdGVuZXIoJ2NsaWNrJywgYXN5bmMgKCkgPT4gewogICAgICAgIGNvbnN0IHVzZXJuYW1lID0g
c3RhdGUuZHJhd2VyVXNlcjsKICAgICAgICBpZiAoIXVzZXJuYW1lKSByZXR1cm47CiAgICAgICAg
Y29uc3QgcmVzID0gYXdhaXQgbXV0YXRlKAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNv
bXBvbmVudCh1c2VybmFtZSl9YCwKICAgICAgICAgICdERUxFVEUnLAogICAgICAgICAgdW5kZWZp
bmVkLAogICAgICAgICAgYOeUqOaItyAke3VzZXJuYW1lfSDlt7LliKDpmaRgCiAgICAgICAgKTsK
ICAgICAgICBpZiAocmVzKSB7CiAgICAgICAgICBkZWxldGVEaWFsb2cuY2xvc2UoKTsKICAgICAg
ICAgIGNsb3NlRHJhd2VyKCk7CiAgICAgICAgfQogICAgICB9KTsKCiAgICAgIC8qIENhcmQgJiBU
YWJsZSBDbGljayBEZWxlZ2F0aW9uICovCiAgICAgIGZ1bmN0aW9uIGhhbmRsZVVzZXJBY3Rpb24o
ZSkgewogICAgICAgIGNvbnN0IGJ0biA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWFjdGlvbl0n
KTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51
c2Vycy5maW5kKHUgPT4gdS51c2VybmFtZSA9PT0gYnRuLmRhdGFzZXQudXNlcik7CiAgICAgICAg
aWYgKCF1c2VyKSByZXR1cm47CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmFjdGlvbiA9PT0gJ2Nv
cHknKSB7CiAgICAgICAgICBjb3B5VGV4dCh1c2VyLnN1YnNjcmlwdGlvbiwgYCR7dXNlci51c2Vy
bmFtZX0g55qE6K6i6ZiF5Zyw5Z2A5bey5aSN5Yi2YCk7CiAgICAgICAgfSBlbHNlIGlmIChidG4u
ZGF0YXNldC5hY3Rpb24gPT09ICdtYW5hZ2UnKSB7CiAgICAgICAgICBvcGVuRHJhd2VyKHVzZXIp
OwogICAgICAgIH0KICAgICAgfQogICAgICBjYXJkc0JveC5hZGRFdmVudExpc3RlbmVyKCdjbGlj
aycsIGhhbmRsZVVzZXJBY3Rpb24pOwogICAgICB0YWJsZUJvZHkuYWRkRXZlbnRMaXN0ZW5lcign
Y2xpY2snLCBoYW5kbGVVc2VyQWN0aW9uKTsKCiAgICAgIC8qIENyZWF0ZSBVc2VyIERpYWxvZyAq
LwogICAgICAkKCcjYWRkLXVzZXItYnRuJykuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCAoKSA9
PiB7CiAgICAgICAgJCgnI2MtdXNlcm5hbWUnKS52YWx1ZSA9ICcnOwogICAgICAgICQoJyNjLXF1
b3RhJykudmFsdWUgPSAnMTAwJzsKICAgICAgICAkKCcjYy1ub3RlJykudmFsdWUgPSAnJzsKICAg
ICAgICAkKCcjYy1tb2RlJykudmFsdWUgPSAnY2FtcHVzJzsKICAgICAgICAkKCcjYy1leHAnKS52
YWx1ZSA9ICcnOwogICAgICAgIGNyZWF0ZURpYWxvZy5zaG93TW9kYWwoKTsKICAgICAgICAkKCcj
Yy11c2VybmFtZScpLmZvY3VzKCk7CiAgICAgIH0pOwogICAgICAkKCcjYy1leHAtY2xlYXInKS5h
ZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsgJCgnI2MtZXhwJykudmFsdWUgPSAnJzsg
Y2xvc2VEYXRlUGlja2VyKCk7IH0pOwogICAgICAkKCcjY3JlYXRlLWZvcm0nKS5hZGRFdmVudExp
c3RlbmVyKCdzdWJtaXQnLCBhc3luYyBlID0+IHsKICAgICAgICBlLnByZXZlbnREZWZhdWx0KCk7
CiAgICAgICAgY29uc3QgdXNlcm5hbWUgPSAkKCcjYy11c2VybmFtZScpLnZhbHVlLnRyaW0oKTsK
ICAgICAgICBjb25zdCBleHBpcmVzQXQgPSAkKCcjYy1leHAnKS52YWx1ZS50cmltKCk7CiAgICAg
ICAgaWYgKGV4cGlyZXNBdCAmJiAhL15cZHs0fS1cZHsyfS1cZHsyfSQvLnRlc3QoZXhwaXJlc0F0
KSkgewogICAgICAgICAgdG9hc3QoJ+WIsOacn+aXpeacn+agvOW8j+S4jeato+ehru+8jOivt+i+
k+WFpSA0IOS9jeW5tOS7ve+8iFlZWVktTU0tRETvvIknLCB0cnVlKTsKICAgICAgICAgIHJldHVy
bjsKICAgICAgICB9CiAgICAgICAgY29uc3QgcGF5bG9hZCA9IHsKICAgICAgICAgIHVzZXJuYW1l
LAogICAgICAgICAgcXVvdGFfZ2I6IE51bWJlcigkKCcjYy1xdW90YScpLnZhbHVlKSwKICAgICAg
ICAgIG5vdGU6ICQoJyNjLW5vdGUnKS52YWx1ZS50cmltKCksCiAgICAgICAgICBleHBpcmVzX2F0
OiBleHBpcmVzQXQsCiAgICAgICAgICBzdWJfbW9kZTogJCgnI2MtbW9kZScpLnZhbHVlCiAgICAg
ICAgfTsKICAgICAgICBjb25zdCByZXMgPSBhd2FpdCBtdXRhdGUoJy91c2VycycsICdQT1NUJywg
cGF5bG9hZCwgYOeUqOaItyAke3VzZXJuYW1lfSDlt7LliJvlu7pgKTsKICAgICAgICBpZiAocmVz
KSBjcmVhdGVEaWFsb2cuY2xvc2UoKTsKICAgICAgfSk7CgogICAgICAvKiBEaWFsb2cgY2xvc2Ug
YnV0dG9ucyAqLwogICAgICAkJCgnW2RhdGEtY2xvc2VdJykuZm9yRWFjaChidG4gPT4gewogICAg
ICAgIGJ0bi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAgICAgIGNvbnN0
IGRsZyA9ICQoYCMke2J0bi5kYXRhc2V0LmNsb3NlfWApOwogICAgICAgICAgaWYgKGRsZyAmJiBk
bGcub3BlbikgZGxnLmNsb3NlKCk7CiAgICAgICAgfSk7CiAgICAgIH0pOwoKICAgICAgLyogU2V0
dGluZ3MgRm9ybSAqLwogICAgICBmdW5jdGlvbiBzeW5jQXV0b0Rpc2FibGVTd2l0Y2goKSB7CiAg
ICAgICAgY29uc3Qgc3cgPSAkKCcjc2V0LWF1dG8tZGlzYWJsZScpOwogICAgICAgIHN3LmNsYXNz
TGlzdC50b2dnbGUoJ29uJywgc3RhdGUuYXV0b0Rpc2FibGUpOwogICAgICAgIHN3LnNldEF0dHJp
YnV0ZSgnYXJpYS1jaGVja2VkJywgU3RyaW5nKHN0YXRlLmF1dG9EaXNhYmxlKSk7CiAgICAgIH0K
ICAgICAgJCgnI3NldC1hdXRvLWRpc2FibGUnKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgp
ID0+IHsKICAgICAgICBzdGF0ZS5hdXRvRGlzYWJsZSA9ICFzdGF0ZS5hdXRvRGlzYWJsZTsKICAg
ICAgICBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsKICAgICAgICBzeW5jQXV0b0Rpc2FibGVT
d2l0Y2goKTsKICAgICAgfSk7CiAgICAgICQoJyNzZXQtcXVvdGEtdGInKS5hZGRFdmVudExpc3Rl
bmVyKCdpbnB1dCcsICgpID0+IHsgc3RhdGUuc2V0dGluZ3NEaXJ0eSA9IHRydWU7IH0pOwogICAg
ICAkKCcjc2V0LXJlc2V0LWRheScpLmFkZEV2ZW50TGlzdGVuZXIoJ2lucHV0JywgKCkgPT4geyBz
dGF0ZS5zZXR0aW5nc0RpcnR5ID0gdHJ1ZTsgfSk7CgogICAgICAkKCcjc2V0dGluZ3MtZm9ybScp
LmFkZEV2ZW50TGlzdGVuZXIoJ3N1Ym1pdCcsIGFzeW5jIGUgPT4gewogICAgICAgIGUucHJldmVu
dERlZmF1bHQoKTsKICAgICAgICBjb25zdCBxdW90YVRiID0gTnVtYmVyKCQoJyNzZXQtcXVvdGEt
dGInKS52YWx1ZSk7CiAgICAgICAgY29uc3QgcmVzZXREYXkgPSBwYXJzZUludCgkKCcjc2V0LXJl
c2V0LWRheScpLnZhbHVlLCAxMCk7CiAgICAgICAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocXVvdGFU
YikgfHwgcXVvdGFUYiA8PSAwKSB7CiAgICAgICAgICB0b2FzdCgn5pyN5Yqh5Zmo5pyI5rWB6YeP
5LiK6ZmQ5b+F6aG75aSn5LqOIDAnLCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9
CiAgICAgICAgaWYgKCFOdW1iZXIuaXNJbnRlZ2VyKHJlc2V0RGF5KSB8fCByZXNldERheSA8IDEg
fHwgcmVzZXREYXkgPiAzMSkgewogICAgICAgICAgdG9hc3QoJ+i0puWNlemHjee9ruaXpeW/hemh
u+S4uiAx4oCTMzEg5LmL6Ze055qE5pW05pWwJywgdHJ1ZSk7CiAgICAgICAgICByZXR1cm47CiAg
ICAgICAgfQogICAgICAgIGNvbnN0IHJlcyA9IGF3YWl0IG11dGF0ZSgKICAgICAgICAgICcvc2Vy
dmVyLXF1b3RhJywKICAgICAgICAgICdQQVRDSCcsCiAgICAgICAgICB7CiAgICAgICAgICAgIHF1
b3RhX3RiOiBxdW90YVRiLAogICAgICAgICAgICBiaWxsaW5nX3Jlc2V0X2RheTogcmVzZXREYXks
CiAgICAgICAgICAgIGF1dG9fZGlzYWJsZV9vdmVyX3F1b3RhOiBzdGF0ZS5hdXRvRGlzYWJsZQog
ICAgICAgICAgfSwKICAgICAgICAgICfotKbljZXkuI7phY3pop3orr7nva7lt7Lkv53lrZgnCiAg
ICAgICAgKTsKICAgICAgICBpZiAocmVzKSBzdGF0ZS5zZXR0aW5nc0RpcnR5ID0gZmFsc2U7CiAg
ICAgIH0pOwoKICAgICAgLyogU2VydmVyIEhlYWx0aCAoNXMgaW5kZXBlbmRlbnQgcG9sbGluZyB2
aWEgR0VUIGFwaS9zeXN0ZW0pICovCiAgICAgIGZ1bmN0aW9uIGZvcm1hdFVwdGltZShzZWMpIHsK
ICAgICAgICBpZiAoc2VjID09PSBudWxsIHx8IHNlYyA9PT0gdW5kZWZpbmVkIHx8ICFOdW1iZXIu
aXNGaW5pdGUoTnVtYmVyKHNlYykpIHx8IE51bWJlcihzZWMpIDwgMCkgcmV0dXJuICfigJQnOwog
ICAgICAgIGNvbnN0IHRvdGFsID0gTWF0aC5mbG9vcihOdW1iZXIoc2VjKSk7CiAgICAgICAgY29u
c3QgZCA9IE1hdGguZmxvb3IodG90YWwgLyA4NjQwMCk7CiAgICAgICAgY29uc3QgaCA9IE1hdGgu
Zmxvb3IoKHRvdGFsICUgODY0MDApIC8gMzYwMCk7CiAgICAgICAgY29uc3QgbSA9IE1hdGguZmxv
b3IoKHRvdGFsICUgMzYwMCkgLyA2MCk7CiAgICAgICAgY29uc3QgcyA9IHRvdGFsICUgNjA7CiAg
ICAgICAgaWYgKGQgPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2R95aSpICR7aH3lsI/ml7YgJHtt
feWIhmA7CiAgICAgICAgaWYgKGggPiAwKSByZXR1cm4gYOW3sui/kOihjCAke2h95bCP5pe2ICR7
bX3liIZgOwogICAgICAgIGlmIChtID4gMCkgcmV0dXJuIGDlt7Lov5DooYwgJHttfeWIhiAke3N9
56eSYDsKICAgICAgICByZXR1cm4gYOW3sui/kOihjCAke3N956eSYDsKICAgICAgfQoKICAgICAg
ZnVuY3Rpb24gc2V0U3lzQmFyKHZhbElkLCBiYXJJZCwgcGN0KSB7CiAgICAgICAgY29uc3QgdmFs
RWwgPSAkKHZhbElkKTsKICAgICAgICBjb25zdCBiYXJFbCA9ICQoYmFySWQpOwogICAgICAgIGlm
IChwY3QgPT09IG51bGwgfHwgcGN0ID09PSB1bmRlZmluZWQgfHwgIU51bWJlci5pc0Zpbml0ZShO
dW1iZXIocGN0KSkpIHsKICAgICAgICAgIHZhbEVsLnRleHRDb250ZW50ID0gJ+KAlCc7CiAgICAg
ICAgICBiYXJFbC5zdHlsZS53aWR0aCA9ICcwJSc7CiAgICAgICAgICBiYXJFbC5jbGFzc05hbWUg
PSAnJzsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgbiA9IE1hdGgu
bWF4KDAsIE1hdGgubWluKDEwMCwgTnVtYmVyKHBjdCkpKTsKICAgICAgICB2YWxFbC50ZXh0Q29u
dGVudCA9IGAke24udG9GaXhlZCgxKX0lYDsKICAgICAgICBiYXJFbC5zdHlsZS53aWR0aCA9IGAk
e24udG9GaXhlZCgxKX0lYDsKICAgICAgICBiYXJFbC5jbGFzc05hbWUgPSBuID49IDkwID8gJ2Rh
bmdlcicgOiBuID49IDc1ID8gJ3dhcm4nIDogJyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJl
bmRlclN5c3RlbShkYXRhKSB7CiAgICAgICAgY29uc3Qgc2IgPSBkYXRhLnNpbmdfYm94IHx8IHt9
OwogICAgICAgIGNvbnN0IGJhZGdlID0gJCgnI3N5cy1zdGF0dXMtYmFkZ2UnKTsKICAgICAgICBj
b25zdCBzdCA9IFN0cmluZyhzYi5hY3RpdmVfc3RhdGUgfHwgJ3Vua25vd24nKTsKICAgICAgICBp
ZiAoc3QgPT09ICdhY3RpdmUnKSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFkZ2Ug
Z29vZCc7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfov5DooYzkuK0nOwogICAgICAg
IH0gZWxzZSBpZiAoc3QgPT09ICdkcnktcnVuJykgewogICAgICAgICAgYmFkZ2UuY2xhc3NOYW1l
ID0gJ2JhZGdlIGFjY2VudCc7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICfmspnnm5Lp
ooTop4gnOwogICAgICAgIH0gZWxzZSBpZiAoc3QgPT09ICdpbmFjdGl2ZScgfHwgc3QgPT09ICdm
YWlsZWQnIHx8IHN0ID09PSAnZGVhY3RpdmF0aW5nJykgewogICAgICAgICAgYmFkZ2UuY2xhc3NO
YW1lID0gJ2JhZGdlIGRhbmdlcic7CiAgICAgICAgICBiYWRnZS50ZXh0Q29udGVudCA9ICflt7Ll
gZzmraInOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICBiYWRnZS5jbGFzc05hbWUgPSAnYmFk
Z2UnOwogICAgICAgICAgYmFkZ2UudGV4dENvbnRlbnQgPSBzdCA9PT0gJ3Vua25vd24nID8gJ+eK
tuaAgeacquefpScgOiBzdDsKICAgICAgICB9CiAgICAgICAgJCgnI3N5cy11cHRpbWUnKS50ZXh0
Q29udGVudCA9IGZvcm1hdFVwdGltZShzYi51cHRpbWVfc2Vjb25kcyk7CiAgICAgICAgc2V0U3lz
QmFyKCcjc3lzLWNwdS12YWwnLCAnI3N5cy1jcHUtYmFyJywgZGF0YS5jcHVfcGVyY2VudCk7CiAg
ICAgICAgc2V0U3lzQmFyKCcjc3lzLW1lbS12YWwnLCAnI3N5cy1tZW0tYmFyJywgZGF0YS5tZW1v
cnkgPyBkYXRhLm1lbW9yeS5wZXJjZW50IDogbnVsbCk7CiAgICAgICAgc2V0U3lzQmFyKCcjc3lz
LWRpc2stdmFsJywgJyNzeXMtZGlzay1iYXInLCBkYXRhLmRpc2sgPyBkYXRhLmRpc2sucGVyY2Vu
dCA6IG51bGwpOwoKICAgICAgICBjb25zdCBwYXJ0cyA9IFtdOwogICAgICAgIGlmIChkYXRhLm1l
bW9yeSAmJiBkYXRhLm1lbW9yeS50b3RhbF9ieXRlcykgewogICAgICAgICAgcGFydHMucHVzaChg
5YaF5a2YICR7Zm9ybWF0Qnl0ZXMoZGF0YS5tZW1vcnkudXNlZF9ieXRlcyl9IC8gJHtmb3JtYXRC
eXRlcyhkYXRhLm1lbW9yeS50b3RhbF9ieXRlcyl9YCk7CiAgICAgICAgfQogICAgICAgIGlmIChk
YXRhLmRpc2sgJiYgZGF0YS5kaXNrLnRvdGFsX2J5dGVzKSB7CiAgICAgICAgICBwYXJ0cy5wdXNo
KGDno4Hnm5ggJHtmb3JtYXRCeXRlcyhkYXRhLmRpc2sudXNlZF9ieXRlcyl9IC8gJHtmb3JtYXRC
eXRlcyhkYXRhLmRpc2sudG90YWxfYnl0ZXMpfWApOwogICAgICAgIH0KICAgICAgICAkKCcjc3lz
LWRldGFpbCcpLnRleHRDb250ZW50ID0gcGFydHMubGVuZ3RoCiAgICAgICAgICA/IGAke3BhcnRz
LmpvaW4oJyDCtyAnKX0gwrcg5q+PIDUg56eS5Yi35pawYAogICAgICAgICAgOiAoc3QgPT09ICdk
cnktcnVuJyA/ICfmspnnm5LpooTop4jmqKHlvI/vvIjml6Dlrr/kuLvmnLrotYTmupDmlbDmja7v
vIknIDogJ+W9k+WJjeeOr+Wig+aaguS4jeaUr+aMgeS4u+acuui1hOa6kOmHh+mbhicpOwogICAg
ICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkU3lzdGVtKCkgewogICAgICAgIGlmIChzdGF0
ZS5zeXNMb2FkaW5nKSByZXR1cm47CiAgICAgICAgc3RhdGUuc3lzTG9hZGluZyA9IHRydWU7CiAg
ICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvc3lzdGVt
Jyk7CiAgICAgICAgICByZW5kZXJTeXN0ZW0oZGF0YSk7CiAgICAgICAgfSBjYXRjaCAoXykgewog
ICAgICAgICAgJCgnI3N5cy1kZXRhaWwnKS50ZXh0Q29udGVudCA9ICflgaXlurfnm5HmjqfmmoLm
l7bkuI3lj6/nlKjvvIzlsIboh6rliqjph43or5XigKYnOwogICAgICAgIH0gZmluYWxseSB7CiAg
ICAgICAgICBzdGF0ZS5zeXNMb2FkaW5nID0gZmFsc2U7CiAgICAgICAgfQogICAgICB9CgogICAg
ICAvKiBEaXJlY3QgUnVsZXMgKExlZnQtUmlnaHQgU3BsaXQgUGFuZSArIGVUTEQrMSBOb3JtYWxp
emF0aW9uKSAqLwogICAgICBjb25zdCBNVUxUSV9QQVJUX1NVRkZJWEVTID0gbmV3IFNldChbCiAg
ICAgICAgJ2VkdS5jbicsICdnb3YuY24nLCAnY29tLmNuJywgJ25ldC5jbicsICdvcmcuY24nLCAn
YWMuY24nLCAnbWlsLmNuJywKICAgICAgICAnY28udWsnLCAnYWMudWsnLCAnb3JnLnVrJywgJ2dv
di51aycsCiAgICAgICAgJ2NvLmpwJywgJ2FjLmpwJywgJ25lLmpwJywgJ29yLmpwJywgJ2dvLmpw
JywKICAgICAgICAnY29tLmhrJywgJ2VkdS5oaycsICdnb3YuaGsnLCAnb3JnLmhrJywKICAgICAg
ICAnY29tLnR3JywgJ2VkdS50dycsICdnb3YudHcnLCAnb3JnLnR3JywKICAgICAgICAnY29tLmF1
JywgJ2VkdS5hdScsICdnb3YuYXUnLAogICAgICAgICdjb20uc2cnLCAnZWR1LnNnJywKICAgICAg
ICAnY28ua3InLCAnYWMua3InCiAgICAgIF0pOwoKICAgICAgY29uc3QgRFJfR1JPVVBfTUVUQSA9
IHsKICAgICAgICBjbl9wYXBlcnM6IHsgdGl0bGU6ICfkuK3mloforrrmloflupMnLCBkZXNjOiAn
55+l572RIC8g5LiH5pa5IC8g57u05pmuIC8g6LaF5pif562JJyB9LAogICAgICAgIGVuX3BhcGVy
czogeyB0aXRsZTogJ+iLseaWh+iuuuaWh+W6kycsIGRlc2M6ICdJRUVFIC8gRWxzZXZpZXIgLyBT
cHJpbmdlciAvIE5hdHVyZSDnrYknIH0sCiAgICAgICAgY2FtcHVzX2NvbW1vbjogeyB0aXRsZTog
J+aVmeiCsue9kSBlZHUuY24nLCBkZXNjOiAn5YWo5Zu96auY5qCh5Y+K56eR56CU6Zmi5omA5Z+f
5ZCNJyB9LAogICAgICAgIGN1c3RvbTogeyB0aXRsZTogJ+iHquWumuS5ieebtOi/nue9keermScs
IGRlc2M6ICfmiYvliqjmt7vliqDnmoTlhbbku5borrrmlofmiJbmoKHlm63nq5nngrknIH0KICAg
ICAgfTsKCiAgICAgIGZ1bmN0aW9uIG5vcm1hbGl6ZVJvb3REb21haW4ocmF3KSB7CiAgICAgICAg
bGV0IHMgPSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCk7CiAgICAgICAgaWYgKCFzKSByZXR1cm4g
Jyc7CiAgICAgICAgcyA9IHMucmVwbGFjZSgvXi1ccyovLCAnJykudHJpbSgpOwogICAgICAgIGNv
bnN0IHJ1bGVNYXRjaCA9IC9eRE9NQUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5l
eGVjKHMpOwogICAgICAgIGlmIChydWxlTWF0Y2gpIHMgPSBydWxlTWF0Y2hbMV0udHJpbSgpOwog
ICAgICAgIHMgPSBzLnJlcGxhY2UoL15bYS16QS1aXVthLXpBLVowLTkrLi1dKjpcL1wvLywgJycp
OwogICAgICAgIHMgPSBzLnNwbGl0KC9bLz8jXS8pWzBdOwogICAgICAgIGlmIChzLmluY2x1ZGVz
KCdAJykpIHMgPSBzLnNwbGl0KCdAJykucG9wKCk7CiAgICAgICAgaWYgKHMuc3RhcnRzV2l0aCgn
WycpKSByZXR1cm4gJyc7CiAgICAgICAgcyA9IHMuc3BsaXQoJzonKVswXS50b0xvd2VyQ2FzZSgp
LnJlcGxhY2UoL15cLit8XC4rJC9nLCAnJyk7CiAgICAgICAgaWYgKCFzIHx8IHMubGVuZ3RoID4g
MjUzIHx8ICFzLmluY2x1ZGVzKCcuJykpIHJldHVybiAnJzsKICAgICAgICBpZiAoL15cZCsoPzpc
LlxkKyl7M30kLy50ZXN0KHMpKSByZXR1cm4gJyc7CiAgICAgICAgY29uc3QgbGFiZWxzID0gcy5z
cGxpdCgnLicpOwogICAgICAgIGZvciAoY29uc3QgbGJsIG9mIGxhYmVscykgewogICAgICAgICAg
aWYgKCEvXlthLXowLTldKD86W2EtejAtOS1dezAsNjF9W2EtejAtOV0pPyQvLnRlc3QobGJsKSkg
cmV0dXJuICcnOwogICAgICAgIH0KICAgICAgICBpZiAoIS9bYS16XS8udGVzdChsYWJlbHNbbGFi
ZWxzLmxlbmd0aCAtIDFdKSkgcmV0dXJuICcnOwogICAgICAgIGlmIChNVUxUSV9QQVJUX1NVRkZJ
WEVTLmhhcyhzKSkgcmV0dXJuIHM7CiAgICAgICAgaWYgKGxhYmVscy5sZW5ndGggPj0gMyAmJiBN
VUxUSV9QQVJUX1NVRkZJWEVTLmhhcyhsYWJlbHMuc2xpY2UoLTIpLmpvaW4oJy4nKSkpIHsKICAg
ICAgICAgIHJldHVybiBsYWJlbHMuc2xpY2UoLTMpLmpvaW4oJy4nKTsKICAgICAgICB9CiAgICAg
ICAgcmV0dXJuIGxhYmVscy5zbGljZSgtMikuam9pbignLicpOwogICAgICB9CgogICAgICBmdW5j
dGlvbiBnZXRHcm91cElkcygpIHsKICAgICAgICBjb25zdCBpZHMgPSBBcnJheS5pc0FycmF5KHN0
YXRlLmRyRGF0YS5hbGxfZ3JvdXBzKSAmJiBzdGF0ZS5kckRhdGEuYWxsX2dyb3Vwcy5sZW5ndGgK
ICAgICAgICAgID8gc3RhdGUuZHJEYXRhLmFsbF9ncm91cHMKICAgICAgICAgIDogWydjbl9wYXBl
cnMnLCAnZW5fcGFwZXJzJywgJ2NhbXB1c19jb21tb24nLCAnY3VzdG9tJ107CiAgICAgICAgcmV0
dXJuIGlkczsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gZ2V0UHJlc2V0SW5mbyhnaWQpIHsKICAg
ICAgICBjb25zdCBwcmVzZXRzID0gc3RhdGUuZHJEYXRhLnByZXNldHMgfHwge307CiAgICAgICAg
bGV0IGVudHJ5ID0gbnVsbDsKICAgICAgICBpZiAoQXJyYXkuaXNBcnJheShwcmVzZXRzKSkgewog
ICAgICAgICAgZW50cnkgPSBwcmVzZXRzLmZpbmQocCA9PiBwICYmIHAuaWQgPT09IGdpZCkgfHwg
bnVsbDsKICAgICAgICB9IGVsc2UgaWYgKHByZXNldHMgJiYgdHlwZW9mIHByZXNldHMgPT09ICdv
YmplY3QnKSB7CiAgICAgICAgICBlbnRyeSA9IHByZXNldHNbZ2lkXSB8fCBudWxsOwogICAgICAg
IH0KICAgICAgICBjb25zdCBmYWxsYmFjayA9IERSX0dST1VQX01FVEFbZ2lkXSB8fCB7IHRpdGxl
OiBnaWQsIGRlc2M6ICcnIH07CiAgICAgICAgbGV0IHJhd0RvbWFpbnMgPSBbXTsKICAgICAgICBp
ZiAoQXJyYXkuaXNBcnJheShlbnRyeSkpIHJhd0RvbWFpbnMgPSBlbnRyeTsKICAgICAgICBlbHNl
IGlmIChlbnRyeSAmJiB0eXBlb2YgZW50cnkgPT09ICdvYmplY3QnKSByYXdEb21haW5zID0gZW50
cnkuZG9tYWlucyB8fCBlbnRyeS5zaXRlcyB8fCBbXTsKICAgICAgICBjb25zdCBkb21haW5zID0g
cmF3RG9tYWlucy5tYXAoaXRlbSA9PiB7CiAgICAgICAgICBpZiAodHlwZW9mIGl0ZW0gPT09ICdz
dHJpbmcnKSByZXR1cm4geyBkb21haW46IGl0ZW0sIGxhYmVsOiBpdGVtIH07CiAgICAgICAgICBy
ZXR1cm4geyBkb21haW46IFN0cmluZyhpdGVtLmRvbWFpbiB8fCAnJyksIGxhYmVsOiBTdHJpbmco
aXRlbS5sYWJlbCB8fCBpdGVtLm5hbWUgfHwgaXRlbS5kb21haW4gfHwgJycpIH07CiAgICAgICAg
fSkuZmlsdGVyKGl0ZW0gPT4gaXRlbS5kb21haW4pOwogICAgICAgIHJldHVybiB7CiAgICAgICAg
ICBpZDogZ2lkLAogICAgICAgICAgdGl0bGU6IChlbnRyeSAmJiAhQXJyYXkuaXNBcnJheShlbnRy
eSkgJiYgKGVudHJ5LnRpdGxlIHx8IGVudHJ5Lm5hbWUpKSB8fCBmYWxsYmFjay50aXRsZSwKICAg
ICAgICAgIGRlc2M6IChlbnRyeSAmJiAhQXJyYXkuaXNBcnJheShlbnRyeSkgJiYgZW50cnkuZGVz
YykgfHwgZmFsbGJhY2suZGVzYywKICAgICAgICAgIGRvbWFpbnMKICAgICAgICB9OwogICAgICB9
CgogICAgICBhc3luYyBmdW5jdGlvbiBsb2FkRGlyZWN0UnVsZXMoKSB7CiAgICAgICAgaWYgKHN0
YXRlLmRyTG9hZGluZykgcmV0dXJuOwogICAgICAgIHN0YXRlLmRyTG9hZGluZyA9IHRydWU7CiAg
ICAgICAgdHJ5IHsKICAgICAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCByZXF1ZXN0KCcvZGlyZWN0
LXJ1bGVzJyk7CiAgICAgICAgICBzdGF0ZS5kckRhdGEgPSB7CiAgICAgICAgICAgIHByZXNldHM6
IGRhdGEucHJlc2V0cyB8fCB7fSwKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IEFycmF5Lmlz
QXJyYXkoZGF0YS5lbmFibGVkX2dyb3VwcykgPyBkYXRhLmVuYWJsZWRfZ3JvdXBzIDogWydjdXN0
b20nXSwKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogQXJyYXkuaXNBcnJheShkYXRhLmRp
c2FibGVkX2RvbWFpbnMpID8gZGF0YS5kaXNhYmxlZF9kb21haW5zIDogW10sCiAgICAgICAgICAg
IGN1c3RvbV9lbnRyaWVzOiBBcnJheS5pc0FycmF5KGRhdGEuY3VzdG9tX2VudHJpZXMpID8gZGF0
YS5jdXN0b21fZW50cmllcyA6IFtdLAogICAgICAgICAgICBhbGxfZ3JvdXBzOiBBcnJheS5pc0Fy
cmF5KGRhdGEuYWxsX2dyb3VwcykgJiYgZGF0YS5hbGxfZ3JvdXBzLmxlbmd0aAogICAgICAgICAg
ICAgID8gZGF0YS5hbGxfZ3JvdXBzCiAgICAgICAgICAgICAgOiBbJ2NuX3BhcGVycycsICdlbl9w
YXBlcnMnLCAnY2FtcHVzX2NvbW1vbicsICdjdXN0b20nXQogICAgICAgICAgfTsKICAgICAgICAg
IHN0YXRlLmRyTG9hZGVkID0gdHJ1ZTsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAg
ICAgICAgfSBjYXRjaCAoZXJyKSB7CiAgICAgICAgICBydWxlc05hdi5pbm5lckhUTUwgPSBgPGRp
diBjbGFzcz0idi1zdWIiIHN0eWxlPSJwYWRkaW5nOjEycHg7Y29sb3I6dmFyKC0tZGFuZ2VyKSI+
5Yqg6L295aSx6LSl77yaJHtlc2NhcGVIdG1sKGVyci5tZXNzYWdlKX08L2Rpdj5gOwogICAgICAg
IH0gZmluYWxseSB7CiAgICAgICAgICBzdGF0ZS5kckxvYWRpbmcgPSBmYWxzZTsKICAgICAgICB9
CiAgICAgIH0KCiAgICAgIGFzeW5jIGZ1bmN0aW9uIHNhdmVEaXJlY3RSdWxlcyhuZXh0UGF5bG9h
ZCwgc3VjY2Vzc01zZykgewogICAgICAgIGlmIChzdGF0ZS5kclNhdmluZykgcmV0dXJuIGZhbHNl
OwogICAgICAgIHN0YXRlLmRyU2F2aW5nID0gdHJ1ZTsKICAgICAgICB0cnkgewogICAgICAgICAg
Y29uc3QgZGF0YSA9IGF3YWl0IHJlcXVlc3QoJy9kaXJlY3QtcnVsZXMnLCB7CiAgICAgICAgICAg
IG1ldGhvZDogJ1BVVCcsCiAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsKICAgICAg
ICAgICAgICBlbmFibGVkX2dyb3VwczogbmV4dFBheWxvYWQuZW5hYmxlZF9ncm91cHMsCiAgICAg
ICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogbmV4dFBheWxvYWQuZGlzYWJsZWRfZG9tYWlucywK
ICAgICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4dFBheWxvYWQuY3VzdG9tX2VudHJpZXMK
ICAgICAgICAgICAgfSkKICAgICAgICAgIH0pOwogICAgICAgICAgc3RhdGUuZHJEYXRhID0gewog
ICAgICAgICAgICBwcmVzZXRzOiBkYXRhLnByZXNldHMgfHwgc3RhdGUuZHJEYXRhLnByZXNldHMs
CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBBcnJheS5pc0FycmF5KGRhdGEuZW5hYmxlZF9n
cm91cHMpID8gZGF0YS5lbmFibGVkX2dyb3VwcyA6IG5leHRQYXlsb2FkLmVuYWJsZWRfZ3JvdXBz
LAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBBcnJheS5pc0FycmF5KGRhdGEuZGlzYWJs
ZWRfZG9tYWlucykgPyBkYXRhLmRpc2FibGVkX2RvbWFpbnMgOiBuZXh0UGF5bG9hZC5kaXNhYmxl
ZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogQXJyYXkuaXNBcnJheShkYXRh
LmN1c3RvbV9lbnRyaWVzKSA/IGRhdGEuY3VzdG9tX2VudHJpZXMgOiBuZXh0UGF5bG9hZC5jdXN0
b21fZW50cmllcywKICAgICAgICAgICAgYWxsX2dyb3VwczogQXJyYXkuaXNBcnJheShkYXRhLmFs
bF9ncm91cHMpICYmIGRhdGEuYWxsX2dyb3Vwcy5sZW5ndGggPyBkYXRhLmFsbF9ncm91cHMgOiBz
dGF0ZS5kckRhdGEuYWxsX2dyb3VwcwogICAgICAgICAgfTsKICAgICAgICAgIHN0YXRlLmRyTG9h
ZGVkID0gdHJ1ZTsKICAgICAgICAgIHJlbmRlckRpcmVjdFJ1bGVzKCk7CiAgICAgICAgICBpZiAo
c3VjY2Vzc01zZykgdG9hc3Qoc3VjY2Vzc01zZyk7CiAgICAgICAgICByZXR1cm4gdHJ1ZTsKICAg
ICAgICB9IGNhdGNoIChlcnIpIHsKICAgICAgICAgIHRvYXN0KGVyci5tZXNzYWdlLCB0cnVlKTsK
ICAgICAgICAgIHJldHVybiBmYWxzZTsKICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAgc3Rh
dGUuZHJTYXZpbmcgPSBmYWxzZTsKICAgICAgICB9CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHJl
bmRlckRpcmVjdFJ1bGVzKCkgewogICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMo
KTsKICAgICAgICBjb25zdCBlbmFibGVkU2V0ID0gbmV3IFNldChzdGF0ZS5kckRhdGEuZW5hYmxl
ZF9ncm91cHMgfHwgW10pOwogICAgICAgIGNvbnN0IGRpc2FibGVkU2V0ID0gbmV3IFNldChzdGF0
ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSk7CiAgICAgICAgY29uc3QgY3VzdG9tRW50
cmllcyA9IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXTsKICAgICAgICBjb25zdCBh
Y3RpdmVDYXQgPSBzdGF0ZS5kckFjdGl2ZUNhdDsKCiAgICAgICAgY29uc3QgY29uZmlndXJlZFVz
ZXJzID0gc3RhdGUudXNlcnMuZmlsdGVyKHUgPT4gQXJyYXkuaXNBcnJheSh1LmRpcmVjdF9ydWxl
X2dyb3VwcykgJiYgdS5kaXJlY3RfcnVsZV9ncm91cHMubGVuZ3RoID4gMCkubGVuZ3RoOwoKICAg
ICAgICBydWxlc05hdi5pbm5lckhUTUwgPSBncm91cElkcy5tYXAoZ2lkID0+IHsKICAgICAgICAg
IGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBjb25zdCBpc0dyb3Vw
T24gPSBlbmFibGVkU2V0LmhhcyhnaWQpOwogICAgICAgICAgY29uc3QgY3VzdG9tSW5Hcm91cCA9
IGN1c3RvbUVudHJpZXMuZmlsdGVyKGUgPT4gZS5ncm91cCA9PT0gZ2lkKTsKICAgICAgICAgIGNv
bnN0IHRvdGFsQ291bnQgPSBpbmZvLmRvbWFpbnMubGVuZ3RoICsgY3VzdG9tSW5Hcm91cC5sZW5n
dGg7CiAgICAgICAgICBjb25zdCBvbkNvdW50ID0gaW5mby5kb21haW5zLmZpbHRlcihkID0+ICFk
aXNhYmxlZFNldC5oYXMoZC5kb21haW4pKS5sZW5ndGgKICAgICAgICAgICAgKyBjdXN0b21Jbkdy
b3VwLmZpbHRlcihlID0+IGUuZW5hYmxlZCAhPT0gZmFsc2UpLmxlbmd0aDsKICAgICAgICAgIHJl
dHVybiBgPGRpdiBjbGFzcz0icnVsZS1jYXQke2FjdGl2ZUNhdCA9PT0gZ2lkID8gJyBhY3RpdmUn
IDogJyd9IiBkYXRhLWRyLWNhdD0iJHtlc2NhcGVIdG1sKGdpZCl9Ij4KICAgICAgICAgICAgPGRp
diBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAgICAgICAgICAgIDxkaXYgY2xhc3M9InJ1bGUtY2F0
LXRpdGxlIj4ke2VzY2FwZUh0bWwoaW5mby50aXRsZSl9PC9kaXY+CiAgICAgICAgICAgICAgPGRp
diBjbGFzcz0icnVsZS1jYXQtc3ViIj4ke2lzR3JvdXBPbiA/IGDlt7LlkK/nlKggJHtvbkNvdW50
fS8ke3RvdGFsQ291bnR9IOS4que9keermWAgOiAn5pW057uE5bey5YWz6ZetJ308L2Rpdj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxidXR0b24gY2xhc3M9InN3aXRjaCR7aXNHcm91
cE9uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNr
ZWQ9IiR7aXNHcm91cE9ufSIgZGF0YS1kci10b2dnbGUtZ3JvdXA9IiR7ZXNjYXBlSHRtbChnaWQp
fSIgYXJpYS1sYWJlbD0i5YiH5o2iICR7ZXNjYXBlSHRtbChpbmZvLnRpdGxlKX0g5YWo5bGA5byA
5YWzIj48L2J1dHRvbj4KICAgICAgICAgIDwvZGl2PmA7CiAgICAgICAgfSkuam9pbignJykgKyBg
CiAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlcy1kaXZpZGVyIj48L2Rpdj4KICAgICAgICAgIDxk
aXYgY2xhc3M9InJ1bGUtY2F0JHthY3RpdmVDYXQgPT09ICd1c2VycycgPyAnIGFjdGl2ZScgOiAn
J30iIGRhdGEtZHItY2F0PSJ1c2VycyI+CiAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0
aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJydWxlLWNhdC10aXRsZSI+55Sf5pWI55So
5oi3PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0icnVsZS1jYXQtc3ViIj7lt7LphY3n
va4gJHtjb25maWd1cmVkVXNlcnN9LyR7c3RhdGUudXNlcnMubGVuZ3RofSDkuro8L2Rpdj4KICAg
ICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDxzcGFuIGNsYXNzPSJiYWRnZSR7Y29uZmlndXJl
ZFVzZXJzID8gJyBnb29kJyA6ICcnfSI+JHtjb25maWd1cmVkVXNlcnN95Lq6PC9zcGFuPgogICAg
ICAgICAgPC9kaXY+YDsKCiAgICAgICAgaWYgKGFjdGl2ZUNhdCA9PT0gJ3VzZXJzJykgewogICAg
ICAgICAgY29uc3QgdXNlclJvd3MgPSBzdGF0ZS51c2Vycy5tYXAodSA9PiB7CiAgICAgICAgICAg
IGNvbnN0IHVHcm91cHMgPSBBcnJheS5pc0FycmF5KHUuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHUu
ZGlyZWN0X3J1bGVfZ3JvdXBzIDogW107CiAgICAgICAgICAgIGNvbnN0IHVuYW1lID0gZXNjYXBl
SHRtbCh1LnVzZXJuYW1lKTsKICAgICAgICAgICAgY29uc3QgYWxsT24gPSBncm91cElkcy5ldmVy
eShnaWQgPT4gdUdyb3Vwcy5pbmNsdWRlcyhnaWQpKTsKICAgICAgICAgICAgY29uc3QgcGlsbHMg
PSBncm91cElkcy5tYXAoZ2lkID0+IHsKICAgICAgICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJl
c2V0SW5mbyhnaWQpOwogICAgICAgICAgICAgIGNvbnN0IGNoZWNrZWQgPSB1R3JvdXBzLmluY2x1
ZGVzKGdpZCk7CiAgICAgICAgICAgICAgY29uc3QgZ09mZiA9ICFlbmFibGVkU2V0LmhhcyhnaWQp
OwogICAgICAgICAgICAgIHJldHVybiBgPGJ1dHRvbiBjbGFzcz0iZ3JwLXBpbGwke2NoZWNrZWQg
PyAnIG9uJyA6ICcnfSR7Z09mZiA/ICcgZ2xvYmFsLW9mZicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIK
ICAgICAgICAgICAgICAgIHRpdGxlPSIke2dPZmYgPyAn6K+l5YiG57uE5Zyo5bem5L6n5YWo5bGA
5bey5YWz6Zet77yI5Y+W5Lqk6ZuG5pqC5LiN55Sf5pWI77yJJyA6ICfngrnlh7vliIfmjaLor6Xn
lKjmiLfmmK/lkKblkK/nlKjmraTliIbnu4QnfSIKICAgICAgICAgICAgICAgIGRhdGEtZHItdXNl
ci1waWxsPSIke3VuYW1lfSIgZGF0YS1kci1naWQ9IiR7ZXNjYXBlSHRtbChnaWQpfSI+JHtjaGVj
a2VkID8gJ+KckyAnIDogJyd9JHtlc2NhcGVIdG1sKGluZm8udGl0bGUpfSR7Z09mZiA/ICfvvIjl
hajlsYDlhbPvvIknIDogJyd9PC9idXR0b24+YDsKICAgICAgICAgICAgfSkuam9pbignJyk7CiAg
ICAgICAgICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtIiBzdHlsZT0iZmxleC1kaXJl
Y3Rpb246Y29sdW1uO2FsaWduLWl0ZW1zOnN0cmV0Y2g7Z2FwOjZweCI+CiAgICAgICAgICAgICAg
PGRpdiBzdHlsZT0iZGlzcGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtqdXN0aWZ5LWNvbnRl
bnQ6c3BhY2UtYmV0d2VlbjtnYXA6MTBweCI+CiAgICAgICAgICAgICAgICA8ZGl2IHN0eWxlPSJk
aXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dhcDoxMHB4O21pbi13aWR0aDowIj4KICAg
ICAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iYXZhdGFyJHt1LmlzX2FkbWluID8gJyBhZG0nIDog
Jyd9IiBzdHlsZT0id2lkdGg6MzBweDtoZWlnaHQ6MzBweDtmb250LXNpemU6MTJweDtib3JkZXIt
cmFkaXVzOjhweCI+JHtlc2NhcGVIdG1sKCh1LnVzZXJuYW1lIHx8ICc/Jykuc2xpY2UoMCwgMSku
dG9VcHBlckNhc2UoKSl9PC9kaXY+CiAgICAgICAgICAgICAgICAgIDxkaXYgc3R5bGU9Im1pbi13
aWR0aDowIj4KICAgICAgICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLW5hbWUiPiR7dW5h
bWV9JHt1Lm5vdGUgPyBgIDxzcGFuIGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtd2VpZ2h0OjQw
MCI+wrcgJHtlc2NhcGVIdG1sKHUubm90ZSl9PC9zcGFuPmAgOiAnJ308L2Rpdj4KICAgICAgICAg
ICAgICAgICAgICA8ZGl2IGNsYXNzPSJ2LXN1YiIgc3R5bGU9ImZvbnQtc2l6ZToxMXB4Ij4ke3Uu
c3ViX21vZGUgPT09ICdub3JtYWwnID8gJ+W4uOinhOWIhua1gScgOiAn5qCh5Zut5YWN5rWBJ30g
wrcg5bey6YCJICR7dUdyb3Vwcy5sZW5ndGh9LyR7Z3JvdXBJZHMubGVuZ3RofSDnu4Q8L2Rpdj4K
ICAgICAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgICA8L2Rpdj4KICAgICAgICAg
ICAgICAgIDxidXR0b24gY2xhc3M9ImJ0biBzbSIgdHlwZT0iYnV0dG9uIiBkYXRhLWRyLXVzZXIt
YWxsPSIke3VuYW1lfSI+JHthbGxPbiA/ICfmuIXnqbonIDogJ+WFqOmAiSd9PC9idXR0b24+CiAg
ICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0iZ3JwLXBpbGxzIj4k
e3BpbGxzfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj5gOwogICAgICAgICAgfSkuam9pbignJyk7
CgogICAgICAgICAgcnVsZXNEZXRhaWwuaW5uZXJIVE1MID0gYAogICAgICAgICAgICA8ZGl2IGNs
YXNzPSJydWxlcy1kZXRhaWwtaGVhZCI+CiAgICAgICAgICAgICAgPGRpdj4KICAgICAgICAgICAg
ICAgIDxzdHJvbmcgc3R5bGU9ImZvbnQtc2l6ZToxNnB4Ij7nlJ/mlYjnlKjmiLfkuI7liIbnu4Tp
hY3nva48L3N0cm9uZz4KICAgICAgICAgICAgICAgIDxkaXYgY2xhc3M9InYtc3ViIj7mjInnlKjm
iLfli77pgInopoHlkK/nlKjnmoTnm7Tov57liIbnu4TvvJvkuI7lt6bkvqfliIbnu4TnmoTlhajl
sYDlvIDlhbPlj5bkuqTpm4bnlJ/mlYg8L2Rpdj4KICAgICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7Z2FwOjhweCI+CiAgICAgICAgICAgICAg
ICA8YnV0dG9uIGNsYXNzPSJidG4gc20iIHR5cGU9ImJ1dHRvbiIgZGF0YS1kci1idWxrLXVzZXJz
PSJhbGwiPuWFqOWRmOWFqOmAiTwvYnV0dG9uPgogICAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFz
cz0iYnRuIHNtIiB0eXBlPSJidXR0b24iIGRhdGEtZHItYnVsay11c2Vycz0ibm9uZSI+5YWo5ZGY
5riF56m6PC9idXR0b24+CiAgICAgICAgICAgICAgPC9kaXY+CiAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmdyaWQ7Z2FwOjEwcHgiPiR7dXNlclJvd3Mg
fHwgJzxkaXYgY2xhc3M9InYtc3ViIj7mmoLml6DnlKjmiLc8L2Rpdj4nfTwvZGl2PmA7CiAgICAg
ICAgICByZXR1cm47CiAgICAgICAgfQoKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5m
byhhY3RpdmVDYXQpOwogICAgICAgIGNvbnN0IGlzR3JvdXBPbiA9IGVuYWJsZWRTZXQuaGFzKGFj
dGl2ZUNhdCk7CiAgICAgICAgY29uc3QgY3VzdG9tSW5Hcm91cCA9IGN1c3RvbUVudHJpZXMKICAg
ICAgICAgIC5tYXAoKGVudHJ5LCBpZHgpID0+ICh7IGVudHJ5LCBpZHggfSkpCiAgICAgICAgICAu
ZmlsdGVyKGl0ZW0gPT4gaXRlbS5lbnRyeS5ncm91cCA9PT0gYWN0aXZlQ2F0KTsKCiAgICAgICAg
Y29uc3QgY3VzdG9tQ2FyZHMgPSBjdXN0b21Jbkdyb3VwLm1hcCgoeyBlbnRyeSwgaWR4IH0pID0+
IHsKICAgICAgICAgIGNvbnN0IGlzT24gPSBlbnRyeS5lbmFibGVkICE9PSBmYWxzZTsKICAgICAg
ICAgIHJldHVybiBgPGRpdiBjbGFzcz0ic2l0ZS1pdGVtJHshaXNHcm91cE9uIHx8ICFpc09uID8g
JyBvZmYnIDogJyd9Ij4KICAgICAgICAgICAgPGRpdiBzdHlsZT0ibWluLXdpZHRoOjAiPgogICAg
ICAgICAgICAgIDxkaXYgY2xhc3M9InNpdGUtbmFtZSI+JHtlc2NhcGVIdG1sKGVudHJ5LmxhYmVs
IHx8IGVudHJ5LmRvbWFpbil9IDxzcGFuIGNsYXNzPSJiYWRnZSBhY2NlbnQiIHN0eWxlPSJmb250
LXNpemU6MTBweDtwYWRkaW5nOjFweCA2cHg7bWFyZ2luLWxlZnQ6NHB4Ij7mlrDlop48L3NwYW4+
PC9kaXY+CiAgICAgICAgICAgICAgPGRpdiBjbGFzcz0ic2l0ZS1kb21haW4iPkRPTUFJTi1TVUZG
SVgsJHtlc2NhcGVIdG1sKGVudHJ5LmRvbWFpbil9PC9kaXY+CiAgICAgICAgICAgIDwvZGl2Pgog
ICAgICAgICAgICA8ZGl2IHN0eWxlPSJkaXNwbGF5OmZsZXg7YWxpZ24taXRlbXM6Y2VudGVyO2dh
cDo2cHg7ZmxleDowIDAgYXV0byI+CiAgICAgICAgICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNo
JHtpc09uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNo
ZWNrZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9nZ2xlLWN1c3RvbT0iJHtpZHh9IiBhcmlhLWxhYmVs
PSLlvIDlhbMgJHtlc2NhcGVIdG1sKGVudHJ5LmRvbWFpbil9Ij48L2J1dHRvbj4KICAgICAgICAg
ICAgICA8YnV0dG9uIGNsYXNzPSJidG4gc20gZGFuZ2VyIiB0eXBlPSJidXR0b24iIGRhdGEtZHIt
ZGVsLWN1c3RvbT0iJHtpZHh9Ij7liKA8L2J1dHRvbj4KICAgICAgICAgICAgPC9kaXY+CiAgICAg
ICAgICA8L2Rpdj5gOwogICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBjb25zdCBwcmVzZXRD
YXJkcyA9IGluZm8uZG9tYWlucy5tYXAoaXRlbSA9PiB7CiAgICAgICAgICBjb25zdCBpc09uID0g
IWRpc2FibGVkU2V0LmhhcyhpdGVtLmRvbWFpbik7CiAgICAgICAgICByZXR1cm4gYDxkaXYgY2xh
c3M9InNpdGUtaXRlbSR7IWlzR3JvdXBPbiB8fCAhaXNPbiA/ICcgb2ZmJyA6ICcnfSI+CiAgICAg
ICAgICAgIDxkaXYgc3R5bGU9Im1pbi13aWR0aDowIj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNz
PSJzaXRlLW5hbWUiPiR7ZXNjYXBlSHRtbChpdGVtLmxhYmVsIHx8IGl0ZW0uZG9tYWluKX08L2Rp
dj4KICAgICAgICAgICAgICA8ZGl2IGNsYXNzPSJzaXRlLWRvbWFpbiI+RE9NQUlOLVNVRkZJWCwk
e2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfTwvZGl2PgogICAgICAgICAgICA8L2Rpdj4KICAgICAg
ICAgICAgPGJ1dHRvbiBjbGFzcz0ic3dpdGNoJHtpc09uID8gJyBvbicgOiAnJ30iIHR5cGU9ImJ1
dHRvbiIgcm9sZT0ic3dpdGNoIiBhcmlhLWNoZWNrZWQ9IiR7aXNPbn0iIGRhdGEtZHItdG9nZ2xl
LXByZXNldD0iJHtlc2NhcGVIdG1sKGl0ZW0uZG9tYWluKX0iIGFyaWEtbGFiZWw9IuW8gOWFsyAk
e2VzY2FwZUh0bWwoaXRlbS5kb21haW4pfSI+PC9idXR0b24+CiAgICAgICAgICA8L2Rpdj5gOwog
ICAgICAgIH0pLmpvaW4oJycpOwoKICAgICAgICBydWxlc0RldGFpbC5pbm5lckhUTUwgPSBgCiAg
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
ICAgIDxkaXYgY2xhc3M9InNpdGUtbGlzdCI+JHtjdXN0b21DYXJkc30ke3ByZXNldENhcmRzIHx8
ICghY3VzdG9tQ2FyZHMgPyAnPGRpdiBjbGFzcz0idi1zdWIiIHN0eWxlPSJncmlkLWNvbHVtbjox
IC8gLTEiPuaaguaXoOe9keerme+8jOWcqOS4iuaWuei+k+WFpee9keWdgOaIluWfn+WQjeWNs+WP
r+a3u+WKoDwvZGl2PicgOiAnJyl9PC9kaXY+YDsKICAgICAgfQoKICAgICAgYXN5bmMgZnVuY3Rp
b24gYWRkRGlyZWN0UnVsZUZyb21CYXIoKSB7CiAgICAgICAgY29uc3QgZG9tYWluSW5wdXQgPSAk
KCcjZHItbmV3LWRvbWFpbicpOwogICAgICAgIGNvbnN0IGxhYmVsSW5wdXQgPSAkKCcjZHItbmV3
LWxhYmVsJyk7CiAgICAgICAgaWYgKCFkb21haW5JbnB1dCkgcmV0dXJuOwogICAgICAgIGNvbnN0
IGRvbWFpbiA9IG5vcm1hbGl6ZVJvb3REb21haW4oZG9tYWluSW5wdXQudmFsdWUpOwogICAgICAg
IGlmICghZG9tYWluKSB7CiAgICAgICAgICB0b2FzdCgn6K+36L6T5YWl5pyJ5pWI55qE5Z+f5ZCN
5oiW572R5Z2AJywgdHJ1ZSk7CiAgICAgICAgICBkb21haW5JbnB1dC5mb2N1cygpOwogICAgICAg
ICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBjb25zdCBnaWQgPSBzdGF0ZS5kckFjdGl2ZUNh
dDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0SW5mbyhnaWQpOwogICAgICAgIGlmIChp
bmZvLmRvbWFpbnMuc29tZShkID0+IGQuZG9tYWluID09PSBkb21haW4pKSB7CiAgICAgICAgICB0
b2FzdChgJHtkb21haW59IOW3suWcqOacrOe7hOWGhee9ruWQjeWNleS4rWAsIHRydWUpOwogICAg
ICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoKHN0YXRlLmRyRGF0YS5jdXN0b21f
ZW50cmllcyB8fCBbXSkuc29tZShlID0+IGUuZ3JvdXAgPT09IGdpZCAmJiBlLmRvbWFpbiA9PT0g
ZG9tYWluKSkgewogICAgICAgICAgdG9hc3QoYCR7ZG9tYWlufSDlt7LlrZjlnKjkuo7mnKznu4Rg
LCB0cnVlKTsKICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgY29uc3QgbGFiZWwg
PSAobGFiZWxJbnB1dCA/IGxhYmVsSW5wdXQudmFsdWUudHJpbSgpIDogJycpIHx8IGRvbWFpbjsK
ICAgICAgICBjb25zdCBuZXh0RW50cmllcyA9IFt7IGdyb3VwOiBnaWQsIGRvbWFpbiwgbGFiZWws
IGVuYWJsZWQ6IHRydWUgfSwgLi4uKHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSld
OwogICAgICAgIGNvbnN0IG9rID0gYXdhaXQgc2F2ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgIGVu
YWJsZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICBkaXNh
YmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucywKICAgICAgICAgIGN1
c3RvbV9lbnRyaWVzOiBuZXh0RW50cmllcwogICAgICAgIH0sIGDlt7Lmt7vliqAgRE9NQUlOLVNV
RkZJWCwke2RvbWFpbn1gKTsKICAgICAgICBpZiAob2sgJiYgJCgnI2RyLW5ldy1kb21haW4nKSkg
ewogICAgICAgICAgJCgnI2RyLW5ldy1kb21haW4nKS52YWx1ZSA9ICcnOwogICAgICAgICAgaWYg
KCQoJyNkci1uZXctbGFiZWwnKSkgJCgnI2RyLW5ldy1sYWJlbCcpLnZhbHVlID0gJyc7CiAgICAg
ICAgfQogICAgICB9CgogICAgICBhc3luYyBmdW5jdGlvbiBwYXRjaFVzZXJEaXJlY3RHcm91cHMo
dXNlcm5hbWUsIGdyb3VwcywgbXNnKSB7CiAgICAgICAgY29uc3QgcmVzID0gYXdhaXQgbXV0YXRl
KAogICAgICAgICAgYC91c2Vycy8ke2VuY29kZVVSSUNvbXBvbmVudCh1c2VybmFtZSl9L2RpcmVj
dC1ydWxlc2AsCiAgICAgICAgICAnUEFUQ0gnLAogICAgICAgICAgeyBncm91cHMgfSwKICAgICAg
ICAgIG1zZwogICAgICAgICk7CiAgICAgICAgaWYgKHJlcykgcmVuZGVyRGlyZWN0UnVsZXMoKTsK
ICAgICAgfQoKICAgICAgcnVsZXNOYXYuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBhc3luYyBl
ID0+IHsKICAgICAgICBjb25zdCBzdyA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLXRvZ2ds
ZS1ncm91cF0nKTsKICAgICAgICBpZiAoc3cpIHsKICAgICAgICAgIGUuc3RvcFByb3BhZ2F0aW9u
KCk7CiAgICAgICAgICBjb25zdCBnaWQgPSBzdy5kYXRhc2V0LmRyVG9nZ2xlR3JvdXA7CiAgICAg
ICAgICBjb25zdCBzZXQgPSBuZXcgU2V0KHN0YXRlLmRyRGF0YS5lbmFibGVkX2dyb3VwcyB8fCBb
XSk7CiAgICAgICAgICBjb25zdCB0dXJuaW5nT24gPSAhc2V0LmhhcyhnaWQpOwogICAgICAgICAg
aWYgKHR1cm5pbmdPbikgc2V0LmFkZChnaWQpOyBlbHNlIHNldC5kZWxldGUoZ2lkKTsKICAgICAg
ICAgIGNvbnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBhd2FpdCBzYXZl
RGlyZWN0UnVsZXMoewogICAgICAgICAgICBlbmFibGVkX2dyb3VwczogQXJyYXkuZnJvbShzZXQp
LAogICAgICAgICAgICBkaXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9t
YWlucywKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50
cmllcwogICAgICAgICAgfSwgYOW3siR7dHVybmluZ09uID8gJ+W8gOWQrycgOiAn5YWz6ZetJ33j
gIwke2luZm8udGl0bGV944CNYCk7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAg
IGNvbnN0IGNhdCA9IGUudGFyZ2V0LmNsb3Nlc3QoJ1tkYXRhLWRyLWNhdF0nKTsKICAgICAgICBp
ZiAoY2F0KSB7CiAgICAgICAgICBzdGF0ZS5kckFjdGl2ZUNhdCA9IGNhdC5kYXRhc2V0LmRyQ2F0
OwogICAgICAgICAgcmVuZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICB9CiAgICAgIH0pOwoKICAg
ICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcignaW5wdXQnLCBlID0+IHsKICAgICAgICBp
ZiAoZS50YXJnZXQuaWQgIT09ICdkci1uZXctZG9tYWluJykgcmV0dXJuOwogICAgICAgIGNvbnN0
IHByZXZpZXcgPSAkKCcjZHItYWRkLXByZXZpZXcnKTsKICAgICAgICBpZiAoIXByZXZpZXcpIHJl
dHVybjsKICAgICAgICBjb25zdCByYXcgPSBlLnRhcmdldC52YWx1ZS50cmltKCk7CiAgICAgICAg
aWYgKCFyYXcpIHsKICAgICAgICAgIHByZXZpZXcuY2xhc3NOYW1lID0gJ2FkZC1wcmV2aWV3JzsK
ICAgICAgICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSAn6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN77yI
5aaCIGxpYi5uZXUuZWR1LmNuIOKGkiBuZXUuZWR1LmNu77yMZWR1LmNuIOS/neaMgeS4jeWPmO+8
iSc7CiAgICAgICAgICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGNvbnN0IGRvbSA9IG5vcm1h
bGl6ZVJvb3REb21haW4ocmF3KTsKICAgICAgICBpZiAoZG9tKSB7CiAgICAgICAgICBwcmV2aWV3
LmNsYXNzTmFtZSA9ICdhZGQtcHJldmlldyBvayc7CiAgICAgICAgICBwcmV2aWV3LnRleHRDb250
ZW50ID0gYOWwhua3u+WKoO+8mkRPTUFJTi1TVUZGSVgsJHtkb219YDsKICAgICAgICB9IGVsc2Ug
ewogICAgICAgICAgcHJldmlldy5jbGFzc05hbWUgPSAnYWRkLXByZXZpZXcgZXJyJzsKICAgICAg
ICAgIHByZXZpZXcudGV4dENvbnRlbnQgPSAn6K+36L6T5YWl5pyJ5pWI5Z+f5ZCN5oiW572R5Z2A
77yI5LiN5pSv5oyB57qvIElQIOaIlumdnuazleWtl+espu+8iSc7CiAgICAgICAgfQogICAgICB9
KTsKCiAgICAgIHJ1bGVzRGV0YWlsLmFkZEV2ZW50TGlzdGVuZXIoJ2tleWRvd24nLCBlID0+IHsK
ICAgICAgICBpZiAoZS5rZXkgPT09ICdFbnRlcicgJiYgKGUudGFyZ2V0LmlkID09PSAnZHItbmV3
LWRvbWFpbicgfHwgZS50YXJnZXQuaWQgPT09ICdkci1uZXctbGFiZWwnKSkgewogICAgICAgICAg
ZS5wcmV2ZW50RGVmYXVsdCgpOwogICAgICAgICAgYWRkRGlyZWN0UnVsZUZyb21CYXIoKTsKICAg
ICAgICB9CiAgICAgIH0pOwoKICAgICAgcnVsZXNEZXRhaWwuYWRkRXZlbnRMaXN0ZW5lcignY2xp
Y2snLCBhc3luYyBlID0+IHsKICAgICAgICBjb25zdCBidG4gPSBlLnRhcmdldC5jbG9zZXN0KCdi
dXR0b24nKTsKICAgICAgICBpZiAoIWJ0bikgcmV0dXJuOwogICAgICAgIGlmIChidG4uaWQgPT09
ICdkci1hZGQtYnRuJykgewogICAgICAgICAgYXdhaXQgYWRkRGlyZWN0UnVsZUZyb21CYXIoKTsK
ICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICAgICAgaWYgKGJ0bi5kYXRhc2V0LmRyVG9n
Z2xlUHJlc2V0KSB7CiAgICAgICAgICBjb25zdCBkb20gPSBidG4uZGF0YXNldC5kclRvZ2dsZVBy
ZXNldDsKICAgICAgICAgIGNvbnN0IHNldCA9IG5ldyBTZXQoc3RhdGUuZHJEYXRhLmRpc2FibGVk
X2RvbWFpbnMgfHwgW10pOwogICAgICAgICAgY29uc3QgdHVybmluZ09uID0gc2V0Lmhhcyhkb20p
OwogICAgICAgICAgaWYgKHR1cm5pbmdPbikgc2V0LmRlbGV0ZShkb20pOyBlbHNlIHNldC5hZGQo
ZG9tKTsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJs
ZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2Fi
bGVkX2RvbWFpbnM6IEFycmF5LmZyb20oc2V0KSwKICAgICAgICAgICAgY3VzdG9tX2VudHJpZXM6
IHN0YXRlLmRyRGF0YS5jdXN0b21fZW50cmllcwogICAgICAgICAgfSwgYCR7ZG9tfSDlt7Ike3R1
cm5pbmdPbiA/ICflkK/nlKgnIDogJ+WBnOeUqCd9YCk7CiAgICAgICAgICByZXR1cm47CiAgICAg
ICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kclRvZ2dsZUN1c3RvbSAhPT0gdW5kZWZpbmVk
KSB7CiAgICAgICAgICBjb25zdCBpZHggPSBOdW1iZXIoYnRuLmRhdGFzZXQuZHJUb2dnbGVDdXN0
b20pOwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMg
fHwgW10pLm1hcCgoaXRlbSwgaSkgPT4gKAogICAgICAgICAgICBpID09PSBpZHggPyB7IC4uLml0
ZW0sIGVuYWJsZWQ6IGl0ZW0uZW5hYmxlZCA9PT0gZmFsc2UgfSA6IGl0ZW0KICAgICAgICAgICkp
OwogICAgICAgICAgY29uc3QgdGFyZ2V0ID0gbmV4dFtpZHhdOwogICAgICAgICAgYXdhaXQgc2F2
ZURpcmVjdFJ1bGVzKHsKICAgICAgICAgICAgZW5hYmxlZF9ncm91cHM6IHN0YXRlLmRyRGF0YS5l
bmFibGVkX2dyb3VwcywKICAgICAgICAgICAgZGlzYWJsZWRfZG9tYWluczogc3RhdGUuZHJEYXRh
LmRpc2FibGVkX2RvbWFpbnMsCiAgICAgICAgICAgIGN1c3RvbV9lbnRyaWVzOiBuZXh0CiAgICAg
ICAgICB9LCB0YXJnZXQgPyBgJHt0YXJnZXQuZG9tYWlufSDlt7Ike3RhcmdldC5lbmFibGVkID8g
J+WQr+eUqCcgOiAn5YGc55SoJ31gIDogJ+W3suabtOaWsCcpOwogICAgICAgICAgcmV0dXJuOwog
ICAgICAgIH0KICAgICAgICBpZiAoYnRuLmRhdGFzZXQuZHJEZWxDdXN0b20gIT09IHVuZGVmaW5l
ZCkgewogICAgICAgICAgY29uc3QgaWR4ID0gTnVtYmVyKGJ0bi5kYXRhc2V0LmRyRGVsQ3VzdG9t
KTsKICAgICAgICAgIGNvbnN0IHJlbW92ZWQgPSAoc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVz
IHx8IFtdKVtpZHhdOwogICAgICAgICAgY29uc3QgbmV4dCA9IChzdGF0ZS5kckRhdGEuY3VzdG9t
X2VudHJpZXMgfHwgW10pLmZpbHRlcigoXywgaSkgPT4gaSAhPT0gaWR4KTsKICAgICAgICAgIGF3
YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAgICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBzdGF0ZS5k
ckRhdGEuZW5hYmxlZF9ncm91cHMsCiAgICAgICAgICAgIGRpc2FibGVkX2RvbWFpbnM6IHN0YXRl
LmRyRGF0YS5kaXNhYmxlZF9kb21haW5zLAogICAgICAgICAgICBjdXN0b21fZW50cmllczogbmV4
dAogICAgICAgICAgfSwgcmVtb3ZlZCA/IGDlt7LliKDpmaQgJHtyZW1vdmVkLmRvbWFpbn1gIDog
J+W3suWIoOmZpCcpOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBpZiAoYnRu
LmRhdGFzZXQuZHJVc2VyUGlsbCkgewogICAgICAgICAgY29uc3QgdW5hbWUgPSBidG4uZGF0YXNl
dC5kclVzZXJQaWxsOwogICAgICAgICAgY29uc3QgZ2lkID0gYnRuLmRhdGFzZXQuZHJHaWQ7CiAg
ICAgICAgICBjb25zdCB1c2VyID0gc3RhdGUudXNlcnMuZmluZCh1ID0+IHUudXNlcm5hbWUgPT09
IHVuYW1lKTsKICAgICAgICAgIGlmICghdXNlcikgcmV0dXJuOwogICAgICAgICAgY29uc3Qgc2V0
ID0gbmV3IFNldChBcnJheS5pc0FycmF5KHVzZXIuZGlyZWN0X3J1bGVfZ3JvdXBzKSA/IHVzZXIu
ZGlyZWN0X3J1bGVfZ3JvdXBzIDogW10pOwogICAgICAgICAgaWYgKHNldC5oYXMoZ2lkKSkgc2V0
LmRlbGV0ZShnaWQpOyBlbHNlIHNldC5hZGQoZ2lkKTsKICAgICAgICAgIGF3YWl0IHBhdGNoVXNl
ckRpcmVjdEdyb3Vwcyh1bmFtZSwgQXJyYXkuZnJvbShzZXQpLCBg5bey5pu05pawICR7dW5hbWV9
IOeahOebtOi/nuWIhue7hGApOwogICAgICAgICAgcmV0dXJuOwogICAgICAgIH0KICAgICAgICBp
ZiAoYnRuLmRhdGFzZXQuZHJVc2VyQWxsKSB7CiAgICAgICAgICBjb25zdCB1bmFtZSA9IGJ0bi5k
YXRhc2V0LmRyVXNlckFsbDsKICAgICAgICAgIGNvbnN0IHVzZXIgPSBzdGF0ZS51c2Vycy5maW5k
KHUgPT4gdS51c2VybmFtZSA9PT0gdW5hbWUpOwogICAgICAgICAgaWYgKCF1c2VyKSByZXR1cm47
CiAgICAgICAgICBjb25zdCBhbGxJZHMgPSBnZXRHcm91cElkcygpOwogICAgICAgICAgY29uc3Qg
Y3VyID0gQXJyYXkuaXNBcnJheSh1c2VyLmRpcmVjdF9ydWxlX2dyb3VwcykgPyB1c2VyLmRpcmVj
dF9ydWxlX2dyb3VwcyA6IFtdOwogICAgICAgICAgY29uc3QgbmV4dCA9IGFsbElkcy5ldmVyeShp
ZCA9PiBjdXIuaW5jbHVkZXMoaWQpKSA/IFtdIDogWy4uLmFsbElkc107CiAgICAgICAgICBhd2Fp
dCBwYXRjaFVzZXJEaXJlY3RHcm91cHModW5hbWUsIG5leHQsIGDlt7Ike25leHQubGVuZ3RoID8g
J+WFqOmAiScgOiAn5riF56m6J30gJHt1bmFtZX0g55qE55u06L+e5YiG57uEYCk7CiAgICAgICAg
ICByZXR1cm47CiAgICAgICAgfQogICAgICAgIGlmIChidG4uZGF0YXNldC5kckJ1bGtVc2Vycykg
ewogICAgICAgICAgY29uc3Qgc2VsZWN0QWxsID0gYnRuLmRhdGFzZXQuZHJCdWxrVXNlcnMgPT09
ICdhbGwnOwogICAgICAgICAgY29uc3QgdGFyZ2V0R3JvdXBzID0gc2VsZWN0QWxsID8gWy4uLmdl
dEdyb3VwSWRzKCldIDogW107CiAgICAgICAgICBpZiAoc3RhdGUuYnVzeSkgcmV0dXJuOwogICAg
ICAgICAgc3RhdGUuYnVzeSA9IHRydWU7CiAgICAgICAgICB0cnkgewogICAgICAgICAgICBmb3Ig
KGNvbnN0IHUgb2Ygc3RhdGUudXNlcnMpIHsKICAgICAgICAgICAgICBhd2FpdCByZXF1ZXN0KGAv
dXNlcnMvJHtlbmNvZGVVUklDb21wb25lbnQodS51c2VybmFtZSl9L2RpcmVjdC1ydWxlc2AsIHsK
ICAgICAgICAgICAgICAgIG1ldGhvZDogJ1BBVENIJywKICAgICAgICAgICAgICAgIGJvZHk6IEpT
T04uc3RyaW5naWZ5KHsgZ3JvdXBzOiB0YXJnZXRHcm91cHMgfSkKICAgICAgICAgICAgICB9KTsK
ICAgICAgICAgICAgfQogICAgICAgICAgICB0b2FzdChzZWxlY3RBbGwgPyAn5bey5Li65YWo6YOo
55So5oi35YWo6YCJ55u06L+e5YiG57uEJyA6ICflt7LkuLrlhajpg6jnlKjmiLfmuIXnqbrnm7To
v57liIbnu4QnKTsKICAgICAgICAgICAgYXdhaXQgbG9hZCh0cnVlKTsKICAgICAgICAgICAgcmVu
ZGVyRGlyZWN0UnVsZXMoKTsKICAgICAgICAgIH0gY2F0Y2ggKGVycikgewogICAgICAgICAgICB0
b2FzdChlcnIubWVzc2FnZSwgdHJ1ZSk7CiAgICAgICAgICB9IGZpbmFsbHkgewogICAgICAgICAg
ICBzdGF0ZS5idXN5ID0gZmFsc2U7CiAgICAgICAgICB9CiAgICAgICAgfQogICAgICB9KTsKCiAg
ICAgIC8qIERpcmVjdCBSdWxlcyBVbmlmaWVkIENyb3NzLUdyb3VwIEltcG9ydCAvIEV4cG9ydCAq
LwogICAgICBjb25zdCBHUk9VUF9BTElBU19NQVAgPSB7CiAgICAgICAgY25fcGFwZXJzOiAnY25f
cGFwZXJzJywgJ+S4reaWh+iuuuaWh+W6kyc6ICdjbl9wYXBlcnMnLCAn5Lit5paH6K665paHJzog
J2NuX3BhcGVycycsCiAgICAgICAgZW5fcGFwZXJzOiAnZW5fcGFwZXJzJywgJ+iLseaWh+iuuuaW
h+W6kyc6ICdlbl9wYXBlcnMnLCAn6Iux5paH6K665paHJzogJ2VuX3BhcGVycycsCiAgICAgICAg
Y2FtcHVzX2NvbW1vbjogJ2NhbXB1c19jb21tb24nLCAn5pWZ6IKy572RIGVkdS5jbic6ICdjYW1w
dXNfY29tbW9uJywgJ+aVmeiCsue9kWVkdS5jbic6ICdjYW1wdXNfY29tbW9uJywgJ+aVmeiCsue9
kSc6ICdjYW1wdXNfY29tbW9uJywgJ+agoeWbree9kSc6ICdjYW1wdXNfY29tbW9uJywKICAgICAg
ICBjdXN0b206ICdjdXN0b20nLCAn6Ieq5a6a5LmJ55u06L+e572R56uZJzogJ2N1c3RvbScsICfo
h6rlrprkuYnnm7Tov54nOiAnY3VzdG9tJywgJ+iHquWumuS5iSc6ICdjdXN0b20nCiAgICAgIH07
CgogICAgICBmdW5jdGlvbiByZXNvbHZlR3JvdXBJZChyYXcpIHsKICAgICAgICBjb25zdCBrZXkg
PSBTdHJpbmcocmF3IHx8ICcnKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICByZXR1cm4g
R1JPVVBfQUxJQVNfTUFQW2tleV0gfHwgJyc7CiAgICAgIH0KCiAgICAgIGZ1bmN0aW9uIHBhcnNl
RW5hYmxlZEZsYWcodmFsLCBmYWxsYmFjayA9IHRydWUpIHsKICAgICAgICBpZiAodmFsID09PSB1
bmRlZmluZWQgfHwgdmFsID09PSBudWxsIHx8IHZhbCA9PT0gJycpIHJldHVybiBmYWxsYmFjazsK
ICAgICAgICBpZiAodHlwZW9mIHZhbCA9PT0gJ2Jvb2xlYW4nKSByZXR1cm4gdmFsOwogICAgICAg
IGNvbnN0IHMgPSBTdHJpbmcodmFsKS50cmltKCkudG9Mb3dlckNhc2UoKTsKICAgICAgICBpZiAo
WycwJywgJ2ZhbHNlJywgJ25vJywgJ29mZicsICduJywgJ+WBnOeUqCcsICflhbPpl60nLCAn5YWz
J10uaW5jbHVkZXMocykpIHJldHVybiBmYWxzZTsKICAgICAgICBpZiAoWycxJywgJ3RydWUnLCAn
eWVzJywgJ29uJywgJ3knLCAn5ZCv55SoJywgJ+W8gOWQrycsICflvIAnXS5pbmNsdWRlcyhzKSkg
cmV0dXJuIHRydWU7CiAgICAgICAgcmV0dXJuIGZhbGxiYWNrOwogICAgICB9CgogICAgICBmdW5j
dGlvbiBjc3ZFc2NhcGUodmFsKSB7CiAgICAgICAgY29uc3QgcyA9IFN0cmluZyh2YWwgPz8gJycp
OwogICAgICAgIHJldHVybiAvWyIsXHJcbl0vLnRlc3QocykgPyBgIiR7cy5yZXBsYWNlKC8iL2cs
ICciIicpfSJgIDogczsKICAgICAgfQoKICAgICAgZnVuY3Rpb24gcGFyc2VDc3ZMaW5lKGxpbmUp
IHsKICAgICAgICBjb25zdCBvdXQgPSBbXTsKICAgICAgICBsZXQgY3VyID0gJyc7CiAgICAgICAg
bGV0IGluUXVvdGVzID0gZmFsc2U7CiAgICAgICAgZm9yIChsZXQgaSA9IDA7IGkgPCBsaW5lLmxl
bmd0aDsgaSsrKSB7CiAgICAgICAgICBjb25zdCBjaCA9IGxpbmVbaV07CiAgICAgICAgICBpZiAo
aW5RdW90ZXMpIHsKICAgICAgICAgICAgaWYgKGNoID09PSAnIicgJiYgbGluZVtpICsgMV0gPT09
ICciJykgeyBjdXIgKz0gJyInOyBpKys7IH0KICAgICAgICAgICAgZWxzZSBpZiAoY2ggPT09ICci
JykgaW5RdW90ZXMgPSBmYWxzZTsKICAgICAgICAgICAgZWxzZSBjdXIgKz0gY2g7CiAgICAgICAg
ICB9IGVsc2UgaWYgKGNoID09PSAnIicpIHsKICAgICAgICAgICAgaW5RdW90ZXMgPSB0cnVlOwog
ICAgICAgICAgfSBlbHNlIGlmIChjaCA9PT0gJywnKSB7CiAgICAgICAgICAgIG91dC5wdXNoKGN1
ci50cmltKCkpOwogICAgICAgICAgICBjdXIgPSAnJzsKICAgICAgICAgIH0gZWxzZSB7CiAgICAg
ICAgICAgIGN1ciArPSBjaDsKICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgb3V0LnB1c2go
Y3VyLnRyaW0oKSk7CiAgICAgICAgcmV0dXJuIG91dDsKICAgICAgfQoKICAgICAgZnVuY3Rpb24g
Y29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygpIHsKICAgICAgICBjb25zdCBncm91cElkcyA9IGdl
dEdyb3VwSWRzKCk7CiAgICAgICAgY29uc3QgZGlzYWJsZWRTZXQgPSBuZXcgU2V0KHN0YXRlLmRy
RGF0YS5kaXNhYmxlZF9kb21haW5zIHx8IFtdKTsKICAgICAgICBjb25zdCBjdXN0b21FbnRyaWVz
ID0gc3RhdGUuZHJEYXRhLmN1c3RvbV9lbnRyaWVzIHx8IFtdOwogICAgICAgIGNvbnN0IGl0ZW1z
ID0gW107CiAgICAgICAgZm9yIChjb25zdCBnaWQgb2YgZ3JvdXBJZHMpIHsKICAgICAgICAgIGNv
bnN0IGluZm8gPSBnZXRQcmVzZXRJbmZvKGdpZCk7CiAgICAgICAgICBmb3IgKGNvbnN0IGQgb2Yg
aW5mby5kb21haW5zKSB7CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdy
b3VwOiBnaWQsCiAgICAgICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAg
ICAgICBkb21haW46IGQuZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBkLmxhYmVsIHx8IGQu
ZG9tYWluLAogICAgICAgICAgICAgIGVuYWJsZWQ6ICFkaXNhYmxlZFNldC5oYXMoZC5kb21haW4p
CiAgICAgICAgICAgIH0pOwogICAgICAgICAgfQogICAgICAgICAgZm9yIChjb25zdCBjIG9mIGN1
c3RvbUVudHJpZXMpIHsKICAgICAgICAgICAgaWYgKGMuZ3JvdXAgIT09IGdpZCkgY29udGludWU7
CiAgICAgICAgICAgIGl0ZW1zLnB1c2goewogICAgICAgICAgICAgIGdyb3VwOiBnaWQsCiAgICAg
ICAgICAgICAgZ3JvdXBUaXRsZTogaW5mby50aXRsZSwKICAgICAgICAgICAgICBkb21haW46IGMu
ZG9tYWluLAogICAgICAgICAgICAgIGxhYmVsOiBjLmxhYmVsIHx8IGMuZG9tYWluLAogICAgICAg
ICAgICAgIGVuYWJsZWQ6IGMuZW5hYmxlZCAhPT0gZmFsc2UKICAgICAgICAgICAgfSk7CiAgICAg
ICAgICB9CiAgICAgICAgfQogICAgICAgIHJldHVybiBpdGVtczsKICAgICAgfQoKICAgICAgJCgn
I2RyLWltcG9ydC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+IHsKICAgICAg
ICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRyQWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1
c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAgICAgICBjb25zdCBpbmZvID0gZ2V0UHJlc2V0
SW5mbyhmYWxsYmFja0dpZCk7CiAgICAgICAgJCgnI2ltcC10aXRsZScpLnRleHRDb250ZW50ID0g
J+WvvOWFpeebtOi/nuinhOWIme+8iOaUr+aMgei3qOWIhue7hO+8iSc7CiAgICAgICAgJCgnI2lt
cC1kZXNjJykudGV4dENvbnRlbnQgPSBg5pSv5oyB5LiA5qyh5a+85YWl5YWo6YOoIDQg5Liq5YiG
57uE77yM6Ieq5Yqo5o+Q5Y+W5qC55Z+f5ZCN5Y676YeN77yb55yB55Wl5YiG57uE5YiX5pe26buY
6K6k5b2S5YWl44CMJHtpbmZvLnRpdGxlfeOAjeOAgmA7CiAgICAgICAgJCgnI2ltcC1vdmVyd3Jp
dGUnKS5jaGVja2VkID0gZmFsc2U7CiAgICAgICAgaW1wb3J0RGlhbG9nLnNob3dNb2RhbCgpOwog
ICAgICB9KTsKCiAgICAgICQoJyNpbXAtY3N2LXRwbC1idG4nKS5hZGRFdmVudExpc3RlbmVyKCdj
bGljaycsICgpID0+IHsKICAgICAgICBjb25zdCBsaW5lcyA9IFsKICAgICAgICAgICdncm91cCxk
b21haW4sbGFiZWwsZW5hYmxlZCcsCiAgICAgICAgICAn5Lit5paH6K665paH5bqTLGh0dHBzOi8v
d3d3LmNua2kubmV0LOS4reWbveefpee9kSwxJywKICAgICAgICAgICfoi7HmloforrrmloflupMs
aHR0cHM6Ly9pZWVleHBsb3JlLmllZWUub3JnL2RvY3VtZW50LzEyMyxJRUVFIFhwbG9yZSwxJywK
ICAgICAgICAgICfmlZnogrLnvZEgZWR1LmNuLGVkdS5jbizkuK3lm73mlZnogrLnp5HnoJTnvZEs
MScsCiAgICAgICAgICAn6Ieq5a6a5LmJ55u06L+e572R56uZLGh0dHBzOi8vbGliLm5ldS5lZHUu
Y24s5Lic5YyX5aSn5a2m5Zu+5Lmm6aaGLDEnCiAgICAgICAgXTsKICAgICAgICBjb25zdCBjc3Yg
PSAnXHVGRUZGJyArIGxpbmVzLmpvaW4oJ1xyXG4nKSArICdcclxuJzsKICAgICAgICBjb25zdCB1
cmwgPSBVUkwuY3JlYXRlT2JqZWN0VVJMKG5ldyBCbG9iKFtjc3ZdLCB7IHR5cGU6ICd0ZXh0L2Nz
djtjaGFyc2V0PXV0Zi04JyB9KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVs
ZW1lbnQoJ2EnKTsKICAgICAgICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdk
aXJlY3QtcnVsZXMtdGVtcGxhdGUuY3N2JzsKICAgICAgICBhLmNsaWNrKCk7CiAgICAgICAgc2V0
VGltZW91dCgoKSA9PiBVUkwucmV2b2tlT2JqZWN0VVJMKHVybCksIDEwMDApOwogICAgICB9KTsK
CiAgICAgICQoJyNpbXAtcGljay1maWxlLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gewogICAgICAgIGltcG9ydERpYWxvZy5jbG9zZSgpOwogICAgICAgICQoJyNkci1maWxl
LWlucHV0JykuY2xpY2soKTsKICAgICAgfSk7CgogICAgICAkKCcjZHItZmlsZS1pbnB1dCcpLmFk
ZEV2ZW50TGlzdGVuZXIoJ2NoYW5nZScsIGUgPT4gewogICAgICAgIGNvbnN0IGlucHV0ID0gZS50
YXJnZXQ7CiAgICAgICAgY29uc3QgZmlsZSA9IGlucHV0LmZpbGVzICYmIGlucHV0LmZpbGVzWzBd
OwogICAgICAgIGlmICghZmlsZSkgcmV0dXJuOwogICAgICAgIGNvbnN0IG92ZXJ3cml0ZSA9IEJv
b2xlYW4oJCgnI2ltcC1vdmVyd3JpdGUnKSAmJiAkKCcjaW1wLW92ZXJ3cml0ZScpLmNoZWNrZWQp
OwogICAgICAgIGNvbnN0IHJlYWRlciA9IG5ldyBGaWxlUmVhZGVyKCk7CiAgICAgICAgcmVhZGVy
Lm9ubG9hZCA9IGFzeW5jICgpID0+IHsKICAgICAgICAgIGNvbnN0IHRleHQgPSBTdHJpbmcocmVh
ZGVyLnJlc3VsdCB8fCAnJyk7CiAgICAgICAgICBjb25zdCBmYWxsYmFja0dpZCA9IHN0YXRlLmRy
QWN0aXZlQ2F0ID09PSAndXNlcnMnID8gJ2N1c3RvbScgOiBzdGF0ZS5kckFjdGl2ZUNhdDsKICAg
ICAgICAgIGNvbnN0IGdyb3VwSWRzID0gZ2V0R3JvdXBJZHMoKTsKICAgICAgICAgIGNvbnN0IHZh
bGlkR3JvdXBTZXQgPSBuZXcgU2V0KGdyb3VwSWRzKTsKCiAgICAgICAgICBjb25zdCByYXdSZWNv
cmRzID0gW107CiAgICAgICAgICBsZXQgZmlsZUVuYWJsZWRHcm91cHMgPSBudWxsOwogICAgICAg
ICAgbGV0IGZpbGVEaXNhYmxlZERvbWFpbnMgPSBudWxsOwoKICAgICAgICAgIGNvbnN0IGZuYW1l
ID0gZmlsZS5uYW1lLnRvTG93ZXJDYXNlKCk7CiAgICAgICAgICBpZiAoZm5hbWUuZW5kc1dpdGgo
Jy5qc29uJykpIHsKICAgICAgICAgICAgdHJ5IHsKICAgICAgICAgICAgICBjb25zdCBvYmogPSBK
U09OLnBhcnNlKHRleHQpOwogICAgICAgICAgICAgIGlmIChvYmogJiYgIUFycmF5LmlzQXJyYXko
b2JqKSkgewogICAgICAgICAgICAgICAgaWYgKEFycmF5LmlzQXJyYXkob2JqLmVuYWJsZWRfZ3Jv
dXBzKSkgewogICAgICAgICAgICAgICAgICBmaWxlRW5hYmxlZEdyb3VwcyA9IG9iai5lbmFibGVk
X2dyb3Vwcy5tYXAocmVzb2x2ZUdyb3VwSWQpLmZpbHRlcihnID0+IHZhbGlkR3JvdXBTZXQuaGFz
KGcpKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGlmIChBcnJheS5pc0FycmF5
KG9iai5kaXNhYmxlZF9kb21haW5zKSkgewogICAgICAgICAgICAgICAgICBmaWxlRGlzYWJsZWRE
b21haW5zID0gb2JqLmRpc2FibGVkX2RvbWFpbnMubWFwKG5vcm1hbGl6ZVJvb3REb21haW4pLmZp
bHRlcihCb29sZWFuKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICB9CiAgICAgICAg
ICAgICAgY29uc3QgbGlzdCA9IEFycmF5LmlzQXJyYXkob2JqKQogICAgICAgICAgICAgICAgPyBv
YmoKICAgICAgICAgICAgICAgIDogKEFycmF5LmlzQXJyYXkob2JqLml0ZW1zKSA/IG9iai5pdGVt
cyA6IChvYmouY3VzdG9tX2VudHJpZXMgfHwgb2JqLnNpdGVzIHx8IG9iai5kb21haW5zIHx8IFtd
KSk7CiAgICAgICAgICAgICAgbGlzdC5mb3JFYWNoKGl0ZW0gPT4gewogICAgICAgICAgICAgICAg
aWYgKHR5cGVvZiBpdGVtID09PSAnc3RyaW5nJykgewogICAgICAgICAgICAgICAgICByYXdSZWNv
cmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogaXRlbSwgbGFiZWw6ICcnLCBl
bmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNlIGlmIChpdGVtICYmIHR5cGVv
ZiBpdGVtID09PSAnb2JqZWN0JykgewogICAgICAgICAgICAgICAgICBjb25zdCBnID0gcmVzb2x2
ZUdyb3VwSWQoaXRlbS5ncm91cCkgfHwgZmFsbGJhY2tHaWQ7CiAgICAgICAgICAgICAgICAgIHJh
d1JlY29yZHMucHVzaCh7CiAgICAgICAgICAgICAgICAgICAgZ3JvdXA6IGcsCiAgICAgICAgICAg
ICAgICAgICAgZG9tYWluOiBpdGVtLmRvbWFpbiwKICAgICAgICAgICAgICAgICAgICBsYWJlbDog
aXRlbS5sYWJlbCB8fCBpdGVtLm5hbWUgfHwgJycsCiAgICAgICAgICAgICAgICAgICAgZW5hYmxl
ZDogcGFyc2VFbmFibGVkRmxhZyhpdGVtLmVuYWJsZWQsIHRydWUpCiAgICAgICAgICAgICAgICAg
IH0pOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0pOwogICAgICAgICAgICB9IGNh
dGNoIChfKSB7CiAgICAgICAgICAgICAgdG9hc3QoJ0pTT04g5paH5Lu26Kej5p6Q5aSx6LSlJywg
dHJ1ZSk7CiAgICAgICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsKICAgICAgICAgICAgICByZXR1
cm47CiAgICAgICAgICAgIH0KICAgICAgICAgIH0gZWxzZSBpZiAoZm5hbWUuZW5kc1dpdGgoJy5j
c3YnKSkgewogICAgICAgICAgICB0ZXh0LnJlcGxhY2UoL15cdUZFRkYvLCAnJykuc3BsaXQoL1xy
P1xuLykuZm9yRWFjaChsaW5lID0+IHsKICAgICAgICAgICAgICBjb25zdCB0cmltbWVkID0gbGlu
ZS50cmltKCk7CiAgICAgICAgICAgICAgaWYgKCF0cmltbWVkKSByZXR1cm47CiAgICAgICAgICAg
ICAgY29uc3QgY29scyA9IHBhcnNlQ3N2TGluZSh0cmltbWVkKTsKICAgICAgICAgICAgICBpZiAo
IWNvbHMubGVuZ3RoIHx8ICFjb2xzWzBdKSByZXR1cm47CiAgICAgICAgICAgICAgaWYgKC9eKGdy
b3VwfOWIhue7hHznu4R8ZG9tYWlufOWfn+WQjXznvZHnq5kpJC9pLnRlc3QoY29sc1swXSkgJiYg
KCFjb2xzWzFdIHx8IC9eKGRvbWFpbnzln5/lkI18572R56uZfGxhYmVsfOWkh+azqCkkL2kudGVz
dChjb2xzWzFdKSkpIHsKICAgICAgICAgICAgICAgIHJldHVybjsKICAgICAgICAgICAgICB9CiAg
ICAgICAgICAgICAgaWYgKGNvbHMubGVuZ3RoID49IDQpIHsKICAgICAgICAgICAgICAgIGNvbnN0
IGcgPSByZXNvbHZlR3JvdXBJZChjb2xzWzBdKSB8fCBmYWxsYmFja0dpZDsKICAgICAgICAgICAg
ICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBnLCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBj
b2xzWzJdIHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbM10sIHRydWUpIH0p
OwogICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDMpIHsKICAgICAgICAg
ICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAgICAgICAgICAgICAg
ICBpZiAoZzApIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGcw
LCBkb21haW46IGNvbHNbMV0sIGxhYmVsOiBjb2xzWzJdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0p
OwogICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5w
dXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lkLCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFd
IHx8ICcnLCBlbmFibGVkOiBwYXJzZUVuYWJsZWRGbGFnKGNvbHNbMl0sIHRydWUpIH0pOwogICAg
ICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSBpZiAoY29scy5sZW5ndGggPT09IDIp
IHsKICAgICAgICAgICAgICAgIGNvbnN0IGcwID0gcmVzb2x2ZUdyb3VwSWQoY29sc1swXSk7CiAg
ICAgICAgICAgICAgICBpZiAoZzAgJiYgbm9ybWFsaXplUm9vdERvbWFpbihjb2xzWzFdKSkgewog
ICAgICAgICAgICAgICAgICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZzAsIGRvbWFpbjogY29s
c1sxXSwgbGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgICAgfSBlbHNl
IHsKICAgICAgICAgICAgICAgICAgcmF3UmVjb3Jkcy5wdXNoKHsgZ3JvdXA6IGZhbGxiYWNrR2lk
LCBkb21haW46IGNvbHNbMF0sIGxhYmVsOiBjb2xzWzFdIHx8ICcnLCBlbmFibGVkOiB0cnVlIH0p
OwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAg
ICByYXdSZWNvcmRzLnB1c2goeyBncm91cDogZmFsbGJhY2tHaWQsIGRvbWFpbjogY29sc1swXSwg
bGFiZWw6ICcnLCBlbmFibGVkOiB0cnVlIH0pOwogICAgICAgICAgICAgIH0KICAgICAgICAgICAg
fSk7CiAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICB0ZXh0LnNwbGl0KC9ccj9cbi8pLmZv
ckVhY2gobGluZSA9PiB7CiAgICAgICAgICAgICAgY29uc3QgdHJpbW1lZCA9IGxpbmUudHJpbSgp
OwogICAgICAgICAgICAgIGlmICghdHJpbW1lZCB8fCB0cmltbWVkLnN0YXJ0c1dpdGgoJyMnKSB8
fCAvXnBheWxvYWRccyo6L2kudGVzdCh0cmltbWVkKSkgcmV0dXJuOwogICAgICAgICAgICAgIGNv
bnN0IG0gPSAvRE9NQUlOKD86LVNVRkZJWCk/XHMqLFxzKihbXixccyNdKykvaS5leGVjKHRyaW1t
ZWQpOwogICAgICAgICAgICAgIHJhd1JlY29yZHMucHVzaCh7IGdyb3VwOiBmYWxsYmFja0dpZCwg
ZG9tYWluOiBtID8gbVsxXSA6IHRyaW1tZWQsIGxhYmVsOiAnJywgZW5hYmxlZDogdHJ1ZSB9KTsK
ICAgICAgICAgICAgfSk7CiAgICAgICAgICB9CgogICAgICAgICAgaW5wdXQudmFsdWUgPSAnJzsK
CiAgICAgICAgICBjb25zdCBwcmVzZXRNYXAgPSB7fTsKICAgICAgICAgIGZvciAoY29uc3QgZ2lk
IG9mIGdyb3VwSWRzKSB7CiAgICAgICAgICAgIHByZXNldE1hcFtnaWRdID0gbmV3IFNldChnZXRQ
cmVzZXRJbmZvKGdpZCkuZG9tYWlucy5tYXAoZCA9PiBkLmRvbWFpbi50b0xvd2VyQ2FzZSgpKSk7
CiAgICAgICAgICB9CgogICAgICAgICAgY29uc3QgbmV4dEVuYWJsZWRHcm91cHMgPSAob3Zlcndy
aXRlICYmIGZpbGVFbmFibGVkR3JvdXBzICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVFbmFi
bGVkR3JvdXBzCiAgICAgICAgICAgIDogWy4uLihzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMg
fHwgW10pXTsKICAgICAgICAgIGNvbnN0IG5leHREaXNhYmxlZFNldCA9IG5ldyBTZXQoKG92ZXJ3
cml0ZSAmJiBmaWxlRGlzYWJsZWREb21haW5zICE9PSBudWxsKQogICAgICAgICAgICA/IGZpbGVE
aXNhYmxlZERvbWFpbnMKICAgICAgICAgICAgOiAoc3RhdGUuZHJEYXRhLmRpc2FibGVkX2RvbWFp
bnMgfHwgW10pKTsKCiAgICAgICAgICBjb25zdCBjdXN0b21NYXAgPSBuZXcgTWFwKCk7CiAgICAg
ICAgICBpZiAoIW92ZXJ3cml0ZSkgewogICAgICAgICAgICBmb3IgKGNvbnN0IGMgb2YgKHN0YXRl
LmRyRGF0YS5jdXN0b21fZW50cmllcyB8fCBbXSkpIHsKICAgICAgICAgICAgICBjdXN0b21NYXAu
c2V0KGAke2MuZ3JvdXB9Ojoke2MuZG9tYWlufWAsIHsgLi4uYyB9KTsKICAgICAgICAgICAgfQog
ICAgICAgICAgfQoKICAgICAgICAgIGxldCBhZGRlZENvdW50ID0gMDsKICAgICAgICAgIGxldCB1
cGRhdGVkQ291bnQgPSAwOwogICAgICAgICAgbGV0IHNraXBwZWRDb3VudCA9IDA7CiAgICAgICAg
ICBjb25zdCB0b3VjaGVkR3JvdXBzID0gbmV3IFNldCgpOwoKICAgICAgICAgIGZvciAoY29uc3Qg
cmVjIG9mIHJhd1JlY29yZHMpIHsKICAgICAgICAgICAgY29uc3QgZG9tID0gbm9ybWFsaXplUm9v
dERvbWFpbihyZWMuZG9tYWluKTsKICAgICAgICAgICAgY29uc3QgZ2lkID0gdmFsaWRHcm91cFNl
dC5oYXMocmVjLmdyb3VwKSA/IHJlYy5ncm91cCA6IGZhbGxiYWNrR2lkOwogICAgICAgICAgICBp
ZiAoIWRvbSkgeyBza2lwcGVkQ291bnQrKzsgY29udGludWU7IH0KICAgICAgICAgICAgdG91Y2hl
ZEdyb3Vwcy5hZGQoZ2lkKTsKICAgICAgICAgICAgaWYgKHByZXNldE1hcFtnaWRdICYmIHByZXNl
dE1hcFtnaWRdLmhhcyhkb20pKSB7CiAgICAgICAgICAgICAgY29uc3Qgd2FzRGlzYWJsZWQgPSBu
ZXh0RGlzYWJsZWRTZXQuaGFzKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHJlYy5lbmFibGVkKSBu
ZXh0RGlzYWJsZWRTZXQuZGVsZXRlKGRvbSk7CiAgICAgICAgICAgICAgZWxzZSBuZXh0RGlzYWJs
ZWRTZXQuYWRkKGRvbSk7CiAgICAgICAgICAgICAgaWYgKHdhc0Rpc2FibGVkID09PSByZWMuZW5h
YmxlZCkgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgICAg
IH0KICAgICAgICAgICAgY29uc3Qga2V5ID0gYCR7Z2lkfTo6JHtkb219YDsKICAgICAgICAgICAg
Y29uc3QgbGFiZWwgPSBTdHJpbmcocmVjLmxhYmVsIHx8ICcnKS50cmltKCk7CiAgICAgICAgICAg
IGlmIChjdXN0b21NYXAuaGFzKGtleSkpIHsKICAgICAgICAgICAgICBjb25zdCBwcmV2ID0gY3Vz
dG9tTWFwLmdldChrZXkpOwogICAgICAgICAgICAgIGNvbnN0IG5leHRMYWJlbCA9IGxhYmVsIHx8
IHByZXYubGFiZWwgfHwgZG9tOwogICAgICAgICAgICAgIGNvbnN0IG5leHRFbmFibGVkID0gcmVj
LmVuYWJsZWQgIT09IGZhbHNlOwogICAgICAgICAgICAgIGlmIChwcmV2LmxhYmVsICE9PSBuZXh0
TGFiZWwgfHwgKHByZXYuZW5hYmxlZCAhPT0gZmFsc2UpICE9PSBuZXh0RW5hYmxlZCkgewogICAg
ICAgICAgICAgICAgY3VzdG9tTWFwLnNldChrZXksIHsgZ3JvdXA6IGdpZCwgZG9tYWluOiBkb20s
IGxhYmVsOiBuZXh0TGFiZWwsIGVuYWJsZWQ6IG5leHRFbmFibGVkIH0pOwogICAgICAgICAgICAg
ICAgdXBkYXRlZENvdW50Kys7CiAgICAgICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2Ugewog
ICAgICAgICAgICAgIGN1c3RvbU1hcC5zZXQoa2V5LCB7IGdyb3VwOiBnaWQsIGRvbWFpbjogZG9t
LCBsYWJlbDogbGFiZWwgfHwgZG9tLCBlbmFibGVkOiByZWMuZW5hYmxlZCAhPT0gZmFsc2UgfSk7
CiAgICAgICAgICAgICAgYWRkZWRDb3VudCsrOwogICAgICAgICAgICB9CiAgICAgICAgICB9Cgog
ICAgICAgICAgaWYgKCFvdmVyd3JpdGUgJiYgYWRkZWRDb3VudCA9PT0gMCAmJiB1cGRhdGVkQ291
bnQgPT09IDApIHsKICAgICAgICAgICAgdG9hc3QoYOacquWPkeeOsOWPr+aWsOWinuaIluabtOaW
sOeahOacieaViOinhOWImSR7c2tpcHBlZENvdW50ID8gYO+8iOi3s+i/hyAke3NraXBwZWRDb3Vu
dH0g5p2h5peg5pWI77yJYCA6ICcnfWAsIHRydWUpOwogICAgICAgICAgICByZXR1cm47CiAgICAg
ICAgICB9CgogICAgICAgICAgY29uc3Qgc3VtbWFyeSA9IG92ZXJ3cml0ZQogICAgICAgICAgICA/
IGDlt7LmlbTmnLrov5jljp/vvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHjgIHmm7TmlrAgJHt1
cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6ZX0g5Liq5YiG57uE
77yJYAogICAgICAgICAgICA6IGDlt7Llr7zlhaXvvJrmlrDlop4gJHthZGRlZENvdW50fSDmnaHj
gIHmm7TmlrAgJHt1cGRhdGVkQ291bnR9IOadoe+8iOa2ieWPiiAke3RvdWNoZWRHcm91cHMuc2l6
ZX0g5Liq5YiG57uE77yJYDsKICAgICAgICAgIGF3YWl0IHNhdmVEaXJlY3RSdWxlcyh7CiAgICAg
ICAgICAgIGVuYWJsZWRfZ3JvdXBzOiBuZXh0RW5hYmxlZEdyb3VwcywKICAgICAgICAgICAgZGlz
YWJsZWRfZG9tYWluczogQXJyYXkuZnJvbShuZXh0RGlzYWJsZWRTZXQpLAogICAgICAgICAgICBj
dXN0b21fZW50cmllczogQXJyYXkuZnJvbShjdXN0b21NYXAudmFsdWVzKCkpCiAgICAgICAgICB9
LCBza2lwcGVkQ291bnQgPyBgJHtzdW1tYXJ5fe+8jOi3s+i/hyAke3NraXBwZWRDb3VudH0g5p2h
5peg5pWIYCA6IHN1bW1hcnkpOwogICAgICAgIH07CiAgICAgICAgcmVhZGVyLnJlYWRBc1RleHQo
ZmlsZSk7CiAgICAgIH0pOwoKICAgICAgJCgnI2RyLWV4cG9ydC1jc3YtYnRuJykuYWRkRXZlbnRM
aXN0ZW5lcignY2xpY2snLCAoKSA9PiB7CiAgICAgICAgY29uc3QgaXRlbXMgPSBjb2xsZWN0QWxs
RGlyZWN0UnVsZUl0ZW1zKCk7CiAgICAgICAgY29uc3Qgcm93cyA9IFsnZ3JvdXAsZG9tYWluLGxh
YmVsLGVuYWJsZWQnXTsKICAgICAgICBmb3IgKGNvbnN0IGl0IG9mIGl0ZW1zKSB7CiAgICAgICAg
ICByb3dzLnB1c2goWwogICAgICAgICAgICBjc3ZFc2NhcGUoaXQuZ3JvdXBUaXRsZSksCiAgICAg
ICAgICAgIGNzdkVzY2FwZShpdC5kb21haW4pLAogICAgICAgICAgICBjc3ZFc2NhcGUoaXQubGFi
ZWwpLAogICAgICAgICAgICBpdC5lbmFibGVkID8gJzEnIDogJzAnCiAgICAgICAgICBdLmpvaW4o
JywnKSk7CiAgICAgICAgfQogICAgICAgIGNvbnN0IGNzdiA9ICdcdUZFRkYnICsgcm93cy5qb2lu
KCdcclxuJykgKyAnXHJcbic7CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVS
TChuZXcgQmxvYihbY3N2XSwgeyB0eXBlOiAndGV4dC9jc3Y7Y2hhcnNldD11dGYtOCcgfSkpOwog
ICAgICAgIGNvbnN0IGEgPSBkb2N1bWVudC5jcmVhdGVFbGVtZW50KCdhJyk7CiAgICAgICAgYS5o
cmVmID0gdXJsOwogICAgICAgIGEuZG93bmxvYWQgPSAnZGlyZWN0LXJ1bGVzLWFsbC5jc3YnOwog
ICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5yZXZva2VPYmpl
Y3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmDqCA0IOS4quWI
hue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yIQ1NW77yJYCk7CiAgICAgIH0pOwoK
ICAgICAgJCgnI2RyLWV4cG9ydC1qc29uLWJ0bicpLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNrJywg
KCkgPT4gewogICAgICAgIGNvbnN0IGl0ZW1zID0gY29sbGVjdEFsbERpcmVjdFJ1bGVJdGVtcygp
OwogICAgICAgIGNvbnN0IHBheWxvYWQgPSB7CiAgICAgICAgICB2ZXJzaW9uOiAyLAogICAgICAg
ICAgZXhwb3J0ZWRfYXQ6IG5ldyBEYXRlKCkudG9JU09TdHJpbmcoKSwKICAgICAgICAgIGVuYWJs
ZWRfZ3JvdXBzOiBzdGF0ZS5kckRhdGEuZW5hYmxlZF9ncm91cHMgfHwgW10sCiAgICAgICAgICBk
aXNhYmxlZF9kb21haW5zOiBzdGF0ZS5kckRhdGEuZGlzYWJsZWRfZG9tYWlucyB8fCBbXSwKICAg
ICAgICAgIGN1c3RvbV9lbnRyaWVzOiBzdGF0ZS5kckRhdGEuY3VzdG9tX2VudHJpZXMgfHwgW10s
CiAgICAgICAgICBpdGVtczogaXRlbXMubWFwKCh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFi
bGVkIH0pID0+ICh7IGdyb3VwLCBkb21haW4sIGxhYmVsLCBlbmFibGVkIH0pKQogICAgICAgIH07
CiAgICAgICAgY29uc3QgdXJsID0gVVJMLmNyZWF0ZU9iamVjdFVSTChuZXcgQmxvYihbSlNPTi5z
dHJpbmdpZnkocGF5bG9hZCwgbnVsbCwgMildLCB7IHR5cGU6ICdhcHBsaWNhdGlvbi9qc29uJyB9
KSk7CiAgICAgICAgY29uc3QgYSA9IGRvY3VtZW50LmNyZWF0ZUVsZW1lbnQoJ2EnKTsKICAgICAg
ICBhLmhyZWYgPSB1cmw7CiAgICAgICAgYS5kb3dubG9hZCA9ICdkaXJlY3QtcnVsZXMtYmFja3Vw
Lmpzb24nOwogICAgICAgIGEuY2xpY2soKTsKICAgICAgICBzZXRUaW1lb3V0KCgpID0+IFVSTC5y
ZXZva2VPYmplY3RVUkwodXJsKSwgMTAwMCk7CiAgICAgICAgdG9hc3QoYOW3suWvvOWHuuWFqOmD
qCA0IOS4quWIhue7hOWFsSAke2l0ZW1zLmxlbmd0aH0g5p2h6KeE5YiZ77yISlNPTu+8iWApOwog
ICAgICB9KTsKCiAgICAgIC8qIEluaXRpYWwgTG9hZCAmIEluZGVwZW5kZW50IFBvbGxpbmcgKDFz
IHVzZXJzLCA1cyBzeXN0ZW0gaGVhbHRoLCA2MHMgaGlzdG9yeSkgKi8KICAgICAgbG9hZCh0cnVl
KTsKICAgICAgbG9hZFN5c3RlbSgpOwogICAgICBsb2FkSGlzdG9yeSgpOwogICAgICBsb2FkRGly
ZWN0UnVsZXMoKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4gewogICAgICAgIGNvbnN0IG1vZGFs
T3BlbiA9IHN0YXRlLmRyYXdlclVzZXIgIT09IG51bGwgfHwgY3JlYXRlRGlhbG9nLm9wZW4gfHwg
cmVzZXREaWFsb2cub3BlbiB8fCByZXNldFJlc3VsdERpYWxvZy5vcGVuIHx8IGRlbGV0ZURpYWxv
Zy5vcGVuIHx8IGltcG9ydERpYWxvZy5vcGVuOwogICAgICAgIGlmICghc3RhdGUuYnVzeSAmJiAh
bW9kYWxPcGVuKSBsb2FkKGZhbHNlKTsKICAgICAgfSwgMTAwMCk7CiAgICAgIHNldEludGVydmFs
KCgpID0+IHsgbG9hZFN5c3RlbSgpOyB9LCA1MDAwKTsKICAgICAgc2V0SW50ZXJ2YWwoKCkgPT4g
eyBsb2FkSGlzdG9yeSgpOyB9LCA2MDAwMCk7CiAgICB9KSgpOwogIDwvc2NyaXB0Pgo8L2JvZHk+
CjwvaHRtbD4K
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
