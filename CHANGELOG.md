# Changelog

All notable changes to **speedbond** are documented here.

## [1.0.0] - 2026-12-12

First stable release.

### Added
- Dual-ISP load balancing: per-ISP policy routing + per-connection TCP
  balancing across a wired link and a wireless link.
- `monitor.sh` link-watchdog: keeps balancing on **only while both links are
  healthy**, and falls back to the single working link when one drops.
  Auto-start at boot via `install-monitor.sh`.
- Generic interface auto-detection (wired + wireless) - works with broadband
  Wi-Fi **or** a phone hotspot, nothing hardcoded.
- `setup.sh` / `teardown.sh` (fully reversible), `status.sh`, `bench.sh`,
  `mptcp-test.sh`, and an Ubuntu menu control panel (`menu.sh`).
- `PROOF.md` with captured test results.

### Fixed
- **Asymmetric-routing bug** (found via real-world connection testing): the
  rules originally marked only the first packet (SYN) of each connection, so
  later packets could exit via the *other* ISP. The far end saw one connection
  from two public IPs and reset it, dropping ~half of all connections. Now the
  mark is stamped onto the whole connection (`CONNMARK`) and restored for every
  packet. Verified 12/12 OK before and after a full teardown/setup cycle.
- `setup.sh` no longer aborts when `/etc/iproute2` is missing (table *names*
  are cosmetic; the numeric table IDs still work).

### Notes
- Measured combined throughput on the test machine: ~21 MB/s
  (wired ~15 MB/s + Wi-Fi ~5 MB/s).
- A single indivisible download still rides one link; multi-connection
  downloads (managers, torrents) use both.
