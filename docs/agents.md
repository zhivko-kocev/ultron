# Agents on ultron

## What "agent-first" means here

- **The boss window.** Workspace 1 holds one agent you talk to all day: the boss. It starts at login; Super+B takes you there.
- **Three agent workspaces.** Agents open windows only on 2 (review: review pages, diffs, files, test runs), 3 (web: local pages in a separate preview browser, and the visible tabs of browsers agents drive) and 4 (watch: live terminals). Windows there are tabs. Showing never moves you: the bar marks the workspace (`new 2 4`) until you visit it or close the windows shown there, and each press of Super+A takes you to the newest window on a marked workspace. A window an agent opens with a tag (`--tag`, or the thread it runs for) closes by itself once its folder (the thread's worktree) is gone. Logging out clears the marks and the waiting requests.
- **Attention.** Only an agent that needs you moves you: `ultron attention --raise` queues a request for that agent's window (the boss window, or the terminal the agent runs in), shows an "An agent needs you" notification, and once you stop typing for 2 seconds ultron brings you there. A request has a class, what kind of answer it waits for: `approve` (a yes or no), `question` (the default), `done` or `info` (`--class`), and may name its thread (`--thread`). Several requests wait in line, oldest first: the bar counts them by class (`● 2 approve · 1 question`), Super+A walks them, `ultron attention --list` prints them. A request's notification goes away when you reach its window, and each reach is logged with how long it waited (`~/.local/share/ultron/attention.jsonl`: `raised`, `reached`, `class`, `thread`). In focus mode (Super+M) nothing moves you, notifications are held, and the waiting window is marked urgent instead. Super+Backspace takes you back to your last workspace.
- **Agents' browsers.** An agent browses headless unless you need to see or act; then it shows the tab, which goes to workspace 3. ultron recognises such a window by its browser running with remote debugging (`--remote-debugging…` on its command line) outside the preview profile.
- **Phone alerts.** When you are away (screen locked, or no input for a while), questions and finished work go to your phone instead (after `ultron install net ntfy`).
- **sudo popup.** An agent's `sudo` shows a password popup with the exact command and folder, and a bootable snapshot of `/` is taken before the command runs (`agent: <the command>`; `SNAPSHOT_AGENT_ROOT=0` turns it off). Your own terminals keep the normal prompt. What this does and doesn't protect you from: [security.md](security.md).
- **Secrets in the keyring.** Tokens agents' tools need live in your login keyring: you store one with `ultron secret set NAME`, a tool reads it with `ultron secret get NAME`. Nothing sits in a file or an environment variable.
- **Rootless Docker.** Agents can build and run containers without root access to the PC.
- **Local model.** `ask "…"` and `http://127.0.0.1:11434` run a small model on your GPU for cheap, private chores. It is on when the PC has a graphics card with about 4 GB of memory or more (`LOCAL_AI`, see `docs/customize.md`).
- **Jocasta's devices.** `ultron apply` writes `~/.jocasta/agent/platform.json`, which tells Jocasta what this PC offers: where you are (`here`, `focus`, `away`), the fence around its threads (bubblewrap), compressed swap for sleeping threads, the keyring, the local model, the phone and the bench (`ultron bench DIR`: editor, shell and the thread's page, when you take the wheel). Details: [jocasta.md](jocasta.md).
- **Dictation.** Super+V starts or stops dictation in the boss.

Agents learn all of this from one guide: `ultron guide` prints it, and `ultron info --json` tells them about this machine.

## Choosing the boss

```
ultron agent boss claude
```

Then close the boss window (Super+W on workspace 1) and press Super+B. Any command works as the boss (`ultron conf set BOSS "<command>"`); `jocasta` is the default ([jocasta.md](jocasta.md)), and `omp` ships with ultron too.

## Adding agents

```
ultron agent list          # what's known, installed, and the boss
ultron agent add codex
ultron agent remove codex
```

`add` installs the agent with mise (`mise use -g <tool>@latest`), checks it runs, and puts the ultron guide where that agent reads its global instructions:

| Agent | mise tool | Guide written to |
|---|---|---|
| omp | ships with ultron | `~/.agents/skills/ultron` (already there) |
| claude | `claude` | `~/.claude/skills/ultron`, a link to `~/.agents/skills/ultron` |
| codex | `codex` | a block in `~/.codex/AGENTS.md` |
| gemini | `gemini` | a block in `~/.gemini/GEMINI.md` |
| opencode | `opencode` | a block in `~/.config/opencode/AGENTS.md` |

Installing all four and running `--version` was tested. The guide locations follow each agent's documentation at the time of writing and were not tested with a signed-in agent: if yours doesn't seem to know about ultron, tell it to run `ultron guide`, and fix the location in `~/.config/ultron/agents.tsv` (below).

A block is two lines between `<!-- ultron:begin -->` and `<!-- ultron:end -->`; the rest of the file is never touched, and `remove` takes only the block out. A real folder where a link would go is left alone. `remove` also uninstalls the tool, and if the agent was the boss, sets the boss back to the default (`BOSS`, Jocasta unless your settings say otherwise).

Tools installed this way are listed in your mise config (`~/.config/mise/config.toml`). If your dotfiles track that file, `add` and `remove` change it there.

## Running an agent with the safe sudo

```
ultron agent run claude [ARGS…]
```

This starts the agent in your terminal with ultron's sudo first on its PATH, so its `sudo` goes through the popup. It works for any command, not only the registry's. The boss window always runs this way.

## Letting an agent call you

Point the agent's own notifications at ultron:

- `ultron attention --raise "<what it needs>"`: the agent is blocked on you.
- `ultron attention --done "<what finished>"`: a turn or task finished.

The examples below are **examples**: hook formats change, so check them against the agent's current documentation.

**Claude Code**, in `~/.claude/settings.json`:

```json
{
  "hooks": {
    "Notification": [
      { "hooks": [{ "type": "command", "command": "ultron attention --raise 'Claude Code needs you'" }] }
    ],
    "Stop": [
      { "hooks": [{ "type": "command", "command": "ultron attention --done 'Claude Code finished'" }] }
    ]
  }
}
```

**Codex**, in `~/.codex/config.toml` (Codex adds a JSON argument at the end, which ultron ignores):

```toml
notify = ["ultron", "attention", "--done", "Codex finished"]
```

`--raise` brings you to the window the agent runs in: ultron finds it from the process that called the hook, so the same hook works for the boss and for an agent in any other terminal.

## Agents that aren't in the registry

Add a line to `~/.config/ultron/agents.tsv` (tab-separated, same columns as `agents/registry.tsv`; a line there wins over the registry by name):

```
# name	mise-tool	binary	guide
myagent	-	myagent	block:~/.config/myagent/AGENTS.md
```

- `mise-tool`: anything `mise use -g` accepts, or `-` when you install it yourself.
- `guide`: `link:DIR` (DIR becomes a link to the ultron skill), `skills:DIR` (the skill is linked as `DIR/ultron`), `block:FILE` (the ultron block goes into FILE), or `-` (nothing).

Use the file the agent really reads its global instructions from (its docs say which). Then `ultron agent add myagent`, `run` and `boss` work like the built-in ones.
