.pragma library
// Geometry for the display panel: fit the layout into the canvas, snap a
// dragged monitor against another one, and build mirrored / extended states.
// Plain functions on displayctl's state objects (see displayctl); no QML.

// Size a monitor takes in the layout: rotated 90/270 swaps width and height,
// and Hyprland positions are logical pixels (divided by the scale).
function logicalSize(m) {
  const turned = m.rotation === 90 || m.rotation === 270
  const w = turned ? m.mode.height : m.mode.width
  const h = turned ? m.mode.width : m.mode.height
  const s = m.scale || 1
  return { w: Math.round(w / s), h: Math.round(h / s) }
}

function rect(m) {
  const s = logicalSize(m)
  return { x: m.x, y: m.y, w: s.w, h: s.h }
}

function overlaps(a, b) {
  return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
}

// Canvas mapping: layout px * scale + offset, centred in a w x h canvas.
function fit(monitors, w, h, pad) {
  pad = pad === undefined ? 12 : pad
  const rs = monitors.filter(m => m.enabled).map(rect)
  if (rs.length === 0) return { scale: 1, ox: pad, oy: pad }
  const minX = Math.min(...rs.map(r => r.x)), minY = Math.min(...rs.map(r => r.y))
  const bw = Math.max(...rs.map(r => r.x + r.w)) - minX
  const bh = Math.max(...rs.map(r => r.y + r.h)) - minY
  const scale = Math.min((w - 2 * pad) / bw, (h - 2 * pad) / bh)
  return {
    scale,
    ox: pad + ((w - 2 * pad) - bw * scale) / 2 - minX * scale,
    oy: pad + ((h - 2 * pad) - bh * scale) / 2 - minY * scale,
  }
}

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// Where monitor `idx` lands when dropped with its top-left at (x, y): flush
// against the nearest edge of another enabled monitor, never overlapping one,
// sharing at least a quarter of the shorter edge, and lined up with that
// monitor's top/bottom (or left/right) edge when dropped within 10% of it.
// All positions are then shifted so the layout starts at 0,0.
function snap(monitors, idx, x, y) {
  const out = monitors.map(m => Object.assign({}, m))
  const me = out[idx]
  const { w, h } = logicalSize(me)
  const others = out.filter((m, i) => i !== idx && m.enabled)
  let best = null
  for (const o of others) {
    const r = rect(o)
    const cands = []
    // Beside it: left or right, y lined up or clamped to keep an overlap.
    const mo = Math.min(h, r.h) / 4
    let yy = y
    if (Math.abs(y - r.y) <= 0.1 * r.h) yy = r.y
    else if (Math.abs(y + h - (r.y + r.h)) <= 0.1 * r.h) yy = r.y + r.h - h
    yy = clamp(yy, r.y - h + mo, r.y + r.h - mo)
    cands.push({ x: r.x + r.w, y: yy }, { x: r.x - w, y: yy })
    // Above or below, x the same way.
    const mx = Math.min(w, r.w) / 4
    let xx = x
    if (Math.abs(x - r.x) <= 0.1 * r.w) xx = r.x
    else if (Math.abs(x + w - (r.x + r.w)) <= 0.1 * r.w) xx = r.x + r.w - w
    xx = clamp(xx, r.x - w + mx, r.x + r.w - mx)
    cands.push({ x: xx, y: r.y + r.h }, { x: xx, y: r.y - h })
    for (const c of cands) {
      const cr = { x: Math.round(c.x), y: Math.round(c.y), w, h }
      if (others.some(m => overlaps(cr, rect(m)))) continue
      const d = Math.hypot(cr.x - x, cr.y - y)
      if (!best || d < best.d) best = { x: cr.x, y: cr.y, d }
    }
  }
  if (others.length === 0) best = { x: 0, y: 0 }
  if (!best) return out // nowhere free: leave it where it was
  me.x = best.x
  me.y = best.y
  return normalise(out)
}

function normalise(monitors) {
  const on = monitors.filter(m => m.enabled)
  if (on.length === 0) return monitors
  const minX = Math.min(...on.map(m => m.x)), minY = Math.min(...on.map(m => m.y))
  for (const m of monitors) { m.x -= minX; m.y -= minY }
  return monitors
}

function hasSize(m, width, height) {
  return m.modes.some(md => md.width === width && md.height === height)
}

// Mode every enabled monitor shows when mirroring the source: the source's
// own size if all of them support it, else the largest size they all do.
function mirrorMode(monitors, sourceIdx) {
  const src = monitors[sourceIdx]
  const on = monitors.filter(m => m.enabled)
  const all = (w, h) => on.every(m => hasSize(m, w, h))
  if (all(src.mode.width, src.mode.height)) return { width: src.mode.width, height: src.mode.height }
  const sizes = src.modes.slice().sort((a, b) => b.width * b.height - a.width * a.height)
  for (const s of sizes) if (all(s.width, s.height)) return { width: s.width, height: s.height }
  return { width: src.mode.width, height: src.mode.height }
}

// m's fastest mode of the given size (or its largest mode with no size).
function bestMode(m, width, height) {
  const ms = m.modes.filter(md => width === undefined || (md.width === width && md.height === height))
  ms.sort((a, b) => (b.width * b.height - a.width * a.height) || (b.refresh - a.refresh))
  const md = ms[0] || m.mode
  return { width: md.width, height: md.height, refresh: md.refresh }
}

function copyState(state) {
  return Object.assign({}, state, { monitors: state.monitors.map(m => Object.assign({}, m)) })
}

// Mirror: every enabled monitor at 0,0 showing the source (the built-in
// display if on, else the first enabled one) at a size they all support.
function mirrored(state) {
  const st = copyState(state)
  const on = st.monitors.map((m, i) => i).filter(i => st.monitors[i].enabled)
  const src = on.find(i => st.monitors[i].output.startsWith("eDP")) ?? on[0]
  const size = mirrorMode(st.monitors, src)
  for (const i of on) {
    const m = st.monitors[i]
    m.x = 0; m.y = 0; m.rotation = 0
    m.mode = bestMode(m, size.width, size.height)
  }
  st.mirror = true
  return st
}

// Extend: each enabled monitor at its largest mode, side by side in order.
function extended(state) {
  const st = copyState(state)
  let x = 0
  for (const m of st.monitors.filter(m => m.enabled)) {
    m.mode = bestMode(m)
    m.x = x; m.y = 0
    x += logicalSize(m).w
  }
  st.mirror = false
  return st
}

// Turn monitor idx on, to the right of the monitors already on (a disabled
// monitor has no position of its own), at its current or largest mode.
function placeRight(monitors, idx) {
  const out = monitors.map(m => Object.assign({}, m))
  const me = out[idx]
  const on = out.filter((m, i) => i !== idx && m.enabled)
  me.enabled = true
  if (!me.modes.some(md => md.width === me.mode.width && md.height === me.mode.height)) me.mode = bestMode(me)
  me.x = on.length ? Math.max(...on.map(m => m.x + logicalSize(m).w)) : 0
  me.y = on.length ? Math.min(...on.map(m => m.y)) : 0
  return normalise(out)
}
