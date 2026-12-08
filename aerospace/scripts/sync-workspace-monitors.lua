local directory = assert(arg[0]:match('^(.*)/'))
local mapping = dofile(directory .. '/workspace-monitors.lua')
local function quote(value) return "'" .. value:gsub("'", "'\\''") .. "'" end
local function capture(command)
  local pipe = assert(io.popen(command))
  local output = pipe:read('*a')
  local ok = pipe:close()
  if not ok then return nil end
  return output
end
local function read(path)
  local file = assert(io.open(path, 'r'))
  local content = file:read('*a'); file:close(); return content
end
local path = capture('aerospace config --config-path 2>/dev/null')
if not path then os.exit(0) end -- AeroSpace may still be starting.
path = path:gsub('%s+$', '')
local topology = capture(quote(assert(arg[1])))
if not topology then os.exit(1) end
local displays = {}
for id, main, name in topology:gmatch('(%d+)\t(%d+)\t([^\n]+)') do
  displays[#displays + 1] = { id = tonumber(id), main = tonumber(main), name = name }
end
if #displays == 0 then os.exit(1) end
local overrides = dofile((path:match('^(.*)/') or '.') .. '/monitor-workspaces.lua')
local assignments = mapping.assign(displays, overrides)
-- Share a lock with SketchyBar's gap updater so neither overwrites the other.
-- The holder removes the directory within a second; one that is over a minute
-- old belongs to a process that died first, and would otherwise block forever.
local lock = path .. '.display-sync.lock'
local function acquire()
  local mkdir = '/bin/mkdir ' .. quote(lock) .. ' 2>/dev/null'
  if os.execute(mkdir) then return true end
  os.execute('/usr/bin/find ' .. quote(lock) .. ' -maxdepth 0 -type d -mmin +1 -exec /bin/rmdir {} + 2>/dev/null')
  return os.execute(mkdir)
end
if not acquire() then os.exit(0) end
local ok, failure = pcall(function()
  local original = read(path)
  local updated = assert(mapping.replace(original, assignments), 'Missing managed workspace markers')
  if updated == original then return end
  local temporary = path .. '.workspace-monitors.tmp'
  local file = assert(io.open(temporary, 'w'))
  assert(file:write(updated)); assert(file:close())
  assert(os.rename(temporary, path))
  if not os.execute('aerospace reload-config --no-gui') then
    -- Restore on rejection so the next tick can retry.
    local restore = assert(io.open(temporary, 'w'))
    assert(restore:write(original)); assert(restore:close())
    assert(os.rename(temporary, path))
    error('AeroSpace rejected generated workspace configuration')
  end
end)
os.execute('/bin/rmdir ' .. quote(lock))
if not ok then io.stderr:write(tostring(failure), '\n'); os.exit(1) end
