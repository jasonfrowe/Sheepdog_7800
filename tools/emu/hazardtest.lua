-- The hazards, headless (tools/test_hazards.sh): each field picked (field
-- $EB) and started with Reset, a hazard called in at once (its timer 0),
-- and checked:
--   hiker:  field 2: walks to the gate and stands there; a bark near it
--           sends it off; gone, it's away till the next
--   wolf:   field 3: comes for the flock, which bolts (alarmed); the dog
--           running at it sends it off, and it leaves the field
--   crow:   field 4: circles over the flock (alarmed under it); chased,
--           crouched, a bark within 40 sends it off up
--   rams:   field 5: the dog 20 pixels from a ram and from a sheep: the
--           sheep's alarmed, the ram isn't; a bark, and it is
--   pen:    field 5, 12 in the pen, every hazard called (and called back
--           whenever it's gone): 10 s later, none of the 12 has left
--   speed:  all through, the game's frames counted against the screen's
-- Prints each check; "result <failed> <slow frames>". Screenshots at each.
-- RAM: field $EB; asm/hazard.asm's hz_st $6270 (3), hz_t $6273 (3); the
-- hiker, wolf, crow: indices 25-27 of the flock's arrays (fl_xh $6020,
-- fl_yh $6060); fl_al $6120, fl_in $6140; the dog $6038 / $6078; dg_bark
-- $620C; fl_pen $6210; fl_tick $6211.
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function snap() manager:machine().screens[":screen"]:snapshot() end
local failed, slow = 0, 0
local function check(name, ok, what)
  print(string.format("%s: %s (%s)", name, ok and "ok" or "FAIL", what))
  if not ok then failed = failed + 1 end
end
local function put(mm, i, x, y)
  mm:write_u8(0x6000 + i, 0); mm:write_u8(0x6020 + i, x)
  mm:write_u8(0x6040 + i, 0); mm:write_u8(0x6060 + i, y)
  for a = 0x6080, 0x60E0, 0x20 do mm:write_u8(a + i, 0) end
  if i < 24 then mm:write_u8(0x6120 + i, 0) end
end
local function dog(mm, x, y) put(mm, 24, x, y) end
local function block(mm, x, y, from)
  for i = from or 0, 23 do put(mm, i, x + (i % 6) * 7, y + ((i // 6) % 4) * 7) end
end
local function at(mm, k) return mm:read_u8(0x6039 + k), mm:read_u8(0x6079 + k) end
local function st(mm, k) return mm:read_u8(0x6270 + k) end
local function alarmed(mm)
  local n = 0
  for i = 0, 23 do if mm:read_u8(0x6120 + i) > 0 then n = n + 1 end end
  return n
end
local function bark(held, dt, t) if dt >= t and dt < t + 3 then held["P1 Button 1"] = true end end
-- the dog run toward (x, y)
local function run(mm, held, x, y)
  local px, py = mm:read_u8(0x6038), mm:read_u8(0x6078)
  if math.abs(x - px) > 2 then held[x > px and "P1 Right" or "P1 Left"] = true end
  if math.abs(y - py) > 2 then held[y > py and "P1 Down" or "P1 Up"] = true end
end
-- a new field (0-4): Reset; then hazard k called in
local function start(mm, held, dt, fld, k)
  if dt == 1 then mm:write_u8(0xEB, fld) end
  if dt >= 2 and dt < 6 then held["Reset"] = true end
  -- (again till it comes: a write in the middle of a long frame can be lost)
  if dt >= 20 and dt < 30 and k and st(mm, k) == 0 then mm:write_u8(0x6273 + k, 0) end
end

local s = {}
local steps = {
  function(dt, held, mm) -- the hiker
    start(mm, held, dt, 1, 0)
    if dt == 20 then block(mm, 30, 130); dog(mm, 16, 40) end
    -- its call as it comes (sound.asm's sfx_id, TIA channel 1: SFX_HIKER 2)
    if dt > 20 and not s.call and mm:read_u8(0x717B) == 2 then s.call = dt end
    if not s.gate and st(mm, 0) == 2 then s.gate = dt; s.hx, s.hy = at(mm, 0) end
    if s.gate and dt == s.gate + 60 then snap() end
    if s.gate and dt >= s.gate + 90 and not s.shoo then
      run(mm, held, 60, 88)
      if dt == s.gate + 160 then s.bark = dt end
      if s.bark then bark(held, dt, s.bark) end
      if s.bark and not s.yelp and mm:read_u8(0x717A) == 1 then s.yelp = dt end  -- SFX_BARK on channel 0
      if st(mm, 0) == 3 then s.shoo = dt end
    end
    if s.shoo and not s.gone and st(mm, 0) == 0 then s.gone = dt end
    if dt == 1500 then
      check("hiker call", s.call ~= nil, "at " .. tostring(s.call))
      check("hiker", s.gate and math.abs(s.hx - 80) <= 2 and math.abs(s.hy - 88) <= 2,
        string.format("at the gate at frame %s, (%s, %s)", tostring(s.gate), tostring(s.hx), tostring(s.hy)))
      check("bark", s.yelp ~= nil, "heard at " .. tostring(s.yelp))
      check("hiker off", s.shoo and s.bark and s.shoo - s.bark < 10 and s.gone and mm:read_u8(0x6273) > 0,
        string.format("barked at %s, off at %s, gone at %s, next in %d", tostring(s.bark), tostring(s.shoo), tostring(s.gone), mm:read_u8(0x6273)))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the wolf
    start(mm, held, dt, 2, 1)
    if dt == 20 then block(mm, 50, 80); dog(mm, 90, 170) end
    if not s.come and st(mm, 1) == 1 then s.come = dt end
    if s.come and not s.al and alarmed(mm) >= 18 then s.al = dt; snap() end
    if s.al and dt > s.al + 30 and not s.off then
      local wx, wy = at(mm, 1)
      run(mm, held, wx, wy)
      if st(mm, 1) == 3 then s.off = dt end
    end
    if s.off and not s.gone and st(mm, 1) == 0 then s.gone = dt end
    if dt == 900 then
      check("wolf", s.come and s.al and s.al - s.come < 300,
        string.format("in at %s, the flock alarmed (18+) at %s", tostring(s.come), tostring(s.al)))
      check("wolf off", s.off and s.gone and s.gone - s.off < 240,
        string.format("off at %s, gone at %s", tostring(s.off), tostring(s.gone)))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the crow
    start(mm, held, dt, 3, 2)
    if dt == 20 then block(mm, 40, 100); dog(mm, 8, 180) end
    if dt >= 20 and dt < 30 then mm:write_u8(0x6274, 200) end -- (the wolf kept away)
    if not s.round and st(mm, 2) == 2 then s.round = dt end
    if s.round and dt == s.round + 40 then s.al = alarmed(mm); snap() end
    if s.round and dt >= s.round + 60 and not s.off then
      -- after it, crouched (not to send it off by running up), and a bark
      -- once within 40
      local cx, cy = at(mm, 2)
      run(mm, held, cx, cy)
      held["P1 Button 2"] = true
      local dx, dy = cx - mm:read_u8(0x6038), cy - mm:read_u8(0x6078)
      if not s.bark and dx * dx + dy * dy < 40 * 40 then s.bark = dt end
      if s.bark then bark(held, dt, s.bark) end
      if st(mm, 2) == 3 then s.off = dt end
    end
    if s.off and not s.gone and st(mm, 2) == 0 then s.gone = dt end
    if dt == 900 then
      check("crow", s.round and s.al and s.al >= 4,
        string.format("round the flock at %s, %s alarmed", tostring(s.round), tostring(s.al)))
      check("crow off", s.off and s.bark and s.off - s.bark < 10 and s.gone,
        string.format("barked at %s, off at %s, gone at %s", tostring(s.bark), tostring(s.off), tostring(s.gone)))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the rams
    start(mm, held, dt, 4)
    if dt >= 20 and dt < 30 then for k = 0, 2 do mm:write_u8(0x6273 + k, 200) end end
    if dt == 20 then
      -- ram 0 and sheep 5, 20 pixels from the dog; the rest far off
      block(mm, 10, 20, 2)
      put(mm, 0, 40, 120); put(mm, 5, 80, 120); put(mm, 1, 10, 60)
    end
    if dt >= 20 and dt < 120 then
      -- held there (their alarms left alone)
      mm:write_u8(0x6020, 40); mm:write_u8(0x6060, 120); mm:write_u8(0x6025, 80); mm:write_u8(0x6065, 120)
      dog(mm, 60, 120)
    end
    if dt == 80 then
      s.ram, s.sheep = mm:read_u8(0x6120), mm:read_u8(0x6125)
      snap()
    end
    bark(held, dt, 85)
    if dt == 120 then
      local r = mm:read_u8(0x6120)
      check("rams", s.ram == 0 and s.sheep > 0 and r > 0,
        string.format("the ram's alarm %d, the sheep's %d; barked, the ram's %d", s.ram, s.sheep, r))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the pen safe from them all
    start(mm, held, dt, 4)
    if dt >= 20 and dt < 40 then
      for i = 0, 11 do put(mm, i, 104 + (i % 4) * 7, 64 + (i // 4) * 16) end
      block(mm, 30, 100, 12)
      dog(mm, 8, 180)
      for k = 0, 2 do mm:write_u8(0x6273 + k, 0) end
    end
    if dt == 60 then s.p = mm:read_u8(0x6210) end
    -- each called back the moment it's gone; the time each spends about
    if dt > 40 and dt < 600 then
      for k = 0, 2 do
        if st(mm, k) == 0 then mm:write_u8(0x6273 + k, 0) else s["on" .. k] = (s["on" .. k] or 0) + 1 end
      end
    end
    if dt == 400 then snap() end
    if dt > 60 then
      local n = 0
      for i = 0, 11 do if mm:read_u8(0x6140 + i) ~= 0 then n = n + 1 end end
      s.min = math.min(s.min or 99, n)
    end
    if dt == 660 then
      check("pen safe", s.p >= 12 and s.min == 12 and (s.on1 or 0) > 300 and (s.on2 or 0) > 300,
        string.format("%d penned at the start; the 12 in: never fewer than %d; the hiker, wolf, crow about %d %d %d frames",
          s.p, s.min, s.on0 or 0, s.on1 or 0, s.on2 or 0))
      return true
    end
  end,
}

local START, lastt = 200, nil
local f, t0, si = 0, 0, 1
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  if f > START then
    local tk = mm:read_u8(0x6211)
    if f % 60 == 0 then
      if lastt then
        local d = (tk - lastt) % 256
        if d < 60 then slow = slow + (60 - d) end
      end
      lastt = tk
    end
    if steps[si](f - t0, held, mm) then
      si = si + 1; t0 = f
      if not steps[si] then
        print(string.format("result %d %d", failed, slow))
        manager:machine():exit()
      end
    end
  else
    t0 = f
    if f >= 150 and f < 154 then held["P1 Button 1"] = true end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") or name == "Reset" then field:set_value(held[name] and 1 or 0) end
  end
end)
