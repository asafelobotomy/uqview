// Tests for the uQview page (uq/pages/uqview/): logic.js and the manifest.
//   node --test 'tests/*/*.test.mjs'
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

import { loadLogic } from "./load-logic.mjs";
import { parseToml } from "./toml-lite.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const pageDir = join(here, "..", "..", "uq", "pages", "uqview");
const L = loadLogic(join(pageDir, "logic.js"));
const manifest = parseToml(readFileSync(join(pageDir, "page.toml"), "utf8"));
const qml = readFileSync(join(pageDir, "Page.qml"), "utf8");
const configRs = readFileSync(join(here, "..", "..", "crates", "uqview-core", "src", "config.rs"), "utf8");

test("the manifest is uq_api 3 and every command is used", () => {
  assert.equal(manifest.uq_api, 3);
  assert.equal(manifest.id, "uqview");
  for (const c of manifest.command) {
    assert.equal(c.argv[0], "/usr/bin/uqview");
    assert.ok(qml.includes(`"${c.id}"`), `command ${c.id} is never used`);
  }
});

test("config-set takes exactly the keys uqview knows", () => {
  const set = manifest.command.find((c) => c.id === "config-set");
  const keys = set.args[0].pattern.replace(/^\^\(|\)\$$/g, "").split("|").sort();
  const known = [...configRs.matchAll(/^\s+\("([a-z_]+)", (?:Some|None)/gm)].map((m) => m[1]).sort();
  assert.deepEqual(keys, known);
  for (const list of [L.SORTS, L.BACKGROUNDS, L.MARKUP_SAVES])
    for (const o of list) assert.match(o.value, new RegExp(set.args[1].pattern));
});

test("answers", () => {
  assert.equal(L.config({ error: "x" }), null);
  assert.deepEqual(L.config({ code: 0, output: { sort: "date" } }), { sort: "date" });
  assert.deepEqual(L.config({ code: 0, output: { ok: true, config: { sort: "size" } } }), { sort: "size" });
  assert.equal(L.problem({ code: 2, error: "exit 2", output: { ok: false, error: "sort must be one of: name" } }), "sort must be one of: name");
  assert.equal(L.problem({ error: "Cancelled", cancelled: true }), "");
  assert.equal(L.indexOf(L.BACKGROUNDS, "checker"), 2);
  assert.equal(L.indexOf(L.BACKGROUNDS, "nope"), 0);
});

test("the default app line", () => {
  assert.equal(L.defaultLine(L.defaultState({ code: 0, output: { default: true, current: "io.github.asafelobotomy.uqview.desktop" } })), "Pictures open in uQview.");
  assert.equal(L.defaultLine(L.defaultState({ code: 0, output: { default: false, current: "org.kde.gwenview.desktop" } })), "Pictures open in Gwenview.");
  assert.equal(L.defaultLine(L.defaultState({ code: 0, output: { default: false, current: "" } })), "No app is set to open pictures.");
  assert.equal(L.defaultLine(null), "Couldn't check which app opens pictures.");
  const both = L.defaultState({ code: 0, output: { default: true, current: "x", pdf: false, pdf_current: "okularApplication_pdf.desktop" } });
  assert.equal(L.defaultLine(both, true), "PDFs open in Okular.");
  assert.equal(L.defaultLine(both, false), "Pictures open in uQview.");
  assert.equal(L.defaultLine(L.defaultState({ code: 0, output: { default: true, current: "x", pdf: true } }), true), "PDFs open in uQview.");
  assert.equal(L.defaultLine(L.defaultState({ code: 0, output: { default: true } }), true), "No app is set to open PDFs.");
  assert.equal(L.defaultLine(null, true), "Couldn't check which app opens PDFs.");
});

test("changed names the default of each row that isn't at it", () => {
    const defaults = { sort: "name", wrap_around: true, background: "theme" };
    const now = { sort: "date", wrap_around: false, background: "theme", defaults };
    assert.deepEqual({ ...L.changed(now) }, { sort: "Name", wrap_around: "On" });
    assert.equal(L.defaultArg(now, "wrap_around"), "on");
    assert.equal(L.defaultArg(now, "sort"), "name");
    assert.deepEqual({ ...L.changed(null) }, {});
});
