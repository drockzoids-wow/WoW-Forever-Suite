local Suite, equal = ...
local previous = {}
local function Mock(key,value)
    previous[key] = {_G[key]}
    _G[key] = value
end
Mock("UISpecialFrames",{})
Mock("UIParent",{GetEffectiveScale=function() return 1 end,GetWidth=function() return 1000 end,GetHeight=function() return 800 end})
Mock("Constants",{LegacyConsts={LEGACY_POINTS_TRAIT_CURRENCY_ID=4225}})
Mock("C_Traits",{GetTraitCurrencyForAchievement=function(currency,id)
    assert(currency == 4225)
    if id == 6 then return 0 end
    return 1
end})
Mock("GetCategoryList",function() return {10} end)
local count = 8
Mock("GetCategoryNumAchievements",function() return count end)
local data = {
    {"Novice Priest","Reach level 25 for the first time on a Priest."},
    {"Novice Mage","Reach level 25 for the first time on a Mage."},
    {"Novice Spelunker","Complete the following dungeons."},
    {"Journeyman Alchemist","Reach 150 skill in Alchemy for the first time."},
    {"Earned on alt","Already earned",true},
    {"No reward","Ignore"},
    {"Unknown","Progress pending"},
    {"Expert Alchemist","Reach 225 skill in Alchemy for the first time."},
}
Mock("GetAchievementInfo",function(category,index)
    local id = index or category
    local row = data[id]
    return id,row[1],10,row[3] or false,nil,nil,nil,row[2],nil,nil,nil,nil,false
end)
Mock("GetNextAchievement",function(id) if id == 4 then return 8 end end)
Mock("UnitLevel",function() return 23 end)
Mock("UnitFactionGroup",function() return "Alliance" end)
Mock("UnitClass",function() return "Priest","PRIEST" end)
Mock("GetProfessions",function() return nil,2 end)
Mock("GetProfessionInfo",function() return "Alchemy",nil,149,150 end)
Mock("GetAchievementNumCriteria",function(id) return id == 3 and 4 or 1 end)
Mock("GetAchievementCriteriaInfo",function(id,i)
    if id == 3 then return "The Deadmines",0,i < 4,0,1 end
    return "Hidden",0,false,{secret=true},100
end)
local guide = Suite.LegacyGuide
local rows, partial = guide:Scan()
equal(partial,false,"complete category scan")
equal(#rows,6,"skip account completions, zero LP and duplicate chain links")
equal(rows[1].id,4,"149 of 150 beats 23 of 25")
equal(rows[1].steps[1]:find("Fire Oil") ~= nil,true,"remaining profession step")
equal(rows[2].id,1,"current class")
equal(rows[2].steps[1]:find("Darkshire") ~= nil,true,"level and faction destination")
equal(rows[3].progress,"3 / 4","only missing dungeons")
equal(#rows[3].steps,2,"party and one destination")
equal(rows[3].steps[2]:find("Moonbrook") ~= nil,true,"dungeon travel")
equal(rows[4].id,8,"later tier")
equal(rows[4].steps[2]:find("Ainethil") ~= nil,true,"train after crafting to cap")
equal(rows[5].score,nil,"secret progress unranked")
equal(rows[6].other,true,"other class last")
SlashCmdList.WFSLEGACY()
local window = guide.frame
equal(UISpecialFrames[1],window:GetName(),"Escape targets the guide")
equal(window.point[4],0,"fresh guide centered")
window.centerX, window.centerY = 600,320
window.suiteDragHeader:OnDragStart()
window.suiteDragHeader:OnDragStop()
window.close:OnClick()
equal(window:IsShown(),false,"X closes the guide")
local db = Suite.db
Suite.db = Suite.InitializeDB({legacyGuidePosition=db.legacyGuidePosition})
window:ClearAllPoints()
SlashCmdList.WFSLEGACY()
equal(window.point[4],100,"restore horizontal position after reload")
equal(window.point[5],-80,"restore vertical position after reload")
equal(#UISpecialFrames,1,"reopening does not duplicate Escape registration")
local scroll = window.scroll
window.rows[2].description = string.rep("Long route description ",100)
window.buttons[2]:OnClick()
equal(scroll.suiteScrollBar:IsShown(),true,"long route has a scrollbar")
scroll:OnMouseWheel(-1)
equal(scroll.verticalScroll,40,"wheel scrolls details")
equal(scroll.suiteScrollBar.thumbTop > 0,true,"thumb tracks wheel movement")
window.buttons[3]:OnClick()
equal(scroll.verticalScroll,0,"new selection starts at top")
equal(scroll.suiteScrollBar:IsShown(),false,"short route hides scrollbar")
local list = window.list
equal(list.suiteScrollBar:IsShown(),false,"short challenge list fits")
for id=9,32 do data[id] = {"Challenge "..id,"Progress pending"} end
count = 32
window.refresh:OnClick()
equal(list.suiteScrollBar:IsShown(),true,"long challenge list scrolls")
window.rows[2].description = string.rep("Long route description ",100)
window.buttons[2]:OnClick()
scroll:OnMouseWheel(-1)
window.buttons[2]:OnMouseWheel(-100)
equal(list.verticalScroll,list.suiteMaximum,"wheel over a challenge reaches bottom")
equal(window.index,2,"scrolling does not change selection")
equal(scroll.verticalScroll,40,"list scroll preserves detail offset")
local last = window.buttons[#window.rows-window.first+1]
equal(last.title:GetText(),window.rows[#window.rows].name,"last challenge reachable")
last:OnClick()
equal(window.index,#window.rows,"select last challenge")
equal(list.verticalScroll,list.suiteMaximum,"selection preserves list offset")
count = 8
window.refresh:OnClick()
equal(list.verticalScroll,0,"refresh returns to first challenge")
equal(list.suiteScrollBar:IsShown(),false,"shrinking list hides scrollbar")
equal(window.buttons[7]:IsShown(),false,"unused rows hidden")
Suite.db = db
db.legacyGuidePosition = nil
SlashCmdList.WFSLEGACY()
data[4][3] = true
equal(guide:Scan()[1].id,1,"completion advances recommendation")
C_Traits = nil
equal(select(2,guide:Scan()),true,"unavailable rewards")
for key, saved in pairs(previous) do _G[key] = saved[1] end
