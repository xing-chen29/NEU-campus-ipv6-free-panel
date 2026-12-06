# 项目工作区自动引导

- 本项目使用局部记忆库：`project_memory/`。
- 每次新会话启动或排查 Bug 时，优先读取 `project_memory/INDEX.md` 和 `project_memory/handoff_log.md` 恢复上下文；涉及架构/产品改动前看 `project_memory/decisions.md`，排查报错/部署问题先看 `project_memory/pitfalls.md`。
- 禁止修改同级备份目录 `../NEU-campus-free-main/`。
- 每次改动 `sb-user.py` 或 `admin-page.html` 后，必须同步更新 `sing-box.sh` 中的对应 Base64 块，并运行 `python -m unittest discover -s . -p "test_*.py" -v` 验证全部通过。
- 完成阶段修复或切换会话前，同步更新 `project_memory/handoff_log.md` 与 `CHANGELOG.md`。
