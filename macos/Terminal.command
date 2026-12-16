#!/bin/zsh -f
set -eu
umask 077
root="${0:A:h:h}"
cd "$root"
unset NODE_OPTIONS NODE_PATH
echo "Gemini Mac CLI · 终端模式。运行期间请保留此窗口，退出独立 Antigravity 后网关会停止。"
if ! "$root/Helpers/gemini-mac-cli" --doctor >/dev/null; then
  echo "请检查终端的辅助功能授权，并打开已登录的简体中文 Gemini 主窗口。"
  exit 1
fi
exec "$root/Helpers/node" "$root/Resources/gateway.mjs" --terminal
