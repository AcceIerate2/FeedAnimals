local rs = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local knit = require(rs.src.Packages.knit)
local controller = knit.GetController("AnimalController")
local config = require(rs.src.GameConfiguration.Gameplay.animalsConfig)
local root = player.Character.HumanoidRootPart
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { player.Character }
local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), params)
local ground = hit and hit.Position.Y or root.Position.Y - 3
local f = Instance.new("Folder")
f.Name = "CodexGreetingPlaytest"
f.Parent = workspace
local animal = rs.Assets.Animals.Normal.Chicken:Clone()
animal.Name = "GreetingTestChicken"
animal:SetAttribute("AnimalId", "Chicken")
animal:SetAttribute("Weight", 1)
animal:SetAttribute("Mutation", "Normal")
animal:SetAttribute("AreaCenter", Vector3.new(root.Position.X, ground, root.Position.Z))
animal:SetAttribute("AreaHalf", Vector2.new(35, 35))
animal:SetAttribute("GreetUserId", player.UserId)
animal:SetAttribute("GreetUntil", workspace:GetServerTimeNow() + config.Greet.Duration)
animal:ScaleTo(config.PlotScale("Chicken", rs.Assets.Animals.Normal.Chicken, 1))
for _, p in animal:GetDescendants() do
	if p:IsA("BasePart") then
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
	end
end
local pos = root.Position + Vector3.new(4, 0, 2)
animal:PivotTo(CFrame.new(pos.X, ground + config.GroundHeight("Chicken", animal), pos.Z))
animal.Parent = f
controller:addAnimal(animal)
knit.GetController("AnimalAnimationController"):Add(animal)
local camera = workspace.CurrentCamera
local oldType, oldCF = camera.CameraType, camera.CFrame
camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(11, 8, 15), root.Position + Vector3.new(0, -1, 0))
local samples, maxHop, maxStep = 0, 0, 0
local last = animal:GetPivot().Position
local messages = {}
local started = os.clock()
while animal.Parent and os.clock() - started < 6.3 do
	local state = controller.Walking[animal]
	maxHop = math.max(maxHop, animal:GetPivot().Position.Y - state.Height)
	local position = animal:GetPivot().Position
	maxStep = math.max(maxStep, (position - last).Magnitude)
	last = position
	local b = animal:FindFirstChild("HatchGreeting", true)
	if b then messages[b.Bubble.Text.Text] = true end
	samples += 1
	task.wait(0.03)
end
f:SetAttribute("MaxHop", maxHop)
f:SetAttribute("MaxStep", maxStep)
f:SetAttribute("Ended", controller.Walking[animal].Greet == nil)
f:SetAttribute("BubbleRemoved", animal:FindFirstChild("HatchGreeting", true) == nil)
local count = 0
for _ in messages do count += 1 end
f:SetAttribute("MessageCount", count)
f:SetAttribute("Samples", samples)
camera.CameraType = oldType
camera.CFrame = oldCF
controller.Walking[animal] = nil
knit.GetController("AnimalAnimationController"):Remove(animal)
animal:Destroy()
