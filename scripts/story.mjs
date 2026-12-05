// Draws a 9:16 Instagram story for a note, in the Hyphae dark palette of scripts/banners.mjs.
// Text comes from the note's frontmatter; optional extras live in scripts/stories.json.
// Use:  node scripts/story.mjs "content/Note name.md" [...]   or   node scripts/story.mjs --all
//       --out <dir>  (default private/stories, outside git)
// Output per note: story.png (1080x1920, to upload), story@2x.png (2160x3840 master),
// story-guide.png (link-sticker zone and Instagram overlay bands, not for posting).
import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"
import sharp from "sharp"
import YAML from "yaml"
import { BANNERS, PANEL_BOX } from "./banners.mjs"

const HERE = path.dirname(fileURLToPath(import.meta.url))
const ROOT = path.join(HERE, "..")
const CONTENT = path.join(ROOT, "content")

export const W = 1080
export const H = 1920
const K = 2 // master scale: everything is drawn at 2160x3840, then downscaled
const BG = "#0F1414"
const PANEL = "#131B1B"
const LINE = "#263030"
const INK = "#6DBFC6"
const TEXT = "#E3EAE9"
const MUTED = "#8E9B99"
const GUIDE = "#E0A040"
const FONT = "Segoe UI"
const M = 96
const CW = W - 2 * M

// Vertical grid. Instagram covers roughly the top and bottom 250px with its own UI.
export const SAFE = 250
const TOP = 276
const CUE_Y = 1476
export const STICKER = { w: 560, h: 116, x: (W - 560) / 2, y: 1516 }
const CONTENT_END = 1446
const POINTS_H = 152
const MIN_VISUAL = 240

// ---------- note data (pure) ----------

export function parseFrontmatter(md) {
  const m = md.match(/^---\r?\n([\s\S]*?)\r?\n---/)
  return m ? (YAML.parse(m[1]) ?? {}) : {}
}

export function toTags(tags) {
  if (!tags) return []
  const list = Array.isArray(tags) ? tags : String(tags).split(",")
  return list.map((t) => String(t).trim()).filter(Boolean)
}

// "RSA(I) - 1. Is AI capable of breaking cryptography?" -> series, number, question.
export function seriesInfo(title) {
  const m = String(title ?? "").match(/^(.+?)\s+-\s+(\d+)\.\s+(.+)$/)
  return m ? { series: m[1].trim(), n: Number(m[2]), question: m[3].trim() } : null
}

// Story text for a note. `name` is the file name without .md; `titles` are all note titles.
export function storyText({ name, fm, titles, extra = {} }) {
  const s = seriesInfo(fm.title)
  const total = s ? titles.filter((t) => seriesInfo(t)?.series === s.series).length : 0
  const tags = toTags(fm.tags)
  return {
    kicker:
      extra.kicker ??
      (s ? `${s.series}  ·  ${s.n} / ${Math.max(total, s.n)}` : (tags[0] ?? "").toUpperCase()),
    question: extra.question ?? (s ? s.question : null),
    headline: extra.headline ?? (s ? name : String(fm.title ?? name)),
    description: extra.description ?? (fm.description ? String(fm.description) : null),
    points: (extra.points ?? []).slice(0, 3),
  }
}

// ---------- drawing ----------

const esc = (t) => String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")

// Wrapped text block rendered by Pango at master scale; returns the image and its height in 1080 space.
async function textBlock(
  str,
  { size, color, weight = "", width = CW, spacing = 0, lineGap = 0, opacity = 1 },
) {
  const fg =
    color +
    Math.round(opacity * 255)
      .toString(16)
      .padStart(2, "0")
  const markup = `<span foreground="${fg}" letter_spacing="${Math.round(spacing * 1024 * K)}">${esc(str)}</span>`
  const { data, info } = await sharp({
    text: {
      text: markup,
      font: `${FONT}${weight ? " " + weight : ""} ${size}`,
      width: width * K,
      dpi: 72 * K,
      rgba: true,
      wrap: "word",
      spacing: Math.round(lineGap * K),
    },
  })
    .png()
    .toBuffer({ resolveWithObject: true })
  return { input: data, w: info.width / K, h: info.height / K }
}

// Largest headline size (down to 68px) that fits in three lines.
async function headlineBlock(str) {
  for (let size = 104; size >= 68; size -= 6) {
    const b = await textBlock(str, {
      size,
      color: TEXT,
      weight: "Bold",
      spacing: -1.2,
      lineGap: -size * 0.12,
    })
    const one = await textBlock("Hg", { size, color: TEXT, weight: "Bold", lineGap: -size * 0.12 })
    if (b.h <= one.h * 3 + 1) return b
  }
  return textBlock(str, { size: 68, color: TEXT, weight: "Bold", spacing: -1.2, lineGap: -8 })
}

function mulberry32(seed) {
  let a = seed
  return () => {
    a |= 0
    a = (a + 0x6d2b79f5) | 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

// Hyphae network band for the overlay zones, fading toward the content.
function network(y0, h, seed, fadeDown) {
  const COLS = 9
  const ROWS = 3
  const rand = mulberry32(seed)
  const nodes = []
  for (let r = 0; r < ROWS; r++)
    for (let c = 0; c < COLS; c++)
      nodes.push({
        x: Math.round((c + 0.15 + rand() * 0.7) * (W / COLS)),
        y: Math.round(y0 + (r + 0.15 + rand() * 0.7) * (h / ROWS)),
        r: 3 + rand() * 4,
      })
  const seen = new Set()
  const edges = []
  nodes.forEach((n, i) =>
    nodes
      .map((m, j) => ({ j, d: (m.x - n.x) ** 2 + (m.y - n.y) ** 2 }))
      .filter((o) => o.j !== i)
      .sort((p, q) => p.d - q.d)
      .slice(0, 2)
      .forEach(({ j }) => {
        const key = i < j ? `${i}-${j}` : `${j}-${i}`
        if (!seen.has(key)) {
          seen.add(key)
          edges.push([n, nodes[j]])
        }
      }),
  )
  const op = (y) => ((fadeDown ? 1 - (y - y0) / h : (y - y0) / h) * 0.55 + 0.05).toFixed(2)
  return (
    edges
      .map(
        ([a, b]) =>
          `<line x1="${a.x}" y1="${a.y}" x2="${b.x}" y2="${b.y}" stroke="${INK}" stroke-width="1.5" opacity="${(op((a.y + b.y) / 2) * 0.5).toFixed(2)}"/>`,
      )
      .join("") +
    nodes
      .map(
        (n) =>
          `<circle cx="${n.x}" cy="${n.y}" r="${n.r.toFixed(1)}" fill="${INK}" opacity="${op(n.y)}"/>`,
      )
      .join("")
  )
}

// Site mark on its 64 grid, as in scripts/brand-assets.mjs.
const MARK = `<g fill="none" stroke="${INK}" stroke-width="3.5" stroke-linecap="round"><path d="M16 44L31 30L49 40"/><path d="M31 30L42 14"/><path d="M31 30L20 15"/><path d="M49 40L52 52"/></g><g fill="${INK}"><circle cx="16" cy="44" r="5.5"/><circle cx="31" cy="30" r="6.5"/><circle cx="49" cy="40" r="5.5"/><circle cx="42" cy="14" r="5"/><circle cx="20" cy="15" r="5"/><circle cx="52" cy="52" r="4.5"/></g>`

const svgLayer = (body) =>
  Buffer.from(
    `<svg xmlns="http://www.w3.org/2000/svg" width="${W * K}" height="${H * K}" viewBox="0 0 ${W} ${H}">${body}</svg>`,
  )

// The visual inside the panel: a banner from scripts/banners.mjs redrawn as vector and cropped
// to its scheme, or the note's image (cover). Returns a buffer sized box.w x box.h at master scale.
async function visual({ fm, extra, box }) {
  const bw = Math.round(box.w * K)
  const bh = Math.round(box.h * K)
  const img = fm.image ? path.basename(String(fm.image)).replace(/\.[^.]+$/, "") : null
  if (img && BANNERS[img]) {
    const [cx, cy, cw, ch] = extra.crop ?? [
      PANEL_BOX.x + 6,
      PANEL_BOX.y + 6,
      PANEL_BOX.w - 12,
      PANEL_BOX.h - 12,
    ]
    const scale = Math.min(bw / cw, bh / ch)
    const full = await sharp(Buffer.from(BANNERS[img]()), { density: 72 * scale })
      .png()
      .toBuffer()
    const crop = await sharp(full)
      .extract({
        left: Math.round(cx * scale),
        top: Math.round(cy * scale),
        width: Math.floor(cw * scale),
        height: Math.floor(ch * scale),
      })
      .toBuffer()
    return { input: crop, fill: PANEL, contain: true, bw, bh }
  }
  const file = fm.image ? path.join(CONTENT, String(fm.image)) : null
  if (file && fs.existsSync(file)) {
    const pic = await sharp(file).resize(bw, bh, { fit: "cover" }).png().toBuffer()
    const r = 24 * K
    const mask = Buffer.from(
      `<svg xmlns="http://www.w3.org/2000/svg" width="${bw}" height="${bh}"><rect width="${bw}" height="${bh}" rx="${r}"/></svg>`,
    )
    const input = await sharp(pic)
      .composite([{ input: mask, blend: "dest-in" }])
      .png()
      .toBuffer()
    return { input, fill: null, contain: false, bw, bh }
  }
  return null
}

export async function drawStory({ fm, text, extra = {} }) {
  const layers = []
  const put = (b, x, y) =>
    layers.push({ input: b.input, left: Math.round(x * K), top: Math.round(y * K) })
  const base = []
  const over = []

  base.push(
    `<rect width="${W}" height="${H}" fill="${BG}"/>`,
    network(0, 240, 7, true),
    network(1690, 230, 11, false),
  )
  base.push(`<rect x="${M}" y="${TOP}" width="56" height="5" rx="2.5" fill="${INK}"/>`)
  base.push(`<g transform="translate(${W - M - 178} 300) scale(0.62)">${MARK}</g>`)

  const brand = await textBlock("HYPHAE", {
    size: 22,
    color: MUTED,
    weight: "Semi-Bold",
    spacing: 5,
    width: 200,
  })
  put(brand, W - M - brand.w, 306)
  if (text.kicker)
    put(
      await textBlock(text.kicker, {
        size: 26,
        color: INK,
        weight: "Semi-Bold",
        spacing: 4,
        width: CW - 240,
      }),
      M,
      304,
    )

  let y = 372
  if (text.question) {
    const q = await textBlock(text.question, { size: 32, color: TEXT, opacity: 0.78 })
    put(q, M, y)
    y += q.h + 16
  }
  const head = await headlineBlock(text.headline)
  put(head, M - 4, y)
  y += head.h + 28
  if (text.description) {
    const d = await textBlock(text.description, { size: 33, color: MUTED, lineGap: 2 })
    put(d, M, y)
    y += d.h
  }
  y += 44

  // Points: up to three cards along the bottom of the content area.
  const pts = text.points
  const visualEnd = pts.length ? CONTENT_END - POINTS_H - 24 : CONTENT_END
  if (pts.length) {
    const gap = 18
    const cw = (CW - (pts.length - 1) * gap) / pts.length
    const py = CONTENT_END - POINTS_H
    for (const [i, p] of pts.entries()) {
      const x = M + i * (cw + gap)
      base.push(
        `<rect x="${x}" y="${py}" width="${cw}" height="${POINTS_H}" rx="16" fill="none" stroke="${p.highlight ? INK : LINE}" stroke-width="2"/>`,
      )
      const inner = cw - 52
      if (p.label)
        put(
          await textBlock(p.label, {
            size: 18,
            color: INK,
            weight: "Semi-Bold",
            spacing: 2.5,
            width: inner,
          }),
          x + 26,
          py + 26,
        )
      if (p.title)
        put(
          await textBlock(p.title, { size: 27, color: TEXT, weight: "Semi-Bold", width: inner }),
          x + 26,
          py + 60,
        )
      if (p.note)
        put(await textBlock(p.note, { size: 21, color: MUTED, width: inner }), x + 26, py + 104)
    }
  }

  // Visual panel fills what is left between the text and the points.
  const box = { x: M, y, w: CW, h: visualEnd - y }
  const v = box.h >= MIN_VISUAL ? await visual({ fm, extra, box }) : null
  if (v) {
    if (v.fill)
      base.push(
        `<rect x="${box.x}" y="${box.y}" width="${box.w}" height="${box.h}" rx="24" fill="${v.fill}"/>`,
      )
    const meta = await sharp(v.input).metadata()
    layers.push({
      input: v.input,
      left: Math.round(box.x * K + (v.bw - meta.width) / 2),
      top: Math.round(box.y * K + (v.bh - meta.height) / 2),
    })
    over.push(
      `<rect x="${box.x}" y="${box.y}" width="${box.w}" height="${box.h}" rx="24" fill="none" stroke="${LINE}" stroke-width="2"/>`,
    )
  }

  const cue = await textBlock("READ THE FULL NOTE", {
    size: 20,
    color: INK,
    weight: "Semi-Bold",
    spacing: 5,
    width: CW,
  })
  put(cue, (W - cue.w) / 2, CUE_Y)

  const compose = (extraOver = "") =>
    sharp(svgLayer(base.join("")))
      .composite([...layers, { input: svgLayer(over.join("") + extraOver), left: 0, top: 0 }])
      .png()
      .toBuffer()

  const guide =
    `<rect x="${STICKER.x}" y="${STICKER.y}" width="${STICKER.w}" height="${STICKER.h}" rx="22" fill="none" stroke="${GUIDE}" stroke-width="3" stroke-dasharray="14 10"/>` +
    `<text x="${W / 2}" y="${STICKER.y + STICKER.h / 2 + 9}" font-family="${FONT}" font-size="26" font-weight="600" fill="${GUIDE}" text-anchor="middle">link sticker</text>` +
    `<rect width="${W}" height="${SAFE}" fill="${GUIDE}" opacity="0.12"/><rect y="${H - SAFE}" width="${W}" height="${SAFE}" fill="${GUIDE}" opacity="0.12"/>`
  return { master: await compose(), guide: await compose(guide) }
}

// ---------- CLI ----------

function loadNotes() {
  return fs
    .readdirSync(CONTENT)
    .filter((f) => f.endsWith(".md") && f !== "index.md")
    .map((f) => ({
      name: f.slice(0, -3),
      fm: parseFrontmatter(fs.readFileSync(path.join(CONTENT, f), "utf8")),
    }))
}

async function main(args) {
  const outIdx = args.indexOf("--out")
  const out = outIdx >= 0 ? args[outIdx + 1] : path.join(ROOT, "private", "stories")
  const wanted = args
    .filter((a, i) => !a.startsWith("--") && args[i - 1] !== "--out")
    .map((a) => path.basename(a).replace(/\.md$/, ""))
  const notes = loadNotes()
  const pick = args.includes("--all") ? notes : notes.filter((n) => wanted.includes(n.name))
  const missing = wanted.filter((w) => !notes.some((n) => n.name === w))
  if (missing.length) throw new Error(`Note not found in content/: ${missing.join(", ")}`)
  if (!pick.length) {
    console.log('Use: node scripts/story.mjs "content/Note.md" [...] | --all [--out <dir>]')
    process.exit(1)
  }
  const extras = JSON.parse(fs.readFileSync(path.join(HERE, "stories.json"), "utf8"))
  const titles = notes.map((n) => n.fm.title)
  for (const note of pick) {
    const extra = extras[note.name] ?? {}
    const text = storyText({ name: note.name, fm: note.fm, titles, extra })
    const { master, guide } = await drawStory({ fm: note.fm, text, extra })
    const dir = path.join(out, note.name)
    fs.mkdirSync(dir, { recursive: true })
    await sharp(master).toFile(path.join(dir, "story@2x.png"))
    await sharp(master)
      .resize(W, H, { kernel: "lanczos3" })
      .png()
      .toFile(path.join(dir, "story.png"))
    await sharp(guide)
      .resize(W, H, { kernel: "lanczos3" })
      .png()
      .toFile(path.join(dir, "story-guide.png"))
    console.log(dir)
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  await main(process.argv.slice(2))
}
