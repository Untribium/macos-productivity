-- modules/inputsource.lua — select the next enabled keyboard layout directly.
--
-- Why not the OS "Select next source" shortcut: on work-new (macOS 26.7.2,
-- most likely the macOS 26 input-switching bug) the shortcut only updates the
-- menu bar label; the switch takes effect at the next modifier press, and
-- after two presses it stops responding. Selecting the source directly, as the menu bar
-- does, is instant (docs/verification/2026-12-07-input-source-switch-delay.md).
-- PROVISIONAL: delete this module if macOS 27 fixes the shortcut on work-new
-- (DESIGN.md, Open questions, "Input source switching").
--
-- The list comes from the system (enabled keyboard layouts, in Input menu
-- order), so none lives in the config. Input methods (IMEs) are not in it and
-- are never selected; switching to or from one still needs the Input menu.

local diag = require("modules.diag")
local log  = diag.logger("inputsource")

local M = {}

function M.next()
  local ids = hs.keycodes.layouts(true)
  if #ids < 2 then return end
  local cur = hs.keycodes.currentSourceID()
  local i = 0
  for k, id in ipairs(ids) do
    if id == cur then i = k break end
  end
  local target = ids[(i % #ids) + 1]
  if not hs.keycodes.currentSourceID(target) then
    log.w("could not select %s (from %s)", target, tostring(cur))
  end
end

return M
