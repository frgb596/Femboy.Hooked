--[[
    Femboy.Hooked UI Library
    Same API and look as the uploaded Library.lua:
        local Library, Notifications, Themes = loadstring(...)()
        local Window = Library:Window({Name = "Title"})
        local Tab = Window:Tab({Name = "Combat"})
        local Section = Tab:Section({Name = "Main", Side = "Left"})
        Section:Toggle / Slider / Dropdown / Label / Textbox / Button / Keybind / Colorpicker
        Library:Configs(Window)  -> full Settings tab (Interface, Configs, Themes)

    Extras: Tab:AddLeftGroupbox / AddRightGroupbox, Tab:InterfaceManager / ConfigManager / ThemeManager,
    Window:Notify, Window:LoadAutoload, Window:ImportConfig, Library:Confirm.
]]

local Players          = game:GetService("Players")
local UIS              = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local GuiService       = game:GetService("GuiService")
local CoreGui          = game:GetService("CoreGui")
local Stats            = game:GetService("Stats")
local lp               = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
do -- unload a previous instance so re-executing never stacks UIs
    local prev = genv.Library
    if type(prev) == "table" and type(prev.Unload) == "function" then pcall(prev.Unload, prev) end
end

local rgb, dim2, dim, vec2 = Color3.fromRGB, UDim2.new, UDim.new, Vector2.new
local IsMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled

local Library = {
    Directory = "FemboyHooked",
    Flags = {}, ConfigFlags = {}, Elements = {}, Defaults = {},
    Connections = {},
    EasingStyle = Enum.EasingStyle.Quint,
    TweeningSpeed = 0.25,
    FadeMenu = false,
    IsMobile = IsMobile,
    OpenElement = nil,
    Windows = {},
    KeybindEntries = {},
}
local Notifications = { Notifs = {} }
Library.Notifications = Notifications

----------------------------------------------------------------------------------------------------
-- themes
----------------------------------------------------------------------------------------------------
local Themes = {
    preset = {
        inline         = rgb(50, 50, 50),
        gradient       = rgb(40, 40, 40),
        outline        = rgb(20, 20, 20),
        accent         = rgb(255, 59, 127), -- Hooked pink
        background     = rgb(30, 30, 30),
        text_color     = rgb(239, 239, 239),
        text_outline   = rgb(0, 0, 0),
        tab_background = rgb(26, 26, 26),
        glow           = rgb(150, 70, 160),
    },
    utility = {},
    gradients = { Selected = {}, Deselected = {} },
}
local THEME_PROPS = { "BackgroundColor3", "TextColor3", "ImageColor3", "ScrollBarImageColor3", "TextStrokeColor3", "Color", "BorderColor3" }
for key in pairs(Themes.preset) do
    Themes.utility[key] = {}
    for _, p in ipairs(THEME_PROPS) do Themes.utility[key][p] = {} end
end

local Keys = {
    [Enum.KeyCode.LeftShift] = "LS", [Enum.KeyCode.RightShift] = "RS", [Enum.KeyCode.LeftControl] = "LC",
    [Enum.KeyCode.RightControl] = "RC", [Enum.KeyCode.Insert] = "INS", [Enum.KeyCode.Backspace] = "BS",
    [Enum.KeyCode.Return] = "ENT", [Enum.KeyCode.LeftAlt] = "LA", [Enum.KeyCode.RightAlt] = "RA",
    [Enum.KeyCode.CapsLock] = "CAPS", [Enum.KeyCode.Space] = "SPC", [Enum.KeyCode.Escape] = "ESC",
    [Enum.KeyCode.Delete] = "DEL", [Enum.KeyCode.Tab] = "TAB",
    [Enum.UserInputType.MouseButton1] = "MB1", [Enum.UserInputType.MouseButton2] = "MB2",
    [Enum.UserInputType.MouseButton3] = "MB3",
}
local DigitNames = { One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0" }

local function KeyText(key)
    if not key then return "NONE" end
    return Keys[key] or DigitNames[key.Name] or string.upper(key.Name)
end

----------------------------------------------------------------------------------------------------
-- font
----------------------------------------------------------------------------------------------------
local function ensureFolders()
    if not makefolder then return end
    for _, sub in ipairs({ "", "/configs", "/fonts" }) do
        pcall(function()
            local path = Library.Directory .. sub
            if not (isfolder and isfolder(path)) then makefolder(path) end
        end)
    end
end
ensureFolders()

do
    local ok, face = pcall(function()
        local ttf = Library.Directory .. "/fonts/FemboyHooked-Tahoma8.ttf"
        local fontFile = Library.Directory .. "/fonts/FemboyHooked-Tahoma.font"
        if not isfile(ttf) then
            writefile(ttf, game:HttpGet("https://github.com/i77lhm/storage/raw/refs/heads/main/fonts/fs-tahoma-8px.ttf"))
        end
        writefile(fontFile, HttpService:JSONEncode({
            name = "FemboyHooked-Tahoma",
            faces = { { name = "Normal", weight = 400, style = "Normal", assetId = getcustomasset(ttf) } },
        }))
        return Font.new(getcustomasset(fontFile), Enum.FontWeight.Regular, Enum.FontStyle.Normal)
    end)
    Library.Font = ok and face or Font.fromEnum(Enum.Font.Code)
end

----------------------------------------------------------------------------------------------------
-- core helpers
----------------------------------------------------------------------------------------------------
local DEFAULTS = {
    Frame = { BorderSizePixel = 0 },
    CanvasGroup = { BorderSizePixel = 0 },
    TextLabel = { BackgroundTransparency = 1, BorderSizePixel = 0 },
    TextButton = { BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false, Text = "" },
    TextBox = { BackgroundTransparency = 1, BorderSizePixel = 0, ClearTextOnFocus = false },
    ScrollingFrame = { BackgroundTransparency = 1, BorderSizePixel = 0 },
    ImageLabel = { BackgroundTransparency = 1, BorderSizePixel = 0 },
}

function Library:Create(class, props)
    local inst = Instance.new(class)
    local d = DEFAULTS[class]
    if d then for k, v in pairs(d) do inst[k] = v end end
    if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
        inst.FontFace = self.Font
        inst.TextSize = 12
    end
    props = props or {}
    for k, v in pairs(props) do
        if k ~= "Parent" then inst[k] = v end
    end
    if props.Parent then inst.Parent = props.Parent end
    return inst
end

function Library:Themify(inst, key, prop)
    prop = prop or "BackgroundColor3"
    local list = Themes.utility[key] and Themes.utility[key][prop]
    if not list then return inst end
    list[#list + 1] = inst
    inst[prop] = Themes.preset[key]
    return inst
end

function Library:Gradient(inst, kind)
    local g = Instance.new("UIGradient")
    g.Rotation = 90
    if kind == "Selected" then
        g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Themes.preset.inline), ColorSequenceKeypoint.new(1, Themes.preset.gradient) })
    else
        g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Themes.preset.gradient), ColorSequenceKeypoint.new(1, Themes.preset.background) })
    end
    g.Parent = inst
    table.insert(Themes.gradients[kind], g)
    return g
end

local function regradient()
    local P = Themes.preset
    for _, g in ipairs(Themes.gradients.Selected) do
        pcall(function() g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, P.inline), ColorSequenceKeypoint.new(1, P.gradient) }) end)
    end
    for _, g in ipairs(Themes.gradients.Deselected) do
        pcall(function() g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, P.gradient), ColorSequenceKeypoint.new(1, P.background) }) end)
    end
end

function Library:RefreshTheme(key, color)
    if Themes.preset[key] == nil or typeof(color) ~= "Color3" then return end
    Themes.preset[key] = color
    for prop, list in pairs(Themes.utility[key]) do
        for i = #list, 1, -1 do
            local inst = list[i]
            if inst and inst.Parent ~= nil then
                pcall(function() inst[prop] = color end)
            elseif inst and not inst:IsDescendantOf(game) then
                table.remove(list, i)
            end
        end
    end
    regradient()
end

function Library:Tween(obj, props, info)
    local t = TweenService:Create(obj, info or TweenInfo.new(self.TweeningSpeed, self.EasingStyle, Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

function Library:Connection(signal, callback)
    local c = signal:Connect(callback)
    self.Connections[#self.Connections + 1] = c
    return c
end

local function IsPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
local function IsMove(i) return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch end
local function Pointer(i)
    if i and i.UserInputType == Enum.UserInputType.Touch then
        return vec2(i.Position.X, i.Position.Y) + GuiService:GetGuiInset()
    end
    return UIS:GetMouseLocation()
end
local function Inside(obj, p)
    if not obj or not obj.Parent then return false end
    local a, s = obj.AbsolutePosition, obj.AbsoluteSize
    return p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y
end
local function Viewport()
    return (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or vec2(1280, 720)
end
local function Round(n, step)
    step = step or 1
    local v = math.floor(n / step + 0.5) * step
    return tonumber(string.format("%.6f", v))
end
local function Decimals(step)
    local s = string.format("%.6f", step):gsub("0+$", ""):gsub("%.$", "")
    local frac = s:match("%.(%d+)")
    return frac and #frac or 0
end
local function unself(cfg, a, b)
    if a == cfg then return b end
    return a
end

local function Dragger(frame, update, onEnd)
    local dragging = false
    frame.InputBegan:Connect(function(i)
        if IsPress(i) then
            dragging = true
            update(Pointer(i), true)
        end
    end)
    Library:Connection(UIS.InputChanged, function(i)
        if dragging and IsMove(i) then update(Pointer(i), false) end
    end)
    Library:Connection(UIS.InputEnded, function(i)
        if dragging and IsPress(i) then
            dragging = false
            if onEnd then onEnd() end
        end
    end)
end

function Library:CloseElement()
    local oe = self.OpenElement
    if oe then
        self.OpenElement = nil
        pcall(oe.Close)
    end
end

local function OpenPopup(popup, anchor)
    Library:CloseElement()
    popup.Visible = true
    Library.OpenElement = { Frame = popup, Anchor = anchor, Close = function() popup.Visible = false end }
end

local function PlacePopup(popup, anchor, width, height, alignRight)
    local pos, size = anchor.AbsolutePosition, anchor.AbsoluteSize
    local vp = Viewport()
    local x = alignRight and (pos.X + size.X - width) or pos.X
    local y = pos.Y + size.Y + 2
    if y + height > vp.Y - 4 then y = math.max(4, pos.Y - height - 2) end
    x = math.clamp(x, 4, math.max(4, vp.X - width - 4))
    popup.Position = UDim2.fromOffset(x, y)
    popup.Size = UDim2.fromOffset(width, height)
end

----------------------------------------------------------------------------------------------------
-- gui root
----------------------------------------------------------------------------------------------------
function Library:GetGui()
    if self.Gui and self.Gui.Parent then return self.Gui end
    local gui = Instance.new("ScreenGui")
    gui.Name = "\0"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 10000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local parent
    pcall(function() if gethui then parent = gethui() end end)
    if not parent then
        pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
        parent = CoreGui
    end
    local ok = pcall(function() gui.Parent = parent end)
    if not ok then gui.Parent = lp:WaitForChild("PlayerGui") end
    self.Gui = gui
    self.Overlay = Instance.new("Frame")
    self.Overlay.Name = "\0"
    self.Overlay.BackgroundTransparency = 1
    self.Overlay.BorderSizePixel = 0
    self.Overlay.Size = dim2(1, 0, 1, 0)
    self.Overlay.ZIndex = 100
    self.Overlay.Parent = gui
    return gui
end

Library:Connection(UIS.InputBegan, function(i)
    if IsPress(i) and Library.OpenElement then
        local p = Pointer(i)
        local oe = Library.OpenElement
        if not Inside(oe.Frame, p) and not Inside(oe.Anchor, p) then Library:CloseElement() end
    end
end)

----------------------------------------------------------------------------------------------------
-- text helper
----------------------------------------------------------------------------------------------------
local function Text(parent, text, props)
    props = props or {}
    local colorKey = props.ColorKey or "text_color"
    props.ColorKey = nil
    props.Parent = parent
    props.Text = text
    props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
    props.TextStrokeTransparency = props.TextStrokeTransparency or 0.5
    local l = Library:Create("TextLabel", props)
    Library:Themify(l, colorKey, "TextColor3")
    Library:Themify(l, "text_outline", "TextStrokeColor3")
    return l
end

local function Box(parent, outlineKey, innerKey, props)
    -- two layered frames (1px border look); returns outer, inner
    props = props or {}
    local outer = Library:Create("Frame", {
        Parent = parent, Size = props.Size or dim2(1, 0, 1, 0), Position = props.Position or dim2(0, 0, 0, 0),
        AnchorPoint = props.AnchorPoint,
    })
    Library:Themify(outer, outlineKey or "outline")
    local inner = Library:Create("Frame", { Parent = outer, Position = dim2(0, 1, 0, 1), Size = dim2(1, -2, 1, -2) })
    Library:Themify(inner, innerKey or "inline")
    return outer, inner
end

----------------------------------------------------------------------------------------------------
-- notifications + confirm
----------------------------------------------------------------------------------------------------
function Notifications:Create(o)
    o = o or {}
    Library:GetGui()
    if not Notifications.Holder then
        local h = Library:Create("Frame", { Parent = Library.Overlay, Position = dim2(0, 20, 0, 46), Size = dim2(0, 300, 1, -60), BackgroundTransparency = 1, ZIndex = 500 })
        Library:Create("UIListLayout", { Parent = h, Padding = dim(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
        Notifications.Holder = h
    end
    local life = o.LifeTime or o.Lifetime or 3
    local outer = Library:Create("Frame", { Parent = Notifications.Holder, Size = dim2(0, 0, 0, 18), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 500, BackgroundTransparency = 1 })
    Library:Themify(outer, "outline")
    outer.BackgroundTransparency = 1
    Library:Create("UIPadding", { Parent = outer, PaddingLeft = dim(0, 1), PaddingTop = dim(0, 1), PaddingRight = dim(0, 1), PaddingBottom = dim(0, 2) })
    local inner = Library:Create("Frame", { Parent = outer, BackgroundColor3 = rgb(8, 8, 8), Size = dim2(0, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1, ZIndex = 500 })
    Library:Create("UIPadding", { Parent = inner, PaddingLeft = dim(0, 8), PaddingRight = dim(0, 8), PaddingTop = dim(0, 5), PaddingBottom = dim(0, 5) })
    local label = Library:Create("TextLabel", {
        Parent = inner, Text = tostring(o.Name or "Notification"), TextColor3 = rgb(255, 255, 255), TextStrokeTransparency = 0.5,
        AutomaticSize = Enum.AutomaticSize.XY, Size = dim2(0, 0, 0, 14), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 501, TextTransparency = 1,
    })
    local side = Library:Create("Frame", { Parent = outer, Position = dim2(0, 0, 0, 0), Size = dim2(0, 2, 1, 0), ZIndex = 502, BackgroundTransparency = 1 })
    Library:Themify(side, "accent")
    local line = Library:Create("Frame", { Parent = outer, AnchorPoint = vec2(0, 1), Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 1), ZIndex = 502, BackgroundTransparency = 1 })
    Library:Themify(line, "accent")
    local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local function fade(to)
        Library:Tween(inner, { BackgroundTransparency = to and 1 or 0.05 }, fadeInfo)
        Library:Tween(label, { TextTransparency = to and 1 or 0 }, fadeInfo)
        Library:Tween(side, { BackgroundTransparency = to and 1 or 0 }, fadeInfo)
        Library:Tween(line, { BackgroundTransparency = to and 1 or 0 }, fadeInfo)
        Library:Tween(outer, { BackgroundTransparency = 1 }, fadeInfo)
    end
    fade(false)
    Library:Tween(line, { Size = dim2(0, 0, 0, 1) }, TweenInfo.new(life, Enum.EasingStyle.Linear))
    task.delay(life, function()
        if not outer.Parent then return end
        fade(true)
        task.wait(0.3)
        pcall(function() outer:Destroy() end)
    end)
end

function Library:Confirm(o)
    o = o or {}
    self:GetGui()
    local back = Library:Create("TextButton", { Parent = self.Overlay, Size = dim2(1, 0, 1, 0), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 900, Text = "", Modal = true })
    local outer, inner = Box(back, "accent", "background", { Size = dim2(0, 260, 0, 0), Position = dim2(0.5, 0, 0.5, 0), AnchorPoint = vec2(0.5, 0.5) })
    outer.AutomaticSize = Enum.AutomaticSize.Y
    outer.ZIndex = 901
    inner.Size = dim2(1, -2, 0, 0)
    inner.AutomaticSize = Enum.AutomaticSize.Y
    inner.ZIndex = 902
    Library:Create("UIPadding", { Parent = inner, PaddingLeft = dim(0, 10), PaddingRight = dim(0, 10), PaddingTop = dim(0, 8), PaddingBottom = dim(0, 10) })
    Library:Create("UIListLayout", { Parent = inner, Padding = dim(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
    Text(inner, tostring(o.Title or "Confirm"), { Size = dim2(1, 0, 0, 14), ZIndex = 903, LayoutOrder = 1, TextSize = 14, ColorKey = "accent" })
    Text(inner, tostring(o.Content or ""), { Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, ZIndex = 903, LayoutOrder = 2 })
    local row = Library:Create("Frame", { Parent = inner, BackgroundTransparency = 1, Size = dim2(1, 0, 0, 22), LayoutOrder = 3, ZIndex = 903 })
    local function close() pcall(function() back:Destroy() end) end
    local function button(txt, x, accent, cb)
        local o2, i2 = Box(row, accent and "accent" or "outline", accent and "accent" or "inline", { Size = dim2(0.5, -4, 1, 0), Position = dim2(x, x == 0 and 0 or 4, 0, 0) })
        o2.ZIndex, i2.ZIndex = 903, 903
        if not accent then Library:Gradient(i2, "Selected"); i2.BackgroundColor3 = rgb(255, 255, 255) end
        Text(i2, txt, { Size = dim2(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 905 })
        local b = Library:Create("TextButton", { Parent = o2, Size = dim2(1, 0, 1, 0), ZIndex = 906 })
        b.MouseButton1Click:Connect(cb)
    end
    button(tostring(o.CancelText or "Cancel"), 0, false, close)
    button(tostring(o.ConfirmText or "OK"), 0.5, true, function()
        close()
        if o.Callback then task.spawn(o.Callback) end
    end)
end

----------------------------------------------------------------------------------------------------
-- config
----------------------------------------------------------------------------------------------------
function Library:_Register(cfg, o)
    local flag = o.Flag
    if not flag then return end
    cfg.Flag = flag
    self.Elements[flag] = cfg
    self.Flags[flag] = cfg.Value
    if not o.NoSave and cfg.Export then
        self.ConfigFlags[flag] = cfg
        self.Defaults[flag] = cfg.Export()
    end
end

function Library:GetConfig()
    local out = {}
    for flag, el in pairs(self.ConfigFlags) do
        local ok, v = pcall(el.Export)
        if ok and v ~= nil then out[flag] = { Type = el.Type, Value = v } end
    end
    return HttpService:JSONEncode(out)
end

function Library:LoadConfig(json)
    local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
    if not ok or type(data) ~= "table" then return false end
    for flag, entry in pairs(data) do
        local el = self.ConfigFlags[flag]
        if el and type(entry) == "table" and entry.Value ~= nil then pcall(el.Import, entry.Value) end
    end
    return true
end

function Library:Unload()
    for _, w in ipairs(self.Windows) do
        if type(w.UnloadHandler) == "function" then pcall(w.UnloadHandler) end
    end
    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    self.Connections = {}
    if self.Gui then pcall(function() self.Gui:Destroy() end) end
    self.Gui = nil
    Notifications.Holder = nil
    if genv.Library == self then genv.Library = nil end
end

----------------------------------------------------------------------------------------------------
-- sections + elements
----------------------------------------------------------------------------------------------------
local Section = {}
Section.__index = Section

function Section:_row(height)
    local row = Library:Create("Frame", { Parent = self.Content, Size = dim2(1, 0, 0, height), BackgroundTransparency = 1, LayoutOrder = self._order })
    self._order += 1
    local right = Library:Create("Frame", { Parent = row, AnchorPoint = vec2(1, 0), Position = dim2(1, 0, 0, 0), Size = dim2(0, 0, 0, 14), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 4 })
    Library:Create("UIListLayout", { Parent = right, FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = dim(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
    return row, right
end

local function attach(obj, section, row, right)
    function obj.Colorpicker(self, o) return section:_colorpicker(right, o or {}) end
    function obj.Keybind(self, o) return section:_keybind(right, o or {}) end
    return obj
end

-- Label ----------------------------------------------------------------------------------------
function Section:Label(o)
    o = o or {}
    local row, right = self:_row(14)
    local lbl = Text(row, tostring(o.Name or "Label"), { Size = dim2(1, -40, 1, 0), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
    local cfg = { Type = "Label", Items = { Name = lbl, Row = row } }
    function cfg.Set(self, v) lbl.Text = tostring(unself(cfg, self, v)) end
    return attach(cfg, self, row, right)
end

-- Toggle ---------------------------------------------------------------------------------------
function Section:Toggle(o)
    o = o or {}
    local row, right = self:_row(14)
    local cfg = { Type = "Toggle", Value = o.Default == true, Items = {} }
    local outer, inner = Box(row, "outline", "inline", { Size = dim2(0, 12, 0, 12), Position = dim2(0, 0, 0.5, -6) })
    Library:Gradient(inner, "Selected"); inner.BackgroundColor3 = rgb(255, 255, 255)
    local fill = Library:Create("Frame", { Parent = inner, Size = dim2(1, 0, 1, 0), BackgroundTransparency = 1 })
    Library:Themify(fill, "accent")
    Library:Create("UIGradient", { Parent = fill, Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(170, 170, 170)) })
    local lbl = Text(row, tostring(o.Name or "Toggle"), { Position = dim2(0, 19, 0, 0), Size = dim2(1, -60, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    local click = Library:Create("TextButton", { Parent = row, Size = dim2(1, -50, 1, 0), ZIndex = 2 })
    cfg.Items.Label, cfg.Items.Fill = lbl, fill

    local function apply(v, silent)
        cfg.Value = v and true or false
        if cfg.Flag then Library.Flags[cfg.Flag] = cfg.Value end
        Library:Tween(fill, { BackgroundTransparency = cfg.Value and 0 or 1 }, TweenInfo.new(0.12))
        if not silent and o.Callback then task.spawn(o.Callback, cfg.Value) end
    end
    function cfg.Set(self, v) apply(unself(cfg, self, v)) end
    function cfg.Get() return cfg.Value end
    cfg.Export = function() return cfg.Value end
    cfg.Import = function(v) apply(v == true) end
    click.MouseButton1Click:Connect(function() apply(not cfg.Value) end)
    apply(cfg.Value, true)
    fill.BackgroundTransparency = cfg.Value and 0 or 1
    Library:_Register(cfg, o)
    if o.Default and o.Callback then task.spawn(o.Callback, cfg.Value) end
    return attach(cfg, self, row, right)
end

-- Slider ---------------------------------------------------------------------------------------
function Section:Slider(o)
    o = o or {}
    local min, max = o.Min or 0, o.Max or 100
    local step = o.Decimal or o.Step or 1
    local dec = Decimals(step)
    local suffix = o.Suffix or ""
    local row = self:_row(26)
    local cfg = { Type = "Slider", Value = math.clamp(o.Default or min, min, max), Items = {} }
    Text(row, tostring(o.Name or "Slider"), { Size = dim2(1, -60, 0, 12), TextTruncate = Enum.TextTruncate.AtEnd })
    local valLbl = Text(row, "", { Size = dim2(0, 60, 0, 12), AnchorPoint = vec2(1, 0), Position = dim2(1, 0, 0, 0), TextXAlignment = Enum.TextXAlignment.Right })
    local outer, inner = Box(row, "outline", "inline", { Size = dim2(1, 0, 0, 10), Position = dim2(0, 0, 0, 15) })
    Library:Gradient(inner, "Selected"); inner.BackgroundColor3 = rgb(255, 255, 255)
    local fill = Library:Create("Frame", { Parent = inner, Size = dim2(0, 0, 1, 0) })
    Library:Themify(fill, "accent")
    Library:Create("UIGradient", { Parent = fill, Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(170, 170, 170)) })
    cfg.Items.Fill, cfg.Items.Value = fill, valLbl

    local function apply(v, silent)
        v = math.clamp(Round(tonumber(v) or min, step), min, max)
        cfg.Value = v
        if cfg.Flag then Library.Flags[cfg.Flag] = v end
        local alpha = (max == min) and 0 or (v - min) / (max - min)
        fill.Size = dim2(alpha, 0, 1, 0)
        valLbl.Text = string.format("%." .. dec .. "f", v) .. suffix
        if not silent and o.Callback then task.spawn(o.Callback, v) end
    end
    Dragger(outer, function(p)
        local a = math.clamp((p.X - inner.AbsolutePosition.X) / math.max(1, inner.AbsoluteSize.X), 0, 1)
        apply(min + (max - min) * a)
    end)
    function cfg.Set(self, v) apply(unself(cfg, self, v)) end
    function cfg.Get() return cfg.Value end
    cfg.Export = function() return cfg.Value end
    cfg.Import = function(v) apply(v) end
    apply(cfg.Value, true)
    Library:_Register(cfg, o)
    if o.Callback then task.spawn(o.Callback, cfg.Value) end
    return cfg
end

-- Dropdown -------------------------------------------------------------------------------------
function Section:Dropdown(o)
    o = o or {}
    local multi = o.Multi == true
    local row = self:_row(36)
    local cfg = { Type = "Dropdown", Items = {}, Options = {}, Selected = {} }
    Text(row, tostring(o.Name or "Dropdown"), { Size = dim2(1, 0, 0, 14) })
    local outer, inner = Box(row, "outline", "inline", { Size = dim2(1, 0, 0, 20), Position = dim2(0, 0, 0, 16) })
    Library:Gradient(inner, "Selected"); inner.BackgroundColor3 = rgb(255, 255, 255)
    local shown = Text(inner, "", { Position = dim2(0, 6, 0, 0), Size = dim2(1, -22, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    local arrow = Text(inner, "v", { AnchorPoint = vec2(1, 0), Position = dim2(1, -5, 0, 0), Size = dim2(0, 10, 1, 0), TextXAlignment = Enum.TextXAlignment.Center })
    local btn = Library:Create("TextButton", { Parent = outer, Size = dim2(1, 0, 1, 0), ZIndex = 3 })

    Library:GetGui()
    local popOuter, popInner = Box(Library.Overlay, "accent", "background", {})
    popOuter.Visible = false
    popOuter.ZIndex = 200
    popInner.ZIndex = 200
    local list = Library:Create("ScrollingFrame", { Parent = popInner, Size = dim2(1, 0, 1, 0), ScrollBarThickness = 2, CanvasSize = dim2(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 201 })
    Library:Themify(list, "accent", "ScrollBarImageColor3")
    Library:Create("UIListLayout", { Parent = list, SortOrder = Enum.SortOrder.LayoutOrder })
    cfg.Items.Popup = popOuter

    local function refreshShown()
        if multi then
            local names = {}
            for _, opt in ipairs(cfg.Options) do if cfg.Selected[opt] then names[#names + 1] = opt end end
            cfg.Value = names
            shown.Text = #names == 0 and "None" or table.concat(names, ", ")
        else
            shown.Text = tostring(cfg.Value or "None")
        end
        if cfg.Flag then Library.Flags[cfg.Flag] = cfg.Value end
    end

    local optionButtons = {}
    local function paint()
        for opt, b in pairs(optionButtons) do
            local on = multi and cfg.Selected[opt] or (not multi and cfg.Value == opt)
            b.Label.TextTransparency = on and 0 or 0.4
            b.Mark.BackgroundTransparency = on and 0 or 1
        end
    end

    local function commit(silent)
        refreshShown()
        paint()
        if not silent and o.Callback then task.spawn(o.Callback, cfg.Value) end
    end

    local function build(options)
        for _, c in ipairs(list:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
        optionButtons = {}
        cfg.Options = {}
        for i, opt in ipairs(options) do
            opt = tostring(opt)
            cfg.Options[i] = opt
            local b = Library:Create("TextButton", { Parent = list, Size = dim2(1, 0, 0, 18), LayoutOrder = i, ZIndex = 202 })
            local mark = Library:Create("Frame", { Parent = b, Size = dim2(0, 2, 1, -4), Position = dim2(0, 2, 0, 2), ZIndex = 203, BackgroundTransparency = 1 })
            Library:Themify(mark, "accent")
            local l = Text(b, opt, { Position = dim2(0, 8, 0, 0), Size = dim2(1, -10, 1, 0), ZIndex = 203, TextTruncate = Enum.TextTruncate.AtEnd })
            optionButtons[opt] = { Label = l, Mark = mark }
            b.MouseButton1Click:Connect(function()
                if multi then
                    cfg.Selected[opt] = not cfg.Selected[opt] or nil
                    commit()
                else
                    cfg.Value = opt
                    commit()
                    Library:CloseElement()
                end
            end)
        end
    end

    local function setValue(v, silent)
        if multi then
            cfg.Selected = {}
            if type(v) == "table" then
                for k, val in pairs(v) do
                    if type(k) == "number" then cfg.Selected[tostring(val)] = true
                    elseif val then cfg.Selected[tostring(k)] = true end
                end
            end
        else
            cfg.Value = v ~= nil and tostring(v) or cfg.Options[1]
        end
        commit(silent)
    end

    build(o.Options or {})
    if multi then setValue(o.Default or {}, true) else setValue(o.Default or cfg.Options[1], true) end

    btn.MouseButton1Click:Connect(function()
        if Library.OpenElement and Library.OpenElement.Frame == popOuter then
            Library:CloseElement()
        else
            local h = math.min(#cfg.Options, 7) * 18 + 4
            PlacePopup(popOuter, outer, outer.AbsoluteSize.X, h)
            OpenPopup(popOuter, outer)
        end
    end)

    function cfg.Set(self, v) setValue(unself(cfg, self, v)) end
    function cfg.Get() return cfg.Value end
    function cfg.RefreshOptions(self, opts)
        opts = unself(cfg, self, opts)
        build(opts or {})
        if multi then
            for k in pairs(cfg.Selected) do
                if not optionButtons[k] then cfg.Selected[k] = nil end
            end
        elseif not optionButtons[cfg.Value] then
            cfg.Value = cfg.Options[1]
        end
        commit(true)
    end
    cfg.Export = function() return cfg.Value end
    cfg.Import = function(v) setValue(v) end
    Library:_Register(cfg, o)
    if o.Callback then task.spawn(o.Callback, cfg.Value) end
    return cfg
end

-- Textbox --------------------------------------------------------------------------------------
function Section:Textbox(o)
    o = o or {}
    local row = self:_row(36)
    local cfg = { Type = "Textbox", Value = tostring(o.Default or ""), Items = {} }
    Text(row, tostring(o.Name or "Textbox"), { Size = dim2(1, 0, 0, 14) })
    local outer, inner = Box(row, "outline", "inline", { Size = dim2(1, 0, 0, 20), Position = dim2(0, 0, 0, 16) })
    Library:Gradient(inner, "Selected"); inner.BackgroundColor3 = rgb(255, 255, 255)
    local input = Library:Create("TextBox", {
        Parent = inner, Position = dim2(0, 6, 0, 0), Size = dim2(1, -12, 1, 0), Text = cfg.Value,
        PlaceholderText = tostring(o.PlaceHolder or o.Placeholder or ""), PlaceholderColor3 = rgb(130, 130, 130),
        TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, TextStrokeTransparency = 0.5,
    })
    Library:Themify(input, "text_color", "TextColor3")
    Library:Themify(input, "text_outline", "TextStrokeColor3")
    cfg.Items.Input = input
    local function apply(v, silent)
        cfg.Value = tostring(v or "")
        input.Text = cfg.Value
        if cfg.Flag then Library.Flags[cfg.Flag] = cfg.Value end
        if not silent and o.Callback then task.spawn(o.Callback, cfg.Value) end
    end
    input.FocusLost:Connect(function() apply(input.Text) end)
    function cfg.Set(self, v) apply(unself(cfg, self, v)) end
    function cfg.Get() return cfg.Value end
    cfg.Export = function() return cfg.Value end
    cfg.Import = function(v) apply(v) end
    Library:_Register(cfg, o)
    return cfg
end

-- Button ---------------------------------------------------------------------------------------
function Section:Button(o)
    o = o or {}
    local row = self:_row(20)
    local primary = o.Style == "Primary"
    local outer, inner = Box(row, primary and "accent" or "outline", "inline", { Size = dim2(1, 0, 1, 0) })
    Library:Gradient(inner, "Selected"); inner.BackgroundColor3 = rgb(255, 255, 255)
    local lbl = Text(inner, tostring(o.Name or "Button"), { Size = dim2(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center })
    local btn = Library:Create("TextButton", { Parent = outer, Size = dim2(1, 0, 1, 0), ZIndex = 3 })
    btn.MouseButton1Click:Connect(function()
        inner.BackgroundColor3 = Themes.preset.accent
        Library:Tween(inner, { BackgroundColor3 = rgb(255, 255, 255) }, TweenInfo.new(0.3))
        if o.Callback then task.spawn(o.Callback) end
    end)
    return { Type = "Button", Items = { Label = lbl, Outer = outer }, Set = function(self, v) lbl.Text = tostring(unself(self, self, v)) end }
end

-- Colorpicker ----------------------------------------------------------------------------------
function Section:_colorpicker(right, o)
    local default = o.Color or o.Default or rgb(255, 255, 255)
    local cfg = { Type = "ColorPicker", Value = default, Alpha = o.Alpha or 1, Items = {} }
    local h, s, v = default:ToHSV()
    local swOuter, swInner = Box(right, "outline", "inline", { Size = dim2(0, 22, 0, 10) })
    swOuter.Size = dim2(0, 22, 0, 10)
    swOuter.ZIndex = 4
    swInner.BackgroundColor3 = default
    swInner.ZIndex = 4
    swInner.BackgroundColor3 = default
    local sw = Library:Create("TextButton", { Parent = swOuter, Size = dim2(1, 0, 1, 0), ZIndex = 5 })
    cfg.Items.Swatch = swInner

    Library:GetGui()
    local popOuter, popInner = Box(Library.Overlay, "accent", "background", {})
    popOuter.Visible, popOuter.ZIndex, popInner.ZIndex = false, 220, 220
    local sv = Library:Create("Frame", { Parent = popInner, Position = dim2(0, 6, 0, 6), Size = dim2(1, -30, 1, -34), BackgroundColor3 = Color3.fromHSV(h, 1, 1), ZIndex = 221 })
    local white = Library:Create("Frame", { Parent = sv, Size = dim2(1, 0, 1, 0), BackgroundColor3 = rgb(255, 255, 255), ZIndex = 222 })
    Library:Create("UIGradient", { Parent = white, Transparency = NumberSequence.new(0, 1) })
    local black = Library:Create("Frame", { Parent = sv, Size = dim2(1, 0, 1, 0), BackgroundColor3 = rgb(0, 0, 0), ZIndex = 223 })
    Library:Create("UIGradient", { Parent = black, Rotation = 90, Transparency = NumberSequence.new(1, 0) })
    local svCursor = Library:Create("Frame", { Parent = sv, Size = dim2(0, 6, 0, 6), AnchorPoint = vec2(0.5, 0.5), BackgroundColor3 = rgb(255, 255, 255), ZIndex = 225 })
    Library:Create("UIStroke", { Parent = svCursor, Color = rgb(0, 0, 0), Thickness = 1 })
    local hue = Library:Create("Frame", { Parent = popInner, AnchorPoint = vec2(1, 0), Position = dim2(1, -6, 0, 6), Size = dim2(0, 12, 1, -34), BackgroundColor3 = rgb(255, 255, 255), ZIndex = 221 })
    Library:Create("UIGradient", { Parent = hue, Rotation = 90, Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, rgb(255, 0, 0)), ColorSequenceKeypoint.new(0.17, rgb(255, 255, 0)), ColorSequenceKeypoint.new(0.33, rgb(0, 255, 0)),
        ColorSequenceKeypoint.new(0.5, rgb(0, 255, 255)), ColorSequenceKeypoint.new(0.67, rgb(0, 0, 255)), ColorSequenceKeypoint.new(0.83, rgb(255, 0, 255)),
        ColorSequenceKeypoint.new(1, rgb(255, 0, 0)) }) })
    local hueCursor = Library:Create("Frame", { Parent = hue, Size = dim2(1, 4, 0, 2), AnchorPoint = vec2(0.5, 0.5), Position = dim2(0.5, 0, 0, 0), BackgroundColor3 = rgb(255, 255, 255), ZIndex = 225 })
    Library:Create("UIStroke", { Parent = hueCursor, Color = rgb(0, 0, 0), Thickness = 1 })
    local hexOuter, hexInner = Box(popInner, "outline", "inline", { Size = dim2(1, -12, 0, 18), Position = dim2(0, 6, 1, -24) })
    hexOuter.ZIndex, hexInner.ZIndex = 221, 221
    local hexBox = Library:Create("TextBox", { Parent = hexInner, Size = dim2(1, -8, 1, 0), Position = dim2(0, 4, 0, 0), ZIndex = 222, TextStrokeTransparency = 0.5 })
    Library:Themify(hexBox, "text_color", "TextColor3")

    local function push(silent)
        local c = Color3.fromHSV(h, s, v)
        cfg.Value = c
        swInner.BackgroundColor3 = c
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svCursor.Position = dim2(s, 0, 1 - v, 0)
        hueCursor.Position = dim2(0.5, 0, h, 0)
        if not hexBox:IsFocused() then hexBox.Text = "#" .. c:ToHex():upper() end
        if cfg.Flag then Library.Flags[cfg.Flag] = c end
        if not silent and o.Callback then task.spawn(o.Callback, c, cfg.Alpha) end
    end
    Dragger(sv, function(p)
        s = math.clamp((p.X - sv.AbsolutePosition.X) / math.max(1, sv.AbsoluteSize.X), 0, 1)
        v = 1 - math.clamp((p.Y - sv.AbsolutePosition.Y) / math.max(1, sv.AbsoluteSize.Y), 0, 1)
        push()
    end)
    Dragger(hue, function(p)
        h = math.clamp((p.Y - hue.AbsolutePosition.Y) / math.max(1, hue.AbsoluteSize.Y), 0, 0.999)
        push()
    end)
    hexBox.FocusLost:Connect(function()
        local txt = (hexBox.Text:gsub("#", ""))
        local ok, c = pcall(Color3.fromHex, txt)
        if ok and c then h, s, v = c:ToHSV() end
        push()
    end)
    sw.MouseButton1Click:Connect(function()
        if Library.OpenElement and Library.OpenElement.Frame == popOuter then
            Library:CloseElement()
        else
            PlacePopup(popOuter, swOuter, 160, 150, true)
            OpenPopup(popOuter, swOuter)
        end
    end)
    local function setColor(c, silent)
        if typeof(c) == "table" then c = c.Hex end
        if type(c) == "string" then
            local ok, r = pcall(Color3.fromHex, (c:gsub("#", "")))
            if not ok then return end
            c = r
        end
        if typeof(c) ~= "Color3" then return end
        h, s, v = c:ToHSV()
        push(silent)
    end
    function cfg.Set(self, c) setColor(unself(cfg, self, c)) end
    function cfg.Get() return cfg.Value end
    cfg.Export = function() return { Hex = cfg.Value:ToHex(), Alpha = cfg.Alpha } end
    cfg.Import = function(val) setColor(val) end
    push(true)
    Library:_Register(cfg, o)
    if o.Callback then task.spawn(o.Callback, cfg.Value, cfg.Alpha) end
    return cfg
end

function Section:Colorpicker(o)
    o = o or {}
    local row, right = self:_row(14)
    Text(row, tostring(o.Name or "Color"), { Size = dim2(1, -40, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    return self:_colorpicker(right, o)
end
Section.ColorPicker = Section.Colorpicker

-- Keybind --------------------------------------------------------------------------------------
local MODES = { "Toggle", "Hold", "Always", "Press" }
function Section:_keybind(right, o)
    local cfg = { Type = "Keybind", Mode = o.Mode or "Toggle", Active = false, Items = {}, Name = o.Name or "Keybind" }
    local function toKey(k)
        if typeof(k) == "EnumItem" then return k end
        if type(k) == "string" then
            local ok, e = pcall(function() return Enum.KeyCode[k] end)
            if ok and e then return e end
            ok, e = pcall(function() return Enum.UserInputType[k] end)
            if ok and e then return e end
        end
        return nil
    end
    cfg.Key = toKey(o.Default)
    cfg.Value = cfg.Key
    if cfg.Mode == "Always" then cfg.Active = true end
    local showInList = o.ShowInList ~= false

    local outer, inner = Box(right, "outline", "inline", { Size = dim2(0, 0, 0, 12) })
    outer.AutomaticSize = Enum.AutomaticSize.X
    outer.Size = dim2(0, 0, 0, 12)
    outer.ZIndex = 4
    inner.Size = dim2(0, 0, 1, -2)
    inner.AutomaticSize = Enum.AutomaticSize.X
    inner.ZIndex = 4
    Library:Create("UIPadding", { Parent = outer, PaddingRight = dim(0, 1) })
    Library:Create("UIPadding", { Parent = inner, PaddingLeft = dim(0, 4), PaddingRight = dim(0, 4) })
    local lbl = Text(inner, "", { Size = dim2(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Center })
    local btn = Library:Create("TextButton", { Parent = outer, Size = dim2(1, 0, 1, 0), ZIndex = 6 })
    cfg.Items.Button = lbl

    local listening = false
    local function render()
        lbl.Text = listening and "..." or KeyText(cfg.Key)
    end
    local function flag()
        if cfg.Flag then Library.Flags[cfg.Flag] = { Key = cfg.Key, Mode = cfg.Mode, Active = cfg.Active } end
        if showInList then Library.KeybindEntries[cfg] = cfg; Library:RefreshKeybindList() end
    end
    local function fire(state)
        cfg.Active = state
        flag()
        if o.Callback then task.spawn(o.Callback, state) end
    end
    function cfg.SetKey(self, k) cfg.Key = toKey(unself(cfg, self, k)); cfg.Value = cfg.Key; render(); flag() end
    function cfg.Set(self, k) cfg.SetKey(unself(cfg, self, k)) end
    function cfg.Get() return cfg.Key end
    function cfg.SetMode(self, m)
        m = unself(cfg, self, m)
        if not table.find(MODES, m) then return end
        cfg.Mode = m
        if m == "Always" then fire(true) elseif m == "Hold" or m == "Toggle" then if cfg.Active then fire(false) end end
        flag()
    end
    cfg.Export = function() return { Key = cfg.Key and cfg.Key.Name or nil, Mode = cfg.Mode } end
    cfg.Import = function(val)
        if type(val) == "table" then
            cfg.Key = toKey(val.Key)
            if val.Mode then cfg.SetMode(val.Mode) end
        else
            cfg.Key = toKey(val)
        end
        cfg.Value = cfg.Key
        render(); flag()
    end

    btn.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton2 then
            local idx = table.find(MODES, cfg.Mode) or 1
            cfg.SetMode(MODES[idx % #MODES + 1])
            Notifications:Create({ Name = tostring(cfg.Name) .. " mode: " .. cfg.Mode, LifeTime = 2 })
        elseif IsPress(i) then
            listening = true
            render()
        end
    end)

    Library:Connection(UIS.InputBegan, function(i, gp)
        if listening then
            local k
            if i.UserInputType == Enum.UserInputType.Keyboard then k = i.KeyCode
            elseif i.UserInputType.Name:find("MouseButton") and i.UserInputType ~= Enum.UserInputType.MouseButton1 then k = i.UserInputType
            elseif i.UserInputType == Enum.UserInputType.MouseButton1 and i.Position and not Inside(outer, Pointer(i)) then k = i.UserInputType end
            if k then
                listening = false
                if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace then k = nil end
                cfg.Key = k; cfg.Value = k
                render(); flag()
                if o.ChangedCallback then task.spawn(o.ChangedCallback, k) end
            end
            return
        end
        if not cfg.Key or UIS:GetFocusedTextBox() then return end
        local hit = (i.UserInputType == Enum.UserInputType.Keyboard and i.KeyCode == cfg.Key) or i.UserInputType == cfg.Key
        if not hit then return end
        if cfg.Mode == "Toggle" then fire(not cfg.Active)
        elseif cfg.Mode == "Hold" then fire(true)
        elseif cfg.Mode == "Press" then if o.Callback then task.spawn(o.Callback, true) end end
    end)
    Library:Connection(UIS.InputEnded, function(i)
        if cfg.Mode ~= "Hold" or not cfg.Key then return end
        if (i.UserInputType == Enum.UserInputType.Keyboard and i.KeyCode == cfg.Key) or i.UserInputType == cfg.Key then fire(false) end
    end)

    render(); flag()
    Library:_Register(cfg, o)
    return cfg
end

function Section:Keybind(o)
    o = o or {}
    local row, right = self:_row(14)
    Text(row, tostring(o.Name or "Keybind"), { Size = dim2(1, -50, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    return self:_keybind(right, o)
end

----------------------------------------------------------------------------------------------------
-- keybind list / status / menu button
----------------------------------------------------------------------------------------------------
function Library:RefreshKeybindList()
    local holder = self.KeybindHolder
    if not holder then return end
    for _, c in ipairs(holder.List:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
    local n = 0
    for cfg in pairs(self.KeybindEntries) do
        local active = cfg.Active and cfg.Key and cfg.Mode ~= "Press"
        if active then
            n += 1
            Text(holder.List, string.format("%s [%s] (%s)", tostring(cfg.Name), KeyText(cfg.Key), cfg.Mode:lower()), { Size = dim2(0, 0, 0, 14), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = n })
        end
    end
end

function Library:_BuildExtras(Window)
    local gui = self:GetGui()
    -- keybind list
    local kOuter, kInner = Box(self.Overlay, "outline", "background", {})
    kOuter.Position, kOuter.Size, kOuter.AutomaticSize, kOuter.Visible, kOuter.ZIndex = dim2(0, 12, 0.4, 0), dim2(0, 130, 0, 0), Enum.AutomaticSize.XY, false, 150
    kInner.Size, kInner.AutomaticSize, kInner.ZIndex = dim2(1, -2, 0, 0), Enum.AutomaticSize.XY, 150
    kOuter.Size = dim2(0, 130, 0, 0)
    Library:Create("UIPadding", { Parent = kInner, PaddingLeft = dim(0, 6), PaddingRight = dim(0, 6), PaddingTop = dim(0, 3), PaddingBottom = dim(0, 4) })
    local kLayout = Library:Create("UIListLayout", { Parent = kInner, SortOrder = Enum.SortOrder.LayoutOrder })
    Text(kInner, "keybinds", { Size = dim2(1, 0, 0, 14), LayoutOrder = -1, ColorKey = "accent" })
    local kList = Library:Create("Frame", { Parent = kInner, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 150 })
    Library:Create("UIListLayout", { Parent = kList, SortOrder = Enum.SortOrder.LayoutOrder })
    self.KeybindHolder = { Frame = kOuter, List = kList }
    local kDrag, kStart, kOrigin = false
    kOuter.InputBegan:Connect(function(i) if IsPress(i) then kDrag, kStart, kOrigin = true, Pointer(i), kOuter.AbsolutePosition end end)
    self:Connection(UIS.InputChanged, function(i)
        if kDrag and IsMove(i) then local d = Pointer(i) - kStart; kOuter.Position = UDim2.fromOffset(kOrigin.X + d.X, kOrigin.Y + d.Y) end
    end)
    self:Connection(UIS.InputEnded, function(i) if IsPress(i) then kDrag = false end end)
    self:RefreshKeybindList()

    -- status line
    local sOuter, sInner = Box(self.Overlay, "outline", "background", {})
    sOuter.AnchorPoint, sOuter.Position, sOuter.AutomaticSize, sOuter.Visible, sOuter.ZIndex = vec2(1, 0), dim2(1, -12, 0, 12), Enum.AutomaticSize.XY, false, 150
    sOuter.Size = dim2(0, 0, 0, 0)
    sInner.Size, sInner.AutomaticSize, sInner.ZIndex = dim2(0, 0, 0, 0), Enum.AutomaticSize.XY, 150
    Library:Create("UIPadding", { Parent = sInner, PaddingLeft = dim(0, 6), PaddingRight = dim(0, 6), PaddingTop = dim(0, 3), PaddingBottom = dim(0, 4) })
    local sText = Text(sInner, "", { Size = dim2(0, 0, 0, 14), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 151 })
    local sAccent = Library:Create("Frame", { Parent = sOuter, Size = dim2(1, 0, 0, 1), ZIndex = 152 })
    Library:Themify(sAccent, "accent")
    self.StatusFrame = sOuter
    local frames, last, fps = 0, os.clock(), 60
    self:Connection(RunService.RenderStepped, function()
        frames += 1
        local now = os.clock()
        if now - last >= 0.5 then
            fps = math.floor(frames / (now - last) + 0.5)
            frames, last = 0, now
            if sOuter.Visible then
                local ping = 0
                pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
                sText.Text = string.format("%s | %s | %d fps | %d ms", Window.Title, lp.Name, fps, ping)
            end
        end
    end)

    -- menu button
    local mOuter, mInner = Box(self.Overlay, "outline", "background", {})
    mOuter.AnchorPoint, mOuter.Position, mOuter.Size, mOuter.Visible, mOuter.ZIndex = vec2(0.5, 0), dim2(0.5, 0, 0, 10), dim2(0, 64, 0, 22), IsMobile, 150
    mInner.ZIndex = 150
    Text(mInner, "menu", { Size = dim2(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 151, ColorKey = "accent" })
    local mBtn = Library:Create("TextButton", { Parent = mOuter, Size = dim2(1, 0, 1, 0), ZIndex = 152 })
    local mDrag, mMoved, mStart, mOrigin = false, false
    mBtn.InputBegan:Connect(function(i) if IsPress(i) then mDrag, mMoved, mStart, mOrigin = true, false, Pointer(i), mOuter.AbsolutePosition + vec2(mOuter.AbsoluteSize.X / 2, 0) end end)
    self:Connection(UIS.InputChanged, function(i)
        if mDrag and IsMove(i) then
            local d = Pointer(i) - mStart
            if d.Magnitude > 4 then mMoved = true end
            if mMoved then mOuter.Position = UDim2.fromOffset(mOrigin.X + d.X, mOrigin.Y + d.Y) end
        end
    end)
    self:Connection(UIS.InputEnded, function(i)
        if mDrag and IsPress(i) then
            mDrag = false
            if not mMoved then Window.ToggleMenu(not Window.Visible) end
        end
    end)
    self.MenuButton = mOuter
end

----------------------------------------------------------------------------------------------------
-- tabs
----------------------------------------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab

function Tab:Section(o)
    o = o or {}
    local side = o.Side
    if side ~= "Left" and side ~= "Right" then
        side = (self.Left.AbsoluteCanvasSize.Y <= self.Right.AbsoluteCanvasSize.Y) and "Left" or "Right"
    end
    local column = self[side]
    local outer = Library:Create("Frame", { Parent = column, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = #column:GetChildren() })
    Library:Themify(outer, "outline")
    Library:Create("UIPadding", { Parent = outer, PaddingLeft = dim(0, 1), PaddingRight = dim(0, 1), PaddingTop = dim(0, 1), PaddingBottom = dim(0, 1) })
    local inner = Library:Create("Frame", { Parent = outer, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
    Library:Themify(inner, "tab_background")
    Library:Create("UIListLayout", { Parent = inner, SortOrder = Enum.SortOrder.LayoutOrder })
    local head = Library:Create("Frame", { Parent = inner, Size = dim2(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 1 })
    Text(head, tostring(o.Name or "Section"), { Position = dim2(0, 6, 0, 0), Size = dim2(1, -12, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    local line = Library:Create("Frame", { Parent = inner, Size = dim2(1, 0, 0, 1), LayoutOrder = 2 })
    Library:Themify(line, "accent")
    local content = Library:Create("Frame", { Parent = inner, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3 })
    Library:Create("UIListLayout", { Parent = content, Padding = dim(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
    Library:Create("UIPadding", { Parent = content, PaddingLeft = dim(0, 6), PaddingRight = dim(0, 6), PaddingTop = dim(0, 6), PaddingBottom = dim(0, 7) })
    local sec = setmetatable({ Content = content, Frame = outer, _order = 1, Tab = self, Items = { Outer = outer, Content = content } }, Section)
    return sec
end
function Tab:AddLeftGroupbox(o) o = o or {}; o.Side = "Left"; return self:Section(o) end
function Tab:AddRightGroupbox(o) o = o or {}; o.Side = "Right"; return self:Section(o) end
function Tab:AddSubTab(o) return self end
function Tab:InterfaceManager(o) return Library:_InterfacePanel(self.Window, self:Section({ Name = (o and o.Name) or "Interface", Side = (o and o.Side) or "Left" })) end
function Tab:ConfigManager(o) return Library:_ConfigPanel(self.Window, self:Section({ Name = (o and o.Name) or "Configs", Side = (o and o.Side) or "Left" })) end
function Tab:ThemeManager(o) return Library:_ThemePanel(self.Window, self:Section({ Name = (o and o.Name) or "Themes", Side = (o and o.Side) or "Right" })) end


----------------------------------------------------------------------------------------------------
-- window
----------------------------------------------------------------------------------------------------
function Library:Window(o)
    o = o or {}
    if o.Folder then
        self.Directory = tostring(o.Folder)
        ensureFolders()
    end
    local gui = self:GetGui()
    local Window = {
        Title = o.Name or "Femboy.Hooked", Tabs = {}, Visible = true, Items = {},
    }
    local size = o.Size or dim2(0, 560, 0, 440)
    local vp = Viewport()
    local w, h = math.min(size.X.Offset, vp.X - 20), math.min(size.Y.Offset, vp.Y - 20)

    local root = Library:Create("CanvasGroup", { Parent = gui, Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset((vp.X - w) / 2, (vp.Y - h) / 2), ZIndex = 10 })
    Library:Themify(root, "outline")
    local glow = Library:Create("UIStroke", { Parent = root, Thickness = 1, Transparency = 0.75, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
    Library:Themify(glow, "glow", "Color")
    local inline = Library:Create("Frame", { Parent = root, Position = dim2(0, 1, 0, 1), Size = dim2(1, -2, 1, -2) })
    Library:Themify(inline, "inline")
    local bg = Library:Create("Frame", { Parent = inline, Position = dim2(0, 1, 0, 1), Size = dim2(1, -2, 1, -2) })
    Library:Themify(bg, "background")

    local header = Library:Create("Frame", { Parent = bg, Size = dim2(1, 0, 0, 24), BackgroundColor3 = rgb(255, 255, 255) })
    Library:Gradient(header, "Selected")
    local titleLbl = Text(header, Window.Title, { Position = dim2(0, 8, 0, 0), Size = dim2(1, -16, 1, -2), TextSize = 13 })
    local accentBar = Library:Create("Frame", { Parent = header, AnchorPoint = vec2(0, 1), Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 2) })
    Library:Themify(accentBar, "accent")
    Library:Create("UIGradient", { Parent = accentBar, Color = ColorSequence.new(rgb(255, 255, 255), rgb(158, 158, 158)) })

    local tabBar = Library:Create("Frame", { Parent = bg, Position = dim2(0, 0, 0, 24), Size = dim2(1, 0, 0, 24) })
    Library:Themify(tabBar, "tab_background")
    local tabScroll = Library:Create("ScrollingFrame", { Parent = tabBar, Size = dim2(1, 0, 1, -1), CanvasSize = dim2(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X })
    Library:Create("UIListLayout", { Parent = tabScroll, FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder })
    local tabLine = Library:Create("Frame", { Parent = tabBar, AnchorPoint = vec2(0, 1), Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 1) })
    Library:Themify(tabLine, "outline")

    local pages = Library:Create("Frame", { Parent = bg, Position = dim2(0, 0, 0, 48), Size = dim2(1, 0, 1, -48), ClipsDescendants = true, BackgroundTransparency = 1 })

    Window.Items.Window, Window.Items.Title, Window.Items.Pages = root, titleLbl, pages

    -- drag
    local dragStart, dragOrigin
    header.InputBegan:Connect(function(i)
        if IsPress(i) then dragStart, dragOrigin = Pointer(i), root.AbsolutePosition; Library:CloseElement() end
    end)
    Library:Connection(UIS.InputChanged, function(i)
        if dragStart and IsMove(i) then
            local d = Pointer(i) - dragStart
            root.Position = UDim2.fromOffset(dragOrigin.X + d.X, dragOrigin.Y + d.Y)
        end
    end)
    Library:Connection(UIS.InputEnded, function(i) if IsPress(i) then dragStart = nil end end)

    function Window.ToggleMenu(v)
        if v == nil then v = not Window.Visible end
        Window.Visible = v and true or false
        Library:CloseElement()
        if Library.FadeMenu then
            if Window.Visible then root.Visible = true end
            Library:Tween(root, { GroupTransparency = Window.Visible and 0 or 1 }, TweenInfo.new(0.2))
            if not Window.Visible then task.delay(0.2, function() if not Window.Visible then root.Visible = false end end) end
        else
            root.GroupTransparency = 0
            root.Visible = Window.Visible
        end
    end
    function Window.ToggleKeybindList(v) if Library.KeybindHolder then Library.KeybindHolder.Frame.Visible = v and true or false end end
    function Window.ToggleStatus(v) if Library.StatusFrame then Library.StatusFrame.Visible = v and true or false end end
    Window.ToggleWatermark = Window.ToggleStatus
    function Window.ToggleMenuButton(v) if Library.MenuButton then Library.MenuButton.Visible = (v or IsMobile) and true or false end end
    function Window.ChangeTitle(t) Window.Title = tostring(t or ""); titleLbl.Text = Window.Title end
    function Window:Notify(n)
        n = n or {}
        local title = n.Title and tostring(n.Title) or ""
        Notifications:Create({ Name = (title ~= "" and (title .. ": ") or "") .. tostring(n.Content or ""), LifeTime = n.Duration or 4 })
    end
    function Window:Destroy() Library:Unload() end

    -- tabs
    local current
    function Window:Tab(t)
        t = t or {}
        local tab = setmetatable({ Name = tostring(t.Name or "Tab"), Window = Window }, Tab)
        local btn = Library:Create("TextButton", { Parent = tabScroll, Size = dim2(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = #Window.Tabs + 1 })
        Library:Create("UIPadding", { Parent = btn, PaddingLeft = dim(0, 12), PaddingRight = dim(0, 12) })
        local lbl = Text(btn, tab.Name, { Size = dim2(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextTransparency = 0.5 })
        local mark = Library:Create("Frame", { Parent = btn, AnchorPoint = vec2(0, 1), Position = dim2(0, -12, 1, 0), Size = dim2(1, 24, 0, 2), BackgroundTransparency = 1 })
        Library:Themify(mark, "accent")
        local page = Library:Create("Frame", { Parent = pages, Size = dim2(1, 0, 1, 0), Visible = false, BackgroundTransparency = 1 })
        local function column(x, ox)
            local sf = Library:Create("ScrollingFrame", { Parent = page, Position = dim2(x, ox, 0, 6), Size = dim2(0.5, -9, 1, -12), CanvasSize = dim2(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, VerticalScrollBarInset = Enum.ScrollBarInset.None })
            Library:Themify(sf, "accent", "ScrollBarImageColor3")
            Library:Create("UIListLayout", { Parent = sf, Padding = dim(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
            Library:Create("UIPadding", { Parent = sf, PaddingRight = dim(0, 4) })
            return sf
        end
        tab.Left, tab.Right = column(0, 6), column(0.5, 3)
        tab.Items = { Button = btn, Page = page, Label = lbl }
        function tab.Select()
            if current and current ~= tab then
                current.Items.Page.Visible = false
                current.Items.Label.TextTransparency = 0.5
                current.Items.Mark.BackgroundTransparency = 1
            end
            current = tab
            page.Visible = true
            lbl.TextTransparency = 0
            mark.BackgroundTransparency = 0
            Library:CloseElement()
        end
        tab.Items.Mark = mark
        btn.MouseButton1Click:Connect(tab.Select)
        Window.Tabs[#Window.Tabs + 1] = tab
        if #Window.Tabs == 1 then tab.Select() end
        return tab
    end

    Library:_BuildExtras(Window)
    Library.Windows[#Library.Windows + 1] = Window
    Library.CurrentWindow = Window

    -- autoload helpers
    local function autoloadFile() return Library.Directory .. "/autoload.txt" end
    local function accountFile() return Library.Directory .. "/autoload_" .. tostring(lp.UserId) .. ".txt" end
    function Window:GetAutoload()
        local ok, name = pcall(function()
            if isfile and isfile(accountFile()) then return readfile(accountFile()) end
            if isfile and isfile(autoloadFile()) then return readfile(autoloadFile()) end
        end)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    function Window:LoadAutoload()
        local name = Window:GetAutoload()
        if not name then return end
        local done, info = Library:_LoadConfigFile(name)
        Window:Notify({ Title = "Config", Content = done and ("Autoloaded " .. name) or ("Autoload failed: " .. tostring(info)) })
    end
    function Window:ImportConfig(code, name, apply) return Library:_ImportCode(code, name, apply) end
    Window.AutoloadFile, Window.AccountFile = autoloadFile, accountFile
    return Window
end

----------------------------------------------------------------------------------------------------
-- config file helpers
----------------------------------------------------------------------------------------------------
local function cfgDir() return Library.Directory .. "/configs" end
local function cfgPath(name)
    if type(name) ~= "string" then return nil end
    local clean = name:gsub("[^%w _%-]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then return nil end
    return cfgDir() .. "/" .. clean .. ".cfg"
end
local function listConfigs()
    local out = {}
    pcall(function()
        for _, f in ipairs(listfiles(cfgDir())) do
            local n = tostring(f):match("([^/\\]+)%.cfg$")
            if n then out[#out + 1] = n end
        end
    end)
    table.sort(out)
    if #out == 0 then out[1] = "(none)" end
    return out
end
function Library:_SaveConfigFile(name)
    local p = cfgPath(name)
    if not p then return false, "enter a config name first" end
    if not writefile then return false, "executor cannot write files" end
    ensureFolders()
    local ok, err = pcall(function() writefile(p, Library:GetConfig()) end)
    return ok, ok and p or tostring(err)
end
function Library:_LoadConfigFile(name)
    local p = cfgPath(name)
    if not p then return false, "enter a config name first" end
    if not (isfile and readfile) or not isfile(p) then return false, "config not found" end
    local ok, data = pcall(readfile, p)
    if not ok then return false, "cannot read file" end
    if Library:LoadConfig(data) then return true, p end
    return false, "config is corrupt"
end
function Library:_ExportCode(name)
    return HttpService:JSONEncode({ Folder = Library.Directory, Name = name, Config = Library:GetConfig() })
end
function Library:_ImportCode(code, name, apply)
    local function decode(t)
        local ok, v = pcall(HttpService.JSONDecode, HttpService, t)
        if ok and type(v) == "table" then return v end
    end
    local text = tostring(code or ""):match("^%s*(.-)%s*$")
    local data = decode(text)
    if not data then return false, "invalid config code (cut off or not JSON)" end
    local flags = data
    if type(data.Config) == "string" then flags = decode(data.Config)
    elseif type(data.Config) == "table" then flags = data.Config end
    if not flags then return false, "bad config body" end
    for flag, e in pairs(flags) do
        if type(flag) ~= "string" or type(e) ~= "table" then return false, "not a config code" end
    end
    local applied, skipped = 0, 0
    if apply then
        for flag, e in pairs(flags) do
            local c = flag ~= "Theme.Preset" and Library.ConfigFlags[flag]
            if c and e.Value ~= nil and pcall(c.Import, e.Value) then applied += 1 else skipped += 1 end
        end
    end
    local target = name or data.Name or "Imported"
    local saved, info = Library:_SaveConfigFile(target)
    if not saved then return false, "applied " .. applied .. ", but not saved: " .. tostring(info) end
    return true, "Imported " .. target .. ": " .. applied .. " applied, " .. skipped .. " skipped"
end

local function notify(title, content, dur)
    Notifications:Create({ Name = (title and title ~= "" and (title .. ": ") or "") .. tostring(content or ""), LifeTime = dur or 4 })
end

----------------------------------------------------------------------------------------------------
-- settings: interface
----------------------------------------------------------------------------------------------------
function Library:_InterfacePanel(Window, sec)
    sec:Toggle({ Name = "Keybind List", Flag = "UI.KeybindList", Default = false, Callback = function(v) Window.ToggleKeybindList(v) end })
    sec:Toggle({ Name = "Status Line", Flag = "UI.Status", Default = false, Callback = function(v) Window.ToggleStatus(v) end })
    sec:Toggle({ Name = "Menu Fade", Flag = "UI.Fade", Default = false, Callback = function(v) Library.FadeMenu = v end })
    if not IsMobile then
        sec:Toggle({ Name = "Show Menu Button", Flag = "UI.MenuButton", Default = false, Callback = function(v) Window.ToggleMenuButton(v) end })
    end
    sec:Label({ Name = "Toggle UI Key" }):Keybind({
        Name = "Toggle UI Key", Flag = "UI.MenuKey", Default = "RightControl", Mode = "Press", ShowInList = false,
        Callback = function() Window.ToggleMenu(not Window.Visible) end,
    })
    sec:Textbox({ Name = "Menu Title", Flag = "UI.Title", Default = Window.Title, PlaceHolder = "title here...", Callback = function(t) if t ~= "" then Window.ChangeTitle(t) end end })
    sec:Button({ Name = "Minimize UI", Style = "Primary", Callback = function()
        Window.ToggleMenu(false)
        notify("UI", "Minimized. Press the Toggle UI Key to bring it back.", 4)
    end })
    sec:Button({ Name = "Unload Script", Style = "Primary", Callback = function()
        Library:Confirm({ Title = "Unload?", Content = "All features turned off and the UI closed.", ConfirmText = "Unload", CancelText = "Cancel",
            Callback = function() Library:Unload() end })
    end })
    return sec
end

----------------------------------------------------------------------------------------------------
-- settings: configs
----------------------------------------------------------------------------------------------------
function Library:_ConfigPanel(Window, sec)
    local state = { name = "" }
    local nameBox
    local ready = false
    local list = sec:Dropdown({
        Name = "Configs", Flag = "config_Name_list", NoSave = true, Options = listConfigs(), Default = listConfigs()[1],
        Callback = function(opt)
            if not ready or type(opt) ~= "string" or opt == "(none)" then return end
            state.name, state.selected = opt, opt
            if nameBox then nameBox.Set(opt) end
        end,
    })
    nameBox = sec:Textbox({
        Name = "Config Name", Flag = "config_Name_text", NoSave = true, PlaceHolder = "type a name...", Default = "",
        Callback = function(t) state.name = tostring(t or "") end,
    })
    ready = true
    local function refresh() pcall(function() list.RefreshOptions(listConfigs()) end) end

    sec:Button({ Name = "Save", Style = "Primary", Callback = function()
        local ok, info = Library:_SaveConfigFile(state.name)
        notify("Config", ok and ("Saved " .. info) or info)
        if ok then refresh() end
    end })
    sec:Button({ Name = "Load", Callback = function()
        local ok, info = Library:_LoadConfigFile(state.name)
        notify("Config", ok and ("Loaded " .. info) or info)
    end })
    sec:Button({ Name = "Delete", Callback = function()
        local p = cfgPath(state.name)
        if not p or not (isfile and delfile) or not isfile(p) then notify("Config", "config not found"); return end
        Library:Confirm({ Title = "Delete config?", Content = state.name, ConfirmText = "Delete", CancelText = "Cancel",
            Callback = function() pcall(delfile, p); refresh(); notify("Config", "Deleted " .. state.name) end })
    end })
    sec:Button({ Name = "Refresh List", Callback = refresh })
    sec:Button({ Name = "Rename", Callback = function()
        local selected = state.selected
        local from, to = cfgPath(selected), cfgPath(state.name)
        if not (from and to and isfile and readfile and writefile and delfile and isfile(from)) then
            notify("Config", "pick a config, then type the new name"); return
        end
        if isfile(to) then notify("Config", "that name already exists"); return end
        local ok = pcall(function() writefile(to, readfile(from)); delfile(from) end)
        if ok then
            for _, file in ipairs({ Window.AutoloadFile(), Window.AccountFile() }) do
                pcall(function() if isfile(file) and readfile(file) == selected then writefile(file, state.name) end end)
            end
            state.selected = state.name
            refresh()
        end
        notify("Config", ok and ("Renamed to " .. state.name) or "rename failed")
    end })
    sec:Button({ Name = "Reset Settings", Callback = function()
        Library:Confirm({ Title = "Reset settings?", Content = "Every control goes back to its default.", ConfirmText = "Reset", CancelText = "Cancel",
            Callback = function()
                for flag, value in pairs(Library.Defaults) do
                    local c = Library.ConfigFlags[flag]
                    if c then pcall(c.Import, value) end
                end
            end })
    end })
    local mode = sec:Dropdown({ Name = "Autoload Mode", Flag = "UI.AutoloadMode", Options = { "Global", "Account" }, Default = "Global" })
    sec:Button({ Name = "Set As Autoload", Callback = function()
        local p = cfgPath(state.name)
        if not p or not (isfile and writefile) or not isfile(p) then notify("Config", "save the config first"); return end
        ensureFolders()
        local file = Window.AutoloadFile()
        if mode.Value == "Account" then
            file = Window.AccountFile()
        else
            pcall(function() if isfile(Window.AccountFile()) then delfile(Window.AccountFile()) end end)
        end
        local ok = pcall(writefile, file, state.name)
        notify("Config", ok and ("Autoload: " .. state.name) or "cannot write file")
    end })
    sec:Button({ Name = "Clear Autoload", Callback = function()
        for _, file in ipairs({ Window.AutoloadFile(), Window.AccountFile() }) do
            pcall(function() if isfile and isfile(file) then delfile(file) end end)
        end
        notify("Config", "Autoload cleared", 3)
    end })
    sec:Button({ Name = "Copy Config Code", Callback = function()
        if not setclipboard then notify("Config", "executor has no setclipboard"); return end
        local ok = pcall(function() setclipboard(Library:_ExportCode(state.name ~= "" and state.name or "Shared")) end)
        notify("Config", ok and "Code copied" or "copy failed")
    end })
    local pasted = ""
    local codeBox = sec:Textbox({
        Name = "Config Code", Flag = "config_code_text", NoSave = true, PlaceHolder = "paste code here...", Default = "",
        Callback = function(t) pasted = tostring(t or "") end,
    })
    pcall(function() codeBox.Items.Input.ClipsDescendants = true end)
    sec:Button({ Name = "Import Code", Style = "Primary", Callback = function()
        local code = pasted
        if code == "" and getclipboard then
            local ok, clip = pcall(getclipboard)
            if ok and type(clip) == "string" then code = clip end
        end
        if code == "" then notify("Config", "paste a code first"); return end
        local ok, info = Library:_ImportCode(code, state.name ~= "" and state.name or nil, true)
        if ok then codeBox.Set(""); pasted = ""; refresh() end
        notify("Config", info, 5)
    end })
    return sec
end

----------------------------------------------------------------------------------------------------
-- settings: themes
----------------------------------------------------------------------------------------------------
function Library:_ThemePanel(Window, sec)
    local P = Themes.preset
    local rows = {
        { "Accent", "accent" }, { "Inline", "inline" }, { "Gradient", "gradient" }, { "Outline", "outline" },
        { "Background", "background" }, { "Text Color", "text_color" }, { "Text Outline", "text_outline" },
        { "Tab Background", "tab_background" }, { "Glow", "glow" },
    }
    local pickers = {}
    local presets = {
        Hooked = { P.background, P.gradient, P.inline, P.outline, P.accent, P.text_color },
        Jade = { Color3.fromRGB(16, 20, 17), Color3.fromRGB(22, 28, 23), Color3.fromRGB(32, 44, 34), Color3.fromRGB(12, 14, 12), Color3.fromRGB(50, 230, 150), Color3.fromRGB(235, 248, 238) },
        Midnight = { Color3.fromRGB(18, 22, 31), Color3.fromRGB(22, 26, 37), Color3.fromRGB(37, 44, 60), Color3.fromRGB(15, 18, 26), Color3.fromRGB(128, 160, 246), Color3.fromRGB(228, 232, 242) },
        Ocean = { Color3.fromRGB(15, 24, 29), Color3.fromRGB(18, 29, 35), Color3.fromRGB(31, 48, 56), Color3.fromRGB(12, 20, 24), Color3.fromRGB(110, 214, 222), Color3.fromRGB(226, 238, 240) },
        Rose = { Color3.fromRGB(27, 18, 22), Color3.fromRGB(32, 21, 26), Color3.fromRGB(48, 34, 40), Color3.fromRGB(22, 15, 18), Color3.fromRGB(246, 160, 186), Color3.fromRGB(240, 228, 232) },
        Emerald = { Color3.fromRGB(16, 24, 20), Color3.fromRGB(20, 29, 24), Color3.fromRGB(33, 47, 40), Color3.fromRGB(13, 20, 17), Color3.fromRGB(132, 226, 170), Color3.fromRGB(228, 240, 233) },
        Amber = { Color3.fromRGB(27, 22, 16), Color3.fromRGB(32, 26, 19), Color3.fromRGB(49, 41, 31), Color3.fromRGB(22, 18, 13), Color3.fromRGB(246, 196, 120), Color3.fromRGB(242, 236, 226) },
        Mono = { Color3.fromRGB(20, 20, 21), Color3.fromRGB(25, 25, 26), Color3.fromRGB(40, 40, 42), Color3.fromRGB(16, 16, 17), Color3.fromRGB(236, 236, 240), Color3.fromRGB(234, 234, 236) },
        Nebula = { Color3.fromRGB(18, 15, 35), Color3.fromRGB(23, 19, 43), Color3.fromRGB(39, 32, 68), Color3.fromRGB(14, 12, 28), Color3.fromRGB(199, 125, 255), Color3.fromRGB(236, 230, 252) },
        Synthwave = { Color3.fromRGB(25, 15, 37), Color3.fromRGB(31, 18, 45), Color3.fromRGB(52, 30, 72), Color3.fromRGB(20, 12, 30), Color3.fromRGB(255, 94, 198), Color3.fromRGB(250, 232, 246) },
        Sakura = { Color3.fromRGB(29, 17, 24), Color3.fromRGB(35, 20, 29), Color3.fromRGB(54, 32, 45), Color3.fromRGB(24, 14, 20), Color3.fromRGB(255, 158, 200), Color3.fromRGB(248, 232, 240) },
        Velvet = { Color3.fromRGB(25, 12, 20), Color3.fromRGB(31, 15, 25), Color3.fromRGB(50, 25, 40), Color3.fromRGB(20, 10, 16), Color3.fromRGB(222, 110, 170), Color3.fromRGB(244, 228, 238) },
        Crimson = { Color3.fromRGB(23, 12, 15), Color3.fromRGB(28, 14, 18), Color3.fromRGB(46, 24, 29), Color3.fromRGB(18, 10, 12), Color3.fromRGB(244, 74, 94), Color3.fromRGB(244, 230, 232) },
        Sunset = { Color3.fromRGB(27, 16, 17), Color3.fromRGB(33, 19, 21), Color3.fromRGB(52, 31, 32), Color3.fromRGB(22, 13, 14), Color3.fromRGB(255, 138, 92), Color3.fromRGB(248, 234, 228) },
        Gold = { Color3.fromRGB(18, 17, 14), Color3.fromRGB(23, 21, 17), Color3.fromRGB(38, 35, 28), Color3.fromRGB(14, 13, 11), Color3.fromRGB(232, 196, 122), Color3.fromRGB(240, 234, 222) },
        Cyber = { Color3.fromRGB(17, 17, 19), Color3.fromRGB(21, 21, 24), Color3.fromRGB(36, 36, 40), Color3.fromRGB(13, 13, 15), Color3.fromRGB(250, 226, 72), Color3.fromRGB(240, 240, 232) },
        Toxic = { Color3.fromRGB(14, 18, 14), Color3.fromRGB(18, 23, 18), Color3.fromRGB(31, 39, 30), Color3.fromRGB(11, 14, 11), Color3.fromRGB(184, 255, 74), Color3.fromRGB(232, 242, 228) },
        Matcha = { Color3.fromRGB(20, 23, 17), Color3.fromRGB(24, 28, 21), Color3.fromRGB(40, 46, 34), Color3.fromRGB(16, 19, 14), Color3.fromRGB(176, 214, 140), Color3.fromRGB(236, 240, 228) },
        Aurora = { Color3.fromRGB(12, 25, 27), Color3.fromRGB(15, 30, 33), Color3.fromRGB(26, 50, 53), Color3.fromRGB(10, 20, 22), Color3.fromRGB(94, 240, 180), Color3.fromRGB(224, 246, 240) },
        Frost = { Color3.fromRGB(16, 21, 28), Color3.fromRGB(20, 26, 34), Color3.fromRGB(34, 43, 56), Color3.fromRGB(13, 17, 23), Color3.fromRGB(164, 214, 255), Color3.fromRGB(230, 238, 246) },
        Abyss = { Color3.fromRGB(9, 14, 28), Color3.fromRGB(12, 18, 35), Color3.fromRGB(22, 31, 58), Color3.fromRGB(7, 11, 22), Color3.fromRGB(72, 148, 255), Color3.fromRGB(226, 234, 250) },
        Halloween = { Color3.fromRGB(23, 15, 25), Color3.fromRGB(28, 18, 30), Color3.fromRGB(46, 30, 48), Color3.fromRGB(18, 12, 20), Color3.fromRGB(255, 138, 36), Color3.fromRGB(246, 234, 224) },
        Haunted = { Color3.fromRGB(18, 15, 26), Color3.fromRGB(22, 18, 32), Color3.fromRGB(38, 31, 54), Color3.fromRGB(14, 12, 20), Color3.fromRGB(156, 255, 110), Color3.fromRGB(232, 240, 228) },
        Christmas = { Color3.fromRGB(15, 25, 19), Color3.fromRGB(19, 30, 23), Color3.fromRGB(32, 50, 38), Color3.fromRGB(12, 20, 15), Color3.fromRGB(236, 72, 80), Color3.fromRGB(240, 244, 236) },
        Valentine = { Color3.fromRGB(30, 14, 21), Color3.fromRGB(36, 17, 25), Color3.fromRGB(58, 27, 40), Color3.fromRGB(24, 12, 17), Color3.fromRGB(255, 92, 140), Color3.fromRGB(252, 232, 240) },
        Lunar = { Color3.fromRGB(28, 12, 12), Color3.fromRGB(34, 15, 14), Color3.fromRGB(54, 24, 22), Color3.fromRGB(22, 10, 10), Color3.fromRGB(246, 196, 84), Color3.fromRGB(250, 236, 222) },
        Tropical = { Color3.fromRGB(12, 27, 30), Color3.fromRGB(15, 33, 36), Color3.fromRGB(26, 54, 58), Color3.fromRGB(10, 22, 24), Color3.fromRGB(255, 170, 90), Color3.fromRGB(232, 246, 244) },
        Dracula = { Color3.fromRGB(29, 30, 40), Color3.fromRGB(34, 36, 47), Color3.fromRGB(52, 55, 70), Color3.fromRGB(24, 25, 33), Color3.fromRGB(189, 147, 249), Color3.fromRGB(246, 246, 238) },
        Coffee = { Color3.fromRGB(25, 20, 16), Color3.fromRGB(30, 24, 19), Color3.fromRGB(48, 39, 31), Color3.fromRGB(20, 16, 13), Color3.fromRGB(214, 170, 124), Color3.fromRGB(240, 230, 218) },
    }
    local names = { "Custom" }
    for n in pairs(presets) do names[#names + 1] = n end
    table.sort(names, function(a, b) return a == "Custom" or (b ~= "Custom" and a < b) end)
    sec:Dropdown({ Name = "Preset", Flag = "Theme.Preset", NoSave = true, Options = names, Default = "Custom", Callback = function(name)
        local p = presets[name]
        if not p then return end
        local keys = { "background", "gradient", "inline", "outline", "accent", "text_color" }
        for i, key in ipairs(keys) do pickers[key].Set(p[i]) end
        pickers.tab_background.Set(p[1])
    end })
    for _, r in ipairs(rows) do
        pickers[r[2]] = sec:Colorpicker({ Name = r[1], Flag = "Theme." .. r[2], Color = Themes.preset[r[2]], Callback = function(c)
            Library:RefreshTheme(r[2], c)
        end })
    end
    sec:Dropdown({ Name = "Tweening Style", Flag = "Theme.Tween", Default = "Quint",
        Options = { "Linear", "Sine", "Back", "Quad", "Quart", "Quint", "Bounce", "Elastic", "Exponential", "Circular", "Cubic" },
        Callback = function(v)
            local ok, e = pcall(function() return Enum.EasingStyle[v] end)
            if ok and e then Library.EasingStyle = e end
        end })
    sec:Slider({ Name = "Tweening Speed", Flag = "Theme.Speed", Min = 0, Max = 2, Decimal = 0.01, Default = 0.25, Suffix = "s",
        Callback = function(v) Library.TweeningSpeed = v end })
    return sec
end

----------------------------------------------------------------------------------------------------
-- Library:Configs(window): the whole Settings tab
----------------------------------------------------------------------------------------------------
function Library:Configs(window)
    window = window or self.CurrentWindow
    local tab = window:Tab({ Name = "Settings" })
    tab:InterfaceManager({ Name = "Interface", Side = "Left" })
    tab:ConfigManager({ Name = "Configs", Side = "Left" })
    tab:ThemeManager({ Name = "Themes", Side = "Right" })
    return tab
end

genv.Library = Library
return Library, Notifications, Themes
