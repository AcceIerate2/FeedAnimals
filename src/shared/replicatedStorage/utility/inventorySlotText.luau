local config=game:GetService("ReplicatedStorage").src.GameConfiguration
local Animals=require(config.Gameplay.animalsConfig)
local Eggs=require(config.Gameplay.eggsConfig)
local Feeding=require(config.Gameplay.feedingConfig)
local Text={}
local function escape(value)
	return tostring(value):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")
end
function Text.Format(kind, name, weight, mutation, fullness, isEgg)
	local title=escape(name).." ("..Animals.WeightText(kind,weight)..")"
	local stats=if isEgg then "" else "Food "..Feeding.FedText(fullness)
	return title,stats
end
function Text.Mutation(tool)
	local eggId=tool:GetAttribute("EggId")
	local egg=eggId and Eggs.Eggs[eggId]
	return Animals.MutationOf(tool:GetAttribute("Mutation") or (egg and egg.Mutation))
end
function Text.ForTool(tool)
	local eggId=tool:GetAttribute("EggId")
	local egg=eggId and Eggs.Eggs[eggId]
	if egg and egg.Mystery then return escape(egg.Name).." Egg (???)","" end
	local kind=tool:GetAttribute("AnimalId") or (egg and egg.Animal)
	if not kind then return escape(tool.Name),"" end
	local animal=Animals.Animals[kind]
	local name=(animal and animal.Name) or kind
	if egg then name..=" Egg" end
	return Text.Format(kind,name,tool:GetAttribute("Weight"),tool:GetAttribute("Mutation") or (egg and egg.Mutation),tool:GetAttribute("Fullness"),egg~=nil)
end
return Text
