-- The best times on a SaveKey (asm/save.asm), run twice by tools/test_save.sh
-- with one nvram directory (PHASE):
--   A  a blank SaveKey: no best times; field 3 picked, all 24 penned at
--      1:23 (its best, saved)
--   B  power on again: field 3's best is 1:23, the others none; the title
--      shows it
-- Prints each check; "result <failed>". RAM: gstate $E8, field $EB;
-- sv_min $6430, sv_sec $6438; the clock $6214 / $6215.
local PHASE = os.getenv("PHASE")
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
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
local function bests(mm)
  local t = {}
  for k = 0, 4 do
    local mn = mm:read_u8(0x6430 + k)
    t[#t + 1] = mn == 0xFF and "none" or string.format("%d:%02d", mn, mm:read_u8(0x6438 + k))
  end
  return table.concat(t, " ")
end
local function done()
  print(string.format("result %d", failed))
  manager:machine():exit()
end

local f = 0
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  if PHASE == "A" then
    if f == 150 then check("blank", bests(mm) == "none none none none none", bests(mm)) end
    if (f >= 160 and f < 164) or (f >= 180 and f < 184) then held["P1 Right"] = true end
    if f >= 200 and f < 204 then held["P1 Button 1"] = true end
    if f == 230 then mm:write_u8(0x6214, 1); mm:write_u8(0x6215, 23) end
    if f >= 240 and f < 260 then for i = 0, 23 do put(mm, i, 104 + (i % 5) * 6, 64 + (i // 5) * 12) end end
    if f == 400 then
      check("won", mm:read_u8(0xE8) == 2 and mm:read_u8(0xEB) == 2, string.format("state %d, field %d", mm:read_u8(0xE8), mm:read_u8(0xEB)))
      check("kept", mm:read_u8(0x6432) == 1 and mm:read_u8(0x6438 + 2) == 23, bests(mm))
      done()
    end
  else
    if (f >= 160 and f < 164) or (f >= 180 and f < 184) then held["P1 Right"] = true end
    if f == 150 then
      check("loaded", bests(mm) == "none none 1:23 none none", bests(mm))
    end
    if f == 220 then
      -- the title's best line (hud + 20): "BEST 01:23"
      local t = {}
      for k = 0, 19 do t[#t + 1] = string.char(mm:read_u8(0x6314 + k) // 2 + 32) end
      local line = table.concat(t)
      check("shown", line:find("BEST 01:23") ~= nil, "'" .. line .. "'")
      manager:machine().screens[":screen"]:snapshot()
      done()
    end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
