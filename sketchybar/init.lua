-- Require the sketchybar module
sbar = require("sketchybar")

-- SbarLua replaces os.execute with a version that puts SIGCHLD back to its
-- default while the command runs. An sbar.exec child that exits in that window
-- is never reaped. One call per refresh filled the process table in two hours,
-- so this config runs commands through sbar.exec or a helper script instead.
os.execute = function(command)
  io.stderr:write("os.execute is disabled in this config (it leaks zombies under SbarLua); use sbar.exec: "
    .. tostring(command) .. "\n")
  return nil, "exit", 1
end

local portrait = os.getenv("SKETCHYBAR_ROLE") == "portrait"
if portrait then
  sbar.set_bar_name("sketchybar_portrait")
  local exec = sbar.exec
  local binary = (os.getenv("HOME") .. "/.cache/sketchybar/sketchybar_portrait")
  sbar.exec = function(command, ...)
    command = command:gsub("^sketchybar ", "'" .. binary .. "' ")
    return exec(command, ...)
  end
end

-- Bundle the entire initial configuration into a single message to sketchybar
sbar.begin_config()
require("bar")
require("default")
require("items")
sbar.end_config()

-- Run the event loop of the sketchybar module (without this there will be no
-- callback functions executed in the lua module)
sbar.event_loop()
