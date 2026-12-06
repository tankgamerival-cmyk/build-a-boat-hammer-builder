    local origin = zone.CFrame * CFrame.new(offsetX, baseY, offsetZ)
    local placed = 0
    setStatus(string.format("Building %s • %d %s • clear plot checked", buildName, #blocks, item.name))

    for index, block in ipairs(blocks) do
        if state.destroyed or state.cancelled then
            setStatus(string.format("Stopped safely • placed %d/%d", placed, #blocks))
            return
        end
        if getEquippedHammer() ~= tool or tool.Parent ~= Player.Character then
            state.cancelled = true
            setStatus(string.format("Stopped: hammer unequipped • placed %d/%d", placed, #blocks))
            return
        end
        if not remote.Parent or not item.stock.Parent then
            setStatus(string.format("Stopped: game inventory/tool changed • placed %d/%d", placed, #blocks))
            return
        end
        local countNow = tonumber(item.stock.Value)
        local remaining = #blocks - index + 1
        if not countNow or countNow < remaining then
            setStatus(string.format("Stopped: inventory changed (need %d more) • placed %d/%d", remaining, placed, #blocks))
            return
        end

        local localCF = CFrame.new(block.x + offsetX, baseY + block.y, block.z + offsetZ)
            * CFrame.Angles(block.rx, block.ry, block.rz)
        local worldCF = zone.CFrame * localCF
        local zoneRelativeCF = zone.CFrame:ToObjectSpace(worldCF)
        local before = {}
        for _, existing in ipairs(blocksFolder:GetChildren()) do before[existing] = true end

        local ok, result = pcall(function()
            return remote:InvokeServer(
                item.name,
                countNow,
                zone,
                zoneRelativeCF,
                true,
                worldCF,
                false,
                false
            )
        end)
        if not ok then
            setStatus(string.format("Stopped: placement request errored • placed %d/%d", placed, #blocks))
            warn("[BABFT Autobuilder] BuildingTool request failed:", result)
            return
        end
        if result == false then
            setStatus(string.format("Stopped: server rejected placement • placed %d/%d", placed, #blocks))
            return
        end

        -- A non-false RemoteFunction return is not treated as proof of success.
        -- Continue only after the player's own placed-block folder shows this block.
        local observed
        local deadline = os.clock() + 0.9
        repeat
            observed = capturePlacedBlock(blocksFolder, before, item.name, worldCF.Position)
            if observed then break end
            task.wait(0.05)
        until os.clock() >= deadline or state.cancelled or state.destroyed
        if not observed then
            setStatus(string.format("Stopped: no placed block confirmed • placed %d/%d", placed, #blocks))
            return
        end
        placed = placed + 1
        if placed % 5 == 0 or placed == #blocks then
            setStatus(string.format("%s • %d/%d placed", buildName, placed, #blocks))
        end
        task.wait(0.16) -- Gentle sequential rate; no concurrent bursts.
    end
    setStatus(string.format("Done • %d static blocks placed in your plot", placed))
end

local function beginBuild()
    if state.building then return end
    if not getEquippedHammer() then
        setStatus("Hold your BuildingTool hammer first")
        return
    end
    state.building = true
    state.cancelled = false
    buildButton.Text = "BUILDING…"
    for _, button in pairs(state.choiceButtons) do button.Active = false end
    task.spawn(function()
        local ok, err = pcall(runBuild, state.selected)
        if not ok then
            warn("[BABFT Autobuilder] Build stopped safely:", err)
            setStatus("Stopped safely after an unexpected error; check output")
        end
        state.building = false
        if state.buildButton and state.buildButton.Parent then
            state.buildButton.Text = "BUILD SELECTED"
        end
        for _, button in pairs(state.choiceButtons) do
            if button and button.Parent then button.Active = true end
        end
        if not state.destroyed then refreshToolVisibility() end
    end)
end

table.insert(state.connections, buildButton.Activated:Connect(beginBuild))
table.insert(state.connections, Player.CharacterAdded:Connect(function(character)
    bindCharacter(character)
end))
if Player.Character then bindCharacter(Player.Character) end
refreshToolVisibility()
