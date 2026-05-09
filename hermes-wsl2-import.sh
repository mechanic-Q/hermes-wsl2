#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# Hermes Linux Mint → WSL2 迁移：WSL2 侧导入脚本
# 用法：
#   1. 把 hermes-migration.tar.gz 放到 WSL2 的 ~/ 目录
#   2. bash hermes-wsl2-import.sh
#
# 会自动安装：python3, uv, Hermes, Chromium, Playwright, mem0-server
# ============================================================

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

BACKUP_FILE="$HOME/hermes-migration.tar.gz"
HERMES_HOME="$HOME/.hermes"

echo "══════════════════════════════════════════════"
echo "  Hermes WSL2 导入工具"
echo "══════════════════════════════════════════════"
echo

# ── 检查备份文件 ──────────────────────────────────
if [ ! -f "$BACKUP_FILE" ]; then
  log_error "未找到 $BACKUP_FILE"
  echo "  请先把 Mint 侧生成的 hermes-migration.tar.gz 放到 ~/ 目录"
  exit 1
fi
log_info "找到备份文件: $BACKUP_FILE ($(du -h "$BACKUP_FILE" | cut -f1))"

# ── Step 1: 系统依赖 ──────────────────────────────
echo
log_info "Step 1/7 — 安装系统依赖..."
sudo apt update -qq
sudo apt install -y -qq \
  python3 python3-pip python3-venv \
  chromium-browser \
  curl git jq ca-certificates 2>&1 | tail -1
log_info "  ✅ 系统依赖就绪"

# ── Step 2: uv ────────────────────────────────────
echo
log_info "Step 2/7 — 安装 uv（Python 包管理器）..."
if ! command -v uv &>/dev/null; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
  # 重新加载 PATH
  export PATH="$HOME/.local/bin:$PATH"
fi
log_info "  ✅ uv $(uv --version 2>/dev/null || echo '已安装')"

# ── Step 3: Hermes Agent ──────────────────────────
echo
log_info "Step 3/7 — 安装 Hermes Agent..."
if command -v hermes &>/dev/null; then
  log_info "  Hermes 已安装 ($(hermes --version 2>/dev/null))"
else
  curl -fsSL https://raw.githubusercontent.com/NousResearch/hermes-agent/main/scripts/install.sh | bash
  # 添加到 PATH（install.sh 通常做了，但确保后续命令能找到）
  export PATH="$HOME/.hermes/hermes-agent/venv/bin:$PATH"
  log_info "  ✅ Hermes 安装完成"
fi

# ── Step 4: 解压配置覆盖 ──────────────────────────
echo
log_info "Step 4/7 — 解压配置覆盖..."
if [ ! -d "$HERMES_HOME" ]; then
  log_info "  创建 $HERMES_HOME"
  mkdir -p "$HERMES_HOME"
fi

SKILLS_BEFORE=$(find "$HERMES_HOME/skills" -name "SKILL.md" 2>/dev/null | wc -l)
tar xzf "$BACKUP_FILE" -C "$HERMES_HOME/"
SKILLS_AFTER=$(find "$HERMES_HOME/skills" -name "SKILL.md" 2>/dev/null | wc -l)

# .env 权限加固
chmod 600 "$HERMES_HOME/.env" 2>/dev/null || true
chmod 600 "$HERMES_HOME/auth.json" 2>/dev/null || true

log_info "  ✅ Skills: $SKILLS_BEFORE → $SKILLS_AFTER"
log_info "  ✅ config.yaml 已覆盖"
log_info "  ✅ .env 已覆盖（权限 600）"
log_info "  ✅ AGENT.md / SOUL.md 已覆盖"
log_info "  ✅ plugins / rules / scripts 已覆盖"

# ── Step 5: Chromium + Playwright ─────────────────
echo
log_info "Step 5/7 — 配置 Chromium + Playwright..."
# Chromium 已通过 apt 安装，确认路径
if command -v chromium-browser &>/dev/null; then
  log_info "  ✅ Chromium: $(which chromium-browser)"
else
  log_warn "  ⚠️  Chromium 未安装（跳过，后续可手动安装）"
fi

# 尝试安装 Playwright（用 hermes 的 venv 如果存在）
HERMES_VENV="$HERMES_HOME/hermes-agent/venv"
if [ -f "$HERMES_VENV/bin/python" ]; then
  "$HERMES_VENV/bin/pip" install playwright -q 2>/dev/null && \
  "$HERMES_VENV/bin/python" -m playwright install chromium 2>/dev/null && \
  log_info "  ✅ Playwright (hermes venv)" || \
  log_warn "  ⚠️  Playwright 安装失败（可后续手动）"
else
  log_warn "  ⚠️  hermes venv 未找到，Playwright 后续手动安装"
fi

# ── Step 6: mem0-server ───────────────────────────
echo
log_info "Step 6/7 — 安装 mem0-server..."
if [ -d "$HOME/.mem0-server" ]; then
  log_info "  mem0-server 已存在，更新..."
  cd "$HOME/.mem0-server" && git pull --ff-only 2>/dev/null || true
else
  git clone https://github.com/mechanic-Q/mem0-server.git "$HOME/.mem0-server"
  log_info "  ✅ 仓库克隆完成"
fi

if [ -f "$HOME/.mem0-server/install.sh" ]; then
  bash "$HOME/.mem0-server/install.sh" 2>&1 | tail -1 || log_warn "  ⚠️  install.sh 执行异常（手动检查）"
else
  log_warn "  ⚠️  未找到 install.sh，需手动安装 mem0-server"
fi

# ── Step 7: WSL2 systemd 配置 ─────────────────────
echo
log_info "Step 7/7 — WSL2 systemd 配置..."
WSL_CONF="/etc/wsl.conf"
if grep -q "systemd=true" "$WSL_CONF" 2>/dev/null; then
  log_info "  ✅ systemd 已启用"
else
  echo -e "[boot]\nsystemd=true" | sudo tee -a "$WSL_CONF" >/dev/null
  log_warn "  ⚠️  systemd 已启用，但需要重启 WSL2 才能生效"
  log_warn "  在 Windows 终端执行：wsl --shutdown 然后重新 wsl"
fi

# ── Heres 健康检查 ────────────────────────────────
echo
echo "══════════════════════════════════════════════"
log_info "运行健康检查..."
echo "══════════════════════════════════════════════"

hermes doctor 2>/dev/null | head -15 || echo "  ⚠️  hermes doctor 不可用（可能 PATH 问题）"

echo
echo "══════════════════════════════════════════════"
echo "  ✅ 迁移完成！"
echo "══════════════════════════════════════════════"
echo
echo "📋 迁移清单："
echo "  ✔ 系统依赖     (python3, chromium, uv)"
echo "  ✔ Hermes       $(hermes --version 2>/dev/null || echo '（需重新登录shell）')"
echo "  ✔ Skills       共 $SKILLS_AFTER 个"
echo "  ✔ 配置文件     config.yaml / .env / AGENT.md / SOUL.md"
echo "  ✔ 插件/规则    已就位"
echo "  ✔ Chromium     $(which chromium-browser 2>/dev/null || echo '未安装')"
echo "  ✔ mem0-server   $(cd ~/.mem0-server 2>/dev/null && git log --oneline -1 2>/dev/null || echo '需手动安装')"
echo "  ✔ systemd       $(grep -q systemd=true /etc/wsl.conf 2>/dev/null && echo '已配置' || echo '需重启')"
echo
echo "🚀 启动 Hermes："
echo "    hermes"
echo
if grep -q "systemd=true" "$WSL_CONF" 2>/dev/null; then
  echo "💡 Gateway 需重启 WSL2 后再启用："
  echo "    hermes gateway install"
  echo "    systemctl --user enable --now hermes-gateway"
fi
