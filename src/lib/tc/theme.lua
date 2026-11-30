-- Palette, semantic colors, and glyphs.
--
-- OpenComputers has a 16-color palette, so themes map semantic tokens such as
-- "panel", "accent", and "danger" to palette indexes.

local theme = {}

-- OpenComputers palette indexes (the 16 Minecraft colors).
local PALETTE = {
  white = 0,
  orange = 1,
  magenta = 2,
  lightblue = 3,
  yellow = 4,
  lime = 5,
  pink = 6,
  gray = 7,
  lightgray = 8,
  cyan = 9,
  purple = 10,
  blue = 11,
  brown = 12,
  green = 13,
  red = 14,
  black = 15,
}

theme.palette = PALETTE

-- Classic OpenComputers palette (indexes 0-15). Tier 3 screens start with an
-- editable grayscale palette, so the OS initializes it before drawing. The
-- live ramp comes from theme.ramp (see theme.build); this table stays as the
-- reference the OS falls back to and as the classic colors for tests.
theme.paletteRGB = {
  [0] = 0xF0F0F0, -- white
  [1] = 0xF2B233, -- orange
  [2] = 0xE57FD8, -- magenta
  [3] = 0x99B2F2, -- lightblue
  [4] = 0xDEDE6C, -- yellow
  [5] = 0x7FCC19, -- lime
  [6] = 0xF2B2CC, -- pink
  [7] = 0x4C4C4C, -- gray
  [8] = 0x999999, -- lightgray
  [9] = 0x4C99B2, -- cyan
  [10] = 0xB266E5, -- purple
  [11] = 0x3366CC, -- blue
  [12] = 0x7F664C, -- brown
  [13] = 0x57A64E, -- green
  [14] = 0xCC4C4C, -- red
  [15] = 0x111111, -- black
}

-- The 16 mutable entries are the theme's ramp: the roles above keep their
-- hue, and the neutral entries are tinted toward the accent so every accent
-- changes the whole surface instead of one border. The values are tuned for a
-- dark desktop: the panel is a slate rather than mid gray and the text stays
-- bright enough to keep a comfortable contrast on both the panel and the
-- background.
local RAMP = {
  [0] = 0xF2F4F6, -- text
  [1] = 0xE8963C, -- orange
  [2] = 0xC77BD0, -- magenta
  [3] = 0x7FA6E8, -- lightblue
  [4] = 0xE8D06A, -- yellow
  [5] = 0x7BC96F, -- lime
  [6] = 0xE08BA8, -- pink
  [7] = 0x3A4048, -- panel
  [8] = 0xA8B0BA, -- dim and lines
  [9] = 0x4FB3C8, -- cyan
  [10] = 0xA98BE0, -- purple
  [11] = 0x5C7FD6, -- blue
  [12] = 0x8A6A4A, -- brown
  [13] = 0x5E9E5A, -- green
  [14] = 0xD9564F, -- red
  [15] = 0x0E1114, -- background
}

local ACCENT_RGB = {
  cyan = 0x4FB3C8,
  orange = 0xE8963C,
  lime = 0x7BC96F,
  lightblue = 0x7FA6E8,
  yellow = 0xE8D06A,
  purple = 0xA98BE0,
}

theme.accentRGB = ACCENT_RGB

-- How far each neutral entry leans toward the accent.
local TINT = {
  [0] = 0.06,
  [7] = 0.10,
  [8] = 0.06,
  [15] = 0.06,
}

local function mixRGB(a, b, weight)
  local ar, ag, ab = math.floor(a / 65536) % 256, math.floor(a / 256) % 256, a % 256
  local br, bg, bb = math.floor(b / 65536) % 256, math.floor(b / 256) % 256, b % 256
  local function channel(from, to)
    return math.floor(from + (to - from) * weight + 0.5)
  end
  return channel(ar, br) * 65536 + channel(ag, bg) * 256 + channel(ab, bb)
end

theme.mixRGB = mixRGB

-- theme.ramp(accentName) returns the 16 entries, 1-based for palette.install.
function theme.ramp(accentName)
  local accent = ACCENT_RGB[accentName] or ACCENT_RGB.cyan
  local ramp = {}
  for index = 0, 15 do
    local value = RAMP[index]
    if TINT[index] then
      value = mixRGB(value, accent, TINT[index])
    end
    ramp[index + 1] = value
  end
  local slot = theme.accents[accentName] or PALETTE.cyan
  ramp[slot + 1] = accent
  return ramp
end

theme.accents = {
  cyan = PALETTE.cyan,
  orange = PALETTE.orange,
  lime = PALETTE.lime,
  lightblue = PALETTE.lightblue,
  yellow = PALETTE.yellow,
  purple = PALETTE.purple,
}

local GLYPHS = {
  unicode = {
    h = "─",
    v = "│",
    tl = "┌",
    tr = "┐",
    bl = "└",
    br = "┘",
    ml = "├",
    mr = "┤",
    top = "▀",
    bottom = "▄",
    qtl = "▛",
    qtr = "▜",
    qbl = "▙",
    qbr = "▟",
    block = "█",
    shade = "░",
    bar = "▓",
    bullet = "•",
    arrow = "►",
    mark = "■",
    close = "×",
    dash = "—",
  },
  ascii = {
    h = "-",
    v = "|",
    tl = "+",
    tr = "+",
    bl = "+",
    br = "+",
    ml = "+",
    mr = "+",
    top = "-",
    bottom = "-",
    qtl = "+",
    qtr = "+",
    qbl = "+",
    qbr = "+",
    block = "#",
    shade = ":",
    bar = "=",
    bullet = "*",
    arrow = ">",
    mark = "#",
    close = "x",
    dash = "-",
  },
}

theme.glyphs = GLYPHS

function theme.build(config)
  local accentName = config.get("accent")
  local accent = theme.accents[accentName] or PALETTE.cyan
  local charset = config.get("charset")

  return {
    name = accentName,
    accent = accent,
    glyphs = GLYPHS[charset] or GLYPHS.unicode,
    ramp = theme.ramp(accentName),
    colors = {
      bg = PALETTE.black,
      panel = PALETTE.gray,
      deep = PALETTE.black,
      text = PALETTE.white,
      dim = PALETTE.lightgray,
      line = PALETTE.lightgray,
      accent = accent,
      onAccent = PALETTE.black,
      ok = PALETTE.lime,
      warn = PALETTE.yellow,
      danger = PALETTE.red,
      onDanger = PALETTE.black,
      selected = accent,
      onSelected = PALETTE.black,
    },
  }
end

return theme
