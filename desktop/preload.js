// The bridge between the screen and main.js. The screen gets exactly these functions,
// nothing else (no Node, no database object): window.uhis.read('district_need') etc.
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('uhis', {
  login:          (dbPassword, username, password) => ipcRenderer.invoke('login', dbPassword, username, password),
  logout:         () => ipcRenderer.invoke('logout'),
  read:           (name, args) => ipcRenderer.invoke('read', name, args),
  act:            (name, args) => ipcRenderer.invoke('act', name, args),
  createScenario: (a) => ipcRenderer.invoke('createScenario', a),
  newVersion:     (id) => ipcRenderer.invoke('newVersion', id),
  ask:            (question) => ipcRenderer.invoke('ask', question)
});
