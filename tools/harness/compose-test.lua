-- Compositor checks: shadows, thin frames, alpha panels and text that keeps
-- the background it is drawn on. Loaded by tools/harness/test-compose.js with
-- FILES holding the module sources.
--
-- The gfx module is exercised against a fake GPU so the cell buffers can be
-- inspected directly; the flush encoding (palette index versus RGB) is checked
-- from the calls the fake GPU receives.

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
-- Fake GPU
-- ---------------------------------------------------------------------------

local function fakeGpu(maxDepth, current)
  local state = {
    width = 40,
    height = 16,
    depth = current or maxDepth,
    sets = 0,
    paletteWrites = 0,
    colors = {},
  }

  local gpu = {}

  function gpu.getResolution()
    return state.width, state.height
  end

  function gpu.maxResolution()
    return 160, 50
  end

  function gpu.setResolution(width, height)
    state.width, state.height = width, height
    return true
  end

  function gpu.maxDepth()
    return maxDepth
  end

  function gpu.getDepth()
    return state.depth
  end

  function gpu.setDepth(value)
    local old = state.depth
    state.depth = value
    return old
  end

  function gpu.setPaletteColor(index, color)
    assert(index >= 0 and index <= 15, "palette index out of range: " .. tostring(index))
    state.colors[index] = color
    state.paletteWrites = state.paletteWrites + 1
    return true
  end

  function gpu.getPaletteColor(index)
    return state.colors[index]
  end

  function gpu.setBackground(value, isPalette)
    state.colors_sent = state.colors_sent or {}
    table.insert(state.colors_sent, { kind = "background", value = value, isPalette = isPalette })
    return true
  end

  function gpu.setForeground(value, isPalette)
    state.colors_sent = state.colors_sent or {}
    table.insert(state.colors_sent, { kind = "foreground", value = value, isPalette = isPalette })
    return true
  end

  function gpu.set(x, y, value)
    state.sets = state.sets + 1
    return true
  end

  function gpu.fill(x, y, width, height, character)
    state.sets = state.sets + 1
    return true
  end

  function gpu.getBackground()
    return 15, true
  end

  function gpu.getForeground()
    return 0, true
  end

  return gpu, state
end

local function newGfx(maxDepth)
  local gpu, state = fakeGpu(maxDepth)
  rawset(_G, "component", { proxy = function(address) return gpu end })
  local gfx = loadModule("gfx")
  local screen = gfx.new("gpu-test", styles.ramp)
  return screen, state
end

-- ---------------------------------------------------------------------------
-- Cell helpers
-- ---------------------------------------------------------------------------

local function index(gfx, x, y)
  return (y - 1) * gfx.w + x
end

local function cell(gfx, x, y)
  local at = index(gfx, x, y)
  return gfx.ch[at], gfx.fg[at], gfx.bg[at]
end

local function snapshot(gfx)
  local copy = { ch = {}, fg = {}, bg = {} }
  for at = 1, gfx.w * gfx.h do
    copy.ch[at] = gfx.ch[at]
    copy.fg[at] = gfx.fg[at]
    copy.bg[at] = gfx.bg[at]
  end
  return copy
end

local function changed(before, after)
  local cells = {}
  for at = 1, #after.ch do
    if before.ch[at] ~= after.ch[at] or before.fg[at] ~= after.fg[at] or before.bg[at] ~= after.bg[at] then
      table.insert(cells, at)
    end
  end
  return cells
end

local function contains(list, value)
  for _, item in ipairs(list) do
    if item == value then
      return true
    end
  end
  return false
end

local compose = loadModule("compose")
local ascii = theme.build({
  get = function(key)
    if key == "accent" then
      return "orange"
    end
    return "ascii"
  end,
})

-- ---------------------------------------------------------------------------
-- Shadow
-- ---------------------------------------------------------------------------

do
  local gfx = newGfx(8)
  local before = snapshot(gfx)
  local written = compose.shadow(gfx, 3, 3, 10, 6, styles.colors.line, 96)
  local after = snapshot(gfx)
  check(written == 15, "shadow writes the right column and the bottom row (got " .. tostring(written) .. ")")
  local shadowCells = #changed(before, after)
  check(shadowCells == 15, "shadow touches exactly those cells (got " .. shadowCells .. ")")
  for row = 4, 8 do
    check(contains(changed(before, after), index(gfx, 13, row)), "shadow has a cell at 13," .. row)
  end
  for column = 4, 13 do
    check(contains(changed(before, after), index(gfx, column, 9)), "shadow has a cell at " .. column .. ",9")
  end
  check(cell(gfx, 1, 1) == " ", "shadow leaves the top-left cell alone")

  -- Fully off-screen on the right and bottom: clipped, no error.
  local edge = newGfx(8)
  local edgeBefore = snapshot(edge)
  local ok, edgeWritten = pcall(compose.shadow, edge, 36, 13, 10, 8, styles.colors.line, 96)
  check(ok, "shadow outside the screen does not raise")
  check(edgeWritten == 0, "shadow fully outside the screen writes nothing")
  for _, at in ipairs(changed(edgeBefore, snapshot(edge))) do
    local x = (at - 1) % edge.w + 1
    local y = math.floor((at - 1) / edge.w) + 1
    check(x >= 1 and x <= edge.w and y >= 1 and y <= edge.h, "shadow stays inside the screen")
  end
end

-- ---------------------------------------------------------------------------
-- Frame
-- ---------------------------------------------------------------------------

do
  local gfx = newGfx(8)
  gfx:put(5, 2, "T")
  local before = snapshot(gfx)
  local inner = compose.frame(gfx, 5, 2, 12, 6, {
    glyphs = styles.glyphs,
    line = styles.colors.accent,
    bg = styles.colors.deep,
    shadow = false,
  })
  local after = snapshot(gfx)
  check(inner == 10, "frame reports the width between the corners")
  check(select(1, cell(gfx, 5, 3)) == styles.glyphs.qtl, "frame puts a left corner on the top edge")
  check(select(1, cell(gfx, 16, 3)) == styles.glyphs.qtr, "frame puts a right corner on the top edge")
  check(select(1, cell(gfx, 5, 7)) == styles.glyphs.qbl, "frame puts a left corner on the bottom edge")
  check(select(1, cell(gfx, 16, 7)) == styles.glyphs.qbr, "frame puts a right corner on the bottom edge")
  check(select(1, cell(gfx, 6, 3)) == styles.glyphs.top, "frame uses the half-block top")
  check(select(1, cell(gfx, 6, 7)) == styles.glyphs.bottom, "frame uses the half-block bottom")
  check(select(1, cell(gfx, 5, 5)) == styles.glyphs.v, "frame draws a left side")
  check(select(1, cell(gfx, 16, 5)) == styles.glyphs.v, "frame draws a right side")
  check(select(1, cell(gfx, 6, 5)) == " ", "frame clears the interior")
  check(select(1, cell(gfx, 5, 2)) == "T", "frame leaves the title row alone")

  -- Nothing outside the rect changed.
  for _, at in ipairs(changed(before, after)) do
    local x = (at - 1) % gfx.w + 1
    local y = math.floor((at - 1) / gfx.w) + 1
    check(x >= 5 and x <= 16 and y >= 3 and y <= 7, "frame writes only inside its rect")
  end

  -- Shadow cells appear outside the rect when not disabled.
  local shaded = newGfx(8)
  local shadedBefore = snapshot(shaded)
  compose.frame(shaded, 5, 2, 12, 6, {
    glyphs = styles.glyphs,
    line = styles.colors.line,
    bg = styles.colors.deep,
    shadowColor = styles.colors.line,
    shadowAlpha = 96,
  })
  local shadedAfter = snapshot(shaded)
  check(contains(changed(shadedBefore, shadedAfter), index(shaded, 17, 8)), "frame paints a shadow corner")

  -- ASCII theme keeps square corners and straight lines.
  local plain = newGfx(8)
  compose.frame(plain, 5, 2, 12, 6, {
    glyphs = ascii.glyphs,
    line = ascii.colors.line,
    bg = ascii.colors.deep,
    shadow = false,
  })
  check(select(1, cell(plain, 5, 3)) == "+", "ASCII frame uses a square corner")
  check(select(1, cell(plain, 6, 3)) == "-", "ASCII frame uses a dash edge")
  check(select(1, cell(plain, 5, 4)) == "|", "ASCII frame uses a pipe side")

  -- Too small to frame: refused without touching the buffer.
  local tiny = newGfx(8)
  local tinyBefore = snapshot(tiny)
  local tinyWritten = compose.frame(tiny, 2, 2, 3, 8, { glyphs = styles.glyphs, line = 9, bg = 15 })
  check(tinyWritten == 0, "frame refuses a rect narrower than four cells")
  check(#changed(tinyBefore, snapshot(tiny)) == 0, "frame writes nothing when it refuses")
  check(compose.MIN_WIDTH == 12 and compose.MIN_HEIGHT == 6, "compose declares its minimum frame size")
end

-- ---------------------------------------------------------------------------
-- Panel and text over it
-- ---------------------------------------------------------------------------

do
  local gfx = newGfx(8)
  gfx:fill(3, 3, 4, 2, "x", 0, 15)
  local written = compose.panel(gfx, 3, 3, 4, 2, styles.colors.accent, 210)
  check(written == 8, "panel covers every cell in its rect (got " .. tostring(written) .. ")")
  local glyph, foreground, background = cell(gfx, 3, 3)
  check(glyph == "x", "panel keeps the glyph underneath")
  check(foreground == 0, "panel keeps the foreground underneath")
  local expected = palette.value(palette.deflate(
    palette.mix(palette.inflate(15, 8), palette.inflate(styles.colors.accent, 8), palette.level(210)),
    8
  ), 8)
  check(background == expected, "panel blends the background toward the panel color")

  local depth4 = newGfx(4)
  depth4:fill(3, 3, 4, 2, "y", 0, 15)
  compose.panel(depth4, 3, 3, 4, 2, styles.colors.accent, 210)
  local _, _, four = cell(depth4, 3, 3)
  check(four >= 0 and four <= 15, "panel stays on the 16 entries at depth 4")

  -- putText keeps the background of each cell.
  local textGfx = newGfx(8)
  textGfx:fill(10, 10, 3, 1, ".", 0, 5)
  local used = textGfx:putText(10, 10, "AB", 7)
  local first, firstFg, firstBg = cell(textGfx, 10, 10)
  check(used == 2, "putText writes its glyphs (got " .. tostring(used) .. ")")
  check(first == "A" and firstFg == 7 and firstBg == 5, "putText keeps the cell background")

  -- Clipping on both sides, like put.
  local clipped = newGfx(8)
  clipped:putText(0, 4, "AB", 2)
  check(select(1, cell(clipped, 1, 4)) == "B", "putText clips on the left")
  clipped:putText(40, 4, "AB", 2)
  check(select(1, cell(clipped, 40, 4)) == "A", "putText keeps the last column")
  check(select(1, cell(clipped, 39, 4)) == " ", "putText does not spill back over earlier columns")
end

-- ---------------------------------------------------------------------------
-- Flush encoding
-- ---------------------------------------------------------------------------

do
  local gfx, state = newGfx(8)
  compose.frame(gfx, 5, 2, 12, 6, { glyphs = styles.glyphs, line = styles.colors.accent, bg = styles.colors.deep })
  compose.panel(gfx, 5, 2, 12, 1, styles.colors.accent, 210)
  gfx:flush()

  local direct = 0
  local paletteCalls = 0
  for _, call in ipairs(state.colors_sent or {}) do
    if call.value < 16 then
      paletteCalls = paletteCalls + 1
      check(call.isPalette == true, "a palette index is sent with the palette flag set")
    else
      direct = direct + 1
      check(not call.isPalette, "a cube tone is sent as direct RGB")
    end
  end
  check(paletteCalls > 0, "the frame sends palette indexes")
  check(direct > 0, "the depth-8 blend sends at least one cube tone")
  check(state.paletteWrites == 16, "gfx writes the 16 palette entries")

  local legacy, legacyState = newGfx(4)
  compose.frame(legacy, 5, 2, 12, 6, { glyphs = styles.glyphs, line = styles.colors.accent, bg = styles.colors.deep })
  compose.panel(legacy, 5, 2, 12, 1, styles.colors.accent, 210)
  legacy:flush()
  for _, call in ipairs(legacyState.colors_sent or {}) do
    check(call.value >= 0 and call.value <= 15, "a depth-4 flush stays on the 16 entries")
    check(call.isPalette == true, "a depth-4 flush always uses palette indexes")
  end
end

-- ---------------------------------------------------------------------------
-- Summary
-- ---------------------------------------------------------------------------

if errors == 0 then
  print(string.format("compose: %d checks, 0 failures", checks))
else
  print(string.format("compose: %d checks, %d failures", checks, errors))
end

rawset(_G, "TC_ERRORS", errors)
rawset(_G, "TC_CHECKS", checks)
