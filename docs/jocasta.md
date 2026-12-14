# Jocasta on ultron

[Jocasta](https://github.com/zhivko-kocev/jocasta) is the default boss for workspace 1: a terminal program (Rust, ratatui) that runs a boss and many threads, each thread being an omp session on its own branch and worktree. Its per-project and per-thread tabs are **Jocasta tabs**, inside the boss window; they are not sway workspaces. ultron installs it from its releases, starts it at login, and connects it to the desktop. Any other agent can be the boss instead (`omp` ships too); see [agents.md](agents.md). Why it is the default: [adr/0001](adr/0001-jocasta-is-the-default-boss.md).

## Install

mise installs Jocasta from its GitHub releases with the other agent tools (`"github:zhivko-kocev/jocasta" = "latest"` in `/etc/mise/conf.d/ultron-tools.toml`, step `agents`), checking the release's checksums and build attestations; nothing is built on the PC. `ultron update` upgrades it with `mise upgrade` and, when its version changed while it runs, tells you to restart it (Ctrl+B, Alt+Q, then Super+B). omp is not pinned: mise keeps it at the newest release that is at least 7 days old (`minimum_release_age`, [adr/0006](adr/0006-omp-waits-7-days.md)), as every tool but Jocasta itself.

The step `ultron install jocasta` (a default step; it does nothing when `BOSS` isn't `jocasta`) needs no root:

1. Checks that `jocasta --version` runs.
2. Runs `jocasta setup --yes` when `~/.jocasta/agent/setup/` holds no markers (setup never ran here), so a fresh install asks nothing. Later setup changes are listed by Jocasta when it starts: run `jocasta setup` to read and apply them.
3. Writes `~/.jocasta/agent/projects.yaml` if missing (roots `~/Projects`, and `~/Work` when it exists, depth 1).
4. Writes the palette (below).

The first thing to do in a fresh boss pane is `/login` (omp's sign-in).

## How it runs

- sway starts `ultron boss --start` at login. It opens `foot --app-id=ultron-boss` on workspace 1 running `$BOSS` with `~/.local/lib/ultron/agent-bin` first on PATH, so an agent's `sudo` goes through the popup that shows the command and folder ([security.md](security.md)).
- Closing the boss window stops every thread; they resume on the next start. Super+W asks before closing it.
- Quit Jocasta with Ctrl+B, Alt+Q.

## Palette

`ultron apply` (and so every `ultron theme`, font change or `ultron install jocasta`) writes `~/.jocasta/agent/palette.json` when `~/.jocasta/agent` exists: `font` (the `FONT` setting) and `colors` (`bg-0`…`bg-3`, `fg`, `fg-2`, `fg-3`, `comment`, `blue`, `cyan`, `yellow`, `red`, `green`, `purple`, `orange`). The text colours follow Jocasta's readability rule on `bg-0`, `bg-1` and `bg-2`: `fg` and `fg-2` have at least 4.5:1 contrast, `fg-3` and `comment` at least 3:1. Each takes the theme's colour (`FG`, `FG_DIM`, `MUTED`) when it passes and otherwise the next brighter one along `MUTED`, `FG_DIM`, `FG` (Nord's `MUTED` becomes its `FG_DIM`), so dim text stays readable. Jocasta's dock and its windows use them and follow the file live: a theme change shows at once, no restart. omp's own panes keep omp's theme (omp has no theme that follows the terminal's colours in both modes).

## Devices

`ultron apply` (and `ultron install jocasta`) also writes Jocasta's device file, `~/.jocasta/agent/platform.json`, when `~/.jocasta/agent` exists ([adr/0007](adr/0007-ultron-writes-jocastas-device-file.md)). It tells Jocasta what this machine offers, as commands Jocasta may run; Jocasta names no platform in its code and treats a device that is missing as "not possible here". Format version 1:

| Device | Written when | What Jocasta gets |
|---|---|---|
| `presence` | always | `ultron info --json`, field `presence`: `here`, `focus` (focus mode) or `away` (idle or locked) |
| `attention` | always | `ultron attention --raise`, followed by a title and `--class approve\|question\|done\|info` and `--thread T` |
| `bench` | always | `ultron bench`, followed by a worktree and `--brief thread-<id>`: the editor on the worktree (5), a shell in it (4) and the thread's page (2), when you take the wheel of a thread |
| `cell` | `bwrap` is installed | the tool for its fence |
| `scope` | `systemd-run` exists | the tool for per-thread memory limits |
| `secrets` | `secret-tool` is installed | `ultron secret get NAME` (exit 1: none) and `ultron secret set NAME` (the secret on stdin), in the login keyring |
| `swap` | a swap device exists | `compressed: true` for zram |
| `localModel` | the local model runs (`LOCAL_AI`) | its endpoint |
| `phone` | phone alerts are set up | `ultron notify --phone-only`, followed by a title and a body |

Jocasta hashes the file: when it changes (after an `ultron update`, for one), Jocasta holds new launches until you allow the new file once. An unchanged file is never rewritten.

## Questions, notifications and the bar

- Jocasta writes one JSON line per notification to `~/.local/share/jocasta/data/notifications.jsonl`, questions and Allow requests included. `ultron-attentiond` follows that file: `blocked` becomes a request in the attention queue for the boss window (you are taken there once you stop typing, it gets the urgent mark in focus mode, or it goes to your phone when you are away), with Jocasta's class (`approve` for an Allow or a plan approval, else `question`; from Jocasta 0.3) and the thread's pane; `done` and `failed` go to your phone only when you are away; `phase` (Jocasta 0.2 on: a thread changed phase, one line like `acme-api/refunds: review · $1.84`) goes to your phone whenever phone alerts are set up (`ultron install ntfy`), so the phone keeps a running summary of your threads.
- The bar's `J` block reads `jocasta status --json` every third tick (about every 6 s): grey `J` when running (`J 2 running` while threads work), red `J ✗` when Jocasta doesn't answer, red `J ● 2 approve · 1 question` while requests wait (by class), or `J ● 3 need you` when more threads wait than the queue holds. From Jocasta 0.4 it ends with today's spend, the day's budget and the 5-hour window (`J 2 running · $12/$40 · 5h 42%`; `· $12` without a budget, nothing before a spend), red once the window reaches 85% or the spend reaches the budget.
- ultron reads Jocasta 0.3's formats only. `ultron doctor` fails when a running Jocasta's `status --json` has no `"schema": 1` (a Jocasta older than 0.3): run `ultron update`.
- mako styles Jocasta's notifications (`app-name=Jocasta`, blue border).

## Pages

Jocasta's pages are its own windows (`jocasta view <id>`, from Jocasta 0.2): sway puts review, `show` and morning-brief windows (app ids `jocasta-review`, `jocasta-show`, `jocasta-brief`) on workspace 2 and the board (`jocasta-board`) on 4, without taking focus; the bar marks the workspace and Super+A reaches them like any shown window. Links in them go to your browser on 9.

## Keys

Super+B (boss), Super+N (Jocasta's New thread: Ctrl+B then Alt+N), Super+A (attention queue), Super+Shift+S (screenshot path for the boss), Super+Shift+J (friction note), Super+V (dictation in the boss: it goes to the boss row and presses omp's dictation key, `app.stt.toggle` in `~/.omp/agent/keybindings.yml`, F9 in Jocasta's setup).

## Switching the boss

- Away from Jocasta: `ultron agent boss omp` (or any agent, [agents.md](agents.md)), close the boss window (Super+W on workspace 1, confirm) and press Super+B. The bar shows `boss: omp`.
- To Jocasta: `ultron conf set BOSS jocasta && ultron install jocasta` (it runs the first setup when it never ran), then close the boss window and press Super+B.

## Improvement loop

1. **Capture:** press Super+Shift+J whenever Jocasta gets in your way. When Jocasta has a project in front (its `status --json` names `front.project`), the note goes to that project with `jocasta note <project> "<text>"`, once you allow it in Jocasta; otherwise, or when you refuse it, the note (time, focused window, your text) goes to `~/.local/share/ultron/jocasta-notes.md`.
2. **Triage:** ask the boss "triage my Jocasta notes". It groups the notes and the open review items into issue drafts and shows them to you in one form.
3. **File:** the ones you pick become `gh issue create` issues on `zhivko-kocev/jocasta`, each linking its record, as Jocasta's rules require.
4. **Build:** each issue becomes a Jocasta thread in project `jocasta`, following its AGENTS.md: grill, record, build, `mise run check`, review, then Finish as a merge or a PR according to the repo's `push:` setting.
5. **Ship to yourself:** once a fix is released, quit Jocasta (Ctrl+B, Alt+Q), run `ultron update` in a terminal (mise installs the new release), then press Super+B.
