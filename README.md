# speedbond

**Use two internet connections at the same time, so downloads get faster.**

---

## The situation

You have two internet connections at home:

- **Wired** — the cable plugged into the computer (about **12 MB/s**)
- **Wi‑Fi** — the wireless connection (about **10 MB/s**)

On their own, a download can only ride **one** of them. So even though you're paying for both, a single download never goes faster than your faster connection.

`speedbond` teaches the computer to use **both connections at the same time**, so the *combined* speed can climb toward the sum of the two (about **~22 MB/s** in the example above).

---

## The idea, in plain words

Think of internet speed like **water flowing through a pipe into a bucket**:

- **One pipe** = one connection. The bucket fills only as fast as that one pipe.
- **speedbond** = running **two pipes into the same bucket at once**. More water arrives, the bucket fills faster.

Or think of a **shop with two billing counters**. If every customer is forced to use only one counter, there's a queue and it's slow. If customers are *split between both counters*, everyone is served faster. `speedbond` is simply the rule that says: *"send half the customers to each counter."*

---

## What you actually get

| Situation | What happens |
|---|---|
| A **big download** done by a download manager, or a **torrent** | These already chop files into many small pieces. speedbond spreads the pieces across both connections → total speed climbs toward ~22 MB/s. ✅ |
| **Several files** downloaded at the same time | Some go via the wired link, the rest via Wi‑Fi. Both lines work together. ✅ |
| **One single file** downloaded straight from the browser as one piece | It still rides one connection (capped at that line's speed), *unless* the bonus "MPTCP" mode below happens to help. ⚠️ |

---

## The honest part (what it can't do)

Two *different* internet lines **cannot** be fused into one single super‑pipe for one indivisible stream. A download that arrives as one solid piece still travels over one connection at a time.

What speedbond really does is **split the work across both connections** so the *combined* output goes up. That's why **download managers and torrents benefit the most** — they already break files into pieces that can be sent down both lines.

---

## Bonus: the Wi‑Fi side can be a phone hotspot too

speedbond doesn't care *what* is behind the Wi‑Fi. It simply looks for "a wireless
connection that's up and has internet." So the second link can be:

- a broadband Wi‑Fi router, **or**
- your phone's **mobile hotspot** (mobile data shared over Wi‑Fi), **or**
- any other Wi‑Fi source.

It finds the link automatically and reads its address on the fly, so even if the
hotspot uses a different address range than your wired router, it just works.

Two things to keep in mind with a phone hotspot:

- **It uses your mobile data.** Combined‑speed downloads burn data quickly — keep an
  eye on your cap.
- **The hotspot must stay on.** If your phone switches it off (sleep or battery
  saver), the watchman notices and falls back to the wired link; it switches back on its own
  when the hotspot returns.

---

## The three parts, in plain words

1. **Teach the computer the two doors** *(policy routing)*
   Your computer now has two ways out to the internet. This part just makes sure that traffic leaving through one "door" comes back the same way — otherwise things get confused and slow.

2. **Split the traffic** *(load balancing)*
   A small rule watches new downloads and sends them out **alternately** — one via the wired link, the next via Wi‑Fi, and so on. This is what makes both lines work together.

3. **The bonus mode** *(MPTCP)*
   Linux has a feature called MPTCP that *can* let even a single download use both connections — but **only if the website you're downloading from also supports it**. It's a nice extra, not the main engine.

---

## How to use it

Open a terminal in this folder and run:

```bash
sudo bash setup.sh        # turn it ON
bash status.sh            # see what is active
bash bench.sh             # measure your speed
sudo bash teardown.sh     # turn it OFF / undo everything
```

That's it.

---

## Automatic + "only when both links are on" (recommended)

Two little helpers turn speedbond into a "set it and forget it" tool.

**⏰ The alarm clock — switches itself on at every boot.**
By default speedbond only stays on until you restart the computer. Installing
auto-start is like **setting an alarm**: every time the computer boots, speedbond
switches itself on. You never have to remember to run it.

**👮 The watchman — only runs while BOTH links are up.**
This is the safety net you asked for. A small background "watchman" keeps checking
both connections for you:

- Both the wired **and** Wi‑Fi links working → it keeps the combined speed running.
- Either one drops → it **instantly steps aside** and lets the computer use the
  single working link, so your internet never breaks.
- Both come back → it switches the combined speed back on.

So speedbond is only ever active when **both connections are together** — and the
moment one drops, it quietly falls back to the one that's still working.

**To install both helpers (run once):**

```bash
sudo bash install-monitor.sh
```

That sets up the alarm + watchman together. You can check on it anytime:

- Is it running? → `systemctl status speedbond-monitor.service`
- See its live log → `journalctl -u speedbond-monitor.service -f`
- Turn it all off → `sudo bash install-monitor.sh --remove`

> This **replaces** the earlier simple `install-autostart.sh` (which only switched
> speedbond on at boot and didn't watch for link drops). If you had that installed,
> `install-monitor.sh` disables it automatically so the two never conflict.

---

## The menu icon

A **speedbond** entry has been added to your Ubuntu app menu. Press the **Super/Windows
key**, type `speedbond`, and click it — it opens a simple control panel where you can
show status, enable, disable, or benchmark with one keystroke.

- Remove the menu icon later: `bash install-menu.sh --remove`

---

## The files

| File | What it does |
|---|---|
| `setup.sh` | Turns the whole thing on (needs `sudo`) |
| `teardown.sh` | Turns it off and undoes everything (needs `sudo`) |
| `status.sh` | Shows what's currently active |
| `bench.sh` | Measures single‑line and combined speed |
| `mptcp-test.sh` | Checks the bonus MPTCP mode |
| `menu.sh` | The control panel opened by the menu icon |
| `install-monitor.sh` | **Recommended:** auto‑start + stays on only while both links are up (needs `sudo`) |
| `monitor.sh` | The link‑watchdog the monitor service runs |
| `install-autostart.sh` | Older simple auto‑start (superseded by the monitor) |
| `autostart.sh` | Boot helper used by the older autostart |
| `install-menu.sh` | Adds / removes the menu icon (no `sudo`) |
| `common.sh` | Behind‑the‑scenes settings (you rarely touch this) |

Project docs: `CHANGELOG.md` (version history) · `PROOF.md` (test results) · `LICENSE` (MIT).

---

## Is it safe?

Yes.

- Everything `setup.sh` does can be **completely undone** with `teardown.sh`.
- It does **not** change your passwords, your files, or your bill.
- If anything ever feels odd, run `sudo bash teardown.sh` and you're back to exactly how things were.

---

## Small FAQ

**Q: Will this slow my internet or cause problems?**
A: No. It only changes *how your computer chooses between the two connections you already have*. It doesn't touch your plan or bills, and it's reversible anytime.

**Q: Why isn't my speed always exactly 22?**
A: Real speed depends on the website/server you download from, how many pieces the download is split into, and the quality of your Wi‑Fi and cable. ~22 is the *best case* when everything lines up.

**Q: Do I need to run setup again after restarting the computer?**
A: No — once you run `sudo bash install-monitor.sh`, speedbond switches itself on at
every boot (the "alarm clock" above), and the watchman keeps it sensible if a link
drops. You never need to run setup by hand again.

**Q: MB/s or Mbps?**
A: The numbers here are **MB/s (megabytes per second)** — the speed your downloads usually show. (12 MB/s ≈ 96 Mbps.)