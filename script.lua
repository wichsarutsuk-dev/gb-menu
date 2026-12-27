local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ==========================================
-- เคลียร์ของเก่าก่อนรันซ้ำ
-- ==========================================
local function safeDestroy(obj)
	if obj and obj.Parent then
		pcall(function() obj:Destroy() end)
	end
end

safeDestroy(game:GetService("CoreGui"):FindFirstChild("G&B_CircleGUI"))
safeDestroy(LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("G&B_CircleGUI"))
safeDestroy(Workspace:FindFirstChild("TestZombieESPContainer"))

-- ==========================================
-- สถานะระบบต่างๆ
-- ==========================================
local state = {
	pvpESP = false,
	greenESP = false,
	teamTransIndex = 2,

	brightnessEnabled = false,
	brightnessLevel = 2, -- มีแค่ระดับ 1, 2, 3, 4
	noFogEnabled = false,

	speedHackEnabled = false,
	walkSpeedValue = 16,

	cameraLocked = false,
	lockedCFrame = CFrame.new(),

	zombieESPEnabled = false,
	zombieTransIndex = 7, -- 70%
	maxZombieStuds = 250,
	zombieKinds = {
		Barrel = true,
		Fast = true,
		Igniter = true,
		Sapper = true,
		Cuirassier = true,
		Normal = true,
	},

	runnerAlertEnabled = false,
	runnerAlertStuds = 50, -- ช่วง 35 - 60 Studs
}

-- ค่าแสงแต่ละระดับ (1 - 4) ปรับให้นุ่มลง ไม่ขาวโพลนแสบตา
local fullbrightPresets = {
	[1] = { amb = 115, brightness = 1.35, exposure = 0.20, ccBright = 0.02 },
	[2] = { amb = 150, brightness = 1.75, exposure = 0.42, ccBright = 0.06 },
	[3] = { amb = 185, brightness = 2.15, exposure = 0.65, ccBright = 0.11 },
	[4] = { amb = 215, brightness = 2.55, exposure = 0.90, ccBright = 0.17 },
}

local savedLighting = nil
local savedEffects = {}
local customCC = nil

local function getOrCreateCC()
	if not customCC or not customCC.Parent then
		customCC = Lighting:FindFirstChild("GB_FullbrightCC")
		if not customCC then
			customCC = Instance.new("ColorCorrectionEffect")
			customCC.Name = "GB_FullbrightCC"
			customCC.Parent = Lighting
		end
	end
	return customCC
end

local function captureLighting()
	savedLighting = {
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
		GlobalShadows = Lighting.GlobalShadows,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
		ColorShift_Bottom = Lighting.ColorShift_Bottom,
		ExposureCompensation = Lighting.ExposureCompensation,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		FogEnd = Lighting.FogEnd,
	}
	savedEffects = {}
	for _, container in ipairs({ Lighting, Workspace.CurrentCamera }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj ~= customCC and (obj:IsA("ColorCorrectionEffect") or obj:IsA("Atmosphere")) then
					savedEffects[obj] = {
						Enabled = obj:IsA("ColorCorrectionEffect") and obj.Enabled or nil,
						Density = obj:IsA("Atmosphere") and obj.Density or nil,
						Haze = obj:IsA("Atmosphere") and obj.Haze or nil,
					}
				end
			end
		end
	end
end

local function restoreLighting()
	if customCC then
		pcall(function() customCC:Destroy() end)
		customCC = nil
	end
	if not savedLighting then return end
	Lighting.Brightness = savedLighting.Brightness
	Lighting.ClockTime = savedLighting.ClockTime
	Lighting.GlobalShadows = savedLighting.GlobalShadows
	Lighting.Ambient = savedLighting.Ambient
	Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
	Lighting.ColorShift_Top = savedLighting.ColorShift_Top
	Lighting.ColorShift_Bottom = savedLighting.ColorShift_Bottom
	Lighting.ExposureCompensation = savedLighting.ExposureCompensation
	Lighting.EnvironmentDiffuseScale = savedLighting.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = savedLighting.EnvironmentSpecularScale
	if not state.noFogEnabled then
		Lighting.FogEnd = savedLighting.FogEnd
	end
	for obj, data in pairs(savedEffects) do
		if obj and obj.Parent then
			if obj:IsA("ColorCorrectionEffect") then
				obj.Enabled = data.Enabled
			elseif obj:IsA("Atmosphere") and not state.noFogEnabled then
				obj.Density = data.Density
				obj.Haze = data.Haze
			end
		end
	end
	savedLighting = nil
	savedEffects = {}
end

local function applyFullbright()
	if not state.brightnessEnabled then
		restoreLighting()
		return
	end

	if not savedLighting then
		captureLighting()
	end

	local preset = fullbrightPresets[state.brightnessLevel] or fullbrightPresets[2]
	local ambColor = Color3.fromRGB(preset.amb, preset.amb, preset.amb)

	Lighting.ClockTime = 14
	Lighting.GlobalShadows = false
	Lighting.Ambient = ambColor
	Lighting.OutdoorAmbient = ambColor
	Lighting.ColorShift_Top = ambColor
	Lighting.ColorShift_Bottom = ambColor
	Lighting.Brightness = preset.brightness
	Lighting.ExposureCompensation = preset.exposure
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0

	for _, container in ipairs({ Lighting, Workspace.CurrentCamera }) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj ~= customCC then
					if obj:IsA("ColorCorrectionEffect") then
						obj.Enabled = false
					elseif obj:IsA("Atmosphere") then
						obj.Density = 0
						obj.Haze = 0
					end
				end
			end
		end
	end

	local cc = getOrCreateCC()
	cc.Enabled = true
	cc.Brightness = preset.ccBright
	cc.Contrast = 0
	cc.TintColor = Color3.new(1, 1, 1)
end

local MIN_STUDS = 30
local MAX_STUDS = 1000
local MIN_RUNNER_STUDS = 35
local MAX_RUNNER_STUDS = 60

local teamTransSteps = {
	{ label = "Team ESP Transparency: 20%", value = 0.2 },
	{ label = "Team ESP Transparency: 30%", value = 0.3 },
	{ label = "Team ESP Transparency: 50%", value = 0.5 },
	{ label = "Team ESP Transparency: 60%", value = 0.6 },
	{ label = "Team ESP Transparency: 70%", value = 0.7 },
	{ label = "Team ESP Transparency: 80%", value = 0.8 },
}
local zombieTransSteps = {
	{ label = "Transparency: 10%",  value = 0.1 },
	{ label = "Transparency: 20%",  value = 0.2 },
	{ label = "Transparency: 30%",  value = 0.3 },
	{ label = "Transparency: 40%",  value = 0.4 },
	{ label = "Transparency: 50%",  value = 0.5 },
	{ label = "Transparency: 60%",  value = 0.6 },
	{ label = "Transparency: 70%",  value = 0.7 },
	{ label = "Transparency: 80%",  value = 0.8 },
	{ label = "Transparency: 90%",  value = 0.9 },
	{ label = "Transparency: 100%", value = 1.0 },
}
local zombieTypeConfigs = {
	{ kind = "Barrel",     label = "Barrel (Bomber)",  color = Color3.fromRGB(255, 195, 85),  order = 2 },
	{ kind = "Fast",       label = "Fast (Runner)",     color = Color3.fromRGB(255, 35, 35),   order = 3 },
	{ kind = "Igniter",    label = "Igniter",           color = Color3.fromRGB(255, 255, 30),  order = 4 },
	{ kind = "Sapper",     label = "Sapper (Zapper)",   color = Color3.fromRGB(45, 255, 45),   order = 5 },
	{ kind = "Cuirassier", label = "Cuirassier",        color = Color3.fromRGB(0, 185, 255),   order = 6 },
	{ kind = "Normal",     label = "Normal (Shambler)", color = Color3.fromRGB(185, 190, 255), order = 7 },
}
local zombieColors = {}
for _, cfg in ipairs(zombieTypeConfigs) do
	zombieColors[cfg.kind] = cfg.color
end

local THEME = {
	Border = Color3.fromRGB(56, 189, 248),
	Accent = Color3.fromRGB(24, 145, 215),
	SwitchOff = Color3.fromRGB(68, 76, 88),
	RowBg = Color3.fromRGB(33, 38, 46),
	BtnBg = Color3.fromRGB(46, 51, 59),
	PanelBg = Color3.fromRGB(22, 26, 33),
	ContentBg = Color3.fromRGB(27, 32, 40),
	HeaderBg = Color3.fromRGB(16, 20, 27),
	Danger = Color3.fromRGB(220, 38, 38),
}

-- ==========================================
-- Helper สร้าง UI
-- ==========================================
local function addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function addThemeStroke(parent, thickness)
	local s = Instance.new("UIStroke")
	s.Color = THEME.Border
	s.Thickness = thickness or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function makeButton(parent, text, order, bgColor)
	local btn = Instance.new("TextButton")
	btn.Parent = parent
	btn.LayoutOrder = order or 1
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = bgColor or THEME.BtnBg
	btn.Font = Enum.Font.GothamSemibold
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 12
	btn.BorderSizePixel = 0
	addCorner(btn, 8)
	return btn
end

local function makeSwitchRow(parent, labelText, order, initState, onToggle)
	local row = Instance.new("Frame")
	row.Parent = parent
	row.LayoutOrder = order or 1
	row.Size = UDim2.new(1, 0, 0, 38)
	row.BackgroundColor3 = THEME.RowBg
	row.BorderSizePixel = 0
	addCorner(row, 8)

	local lbl = Instance.new("TextLabel")
	lbl.Parent = row
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.new(0, 10, 0, 0)
	lbl.Size = UDim2.new(1, -74, 1, 0)
	lbl.Font = Enum.Font.GothamSemibold
	lbl.Text = ">  " .. labelText
	lbl.TextColor3 = Color3.fromRGB(235, 240, 248)
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd

	local track = Instance.new("TextButton")
	track.Parent = row
	track.Position = UDim2.new(1, -56, 0.5, -11)
	track.Size = UDim2.new(0, 46, 0, 22)
	track.BackgroundColor3 = initState and THEME.Accent or THEME.SwitchOff
	track.Text = ""
	track.AutoButtonColor = false
	track.BorderSizePixel = 0
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Parent = track
	knob.Size = UDim2.new(0, 18, 0, 18)
	knob.Position = initState and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local isOn = initState and true or false
	local function setVisual(val, instant)
		isOn = val and true or false
		local targetBg = isOn and THEME.Accent or THEME.SwitchOff
		local targetPos = isOn and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
		if instant then
			track.BackgroundColor3 = targetBg
			knob.Position = targetPos
		else
			local info = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(track, info, { BackgroundColor3 = targetBg }):Play()
			TweenService:Create(knob, info, { Position = targetPos }):Play()
		end
	end

	local function trigger()
		setVisual(not isOn, false)
		if onToggle then
			onToggle(isOn)
		end
	end

	track.MouseButton1Click:Connect(trigger)
	row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local relX = input.Position.X - row.AbsolutePosition.X
			if relX >= (row.AbsoluteSize.X - 64) then
				trigger()
			end
		end
	end)

	return {
		Row = row,
		Label = lbl,
		SetState = function(val) setVisual(val, false) end,
	}
end

local function makeStudBox(parent, order, titlePrefix, minVal, maxVal, initVal, placeholderText)
	local box = Instance.new("Frame")
	box.Parent = parent
	box.LayoutOrder = order or 1
	box.BackgroundColor3 = THEME.RowBg
	box.Size = UDim2.new(1, 0, 0, 58)
	box.BorderSizePixel = 0
	addCorner(box, 8)

	local label = Instance.new("TextLabel")
	label.Parent = box
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 8, 0, 4)
	label.Size = UDim2.new(1, -16, 0, 20)
	label.Font = Enum.Font.GothamBold
	label.Text = string.format("%s: %d Studs (%d-%d)", titlePrefix, initVal, minVal, maxVal)
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left

	local input = Instance.new("TextBox")
	input.Parent = box
	input.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	input.Position = UDim2.new(1, -68, 0, 3)
	input.Size = UDim2.new(0, 60, 0, 22)
	input.Font = Enum.Font.GothamBold
	input.Text = tostring(initVal)
	input.PlaceholderText = placeholderText
	input.TextColor3 = THEME.Border
	input.TextSize = 11
	input.ClearTextOnFocus = true
	input.Visible = false
	addCorner(input, 6)

	local sliderBg = Instance.new("TextButton")
	sliderBg.Parent = box
	sliderBg.BackgroundColor3 = Color3.fromRGB(52, 60, 72)
	sliderBg.Position = UDim2.new(0, 8, 0, 30)
	sliderBg.Size = UDim2.new(1, -16, 0, 20)
	sliderBg.Text = ""
	sliderBg.AutoButtonColor = false
	sliderBg.BorderSizePixel = 0
	addCorner(sliderBg, 8)

	local ratio = (initVal - minVal) / (maxVal - minVal)
	local fill = Instance.new("Frame")
	fill.Parent = sliderBg
	fill.BackgroundColor3 = THEME.Accent
	fill.Size = UDim2.new(math.clamp(ratio, 0, 1), 0, 1, 0)
	fill.BorderSizePixel = 0
	addCorner(fill, 8)

	return {
		Box = box,
		Label = label,
		Input = input,
		SliderBg = sliderBg,
		Fill = fill,
	}
end

local function makeLabel(parent, text, order, sizeY)
	local lbl = Instance.new("TextLabel")
	lbl.Parent = parent
	lbl.LayoutOrder = order or 1
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.new(1, 0, 0, sizeY or 20)
	lbl.Font = Enum.Font.GothamSemibold
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 12
	return lbl
end

local function makeSliderRow(parent, order, fillColor, initRatio)
	local bg = Instance.new("TextButton")
	bg.Parent = parent
	bg.LayoutOrder = order or 1
	bg.BackgroundColor3 = Color3.fromRGB(52, 60, 72)
	bg.Size = UDim2.new(1, 0, 0, 20)
	bg.Text = ""
	bg.AutoButtonColor = false
	bg.BorderSizePixel = 0
	addCorner(bg, 8)

	local fill = Instance.new("Frame")
	fill.Parent = bg
	fill.BackgroundColor3 = fillColor or THEME.Accent
	fill.Size = UDim2.new(math.clamp(initRatio or 0, 0, 1), 0, 1, 0)
	fill.BorderSizePixel = 0
	addCorner(fill, 8)

	return bg, fill
end

local function enableDrag(handle, targetFrame, onMoved)
	local dragging = false
	local dragInput = nil
	local dragStart = Vector3.zero
	local startPos = targetFrame.Position
	local movedPastThreshold = false

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			movedPastThreshold = false
			dragStart = input.Position
			startPos = targetFrame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	handle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			if delta.Magnitude > 5 then
				movedPastThreshold = true
			end
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
			if onMoved then
				onMoved(targetFrame.Position)
			end
		end
	end)

	return function()
		return movedPastThreshold
	end
end

-- ==========================================
-- 1. ScreenGui & ปุ่มเปิดเมนู + แจ้งเตือนมุมบนขวา
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "G&B_CircleGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true

local okGui = pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not okGui then
	ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local ToggleButton = Instance.new("TextButton")
ToggleButton.Name = "ToggleButton"
ToggleButton.Parent = ScreenGui
ToggleButton.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
ToggleButton.Position = UDim2.new(0.04, 0, 0.24, 0)
ToggleButton.Size = UDim2.new(0, 86, 0, 32)
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.Text = "menu 🤑"
ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleButton.TextSize = 13
ToggleButton.BorderSizePixel = 0
ToggleButton.Visible = true

local AlertStack = Instance.new("Frame")
AlertStack.Name = "AlertStack"
AlertStack.Parent = ScreenGui
AlertStack.AnchorPoint = Vector2.new(1, 0)
AlertStack.Position = UDim2.new(1, -18, 0, 10)
AlertStack.Size = UDim2.new(0, 280, 0, 32)
AlertStack.BackgroundTransparency = 1

local alertLayout = Instance.new("UIListLayout")
alertLayout.Parent = AlertStack
alertLayout.SortOrder = Enum.SortOrder.LayoutOrder
alertLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
alertLayout.Padding = UDim.new(0, 2)

local RunnerAlertText = Instance.new("TextLabel")
RunnerAlertText.Name = "RunnerAlertText"
RunnerAlertText.Parent = AlertStack
RunnerAlertText.LayoutOrder = 1
RunnerAlertText.Size = UDim2.new(1, 0, 0, 24)
RunnerAlertText.BackgroundTransparency = 1
RunnerAlertText.Font = Enum.Font.GothamBold
RunnerAlertText.Text = "Runner behind⚠️:0"
RunnerAlertText.TextColor3 = Color3.fromRGB(255, 230, 90)
RunnerAlertText.TextStrokeTransparency = 0.2
RunnerAlertText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
RunnerAlertText.TextSize = 14
RunnerAlertText.TextXAlignment = Enum.TextXAlignment.Right
RunnerAlertText.Visible = false

-- ==========================================
-- 2. หน้าต่างหลัก
-- ==========================================
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Parent = ScreenGui
MainFrame.BackgroundColor3 = THEME.PanelBg
MainFrame.Position = UDim2.new(0.04, 96, 0.24, 0)
MainFrame.Size = UDim2.new(0, 490, 0, 280)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = false
MainFrame.Active = true
addCorner(MainFrame, 12)
addThemeStroke(MainFrame, 2)

local TitleBar = Instance.new("Frame")
TitleBar.Parent = MainFrame
TitleBar.BackgroundColor3 = THEME.HeaderBg
TitleBar.Size = UDim2.new(1, 0, 0, 36)
TitleBar.BorderSizePixel = 0
addCorner(TitleBar, 12)

local Title = Instance.new("TextLabel")
Title.Parent = TitleBar
Title.BackgroundTransparency = 1
Title.Position = UDim2.new(0, 12, 0, 0)
Title.Size = UDim2.new(1, -86, 1, 0)
Title.Font = Enum.Font.GothamBold
Title.Text = "G&B Advanced Menu"
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 15

local function makeHeaderBtn(text, offsetX, bgColor, textColor)
	local b = Instance.new("TextButton")
	b.Parent = TitleBar
	b.BackgroundColor3 = bgColor
	b.Position = UDim2.new(1, offsetX, 0, 5)
	b.Size = UDim2.new(0, 26, 0, 26)
	b.Font = Enum.Font.GothamBold
	b.Text = text
	b.TextColor3 = textColor or Color3.fromRGB(255, 255, 255)
	b.TextSize = 13
	b.BorderSizePixel = 0
	addCorner(b, 8)
	return b
end

local CloseBtn = makeHeaderBtn("❌", -32, THEME.HeaderBg, THEME.Danger)
local DetachTimerBtn = makeHeaderBtn("⏱️", -66, THEME.BtnBg, Color3.fromRGB(255, 255, 255))

CloseBtn.MouseButton1Click:Connect(function()
	if state.brightnessEnabled then
		state.brightnessEnabled = false
		restoreLighting()
	end
	safeDestroy(ScreenGui)
end)

-- ==========================================
-- 3. Sidebar & 4. Content Area
-- ==========================================
local SidebarContainer = Instance.new("ScrollingFrame")
SidebarContainer.Parent = MainFrame
SidebarContainer.BackgroundTransparency = 1
SidebarContainer.Position = UDim2.new(0, 8, 0, 44)
SidebarContainer.Size = UDim2.new(0, 130, 1, -52)
SidebarContainer.CanvasSize = UDim2.new(0, 0, 0, 0)
SidebarContainer.ScrollBarThickness = 3
SidebarContainer.BorderSizePixel = 0

local SidebarLayout = Instance.new("UIListLayout")
SidebarLayout.Parent = SidebarContainer
SidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
SidebarLayout.Padding = UDim.new(0, 6)

SidebarLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	SidebarContainer.CanvasSize = UDim2.new(0, 0, 0, SidebarLayout.AbsoluteContentSize.Y + 8)
end)

local ContentContainer = Instance.new("Frame")
ContentContainer.Parent = MainFrame
ContentContainer.BackgroundColor3 = THEME.ContentBg
ContentContainer.Position = UDim2.new(0, 146, 0, 44)
ContentContainer.Size = UDim2.new(1, -154, 1, -52)
ContentContainer.BorderSizePixel = 0
addCorner(ContentContainer, 10)

local pages = {}
local tabButtons = {}

local function createTabPage(name)
	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "Page"
	page.Parent = ContentContainer
	page.BackgroundTransparency = 1
	page.Size = UDim2.new(1, 0, 1, 0)
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.ScrollBarThickness = 3
	page.BorderSizePixel = 0
	page.Visible = false

	local layout = Instance.new("UIListLayout")
	layout.Parent = page
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 7)

	local pad = Instance.new("UIPadding")
	pad.Parent = page
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)

	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		page.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 20)
	end)

	pages[name] = page
	return page
end

local function switchTab(tabName)
	for name, page in pairs(pages) do
		page.Visible = (name == tabName)
	end
	for name, btn in pairs(tabButtons) do
		btn.BackgroundColor3 = (name == tabName) and THEME.Accent or THEME.BtnBg
	end
end

local tabList = {
	{ key = "PVP", label = "PVP", order = 1 },
	{ key = "Player", label = "Player", order = 2 },
	{ key = "Vision", label = "Vision", order = 3 },
	{ key = "Zombie", label = "Zombie", order = 4 },
	{ key = "Item", label = "Item", order = 5 },
}

for _, info in ipairs(tabList) do
	createTabPage(info.key)
	local btn = makeButton(SidebarContainer, info.label, info.order, THEME.BtnBg)
	tabButtons[info.key] = btn
	btn.MouseButton1Click:Connect(function()
		switchTab(info.key)
	end)
end

switchTab("PVP")

-- ==========================================
-- 5. เนื้อหาแต่ละหมวด
-- ==========================================
local refreshAllPlayerESP
local clearAllZombieHL
local scanZombies
local refreshZombieESP

-- หมวด 1: PVP
local pPVP = pages.PVP
local PVP_Switch, Green_Switch

PVP_Switch = makeSwitchRow(pPVP, "PVP Mode (Team ESP)", 1, false, function(on)
	state.pvpESP = on
	if on then
		state.greenESP = false
		if Green_Switch then Green_Switch.SetState(false) end
	end
	if refreshAllPlayerESP then refreshAllPlayerESP() end
end)
local TeamESPTransBtn = makeButton(pPVP, "Team ESP Transparency: 30%", 2, THEME.BtnBg)
Green_Switch = makeSwitchRow(pPVP, "Green ESP", 3, false, function(on)
	state.greenESP = on
	if on then
		state.pvpESP = false
		if PVP_Switch then PVP_Switch.SetState(false) end
	end
	if refreshAllPlayerESP then refreshAllPlayerESP() end
end)

-- หมวด 2: Player
local pPlayer = pages.Player
local SpeedSwitch = makeSwitchRow(pPlayer, "WalkSpeed Hack", 1, false, function(on)
	state.speedHackEnabled = on
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
	if hum then
		hum.WalkSpeed = on and state.walkSpeedValue or 16
	end
end)
local SpeedLabel = makeLabel(pPlayer, "WalkSpeed: 16 (Max: 35)", 2, 20)
local SpeedSliderBg, SpeedFill = makeSliderRow(pPlayer, 3, THEME.Accent, 0)

-- หมวด 3: Vision
local pVision = pages.Vision
local BrightnessSwitch = makeSwitchRow(pVision, "Fullbright", 1, false, function(on)
	state.brightnessEnabled = on
	applyFullbright()
end)
local BrightnessLevelBtn = makeButton(pVision, "Brightness Level: " .. state.brightnessLevel .. " / 4", 2, THEME.BtnBg)
local NoFogSwitch = makeSwitchRow(pVision, "No Fog", 3, false, function(on)
	state.noFogEnabled = on
	Lighting.FogEnd = on and 1000000 or 100000
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			child.Density = on and 0 or 0.3
		end
	end
end)

-- หมวด 4: Zombie
local pZombie = pages.Zombie
local ZombieMainSwitch = makeSwitchRow(pZombie, "Zombie ESP", 1, false, function(on)
	state.zombieESPEnabled = on
	if on then
		if scanZombies then scanZombies() end
	else
		if clearAllZombieHL then clearAllZombieHL() end
	end
end)

for _, cfg in ipairs(zombieTypeConfigs) do
	makeSwitchRow(pZombie, cfg.label, cfg.order, true, function(on)
		state.zombieKinds[cfg.kind] = on
		if refreshZombieESP then refreshZombieESP() end
	end)
end

local ZombieTransBtn = makeButton(pZombie, zombieTransSteps[state.zombieTransIndex].label, 98, THEME.BtnBg)
ZombieTransBtn.Font = Enum.Font.GothamBold

local ZombieDistBox = makeStudBox(
	pZombie,
	99,
	"Max Distance",
	MIN_STUDS,
	MAX_STUDS,
	state.maxZombieStuds,
	"30-1000"
)

local RunnerAlertSwitch = makeSwitchRow(pZombie, "Runner Alert", 100, false, function(on)
	state.runnerAlertEnabled = on
	if not on then
		RunnerAlertText.Visible = false
	end
end)

local RunnerStudBox = makeStudBox(
	pZombie,
	101,
	"Runner Alert",
	MIN_RUNNER_STUDS,
	MAX_RUNNER_STUDS,
	state.runnerAlertStuds,
	"35-60"
)

-- หมวด 5: Item
local pItem = pages.Item
local WarpBtn = makeButton(pItem, "✨ Get Warp Tool", 1, THEME.BtnBg)
WarpBtn.Font = Enum.Font.GothamBold
local CameraLockSwitch = makeSwitchRow(pItem, "Lock Camera", 2, false, function(on)
	state.cameraLocked = on
	if on then
		state.lockedCFrame = Camera.CFrame
		Camera.CameraType = Enum.CameraType.Scriptable
	else
		Camera.CameraType = Enum.CameraType.Custom
	end
end)

-- ==========================================
-- 6. Weapon Cooldown Window
-- ==========================================
local TimerWindow = Instance.new("Frame")
TimerWindow.Name = "TimerWindow"
TimerWindow.Parent = ScreenGui
TimerWindow.BackgroundColor3 = THEME.PanelBg
TimerWindow.Position = UDim2.new(0.5, 100, 0.3, 0)
TimerWindow.Size = UDim2.new(0, 180, 0, 100)
TimerWindow.BorderSizePixel = 0
TimerWindow.Visible = false
TimerWindow.Active = true
addCorner(TimerWindow, 10)
addThemeStroke(TimerWindow, 1.5)

local TimerTitle = Instance.new("Frame")
TimerTitle.Parent = TimerWindow
TimerTitle.BackgroundColor3 = THEME.HeaderBg
TimerTitle.Size = UDim2.new(1, 0, 0, 26)
TimerTitle.BorderSizePixel = 0
addCorner(TimerTitle, 10)

local TimerTitleText = Instance.new("TextLabel")
TimerTitleText.Parent = TimerTitle
TimerTitleText.BackgroundTransparency = 1
TimerTitleText.Position = UDim2.new(0, 6, 0, 0)
TimerTitleText.Size = UDim2.new(1, -28, 1, 0)
TimerTitleText.Font = Enum.Font.GothamBold
TimerTitleText.Text = "Weapon Cooldown"
TimerTitleText.TextColor3 = Color3.fromRGB(255, 255, 255)
TimerTitleText.TextSize = 11

local TimerClose = Instance.new("TextButton")
TimerClose.Parent = TimerTitle
TimerClose.BackgroundColor3 = THEME.HeaderBg
TimerClose.Position = UDim2.new(1, -22, 0, 3)
TimerClose.Size = UDim2.new(0, 20, 0, 20)
TimerClose.Font = Enum.Font.GothamBold
TimerClose.Text = "❌"
TimerClose.TextColor3 = THEME.Danger
TimerClose.TextSize = 10
TimerClose.BorderSizePixel = 0
addCorner(TimerClose, 6)

local TimerBody = Instance.new("Frame")
TimerBody.Parent = TimerWindow
TimerBody.BackgroundTransparency = 1
TimerBody.Position = UDim2.new(0, 0, 0, 28)
TimerBody.Size = UDim2.new(1, 0, 1, -28)

local timerPad = Instance.new("UIPadding")
timerPad.Parent = TimerBody
timerPad.PaddingTop = UDim.new(0, 6)
timerPad.PaddingLeft = UDim.new(0, 6)
timerPad.PaddingRight = UDim.new(0, 6)

local TimerDisplayBtn = Instance.new("TextButton")
TimerDisplayBtn.Parent = TimerBody
TimerDisplayBtn.BackgroundColor3 = THEME.Accent
TimerDisplayBtn.Size = UDim2.new(1, 0, 0, 50)
TimerDisplayBtn.Font = Enum.Font.GothamBold
TimerDisplayBtn.Text = "🔥 READY\n(Hand Mortar / Grenade)"
TimerDisplayBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TimerDisplayBtn.TextSize = 11
TimerDisplayBtn.BorderSizePixel = 0
TimerDisplayBtn.AutoButtonColor = false
addCorner(TimerDisplayBtn, 8)

TimerClose.MouseButton1Click:Connect(function() TimerWindow.Visible = false end)
DetachTimerBtn.MouseButton1Click:Connect(function() TimerWindow.Visible = not TimerWindow.Visible end)

local isCooldownRunning = false
local function startCooldownTimer(sec)
	if isCooldownRunning then return end
	isCooldownRunning = true
	local left = sec or 5.0
	TimerDisplayBtn.BackgroundColor3 = THEME.SwitchOff

	task.spawn(function()
		while left > 0 and ScreenGui.Parent do
			task.wait(0.1)
			left = math.max(0, left - 0.1)
			TimerDisplayBtn.Text = string.format("⏳ Cooldown: %.1fs", left)
		end
		isCooldownRunning = false
		if TimerDisplayBtn.Parent then
			TimerDisplayBtn.BackgroundColor3 = THEME.Accent
			TimerDisplayBtn.Text = "🔥 READY\n(Hand Mortar / Grenade)"
		end
	end)
end

local function holdingTargetWeapon()
	local char = LocalPlayer.Character
	if not char then return false end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			local n = child.Name:lower()
			if n:find("hand mortar") or n:find("grenade") or n:find("grenades") then
				return true
			end
		end
	end
	return false
end

local function hookButtonForCooldown(btn)
	if not (btn:IsA("TextButton") or btn:IsA("ImageButton")) then return end
	if btn:GetAttribute("CooldownHooked") then return end
	local n = btn.Name:lower()
	if n:find("action") or n:find("button") or n:find("shoot") or n:find("attack") or n:find("tool") or n:find("grenade") then
		btn:SetAttribute("CooldownHooked", true)
		btn.Activated:Connect(function()
			if not isCooldownRunning and holdingTargetWeapon() then
				startCooldownTimer(5.0)
			end
		end)
	end
end

task.spawn(function()
	local pGui = LocalPlayer:WaitForChild("PlayerGui", 10)
	if pGui then
		for _, obj in ipairs(pGui:GetDescendants()) do
			hookButtonForCooldown(obj)
		end
		pGui.DescendantAdded:Connect(function(obj)
			task.wait(0.15)
			hookButtonForCooldown(obj)
		end)
	end
	pcall(function()
		for _, obj in ipairs(game:GetService("CoreGui"):GetDescendants()) do
			hookButtonForCooldown(obj)
		end
	end)
end)

-- ==========================================
-- 7. ลากหน้าต่างทั้งหมด
-- ==========================================
local wasDragged = enableDrag(ToggleButton, ToggleButton, function(pos)
	MainFrame.Position = UDim2.new(pos.X.Scale, pos.X.Offset + 96, pos.Y.Scale, pos.Y.Offset)
end)

ToggleButton.MouseButton1Click:Connect(function()
	if not wasDragged() then
		MainFrame.Visible = not MainFrame.Visible
	end
end)

enableDrag(TitleBar, MainFrame)
enableDrag(TimerTitle, TimerWindow)

-- ==========================================
-- 8. Zombie ESP + Runner Alert (35-60)
-- ==========================================
local activeZombieESP = {}

local function getZombieContainer()
	local folder = Workspace:FindFirstChild("TestZombieESPContainer")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "TestZombieESPContainer"
		folder.Parent = Workspace
	end
	return folder
end

local function getAnchorPos(model)
	if not model then return nil end
	local part = model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("Torso")
		or model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Head")
		or model.PrimaryPart
	if part and part:IsA("BasePart") then
		return part.Position
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			return d.Position
		end
	end
	return nil
end

local function isZombieInStuds(model)
	local myPos = getAnchorPos(LocalPlayer.Character)
	if not myPos and Workspace.CurrentCamera then
		myPos = Workspace.CurrentCamera.CFrame.Position
	end
	if not myPos then return true end

	local zPos = getAnchorPos(model)
	if not zPos then return true end

	return (zPos - myPos).Magnitude <= state.maxZombieStuds
end

local function isPlayerOrDead(model)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and (model == p.Character or model:IsDescendantOf(p.Character)) then
			return true
		end
		if model.Name == p.Name then
			return true
		end
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return true
	end

	if model:GetAttribute("Dead") == true or model:GetAttribute("IsDead") == true then
		return true
	end

	local orig = model:FindFirstChild("Orig")
	if orig and orig:IsA("ObjectValue") and orig.Value then
		local oHum = orig.Value:FindFirstChildOfClass("Humanoid")
		if oHum and oHum.Health <= 0 then
			return true
		end
		if orig.Value:GetAttribute("Dead") == true or orig.Value:GetAttribute("IsDead") == true then
			return true
		end
	end

	return false
end

local function mapKindName(v)
	if type(v) ~= "string" then return nil end
	local s = v:match("^%s*(.-)%s*$")
	if not s then return nil end
	s = s:lower()

	if s:find("barrel") or s:find("bomber") then return "Barrel" end
	if s:find("fast") or s:find("viral") or s:find("runner") then return "Fast" end
	if s:find("igniter") then return "Igniter" end
	if s:find("sapper") or s:find("zapper") then return "Sapper" end
	if s:find("cuirassier") then return "Cuirassier" end
	if s:find("normal") or s:find("shambler") then return "Normal" end
	return nil
end

local function getZombieKind(model)
	if not model or not model:IsA("Model") or model.Name ~= "m_Zombie" then
		return nil
	end
	local espFolder = Workspace:FindFirstChild("TestZombieESPContainer")
	if espFolder and (model == espFolder or model:IsDescendantOf(espFolder)) then
		return nil
	end
	if isPlayerOrDead(model) then
		return nil
	end

	if model:GetAttribute("Outfit") == 1
		or model:FindFirstChild("BarrelRoot")
		or model:FindFirstChild("Barrel2")
		or model:FindFirstChild("Barrel3")
		or model:FindFirstChild("FuseFire")
	then
		return "Barrel"
	end

	for _, attr in ipairs({ "ZType", "Type", "ZombieType" }) do
		local mapped = mapKindName(model:GetAttribute(attr))
		if mapped then return mapped end
	end

	local orig = model:FindFirstChild("Orig")
	if orig and orig:IsA("ObjectValue") and orig.Value then
		local o = orig.Value
		if o:GetAttribute("Outfit") == 1 or o:FindFirstChild("Barrel2") or o:FindFirstChild("BarrelRoot") then
			return "Barrel"
		end
		local mapped = mapKindName(o:GetAttribute("ZType")) or mapKindName(o:GetAttribute("Type"))
		if mapped then return mapped end
	end

	if model:FindFirstChild("Ember") or model:FindFirstChild("Smolder") or model:FindFirstChild("Meshes/lantern2") then
		return "Igniter"
	elseif model:FindFirstChild("Blade") and model:FindFirstChild("FakeHead") and model:FindFirstChild("Neck") then
		return "Cuirassier"
	elseif model:FindFirstChild("Apron") or model:FindFirstChild("ConstructHit") or model:FindFirstChild("DASBICORNE") then
		return "Sapper"
	elseif model:FindFirstChild("Cough") and model:FindFirstChild("Eat") then
		return "Fast"
	end

	return "Normal"
end

local function isTargetBehindOrOutOfSight(targetPos, maxStuds)
	local cam = Workspace.CurrentCamera
	if not cam or not targetPos then return false end

	local myPos = getAnchorPos(LocalPlayer.Character) or cam.CFrame.Position
	if (targetPos - myPos).Magnitude > maxStuds then
		return false
	end

	local dir = (targetPos - cam.CFrame.Position).Unit
	if cam.CFrame.LookVector:Dot(dir) <= 0.35 then
		return true
	end

	local vp, onScreen = cam:WorldToViewportPoint(targetPos)
	if not onScreen then
		return true
	end

	local marginX = cam.ViewportSize.X * 0.14
	local marginY = cam.ViewportSize.Y * 0.14
	if vp.X < marginX or vp.X > (cam.ViewportSize.X - marginX) or vp.Y < marginY or vp.Y > (cam.ViewportSize.Y - marginY) then
		return true
	end

	return false
end

local function updateRunnerAlert()
	if not state.runnerAlertEnabled then
		RunnerAlertText.Visible = false
		return
	end

	local seen = {}
	local count = 0

	local function checkContainer(container)
		if not container then return end
		for _, obj in ipairs(container:GetDescendants()) do
			if obj:IsA("Model") and obj.Name == "m_Zombie" and not seen[obj] then
				seen[obj] = true
				if getZombieKind(obj) == "Fast" then
					local zPos = getAnchorPos(obj)
					if isTargetBehindOrOutOfSight(zPos, state.runnerAlertStuds) then
						count += 1
					end
				end
			end
		end
	end

	checkContainer(Workspace.CurrentCamera)
	checkContainer(Workspace)

	if count > 0 then
		RunnerAlertText.Text = "Runner behind⚠️:" .. tostring(count)
		RunnerAlertText.Visible = true
	else
		RunnerAlertText.Visible = false
	end
end

local function clearZombieHL(model)
	local rec = activeZombieESP[model]
	if not rec then return end
	for _, conn in ipairs(rec.conns) do
		pcall(function() conn:Disconnect() end)
	end
	safeDestroy(rec.hl)
	activeZombieESP[model] = nil
end

clearAllZombieHL = function()
	for model in pairs(activeZombieESP) do
		clearZombieHL(model)
	end
end

local function syncZombieHL(model)
	if not state.zombieESPEnabled or not model or not model.Parent then return end

	if not isZombieInStuds(model) then
		clearZombieHL(model)
		return
	end

	local kind = getZombieKind(model)
	if not kind or not state.zombieKinds[kind] then
		clearZombieHL(model)
		return
	end

	local color = zombieColors[kind] or zombieColors.Normal
	local trans = zombieTransSteps[state.zombieTransIndex].value
	local folder = getZombieContainer()
	local rec = activeZombieESP[model]

	if rec and rec.hl and rec.hl.Parent == folder then
		rec.hl.Name = "HL_" .. kind
		rec.hl.Adornee = model
		rec.hl.FillColor = color
		rec.hl.FillTransparency = trans
		rec.kind = kind
		return
	elseif rec then
		clearZombieHL(model)
	end

	local hl = Instance.new("Highlight")
	hl.Name = "HL_" .. kind
	hl.Adornee = model
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = color
	hl.FillTransparency = trans
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineTransparency = 0.25
	hl.Parent = folder

	local conns = {
		model.AttributeChanged:Connect(function()
			if state.zombieESPEnabled and model.Parent then
				syncZombieHL(model)
			end
		end),
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				clearZombieHL(model)
			end
		end),
	}

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		table.insert(conns, hum.Died:Connect(function()
			clearZombieHL(model)
		end))
	end

	activeZombieESP[model] = { hl = hl, kind = kind, conns = conns }
end

scanZombies = function()
	if not state.zombieESPEnabled then return end
	if Workspace.CurrentCamera then
		for _, obj in ipairs(Workspace.CurrentCamera:GetDescendants()) do
			if obj:IsA("Model") and obj.Name == "m_Zombie" then
				syncZombieHL(obj)
			end
		end
	end
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Model") and obj.Name == "m_Zombie" then
			syncZombieHL(obj)
		end
	end
end

refreshZombieESP = function()
	if not state.zombieESPEnabled then
		clearAllZombieHL()
		return
	end
	local trans = zombieTransSteps[state.zombieTransIndex].value
	for model, rec in pairs(activeZombieESP) do
		if not model.Parent or not state.zombieKinds[rec.kind] or isPlayerOrDead(model) or not isZombieInStuds(model) then
			clearZombieHL(model)
		elseif rec.hl and rec.hl.Parent then
			rec.hl.FillColor = zombieColors[rec.kind] or zombieColors.Normal
			rec.hl.FillTransparency = trans
		end
	end
	scanZombies()
end

local function bindStudBox(ui, minVal, maxVal, prefix, getter, setter, onChanged)
	local sliding = false
	local lastTap = 0

	local function applyValue(rawVal, updateInput)
		local num = tonumber(rawVal)
		if not num then return end
		local clamped = math.clamp(math.floor(num + 0.5), minVal, maxVal)
		setter(clamped)
		local pct = (clamped - minVal) / (maxVal - minVal)
		ui.Fill.Size = UDim2.new(math.clamp(pct, 0, 1), 0, 1, 0)
		ui.Label.Text = string.format("%s: %d Studs (%d-%d)", prefix, clamped, minVal, maxVal)
		if updateInput then
			ui.Input.Text = tostring(clamped)
		end
		if onChanged then
			onChanged()
		end
	end

	local function updateFromInput(input)
		pcall(function()
			local w = ui.SliderBg.AbsoluteSize.X
			if w <= 0 then return end
			local pct = math.clamp((input.Position.X - ui.SliderBg.AbsolutePosition.X) / w, 0, 1)
			applyValue(minVal + (maxVal - minVal) * pct, true)
		end)
	end

	local function handleDoubleTap()
		local now = os.clock()
		if (now - lastTap) <= 0.35 then
			lastTap = 0
			sliding = false
			ui.Input.Text = tostring(getter())
			ui.Input.Visible = true
			ui.Input:CaptureFocus()
			return true
		end
		lastTap = now
		return false
	end

	ui.SliderBg.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if handleDoubleTap() then return end
			sliding = true
			updateFromInput(input)
		end
	end)

	ui.Label.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			handleDoubleTap()
		end
	end)

	ui.Input.FocusLost:Connect(function()
		applyValue(ui.Input.Text, false)
		ui.Input.Visible = false
	end)

	return {
		isSliding = function() return sliding end,
		stopSlide = function() sliding = false end,
		updateFromInput = updateFromInput,
	}
end

local zombieStudCtrl = bindStudBox(
	ZombieDistBox,
	MIN_STUDS,
	MAX_STUDS,
	"Max Distance",
	function() return state.maxZombieStuds end,
	function(v) state.maxZombieStuds = v end,
	function() if state.zombieESPEnabled then refreshZombieESP() end end
)

local runnerStudCtrl = bindStudBox(
	RunnerStudBox,
	MIN_RUNNER_STUDS,
	MAX_RUNNER_STUDS,
	"Runner Alert",
	function() return state.runnerAlertStuds end,
	function(v) state.runnerAlertStuds = v end,
	function() if state.runnerAlertEnabled then updateRunnerAlert() end end
)

ZombieTransBtn.MouseButton1Click:Connect(function()
	state.zombieTransIndex = (state.zombieTransIndex % #zombieTransSteps) + 1
	ZombieTransBtn.Text = zombieTransSteps[state.zombieTransIndex].label
	if state.zombieESPEnabled then
		refreshZombieESP()
	end
end)

Workspace.DescendantAdded:Connect(function(desc)
	if not state.zombieESPEnabled then return end
	if desc:IsA("Model") and desc.Name == "m_Zombie" then
		task.wait(0.25)
		syncZombieHL(desc)
	elseif desc.Parent and desc.Parent:IsA("Model") and desc.Parent.Name == "m_Zombie" then
		task.wait(0.25)
		syncZombieHL(desc.Parent)
	end
end)

task.spawn(function()
	while ScreenGui.Parent do
		task.wait(0.2)
		if state.zombieESPEnabled then
			for model in pairs(activeZombieESP) do
				if not model.Parent or isPlayerOrDead(model) or not isZombieInStuds(model) then
					clearZombieHL(model)
				end
			end
			scanZombies()
		end
		updateRunnerAlert()
	end
end)

-- ==========================================
-- 9. Player ESP, Player, Vision, Item
-- ==========================================
local teamColors = {
	["French Empire"] = Color3.fromRGB(80, 160, 255),
	["United Kingdom"] = Color3.fromRGB(220, 50, 50),
}

local function healthGradientColor(pct)
	if pct >= 50 then
		return Color3.new((100 - pct) / 50, 1, 0)
	end
	return Color3.new(1, pct / 50, 0)
end

local function clearPlayerESP(char)
	if not char then return end
	safeDestroy(char:FindFirstChild("TeamESP"))
	safeDestroy(char:FindFirstChild("GreenHighlight"))
end

local function applyPlayerESP(plr, char)
	if not char then return end
	if plr == LocalPlayer then
		clearPlayerESP(char)
		return
	end

	clearPlayerESP(char)
	local hum = char:WaitForChild("Humanoid", 5)
	if not hum then return end

	if state.pvpESP then
		local baseColor = plr.Team and teamColors[plr.Team.Name]
		if baseColor then
			local hl = Instance.new("Highlight")
			hl.Name = "TeamESP"
			hl.Adornee = char
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.FillTransparency = teamTransSteps[state.teamTransIndex].value
			hl.OutlineTransparency = 0
			hl.OutlineColor = Color3.new(1, 1, 1)
			hl.Parent = char

			local function refreshColor()
				if state.pvpESP and hum.MaxHealth > 0 then
					local dmg = math.clamp((hum.MaxHealth - hum.Health) / hum.MaxHealth, 0, 1)
					hl.FillColor = baseColor:Lerp(Color3.new(0, 0, 0), dmg)
				end
			end
			refreshColor()
			hum.HealthChanged:Connect(refreshColor)
		end
	elseif state.greenESP then
		local hl = Instance.new("Highlight")
		hl.Name = "GreenHighlight"
		hl.Adornee = char
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.3
		hl.OutlineTransparency = 0
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.Parent = char

		local function refreshColor()
			if state.greenESP and hum.MaxHealth > 0 then
				local pct = math.clamp(math.floor((hum.Health / hum.MaxHealth) * 100), 0, 100)
				hl.FillColor = healthGradientColor(pct)
			end
		end
		refreshColor()
		hum.HealthChanged:Connect(refreshColor)
	end
end

refreshAllPlayerESP = function()
	if LocalPlayer.Character then
		clearPlayerESP(LocalPlayer.Character)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			applyPlayerESP(plr, plr.Character)
		end
	end
end

local function watchPlayer(plr)
	if plr == LocalPlayer then
		plr.CharacterAdded:Connect(function(c) clearPlayerESP(c) end)
		return
	end
	plr.CharacterAdded:Connect(function(c)
		task.wait(0.6)
		applyPlayerESP(plr, c)
	end)
	plr:GetPropertyChangedSignal("Team"):Connect(function()
		if plr.Character then
			applyPlayerESP(plr, plr.Character)
		end
	end)
end

for _, plr in ipairs(Players:GetPlayers()) do
	watchPlayer(plr)
	if plr ~= LocalPlayer and plr.Character then
		applyPlayerESP(plr, plr.Character)
	end
end
Players.PlayerAdded:Connect(watchPlayer)

TeamESPTransBtn.MouseButton1Click:Connect(function()
	state.teamTransIndex = (state.teamTransIndex % #teamTransSteps) + 1
	TeamESPTransBtn.Text = teamTransSteps[state.teamTransIndex].label
	if state.pvpESP or state.greenESP then
		refreshAllPlayerESP()
	end
end)

BrightnessLevelBtn.MouseButton1Click:Connect(function()
	state.brightnessLevel = (state.brightnessLevel % 4) + 1
	BrightnessLevelBtn.Text = "Brightness Level: " .. state.brightnessLevel .. " / 4"
	if state.brightnessEnabled then
		applyFullbright()
	end
end)

WarpBtn.MouseButton1Click:Connect(function()
	pcall(function()
		local inPack = LocalPlayer.Backpack:FindFirstChild("warp")
		local inChar = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("warp")
		if not inPack and not inChar then
			local tool = Instance.new("Tool")
			tool.Name = "warp"
			tool.RequiresHandle = false
			tool.Parent = LocalPlayer.Backpack

			tool.Activated:Connect(function()
				local char = LocalPlayer.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local mouse = LocalPlayer:GetMouse()
				if root and mouse and mouse.Hit then
					root.CFrame = mouse.Hit + Vector3.new(0, 3, 0)
				end
			end)
		end
	end)
end)

local function applySliderValue(input, bg, fill, mode)
	pcall(function()
		local w = bg.AbsoluteSize.X
		if w <= 0 then return end
		local pct = math.clamp((input.Position.X - bg.AbsolutePosition.X) / w, 0, 1)
		fill.Size = UDim2.new(pct, 0, 1, 0)

		if mode == "speed" then
			state.walkSpeedValue = math.floor(16 + (35 - 16) * pct)
			SpeedLabel.Text = "WalkSpeed: " .. state.walkSpeedValue .. " (Max: 35)"
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
			if state.speedHackEnabled and hum then
				hum.WalkSpeed = state.walkSpeedValue
			end
		end
	end)
end

local slidingSpeed = false

SpeedSliderBg.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		slidingSpeed = true
		applySliderValue(input, SpeedSliderBg, SpeedFill, "speed")
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		slidingSpeed = false
		zombieStudCtrl.stopSlide()
		runnerStudCtrl.stopSlide()
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		if slidingSpeed then
			applySliderValue(input, SpeedSliderBg, SpeedFill, "speed")
		elseif zombieStudCtrl.isSliding() then
			zombieStudCtrl.updateFromInput(input)
		elseif runnerStudCtrl.isSliding() then
			runnerStudCtrl.updateFromInput(input)
		end
	end
end)

RunService.RenderStepped:Connect(function()
	if state.brightnessEnabled then
		applyFullbright()
	end

	if state.cameraLocked then
		Camera.CameraType = Enum.CameraType.Scriptable
		Camera.CFrame = state.lockedCFrame
	end

	if state.speedHackEnabled then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
		if hum and hum.WalkSpeed ~= state.walkSpeedValue then
			hum.WalkSpeed = state.walkSpeedValue
		end
	end
end)
