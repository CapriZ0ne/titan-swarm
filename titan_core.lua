-- TITAN SWARM 1.4 Combat Lock
local ids={11,7,10}
local homes={[11]=0,[7]=-2,[10]=-4}
assert(os.getComputerID()==6,'CORE debe tener ID 6')
rednet.open('right')
local d=assert(peripheral.wrap('left'),'Detector ausente')
local target,mode=nil,'stop'
local reports={}
local missed=0
local fixedYaw=nil
local targetUUID=nil
local aliases={ignis='cataclysm:ignis',leviatan='cataclysm:the_leviathan',esqueleto='minecraft:skeleton'}
local function send(id,m) rednet.send(id,m,'titan') end
local function stop() for _,id in ipairs(ids) do send(id,{kind='stop'}) end end
local function round(n) return math.floor(n+0.5) end
local function scan() local list,err=d.scanEntities(16); if not list then return nil,err end; local best,dist; for _,e in pairs(list) do if e.name==target and (not targetUUID or e.uuid==targetUUID) then local v=e.x^2+e.y^2+e.z^2; if not dist or v<dist then best,dist=e,v end end end; return best end
local function tick()
 if mode=='return' then for _,id in ipairs(ids) do send(id,{kind='goal',x=homes[id],y=-6,z=5,attack=false}) end; return end
 if mode~='hunt' and mode~='hold' then return end
 local e=scan(); if not e then missed=missed+1; stop(); if missed>=10 then mode='stop'; print('Objetivo perdido. Detenido.') end; return end; missed=0; targetUUID=e.uuid or targetUUID
 local tx,ty,tz=round(e.x),round(e.y+0.5),round(e.z)
 if fixedYaw==nil then fixedYaw=math.rad(e.yaw or 0) end
 local yaw=fixedYaw
 local used={}
 local radius=target=='minecraft:skeleton' and 1 or 2
 for i,id in ipairs(ids) do
  local angle=yaw+math.rad(({180,90,-90})[i]); local gx,gz=tx+round(-math.sin(angle)*radius),tz+round(math.cos(angle)*radius)
  local key=gx..','..gz; if not used[key] then used[key]=true; send(id,{kind='goal',x=gx,y=ty,z=gz,tx=tx,ty=ty,tz=tz,fx=e.x,fy=e.y,fz=e.z,attack=true,hold=mode=='hold'}) else send(id,{kind='stop'}) end
 end
end
print('TITAN CORE v1.4 listo. ataca a ignis | asalto a ignis | detente | regresa | estado')
parallel.waitForAny(function() while true do local s,m=rednet.receive('titan'); if homes[s] and type(m)=='table' and m.kind=='status' then m.seen=os.clock(); reports[s]=m end end end,function() while true do local ok,err=pcall(tick); if not ok then stop(); mode='stop'; print(err) end; sleep(0.25) end end,function() while true do write('> '); local c=read():lower(); local hold=c:match('^asalto a (.+) if name then target=aliases[name] or name; missed=0; fixedYaw=nil; targetUUID=nil; mode=hold and 'hold' or 'hunt' elseif c=='detente' then mode='stop'; stop() elseif c=='regresa' then mode='return' elseif c=='estado' then for _,id in ipairs(ids) do local p=reports[id]; if p and os.clock()-(p.seen or 0)<5 then print(id,p.x,p.y,p.z,p.fuel,p.error or 'OK','hits='..tostring(p.hits or 0),p.state or '?') else print(id,'sin respuesta') end; send(id,{kind='status'}) end elseif c=='salir' then stop(); return else print('Orden desconocida') end end end)
); local name=c:match('^ataca a (.+) if name then target=aliases[name] or name; missed=0; fixedYaw=nil; targetUUID=nil; mode='hunt' elseif c=='detente' then mode='stop'; stop() elseif c=='regresa' then mode='return' elseif c=='estado' then for _,id in ipairs(ids) do local p=reports[id]; if p and os.clock()-(p.seen or 0)<5 then print(id,p.x,p.y,p.z,p.fuel,p.error or 'OK','hits='..tostring(p.hits or 0)) else print(id,'sin respuesta') end; send(id,{kind='status'}) end elseif c=='salir' then stop(); return else print('Orden desconocida') end end end)
) or hold; if name then target=aliases[name] or name; missed=0; fixedYaw=nil; targetUUID=nil; mode='hunt' elseif c=='detente' then mode='stop'; stop() elseif c=='regresa' then mode='return' elseif c=='estado' then for _,id in ipairs(ids) do local p=reports[id]; if p and os.clock()-(p.seen or 0)<5 then print(id,p.x,p.y,p.z,p.fuel,p.error or 'OK','hits='..tostring(p.hits or 0)) else print(id,'sin respuesta') end; send(id,{kind='status'}) end elseif c=='salir' then stop(); return else print('Orden desconocida') end end end)
