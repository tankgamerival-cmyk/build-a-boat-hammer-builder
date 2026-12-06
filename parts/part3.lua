    "Plastic Block", "Wood Block", "Metal Block", "Stone Block",
    "Concrete Block", "Glass Block", "Gold Block", "Neon Block",
}

local function chooseInventoryBlock(required)
    local templates = ReplicatedStorage:FindFirstChild("BuildingParts")
    local data = Player:FindFirstChild("Data")
    if not templates or not data then
        return nil, "BuildingParts or Player.Data unavailable; no blocks placed"
    end

    local ordered = {}
    local added = {}
    for _, name in ipairs(preferredNames) do
        local template = templates:FindFirstChild(name)
        local stock = data:FindFirstChild(name)
        if template and template:IsA("Model") and template.PrimaryPart
            and stock and stock:IsA("ValueBase") then
            ordered[#ordered + 1] = {name = name, template = template, stock = stock}
            added[name] = true
        end
    end
    local remainder = {}
    for _, template in ipairs(templates:GetChildren()) do
        local name = template.Name
        local stock = data:FindFirstChild(name)
        if not added[name] and name:lower():find("block", 1, true)
            and template:IsA("Model") and template.PrimaryPart
            and stock and stock:IsA("ValueBase") then
            remainder[#remainder + 1] = {name = name, template = template, stock = stock}
        end
    end
    table.sort(remainder, function(a, b) return a.name < b.name end)
    for _, item in ipairs(remainder) do ordered[#ordered + 1] = item end

    for _, item in ipairs(ordered) do
        local count = tonumber(item.stock.Value)
        if count and count >= required then return item end
    end
    local diagnostic = "Need " .. tostring(required) .. " matching blocks; none of your readable block inventories has enough"
    if #ordered == 0 then diagnostic = "No matching block template and inventory value found" end
    return nil, diagnostic
end

local function getBlocksFolder()
    local root = Workspace:FindFirstChild("Blocks")
    local folder = root and root:FindFirstChild(Player.Name)
    if folder then return folder end
    return nil
end

local function getBounds(blocks)
    local minX, maxX = math.huge, -math.huge
    local minY, maxY = math.huge, -math.huge
    local minZ, maxZ = math.huge, -math.huge
    for _, block in ipairs(blocks) do
        minX, maxX = math.min(minX, block.x - 1), math.max(maxX, block.x + 1)
        minY, maxY = math.min(minY, block.y - 1), math.max(maxY, block.y + 1)
        minZ, maxZ = math.min(minZ, block.z - 1), math.max(maxZ, block.z + 1)
    end
    return minX, maxX, minY, maxY, minZ, maxZ
end

local function chooseSafeOffset(zone, blocks)
    local minX, maxX, minY, maxY, minZ, maxZ = getBounds(blocks)
    local inset = 1.5
    local limitX = zone.Size.X / 2 - inset
    local limitZ = zone.Size.Z / 2 - inset
    if -limitX > minX or limitX < maxX or -limitZ > minZ or limitZ < maxZ then
        return nil, "Build footprint does not fit safely inside your plot"
    end

    local xStep = math.max(0, zone.Size.X * 0.23)
    local zStep = math.max(0, zone.Size.Z * 0.23)
    local candidates = {
        {0, 0}, {-xStep, -zStep}, {xStep, -zStep}, {-xStep, zStep}, {xStep, zStep},
        {0, -zStep}, {0, zStep}, {-xStep, 0}, {xStep, 0},
    }
    local root = Workspace:FindFirstChild("Blocks")
    if not root then return nil, "Could not inspect existing blocks; no blocks placed" end
    local floorY = zone.Size.Y / 2 - 1
    local ceilingY = zone.Size.Y / 2 + maxY + 1
    for _, offset in ipairs(candidates) do
        local ox, oz = offset[1], offset[2]
        local inside = ox + minX >= -limitX and ox + maxX <= limitX
            and oz + minZ >= -limitZ and oz + maxZ <= limitZ
        if inside then
            local occupied = false
            for _, ownerFolder in ipairs(root:GetChildren()) do
                for _, model in ipairs(ownerFolder:GetChildren()) do
                    local part = findPrimaryPart(model)
                    if part then
                        local p = zone.CFrame:PointToObjectSpace(part.Position)
                        if p.Y >= floorY and p.Y <= ceilingY
                            and p.X >= ox + minX - 1 and p.X <= ox + maxX + 1
                            and p.Z >= oz + minZ - 1 and p.Z <= oz + maxZ + 1 then
                            occupied = true
                            break
                        end
                    end
                end
                if occupied then break end
            end
            if not occupied then return ox, oz end
        end
    end
    return nil, "No clear space found inside your team plot"
end

local function capturePlacedBlock(folder, before, blockName, desiredPosition)
    if not folder then return nil end
    local best, bestDistance = nil, math.huge
    for _, model in ipairs(folder:GetChildren()) do
        if not before[model] and model.Name == blockName then
            local part = findPrimaryPart(model)
            if part then
                local distance = (part.Position - desiredPosition).Magnitude
                if distance < bestDistance then
                    best, bestDistance = model, distance
                end
            end
        end
    end
    if bestDistance <= 2.5 then return best end
    return nil
end

local function runBuild(buildName)
    if state.destroyed then return end
    local tool = getEquippedHammer()
    if not tool then
        setStatus("Hold your BuildingTool hammer first")
        return
    end
    local remote = tool:FindFirstChild("RF")
    if not remote or not remote:IsA("RemoteFunction") then
        setStatus("BuildingTool.RF unavailable; no blocks placed")
        return
    end

    local blocks = makeBlueprint(buildName)
    local item, inventoryError = chooseInventoryBlock(#blocks)
    if not item then setStatus(inventoryError); return end
    local available = tonumber(item.stock.Value)
    if not available or available < #blocks then
        setStatus("Not enough " .. item.name .. ": need " .. #blocks .. ", have " .. tostring(available or "?") .. "; stopped")
        return
    end

    local zone, zoneError = resolveOwnZone()
    if not zone then setStatus(zoneError); return end
    local offsetX, offsetZ = chooseSafeOffset(zone, blocks)
    if offsetX == nil then setStatus(offsetZ); return end

    local blocksFolder = getBlocksFolder()
    if not blocksFolder then
        setStatus("Your own Blocks folder is unavailable; no blocks placed")
        return
    end

    local baseY = zone.Size.Y / 2
