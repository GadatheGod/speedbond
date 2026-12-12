# Proof of Concept — Test Results

This file documents the verification of **speedbond** (dual‑ISP load balancing for
Ubuntu). It is the evidence that the project works as described in the README.

**Tested on:** December 12, 2026
**Machine:** Linux with MPTCP enabled

---

## The two links under test

| Link | Interface | Type | Local IP | Gateway |
|---|---|---|---|---|
| Wired link | `<wired-iface>` | wired (Ethernet) | `<wired-ip>` | `<gateway>` |
| Wi-Fi link | `<wifi-iface>` | wireless (Wi‑Fi) | `<wifi-ip>` | `<gateway>` |

---

## What was verified

### 1. Link detection — PASS
The auto‑detection correctly identified both the wired and wireless
interfaces, their IP addresses, and their gateways — with nothing hardcoded.

### 2. Link health checks — PASS
Each link passed all three health checks used by the watchman:
- interface has an IPv4 address,
- its gateway answers a ping,
- internet is reachable through that interface.

```
Wired   (wired-iface):          ip=1  gateway=1  internet=1  => HEALTHY
Wi-Fi   (wifi-iface): ip=1  gateway=1  internet=1  => HEALTHY
```

### 3. Combined throughput — PASS
Both links were measured downloading **in parallel** (20 MB per stream, from
Cloudflare's speed endpoint). The combined result is the sum of the two links,
confirming they work together:

| Link | Speed |
|---|---|
| Wired link | **16.07 MB/s** |
| Wi-Fi link | **3.62 MB/s** |
| **Combined (both in parallel)** | **19.08 MB/s** |

The combined figure (19.08) ≈ wired (15.79) + Wi-Fi (3.29) measured during the
parallel run — i.e. the two connections stack, which is the whole point of the
project.

### 4. Real-world connections — PASS (after a bug fix)
The balancing rules were exercised with live HTTPS traffic (repeated connections
to google.com, github.com and speed.cloudflare.com). This surfaced — and then
fixed — a genuine bug:

- **Symptom:** roughly **half of all new connections failed** with
  `connection reset by peer`, while the other half worked perfectly.
- **Root cause:** the original rules marked only the **first** packet (the SYN)
  of each connection. The later packets (ACK / data) were left unmarked, so they
  could be re-routed out the **other** ISP. The far end then saw one connection
  arriving from two different public IPs and reset it (asymmetric routing).
- **Fix:** stamp the mark onto the **whole connection** with a `CONNMARK` and
  restore it for every subsequent packet, so all packets of a connection stay on
  the same link.
- **Result:** before the fix ≈ **7/12 OK**; after the fix **12/12 OK** — and
  **12/12 OK again after a full teardown/setup cycle**, confirming the fix is
  durable. The 50/50 split across both links is preserved (live counters: 78
  packets on mark `0x1`, 78 on `0x2`).

---

## How to reproduce

```bash
cd speedbond
bash bench.sh --size 20000000     # single-link + combined throughput
bash status.sh                    # show detection, rules, and per-link public IP
bash monitor.sh --once            # run one link-health check cycle (no changes)
```

To apply the actual load balancing (requires sudo):

```bash
sudo bash install-monitor.sh      # installs the alarm + watchman, enables balancing
```

---

## Honest notes

- The **raw parallel throughput** (section 3) and the **active load‑balancing**
  (section 4) are both proven on this machine. A real‑world connection test caught
  and fixed an asymmetric‑routing bug (see section 4), so the balancing now works
  reliably rather than dropping ~half of connections.
- Measured speeds depend on the test server, time of day, and link quality. Here
  the Wi-Fi link measured slower than its nominal rating, so the combined
  ceiling is dominated by the faster (wired) link.
- The Wi‑Fi side can be any wireless connection, including a phone hotspot — the
  detection is generic (see README, "Bonus" section).