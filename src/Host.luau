local Host={}
function Host.start(v,cfg,Native,World,Memory,Policy,Actions,Hud,Interface)
    if not (v.story and v.story.is_mission_active and v.memory and v.memory.read and v.native and
        v.native.handle_valid and v.input and (v.gameui or v.subtitle or v.ui) and v.storage and buffer) then
        v.log("Fair Witness requires a current VISE Luau host with story, native, memory, UI and buffer APIs.")
        return
    end
    local n=Native.new(v)
    local ui=Interface.new(v,cfg)
    local replyUI=Interface.new(v,cfg)
    local replyNotice=nil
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
    local inputNames={"status","call","explain","witness","leave"}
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
        if sim.mode~=reason then replyUI:closeNotice() replyNotice=nil end
        sim.count=nil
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
        local line=sim.mode
        if sim.count~=nil then line..=string.format(" | %d %s nearby",sim.count,if sim.count==1 then "person" else "people") end
        if sim.skips>0 or count>0 then
            line..=string.format(" | %d skipped | %d unavailable",sim.skips,count)
        elseif sim.count~=nil then
            line..=" | "..cfg.keys.call.." Call 911"
        end
        return line
    end
    local function respond(cmd,message,logOnly)
        if cmd~="status" and cmd~="call" then return end
        local title=if cmd=="call" then "Fair Witness  /  911" else "Fair Witness  /  Status"
        local channel="log only"
        if not logOnly then
            replyUI:closeNotice()
            replyNotice={title=title,text=message,tag="reply"}
            replyUI:show(replyNotice,keys,elapsed)
            channel=if replyUI.subtitle then "subtitle" elseif replyUI.id then "tip" else "HUD fallback"
        end
        v.log("Fair Witness: "..cmd.." / "..message.." / "..channel)
    end
    local function pause(reason,logOnly)
        local cmd=pending
        reset(reason)
        respond(cmd,reason..(if cmd=="call" then ". No call sent." else ". Return to free roam."),logOnly)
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
        if replyNotice and elapsed>=replyUI.expires then replyUI:closeNotice() replyNotice=nil end
        if not sim.enabled then
            if keyboardPressed(cfg.keys.status) then respond("status",sim.mode) end
            return
        end
        -- Read edges first so a guard can explain why a request was declined.
        -- Never replay an input after a pause or a transition.
        inputs()
        if sim.waiting then
            if not sim.primed then
                sim.primed=true
                pending=nil
                v.log("Fair Witness: standby tick OK. Press "..cfg.keys.status.." for status or "..cfg.keys.call.." for 911.")
                return
            end
            if pending~="status" and pending~="call" then pending=nil return end
            sim.waiting=false
            v.log("Fair Witness: activated by "..pending.." key.")
        end
        if not v.native.available() then pause("Waiting for game",true) return end
        local timer=n.call("clock")
        if not timer then pause("Clock unavailable",true) return end
        if lastTimer==timer then
            respond(pending,if pending=="call" then "Game paused. No call sent." else "Game paused. Resume free roam.")
            pending=nil
            return
        end
        if lastTimer and (timer<lastTimer or timer-lastTimer>3000) then pause("World changed") return end
        lastTimer=timer
        if n.call("loading")~=false then pause("Loading",true) return end
        if v.story.is_mission_active()~=false then pause("Mission active") return end
        if n.call("cutscene")~=false then pause("Cutscene active") return end
        if n.call("swapping")~=false then pause("Player changing") return end
        local player=n.call("ped")
        local pid=n.call("pid")
        if not n.live(player) or type(pid)~="number" or pid<0 or pid>31
            or n.call("dead",player)~=false or n.call("down",player)~=false then
            pause("Player unavailable")
            return
        end
        if n.call("networked",player)~=0 then pause("Story mode only",true) return end
        local control=n.controlState(pid,player)
        if not control then pause("Control paused") return end
        if me and me~=player then pause("Player changed") return end
        me=player
        local answer=ui:poll(elapsed)
        if answer and not pending then pending=answer end
        shot=shot or n.call("shot",me)==true
        -- A held trigger must not cause full scene scans on every rendered frame.
        -- Latch a one-frame shot for the next sample.
        if elapsed<untilScan and not pending then return end
        untilScan=elapsed+cfg.sample
        local f=world:sample(me,elapsed,shot)
        shot=false
        if not f then
            sim.mode="No scene data"
            sim.count=nil
            notice=nil
            respond(pending,if pending=="call" then "No scene data. No call sent." else "No scene data. Check VISE and game build.")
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
            pause("Scene changed")
            return
        end
        lastPos,lastHour=f.me.pos,f.hours
        sim.mode=if sim.preview then "Observe only" else "Free roam"
        sim.count=#f.list-1
        if not sim.verified then
            sim.verified=true
            v.log("Fair Witness: scene ready / "..sim.mode.." / "..sim.count.." nearby / "..control)
        end
        for _,e in ipairs(queue) do table.insert(f.events,e) end
        queue={}
        local commands,note,callReply=policy:step(f,pending)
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
        for _,cmd in ipairs(commands) do
            sim.total+=1
            if not sim.preview then
                local applied,reason=Actions.apply(n,f,cmd)
                if applied and cmd.kind=="correct" then
                    followup={id=cmd.incident,when=elapsed+1.5}
                elseif not applied then
                    sim.skips+=1
                    if sim.skips<=4 then v.log("Fair Witness: skipped "..cmd.kind.." / "..tostring(reason)) end
                    if cmd.kind=="dispatch" or (cmd.kind=="approach" and cmd.target==me) then
                        callReply="No available response. Get clear of the scene."
                    elseif cmd.kind=="correct" then
                        policy:note("Statement recorded","Could not isolate the report. Existing heat left alone.",9,4,"unconfirmed")
                    end
                    notice=policy.notice
                end
            end
        end
        if pending=="status" or pending=="call" then sim.welcomed=true end
        if sim.total==0 and not sim.welcomed then
            sim.welcomed=true
            policy:note("Fair Witness  /  Ready",string.format("%s Call 911   %s Explain   %s Witness   %s Leave   %s Status",
                cfg.keys.call,cfg.keys.explain,cfg.keys.witness,cfg.keys.leave,cfg.keys.status),1,5,"start")
            notice=policy.notice
        end
        ui:show(notice,keys,elapsed)
        if pending=="status" then respond("status",status())
        elseif pending=="call" then respond("call",callReply or "No unit requested.") end
        pending=nil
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
            if replyUI.fallback and replyNotice then Hud.draw(v.ui,replyNotice,keys,sim.preview)
            elseif ui.fallback and sim.enabled and notice then Hud.draw(v.ui,notice,keys,sim.preview) end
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
        if reason~="shutdown" then ui:close() replyUI:close() end
        flush()
    end)
    v.log("Fair Witness 0.1.2 loaded / "..(if sim.waiting then "standby" else "single-player free roam"))
    return sim
end
return Host
