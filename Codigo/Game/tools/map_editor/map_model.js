// Modelo de dados do mapa: le/grava o map_data.json do jogo, guarda os tiles,
// o limite jogavel e as estampas, e mantem o historico (desfazer/refazer).
// Nao sabe nada de canvas nem de interface.

const CHUNK_TILES = 16;
const MAX_HISTORY = 300;

const posKey = (x, y) => `${x},${y}`;
const chunkOf = (v) => Math.floor(v / CHUNK_TILES);

// Ponto dentro de poligono (ray casting). Mesma regra usada pelo jogo.
function pointInPolygon(x, y, pts) {
  let inside = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [xi, yi] = pts[i];
    const [xj, yj] = pts[j];
    if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}

class MapModel {
  #listeners = new Set();
  #group = null;
  #boundsCache = null;

  constructor(json) {
    this.tileWidth = json.map.tilewidth;
    this.tileHeight = json.map.tileheight;
    this.raw = { map: json.map, tilesets: json.tilesets };

    // Do maior firstgid para o menor: o primeiro que couber e o tileset do gid.
    this.tilesets = json.tilesets
      .map((t) => ({
        ...t,
        img: null,
        singleImage: t.tilecount === 1 && t.columns === 1,
        // Tiles maiores que a grade (predios) nao vao para o cache de chunks.
        big: t.tilewidth !== this.tileWidth || t.tileheight !== this.tileHeight,
      }))
      .sort((a, b) => b.firstgid - a.firstgid);

    this.layers = json.layers.map((l, index) => this.#buildLayer(l, index));

    // Limite jogavel: poligonos em unidades de tile. mode: 'allow' | 'block'.
    this.playable = { polygons: (json.playable?.polygons ?? []).map((p) => structuredClone(p)) };
    this.stamps = (json.editor?.stamps ?? []).map((s) => structuredClone(s));

    this.undoStack = [];
    this.redoStack = [];
    this.revision = 0;
    this.savedRevision = 0;
  }

  #buildLayer(l, index) {
    const layer = {
      index,
      id: l.id,
      name: l.name,
      offsetx: l.offsetx || 0,
      offsety: l.offsety || 0,
      visible: true,
      tiles: new Map(), // "x,y" -> gid (a ordem de insercao e a ordem de desenho)
      bigKeys: new Set(), // subconjunto de tiles que sao imagens grandes
      chunkCounts: new Map(), // "cx,cy" -> quantidade de tiles normais
    };
    for (const [x, y, gid] of l.tiles) this.#put(layer, x, y, gid);
    return layer;
  }

  // ---------- consulta ----------

  tilesetFor(gid) {
    return this.tilesets.find((t) => gid >= t.firstgid) || null;
  }

  get isDirty() {
    return this.revision !== this.savedRevision;
  }

  markSaved() {
    this.savedRevision = this.revision;
    this.#emit({ kind: 'saved' });
  }

  getTile(li, x, y) {
    return this.layers[li].tiles.get(posKey(x, y)) || 0;
  }

  // Tile mais alto (ultima camada visivel) na posicao, ou null.
  topTileAt(x, y) {
    for (let i = this.layers.length - 1; i >= 0; i--) {
      const layer = this.layers[i];
      if (!layer.visible) continue;
      const gid = layer.tiles.get(posKey(x, y));
      if (gid) return { li: i, gid };
    }
    return null;
  }

  contentBounds() {
    if (this.#boundsCache?.rev === this.revision) return this.#boundsCache.value;
    let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    for (const layer of this.layers) {
      for (const key of layer.tiles.keys()) {
        const [x, y] = key.split(',').map(Number);
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    if (minX === Infinity) minX = minY = maxX = maxY = 0;
    const value = { minX, minY, maxX, maxY };
    this.#boundsCache = { rev: this.revision, value };
    return value;
  }

  // Origem/tamanho de um tile na imagem do tileset (para paleta e miniaturas).
  tileSource(gid) {
    const ts = this.tilesetFor(gid);
    if (!ts || !ts.img) return null;
    const local = gid - ts.firstgid;
    const col = local % ts.columns;
    const row = Math.floor(local / ts.columns);
    return {
      tileset: ts,
      img: ts.img,
      sx: ts.singleImage ? 0 : col * ts.tilewidth,
      sy: ts.singleImage ? 0 : row * ts.tileheight,
      sw: ts.singleImage ? ts.img.naturalWidth : ts.tilewidth,
      sh: ts.singleImage ? ts.img.naturalHeight : ts.tileheight,
      dw: ts.tilewidth,
      dh: ts.tileheight,
    };
  }

  // Retangulo (em pixels do mundo) onde o tile e desenhado.
  // Mesma regra do jogo (lib/hub/hub_game.dart, _drawTile): ancorado embaixo-esquerda.
  tileDrawInfo(layer, x, y, gid) {
    const src = this.tileSource(gid);
    if (!src) return null;
    return {
      ...src,
      dx: x * this.tileWidth + layer.offsetx,
      dy: y * this.tileHeight + this.tileHeight - src.dh + layer.offsety,
    };
  }

  // Captura um retangulo de tiles de uma camada como brush {w,h,cells} (0 = vazio),
  // reduzido ao menor retangulo que contem tiles. null se estiver vazio.
  captureRegion(li, rect) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (let y = rect.y0; y <= rect.y1; y++) {
      for (let x = rect.x0; x <= rect.x1; x++) {
        if (!this.getTile(li, x, y)) continue;
        x0 = Math.min(x0, x); x1 = Math.max(x1, x);
        y0 = Math.min(y0, y); y1 = Math.max(y1, y);
      }
    }
    if (x0 === Infinity) return null;
    const cells = [];
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) cells.push(this.getTile(li, x, y));
    return { w: x1 - x0 + 1, h: y1 - y0 + 1, cells };
  }

  // ---------- eventos ----------

  onChange(fn) {
    this.#listeners.add(fn);
    return () => this.#listeners.delete(fn);
  }

  #emit(event) {
    for (const fn of this.#listeners) fn(event);
  }

  // ---------- edicao de tiles ----------

  // Escreve um tile sem historico/eventos. Devolve o gid anterior (0 = vazio).
  #put(layer, x, y, gid) {
    const key = posKey(x, y);
    const old = layer.tiles.get(key) || 0;
    if (old === gid) return old;
    const ck = posKey(chunkOf(x), chunkOf(y));
    if (old) {
      if (this.tilesetFor(old)?.big) layer.bigKeys.delete(key);
      else layer.chunkCounts.set(ck, (layer.chunkCounts.get(ck) || 1) - 1);
    }
    if (gid) {
      // set() em chave existente mantem a posicao (ordem de desenho); delete+set nao.
      layer.tiles.set(key, gid);
      if (this.tilesetFor(gid)?.big) layer.bigKeys.add(key);
      else layer.chunkCounts.set(ck, (layer.chunkCounts.get(ck) || 0) + 1);
    } else {
      layer.tiles.delete(key);
    }
    return old;
  }

  #push(entry) {
    if (this.#group) {
      this.#group.entries.push(entry);
      return;
    }
    this.undoStack.push(entry);
    if (this.undoStack.length > MAX_HISTORY) this.undoStack.shift();
    this.redoStack.length = 0;
  }

  // Agrupa varias edicoes (um tracado de pincel, um espalhar) num unico "desfazer".
  beginGroup() {
    this.#group = { entries: [] };
  }

  endGroup() {
    const group = this.#group;
    this.#group = null;
    if (!group || !group.entries.length) return;
    this.#push({
      undo: () => [...group.entries].reverse().forEach((e) => e.undo()),
      redo: () => group.entries.forEach((e) => e.redo()),
    });
  }

  // changes: [{ li, x, y, gid }] (gid 0 apaga). Devolve quantos tiles mudaram.
  edit(changes) {
    const applied = [];
    const dirty = new Set();
    for (const { li, x, y, gid } of changes) {
      const old = this.#put(this.layers[li], x, y, gid);
      if (old === gid) continue;
      applied.push({ li, x, y, old, gid });
      dirty.add(`${li}|${chunkOf(x)}|${chunkOf(y)}`);
    }
    if (!applied.length) return 0;
    this.revision++;
    const apply = (list, useOld) => {
      const chunks = new Set();
      for (const c of list) {
        this.#put(this.layers[c.li], c.x, c.y, useOld ? c.old : c.gid);
        chunks.add(`${c.li}|${chunkOf(c.x)}|${chunkOf(c.y)}`);
      }
      this.revision++;
      this.#emit({ kind: 'tiles', chunks });
    };
    this.#push({
      undo: () => apply([...applied].reverse(), true),
      redo: () => apply(applied, false),
    });
    this.#emit({ kind: 'tiles', chunks: dirty });
    return applied.length;
  }

  // ---------- limite jogavel e estampas (tambem com historico) ----------

  // Aplica uma mudanca em `playable`/`stamps` guardando antes/depois para desfazer.
  #snapshotEdit(field, mutate) {
    const before = structuredClone(this[field]);
    mutate(this[field]);
    const after = structuredClone(this[field]);
    this.revision++;
    const set = (value) => {
      this[field] = structuredClone(value);
      this.revision++;
      this.#emit({ kind: field });
    };
    this.#push({ undo: () => set(before), redo: () => set(after) });
    this.#emit({ kind: field });
  }

  editPlayable(mutate) {
    this.#snapshotEdit('playable', mutate);
  }

  editStamps(mutate) {
    this.#snapshotEdit('stamps', mutate);
  }

  undo() {
    const entry = this.undoStack.pop();
    if (!entry) return false;
    entry.undo();
    this.redoStack.push(entry);
    return true;
  }

  redo() {
    const entry = this.redoStack.pop();
    if (!entry) return false;
    entry.redo();
    this.undoStack.push(entry);
    return true;
  }

  // ---------- serializacao ----------

  toJSON() {
    return {
      map: this.raw.map,
      tilesets: this.raw.tilesets,
      layers: this.layers.map((l) => ({
        id: l.id,
        name: l.name,
        offsetx: l.offsetx,
        offsety: l.offsety,
        tiles: [...l.tiles].map(([key, gid]) => {
          const [x, y] = key.split(',');
          return [Number(x), Number(y), gid];
        }),
      })),
      playable: this.playable,
      editor: { stamps: this.stamps },
    };
  }

  // ---------- imagens ----------

  // Carrega as imagens dos tilesets (poucas por vez, para nao sobrecarregar
  // servidores simples como o `python -m http.server`). Devolve os caminhos que falharam.
  async loadImages(baseUrl, concurrency = 4) {
    const paths = [...new Set(this.tilesets.map((t) => t.image))];
    const loaded = new Map();
    let next = 0;
    const worker = async () => {
      while (next < paths.length) {
        const path = paths[next++];
        loaded.set(path, await loadImageWithRetry(new URL(encodeURI(path), baseUrl).href));
      }
    };
    await Promise.all(Array.from({ length: Math.min(concurrency, paths.length) }, worker));
    for (const ts of this.tilesets) ts.img = loaded.get(ts.image);
    return paths.filter((p) => !loaded.get(p));
  }
}

// O navegador pode recusar algumas imagens quando muitas grandes carregam ao
// mesmo tempo; tentar de novo resolve.
async function loadImageWithRetry(url, attempts = 4) {
  for (let i = 0; i < attempts; i++) {
    const img = await new Promise((resolve) => {
      const el = new Image();
      el.onload = () => resolve(el);
      el.onerror = () => resolve(null);
      el.src = i === 0 ? url : `${url}${url.includes('?') ? '&' : '?'}retry=${i}`;
    });
    if (img) return img;
    await new Promise((r) => setTimeout(r, 300 * (i + 1)));
  }
  return null;
}
