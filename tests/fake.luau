-- A deterministic VISE-shaped host. The game runs none of this test code.
local function fakeHost()
    local h={world={},list={},writes={},time=100,stars=0,incident=-1,mission=false,control=true,
        lost=false,notices={},logs={},storage={},calls={},contact=0,nextId=0}
    local v={native={},story={},memory={},input={},storage={},gameui={},events={}}
    h.v=v
    function v.stats() return {ticks=h.ticks or 2,uptime_ms=h.uptime or 500} end
    local function entity(id,x,dx)
        local e=person(string.rep(id,16),x)
        e.pos={x=x,y=10,z=0}
        e.forward=dx or -1
        e.model="0x"..id
        e.mission=false
        h.world[e.id]=e
        table.insert(h.list,e)
        return e
    end
    h.new=entity
    h.p=entity("p",0,1)
    h.a=entity("a",2)
    h.w=entity("w",4)
    h.c=entity("c",7)
    h.c.cop=true
    h.p.player=true
    h.faction=15
    local zero=string.rep(string.char(0),16)
    function v.native.handle_valid(s) return type(s)=="string" and #s==16 and s~=zero end
    function v.native.available() return h.available~=false end
    function v.story.is_mission_active() return h.mission end
    function v.native.call(name,sig,...)
        local key=name:split("::")[2]
        local args={...}
        local one,two=args[1],args[2]
        local e=h.world[one]
        h.calls[key]=(h.calls[key] or 0)+1
        if key==h.fail then error("missing capability") end
        if key=="PLAYER_PED_ID" then return h.p.id
        elseif key=="GET_PLAYER_INDEX" then return 0
        elseif key=="IS_PLAYER_CONTROL_ON" then return h.control
        elseif key=="IS_PLAYER_PLAYING" then return h.playing==true
        elseif key=="GET_PLAYER_PED" then return if h.different then h.a.id else h.p.id
        elseif key=="IS_PED_A_PLAYER" then return one==h.p.id and not h.nonplayer
        elseif key=="IS_GAMEPLAY_CAM_RENDERING" then return h.gameplayCam==true
        elseif key=="IS_SCREEN_FADED_OUT" then return h.faded==true
        elseif key=="IS_PLAYER_TELEPORT_ACTIVE" then return h.teleport==true
        elseif key=="GET_GAME_TIMER" then return h.time*1000
        elseif key=="_IS_CUTSCENE_PLAYING" then return h.cutscene==true
        elseif key=="GET_IS_LOADING_SCREEN_ACTIVE" then return h.loading==true
        elseif key=="IS_PLAYER_SWITCH_IN_PROGRESS" then return h.swapping==true
        elseif key=="NETWORK_GET_ENTITY_IS_NETWORKED" then return if h.networked then 1 else 0
        elseif key=="_IS_CELL_CAM_ACTIVE_FOR_PED" then return h.camera==true
        elseif key=="ARE_WITNESSES_ACTIVE" then return h.witnesses==true
        elseif key=="_HAS_ENTITY_CRIMES_FOR_FACTION_TYPE" then
            return h.linked~=false and one==h.p.id and h.faction==two and h.world[args[3]]~=nil
        elseif key=="_GET_PARTNER_PED" then return h.ally or zero
        elseif key=="GET_PLAYER_WANTED_LEVEL" then return h.stars
        elseif key=="IS_PLAYER_BEING_ARRESTED" then return h.arrest or false
        elseif key=="_GET_WANTED_INCIDENT_FOR_PED" then
            if two==1 then return h.secondary or -1 end
            if two==2 then return h.tertiary or -1 end
            return h.incident
        elseif key=="IS_LAW_INCIDENT_ACTIVE" then return h.incident>=0
        elseif key=="_HAS_LAW_LOST_TRACK_OF_PED" then return h.lost
        elseif key=="_GET_WANTED_LAW_INCIDENT_POSITION" then return h.incidentX or 1,10,0
        elseif key=="_GET_LAW_FACTION_OF_PED" then return h.faction
        elseif key=="GET_CLOCK_YEAR" then return 2026
        elseif key=="GET_CLOCK_MONTH" then return 11
        elseif key=="GET_CLOCK_DAY_OF_MONTH" then return 22
        elseif key=="GET_CLOCK_HOURS" then return h.hour or 2
        elseif key=="GET_PED_NEARBY_PEDS" then
            eq(sig,"h,buf,i32->")
            assert(args[3]==-1 and v.native.handle_valid(one))
            buffer.writeu32(two,0,1234567)
            buffer.writeu32(two,4,0)
            return
        elseif key=="_FIND_CLOSEST_NAVMESH_POINT" then return args[1],args[2],args[3]
        elseif key=="DOES_ENTITY_EXIST" then return e~=nil and not e.gone
        elseif key=="_GET_PERSCHAR_INDEX_FROM_PED_INDEX" then return e.identity and e.id or zero
        elseif key=="_GET_PERSCHAR_INFO_HASH" then return e.identity or 0
        elseif key=="GET_ENTITY_COORDS" then return e.pos.x,e.pos.y,e.pos.z
        elseif key=="GET_ENTITY_FORWARD_VECTOR" then return e.forward,0,0
        elseif key=="GET_ENTITY_MODEL" then return e.model
        elseif key=="GET_ENTITY_HEALTH" then return e.hp
        elseif key=="GET_ENTITY_SPEED" then return e.speed
        elseif key=="GET_ENTITY_VELOCITY" then return e.vx or 0,e.vy or 0,0
        elseif key=="GET_LAST_ENTITY_TO_DAMAGE_ENTITY" then return e.last or zero
        elseif key=="IS_ENTITY_TOUCHING_ENTITY" then return e.touch==two
        elseif key=="HAS_ENTITY_CLEAR_LOS_TO_ENTITY" then return not e.blind and not h.world[two].hidden
        elseif key=="IS_ENTITY_A_PED" then return not e.vehicle
        elseif key=="IS_ENTITY_A_VEHICLE" then return e.vehicle==true
        elseif key=="IS_ENTITY_A_MISSION_ENTITY" then return e.mission
        elseif key=="IS_ENTITY_DEAD" then return e.dead
        elseif key=="IS_PED_HUMAN" then return true
        elseif key=="_IS_PED_A_COP" then return e.cop
        elseif key=="IS_PED_INCAPACITATED" then return e.down
        elseif key=="IS_PED_FLEEING" then return e.flee
        elseif key=="IS_PED_CUFFED" then return e.cuffs
        elseif key=="_IS_PED_AIMING" then return e.aim
        elseif key=="_IS_PED_TARGETTING_ENTITY" then return e.aimAt==two
        elseif key=="IS_PED_SHOOTING" then return e.shot
        elseif key=="IS_PED_ARMED" then return e.armed
        elseif key=="IS_PED_IN_MELEE_COMBAT" then return e.melee
        elseif key=="IS_PED_JACKING" then return e.jacking==true
        elseif key=="GET_JACK_TARGET" then return e.jackTarget or zero
        elseif key=="_IS_PED_STEALING_ANY_VEHICLE" then return e.stealing==true
        elseif key=="IS_PED_ON_FOOT" then return e.foot
        elseif key=="GET_VEHICLE_PED_IS_USING" then return e.car or zero
        elseif key=="GET_PED_IN_VEHICLE_SEAT" then return e.driver or zero
        elseif key=="_IS_PED_INTIMIDATED" then return e.scared
        elseif key=="HAS_ENTITY_COLLIDED_WITH_ANYTHING" then return e.collision==true
        elseif key=="_CLEAR_PED_CRIMES_FOR_FACTION" or key=="TASK_HANDS_UP" or key=="TASK_STAND_STILL"
            or key=="TASK_COMBAT_PED" or key=="TASK_GO_TO_ENTITY" or key=="TASK_ARREST_PED"
            or key=="_SET_INCIDENT_LAST_SEEN_COORDS" or key=="_REQUEST_POLICE_SPAWN_AT_COORDS" then
            table.insert(h.writes,{kind=key,args=args})
            if key=="_REQUEST_POLICE_SPAWN_AT_COORDS" then return h.dispatchOK~=false end
            return
        end
        h.unexpected=key
        error("unknown "..key)
    end
    function v.memory.read(addr,size)
        if h.broken=="unreadable" then return nil end
        if h.broken=="throws" then error("unavailable") end
        eq(addr,1234567)
        local raw=buffer.create(size)
        buffer.writeu32(raw,8,if h.broken=="count" then 590 else #h.list)
        buffer.writeu32(raw,12,32)
        buffer.writeu32(raw,16,if h.broken=="stride" then 20 else 16)
        if size>40 then
            if h.broken=="changed" then buffer.writeu32(raw,12,31) end
            for i,e in ipairs(h.list) do buffer.writestring(raw,40+(i-1)*16,e.id) end
        end
        return raw
    end
    function v.input.just_pressed(key) return key==h.pressed end
    function v.input.is_down(key) return key==h.held end
    function v.storage.get(key) return h.storage[key] end
    function v.storage.set(key,data) h.storage[key]=data return true end
    function v.log(message) table.insert(h.logs,message) end
    function v.events.on(key,callback) h.external=callback end
    function v.gameui.available() return h.gameui~=false end
    function v.gameui.phone_contact_add(name)
        eq(name,"911") h.contact+=1 return 901
    end
    function v.gameui.phone_contact_poll(id)
        if h.dial then h.dial=false return id end
        return 0
    end
    function v.gameui.phone_contact_remove(id) h.contact-=1 return true end
    function v.gameui.notice(kind,title,body,pic,time,answers)
        h.nextId+=1
        local r={kind=kind,title=title,body=body,answers=answers,id=h.nextId}
        table.insert(h.notices,r) h.current=r
        return h.nextId
    end
    function v.gameui.hud_poll(id)
        if not h.answer then return 0 end
        local r=h.answer h.answer=nil return r
    end
    function v.gameui.cancel(id)
        if h.current and id==h.current.id then h.current=nil end
    end
    function v.on_tick(callback) h.callback=callback end
    function v.on_unload(callback) h.unload=callback end
    function h.tick(key,dt)
        h.pressed=key
        h.time+=(dt or 0.16)
        h.callback(dt or 0.16)
        assert(h.sim.enabled,h.logs[#h.logs])
        assert(not h.unexpected,"unknown native "..tostring(h.unexpected))
        h.pressed=nil
    end
    function h.start(preview)
        local cfg=table.clone(Config)
        cfg.observeOnly=preview or false
        h.sim=Host.start(v,cfg,Native,World,Memory,Policy,Actions,Hud,Interface)
        h.tick()
    end
    function h.write(kind)
        for _,cmd in ipairs(h.writes) do if cmd.kind==kind then return cmd.args end end
    end
    function h.punch()
        h.p.hp-=8 h.p.last=h.a.id
    end
    function h.ko()
        h.a.down=true h.a.hp=2 h.a.last=h.p.id h.stars=1 h.incident=23
    end
    return h
end
