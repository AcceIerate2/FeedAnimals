-- Roblox Services
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local eventsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eventsConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-- Essentials
local player = Players.LocalPlayer

-- Helpers
local function titleCase(text: string): string
	return (string.gsub(text, "(%a)([%w]*)", function(first, rest)
		return string.upper(first) .. rest
	end))
end

-->
-- Shows the events EventService runs (eventsConfig): the billboard (workspace.Stands.EventBoard: the next event and
-- the countdown to it, then the one on and the countdown to its end), the event tile (Hud.Event: only while one's on,
-- with its icon, colours and Info tooltip), and the event itself: its lighting, sky, weather scene (over the whole
-- map) or weather over the player, and music, the sounds and the messages. EggController tags growing eggs' timers while BoostActive("EggGrowth").
local EventController = knit.CreateController({
	Name = "EventController",
	Config = eventsConfig,
	Current = nil, -- the event on right now (its name), or nil
	Shown = false, -- whether Current has been shown yet (the first look happens without the whoosh and message)
})

-- Public Methods
-- Whether an event giving that boost (eventsConfig Boosts Type) is on.
function EventController:BoostActive(boostType: string): boolean
	local event = self.Current and eventsConfig.Events[self.Current]
	for _, boost in if event then event.Boosts or {} else {} do
		if boost.Type == boostType then
			return true
		end
	end
	return false
end

-- The aura growing eggs wear while the event that's on has one (eventsConfig EggAura), or nil.
function EventController:EggAura(): string?
	local event = self.Current and eventsConfig.Events[self.Current]
	return event and event.EggAura
end

-- Private Methods
function EventController:playSound(path: string)
	local sound = SoundService.src.Sfx
	for _, name in string.split(path, "/") do
		sound = sound and sound:FindFirstChild(name)
	end
	if sound and sound:IsA("Sound") and sound.SoundId ~= "" then
		soundHandler:play(sound, { Parent = SoundService, PlayOver = true })
	end
end

function EventController:timeLeft(): number
	local endsAt = self.State:GetAttribute("EndsAt")
	return if endsAt then endsAt - workspace:GetServerTimeNow() else 0
end

-- The normal look, kept before any event changes it: every Lighting setting and Lighting effect (Atmosphere,
-- ColorCorrection...) setting an event touches, and the sky.
function EventController:keepNormal()
	self.Normal = { Lighting = {}, Effects = {} }
	for _, event in eventsConfig.Events do
		for key in event.Lighting or {} do
			self.Normal.Lighting[key] = (Lighting :: any)[key]
		end
		for effectName, settings in event.Effects or {} do
			local effect = Lighting:FindFirstChild(effectName)
			if effect then
				self.Normal.Effects[effectName] = self.Normal.Effects[effectName] or {}
				for key in settings do
					self.Normal.Effects[effectName][key] = (effect :: any)[key]
				end
			end
		end
	end
	self.NormalSky = Lighting:FindFirstChildOfClass("Sky")
end

-- The lighting for that event (nil: the normal one), each setting the event leaves out back to normal.
function EventController:setLighting(event: any?, instant: boolean)
	local function apply(target: Instance?, normal: { [string]: any }, wanted: { [string]: any }?)
		if not target then
			return
		end
		local goal = {}
		for key, value in normal do
			goal[key] = if wanted and wanted[key] ~= nil then wanted[key] else value
		end
		if instant then
			for key, value in goal do
				(target :: any)[key] = value
			end
		else
			TweenService:Create(target, eventsConfig.LightingTween, goal):Play()
		end
	end
	apply(Lighting, self.Normal.Lighting, event and event.Lighting)
	for effectName, normal in self.Normal.Effects do
		apply(Lighting:FindFirstChild(effectName), normal, event and event.Effects and event.Effects[effectName])
	end

	-- The sky: the event's (Lighting.EventSkyboxes) in place of the normal one.
	if self.EventSky then
		self.EventSky:Destroy()
		self.EventSky = nil
	end
	local skies = Lighting:WaitForChild("EventSkyboxes")
	local sky = event and event.Sky and skies:FindFirstChild(event.Sky)
	if self.NormalSky then
		self.NormalSky.Parent = if sky then nil else Lighting
	end
	if sky then
		self.EventSky = sky:Clone()
		self.EventSky.Parent = Lighting
	end
end

-- Stops a scene / weather making particles; the last ones fade on their own, then it goes.
local function fadeOut(model: Instance)
	local longest = 0
	for _, item in model:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = false
			longest = math.max(longest, item.Lifetime.Max)
		elseif item:IsA("Beam") then
			item.Enabled = false
		end
	end
	task.delay(longest, function()
		model:Destroy()
	end)
end

-- The weather scene (ReplicatedStorage.Assets.Events.Scenes[event.Scene], already sized and placed over the whole map:
-- the spawn and every zone): on for the event, fading out at the end.
function EventController:setScene(event: any?)
	if self.Scene then
		fadeOut(self.Scene)
		self.Scene = nil
	end
	local scenes = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Events"):WaitForChild("Scenes")
	local template = event and event.Scene and scenes:FindFirstChild(event.Scene)
	if template then
		self.Scene = template:Clone()
		self.Scene.Parent = workspace
	end
end

-- The weather over this player (ReplicatedStorage.Assets.Events.Weather[event.Weather]: a cloud with its rain and the
-- ripples on the ground, pivoted at the feet): it follows their character (followWeather) for the event.
function EventController:setWeather(event: any?)
	if self.Weather then
		fadeOut(self.Weather)
		self.Weather = nil
	end
	local folder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Events"):FindFirstChild("Weather")
	local template = event and event.Weather and folder and folder:FindFirstChild(event.Weather)
	if template then
		self.Weather = template:Clone()
		self:followWeather()
		self.Weather.Parent = workspace
	end
end

function EventController:followWeather()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if self.Weather and root and root:IsA("BasePart") then
		local feet = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
		self.Weather:PivotTo(CFrame.new(root.Position.X, feet, root.Position.Z))
	end
end

function EventController:setMusic(event: any?)
	local folder = SoundService.src.Music:FindFirstChild("Events")
	local track = event and event.Music and folder and folder:FindFirstChild(event.Music)
	self.MusicController:SetEventMusic(if track and track:IsA("Sound") then track else nil)
end

-- The event's icon (or its emoji, without one) and colours on the tile and its bubble, and its description.
function EventController:dressTile(event: any)
	local tile = self.Tile
	if not tile then
		return
	end
	local icon = tile:FindFirstChild("Icon")
	local emoji = tile:FindFirstChild("IconEmoji")
	if icon and icon:IsA("ImageLabel") then
		icon.Image = event.Icon or ""
		icon.Visible = event.Icon ~= nil
		-- Its size as made in Studio, times the event's IconScale (some images fill more of their square).
		local size = icon:GetAttribute("BaseSize") or icon.Size
		icon:SetAttribute("BaseSize", size)
		local scale = event.IconScale or 1
		icon.Size = UDim2.new(size.X.Scale * scale, size.X.Offset * scale, size.Y.Scale * scale, size.Y.Offset * scale)
	end
	if emoji and emoji:IsA("TextLabel") then
		emoji.Text = event.Emoji
		emoji.Visible = event.Icon == nil
	end
	local colors = event.Colors
	local gradient = ColorSequence.new(colors.Top, colors.Bottom)
	for _, target in { tile, self.TileInfo } do
		local fill = target:FindFirstChild("Gradient")
		if fill and fill:IsA("UIGradient") then
			fill.Color = gradient
		end
	end
	local depth = tile:FindFirstChild("Depth3D")
	if depth and depth:IsA("GuiObject") then
		depth.BackgroundColor3 = colors.Depth
		local top = depth:FindFirstChild("SquareTop")
		if top and top:IsA("GuiObject") then
			top.BackgroundColor3 = colors.Depth
		end
	end
	if self.InfoText then
		self.InfoText.Text = event.Active
	end
end

-- The event (or the gap before the next) as the state says now.
function EventController:onState(instant: boolean)
	local active = self.State:GetAttribute("Active") == true
	local name = self.State:GetAttribute("Event")
	local current = if active then name else nil
	if current == self.Current and self.Shown then
		return
	end
	local previous = self.Current
	self.Current = current
	local firstLook = not self.Shown
	self.Shown = true
	local event = current and eventsConfig.Events[current]

	self:setLighting(event, instant)
	self:setScene(event)
	self:setWeather(event)
	self:setMusic(event)
	if self.Tile then
		self.Tile.Visible = event ~= nil
		if event then
			self:dressTile(event)
		else
			self.TileInfo.Visible = false
		end
	end

	if not firstLook and not instant then
		self:playSound(eventsConfig.Sounds.Whoosh)
		local message
		if event then
			local boosts = {}
			for _, boost in event.Boosts or {} do
				table.insert(boosts, `{boost.Multiplier}x {titleCase(eventsConfig.BoostNames[boost.Type] or boost.Type)}`)
			end
			-- Its name in its own colour (BoardColors: bright), then what it gives (StartedBoosts, if it says it shorter).
			local gives = event.StartedBoosts or table.concat(boosts, " & ")
			message = `{notificationConfig.Paint(event.Started, event.BoardColors.Left)} {notificationConfig.Good(gives)}!`
		elseif previous and eventsConfig.Events[previous] then
			local ended = eventsConfig.Events[previous]
			message = `{notificationConfig.Paint(ended.Name, ended.BoardColors.Left)} Event {notificationConfig.Highlight("Over")}!`
		end
		if message then
			-- With the event's icon (the one that started, or the one that ended).
			local icon = (event or eventsConfig.Events[previous] or {}).Icon
			self.NotificationController:Push(notificationConfig.Make(message, if event then "Generic" else "Accept", { Icon = icon }))
		end
	end
end

-- The event tile: pressable, and its Info bubble as a tooltip while it's hovered (or toggled by a tap).
function EventController:setupTile(tile: GuiButton)
	self.Tile = tile
	self.TimerLabel = tile:WaitForChild("Timer")
	local info = tile:WaitForChild("Info")
	self.InfoText = info:WaitForChild("Text")
	self.TileInfo = info
	-- Pressable (for the feel of it): a squash and spring back with a click, the look unchanged.
	local press = eventsConfig.Tile.Press
	local scale = tile:FindFirstChild("PressScale") or Instance.new("UIScale")
	scale.Name = "PressScale"
	scale.Parent = tile
	tile.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(press.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = press.Scale }):Play()
	end)
	local function release()
		TweenService:Create(scale, TweenInfo.new(press.Back, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	tile.MouseButton1Up:Connect(release)
	tile.MouseLeave:Connect(release)
	tile.Activated:Connect(function()
		self:playSound("UI/Click")
	end)

	-- A tooltip: it shows only while the square's hovered, its corner just up-left of the pointer, following it.
	info.Visible = false
	info.AnchorPoint = Vector2.new(1, 1)
	local gap = eventsConfig.Tile.TooltipGap
	local function follow(at: Vector3)
		local origin = tile.AbsolutePosition
		info.AnchorPoint = Vector2.new(1, 1)
		info.Position = UDim2.fromOffset(at.X - origin.X - gap, at.Y - origin.Y - gap)
	end
	tile.MouseEnter:Connect(function()
		if UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
			info.Visible = true
		end
	end)
	tile.MouseLeave:Connect(function()
		if UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
			info.Visible = false
		end
	end)
	-- (an input's Position is in the space AbsolutePosition uses)
	UserInputService.InputChanged:Connect(function(input)
		if info.Visible and input.UserInputType == Enum.UserInputType.MouseMovement then
			follow(input.Position)
		end
	end)
	-- On a touch screen there's no hovering: tapping the square shows it in its spot to the left of the square, and
	-- tapping the square again (or anywhere else) hides it.
	local tapped = false
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local at, corner, size = input.Position, tile.AbsolutePosition, tile.AbsoluteSize
		local onTile = at.X >= corner.X and at.X <= corner.X + size.X and at.Y >= corner.Y and at.Y <= corner.Y + size.Y
		tapped = onTile and not tapped
		if tapped then
			info.AnchorPoint = Vector2.new(1, 0)
			info.Position = UDim2.fromScale(-0.08, -0.05)
		else
			info.AnchorPoint = Vector2.new(1, 1)
		end
		info.Visible = tapped
	end)
end

-- The billboard in the world (looked up each time: it streams in and out).
function EventController:updateBoard(left: number)
	local stands = workspace:FindFirstChild("Stands")
	local board = stands and stands:FindFirstChild("EventBoard")
	local screen = board and board:FindFirstChild("Screen")
	local gui = screen and screen:FindFirstChild("Board")
	local event = eventsConfig.Events[self.State:GetAttribute("Event") or ""]
	if not gui or not event then
		return
	end
	local active = self.Current ~= nil
	local text = if active then eventsConfig.Board.Active else eventsConfig.Board.Coming
	local function set(name: string, value: string)
		local label = gui:FindFirstChild(name)
		if label and label:IsA("TextLabel") then
			label.Text = value
		end
	end
	set("Title", text.Title)
	set("EventName", event.Name)
	set("Subtitle", text.Subtitle)
	set("Timer", eventsConfig.FormatTime(left))
	local timer = gui:FindFirstChild("Timer")
	if timer and timer:IsA("TextLabel") then
		-- Red when the next event is close.
		local warning = not active and left <= eventsConfig.Warning.Seconds
		timer.TextColor3 = if warning then eventsConfig.Warning.Color else eventsConfig.Board.TimerColor
	end
	local name = gui:FindFirstChild("EventName")
	-- Its icon either side (IconLeft / IconRight), just clear of the name.
	if name and name:IsA("TextLabel") and gui.AbsoluteSize.X > 0 then
		local half = name.TextBounds.X / 2 / gui.AbsoluteSize.X
		local y = name.Position.Y.Scale + name.Size.Y.Scale / 2
		for side, iconName in { [-1] = "IconLeft", [1] = "IconRight" } do
			local icon = gui:FindFirstChild(iconName)
			if icon and icon:IsA("ImageLabel") then
				icon.Image = event.Icon or ""
				icon.Position = UDim2.fromScale(0.5 + side * (half + 0.015), y)
			end
		end
	end
	local gradient = name and name:FindFirstChild("Gradient")
	if gradient and gradient:IsA("UIGradient") then
		gradient.Color = ColorSequence.new(event.BoardColors.Left, event.BoardColors.Right)
	end
end

-- The tile's timer and the billboard.
function EventController:update()
	local left = self:timeLeft()
	if self.TimerLabel then
		self.TimerLabel.Text = eventsConfig.FormatTime(left)
	end
	self:updateBoard(left)
end

-- LifeCycle
function EventController:KnitInit()
	self.NotificationController = knit.GetController("NotificationController")
	self.MusicController = knit.GetController("MusicController")
end

function EventController:KnitStart()
	task.spawn(function()
		self.State = ReplicatedStorage:WaitForChild("Events")
		self:keepNormal()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		local tile = hud:WaitForChild("Event", 30)
		if tile then
			self:setupTile(tile)
		else
			warn("[EventController] StarterGui.Hud.Event is missing")
		end

		-- Joining mid-cycle: straight into it, without the whoosh or message.
		self:onState(true)
		self.State:GetAttributeChangedSignal("Active"):Connect(function()
			self:onState(false)
		end)
		self.State:GetAttributeChangedSignal("Event"):Connect(function()
			self:onState(false)
		end)

		RunService.RenderStepped:Connect(function()
			if self.Weather then
				self:followWeather()
			end
		end)
		while true do
			self:update()
			task.wait(0.1)
		end
	end)
end

return EventController
