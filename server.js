const http = require('node:http');
const fs = require('node:fs');
const fsp = require('node:fs/promises');
const path = require('node:path');
const os = require('node:os');
const net = require('node:net');
const { spawn, execFile } = require('node:child_process');
const { randomUUID } = require('node:crypto');
const { performance } = require('node:perf_hooks');

// Public endpoints are diagnostics targets only. They are not game servers or acceleration gateways.
const TEST_NODES = [
  { id: 'cloudflare', name: 'Cloudflare DNS', address: '1.1.1.1', flag: 'CF' },
  { id: 'google', name: 'Google Public DNS', address: '8.8.8.8', flag: 'GO' },
  { id: 'quad9', name: 'Quad9 DNS', address: '9.9.9.9', flag: 'Q9' },
];
const GAME_CATALOG = [
  { id: 'roblox', name: 'Roblox', processes: ['robloxplayerbeta.exe', 'robloxplayerlauncher.exe'] },
  { id: 'fortnite', name: 'Fortnite', processes: ['fortniteclient-win64-shipping.exe'] },
  { id: 'minecraft', name: 'Minecraft', processes: ['javaw.exe', 'java.exe'], commandPattern: /minecraft|net\.minecraft/i },
  { id: 'cs2', name: 'Counter-Strike 2', processes: ['cs2.exe'] },
  { id: 'valorant', name: 'Valorant', processes: ['valorant-win64-shipping.exe', 'valorant.exe'] },
  { id: 'apex', name: 'Apex Legends', processes: ['r5apex.exe'] },
  { id: 'pubg', name: 'PUBG: Battlegrounds', processes: ['tslgame.exe'] },
  { id: 'dota2', name: 'Dota 2', processes: ['dota2.exe'] },
  { id: 'league', name: 'League of Legends', processes: ['league of legends.exe', 'leagueclient.exe'] },
  { id: 'gta5', name: 'Grand Theft Auto V', processes: ['gta5.exe', 'gta5_enhanced.exe'] },
  { id: 'overwatch2', name: 'Overwatch 2', processes: ['overwatch.exe'] },
];
const DATA_DIR = process.env.PING_DATA_DIR || path.join(os.homedir(), '.ping');
const STORE_FILE = path.join(DATA_DIR, 'data.json');
let writeQueue = Promise.resolve();
let storeTransactionQueue = Promise.resolve();

async function readStore() {
  try {
    const value = JSON.parse(await fsp.readFile(STORE_FILE, 'utf8'));
    return { customGames: Array.isArray(value.customGames) ? value.customGames : [], history: Array.isArray(value.history) ? value.history : [] };
  } catch (error) {
    if (error.code !== 'ENOENT' && !(error instanceof SyntaxError)) console.error('Could not read local data:', error.message);
    return { customGames: [], history: [] };
  }
}

function saveStore(store) {
  const write = writeQueue.then(async () => {
    await fsp.mkdir(DATA_DIR, { recursive: true });
    const temp = `${STORE_FILE}.${process.pid}.tmp`;
    await fsp.writeFile(temp, JSON.stringify(store, null, 2), { mode: 0o600 });
    await fsp.rename(temp, STORE_FILE);
  });
  writeQueue = write.catch(error => console.error('Could not save local data:', error.message));
  return write;
}

function updateStore(mutator) {
  const transaction = storeTransactionQueue.then(async () => {
    const store = await readStore();
    const result = await mutator(store);
    await saveStore(store);
    return result;
  });
  storeTransactionQueue = transaction.catch(error => console.error('Local data update failed:', error.message));
  return transaction;
}

function probeTcp(node) {
  return new Promise(resolve => {
    const started = performance.now();
    const socket = net.connect({ host: node.address, port: 443 });
    let settled = false;
    const finish = result => {
      if (settled) return;
      settled = true;
      socket.destroy();
      resolve(result);
    };
    socket.setTimeout(1800);
    socket.once('connect', () => finish({ ok: true, ms: Math.round((performance.now() - started) * 10) / 10 }));
    socket.once('timeout', () => finish({ ok: false }));
    socket.once('error', () => finish({ ok: false }));
  });
}

async function measureIcmp(node) {
  const command = process.platform === 'win32' ? 'ping.exe' : 'ping';
  const args = process.platform === 'win32'
    ? ['-n', '5', '-w', '1000', node.address]
    : ['-n', '-c', '5', '-W', '1', node.address];
  const { output, errorCode } = await new Promise(resolve => {
    execFile(command, args, { timeout: 7000, windowsHide: true, maxBuffer: 128 * 1024 }, (error, stdout, stderr) => {
      resolve({ output: `${stdout || ''}\n${stderr || ''}`, errorCode: error?.code || null });
    });
  });
  if (errorCode === 'ENOENT' && !output.trim()) return { available: false, samples: [], attempts: 5, lossPct: null, averageMs: null, jitterMs: null };
  const samples = [];
  const pattern = /(?:time|время)\s*([=<])\s*([\d.,]+)\s*(?:ms|мс)/gi;
  for (const match of output.matchAll(pattern)) {
    const value = Number(match[2].replace(',', '.'));
    if (Number.isFinite(value)) samples.push(match[1] === '<' ? value / 2 : value);
  }
  const averageMs = samples.length ? round(samples.reduce((sum, time) => sum + time, 0) / samples.length) : null;
  const jitterMs = samples.length > 1 ? round(samples.slice(1).reduce((sum, time, i) => sum + Math.abs(time - samples[i]), 0) / (samples.length - 1)) : null;
  return { available: true, samples, attempts: 5, lossPct: Math.round((5 - samples.length) / 5 * 100), averageMs, jitterMs };
}

async function measureNode(node) {
  // Keep ICMP echo results and TCP-connect results separate: they measure different things.
  const [icmp, tcpProbes] = await Promise.all([
    measureIcmp(node),
    (async () => {
      const probes = [];
      for (let i = 0; i < 5; i++) probes.push(await probeTcp(node));
      const samples = probes.filter(probe => probe.ok).map(probe => probe.ms);
      const averageMs = samples.length ? round(samples.reduce((sum, time) => sum + time, 0) / samples.length) : null;
      const jitterMs = samples.length > 1 ? round(samples.slice(1).reduce((sum, time, i) => sum + Math.abs(time - samples[i]), 0) / (samples.length - 1)) : null;
      return { samples, averageMs, jitterMs, attempts: probes.length, lossPct: Math.round((probes.length - samples.length) / probes.length * 100) };
    })(),
  ]);
  return { id: node.id, name: node.name, address: node.address, flag: node.flag, icmp, tcp: tcpProbes };
}

function round(value) { return Math.round(value * 10) / 10; }
function isLoopback(address = '') { return address === '127.0.0.1' || address === '::1' || address === '::ffff:127.0.0.1'; }
function runCommand(command, args, timeout = 5000) {
  return new Promise(resolve => {
    execFile(command, args, { timeout, windowsHide: true, maxBuffer: 2 * 1024 * 1024 }, (error, stdout) => resolve(error ? null : stdout));
  });
}

async function listProcesses() {
  if (process.platform === 'win32') {
    const script = 'Get-CimInstance Win32_Process | Select-Object ProcessId,Name,CommandLine | ConvertTo-Json -Compress';
    const output = await runCommand('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', script], 10000);
    if (output) {
      try {
        const parsed = JSON.parse(output);
        return (Array.isArray(parsed) ? parsed : [parsed]).map(proc => ({
          pid: Number(proc.ProcessId), name: String(proc.Name || ''), commandLine: String(proc.CommandLine || ''),
        }));
      } catch { /* Fall through to tasklist when PowerShell output is unavailable. */ }
    }
    const taskOutput = await runCommand('tasklist.exe', ['/FO', 'CSV', '/NH']);
    return (taskOutput || '').split(/\r?\n/).map(line => {
      const columns = [...line.matchAll(/"([^"]*)"/g)].map(match => match[1]);
      return columns.length ? { pid: Number(columns[1]), name: columns[0], commandLine: '' } : null;
    }).filter(Boolean);
  }
  const output = await runCommand('ps', ['-A', '-o', 'pid=,comm=,args=']);
  return (output || '').split(/\r?\n/).map(line => {
    const match = line.trim().match(/^(\d+)\s+(\S+)(?:\s+(.*))?$/);
    return match ? { pid: Number(match[1]), name: match[2], commandLine: match[3] || '' } : null;
  }).filter(Boolean);
}

async function detectGames() {
  const processes = await listProcesses();
  const detected = [];
  for (const game of GAME_CATALOG) {
    const matches = processes.filter(proc => {
      const name = proc.name.toLowerCase();
      const byName = game.processes.some(candidate => candidate.toLowerCase() === name);
      if (!byName) return false;
      return !game.commandPattern || game.commandPattern.test(`${proc.name} ${proc.commandLine}`);
    });
    if (matches.length) detected.push({ id: game.id, name: game.name, processes: matches.map(({ pid, name }) => ({ pid, name })) });
  }
  const store = await readStore();
  for (const game of store.customGames) {
    if (!game.executablePath) continue;
    const executableName = path.basename(game.executablePath).toLowerCase();
    const matches = processes.filter(proc => proc.name.toLowerCase() === executableName);
    if (matches.length) detected.push({ id: game.id, name: game.name, processes: matches.map(({ pid, name }) => ({ pid, name })) });
  }
  return detected;
}

async function getAdapters() {
  if (process.platform === 'win32') {
    const script = 'Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq "Up" | Select-Object Name,InterfaceDescription,Status,LinkSpeed,MacAddress | ConvertTo-Json -Compress';
    const output = await runCommand('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', script], 7000);
    if (output) {
      try {
        const parsed = JSON.parse(output);
        return (Array.isArray(parsed) ? parsed : [parsed]).map(adapter => ({
          name: adapter.Name,
          description: adapter.InterfaceDescription,
          type: /wi-?fi|wireless|802\.11/i.test(`${adapter.Name} ${adapter.InterfaceDescription}`) ? 'Wi-Fi' : 'Ethernet/other',
          status: adapter.Status,
          linkSpeed: adapter.LinkSpeed || null,
        }));
      } catch { /* Fall through to portable interface list. */ }
    }
  }
  return Object.entries(os.networkInterfaces()).flatMap(([name, addresses]) => {
    const usable = (addresses || []).some(address => !address.internal);
    if (!usable) return [];
    const wifi = /^(wl|wlan|wifi)/i.test(name);
    return [{ name, description: name, type: wifi ? 'Wi-Fi (inferred)' : 'Ethernet/other (inferred)', status: 'Up', linkSpeed: null }];
  });
}

function json(res, status, value) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(JSON.stringify(value));
}
function readJson(req, maxBytes = 16 * 1024) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.setEncoding('utf8');
    req.on('data', chunk => {
      body += chunk;
      if (Buffer.byteLength(body) > maxBytes) {
        reject(Object.assign(new Error('Request body too large.'), { status: 413 }));
        req.destroy();
      }
    });
    req.on('end', () => {
      try { resolve(JSON.parse(body || '{}')); }
      catch { reject(Object.assign(new Error('Invalid JSON.'), { status: 400 })); }
    });
    req.on('error', reject);
  });
}

function createServer() {
  const root = __dirname;
  const types = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json; charset=utf-8' };
  return http.createServer(async (req, res) => {
    let pathname;
    try { pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname); }
    catch { res.writeHead(400).end('Bad request'); return; }

    try {
      if (pathname.startsWith('/api/') && !isLoopback(req.socket.remoteAddress) && process.env.PING_ALLOW_REMOTE !== '1') {
        json(res, 403, { error: 'Local API access only.' }); return;
      }
      if (pathname === '/api/diagnostics' && req.method === 'GET') {
        const nodes = await Promise.all(TEST_NODES.map(measureNode));
        const icmpReachable = nodes.filter(node => node.icmp.averageMs !== null).sort((a, b) => a.icmp.averageMs - b.icmp.averageMs);
        const tcpReachable = nodes.filter(node => node.tcp.averageMs !== null).sort((a, b) => a.tcp.averageMs - b.tcp.averageMs);
        const bestNode = icmpReachable[0] || tcpReachable[0] || null;
        const mode = icmpReachable.length ? 'icmp' : bestNode ? 'tcp' : 'unavailable';
        const bestMetric = bestNode ? bestNode[mode] : null;
        const best = bestNode ? {
          id: bestNode.id, name: bestNode.name, address: bestNode.address, flag: bestNode.flag,
          averageMs: bestMetric.averageMs, jitterMs: bestMetric.jitterMs,
          samples: bestMetric.samples, attempts: bestMetric.attempts, lossPct: bestMetric.lossPct,
          measurement: mode,
        } : null;
        const icmpNodes = nodes.filter(node => node.icmp.available);
        const icmpAttempts = icmpNodes.reduce((sum, node) => sum + node.icmp.attempts, 0);
        const icmpSuccesses = icmpNodes.reduce((sum, node) => sum + node.icmp.samples.length, 0);
        const overallLossPct = icmpAttempts ? Math.round((icmpAttempts - icmpSuccesses) / icmpAttempts * 100) : null;
        const result = {
          measuredAt: new Date().toISOString(),
          method: mode === 'icmp' ? 'ICMP echo round-trip; TCP connect tested separately as fallback' : 'TCP handshake to public DNS resolvers on port 443; ICMP unavailable',
          nodes,
          best,
          mode,
          overallIcmpLossPct: overallLossPct,
          icmpAvailable: icmpNodes.length > 0,
        };
        await updateStore(store => {
          store.history.unshift({ measuredAt: result.measuredAt, best: best && { id: best.id, name: best.name, averageMs: best.averageMs, jitterMs: best.jitterMs, measurement: best.measurement }, overallIcmpLossPct: result.overallIcmpLossPct });
          store.history = store.history.slice(0, 100);
        });
        json(res, 200, result);
        return;
      }
      if (pathname === '/api/history' && req.method === 'GET') {
        const store = await readStore();
        json(res, 200, { history: store.history });
        return;
      }
      if (pathname === '/api/system' && req.method === 'GET') {
        const [adapters, detectedGames] = await Promise.all([getAdapters(), detectGames()]);
        json(res, 200, { platform: process.platform, adapters, detectedGames, localActionsEnabled: isLoopback(req.socket.remoteAddress) });
        return;
      }
      if (pathname === '/api/games' && req.method === 'GET') {
        const store = await readStore();
        json(res, 200, { catalog: GAME_CATALOG.map(({ id, name }) => ({ id, name, builtIn: true })), customGames: store.customGames.map(({ id, name, executablePath }) => ({ id, name, hasExecutable: Boolean(executablePath) })) });
        return;
      }
      if (pathname === '/api/games' && req.method === 'POST') {
        if (!isLoopback(req.socket.remoteAddress) && process.env.PING_ALLOW_REMOTE !== '1') { json(res, 403, { error: 'Game library edits are local-only.' }); return; }
        const body = await readJson(req);
        const name = typeof body.name === 'string' ? body.name.trim() : '';
        const executablePath = typeof body.executablePath === 'string' ? body.executablePath.trim() : '';
        if (!name || name.length > 60) { json(res, 400, { error: 'Game name must be 1–60 characters.' }); return; }
        if (executablePath && (!path.isAbsolute(executablePath) || (process.platform === 'win32' && !/\.exe$/i.test(executablePath)))) {
          json(res, 400, { error: 'Executable path must be an absolute path to a Windows .exe.' }); return;
        }
        if (executablePath) {
          try { await fsp.access(executablePath, fs.constants.F_OK); }
          catch { json(res, 400, { error: 'Executable path does not exist.' }); return; }
        }
        const game = { id: randomUUID(), name, executablePath: executablePath || null, addedAt: new Date().toISOString() };
        await updateStore(store => { store.customGames.push(game); });
        json(res, 201, { game: { id: game.id, name: game.name, hasExecutable: Boolean(game.executablePath) } });
        return;
      }
      const launchMatch = pathname.match(/^\/api\/games\/([\w-]+)\/launch$/);
      if (launchMatch && req.method === 'POST') {
        if (!isLoopback(req.socket.remoteAddress)) {
          json(res, 403, { error: 'Launching local applications is disabled on non-loopback server bindings.' }); return;
        }
        const store = await readStore();
        const game = store.customGames.find(candidate => candidate.id === launchMatch[1]);
        if (!game || !game.executablePath) { json(res, 404, { error: 'No saved executable for this custom game.' }); return; }
        if (process.platform !== 'win32') { json(res, 501, { error: 'Launching Windows games is only supported on Windows.' }); return; }
        try { await fsp.access(game.executablePath, fs.constants.F_OK); }
        catch { json(res, 404, { error: 'Game executable was not found.' }); return; }
        const launch = await new Promise(resolve => {
          const child = spawn(game.executablePath, [], { detached: true, stdio: 'ignore', shell: false, windowsHide: true });
          child.once('spawn', () => { child.unref(); resolve({ ok: true }); });
          child.once('error', error => resolve({ ok: false, message: error.message }));
        });
        if (!launch.ok) { json(res, 500, { error: `Could not start game: ${launch.message}` }); return; }
        json(res, 202, { launched: true, name: game.name });
        return;
      }
      if (pathname.startsWith('/api/')) { json(res, 404, { error: 'API endpoint not found.' }); return; }

      const file = path.resolve(root, `.${pathname === '/' ? '/index.html' : pathname}`);
      if (!file.startsWith(`${root}${path.sep}`)) { res.writeHead(403).end('Forbidden'); return; }
      fs.readFile(file, (error, content) => {
        if (error) { res.writeHead(error.code === 'ENOENT' ? 404 : 500).end('Not found'); return; }
        res.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream', 'X-Content-Type-Options': 'nosniff' });
        res.end(content);
      });
    } catch (error) {
      console.error('Request failed:', error);
      if (!res.headersSent) json(res, error.status || 500, { error: error.status ? error.message : 'Internal server error.' });
      else res.destroy();
    }
  });
}

if (require.main === module) {
  const server = createServer();
  const port = Number(process.env.PORT || 4173);
  const host = process.env.HOST || '127.0.0.1';
  server.listen(port, host, () => console.log(`PING server listening on http://${host}:${server.address().port}`));
}

module.exports = { createServer, measureNode, detectGames, getAdapters };
