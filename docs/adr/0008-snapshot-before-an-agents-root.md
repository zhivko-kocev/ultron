# 8. A snapshot before an agent's root command

Date: 2026-12-01. Status: accepted (ultron 0.4.0).

**Context.** Agents get root only through their `sudo` popup, one password per command. Package changes already take snapshots (snap-pac), but an agent's `sudo rm`, `sudo systemctl …` or `sudo cp` into `/etc` takes none, and undoing it means knowing what it touched. Snapshots of `/` on btrfs take well under a second and are bootable from the Limine menu.

**Decision.** The agents' `sudo` (`agent-bin/sudo`) runs a command as root through a tracked root helper, `/usr/lib/ultron/with-snapshot`: it runs `snapper -c root create -c number -d "agent: <first 60 characters of the command>"`, then execs the command. One password covers both, since sudo runs the helper; the popup still shows the agent's own command and folder and adds "(a snapshot of / is taken first)". Root shells, file edits, commands as another user and sudo's own requests (`-v`, `-l`, `-K`) go to sudo unchanged. A failed snapshot is said on stderr and the command still runs: the user allowed the command. The setting `SNAPSHOT_AGENT_ROOT` (default `1`) turns it off. The snapshots are numbered like a package change's, so snapper's cleanup (`NUMBER_LIMIT=5`) keeps the newest five of both kinds together: a run of agent root commands can push an older update's snapshots out.

**Kept if** a snapshot takes under a second in the test VM; otherwise the default becomes `0`. **Measured** 2026-12-01 in a fresh test VM (4 CPUs, 4 GB, btrfs on LUKS): `sudo /usr/lib/ultron/with-snapshot true` took 65, 71 and 84 ms against 11 ms for `sudo true`, so the snapshot costs about 60 ms: kept, default `1`.

**Rejected: a snapshot from the popup (askpass) before it returns the password.** askpass runs as the user and would need its own root, a second password or a sudoers rule that lets any program of the user's take snapshots.

**Rejected: a pre/post pair per command, like snap-pac.** It needs the command's end, which `exec` gives away; and the "before" state is the one worth booting.
