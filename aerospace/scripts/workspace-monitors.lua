local M = {}

local function pattern(name)
  return '^' .. name:gsub('([\\%.%^%$%|%?%*%+%(%)%{%}%[%]])', '\\%1') .. '$'
end

function M.assign(displays, overrides)
  if #displays == 0 then return nil end
  local main = displays[1]
  for _, display in ipairs(displays) do
    if display.main == true or display.main == 1 then main = display; break end
  end
  local forced, reserved, remaining = {}, {}, {}
  for _, display in ipairs(displays) do
    local workspaces = overrides[display.name]
    if workspaces then
      reserved[display.id] = true
      for _, workspace in ipairs(workspaces) do
        assert(not forced[workspace], 'Duplicate forced workspace: ' .. workspace)
        forced[workspace] = display.name
      end
    end
  end
  -- Name ordering is stable when macOS or SketchyBar renumbers displays.
  for _, display in ipairs(displays) do
    if display.id ~= main.id and not reserved[display.id] then
      remaining[#remaining + 1] = display
    end
  end
  table.sort(remaining, function(a, b) return a.name < b.name end)
  local secondary = remaining[1] or main
  local third = remaining[2] or main
  local result = {}
  for workspace = 1, 11 do
    local target = main
    if workspace == 7 or workspace == 8 then target = secondary end
    if workspace == 11 then target = third end
    result[workspace] = forced[workspace] or target.name
  end
  return result
end

function M.replace(config, assignments)
  if not assignments then return nil end
  local first = '# BEGIN DYNAMIC WORKSPACE MONITORS'
  local last = '# END DYNAMIC WORKSPACE MONITORS'
  local _, a = config:find(first, 1, true)
  local b = a and config:find(last, a + 1, true)
  if not a or not b then return nil end
  local lines = {}
  for workspace = 1, 11 do
    local value = string.format("%q", pattern(assignments[workspace]))
    lines[#lines + 1] = workspace .. " = " .. value
  end
  return config:sub(1, a) .. '\n' .. table.concat(lines, '\n') .. '\n' .. config:sub(b)
end
return M
