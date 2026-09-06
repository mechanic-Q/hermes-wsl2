# hermes-wsl2

Hermes Agent 从 Linux Mint 迁移到 WSL2 的**导入脚本**：把 Mint 侧打包的 `hermes-migration.tar.gz` 放到 WSL2 的 `~/` 目录，一条命令完成整个环境的恢复。

## 用法

```bash
# 1. 把 Mint 侧生成的 hermes-migration.tar.gz 放到 ~/
# 2. 运行导入脚本
bash hermes-wsl2-import.sh
```

## 脚本会做什么（7 步）

1. 安装系统依赖（python3、chromium-browser、curl、git、jq 等）
2. 安装 uv（Python 包管理器）
3. 安装 Hermes Agent
4. 安装 Chromium
5. 安装 Playwright
6. 安装 mem0-server
7. 恢复迁移包中的 Hermes 配置与数据

脚本带彩色日志（INFO/WARN/ERROR），任何一步失败即停止（`set -euo pipefail`）。

## 许可

仅供个人环境迁移使用。
