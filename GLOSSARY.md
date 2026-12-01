# Glossary

The words ultron's docs, messages and code use, with one meaning each.

- **Workspace**: one of sway's ten numbered desktops (`1:boss` … `10:sys`). Jocasta's per-project and per-thread tabs are **Jocasta tabs**, never "workspaces".
- **Boss**: the agent window on workspace 1 (setting `BOSS`). With Jocasta, its boss pane.
- **Thread**: one omp session Jocasta runs on its own branch and worktree.
- **Show**: an agent opening a window for the user on workspace 2, 3 or 4 (`ultron show …`). Showing never moves the user; the bar marks the workspace (`new 2`).
- **Attention request**: an agent blocked on the user (`ultron attention --raise`). Requests queue, oldest first; only they move the user (Super+A walks them). Its **class** is the kind of answer it waits for: `approve`, `question` (the default), `done` or `info`.
- **Review page**: Jocasta's page for a finished thread or a pull request (Jocasta's code calls it a brief). **Task brief**: the text that starts a thread.
- **Works**: the proof that a change builds, passes its checks and was tried, shown before any finding.
- **Finding / question / opinion**: a proven statement about a change / something asked of its author / unproven taste, at most three.
- **Clean-room run**: a check run in a container that sees only the committed tree.
- **Effects**: SwayFX's corners, shadows and window animations (setting `EFFECTS`).
- **Board**: the live page of running threads on workspace 4.
- **Fence**: Jocasta's sandbox around a thread's agent (bubblewrap, a private network, an allowlist of hosts). ultron ships the tool; Jocasta builds the fence.
- **Compressed swap**: swap kept in memory, compressed (zram), where sleeping and frozen threads go.
- **Device file**: `~/.jocasta/agent/platform.json`, what ultron tells Jocasta this machine offers (presence, fence tool, swap, phone…). A **device** is one entry in it.
- **Presence**: where the user is, as Jocasta sees it: `here`, `focus` (focus mode) or `away` (idle or locked).
- **Bench**: the windows for working on a folder by hand: the editor on it, a shell in it and Jocasta's page (`ultron bench`).
