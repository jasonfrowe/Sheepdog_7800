-- The hazards, headless (tools/test_hazards.sh): each field picked (field
-- $EB) and started with Reset, a hazard called in at once (its timer 0),
-- and checked:
--   hiker:  field 2: walks to the gate and stands there; a bark near it
--           dazes it, 30 pixels or more off the gate; then it's back, and
--           never leaves the field
--   wolf:   field 3: comes for the flock, which bolts (alarmed); catches a
--           sheep, stunned a while; chased (crouched), barked at: the
--           third bark drives it off, not before
--   crow:   field 4: darts about (turning), lands; a bark scatters it but
--           it comes back; reached while it's down, it's off
--   rams:   field 5: the dog walking, 16 pixels from a ram and from a
--           sheep: the sheep's nudged away (calm), the ram isn't; a bark,
--           and the ram's alarmed
--   pen:    field 5, 12 in the pen, every hazard called (and called back
--           whenever it's gone): 10 s later, none of the 12 has left
--   speed:  all through, the game's frames counted against the screen's
-- Prints each check; "result <failed> <slow frames>". Screenshots at each.
-- RAM: field $EB; asm/hazard.asm's hz_st $6270 (3), hz_t $6273 (3); the
-- hiker, wolf, crow: indices 25-27 of the flock's arrays (fl_xh $6020,
-- fl_yh $6060); fl_al $6120, fl_in $6140; the dog $6038 / $6078; dg_bark
-- $620C; fl_pen $6210; fl_tick $6211; fl_stun $6160; the crow down $6282.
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
  if i < 24 then mm:write_u8(0x6120 + i, 0); mm:write_u8(0x6160 + i, 0); mm:write_u8(0x61C0 + i, 0) end  -- (calm: no alarm, stun or order)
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
  function(dt, held, mm) -- the hiker: to the gate; barked off; back
    start(mm, held, dt, 1, 0)
    if dt == 20 then block(mm, 30, 130); dog(mm, 16, 40) end
    -- its call as it comes (sound.asm's sfx_id, TIA channel 1: SFX_HIKER 2)
    if dt > 20 and not s.call and mm:read_u8(0x717B) == 2 then s.call = dt end
    if not s.gate and st(mm, 0) == 2 then s.gate = dt; s.hx, s.hy = at(mm, 0) end
    if s.gate and dt == s.gate + 60 then snap() end
    if s.gate and not s.dazed and dt >= s.gate + 90 then
      run(mm, held, 60, 88)
      if dt == s.gate + 160 then s.bark = dt end
      if s.bark then bark(held, dt, s.bark) end
      if s.bark and not s.yelp and mm:read_u8(0x717A) == 1 then s.yelp = dt end  -- SFX_BARK on channel 0
      if st(mm, 0) == 4 then s.dazed = dt end
    end
    if s.dazed then
      run(mm, held, 16, 180)
      local _, y = at(mm, 0)
      s.far = math.max(s.far or 0, math.abs(y - 88))
      if not s.back and st(mm, 0) == 2 then s.back = dt end
    end
    if st(mm, 0) == 0 or st(mm, 0) == 3 then if s.gate then s.left = true end end
    if dt == 1500 then
      check("hiker call", s.call ~= nil, "at " .. tostring(s.call))
      check("hiker", s.gate and math.abs(s.hx - 80) <= 2 and math.abs(s.hy - 88) <= 2,
        string.format("at the gate at frame %s, (%s, %s)", tostring(s.gate), tostring(s.hx), tostring(s.hy)))
      check("bark", s.yelp ~= nil, "heard at " .. tostring(s.yelp))
      check("hiker dazed", s.dazed and s.bark and s.dazed - s.bark < 10 and (s.far or 0) >= 30,
        string.format("barked at %s, dazed at %s, sent %d pixels off the gate", tostring(s.bark), tostring(s.dazed), s.far or 0))
      check("hiker back", s.back ~= nil and not s.left,
        string.format("back at the gate at %s; left the field: %s", tostring(s.back), tostring(s.left or false)))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the wolf: catches a sheep (stunned a while); three barks drive it off
    start(mm, held, dt, 2, 1)
    if dt >= 20 and dt < 30 then mm:write_u8(0x6273, 250) end -- (the hiker kept away)
    if dt == 20 then block(mm, 50, 80); dog(mm, 140, 170) end
    if not s.come and st(mm, 1) == 1 then s.come = dt end
    if s.come and not s.al and alarmed(mm) >= 18 then s.al = dt end
    if not s.caught then
      for i = 0, 23 do if mm:read_u8(0x6160 + i) > 0 then s.caught, s.prey = dt, i; snap() end end
    end
    if s.caught and not s.free and mm:read_u8(0x6160 + s.prey) == 0 then s.free = dt end
    if dt > 30 and not s.caught then s.pen = math.max(s.pen or 0, mm:read_u8(0x6210)) end
    -- then after it: crouched (no running into it), a bark once within 50,
    -- one a second at most
    if s.caught and dt > s.caught + 60 and not s.off then
      local wx, wy = at(mm, 1)
      run(mm, held, wx, wy)
      held["P1 Button 2"] = true
      local dx, dy = wx - mm:read_u8(0x6038), wy - mm:read_u8(0x6078)
      if dx * dx + dy * dy < 50 * 50 and st(mm, 1) ~= 4 and dt > (s.lastb or 0) + 60 then
        s.lastb = dt; s.barks = (s.barks or 0) + 1
        if s.barks == 2 then s.st2 = st(mm, 1) end
      end
      if s.lastb then bark(held, dt, s.lastb) end
      -- (off: leaving, or already gone, knocked back to the edge)
      local w = st(mm, 1)
      if s.barks and s.barks < 3 and (w == 3 or w == 0) then s.early = s.barks end
      if w == 3 or w == 0 then s.off = dt; s.offb = s.barks end
    end
    if s.off and not s.gone and st(mm, 1) == 0 then s.gone = dt end
    if dt == 2400 then
      check("wolf", s.come and s.al, string.format("in at %s, the flock alarmed (18+) at %s", tostring(s.come), tostring(s.al)))
      check("wolf no help", s.pen < 6, string.format("it drove %d into the pen", s.pen))
      check("wolf catch", s.caught and s.free and s.free - s.caught > 150,
        string.format("sheep %s stunned at %s, free at %s", tostring(s.prey), tostring(s.caught), tostring(s.free)))
      check("wolf off", s.off and s.offb == 3 and not s.early and s.gone,
        string.format("off at %s after %s barks (early: %s), gone at %s", tostring(s.off), tostring(s.offb), tostring(s.early), tostring(s.gone)))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the crow: darts about; lands; a bark scatters it, not off; reached down, it's off
    start(mm, held, dt, 3, 2)
    if dt == 20 then block(mm, 40, 100); dog(mm, 140, 180) end
    if dt >= 20 and dt < 30 then mm:write_u8(0x6273, 250); mm:write_u8(0x6274, 250) end -- (the others kept away)
    local c, down = st(mm, 2), mm:read_u8(0x6282)
    local cx, cy = at(mm, 2)
    if c == 1 and not s.landed then
      -- how far it flies, and how often it turns
      if s.px then
        local vx, vy = cx - s.px, cy - s.py
        s.path = (s.path or 0) + math.abs(vx) + math.abs(vy)
        if s.vx and (vx * s.vx + vy * s.vy) < 0 then s.turns = (s.turns or 0) + 1 end
        if vx ~= 0 or vy ~= 0 then s.vx, s.vy = vx, vy end
      end
      s.px, s.py = cx, cy
    end
    if not s.landed and c == 2 and down == 1 then s.landed = dt; s.al = alarmed(mm); snap() end
    -- flying again: crouched after it, and a bark within 40
    if s.landed and not s.sc and c == 1 then
      run(mm, held, cx, cy); held["P1 Button 2"] = true
      local dx, dy = cx - mm:read_u8(0x6038), cy - mm:read_u8(0x6078)
      if not s.bark and dx * dx + dy * dy < 40 * 40 then s.bark = dt end
    end
    if s.bark and not s.sc then bark(held, dt, s.bark); if c == 4 then s.sc = dt end end
    if s.sc and not s.back and c == 1 then s.back = dt end
    if (c == 3 or c == 0) and s.px and not s.near then s.early = true end
    -- down again: the dog put by it, and crouched up to it
    if s.back and c == 2 and down == 1 and not s.reach then
      if not s.near then s.near = dt; dog(mm, math.max(cx - 20, 0), cy) end
      run(mm, held, cx, cy); held["P1 Button 2"] = true
      s.reach = nil
    end
    if s.near and c == 3 and not s.off then s.off = dt end
    if s.off and not s.gone and c == 0 then s.gone = dt end
    if dt > 30 and not s.landed then s.pen = math.max(s.pen or 0, mm:read_u8(0x6210)) end  -- (the dog parked)
    if dt == 2400 then
      check("crow no help", s.pen < 6, string.format("it drove %d into the pen", s.pen))
      check("crow", (s.path or 0) > 100 and (s.turns or 0) >= 2,
        string.format("flew %d pixels, turning %d times", s.path or 0, s.turns or 0))
      check("crow down", s.landed ~= nil, string.format("landed at %s, %s alarmed", tostring(s.landed), tostring(s.al)))
      check("crow scattered", s.bark and s.sc and s.sc - s.bark < 10 and s.back and not s.early,
        string.format("barked at %s, scattered at %s, back at %s; left early: %s", tostring(s.bark), tostring(s.sc), tostring(s.back), tostring(s.early or false)))
      check("crow off", s.off and s.gone, string.format("reached down at %s: off at %s, gone at %s", tostring(s.near), tostring(s.off), tostring(s.gone)))
      s = {}
      return true
    end
  end,
  function(dt, held, mm) -- the rams: a walking dog nudges a sheep, not a ram; a bark moves both
    start(mm, held, dt, 4)
    if dt >= 20 and dt < 30 then for k = 0, 2 do mm:write_u8(0x6273 + k, 200) end end
    if dt == 20 then
      -- ram 0 16 pixels left of the dog, sheep 5 16 right; the rest far off
      block(mm, 10, 20, 2)
      put(mm, 0, 44, 120); put(mm, 5, 76, 120); put(mm, 1, 10, 60)
    end
    local function vx(i)
      local v = mm:read_u8(0x6080 + i) + 256 * mm:read_u8(0x60A0 + i)
      return v >= 32768 and v - 65536 or v
    end
    if dt >= 20 and dt < 120 then
      -- held there (their velocities left alone)
      mm:write_u8(0x6020, 44); mm:write_u8(0x6060, 120); mm:write_u8(0x6025, 76); mm:write_u8(0x6065, 120)
      dog(mm, 60, 120)
    end
    if dt >= 40 and dt < 80 then s.rv = (s.rv or 0) + vx(0); s.sv = (s.sv or 0) + vx(5) end
    if dt == 80 then s.ral, s.sal = mm:read_u8(0x6120), mm:read_u8(0x6125); snap() end
    bark(held, dt, 85)
    if dt == 120 then
      local r = mm:read_u8(0x6120)
      -- (the ram's to the left: nudged, its x velocity'd be well below 0)
      check("rams", s.sv / 40 > 8 and s.rv / 40 > -4 and s.ral == 0 and s.sal == 0 and r > 0,
        string.format("walking: the sheep's x velocity %.0f, the ram's %.0f (1/256 pixels), alarms %d %d; barked, the ram's alarm %d",
          s.sv / 40, s.rv / 40, s.sal, s.ral, r))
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
