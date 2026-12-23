-- TITAN SWARM 1.0 experimental
local ids={3,7,8}
local homes={[3]=0,[7]=2,[8]=4}
assert(os.getComputerID()==6,'CORE debe tener ID 6')
rednet.open('right')
local d=assert(peripheral.wrap('left'),'Detector ausente')
local target,mode=nil,'stop'
local reports={}
local aliases={ignis='cataclysm:ignis',leviatan='cataclysm:the_leviathan',esqueleto='minecraft:skeleton'}
local function send(id,m) rednet.send(id,m,'titan') end
local function stop() for _,id in ipairs(ids) do send(id,{kind='stop'}) end end
local function round(n) return math.floor(n+0.5) end
local function scan() local list,err=d.scanEntities(16); if not list then return nil,err end; local best,dist; for _,e in pairs(list) do if e.name==target then local v=e.x^2+e.y^2+e.z^2; if not dist or v<dist then best,dist=e,v end end end; return best end
local function tick()
 if mode=='return' then for _,id in ipairs(ids) do send(id,{kind='goal',x=homes[id],y=-6,z=5,attack=false}) end; return end
 if mode~='hunt' then return end
 local e=scan(); if not e then stop(); mode='stop'; print('Objetivo perdido. Detenido.'); return end
 local tx,ty,tz=round(e.x),round(e.y+0.5),round(e.z)
 local yaw=math.rad(e.yaw or 0)
 local used={}
 for i,id in ipairs(ids) do
  local angle=yaw+math.rad(({180,90,-90})[i]); local gx,gz=tx+round(-math.sin(angle)*2),tz+round(math.cos(angle)*2)
  local key=gx..','..gz; if not used[key] then used[key]=true; send(id,{kind='goal',x=gx,y=ty,z=gz,tx=tx,ty=ty,tz=tz,attack=true}) else send(id,{kind='stop'}) end
 end
end
print('TITAN CORE listo. ataca a ignis | detente | regresa | estado')
parallel.waitForAny(function() while true do local s,m=rednet.receive('titan'); if homes[s] and type(m)=='table' and m.kind=='status' then reports[s]=m end end end,function() while true do local ok,err=pcall(tick); if not ok then stop(); mode='stop'; print(err) end; sleep(0.5) end end,function() while true do write('> '); local c=read():lower(); local name=c:match('^ataca a (.+)$'); if name then target=aliases[name] or name; mode='hunt' elseif c=='detente' then mode='stop'; stop() elseif c=='regresa' then mode='return' elseif c=='estado' then for _,id in ipairs(ids) do local p=reports[id]; if p then print(id,p.x,p.y,p.z,p.fuel,p.error or 'OK') else print(id,'sin respuesta') end; send(id,{kind='status'}) end elseif c=='salir' then stop(); return else print('Orden desconocida') end end end)
