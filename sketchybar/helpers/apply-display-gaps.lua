-- Rewrites AeroSpace's managed gap block, then reloads AeroSpace.
-- usage: lua apply-display-gaps.lua <aerospace.toml> <gaps>
--
-- This is its own process on purpose. Taking the lock needs os.execute, and
-- SbarLua's os.execute stops child reaping while it runs, so it must never be
-- called from the bar's event loop (see init.lua).
local directory = assert(arg[0]:match("^(.*)/"), "run with a path to this script")
local layout = dofile(directory .. "/display-layout.lua")
local path = assert(arg[1], "missing AeroSpace config path")
local gaps = assert(arg[2], "missing gaps")

local function quote(value)
  return "'" .. value:gsub("'", "'\\''") .. "'"
end

-- Shared with AeroSpace's sync-workspace-monitors.lua so neither overwrites
-- the other. The holder removes the directory within a second; one that is
-- over a minute old belongs to a process that died first.
local lock = path .. ".display-sync.lock"
local function acquire()
  local mkdir = "/bin/mkdir " .. quote(lock) .. " 2>/dev/null"
  if os.execute(mkdir) then return true end
  os.execute("/usr/bin/find " .. quote(lock) .. " -maxdepth 0 -type d -mmin +1 -exec /bin/rmdir {} + 2>/dev/null")
  return os.execute(mkdir)
end

if not acquire() then os.exit(0) end -- Held by the other updater; the next tick retries.
local ok, failure = pcall(function()
  local file = assert(io.open(path, "r"))
  local original = file:read("a")
  file:close()
  local updated = layout.replace_gaps(original, gaps)
  if not updated or updated == original then return end
  local temporary = path .. ".sketchybar.tmp"
  file = assert(io.open(temporary, "w"))
  assert(file:write(updated)); assert(file:close())
  assert(os.rename(temporary, path))
  assert(os.execute("aerospace reload-config --no-gui"), "AeroSpace did not reload the updated configuration")
end)
os.execute("/bin/rmdir " .. quote(lock))
if not ok then
  io.stderr:write("Display gap update failed: " .. tostring(failure) .. "\n")
  os.exit(1)
end
