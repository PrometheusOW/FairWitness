-- Build a short-lived view of a free-roam scene from native observations.
local World={}
World.__index=World

local function distance(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end

local function hours(n,elapsed)
    local year,month,day,h=n.call("year"),n.call("month"),n.call("day"),n.call("hour")
    if not year or not month or not day or not h or year<1 or year>9999
        or month<0 or month>11 or day<1 or day>31 or h<0 or h>23 then
        return elapsed/120
    end
    local prev=year-1
    local days=365*prev+math.floor(prev/4)-math.floor(prev/100)+math.floor(prev/400)
    days+=({0,31,59,90,120,151,181,212,243,273,304,334})[month+1]+day
    if month>=2 and year%4==0 and (year%100~=0 or year%400==0) then days+=1 end
    return days*24+h
end

function World.new(n,cfg)
    return setmetatable({n=n,cfg=cfg, identity=0, previous=nil, nextDate=0, failures=0},World)
end

local function identity(n,id)
    local pc=n.call("person",id)
    if n.valid(pc) then
        local key=n.call("personId",pc)
        if key and key~=0 then return tostring(key) end
    end
end

local function driver(n,car)
    if n.valid(car) and n.live(car) and n.call("isCar",car) then
        local d=n.call("driver",car,-1)
        if n.live(d) and n.call("isPed",d) then return d end
    end
end

function World:sample(me,now,shot)
    local n,prev=self.n,self.previous
    if prev and (prev.me.id~=me or now-prev.now>1.0 or now<prev.now) then prev=nil end
    local p=n.vector("pos",me,true)
    local wanted=n.call("stars",me)
    local function noData()
        self.failures+=1
        self.previous=nil
        return nil
    end
    if not p or not wanted or wanted<0 or wanted>6 then return noData() end
    local nearby=n.peds(me)
    if not nearby then return noData() end
    local partner=n.call("partner")
    local active=n.call("active",me,0,false)
    local incident=n.call("incident",me,0,false)
    local secondary=n.call("incident",me,1,false)
    local tertiary=n.call("incident",me,2,false)
    local arrest=n.call("arresting",me,true)
    local lost=if active then n.call("lost",me) else false
    if partner==nil or active==nil or incident==nil or arrest==nil or lost==nil
        or secondary==nil or tertiary==nil then return noData() end
    local f={now=now,actors={},list={},events={},wanted=wanted,incident=incident,validLaw=true,
        active=active==true,arrest=arrest,lost=lost,baseline=prev~=nil,
        additional=secondary~=-1 or tertiary~=-1,
        witnesses=active and n.call("witnesses",me)==true,filming=n.call("camera",me)==true}
    function f.isLinked(id)
        if not active or not n.live(id) then return false end
        local faction=n.call("faction",me)
        return faction~=nil and faction~=0 and faction~=-1 and n.call("linked",me,faction,id,false)==true
    end
    if now>=self.nextDate or not prev then
        self.hour=hours(n,now)
        self.nextDate=now+1.0
    end
    f.hours=self.hour
    local function actor(id,pos,dist)
        local old=prev and prev.actors[id]
        local model=n.call("model",id)
        if old and old.model~=model then old=nil end
        local isPlayer=id==me
        local a={id=id,pos=pos,dist=dist,player=isPlayer,model=model,ally=id==partner,
            cop=not isPlayer and n.call("cop",id), mission=not isPlayer and n.call("mission",id),
            hp=n.call("health",id), dead=n.call("dead",id), foot=n.call("foot",id),
            flee=n.call("flee",id), aim=n.call("aim",id),shot=(isPlayer and shot) or n.call("shot",id),
            melee=n.call("melee",id), armed=n.call("gun",id,4),cuffs=n.call("cuffs",id),
            scared=n.call("scared",id), speed=n.call("speed",id) or 0 }
        local down=n.call("down",id)
        a.down=a.dead or a.cuffs or down or (a.hp and a.hp<=0)
        a.incomplete=a.dead==nil or a.hp==nil or a.cop==nil or a.mission==nil or down==nil or a.foot==nil
            or a.melee==nil or a.aim==nil or a.shot==nil or a.armed==nil or a.cuffs==nil or a.scared==nil or a.flee==nil
        a.safe=not a.ally and not isPlayer and not a.mission and not a.incomplete and not a.down
        if a.foot==false then
            local car=n.call("vehicle",id,false)
            if n.live(car) and n.call("isCar",car) and driver(n,car)==id then a.car=car end
        end
        if old then
            a.key=old.key
        elseif isPlayer then
            a.key=identity(n,id) or tostring(model or "local")
        else
            local persistent=identity(n,id)
            self.identity+=1
            a.key=if persistent then "p:"..f.me.key..":"..persistent else "s:"..self.identity
        end
        -- A nil query is uncertainty, never permission to intervene.
        f.actors[id]=a
        table.insert(f.list,a)
        return a
    end
    f.me=actor(me,p,0)
    if f.me.incomplete then return noData() end
    self.failures=0
    local ranked={}
    for _,id in ipairs(nearby) do
        local pos=n.vector("pos",id,true)
        local d=pos and distance(pos,p)
        if d and d<self.cfg.scanRadius then
            table.insert(ranked,{id=id,pos=pos,d=d,rank=d-(n.call("cop",id) and 25 or 0)})
        end
    end
    table.sort(ranked,function(a,b) return a.rank<b.rank end)
    for i=1,math.min(#ranked,self.cfg.scanLimit) do
        local entry=ranked[i]
        actor(entry.id,entry.pos,entry.d)
    end
    local vision={}
    function f.sees(a,b)
        if not a or not b or a.incomplete or b.incomplete then return false end
        if a==b then return true end
        if a.down or distance(a.pos,b.pos)>(a.cop and 42 or 24) then return false end
        local per=vision[a.id] or {}
        vision[a.id]=per
        if per[b.id]==nil then
            local dir=a.facing or n.vector("face",a.id)
            a.facing=dir
            local dx,dy=b.pos.x-a.pos.x,b.pos.y-a.pos.y
            local facing=dir and dx*dir.x+dy*dir.y >= 0.17*math.sqrt(dx*dx+dy*dy)
            per[b.id]=facing==true and n.call("sight",a.id,b.id,true,false)==true
        end
        return per[b.id]
    end
    local function event(kind,a,b,extra)
        local e=extra or {}
        e.kind,e.by,e.to=kind,a.id,b and b.id
        table.insert(f.events,e)
    end
    -- Never infer an attack from a stale last-damager reference alone.
    local function before(a)
        local h=prev and prev.actors[a.id]
        if h and h.model==a.model then return h end
        return nil
    end
    local pushes={}
    for _,a in ipairs(f.list) do
        local old=before(a)
        if a.car then
            local car=a.car
            a.carHealth=n.call("health",car)
            a.carSource=n.call("last",car)
            a.carSpeed=n.call("speed",car) or 0
            a.velocity=n.vector("ram",car,0)
            a.carPos=n.vector("pos",car,true)
            if old and old.car==car then
                if old.pushed and now-old.pushed.at<=1.4 and a.carSpeed>0.8 and a.velocity then
                    local push=old.pushed
                    local along=a.velocity.x*push.x+a.velocity.y*push.y
                    if along>0.65*a.carSpeed and a.carSpeed<push.maxSpeed then a.pushed=push end
                end
                local damage=a.carHealth and old.carHealth and a.carHealth<old.carHealth
                local newSource=n.valid(a.carSource) and a.carSource~=old.carSource
                if (newSource or damage) and n.call("collided",car) then
                    local instigator=driver(n,a.carSource)
                    local other=instigator and f.actors[instigator]
                    local was=other and before(other)
                    if other and other~=a and was and was.car==a.carSource and was.velocity
                        and was.carPos and old.carPos and old.velocity then
                        local dx,dy=old.carPos.x-was.carPos.x,old.carPos.y-was.carPos.y
                        local d=math.max(0.1,math.sqrt(dx*dx+dy*dy))
                        local incoming=(was.velocity.x*dx+was.velocity.y*dy)/d
                        local outgoing=(old.velocity.x*dx+old.velocity.y*dy)/d
                        if incoming>4 and incoming-outgoing>3 and outgoing>=-0.8 and d<14 then
                            a.pushed={by=other.id,key=other.key,at=now,x=dx/d,y=dy/d,maxSpeed=incoming+3}
                            table.insert(pushes,{other,a})
                        end
                    end
                end
            end
        end
        if not a.down and not a.cop and not a.ally and not a.incomplete then
            a.jacking=n.call("jack",a.id)
            if a.jacking then
                local b=f.actors[n.call("victim",a.id)]
                if b then event("jack",a,b) end
            end
            if a.player then
                a.stealing=n.call("stealing",a.id)
                if a.stealing==nil or a.jacking==nil then f.uncertain=true end
                if old and a.stealing and not old.stealing and not a.jacking then event("theft",a,nil) end
            end
            if (a.aim or a.shot) and a.armed then
                for _,b in ipairs(f.list) do
                    if a~=b and not b.down and distance(a.pos,b.pos)<35 and n.call("target",a.id,b.id,true) then
                        event("threat",a,b,{gun=true,firing=a.shot==true})
                        break
                    end
                end
            end
        end
    end
    for _,pair in ipairs(pushes) do event("ram",pair[1],pair[2]) end
    for _,b in ipairs(f.list) do
        local old=before(b)
        if old and old.hp and b.hp and (b.hp<old.hp or (b.down and not old.down and not b.cuffs)) then
            local source=n.call("last",b.id)
            local a=f.actors[source]
            if b.incomplete or (a and a.incomplete) then
                f.uncertain=true
            elseif a and a~=b and not a.cop and not a.ally then
                local was=before(a)
                local gun=a.shot or (was and was.shot) or (a.armed and not a.melee and (a.aim or distance(a.pos,b.pos)>3))
                event("hit",a,b,{gun=gun==true,after=old.down or old.flee or old.scared or old.cuffs})
            elseif n.live(source) and n.call("isCar",source) then
                local d=driver(n,source)
                local carActor=d and f.actors[d]
                if carActor then
                    local push=carActor.pushed
                    local cause=push and f.actors[push.by]
                    if cause and cause.key~=push.key then cause=nil end
                    event("collision",cause or carActor,b,{pushed=if cause then d else nil})
                    carActor.pushed=nil
                end
            elseif f.me.shot or f.me.melee then
                f.uncertain=true
            end
        end
        if b~=f.me and b.safe and b.foot and f.me.foot and b.dist<1.6 and not (b.melee or f.me.melee)
            and not (b.flee or b.scared or b.armed) and (not old or b.hp==old.hp)
            and not (b.aim or f.me.aim or b.shot or f.me.shot) and f.me.speed<2.8
            and n.call("touch",me,b.id) then
            b.touching=true
            if old and not old.touching then event("bump",f.me,b) end
            -- A little extra space can prevent an argument even without a shove.
        elseif old and b.safe and not b.cop and not b.armed and b.foot and f.me.foot
            and b.dist<1.25 and f.me.speed<0.7 and b.speed<0.7 and not (b.flee or b.scared)
            and not old.touching and f.sees(b,f.me) then
            b.crowded=old.crowded or now
            b.warned=old.warned
            if now-b.crowded>=2.0 and not b.warned then
                b.warned=true
                event("space",f.me,b)
            end
        end
    end
    -- Only the previous sample is kept. LOS is recomputed for the new scene.
    self.previous={actors=f.actors,me=f.me,now=f.now}
    return f
end

return World
