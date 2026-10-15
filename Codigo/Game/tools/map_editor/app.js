// Liga tudo: abrir/salvar o map_data.json, eventos do canvas e atalhos.

// Onde ficam o mapa e as imagens em relacao a esta pagina (tools/map_editor/).
const DEFAULT_MAP_URL = '../../assets/hub/map_data.json';
const ASSETS_BASE_URL = new URL('../../assets/hub/', location.href);

const view = new MapView(byId('canvas'));
const editor = new Editor(view);
const panels = new Panels(editor, view);

let model = null;
let fileHandle = null; // arquivo aberto/salvo (File System Access API), quando o navegador permite
let sourceName = 'map_data.json';

function setStatus(text, isError = false) {
  const node = byId('status');
  node.textContent = text;
  node.classList.toggle('error', isError);
}

function showMessage(text) {
  const node = byId('message');
  node.textContent = text || '';
  node.hidden = !text;
}

function refreshStatus(extra = '') {
  if (!model) return;
  const tiles = model.layers.reduce((n, l) => n + l.tiles.size, 0);
  setStatus(`${sourceName}${model.isDirty ? ' ●' : ''} — ${tiles.toLocaleString('pt-BR')} tiles${extra}`);
}

// ---------- abrir ----------

async function openMap(json, name, handle = null) {
  setStatus('Carregando imagens…');
  showMessage('');
  try {
    const next = new MapModel(json);
    const failed = await next.loadImages(ASSETS_BASE_URL);
    model = next;
    sourceName = name;
    fileHandle = handle;
    view.setModel(model);
    editor.setModel(model);
    panels.setModel(model);
    model.onChange(() => refreshStatus());
    view.resize();
    view.fit();
    refreshStatus(failed.length ? ` — ${failed.length} imagem(ns) não encontrada(s)` : '');
    byId('status').classList.toggle('error', failed.length > 0);
    byId('status').title = failed.length ? ['Não encontradas:', ...failed].join('\n') : '';
  } catch (err) {
    console.error(err);
    setStatus(`Arquivo inválido: ${err.message}`, true);
  }
}

async function loadDefault() {
  if (model?.isDirty && !confirm('Há alterações não salvas. Recarregar o mapa padrão mesmo assim?')) return;
  setStatus('Carregando…');
  try {
    const res = await fetch(DEFAULT_MAP_URL);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    await openMap(await res.json(), 'map_data.json');
  } catch (err) {
    console.warn('Não foi possível carregar o mapa padrão:', err);
    setStatus('Nenhum mapa aberto');
    showMessage(
      'Clique em "Abrir…" (ou arraste o arquivo para cá)\n' +
        'e escolha assets/hub/map_data.json.\n\n' +
        'Para abrir o mapa automaticamente, sirva a pasta Codigo/ com\n' +
        'python -m http.server e acesse /tools/map_editor/.',
    );
  }
}

async function openFromFile(file, handle = null) {
  if (!file) return;
  if (model?.isDirty && !confirm('Há alterações não salvas. Abrir outro arquivo mesmo assim?')) return;
  try {
    await openMap(JSON.parse(await file.text()), file.name, handle);
  } catch (err) {
    setStatus(`Não foi possível ler ${file.name}: ${err.message}`, true);
  }
}

async function chooseAndOpen() {
  if (window.showOpenFilePicker) {
    try {
      const [handle] = await showOpenFilePicker({ types: [{ description: 'Mapa JSON', accept: { 'application/json': ['.json'] } }] });
      await openFromFile(await handle.getFile(), handle);
    } catch (err) {
      if (err.name !== 'AbortError') setStatus(`Erro ao abrir: ${err.message}`, true);
    }
  } else {
    byId('file-input').click();
  }
}

// ---------- salvar ----------

async function save() {
  if (!model) return;
  const text = JSON.stringify(model.toJSON());
  try {
    if (!fileHandle && window.showSaveFilePicker) {
      fileHandle = await showSaveFilePicker({
        suggestedName: 'map_data.json',
        types: [{ description: 'Mapa JSON', accept: { 'application/json': ['.json'] } }],
      });
      sourceName = fileHandle.name;
    }
    if (fileHandle) {
      const writable = await fileHandle.createWritable();
      await writable.write(text);
      await writable.close();
    } else {
      const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
      const a = Object.assign(document.createElement('a'), { href: url, download: 'map_data.json' });
      a.click();
      URL.revokeObjectURL(url);
    }
    model.markSaved();
    refreshStatus(' — salvo');
  } catch (err) {
    if (err.name === 'AbortError') return;
    console.error(err);
    setStatus(`Não foi possível salvar: ${err.message}`, true);
  }
}

// ---------- canvas ----------

const canvas = byId('canvas');
const local = (e) => {
  const r = canvas.getBoundingClientRect();
  return [e.clientX - r.left, e.clientY - r.top];
};

canvas.addEventListener('pointerdown', (e) => {
  canvas.setPointerCapture(e.pointerId);
  canvas.classList.toggle('dragging', e.button === 1 || editor.spaceDown || editor.tool === 'pan');
  editor.pointerDown(e, ...local(e));
});
canvas.addEventListener('pointermove', (e) => {
  const [sx, sy] = local(e);
  editor.pointerMove(e, sx, sy);
  if (model) {
    const w = view.screenToWorld(sx, sy);
    panels.updateCursor(view.worldToTile(w.x, w.y));
  }
});
const release = (e) => {
  canvas.classList.remove('dragging');
  editor.pointerUp(e);
};
canvas.addEventListener('pointerup', release);
canvas.addEventListener('pointercancel', release);
canvas.addEventListener('pointerleave', () => editor.pointerLeave());
canvas.addEventListener('dblclick', (e) => editor.doubleClick(e, ...local(e)));
canvas.addEventListener('contextmenu', (e) => e.preventDefault());
canvas.addEventListener(
  'wheel',
  (e) => {
    e.preventDefault();
    const [sx, sy] = local(e);
    view.zoomAt(sx, sy, Math.exp(-e.deltaY * 0.0015));
    panels.updateCursor(null);
  },
  { passive: false },
);

// ---------- teclado ----------

const isTyping = (e) => e.target instanceof HTMLElement && e.target.matches('input:not([type=checkbox]):not([type=radio]), textarea, select');

window.addEventListener('keydown', (e) => {
  if (isTyping(e)) return;
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 's') {
    e.preventDefault();
    save();
    return;
  }
  if (!e.ctrlKey && !e.metaKey && !e.altKey) {
    if (e.key === 'f' || e.key === 'F') return view.fit();
    if (e.key === 'g' || e.key === 'G') {
      const box = byId('opt-grid');
      box.checked = !box.checked;
      box.dispatchEvent(new Event('change'));
      return;
    }
  }
  if (editor.keyDown(e)) e.preventDefault();
});
window.addEventListener('keyup', (e) => editor.keyUp(e));
window.addEventListener('blur', () => (editor.spaceDown = false));
window.addEventListener('resize', () => view.resize());
window.addEventListener('beforeunload', (e) => {
  if (model?.isDirty) e.preventDefault();
});

// ---------- botoes e opcoes ----------

byId('btn-open').addEventListener('click', chooseAndOpen);
byId('btn-save').addEventListener('click', save);
byId('btn-fit').addEventListener('click', () => view.fit());
byId('file-input').addEventListener('change', (e) => {
  openFromFile(e.target.files[0]);
  e.target.value = '';
});

for (const [id, key] of [['opt-grid', 'grid'], ['opt-origin', 'origin'], ['opt-bounds', 'bounds']]) {
  byId(id).addEventListener('change', (e) => {
    view.options[key] = e.target.checked;
    view.requestDraw();
  });
}

// Arrastar e soltar o arquivo na janela.
let dragDepth = 0;
window.addEventListener('dragenter', (e) => {
  e.preventDefault();
  dragDepth++;
  byId('drop-hint').hidden = false;
});
window.addEventListener('dragleave', () => {
  if (--dragDepth <= 0) {
    dragDepth = 0;
    byId('drop-hint').hidden = true;
  }
});
window.addEventListener('dragover', (e) => e.preventDefault());
window.addEventListener('drop', async (e) => {
  e.preventDefault();
  dragDepth = 0;
  byId('drop-hint').hidden = true;
  const item = e.dataTransfer.items?.[0];
  const handle = item?.getAsFileSystemHandle ? await item.getAsFileSystemHandle().catch(() => null) : null;
  await openFromFile(e.dataTransfer.files[0], handle?.kind === 'file' ? handle : null);
});

view.resize();
loadDefault();
