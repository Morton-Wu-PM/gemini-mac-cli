#!/bin/zsh
set -eu
umask 077
cd "${0:A:h}"
export PATH="$HOME/.local/bin:$PATH"
base="$HOME/.local/share/gemini-mac-cli"
mkdir -p "$base"
if ! lsof -nP -iTCP:14339 -sTCP:LISTEN >/dev/null; then
  node gateway.mjs >>"$base/gateway.log" 2>&1 &
  gateway=$!
  trap 'kill "$gateway" 2>/dev/null || true' EXIT
  sleep 1
  kill -0 "$gateway"
fi
node --input-type=module <<'JS'
import fs from 'node:fs'
const {gateway}=JSON.parse(fs.readFileSync(process.env.HOME+'/.local/share/gemini-mac-cli/.gemini/config/config.json'))
if(gateway.url!=='http://127.0.0.1:14339')process.exit(1)
const r=await fetch(gateway.url+'/v1beta/models',{headers:{'x-goog-api-key':gateway.apiKey}})
const ids=(await r.json()).models.map(m=>m.name)
import {list} from './models.mjs'
if(!list.every(({modelId})=>ids.includes('models/'+modelId)))process.exit(1)
JS
echo "此窗口为 Gemini Mac 网关，请在使用期间保持打开。"
HOME="$base" /Applications/Antigravity.app/Contents/MacOS/Antigravity --user-data-dir="$base/data" >>"$base/app.log" 2>&1
