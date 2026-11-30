// Compositor checks: run tools/harness/compose-test.lua in fengari with the
// module sources exposed as FILES, and fail on any reported problem.
//
//   node tools/harness/test-compose.js

const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("fengari");

const repoRoot = path.resolve(__dirname, "../..");
const srcRoot = path.join(repoRoot, "src");

const modules = {
  text: path.join(srcRoot, "lib/tc/text.lua"),
  theme: path.join(srcRoot, "lib/tc/theme.lua"),
  palette: path.join(srcRoot, "lib/tc/palette.lua"),
  gfx: path.join(srcRoot, "lib/tc/gfx.lua"),
  compose: path.join(srcRoot, "lib/tc/compose.lua"),
};

function bundle() {
  const parts = ["return {"];
  for (const [name, file] of Object.entries(modules)) {
    const content = fs.readFileSync(file, "utf8");
    let level = 3;
    while (content.includes("]" + "=".repeat(level) + "]")) level++;
    parts.push(
      `  [${JSON.stringify(name)}] = [${"=".repeat(level)}[${content}]${"=".repeat(level)}],`
    );
  }
  parts.push("}");
  return parts.join("\n");
}

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

if (lauxlib.luaL_loadstring(L, to_luastring(bundle())) !== lua.LUA_OK) {
  throw new Error("Could not bundle modules: " + to_jsstring(lua.lua_tostring(L, -1)));
}
if (lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
  throw new Error("Failed to build FILES: " + to_jsstring(lua.lua_tostring(L, -1)));
}
lua.lua_setglobal(L, to_luastring("FILES"));

const testPath = path.join(__dirname, "compose-test.lua");
if (lauxlib.luaL_loadfile(L, to_luastring(testPath)) !== lua.LUA_OK) {
  console.error("Could not load compose-test.lua: " + to_jsstring(lua.lua_tostring(L, -1)));
  process.exit(2);
}
if (lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
  console.error("compose-test.lua failed: " + to_jsstring(lua.lua_tostring(L, -1)));
  process.exit(2);
}

lua.lua_getglobal(L, to_luastring("TC_ERRORS"));
const errors = lua.lua_isnumber(L, -1) ? lua.lua_tointeger(L, -1) : 1;
lua.lua_settop(L, 0);
process.exit(errors > 0 ? 1 : 0);
