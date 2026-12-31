-- ============================================
-- TN Hub - WindUI 骨架 v0.4
-- 作者: Tianyilian
-- 仅 UI 骨架，快速攻击开关回调只 print，不含真实功能
-- ============================================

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

-- ===== 2. 自定义主题：黑底白字 =====
WindUI:AddTheme({
    Name = "TN_Black",
    Accent = Color3.fromHex("#18181b"),
    Dialog = Color3.fromHex("#18181b"),
    Outline = Color3.fromHex("#FFFFFF"),
    Text = Color3.fromHex("#FFFFFF"),
    Placeholder = Color3.fromHex("#999999"),
    Background = Color3.fromHex("#0e0e10"),
    Button = Color3.fromHex("#52525b"),
    Icon = Color3.fromHex("#a1a1aa"),
})
WindUI:SetTheme("TN_Black")

-- ===== 3. 创建窗口 =====
local Window = WindUI:CreateWindow({
    Title = "TN Hub",
    Icon = "door-open",
    Author = "by Tianyilian",
    Folder = "TNHub",
    Size = UDim2.fromOffset(560, 600),
    Transparent = false,
    Theme = "TN_Black",
    Resizable = true,
    SideBarWidth = 180,
    ToggleKey = Enum.KeyCode.G,
})

-- ===== 4. 创建 Tab =====
local TabMain     = Window:Tab({ Title = "主要功能", Icon = "home" })
local TabVisual   = Window:Tab({ Title = "视觉",     Icon = "eye" })
local TabMisc     = Window:Tab({ Title = "杂项",     Icon = "list" })
local TabSettings = Window:Tab({ Title = "设置",     Icon = "settings" })

-- ===== 5. 主要功能 Tab 里的控件 =====

TabMain:Divider()

TabMain:Toggle({
    Title = "快速攻击开关",
    Desc = "拳法、刀快速攻击开关",
    Value = false,
    Callback = function(state)
        -- 真实功能之后填在这里
        print("[TN Hub] 快速攻击开关 ->", state)
    end,
})

-- ===== 6. 右下角通知 =====
pcall(function()
    WindUI:Notify({
        Title = "脚本加载成功！",
        Content = "欢迎使用TN hub",
        Duration = 3,
        Icon = "check-circle",
    })
end)

print("[TN Hub] UI 骨架 v0.4 加载完成")
