-- adm_autotrade_v2.lua
-- Revised receiver-only Lua script for ordinary incoming trade requests.
-- No captcha, scam-warning, trade-exclusion, anti-AFK or integrity bypass.
-- Final trade acceptance and server completion remain manual.
-- This is not a fix for a platform security restriction.
local CONFIG = {
    MASTER_ENABLED = true,
    RECEIVERS = {
        bigstar19902 = true,
        bigstar19903 = true,
        bigstar1991 = true,
    },
    AUTO_ACCEPT = { enabled = true },
    WINTERHUB = { enabled = true, heartbeat = 5 },
    DEBUG = true,
}
if not CONFIG.MASTER_ENABLED then return end
local function log(...)
    if CONFIG.DEBUG then print("[AutoTrade V2]", ...) end
end
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local deadline = os.clock() + 30
while not Players.LocalPlayer and os.clock() < deadline do task.wait(0.25) end
local player = Players.LocalPlayer
if not player then warn("[AutoTrade V2] LocalPlayer unavailable"); return end
if not CONFIG.RECEIVERS[string.lower(player.Name)] then
    log("Not a configured receiver"); return
end
local guard = "__adm_autotrade_v2_" .. tostring(player.UserId)
local env = type(getgenv) == "function" and getgenv() or _G
if env[guard] then return end
env[guard] = true
local function fail(reason)
    warn("[AutoTrade V2] " .. tostring(reason))
    env[guard] = nil
end
-- Bounded lookup: no unbounded WaitForChild or repeated modification of game state.
local function bounded(fn, timeout)
    local done, ok, value = false, false, nil
    task.spawn(function()
        ok, value = pcall(fn)
        done = true
    end)
    local untilTime = os.clock() + timeout
    while not done and os.clock() < untilTime do task.wait(0.25) end
    if not done then return false, "initialization timed out" end
    return ok, value
end
log("Waiting for game load")
local loadDeadline = os.clock() + 45
while not game:IsLoaded() and os.clock() < loadDeadline do task.wait(0.25) end
if not game:IsLoaded() then fail("Game load timed out"); return end
local module = game.ReplicatedStorage:WaitForChild("Fsys", 15)
if not module then fail("Fsys unavailable"); return end
local ok, fsys = bounded(function() return require(module) end, 15)
if not ok or type(fsys) ~= "table" or type(fsys.load) ~= "function" then
    fail("Fsys initialization failed: " .. tostring(fsys)); return
end
local load = fsys.load
local uiOK, ui = bounded(function() return load("UIManager") end, 15)
if not uiOK or type(ui) ~= "table" then fail("UIManager unavailable"); return end
local dialogDeadline = os.clock() + 15
while (not ui.apps or not ui.apps.DialogApp) and os.clock() < dialogDeadline do
    task.wait(0.25)
end
local dialog = ui.apps and ui.apps.DialogApp
if not dialog then fail("DialogApp unavailable"); return end
local enabled = CONFIG.AUTO_ACCEPT.enabled
local completed = false
-- Do not override any scam, captcha, fairness, exclusion or other safeguards.
-- Only answer the ordinary trade-request dialog; all other dialogs are untouched.
if enabled then
    local promiseOK, Promise = bounded(function() return load("package:Promise") end, 10)
    if not promiseOK or type(Promise) ~= "table" or type(Promise.resolve) ~= "function" then
        fail("Promise module unavailable"); return
    end
    local mt = getmetatable(dialog)
    local cls = type(mt) == "table" and mt.__index
    if type(cls) ~= "table" or type(cls.dialog) ~= "function" then
        fail("Unsupported dialog interface"); return
    end
    local original = cls.dialog
    local hookOK, hookErr = pcall(function()
        cls.dialog = function(self, opts, ...)
            if enabled and not completed and self == dialog and
                type(opts) == "table" and opts.handle == "trade_request" then
                log("Ordinary incoming trade request accepted; review trade manually")
                local p = Promise.resolve("Accept")
                if opts.yields or opts.yields == nil then return p:expect() end
                return p
            end
            return original(self, opts, ...)
        end
    end)
    if not hookOK then fail("Dialog hook unavailable: " .. tostring(hookErr)); return end
end
log("Receiver ready; all security dialogs and final trade confirmations remain manual")
local guiParent = player:WaitForChild("PlayerGui", 15)
if not guiParent then
    enabled = false
    fail("PlayerGui unavailable"); return
end
local gui = Instance.new("ScreenGui")
gui.Name = "EXAUD_AutoTradeV2"
gui.ResetOnSpawn = false
gui.Parent = guiParent
local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(220, 48)
button.Position = UDim2.new(0, 10, 0.5, 0)
button.TextWrapped = true
button.TextSize = 14
button.Text = "Verify all trades before next server"
button.Parent = gui
local file = player.Name .. "_winteraddons.json"
local armed = false
local function publish(status)
    if not CONFIG.WINTERHUB.enabled or type(writefile) ~= "function" then return false end
    local good, err = pcall(function()
        writefile(file, HttpService:JSONEncode({
            status = status, ts = os.time()
        }))
    end)
    if not good then warn("[AutoTrade V2] Status write failed: " .. tostring(err)) end
    return good
end
button.Activated:Connect(function()
    if completed then return end
    if not armed then
        armed = true
        button.Text = "Confirm: ALL items received, next server"
        return
    end
    -- Only a human verification of the entire server's transfers can mark it done.
    if publish("completed") then
        completed = true
        enabled = false
        button.Text = "Completed signal written"
    else
        armed = false
        button.Text = "Status write failed; verify again"
    end
end)
if CONFIG.WINTERHUB.enabled then
    if type(writefile) ~= "function" then
        warn("[AutoTrade V2] WinterHub workspace write unavailable")
    else
        task.spawn(function()
            while not completed do
                publish("active")
                task.wait(math.max(1, CONFIG.WINTERHUB.heartbeat))
            end
        end)
    end
end
-- No idle-only completion, no automatic final confirmation, no retry of security blocks.
