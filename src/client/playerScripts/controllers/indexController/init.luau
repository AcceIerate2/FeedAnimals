local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local knit = require(ReplicatedStorage.src.Packages.knit)
local animals = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local zones = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)
local config = require(ReplicatedStorage.src.GameConfiguration.General.indexConfig)
local animalIcons = require(ReplicatedStorage.src.GameConfiguration.General.animalIconsConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local colors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local short = require(ReplicatedStorage.src.utility.NumberShortner)
local player = Players.LocalPlayer

local Controller = knit.CreateController({Name = "IndexController", Cards = {}, Sections = {}})
local function gradient(rarity)
 local c = if rarity == "Common" then config.CommonColor else colors[rarity] or colors.Common
 return ColorSequence.new(c:Lerp(Color3.new(1,1,1),0.25), c:Lerp(Color3.new(),0.15))
end

-- A card's animal icon (animalIconsConfig): in full colour once found, a silhouette until then.
function Controller:setIcon(card, id)
 local known = self.Discovered[id] == true
 card:SetAttribute("PreviewDiscovered", known)
 card.Icon.Image = animalIcons[id] or ""
 card.Icon.ImageColor3 = if known then Color3.new(1,1,1) else config.SilhouetteColor
end

-- Buttons (the button system: they bounce on hover and press, and click).
local function makeButton(button, action, attributes)
 button:SetAttribute("Type", "Action")
 button:SetAttribute("Action", action)
 for key, value in attributes or {} do button:SetAttribute(key, value) end
 button:AddTag("GuiButton")
end

function Controller:Select(id)
 if typeof(id) == "string" and animals.Animals[id] then self:select(id) end
end

function Controller:ClaimReward()
 self:claimReward()
end

function Controller:ClaimZone(zoneId)
 for _, section in self.Sections do
  if section.Id == zoneId then self:claimZone(section) return end
 end
end

function Controller:select(id)
 self.Selected = id
 local data = animals.Animals[id]
 local known = self.Discovered[id] == true
 local view = self.Panel.SelectedPet
 self:setIcon(view,id)
 local tint = if data.Rarity == "Common" then config.CommonColor else colors[data.Rarity] or colors.Common
 view.PetName.Text = if known then data.Name else config.HiddenName
 view.Rarity.Text = data.Rarity
 view.CashPerSecond.Text = if known then animals.IncomeText(animals.Income(id,1,"Normal")) else "???"
 view.Gradient.Color = ColorSequence.new(tint:Lerp(Color3.new(),0.1),tint:Lerp(Color3.new(),0.65))
 local section = self.AnimalSections[id]
 self:refreshRewards(id)
 for animalId,card in self.Cards do
  local outline = card:FindFirstChildOfClass("UIStroke")
  if outline then
   outline.Color = if animalId == id then Color3.new(1,1,1) else Color3.new()
   outline.Thickness = if animalId == id then 0.025 else 0.015
  end
 end
end

function Controller:refreshRewards(id)
 local info = self.Panel.Rewards
 local reward = config.AnimalRewards[id]
 local claimed = config.IsClaimed(self.DataController:GetValue("ClaimedIndexRewards") or {},id)
 local complete = self.Discovered[id] == true
 info.Cash.Value.Text = "$" .. short(reward.Cash)
 info.Fruits.Value.Text = "+" .. short(reward.Fruits)
 info.Claim.Active = complete and not claimed and not self.Claiming
 info.Claim.Label.Text = if self.Claiming then "CLAIMING..." elseif claimed then "CLAIMED!" elseif complete then "CLAIM!" else "UNDISCOVERED"
 info.Claim.BackgroundColor3 = Color3.new(1,1,1)
 info.Claim.BackgroundTransparency = 0
 info.Claim.Label.TextTransparency = 0
 info.Claim.Gradient.Color = if complete and not claimed then ColorSequence.new(Color3.fromRGB(180,255,90),Color3.fromRGB(50,210,0)) else ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(190,190,190))
end

function Controller:claimReward()
 if self.Claiming or not self.Selected then return end
 local id = self.Selected
 if not self.Discovered[id] then return end
 if config.IsClaimed(self.DataController:GetValue("ClaimedIndexRewards") or {},id) then return end
 self.Claiming = true
 self:refreshRewards(id)
 self.IndexService:ClaimReward(id):andThen(function(result)
  self.Claiming = false
  self:select(self.Selected)
  self.NotificationController:Push(if result.Status then notificationConfig.Make(`Reward {notificationConfig.Good("Claimed")}!`, "Accept") else notificationConfig.Make(result.Reason or "Couldn't Claim!", "Decline"))
 end):catch(function(err)
  self.Claiming = false
  self:select(self.Selected)
  warn(err)
 end)
end

-- CLAIM ALL on a finished zone's row: every reward waiting in it at once (IndexService:ClaimZone).
function Controller:claimZone(section)
 if self.ClaimingZone then return end
 self.ClaimingZone = section.Id
 self:refresh()
 self.IndexService:ClaimZone(section.Id):andThen(function(result)
  self.ClaimingZone = nil
  self:refresh()
  if result.Status then
   self.NotificationController:Push(notificationConfig.Make(`{notificationConfig.Highlight(section.DisplayName)} Rewards {notificationConfig.Good("Claimed")}!`, "Accept"))
  else
   self.NotificationController:Push(notificationConfig.Make(result.Reason or "Couldn't Claim!", "Decline"))
  end
 end):catch(function(err)
  self.ClaimingZone = nil
  self:refresh()
  warn(err)
 end)
end

function Controller:setupPanel()
 local panel = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Index")
 self.Panel = panel
 self.Discovered = self.DataController:GetValue("DiscoveredAnimals") or {}
 self.AnimalSections = {}
 local collection = panel:WaitForChild("Collection")
 local template = collection:WaitForChild("ZoneTemplate")
 local rank = {}
 for i,r in animals.RarityOrder do rank[r] = i end
 for i,zone in zones.Zones do
  local art = config.Zones[zone.Zone]
  local section = {Id = zone.Zone, Animals = {}, DisplayName = art.Name}
  local row = template:Clone()
  row.Name = zone.Zone
  row.LayoutOrder = i
  row.Visible = true
  row.Biome.BiomeName.Text = art.Name
  row.Biome.ZoneArt.Image = art.Image
  row.Parent = collection
  section.Row = row
  local claimAll = row:FindFirstChild("ClaimAll")
  if claimAll then
   makeButton(claimAll, "IndexClaimAll", {ZoneId = zone.Zone})
  end
  for id in zones.EggOdds(zone) do table.insert(section.Animals,id) end
  table.sort(section.Animals,function(a,b)
   local aa,bb = animals.Animals[a],animals.Animals[b]
   if aa.Rarity ~= bb.Rarity then return (rank[aa.Rarity] or 0) < (rank[bb.Rarity] or 0) end
   if aa.CashPerSecond ~= bb.CashPerSecond then return aa.CashPerSecond < bb.CashPerSecond end
   return a < b
  end)
  local tile = row.Pets.Template
  for order,id in section.Animals do
   local card = tile:Clone()
   card.Name = id
   card.LayoutOrder = order
   card.Visible = true
   card.Parent = row.Pets
   card.Gradient.Color = gradient(animals.Animals[id].Rarity)
   card:SetAttribute("PetName",animals.Animals[id].Name)
   card:SetAttribute("Rarity",animals.Animals[id].Rarity)
   self:setIcon(card,id)
   makeButton(card, "IndexSelect", {AnimalId = id})
   self.Cards[id] = card
   self.AnimalSections[id] = section
  end
  tile:Destroy()
  table.insert(self.Sections,section)
 end
 template:Destroy()
 -- Load the icons before scrolling to them, instead of showing empty tiles on first view.
 task.spawn(function()
  local ok,err = pcall(function() ContentProvider:PreloadAsync({collection}) end)
  if not ok then warn("[IndexController] Icon preload: " .. tostring(err)) end
 end)
 local function resize()
  local height = math.max(1,math.floor((collection.AbsoluteSize.X-10)/1.8))
  for _,section in self.Sections do section.Row.Size = UDim2.new(1,-10,0,height) end
 end
 resize()
 collection:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 self.Selected = self.Sections[1].Animals[1]
 for _,section in self.Sections do
  for _,id in section.Animals do
   if self.Discovered[id] then self.Selected = id break end
  end
  if self.Discovered[self.Selected] then break end
 end
 player:WaitForChild("ClientReady")
 local close = panel.Header.Close
 close:SetAttribute("Type","PanelToggler")
 close:SetAttribute("PanelName","Index")
 close:AddTag("GuiButton")
 self.ButtonsController:Link(close)
 makeButton(panel.Rewards.Claim, "IndexClaim")
 self.ButtonsController:Link(panel.Rewards.Claim)
 for _,section in self.Sections do
  local claimAll = section.Row:FindFirstChild("ClaimAll")
  if claimAll then self.ButtonsController:Link(claimAll) end
 end
 for _,card in self.Cards do self.ButtonsController:Link(card) end
end

function Controller:refresh()
 self.Discovered = self.DataController:GetValue("DiscoveredAnimals") or {}
 local found,total = 0,0
 for id,card in self.Cards do
  local known = self.Discovered[id] == true
  found += if known then 1 else 0
  total += 1
  card:SetAttribute("Discovered",known)
  card.PetName.Text = if known then animals.Animals[id].Name else config.HiddenName
  if card:GetAttribute("PreviewDiscovered") ~= known then self:setIcon(card,id) end
 end
 local claimed = self.DataController:GetValue("ClaimedIndexRewards") or {}
 for _,section in self.Sections do
  local count, unclaimed = 0, false
  for _,id in section.Animals do
   if self.Discovered[id] then
    count += 1
    unclaimed = unclaimed or not config.IsClaimed(claimed,id)
   end
  end
  section.Found = count
  section.Row.BiomeProgress.Count.Text = string.format("%d/%d",count,#section.Animals)
  section.Row.BiomeProgress.Fill.Size = UDim2.fromScale(count/#section.Animals,1)
  -- The whole zone found ("6/6") with rewards still waiting: the bar becomes a CLAIM ALL button.
  local claimAll = section.Row:FindFirstChild("ClaimAll")
  if claimAll then
   local ready = count == #section.Animals and unclaimed
   claimAll.Visible = ready
   section.Row.BiomeProgress.Visible = not ready
   claimAll.Active = ready and not self.ClaimingZone
   claimAll.Label.Text = if self.ClaimingZone == section.Id then "CLAIMING..." else "CLAIM ALL!"
  end
 end
 self.Panel.TotalProgress.Count.Text = string.format("Unlocked: %d/%d",found,total)
 if self.Selected then self:select(self.Selected) end
end

function Controller:KnitInit()
 self.DataController = knit.GetController("DataController")
 self.ButtonsController = knit.GetController("ButtonsController")
 self.NotificationController = knit.GetController("NotificationController")
 self.IndexService = knit.GetService("IndexService")
end
function Controller:KnitStart()
 task.spawn(function()
  self:setupPanel()
  self:refresh()
  self.DataController:GetValueChangedSignal("DiscoveredAnimals"):Connect(function() self:refresh() end)
  self.DataController:GetValueChangedSignal("ClaimedIndexRewards"):Connect(function() self:refresh() end)
 end)
end
return Controller
