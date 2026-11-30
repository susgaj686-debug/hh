-- خدمات روبلوكس الأساسية
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local player = Players.LocalPlayer or Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
local playerGui = player:WaitForChild("PlayerGui")

-- إعدادات الطيران والاختراق والحركة والسكن
local flyEnabled = false
local flySpeed = 50
local flyMin, flyMax, flyStep = 10, 150, 10
local verticalSpeedFactor = 0.75

local holdingUp = false
local holdingDown = false

local noclipEnabled = false
local walkSpeedValue = 20
local walkMin, walkMax, walkStep = 20, 100, 5

local jumpValue = 20
local jumpMin, jumpMax, jumpStep = 1, 200, 10

local autoTargetUsername = "rrwx"
local originalDescription = nil
local lastAppliedUserId = nil
local isApplyingSkin = false
local morphRequestToken = 0

local attachment, linearVelocity, alignOrientation
local savedCanCollide = {}
local runtimeConnections = {}
local starParticles = {}

local function getCharacterParts()
	local character = player.Character
	if not character then return nil, nil, nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end

local function clearFlyPhysics()
	holdingUp = false
	holdingDown = false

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

local function captureOriginalDescription(humanoid)
	if not humanoid or originalDescription then return end
	pcall(function()
		originalDescription = humanoid:GetAppliedDescription()
	end)
end

-- تحويل سكن اللاعب المحلي تلقائيًا إلى سكن اليوزر المطلوب
local function applySkinByUsername(targetName, forceReload)
	local cleanName = string.gsub(tostring(targetName or ""), "%s+", "")
	if cleanName == "" then return end

	local _, _, humanoid = getCharacterParts()
	if not humanoid then return end

	captureOriginalDescription(humanoid)
	morphRequestToken += 1
	local currentToken = morphRequestToken
	isApplyingSkin = true

	task.spawn(function()
		local okUser, userId = pcall(function()
			return Players:GetUserIdFromNameAsync(cleanName)
		end)

		if currentToken ~= morphRequestToken then
			isApplyingSkin = false
			return
		end

		if okUser and userId and (forceReload or lastAppliedUserId ~= userId) then
			local okDesc, desc = pcall(function()
				return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
			end)

			local _, _, currentHumanoid = getCharacterParts()
			if currentToken == morphRequestToken and okDesc and desc and currentHumanoid then
				pcall(function()
					currentHumanoid:ApplyDescription(desc)
					lastAppliedUserId = userId
					applyMovementStats()
				end)
			end
		end

		if currentToken == morphRequestToken then
			isApplyingSkin = false
		end
	end)
end

local function restoreOriginalSkin()
	morphRequestToken += 1
	lastAppliedUserId = nil
	local _, _, humanoid = getCharacterParts()
	if humanoid and originalDescription then
		pcall(function()
			humanoid:ApplyDescription(originalDescription)
			applyMovementStats()
		end)
	end
end

local function findMatchedPlayer(queryText)
	local clean = string.lower(string.gsub(tostring(queryText or ""), "%s+", ""))
	if clean == "" then return nil end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local uname = string.lower(plr.Name)
			local dname = string.lower(plr.DisplayName)
			if uname == clean or dname == clean then
				return plr
			end
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local uname = string.lower(plr.Name)
			local dname = string.lower(plr.DisplayName)
			if string.find(uname, clean, 1, true) or string.find(dname, clean, 1, true) then
				return plr
			end
		end
	end

	return nil
end

local function copyTextToClipboard(textValue)
	local clean = tostring(textValue or "")
	if clean == "" then return false end
	local copied = false
	pcall(function()
		if type(setclipboard) == "function" then
			setclipboard(clean)
			copied = true
		elseif type(toclipboard) == "function" then
			toclipboard(clean)
			copied = true
		end
	end)
	return copied
end

local function teleportToPlayer(targetPlr)
	if not targetPlr or not targetPlr.Character then return false end
	local targetRoot = targetPlr.Character:FindFirstChild("HumanoidRootPart")
	local _, myRoot = getCharacterParts()
	if not targetRoot or not myRoot then return false end

	pcall(function()
		myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3)
	end)
	return true
end

local function setFly(state)
	local _, root, humanoid = getCharacterParts()
	if not root or not humanoid then
		flyEnabled = false
		holdingUp = false
		holdingDown = false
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
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- ==============================================
-- واجهة التحميل الأفقية (تملأ الشاشة بالكامل)
-- ==============================================
local loadingFullScreen = Instance.new("Frame")
loadingFullScreen.Name = "FullScreenLoading"
loadingFullScreen.Size = UDim2.new(1, 0, 1, 0)
loadingFullScreen.Position = UDim2.new(0, 0, 0, 0)
loadingFullScreen.BackgroundColor3 = Color3.fromRGB(14, 14, 20)
loadingFullScreen.BackgroundTransparency = 0
loadingFullScreen.BorderSizePixel = 0
loadingFullScreen.ZIndex = 20
loadingFullScreen.Parent = screenGui

local centerCard = Instance.new("Frame")
centerCard.Size = UDim2.new(0.68, 0, 0, 190)
centerCard.Position = UDim2.new(0.16, 0, 0.5, -95)
centerCard.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
centerCard.BorderSizePixel = 0
centerCard.ZIndex = 21
centerCard.Parent = loadingFullScreen

local centerCardCorner = Instance.new("UICorner")
centerCardCorner.CornerRadius = UDim.new(0, 16)
centerCardCorner.Parent = centerCard

local centerCardStroke = Instance.new("UIStroke")
centerCardStroke.Color = Color3.fromRGB(212, 175, 55)
centerCardStroke.Thickness = 2
centerCardStroke.Parent = centerCard

local loadTitle = Instance.new("TextLabel")
loadTitle.Size = UDim2.new(1, -30, 0, 42)
loadTitle.Position = UDim2.new(0, 15, 0, 16)
loadTitle.BackgroundTransparency = 1
loadTitle.Text = "👑 الملك عباس"
loadTitle.TextColor3 = Color3.fromRGB(255, 215, 90)
loadTitle.Font = Enum.Font.GothamBlack
loadTitle.TextSize = 24
loadTitle.ZIndex = 22
loadTitle.Parent = centerCard

local loadSubTitle = Instance.new("TextLabel")
loadSubTitle.Size = UDim2.new(1, -30, 0, 26)
loadSubTitle.Position = UDim2.new(0, 15, 0, 60)
loadSubTitle.BackgroundTransparency = 1
loadSubTitle.Text = "جاري تحميل السكريبت..."
loadSubTitle.TextColor3 = Color3.fromRGB(225, 225, 238)
loadSubTitle.Font = Enum.Font.GothamBold
loadSubTitle.TextSize = 15
loadSubTitle.ZIndex = 22
loadSubTitle.Parent = centerCard

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -48, 0, 22)
barBg.Position = UDim2.new(0, 24, 0, 98)
barBg.BackgroundColor3 = Color3.fromRGB(38, 38, 52)
barBg.BorderSizePixel = 0
barBg.ZIndex = 22
barBg.Parent = centerCard

local barBgCorner = Instance.new("UICorner")
barBgCorner.CornerRadius = UDim.new(1, 0)
barBgCorner.Parent = barBg

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0.1, 0, 1, 0)
barFill.Position = UDim2.new(0, 0, 0, 0)
barFill.BackgroundColor3 = Color3.fromRGB(212, 175, 55)
barFill.BorderSizePixel = 0
barFill.ZIndex = 23
barFill.Parent = barBg

local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = barFill

local percentLabel = Instance.new("TextLabel")
percentLabel.Size = UDim2.new(1, -30, 0, 32)
percentLabel.Position = UDim2.new(0, 15, 0, 134)
percentLabel.BackgroundTransparency = 1
percentLabel.Text = "10%"
percentLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
percentLabel.Font = Enum.Font.GothamBlack
percentLabel.TextSize = 18
percentLabel.ZIndex = 22
percentLabel.Parent = centerCard

local skipBtn = Instance.new("TextButton")
skipBtn.Name = "SkipLoadingBtn"
skipBtn.Size = UDim2.new(0, 150, 0, 44)
skipBtn.Position = UDim2.new(1, -170, 1, -64)
skipBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
skipBtn.TextColor3 = Color3.fromRGB(255, 215, 90)
skipBtn.Font = Enum.Font.GothamBold
skipBtn.TextSize = 14
skipBtn.Text = "تخطي"
skipBtn.ZIndex = 25
skipBtn.Parent = loadingFullScreen

local skipCorner = Instance.new("UICorner")
skipCorner.CornerRadius = UDim.new(0, 10)
skipCorner.Parent = skipBtn

local skipStroke = Instance.new("UIStroke")
skipStroke.Color = Color3.fromRGB(212, 175, 55)
skipStroke.Thickness = 1.5
skipStroke.Parent = skipBtn

-- ==============================================
-- الواجهة الرئيسية الأفقية متوسطة الحجم
-- ==============================================
local finalMainSize = UDim2.new(0, 500, 0, 184)
local finalMainPos = UDim2.new(0.5, -250, 0.5, -92)

local mainFrame = Instance.new("Frame")
mainFrame.Name = "HorizontalMainFrame"
mainFrame.Size = UDim2.new(0, 440, 0, 150)
mainFrame.Position = UDim2.new(0.5, -220, 0.5, -55)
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

local starsLayer = Instance.new("Frame")
starsLayer.Name = "DriftingStarsLayer"
starsLayer.Size = UDim2.new(1, 0, 1, 0)
starsLayer.Position = UDim2.new(0, 0, 0, 0)
starsLayer.BackgroundTransparency = 1
starsLayer.ClipsDescendants = true
starsLayer.ZIndex = 1
starsLayer.Parent = mainFrame

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -54, 0, 30)
titleLabel.Position = UDim2.new(0, 12, 0, 4)
titleLabel.BackgroundTransparency = 1
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "King Abbas"
titleLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextSize = 17
titleLabel.ZIndex = 3
titleLabel.Parent = mainFrame

local minimizeBtn = Instance.new("TextButton")
minimizeBtn.Size = UDim2.new(0, 28, 0, 26)
minimizeBtn.Position = UDim2.new(1, -38, 0, 6)
minimizeBtn.BackgroundColor3 = Color3.fromRGB(42, 42, 56)
minimizeBtn.TextColor3 = Color3.fromRGB(255, 215, 90)
minimizeBtn.Font = Enum.Font.GothamBlack
minimizeBtn.TextSize = 16
minimizeBtn.Text = "-"
minimizeBtn.ZIndex = 3
minimizeBtn.Parent = mainFrame

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 7)
minCorner.Parent = minimizeBtn

local crownBubble = Instance.new("TextButton")
crownBubble.Size = UDim2.new(0, 50, 0, 50)
crownBubble.Position = UDim2.new(0.5, -25, 0, 18)
crownBubble.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
crownBubble.TextColor3 = Color3.fromRGB(255, 215, 90)
crownBubble.Font = Enum.Font.GothamBlack
crownBubble.TextSize = 22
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

local serverUsersPopup = Instance.new("Frame")
serverUsersPopup.Name = "ServerUsersPopup"
serverUsersPopup.Size = UDim2.new(0, 210, 0, 152)
serverUsersPopup.Position = UDim2.new(0, 270, 0, 156)
serverUsersPopup.BackgroundColor3 = Color3.fromRGB(18, 18, 25)
serverUsersPopup.BorderSizePixel = 0
serverUsersPopup.Visible = false
serverUsersPopup.ZIndex = 12
serverUsersPopup.Parent = mainFrame

local popupCorner = Instance.new("UICorner")
popupCorner.CornerRadius = UDim.new(0, 8)
popupCorner.Parent = serverUsersPopup

local popupStroke = Instance.new("UIStroke")
popupStroke.Color = Color3.fromRGB(212, 175, 55)
popupStroke.Thickness = 1.5
popupStroke.Parent = serverUsersPopup

local popupTitle = Instance.new("TextLabel")
popupTitle.Size = UDim2.new(1, -12, 0, 22)
popupTitle.Position = UDim2.new(0, 6, 0, 2)
popupTitle.BackgroundTransparency = 1
popupTitle.TextColor3 = Color3.fromRGB(255, 215, 90)
popupTitle.Font = Enum.Font.GothamBold
popupTitle.TextSize = 10
popupTitle.Text = "يوزرات اللاعبين في السيرفر"
popupTitle.ZIndex = 13
popupTitle.Parent = serverUsersPopup

local usersScroll = Instance.new("ScrollingFrame")
usersScroll.Size = UDim2.new(1, -10, 1, -28)
usersScroll.Position = UDim2.new(0, 5, 0, 25)
usersScroll.BackgroundTransparency = 1
usersScroll.ScrollBarThickness = 3
usersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
usersScroll.ZIndex = 13
usersScroll.Parent = serverUsersPopup

local usersListLayout = Instance.new("UIListLayout")
usersListLayout.Padding = UDim.new(0, 4)
usersListLayout.SortOrder = Enum.SortOrder.LayoutOrder
usersListLayout.Parent = usersScroll

local function setMinimized(minimized)
	mainFrame.Visible = not minimized
	crownBubble.Visible = minimized
	if minimized then
		serverUsersPopup.Visible = false
	end
end

minimizeBtn.MouseButton1Click:Connect(function()
	setMinimized(true)
end)

crownBubble.MouseButton1Click:Connect(function()
	setMinimized(false)
end)

local leftPane = Instance.new("Frame")
leftPane.Size = UDim2.new(0, 242, 0, 136)
leftPane.Position = UDim2.new(0, 10, 0, 38)
leftPane.BackgroundColor3 = Color3.fromRGB(28, 28, 37)
leftPane.BackgroundTransparency = 0.12
leftPane.BorderSizePixel = 0
leftPane.ZIndex = 2
leftPane.Parent = mainFrame

local leftCorner = Instance.new("UICorner")
leftCorner.CornerRadius = UDim.new(0, 8)
leftCorner.Parent = leftPane

local rightPane = Instance.new("Frame")
rightPane.Size = UDim2.new(0, 230, 0, 136)
rightPane.Position = UDim2.new(0, 260, 0, 38)
rightPane.BackgroundColor3 = Color3.fromRGB(28, 28, 37)
rightPane.BackgroundTransparency = 0.12
rightPane.BorderSizePixel = 0
rightPane.ZIndex = 2
rightPane.Parent = mainFrame

local rightCorner = Instance.new("UICorner")
rightCorner.CornerRadius = UDim.new(0, 8)
rightCorner.Parent = rightPane

local function makeSmallBtn(parent, text, xPos, yPos, w, h)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, w, 0, h)
	btn.Position = UDim2.new(0, xPos, 0, yPos)
	btn.BackgroundColor3 = Color3.fromRGB(50, 50, 66)
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.Text = text
	btn.ZIndex = 3
	btn.Parent = parent

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = btn
	return btn
end

-- صف 1 يسار: Fly + Up + Down + سرعة الطيران
local flyToggle = makeSmallBtn(leftPane, "Fly: OFF", 6, 8, 62, 28)
local flyUpBtn = makeSmallBtn(leftPane, "Up", 72, 8, 32, 28)
local flyDownBtn = makeSmallBtn(leftPane, "Down", 107, 8, 38, 28)
local flyMinus = makeSmallBtn(leftPane, "-", 148, 8, 22, 28)

local flyValLabel = Instance.new("TextLabel")
flyValLabel.Size = UDim2.new(0, 44, 0, 28)
flyValLabel.Position = UDim2.new(0, 172, 0, 8)
flyValLabel.BackgroundTransparency = 1
flyValLabel.TextColor3 = Color3.fromRGB(225, 225, 240)
flyValLabel.Font = Enum.Font.GothamBold
flyValLabel.TextSize = 11
flyValLabel.Text = tostring(flySpeed)
flyValLabel.ZIndex = 3
flyValLabel.Parent = leftPane

local flyPlus = makeSmallBtn(leftPane, "+", 217, 8, 20, 28)

-- صف 2 يسار: Noclip + السرعة
local noclipToggle = makeSmallBtn(leftPane, "Noclip: OFF", 6, 42, 76, 28)
local speedLabel = Instance.new("TextLabel")
speedLabel.Size = UDim2.new(0, 96, 0, 28)
speedLabel.Position = UDim2.new(0, 86, 0, 42)
speedLabel.BackgroundTransparency = 1
speedLabel.TextXAlignment = Enum.TextXAlignment.Left
speedLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
speedLabel.Font = Enum.Font.GothamBold
speedLabel.TextSize = 10
speedLabel.Text = "Spd: " .. tostring(walkSpeedValue) .. " (20-100)"
speedLabel.ZIndex = 3
speedLabel.Parent = leftPane

local speedMinus = makeSmallBtn(leftPane, "-", 184, 42, 24, 28)
local speedPlus = makeSmallBtn(leftPane, "+", 212, 42, 24, 28)

-- صف 3 يسار: القفز
local jumpLabel = Instance.new("TextLabel")
jumpLabel.Size = UDim2.new(0, 172, 0, 28)
jumpLabel.Position = UDim2.new(0, 10, 0, 76)
jumpLabel.BackgroundTransparency = 1
jumpLabel.TextXAlignment = Enum.TextXAlignment.Left
jumpLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
jumpLabel.Font = Enum.Font.GothamBold
jumpLabel.TextSize = 11
jumpLabel.Text = "Jump: " .. tostring(jumpValue) .. " (1-200)"
jumpLabel.ZIndex = 3
jumpLabel.Parent = leftPane

local jumpMinus = makeSmallBtn(leftPane, "-", 184, 76, 24, 28)
local jumpPlus = makeSmallBtn(leftPane, "+", 212, 76, 24, 28)

-- صف 1 يمين: تغيير السكن التلقائي عبر اليوزر (افتراضيًا rrwx) + إرجاع الأصلي
local skinInput = Instance.new("TextBox")
skinInput.Size = UDim2.new(0, 156, 0, 30)
skinInput.Position = UDim2.new(0, 8, 0, 8)
skinInput.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
skinInput.TextColor3 = Color3.fromRGB(255, 215, 90)
skinInput.PlaceholderText = "يوزر مثل rrwx"
skinInput.PlaceholderColor3 = Color3.fromRGB(140, 140, 160)
skinInput.Text = autoTargetUsername
skinInput.ClearTextOnFocus = false
skinInput.Font = Enum.Font.GothamBold
skinInput.TextSize = 11
skinInput.ZIndex = 3
skinInput.Parent = rightPane

local skinInputCorner = Instance.new("UICorner")
skinInputCorner.CornerRadius = UDim.new(0, 6)
skinInputCorner.Parent = skinInput

local resetSkinBtn = makeSmallBtn(rightPane, "أصلي", 168, 8, 54, 30)

-- صف 2 يمين: إدخال اليوزر + زر سهم صغير لأسفل لعرض يوزرات اللاعبين في السيرفر
local tpInput = Instance.new("TextBox")
tpInput.Size = UDim2.new(0, 180, 0, 26)
tpInput.Position = UDim2.new(0, 8, 0, 43)
tpInput.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
tpInput.TextColor3 = Color3.fromRGB(240, 240, 250)
tpInput.PlaceholderText = "ضع اليوزر لأخذ سكنيه..."
tpInput.PlaceholderColor3 = Color3.fromRGB(140, 140, 160)
tpInput.Text = ""
tpInput.ClearTextOnFocus = false
tpInput.Font = Enum.Font.GothamBold
tpInput.TextSize = 11
tpInput.ZIndex = 3
tpInput.Parent = rightPane

local tpInputCorner = Instance.new("UICorner")
tpInputCorner.CornerRadius = UDim.new(0, 6)
tpInputCorner.Parent = tpInput

local openUsersArrowBtn = makeSmallBtn(rightPane, "▼", 192, 43, 30, 26)
openUsersArrowBtn.BackgroundColor3 = Color3.fromRGB(85, 65, 20)
openUsersArrowBtn.TextColor3 = Color3.fromRGB(255, 220, 105)

-- ملاحظة صغيرة بجانب السهم: اضغط هنا لنسخ السكن
local copySkinHintLabel = Instance.new("TextLabel")
copySkinHintLabel.Size = UDim2.new(0, 214, 0, 14)
copySkinHintLabel.Position = UDim2.new(0, 8, 0, 70)
copySkinHintLabel.BackgroundTransparency = 1
copySkinHintLabel.TextXAlignment = Enum.TextXAlignment.Right
copySkinHintLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
copySkinHintLabel.Font = Enum.Font.GothamBold
copySkinHintLabel.TextSize = 9
copySkinHintLabel.Text = "اضغط هنا لنسخ السكن ▼"
copySkinHintLabel.ZIndex = 3
copySkinHintLabel.Parent = rightPane

local copyNameBtn = makeSmallBtn(rightPane, "نسخ", 8, 88, 102, 34)
local tpGoBtn = makeSmallBtn(rightPane, "انتقال", 118, 88, 104, 34)

-- النجوم المتطايرة داخل الواجهة
local rng = Random.new()
for i = 1, 16 do
	local star = Instance.new("Frame")
	local sz = rng:NextInteger(2, 4)
	star.Size = UDim2.new(0, sz, 0, sz)
	star.Position = UDim2.new(rng:NextNumber(0.03, 0.96), 0, rng:NextNumber(0.05, 0.92), 0)
	star.BackgroundColor3 = (i % 3 == 0) and Color3.fromRGB(255, 225, 120) or Color3.fromRGB(220, 225, 255)
	star.BackgroundTransparency = rng:NextNumber(0.35, 0.7)
	star.BorderSizePixel = 0
	star.ZIndex = 1
	star.Parent = starsLayer

	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = star

	table.insert(starParticles, {
		frame = star,
		vx = rng:NextNumber(-10, 10),
		vy = rng:NextNumber(-8, -2),
		phase = rng:NextNumber(0, math.pi * 2)
	})
end

local function refreshUI()
	flyToggle.Text = flyEnabled and "Fly: ON" or "Fly: OFF"
	flyToggle.BackgroundColor3 = flyEnabled and Color3.fromRGB(35, 130, 75) or Color3.fromRGB(60, 40, 45)
	flyValLabel.Text = tostring(flySpeed)

	flyUpBtn.BackgroundColor3 = holdingUp and Color3.fromRGB(95, 75, 25) or Color3.fromRGB(50, 50, 66)
	flyDownBtn.BackgroundColor3 = holdingDown and Color3.fromRGB(95, 75, 25) or Color3.fromRGB(50, 50, 66)

	noclipToggle.Text = noclipEnabled and "Noclip: ON" or "Noclip: OFF"
	noclipToggle.BackgroundColor3 = noclipEnabled and Color3.fromRGB(35, 130, 75) or Color3.fromRGB(60, 40, 45)

	speedLabel.Text = "Spd: " .. tostring(walkSpeedValue) .. " (20-100)"
	jumpLabel.Text = "Jump: " .. tostring(jumpValue) .. " (1-200)"
end

local function takeUserSkinAndSync(rawQuery, shouldCopy)
	local clean = string.gsub(tostring(rawQuery or ""), "%s+", "")
	if clean == "" then return false, false end

	local matched = findMatchedPlayer(clean)
	local resolvedName = matched and matched.Name or clean

	tpInput.Text = resolvedName
	skinInput.Text = resolvedName

	applySkinByUsername(resolvedName, true)

	local copied = false
	if shouldCopy then
		copied = copyTextToClipboard(resolvedName)
	end

	return true, copied
end

-- بناء قائمة يوزرات اللاعبين الموجودين في السيرفر حاليًا
local function rebuildServerUsersList()
	for _, child in ipairs(usersScroll:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	local count = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			count += 1
			local userItemBtn = Instance.new("TextButton")
			userItemBtn.Size = UDim2.new(1, -4, 0, 26)
			userItemBtn.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
			userItemBtn.TextColor3 = Color3.fromRGB(255, 225, 125)
			userItemBtn.Font = Enum.Font.GothamBold
			userItemBtn.TextSize = 11
			userItemBtn.Text = plr.Name
			userItemBtn.ZIndex = 14
			userItemBtn.Parent = usersScroll

			local itemCorner = Instance.new("UICorner")
			itemCorner.CornerRadius = UDim.new(0, 6)
			itemCorner.Parent = userItemBtn

			userItemBtn.MouseButton1Click:Connect(function()
				takeUserSkinAndSync(plr.Name, true)
				serverUsersPopup.Visible = false
			end)
		end
	end

	if count == 0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -4, 0, 26)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.TextColor3 = Color3.fromRGB(170, 170, 185)
		emptyLbl.Font = Enum.Font.GothamBold
		emptyLbl.TextSize = 10
		emptyLbl.Text = "لا يوجد لاعبون آخرون"
		emptyLbl.ZIndex = 14
		emptyLbl.Parent = usersScroll
		count = 1
	end

	usersScroll.CanvasSize = UDim2.new(0, 0, 0, count * 30)
end

openUsersArrowBtn.MouseButton1Click:Connect(function()
	if not serverUsersPopup.Visible then
		rebuildServerUsersList()
		serverUsersPopup.Visible = true
	else
		serverUsersPopup.Visible = false
	end
end)

copyNameBtn.MouseButton1Click:Connect(function()
	local okUse, okCopy = takeUserSkinAndSync(tpInput.Text, true)
	if okUse then
		copyNameBtn.Text = okCopy and "نُسخ وتحول!" or "تحول السكن!"
	else
		copyNameBtn.Text = "ضع اليوزر"
	end
	task.delay(1, function()
		if copyNameBtn and copyNameBtn.Parent then
			copyNameBtn.Text = "نسخ"
		end
	end)
end)

tpInput:GetPropertyChangedSignal("Text"):Connect(function()
	local typed = string.gsub(tpInput.Text, "%s+", "")
	if #typed >= 3 then
		takeUserSkinAndSync(typed, false)
	end
end)

tpInput.FocusLost:Connect(function()
	local typed = string.gsub(tpInput.Text, "%s+", "")
	if typed ~= "" then
		takeUserSkinAndSync(typed, false)
	end
end)

tpGoBtn.MouseButton1Click:Connect(function()
	local matched = findMatchedPlayer(tpInput.Text)
	if matched and teleportToPlayer(matched) then
		tpInput.Text = matched.Name
		skinInput.Text = matched.Name
		applySkinByUsername(matched.Name, true)
		tpGoBtn.Text = "تم!"
		task.delay(1, function()
			if tpGoBtn and tpGoBtn.Parent then
				tpGoBtn.Text = "انتقال"
			end
		end)
	else
		tpGoBtn.Text = "تعذّر"
		task.delay(1, function()
			if tpGoBtn and tpGoBtn.Parent then
				tpGoBtn.Text = "انتقال"
			end
		end)
	end
end)

skinInput:GetPropertyChangedSignal("Text"):Connect(function()
	local typed = string.gsub(skinInput.Text, "%s+", "")
	if string.lower(typed) == string.lower(autoTargetUsername) or #typed >= 3 then
		applySkinByUsername(typed, false)
	end
end)

skinInput.FocusLost:Connect(function()
	local typed = string.gsub(skinInput.Text, "%s+", "")
	if typed ~= "" then
		applySkinByUsername(typed, true)
	end
end)

resetSkinBtn.MouseButton1Click:Connect(function()
	skinInput.Text = ""
	tpInput.Text = ""
	restoreOriginalSkin()
end)

flyUpBtn.MouseButton1Down:Connect(function()
	if not flyEnabled then setFly(true) end
	holdingUp = true
	holdingDown = false
	refreshUI()
end)

flyUpBtn.MouseButton1Up:Connect(function()
	holdingUp = false
	refreshUI()
end)

flyUpBtn.MouseLeave:Connect(function()
	if holdingUp then
		holdingUp = false
		refreshUI()
	end
end)

flyDownBtn.MouseButton1Down:Connect(function()
	if not flyEnabled then setFly(true) end
	holdingDown = true
	holdingUp = false
	refreshUI()
end)

flyDownBtn.MouseButton1Up:Connect(function()
	holdingDown = false
	refreshUI()
end)

flyDownBtn.MouseLeave:Connect(function()
	if holdingDown then
		holdingDown = false
		refreshUI()
	end
end)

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

table.insert(runtimeConnections, player.CharacterAdded:Connect(function(newChar)
	task.wait(0.3)
	clearFlyPhysics()
	flyEnabled = false
	lastAppliedUserId = nil
	table.clear(savedCanCollide)

	local hum = newChar:FindFirstChildOfClass("Humanoid")
	if hum then
		originalDescription = nil
		captureOriginalDescription(hum)
	end

	applyMovementStats()
	refreshUI()

	local tpTyped = string.gsub(tpInput.Text, "%s+", "")
	local skinTyped = string.gsub(skinInput.Text, "%s+", "")
	local activeName = tpTyped ~= "" and tpTyped or skinTyped
	if activeName ~= "" then
		applySkinByUsername(activeName, true)
	end
end))

table.insert(runtimeConnections, Players.PlayerAdded:Connect(function()
	if serverUsersPopup.Visible then
		rebuildServerUsersList()
	end
end))

table.insert(runtimeConnections, Players.PlayerRemoving:Connect(function()
	if serverUsersPopup.Visible then
		rebuildServerUsersList()
	end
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

table.insert(runtimeConnections, RunService.RenderStepped:Connect(function(dt)
	if mainFrame.Visible then
		local maxW = math.max(10, mainFrame.AbsoluteSize.X)
		local maxH = math.max(10, mainFrame.AbsoluteSize.Y)
		for _, s in ipairs(starParticles) do
			local f = s.frame
			if f and f.Parent then
				s.phase += dt * 2.2
				local nx = f.Position.X.Offset + s.vx * dt
				local ny = f.Position.Y.Offset + s.vy * dt
				if nx < 4 then nx = maxW - 6 elseif nx > maxW - 4 then nx = 6 end
				if ny < 4 then ny = maxH - 6 elseif ny > maxH - 4 then ny = 6 end
				f.Position = UDim2.new(0, nx, 0, ny)
				f.BackgroundTransparency = 0.35 + (math.sin(s.phase) + 1) * 0.25
			end
		end
	end

	if not flyEnabled then return end
	local _, root, humanoid = getCharacterParts()
	if not root or not humanoid or not linearVelocity or not alignOrientation then return end

	local camera = workspace.CurrentCamera
	local moveDir = humanoid.MoveDirection
	local velocity = Vector3.zero

	if moveDir.Magnitude > 0 then
		velocity = Vector3.new(moveDir.Unit.X * flySpeed, 0, moveDir.Unit.Z * flySpeed)
	end

	local upPressed = holdingUp or UserInputService:IsKeyDown(Enum.KeyCode.Space)
	local downPressed = holdingDown or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)

	if upPressed then
		velocity += Vector3.new(0, flySpeed * verticalSpeedFactor, 0)
	elseif downPressed then
		velocity -= Vector3.new(0, flySpeed * verticalSpeedFactor, 0)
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
	local hum = player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		captureOriginalDescription(hum)
	end
	applyMovementStats()
end
refreshUI()

-- انتقال ناعم بعد شاشة التحميل
local loadingFinished = false
local function openMainInterface()
	if loadingFinished then return end
	loadingFinished = true

	local fadeInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local popInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	mainFrame.Size = UDim2.new(0, 440, 0, 150)
	mainFrame.Position = UDim2.new(0.5, -220, 0.5, -55)
	mainFrame.Visible = true

	local openTween = TweenService:Create(mainFrame, popInfo, {
		Size = finalMainSize,
		Position = finalMainPos
	})
	openTween:Play()

	if loadingFullScreen and loadingFullScreen.Parent then
		for _, obj in ipairs(loadingFullScreen:GetDescendants()) do
			if obj:IsA("TextLabel") or obj:IsA("TextButton") then
				TweenService:Create(obj, fadeInfo, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			elseif obj:IsA("Frame") then
				TweenService:Create(obj, fadeInfo, { BackgroundTransparency = 1 }):Play()
			elseif obj:IsA("UIStroke") then
				TweenService:Create(obj, fadeInfo, { Transparency = 1 }):Play()
			end
		end

		local screenFade = TweenService:Create(loadingFullScreen, fadeInfo, { BackgroundTransparency = 1 })
		screenFade:Play()
		screenFade.Completed:Connect(function()
			if loadingFullScreen and loadingFullScreen.Parent then
				loadingFullScreen:Destroy()
			end
		end)
	end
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
		TweenService:Create(barFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(value / 100, 0, 1, 0)
		}):Play()
		task.wait(stepDelay)
	end
	openMainInterface()
end)
