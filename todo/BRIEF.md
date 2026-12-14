# Todo — implementation brief

For the session that builds v1. Read this first, then the files it points to.

---

## The job

- Build **v1 of the todo app** as specified in `todo/SPEC.md`.
- `SPEC.md` is the **only** source for behaviour. Every point has an ID; v1
  is everything not marked *(later)*.
- `todo/DESIGN.md` explains the *why* (goals, decision log). Read it for
  context, don't take behaviour from it where the spec says otherwise.

## Rules for this session

- **Don't use `todo/prototype/`.** It is a design tool that differs from the
  spec in many places; building from both means guessing.
- **Gaps are questions, not guesses.** When the spec doesn't answer something
  (or two points conflict), stop and ask. The answer goes into `SPEC.md` (a
  new or changed point, with an ID) before it goes into code.
- **Small, reviewable steps.** Work on a branch (`todo-v1`). Commit messages
  name the spec IDs they implement (`todo: sending (SND-1, SND-5, TM-10)`).
  Don't push unless asked.
- **Track coverage** in `todo/STATUS.md`: one line per spec ID: done, partly,
  not started, or deferred (with a reason). It is the checklist for "v1 is
  done".
- **Repo rules apply** (`CLAUDE.md`), in particular:
  - never move the user's screen unannounced (launching the app, showing a
    panel): say what will happen and wait for a go;
  - a binding change is one commit: `hammerspoon/config/keymap.lua`, the row
    in `docs/keymap.md`, and a decision-log entry;
  - `hammerspoon/` is the live config: saving a file there reloads
    Hammerspoon immediately.

## Read first

1. `CLAUDE.md`: the repo map and rules.
2. `todo/SPEC.md`: what to build.
3. `todo/DESIGN.md`: why; the decision log.
4. `overlay/DESIGN.md` and `overlay/README.md`: `OverlayKit` (panel,
   hotkey, chooser), how the spike is built, installed and tested.
5. `docs/keymap.md`: the keyboard contract (layers, what not to take).

## Technical frame

- **Package:** `todo/` is its own Swift package depending on `../overlay`
  (`OverlayKit`), per the decision log. `OverlayKit` stays app-agnostic:
  generic pieces may be added to it (logged in `overlay/DESIGN.md`), nothing
  todo-specific.
- **Toolchain floor:** Swift 6.2 tools, macOS 26 deployment target, main-actor
  default isolation (as the overlay package). **Command Line Tools only, no
  Xcode** on any machine: avoid anything that needs Xcode (macro plugins such
  as `@Generable`, previews, asset catalogs compiled by Xcode).
- **Build and install:** a script like `overlay/scripts/build-app.sh`
  (bundle, ad-hoc sign, `--install` to `~/Applications`, wait for the old
  instance before relaunching). Each machine builds from source.
- **No permissions** (APP-9).
- **Structure for testability:** keep the logic (data, time model, ordering,
  focus, marks, the key handling as a state machine) in a module without
  AppKit, with an injectable clock and store, so most spec points can be
  tested without the UI. The AppKit/SwiftUI layer renders and forwards keys.
- **Logging:** `os.Logger` at notice level under its own subsystem (info
  isn't persisted); read with `/usr/bin/log` (`log` is a zsh builtin).
- **Scripted checks:** the URL scheme (APP-8) drives the app from the shell,
  as the overlay spike did with `open -g overlay-spike://toggle`.

## Known constraints and probes

Check these early; each can change the plan.

- **`swift test` with the Command Line Tools only:** does XCTest or Swift
  Testing work on all three machines without Xcode? If not, use a small test
  runner executable instead.
- **`caps+Return` is taken by the overlay spike** (hyper+Return). The todo
  app takes it over; the spike must not run at the same time (retire it or
  move it, as a logged decision). `caps+o` is a new binding (repo binding
  rule above; it is free in `docs/keymap.md`).
- **Clipboard (CLP-10):** does reading the clipboard without a paste prompt
  the user on macOS 26? Probe before building the pill.
- **Private windows (LNK-5):** does a URL opened with the browser's private
  flag land in a private window of an already running browser, on the work
  machine (managed browser)?
- **Citrix:** Citrix Viewer turns on secure input
  (`docs/verification/2026-11-22-citrix-secure-input.md`), so the hotkeys
  will not fire while a Citrix session has focus. Not a v1 problem to solve;
  just don't spend time on it.
- **Machines:** home (macOS 27) and the new work machine (Intune, macOS 26 at
  the last check); the old work machine was being phased out. Toolchain
  versions per machine are in `docs/verification/`; check before relying on
  anything newer than the floor.

## Suggested order

Each step ends with tests, a build, a short manual checklist for the user, and
`STATUS.md` updated.

1. Probes above; package skeleton, build script, the app shell (APP), the URL
   scheme.
2. Data and persistence (DAT, PER), time model (TM) with an injectable clock.
3. The board, static: columns, groups, cards, rows, status line (B, GRP-6…10).
4. Focus and navigation, the focus line, motion (NAV, B-3/4, MOT).
5. Marks, sending, moving, order (MRK, SND, MOV, ORD).
6. Groups: creating, headings, "+N" lines (GRP).
7. Done and time, delete, undo (DONE, DEL, UND).
8. Links: menu, rules, title references, config (LNK, CFG).
9. Quick capture and the clipboard pill (CAP, CLP).
10. Text fields, filter, Return/Esc rules, menus (TXT, FLT, KEY, MNU).
11. Pass over `STATUS.md`: everything done or explicitly deferred.
