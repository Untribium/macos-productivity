# Todo — design

A keyboard-driven todo app for open points at work, built on `OverlayKit`
(layer 6, `docs/keymap.md`; framework in `overlay/DESIGN.md`).

**Status:** design. The UI is worked out in a clickable prototype
(`prototype/todo-vim.html`, see Prototype); the behaviour to build is in
`SPEC.md` (reviewed). Nothing is built in Swift yet. Name is a placeholder.

---

## Goal & constraints

**Goal:** get an open point out of your head in a few keystrokes, without
leaving what you are doing (a daily, a Webex message), and see what is due
today at a glance. Mark it done with one key.

It is a list of **open points, not a planner**: no time slots, no priorities
beyond "when, roughly". Time spent is logged when a task is done, nothing more.

- **Capture speed comes first.** Hotkey → type → Return → gone, focus back
  where it was. Anything that slows capture is out, or optional and after.
- **Keyboard-driven,** in the overlay: no Dock icon, no app to switch to.
  vim-style keys where they fit; the real rule is "everything by keyboard", so
  a visible, selectable option is fine where vim has nothing natural.
- **Local-first.** A local store is the source of truth. The app is fully
  usable offline and with no account. Sync, if ever, is an add-on, not a
  dependency.
- **Runs on every machine:** the work machine first, the personal machine too
  (less use). Nothing tied to a work-only service in the core.
- **One user.** No sharing, no assignees.
- **Desktop first.** The phone is a nice-to-have, see Open questions.
- Same rules as the rest of the repo: no admin, no special permissions.

**Non-goals:** collaboration (the Sweden move planner is a separate project,
web-based, own repo); time planning or calendars; deep hierarchies (one level
of groups only); status workflows beyond open/done; a detail view or notes.

---

## Core loop

1. **Capture**, from anywhere: hotkey, a one-line field, type, Return. Tab
   steps the date. A link on the clipboard is offered as a pill. The panel
   closes; focus returns.
2. **The board:** what is due now (today plus overdue), with Done to the left
   and the days ahead to the right. Move with `hjkl`, one key to mark done.
3. **Triage** (occasional): send tasks to another day, reorder, group them,
   open or add links, delete.

Done tasks show in the Done column: today's and earlier ones, newest first.
History beyond that is an open question.

---

## Data model

| Field | Type | Notes |
|---|---|---|
| `id` | UUID | stable, generated locally |
| `title` | string | one line |
| `due` | date? | a **day**, no time. Menus and keys are shortcuts that resolve to a date |
| `done` | bool | the only status |
| `doneAt` | timestamp? | |
| `spent` | minutes? | asked when the task is marked done |
| `links` | [{url, title?}] | Jira tickets, merge requests, Webex spaces, anything |
| `parent` | id? | the group a task belongs to; one level only |
| `group` | bool | the item is a group heading, not a task (see below) |
| `order` | sortable | the manual order within a day |
| `createdAt` | timestamp | |
| `updatedAt` | timestamp | bumped on every change; last-writer-wins later |
| `deletedAt` | timestamp? | soft delete, so a future sync can propagate deletions |

**Groups instead of subtasks.** A group is only a heading: it has no date, no
done state and no time of its own. Its tasks have those. A group is done when
all its tasks are; its time is the sum of theirs. It appears wherever its tasks
are (see "Split across days" under UI).

**Time groups:** Now (today and overdue), Tomorrow, This week, Next week,
Later. Sending a task into a week sets that week's Friday (the work week);
sending it to Later clears its date. Later also holds dated tasks beyond next
week, which move up as their week arrives; undated ones never do. Overdue
tasks show in Now; their date is not changed automatically.

**Jira and GitLab:** links are recognised by pattern (`…/browse/ABC-123`,
`…/-/merge_requests/123`) and shown with short labels (`jira ABC-123`,
`gitlab !123`). Titles come from the APIs with personal access tokens, stored in
the Keychain per machine (both are fine policy-wise; fetching titles is
later). Jira keys and MR numbers in a title become links, using per-machine
base URLs; without them (personal machine), nothing is detected.

---

## Storage

A single file per machine in `~/Library/Application Support/<app>/`, outside
the repo and outside any synced folder. Atomic writes (write temp, rename).
Format: a JSON file with a `version` field (simple, diffable, fine for
thousands of items). Soft-deleted items are kept, never purged in v1.

**Sync seam:** the app talks to a small store interface (load, save, observe).
A sync adapter, if one is ever written, sits behind it and maps to the remote
using `id`, `updatedAt` and `deletedAt`. Nothing in the UI knows sync exists.

---

## UI

Built on `OverlayPanel`. What follows is settled in the prototype; the
remaining variants are switches there and are listed under Open questions.

### The board

- **Three fixed columns:** Done | Now | Upcoming. Upcoming holds Tomorrow,
  This week, Next week and Later under headings. The columns never move
  sideways; `h`/`l` only move the focus, and the glass cross-fades.
- **A fixed focus line:** the focused task always sits at the same height; on
  `j`/`k` the column slides under it. Everything moves smoothly (about
  300 ms). A column you leave stays where it was, so `h` then `l` returns to
  the same task and nothing moves when you change column.
- **The column you are in** is frosted glass; the others are clear glass and
  faded. A marked task keeps full strength in a faded column.
- **Each task is its own card** (each group one card with its tasks), with no
  window behind the column.
- **The focused row never grows,** so nothing in the board jumps. There is no
  detail area: the row shows links, time and date, and `f` the links.
- **Order:** manual within a day (`J`/`K`). Overdue tasks start on top but are
  not pinned.

### Moving and sending

- `hjkl` moves the focus. **`HJKL` moves the task** (or the marked tasks) and
  you go along: `H`/`L` one time group earlier or later, `J`/`K` up or down in
  the order within its group (never changing the date; several marked tasks
  only if adjacent). Each press is one undo step.
- **Sending** moves a task in time while you stay put; the focus goes to the
  next task. `Tab` shows a date pill ("→ tomorrow"), more Tabs step it, the
  next key sends it, Esc cancels. `t` plus a letter sets a day directly: `tt`
  today, `tm` tomorrow, `tw` end of this week, `tn` end of next week, `t-` no
  date (Later). `==` sets today. When everything Tab moves is overdue, its
  first step is today; `L` always goes to tomorrow. Several tasks move
  together to one shared target. No key gives a date beyond next week.
- `.` repeats the last send, `x` with its time, or `dd`.

### Marks

- **Space marks** a task; actions then apply to the marked tasks instead of
  the focused one. Marks survive moving and sending, so mark, then Tab Tab Tab
  keeps pushing. Esc clears them. Done or deleted tasks lose their marks.
- A marked task is **lifted** (slightly raised, accent edge, shadow). Space on
  a group heading marks the tasks that card shows there, never the group as
  such.
- Columns other than the focused one centre their first marked task on the
  focus line, so marks stay in view as they move; releasing them doesn't
  scroll the column back.

### Groups

- `O` on a task turns it into a group of two (the group takes its title) and
  adds a new task; `O` inside a group adds a task to it. `o` adds a task of
  its own below (below the whole group, if inside one). A new task left empty
  is discarded, and a group made by that `O` turns back into the plain task.
- **Split across days:** a group shows in every column where it has a task,
  with only that day's tasks and a small line for the rest (`→ 2 later ·
  ✓ 1 done`; Return unfolds it). This includes Done.
- Focus on a group or one of its tasks lights the same group elsewhere (faint
  outline); the "+N" line says what is elsewhere.
- A heading stands for the group's tasks in this time group (never tasks
  unfolded from the "+N" line): `x`, sending and moving act on those; the
  date pill shows on each of them.

### Done and time

- `x` marks done and asks for the time spent: 0 skip, 1 15m, 2 30m, 3 1h,
  4 2h, 5 half day, 6 full day (digits shown next to the options). It starts
  on skip, so `x` Return is "done, no time" and `x 3` "done, an hour".
- **Several tasks** (marks, or a group heading) are asked **one by one**,
  marks in the order they were marked: the menu moves to below each task in
  turn, and the focus with it. Return or a digit handles it and moves on,
  `Shift+Return`/`Shift+digit` applies the choice to all the rest, Esc stops
  (handled tasks stay done). One undo step.
- `x` on a done task does nothing; reopening is `L` or a date.
- Time is only asked on done; there is no separate key to log it.

### Links

- **Return** on a task opens its first link; `f` opens the links menu below
  the task to pick another, `f` again closes it (as in Vimium).
- **Hint letters by kind,** so they never change: `g` GitLab, `t` Jira, `w`
  Webex, `c` Confluence; others by position. `f g` always opens the MR.
- Links are ordered (`J`/`K` in the menu); new ones go to the end. **"+ add ·
  o"** adds one, `x` removes the selected one.
- **References in titles become links** when the title is saved: Jira keys
  (from a configured list of projects), `!1234` and `group/project!1234` for
  GitLab MRs, and full URLs (shown in the title by their short label).
- **Browser and mode per rule:** per-machine rules pick the browser and
  whether it opens a private window (via the browser's command-line flag; not
  possible for Safari without a permission).
- **Clipboard:** a fresh link on the clipboard is offered as a pill
  (`↗ gitlab !431`) wherever a link or a task is created: quick capture, a new
  task with `o`/`O` (the link goes on the new task, also inside a group), and
  adding a link. Editing an existing title never offers it. The placeholder
  shows the title Return would create. Typing keeps the link attached;
  Backspace on the empty field drops it. The pill stays offered until used or
  dropped (Esc doesn't count).

### Menus

There are only two: the **links menu** (`f`) and the **time question on done**
(`x`). The date has no menu: `t` plus a letter sets it directly (`tt`, `tm`,
`tw`, `tn`, `t-`; `t` followed by anything else shows a hint).

Menus open **inline, below the task**, as a section of its card (same width, a
divider, no box of their own), and push the tasks below down. They are a
vertical list, one option per row with its key on the right; `j`/`k` move,
Return picks, Esc closes. While a menu is open, every key belongs to it.

### Return

Return on a task opens its first link directly; `f` opens the menu to pick
another. On a "+N" line it unfolds the tasks shown there. `i` edits the title.

### Quick capture

- One field, at the height of the board's focus line. Return saves and
  closes; Shift+Return saves and opens the board on the new task; the board
  hotkey moves the unsaved task to the board to keep typing there.
- A **date pill** in the field (`→ today`); Tab and Shift+Tab step it.
- The clipboard pill as above; → on the empty field turns its placeholder
  into editable text.
- No hint text and no confirmation: the panel closing says it was saved.

### Text fields

- Typing is a normal text field. **Esc on an empty field leaves at once** (a
  new task is discarded, an edited title stays as it was, the filter clears).
- **Return accepts, Esc rejects:** with text, Esc discards a new task or
  reverts an edited title, as it cancels a date pill or the time question.
  There is no vim mode inside text fields for now.

### Search

Only a live filter for now (`/`). Search gets its own design session.

---

## Prototype

`prototype/todo-vim.html` is a single self-contained page: a fake desktop with
the overlay on it, and a rail of switches for the variants still open. Open it
in a browser; Return opens the list (standing in for `caps+Return`), `c` opens
quick capture, `,` moves the keyboard into the switches. A copy is published as
a private artifact (`https://claude.ai/artifact/VqdLyxAkF5FVyUGMRzMfjh`); the
file in the repo is the source of truth.

The prototype is a design tool, not a reference for building: it differs from
`SPEC.md` in many places. The implementation works from the spec only; when
the spec leaves a gap, the gap comes back as a question, gets answered
(possibly by looking at the prototype together), and goes into the spec.

---

## Open questions

- **History beyond Done:** Done shows the last 7 days and loads older ones on
  request; a view of its own, or reporting on logged time, may come later.
- **Clipboard on macOS 26:** does reading it without a paste prompt the user?
  If so, check for a URL first and read only when the pill is accepted. Probe
  in the Swift spike.
- **Webex:** there is no "copy link to a message", and bots are not allowed
  at work. Options: copy the space link and capture with your own title (no
  token), or forward messages to a private "todo inbox" space read through an
  integration (OAuth, 90-day refresh token; check that users may authorise
  integrations). Personal access tokens last only 12 hours.
- **Parked, to raise later:** a "blocked" state with a reason and a follow-up
  date; expected time per task (an "I have 15 min" filter, expected vs
  actual); capture from a screenshot (text recognised locally, for things
  without links such as Citrix windows; probe whether `screencapture -i` needs
  a permission); vim keys inside text fields (a normal mode in the field, with `h`/`l`, `w`/`b`, `d`/`c` and so on); turning an existing
  task into a grouped one; tags (`#`, `@`) as chips.
- **Phone (work phone):** low priority now that To Do parity is no longer a
  goal (see the decision log). If it comes back, Microsoft Graph access is
  gated on tenant consent: check with Graph Explorer
  (`GET https://graph.microsoft.com/v1.0/me/todo/lists`) before anything else,
  and never borrow another app's client ID.
- **Name.**

---

## Decision log

Append-only. Each entry: what was decided, why, and what it rules out.

| Date | Decision | Rationale | Rules out |
|---|---|---|---|
| 2026-11-08 | **Separate from the Sweden move planner;** no shared core | Opposite optimizations: this one wants less structure for capture speed, that one wants more (subtasks, status, comments, assignees, server state). Different platforms too (native Swift vs web). A shared core would be a task struct in two languages. | A common task library or backend for both |
| 2026-11-08 | **Local-first, no sync stack in the core** | Must work on the personal machine as well as the work one, offline and with no account. Sync is a later adapter behind a store interface. | Building on OneDrive files, Graph, iCloud or any other sync service as the source of truth |
| 2026-11-08 | Data model maps one-to-one onto Microsoft To Do | The most plausible phone route for work is To Do via Graph, on the company's own Microsoft 365. Matching fields now (date-only due, done, links, soft delete, updatedAt) makes a later adapter a mapping, not a migration, and costs nothing. | Fields with no To Do equivalent in the core model, unless decided explicitly |
| 2026-11-08 | Lives in `todo/`, its own Swift package depending on `../overlay` | Keeps the framework free of app code and the dependency one-way (`overlay/DESIGN.md`). | Adding the todo app as another target inside the overlay package |
| 2026-11-09 | **Microsoft To Do parity is no longer a goal** (supersedes the 2026-11-08 mapping entry) | Groups with dated tasks, logged time and the manual order have no clean To Do equivalent, and a To Do sync is unlikely. The model follows the UI. | Constraining the model to To Do's fields |
| 2026-11-09 | **Work out the UI in a clickable HTML prototype** first, kept in `prototype/` | Key feel, motion and layout are cheaper to iterate in a browser page than in Swift; variants sit side by side as switches. | Designing the keys on paper only; building UI variants in Swift |
| 2026-11-09 | **Columns in time with a fixed focus line** (Done, Now, then the days ahead) | Seeing tasks laid out by day makes "when" visual, and moving a task is moving it sideways. A fixed line keeps the eye still while the board moves. | A single list with date groups; a list that scrolls like a list |
| 2026-11-09 | **Groups instead of main tasks with subtasks** | A main task was really a heading. Making it one removes the "whose date, whose done" ambiguity: only tasks have dates, done states and time. Groups split across days. | Dates or done states on a parent; deeper nesting |
| 2026-11-09 | **Modeless moving: `HJKL` move the task, sending keeps the view** (Tab, `>>`, `t`+letter) | A "pick up" mode needed confirming and an Esc that reverts, which isn't vim. Every press as one undo step is simpler, and sending covers "I'll do it tomorrow" without leaving Now. | A grab mode (`v`); a separate range selection (`V`) |
| 2026-11-09 | **Marks with Space** for several tasks, shown lifted | Non-contiguous selection that survives moving and sending; actions apply to marks, otherwise the focused task. `u` covers mistakes, so no confirmations. | Contiguous range selection as the way to act on several tasks |
| 2026-11-09 | **No detail view, no notes** | Everything a detail view held has a direct key (title, date, done, time, links); context lives behind the links. | A per-task screen; a notes field |
| 2026-11-09 | **Links through an inline menu, always confirmed** (`f`, Return) | Opening a browser leaves the app; one confirming key prevents opening the wrong link. Matches Vimium/qutebrowser's `f`. | Opening the only link directly |
| 2026-11-09 | **Scripted link handling, no AI** for "review <link>" | A pattern match on the URL is instant and always right; the title comes from the Jira/GitLab API. Apple's on-device model got simple dates wrong in a test. | An on-device or cloud model in the capture path |
| 2026-11-09 | **Time spent asked on done, per task** (one by one for several) | Logged time is only useful if real; asking once and splitting or copying guesses. | Splitting one answer across tasks; copying it to each |
| 2026-12-13 | **`o` = new task of its own, `O` = new task in the group** | The plain new task is the common case and gets the unshifted key, close to vim's `o` (a new line at the same level). Grouping is the deliberate, heavier move, like `HJKL` next to `hjkl`. | `O` meaning "above"; `o` creating groups |
| 2026-12-14 | **Time groups: Now, Tomorrow, This week, Next week, Later**; a week means its Friday; Later means no date | Matches how work is planned: by work week. "Later" really meant "no particular day"; a fixed Monday piled everything up on one day. Undated tasks never resurfacing on their own is accepted for now. | "Rest of this week" with a day after tomorrow; Later as next Monday; a separate No date group |
| 2026-12-14 | **Three fixed columns, Done \| Now \| Upcoming**; no sideways movement | Calmest to read: only the focus moves between columns, the columns stay put. In Upcoming, moving a task up or down across a heading changes its day, so "when" stays visual without horizontal motion. | The stacked carousel; columns sliding sideways |
| 2026-12-14 | **No vim mode inside text fields** for now; Esc with text saves and leaves (capture: discards) | Keeps text fields simple and standard; the double Esc (first to normal mode, then to leave) felt awkward. Titles are short, and macOS's emacs keys cover quick fixes. | A normal mode inside fields; Esc Esc to leave |
| 2026-12-14 | **Return accepts, Esc rejects, everywhere** (supersedes "Esc with text saves" from the entry above); losing focus accepts | One rule for every field, pill and menu; being able to throw away an edit is useful, and Esc already cancelled the date pill and menus. Losing focus accepts, because losing a half-typed task to a stray click is worse than keeping it (`u` reverts). | Esc saving text (vim's insert-mode behaviour); losing focus discarding |
| 2026-12-14 | **No detail strip** | Everything it showed is on the row (link count, time, date), the group heading (progress, total) or the "+N" line (what is elsewhere, and Return shows it). | A fixed detail area below the board |
| 2026-12-14 | **Return opens a task's first link directly** (supersedes "always confirmed" from the 2026-11-09 links entry for Return only; `f` keeps its menu) | Opening a link is the most common thing to do with a task, and Return is a deliberate key, so the wrong-link risk is small. | Return unmapped; Return editing the title |
| 2026-12-14 | **Lifted marks; three fixed columns make `M`, `0`, `$` unnecessary** | Lifted reads best; with three columns, `h`/`l` reach any column in at most two presses. | Dot marks; column-jump keys |
| 2026-12-14 | **Tab is a date pill, sent on the next key; `>>`/`<<` and `+`/`-` removed** | The pill shows where a task goes before it leaves; `>>` was the same two keys without that, and `+`/`-` duplicated the pill and `t`+letter. Without `+`/`-` no key gives a date beyond next week: fine for now, revisit when needed. | Sending at once with Tab; a timer on the pill; `>>`/`<<`; date steps beyond next week |
| 2026-12-14 | **`H`/`L` = one time group, `J`/`K` = order only** (supersedes `J`/`K` crossing headings in Upcoming) | One meaning per key pair: "later/earlier" and "up/down in the list"; reordering never changes a date by accident. Adjacent marked tasks move together as a block. | `J`/`K` changing dates; `H`/`L` as plain column moves; non-adjacent tasks moving together |
| 2026-12-14 | **`.` repeats sends, `x` with its time, and `dd`** | vim's repeat, kept to actions that are one complete step with a clear "same again"; the app remembers only the last one and its value. | Repeating edits, new tasks, moves, marks or link changes |
| 2026-12-14 | **Several tasks move together to one target; the overdue rule only for Tab** | A set (marks, a group) should land in one place, with one pill value. Tab is about the date, so on overdue tasks its first step is today; `L` is about the place, and overdue tasks already sit in Now, so it always moves on to tomorrow. The difference between Tab and `L` is deliberate. | Each task stepping from its own day; the overdue rule for `H`/`L` |
| 2026-12-14 | **`x` doesn't reopen; runs ask in marking order, the menu moving to each task; the time starts on skip** | Toggling back with `x` was too easy to trigger by accident; `L` and a date reopen deliberately. Marking order follows your train of thought, and a menu at the task itself answers "which one?" without a highlight. Skip first makes "done" the one-key default. | `x` toggling; asking in board order with the menu staying put; 15m as the default |
| 2026-12-14 | **Links: kind-based hint letters, ordered links, references in titles become links, private windows by rule in v1** | Kind letters make `f g` a habit for the MR on review tasks; with Return opening the first link, the order matters; typing a Jira key or `!1234` should be enough to get the link; some links must open in a private window, which the browsers' own flags allow without permissions. | Position-only hints; unordered links; title keys as display-only chips; the default browser for everything in v1 |
| 2026-12-14 | **`dd` on a heading deletes only the group's tasks in that time group**; no `gx`; no × on the pill | The same "a heading means its tasks here" rule everywhere, also for the most destructive key; nothing on other days is deleted unseen. `gx` duplicated Return and `f`. The × suggested clicking in a keyboard-only app. | `dd` deleting a whole group from one place |
| 2026-12-14 | **No key hints in the UI** (only menu options show their keys); capture at the focus line, Shift+Return to save and open the board, → to edit the clipboard suggestion | The interface shows content, not instructions; hints took space and are only needed until the keys are known. A local Shift+Return doesn't depend on how the board hotkey is set up; the board hotkey then means "keep typing over there". → in an empty field has no other job and is how shells accept suggestions. | Hint text in capture; a confirmation toast; Tab accepting the suggestion |
| 2026-12-14 | **Settled for v1:** `caps+Return` board and `caps+o` capture; vertical-list menus (`j`/`k` only); motion on regardless of Reduce Motion (a per-machine setting instead); JSON with a version field; no purging; Done shows 7 days with "older" on request; matched filter text highlighted | The remaining prototype variants and open questions, decided during the spec review. Motion stays on because the slides show where things go. | Pills menus; following Reduce Motion; SQLite; an unlimited Done column |
| 2026-12-14 | **No quit key in v1; panel width capped at 1400 pt**; the spec is the only source for building | Quitting is a development need, covered by the URL scheme. The cap keeps three columns readable on wide screens. The prototype differs from the spec in many places, so building from both would mean guessing. | `ZZ` or a quit menu; an uncapped panel; building from the prototype |
