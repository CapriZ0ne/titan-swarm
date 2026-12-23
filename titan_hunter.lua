-- TITAN SWARM 1.2 Combat Priority
local core=6
local homes={[11]=0,[7]=-2,[10]=-4}
local id=os.getComputerID()
assert(homes[id], 'ID no calibrado')
rednet.open('right')
local x,y,z,dir=homes[id],-6,5,0 -- sur, oeste, norte, este
local dx,dz={[0]=0,[1]=-1,[2]=0,[3]=1},{[0]=1,[1]=0,[2]=-1,[3]=0}
local goal,last=nil,0
local hits=0
local file='titan_position'
if fs.exists(file) then local f=fs.open(file,'r'); local p=textutils.unserialize(f.readAll()); f.close(); if p then x,y,z,dir=p.x,p.y,p.z,p.dir end end
local function save() local f=fs.open(file,'w'); f.write(textutils.serialize({x=x,y=y,z=z,dir=dir})); f.close() end
local function face(d) while dir~=d do if (d-dir)%4==3 then if not turtle.turnLeft() then return false end; dir=(dir+3)%4 else if not turtle.turnRight() then return false end; dir=(dir+1)%4 end; save() end return true end
local function status(err) rednet.send(core,{kind='status',x=x,y=y,z=z,dir=dir,fuel=turtle.getFuelLevel(),error=err,hits=hits},'titan') end
local function step(g)
 local ok,err
 if g.attack then
  local a,b,c=g.tx-x,g.tz-z,g.ty-y
  if math.abs(a)+math.abs(b)<=3 and math.abs(c)<=1 then
   if a==0 and b==0 and c~=0 then
    if c>0 then ok=turtle.attackUp() else ok=turtle.attackDown() end
   elseif a~=0 or b~=0 then
    local d=math.abs(a)>math.abs(b) and (a>0 and 3 or 1) or (b>0 and 0 or 2)
    if face(d) then ok=turtle.attack() end
   end
   if ok then hits=hits+1; return nil end
  end
 end
 if y<g.y then ok,err=turtle.up(); if ok then y=y+1 end
 elseif y>g.y then ok,err=turtle.down(); if ok then y=y-1 end
 elseif x~=g.x or z~=g.z then
  local d= x~=g.x and (x<g.x and 3 or 1) or (z<g.z and 0 or 2)
  if not face(d) then return 'giro fallido' end
  ok,err=turtle.forward(); if ok then x=x+dx[dir]; z=z+dz[dir] end
 else
  if g.attack then
   if g.ty>y then ok,err=turtle.attackUp() elseif g.ty<y then ok,err=turtle.attackDown() else
    local a,b=g.tx-x,g.tz-z; local d=math.abs(a)>math.abs(b) and (a>0 and 3 or 1) or (b>0 and 0 or 2)
    if not face(d) then return 'giro fallido' end; ok,err=turtle.attack()
   end
   if ok then hits=hits+1; return nil else return err end
  end
  return nil
 end
 if ok then save() else
  if g.attack and y==g.y then
   local a,b=g.tx-x,g.tz-z
   if math.abs(a)+math.abs(b)<=3 then
    local d=math.abs(a)>math.abs(b) and (a>0 and 3 or 1) or (b>0 and 0 or 2)
    if face(d) and turtle.attack() then hits=hits+1; return nil end
   end
  end
  return err
 end
end
save(); print('TITAN '..id..' v1.2 listo'); status()
parallel.waitForAny(function() while true do local sender,m=rednet.receive('titan'); if sender==core and type(m)=='table' then if m.kind=='stop' then goal=nil; status() elseif m.kind=='goal' then goal=m; last=os.clock() elseif m.kind=='status' then status() end end end end,function() while true do if goal and os.clock()-last<3 then local err=step(goal); status(err) end; sleep(0.15) end end)
