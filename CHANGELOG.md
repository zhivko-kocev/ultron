# Changelog

What changed for people using ultron, newest first. Each version is a `v*` tag; from 0.3.0 on, its release page has the installer ISO.

## 0.4.1

- The bar's Jocasta block shows today's spend, the day's budget and the 5-hour window: `J 2 running · $12/$40 · 5h 42%` (`· $12` without a budget, nothing before a spend), red once the 5-hour window reaches 85% or the spend reaches the budget. It reads them from Jocasta 0.4's `status --json`; with an older Jocasta the block is as before.
- Corrected: Jocasta 0.3.2 no longer freezes threads, so the 0.4.0 note and `docs/adr/0005` speak of sleeping threads only.

## 0.4.0

ultron 0.4 is the machine for Jocasta 0.3: it reads only Jocasta 0.3's formats, and tells Jocasta what this PC offers through the device file.

**What's new**
- Compressed swap in memory (zram, up to 8 GB) is on, so the memory of Jocasta's sleeping threads leaves RAM instead of filling it.
- bubblewrap is installed for Jocasta's fence around agent threads; `ultron doctor` checks that the fence and the compressed swap work.
- Agent tools (omp, hunk, node) update only to releases at least 7 days old; Jocasta still arrives on release day.
- Jocasta's colours pass Jocasta's own readability rule on every theme: text 4.5:1, dim text and comments 3:1 on each background.
- `ultron apply` writes Jocasta's device file (`~/.jocasta/agent/platform.json`): what this machine offers Jocasta, from where you are (`here`, `focus`, `away`, also new in `ultron info --json` as `presence`) to the fence tool, compressed swap, local model and phone.
- Attention requests have a class (`approve`, `question`, `done`, `info`; `ultron attention --raise TITLE --class C --thread T`) and the bar counts them by class (`● 2 approve · 1 question`). Jocasta's questions and Allow requests come with theirs. Each request you reach is logged with how long it waited (`~/.local/share/ultron/attention.jsonl`).
- `ultron secret get|set|rm NAME | list` keeps agents' tool tokens in your login keyring; Jocasta reads its calendar, mail and Jira secrets there.
- A command an agent runs as root takes a bootable snapshot of `/` first (`agent: <the command>`), under the same password; the popup says so. `SNAPSHOT_AGENT_ROOT=0` turns it off.
- `ultron bench DIR [--brief ID]` lays out a folder for work by hand: Zed on it, a shell in it and Jocasta's page; Jocasta opens it when you take the wheel of a thread. `ultron show code` takes a folder too.
- Super+V (`ultron voice`) starts or stops dictation in the boss: it goes there and presses omp's dictation key.
- Super+Shift+J notes go to the project Jocasta has in front (`jocasta note`) when there is one; otherwise to the Jocasta notes file as before.
- ultron reads Jocasta's formats in one place (`lib/jocasta-abi.sh`), tested against Jocasta's own samples (`tests/jocasta-abi.sh`; Jocasta's CI runs it too). `ultron doctor` checks that the device file is version 1, the palette parses and a running Jocasta's `status --json` has schema 1; a Jocasta older than 0.3, which has no schema, is a FAIL: ultron reads only 0.3's formats.

**For contributors**
- `tests/live/jocasta-windows.sh` checks Jocasta's windows in a headless sway inside the VM: the app ids, workspaces 2 and 4, focus kept, with screenshots. It passes on Jocasta 0.3.
- The test VM takes `ULTRON_VM_CPUS` and `ULTRON_VM_MEM`, and `vm/ultron-vm run --headless` (no window; drive it with `type`, `key`, `shot` and `ssh`) or `--headless-3d` (no window, with 3D, which a sway started over ssh needs).
- Records of the new defaults: `docs/adr/0005` (compressed swap is on) to `0008` (a snapshot before an agent's root, measured at about 60 ms and kept).

## 0.3.1

- Jocasta 0.2's pages are its own windows: review, `show` and morning-brief windows land on workspace 2 and the board on 4, without taking focus, marked in the bar like anything an agent shows you. The routing for Jocasta 0.1's web pages is gone.
- With phone alerts set up (`ultron install ntfy`), every phase change of a Jocasta thread reaches your phone as one line (`acme-api/refunds: review · $1.84`).
- Agents can show a plan or a flow as a Jocasta window with `jocasta brief open spec.json` (the ultron skill says how).
- Closing the windows shown on a workspace clears its `new` mark in the bar.
- Dim text in the bar stays readable on themes whose muted colour is too dark (Nord).

## 0.3.0

**Install like a product**
- Each release ships an installer ISO (`ultron-<version>-x86_64.iso` with its `.sha256`): boot it and the installer starts by itself. The `curl` line on a stock Arch ISO still works.
- The installer lists Wi-Fi networks and joins the one you pick; the network is carried into the installed system.
- After the first reboot the install continues by itself (it asks for your password once), runs `ultron doctor`, and reboots into the desktop. A failed step says what to fix and how to retry (`ultron install --first-boot`), and waits for Enter so the desktop doesn't start over the message.

**Agents and attention**
- Jocasta is the default boss. mise installs it from its releases, with checksums and build attestations checked; nothing is built on the PC. omp follows its latest release instead of a pinned version.
- Showing never moves you: `ultron show` places the window as a tab on workspace 2, 3 or 4 and the bar marks the workspace (`new 2`). Preview windows don't take focus.
- Attention requests queue, one per waiting window, oldest first. The bar shows `● N need you`; Super+A walks the requests, then every workspace with unseen windows; `ultron attention --list` prints them. A request's notification goes away when you reach its window.
- Windows an agent shows with a tag (`--tag`, or the Jocasta thread it runs for) close by themselves once the thread's worktree is gone. New: `ultron show code FILE:LINE`, `ultron show list`, `ultron show close --tag`.
- Agents' visible browser tabs land on workspace 3; your own browser moved to workspace 9 (`9:browse`).
- Focus mode (Super+M) also holds notifications.
- Two agents asking for `sudo` at once get two popups, one after the other.
- Jocasta's colours follow the ultron theme (`~/.jocasta/agent/palette.json`; dim text falls back to a brighter colour where the theme's muted one is unreadable), and its questions and Allow requests reach the attention queue and your phone.

**Desktop**
- Effects: SwayFX (rounded corners, shadows, window animations) is on by default (`EFFECTS`), with stock sway as the automatic fallback when an update needs SwayFX rebuilt.
- New settings `FONT` and `BACKGROUND`, with Style → Font and Style → Background in the menu.
- Menu: new Toggle section (focus mode, stay awake, night light) and Capture section (region, full screen, for the boss, screen recording, colour picker, emoji picker). New commands `ultron toggle` and `ultron pick`; `ultron clip` became `ultron pick clip` (Super+Ctrl+V), emoji is Super+Ctrl+E.
- The starter zsh has starship, zoxide, eza, bat, lazygit and lazydocker, `ff` to find a file with a preview, and short git aliases. The font is JetBrains Mono Nerd Font.
- Per-project tools without touching the repo: `ultron dev project` keeps a project's tools, environment and tasks in `~/.config/mise/config.<repo>.toml`, loaded by your shell and by Jocasta's threads in every worktree.
- Local AI is automatic (`LOCAL_AI=auto`): on when a graphics card with about 4 GB of memory or more is found.
- Super+K reads every key from the sway config itself, so it is always current. Super+Backspace is sway's own back-and-forth (the same as Super+Ctrl+Tab).

**Safer, more predictable**
- `ultron update` drops the sudo ticket before building AUR packages.
- An interrupted boot-menu update restores the previous `/boot/limine.conf`.
- Ports and mounts you remove from `FIREWALL_ALLOW` and `MOUNTS` are taken out of the firewall and `/etc/fstab` again; rules you added by hand are left alone.
- `ultron pkg` and `ultron update` wait for each other instead of colliding; settings writes are locked.
- Agents get a clear message when they try to run `ultron install` or `update` (it must run in your own terminal).
- Default apps you chose yourself are no longer overwritten; migration skips rootless Docker's data; `doctor` doesn't wake Docker.
- AUR builds make no debug packages and leave no Gradle daemon running.

**For contributors**
- Self-checks in `tests/` (`bash tests/run`) and a GitHub workflow running them with shellcheck on every push.
- `GLOSSARY.md` and decision records in `docs/adr/`.
- `vm/ultron-vm run --iso` boots an ultron ISO with `ULTRON_VM_ISO`; `vm/ultron-vm serve` is gone.
- Removed: `ultron back`, `ultron clip`, `jump --app-id`, the `pacman` and `verify` install steps (`ultron install` ends with `ultron doctor`).

## 0.2.0

The general install: any user and machine, themes, settings and overrides in `~/.config/ultron/`, an agent-agnostic boss and the menu. See the [v0.2.0 tag](https://github.com/zhivko-kocev/ultron/tree/v0.2.0).

## 0.1.0

The last single-machine version, before ultron became general ([v0.1.0 tag](https://github.com/zhivko-kocev/ultron/tree/v0.1.0)).
