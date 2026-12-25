-- TITAN MECH v1.1 - Pocket pilot (CC:Tweaked)
local PROTOCOL = "titan-mech-v1"
local CONFIG = "/.mech-pilot"
local args = {...}
local modem
for _, name in ipairs(peripheral.getNames()) do
  if peripheral.hasType(name, "modem") then
    local ok, wireless = pcall(peripheral.call, name, "isWireless")
    if ok and wireless then modem = name; break end
  end
end
if not modem then error("Falta un modem inalambrico.", 0) end
rednet.open(modem)

local pin
if fs.exists(CONFIG) and args[1] ~= "config" then
  local file = assert(fs.open(CONFIG, "r"))
  pin = file.readAll()
  file.close()
end
if not pin or #pin < 6 then
  term.clear()
  term.setCursorPos(1, 1)
  print("TITAN MECH - Vincular")
  print("ID de control: " .. os.getComputerID())
  print("Elige una clave")
  print("de 6+ caracteres.")
  repeat
    write("Clave: ")
    pin = read("*")
  until #pin >= 6
  local file = assert(fs.open(CONFIG, "w"))
  file.write(pin)
  file.close()
end

local session = tostring(os.epoch("utc")) .. ":" .. tostring(math.random(1, 1000000))
local robots, modes = {}, {}
local selected, quitting = nil, false
local squad = false
local lastSend, lastKey = -100, nil
local function now() return os.clock() end
local function packet(kind)
  return {kind = kind, pin = pin, session = session}
end
local function heartbeat()
  local m = packet("heartbeat")
  m.selected = selected
  m.squad = squad
  m.modes = modes
  rednet.broadcast(m, PROTOCOL)
end
local function onlineIDs()
  local ids = {}
  for id, robot in pairs(robots) do
    if now() - robot.seen <= 2 then ids[#ids + 1] = id end
  end
  table.sort(ids)
  return ids
end
local function mode(id)
  local key = tostring(id)
  if not modes[key] then modes[key] = {auto = false, direction = "front"} end
  return modes[key]
end
local function choose(id)
  if selected and selected ~= id then
    rednet.send(selected, packet("release"), PROTOCOL)
  end
  selected = id
  lastSend = -100
  heartbeat()
end
local function stopAll()
  for _, m in pairs(modes) do m.auto = false end
  rednet.broadcast(packet("stop"), PROTOCOL)
  heartbeat()
end
local function receiver()
  while true do
    local id, m = rednet.receive(PROTOCOL)
    if type(m) == "table" and m.kind == "status" and m.pin == pin
        and m.session == session and type(m.label) == "string" then
      robots[id] = {seen = now(), data = m}
      if not selected then choose(id) end
    end
  end
end
local function ticker()
  while true do
    for id, r in pairs(robots) do
      if now() - r.seen > 2 then
        robots[id] = nil
        modes[tostring(id)] = nil
        if selected == id then selected = nil end
      end
    end
    if not selected then selected = onlineIDs()[1] end
    heartbeat()
    sleep(0.5)
  end
end
local controls = {
  [keys.w] = "forward", [keys.s] = "back",
  [keys.a] = "left", [keys.d] = "right",
  [keys.space] = "up", [keys.leftShift] = "down",
  [keys.rightShift] = "down", [keys.r] = "attack"
}
local function keyboard()
  while not quitting do
    local _, key, held = os.pullEvent("key")
    if key == keys.z and not held then
      quitting = true
      return
    elseif key == keys.x then
      stopAll()
    elseif key == keys.t and not held then
      rednet.broadcast(packet("release"), PROTOCOL)
      squad = not squad
      heartbeat()
    elseif key == keys.q and not held then
      squad = false
      local ids = onlineIDs()
      local found = 0
      for i, id in ipairs(ids) do if id == selected then found = i end end
      if #ids > 0 then choose(ids[found % #ids + 1]) else heartbeat() end
    elseif selected and robots[selected] and now() - robots[selected].seen <= 2 then
      local m = mode(selected)
      if key == keys.f and not held then
        m.auto = not m.auto
        heartbeat()
      elseif key == keys.g and not held then
        m.direction = ({front = "up", up = "down", down = "front"})[m.direction]
        heartbeat()
      elseif controls[key] then
        if not held or key ~= lastKey or now() - lastSend >= 0.15 then
          lastSend, lastKey = now(), key
          local action = packet("action")
          action.action = controls[key]
          if squad then
            for _, id in ipairs(onlineIDs()) do rednet.send(id, action, PROTOCOL) end
          else
            rednet.send(selected, action, PROTOCOL)
          end
        end
      end
    end
  end
end
local function draw()
  local w, h = term.getSize()
  term.setBackgroundColor(colors.black)
  term.clear()
  local line = 0
  local function row(s, c)
    line = line + 1
    if line > h then return end
    term.setCursorPos(1, line)
    term.setTextColor(c or colors.white)
    term.write(tostring(s):sub(1, w))
  end
  local ids = onlineIDs()
  local r = selected and robots[selected]
  row("TITAN MECH v1.1", colors.cyan)
  row("Control ID: " .. os.getComputerID(), colors.gray)
  row("Online: " .. #ids)
  if r then
    local d, m = r.data, mode(selected)
    row(squad and "SQUAD: TODAS" or ("PILOTO #" .. selected), colors.lime)
    row(d.label)
    row("Fuel #" .. selected .. ": " .. tostring(d.fuel))
    row("Auto: " .. (m.auto and "ON" or "OFF") .. " / " .. m.direction,
      m.auto and colors.orange or colors.gray)
    row("Golpes: " .. tostring(d.hits))
    row(tostring(d.last), colors.lightGray)
  else
    row("Buscando turtles...", colors.yellow)
    row(" ")
    row(" ")
    row(" ")
    row(" ")
    row(" ")
  end
  row("W/S: avanzar/atras")
  row("A/D: girar")
  row("SPACE/SHIFT: altura")
  row("R: golpe  F: auto")
  row("G: direccion")
  row("Q: unidad T: squad")
  row("X: STOP TODAS", colors.red)
  row("Z: salir", colors.gray)
end
local function screen()
  while true do draw(); sleep(0.2) end
end
local ok, err = pcall(parallel.waitForAny, receiver, ticker, keyboard, screen)
stopAll()
term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
term.clear()
term.setCursorPos(1, 1)
print("TITAN MECH detenido.")
if not ok then print(tostring(err)) end
