# 项目工作区自动引导

- 本项目使用局部记忆库：`project_memory/`。
- 每次新会话启动或排查Bug时，优先读取`project_memory/INDEX.md`和`project_memory/handoff_log.md`恢复上下文；涉及架构/产品改动前先看`project_memory/decisions.md`，排查报错或部署问题先看`project_memory/pitfalls.md`。
- 禁止修改同级备份目录`../NEU-campus-free-main/`。
- 项目采用模块化目录结构（无Base64单脚本嵌包）：
  - 后端：`sb-user.py`兼容入口 + `panel/`（12个Python3.8兼容模块，仅用标准库）
  - 前端：`web/index.html` + `web/css/*.css` + `web/js/*.js`（原生ES Modules，零构建、零CDN）
  - 部署：`install.sh` + `install/01_env.sh`、`install/02_core.sh`、`install/03_panel.sh`（纯新装Ubuntu 20.04+/Debian 11+）
  - CI与测试：`.github/workflows/release.yml`、`test_sb_user.py`、`tests/`
- 每次改动代码后，必须运行以下标准校验并确认全部通过：
  - 单元测试：`python -m unittest discover -s . -p "test_*.py" -v`
  - Python3.8AST兼容性：`python -c "import ast, pathlib; [ast.parse(p.read_text('utf-8'), filename=str(p), feature_version=(3,8)) for p in [pathlib.Path('sb-user.py'), *sorted(pathlib.Path('panel').glob('*.py'))]]"`
  - 前端ESM语法检查（Node 22+）：`for f in web/js/*.js; do node --check "$f"; done`
  - 安装脚本检查（Linux/Git Bash/CI）：`bash -n install.sh install/01_env.sh install/02_core.sh install/03_panel.sh`与`shellcheck -x install.sh install/01_env.sh install/02_core.sh install/03_panel.sh`
- 完成阶段修复或切换会话前，同步更新`project_memory/handoff_log.md`与`CHANGELOG.md`。
