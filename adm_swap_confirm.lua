-- adm_swap_confirm.lua
-- WinterHub Swap task-done adapter. Manual verification only.
-- Does not initiate, accept or confirm trades, bypass warnings, or read cookies.
-- Run only on sender packages. Keep receiving accounts outside Swap.
local CONFIG = {
    retire_group = "done",
    receivers = {"bigstar19902", "bigstar19903", "bigstar1991"},
}
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
if not player then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    player = Players.LocalPlayer
end
if not player then return end
for _, name in ipairs(CONFIG.receivers) do
    if string.lower(player.Name) == string.lower(name) then
        warn("[Swap] Receiver account protected. No rotation signal.")
        return
    end
end
if type(writefile) ~= "function" then
    warn("[Swap] Workspace writefile is unavailable.")
    return
end
local playerGui = player:WaitForChild("PlayerGui")
local existing = playerGui:FindFirstChild("EXAUD_SwapConfirm")
if existing then return end
local gui = Instance.new("ScreenGui")
gui.Name = "EXAUD_SwapConfirm"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = playerGui
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(280, 260)
frame.Position = UDim2.new(0, 12, 0.5, -130)
frame.BackgroundColor3 = Color3.fromRGB(24, 32, 31)
frame.Parent = gui
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Parent = frame
local function label(str, height)
    local obj = Instance.new("TextLabel")
    obj.Size = UDim2.new(1, -12, 0, height)
    obj.BackgroundTransparency = 1
    obj.TextColor3 = Color3.fromRGB(245, 245, 245)
    obj.TextWrapped = true
    obj.TextSize = 14
    obj.Text = str
    obj.Parent = frame
    return obj
end
local function button(str, callback)
    local obj = Instance.new("TextButton")
    obj.Size = UDim2.new(1, -12, 0, 30)
    obj.BackgroundColor3 = Color3.fromRGB(42, 76, 62)
    obj.TextColor3 = Color3.fromRGB(255, 255, 255)
    obj.TextSize = 14
    obj.Text = str
    obj.Parent = frame
    obj.Activated:Connect(callback)
    return obj
end
label("WinterHub Swap | " .. player.Name, 24)
local status = label("Complete trades normally. Verify ALL intended items were received, then select receiver.", 48)
local selected = nil
local armed = false
local sent = false
local final
for _, name in ipairs(CONFIG.receivers) do
    local receiver = name
    button(receiver, function()
        if sent then return end
        selected = receiver
        armed = false
        final.Text = "Verify all items received"
        status.Text = "Selected: " .. receiver .. ". Check trade history and received items."
    end)
end
final = button("Verify all items received", function()
    if sent then return end
    if not selected then
        status.Text = "Select the actual receiver first."
        return
    end
    if not armed then
        armed = true
        final.Text = "Confirm DONE & rotate"
        status.Text = "Confirm only if ALL intended trades succeeded. This sends the task-done signal."
        return
    end
    local ok, err = pcall(function()
        writefile(player.Name .. "_winterswap.json",
            HttpService:JSONEncode({group = CONFIG.retire_group, ts = os.time()}))
    end)
    if not ok then
        armed = false
        final.Text = "Verify all items received"
        status.Text = "Write failed. No confirmed signal. Check workspace."
        warn("[Swap] " .. tostring(err))
        return
    end
    sent = true
    final.Text = "Signal written"
    status.Text = "DONE signal saved. Await WinterHub. Do not repeat."
end)
-- No timer-based completion: a failed, cancelled or incomplete trade must not retire an account.
