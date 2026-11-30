-- Colour arithmetic for the text grid.
--
-- OpenComputers keeps a per-screen palette of 16 mutable entries. At colour
-- depth 8 the screen also has a fixed 240-entry colour cube, but the GPU API
-- still accepts palette indexes only in 0-15: the cube is reached by sending a
-- 24-bit RGB value and letting the GPU quantise it. This module reproduces that
-- quantiser (the nearest mutable entry wins a tie, the cube wins only when it is
-- strictly closer) so the desktop can ask for a tone and know the byte it gets.
--
-- Values are packed 0xRRGGBB integers. Palette indexes are 0-based, matching
-- the GPU API; `install` takes a 1-based array of 16 RGB values.

local palette = {}

palette.MUTABLE = 16
palette.ENTRIES = 256
palette.DEPTH = 4

-- The fixed cube is 6x8x5; its rounding matches PackedColor.HybridFormat.
local REDS = 6
local GREENS = 8
local BLUES = 5

-- OpenComputers' default 16 colors. The theme replaces them at boot, but the
-- quantiser must work before that and in tests.
local CLASSIC = {
  0xFFFFFF, 0xFFCC33, 0xCC66CC, 0x6699FF,
  0xFFFF33, 0x33CC33, 0xFF6699, 0x333333,
  0xCCCCCC, 0x336699, 0x9933CC, 0x333399,
  0x663300, 0x336600, 0xFF3333, 0x000000,
}

local function clampByte(value)
  value = math.floor(value + 0.5)
  if value < 0 then
    return 0
  end
  if value > 255 then
    return 255
  end
  return value
end

function palette.rgb(r, g, b)
  return clampByte(r) * 65536 + clampByte(g) * 256 + clampByte(b)
end

function palette.unpack(value)
  value = math.floor(value or 0)
  local b = value % 256
  local g = math.floor(value / 256) % 256
  local r = math.floor(value / 65536) % 256
  return r, g, b
end

-- The 240 fixed entries, as RGB. Index 0 is black, 239 is white.
function palette.cube(index)
  index = index % (REDS * GREENS * BLUES)
  local ib = index % BLUES
  local ig = math.floor(index / BLUES) % GREENS
  local ir = math.floor(index / (BLUES * GREENS)) % REDS
  return palette.rgb(
    math.floor(ir * 255 / (REDS - 1) + 0.5),
    math.floor(ig * 255 / (GREENS - 1) + 0.5),
    math.floor(ib * 255 / (BLUES - 1) + 0.5)
  )
end

local entries = {}
-- Quantiser results are cached per depth: the same RGB resolves differently at
-- depth 4 (the 16 entries only) and depth 8 (the cube is reachable).
local lookup = {}
local cached = {}
local installed = false

local function resetLookup()
  lookup = {}
  cached = {}
end

-- Install the 16 mutable entries (1-based array of RGB values).
function palette.install(colors, depth)
  entries = {}
  for index = 1, palette.MUTABLE do
    entries[index] = colors[index] or CLASSIC[index]
  end
  installed = true
  palette.DEPTH = depth == 8 and 8 or 4
  resetLookup()
  return palette
end

palette.install(CLASSIC)

function palette.entries()
  local copy = {}
  for index = 1, palette.MUTABLE do
    copy[index] = entries[index]
  end
  return copy
end

function palette.isInstalled()
  return installed
end

-- Resolve a screen byte (0-255) to RGB. Bytes 0-15 are the mutable entries,
-- 16-255 the fixed cube; at depth 4 only the mutable entries exist.
function palette.inflate(index, depth)
  index = math.floor(index or 0) % palette.ENTRIES
  if index < palette.MUTABLE then
    return entries[index + 1]
  end
  if (depth or palette.DEPTH) < 8 then
    return entries[1]
  end
  return palette.cube(index - palette.MUTABLE)
end

-- Perceptual distance used by the mod: weighted squared channel delta.
local WR = 0.2126
local WG = 0.7152
local WB = 0.0722

function palette.delta(a, b)
  local ar, ag, ab = palette.unpack(a)
  local br, bg, bb = palette.unpack(b)
  local dr = ar - br
  local dg = ag - bg
  local db = ab - bb
  return WR * dr * dr + WG * dg * dg + WB * db * db
end

local function nearestEntry(value)
  local bestIndex = 0
  local bestDelta = nil
  for index = 0, palette.MUTABLE - 1 do
    local delta = palette.delta(entries[index + 1], value)
    if bestDelta == nil or delta < bestDelta then
      bestIndex = index
      bestDelta = delta
    end
  end
  return bestIndex, bestDelta
end

-- Quantise RGB to the screen byte the GPU would store.
function palette.deflate(value, depth)
  depth = depth or palette.DEPTH
  local cache = lookup[depth]
  if not cache then
    cache = {}
    lookup[depth] = cache
    cached[depth] = 0
  end
  local hit = cache[value]
  if hit ~= nil then
    return hit
  end

  local entryIndex, entryDelta = nearestEntry(value)
  local result = entryIndex
  if depth == 8 then
    local r, g, b = palette.unpack(value)
    local ir = math.floor(r * (REDS - 1) / 255 + 0.5)
    local ig = math.floor(g * (GREENS - 1) / 255 + 0.5)
    local ib = math.floor(b * (BLUES - 1) / 255 + 0.5)
    if ir > REDS - 1 then ir = REDS - 1 end
    if ig > GREENS - 1 then ig = GREENS - 1 end
    if ib > BLUES - 1 then ib = BLUES - 1 end
    local cubeByte = palette.MUTABLE + ir * GREENS * BLUES + ig * BLUES + ib
    if palette.delta(palette.inflate(cubeByte, 8), value) < entryDelta then
      result = cubeByte
    end
  end

  -- Keep each cache small; a theme rebuild clears them anyway.
  if (cached[depth] or 0) >= 2048 then
    lookup[depth] = {}
    cache = lookup[depth]
    cached[depth] = 0
  end
  cache[value] = result
  cached[depth] = (cached[depth] or 0) + 1
  return result
end

palette.nearest = palette.deflate

-- What to hand the GPU for a quantised byte: palette indexes stay indexes
-- (0-15), anything above uses the RGB the cube entry inflates to. Black is
-- returned as the palette black index so it is never confused with index 0.
function palette.value(index, depth)
  index = math.floor(index or 0) % palette.ENTRIES
  if index < palette.MUTABLE then
    return index
  end
  local rgb = palette.inflate(index, 8)
  if rgb == 0 then
    return 15
  end
  return rgb
end

-- `alpha` lookup: 0-255 integer to 0..1 weight, precomputed once (D4).
palette.LEVELS = {}
for step = 0, 255 do
  palette.LEVELS[step] = step / 255
end

function palette.level(alpha)
  alpha = math.floor(alpha or 0)
  if alpha < 0 then
    alpha = 0
  elseif alpha > 255 then
    alpha = 255
  end
  return palette.LEVELS[alpha]
end

-- Blend two RGB values. `weight` 0..1: 0 returns a, 1 returns b.
function palette.mix(a, b, weight)
  weight = tonumber(weight) or 0
  if weight <= 0 then
    return a
  end
  if weight >= 1 then
    return b
  end
  local ar, ag, ab = palette.unpack(a)
  local br, bg, bb = palette.unpack(b)
  return palette.rgb(
    ar + (br - ar) * weight,
    ag + (bg - ag) * weight,
    ab + (bb - ab) * weight
  )
end

-- Blend two screen bytes and return the byte the GPU would store.
function palette.mixIndex(from, to, weight, depth)
  depth = depth or palette.DEPTH
  if from == to or weight <= 0 then
    return from
  end
  return palette.deflate(
    palette.mix(palette.inflate(from, depth), palette.inflate(to, depth), weight),
    depth
  )
end

-- Move a byte towards another one by `alpha` (0-255), for panel shading.
function palette.shade(from, to, alpha, depth)
  return palette.mixIndex(from, to, palette.level(alpha), depth)
end

return palette
