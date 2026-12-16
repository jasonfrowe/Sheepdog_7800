-- The flock, headless (tools/test_flock.sh): set scenes, each checked.
--   calm:  the dog parked at the bottom, 20 s: the flock's middle mustn't
--          drift (under 8 pixels)
--   walk:  the dog walks up to the flock from the right and stops, 3 s:
--          it steps aside (under 10 pixels), none alarmed; then a bark:
--          16 or more alarmed, its middle goes left 15 pixels or more
--   crouch: crouched, the dog creeps right up to a calm flock: none's
--          alarmed
--   lane:  6 calm in the lane behind the pen, 15 s: none still there
--   drive: the flock gathered in front of the gate, the dog driving it
--          from behind (steering it to the gate's line, and stopping
--          short of the gate), 12 s, twice: walking only, then barking
--          too; barking, 20 or more penned, and more than walking
--   speed: all through, the game's frames counted against the screen's
--          (under 60 slow in all)
-- Prints each check and the frame budget (sheepdog.bas: the RIOT's T1024T
-- started at the top of the loop, INTIM at $6401-$6405 after each
-- section, and $6410-$6411 inside fl_frame); "result <checks failed>
-- <slow frames>". Screenshots at each scene's end.
-- RAM (asm/flock.asm): fl_xh $6020, fl_yh $6060, the velocities $6080-$60FF,
-- fl_al $6120, the dog $6038 / $6078, fl_pen $6210, fl_tick $6211.
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function snap() manager:machine().screens[":screen"]:snapshot() end

local function middle(mm)
  local sx, sy = 0, 0
  for i = 0, 23 do sx = sx + mm:read_u8(0x6020 + i); sy = sy + mm:read_u8(0x6060 + i) end
  return sx / 24, sy / 24
end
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

local function alarmed(mm)
  local n = 0
  for i = 0, 23 do if mm:read_u8(0x6120 + i) > 0 then n = n + 1 end end
  return n
end

local failed, slow = 0, 0
local function check(name, ok, what)
  print(string.format("%s: %s (%s)", name, ok and "ok" or "FAIL", what))
  if not ok then failed = failed + 1 end
end

local START = 200
local f, t0, si = 0, 0, 1
local st = {}
-- the drive: the flock gathered in front of the gate, the dog behind it,
-- 12 s; walking only, or barking too (a bark a second, once in place)
local function drive(barks)
  return function(dt, held, mm)
    if dt == 1 then block(mm, 40, 78); dog(mm, 8, 92) end
    if dt > 1 then
      -- behind the middle of those still out, and off its line to the
      -- gate's on the far side, so they're steered to it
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
        if barks and math.abs(wx - px) <= 6 and math.abs(wy - py) <= 6 and dt > (st.lastb or 0) + 60 then st.lastb = dt end
        if st.lastb and dt < st.lastb + 3 then held["P1 Button 1"] = true end
      end
    end
    if dt == 720 then
      local p = mm:read_u8(0x6210)
      if barks then
        check("drive", p >= 20 and p > st.walked, string.format("barking, %d penned (walking only, %d)", p, st.walked))
      else
        st.walked = p
      end
      st.lastb = nil
      snap()
      return true
    end
  end
end

local steps = {
  function(dt, held, mm) -- calm
    if dt == 1 then block(mm, 30, 60); dog(mm, 76, 184) end
    if dt > 1 then dog(mm, 76, 184) end
    if dt == 60 then st.x, st.y = middle(mm) end
    if dt == 1260 then
      local x, y = middle(mm)
      local d = math.sqrt((x - st.x) ^ 2 + (y - st.y) ^ 2)
      check("calm", d < 8, string.format("drifted %.1f pixels, (%.0f, %.0f) to (%.0f, %.0f)", d, st.x, st.y, x, y))
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- walk: the dog walks up to the flock and stops; it steps aside, no more
    if dt == 1 then block(mm, 40, 70); dog(mm, 140, 80) end
    if dt == 2 then st.x = middle(mm) end
    if dt > 2 and mm:read_u8(0x6038) > 98 then held["P1 Left"] = true end
    if dt == 180 then
      local x = middle(mm)
      check("walk", math.abs(st.x - x) < 10 and alarmed(mm) == 0,
        string.format("the middle went from x %.0f to %.0f; %d alarmed", st.x, x, alarmed(mm)))
      st.x = x
    end
    -- then a bark: an order, they run off left
    if dt >= 180 and dt < 183 then held["P1 Button 1"] = true end
    if dt == 200 then st.al = alarmed(mm) end
    if dt == 300 then
      local x = middle(mm)
      check("bark", st.x - x >= 15 and st.al >= 16,
        string.format("the middle went from x %.0f to %.0f; %d alarmed", st.x, x, st.al))
      st.al = nil
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- crouch: crouched, the dog creeps right up; none stirs
    if dt == 1 then block(mm, 40, 70); dog(mm, 120, 80) end
    if dt == 2 then st.x, st.y = middle(mm) end
    if dt > 2 then held["P1 Button 2"] = true; if mm:read_u8(0x6038) > 84 then held["P1 Left"] = true end end
    if dt > 8 then st.al = math.max(st.al or 0, alarmed(mm)) end  -- (after the last scene's die down)
    if dt == 240 then
      check("crouch", st.al == 0 and mm:read_u8(0x6038) <= 86,
        string.format("the dog crept up to x %d (the flock's edge 83); at most %d alarmed", mm:read_u8(0x6038), st.al))
      st.al = nil
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- lane: 6 calm behind the pen drift back out
    if dt == 1 then
      for i = 6, 23 do put(mm, i, 10 + (i % 6) * 7, 150 + (i // 6) * 7) end
      for i = 0, 5 do put(mm, i, 142 + (i % 2) * 8, 76 + (i // 2) * 12) end
    end
    if dt > 1 then dog(mm, 8, 184) end
    if dt == 900 then
      local n = 0
      for i = 0, 5 do
        local x, y = mm:read_u8(0x6020 + i), mm:read_u8(0x6060 + i)
        if x >= 132 and y >= 48 and y <= 128 then n = n + 1 end  -- (beside the right fence)
      end
      local where = ""
      for i = 0, 5 do where = where .. string.format(" (%d,%d)", mm:read_u8(0x6020 + i), mm:read_u8(0x6060 + i)) end
      check("lane", n == 0, string.format("%d of the 6 still behind it:%s", n, where))
      snap()
      return true
    end
  end,
  drive(false),
  drive(true),
}

local tacc, tn, tlast = {0, 0, 0, 0, 0, 0, 0}, 0, -1
local TN = {"restore", "input", "dog", "steer", "move", "plot", "hud"}
local lastt
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  local tk = mm:read_u8(0x6211)
  if f > START then
    -- the game's frames against the screen's, every 60
    if f % 60 == 0 then
      if lastt then
        local dt = (tk - lastt) % 256
        if dt < 60 then slow = slow + (60 - dt) end
      end
      lastt = tk
    end
    if tk ~= tlast then
      local prev = 255
      local at = {0x6401, 0x6402, 0x6410, 0x6411, 0x6403, 0x6404, 0x6405}
      for k = 1, 7 do local v = mm:read_u8(at[k]); tacc[k] = tacc[k] + (prev - v); prev = v end
      tn = tn + 1
    end
    if steps[si](f - t0, held, mm) then
      local ts = "  time:"
      for k = 1, 7 do ts = ts .. string.format(" %s %.0f", TN[k], tacc[k] / tn * 1024 / 298.68); tacc[k] = 0 end
      print(ts); tn = 0
      si = si + 1; t0 = f
      if not steps[si] then
        print(string.format("result %d %d", failed, slow))
        manager:machine():exit()
      end
    end
  else
    t0 = f
    if f >= 150 and f < 154 then held["P1 Button 1"] = true end   -- from the title
  end
  tlast = tk
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
