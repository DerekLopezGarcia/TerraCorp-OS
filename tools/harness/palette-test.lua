-- Colour depth checks: the palette quantiser against a reference
-- implementation of OpenComputers' PackedColor, and the gfx depth probe.
--
-- Loaded by tools/harness/test-palette.js with FILES holding the module
-- sources. The reference mirrors OpenComputers' deflate: the nearest of the
-- 16 mutable entries, then the single cube candidate obtained by rounding each
-- channel to its step (round half up). The cube wins only when it is strictly
-- closer, so a tie keeps the mutable entry.

local errors = 0
local checks = 0

local function check(ok, message)
  checks = checks + 1
  if not ok then
    errors = errors + 1
    print("FAIL " .. message)
  end
end

local FILES = rawget(_G, "FILES")
assert(type(FILES) == "table", "FILES is missing")

local loaded = {}

local function loadModule(name)
  if loaded[name] then
    return loaded[name]
  end
  local body = FILES[name]
  assert(type(body) == "string", "missing module source: " .. name)
  local env = setmetatable({
    require = function(id)
      local short = id:match("^tc%.(.+)$")
      assert(short, "unexpected require: " .. id)
      return loadModule(short)
    end,
  }, { __index = _G })
  local chunk = assert(load(body, "=/" .. name .. ".lua", "t", env))
  loaded[name] = chunk()
  return loaded[name]
end

local palette = loadModule("palette")
local theme = loadModule("theme")

local styles = theme.build({
  get = function(key)
    if key == "accent" then
      return "cyan"
    end
    return "unicode"
  end,
})

-- ---------------------------------------------------------------------------
-- Reference quantiser
-- ---------------------------------------------------------------------------

local CUBE_RED, CUBE_GREEN, CUBE_BLUE = 6, 8, 5

local function channels(value)
  return math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256
end

local function pack(r, g, b)
  return r * 65536 + g * 256 + b
end

local function cubeReference(index)
  index = index - 16
  local ib = index % CUBE_BLUE
  local ig = math.floor(index / CUBE_BLUE) % CUBE_GREEN
  local ir = math.floor(index / (CUBE_BLUE * CUBE_GREEN)) % CUBE_RED
  return pack(
    math.floor(ir * 255 / (CUBE_RED - 1) + 0.5),
    math.floor(ig * 255 / (CUBE_GREEN - 1) + 0.5),
    math.floor(ib * 255 / (CUBE_BLUE - 1) + 0.5)
  )
end

local function delta(a, b)
  local ar, ag, ab = channels(a)
  local br, bg, bb = channels(b)
  local dr, dg, db = ar - br, ag - bg, ab - bb
  return 0.2126 * dr * dr + 0.7152 * dg * dg + 0.0722 * db * db
end

-- OpenComputers deflate: nearest mutable entry first, then one cube candidate
-- from the rounded channels. The comparison is strict, so an exact tie keeps
-- the entry (black is entry 15 and cube byte 16, and entry 15 wins).
local function reference(value, entries, depth)
  local best, bestDelta = 0, delta(entries[1], value)
  for index = 1, 15 do
    local candidate = delta(entries[index + 1], value)
    if candidate < bestDelta then
      best, bestDelta = index, candidate
    end
  end
  if depth == 8 then
    local r, g, b = channels(value)
    local ir = math.floor(r * (CUBE_RED - 1) / 255 + 0.5)
    local ig = math.floor(g * (CUBE_GREEN - 1) / 255 + 0.5)
    local ib = math.floor(b * (CUBE_BLUE - 1) / 255 + 0.5)
    local candidate = 16 + ir * CUBE_GREEN * CUBE_BLUE + ig * CUBE_BLUE + ib
    if delta(cubeReference(candidate), value) < bestDelta then
      best = candidate
    end
  end
  return best
end

-- ---------------------------------------------------------------------------
-- Palette
-- ---------------------------------------------------------------------------

check(palette.MUTABLE == 16, "MUTABLE is not 16")
check(palette.ENTRIES == 256, "ENTRIES is not 256")

check(palette.cube(0) == 0x000000, "cube(0) is not black")
check(palette.cube(239) == 0xFFFFFF, "cube(239) is not white")
check(palette.cube(1) == 0x000040, "cube(1) is not the first blue step")
check(palette.cube(40) == 0x330000, "cube(40) is not the first red step")
check(palette.cube(5) == 0x002400, "cube(5) is not the first green step")
check(palette.cube(6) == 0x002440, "cube(6) is not green plus blue")

local classic = palette.entries()
check(#classic == 16, "the installed ramp is not 16 entries")
check(palette.inflate(0, 8) == classic[1], "inflate(0) is not the first entry")
check(palette.inflate(15, 8) == classic[16], "inflate(15) is not the last entry")
check(palette.inflate(16, 8) == 0x000000, "inflate(16) is not cube black")
check(palette.inflate(255, 8) == 0xFFFFFF, "inflate(255) is not cube white")

-- Spot checks that follow directly from the reference algorithm.
check(palette.deflate(0x000000, 8) == 15, "black does not resolve to the black entry")
check(palette.deflate(0xFFFFFF, 8) == 0, "white does not resolve to the white entry")
check(palette.deflate(classic[4], 8) == 3, "an exact entry does not resolve to itself")

-- Ties. OpenComputers rounds each channel half up when it builds the cube
-- candidate and compares strictly, so 0x51ED03 (green 237 is 18 steps away
-- from both green 219 and green 255) rounds up to green 255 and resolves to
-- cube byte 131 instead of 126.
check(palette.deflate(0x51ED03, 8) == 131, "a cube tie did not round the channel upward")
-- Black is both entry 15 and cube byte 16, and the entry has to win the tie.
check(delta(classic[16], 0x000000) == delta(palette.cube(0), 0x000000), "the black tie is no longer a tie")
check(palette.deflate(0x000000, 8) == 15, "a mutable entry did not win the tie")

local depth4Only = true
for _, rgb in ipairs({ 0x000000, 0x123456, 0x80FF80, 0xFF00FF, 0x7F7F7F }) do
  if palette.deflate(rgb, 4) > 15 then
    depth4Only = false
  end
end
check(depth4Only, "depth 4 produced a cube byte")

-- The fast path must agree with the reference scan over a deterministic grid
-- and a pseudo-random sample.
local mismatches = 0
local samples = 0
local function compare(rgb)
  samples = samples + 1
  local expected = reference(rgb, classic, 8)
  local actual = palette.deflate(rgb, 8)
  if expected ~= actual then
    mismatches = mismatches + 1
    if mismatches <= 3 then
      print(string.format("FAIL quantiser %06X: expected %d, got %d", rgb, expected, actual))
    end
  end
end

local steps = { 0, 51, 102, 153, 204, 255 }
for _, r in ipairs(steps) do
  for _, g in ipairs(steps) do
    for _, b in ipairs(steps) do
      compare(pack(r, g, b))
    end
  end
end
math.randomseed(4242)
for _ = 1, 300 do
  compare(pack(math.random(0, 255), math.random(0, 255), math.random(0, 255)))
end
check(mismatches == 0, string.format("%d of %d quantiser samples disagree with the reference", mismatches, samples))

-- The result must never be farther away than the best mutable entry.
local worst = 0
for _ = 1, 200 do
  local rgb = pack(math.random(0, 255), math.random(0, 255), math.random(0, 255))
  local chosen = delta(palette.inflate(palette.deflate(rgb, 8), 8), rgb)
  for index = 1, 16 do
    if delta(classic[index], rgb) < chosen then
      worst = worst + 1
    end
  end
end
check(worst == 0, "a mutable entry was closer than the quantised result")

check(palette.deflate(0x000000, 8) == palette.deflate(0x000000, 8), "the cache is not stable")
palette.install({ 0xFF0000, 0x00FF00 }, 8)
check(palette.deflate(0xFF0000, 8) == 0, "installing a ramp did not update the quantiser")
check(palette.deflate(0x00FF00, 8) <= 15, "installed entries must stay palette indexes")
palette.install(classic, 8)

check(palette.mix(0x000000, 0xFFFFFF, 0.5) == 0x808080 or palette.mix(0x000000, 0xFFFFFF, 0.5) == 0x7F7F7F,
  "mix midpoint is not mid grey")
check(palette.mix(0x123456, 0x123456, 0.9) == 0x123456, "mix changed an identical pair")
check(palette.mixIndex(3, 3, 0.5, 8) == 3, "mixIndex changed an identical pair")
check(palette.shade(15, 0, 0, 8) == 15, "shade at alpha 0 did not keep the from index")
check(palette.shade(15, 0, 255, 8) < 16, "shade at alpha 255 did not reach the to index")
check(palette.level(0) == 0 and palette.level(255) == 1, "level endpoints are wrong")
local levelCount = 0
for _ in pairs(palette.LEVELS) do
  levelCount = levelCount + 1
end
check(levelCount == 256, "the alpha lookup is not 256 entries")

-- ---------------------------------------------------------------------------
-- gfx depth probe and flush encoding
-- ---------------------------------------------------------------------------

local events = {}
local paletteWrites = 0
local screenDepth = 8
local screenMax = 8

local fakeGpu = {
  getResolution = function() return 80, 25 end,
  maxResolution = function() return 160, 50 end,
  setResolution = function(w, h) return true end,
  maxDepth = function() return screenMax end,
  getDepth = function() return screenDepth end,
  setDepth = function(value)
    events[#events + 1] = { "setDepth", value }
    local previous = screenDepth
    screenDepth = value
    return previous
  end,
  setPaletteColor = function(index, color)
    paletteWrites = paletteWrites + 1
    events[#events + 1] = { "setPaletteColor", index, color }
    return 0
  end,
  setBackground = function(value, isPalette)
    events[#events + 1] = { "setBackground", value, isPalette }
    return 15
  end,
  setForeground = function(value, isPalette)
    events[#events + 1] = { "setForeground", value, isPalette }
    return 0
  end,
  set = function(x, y, text)
    events[#events + 1] = { "set", x, y, text }
    return true
  end,
  fill = function() return true end,
}

component = {
  proxy = function(address)
    if address == "gpu-4" then
      screenMax = 4
      screenDepth = 4
    else
      screenMax = 8
      screenDepth = 8
    end
    return fakeGpu
  end,
}

local gfx = loadModule("gfx")

events = {}
paletteWrites = 0
local modern = gfx.new("gpu-8")
check(modern.depth == 8, "gfx did not probe depth 8")
check(paletteWrites == 16, "gfx did not install 16 palette entries")
check(events[1] and events[1][1] == "setDepth" and events[1][2] == 8, "setDepth was not the first call")
local firstPaletteWrite = nil
for index, event in ipairs(events) do
  if event[1] == "setPaletteColor" and not firstPaletteWrite then
    firstPaletteWrite = index
  end
end
check(firstPaletteWrite and firstPaletteWrite > 1, "palette writes did not follow setDepth")
check(modern:quantise(0x111111) == 15, "gfx did not use the palette quantiser")

-- Palette indexes travel as indexes, cube tones as RGB, at both depths.
local function flushColors(screen)
  events = {}
  screen:clear(15)
  screen:put(1, 1, "A", 0, styles.colors.line)
  local tone = screen:shade(styles.colors.accent, 15, 128)
  screen:put(2, 1, "B", tone, 15)
  screen:flush()
  local seen = {}
  for _, event in ipairs(events) do
    if event[1] == "setBackground" or event[1] == "setForeground" then
      seen[#seen + 1] = event
      check((event[2] < 16) == (event[3] == true),
        string.format("%s sent %s with isPalette=%s", event[1], tostring(event[2]), tostring(event[3])))
    end
  end
  return seen
end

local seen = flushColors(modern)
check(#seen > 0, "the flush sent no colors")

events = {}
paletteWrites = 0
local legacy = gfx.new("gpu-4")
check(legacy.depth == 4, "gfx did not stay at depth 4")
check(paletteWrites == 16, "gfx did not install the ramp at depth 4")
for _, event in ipairs(events) do
  check(event[1] ~= "setDepth", "gfx changed the depth on a depth 4 pair")
end
check(legacy:shade(styles.colors.accent, 15, 128) < 16, "depth 4 shade left the palette")
flushColors(legacy)

-- ---------------------------------------------------------------------------
-- Theme ramp
-- ---------------------------------------------------------------------------

local function linear(channel)
  local value = channel / 255
  if value <= 0.03928 then
    return value / 12.92
  end
  return ((value + 0.055) / 1.055) ^ 2.4
end

local function luminance(value)
  local r, g, b = channels(value)
  return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
end

local function contrast(a, b)
  local la, lb = luminance(a), luminance(b)
  if la < lb then
    la, lb = lb, la
  end
  return (la + 0.05) / (lb + 0.05)
end

local cyanRamp = theme.ramp("cyan")
check(#cyanRamp == 16, "the theme ramp is not 16 entries")
local rampValid = true
for index, value in ipairs(cyanRamp) do
  if type(value) ~= "number" or value < 0 or value > 0xFFFFFF or value % 1 ~= 0 then
    rampValid = false
    print(string.format("FAIL theme ramp entry %d is %s", index - 1, tostring(value)))
  end
end
check(rampValid, "the theme ramp holds an invalid colour")

-- The desktop is read at 15 px cells: body text has to stay well above the
-- WCAG AA floor on both the background and the panel, and the accent must be
-- legible against the background because it carries the title bar and focus.
local text = cyanRamp[styles.colors.text + 1]
local bg = cyanRamp[styles.colors.bg + 1]
local panel = cyanRamp[styles.colors.panel + 1]
local dim = cyanRamp[styles.colors.dim + 1]
check(contrast(text, bg) >= 7, string.format("text on background is %.1f:1", contrast(text, bg)))
check(contrast(text, panel) >= 7, string.format("text on panel is %.1f:1", contrast(text, panel)))
check(contrast(dim, panel) >= 3.5, string.format("dim on panel is %.1f:1", contrast(dim, panel)))

for name, slot in pairs(theme.accents) do
  local ramp = theme.ramp(name)
  local accent = ramp[slot + 1]
  local rampBG = ramp[styles.colors.bg + 1]
  check(accent == theme.accentRGB[name], "the accent slot does not hold the accent colour for " .. name)
  check(contrast(accent, rampBG) >= 4.5, string.format("%s on background is %.1f:1", name, contrast(accent, rampBG)))
  check(contrast(ramp[styles.colors.onAccent + 1], accent) >= 4.5,
    string.format("text on %s is %.1f:1", name, contrast(ramp[styles.colors.onAccent + 1], accent)))
end

-- Switching accent has to change the neutral surface, not just the accent slot.
check(cyanRamp[16] ~= theme.ramp("orange")[16], "the accent does not tint the background")
check(cyanRamp[8] ~= theme.ramp("orange")[8], "the accent does not tint the panel")

print(string.format("%d checks, %d failures", checks, errors))
TC_ERRORS = errors
