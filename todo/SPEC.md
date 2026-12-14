# Todo — specification

What the app does, in testable points. The implementation follows this file.
The *why* behind it lives in `DESIGN.md` (goals, decision log); the clickable
reference is `prototype/todo-vim.html`. Where this spec and the prototype
disagree, this spec wins.

**How to read it**

- Every point has an ID (`B-3`, `SND-7`) so it can be referred to in review,
  commits and tests. IDs are stable: a deleted point leaves a gap, a new point
  gets the next free number in its section.
- **DECIDE** marks a choice that is still open. The text after it is the
  proposed default, used if nothing else is decided.
- ***(new)*** marks a point that isn't in the prototype: something the real
  app needs that the prototype never had to answer. Worth a closer look.
- **v1** is the first build. Points marked *(later)* are specified but not
  part of v1.
- "Task" means an item you can finish; "group" means a heading that holds
  tasks (see GRP). "The targets" means the marked tasks if any are marked,
  otherwise the focused one (see MRK).

---

## 1. Scope

- **SC-1** v1 is the board, quick capture, groups, marks, sending and moving,
  done with time spent, links (open, add, remove, reorder; opened per rule in
  a chosen browser and mode, including private windows), references in titles
  becoming links, the clipboard pill, undo, the live filter, and local
  persistence.
- **SC-2** v1 has no network access. Link titles come from the clipboard
  pattern only (see CLP); fetching titles from Jira/GitLab is *(later)*.
- **SC-3** v1 runs on the work machine and the personal machine, built from
  source on each (as the overlay spike).
- **SC-4** Out of v1, parked in `DESIGN.md`: search beyond the filter, a
  "blocked" state, expected time, capture from screenshots, vim keys inside
  text fields, turning an existing task into a grouped one, tags,
  sync, a phone.

---

## 2. App shell

- **APP-1** A menu bar app (`LSUIElement`): no Dock icon, no main window.
- **APP-2** Two panels, both non-activating `OverlayPanel`s: the **board**
  and **quick capture**. The app you were in stays active; closing a panel
  returns focus to it.
- **APP-3** Two global hotkeys, registered as Carbon hotkeys on hyper chords
  re-emitted by the Hammerspoon fn layer (no permissions):
  - one opens the board, caps+Return
  - one opens quick capture, caps+o
- **APP-4** *(new)* Pressing the board hotkey while the board is open closes it.
  Pressing it while capture is open moves the unsaved task to the board
  (CAP-9).
- **APP-5** Esc on the board, with nothing else to clear, closes the board
  (see KEY-ESC).
- **APP-6** *(new)* A panel closes when another app takes focus (as Spotlight
  does). Anything in progress is **accepted**, as with Return (a half-typed
  task is saved, a date pill is sent); `u` reverts it.
- **APP-7** *(new)* No menu bar and no menu bar item: a pure overlay, like
  Spotlight. The app registers itself as a login item (`SMAppService`) on
  first launch.
  - **DECIDE** how to quit, since nothing else can. Proposal: `ZZ` on the
    board.
  - A menu bar item may come later if it turns out to be needed.
- **APP-8** *(new)* A minimal URL scheme, as a development aid for scripted
  tests (as the overlay spike used it): `<app>://board`, `<app>://capture`,
  `<app>://quit`. No parameters.
- **APP-9** No special permissions (no Accessibility, no Screen Recording).
  If a feature turns out to need one, it is a logged decision first.
- **APP-10** *(new)* Keyboard only: no mouse interactions in v1 (no clicking
  rows, pills or options). The only mouse-related rule is APP-6.
- **APP-11** **No key hints in the UI:** the interface shows content, not
  instructions. Keys are learned from a key reference, not from labels on
  screen. Exception: inside a menu, every option shows its key (link letters,
  time digits, "+ add · o"), because that is how you choose. Messages state
  what happened, not what you could do next.

---

## 3. Data

- **DAT-1** An item is a **task** or a **group**.
- **DAT-2** Task fields: `id` (UUID), `title` (one line, not empty), `due`
  (a calendar day or none, no time of day), `done` (bool), `doneAt`
  (timestamp), `spent` (minutes or none), `links` (ordered list of URLs),
  `parent` (group id or none), `order` (manual position), `createdAt`,
  `updatedAt`, `deletedAt`.
- **DAT-3** Group fields: `id`, `title`, `order`, `createdAt`, `updatedAt`,
  `deletedAt`. A group has **no** due date, done state, time or links.
- **DAT-4** Groups are one level: a group cannot contain a group, and a task
  belongs to at most one group.
- **DAT-5** A group is **done** when it has at least one task and all its
  tasks are done.
- **DAT-6** A group's time is the sum of its tasks' `spent`.
- **DAT-7** A group with no tasks left is deleted with its last task (GRP-12).
- **DAT-8** Deleting sets `deletedAt` (soft delete); deleted items are hidden
  everywhere and never shown again in v1.
- **DAT-9** `updatedAt` changes on every change to the item.
- **DAT-10** Marking done sets `doneAt` to now; reopening clears it.
- **DAT-11** Giving a done task a date reopens it (a date means "do it then").

---

## 4. Time model

- **TM-1** Buckets, from a task's `due` and today's date:
  - *overdue*: before today
  - *today*
  - *tomorrow*
  - *this week*: after tomorrow, up to and including this Sunday
  - *next week*: Monday to Sunday of next week
  - *later*: after next week, **or no date**
- **TM-2** **Time groups** (the units shown and moved between), in order:
  - **Now** = overdue + today
  - **Tomorrow**
  - **This week**
  - **Next week**
  - **Later** (dated tasks beyond next week, and undated tasks)
- **TM-3** The date a task gets when moved into a time group:
  - Now → today
  - Tomorrow → tomorrow
  - This week → this Friday, if that is after tomorrow; otherwise the group
    is skipped (it can't receive tasks; from Thursday on, the rest of the
    week is Tomorrow or over)
  - Next week → next week's Friday
  - Later → **no date** (the date is cleared)
- **TM-9** No key creates a date beyond next week, so in practice Later holds
  undated tasks, which never move up on their own (accepted for now: they can
  be forgotten). A date beyond next week, if it ever occurs, shows in Later
  and moves up as its week arrives (TM-8).
- **TM-4** An overdue task keeps its **date** until changed; the date is
  never changed automatically (its position may be, ORD-6).
- **TM-5** **Overdue rule (date pill only):** when **all** targets of the date
  pill are overdue (a single task included), its first step later is *today*
  (they stay in Now, no longer overdue); the next step is Tomorrow. In a mixed
  set, overdue counts as Now. `H`/`L` never use this rule (MOV-1).
- **TM-10** **Sets move together:** when several targets are sent or moved
  (marks, or a group heading), they get **one shared target group**, counted
  from the earliest of them (overdue counting as Now, except under TM-5).
  Tasks already in the target group don't change. Applies to the date pill,
  `H`/`L` and `.`.
- **TM-6** Date labels: "today", "tomorrow", the weekday ("Fri") within 7
  days, else "Mon 23 Nov"; overdue shows "2d overdue" in the warning colour.
- **TM-7** "End of week" (`tw`) is this Friday if that is still ahead,
  otherwise next week's Friday. On a Thursday, this Friday is tomorrow.
- **TM-8** *(new)* The day changes at local midnight while the app runs: buckets
  recompute, nothing else changes.

---

## 5. The board: layout

- **B-1** Three **fixed** columns, left to right: **Done** | **Now** |
  **Upcoming**. They never move sideways; `h`/`l` only move the focus between
  them.
- **B-19** Upcoming holds the later time groups under headings, top to
  bottom: Tomorrow, This week, Next week, Later. Every heading is always
  shown; an empty one shows "—" (so a task can be moved into it).
- **B-2** The board opens on **Now**, focused on the first task.
- **B-3** **Focus line:** a fixed horizontal line at **60 % of the screen's
  height, measured from the bottom** (a little above the middle, so there is
  more room below for menus and the next tasks). The focused row's vertical
  centre always sits on it; the focused column slides vertically to keep it
  there. The height is a per-machine setting (CFG-4).
- **B-4** A column you leave stays where it was (it doesn't re-align), so
  nothing moves when the focus changes column. Its position is clamped so at
  least one row stays on the focus line. A column not visited yet lines up
  its first row on the focus line. Exceptions:
  - a column with a marked task centres its first marked task (MRK-6);
  - a column keeps its last position after its marks are released (MRK-7).
- **B-5** The focused column is **frosted glass**; the other columns are
  **clear glass** and their content faded to about half.
- **B-6** **Cards:** each standalone task is its own card; each group is one
  card containing its heading and its tasks shown there. No window behind a
  column; column titles float above the cards.
- **B-7** A card in a faded column keeps full strength when it is marked
  (MRK-4) or lit as the focused group elsewhere (GRP-10).
- **B-8** Column header: the column's name and its count of open items.
  Empty time groups show "—".
- **B-9** **Row content:** the title (Jira keys like `ABC-412` and MR
  numbers like `!431` shown as small chips, LNK-11); on the right: a link indicator (`↗` with a count if more than one),
  the time spent (if any), the date label (TM-6).
- **B-10** Group heading row: the group title (not bold, no glyph), progress
  "1/3", the summed time.
- **B-11** Tasks inside a group card are indented; their highlight spans the
  card's full width, square, rounded only at the card's bottom edge.
- **B-12** Done tasks: struck through, muted; they show only in Done.
- **B-13** No row ever changes height because of focus; there is no expanded
  detail on the focused row.
- **B-15** **Status line** (bottom), kept partly for the look (a little vim
  flair):
  - the mode (NORMAL, INSERT, MENU, FILTER);
  - a pending key prefix (`d`, `t`, `g`, `>` …) while a multi-key command is
    half typed;
  - the last message (e.g. "→ Fri", "Deleted 2 tasks · u to undo",
    "Already at the top");
  - the marked count ("2 marked") while anything is marked;
  - the number of open tasks ("12 open").
- **B-17** The filter bar appears at the top only while filtering (FLT).
- **B-18** *(new)* Panel size: 90 % of the screen width, the full screen
  height minus margins.
  - **DECIDE** cap the width on wide screens (e.g. 1400 pt) so the columns
    don't stretch. Proposal: yes.
- **B-20** *(new)* **Display:** panels open on the screen with keyboard focus
  (macOS's "main screen", the one holding the focused window), falling back
  to the primary display when nothing has focus. Quick capture uses the same
  rule.

---

## 6. Moving the focus

- **NAV-1** `j`/`k`: next/previous row in the focused column: group headings,
  tasks, "+N" lines and Done's "older" line (PER-7) all count as rows. Stops
  at the ends.
- **NAV-2** `h`/`l`: previous/next column (Done, Now, Upcoming). Stops at
  the ends. Only the focus moves (B-1).
- **NAV-3** Each column remembers its last focused row; `h` then `l` returns
  to the same row.
- **NAV-4** `gg`/`G`: first/last row of the column.
- **NAV-6** When the focused row disappears (sent, done, deleted, filtered
  out), the focus goes to the next row that is still there, else the one
  before, else the column is empty and nothing is focused.
- **NAV-7** Return on a task **opens its first link** (the top of its links
  list, LNK-12) directly, without the menu (`f` is the way to pick another). With marks: the focused task's.
  - a task without links: a message ("No links");
  - a group heading: a message (a group has no links of its own);
  - a "+N" line: unfolds it (GRP-8).

---

## 7. Marks

- **MRK-1** `Space` toggles a mark on the focused task.
- **MRK-2** `Space` on a group heading marks the tasks that card shows
  *there* (pressed again: unmarks them). The group itself is never marked, so
  the same group in other columns is unaffected.
- **MRK-3** While anything is marked, actions apply to the marked tasks
  instead of the focused one (the targets).
- **MRK-4** A marked task is **lifted**: slightly raised (about 2.5 %), a
  soft accent border and tint, a shadow; no glyph. A group card is lifted when
  all the tasks it shows are marked; its marked tasks then don't lift again.
- **MRK-5** Marks survive moving the focus, sending and moving tasks.
- **MRK-6** A column other than the focused one centres its first marked task
  on the focus line.
- **MRK-7** When marks are released, columns stay where they are (no scroll
  back) until focused or until the column set changes.
- **MRK-8** Done or deleted tasks lose their marks.
- **MRK-9** Marks are not part of undo.
- **MRK-10** The status line shows the count ("3 marked").
- **MRK-11** Marks remember the order they were made in (used by DONE-3).

---

## 8. Sending (the task moves, you stay)

- **SND-1** Sending changes the targets' dates; the view stays where it is,
  and the focus moves on per NAV-6.
- **SND-2** One step along the time groups: Now → Tomorrow → This week →
  Next week → Later, skipping groups that can't receive tasks (TM-3). Overdue
  counts as Now, except for the date pill's overdue rule (TM-5). Several
  targets move together (TM-10).
- **SND-5** `Tab` / `Shift+Tab`: the **date pill**:
  - Tab doesn't send yet: the target shows a pill instead of its date label
    ("→ tomorrow", "→ Fri", "→ Mon 23 Nov", "→ no date") and a faint accent
    edge; the task stays in place.
  - Each further Tab steps the pill one group later; Shift+Tab one earlier;
    stepping back to where the task is cancels the pill.
  - The pill never steps into Done ("Earlier than Now is done: x").
  - With several targets (marks, or a group heading), **every task shows its
    own pill, all with the same value** (TM-10). On a heading, the pills sit on
    the group's tasks in this time group; the heading only gets the pending
    edge.
  - The **next other key** sends (one undo step), then does its own job;
    `j`/`k` right after sending count as the move (they don't skip a row).
  - **Return** sends and does nothing else.
  - **Esc** cancels and is consumed.
  - No timer: the pill waits for the next key.
- **SND-6** `t` + letter sets the date directly, no menu:
  `tt` today, `tm` tomorrow, `tw` end of this week (TM-7), `tn` end of
  next week (its Friday), `t-` no date (= Later). `t` followed by any other key shows a hint.
- **SND-7** `==`: set today.
- **SND-9** `.` repeats the last **repeatable** change on the current
  targets. Repeatable are exactly:
  - a send: the date pill (as the same number of steps, counted from the new
    targets, TM-10), `t`+letter, `==`;
  - `x` with the time that was picked (marks done without asking; "skip"
    repeats as skip); a run over several tasks (DONE-3) is not repeatable;
  - `dd`.
  Anything else (title edits, `o`/`O`, `HJKL`, marks, links) is not; `.` then
  says "Nothing to repeat". The app only remembers the last repeatable action
  and its value.
- **SND-10** On a group heading, sending applies to the tasks the card shows
  there (GRP-11).
- **SND-11** Every send is one undo step, however many tasks it moves.

---

## 9. Moving tasks (you go along)

- **MOV-1** `H` / `L`: move the targets **one time group** earlier / later,
  along Done ← Now → Tomorrow → This week → Next week → Later (with TM-3; several
  targets move together, TM-10); the focus follows the moved task. A physical
  move: from Now, overdue included, `L` always goes to Tomorrow (no overdue
  rule; that is the date pill's, TM-5). Inside Upcoming, `L` moves a task *down* to the next heading
  ("L = later", not always "right").
- **MOV-2** `L` from Done reopens the task, due today.
- **MOV-3** `H` into Done marks the task done (with the time question); the
  view stays.
- **MOV-4** An overdue task moved into Now becomes due today.
- **MOV-5** `J` / `K`: move the target down / up in the manual order
  **within its time group only**; they stop at the headings and never change a
  date.
- **MOV-9** Several marked tasks move with `J`/`K` **only if they are
  adjacent** (directly next to each other, in the same time group and at the
  same level: all standalone, or all in the same group card); they then move
  as one block, one row per press. Otherwise: "order: only adjacent tasks
  move together".
- **MOV-7** `J`/`K` on a group heading moves the whole group in the order.
- **MOV-8** Every move is one undo step.

---

## 10. Order

- **ORD-1** Within a time group, items appear in their manual order.
- **ORD-2** Open before done; nothing else is pinned (overdue tasks are not
  pinned to the top).
- **ORD-3** New tasks go to the **end**: capture at the end of its time
  group, `O` at the end of its group's tasks (GRP-2). The exception is `o`,
  which has a position to go by: directly below the focused item (GRP-3).
- **ORD-4** A task arriving in a time group by sending or moving keeps its
  relative manual position.
- **ORD-5** Done column: newest `doneAt` first.
- **ORD-6** At the day change (TM-8), tasks that have just become overdue move
  to the **top of Now**, once, keeping their order among themselves. After
  that they are freely sortable like any other task (ORD-2).

---

## 11. Groups

- **GRP-1** `O` on a standalone task: turns it into a group of two. The group
  takes the task's title; the original task stays inside as the first task
  (same title, date, state, time); a new empty task is added below it, in
  insert mode, with the column's date.
- **GRP-2** `O` on a task inside a group, on a group heading, or on a "+N"
  line: adds a new task **at the end of that group's tasks shown there**, in
  insert mode, with the column's date.
- **GRP-3** `o`: a new standalone task below the focused item (below its
  whole group, if inside one), in insert mode, with the column's date.
- **GRP-4** A new task left empty (Esc on the empty field) is discarded; if
  `O` had made a group for it, the group turns back into the plain task. One
  undo step either way.
- **GRP-5** `i`/`A`/`cc` on a heading rename the group.
- **GRP-6** **Split across days:** a group appears in every time group where
  it has an open task, showing only that day's tasks.
- **GRP-7** Below them, a small "+N" line summarises the rest, from that
  column's point of view: "→ 2 later", "← 1 earlier", "✓ 1 done".
- **GRP-8** Return on the "+N" line unfolds those tasks in place (faded, with
  their dates); they are focusable and can be acted on; they fold away when
  the focus leaves the group.
- **GRP-9** **Done follows the split rule:** a group appears in Done as soon
  as one of its tasks is done, with only its done tasks and "→ N open". A
  group whose tasks are all done shows only in Done.
- **GRP-10** Focus on a heading or a task in a group lights the same group's
  cards elsewhere: a faint accent outline and tint, no lift, full strength in
  faded columns. What is elsewhere is summed up by the "+N" line (GRP-7).
- **GRP-11** A heading stands for the group's tasks **in this time group**:
  sending, `t`+letter, `x`, `H`/`L` and `Space` act on those. Tasks unfolded
  from the "+N" line (GRP-8) are never included. In Done, it stands for its
  done tasks. The same holds for `dd` (GRP-13).
- **GRP-12** Deleting the last task of a group deletes the group.
- **GRP-13** `dd` on a heading deletes **the group's tasks in this time
  group** (in Done: its done tasks there); the group itself goes when its last
  task does (GRP-12). Tasks on other days are never deleted from here.
- **GRP-14** A group with one task left stays a group.

---

## 12. Done and time spent

- **DONE-1** `x` on an open target asks for the time spent, in the time menu
  (MNU) below the task:
  - options: skip, 15m, 30m, 1h, 2h, half day (4h), full day (8h);
  - digits pick directly: `0` skip, `1` 15m, `2` 30m, `3` 1h, `4` 2h,
    `5` ½d, `6` 1d, shown next to each option;
  - the selection starts on **skip** (so `x` Return is "done, no time"), or
    on the task's logged time if it has one;
  - Return picks the selection; Esc cancels (the task stays open).
- **DONE-2** Picking marks the task done with that time ("skip": no time).
- **DONE-3** **Several targets** (marks, or a heading) are asked **one by
  one**: marks in the **order they were marked** (MRK-11), a heading's tasks
  in board order:
  - the menu moves to **below the task being asked about**; the focus goes
    there too (switching column if needed), so that task sits on the focus
    line; the header shows the progress ("Done · 2/3");
  - each task's selection starts as in DONE-1;
  - Return or a digit handles the current task and moves on;
  - Shift+Return or Shift+digit applies the choice to all remaining tasks;
  - Esc stops: handled tasks stay done, the rest stay open;
  - the whole run is one undo step;
  - when the run ends (or is stopped), the focus goes back to where `x` was
    pressed (or the next row there, NAV-6).
- **DONE-4** `x` on a done task (or a heading in Done) **does nothing** and
  says "Already done". Reopening goes through `L`
  (MOV-2) or a date (`t`+letter, DAT-11).
- **DONE-5** There is no other way to log time (no `s` key).

---

## 13. Delete, undo

- **DEL-1** *(new)* `dd` deletes the targets (soft delete, DAT-8), with groups as in
  GRP-12/13. The status line says what was deleted ("Deleted 2 tasks").
- **UND-1** `u` undoes the last change; `ctrl+r` redoes.
- **UND-2** Undo restores items, the focused row and the column; not marks.
- **UND-3** Each user action is one step; multi-key sessions are one step
  (a sent date pill, a run of `x` questions, creating a task with its first
  title).
- **UND-4** *(new)* The undo history lasts while the app runs, across opening and
  closing the panels; it is cleared on quit (no undo across restarts).

---

## 14. Links

- **LNK-1** `f` opens the links menu below the focused task; `f` again
  closes it.
- **LNK-2** The menu lists the task's links in their order (LNK-12), with
  short labels and a hint letter each, then "+ add · o". The first link is
  selected.
- **LNK-3** Short labels: `jira ABC-412` (…/browse/KEY), `gitlab !412`
  (…/-/merge_requests/N), `webex space` (`webexteams://`), else the host and a
  shortened path.
- **LNK-4** In the menu, Return opens the selected link; a hint letter opens
  its link directly. On the board, Return opens the first link without the
  menu (NAV-7).
- **LNK-5** Opening follows **rules** from the per-machine config (CFG-2),
  matched in order on the URL (a host or a pattern); each names a browser and
  a mode, normal or **private** (incognito). Without a matching rule: the
  default browser.
  - Opening uses the browser's own command-line flag (`--incognito` for
    Chrome/Brave, `--inprivate` for Edge, `--private-window` for Firefox),
    no permissions needed; a URL must land in a private window of an already
    running browser too (to verify on the work machine).
  - Safari can't open private windows from outside (it would need the
    Accessibility permission): a Safari + private rule opens normally and
    says so.
- **LNK-6** "+ add" (Return on it) or `o` anywhere in the menu opens a field
  for a URL inside the menu; Return adds it; Esc on the empty field closes
  the field. The clipboard pill applies (CLP).
- **LNK-7** `x` (or `dd`) removes the selected link; one undo step.
- **LNK-8** On a group heading the menu lists its tasks' links, each labelled
  with its task, without "+ add".
- **LNK-9** With marks, the menu shows the focused task's links only.
- **LNK-10** Hint letters by **kind**, so they are always the same: `g`
  GitLab, `t` Jira (ticket), `w` Webex, `c` Confluence. Other links, and a
  second link of the same kind, get position letters (`a`, `s`, …). Never
  used as hints: `j k h l`, `o`, `x`, `d`, `f`, `u`.
- **LNK-11** **References in titles become links** when a title is saved
  (capture, `o`/`O`, editing), each added at the end of the task's links if
  it isn't there yet:
  - Jira keys (`CHAL-1234`), only for the project keys listed in the config
    (so `UTF-8` stays text);
  - `!1234`: a GitLab MR in the configured default project;
    `group/project!1234`: an MR in that project;
  - full URLs; in the title, a URL is replaced by its short label (LNK-3).
  Without the matching config, nothing is detected. Keys and MR numbers stay
  in the title, shown as chips. Afterwards, links and title never change each
  other (removing the link keeps the title; editing the key out keeps the
  link).
- **LNK-12** Links are **ordered**; new links go to the end. In the menu,
  `J`/`K` move the selected link down / up (one undo step each). "The first
  link" (NAV-7) is the top of this list.

---

## 15. The clipboard pill

- **CLP-1** When a field that **creates** something opens (quick capture, a
  new task with `o`/`O`, adding a link), the app checks the clipboard for a
  URL.
- **CLP-2** If there is a fresh URL (not used or dropped before), the field
  starts with a pill: `↗ <short label>` (no ×).
- **CLP-3** The placeholder shows what Return on the empty field would
  create:
  - a GitLab MR: "Review !431" (+ ": <title>" once titles are fetched,
    *later*);
  - a Jira issue: "ABC-433" (+ ": <title>", *later*);
  - a Webex space: "Reply in Webex space";
  - anything else: the short label.
- **CLP-4** Return on the empty field creates that task (or adds that link),
  with the link attached.
- **CLP-5** Typed text becomes the title; the link stays attached.
- **CLP-6** Backspace on the empty field drops the pill.
- **CLP-7** A pill stays offered until it is used (CLP-4/5) or dropped
  (CLP-6). Esc and closing the panel don't count.
- **CLP-8** Editing an existing title never offers the pill.
- **CLP-9** The link goes on the new task, also inside a group (never on the
  group or the original task).
- **CLP-10** If macOS doesn't allow reading the clipboard without a prompt,
  the app detects only that a URL is there, shows "↗ link from clipboard",
  and reads it when the pill is used. (Probe this first; see DESIGN Open
  questions.)
- **CLP-11** **→ in an empty field with a pill** turns the placeholder into
  editable text (cursor at the end, the link still attached), in every field
  that offers the pill (capture, `o`/`O`, adding a link). Otherwise → is an
  ordinary arrow key.

---

## 16. Quick capture

- **CAP-1** One field, centred horizontally, **at the height of the focus
  line** (60 % of the screen height from the bottom, the same setting, CFG-4).
  Nothing else visible except the date pill and the clipboard pill (no hint
  text, APP-11).
- **CAP-2** The date pill shows the date the task will get ("→ today"),
  starting at today. Tab / Shift+Tab step it along the time groups: today →
  tomorrow → this week (Friday) → next week (Friday) → later (no date),
  wrapping.
- **CAP-3** Return saves the task (end of its time group) and closes the
  panel; focus returns to the previous app.
- **CAP-4** *(new)* Return on an empty field with a clipboard pill creates the task
  from the link (CLP-4); on an empty field without one, Return does nothing
  (the field stays open; Esc closes).
- **CAP-5** Esc closes capture and **discards** what was typed (capture is a
  throwaway field; Return is the way to keep it).
- **CAP-6** **Shift+Return** saves the task and opens the board focused on
  it (in its column).
- **CAP-8** Tab only steps the date; turning the placeholder into editable
  text is → (CLP-11).
- **CAP-9** *(new)* The board hotkey pressed while capturing opens the board with
  the task **not yet saved**, still in insert mode, in its time group with the
  pill's date and the clipboard pill: "keep typing, but over there". From
  there it is like any new task on the board (Return saves, Esc discards).
- **CAP-10** There is no confirmation after saving: the panel closing is
  enough.

---

## 17. Text fields

- **TXT-1** Title editing: `i` (caret at start), `A` (caret at end), `cc`
  (replace); also new tasks from `o`/`O`.
- **TXT-2** Typing works like a normal macOS text field.
- **TXT-8** **Esc with text rejects** (KEY-1): a new task is discarded, an
  edited title goes back to what it was. There is no normal mode inside text
  fields.
- **TXT-6** Return saves and leaves.
- **TXT-7** An existing title is never saved empty. **Return on an empty
  field** (only spaces counts as empty) **does nothing**, as in capture
  (CAP-4), except when a clipboard pill offers a title (CLP-4). So `cc`
  followed by Return keeps the field open; Esc brings the old title back.

---

## 18. Filter

- **FLT-1** `/` opens the filter bar at the top; typing filters live.
- **FLT-2** A task shows if its title matches (case-insensitive substring);
  a group shows if its title or any of its tasks match.
- **FLT-3** *(new)* Return closes the bar and keeps the filter; Esc on the empty bar
  closes it; Esc on the board clears an active filter first (KEY-ESC).
- **FLT-4** While a filter is active, the **matched text is highlighted** in
  titles (tasks and group headings). A group shown because one of its tasks
  matches shows all its tasks; the highlight marks the hit.
- **FLT-5** The filter covers all done tasks, also those older than Done
  shows (PER-7).

---

## 19. Menus

- **MNU-1** Only two menus exist: links (LNK) and the time question on done
  (DONE).
- **MNU-2** Menus open **inline, below the focused task** (or below a group's
  card for a heading), as a section of its card: same width, a thin divider,
  no box or shadow of their own. They push the rows below down; the focused
  row stays on the focus line.
- **MNU-3** In a menu, `j`/`k` move the selection (`h`/`l` do nothing);
  Return picks; Esc closes; the menu's own letters and digits pick directly.
- **MNU-4** Menus are a **vertical list**: one option per row, its letter or
  digit on the right.
- **MNU-5** While a menu is open, **every key belongs to it**: keys the menu
  doesn't use do nothing (they never act on the board behind it). Global
  hotkeys still work.

---

## 20. Return and Esc

- **KEY-1** **Return accepts, Esc rejects**, everywhere something is in
  progress: editing a title, a new task, quick capture, adding a link, the
  filter, a date pill, the time question. (Not quite vim, where leaving insert
  mode keeps the text; deliberately simpler.)
- **KEY-2** A run over several tasks (DONE-3) is a partial accept: Esc stops
  it, handled tasks stay done, the rest stay open.
- **KEY-3** Esc on the board itself, with nothing in progress, backs out
  (KEY-ESC below).

### Esc on the board (KEY-ESC)

In order, the first that applies:
1. a pending date pill: cancel it;
2. an active filter: clear it;
3. marks: clear them;
4. otherwise: close the board.

---

## 21. Motion

- **MOT-1** Changes animate from the old position to the new one (columns,
  cards, rows), about 300 ms, ease-out. Rapid key presses continue from the
  current in-flight position.
- **MOT-2** Moving between columns: nothing slides; the frosted glass and
  the fade cross-fade from the old column to the new one.
- **MOT-3** `j`/`k`: the focused column slides vertically under the fixed
  focus line.
- **MOT-4** A carried or sent task travels in a straight line to its new
  place if it stays visible; otherwise it fades.
- **MOT-5** Opening and closing menus, marks lifting, and the group highlight
  animate with the same timing.
- **MOT-6** *(new)* Motion stays on **regardless of macOS Reduce Motion**: the
  slides show where things go (moves, sends, the focus line), which a
  cross-fade would lose. A per-machine setting turns it off or slows it down
  (CFG-5).
- **MOT-7** The item being moved is drawn **in front of** the items it passes
  (e.g. `K` moving a task up over the one above it), for the whole animation.

---

## 22. Persistence

- **PER-1** One file per machine in `~/Library/Application Support/<app>/`,
  outside the repo and any synced folder.
- **PER-2** Written atomically (temp file, rename) after each change.
- **PER-3** Format: a **JSON** file, one array of items, with a `version`
  field.
- **PER-4** *(new)* A corrupt or unreadable file is never overwritten: the app shows
  an error and keeps a copy.
- **PER-5** The store is behind a small interface (load, save, observe), so a
  sync adapter could be added later without touching the UI.
- **PER-6** Soft-deleted items stay in the file; they are never purged in v1.
- **PER-7** *(new)* **Done shows today and the previous 7 days.** At its bottom, a
  focusable line "↓ older (N)" (N = older done tasks); Return on it shows 7
  more days. It goes away when nothing older is left. Each time the board
  opens, Done is back to 7 days. Older done tasks stay in the file.

---

## 23. Per-machine config *(partly later)*

- **CFG-1** *(new)* A config file next to the data (not in git):
  - Jira: base URL and the list of project keys (LNK-11);
  - GitLab: base URL and the default project (LNK-11).
- **CFG-2** Link rules: URL pattern → browser and mode, normal or private
  (LNK-5).
- **CFG-3** *(later)* API tokens live in the Keychain, never in files.
- **CFG-4** *(new)* The focus line's height (B-3), as a fraction of the
  screen height from the bottom; default 0.6.
- **CFG-5** Motion (MOT-6): off, normal (about 300 ms) or slow; default
  normal.

---

## 24. Keys (summary)

| Keys | Meaning | Spec |
|---|---|---|
| `j` `k` | next / previous row | NAV-1 |
| `h` `l` | previous / next column | NAV-2 |
| `gg` `G` | first / last row | NAV-4 |
| `Space` | mark / unmark | MRK-1 |
| `Tab` `⇧Tab` | date pill (or send) | SND-5 |
| `t` + `t m w n -` | set the date | SND-6 |
| `==` | today | SND-7 |
| `.` | repeat the last send, `x` or `dd` | SND-9 |
| `H` `L` | one time group earlier / later, you go along | MOV-1 |
| `J` `K` | move in the order (within the group) | MOV-5, MOV-9 |
| `x` | done (asks time) | DONE-1 |
| `dd` | delete | DEL-1 |
| `o` `O` | new task: own, below / in the group | GRP-1–3 |
| `i` `A` `cc` | edit title | TXT-1 |
| `u` `^r` | undo / redo | UND-1 |
| `f` | links menu (`J`/`K` reorder, `o` add, `x` remove) | LNK-1, LNK-12 |
| `/` | filter | FLT-1 |
| `Esc` | see KEY-ESC | §20 |
| Return | open the first link ("+N" line: unfold) | NAV-7 |

---

## 25. Open decisions (all DECIDE points)

- APP-7 how to quit · B-18 width cap
