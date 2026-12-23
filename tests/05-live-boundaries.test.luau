check("Two officers can cover two visible attackers without swapping targets",function()
    local c,f,step,a,w,cop=fixture()
    local b=person("second",6,{armed=true,aim=true,shot=true})
    local secondCop=person("deputy",9,{cop=true})
    f.actors[b.id]=b f.actors[secondCop.id]=secondCop
    table.insert(f.list,b) table.insert(f.list,secondCop)
    local events={attack(),{kind="threat",by=b.id,to=w.id,gun=true,firing=true}}
    local armed=find(step(events),"engage")
    eq(armed.target,b.id)
    local assault=find(step(events,nil,1.1),"arrest")
    eq(assault.target,a.id) assert(assault.actor~=armed.actor)
    eq(#step(events,nil,1.1),0)
end)
check("A blocked view at the closest patrol does not hide a second officer",function()
    local c,f,step,a,w,cop=fixture()
    local deputy=person("other",12,{cop=true})
    f.actors[deputy.id]=deputy table.insert(f.list,deputy)
    cop.blind=true
    eq(find(step({attack()}),"arrest").actor,deputy.id)
end)
check("A visible attacker cannot pull an officer out of an unrelated pursuit",function()
    local c,f,step,a=fixture()
    wanted(f,3) step()
    a.armed=true a.shot=true
    eq(find(step({robbery()}),"engage"),nil)
end)
check("A pending decision stays available while waiting for a late patrol",function()
    local c,f,step,a,w,cop=fixture()
    cop.blind=true step({attack()}) a.down=true wanted(f)
    step({counter()}) step({},nil,24)
    cop.blind=false
    local cmds,note=step()
    eq(note.tag,"interview")
    eq(find(step({},"witness"),"correct").target,a.id)
end)
check("Losing sight, getting in a car or replacing the officer cancels confirmation",function()
    for _,mode in ipairs({"blind","car","replaced","far","stars"}) do
        local c,f,step,a,w,cop=fixture()
        wanted(f) step() step({},"explain")
        if mode=="blind" then cop.blind=true
        elseif mode=="car" then f.me.foot=false
        elseif mode=="replaced" then cop.key="different"
        elseif mode=="far" then cop.dist=12
        else f.wanted=3 end
        step()
        cop.blind=false f.me.foot=true cop.dist=6 f.wanted=1
        eq(find(step({},"explain"),"surrender"),nil,mode)
    end
end)
check("A still-active report gets a follow-up message and no second correction",function()
    local h=fakeHost() h.start() h.punch() h.tick() h.ko() h.tick()
    for i=1,12 do h.tick() end
    eq(h.current.title,"Report still active")
    eq(h.calls._CLEAR_PED_CRIMES_FOR_FACTION,1)
end)
check("No follow-up message after the game releases a player",function()
    local h=fakeHost() h.start() h.punch() h.tick() h.ko() h.tick()
    h.incident=-1 h.stars=0
    for i=1,12 do h.tick() end
    assert(h.current.title~="Report still active")
    eq(h.calls._CLEAR_PED_CRIMES_FOR_FACTION,1)
end)
check("Loading screens and disabled scripts do not affect a police response",function()
    local h=fakeHost() h.loading=true h.start()
    h.punch() h.tick("6") h.ko() h.tick()
    eq(h.contact,0) eq(#h.writes,0)
    local cfg=table.clone(Config) cfg.enabled=false
    local b=fakeHost()
    b.sim=Host.start(b.v,cfg,Native,World,Memory,Policy,Actions,Hud,Interface)
    b.punch() b.callback(0.16)
    eq(#b.writes,0) eq(b.contact,0) eq(next(b.calls),nil)
end)
check("The public evidence event can use JSON-safe hex identifiers",function()
    local h=fakeHost() h.c.blind=true h.w.blind=true h.start()
    h.punch() h.tick() h.ko() h.tick()
    for _,by in ipairs({"bad",string.rep("00",16),string.rep("ff",16),string.rep("z",32)}) do
        h.external({kind="footage",by=by,complete=true})
    end
    h.tick() eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
    h.external({kind="footage",by=string.rep("61",16),complete=true})
    h.tick() eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION")[3],h.a.id)
end)
check("A caller cannot make dispatch accuse the person they just assaulted",function()
    local h=fakeHost() h.c.gone=true h.start()
    h.a.last=h.p.id h.a.hp-=7 h.tick()
    h.punch() h.tick("6")
    eq(h.write("_REQUEST_POLICE_SPAWN_AT_COORDS"),nil)
end)
check("Frame-rate changes preserve a one-frame shot for the next sample",function()
    local h=fakeHost() h.start() h.punch() h.tick()
    h.p.shot=true h.tick(nil,0.015)
    h.p.shot=false h.ko() h.tick()
    eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
    eq(h.current.title,"Separate offense")
end)
