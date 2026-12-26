<p align="center"><img src="art/owlcs-banner.svg" alt="OWLCS" width="920"></p>

# OWLCS

**PC Card Services + Socket Services for OS/2**, in one driver, for machines with an Intel
**82365SL**-compatible PC Card controller (the ThinkPad 7xx and its contemporaries). `OWLCS.SYS`
takes the place of IBM's `PCMCIA.SYS` (Card Services) and `IBM2SS01.SYS` (Socket Services): it
keeps the same device name (`PCMCIA$`) and the same IDC calling convention, so existing client
drivers — AIROWL, 3Com's ELPC3, IBM's own `PCM2ATA` and `AUTODRV2`, and IBM's PC Card Director —
work against it unchanged.

It's a single file. No installer: copy it in and change two lines in `CONFIG.SYS`.

## How it differs from IBM's

- **Cards stay powered.** A card is powered and reset as soon as it's inserted and stays powered
  while it's in the socket. (IBM's powers a card only when a driver configures it, and re-powers
  it on every configure and release — the source of a lot of 7xx PC Card flakiness.)
- **No status-change IRQ needed.** Insertions and removals are seen by polling 32×/second, so a
  card works even when no interrupt is free for socket status.
- **Suspend/resume aware.** After a suspend, a card that lost power is powered back up, its
  configuration and memory/I-O windows are restored, and drivers get a resume event.
- **Careful resource arbitration.** It hands out an I/O range only if nothing already answers
  there, never one overlapping the IDE, serial, parallel, game or video ports, and never an IRQ
  another driver has unmasked.

## Why it beats IBM's stack

IBM's `PCMCIA.SYS` + `IBM2SS01.SYS` are the reason PC Cards on a 7xx are a coin-flip. The
problems are structural, not tuning:

- **Power cycling.** IBM powers a card only when a driver *configures* it, and cuts/re-applies
  power on every configure and release. Cards that want a stable rail glitch; some enumerate once,
  then drop on the next cycle. OWLCS powers a card on insertion and leaves it powered until it
  leaves the socket — one clean power-up, no churn.
- **IRQ-dependent detection.** IBM wants a status-change interrupt to notice insert/remove. On a
  loaded 7xx there often isn't a free one, so events get missed. OWLCS polls the socket 32×/second,
  so detection works with zero interrupts to spare.
- **Bolted-on power management.** Suspend/resume is a separate add-on (`$ICPMOS2.SYS`), and it
  shows. OWLCS handles resume itself: re-powers a card that lost its rail, restores its
  configuration and its I/O and memory windows, and hands drivers a resume event.
- **Careless resource handouts.** IBM will assign an I/O range or IRQ that collides with the IDE,
  serial, parallel, game or video hardware on the planar — the source of the random hangs. OWLCS
  probes an I/O range before handing it out and refuses any that overlaps a live port, or an IRQ
  another driver has already unmasked.
- **Four moving parts vs one.** Card Services + Socket Services + the PM add-on + DOS support,
  against a single `BASEDEV=OWLCS.SYS`. Same `PCMCIA$` device and IDC calls, so every existing
  client keeps working — drop two lines, add one.
- **It's ours.** Open, debuggable, fixable, and not frozen on top of IBM binaries nobody maintains.

Net: a card that "sometimes works" under IBM's stack tends to just work, every boot, under OWLCS —
which is what the 755C/755CX testing showed.

## Install

Replace IBM's two lines in `CONFIG.SYS`:

```
BASEDEV=PCMCIA.SYS /P
BASEDEV=IBM2SS01.SYS /s0=2
```

with one:

```
BASEDEV=OWLCS.SYS
```

and copy `OWLCS.SYS` to `C:\OS2\BOOT`. Also REM out `$ICPMOS2.SYS` (IBM's PCMCIA power-management
add-on) and `VPCMCIA.SYS` (DOS-session support). `PCM2ATA.ADD` and `AUTODRV2.SYS` can stay.
`BASEDEV=` (not `DEVICE=`) is required so `PCM2ATA.ADD`, itself a BASEDEV, can find Card Services.

### Options (all optional)

| Option | Meaning |
|---|---|
| `/V` | more detail on the boot screen |
| `/IO:100-3FF` | I/O range(s) to hand out, up to 4: `/IO:100-1FF,300-3FF` |
| `/IRQ:15,10,11,9,5,3` | IRQs to hand out, in order of preference |
| `/MEM:D000-DFFF` | upper memory (as segments) for the memory windows |

`CSSTAT.EXE` shows the sockets, the cards, which driver holds which I/O range, IRQ and window, and
OWLCS's log (`CSSTAT /LOG`).

## Status / tested hardware

**Works on real hardware**, tested so far on:

| Machine | OS |
|---|---|
| ThinkPad **755C** | OS/2 Warp 3 |
| ThinkPad **755CX** | OS/2 Warp 4.52 |

These two 755s are the hardware-verified machines. OWLCS implements the 82365SL socket services
that IBM's own PC Card stack provided across that whole generation, so it **should** work on the
other ThinkPads IBM supported with the same Card/Socket Services — IBM's "PCMCIA Disk v1.3" list:

> 340/CSE, 350/C/CS, 360/C/CS/P/CSE/CE/PE, 370C, 500, 510CS, 701C, 720/C,
> 750/C/P/CS/CE, 755C/CS/CE/CD/CSE/CX/CV/CDV

Only the 755C and 755CX above are confirmed; the rest are expected-good but untested. A model
whose socket controller isn't 82365SL-compatible, or isn't at the usual index/data port, would
need a look first.

### Not done yet

- Memory-card functions (`OpenMemory`/`ReadMemory` and the other MTD calls), so SRAM and flash
  memory cards don't work yet.
- 3.3 V cards — these sockets are 5 V only.
- PC Card Director's "slot close" (power a socket off behind a password). Director's beeps and
  its card-in/card-out sounds do work.

## Build

Cross-built from Linux with [Open Watcom](http://openwatcom.org/) (16-bit, OS/2 target):

```sh
./build.sh      # -> out/OWLCS.SYS and out/CSSTAT.EXE
```

The driver is 286 code, compact memory model, DS pinned to DGROUP, no C runtime startup — the
constraints a 16-bit OS/2 physical device driver runs under. `emu/` has a Unicorn-based emulator
(`csemu.py`) that exercises the Card Services IDC path off-hardware.

## License

BSD-3-Clause. Copyright © 2026 Paul Khoury. See [`LICENSE`](LICENSE). This is entirely original
code — it carries no IBM (or other third-party) material.
