# 7. ultron writes Jocasta's device file

Date: 2026-12-01. Status: accepted (ultron 0.4.0).

**Context.** Jocasta 0.3 can use what a machine offers beyond a terminal: where the user is (to start night work only while they are away), a fence tool, memory scopes, compressed swap, a local model, a phone, a keyring, a bench of windows. Jocasta must not name a platform in its code, and ultron must not reach into Jocasta's settings. Up to 0.3 the only file between them was the palette.

**Decision.** `ultron apply` and `ultron install jocasta` write `~/.jocasta/agent/platform.json` (format version 1, `"platform": "ultron"`, `platformVersion` from `git describe`), atomically, only when `~/.jocasta/agent` exists, and only with the devices this machine has: each device is an argv for Jocasta to run (`presence` runs `ultron info --json` and reads its new `presence` field: `here`, `focus` or `away`) or a tool it may use. A missing device means "not possible here". An unchanged file is not rewritten, so its modification time, which Jocasta watches, moves only on a real change.

**Rejected: Jocasta detects ultron itself.** It would name a platform in Jocasta's code and guess at ultron's internals (its run folder, its settings), breaking whenever they change.

**Rejected: an always-full file with `available: false` entries.** Jocasta already treats an absent device as not possible; writing absent ones twice over adds a second way to say the same thing.
