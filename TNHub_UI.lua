-- ============================================
-- TN Hub - WindUI 骨架 v2.6
-- 作者: Tianyilian
-- 更新: 飛行控制面板改為 Kiyo 風格緊湊布局；移除船隻開關；
--       加入加速/減速/+5/-5/速度框/開始停止/隱藏顯示/關閉與可拖動 TN fly 標題列
-- ============================================

-- ===== 0. 容器与旧残留清理 =====
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local containers = {}
local function addContainer(c)
    if not c then return end
    for _, existing in ipairs(containers) do
        if existing == c then return end
    end
    table.insert(containers, c)
end

addContainer(PlayerGui)
pcall(function() addContainer(game:GetService("CoreGui")) end)
if gethui then
    pcall(function() addContainer(gethui()) end)
end

for _, container in ipairs(containers) do
    pcall(function()
        local oldFloat = container:FindFirstChild("TN_Hub_FloatButton")
        if oldFloat then oldFloat:Destroy() end
        local oldFly = container:FindFirstChild("TN_Hub_FlightPanel")
        if oldFly then oldFly:Destroy() end
    end)
end

local SESSION_ID = tostring(os.clock()) .. "_" .. tostring(math.random(100000, 999999))
_G.TNHub_Session = SESSION_ID

-- ===== 1. 加载 WindUI =====
local WINDUI_URL = "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"

local ok, WindUI = pcall(function()
    local src
    if type(request) == "function" then
        local resp = request({ Url = WINDUI_URL, Method = "GET" })
        src = type(resp) == "table" and resp.Body or resp
    else
        src = game:HttpGet(WINDUI_URL)
    end
    return loadstring(src)()
end)

if not ok or not WindUI then
    warn("[TN Hub] WindUI 加载失败: " .. tostring(WindUI))
    return
end

-- ===== 2. 自定义主题：黑底白字 + 绿色开启 =====
WindUI:AddTheme({
    Name = "TN_Black",
    Accent = Color3.fromHex("#22C55E"),
    Dialog = Color3.fromHex("#18181b"),
    Outline = Color3.fromHex("#FFFFFF"),
    Text = Color3.fromHex("#FFFFFF"),
    Placeholder = Color3.fromHex("#999999"),
    Background = Color3.fromHex("#0e0e10"),
    Button = Color3.fromHex("#3f3f46"),
    Icon = Color3.fromHex("#a1a1aa"),
    Toggle = Color3.fromHex("#22C55E"),
    ToggleBar = Color3.fromHex("#D4D4D8"),
})
WindUI:SetTheme("TN_Black")

-- ===== 3. 创建窗口（保持注入后自动打开） =====
local Window = WindUI:CreateWindow({
    Title = "TN Hub",
    Icon = "",
    Author = "by Tianyilian",
    Folder = "TNHub",
    Size = UDim2.fromOffset(560, 600),
    Transparent = false,
    Theme = "TN_Black",
    Resizable = true,
    SideBarWidth = 180,
    ToggleKey = Enum.KeyCode.G,
    OpenButton = {
        Enabled = false,
    },
})

-- ===== 4. 创建 Tab =====
local TabMain     = Window:Tab({ Title = "主要功能", Icon = "home" })
local TabVisual   = Window:Tab({ Title = "视觉",     Icon = "eye" })
local TabMisc     = Window:Tab({ Title = "杂项",     Icon = "list" })
local TabSettings = Window:Tab({ Title = "设置",     Icon = "settings" })

-- ===== 5. 快速攻击核心逻辑 =====
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")
local RegisterAttack = Net:WaitForChild("RE/RegisterAttack")
local RegisterHit = Net:WaitForChild("RE/RegisterHit")

local fastAttackEnabled = false
local FAST_ATTACK_DELAY = 0.08
local ATTACK_RANGE = 100

local function getNearbyEnemies()
    local enemies = {}
    local char = LocalPlayer.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    if not myRoot then return enemies, nil end

    local function scan(folder)
        if not folder then return end
        for _, obj in ipairs(folder:GetChildren()) do
            if obj ~= char then
                local hum = obj:FindFirstChildOfClass("Humanoid")
                local root = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("Head")
                if hum and hum.Health > 0 and root then
                    local dist = (myRoot.Position - root.Position).Magnitude
                    if dist <= ATTACK_RANGE then
                        table.insert(enemies, { Model = obj, Root = root })
                    end
                end
            end
        end
    end

    scan(workspace:FindFirstChild("Enemies"))
    scan(workspace:FindFirstChild("Characters"))

    local nearestRoot = nil
    local nearestDist = math.huge
    for _, e in ipairs(enemies) do
        local dist = (myRoot.Position - e.Root.Position).Magnitude
        if dist < nearestDist then
            nearestDist = dist
            nearestRoot = e.Root
        end
    end

    return enemies, nearestRoot
end

local function executeFastAttack()
    local char = LocalPlayer.Character
    if not char then return end

    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return end

    local enemies, nearestRoot = getNearbyEnemies()

    pcall(function()
        RegisterAttack:FireServer(FAST_ATTACK_DELAY)
    end)

    if nearestRoot and #enemies > 0 then
        local bladeHits = {}
        for _, e in ipairs(enemies) do
            table.insert(bladeHits, e.Root)
        end

        pcall(function()
            RegisterHit:FireServer(nearestRoot, bladeHits)
        end)
    end

    local leftClickRemote = tool:FindFirstChild("LeftClickRemote")
    if leftClickRemote then
        local direction
        if nearestRoot then
            direction = (nearestRoot.Position - char:GetPivot().Position).Unit
        else
            local hrp = char:FindFirstChild("HumanoidRootPart")
            direction = hrp and hrp.CFrame.LookVector or Vector3.new(0, 0, -1)
        end
        pcall(function()
            leftClickRemote:FireServer(direction, 1)
        end)
    end
end

task.spawn(function()
    while true do
        if fastAttackEnabled then
            pcall(executeFastAttack)
        end
        task.wait(FAST_ATTACK_DELAY)
    end
end)

-- ===== 6. 主要功能 Tab 里的控件 =====
TabMain:Divider()

TabMain:Toggle({
    Title = "快速攻击开关",
    Desc = "拳法、刀快速攻击开关",
    Value = false,
    Callback = function(state)
        fastAttackEnabled = state
        print("[TN Hub] 快速攻击开关 ->", state)
    end,
})

-- ===== 6.5 飞行功能与 Kiyo 风格飞行控制面板 =====

local FLY_MIN_SPEED = 1
local FLY_MAX_SPEED = 10000
local flySpeed = 50
local flyActive = false
local flyCharacter = nil
local flyHumanoid = nil
local flyRoot = nil
local flyAttachment = nil
local flyLV = nil
local flyAO = nil
local flyConn = nil
local flyControls = nil
local flyLockedTracks = {}
local flyAnimate = nil

local flyPanelGui = nil
local flyPanelFrame = nil
local flySpeedBox = nil
local flyStartBtn = nil
local flyHideBtn = nil
local flyCloseBtn = nil
local flyBodyFrame = nil
local flyToggleBtn = nil
local flyPanelHidden = false

local function clampFlySpeed(v)
    v = math.floor(tonumber(v) or 50)
    if v < FLY_MIN_SPEED then v = FLY_MIN_SPEED end
    if v > FLY_MAX_SPEED then v = FLY_MAX_SPEED end
    return v
end

flySpeed = clampFlySpeed(flySpeed)

local function getFlyControls()
    if flyControls then return flyControls end
    pcall(function()
        local PlayerModule = require(LocalPlayer.PlayerScripts:WaitForChild("PlayerModule", 5))
        flyControls = PlayerModule:GetControls()
    end)
    return flyControls
end

local function clearFlyPhysics()
    if flyAttachment and flyAttachment.Parent then
        flyAttachment:Destroy()
    end
    flyAttachment = nil
    flyLV = nil
    flyAO = nil
end

local function lockFlyPose()
    if not flyHumanoid or not flyCharacter then return end
    flyAnimate = flyCharacter:FindFirstChild("Animate")
    if flyAnimate then
        flyAnimate.Disabled = true
    end
    flyLockedTracks = {}
    for _, track in ipairs(flyHumanoid:GetPlayingAnimationTracks()) do
        pcall(function() track:AdjustSpeed(0) end)
        table.insert(flyLockedTracks, track)
    end
end

local function unlockFlyPose()
    for _, track in ipairs(flyLockedTracks) do
        if track then
            pcall(function() track:AdjustSpeed(1) end)
        end
    end
    flyLockedTracks = {}
    if flyAnimate then
        pcall(function() flyAnimate.Disabled = false end)
        flyAnimate = nil
    elseif flyCharacter then
        local a = flyCharacter:FindFirstChild("Animate")
        if a then a.Disabled = false end
    end
end

local function keepFlyPoseLocked()
    if not flyActive or not flyHumanoid then return end
    for _, track in ipairs(flyHumanoid:GetPlayingAnimationTracks()) do
        if track.Speed ~= 0 then
            pcall(function() track:AdjustSpeed(0) end)
        end
    end
end

local function setupFlyPhysics()
    flyCharacter = LocalPlayer.Character
    if not flyCharacter then return false end
    flyHumanoid = flyCharacter:FindFirstChildOfClass("Humanoid")
    flyRoot = flyCharacter:FindFirstChild("HumanoidRootPart")
    if not flyHumanoid or not flyRoot then return false end

    clearFlyPhysics()
    lockFlyPose()
    flyHumanoid.PlatformStand = true

    flyAttachment = Instance.new("Attachment")
    flyAttachment.Parent = flyRoot

    flyLV = Instance.new("LinearVelocity")
    flyLV.MaxForce = 9e9
    flyLV.VectorVelocity = Vector3.zero
    flyLV.Attachment0 = flyAttachment
    flyLV.RelativeTo = Enum.ActuatorRelativeTo.World
    flyLV.Parent = flyAttachment

    flyAO = Instance.new("AlignOrientation")
    flyAO.MaxTorque = 9e9
    flyAO.Responsiveness = 200
    flyAO.Mode = Enum.OrientationAlignmentMode.OneAttachment
    flyAO.Attachment0 = flyAttachment
    flyAO.Parent = flyAttachment

    return true
end

local function bindFlyLoop()
    if flyConn then return end
    local controls = getFlyControls()
    flyConn = RunService.RenderStepped:Connect(function()
        if not flyActive or not flyRoot or not flyLV or not flyAO or not workspace.CurrentCamera then
            return
        end
        keepFlyPoseLocked()

        local cam = workspace.CurrentCamera
        local moveVector = controls and controls:GetMoveVector() or Vector3.zero
        local direction = Vector3.zero

        if moveVector.Magnitude > 0 then
            local raw = (cam.CFrame.LookVector * -moveVector.Z) + (cam.CFrame.RightVector * moveVector.X)
            if raw.Magnitude > 0.001 then
                direction = raw.Unit
            end
        end

        if direction.Magnitude > 0 then
            local exactSpeed = math.floor(flySpeed * 1000) / 1000
            local target = direction * exactSpeed
            flyLV.VectorVelocity = target
            flyRoot.AssemblyLinearVelocity = target
        else
            flyLV.VectorVelocity = Vector3.zero
            flyRoot.AssemblyLinearVelocity = Vector3.zero
        end

        flyAO.CFrame = cam.CFrame
    end)
end

local function updateFlyStartBtn()
    if not flyStartBtn then return end
    if flyActive then
        flyStartBtn.Text = "停止"
        flyStartBtn.BackgroundColor3 = Color3.fromHex("#22C55E")
        flyStartBtn.TextColor3 = Color3.fromHex("#0e0e10")
    else
        flyStartBtn.Text = "開始"
        flyStartBtn.BackgroundColor3 = Color3.fromHex("#3f3f46")
        flyStartBtn.TextColor3 = Color3.fromHex("#FFFFFF")
    end
end

local function setFlySpeed(v)
    flySpeed = clampFlySpeed(v)
    if flySpeedBox then flySpeedBox.Text = tostring(flySpeed) end
end

local function stopFly()
    if not flyActive and not flyConn and not flyAttachment then return end
    flyActive = false
    if flyConn then
        flyConn:Disconnect()
        flyConn = nil
    end
    if flyHumanoid then
        pcall(function() flyHumanoid.PlatformStand = false end)
    end
    clearFlyPhysics()
    unlockFlyPose()
    updateFlyStartBtn()
end

local function startFly()
    if flyActive then return end
    if not setupFlyPhysics() then return end
    flyActive = true
    bindFlyLoop()
    updateFlyStartBtn()
end

local function applyFlyPanelHiddenState()
    if not flyPanelFrame or not flyPanelFrame.Parent then return end
    local PANEL_W = 210
    local HEADER_H = 28
    local BODY_H = 62

    if flyPanelHidden then
        flyPanelFrame.Size = UDim2.new(0, PANEL_W, 0, HEADER_H)
        if flyBodyFrame then flyBodyFrame.Visible = false end
        if flyCloseBtn then flyCloseBtn.Visible = false end
        if flyHideBtn then
            flyHideBtn.Text = "顯示"
            flyHideBtn.Position = UDim2.new(1, -45, 0, 0)
            flyHideBtn.Size = UDim2.new(0, 45, 1, 0)
        end
    else
        flyPanelFrame.Size = UDim2.new(0, PANEL_W, 0, HEADER_H + BODY_H)
        if flyBodyFrame then flyBodyFrame.Visible = true end
        if flyCloseBtn then flyCloseBtn.Visible = true end
        if flyHideBtn then
            flyHideBtn.Text = "隱藏"
            flyHideBtn.Position = UDim2.new(1, -90, 0, 0)
            flyHideBtn.Size = UDim2.new(0, 45, 1, 0)
        end
    end
end

local function destroyFlyPanel()
    stopFly()
    if flyPanelGui and flyPanelGui.Parent then
        flyPanelGui:Destroy()
    end
    flyPanelGui = nil
    flyPanelFrame = nil
    flySpeedBox = nil
    flyStartBtn = nil
    flyHideBtn = nil
    flyCloseBtn = nil
    flyBodyFrame = nil
    flyPanelHidden = false
end

local function buildFlyPanel()
    if flyPanelGui and flyPanelGui.Parent then return end

    local PANEL_W = 210
    local HEADER_H = 28
    local BODY_H = 62

    local gui = Instance.new("ScreenGui")
    gui.Name = "TN_Hub_FlightPanel"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 998
    gui.Parent = PlayerGui

    local frame = Instance.new("Frame")
    frame.Name = "FlightFrame"
    frame.Size = UDim2.new(0, PANEL_W, 0, HEADER_H + BODY_H)
    frame.Position = UDim2.new(0.5, -PANEL_W / 2, 0.5, -45)
    frame.BackgroundColor3 = Color3.fromHex("#0e0e10")
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 2
    stroke.Color = Color3.fromHex("#1f2a1f")
    stroke.Parent = frame

    -- 顶部标题列
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, HEADER_H)
    header.BackgroundColor3 = Color3.fromHex("#18181b")
    header.BorderSizePixel = 0
    header.Parent = frame

    local hCorner = Instance.new("UICorner")
    hCorner.CornerRadius = UDim.new(0, 6)
    hCorner.Parent = header

    -- 可拖动的 TN fly 标题区
    local titleArea = Instance.new("TextButton")
    titleArea.Name = "TitleArea"
    titleArea.Size = UDim2.new(0, 115, 1, 0)
    titleArea.Position = UDim2.new(0, 0, 0, 0)
    titleArea.BackgroundTransparency = 1
    titleArea.Text = "TN fly"
    titleArea.TextColor3 = Color3.fromHex("#FFFFFF")
    titleArea.TextSize = 15
    titleArea.Font = Enum.Font.SourceSansBold
    titleArea.AutoButtonColor = false
    titleArea.Parent = header

    local titlePad = Instance.new("UIPadding")
    titlePad.PaddingLeft = UDim.new(0, 10)
    titlePad.Parent = titleArea

    -- 隱藏/顯示
    local hideBtn = Instance.new("TextButton")
    hideBtn.Name = "HideBtn"
    hideBtn.Size = UDim2.new(0, 45, 1, 0)
    hideBtn.Position = UDim2.new(1, -90, 0, 0)
    hideBtn.BackgroundColor3 = Color3.fromHex("#3f3f46")
    hideBtn.Text = "隱藏"
    hideBtn.TextColor3 = Color3.fromHex("#FFFFFF")
    hideBtn.TextSize = 13
    hideBtn.Font = Enum.Font.SourceSansBold
    hideBtn.AutoButtonColor = false
    hideBtn.Parent = header

    -- 關閉
    local closeBtn = Instance.new("TextButton")
    closeBtn.Name = "CloseBtn"
    closeBtn.Size = UDim2.new(0, 45, 1, 0)
    closeBtn.Position = UDim2.new(1, -45, 0, 0)
    closeBtn.BackgroundColor3 = Color3.fromHex("#DC2626")
    closeBtn.Text = "關閉"
    closeBtn.TextColor3 = Color3.fromHex("#FFFFFF")
    closeBtn.TextSize = 13
    closeBtn.Font = Enum.Font.SourceSansBold
    closeBtn.AutoButtonColor = false
    closeBtn.Parent = header

    -- 内容区
    local body = Instance.new("Frame")
    body.Name = "Body"
    body.Size = UDim2.new(1, 0, 0, BODY_H)
    body.Position = UDim2.new(0, 0, 0, HEADER_H)
    body.BackgroundTransparency = 1
    body.Parent = frame

    local function makeBtn(text, pos, size, bg)
        local b = Instance.new("TextButton")
        b.Size = size
        b.Position = pos
        b.BackgroundColor3 = Color3.fromHex(bg)
        b.Text = text
        b.TextColor3 = Color3.fromHex("#FFFFFF")
        b.TextSize = 13
        b.Font = Enum.Font.SourceSansBold
        b.AutoButtonColor = false
        b.Parent = body

        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 5)
        c.Parent = b
        return b
    end

    local accelBtn = makeBtn("加速", UDim2.new(0, 6, 0, 4), UDim2.new(0, 48, 0, 25), "#3f3f46")
    local decelBtn = makeBtn("減速", UDim2.new(0, 6, 0, 33), UDim2.new(0, 48, 0, 25), "#3f3f46")
    local plus5Btn = makeBtn("+5", UDim2.new(0, 58, 0, 4), UDim2.new(0, 48, 0, 25), "#3f3f46")
    local minus5Btn = makeBtn("-5", UDim2.new(0, 58, 0, 33), UDim2.new(0, 48, 0, 25), "#3f3f46")

    local speedBox = Instance.new("TextBox")
    speedBox.Size = UDim2.new(0, 94, 0, 25)
    speedBox.Position = UDim2.new(0, 110, 0, 4)
    speedBox.BackgroundColor3 = Color3.fromHex("#18181b")
    speedBox.Text = tostring(flySpeed)
    speedBox.TextColor3 = Color3.fromHex("#FFFFFF")
    speedBox.TextSize = 14
    speedBox.Font = Enum.Font.SourceSansBold
    speedBox.ClearTextOnFocus = false
    speedBox.PlaceholderText = "1-10000"
    speedBox.Parent = body

    local sbCorner = Instance.new("UICorner")
    sbCorner.CornerRadius = UDim.new(0, 5)
    sbCorner.Parent = speedBox

    local startBtn = makeBtn("開始", UDim2.new(0, 110, 0, 33), UDim2.new(0, 94, 0, 25), "#3f3f46")

    -- 拖动标题区：按住移动超过 2px 立即拖动，无提示
    local pressing = false
    local dragging = false
    local startInputPos = nil
    local startFramePos = nil
    local MOVE_THRESHOLD = 2

    titleArea.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
           and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end

        pressing = true
        dragging = false
        startInputPos = input.Position
        startFramePos = frame.Position

        local ended = false
        local endedConn

        local function finish()
            if ended then return end
            ended = true
            pressing = false
            dragging = false
            if endedConn then
                endedConn:Disconnect()
                endedConn = nil
            end
        end

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                finish()
            end
        end)

        endedConn = UIS.InputEnded:Connect(function(endInput)
            if endInput == input then
                finish()
            end
        end)
    end)

    UIS.InputChanged:Connect(function(input)
        if not pressing then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement
           and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        if not startInputPos or not startFramePos then return end

        local delta = input.Position - startInputPos
        if not dragging and delta.Magnitude > MOVE_THRESHOLD then
            dragging = true
        end

        if dragging then
            frame.Position = UDim2.new(
                startFramePos.X.Scale, startFramePos.X.Offset + delta.X,
                startFramePos.Y.Scale, startFramePos.Y.Offset + delta.Y
            )
        end
    end)

    -- 加速/减速：按住连续 ±1
    local holdConn = nil
    local function stopHold()
        if holdConn then
            holdConn:Disconnect()
            holdConn = nil
        end
    end

    local function startHold(delta)
        stopHold()
        setFlySpeed(flySpeed + delta)
        holdConn = RunService.Heartbeat:Connect(function()
            if not flyPanelGui or not flyPanelGui.Parent then
                stopHold()
                return
            end
            setFlySpeed(flySpeed + delta)
        end)
    end

    accelBtn.MouseButton1Down:Connect(function() startHold(1) end)
    accelBtn.MouseButton1Up:Connect(stopHold)
    accelBtn.MouseLeave:Connect(stopHold)

    decelBtn.MouseButton1Down:Connect(function() startHold(-1) end)
    decelBtn.MouseButton1Up:Connect(stopHold)
    decelBtn.MouseLeave:Connect(stopHold)

    plus5Btn.MouseButton1Click:Connect(function()
        setFlySpeed(flySpeed + 5)
    end)

    minus5Btn.MouseButton1Click:Connect(function()
        setFlySpeed(flySpeed - 5)
    end)

    speedBox.FocusLost:Connect(function()
        local v = tonumber(speedBox.Text)
        if v then
            setFlySpeed(v)
        else
            speedBox.Text = tostring(flySpeed)
        end
    end)

    startBtn.MouseButton1Click:Connect(function()
        if flyActive then
            stopFly()
        else
            startFly()
        end
    end)

    hideBtn.MouseButton1Click:Connect(function()
        flyPanelHidden = not flyPanelHidden
        applyFlyPanelHiddenState()
    end)

    closeBtn.MouseButton1Click:Connect(function()
        destroyFlyPanel()
        if flyToggleBtn and type(flyToggleBtn.Set) == "function" then
            pcall(function() flyToggleBtn:Set(false) end)
        end
    end)

    flyPanelGui = gui
    flyPanelFrame = frame
    flySpeedBox = speedBox
    flyStartBtn = startBtn
    flyHideBtn = hideBtn
    flyCloseBtn = closeBtn
    flyBodyFrame = body
    flyPanelHidden = false

    updateFlyStartBtn()
    applyFlyPanelHiddenState()
end

flyToggleBtn = TabMain:Toggle({
    Title = "飛行",
    Desc = "開啟後加載飛行控制面板",
    Value = false,
    Callback = function(state)
        if state then
            buildFlyPanel()
        else
            destroyFlyPanel()
        end
        print("[TN Hub] 飛行 ->", state)
    end,
})

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.2)
    if flyActive then
        flyCharacter = LocalPlayer.Character
        setupFlyPhysics()
    end
end)

-- ===== 7. 自定义悬浮按钮（正确样式） =====

local floatGui = Instance.new("ScreenGui")
floatGui.Name = "TN_Hub_FloatButton"
floatGui.ResetOnSpawn = false
floatGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
floatGui.DisplayOrder = 999
floatGui.Parent = PlayerGui

local BTN_W, BTN_H = 110, 38

local floatBtn = Instance.new("TextButton")
floatBtn.Name = "FloatBtn"
floatBtn.Size = UDim2.new(0, BTN_W, 0, BTN_H)
floatBtn.Position = UDim2.new(0.5, -BTN_W / 2, 0, 16)
floatBtn.BackgroundColor3 = Color3.fromHex("#0c110c")
floatBtn.AutoButtonColor = false
floatBtn.Text = "TN Hub"
floatBtn.TextColor3 = Color3.fromHex("#FFFFFF")
floatBtn.TextSize = 16
floatBtn.Font = Enum.Font.SourceSansBold
floatBtn.Parent = floatGui

local floatCorner = Instance.new("UICorner")
floatCorner.CornerRadius = UDim.new(1, 0)
floatCorner.Parent = floatBtn

local floatStroke = Instance.new("UIStroke")
floatStroke.Thickness = 2
floatStroke.Color = Color3.fromHex("#1f2a1f")
floatStroke.Parent = floatBtn

-- ===== 8. 定位 WindUI 主窗口（排除悬浮按钮与飞行面板） =====

local windScreenGui = nil
local mainFrame = nil

local function isFloatGui(sg)
    return sg == floatGui
        or sg.Name == "TN_Hub_FloatButton"
        or sg == flyPanelGui
        or sg.Name == "TN_Hub_FlightPanel"
end

local function isActuallyVisible(obj)
    local cur = obj
    while cur and cur ~= game do
        if cur:IsA("GuiObject") and cur.Visible == false then
            return false
        end
        if cur:IsA("CanvasGroup") and cur.GroupTransparency >= 0.99 then
            return false
        end
        if cur:IsA("ScreenGui") and cur.Enabled == false then
            return false
        end
        cur = cur.Parent
    end
    return true
end

local function findMainWindow()
    for _, container in ipairs(containers) do
        local okChild, children = pcall(function() return container:GetChildren() end)
        if okChild and children then
            for _, obj in ipairs(children) do
                local screens = {}
                if obj:IsA("ScreenGui") and not isFloatGui(obj) then
                    table.insert(screens, obj)
                elseif obj:IsA("Folder") then
                    local okDesc, descs = pcall(function() return obj:GetDescendants() end)
                    if okDesc and descs then
                        for _, d in ipairs(descs) do
                            if d:IsA("ScreenGui") and not isFloatGui(d) then
                                table.insert(screens, d)
                            end
                        end
                    end
                end

                for _, sg in ipairs(screens) do
                    local okDesc, descs = pcall(function() return sg:GetDescendants() end)
                    if okDesc and descs then
                        local featureFound = false
                        for _, d in ipairs(descs) do
                            if d:IsA("TextLabel") or d:IsA("TextButton") then
                                local t = d.Text or ""
                                if t == "快速攻击开关" or t == "主要功能" or t == "视觉" or t == "杂项" then
                                    featureFound = true
                                    break
                                end
                            end
                        end

                        if featureFound then
                            local bestFrame = nil
                            local bestArea = 0
                            for _, d in ipairs(descs) do
                                if d:IsA("Frame") or d:IsA("CanvasGroup") then
                                    local sz = d.AbsoluteSize
                                    local area = sz.X * sz.Y
                                    if sz.X >= 250 and sz.Y >= 250 and area > bestArea then
                                        bestArea = area
                                        bestFrame = d
                                    end
                                end
                            end

                            if bestFrame then
                                windScreenGui = sg
                                mainFrame = bestFrame
                                return true
                            end
                        end
                    end
                end
            end
        end
    end
    return false
end

for _ = 1, 40 do
    if findMainWindow() then break end
    task.wait(0.05)
end

local function isMainWindowVisible()
    if not windScreenGui or not windScreenGui.Parent then return false end
    if windScreenGui.Enabled == false then return false end
    if not mainFrame or not mainFrame.Parent then return false end
    if not isActuallyVisible(mainFrame) then return false end
    local sz = mainFrame.AbsoluteSize
    if sz.X < 100 or sz.Y < 100 then return false end
    return true
end

local function destroyFloat()
    if floatGui and floatGui.Parent then
        floatGui.Enabled = false
        floatGui:Destroy()
    end
end

local function closeMainWindow()
    if type(Window) == "table" then
        if type(Window.Close) == "function" then
            pcall(function() Window:Close() end)
        elseif type(Window.Toggle) == "function" and isMainWindowVisible() then
            pcall(function() Window:Toggle() end)
        end
    end
    if mainFrame and mainFrame.Parent then
        mainFrame.Visible = false
    end
end

local function openMainWindow()
    if isMainWindowVisible() then return end
    if type(Window) == "table" then
        if type(Window.Open) == "function" then
            pcall(function() Window:Open() end)
        elseif type(Window.Toggle) == "function" then
            pcall(function() Window:Toggle() end)
        end
    end
    if windScreenGui then windScreenGui.Enabled = true end
    if mainFrame then mainFrame.Visible = true end
end

-- ===== 9. 标题栏三按钮绑定（最右 X、中间放大、最左 -） =====

local boundTitleButtons = {}
local xPending = false
local xClickTime = 0
local buttonsBeforeX = {}
local boundDialogButtons = {}

local function captureVisibleButtons()
    local snap = {}
    for _, c in ipairs(containers) do
        local okChild, children = pcall(function() return c:GetChildren() end)
        if okChild and children then
            for _, obj in ipairs(children) do
                local screens = {}
                if obj:IsA("ScreenGui") and not isFloatGui(obj) then
                    table.insert(screens, obj)
                elseif obj:IsA("Folder") then
                    local okDesc, descs = pcall(function() return obj:GetDescendants() end)
                    if okDesc and descs then
                        for _, d in ipairs(descs) do
                            if d:IsA("ScreenGui") and not isFloatGui(d) then
                                table.insert(screens, d)
                            end
                        end
                    end
                end

                for _, sg in ipairs(screens) do
                    local okDesc, descs = pcall(function() return sg:GetDescendants() end)
                    if okDesc and descs then
                        for _, d in ipairs(descs) do
                            if d:IsA("GuiButton") and isActuallyVisible(d) then
                                snap[d] = true
                            end
                        end
                    end
                end
            end
        end
    end
    return snap
end

local function bindTitlebarButtons()
    if not windScreenGui or not windScreenGui.Parent then return end
    if not mainFrame or not mainFrame.Parent then return end
    if not isMainWindowVisible() then return end

    local baseY = mainFrame.AbsolutePosition.Y
    local baseX = mainFrame.AbsolutePosition.X
    local width = mainFrame.AbsoluteSize.X

    local candidates = {}
    local okDesc, descs = pcall(function() return mainFrame:GetDescendants() end)
    if not okDesc or not descs then return end

    for _, d in ipairs(descs) do
        if d:IsA("GuiButton") and isActuallyVisible(d)
           and d.AbsoluteSize.X > 0 and d.AbsoluteSize.Y > 0 then
            local pos = d.AbsolutePosition
            local sz = d.AbsoluteSize
            local cy = pos.Y + sz.Y / 2
            local cx = pos.X + sz.X / 2

            if cy >= baseY - 5 and cy <= baseY + 55 and cx >= baseX + width * 0.5 then
                table.insert(candidates, { btn = d, cx = cx })
            end
        end
    end

    table.sort(candidates, function(a, b)
        return a.cx > b.cx
    end)

    local count = math.min(3, #candidates)
    for i = 1, count do
        local btn = candidates[i].btn
        local role = (i == 1) and "X" or ((i == 3) and "MIN" or "MAX")

        if not boundTitleButtons[btn] then
            boundTitleButtons[btn] = role

            local function onXPressed()
                if not xPending then
                    xPending = true
                    xClickTime = os.clock()
                    buttonsBeforeX = captureVisibleButtons()
                end
            end

            if role == "X" then
                btn.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1
                       or inp.UserInputType == Enum.UserInputType.Touch then
                        onXPressed()
                    end
                end)
                btn.MouseButton1Click:Connect(onXPressed)
                btn.Activated:Connect(onXPressed)
            end
        end
    end
end

-- ===== 10. 确认框识别 =====

local function isConfirmText(d)
    local txt = ""
    if d:IsA("TextButton") or d:IsA("TextLabel") then
        txt = d.Text or ""
    end
    local low = txt:lower()
    local name = (d.Name or ""):lower()
    return string.find(low, "确认", 1, true) ~= nil
        or string.find(low, "確定", 1, true) ~= nil
        or string.find(low, "确定", 1, true) ~= nil
        or string.find(low, "是", 1, true) ~= nil
        or low == "yes" or low == "confirm" or low == "ok" or low == "okay"
        or string.find(name, "confirm", 1, true) ~= nil
        or string.find(name, "yes", 1, true) ~= nil
end

local function isCancelText(d)
    local txt = ""
    if d:IsA("TextButton") or d:IsA("TextLabel") then
        txt = d.Text or ""
    end
    local low = txt:lower()
    local name = (d.Name or ""):lower()
    return string.find(low, "取消", 1, true) ~= nil
        or string.find(low, "否", 1, true) ~= nil
        or low == "cancel" or low == "no" or low == "back"
        or string.find(name, "cancel", 1, true) ~= nil
end

local function scanXDialog()
    if not xPending then return end

    if not isMainWindowVisible() then
        xPending = false
        destroyFloat()
        return
    end

    local newButtons = {}
    for _, c in ipairs(containers) do
        local okChild, children = pcall(function() return c:GetChildren() end)
        if okChild and children then
            for _, obj in ipairs(children) do
                local screens = {}
                if obj:IsA("ScreenGui") and not isFloatGui(obj) then
                    table.insert(screens, obj)
                elseif obj:IsA("Folder") then
                    local okDesc, descs = pcall(function() return obj:GetDescendants() end)
                    if okDesc and descs then
                        for _, d in ipairs(descs) do
                            if d:IsA("ScreenGui") and not isFloatGui(d) then
                                table.insert(screens, d)
                            end
                        end
                    end
                end

                for _, sg in ipairs(screens) do
                    local okDesc, descs = pcall(function() return sg:GetDescendants() end)
                    if okDesc and descs then
                        for _, d in ipairs(descs) do
                            if d:IsA("GuiButton") and isActuallyVisible(d)
                               and d.AbsoluteSize.X > 0
                               and not boundTitleButtons[d]
                               and not buttonsBeforeX[d] then
                                table.insert(newButtons, d)
                            end
                        end
                    end
                end
            end
        end
    end

    if #newButtons > 0 then
        local confirmBtn = nil
        local cancelBtn = nil

        for _, btn in ipairs(newButtons) do
            if not confirmBtn and isConfirmText(btn) then
                confirmBtn = btn
            elseif not cancelBtn and isCancelText(btn) then
                cancelBtn = btn
            end
        end

        if not confirmBtn then
            table.sort(newButtons, function(a, b)
                return (a.AbsolutePosition.X + a.AbsoluteSize.X / 2) >
                       (b.AbsolutePosition.X + b.AbsoluteSize.X / 2)
            end)
            confirmBtn = newButtons[1]
            if #newButtons >= 2 and not cancelBtn then
                cancelBtn = newButtons[#newButtons]
            end
        end

        if confirmBtn and not boundDialogButtons[confirmBtn] then
            boundDialogButtons[confirmBtn] = "CONFIRM"
            local function onConfirm()
                xPending = false
                destroyFloat()
                closeMainWindow()
            end
            confirmBtn.MouseButton1Click:Connect(onConfirm)
            confirmBtn.Activated:Connect(onConfirm)
        end

        if cancelBtn and cancelBtn ~= confirmBtn and not boundDialogButtons[cancelBtn] then
            boundDialogButtons[cancelBtn] = "CANCEL"
            local function onCancel()
                xPending = false
            end
            cancelBtn.MouseButton1Click:Connect(onCancel)
            cancelBtn.Activated:Connect(onCancel)
        end
    end

    if os.clock() - xClickTime > 10 then
        xPending = false
    end
end

-- ===== 11. 后台扫描 =====
task.spawn(function()
    while true do
        if _G.TNHub_Session ~= SESSION_ID then break end
        task.wait(xPending and 0.05 or 0.2)

        if not windScreenGui or not windScreenGui.Parent or not mainFrame or not mainFrame.Parent then
            findMainWindow()
        end

        if windScreenGui and windScreenGui.Parent and mainFrame and mainFrame.Parent then
            bindTitlebarButtons()
        end

        if xPending then
            scanXDialog()
        end
    end
end)

-- ===== 12. 悬浮胶囊点击 =====
local function handleFloatClick()
    if xPending then return end

    if isMainWindowVisible() then
        closeMainWindow()
    else
        openMainWindow()
    end
end

-- ===== 13. 悬浮胶囊拖动／点击 =====
local pressing = false
local dragging = false
local moved = false
local startInputPos = nil
local startBtnPos = nil
local MOVE_THRESHOLD = 2

floatBtn.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
       and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    pressing = true
    dragging = false
    moved = false
    startInputPos = input.Position
    startBtnPos = floatBtn.Position

    local ended = false
    local endedConn

    local function finish()
        if ended then return end
        ended = true
        pressing = false
        dragging = false
        if endedConn then
            endedConn:Disconnect()
            endedConn = nil
        end
        if not moved then
            handleFloatClick()
        end
    end

    input.Changed:Connect(function()
        if input.UserInputState == Enum.UserInputState.End then
            finish()
        end
    end)

    endedConn = UIS.InputEnded:Connect(function(endInput)
        if endInput == input then
            finish()
        end
    end)
end)

UIS.InputChanged:Connect(function(input)
    if not pressing then return end
    if input.UserInputType ~= Enum.UserInputType.MouseMovement
       and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end
    if not startInputPos or not startBtnPos then return end

    local delta = input.Position - startInputPos

    if not dragging and delta.Magnitude > MOVE_THRESHOLD then
        dragging = true
        moved = true
    end

    if dragging then
        floatBtn.Position = UDim2.new(
            startBtnPos.X.Scale, startBtnPos.X.Offset + delta.X,
            startBtnPos.Y.Scale, startBtnPos.Y.Offset + delta.Y
        )
    end
end)

-- ===== 14. 右下角通知（3秒） =====
pcall(function()
    WindUI:Notify({
        Title = "脚本加载成功！",
        Content = "欢迎使用TN hub",
        Duration = 3,
        Icon = "check-circle",
    })
end)

print("[TN Hub] UI 骨架 v2.6 加载完成")
