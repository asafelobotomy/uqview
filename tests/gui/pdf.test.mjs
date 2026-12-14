// Tests for the PDF view's pure rules (crates/uqview/qml/pdf.js).
//   node --test 'tests/*/*.test.mjs'
import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { readFileSync, writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "..", "..", "crates", "uqview", "qml", "pdf.js"), "utf8").replace(/^\.pragma library$/m, "");
const dir = mkdtempSync(join(tmpdir(), "uqview-pdf-"));
writeFileSync(join(dir, "pdf.cjs"), src);
const P = createRequire(import.meta.url)(join(dir, "pdf.cjs"));

const A4 = [595, 842];
const pages = [A4, A4, [842, 595], A4];

test("fit modes", () => {
  // Width: the widest page (the landscape one) fills the view less the gaps.
  const w = P.fitZoom("width", pages, 1000, 700);
  assert.ok(Math.abs(w * 842 * P.PX_PER_PT - (1000 - 2 * P.GAP)) < 1e-6);
  // Page: the tallest page fits the height.
  const p = P.fitZoom("page", [A4], 2000, 700);
  assert.ok(Math.abs(p * 842 * P.PX_PER_PT - (700 - 2 * P.GAP)) < 1e-6);
  // Auto never goes past 100 %.
  assert.equal(P.fitZoom("auto", [A4], 3000, 900), 1);
  assert.ok(P.fitZoom("auto", [A4], 500, 900) < 1);
  assert.equal(P.fitZoom("width", [], 1000, 700), 1);
  // Clamped to the zoom range.
  assert.equal(P.fitZoom("width", [A4], 100000, 700), P.MAX);
});

test("zoom steps", () => {
  assert.equal(P.stepZoom(1, 1), 1.1);
  assert.equal(P.stepZoom(1, -1), 0.9);
  assert.equal(P.stepZoom(0.95, 1), 1);
  assert.equal(P.stepZoom(4, 1), P.MAX);
  assert.equal(P.stepZoom(0.1, -1), P.MIN);
});

test("layout, page at a place and anchoring", () => {
  const lay = P.layout(pages, 1);
  const h = Math.round(842 * P.PX_PER_PT);
  assert.equal(lay.tops[0], P.GAP);
  assert.equal(lay.tops[1], P.GAP + h + P.GAP);
  assert.equal(lay.widths[2], Math.round(842 * P.PX_PER_PT));
  assert.equal(lay.width, Math.round(842 * P.PX_PER_PT) + 2 * P.GAP);
  assert.equal(lay.height, lay.tops[3] + lay.heights[3] + P.GAP);
  assert.equal(P.pageAt(lay.tops, 0), 0);
  assert.equal(P.pageAt(lay.tops, lay.tops[2]), 2);
  assert.equal(P.pageAt(lay.tops, lay.tops[2] - 1), 1);
  assert.equal(P.pageAt(lay.tops, 1e9), 3);
  assert.equal(P.pageAt([], 10), -1);
  assert.deepEqual(P.visible(lay, lay.tops[1] + 5, lay.tops[2] + 5), [1, 2]);
  assert.equal(P.current(lay, lay.tops[1], 900), 1);
  // A spot halfway down page 1 stays halfway down page 1 at another zoom.
  const a = P.anchor(lay, lay.tops[1] + lay.heights[1] / 2);
  assert.equal(a.page, 1);
  assert.ok(Math.abs(a.frac - 0.5) < 1e-9);
  const big = P.layout(pages, 2);
  assert.ok(Math.abs(P.yOf(big, a) - (big.tops[1] + big.heights[1] / 2)) < 1e-9);
});

test("search hits", () => {
  const hits = [{ page: 0, x: 0.1, y: 0.1, w: 0.1, h: 0.02 }, { page: 2, x: 0.2, y: 0.5, w: 0.1, h: 0.02 }, { page: 2, x: 0.5, y: 0.5, w: 0.1, h: 0.02 }];
  assert.deepEqual(P.hitsOn(hits, 2).map((h) => h.i), [1, 2]);
  assert.deepEqual(P.hitsOn(hits, 1), []);
  assert.equal(P.firstHitFrom(hits, 1), 1);
  assert.equal(P.firstHitFrom(hits, 3), 0); // wraps to the start
  assert.equal(P.firstHitFrom([], 0), -1);
  assert.equal(P.hitLabel(0, 3, true), "1 of 3");
  assert.equal(P.hitLabel(-1, 0, true), "No matches");
  assert.equal(P.hitLabel(-1, 0, false), "");
});

test("pages, paper and words", () => {
  assert.equal(P.pageLabel(2, 12), "Page 3 of 12");
  assert.equal(P.parsePage("3", 12), 2);
  assert.equal(P.parsePage(" 99 ", 12), 11);
  assert.equal(P.parsePage("0", 12), -1);
  assert.equal(P.parsePage("x", 12), -1);
  assert.equal(P.paperName(595, 842), "A4");
  assert.equal(P.paperName(842, 595), "A4 landscape");
  assert.equal(P.paperName(612, 792), "Letter");
  assert.equal(P.paperName(283.5, 425.2), "100 × 150 mm");
  assert.equal(P.usefulTitle("  Annual report "), "Annual report");
  assert.equal(P.usefulTitle("untitled"), "");
  assert.equal(P.usefulTitle("Microsoft Word - report.docx"), "");
  assert.equal(P.usefulTitle(undefined), "");
  assert.equal(P.formatDay("2026-12-02T14:00:00Z"), "2 Dec 2026");
  assert.equal(P.formatDay(""), "");
});

test("only web and mail links open", () => {
  assert.ok(P.safeUrl("https://example.org/a"));
  assert.ok(P.safeUrl("mailto:someone@example.org"));
  assert.ok(!P.safeUrl("file:///etc/passwd"));
  assert.ok(!P.safeUrl("javascript:alert(1)"));
  assert.ok(!P.safeUrl(undefined));
});

test("L walks a page's links and wraps round", () => {
  assert.equal(P.nextLink(-1, 3, 1), 0);
  assert.equal(P.nextLink(-1, 3, -1), 2);
  assert.equal(P.nextLink(2, 3, 1), 0);
  assert.equal(P.nextLink(0, 3, -1), 2);
  assert.equal(P.nextLink(1, 3, 1), 2);
  assert.equal(P.nextLink(-1, 0, 1), -1);
});
