local function closeCase(h)
    h.punch() h.tick() h.ko() h.tick()
end
check("A brand new wanted case must have the same two participants",function()
    local h=fakeHost() h.linked=false h.start() closeCase(h)
    eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
    eq(h.sim.skips,1)
    eq(h.current.title,"Statement recorded")
end)
check("Each additional active case prevents a correction or search write",function()
    for _,field in ipairs({"secondary","tertiary"}) do
        local h=fakeHost() h.start() h[field]=345 closeCase(h)
        h.lost=true h.tick()
        eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
        eq(h.write("_SET_INCIDENT_LAST_SEEN_COORDS"),nil)
    end
end)
check("A clerk returning fire is never assigned the robber's role",function()
    local c,f,step,a,w,cop=fixture()
    a.armed=true a.aim=true
    step({robbery()})
    w.armed=true w.shot=true
    local cmds=step({hit(w.id,a.id,{gun=true})},nil,1.3)
    eq(c.cases[w.id],nil)
    eq(find(cmds,"engage"),nil)
    eq(c.cases[a.id].victims[w.id],w.key)
end)
check("First shots in the same frame are insufficient to accuse either civilian",function()
    local c,f,step,a,w,cop=fixture()
    a.shot=true a.armed=true w.shot=true w.armed=true
    local cmds=step({hit(w.id,a.id,{gun=true}),hit(a.id,w.id,{gun=true})})
    eq(#cmds,0) eq(next(c.cases),nil)
end)
check("An officer can still respond to a visible active shooter",function()
    local h=fakeHost() h.start()
    h.a.armed=true h.a.aim=true h.a.aimAt=h.w.id h.a.shot=true h.tick()
    local args=h.write("TASK_COMBAT_PED")
    eq(args[1],h.c.id) eq(args[2],h.a.id)
    eq(h.write("TASK_ARREST_PED"),nil)
end)
check("A grateful witness speaks up only after observing both parts of the fight",function()
    local c,f,step,a,w,cop,mem=fixture()
    mem:record(w,797,2,"help")
    cop.blind=true step({attack()})
    cop.blind=false a.down=true wanted(f)
    local response,note=step({counter()})
    eq(find(response,"correct").target,a.id)
    eq(c.cases[a.id].volunteer,true)
    assert(note.text:find("witness"))
end)
check("Another eyewitness can corroborate when the closest witness missed the start",function()
    local c,f,step,a,w,cop=fixture()
    local b=person("second",10)
    table.insert(f.list,b) f.actors[b.id]=b
    cop.blind=true w.blind=true step({attack()})
    cop.blind=false w.blind=false a.down=true wanted(f)
    step({counter()})
    eq(find(step({},"witness"),"correct").target,a.id)
    eq(c.cases[a.id].backing,b.id)
end)
check("A witness who left or was replaced cannot corroborate",function()
    local c,f,step,a,w,cop=fixture()
    cop.blind=true step({attack()}) cop.blind=false a.down=true wanted(f)
    step({counter()})
    w.key="p:replacement"
    local cmds,note=step({},"witness")
    eq(note.tag,"missing") eq(find(cmds,"correct"),nil)
end)
check("The game can report a discovery without an eyewitness or a new task",function()
    local h=fakeHost() h.c.blind=true h.start()
    h.incident=901 h.tick()
    eq(h.current.title,"Dispatch") assert(h.current.body:find("No local eyewitness"))
    eq(#h.writes,0)
end)
check("An active witness flag is distinct from seeing a confirmed suspect",function()
    local h=fakeHost() h.c.blind=true h.start()
    h.incident=901 h.witnesses=true h.tick()
    assert(h.current.body:find("Witness activity"))
    eq(#h.writes,0)
end)
check("A close camera warning never interrupts the officer or creates a crime",function()
    local h=fakeHost() h.c.pos.x=3 h.camera=true h.start()
    eq(h.current.title,"Officer  /  Keep back")
    for i=1,28 do h.tick() end
    eq(#h.writes,0) eq(#h.notices,1)
end)
check("Crowding alone can cause a warning but cannot erase a crime",function()
    local h=fakeHost() h.a.pos.x=1.1 h.start()
    for i=1,15 do h.tick() end
    eq(h.current.title,"Give them space")
    h.stars=1 h.incident=11 h.tick("7")
    eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
end)
check("After carjacking a returning rival remembers the car and accepts an apology",function()
    local h=fakeHost() h.a.identity=738 h.start()
    h.p.jacking=true h.p.jackTarget=h.a.id h.tick() h.unload("removed")
    local saved=h.storage.fw1_story1.people["p:0xp:738"]
    eq(saved.reason,"car")
    local r=fakeHost() r.storage=h.storage r.a.identity=738 r.hour=10 r.start()
    eq(r.current.title,"Old grudge") assert(r.current.body:find("my car"))
    r.tick("7") eq(r.current.title,"Apology")
    eq(r.write("TASK_ARREST_PED"),nil)
    r.unload("removed")
    eq(r.storage.fw1_story1.people["p:0xp:738"].score,0)
end)
check("An NPC memory does not cross protagonists",function()
    local h=fakeHost() h.a.identity=7 h.p.identity=1 h.start()
    h.a.hp-=6 h.a.last=h.p.id h.tick() h.unload("removed")
    local r=fakeHost() r.storage=h.storage r.a.identity=7 r.p.identity=2 r.hour=10 r.start()
    eq(r.current.title,"Fair Witness  /  Ready") eq(#r.writes,0)
end)
check("A non-witnessed mission NPC or partner is never given a script task",function()
    for _,mode in ipairs({"mission","partner","officer","injured"}) do
        local h=fakeHost()
        if mode=="mission" then h.a.mission=true
        elseif mode=="partner" then h.ally=h.a.id
        elseif mode=="officer" then h.c.mission=true
        elseif mode=="injured" then h.c.down=true end
        h.start() h.punch() h.tick()
        eq(#h.writes,0,mode)
    end
end)
check("Fresh steering away from an impact loses any shove credit",function()
    local h=fakeHost()
    local first=h.new("r",-7,1) local second=h.new("s",0,1)
    first.vehicle=true second.vehicle=true first.driver=h.a.id second.driver=h.p.id
    h.a.car=first.id h.p.car=second.id h.a.foot=false h.p.foot=false
    h.a.pos.x=-7 first.vx=9 h.start()
    second.last=first.id second.collision=true second.vx=4 second.speed=4 h.tick()
    second.vx=0 second.vy=9 second.speed=9
    h.w.last=second.id h.w.hp=80 h.stars=1 h.incident=22 h.tick()
    eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
    eq(h.current.title,"Separate offense")
end)
check("A missing observation native pauses the mod instead of guessing",function()
    for _,call in ipairs({"IS_ENTITY_DEAD","IS_PED_ARMED","GET_ENTITY_HEALTH","GET_PLAYER_WANTED_LEVEL",
        "IS_LAW_INCIDENT_ACTIVE","_GET_WANTED_INCIDENT_FOR_PED","IS_PLAYER_SWITCH_IN_PROGRESS"}) do
        local h=fakeHost() h.fail=call h.start() closeCase(h)
        eq(#h.writes,0,call)
    end
end)
check("A dropped UI contact is re-registered after a game reload",function()
    local h=fakeHost() h.start()
    local old=h.v.gameui.phone_contact_poll
    h.contact=0
    h.v.gameui.phone_contact_poll=function() return false,"not_found" end
    h.tick()
    h.v.gameui.phone_contact_poll=old
    for i=1,10 do h.tick() end
    eq(h.contact,1)
end)
check("Subtitle fallback keeps all three statement controls visible",function()
    local h=fakeHost() h.gameui=false
    h.v.subtitle={show=function(body) h.label=body return 8 end,clear=function() h.label=nil end}
    h.start() h.c.blind=true h.punch() h.tick() h.c.blind=false h.ko() h.tick()
    assert(h.label:find("7 Explain") and h.label:find("8 Ask") and h.label:find("9 Decline"))
    h.tick("8") eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION")[3],h.a.id)
end)
check("A full crowd and held trigger stay within the configured scene scan rate",function()
    local h=fakeHost()
    for i=1,28 do h.new(string.char(64+i),i+5) end
    h.start() h.p.armed=true h.p.shot=true
    for i=1,120 do h.tick(nil,1/60) end
    eq(h.sim.count,Config.scanLimit)
    assert(h.calls.GET_PED_NEARBY_PEDS<=1+math.ceil(2/Config.sample))
    eq(#h.writes,0)
end)
