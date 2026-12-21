#!/usr/bin/env bash
# Deprecated entry point kept solely to guide v1 users to the modular architecture.
set -euo pipefail

REPO_URL="https://github.com/xing-chen29/NEU-campus-ipv6-free-panel"
GUIDE_URL="${REPO_URL}/blob/main/docs/MIGRATION_FROM_V1.md"

cat <<EOF

====================================================================
  [通知] 旧版单文件 sing-box.sh 已停用，项目已升级至模块化架构！
====================================================================

本次升级保留旧版 users.db 全部用户、端口、流量与规则数据。
未对你的服务器执行任何修改或删除操作。

1. 旧版升级 / 保留数据库平滑迁移指南（必读，含备份与回滚步骤）：
   ${GUIDE_URL}

2. 全新 VPS 一键安装命令（新版模块化 install.sh）：
   tmp_dir="\$(mktemp -d)" \\
     && curl -fsSL ${REPO_URL}/archive/refs/heads/main.tar.gz \\
     | tar -xz -C "\${tmp_dir}" --strip-components=1 \\
     && bash "\${tmp_dir}/install.sh" \\
     && rm -rf "\${tmp_dir}"

3. 如需继续使用旧版历史基线（v1.1.0 / 8bd4c8f，不推荐长期使用）：
   ${REPO_URL}/tree/v1.1.0

主要更新内容：
  - 模块化架构：sb-user.py + panel/ + web/ + install/（零第三方依赖）
  - 常驻采集线程：移除 sb-user-collect.timer，降低 CPU 唤醒开销
  - 交互式终端菜单：安装后直接输入 sb 或 sb-user menu
  - 双订阅链接多选启用：/campus、/normal（旧 /clash-campus-free 桥接免流）
  - 管理命令新增：sb-user mode <用户名> <campus|normal|both>、sb-user health、sb-user backup
  - 控制台升级：桌面居中双栏弹窗 + 手机端窄屏完整适配

EOF

exit 1
