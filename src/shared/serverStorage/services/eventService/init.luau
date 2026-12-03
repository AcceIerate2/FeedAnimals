-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local eventsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eventsConfig)

-->
-- Runs the events (eventsConfig): every Gap seconds the next one in Order runs (for its Length). Published on
-- ReplicatedStorage.Events for EventController to show: Event (the one on, or the next one), Active, and EndsAt in
-- server time. Every server is at the same point: where it is comes from the real clock (Unix time, which all Roblox
-- servers share), counted from eventsConfig.CycleStart, not from when this server started.
-- The boosts: Multiplier(type) for the cash, fruit and boss damage (AnimalService, TreeService, BossService);
-- EggGrowth grows the placed eggs faster here, and EggMutation gives every egg on a plot its roll here.
local EventService = knit.CreateService({
	Name = "EventService",
	Client = {},
	Config = eventsConfig,
})

-- Helpers
-- What that event's Boosts multiply that boost type by (1: not one of its boosts).
local function multiplierOf(name: string?, boostType: string): number
	local event = name and eventsConfig.Events[name]
	local multiplier = 1
	for _, boost in if event then event.Boosts or {} else {} do
		if boost.Type == boostType then
			multiplier *= boost.Multiplier
		end
	end
	return multiplier
end

-- Public Methods
-- The event on right now (its name), or nil between events.
function EventService:Current(): string?
	return if self.State:GetAttribute("Active") then self.State:GetAttribute("Event") else nil
end

-- What that boost (eventsConfig Boosts Type: "Cash", "Fruit", "BossDamage", "EggGrowth") is multiplied by right now.
function EventService:Multiplier(boostType: string): number
	return multiplierOf(self:Current(), boostType)
end

-- Private Methods
function EventService:publish(name: string, active: boolean, endsAt: number)
	self.State:SetAttribute("EndsAt", endsAt) -- (first: the screens read it when Active / Event change)
	self.State:SetAttribute("Event", name)
	self.State:SetAttribute("Active", active)
end

-- An EggMutation event: every egg on a plot gets one roll. The ones there when it starts roll at a random moment
-- during it (so they turn one by one); one placed during it rolls as it lands.
function EventService:rollEggs(mutation: { Mutation: string, Chance: number }, rolls: { [string]: number | boolean }, first: boolean, endsAt: number)
	local now = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		for _, uid in self.EggService:PlotEggs(player) do
			local at = rolls[uid]
			if at == nil then
				at = if first then now + math.random() * math.max(endsAt - now - 2, 0) else now
				rolls[uid] = at
			end
			if at ~= true and now >= at then
				rolls[uid] = true
				if math.random() < mutation.Chance then
					self.EggService:MutateEgg(player, uid, mutation.Mutation)
				end
			end
		end
	end
end

-- One event (or what's left of it, joining part way): placed eggs grow faster every tick while it's an EggGrowth one,
-- and get their roll while it's an EggMutation one.
function EventService:runEvent(name: string, endsAt: number)
	self:publish(name, true, endsAt)
	local growth = multiplierOf(name, "EggGrowth")
	local mutation = eventsConfig.Events[name] and eventsConfig.Events[name].EggMutation
	local rolls = {} -- [egg uid]: when it rolls (true once it has)
	local first = true
	local last = os.clock()
	while workspace:GetServerTimeNow() < endsAt do
		local now = os.clock()
		if growth > 1 then
			self.EggService:GrowFaster(now - last, growth)
		end
		if mutation then
			self:rollEggs(mutation, rolls, first, endsAt)
			first = false
		end
		last = now
		task.wait(eventsConfig.CheckInterval)
	end
	if growth > 1 then
		self.EggService:GrowFaster(os.clock() - last, growth)
	end
end

function EventService:runCycle()
	while true do
		local name, active, endsAt = eventsConfig.At(workspace:GetServerTimeNow())
		if active then
			self:runEvent(name, endsAt)
		else
			self:publish(name, false, endsAt)
			task.wait(math.max(endsAt - workspace:GetServerTimeNow(), 0))
		end
		task.wait(0.05) -- (just past the change, so the next look lands in the next phase)
	end
end

-- LifeCycle
function EventService:KnitInit()
	self.EggService = knit.GetService("EggService")

	local state = Instance.new("Folder")
	state.Name = "Events"
	state.Parent = ReplicatedStorage
	self.State = state
end

function EventService:KnitStart()
	task.spawn(self.runCycle, self)
end

return EventService
