# 6. omp waits 7 days

Date: 2026-12-01. Status: accepted (ultron 0.4.0).

**Context.** From 0.3 omp follows its latest release through mise (`oh-my-pi = "latest"`). omp ships often; a release that breaks a key binding, the session format or Jocasta's seams reaches every ultron machine on its first `ultron update`, and a hijacked release would too. Jocasta itself measures and ships against omp releases that are at least 7 days old.

**Decision.** `/etc/mise/conf.d/ultron-tools.toml` sets `minimum_release_age = "7d"`: mise installs and upgrades every tool (omp, hunk, node) only to releases at least 7 days old. Jocasta stays excluded (`minimum_release_age_excludes`): it is ultron's own boss, built with attestations, and arrives on release day.

**Rejected: pin omp to one version in ultron.** Every omp release would need an ultron commit, and a pin falls behind security fixes as soon as nobody updates it.

**Rejected: the delay for omp only.** The same reasoning holds for every tool mise pulls from the internet; one rule is easier to explain.
