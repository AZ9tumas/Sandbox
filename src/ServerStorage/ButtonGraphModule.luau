--==================================================
-- BUTTON GRAPH MODULE (STATIC SAFE VERSION)
-- No colon usage. No implicit self.
--==================================================

local ButtonGraph = {}

--==================================================
-- 🔎 Build Lookup Table
--==================================================

function ButtonGraph.BuildLookup(buttonFolder)

	if not buttonFolder or not buttonFolder:IsA("Instance") then
		error("BuildLookup: Invalid buttonFolder provided.")
	end

	local lookup = {}

	for _, btn in ipairs(buttonFolder:GetDescendants()) do
		if btn:IsA("Model") then
			local id = btn:GetAttribute("Id")
			if id then
				lookup[id] = btn
			end
		end
	end

	return lookup
end


--==================================================
-- 🌳 Build Dependency Tree
--==================================================

function ButtonGraph.BuildDependencyTree(lookup)

	local trees = {}

	for id, btn in pairs(lookup) do

		trees[id] = {}

		local prev = btn:GetAttribute("UnlockId")
		local safety = 0

		while prev and safety < 10000 do

			table.insert(trees[id], prev)

			local parentBtn = lookup[prev]
			if not parentBtn then
				break
			end

			prev = parentBtn:GetAttribute("UnlockId")
			safety += 1
		end

		if safety >= 10000 then
			warn("Potential infinite loop detected at:", id)
		end
	end

	return trees
end


--==================================================
-- 🧭 Get Unlock Order (Topological Walk)
--==================================================

function ButtonGraph.GetUnlockOrder(buttonFolder)

	local lookup = ButtonGraph.BuildLookup(buttonFolder)
	local trees = ButtonGraph.BuildDependencyTree(lookup)

	local visited = {}
	local result = {}

	local function walk(id)

		if visited[id] then return end
		if not lookup[id] then return end

		visited[id] = true

		for _, prereq in ipairs(trees[id]) do
			walk(prereq)
		end

		table.insert(result, lookup[id])
	end

	for id, _ in pairs(lookup) do
		walk(id)
	end

	return result
end


--==================================================
-- 🔁 Validate No Cycles
--==================================================

function ButtonGraph.ValidateNoCycles(buttonFolder)

	local lookup = ButtonGraph.BuildLookup(buttonFolder)

	local visiting = {}
	local visited = {}

	local function dfs(id)

		if visiting[id] then
			return false -- cycle detected
		end

		if visited[id] then
			return true
		end

		visiting[id] = true

		local btn = lookup[id]
		if btn then
			local prev = btn:GetAttribute("UnlockId")
			if prev then
				if not dfs(prev) then
					return false
				end
			end
		end

		visiting[id] = nil
		visited[id] = true

		return true
	end

	for id, _ in pairs(lookup) do
		if not dfs(id) then
			return false
		end
	end

	return true
end


--==================================================
-- 🚫 Find Unreachable Buttons
--==================================================

function ButtonGraph.FindUnreachableButtons(buttonFolder)

	local lookup = ButtonGraph.BuildLookup(buttonFolder)
	local unreachable = {}

	for id, btn in pairs(lookup) do

		local current = btn
		local safety = 0
		local resolvedToRoot = false

		while current and safety < 10000 do

			local prevId = current:GetAttribute("UnlockId")

			if not prevId then
				resolvedToRoot = true
				break
			end

			local parentBtn = lookup[prevId]
			if not parentBtn then
				break
			end

			current = parentBtn
			safety += 1
		end

		if not resolvedToRoot then
			table.insert(unreachable, btn)
		end
	end

	return unreachable
end

return ButtonGraph
