// Runs pure-Lua Sable modules inside fengari (Lua 5.3) with Roblox API stubs.
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("fengari");

const root = path.resolve(__dirname, "..");
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

const files = {
	__SRC_UTIL: "src/core/Util.lua",
	__SRC_JSON: "src/lib/Json.lua",
	__SRC_OPTIONLIST: "src/lib/OptionList.lua",
	__SRC_NOTIFYHISTORY: "src/overlay/NotifyHistory.lua",
	__SRC_CONFIG: "src/systems/Config.lua",
};
for (const [name, rel] of Object.entries(files)) {
	const src = fs.readFileSync(path.join(root, rel), "utf8");
	lua.lua_pushstring(L, to_luastring(src));
	lua.lua_setglobal(L, to_luastring(name));
}

const test = fs.readFileSync(path.join(__dirname, "smoke.lua"), "utf8");
let status = lauxlib.luaL_loadstring(L, to_luastring(test));
if (status !== lua.LUA_OK) {
	console.error("load error:", to_jsstring(lua.lua_tostring(L, -1)));
	process.exit(1);
}
status = lua.lua_pcall(L, 0, 0, 0);
if (status !== lua.LUA_OK) {
	console.error("runtime error:", to_jsstring(lua.lua_tostring(L, -1)));
	process.exit(1);
}
