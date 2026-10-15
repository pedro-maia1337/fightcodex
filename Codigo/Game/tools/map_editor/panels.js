// Interface ao redor do mapa: barra de ferramentas, camadas, paleta de tiles,
// estampas, painel de selecao/espalhar e painel do limite jogavel.

// Retangulo padrao do jogo (mesmos valores de kMapMinTileX... em lib/hub/hub_game.dart).
const DEFAULT_PLAYABLE_RECT = { x0: -121, y0: -99, x1: 277, y1: 142 };

const byId = (id) => document.getElementById(id);

function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  Object.assign(node, props);
  node.append(...children);
  return node;
}

class Panels {
  constructor(editor, view) {
    this.editor = editor;
    this.view = view;
    this.model = null;
    this.sheet = { ts: null, zoom: 1, sel: null, dragging: false };
    this.lastGroup = 'Árvores';
    this.tab = 'brush';
    this.#bindStatic();
    editor.on('tool', () => this.#onTool());
    editor.on('hint', () => (byId('hint').textContent = editor.hint));
    editor.on('layer', () => {
      this.renderLayers();
      this.renderScatterLayers();
    });
    editor.on('brush', () => this.#updateBrushInfo());
    editor.on('selection', () => this.#renderSelection());
    editor.on('limit', () => this.renderLimit());
    this.setTab('brush');
    this.#onTool();
  }

  setModel(model) {
    this.model = model;
    model.onChange((e) => this.#onModelChange(e));
    this.renderLayers();
    this.renderMapInfo();
    this.renderPalette();
    this.renderStamps();
    this.renderScatterLayers();
    this.renderLimit();
    this.#renderSelection();
    this.#updateHistoryButtons();
  }

  // ---------- ligacoes fixas ----------

  #bindStatic() {
    const ed = this.editor;

    for (const btn of document.querySelectorAll('#toolbar [data-tool]')) {
      btn.addEventListener('click', () => ed.setTool(btn.dataset.tool));
    }
    for (const btn of document.querySelectorAll('#tabs [data-tab]')) {
      btn.addEventListener('click', () => this.setTab(btn.dataset.tab));
    }

    byId('btn-undo').addEventListener('click', () => this.model?.undo());
    byId('btn-redo').addEventListener('click', () => this.model?.redo());

    byId('ts-select').addEventListener('change', (e) => {
      this.sheet.ts = this.model.tilesets.find((t) => String(t.firstgid) === e.target.value);
      this.sheet.sel = null;
      this.sheet.zoom = this.sheet.ts.singleImage ? Math.min(1, 300 / this.sheet.ts.img.naturalWidth) : 1;
      this.#drawSheet();
    });
    byId('sheet-zoom-in').addEventListener('click', () => this.#zoomSheet(2));
    byId('sheet-zoom-out').addEventListener('click', () => this.#zoomSheet(0.5));
    byId('opt-random').addEventListener('change', () => this.#brushFromSheet());
    byId('btn-stamp-from-brush').addEventListener('click', () => this.#createStamp(ed.brush));

    const sheet = byId('sheet');
    sheet.addEventListener('pointerdown', (e) => {
      const c = this.#sheetCell(e);
      if (!c) return;
      sheet.setPointerCapture(e.pointerId);
      this.sheet.dragging = true;
      this.sheet.anchor = c;
      this.sheet.sel = { c0: c.col, r0: c.row, c1: c.col, r1: c.row };
      this.#drawSheet();
    });
    sheet.addEventListener('pointermove', (e) => {
      if (!this.sheet.dragging) return;
      const c = this.#sheetCell(e, true);
      const a = this.sheet.anchor;
      this.sheet.sel = { c0: Math.min(a.col, c.col), r0: Math.min(a.row, c.row), c1: Math.max(a.col, c.col), r1: Math.max(a.row, c.row) };
      this.#drawSheet();
    });
    const end = () => {
      if (!this.sheet.dragging) return;
      this.sheet.dragging = false;
      this.#brushFromSheet();
      if (!['paint', 'rect'].includes(ed.tool)) ed.setTool('paint');
    };
    sheet.addEventListener('pointerup', end);
    sheet.addEventListener('pointercancel', end);

    byId('sel-copy').addEventListener('click', () => ed.copySelection());
    byId('sel-cut').addEventListener('click', () => ed.cutSelection());
    byId('sel-paste').addEventListener('click', () => ed.paste());
    byId('sel-delete').addEventListener('click', () => ed.deleteSelection(byId('sel-all-layers').checked));
    byId('sel-stamp').addEventListener('click', () => {
      if (!ed.selection) return;
      const brush = this.model.captureRegion(ed.activeLayer, ed.selection);
      if (!brush) return alert('A camada ativa está vazia nessa área.');
      this.#createStamp(brush);
    });

    byId('sc-dice').addEventListener('click', () => {
      byId('sc-seed').value = String(Math.floor(Math.random() * 100000));
    });
    byId('sc-apply').addEventListener('click', () => this.#applyScatter());

    byId('lim-draw-allow').addEventListener('click', () => ed.startDraft('allow'));
    byId('lim-draw-block').addEventListener('click', () => ed.startDraft('block'));
    byId('lim-from-sel').addEventListener('click', () => {
      if (!ed.selection) return alert('Selecione uma área no mapa primeiro (ferramenta Selecionar).');
      ed.addRectPolygon('allow', ed.selection);
    });
    byId('lim-default').addEventListener('click', () => ed.addRectPolygon('allow', DEFAULT_PLAYABLE_RECT));
  }

  #onTool() {
    const tool = this.editor.tool;
    for (const btn of document.querySelectorAll('#toolbar [data-tool]')) {
      btn.classList.toggle('active', btn.dataset.tool === tool);
    }
    byId('canvas').dataset.tool = tool;
    byId('hint').textContent = this.editor.hint;
    const tabFor = { paint: 'brush', rect: 'brush', select: 'selection', limit: 'limit' };
    if (tabFor[tool]) this.setTab(tabFor[tool]);
  }

  setTab(name) {
    this.tab = name;
    for (const b of document.querySelectorAll('#tabs [data-tab]')) b.classList.toggle('active', b.dataset.tab === name);
    for (const t of document.querySelectorAll('.tab')) t.hidden = t.dataset.tab !== name;
  }

  #onModelChange(e) {
    this.#updateHistoryButtons();
    if (e.kind === 'tiles') this.#scheduleLayerCounts();
    if (e.kind === 'stamps') this.renderStamps();
    if (e.kind === 'playable') this.renderLimit();
  }

  #updateHistoryButtons() {
    const m = this.model;
    byId('btn-undo').disabled = !m || !m.undoStack.length;
    byId('btn-redo').disabled = !m || !m.redoStack.length;
    byId('btn-save').disabled = !m;
    byId('btn-save').classList.toggle('dirty', !!m?.isDirty);
    document.title = `${m?.isDirty ? '● ' : ''}Editor de Mapa — Hub`;
  }

  // ---------- camadas e info ----------

  renderLayers() {
    if (!this.model) return;
    const list = byId('layer-list');
    list.replaceChildren();
    this.model.layers.forEach((layer, i) => {
      const radio = el('input', { type: 'radio', name: 'active-layer', checked: i === this.editor.activeLayer, title: 'Camada ativa' });
      radio.addEventListener('change', () => this.editor.setActiveLayer(i));
      const vis = el('input', { type: 'checkbox', checked: layer.visible, title: 'Visível' });
      vis.addEventListener('change', () => {
        layer.visible = vis.checked;
        this.view.requestDraw();
      });
      const count = el('span', { className: 'count', textContent: layer.tiles.size.toLocaleString('pt-BR') });
      count.dataset.layer = i;
      const li = el('li', { className: i === this.editor.activeLayer ? 'active' : '' }, radio, vis, el('span', { className: 'name', textContent: layer.name, title: `Camada ${layer.id}` }), count);
      list.append(li);
    });
  }

  #scheduleLayerCounts() {
    if (this.countsPending) return;
    this.countsPending = true;
    requestAnimationFrame(() => {
      this.countsPending = false;
      for (const span of document.querySelectorAll('#layer-list .count')) {
        span.textContent = this.model.layers[span.dataset.layer].tiles.size.toLocaleString('pt-BR');
      }
      this.renderMapInfo();
    });
  }

  renderMapInfo() {
    const m = this.model;
    if (!m) return;
    const b = m.contentBounds();
    const rows = [
      ['Tile', `${m.tileWidth} × ${m.tileHeight} px`],
      ['Extensão', `${b.maxX - b.minX + 1} × ${b.maxY - b.minY + 1} tiles`],
      ['X', `${b.minX} … ${b.maxX}`],
      ['Y', `${b.minY} … ${b.maxY}`],
      ['Estampas', String(m.stamps.length)],
    ];
    const dl = byId('map-info');
    dl.replaceChildren();
    for (const [k, v] of rows) dl.append(el('dt', { textContent: k }), el('dd', { textContent: v }));
  }

  updateCursor(tile) {
    byId('info-zoom').textContent = `${Math.round(this.view.camera.zoom * 100)}%`;
    if (!this.model || !tile) return;
    byId('info-tile').textContent = `${tile.x}, ${tile.y}`;
    const gids = byId('info-gids');
    gids.replaceChildren();
    for (const layer of this.model.layers) {
      const gid = layer.tiles.get(`${tile.x},${tile.y}`);
      if (gid === undefined) continue;
      gids.append(el('li', {}, el('span', { textContent: layer.name }), el('span', { textContent: `${gid} · ${this.model.tilesetFor(gid)?.name ?? '?'}` })));
    }
  }

  // ---------- paleta ----------

  renderPalette() {
    const m = this.model;
    const select = byId('ts-select');
    select.replaceChildren();
    const ordered = [...m.tilesets].sort((a, b) => a.firstgid - b.firstgid).filter((t) => t.img);
    for (const ts of ordered) {
      select.append(el('option', { value: String(ts.firstgid), textContent: `${ts.name} (${ts.img.naturalWidth}×${ts.img.naturalHeight})` }));
    }
    this.sheet.ts = ordered[0] || null;
    this.sheet.sel = null;
    this.sheet.zoom = 1;
    this.#drawSheet();
  }

  #zoomSheet(f) {
    this.sheet.zoom = Math.min(4, Math.max(0.1, this.sheet.zoom * f));
    this.#drawSheet();
  }

  #sheetGeometry() {
    const { ts, zoom } = this.sheet;
    const cellW = (ts.singleImage ? ts.img.naturalWidth : ts.tilewidth) * zoom;
    const cellH = (ts.singleImage ? ts.img.naturalHeight : ts.tileheight) * zoom;
    const cols = ts.singleImage ? 1 : Math.floor(ts.img.naturalWidth / ts.tilewidth);
    const rows = ts.singleImage ? 1 : Math.floor(ts.img.naturalHeight / ts.tileheight);
    return { cellW, cellH, cols, rows };
  }

  #sheetCell(e, clamp = false) {
    const { cellW, cellH, cols, rows } = this.#sheetGeometry();
    const r = byId('sheet').getBoundingClientRect();
    let col = Math.floor((e.clientX - r.left) / cellW);
    let row = Math.floor((e.clientY - r.top) / cellH);
    if (clamp) {
      col = Math.min(cols - 1, Math.max(0, col));
      row = Math.min(rows - 1, Math.max(0, row));
    } else if (col < 0 || row < 0 || col >= cols || row >= rows) {
      return null;
    }
    return { col, row };
  }

  #drawSheet() {
    const { ts, sel, zoom } = this.sheet;
    const canvas = byId('sheet');
    if (!ts) {
      canvas.width = canvas.height = 0;
      return;
    }
    const w = Math.round(ts.img.naturalWidth * zoom);
    const h = Math.round(ts.img.naturalHeight * zoom);
    canvas.width = w;
    canvas.height = h;
    canvas.style.width = `${w}px`;
    canvas.style.height = `${h}px`;
    const c = canvas.getContext('2d');
    c.imageSmoothingEnabled = zoom < 1;
    c.drawImage(ts.img, 0, 0, w, h);
    const { cellW, cellH, cols, rows } = this.#sheetGeometry();
    if (!ts.singleImage && cellW >= 12) {
      c.strokeStyle = 'rgba(255,255,255,0.15)';
      c.beginPath();
      for (let i = 0; i <= cols; i++) {
        c.moveTo(i * cellW + 0.5, 0);
        c.lineTo(i * cellW + 0.5, h);
      }
      for (let j = 0; j <= rows; j++) {
        c.moveTo(0, j * cellH + 0.5);
        c.lineTo(w, j * cellH + 0.5);
      }
      c.stroke();
    }
    if (sel) {
      c.strokeStyle = '#ffd166';
      c.fillStyle = 'rgba(255,209,102,0.25)';
      c.lineWidth = 2;
      const x = sel.c0 * cellW, y = sel.r0 * cellH;
      const sw = (sel.c1 - sel.c0 + 1) * cellW, sh = (sel.r1 - sel.r0 + 1) * cellH;
      c.fillRect(x, y, sw, sh);
      c.strokeRect(x + 1, y + 1, sw - 2, sh - 2);
    }
  }

  #brushFromSheet() {
    const { ts, sel } = this.sheet;
    if (!ts || !sel) return;
    const columns = ts.columns;
    const w = sel.c1 - sel.c0 + 1;
    const h = sel.r1 - sel.r0 + 1;
    const cells = [];
    for (let r = sel.r0; r <= sel.r1; r++) for (let c = sel.c0; c <= sel.c1; c++) cells.push(ts.firstgid + r * columns + c);
    const random = byId('opt-random').checked && cells.length > 1;
    this.editor.setBrush(random ? { w: 1, h: 1, cells, random: true } : { w, h, cells, random: false });
  }

  #updateBrushInfo() {
    const b = this.editor.brush;
    byId('brush-info').textContent = !b ? '' : b.random ? `sorteio de ${b.cells.length} tiles` : `${b.w}×${b.h} tile${b.w * b.h > 1 ? 's' : ''}`;
  }

  // ---------- estampas ----------

  #createStamp(brush) {
    if (!brush) return alert('Escolha tiles na paleta (ou selecione uma área) primeiro.');
    const name = prompt('Nome da estampa:', 'Árvore');
    if (!name) return;
    const group = prompt('Grupo (o espalhar usa todas as estampas de um grupo):', this.lastGroup);
    if (!group) return;
    this.lastGroup = group;
    this.editor.addStamp(brush, name, group);
    this.setTab('stamps');
  }

  #thumbnail(stamp, size = 56) {
    const m = this.model;
    const canvas = el('canvas', { width: size, height: size });
    const c = canvas.getContext('2d');
    const rects = [];
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (let y = 0; y < stamp.h; y++) {
      for (let x = 0; x < stamp.w; x++) {
        const gid = stamp.tiles[y * stamp.w + x];
        const src = gid && m.tileSource(gid);
        if (!src) continue;
        const dx = x * m.tileWidth;
        const dy = y * m.tileHeight + m.tileHeight - src.dh;
        rects.push({ src, dx, dy });
        x0 = Math.min(x0, dx); y0 = Math.min(y0, dy);
        x1 = Math.max(x1, dx + src.dw); y1 = Math.max(y1, dy + src.dh);
      }
    }
    if (!rects.length) return canvas;
    const scale = Math.min(size / (x1 - x0), size / (y1 - y0), 1);
    const ox = (size - (x1 - x0) * scale) / 2;
    const oy = (size - (y1 - y0) * scale) / 2;
    c.imageSmoothingEnabled = scale < 1;
    for (const { src, dx, dy } of rects) {
      c.drawImage(src.img, src.sx, src.sy, src.sw, src.sh, ox + (dx - x0) * scale, oy + (dy - y0) * scale, src.dw * scale, src.dh * scale);
    }
    return canvas;
  }

  renderStamps() {
    const m = this.model;
    const list = byId('stamp-list');
    list.replaceChildren();
    if (!m.stamps.length) list.append(el('li', { className: 'empty', textContent: 'Nenhuma estampa ainda.' }));
    for (const stamp of m.stamps) {
      const use = el('button', { className: 'stamp-use', title: 'Usar como pincel' }, this.#thumbnail(stamp));
      use.addEventListener('click', () => {
        this.editor.setBrush({ w: stamp.w, h: stamp.h, cells: [...stamp.tiles], random: false });
        this.editor.setTool('paint');
      });
      const rename = el('button', { textContent: '✎', title: 'Renomear / mudar grupo' });
      rename.addEventListener('click', () => {
        const name = prompt('Nome da estampa:', stamp.name);
        if (!name) return;
        const group = prompt('Grupo:', stamp.group) || stamp.group;
        m.editStamps((all) => Object.assign(all.find((s) => s.id === stamp.id), { name, group }));
      });
      const del = el('button', { textContent: '✕', title: 'Excluir' });
      del.addEventListener('click', () => m.editStamps((all) => all.splice(all.findIndex((s) => s.id === stamp.id), 1)));
      list.append(
        el('li', {}, use, el('div', { className: 'stamp-meta' }, el('strong', { textContent: stamp.name }), el('small', { textContent: `${stamp.group} · ${stamp.w}×${stamp.h}` })), el('div', { className: 'stamp-actions' }, rename, del)),
      );
    }
    this.#renderScatterGroups();
    this.renderMapInfo();
  }

  // ---------- selecao / espalhar ----------

  #renderSelection() {
    const s = this.editor.selection;
    byId('sel-info').textContent = s ? `Seleção: (${s.x0}, ${s.y0}) → (${s.x1}, ${s.y1}) · ${s.x1 - s.x0 + 1} × ${s.y1 - s.y0 + 1} tiles` : 'Use a ferramenta Selecionar (S) e arraste no mapa.';
    for (const id of ['sel-copy', 'sel-cut', 'sel-delete', 'sel-stamp', 'sc-apply', 'lim-from-sel']) byId(id).disabled = !s;
  }

  #renderScatterGroups() {
    const select = byId('sc-group');
    const current = select.value;
    select.replaceChildren();
    const groups = [...new Set(this.model.stamps.map((s) => s.group))];
    for (const g of groups) select.append(el('option', { value: g, textContent: `${g} (${this.model.stamps.filter((s) => s.group === g).length})` }));
    if (groups.includes(current)) select.value = current;
  }

  renderScatterLayers() {
    if (!this.model) return;
    const select = byId('sc-layer');
    select.replaceChildren();
    this.model.layers.forEach((l, i) => select.append(el('option', { value: String(i), textContent: l.name })));
    select.value = String(this.editor.activeLayer);
  }

  #applyScatter() {
    const result = this.editor.scatter({
      group: byId('sc-group').value,
      li: Number(byId('sc-layer').value),
      density: Number(byId('sc-density').value) || 1,
      gap: Math.max(0, Math.floor(Number(byId('sc-gap').value) || 0)),
      avoidExisting: byId('sc-avoid').checked,
      seed: Math.floor(Number(byId('sc-seed').value) || 0),
    });
    if (result.error) return alert(result.error);
    byId('hint').textContent = `Espalhadas ${result.placed} de ${result.target} estampas pedidas${result.placed < result.target ? ' (falta espaço — diminua o espaço mínimo)' : ''}.`;
  }

  // ---------- limite jogavel ----------

  renderLimit() {
    if (!this.model) return;
    const list = byId('lim-list');
    list.replaceChildren();
    const polys = this.model.playable.polygons;
    if (!polys.length) list.append(el('li', { className: 'empty', textContent: 'Nenhuma área definida — o jogo usa o retângulo padrão.' }));
    polys.forEach((p, i) => {
      const mode = el('select', {}, el('option', { value: 'allow', textContent: 'Permitida' }), el('option', { value: 'block', textContent: 'Bloqueada' }));
      mode.value = p.mode;
      mode.addEventListener('click', (e) => e.stopPropagation());
      mode.addEventListener('change', () => this.model.editPlayable((all) => (all.polygons[i].mode = mode.value)));
      const del = el('button', { textContent: '✕', title: 'Excluir' });
      del.addEventListener('click', (e) => {
        e.stopPropagation();
        this.editor.deletePolygon(p.id);
      });
      const li = el('li', { className: `${p.id === this.editor.selectedPolygonId ? 'active' : ''} ${p.mode}` }, el('span', { className: 'swatch' }), el('span', { className: 'name', textContent: `Área ${i + 1} · ${p.points.length} pontos` }), mode, del);
      li.addEventListener('click', () => this.editor.selectPolygon(p.id));
      list.append(li);
    });
  }
}
