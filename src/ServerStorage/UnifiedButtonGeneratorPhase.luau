local ChangeHistoryService = game:GetService("ChangeHistoryService")

local UnifiedButtonGeneratorPhase = {}

function UnifiedButtonGeneratorPhase.ValidateStructure(plotName)
	local errors = {}

	local plot = workspace:FindFirstChild(plotName)
	if not plot then
		table.insert(errors, "Missing plot: " .. plotName)
		return nil, nil, nil, errors
	end

	local outlinesFolder = plot:FindFirstChild("Outlines")
	if not outlinesFolder then
		table.insert(errors, "Missing Outlines folder")
	end

	local buildingsFolder = plot:FindFirstChild("Buildings")
	if not buildingsFolder then
		table.insert(errors, "Missing Buildings folder")
	end

	local sampleButton = game.ServerStorage:FindFirstChild("SampleButton")
	if not sampleButton then
		table.insert(errors, "Missing SampleButton in ServerStorage")
	end

	return outlinesFolder, buildingsFolder, sampleButton, errors
end

function UnifiedButtonGeneratorPhase.ValidateOutlines(outlinesFolder, roomOrder)
	local errors = {}
	local validRooms = {}
	local outlineCount = 0

	if not outlinesFolder then
		return validRooms, outlineCount, errors
	end

	for _, room in ipairs(outlinesFolder:GetChildren()) do
		if room:IsA("Folder") then
			validRooms[room.Name] = true

			local allowed = false
			for _, expected in ipairs(roomOrder) do
				if expected == room.Name then
					allowed = true
					break
				end
			end

			if not allowed then
				table.insert(errors, "Unexpected room in Outlines: " .. room.Name)
			end

			local indexMap = {}

			for _, model in ipairs(room:GetChildren()) do
				local index, partType = string.match(model.Name, "^(%d+)_([%a%d]+)$")

				if not index then
					table.insert(errors, "Invalid outline name in " .. room.Name .. ": " .. model.Name)
				else
					index = tonumber(index)

					if indexMap[index] then
						table.insert(errors, "Duplicate outline index " .. index .. " in " .. room.Name)
					end

					indexMap[index] = true
					outlineCount += 1
				end
			end

			for i = 1, #indexMap do
				if not indexMap[i] then
					table.insert(errors, "Missing outline index " .. i .. " in " .. room.Name)
				end
			end
		end
	end

	return validRooms, outlineCount, errors
end

function UnifiedButtonGeneratorPhase.CountFurniture(buildingsFolder)
	local count = 0

	if not buildingsFolder then
		return count
	end

	for _, roomFolder in ipairs(buildingsFolder:GetChildren()) do
		if roomFolder:IsA("Folder") then
			for _, model in ipairs(roomFolder:GetChildren()) do
				if model:IsA("Model") then
					count += 1
				end
			end
		end
	end

	return count
end

function UnifiedButtonGeneratorPhase.CollectOutlineModels(outlinesFolder, roomOrder, validRooms)
	local allModels = {}

	for _, roomName in ipairs(roomOrder) do
		if validRooms[roomName] then
			local roomFolder = outlinesFolder:FindFirstChild(roomName)
			local tempMap = {}

			for _, model in ipairs(roomFolder:GetChildren()) do
				local index = tonumber(string.match(model.Name, "^(%d+)_"))
				tempMap[index] = model
			end

			for i = 1, #tempMap do
				table.insert(allModels, tempMap[i])
			end
		end
	end

	return allModels
end

function UnifiedButtonGeneratorPhase.CreateButtonFolders(roomOrder)
	local root = Instance.new("Folder")
	root.Name = "GeneratedButtons"

	local roomFolders = {}
	for _, roomName in ipairs(roomOrder) do
		local folder = Instance.new("Folder")
		folder.Name = roomName
		folder.Parent = root
		roomFolders[roomName] = folder
	end

	return root, roomFolders
end

function UnifiedButtonGeneratorPhase.GenerateOutlineButtons(allModels, sampleButton, themePrefix, roomFolders)
	for i, model in ipairs(allModels) do
		local roomName = model.Parent.Name
		local number, partType = string.match(model.Name, "^(%d+)_([%a%d]+)$")

		local newId = string.format("%s_%s_%s%s",
			themePrefix, roomName, string.upper(partType), number)

		model.Name = newId

		local button = sampleButton:Clone()
		button.Name = "Buy " .. newId

		local cf = model:GetBoundingBox()
		button:SetPrimaryPartCFrame(
			CFrame.new(cf.Position + Vector3.new(0, 2, 0))
		)

		button:SetAttribute("Id", newId)
		button:SetAttribute("DisplayName", partType)

		local nameLabel = button:FindFirstChild("NameLabel", true)
		if nameLabel and nameLabel:IsA("TextLabel") then
			nameLabel.Text = partType
		end

		if i > 1 then
			button:SetAttribute("UnlockId", allModels[i - 1].Name)
		end

		button.Parent = roomFolders[roomName]
	end
end

function UnifiedButtonGeneratorPhase.Preview(outlineCount, furnitureCount)
	print("===== GENERATION PREVIEW =====")
	print("Outline Buttons:", outlineCount)
	print("Furniture Buttons:", furnitureCount)
	print("Total Buttons:", outlineCount + furnitureCount)
	print("==============================")
end

function UnifiedButtonGeneratorPhase.Rollback()
	local brokenFolder = workspace:FindFirstChild("GeneratedButtons")
	if brokenFolder then
		brokenFolder:Destroy()
	end
end

function UnifiedButtonGeneratorPhase.Run(config)
	local plotName = config.PlotName
	local themePrefix = config.ThemePrefix
	local roomOrder = config.RoomOrder
	local previewOnly = config.PreviewOnly or false

	local outlinesFolder, buildingsFolder, sampleButton, structureErrors =
		UnifiedButtonGeneratorPhase.ValidateStructure(plotName)

	local validRooms, outlineCount, outlineErrors =
		UnifiedButtonGeneratorPhase.ValidateOutlines(outlinesFolder, roomOrder)

	local allErrors = {}
	for _, e in ipairs(structureErrors) do table.insert(allErrors, e) end
	for _, e in ipairs(outlineErrors) do table.insert(allErrors, e) end

	if #allErrors > 0 then
		return false, allErrors
	end

	local furnitureCount = UnifiedButtonGeneratorPhase.CountFurniture(buildingsFolder)

	UnifiedButtonGeneratorPhase.Preview(outlineCount, furnitureCount)

	if previewOnly then
		return true, nil
	end

	ChangeHistoryService:SetWaypoint("Before Unified Generation")

	local success, runtimeError = pcall(function()
		local root, roomFolders = UnifiedButtonGeneratorPhase.CreateButtonFolders(roomOrder)

		local allModels = UnifiedButtonGeneratorPhase.CollectOutlineModels(
			outlinesFolder, roomOrder, validRooms)

		UnifiedButtonGeneratorPhase.GenerateOutlineButtons(
			allModels, sampleButton, themePrefix, roomFolders)

		root.Parent = workspace
	end)

	if not success then
		warn("Runtime Error During Generation:")
		warn(runtimeError)
		UnifiedButtonGeneratorPhase.Rollback()
		return false, { runtimeError }
	end

	ChangeHistoryService:SetWaypoint("After Unified Generation")
	return true, nil
end

return UnifiedButtonGeneratorPhase
