// Espalha estampas variadas (ex.: varias arvores) dentro de uma area.

function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// rect: { x0, y0, x1, y1 } (inclusivo). stamps: [{ w, h, tiles }].
// options: { li, density (estampas por 100 tiles), gap (tiles), avoidExisting, seed }
// Devolve { changes, placed } — changes no formato de MapModel.edit().
function scatterStamps(model, rect, stamps, options) {
  const rng = mulberry32(options.seed);
  const width = rect.x1 - rect.x0 + 1;
  const height = rect.y1 - rect.y0 + 1;
  const target = Math.round((width * height * options.density) / 100);
  const taken = new Set(); // celulas ocupadas por estampas ja colocadas
  const changes = [];
  let placed = 0;

  const fits = (stamp, x, y) => {
    for (let dy = -options.gap; dy < stamp.h + options.gap; dy++) {
      for (let dx = -options.gap; dx < stamp.w + options.gap; dx++) {
        if (taken.has(`${x + dx},${y + dy}`)) return false;
      }
    }
    if (options.avoidExisting) {
      for (let dy = 0; dy < stamp.h; dy++) {
        for (let dx = 0; dx < stamp.w; dx++) {
          if (stamp.tiles[dy * stamp.w + dx] && model.getTile(options.li, x + dx, y + dy)) return false;
        }
      }
    }
    return true;
  };

  const attempts = target * 40;
  for (let i = 0; i < attempts && placed < target; i++) {
    const stamp = stamps[Math.floor(rng() * stamps.length)];
    if (stamp.w > width || stamp.h > height) continue;
    const x = rect.x0 + Math.floor(rng() * (width - stamp.w + 1));
    const y = rect.y0 + Math.floor(rng() * (height - stamp.h + 1));
    if (!fits(stamp, x, y)) continue;
    for (let dy = 0; dy < stamp.h; dy++) {
      for (let dx = 0; dx < stamp.w; dx++) {
        taken.add(`${x + dx},${y + dy}`);
        const gid = stamp.tiles[dy * stamp.w + dx];
        if (gid) changes.push({ li: options.li, x: x + dx, y: y + dy, gid });
      }
    }
    placed++;
  }
  return { changes, placed, target };
}
