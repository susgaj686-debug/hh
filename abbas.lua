local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local player = Players.LocalPlayer or Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
local playerGui = player:WaitForChild("PlayerGui")

-- إعدادات الحالة والقيم المطلوبة
local flyEnabled = false
local flySpeed = 50
local flyMin, flyMax, flyStep = 10, 150, 10

local noclipEnabled = false
local walkSpeedValue = 20
local walkMin, walkMax, walkStep = 20, 100, 5

local jumpValue = 20
local jumpMin, jumpMax, jumpStep = 1, 200, 10

local attachment, linearVelocity, alignOrientation
local savedCanCollide = {}
local runtimeConnections = {}

local function getCharacterParts()
	local character = player.Character
	if not character then return nil, nil, nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end

local function clearFlyPhysics()
	if linearVelocity then
		pcall(function() linearVelocity:Destroy() end)
		linearVelocity = nil
	end
	if alignOrientation then
		pcall(function() alignOrientation:Destroy() end)
		alignOrientation = nil
	end
	if attachment then
		pcall(function() attachment:Destroy() end)
		attachment = nil
	end
end

local function applyMovementStats()
	local _, _, humanoid = getCharacterParts()
	if not humanoid then return end
	walkSpeedValue = math.clamp(walkSpeedValue, walkMin, walkMax)
	jumpValue = math.clamp(jumpValue, jumpMin, jumpMax)
	humanoid.WalkSpeed = walkSpeedValue
	humanoid.UseJumpPower = true
	humanoid.JumpPower = jumpValue
end

local function setFly(state)
	local _, root, humanoid = getCharacterParts()
	if not root or not humanoid then
		flyEnabled = false
		return
	end
	flyEnabled = state
	clearFlyPhysics()

	if flyEnabled then
		humanoid.PlatformStand = true
		attachment = Instance.new("Attachment")
		attachment.Parent = root

		linearVelocity = Instance.new("LinearVelocity")
		linearVelocity.Attachment0 = attachment
		linearVelocity.MaxForce = math.huge
		linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		linearVelocity.VectorVelocity = Vector3.zero
		linearVelocity.Parent = root

		alignOrientation = Instance.new("AlignOrientation")
		alignOrientation.Attachment0 = attachment
		alignOrientation.MaxTorque = math.huge
		alignOrientation.Responsiveness = 25
		alignOrientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
		alignOrientation.CFrame = root.CFrame
		alignOrientation.Parent = root
	else
		humanoid.PlatformStand = false
		applyMovementStats()
	end
end

local function restoreCollisions()
	for part, canCollide in pairs(savedCanCollide) do
		if part and part.Parent and part:IsA("BasePart") then
			part.CanCollide = canCollide
		end
	end
	table.clear(savedCanCollide)
end

local function setNoclip(state)
	noclipEnabled = state
	if not noclipEnabled then
		restoreCollisions()
	end
end

-- إزالة أي واجهة سابقة بنفس الاسم
local oldGui = playerGui:FindFirstChild("KingAbbasHub")
if oldGui then
	oldGui:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "KingAbbasHub"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- =========================
-- واجهة التحميل (الملك عباس)
-- =========================
local loadingFrame = Instance.new("Frame")
loadingFrame.Name = "LoadingFrame"
loadingFrame.Size = UDim2.new(0, 290, 0, 155)
loadingFrame.Position = UDim2.new(0.5, -145, 0.5, -77)
loadingFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
loadingFrame.BorderSizePixel = 0
loadingFrame.Active = true
loadingFrame.Draggable = true
loadingFrame.Parent = screenGui

local loadCorner = Instance.new("UICorner")
loadCorner.CornerRadius = UDim.new(0, 14)
loadCorner.Parent = loadingFrame

local loadStroke = Instance.new("UIStroke")
loadStroke.Color = Color3.fromRGB(212, 175, 55)
loadStroke.Thickness = 2
loadStroke.Parent = loadingFrame

local loadTitle = Instance.new("TextLabel")
loadTitle.Size = UDim2.new(1, -24, 0, 36)
loadTitle.Position = UDim2.new(0, 12, 0, 12)
loadTitle.BackgroundTransparency = 1
loadTitle.Text = "👑 الملك عباس"
loadTitle.TextColor3 = Color3.fromRGB(255, 215, 90)
loadTitle.Font = Enum.Font.GothamBlack
loadTitle.TextSize = 20
loadTitle.Parent = loadingFrame

local loadSubTitle = Instance.new("TextLabel")
loadSubTitle.Size = UDim2.new(1, -24, 0, 22)
loadSubTitle.Position = UDim2.new(0, 12, 0, 48)
loadSubTitle.BackgroundTransparency = 1
loadSubTitle.Text = "جاري تحميل السكريبت..."
loadSubTitle.TextColor3 = Color3.fromRGB(220, 220, 232)
loadSubTitle.Font = Enum.Font.GothamBold
loadSubTitle.TextSize = 13
loadSubTitle.Parent = loadingFrame

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -36, 0, 20)
barBg.Position = UDim2.new(0, 18, 0, 78)
barBg.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
barBg.BorderSizePixel = 0
barBg.Parent = loadingFrame

local barBgCorner = Instance.new("UICorner")
barBgCorner.CornerRadius = UDim.new(1, 0)
barBgCorner.Parent = barBg

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0.1, 0, 1, 0)
barFill.Position = UDim2.new(0, 0, 0, 0)
barFill.BackgroundColor3 = Color3.fromRGB(212, 175, 55)
barFill.BorderSizePixel = 0
barFill.Parent = barBg

local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = barFill

local percentLabel = Instance.new("TextLabel")
percentLabel.Size = UDim2.new(1, -24, 0, 26)
percentLabel.Position = UDim2.new(0, 12, 0, 108)
percentLabel.BackgroundTransparency = 1
percentLabel.Text = "10%"
percentLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
percentLabel.Font = Enum.Font.GothamBlack
percentLabel.TextSize = 16
percentLabel.Parent = loadingFrame

local skipBtn = Instance.new("TextButton")
skipBtn.Name = "SkipLoadingBtn"
skipBtn.Size = UDim2.new(0, 175, 0, 38)
skipBtn.Position = UDim2.new(1, -190, 1, -54)
skipBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 34)
skipBtn.TextColor3 = Color3.fromRGB(255, 215, 90)
skipBtn.Font = Enum.Font.GothamBold
skipBtn.TextSize = 13
skipBtn.Text = "تخطي واجهة التحميل"
skipBtn.Parent = screenGui

local skipCorner = Instance.new("UICorner")
skipCorner.CornerRadius = UDim.new(0, 10)
skipCorner.Parent = skipBtn

local skipStroke = Instance.new("UIStroke")
skipStroke.Color = Color3.fromRGB(212, 175, 55)
skipStroke.Thickness = 1.5
skipStroke.Parent = skipBtn

-- =========================
-- واجهة التشغيل الرئيسية
-- =========================
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 250, 0, 275)
mainFrame.Position = UDim2.new(0, 20, 0.5, -137)
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Visible = false
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(212, 175, 55)
mainStroke.Thickness = 1.5
mainStroke.Parent = mainFrame

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -48, 0, 32)
titleLabel.Position = UDim2.new(0, 10, 0, 4)
titleLabel.BackgroundTransparency = 1
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "King Abbas"
titleLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextSize = 18
titleLabel.Parent = mainFrame

local minimizeBtn = Instance.new("TextButton")
minimizeBtn.Size = UDim2.new(0, 28, 0, 28)
minimizeBtn.Position = UDim2.new(1, -36, 0, 6)
minimizeBtn.BackgroundColor3 = Color3.fromRGB(42, 42, 56)
minimizeBtn.TextColor3 = Color3.fromRGB(255, 215, 90)
minimizeBtn.Font = Enum.Font.GothamBlack
minimizeBtn.TextSize = 18
minimizeBtn.Text = "-"
minimizeBtn.Parent = mainFrame

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 8)
minCorner.Parent = minimizeBtn

local crownBubble = Instance.new("TextButton")
crownBubble.Size = UDim2.new(0, 52, 0, 52)
crownBubble.Position = UDim2.new(0.5, -26, 0, 18)
crownBubble.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
crownBubble.TextColor3 = Color3.fromRGB(255, 215, 90)
crownBubble.Font = Enum.Font.GothamBlack
crownBubble.TextSize = 24
crownBubble.Text = "👑"
crownBubble.Visible = false
crownBubble.Active = true
crownBubble.Draggable = true
crownBubble.Parent = screenGui

local crownCorner = Instance.new("UICorner")
crownCorner.CornerRadius = UDim.new(1, 0)
crownCorner.Parent = crownBubble

local crownStroke = Instance.new("UIStroke")
crownStroke.Color = Color3.fromRGB(212, 175, 55)
crownStroke.Thickness = 2
crownStroke.Parent = crownBubble

local function setMinimized(minimized)
	mainFrame.Visible = not minimized
	crownBubble.Visible = minimized
end

minimizeBtn.MouseButton1Click:Connect(function()
	setMinimized(true)
end)

crownBubble.MouseButton1Click:Connect(function()
	setMinimized(false)
end)

local function makeRowContainer(yPos)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -20, 0, 44)
	row.Position = UDim2.new(0, 10, 0, yPos)
	row.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
	row.BorderSizePixel = 0
	row.Parent = mainFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = row
	return row
end

local function makeMiniBtn(parent, text, xPos, w)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, w, 0, 28)
	btn.Position = UDim2.new(0, xPos, 0.5, -14)
	btn.BackgroundColor3 = Color3.fromRGB(52, 52, 68)
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.Text = text
	btn.Parent = parent

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = btn
	return btn
end

-- 1) صف الطيران + سرعة الطيران
local flyRow = makeRowContainer(42)
local flyToggle = Instance.new("TextButton")
flyToggle.Size = UDim2.new(0, 108, 0, 30)
flyToggle.Position = UDim2.new(0, 6, 0.5, -15)
flyToggle.BackgroundColor3 = Color3.fromRGB(60, 40, 45)
flyToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
flyToggle.Font = Enum.Font.GothamBold
flyToggle.TextSize = 12
flyToggle.Text = "Fly: OFF"
flyToggle.Parent = flyRow

local ftCorner = Instance.new("UICorner")
ftCorner.CornerRadius = UDim.new(0, 6)
ftCorner.Parent = flyToggle

local flyMinus = makeMiniBtn(flyRow, "-", 120, 26)
local flyValLabel = Instance.new("TextLabel")
flyValLabel.Size = UDim2.new(0, 44, 0, 28)
flyValLabel.Position = UDim2.new(0, 149, 0.5, -14)
flyValLabel.BackgroundTransparency = 1
flyValLabel.TextColor3 = Color3.fromRGB(220, 220, 235)
flyValLabel.Font = Enum.Font.GothamBold
flyValLabel.TextSize = 12
flyValLabel.Text = tostring(flySpeed)
flyValLabel.Parent = flyRow

local flyPlus = makeMiniBtn(flyRow, "+", 196, 26)

-- 2) صف اختراق الجدران (Noclip ON / OFF)
local noclipRow = makeRowContainer(94)
local noclipLabel = Instance.new("TextLabel")
noclipLabel.Size = UDim2.new(0, 115, 1, 0)
noclipLabel.Position = UDim2.new(0, 10, 0, 0)
noclipLabel.BackgroundTransparency = 1
noclipLabel.TextXAlignment = Enum.TextXAlignment.Left
noclipLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
noclipLabel.Font = Enum.Font.GothamBold
noclipLabel.TextSize = 13
noclipLabel.Text = "Noclip"
noclipLabel.Parent = noclipRow

local noclipToggle = Instance.new("TextButton")
noclipToggle.Size = UDim2.new(0, 92, 0, 30)
noclipToggle.Position = UDim2.new(1, -100, 0.5, -15)
noclipToggle.BackgroundColor3 = Color3.fromRGB(60, 40, 45)
noclipToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
noclipToggle.Font = Enum.Font.GothamBold
noclipToggle.TextSize = 12
noclipToggle.Text = "OFF"
noclipToggle.Parent = noclipRow

local ncCorner = Instance.new("UICorner")
ncCorner.CornerRadius = UDim.new(0, 6)
ncCorner.Parent = noclipToggle

-- 3) صف السرعة (20 إلى 100)
local speedRow = makeRowContainer(146)
local speedLabel = Instance.new("TextLabel")
speedLabel.Size = UDim2.new(0, 138, 1, 0)
speedLabel.Position = UDim2.new(0, 10, 0, 0)
speedLabel.BackgroundTransparency = 1
speedLabel.TextXAlignment = Enum.TextXAlignment.Left
speedLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
speedLabel.Font = Enum.Font.GothamBold
speedLabel.TextSize = 11
speedLabel.Text = "Speed: " .. tostring(walkSpeedValue) .. " (20-100)"
speedLabel.Parent = speedRow

local speedMinus = makeMiniBtn(speedRow, "-", 155, 30)
local speedPlus = makeMiniBtn(speedRow, "+", 192, 30)

-- 4) صف القفز (1 إلى 200)
local jumpRow = makeRowContainer(198)
local jumpLabel = Instance.new("TextLabel")
jumpLabel.Size = UDim2.new(0, 138, 1, 0)
jumpLabel.Position = UDim2.new(0, 10, 0, 0)
jumpLabel.BackgroundTransparency = 1
jumpLabel.TextXAlignment = Enum.TextXAlignment.Left
jumpLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
jumpLabel.Font = Enum.Font.GothamBold
jumpLabel.TextSize = 11
jumpLabel.Text = "Jump: " .. tostring(jumpValue) .. " (1-200)"
jumpLabel.Parent = jumpRow

local jumpMinus = makeMiniBtn(jumpRow, "-", 155, 30)
local jumpPlus = makeMiniBtn(jumpRow, "+", 192, 30)

local function refreshUI()
	flyToggle.Text = flyEnabled and "Fly: ON" or "Fly: OFF"
	flyToggle.BackgroundColor3 = flyEnabled and Color3.fromRGB(35, 130, 75) or Color3.fromRGB(60, 40, 45)
	flyValLabel.Text = tostring(flySpeed)

	noclipToggle.Text = noclipEnabled and "ON" or "OFF"
	noclipToggle.BackgroundColor3 = noclipEnabled and Color3.fromRGB(35, 130, 75) or Color3.fromRGB(60, 40, 45)

	speedLabel.Text = "Speed: " .. tostring(walkSpeedValue) .. " (20-100)"
	jumpLabel.Text = "Jump: " .. tostring(jumpValue) .. " (1-200)"
end

flyToggle.MouseButton1Click:Connect(function()
	setFly(not flyEnabled)
	refreshUI()
end)

flyMinus.MouseButton1Click:Connect(function()
	flySpeed = math.clamp(flySpeed - flyStep, flyMin, flyMax)
	refreshUI()
end)

flyPlus.MouseButton1Click:Connect(function()
	flySpeed = math.clamp(flySpeed + flyStep, flyMin, flyMax)
	refreshUI()
end)

noclipToggle.MouseButton1Click:Connect(function()
	setNoclip(not noclipEnabled)
	refreshUI()
end)

speedMinus.MouseButton1Click:Connect(function()
	walkSpeedValue = math.clamp(walkSpeedValue - walkStep, walkMin, walkMax)
	applyMovementStats()
	refreshUI()
end)

speedPlus.MouseButton1Click:Connect(function()
	walkSpeedValue = math.clamp(walkSpeedValue + walkStep, walkMin, walkMax)
	applyMovementStats()
	refreshUI()
end)

jumpMinus.MouseButton1Click:Connect(function()
	jumpValue = math.clamp(jumpValue - jumpStep, jumpMin, jumpMax)
	applyMovementStats()
	refreshUI()
end)

jumpPlus.MouseButton1Click:Connect(function()
	jumpValue = math.clamp(jumpValue + jumpStep, jumpMin, jumpMax)
	applyMovementStats()
	refreshUI()
end)

table.insert(runtimeConnections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.F then
		setFly(not flyEnabled)
		refreshUI()
	elseif input.KeyCode == Enum.KeyCode.RightShift and crownBubble.Visible == false then
		mainFrame.Visible = not mainFrame.Visible
	end
end))

table.insert(runtimeConnections, player.CharacterAdded:Connect(function()
	task.wait(0.25)
	clearFlyPhysics()
	flyEnabled = false
	table.clear(savedCanCollide)
	applyMovementStats()
	refreshUI()
end))

table.insert(runtimeConnections, RunService.Stepped:Connect(function()
	local character = player.Character
	if noclipEnabled and character then
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") then
				if savedCanCollide[part] == nil then
					savedCanCollide[part] = part.CanCollide
				end
				part.CanCollide = false
			end
		end
	end
end))

table.insert(runtimeConnections, RunService.RenderStepped:Connect(function()
	if not flyEnabled then return end
	local _, root, humanoid = getCharacterParts()
	if not root or not humanoid or not linearVelocity or not alignOrientation then return end

	local camera = workspace.CurrentCamera
	local moveDir = humanoid.MoveDirection
	local velocity = Vector3.zero

	if moveDir.Magnitude > 0 then
		velocity = moveDir.Unit * flySpeed
	end

	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		velocity += Vector3.new(0, flySpeed * 0.75, 0)
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		velocity -= Vector3.new(0, flySpeed * 0.75, 0)
	end

	linearVelocity.VectorVelocity = velocity
	if camera then
		alignOrientation.CFrame = CFrame.lookAt(root.Position, root.Position + camera.CFrame.LookVector)
	end
end))

screenGui.Destroying:Connect(function()
	setFly(false)
	setNoclip(false)
	for _, conn in ipairs(runtimeConnections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(runtimeConnections)
end)

if player.Character then
	applyMovementStats()
end
refreshUI()

-- تشغيل تسلسل التحميل (10 ثوانٍ: 10, 20, 30, 40, 50, 60, 70, 80, 100)
local loadingFinished = false
local function openMainInterface()
	if loadingFinished then return end
	loadingFinished = true
	if loadingFrame and loadingFrame.Parent then
		loadingFrame:Destroy()
	end
	if skipBtn and skipBtn.Parent then
		skipBtn:Destroy()
	end
	mainFrame.Visible = true
end

skipBtn.MouseButton1Click:Connect(function()
	openMainInterface()
end)

task.spawn(function()
	local steps = {10, 20, 30, 40, 50, 60, 70, 80, 100}
	local stepDelay = 10 / #steps
	for _, value in ipairs(steps) do
		if loadingFinished then break end
		percentLabel.Text = tostring(value) .. "%"
		barFill.Size = UDim2.new(value / 100, 0, 1, 0)
		task.wait(stepDelay)
	end
	openMainInterface()
end)
