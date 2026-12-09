-- Replace only the old concourse components. Roads and platforms are separate
-- parts in the same station model, including edits made directly in Studio.
local function findHall()
	for _, candidate in workspace:GetDescendants() do
		if candidate.Name == "Administration" and candidate.Parent.Name == "MetropolisBusStation" then
			return candidate
		end
	end
	return nil
end
local hall = findHall()
while not hall do
	workspace.DescendantAdded:Wait()
	hall = findHall()
end
local station = hall.Parent
local oldParts = {
	ConcourseFloor = true,
	GlazedWall = true,
	Mullion = true,
	Transom = true,
	WaveRoof = true,
	PlantedRoofStrip = true,
	TrussChord = true,
	TrussWeb = true,
	ForkedColumn = true,
	WaitingBench = true,
	BenchFoot = true,
}
-- On a first live sync Rojo can insert the managed station alongside the
-- imported one. Keep the imported walkways and use only the new hall there.
for _, imported in workspace:GetDescendants() do
	if
		imported ~= station
		and imported.Name == station.Name
		and imported:GetFullName() == station:GetFullName()
		and imported:FindFirstChild("WaveRoof")
		and imported:FindFirstChild("ConcourseFloor")
	then
		for _, part in imported:GetChildren() do
			if part:IsA("BasePart") and oldParts[part.Name] then
				part:Destroy()
			end
		end
		hall.Parent = imported
		station:Destroy()
		break
	end
end

local players = game:GetService("Players")
local server = game:GetService("ServerScriptService"):FindFirstChild("Server")
local services = server and server:FindFirstChild("Services")
local runModule = services and services:FindFirstChild("RunService")
local runs = if runModule then require(runModule) else nil
local progress = {}
players.PlayerRemoving:Connect(function(player)
	progress[player] = nil
end)

local function feedback(player, message)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local old = gui:FindFirstChild("AdministrationNotice")
	if old then
		old:Destroy()
	end
	local notice = Instance.new("ScreenGui")
	notice.Name = "AdministrationNotice"
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 0.85)
	label.Size = UDim2.new(0.8, 0, 0, 54)
	label.BackgroundColor3 = Color3.fromRGB(22, 47, 64)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 18
	label.TextWrapped = true
	label.Text = message
	label.Parent = notice
	notice.Parent = gui
	game:GetService("Debris"):AddItem(notice, 6)
end

local prompts = { "Attendance", "Screening", "Dispatch" }
local instructions = {
	"Hãy chấm công tại quầy điểm danh ở tầng 1.",
	"Mời lên tầng 2 kiểm tra sức khỏe và nồng độ cồn.",
	"Mời lên tầng 3 nhận hồ sơ tại quầy điều độ.",
}
for step, name in prompts do
	local prompt = hall:FindFirstChild(name, true)
	if not prompt then
		continue
	end
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			not root
			or not humanoid
			or humanoid.Health <= 0
			or (root.Position - prompt.Parent.Position).Magnitude > prompt.MaxActivationDistance + 1
		then
			return
		end
		local core = runs and runs:getCore()
		local phase = core and core:getRoundPhase(player.UserId)
		if runs and not phase then
			return feedback(player, "Ca làm việc đang được tải.")
		end
		if phase and phase ~= "Lobby" then
			return feedback(player, "Bạn đang trong ca làm việc.")
		end
		local nextStep = progress[player] or 1
		if nextStep == 4 then
			return feedback(player, "Bạn đã nhận lệnh và phiếu giao nhận ca.")
		end
		if step ~= nextStep then
			return feedback(player, instructions[nextStep])
		end
		if step == 2 and humanoid.Health < humanoid.MaxHealth then
			return feedback(
				player,
				"Thể lực chưa hồi phục. Hãy quay lại kiểm tra trước khi nhận lệnh."
			)
		end
		if step == 3 then
			local backpack = player:FindFirstChildOfClass("Backpack")
			if not backpack then
				return
			end
			if core then
				local ok = core:startShift(player.UserId, "Solo", "Bus")
				if not ok then
					return feedback(player, "Chưa thể mở ca. Vui lòng thử lại.")
				end
			end
			for _, title in { "Lệnh vận chuyển", "Phiếu giao nhận ca" } do
				local document = Instance.new("Tool")
				document.Name = title
				document.RequiresHandle = false
				document.CanBeDropped = false
				document.ToolTip = title .. " · " .. player.DisplayName .. " · Nhận xe buýt tại depot"
				document.Parent = backpack
			end
		end
		progress[player] = step + 1
		if step == 1 then
			feedback(player, "Đã chấm công. " .. instructions[2])
		elseif step == 2 then
			feedback(
				player,
				"Sức khỏe đạt. Kiểm tra nồng độ cồn mô phỏng đạt. " .. instructions[3]
			)
		else
			feedback(
				player,
				"Đã nhận lệnh vận chuyển và phiếu giao nhận ca. Hãy đến depot nhận xe."
			)
		end
	end)
end

local appealPrompt = hall:FindFirstChild("Appeal", true)
if appealPrompt then
	appealPrompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			not root
			or not humanoid
			or humanoid.Health <= 0
			or (root.Position - appealPrompt.Parent.Position).Magnitude > appealPrompt.MaxActivationDistance + 1
		then
			return
		end
		local nextStep = progress[player] or 1
		if nextStep == 4 then
			feedback(player, "Đã ghi nhận hồ sơ & tra cứu khiếu nại ăn ca, thưởng cho ca làm việc.")
		else
			feedback(player, "Quầy khiếu nại ăn ca & thưởng đã sẵn sàng. " .. instructions[nextStep])
		end
	end)
end
