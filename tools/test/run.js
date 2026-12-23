// Krool World Forever test runner.
// 1. Syntax-checks every file the TOC loads (Lua 5.1 grammar, the client's dialect).
// 2. For each feature folder here (tools/test/<feature>/ with stubs.lua + test.lua): a fresh
//    fengari state loads that folder's stubs, then the WHOLE bundle in TOC order (each file gets
//    the ("KroolWorldForever", root) varargs the client passes), then runs test.lua. Loading
//    every feature under every stub set also proves no feature does game work at file scope.
//    common.lua loads before each stubs.lua (the shared Secret() stub); a stubs.lua may build on
//    another suite's with __include("camp/stubs.lua").
// 3. A suite must report its checks ("N checks, M failed") and N must be above zero: a test.lua
//    that returns early cannot pass. Every feature must have a "/kw <key> off" check somewhere.
// Usage: node run.js [suite] [--verbose]. Passing lines ("ok: ...") print only with --verbose.
const fs = require("fs");
const path = require("path");
const luaparse = require("luaparse");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");

const addonDir = path.join(__dirname, "..", "..", "KroolWorldForever");
const toc = fs.readFileSync(path.join(addonDir, "KroolWorldForever_Forever.toc"), "utf8");
const files = toc
  .split(/\r?\n/)
  .map((l) => l.trim())
  .filter((l) => l && !l.startsWith("#"))
  .map((l) => l.replace(/\\/g, "/"));

let failed = false;
const sources = {};
for (const f of files) {
  sources[f] = fs.readFileSync(path.join(addonDir, f), "utf8");
  try {
    luaparse.parse(sources[f], { luaVersion: "5.1" });
  } catch (e) {
    console.log("SYNTAX FAIL: " + f + ": " + e.message);
    failed = true;
  }
}
if (failed) process.exit(1);
console.log(`syntax ok: ${files.length} files`);

// The one delete (CLAUDE.md, "Advice only"): DeleteCursorItem is called once, by Bags Full's DeleteNow, which
// only the player's click reaches. Any other use of the name (a call, an alias, a string for _G) fails here.
{
  const uses = [];
  const walk = (node, file, fn) => {
    if (!node || typeof node !== "object") return;
    if (Array.isArray(node)) return node.forEach((n) => walk(n, file, fn));
    if (node.type === "FunctionDeclaration" && node.identifier) {
      const id = node.identifier;
      fn = id.type === "Identifier" ? id.name : id.identifier ? id.identifier.name : fn;
    }
    const named = (node.type === "Identifier" && node.name === "DeleteCursorItem") ||
      (node.type === "StringLiteral" && /DeleteCursorItem/.test(node.raw));
    if (named) uses.push({ file, fn, line: node.loc.start.line, call: false });
    if (node.type === "CallExpression" || node.type === "StringCallExpression" || node.type === "TableCallExpression") {
      // Call(DeleteCursorItem) and DeleteCursorItem() both count as the call.
      const base = node.base, argsList = node.arguments || [];
      const direct = base && base.type === "Identifier" && base.name === "DeleteCursorItem";
      const passed = Array.isArray(argsList) && argsList.some((x) => x.type === "Identifier" && x.name === "DeleteCursorItem") &&
        !(base && base.type === "Identifier" && base.name === "type");
      if (direct || passed) uses.push({ file, fn, line: node.loc.start.line, call: true });
    }
    for (const k of Object.keys(node)) if (k !== "loc") walk(node[k], file, fn);
  };
  for (const f of files) walk(luaparse.parse(sources[f], { luaVersion: "5.1", locations: true }), f, null);
  const calls = uses.filter((u) => u.call);
  const stray = uses.filter((u) => u.file !== "Features/LeastValuable/BagsFull.lua" || u.fn !== "DeleteNow");
  if (calls.length !== 1 || stray.length > 0) {
    console.log("DELETE GUARD: DeleteCursorItem must be called exactly once, inside Bags Full's DeleteNow. Found:");
    for (const u of uses) console.log(`  ${u.file}:${u.line} in ${u.fn || "file scope"}${u.call ? " (call)" : ""}`);
    process.exit(1);
  }
  console.log("delete guard ok: one DeleteCursorItem call, in DeleteNow");
}

// Two slips the suites cannot see (0.68.2). A write to a global: every global the addon makes goes through _G and
// root.ID, so a bare one is a local declared too late or not at all (Skill-Up's dropPlaces). And `local a, b = x and
// f()`: an operator keeps only the call's first value, so b is always nil (two of Skill-Up's messages).
{
  const slips = [];
  const calls = (n) => !!n && (n.type === "CallExpression" || (n.type === "LogicalExpression" && (calls(n.left) || calls(n.right))));
  const walk = (node, file) => {
    if (!node || typeof node !== "object") return;
    if (Array.isArray(node)) return node.forEach((n) => walk(n, file));
    const at = () => file + ":" + node.loc.start.line;
    const isGlobal = (n) => n && n.type === "Identifier" && n.isLocal === false;
    if (node.type === "AssignmentStatement") for (const v of node.variables) if (isGlobal(v)) slips.push(`${at()} writes the global ${v.name}`);
    if (node.type === "FunctionDeclaration" && isGlobal(node.identifier)) slips.push(`${at()} writes the global function ${node.identifier.name}`);
    if ((node.type === "LocalStatement" || node.type === "AssignmentStatement") && node.init.length && node.variables.length > node.init.length) {
      const last = node.init[node.init.length - 1];
      if (last.type === "LogicalExpression" && calls(last)) slips.push(`${at()} gives several variables one value: and/or keeps only a call's first`);
    }
    for (const k of Object.keys(node)) if (k !== "loc") walk(node[k], file);
  };
  for (const f of files) walk(luaparse.parse(sources[f], { luaVersion: "5.1", locations: true, scope: true }), f);
  if (slips.length) {
    console.log("LUA SLIPS:");
    for (const s of slips) console.log("  " + s);
    process.exit(1);
  }
  console.log("lua slips ok: no global written, no call's values lost to and/or");
}

// Loot Browser's tabs: each Features/LootBrowser/Tab<Name>.lua has a lootbrowser/tab_<name>.lua, and test.lua's
// include list names every one (fengari cannot list a folder, so a new tab's checks could be skipped silently).
{
  const lbDir = path.join(addonDir, "Features", "LootBrowser");
  const testDir = path.join(__dirname, "lootbrowser");
  if (fs.existsSync(lbDir) && fs.existsSync(testDir)) {
    const tabs = fs.readdirSync(lbDir).filter((n) => /^Tab.+\.lua$/.test(n)).map((n) => n.slice(3, -4).toLowerCase());
    const tests = fs.readdirSync(testDir).filter((n) => /^tab_.+\.lua$/.test(n)).map((n) => n.slice(4, -4));
    const list = (fs.readFileSync(path.join(testDir, "test.lua"), "utf8").match(/for _, key in ipairs\(\{([^}]*)\}\) do\s*__include\("lootbrowser\/tab_"/) || [])[1] || "";
    const included = [...list.matchAll(/"([a-z]+)"/g)].map((m) => m[1]);
    const missing = tabs.filter((t) => !tests.includes(t)).map((t) => `no lootbrowser/tab_${t}.lua`)
      .concat(tests.filter((t) => !included.includes(t)).map((t) => `lootbrowser/test.lua does not include tab_${t}.lua`));
    if (missing.length) {
      console.log("TAB TESTS: " + missing.join("; "));
      process.exit(1);
    }
    console.log(`tab tests ok: ${tests.length} Loot Browser tabs`);
  }
}

// Build-specific data must match the build the API allowlist was made from: when a new client
// drops and the allowlist is rebuilt, this fails until the data is regenerated too.
const apiBuild = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "forever-api", "forever-api.json"), "utf8")).version;
const skillupBuild = (sources["Features/SkillUp/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
if (skillupBuild !== apiBuild) {
  console.log(`DATA STALE: Features/SkillUp/Data.lua is build ${skillupBuild}, the API allowlist is ${apiBuild}.`);
  console.log("  Regenerate it: see the header of tools/skillup-data/gen-skillup.js.");
  process.exit(1);
}
console.log(`data ok: Skill-Up recipes match build ${apiBuild}`);
// Reagent Uses' recipes are build data too. A bundle without that data file (a standalone TOC) skips it.
if (sources["Features/ReagentUses/Data.lua"] !== undefined) {
  const reagentsBuild = (sources["Features/ReagentUses/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (reagentsBuild !== apiBuild) {
    console.log(`DATA STALE: Features/ReagentUses/Data.lua is build ${reagentsBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/reagents-data/gen-data.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Reagent Uses recipes match build ${apiBuild}`);
}
// So are the boat and zeppelin routes: a new build can add one.
if (sources["Features/Transports/Data.lua"] !== undefined) {
  const transportsBuild = (sources["Features/Transports/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (transportsBuild !== apiBuild) {
    console.log(`DATA STALE: Features/Transports/Data.lua is build ${transportsBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: see the header of tools/transports-data/gen-data.js.");
    process.exit(1);
  }
  console.log(`data ok: Boats And Zeppelins routes match build ${apiBuild}`);
}
// And Quest Trash's lock list: a new build can give an old key a new door.
if (sources["Features/QuestTrash/Locks.lua"] !== undefined) {
  const locksBuild = (sources["Features/QuestTrash/Locks.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (locksBuild !== apiBuild) {
    console.log(`DATA STALE: Features/QuestTrash/Locks.lua is build ${locksBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/questtrash-data/gen-locks.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Quest Trash locks match build ${apiBuild}`);
}
// And Food Reminder's food buffs: a new build can add a food.
if (sources["Features/FoodReminder/Data.lua"] !== undefined) {
  const foodBuild = (sources["Features/FoodReminder/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (foodBuild !== apiBuild) {
    console.log(`DATA STALE: Features/FoodReminder/Data.lua is build ${foodBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/food-data/gen-data.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Food Reminder buffs match build ${apiBuild}`);
}
// And Supplies Check's reagents, drinks and foods: a new build can add any of them.
if (sources["Features/Supplies/Data.lua"] !== undefined) {
  const suppliesBuild = (sources["Features/Supplies/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (suppliesBuild !== apiBuild) {
    console.log(`DATA STALE: Features/Supplies/Data.lua is build ${suppliesBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/supplies-data/gen-data.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Supplies Check reagents match build ${apiBuild}`);
}
// And Dungeon Entrances' doors: a new build can open a dungeon or give a new one its door.
if (sources["Features/Entrances/Data.lua"] !== undefined) {
  const entrancesBuild = (sources["Features/Entrances/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (entrancesBuild !== apiBuild) {
    console.log(`DATA STALE: Features/Entrances/Data.lua is build ${entrancesBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/entrances-data/gen-data.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Dungeon Entrances doors match build ${apiBuild}`);
}
// And Map Icons' zone rectangles: a new build can move or add a zone map.
if (sources["Features/MapIcons/Zones.lua"] !== undefined) {
  const zonesBuild = (sources["Features/MapIcons/Zones.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (zonesBuild !== apiBuild) {
    console.log(`DATA STALE: Features/MapIcons/Zones.lua is build ${zonesBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/mapicons-data/gen-zones.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Map Icons zones match build ${apiBuild}`);
}
// And Flight Times' flight paths: a new build can add a flight master or move a route.
if (sources["Features/FlightTimes/Data.lua"] !== undefined) {
  const flightsBuild = (sources["Features/FlightTimes/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (flightsBuild !== apiBuild) {
    console.log(`DATA STALE: Features/FlightTimes/Data.lua is build ${flightsBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/flights-data/gen-data.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Flight Times paths match build ${apiBuild}`);
}
// And Loot Browser's instances and item names, read from Dungeon Entrances' list and the build's items.
if (sources["Features/LootBrowser/Data.lua"] !== undefined) {
  const lootBuild = (sources["Features/LootBrowser/Data.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (lootBuild !== apiBuild) {
    console.log(`DATA STALE: Features/LootBrowser/Data.lua is build ${lootBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate Dungeon Entrances' data first, then: node tools/lootbrowser-data/gen-data.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Loot Browser instances match build ${apiBuild}`);
}
// And Loot Browser's other tabs (Features/LootBrowser/Tab*.lua, each from tools/lootbrowser-data/gen-<tab>.js).
for (const file of Object.keys(sources).filter((f) => /^Features\/LootBrowser\/Tab\w+\.lua$/.test(f)).sort()) {
  if (!/^\s*ns\.TabData\.\w+ = \{/m.test(sources[file])) continue; // not generated yet: the tab stays hidden
  const tabBuild = (sources[file].match(/build = "([^"]+)"/) || [])[1];
  if (tabBuild !== apiBuild) {
    console.log(`DATA STALE: ${file} is build ${tabBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it with its generator in tools/lootbrowser-data (named in the file's first line).");
    process.exit(1);
  }
  console.log(`data ok: Loot Browser ${file.match(/Tab(\w+)\.lua$/)[1]} matches build ${apiBuild}`);
}
// And Skill-Up's trainers: a new build can move a rank to a book or a quest.
if (sources["Features/SkillUp/Trainers.lua"] !== undefined) {
  const trainersBuild = (sources["Features/SkillUp/Trainers.lua"].match(/build = "([^"]+)"/) || [])[1];
  if (trainersBuild !== apiBuild) {
    console.log(`DATA STALE: Features/SkillUp/Trainers.lua is build ${trainersBuild}, the API allowlist is ${apiBuild}.`);
    console.log("  Regenerate it: node tools/skillup-data/gen-trainers.js <build>.");
    process.exit(1);
  }
  console.log(`data ok: Skill-Up trainers match build ${apiBuild}`);
}

const args = process.argv.slice(2);
const verbose = args.includes("--verbose");
const only = args.find((a) => !a.startsWith("--"));
const suites = fs
  .readdirSync(__dirname, { withFileTypes: true })
  .filter((d) => d.isDirectory() && d.name !== "node_modules" && (!only || d.name === only))
  .map((d) => d.name);

function runSuite(name) {
  const dir = path.join(__dirname, name);
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  // Addon and saved-variable Lua needs no host access: drop what could run a command or touch files.
  lauxlib.luaL_dostring(L, to_luastring("os.execute, os.remove, os.rename, os.exit, os.tmpname, os.getenv = nil; io, package, require, dofile, loadfile = nil"));
  const output = [];
  lua.lua_register(L, to_luastring("__rawprint"), (L) => {
    output.push(lua.lua_tojsstring(L, 1));
    return 0;
  });
  const shim =
    "print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring((select(i, ...))) end __rawprint(table.concat(t, '\\t')) end";
  lauxlib.luaL_dostring(L, to_luastring(shim));

  const shown = () => output.filter((l) => verbose || !/^ok:\s/.test(l)).join("\n");
  const fail = (label) => {
    console.log(shown());
    console.log(`[${name}] LUA FAIL in ${label}: ${lua.lua_tojsstring(L, -1)}`);
    return false;
  };
  const exec = (label, src, withVarargs) => {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(src), null, to_luastring("@" + label)) !== lua.LUA_OK) return fail(label);
    let nargs = 0;
    if (withVarargs) {
      lua.lua_pushstring(L, to_luastring("KroolWorldForever"));
      lua.lua_getglobal(L, to_luastring("__ns"));
      nargs = 2;
    }
    if (lua.lua_pcall(L, nargs, 0, 0) !== lua.LUA_OK) return fail(label);
    return true;
  };

  lua.lua_register(L, to_luastring("__include"), (L) => {
    const rel = lua.lua_tojsstring(L, 1);
    if (!exec(rel, fs.readFileSync(path.join(__dirname, rel), "utf8"))) lauxlib.luaL_error(L, to_luastring("include failed: " + rel));
    return 0;
  });
  if (!exec("common.lua", fs.readFileSync(path.join(__dirname, "common.lua"), "utf8"))) return false;
  if (!exec(name + "/stubs.lua", fs.readFileSync(path.join(dir, "stubs.lua"), "utf8"))) return false;
  // A "choice" option builds a dropdown; the older suites' Settings stubs predate it. Give them a
  // no-op one (the reagents suite has its own, and checks the real thing).
  exec(
    "settings shim",
    "if Settings and not Settings.CreateDropdown then\n" +
      "  Settings.VarType = Settings.VarType or {}\n" +
      "  Settings.VarType.String = Settings.VarType.String or 'string'\n" +
      "  Settings.CreateDropdown = function() end\n" +
      "  Settings.CreateControlTextContainer = function() return { Add = function() end, GetData = function() return {} end } end\n" +
      "end"
  );
  lua.lua_newtable(L);
  lua.lua_setglobal(L, to_luastring("__ns"));
  for (const f of files) if (!exec(f, sources[f], true)) return false;
  let ok = exec(name + "/test.lua", fs.readFileSync(path.join(dir, "test.lua"), "utf8"));
  if (ok) {
    console.log(shown());
    const m = output.join("\n").match(/(\d+) checks, (\d+) failed/);
    if (!m || Number(m[1]) === 0) {
      console.log(`[${name}] ran no checks: test.lua must end by printing "N checks, M failed"`);
      ok = false;
    }
  }
  console.log(ok ? `[${name}] PASSED` : `[${name}] FAILED`);
  return ok;
}

let allOk = true;
for (const s of suites) allOk = runSuite(s) && allOk;

// Every feature the bundle declares needs a check that switching it off silences it.
if (!only) {
  const keys = new Set();
  for (const f of files) for (const m of sources[f].matchAll(/root\.Feature\("(\w+)"\)/g)) keys.add(m[1]);
  const tests = suites.map((s) => fs.readFileSync(path.join(__dirname, s, "test.lua"), "utf8")).join("\n");
  for (const key of keys) {
    if (!tests.includes(key + " off")) {
      console.log(`no suite checks "/kw ${key} off": a feature must go quiet when it is switched off`);
      allOk = false;
    }
  }
}
console.log(allOk ? "ALL TESTS PASSED" : "TESTS FAILED");
process.exit(allOk ? 0 : 1);
