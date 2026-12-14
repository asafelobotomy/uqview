.pragma library

// The PDF view's pure rules: zoom, where each page sits, which page is in view, search hits and
// the page box. No Qt calls, so tests/gui/pdf.test.mjs runs it under Node.

// 100 % shows a page at its printed size on a 96 dpi screen: 96 pixels per inch, 72 points.
var PX_PER_PT = 96 / 72;
var GAP = 12;      // between pages, and around them
var MIN = 0.1;     // zoom, 1 = 100 %
var MAX = 4;
var STEPS = [0.1, 0.25, 0.33, 0.5, 0.67, 0.75, 0.8, 0.9, 1, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4];

function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

// The widest and tallest page, in points ([w, h] pairs).
function widest(pages) {
    var w = 0;
    for (var i = 0; i < pages.length; i++)
        w = Math.max(w, pages[i][0]);
    return w;
}
function tallest(pages) {
    var h = 0;
    for (var i = 0; i < pages.length; i++)
        h = Math.max(h, pages[i][1]);
    return h;
}

// The zoom (1 = 100 %) for a mode in a view of (vw, vh) pixels: "width" fits the widest page's
// width, "page" fits a whole page, "auto" is fit-width but never past 100 %.
function fitZoom(mode, pages, vw, vh) {
    var w = widest(pages), h = tallest(pages);
    if (!(w > 0 && h > 0 && vw > 0 && vh > 0))
        return 1;
    var byWidth = (vw - 2 * GAP) / (w * PX_PER_PT);
    var byPage = Math.min(byWidth, (vh - 2 * GAP) / (h * PX_PER_PT));
    var z = mode === "page" ? byPage : (mode === "auto" ? Math.min(byWidth, 1) : byWidth);
    return clamp(z, MIN, MAX);
}

// The next zoom step up (dir 1) or down (dir -1) from z.
function stepZoom(z, dir) {
    if (dir > 0) {
        for (var i = 0; i < STEPS.length; i++)
            if (STEPS[i] > z * 1.001)
                return STEPS[i];
        return MAX;
    }
    for (var j = STEPS.length - 1; j >= 0; j--)
        if (STEPS[j] < z / 1.001)
            return STEPS[j];
    return MIN;
}

// Where every page goes at zoom z: {tops, heights, widths, height (all of it), width}.
function layout(pages, z) {
    var k = z * PX_PER_PT, y = GAP, w = 0;
    var tops = [], heights = [], widths = [];
    for (var i = 0; i < pages.length; i++) {
        var pw = Math.round(pages[i][0] * k), ph = Math.round(pages[i][1] * k);
        tops.push(y);
        heights.push(ph);
        widths.push(pw);
        y += ph + GAP;
        w = Math.max(w, pw);
    }
    return { tops: tops, heights: heights, widths: widths, height: y, width: w + 2 * GAP };
}

// The page at y (in the layout's pixels): the last page that starts at or above it.
function pageAt(tops, y) {
    var lo = 0, hi = tops.length - 1;
    if (hi < 0)
        return -1;
    while (lo < hi) {
        var mid = (lo + hi + 1) >> 1;
        if (tops[mid] <= y)
            lo = mid;
        else
            hi = mid - 1;
    }
    return lo;
}

// The pages from y0 to y1 (inclusive), as [first, last].
function visible(lay, y0, y1) {
    if (lay.tops.length === 0)
        return [0, -1];
    return [pageAt(lay.tops, y0), pageAt(lay.tops, y1)];
}

// The page "you are on": the one under a line a third of the way down the view.
function current(lay, contentY, viewH) {
    return Math.max(0, pageAt(lay.tops, contentY + viewH / 3));
}

// A place in the document that survives a zoom: page and how far down it (0..1).
function anchor(lay, y) {
    var p = pageAt(lay.tops, y);
    if (p < 0)
        return { page: 0, frac: 0 };
    var h = lay.heights[p] || 1;
    return { page: p, frac: clamp((y - lay.tops[p]) / h, 0, 1 + GAP / h) };
}
function yOf(lay, a) {
    if (a.page < 0 || a.page >= lay.tops.length)
        return 0;
    return lay.tops[a.page] + a.frac * lay.heights[a.page];
}

// The search hits on page p, in the order found (hits: [{page, x, y, w, h}]).
function hitsOn(hits, p) {
    var out = [];
    for (var i = 0; i < hits.length; i++)
        if (hits[i].page === p)
            out.push({ i: i, x: hits[i].x, y: hits[i].y, w: hits[i].w, h: hits[i].h });
    return out;
}

// The first hit at or after page p (wrapping); -1 for none.
function firstHitFrom(hits, p) {
    if (hits.length === 0)
        return -1;
    for (var i = 0; i < hits.length; i++)
        if (hits[i].page >= p)
            return i;
    return 0;
}

// "Page 3 of 12".
function pageLabel(i, n) {
    return n > 0 ? "Page " + (i + 1) + " of " + n : "";
}

// The page a typed number goes to (1-based text, 0-based answer), or -1.
function parsePage(text, n) {
    var v = parseInt(String(text).trim(), 10);
    if (isNaN(v) || v < 1 || n < 1)
        return -1;
    return Math.min(v, n) - 1;
}

// The page's paper size by name when it is a common one (points, either way round), else in mm.
var PAPERS = [["A3", 842, 1191], ["A4", 595, 842], ["A5", 420, 595], ["Letter", 612, 792],
              ["Legal", 612, 1008], ["Tabloid", 792, 1224]];
function paperName(w, h) {
    var a = Math.min(w, h), b = Math.max(w, h);
    for (var i = 0; i < PAPERS.length; i++)
        if (Math.abs(PAPERS[i][1] - a) <= 3 && Math.abs(PAPERS[i][2] - b) <= 3)
            return PAPERS[i][0] + (w > h ? " landscape" : "");
    var mm = 25.4 / 72;
    return Math.round(w * mm) + " × " + Math.round(h * mm) + " mm";
}

// Only web and mail links open from a PDF; anything else (files, scripts) is ignored.
function safeUrl(u) {
    return /^(https?:\/\/|mailto:)/i.test(String(u || ""));
}

// The PDF's own title when it says something: not empty, not a placeholder like "untitled", and
// not the name of the program's document ("Microsoft Word - report.docx").
function usefulTitle(t) {
    t = String(t || "").trim();
    if (/^(untitled|unknown|none|title|\(?anonymous\)?)$/i.test(t) || /^microsoft \w+ - /i.test(t))
        return "";
    return t;
}

// "3 of 17", "No matches", or "" before a search.
function hitLabel(i, n, searched) {
    if (!searched)
        return "";
    return n === 0 ? "No matches" : (i + 1) + " of " + n;
}

// A PDF's date (ISO text) for the details: "2 Dec 2026".
function formatDay(iso) {
    if (!iso)
        return "";
    var d = new Date(iso);
    if (isNaN(d.getTime()))
        return "";
    var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    return d.getDate() + " " + months[d.getMonth()] + " " + d.getFullYear();
}

// The link to pick next on a page of `count` links: from `at` (-1: none yet) one step `d` (+1 or -1), wrapping round.
function nextLink(at, count, d) {
    if (count <= 0)
        return -1;
    return at < 0 ? (d > 0 ? 0 : count - 1) : (at + d + count) % count;
}

if (typeof module !== "undefined")
    module.exports = { PX_PER_PT: PX_PER_PT, GAP: GAP, MIN: MIN, MAX: MAX, clamp: clamp, fitZoom: fitZoom, stepZoom: stepZoom, layout: layout, pageAt: pageAt, visible: visible, current: current, anchor: anchor, yOf: yOf, hitsOn: hitsOn, firstHitFrom: firstHitFrom, pageLabel: pageLabel, parsePage: parsePage, paperName: paperName, safeUrl: safeUrl, usefulTitle: usefulTitle, hitLabel: hitLabel, formatDay: formatDay, nextLink: nextLink };
