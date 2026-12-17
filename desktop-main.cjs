const { app, BrowserWindow } = require('electron');
const { createServer } = require('./server.js');

let apiServer;
let quitting = false;

if (!app.requestSingleInstanceLock()) app.quit();
else {
  app.on('second-instance', () => {
    const window = BrowserWindow.getAllWindows()[0];
    if (window) {
      if (window.isMinimized()) window.restore();
      window.focus();
    }
  });

  app.whenReady().then(async () => {
    app.setAppUserModelId('ai.arena.ping');
    apiServer = createServer();
    await new Promise((resolve, reject) => {
      apiServer.once('error', reject);
      apiServer.listen(0, '127.0.0.1', resolve);
    });
    const address = apiServer.address();
    const window = new BrowserWindow({
      width: 1440,
      height: 940,
      minWidth: 980,
      minHeight: 680,
      title: 'PING — Network Diagnostics',
      backgroundColor: '#0b0e12',
      autoHideMenuBar: true,
      show: false,
      webPreferences: {
        contextIsolation: true,
        nodeIntegration: false,
        sandbox: true,
      },
    });
    window.once('ready-to-show', () => window.show());
    window.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
    await window.loadURL(`http://127.0.0.1:${address.port}/`);
    if (process.env.PING_DEVTOOLS === '1') window.webContents.openDevTools({ mode: 'detach' });
  }).catch(error => {
    console.error('PING desktop startup failed:', error);
    app.quit();
  });

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) app.relaunch();
  });
  app.on('before-quit', event => {
    if (apiServer && apiServer.listening && !quitting) {
      event.preventDefault();
      quitting = true;
      apiServer.close(() => app.exit(0));
    }
  });
}
