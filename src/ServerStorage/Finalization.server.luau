--==================================================
-- FINALIZATION SCRIPT (WITH PRICE UI UPDATE)
--==================================================

local Graph = require(game.ServerStorage.ButtonGraphModule)
local Prices = require(game.ServerStorage.Good.Prices)

local folder = workspace:WaitForChild("GeneratedButtons")

print("===== FINALIZATION START =====")

-- 1️⃣ Validate No Cycles
if not Graph.ValidateNoCycles(folder) then
	error("Cycle detected in Unlock graph. Fix before proceeding.")
end

-- 2️⃣ Validate No Unreachable
local unreachable = Graph.FindUnreachableButtons(folder)

if #unreachable > 0 then
	warn("Unreachable buttons detected:")
	for _, btn in ipairs(unreachable) do
		warn(" - "..(btn:GetAttribute("Id") or btn.Name))
	end
	error("Fix unreachable buttons before finalizing.")
end

-- 3️⃣ Compute Final Order
local ordered = Graph.GetUnlockOrder(folder)

print("===== FINAL PROGRESSION ORDER =====")

for i, btn in ipairs(ordered) do

	local id = btn:GetAttribute("Id") or btn.Name
	local price = Prices[i] or 0

	-- Set attributes
	btn:SetAttribute("IntendedOrder", i)
	btn:SetAttribute("Cost", price)

	-- Format price string with commas
	local formattedPrice = "$" .. tostring(price):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")

	-- Update UI label safely
	local priceLabel = btn:FindFirstChild("Price", true)
	if priceLabel and priceLabel:IsA("TextLabel") then
		priceLabel.Text = formattedPrice
	else
		warn("Price label not found for:", id)
	end

	print(i, id, formattedPrice)
end

print("===== FINALIZATION COMPLETE =====")
