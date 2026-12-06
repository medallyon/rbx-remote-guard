-- Wiring sketch: one remote, guarded end to end. Assumes the library is in
-- ReplicatedStorage.RemoteGuard and enemies live under workspace.Enemies.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteGuard = require(ReplicatedStorage.RemoteGuard)
local Guard, RateLimiter, StepMachine = RemoteGuard.Guard, RemoteGuard.RateLimiter, RemoteGuard.StepMachine

local HitEnemy = ReplicatedStorage.Remotes.HitEnemy
local MAX_REACH = 14

local hitLimiter = RateLimiter.new(8)
local quest = StepMachine.new({
	{ id = "clear_arena", minSeconds = 45 },
}, {
	onFlag = function(player, reason, stepId)
		warn(`flag {player.UserId} {reason} {stepId}`)
	end,
	onComplete = function(player)
		-- write completion to your backend here, the only path that can
	end,
})

local function inReach(player: Player, target: BasePart): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (target.Position - root.Position).Magnitude <= MAX_REACH
end

HitEnemy.OnServerEvent:Connect(function(player, target)
	if not hitLimiter:allow(player) then
		return
	end
	if not Guard.instanceUnder(target, workspace.Enemies) or not target:IsA("BasePart") then
		return
	end
	if not inReach(player, target) then
		return
	end
	target:Destroy()
	if #workspace.Enemies.Arena:GetChildren() == 0 then
		quest:advance(player, "clear_arena")
	end
end)

Players.PlayerAdded:Connect(function(player)
	quest:start(player)
end)

Players.PlayerRemoving:Connect(function(player)
	hitLimiter:forget(player)
	quest:forget(player)
end)
