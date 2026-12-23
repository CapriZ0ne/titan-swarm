-- TITAN SWARM 1.4 Combat Lock
local core=6
local homes={[11]=0,[7]=-2,[10]=-4}
local id=os.getComputerID()
assert(homes[id], 'ID no calibrado')
rednet.open('right')
local x,y,z,dir=homes[id],-6,5,0 -- sur, oeste, norte, este
local dx,dz={[0]=0,[1]=-1,[2]=0,[3]=1},{[0]=1,[1]=0,[2]=-1,[3]=0}
local goal,last=nil,0
local hits=0
local state='IDLE'
local misses=0
local lastStatus=0
local file='titan_position'
if fs.exists(file) then local f=fs.open(file,'r'); local p=textutils.unserialize(f.readAll()); f.close(); if p then x,y,z,dir=p.x,p.y,p.z,p.dir end end
local function save() local f=fs.open(file,'w'); f.write(textutils.serialize({x=x,y=y,z=z,dir=dir})); f.close() end
local function face(d) while dir~=d do if (d-dir)%4==3 then if not turtle.turnLeft() then return false end; dir=(dir+3)%4 else if not turtle.turnRight() then return false end; dir=(dir+1)%4 end; save() end return true end
local function status(err) rednet.send(core,{kind='status',x=x,y=y,z=z,dir=dir,fuel=turtle.getFuelLevel(),error=err,hits=hits,state=state},'titan') end
local blocked,visited={},{}
local function key(a,b,c) return a..','..b..','..c end
local function distance(a,b,c,g) return math.abs(a-g.x)+math.abs(b-g.y)+math.abs(c-g.z) end
local function route(g)
 local q, seen = {{x=x,y=y,z=z,cost=0}}, {}
 local best=nil
 for i=1,160 do
  if #q==0 then break end
  table.sort(q,function(a,b) return a.cost+distance(a.x,a.y,a.z,g)<b.cost+distance(b.x,b.y,b.z,g) end)
  local n=table.remove(q,1)
  local k=key(n.x,n.y,n.z)
  if not seen[k] then
   seen[k]=true
   if n.first and (not best or distance(n.x,n.y,n.z,g)<distance(best.x,best.y,best.z,g)) then best=n end
   if distance(n.x,n.y,n.z,g)==0 then return n.first end
   for d=0,5 do
    local a,b,c=n.x+(dx[d] or 0),n.y+(d==4 and 1 or d==5 and -1 or 0),n.z+(dz[d] or 0)
    local nk=key(a,b,c)
    if not seen[nk] and (blocked[nk] or 0)<=os.clock() and math.abs(b-g.y)<=2 and math.abs(a-x)+math.abs(c-z)<=10 then
     q[#q+1]={x=a,y=b,z=c,cost=n.cost+1,first=n.first or d}
    end
   end
  end
 end
 return best and best.first
end
local function step(g)
 local a,b,c=(g.fx or g.tx or g.x)-(x+0.5),(g.fy or g.ty or g.y)-y,(g.fz or g.tz or g.z)-(z+0.5)
 local range=math.sqrt(a*a+c*c)
 if g.attack and range<=3.5 and math.abs(b)<=3 then
  state='COMBAT'
  local d=math.abs(a)>math.abs(c) and (a>0 and 3 or 1) or (c>0 and 0 or 2)
  if misses%4==3 and math.abs(a)>0.15 and math.abs(c)>0.15 then
   d=math.abs(a)>math.abs(c) and (c>0 and 0 or 2) or (a>0 and 3 or 1)
  end
  local ok,err
  if range<0.8 and math.abs(b)>0.8 then
   if b>0 then ok,err=turtle.attackUp() else ok,err=turtle.attackDown() end
  elseif face(d) then ok,err=turtle.attack() end
  if ok then hits=hits+1; misses=0; return nil end
  misses=misses+1
  if g.hold or misses<8 then return err or 'buscando alcance' end
  misses=0
  state='ADJUST'
  local nd=d
  if range<1.2 then nd=(d+1)%4 end
  local nx,nz=x+dx[nd],z+dz[nd]
  if (blocked[key(nx,y,nz)] or 0)<=os.clock() and face(nd) then
   local moved=turtle.forward()
   if moved then x,z=nx,nz; save() else blocked[key(nx,y,nz)]=os.clock()+3 end
  end
  return 'reajuste'
 end
 if g.hold then state='HOLD'; return 'fuera de alcance' end
 misses=0
 state=g.attack and 'CHASE' or 'RETURN'
 local dest={x=g.x,y=g.y,z=g.z}
 if g.attack and x==g.x and y==g.y and z==g.z then
  local options={}
  for d=0,3 do
   local nx,nz=x+dx[d],z+dz[d]
   if (blocked[key(nx,y,nz)] or 0)<=os.clock() then
    options[#options+1]={x=nx,y=y,z=nz,score=math.abs(nx-g.tx)+math.abs(nz-g.tz)+2*(visited[key(nx,y,nz)] or 0)}
   end
  end
  table.sort(options,function(a,b) return a.score<b.score end)
  if options[1] then dest=options[1] else return 'sin posicion alternativa' end
 end
 if x==dest.x and y==dest.y and z==dest.z then return nil end
 local d=route(dest)
 if d==nil then return 'ruta bloqueada' end
 local nx,ny,nz=x+(dx[d] or 0),y+(d==4 and 1 or d==5 and -1 or 0),z+(dz[d] or 0)
 local ok,err
 if d==4 then ok,err=turtle.up() elseif d==5 then ok,err=turtle.down() elseif face(d) then ok,err=turtle.forward() end
 if ok then x,y,z=nx,ny,nz; visited[key(x,y,z)]=(visited[key(x,y,z)] or 0)+1; save()
 else blocked[key(nx,ny,nz)]=os.clock()+5; return err or 'movimiento bloqueado' end
end
save(); print('TITAN '..id..' v1.4 listo'); status()
parallel.waitForAny(function() while true do local sender,m=rednet.receive('titan'); if sender==core and type(m)=='table' then if m.kind=='stop' then goal=nil; status() elseif m.kind=='goal' then goal=m; last=os.clock() elseif m.kind=='status' then status() end end end end,function() while true do if goal and os.clock()-last<3 then local err=step(goal); if os.clock()-lastStatus>=0.5 then status(err); lastStatus=os.clock() end else state='IDLE'; misses=0; if os.clock()-lastStatus>=1 then status(); lastStatus=os.clock() end end; sleep(0.05) end end)
