-- Native game UI first: works independently of the optional VISE overlay.
local Interface={}
Interface.__index=Interface

local options={
    interview={{"Explain","Ask a witness","Decline"},{"explain","witness","leave"}},
    missing={{"Explain","Decline"},{"explain","leave"}},
    rival={{"Apologize","Walk away"},{"explain","leave"}},
    confirm={{"Surrender for arrest","Cancel"},{"explain","leave"}},
}
local function invoke(fn,...)
    if type(fn)~="function" then return nil end
    local ok,result,reason=pcall(fn,...)
    if ok then return result,reason end
end

function Interface.new(v,cfg)
    return setmetatable({v=v,cfg=cfg,g=v.gameui or {},sub=v.subtitle or {},
        nextAttempt=0,expires=0,fallback=false},Interface)
end

function Interface:closeNotice()
    if self.id then invoke(self.g.cancel,self.id) end
    if self.subtitle then invoke(self.sub.clear,self.subtitle) end
    self.id,self.subtitle,self.selection,self.signature,self.fallback=nil,nil,nil,nil,false
end

function Interface:close()
    self:closeNotice()
    if self.contact then invoke(self.g.phone_contact_remove,self.contact) end
    self.contact=nil
end

function Interface:poll(now)
    if self.contact then
        local selection,why=invoke(self.g.phone_contact_poll,self.contact)
        if selection==self.contact and selection~=0 then return "call" end
        if why=="not_found" then
            self.contact=nil
            self.nextAttempt=now+1
        end
    elseif now>=self.nextAttempt and invoke(self.g.available) then
        self.nextAttempt=now+15
        local id=invoke(self.g.phone_contact_add,"911","Police assistance",nil,nil)
        if type(id)=="number" and id>0 then self.contact=id end
    end
    if self.selection and self.id and now<self.expires then
        local slot,why=invoke(self.g.hud_poll,self.id)
        if why=="not_found" then self:closeNotice() return nil end
        if type(slot)=="number" and self.selection[slot] then
            local answer=self.selection[slot]
            self:closeNotice()
            return answer
        end
    end
end

function Interface:show(notice,keys,now)
    if not notice then
        if self.signature then self:closeNotice() end
        return
    end
    local tag=notice.tag
    local signature=notice.title.." "..notice.text
    if signature==self.signature and now<self.expires then return end
    self:closeNotice()
    self.signature=signature
    local title=if self.cfg.observeOnly then "Preview / "..notice.title else notice.title
    local body=notice.text
    if tag=="suspect" then body=keys.explain.."  Request surrender. Arrest possible."
    elseif tag=="minor" then body=notice.text.."  "..keys.explain.."  Apologize"
    elseif tag=="incident" then body=notice.text.."  "..keys.call.."  Call 911" end
    local prompt=options[tag]
    if prompt then
        -- Never map ordinary gameplay controls straight to surrender.
        -- Its first stage is always the explicit hotkey.
        if tag=="confirm" then body="This can lead to arrest. Confirm or cancel." end
    end
    local seconds=if prompt then (if tag=="confirm" then 4 else 8) else 4
    self.expires=now+seconds
    -- A direct reply gets its own short subtitle, independent of the
    -- priority and lifetime of an interview, warning or surrender prompt.
    if tag=="reply" then
        local id=invoke(self.sub.show,title.." / "..body,seconds*1000)
        if type(id)=="number" and id>0 then self.subtitle=id return end
    end
    if invoke(self.g.available) then
        local id=invoke(self.g.notice,if prompt then "choice" else "tip",title,body,nil,seconds,if prompt then prompt[1] else nil)
        if type(id)=="number" and id>0 then
            self.id=id
            self.selection=prompt and prompt[2]
            return
        end
    end
    if prompt then
        local choices={}
        for i,k in ipairs(prompt[2]) do table.insert(choices,keys[k].." "..prompt[1][i]) end
        body=body.."  "..table.concat(choices,"  ")
    end
    if tag=="reply" then self.fallback=true return end
    local subtitle=invoke(self.sub.show,title.." / "..body,seconds*1000)
    if type(subtitle)=="number" and subtitle>0 then self.subtitle=subtitle else self.fallback=true end
end
return Interface
