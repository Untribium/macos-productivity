# Input source shortcut moves the menu-bar label, not the layout (work-new)

- **Date:** 2026-12-01 to 2026-12-07
- **Question:** on work-new only, `caps+space` changes the input source shown
  in the menu bar, but typing keeps the old layout until a window switch.
  Where is the delay, and what avoids it?
- **Machine / keyboard:** work-new (Mac17,9), macOS 26.7.2, built-in keyboard
  (ISO, CH). Sources: US (ISO-safe) + Swiss German. Intune-managed.

## Probe

`hammerspoon/probes/active.lua`, read-only: on `hs.keycodes.inputSourceChanged`
it logged `currentSourceID()`, `currentLayout()` and the front app; a keyDown
tap logged `getCharacters()` for keycodes 6 and 16 only (CH Y and Z) — the
characters the system attached to the event before the app got it.

## Output

`.live/log.txt`, `probe:` lines. Sequence typed in TextEdit: Z Y,
`caps+space`, Z Y, `cmd+tab` `cmd+tab`, Z Y. On screen: `zyzyyz`.

```
2026-12-01T10:33:30 I probe: key16  chars="z"  sourceID=com.apple.keylayout.SwissGerman  front=TextEdit
2026-12-01T10:33:31 I probe: key6  chars="y"  sourceID=com.apple.keylayout.SwissGerman  front=TextEdit
2026-12-01T10:33:33 I probe: key16  chars="z"  sourceID=com.apple.keylayout.SwissGerman  front=TextEdit
2026-12-01T10:33:34 I probe: key6  chars="y"  sourceID=com.apple.keylayout.SwissGerman  front=TextEdit
2026-12-01T10:33:36 I probe: changed#4  sourceID=org.unknown.keylayout.USISO-safe  layout=US (ISO-safe)  method=nil  map[6]=z  front=TextEdit  secureInput=false
2026-12-01T10:33:38 I probe: key16  chars="y"  sourceID=org.unknown.keylayout.USISO-safe  front=TextEdit
2026-12-01T10:33:39 I probe: key6  chars="z"  sourceID=org.unknown.keylayout.USISO-safe  front=TextEdit
```

The system source changes at 10:33:36, at the `cmd+tab`, not at the
`caps+space` before 10:33:33. Apps follow the system correctly; the system
itself is late. The user then noticed the switch lands on the next **modifier
press** (cmd down, not up).

Elimination, each run the same way in TextEdit:

| Variant | Result |
|---|---|
| TextEdit, IntelliJ, Webex | same delay in all three |
| `⌃⌥⇧⌘Space` pressed by hand (no Hammerspoon in the path) | same delay |
| Row 61 moved to `⌃Space` (macOS default, one modifier), pressed by hand; restored to `(32, 49, 1966080)` afterwards | same delay, so the chord is not the cause |
| `⌃⌥⇧⌘Space` by hand again, after `1330139` removed `hs.window.filter` (whose stalls delayed the fn tap's key events, so key release order could have been the trigger) | same delay, so tap latency is not the cause |
| Input menu in the menu bar, by mouse | instant |
| ABC + Swiss German instead of the custom US (ISO-safe) | same delay |
| Hammerspoon posts a synthetic cmd down/up 50 ms after `caps+space` | same delay |
| `hs.keycodes.currentSourceID(next)` on `alt+shift+space` (Carbon hotkey) | **instant**, and keeps working on repeated presses |

Also seen: after two shortcut switches, further presses do nothing at all.

Last row, verbatim:

```
2026-12-07T11:07:31 I probe: direct: com.apple.keylayout.SwissGerman -> org.unknown.keylayout.USISO-safe  ok=true  now=org.unknown.keylayout.USISO-safe  (of com.apple.keylayout.SwissGerman, org.unknown.keylayout.USISO-safe)
2026-12-07T11:07:32 I probe: changed#2  sourceID=org.unknown.keylayout.USISO-safe  layout=US (ISO-safe)  method=nil  map[6]=z  front=TextEdit  secureInput=false
2026-12-07T11:07:35 I probe: key16  chars="y"  sourceID=org.unknown.keylayout.USISO-safe  front=TextEdit
2026-12-07T11:07:35 I probe: key6  chars="z"  sourceID=org.unknown.keylayout.USISO-safe  front=TextEdit
2026-12-07T11:07:38 I probe: direct: org.unknown.keylayout.USISO-safe -> com.apple.keylayout.SwissGerman  ok=true  now=com.apple.keylayout.SwissGerman  (of com.apple.keylayout.SwissGerman, org.unknown.keylayout.USISO-safe)
2026-12-07T11:07:38 I probe: changed#3  sourceID=com.apple.keylayout.SwissGerman  layout=Swiss German  method=nil  map[6]=y  front=TextEdit  secureInput=false
2026-12-07T11:07:40 I probe: key16  chars="z"  sourceID=com.apple.keylayout.SwissGerman  front=TextEdit
2026-12-07T11:07:40 I probe: key6  chars="y"  sourceID=com.apple.keylayout.SwissGerman  front=TextEdit
```

## Settings read along the way

Rows 60/61 typed correctly (60 `(65535, 65535, 0)` disabled, 61
`(32, 49, 1966080)` enabled). US (ISO-safe) is missing from
`com.apple.HIToolbox AppleEnabledInputSources` but present in
`com.apple.inputsources AppleEnabledThirdPartyInputSources`, which is where a
third-party layout belongs. No TSM or per-document input settings in
`defaults read -g`.

## Event taps on keyboard events

`CGGetEventTapList`, run as a Swift snippet on stdin (`swift -`), filtered to
taps on keyDown, keyUp or flagsChanged:

```
tap 135497281  enabled=1  FILTER  point=1  pid= 2704  [keyUp]  Hammerspoon
tap 982906996  enabled=1  FILTER  point=1  pid= 2704  [keyDown]  Hammerspoon
tap 42999170  enabled=1  FILTER  point=1  pid= 2704  [keyDown,keyUp]  Hammerspoon
tap 1025202362  enabled=1  FILTER  point=1  pid= 1587  [keyDown,keyUp,flags]  DgSessionSvc
tap 1189641421  enabled=1  listen  point=1  pid= 1932  [keyDown,keyUp,flags]  ViewBridgeAuxiliary
tap 1649760492  enabled=0  listen  point=1  pid= 1517  [keyDown,keyUp,flags]  universalaccessd
tap 846930886  enabled=1  listen  point=1  pid=  881  [keyDown,keyUp,flags]  ViewBridgeAuxiliary
```

(The first two Hammerspoon taps were the probe's own. Hammerspoon's taps never
watch flagsChanged.) `DgSessionSvc` is
`/usr/local/dgagent/dgdaemon.app/Contents/Frameworks/DgSessionSvc.app`:
Digital Guardian, the corporate DLP agent, with a **filtering** tap on
modifier changes.

## Conclusion

On this machine, the OS input-source shortcut acts as if the modifier release
is never seen: label first, commit on the next modifier event. Not the apps,
not Hammerspoon, not the layout, not rows 60/61, not the chord.

Most likely a **macOS 26 bug**: the same symptom (icon changes, source does
not until a focus change) is widely reported on 26, often tied to key release
timing, and flurry on 27.0.1 does not show it. Web search 2026-12-07:

- macism, which ships a "Stable Mode" workaround for exactly this:
  <https://github.com/laishulu/macism>
- "A Swift input method switcher works only after changing focus to another
  window": <https://developer.apple.com/forums/thread/748791>
- "macOS 26: Control + Space input switch fails intermittently":
  <https://discussions.apple.com/thread/256254361>
- FB24297598, `⌃Space` switch reverts depending on key release (26.5.2):
  <https://developer.apple.com/forums/thread/841799>

Nothing found connecting Digital Guardian to input switching; its filtering
tap is not ruled out, but no longer the prime suspect. Either way, neither can
be changed without admin.

Selecting the source directly works. `caps+space` now calls
`modules/inputsource.lua` instead of re-emitting hyper+space
(`hammerspoon/DESIGN.md`, Decision log 2026-12-07).
