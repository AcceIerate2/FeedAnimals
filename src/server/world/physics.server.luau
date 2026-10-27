-- Roblox Services
local PhysicsService = game:GetService("PhysicsService")

-->
PhysicsService:RegisterCollisionGroup("PlayerCollisions")
PhysicsService:RegisterCollisionGroup("RagdollCollisions")

PhysicsService:CollisionGroupSetCollidable("PlayerCollisions", "PlayerCollisions", false)
PhysicsService:CollisionGroupSetCollidable("PlayerCollisions", "RagdollCollisions", false)

PhysicsService:CollisionGroupSetCollidable("RagdollCollisions", "RagdollCollisions", true)
PhysicsService:CollisionGroupSetCollidable("RagdollCollisions", "PlayerCollisions", false)

-- Zone bosses collide with nothing.
PhysicsService:RegisterCollisionGroup("Bosses")
-- A dead boss's broken-apart pieces land on the world, but not on players or each other (they start out
-- overlapping, and pushing apart would look glitchy).
PhysicsService:RegisterCollisionGroup("BossRagdoll")
for _, group in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable("Bosses", group.name, false)
	PhysicsService:CollisionGroupSetCollidable("BossRagdoll", group.name, group.name == "Default")
end
