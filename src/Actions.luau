-- The only game writes. Always revalidate handles on the script tick.
-- No global wanted reset, invincibility, task clearing or relationship overrides.
local Actions={}
local function distance(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
function Actions.apply(n,f,cmd)
    local call=n.call
    local actor=f.actors[cmd.actor]
    local other=f.actors[cmd.target]
    if not actor or not n.live(actor.id) or call("ped")~=f.me.id then return false,"stale actor" end
    if cmd.target and (not other or not n.live(other.id)) then return false,"stale target" end
    local a,b=actor.id,cmd.target
    local kind=cmd.kind
    if kind=="correct" or kind=="lastSeen" then
        if not actor.player or a~=f.me.id or f.arrest or not f.validLaw or not f.active
            or f.additional or call("incident",a,1,false)~=-1 or call("incident",a,2,false)~=-1
            or not cmd.incident or cmd.incident<0 or cmd.incident~=f.incident
            or call("incident",a,0,false)~=cmd.incident or call("active",a,0,false)~=true then
            return false,"law incident changed"
        end
        if kind=="lastSeen" then
            if call("lost",a)~=true or not cmd.pos then return false,"fresh sighting" end
            return call("lastSeen",cmd.incident,cmd.pos.x,cmd.pos.y,cmd.pos.z)==true
        end
        if not other or other.cop~=false or other.ally or other.player
            or f.wanted>3 or call("stars",a)~=f.wanted or call("lost",a)~=false then
            return false,"conflicting case"
        end
        local origin=n.vector("reportPos",cmd.incident,false)
        local faction=call("faction",a)
        if not faction or faction==0 or faction==-1 or not origin or distance(origin,f.me.pos)>55 then
            return false,"unable to match local report"
        end
        -- Verify a crime record for this exact actor pair and faction.
        -- Never fall back to a nil target or a global wanted-level write.
        if call("linked",a,faction,b,false)~=true then return false,"no linked report" end
        return call("correct",a,faction,b)==true
    end
    if kind=="surrender" then
        if not actor.player or not other or not other.cop or not other.safe or other.dist>=10 or f.wanted<1
            or call("stars",a)~=f.wanted or call("incident",a,0,false)~=f.incident or call("cop",b)~=true
            or f.wanted>2 or actor.shot or actor.aim or f.arrest or other.down or not f.sees(other,actor) then return false,"no safe surrender" end
        return call("giveUp",a,4200,b,0,0)==true
    end
    if not actor.safe or call("mission",a)~=false or actor.player or actor.ally or actor.down
        or call("dead",a)~=false or call("down",a)~=false then
        return false,"protected actor"
    end
    if kind=="settle" and actor.foot and actor.cop==false and not actor.melee and not actor.scared
        and not actor.flee and not actor.aim and not actor.shot then
        return call("wait",a,950)==true
    elseif kind=="dispatch" and not actor.cop and f.wanted==0 and cmd.pos then
        -- Ask the game's dispatch service for a single on-foot response. It may decline.
        local p=cmd.pos
        local spot=n.vector("nav",p.x+28,p.y+18,p.z,10,0)
        if not spot or distance(spot,p)<18 or distance(spot,p)>48 or math.abs(spot.z-p.z)>6 then
            return false,"no safe response point"
        end
        return call("dispatch",spot.x,spot.y,spot.z,p.x,p.y,p.z,10,a,0,false)==true,"dispatch request"
    end
    if not actor.cop or call("cop",a)~=true or not actor.foot or actor.flee or actor.aim or actor.shot
        or not other or actor.melee or f.arrest then return false,"officer unavailable" end
    if kind=="approach" and other.player and f.wanted==0 then
        return call("approach",a,b,6000,3.8,1.3)==true
    end
    if other.player or other.ally or other.cop~=false or not other.safe or other.down
        or call("mission",b)~=false or call("cop",b)~=false or not f.sees(actor,other) then
        return false,"unsafe target"
    end
    if kind=="arrest" then return call("arrest",a,b)==true end
    if kind=="engage" and other.armed and other.shot
        and not (other.flee or other.scared or other.cuffs) then
        return call("engage",a,b,0,0,0,0)==true
    end
    return false,"no applicable action"
end
return Actions
