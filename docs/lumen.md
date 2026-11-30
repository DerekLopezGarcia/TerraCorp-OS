# Lumen: compositor, color depth, and animation

Status: shipped as 0.4.12 "Lumen" (2026-11-30) and patched in 0.4.13 "Lantern".
M0 (harness colour model), M1 (the theme owns the 16-entry ramp), M2 (depth 8 and
the 256-colour palette), M3 (compositor) and M4 (motion) are built, published and
green in the harness. Lantern fixes the first in-game boot: this pack has no
`computer.realTime`, so the frame budget now falls back to `uptime` (see the
correction at the end of M4). M5 (blur, wallpaper, VRAM flip) stays an optional
separate decision, and the in-game font check for `▛▜▙▟` plus the T2 frame-time
measurement are still owed. See `docs/tests.md` for the gates.

Scope: the local desktop renderer. Target: 0.4.12 "Lumen", ahead of F4
Sessions (0.5), so Sessions inherits a renderer that already has depth and
motion instead of rewriting both at once.

## 1. Goal

Make the desktop read as a graphical interface on the same text grid: soft
edges, a sense of depth, and motion where something changes — without changing
the app contract, without losing the 40x16 floor, and without requiring a Tier 3
GPU to boot.

The reference is MineOS (IgorTimofeev): it is the same hardware and the same
text cells, and it looks and moves better than TerraCorp does today. This plan
takes the mechanism, not the code.

## 2. What the reference implementation actually does

Read from `IgorTimofeev/MineOS` at commit `f47c7fc` (2026-11-18):

- **Color depth 8 per cell.** `OS.lua` sets the screen to depth 8 at boot, and
  `Main.lua` sets the GPU to depth 8 before the first frame. Every drawing call
  takes a 24-bit colour value, never a palette index.
- **A software framebuffer of background, foreground, and character per cell**
  (`Libraries/Screen.lua`), plus image assets with a per-cell alpha channel, a
  box blur, drop shadows at 0.6, rounded corners drawn with `◖`/`◗`, and
  half-cell primitives drawn with `▀`/`▄` so lines and curves can be placed
  between rows.
- **A grouped flush**: changed cells are bucketed by colour pair and sent as one
  `gpu.set` per run, with one colour call per pair (`Screen.lua:824`).
- **An animation timeline**: each animation interpolates a 0..1 position from
  `computer.uptime()`, the main loop pulls events with a zero timeout while any
  animation is live, and the workspace redraws on an interval that drops from
  one second to 0.01 s when a live wallpaper is running (`System.lua:20`,
  `System.lua:2922`). Window maximize tweens position and size (`GUI.lua:4595`).
- **Themes as colour tables and wallpaper as executable Lua** loaded from a
  directory.

TerraCorp already has the grouped flush (`lib/tc/gfx.lua`) and a differential
dirty check. What it does not have is colour depth, compositing, or a clock that
runs faster than one second.

## 3. Correcting the premise: depth 8 is 256 colours, not 24-bit

OpenComputers does not hand a cell 24 bits of colour. Verified in the
OpenComputers source (`GraphicsCard.setDepth` accepts 1, 4 and 8;
`PackedColor.HybridFormat` defines the depth-8 format):

| Depth | Colours | Layout |
| --- | --- | --- |
| 1 | 2 | black and a single colour |
| 4 | 16 | one mutable 16-entry palette |
| 8 | 256 | 16 mutable entries + a fixed 240-entry cube: 6 red × 8 green × 5 blue |

An RGB value passed at depth 8 is quantised to the nearest of those 256
entries. So MineOS is a 256-colour renderer with banded gradients and a coarse
blue axis (five steps), not a truecolour one — and it still looks good, because
the design uses the 16 mutable entries as a deliberate ramp and spends the cube
on mid-tones.

Consequences for this plan:

- The target is **256 colours with 16 designed entries**, not 16.7 million.
- The 16 mutable entries are the main design lever: today they are pinned to the
  classic Minecraft palette at boot and never used as a theme.
- A depth-4 screen keeps a working interface. Depth must be probed, never
  assumed, and the 16-colour path stays the fallback for the whole plan.

## 4. Design decisions

**D1 — Cells keep palette indexes, not RGB.** A cell stores
`(character, foreground index, background index)` exactly as today. At depth 8
the indexes range 0..255. Blending reads the palette, computes in RGB, and
quantises back to an index before storing. This keeps per-cell memory flat,
keeps the existing flush and its grouping unchanged, and makes T2 and T3 nodes
run the same code path with different index ranges.

**D2 — Colour depth is a capability, not a requirement.** `gfx.new` probes
`gpu.maxDepth()` (falling back to `gpu.getDepth()`), requests 8 when available
and 4 otherwise, and records the mode. A node with a T2 GPU boots and looks
correct in 16 colours; it simply has no cube to spend on mid-tones.

**D3 — The 16 mutable entries become the theme ramp.** `tc.palette` assigns
them per theme: a neutral ramp for surfaces and lines, plus accent, success,
warning and danger. The cube supplies computed shades (shadow, hover, fade
midpoints) through the quantiser. The theme stops inheriting the Minecraft
palette and starts owning it.

**D4 — Alpha is a lookup table, not a multiplication per cell.**
`palette.level(alpha)` precomputes a 256-entry map from index to the index of
`lerp(palette[i], target, alpha)`. A shadow at a fixed opacity is one table
lookup per cell; an animation that fades is one table per opacity step, computed
once when the step starts. No per-frame floating-point work in the cell loop.

**D5 — Compositing is the painter's algorithm into the single frame buffer.**
`ui:render` already paints the desktop background, then icons, then windows by z
order. Alpha is applied against whatever is already in the buffer, so a shadow
behind a window needs no second buffer and no window snapshot. No per-window
offscreen surfaces.

**D6 — Motion is driven by the kernel loop under a frame budget.** The loop
runs at 30 Hz today. Animations advance on `computer.uptime()`, mark the UI
dirty, and render at most `frameRate` frames per second (default 15). Idle
desktops keep the current behaviour: one repaint per second, zero animation
work.

**D7 — Apps are untouched.** `ctx.view`, `theme.colors`, `theme.glyphs` and the
`draw`/`handle`/`tick`/`close` contract keep their meaning. `theme.colors` values
remain indexes; only their meaning widens from 16 to 256. Window chrome,
shadows, and motion are `tc.ui` responsibilities.

**D8 — Half-cell decorations work at any depth.** Rounded corners, one-cell
shadows and `▀`/`▄` borders are cell tricks, so the low tier gets them too.

**D9 — VRAM double buffering stays a separate, later step.** `docs/render.md`
already plans a capability-probed buffer plus a single `bitblt` per mostly-dirty
frame. That work composes with this one: a buffer holds indexes and characters,
and the palette is applied to the GPU, not to the buffer.

## 5. Modules

| Module | Change | Responsibility |
| --- | --- | --- |
| `src/lib/tc/palette.lua` | new | Depth, mutable entries, RGB of every index, `nearest(rgb)`, `blend(a, b, t)`, `level(alpha)`, cached lookups |
| `src/lib/tc/theme.lua` | edit | Semantic tokens as indexes 0..255; the 16-entry ramp per accent; keeps `glyphs` |
| `src/lib/tc/gfx.lua` | edit | Probe and set depth; apply the palette on create and on rebind; `shade`/`tint` helpers; unchanged grouped flush |
| `src/lib/tc/compose.lua` | new | Decorations: shadow, rounded frame, alpha panel, half-cell border, focus fade |
| `src/lib/tc/anim.lua` | new | Tweens with easing, `step(now)`, active count, per-frame list |
| `src/lib/tc/ui.lua` | edit | Window chrome through `compose`; window open/close/focus, notice, taskbar motion |
| `src/boot/kernel.lua` | edit | Frame budget and animation step in the loop; no change to the per-second tick |
| `src/lib/tc/config.lua` | edit | `colorDepth`, `frameRate`, `animations`, `shadows` |
| `src/apps/settings.lua` | edit | Expose the two user-facing preferences |
| `tools/harness/harness.lua` | edit | Depth-aware fake GPU, hybrid quantiser, palette introspection |
| `tools/manifest.txt` | edit | `npm run manifest` after the new modules land |

The app contract in `docs/architecture.md` does not change, so no app is
migrated by this plan.

## 6. Frame contract and kernel loop

Today: `pullSignal(1/30)` → dispatch → one-second tick → `ui:render` if dirty →
`link.tick`. The tick sets `dirty` unconditionally, so the desktop repaints once
per second.

After this plan:

```text
loop:
  pullSignal(SIGNAL_POLL_INTERVAL)        -- unchanged, 1/30 s cap
  dispatch the event                      -- unchanged
  now = uptime()
  if now - lastTick >= 1 then
    lastTick = now
    <master/dns/plant ticks>              -- unchanged
    ui:tick()                             -- unchanged, still marks dirty
  end
  anim.step(now)                          -- advances tweens; marks dirty
  ui:render(now)                          -- dirty-gated, now frame-budgeted
  link.tick()
```

`ui:render(now)` gains a budget check: if an animation is active and
`now - lastFrame < frameInterval`, it returns without drawing; a static dirty
frame (event-driven) is always drawn immediately, so input latency does not
regress. `frameInterval = 1 / frameRate`.

Adaptive degradation: `ui` measures the wall time of a frame with
`computer.uptime()`. If three consecutive animated frames exceed a threshold
(planned: 30 ms), the frame rate halves down to 5 Hz and a debug line is logged
once. Recovery is one step per quiet second. A node whose CPU cannot afford
motion loses motion, not correctness.

## 7. Milestones

Each milestone is shippable on its own, keeps every gate green, and leaves the
16-colour path working. Effort is a planning estimate in focused developer-days.

### M0 — Harness tells the truth (2)

- Fake GPU gains `setDepth`, `getDepth`, `maxDepth`, and depth-aware
  `setBackground`/`setForeground`; the screen model stores the depth and the
  palette.
- Port the depth-8 quantiser from the OpenComputers source into the harness and
  into `tc.palette`, with the same rounding and the same "closer of cube vs
  mutable entry" comparison. A swatch test pins both.
- New option `--color=4|8` on the simulator; `--depth-4` runs the whole
  scenario suite against the fallback.
- Exit: `npm run sim`, `npm run sim:oc`, and the screen snapshots produce
  identical output with the new fake GPU as with the old one.

### M1 — The theme owns the 16 entries (2–3)

- `tc.palette` builds the 16 mutable entries from the accent and applies them
  through `gfx.new` (which already runs on `rebindScreen`).
- `theme.build` maps semantic tokens onto those entries: surfaces, lines,
  accents, status colours, and a spare pair for shading.
- No layout change. The visible diff is contrast and a designed dark theme
  instead of the Minecraft 16.
- Exit: snapshot diff at 160x50 and 40x16 reviewed by eye; the same screenshot
  in depth 4 and depth 8 differs only where the cube is used.

### M2 — Depth 8 and the 256-colour palette (3–4)

- Probe and set depth; `nearest(rgb)` with a bounded cache; `blend` and `level`.
- `gfx` grows `shade(x, y, w, h, alpha)` and `tint`, both index-in/index-out.
- The UI starts spending the cube: top bar gradient, subtle panel separation,
  hover/pressed mid-tones in the taskbar.
- Exit: a debug page (console command or a hidden settings row) draws the full
  palette; a quantiser test proves an RGB maps to the same index the GPU would
  choose.

### M3 — Compositor: depth without extra pixels (4–6)

- `tc.compose`: window shadow (one cell, right and bottom, blended), rounded
  window corners with `◖`/`◗`, `▀`/`▄` one-pixel borders for frames and dividers,
  alpha panels for the notice and the taskbar, and focus ring around the active
  window.
- Window chrome moves from `gfx:box` to `compose.frame`, keeping the same glyph
  vocabulary for the ASCII charset.
- Redraw discipline stays: decorations are painted every dirty frame, into the
  same buffer, in the existing section order.
- Exit: 40x16 review (shadows must not eat the only free row); call and cell
  counts in `npm run measure` within 1.3x of today on the same scenarios.

Built 2026-11-30: `tc.compose` provides `shadow`, `frame`, `panel` and `rule`;
the window chrome uses `compose.frame` with a light one-cell rim; the top bar is
an eight-band accent gradient and the notice is an alpha panel. Corner glyphs are
`▛▜▙▟` (half-blocks) rather than `◖`/`◗`: the half-blocks give a real one-cell
rounded corner and are assumed present in the OpenComputers font (still owed an
in-game look). Paint cost stayed inside the 1.3x exit criterion with zero extra
painted cells: at 160x50 the measured count is 542 against 498 `gpu.set` calls
for the dashboard, 479 against 433 for the console, 706 against 661 for the
files app, 532 against 475 for settings and 1137 against 1011 for the full
desktop, and the 80x25 rows are within the same margin.

### M4 — Motion (3–4)

- `tc.anim` with linear, cubic-out, and cubic-in-out easings; tweens run on
  `uptime`, not on frame counts.
- Motion set: window open and close (size plus opacity via `level`), focus
  crossfade of the title bar, notice slide-in, taskbar chip press, and the
  existing drag easing retimed onto the new clock.
- Frame budget and adaptive degradation in `ui` and the kernel loop; the
  per-second tick and the 30 Hz poll are unchanged.
- Exit: `drag_metric` still reports interpolated frames; a scenario that opens a
  window proves the frame count scales with `frameRate`, not with the event rate;
  an idle scenario proves zero animated frames.

Built 2026-11-30, with one deliberate deviation. Opening and closing a window do
NOT scale the window rectangle: a window must be usable in the frame it appears,
and a scale that hides app content until the tween ends breaks every harness
scenario that opens a window and snapshots the next frame (the fake clock only
advances one `pullSignal` timeout per event). The motion therefore lives in the
chrome — the title row fades in from the background and the notice slides in by
at most four cells, so its text is readable immediately — and closing stays
synchronous for the same reason: the taskbar and the window list must agree with
the frame the user sees. The focus crossfade was dropped for the same class of
reason: it repaints an already drawn window, and a measured trial cost 149 extra
`gpu.set` calls in the console scenario (1.45x against the 1.3x budget), so focus
snaps in the frame the click lands. Every other item in the motion set is in:
`tc.anim` easings on `uptime`, the animated-frame gate, the adaptive budget with
a single log line, `frameRate` (10/15/20/30) in Settings, and drag easing on the
same clock. Fading only the title row and not the frame line is also deliberate:
the line is the expensive part to repaint.

One correction came from the in-game test: the adaptive budget required
`computer.realTime`, which this pack does not expose, so the first Lumen build
died with `boot/kernel.lua:377: attempt to perform arithmetic on a nil value` on
a real T3. The kernel now picks its clock — `realTime` when present, `uptime`
otherwise — and widens the slow-frame threshold to two ticks (100 ms) when the
clock is the tick-granular uptime. `npm run test:faults` boots `dashboard`,
`console` and `settings` with `--no-realtime` so the regression stays closed.

### M5 — Optional, separate decision

- Box blur for the notice and taskbar, live wallpaper app, and the VRAM flip
  from `docs/render.md`. Only after M0–M4 are measured in game.

## 8. Tests

New gates, following the existing harness style:

- `test:depth` — probe with depth 8, probe with depth 4, `maxDepth` failure,
  quantiser agreement with the ported OpenComputers logic, palette applied on
  create and on rebind.
- `test:compose` — shadow and rounded corners inside the window rectangle and
  clipped at the screen edge; a 40x16 frame keeps the taskbar row intact.
- `test:anim` — a 200 ms tween at 15 Hz produces the expected number of frames
  for a fake clock; a tween completes exactly once; an idle loop produces none;
  the adaptive path halves the rate after slow frames and recovers.
- `test:screens` runs at depth 4 and 8 for all five sizes.
- `measure` gains frame time and colour-call columns, so a version comparison
  is a table row rather than an impression.

Snapshot tests keep a text golden per screen size; the compositor makes those
goldens the review artefact, so a visual regression is a visible diff.

## 9. Compatibility and degradation

- Depth 4: every decoration except cube mid-tones. Shadows use the neutral ramp
  and still read as depth.
- Depth 1: the desktop already assumes 4; a 1-bit GPU keeps today's behaviour
  and the plan adds nothing to break it.
- `charset = "ascii"` uses the ASCII glyph set; rounded corners fall back to
  square corners and half-cell borders to `-`.
- 40x16: no shadow on the bottom row, no rounded corners when the window is at
  the minimum size, and the notice keeps its current one-line form.
- Headless and `line` roles never create a `gfx`, so nothing here is loaded on
  those nodes.
- Power: `setPaletteColor` costs one call per entry at boot and on theme change;
  the flush call count does not change. Animated frames cost more spans, which
  is why motion is budgeted and can be switched off in preferences.

## 10. Risks

| Risk | Mitigation |
| --- | --- |
| T2 GPUs cannot use depth 8, so the "new look" is invisible on some nodes | M1 delivers half of the benefit at depth 4; the look is designed to read at 16 colours |
| Quantisation banding, especially on blue (five steps) | Prefer neutrals for surfaces; check the swatch page before the design lockdown |
| Frame cost on a T2 CPU | Budget, adaptive halving, and no motion when nothing changes |
| Energy and GPU call budget | Grouped flush unchanged; animated frames measured in game, not only in the harness |
| Decoration eats the 40x16 floor | Dedicated screenshot review per size; the shadow is one cell and clipped |
| A screen rebind loses the palette | Palette application lives in `gfx.new`, which `rebindScreen` already calls |
| The harness quantiser drifts from OpenComputers | The port is pinned by a swatch test and cited to the source file and commit |
| Sessions (0.5) wants packed 2-byte cells | Index cells stay 1 byte per colour, so packing remains possible; RGB cells would have made it impossible |

No-go criterion: if M3 measures more than 1.5x today's call count on an 80x25
idle scenario without motion, stop and ship M0–M2 only.

## 11. In-game verification

Before any release that claims depth:

1. A T3 GPU with a T3 screen: `setDepth(8)` succeeds, the palette applies, and
   a swatch page shows the cube without visible dithering banding.
2. A T2 GPU: depth 4 is chosen, the palette applies, and the design still reads.
3. A T2 CPU: a window opens with motion and the log shows the measured frame
   time; no `ERR` entries for thirty minutes.
4. Energy: `computer.energy()` before and after one minute of idle desktop, and
   during sixty window opens, compared with 0.4.10 on the same machine.
5. Rebind: pull the screen, plug it back, confirm the palette and the depth are
   re-applied and no cell keeps a stale colour.
6. Record the numbers in `docs/tests.md`.

## 12. Docs, version, release

- Update the renderer section of `docs/architecture.md` and mark
  `docs/render.md`'s depth-8 note with the verified facts from this document.
- Record the colour-depth facts and their provenance in `docs/opencomputers.md`
  (the existing note on the palette flag stays correct).
- Add the phase to `docs/roadmap.md` ahead of F4 and note the dependency: F4
  Sessions expects a display backend that already composites.
- Add release notes to `src/lib/tc/changelog.lua` and bump
  `src/lib/tc/version.lua` (0.4.11 for M0–M2, 0.4.12 for M3–M4, unless the
  owner prefers one release).
- Run `npm run manifest` after the new modules exist; run every gate listed in
  `AGENTS.md`.

## 13. Definition of done

- `npm run check`, `sim`, `sim:oc`, `screens`, `docs`, `size`, `refresh-rate`,
  `drag-metric`, plus the three new gates.
- Depth 4 and depth 8 snapshots reviewed at 160x50, 120x40, 80x25, 60x20 and
  40x16.
- A metrics table in `docs/tests.md`: calls and painted cells before and after,
  at 80x25 and 160x50. Frame time is owed in game: the harness has no CPU clock,
  so `measure` reports no duration and only the budget's behaviour is tested.
- Preferences documented and validated, with the settings app showing them.
- No app source changed; the diff is renderer, theme, kernel loop, settings,
  harness, docs. `docs/lumen.md` itself and `docs/opencomputers.md` carry the
  depth facts.

## 14. Open questions

- ~~One release (0.4.11) or two (0.4.11 visuals, 0.4.12 motion)?~~ Answered
  2026-11-30: one release, `0.4.12 "Lumen"`, because the visuals and the motion
  share the same frame budget and the same tests.
- Do the plant and line nodes own T3 GPUs, or only the desktop? If any node
  cannot reach depth 8, the design review should happen on a depth-4 screenshot
  first. Still open; it needs the game.
- ~~Should the notice keep its one-line form or become a two-line panel?~~
  Decided: one line inside an alpha panel, keeping the last desktop row.
