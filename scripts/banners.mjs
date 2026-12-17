// Draws the three RSA(I) banners as one slide-style system in the Hyphae dark palette.
// Layout: 96px margins, text column on the left, a framed scheme on the right.
// Preview: node scripts/banners.mjs --preview <dir>   (PNG, nothing touches content/)
// Write:   node scripts/banners.mjs --write           (WebP into content/img)
import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"
import sharp from "sharp"

const HERE = path.dirname(fileURLToPath(import.meta.url))
const W = 1500
const H = 857
const BG = "#0F1414"
const PANEL = "#131B1B"
const LINE = "#263030"
const INK = "#6DBFC6"
const TEXT = "#E3EAE9"
const MUTED = "#8E9B99"
const FONT = 'font-family="Segoe UI, Helvetica, Arial, sans-serif"'

// Grid: 96px margins; text column 96..560; panel 640..1404 (x), 96..761 (y).
const M = 96
const PX = 640
const PY = 96
const PW = W - M - PX
const PH = H - 2 * M

// Framed-scheme area, in banner pixels.
export const PANEL_BOX = { x: PX, y: PY, w: PW, h: PH }

const text = (x, y, t, size, fill, { anchor = "start", weight = 400, spacing = 0 } = {}) =>
  `<text x="${x}" y="${y}" ${FONT} font-size="${size}" font-weight="${weight}" fill="${fill}" text-anchor="${anchor}" letter-spacing="${spacing}">${t}</text>`

function slide({ n, label, title, caption, visual }) {
  const strip = label ?? `${n} / 3`
  const titleLines = title.map((l, i) => text(M, 330 + i * 62, l, 54, TEXT, { weight: 700 })).join("")
  const capLines = caption.map((l, i) => text(M, 330 + title.length * 62 + 36 + i * 34, l, 24, MUTED)).join("")
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
<rect width="${W}" height="${H}" fill="${BG}"/>
<rect x="${M}" y="${M + 6}" width="48" height="4" rx="2" fill="${INK}"/>
${text(M, M + 54, `RSA(I)  ·  ${strip}`, 22, INK, { weight: 600, spacing: 3 })}
${titleLines}
${capLines}
${text(M, H - M + 4, "HYPHAE", 18, MUTED, { weight: 600, spacing: 4 })}
<rect x="${PX}" y="${PY}" width="${PW}" height="${PH}" rx="20" fill="${PANEL}" stroke="${LINE}" stroke-width="2"/>
${visual}
</svg>`
}

const arrow = (x1, y1, x2, y2, color = INK, dash = "") => {
  const a = Math.atan2(y2 - y1, x2 - x1)
  const p = (d) => [x2 - 15 * Math.cos(a + d), y2 - 15 * Math.sin(a + d)]
  const [l1, l2] = p(0.45)
  const [r1, r2] = p(-0.45)
  return `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${color}" stroke-width="3" stroke-linecap="round" ${dash ? `stroke-dasharray="${dash}"` : ""}/>
<path d="M${l1} ${l2}L${x2} ${y2}L${r1} ${r2}" fill="none" stroke="${color}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>`
}

// 1. A lens over a lattice: one point is not where it should be.
function lattice() {
  const cols = 7
  const rows = 5
  const sx = 92
  const sy = 78
  const skew = 30
  const ox = PX + 46
  const oy = PY + 190
  const at = (i, j) => [ox + i * sx + j * skew, oy + j * sy]
  const out = []
  for (let j = 0; j < rows; j++)
    for (let i = 0; i < cols; i++) {
      const [x, y] = at(i, j)
      if (i < cols - 1) out.push(`<line x1="${x}" y1="${y}" x2="${x + sx}" y2="${y}" stroke="${INK}" stroke-width="1.5" opacity="0.25"/>`)
      if (j < rows - 1) out.push(`<line x1="${x}" y1="${y}" x2="${x + skew}" y2="${y + sy}" stroke="${INK}" stroke-width="1.5" opacity="0.25"/>`)
    }
  const dots = []
  for (let j = 0; j < rows; j++)
    for (let i = 0; i < cols; i++) {
      if (i === 3 && j === 2) continue
      const [x, y] = at(i, j)
      dots.push(`<circle cx="${x}" cy="${y}" r="6" fill="${INK}" opacity="0.6"/>`)
    }
  const [hx, hy] = at(3, 2)
  const fx = hx + 24
  const fy = hy - 18
  const ly = PY + PH - 64
  return `${out.join("")}${dots.join("")}
<circle cx="${hx}" cy="${hy}" r="9" fill="none" stroke="${MUTED}" stroke-width="2" stroke-dasharray="3 4"/>
<circle cx="${fx}" cy="${fy}" r="9" fill="${TEXT}"/>
<circle cx="${fx}" cy="${fy}" r="92" fill="${BG}" fill-opacity="0.35" stroke="${INK}" stroke-width="5"/>
<line x1="${fx + 65}" y1="${fy + 65}" x2="${fx + 135}" y2="${fy + 135}" stroke="${INK}" stroke-width="12" stroke-linecap="round"/>
<line x1="${PX + 40}" y1="${ly - 36}" x2="${PX + PW - 40}" y2="${ly - 36}" stroke="${LINE}" stroke-width="2"/>
<circle cx="${PX + 60}" cy="${ly}" r="7" fill="none" stroke="${MUTED}" stroke-width="2" stroke-dasharray="3 4"/>${text(PX + 80, ly + 8, "expected position", 22, MUTED)}
<circle cx="${PX + 340}" cy="${ly}" r="7" fill="${TEXT}"/>${text(PX + 360, ly + 8, "found by the model", 22, MUTED)}`
}

// Elliptic curve y^2 = x^3 + 7, drawn as one open path.
function curve(cx, cy, s, width = 4, opacity = 1) {
  const pts = []
  for (let x = -1.9129; x <= 2.1; x += 0.01) pts.push([x, Math.sqrt(x ** 3 + 7)])
  const upper = [...pts].reverse().map(([x, y]) => `${cx + x * s},${cy - y * s}`)
  const lower = pts.map(([x, y]) => `${cx + x * s},${cy + y * s}`)
  return `<polyline points="${[...upper, ...lower].join(" ")}" fill="none" stroke="${INK}" stroke-width="${width}" stroke-linejoin="round" opacity="${opacity}"/>`
}

// 2. RSA factoring against the elliptic curve.
function rsa() {
  const pad = 56
  const mid = PY + PH / 2
  const box = (x, y, w, h, t, color) =>
    `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="12" fill="none" stroke="${color}" stroke-width="3"/>${text(x + w / 2, y + h / 2 + 14, t, 38, color, { anchor: "middle", weight: 600 })}`
  const ry = PY + 120
  const cx = PX + PW - 170
  const cy = mid + 168
  const s = 30
  const G = [cx - 1.2 * s, cy - Math.sqrt((-1.2) ** 3 + 7) * s]
  const P = [cx + 1.4 * s, cy - Math.sqrt(1.4 ** 3 + 7) * s]
  return `${text(PX + pad, PY + 64, "RSA", 22, MUTED, { weight: 600, spacing: 3 })}
${box(PX + pad, ry, 100, 76, "p", TEXT)}${text(PX + pad + 134, ry + 52, "×", 32, MUTED, { anchor: "middle" })}${box(PX + pad + 168, ry, 100, 76, "q", TEXT)}
${arrow(PX + pad + 280, ry + 38, PX + pad + 380, ry + 38, INK)}${box(PX + pad + 400, ry, 120, 76, "N", INK)}
${text(PX + pad, ry + 130, "multiplying p × q: instant", 22, INK)}
${text(PX + pad, ry + 162, "factoring N back: hard", 22, MUTED)}
<line x1="${PX + 40}" y1="${mid}" x2="${PX + PW - 40}" y2="${mid}" stroke="${LINE}" stroke-width="2"/>
${text(PX + pad, mid + 64, "SECP256K1", 22, MUTED, { weight: 600, spacing: 3 })}
${curve(cx, cy, s)}
<circle cx="${G[0]}" cy="${G[1]}" r="8" fill="${TEXT}"/>${text(G[0] - 16, G[1] + 8, "G", 26, TEXT, { anchor: "end", weight: 600 })}
<circle cx="${P[0]}" cy="${P[1]}" r="8" fill="${INK}"/>${text(P[0] + 16, P[1] + 8, "k·G", 26, INK, { weight: 600 })}
${text(PX + pad, mid + 130, "repeating a step k times: fast", 22, INK)}
${text(PX + pad, mid + 162, "finding k from k·G: hard", 22, MUTED)}`
}

// 3. Two threats: one with an estimate and a plan, one with neither.
function threats() {
  const gap = 24
  const pad = 40
  const cw = (PW - 2 * pad - gap) / 2
  const cy0 = PY + pad
  const ch = PH - 2 * pad
  const x1 = PX + pad
  const x2 = x1 + cw + gap
  const bars = [0, 1, 2, 3, 4]
    .map((i) => `<rect x="${x1 + 44 + i * 52}" y="${cy0 + 230 + (4 - i) * 14}" width="34" height="${64 + i * 14}" rx="5" fill="${INK}" opacity="${0.35 + i * 0.13}"/>`)
    .join("")
  const dots = [0, 1, 2, 3, 4]
    .map((i) => `<circle cx="${x2 + 70 + i * 48}" cy="${cy0 + 280 - ((i * 37) % 5) * 14}" r="${6 + (i % 3) * 3}" fill="${MUTED}" opacity="${0.25 + i * 0.1}"/>`)
    .join("")
  return `<rect x="${x1}" y="${cy0}" width="${cw}" height="${ch}" rx="14" fill="none" stroke="${INK}" stroke-width="3"/>
${text(x1 + 36, cy0 + 70, "KNOWN", 22, INK, { weight: 600, spacing: 3 })}
${text(x1 + 36, cy0 + 112, "Shor's algorithm", 30, TEXT, { weight: 600 })}
${bars}
${text(x1 + 36, cy0 + ch - 100, "An estimate", 26, TEXT)}
${text(x1 + 36, cy0 + ch - 62, "and a migration plan", 26, TEXT)}
<rect x="${x2}" y="${cy0}" width="${cw}" height="${ch}" rx="14" fill="none" stroke="${MUTED}" stroke-width="3" stroke-dasharray="12 10"/>
${text(x2 + 36, cy0 + 70, "UNKNOWN", 22, MUTED, { weight: 600, spacing: 3 })}
${text(x2 + 36, cy0 + 112, "A pattern found", 30, MUTED, { weight: 600 })}
${text(x2 + 36, cy0 + 150, "by a machine", 30, MUTED, { weight: 600 })}
${dots}
${text(x2 + 36, cy0 + ch - 100, "No estimate", 26, MUTED)}
${text(x2 + 36, cy0 + ch - 62, "and no plan", 26, MUTED)}`
}

// 4. A curve with no name, and the reactions that moved before anyone could prove why.
function mystery() {
  const cx = PX + PW * 0.42
  const cy = PY + 260
  const s = 46
  const row = PY + PH - 150

  // A faint axis and a few quiet reference points, so the curve reads as a plotted graph.
  const axis = `<line x1="${PX + 60}" y1="${cy}" x2="${PX + PW - 60}" y2="${cy}" stroke="${LINE}" stroke-width="1.5" stroke-dasharray="2 6" opacity="0.7"/>
<line x1="${cx}" y1="${PY + 60}" x2="${cx}" y2="${row - 70}" stroke="${LINE}" stroke-width="1.5" stroke-dasharray="2 6" opacity="0.5"/>`
  const refDots = [0.9, 1.4]
    .map((x) => {
      const y = Math.sqrt(x ** 3 + 7)
      return `<circle cx="${cx + x * s}" cy="${cy - y * s}" r="4" fill="${INK}" opacity="0.4"/>
<circle cx="${cx + x * s}" cy="${cy + y * s}" r="4" fill="${INK}" opacity="0.4"/>`
    })
    .join("")

  // The curve itself is public. What is not said is which parameters it uses, so a lens sits on
  // the curve with a gap where the point should be, and a card beside it blacks the parameters out.
  const qx = -1.0
  const qy = Math.sqrt(qx ** 3 + 7)
  const lx = cx + qx * s
  const ly = cy - qy * s
  const r = 78
  const mag = 2.4 * s
  const near = []
  const far = []
  for (let x = qx - 0.7; x <= qx + 0.7; x += 0.01) {
    const y = Math.sqrt(x ** 3 + 7)
    const X = lx + (x - qx) * mag
    const Y = ly - (y - qy) * mag
    if (Math.hypot(X - lx, Y - ly) < 36) continue
    ;(x < qx ? near : far).push(`${X},${Y}`)
  }
  const reach = (r + 62) * Math.SQRT1_2
  const lens = `<defs><clipPath id="lens"><circle cx="${lx}" cy="${ly}" r="${r - 3}"/></clipPath></defs>
<line x1="${lx}" y1="${ly}" x2="${lx + reach}" y2="${ly + reach}" stroke="${INK}" stroke-width="13" stroke-linecap="round"/>
<circle cx="${lx}" cy="${ly}" r="${r}" fill="${BG}"/>
<g clip-path="url(#lens)">
<polyline points="${near.join(" ")}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/>
<polyline points="${far.join(" ")}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/>
</g>
<circle cx="${lx}" cy="${ly}" r="${r}" fill="none" stroke="${INK}" stroke-width="6"/>
<path d="M${lx - 58} ${ly - 22} A62 62 0 0 1 ${lx - 26} ${ly - 58}" fill="none" stroke="${TEXT}" stroke-width="4" stroke-linecap="round" opacity="0.3"/>
${text(lx, ly + 19, "?", 52, TEXT, { anchor: "middle", weight: 700 })}`

  // Parameter card: the values are the unknown, so they are drawn as redaction bars.
  const ax = cx + 1.8 * s
  const ay = cy + Math.sqrt(1.8 ** 3 + 7) * s
  const cardX = PX + PW - 60 - 250
  const cardY = cy + 40
  const card = `<line x1="${ax}" y1="${ay}" x2="${cardX}" y2="${cardY + 110}" stroke="${INK}" stroke-width="2" stroke-dasharray="3 5" opacity="0.7"/>
<circle cx="${ax}" cy="${ay}" r="6" fill="${INK}"/>
<rect x="${cardX}" y="${cardY}" width="250" height="140" rx="10" fill="${PANEL}" stroke="${LINE}" stroke-width="2"/>
${text(cardX + 22, cardY + 30, "ELLIPTIC CURVES", 12, MUTED, { weight: 600, spacing: 3 })}
${["secp256k1", "P-256", "P-521"].map((n, i) => text(cardX + 22, cardY + 64 + i * 28, n, 20, TEXT, { weight: 600 })).join("")}`

  const shield = (x, y) => `<path d="M${x - 19} ${y - 20} L${x + 19} ${y - 20} L${x + 19} ${y + 2} Q${x + 19} ${y + 24} ${x} ${y + 33} Q${x - 19} ${y + 24} ${x - 19} ${y + 2} Z" fill="none" stroke="${INK}" stroke-width="3"/>`
  const padlock = (x, y) => `<rect x="${x - 16}" y="${y - 3}" width="32" height="24" rx="4" fill="none" stroke="${INK}" stroke-width="3"/>
<path d="M${x - 10} ${y - 3} V${y - 14} A10 10 0 0 1 ${x + 10} ${y - 14} V${y - 3}" fill="none" stroke="${INK}" stroke-width="3"/>`
  const bitcoin = (x, y) => `<circle cx="${x}" cy="${y + 8}" r="21" fill="none" stroke="${INK}" stroke-width="3"/>
${text(x, y + 17, "₿", 27, TEXT, { anchor: "middle", weight: 700 })}`
  const magnifier = (x, y) => `<circle cx="${x - 5}" cy="${y + 3}" r="16" fill="${BG}" fill-opacity="0.3" stroke="${INK}" stroke-width="3"/>
<line x1="${x + 7}" y1="${y + 15}" x2="${x + 19}" y2="${y + 27}" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>`

  const icon = (x, draw, caption, day) => `${draw(x, row)}
${text(x, row + 52, caption, 14, MUTED, { anchor: "middle", weight: 600 })}
${text(x, row + 72, day, 14, INK, { anchor: "middle" })}`

  const x0 = PX + 140
  const step = (PW - 280) / 3
  const icons = [
    icon(x0, shield, "government", "2 Dec"),
    icon(x0 + step, padlock, "browsers", "4 Dec"),
    icon(x0 + 2 * step, bitcoin, "Bitcoin", "7 Dec"),
    icon(x0 + 3 * step, magnifier, "researchers", "16 Dec"),
  ].join("")

  return `${axis}
${curve(cx, cy, s, 11, 0.18)}
${curve(cx, cy, s)}
${refDots}
${card}
${lens}
<line x1="${PX + 60}" y1="${row - 50}" x2="${PX + PW - 60}" y2="${row - 50}" stroke="${LINE}" stroke-width="2"/>
${icons}`
}

export const BANNERS = {
  "rsa-1-ai-findings": () =>
    slide({
      n: 1,
      title: ["What AI has", "found in", "cryptography"],
      caption: ["Bugs, math and lattices:", "three kinds of result."],
      visual: lattice(),
    }),
  "rsa-2-no-rsa-in-bitcoin": () =>
    slide({
      n: 2,
      title: ["Why Bitcoin", "does not use", "RSA"],
      caption: ["Two one-way operations,", "two different attacks."],
      visual: rsa(),
    }),
  "rsa-3-threats": () =>
    slide({
      n: 3,
      title: ["Known and", "unknown threats", "to Bitcoin"],
      caption: ["One has an estimate", "and a plan. One has neither."],
      visual: threats(),
    }),
  "rsa-4-ecdsa-update": () =>
    slide({
      label: "UPDATE",
      title: ["The Mystery of", "Cryptographic", "December"],
      caption: ["No curve is named.", "Governments, browsers and", "Bitcoin all moved before", "the proof went public."],
      visual: mystery(),
    }),
}

// Run only as a script: scripts/story.mjs imports BANNERS and PANEL_BOX.
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2)
  const previewDir = args[0] === "--preview" ? args[1] : null
  const write = args[0] === "--write"
  if (!previewDir && !write) {
    console.log("Use --preview <dir> or --write")
    process.exit(1)
  }
  const outDir = write ? path.join(HERE, "..", "content", "img") : previewDir
  fs.mkdirSync(outDir, { recursive: true })
  for (const [name, draw] of Object.entries(BANNERS)) {
    const img = sharp(Buffer.from(draw()))
    const file = path.join(outDir, `${name}.${write ? "webp" : "png"}`)
    await (write ? img.webp({ quality: 88 }) : img.png()).toFile(file)
    console.log(file)
  }
}
