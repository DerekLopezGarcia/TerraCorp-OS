# Status — where the plan stands

Last updated: 2026-12-09. This is the "pick it up cold" page: what we decided,
what exists, what is only on paper, and what blocks what. The authoritative
detail lives in the linked documents; this page is the index and the honest
ledger.

## The pivot, in one paragraph

The OS is a **self-contained plant readout first**: the computer that can see
the **line boundaries** reads them, caches the answers, evaluates its own level
alarms and shows them in the **Plant** app. A line is a black box with an input
stock and an output stock; the machines inside are not read (decision 24). A
**plant service** outside the game is
optional and owns only what the node cannot — long history, the reference
dataset, planning at scale and the MCP agent. With 64 MB in the computer (verified
in-game on 2026-11-15) the operated book and a short history fit; the first
number never waits for the bridge (decision 23, amending 14, 16, 17 and 21).

Since 2026-11-16 the cluster is gone (decision 25). Each line runs a **line
node**: a small OS on a floppy that reads its two boundary stocks, raises its own
level alarms and publishes its status to a master. The master's node registry is
the plant's DNS — names, not addresses, on the outside (decision 26). See
[`line-node.md`](line-node.md).

## The stack

```text
agente local (MCP)   ──  decide objetivos, prioridades, qué encender   [opcional]
plant service        ──  historia larga, dataset, planner, MCP          [opcional]
bridge (HTTP)        ──  un POST por intervalo, verbos en lista cerrada
OS de planta (OC)    ──  lee, cachea, alarma, muestra; gates y setpoints
```

The first three rows are optional. The fourth row is the product: it must show
exact stocks and raise its own alarms with nothing else running.

## Decisions, 1-31

1-7 are the original frame: system model (app server + terminals), no accounts,
native Remote Terminals, data-center autonomy, core apps, 0.3.x split, rack
discovery.

8. Plant readout ships **before** sessions.
9. External link deploys **on one machine** first; WAN is parked.
10. TerraCorp is the **control plane**, not the transport.
11. AE2 is a crafting terminal, **not the store**.
12. Vault holds **files**, not goods. **Moot since 2026-11-16 (25):** the Vault was
    removed with the racks, so the rule survives without its subject — the OS
    never stores goods, the world's containers do.
13. Recipes are **calibrated before trusted**; declared and imported are
    provenances, neither is verified. **Re-pointed 2026-11-16:** the book is local
    to the node that uses it; the reference dataset outside it is optional.
14. The long-lived brain lives **outside** the world; amended: the readout,
    cache, level alarms and app live in the OS (23).
15. The decision-maker is a **local agent on MCP**, with deterministic tools and
    no free execution.
16. The node is a **translator**: no cross-hall recipe, rate, threshold or alarm
    text; amended: local level thresholds against its own cache are allowed.
17. Its first job is a **DNS**: semantic, hierarchical paths; no UUIDs outside;
    amended: paths are local first, merged with the second hall.
18. **Hardware facts live in the world**; intents travel in the command. One
    exception: a gate's desired state persists.
19. Recipes may be **imported**, never redistributed; the SuSy devs' dataset is
    the reference library and their schema is the one to adopt.
20. The plant runs on **plain computers, not rack servers**. **Part-amended
    2026-11-16:** 25 removed the racks, Vault, waves and Relay that this kept
    shipped and off the plant path; the rule itself stands.
21. **Two namespaces**: addresses route, paths search; authority inside, merge
    outward; amended: no gateway — 26 removed the tier.
22. Component kinds are **plugins, and a plugin is data** — declarative
    descriptors over a closed capability vocabulary, never executable config.
23. **Self-contained readout first (2026-11-15).** The OS reads, caches, alarms
    and shows its own hall; the service is optional; the gateway/DNS split went
    with the second hall (25, 26).
24. **Lines are black boxes with an input and an output (2026-11-15).**
    Transposers sit only at the boundary stocks; the machines inside are not
    read; the line's rate comes from the input/output deltas.
25. **Racks dropped, slave nodes instead (2026-11-16).** The cluster layer — rack
    discovery, netboot, Relay, waves, Vault, worker and storage roles — leaves the
    product. One ordinary computer per line, booting from a 512 KB floppy that is
    the whole install, reading, alarming and publishing to a master. Supersedes
    1, 3–7, 14 (service tiers) and phase F2 — not 20, which asked for exactly
    this; 12 goes moot and 13 keeps its rule with the book moved local. Keeps
    `tc.net`, the registry, the Nodes app and gate desired-state. See
    [`line-node.md`](line-node.md).
26. **The node registry is the DNS (2026-11-16).** A node's name is the root of
    its paths (`casing/ingots`); `/var/nodes.tsv` is the table of names feeding
    the master and the Nodes app is its view and editor. The master assigns, the
    node adopts; a node alone keeps its local name; a duplicate is a `conflict`,
    never a silent merge. Amends 17 and 21: no gateway, no `halls.tsv`.
    See [`names.md`](names.md).

    **26-A (2026-11-23) — the hall module is kept, the file is not.** Decision 26
    removed a file and a gateway, not the merge function. A node's hall is its own
    name, merged in memory: `plant.lua:316-321` builds a one-row registry from the
    configured name, `/etc/halls.tsv` is never read, and `halls.load`,
    `halls.save` and `halls.PATH` were deleted in `6236f99`. The payload still
    ships `halls.lua` because the plant requires it (`payload.lua:27`), and
    `plant.halls` stays a read verb (`link.lua:48`). A second hall would be a new
    decision, not a new table format.
27. **The sidecar replaces the card, not the protocol (2026-11-16). Discarded
    2026-12-09 (decision 31); kept as the record.**
    A Forge card moves the same frames off the desktop loop, which the Internet
    Card cannot: it refuses loopback until `settings.conf` is edited and blocks
    while its request handle is read. A scanner block reads a container for items,
    fluids and energy in one call without giving it a Transposer, because 50 ms
    per host call also prices the hardware density of a base-wide readout out.
    `bridge.js`, the command table, the tiers and the desired-state rule are
    untouched, and HTTP stays the stock transport. No setting selects a
    transport yet: the selector arrives with the sidecar, because `config.set`
    rejects a name no default declares.
    See [`sidecar.md`](sidecar.md).
28. **A bus may move stock between named endpoints (2026-11-16). Discarded
    2026-12-09 (decision 31); decision 10 stands unamended.** This
    amends 10: TerraCorp still does not run the plant's logistics, but it may
    execute one metered, reported move between two bindings, which is what a
    decentralised warehouse needs. `move` keeps its contract; only the transport
    behind it changes — a port anywhere on the network instead of an adjacent
    Transposer face, one call per move instead of one per stack, energy and a rate
    cap per core, no force-loading, and no cross-dimension unless a quantum link
    pair is enabled. Where a pipe reaches, the pipe wins.
    See [`bus.md`](bus.md).
29. **DNS1 overlays port 4201 and leaves TC1 intact (2026-11-24), M5 registry.** A
    node opens 4201 on every modem and serves HELLO/DESCRIBE/EXEC/EDIT plus the
    documented `dns.status`, inventory, `plant`, `state` and `inbox` endpoints; a
    desktop with `dnsMaster = "self"` persists the nodes' complete snapshots and
    pages the catalog, and a client falls back to a direct request when the master
    is down or has not seen the node. The first publish is full, later publishes
    are deltas, and a heartbeat keeps a quiet node in the catalog. The DNS app is
    the tablet console. Settings → DNS switches Off/Master/Client, edits the
    address, port and transport, and applies the change by restarting only the
    DNS runtime (0.4.10). TC1's verbs, bytes and port 4200 are unchanged. See
    [`canonical.md`](canonical.md) §7.2 and
    [`dns-settings-ui.md`](dns-settings-ui.md).
30. **The headless role is `slave` (2026-11-27), 0.4.10.** `slave` is the
    product-facing name for a computer that publishes its document to a master,
    whatever it watches. `line` remains accepted as a compatibility alias so a
    0.4.9 volume still boots; the installer, flasher, node tags and status text
    write `slave`. Settings does not switch the OS role.
31. **No Forge mod: the sidecar and the bus are discarded (2026-12-09).** The
    operator decided the mod addon will not be made. Decisions 27 and 28 leave the
    plan with it, together with phase F3.6 and the 0.4.14/0.4.15 slots. The pack
    stays stock: the Internet Card and plain HTTP remain the only link transport
    (with the `settings.conf` loopback exception and the blocking read), a
    container is read through a Transposer at 50 ms per host call, and `move`
    keeps its adjacent-Transposer transport. Decision 10 returns to its original
    wording: TerraCorp is the control plane, never the transport. `tc.move` stays
    as a harness-only module until a separate decision keeps or removes it.
    [`sidecar.md`](sidecar.md) and [`bus.md`](bus.md) are kept as the record.

## What exists today

- **0.4.13 "Lantern" is the current release** (tag `v0.4.13`, 2026-11-30): the
  patch cut after Lumen's first in-game boot. The real machine stopped at
  `boot/kernel.lua:377` because this pack has no `computer.realTime`; the frame
  budget now times itself with `uptime` one server tick at a time and widens the
  slow-frame threshold to two ticks, the console `tps` command says the node has
  no wall clock, and `test:faults` boots `dashboard`, `console` and `settings`
  with `--no-realtime` so the crash cannot come back. Same payload files as 0.4.12.
  **Owed in-game:** a second boot of 0.4.13, the font check for `▛▜▙▟` and the T2
  frame-time measurement ([`lumen.md`](lumen.md) §11).
- **0.4.12 "Lumen"** (2026-11-30), the local renderer: the screen runs at depth 8
  when the card allows it and falls back to depth 4; `tc.palette` makes the 16
  editable entries the theme ramp and mirrors the OpenComputers quantiser;
  `tc.compose` draws a one-cell window shadow, half-cell corners and an alpha
  notice panel; the top bar is an eight-band accent gradient; `tc.anim` drives a
  title fade, a notice slide and an adaptive frame budget on `uptime`, with
  `frameRate` (10/15/20/30 Hz, default 15) in Settings. Windows open at their
  final size on purpose, to stay inside the 1.3x paint budget (`measure`: 542
  calls for the dashboard against 498 at 0.4.11). Covered by `test:depth`,
  `test:compose`, `test:anim` and the screen matrix at both depths.
- **0.4.11 "Mason"** (2026-11-30), the installer target menu: `boot/install.lua`
  lists every writable disk with its label, address, free space and state, the
  operator picks the target with the arrow keys and Enter, a headless computer
  takes the empty disk with the most free space and never a full one, and the
  floppy is only read. The flasher writes only the node payload. Covered by
  `test:install`, `test:installer`, `test:flash`, `test:naming` and `size`.
  **Owed in-game:** the installer walk-through on real disks.
- **0.4.10 "Compass"** was Settings → DNS with the `slave` role name and `line`
  kept as a compatibility alias; **0.4.9** shipped the slave node (installer,
  status publisher, status page), `tc.master` with the registry as the DNS, the
  DNS1 M1-M5 registry protocol and the Nodes, Lines and DNS apps. The cluster
  layer and its apps are gone (decision 25). The manifest is 65 files and the
  installer image is 246.4 KB of the 512 KB floppy (`npm run size`: 26 files).
- **0.3.x was built and tagged** up to `v0.3.33`; its remaining in-game checklist
  died with the cluster (decision 25) and will never be finished, because the
  features are gone. What survives into today's product: the desktop shell with
  its app set, the GAIA app and the external-link bridge (loopback verified
  in-game, including remote writes, `link.interval` and `lua`), the Lab with its
  Lua interpreter, and the Plant readout. Updates leave the notes of every skipped
  release in `/var/whatsnew.md`.
- **0.4.1 Plant readout**: `tc.addr`, `tc.path`, `tc.driver`, `tc.stock`,
  `tc.tank`, `tc.plant` and the Plant app; boundary stocks, exact/coarse states,
  level alarms and one component call per second. `npm run test:plant` covers
  the casing hall against fake components. In-game: 744 input items and 5
  casings read `exact`, the app drew with zero failures, `STARVED` fired and
  cleared, and an idle line made zero calls across three seconds.
- **0.4.2 Mirror**: `plant.status`, `plant.snapshot`, `plant.delta` and
  `plant.alarms` read the plant cache over the External Link, paged with the
  existing `LREP`/`LDATA`/`LEND` slicing. The bridge parses each completed body
  and keeps the last reply of each kind at `GET /link/mirror`. A delta cursor is
  the stock revision, so an idle scan does not force a resync. `npm run
  test:link` (48 scenarios) and `npm run test:bridge` cover it. In-game: the real
  1232-byte snapshot paged intact, the stale cursor resynced, the bridge mirror
  parsed both stocks, and 50 s with the bridge down left the scan, cache and
  Plant window untouched.
- **0.4.4 History**: `tc.history` keeps a bounded ring per stock in
  `/var/plant/history.tsv` (720 samples, two hours at a 10 s scan), computes
  items/min and mB/min from boundary deltas, and raises `STALLED` for a stock
  marked `flow` that does not move and `TREND` for a rate change over the
  configured percentage. The Plant app and `plant.snapshot` show rate and trend.
  `npm run test:history` covers the ring, rates, trend, reboot and bounds.
  In-game: the ring persisted 34 samples across a reboot, the snapshot reported
  `rate=0.000 rate_span=133` while idle, `STALLED` fired for a `flow` stock and
  cleared on restore; `TREND` is harness-only because the rig is idle.
- **0.4.5 Book/planner**: `tc.book` loads `/etc/recipes.tsv`,
  `/etc/recipe-io.tsv` and the `/etc/lines/*.line` rules; `tc.plan` walks the
  chain, names the bottleneck, lists the shortfall against the cached stock and
  calibrates recipes as `declared`, `verified` or `suspect`. `plant.book` and
  `plant.plan` expose it over the link, read-only. `npm run test:book` covers a
  three-step chain, a hand-counted shortfall, a 25% contradiction and cycles.
  In-game: the book loaded 5 recipes with 0 errors; 100 EV casings planned 98
  crafts with a 592-ingot shortfall, a 3-step synthetic chain ran 1000 plans in
  under 0.05 s, and a 1.25 calibration turned `suspect` with the measured ratio
  (980 ingots) before restoring `verified`.
- **0.4.7 Oracle (MCP)**: `tools/bridge/mcp.js` is a read-only MCP server over
  stdio. Nine tools — `plant_situation`, `stock_query`, `alarm_list`, `history`,
  `plan`, `path_list`, `path_query`, `recipe_query`, `audit_tail` — read the
  cached mirror or queue one `plant.*` verb, and every answer names the verb
  behind it. A missing reading is an error, never a zero. `npm run test:mcp`
  covers the full path with a fake node. In-game: the server answered the three
  questions from the real rig, naming `casing/ingots` (1128 exact), the stock
  entries and the 100-casing plan (bottleneck 0.0204 targets/s, 592 missing).
- **0.4.8 Keystone**: `tc.halls` merges one snapshot per hall, prefixes each stock
  with its hall and marks a missing hall `offline` and an old one `stale`. It
  reads no file since 0.4.9 — decision 26 made the node's own name the root of its
  paths, so the plant builds a one-row registry in memory. `tc.gate` stores
  desired setpoints in `/var/gates.tsv`, applies local interlocks (empty input,
  full output) and raises `DISOBEDIENT LINE` after three refusals. `tc.move`
  transfers by name through a transposer and reports what actually moved.
  `plant.halls` and `gate.set` expose them over the link. The second hall, the
  gate and the transport remain pending hardware; of the three only `gate.set` is
  reachable from outside, and it answers `unknown_line` without a configured gate.
- **M5 DNS1 registry**: `tc.frame`, `tc.value`, `tc.dnsnet`, `tc.dnsnode`,
  `tc.dnsmaster` and `tc.dnsclient` add a direct query on port 4201 beside TC1.
  A node publishes an index manifest plus endpoint parts, sends only changed
  parts after the first full publish, and heartbeats every 45 s. The registry
  includes `dns.status`, every inventory controller, `plant`
  (`status`/`alarms`/`snapshot`), a persistent `state` key-value store and a
  bounded `inbox`; paths group them as `status`, `inventory` and the legacy
  `spike`. EDIT updates endpoint or node docs/tags with an expected revision,
  returns the current document on conflict, and persists overrides in
  `/var/dns/edits.value`. The desktop master persists complete snapshots in
  `/var/dns`, reloads them at boot, and pages the catalog with totals.
  DESCRIBE/EXEC/EDIT still work directly when the master is down. The DNS app
  (`dns`) is the tablet console: it lists the catalog, shows a node document,
  edits node docs with conflict reporting, and runs the status endpoint.
  Settings → DNS is the operator path for the same three `dnsMaster` modes,
  with validation, live apply and a status line; it rewrites only the DNS keys
  and restarts only the DNS runtime. It ships in 0.4.10.
  `npm run test:dns` covers the 2-node + master + tablet matrix, delta,
  persistence, resync, EDIT conflicts and state/inbox limits. In-game S9 (event
  argument order, side-as-address, wireless packet size) is still open.
- **Harness green on 2026-12-09** at `v0.4.13` (Node v22): `npm run check`
  (86 files, 65-file manifest), `size` (26 files, 246.4 KB), `sim`, `sim:oc`
  and all 41 `test:*` scripts exit 0 — among them `test:link` (48 scenarios),
  `test:dns` (222 checks), `test:depth` (92 checks), `test:compose` (153
  checks), `test:anim` (119 checks), `test:faults` with `--no-realtime`,
  `test:docs` and the screen matrix (55 combinations at depth 4 and depth 8,
  110 runs). `npm run` exposes **61** scripts.
- **The line program parser and the planner**: `tc.line` parses
  `/etc/lines/*.line` (`stock in/out`, multiple rules, multi-item/fluid terms,
  `ticks`/`limit`) without executing it, and `tc.book` + `tc.plan` are built on
  top of it — the book, the bottleneck, the shortfall and calibration are all in
  0.4.5. `npm run test:line` and `npm run test:book` cover both.
- **Probe answers are recorded**: items (`name` + `damage`, `tag` only when
  `hasTag`), fluids (Forge `name`, `label`, `amount`, `capacity`, `hasTag`;
  `getFluidInTank` returns an array), tanks through `tank_controller`, energy
  (`power_substation` formatted strings; the input hatch numbers), coarse
  redstone 0–15 linear, Redstone Control `rsio` ports 0–7 with `rs_change`
  events, and **50 ms per host call**. See [`tests.md`](tests.md#results-log)
  and [`telemetry.md`](telemetry.md#in-game-verification-checklist).
- **First line verified in-game** on 2026-11-15: 8 titanium ingots → 1 EV
  machine casing, with the Transposers only at the input (`502a3776…`) and
  output (`05be29b9…`) crates; the bender and assembler buffers are opaque. A
  batch of 8 moved in one `transferItem` and produced one casing; the same line
  made LV/MV/HV from steel/aluminium/stainless, and the output crate held 2 EV,
  1 HV, 1 LV and 1 MV. ULV needs wrought iron, which was not in the crate.
- **64 MB verified in-game** on 2026-11-15: the client `ramSizes` were scaled
  ×32 (top module 32 MB, cap 64 MB) and `status` answered
  `memory=863KB/65536KB`, 18 components, version 0.4.0. The `supersymmetry-local`
  server config was **not** changed.
- **0.3.x is history.** The rack cluster — provisioning, Relay, waves, the Vault
  pool and its app — was built and partly verified in-game through `v0.3.33`, and
  then **removed in 0.4.9** (decision 25). The documents that describe it
  (`cluster.md`, `relay.md`, `vault.md`, `power.md`, `distributed.md`) are kept as
  the record and say so at the top. Nothing there is outstanding work.

## What is designed but not written

| Area | Document | Slice |
|---|---|---|
| Reference dataset (SuSy Factory Flow) | [`research-susy-planner.md`](research-susy-planner.md) | optional |

Nothing here has a line of code yet, and none of it is required for F3: the
reference dataset is optional. The sidecar ([`sidecar.md`](sidecar.md)) and the
bus ([`bus.md`](bus.md)) were **discarded** on 2026-12-09 (decision 31), not
deferred: there will be no Forge mod, and both documents stay as the record. The gateway was **removed**, not deferred
(decisions 25 and 26); [`middleware.md`](middleware.md) is the record of that
design. The 0.4.3 and 0.4.6 modules exist but their in-game halves need hardware
the rig does not have.

## What is missing, in dependency order

**1. The remaining probe.** A multiblock tank (how many tanks behind one face),
which affects 0.4.1 tank groups. The working-machine probe is **not needed for
F3**: a line is a black box and its rate comes from the boundary deltas
(decision 24); `getProgress` is diagnostics, not readout.

**2. The reference dataset check** (no game needed): pin a commit of
`susy-factory-flow`, read `src/lib/model/types.ts`, inspect RecipeViewer's
`recipedump.json.gz`, confirm which SuSy version it carries. Until then
`imported` recipes stay optional and outside.

**3. Nothing left of 0.3.x.** The second node, the update waves, the Vault and
the RAID probe were removed with the cluster (decision 25). They will never be
verified because they no longer exist; `tests.md` keeps the section as the record.

**4. What actually remains, in order:**

1. **In-game verification of what is shipped.** Everything from 0.4.1 to 0.4.13
   is delivered and green in the harness; these facts still need the game:
   - 0.4.13: a second boot, the `▛▜▙▟` font check and the T2 frame time
     ([`lumen.md`](lumen.md) §11);
   - 0.4.11: the installer menu walk-through on real disks;
   - 0.4.10: the Settings → DNS walk-through;
   - DNS1 S9: event argument order, side-as-address and wireless packet size
     ([`tools/in-game/dns-s9.md`](../tools/in-game/dns-s9.md));
   - the two line-node facts in [`line-node.md`](line-node.md): a bare computer
     booting the flashed floppy, and `setBootAddress` on a plain computer.
2. **The documentation reconciliation** tracked in [`canonical.md`](canonical.md)
   Part III.
3. **The next phase is not chosen.** With F3.6 discarded (decision 31), no
   0.4.x slice is planned after 0.4.13. The roadmap's next phase is F4 Sessions
   (0.5); whether F3 closes first or another 0.4.x slice is opened is an operator
   decision still to make.

## Known risks we accepted

- The plant core competes with the desktop for the same 64 MB and the same
  event loop. Reads are trickled and cached; the app draws from the cache.
- The OS ring is bounded: long history is a service feature, not a promise.
- A line's internal machines are opaque: a jam shows as a boundary delta
  stall, not as a named machine fault. Diagnostics need an Adapter, but the
  readout does not.
- The local book is small on purpose; the full dataset and the optimizer stay
  outside and are optional.
- A dead service means no long history or cross-hall plan: the OS keeps reading,
  alarming and holding gates.
- No in-world redundancy for the readout; a dead computer is silence.
- Without the sidecar (decision 31) the Internet Card stays the only link: a
  server needs the `settings.conf` loopback exception, an exchange blocks the
  desktop loop while its handle is read, and every container read or stack moved
  costs a 50 ms host call through a Transposer.

## Resuming cold

Read in this order: this page → [`roadmap.md`](roadmap.md) →
[`plant-service.md`](plant-service.md) → [`names.md`](names.md) →
[`crafting.md`](crafting.md) → [`recipes.md`](recipes.md) → [`agent.md`](agent.md).
[`middleware.md`](middleware.md) is the record of the removed multi-hall design;
nothing in it ships. Everything else is supporting material.
