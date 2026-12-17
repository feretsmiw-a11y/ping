const toast = document.getElementById('toast');
let toastTimer;
let activeGame = 'Valorant';
let testing = false;
let lastResults = null;
let autoDetect = true;
let monitoring = false;
let monitoringTimer = null;
let isLocalActionsEnabled = false;
let systemLoading = false;
let previousDetected = new Set();

function notify(message) {
  toast.textContent = message;
  toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove('show'), 3600);
}
async function api(path, options = {}) {
  const response = await fetch(path, { cache: 'no-store', ...options, headers: { 'Content-Type': 'application/json', ...(options.headers || {}) } });
  const payload = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(payload.error || `HTTP ${response.status}`);
  return payload;
}

const selector = document.getElementById('game-selector');
const changeGame = document.getElementById('change-game');
const testButton = document.getElementById('boost-button');
const testLabel = document.getElementById('boost-label');
const gameList = document.getElementById('game-list');
const systemPill = document.getElementById('system-pill');
const detectToggle = document.getElementById('detect-toggle');
const monitorToggle = document.getElementById('monitor-toggle');

changeGame.addEventListener('click', () => {
  selector.hidden = !selector.hidden;
  changeGame.setAttribute('aria-expanded', String(!selector.hidden));
});
document.addEventListener('click', event => {
  if (!selector.contains(event.target) && !changeGame.contains(event.target)) selector.hidden = true;
});

function selectGame(name) {
  activeGame = name;
  document.getElementById('game-title').textContent = name;
  gameList.querySelectorAll('.game-row').forEach(row => row.classList.toggle('selected-game', row.dataset.game === name));
  selector.hidden = true;
}
function makeGameCover(game) {
  const cover = document.createElement('span');
  const classes = { valorant: 'cover-valorant', dota2: 'cover-dota', cs2: 'cover-cs' };
  cover.className = `game-cover ${classes[game.id] || 'cover-cs'}`;
  const mark = document.createElement('b');
  mark.textContent = game.name.slice(0, 2).toUpperCase();
  cover.append(mark);
  return cover;
}
function makeGameRow(game, detectedIds) {
  const entry = document.createElement('div');
  entry.className = 'game-entry';
  if (detectedIds.has(game.id)) entry.classList.add('detected');

  const row = document.createElement('button');
  row.className = `game-row${game.name === activeGame ? ' selected-game' : ''}`;
  row.type = 'button';
  row.dataset.game = game.name;
  row.append(makeGameCover(game));
  const info = document.createElement('span');
  info.className = 'game-info';
  const name = document.createElement('strong');
  name.textContent = game.name;
  const detail = document.createElement('small');
  detail.textContent = detectedIds.has(game.id) ? 'ЗАПУЩЕНА · обнаружена по процессу' : game.builtIn ? 'Каталог игр · выбор профиля' : 'Собственная игра';
  info.append(name, detail);
  row.append(info);
  const ping = document.createElement('span');
  ping.className = 'game-ping';
  ping.append(document.createTextNode('— '));
  const units = document.createElement('small');
  units.textContent = 'мс';
  ping.append(units);
  row.append(ping);
  const arrow = document.createElement('span');
  arrow.className = 'row-arrow';
  arrow.textContent = '↗';
  row.append(arrow);
  row.addEventListener('click', () => selectGame(game.name));
  entry.append(row);

  if (!game.builtIn && game.hasExecutable && isLocalActionsEnabled) {
    const launch = document.createElement('button');
    launch.type = 'button';
    launch.className = 'game-launch';
    launch.textContent = 'Запуск';
    launch.title = `Запустить ${game.name}`;
    launch.addEventListener('click', async () => {
      launch.disabled = true;
      try {
        await api(`/api/games/${encodeURIComponent(game.id)}/launch`, { method: 'POST' });
        notify(`${game.name} запущена.`);
      } catch (error) { notify(`Не удалось запустить игру: ${error.message}`); }
      finally { launch.disabled = false; }
    });
    entry.append(launch);
  }
  return entry;
}

async function loadGames(detectedIds = new Set()) {
  try {
    const { catalog, customGames } = await api('/api/games');
    const games = [...catalog, ...customGames.map(game => ({ ...game, builtIn: false }))];
    document.getElementById('game-count').textContent = String(games.length);
    gameList.replaceChildren(...games.map(game => makeGameRow(game, detectedIds)));
    selector.replaceChildren();
    for (const game of games) {
      const option = document.createElement('button');
      option.type = 'button';
      option.dataset.game = game.name;
      const label = document.createElement('span');
      label.textContent = game.name;
      const detail = document.createElement('small');
      detail.textContent = game.builtIn ? 'Каталог' : 'Добавлена вами';
      option.append(label, detail);
      option.addEventListener('click', () => selectGame(game.name));
      selector.append(option);
    }
    document.getElementById('see-games').querySelector('span').textContent = `${games.length} →`;
  } catch (error) {
    gameList.innerHTML = '';
    const message = document.createElement('div');
    message.className = 'empty-state';
    message.textContent = `Каталог недоступен: ${error.message}`;
    gameList.append(message);
  }
}

async function loadSystem() {
  if (systemLoading) return;
  systemLoading = true;
  try {
    const system = await api('/api/system');
    isLocalActionsEnabled = system.localActionsEnabled;
    const detected = system.detectedGames || [];
    const detectedIds = new Set(detected.map(game => game.id));
    const adapters = system.adapters || [];
    const adapterText = adapters.length ? adapters.map(adapter => adapter.type).join(' / ') : 'Сетевой адаптер не найден';
    const runningText = detected.length ? ` · Игра: ${detected.map(game => game.name).join(', ')}` : ' · игр не обнаружено';
    systemPill.innerHTML = '<i></i>';
    systemPill.append(document.createTextNode(`${adapterText}${runningText}`));
    if (detectedIds.size) {
      const newlyDetected = [...detectedIds].filter(id => !previousDetected.has(id));
      if (newlyDetected.length) notify(`Обнаружена запущенная игра: ${detected.filter(game => newlyDetected.includes(game.id)).map(game => game.name).join(', ')}`);
    }
    previousDetected = detectedIds;
    await loadGames(detectedIds);
  } catch (error) {
    systemPill.innerHTML = '<i></i>';
    systemPill.append(document.createTextNode('Локальный API недоступен'));
  } finally {
    systemLoading = false;
  }
}

function renderDiagnostics(result) {
  lastResults = result;
  const nodes = result.nodes || [];
  const best = result.best;
  const sampleChart = document.getElementById('latency-samples');
  const measurementIcmp = result.mode === 'icmp';
  const lossIcmp = result.icmpAvailable;
  const measuredNodes = measurementIcmp ? nodes.filter(node => node.icmp?.available) : nodes;
  const lossNodes = lossIcmp ? nodes.filter(node => node.icmp?.available) : nodes;
  const totalProbes = lossIcmp ? lossNodes.reduce((sum, node) => sum + node.icmp.attempts, 0) : nodes.reduce((sum, node) => sum + node.tcp.attempts, 0);
  const totalSuccesses = lossIcmp ? lossNodes.reduce((sum, node) => sum + node.icmp.samples.length, 0) : nodes.reduce((sum, node) => sum + node.tcp.samples.length, 0);
  const totalLossPct = lossIcmp ? result.overallIcmpLossPct : (totalProbes ? Math.round((totalProbes - totalSuccesses) / totalProbes * 100) : null);
  const allSamples = measuredNodes.flatMap(node => (measurementIcmp ? node.icmp : node.tcp).samples || []);
  const maxMs = Math.max(...allSamples, 1);

  sampleChart.replaceChildren();
  measuredNodes.forEach(node => {
    const metrics = measurementIcmp ? node.icmp : node.tcp;
    for (const ms of metrics.samples || []) {
      const bar = document.createElement('i');
      bar.style.height = `${Math.max(14, 100 - (ms / maxMs) * 78)}%`;
      bar.title = `${node.name}: ${ms} ms (${measurementIcmp ? 'ICMP' : 'TCP'})`;
      if (node.id === best?.id) bar.classList.add('spark-active');
      sampleChart.append(bar);
    }
    for (let i = metrics.attempts - metrics.samples.length; i > 0; i--) {
      const bar = document.createElement('i');
      bar.style.height = '8%';
      bar.title = `${node.name}: ${measurementIcmp ? 'ICMP' : 'TCP'} без ответа`;
      bar.classList.add('probe-failed');
      sampleChart.append(bar);
    }
  });

  document.getElementById('latency-title').textContent = measurementIcmp ? 'СРЕДНИЙ PING · ICMP' : 'TCP CONNECT RTT';
  document.getElementById('jitter-title').textContent = measurementIcmp ? 'JITTER · ICMP' : 'JITTER · TCP';
  document.getElementById('loss-title').textContent = lossIcmp ? 'НЕОТВЕЧЕННЫЕ ICMP-ПРОБЫ' : 'НЕУДАЧНЫЕ TCP-ПОДКЛЮЧЕНИЯ';
  document.getElementById('diagnostic-state').textContent = best ? 'ИЗМЕРЕНО' : 'НЕТ СВЯЗИ';
  document.getElementById('jitter-value').textContent = best?.jitterMs ?? '—';
  document.getElementById('jitter-state').textContent = best ? 'ИЗМЕРЕНО' : 'НЕТ ДАННЫХ';
  document.getElementById('jitter-bar').style.width = best?.jitterMs == null ? '0%' : `${Math.min(100, Math.max(5, best.jitterMs * 10))}%`;
  document.getElementById('loss-value').textContent = totalLossPct === null ? '—' : String(totalLossPct);
  document.getElementById('loss-state').textContent = totalLossPct === null ? 'НЕТ ДАННЫХ' : totalLossPct === 0 ? 'ВСЕ ПРОБЫ ОТВЕТИЛИ' : totalLossPct === 100 && lossIcmp ? 'ВОЗМОЖЕН ICMP-ФИЛЬТР' : 'ЕСТЬ ПРОПУСКИ / ФИЛЬТР';
  document.getElementById('loss-attempts').textContent = `${totalProbes} ${lossIcmp ? 'ICMP' : 'TCP'}-попыток`;
  document.getElementById('loss-bar').style.width = totalLossPct == null ? '0%' : `${Math.min(100, Math.max(totalLossPct, totalLossPct > 0 ? 2 : 0))}%`;

  if (!best) {
    document.getElementById('ping-value').textContent = '—';
    document.getElementById('ping-trend').textContent = 'нет ответа';
    document.getElementById('route-name').textContent = 'Узлы недоступны';
    document.querySelector('.route-flag').textContent = '×';
    document.querySelector('.route-ms').textContent = '— ms';
    document.getElementById('route-status').textContent = 'Проверьте соединение / firewall';
    return;
  }
  document.getElementById('ping-value').textContent = best.averageMs;
  document.getElementById('ping-trend').textContent = `${best.samples.length}/${best.attempts} ответов`;
  document.getElementById('route-name').textContent = best.name;
  document.querySelector('.route-flag').textContent = best.flag;
  document.querySelector('.route-ms').textContent = `${best.averageMs} ms`;
  document.getElementById('route-status').textContent = best.measurement === 'icmp' ? 'Минимальный ICMP RTT среди тестовых узлов' : 'Минимальное TCP connect-время среди узлов';
}

async function runDiagnostics(quiet = false) {
  if (testing) return;
  testing = true;
  testButton.disabled = true;
  testLabel.textContent = 'Проверяем узлы…';
  document.getElementById('diagnostic-state').textContent = 'ИДЁТ ТЕСТ';
  document.getElementById('route-status').textContent = 'ICMP echo + TCP-проверки';
  try {
    const result = await api('/api/diagnostics');
    renderDiagnostics(result);
    if (!quiet && result.best) notify(`Проверка завершена: ${result.best.name}, ${result.best.measurement.toUpperCase()} ${result.best.averageMs} мс, jitter ${result.best.jitterMs ?? '—'} мс. Тестовый узел — не игровой сервер.`);
    else if (!quiet) notify('Тестовые узлы не ответили. Проверьте интернет, firewall или доступность TCP-порта 443.');
  } catch (error) {
    document.getElementById('diagnostic-state').textContent = 'ОШИБКА';
    document.getElementById('route-status').textContent = 'Не удалось выполнить проверку';
    if (!quiet) notify(`Ошибка диагностики: ${error.message}`);
  } finally {
    testing = false;
    testButton.disabled = false;
    testLabel.textContent = lastResults ? 'Проверить ещё раз' : 'Проверить сеть';
  }
}
testButton.addEventListener('click', runDiagnostics);

document.getElementById('add-game').addEventListener('click', async () => {
  const name = window.prompt('Название игры:');
  if (!name?.trim()) return;
  const executablePath = window.prompt('Полный путь к .exe (необязательно, можно оставить пустым):') || '';
  try {
    await api('/api/games', { method: 'POST', body: JSON.stringify({ name: name.trim(), executablePath: executablePath.trim() }) });
    await loadGames(previousDetected);
    notify(`Игра «${name.trim()}» добавлена в локальную библиотеку.`);
  } catch (error) { notify(`Не удалось добавить игру: ${error.message}`); }
});
document.getElementById('see-games').addEventListener('click', () => gameList.scrollTo({ top: 0, behavior: 'smooth' }));
document.getElementById('learn-more').addEventListener('click', () => notify('Запускаются ICMP echo-пробы и отдельные TCP-подключения к трём публичным DNS-узлам. Фильтрация ICMP может выглядеть как потеря; эти результаты не описывают игровой сервер и ничего не ускоряют.'));

detectToggle.addEventListener('click', () => {
  autoDetect = !autoDetect;
  detectToggle.classList.toggle('active', autoDetect);
  detectToggle.setAttribute('aria-pressed', String(autoDetect));
  detectToggle.textContent = `Автопоиск: ${autoDetect ? 'вкл' : 'выкл'}`;
  if (autoDetect) loadSystem();
});
monitorToggle.addEventListener('click', () => {
  monitoring = !monitoring;
  monitorToggle.classList.toggle('active', monitoring);
  monitorToggle.setAttribute('aria-pressed', String(monitoring));
  monitorToggle.textContent = `Монитор: ${monitoring ? 'вкл' : 'выкл'}`;
  if (monitoring) {
    runDiagnostics(true);
    monitoringTimer = setInterval(() => {
      if (document.visibilityState === 'visible') runDiagnostics(true);
    }, 30000);
    notify('Мониторинг включён: реальные сетевые пробы каждые 30 секунд.');
  } else {
    clearInterval(monitoringTimer);
    monitoringTimer = null;
    notify('Мониторинг остановлен.');
  }
});

document.querySelectorAll('.nav-item').forEach(item => item.addEventListener('click', async () => {
  document.querySelectorAll('.nav-item').forEach(nav => nav.classList.remove('active'));
  item.classList.add('active');
  document.getElementById('crumb-current').textContent = item.dataset.page;
  if (item.dataset.page === 'Сеть') return runDiagnostics();
  if (item.dataset.page === 'Мои игры') { document.getElementById('game-list').scrollIntoView({ behavior: 'smooth', block: 'center' }); return; }
  if (item.dataset.page === 'История') {
    try {
      const { history } = await api('/api/history');
      const last = history[0];
      notify(last ? `Последний тест ${new Date(last.measuredAt).toLocaleString()}: ${last.best?.name || 'узлы не ответили'}, ${last.best?.averageMs ?? '—'} мс. Сохранено тестов: ${history.length}.` : 'История пуста — запустите сетевую проверку.');
    } catch (error) { notify(`История недоступна: ${error.message}`); }
  }
  if (item.dataset.page === 'Настройки') notify('Автопоиск игр включается переключателем справа вверху. Данные профиля и тестов хранятся локально.');
}));
document.querySelector('.icon-button').addEventListener('click', () => notify('Уведомления появятся при обнаружении запущенной игры или проблемах сети.'));
document.querySelector('.profile').addEventListener('click', () => notify('Локальный профиль: данные хранятся в папке ~/.ping.'));
document.querySelector('.pro-link').addEventListener('click', () => notify('Ускорение и платные серверные функции пока не подключены.'));

loadGames();
loadSystem();
setInterval(() => {
  if (autoDetect && document.visibilityState === 'visible') loadSystem();
}, 7000);
