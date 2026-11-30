-- Decorations composed over the framebuffer: shadows, thin frames and alpha
-- panels.
--
-- Everything here works on the cell grid at any colour depth. At depth 8 the
-- blends land on the fixed cube, so the shadow and panel edges get intermediate
-- tones; at depth 4 they fall back to the nearest of the 16 entries. Nothing in
-- this module measures text, so a frame drawn around a window never changes the
-- cells an app can draw on.

local compose = {}

local function clamp(value, low, high)
  if value < low then
    return low
  end
  if value > high then
    return high
  end
  return value
end

-- One-cell drop shadow: right column and bottom row. The bottom row runs one
-- cell past the frame so its last cell is the corner. Cells outside the screen
-- are clipped by gfx.
function compose.shadow(gfx, x, y, width, height, color, alpha)
  if width < 2 or height < 2 then
    return 0
  end
  color = color or 15
  alpha = alpha or 150
  local written = 0
  written = written + gfx:blendRect(x + width, y + 1, 1, height - 1, color, alpha)
  written = written + gfx:blendRect(x + 1, y + height, width, 1, color, alpha)
  return written
end

-- Thin frame. The horizontal edges use the half-cell blocks (upper half and
-- lower half), so they read as one-pixel lines instead of full cells; the
-- corner cells use quadrants to join them. `x, y, width, height` is the whole
-- window, including the title row at `y`, which the caller fills.
function compose.frame(gfx, x, y, width, height, opts)
  opts = opts or {}
  local glyphs = opts.glyphs
  local line = opts.line
  local bg = opts.bg

  if width < 4 or height < 3 then
    return 0
  end

  if opts.shadow ~= false then
    compose.shadow(gfx, x, y, width, height, opts.shadowColor, opts.shadowAlpha)
  end

  local top = y + 1
  local bottom = y + height - 1
  local inner = width - 2

  -- Clear the frame's own area first: the previous frame may have left glyphs
  -- behind a window that shrank, and every cell inside the frame belongs to it.
  gfx:fill(x, top, width, height - 1, " ", line, bg)

  gfx:put(x, top, glyphs.qtl, line, bg)
  gfx:put(x + 1, top, string.rep(glyphs.top, inner), line, bg)
  gfx:put(x + width - 1, top, glyphs.qtr, line, bg)

  for row = top + 1, bottom - 1 do
    gfx:put(x, row, glyphs.v, line, bg)
    gfx:put(x + width - 1, row, glyphs.v, line, bg)
  end

  gfx:put(x, bottom, glyphs.qbl, line, bg)
  gfx:put(x + 1, bottom, string.rep(glyphs.bottom, inner), line, bg)
  gfx:put(x + width - 1, bottom, glyphs.qbr, line, bg)
  return inner
end

-- Fill a rectangle with `color` blended over whatever is already there. The
-- glyphs and foreground colours survive, so text drawn before the panel keeps
-- its shape and text drawn after it sits on the blended background.
function compose.panel(gfx, x, y, width, height, color, alpha)
  return gfx:blendRect(x, y, width, height, color or 15, alpha or 200)
end

-- A one-pixel horizontal rule inside a panel.
function compose.rule(gfx, x, y, width, glyph, fg, bg)
  if width < 1 then
    return 0
  end
  return gfx:put(x, y, string.rep(glyph or "─", clamp(width, 0, 4096)), fg, bg)
end

-- A hardware-safe corner count: how many cells a frame needs before the
-- half-cell edges are worth the two glyphs. Kept here so the UI and the tests
-- agree on the threshold.
compose.MIN_WIDTH = 12
compose.MIN_HEIGHT = 6

return compose
