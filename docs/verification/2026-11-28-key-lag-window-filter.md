# Key presses delayed or lost: Hammerspoon main-thread stalls in `hs.window.filter`

- **Date:** 2026-11-28
- **Question:** "`hs.eventtap` reliability: macOS can disable an event tap under
  load or after a timeout. Watchdog and wake-watcher are in the config from day
  one; watch whether they actually fire in practice." (`hammerspoon/DESIGN.md`)
  Prompted by: on flurry only, cmd+tab taps and typed keys were delayed or lost,
  "half the taps" on some days.
- **Machine / keyboard:** flurry (home), macOS 27.0 (Darwin 27.0.0), Hammerspoon 1.1.1

**Anonymised:** app names are replaced by App A–H, PIDs and window titles are
removed. Otherwise the output is verbatim. App A was in front for most stalls.

## Background: the watchdog fires

`grep "tap disabled" .live/log.txt`, count per day:

```
   4 2026-10-25
   1 2026-11-24
  23 2026-11-28
```

## Command

A stall meter and an A/B switch, in `hammerspoon/probes/active.lua`:

``` lua
-- probe: main-thread stalls vs app activation (key delay on flurry).
-- A 20ms heartbeat logs every gap > 60ms; app activations are logged with the
-- same clock, so a stall right after "activated" points at the activation path.
local diag = require("modules.diag")
local log  = diag.logger("probe")

local P = { gaps = 0, worst = 0, acts = 0 }
local function ms() return hs.timer.absoluteTime() / 1e6 end

local last = ms()
P.beat = hs.timer.doEvery(0.02, function()
  local t = ms()
  local gap = t - last - 20
  last = t
  if gap > 60 then
    P.gaps = P.gaps + 1
    if gap > P.worst then P.worst = gap end
    log.w("stall %.0f ms (front: %s)", gap,
      (hs.application.frontmostApplication() or {}).name and
      hs.application.frontmostApplication():name() or "?")
  end
end)

P.apps = hs.application.watcher.new(function(name, event)
  if event == hs.application.watcher.activated then
    P.acts = P.acts + 1
    log.i("activated %s", name or "?")
  end
end)
P.apps:start()

function P.run()
  log.i("summary: %d stalls, worst %.0f ms, %d activations", P.gaps, P.worst, P.acts)
  -- one AX round-trip per GUI app: which one answers slowly?
  for _, app in ipairs(hs.application.runningApplications()) do
    if app:kind() == 1 then
      local el = hs.axuielement.applicationElement(app)
      local t = ms()
      local wins = el and el:attributeValue("AXWindows")
      local dt = ms() - t
      if dt > 20 then
        log.w("ax slow: %s (%d) %.0f ms, %d windows", app:name() or "?", app:pid(), dt, wins and #wins or -1)
      end
    end
  end
  log.i("ax timing done")
end

diag.provide("probe", function()
  return { stalls = P.gaps, worstMs = math.floor(P.worst), activations = P.acts }
end)

-- A/B: pause wincycle's hs.window.filter (the hs.uielement watchers seen
-- blocking in `sample`). Undone by any reload.
local wc = require("modules.wincycle")
if wc.wf then wc.wf:pause(); log.i("wincycle window filter PAUSED") end
-- citrixsignin's filter is a local; reach it through start()'s upvalues
local cs = require("modules.citrixsignin")
for i = 1, 20 do
  local n, v = debug.getupvalue(cs.start, i)
  if not n then break end
  if n == "filter" and v then v:pause(); log.i("citrixsignin window filter PAUSED") end
end

log.i("loaded: stall probe")
return P
```

It was loaded in three stages: the meter alone (22:27:35), then with the
per-app AX timing in `run()` (22:31:18), then with `wincycle`'s filter paused
(22:31:56), then with `citrixsignin`'s filter paused too (22:32:56). The file
above is the final stage. `open -g hammerspoon://probe` ran `run()`.

Main-thread stacks, 10 s windows, in parallel with the probe:

``` sh
for i in $(seq -w 1 18); do /usr/bin/sample Hammerspoon 10 1 -mayDie -file s$i.txt; done
```

The user used the Mac normally throughout (cmd+tab, typing), and reported lost
cmd+tab taps around 22:30:35 and "a few times before".

## Output

Probe log, 22:27:35–22:35:17:

```
2026-11-28T22:27:35 I probe: loaded: stall probe
2026-11-28T22:27:39 W probe: stall 2096 ms (front: App A)
2026-11-28T22:27:39 I probe: activated App B
2026-11-28T22:27:40 I probe: activated App C
2026-11-28T22:27:43 I probe: activated App A
2026-11-28T22:28:06 I probe: activated App B
2026-11-28T22:28:07 I probe: activated App E
2026-11-28T22:28:08 I probe: activated App F
2026-11-28T22:28:08 I probe: activated App C
2026-11-28T22:28:12 I probe: activated App G
2026-11-28T22:28:15 I probe: activated App A
2026-11-28T22:28:26 I probe: activated App D
2026-11-28T22:28:26 W probe: stall 133 ms (front: App D)
2026-11-28T22:28:28 I probe: activated App A
2026-11-28T22:28:29 I probe: activated App E
2026-11-28T22:28:30 I probe: activated App A
2026-11-28T22:28:46 W probe: stall 2063 ms (front: App A)
2026-11-28T22:28:48 I probe: summary: 3 stalls, worst 2096 ms, 13 activations
2026-11-28T22:28:54 W probe: stall 2081 ms (front: App A)
2026-11-28T22:28:55 I probe: activated App C
2026-11-28T22:28:57 I probe: activated App A
2026-11-28T22:29:06 I probe: activated App C
2026-11-28T22:29:06 I probe: activated App A
2026-11-28T22:29:22 W probe: stall 2089 ms (front: App A)
2026-11-28T22:29:24 I probe: activated App C
2026-11-28T22:29:24 I probe: activated App A
2026-11-28T22:29:27 W probe: stall 2090 ms (front: App A)
2026-11-28T22:29:27 W fnlayer: tap disabled — restarting
2026-11-28T22:29:28 I probe: activated App D
2026-11-28T22:29:28 W probe: stall 127 ms (front: App D)
2026-11-28T22:29:32 I probe: activated App H
2026-11-28T22:29:33 I probe: activated App A
2026-11-28T22:29:33 I probe: activated App H
2026-11-28T22:29:34 I probe: activated App A
2026-11-28T22:29:50 W probe: stall 2077 ms (front: App A)
2026-11-28T22:30:02 W probe: stall 1732 ms (front: App A)
2026-11-28T22:30:02 I probe: activated App C
2026-11-28T22:30:02 W probe: stall 369 ms (front: App C)
2026-11-28T22:30:03 I probe: activated App D
2026-11-28T22:30:04 W probe: stall 137 ms (front: App D)
2026-11-28T22:30:06 I probe: activated App A
2026-11-28T22:30:12 I probe: activated App D
2026-11-28T22:30:12 W probe: stall 127 ms (front: App D)
2026-11-28T22:30:15 I probe: activated App C
2026-11-28T22:30:16 I probe: activated App A
2026-11-28T22:30:35 W probe: stall 3872 ms (front: App A)
2026-11-28T22:30:35 W fnlayer: tap disabled — restarting
2026-11-28T22:31:09 W probe: stall 3531 ms (front: App A)
2026-11-28T22:31:10 W fnlayer: tap disabled — restarting
2026-11-28T22:31:11 I probe: activated App B
2026-11-28T22:31:13 I probe: activated App A
2026-11-28T22:31:18 I probe: loaded: stall probe
2026-11-28T22:31:18 W probe: stall 241 ms (front: App A)
2026-11-28T22:31:22 W probe: stall 108 ms (front: App A)
2026-11-28T22:31:23 W probe: stall 156 ms (front: App A)
2026-11-28T22:31:24 I probe: summary: 3 stalls, worst 241 ms, 0 activations
2026-11-28T22:31:24 I probe: ax timing done
2026-11-28T22:31:24 W probe: stall 65 ms (front: App A)
2026-11-28T22:31:30 I probe: summary: 4 stalls, worst 241 ms, 0 activations
2026-11-28T22:31:30 W probe: ax slow: App D 26 ms, 3 windows
2026-11-28T22:31:30 I probe: ax timing done
2026-11-28T22:31:30 W probe: stall 2164 ms (front: App A)
2026-11-28T22:31:32 I probe: summary: 5 stalls, worst 2164 ms, 0 activations
2026-11-28T22:31:32 I probe: ax timing done
2026-11-28T22:31:32 W probe: stall 87 ms (front: App A)
2026-11-28T22:31:55 W probe: stall 2113 ms (front: App A)
2026-11-28T22:31:56 I probe: wincycle window filter PAUSED
2026-11-28T22:31:56 I probe: loaded: stall probe
2026-11-28T22:31:56 W probe: stall 228 ms (front: App A)
2026-11-28T22:32:00 I probe: activated App C
2026-11-28T22:32:00 W probe: stall 132 ms (front: App C)
2026-11-28T22:32:01 W probe: stall 88 ms (front: App C)
2026-11-28T22:32:01 I probe: activated App B
2026-11-28T22:32:01 I probe: activated App A
2026-11-28T22:32:02 I probe: activated App C
2026-11-28T22:32:03 I probe: activated App A
2026-11-28T22:32:21 W probe: stall 2087 ms (front: App A)
2026-11-28T22:32:21 W fnlayer: tap disabled — restarting
2026-11-28T22:32:56 I probe: wincycle window filter PAUSED
2026-11-28T22:32:56 I probe: citrixsignin window filter PAUSED
2026-11-28T22:32:56 I probe: loaded: stall probe
2026-11-28T22:33:01 I probe: activated App D
2026-11-28T22:33:01 W probe: stall 1734 ms (front: App D)
2026-11-28T22:33:01 W probe: stall 698 ms (front: App D)
2026-11-28T22:33:01 W fnlayer: tap disabled — restarting
2026-11-28T22:33:02 I probe: activated App C
2026-11-28T22:33:03 I probe: activated App A
2026-11-28T22:33:10 I probe: activated App D
2026-11-28T22:33:11 W probe: stall 138 ms (front: App D)
2026-11-28T22:33:15 I probe: activated App A
2026-11-28T22:33:20 I probe: activated App C
2026-11-28T22:33:20 I probe: activated App D
2026-11-28T22:33:21 W probe: stall 149 ms (front: App D)
2026-11-28T22:33:22 I probe: activated App H
2026-11-28T22:33:23 I probe: activated App E
2026-11-28T22:33:25 I probe: activated App C
2026-11-28T22:33:28 I probe: activated App A
2026-11-28T22:33:30 I probe: activated App C
2026-11-28T22:33:31 I probe: activated App E
2026-11-28T22:33:32 I probe: activated App C
2026-11-28T22:33:33 I probe: activated App D
2026-11-28T22:33:33 W probe: stall 124 ms (front: App D)
2026-11-28T22:33:36 I probe: activated App A
2026-11-28T22:33:44 I probe: activated App C
2026-11-28T22:33:45 I probe: activated App A
2026-11-28T22:34:02 I probe: activated App E
2026-11-28T22:34:03 I probe: activated App C
2026-11-28T22:34:04 I probe: activated App D
2026-11-28T22:34:04 W probe: stall 95 ms (front: App D)
2026-11-28T22:34:05 I probe: activated App C
2026-11-28T22:34:07 I probe: activated App A
2026-11-28T22:34:11 I probe: activated App D
2026-11-28T22:34:11 W probe: stall 140 ms (front: App D)
2026-11-28T22:34:11 I probe: activated App C
2026-11-28T22:34:12 I probe: activated App A
2026-11-28T22:34:13 I probe: activated App E
2026-11-28T22:34:13 I probe: activated App D
2026-11-28T22:34:14 W probe: stall 137 ms (front: App D)
2026-11-28T22:34:15 I probe: activated App H
2026-11-28T22:34:17 I probe: activated App E
2026-11-28T22:34:19 I probe: activated App A
2026-11-28T22:34:27 I probe: activated App E
2026-11-28T22:34:28 I probe: activated App H
2026-11-28T22:34:29 I probe: activated App D
2026-11-28T22:34:29 W probe: stall 122 ms (front: App D)
2026-11-28T22:34:31 I probe: activated App A
2026-11-28T22:34:42 I probe: activated App C
2026-11-28T22:34:43 I probe: activated App B
2026-11-28T22:34:44 I probe: activated App A
2026-11-28T22:34:47 I probe: activated App C
2026-11-28T22:34:47 I probe: activated App A
2026-11-28T22:34:48 I probe: activated App B
2026-11-28T22:34:49 I probe: activated App A
2026-11-28T22:34:55 W probe: stall 79 ms (front: App A)
2026-11-28T22:34:55 I probe: activated App B
2026-11-28T22:34:56 I probe: activated App A
2026-11-28T22:34:57 W probe: stall 69 ms (front: App A)
2026-11-28T22:35:00 I probe: activated App B
2026-11-28T22:35:01 I probe: activated App C
2026-11-28T22:35:12 I probe: activated App B
2026-11-28T22:35:14 I probe: activated App A
```

Milliseconds spent in `watcher_observer_callback` (`hs.uielement.watcher`, used
by `hs.window.filter`) per 10 s sample. `samples/` is with the filters active
(the last two after only `wincycle`'s was paused); `samples-paused/` is with both
paused:

```
samples/s01    22:29:15   829
samples/s02    22:29:36    17
samples/s03    22:29:47  1731
samples/s04    22:29:57  1793
samples/s05    22:30:08   122
samples/s06    22:30:19     0
samples/s07    22:30:29  3176
samples/s08    22:30:40     0
samples/s09    22:30:50     0
samples/s10    22:31:01  2985
samples/s11    22:31:11     0
samples/s12    22:31:22  1810
samples/s13    22:31:32     0
samples/s14    22:31:43   441
samples/s15    22:31:54   873
samples/s16    22:32:04     0
samples/s17    22:32:15  1731
samples/s18    22:32:25     0
samples-paused/s01 22:33:04     0
samples-paused/s02 22:33:15     0
samples-paused/s03 22:33:26     0
samples-paused/s04 22:33:36     0
samples-paused/s05 22:33:47     0
samples-paused/s06 22:33:57     0
samples-paused/s07 22:34:08     3
samples-paused/s08 22:34:18     1
samples-paused/s09 22:34:29     0
samples-paused/s10 22:34:39     0
samples-paused/s11 22:34:50   231
samples-paused/s12 22:35:01    34
```

Main thread, sample starting 22:30:29 (covers the 3872 ms stall), from the
run-loop source down; sample counts are 1 per ms:

```
 ! : | + 3192 __CFRunLoopDoSource1
 ! : | + ! 3192 __CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE1_PERFORM_FUNCTION__
 ! : | + !   3187 mshMIGPerform
 ! : | + !   : 3187 _XPostNotification
 ! : | + !   :   3176 _XXMIGPostNotification
 ! : | + !   :   | 2375 watcher_observer_callback
 ! : | + !   :   | + 1193 -[HSuielement isWindow]
 ! : | + !   :   | + ! 1192 -[HSuielement getElementProperty:withDefaultValue:]
 ! : | + !   :   | + ! : 1184 AXUIElementCopyAttributeValue
 ! : | + !   :   | + ! : | 1183 _AXUIElementCopyAttributeValue
 ! : | + !   :   | + ! : | + 1183 _AXMIGCopyAttributeValue
 ! : | + !   :   | + ! : | +   1183 mach_msg
 ! : | + !   :   | + ! : | +     1183 mach_msg_overwrite
 ! : | + !   :   | + ! : | +       1183 mach_msg2_internal
 ! : | + !   :   | + ! : | +         1183 mach_msg2_trap
 ! : | + !   :   | + 1182 -[HSuielement isWindow]
 ! : | + !   :   | +   1181 -[HSuielement isWindow:]
 ! : | + !   :   | +   : 1181 -[HSuielement getElementProperty:withDefaultValue:]
 ! : | + !   :   | +   :   1181 AXUIElementCopyAttributeValue
 ! : | + !   :   | +   :     1181 _AXUIElementCopyAttributeValue
 ! : | + !   :   | +   :       1181 _AXMIGCopyAttributeValue
 ! : | + !   :   | +   :         1181 mach_msg
 ! : | + !   :   | +   :           1181 mach_msg_overwrite
 ! : | + !   :   | +   :             1181 mach_msg2_internal
 ! : | + !   :   | +   :               1181 mach_msg2_trap
 ! : | + !   :   | 704 watcher_observer_callback
 ! : | + !   :   | + 704 -[HSuielement getElementProperty:withDefaultValue:]
 ! : | + !   :   | +   704 AXUIElementCopyAttributeValue
 ! : | + !   :   | +     704 _AXUIElementCopyAttributeValue
 ! : | + !   :   | +       704 _AXMIGCopyAttributeValue
 ! : | + !   :   | +         704 mach_msg
 ! : | + !   :   | +           704 mach_msg_overwrite
 ! : | + !   :   | +             704 mach_msg2_internal
 ! : | + !   :   | +               704 mach_msg2_trap
 ! : | + !   :   | 64 watcher_observer_callback
 ! : | + !   :   | + 63 -[HSwindow initWithAXUIElementRef:]
 ! : | + !   :   | + ! 63 _AXUIElementGetWindow
 ! : | + !   :   | + !   63 _AXMIGGetWindow
 ! : | + !   :   | + !     63 mach_msg
 ! : | + !   :   | + !       63 mach_msg_overwrite
 ! : | + !   :   | + !         62 mach_msg2_internal
 ! : | + !   :   | + !         : 62 mach_msg2_trap
 ! : | + !   :   | 14 watcher_observer_callback
 ! : | + !   :   | + 11 -[LuaSkin pushNSObject:withOptions:]
 ! : | + !   :   | 12 watcher_observer_callback
 ! : | + !   :   | + 12 -[LuaSkin protectedCallAndTraceback:nresults:]
 ! : | + !   :   | +   12 lua_pcallk
 ! : | + !   :   | +     12 luaD_pcall
 ! : | + !   :   | +       12 luai_objcttry
 ! : | + !   :   | +         12 luaD_callnoyield
 ! : | + !   :   | +           10 luaV_execute
 ! : | + !   :   | +           ! 10 luaD_precall
 ! : | + !   :   | +           !   10 precallC
 ! : | 21 __CFRunLoopRun
 ! : | + 20 __CFRunLoopDoTimers
```

## Conclusion

- **Cause:** `hs.window.filter`'s `hs.uielement` watchers block Hammerspoon's
  main thread. On each window notification they make synchronous AX queries
  to the sending app (`isWindow` → `AXUIElementCopyAttributeValue`), about
  1.2 s each when that app is busy. Stalls were 1.7–3.9 s. The fn tap's
  callback runs on the same thread and sees every keyDown/keyUp, so keys wait
  (lag). Past the tap timeout, macOS switches the tap off (lost keys, fn layer
  dead until the 5 s watchdog).
- **One filter is enough:** the watchers are shared by all filters and cover
  every app. Pausing `wincycle`'s filter alone changed nothing (stall at
  22:32:21) while `citrixsignin`'s filter, scoped to one app, was still active.
- **With both paused:** 48 activations, no stall over 150 ms after the reload
  settled (the 22:33:01 stall is the reload itself), watcher time near zero.
  What remains is about 130 ms per activation of App D, from `wincycle`'s own
  AX observers.
- **Not settled:** why only flurry. A direct AX query was fast for every app
  (worst 26 ms), so it depends on what the apps are doing at the time, not on
  the app alone. A second remapper (Karabiner-Elements) runs on this machine.
  It is not implicated: every stall was inside Hammerspoon.
- **Edit implied:** no `hs.window.filter` in the config. See
  `hammerspoon/DESIGN.md` decision log, 2026-11-28.

## Follow-up: one week with the fix (2026-11-28 23:22 – 2026-12-06)

Same stall meter, left loaded on the fixed config (no window filter). Counted
from `.live/log.txt`; anonymised as above (App D and App E as in the log).

```
fnlayer "tap disabled — restarting":  2   (2026-12-03 20:47:56, 2026-12-04 13:30:05)
stalls >= 1 s:                       43   (42 of 1–3 s, 1 of 3–10 s)
  by app in front:  App D 18, App E 11, loginwindow 8, App B 5, App C 1
  App A (most stalls before the fix): 0
stalls >= 300 ms by app in front:  loginwindow 141, App D 49, App E 17,
                                   App C 7, App B 6, App H 2
```

Both tap switch-offs followed a 1.3–1.9 s stall with App D in front.

**Conclusion:** the fix holds for the case found (tap switched off 23 times in
one day before, twice in a week after). Stalls of 1–3 s remain, concentrated on
App D and App E, the two apps that already showed about 130 ms per activation
with the filters paused. Likely `wincycle`'s own AX observers on them; not yet
confirmed. `loginwindow` stalls are at the lock screen, where no keys reach the
tap anyway.
