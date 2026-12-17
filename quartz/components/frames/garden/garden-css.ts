// Scoped to the garden frame. The whole page, text included, uses the 56rem column.
export const GARDEN_CSS = `
.page[data-frame="garden"] {
  --garden-wide: 56rem;
  --garden-gutter: clamp(16px, 4vw, 32px);
}

.page[data-frame="garden"] > #quartz-body {
  display: block;
  width: min(100% - 2 * var(--garden-gutter), var(--garden-wide));
  margin: 0 auto;
  padding: 0 0 3rem;
}

/* Top bar */
.page[data-frame="garden"] nav[data-role="site-nav"] {
  /* The button is fixed on phones, so the bar keeps its height for the text below. */
  min-height: 2.75rem;
  padding: 1.5rem 0;
  margin-bottom: clamp(1.5rem, 5vw, 3.5rem);
  font-family: var(--headerFont);
  font-weight: 700;
  letter-spacing: -0.01em;
}
.page[data-frame="garden"] nav[data-role="site-nav"] a {
  /* Phones: pinned to the top-left of the screen, under the progress thread. */
  position: fixed;
  top: calc(12px + 0.5rem);
  left: var(--garden-gutter);
  z-index: 9;
  display: inline-flex;
  align-items: center;
  gap: 0.45rem;
  min-height: 44px;
  padding: 0 0.95rem 0 0.8rem;
  /* At least 3:1 against the page, so it reads as a control (same as the tag cards). */
  border: 1px solid color-mix(in srgb, var(--gray) 75%, var(--light));
  border-radius: 4px;
  background: var(--light);
  color: var(--dark);
  text-decoration: none;
  transition:
    border-color 0.2s ease,
    color 0.2s ease;
}
.page[data-frame="garden"] nav[data-role="site-nav"] a svg[data-role="back-arrow"] {
  flex: none;
  width: 1rem;
  height: 1rem;
  color: var(--secondary);
}
@media (hover: hover) {
  .page[data-frame="garden"] nav[data-role="site-nav"] a:hover {
    border-color: var(--secondary);
    color: var(--secondary);
  }
}
@media (min-width: 640px) {
  /* Wider screens: back in the bar, where the plain link used to be. */
  .page[data-frame="garden"] nav[data-role="site-nav"] a {
    position: static;
  }
}
@media (prefers-reduced-motion: reduce) {
  .page[data-frame="garden"] nav[data-role="site-nav"] a {
    transition: none;
  }
}

/* Article header */
.page[data-frame="garden"] header[data-role="article-header"] h1 {
  margin: 0 0 1rem;
  font-family: var(--headerFont);
  font-size: clamp(2.1rem, 5.5vw, 3.4rem);
  line-height: 1.08;
  letter-spacing: -0.025em;
  font-weight: 700;
  text-wrap: balance;
}
.page[data-frame="garden"] [data-role="summary"] {
  margin: 0 0 1rem;
  font-size: clamp(1.1rem, 2.2vw, 1.35rem);
  line-height: 1.5;
  color: var(--darkgray);
}
/* The deck sits a clear step above the body text. */
.page[data-frame="garden"] header[data-role="article-header"] [data-role="summary"] {
  font-size: clamp(1.1875rem, 1.05rem + 0.6vw, 1.45rem);
}
.page[data-frame="garden"] header[data-role="article-header"] time {
  font-family: var(--headerFont);
  font-size: 0.9rem;
  color: var(--gray);
}
.page[data-frame="garden"] img[data-role="cover"] {
  display: block;
  width: 100%;
  height: auto;
  margin: 2rem 0 2.75rem;
  border-radius: 4px;
  background: var(--lightgray);
}

/* Article body */
.page[data-frame="garden"] [data-role="summary"],
.page[data-frame="garden"] [data-role="tagline"],
.page[data-frame="garden"] .markdown-rendered :where(p, li, blockquote) {
  text-wrap: wrap;
}
.page[data-frame="garden"] .markdown-rendered {
  font-size: clamp(1.0625rem, 1rem + 0.25vw, 1.1875rem);
  line-height: 1.6;
}
.page[data-frame="garden"] .markdown-rendered :where(p, li, blockquote) {
  line-height: 1.6;
}
.page[data-frame="garden"] .markdown-rendered p {
  margin: 0 0 1.25em;
}
.page[data-frame="garden"] .markdown-rendered h2 {
  margin: 3.5rem 0 1rem;
  font-size: clamp(1.625rem, 1.4rem + 0.8vw, 2rem);
  line-height: 1.2;
  letter-spacing: -0.02em;
  text-wrap: balance;
}
.page[data-frame="garden"] .markdown-rendered h3 {
  margin: 3rem 0 0.75rem;
  font-size: clamp(1.375rem, 1.2rem + 0.6vw, 1.625rem);
  line-height: 1.25;
  letter-spacing: -0.015em;
  text-wrap: balance;
}
/* A rule written right under a heading reads as its underline, not as a section break. */
.page[data-frame="garden"] .markdown-rendered :is(h2, h3):has(+ hr) {
  margin-bottom: 0.5rem;
}
.page[data-frame="garden"] .markdown-rendered :is(h2, h3) + hr {
  margin: 0 0 1.25rem;
}
.page[data-frame="garden"] .markdown-rendered :where(ul, ol) {
  margin: 0 0 1.25em;
  padding-left: 1.4em;
}
.page[data-frame="garden"] .markdown-rendered li + li {
  margin-top: 0.4em;
}
.page[data-frame="garden"] .markdown-rendered blockquote {
  margin: 1.75rem 0;
  padding: 0 0 0 1.25rem;
  border-left: 2px solid var(--secondary);
  color: var(--darkgray);
}
.page[data-frame="garden"] .markdown-rendered hr {
  margin: 2.5rem 0;
  border: 0;
  border-top: 1px solid var(--lightgray);
}
.page[data-frame="garden"] .markdown-rendered :where(pre, table, figure, img) {
  margin: 1.75rem 0;
}
.page[data-frame="garden"] .markdown-rendered a {
  color: var(--secondary);
  background: none;
  text-decoration: underline;
  text-decoration-thickness: 1px;
  text-underline-offset: 0.2em;
}
.page[data-frame="garden"] .markdown-rendered a:hover {
  text-decoration-thickness: 2px;
}

/* Rhythm between sections: a rule is the break, so the heading after it needs less air. */
.page[data-frame="garden"] .markdown-rendered hr {
  margin: 3rem 0 0;
}
.page[data-frame="garden"] .markdown-rendered hr + :is(h2, h3) {
  margin-top: 2.25rem;
}
.page[data-frame="garden"] .markdown-rendered :is(h2, h3) + :is(ul, ol, p) {
  margin-top: 0;
}
.page[data-frame="garden"] .markdown-rendered > :first-child {
  margin-top: 0;
}
.page[data-frame="garden"] .markdown-rendered :where(img, figure) {
  display: block;
  max-width: 100%;
  height: auto;
  margin: 2rem auto 1.5rem;
  border-radius: 4px;
}
.page[data-frame="garden"] .markdown-rendered :where(ul, ol) ul,
.page[data-frame="garden"] .markdown-rendered :where(ul, ol) ol {
  margin: 0.4em 0 0;
}

/* A rule followed by text, not by a heading, needs its own air below. */
.page[data-frame="garden"] .markdown-rendered hr + :is(p, ul, ol) {
  margin-top: 1.75rem;
}

/* TL;DR: links keep the body weight, so a link-dense summary stays readable. */
.page[data-frame="garden"] .markdown-rendered [id="tldr"] + p a {
  font-weight: inherit;
}

/* Status: when the facts were checked. It closes the TL;DR, in the voice of the header date. */
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="status"] {
  margin: 0;
  padding: 0;
  border: 0;
  border-radius: 0;
  background: none;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="status"] .callout-icon {
  display: none;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="status"] .callout-title {
  padding: 0;
  margin: 0;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="status"] .callout-title-inner,
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="status"] .callout-title p {
  margin: 0;
  color: var(--gray);
  font-family: var(--headerFont);
  font-size: 0.875rem;
  font-weight: 400;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="status"] + hr {
  margin-top: 1.5rem;
}

/* Related notes and Sources: closing sections, not part of the argument. */
.page[data-frame="garden"] .markdown-rendered .callout:is([data-callout="related"], [data-callout="sources"]) {
  margin: 0;
  padding: 0;
  border: 0;
  border-radius: 0;
  background: none;
  overflow: visible;
  color: var(--darkgray);
}
.page[data-frame="garden"] .markdown-rendered .callout:is([data-callout="related"], [data-callout="sources"]) .callout-icon {
  display: none;
}
.page[data-frame="garden"] .markdown-rendered .callout:is([data-callout="related"], [data-callout="sources"]) .callout-title {
  padding: 0;
  margin: 0 0 0.9rem;
  color: var(--gray);
  font-family: var(--headerFont);
  font-size: 0.78rem;
  font-weight: 600;
  letter-spacing: 0.14em;
  text-transform: uppercase;
}
.page[data-frame="garden"] .markdown-rendered .callout:is([data-callout="related"], [data-callout="sources"]) .callout-title-inner,
.page[data-frame="garden"] .markdown-rendered .callout:is([data-callout="related"], [data-callout="sources"]) .callout-title p {
  margin: 0;
  color: var(--gray);
}
.page[data-frame="garden"] .markdown-rendered .callout:is([data-callout="related"], [data-callout="sources"]) .callout-content {
  padding: 0;
}

/* Related notes read as navigation: one button per note. */
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] {
  margin-top: 4rem;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] ul {
  display: flex;
  flex-wrap: wrap;
  gap: 0.75rem;
  margin: 0;
  padding: 0;
  list-style: none;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] li {
  margin: 0;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] a {
  display: inline-flex;
  align-items: center;
  gap: 0.6rem;
  padding: 0.65rem 1rem;
  border: 1px solid var(--lightgray);
  border-radius: 8px;
  color: var(--dark);
  font-family: var(--headerFont);
  font-size: 0.95rem;
  line-height: 1.3;
  text-decoration: none;
  transition: border-color 0.15s ease, background-color 0.15s ease;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] a::after {
  content: "\\2192";
  color: var(--secondary);
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] a:hover {
  border-color: var(--secondary);
  background: var(--highlight);
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="related"] a:focus-visible {
  outline: 2px solid var(--secondary);
  outline-offset: 2px;
}

/* Sources: small, grey, at the end of the note. */
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="sources"] {
  margin-top: 3rem;
  padding-top: 1.5rem;
  border-top: 1px solid var(--lightgray);
  font-size: 0.8125rem;
  line-height: 1.5;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="sources"] ol {
  margin: 0;
  padding-left: 1.4em;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="sources"] li + li {
  margin-top: 0.35em;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="sources"] a {
  color: var(--gray);
  overflow-wrap: anywhere;
}
.page[data-frame="garden"] .markdown-rendered .callout[data-callout="sources"] a:hover {
  color: var(--secondary);
}

/* Footer with the thread divider */
.page[data-frame="garden"] footer[data-role="site-footer"] {
  margin-top: 4rem;
  color: var(--darkgray);
  font-size: 0.875rem;
}
.page[data-frame="garden"] footer[data-role="site-footer"] svg {
  display: block;
  width: 100%;
  height: 1.5rem;
  margin-bottom: 1rem;
  color: var(--secondary);
}
.page[data-frame="garden"] footer[data-role="site-footer"] p {
  margin: 0;
}
.page[data-frame="garden"] footer[data-role="site-footer"] a {
  display: inline-block;
  padding: 0.5rem 0;
  margin: -0.5rem 0;
  color: inherit;
  font-weight: inherit;
  text-decoration: underline;
  text-decoration-thickness: 1px;
  text-underline-offset: 0.2em;
}

/* Home */
.page[data-frame="garden"] .garden-home header[data-role="site-header"] {
  padding: clamp(2rem, 8vw, 5rem) 0 clamp(1.5rem, 5vw, 3rem);
}
.page[data-frame="garden"] .garden-home header[data-role="site-header"] h1 {
  margin: 0 0 0.75rem;
  font-family: var(--headerFont);
  font-size: clamp(2.6rem, 8vw, 4.5rem);
  line-height: 1;
  letter-spacing: -0.03em;
}
.page[data-frame="garden"] [data-role="tagline"] {
  margin: 0;
  font-size: clamp(1.1rem, 2.2vw, 1.3rem);
  line-height: 1.5;
  color: var(--darkgray);
}
.page[data-frame="garden"] .garden-home section {
  margin-top: clamp(2.5rem, 7vw, 4rem);
}
/* Section headings are real headings, a step above the note summaries. */
.page[data-frame="garden"] .garden-home section > h2 {
  margin: 0 0 1.25rem;
  font-family: var(--headerFont);
  font-size: 1.125rem;
  font-weight: 700;
  letter-spacing: -0.01em;
  color: var(--dark);
}
.page[data-frame="garden"] .garden-home ul {
  list-style: none;
  margin: 0;
  padding: 0;
}
.page[data-frame="garden"] .garden-home [data-role="note"] time {
  display: block;
  font-family: var(--headerFont);
  font-size: 0.85rem;
  color: var(--gray);
}
.page[data-frame="garden"] .garden-home [data-role="note-title"] {
  display: block;
  font-family: var(--headerFont);
  font-size: clamp(1.2rem, 2.4vw, 1.45rem);
  font-weight: 700;
  line-height: 1.25;
  letter-spacing: -0.01em;
  color: var(--secondary);
  background: none;
  text-decoration: underline;
  text-decoration-thickness: 1px;
  text-underline-offset: 0.2em;
}
.page[data-frame="garden"] .garden-home [data-role="note-title"]:hover {
  text-decoration-thickness: 3px;
}
.page[data-frame="garden"] .garden-home [data-role="note-title"]:focus-visible {
  outline: 2px solid var(--secondary);
  outline-offset: 3px;
}
.page[data-frame="garden"] .garden-home [data-role="note"] [data-role="summary"] {
  margin: 0.4rem 0 0;
  font-size: 1rem;
  line-height: 1.55;
}

/* Pinned cards */
.page[data-frame="garden"] .garden-home [data-section="pinned"] ul {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 24rem), 1fr));
  gap: 2.25rem 1.75rem;
}
.page[data-frame="garden"] img[data-role="card-cover"] {
  display: block;
  width: 100%;
  aspect-ratio: 16 / 9;
  object-fit: cover;
  margin: 0 0 0.9rem;
  border-radius: 4px;
  background: var(--lightgray);
}

/* Chronological list */
.page[data-frame="garden"] .garden-home [data-section="list"] [data-role="note"] {
  padding: 1.25rem 0;
  border-top: 1px solid var(--lightgray);
}
@media (min-width: 640px) {
  .page[data-frame="garden"] .garden-home [data-section="list"] [data-role="note"] {
    display: grid;
    grid-template-columns: 9rem 1fr;
    column-gap: 1.5rem;
  }
  .page[data-frame="garden"] .garden-home [data-section="list"] [data-role="note"] time {
    grid-row: 1 / span 2;
    padding-top: 0.35rem;
  }
  .page[data-frame="garden"] .garden-home [data-section="list"] [data-role="note"] > :not(time) {
    grid-column: 2;
  }
}

/* Growing thread: progress along the top edge while reading */
.page[data-frame="garden"] div[data-role="progress"] {
  position: fixed;
  inset: 0 0 auto 0;
  height: 12px;
  z-index: 10;
  pointer-events: none;
  color: var(--secondary);
  background: var(--light);
}
.page[data-frame="garden"] div[data-role="progress"] svg {
  display: block;
  width: 100%;
  height: 100%;
  overflow: visible;
}
.page[data-frame="garden"] div[data-role="progress"] path {
  transition: opacity 0.4s ease;
}
@media (prefers-reduced-motion: reduce) {
  .page[data-frame="garden"] div[data-role="progress"] path {
    transition: none;
  }
}

/* Home: faint network behind the header */
.page[data-frame="garden"] .garden-home header[data-role="site-header"] {
  position: relative;
}
.page[data-frame="garden"] svg[data-role="network"] {
  position: absolute;
  inset: 0 0 auto 0;
  width: 100%;
  /* Shorter on phones so the lines stay behind the header, not the first section. */
  height: clamp(10rem, 40vw, 18rem);
  z-index: -1;
  color: var(--secondary);
  opacity: 0.3;
  pointer-events: none;
  -webkit-mask-image: linear-gradient(to bottom, #000 25%, transparent 100%);
  mask-image: linear-gradient(to bottom, #000 25%, transparent 100%);
}

/* Home: the newest pinned note is the feature */
.page[data-frame="garden"] .garden-home [data-section="pinned"] ul {
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 15rem), 1fr));
}
.page[data-frame="garden"] .garden-home [data-featured="true"] {
  grid-column: 1 / -1;
}
.page[data-frame="garden"] .garden-home [data-featured="true"] img[data-role="card-cover"] {
  aspect-ratio: 2 / 1;
  margin-bottom: 1.25rem;
}
.page[data-frame="garden"] .garden-home [data-featured="true"] [data-role="note-title"] {
  font-size: clamp(1.7rem, 4.2vw, 2.5rem);
  line-height: 1.12;
  letter-spacing: -0.02em;
}
.page[data-frame="garden"] .garden-home [data-featured="true"] [data-role="summary"] {
  margin-top: 0.6rem;
  font-size: clamp(1.05rem, 2vw, 1.25rem);
}

/* Home: tag cards. Compact like a filter; an open card takes the full row and drops down. */
.page[data-frame="garden"] .garden-home {
  interpolate-size: allow-keywords;
}
.page[data-frame="garden"] .garden-home [data-section="tags"] > ul {
  display: flex;
  flex-wrap: wrap;
  gap: 0.6rem;
}
/* Without this the card snaps narrow on close while its content is still collapsing. */
.page[data-frame="garden"] .garden-home [data-section="tags"] > ul > li {
  transition: flex-basis 0.35s cubic-bezier(0.16, 1, 0.3, 1);
}
.page[data-frame="garden"] .garden-home [data-section="tags"] > ul > li:has(> details[open]) {
  flex-basis: 100%;
}
.page[data-frame="garden"] details[data-role="tag-card"] {
  /* At least 3:1 against the page, so the closed card still reads as a control. */
  border: 1px solid color-mix(in srgb, var(--gray) 75%, var(--light));
  border-radius: 4px;
  background: var(--light);
  transition: border-color 0.2s ease;
}
.page[data-frame="garden"] details[data-role="tag-card"][open] {
  border-color: var(--secondary);
}
@media (hover: hover) {
  .page[data-frame="garden"] details[data-role="tag-card"]:hover {
    border-color: var(--secondary);
  }
}
.page[data-frame="garden"] details[data-role="tag-card"] > summary {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  gap: 0.75rem;
  padding: 0.45rem 0.85rem;
  cursor: pointer;
  list-style: none;
}
.page[data-frame="garden"] details[data-role="tag-card"] > summary::-webkit-details-marker {
  display: none;
}
.page[data-frame="garden"] details[data-role="tag-card"] > summary:focus-visible {
  outline: 2px solid var(--secondary);
  outline-offset: 3px;
  border-radius: 4px;
}
.page[data-frame="garden"] [data-role="tag-name"] {
  font-family: var(--headerFont);
  font-size: 0.95rem;
  font-weight: 600;
  color: var(--dark);
}
.page[data-frame="garden"] [data-role="tag-count"] {
  font-size: 0.9rem;
  font-variant-numeric: tabular-nums;
  color: var(--secondary);
}
.page[data-frame="garden"] details[data-role="tag-card"] > ul {
  padding: 0 0.85rem 0.75rem;
}
.page[data-frame="garden"] details[data-role="tag-card"] [data-role="note"] {
  padding: 0.75rem 0;
  border-top: 1px solid var(--lightgray);
}
.page[data-frame="garden"] details[data-role="tag-card"]::details-content {
  block-size: 0;
  overflow: hidden;
  transition:
    block-size 0.35s cubic-bezier(0.16, 1, 0.3, 1),
    content-visibility 0.35s allow-discrete;
}
.page[data-frame="garden"] details[data-role="tag-card"][open]::details-content {
  block-size: auto;
}
@media (prefers-reduced-motion: reduce) {
  .page[data-frame="garden"] details[data-role="tag-card"]::details-content,
  .page[data-frame="garden"] .garden-home [data-section="tags"] > ul > li {
    transition: none;
  }
}
/* Cards reopened from the tab's memory appear already open: no drop-down on arrival. */
.page[data-frame="garden"] [data-section="tags"][data-restoring] details[data-role="tag-card"]::details-content,
.page[data-frame="garden"] [data-section="tags"][data-restoring] > ul > li {
  transition: none !important;
}
/* Browser surfaces: they ship with the page, so they follow its palette too. */
:root[saved-theme="dark"] {
  color-scheme: dark;
}
:root[saved-theme="light"] {
  color-scheme: light;
}
html {
  -webkit-text-size-adjust: 100%;
  text-size-adjust: 100%;
}
.page[data-frame="garden"] ::selection {
  background: color-mix(in srgb, var(--secondary) 24%, var(--light));
  color: var(--dark);
}
.page[data-frame="garden"] a:focus-visible {
  outline: 2px solid var(--secondary);
  outline-offset: 3px;
  border-radius: 2px;
}
:root[saved-theme="dark"] .page[data-frame="garden"] svg[data-role="network"] {
  opacity: 0.25;
}
@media (prefers-reduced-motion: reduce) {
  html {
    scroll-behavior: auto;
  }
}
`
