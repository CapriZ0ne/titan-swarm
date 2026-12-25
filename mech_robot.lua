-- TITAN MECH v1.1 - Turtle receiver (CC:Tweaked)
local PROTOCOL = "titan-mech-v1"
local CONFIG = "/.mech-robot"
local args = {...}
if not turtle then error("Ejecuta esto en una turtle.", 0) end

local modem
for _, name in ipairs(peripheral.getNames()) do
  if peripheral.hasType(name, "modem") then
    local ok, wireless = pcall(peripheral.call, name, "isWireless")
    if ok and wireless then modem = name; break end
  end
end
if not modem then error("Falta un modem inalambrico.", 0) end
rednet.open(modem)

local cfg
if fs.exists(CONFIG) and args[1] ~= "config" then
  local file = assert(fs.open(CONFIG, "r"))
  cfg = textutils.unserialize(file.readAll())
  file.close()
end
if type(cfg) ~= "table" or type(cfg.id) ~= "number" or type(cfg.pin) ~= "string" then
  term.clear()
  term.setCursorPos(1, 1)
  print("TITAN MECH - Vincular")
  local id
  repeat
    write("ID del portatil: ")
    id = tonumber(read())
  until id and id >= 0 and id % 1 == 0
  local pin
  repeat
    write("Clave del portatil: ")
    pin = read("*")
  until #pin >= 6
  cfg = {id = id, pin = pin}
  local file = assert(fs.open(CONFIG, "w"))
  file.write(textutils.serialize(cfg))
  file.close()
end

local function now() return os.clock() end
local lease, session, active = -100, nil, false
local auto, direction = false, "front"
local pending, hits, last = nil, 0, "Esperando"
local move = {
  forward = turtle.forward, back = turtle.back,
  left = turtle.turnLeft, right = turtle.turnRight,
  up = turtle.up, down = turtle.down
}
local attacks = {
  front = turtle.attack, up = turtle.attackUp, down = turtle.attackDown
}
local function stop()
  auto = false
  pending = nil
  active = false
end
local function status()
  rednet.send(cfg.id, {
    kind = "status", pin = cfg.pin, session = session,
    label = os.getComputerLabel() or ("TITAN " .. os.getComputerID()),
    fuel = turtle.getFuelLevel(), auto = auto,
    direction = direction, hits = hits, last = last
  }, PROTOCOL)
end
local function receiver()
  while true do
    local sender, m = rednet.receive(PROTOCOL)
    if sender == cfg.id and type(m) == "table" and m.pin == cfg.pin
        and type(m.session) == "string" then
      if m.kind == "heartbeat" then
        if session ~= m.session then
          stop()
          session = m.session
          last = "Conectado"
        end
        lease = now()
        active = m.squad == true or m.selected == os.getComputerID()
        if not active then pending = nil end
        local mode = type(m.modes) == "table" and m.modes[tostring(os.getComputerID())]
        auto = type(mode) == "table" and mode.auto == true
        if type(mode) == "table" and attacks[mode.direction] then
          direction = mode.direction
        else
          direction = "front"
        end
        status()
      elseif m.session == session then
        if m.kind == "stop" then
          stop()
          last = "STOP"
          status()
        elseif m.kind == "release" then
          pending = nil
        elseif m.kind == "action" and active and now() - lease <= 2 then
          if move[m.action] or m.action == "attack" then
            pending = {action = m.action, at = now()}
          end
        end
      end
    end
  end
end
local function attack(manual)
  local ok, reason = attacks[direction]()
  if ok then
    hits = hits + 1
    last = "Golpe OK"
  elseif manual then
    last = reason or "Sin objetivo"
  end
end
local nextFuelCheck = 0
local function autoRefuel()
  local fuel = turtle.getFuelLevel()
  if type(fuel) ~= "number" or fuel >= 200 then return end
  local slot = turtle.getSelectedSlot()
  for i = 1, 16 do
    local item = turtle.getItemDetail(i)
    if item and (item.name == "minecraft:coal" or item.name == "minecraft:charcoal") then
      turtle.select(i)
      local limit = turtle.getFuelLimit()
      local target = math.min(1000, limit)
      local count = math.min(item.count, math.ceil((target - fuel) / 80))
      if count > 0 and turtle.refuel(count) then last = "Auto refuel OK" end
      fuel = turtle.getFuelLevel()
      if fuel >= target then break end
    end
  end
  turtle.select(slot)
end
local function worker()
  while true do
    if now() - lease > 2 then
      if auto or active or pending then last = "Sin enlace" end
      stop()
    end
    if now() >= nextFuelCheck then
      nextFuelCheck = now() + 1
      autoRefuel()
    end
    local cmd = pending
    pending = nil
    if cmd and now() - cmd.at <= 0.65 and active then
      if cmd.action == "attack" then
        attack(true)
      else
        local ok, reason = move[cmd.action]()
        last = ok and cmd.action or (reason or "Bloqueado")
      end
    elseif auto then
      attack(false)
    end
    sleep(0.05)
  end
end
local function screen()
  while true do
    term.clear()
    term.setCursorPos(1, 1)
    print("TITAN MECH v1.1")
    print("ID: " .. os.getComputerID())
    print("Control: " .. cfg.id)
    print("Enlace: " .. (now() - lease <= 2 and "OK" or "Esperando"))
    print("Auto: " .. (auto and "ON" or "OFF"))
    print("Fuel: " .. tostring(turtle.getFuelLevel()))
    print("Golpes: " .. hits)
    print(last)
    sleep(0.5)
  end
end
parallel.waitForAny(receiver, worker, screen)
