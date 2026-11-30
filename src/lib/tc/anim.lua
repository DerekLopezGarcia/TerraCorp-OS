-- Motion helpers: easing, transition progress, the animated-frame gate and the
-- adaptive frame budget.
--
-- Time comes from `computer.uptime()` through the kernel, so nothing here reads
-- a clock. Durations are in seconds and progress values are clamped to 0..1,
-- which lets callers extrapolate freely without checking bounds.

local anim = {}

local function clamp(value, low, high)
  if value < low then
    return low
  end
  if value > high then
    return high
  end
  return value
end

function anim.linear(t)
  return clamp(t, 0, 1)
end

function anim.outCubic(t)
  t = clamp(t, 0, 1)
  local inverse = 1 - t
  return 1 - inverse * inverse * inverse
end

function anim.inOutCubic(t)
  t = clamp(t, 0, 1)
  if t < 0.5 then
    return 4 * t * t * t
  end
  local inverse = 2 - 2 * t
  return 1 - inverse * inverse * inverse / 2
end

function anim.inCubic(t)
  t = clamp(t, 0, 1)
  return t * t * t
end

-- Progress of a transition that started at `started` and lasts `duration`
-- seconds. Before the start it is 0, after the end it is 1, and a transition
-- without a start time is already finished.
function anim.progress(now, started, duration, easing)
  if not started then
    return 1
  end
  if not duration or duration <= 0 then
    return 1
  end
  local elapsed = (now - started) / duration
  if elapsed <= 0 then
    return 0
  end
  if elapsed >= 1 then
    return 1
  end
  return (easing or anim.outCubic)(elapsed)
end

-- True when an animated redraw is due. `last` is the time of the previous
-- animated frame; the first one is always due.
function anim.due(now, last, rate)
  if not last then
    return true
  end
  if not rate or rate <= 0 then
    return true
  end
  return now - last >= 1 / rate
end

-- Adaptive frame budget. Three animated frames in a row slower than
-- `threshold` seconds halve the rate once, down to `floor`; each quiet second
-- afterwards returns one hertz, up to `target`.
function anim.budget(opts)
  opts = opts or {}
  local self = {
    target = opts.rate or 15,
    rate = opts.rate or 15,
    floor = opts.floor or 5,
    threshold = opts.threshold or 0.03,
    limit = opts.limit or 3,
    slow = 0,
    dropped = false,
    quiet = 0,
  }

  function self:frame(duration, threshold)
    if duration and duration > (threshold or self.threshold) then
      self.slow = self.slow + 1
    else
      self.slow = 0
    end
    if not self.dropped and self.slow >= self.limit then
      self.dropped = true
      self.rate = math.max(self.floor, math.floor(self.rate / 2))
      return true
    end
    return false
  end

  -- Call once per rendered frame with the frame duration; a fast frame pays
  -- one hertz back once a full quiet second has accumulated.
  function self:recover(duration)
    if not self.dropped then
      return false
    end
    if duration and duration > self.threshold then
      self.quiet = 0
      return false
    end
    self.quiet = self.quiet + (duration or 0)
    if self.quiet < 1 then
      return false
    end
    self.quiet = 0
    if self.rate >= self.target then
      self.dropped = false
      self.rate = self.target
      return false
    end
    self.rate = math.min(self.target, self.rate + 1)
    return true
  end

  return self
end

return anim
