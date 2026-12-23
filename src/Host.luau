local Host={}
function Host.start(v,cfg,Native,World,Memory,Policy,Actions,Hud,Interface)
    if not (v.story and v.story.is_mission_active and v.memory and v.memory.read and v.native and
        v.native.handle_valid and v.input and (v.gameui or v.subtitle or v.ui) and v.storage and buffer) then
        v.log("Fair Witness requires a current VISE Luau host with story, native, memory, UI and buffer APIs.")
        return
    end
    local n=Native.new(v)
    local ui=Interface.new(v,cfg)
    local key="fw1_"..cfg.saveSlot..(cfg.observeOnly and "_trial" or "")
    local ok,saved=pcall(v.storage.get,key)
    local memory=Memory.new(cfg,if ok then saved else nil)
    local sim={enabled=cfg.enabled,preview=cfg.observeOnly,mode="Loading",total=0,skips=0}
    -- Installing or reloading a script in the middle of gameplay must not
    -- redirect a patrol, show prompts or register a contact without activation.
    local statsOk,stats=pcall(v.stats)
    local cold=statsOk and type(stats)=="table" and type(stats.uptime_ms)=="number"
        and type(stats.ticks)=="number" and stats.uptime_ms>=0 and stats.uptime_ms<60000
        and stats.ticks>=0 and stats.ticks<1800
    sim.waiting=not cold
    if sim.waiting then sim.mode="Standby" end
    local policy,world=Policy.new(cfg,memory),World.new(n,cfg)
    local elapsed,untilScan,nextSave=0,0,0
    local lastTimer,me,lastPos,lastHour=nil,nil,nil,nil
    local pending,shot,queue,notice=nil,false,{},nil
    local pendingToggle,resetRecords=false,false
    local followup=nil
    local inputNames={"call","explain","witness","leave","status"}
    local pads={call="DPAD_UP",explain="DPAD_RIGHT",witness="DPAD_LEFT",leave="DPAD_DOWN"}
    local keys=cfg.keys
    local function flush()
        if memory.dirty then
            local worked,result=pcall(v.storage.set,key,memory:save())
            if worked and result then memory.dirty=false
            else v.log("Fair Witness: storage unavailable. Keeping session memory.") end
        end
    end
    local function reset(reason)
        ui:closeNotice()
        if me then
            flush()
            policy,world=Policy.new(cfg,memory),World.new(n,cfg)
            local discard={}
            for id in pairs(memory.people) do
                if id:sub(1,2)=="s:" then table.insert(discard,id) end
            end
            for _,id in ipairs(discard) do memory.people[id]=nil end
        end
        me,lastPos,lastHour,notice,lastTimer,pending,shot=nil,nil,nil,nil,nil,nil,false
        queue={}
        followup=nil
        untilScan=0
        sim.mode=reason
    end
    local function status()
        local count=0
        for _ in pairs(n.failed) do count+=1 end
        return string.format("%s | %d people | %d skipped | %d unavailable calls",sim.mode,sim.count or 0,sim.skips,count)
    end
    local function keyboardPressed(keyCode)
        -- Consume the edge while a modifier is held, even if it is released
        -- before the number key. Controller and game UI input stay independent.
        if not v.input.just_pressed(keyCode) then return false end
        for _,modifier in ipairs(cfg.ignoreWhileHeld or {}) do
            if v.input.is_down and v.input.is_down(modifier) then return false end
        end
        return true
    end
    local function inputs()
        local pad=cfg.gamepad and v.input.pad_is_down and v.input.pad_just_pressed and v.input.pad_is_down("BACK")
        if pad then keys={call="View+Up",explain="Right",witness="Left",leave="Down",status=cfg.keys.status}
        else keys=cfg.keys end
        for _,cmd in ipairs(inputNames) do
            local hit=keyboardPressed(cfg.keys[cmd])
            if pad and pads[cmd] and v.input.pad_just_pressed(pads[cmd]) then hit=true end
            if hit and not pending then pending=cmd end
        end
    end
    local function tick(dt)
        elapsed+=math.clamp(dt or 0,0,0.5)
        if pendingToggle then
            pendingToggle=false
            sim.enabled=not sim.enabled
            if not sim.enabled then ui:close() end
            reset(if sim.enabled then "Loading" else "Off")
        end
        if resetRecords then
            resetRecords=false
            memory.people={}
            memory.dirty=true
            flush()
        end
        if elapsed>=nextSave then nextSave=elapsed+5 flush() end
        if not sim.enabled then return end
        if sim.waiting then
            local pressed=keyboardPressed(cfg.keys.status)
            if not sim.primed then
                sim.primed=true
                v.log("Fair Witness: standby tick OK. Press "..cfg.keys.status.." to start or restart the game.")
                return
            end
            if not pressed then return end
            sim.waiting=false
            pending="status"
            v.log("Fair Witness: activated by status key.")
        end
        if not v.native.available() then reset("Waiting for game") return end
        local timer=n.call("clock")
        if not timer then reset("Clock unavailable") return end
        if lastTimer==timer then return end
        if lastTimer and (timer<lastTimer or timer-lastTimer>3000) then reset("World changed") end
        lastTimer=timer
        if n.call("loading")~=false or v.story.is_mission_active()~=false or n.call("cutscene")~=false or n.call("swapping")~=false then
            reset("Story paused")
            return
        end
        local player=n.call("ped")
        local pid=n.call("pid")
        if not n.live(player) or not pid or pid<0 or n.call("control",pid)~=true
            or n.call("dead",player)~=false or n.call("down",player)~=false then
            reset("Control paused")
            return
        end
        if n.call("networked",player)~=0 then reset("Story mode only") return end
        if me and me~=player then reset("Player changed") end
        me=player
        local answer=ui:poll(elapsed)
        if answer then pending=answer end
        inputs()
        shot=shot or n.call("shot",me)==true
        -- A held trigger must not cause full scene scans on every rendered frame.
        -- Latch a one-frame shot for the next sample.
        if elapsed<untilScan and not pending then return end
        untilScan=elapsed+cfg.sample
        local f=world:sample(me,elapsed,shot)
        shot=false
        if not f then
            sim.mode="No scene data"
            notice=nil
            pending=nil
            queue={}
            if world.failures==1 then
                followup=nil
                policy=Policy.new(cfg,memory)
                v.log("Fair Witness: scene data unavailable. No game changes.")
            end
            if world.failures>=3 then
                untilScan=elapsed+2
                policy=Policy.new(cfg,memory)
                notice={title="Fair Witness paused",text="Check scene data, VISE and game build 1.0.2.1."}
            end
            ui:show(notice,keys,elapsed)
            return
        end
        if lastPos and ((lastPos.x-f.me.pos.x)^2+(lastPos.y-f.me.pos.y)^2>150^2 or f.hours<lastHour) then
            reset("Scene changed")
            return
        end
        lastPos,lastHour=f.me.pos,f.hours
        sim.mode=if sim.preview then "Observe only" else "Free roam"
        sim.count=#f.list-1
        for _,e in ipairs(queue) do table.insert(f.events,e) end
        queue={}
        local commands,note=policy:step(f,pending)
        notice=note
        -- Native correction is a request. If the game keeps the wanted case
        -- alive, make that visible and never retry with a broader operation.
        if followup and elapsed>=followup.when then
            if f.active and f.incident==followup.id and f.wanted>0 and not f.arrest then
                policy:note("Report still active","Your account was recorded. Follow the game's police prompts.",8,3.8,"unconfirmed")
                notice=policy.notice
                v.log("Fair Witness: linked report submitted. The same incident is still active.")
            end
            followup=nil
        end
        if pending=="status" then
            policy:note("Fair Witness  /  Status",status(),11,3.8,"status")
            notice=policy.notice
        end
        pending=nil
        for _,cmd in ipairs(commands) do
            sim.total+=1
            if not sim.preview then
                local applied,reason=Actions.apply(n,f,cmd)
                if applied and cmd.kind=="correct" then
                    followup={id=cmd.incident,when=elapsed+1.5}
                elseif not applied then
                    sim.skips+=1
                    if sim.skips<=4 then v.log("Fair Witness: skipped "..cmd.kind.." / "..tostring(reason)) end
                    if cmd.kind=="dispatch" then
                        policy:note("911  /  Request logged","No available response. Get clear of the scene.",9,4,"phone")
                    elseif cmd.kind=="correct" then
                        policy:note("Statement recorded","Could not isolate the report. Existing heat left alone.",9,4,"unconfirmed")
                    end
                    notice=policy.notice
                end
            end
        end
        if sim.total==0 and not sim.welcomed then
            sim.welcomed=true
            policy:note("Fair Witness  /  Ready",string.format("%s Call 911   %s Explain   %s Witness   %s Leave   %s Status",
                cfg.keys.call,cfg.keys.explain,cfg.keys.witness,cfg.keys.leave,cfg.keys.status),1,5,"start")
            notice=policy.notice
        end
        ui:show(notice,keys,elapsed)
    end
    -- Optional game-event providers can contribute only these named facts.
    -- No raw native calls, persistence keys or policy actions enter this API.
    if v.events and v.events.on then
        v.events.on(cfg.eventName,function(e)
            if not me or type(e)~="table" or #queue>=8 then return end
            if e.kind=="discovery" or e.kind=="theft" then
                table.insert(queue,{kind=e.kind})
            elseif e.kind=="standDown" or e.kind=="footage" or e.kind=="sighting" then
                local who,by=n.fromEvent(e.who),n.fromEvent(e.by)
                if by then table.insert(queue,{kind=e.kind,by=by,who=who,complete=e.complete==true}) end
            end
        end)
    end
    v.on_tick(function(dt)
        local good,err=pcall(tick,dt)
        if not good then
            sim.enabled=false
            ui:close()
            reset("Error / disabled")
            v.log(("Fair Witness paused: "..tostring(err)):sub(1,245))
        end
    end)
    if v.ui and v.ui.on_hud then
        pcall(v.ui.on_hud,function()
            if ui.fallback and sim.enabled and notice then Hud.draw(v.ui,notice,keys,sim.preview) end
        end)
    end
    local confirm=false
    if v.ui and v.ui.on_menu then
        pcall(v.ui.on_menu,function()
            v.ui.window("Fair Witness",function()
                v.ui.text(status())
                v.ui.text(string.format("%d decisions / %d skipped",sim.total,sim.skips))
                if v.ui.button(if sim.enabled then "Pause Fair Witness" else "Resume Fair Witness") then pendingToggle=true end
                v.ui.text(string.format("%s Call    %s Explain    %s Witness    %s Leave",
                    cfg.keys.call,cfg.keys.explain,cfg.keys.witness,cfg.keys.leave))
                v.ui.text(cfg.keys.status.." Status    Controller: View + D-pad")
                if v.ui.button(if confirm then "Confirm erase memories" else "Forget encounters") then
                    if confirm then resetRecords=true end
                    confirm=not confirm
                end
                if confirm and v.ui.button("Cancel") then confirm=false end
            end)
        end)
    end
    v.on_unload(function(reason)
        if reason~="shutdown" then ui:close() end
        flush()
    end)
    v.log("Fair Witness 0.1.1 loaded / "..(if sim.waiting then "standby" else "single-player free roam"))
    return sim
end
return Host
