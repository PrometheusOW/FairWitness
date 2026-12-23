-- VISE 0.9.7 can report false for control during normal gameplay.
local function activeHost()
    local h=fakeHost()
    h.uptime=600000 h.ticks=12000
    h.control=false h.playing=true h.gameplayCam=true
    h.replies={}
    h.v.subtitle={
        show=function(line,ms)
            assert(ms>=3000 and ms<=5000)
            table.insert(h.replies,line)
            h.text=line
            return #h.replies
        end,
        clear=function(id)
            assert(id>0)
            if id==#h.replies then h.text=nil end
        end,
    }
    return h
end
local function has(h,needle)
    assert(h.text and h.text:find(needle,1,true),tostring(h.text).." / expected "..needle)
end
check("Live VISE false control condition reaches scene data and reports via subtitle",function()
    local h=activeHost() h.start()
    eq(h.sim.mode,"Standby") eq(#h.replies,0)
    h.tick("0") has(h,"Free roam") has(h,"3 people nearby")
    eq(h.contact,1) eq(h.sim.count,3) eq(#h.writes,0)
    assert(h.logs[#h.logs]:find("status / Free roam") and h.logs[#h.logs]:find("subtitle"))
    h.tick("0") eq(#h.replies,2) h.unload("removed") eq(h.text,nil)
end)
check("Status and 911 pressed on adjacent frames get distinct replies",function()
    local h=activeHost() h.c.gone=true h.start()
    h.tick("0") has(h,"Status")
    h.tick("6",0.016) has(h,"911") has(h,"No unit sent")
    eq(#h.replies,2) eq(#h.writes,0)
    assert(h.logs[#h.logs]:find("call / No identified threat"))
    h.tick("6") has(h,"Please wait")
    h.tick("0") has(h,"Status") eq(#h.replies,4)
end)
check("A 911 request can wake standby and approach only once",function()
    local h=activeHost() h.c.pos.x=17 h.start()
    h.tick("6") has(h,"nearby officer")
    eq(h.sim.mode,"Free roam") eq(h.contact,1) eq(#h.writes,1)
    eq(h.write("TASK_GO_TO_ENTITY")[2],h.p.id)
    h.tick("6") has(h,"Please wait") eq(#h.writes,1)
end)
check("A held 6 on the script installation frame does not activate or call",function()
    local h=activeHost() local edge=h.v.input.just_pressed
    h.v.input.just_pressed=function(k) return k=="6" end
    h.start() h.v.input.just_pressed=edge h.tick()
    eq(h.sim.mode,"Standby") eq(next(h.calls),nil) eq(#h.replies,0)
end)
check("False control requires every independent player and camera check",function()
    for _,field in ipairs({"playing","gameplayCam","faded","teleport","different","nonplayer"}) do
        local h=activeHost() h.c.pos.x=17 h[field]=not h[field] h.start()
        h.tick("6") has(h,"Control paused") has(h,"No call sent")
        eq(h.contact,0) eq(#h.writes,0) eq(h.calls.GET_PED_NEARBY_PEDS,nil)
        h[field]=not h[field] h.tick()
        eq(h.sim.mode,"Free roam") eq(#h.writes,0)
    end
end)
check("Missing control or alternate checks never authorize intervention",function()
    for _,name in ipairs({"IS_PLAYER_CONTROL_ON","IS_PLAYER_PLAYING","GET_PLAYER_PED",
        "IS_PED_A_PLAYER","IS_GAMEPLAY_CAM_RENDERING","IS_SCREEN_FADED_OUT","IS_PLAYER_TELEPORT_ACTIVE"}) do
        local h=activeHost() h.fail=name h.start() h.tick("0")
        has(h,"Control paused") eq(h.contact,0) eq(#h.writes,0)
    end
end)
check("A live camera never overrides mission, cutscene, death or story restrictions",function()
    for _,field in ipairs({"mission","cutscene","loading","swapping","networked","dead","down"}) do
        local h=activeHost() h.c.pos.x=17
        if field=="dead" or field=="down" then h.p[field]=true else h[field]=true end
        h.start() h.tick("6") eq(h.contact,0) eq(#h.writes,0) eq(h.calls.GET_PED_NEARBY_PEDS,nil)
        assert(h.logs[#h.logs]:find("No call sent"))
        if field=="networked" or field=="loading" then eq(#h.replies,0) end
    end
end)
check("A stopped clock rejects calls without replaying them on resume",function()
    local h=activeHost() h.c.pos.x=17 h.start() h.tick("0")
    h.tick("6",0) has(h,"Game paused") has(h,"No call sent")
    h.tick("0",0) has(h,"Game paused") h.tick()
    eq(#h.writes,0) h.tick("6") eq(#h.writes,1)
end)
check("Unreadable scene feedback is immediate and does not replay a call",function()
    local h=activeHost() h.c.pos.x=17 h.broken="stride" h.start()
    h.tick("6") has(h,"No scene data") has(h,"No call sent")
    h.broken=nil h.tick("0")
    has(h,"Free roam") eq(#h.writes,0)
end)
check("A rejected subtitle uses a native tip even with the overlay off",function()
    local h=activeHost() h.v.subtitle.show=function() return 0,"denied" end
    h.start() h.tick("0") eq(h.current.kind,"tip")
    assert(h.current.body:find("Free roam") and h.logs[#h.logs]:find(" / tip"))
    h.tick("6") assert(h.current.title:find("911"))
end)
check("When both UI methods fail there is still a log for each key",function()
    local h=activeHost() h.v.subtitle.show=function() error("rejected") end h.gameui=false
    h.start() h.tick("0") assert(h.logs[#h.logs]:find("status / Free roam") and h.logs[#h.logs]:find("HUD fallback"))
    h.tick("6") assert(h.logs[#h.logs]:find("call / ") and h.logs[#h.logs]:find("HUD fallback"))
end)
check("Status never replaces the witness choices or conceals a valid response",function()
    local h=activeHost() h.start() h.tick("0") h.c.blind=true h.punch() h.tick()
    h.c.blind=false h.ko() h.tick() eq(h.current.kind,"choice")
    h.tick("0") has(h,"Free roam") eq(h.current.kind,"choice")
    h.tick("8") eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION")[3],h.a.id)
end)
check("Preview reports that a call is simulated and performs no tasks",function()
    local h=activeHost() h.c.pos.x=17 h.start(true)
    h.tick("6") has(h,"Preview") has(h,"911") eq(#h.writes,0)
end)
