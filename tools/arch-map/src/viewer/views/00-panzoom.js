/* ---------- Pan / zoom reutilizable para lienzos SVG ---------- */
const vps = {};

function makePanZoom(svg, key, onBackground) {
  const v = (vps[key] ??= { x: 0, y: 0, k: 1, fitted: false });
  let content = null;
  let bounds = { w: 1, h: 1 };

  const apply = () => content?.setAttribute('transform', `translate(${v.x} ${v.y}) scale(${v.k})`);
  const fit = () => {
    const r = svg.getBoundingClientRect();
    if (!r.width || !r.height) return;
    const k = Math.min(1.15, (r.width - 60) / bounds.w, (r.height - 60) / bounds.h);
    v.k = Math.max(0.1, k);
    v.x = (r.width - bounds.w * v.k) / 2;
    v.y = Math.max(20, (r.height - bounds.h * v.k) / 2);
    apply();
  };
  const zoomBy = (factor, cx, cy) => {
    const r = svg.getBoundingClientRect();
    const px = cx ?? r.width / 2, py = cy ?? r.height / 2;
    const k = Math.min(3, Math.max(0.1, v.k * factor));
    v.x = px - ((px - v.x) / v.k) * k;
    v.y = py - ((py - v.y) / v.k) * k;
    v.k = k;
    apply();
  };

  svg.addEventListener('wheel', (e) => {
    e.preventDefault();
    const r = svg.getBoundingClientRect();
    zoomBy(e.deltaY < 0 ? 1.1 : 1 / 1.1, e.clientX - r.left, e.clientY - r.top);
  }, { passive: false });

  let drag = null;
  svg.addEventListener('pointerdown', (e) => {
    if (e.target !== svg) return;
    drag = { x: e.clientX, y: e.clientY, vx: v.x, vy: v.y, moved: false };
    svg.setPointerCapture(e.pointerId);
    svg.classList.add('dragging');
  });
  svg.addEventListener('pointermove', (e) => {
    if (!drag) return;
    const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
    if (Math.abs(dx) + Math.abs(dy) > 3) drag.moved = true;
    v.x = drag.vx + dx;
    v.y = drag.vy + dy;
    apply();
  });
  const end = () => {
    if (drag && !drag.moved) onBackground?.();
    drag = null;
    svg.classList.remove('dragging');
  };
  svg.addEventListener('pointerup', end);
  svg.addEventListener('pointercancel', end);

  return {
    /** Fija el contenido ya dibujado. Ajusta la vista la primera vez (o con refit). */
    setContent(el, b, refit = false) {
      content = el;
      bounds = b;
      if (!v.fitted || refit) {
        fit();
        v.fitted = true;
      } else apply();
    },
    fit,
    zoomBy,
    forceFit() { v.fitted = false; },
  };
}

function zoomControls(pz) {
  return h('div', { class: 'zoom' },
    h('button', { class: 'btn small', type: 'button', 'aria-label': 'Alejar', text: '−', onclick: () => pz.zoomBy(1 / 1.2) }),
    h('button', { class: 'btn small', type: 'button', 'aria-label': 'Acercar', text: '+', onclick: () => pz.zoomBy(1.2) }),
    h('button', { class: 'btn small', type: 'button', text: 'Ajustar', onclick: () => pz.fit() }));
}

/** Curva horizontal entre dos puntos, con el punto medio para etiquetas. */
function hCurve(x1, y1, x2, y2, t = 0.5) {
  const dx = Math.max(40, Math.abs(x2 - x1) / 2);
  const c1 = [x1 + dx, y1], c2 = [x2 - dx, y2];
  const u = 1 - t;
  return {
    d: `M${x1} ${y1} C${c1[0]} ${c1[1]} ${c2[0]} ${c2[1]} ${x2} ${y2}`,
    mid: [
      u * u * u * x1 + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t * t * t * x2,
      u * u * u * y1 + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t * t * t * y2,
    ],
  };
}

/** Pone un recuadro de fondo detrás de un <text> ya insertado en el DOM. */
function labelBg(g, textEl, cls = 'lbl') {
  let bb = null;
  try { bb = textEl.getBBox(); } catch { /* no disponible */ }
  if (bb && bb.width) g.insertBefore(s('rect', { class: cls, x: bb.x - 5, y: bb.y - 2, width: bb.width + 10, height: bb.height + 4, rx: 6 }), textEl);
}
