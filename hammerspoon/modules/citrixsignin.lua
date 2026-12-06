-- modules/citrixsignin.lua — type the email into the Citrix Workspace sign-in
-- window and press Return, once per window, when it gains focus.
--
-- The email is read from config/local.lua (gitignored): return { citrixEmail = "..." }.
-- Typing goes to whatever has focus, so the window is re-checked right before
-- each keystroke and the run is abandoned if focus moved.
--
-- Watches only that app: an app watcher attaches one AX observer to it. Not
-- hs.window.filter, whose watchers cover every app even when the filter is
-- scoped to one, and stalled the fn tap (hammerspoon/DESIGN.md, 2026-11-28).

local diag = require("modules.diag")
local log  = diag.logger("citrixsignin")

local M = {}

local appWatcher, observer, observedPid
local done = {}   -- window ids already handled; ids are not reused, so never cleared

local function email()
  local ok, loc = pcall(require, "config.local")
  return ok and type(loc) == "table" and loc.citrixEmail or nil
end

local function isFront(win)
  local f = hs.window.frontmostWindow()
  return f and f:id() == win:id()
end

local function signIn(cfg, win)
  local addr = email()
  if not addr then log.w("no citrixEmail in config/local.lua, skipped") return end
  if cfg.titleMatch and not (win:title() or ""):find(cfg.titleMatch) then
    log.d("title %q does not match, skipped", win:title())
    return
  end
  if done[win:id()] then return end
  done[win:id()] = true

  hs.timer.doAfter(cfg.delay or 0.5, function()
    if not isFront(win) then log.w("window lost focus, not typing") return end
    hs.eventtap.keyStrokes(addr)
    hs.timer.doAfter(0.2, function()
      if not isFront(win) then log.w("window lost focus, no return") return end
      hs.eventtap.keyStroke({}, "return")
      log.i("typed email and pressed return")
    end)
  end)
end

-- cfg: { appName, titleMatch, delay }. enabled = false turns it off.
function M.start(cfg)
  cfg = cfg or {}
  if cfg.enabled == false then return end
  local name = cfg.appName or "Citrix Workspace Authentication"

  local function onEvent(win)
    local ok, err = pcall(signIn, cfg, win)
    if not ok then log.e("sign-in failed: %s", err) end
  end

  -- The window is focused before its title is set ("Citrix Workspace", then
  -- "Citrix Workspace — Sign in ..."), so the title change must re-run the check.
  local function attach(app)
    local pid = app:pid()
    if observedPid ~= pid then
      if observer then observer:stop() end
      observer = hs.axuielement.observer.new(pid)
      local appEl = hs.axuielement.applicationElement(app)
      observer:callback(function(_, el, notification)
        local wel = el:attributeValue("AXRole") == "AXWindow" and el or el:attributeValue("AXWindow")
        local win = wel and wel:asHSWindow()
        if not win then return end
        if notification == "AXTitleChanged" and not isFront(win) then return end
        onEvent(win)
      end)
      observer:addWatcher(appEl, "AXFocusedWindowChanged")
      observer:addWatcher(appEl, "AXTitleChanged")
      observer:start()
      observedPid = pid
    end
    -- activation does not fire AXFocusedWindowChanged; check the window it brings
    local win = app:focusedWindow()
    if win then onEvent(win) end
  end

  local function detach()
    if observer then observer:stop() end
    observer, observedPid = nil, nil
  end

  if appWatcher then appWatcher:stop() end
  appWatcher = hs.application.watcher.new(function(appName, event, app)
    if appName ~= name then return end
    if event == hs.application.watcher.activated then
      local ok, err = pcall(attach, app)
      if not ok then log.e("attach failed: %s", err) end
    elseif event == hs.application.watcher.terminated then
      detach()
    end
  end)
  appWatcher:start()
  local running = hs.application.get(name)
  if running then
    local ok, err = pcall(attach, running)
    if not ok then log.e("attach failed: %s", err) end
  end
  log.i("watching focus of %s", name)
end

return M
