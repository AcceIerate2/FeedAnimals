-- Run in Studio's Server context. In-memory checks only: no player profiles or DataStores are changed.
local service = require(game.ServerStorage.src.services.indexService)
local config = require(game.ReplicatedStorage.src.GameConfiguration.General.indexConfig)
local zones = require(game.ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)
local animals = require(game.ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local profile = {}
local function value(initial)
 return {Value=initial, Get=function(self) return self.Value end, Set=function(self,v) self.Value=v end}
end
profile.DiscoveredAnimals=value({})
profile.ClaimedIndexRewards=value({})
local cash,fruits=0,0
local subject = setmetatable({
 DataService={GetProfile=function() return profile end},
 CashService={ManipulatePlayerCash=function(_,_,n) cash+=n end},
 TreeService={AddFruits=function(_,_,n) fruits+=n end},
},{__index=service})
local checks=0
local function check(condition,message) assert(condition,message) checks+=1 end
for _,invalid in {false, {}, 1, "Zone1", "UnknownAnimal"} do check(not subject:ClaimReward(nil,invalid).Status,"invalid animal") end
check(not subject:ClaimReward(nil,nil).Status,"nil animal")
local seen={}
for _,zone in zones.Zones do
 local beforeCash,beforeFruits=cash,fruits
 for id in zones.EggOdds(zone) do
  check(not seen[id],"duplicate animal")
  seen[id]=true
  profile.DiscoveredAnimals.Value={}
  check(not subject:ClaimReward(nil,id).Status,"undiscovered must fail")
  profile.DiscoveredAnimals.Value={[id]=true}
  local priorCash,priorFruits=cash,fruits
  local response=subject:ClaimReward(nil,id)
  check(response.Status,"one discovery alone must succeed")
  check(cash-priorCash==config.AnimalRewards[id].Cash,"animal cash")
  check(fruits-priorFruits==config.AnimalRewards[id].Fruits,"animal fruits")
  check(profile.ClaimedIndexRewards.Value[id],"saved animal claim")
  local expectedCash,expectedFruits=cash,fruits
  check(not subject:ClaimReward(nil,id).Status,"repeat must fail")
  check(cash==expectedCash and fruits==expectedFruits,"duplicate payment")
 end
 check(cash-beforeCash==config.Rewards[zone.Zone].Cash,"cash amount")
 check(fruits-beforeFruits==config.Rewards[zone.Zone].Fruits,"fruit amount")
end
for id in animals.Animals do check(seen[id],"missing animal: "..id) end
local saved=profile
profile=nil
check(not subject:ClaimReward(nil,"Bunny").Status,"missing profile")
profile=saved
profile.ClaimedIndexRewards.Value={Zone1=true}
profile.DiscoveredAnimals.Value={Bunny=true}
check(not subject:ClaimReward(nil,"Bunny").Status,"legacy zone claim cannot pay twice")
return {checks=checks,cash=cash,fruits=fruits,zones=#zones.Zones}

