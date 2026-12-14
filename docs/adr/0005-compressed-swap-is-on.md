# 5. Compressed swap is on

Date: 2026-12-01. Status: accepted (ultron 0.4.0).

**Context.** Up to 0.3 ultron had no swap at all, and `zswap.enabled=0` on the kernel line kept the kernel's own compressed cache off. Jocasta 0.3 puts idle agent threads to sleep while they wait for you; with no swap, what their panes still hold has nowhere to go and stays resident. Eight threads of a few hundred MB each are then the difference between a usable desktop and the out-of-memory killer. (Jocasta 0.3.0 could also freeze a thread; 0.3.2 removed that.)

**Decision.** `zram-generator` is in the base packages, and `/etc/systemd/zram-generator.conf` makes one compressed swap device in memory: `zram0`, the size of the RAM up to 8 GB, compressed with zstd. The system step turns it on at once; it comes back at every boot. `zswap.enabled=0` stays, so only one compressed layer exists. `ultron doctor` fails when no zram device is in `/proc/swaps`.

**Rejected: a swap file on the btrfs root.** It needs a no-copy-on-write subvolume excluded from snapshots, writes agents' memory to the disk (encrypted, but kept after a crash), and is slower than compressing in RAM for memory that is mostly text.

**Rejected: zswap in front of a disk swap.** It still needs the disk swap above; zram alone covers the case without touching the disk.
