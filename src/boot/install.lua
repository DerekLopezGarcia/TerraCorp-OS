-- Slave node installer entry.
--
-- init.lua runs this instead of the kernel when the boot volume carries
-- /installer.lua. It loads the filesystem and installer modules from the floppy
-- itself, lists every filesystem the computer can install to, lets the operator
-- choose one when there is a screen (or picks the best fit headless), asks before
-- it replaces an existing node, copies the runtime, sets the boot address and
-- reboots. The floppy is only read, so the same floppy commissions every node.
--
-- It runs in the minimal BIOS environment: no OpenOS, no kernel, no `require`.

local install = {}

local COLORS = { bg = 15, text = 0, dim = 8, accent = 9, warn = 4, danger = 14 }
local MENU_SECONDS = 30

local function invoke(env, address, method, ...)
  local result = table.pack(pcall(env.component.invoke, address, method, ...))
  if not result[1] then
    return nil, tostring(result[2])
  end
  return table.unpack(result, 2, result.n)
end

--- The global environment a payload module may see. `tc.vfs` and `tc.installer`
-- are dependency-free: they use only these and never touch the world.
local function moduleEnv()
  return {
    assert = assert,
    error = error,
    ipairs = ipairs,
    pairs = pairs,
    next = next,
    pcall = pcall,
    select = select,
    tostring = tostring,
    tonumber = tonumber,
    type = type,
    setmetatable = setmetatable,
    getmetatable = getmetatable,
    rawget = rawget,
    rawset = rawset,
    rawequal = rawequal,
    load = load,
    table = table,
    string = string,
    math = math,
  }
end

--- Read a module from the floppy and compile it. Returns the module value.
local function loadModule(env, path)
  local source, reason = env.read(path)
  if type(source) ~= "string" or source == "" then
    return nil, "could not read " .. path .. ": " .. tostring(reason)
  end
  local chunk, compileError = load(source, "=" .. path, "t", moduleEnv())
  if not chunk then
    return nil, "invalid Lua in " .. path .. ": " .. tostring(compileError)
  end
  local ok, module = pcall(chunk)
  if not ok then
    return nil, path .. " failed to load: " .. tostring(module)
  end
  return module
end

local function screen(env)
  if env.noScreen then
    return nil
  end
  local gpu = env.component.list("gpu")()
  local localScreen = env.component.list("screen")()
  if not gpu or not localScreen then
    env.noScreen = true
    return nil
  end
  invoke(env, gpu, "bind", localScreen)
  local width, height = invoke(env, gpu, "getResolution")
  if type(width) ~= "number" or type(height) ~= "number" then
    env.noScreen = true
    return nil
  end
  return { gpu = gpu, width = width, height = math.min(height, 12) }
end

local function draw(env, heading, lines, color)
  local view = screen(env)
  if not view then
    return
  end
  local gpu, width = view.gpu, view.width
  pcall(invoke, env, gpu, "setBackground", COLORS.bg, true)
  pcall(invoke, env, gpu, "setForeground", COLORS.text, true)
  pcall(invoke, env, gpu, "fill", 1, 1, width, view.height, " ")

  local function textAt(row, value, fg)
    pcall(invoke, env, gpu, "setForeground", fg or COLORS.text, true)
    pcall(invoke, env, gpu, "set", 2, row, tostring(value):sub(1, math.max(1, width - 3)))
  end

  textAt(1, "TERRACORP SLAVE NODE INSTALLER", COLORS.accent)
  textAt(2, env.version and ("TerraCorp OS " .. tostring(env.version)) or "TerraCorp OS", COLORS.dim)
  textAt(4, heading or "", color or COLORS.text)
  local row = 6
  for _, line in ipairs(lines or {}) do
    if row > view.height then
      break
    end
    textAt(row, line, COLORS.dim)
    row = row + 1
  end
end

--- Wait for a key. Returns a short name (`up`, `down`, `enter`, `escape`, or a
-- single lowercase character), or nil on timeout.
local function waitKey(env, seconds)
  if env.noScreen or type(env.computer.pullSignal) ~= "function" then
    return nil
  end
  local deadline = env.computer.uptime() + (seconds or MENU_SECONDS)
  while env.computer.uptime() < deadline do
    local pack = table.pack(pcall(env.computer.pullSignal, 0.5))
    if pack[1] and pack[2] == "key_down" then
      local char = tonumber(pack[3]) or 0
      local code = tonumber(pack[4]) or 0
      if code == 200 then
        return "up"
      elseif code == 208 then
        return "down"
      elseif code == 28 or char == 13 then
        return "enter"
      elseif code == 1 or char == 27 then
        return "escape"
      elseif char > 0 and char < 128 then
        local text = string.char(char):lower()
        if text:match("^[a-z0-9]$") then
          return text
        end
      end
    end
  end
  return nil
end

local function shortAddress(address)
  return tostring(address or "?"):sub(1, 8)
end

local function diskLabel(env, address)
  local label = invoke(env, address, "getLabel")
  if type(label) == "string" and label:match("%S") then
    return label:sub(1, 8)
  end
  return shortAddress(address):sub(1, 8)
end

--- Describe one filesystem as a possible install target. Read-only media and
-- filesystems that already hold a node stay visible, but only empty (or
-- resumable) disks with enough room are selected automatically.
local function describeTarget(env, address, bootAddress, vfsModule, installer, requiredKb)
  if address == bootAddress then
    return nil
  end

  local volume = env.component.proxy(address)
  local target = volume and vfsModule.new(volume)
  if not target then
    return {
      address = address,
      label = shortAddress(address),
      note = "not readable",
      rank = 8,
      allowed = false,
    }
  end

  local readOnly = invoke(env, address, "isReadOnly")
  local usedKb, totalKb = target.space()
  local freeKb
  if type(usedKb) == "number" and type(totalKb) == "number" then
    freeKb = math.max(0, totalKb - usedKb)
  end

  local allowed, state = installer.checkTarget(target)
  local note, rank, tooSmall
  if readOnly == true then
    note, rank, allowed = "read-only", 8, false
  elseif not allowed then
    if state == "installed" then
      note, rank = "has a node", 6
    else
      note, rank = tostring(state or "cannot install"), 8
    end
  elseif state == "incomplete" then
    note, rank = "resume", 1
  elseif not freeKb then
    note, rank = "size unknown", 7
  elseif freeKb < requiredKb then
    note, rank, tooSmall = string.format("needs %d KB", requiredKb), 5, true
  else
    note, rank = "empty", 2
  end

  return {
    address = address,
    label = diskLabel(env, address),
    vfs = target,
    usedKb = usedKb,
    totalKb = totalKb,
    freeKb = freeKb,
    allowed = allowed,
    state = state,
    readOnly = readOnly == true,
    tooSmall = tooSmall,
    note = note,
    rank = rank,
  }
end

local function listTargets(env, bootAddress, vfsModule, installer, requiredKb)
  local targets = {}
  for address in env.component.list("filesystem") do
    local target = describeTarget(env, address, bootAddress, vfsModule, installer, requiredKb)
    if target then
      targets[#targets + 1] = target
    end
  end
  table.sort(targets, function(left, right)
    return left.address < right.address
  end)
  return targets
end

local function bestTarget(targets)
  local best
  for _, target in ipairs(targets) do
    if target.rank <= 2 then
      if not best or target.rank < best.rank
        or (target.rank == best.rank and (target.freeKb or 0) > (best.freeKb or 0)) then
        best = target
      end
    end
  end
  return best
end

local function targetLine(target, index, selected)
  local capacity
  if type(target.freeKb) == "number" and type(target.totalKb) == "number" then
    capacity = string.format("%d/%d", math.floor(target.freeKb), math.floor(target.totalKb))
  else
    capacity = "size ?"
  end
  return string.format("%s %d %-8s %s %8s  %s", selected and ">" or " ", index,
    target.label, shortAddress(target.address), capacity, target.note)
end

local function drawTargets(env, targets, index)
  local view = screen(env)
  local visible = math.max(1, (view and view.height or 12) - 7)
  local first = math.max(1, math.min(index - math.floor(visible / 2), math.max(1, #targets - visible + 1)))
  local lines = {}
  for i = first, math.min(#targets, first + visible - 1) do
    lines[#lines + 1] = targetLine(targets[i], i, i == index)
  end
  lines[#lines + 1] = string.format("%d/%d  ↑↓ choose · Enter · Esc", index, #targets)
  draw(env, "Choose the install disk", lines, COLORS.accent)
end

--- Let the operator choose. With no screen (or one target) the best empty disk
-- is used; with a screen every filesystem is listed with its free space and
-- state, so a full or wrong disk is never picked silently.
local function chooseTarget(env, targets)
  if #targets == 0 then
    return nil, "No writable hard disk was found."
  end

  local best = bestTarget(targets)
  local index = 1
  if best then
    for i, target in ipairs(targets) do
      if target == best then
        index = i
        break
      end
    end
  end

  if #targets == 1 then
    return targets[1]
  end
  if not screen(env) then
    if best then
      return best
    end
    return nil, "No disk has enough free space; connect a screen to choose one."
  end

  while true do
    drawTargets(env, targets, index)
    local key = waitKey(env, math.huge)
    if not key then
      return nil, "The screen stopped responding; connect one and retry."
    elseif key == "up" then
      index = index > 1 and index - 1 or #targets
    elseif key == "down" then
      index = index < #targets and index + 1 or 1
    elseif key and key:match("^[1-9]$") then
      local wanted = tonumber(key)
      if targets[wanted] then
        index = wanted
      end
    elseif key == "escape" or key == "q" then
      return nil, "Install cancelled."
    elseif key == "enter" then
      local target = targets[index]
      if target.readOnly or (not target.allowed and target.state ~= "installed") then
        draw(env, "This disk cannot take the install", {
          target.note,
          "Press any key to choose another disk.",
        }, COLORS.warn)
        waitKey(env, 10)
      elseif target.tooSmall then
        draw(env, "This disk is too small", {
          target.note,
          "Press any key to choose another disk.",
        }, COLORS.warn)
        waitKey(env, 10)
      else
        return target
      end
    end
  end
end

function install.run(env)
  env = env or {}
  local component, computer = env.component, env.computer
  if not component or not computer or not env.address then
    return false
  end

  local bootAddress = env.address
  local versionModule = loadModule(env, "/lib/tc/version.lua")
  if type(versionModule) == "table" and versionModule.version then
    env.version = versionModule.version
  end

  local vfsModule, vfsReason = loadModule(env, "/lib/tc/vfs.lua")
  if type(vfsModule) ~= "table" then
    draw(env, "Broken installer", { tostring(vfsReason) }, COLORS.danger)
    return false
  end
  local installer, installerReason = loadModule(env, "/lib/tc/installer.lua")
  if type(installer) ~= "table" then
    draw(env, "Broken installer", { tostring(installerReason) }, COLORS.danger)
    return false
  end

  local volume = component.proxy(bootAddress)
  if not volume then
    draw(env, "No installer", { "The installer medium is not responding." }, COLORS.danger)
    return false
  end
  local floppy = vfsModule.new(volume)
  if not floppy then
    draw(env, "No installer", { "The installer medium is not readable." }, COLORS.danger)
    return false
  end

  local entries, imageBytes = installer.collect(floppy)
  if not entries then
    draw(env, "Broken installer", { tostring(imageBytes) }, COLORS.danger)
    return false
  end

  local requiredKb = math.ceil((imageBytes + installer.margin) / 1024)
  local targets = listTargets(env, bootAddress, vfsModule, installer, requiredKb)
  local targetInfo, targetReason = chooseTarget(env, targets)
  if not targetInfo then
    draw(env, "No target disk", {
      tostring(targetReason or "No writable hard disk was found."),
      #targets == 0 and "Add a hard disk and power the computer on again."
        or "Connect a screen to choose a disk, then power the computer on again.",
    }, COLORS.danger)
    return false
  end

  local targetAddress = targetInfo.address
  local target = targetInfo.vfs
  local allowed, state = installer.checkTarget(target)
  local force = false
  if allowed then
    draw(env, "Installing", {
      "Disk " .. tostring(targetAddress):sub(1, 8) .. (state == "incomplete" and " (resuming)" or ""),
      "Copying the runtime. Do not power off.",
    }, COLORS.accent)
  elseif state == "installed" then
    draw(env, "This computer already has a node", {
      "Disk " .. tostring(targetAddress):sub(1, 8) .. " holds a TerraCorp runtime.",
      "R  reinstall the OS and keep /etc and /var",
      "C  cancel and leave it untouched",
      "Cancelling in " .. tostring(MENU_SECONDS) .. " s.",
    }, COLORS.warn)
    local key = waitKey(env, MENU_SECONDS)
    if key ~= "r" then
      draw(env, "Cancelled", {
        "Nothing was written. Remove the installer medium.",
      }, COLORS.text)
      return false
    end
    force = true
    draw(env, "Reinstalling", {
      "Disk " .. tostring(targetAddress):sub(1, 8),
      "Replacing the runtime, keeping /etc and /var.",
    }, COLORS.accent)
  else
    draw(env, "Cannot install", { tostring(state) }, COLORS.danger)
    return false
  end

  -- The image may already carry the node configuration prepared on the floppy.
  -- Without one, the installer writes a default and the node names itself from
  -- what its line produces.
  local configText = nil
  if not floppy.exists(installer.configPath) then
    configText = installer.configText({ name = "", master = "" })
  end

  local result, reason = installer.install(target, floppy, {
    version = env.version,
    force = force,
    configText = configText,
    entries = entries,
    total = imageBytes,
  })
  if not result then
    draw(env, "Install failed", {
      tostring(reason),
      "Nothing was booted; the medium can be retried.",
    }, COLORS.danger)
    return false
  end

  -- The boot address moves to the system disk only after a complete copy, so an
  -- interrupted install boots this medium again instead of a half-written disk.
  if type(computer.setBootAddress) ~= "function" then
    draw(env, "Set the boot address by hand", {
      string.format("%d files, %d KB copied to %s.", result.files, math.floor(result.bytes / 1024),
        tostring(targetAddress):sub(1, 8)),
      "This BIOS cannot set a boot address.",
      "Set it to that disk once, then remove the medium.",
    }, COLORS.warn)
    return false
  end

  local setOk, setReason = pcall(computer.setBootAddress, targetAddress)
  if not setOk then
    draw(env, "Boot address refused", {
      tostring(setReason),
      "The runtime is on disk but this computer will not boot it yet.",
    }, COLORS.danger)
    return false
  end

  draw(env, "Installed", {
    string.format("%d files, %d KB.", result.files, math.floor(result.bytes / 1024)),
    "Remove the installer medium, then boot.",
  }, COLORS.accent)
  if type(computer.shutdown) == "function" then
    pcall(computer.shutdown, true)
  end
  return true
end

install.listTargets = listTargets
install.chooseTarget = chooseTarget

return install
