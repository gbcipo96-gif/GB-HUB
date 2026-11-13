--[[
    AUTO-PICKUP - MODO VÁ E FIQUE (v11)
    - Distância de 10.000 studs
    - Vai até a arma e FICA LÁ
    - Pega a arma (toque + tecla E)
    - SÓ VOLTA para o local de origem DEPOIS que pegar a arma
    - Câmera acompanha você no local da arma
--]]

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace        = game:GetService("Workspace")
local CoreGui          = game:GetService("CoreGui")
local Lighting         = game:GetService("Lighting")
local VirtualUser      = game:GetService("VirtualUser")

local MIN_DISTANCE    = 0
local MAX_DISTANCE    = 10000 -- Aumentado para 10k

local WEAPON_LIST = {
    { display = "Fuzil Ninja",     key = "fuzilninja",     matchType = "contains" },
    { display = "Fuzil Halloween", key = "fuzilhalloween", matchType = "contains" },
    { display = "Fuzil Pascoa",    key = "fuzil pascoa",   matchType = "contains" },
    { display = "Arma PD Secreta", key = "armapdsecreta",  matchType = "contains" },
    { display = "Natalina",        key = "natalina",       matchType = "contains" },
    { display = "Fuzil",           key = "fuzil",          matchType = "exact"    },
    { display = "G3",              key = "g3",             matchType = "exact"    },
}

local ENABLED = {}
for _, w in ipairs(WEAPON_LIST) do ENABLED[w.key] = true end

local function normalize(s)
    if type(s) ~= "string" then return "" end
    s = s:lower()
    s = s:gsub("á","a"):gsub("à","a"):gsub("ã","a"):gsub("â","a"):gsub("ä","a")
    s = s:gsub("é","e"):gsub("è","e"):gsub("ê","e"):gsub("ë","e")
    s = s:gsub("í","i"):gsub("ì","i"):gsub("î","i"):gsub("ï","i")
    s = s:gsub("ó","o"):gsub("ò","o"):gsub("õ","o"):gsub("ô","o"):gsub("ö","o")
    s = s:gsub("ú","u"):gsub("ù","u"):gsub("û","u"):gsub("ü","u")
    s = s:gsub("ç","c")
    return s
end

local function matchWeapon(objName)
    local n = normalize(objName)
    for _, w in ipairs(WEAPON_LIST) do
        if w.matchType == "exact" then
            if n == w.key then return w end
        else
            if n:find(w.key, 1, true) then return w end
        end
    end
    return nil
end

local function isDroppedWeapon(obj)
    if not obj or not obj.Parent then return false end
    local isTool = obj:IsA("Tool")
    local isModel = obj:IsA("Model") or obj:IsA("MeshPart") or obj:IsA("Part")
    if not (isTool or isModel) then return false end
    if isTool and obj.Parent:IsA("Backpack") then return false end
    local node = obj.Parent
    while node and node ~= Workspace do
        if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return false end
        node = node.Parent
    end
    return true
end

if _G.AutoPickupWeapons then pcall(function() _G.AutoPickupWeapons:Destroy() end) end

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return warn("[AutoPickup] LocalPlayer nao encontrado.") end

local Root = Instance.new("ScreenGui")
Root.Name = "AutoPickupWeapons"
Root.ResetOnSpawn = false
Root.IgnoreGuiInset = true
Root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local okParent = pcall(function() Root.Parent = CoreGui end)
if not okParent or not Root.Parent then Root.Parent = LocalPlayer:WaitForChild("PlayerGui") end
_G.AutoPickupWeapons = Root

local function getHRP()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function distanceTo(pos)
    local hrp = getHRP()
    if not hrp or not pos then return math.huge end
    return (hrp.Position - pos).Magnitude
end

-- =========================================================
-- FUNÇÃO DE CHECAR SE PEGOU A ARMA
-- =========================================================
local function checkIfOwned(weaponName)
    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    
    local function scan(container)
        if not container then return false end
        for _, v in ipairs(container:GetChildren()) do
            if v:IsA("Tool") and normalize(v.Name):find(normalize(weaponName), 1, true) then
                return true
            end
        end
        return false
    end
    
    return scan(char) or scan(backpack)
end

-- =========================================================
-- SISTEMA VÁ E FIQUE (SÓ VOLTA QUANDO PEGAR)
-- =========================================================
local isStealing = false
local hasArrived = false
local originalCFrame = nil

local function goToAndSteal(targetObj)
    if isStealing then return false end
    
    local char = LocalPlayer.Character
    local hrp = getHRP()
    if not char or not hrp then return false end

    local ok, targetPos = pcall(function() return targetObj:GetPivot().Position end)
    if not ok or not targetPos then
        ok, targetPos = pcall(function() return targetObj.Position end)
    end
    if not targetPos then return false end

    isStealing = true
    hasArrived = false
    originalCFrame = hrp.CFrame -- Salva a posição original

    -- 1. Criar o Clone para os outros players verem você parado
    local clone = char:Clone()
    if clone then
        clone.Name = LocalPlayer.Name .. "_Clone"
        for _, d in ipairs(clone:GetDescendants()) do
            if d:IsA("Script") or d:IsA("LocalScript") then pcall(function() d:Destroy() end) end
        end
        clone.Parent = Workspace
        clone:PivotTo(originalCFrame)
        local cloneHRP = clone:FindFirstChild("HumanoidRootPart")
        if cloneHRP then cloneHRP.Anchored = true end
    end

    -- 2. Teleporta você para a arma (Câmera vai junto)
    char:PivotTo(CFrame.new(targetPos + Vector3.new(0, 3, 0)))
    hasArrived = true
    
    -- 3. Força o jogador a andar um pouquinho para "engatilhar" a interação do jogo
    task.wait(0.2)
    pcall(function()
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:MoveTo(targetPos)
        end
    end)
    
    -- 4. Tenta apertar E / Interagir
    task.spawn(function()
        for i = 1, 3 do
            if not hasArrived then break end
            pcall(function()
                if targetObj:IsA("Tool") and targetObj.Parent and hrp then
                    firetouchinterest(hrp, targetObj, 0)
                    task.wait(0.1)
                    firetouchinterest(hrp, targetObj, 1)
                end
                -- Simula a tecla E para jogos que pedem interação
                VirtualUser:CaptureController()
                VirtualUser:ButtonDown(Enum.KeyCode.E)
                task.wait(0.05)
                VirtualUser:ButtonUp(Enum.KeyCode.E)
            end)
            task.wait(0.5)
        end
    end)

    -- 5. Loop para verificar se pegou a arma (espera até 5 segundos)
    local startTime = os.clock()
    local ownsIt = false
    
    while os.clock() - startTime < 5 do
        task.wait(0.2)
        if checkIfOwned(targetObj.Name) or not targetObj.Parent then
            ownsIt = true
            break
        end
    end

    -- 6. Voltar para o local de origem
    hasArrived = false
    
    if originalCFrame then
        pcall(function() char:PivotTo(originalCFrame) end)
    end
    
    if clone then pcall(function() clone:Destroy() end) end
    
    task.wait(0.5)
    isStealing = false
    return ownsIt
end

-- =========================================================
-- GUI (Painel)
-- =========================================================
local DIM = {
    PC = { panel = UDim2.fromOffset(280, 400), titleH = 28, closeSize = UDim2.fromOffset(22, 22), closeOffset = UDim2.new(1, -26, 0, 3), closeText = 12, fontSize = 10, titleFont = 12, rowH = 22, checkSize = 16, btnH = 22, floatSize = UDim2.fromOffset(46, 46), floatText = 22 },
    Mobile = { panel = UDim2.fromOffset(240, 330), titleH = 30, closeSize = UDim2.fromOffset(32, 32), closeOffset = UDim2.new(1, -36, 0, -1), closeText = 16, fontSize = 9, titleFont = 11, rowH = 20, checkSize = 16, btnH = 20, floatSize = UDim2.fromOffset(50, 50), floatText = 24 }
}

local function askPlatform()
    if _G.AutoPickupPlatform then return _G.AutoPickupPlatform end
    local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    local suggested = isTouch and "mobile" or "pc"

    local chooserGui = Instance.new("ScreenGui")
    chooserGui.Name = "AutoPickupChooser"
    chooserGui.ResetOnSpawn = false
    chooserGui.IgnoreGuiInset = true
    local okC = pcall(function() chooserGui.Parent = CoreGui end)
    if not okC or not chooserGui.Parent then chooserGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    local chooserFrame = Instance.new("Frame")
    chooserFrame.Size = UDim2.fromOffset(260, 180)
    chooserFrame.Position = UDim2.new(0.5, -130, 0.5, -90)
    chooserFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    chooserFrame.BorderSizePixel = 0
    chooserFrame.Parent = chooserGui
    local cfCorner = Instance.new("UICorner"); cfCorner.CornerRadius = UDim.new(0, 12); cfCorner.Parent = chooserFrame
    local cfStroke = Instance.new("UIStroke"); cfStroke.Color = Color3.fromRGB(60, 144, 255); cfStroke.Thickness = 2; cfStroke.Parent = chooserFrame

    local cfTitle = Instance.new("TextLabel")
    cfTitle.Size = UDim2.new(1, -20, 0, 30); cfTitle.Position = UDim2.new(0, 10, 0, 10)
    cfTitle.BackgroundTransparency = 1; cfTitle.Text = "Escolha a Plataforma"
    cfTitle.TextColor3 = Color3.fromRGB(240, 240, 240); cfTitle.TextSize = 14; cfTitle.Font = Enum.Font.GothamBold
    cfTitle.Parent = chooserFrame

    local function makeBtn(txt, color, pos, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -40, 0, 40); b.Position = pos
        b.BackgroundColor3 = color; b.Text = txt
        b.TextColor3 = Color3.new(1, 1, 1); b.TextSize = 13; b.Font = Enum.Font.GothamBold; b.BorderSizePixel = 0
        b.Parent = chooserFrame
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 8); bc.Parent = b
        b.MouseButton1Click:Connect(callback)
        return b
    end

    local pcBtn = makeBtn("🖥️ PC", Color3.fromRGB(50, 130, 220), UDim2.new(0, 20, 0, 55), function()
        _G.AutoPickupPlatform = "pc"; chooserGui:Destroy(); _G.AutoPickupBuild("pc")
    end)
    local mobileBtn = makeBtn("📱 Mobile", Color3.fromRGB(70, 180, 110), UDim2.new(0, 20, 0, 105), function()
        _G.AutoPickupPlatform = "mobile"; chooserGui:Destroy(); _G.AutoPickupBuild("mobile")
    end)

    local suggBtn = (suggested == "pc") and pcBtn or mobileBtn
    local hint = Instance.new("UIStroke"); hint.Color = Color3.fromRGB(255, 220, 60); hint.Thickness = 3; hint.Parent = suggBtn
end

function _G.AutoPickupBuild(mode)
    if _G.AutoPickupRoot then pcall(function() _G.AutoPickupRoot:Destroy() end) end
    _G.AutoPickupRoot = Root
    for _, c in ipairs(Root:GetChildren()) do pcall(function() c:Destroy() end) end

    local S = (mode == "mobile") and DIM.Mobile or DIM.PC

    local FloatingBtn = Instance.new("TextButton")
    FloatingBtn.Size = S.floatSize; FloatingBtn.Position = UDim2.new(0, 20, 0, 20)
    FloatingBtn.BackgroundColor3 = Color3.fromRGB(30, 144, 255); FloatingBtn.Text = "🔫"; FloatingBtn.TextSize = S.floatText
    FloatingBtn.TextColor3 = Color3.new(1, 1, 1); FloatingBtn.Font = Enum.Font.GothamBold; FloatingBtn.BorderSizePixel = 0; FloatingBtn.ZIndex = 10; FloatingBtn.Parent = Root
    local btnCorner = Instance.new("UICorner"); btnCorner.CornerRadius = UDim.new(1, 0); btnCorner.Parent = FloatingBtn
    local btnStroke = Instance.new("UIStroke"); btnStroke.Color = Color3.new(1,1,1); btnStroke.Thickness = 2; btnStroke.Transparency = 0.4; btnStroke.Parent = FloatingBtn

    local Main = Instance.new("Frame")
    Main.Size = S.panel; Main.Position = UDim2.new(0.5, -S.panel.X.Offset/2, 0.5, -S.panel.Y.Offset/2)
    Main.BackgroundColor3 = Color3.fromRGB(25, 25, 30); Main.BorderSizePixel = 0; Main.Visible = false; Main.Active = true; Main.ZIndex = 5; Main.Parent = Root
    local mainCorner = Instance.new("UICorner"); mainCorner.CornerRadius = UDim.new(0, 10); mainCorner.Parent = Main
    local mainStroke = Instance.new("UIStroke"); mainStroke.Color = Color3.fromRGB(60, 60, 70); mainStroke.Thickness = 1; mainStroke.Parent = Main

    local TitleBar = Instance.new("Frame")
    TitleBar.Size = UDim2.new(1, 0, 0, S.titleH); TitleBar.BackgroundColor3 = Color3.fromRGB(35, 35, 45); TitleBar.BorderSizePixel = 0; TitleBar.ZIndex = 6; TitleBar.Parent = Main
    local titleCorner = Instance.new("UICorner"); titleCorner.CornerRadius = UDim.new(0, 10); titleCorner.Parent = TitleBar
    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, -50, 1, 0); Title.Position = UDim2.new(0, 10, 0, 0); Title.BackgroundTransparency = 1
    Title.Text = "Puxar Armas (10k)"; Title.TextColor3 = Color3.fromRGB(240, 240, 240); Title.TextSize = S.titleFont; Title.Font = Enum.Font.GothamBold
    Title.TextXAlignment = Enum.TextXAlignment.Left; Title.ZIndex = 7; Title.Parent = TitleBar

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Size = S.closeSize; CloseBtn.Position = S.closeOffset; CloseBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
    CloseBtn.Text = "X"; CloseBtn.TextColor3 = Color3.new(1, 1, 1); CloseBtn.TextSize = S.closeText; CloseBtn.Font = Enum.Font.GothamBold
    CloseBtn.BorderSizePixel = 0; CloseBtn.ZIndex = 9; CloseBtn.Parent = TitleBar
    local closeCorner = Instance.new("UICorner"); closeCorner.CornerRadius = UDim.new(0, 6); closeCorner.Parent = CloseBtn

    local topY = S.titleH + 4
    
    local SectionLabel = Instance.new("TextLabel")
    SectionLabel.Size = UDim2.new(1, -16, 0, 16); SectionLabel.Position = UDim2.new(0, 8, 0, topY); SectionLabel.BackgroundTransparency = 1
    SectionLabel.Text = "⚠️ CLIQUE NA ARMA PARA IR"; SectionLabel.TextColor3 = Color3.fromRGB(255, 200, 80); SectionLabel.TextSize = S.fontSize; SectionLabel.Font = Enum.Font.GothamBold
    SectionLabel.TextXAlignment = Enum.TextXAlignment.Left; SectionLabel.ZIndex = 6; SectionLabel.Parent = Main

    local cbScrollH = (mode == "mobile") and 80 or 100
    local WeaponScroll = Instance.new("ScrollingFrame")
    WeaponScroll.Size = UDim2.new(1, -16, 0, cbScrollH); WeaponScroll.Position = UDim2.new(0, 8, 0, topY + 18)
    WeaponScroll.BackgroundColor3 = Color3.fromRGB(18, 18, 22); WeaponScroll.BorderSizePixel = 0
    WeaponScroll.ScrollBarThickness = 5; WeaponScroll.ScrollBarImageColor3 = Color3.fromRGB(60, 144, 255)
    WeaponScroll.CanvasSize = UDim2.new(0, 0, 0, 0); WeaponScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y; WeaponScroll.ZIndex = 6; WeaponScroll.Parent = Main
    local wcC = Instance.new("UICorner"); wcC.CornerRadius = UDim.new(0,6); wcC.Parent = WeaponScroll
    local wcL = Instance.new("UIListLayout"); wcL.Padding = UDim.new(0,2); wcL.SortOrder = Enum.SortOrder.LayoutOrder; wcL.Parent = WeaponScroll
    local wcP = Instance.new("UIPadding"); wcP.PaddingTop = UDim.new(0,4); wcP.PaddingLeft = UDim.new(0,4); wcP.PaddingRight = UDim.new(0,4); wcP.Parent = WeaponScroll

    local btnY = topY + 18 + cbScrollH + 4
    local SelectAllBtn = Instance.new("TextButton")
    SelectAllBtn.Size = UDim2.new(0.5, -10, 0, S.btnH); SelectAllBtn.Position = UDim2.new(0, 8, 0, btnY)
    SelectAllBtn.BackgroundColor3 = Color3.fromRGB(50, 120, 200); SelectAllBtn.Text = "Marcar"
    SelectAllBtn.TextColor3 = Color3.new(1, 1, 1); SelectAllBtn.TextSize = S.fontSize; SelectAllBtn.Font = Enum.Font.GothamBold; SelectAllBtn.BorderSizePixel = 0; SelectAllBtn.ZIndex = 6; SelectAllBtn.Parent = Main
    local saC = Instance.new("UICorner"); saC.CornerRadius = UDim.new(0,5); saC.Parent = SelectAllBtn

    local DeselectAllBtn = Instance.new("TextButton")
    DeselectAllBtn.Size = UDim2.new(0.5, -10, 0, S.btnH); DeselectAllBtn.Position = UDim2.new(0.5, 2, 0, btnY)
    DeselectAllBtn.BackgroundColor3 = Color3.fromRGB(120, 60, 60); DeselectAllBtn.Text = "Limpar"
    DeselectAllBtn.TextColor3 = Color3.new(1, 1, 1); DeselectAllBtn.TextSize = S.fontSize; DeselectAllBtn.Font = Enum.Font.GothamBold; DeselectAllBtn.BorderSizePixel = 0; DeselectAllBtn.ZIndex = 6; DeselectAllBtn.Parent = Main
    local daC = Instance.new("UICorner"); daC.CornerRadius = UDim.new(0,5); daC.Parent = DeselectAllBtn

    local refreshY = btnY + S.btnH + 4
    local refreshH = (mode == "mobile") and 28 or 24
    local RefreshBtn = Instance.new("TextButton")
    RefreshBtn.Size = UDim2.new(1, -16, 0, refreshH); RefreshBtn.Position = UDim2.new(0, 8, 0, refreshY)
    RefreshBtn.BackgroundColor3 = Color3.fromRGB(60, 130, 255); RefreshBtn.Text = "🔄 Atualizar Lista"
    RefreshBtn.TextColor3 = Color3.new(1, 1, 1); RefreshBtn.TextSize = S.fontSize + 1; RefreshBtn.Font = Enum.Font.GothamBold; RefreshBtn.BorderSizePixel = 0; RefreshBtn.ZIndex = 6; RefreshBtn.Parent = Main
    local rC = Instance.new("UICorner"); rC.CornerRadius = UDim.new(0,6); rC.Parent = RefreshBtn

    local statusY = refreshY + refreshH + 2
    local Status = Instance.new("TextLabel")
    Status.Size = UDim2.new(1, -16, 0, 14); Status.Position = UDim2.new(0, 8, 0, statusY); Status.BackgroundTransparency = 1
    Status.Text = "Procurando..."; Status.TextColor3 = Color3.fromRGB(180, 180, 190); Status.TextSize = S.fontSize - 1; Status.Font = Enum.Font.Gotham
    Status.TextXAlignment = Enum.TextXAlignment.Left; Status.ZIndex = 6; Status.Parent = Main

    local listY = statusY + 16
    local ListScroll = Instance.new("ScrollingFrame")
    ListScroll.Size = UDim2.new(1, -16, 1, -(listY + 12)); ListScroll.Position = UDim2.new(0, 8, 0, listY)
    ListScroll.BackgroundColor3 = Color3.fromRGB(18, 18, 22); ListScroll.BorderSizePixel = 0
    ListScroll.ScrollBarThickness = 5; ListScroll.ScrollBarImageColor3 = Color3.fromRGB(60, 144, 255)
    ListScroll.CanvasSize = UDim2.new(0, 0, 0, 0); ListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y; ListScroll.ZIndex = 6; ListScroll.Parent = Main
    local lcC = Instance.new("UICorner"); lcC.CornerRadius = UDim.new(0,6); lcC.Parent = ListScroll
    local lcL = Instance.new("UIListLayout"); lcL.Padding = UDim.new(0,2); lcL.SortOrder = Enum.SortOrder.LayoutOrder; lcL.Parent = ListScroll
    local lcP = Instance.new("UIPadding"); lcP.PaddingTop = UDim.new(0,4); lcP.PaddingLeft = UDim.new(0,4); lcP.PaddingRight = UDim.new(0,4); lcP.Parent = ListScroll

    local checkboxRefs = {}
    local function refreshCheckboxVisual(key)
        local ref = checkboxRefs[key]
        if not ref then return end
        if ENABLED[key] then
            ref.check.BackgroundColor3 = Color3.fromRGB(60, 200, 110); ref.check.Text = "✓"; ref.row.BackgroundColor3 = Color3.fromRGB(35, 45, 40)
        else
            ref.check.BackgroundColor3 = Color3.fromRGB(50, 50, 60); ref.check.Text = ""; ref.row.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
        end
    end

    for i, w in ipairs(WEAPON_LIST) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, S.rowH); row.BackgroundColor3 = Color3.fromRGB(30, 30, 38); row.BorderSizePixel = 0; row.LayoutOrder = i; row.Parent = WeaponScroll
        local rCorner = Instance.new("UICorner"); rCorner.CornerRadius = UDim.new(0,5); rCorner.Parent = row
        local check = Instance.new("TextButton")
        check.Size = UDim2.fromOffset(S.checkSize, S.checkSize); check.Position = UDim2.new(0, 5, 0.5, -S.checkSize/2)
        check.BackgroundColor3 = Color3.fromRGB(50, 50, 60); check.Text = ""; check.TextColor3 = Color3.new(1, 1, 1); check.TextSize = S.fontSize + 1
        check.Font = Enum.Font.GothamBold; check.BorderSizePixel = 0; check.AutoButtonColor = false; check.Parent = row
        local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0,4); cc.Parent = check
        local lbl = Instance.new("TextButton")
        lbl.Size = UDim2.new(1, -(S.checkSize + 14), 1, 0); lbl.Position = UDim2.new(0, S.checkSize + 10, 0, 0); lbl.BackgroundTransparency = 1
        lbl.Text = w.display; lbl.TextColor3 = Color3.fromRGB(235, 235, 240); lbl.TextSize = S.fontSize; lbl.Font = Enum.Font.GothamMedium
        lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
        checkboxRefs[w.key] = { row = row, check = check, label = lbl }
        refreshCheckboxVisual(w.key)
        local function toggle() ENABLED[w.key] = not ENABLED[w.key]; refreshCheckboxVisual(w.key) end
        check.MouseButton1Click:Connect(toggle); lbl.MouseButton1Click:Connect(toggle)
    end

    SelectAllBtn.MouseButton1Click:Connect(function() for _, w in ipairs(WEAPON_LIST) do ENABLED[w.key] = true; refreshCheckboxVisual(w.key) end end)
    DeselectAllBtn.MouseButton1Click:Connect(function() for _, w in ipairs(WEAPON_LIST) do ENABLED[w.key] = false; refreshCheckboxVisual(w.key) end end)

    local function openPanel() Main.Visible = true; FloatingBtn.Visible = false end
    local function closePanel() Main.Visible = false; FloatingBtn.Visible = true end
    CloseBtn.MouseButton1Click:Connect(function() pcall(closePanel) end)

    do
        local dragging, dragInput, dragStart, startPos
        TitleBar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true; dragStart = input.Position; startPos = Main.Position
                input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then dragging = false end end)
            end
        end)
        TitleBar.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if dragging and input == dragInput then
                local delta = input.Position - dragStart
                Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
    end
    do
        local dragging, dragInput, dragStart, startPos, moved
        FloatingBtn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true; moved = false; dragStart = input.Position; startPos = FloatingBtn.Position
                input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then dragging = false end end)
            end
        end)
        FloatingBtn.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if dragging and input == dragInput then
                local delta = input.Position - dragStart
                if math.abs(delta.X) > 4 or math.abs(delta.Y) > 4 then moved = true end
                FloatingBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
        FloatingBtn.MouseButton1Click:Connect(function() if not moved then pcall(openPanel) end end)
    end

    local trackedItems = {}

    local function createRow(obj, dist)
        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, 0, 0, S.rowH); row.BackgroundColor3 = Color3.fromRGB(30, 30, 38); row.BorderSizePixel = 0
        row.Text = ""; row.AutoButtonColor = false; row.ZIndex = 6
        local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0,5); rc.Parent = row

        local dot = Instance.new("Frame")
        dot.Size = UDim2.fromOffset(6, 6); dot.Position = UDim2.new(0, 8, 0.5, -3)
        dot.BackgroundColor3 = Color3.fromRGB(80, 200, 120); dot.BorderSizePixel = 0; dot.Parent = row
        local dC = Instance.new("UICorner"); dC.CornerRadius = UDim.new(1,0); dC.Parent = dot

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -110, 1, 0); nameLbl.Position = UDim2.new(0, 22, 0, 0); nameLbl.BackgroundTransparency = 1
        nameLbl.Text = obj.Name; nameLbl.TextColor3 = Color3.fromRGB(235, 235, 240); nameLbl.TextSize = S.fontSize; nameLbl.Font = Enum.Font.GothamMedium
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left; nameLbl.TextTruncate = Enum.TextTruncate.AtEnd; nameLbl.Parent = row

        local distLbl = Instance.new("TextLabel")
        distLbl.Size = UDim2.new(0, 80, 1, 0); distLbl.Position = UDim2.new(1, -85, 0, 0); distLbl.BackgroundTransparency = 1
        distLbl.Text = string.format("%d st", math.floor(dist)); distLbl.TextColor3 = Color3.fromRGB(150, 200, 255); distLbl.TextSize = S.fontSize; distLbl.Font = Enum.Font.Gotham
        distLbl.TextXAlignment = Enum.TextXAlignment.Right; distLbl.Parent = row

        row.MouseButton1Click:Connect(function()
            local ok = goToAndSteal(obj)
            row.BackgroundColor3 = ok and Color3.fromRGB(40, 140, 60) or Color3.fromRGB(160, 60, 60)
            task.delay(0.7, function() if row and row.Parent then row.BackgroundColor3 = Color3.fromRGB(30, 30, 38) end end)
        end)

        row.Parent = ListScroll
        return row
    end

    local function scanWeapons()
        local hrp = getHRP()
        if not hrp then return 0 end
        local found = {}
        local count = 0
        
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if isDroppedWeapon(obj) then
                local w = matchWeapon(obj.Name)
                if w and ENABLED[w.key] then
                    local okPos, pivot = pcall(function() return obj:GetPivot().Position end)
                    if not okPos or not pivot then
                        local okPos2, pos2 = pcall(function() return obj.Position end)
                        if okPos2 then pivot = pos2 end
                    end

                    if pivot then
                        local dist = distanceTo(pivot)
                        if dist >= MIN_DISTANCE and dist <= MAX_DISTANCE then
                            local isChild = false
                            for parentObj in pairs(found) do
                                if obj:IsDescendantOf(parentObj) then isChild = true break end
                            end
                            if not isChild then
                                found[obj] = dist
                                count += 1
                            end
                        end
                    end
                end
            end
        end

        for tool, row in pairs(trackedItems) do
            if not found[tool] then
                pcall(function() row:Destroy() end)
                trackedItems[tool] = nil
            end
        end
        for tool, dist in pairs(found) do
            if not trackedItems[tool] then
                trackedItems[tool] = createRow(tool, dist)
            end
        end
        Status.Text = string.format("Dropadas (0-10000): %d", count)
        return count
    end

    RefreshBtn.MouseButton1Click:Connect(function()
        RefreshBtn.Text = "🔄 Buscando..."
        task.wait(0.05)
        local ok, err = pcall(scanWeapons)
        if not ok then warn("[AutoPickup] scan erro: " .. tostring(err)) end
        RefreshBtn.Text = "🔄 Atualizar Lista"
    end)

    local accum = 0
    RunService.Heartbeat:Connect(function(dt)
        accum += dt
        if accum < 0.5 then return end
        accum = 0
        pcall(function()
            if not getHRP() then Status.Text = "Aguardando personagem..."; return end
            scanWeapons()
        end)
    end)

    closePanel()
end

if _G.AutoPickupPlatform then _G.AutoPickupBuild(_G.AutoPickupPlatform) else askPlatform() end
LocalPlayer.OnTeleport:Connect(function() pcall(function() Root:Destroy() end) end)
print("[AutoPickup] Pronto! Vá e Fique ativado (10k).")
