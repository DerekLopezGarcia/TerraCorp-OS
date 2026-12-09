# Releases and in-OS updates

TerraCorp OS uses semantic versions (`MAJOR.MINOR.PATCH`) in
`src/lib/tc/version.lua`. Published versions use matching Git tags in the form
`vMAJOR.MINOR.PATCH` and GitHub Releases. The updater only considers the latest
published, non-draft, non-prerelease GitHub Release stable.

## Publishing a release

1. Update `version` in `src/lib/tc/version.lua`.
2. Run the local checks, including `npm run manifest` if Lua files were added
   or removed.
3. Commit the release and create a matching annotated tag, for example:

   ```sh
   git tag -a v0.2.1 -m "TerraCorp OS 0.2.1"
   git push origin main --tags
   ```

4. Push the tag. The GitHub Actions workflow validates the tag/version, runs
   release checks, and creates a stable Release with generated notes. If the
   workflow fails, fix the checks before publishing manually. Do not mark stable
   releases as prereleases or drafts.

The tag must match `version` in `version.lua`. The updater checks this before
installing anything. Release source files and `tools/manifest.txt` are fetched
from the release tag, not from the moving `main` branch.

## Cuts and releases

A **cut** is a bump of `version` in `version.lua` plus its entry in
`src/lib/tc/changelog.lua`. A **release** is a tag. They are not one to one:
work done and tested somewhere else, such as against the local bridge on another
machine, can cut several versions before anything is published, and those cuts
then land in one commit under the tag of the build that finally ships. 0.4.2,
0.4.4, 0.4.5 and 0.4.7 were cut that way and went out with v0.4.8.

The notes stay per cut, so a node that updates still reads everything it
skipped: the kernel writes every entry between `/var/version` and the running
build into `/var/whatsnew.md`. Only tagged versions exist in the history and on
the Releases page, and the one thing the updater enforces is that the running
`version.lua` matches the tag its files came from.

## What the updater does

The Update app's **Check for updates** button queries GitHub's latest-release
API. When a newer stable version is found, **Install &lt;version&gt; and restart**
writes `/var/update/pending` and reboots immediately. The install itself happens
in `src/boot/apply.lua`, which the boot entry point runs before the kernel
starts: it draws its own full-screen progress bar, downloads the files listed
under `src/` in that tagged release, rejects unsafe paths, compiles each Lua
file without executing it, verifies the staged bytes, checks the release tag
against `version.lua`, and only then replaces the installed files. Because it
runs before the desktop, a window or UI failure cannot interrupt an update.

Existing files are moved to `/var/update/backup/<version>` before replacement.
Any failure restores them and starts the previous version; a leftover backup
from an interrupted attempt is restored on the next start instead of blocking
updates. The result is written to `/var/update/status` and shown in Update.

The updater changes only OS files on the boot filesystem. It does not modify
`/etc` settings, user data (including `/var/notes.txt` and `/var/nodes.tsv`),
OpenOS, the BIOS, or the EEPROM. An Internet Card and permission for HTTPS
requests are required. If there is no Internet Card, no stable release,
insufficient disk space, or a download/validation error, the current
installation remains in place.

## Tagging 0.4.13

**Decision (2026-11-30): cut and publish `v0.4.13`.** Lantern is the patch for the
first in-game boot of Lumen. The real machine exposed no `computer.realTime`
(`opencomputers.md`), and the kernel's new frame budget subtracted two `nil`
readings, so 0.4.12 died with `boot/kernel.lua:377: attempt to perform arithmetic
on a nil value` before the desktop appeared. The budget now times itself with
`kernel:uptime()` when the wall clock is missing, which advances one server tick
at a time, and widens the slow-frame threshold to two ticks (100 ms); the console
`tps` command answers "no wall clock" instead of sampling forever. `test:faults`
gained `--no-realtime`: `dashboard`, `console` and `settings` must boot and paint
without the wall clock, and the harness reproduces the 0.4.12 error if the guard is
removed. Nothing else changed: same payload files, same gates, `check`, `sim`,
`sim:oc`, `test:docs`, `test:screens` and the fault suite are green at the tag.
The sidecar moved to 0.4.14 and the bus to 0.4.15 (both discarded on 2026-12-09,
decision 31). The in-game font check for
`▛▜▙▟`, the T2 frame time and a second boot of Lantern are still owed.

## Tagging 0.4.12

**Decision (2026-11-30): cut and publish `v0.4.12`.** Lumen is the local
renderer ([`lumen.md`](lumen.md)): the screen asks the card for depth 8 and falls
back to depth 4, the 16 editable palette entries become the theme ramp, the
window chrome gains a shadow and half-cell corners, the notice is an alpha panel,
the top bar is an accent gradient, and motion (title fade, notice slide, adaptive
frame budget, `frameRate` in Settings) runs on `computer.uptime`. Two deviations
from the plan are deliberate and recorded in `lumen.md` and `tests.md`: windows
open at their final size and focus snaps, because both effects hide content or
repaint an already drawn window and pushed `gpu.set` calls past the 1.3x budget.
`check`, `sim`, `sim:oc`, `size`, `test:docs`, `test:depth` (92 checks),
`test:compose` (153), `test:anim` (119), `test:screens` (110 runs at depths 8 and
4) and `measure` are green at the tag. The in-game font check for `▛▜▙▟` and the
T2 frame-time measurement are still owed and recorded as caveats.

## Previous release: 0.4.11

**Decision (2026-11-30): cut and publish `v0.4.11`.** Mason ships the installer
target menu: every writable filesystem is listed with its label, address, free
space and state, the operator chooses with the arrow keys and Enter, a headless
computer takes the empty disk with the most free space, and the medium carries
`tc.payload` (a 244.0 KB image of the 512 KB floppy). `tc.installer` accepts a
prepared entry list, so the image is copied once and the floppy is only read.

The release takes the slot the sidecar plan had reserved. 0.4.12 was reserved
for Lumen, the local renderer ([`lumen.md`](lumen.md)); the sidecar moved to
0.4.13 at that time and to 0.4.14 when Lantern took 0.4.13, and the bus moved to
0.4.15; `canonical.md`, `status.md`, `roadmap.md`, `sidecar.md`, `bus.md`,
`names.md` and `external-link.md` carry the current numbers.
`check`, `sim`, `sim:oc`, `size`, `test:docs`, `test:install`, `test:installer`,
`test:flash`, `test:naming` and the screen matrix are green at the tag. The
in-game walk-through (a never-booted computer, the disk menu, one node install)
is still owed and is recorded as a caveat.

## Previous release: 0.4.10

**Decision (2026-11-27): cut and publish `v0.4.10`.** Compass adds the
Settings → DNS page and the `slave` role name while keeping `line` as a
compatibility alias. The annotated tag points at the release commit; the branch,
tag and GitHub Release were published on 2026-11-27.

The release tree has `src/lib/tc/version.lua`, `package.json` and
`package-lock.json` on 0.4.10, a changelog entry, and green `check`, `sim`,
`sim:oc`, `test:dns`, `test:apps`, `test:installer`, `test:docs` and screen
matrix runs. `v0.4.10` is the newest published release and the updater offers it
now. The in-game Settings walk-through and the
DNS1 M0 S9 probe remain outstanding, and are recorded as caveats.

## Previous release: 0.4.9

**Decision (2026-11-27): cut and publish `v0.4.9`.** The annotated tag
points at the release commit; the branch, tag and GitHub Release were published
on 2026-11-27. Before that, `v0.4.8` was the newest *published* release and the
updater offered 0.4.8.

The version was held untagged from 2026-11-23 to 2026-11-27. The reason was
`updater.check`: it offers an update only when the installed version is *lower*
than the latest release (`available = compareVersions(current, latest) < 0`,
`src/lib/tc/updater.lua:375`). Tagging `v0.4.9` makes every machine stamped below
it offer the update on its next check, all at once. The hold bought time for the
in-game half of the 0.4.9 slices; the tag was cut when the owner asked for it.

What the tag means:

- `v0.4.9` now exists and is published. A machine that self-updates moves from
  0.4.8 to 0.4.9 on its next check.
- A machine may still **run 0.4.9 code and report `0.4.8`** if it was stamped
  during the hold. The stamp is not evidence of what is installed; a behaviour
  the old build cannot produce is. See [`canonical.md`](canonical.md) §1.
- Do not "correct" an old rig's `version.lua` or `/var/version` by hand. The
  normal updater path is the supported one.

Before the tag was created, these held: `src/lib/tc/version.lua`,
`package.json` and `package-lock.json` agree on 0.4.9; the changelog has a 0.4.9
entry; `npm run check`, `npm run sim`, `npm run sim:oc`, `test:dns`, `test:apps`,
`test:docs` and the screen matrix pass on the release tree. The 0.4.9 in-game
checks in [`tests.md`](tests.md) — a bare-computer floppy boot and
`setBootAddress` on a plain computer — remain outstanding; they are recorded as
a caveat, not claimed as done. The DNS1 M0 in-game S9 probe is likewise still
pending.

## Initial stable release

The current build is 0.4.10 Compass, built on 2026-11-27 and tagged `v0.4.10` on
the same day. 0.4.9 removed the cluster and the Vault app, so the manifest shrank
from 62 entries to 55 at that point; the DNS1 slices add six modules and the
DNS app, and `npm run check` now prints `manifest: 65 files`. The
updater only adds and
replaces files, so a module left behind on an updated machine is inert: the
kernel no longer loads it. A line node is installed from its floppy, not through
this path ([`line-node.md`](line-node.md)). Earlier versions: 0.4.8 added six
files (`tc.history`, `tc.book`, `tc.plan`, `tc.halls`, `tc.gate`, `tc.move`) and
a manifest of 56. 0.4.1 introduced the
Plant app and the local line-boundary readout: items and fluids, exact or coarse
states, level alarms, and one component call per second. 0.4.2 exposes that
readout over the External Link with `plant.status`, `plant.snapshot`,
`plant.delta` and `plant.alarms`, paged with the existing `LREP`/`LDATA`/`LEND`
slicing. 0.4.4 adds a bounded sample ring per stock
(`/var/plant/history.tsv`), items/min and mB/min, and the `STALLED`/`TREND`
alarms. 0.4.5 adds the operated book (`/etc/recipes.tsv`, `/etc/recipe-io.tsv`,
line rules), `plan()` with bottleneck and shortfall, and calibration exposed as
`plant.book` and `plant.plan`. 0.4.7 adds `plant.history` and `plant.paths` and
the read-only MCP server at `tools/bridge/mcp.js`; the MCP tool files live on
the host, not on the computer, so they are not in the computer's manifest (55
entries then; 62 today). 0.4.8
adds the hall registry, gate setpoints/interlocks and move-by-name modules;
their in-game halves need hardware the rig does not have.
Versions through 0.1.6 had Internet Card compatibility issues and rejected
non-`src/` entries in the repository manifest; install 0.1.9 manually from OpenOS
on those. Versions 0.1.7 and 0.1.8 can update to the latest release in-game, but
cannot retry a release that left a backup behind after an interrupted install;
from 0.1.9 the boot-time applier restores such leftovers. Versions 0.1.9 and
0.1.10 treat the filesystem `close` callback's Unit return as a failure, so they
cannot stage any update; replace `/boot/apply.lua` with the 0.1.11 file from
OpenOS (or reinstall) before retrying. 0.1.11 fixes the applier.
The automated tests cover modern and legacy handles, a full repository manifest,
backup recovery, rollback, the boot-time install, and a successful close that
returns no value.
