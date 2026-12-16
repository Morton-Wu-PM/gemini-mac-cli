#!/bin/zsh -f
set -eu
umask 077
root="${0:A:h:h}"
cd "$root"
unset NODE_OPTIONS NODE_PATH
args=(--terminal)
if [[ "${1:-}" == --original ]]; then
  if /usr/bin/pgrep -x Antigravity >/dev/null; then
    echo "请先按 ⌘Q 完全退出 Antigravity，再启动原窗口。"
    exit 1
  fi
  args+=(--original)
  echo "原窗口 · 全部模型走 Gemini Mac。完全退出后直接打开 Antigravity 即恢复默认渠道。"
else
  echo "独立窗口 · Gemini Mac"
fi
echo "运行期间请保留此终端窗口，退出 Antigravity 后网关会停止。"
if ! "$root/Helpers/gemini-mac-cli" --doctor >/dev/null; then
  echo "请检查终端的辅助功能授权，并打开已登录的简体中文 Gemini 主窗口。"
  exit 1
fi
exec "$root/Helpers/node" "$root/Resources/gateway.mjs" "${args[@]}"
