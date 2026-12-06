local HammerAutobuilder = true
-- BABFT Hammer Autobuilder (standalone executor script)
-- Places only ordinary inventory blocks through the equipped BuildingTool RF.
-- No downloads, deletion, teleportation, painting, or server-authority bypass.
-- Builds are static block sculptures: the wheel/bike parts do not move or function.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Teams = game:GetService("Teams")
local Player = Players.LocalPlayer

if not Player then return end

-- Re-execution: stop the old worker and remove its UI/connections first.
local env = (type(getgenv) == "function" and getgenv()) or _G
local oldState = env.__BABFT_Hammer_Autobuilder
if oldState and type(oldState.cleanup) == "function" then
    pcall(oldState.cleanup)
end

local state = {
    destroyed = false,
    cancelled = false,
    building = false,
    selected = "Hot Tub",
    connections = {},
    characterConnections = {},
    character = nil,
    gui = nil,
    statusLabel = nil,
    buildButton = nil,
    choiceButtons = {},
}
env.__BABFT_Hammer_Autobuilder = state

local function disconnectList(list)
    for _, connection in ipairs(list) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(list)
end

local function cleanup()
    if state.destroyed then return end
    state.destroyed = true
    state.cancelled = true
    disconnectList(state.characterConnections)
    disconnectList(state.connections)
    if state.gui then
        pcall(function() state.gui:Destroy() end)
        state.gui = nil
    end
end
state.cleanup = cleanup

local function setStatus(text)
    if state.statusLabel and state.statusLabel.Parent then
        state.statusLabel.Text = tostring(text)
    end
end

local function getEquippedHammer()
    local character = Player.Character
    if not character then return nil end
    local tool = character:FindFirstChild("BuildingTool")
    if tool and tool:IsA("Tool") then return tool end
    return nil
end

local function refreshToolVisibility()
    if state.destroyed then return end
    local equipped = getEquippedHammer() ~= nil
    if state.gui then state.gui.Enabled = equipped end
    if not equipped and state.building then
        state.cancelled = true
        setStatus("Stopped: BuildingTool was unequipped")
    end
end

local function bindCharacter(character)
    disconnectList(state.characterConnections)
    state.character = character
    if character then
        table.insert(state.characterConnections, character.ChildAdded:Connect(function(child)
            if child.Name == "BuildingTool" then task.defer(refreshToolVisibility) end
        end))
        table.insert(state.characterConnections, character.ChildRemoved:Connect(function(child)
            if child.Name == "BuildingTool" then task.defer(refreshToolVisibility) end
        end))
    end
    refreshToolVisibility()
end

-- UI: compact, touch-sized controls, enabled only while the hammer is held.
local playerGui = Player:FindFirstChildOfClass("PlayerGui") or Player:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name = "BABFT_Hammer_Autobuilder"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Enabled = false
gui.Parent = playerGui
state.gui = gui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -12)
panel.Size = UDim2.fromOffset(304, 286)
panel.BackgroundColor3 = Color3.fromRGB(22, 28, 40)
panel.BorderSizePixel = 0
panel.Parent = gui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 14)
panelCorner.Parent = panel
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(74, 103, 139)
panelStroke.Thickness = 1.3
panelStroke.Parent = panel

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Position = UDim2.fromOffset(12, 8)
title.Size = UDim2.new(1, -24, 0, 28)
title.BackgroundTransparency = 1
title.Text = "HAMMER AUTOBUILDER"
title.TextColor3 = Color3.fromRGB(232, 242, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local subtitle = Instance.new("TextLabel")
subtitle.Position = UDim2.fromOffset(12, 35)
subtitle.Size = UDim2.new(1, -24, 0, 23)
subtitle.BackgroundTransparency = 1
subtitle.Text = "Static block builds • uses your inventory"
subtitle.TextColor3 = Color3.fromRGB(159, 178, 201)
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 11
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = panel

local options = {"Hot Tub", "Futuristic Wheel", "Bike"}
local choiceWidth = 88
for index, choice in ipairs(options) do
    local button = Instance.new("TextButton")
    button.Name = choice:gsub("%s", "") .. "Choice"
    button.Position = UDim2.fromOffset(12 + (index - 1) * 94, 66)
    button.Size = UDim2.fromOffset(choiceWidth, 44)
    button.BackgroundColor3 = Color3.fromRGB(43, 55, 73)
    button.BorderSizePixel = 0
    button.Text = choice
    button.TextWrapped = true
    button.TextColor3 = Color3.fromRGB(218, 229, 243)
    button.Font = Enum.Font.GothamSemibold
    button.TextSize = 11
    button.AutoButtonColor = true
    button.Parent = panel
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 9)
    corner.Parent = button
    state.choiceButtons[choice] = button
    table.insert(state.connections, button.Activated:Connect(function()
        if state.building then return end
        state.selected = choice
        for name, choiceButton in pairs(state.choiceButtons) do
            choiceButton.BackgroundColor3 = name == choice
                and Color3.fromRGB(34, 119, 169)
                or Color3.fromRGB(43, 55, 73)
        end
        setStatus("Selected " .. choice .. " • all blocks must be in stock")
    end))
end

local buildButton = Instance.new("TextButton")
buildButton.Name = "Build"
buildButton.Position = UDim2.fromOffset(12, 120)
buildButton.Size = UDim2.new(1, -24, 0, 48)
buildButton.BackgroundColor3 = Color3.fromRGB(25, 151, 107)
buildButton.BorderSizePixel = 0
buildButton.Text = "BUILD SELECTED"
buildButton.TextColor3 = Color3.new(1, 1, 1)
buildButton.Font = Enum.Font.GothamBold
buildButton.TextSize = 15
buildButton.Parent = panel
local buildCorner = Instance.new("UICorner")
buildCorner.CornerRadius = UDim.new(0, 10)
buildCorner.Parent = buildButton
