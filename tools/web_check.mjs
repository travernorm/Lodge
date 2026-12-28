// Exports the browser build, plays a minute of it in a real browser with no
// window, and says whether it works: the game starts, walking, casting, the
// weather key and practice mode do something, nothing is logged as an error,
// and how much of each frame the game uses.
//   node tools/web_check.mjs [out_prefix]
// Needs Node 22 or newer, Chrome, the Godot 4.3 web export templates, and
// $GODOT (or `godot` on the PATH). Saves <out_prefix>-start.png, -walk.png,
// -cast.png and -practice.png (default: a temp folder). Exits 1 if anything is
// wrong. Set CHROME to use another Chromium browser.
//
// It can't press a pad's buttons, and a browser with no window doesn't keep
// real time, so it reports the game's own work per frame, not frames per second.
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';

const repo = path.resolve(import.meta.dirname, '..');
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'lodge-web-'));
const prefix = process.argv[2] ?? path.join(temp, 'web');
const site = path.join(temp, 'site');
const godot = process.env.GODOT || 'godot';
const chrome = process.env.CHROME || (process.platform === 'darwin'
  ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : 'google-chrome');
const BUDGET_MS = 1000 / 60;
const sleep = ms => new Promise(r => setTimeout(r, ms));
const problems = [];

// --- Build and serve ---------------------------------------------------------

fs.mkdirSync(site);
const built = spawnSync(godot, ['--headless', '--path', repo, '--export-release', 'Web', path.join(site, 'index.html')], { encoding: 'utf8' });
if (!fs.existsSync(path.join(site, 'index.wasm'))) {
  console.error('The web export failed:\n' + (built.error ?? (built.stdout + built.stderr).split('\n').filter(l => /ERROR/.test(l)).join('\n')));
  process.exit(1);
}
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((req, res) => {
  const name = path.basename(new URL(req.url, 'http://x').pathname) || 'index.html';
  fs.readFile(path.join(site, name), (err, data) => {
    res.writeHead(err ? 404 : 200, { 'content-type': TYPES[path.extname(name)] ?? 'application/octet-stream' });
    res.end(err ? '' : data);
  });
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const url = `http://127.0.0.1:${server.address().port}/`;

// --- The browser, driven over its debugging port -------------------------------

const profile = path.join(temp, 'profile');
const browser = spawn(chrome, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
  '--no-first-run', '--enable-gpu', '--ignore-gpu-blocklist', '--disable-gpu-vsync', '--disable-frame-rate-limit',
  '--window-size=1280,800', 'about:blank'], { stdio: 'ignore' });
let finished = false;
async function finish(code) {
  if (finished) return;
  finished = true;
  browser.kill();
  server.close();
  await sleep(300);
  fs.rmSync(site, { recursive: true, force: true });
  fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5 });
  if (fs.readdirSync(temp).length === 0) fs.rmdirSync(temp);
  process.exit(code);
}
browser.on('error', e => { console.error(`Can't start the browser (${e.message}). Set CHROME.`); finish(1); });

let page;
for (let i = 0; i < 80 && !page; i++) {
  await sleep(250);
  try {
    const port = fs.readFileSync(path.join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0];
    page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page');
  } catch { /* not up yet */ }
}
if (!page) { console.error('The browser never opened its debugging port.'); await finish(1); }
const socket = new WebSocket(page.webSocketDebuggerUrl);
await new Promise(r => { socket.onopen = r; });
let lastId = 0;
const waiting = new Map();
socket.onmessage = m => {
  const d = JSON.parse(m.data);
  if (d.id) { waiting.get(d.id)?.(d.result ?? {}); waiting.delete(d.id); }
  else if (d.method === 'Runtime.consoleAPICalled' && ['error', 'warning', 'assert'].includes(d.params.type))
    problems.push(`${d.params.type}: ${d.params.args.map(a => a.value ?? a.description).join(' ').slice(0, 300)}`);
  else if (d.method === 'Runtime.exceptionThrown')
    problems.push('exception: ' + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text).slice(0, 300));
};
const send = (method, params = {}) => new Promise(r => { const id = ++lastId; waiting.set(id, r); socket.send(JSON.stringify({ id, method, params })); });
const evaluate = async expression => (await send('Runtime.evaluate', { expression, returnByValue: true })).result?.value;

const KEYS = { q: ['KeyQ', 81], e: ['KeyE', 69], s: ['KeyS', 83], t: ['KeyT', 84], F2: ['F2', 113] };
const key = (type, k) => send('Input.dispatchKeyEvent', { type, key: k, code: KEYS[k][0], windowsVirtualKeyCode: KEYS[k][1], nativeVirtualKeyCode: KEYS[k][1] });
const hold = async (k, ms) => { await key('keyDown', k); await sleep(ms); await key('keyUp', k); };

let lastShot = '';
/// Saves what's on screen, and complains when it's the same as the shot before.
async function shoot(name) {
  const { data } = await send('Page.captureScreenshot', { format: 'png' });
  fs.writeFileSync(`${prefix}-${name}.png`, Buffer.from(data, 'base64'));
  if (data === lastShot) problems.push(`nothing moved on screen by "${name}"`);
  lastShot = data;
}
/// The game's own work per frame since the last call (ms).
async function work(label) {
  const t = JSON.parse(await evaluate('JSON.stringify(window.__work.splice(0))')).sort((a, b) => a - b);
  if (t.length < 30) { problems.push(`${label}: only ${t.length} frames drawn`); return; }
  const at = f => t[Math.min(t.length - 1, Math.floor(t.length * f))];
  const late = t.filter(ms => ms > BUDGET_MS).length;
  console.log(`${label.padEnd(9)} median ${at(0.5).toFixed(1)} ms  99th ${at(0.99).toFixed(1)} ms  worst ${at(1).toFixed(1)} ms  ${late} of ${t.length} frames over ${BUDGET_MS.toFixed(1)} ms`);
  if (at(0.99) > BUDGET_MS) problems.push(`${label}: more than 1 frame in 100 is too slow for 60 a second`);
}

// --- Play --------------------------------------------------------------------

await send('Runtime.enable');
await send('Page.enable');
await send('Page.addScriptToEvaluateOnNewDocument', { source: `window.__work = [];
  const raf = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = f => raf(t => { const from = performance.now(); f(t); window.__work.push(performance.now() - from); });` });
await send('Page.navigate', { url });
for (let i = 0; i < 80 && !(await evaluate('window.__work.length > 60')); i++) await sleep(250);
await sleep(1500);
await evaluate('window.__work.length = 0');
await sleep(3000);
await shoot('start');
await work('standing');
await hold('s', 6000);
await shoot('walk');
await work('walking');
await key('keyDown', 'q'); await sleep(430);
await key('keyDown', 'e'); await sleep(80); await key('keyUp', 'q'); await sleep(420);
await key('keyUp', 'e'); await sleep(1000);
await shoot('cast');
await work('casting');
await hold('F2', 60); await sleep(200); await hold('F2', 60); await sleep(2500);
await hold('t', 60); await sleep(700);
await shoot('practice');
await work('practice');

console.log(`Screenshots: ${prefix}-*.png`);
for (const p of problems) console.error('PROBLEM  ' + p);
console.log(problems.length ? `${problems.length} problem(s) in the browser build.` : 'The browser build works.');
await finish(problems.length ? 1 : 0);
