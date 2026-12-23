-- Relationships are context for a conversation, never evidence of guilt.
local Memory = {}
Memory.__index = Memory
local reasons={car=true,threat=true,shove=true,assault=true,help=true,peace=true}

function Memory.new(cfg, saved)
    local self = setmetatable({ cfg=cfg, people={}, dirty=false }, Memory)
    if type(saved)=="table" and saved.schema==1 and type(saved.people)=="table" then
        local count=0
        for id,r in pairs(saved.people) do
            if type(id)=="string" and #id<=96 and id:match("^p:[%w:_%-]+$")
                and type(r)=="table" and type(r.since)=="number" and type(r.seen)=="number"
                and type(r.score)=="number" and math.abs(r.score)<=3 and count<cfg.maxMemories
                and math.abs(r.since)<100000000 and math.abs(r.seen)<100000000 and r.seen>=r.since then
                self.people[id]={score=r.score, since=r.since, seen=r.seen, away=true,
                    reason=if reasons[r.reason] then r.reason else nil}
                count+=1
            end
        end
    end
    return self
end

function Memory:save()
    local t={schema=1,people={}}
    for k,r in pairs(self.people) do
        if k:sub(1,2)=="p:" then
            t.people[k]={score=r.score,since=r.since,seen=r.seen,reason=r.reason}
        end
    end
    return t
end

function Memory:record(a,hours,change,reason)
    if not a or not a.key or a.cop or a.ally or a.dead or a.player or a.incomplete then return end
    local prev=self.people[a.key]
    local score=math.clamp((prev and prev.score or 0)+change,-3,3)
    self.people[a.key]={score=score, since=hours, seen=hours, away=false,
        reason=if reasons[reason] then reason else nil}
    self.dirty=true
    self:expire(hours)
end

function Memory:expire(hours)
    local count,oldest,oldTime=0,nil,math.huge
    for key,r in pairs(self.people) do
        if hours<r.since or hours-r.since>=24*self.cfg.memoryDays then
            self.people[key]=nil
            self.dirty=true
        else
            count+=1
            if r.since<oldTime then oldest,oldTime=key,r.since end
        end
    end
    if count>self.cfg.maxMemories and oldest then
        self.people[oldest]=nil
        self.dirty=true
    end
end

function Memory:encounter(frame)
    local present,choice={},nil
    for _,a in ipairs(frame.list) do
        local rec=a.key and self.people[a.key]
        if rec then
            present[a.key]=true
            if a.dist>22 then rec.away=true end
            if rec.away and frame.hours-rec.seen>=self.cfg.reunionHours
                and a.dist<7 and not a.down and a.foot and not a.mission and not a.cop and not a.ally
                and not (a.aim or a.shot or a.melee or a.flee) and frame.sees(a,frame.me)
                and (not choice or a.dist<choice.dist) then choice=a end
        end
    end
    for k,r in pairs(self.people) do
        if not present[k] then r.away=true end
    end
    return choice
end

function Memory:acknowledge(a,hours,apology)
    local rec=self.people[a.key]
    if rec then
        rec.away=false
        rec.seen=hours
        if apology then
            rec.score=math.min(0,rec.score+2)
            rec.since=hours
            if rec.score==0 then rec.reason="peace" end
        end
        self.dirty=true
    end
end
return Memory
