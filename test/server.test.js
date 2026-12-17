const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const { randomUUID } = require('node:crypto');

const testDataDir = path.join(os.tmpdir(), `ping-test-${randomUUID()}`);
process.env.PING_DATA_DIR = testDataDir;
const { createServer } = require('../server.js');

let server;
let baseUrl;
test.before(async () => {
  server = createServer();
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});
test.after(async () => {
  await new Promise(resolve => server.close(resolve));
  await fs.rm(testDataDir, { recursive: true, force: true });
});

test('serves all 11 supported game entries and an initially empty custom library', async () => {
  const response = await fetch(`${baseUrl}/api/games`);
  assert.equal(response.status, 200);
  const data = await response.json();
  assert.equal(data.catalog.length, 11);
  assert.deepEqual(data.customGames, []);
});

test('persists a local custom game profile and rejects relative executable paths', async () => {
  const bad = await fetch(`${baseUrl}/api/games`, {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ name: 'Bad path', executablePath: 'game.exe' }),
  });
  assert.equal(bad.status, 400);

  const response = await fetch(`${baseUrl}/api/games`, {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ name: 'My Game' }),
  });
  assert.equal(response.status, 201);
  const { game } = await response.json();
  assert.equal(game.name, 'My Game');
  assert.equal(game.hasExecutable, false);
  const library = await (await fetch(`${baseUrl}/api/games`)).json();
  assert.equal(library.customGames.length, 1);
});

test('stores test history only after a real network diagnostic request', async () => {
  const response = await fetch(`${baseUrl}/api/history`);
  assert.equal(response.status, 200);
  assert.deepEqual((await response.json()).history, []);
});

test('diagnostics returns real ICMP/TCP probe records and persists the measured sample', async () => {
  const response = await fetch(`${baseUrl}/api/diagnostics`);
  assert.equal(response.status, 200);
  const result = await response.json();
  assert.equal(result.nodes.length, 3);
  assert.ok(['icmp', 'tcp', 'unavailable'].includes(result.mode));
  for (const node of result.nodes) {
    assert.equal(node.icmp.attempts, 5);
    assert.equal(node.tcp.attempts, 5);
    assert.ok(Array.isArray(node.icmp.samples));
    assert.ok(Array.isArray(node.tcp.samples));
  }
  const history = await (await fetch(`${baseUrl}/api/history`)).json();
  assert.equal(history.history.length, 1);
  assert.equal(history.history[0].measuredAt, result.measuredAt);
});

test('local system report returns runtime platform and arrays without inventing a game', async () => {
  const response = await fetch(`${baseUrl}/api/system`);
  assert.equal(response.status, 200);
  const data = await response.json();
  assert.equal(typeof data.platform, 'string');
  assert.ok(Array.isArray(data.adapters));
  assert.ok(Array.isArray(data.detectedGames));
  assert.equal(data.detectedGames.some(game => game.name === 'Definitely Not Running'), false);
});
