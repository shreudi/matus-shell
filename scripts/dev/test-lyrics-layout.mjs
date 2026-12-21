#!/usr/bin/env node
// Tiny self-check for LyricsLayout.js cue handling.
//
// Run from the repo root:  node scripts/dev/test-lyrics-layout.mjs
//
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const require = createRequire(import.meta.url);
const srcPath = new URL(
  "../../quickshell/Modules/Bar/Popout/Dashboard/Music/LyricsLayout.js",
  import.meta.url,
);
let src = readFileSync(fileURLToPath(srcPath), "utf8");
// QML library marker has no Node meaning; drop it for evaluation.
src = src.replace(/^\s*\.pragma library\s*$/m, "");
const ctx = { Math, console };
vm.createContext(ctx);
vm.runInContext(src, ctx);
const { buildItems, centreItem, cueSpans, synthesizeCues, layoutRows, rowSegments, smoothEdge, fillEdge, wordProgress, isRtl } = ctx;

let failures = 0;
function check(name, actual, expected) {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a === e) {
    console.log(`PASS ${name}`);
  } else {
    failures++;
    console.log(`FAIL ${name}\n  actual:   ${a}\n  expected: ${e}`);
  }
}

// Case 1: duplicate start times in Kugou order.
{
  const part = {
    x: "hello world",
    t: 10,
    e: 14,
    w: [
      { t: 10, e: 10, x: " " },
      { t: 10, e: 11, x: "hello " },
      { t: 11, e: 14, x: "world" },
    ],
  };
  const spans = cueSpans(part);
  check("duplicate: space cue ends at next cue start", spans[0].e, 10);
  check("duplicate: hello cue ends at its word end", spans[1].e, 11);
  check("duplicate: world cue ends at line end", spans[2].e, 14);
}

// Case 2: zero-duration cue on an open-ended line.
{
  const part = { x: "abc", t: 5, e: Infinity, w: [{ t: 5, e: 5, x: "abc" }] };
  const spans = cueSpans(part);
  const segments = rowSegments(
    part.x,
    { start: 0, end: 3 },
    spans,
    (t) => t.length,
  );
  const edge = fillEdge(segments, 5, true, 0);
  check("zero-duration: fill completes at start", edge, 3);
  check(
    "synthesize: end<=start gives no cues",
    synthesizeCues("hello", 10, 10),
    [],
  );
}

// Case 3: buildItems inserts a break only when the gap exceeds breakGap.
{
  const items = buildItems(
    [
      { t: 0, e: 5, move: 1 },
      { t: 20, e: 25, move: 2 },
    ],
    5,
  );
  check("buildItems: gap over breakGap inserts a break", items.map((i) => i.kind), ["line", "break", "line"]);
  check("buildItems: break spans the gap", [items[1].t, items[1].e], [5, 20]);
  const exact = buildItems(
    [
      { t: 0, e: 5, move: 1 },
      { t: 10, e: 15, move: 2 },
    ],
    5,
  );
  check("buildItems: gap equal to breakGap is no break", exact.map((i) => i.kind), ["line", "line"]);
  const open = buildItems(
    [
      { t: 0, e: Infinity, move: 1 },
      { t: 10, e: 15, move: 2 },
    ],
    5,
  );
  check("buildItems: Infinity end does not advance previousEnd", open.map((i) => i.kind), ["line", "break", "line"]);
  check("buildItems: break after open-ended line starts at 0", open[1].t, 0);
}

// Case 4: centreItem precedence between breaks, lines and followIndex.
{
  const items = [
    { kind: "line", line: 0, t: 0, e: 5 },
    { kind: "break", line: 1, t: 5, e: 20 },
    { kind: "line", line: 1, t: 20, e: 25 },
  ];
  check("centreItem: break being played wins over prior line", centreItem(items, 10, 0), 1);
  check("centreItem: following line wins over break", centreItem(items, 25, 1), 2);
  const sparse = [
    { kind: "line", line: 0, t: 0, e: 5 },
    { kind: "line", line: 1, t: 100, e: 105 },
  ];
  check("centreItem: followIndex pulls a future line in early", centreItem(sparse, 50, 1), 1);
  check("centreItem: without followIndex the future line waits", centreItem(sparse, 50, 0), 0);
}

// Case 5: layoutRows wraps on spaces and breaks spaceless text by character.
{
  const advance = (t) => t.length * 10;
  check(
    "layoutRows: wraps words onto separate rows",
    layoutRows("aaa bbb ccc", [], 35, advance).map((r) => r.text),
    ["aaa", "bbb", "ccc"],
  );
  check(
    "layoutRows: spaceless token breaks between characters",
    layoutRows("aaaaaa", [{ start: 0, end: 6, t: 0, e: 6 }], 35, advance).map((r) => r.text),
    ["aaa", "aaa"],
  );
}

// Case 6: rowSegments splits a cue's time in proportion across rows.
{
  const segments = rowSegments("abcd", { start: 2, end: 4 }, [{ start: 0, end: 4, t: 0, e: 4 }], (t) => t.length);
  check("rowSegments: split cue keeps proportional time", segments, [{ x0: 0, x1: 2, t: 2, e: 4 }]);
}

// Case 7: fillEdge lead, smoothEdge 7-tap weighting, isRtl.
{
  check("fillEdge: lead starts before first glyph", fillEdge([{ x0: 0, x1: 20, t: 0, e: 10 }], -1, true, 5), -5);
  check("fillEdge: lead extends the sweep", fillEdge([{ x0: 0, x1: 20, t: 0, e: 10 }], 5, true, 5), 7.5);
  check("smoothEdge: linear sweep averages to its centre", smoothEdge([{ x0: 0, x1: 70, t: 0, e: 70 }], 35, 0, 60), 35);
  check("isRtl: digits then Latin is LTR", isRtl("123 abc"), false);
  check("isRtl: digits then Hebrew is RTL", isRtl("123 \u05d0"), true);
  check("isRtl: digits then CJK is LTR", isRtl("123 \u4e00"), false);
  check("isRtl: empty is LTR", isRtl(""), false);
}

// Case 8: layoutRows words + wordProgress syllable sweep.
{
  const advance = (t) => t.length * 10;
  const spans = cueSpans({
    x: "rhythm now",
    t: 1,
    e: 4,
    w: [
      { t: 1, e: 2, x: "rhy" },
      { t: 2, e: 3, x: "thm " },
      { t: 3, e: 4, x: "now" },
    ],
  });
  const rows = layoutRows("rhythm now", spans, 200, advance);
  check("layoutRows: extracts word texts", rows[0].words.map((w) => w.text), ["rhythm", "now"]);
  check("layoutRows: preserves trailing gap on first word", [rows[0].words[0].trailingGap, rows[0].words[1].trailingGap], [10, 0]);
  check("wordProgress: before start is 0", wordProgress(rows[0].words[0], 0.5), 0);
  check("wordProgress: midpoint of first half syllable", wordProgress(rows[0].words[0], 2), 0.5);
  check("wordProgress: after end is 1", wordProgress(rows[0].words[0], 3.5), 1);
}

// Case 9: single-word non-CJK syllable lines, CJK cue wrapping, and whitespace-only token skipping.
{
  const advance = (t) => t.length * 10;
  const singleSpans = cueSpans({
    x: " Hallelujah ",
    t: 1,
    e: 5,
    w: [
      { t: 1, e: 1, x: " " },
      { t: 1, e: 2, x: "Hal" },
      { t: 2, e: 3, x: "le" },
      { t: 3, e: 4, x: "lu" },
      { t: 4, e: 5, x: "jah " },
    ],
  });
  const singleRows = layoutRows(" Hallelujah ", singleSpans, 200, advance);
  check("layoutRows: non-CJK single word stays one word", singleRows[0].words.map((w) => w.text), ["Hallelujah"]);
  check("layoutRows: non-CJK single word keeps all syllable segments", singleRows[0].words[0].segments.length, 4);
  check("wordProgress: non-CJK single word midpoint", wordProgress(singleRows[0].words[0], 3), 0.5);

  const wrappedRows = layoutRows("Hallelujah", cueSpans({
    x: "Hallelujah",
    t: 1,
    e: 5,
    w: [
      { t: 1, e: 2, x: "Hal" },
      { t: 2, e: 3, x: "le" },
      { t: 3, e: 4, x: "lu" },
      { t: 4, e: 5, x: "jah" },
    ],
  }), 50, advance);
  check("layoutRows: oversized non-CJK single word wraps at maxWidth", wrappedRows.map((r) => r.text), ["Halle", "lujah"]);
  check("layoutRows: wrapped pieces keep overlapping syllable segments", [wrappedRows[0].words[0].segments.length, wrappedRows[1].words[0].segments.length], [2, 2]);

  const cjkSpans = cueSpans({
    x: " 你好世界",
    t: 0,
    e: 4,
    w: [
      { t: 0, e: 0, x: " " },
      { t: 0, e: 1, x: "你" },
      { t: 1, e: 2, x: "好" },
      { t: 2, e: 3, x: "世" },
      { t: 3, e: 4, x: "界" },
    ],
  });
  const cjkRows = layoutRows(" 你好世界", cjkSpans, 25, advance);
  check("layoutRows: CJK skips leading space cue and wraps between cues", cjkRows.map((r) => r.words.map((w) => w.text)), [["你", "好"], ["世", "界"]]);

  const blankRows = layoutRows("\u00a0", [], 200, advance);
  check("layoutRows: whitespace-only text keeps row height but skips words", [blankRows.length, blankRows[0].words.length], [1, 0]);
}

if (failures > 0) {
  console.log(`${failures} failure(s)`);
  process.exit(1);
}
console.log("all passed");
