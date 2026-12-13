-- [เรื่องโปร Hub | ProScript - SAIMAI TOWN BAT EDITION v8 (ULTIMATE PROTOCOL)]
-- PlaceId: 94073499984480 | GameId: 10780708770
-- Built on Saimai Town's exact CombatRemote, SaimaiAnimPack & SaimaiMotorPlayer protocol:
--   1. True 100% Bat Head Crit (ไม้คริหัว 100%): Hooks CombatRemote ("attack", "meleeContact", "batHeadCrit", "stance") + tracks server swingNonce to fire "batHeadCrit" with predicted Head hitPt inside server range checks.
--   2. Non-Sway Bat Head Magnet & Smooth Camera Lock: Pulls only during active swings up to 2.95 studs (never clips/sways on top of enemies) and locks camera smoothly without freezing movement.
--   3. All Bat Spin-Boost Moves + Close Revive (-90°) + Fast Recovery + Double Swing + Smart Combat.
--   4. Full Defense & Auto-Survival: Stiff Head (Anti Head-Crit), Optional Shoulder Turn, Auto Dodge, Anti Stun, Infinite Stamina, Auto Heal, Auto Armor, No Heal/Armor Anim.
--   5. Real Bat Skin Spawner (Firered, Purple, Y2K, Rubber Chicken, Saimai Town, Shadow Chain, Hakuro) with Kill FX + 2D/3D ESP + Movement + Anti-ClientGuard + Anti-Admin + Streamer Mode.

-- Services
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Camera = Workspace.CurrentCamera

-- Safe Shared Modules (SaimaiAnimPack & SaimaiMotorPlayer)
local SharedFolder = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 10)
local SaimaiAnimPack = nil
local SaimaiMotorPlayer = nil
if SharedFolder then
    pcall(function()
        local ap = SharedFolder:FindFirstChild("SaimaiAnimPack")
        if ap and ap:IsA("ModuleScript") then SaimaiAnimPack = require(ap) end
    end)
    pcall(function()
        local mp = SharedFolder:FindFirstChild("SaimaiMotorPlayer")
        if mp and mp:IsA("ModuleScript") then SaimaiMotorPlayer = require(mp) end
    end)
end

local CombatRemote = ReplicatedStorage:FindFirstChild("CombatRemote") or ReplicatedStorage:WaitForChild("CombatRemote", 10)
local RawFireServer = (CombatRemote and typeof(CombatRemote.FireServer) == "function") and CombatRemote.FireServer or nil

-- Resolve Topmost External GUI Container (Delta, Arceus X, Codex, Fluxus, Hydrogen, Wave, Synapse, etc.)
local function GetExternalGuiParent()
    local successHui, hui = pcall(function()
        return gethui and gethui() or nil
    end)
    if successHui and hui then
        return hui
    end

    local successCore, coreRef = pcall(function()
        local test = Instance.new("Folder")
        test.Parent = CoreGui
        test:Destroy()
        return CoreGui
    end)
    if successCore and coreRef then
        return coreRef
    end

    return PlayerGui
end

-- Clean Up Previous UI, Bindings & Connections on Re-Execute
local function CleanupExistingUI()
    pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiRender") end)
    pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiCamLock") end)
    pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiSkinHide") end)
    if _G.ProScriptSaimaiCleanup then
        pcall(_G.ProScriptSaimaiCleanup)
        _G.ProScriptSaimaiCleanup = nil
    end
    if _G.ProScriptSaimaiConns then
        for _, conn in ipairs(_G.ProScriptSaimaiConns) do
            pcall(function() conn:Disconnect() end)
        end
    end
    _G.ProScriptSaimaiConns = {}

    local containers = {PlayerGui}
    pcall(function()
        if gethui then table.insert(containers, gethui()) end
    end)
    pcall(function()
        table.insert(containers, CoreGui)
    end)

    for _, parentObj in ipairs(containers) do
        pcall(function()
            if parentObj and parentObj:FindFirstChild("ProScriptHub") then
                parentObj.ProScriptHub:Destroy()
            end
        end)
    end

    if Lighting:FindFirstChild("ProScriptBlur") then
        Lighting.ProScriptBlur:Destroy()
    end
end

CleanupExistingUI()

local Connections = _G.ProScriptSaimaiConns
local function TrackConn(conn)
    table.insert(Connections, conn)
    return conn
end

local TargetGuiParent = GetExternalGuiParent()

-- Runtime Configuration State (Bat-Focused Ultimate Edition)
local Config = {
    -- Tab 1: ไม้คริ & ดูดหัว (Bat 100% Head Crit & Magnet)
    CritInject = true,              -- เปิดระบบไม้คริหัว 100%
    BatHeadCrit = true,             -- ส่ง batHeadCrit เข้าหัว 100%
    HeadCritRange = 5.8,            -- ระยะคริหัวสูงสุดที่เซิร์ฟยอมรับ (1.0 - 5.8)
    CritChance = 100,               -- โอกาสติดคริ (%)
    CritMode = "ตลอดเวลา",          -- "ตลอดเวลา" หรือ "เฉพาะกดค้าง"
    CritHoldKey = Enum.KeyCode.F,
    CritTouchActive = false,

    BatHeadMagnet = true,           -- ดูดหัวเป้าหมายตอนออกไม้ (หยุดที่ 2.95 studs ไม่ส่าย)
    HeadCamLock = false,            -- ล็อคกล้องหัวเป้าหมายตอนถือไม้
    CamLockSmooth = 18,             -- ความหนึบล็อคกล้อง (8 - 30)
    BatSpinBoost = true,            -- คลิกออกท่าหมุนพร้อมพุ่งดูด (spinBoostEngage)
    BatSelectedMove = "BatShortM180",
    BatMoveMode = "ท่าเดียว",       -- "ท่าเดียว" หรือ "วนคิว Macro"
    BatMacroList = {"BatRunAttack", "BatShortM180", "BatShort180"},
    BatAntiHealM90 = true,          -- ปิดตัวชุบ -90° อัตโนมัติ (Close Revive)
    BatFastRecovery = true,         -- รีตัวไวหลังตี (Fast Recovery)
    MultiTargetRetarget = false,    -- ไม้เบิ้ลเป้าหมายถัดไป (Double Swing)
    SmartCombat = false,            -- สู้ตามจังหวะอัตโนมัติ (Smart Combat)

    -- Tab 2: หัวแข็ง & ป้องกัน (Defense & Auto-Survival)
    StiffHead = true,               -- หัวแข็ง (Anti Head-Crit: ซิงค์ stance aiming = true)
    AutoShoulderTurn = false,       -- เบี่ยงไหล่หลบอัตโนมัติเมื่อศัตรูง้างไม้ใกล้ๆ
    StiffToggleKey = Enum.KeyCode.J,
    NoHitEffect = true,             -- กันสตั๊น (Anti Stun: ตัดอนิเมชั่น Dmg* + ส่ง stunRecover)
    NoScreenFlash = true,           -- กันจอแดง / จอเบลอ / จอสั่น
    AutoDodge = false,              -- หลบอัตโนมัติ (อ่านจังหวะง้างไม้แล้ว dodge)
    InfStamina = true,              -- สเตมิน่าไม่ลด
    AutoHeal = false,               -- ปั๊มยาอัตโนมัติ
    AutoHealThreshold = 60,
    AutoArmor = false,              -- ใส่เกราะอัตโนมัติ
    AutoArmorThreshold = 50,
    NoHealArmorAnim = true,         -- ตัดอนิเมชั่นปั๊มยาและใส่เกราะ
    IgnoreFriends = true,           -- กันล็อคเพื่อนใน Roblox
    TargetDummies = true,           -- รองรับบอทและหุ่นซ้อม (SaimaiDummies / SaimaiBots)

    -- Tab 3: มองทะลุ (ESP System)
    ESPMaster = false,
    ESPTeamCheck = false,
    ESPUseTeamColor = false,
    ESPRainbow = false,
    ESPColor = Color3.fromRGB(62, 235, 130),
    ESPBox = true,
    ESPBoxStyle = "กรอบเต็ม",
    ESPBoxFill = false,
    ESPThickness = 2,
    ESPTracer = false,
    ESPTracerOrigin = "ล่างจอ",
    ESPNameDist = true,
    ESPWeapon = true,
    ESPHealth = true,
    ESPHeadDot = false,
    ESPChams = false,
    ESPBotsDummies = false,
    ESPLoot = false,
    ESPMaxDist = 1500,

    -- Tab 4: การเคลื่อนไหว (Movement)
    SpeedBoost = false,
    WalkSpeed = 30,
    FastSlide = false,
    SlideSpeed = 58,
    HighJump = false,
    JumpPower = 68,
    InfiniteJump = false,
    FlyMode = false,
    FlySpeed = 42,
    Noclip = false,

    -- Tab 5: สกินไม้ & ลดแลค (Bat Skins & FPS)
    ClientSkinEnabled = false,
    ClientBatSkin = "default",
    NeonWeapon = false,
    CharacterAura = false,
    ReduceEffects = false,
    LowGraphics = false,
    FPSBoost = false,

    -- Tab 6: ตั้งค่า & ป้องกัน (Security & UI Settings)
    BlockGuardFlags = true,         -- กันโดนจับ Flag (Drop SaimaiIntegrityPulse 'flag')
    AntiAdminLeave = false,         -- กันแอดมินเข้าห้อง (ออกห้องอัตโนมัติ)
    StreamerMode = false,           -- โหมดสตรีมเมอร์ (ซ่อนชื่อ ไอดี เลขห้อง เวลา วันที่)
    AntiAFK = true,
    UIBlur = false,
    UITransparency = 0.04,
    LightSoftTheme = false,
    UIFontScale = 100
}

-- Modern Dark-Emerald Theme Palette
local Theme = {
    Background = Color3.fromRGB(13, 18, 15),
    Sidebar = Color3.fromRGB(17, 24, 20),
    ColumnBg = Color3.fromRGB(20, 29, 24),
    CardBg = Color3.fromRGB(26, 38, 31),
    CardHover = Color3.fromRGB(32, 47, 38),
    CardStroke = Color3.fromRGB(40, 64, 49),
    AccentLight = Color3.fromRGB(72, 232, 134),
    AccentDark = Color3.fromRGB(38, 194, 98),
    Stroke = Color3.fromRGB(48, 86, 62),
    TextPrimary = Color3.fromRGB(242, 252, 245),
    TextSecondary = Color3.fromRGB(168, 202, 178),
    DangerBg = Color3.fromRGB(64, 22, 28),
    DangerHover = Color3.fromRGB(220, 48, 60),
    DangerStroke = Color3.fromRGB(235, 75, 85),
    DangerIcon = Color3.fromRGB(255, 105, 115)
}

local ESPColorPresets = {
    {Name = "เขียว", Color = Color3.fromRGB(62, 235, 130)},
    {Name = "เหลือง", Color = Color3.fromRGB(255, 215, 65)},
    {Name = "แดง", Color = Color3.fromRGB(255, 70, 80)},
    {Name = "ฟ้า", Color = Color3.fromRGB(55, 195, 255)},
    {Name = "ม่วง", Color = Color3.fromRGB(185, 105, 255)},
    {Name = "ชมพู", Color = Color3.fromRGB(255, 105, 195)},
    {Name = "ส้ม", Color = Color3.fromRGB(255, 145, 50)},
    {Name = "ขาว", Color = Color3.fromRGB(255, 255, 255)}
}

local Typography = {
    FontHeading = Enum.Font.GothamBlack,
    FontBold = Enum.Font.GothamBold,
    FontMedium = Enum.Font.GothamMedium,
    TitleSize = 17,
    SubTitleSize = 12,
    SectionHeader = 15,
    TabText = 14,
    ItemTitle = 14,
    ItemDesc = 12,
    ControlText = 12,
    ProfileTitle = 13,
    ProfileSub = 11
}

local SmoothInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local FastInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function Tween(instance, info, properties)
    local tween = TweenService:Create(instance, info, properties)
    tween:Play()
    return tween
end

-- Background Blur Effect
local BlurEffect = Instance.new("BlurEffect")
local ScreenGui, MainFrame, OpenButton, DefaultOpenBtnPos, DefaultW, DefaultH, savedSize, SetWindowVisible
local CreateCategoryTab, CreateStatusBanner, CreateToggle, CreateSlider, CreateSelector, CreateColorPalette, CreateButton, CreateKeybind
do
BlurEffect.Name = "ProScriptBlur"
BlurEffect.Size = 12
BlurEffect.Enabled = Config.UIBlur
BlurEffect.Parent = Lighting

-- External Topmost ScreenGui
ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ProScriptHub"
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999999999
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true

pcall(function()
    if syn and syn.protect_gui then
        syn.protect_gui(ScreenGui)
    end
end)

ScreenGui.Parent = TargetGuiParent

local DefaultLogo = "rbxassetid://10723414902"
local LogoUrl = "https://i.postimg.cc/BQHJQMyH/loko-kemm-ng-P-re-xng-por-Hub-(1).png"

-- Universal Smooth Dragging Utility
local function MakeDraggable(handle, targetFrame, onTapCallback)
    local dragging = false
    local dragInput = nil
    local dragStart = nil
    local startPos = nil
    local movedDistance = 0

    TrackConn(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
            movedDistance = 0

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    if dragging then
                        dragging = false
                        if onTapCallback and movedDistance < 10 then
                            onTapCallback()
                        end
                    end
                end
            end)
        end
    end))

    TrackConn(handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    TrackConn(UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            movedDistance = delta.Magnitude
            targetFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end))
end

local TransparentFrames = {Main = {}, Sub = {}, Cards = {}}
local RegisteredTexts = {}

local function RegisterText(label, baseSize)
    label.TextSize = baseSize
    table.insert(RegisteredTexts, {Instance = label, BaseSize = baseSize})
end

local function ApplyFontScale(scalePercent)
    Config.UIFontScale = scalePercent
    local multiplier = scalePercent / 100
    for _, item in ipairs(RegisteredTexts) do
        if item.Instance and item.Instance.Parent then
            item.Instance.TextSize = math.clamp(math.floor(item.BaseSize * multiplier + 0.5), 10, 26)
        end
    end
end

local function ApplyTransparency(val)
    Config.UITransparency = val
    local subTrans = math.clamp(val * 0.85, 0, 0.88)
    local cardTrans = math.clamp(val * 0.65, 0, 0.82)
    for _, frame in ipairs(TransparentFrames.Main) do
        Tween(frame, FastInfo, {BackgroundTransparency = val})
    end
    for _, frame in ipairs(TransparentFrames.Sub) do
        Tween(frame, FastInfo, {BackgroundTransparency = subTrans})
    end
    for _, frame in ipairs(TransparentFrames.Cards) do
        Tween(frame, FastInfo, {BackgroundTransparency = cardTrans})
    end
end

-- Floating Toggle Button
DefaultOpenBtnPos = UDim2.new(0.28, 0, 0.08, 0)

OpenButton = Instance.new("TextButton")
OpenButton.Name = "OpenButton"
OpenButton.Parent = ScreenGui
OpenButton.AnchorPoint = Vector2.new(0.5, 0.5)
OpenButton.BackgroundColor3 = Theme.Background
OpenButton.BackgroundTransparency = 0.04
OpenButton.Position = DefaultOpenBtnPos
OpenButton.Size = UDim2.new(0, 56, 0, 56)
OpenButton.AutoButtonColor = false
OpenButton.Text = ""
OpenButton.ZIndex = 200

local OpenCorner = Instance.new("UICorner")
OpenCorner.CornerRadius = UDim.new(1, 0)
OpenCorner.Parent = OpenButton

local OpenStroke = Instance.new("UIStroke")
OpenStroke.Color = Theme.AccentLight
OpenStroke.Thickness = 2.2
OpenStroke.Transparency = 0.08
OpenStroke.Parent = OpenButton

local OpenLogo = Instance.new("ImageLabel")
OpenLogo.Parent = OpenButton
OpenLogo.BackgroundTransparency = 1
OpenLogo.Position = UDim2.new(0, 3, 0, 3)
OpenLogo.Size = UDim2.new(1, -6, 1, -6)
OpenLogo.Image = DefaultLogo
OpenLogo.ScaleType = Enum.ScaleType.Fit
OpenLogo.ZIndex = 201

local OpenLogoCorner = Instance.new("UICorner")
OpenLogoCorner.CornerRadius = UDim.new(1, 0)
OpenLogoCorner.Parent = OpenLogo

local OpenStatusDot = Instance.new("Frame")
OpenStatusDot.Parent = OpenButton
OpenStatusDot.BackgroundColor3 = Theme.AccentLight
OpenStatusDot.Position = UDim2.new(1, -14, 1, -14)
OpenStatusDot.Size = UDim2.new(0, 12, 0, 12)
OpenStatusDot.ZIndex = 202

local OpenDotCorner = Instance.new("UICorner")
OpenDotCorner.CornerRadius = UDim.new(1, 0)
OpenDotCorner.Parent = OpenStatusDot

local OpenDotStroke = Instance.new("UIStroke")
OpenDotStroke.Color = Theme.Background
OpenDotStroke.Thickness = 2
OpenDotStroke.Parent = OpenStatusDot

-- Main Window Frame
DefaultW, DefaultH = 735, 455
local MinW, MinH = 560, 340
local MaxW, MaxH = 960, 600

MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Parent = ScreenGui
MainFrame.BackgroundColor3 = Theme.Background
MainFrame.BackgroundTransparency = Config.UITransparency
MainFrame.BorderSizePixel = 0
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.Size = UDim2.new(0, DefaultW, 0, DefaultH)
MainFrame.ClipsDescendants = true
MainFrame.Visible = true
MainFrame.Active = true
MainFrame.ZIndex = 100
table.insert(TransparentFrames.Main, MainFrame)

local MainScale = Instance.new("UIScale")
MainScale.Parent = MainFrame

local function GetResponsiveBaseScale()
    local vp = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
    if vp.Y < 430 then
        return math.clamp(vp.Y / 490, 0.76, 1)
    elseif vp.Y < 540 then
        return math.clamp(vp.Y / 515, 0.85, 1)
    end
    return 1
end

local BaseScale = GetResponsiveBaseScale()
MainScale.Scale = BaseScale

TrackConn(Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    BaseScale = GetResponsiveBaseScale()
    if MainFrame.Visible then
        MainScale.Scale = BaseScale
    end
end))

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 14)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Theme.Stroke
MainStroke.Thickness = 1.8
MainStroke.Transparency = 0.15
MainStroke.Parent = MainFrame

-- Window Visibility Controller
local isWindowOpen = true
local isMinimized = false

SetWindowVisible = function(state)
    isWindowOpen = state
    BaseScale = GetResponsiveBaseScale()
    if state then
        MainFrame.Visible = true
        MainScale.Scale = BaseScale * 0.92
        Tween(MainScale, SmoothInfo, {Scale = BaseScale})
        Tween(OpenButton, FastInfo, {Size = UDim2.new(0, 56, 0, 56)})
        Tween(OpenStatusDot, FastInfo, {BackgroundColor3 = Theme.AccentLight})
        if Config.UIBlur and not isMinimized then
            BlurEffect.Enabled = true
            Tween(BlurEffect, SmoothInfo, {Size = 12})
        end
    else
        Tween(MainScale, FastInfo, {Scale = BaseScale * 0.92})
        Tween(OpenButton, FastInfo, {Size = UDim2.new(0, 50, 0, 50)})
        Tween(OpenStatusDot, FastInfo, {BackgroundColor3 = Theme.DangerHover})
        if Config.UIBlur then
            Tween(BlurEffect, FastInfo, {Size = 0})
            task.delay(0.16, function()
                if not isWindowOpen then
                    BlurEffect.Enabled = false
                end
            end)
        end
        task.delay(0.15, function()
            if not isWindowOpen then
                MainFrame.Visible = false
            end
        end)
    end
end

MakeDraggable(OpenButton, OpenButton, function()
    SetWindowVisible(not isWindowOpen)
end)

-- Top Header Bar
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Parent = MainFrame
TopBar.BackgroundColor3 = Theme.Sidebar
TopBar.BackgroundTransparency = Config.UITransparency * 0.85
TopBar.BorderSizePixel = 0
TopBar.Size = UDim2.new(1, 0, 0, 56)
TopBar.Active = true
table.insert(TransparentFrames.Sub, TopBar)

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 14)
TopCorner.Parent = TopBar

local TopFix = Instance.new("Frame")
TopFix.Parent = TopBar
TopFix.BackgroundColor3 = Theme.Sidebar
TopFix.BackgroundTransparency = Config.UITransparency * 0.85
TopFix.BorderSizePixel = 0
TopFix.Position = UDim2.new(0, 0, 1, -14)
TopFix.Size = UDim2.new(1, 0, 0, 14)
table.insert(TransparentFrames.Sub, TopFix)

local TopDivider = Instance.new("Frame")
TopDivider.Parent = TopBar
TopDivider.BackgroundColor3 = Theme.Stroke
TopDivider.BackgroundTransparency = 0.55
TopDivider.BorderSizePixel = 0
TopDivider.Position = UDim2.new(0, 0, 1, -1)
TopDivider.Size = UDim2.new(1, 0, 0, 1)

MakeDraggable(TopBar, MainFrame)

local HeaderLogo = Instance.new("ImageLabel")
HeaderLogo.Parent = TopBar
HeaderLogo.BackgroundColor3 = Theme.CardBg
HeaderLogo.Position = UDim2.new(0, 14, 0.5, -19)
HeaderLogo.Size = UDim2.new(0, 38, 0, 38)
HeaderLogo.Image = DefaultLogo

local HeaderLogoCorner = Instance.new("UICorner")
HeaderLogoCorner.CornerRadius = UDim.new(1, 0)
HeaderLogoCorner.Parent = HeaderLogo

local HeaderLogoStroke = Instance.new("UIStroke")
HeaderLogoStroke.Color = Theme.AccentLight
HeaderLogoStroke.Thickness = 1.5
HeaderLogoStroke.Parent = HeaderLogo

task.spawn(function()
    pcall(function()
        local getAsset = getcustomasset or getsynasset
        if getAsset and writefile and isfile then
            local fileName = "ProScript_Logo_V3.png"
            if not isfile(fileName) then
                writefile(fileName, game:HttpGet(LogoUrl))
            end
            local customId = getAsset(fileName)
            if customId then
                OpenLogo.Image = customId
                HeaderLogo.Image = customId
            end
        end
    end)
end)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Parent = TopBar
TitleLabel.BackgroundTransparency = 1
TitleLabel.Position = UDim2.new(0, 62, 0, 8)
TitleLabel.Size = UDim2.new(1, -165, 0, 22)
TitleLabel.Font = Typography.FontHeading
TitleLabel.Text = "เรื่องโปร Hub | ProScript • Saimai Bat"
TitleLabel.TextColor3 = Theme.TextPrimary
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
RegisterText(TitleLabel, Typography.TitleSize)

local CreditButton = Instance.new("TextButton")
CreditButton.Parent = TopBar
CreditButton.BackgroundTransparency = 1
CreditButton.Position = UDim2.new(0, 62, 0, 30)
CreditButton.Size = UDim2.new(1, -165, 0, 18)
CreditButton.Font = Typography.FontMedium
CreditButton.Text = "ช่องนี้เรื่องโปร | ดิสคอร์ด: https://discord.gg/gZpkSgmR8"
CreditButton.TextColor3 = Theme.AccentLight
CreditButton.TextXAlignment = Enum.TextXAlignment.Left
RegisterText(CreditButton, Typography.SubTitleSize)

CreditButton.MouseButton1Click:Connect(function()
    pcall(function()
        if setclipboard then
            setclipboard("https://discord.gg/gZpkSgmR8")
            CreditButton.Text = "คัดลอกลิงก์ดิสคอร์ดเรียบร้อยแล้ว!"
            task.wait(1.5)
            CreditButton.Text = "ช่องนี้เรื่องโปร | ดิสคอร์ด: https://discord.gg/gZpkSgmR8"
        end
    end)
end)

-- Minimize Button
local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "MinimizeButton"
MinimizeButton.Parent = TopBar
MinimizeButton.BackgroundColor3 = Theme.CardBg
MinimizeButton.BackgroundTransparency = 0.1
MinimizeButton.Position = UDim2.new(1, -92, 0.5, -17)
MinimizeButton.Size = UDim2.new(0, 34, 0, 34)
MinimizeButton.AutoButtonColor = false
MinimizeButton.Text = ""

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 9)
MinCorner.Parent = MinimizeButton

local MinStroke = Instance.new("UIStroke")
MinStroke.Color = Theme.Stroke
MinStroke.Thickness = 1.2
MinStroke.Transparency = 0.25
MinStroke.Parent = MinimizeButton

local MinBarH = Instance.new("Frame")
MinBarH.Parent = MinimizeButton
MinBarH.AnchorPoint = Vector2.new(0.5, 0.5)
MinBarH.BackgroundColor3 = Theme.TextPrimary
MinBarH.BorderSizePixel = 0
MinBarH.Position = UDim2.new(0.5, 0, 0.5, 0)
MinBarH.Size = UDim2.new(0, 14, 0, 2.5)

local MinBarHCorner = Instance.new("UICorner")
MinBarHCorner.CornerRadius = UDim.new(1, 0)
MinBarHCorner.Parent = MinBarH

local MinBarV = Instance.new("Frame")
MinBarV.Parent = MinimizeButton
MinBarV.AnchorPoint = Vector2.new(0.5, 0.5)
MinBarV.BackgroundColor3 = Theme.TextPrimary
MinBarV.BorderSizePixel = 0
MinBarV.Position = UDim2.new(0.5, 0, 0.5, 0)
MinBarV.Size = UDim2.new(0, 2.5, 0, 0)
MinBarV.Visible = false

local MinBarVCorner = Instance.new("UICorner")
MinBarVCorner.CornerRadius = UDim.new(1, 0)
MinBarVCorner.Parent = MinBarV

MinimizeButton.MouseEnter:Connect(function()
    Tween(MinimizeButton, FastInfo, {BackgroundColor3 = Theme.AccentDark})
    Tween(MinBarH, FastInfo, {BackgroundColor3 = Theme.Background})
    Tween(MinBarV, FastInfo, {BackgroundColor3 = Theme.Background})
end)
MinimizeButton.MouseLeave:Connect(function()
    Tween(MinimizeButton, FastInfo, {BackgroundColor3 = Theme.CardBg})
    Tween(MinBarH, FastInfo, {BackgroundColor3 = Theme.TextPrimary})
    Tween(MinBarV, FastInfo, {BackgroundColor3 = Theme.TextPrimary})
end)

-- Close Button
local CloseButton = Instance.new("TextButton")
CloseButton.Name = "CloseButton"
CloseButton.Parent = TopBar
CloseButton.BackgroundColor3 = Theme.DangerBg
CloseButton.BackgroundTransparency = 0.08
CloseButton.Position = UDim2.new(1, -48, 0.5, -17)
CloseButton.Size = UDim2.new(0, 34, 0, 34)
CloseButton.AutoButtonColor = false
CloseButton.Text = ""

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 9)
CloseCorner.Parent = CloseButton

local CloseStroke = Instance.new("UIStroke")
CloseStroke.Color = Theme.DangerStroke
CloseStroke.Thickness = 1.3
CloseStroke.Transparency = 0.15
CloseStroke.Parent = CloseButton

local XLine1 = Instance.new("Frame")
XLine1.Parent = CloseButton
XLine1.AnchorPoint = Vector2.new(0.5, 0.5)
XLine1.BackgroundColor3 = Theme.DangerIcon
XLine1.BorderSizePixel = 0
XLine1.Position = UDim2.new(0.5, 0, 0.5, 0)
XLine1.Size = UDim2.new(0, 16, 0, 2.5)
XLine1.Rotation = 45

local XLine1Corner = Instance.new("UICorner")
XLine1Corner.CornerRadius = UDim.new(1, 0)
XLine1Corner.Parent = XLine1

local XLine2 = Instance.new("Frame")
XLine2.Parent = CloseButton
XLine2.AnchorPoint = Vector2.new(0.5, 0.5)
XLine2.BackgroundColor3 = Theme.DangerIcon
XLine2.BorderSizePixel = 0
XLine2.Position = UDim2.new(0.5, 0, 0.5, 0)
XLine2.Size = UDim2.new(0, 16, 0, 2.5)
XLine2.Rotation = -45

local XLine2Corner = Instance.new("UICorner")
XLine2Corner.CornerRadius = UDim.new(1, 0)
XLine2Corner.Parent = XLine2

CloseButton.MouseEnter:Connect(function()
    Tween(CloseButton, FastInfo, {BackgroundColor3 = Theme.DangerHover})
    Tween(XLine1, FastInfo, {BackgroundColor3 = Color3.fromRGB(255, 255, 255)})
    Tween(XLine2, FastInfo, {BackgroundColor3 = Color3.fromRGB(255, 255, 255)})
end)
CloseButton.MouseLeave:Connect(function()
    Tween(CloseButton, FastInfo, {BackgroundColor3 = Theme.DangerBg})
    Tween(XLine1, FastInfo, {BackgroundColor3 = Theme.DangerIcon})
    Tween(XLine2, FastInfo, {BackgroundColor3 = Theme.DangerIcon})
end)

-- Body Container
local BodyFrame = Instance.new("Frame")
BodyFrame.Name = "BodyFrame"
BodyFrame.Parent = MainFrame
BodyFrame.BackgroundTransparency = 1
BodyFrame.Position = UDim2.new(0, 0, 0, 56)
BodyFrame.Size = UDim2.new(1, 0, 1, -56)

-- Bottom-Right Resize Handle
local ResizeHandle = Instance.new("TextButton")
ResizeHandle.Name = "ResizeHandle"
ResizeHandle.Parent = MainFrame
ResizeHandle.BackgroundTransparency = 1
ResizeHandle.Position = UDim2.new(1, -24, 1, -24)
ResizeHandle.Size = UDim2.new(0, 24, 0, 24)
ResizeHandle.AutoButtonColor = false
ResizeHandle.Text = ""
ResizeHandle.ZIndex = 115

local ResizeGrip1 = Instance.new("Frame")
ResizeGrip1.Parent = ResizeHandle
ResizeGrip1.AnchorPoint = Vector2.new(0.5, 0.5)
ResizeGrip1.BackgroundColor3 = Theme.AccentLight
ResizeGrip1.BorderSizePixel = 0
ResizeGrip1.Position = UDim2.new(0.6, 0, 0.6, 0)
ResizeGrip1.Rotation = -45
ResizeGrip1.Size = UDim2.new(0, 12, 0, 2)

local ResizeGrip2 = Instance.new("Frame")
ResizeGrip2.Parent = ResizeHandle
ResizeGrip2.AnchorPoint = Vector2.new(0.5, 0.5)
ResizeGrip2.BackgroundColor3 = Theme.AccentLight
ResizeGrip2.BorderSizePixel = 0
ResizeGrip2.Position = UDim2.new(0.75, 0, 0.75, 0)
ResizeGrip2.Rotation = -45
ResizeGrip2.Size = UDim2.new(0, 6, 0, 2)

savedSize = UDim2.new(0, DefaultW, 0, DefaultH)

MinimizeButton.MouseButton1Click:Connect(function()
    isMinimized = not isMinimized
    if isMinimized then
        savedSize = MainFrame.Size
        BodyFrame.Visible = false
        ResizeHandle.Visible = false
        TopDivider.Visible = false
        TopFix.Visible = false
        MinBarV.Visible = true
        Tween(MinBarV, FastInfo, {Size = UDim2.new(0, 2.5, 0, 14)})
        Tween(MainFrame, SmoothInfo, {Size = UDim2.new(0, savedSize.X.Offset, 0, 56)})
        if Config.UIBlur then
            Tween(BlurEffect, FastInfo, {Size = 0})
        end
    else
        Tween(MinBarV, FastInfo, {Size = UDim2.new(0, 2.5, 0, 0)})
        task.delay(0.12, function()
            if not isMinimized then MinBarV.Visible = false end
        end)
        TopDivider.Visible = true
        TopFix.Visible = true
        Tween(MainFrame, SmoothInfo, {Size = savedSize})
        if Config.UIBlur then
            BlurEffect.Enabled = true
            Tween(BlurEffect, SmoothInfo, {Size = 12})
        end
        task.delay(0.12, function()
            if not isMinimized then
                BodyFrame.Visible = true
                ResizeHandle.Visible = true
            end
        end)
    end
end)

CloseButton.MouseButton1Click:Connect(function()
    Tween(CloseButton, FastInfo, {BackgroundColor3 = Theme.DangerHover})
    task.delay(0.15, function()
        Tween(CloseButton, FastInfo, {BackgroundColor3 = Theme.DangerBg})
    end)
    SetWindowVisible(false)
end)

-- Sidebar Navigation
local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Parent = BodyFrame
Sidebar.BackgroundColor3 = Theme.Sidebar
Sidebar.BackgroundTransparency = Config.UITransparency * 0.85
Sidebar.BorderSizePixel = 0
Sidebar.Position = UDim2.new(0, 10, 0, 10)
Sidebar.Size = UDim2.new(0, 176, 1, -20)
table.insert(TransparentFrames.Sub, Sidebar)

local SidebarCorner = Instance.new("UICorner")
SidebarCorner.CornerRadius = UDim.new(0, 11)
SidebarCorner.Parent = Sidebar

local SidebarStroke = Instance.new("UIStroke")
SidebarStroke.Color = Theme.Stroke
SidebarStroke.Thickness = 1.1
SidebarStroke.Transparency = 0.3
SidebarStroke.Parent = Sidebar

local SidebarScroll = Instance.new("ScrollingFrame")
SidebarScroll.Parent = Sidebar
SidebarScroll.Active = true
SidebarScroll.BackgroundTransparency = 1
SidebarScroll.BorderSizePixel = 0
SidebarScroll.Position = UDim2.new(0, 8, 0, 8)
SidebarScroll.Size = UDim2.new(1, -16, 1, -68)
SidebarScroll.CanvasSize = UDim2.new(0, 0, 0, 320)
SidebarScroll.ScrollBarThickness = 2
SidebarScroll.ScrollBarImageColor3 = Theme.AccentLight

local SidebarLayout = Instance.new("UIListLayout")
SidebarLayout.Parent = SidebarScroll
SidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
SidebarLayout.Padding = UDim.new(0, 6)

TrackConn(SidebarLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    SidebarScroll.CanvasSize = UDim2.new(0, 0, 0, SidebarLayout.AbsoluteContentSize.Y + 12)
end))

-- Bottom Player Profile Card
local ProfileFrame = Instance.new("Frame")
ProfileFrame.Parent = Sidebar
ProfileFrame.BackgroundColor3 = Theme.CardBg
ProfileFrame.BackgroundTransparency = Config.UITransparency * 0.65
ProfileFrame.Position = UDim2.new(0, 8, 1, -54)
ProfileFrame.Size = UDim2.new(1, -16, 0, 46)
table.insert(TransparentFrames.Cards, ProfileFrame)

local ProfileCorner = Instance.new("UICorner")
ProfileCorner.CornerRadius = UDim.new(0, 9)
ProfileCorner.Parent = ProfileFrame

local ProfileStroke = Instance.new("UIStroke")
ProfileStroke.Color = Theme.CardStroke
ProfileStroke.Thickness = 1
ProfileStroke.Transparency = 0.35
ProfileStroke.Parent = ProfileFrame

local AvatarIcon = Instance.new("ImageLabel")
AvatarIcon.Parent = ProfileFrame
AvatarIcon.BackgroundColor3 = Theme.Background
AvatarIcon.Position = UDim2.new(0, 7, 0.5, -16)
AvatarIcon.Size = UDim2.new(0, 32, 0, 32)
AvatarIcon.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150"

local AvatarCorner = Instance.new("UICorner")
AvatarCorner.CornerRadius = UDim.new(1, 0)
AvatarCorner.Parent = AvatarIcon

local ProfileName = Instance.new("TextLabel")
ProfileName.Parent = ProfileFrame
ProfileName.BackgroundTransparency = 1
ProfileName.Position = UDim2.new(0, 46, 0, 6)
ProfileName.Size = UDim2.new(1, -52, 0, 17)
ProfileName.Font = Typography.FontBold
ProfileName.Text = string.sub(LocalPlayer.Name, 1, 5) .. "***"
ProfileName.TextColor3 = Theme.TextPrimary
ProfileName.TextXAlignment = Enum.TextXAlignment.Left
RegisterText(ProfileName, Typography.ProfileTitle)

local ProfileStatus = Instance.new("TextLabel")
ProfileStatus.Parent = ProfileFrame
ProfileStatus.BackgroundTransparency = 1
ProfileStatus.Position = UDim2.new(0, 46, 0, 23)
ProfileStatus.Size = UDim2.new(1, -52, 0, 16)
ProfileStatus.Font = Typography.FontMedium
ProfileStatus.Text = "Saimai v8: คริหัวแท้ 100%"
ProfileStatus.TextColor3 = Theme.AccentLight
ProfileStatus.TextXAlignment = Enum.TextXAlignment.Left
RegisterText(ProfileStatus, Typography.ProfileSub)

-- Pages Holder
local PagesHolder = Instance.new("Frame")
PagesHolder.Name = "PagesHolder"
PagesHolder.Parent = BodyFrame
PagesHolder.BackgroundTransparency = 1
PagesHolder.Position = UDim2.new(0, 196, 0, 10)
PagesHolder.Size = UDim2.new(1, -206, 1, -20)

local AllTabs = {}

CreateCategoryTab = function(tabName, orderIndex, leftHeaderTitle, rightHeaderTitle)
    local TabButton = Instance.new("TextButton")
    TabButton.Name = tabName .. "Tab"
    TabButton.Parent = SidebarScroll
    TabButton.BackgroundColor3 = Theme.CardBg
    TabButton.BackgroundTransparency = Config.UITransparency * 0.65
    TabButton.BorderSizePixel = 0
    TabButton.Size = UDim2.new(1, 0, 0, 40)
    TabButton.AutoButtonColor = false
    TabButton.Text = ""
    TabButton.LayoutOrder = orderIndex
    table.insert(TransparentFrames.Cards, TabButton)

    local TabCorner = Instance.new("UICorner")
    TabCorner.CornerRadius = UDim.new(0, 8)
    TabCorner.Parent = TabButton

    local IndicatorPill = Instance.new("Frame")
    IndicatorPill.Parent = TabButton
    IndicatorPill.AnchorPoint = Vector2.new(0, 0.5)
    IndicatorPill.BackgroundColor3 = Theme.TextSecondary
    IndicatorPill.Position = UDim2.new(0, 10, 0.5, 0)
    IndicatorPill.Size = UDim2.new(0, 4, 0, 14)

    local PillCorner = Instance.new("UICorner")
    PillCorner.CornerRadius = UDim.new(1, 0)
    PillCorner.Parent = IndicatorPill

    local TabLabel = Instance.new("TextLabel")
    TabLabel.Parent = TabButton
    TabLabel.BackgroundTransparency = 1
    TabLabel.Position = UDim2.new(0, 22, 0, 0)
    TabLabel.Size = UDim2.new(1, -28, 1, 0)
    TabLabel.Font = Typography.FontBold
    TabLabel.Text = tabName
    TabLabel.TextColor3 = Theme.TextSecondary
    TabLabel.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(TabLabel, Typography.TabText)

    local PageFrame = Instance.new("Frame")
    PageFrame.Name = tabName .. "Page"
    PageFrame.Parent = PagesHolder
    PageFrame.BackgroundTransparency = 1
    PageFrame.Size = UDim2.new(1, 0, 1, 0)
    PageFrame.Visible = false

    local function BuildColumn(headerText, posScale, sizeScale)
        local ColBox = Instance.new("Frame")
        ColBox.Parent = PageFrame
        ColBox.BackgroundColor3 = Theme.ColumnBg
        ColBox.BackgroundTransparency = Config.UITransparency * 0.85
        ColBox.Position = posScale
        ColBox.Size = sizeScale
        table.insert(TransparentFrames.Sub, ColBox)

        local ColCorner = Instance.new("UICorner")
        ColCorner.CornerRadius = UDim.new(0, 11)
        ColCorner.Parent = ColBox

        local ColStroke = Instance.new("UIStroke")
        ColStroke.Color = Theme.Stroke
        ColStroke.Thickness = 1.1
        ColStroke.Transparency = 0.3
        ColStroke.Parent = ColBox

        local HeaderLbl = Instance.new("TextLabel")
        HeaderLbl.Parent = ColBox
        HeaderLbl.BackgroundTransparency = 1
        HeaderLbl.Position = UDim2.new(0, 14, 0, 9)
        HeaderLbl.Size = UDim2.new(1, -28, 0, 22)
        HeaderLbl.Font = Typography.FontHeading
        HeaderLbl.Text = headerText
        HeaderLbl.TextColor3 = Theme.AccentLight
        HeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
        RegisterText(HeaderLbl, Typography.SectionHeader)

        local HeaderLine = Instance.new("Frame")
        HeaderLine.Parent = ColBox
        HeaderLine.BackgroundColor3 = Theme.Stroke
        HeaderLine.BackgroundTransparency = 0.55
        HeaderLine.BorderSizePixel = 0
        HeaderLine.Position = UDim2.new(0, 12, 0, 34)
        HeaderLine.Size = UDim2.new(1, -24, 0, 1)

        local Scroll = Instance.new("ScrollingFrame")
        Scroll.Parent = ColBox
        Scroll.Active = true
        Scroll.BackgroundTransparency = 1
        Scroll.BorderSizePixel = 0
        Scroll.Position = UDim2.new(0, 8, 0, 40)
        Scroll.Size = UDim2.new(1, -16, 1, -48)
        Scroll.CanvasSize = UDim2.new(0, 0, 0, 340)
        Scroll.ScrollBarThickness = 2
        Scroll.ScrollBarImageColor3 = Theme.AccentLight

        local List = Instance.new("UIListLayout")
        List.Parent = Scroll
        List.SortOrder = Enum.SortOrder.LayoutOrder
        List.Padding = UDim.new(0, 7)

        TrackConn(List:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            Scroll.CanvasSize = UDim2.new(0, 0, 0, List.AbsoluteContentSize.Y + 14)
        end))

        return Scroll
    end

    local LeftColumn = BuildColumn(leftHeaderTitle, UDim2.new(0, 0, 0, 0), UDim2.new(0.5, -5, 1, 0))
    local RightColumn = BuildColumn(rightHeaderTitle, UDim2.new(0.5, 5, 0, 0), UDim2.new(0.5, -5, 1, 0))

    local tabEntry = {
        Button = TabButton,
        Label = TabLabel,
        Pill = IndicatorPill,
        Page = PageFrame,
        Left = LeftColumn,
        Right = RightColumn
    }
    table.insert(AllTabs, tabEntry)

    TabButton.MouseButton1Click:Connect(function()
        for _, item in ipairs(AllTabs) do
            item.Page.Visible = false
            Tween(item.Button, FastInfo, {BackgroundColor3 = Theme.CardBg})
            Tween(item.Label, FastInfo, {TextColor3 = Theme.TextSecondary})
            Tween(item.Pill, FastInfo, {
                BackgroundColor3 = Theme.TextSecondary,
                Size = UDim2.new(0, 4, 0, 14)
            })
        end
        PageFrame.Visible = true
        PageFrame.Position = UDim2.new(0, 0, 0, 5)
        Tween(PageFrame, SmoothInfo, {Position = UDim2.new(0, 0, 0, 0)})
        Tween(TabButton, FastInfo, {BackgroundColor3 = Theme.AccentDark})
        Tween(TabLabel, FastInfo, {TextColor3 = Theme.Background})
        Tween(IndicatorPill, FastInfo, {
            BackgroundColor3 = Theme.Background,
            Size = UDim2.new(0, 4, 0, 22)
        })
    end)

    return tabEntry
end

-- UI Component: Live Status Card
CreateStatusBanner = function(parentScroll, initialText)
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.Sidebar
    Card.BackgroundTransparency = 0.15
    Card.Size = UDim2.new(1, 0, 0, 42)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.AccentDark
    CardStroke.Thickness = 1.2
    CardStroke.Transparency = 0.25
    CardStroke.Parent = Card

    local Dot = Instance.new("Frame")
    Dot.Parent = Card
    Dot.AnchorPoint = Vector2.new(0, 0.5)
    Dot.BackgroundColor3 = Theme.AccentLight
    Dot.Position = UDim2.new(0, 12, 0.5, 0)
    Dot.Size = UDim2.new(0, 8, 0, 8)
    local DotCorner = Instance.new("UICorner")
    DotCorner.CornerRadius = UDim.new(1, 0)
    DotCorner.Parent = Dot

    local Lbl = Instance.new("TextLabel")
    Lbl.Parent = Card
    Lbl.BackgroundTransparency = 1
    Lbl.Position = UDim2.new(0, 26, 0, 0)
    Lbl.Size = UDim2.new(1, -34, 1, 0)
    Lbl.Font = Typography.FontBold
    Lbl.Text = initialText
    Lbl.TextColor3 = Theme.AccentLight
    Lbl.TextXAlignment = Enum.TextXAlignment.Left
    Lbl.TextTruncate = Enum.TextTruncate.AtEnd
    RegisterText(Lbl, Typography.ItemDesc)

    return {
        SetText = function(txt)
            if Lbl and Lbl.Parent then
                Lbl.Text = txt
            end
        end
    }
end

-- UI Component: Clean Toggle Card
CreateToggle = function(parentScroll, titleText, descText, defaultState, callback)
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.CardBg
    Card.BackgroundTransparency = Config.UITransparency * 0.65
    Card.Size = UDim2.new(1, 0, 0, 62)
    table.insert(TransparentFrames.Cards, Card)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.CardStroke
    CardStroke.Thickness = 1
    CardStroke.Transparency = 0.4
    CardStroke.Parent = Card

    local Title = Instance.new("TextLabel")
    Title.Parent = Card
    Title.BackgroundTransparency = 1
    Title.Position = UDim2.new(0, 12, 0, 7)
    Title.Size = UDim2.new(1, -66, 0, 20)
    Title.Font = Typography.FontBold
    Title.Text = titleText
    Title.TextColor3 = Theme.TextPrimary
    Title.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Title, Typography.ItemTitle)

    local Desc = Instance.new("TextLabel")
    Desc.Parent = Card
    Desc.BackgroundTransparency = 1
    Desc.Position = UDim2.new(0, 12, 0, 28)
    Desc.Size = UDim2.new(1, -66, 0, 28)
    Desc.Font = Typography.FontMedium
    Desc.Text = descText
    Desc.TextColor3 = Theme.TextSecondary
    Desc.TextWrapped = true
    Desc.TextXAlignment = Enum.TextXAlignment.Left
    Desc.TextYAlignment = Enum.TextYAlignment.Top
    RegisterText(Desc, Typography.ItemDesc)

    local SwitchBtn = Instance.new("TextButton")
    SwitchBtn.Parent = Card
    SwitchBtn.BackgroundColor3 = defaultState and Theme.AccentDark or Theme.Sidebar
    SwitchBtn.Position = UDim2.new(1, -50, 0.5, -11)
    SwitchBtn.Size = UDim2.new(0, 40, 0, 22)
    SwitchBtn.AutoButtonColor = false
    SwitchBtn.Text = ""

    local SwitchCorner = Instance.new("UICorner")
    SwitchCorner.CornerRadius = UDim.new(1, 0)
    SwitchCorner.Parent = SwitchBtn

    local SwitchStroke = Instance.new("UIStroke")
    SwitchStroke.Color = defaultState and Theme.AccentLight or Theme.Stroke
    SwitchStroke.Thickness = 1
    SwitchStroke.Transparency = 0.35
    SwitchStroke.Parent = SwitchBtn

    local Circle = Instance.new("Frame")
    Circle.Parent = SwitchBtn
    Circle.BackgroundColor3 = defaultState and Theme.Background or Theme.TextSecondary
    Circle.Position = defaultState and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    Circle.Size = UDim2.new(0, 18, 0, 18)

    local CircleCorner = Instance.new("UICorner")
    CircleCorner.CornerRadius = UDim.new(1, 0)
    CircleCorner.Parent = Circle

    local toggled = defaultState or false
    local function SetState(newState, fireCb)
        toggled = newState == true
        local targetPos = toggled and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
        local targetBg = toggled and Theme.AccentDark or Theme.Sidebar
        local targetCircle = toggled and Theme.Background or Theme.TextSecondary
        local targetStroke = toggled and Theme.AccentLight or Theme.Stroke

        Tween(SwitchBtn, SmoothInfo, {BackgroundColor3 = targetBg})
        Tween(SwitchStroke, SmoothInfo, {Color = targetStroke})
        Tween(Circle, SmoothInfo, {Position = targetPos, BackgroundColor3 = targetCircle})

        if fireCb and callback then
            callback(toggled)
        end
    end

    SwitchBtn.MouseButton1Click:Connect(function()
        SetState(not toggled, true)
    end)

    return {
        Set = function(val) SetState(val, true) end,
        Get = function() return toggled end
    }
end

-- UI Component: Smooth Slider Card
CreateSlider = function(parentScroll, titleText, minVal, maxVal, defaultVal, stepVal, callback)
    local step = stepVal or 1
    local isFloat = step < 1
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.CardBg
    Card.BackgroundTransparency = Config.UITransparency * 0.65
    Card.Size = UDim2.new(1, 0, 0, 58)
    table.insert(TransparentFrames.Cards, Card)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.CardStroke
    CardStroke.Thickness = 1
    CardStroke.Transparency = 0.4
    CardStroke.Parent = Card

    local Title = Instance.new("TextLabel")
    Title.Parent = Card
    Title.BackgroundTransparency = 1
    Title.Position = UDim2.new(0, 12, 0, 7)
    Title.Size = UDim2.new(0.68, 0, 0, 20)
    Title.Font = Typography.FontBold
    Title.Text = titleText
    Title.TextColor3 = Theme.TextPrimary
    Title.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Title, Typography.ItemTitle)

    local ValueLbl = Instance.new("TextLabel")
    ValueLbl.Parent = Card
    ValueLbl.BackgroundTransparency = 1
    ValueLbl.Position = UDim2.new(0.68, 0, 0, 7)
    ValueLbl.Size = UDim2.new(0.32, -12, 0, 20)
    ValueLbl.Font = Typography.FontHeading
    ValueLbl.Text = isFloat and string.format("%.2f", defaultVal) or tostring(defaultVal)
    ValueLbl.TextColor3 = Theme.AccentLight
    ValueLbl.TextXAlignment = Enum.TextXAlignment.Right
    RegisterText(ValueLbl, Typography.ItemTitle)

    local SliderBtn = Instance.new("TextButton")
    SliderBtn.Parent = Card
    SliderBtn.BackgroundColor3 = Theme.Sidebar
    SliderBtn.Position = UDim2.new(0, 12, 0, 36)
    SliderBtn.Size = UDim2.new(1, -24, 0, 8)
    SliderBtn.AutoButtonColor = false
    SliderBtn.Text = ""

    local BarCorner = Instance.new("UICorner")
    BarCorner.CornerRadius = UDim.new(1, 0)
    BarCorner.Parent = SliderBtn

    local startPercent = math.clamp((defaultVal - minVal) / (maxVal - minVal), 0, 1)

    local Fill = Instance.new("Frame")
    Fill.Parent = SliderBtn
    Fill.BackgroundColor3 = Theme.AccentDark
    Fill.Size = UDim2.new(startPercent, 0, 1, 0)

    local FillCorner = Instance.new("UICorner")
    FillCorner.CornerRadius = UDim.new(1, 0)
    FillCorner.Parent = Fill

    local Knob = Instance.new("Frame")
    Knob.Parent = SliderBtn
    Knob.BackgroundColor3 = Theme.AccentLight
    Knob.Position = UDim2.new(startPercent, -7, 0.5, -7)
    Knob.Size = UDim2.new(0, 14, 0, 14)

    local KnobCorner = Instance.new("UICorner")
    KnobCorner.CornerRadius = UDim.new(1, 0)
    KnobCorner.Parent = Knob

    local isSliding = false
    local function SetVisualValue(val)
        local clamped = math.clamp(val, minVal, maxVal)
        local ratio = (clamped - minVal) / (maxVal - minVal)
        ValueLbl.Text = isFloat and string.format("%.2f", clamped) or tostring(clamped)
        Fill.Size = UDim2.new(ratio, 0, 1, 0)
        Knob.Position = UDim2.new(ratio, -7, 0.5, -7)
    end

    local function UpdateFromInput(input)
        local barPos = SliderBtn.AbsolutePosition.X
        local barSize = SliderBtn.AbsoluteSize.X
        if barSize <= 0 then return end
        local ratio = math.clamp((input.Position.X - barPos) / barSize, 0, 1)
        local raw = minVal + (maxVal - minVal) * ratio
        local snapped = minVal + math.floor((raw - minVal) / step + 0.5) * step
        snapped = math.clamp(snapped, minVal, maxVal)
        if isFloat then
            snapped = math.floor(snapped * 100 + 0.5) / 100
        end
        SetVisualValue(snapped)
        if callback then
            callback(snapped)
        end
    end

    TrackConn(SliderBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            isSliding = true
            parentScroll.ScrollingEnabled = false
            UpdateFromInput(input)
        end
    end))

    TrackConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if isSliding then
                isSliding = false
                parentScroll.ScrollingEnabled = true
            end
        end
    end))

    TrackConn(UserInputService.InputChanged:Connect(function(input)
        if isSliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            UpdateFromInput(input)
        end
    end))

    return {
        Set = function(val)
            SetVisualValue(val)
            if callback then callback(val) end
        end
    }
end

-- UI Component: Dual Option Selector
CreateSelector = function(parentScroll, titleText, optionA, optionB, callback)
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.CardBg
    Card.BackgroundTransparency = Config.UITransparency * 0.65
    Card.Size = UDim2.new(1, 0, 0, 64)
    table.insert(TransparentFrames.Cards, Card)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.CardStroke
    CardStroke.Thickness = 1
    CardStroke.Transparency = 0.4
    CardStroke.Parent = Card

    local Title = Instance.new("TextLabel")
    Title.Parent = Card
    Title.BackgroundTransparency = 1
    Title.Position = UDim2.new(0, 12, 0, 6)
    Title.Size = UDim2.new(1, -24, 0, 20)
    Title.Font = Typography.FontBold
    Title.Text = titleText
    Title.TextColor3 = Theme.TextPrimary
    Title.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Title, Typography.ItemTitle)

    local Holder = Instance.new("Frame")
    Holder.Parent = Card
    Holder.BackgroundColor3 = Theme.Sidebar
    Holder.Position = UDim2.new(0, 12, 0, 30)
    Holder.Size = UDim2.new(1, -24, 0, 26)

    local HolderCorner = Instance.new("UICorner")
    HolderCorner.CornerRadius = UDim.new(0, 6)
    HolderCorner.Parent = Holder

    local BtnA = Instance.new("TextButton")
    BtnA.Parent = Holder
    BtnA.BackgroundColor3 = Theme.AccentDark
    BtnA.Size = UDim2.new(0.5, 0, 1, 0)
    BtnA.AutoButtonColor = false
    BtnA.Font = Typography.FontBold
    BtnA.Text = optionA
    BtnA.TextColor3 = Theme.Background
    RegisterText(BtnA, Typography.ControlText)

    local CornerA = Instance.new("UICorner")
    CornerA.CornerRadius = UDim.new(0, 6)
    CornerA.Parent = BtnA

    local BtnB = Instance.new("TextButton")
    BtnB.Parent = Holder
    BtnB.BackgroundColor3 = Theme.Sidebar
    BtnB.Position = UDim2.new(0.5, 0, 0, 0)
    BtnB.Size = UDim2.new(0.5, 0, 1, 0)
    BtnB.AutoButtonColor = false
    BtnB.Font = Typography.FontBold
    BtnB.Text = optionB
    BtnB.TextColor3 = Theme.TextSecondary
    RegisterText(BtnB, Typography.ControlText)

    local CornerB = Instance.new("UICorner")
    CornerB.CornerRadius = UDim.new(0, 6)
    CornerB.Parent = BtnB

    BtnA.MouseButton1Click:Connect(function()
        Tween(BtnA, FastInfo, {BackgroundColor3 = Theme.AccentDark, TextColor3 = Theme.Background})
        Tween(BtnB, FastInfo, {BackgroundColor3 = Theme.Sidebar, TextColor3 = Theme.TextSecondary})
        if callback then callback(optionA) end
    end)

    BtnB.MouseButton1Click:Connect(function()
        Tween(BtnB, FastInfo, {BackgroundColor3 = Theme.AccentDark, TextColor3 = Theme.Background})
        Tween(BtnA, FastInfo, {BackgroundColor3 = Theme.Sidebar, TextColor3 = Theme.TextSecondary})
        if callback then callback(optionB) end
    end)
end

-- UI Component: Color Swatch Palette Selector
CreateColorPalette = function(parentScroll, titleText, presets, callback)
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.CardBg
    Card.BackgroundTransparency = Config.UITransparency * 0.65
    Card.Size = UDim2.new(1, 0, 0, 68)
    table.insert(TransparentFrames.Cards, Card)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.CardStroke
    CardStroke.Thickness = 1
    CardStroke.Transparency = 0.4
    CardStroke.Parent = Card

    local Title = Instance.new("TextLabel")
    Title.Parent = Card
    Title.BackgroundTransparency = 1
    Title.Position = UDim2.new(0, 12, 0, 6)
    Title.Size = UDim2.new(0.65, 0, 0, 20)
    Title.Font = Typography.FontBold
    Title.Text = titleText
    Title.TextColor3 = Theme.TextPrimary
    Title.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Title, Typography.ItemTitle)

    local SelectedLbl = Instance.new("TextLabel")
    SelectedLbl.Parent = Card
    SelectedLbl.BackgroundTransparency = 1
    SelectedLbl.Position = UDim2.new(0.65, 0, 0, 6)
    SelectedLbl.Size = UDim2.new(0.35, -12, 0, 20)
    SelectedLbl.Font = Typography.FontBold
    SelectedLbl.Text = presets[1].Name
    SelectedLbl.TextColor3 = presets[1].Color
    SelectedLbl.TextXAlignment = Enum.TextXAlignment.Right
    RegisterText(SelectedLbl, Typography.ControlText)

    local SwatchRow = Instance.new("Frame")
    SwatchRow.Parent = Card
    SwatchRow.BackgroundTransparency = 1
    SwatchRow.Position = UDim2.new(0, 12, 0, 32)
    SwatchRow.Size = UDim2.new(1, -24, 0, 26)

    local SwatchLayout = Instance.new("UIListLayout")
    SwatchLayout.Parent = SwatchRow
    SwatchLayout.FillDirection = Enum.FillDirection.Horizontal
    SwatchLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
    SwatchLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    SwatchLayout.Padding = UDim.new(0, 6)

    local SwatchStrokes = {}

    for idx, preset in ipairs(presets) do
        local SwatchBtn = Instance.new("TextButton")
        SwatchBtn.Parent = SwatchRow
        SwatchBtn.BackgroundColor3 = preset.Color
        SwatchBtn.Size = UDim2.new(0, 22, 0, 22)
        SwatchBtn.AutoButtonColor = false
        SwatchBtn.Text = ""

        local SwatchCorner = Instance.new("UICorner")
        SwatchCorner.CornerRadius = UDim.new(1, 0)
        SwatchCorner.Parent = SwatchBtn

        local SwatchStroke = Instance.new("UIStroke")
        SwatchStroke.Color = Color3.fromRGB(255, 255, 255)
        SwatchStroke.Thickness = (idx == 1) and 2.2 or 0
        SwatchStroke.Parent = SwatchBtn
        table.insert(SwatchStrokes, SwatchStroke)

        SwatchBtn.MouseButton1Click:Connect(function()
            for _, st in ipairs(SwatchStrokes) do
                st.Thickness = 0
            end
            SwatchStroke.Thickness = 2.2
            SelectedLbl.Text = preset.Name
            SelectedLbl.TextColor3 = preset.Color
            if callback then
                callback(preset.Color)
            end
        end)
    end
end

-- UI Component: Action Button Card
CreateButton = function(parentScroll, titleText, btnLabel, callback)
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.CardBg
    Card.BackgroundTransparency = Config.UITransparency * 0.65
    Card.Size = UDim2.new(1, 0, 0, 48)
    table.insert(TransparentFrames.Cards, Card)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.CardStroke
    CardStroke.Thickness = 1
    CardStroke.Transparency = 0.4
    CardStroke.Parent = Card

    local Title = Instance.new("TextLabel")
    Title.Parent = Card
    Title.BackgroundTransparency = 1
    Title.Position = UDim2.new(0, 12, 0, 0)
    Title.Size = UDim2.new(0.56, 0, 1, 0)
    Title.Font = Typography.FontBold
    Title.Text = titleText
    Title.TextColor3 = Theme.TextPrimary
    Title.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Title, Typography.ItemTitle)

    local ActBtn = Instance.new("TextButton")
    ActBtn.Parent = Card
    ActBtn.BackgroundColor3 = Theme.AccentDark
    ActBtn.Position = UDim2.new(0.58, 0, 0.5, -14)
    ActBtn.Size = UDim2.new(0.42, -12, 0, 28)
    ActBtn.AutoButtonColor = false
    ActBtn.Font = Typography.FontBold
    ActBtn.Text = btnLabel
    ActBtn.TextColor3 = Theme.Background
    RegisterText(ActBtn, Typography.ControlText)

    local BtnCorner = Instance.new("UICorner")
    BtnCorner.CornerRadius = UDim.new(0, 6)
    BtnCorner.Parent = ActBtn

    ActBtn.MouseButton1Click:Connect(function()
        Tween(ActBtn, FastInfo, {BackgroundColor3 = Theme.AccentLight})
        task.delay(0.14, function()
            Tween(ActBtn, FastInfo, {BackgroundColor3 = Theme.AccentDark})
        end)
        if callback then callback(ActBtn) end
    end)

    return {
        SetButtonText = function(txt)
            if ActBtn and ActBtn.Parent then
                ActBtn.Text = txt
            end
        end
    }
end

-- UI Component: Keybind Setter Card
CreateKeybind = function(parentScroll, titleText, descText, defaultKey, callback)
    local Card = Instance.new("Frame")
    Card.Parent = parentScroll
    Card.BackgroundColor3 = Theme.CardBg
    Card.BackgroundTransparency = Config.UITransparency * 0.65
    Card.Size = UDim2.new(1, 0, 0, 56)
    table.insert(TransparentFrames.Cards, Card)

    local CardCorner = Instance.new("UICorner")
    CardCorner.CornerRadius = UDim.new(0, 8)
    CardCorner.Parent = Card

    local CardStroke = Instance.new("UIStroke")
    CardStroke.Color = Theme.CardStroke
    CardStroke.Thickness = 1
    CardStroke.Transparency = 0.4
    CardStroke.Parent = Card

    local Title = Instance.new("TextLabel")
    Title.Parent = Card
    Title.BackgroundTransparency = 1
    Title.Position = UDim2.new(0, 12, 0, 6)
    Title.Size = UDim2.new(0.65, 0, 0, 20)
    Title.Font = Typography.FontBold
    Title.Text = titleText
    Title.TextColor3 = Theme.TextPrimary
    Title.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Title, Typography.ItemTitle)

    local Desc = Instance.new("TextLabel")
    Desc.Parent = Card
    Desc.BackgroundTransparency = 1
    Desc.Position = UDim2.new(0, 12, 0, 27)
    Desc.Size = UDim2.new(0.65, 0, 0, 22)
    Desc.Font = Typography.FontMedium
    Desc.Text = descText
    Desc.TextColor3 = Theme.TextSecondary
    Desc.TextXAlignment = Enum.TextXAlignment.Left
    RegisterText(Desc, Typography.ItemDesc)

    local KeyBtn = Instance.new("TextButton")
    KeyBtn.Parent = Card
    KeyBtn.BackgroundColor3 = Theme.Sidebar
    KeyBtn.Position = UDim2.new(1, -78, 0.5, -14)
    KeyBtn.Size = UDim2.new(0, 66, 0, 28)
    KeyBtn.AutoButtonColor = false
    KeyBtn.Font = Typography.FontHeading
    KeyBtn.Text = defaultKey.Name
    KeyBtn.TextColor3 = Theme.AccentLight
    RegisterText(KeyBtn, Typography.ControlText)

    local KeyCorner = Instance.new("UICorner")
    KeyCorner.CornerRadius = UDim.new(0, 6)
    KeyCorner.Parent = KeyBtn

    local KeyStroke = Instance.new("UIStroke")
    KeyStroke.Color = Theme.Stroke
    KeyStroke.Thickness = 1
    KeyStroke.Parent = KeyBtn

    local listening = false
    KeyBtn.MouseButton1Click:Connect(function()
        listening = true
        KeyBtn.Text = "..."
        Tween(KeyStroke, FastInfo, {Color = Theme.AccentLight})
    end)

    TrackConn(UserInputService.InputBegan:Connect(function(input, gp)
        if listening and not gp and input.UserInputType == Enum.UserInputType.Keyboard then
            listening = false
            KeyBtn.Text = input.KeyCode.Name
            Tween(KeyStroke, FastInfo, {Color = Theme.Stroke})
            if callback then callback(input.KeyCode) end
        end
    end))
end

-- ==========================================
-- BAT MOVES & SKIN DEFINITIONS (VERIFIED SAIMAI DATA)
-- ==========================================
local BatMoveOrder = {
    "BatShortM180",
    "BatShort180",
    "BatShortM90",
    "BatRunAttack",
    "BatRunAttackLong",
    "BatWalkAttack",
    "BatGroundSpot"
}

local BatMoveDefinitions = {
    BatShortM180 = {
        id = "BatShortM180",
        thName = "ไม้ยก -180° (คริสูงสุด)",
        aiming = true, shiftHeld = false, stealth = false,
        spinDir = "M180", boostSpin = true, moveState = "strafing"
    },
    BatShort180 = {
        id = "BatShort180",
        thName = "หมุนขวา 180° (ชิ่งไกล)",
        aiming = true, shiftHeld = false, stealth = false,
        spinDir = "180", boostSpin = true, moveState = "strafing"
    },
    BatShortM90 = {
        id = "BatShortM90",
        thName = "ปิดตัวชุบ -90° (ตัดฮิล)",
        aiming = true, shiftHeld = false, stealth = false,
        spinDir = "M90", boostSpin = true, moveState = "strafing"
    },
    BatRunAttack = {
        id = "BatRunAttack",
        thName = "ไม้คลาสสิค (พุ่งฟาดไว)",
        aiming = false, shiftHeld = true, stealth = false,
        spinDir = "", boostSpin = false, moveState = "running"
    },
    BatRunAttackLong = {
        id = "BatRunAttackLong",
        thName = "วิ่งไม้คลาสสิค (ชาร์จไกล)",
        aiming = false, shiftHeld = true, stealth = false,
        spinDir = "", boostSpin = false, moveState = "running"
    },
    BatWalkAttack = {
        id = "BatWalkAttack",
        thName = "เดินฟาดตรง (ปกติ)",
        aiming = false, shiftHeld = false, stealth = false,
        spinDir = "", boostSpin = false, moveState = "walking"
    },
    BatGroundSpot = {
        id = "BatGroundSpot",
        thName = "ฟาดซ้ำบนพื้น (ปิดคนล้ม)",
        aiming = false, shiftHeld = false, stealth = true,
        spinDir = "", boostSpin = false, moveState = "still"
    }
}

local BatMovesWithoutCrit = {
    BatLow = true,
    BatCounterL = true,
    BatCounterR = true,
    BatAntiAs = true,
    BatCounterHitL = true,
    BatCounterHitR = true
}

local BatSkinOrder = {"default", "firered", "purple", "y2k", "chicken", "stlsaimai", "shadowchain", "hakuro"}

local BatSkinCatalog = {
    default = {
        id = "default", name = "ปกติ (Default)", templateName = "SaimaiTown_Poolcue",
        scale = 1, hitFx = nil, accent = Color3.fromRGB(190, 150, 255)
    },
    firered = {
        id = "firered", name = "Firered (ไฟแดงโซ่เงิน)", templateName = "Firered_Poolcue",
        scale = 1.4, center = Vector3.new(0.00001, 0.73314, 0.00335),
        posOffset = Vector3.zero, rotOffsetDeg = Vector3.zero,
        hitFx = "firered", accent = Color3.fromRGB(255, 60, 60)
    },
    purple = {
        id = "purple", name = "Purple (ไฟม่วงโซ่เงิน)", templateName = "Purple_Poolcue",
        scale = 1.4, center = Vector3.new(0.00001, 0.73314, 0.00335),
        posOffset = Vector3.zero, rotOffsetDeg = Vector3.zero,
        hitFx = "purple", accent = Color3.fromRGB(170, 70, 255)
    },
    y2k = {
        id = "y2k", name = "Y2K Set (หัวใจ + เสียง)", templateName = "DzY2k_Poolcue",
        scale = 1.357, center = Vector3.new(-0.01203, 0.62192, -0.00116),
        posOffset = Vector3.zero, rotOffsetDeg = Vector3.zero,
        hitFx = "fm_y2k", accent = Color3.fromRGB(255, 24, 126)
    },
    chicken = {
        id = "chicken", name = "Rubber Chicken (ไก่ยาง)", templateName = "RubberChicken_Poolcue",
        scale = 1.325, center = Vector3.new(0.02024, 0.6934, -0.00427),
        posOffset = Vector3.zero, rotOffsetDeg = Vector3.new(0, 240, 0),
        hitFx = "fm_chicken", accent = Color3.fromRGB(255, 214, 40)
    },
    stlsaimai = {
        id = "stlsaimai", name = "Saimai Town (ชมพูฟ้า)", templateName = "StlSaimai_Poolcue",
        scale = 1.35, center = Vector3.new(-0.07221, 0.64926, -0.03127),
        posOffset = Vector3.zero, rotOffsetDeg = Vector3.zero,
        hitFx = "fm_stlsaimai", accent = Color3.fromRGB(255, 120, 210)
    },
    shadowchain = {
        id = "shadowchain", name = "Shadow Chain (โซ่ต้องสาป)", templateName = "ShadowChain_Poolcue",
        scale = 1, center = Vector3.new(0, 0.964, 0),
        posOffset = Vector3.zero, rotOffsetDeg = Vector3.zero,
        hitFx = "fm_cursedchain", accent = Color3.fromRGB(140, 90, 255)
    },
    hakuro = {
        id = "hakuro", name = "Hakuro (เขี้ยวหมาป่าขาว)", templateName = "Hakuro_Poolcue",
        scale = 1, center = Vector3.new(0, -0.012, 1.1153),
        posOffset = Vector3.new(-0.02, -0.076, 0.214), rotOffsetDeg = Vector3.new(-90, 0, 180),
        hitFx = "hk_hakuro", accent = Color3.fromRGB(190, 215, 255)
    }
}

end

-- Shared Cross-Block References
local CritStatusBanner, ToggleStiffHead
local ApplyEquippedBatSkin, SyncStanceToServer, SetAntiAdminEnabled, SetStreamerModeEnabled
local TriggerBatKillFxOnTarget


-- Build All 6 Category Tabs
do
local TabCrit = CreateCategoryTab("ไม้คริ & ดูดหัว", 1, "ไม้คริหัว 100% (Saimai Protocol)", "ดูดหัว ท่าไม้ & สู้โปร")
local TabDef = CreateCategoryTab("หัวแข็ง & ป้องกัน", 2, "หัวแข็ง กันสตั๊น & หลบ", "ปั๊มยา ใส่เกราะ & ทีม")
local TabEsp = CreateCategoryTab("มองทะลุ (ESP)", 3, "ระบบกรอบและเส้น ESP", "ปรับแต่งสีและข้อมูล ESP")
local TabMove = CreateCategoryTab("การเคลื่อนไหว", 4, "วิ่งไว & สไลด์ไว", "ทะลุกำแพง & โหมดบิน")
local TabSkin = CreateCategoryTab("สกินไม้ & ลดแลค", 5, "เสกสกินไม้พลู & เอฟเฟกต์", "ลดแลคและบูสต์ FPS")
local TabSetting = CreateCategoryTab("ตั้งค่า & ป้องกัน", 6, "กันแอดมิน & โหมดสตรีมเมอร์", "ปรับแต่งเมนูและเครดิต")

-- ==========================================
-- TAB 1: ไม้คริ & ดูดหัว (BAT 100% HEAD CRIT & MAGNET)
-- ==========================================
CritStatusBanner = CreateStatusBanner(TabCrit.Left, "สถานะ: พร้อมคริหัว 100% (Protocol ตรงแมพ)")

CreateToggle(TabCrit.Left, "เปิดใช้งานระบบไม้คริ (Active)", "เปิดระบบดัก CombatRemote และส่งคริหัวอัตโนมัติ", Config.CritInject, function(state)
    Config.CritInject = state
end)
CreateToggle(TabCrit.Left, "ไม้คริหัว 100% (Bat Head Crit)", "ส่ง batHeadCrit เข้าหัวเป้าหมายทุกครั้งที่ฟาดโดน", Config.BatHeadCrit, function(state)
    Config.BatHeadCrit = state
end)
CreateSlider(TabCrit.Left, "ระยะคริหัว (Crit Hitbox)", 1.0, 5.8, Config.HeadCritRange, 0.2, function(val)
    Config.HeadCritRange = val
end)
CreateSlider(TabCrit.Left, "โอกาสติดคริ (%)", 0, 100, Config.CritChance, 5, function(val)
    Config.CritChance = val
end)
CreateSelector(TabCrit.Left, "โหมดการทำงานคริ", "ตลอดเวลา", "เฉพาะกดค้าง", function(opt)
    Config.CritMode = opt
end)
CreateKeybind(TabCrit.Left, "ปุ่มกดค้างคริ (PC)", "ใช้เมื่อเลือกโหมด 'เฉพาะกดค้าง'", Config.CritHoldKey, function(key)
    Config.CritHoldKey = key
end)
CreateToggle(TabCrit.Left, "กดค้างตอนนี้ (ปุ่มแตะมือถือ)", "เปิดค้างไว้สำหรับมือถือในโหมดเฉพาะกดค้าง", Config.CritTouchActive, function(state)
    Config.CritTouchActive = state
end)

CreateToggle(TabCrit.Right, "ดูดหัวเป้าหมาย (Bat Head Magnet)", "ดึงเข้าหัวศัตรูเฉพาะตอนออกไม้ (หยุดที่ 2.95m ไม่ส่าย)", Config.BatHeadMagnet, function(state)
    Config.BatHeadMagnet = state
end)
CreateToggle(TabCrit.Right, "ล็อคกล้องหัว (Head Camera Lock)", "หันกล้องติดตามศีรษะเป้าหมายตอนถือไม้ (เช็คเพื่อน/ทีม)", Config.HeadCamLock, function(state)
    Config.HeadCamLock = state
end)
CreateToggle(TabCrit.Right, "คลิกออกท่าหมุน (Bat Spin-Boost)", "ออกท่าไม้ที่ตั้งไว้พร้อมพุ่งดูดเป้าหมายอัตโนมัติ", Config.BatSpinBoost, function(state)
    Config.BatSpinBoost = state
end)

local moveIndex = 1
local MoveSelectBtn = CreateButton(TabCrit.Right, "ท่าไม้หลักที่เลือก", "ไม้ยก -180°", function(btn)
    moveIndex = (moveIndex % #BatMoveOrder) + 1
    local moveId = BatMoveOrder[moveIndex]
    Config.BatSelectedMove = moveId
    local shortName = string.gsub(BatMoveDefinitions[moveId].thName, " %b()", "")
    btn.Text = shortName
end)

CreateSelector(TabCrit.Right, "โหมดออกท่าไม้", "ท่าเดียว", "วนคิว Macro", function(opt)
    Config.BatMoveMode = opt
end)
CreateToggle(TabCrit.Right, "ปิดตัวชุบอัตโนมัติ (-90°)", "พบคนปั๊มยาหรือชุบเพื่อน บังคับฟาด -90° ตัดทันที", Config.BatAntiHealM90, function(state)
    Config.BatAntiHealM90 = state
end)
CreateToggle(TabCrit.Right, "รีตัวไวหลังตี (Fast Recovery)", "ลดเวลาหน่วงหลังฟาดไม้ ขยับหรือหลบต่อได้เร็วขึ้น", Config.BatFastRecovery, function(state)
    Config.BatFastRecovery = state
end)
CreateToggle(TabCrit.Right, "ไม้เบิ้ลเป้าหมายถัดไป (Double Swing)", "ตีโดนหรือน็อคแล้วพุ่งชิ่งใส่เป้าถัดไปในระยะอัตโนมัติ", Config.MultiTargetRetarget, function(state)
    Config.MultiTargetRetarget = state
end)
CreateToggle(TabCrit.Right, "สู้ตามจังหวะอัตโนมัติ (Smart Combat)", "อ่านระยะและเลือดศัตรูแล้วเลือกออกท่าฟาดให้เอง", Config.SmartCombat, function(state)
    Config.SmartCombat = state
end)

-- ==========================================
-- TAB 2: หัวแข็ง & ป้องกัน (DEFENSE & AUTO-SURVIVAL)
-- ==========================================
ToggleStiffHead = CreateToggle(TabDef.Left, "หัวแข็ง (Anti Head-Crit)", "รีท่าป้องกัน aiming = true รับไหล่ (-10) ไม่ตายทีเดียว", Config.StiffHead, function(state)
    Config.StiffHead = state
    if SyncStanceToServer then SyncStanceToServer(state) end
end)
CreateToggle(TabDef.Left, "เบี่ยงไหล่หลบอัตโนมัติ (Shoulder Turn)", "หันไหล่หลบเฉพาะจังหวะศัตรูง้างไม้ใกล้ๆ (ไม่ส่ายตอนเดิน)", Config.AutoShoulderTurn, function(state)
    Config.AutoShoulderTurn = state
end)
CreateKeybind(TabDef.Left, "คีย์ลัดเปิด/ปิด หัวแข็ง", "กดปุ่มนี้เพื่อเปิดหรือปิดหัวแข็งทันที", Config.StiffToggleKey, function(key)
    Config.StiffToggleKey = key
end)
CreateToggle(TabDef.Left, "กันสตั๊น & โดนตีเดินต่อได้ (Anti Stun)", "ตัดอนิเมชั่น Dmg*/Stagger* และส่ง stunRecover ทันที", Config.NoHitEffect, function(state)
    Config.NoHitEffect = state
end)
CreateToggle(TabDef.Left, "หลบอัตโนมัติ (Auto Dodge)", "อ่านทิศไม้ศัตรูแล้วกดหลบออกด้านข้างให้อัตโนมัติ", Config.AutoDodge, function(state)
    Config.AutoDodge = state
    if not state and CombatRemote then
        pcall(function() CombatRemote:FireServer("dodgeHold", {active = false, side = "C"}) end)
    end
end)
CreateToggle(TabDef.Left, "สเตมิน่าไม่ลด (Infinite Stamina)", "วิ่งและหลบได้ต่อเนื่องไม่มีหมดหลอด", Config.InfStamina, function(state)
    Config.InfStamina = state
    pcall(function() LocalPlayer:SetAttribute("SaimaiInfStamina", state) end)
end)
CreateToggle(TabDef.Left, "กันจอแดง / จอเบลอ / จอสั่น", "ปิดแสงสีแดง เบลอ และกล้องสั่นตอนรับดาเมจ", Config.NoScreenFlash, function(state)
    Config.NoScreenFlash = state
end)

CreateToggle(TabDef.Right, "ปั๊มยาอัตโนมัติ (Auto Heal)", "กดใช้ยาให้อัตโนมัติเมื่อเลือดต่ำกว่าเกณฑ์ที่ตั้งไว้", Config.AutoHeal, function(state)
    Config.AutoHeal = state
end)
CreateSlider(TabDef.Right, "เกณฑ์เลือดปั๊มยา (%)", 10, 95, Config.AutoHealThreshold, 5, function(val)
    Config.AutoHealThreshold = val
end)
CreateToggle(TabDef.Right, "ใส่เกราะอัตโนมัติ (Auto Armor)", "กดใช้เกราะให้อัตโนมัติเมื่อเกราะต่ำกว่าเกณฑ์ที่ตั้งไว้", Config.AutoArmor, function(state)
    Config.AutoArmor = state
end)
CreateSlider(TabDef.Right, "เกณฑ์เกราะใส่เกราะ (%)", 10, 95, Config.AutoArmorThreshold, 5, function(val)
    Config.AutoArmorThreshold = val
end)
CreateToggle(TabDef.Right, "ตัดอนิเมชั่นปั๊มยา & ใส่เกราะ", "ยกเลิกท่านั่งฮิล/ใส่เกราะ เดินสู้ต่อได้ทันที", Config.NoHealArmorAnim, function(state)
    Config.NoHealArmorAnim = state
end)
CreateToggle(TabDef.Right, "กันล็อคเพื่อนใน Roblox (Ignore Friends)", "ไม่ล็อคเป้า ดูดหัว หรือคริใส่เพื่อนในรายชื่อ Roblox", Config.IgnoreFriends, function(state)
    Config.IgnoreFriends = state
end)
CreateToggle(TabDef.Right, "รองรับบอทและหุ่นซ้อม", "เปิดให้ระบบไม้คริทำงานกับ SaimaiDummies / Bots", Config.TargetDummies, function(state)
    Config.TargetDummies = state
end)
CreateButton(TabDef.Right, "วาร์ปไปโซนฝึกซ้อม (Brawl Zone)", "วาร์ปทันที", function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local brawl = Workspace:FindFirstChild("Zone_BrawlZone")
    if hrp and brawl then
        hrp.CFrame = brawl:GetPivot() + Vector3.new(0, 5, 0)
    end
end)

-- ==========================================
-- TAB 3: มองทะลุ (ESP SYSTEM)
-- ==========================================
CreateToggle(TabEsp.Left, "เปิด/ปิด มองทะลุทั้งหมด", "สวิตช์หลักสำหรับทำงานระบบ ESP ใน Saimai Town", Config.ESPMaster, function(state)
    Config.ESPMaster = state
end)
CreateToggle(TabEsp.Left, "แสดงกรอบผู้เล่น (Box ESP)", "แสดงกรอบสี่เหลี่ยมรอบตัวผู้เล่นแบบเรียลไทม์", Config.ESPBox, function(state)
    Config.ESPBox = state
end)
CreateSelector(TabEsp.Left, "รูปแบบกรอบ ESP", "กรอบเต็ม", "กรอบมุม", function(opt)
    Config.ESPBoxStyle = opt
end)
CreateToggle(TabEsp.Left, "พื้นหลังโปร่งใสในกรอบ", "เติมสีพื้นหลังจางๆ ด้านในกรอบสี่เหลี่ยม", Config.ESPBoxFill, function(state)
    Config.ESPBoxFill = state
end)
CreateToggle(TabEsp.Left, "เส้นชี้ตำแหน่ง (Tracer)", "ลากเส้นชี้ตำแหน่งจากหน้าจอไปยังผู้เล่น", Config.ESPTracer, function(state)
    Config.ESPTracer = state
end)
CreateSelector(TabEsp.Left, "จุดเริ่มต้นเส้น Tracer", "ล่างจอ", "กลางจอ", function(opt)
    Config.ESPTracerOrigin = opt
end)
CreateToggle(TabEsp.Left, "จุดเล็งศีรษะ (Head Dot)", "แสดงวงกลมชี้ตำแหน่งศีรษะของเป้าหมาย", Config.ESPHeadDot, function(state)
    Config.ESPHeadDot = state
end)
CreateToggle(TabEsp.Left, "ไฮไลท์ทะลุกำแพง (Chams)", "เรืองแสงตัวละครทะลุกำแพงและสิ่งกีดขวาง", Config.ESPChams, function(state)
    Config.ESPChams = state
end)

CreateColorPalette(TabEsp.Right, "เลือกสี ESP (กรอบ/เส้น/ไฮไลท์)", ESPColorPresets, function(selectedColor)
    Config.ESPColor = selectedColor
end)
CreateToggle(TabEsp.Right, "โหมดสีรุ้ง (Rainbow ESP)", "ไล่เฉดสี RGB อัตโนมัติทั้งกรอบ เส้น และไฮไลท์", Config.ESPRainbow, function(state)
    Config.ESPRainbow = state
end)
CreateSlider(TabEsp.Right, "ความหนากรอบและเส้น", 1, 5, Config.ESPThickness, 1, function(val)
    Config.ESPThickness = val
end)
CreateToggle(TabEsp.Right, "แสดงชื่อและระยะห่าง", "แสดงชื่อผู้เล่นและระยะเมตรเหนือศีรษะ", Config.ESPNameDist, function(state)
    Config.ESPNameDist = state
end)
CreateToggle(TabEsp.Right, "แสดงอาวุธที่ถืออยู่", "แสดงอาวุธที่เป้าหมายถืออยู่ (ไม้พลู / ปากฉลาม)", Config.ESPWeapon, function(state)
    Config.ESPWeapon = state
end)
CreateToggle(TabEsp.Right, "แสดงหลอดเลือดและตัวเลข", "แสดงแถบพลังชีวิตและเปอร์เซ็นต์เลือดข้างกรอบ", Config.ESPHealth, function(state)
    Config.ESPHealth = state
end)
CreateToggle(TabEsp.Right, "มองบอท & หุ่นซ้อม", "แสดงไฮไลท์ SaimaiBots และ SaimaiDummies", Config.ESPBotsDummies, function(state)
    Config.ESPBotsDummies = state
end)
CreateToggle(TabEsp.Right, "มองของดรอปในแมพ", "แสดงไฮไลท์ไอเทมใน SaimaiDroppedLoot", Config.ESPLoot, function(state)
    Config.ESPLoot = state
end)
CreateSlider(TabEsp.Right, "ระยะมองทะลุสูงสุด (เมตร)", 100, 3000, Config.ESPMaxDist, 50, function(val)
    Config.ESPMaxDist = val
end)

-- ==========================================
-- TAB 4: การเคลื่อนไหว (MOVEMENT)
-- ==========================================
CreateToggle(TabMove.Left, "วิ่งไวพิเศษ (Speed Boost)", "เพิ่มความเร็วการเดินและวิ่งของตัวละคร", Config.SpeedBoost, function(state)
    Config.SpeedBoost = state
    if not state then
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end
end)
CreateSlider(TabMove.Left, "ระดับความเร็ววิ่ง", 16, 120, Config.WalkSpeed, 1, function(val)
    Config.WalkSpeed = val
end)
CreateToggle(TabMove.Left, "สไลด์ไวพิเศษ (Fast Slide)", "เพิ่มความเร็วพุ่งตัวเวลาสไลด์หรือก้มตัว (C / Ctrl)", Config.FastSlide, function(state)
    Config.FastSlide = state
end)
CreateSlider(TabMove.Left, "ความเร็วการสไลด์", 30, 150, Config.SlideSpeed, 1, function(val)
    Config.SlideSpeed = val
end)

CreateToggle(TabMove.Right, "เดินทะลุกำแพง (Noclip)", "เดินทะลุสิ่งกีดขวาง กำแพง และรั้วได้ทั้งหมด", Config.Noclip, function(state)
    Config.Noclip = state
end)
CreateToggle(TabMove.Right, "โหมดบินอิสระ (Fly)", "บินกลางอากาศตามทิศทางกล้องทั้งมือถือและคอม", Config.FlyMode, function(state)
    Config.FlyMode = state
end)
CreateSlider(TabMove.Right, "ความเร็วการบิน", 15, 150, Config.FlySpeed, 1, function(val)
    Config.FlySpeed = val
end)
CreateToggle(TabMove.Right, "กระโดดสูงพิเศษ", "ปรับความสูงในการกระโดดได้ตามต้องการ", Config.HighJump, function(state)
    Config.HighJump = state
    if not state then
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.JumpPower = 50 end
    end
end)
CreateSlider(TabMove.Right, "ระดับความสูงกระโดด", 50, 200, Config.JumpPower, 1, function(val)
    Config.JumpPower = val
end)
CreateToggle(TabMove.Right, "กระโดดไม่จำกัด (Inf Jump)", "กระโดดกลางอากาศได้ต่อเนื่องไม่จำกัดครั้ง", Config.InfiniteJump, function(state)
    Config.InfiniteJump = state
end)

-- ==========================================
-- TAB 5: สกินไม้ & ลดแลค (BAT SKINS & FPS)
-- ==========================================
local ToggleSkinSpawner = CreateToggle(TabSkin.Left, "เสกสกินไม้พลู (Client Skin Spawner)", "เปลี่ยนโมเดลไม้พลู + ออร่า + เอฟเฟกต์ตอนตีตายบนจอเรา", Config.ClientSkinEnabled, function(state)
    Config.ClientSkinEnabled = state
    if ApplyEquippedBatSkin then ApplyEquippedBatSkin() end
end)

local skinIndex = 1
CreateButton(TabSkin.Left, "เปลี่ยนสกินไม้พลู", "ปกติ (Default)", function(btn)
    skinIndex = (skinIndex % #BatSkinOrder) + 1
    local skinId = BatSkinOrder[skinIndex]
    Config.ClientBatSkin = skinId
    Config.ClientSkinEnabled = (skinId ~= "default")
    ToggleSkinSpawner.Set(Config.ClientSkinEnabled)
    local shortSkin = string.gsub(BatSkinCatalog[skinId].name, " %b()", "")
    btn.Text = shortSkin
    if ApplyEquippedBatSkin then ApplyEquippedBatSkin() end
end)

CreateToggle(TabSkin.Left, "ไม้เรืองแสงนีออน (Neon Bat)", "เปลี่ยนวัสดุไม้ที่ถือเป็นนีออนตามสี ESP", Config.NeonWeapon, function(state)
    Config.NeonWeapon = state
end)
CreateToggle(TabSkin.Left, "ออร่าเรืองแสงรอบตัว", "สร้างวงแสงนีออนและประกายรอบตัวละคร", Config.CharacterAura, function(state)
    Config.CharacterAura = state
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        local existingLight = hrp:FindFirstChild("ProScriptAuraLight")
        local existingSpark = hrp:FindFirstChild("ProScriptAuraSpark")
        if state then
            if not existingLight then
                local light = Instance.new("PointLight")
                light.Name = "ProScriptAuraLight"
                light.Color = Config.ESPColor
                light.Brightness = 3.5
                light.Range = 16
                light.Parent = hrp
            end
            if not existingSpark then
                local spark = Instance.new("Sparkles")
                spark.Name = "ProScriptAuraSpark"
                spark.SparkleColor = Config.ESPColor
                spark.Parent = hrp
            end
        else
            if existingLight then existingLight:Destroy() end
            if existingSpark then existingSpark:Destroy() end
        end
    end
end)

CreateToggle(TabSkin.Right, "ลดเอฟเฟกต์ (ลดแลค)", "ปิดอนุภาค ควัน และเอฟเฟกต์ในแมพเพื่อเพิ่มความลื่น", Config.ReduceEffects, function(state)
    Config.ReduceEffects = state
    if state then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("ParticleEmitter") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles")) and obj.Name ~= "ProScriptAuraSpark" and not string.find(obj.Name, "Client") then
                obj.Enabled = false
            end
        end
    end
end)
CreateToggle(TabSkin.Right, "ลดกราฟิกพื้นผิว", "ปรับวัสดุแมพให้เรียบเนียนและปิดเงาเพื่อลดภาระเครื่อง", Config.LowGraphics, function(state)
    Config.LowGraphics = state
    if state then
        Lighting.GlobalShadows = false
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") and not (LocalPlayer.Character and obj:IsDescendantOf(LocalPlayer.Character)) then
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
            elseif obj:IsA("Decal") or obj:IsA("Texture") then
                obj.Transparency = 1
            end
        end
    else
        Lighting.GlobalShadows = true
    end
end)
CreateToggle(TabSkin.Right, "บูสต์ FPS สูงสุด", "ปิดเอฟเฟกต์แสงโพสต์โปรเซสซิ่งที่ไม่จำเป็น", Config.FPSBoost, function(state)
    Config.FPSBoost = state
    if state then
        for _, effect in ipairs(Lighting:GetChildren()) do
            if effect:IsA("PostEffect") and effect.Name ~= "ProScriptBlur" and effect.Name ~= "SaimaiMenuBlur" then
                effect.Enabled = false
            end
        end
    end
end)

-- ==========================================
-- TAB 6: ตั้งค่า & ป้องกัน (SECURITY & UI SETTINGS)
-- ==========================================
CreateToggle(TabSetting.Left, "กันโดนจับ Flag (Anti ClientGuard)", "บล็อกรายงาน SaimaiIntegrityPulse('flag') โดยคง heartbeat ไว้", Config.BlockGuardFlags, function(state)
    Config.BlockGuardFlags = state
end)
CreateToggle(TabSetting.Left, "กันแอดมินเข้าห้อง (Anti-Admin)", "ออกห้องอัตโนมัติทันทีหากมีทีมงานหรือยศ >= 254 เข้ามา", Config.AntiAdminLeave, function(state)
    Config.AntiAdminLeave = state
    if SetAntiAdminEnabled then SetAntiAdminEnabled(state) end
end)
CreateToggle(TabSetting.Left, "โหมดสตรีมเมอร์ (Streamer Mode)", "ซ่อนชื่อ ไอดี เลขห้อง เวลา (99:99) วันที่ (99/99/99) และรูปโปรไฟล์", Config.StreamerMode, function(state)
    Config.StreamerMode = state
    if SetStreamerModeEnabled then SetStreamerModeEnabled(state) end
end)
CreateToggle(TabSetting.Left, "ป้องกันหลุดเมื่ออยู่นิ่ง (Anti-AFK)", "ขยับสถานะจำลองอัตโนมัติไม่ให้โดนเตะออกจากห้อง", Config.AntiAFK, function(state)
    Config.AntiAFK = state
end)

CreateSlider(TabSetting.Right, "ขนาดตัวอักษร (%)", 90, 125, Config.UIFontScale, 1, function(val)
    ApplyFontScale(val)
end)
CreateSlider(TabSetting.Right, "ความโปร่งใสพื้นหลัง (%)", 0, 80, 4, 1, function(val)
    ApplyTransparency(val / 100)
end)
CreateToggle(TabSetting.Right, "เบลอฉากหลังขณะเปิดเมนู", "เปิดเอฟเฟกต์เบลอภาพพื้นหลังเพื่อความสมูทสบายตา", Config.UIBlur, function(state)
    Config.UIBlur = state
    BlurEffect.Enabled = state and isWindowOpen and not isMinimized
    if BlurEffect.Enabled then
        Tween(BlurEffect, SmoothInfo, {Size = 12})
    end
end)
CreateToggle(TabSetting.Right, "โหมดธีมสีซอฟต์สบายตา", "ปรับสีพื้นหลังเมนูให้สว่างและนุ่มนวลขึ้น", Config.LightSoftTheme, function(state)
    Config.LightSoftTheme = state
    if state then
        Theme.Background = Color3.fromRGB(22, 32, 26)
        Theme.Sidebar = Color3.fromRGB(27, 40, 33)
        Theme.ColumnBg = Color3.fromRGB(31, 46, 37)
        Theme.CardBg = Color3.fromRGB(38, 56, 46)
    else
        Theme.Background = Color3.fromRGB(13, 18, 15)
        Theme.Sidebar = Color3.fromRGB(17, 24, 20)
        Theme.ColumnBg = Color3.fromRGB(20, 29, 24)
        Theme.CardBg = Color3.fromRGB(26, 38, 31)
    end
    Tween(MainFrame, SmoothInfo, {BackgroundColor3 = Theme.Background})
    Tween(OpenButton, SmoothInfo, {BackgroundColor3 = Theme.Background})
    for _, f in ipairs(TransparentFrames.Sub) do
        Tween(f, SmoothInfo, {BackgroundColor3 = Theme.Sidebar})
    end
    for _, c in ipairs(TransparentFrames.Cards) do
        if c ~= AllTabs[1].Button then
            Tween(c, SmoothInfo, {BackgroundColor3 = Theme.CardBg})
        end
    end
end)
CreateButton(TabSetting.Right, "ดิสคอร์ดกลุ่มพูดคุย", "คัดลอกลิงก์", function(btn)
    pcall(function()
        if setclipboard then
            setclipboard("https://discord.gg/gZpkSgmR8")
            btn.Text = "คัดลอกแล้ว!"
            task.wait(1.5)
            btn.Text = "คัดลอกลิงก์"
        end
    end)
end)
CreateButton(TabSetting.Right, "รีเซ็ตตำแหน่งปุ่มเปิด/ปิด", "ซ้ายบนกลางๆ", function()
    Tween(OpenButton, SmoothInfo, {Position = DefaultOpenBtnPos})
end)
CreateButton(TabSetting.Right, "คืนค่าขนาดหน้าต่าง", "ขนาดมาตรฐาน", function()
    Tween(MainFrame, SmoothInfo, {Size = UDim2.new(0, DefaultW, 0, DefaultH)})
    savedSize = UDim2.new(0, DefaultW, 0, DefaultH)
end)
CreateButton(TabSetting.Right, "ปิดสคริปต์ถาวร", "ลบเมนู", function()
    if _G.ProScriptSaimaiCleanup then
        pcall(_G.ProScriptSaimaiCleanup)
    end
    if BlurEffect then BlurEffect:Destroy() end
    ScreenGui:Destroy()
end)

-- Activate First Tab by Default
AllTabs[1].Page.Visible = true
AllTabs[1].Button.BackgroundColor3 = Theme.AccentDark
AllTabs[1].Label.TextColor3 = Theme.Background
AllTabs[1].Pill.BackgroundColor3 = Theme.Background
AllTabs[1].Pill.Size = UDim2.new(0, 4, 0, 22)

-- Resize Handle Interaction
local isResizing = false
local resizeInput = nil
local resizeStart = nil
local initialSize = nil

TrackConn(ResizeHandle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isResizing = true
        resizeStart = input.Position
        initialSize = MainFrame.Size

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                isResizing = false
            end
        end)
    end
end))

TrackConn(ResizeHandle.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        resizeInput = input
    end
end))

TrackConn(UserInputService.InputChanged:Connect(function(input)
    if input == resizeInput and isResizing and not isMinimized then
        local delta = input.Position - resizeStart
        local scaleDiv = MainScale.Scale > 0 and MainScale.Scale or 1
        local newW = math.clamp(initialSize.X.Offset + (delta.X / scaleDiv), MinW, MaxW)
        local newH = math.clamp(initialSize.Y.Offset + (delta.Y / scaleDiv), MinH, MaxH)
        MainFrame.Size = UDim2.new(0, newW, 0, newH)
        savedSize = MainFrame.Size
    end
end))

end

-- ==========================================
-- SAIMAI TOWN COMBAT PROTOCOL ENGINE
-- ==========================================
local MaxTargetScanRange = 22
local CamLockMaxRange = 26
local CurrentSwingNonce = nil
local SwingCounter = 0
local DodgeCounter = 0
local LastDodgeTime = 0
local TurnParityCount = 0
local RecentEnemyActions = setmetatable({}, {__mode = "k"})
local LastStanceSyncTime = 0
local ShoulderGuardState = nil
local SavedHumRef = nil
local SavedAutoRotate = nil
local BatMagnetState = nil
local CamLockTarget = nil
local CamLockLookVec = nil
local RetargetState = nil
local ActiveSwingCritState = nil
local SwingCritCache = {}
local SwingCritKeys = {}
local FriendCache = {}
local FriendChecking = {}
local MovementStateCache = {moving = false, stealth = false, locoMode = "still", updatedAt = 0}
local MacroStepIndex = 1
local LastStunRecoverTime = 0
local LastHealTime = 0
local LastArmorTime = 0
local LastSmartBatTime = 0
local LastAutoSwingTime = 0

local function GetMyCharacter()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not hrp then return nil end
    return char, hum, hrp
end

local function GetStamina(char)
    local st = LocalPlayer and tonumber(LocalPlayer:GetAttribute("Stamina"))
    if st ~= nil then return st end
    return char and tonumber(char:GetAttribute("SaimaiStamina")) or 100
end

local function IsAirborne(hum, hrp)
    if not hum then return false end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall or hum.Jump then
        return true
    end
    if hrp and hum.FloorMaterial == Enum.Material.Air and math.abs(hrp.AssemblyLinearVelocity.Y) > 2.5 then
        return true
    end
    return false
end

local function Get5v5Info(plr, char)
    local matchId = plr and plr:GetAttribute("Saimai5v5MatchId")
    if (matchId == nil or matchId == "") and char then
        matchId = char:GetAttribute("Saimai5v5MatchId")
    end
    local teamId = plr and plr:GetAttribute("Saimai5v5Team")
    if (teamId == nil or teamId == "") and char then
        teamId = char:GetAttribute("Saimai5v5Team")
    end
    return matchId, teamId
end

local function CacheFriendStatus(plr)
    if not plr or plr == LocalPlayer then return end
    local uid = plr.UserId
    if not uid or FriendCache[uid] ~= nil or FriendChecking[uid] then return end
    FriendChecking[uid] = true
    task.spawn(function()
        local ok, res = pcall(function() return LocalPlayer:IsFriendsWith(uid) end)
        FriendChecking[uid] = nil
        if ok then
            FriendCache[uid] = (res == true)
        end
    end)
end

for _, p in ipairs(Players:GetPlayers()) do
    CacheFriendStatus(p)
end
TrackConn(Players.PlayerAdded:Connect(CacheFriendStatus))

local function IsTargetInvulnerable(target)
    if not target or not target.Parent then return true end
    if target:GetAttribute("SaimaiInvisible") == true
        or target:GetAttribute("SaimaiSpawnProtected") == true
        or target:GetAttribute("Saimai5v5Safe") == true
        or target:GetAttribute("SaimaiRelaxSafe") == true
        or target:GetAttribute("SaimaiDead") == true
        or target:GetAttribute("SaimaiGod") == true then
        return true
    end
    local plr = Players:GetPlayerFromCharacter(target)
    if plr then
        if plr:GetAttribute("Saimai5v5Safe") == true
            or plr:GetAttribute("SaimaiRelaxSafe") == true
            or plr:GetAttribute("SaimaiInLobby") == true
            or plr:GetAttribute("SaimaiDead") == true
            or plr:GetAttribute("SaimaiGod") == true then
            return true
        end
        if LocalPlayer:GetAttribute("Saimai5v5InMatch") == true then
            local myMatch = Get5v5Info(LocalPlayer, LocalPlayer.Character)
            local theirMatch = Get5v5Info(plr, target)
            if myMatch ~= nil and myMatch ~= "" and theirMatch ~= myMatch then
                return true
            end
        end
    end
    return false
end

local function IsAllyOrFriend(target)
    if not target or target == LocalPlayer.Character then return true end
    local plr = Players:GetPlayerFromCharacter(target)
    if plr and plr == LocalPlayer then return true end

    local myMatch, myTeam = Get5v5Info(LocalPlayer, LocalPlayer.Character)
    if myMatch ~= nil and myMatch ~= "" and myTeam ~= nil and myTeam ~= "" then
        local theirMatch, theirTeam = Get5v5Info(plr, target)
        if theirMatch == myMatch and theirTeam == myTeam then
            return true
        end
    elseif LocalPlayer:GetAttribute("Saimai5v5InMatch") == true then
        local myShirt = LocalPlayer.Character and LocalPlayer.Character:GetAttribute("SaimaiMatchShirtApplied")
        local theirShirt = target:GetAttribute("SaimaiMatchShirtApplied")
        if type(myShirt) == "string" and myShirt ~= "" and myShirt == theirShirt then
            return true
        end
    end

    if plr and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team then
        return true
    end

    if Config.IgnoreFriends and plr and FriendCache[plr.UserId] == true then
        return true
    end

    return false
end

local function GetActiveActionName(model)
    if SaimaiMotorPlayer and type(SaimaiMotorPlayer.getActiveActionName) == "function" then
        local ok, name = pcall(SaimaiMotorPlayer.getActiveActionName, model)
        if ok and type(name) == "string" then
            return name
        end
    end
    return ""
end

local function GetClipData(clipName)
    if SaimaiMotorPlayer and type(SaimaiMotorPlayer.getClip) == "function" and type(clipName) == "string" and clipName ~= "" then
        local ok, clip = pcall(SaimaiMotorPlayer.getClip, clipName)
        if ok and type(clip) == "table" then
            return clip
        end
    end
    return nil
end

local function StopActionLayer(model, layer, fade)
    if SaimaiMotorPlayer and type(SaimaiMotorPlayer.stop) == "function" then
        pcall(SaimaiMotorPlayer.stop, model, layer or "action", fade or 0.05)
    end
end

local function IsTargetDodgingOrCountering(target)
    local act = GetActiveActionName(target)
    if act == "" then return false end
    return act == "DodgeL" or act == "DodgeR" or act == "DodgeC"
        or act == "BatCounterL" or act == "BatCounterR"
        or act == "KnifeCounterL" or act == "KnifeCounterR"
        or act == "FistCounterL" or act == "FistCounterR"
end

local function IsTargetHealingOrReviving(target)
    if not target then return false end
    if target:GetAttribute("SaimaiHealing") == true or target:GetAttribute("SaimaiReviving") == true then
        return true
    end
    local idleAnim = target:GetAttribute("Saimai_IdleAnim")
    if idleAnim == "HealKneel" or idleAnim == "ReviveCPR" then
        return true
    end
    local act = GetActiveActionName(target)
    return act == "HealKneel" or act == "ReviveCPR"
end

local function IsOffensiveMeleeAnim(anim)
    if type(anim) ~= "string" or anim == "" then return false end
    local isWeapon = string.sub(anim, 1, 3) == "Bat" or string.sub(anim, 1, 5) == "Knife"
        or string.sub(anim, 1, 4) == "Fist" or string.sub(anim, 1, 4) == "Kick"
    if not isWeapon then return false end
    if string.find(anim, "Counter", 1, true) or string.find(anim, "Exec", 1, true)
        or string.find(anim, "Stealth", 1, true) or string.find(anim, "Aim", 1, true)
        or string.find(anim, "Idle", 1, true) or string.find(anim, "Hit", 1, true)
        or string.find(anim, "Strafe", 1, true) or anim == "KnifeWalk" or anim == "KnifeRun"
        or anim == "BatWalk" or anim == "BatRun" or string.sub(anim, -1) == "V" then
        return false
    end
    return true
end

local function IsDamageOrStaggerAnim(anim)
    if type(anim) ~= "string" then return false end
    return string.sub(anim, 1, 7) == "Stagger" or string.sub(anim, 1, 3) == "Dmg"
        or string.sub(anim, 1, 7) == "FistHit" or string.find(anim, "CounterHit", 1, true) ~= nil
end

local function ForEachTarget(callback)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            callback(plr.Character, false)
        end
    end
    if Config.TargetDummies then
        for _, folderName in ipairs({"SaimaiDummies", "SaimaiBots"}) do
            local folder = Workspace:FindFirstChild(folderName)
            if folder then
                for _, npc in ipairs(folder:GetChildren()) do
                    if npc:IsA("Model") then
                        callback(npc, true)
                    end
                end
            end
        end
    end
end

local function IsValidTargetInRange(target, myChar, myPos, maxRange)
    if not target or target == myChar or not target.Parent then return false end
    if IsTargetInvulnerable(target) or IsAllyOrFriend(target) then return false end
    local hum = target:FindFirstChildOfClass("Humanoid")
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not hrp then return false end
    local dist = (hrp.Position - myPos).Magnitude
    if dist > (maxRange or MaxTargetScanRange) then return false end
    return true, dist
end

local function FindBestAimTarget(maxRange)
    local myChar, _, myHrp = GetMyCharacter()
    if not myChar then return nil end
    local myPos = myHrp.Position
    local cam = Workspace.CurrentCamera
    local lookFlat = cam and (cam.CFrame.LookVector * Vector3.new(1, 0, 1)) or myHrp.CFrame.LookVector
    local lookUnit = (lookFlat.Magnitude > 0.01) and lookFlat.Unit or Vector3.new(0, 0, -1)
    local bestTarget, bestScore = nil, math.huge

    ForEachTarget(function(tgt)
        local ok, dist = IsValidTargetInRange(tgt, myChar, myPos, maxRange or MaxTargetScanRange)
        if not ok then return end
        local hrp = tgt:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local toTgt = (hrp.Position - myPos) * Vector3.new(1, 0, 1)
        local dot = (toTgt.Magnitude > 0.01) and lookUnit:Dot(toTgt.Unit) or 1
        local score = dist - dot * 5
        if score < bestScore then
            bestScore = score
            bestTarget = tgt
        end
    end)

    return bestTarget
end

local function FindHealingOrRevivingTarget(maxRange)
    local myChar, _, myHrp = GetMyCharacter()
    if not myChar then return nil end
    local myPos = myHrp.Position
    local cam = Workspace.CurrentCamera
    local lookFlat = cam and (cam.CFrame.LookVector * Vector3.new(1, 0, 1)) or myHrp.CFrame.LookVector
    local lookUnit = (lookFlat.Magnitude > 0.01) and lookFlat.Unit or Vector3.new(0, 0, -1)
    local bestTarget, bestScore = nil, math.huge

    ForEachTarget(function(tgt)
        local ok, dist = IsValidTargetInRange(tgt, myChar, myPos, maxRange or MaxTargetScanRange)
        if not ok or not IsTargetHealingOrReviving(tgt) then return end
        local hrp = tgt:FindFirstChild("HumanoidRootPart")
        if not hrp or math.abs(hrp.Position.Y - myPos.Y) > 7 then return end
        local toTgt = (hrp.Position - myPos) * Vector3.new(1, 0, 1)
        local dot = (toTgt.Magnitude > 0.01) and lookUnit:Dot(toTgt.Unit) or 1
        local reviveBonus = (tgt:GetAttribute("SaimaiReviving") == true or tgt:GetAttribute("Saimai_IdleAnim") == "ReviveCPR") and 2 or 0
        local score = dist - dot * 4 - reviveBonus
        if score < bestScore then
            bestScore = score
            bestTarget = tgt
        end
    end)

    return bestTarget
end

-- ==========================================
-- SERVER-ACCURATE HEAD CRIT GEOMETRY & VALIDATION
-- ==========================================
local function GetBatSegmentPositions(myChar, myHrp)
    local batModel = myChar:FindFirstChild("SaimaiBat")
    if not batModel then
        return myHrp.Position, myHrp.Position
    end
    local handle = batModel:FindFirstChild("Handle")
    local mid = batModel:FindFirstChild("Mid") or batModel:FindFirstChild("Barrel")
    local knob = batModel:FindFirstChild("Knob") or batModel:FindFirstChild("Butt") or batModel:FindFirstChild("Barrel")
    local ptA = (handle and handle:IsA("BasePart") and mid and mid:IsA("BasePart")) and handle.Position:Lerp(mid.Position, 0.5)
        or (mid and mid:IsA("BasePart") and mid.Position or myHrp.Position)
    local ptB = (knob and knob:IsA("BasePart")) and knob.Position or ptA
    return ptA, ptB
end

local function ComputeHeadCritGeometry(myChar, myHrp, target, leadTime)
    if not target or not target.Parent then return nil end
    local tHrp = target:FindFirstChild("HumanoidRootPart")
    local tHum = target:FindFirstChildOfClass("Humanoid")
    if not tHrp or not tHum or tHum.Health <= 0 then return nil end

    local head = target:FindFirstChild("Head")
    local headPart = (head and head:IsA("BasePart")) and head or tHrp
    local dt = math.clamp(leadTime or 0.04, 0, 0.12)
    local vel = headPart.AssemblyLinearVelocity
    local leadVec = Vector3.new(vel.X, vel.Y * 0.4, vel.Z) * dt
    if leadVec.Magnitude > 1.4 then
        leadVec = leadVec.Unit * 1.4
    end

    local headBase = headPart.Position + Vector3.new(0, 0.02, 0)
    local headPred = headBase + leadVec
    local batA, batB = GetBatSegmentPositions(myChar, myHrp)

    local dA = batA - myHrp.Position
    if dA.Magnitude > 5.8 then batA = myHrp.Position + dA.Unit * 5.8 end
    local dB = batB - myHrp.Position
    if dB.Magnitude > 5.8 then batB = myHrp.Position + dB.Unit * 5.8 end

    local seg = batB - batA
    local segLenSq = seg:Dot(seg)
    local t = (segLenSq > 0.000001) and math.clamp((headPred - batA):Dot(seg) / segLenSq, 0, 1) or 0
    local closestPt = batA + seg * t

    local minDist = math.min((headPred - closestPt).Magnitude, (headBase - closestPt).Magnitude, (headBase - myHrp.Position).Magnitude)
    local delta = closestPt - headBase
    local clampedDelta = (delta.Magnitude > 0.01) and (delta.Unit * math.min(delta.Magnitude, 0.34)) or Vector3.zero
    local horizOffset = Vector3.new(clampedDelta.X, 0, clampedDelta.Z)
    if horizOffset.Magnitude > 0.34 then
        horizOffset = horizOffset.Unit * 0.34
    end
    local hitY = math.clamp(headBase.Y + clampedDelta.Y, headBase.Y - 0.4, headBase.Y + 0.78)
    local hitPt = Vector3.new(headBase.X + horizOffset.X, hitY, headBase.Z + horizOffset.Z)

    local verticalHeadDiff = math.abs(headBase.Y - myHrp.Position.Y)
    local horizDist = ((tHrp.Position - myHrp.Position) * Vector3.new(1, 0, 1)).Magnitude
    local rootYDiff = tHrp.Position.Y - myHrp.Position.Y

    local faceLook = Vector3.new(headPart.CFrame.LookVector.X, 0, headPart.CFrame.LookVector.Z)
    if faceLook.Magnitude <= 0.001 then
        faceLook = Vector3.new(tHrp.CFrame.LookVector.X, 0, tHrp.CFrame.LookVector.Z)
    end
    local toAttacker = Vector3.new(myHrp.Position.X - tHrp.Position.X, 0, myHrp.Position.Z - tHrp.Position.Z)
    local facingDot = (faceLook.Magnitude > 0.001 and toAttacker.Magnitude > 0.1) and faceLook.Unit:Dot(toAttacker.Unit) or 1

    return minDist, verticalHeadDiff, hitPt, headPart, horizDist, rootYDiff, facingDot
end

local function FindBestHeadCritTarget(preferredTarget, myChar, myHrp, clipName)
    local maxServerRange = (clipName == "BatShortM180") and 5.8 or 5.5
    local allowedRange = math.clamp(tonumber(Config.HeadCritRange) or maxServerRange, 1, maxServerRange)
    local maxRootY = (clipName == "BatShort180" or clipName == "BatShortM180") and 4.0 or 2.05

    local bestTgt, bestScore, bestHitPt, bestHorizDist, bestFacingDot = nil, math.huge, nil, nil, nil

    local function EvaluateCandidate(cand, priorityBias)
        if not cand or not cand.Parent or cand == myChar then return end
        if IsTargetInvulnerable(cand) or IsAllyOrFriend(cand) or IsTargetDodgingOrCountering(cand) then return end
        if cand:GetAttribute("SaimaiHealing") == true
            and cand:GetAttribute("SaimaiHealFreeMove") ~= true
            and cand:GetAttribute("SaimaiHealInCombat") ~= true
            and not Config.BatAntiHealM90 then
            return
        end

        local minDist, vertHeadDiff, hitPt, _, horizDist, rootYDiff, facingDot = ComputeHeadCritGeometry(myChar, myHrp, cand, 0.045)
        if not minDist or vertHeadDiff > 4.6 or rootYDiff < -2.6 or rootYDiff > maxRootY or horizDist > allowedRange or facingDot < 0.173648 then
            return
        end

        local score = minDist + priorityBias - 3
        if cand:GetAttribute("SaimaiAiming") == true then
            score = score + 3.5
        end
        if Config.BatAntiHealM90 and IsTargetHealingOrReviving(cand) then
            score = score - 4.0
        end

        if score < bestScore then
            bestScore = score
            bestTgt = cand
            bestHitPt = hitPt
            bestHorizDist = horizDist
            bestFacingDot = facingDot
        end
    end

    if Config.MultiTargetRetarget and RetargetState and RetargetState.retargetedTo then
        EvaluateCandidate(RetargetState.retargetedTo, -2.0)
    end
    EvaluateCandidate(preferredTarget, -0.75)
    ForEachTarget(function(tgt)
        if tgt ~= preferredTarget then
            EvaluateCandidate(tgt, 0)
        end
    end)

    return bestTgt, bestHitPt, bestHorizDist, bestFacingDot
end

-- ==========================================
-- BAT MOVE SELECTION & ATTACK PAYLOAD BUILDER
-- ==========================================
local function SelectNextBatMoveSpec()
    if Config.BatMoveMode == "วนคิว Macro" and type(Config.BatMacroList) == "table" and #Config.BatMacroList > 0 then
        if MacroStepIndex < 1 or MacroStepIndex > #Config.BatMacroList then
            MacroStepIndex = 1
        end
        local moveId = Config.BatMacroList[MacroStepIndex]
        MacroStepIndex = (MacroStepIndex % #Config.BatMacroList) + 1
        if BatMoveDefinitions[moveId] then
            return BatMoveDefinitions[moveId]
        end
    end
    return BatMoveDefinitions[Config.BatSelectedMove] or BatMoveDefinitions.BatShortM180
end

local function BuildBatAttackPayload(rawMap, target, forceAntiHealM90)
    local _, _, myHrp = GetMyCharacter()
    if not myHrp then return rawMap, nil end

    local payload = {}
    if type(rawMap) == "table" then
        for k, v in pairs(rawMap) do
            payload[k] = v
        end
    end

    local cam = Workspace.CurrentCamera
    local flatLook = cam and (cam.CFrame.LookVector * Vector3.new(1, 0, 1)) or myHrp.CFrame.LookVector
    local dirUnit = (flatLook.Magnitude > 0.01) and flatLook.Unit or Vector3.new(0, 0, -1)

    if target then
        local tHrp = target:FindFirstChild("HumanoidRootPart")
        if tHrp then
            local toTgt = (tHrp.Position - myHrp.Position) * Vector3.new(1, 0, 1)
            if toTgt.Magnitude > 0.01 then
                dirUnit = toTgt.Unit
            end
            payload.target = target
            payload.camLook = dirUnit
        end
    end

    local moveSpec = nil
    if forceAntiHealM90 then
        moveSpec = BatMoveDefinitions.BatShortM90
    elseif Config.BatSpinBoost then
        moveSpec = SelectNextBatMoveSpec()
    end

    if moveSpec then
        payload.aiming = nil
        payload.rmbHeld = moveSpec.aiming
        payload.shiftHeld = moveSpec.shiftHeld
        payload.stealth = moveSpec.stealth == true
        payload.spinDir = moveSpec.spinDir
        payload.boostSpin = moveSpec.boostSpin
        payload.moveState = moveSpec.moveState
        payload.camLook = dirUnit
        payload.moveDir = dirUnit
    end

    return payload, moveSpec
end

-- ==========================================
-- CRIT ROLL & SWING NONCE TRACKER
-- ==========================================
local isCritKeyHeld = false

local function IsCritEnabledAndActive()
    if not Config.CritInject or not Config.BatHeadCrit then return false end
    if Config.CritMode == "ตลอดเวลา" then
        return true
    end
    return isCritKeyHeld or Config.CritTouchActive
end

local function RollCritChance(clipName)
    if clipName and BatMovesWithoutCrit[clipName] then
        return false
    end
    local chance = math.clamp(tonumber(Config.CritChance) or 100, 0, 100)
    if chance <= 0 then return false end
    if chance >= 100 then return true end
    return (math.random() * 100) <= chance
end

local function RegisterSwingCritEntry(nonce, state)
    if not nonce or not state then return end
    if not SwingCritCache[nonce] then
        table.insert(SwingCritKeys, nonce)
        if #SwingCritKeys > 24 then
            local old = table.remove(SwingCritKeys, 1)
            if old ~= nil then SwingCritCache[old] = nil end
        end
    end
    SwingCritCache[nonce] = state
end

local function BeginSwingCritState(clipName)
    local st = {
        startedAt = os.clock(),
        swingNonce = nil,
        clipName = clipName or "",
        critAllowed = IsCritEnabledAndActive() and RollCritChance(clipName),
        headCritSent = false
    }
    ActiveSwingCritState = st
    return st
end

local function GetSwingCritState(nonce, clipName)
    if nonce and SwingCritCache[nonce] then
        return SwingCritCache[nonce]
    end
    local now = os.clock()
    if ActiveSwingCritState and (now - ActiveSwingCritState.startedAt) <= 1.25
        and (not nonce or not ActiveSwingCritState.swingNonce or ActiveSwingCritState.swingNonce == nonce) then
        if nonce and not ActiveSwingCritState.swingNonce then
            ActiveSwingCritState.swingNonce = nonce
            RegisterSwingCritEntry(nonce, ActiveSwingCritState)
        end
        return ActiveSwingCritState
    end
    local st = {
        startedAt = now,
        swingNonce = nonce,
        clipName = clipName or "",
        critAllowed = IsCritEnabledAndActive() and RollCritChance(clipName),
        headCritSent = false
    }
    if nonce then
        RegisterSwingCritEntry(nonce, st)
    end
    return st
end

-- ==========================================
-- DOUBLE SWING (MULTI-TARGET RETARGET)
-- ==========================================
local function TriggerDoubleSwingRetarget(hitTarget)
    if not Config.MultiTargetRetarget then return false end
    local myChar, myHum, myHrp = GetMyCharacter()
    if not myChar or not myHum or myHum.Health <= 0 then return false end
    if myChar:GetAttribute("SaimaiWeapon") ~= "bat" then return false end

    local now = os.clock()
    if not RetargetState or (now - RetargetState.startedAt) > 1.35 then
        if myChar:GetAttribute("SaimaiAttacking") ~= true then return false end
        RetargetState = {
            target1 = hitTarget,
            hitTargets = {},
            clip = GetActiveActionName(myChar),
            startedAt = now,
            retargetCount = 0,
            retargetedTo = nil,
            retargetEndAt = 0
        }
    end

    if hitTarget then
        RetargetState.hitTargets[hitTarget] = true
        if RetargetState.retargetedTo == hitTarget then
            RetargetState.retargetedTo = nil
            return false
        end
    end

    if RetargetState.retargetCount >= 1 then return false end

    local nextTgt, bestDist = nil, 17
    ForEachTarget(function(cand)
        if RetargetState.hitTargets[cand] then return end
        local ok, dist = IsValidTargetInRange(cand, myChar, myHrp.Position, 16)
        if ok and dist < bestDist then
            local cHrp = cand:FindFirstChild("HumanoidRootPart")
            if cHrp and math.abs(cHrp.Position.Y - myHrp.Position.Y) <= 7 then
                bestDist = dist
                nextTgt = cand
            end
        end
    end)

    if not nextTgt then return false end

    RetargetState.retargetCount = RetargetState.retargetCount + 1
    RetargetState.retargetedTo = nextTgt
    RetargetState.retargetEndAt = now + 0.55

    task.defer(function()
        pcall(function()
            if CombatRemote then
                CombatRemote:FireServer("retargetBoost", {
                    target = nextTgt,
                    friendBoost = false,
                    knifeRunBoost = false
                })
            end
        end)
    end)

    return true
end

-- ==========================================
-- ASYNC HEAD CRIT DELIVERY LOOP (FIRES "batHeadCrit" ON EXACT SWING WINDOW)
-- ==========================================
local function SpawnHeadCritDelivery(preferredTarget, clipName, critState)
    local st = critState or ActiveSwingCritState
    if st and (not st.critAllowed or st.headCritSent) then
        return
    end
    local startSwingCount = SwingCounter

    task.spawn(function()
        local startTime = os.clock()
        local nonce = st and st.swingNonce or nil
        local nonceTime = nonce and startTime or nil

        while (os.clock() - startTime) < 1.65 do
            if not IsCritEnabledAndActive() and not Config.SmartCombat then
                return
            end
            local myChar, _, myHrp = GetMyCharacter()
            if not myChar or myChar:GetAttribute("SaimaiWeapon") ~= "bat" then
                return
            end

            if not nonce and SwingCounter > startSwingCount and CurrentSwingNonce then
                nonce = CurrentSwingNonce
                nonceTime = os.clock()
                st = SwingCritCache[nonce] or st
                if st and (not st.critAllowed or st.headCritSent) then
                    return
                end
            end

            local curSt = (nonce and SwingCritCache[nonce]) or st
            if curSt and (not curSt.critAllowed or curSt.headCritSent) then
                return
            end

            if nonce and nonceTime then
                local activeClip = (curSt and curSt.clipName ~= "" and curSt.clipName) or clipName or GetActiveActionName(myChar)
                if BatMovesWithoutCrit[activeClip] then
                    return
                end

                local clipData = GetClipData(activeClip)
                local hitTime = tonumber(clipData and clipData.hit) or 0.48
                local durTime = tonumber(clipData and clipData.dur) or 1.45
                local windowStart = math.max(0.05, hitTime - 0.22)
                local windowEnd = math.min(durTime * 0.92, hitTime + 0.22)
                local elapsed = os.clock() - nonceTime

                if elapsed > windowEnd then
                    return
                end

                if elapsed >= windowStart then
                    local bestTgt, hitPt, horizDist, facingDot = FindBestHeadCritTarget(preferredTarget, myChar, myHrp, activeClip)
                    local maxServerRange = (activeClip == "BatShortM180") and 5.8 or 5.5
                    local allowedRange = math.clamp(tonumber(Config.HeadCritRange) or maxServerRange, 1, maxServerRange)

                    if bestTgt and hitPt and (horizDist or 99) <= allowedRange and (facingDot or 0) >= 0.173648 then
                        if CombatRemote then
                            CombatRemote:FireServer("batHeadCrit", {
                                target = bestTgt,
                                swingNonce = nonce,
                                hitPt = hitPt
                            })
                        end
                        if curSt then
                            curSt.headCritSent = true
                        end
                        if Config.MultiTargetRetarget then
                            TriggerDoubleSwingRetarget(bestTgt)
                        end
                        return
                    end
                end
            end

            task.wait(0.015)
        end
    end)
end

do
-- ==========================================
-- BAT SKIN SPAWNER & KILL FX (REAL SAIMAI MODELS)
-- ==========================================
local HiddenSkinParts = setmetatable({}, {__mode = "k"})
local SkinHideParts = setmetatable({}, {__mode = "k"})
local SkinWatchedModels = setmetatable({}, {__mode = "k"})
local SkinUpdateVersions = setmetatable({}, {__mode = "k"})
local SkinKilledCooldowns = setmetatable({}, {__mode = "k"})
local isSkinHideBound = false
local CachedSkinHitFx = nil
local CachedHakuroFx = nil

local function PlaySkinKillFx(hitFxName, pos)
    if not hitFxName or not pos then return end
    if hitFxName == "hk_hakuro" then
        if CachedHakuroFx == nil then
            local hv = ReplicatedStorage:FindFirstChild("HAKURO_VFX")
            local ef = hv and hv:FindFirstChild("Effects")
            local ie = ef and ef:FindFirstChild("ImpactEffects")
            if ie and ie:IsA("ModuleScript") then
                local ok, mod = pcall(require, ie)
                CachedHakuroFx = (ok and type(mod) == "table" and type(mod.play) == "function") and mod or false
            else
                CachedHakuroFx = false
            end
        end
        if CachedHakuroFx then
            pcall(CachedHakuroFx.play, pos, {isKill = true, attacker = LocalPlayer.Character, variant = "kill"})
        end
        return
    end

    if CachedSkinHitFx == nil then
        local rui = ReplicatedStorage:FindFirstChild("RainbowUI") or (SharedFolder and SharedFolder:FindFirstChild("RainbowUI"))
        local shf = rui and rui:FindFirstChild("SkinHitFx")
        if shf and shf:IsA("ModuleScript") then
            local ok, mod = pcall(require, shf)
            CachedSkinHitFx = (ok and type(mod) == "table" and type(mod.play) == "function") and mod or false
        else
            CachedSkinHitFx = false
        end
    end
    if CachedSkinHitFx then
        pcall(CachedSkinHitFx.play, hitFxName, pos, true)
    end
end

TriggerBatKillFxOnTarget = function(target)
    if not Config.ClientSkinEnabled or not target or not target.Parent then return end
    local skinId = Config.ClientBatSkin or "default"
    local skinInfo = BatSkinCatalog[skinId]
    if not skinInfo or not skinInfo.hitFx then return end

    local hum = target:FindFirstChildOfClass("Humanoid")
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return end

    local now = os.clock()
    local entry = SkinKilledCooldowns[hum]
    if entry and entry.played then return end
    if not entry then
        entry = {expireAt = now + 2.2, hitFx = skinInfo.hitFx, played = false}
        SkinKilledCooldowns[hum] = entry
        local conn
        conn = hum.HealthChanged:Connect(function(hp)
            if hp <= 0 and not entry.played and os.clock() <= entry.expireAt then
                entry.played = true
                if hrp and hrp.Parent then
                    PlaySkinKillFx(entry.hitFx, hrp.Position)
                end
                if conn then conn:Disconnect() end
            end
        end)
        TrackConn(conn)
    else
        entry.expireAt = now + 2.2
        entry.hitFx = skinInfo.hitFx
    end

    if hum.Health <= 0 and not entry.played then
        entry.played = true
        PlaySkinKillFx(entry.hitFx, hrp.Position)
    end
end

local function SyncSkinHideLoop()
    local hasAny = false
    for part in pairs(SkinHideParts) do
        if part and part.Parent and HiddenSkinParts[part] then
            hasAny = true
            break
        else
            SkinHideParts[part] = nil
        end
    end

    if hasAny and not isSkinHideBound then
        isSkinHideBound = true
        pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiSkinHide") end)
        RunService:BindToRenderStep("ProScriptSaimaiSkinHide", Enum.RenderPriority.Camera.Value + 10, function()
            local stillActive = false
            for part in pairs(SkinHideParts) do
                if part and part.Parent and Config.ClientSkinEnabled and HiddenSkinParts[part] then
                    part.LocalTransparencyModifier = 1
                    stillActive = true
                else
                    SkinHideParts[part] = nil
                end
            end
            if not stillActive then
                isSkinHideBound = false
                pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiSkinHide") end)
            end
        end)
    elseif not hasAny and isSkinHideBound then
        isSkinHideBound = false
        pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiSkinHide") end)
    end
end

local function RestoreDefaultBatParts(batModel)
    if not batModel then return end
    SkinUpdateVersions[batModel] = (SkinUpdateVersions[batModel] or 0) + 1
    for _, child in ipairs(batModel:GetChildren()) do
        if child:GetAttribute("ProScriptSkinPart") == true then
            child:Destroy()
        end
    end
    for _, desc in ipairs(batModel:GetDescendants()) do
        SkinHideParts[desc] = nil
        local saved = HiddenSkinParts[desc]
        if saved then
            if desc:IsA("BasePart") then
                pcall(function()
                    desc.Transparency = saved.trans
                    desc.LocalTransparencyModifier = saved.ltm
                    desc.CastShadow = saved.castShadow
                end)
            elseif desc:IsA("Light") or desc:IsA("ParticleEmitter") then
                pcall(function() desc.Enabled = saved.enabled end)
            end
            HiddenSkinParts[desc] = nil
        end
    end
    SyncSkinHideLoop()
end

local function HideOriginalBatDescendant(desc)
    if not desc or not desc.Parent or desc:GetAttribute("ProScriptSkinPart") == true then return end
    if desc:IsA("BasePart") then
        if not HiddenSkinParts[desc] then
            HiddenSkinParts[desc] = {
                trans = desc.Transparency,
                ltm = desc.LocalTransparencyModifier,
                castShadow = desc.CastShadow
            }
        end
        desc.CastShadow = false
        desc.LocalTransparencyModifier = 1
        SkinHideParts[desc] = true
        SyncSkinHideLoop()
    elseif desc:IsA("Light") or desc:IsA("ParticleEmitter") then
        if not HiddenSkinParts[desc] then
            HiddenSkinParts[desc] = {enabled = desc.Enabled}
        end
        desc.Enabled = false
    end
end

local function WeldBatSkinToModel(batModel)
    if not batModel or not batModel.Parent or batModel.Name ~= "SaimaiBat" then return end
    local skinId = Config.ClientBatSkin or "default"
    if not Config.ClientSkinEnabled or skinId == "default" then
        RestoreDefaultBatParts(batModel)
        return
    end

    local skinInfo = BatSkinCatalog[skinId]
    if not skinInfo then return end

    local version = (SkinUpdateVersions[batModel] or 0) + 1
    SkinUpdateVersions[batModel] = version

    if not SkinWatchedModels[batModel] then
        SkinWatchedModels[batModel] = true
        TrackConn(batModel.DescendantAdded:Connect(function(desc)
            if Config.ClientSkinEnabled and (Config.ClientBatSkin or "default") ~= "default" then
                if desc.Name == "MeshAnchor" and desc:IsA("BasePart") then
                    task.defer(function()
                        if batModel.Parent then WeldBatSkinToModel(batModel) end
                    end)
                else
                    HideOriginalBatDescendant(desc)
                end
            end
        end))
    end

    task.spawn(function()
        local meshAnchor = batModel:FindFirstChild("MeshAnchor") or batModel:WaitForChild("MeshAnchor", 2)
        if SkinUpdateVersions[batModel] ~= version or not meshAnchor or not meshAnchor:IsA("BasePart") or not batModel.Parent then
            return
        end
        task.wait(0.05)
        if SkinUpdateVersions[batModel] ~= version or not batModel.Parent or not meshAnchor.Parent then
            return
        end

        for _, child in ipairs(batModel:GetChildren()) do
            if child:GetAttribute("ProScriptSkinPart") == true then
                child:Destroy()
            end
        end
        for _, desc in ipairs(batModel:GetDescendants()) do
            HideOriginalBatDescendant(desc)
        end

        local weaponModels = ReplicatedStorage:FindFirstChild("SaimaiWeaponModels")
        local template = weaponModels and weaponModels:FindFirstChild(skinInfo.templateName)
        if not template then return end

        local weaponScale = tonumber(batModel:GetAttribute("WeaponScale")) or 1
        local totalScale = (skinInfo.scale or 1) * weaponScale
        local cloned = template:Clone()
        local primaryPart = nil

        local function PrepPart(part)
            local tr = (part.Transparency < 0.9) and part.Transparency or 0
            part.Name = "ProScriptSkinMesh"
            part:SetAttribute("ProScriptSkinPart", true)
            part.Size = part.Size * totalScale
            part.Anchored = false
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.Massless = true
            part.CastShadow = true
            part.Transparency = tr
            part.LocalTransparencyModifier = 0
        end

        local partsToWeld = {}
        if cloned:IsA("BasePart") then
            PrepPart(cloned)
            cloned.CFrame = CFrame.identity
            primaryPart = cloned
            table.insert(partsToWeld, cloned)
        elseif cloned:IsA("Model") then
            local bbCF = cloned:GetBoundingBox()
            local maxVol = -1
            for _, d in ipairs(cloned:GetDescendants()) do
                if d:IsA("JointInstance") or d:IsA("Script") or d:IsA("LocalScript") then
                    d:Destroy()
                elseif d:IsA("BasePart") then
                    local rel = bbCF:ToObjectSpace(d.CFrame)
                    PrepPart(d)
                    d.CFrame = CFrame.new(rel.Position * totalScale) * rel.Rotation
                    table.insert(partsToWeld, d)
                    local vol = d.Size.X * d.Size.Y * d.Size.Z
                    if vol > maxVol then
                        maxVol = vol
                        primaryPart = d
                    end
                end
            end
        end

        if primaryPart then
            local light = Instance.new("PointLight")
            light.Name = "ProScriptSkinLight"
            light.Color = skinInfo.accent
            light.Range = 6
            light.Brightness = 1.3
            light.Shadows = false
            light.Parent = primaryPart
        end

        local rotCF = CFrame.identity
        if typeof(skinInfo.rotOffsetDeg) == "Vector3" and skinInfo.rotOffsetDeg.Magnitude > 0 then
            rotCF = CFrame.Angles(math.rad(skinInfo.rotOffsetDeg.X), math.rad(skinInfo.rotOffsetDeg.Y), math.rad(skinInfo.rotOffsetDeg.Z))
        end
        local posOff = Vector3.zero
        if typeof(skinInfo.center) == "Vector3" then
            local worldCenter = rotCF:VectorToWorldSpace(skinInfo.center * (skinInfo.scale or 1))
            posOff = (worldCenter - Vector3.new(0, 1.04385, 0)) * weaponScale
        end
        if typeof(skinInfo.posOffset) == "Vector3" then
            posOff = posOff + skinInfo.posOffset * weaponScale
        end

        local baseOffsetCF = CFrame.new(posOff) * rotCF
        for _, p in ipairs(partsToWeld) do
            local c0 = baseOffsetCF * p.CFrame
            p.CFrame = meshAnchor.CFrame * c0
            p.Parent = batModel
            local weld = Instance.new("Weld")
            weld.Name = "ProScriptSkinWeld"
            weld.Part0 = meshAnchor
            weld.Part1 = p
            weld.C0 = c0
            weld.C1 = CFrame.identity
            weld.Parent = p
        end

        if cloned:IsA("Model") then
            cloned:Destroy()
        end
    end)
end

ApplyEquippedBatSkin = function()
    local char = LocalPlayer.Character
    local batModel = char and char:FindFirstChild("SaimaiBat")
    if batModel and batModel:IsA("Model") then
        WeldBatSkinToModel(batModel)
    end
end

end

-- ==========================================
-- STANCE SYNC, SHOULDER GUARD & AUTO-DODGE HELPERS
-- ==========================================
local function RestoreAutoRotate()
    if SavedHumRef and SavedHumRef.Parent and SavedAutoRotate ~= nil then
        pcall(function() SavedHumRef.AutoRotate = SavedAutoRotate end)
    end
    SavedHumRef = nil
    SavedAutoRotate = nil
end

SyncStanceToServer = function(aiming)
    pcall(function()
        local char, hum, hrp = GetMyCharacter()
        local isMoving = false
        local isStealth = false
        local locoMode = "still"

        if char and hum and hrp then
            local horizSpeed = (hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
            isMoving = hum.MoveDirection.Magnitude > 0.05 or horizSpeed > 1.5
            isStealth = char:GetAttribute("SaimaiStealth") == true
            if IsAirborne(hum, hrp) then
                locoMode = (hrp.AssemblyLinearVelocity.Y > 2) and (isMoving and "jumpRun" or "jump") or "fall"
            elseif isMoving then
                locoMode = (hum.WalkSpeed >= 18) and "sprint" or ((hum.WalkSpeed >= 13) and "run" or "walk")
            end
        end

        if CombatRemote then
            CombatRemote:FireServer("stance", {
                aiming = aiming,
                moving = isMoving,
                stealth = isStealth,
                locoMode = locoMode
            })
        end
    end)
end

local function ChooseSafeLateralSide(myHrp, attackerHrp)
    local rightFlat = Vector3.new(myHrp.CFrame.RightVector.X, 0, myHrp.CFrame.RightVector.Z)
    if rightFlat.Magnitude < 0.01 then
        TurnParityCount = TurnParityCount + 1
        local side = (TurnParityCount % 2 == 0) and "L" or "R"
        return side, (side == "R" and 1 or -1)
    end
    local unitR = rightFlat.Unit
    local atkLook = Vector3.new(attackerHrp.CFrame.LookVector.X, 0, attackerHrp.CFrame.LookVector.Z)
    local dangerPt = attackerHrp.Position + ((atkLook.Magnitude > 0.01) and atkLook.Unit * 2.5 or Vector3.zero)
    local rightDist = (Vector3.new(myHrp.Position.X + unitR.X * 4.5, 0, myHrp.Position.Z + unitR.Z * 4.5) - Vector3.new(dangerPt.X, 0, dangerPt.Z)).Magnitude
    local leftDist = (Vector3.new(myHrp.Position.X - unitR.X * 4.5, 0, myHrp.Position.Z - unitR.Z * 4.5) - Vector3.new(dangerPt.X, 0, dangerPt.Z)).Magnitude
    if math.abs(rightDist - leftDist) > 0.25 then
        return (rightDist > leftDist) and "R" or "L", (rightDist > leftDist) and 1 or -1
    end
    TurnParityCount = TurnParityCount + 1
    return (TurnParityCount % 2 == 0) and "L" or "R", (TurnParityCount % 2 == 0) and -1 or 1
end

local function OnEnemySwingDetected(attackerModel, animName)
    local myChar, myHum, myHrp = GetMyCharacter()
    if not myChar or attackerModel == myChar then return end
    if IsTargetInvulnerable(attackerModel) or IsAllyOrFriend(attackerModel) then return end
    local atkHrp = attackerModel:FindFirstChild("HumanoidRootPart")
    local atkHum = attackerModel:FindFirstChildOfClass("Humanoid")
    if not atkHrp or not atkHum or atkHum.Health <= 0 then return end

    local diff = myHrp.Position - atkHrp.Position
    if math.abs(diff.Y) > 6 then return end
    local flatDiff = Vector3.new(diff.X, 0, diff.Z)
    local dist = flatDiff.Magnitude

    -- 1. Optional Shoulder Turn (only if user explicitly turned AutoShoulderTurn ON)
    if Config.StiffHead and Config.AutoShoulderTurn and dist <= 10.5 then
        if dist <= 6.5 or atkHrp.CFrame.LookVector:Dot(flatDiff.Unit) >= 0.05 then
            local now = os.clock()
            if not ShoulderGuardState or ShoulderGuardState.model ~= attackerModel or now >= ShoulderGuardState.expiresAt then
                local clip = GetClipData(animName)
                local hitTime = tonumber(clip and clip.hit) or 0.35
                local _, turnSign = ChooseSafeLateralSide(myHrp, atkHrp)
                ShoulderGuardState = {
                    model = attackerModel,
                    expiresAt = now + math.clamp(hitTime + 0.14, 0.28, 0.65),
                    turnSign = turnSign
                }
            end
        end
    end

    -- 2. Auto Dodge
    if not Config.AutoDodge or dist > 14 then return end
    if IsAirborne(myHum, myHrp) or myChar:GetAttribute("SaimaiRagdoll") == true then return end
    if not Config.InfStamina and GetStamina(myChar) < 10 then return end

    local now = os.clock()
    if (now - (RecentEnemyActions[attackerModel] or 0)) < 0.6 or (now - LastDodgeTime) < 0.85 then return end
    if dist > 7.5 and atkHrp.CFrame.LookVector:Dot(flatDiff.Unit) < 0.2 then return end

    RecentEnemyActions[attackerModel] = now
    local clip = GetClipData(animName)
    local hitTime = tonumber(clip and clip.hit) or 0.35
    local waitSec = math.clamp(hitTime - 0.27, (dist <= 6.5) and 0.02 or 0.05, 0.5)
    local dodgeToken = DodgeCounter

    task.delay(waitSec, function()
        if not Config.AutoDodge or dodgeToken ~= DodgeCounter then return end
        local c, h, hrp = GetMyCharacter()
        if not c or not attackerModel.Parent or (os.clock() - LastDodgeTime) < 0.85 then return end
        if c:GetAttribute("SaimaiAttacking") == true or c:GetAttribute("SaimaiStunned") == true then return end
        local aHrp = attackerModel:FindFirstChild("HumanoidRootPart")
        if not aHrp or ((aHrp.Position - hrp.Position) * Vector3.new(1, 0, 1)).Magnitude > 14.5 then return end

        LastDodgeTime = os.clock()
        local side = ChooseSafeLateralSide(hrp, aHrp)
        pcall(function()
            if CombatRemote then
                if c:GetAttribute("SaimaiAiming") ~= true then
                    CombatRemote:FireServer("stance", {aiming = true, moving = false, stealth = false, locoMode = "still"})
                end
                CombatRemote:FireServer("dodgeHold", {active = true, side = side})
                CombatRemote:FireServer("dodge", {side = side, target = attackerModel})
            end
        end)
        task.delay(0.18, function()
            if dodgeToken == DodgeCounter and CombatRemote then
                pcall(function() CombatRemote:FireServer("dodgeHold", {active = false, side = "C"}) end)
            end
        end)
    end)
end

-- ==========================================
-- HOOK COMBATREMOTE INCOMING & OUTGOING (SAIMAI PROTOCOL)
-- ==========================================
local function OnCombatClientEvent(eventType, payload)
    if eventType == "actionLock" and type(payload) == "table" and payload.swingNonce ~= nil then
        CurrentSwingNonce = tonumber(payload.swingNonce)
        SwingCounter = SwingCounter + 1
        local char = LocalPlayer.Character
        local clipName = (type(payload.rmClip) == "string" and payload.rmClip ~= "") and payload.rmClip
            or (char and GetActiveActionName(char) or "")

        if ActiveSwingCritState and (os.clock() - ActiveSwingCritState.startedAt) <= 0.55 then
            ActiveSwingCritState.swingNonce = CurrentSwingNonce
            if clipName ~= "" then
                ActiveSwingCritState.clipName = clipName
                if BatMovesWithoutCrit[clipName] then
                    ActiveSwingCritState.critAllowed = false
                end
            end
            RegisterSwingCritEntry(CurrentSwingNonce, ActiveSwingCritState)
        elseif char and char:GetAttribute("SaimaiWeapon") == "bat" and (IsCritEnabledAndActive() or Config.SmartCombat) then
            local st = BeginSwingCritState(clipName)
            st.swingNonce = CurrentSwingNonce
            RegisterSwingCritEntry(CurrentSwingNonce, st)
            local target = FindBestAimTarget(MaxTargetScanRange)
            SpawnHeadCritDelivery(target, clipName, st)
        end
    elseif eventType == "animSync" and type(payload) == "table" and payload.layer == "action" and typeof(payload.model) == "Instance" then
        if Config.NoHitEffect and payload.model == LocalPlayer.Character and payload.stop ~= true and IsDamageOrStaggerAnim(payload.anim) then
            StopActionLayer(payload.model, "action", 0.05)
            local now = os.clock()
            if (now - LastStunRecoverTime) >= 0.28 and CombatRemote then
                LastStunRecoverTime = now
                task.defer(function()
                    pcall(function() CombatRemote:FireServer("stunRecover", {}) end)
                end)
            end
        elseif (Config.AutoDodge or (Config.StiffHead and Config.AutoShoulderTurn)) and IsOffensiveMeleeAnim(payload.anim) then
            OnEnemySwingDetected(payload.model, payload.anim)
        end
    end
end

if CombatRemote and CombatRemote:IsA("RemoteEvent") then
    TrackConn(CombatRemote.OnClientEvent:Connect(OnCombatClientEvent))
end

-- Hook existing CombatRemote.OnClientEvent listeners for AntiStun & Fast Recovery
local HookedClientCallbacks = {}
pcall(function()
    if typeof(getconnections) == "function" and typeof(hookfunction) == "function" and CombatRemote then
        local newcc = newcclosure or function(f) return f end
        for _, conn in ipairs(getconnections(CombatRemote.OnClientEvent)) do
            local fn = conn.Function
            if fn and fn ~= OnCombatClientEvent and not HookedClientCallbacks[fn] then
                pcall(function()
                    local origFn
                    origFn = hookfunction(fn, newcc(function(evType, data, ...)
                        if (Config.NoHitEffect or Config.BatFastRecovery) and evType == "actionLock" and type(data) == "table" then
                            if Config.NoHitEffect and IsDamageOrStaggerAnim(data.rmClip) then
                                data.knockbackVel = Vector3.zero
                                data.duration = 0
                                data.rmScale = 0
                                local now = os.clock()
                                if (now - LastStunRecoverTime) >= 0.28 and CombatRemote then
                                    LastStunRecoverTime = now
                                    task.defer(function()
                                        pcall(function() CombatRemote:FireServer("stunRecover", {}) end)
                                    end)
                                end
                                return origFn(evType, data, ...)
                            end
                            if Config.BatFastRecovery and type(data.rmClip) == "string" and string.sub(data.rmClip, 1, 3) == "Bat" then
                                local dur = tonumber(data.duration) or 1.25
                                if dur > 0.90 then
                                    local copy = {}
                                    for k, v in pairs(data) do copy[k] = v end
                                    copy.duration = math.max(0.90, dur * 0.80)
                                    return origFn(evType, copy, ...)
                                end
                            end
                        end
                        return origFn(evType, data, ...)
                    end))
                    if type(origFn) == "function" then
                        HookedClientCallbacks[fn] = origFn
                    end
                end)
            end
        end
    end
end)

-- Outgoing __namecall Hook (Supports Re-Execution Safely via getgenv()._ProScriptSaimaiNamecall)
pcall(function()
    if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
        local newcc = newcclosure or function(f) return f end
        local chk = checkcaller or function() return false end
        local setnc = setnamecallmethod

        local function FireCombatDirect(remoteObj, origCall, ...)
            if RawFireServer then
                return RawFireServer(remoteObj, ...)
            end
            if setnc then setnc("FireServer") end
            return origCall(remoteObj, ...)
        end

        local function NamecallHandler(origCall, self, ...)
            -- 1. Anti ClientGuard Flag Drop
            if Config.BlockGuardFlags and typeof(self) == "Instance" and self.Name == "SaimaiIntegrityPulse" then
                local firstArg = select(1, ...)
                if firstArg == "flag" then
                    local reason, code = select(2, ...)
                    local isClockPulse = (reason == "tamper" and type(code) == "string" and string.match(code, "^ck:%d+$") ~= nil)
                    if not isClockPulse then
                        return nil
                    end
                end
            end

            -- 2. CombatRemote Protocol Enhancer
            if self == CombatRemote then
                local argCount = select("#", ...)
                local args = {...}
                local cmd = args[1]

                if cmd == "attack" then
                    local char = LocalPlayer.Character
                    local weapon = char and char:GetAttribute("SaimaiWeapon")
                    local rawTarget = (type(args[2]) == "table") and args[2].target or nil

                    if weapon == "bat" then
                        local antiHealTarget = Config.BatAntiHealM90 and FindHealingOrRevivingTarget(MaxTargetScanRange) or nil
                        local chosenTarget = antiHealTarget or FindBestAimTarget(MaxTargetScanRange) or rawTarget

                        local newPayload, moveSpec = BuildBatAttackPayload(args[2], chosenTarget, antiHealTarget ~= nil)
                        local clipId = (moveSpec and moveSpec.id) or (char and GetActiveActionName(char)) or Config.BatSelectedMove

                        if Config.MultiTargetRetarget then
                            RetargetState = {
                                target1 = chosenTarget,
                                hitTargets = {},
                                clip = clipId,
                                startedAt = os.clock(),
                                retargetCount = 0,
                                retargetedTo = nil,
                                retargetEndAt = 0
                            }
                        end

                        local critState = nil
                        if IsCritEnabledAndActive() or Config.SmartCombat then
                            critState = BeginSwingCritState(clipId)
                        end

                        if newPayload then
                            args[2] = newPayload
                        end

                        if chosenTarget and moveSpec and moveSpec.boostSpin then
                            task.defer(function()
                                pcall(function()
                                    CombatRemote:FireServer("spinBoostEngage", {target = chosenTarget})
                                end)
                            end)
                        end

                        if chosenTarget and Config.BatHeadMagnet then
                            local now = os.clock()
                            BatMagnetState = {target = chosenTarget, startedAt = now, expiresAt = now + 0.65}
                        end

                        if critState then
                            SpawnHeadCritDelivery(chosenTarget, clipId, critState)
                        end

                        return FireCombatDirect(self, origCall, table.unpack(args, 1, math.max(argCount, 2)))
                    end
                elseif cmd == "meleeContact" or cmd == "batHeadCrit" then
                    local data = (type(args[2]) == "table") and args[2] or nil
                    local hitTarget = data and data.target or nil
                    local nonce = data and tonumber(data.swingNonce) or CurrentSwingNonce

                    if cmd == "batHeadCrit" then
                        local char = LocalPlayer.Character
                        local actName = char and GetActiveActionName(char) or ""
                        local st = GetSwingCritState(nonce, actName)
                        if st and st.headCritSent then
                            return nil
                        end
                        if st then
                            st.headCritSent = true
                        end
                    end

                    if Config.MultiTargetRetarget and typeof(hitTarget) == "Instance" and not IsTargetInvulnerable(hitTarget) and not IsAllyOrFriend(hitTarget) then
                        pcall(TriggerDoubleSwingRetarget, hitTarget)
                    end

                    if Config.ClientSkinEnabled and typeof(hitTarget) == "Instance" and not IsAllyOrFriend(hitTarget) then
                        pcall(TriggerBatKillFxOnTarget, hitTarget)
                    end

                    -- Rewrite regular body meleeContact into verified batHeadCrit!
                    if cmd == "meleeContact" and (IsCritEnabledAndActive() or Config.SmartCombat) and data then
                        local ok, critPayload = pcall(function()
                            local myChar, _, myHrp = GetMyCharacter()
                            if not myChar or myChar:GetAttribute("SaimaiWeapon") ~= "bat" then return nil end
                            local tgt = data.target
                            if not tgt or not tgt.Parent or IsTargetInvulnerable(tgt) or IsAllyOrFriend(tgt) or IsTargetDodgingOrCountering(tgt) then
                                return nil
                            end
                            local actName = GetActiveActionName(myChar)
                            local st = GetSwingCritState(nonce, actName)
                            if not st or not st.critAllowed or st.headCritSent then
                                return nil
                            end
                            local activeClip = (st.clipName ~= "") and st.clipName or actName
                            if BatMovesWithoutCrit[activeClip] then return nil end

                            local minDist, vertHeadDiff, hitPt, _, horizDist, rootYDiff, facingDot = ComputeHeadCritGeometry(myChar, myHrp, tgt, 0.04)
                            local maxServerRange = (activeClip == "BatShortM180") and 5.8 or 5.5
                            local allowedRange = math.clamp(tonumber(Config.HeadCritRange) or maxServerRange, 1, maxServerRange)
                            local maxRootY = (activeClip == "BatShort180" or activeClip == "BatShortM180") and 4.0 or 2.05

                            if minDist and vertHeadDiff <= 4.6 and rootYDiff >= -2.6 and rootYDiff <= maxRootY and horizDist <= allowedRange and facingDot >= 0.173648 then
                                st.headCritSent = true
                                return {
                                    target = tgt,
                                    swingNonce = nonce,
                                    hitPt = hitPt
                                }
                            end
                            return nil
                        end)

                        if ok and critPayload then
                            args[1] = "batHeadCrit"
                            args[2] = critPayload
                            return FireCombatDirect(self, origCall, table.unpack(args, 1, math.max(argCount, 2)))
                        end
                    end
                elseif cmd == "stance" and type(args[2]) == "table" then
                    MovementStateCache.moving = args[2].moving == true
                    MovementStateCache.stealth = args[2].stealth == true
                    MovementStateCache.locoMode = (type(args[2].locoMode) == "string") and args[2].locoMode or "still"
                    MovementStateCache.updatedAt = os.clock()

                    if Config.StiffHead then
                        local stanceCopy = {}
                        for k, v in pairs(args[2]) do stanceCopy[k] = v end
                        stanceCopy.aiming = true
                        args[2] = stanceCopy
                        return FireCombatDirect(self, origCall, table.unpack(args, 1, math.max(argCount, 2)))
                    end
                end

                return FireCombatDirect(self, origCall, ...)
            end

            if setnc then setnc("FireServer") end
            return origCall(self, ...)
        end

        local existingHook = getgenv and getgenv()._ProScriptSaimaiNamecall
        if existingHook and existingHook.hooked and type(existingHook.orig) == "function" then
            existingHook.handler = NamecallHandler
        else
            local hookObj = {hooked = false, orig = nil, handler = NamecallHandler}
            local ok, origFn = pcall(function()
                return hookmetamethod(game, "__namecall", newcc(function(self, ...)
                    local method = getnamecallmethod()
                    if chk() or method ~= "FireServer" or not hookObj.handler then
                        return hookObj.orig(self, ...)
                    end
                    return hookObj.handler(hookObj.orig, self, ...)
                end))
            end)
            if ok and type(origFn) == "function" then
                hookObj.orig = origFn
                hookObj.hooked = true
                if getgenv then
                    getgenv()._ProScriptSaimaiNamecall = hookObj
                end
            end
        end
    end
end)

do
-- ==========================================
-- ANTI-ADMIN & STREAMER MODE ENGINE
-- ==========================================
local AdminConns = {}
local AdminCheckToken = 0
local AdminFlagged = false
local KnownAdmins = {}

SetAntiAdminEnabled = function(enabled)
    Config.AntiAdminLeave = enabled == true
    AdminCheckToken = AdminCheckToken + 1
    for _, c in ipairs(AdminConns) do
        if c and c.Connected then pcall(function() c:Disconnect() end) end
    end
    table.clear(AdminConns)
    if not Config.AntiAdminLeave then
        AdminFlagged = false
        return
    end
    AdminFlagged = false
    local token = AdminCheckToken

    local function TriggerAdminLeave(reason)
        if not Config.AntiAdminLeave or AdminFlagged or token ~= AdminCheckToken then return end
        AdminFlagged = true
        pcall(function()
            LocalPlayer:Kick("[เรื่องโปร Hub • Anti-Admin] " .. tostring(reason))
        end)
    end

    local function InspectPlayer(plr)
        if not Config.AntiAdminLeave or AdminFlagged or not plr or plr == LocalPlayer then return end
        local role = plr:GetAttribute("Role") or plr:GetAttribute("Rank") or ""
        local roleLower = string.lower(tostring(role))
        if string.find(roleLower, "admin") or string.find(roleLower, "mod") or string.find(roleLower, "staff") or string.find(roleLower, "owner") or string.find(roleLower, "dev") then
            TriggerAdminLeave("พบทีมงานในห้อง: " .. plr.Name)
            return
        end
        if plr:GetAttribute("IsAdmin") == true or plr:GetAttribute("IsStaff") == true then
            TriggerAdminLeave("พบแอดมิน: " .. plr.Name)
            return
        end
        if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
            local uid = plr.UserId
            if KnownAdmins[uid] == true then
                TriggerAdminLeave("พบยศผู้ดูแลกลุ่ม: " .. plr.Name)
            elseif KnownAdmins[uid] == nil then
                KnownAdmins[uid] = false
                task.spawn(function()
                    local ok, rank = pcall(function() return plr:GetRankInGroup(game.CreatorId) end)
                    if ok and rank and rank >= 254 then
                        KnownAdmins[uid] = true
                        if Config.AntiAdminLeave and token == AdminCheckToken then
                            TriggerAdminLeave("พบยศกลุ่ม " .. tostring(rank) .. ": " .. plr.Name)
                        end
                    end
                end)
            end
        end
    end

    for _, p in ipairs(Players:GetPlayers()) do
        InspectPlayer(p)
    end
    table.insert(AdminConns, Players.PlayerAdded:Connect(InspectPlayer))
end

local StreamerConns = {}
local StreamerOriginals = setmetatable({}, {__mode = "k"})

SetStreamerModeEnabled = function(enabled)
    Config.StreamerMode = enabled == true
    for _, c in ipairs(StreamerConns) do
        if c and c.Connected then pcall(function() c:Disconnect() end) end
    end
    table.clear(StreamerConns)

    if not Config.StreamerMode then
        for obj, origText in pairs(StreamerOriginals) do
            if obj and obj.Parent and (obj:IsA("TextLabel") or obj:IsA("TextButton")) then
                pcall(function() obj.Text = origText end)
            end
        end
        table.clear(StreamerOriginals)
        return
    end

    local function MaskTextObject(obj)
        if not Config.StreamerMode or not obj or not obj.Parent then return end
        if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return end
        if obj:IsDescendantOf(ScreenGui) then return end
        local txt = obj.Text
        if type(txt) ~= "string" or txt == "" then return end
        if not StreamerOriginals[obj] then
            StreamerOriginals[obj] = txt
        end
        local masked = txt
        masked = string.gsub(masked, LocalPlayer.Name, "ProScript_User")
        if LocalPlayer.DisplayName ~= "" then
            masked = string.gsub(masked, LocalPlayer.DisplayName, "ProScript_User")
        end
        masked = string.gsub(masked, tostring(LocalPlayer.UserId), "0001")
        masked = string.gsub(masked, "(ห้อง%s*#%s*)%d+", "%100")
        masked = string.gsub(masked, "(Room%s*#%s*)%d+", "%100")
        if string.match(masked, "^%d%d?:%d%d$") then masked = "99:99" end
        if string.match(masked, "^%d%d?/%d%d?/%d%d%d?%d?$") then masked = "99/99/99" end
        if masked ~= txt then
            pcall(function() obj.Text = masked end)
        end
    end

    for _, gui in ipairs({PlayerGui, CoreGui}) do
        pcall(function()
            for _, d in ipairs(gui:GetDescendants()) do
                MaskTextObject(d)
            end
            table.insert(StreamerConns, gui.DescendantAdded:Connect(MaskTextObject))
        end)
    end
end

end

-- ==========================================
-- CHARACTER HOOKS & INPUT LISTENERS
-- ==========================================
local isSlideKeyHeld = false

TrackConn(LocalPlayer.Idled:Connect(function()
    if Config.AntiAFK then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end))

TrackConn(UserInputService.JumpRequest:Connect(function()
    if Config.InfiniteJump then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end))

TrackConn(UserInputService.InputBegan:Connect(function(input, gp)
    if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
        isSlideKeyHeld = true
    end
    if input.KeyCode == Config.CritHoldKey then
        isCritKeyHeld = true
    end
    if not gp and input.UserInputType == Enum.UserInputType.Keyboard then
        if input.KeyCode == Config.StiffToggleKey then
            ToggleStiffHead.Set(not Config.StiffHead)
        end
    end
end))

TrackConn(UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
        isSlideKeyHeld = false
    end
    if input.KeyCode == Config.CritHoldKey then
        isCritKeyHeld = false
    end
end))

TrackConn(LocalPlayer:GetAttributeChangedSignal("SaimaiInfStamina"):Connect(function()
    if Config.InfStamina and LocalPlayer:GetAttribute("SaimaiInfStamina") ~= true then
        pcall(function() LocalPlayer:SetAttribute("SaimaiInfStamina", true) end)
    end
end))

local function SetupCharacter(char)
    if not char then return end
    ShoulderGuardState = nil
    RestoreAutoRotate()

    if Config.InfStamina then
        pcall(function() LocalPlayer:SetAttribute("SaimaiInfStamina", true) end)
    end

    if Config.StiffHead then
        task.delay(0.25, function()
            if Config.StiffHead and LocalPlayer.Character == char then
                LastStanceSyncTime = os.clock()
                SyncStanceToServer(true)
            end
        end)
    end

    if Config.ClientSkinEnabled then
        task.defer(ApplyEquippedBatSkin)
    end

    TrackConn(char.ChildAdded:Connect(function(child)
        if child:IsA("Model") and child.Name == "SaimaiBat" and Config.ClientSkinEnabled then
            WeldBatSkinToModel(child)
        end
    end))

    TrackConn(char:GetAttributeChangedSignal("SaimaiWeapon"):Connect(function()
        if Config.ClientSkinEnabled and LocalPlayer.Character == char then
            task.defer(ApplyEquippedBatSkin)
        end
    end))

    TrackConn(char:GetAttributeChangedSignal("SaimaiDead"):Connect(function()
        if Config.ClientSkinEnabled and LocalPlayer.Character == char and char:GetAttribute("SaimaiDead") ~= true then
            task.defer(ApplyEquippedBatSkin)
        end
    end))
end

if LocalPlayer.Character then
    SetupCharacter(LocalPlayer.Character)
end
TrackConn(LocalPlayer.CharacterAdded:Connect(SetupCharacter))

-- ==========================================
-- HEARTBEAT LOOP: STIFF HEAD, BAT HEAD MAGNET, AUTO SURVIVAL & SMART COMBAT
-- ==========================================
TrackConn(RunService.Heartbeat:Connect(function(dt)
    local now = os.clock()
    local char, hum, hrp = GetMyCharacter()
    if not char or not hum or not hrp then return end

    local isAttacking = char:GetAttribute("SaimaiAttacking") == true
    local swapLock = tonumber(LocalPlayer:GetAttribute("SaimaiClientSwapLock")) or 0

    -- 1. Stiff Head Stance Sync (Keeps aiming = true for shoulder guard reduction)
    if Config.StiffHead and (now - LastStanceSyncTime) >= 0.45 then
        if not isAttacking and char:GetAttribute("SaimaiAiming") ~= true and swapLock <= now then
            LastStanceSyncTime = now
            SyncStanceToServer(true)
        end
    end

    -- 2. No Heal/Armor Animation Lock
    if Config.NoHealArmorAnim then
        if char:GetAttribute("Saimai_IdleAnim") == "HealKneel" then
            StopActionLayer(char, "idle", 0.03)
        end
        if GetActiveActionName(char) == "ArmorEquip" then
            StopActionLayer(char, "action", 0.03)
        end
        if char:GetAttribute("SaimaiKneelFaceCF") ~= nil then
            char:SetAttribute("SaimaiKneelFaceCF", nil)
        end
    end

    -- 3. Auto Heal & Auto Armor
    if (Config.AutoHeal or Config.AutoArmor) and not isAttacking and swapLock <= now then
        local didHeal = false
        if Config.AutoHeal and (now - LastHealTime) >= 1.0 then
            if hum.Health <= Config.AutoHealThreshold then
                LastHealTime = now
                didHeal = true
                pcall(function() if CombatRemote then CombatRemote:FireServer("heal", {}) end end)
            end
        end
        if Config.AutoArmor and not didHeal and (now - LastArmorTime) >= 1.0 then
            local armorVal = tonumber(LocalPlayer:GetAttribute("Armor")) or tonumber(char:GetAttribute("SaimaiArmor")) or 0
            if armorVal <= Config.AutoArmorThreshold then
                LastArmorTime = now
                pcall(function() if CombatRemote then CombatRemote:FireServer("useArmor", {}) end end)
            end
        end
    end

    -- 4. Anti Stun (Cancel Stagger/Dmg animations & fire stunRecover)
    if Config.NoHitEffect then
        if hum.PlatformStand and not Config.FlyMode then
            hum.PlatformStand = false
        end
        local actName = GetActiveActionName(char)
        local staggerUntil = tonumber(char:GetAttribute("SaimaiStaggerUntil")) or 0
        if staggerUntil > 0 or IsDamageOrStaggerAnim(actName) then
            if IsDamageOrStaggerAnim(actName) then
                StopActionLayer(char, "action", 0.05)
            end
            if (now - LastStunRecoverTime) >= 0.28 and CombatRemote then
                LastStunRecoverTime = now
                task.defer(function()
                    pcall(function() CombatRemote:FireServer("stunRecover", {}) end)
                end)
            end
        end
    end

    -- 5. Double Swing Retarget Lunge
    if Config.MultiTargetRetarget and RetargetState then
        if (now - RetargetState.startedAt) > 1.35 then
            RetargetState = nil
        elseif isAttacking then
            if not RetargetState.retargetedTo and RetargetState.retargetCount < 1 and RetargetState.target1 then
                local t1 = RetargetState.target1
                local t1Hum = t1.Parent and t1:FindFirstChildOfClass("Humanoid")
                if not t1.Parent or not t1Hum or t1Hum.Health <= 0 then
                    TriggerDoubleSwingRetarget(t1)
                end
            end
            local rt = RetargetState.retargetedTo
            if rt then
                local ok = IsValidTargetInRange(rt, char, hrp.Position, 22)
                local rtHrp = ok and rt:FindFirstChild("HumanoidRootPart") or nil
                if not rtHrp or now > RetargetState.retargetEndAt or math.abs(rtHrp.Position.Y - hrp.Position.Y) > 7 then
                    RetargetState.retargetedTo = nil
                else
                    local toRt = (rtHrp.Position - hrp.Position) * Vector3.new(1, 0, 1)
                    local d = toRt.Magnitude
                    local stepDt = math.clamp(dt or 0.016, 0.001, 0.05)
                    if d > 3.0 then
                        local pull = math.min(d - 2.6, 22 * stepDt)
                        local nextPos = hrp.Position + toRt.Unit * pull
                        hrp.CFrame = CFrame.lookAt(nextPos, Vector3.new(rtHrp.Position.X, nextPos.Y, rtHrp.Position.Z))
                    elseif d > 0.25 then
                        hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(rtHrp.Position.X, hrp.Position.Y, rtHrp.Position.Z))
                    end
                end
            end
        end
    else
        RetargetState = nil
    end

    -- 6. Non-Sway Bat Head Magnet (Active ONLY during swings, stops at 2.95 studs!)
    if Config.BatHeadMagnet then
        local weapon = char:GetAttribute("SaimaiWeapon")
        local magnetWindow = (weapon == "bat") and (isAttacking or (BatMagnetState and now <= BatMagnetState.expiresAt))
        local isRetargeting = Config.MultiTargetRetarget and RetargetState and RetargetState.retargetedTo ~= nil

        if not magnetWindow or isRetargeting then
            if not magnetWindow then BatMagnetState = nil end
        else
            local tgt = BatMagnetState and BatMagnetState.target or nil
            if tgt and not IsValidTargetInRange(tgt, char, hrp.Position, 22) then
                tgt = nil
            end
            if not tgt then
                tgt = (Config.BatAntiHealM90 and FindHealingOrRevivingTarget(MaxTargetScanRange)) or FindBestAimTarget(MaxTargetScanRange)
                if tgt then
                    BatMagnetState = {target = tgt, startedAt = now, expiresAt = now + 0.55}
                end
            end

            if tgt and not IsTargetInvulnerable(tgt) and not IsAllyOrFriend(tgt) then
                local head = tgt:FindFirstChild("Head") or tgt:FindFirstChild("HumanoidRootPart")
                if head and head:IsA("BasePart") and math.abs(head.Position.Y - hrp.Position.Y) <= 6.5 then
                    local vel = head.AssemblyLinearVelocity
                    local predHead = head.Position + Vector3.new(vel.X, 0, vel.Z) * 0.06
                    local flatVec = Vector3.new(predHead.X - hrp.Position.X, 0, predHead.Z - hrp.Position.Z)
                    local d = flatVec.Magnitude
                    local stepDt = math.clamp(dt or 0.016, 0.001, 0.05)

                    if d > 3.2 and d <= MaxTargetScanRange then
                        local pull = math.min(d - 2.95, 26 * stepDt, 1.2)
                        local nextPos = hrp.Position + flatVec.Unit * pull
                        hrp.CFrame = CFrame.lookAt(nextPos, Vector3.new(predHead.X, nextPos.Y, predHead.Z))
                    elseif d > 0.3 then
                        hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(predHead.X, hrp.Position.Y, predHead.Z))
                    end
                end
            else
                BatMagnetState = nil
            end
        end
    else
        BatMagnetState = nil
    end

    -- 7. Smart Combat (Auto Bat Tactics)
    if Config.SmartCombat and not isAttacking and char:GetAttribute("SaimaiWeapon") == "bat" and (now - LastSmartBatTime) >= 0.06 then
        LastSmartBatTime = now
        local recoveryCd = Config.BatFastRecovery and 1.05 or 1.38
        if (now - LastAutoSwingTime) >= recoveryCd then
            local antiHealTgt = Config.BatAntiHealM90 and FindHealingOrRevivingTarget(19.5) or nil
            local target = antiHealTgt or FindBestAimTarget(19.5)
            if target and not IsTargetDodgingOrCountering(target) then
                local tHrp = target:FindFirstChild("HumanoidRootPart")
                local tHum = target:FindFirstChildOfClass("Humanoid")
                if tHrp and tHum and math.abs(tHrp.Position.Y - hrp.Position.Y) <= 7 then
                    local dist = ((tHrp.Position - hrp.Position) * Vector3.new(1, 0, 1)).Magnitude
                    if dist <= 19.5 then
                        LastAutoSwingTime = now
                        local chosenMove = BatMoveDefinitions.BatShortM180
                        if antiHealTgt then
                            chosenMove = BatMoveDefinitions.BatShortM90
                        elseif target:GetAttribute("SaimaiRagdoll") == true and dist <= 10 then
                            chosenMove = BatMoveDefinitions.BatGroundSpot
                        elseif dist > 16.5 then
                            chosenMove = BatMoveDefinitions.BatRunAttackLong
                        elseif dist > 12.5 then
                            chosenMove = BatMoveDefinitions.BatShort180
                        elseif dist <= 6 and tHum.Health <= 35 then
                            chosenMove = BatMoveDefinitions.BatRunAttack
                        end

                        local flatDir = (tHrp.Position - hrp.Position) * Vector3.new(1, 0, 1)
                        local dirUnit = (flatDir.Magnitude > 0.01) and flatDir.Unit or hrp.CFrame.LookVector
                        local st = BeginSwingCritState(chosenMove.id)
                        BatMagnetState = {target = target, startedAt = now, expiresAt = now + 0.65}

                        if CombatRemote then
                            CombatRemote:FireServer("attack", {
                                rmbHeld = chosenMove.aiming,
                                shiftHeld = chosenMove.shiftHeld,
                                stealth = chosenMove.stealth == true,
                                spinDir = chosenMove.spinDir,
                                boostSpin = chosenMove.boostSpin,
                                moveState = chosenMove.moveState,
                                moveDir = dirUnit,
                                target = target,
                                camLook = dirUnit
                            })
                            if chosenMove.boostSpin then
                                task.defer(function()
                                    pcall(function() CombatRemote:FireServer("spinBoostEngage", {target = target}) end)
                                end)
                            end
                        end
                        SpawnHeadCritDelivery(target, chosenMove.id, st)
                    end
                end
            end
        end
    end
end))

-- ==========================================
-- SMOOTH CAMERA HEAD LOCK (EXPONENTIAL DAMPING, FRIEND/TEAM SAFE)
-- ==========================================
RunService:BindToRenderStep("ProScriptSaimaiCamLock", Enum.RenderPriority.Camera.Value + 5, function(dt)
    if not Config.HeadCamLock then
        CamLockTarget = nil
        CamLockLookVec = nil
        return
    end
    Camera = Workspace.CurrentCamera
    if not Camera then return end

    local char, hum, hrp = GetMyCharacter()
    if not char or not hum or not hrp then
        CamLockTarget = nil
        CamLockLookVec = nil
        return
    end

    local hasBat = (char:GetAttribute("SaimaiWeapon") == "bat") or (char:FindFirstChild("SaimaiBat") ~= nil)
    if not hasBat then
        CamLockTarget = nil
        CamLockLookVec = nil
        return
    end

    local now = os.clock()
    local target = nil
    if BatMagnetState and BatMagnetState.target and now <= BatMagnetState.expiresAt then
        if IsValidTargetInRange(BatMagnetState.target, char, hrp.Position, CamLockMaxRange) and BatMagnetState.target:FindFirstChild("Head") then
            target = BatMagnetState.target
        end
    end
    if not target and CamLockTarget then
        if IsValidTargetInRange(CamLockTarget, char, hrp.Position, CamLockMaxRange) and CamLockTarget:FindFirstChild("Head") then
            target = CamLockTarget
        end
    end
    if not target then
        local camLook = Camera.CFrame.LookVector
        local bestScore = math.huge
        ForEachTarget(function(cand)
            local ok, dist = IsValidTargetInRange(cand, char, hrp.Position, CamLockMaxRange)
            if not ok then return end
            local head = cand:FindFirstChild("Head")
            if not head or not head:IsA("BasePart") then return end
            local toHead = head.Position - Camera.CFrame.Position
            if toHead.Magnitude < 0.8 then return end
            local dot = math.clamp(camLook:Dot(toHead.Unit), -1, 1)
            local score = dist - dot * 6.5
            if score < bestScore then
                bestScore = score
                target = cand
            end
        end)
    end

    CamLockTarget = target
    if not target then
        CamLockLookVec = nil
        return
    end

    local head = target:FindFirstChild("Head")
    if not head or not head:IsA("BasePart") then
        CamLockTarget = nil
        CamLockLookVec = nil
        return
    end

    local camPos = Camera.CFrame.Position
    local toHead = head.Position - camPos
    local dist = toHead.Magnitude
    if dist <= 0.8 then return end

    local unit = toHead / dist
    if math.abs(unit.Y) > 0.96 then
        unit = Vector3.new(unit.X, math.sign(unit.Y) * 0.96, unit.Z).Unit
    end
    if not CamLockLookVec or CamLockLookVec.Magnitude < 0.01 then
        CamLockLookVec = Camera.CFrame.LookVector
    end

    local stepDt = math.clamp(dt or 0.016667, 0.001, 0.05)
    local speed = (BatMagnetState and BatMagnetState.target == target and now <= BatMagnetState.expiresAt) and 24 or Config.CamLockSmooth
    local alpha = 1 - math.exp(-speed * stepDt)
    local lerped = CamLockLookVec:Lerp(unit, alpha)
    CamLockLookVec = (lerped.Magnitude > 0.01) and lerped.Unit or unit

    Camera.CFrame = CFrame.lookAt(camPos, camPos + CamLockLookVec * 6)
end)

do
-- ==========================================
-- 2D ESP OVERLAY SYSTEM (PLAYERS + BOTS/DUMMIES + LOOT)
-- ==========================================
local ESPContainer = Instance.new("Frame")
ESPContainer.Name = "ProScriptESPContainer"
ESPContainer.Parent = ScreenGui
ESPContainer.BackgroundTransparency = 1
ESPContainer.Size = UDim2.new(1, 0, 1, 0)
ESPContainer.ZIndex = 1

local EntityESPCache = {}

local function CreateEntityESPUI(keyModel)
    local holder = Instance.new("Frame")
    holder.Name = "ESP_Item"
    holder.Parent = ESPContainer
    holder.BackgroundTransparency = 1
    holder.Size = UDim2.new(1, 0, 1, 0)
    holder.Visible = false

    local box = Instance.new("Frame")
    box.Name = "Box"
    box.Parent = holder
    box.BackgroundColor3 = Config.ESPColor
    box.BackgroundTransparency = 1
    box.BorderSizePixel = 0
    box.Visible = false

    local boxStroke = Instance.new("UIStroke")
    boxStroke.Color = Config.ESPColor
    boxStroke.Thickness = Config.ESPThickness
    boxStroke.Parent = box

    local corners = {}
    local cornerSpecs = {
        {Anchor = Vector2.new(0, 0), Pos = UDim2.new(0, 0, 0, 0), IsHoriz = true},
        {Anchor = Vector2.new(0, 0), Pos = UDim2.new(0, 0, 0, 0), IsHoriz = false},
        {Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, 0, 0, 0), IsHoriz = true},
        {Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, 0, 0, 0), IsHoriz = false},
        {Anchor = Vector2.new(0, 1), Pos = UDim2.new(0, 0, 1, 0), IsHoriz = true},
        {Anchor = Vector2.new(0, 1), Pos = UDim2.new(0, 0, 1, 0), IsHoriz = false},
        {Anchor = Vector2.new(1, 1), Pos = UDim2.new(1, 0, 1, 0), IsHoriz = true},
        {Anchor = Vector2.new(1, 1), Pos = UDim2.new(1, 0, 1, 0), IsHoriz = false}
    }

    for _, spec in ipairs(cornerSpecs) do
        local line = Instance.new("Frame")
        line.Parent = box
        line.AnchorPoint = spec.Anchor
        line.Position = spec.Pos
        line.BackgroundColor3 = Config.ESPColor
        line.BorderSizePixel = 0
        line.Visible = false
        table.insert(corners, {Frame = line, IsHoriz = spec.IsHoriz})
    end

    local hbBg = Instance.new("Frame")
    hbBg.Name = "HealthBG"
    hbBg.Parent = box
    hbBg.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    hbBg.BorderSizePixel = 0
    hbBg.Position = UDim2.new(0, -7, 0, 0)
    hbBg.Size = UDim2.new(0, 3, 1, 0)
    hbBg.Visible = false

    local hbFill = Instance.new("Frame")
    hbFill.Name = "Fill"
    hbFill.Parent = hbBg
    hbFill.BackgroundColor3 = Theme.AccentLight
    hbFill.BorderSizePixel = 0
    hbFill.AnchorPoint = Vector2.new(0, 1)
    hbFill.Position = UDim2.new(0, 0, 1, 0)
    hbFill.Size = UDim2.new(1, 0, 1, 0)

    local hpText = Instance.new("TextLabel")
    hpText.Name = "HPText"
    hpText.Parent = hbBg
    hpText.BackgroundTransparency = 1
    hpText.Position = UDim2.new(0, -34, 0, -4)
    hpText.Size = UDim2.new(0, 30, 0, 12)
    hpText.Font = Typography.FontBold
    hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
    hpText.TextStrokeTransparency = 0.2
    hpText.TextSize = 10
    hpText.TextXAlignment = Enum.TextXAlignment.Right
    hpText.Text = "100%"

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Name = "NameDist"
    nameLbl.Parent = box
    nameLbl.BackgroundTransparency = 1
    nameLbl.Position = UDim2.new(0.5, -110, 0, -19)
    nameLbl.Size = UDim2.new(0, 220, 0, 16)
    nameLbl.Font = Typography.FontBold
    nameLbl.TextColor3 = Theme.TextPrimary
    nameLbl.TextStrokeTransparency = 0.15
    nameLbl.TextSize = 12
    nameLbl.Visible = false

    local wepLbl = Instance.new("TextLabel")
    wepLbl.Name = "WeaponLbl"
    wepLbl.Parent = box
    wepLbl.BackgroundTransparency = 1
    wepLbl.Position = UDim2.new(0.5, -100, 1, 3)
    wepLbl.Size = UDim2.new(0, 200, 0, 15)
    wepLbl.Font = Typography.FontMedium
    wepLbl.TextColor3 = Color3.fromRGB(230, 240, 235)
    wepLbl.TextStrokeTransparency = 0.2
    wepLbl.TextSize = 11
    wepLbl.Visible = false

    local headDot = Instance.new("Frame")
    headDot.Name = "HeadDot"
    headDot.Parent = holder
    headDot.AnchorPoint = Vector2.new(0.5, 0.5)
    headDot.BackgroundColor3 = Config.ESPColor
    headDot.BackgroundTransparency = 0.2
    headDot.Size = UDim2.new(0, 8, 0, 8)
    headDot.Visible = false

    local headDotCorner = Instance.new("UICorner")
    headDotCorner.CornerRadius = UDim.new(1, 0)
    headDotCorner.Parent = headDot

    local tracer = Instance.new("Frame")
    tracer.Name = "Tracer"
    tracer.Parent = holder
    tracer.AnchorPoint = Vector2.new(0.5, 0.5)
    tracer.BackgroundColor3 = Config.ESPColor
    tracer.BorderSizePixel = 0
    tracer.Visible = false

    EntityESPCache[keyModel] = {
        Holder = holder,
        Box = box,
        BoxStroke = boxStroke,
        Corners = corners,
        HealthBG = hbBg,
        HealthFill = hbFill,
        HPText = hpText,
        NameLbl = nameLbl,
        WeaponLbl = wepLbl,
        HeadDot = headDot,
        Tracer = tracer
    }
end

local function GetActiveESPColor(plr, isNPC)
    if Config.ESPRainbow then
        return Color3.fromHSV((tick() * 0.28) % 1, 0.85, 1)
    elseif isNPC then
        return Color3.fromRGB(255, 185, 65)
    elseif Config.ESPUseTeamColor and plr and plr.TeamColor then
        return plr.TeamColor.Color
    end
    return Config.ESPColor
end

-- ==========================================
-- MAIN RENDER STEPPED LOOP: SHOULDER TURN, MOVEMENT & ESP
-- ==========================================
local FlyBV, FlyBG = nil, nil
local LastStatusUpdate = 0

RunService:BindToRenderStep("ProScriptSaimaiRender", Enum.RenderPriority.Character.Value + 5, function(dt)
    Camera = Workspace.CurrentCamera
    if not Camera then return end

    local myChar = LocalPlayer.Character
    local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

    -- Live Status Banner Update
    if tick() - LastStatusUpdate > 0.35 then
        LastStatusUpdate = tick()
        local wepAttr = myChar and myChar:GetAttribute("SaimaiWeapon") or "none"
        local wName = (wepAttr == "bat") and "ไม้พลู (พร้อมคริ)" or ((wepAttr == "knife") and "ปากฉลาม" or "มือเปล่า")
        local aimTgt = FindBestAimTarget(MaxTargetScanRange)
        local tName = "ไม่มีเป้าในระยะ"
        if aimTgt and myHrp and aimTgt:FindFirstChild("HumanoidRootPart") then
            local d = (aimTgt.HumanoidRootPart.Position - myHrp.Position).Magnitude
            tName = string.format("%s (%.1f studs)", aimTgt.Name, d)
        end
        CritStatusBanner.SetText(string.format("%s | เป้า: %s", wName, tName))
    end

    -- Optional Shoulder Turn (Only active if AutoShoulderTurn is explicitly enabled)
    if Config.StiffHead and Config.AutoShoulderTurn and ShoulderGuardState and myChar and myHum and myHrp and myHum.Health > 0 then
        local now = os.clock()
        local isAtk = myChar:GetAttribute("SaimaiAttacking") == true
        local act = GetActiveActionName(myChar)
        if now > ShoulderGuardState.expiresAt or not ShoulderGuardState.model or not ShoulderGuardState.model.Parent
            or isAtk or act == "DodgeL" or act == "DodgeR" or act == "DodgeC" then
            ShoulderGuardState = nil
            RestoreAutoRotate()
        else
            local atkHrp = ShoulderGuardState.model:FindFirstChild("HumanoidRootPart")
            if atkHrp then
                local flat = Vector3.new(atkHrp.Position.X - myHrp.Position.X, 0, atkHrp.Position.Z - myHrp.Position.Z)
                if flat.Magnitude >= 0.1 and flat.Magnitude <= 10.5 then
                    if SavedHumRef ~= myHum then
                        RestoreAutoRotate()
                        SavedHumRef = myHum
                        SavedAutoRotate = myHum.AutoRotate
                    end
                    myHum.AutoRotate = false
                    local u = flat.Unit
                    local s = ShoulderGuardState.turnSign or 1
                    local sideVec = Vector3.new(-u.Z * s, 0, u.X * s)
                    local targetDir = (sideVec - u * 0.14).Unit
                    local stepDt = math.clamp(dt or 0.016, 0.001, 0.05)
                    local goalCF = CFrame.lookAt(myHrp.Position, myHrp.Position + targetDir)
                    myHrp.CFrame = CFrame.new(myHrp.Position) * myHrp.CFrame.Rotation:Lerp(goalCF.Rotation, math.clamp(stepDt * 8.2, 0, 1))
                else
                    ShoulderGuardState = nil
                    RestoreAutoRotate()
                end
            end
        end
    elseif SavedHumRef then
        RestoreAutoRotate()
    end

    -- Screen Flash Guard & Movement
    if myChar and myHum then
        if Config.NoScreenFlash then
            local menuBlur = Lighting:FindFirstChild("SaimaiMenuBlur")
            if menuBlur and menuBlur.Enabled then menuBlur.Enabled = false end
            local cc = Lighting:FindFirstChild("SaimaiColorCorrection")
            if cc and cc:IsA("ColorCorrectionEffect") and cc.TintColor.R > 0.95 and cc.TintColor.G < 0.75 then
                cc.TintColor = Color3.new(1, 1, 1)
            end
        end

        if Config.Noclip then
            for _, part in ipairs(myChar:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end

        if Config.SpeedBoost and not myHum.SeatPart then
            myHum.WalkSpeed = Config.WalkSpeed
        end

        if Config.HighJump then
            myHum.UseJumpPower = true
            myHum.JumpPower = Config.JumpPower
        end

        if Config.FastSlide and not myHum.SeatPart and myHum.MoveDirection.Magnitude > 0 and myHrp then
            local isSliding = isSlideKeyHeld
                or (myHum.HipHeight < 1.2 and myHum.RigType == Enum.HumanoidRigType.R15)
                or myHrp:FindFirstChildOfClass("BodyVelocity")
                or myHrp:FindFirstChildOfClass("LinearVelocity")
            if isSliding then
                local slideVec = myHum.MoveDirection * Config.SlideSpeed
                myHrp.AssemblyLinearVelocity = Vector3.new(slideVec.X, myHrp.AssemblyLinearVelocity.Y, slideVec.Z)
            end
        end

        if Config.FlyMode and myHrp then
            if not FlyBV or FlyBV.Parent ~= myHrp then
                FlyBV = Instance.new("BodyVelocity")
                FlyBV.Name = "ProScriptFlyBV"
                FlyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
                FlyBV.Velocity = Vector3.zero
                FlyBV.Parent = myHrp
            end
            if not FlyBG or FlyBG.Parent ~= myHrp then
                FlyBG = Instance.new("BodyGyro")
                FlyBG.Name = "ProScriptFlyBG"
                FlyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
                FlyBG.P = 9e4
                FlyBG.Parent = myHrp
            end
            myHum.PlatformStand = true
            FlyBG.CFrame = Camera.CFrame

            local moveDir = myHum.MoveDirection
            if moveDir.Magnitude > 0 then
                FlyBV.Velocity = (Camera.CFrame.LookVector * (moveDir:Dot(Camera.CFrame.LookVector) >= 0 and 1 or -1) + moveDir).Unit * Config.FlySpeed
            else
                FlyBV.Velocity = Vector3.zero
            end
        else
            if FlyBV then FlyBV:Destroy() FlyBV = nil end
            if FlyBG then FlyBG:Destroy() FlyBG = nil end
        end
    end

    -- Real-Time 2D ESP Overlay Render
    local vpSize = Camera.ViewportSize
    local visitedModels = {}

    ForEachTarget(function(model, isNPC)
        local plr = not isNPC and Players:GetPlayerFromCharacter(model) or nil
        local shouldShow = (not isNPC) or Config.ESPBotsDummies
        if shouldShow and model and model.Parent then
            visitedModels[model] = true
            if not EntityESPCache[model] then
                CreateEntityESPUI(model)
            end
            local ui = EntityESPCache[model]
            local rootPart = model:FindFirstChild("HumanoidRootPart")
            local hum = model:FindFirstChildOfClass("Humanoid")
            local head = model:FindFirstChild("Head")

            if Config.ESPMaster and rootPart and hum and hum.Health > 0 then
                local worldDist = myHrp and (rootPart.Position - myHrp.Position).Magnitude or (rootPart.Position - Camera.CFrame.Position).Magnitude
                local meters = math.floor(worldDist * 0.28)
                local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)

                if onScreen and screenPos.Z > 0.5 and meters <= Config.ESPMaxDist then
                    local activeColor = GetActiveESPColor(plr, isNPC)
                    local thickness = Config.ESPThickness

                    ui.Holder.Visible = true
                    local scaleFactor = 1 / (screenPos.Z * math.tan(math.rad(Camera.FieldOfView * 0.5)) * 2) * 1000
                    local boxH = math.clamp(scaleFactor * 4.8, 18, 360)
                    local boxW = math.clamp(boxH * 0.62, 12, 240)

                    ui.Box.Position = UDim2.new(0, screenPos.X - boxW / 2, 0, screenPos.Y - boxH / 2)
                    ui.Box.Size = UDim2.new(0, boxW, 0, boxH)
                    ui.Box.Visible = Config.ESPBox or Config.ESPHealth or Config.ESPNameDist or Config.ESPWeapon

                    if Config.ESPBox and Config.ESPBoxFill then
                        ui.Box.BackgroundColor3 = activeColor
                        ui.Box.BackgroundTransparency = 0.84
                    else
                        ui.Box.BackgroundTransparency = 1
                    end

                    local isCornerStyle = (Config.ESPBoxStyle == "กรอบมุม")
                    ui.BoxStroke.Enabled = Config.ESPBox and not isCornerStyle
                    ui.BoxStroke.Color = activeColor
                    ui.BoxStroke.Thickness = thickness

                    local cornerLenW = math.clamp(math.floor(boxW * 0.26), 4, 28)
                    local cornerLenH = math.clamp(math.floor(boxH * 0.22), 4, 28)
                    for _, c in ipairs(ui.Corners) do
                        c.Frame.Visible = Config.ESPBox and isCornerStyle
                        if c.Frame.Visible then
                            c.Frame.BackgroundColor3 = activeColor
                            if c.IsHoriz then
                                c.Frame.Size = UDim2.new(0, cornerLenW, 0, thickness)
                            else
                                c.Frame.Size = UDim2.new(0, thickness, 0, cornerLenH)
                            end
                        end
                    end

                    if Config.ESPHealth then
                        ui.HealthBG.Visible = true
                        local hpRatio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                        ui.HealthFill.Size = UDim2.new(1, 0, hpRatio, 0)
                        ui.HealthFill.BackgroundColor3 = Color3.fromRGB(255 * (1 - hpRatio), 255 * hpRatio, 65)
                        ui.HPText.Text = tostring(math.floor(hpRatio * 100)) .. "%"
                    else
                        ui.HealthBG.Visible = false
                    end

                    if Config.ESPNameDist then
                        ui.NameLbl.Visible = true
                        ui.NameLbl.TextColor3 = activeColor
                        local dispName = plr and (plr.DisplayName or plr.Name) or model.Name
                        ui.NameLbl.Text = string.format("%s [%d ม.]", dispName, meters)
                    else
                        ui.NameLbl.Visible = false
                    end

                    if Config.ESPWeapon then
                        local wAttr = model:GetAttribute("SaimaiWeapon")
                        local wLabel = nil
                        if wAttr == "bat" or model:FindFirstChild("SaimaiBat") then
                            wLabel = "ไม้พลู"
                        elseif wAttr == "knife" or model:FindFirstChild("SaimaiKnife") then
                            wLabel = "ปากฉลาม"
                        end
                        if wLabel then
                            ui.WeaponLbl.Visible = true
                            ui.WeaponLbl.Text = "[" .. wLabel .. "]"
                        else
                            ui.WeaponLbl.Visible = false
                        end
                    else
                        ui.WeaponLbl.Visible = false
                    end

                    if Config.ESPHeadDot and head then
                        local headPos, headOnScreen = Camera:WorldToViewportPoint(head.Position)
                        if headOnScreen then
                            local dotSize = math.clamp(boxW * 0.22, 5, 16)
                            ui.HeadDot.Visible = true
                            ui.HeadDot.BackgroundColor3 = activeColor
                            ui.HeadDot.Size = UDim2.new(0, dotSize, 0, dotSize)
                            ui.HeadDot.Position = UDim2.new(0, headPos.X, 0, headPos.Y)
                        else
                            ui.HeadDot.Visible = false
                        end
                    else
                        ui.HeadDot.Visible = false
                    end

                    if Config.ESPTracer and not isNPC then
                        local startY = (Config.ESPTracerOrigin == "กลางจอ") and (vpSize.Y / 2) or (vpSize.Y - 12)
                        local startPt = Vector2.new(vpSize.X / 2, startY)
                        local endPt = Vector2.new(screenPos.X, screenPos.Y + boxH / 2)
                        local diff = endPt - startPt
                        local dist = diff.Magnitude
                        local center = (startPt + endPt) / 2
                        local angle = math.deg(math.atan2(diff.Y, diff.X))

                        ui.Tracer.Visible = true
                        ui.Tracer.BackgroundColor3 = activeColor
                        ui.Tracer.Position = UDim2.new(0, center.X, 0, center.Y)
                        ui.Tracer.Size = UDim2.new(0, dist, 0, thickness)
                        ui.Tracer.Rotation = angle
                    else
                        ui.Tracer.Visible = false
                    end
                else
                    ui.Holder.Visible = false
                end
            else
                ui.Holder.Visible = false
            end
        end
    end)

    for modelKey, ui in pairs(EntityESPCache) do
        if not visitedModels[modelKey] or not modelKey.Parent then
            if ui.Holder then ui.Holder:Destroy() end
            EntityESPCache[modelKey] = nil
        end
    end
end)

-- Periodic Scanner: Chams, Dropped Loot & Neon Bat
local function UpdateHighlight(targetModel, color, enabled)
    if not targetModel then return end
    local hl = targetModel:FindFirstChild("ProScriptHL")
    if enabled then
        if not hl then
            hl = Instance.new("Highlight")
            hl.Name = "ProScriptHL"
            hl.FillTransparency = 0.62
            hl.OutlineTransparency = 0.08
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = targetModel
        end
        hl.FillColor = color
        hl.OutlineColor = color
        hl.Enabled = true
    else
        if hl then hl:Destroy() end
    end
end

task.spawn(function()
    while ScreenGui.Parent do
        local myChar = LocalPlayer.Character

        if myChar and Config.NeonWeapon then
            local bat = myChar:FindFirstChild("SaimaiBat")
            if bat then
                local col = GetActiveESPColor(nil, false)
                for _, part in ipairs(bat:GetDescendants()) do
                    if part:IsA("BasePart") then
                        part.Material = Enum.Material.Neon
                        part.Color = col
                    end
                end
            end
        end

        ForEachTarget(function(model, isNPC)
            local plr = not isNPC and Players:GetPlayerFromCharacter(model) or nil
            local showChams = Config.ESPMaster and ((not isNPC and Config.ESPChams) or (isNPC and Config.ESPBotsDummies))
            UpdateHighlight(model, GetActiveESPColor(plr, isNPC), showChams)
        end)

        local lootFolder = Workspace:FindFirstChild("SaimaiDroppedLoot")
        if lootFolder then
            for _, item in ipairs(lootFolder:GetChildren()) do
                UpdateHighlight(item, Color3.fromRGB(255, 215, 0), Config.ESPMaster and Config.ESPLoot)
            end
        end

        task.wait(0.35)
    end
end)

end

-- Global Cleanup Registration
_G.ProScriptSaimaiCleanup = function()
    pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiRender") end)
    pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiCamLock") end)
    pcall(function() RunService:UnbindFromRenderStep("ProScriptSaimaiSkinHide") end)
    RestoreAutoRotate()
    Config.ClientSkinEnabled = false
    pcall(ApplyEquippedBatSkin)
    pcall(SetAntiAdminEnabled, false)
    pcall(SetStreamerModeEnabled, false)
    local hookObj = getgenv and getgenv()._ProScriptSaimaiNamecall
    if hookObj then
        hookObj.handler = nil
    end
    for _, c in ipairs(Connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(Connections)
end
