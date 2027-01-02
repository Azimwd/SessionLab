-- Small bounded visual simulation; never computes an authoritative dice result.
local dicePhysics = {}
local meshes={}
function dicePhysics.mesh(sides)
    if meshes[sides] then return meshes[sides] end
    local vertices={}
    local function v(x,y,z) vertices[#vertices+1]={x,y,z} end
    local phi=(1+math.sqrt(5))/2
    if sides==4 then
        v(1,1,1) v(1,-1,-1) v(-1,1,-1) v(-1,-1,1)
    elseif sides==8 then
        v(1,0,0) v(-1,0,0) v(0,1,0) v(0,-1,0) v(0,0,1) v(0,0,-1)
    elseif sides==20 then
        for _,a in ipairs({-1,1}) do for _,b in ipairs({-1,1}) do
            v(0,a,b*phi) v(a,b*phi,0) v(b*phi,0,a)
        end end
    elseif sides==12 then
        for _,a in ipairs({-1,1}) do for _,b in ipairs({-1,1}) do
            for _,c in ipairs({-1,1}) do v(a,b,c) end
            v(0,a/phi,b*phi) v(a/phi,b*phi,0) v(b*phi,0,a/phi)
        end end
    elseif sides==10 or sides==100 then
        v(0,0,1.35) v(0,0,-1.35)
        for i=0,9 do local a=i*math.pi/5 v(math.cos(a),math.sin(a),i%2==0 and .25 or -.25) end
    else
        for _,a in ipairs({-1,1}) do for _,b in ipairs({-1,1}) do for _,c in ipairs({-1,1}) do v(a,b,c) end end end
    end
    local radius=0
    for _,p in ipairs(vertices) do radius=math.max(radius,math.sqrt(p[1]^2+p[2]^2+p[3]^2)) end
    for _,p in ipairs(vertices) do for k=1,3 do p[k]=p[k]/radius end end
    local edges={}
    if sides==10 or sides==100 then
        for i=3,12 do edges[#edges+1]={i,i==12 and 3 or i+1} edges[#edges+1]={i,i%2==1 and 1 or 2} end
    else
        local shortest=10
        for i,p in ipairs(vertices) do for j=i+1,#vertices do local q=vertices[j]
            local distance=(p[1]-q[1])^2+(p[2]-q[2])^2+(p[3]-q[3])^2
            shortest=math.min(shortest,distance)
        end end
        for i,p in ipairs(vertices) do for j=i+1,#vertices do local q=vertices[j]
            local distance=(p[1]-q[1])^2+(p[2]-q[2])^2+(p[3]-q[3])^2
            if distance<shortest*1.01 then edges[#edges+1]={i,j} end
        end end
    end
    meshes[sides]={vertices=vertices,edges=edges}
    return meshes[sides]
end

function dicePhysics.project(point, die)
    local x,y,z=point[1],point[2],point[3]
    local s,c=math.sin(die.rx),math.cos(die.rx) y,z=y*c-z*s,y*s+z*c
    s,c=math.sin(die.ry),math.cos(die.ry) x,z=x*c+z*s,-x*s+z*c
    s,c=math.sin(die.rz),math.cos(die.rz) x,y=x*c-y*s,x*s+y*c
    local perspective=1/(1+z*.2)
    return x*die.r*perspective,y*die.r*perspective,z
end

function dicePhysics.step(dice,dt,width,height)
    for _,d in ipairs(dice) do
        d.age=d.age+dt
        d.vz=d.vz-580*dt
        d.x,d.y,d.z=d.x+d.vx*dt,d.y+d.vy*dt,d.z+d.vz*dt
        if d.z<0 then
            d.z=0 d.vz=math.abs(d.vz)>.8 and math.abs(d.vz)*.43 or 0
            d.vx,d.vy=d.vx*.83,d.vy*.83
        end
        if d.x<d.r or d.x>width-d.r then d.x=math.max(d.r,math.min(width-d.r,d.x)) d.vx=-d.vx*.72 end
        if d.y<d.r or d.y>height-d.r then d.y=math.max(d.r,math.min(height-d.r,d.y)) d.vy=-d.vy*.72 end
        d.vx,d.vy=d.vx*.989,d.vy*.989
        local spin=math.max(.1,math.abs(d.vx)+math.abs(d.vy)+math.abs(d.vz))*.015
        d.rx,d.ry,d.rz=d.rx+spin*dt,d.ry+spin*dt*.8,d.rz+spin*dt*.6
    end
    for i,a in ipairs(dice) do for j=i+1,#dice do local b=dice[j]
        local dx,dy=b.x-a.x,b.y-a.y local distance=math.sqrt(dx*dx+dy*dy)
        local contact=a.r+b.r
        if distance<contact and math.abs(a.z-b.z)<contact and distance>.001 then
            local nx,ny=dx/distance,dy/distance
            local overlap=(contact-distance)/2
            a.x,a.y=a.x-nx*overlap,a.y-ny*overlap b.x,b.y=b.x+nx*overlap,b.y+ny*overlap
            local velocity=(b.vx-a.vx)*nx+(b.vy-a.vy)*ny
            if velocity<0 then
                local impulse=-velocity*.76
                a.vx,a.vy=a.vx-impulse*nx,a.vy-impulse*ny b.vx,b.vy=b.vx+impulse*nx,b.vy+impulse*ny
            end
        end
    end end
    for _,d in ipairs(dice) do
        d.x=math.max(d.r,math.min(width-d.r,d.x))
        d.y=math.max(d.r,math.min(height-d.r,d.y))
    end
end
