local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local farmrare, autoCount, uiVisible = false, true, false
local currentScale = 0.5
local lastUpdateTick = 0
local globalCache = nil
local notifiedFinish = false 

-- [MODULES CHUẨN TỪ DUMP]
local ClientStatCache = require(ReplicatedStorage:WaitForChild("ClientStatCache"))
local TimeString = require(ReplicatedStorage:WaitForChild("TimeString"))
local BlenderRecipes = require(ReplicatedStorage:WaitForChild("BlenderRecipes"))
local OsTime = require(ReplicatedStorage:WaitForChild("OsTime"))
local ItemPackages = require(ReplicatedStorage:WaitForChild("ItemPackages"))

-- [CRAFTING & INVENTORY DATA]
local function GetInv()
    if tick() - lastUpdateTick > 1.2 then
        local s, d = pcall(function() return ClientStatCache:Get() end)
        if s then globalCache = d lastUpdateTick = tick() end
    end
    return globalCache or {}
end

local function Fetch(name) 
    local inv = GetInv()
    local eggs = inv.Eggs or {}
    return tonumber(eggs[name]) or 0 
end

local recipeOrder = {"RedExtract", "BlueExtract", "Enzymes", "Oil", "Glue", "TropicalDrink", "Gumdrops", "MoonCharm", "Glitter", "StarJelly", "PurplePotion", "SoftWax", "HardWax", "SwirledWax", "CausticWax", "FieldDice", "SmoothDice", "LoadedDice", "SuperSmoothie", "Turpentine"}
local recipes = { 
    RedExtract = {Strawberry=50, RoyalJelly=10}, 
    BlueExtract = {Blueberry=50, RoyalJelly=10}, 
    Enzymes = {Pineapple=50, RoyalJelly=10}, 
    Oil = {SunflowerSeed=50, RoyalJelly=10}, 
    Glue = {Gumdrops=50, RoyalJelly=10}, 
    TropicalDrink = {Coconut=10, Enzymes=2, Oil=2}, 
    Gumdrops = {Blueberry=3, Strawberry=3, Pineapple=3}, 
    MoonCharm = {Pineapple=5, Gumdrops=5, RoyalJelly=1}, 
    Glitter = {MoonCharm=25, MagicBean=1}, 
    StarJelly = {RoyalJelly=100, Glitter=3}, 
    PurplePotion = {Neonberry=3, RedExtract=3, BlueExtract=3, Glue=3}, 
    SoftWax = {Honeysuckle=5, Oil=1, Enzymes=1, RoyalJelly=10}, 
    HardWax = {SoftWax=3, Enzymes=3, Bitterberry=33, RoyalJelly=33}, 
    SwirledWax = {HardWax=3, SoftWax=9, PurplePotion=6, RoyalJelly=3333}, 
    CausticWax = {HardWax=5, Enzymes=5, Neonberry=25, RoyalJelly=5252}, 
    FieldDice = {SoftWax=1, Whirligig=1, RedExtract=1, BlueExtract=1}, 
    SmoothDice = {FieldDice=3, SoftWax=3, Whirligig=3, Oil=3}, 
    LoadedDice = {SmoothDice=3, HardWax=3, Oil=3, Glue=1}, 
    SuperSmoothie = {Neonberry=3, StarJelly=3, PurplePotion=3, TropicalDrink=6}, 
    Turpentine = {SuperSmoothie=10, CausticWax=10, StarJelly=100, Honeysuckle=1000} 
}
local inventoryItems = {"RedExtract","BlueExtract","Enzymes","Oil","Glue","TropicalDrink","Gumdrops","MoonCharm","Glitter","StarJelly","PurplePotion","SoftWax","HardWax","SwirledWax","CausticWax","FieldDice","SmoothDice","LoadedDice","SuperSmoothie","Turpentine","Strawberry","Blueberry","Pineapple","SunflowerSeed","RoyalJelly","Coconut","Neonberry","Honeysuckle","Bitterberry","Whirligig","MagicBean"}

local function CalcMax(name)
    local r = recipes[name]; if not r then return 0 end
    local m = math.huge; for ing, req in pairs(r) do m = math.min(m, math.floor(Fetch(ing)/req)) end
    return (m == math.huge) and 0 or m
end

-- [HÀM THÔNG BÁO]
local function Notify(title, msg)
    StarterGui:SetCore("SendNotification", {
        Title = title,
        Text = msg,
        Duration = 5,
        Icon = "rbxassetid://4458901886"
    })
end

-- [HÀM LẤY ICON TỪ GAME]
local function GetItemIcon(itemName)
    local eggTypes = ReplicatedStorage:FindFirstChild("EggTypes")
    if eggTypes then
        local iconData = eggTypes:FindFirstChild(itemName .. "Icon")
        if iconData then
            if iconData:IsA("Decal") then return iconData.Texture
            elseif iconData:IsA("ImageLabel") then return iconData.Image
            elseif iconData:IsA("StringValue") then return iconData.Value
            end
        end
    end
    return ""
end

-- [[ TWEEN CORE + TÌM OBJECT THEO TÊN (ĐƯA LÊN TRÊN ĐỂ MỌI TÍNH NĂNG DÙNG CHUNG) ]]
local currentTween = nil
local actionBusy = false
local BLENDER_CF = CFrame.new(-424, 69, 37)
local TWEEN_SPEED = 6 * 10 -- mức 6 như VIet69 = 60 studs/giây. Càng nhỏ càng chậm
local function TweenTo(cf)
    _G.StopTweening = false
    
    local char = player.Character or player.CharacterAdded:Wait()
    local root = char:WaitForChild("HumanoidRootPart")

    if currentTween then currentTween:Cancel() end

    local dist = (root.Position - cf.Position).Magnitude
    if dist < 0.5 then return true end

    root.Anchored = true
    
    local tweenInfo = TweenInfo.new(dist / TWEEN_SPEED, Enum.EasingStyle.Linear)
    local tw = TweenService:Create(root, tweenInfo, {CFrame = cf})
    currentTween = tw
    
    tw:Play()

    task.spawn(function()
        while tw.PlaybackState == Enum.PlaybackState.Playing do
            if _G.StopTweening then
                tw:Cancel()
                root.Anchored = false
                break
            end
            task.wait(0.1)
        end
    end)

    local state = tw.Completed:Wait()
    root.Anchored = false
    if currentTween == tw then currentTween = nil end
    return state == Enum.PlaybackState.Completed and not _G.StopTweening
end

local function ExtractCFrameFromInstance(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then
        return inst.CFrame
    elseif inst:IsA("Model") then
        if inst.PrimaryPart then
            return inst.PrimaryPart.CFrame
        end
        local pivot = inst:GetPivot()
        if pivot and pivot ~= CFrame.new(0, 0, 0) then
            return pivot
        end
    end
    local firstPart = inst:FindFirstChildWhichIsA("BasePart", true)
    if firstPart then
        return firstPart.CFrame
    end
    return nil
end

local function ParseTargetName(rawInput)
    local text = rawInput:match("^%s*(.-)%s*$") or ""
    local inBrackets = text:match('%["([^"]+)%]%s*$') or text:match("%['([^']+)'%]%s*$")
    if inBrackets and inBrackets ~= "" then return inBrackets end
    
    local inQuotes = text:match('"([^"]+)"') or text:match("'([^']+)'")
    if inQuotes and inQuotes ~= "" then return inQuotes end

    local afterDot = text:match("%.([^%.]+)$")
    if afterDot and afterDot ~= "" and not afterDot:find("%(") then
        return afterDot
    end

    return text
end

local function FindTargetObject(name)
    local cleanName = name:lower():gsub("%s+", "")
    local exactMatch = nil
    local partialMatch = nil
    local myChar = player.Character

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if not (myChar and obj:IsDescendantOf(myChar)) then
            local objName = obj.Name:lower():gsub("%s+", "")
            if objName == cleanName then
                if ExtractCFrameFromInstance(obj) then
                    exactMatch = obj
                    break
                end
            elseif not partialMatch and string.find(objName, cleanName, 1, true) then
                if ExtractCFrameFromInstance(obj) then
                    partialMatch = obj
                end
            end
        end
    end

    return exactMatch or partialMatch
end

-- Kiểm tra đang đứng gần vị trí chưa
local function IsNear(cf, radius)
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    return (root.Position - cf.Position).Magnitude <= (radius or 15)
end

-- Tween tới vị trí nếu chưa ở gần (true = đã tới nơi)
local function EnsureNear(cf, radius)
    if IsNear(cf, radius) then return true end
    return TweenTo(cf)
end

-- Tween tới Blender rồi mới chạy remote
local function GoBlenderThen(fn)
    task.spawn(function()
        if actionBusy then Notify("Busy", "Đang thực hiện thao tác khác, đợi xíu!") return end
        actionBusy = true
        local ok = EnsureNear(BLENDER_CF, 12)
        if ok then
            pcall(fn)
        else
            Notify("Blender", "Di chuyển bị huỷ, không gọi remote!")
        end
        actionBusy = false
    end)
end

-- Tween tới object (tìm theo tên) rồi mới chạy remote. Trả về true nếu đã chạy.
local function TweenToNameAndRun(name, fn)
    local obj = FindTargetObject(name)
    local cf = obj and ExtractCFrameFromInstance(obj)
    if not cf then
        Notify("Thất bại", 'Không tìm thấy: "' .. name .. '"')
        return false
    end
    Notify("Teleport", "Đang tới " .. obj.Name .. "...")
    local target = cf + Vector3.new(0, 3.5, 0)
    if not EnsureNear(target, 12) then
        Notify("Teleport", "Di chuyển bị huỷ, không gọi remote!")
        return false
    end
    pcall(fn)
    return true
end

-- [[ CONFIG PER-ACC + AUTO MUA SLOT HIVE ]]
local CONFIG_FILE = "BSS_Config_" .. player.Name .. ".json" -- mỗi acc 1 file riêng

local slotCfg = {
    AutoSlot = false,              -- bật/tắt auto mua slot
    SlotTarget = 40,               -- mua tới bao nhiêu slot (26-50)
    SlotTweenName = "MountainTop", -- tên object để tween tới trước khi mua
    CheckInterval = 5,             -- giây giữa mỗi lần kiểm tra
}

local function SaveConfig()
    if not writefile then return end
    pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(slotCfg)) end)
end

local function LoadConfig()
    if isfile and readfile and isfile(CONFIG_FILE) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
        if ok and type(data) == "table" then
            for k, v in pairs(slotCfg) do
                if type(data[k]) == type(v) then slotCfg[k] = data[k] end
            end
        end
    end
    SaveConfig() -- tạo file nếu chưa có, bổ sung key còn thiếu
end
LoadConfig()

local MAX_SLOTS, BASE_SLOTS = 50, 25
-- SLOT_PRICE[n] = giá để lên (25 + n) slot
local SLOT_PRICE = {
    3000000, 7750000, 14562500, 24057292, 37085938,
    54774609, 78597363, 110474899, 152902986, 209117953,
    283309237, 380891931, 508855908, 676212647, 894566712,
    1327768458, 2375844017, 4554611273, 9296140310, 20132877003,
    46154052716, 111775127496, 285456003884, 767503162196, 2169203229760,
}

local function GetHoney()
    local cs = player:FindFirstChild("CoreStats")
    local h = cs and cs:FindFirstChild("Honey")
    return h and h.Value or 0
end

local function GetMyHive()
    local hives = Workspace:FindFirstChild("Honeycombs")
    if not hives then return nil end
    for _, hive in ipairs(hives:GetChildren()) do
        local owner = hive:FindFirstChild("Owner")
        if owner then
            if owner:IsA("ObjectValue") and owner.Value == player then return hive end
            if owner:IsA("StringValue") and owner.Value == player.Name then return hive end
            if owner:IsA("IntValue") and owner.Value == player.UserId then return hive end
        end
    end
    return nil
end

-- Trả về số slot đã mở (ô có bee + ô trống, không tính ô khoá)
local function ReadSlots()
    local hive = GetMyHive()
    local cells = hive and hive:FindFirstChild("Cells")
    if not cells then return nil end
    local slots = 0
    for _, cell in ipairs(cells:GetChildren()) do
        local beeVal = cell:FindFirstChild("Bee")
        if beeVal then
            local lock = cell:FindFirstChild("CellLocked")
            if not (lock and lock.Value == true) then slots += 1 end
        end
    end
    return slots
end

local function NextSlotPrice(slots)
    return SLOT_PRICE[slots - (BASE_SLOTS - 1)] -- nil nếu đã tối đa
end

local function FireBuySlot()
    local ok, err = pcall(function()
        ReplicatedStorage.Events.ItemPackageEvent:InvokeServer("Purchase", {
            ["Type"] = "Hive Slot",
            ["Amount"] = 1,
            ["Category"] = "HiveSlot"
        })
    end)
    if not ok then warn("[SLOT] Mua lỗi:", err) return false end
    pcall(function() ReplicatedStorage.Events.RetrievePlayerStats:InvokeServer() end)
    return true
end

-- Hàm UI sẽ gán lại để cập nhật nút toggle
local slotUiRefresh = function() end

local function SetAutoSlot(v)
    slotCfg.AutoSlot = v
    SaveConfig()
    slotUiRefresh()
end

-- Chạy SAU khi đã tween tới MountainTop: mua liên tục tới khi đủ target hoặc hết honey
local function BuyUntilTarget()
    local bought = 0
    while true do
        if _G.StopTweening then break end
        local slots = ReadSlots()
        local target = math.min(slotCfg.SlotTarget, MAX_SLOTS)
        if not slots or slots >= target then break end
        local price = NextSlotPrice(slots)
        if not price or GetHoney() < price then break end

        local honeyBefore = GetHoney()
        if not FireBuySlot() then break end
        task.wait(1.5)

        local newSlots = ReadSlots()
        if (newSlots and newSlots > slots) or (honeyBefore - GetHoney()) >= price * 0.5 then
            bought += 1
        else
            Notify("Slot", "Mua không thành công, dừng lượt này!")
            break
        end
    end
    local now = ReadSlots()
    Notify("Slot", "Mua " .. bought .. " slot. Hiện có " .. tostring(now) .. "/" .. slotCfg.SlotTarget)
end

-- Vòng lặp nền: chỉ tween đi khi ĐỦ TIỀN mua slot tiếp theo
task.spawn(function()
    while true do
        task.wait(math.max(1, slotCfg.CheckInterval))
        if slotCfg.AutoSlot and not actionBusy then
            local slots = ReadSlots()
            local target = math.min(slotCfg.SlotTarget, MAX_SLOTS)
            if slots and slots < target then
                local price = NextSlotPrice(slots)
                if price and GetHoney() >= price then
                    actionBusy = true
                    local ok = TweenToNameAndRun(slotCfg.SlotTweenName, BuyUntilTarget)
                    actionBusy = false
                    if not ok then
                        -- bị STOP hoặc không tìm thấy object: tắt toggle để khỏi lặp
                        SetAutoSlot(false)
                        Notify("Slot", "Đã tắt Auto Slot (tween thất bại/bị huỷ)")
                    end
                end
            end
        end
    end
end)

-- [DỌN DẸP UI CŨ]
if playerGui:FindFirstChild("IntegratedUI") then playerGui.IntegratedUI:Destroy() end

local screenGui = Instance.new("ScreenGui", playerGui)
screenGui.Name = "IntegratedUI"
screenGui.ResetOnSpawn = false

-- [NÚT MỞ MENU]
local mainToggle = Instance.new("TextButton", screenGui)
mainToggle.Size = UDim2.new(0, 180, 0, 50); mainToggle.Position = UDim2.new(1, -200, 0, 20); mainToggle.BackgroundColor3 = Color3.fromRGB(30, 30, 30); mainToggle.Text = "OPEN MENU"; mainToggle.TextColor3 = Color3.new(1, 1, 1); mainToggle.TextSize = 24
Instance.new("UICorner", mainToggle).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", mainToggle).Color = Color3.fromRGB(0, 255, 120)

-- [KHUNG CHÍNH]
local mainFrame = Instance.new("Frame", screenGui)
mainFrame.Size = UDim2.new(0, 1250, 0, 650); mainFrame.AnchorPoint = Vector2.new(0.5, 0.5); mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0); mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); mainFrame.Visible = false; mainFrame.Active = true; mainFrame.Draggable = true 
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 15)
local masterScale = Instance.new("UIScale", mainFrame); masterScale.Scale = currentScale

local function EnableScrollLock(scrollFrame)
    scrollFrame.MouseEnter:Connect(function() mainFrame.Draggable = false end)
    scrollFrame.MouseLeave:Connect(function() mainFrame.Draggable = true end)
end

-- [COL 1: INVENTORY]
local col1 = Instance.new("Frame", mainFrame)
col1.Size = UDim2.new(0, 260, 1, -40); col1.Position = UDim2.new(0, 20, 0, 20); col1.BackgroundColor3 = Color3.fromRGB(15, 15, 15); Instance.new("UICorner", col1)
local invHeader = Instance.new("TextLabel", col1); invHeader.Size = UDim2.new(1, 0, 0, 45); invHeader.Text = "INVENTORY"; invHeader.TextSize = 26; invHeader.TextColor3 = Color3.fromRGB(255, 200, 0); invHeader.BackgroundTransparency = 1
local searchBar = Instance.new("TextBox", col1); searchBar.Size = UDim2.new(1, -20, 0, 40); searchBar.Position = UDim2.new(0, 10, 0, 55); searchBar.PlaceholderText = "Search..."; searchBar.TextSize = 22; searchBar.BackgroundColor3 = Color3.fromRGB(40, 40, 40); searchBar.TextColor3 = Color3.new(1, 1, 1); Instance.new("UICorner", searchBar)
local invScroll = Instance.new("ScrollingFrame", col1); invScroll.Size = UDim2.new(1, -10, 1, -120); invScroll.Position = UDim2.new(0, 5, 0, 105); invScroll.BackgroundTransparency = 1; invScroll.ScrollBarThickness = 6; EnableScrollLock(invScroll); invScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local invListLayout = Instance.new("UIListLayout", invScroll); invListLayout.Padding = UDim.new(0, 10)

local itemRows = {}
for _, name in ipairs(inventoryItems) do
    local r = Instance.new("Frame", invScroll); r.Size = UDim2.new(1, 0, 0, 45); r.BackgroundTransparency = 1
    local icon = Instance.new("ImageLabel", r); icon.Size = UDim2.new(0, 38, 0, 38); icon.Position = UDim2.new(0, 5, 0.5, -19); icon.Image = GetItemIcon(name); icon.BackgroundTransparency = 1
    local l = Instance.new("TextLabel", r); l.Size = UDim2.new(1, -55, 1, 0); l.Position = UDim2.new(0, 50, 0, 0); l.BackgroundTransparency = 1; l.Text = name .. ": 0"; l.TextSize = 22; l.TextColor3 = Color3.new(1, 1, 1); l.TextXAlignment = Enum.TextXAlignment.Left; itemRows[name] = {Frame = r, Label = l}
end

-- [COL 2: TELEPORT]
local col2 = Instance.new("Frame", mainFrame); col2.Size = UDim2.new(0, 230, 1, -40); col2.Position = UDim2.new(0, 300, 0, 20); col2.BackgroundColor3 = Color3.fromRGB(15, 15, 15); Instance.new("UICorner", col2)
local tweenScroll = Instance.new("ScrollingFrame", col2); tweenScroll.Size = UDim2.new(1, -10, 1, -20); tweenScroll.Position = UDim2.new(0, 5, 0, 10); tweenScroll.BackgroundTransparency = 1; tweenScroll.ScrollBarThickness = 6; EnableScrollLock(tweenScroll); Instance.new("UIListLayout", tweenScroll).Padding = UDim.new(0, 8)

-- [COL 3: CONTROLS & CHECK BLENDER]
local col3 = Instance.new("Frame", mainFrame); col3.Size = UDim2.new(0, 320, 1, -40); col3.Position = UDim2.new(0, 550, 0, 20); col3.BackgroundTransparency = 1
local manualInput = Instance.new("TextBox", col3); manualInput.Size = UDim2.new(1, -20, 0, 55); manualInput.PlaceholderText = "Manual Count"; manualInput.TextSize = 24; manualInput.BackgroundColor3 = Color3.fromRGB(50, 50, 50); manualInput.TextColor3 = Color3.new(1, 1, 1); Instance.new("UICorner", manualInput)
local resLabel = Instance.new("TextLabel", col3); resLabel.Size = UDim2.new(1, 0, 0, 45); resLabel.Position = UDim2.new(0, 0, 0, 65); resLabel.Text = "Result: 0 Mooncharms"; resLabel.TextSize = 22; resLabel.TextColor3 = Color3.new(0, 1, 1); resLabel.BackgroundTransparency = 1

-- [SLOT AUTO BUY UI: textbox target + toggle]
local slotBox = Instance.new("TextBox", col3)
slotBox.Size = UDim2.new(0.5, -15, 0, 55); slotBox.Position = UDim2.new(0, 10, 0, 118)
slotBox.PlaceholderText = "Target slot (26-50)"; slotBox.Text = tostring(slotCfg.SlotTarget)
slotBox.TextSize = 18; slotBox.BackgroundColor3 = Color3.fromRGB(50, 50, 50); slotBox.TextColor3 = Color3.new(1, 1, 1)
slotBox.ClearTextOnFocus = false
Instance.new("UICorner", slotBox)

local slotToggle = Instance.new("TextButton", col3)
slotToggle.Size = UDim2.new(0.5, -15, 0, 55); slotToggle.Position = UDim2.new(0.5, 5, 0, 118)
slotToggle.TextSize = 18; slotToggle.TextColor3 = Color3.new(1, 1, 1)
Instance.new("UICorner", slotToggle)

slotUiRefresh = function()
    slotToggle.Text = slotCfg.AutoSlot and "Auto Slot: ON" or "Auto Slot: OFF"
    slotToggle.BackgroundColor3 = slotCfg.AutoSlot and Color3.fromRGB(0, 160, 100) or Color3.fromRGB(60, 60, 60)
end
slotUiRefresh()

slotBox.FocusLost:Connect(function()
    local v = tonumber(slotBox.Text)
    if v then
        v = math.clamp(math.floor(v), BASE_SLOTS + 1, MAX_SLOTS)
        slotCfg.SlotTarget = v
        SaveConfig()
    end
    slotBox.Text = tostring(slotCfg.SlotTarget)
end)

slotToggle.MouseButton1Click:Connect(function()
    SetAutoSlot(not slotCfg.AutoSlot)
    Notify("Slot", slotCfg.AutoSlot and ("Bật: mua tới " .. slotCfg.SlotTarget .. " slot") or "Đã tắt Auto Slot")
end)

local function BuildControlBtn(text, y, color, func)
    local b = Instance.new("TextButton", col3); b.Size = UDim2.new(1, -20, 0, 50); b.Position = UDim2.new(0, 10, 0, y); b.Text = text; b.TextSize = 22; b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1, 1, 1); Instance.new("UICorner", b); b.MouseButton1Click:Connect(func)
end

BuildControlBtn("STOP BLENDER", 185, Color3.fromRGB(150, 0, 0), function()
    GoBlenderThen(function()
        ReplicatedStorage.Events.BlenderCommand:InvokeServer("StopOrder")
    end)
end)
BuildControlBtn("FINISH BY TICKETS", 245, Color3.fromRGB(0, 120, 0), function()
    GoBlenderThen(function()
        ReplicatedStorage.Events.BlenderCommand:InvokeServer("SpeedUpOrder")
    end)
end)

-- [ĐỌC CHỈ SỐ "NEW" TỪ POPUP MOON AMULET]
local function CleanText(t)
    return (tostring(t):gsub("<[^>]+>", ""))
end

local function GetPath(o)
    local p = o.Name
    local cur = o.Parent
    while cur and cur ~= game do
        p = cur.Name .. "." .. p
        cur = cur.Parent
    end
    return p
end

local function IsVisibleGui(o)
    local cur = o
    while cur and cur ~= playerGui do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur = cur.Parent
    end
    return true
end

local function GetNewAmuletStats()
    -- 1. Tìm nút "Replace" / "Keep Old" đang hiển thị
    local anchor
    for _, o in ipairs(playerGui:GetDescendants()) do
        if (o:IsA("TextButton") or o:IsA("TextLabel")) and not o:IsDescendantOf(screenGui) then
            local t = CleanText(o.Text):lower():gsub("%s", "")
            if (t == "replace" or t == "keepold") and IsVisibleGui(o) then
                anchor = o
                break
            end
        end
    end
    if not anchor then return nil end

    -- 2. Đi ngược lên tới khi gom được label chỉ số ở ít nhất 2 cột (Old + New)
    local root, cands = anchor, {}
    for _ = 1, 8 do
        root = root.Parent
        if not root or root == playerGui then break end
        cands = {}
        local minX, maxX = math.huge, -math.huge
        for _, o in ipairs(root:GetDescendants()) do
            if o:IsA("TextLabel") and not o:IsDescendantOf(screenGui) and IsVisibleGui(o) then
                if CleanText(o.Text):find("%+%s*%d") then
                    table.insert(cands, o)
                    local cx = o.AbsolutePosition.X + o.AbsoluteSize.X / 2
                    if cx < minX then minX = cx end
                    if cx > maxX then maxX = cx end
                end
            end
        end
        if #cands >= 2 and (maxX - minX) > 20 then break end
    end

    if #cands == 0 then
        print("[AMULET] Thấy nút Replace nhưng không có label chỉ số nào. Các label đang hiện trong popup:")
        if root then
            for _, o in ipairs(root:GetDescendants()) do
                if o:IsA("TextLabel") and IsVisibleGui(o) and CleanText(o.Text) ~= "" then
                    print(string.format("  %s | X=%d | %q", GetPath(o), o.AbsolutePosition.X, CleanText(o.Text)))
                end
            end
        end
        return nil
    end

    -- 3. Cột New = cột nằm bên phải nhất. Lấy mọi label cùng cột đó, xếp từ trên xuống
    local newCX = -math.huge
    for _, l in ipairs(cands) do
        local cx = l.AbsolutePosition.X + l.AbsoluteSize.X / 2
        if cx > newCX then newCX = cx end
    end
    local col = {}
    for _, l in ipairs(cands) do
        local cx = l.AbsolutePosition.X + l.AbsoluteSize.X / 2
        if math.abs(cx - newCX) <= 40 then table.insert(col, l) end
    end
    table.sort(col, function(a, b) return a.AbsolutePosition.Y < b.AbsolutePosition.Y end)

    local lines = {}
    for _, l in ipairs(col) do
        print("[AMULET] Label NEW:", GetPath(l), string.format("%q", CleanText(l.Text)))
        local t = CleanText(l.Text):gsub("\r", ""):match("^%s*(.-)%s*$")
        if t ~= "" then table.insert(lines, t) end
    end
    if #lines == 0 then return nil end
    return "\n" .. table.concat(lines, "\n")
end

local function ClaimAmulet(stats)
    local claimArgs = {
        [1] = "Moon",
        [2] = "Moon Amulet",
        [3] = stats
    }
    local ok, err = pcall(function()
        ReplicatedStorage.Events.ClientAcceptAmulet:FireServer(unpack(claimArgs))
    end)
    if ok then
        print("[AMULET] Đã Claim:", stats)
        Notify("Moon Amulet", "Đã Claim: " .. stats:gsub("\n", " | "))
    else
        warn("[AMULET] Claim lỗi:", err)
        Notify("Moon Amulet", "Claim lỗi: " .. tostring(err))
    end
end

BuildControlBtn("Take moon amulet", 305, Color3.fromRGB(0, 120, 180), function()
    local moonCount = Fetch("MoonCharm")
    if moonCount >= 1100 then
        task.spawn(function()
            if actionBusy then Notify("Busy", "Đang thực hiện thao tác khác, đợi xíu!") return end
            actionBusy = true
            TweenToNameAndRun("Moon Amulet Generator", function()
                -- 1. Vòng lặp lấy amulet
                for i = 1, 11 do
                    ReplicatedStorage:WaitForChild("Events"):WaitForChild("ToyEvent"):FireServer("Moon Amulet Generator")
                    task.wait(0.5)
                end

                -- 2. Chờ popup hiện rồi đọc chỉ số New (tối đa 10 giây)
                local newStats
                for _ = 1, 20 do
                    newStats = GetNewAmuletStats()
                    if newStats then break end
                    task.wait(0.5)
                end

                if not newStats then
                    newStats = "\n+250,000 Capacity\n+7% Bond From Treats\n+101% Pineapple Patch Pollen"
                    Notify("Moon Amulet", "Không đọc được chỉ số New, dùng chuỗi mặc định!")
                end

                -- 3. Claim với chỉ số New vừa đọc
                ClaimAmulet(newStats)
            end)
            actionBusy = false
        end)
    else
        Notify("Moon Amulet", "Thiếu Moon Charm! (Cần 1100)")
    end
end)

-- NÚT MUA 3 PLANTER: bỏ qua cái đã có, cái chưa có thì đủ Honey + nguyên liệu mới tween tới mua
local ESSENTIAL_PLANTERS = {
    { Type = "Blue ClayPlanter", Name = "Blue Clay Planter" },
    { Type = "Red ClayPlanter",  Name = "Red Clay Planter" },
    { Type = "TackyPlanter",     Name = "Tacky Planter" },
}

-- Gọi hàm của module game ở identity 5 (cách VIet69 đang làm)
local function GameCall(fn, ...)
    local result
    task.spawn(function(...)
        if setthreadidentity then pcall(setthreadidentity, 5) end
        result = table.pack(pcall(fn, ...))
    end, ...)
    local deadline = os.clock() + 10
    while not result and os.clock() < deadline do task.wait() end
    if not result then return false, "game không trả lời" end
    return table.unpack(result, 1, result.n)
end

-- Lấy stats mới nhất (không dùng cache 1.2s của GetInv)
local function FreshStats()
    local ok, stats = GameCall(function() return ClientStatCache:Get() end)
    if ok and type(stats) == "table" and stats.Eggs and stats.Totals then return stats end
    return nil
end

-- Đã có = đang nằm trong túi, hoặc từng mua, hoặc từng được nhận
local function OwnsPlanter(stats, planterType)
    local totals = stats.Totals
    local bought = totals.Purchases and totals.Purchases.Eggs or {}
    local received = totals.EggsReceived or {}
    return (tonumber(stats.Eggs[planterType]) or 0) > 0
        or (tonumber(bought[planterType]) or 0) > 0
        or (tonumber(received[planterType]) or 0) > 0
end

-- Trả về: đủ hay không, danh sách thứ còn thiếu
local function CheckCost(stats, planterType)
    local package = { Type = planterType, Category = "Eggs", Amount = 1 }
    local ok, cost = GameCall(ItemPackages.GetCost, package, stats)
    if not ok or type(cost) ~= "table" then return false, "không đọc được giá" end

    local missing = {}
    for _, part in ipairs(cost[1] and cost or { cost }) do
        if part.Category == "Honey" then
            if GetHoney() < part.Amount then table.insert(missing, "Honey") end
        else
            local okHas, has = GameCall(ItemPackages.PlayerHas, part, stats)
            if not (okHas and has) then
                table.insert(missing, tostring(part.Type or part.Category) .. " x" .. tostring(part.Amount))
            end
        end
    end
    return #missing == 0, table.concat(missing, ", ")
end

local function BuyPlanter(info)
    local stats = FreshStats()
    if not stats then
        Notify("Planter", "Không đọc được dữ liệu, bỏ qua " .. info.Name)
        return
    end
    if OwnsPlanter(stats, info.Type) then
        Notify("Planter", "Đã có " .. info.Name .. ", bỏ qua")
        return
    end
    local enough, missing = CheckCost(stats, info.Type)
    if not enough then
        Notify("Planter", info.Name .. " thiếu: " .. missing)
        return
    end

    TweenToNameAndRun(info.Type, function()
        Notify("Planter", "Đang mua " .. info.Name .. "...")
        local ok, err = pcall(function()
            ReplicatedStorage.Events.ItemPackageEvent:InvokeServer("Purchase", {
                ["Type"] = info.Type,
                ["Amount"] = 1,
                ["Category"] = "Eggs"
            })
        end)
        if not ok then warn("[PLANTER] Mua lỗi:", err) return end

        -- Chờ tối đa 5 giây để xác nhận đã nhận được
        for _ = 1, 10 do
            task.wait(0.5)
            local after = FreshStats()
            if after and OwnsPlanter(after, info.Type) then
                lastUpdateTick = 0
                Notify("Planter", "Đã mua " .. info.Name)
                return
            end
        end
        Notify("Planter", "Chưa xác nhận được " .. info.Name .. ", kiểm tra lại túi đồ")
    end)
end

BuildControlBtn("Buy 3 essential planter", 365, Color3.fromRGB(200, 100, 0), function()
    task.spawn(function()
        if actionBusy then Notify("Busy", "Đang thực hiện thao tác khác, đợi xíu!") return end
        actionBusy = true
        _G.StopTweening = false

        local ok, err = pcall(function()
            for _, info in ipairs(ESSENTIAL_PLANTERS) do
                if _G.StopTweening then break end
                BuyPlanter(info)
                task.wait(1)
            end
        end)
        if not ok then warn("[PLANTER]", err) end

        actionBusy = false
    end)
end)

-- [[ KHU VỰC TÌM KIẾM PATH / TÊN VÀ TWEEN (Y = 425) ]]
local customSearchBox = Instance.new("TextBox", col3)
customSearchBox.Size = UDim2.new(1, -150, 0, 48)
customSearchBox.Position = UDim2.new(0, 10, 0, 425)
customSearchBox.PlaceholderText = 'Nhập tên hoặc path ["..."]'
customSearchBox.Text = ""
customSearchBox.TextSize = 15
customSearchBox.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
customSearchBox.TextColor3 = Color3.new(1, 1, 1)
customSearchBox.ClearTextOnFocus = false
Instance.new("UICorner", customSearchBox).CornerRadius = UDim.new(0, 8)

customSearchBox.Focused:Connect(function()
    customSearchBox.Text = ""
end)

local customTweenBtn = Instance.new("TextButton", col3)
customTweenBtn.Size = UDim2.new(0, 68, 0, 48)
customTweenBtn.Position = UDim2.new(1, -135, 0, 425)
customTweenBtn.Text = "TWEEN"
customTweenBtn.TextSize = 15
customTweenBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 85)
customTweenBtn.TextColor3 = Color3.new(1, 1, 1)
Instance.new("UICorner", customTweenBtn).CornerRadius = UDim.new(0, 8)

local customStopBtn = Instance.new("TextButton", col3)
customStopBtn.Size = UDim2.new(0, 52, 0, 48)
customStopBtn.Position = UDim2.new(1, -62, 0, 425)
customStopBtn.Text = "STOP"
customStopBtn.TextSize = 14
customStopBtn.BackgroundColor3 = Color3.fromRGB(160, 35, 35)
customStopBtn.TextColor3 = Color3.new(1, 1, 1)
Instance.new("UICorner", customStopBtn).CornerRadius = UDim.new(0, 8)

customStopBtn.MouseButton1Click:Connect(function()
    _G.StopTweening = true
    if currentTween then currentTween:Cancel() end
    if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
        player.Character.HumanoidRootPart.Anchored = false
    end
    Notify("STOP", "Đã dừng toàn bộ di chuyển!")
end)

-- [[ UI CHECK BLENDER (Y = 485) ]]
local bFrame = Instance.new("Frame", col3); bFrame.Size = UDim2.new(1, -20, 0, 150); bFrame.Position = UDim2.new(0, 10, 0, 485); bFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 10); Instance.new("UICorner", bFrame)
local bStroke = Instance.new("UIStroke", bFrame); bStroke.Color = Color3.fromRGB(0, 160, 255); bStroke.Thickness = 2
local bIcon = Instance.new("ImageLabel", bFrame); bIcon.Size = UDim2.new(0, 50, 0, 50); bIcon.Position = UDim2.new(0, 10, 0, 10); bIcon.BackgroundTransparency = 1
local bName = Instance.new("TextLabel", bFrame); bName.Size = UDim2.new(1, -70, 0, 25); bName.Position = UDim2.new(0, 65, 0, 10); bName.Text = "BLENDER: IDLE"; bName.TextColor3 = Color3.new(1,1,1); bName.TextXAlignment = Enum.TextXAlignment.Left; bName.BackgroundTransparency = 1; bName.TextSize = 20
local bProgText = Instance.new("TextLabel", bFrame); bProgText.Size = UDim2.new(1, -70, 0, 20); bProgText.Position = UDim2.new(0, 65, 0, 35); bProgText.Text = "Progress: 0 / 0"; bProgText.TextColor3 = Color3.fromRGB(180, 180, 180); bProgText.TextXAlignment = Enum.TextXAlignment.Left; bProgText.BackgroundTransparency = 1; bProgText.TextSize = 16
local bBarBG = Instance.new("Frame", bFrame); bBarBG.Size = UDim2.new(1, -20, 0, 12); bBarBG.Position = UDim2.new(0, 10, 0, 85); bBarBG.BackgroundColor3 = Color3.fromRGB(40, 40, 40); Instance.new("UICorner", bBarBG)
local bBarFill = Instance.new("Frame", bBarBG); bBarFill.Size = UDim2.new(0, 0, 1, 0); bBarFill.BackgroundColor3 = Color3.fromRGB(0, 255, 120); Instance.new("UICorner", bBarFill)
local bTime = Instance.new("TextLabel", bFrame); bTime.Size = UDim2.new(1, -20, 0, 30); bTime.Position = UDim2.new(0, 10, 0, 110); bTime.Text = "Time Left: --:--"; bTime.TextColor3 = Color3.fromRGB(0, 255, 255); bTime.BackgroundTransparency = 1; bTime.TextSize = 18
local bTicketHint = Instance.new("TextLabel", bFrame); bTicketHint.Size = UDim2.new(1, -20, 0, 20); bTicketHint.Position = UDim2.new(0, 10, 0, 70); bTicketHint.Text = ""; bTicketHint.TextColor3 = Color3.fromRGB(255, 255, 100); bTicketHint.BackgroundTransparency = 1; bTicketHint.TextSize = 14; bTicketHint.TextXAlignment = Enum.TextXAlignment.Right

-- [HÀM CẬP NHẬT BLENDER CHÍNH & FIRE SERVER]
local function UpdateBlenderLogic()
    pcall(function()
        ReplicatedStorage.Events.ToyEvent:FireServer("Blender")
    end)

    local fullStats = ClientStatCache:Get()
    local state = fullStats and fullStats.BlenderState 
    
    if not state or not state.Recipe or state.Recipe == "" then
        bName.Text = "BLENDER: EMPTY"; bProgText.Text = "Ready to craft"; bTime.Text = "Status: Idle"; bTicketHint.Text = ""; bBarFill.Size = UDim2.new(0,0,1,0); bIcon.Image = ""; bStroke.Color = Color3.fromRGB(60,60,60)
        notifiedFinish = false
        return
    end

    local recipeData = BlenderRecipes.Get(state.Recipe)
    if not recipeData then return end
    
    local playTimeAtLoad = fullStats.PlaytimeAtLoad or 0
    local loadTime = fullStats.LoadTime or 0
    local offlineTime = fullStats.OfflineProgressTime or 0
    local currentTime = OsTime() - loadTime
    local timeElapsed = (playTimeAtLoad + offlineTime + currentTime) - state.StartTime
    
    local totalReqTime = state.Count * recipeData.Time
    local timeLeft = math.max(0, totalReqTime - timeElapsed)
    local rawProg = math.clamp(timeElapsed / totalReqTime, 0, 1)
    local doneCount = math.floor(rawProg * state.Count)

    local ticketPrice = math.ceil((state.Count - math.floor(math.floor(rawProg * state.Count) / recipeData.AutoCompletePerTicket) * recipeData.AutoCompletePerTicket) / recipeData.AutoCompletePerTicket)
    if ticketPrice < 0 then ticketPrice = 0 end

    bName.Text = "CRAFTING: " .. tostring(state.Recipe)
    bProgText.Text = "Progress: " .. doneCount .. " / " .. state.Count
    bIcon.Image = GetItemIcon(state.Recipe)
    bBarFill.Size = UDim2.new(rawProg, 0, 1, 0)
    bTicketHint.Text = ticketPrice > 0 and ("Speed Up: " .. ticketPrice .. " Tickets") or ""
    bStroke.Color = Color3.fromRGB(0, 160, 255)

    if timeLeft > 0 then
        bTime.Text = "Time Left: " .. TimeString(timeLeft); bTime.TextColor3 = Color3.fromRGB(0, 255, 255)
    else
        bTime.Text = "STATUS: FINISHED!"; bTime.TextColor3 = Color3.fromRGB(0, 255, 0)
        if not notifiedFinish then
            Notify("Blender Done!", "Vật phẩm " .. state.Recipe .. " đã hoàn thành!")
            notifiedFinish = true
        end
    end
end

-- [COL 4: AUTO CRAFT]
local col4 = Instance.new("Frame", mainFrame); col4.Size = UDim2.new(0, 310, 1, -40); col4.Position = UDim2.new(1, -330, 0, 20); col4.BackgroundColor3 = Color3.fromRGB(15, 15, 15); Instance.new("UICorner", col4)
local autoToggle = Instance.new("TextButton", col4); autoToggle.Size = UDim2.new(1, -20, 0, 55); autoToggle.Position = UDim2.new(0, 10, 0, 10); autoToggle.Text = "Auto Count: ON"; autoToggle.BackgroundColor3 = Color3.fromRGB(0, 160, 100); autoToggle.TextColor3 = Color3.new(1,1,1); autoToggle.TextSize = 22; Instance.new("UICorner", autoToggle)
local craftScroll = Instance.new("ScrollingFrame", col4); craftScroll.Size = UDim2.new(1, -20, 1, -90); craftScroll.Position = UDim2.new(0, 10, 0, 80); craftScroll.BackgroundTransparency = 1; craftScroll.ScrollBarThickness = 6; EnableScrollLock(craftScroll); Instance.new("UIListLayout", craftScroll).Padding = UDim.new(0, 10)

local craftBtns = {}
for _, name in ipairs(recipeOrder) do
    local b = Instance.new("TextButton", craftScroll); b.Size = UDim2.new(1, -10, 0, 50); b.BackgroundColor3 = Color3.fromRGB(50, 50, 50); b.Text = "          " .. name .. " (0)"; b.TextSize = 20; b.TextColor3 = Color3.new(1, 1, 1); b.TextXAlignment = Enum.TextXAlignment.Left; Instance.new("UICorner", b)
    local icon = Instance.new("ImageLabel", b); icon.Size = UDim2.new(0, 35, 0, 35); icon.Position = UDim2.new(0, 8, 0.5, -17.5); icon.Image = GetItemIcon(name); icon.BackgroundTransparency = 1
    b.MouseButton1Click:Connect(function()
        -- Tween tới Blender trước, tới nơi mới tính số lượng & gọi remote
        GoBlenderThen(function()
            local amt = autoCount and CalcMax(name) or tonumber(manualInput.Text) or 1
            if amt > 0 then ReplicatedStorage.Events.BlenderCommand:InvokeServer("PlaceOrder", {Recipe = name, Count = amt}) end
        end)
    end)
    craftBtns[name] = b
end

-- [VÒNG LẶP CẬP NHẬT NGẦM (BACKGROUND)]
task.spawn(function()
    while task.wait(1) do
        UpdateBlenderLogic()
        if mainFrame.Visible then
            for n, r in pairs(itemRows) do r.Label.Text = n .. ": " .. Fetch(n) end
            for n, b in pairs(craftBtns) do
                local c = CalcMax(n); b.Text = "          " .. n .. " (" .. c .. ")"; b.BackgroundColor3 = (c > 0) and Color3.fromRGB(0, 120, 75) or Color3.fromRGB(50, 50, 50)
            end
            invScroll.CanvasSize = UDim2.new(0, 0, 0, invListLayout.AbsoluteContentSize.Y + 25)
        end
    end
end)

-- [TWEEN BUTTONS]
local function BuildTweenBtn(name, color, func)
    local b = Instance.new("TextButton", tweenScroll); b.Size = UDim2.new(1, -10, 0, 42); b.Text = name; b.TextSize = 20; b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1, 1, 1); Instance.new("UICorner", b); b.MouseButton1Click:Connect(func); return b
end

BuildTweenBtn("Blender", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(-424, 69, 37)) end)
BuildTweenBtn("Diamond Mask", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(-334, 132, -392)) end)
BuildTweenBtn("Royal Jelly Shop", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(-293.1, 52.2, 68.2)) end)
BuildTweenBtn("Petal Shop", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(-500.5, 51.5, 466.1)) end)
BuildTweenBtn("Nectar Conserver", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(-415.5, 101.0, 343.2)) end)
BuildTweenBtn("Dapper Shop", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(535.4, 137.8, -319.6)) end)
BuildTweenBtn("Star Amulet", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(169.3, 72.2, 358.0)) end)
BuildTweenBtn("Sticker Printer",Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(205.6, 161.7, -194.6)) end)
BuildTweenBtn("Gifted Bucko Bee", Color3.fromRGB(35, 35, 35), function() TweenTo(CFrame.new(298.5, 61.4, 107.1)) end)
BuildTweenBtn("Diamond Egg", Color3.fromRGB(35, 35, 35), function()
    local pos = Vector3.new(41.74, 151.06, -531.89)
    Notify("Teleport", "Đang tới Diamond Egg...")
    TweenTo(CFrame.new(pos))
end)
BuildTweenBtn("Star Jelly", Color3.fromRGB(35, 35, 35), function()
    local starJellyList = {
        Vector3.new(-412.99, 19.29, 467.02),
        Vector3.new(524.51, 151.90, -411.88),
        Vector3.new(-436.27, 94.32, 49.61),
        Vector3.new(-481.07, 71.71, -0.26)
    }
    
    task.spawn(function()
        _G.StopTweening = false
        Notify("Teleport", "Bắt đầu nhặt chuỗi Star Jelly...")
        for i, pos in ipairs(starJellyList) do
            if _G.StopTweening then break end
            
            Notify("Star Jelly", "Đang tới điểm " .. i .. "/5")
            TweenTo(CFrame.new(pos))
            task.wait(1.5)
        end
        if not _G.StopTweening then
            Notify("Hoàn tất", "Đã thu thập xong Star Jelly!")
        end
    end)
end)

BuildTweenBtn("🛑 STOP TWEEN", Color3.fromRGB(150, 0, 0), function()
    _G.StopTweening = true
    if currentTween then currentTween:Cancel() end
    if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
        player.Character.HumanoidRootPart.Anchored = false
    end
    Notify("STOP", "Đã dừng toàn bộ quá trình di chuyển!")
end)

-- [[ TÌM KIẾM THEO TÊN / PATH ]]
local function ProcessUniversalTween()
    local raw = customSearchBox.Text
    if raw == "" then
        Notify("Lỗi", "Vui lòng nhập tên hoặc dán path!")
        return
    end

    local targetName = ParseTargetName(raw)
    Notify("Đang quét", 'Tìm: "' .. targetName .. '"')

    local foundObj = FindTargetObject(targetName)
    if foundObj then
        local cf = ExtractCFrameFromInstance(foundObj)
        if cf then
            Notify("Tìm thấy!", foundObj.Name)
            TweenTo(cf + Vector3.new(0, 3.5, 0))
        else
            Notify("Lỗi", "Đối tượng không có Part vật lý để tới!")
        end
    else
        Notify("Thất bại", 'Không tìm thấy: "' .. targetName .. '"')
    end
end

customTweenBtn.MouseButton1Click:Connect(ProcessUniversalTween)
customSearchBox.FocusLost:Connect(function(enter)
    if enter then ProcessUniversalTween() end
end)

-- [STATS FPS/PING]
local statsF = Instance.new("Frame", screenGui); statsF.Size = UDim2.new(0, 180, 0, 25); statsF.Position = UDim2.new(1, -200, 0, 75); statsF.BackgroundColor3 = Color3.fromRGB(20, 20, 20); Instance.new("UICorner", statsF)
local statsL = Instance.new("TextLabel", statsF); statsL.Size = UDim2.new(1, 0, 1, 0); statsL.TextSize = 16; statsL.TextColor3 = Color3.new(0, 1, 0.6); statsL.BackgroundTransparency = 1
local fC, lC = 0, os.clock()
RunService.RenderStepped:Connect(function()
    fC = fC + 1
    if os.clock() - lC >= 1 then
        statsL.Text = string.format("FPS: %d | PING: %d ms", fC, math.floor(player:GetNetworkPing() * 1000))
        fC, lC = 0, os.clock()
    end
end)

-- [SỰ KIỆN KHÁC]
mainToggle.MouseButton1Click:Connect(function() uiVisible = not uiVisible; mainFrame.Visible = uiVisible; mainToggle.Text = uiVisible and "CLOSE MENU" or "OPEN MENU" end)
autoToggle.MouseButton1Click:Connect(function() autoCount = not autoCount; autoToggle.Text = autoCount and "Auto Count: ON" or "Auto Count: OFF"; autoToggle.BackgroundColor3 = autoCount and Color3.fromRGB(0, 160, 100) or Color3.fromRGB(60, 60, 60) end)
manualInput:GetPropertyChangedSignal("Text"):Connect(function() local v = tonumber(manualInput.Text); if v then resLabel.Text = "Result: " .. (v/50) .. " or " .. (v/25) .. " Mooncharm" end end)
searchBar:GetPropertyChangedSignal("Text"):Connect(function() local f = searchBar.Text:lower(); for n, r in pairs(itemRows) do r.Frame.Visible = (f == "" or n:lower():find(f)) end end)

-- [FONT & FINAL SETTINGS]
local function applyFont(p)
    local FONT = Font.new("rbxassetid://12187365364", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
    for _, o in ipairs(p:GetDescendants()) do if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then o.FontFace = FONT end end
end
applyFont(screenGui)

getgenv().Settings = { HideGlitchFX = true, HideOtherBees = true, TRequests = true, PollenTextLarge = false, PollenPopUps = false, MusicMuted = true, EggMenuGridView = true }
for k, v in pairs(getgenv().Settings) do
    pcall(function() ReplicatedStorage.Events.PlayerSettingsEvent:FireServer(k, v) end)
end

task.spawn(function()
    setfpscap(15)
    pcall(function() loadstring(game:HttpGet("https://pastefy.app/PbCOOPMU/raw"))() end)
    pcall(function() loadstring(game:HttpGet("https://raw.githubusercontent.com/1toop/bss/refs/heads/main/pot.lua"))() end)
end)
