-- The game's flow, headless (tools/test_game.sh): the title (its song;
-- right picks the next field, left wraps round to the last and back),
-- fire to play (the field's song, its first voices); 12 sheep put in the
-- pen (the field's song opens up, at a bar line); all 24 (the gate shuts,
-- all penned, the won song, the time kept as the best; the dog put in the
-- pen with them: none gets out); fire to the title (the best time shown);
-- fire to play, the clock put at 4:59 (time up at 5:00, its song); reset
-- (a new game, the clock at 0). Prints each check; "result <failed>".
-- Screenshots at each.
-- RAM: gstate $E8, field $EB (7800basic's variables, sheepdog.bas); the
-- best times (asm/save.asm) sv_min $6430, sv_sec $6438, a field each; asm/flock.asm's: fl_xh $6020, fl_yh $6060, the
-- dog $6038 / $6078, fl_pen $6210, mins $6214, secs $6215, fl_gate $6219;
-- asm/sound.asm's: mus_on $7100, mus_mask $7102, mus_cur $7183,
-- mus_pmask $7186.
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function snap() manager:machine().screens[":screen"]:snapshot() end
local MUS_TITLE, MUS_WON, MUS_OVER, MUS_FIELD = 0, 1, 2, 3   -- (gen/sfx.asm)

local failed = 0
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
-- sheep 0 to n-1 in the pen (a sprite's top-left: x 104-128, y 64-124)
local function pen(mm, n)
  for i = 0, n - 1 do put(mm, i, 104 + (i % 5) * 6, 64 + (i // 5) * 12) end
end
local function song(mm) return mm:read_u8(0x7183), mm:read_u8(0x7100) end

local f, t0, si = 0, 0, 1
local st = {}
local steps = {
  function(dt, held, mm) -- the title
    if dt == 120 then
      local s, on = song(mm)
      check("title", mm:read_u8(0xE8) == 0 and s == MUS_TITLE and on == 1, string.format("state %d, song %d, on %d", mm:read_u8(0xE8), s, on))
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- the stick picks the field: right, left, left (5), right (1)
    if dt >= 10 and dt < 14 then held["P1 Right"] = true end
    if dt == 30 then st.f1 = mm:read_u8(0xEB) end
    if dt >= 40 and dt < 44 then held["P1 Left"] = true end
    if dt >= 60 and dt < 64 then held["P1 Left"] = true end
    if dt == 80 then st.f2 = mm:read_u8(0xEB); snap() end
    if dt >= 90 and dt < 94 then held["P1 Right"] = true end
    if dt == 120 then
      local f3 = mm:read_u8(0xEB)
      check("fields", st.f1 == 1 and st.f2 == 4 and f3 == 0, string.format("right %d, left left %d, right %d", st.f1, st.f2, f3))
      return true
    end
  end,
  function(dt, held, mm) -- fire: the field
    if dt < 4 then held["P1 Button 1"] = true end
    if dt == 30 then
      local s = song(mm)
      check("play", mm:read_u8(0xE8) == 1 and s == MUS_FIELD and mm:read_u8(0x7186) == 0x22,
        string.format("state %d, song %d, voices $%02X", mm:read_u8(0xE8), s, mm:read_u8(0x7186)))
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- 12 in: the song opens up at a bar line
    if dt == 1 then pen(mm, 12) end
    if dt < 30 then pen(mm, 12) end
    if mm:read_u8(0x7102) == 0x3A and not st.open then st.open = dt end
    if dt == 400 then
      check("music", st.open ~= nil, string.format("12 penned (%d): the voices $%02X, at %s frames", mm:read_u8(0x6210),
        mm:read_u8(0x7102), tostring(st.open)))
      return true
    end
  end,
  function(dt, held, mm) -- all in: the gate shuts
    if dt < 30 then pen(mm, 24) end
    if dt == 40 then
      local s = song(mm)
      st.m, st.s = mm:read_u8(0x6214), mm:read_u8(0x6215)
      check("won", mm:read_u8(0xE8) == 2 and mm:read_u8(0x6219) == 1 and s == MUS_WON,
        string.format("state %d, gate %d, song %d, time %d:%02d", mm:read_u8(0xE8), mm:read_u8(0x6219), s, st.m, st.s))
      check("best", mm:read_u8(0x6430) == st.m and mm:read_u8(0x6438) == st.s and mm:read_u8(0x6431) == 0xFF,
        string.format("field 1's best %d:%02d, field 2's minutes $%02X", mm:read_u8(0x6430), mm:read_u8(0x6438), mm:read_u8(0x6431)))
      snap()
    end
    -- the dog among them, in the pen: they scatter, but none gets out
    if dt > 40 and dt < 400 then mm:write_u8(0x6038, 112); mm:write_u8(0x6078, 92) end
    if dt == 400 then
      check("shut", mm:read_u8(0x6210) == 24, string.format("%d still penned", mm:read_u8(0x6210)))
      check("stopped", mm:read_u8(0x6214) == st.m and mm:read_u8(0x6215) == st.s, "the clock")
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- fire: the title, with the best time
    if dt > 4 and dt < 8 then held["P1 Button 1"] = true end
    if dt == 60 then
      local s = song(mm)
      check("again", mm:read_u8(0xE8) == 0 and s == MUS_TITLE, string.format("state %d, song %d", mm:read_u8(0xE8), s))
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- fire, then the clock at 4:59: time up at 5:00
    if dt > 4 and dt < 8 then held["P1 Button 1"] = true end
    if dt == 30 then mm:write_u8(0x6214, 4); mm:write_u8(0x6215, 59) end
    if dt == 120 then
      local s = song(mm)
      check("timeup", mm:read_u8(0xE8) == 3 and s == MUS_OVER and mm:read_u8(0x6214) == 5 and mm:read_u8(0x6215) == 0,
        string.format("state %d, song %d, time %d:%02d", mm:read_u8(0xE8), s, mm:read_u8(0x6214), mm:read_u8(0x6215)))
      snap()
      return true
    end
  end,
  function(dt, held, mm) -- reset: a new game
    if dt > 4 and dt < 10 then held["Reset"] = true end
    if dt == 60 then
      local s = song(mm)
      check("reset", mm:read_u8(0xE8) == 1 and mm:read_u8(0x6214) == 0 and mm:read_u8(0x6210) == 0 and s == MUS_FIELD,
        string.format("state %d, time %d:%02d, penned %d, song %d", mm:read_u8(0xE8), mm:read_u8(0x6214), mm:read_u8(0x6215), mm:read_u8(0x6210), s))
      return true
    end
  end,
}

local START = 150
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  if f > START then
    if steps[si](f - t0, held, mm) then
      si = si + 1; t0 = f
      if not steps[si] then
        print(string.format("result %d", failed))
        manager:machine():exit()
      end
    end
  else
    t0 = f
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") or name == "Reset" then field:set_value(held[name] and 1 or 0) end
  end
end)
