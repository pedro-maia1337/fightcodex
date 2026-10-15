// Ferramentas de edicao: pincel, borracha, retangulo, conta-gotas, selecao
// (copiar/colar/estampas/espalhar) e limite jogavel. Recebe os eventos do
// ponteiro ja convertidos e altera o MapModel; a interface so reage aos
// eventos que o Editor emite (tool, brush, selection, layer, limit, hint).

const TOOL_HINTS = {
  pan: 'Arraste para mover a vista. Roda do mouse: zoom.',
  paint: 'Clique/arraste para pintar na camada ativa. Alt+clique: conta-gotas.',
  erase: 'Clique/arraste para apagar na camada ativa. Shift: apaga em todas as camadas.',
  rect: 'Arraste um retângulo para preencher com o pincel.',
  pick: 'Clique num tile para usá-lo como pincel (troca para a camada dele).',
  select: 'Arraste para selecionar uma área. Ctrl+C / Ctrl+X / Ctrl+V, Del apaga. Esc limpa.',
  limit: 'Limite jogável: veja a aba “Limite” ao lado.',
};

class Editor {
  #handlers = {};

  constructor(view) {
    this.view = view;
    this.model = null;
    this.tool = 'pan';
    this.activeLayer = 0;
    this.brush = null; // { w, h, cells: [gid], random }
    this.clipboard = null;
    this.selection = null;
    this.spaceDown = false;
    this.hoverTile = null;
    this.selectedPolygonId = null;

    this.panning = null;
    this.stroke = null;
    this.rectStart = null;
    this.selStart = null;
    this.vertexDrag = null;
  }

  on(name, fn) {
    (this.#handlers[name] ||= []).push(fn);
  }

  emit(name) {
    for (const fn of this.#handlers[name] || []) fn();
  }

  setModel(model) {
    this.model = model;
    this.activeLayer = Math.min(this.activeLayer, model.layers.length - 1);
    this.selection = null;
    this.selectedPolygonId = null;
    this.view.selection = null;
    this.view.limitUi.selectedId = null;
    this.view.limitUi.draft = null;
    this.#refreshGhost();
    this.emit('layer');
    this.emit('selection');
    this.emit('limit');
  }

  // ---------- estado ----------

  setTool(tool) {
    if (this.tool === 'limit' && tool !== 'limit') this.cancelDraft();
    this.tool = tool;
    this.#refreshGhost();
    this.emit('tool');
    this.emit('hint');
  }

  setBrush(brush) {
    this.brush = brush;
    this.#refreshGhost();
    this.emit('brush');
  }

  setActiveLayer(i) {
    this.activeLayer = i;
    this.#refreshGhost();
    this.emit('layer');
  }

  setSelection(rect) {
    this.selection = rect;
    this.view.selection = rect;
    this.view.requestDraw();
    this.emit('selection');
  }

  get hint() {
    if (this.tool === 'limit' && this.view.limitUi.draft) {
      return 'Clique para adicionar pontos. Enter / duplo clique fecha, Esc cancela, Alt = sem grade.';
    }
    return TOOL_HINTS[this.tool] || '';
  }

  // ---------- ponteiro ----------

  #tileAt(sx, sy) {
    const w = this.view.screenToWorld(sx, sy);
    return { ...this.view.worldToTile(w.x, w.y), wx: w.x, wy: w.y };
  }

  pointerDown(ev, sx, sy) {
    if (!this.model) return;
    if (ev.button === 1 || this.spaceDown || this.tool === 'pan') {
      this.panning = { x: ev.clientX, y: ev.clientY };
      return;
    }
    if (ev.button !== 0) return;
    const t = this.#tileAt(sx, sy);

    switch (this.tool) {
      case 'paint':
        if (ev.altKey) return this.#pick(t);
        this.model.beginGroup();
        this.stroke = { last: t };
        this.#paintAt(t.x, t.y);
        break;
      case 'erase':
        this.model.beginGroup();
        this.stroke = { last: t, all: ev.shiftKey };
        this.#eraseAt(t.x, t.y, ev.shiftKey);
        break;
      case 'rect':
        this.rectStart = t;
        this.view.dragRect = { x0: t.x, y0: t.y, x1: t.x, y1: t.y };
        break;
      case 'pick':
        this.#pick(t);
        break;
      case 'select':
        this.selStart = t;
        this.setSelection({ x0: t.x, y0: t.y, x1: t.x, y1: t.y });
        break;
      case 'limit':
        this.#limitDown(ev, sx, sy);
        break;
    }
  }

  pointerMove(ev, sx, sy) {
    if (!this.model) return;
    if (this.panning) {
      this.view.panBy(ev.clientX - this.panning.x, ev.clientY - this.panning.y);
      this.panning = { x: ev.clientX, y: ev.clientY };
      return;
    }
    const t = this.#tileAt(sx, sy);
    this.hoverTile = t;

    if (this.stroke) {
      for (const p of lineBetween(this.stroke.last, t)) {
        if (this.tool === 'paint') this.#paintAt(p.x, p.y);
        else this.#eraseAt(p.x, p.y, this.stroke.all);
      }
      this.stroke.last = t;
    } else if (this.rectStart) {
      this.view.dragRect = normRect(this.rectStart, t);
      this.view.requestDraw();
    } else if (this.selStart) {
      this.setSelection(normRect(this.selStart, t));
    } else if (this.tool === 'limit') {
      this.#limitMove(ev, sx, sy);
    }
    this.#refreshGhost();
  }

  pointerUp(ev) {
    if (this.panning) {
      this.panning = null;
      return;
    }
    if (this.stroke) {
      this.model.endGroup();
      this.stroke = null;
    }
    if (this.rectStart) {
      const r = this.view.dragRect;
      this.rectStart = null;
      this.view.dragRect = null;
      if (r) this.#fillRect(r);
      this.view.requestDraw();
    }
    if (this.selStart) this.selStart = null;
    if (this.vertexDrag) this.#limitUp();
  }

  pointerLeave() {
    this.hoverTile = null;
    this.#refreshGhost();
  }

  doubleClick(ev, sx, sy) {
    if (this.tool !== 'limit') return;
    if (this.view.limitUi.draft) {
      this.closeDraft();
      return;
    }
    this.#insertVertex(sx, sy, ev.altKey);
  }

  // ---------- pincel ----------

  #brushCellsAt(x, y) {
    const b = this.brush;
    if (!b) return [];
    if (b.random) {
      const gid = b.cells[Math.floor(Math.random() * b.cells.length)];
      return [{ x, y, gid }];
    }
    const out = [];
    for (let dy = 0; dy < b.h; dy++) {
      for (let dx = 0; dx < b.w; dx++) {
        const gid = b.cells[dy * b.w + dx];
        if (gid) out.push({ x: x + dx, y: y + dy, gid });
      }
    }
    return out;
  }

  #paintAt(x, y) {
    const cells = this.#brushCellsAt(x, y);
    this.model.edit(cells.map((c) => ({ li: this.activeLayer, x: c.x, y: c.y, gid: c.gid })));
  }

  #eraseAt(x, y, allLayers) {
    const changes = [];
    this.model.layers.forEach((_, li) => {
      if (allLayers || li === this.activeLayer) changes.push({ li, x, y, gid: 0 });
    });
    this.model.edit(changes);
  }

  #fillRect(r) {
    if (!this.brush) return;
    const b = this.brush;
    const changes = [];
    for (let y = r.y0; y <= r.y1; y++) {
      for (let x = r.x0; x <= r.x1; x++) {
        const gid = b.random ? b.cells[Math.floor(Math.random() * b.cells.length)] : b.cells[((y - r.y0) % b.h) * b.w + ((x - r.x0) % b.w)];
        if (gid) changes.push({ li: this.activeLayer, x, y, gid });
      }
    }
    this.model.beginGroup();
    this.model.edit(changes);
    this.model.endGroup();
  }

  #pick(t) {
    const hit = this.model.topTileAt(t.x, t.y);
    if (!hit) return;
    this.activeLayer = hit.li;
    this.emit('layer');
    this.setBrush({ w: 1, h: 1, cells: [hit.gid], random: false });
    this.setTool('paint');
  }

  #refreshGhost() {
    const view = this.view;
    view.ghost = null;
    const t = this.hoverTile;
    if (t && this.model) {
      if (this.tool === 'erase') {
        view.ghost = { li: this.activeLayer, cells: [], rect: { x: t.x, y: t.y, w: 1, h: 1 } };
      } else if ((this.tool === 'paint' || this.tool === 'rect') && this.brush) {
        const cells = this.#brushCellsAt(t.x, t.y);
        const b = this.brush;
        view.ghost = { li: this.activeLayer, cells, rect: { x: t.x, y: t.y, w: b.random ? 1 : b.w, h: b.random ? 1 : b.h } };
      }
    }
    view.requestDraw();
  }

  // ---------- selecao ----------

  #selectionLayers() {
    return this.model.layers.map((_, i) => i);
  }

  copySelection() {
    if (!this.selection) return false;
    const brush = this.model.captureRegion(this.activeLayer, this.selection);
    if (!brush) return false;
    this.clipboard = { ...brush, random: false };
    return true;
  }

  cutSelection() {
    if (!this.copySelection()) return;
    this.#deleteRect(this.selection, false);
  }

  paste() {
    if (!this.clipboard) return;
    this.setBrush({ ...this.clipboard });
    this.setTool('paint');
  }

  deleteSelection(allLayers) {
    if (this.selection) this.#deleteRect(this.selection, allLayers);
  }

  #deleteRect(r, allLayers) {
    const changes = [];
    for (const li of this.#selectionLayers()) {
      if (!allLayers && li !== this.activeLayer) continue;
      for (let y = r.y0; y <= r.y1; y++) {
        for (let x = r.x0; x <= r.x1; x++) changes.push({ li, x, y, gid: 0 });
      }
    }
    this.model.beginGroup();
    this.model.edit(changes);
    this.model.endGroup();
  }

  // Estampa a partir da selecao (camada ativa) ou de um brush qualquer.
  addStamp(brush, name, group) {
    if (!brush) return false;
    const id = `s${Date.now().toString(36)}${Math.floor(Math.random() * 1e4).toString(36)}`;
    const cells = brush.random ? [brush.cells[0]] : brush.cells;
    this.model.editStamps((stamps) =>
      stamps.push({ id, name, group, w: brush.random ? 1 : brush.w, h: brush.random ? 1 : brush.h, tiles: [...cells] }),
    );
    return true;
  }

  scatter(options) {
    if (!this.selection) return { error: 'Selecione uma área no mapa primeiro (ferramenta Selecionar).' };
    const stamps = this.model.stamps.filter((s) => s.group === options.group);
    if (!stamps.length) return { error: 'Esse grupo não tem estampas.' };
    const { changes, placed, target } = scatterStamps(this.model, this.selection, stamps, options);
    this.model.beginGroup();
    this.model.edit(changes);
    this.model.endGroup();
    return { placed, target };
  }

  // ---------- limite jogavel ----------

  #snap(wx, wy, fine) {
    const step = fine ? 0.125 : 1;
    const tx = wx / this.model.tileWidth;
    const ty = wy / this.model.tileHeight;
    return [Math.round(tx / step) * step, Math.round(ty / step) * step];
  }

  startDraft(mode) {
    this.setTool('limit');
    this.view.limitUi.draft = { mode, points: [], cursor: null };
    this.emit('hint');
    this.view.requestDraw();
  }

  cancelDraft() {
    if (!this.view.limitUi.draft) return;
    this.view.limitUi.draft = null;
    this.emit('hint');
    this.view.requestDraw();
  }

  closeDraft() {
    const d = this.view.limitUi.draft;
    if (!d) return;
    if (d.points.length >= 3) {
      const id = `p${Date.now().toString(36)}`;
      this.model.editPlayable((p) => p.polygons.push({ id, mode: d.mode, points: d.points }));
      this.selectPolygon(id);
    }
    this.view.limitUi.draft = null;
    this.emit('hint');
    this.emit('limit');
    this.view.requestDraw();
  }

  selectPolygon(id) {
    this.selectedPolygonId = id;
    this.view.limitUi.selectedId = id;
    this.emit('limit');
    this.view.requestDraw();
  }

  deletePolygon(id) {
    this.model.editPlayable((p) => (p.polygons = p.polygons.filter((x) => x.id !== id)));
    if (this.selectedPolygonId === id) this.selectPolygon(null);
    this.emit('limit');
  }

  addRectPolygon(mode, rect) {
    const id = `p${Date.now().toString(36)}`;
    const points = [
      [rect.x0, rect.y0],
      [rect.x1 + 1, rect.y0],
      [rect.x1 + 1, rect.y1 + 1],
      [rect.x0, rect.y1 + 1],
    ];
    this.model.editPlayable((p) => p.polygons.push({ id, mode, points }));
    this.selectPolygon(id);
  }

  #vertexHit(sx, sy) {
    const poly = this.#selectedPolygon();
    if (!poly) return -1;
    const m = this.model;
    const cam = this.view.camera;
    const r = 9;
    for (let i = 0; i < poly.points.length; i++) {
      const px = (poly.points[i][0] * m.tileWidth - cam.x) * cam.zoom;
      const py = (poly.points[i][1] * m.tileHeight - cam.y) * cam.zoom;
      if (Math.abs(px - sx) <= r && Math.abs(py - sy) <= r) return i;
    }
    return -1;
  }

  #selectedPolygon() {
    return this.model.playable.polygons.find((p) => p.id === this.selectedPolygonId) || null;
  }

  #limitDown(ev, sx, sy) {
    const w = this.view.screenToWorld(sx, sy);
    const draft = this.view.limitUi.draft;
    const pt = this.#snap(w.x, w.y, ev.altKey);

    if (draft) {
      const first = draft.points[0];
      const cam = this.view.camera;
      if (first && draft.points.length >= 3) {
        const fx = (first[0] * this.model.tileWidth - cam.x) * cam.zoom;
        const fy = (first[1] * this.model.tileHeight - cam.y) * cam.zoom;
        if (Math.hypot(fx - sx, fy - sy) < 10) return this.closeDraft();
      }
      const last = draft.points[draft.points.length - 1];
      if (!last || last[0] !== pt[0] || last[1] !== pt[1]) draft.points.push(pt);
      this.view.requestDraw();
      return;
    }

    const vi = this.#vertexHit(sx, sy);
    const poly = this.#selectedPolygon();
    if (vi >= 0 && poly) {
      if (ev.shiftKey) {
        if (poly.points.length > 3) {
          this.model.editPlayable((p) => p.polygons.find((x) => x.id === poly.id).points.splice(vi, 1));
          this.emit('limit');
        }
        return;
      }
      this.vertexDrag = { id: poly.id, index: vi, original: structuredClone(poly.points), moved: false };
      return;
    }

    // Seleciona o poligono sob o cursor (o ultimo desenhado fica por cima).
    const tx = w.x / this.model.tileWidth;
    const ty = w.y / this.model.tileHeight;
    const hit = [...this.model.playable.polygons].reverse().find((p) => pointInPolygon(tx, ty, p.points));
    this.selectPolygon(hit ? hit.id : null);
  }

  #limitMove(ev, sx, sy) {
    const w = this.view.screenToWorld(sx, sy);
    const ui = this.view.limitUi;
    if (this.vertexDrag) {
      const poly = this.model.playable.polygons.find((p) => p.id === this.vertexDrag.id);
      poly.points[this.vertexDrag.index] = this.#snap(w.x, w.y, ev.altKey);
      this.vertexDrag.moved = true;
      this.view.requestDraw();
    } else if (ui.draft) {
      ui.draft.cursor = this.#snap(w.x, w.y, ev.altKey);
      this.view.requestDraw();
    } else {
      const hv = this.#vertexHit(sx, sy);
      const next = hv >= 0 ? hv : null;
      if (next !== ui.hoverVertex) {
        ui.hoverVertex = next;
        this.view.requestDraw();
      }
    }
  }

  #limitUp() {
    const drag = this.vertexDrag;
    this.vertexDrag = null;
    if (!drag.moved) return;
    const poly = this.model.playable.polygons.find((p) => p.id === drag.id);
    const finalPoints = structuredClone(poly.points);
    poly.points = drag.original; // volta ao original para o historico guardar antes/depois
    this.model.editPlayable((p) => (p.polygons.find((x) => x.id === drag.id).points = finalPoints));
    this.emit('limit');
  }

  #insertVertex(sx, sy, fine) {
    const poly = this.#selectedPolygon();
    if (!poly) return;
    const m = this.model;
    const cam = this.view.camera;
    const toScreen = ([x, y]) => [(x * m.tileWidth - cam.x) * cam.zoom, (y * m.tileHeight - cam.y) * cam.zoom];
    for (let i = 0; i < poly.points.length; i++) {
      const a = toScreen(poly.points[i]);
      const b = toScreen(poly.points[(i + 1) % poly.points.length]);
      if (distToSegment(sx, sy, a, b) <= 8) {
        const w = this.view.screenToWorld(sx, sy);
        const pt = this.#snap(w.x, w.y, fine);
        m.editPlayable((p) => p.polygons.find((x) => x.id === poly.id).points.splice(i + 1, 0, pt));
        this.emit('limit');
        return;
      }
    }
  }

  // ---------- teclado ----------

  // Devolve true se tratou a tecla.
  keyDown(e) {
    const key = e.key.toLowerCase();
    const ctrl = e.ctrlKey || e.metaKey;
    if (!this.model) return false;

    if (ctrl) {
      if (key === 'z') return e.shiftKey ? this.model.redo() || true : this.model.undo() || true;
      if (key === 'y') return this.model.redo() || true;
      if (key === 'c') return this.copySelection() || true;
      if (key === 'x') return this.cutSelection() || true;
      if (key === 'v') return this.paste() || true;
      return false;
    }

    if (key === ' ') {
      this.spaceDown = true;
      return true;
    }
    if (key === 'escape') {
      if (this.view.limitUi.draft) this.cancelDraft();
      else if (this.selection) this.setSelection(null);
      return true;
    }
    if (key === 'enter' && this.view.limitUi.draft) {
      this.closeDraft();
      return true;
    }
    if (key === 'delete' || key === 'backspace') {
      if (this.tool === 'limit' && this.selectedPolygonId && !this.view.limitUi.draft) {
        this.deletePolygon(this.selectedPolygonId);
        return true;
      }
      if (this.selection) {
        this.deleteSelection(e.shiftKey);
        return true;
      }
    }
    const tools = { h: 'pan', b: 'paint', e: 'erase', r: 'rect', i: 'pick', s: 'select', l: 'limit' };
    if (tools[key]) {
      this.setTool(tools[key]);
      return true;
    }
    return false;
  }

  keyUp(e) {
    if (e.key === ' ') this.spaceDown = false;
  }
}

// ---------- utilidades ----------

function normRect(a, b) {
  return { x0: Math.min(a.x, b.x), y0: Math.min(a.y, b.y), x1: Math.max(a.x, b.x), y1: Math.max(a.y, b.y) };
}

// Tiles entre dois pontos (Bresenham), sem repetir o ponto inicial.
function lineBetween(a, b) {
  const out = [];
  let x = a.x, y = a.y;
  const dx = Math.abs(b.x - x), dy = -Math.abs(b.y - y);
  const sx = x < b.x ? 1 : -1, sy = y < b.y ? 1 : -1;
  let err = dx + dy;
  while (x !== b.x || y !== b.y) {
    const e2 = 2 * err;
    if (e2 >= dy) { err += dy; x += sx; }
    if (e2 <= dx) { err += dx; y += sy; }
    out.push({ x, y });
  }
  return out;
}

function distToSegment(px, py, a, b) {
  const dx = b[0] - a[0], dy = b[1] - a[1];
  const len2 = dx * dx + dy * dy;
  const t = len2 ? Math.max(0, Math.min(1, ((px - a[0]) * dx + (py - a[1]) * dy) / len2)) : 0;
  return Math.hypot(px - (a[0] + t * dx), py - (a[1] + t * dy));
}
