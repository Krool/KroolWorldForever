// A small reader for the Lua-looking data files Loot Browser's generator takes from other projects
// (AllTheThings' .contrib/.db/forever files: `e(3403, { creatureID = 255391, groups = { i(276732), ... } })`).
// It only PARSES text: nothing is executed, nothing is loaded as code. Anything it does not
// understand throws, so a format change in a source stops the generator instead of skewing the data.
//
//   parse(text) -> [ top-level expressions ]
//   a call is { fn, args }, a table { arr, map }, an identifier or dotted name { id }; strings and
//   numbers are plain JS values; any other operator expression is { expr: "<text>" }.
"use strict";

function strip(src) {
  // Comments out, string contents kept: one pass so a `--` inside a string is not a comment.
  let out = "";
  let i = 0;
  const n = src.length;
  while (i < n) {
    const c = src[i];
    if (c === '"' || c === "'") {
      let j = i + 1;
      while (j < n && src[j] !== c) j += src[j] === "\\" ? 2 : 1;
      out += src.slice(i, j + 1);
      i = j + 1;
    } else if (c === "[" && /^\[=*\[/.test(src.slice(i, i + 12))) {
      const lvl = src.slice(i).match(/^\[(=*)\[/)[1];
      const end = src.indexOf("]" + lvl + "]", i);
      if (end < 0) throw new Error("unterminated long string");
      out += src.slice(i, end + lvl.length + 2);
      i = end + lvl.length + 2;
    } else if (c === "-" && src[i + 1] === "-") {
      const m = src.slice(i + 2, i + 14).match(/^\[(=*)\[/);
      if (m) {
        const end = src.indexOf("]" + m[1] + "]", i + 2);
        if (end < 0) { i = n; break; } // an unterminated block comment runs to the end, as Lua does
        i = end + m[1].length + 2;
      } else {
        while (i < n && src[i] !== "\n") i++;
      }
      out += " ";
    } else {
      out += c;
      i++;
    }
  }
  return out;
}

function parse(text) {
  const s = strip(text);
  let p = 0;
  const vars = new Map(); // `local NAME = value` at the top level
  const ws = () => { while (p < s.length && /\s/.test(s[p])) p++; };
  const fail = (m) => { throw new Error(`${m} at ${p}: ${JSON.stringify(s.slice(Math.max(0, p - 40), p + 40))}`); };

  function str() {
    const q = s[p];
    if (q === "[") {
      const lvl = s.slice(p).match(/^\[(=*)\[/)[1];
      const end = s.indexOf("]" + lvl + "]", p);
      const v = s.slice(p + lvl.length + 2, end);
      p = end + lvl.length + 2;
      return v;
    }
    let v = "";
    p++;
    while (s[p] !== q) {
      if (s[p] === "\\") {
        const e = s[p + 1];
        v += e === "n" ? "\n" : e === "t" ? "\t" : e;
        p += 2;
      } else v += s[p++];
    }
    p++;
    return v;
  }

  function primary() {
    ws();
    const c = s[p];
    if (c === undefined) fail("unexpected end");
    if (c === "{") return table();
    if (c === '"' || c === "'" || (c === "[" && /^\[=*\[/.test(s.slice(p, p + 12)))) return str();
    if (c === "-" || c === "~" || c === "#") { p++; const v = primary(); return typeof v === "number" && c === "-" ? -v : { expr: c + JSON.stringify(v) }; }
    if (c === "(") { p++; const v = expr(); ws(); if (s[p] !== ")") fail("expected )"); p++; return v; }
    const num = s.slice(p).match(/^(0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+)/);
    if (num) { p += num[0].length; return Number(num[0]); }
    const idm = s.slice(p).match(/^[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*/);
    if (!idm) fail("unexpected character");
    p += idm[0].length;
    if (idm[0] === "true") return true;
    if (idm[0] === "false") return false;
    if (idm[0] === "nil") return null;
    if (idm[0] === "function") { // skipped, never run: only its extent matters
      const re = /"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\[=*\[[\s\S]*?\]=*\]|\b(function|if|do|end)\b/g;
      re.lastIndex = p;
      let depth = 1, m;
      while (depth > 0 && (m = re.exec(s))) {
        if (m[1] === "end") depth--;
        else if (m[1]) depth++;
      }
      if (depth > 0) fail("unterminated function");
      p = re.lastIndex;
      return { id: "function" };
    }
    ws();
    if (s[p] === "(") {
      p++;
      const args = [];
      for (;;) {
        ws();
        if (s[p] === ")") { p++; break; }
        args.push(expr());
        ws();
        if (s[p] === ",") p++;
        else if (s[p] !== ")") fail("expected , or )");
      }
      return { fn: idm[0], args };
    }
    if (s[p] === "{" || s[p] === '"') { // f{...} and f"..." call forms
      return { fn: idm[0], args: [primary()] };
    }
    return vars.has(idm[0]) ? vars.get(idm[0]) : { id: idm[0] };
  }

  function expr() {
    let left = primary();
    for (;;) {
      ws();
      const m = s.slice(p).match(/^(\.\.|==|~=|<=|>=|and\b|or\b|[+\-*\/%^<>])/);
      if (!m) return left;
      p += m[0].length;
      const right = primary();
      left = { expr: JSON.stringify(left) + m[0] + JSON.stringify(right) };
    }
  }

  function table() {
    p++; // {
    const arr = [], map = {};
    for (;;) {
      ws();
      if (s[p] === "}") { p++; break; }
      const kv = s.slice(p).match(/^([A-Za-z_][A-Za-z0-9_]*)\s*=(?!=)/);
      if (kv) {
        p += kv[0].length;
        map[kv[1]] = expr();
      } else if (s[p] === "[" && !/^\[=*\[/.test(s.slice(p, p + 12))) {
        p++;
        const k = expr();
        ws();
        if (s[p] !== "]") fail("expected ]");
        p++;
        ws();
        if (s[p] !== "=") fail("expected =");
        p++;
        map["[" + (typeof k === "object" ? JSON.stringify(k) : k) + "]"] = expr();
      } else arr.push(expr());
      ws();
      if (s[p] === "," || s[p] === ";") p++;
      else if (s[p] !== "}") fail("expected , or }");
    }
    return { arr, map };
  }

  const out = [];
  for (;;) {
    ws();
    if (p >= s.length) break;
    if (s[p] === ";") { p++; continue; }
    const loc = s.slice(p).match(/^local\s+([A-Za-z_][A-Za-z0-9_]*)\s*=(?!=)/);
    if (loc) {
      p += loc[0].length;
      vars.set(loc[1], expr());
      continue;
    }
    const asg = s.slice(p).match(/^[A-Za-z_][A-Za-z0-9_.]*\s*=(?!=)/); // `ExportDB.X = [[...]]`: not data here
    if (asg) {
      p += asg[0].length;
      expr();
      continue;
    }
    out.push(expr());
  }
  return out;
}

// Dotted identifier text of a value ("TIMELINE.ADDED_1_60_1"), else "".
const idOf = (v) => (v && typeof v === "object" && typeof v.id === "string" ? v.id : "");

module.exports = { parse, idOf };
