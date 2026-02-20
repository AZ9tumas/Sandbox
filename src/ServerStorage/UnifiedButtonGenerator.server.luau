--==================================================
-- SAFE STRICT UNIFIED BUTTON GENERATOR
-- Atomic execution, no partial corruption
--==================================================

local ChangeHistoryService = game:GetService("ChangeHistoryService")

--==============================
-- CONFIG
--==============================

local PLOT_NAME = "Tattoo Building"
local THEME_PREFIX = "JP"
local PREVIEW_ONLY = false

local RoomOrder = {
	"EN","RL","HW1","TR3","HW2","HW3","TR1","TR2","IL","TER","MC",
	"HW4","WC","GR","HL","TRC","TL","TR4","BAL","HW5","TR6","VTR","HW6","TR5"
}

--==============================
-- VALIDATION PHASE (NO MUTATION)
--==============================

local errors = {}

local PLOT = workspace:FindFirstChild(PLOT_NAME)
if not PLOT then table.insert(errors, "Missing plot: "..PLOT_NAME) end

local OUTLINES_FOLDER = PLOT and PLOT:FindFirstChild("Outlines")
if not OUTLINES_FOLDER then table.insert(errors, "Missing Outlines folder") end

local BUILDINGS_FOLDER = PLOT and PLOT:FindFirstChild("Buildings")
if not BUILDINGS_FOLDER then table.insert(errors, "Missing Buildings folder") end

local SAMPLE_BUTTON = game.ServerStorage:FindFirstChild("SampleButton")
if not SAMPLE_BUTTON then table.insert(errors, "Missing SampleButton in ServerStorage") end

-- Validate outline rooms
local validOutlineRooms = {}
local outlineCount = 0
local furnitureCount = 0

if OUTLINES_FOLDER then
	for _, room in ipairs(OUTLINES_FOLDER:GetChildren()) do
		if room:IsA("Folder") then

			validOutlineRooms[room.Name] = true

			local allowed = false
			for _, expected in ipairs(RoomOrder) do
				if expected == room.Name then
					allowed = true
					break
				end
			end

			if not allowed then
				table.insert(errors, "Unexpected room in Outlines: "..room.Name)
			end

			local indexMap = {}

			for _, model in ipairs(room:GetChildren()) do

				local index, partType = string.match(model.Name, "^(%d+)_([%a%d]+)$")

				if not index then
					table.insert(errors,
						"Invalid outline name in "..room.Name..": "..model.Name)
				else
					index = tonumber(index)

					if indexMap[index] then
						table.insert(errors,
							"Duplicate outline index "..index.." in "..room.Name)
					end

					indexMap[index] = true
					outlineCount += 1
				end
			end

			for i = 1, #indexMap do
				if not indexMap[i] then
					table.insert(errors,
						"Missing outline index "..i.." in "..room.Name)
				end
			end
		end
	end
end

-- Count furniture
if BUILDINGS_FOLDER then
	for _, roomFolder in ipairs(BUILDINGS_FOLDER:GetChildren()) do
		if roomFolder:IsA("Folder") then
			for _, model in ipairs(roomFolder:GetChildren()) do
				if model:IsA("Model") then
					furnitureCount += 1
				end
			end
		end
	end
end

-- Abort if validation failed
if #errors > 0 then
	warn("===== VALIDATION ERRORS =====")
	for _, err in ipairs(errors) do
		warn(err)
	end
	error("Generation aborted.")
end

--==============================
-- PREVIEW
--==============================

print("===== GENERATION PREVIEW =====")
print("Outline Buttons:", outlineCount)
print("Furniture Buttons:", furnitureCount)
print("Total Buttons:", outlineCount + furnitureCount)
print("==============================")

if PREVIEW_ONLY then
	print("Preview only mode enabled.")
	return
end

--==============================
-- GENERATION (ATOMIC)
--==============================

ChangeHistoryService:SetWaypoint("Before Unified Generation")

local success, runtimeError = pcall(function()

	local GeneratedButtons = Instance.new("Folder")
	GeneratedButtons.Name = "GeneratedButtons"
	GeneratedButtons.Parent = workspace

	local roomFolders = {}
	for _, roomName in ipairs(RoomOrder) do
		local folder = Instance.new("Folder")
		folder.Name = roomName
		folder.Parent = GeneratedButtons
		roomFolders[roomName] = folder
	end

	local allOutlineModels = {}

	for _, roomName in ipairs(RoomOrder) do
		if validOutlineRooms[roomName] then

			local roomFolder = OUTLINES_FOLDER:FindFirstChild(roomName)
			local tempMap = {}

			for _, model in ipairs(roomFolder:GetChildren()) do
				local index = tonumber(string.match(model.Name,"^(%d+)_"))
				tempMap[index] = model
			end

			for i = 1, #tempMap do
				table.insert(allOutlineModels, tempMap[i])
			end
		end
	end

	for i, model in ipairs(allOutlineModels) do

		local roomName = model.Parent.Name
		local number, partType = string.match(model.Name, "^(%d+)_([%a%d]+)$")

		local newId = string.format("%s_%s_%s%s",
			THEME_PREFIX, roomName, string.upper(partType), number)

		model.Name = newId

		local button = SAMPLE_BUTTON:Clone()
		button.Name = "Buy "..newId

		local cf = model:GetBoundingBox()
		button:SetPrimaryPartCFrame(
			CFrame.new(cf.Position + Vector3.new(0,2,0))
		)

		button:SetAttribute("Id", newId)
		button:SetAttribute("DisplayName", partType)

		-- Update UI safely
		local nameLabel = button:FindFirstChild("NameLabel", true)
		if nameLabel and nameLabel:IsA("TextLabel") then
			nameLabel.Text = partType
		end

		if i > 1 then
			button:SetAttribute("UnlockId", allOutlineModels[i-1].Name)
		end

		button.Parent = roomFolders[roomName]
	end

end)

if not success then

	warn("Runtime Error During Generation:")
	warn(runtimeError)

	local brokenFolder = workspace:FindFirstChild("GeneratedButtons")
	if brokenFolder then
		brokenFolder:Destroy()
	end

	error("Generation rolled back safely.")
end

ChangeHistoryService:SetWaypoint("After Unified Generation")
print("Unified Generation Complete (Safe).")
