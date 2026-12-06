state.buildButton = buildButton

local cancelButton = Instance.new("TextButton")
cancelButton.Name = "Stop"
cancelButton.Position = UDim2.fromOffset(12, 176)
cancelButton.Size = UDim2.new(1, -24, 0, 38)
cancelButton.BackgroundColor3 = Color3.fromRGB(73, 55, 62)
cancelButton.BorderSizePixel = 0
cancelButton.Text = "STOP BUILD"
cancelButton.TextColor3 = Color3.fromRGB(255, 225, 226)
cancelButton.Font = Enum.Font.GothamSemibold
cancelButton.TextSize = 13
cancelButton.Parent = panel
local cancelCorner = Instance.new("UICorner")
cancelCorner.CornerRadius = UDim.new(0, 9)
cancelCorner.Parent = cancelButton

table.insert(state.connections, cancelButton.Activated:Connect(function()
    if state.building then
        state.cancelled = true
        setStatus("Stopping after the current server request…")
    end
end))

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.Position = UDim2.fromOffset(12, 222)
statusLabel.Size = UDim2.new(1, -24, 0, 54)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Hold your BuildingTool hammer to open"
statusLabel.TextColor3 = Color3.fromRGB(190, 208, 225)
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 11
statusLabel.TextWrapped = true
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.Parent = panel
state.statusLabel = statusLabel

for name, button in pairs(state.choiceButtons) do
    button.BackgroundColor3 = name == state.selected
        and Color3.fromRGB(34, 119, 169)
        or Color3.fromRGB(43, 55, 73)
end

-- Blueprint points are measured in 2-stud cells relative to a plot-local origin.
-- All items deliberately use one ordinary block type selected from real inventory.
local function makeBlueprint(buildName)
    local blocks = {}
    local seen = {}
    local function addBlock(x, y, z, rx, ry, rz)
        local key = string.format("%.1f:%.1f:%.1f", x, y, z)
        if seen[key] then return end
        seen[key] = true
        blocks[#blocks + 1] = {
            x = x, y = y, z = z,
            rx = rx or 0, ry = ry or 0, rz = rz or 0,
        }
    end
    local function addLine(a, b)
        local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
        local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
        local segments = math.max(1, math.ceil(distance / 1.8))
        local angleX = math.atan2(dz, dy)
        for i = 0, segments do
            local t = i / segments
            addBlock(a[1] + dx * t, a[2] + dy * t, a[3] + dz * t, angleX, 0, 0)
        end
    end

    if buildName == "Hot Tub" then
        -- A low square basin: solid floor, two-block walls, raised rim.
        for x = -2, 2 do
            for z = -2, 2 do addBlock(x * 2, 1, z * 2) end
        end
        for x = -3, 3 do
            for z = -3, 3 do
                if math.abs(x) == 3 or math.abs(z) == 3 then
                    addBlock(x * 2, 3, z * 2)
                    addBlock(x * 2, 5, z * 2)
                end
            end
        end
    elseif buildName == "Futuristic Wheel" then
        -- Static upright polygonal wheel with a hub, radial spokes and feet.
        local centerY, radius, segments = 7, 5, 16
        for i = 0, segments - 1 do
            local angle = 2 * math.pi * i / segments
            addBlock(0, centerY + radius * math.cos(angle), radius * math.sin(angle), angle, 0, 0)
        end
        addBlock(0, centerY, 0)
        for i = 0, 7 do
            local angle = 2 * math.pi * i / 8
            for _, r in ipairs({1.6, 3.2}) do
                addBlock(0, centerY + r * math.cos(angle), r * math.sin(angle), angle, 0, 0)
            end
        end
        for _, z in ipairs({-2, 0, 2}) do addBlock(0, 1, z) end
        addLine({0, 2, -2}, {0, 5, 0})
        addLine({0, 2, 2}, {0, 5, 0})
    elseif buildName == "Bike" then
        -- Side-on static bicycle: two polygonal wheels, frame, seat and bars.
        local radius = 3
        for _, centerZ in ipairs({-4, 4}) do
            for i = 0, 11 do
                local angle = 2 * math.pi * i / 12
                addBlock(0, 4 + radius * math.cos(angle), centerZ + radius * math.sin(angle), angle, 0, 0)
            end
            addBlock(0, 4, centerZ)
        end
        local rear = {0, 4, -4}
        local crank = {0, 4, 0}
        local front = {0, 4, 4}
        local seatJoint = {0, 6, -1}
        local barJoint = {0, 6, 3}
        addLine(rear, crank)
        addLine(crank, front)
        addLine(rear, seatJoint)
        addLine(seatJoint, crank)
        addLine(crank, {0, 6, -1})
        addLine({0, 6, -1}, {0, 6.5, -1})
        addBlock(0, 6.8, -1)
        addLine(front, barJoint)
        addLine(barJoint, {0, 6, 4.5})
        addLine({0, 4, -0.5}, {1.6, 4, -0.5})
        addLine({0, 4, 0.5}, {-1.6, 4, 0.5})
    end
    return blocks
end

local function resolveTeam()
    -- TeamLeader is checked first because BABFT can represent ownership there.
    for _, teamName in ipairs({"blue", "black", "magenta", "green", "red", "white", "yellow"}) do
        local team = Teams:FindFirstChild(teamName)
        local leader = team and team:FindFirstChild("TeamLeader")
        if leader and leader:IsA("StringValue") and leader.Value == Player.Name then
            return team
        end
    end
    if Player.Team and Player.Team:IsA("Team") then return Player.Team end
    for _, team in ipairs(Teams:GetChildren()) do
        if team:IsA("Team") and team.TeamColor == Player.TeamColor then return team end
    end
    return nil
end

local function resolveOwnZone()
    local team = resolveTeam()
    if not team then return nil, "Could not identify your team; no blocks placed" end
    local candidates = {}
    local colorName = tostring(team.TeamColor)
    candidates[#candidates + 1] = colorName .. "Zone"
    if team.Name .. "Zone" ~= candidates[1] then
        candidates[#candidates + 1] = team.Name .. "Zone"
    end
    for _, name in ipairs(candidates) do
        local zone = Workspace:FindFirstChild(name)
        if zone and zone:IsA("BasePart") then return zone end
    end
    return nil, "Your team build zone was not found; no blocks placed"
end

local function findPrimaryPart(model)
    if model:IsA("BasePart") then return model end
    local primary = model:FindFirstChild("PPart", true)
    if primary and primary:IsA("BasePart") then return primary end
    if model:IsA("Model") and model.PrimaryPart then return model.PrimaryPart end
    return nil
end

local preferredNames = {
