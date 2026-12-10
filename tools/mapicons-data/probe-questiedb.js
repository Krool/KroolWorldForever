// Loads the owner's installed QuestieDB (Forever, baked mode) in a fengari state, outside the game,
// and runs a Lua script against it: what Map Icons' townsfolk would find, and how long the scan takes.
// A dev tool only: QuestieDB is another author's addon and is never copied into this repo or a test.
//
// Usage:  node tools\mapicons-data\probe-questiedb.js <script.lua> [QuestieDB folder]
// The script gets `lib` (QuestieDB's public table) and `clock()`.
"use strict";
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require(path.join(__dirname, "..", "test", "node_modules", "fengari"));

const script = process.argv[2];
const dir = process.argv[3] || "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/QuestieDB";
const tocText = fs.readFileSync(path.join(dir, "QuestieDB_Forever.toc"), "latin1");
const meta = new Map();
const files = [];
for (const line of tocText.split(/\r?\n/)) {
  const m = line.match(/^##\s*([^:]+):\s?(.*)$/);
  if (m) meta.set(m[1].trim().toLowerCase(), m[2]);
  else if (line.trim() && !line.startsWith("#")) files.push(line.trim().replace(/\\/g, "/"));
}

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
lua.lua_register(L, to_luastring("__meta"), (L) => {
  const key = to_jsstring(lua.lua_tolstring(L, 2)).toLowerCase();
  const v = meta.get(key);
  if (v === undefined) lua.lua_pushnil(L);
  else lua.lua_pushstring(L, to_luastring(v, true));
  return 1;
});
// C_EncodingUtil, as QuestieDB's baked reader uses it: base64, zlib, CBOR.
const zlib = require("zlib");
const bytesOf = (L, i) => Buffer.from(lua.lua_tolstring(L, i));
lua.lua_register(L, to_luastring("__b64"), (L) => { lua.lua_pushstring(L, new Uint8Array(Buffer.from(bytesOf(L, 1).toString("latin1"), "base64"))); return 1; });
lua.lua_register(L, to_luastring("__inflate"), (L) => {
  const b = bytesOf(L, 1);
  let out;
  try { out = zlib.inflateSync(b); } catch (e) { out = zlib.inflateRawSync(b); }
  lua.lua_pushstring(L, new Uint8Array(out));
  return 1;
});
function cborPush(L, b, pos) {
  const ib = b[pos++], major = ib >> 5, info = ib & 31;
  let val;
  const readLen = () => {
    if (info < 24) return info;
    if (info === 24) return b[pos++];
    if (info === 25) { const v = b.readUInt16BE(pos); pos += 2; return v; }
    if (info === 26) { const v = b.readUInt32BE(pos); pos += 4; return v; }
    if (info === 27) { const v = Number(b.readBigUInt64BE(pos)); pos += 8; return v; }
    throw new Error("cbor: indefinite length");
  };
  if (major === 0) { lua.lua_pushinteger(L, readLen()); }
  else if (major === 1) { lua.lua_pushinteger(L, -1 - readLen()); }
  else if (major === 2 || major === 3) { const n = readLen(); lua.lua_pushstring(L, new Uint8Array(b.subarray(pos, pos + n))); pos += n; }
  else if (major === 4) { const n = readLen(); lua.lua_createtable(L, n, 0); for (let i = 1; i <= n; i++) { pos = cborPush(L, b, pos); lua.lua_rawseti(L, -2, i); } }
  else if (major === 5) { const n = readLen(); lua.lua_createtable(L, 0, n); for (let i = 0; i < n; i++) { pos = cborPush(L, b, pos); pos = cborPush(L, b, pos); lua.lua_rawset(L, -3); } }
  else if (major === 6) { readLen(); pos = cborPush(L, b, pos); }
  else {
    if (info === 20) lua.lua_pushboolean(L, false);
    else if (info === 21) lua.lua_pushboolean(L, true);
    else if (info === 22 || info === 23) lua.lua_pushnil(L);
    else if (info === 25) { const h = b.readUInt16BE(pos); pos += 2; const e = (h >> 10) & 31, m = h & 1023; const v = e === 0 ? m * 2 ** -24 : e === 31 ? (m ? NaN : Infinity) : (m + 1024) * 2 ** (e - 25); lua.lua_pushnumber(L, h & 0x8000 ? -v : v); }
    else if (info === 26) { lua.lua_pushnumber(L, b.readFloatBE(pos)); pos += 4; }
    else if (info === 27) { lua.lua_pushnumber(L, b.readDoubleBE(pos)); pos += 8; }
    else throw new Error("cbor: simple " + info);
  }
  return pos;
}
lua.lua_register(L, to_luastring("__cbor"), (L) => { cborPush(L, bytesOf(L, 1), 0); return 1; });
lua.lua_register(L, to_luastring("__clock"), (L) => { lua.lua_pushnumber(L, performance.now() / 1000); return 1; });
lua.lua_register(L, to_luastring("__print"), (L) => { console.log(to_jsstring(lua.lua_tolstring(L, 1))); return 0; });
const prelude = `
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end __print(table.concat(t, " ")) end
clock = __clock
C_EncodingUtil = { DecodeBase64 = __b64, DecompressString = function(s) return __inflate(s) end, DeserializeCBOR = __cbor }
C_AddOns = { GetAddOnMetadata = function(_, key) return __meta(_, key) end, IsAddOnLoaded = function() return false end }
GetAddOnMetadata = C_AddOns.GetAddOnMetadata
GetLocale = function() return "enUS" end
GetBuildInfo = function() return "1.60.1", "71309", "Dec 4 2026", 16001 end
WOW_PROJECT_ID, WOW_PROJECT_CAMELOT = 18, 18
strsplit = function(sep, s) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do t[#t+1] = p end return unpack(t) end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert, tremove = table.insert, table.remove
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end }
C_Timer = { After = function(_, f) end, NewTicker = function() return { Cancel = function() end } end }
CreateFrame = function() local f = {} return setmetatable(f, { __index = function() return function() end end }) end
debugprofilestop = function() return __clock() * 1000 end
UnitFactionGroup = function() return "Alliance", "Alliance" end
UnitRace = function() return "Human", "Human", 1 end
UnitClass = function() return "Warrior", "WARRIOR", 1 end
UnitLevel = function() return 60 end
IsLoggedIn = function() return false end
UnitClassBase = function() return "WARRIOR", 1 end
UnitName = function() return "Probe" end
GetRealmName = function() return "" end
C_Seasons = { HasActiveSeason = function() return false end, GetActiveSeason = function() return nil end }
C_GameRules = { IsHardcoreActive = function() return false end }
`;
function run(code, name) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring("@" + name)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
    console.error("error in " + name + ": " + to_jsstring(lua.lua_tolstring(L, -1)));
    process.exit(1);
  }
}
run(prelude, "prelude");
run("__ns = {}", "ns");
for (const f of files) {
  const code = fs.readFileSync(path.join(dir, f), "latin1");
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code, true), null, to_luastring("@" + f)) !== 0) {
    console.error("syntax " + f + ": " + to_jsstring(lua.lua_tolstring(L, -1)));
    process.exit(1);
  }
  lua.lua_pushstring(L, to_luastring("QuestieDB"));
  lua.lua_getglobal(L, to_luastring("__ns"));
  if (lua.lua_pcall(L, 2, 0, 0) !== 0) {
    console.error("error in " + f + ": " + to_jsstring(lua.lua_tolstring(L, -1)));
    process.exit(1);
  }
}
run(`lib = (GetLibQuestieDB and GetLibQuestieDB(6, "probe")) or LibQuestieDB or __ns`, "lib");
run(fs.readFileSync(script, "utf8"), path.basename(script));
