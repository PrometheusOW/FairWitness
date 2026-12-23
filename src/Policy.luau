-- Incident policy. Native side effects are isolated in Actions.luau.
-- "Saw a crime", "knows the suspect" and "identified a defender" are distinct.
local Policy={}
Policy.__index=Policy

local function distance(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function calm(a)
    return not (a.shot or a.aim or a.melee or a.jacking or a.stealing)
end
local function clean(f)
    return f.validLaw and not f.additional and not f.active and f.wanted==0 and f.incident==-1
end
local function viable(a)
    return a and not (a.dead or a.cuffs or a.down or a.flee or a.scared)
end
local function out(self,kind,actor,target,extra)
    local command=extra or {}
    command.kind,command.actor,command.target=kind,actor,target
    table.insert(self.commands,command)
end

function Policy.new(cfg,memory)
    return setmetatable({ cfg=cfg, memory=memory, cases={}, contacts={}, nextCall=0,
        blockedUntil=-1, nextTask=0, nextMemory=0, nextPatrol=0, nextCamera=0, sequence=0,
        aimSince={}, assignments={}, startClean=false },Policy)
end

function Policy:note(title,text,priority,duration,tag)
    local old=self.notice
    if old and old.untilTime>self.now and old.priority>priority then return end
    self.notice={title=title,text=text,untilTime=self.now+(duration or 4),priority=priority,tag=tag}
end

function Policy:lock(reason)
    self.blockedUntil=self.now+22
    self.reason=reason
    self.startClean=false
    for _,s in pairs(self.cases) do s.protected=false end
end

function Policy:playerOffense(f,b,reason)
    local first=self.reason~=reason or self.now>self.blockedUntil
    self:lock(reason)
    if b and not b.cop and not b.ally and not b.dead and self.lastVictim~=b.key then
        local what=if reason=="Carjacking" then "car" elseif reason=="Threatening a bystander" then "threat" else "assault"
        self.memory:record(b,f.hours,-2,what)
        self.lastVictim=b.key
    end
    if first then
        self:note("Separate offense",reason..". Police can investigate this act.",9,4,"offense")
    end
end

local function observer(f,a,b,s)
    local officer,witness
    for _,w in ipairs(f.list) do
        if w~=a and w~=b and not w.player and not w.ally and not w.down
            and f.sees(w,a) and f.sees(w,b) then
            if w.cop then officer=w else
                witness=w
                s.witnesses[w.id]=w.key
            end
        end
    end
    return officer,witness
end

function Policy:open(f,a,b,event)
    local s=self.cases[a.id]
    local traffic=event.kind=="ram" or event.kind=="collision"
    if not s or s.key~=a.key or self.now-s.last>16 or (s.traffic==true)~=traffic
        or (traffic and (event.kind=="ram" or not event.pushed or self.now-s.last>1.5))
        or (s.resolved and not traffic) or (s.stoodDown and not a.down and not a.flee and not a.scared) then
        self.sequence+=1
        s={id=a.id,key=a.key,number=self.sequence,first=self.now,protected=self.startClean,
            victims={},witnesses={},kind=event.kind,armed=false,last=self.now}
        self.cases[a.id]=s
    end
    s.last=self.now
    s.victims[b.id]=b.key
    s.victim=b.id
    if event.gun then s.armed=true end
    if traffic then s.traffic=true end
    if event.kind=="collision" and event.pushed==f.me.id then
        s.pushed=true
        s.involved=true
        s.injured=b.id
        s.injuredKey=b.key
    end
    if b.player and not traffic then s.involved=true end
    if event.kind=="hit" or event.firing or event.kind=="jack" or event.kind=="collision" then
        s.violence=self.now
    end
    local cop,citizen=observer(f,a,b,s)
    if cop then s.police=true end
    local identified=f.sees(b,a)
    if not b.player and not b.ally and not b.cop and identified then
        s.witnesses[b.id]=b.key
    end
    if b.cop and identified then s.police=true end
    if event.kind=="ram" and b.player then
        s.initialCop=cop~=nil
        s.initialWitnesses=table.clone(s.witnesses)
    elseif event.kind=="collision" and s.pushed then
        -- Witnesses of only the final impact cannot establish a shove.
        s.confirmed=s.initialCop and cop~=nil and f.sees(cop,f.me)
        s.corroboration={}
        for id,key in pairs(s.initialWitnesses or {}) do
            local w=f.actors[id]
            if w and w.key==key and not w.down and f.sees(w,f.me) and f.sees(w,b) then
                s.corroboration[id]=key
            end
        end
    elseif event.kind=="collision" and not event.pushed and not b.player and not b.cop and not b.ally then
        s.crashVictim=b.id
        s.crashKey=b.key
        s.crashSeen=cop~=nil
    end
    if cop or citizen or identified or (f.sees(f.me,a) and f.sees(f.me,b)) then
        s.lastKnown=a.pos
        s.lastReport=self.now
    end
    if not s.announced and (s.involved or s.police or citizen or next(s.witnesses)) then
        s.announced=true
        self:note(if s.police then "Officer witnessed" else "Incident nearby",
            if s.traffic then "Impact recorded. Checking which driver caused it."
            elseif s.armed then "Armed threat. Take cover or call for help."
            else "Assault reported. Step back or call for help.",3,3,"incident")
    end
    return s
end

local function relevant(f,s)
    local a=s and f.actors[s.id]
    if a and a.key==s.key then return a end
end

function Policy:respond(f,e,a,b)
    if e.kind=="theft" or e.kind=="jack" then
        self:playerOffense(f,b,if e.kind=="jack" then "Carjacking" else "Theft")
        return
    end
    if not b then return end
    if e.kind=="bump" or e.kind=="space" then
        if not b.safe or b.cop or b.flee or b.scared or not calm(b) or not calm(a)
            or not self.startClean or next(self.cases) then return end
        local c=self.contacts[b.id]
        local times=if c and c.key==b.key and self.now-c.at<10 then c.count+1 else 1
        self.contacts[b.id]={at=self.now,count=times,key=b.key}
        if times<=2 then
            self:note("Give them space",if e.kind=="space" then '"Back up a little, will you?"' elseif times==1 then '"Watch it!"  Back away to settle this.' else '"I said back off."  No more warnings.',2,3,"minor")
            out(self,"settle",b.id,nil)
            self.minor={id=b.id,key=b.key,at=self.now,contact=e.kind=="bump"}
        elseif times==3 then
            self.memory:record(b,f.hours,-1,"shove")
            self:lock("Repeated provocation")
            self:note("Warning ignored","Repeated contact can escalate.",5,3,"offense")
        end
        return
    end
    local s=self.cases[b.id]
    local current=relevant(f,s)
    if e.kind=="threat" and not e.firing then
        if current and not s.traffic and self.now-s.last<4 then return end
        -- Aiming at an uninvolved person can initiate the confrontation.
        if not b.cop and not b.ally then
            local previous=self.aimSince[b.id]
            local since=if previous and previous.key==b.key and self.now-previous.at<0.4 then previous.since else self.now
            self.aimSince[b.id]={since=since,at=self.now,key=b.key}
            if self.now-since>0.45 then self:playerOffense(f,b,"Threatening a bystander") end
        end
        return
    end
    if e.kind=="ram" or e.kind=="collision" then
        self:playerOffense(f,b,"Vehicle impact")
        return
    end
    if not current or s.traffic or b.cop or b.ally then
        self:playerOffense(f,b,if e.gun then "Unconfirmed shooting" else "Unconfirmed assault")
        return
    end
    local late=self.now-s.last>4 or s.resolved or e.after or s.stoodDown
    if late or (e.gun and not s.armed) then
        self:playerOffense(f,b,if late then "Force after the threat ended" else "Gunfire against an unarmed attacker")
        return
    end
    s.involved=true
    s.defended=true
    s.reply=self.now
    s.usedGun=s.usedGun or e.gun
    if s.police then
        for _,w in ipairs(f.list) do
            if w.cop and not w.down and f.sees(w,a) and f.sees(w,b) then s.confirmed=true end
        end
    end
    s.corroboration=s.corroboration or {}
    for id,key in pairs(s.witnesses) do
        local w=f.actors[id]
        if w and w.key==key and not w.down and f.sees(w,a) and f.sees(w,b) then
            s.corroboration[id]=key
        end
    end
    if not s.informed then
        s.informed=true
        self:note("Stand down","Stop using force. Give the officer room to check.",5,2,"defense")
    end
end

-- Extra evidence from an event integration is accepted only for known actors
-- and for the current case. It cannot grant immunity or invent an identity.
function Policy:evidence(f,e)
    if e.kind=="discovery" then
        self:note("Dispatch","Scene reported. No confirmed suspect description.",4,4,"unknown")
    elseif e.kind=="theft" then
        self:playerOffense(f,nil,"Taking property")
    else
        local s=self.cases[e.by]
        if not relevant(f,s) then return end
        if e.kind=="standDown" then s.stoodDown=true
        elseif e.kind=="footage" and e.complete==true and s.defended then s.footage=true
        elseif e.kind=="sighting" and f.actors[e.who] and f.sees(f.actors[e.who],f.actors[e.by]) then
            s.lastKnown=f.actors[e.by].pos
            s.lastReport=self.now
        end
    end
end

local function closestCop(f,at,needTask,accept)
    local best,d=nil,math.huge
    for _,w in ipairs(f.list) do
        if w.cop and not w.down and not w.flee and not w.incomplete and not w.mission
            and (not needTask or (w.safe and w.foot and calm(w))) then
            local candidate=distance(at.pos,w.pos)
            if candidate<d and (not accept or accept(w)) then best,d=w,candidate end
        end
    end
    return best,d
end

function Policy:patrol(f)
    local best,chosen,order,score,request=nil,nil,nil,-math.huge,nil
    -- Do not pull one officer back and forth between different suspects.
    for id,assignment in pairs(self.assignments) do
        local cop=f.actors[id]
        local case=self.cases[assignment.target]
        local a=relevant(f,case)
        if not cop or cop.key~=assignment.key or not a or a.down or case.resolved or case.stoodDown
            or self.now-assignment.at>6 then self.assignments[id]=nil end
    end
    for _,s in pairs(self.cases) do
        local a=relevant(f,s)
        if not a or a.down or self.now-s.last>=6 or s.resolved or s.stoodDown or s.traffic then continue end
        if s.lastKnown and (not request or s.last>request.last) then request=s end
        if not a.safe or not a.foot or not (s.violence or s.armed) or self.now<self.nextTask
            or f.arrest or self.now<self.blockedUntil or f.additional
            or (f.wanted>0 and not (s.involved and s.protected and s.lawId==f.incident)) then continue end
        local active=viable(a) and self.now-s.last<=1.5
        local task=if active and s.armed and a.shot then "engage" else "arrest"
        if task=="arrest" and not s.violence and not a.aim then continue end
        if s.ordered and f.actors[s.officer] and not f.actors[s.officer].down
            and (s.ordered==task or self.now-s.orderedAt<1) then continue end
        local target=f.actors[s.victim]
        local cop,d=closestCop(f,a,true,function(w)
            local duty=self.assignments[w.id]
            if duty and duty.target~=a.id then return false end
            return f.sees(w,a) and (s.police or
                (target and f.sees(w,target) and (a.shot or a.aim or a.melee)))
        end)
        if cop then
            local value=(active and 80 or 0)+(s.armed and 40 or 0)+(a.shot and 60 or 0)-d
            if value>score then best,chosen,order,score=a,cop,task,value end
        end
    end
    if best then
        local s=self.cases[best.id]
        out(self,order,chosen.id,best.id)
        s.ordered,s.orderedAt,s.officer=order,self.now,chosen.id
        self.assignments[chosen.id]={key=chosen.key,target=best.id,at=self.now}
        self.nextTask=self.now+1
    end
    return request
end

function Policy:phone(f,request)
    if self.now<self.nextCall then
        return string.format("Please wait %d seconds before calling again.",math.ceil(self.nextCall-self.now))
    end
    self.nextCall=self.now+12
    local cop,range=closestCop(f,f.me,true,function(w) return not self.assignments[w.id] end)
    if f.additional or self.now<self.blockedUntil or f.arrest then
        return "Investigation in progress. No new unit requested."
    end
    if request then request.called=true end
    if cop and f.wanted==0 and range>6 and self.now>=self.nextTask then
        out(self,"approach",cop.id,f.me.id)
        self.nextTask=self.now+1
        return "Asked a nearby officer to come to you. Stay clear."
    elseif not cop and request and not request.ordered and request.lastKnown and self.now-request.lastReport<5
        and self.now>=self.nextPatrol and f.wanted==0 then
        local suspect=relevant(f,request)
        if suspect and suspect.safe and not suspect.cop and not suspect.ally and not request.traffic then
            out(self,"dispatch",suspect.id,nil,{pos=request.lastKnown})
            self.nextPatrol=self.now+25
            return "Unit requested for the reported threat. Stay clear."
        end
    end
    if cop then return "Officer nearby. Lower your weapon and stay clear." end
    if not request then return "No identified threat or available patrol. No unit sent." end
    if request.ordered then return "Police are already responding to this incident." end
    return "Report logged. No additional unit available."
end

function Policy:resolve(f,s,a,reason)
    s.resolved=true
    s.outcome=reason
    if s.rescue and s.backing then
        local v=f.actors[s.backing]
        if v and s.victims[v.id]==v.key then self.memory:record(v,f.hours,2,"help") end
    end
    self:note(if reason=="warning" then "Warning" else "Account accepted",
        if not s.protected and (f.wanted>0 or f.active) then "Your account is on record. Other police matters remain open."
        elseif reason=="warning" then "Both sides have stopped. Separate and move on."
        elseif s.pushed then "The other car pushed yours. Reporting the first impact."
        elseif s.bystander then "An officer saw the other vehicle hit the pedestrian."
        elseif s.rescue then '"They helped me!"  The victim backs your account.'
        elseif s.volunteer then '"I know them. I saw what happened." A witness speaks up.'
        elseif not s.defended then "The officer saw the attack. Keep clear of the attacker."
        else "Defense confirmed. The incident has been reviewed.",7,4,"cleared")
end

function Policy:review(f,s,a,input)
    local age=self.now-s.last
    if not s.involved or self.now<self.blockedUntil or f.arrest or a.incomplete then return end
    local cop,range=closestCop(f,f.me,false,function(w) return w.dist<14 and f.sees(w,f.me) end)
    local near=cop and range<14
    if not s.resolved then
        if not calm(f.me) or (s.pushed and f.me.speed>2) then
            if near then self:note("Officer  /  Stand down","Lower your weapon and stop. No statement taken yet.",6,1,"hold") end
            return
        end
        local safeEnd=a.down or a.flee or a.cuffs or a.scared or s.traffic or s.stoodDown or
            (age>1.3 and not (a.aim or a.shot or a.melee))
        if not safeEnd then return end
        -- Check every available eyewitness. A victim who saw the rescue
        -- takes priority, then a willing return witness, then other witnesses.
        local witness,rank=nil,0
        for id,key in pairs(s.corroboration or {}) do
            local w=f.actors[id]
            if w and w.key==key and not w.down and not w.incomplete and w.dist<=24 then
                local rec=self.memory.people[w.key]
                local r=if s.victims[id]==key then 3 elseif rec and rec.score>0 then 2 else 1
                if r>rank then witness,rank=w,r end
            end
        end
        s.backing=witness and witness.id
        s.rescue=rank==3 and not s.traffic
        s.volunteer=rank==2
        local certain=s.confirmed or s.footage or (s.police and not s.defended and not s.pushed)
        if certain or (s.rescue and witness and (near or s.called or age>=1))
            or (s.volunteer and near) then
            self:resolve(f,s,a,"supported")
        elseif near then
            if not s.interview then s.interview=self.now end
            if s.declined or s.explained then return end
            if input=="explain" or input=="witness" then
                if witness then
                    self:resolve(f,s,a,"supported")
                elseif input=="witness" then
                    self:note("No corroboration","No available witness saw both parts of the encounter.",7,2.4,"missing")
                elseif s.usedGun or s.pushed then
                    self:note("Statement recorded","No independent confirmation. The original investigation stays open.",7,4,"unconfirmed")
                    s.explained=true
                else
                    self:resolve(f,s,a,"warning")
                end
            elseif input=="leave" then
                s.declined=true
                self:note("Statement declined","You have not surrendered. Any active case remains open.",7,3,"left")
            elseif not s.declined and not s.explained then
                self:note("Questioning  /  Voluntary","An officer saw only part of the incident.",5,0.65,"interview")
            end
        end
    end
    -- Only a new, directly linked case is eligible. No global clear, no
    -- star-level write, no chase settings, no backdated or missing handles.
    if s.resolved and s.protected and self.now-s.first<45 and f.active and f.validLaw
        and f.incident>=0 and f.incident==s.lawId and f.wanted<=3 and not s.corrected
        and not f.lost and calm(f.me) and not f.uncertain and a.id~=f.me.id then
        if s.outcome=="supported" or (s.outcome=="warning" and f.wanted<=1 and not s.usedGun) then
            -- A chain collision is recorded against the person struck,
            -- not against the car that imparted the push.
            local target=if s.traffic then f.actors[s.injured] else a
            if target and (not s.traffic or target.key==s.injuredKey) then
                s.corrected=true
                out(self,"correct",f.me.id,target.id,{incident=f.incident})
            end
        end
    end
end

function Policy:search(f)
    if not f.active or not f.validLaw or f.additional or f.incident<0 or f.wanted==0 then
        self.searchState=nil
        return
    end
    local r=self.searchState
    if not r or r.id~=f.incident then
        r={id=f.incident}
        self.searchState=r
    end
    -- Only a positive sighting can move the anchor. Never substitute a
    -- hidden player's current coordinates or change the search radius.
    if not f.lost then
        for _,w in ipairs(f.list) do
            if w.cop and f.sees(w,f.me) then
                r.pos,r.at,r.lost=f.me.pos,self.now,false
                break
            end
        end
    elseif r.pos and not r.lost and self.now-r.at<8 and not f.arrest then
        r.lost=true
        out(self,"lastSeen",f.me.id,nil,{incident=f.incident,pos=r.pos})
    end
end

function Policy:reunion(f,input)
    if not self.reunionId then
        local a=self.memory:encounter(f)
        if a then self.reunionId=a.id self.reunionKey=a.key self.reunionTime=self.now end
    end
    local id=self.reunionId
    local a=id and f.actors[id]
    local rec=a and self.memory.people[a.key]
    if not rec or a.key~=self.reunionKey or a.down or not a.safe or not calm(a) then
        self.reunionId=nil
        return
    end
    if a.dist>10 or self.now-self.reunionTime>9 or input=="leave" then
        self.memory:acknowledge(a,f.hours,false)
        self.reunionId=nil
        self:note("Moved on","They leave you alone for now.",3,2.5,"leave")
    elseif input=="explain" and rec.score<0 then
        self.memory:acknowledge(a,f.hours,true)
        self.reunionId=nil
        self:note("Apology",if rec.score<0 then '"Give me some time."' else '"All right. We are square."',5,4,"peace")
    elseif rec.score>=0 then
        self.memory:acknowledge(a,f.hours,false)
        self.reunionId=nil
        self:note("Familiar face",if rec.score>0 then '"Hey, you helped me out. Thanks again!"' else '"Good to see we can be civil."',3,4,"friend")
    else
        if not self.greeted or self.greeted~=a.key then
            out(self,"settle",a.id,nil)
            self.greeted=a.key
        end
        local line=if rec.reason=="car" then '"You again? Stay away from my car."'
            elseif rec.reason=="threat" then '"I remember that gun. Keep your distance."'
            elseif rec.reason=="shove" then '"No more shoving, all right?"'
            elseif rec.score<=-2 then '"I remember that fight. Stay away from me."'
            else '"I remember you. Watch yourself."'
        self:note("Old grudge",line,3,0.7,"rival")
    end
end

function Policy:step(f,input)
    self.now=f.now
    self.commands={}
    if self.now>=self.blockedUntil then self.lastVictim=nil end
    if self.notice and self.notice.untilTime<=self.now then self.notice=nil end
    -- Never reinterpret an explanation as surrender within the same tick.
    local previousTag=self.notice and self.notice.tag
    local recipient=self.officer and f.actors[self.officer]
    if not self.surrender or self.now>=self.surrender or f.incident~=self.surrenderCase
        or f.wanted==0 or f.wanted>2 or not f.me.foot or not calm(f.me) or f.arrest
        or not recipient or not recipient.safe or not recipient.cop or recipient.key~=self.officerKey
        or recipient.dist>=10 or not f.sees(recipient,f.me) then
        self.surrender=nil
        if previousTag=="confirm" then self.notice=nil end
    end
    if f.uncertain then self:lock("Uncertain damage source") end
    if f.additional then self:lock("Multiple active cases") end
    if self.now>=self.nextMemory then
        self.memory:expire(f.hours)
        self.nextMemory=self.now+8
    end
    for id,s in pairs(self.cases) do
        if self.now-s.last>(if s.involved and not s.resolved and not s.declined then 45 else 18) or not relevant(f,s) then self.cases[id]=nil end
    end
    for id,c in pairs(self.contacts) do
        if self.now-c.at>10 or not f.actors[id] then self.contacts[id]=nil end
    end
    for id,record in pairs(self.aimSince) do
        if not f.me.aim or self.now-record.at>=0.4 or not f.actors[id] then self.aimSince[id]=nil end
    end
    self.startClean=self.previousClean==true and f.baseline~=false and self.now>=self.blockedUntil
    -- Record NPC acts before a same-sample reply, but never let a simultaneous
    -- exchange of blows prove self-defense unless an earlier threat was seen.
    local mutual,exchanges,earlier={},{},{}
    for id,case in pairs(self.cases) do
        if self.now-case.last<=4 and not case.resolved and not case.traffic and not case.stoodDown then
            earlier[id]=table.clone(case.victims)
        end
    end
    for _,e in ipairs(f.events) do
        if e.by and e.to and (e.kind=="hit" or e.kind=="jack" or e.kind=="threat") then
            exchanges[e.by]=exchanges[e.by] or {}
            exchanges[e.by][e.to]=true
            if e.by==f.me.id and (e.kind~="threat" or e.firing) then mutual[e.to]=true end
        end
    end
    for _,e in ipairs(f.events) do
        local a,b=f.actors[e.by],f.actors[e.to]
        if a and not a.player and not a.ally and not a.cop and b and a~=b
            and (e.kind=="hit" or e.kind=="jack" or e.kind=="threat" or e.kind=="collision" or e.kind=="ram") then
            -- A clerk shooting back at an established aggressor is also a defender.
            -- If the order of two NPCs' first shots is unknown, make no accusation.
            local returning=earlier[b.id] and earlier[b.id][a.id]==a.key
            local known=earlier[a.id] and earlier[a.id][b.id]==b.key
            local simultaneous=exchanges[b.id] and exchanges[b.id][a.id] and not known
            if not earlier[a.id] and mutual[a.id] and b.player then self:lock("Unclear order of events") end
            if not returning and (not simultaneous or b.player or b.cop) then
                self:open(f,a,b,e)
            end
        end
    end
    for _,e in ipairs(f.events) do
        if e.by==f.me.id and e.kind~="theft" then
            self:respond(f,e,f.me,f.actors[e.to])
        elseif e.kind=="theft" or e.kind=="discovery" or e.kind=="footage" or e.kind=="standDown" or e.kind=="sighting" then
            self:evidence(f,e)
        end
    end
    if f.baseline~=false and f.validLaw and f.active and f.incident>=0 and self.lastLaw~=f.incident
        and not next(self.cases) and not self.minor then
        local direct=false
        for _,w in ipairs(f.list) do
            if w.cop and f.sees(w,f.me) then direct=true break end
        end
        -- A report can arrive without a local observer. Avoid claiming who
        -- called or creating a suspect from the discovery of a scene.
        self:note("Dispatch",if direct then "Patrol has you in sight. The report is being checked."
            elseif f.witnesses then "Witness activity reported. Identity unconfirmed here."
            else "New report. No local eyewitness confirmed.",2,3,"report")
    end
    self.lastLaw=if f.active then f.incident else nil
    if f.filming and self.now>=self.nextCamera and clean(f) and not next(self.cases) and calm(f.me) then
        local cop,d=closestCop(f,f.me,false)
        if cop and d<5 and f.sees(cop,f.me) and f.sees(f.me,cop) then
            self.nextCamera=self.now+30
            self:note("Officer  /  Keep back",'"Keep that camera out of my face." Give the officer space.',3,3,"camera")
        end
    end
    local primary,rank=nil,-1
    for _,s in pairs(self.cases) do
        local a=relevant(f,s)
        if a then
            if a.flee or a.scared or a.cuffs or a.down then s.stoodDown=true end
            if s.crashSeen and not s.involved and s.protected and f.active and f.wanted==1
                and self.now-s.last<=2.5 and f.isLinked and f.me.foot and calm(f.me) then
                local victim=f.actors[s.crashVictim]
                if victim and victim.key==s.crashKey and f.isLinked(victim.id) then
                    s.bystander,s.involved=true,true
                    s.injured,s.injuredKey=victim.id,victim.key
                end
            end
            if s.involved and s.protected and f.active and f.validLaw and f.incident>=0 then
                if s.lawId and s.lawId~=f.incident then s.protected=false
                elseif not s.lawId and self.now-s.last<=4 then s.lawId=f.incident end
            end
            local r=(s.involved and 1000 or 0)+(not s.resolved and 100 or 0)+s.last+0.001*(s.number%100)
            if not primary or r>rank then primary,rank=s,r end
        end
    end
    local request=self:patrol(f)
    local reply=if input=="call" then self:phone(f,request) else nil
    if primary then
        self:review(f,primary,relevant(f,primary),input)
        for _,s in pairs(self.cases) do
            if s~=primary and s.involved then self:review(f,s,relevant(f,s),nil) end
        end
    end
    local m=self.minor
    if m then
        local b=f.actors[m.id]
        if not b or b.key~=m.key or self.now-m.at>4 or not calm(f.me) or not calm(b) or self.now<self.blockedUntil then
            self.minor=nil
        elseif (input=="explain" or b.dist>3.5) and b.safe and not b.cop and not primary then
            if m.contact and f.active and f.wanted==1 and f.validLaw and f.incident>=0 and not f.lost and not f.arrest then
                out(self,"correct",f.me.id,b.id,{incident=f.incident})
            end
            self:note("Minor contact","You backed off. No further complaint.",3,2,"settled")
            self.minor=nil
        end
    end
    if f.arrest then
        self:note("Arrest in progress","This is an arrest. Follow the game's prompts.",10,1,"arrest")
    elseif f.wanted>0 and (not primary or not primary.involved or self.now<self.blockedUntil or primary.declined or primary.explained) then
        local officer,dist=closestCop(f,f.me,false,function(w) return w.dist<10 and f.sees(w,f.me) end)
        if officer and officer.safe and dist<10 and f.wanted<=2 and f.me.foot and calm(f.me) and f.sees(officer,f.me) then
            if input=="explain" and previousTag=="confirm" and self.surrender and self.surrender>self.now and self.officer==officer.id then
                self.surrender=nil
                out(self,"surrender",f.me.id,officer.id)
                self:note("Surrender requested","Hands up. The game decides whether to arrest you.",9,3,"arrest")
            elseif input=="explain" and previousTag=="suspect" then
                self.surrenderCase=f.incident
                self.surrender=self.now+4
                self.officer=officer.id
                self.officerKey=officer.key
                self:note("Confirm surrender","This can lead to arrest. Press again to confirm.",8,4,"confirm")
            elseif input=="leave" then
                self.notice=nil
                self.surrender=nil
            else
                self:note("Suspect  /  Arrest possible","Raising your hands can lead to arrest.",3,0.6,"suspect")
            end
        end
    elseif clean(f) and not primary and not self.minor and calm(f.me) and self.now>=self.blockedUntil then
        self:reunion(f,input)
    end
    self:search(f)
    self.previousClean=clean(f)
    return self.commands,self.notice,reply
end

return Policy
