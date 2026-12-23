check("A witness who sees only the pedestrian impact cannot certify a shove",function()
    local c,f,step,a,w,cop=fixture()
    cop.blind=true w.blind=true
    step({{kind="ram",by=a.id,to=f.me.id}})
    wanted(f) cop.blind=false w.blind=false
    local cmds,note=step({{kind="collision",by=a.id,to=w.id,pushed=f.me.id}})
    eq(find(cmds,"correct"),nil)
    eq(note.tag,"interview")
    local nextCommands,reply=step({},"explain")
    eq(reply.tag,"unconfirmed")
    eq(find(nextCommands,"correct"),nil)
end)
check("A civilian who sees both impacts can corroborate when a patrol arrives late",function()
    local c,f,step,a,w,cop=fixture()
    local bystander=person("bystander",8)
    table.insert(f.list,bystander) f.actors[bystander.id]=bystander
    cop.blind=true
    step({{kind="ram",by=a.id,to=f.me.id}})
    wanted(f) cop.blind=false
    local cmds=step({{kind="collision",by=a.id,to=w.id,pushed=f.me.id}})
    eq(find(cmds,"correct"),nil)
    eq(find(step({},"witness"),"correct").target,w.id)
end)
check("A driver who bumps a parked car is not enough to clear another case",function()
    local c,f,step,a=fixture()
    wanted(f)
    local cmds=step({{kind="ram",by=a.id,to=f.me.id}})
    eq(find(cmds,"correct"),nil)
end)
check("A bystander on foot needs a linked report and a direct patrol sighting",function()
    for _,mode in ipairs({"verified","unlinked","unseen","oldcase"}) do
        local h=fakeHost()
        local car=h.new("r",2,1) car.vehicle=true car.driver=h.a.id
        h.a.foot=false h.a.car=car.id
        if mode=="oldcase" then h.stars=1 h.incident=21 end
        h.start()
        h.w.hp=80 h.w.last=car.id h.stars=1 h.incident=21
        h.linked=mode~="unlinked" h.c.blind=mode=="unseen"
        h.tick()
        local cmd=h.write("_CLEAR_PED_CRIMES_FOR_FACTION")
        if mode=="verified" then eq(cmd[3],h.w.id) else eq(cmd,nil,mode) end
    end
end)
