// Run: node --test scripts/story.test.mjs
import { test } from "node:test"
import assert from "node:assert/strict"
import { parseFrontmatter, seriesInfo, storyText, toTags } from "./story.mjs"

const md = `---
title: RSA(I) - 1. Is AI capable of breaking cryptography?
description: What AI has actually found in cryptography.
image: img/rsa-1-ai-findings.webp
tags: cryptography
---
Body`

test("parseFrontmatter reads the YAML block and ignores the body", () => {
  const fm = parseFrontmatter(md)
  assert.equal(fm.title, "RSA(I) - 1. Is AI capable of breaking cryptography?")
  assert.equal(fm.image, "img/rsa-1-ai-findings.webp")
  assert.deepEqual(parseFrontmatter("no frontmatter"), {})
})

test("parseFrontmatter accepts CRLF line endings", () => {
  assert.equal(parseFrontmatter(md.replace(/\n/g, "\r\n")).tags, "cryptography")
})

test("toTags accepts a list, a comma string or nothing", () => {
  assert.deepEqual(toTags(["a", " b "]), ["a", "b"])
  assert.deepEqual(toTags("a, b,"), ["a", "b"])
  assert.deepEqual(toTags(undefined), [])
})

test("seriesInfo splits a series title and rejects a plain one", () => {
  assert.deepEqual(seriesInfo("RSA(I) - 2. Is AI capable?"), {
    series: "RSA(I)",
    n: 2,
    question: "Is AI capable?",
  })
  assert.equal(seriesInfo("Mesh infrastructure for blockchain"), null)
  assert.equal(seriesInfo("Bitcoin - a primer"), null)
})

test("storyText for a series note: kicker with total, question, file name as headline", () => {
  const titles = ["RSA(I) - 1. Q?", "RSA(I) - 2. Q?", "RSA(I) - 3. Q?", "Other"]
  const t = storyText({ name: "What AI has found", fm: parseFrontmatter(md), titles })
  assert.equal(t.kicker, "RSA(I)  ·  1 / 3")
  assert.equal(t.question, "Is AI capable of breaking cryptography?")
  assert.equal(t.headline, "What AI has found")
  assert.equal(t.description, "What AI has actually found in cryptography.")
  assert.deepEqual(t.points, [])
})

test("storyText for a plain note: first tag as kicker, title as headline, no question", () => {
  const fm = { title: "Mesh infrastructure", description: "D", tags: ["networks", "x"] }
  const t = storyText({
    name: "Mesh infrastructure for blockchain",
    fm,
    titles: ["Mesh infrastructure"],
  })
  assert.equal(t.kicker, "NETWORKS")
  assert.equal(t.question, null)
  assert.equal(t.headline, "Mesh infrastructure")
  assert.equal(storyText({ name: "n", fm: { title: "T" }, titles: [] }).kicker, "")
})

test("storyText: a series published out of order never shows n above the total", () => {
  const t = storyText({ name: "n", fm: { title: "S - 4. Q" }, titles: ["S - 4. Q"] })
  assert.equal(t.kicker, "S  ·  4 / 4")
})

test("storyText: stories.json extras override derived text and points are capped at three", () => {
  const extra = { headline: "Why Bitcoin does not use RSA", points: [{}, {}, {}, {}] }
  const t = storyText({
    name: "Why bitcoin does not use rsa",
    fm: parseFrontmatter(md),
    titles: [],
    extra,
  })
  assert.equal(t.headline, "Why Bitcoin does not use RSA")
  assert.equal(t.points.length, 3)
})
