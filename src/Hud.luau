-- Read-only rendering. UI callbacks never touch game natives or change tasks.
local Hud={}
local function hint(tag,keys)
    if tag=="rival" then return keys.explain.."  Apologize      "..keys.leave.."  Walk away" end
    if tag=="minor" then return keys.explain.."  Apologize" end
    if tag=="interview" or tag=="missing" then
        return keys.explain.."  Explain    "..keys.witness.."  Ask witness    "..keys.leave.."  Decline"
    end
    if tag=="suspect" or tag=="confirm" then
        return keys.explain.."  Surrender for arrest    "..keys.leave.."  Cancel"
    end
    return keys.call.."  Call 911      "..keys.status.."  Status"
end

function Hud.draw(ui,notice,keys,observe)
    if not notice then return end
    local width,height=1280,720
    if ui.viewport_size then
        local w,h=ui.viewport_size()
        if w and h and w>=500 and h>=300 then width,height=w,h end
    end
    local scale=if ui.draw_text_px then math.clamp(height/900,0.88,1.8) else 1
    local w=math.min(width-32,488*scale)
    local x=width-w-22*scale
    local y=height*0.215
    local function label(str,offset,size,r,g,b,weight)
        local px=x+17*scale
        local py=y+offset*scale
        if ui.draw_text_px then
            local ok=ui.draw_text_px(px,py,str,size*scale,r,g,b,1,weight,0)
            if ok then return end
        end
        ui.draw_text(px,py,str,r,g,b,1)
    end
    local line1,line2=notice.text,""
    local maxChars=math.max(28,math.floor((w/scale-29)/8.4))
    if #line1>maxChars then
        local split=string.match(string.sub(line1,1,maxChars),"^.*() ") or maxChars
        line1,line2=string.sub(line1,1,split-1),string.sub(line1,split+1)
    end
    local risk=notice.tag=="confirm" or notice.tag=="offense" or notice.tag=="arrest"
    ui.draw_rect(x,y,w,116*scale,0.036,0.091,0.119,0.94,6*scale)
    ui.draw_rect(x,y,4*scale,116*scale,if risk then 1 else 0.21,if risk then 0.56 else 0.86,if risk then 0.32 else 0.75,1,2)
    label(if observe then "PREVIEW   /   "..notice.title else notice.title,11,16,0.53,0.93,0.83,2)
    label(line1,37,15,0.98,0.98,0.97,0)
    if line2~="" then label(line2,56,15,0.98,0.98,0.97,0) end
    label(hint(notice.tag,keys),86,13,1,0.83,0.5,1)
end
return Hud
