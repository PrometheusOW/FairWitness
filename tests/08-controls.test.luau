check("VODKA function keys cannot activate the mod or select an action",function()
    local h=fakeHost() h.uptime=75000 h.start()
    for i=1,12 do h.tick("F"..i) end
    eq(h.sim.mode,"Standby") eq(#h.writes,0) eq(next(h.calls),nil)
    h.tick("0") eq(h.sim.mode,"Free roam")
    h.c.pos.x=17
    for i=1,12 do h.tick("F"..i) end
    eq(#h.writes,0) eq(h.current.title,"Fair Witness  /  Status")
end)
check("VODKA trigger pressure and modified number keys stay out of Fair Witness",function()
    local h=fakeHost() h.uptime=61000 h.start()
    for _,mod in ipairs({"U","O","ALT","CTRL","SHIFT"}) do
        h.held=mod h.tick("0") eq(h.sim.mode,"Standby")
    end
    h.held=nil h.tick("0") h.c.pos.x=17
    for _,mod in ipairs({"U","O","ALT","CTRL","SHIFT"}) do
        h.held=mod h.tick("6") eq(#h.writes,0)
    end
    h.held=nil h.tick("6") eq(h.write("TASK_GO_TO_ENTITY")[2],h.p.id)
end)
check("A modified shortcut cannot request surrender or dismiss a witness",function()
    local h=fakeHost() h.start()
    h.c.blind=true h.punch() h.tick() h.c.blind=false h.ko() h.tick()
    h.held="U" h.tick("9") h.tick("8") h.tick("7")
    eq(h.current.kind,"choice")
    eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION"),nil)
    eq(h.write("TASK_HANDS_UP"),nil)
    h.held=nil h.tick("8")
    eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION")[3],h.a.id)
end)
check("Keyboard modifiers do not block gamepad or native UI choices",function()
    local h=fakeHost() h.held="O" h.c.pos.x=16
    h.v.input.pad_is_down=function(k) return k=="BACK" end
    h.v.input.pad_just_pressed=function(k) return k==h.pad end
    h.start() h.pad="DPAD_UP" h.tick()
    eq(h.write("TASK_GO_TO_ENTITY")[2],h.p.id)
    local r=fakeHost() r.held="SHIFT" r.start()
    r.c.blind=true r.punch() r.tick() r.c.blind=false r.ko() r.tick()
    r.answer=2 r.tick() eq(r.write("_CLEAR_PED_CRIMES_FOR_FACTION")[3],r.a.id)
end)
