-- Screenshots for the manual (tools/make_manual.py --shots), headless: a
-- fresh field; a bark scattering the flock; the dog crouched, creeping up
-- on it; the flock driven in at the gate; all penned, the gate shut; the
-- title, with the best time; time up; then each hazard on its field (the
-- hiker at the gate, the wolf over a sheep it's caught, the crow landed
-- by the flock) and the storm,
-- with the rams. The scenes are set up in RAM (as
-- tools/emu/flocktest.lua and gametest.lua do), and the emulation is
-- deterministic, so they're always the same pictures. Snapshots are named
-- (field.png, bark.png ...) in -snapshot_directory; prints "done".
-- RAM: gstate $E8; asm/flock.asm's fl_xh $6020, fl_yh $6060, the
-- velocities $6080-$60FF, fl_al $6120, fl_in $6140, the dog (index 24)
-- $6038 / $6078, mins $6214, secs $6215; field $EB; asm/hazard.asm's
-- hz_st $6270 (3), hz_t $6273 (3).
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function shot(name) manager:machine().screens[":screen"]:snapshot(name .. ".png"); print("shot " .. name) end

-- sheep i at (x, y), still and calm
local function put(mm, i, x, y)
  mm:write_u8(0x6000 + i, 0); mm:write_u8(0x6020 + i, x)
  mm:write_u8(0x6040 + i, 0); mm:write_u8(0x6060 + i, y)
  for a = 0x6080, 0x60E0, 0x20 do mm:write_u8(a + i, 0) end
  if i < 24 then mm:write_u8(0x6120 + i, 0); mm:write_u8(0x6160 + i, 0); mm:write_u8(0x61C0 + i, 0) end  -- (calm: no alarm, stun or order)
end
local function dog(mm, x, y) put(mm, 24, x, y) end
-- the flock in a block (6 x 4, 7 pixels apart) from (x, y)
local function block(mm, x, y)
  for i = 0, 23 do put(mm, i, x + (i % 6) * 7, y + (i // 6) * 7) end
end
-- all 24 in the pen
local function pen(mm)
  for i = 0, 23 do put(mm, i, 104 + (i % 5) * 6, 64 + (i // 5) * 12) end
end
local function clock(mm, mins, secs) mm:write_u8(0x6214, mins); mm:write_u8(0x6215, secs) end
local function st(mm, k) return mm:read_u8(0x6270 + k) end
-- a new field (0-4), with Reset; hazard k called in (the others kept away)
local function start(mm, held, dt, fld, k)
  if dt == 1 then mm:write_u8(0xEB, fld) end
  if dt >= 2 and dt < 6 then held["Reset"] = true end
  -- (again for a while: a write in the middle of a long frame can be lost)
  if dt >= 20 and dt < 30 then
    for j = 0, 2 do if j ~= k then mm:write_u8(0x6273 + j, 250) elseif st(mm, j) == 0 then mm:write_u8(0x6273 + j, 0) end end
  end
end
local s = {}

local f, t0, si = 0, 0, 1
local steps = {
  function(dt, held, mm) -- fire, from the title: a fresh field
    if dt < 4 then held["P1 Button 1"] = true end
    if dt == 70 then shot("field") end
    return dt == 80
  end,
  function(dt, held, mm) -- the dog runs in from the right and barks
    if dt == 1 then block(mm, 34, 72); dog(mm, 96, 86) end
    if dt > 2 and dt < 40 then held["P1 Left"] = true end
    if dt >= 12 and dt < 16 then held["P1 Button 1"] = true end
    if dt == 34 then shot("bark") end
    return dt == 40
  end,
  function(dt, held, mm) -- crouched, it creeps up on a calm flock
    -- (once the last scene's bark is over)
    if dt == 40 then block(mm, 34, 72); dog(mm, 100, 92) end
    if dt > 42 and dt < 160 then held["P1 Left"] = true; held["P1 Button 2"] = true end
    if dt == 140 then shot("crouch") end
    return dt == 160
  end,
  function(dt, held, mm) -- the flock gathered in front of the gate, driven in
    if dt == 1 then block(mm, 40, 78); dog(mm, 8, 92) end
    if dt > 1 then
      -- behind the middle of those still out, and off its line to the
      -- gate's on the far side (tools/emu/flocktest.lua's drive)
      local sx, sy, n = 0, 0, 0
      for i = 0, 23 do
        if mm:read_u8(0x6140 + i) == 0 then sx = sx + mm:read_u8(0x6020 + i); sy = sy + mm:read_u8(0x6060 + i); n = n + 1 end
      end
      if n > 0 then
        sx, sy = sx / n, sy / n
        local wx, wy = math.min(sx - 22, 84), sy + (sy - 92)
        local px, py = mm:read_u8(0x6038), mm:read_u8(0x6078)
        if math.abs(wx - px) > 2 then held[wx > px and "P1 Right" or "P1 Left"] = true end
        if math.abs(wy - py) > 2 then held[wy > py and "P1 Down" or "P1 Up"] = true end
        -- (and a bark a second, once in place: the order to go)
        if math.abs(wx - px) <= 6 and math.abs(wy - py) <= 6 and dt > (s.lastb or 0) + 60 then s.lastb = dt end
        if s.lastb and dt < s.lastb + 3 then held["P1 Button 1"] = true end
      end
    end
    -- (most in, the last few at the gate)
    if mm:read_u8(0x6210) >= 18 or dt == 330 then shot("drive"); s = {}; return true end
  end,
  function(dt, held, mm) -- a fresh field (Reset), then all penned at 1:47: the gate shuts
    if dt >= 2 and dt < 6 then held["Reset"] = true end
    -- (the drive's best forgotten: the meadow's best will be this)
    if dt == 30 then clock(mm, 1, 47); mm:write_u8(0x6430, 0xFF) end
    if dt >= 30 and dt < 60 then pen(mm); dog(mm, 76, 100) end
    if dt == 180 then shot("won") end
    return dt == 190
  end,
  function(dt, held, mm) -- fire: the title, with the best time
    if dt > 4 and dt < 8 then held["P1 Button 1"] = true end
    -- (PRESS FIRE blinks: shown while bit 5 of the title's frame count is)
    if dt == 170 then shot("title") end
    return dt == 180
  end,
  function(dt, held, mm) -- fire, the clock at 4:59: time up
    if dt > 4 and dt < 8 then held["P1 Button 1"] = true end
    if dt == 600 then clock(mm, 4, 59) end
    if dt == 720 then shot("timeup") end
    return dt == 730
  end,
  function(dt, held, mm) -- the footpath: the hiker at the gate
    start(mm, held, dt, 1, 0)
    if dt == 20 then block(mm, 24, 110); dog(mm, 10, 40) end
    if not s.at and st(mm, 0) == 2 then s.at = dt end
    if s.at and dt == s.at + 40 then shot("hiker"); s = {}; return true end
  end,
  function(dt, held, mm) -- the hillside: the wolf over a sheep it's caught
    start(mm, held, dt, 2, 1)
    if dt == 20 then block(mm, 50, 80); dog(mm, 90, 170) end
    if not s.c and dt > 30 then
      for i = 0, 23 do if mm:read_u8(0x6160 + i) > 0 then s.c = dt end end
    end
    -- (a stunned sheep blinks: shown while bit 2 of fl_tick is clear)
    if s.c and dt > s.c + 20 and mm:read_u8(0x6211) % 8 < 4 then shot("wolf"); s = {}; return true end
    if dt == 900 then shot("wolf"); s = {}; return true end
  end,
  function(dt, held, mm) -- the moor: the crow landed by the flock
    start(mm, held, dt, 3, 2)
    if dt == 20 then block(mm, 40, 100); dog(mm, 8, 180) end
    if not s.down and dt > 30 and mm:read_u8(0x6282) == 1 then s.down = dt end
    if (s.down and dt == s.down + 20) or dt == 1200 then shot("crow"); s = {}; return true end
  end,
  function(dt, held, mm) -- the storm: the rams (tan), half the flock in
    start(mm, held, dt, 4, 0)
    if dt == 20 then
      block(mm, 20, 120)
      for i = 12, 23 do put(mm, i, 104 + (i % 4) * 7, 64 + ((i - 12) // 4) * 16) end
      dog(mm, 60, 40)
    end
    if not s.at and st(mm, 0) == 2 then s.at = dt end
    if s.at and dt == s.at + 30 then shot("storm"); s = {}; return true end
  end,
}

emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  if f > 200 then
    if steps[si](f - t0, held, mm) then
      si = si + 1; t0 = f
      if not steps[si] then print("done"); manager:machine():exit() end
    end
  else
    t0 = f
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") or name == "Reset" then field:set_value(held[name] and 1 or 0) end
  end
end)
