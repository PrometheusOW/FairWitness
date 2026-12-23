-- Calls use VISE and the 1.0.2.1 native profile. Handles are immutable opaque 16-byte strings.
local spec = {
    ped = {"PLAYER::PLAYER_PED_ID", "->h"},
    pid = {"PLAYER::GET_PLAYER_INDEX", "->i32"},
    control = {"PLAYER::IS_PLAYER_CONTROL_ON", "i32->b"},
    playing = {"PLAYER::IS_PLAYER_PLAYING", "i32->b"},
    localPed = {"PLAYER::GET_PLAYER_PED", "i32->h"},
    isPlayer = {"PED::IS_PED_A_PLAYER", "h->b"},
    gameplayCam = {"CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b"},
    faded = {"CAMERA::IS_SCREEN_FADED_OUT", "->b"},
    teleport = {"PLAYER::IS_PLAYER_TELEPORT_ACTIVE", "->b"},
    cutscene = {"ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b"},
    clock = {"MISC::GET_GAME_TIMER", "->i32"},
    partner = {"PLAYER::_GET_PARTNER_PED", "->h"},
    stars = {"PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32"},
    arresting = {"PLAYER::IS_PLAYER_BEING_ARRESTED", "h,b->b"},
    exists = {"ENTITY::DOES_ENTITY_EXIST", "h->b"},
    pos = {"ENTITY::GET_ENTITY_COORDS", "h,b->v3"},
    face = {"ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3"},
    model = {"ENTITY::GET_ENTITY_MODEL", "h->u64"},
    health = {"ENTITY::GET_ENTITY_HEALTH", "h->i32"},
    speed = {"ENTITY::GET_ENTITY_SPEED", "h->f32"},
    last = {"ENTITY::GET_LAST_ENTITY_TO_DAMAGE_ENTITY", "h->h"},
    touch = {"ENTITY::IS_ENTITY_TOUCHING_ENTITY", "h,h->b"},
    sight = {"ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY", "h,h,b,b->b"},
    isPed = {"ENTITY::IS_ENTITY_A_PED", "h->b"},
    isCar = {"ENTITY::IS_ENTITY_A_VEHICLE", "h->b"},
    mission = {"ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b"},
    dead = {"ENTITY::IS_ENTITY_DEAD", "h->b"},
    human = {"PED::IS_PED_HUMAN", "h->b"},
    cop = {"PED::_IS_PED_A_COP", "h->b"},
    down = {"PED::IS_PED_INCAPACITATED", "h->b"},
    flee = {"PED::IS_PED_FLEEING", "h->b"},
    cuffs = {"TASK::IS_PED_CUFFED", "h->b"},
    aim = {"PED::_IS_PED_AIMING", "h->b"},
    target = {"PED::_IS_PED_TARGETTING_ENTITY", "h,h,b->b"},
    shot = {"PED::IS_PED_SHOOTING", "h->b"},
    gun = {"WEAPON::IS_PED_ARMED", "h,i32->b"},
    melee = {"PED::IS_PED_IN_MELEE_COMBAT", "h->b"},
    camera = {"MOBILE::_IS_CELL_CAM_ACTIVE_FOR_PED", "h->b"},
    swapping = {"STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b"},
    loading = {"DLC::GET_IS_LOADING_SCREEN_ACTIVE", "->b"},
    networked = {"NETWORK::NETWORK_GET_ENTITY_IS_NETWORKED", "h->i32"},
    jack = {"PED::IS_PED_JACKING", "h->b"},
    victim = {"PED::GET_JACK_TARGET", "h->h"},
    stealing = {"PED::_IS_PED_STEALING_ANY_VEHICLE", "h->b"},
    foot = {"PED::IS_PED_ON_FOOT", "h->b"},
    vehicle = {"PED::GET_VEHICLE_PED_IS_USING", "h,b->h"},
    driver = {"VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h"},
    person = {"PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX", "h->h"},
    personId = {"PERSCHAR::_GET_PERSCHAR_INFO_HASH", "h->u32"},
    incident = {"LAW::_GET_WANTED_INCIDENT_FOR_PED", "h,i32,b->i32"},
    active = {"LAW::IS_LAW_INCIDENT_ACTIVE", "h,i32,b->b"},
    lost = {"LAW::_HAS_LAW_LOST_TRACK_OF_PED", "h->b"},
    reportPos = {"LAW::_GET_WANTED_LAW_INCIDENT_POSITION", "i32,b->v3"},
    faction = {"LAW::_GET_LAW_FACTION_OF_PED", "h->i32"},
    witnesses = {"LAW::ARE_WITNESSES_ACTIVE", "h->b"},
    linked = {"LAW::_HAS_ENTITY_CRIMES_FOR_FACTION_TYPE", "h,i32,h,b->b"},
    correct = {"LAW::_CLEAR_PED_CRIMES_FOR_FACTION", "h,i32,h->"},
    lastSeen = {"LAW::_SET_INCIDENT_LAST_SEEN_COORDS", "i32,v3->"},
    dispatch = {"LAW::_REQUEST_POLICE_SPAWN_AT_COORDS", "v3,v3,u32,h,i32,b->b"},
    nav = {"PATH::_FIND_CLOSEST_NAVMESH_POINT", "v3,f32,i32->v3"},
    arrest = {"TASK::TASK_ARREST_PED", "h,h->"},
    approach = {"TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->"},
    engage = {"TASK::TASK_COMBAT_PED", "h,h,u32,i32,i32,i32->"},
    wait = {"TASK::TASK_STAND_STILL", "h,i32->"},
    giveUp = {"TASK::TASK_HANDS_UP", "h,i32,h,i32,i32->"},
    year = {"CLOCK::GET_CLOCK_YEAR", "->i32"},
    month = {"CLOCK::GET_CLOCK_MONTH", "->i32"},
    day = {"CLOCK::GET_CLOCK_DAY_OF_MONTH", "->i32"},
    hour = {"CLOCK::GET_CLOCK_HOURS", "->i32"},
    near = {"PED::GET_PED_NEARBY_PEDS", "h,buf,i32->"},
    scared = {"PED::_IS_PED_INTIMIDATED", "h->b"},
    collided = {"ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING", "h->b"},
    ram = {"ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3"},
}
local Native = {}
function Native.new(v)
    local failed, consecutive, n = {}, {}, {}
    n.valid = function(h)
        return type(h) == "string" and #h == 16 and v.native.handle_valid(h)
    end
    -- Event bus senders can use 32 ASCII hex digits instead of binary JSON.
    function n.fromEvent(id)
        if type(id)~="string" then return nil end
        if #id==32 and id:match("^%x+$") then
            id=string.gsub(id,"%x%x",function(pair) return string.char(tonumber(pair,16)) end)
        end
        return if n.valid(id) then id else nil
    end
    n.failed = failed
    function n.call(key, ...)
        local fn = spec[key]
        if failed[key] then return nil end
        local ok, a, b, c = pcall(v.native.call, fn[1], fn[2], ...)
        if not ok then
            local count = (consecutive[key] or 0) + 1
            consecutive[key] = count
            if count == 1 then v.log("Fair Witness / unavailable: "..fn[1]) end
            if count >= 3 then failed[key] = true end
            return nil
        end
        consecutive[key] = nil
        if string.sub(fn[2], -2) == "->" then return true end
        return a, b, c
    end
    function n.vector(key, ...)
        local x,y,z = n.call(key, ...)
        if type(x) == "number" and type(y) == "number" and type(z) == "number"
            and math.abs(x)<100000 and math.abs(y)<100000 and math.abs(z)<100000 then
            return {x=x, y=y, z=z}
        end
    end
    function n.live(h)
        return n.valid(h) and n.call("exists",h) == true
    end
    -- On VISE 0.9.7 the control bit can stay false even while walking.
    -- In that case require independent confirmation of both player and camera.
    -- Missing or contradictory readings leave intervention paused.
    function n.controlState(pid,player)
        local bit=n.call("control",pid)
        if bit==true then return "normal" end
        if bit==false and n.call("playing",pid)==true and n.call("localPed",pid)==player
            and n.call("isPlayer",player)==true and n.call("gameplayCam")==true
            and n.call("faded")==false and n.call("teleport")==false then
            return "player + camera"
        end
        return nil
    end
    -- The nearby-peds native returns a borrowed script array. Copy the native
    -- result immediately, never keep its address or dereference a handle.
    -- Format for 1.0.2.1 documented in VISE's entity lifecycle guide.
    function n.peds(me)
        local out = buffer.create(64)
        if not n.call("near",me,out,-1) then return nil end
        local lo, hi = buffer.readu32(out,0), buffer.readu32(out,4)
        if hi >= 0x8000 or (hi == 0 and lo < 65536) then return nil end
        local addr = hi * 4294967296 + lo
        local ok,head = pcall(v.memory.read,addr,40)
        if not ok or typeof(head)~="buffer" or buffer.len(head) ~= 40 then return nil end
        local count, cap = buffer.readu32(head,8),buffer.readu32(head,12)
        if count>32 or count>cap or cap>32 or buffer.readu32(head,16)~=16 then return nil end
        if count == 0 then return {} end
        local len = 40+16*count
        local copied,data = pcall(v.memory.read,addr,len)
        if not copied or typeof(data)~="buffer" or buffer.len(data)~=len
            or buffer.readu32(data,8)~=count or buffer.readu32(data,12)~=cap
            or buffer.readu32(data,16)~=16 then return nil end
        local seen, peds = {[me]=true}, {}
        for i=0,count-1 do
            local h = buffer.readstring(data,40+i*16,16)
            if not seen[h] and n.live(h) and n.call("isPed",h) and n.call("human",h) then
                seen[h]=true
                table.insert(peds,h)
            end
        end
        return peds
    end
    return n
end
return Native
