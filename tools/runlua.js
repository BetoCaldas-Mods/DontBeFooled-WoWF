// Runs a Lua file with fengari (Lua 5.3 VM in JS), adding the Lua 5.1 names WoW uses.
// Usage: node tools/runlua.js <file.lua> [args...]
const path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");

const file = process.argv[2];
if (!file) { console.error("usage: node tools/runlua.js <file.lua>"); process.exit(2); }

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const prelude = "unpack = unpack or table.unpack\nPROJECT_ROOT = " + JSON.stringify(path.resolve(__dirname, "..").replace(/\\/g, "/"));
if (lauxlib.luaL_dostring(L, to_luastring(prelude)) !== lua.LUA_OK) { console.error("prelude failed"); process.exit(2); }

if (lauxlib.luaL_loadfile(L, to_luastring(path.resolve(file))) !== lua.LUA_OK ||
    lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
  console.error(lua.lua_tojsstring(L, -1));
  process.exit(1);
}
const code = lua.lua_isinteger(L, -1) ? lua.lua_tointeger(L, -1) : 0;
process.exit(code);
