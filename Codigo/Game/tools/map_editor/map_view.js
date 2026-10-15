// Desenho do mapa num canvas: camera (pan/zoom), cache de chunks por nivel de
// detalhe e as camadas de interface (grade, selecao, pincel, limite jogavel).

const MIN_ZOOM = 0.03;
const MAX_ZOOM = 8;

class MapView {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.model = null;
    this.camera = { x: 0, y: 0, zoom: 1 }; // x,y = ponto do mundo no canto superior esquerdo
    this.options = { grid: true, origin: true, bounds: true };

    // Estado de interface que o editor preenche e a view apenas desenha.
    this.selection = null; // { x0, y0, x1, y1 } em tiles (inclusivo)
    this.ghost = null; // { li, cells: [{ x, y, gid }], rect: { x, y, w, h } }
    this.dragRect = null; // retangulo de arraste do pincel "retangulo"
    this.limitUi = { selectedId: null, draft: null, hoverVertex: null }; // draft: { mode, points, cursor }

    this.dpr = 1;
    this.cssW = 0;
    this.cssH = 0;
    this.cache = new Map();
    this.cacheLod = 1;
    this.pending = false;
  }

  setModel(model) {
    this.model = model;
    this.cache.clear();
    model.onChange((e) => {
      if (e.kind === 'tiles') for (const key of e.chunks) this.cache.delete(key);
      this.requestDraw();
    });
  }

  resize() {
    const r = this.canvas.getBoundingClientRect();
    this.dpr = window.devicePixelRatio || 1;
    this.cssW = r.width;
    this.cssH = r.height;
    this.canvas.width = Math.max(1, Math.round(r.width * this.dpr));
    this.canvas.height = Math.max(1, Math.round(r.height * this.dpr));
    this.requestDraw();
  }

  screenToWorld(sx, sy) {
    return { x: this.camera.x + sx / this.camera.zoom, y: this.camera.y + sy / this.camera.zoom };
  }

  worldToTile(wx, wy) {
    return { x: Math.floor(wx / this.model.tileWidth), y: Math.floor(wy / this.model.tileHeight) };
  }

  panBy(dxScreen, dyScreen) {
    this.camera.x -= dxScreen / this.camera.zoom;
    this.camera.y -= dyScreen / this.camera.zoom;
    this.requestDraw();
  }

  zoomAt(sx, sy, factor) {
    const before = this.screenToWorld(sx, sy);
    this.camera.zoom = Math.min(MAX_ZOOM, Math.max(MIN_ZOOM, this.camera.zoom * factor));
    this.camera.x = before.x - sx / this.camera.zoom;
    this.camera.y = before.y - sy / this.camera.zoom;
    this.requestDraw();
  }

  fit() {
    if (!this.model) return;
    const m = this.model;
    const b = m.contentBounds();
    const w = (b.maxX - b.minX + 1) * m.tileWidth;
    const h = (b.maxY - b.minY + 1) * m.tileHeight;
    const zoom = Math.min(this.cssW / w, this.cssH / h) * 0.95;
    this.camera.zoom = Math.min(MAX_ZOOM, Math.max(MIN_ZOOM, zoom));
    this.camera.x = b.minX * m.tileWidth - (this.cssW / this.camera.zoom - w) / 2;
    this.camera.y = b.minY * m.tileHeight - (this.cssH / this.camera.zoom - h) / 2;
    this.requestDraw();
  }

  centerOn(tileX, tileY, zoom) {
    if (zoom) this.camera.zoom = zoom;
    const m = this.model;
    this.camera.x = (tileX + 0.5) * m.tileWidth - this.cssW / this.camera.zoom / 2;
    this.camera.y = (tileY + 0.5) * m.tileHeight - this.cssH / this.camera.zoom / 2;
    this.requestDraw();
  }

  requestDraw() {
    if (this.pending) return;
    this.pending = true;
    requestAnimationFrame(() => {
      this.pending = false;
      this.draw();
    });
  }

  // Nivel de detalhe dos chunks: menor potencia de 2 (1, 1/2, 1/4...) >= zoom.
  #lod() {
    const z = this.camera.zoom;
    if (z >= 1) return 1;
    return Math.max(1 / 16, 2 ** Math.ceil(Math.log2(z)));
  }

  #chunkCanvas(layer, cx, cy, lod) {
    const key = `${layer.index}|${cx}|${cy}`;
    const cached = this.cache.get(key);
    if (cached !== undefined) return cached;

    if (!layer.chunkCounts.get(`${cx},${cy}`)) {
      this.cache.set(key, null);
      return null;
    }
    const m = this.model;
    const size = Math.ceil(CHUNK_TILES * m.tileWidth * lod);
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = size;
    const c = canvas.getContext('2d');
    c.imageSmoothingEnabled = lod < 1;
    for (let ty = 0; ty < CHUNK_TILES; ty++) {
      for (let tx = 0; tx < CHUNK_TILES; tx++) {
        const x = cx * CHUNK_TILES + tx;
        const y = cy * CHUNK_TILES + ty;
        const gid = layer.tiles.get(`${x},${y}`);
        if (!gid || layer.bigKeys.has(`${x},${y}`)) continue;
        const d = m.tileSource(gid);
        if (!d) continue;
        c.drawImage(d.img, d.sx, d.sy, d.sw, d.sh, tx * m.tileWidth * lod, ty * m.tileHeight * lod, Math.ceil(d.dw * lod), Math.ceil(d.dh * lod));
      }
    }
    this.cache.set(key, canvas);
    return canvas;
  }

  draw() {
    const { ctx, canvas, model: m, camera: cam } = this;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    if (!m) return;

    const lod = this.#lod();
    if (lod !== this.cacheLod) {
      this.cache.clear();
      this.cacheLod = lod;
    }

    const s = cam.zoom * this.dpr;
    ctx.setTransform(s, 0, 0, s, -cam.x * s, -cam.y * s);
    ctx.imageSmoothingEnabled = cam.zoom < 1;

    const viewL = cam.x;
    const viewT = cam.y;
    const viewR = cam.x + this.cssW / cam.zoom;
    const viewB = cam.y + this.cssH / cam.zoom;
    const chunkPx = CHUNK_TILES * m.tileWidth;

    for (const layer of m.layers) {
      if (!layer.visible) continue;

      const cx0 = Math.floor((viewL - layer.offsetx) / chunkPx);
      const cx1 = Math.floor((viewR - layer.offsetx) / chunkPx);
      const cy0 = Math.floor((viewT - layer.offsety) / chunkPx);
      const cy1 = Math.floor((viewB - layer.offsety) / chunkPx);
      for (let cx = cx0; cx <= cx1; cx++) {
        for (let cy = cy0; cy <= cy1; cy++) {
          const chunk = this.#chunkCanvas(layer, cx, cy, lod);
          if (chunk) ctx.drawImage(chunk, cx * chunkPx + layer.offsetx, cy * chunkPx + layer.offsety, chunkPx, chunkPx);
        }
      }

      for (const key of layer.bigKeys) {
        const [x, y] = key.split(',').map(Number);
        const d = m.tileDrawInfo(layer, x, y, layer.tiles.get(key));
        if (!d || d.dx > viewR || d.dy > viewB || d.dx + d.dw < viewL || d.dy + d.dh < viewT) continue;
        ctx.drawImage(d.img, d.sx, d.sy, d.sw, d.sh, d.dx, d.dy, d.dw, d.dh);
      }
    }

    this.#drawGrid(viewL, viewT, viewR, viewB);
    if (this.options.bounds) this.#drawPlayable(viewL, viewT, viewR, viewB);
    this.#drawGhost();
    this.#drawTileRect(this.selection, '#5b9dff', true);
    this.#drawTileRect(this.dragRect, '#ffd166', false);
    if (this.options.origin) this.#drawOrigin();
  }

  #drawGrid(viewL, viewT, viewR, viewB) {
    if (!this.options.grid || this.camera.zoom < 0.15) return;
    const { ctx, model: m, camera: cam } = this;
    const tw = m.tileWidth;
    const th = m.tileHeight;
    const fine = cam.zoom >= 0.6;
    const step = fine ? 1 : CHUNK_TILES;
    ctx.lineWidth = 1 / cam.zoom;
    ctx.strokeStyle = fine ? 'rgba(255,255,255,0.12)' : 'rgba(255,255,255,0.22)';
    ctx.beginPath();
    for (let x = Math.floor(viewL / tw / step) * step; x * tw <= viewR; x += step) {
      ctx.moveTo(x * tw, viewT);
      ctx.lineTo(x * tw, viewB);
    }
    for (let y = Math.floor(viewT / th / step) * step; y * th <= viewB; y += step) {
      ctx.moveTo(viewL, y * th);
      ctx.lineTo(viewR, y * th);
    }
    ctx.stroke();
  }

  #drawOrigin() {
    const { ctx, model: m, camera: cam } = this;
    const px = 1 / cam.zoom;
    ctx.lineWidth = 2 * px;
    ctx.strokeStyle = '#ff5b5b';
    ctx.strokeRect(0, 0, m.tileWidth, m.tileHeight);
    ctx.beginPath();
    ctx.moveTo(-12 * px, 0);
    ctx.lineTo(12 * px, 0);
    ctx.moveTo(0, -12 * px);
    ctx.lineTo(0, 12 * px);
    ctx.stroke();
  }

  #drawTileRect(rect, color, fill) {
    if (!rect) return;
    const { ctx, model: m, camera: cam } = this;
    const x = rect.x0 * m.tileWidth;
    const y = rect.y0 * m.tileHeight;
    const w = (rect.x1 - rect.x0 + 1) * m.tileWidth;
    const h = (rect.y1 - rect.y0 + 1) * m.tileHeight;
    if (fill) {
      ctx.fillStyle = 'rgba(91,157,255,0.15)';
      ctx.fillRect(x, y, w, h);
    }
    ctx.lineWidth = 2 / cam.zoom;
    ctx.strokeStyle = color;
    ctx.setLineDash([6 / cam.zoom, 4 / cam.zoom]);
    ctx.strokeRect(x, y, w, h);
    ctx.setLineDash([]);
  }

  #drawGhost() {
    const g = this.ghost;
    if (!g) return;
    const { ctx, model: m, camera: cam } = this;
    const layer = m.layers[g.li];
    ctx.globalAlpha = 0.65;
    for (const c of g.cells) {
      const d = m.tileDrawInfo(layer, c.x, c.y, c.gid);
      if (d) ctx.drawImage(d.img, d.sx, d.sy, d.sw, d.sh, d.dx, d.dy, d.dw, d.dh);
    }
    ctx.globalAlpha = 1;
    if (g.rect) {
      ctx.lineWidth = 1.5 / cam.zoom;
      ctx.strokeStyle = '#ffd166';
      ctx.strokeRect(g.rect.x * m.tileWidth, g.rect.y * m.tileHeight, g.rect.w * m.tileWidth, g.rect.h * m.tileHeight);
    }
  }

  // Limite jogavel: escurece o que esta fora das areas permitidas, pinta as
  // areas bloqueadas e mostra os poligonos (com vertices no selecionado).
  #drawPlayable(viewL, viewT, viewR, viewB) {
    const { ctx, model: m, camera: cam } = this;
    const tw = m.tileWidth;
    const th = m.tileHeight;
    const px = 1 / cam.zoom;
    const polys = m.playable.polygons;
    const path = (pts, p) => {
      pts.forEach(([x, y], i) => (i ? p.lineTo(x * tw, y * th) : p.moveTo(x * tw, y * th)));
      p.closePath();
    };

    const allows = polys.filter((p) => p.mode === 'allow' && p.points.length >= 3);
    if (allows.length) {
      const dim = new Path2D();
      dim.rect(viewL - 10, viewT - 10, viewR - viewL + 20, viewB - viewT + 20);
      for (const p of allows) path(p.points, dim);
      ctx.fillStyle = 'rgba(8,10,16,0.55)';
      ctx.fill(dim, 'evenodd');
    }

    for (const p of polys) {
      if (p.points.length < 3) continue;
      const shape = new Path2D();
      path(p.points, shape);
      const allow = p.mode === 'allow';
      const selected = p.id === this.limitUi.selectedId;
      if (!allow) {
        ctx.fillStyle = 'rgba(255,90,90,0.3)';
        ctx.fill(shape);
      }
      ctx.lineWidth = (selected ? 3 : 2) * px;
      ctx.strokeStyle = allow ? '#4ade80' : '#ff6b6b';
      ctx.stroke(shape);
    }

    // Vertices do poligono selecionado.
    const sel = polys.find((p) => p.id === this.limitUi.selectedId);
    if (sel) {
      const r = 5 * px;
      sel.points.forEach(([x, y], i) => {
        const hot = this.limitUi.hoverVertex === i;
        ctx.fillStyle = hot ? '#ffd166' : '#ffffff';
        ctx.strokeStyle = '#0b1220';
        ctx.lineWidth = px;
        ctx.beginPath();
        ctx.rect(x * tw - r, y * th - r, r * 2, r * 2);
        ctx.fill();
        ctx.stroke();
      });
    }

    // Poligono em desenho.
    const d = this.limitUi.draft;
    if (d && d.points.length) {
      ctx.lineWidth = 2 * px;
      ctx.strokeStyle = d.mode === 'allow' ? '#4ade80' : '#ff6b6b';
      ctx.setLineDash([6 * px, 4 * px]);
      ctx.beginPath();
      d.points.forEach(([x, y], i) => (i ? ctx.lineTo(x * tw, y * th) : ctx.moveTo(x * tw, y * th)));
      if (d.cursor) ctx.lineTo(d.cursor[0] * tw, d.cursor[1] * th);
      ctx.stroke();
      ctx.setLineDash([]);
      ctx.fillStyle = '#fff';
      for (const [x, y] of d.points) ctx.fillRect(x * tw - 3 * px, y * th - 3 * px, 6 * px, 6 * px);
    }
  }
}
