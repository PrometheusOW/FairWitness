local passed,failed=0,0
local function check(name,run)
    local ok,err=pcall(run)
    if ok then
        passed+=1
        report("PASS  "..name)
    else
        failed+=1
        report("FAIL  "..name.."  "..tostring(err))
    end
end
local function eq(actual,expected,why)
    assert(actual==expected,(why or "mismatch")..": expected "..tostring(expected)..", got "..tostring(actual))
end
local function find(commands,kind)
    for _,c in ipairs(commands) do if c.kind==kind then return c end end
end
local function person(id,x,properties)
    local a={id=id,key="p:test:"..id,dist=x,pos={x=x,y=10,z=0},model="ped:"..id,player=id=="me",safe=id~="me",foot=true,dead=false,
        cop=false,ally=false,mission=false,down=false,cuffs=false,shot=false,melee=false,armed=false,aim=false,
        speed=0,flee=false,scared=false,hp=100}
    for k,v in pairs(properties or {}) do a[k]=v end
    return a
end
local function fixture()
    local mem=Memory.new(Config)
    local c=Policy.new(Config,mem)
    local p=person("me",0)
    local a=person("attacker",2)
    local w=person("vendor",4)
    local cop=person("cop",6,{cop=true})
    local f={now=100,hours=800,list={p,a,w,cop},actors={},me=p,validLaw=true,active=false,incident=-1,
        wanted=0,lost=false,arrest=false,events={},baseline=true}
    for _,v in ipairs(f.list) do f.actors[v.id]=v end
    f.sees=function(x,y) return not x.blind and not y.hidden and not x.down end
    local function step(events,key,dt)
        f.now+=dt or 0.15
        f.events=events or {}
        return c:step(f,key)
    end
    step()
    return c,f,step,a,w,cop,mem
end
local function wanted(f,severity,id)
    f.wanted=severity or 1
    f.incident=id or 40
    f.active=true
end
local function hit(by,to,extra)
    local e=extra or {}
    e.by,e.to,e.kind=by,to,"hit"
    return e
end
local function attack() return hit("attacker","me") end
local function counter(extra) return hit("me","attacker",extra) end
local function robbery() return {kind="threat",by="attacker",to="vendor",gun=true} end
