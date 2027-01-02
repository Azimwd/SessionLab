// Optional Lua 5.3 test runner using Fengari; no application runtime dependency.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../..');
const engine = require(path.join(root, 'backups/lua-tools/node_modules/fengari'));
const {lua, lauxlib, lualib, to_luastring, to_jsstring} = engine;
let failures = 0;
for (const name of process.argv.slice(2)) {
  const target = path.resolve(root, name);
  if (!target.startsWith(root + path.sep) || !target.endsWith('.lua')) throw new Error('Only workspace Lua files');
  const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
  lua.lua_pushcfunction(L, state => {
    const requested = path.resolve(root, to_jsstring(lua.lua_tolstring(state, 1)));
    if (!requested.startsWith(root + path.sep) || !requested.endsWith('.lua')) throw new Error('Only workspace Lua fixtures');
    lua.lua_pushstring(state, to_luastring(fs.readFileSync(requested, 'utf8'))); return 1;
  }); lua.lua_setglobal(L, to_luastring('__read_workspace_lua'));
  const bootstrap = `arg={} io.open=function(name,mode)
    local data=__read_workspace_lua(name)
    return {read=function(_,format) assert(format=='*a');return data end,close=function() end}
  end`;
  lauxlib.luaL_dostring(L, to_luastring(bootstrap));
  const fixtures = {'dmhub_room_test.lua':'scripts/SessionLabRoom_Main.lua', 'dmhub_token_checks_test.lua':'scripts/SessionLabTokenChecks_Main.lua'};
  if (fixtures[path.basename(name)]) lauxlib.luaL_dostring(L, to_luastring(`arg[1]=${JSON.stringify(fixtures[path.basename(name)])}`));
  const status = lauxlib.luaL_loadbuffer(L, to_luastring(fs.readFileSync(target, 'utf8')), null, to_luastring(name));
  const result = status === lua.LUA_OK ? lua.lua_pcall(L, 0, lua.LUA_MULTRET, 0) : status;
  if (result !== lua.LUA_OK) { failures++; const message=lua.lua_tolstring(L,-1); console.error(name + ': ' + (message ? to_jsstring(message) : 'Lua error type '+lua.lua_type(L,-1))); }
  lua.lua_close(L);
}
process.exitCode = failures ? 1 : 0;
