-- Unit checks for tc.anim: easing, transition progress, the animated-frame gate
-- and the adaptive frame budget. Runs through test-anim.js (fengari).
--
-- The module is pure arithmetic on times supplied by the kernel, so these
-- checks need no GPU, filesystem or event loop.

local FILES = _G.FILES or {}
local checks = 0
local failures = 0

local function check(condition, message)
  checks = checks + 1
  if not condition then
    failures = failures + 1
    print("FAIL: " .. message)
  end
end

local function near(a, b, epsilon)
  return math.abs(a - b) <= (epsilon or 1e-9)
end

local modules = {}
local function loadModule(name)
  -- `require("tc.anim")` maps onto FILES["anim"].
  local key = name:match("^tc%.(.+)$") or name
  if modules[key] then
    return modules[key]
  end
  local body = FILES[key]
  if not body then
    error("missing module source: " .. name)
  end
  local env = setmetatable({}, { __index = _G })
  env.require = function(id)
    return loadModule(id)
  end
  local chunk = assert(load(body, "=/" .. key:gsub("%.", "/") .. ".lua", "t", env))
  local value = chunk()
  modules[key] = value
  return value
end

local anim = loadModule("tc.anim")

-- Easing ---------------------------------------------------------------------

check(anim.linear(0) == 0 and anim.linear(1) == 1, "linear hits both ends")
check(anim.linear(-2) == 0 and anim.linear(3) == 1, "linear clamps its input")
check(near(anim.linear(0.25), 0.25), "linear is the identity")

check(near(anim.outCubic(0.5), 0.875), "outCubic decelerates: 0.5 -> 0.875")
check(anim.outCubic(0) == 0 and anim.outCubic(1) == 1, "outCubic hits both ends")
check(anim.outCubic(0.5) > anim.linear(0.5), "outCubic starts fast")

check(near(anim.inOutCubic(0.25), 0.0625), "inOutCubic is cubic on the first half")
check(near(anim.inOutCubic(0.75), 0.9375), "inOutCubic is cubic toward the end")
check(anim.inOutCubic(0.5) == 0.5, "inOutCubic is symmetric at the midpoint")

check(near(anim.inCubic(0.5), 0.125), "inCubic starts slow")

-- Monotonic on every step.
for _, easing in ipairs({ anim.linear, anim.outCubic, anim.inOutCubic, anim.inCubic }) do
  local previous = -1
  for step = 0, 20 do
    local value = easing(step / 20)
    check(value >= previous, "easing is monotonic")
    previous = value
  end
end

-- Progress -------------------------------------------------------------------

check(anim.progress(10, nil, 1) == 1, "a transition without a start is finished")
check(anim.progress(10, 10, 0) == 1, "a zero duration is finished at once")
check(anim.progress(9, 10, 1) == 0, "before the start the progress is zero")
check(anim.progress(11, 10, 1) == 1, "after the end the progress is one")
check(near(anim.progress(10.5, 10, 1, anim.linear), 0.5), "linear progress at the midpoint")
check(near(anim.progress(10.5, 10, 1), anim.outCubic(0.5)), "outCubic is the default easing")

-- Frame gate -----------------------------------------------------------------

check(anim.due(1, nil, 15), "the first animated frame is always due")
check(not anim.due(1.0, 0.95, 15), "a frame inside 1/15 s is not due")
check(anim.due(1.1, 0.95, 15), "a frame past 1/15 s is due")
check(anim.due(1.0, 0.9, 0), "a zero rate never blocks a frame")

-- Frame budget ---------------------------------------------------------------

local budget = anim.budget({ rate = 15, floor = 5, threshold = 0.03, limit = 3 })
check(budget.rate == 15 and not budget.dropped, "the budget starts at its target")
check(not budget:frame(0.05), "one slow frame does not drop the rate")
check(not budget:frame(0.05), "two slow frames do not drop the rate")
check(budget:frame(0.05), "three slow frames drop the rate once")
check(budget.rate == 7, "the rate halves: 15 -> 7")
check(not budget:frame(0.05), "a fourth slow frame does not drop again")
check(not budget:frame(0.01), "a fast frame resets the slow streak")

local floorBudget = anim.budget({ rate = 8, floor = 5 })
floorBudget:frame(0.1)
floorBudget:frame(0.1)
floorBudget:frame(0.1)
check(floorBudget.rate == 5, "the rate never drops below the floor")

local recover = anim.budget({ rate = 15 })
recover:frame(0.05)
recover:frame(0.05)
recover:frame(0.05)
check(recover.rate == 7, "recovery starts from the dropped rate")
check(not recover:recover(0.05), "a slow frame resets the quiet second")
for _ = 1, 98 do
  recover:recover(0.01)
end
check(not recover:recover(0.01), "recovery waits for a full quiet second")
check(recover:recover(0.01), "a full quiet second pays a hertz back")
check(recover.rate == 8, "recovery adds one hertz at a time")
check(not recover:recover(0.05), "a slow frame does not pay back")

local fast = anim.budget({ rate = 15 })
for _ = 1, 10 do
  fast:frame(0.005)
end
check(fast.rate == 15 and not fast.dropped, "fast frames keep the target rate")

if failures > 0 then
  print(string.format("anim: %d checks, %d failures", checks, failures))
  _G.TC_ERRORS = failures
else
  print(string.format("anim: %d checks, 0 failures", checks))
  _G.TC_ERRORS = 0
end
