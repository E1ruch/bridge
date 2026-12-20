#!/bin/zsh
set -eu
umask 077
cd "${0:A:h}"
export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"
export GODOT_PATH="$HOME/Downloads/Godot.app/Contents/MacOS/Godot"
codex="/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
dest="$HOME/Library/Application Support/bridge-godot-mcp/0.1.1"
server="$dest/node_modules/@coding-solo/godot-mcp/build/index.js"
config=".codex/config.toml"

fail() { print -u2 -- "$1"; exit 1; }
[[ -f project.godot && -x "$GODOT_PATH" && -x "$codex" ]] || fail "Проверьте пути к проекту, Godot и ChatGPT."
[[ ! -L .codex && ! -L "$config" ]] || fail "Символическая ссылка в пути конфигурации. Установка остановлена."
if [[ -e "$config" ]] || "$codex" mcp get godot >/dev/null 2>&1; then
    fail "Уже есть конфигурация проекта или сервер godot. Существующие настройки сохранены."
fi
node_bin="$(command -v node)"
print "Установка Godot MCP 0.1.1 для проекта $PWD"
mkdir -p "$dest"
npm install --prefix "$dest" --ignore-scripts --no-fund --no-audit --save-exact \
    --fetch-retries=1 --registry=https://registry.npmjs.org/ @coding-solo/godot-mcp@0.1.1
[[ -f "$server" ]] || fail "В пакете не найден сервер Godot MCP."

# Check the actual MCP handshake and the local engine before saving any settings.
"$node_bin" --input-type=module - "$server" "$config" <<'NODE'
import { spawn, execFileSync } from 'node:child_process';
import { createInterface } from 'node:readline';
import { mkdirSync, writeFileSync } from 'node:fs';
const [, , server, config] = process.argv;
const version = execFileSync(process.env.GODOT_PATH, ['--version'], {encoding:'utf8'}).trim().split('.').slice(0,3).join('.');
const child = spawn(process.execPath, [server], {stdio:['pipe','pipe','inherit']});
const lines = createInterface({input:child.stdout});
const timer = setTimeout(() => child.kill('SIGKILL'), 20000);
const send = (method, params, id) => child.stdin.write(JSON.stringify({jsonrpc:'2.0', method, params, id}) + '\n');
let ok = false;
try {
  send('initialize', {protocolVersion:'2024-11-05', capabilities:{}, clientInfo:{name:'bridge-check',version:'1'}}, 1);
  for await (const line of lines) {
    const {id, result, error} = JSON.parse(line);
    if (error) throw Error(error.message);
    if (id === 1 && result?.capabilities?.tools) {
      send('notifications/initialized', {});
      send('tools/call', {name:'get_godot_version', arguments:{}}, 2);
    }
    if (id === 2) {
      ok = !result.isError && result.content.some(item => item.text?.includes(version));
      break;
    }
  }
} finally {
  clearTimeout(timer);
  child.kill();
}
if (!ok) throw Error('Нет подтверждения версии Godot от MCP. Настройки не изменены.');
console.log('Godot ' + version + ' отвечает через MCP.');
mkdirSync('.codex', {recursive:true});
writeFileSync(config, [
  '[mcp_servers.godot]',
  'command = ' + JSON.stringify(process.execPath),
  'args = ' + JSON.stringify([server]),
  '[mcp_servers.godot.env]',
  'GODOT_PATH = ' + JSON.stringify(process.env.GODOT_PATH), ''
].join('\n'), {flag:'wx', mode:0o600});
NODE
"$codex" mcp get godot
print "Готово. Перезапустите ChatGPT и откройте новый чат в проекте bridge. Для проверки введите /mcp."
