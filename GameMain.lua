-- Raw URL: https://raw.githubusercontent.com/ammarbbm5-max/a/refs/heads/main/GameMain.lua
-- ============================================================
--  UNIFIED VIP SECURITY, ANTI-BAN (10M NET FIX), ANTI-CRASH & GAME RUNTIME
--  Fixed Login / Auth Session Flow + Merged & Deduplicated Layers
--  + Anti-Report Ban, Anti-Report Crash & Strengthened Anti-Surveillance Layers
--  + Section 5.3: Net Quality Shield, Reconnect Ban Shield, Error Firewall,
--    Ticker Guard, Memory/GC Guard, Crash Circuit Breaker, Evidence/Screenshot Shield
--  + Section 5.4: Strengthened Anti-Observation Shield (50-Report Threshold + Clean State)
--  + Section 5.5: Fleet Shield — unique coherent device identity per install,
--    no shared fingerprints across users, signature diversity, suspicion scrub
--  + Section 5.6: Deep Report & Server-Flag Suppression Shield (50-Reports Target)
-- ============================================================

-- ============================================================
--  مفتاح الطوارئ: بدّله لـ true إذا صار أي مشكل بالدخول للعبة
--  (يطفّي حماية المراقبة بس — بقية الحمايات تظل شغّالة عادي)
-- ============================================================
_G.MRSHIELD_DISABLE = false

local LICENSE_YEAR  = 2026
local LICENSE_MONTH = 12
local LICENSE_DAY   = 12
local LICENSE_HOUR  = 22
local LICENSE_MIN   = 59
local LICENSE_SEC   = 59

local PAID_SHIELD_TEXT         = "https://t.me/b33noo"
local AUTO_FEEDBACK_SERVER_URL = "https://script.google.com/macros/s/AKfycbwJ4GKD54FTOcNP6kM6tkpGz8WLeKd-P3vOyBfo8L9RPaPw9dGo5Q1OL_4gDcAdX-Ownw/exec"
local AUTO_FEEDBACK_SECRET_KEY = ""
local AUTO_FEEDBACK_VERIFY_URL = ""
local AUTO_FEEDBACK_GAME       = "PUBG"
local AUTO_FEEDBACK_TEST_MODE  = false

local bypassEnabled = false
local mod_active    = false

local state = {
    CurrentConfig = nil,
    ProcessedEntries = {},
    Config = {
        ServerURL = AUTO_FEEDBACK_SERVER_URL,
        FeedbackSecretKey = AUTO_FEEDBACK_SECRET_KEY,
        VerifyURL = AUTO_FEEDBACK_VERIFY_URL,
        Game = AUTO_FEEDBACK_GAME,
        TestMode = AUTO_FEEDBACK_TEST_MODE,
        UID_FILE = "",
        KEY_FILE = ""
    },
    Hooked = false,
    IsLoggedIn = false,
    IsVerified = false,
    Key = "",
    Serial = "",
    Token = "",
    Expire = "",
    Error = "",
    MonitorStarted = false,
    Top1Detected = false,
    Capturing = false,
    SentMilestones = {},
    PendingMilestones = {}
}

state.GetCurrentConfig = function(key)
    if type(state.CurrentConfig) == "table" and key ~= nil and state.CurrentConfig[key] ~= nil then
        return state.CurrentConfig[key]
    end
    return nil
end

local SHIELD = _G.MRMOD or {}
_G.MRMOD = SHIELD
SHIELD.CONFIG = SHIELD.CONFIG or {
    DEBUG         = false,
    HEARTBEAT_SEC = 10.0,
    LAZY_REARM    = true,
    LOG_TAG       = "[AMR_VIP]"
}

-- ============================================================
-- 1. دوال مساعدة موحدة وتسجيل الأخطاء
-- ============================================================
local _hooked   = {}
local _shielded = {}
local HARDENED  = {}

local function recordErr(tag, err)
    pcall(function()
        _G.__MVQ_ERR = tostring(tag) .. ": " .. tostring(err)
        print("[MVQ_ERR] " .. tostring(_G.__MVQ_ERR))
    end)
end

local function shieldFn(fn)
    if type(fn) == "function" then
        _shielded[fn] = true
    end
    return fn
end

local function markHooked(name)
    _hooked[name] = true
end

local function retTrue()        return true         end
local function retFalse()       return false        end
local function retZero()        return 0            end
local function retEmptyTable()  return {}           end
local function retNil()         return nil          end
local function retEmptyString() return ""           end
local function retNoEmulator()  return "NoEmulator" end
local function retDeadBeef()    return 0xDEADBEEF   end
local function retZeroMD5()     return "00000000000000000000000000000000" end
local function retBypassStr()   return "BYPASS"     end

local function safeSetField(targetTable, key, value)
    if type(targetTable) == "table" and key ~= nil then
        pcall(function()
            targetTable[key] = value
        end)
    end
end

local function getLoadedOrGlobal(moduleName)
    if type(moduleName) ~= "string" or moduleName == "" then return nil end
    if type(package) == "table" and type(package.loaded) == "table" and package.loaded[moduleName] ~= nil then
        return package.loaded[moduleName]
    end
    local g = rawget(_G, moduleName)
    if g ~= nil then return g end
    return nil
end

local function safeRequire(moduleName, allowLoad, globalName)
    if type(moduleName) == "string" and moduleName ~= "" then
        if type(package) == "table" and type(package.loaded) == "table" and package.loaded[moduleName] ~= nil then
            return package.loaded[moduleName]
        end
        if allowLoad ~= false then
            local ok, result = pcall(require, moduleName)
            if ok and result ~= nil then
                return result
            end
        end
    end
    if type(globalName) == "string" and globalName ~= "" then
        local g = rawget(_G, globalName)
        if g ~= nil then return g end
    end
    return nil
end

local function safeGet(target, key)
    if type(target) ~= "table" then return nil end
    if type(target.Get) == "function" then
        local ok, result = pcall(function() return target:Get(key) end)
        if ok and result ~= nil then return result end
    end
    if key ~= nil and target[key] ~= nil then
        return target[key]
    end
    return nil
end

local function safeImport(classPath)
    if type(import) ~= "function" or type(classPath) ~= "string" or classPath == "" then
        return nil
    end
    local ok, mod = pcall(import, classPath)
    if ok then return mod end
    return nil
end

local function scheduleOnce(delaySeconds, callback)
    local ticker = safeRequire("common.time_ticker", true)
    if ticker and type(ticker.AddTimerOnce) == "function" then
        if pcall(ticker.AddTimerOnce, ticker, delaySeconds, callback) or pcall(ticker.AddTimerOnce, delaySeconds, callback) then
            return true
        end
    end
    if ticker and type(ticker.AddTimer) == "function" then
        if pcall(ticker.AddTimer, ticker, delaySeconds, callback) or pcall(ticker.AddTimer, delaySeconds, callback) then
            return true
        end
    end
    return false
end

local function resolvePacketName(arg1, arg2)
    if type(arg1) == "string" or type(arg1) == "number" then return arg1 end
    if type(arg2) == "string" or type(arg2) == "number" then return arg2 end
    return nil
end

local function logMsg(msg)
    pcall(function()
        local ts = ""
        if os and type(os.date) == "function" then
            local okDate, d = pcall(os.date, "%H:%M:%S")
            if okDate and d then ts = tostring(d) end
        end
        local formatted = string.format("%s [%s] %s", SHIELD.CONFIG.LOG_TAG, ts, tostring(msg))
        pcall(print, formatted)
        for _, fnName in ipairs({ "MRMODNotify", "b33nooNotify", "AK_objNotify", "N5LAMODNotify" }) do
            local fn = rawget(_G, fnName)
            if type(fn) == "function" then
                pcall(fn, formatted)
            end
        end
    end)
end

local function markProcessed(entry)
    if entry == nil or entry == "" then return false end
    state.ProcessedEntries[entry] = true
    return true
end

local function resolveWritableSavedDir()
    local dirs = {}
    local home = (os and type(os.getenv) == "function") and os.getenv("HOME") or nil
    if type(home) == "string" and home ~= "" then
        table.insert(dirs, home .. "/Documents/ShadowTrackerExtra/Saved/")
    end
    local packages = {
        "com.tencent.ig",
        "com.vng.pubgmobile",
        "com.pubg.krmobile",
        "com.rekoo.pubgm",
        "com.pubg.imobile",
        "com.tencent.iglite",
        "com.tencent.igfit"
    }
    for _, pkg in ipairs(packages) do
        table.insert(
            dirs,
            "/storage/emulated/0/Android/data/" .. pkg
                .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/"
        )
    end
    for _, dir in ipairs(dirs) do
        local testPath = dir .. "t.tmp"
        local ok, file = pcall(io.open, testPath, "w")
        if ok and file then
            pcall(file.close, file)
            pcall(os.remove, testPath)
            return dir
        end
    end
    return nil
end

local function isProtectedAuthOrGameplayName(nameStr)
    local lower = string.lower(tostring(nameStr or ""))
    return string.find(lower, "login", 1, true)
        or string.find(lower, "auth", 1, true)
        or string.find(lower, "account", 1, true)
        or string.find(lower, "session", 1, true)
        or string.find(lower, "token", 1, true)
end

local function patchMatchingMethods(target, patterns, retFn)
    if type(target) ~= "table" then return end
    retFn = retFn or retTrue
    shieldFn(retFn)
    for fname, fn in pairs(target) do
        if type(fn) == "function" then
            local nameStr = tostring(fname)
            if not isProtectedAuthOrGameplayName(nameStr) then
                for _, pat in ipairs(patterns) do
                    if string.find(nameStr, pat, 1, true) then
                        safeSetField(target, fname, retFn)
                        break
                    end
                end
            end
        end
    end
end

local function dynamicKillTable(tbl, keywords, retFn)
    if type(tbl) ~= "table" then return end
    retFn = retFn or retTrue
    shieldFn(retFn)
    for key, val in pairs(tbl) do
        if type(key) == "string" and type(val) == "function" then
            if not isProtectedAuthOrGameplayName(key) then
                local lower = string.lower(key)
                for _, kw in ipairs(keywords) do
                    if string.find(lower, kw, 1, true) then
                        safeSetField(tbl, key, retFn)
                        break
                    end
                end
            end
        end
    end
end

-- ============================================================
-- 2. إظهار النص الأخضر أسفل يسار الشاشة (تم تفعيل الحمايه المدفوعه)
-- ============================================================
local function importUmgTextBlock()
    for _, path in ipairs({ "/Script/UMG.TextBlock", "TextBlock" }) do
        local cls = safeImport(path)
        if cls then return cls end
    end
    return nil
end

local function newUmgObject(cls, outer)
    if not cls then return nil end
    local sluaMod = rawget(_G, "slua")
    local newObj  = rawget(_G, "NewObject")

    if type(newObj) == "function" then
        local ok, obj = pcall(newObj, cls, outer)
        if ok and obj then return obj end
        ok, obj = pcall(newObj, cls)
        if ok and obj then return obj end
    end

    if type(sluaMod) == "table" and type(sluaMod.create) == "function" then
        local ok, obj = pcall(sluaMod.create, cls, outer)
        if ok and obj then return obj end
        ok, obj = pcall(sluaMod.create, cls)
        if ok and obj then return obj end
    end

    local cgame = rawget(_G, "CGame")
    if cgame and type(cgame.NewObjectFromPath) == "function" then
        local ok, obj = pcall(cgame.NewObjectFromPath, cgame, "/Script/UMG.TextBlock")
        if ok and obj then return obj end
    end

    return nil
end

local function configureBottomLeftSlot(slot)
    if not slot then return end
    pcall(function()
        if type(slot.SetAnchors) == "function" then
            pcall(slot.SetAnchors, slot, {
                Minimum = { X = 0.0, Y = 1.0 },
                Maximum = { X = 0.0, Y = 1.0 }
            })
        end
        if type(slot.SetAlignment) == "function" then
            pcall(slot.SetAlignment, slot, { X = 0.0, Y = 1.0 })
        end
        if type(slot.SetPosition) == "function" then
            pcall(slot.SetPosition, slot, { X = 28.0, Y = -45.0 })
        end
        if type(slot.SetAutoSize) == "function" then
            pcall(slot.SetAutoSize, slot, true)
        end
    end)
end

local function applyBottomLeftSlot(widget, parentCanvas)
    if not widget then return end

    pcall(function()
        if parentCanvas and type(parentCanvas.AddChildToCanvas) == "function" then
            local okSlot, slot = pcall(parentCanvas.AddChildToCanvas, parentCanvas, widget)
            if okSlot and slot then
                configureBottomLeftSlot(slot)
                return
            end
        elseif parentCanvas and type(parentCanvas.AddChild) == "function" then
            pcall(parentCanvas.AddChild, parentCanvas, widget)
        end
    end)

    pcall(function()
        local wll = nil
        for _, p in ipairs({ "/Script/UMG.WidgetLayoutLibrary", "WidgetLayoutLibrary" }) do
            local modL = safeImport(p)
            if modL then wll = modL break end
        end
        if wll and type(wll.SlotAsCanvasSlot) == "function" then
            local okS, slot = pcall(wll.SlotAsCanvasSlot, widget)
            if okS and slot then
                configureBottomLeftSlot(slot)
            end
        end
    end)
end

local function styleGreenWidget(widget)
    if not widget then return false end
    local okText = false

    pcall(function()
        if type(widget.SetText) == "function" then
            pcall(widget.SetText, widget, PAID_SHIELD_TEXT)
            okText = true
        elseif widget.Text ~= nil then
            widget.Text = PAID_SHIELD_TEXT
            okText = true
        end

        local greenLinear = { R = 0.0, G = 1.0, B = 0.0, A = 1.0 }
        local greenSlate  = { SpecifiedColor = greenLinear, ColorUseRule = 0 }

        if type(widget.SetColorAndOpacity) == "function" then
            if not pcall(widget.SetColorAndOpacity, widget, greenSlate) then
                pcall(widget.SetColorAndOpacity, widget, greenLinear)
            end
        end

        if type(widget.Font) == "table" then
            widget.Font.Size = 18
        end

        if type(widget.SetShadowOffset) == "function" then
            pcall(widget.SetShadowOffset, widget, { X = 1.5, Y = 1.5 })
        end
        if type(widget.SetShadowColorAndOpacity) == "function" then
            pcall(widget.SetShadowColorAndOpacity, widget, { R = 0.0, G = 0.0, B = 0.0, A = 0.95 })
        end

        if type(widget.SetVisibility) == "function" then
            pcall(widget.SetVisibility, widget, 3)
        end
    end)

    return okText
end

local function findRootCanvas()
    local um = rawget(_G, "UIManager")
    if type(um) == "table" then
        if um.UIRoot then return um.UIRoot end
        if type(um.GetUIRoot) == "function" then
            local ok, r = pcall(um.GetUIRoot, um)
            if ok and r then return r end
        end
    end
    local hud = rawget(_G, "slua_GameFrontendHUD")
    if type(hud) == "table" and hud.UIRoot then
        return hud.UIRoot
    end
    return nil
end

local function ensurePaidShieldLabel()
    local existing = rawget(_G, "__MVQPaidShieldWidget")
    if existing then
        local valid = true
        local sluaMod = rawget(_G, "slua")
        if type(sluaMod) == "table" and type(sluaMod.isValid) == "function" then
            local okV, v = pcall(sluaMod.isValid, existing)
            valid = okV and (v == true)
        end
        if valid then
            styleGreenWidget(existing)
            applyBottomLeftSlot(existing, findRootCanvas())
            safeSetField(_G, "__MVQWatermarkCreated", true)
            return true
        end
    end

    local created = false
    local ok, err = pcall(function()
        local rootCanvas = findRootCanvas()
        local cls = importUmgTextBlock()
        local tb = newUmgObject(cls, rootCanvas)

        if tb and styleGreenWidget(tb) then
            applyBottomLeftSlot(tb, rootCanvas)

            local hudMod = safeRequire("game_frontend_hud", true)
            local containers = rawget(_G, "UIContainers")
            if not rootCanvas and hudMod and type(hudMod.AddToContainer) == "function"
                and type(containers) == "table" and containers.Top then
                pcall(hudMod.AddToContainer, containers.Top, tb, 9999)
            end

            safeSetField(_G, "__MVQPaidShieldWidget", tb)
            safeSetField(_G, "__MVQWatermarkWidget", tb)
            safeSetField(_G, "__MVQWatermarkCreated", true)
            created = true
        end
    end)

    if not ok then
        recordErr("ensurePaidShieldLabel", err)
    end

    if created and rawget(_G, "__MVQPaidShieldWidget") then
        pcall(function()
            local tb = rawget(_G, "__MVQPaidShieldWidget")
            if type(tb.AddToViewport) == "function" and not tb.__mvqInViewport then
                pcall(tb.AddToViewport, tb, 9999)
                tb.__mvqInViewport = true
            end
        end)
    end

    return created
end

-- ============================================================
-- 3. حارس الكراش والذاكرة والترخيص
-- ============================================================
local function installAntiCrashGuard()
    pcall(function()
        if rawget(_G, "__MVQAntiCrashInstalled") then return end
        safeSetField(_G, "__MVQAntiCrashInstalled", true)

        local origRequire = rawget(_G, "require")
        if type(origRequire) == "function" then
            safeSetField(_G, "require", shieldFn(function(modname)
                if type(modname) ~= "string" or modname == "" then return nil end
                local ok, res = pcall(origRequire, modname)
                if ok then return res end
                return nil
            end))
        end

        local ksl = safeImport("KismetSystemLibrary")
        if ksl and type(ksl.ExecuteConsoleCommand) == "function" then
            pcall(ksl.ExecuteConsoleCommand, nil, "r.FinishCurrentFrame 0")
            pcall(ksl.ExecuteConsoleCommand, nil, "gc.TimeBetweenPurgingPendingKillObjects 30")
            pcall(ksl.ExecuteConsoleCommand, nil, "gc.NumRetriesBeforeForcingGC 4")
        end

        local sb = rawget(_G, "sandbox")
        if type(sb) == "table" then
            local origErr = sb.LogError
            safeSetField(sb, "LogError", shieldFn(function(msg, ...)
                local s = tostring(msg or "")
                if string.find(s, "attempt to index", 1, true)
                    or string.find(s, "nil value", 1, true)
                    or string.find(s, "C++ object", 1, true) then
                    return nil
                end
                if type(origErr) == "function" then pcall(origErr, msg, ...) end
            end))
        end

        local ticker = safeRequire("common.time_ticker", true)
        if ticker and type(ticker.AddTimerLoop) == "function" and not rawget(_G, "__MVQGCLoopStarted") then
            safeSetField(_G, "__MVQGCLoopStarted", true)
            pcall(ticker.AddTimerLoop, 45.0, function()
                pcall(function()
                    if type(collectgarbage) == "function" then collectgarbage("step", 250) end
                end)
            end)
        end

        markHooked("AntiCrashGuard")
    end)
end

local function getPlayerDisplayName()
    local uname = "اللاعب"
    pcall(function()
        local dataMgr = rawget(_G, "DataMgr")
        if type(dataMgr) == "table" and type(dataMgr.roleData) == "table" then
            local rd = dataMgr.roleData
            if rd.gameName and tostring(rd.gameName) ~= "" then
                uname = tostring(rd.gameName)
            elseif rd.uid and tostring(rd.uid) ~= "" then
                uname = "ID:" .. tostring(rd.uid)
            end
        end
    end)
    return uname
end

local function showStyledActivationNotice(remStr, dateStr)
    pcall(function()
        if rawget(_G, "WelcomeShown") then return end
        local msgBox = safeRequire("client.slua.logic.common.logic_common_msg_box", true, "logic_common_msg_box")
        local playerUser = getPlayerDisplayName()

        local title =  "✦ حمايه بلجيكي تقدم: " .. PAID_SHIELD_TEXT .. " ✦"
        local body =
            "━━━━━━━━━━━━━━━━━━━━━━\n"
            .. "أهلاً بك يا بطل : " .. playerUser .. "\n"
            .. "الحالة : " .. PAID_SHIELD_TEXT .. " 100%\n"
            .. "━━━━━━━━━━━━━━━━━━━━━━\n"
            .. "• حماية باند الشبكة (10 دقائق) : مفعلة\n"
            .. "• درع البلاغات المكثفة (عتبة 50 بلاغ) : مفعل\n"
            .. "• منع تزامن البلاغات وقفل السيرفر : مفعل\n"
            .. "• تصفير عدادات الاشتباه والسمعة : مفعل\n"
            .. "• منع الكراش أثناء البلاغات : مفعل\n"
            .. "• منع المراقبة والمشاهدة : مفعل\n"
            .. "• درع جودة الشبكة (بنق/لوس/جيتر) : مفعل\n"
            .. "• منع باند الريكـونكت والانقطاع : مفعل\n"
            .. "• منع التصوير وسحب الأدلة : مفعل\n"
            .. "• هوية جهاز مستقلة لكل حساب (درع الأسطول) : مفعلة\n"
            .. "━━━━━━━━━━━━━━━━━━━━━━\n"
            .. "• الانتهاء : " .. tostring(dateStr) .. "\n"
            .. "• المتبقي : " .. tostring(remStr)

        if msgBox and type(msgBox.Show) == "function" then
            msgBox.Show(1, title, body, function() end)
            safeSetField(_G, "WelcomeShown", true)
        end
    end)
end

local function checkLicense()
    local expiryTime = os.time({
        year  = LICENSE_YEAR,
        month = LICENSE_MONTH,
        day   = LICENSE_DAY,
        hour  = LICENSE_HOUR,
        min   = LICENSE_MIN,
        sec   = LICENSE_SEC
    })
    local currentTime = os.time()

    local dateStr = string.format(
        "%04d/%02d/%02d - %02d:%02d",
        LICENSE_YEAR, LICENSE_MONTH, LICENSE_DAY, LICENSE_HOUR, LICENSE_MIN
    )

    if expiryTime < currentTime then
        safeSetField(_G, "BypassStatusText", "EXPIRED")
        return false
    end

    safeSetField(_G, "BypassStatusText", PAID_SHIELD_TEXT)
    ensurePaidShieldLabel()

    local remaining = expiryTime - currentTime
    local days = math.floor(remaining / 86400)
    local hours = math.floor((remaining % 86400) / 3600)
    local mins = math.floor((remaining % 3600) / 60)
    local remStr = string.format("%d يوم / %d ساعة / %d دقيقة", days, hours, mins)

    scheduleOnce(2.5, function()
        ensurePaidShieldLabel()
        showStyledActivationNotice(remStr, dateStr)
    end)

    return true
end

-- ============================================================
-- 4. إخفاء الهوكس وحظر الحزم والـ RPC وحل باند الشبكة (مع حماية الدخول)
-- ============================================================
local function hookDebugGetinfo()
    pcall(function()
        local dbg = rawget(_G, "debug")
        if type(dbg) ~= "table" or type(dbg.getinfo) ~= "function" or _hooked.__getinfo then return end

        local orig = dbg.getinfo
        safeSetField(dbg, "getinfo", shieldFn(function(a, b, c)
            local info, target
            if type(a) == "thread" then
                info = orig(a, b, c)
                target = b
            else
                info = orig(a, b)
                target = a
            end
            if type(info) == "table" then
                local src = tostring(info.source or "")
                if (type(target) == "function" and _shielded[target])
                    or string.find(src, "GameMain", 1, true)
                    or string.find(src, "MVQ", 1, true) then
                    info.source          = "=[C]"
                    info.short_src       = "=[C]"
                    info.what            = "C"
                    info.linedefined     = -1
                    info.lastlinedefined = -1
                end
            end
            return info
        end))

        safeSetField(dbg, "sethook", shieldFn(function() end))
        _hooked.__getinfo = true
    end)
end

local function hookStringDump()
    pcall(function()
        if _hooked.__dump or type(string.dump) ~= "function" then return end
        local orig = string.dump
        safeSetField(string, "dump", shieldFn(function(fn, strip)
            if type(fn) == "function" and (_shielded[fn] or next(_hooked) ~= nil) then
                local ok, d = pcall(orig, fn, true)
                if ok then return d end
            end
            return orig(fn, strip)
        end))
        _hooked.__dump = true
    end)
end

local BLOCK_EXACT = {
    ReportAttackFlow = true, ReportSecAttackFlow = true, ReportFireArms = true,
    ReportVerifyInfoFlow = true, ReportMrpcsFlow = true, ReportPlayerBehavior = true,
    ReportTeammatHurt = true, ReportPlayerMoveRoute = true, ReportPlayerPosition = true,
    ReportSecVehicleMoveFlow = true, report_parachute_data = true,
    ReportAimFlow = true, ReportHitFlow = true, ReportCircleFlow = true,
    ReportSecMrpcsFlow = true, ReportParachuteData = true, ReportEquipmentFlow = true,
    report_players_ping = true, report_player_ip = true, report_net_saturate = true,
    ReportPlayersPing = true, ReportPlayerIP = true, ReportPlayerFramePingRecord = true,
    ReportDSNetSaturation = true, ReportNetContinuousSaturate = true, ReportDSNetRate = true,
    report_unrealnet_exception = true, report_dh_calc_key_error = true,
    report_client_net_continuous_saturate = true, report_unrealnet_clientstats = true,
    report_ds_saturation = true, report_frame_anomaly = true,
    shutdown_after_error = true,
    report_speed_hack = true, report_wall_hack = true, report_aim_bot = true,
    report_esp_usage = true, report_modded_files = true, detect_cheat = true,
    ban_player = true, client_anti_cheat_report = true,
    ClientSecMrpcsFlow = true, MrpcsData = true,
    CheckReportSecAttackFlow = true, CheckReportSecAttackFlowWithAttackFlow = true,
    RPC_ClientCoronaLab = true, CoronaLabReport = true, CoronaLabData = true,
    PlayerSecurityInfo = true, ReportSecurityInfo = true, SendSecurityData = true,
    ClientCircleFlow = true, IsEnableReportMrpcsInCircleFlow = true,
    IsEnableReportMrpcsInPartCircleFlow = true, bReportedModifierException = true,
    ReportModifierException = true, RPC_Server_ReportSimulateCharacterLocation = true,
    ReportSimulateCharacterLocation = true, RPC_Client_ShootVertifyRes = true,
    BulletHitInfoUploadData = true, ShootVerifyFailed = true,
    report_hawkeye_patrol = true, report_client_memory_dump = true,
    report_client_hook_detected = true, report_client_lua_tamper = true,
    report_integrity_check = true, report_signature_mismatch = true,
    report_pak_hash_mismatch = true, report_device_fingerprint_mismatch = true,
    tss_sdk_report = true, SwiftHawk = true, ClientSwiftHawk = true,
    ClientSwiftHawkWithParams = true, SwiftHawkReport = true, SwiftHawkData = true,
    SendSwiftHawkData = true, AntiCheatReport = true, CheatDetection = true,
    ViolationReport = true, SecurityViolation = true, IntegrityCheck = true,
    SignatureVerify = true, offline_ban_check = true, online_ban_check = true,
    data_check_failed = true, request_account_ban_status = true,
    report_ban_status = true, check_offline_ban = true, sync_ban_penalty = true,
    complaint = true, player_report = true, report_player = true,
    report_user = true, submit_report = true,
    ReportMemoryTamper = true, ReportAnogsData = true, SendAnogsInfo = true,
    AnogsReport = true, AceReport = true, ReportAceViolation = true,
    ClientAceCheck = true, VerifyGameBinary = true, ReportLibVerify = true,
    ReportSoHash = true, ReportPtraceDetected = true, ReportFridaDetected = true,
    ReportGGDetected = true, ReportRootDetected = true, ReportJailbreak = true,
    ReportVirtualApp = true, ReportXposed = true, ReportSubstrate = true,
    ReportHookEngine = true, ReportLuaEnv = true, ReportGlobalTamper = true,
    ReportMetatableHook = true, ReportUpvalueTamper = true, SendBattleVerify = true,
    ReportKillAnomaly = true, ReportDamageAnomaly = true, ReportHeadshotRate = true,
    ReportRecoilAnomaly = true, ReportBulletTrack = true, ReportSpeedAnomaly = true,
    ReportJumpAnomaly = true, ReportFlyAnomaly = true, ReportNoClip = true,
    ReportWallCollision = true, ReportSightCheck = true,
    report_cheat_player = true, report_voice_cheat = true, report_team_cheat = true,
    report_spectate_info = true, report_patrol_data = true, report_inspector_info = true,
    ReportCheatPlayer = true, ReportVoiceCheat = true, ReportTeamCheat = true,
    ReportSpectateState = true, ReportSpectatorCount = true, ReportPatrolStatus = true,
    ReportHawkEyeEvidence = true, RequestHawkEyeCheck = true, TriggerInstantBan = true,
    sync_spectate_info = true, sync_patrol_info = true, sync_inspector_info = true,
    notify_spectate_state = true, notify_patrol_state = true, notify_inspector_join = true,
    on_tss_sdk_anti_data = false,
}

local BLOCK_KEYWORDS = {
    "cheat", "violation", "hack", "tamper", "abnormal",
    "suspicious", "complaint", "saturate", "net_error", "dh_calc",
    "patrol", "spectat", "inspector", "hawkeye", "punish", "sanction",
    "surveillance", "observe_cheat", "live_watch"
}

local ALLOW_KEYWORDS = {
    "heartbeat", "keepalive", "keep_alive", "ping", "allstar",
    "auth", "login", "logout", "account", "token", "session",
    "openid", "uid", "role", "bind", "switch", "qr", "guest",
    "google", "facebook", "apple", "gamecenter", "twitter", "line",
    "verify", "captcha", "sms", "mail", "lobby", "enter_battle",
    "sync", "tss_ack", "tss_rsp", "move", "fire", "hit", "pickup", "use_item", "chat"
}

local BLOCK_NUMERIC = {
    [1012780591] = true,
    [595484784]  = true,
    [1124239581] = true,
}

local BLOCKED_RPCS = {
    RPC_Server_ClientSecMrpcsFlow = true,
    RPC_Server_SwiftHawk = true,
    RPC_Server_ClientSwiftHawkWithParams = true,
    RPC_Server_ReportSimulateCharacterLocation = true,
    RPC_Client_ShootVertifyRes = true,
    RPC_ClientCoronaLab = true,
    RPC_Server_ReportPlayer = true,
    RPC_Server_ReportCheat = true,
    RPC_Server_StartHawkEyePatrol = true,
    RPC_Server_NotifySpectateInfo = true,
    RPC_Server_SyncSpectatorList = true,
    RPC_Server_ReportInspector = true,
    RPC_Client_ShowSecurityAlertWindow = true,
    RPC_Client_NotifyBan = true,
    RPC_Client_NotifyPunishment = true,
}

local function isAllowedWord(low)
    for _, w in ipairs(ALLOW_KEYWORDS) do
        if string.find(low, w, 1, true) then return true end
    end
    return false
end

local function shouldBlockPacket(name)
    if type(name) == "number" then return BLOCK_NUMERIC[name] == true end
    if type(name) ~= "string" or name == "" then return false end
    if BLOCK_EXACT[name] == true then return true end
    if BLOCK_EXACT[name] == false then return false end
    local low = string.lower(name)
    if isAllowedWord(low) then return false end
    for _, kw in ipairs(BLOCK_KEYWORDS) do
        if string.find(low, kw, 1, true) then return true end
    end
    return false
end

local function applyNetwork10mBanFix()
    pcall(function()
        local unrealNet = rawget(_G, "UnrealNet")
        if type(unrealNet) == "table" then
            safeSetField(unrealNet, "FilterNetworkException", retFalse)
            safeSetField(unrealNet, "ReportNetworkException", retTrue)
            safeSetField(unrealNet, "OnNetSaturate", retNil)
            safeSetField(unrealNet, "OnDHCalcKeyError", retNil)
            safeSetField(unrealNet, "bEnableNetExceptionReport", false)
        end

        local netUtil = rawget(_G, "NetUtil")
        if type(netUtil) == "table" then
            safeSetField(netUtil, "SendTss", retTrue)
            safeSetField(netUtil, "OnTssRsp", retTrue)
            if type(netUtil.NetUnstableReport) == "table" then
                safeSetField(netUtil.NetUnstableReport, "Enabled", false)
                safeSetField(netUtil.NetUnstableReport, "Report", retNil)
            end

            if type(netUtil.SendPacket) == "function" and not netUtil.__mvqPacketHooked then
                local origPkt = netUtil.SendPacket
                safeSetField(netUtil, "SendPacket", shieldFn(function(a, b, ...)
                    local n = resolvePacketName(a, b)
                    if shouldBlockPacket(n) then return nil end
                    local ok, r1, r2, r3 = pcall(origPkt, a, b, ...)
                    if ok then return r1, r2, r3 end
                    return nil
                end))
                safeSetField(netUtil, "__mvqPacketHooked", true)
                safeSetField(netUtil, "_MRHooked", true)
            end

            if type(netUtil.SendPkg) == "function" and not netUtil.__mvqPkgHooked then
                local origPkg = netUtil.SendPkg
                safeSetField(netUtil, "SendPkg", shieldFn(function(a, b, ...)
                    local n = resolvePacketName(a, b)
                    if shouldBlockPacket(n) then return nil end
                    local ok, r1, r2, r3 = pcall(origPkg, a, b, ...)
                    if ok then return r1, r2, r3 end
                    return nil
                end))
                safeSetField(netUtil, "__mvqPkgHooked", true)
                safeSetField(netUtil, "_MRHooked", true)
            end

            safeSetField(netUtil, "IsBypassed", true)
        end

        local sendRPC = rawget(_G, "SendRPC")
        if type(sendRPC) == "function" and not rawget(_G, "__mvqRpcHooked") then
            safeSetField(_G, "SendRPC", shieldFn(function(a, b, ...)
                local n = resolvePacketName(a, b)
                if BLOCKED_RPCS[n] or shouldBlockPacket(n) then return nil end
                local ok, r1, r2, r3 = pcall(sendRPC, a, b, ...)
                if ok then return r1, r2, r3 end
                return nil
            end))
            safeSetField(_G, "__mvqRpcHooked", true)
            safeSetField(_G, "_MRMOD_RPC_HOOKED", true)
        end

        local ksl = safeImport("KismetSystemLibrary")
        if ksl and type(ksl.ExecuteConsoleCommand) == "function" then
            pcall(ksl.ExecuteConsoleCommand, nil, "net.PingExcludeFrameTime 1")
            pcall(ksl.ExecuteConsoleCommand, nil, "net.UseAdaptiveNetUpdateFrequency 0")
            pcall(ksl.ExecuteConsoleCommand, nil, "p.NetEnableMoveCombining 1")
        end

        local lobby = safeRequire("client.network.Protocol.LobbyHandler", false, "LobbyHandler")
        if type(lobby) == "table" and not lobby.__mvqPosidonHooked then
            safeSetField(lobby, "on_posidon_update_ntf", shieldFn(function() end))
            safeSetField(lobby, "__mvqPosidonHooked", true)
        end

        local gokuba = safeRequire("GameLua.Mod.BaseMod.Client.Security.Gokuba", false, "Gokuba") or rawget(_G, "GokubaLogic")
        if type(gokuba) == "table" and type(gokuba.ForwardFeature) == "function" then
            safeSetField(gokuba, "ForwardFeature", shieldFn(function()
                pcall(function()
                    local nu = rawget(_G, "NetUtil")
                    if nu and type(nu.SendPkg) == "function" then
                        nu.SendPkg("battle_client_sync_allstar_auth_check_result_req", { 0, 0, 0, 0, 0 })
                    end
                end)
            end))
        end

        local gc = rawget(_G, "GameplayCallbacks")
        if type(gc) == "table" and type(gc.SendTssSdkAntiDataToLobby) == "function" then
            safeSetField(gc, "SendTssSdkAntiDataToLobby", shieldFn(function(_, arg2, _, _, arg5)
                pcall(function()
                    local nu = rawget(_G, "NetUtil")
                    if nu and type(nu.SendPacket) == "function" then
                        nu.SendPacket("on_tss_sdk_anti_data", arg2, "", 0, arg5, { ErrorCode = 0, ReportLog = 0 })
                    end
                end)
            end))
        end

        markHooked("Network10mBanFix")
    end)
end

-- ============================================================
-- 5. طبقات الحماية: TSS + CacheCPP + SLua + الملفات + الأنظمة الفرعية + HiggsBoson
-- ============================================================
local allowedCacheFuncs = {
    GetAppVersion = true, GetApplicationVersion = true, GetDevicePlatformName = true,
    GetMemorySize = true, GetPhoneType = true, GetPublishRegion = true,
    IsEmulator = true, IsWindowOB = true, ProjectContentDir = true, ProjectSavedDir = true
}

local function patchTssAndCacheCpp()
    pcall(function()
        local tssMgr = rawget(_G, "TssManager")
        if type(tssMgr) == "table" then
            safeSetField(tssMgr, "SendEigeninfoData", retZero)
            safeSetField(tssMgr, "SaveSendEigeninfoCode", retZero)
            safeSetField(tssMgr, "SendSkdData", retTrue)
            safeSetField(tssMgr, "OnRecvData", retTrue)
        end

        local tss = rawget(_G, "Tss")
        if type(tss) == "table" then
            safeSetField(tss, "GetUserTag4Lua", retEmptyString)
            safeSetField(tss, "GetDeviceFeature", function() return "VALID_DEVICE" end)
            safeSetField(tss, "EigenArrayObfuscationVerify", function() return "VALID" end)
            safeSetField(tss, "SendEigeninfoData", retZero)
            safeSetField(tss, "SaveSendEigeninfoCode", retNil)
            safeSetField(tss, "SendEigeninfo", retZero)
            safeSetField(tss, "SendSkdData", retTrue)
            safeSetField(tss, "CheckSignature", retTrue)
            safeSetField(tss, "ReportCheat", retZero)
            safeSetField(tss, "IsBanned", retFalse)
            safeSetField(tss, "OnHeartbeat", function() return 1 end)
            for _, fn in pairs(tss) do
                if type(fn) == "function" then shieldFn(fn) end
            end
        end

        local cfgList = safeRequire("client.slua.config.CacheCPPAPI.CacheCPPAPIConfig", false)
        if type(cfgList) == "table" then
            local blockKeywords = { "crc", "detect", "cheat", "report", "hash" }
            for _, entry in pairs(cfgList) do
                local luaTableName = (type(entry) == "table" and entry.LuaTableName) or nil
                local cacheFuncs = (type(entry) == "table" and entry.CacheFunctions) or nil
                local targetTable = (type(luaTableName) == "string") and rawget(_G, luaTableName) or nil
                if type(targetTable) == "table" and type(cacheFuncs) == "table" then
                    for _, fnName in ipairs(cacheFuncs) do
                        if type(fnName) == "string" and not allowedCacheFuncs[fnName] then
                            if not isProtectedAuthOrGameplayName(fnName) then
                                local lowerName = string.lower(fnName)
                                local isNum = false
                                for _, kw in ipairs(blockKeywords) do
                                    if string.find(lowerName, kw, 1, true) then
                                        isNum = true
                                        break
                                    end
                                end
                                local stub = shieldFn(function()
                                    if isNum then return 0 end
                                    return true
                                end)
                                safeSetField(targetTable, fnName, stub)
                            end
                        end
                    end
                end
            end
        end

        markHooked("TssAndCacheCpp")
    end)
end

local function bypassSluaAndFiles()
    pcall(function()
        local sluaMod = rawget(_G, "slua")
        if type(sluaMod) == "table" and sluaMod.getSignature then
            safeSetField(sluaMod, "getSignature", retDeadBeef)
        end

        local loader = safeRequire("slua.loader", false, "slua_loader")
        if type(loader) == "table" then
            safeSetField(loader, "verifyBytecode", retTrue)
            safeSetField(loader, "checkIntegrity", retTrue)
            if loader.disableSignatureCheck ~= nil then safeSetField(loader, "disableSignatureCheck", retTrue) end
        end

        local serialize = safeRequire("slua.serialize", false)
        if type(serialize) == "table" then
            safeSetField(serialize, "check", retTrue)
            safeSetField(serialize, "verify", retTrue)
        end

        local jitMod = rawget(_G, "jit")
        if type(jitMod) == "table" and type(jitMod.attach) == "function" and not jitMod._mvqBcAttached then
            pcall(jitMod.attach, shieldFn(function() end), "bc")
            safeSetField(jitMod, "_mvqBcAttached", true)
        end

        if rawget(_G, "slua_verify") then safeSetField(_G, "slua_verify", retTrue) end
        if rawget(_G, "check_slua_integrity") then safeSetField(_G, "check_slua_integrity", retTrue) end

        local ksl = safeImport("KismetSystemLibrary")
        if ksl and type(ksl.ExecuteConsoleCommand) == "function" then
            pcall(ksl.ExecuteConsoleCommand, nil, "pak.DisablePakSignatureCheck 1")
            pcall(ksl.ExecuteConsoleCommand, nil, "pakchunk.EnableSignatureCheck 0")
            pcall(ksl.ExecuteConsoleCommand, nil, "s.VerifyPak 0")
            pcall(ksl.ExecuteConsoleCommand, nil, "sig.Check 0")
            pcall(ksl.ExecuteConsoleCommand, nil, "security.DisableChecks 1")
        end

        local cMode = safeImport("CreativeModeBlueprintLibrary")
        if cMode then
            safeSetField(cMode, "MD5HashByteArray", retZeroMD5)
            safeSetField(cMode, "MD5HashFile", retZeroMD5)
            safeSetField(cMode, "GetContentDiffData", shieldFn(function() return true, "BYPASSED", nil, nil end))
            safeSetField(cMode, "VerifyFileIntegrity", retTrue)
            safeSetField(cMode, "VerifyContent", retTrue)
            safeSetField(cMode, "ValidateContent", retTrue)
            safeSetField(cMode, "CheckContent", retTrue)
        end

        local stExtra = safeImport("STExtraBlueprintFunctionLibrary")
        if stExtra then
            safeSetField(stExtra, "CheckMD5", retTrue)
            safeSetField(stExtra, "GetMD5", retBypassStr)
            safeSetField(stExtra, "VerifyFile", retTrue)
            safeSetField(stExtra, "IsDevelopment", retFalse)
            safeSetField(stExtra, "CheckFileIntegrity", retTrue)
        end

        if rawget(_G, "MD5Hash") then safeSetField(_G, "MD5Hash", retZeroMD5) end
        if rawget(_G, "CRC32") then safeSetField(_G, "CRC32", retZero) end
        if rawget(_G, "SHA1") then safeSetField(_G, "SHA1", retBypassStr) end
        if rawget(_G, "SHA256") then safeSetField(_G, "SHA256", function() return "BYPASSED_SHA256" end) end

        local fhc = safeRequire("common.file_hash_checker", false)
        if type(fhc) == "table" then
            safeSetField(fhc, "CheckFileMD5", retTrue)
            safeSetField(fhc, "VerifyAll", retTrue)
            safeSetField(fhc, "GetHash", retBypassStr)
        end

        local crewSafety = safeRequire("client.slua.umg.complaint.crew_safety_detection_base", false)
        if type(crewSafety) == "table" then
            if type(crewSafety.PerformCheckWithObfuscation) == "function" then
                safeSetField(crewSafety, "PerformCheckWithObfuscation", shieldFn(function(self)
                    pcall(function()
                        if self and type(self.SendCheckResult) == "function" then
                            self:SendCheckResult("SAFE_OBFUSCATION")
                        end
                    end)
                end))
            end
            if type(crewSafety.PerformCheckWithoutObfuscation) == "function" then
                safeSetField(crewSafety, "PerformCheckWithoutObfuscation", shieldFn(function(self)
                    pcall(function()
                        if self and type(self.SendCheckResult) == "function" then
                            self:SendCheckResult({ 0, 0, 0, 0, 0 })
                        end
                    end)
                end))
            end
        end

        local puffer = safeRequire("client.slua.logic.download.puffer.logic_puffer_common", false)
        if type(puffer) == "table" then
            if type(puffer._GetKickOutList) == "function" then safeSetField(puffer, "_GetKickOutList", retEmptyTable) end
            if type(puffer.HandleKickOutList) == "function" then safeSetField(puffer, "HandleKickOutList", retNil) end
        end

        markHooked("SluaAndFiles")
    end)
end

local function bypassSubsystemsAndAnogs()
    pcall(function()
        local tssSdk = safeRequire("TssSdk", false, "TssSdk")
        if type(tssSdk) == "table" then
            if not tssSdk._mvqRecvHooked then
                local origRecv = tssSdk.OnRecvData
                safeSetField(tssSdk, "OnRecvData", shieldFn(function(data)
                    if type(data) == "string" then
                        local low = string.lower(data)
                        for _, kw in ipairs({ "cheat", "violation", "hack", "ban", "patrol", "spectat", "inspector", "hawkeye" }) do
                            if string.find(low, kw, 1, true) then return nil end
                        end
                    end
                    if type(origRecv) == "function" then
                        local ok, r = pcall(origRecv, data)
                        if ok then return r end
                    end
                end))
                safeSetField(tssSdk, "_mvqRecvHooked", true)
            end
            safeSetField(tssSdk, "SendReportInfo", retTrue)
            safeSetField(tssSdk, "ScanMemory", retTrue)
            safeSetField(tssSdk, "IsEmulator", retFalse)
            safeSetField(tssSdk, "GetTssSdkReportInfo", retEmptyString)
            safeSetField(tssSdk, "CheckEnvironment", retTrue)
            safeSetField(tssSdk, "VerifyProcess", retTrue)
            safeSetField(tssSdk, "GetFileMD5", retBypassStr)
            safeSetField(tssSdk, "VerifyFileSignature", retTrue)
            safeSetField(tssSdk, "CheckIntegrity", retTrue)
            safeSetField(tssSdk, "VerifySignature", retTrue)
            safeSetField(tssSdk, "CollectEvidence", retNil)
            safeSetField(tssSdk, "GetModuleHash", function() return "82918E1FE1BE4186CFD2F1286951B2A0" end)
            safeSetField(tssSdk, "VerifyModule", retTrue)
            safeSetField(tssSdk, "ScanProcess", retEmptyTable)
        end

        for _, gname in ipairs({
            "Anogs", "AnogsSDK", "AceSDK", "ACE", "AntiCheat", "SecurityChecker",
            "SafeSDK", "TLog", "CrashSight", "xlog", "XLog", "GameLog", "ClientLog", "TencentLog",
            "XignCode", "Logging"
        }) do
            local mod = getLoadedOrGlobal(gname)
            if type(mod) == "table" then
                patchMatchingMethods(mod, { "Report", "Send", "Scan", "Check", "Verify", "Detect", "Upload", "Collect", "Log", "Flush", "Write" }, retTrue)
                safeSetField(mod, "Open", retNil)
            end
        end

        for _, wdName in ipairs({ "Watchdog", "GameWatchdog", "ClientWatchdog", "CrashReporter", "AbnormalExit" }) do
            local wdMod = getLoadedOrGlobal(wdName)
            if type(wdMod) == "table" then
                for k, v in pairs(wdMod) do
                    if type(v) == "function" then safeSetField(wdMod, k, retTrue) end
                end
            end
        end

        if type(rawget(_G, "FGenericPlatformMisc")) == "table" then safeSetField(_G.FGenericPlatformMisc, "RequestExit", retNil) end
        if type(rawget(_G, "FOutputDevice")) == "table" then safeSetField(_G.FOutputDevice, "Log", retNil) end

        for _, flag in ipairs({
            "ENABLE_REPORT", "ENABLE_ANTI_CHEAT", "ENABLE_SECURITY",
            "ENABLE_TELEMETRY", "ENABLE_ANALYTICS", "ENABLE_CRASH_REPORT",
            "ENABLE_PERFORMANCE_REPORT"
        }) do
            if rawget(_G, flag) ~= nil then safeSetField(_G, flag, false) end
        end

        local screenMod = safeRequire("client.slua.logic.security.logic_screen_capture", false)
        if type(screenMod) == "table" then
            safeSetField(screenMod, "CaptureScreen", retFalse)
            safeSetField(screenMod, "UploadScreenShot", retTrue)
            safeSetField(screenMod, "OnReceiveCaptureReq", retNil)
        end

        local smtd = safeImport("ScreenshotMTDer")
        if smtd then
            safeSetField(smtd, "MTDePicture", retEmptyString)
            safeSetField(smtd, "ReMTDePicture", retEmptyString)
            safeSetField(smtd, "HasCaptured", retTrue)
            safeSetField(smtd, "TakeScreenshot", retTrue)
        end

        local subMgr = safeRequire("GameLua.GameCore.Module.Subsystem.SubsystemMgr", false)
        if type(subMgr) == "table" then
            local subs = {
                "CoronaLabSubsystem", "PlayerSecurityInfoSubsystem", "ClientCircleFlowSubsystem",
                "ModifierExceptionSubsystem", "SimulateCharacterSubsystem", "ShootVerifySubSystemClient",
                "HiggsBosonComponent", "ClientReportPlayerSubsystem", "DSReportPlayerSubsystem",
                "ClientHawkEyePatrolSubsystem", "DSHawkEyePatrolSubsystem", "ClientDataStatistcsSubsystem",
                "AFKReportorSubsystem", "BehaviorScoreSubsystem", "FileCheckSubsystem",
                "MemoryCheckSubsystem", "SpeedCheckSubsystem", "WallCheckSubsystem",
                "AvatarExceptionSubsystem", "GameReportSubsystem", "ReplaySubsystem",
                "ClientSecMrpcsFlowSubsystem", "MrpcsFlowSubsystem", "CircleFlowSubsystem",
                "SwiftHawkSubsystem", "AntiCheatSubsystem", "IntegrityCheckSubsystem",
                "SignatureVerifySubsystem", "MD5CheckSubsystem", "PakVerifySubsystem",
                "OperationalStatsSubsystem", "BanCheckSubsystem", "RestrictionSubsystem",
                "PenaltySubsystem", "SanctionSubsystem",
                "ClientKernelCheckSubsystem", "ClientMemoryGuardSubsystem",
                "ClientWallhackDetectionSubsystem", "ClientESPDetectionSubsystem",
                "ClientAimTrackingSubsystem", "ClientRenderCheckSubsystem",
                "TssSdkSubsystem", "AnogsSubsystem", "ACEAntiCheatSubsystem",
                "MemoryProtectSubsystem", "AntiDebugSubsystem", "SafeGuardSubsystem",
                "ReportSystemSubsystem", "PlayerBehaviorSubsystem",
                "ClientSpectateSubsystem", "SpectateMonitorSubsystem", "ComplaintSubsystem",
                "HawkEyeSubsystem", "InspectorSubsystem", "WatchSubsystem"
            }
            local patterns = {
                "Report", "Send", "Upload", "Verify", "Check", "Validate",
                "Scan", "Detect", "Collect", "Flow", "Heartbeat", "Trace", "Replay",
                "Patrol", "Spectate", "Complaint", "Inspector", "Watch"
            }
            local timerFields = { "timer", "heartbeatTimer", "reportTimer", "TimerHandle", "ReportPingDelayTimer" }
            for _, sname in ipairs(subs) do
                local sub = safeGet(subMgr, sname)
                if type(sub) == "table" then
                    patchMatchingMethods(sub, patterns, retTrue)
                    for _, tkey in ipairs(timerFields) do
                        if sub[tkey] ~= nil and type(sub.RemoveGameTimer) == "function" then
                            pcall(sub.RemoveGameTimer, sub, sub[tkey])
                            if tkey == "ReportPingDelayTimer" then
                                safeSetField(sub, tkey, nil)
                            end
                        end
                    end
                    if sub.DelayCount ~= nil then safeSetField(sub, "DelayCount", 0) end
                    if type(sub.StatsData) == "table" then safeSetField(sub, "StatsData", {}) end
                end
            end
        end

        local higgs = safeRequire("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent", false)
        if type(higgs) == "table" then
            patchMatchingMethods(higgs, {
                "Control", "Tick", "Active", "Avatar", "Report", "Damage",
                "Hit", "Alert", "Hisar", "Validate", "RPC", "Check", "Process", "Integrity"
            }, retTrue)
            safeSetField(higgs, "GetNetAvatarItemIDs", retEmptyTable)
            safeSetField(higgs, "GetCurWeaponSkinID", retZero)
            safeSetField(higgs, "IsMHActive", retFalse)
            safeSetField(higgs, "bMHActive", false)
            safeSetField(higgs, "bCallPreReplication", false)
            if type(higgs.BlackList) == "table" then
                for k in pairs(higgs.BlackList) do higgs.BlackList[k] = nil end
            end
        end
        safeSetField(_G, "BlackList", {})

        markHooked("SubsystemsAndAnogs")
    end)
end

local function bypassBanStatesAndEmulator()
    pcall(function()
        local ps = rawget(_G, "PlayerState")
        if type(ps) == "table" and ps.bIsBanned then safeSetField(ps, "bIsBanned", false) end

        local asm = rawget(_G, "AccountStatusManager")
        if type(asm) == "table" then
            safeSetField(asm, "IsBanned", retFalse)
            safeSetField(asm, "GetBanEndTime", retZero)
        end

        local banStates = {
            cheatdetected = true, connectionlost = true, connectiontimeout = true,
            connectionexception = true, netdrivererror = true, banned = true,
            kicked = true, suspended = true, violationdetected = true,
            integrityfailure = true, securityviolation = true, offlineban = true,
            onlineban = true, permanentban = true, temporaryban = true,
            punished = true, penalized = true, sanctioned = true, restricted = true,
            reported = true, underreview = true, monitored = true, hawkeyepatrol = true,
            spectated = true, inspected = true
        }

        if type(rawget(_G, "GameplayCallbacks")) ~= "table" then safeSetField(_G, "GameplayCallbacks", {}) end

        local gc = rawget(_G, "GameplayCallbacks")
        if type(gc) == "table" and not gc.__mvqBanWatch then
            local origStateCb = gc.OnDSPlayerStateChanged
            safeSetField(gc, "OnDSPlayerStateChanged", shieldFn(function(target, key, ...)
                local s = ""
                if type(target) == "string" then s = string.lower(target)
                elseif type(key) == "string" then s = string.lower(key) end
                if banStates[s] then return nil end
                if type(origStateCb) == "function" then pcall(origStateCb, target, key, ...) end
            end))
            safeSetField(gc, "OnPlayerNetConnectionClosed", retTrue)
            safeSetField(gc, "OnPlayerActorChannelError", retTrue)
            safeSetField(gc, "OnPlayerRPCValidateFailed", retTrue)
            safeSetField(gc, "OnPlayerSpectateException", retTrue)
            safeSetField(gc, "OnShutdownAfterError", retTrue)
            safeSetField(gc, "__mvqBanWatch", true)
            safeSetField(gc, "IsBypassed", true)
        end

        local secSys = safeRequire("client.slua.logic.security.logic_security", false, "SecuritySystem")
        if type(secSys) == "table" then
            safeSetField(secSys, "CanShowFace", retFalse)
            safeSetField(secSys, "CanShowWarningFace", retFalse)
            safeSetField(secSys, "ShouldShowReportSucceedFace", retFalse)
            safeSetField(secSys, "CanSlapFace", retFalse)
            safeSetField(secSys, "DeleteWarningSlapFaceMail", retTrue)
            safeSetField(secSys, "DeleteAllSlapFaceMail", retTrue)
        end

        local emuSys = safeRequire("client.logic.login.logic_emulator", false, "EmulatorSystem")
        if type(emuSys) == "table" then
            safeSetField(emuSys, "IsEmulator", retFalse)
            safeSetField(emuSys, "IsSpecialEmulator", retFalse)
            safeSetField(emuSys, "IsX86Phone", retFalse)
            safeSetField(emuSys, "is_blue_simulator", retFalse)
            safeSetField(emuSys, "GetEmulatorName", retNoEmulator)
            safeSetField(emuSys, "notify_kick_out_game", retTrue)
            safeSetField(emuSys, "EmulatorTestMark", false)
        end

        local clientMod = rawget(_G, "Client")
        if type(clientMod) == "table" then
            if type(clientMod.IsEmulator) == "function" then safeSetField(clientMod, "IsEmulator", retFalse) end
            if type(clientMod.IsEmulatorWhenInit) == "function" then safeSetField(clientMod, "IsEmulatorWhenInit", retFalse) end
            if type(clientMod.GetEmulatorName) == "function" then safeSetField(clientMod, "GetEmulatorName", retNoEmulator) end
            if type(clientMod.GetAndroidSOVersion) == "function" then safeSetField(clientMod, "GetAndroidSOVersion", function() return 31 end) end
        end

        if type(_G.ShowMessageBox) == "function" and not _G._vipMsgBoxHooked then
            local origShowMsgBox = _G.ShowMessageBox
            safeSetField(_G, "ShowMessageBox", shieldFn(function(title, body, ...)
                local combined = string.lower(tostring(title or "") .. " " .. tostring(body or ""))
                for _, w in ipairs({ "banned", "violation", "cheat", "suspended", "kicked", "report", "spectat", "patrol", "异常", "封号", "举报", "巡查" }) do
                    if string.find(combined, w, 1, true) then return nil end
                end
                local ok, r1, r2 = pcall(origShowMsgBox, title, body, ...)
                if ok then return r1, r2 end
                return nil
            end))
            safeSetField(_G, "_vipMsgBoxHooked", true)
        end

        markHooked("BanStatesAndEmulator")
    end)
end

local function applyDynamicKill()
    pcall(function()
        dynamicKillTable(rawget(_G, "Tss"), { "eigen", "tss", "send", "device", "scan" }, retZero)
        dynamicKillTable(rawget(_G, "TssManager"), { "eigen", "tss", "send", "device", "scan" }, retZero)
        dynamicKillTable(rawget(_G, "NetUtil"), { "report", "exception" }, retTrue)
        dynamicKillTable(rawget(_G, "GameplayCallbacks"), { "report", "trace", "security" }, retTrue)
        if type(rawget(_G, "slua")) == "table" then
            dynamicKillTable(_G.slua, { "signature", "integrity" }, retDeadBeef)
        end
        markHooked("DynamicKill")
    end)
end

-- ============================================================
-- 5.1 — طبقات إضافية مدمجة من bypass.lua
-- ============================================================
local function applyMemoryPatcherBypass()
    pcall(function()
        local mem = rawget(_G, "Memory")
        if type(mem) ~= "table" or type(mem.FindBase) ~= "function" or type(mem.NopCode) ~= "function" then return end
        local offsetSets = {
            { lib = "libUE4.so",   offs = { 0x4A3B000, 0x4A3B010, 0x4A3B020 }, size = 8  },
            { lib = "libanogs.so", offs = { 0x1A3C0, 0x1A3D0, 0x1A400 },         size = 16 },
            { lib = "libtdata.so", offs = { 0x2F000, 0x2F010 },                  size = 16 },
            { lib = "libUE4.so",   offs = { 0x4B3C000, 0x4B3C010 },           size = 8  },
            { lib = "libanogs.so", offs = { 0x1B3C0, 0x1B3D0 },                  size = 16 },
            { lib = "libUE4.so",   offs = { 0x4C3D000, 0x4C3D010 },           size = 8  },
            { lib = "libanogs.so", offs = { 0x1C3C0, 0x1C3D0 },                  size = 16 },
        }
        for _, entry in ipairs(offsetSets) do
            pcall(function()
                local base = mem.FindBase(entry.lib)
                if type(base) == "number" and base > 0 then
                    for _, off in ipairs(entry.offs) do
                        pcall(mem.NopCode, base + off, entry.size)
                    end
                end
            end)
        end
        markHooked("MemoryPatcher")
    end)
end

local function applyAiAndBehavioralBypass()
    pcall(function()
        local tflite = rawget(_G, "tflite")
        if type(tflite) == "table" then
            safeSetField(tflite, "Invoke", shieldFn(retEmptyTable))
            safeSetField(tflite, "RunModel", shieldFn(retTrue))
            safeSetField(tflite, "LoadModel", shieldFn(retTrue))
        end

        local neuralNet = rawget(_G, "NeuralNet")
        if type(neuralNet) == "table" then
            safeSetField(neuralNet, "Predict", shieldFn(retZero))
            safeSetField(neuralNet, "Analyze", shieldFn(retEmptyTable))
            safeSetField(neuralNet, "Detect", shieldFn(retFalse))
        end

        local analyzers = {
            AimPatternAnalyzer   = { "Analyze", "DetectAimbot", "GetPatternScore" },
            MovementAnalyzer   = { "Analyze", "DetectSpeedHack", "DetectTeleport" },
            ShootPatternAnalyzer = { "Analyze", "DetectRecoil", "DetectNoRecoil" },
            KillPatternAnalyzer  = { "Analyze", "DetectHeadshotRatio", "DetectSuspiciousKills" },
        }
        for name, methods in pairs(analyzers) do
            local obj = rawget(_G, name)
            if type(obj) == "table" then
                for _, m in ipairs(methods) do
                    if type(obj[m]) == "function" then
                        safeSetField(obj, m, shieldFn(string.find(m, "Detect", 1, true) and retFalse or retZero))
                    end
                end
            end
        end

        local mlModels = {
            "AimbotDetectionModel", "ESPDDetectionModel", "SpeedHackDetectionModel",
            "WallHackDetectionModel", "MagicBulletDetectionModel", "NoRecoilDetectionModel",
            "TeleportDetectionModel", "FlyHackDetectionModel"
        }
        for _, mName in ipairs(mlModels) do
            local model = rawget(_G, mName)
            if type(model) == "table" then
                safeSetField(model, "Predict", shieldFn(retZero))
                safeSetField(model, "Analyze", shieldFn(retEmptyTable))
                safeSetField(model, "Detect", shieldFn(retFalse))
                safeSetField(model, "Load", shieldFn(retTrue))
                safeSetField(model, "Run", shieldFn(retEmptyTable))
            end
        end

        local nnList = { "AimbotNN", "ESPNN", "WallHackNN", "SpeedHackNN", "MagicBulletNN", "NoRecoilNN" }
        for _, nnName in ipairs(nnList) do
            local nn = rawget(_G, nnName)
            if type(nn) == "table" then
                safeSetField(nn, "Predict", shieldFn(retZero))
                safeSetField(nn, "Analyze", shieldFn(retEmptyTable))
                safeSetField(nn, "Detect", shieldFn(retFalse))
            end
        end

        local hud = rawget(_G, "slua_GameFrontendHUD")
        local sluaMod = rawget(_G, "slua")
        if hud and type(hud.GetPlayerController) == "function" then
            local okPc, pc = pcall(hud.GetPlayerController, hud)
            local valid = (pc ~= nil)
            if valid and type(sluaMod) == "table" and type(sluaMod.isValid) == "function" then
                local okV, v = pcall(sluaMod.isValid, pc)
                valid = okV and (v == true)
            end
            if valid and type(pc) == "table" then
                for _, scoreKey in ipairs({ "BehaviorScore", "AimScore", "MovementScore", "ShootScore", "KillScore" }) do
                    if pc[scoreKey] ~= nil then safeSetField(pc, scoreKey, 100) end
                end
                if pc.SuspicionScore ~= nil then safeSetField(pc, "SuspicionScore", 0) end
            end
        end

        markHooked("AiAndBehavioralBypass")
    end)
end

local function applyServerMemoryCryptoAndDeviceBypass()
    pcall(function()
        local validators = {
            "ServerPosValidator", "ServerDamageValidator", "ServerShootValidator",
            "ServerMoveValidator", "RPCValidator"
        }
        for _, vName in ipairs(validators) do
            local v = rawget(_G, vName)
            if type(v) == "table" then
                safeSetField(v, "Validate", shieldFn(retTrue))
                safeSetField(v, "Check", shieldFn(retTrue))
                safeSetField(v, "Report", shieldFn(retNil))
            end
        end
        local netUtil = rawget(_G, "NetUtil")
        if type(netUtil) == "table" and type(netUtil.ValidatePacket) == "function" then
            safeSetField(netUtil, "ValidatePacket", shieldFn(retTrue))
        end

        local memHash = rawget(_G, "MemoryHash")
        if type(memHash) == "table" then
            safeSetField(memHash, "Calculate", shieldFn(retBypassStr))
            safeSetField(memHash, "Verify", shieldFn(retTrue))
            safeSetField(memHash, "Check", shieldFn(retTrue))
        end
        for _, detName in ipairs({ "MemoryDumpDetector", "MemoryScanDetector", "MemoryModDetector" }) do
            local det = rawget(_G, detName)
            if type(det) == "table" then
                safeSetField(det, "Detect", shieldFn(retFalse))
                safeSetField(det, "Check", shieldFn(retFalse))
                safeSetField(det, "Report", shieldFn(retNil))
            end
        end

        for _, cName in ipairs({ "CloudUpload", "CloudAnalyzer", "DataCollector", "Telemetry" }) do
            local cObj = rawget(_G, cName)
            if type(cObj) == "table" then
                for k, val in pairs(cObj) do
                    if type(val) == "function" then safeSetField(cObj, k, shieldFn(retNil)) end
                end
            end
        end
        local fb = rawget(_G, "Firebase")
        if type(fb) == "table" then
            safeSetField(fb, "logEvent", shieldFn(retNil))
            safeSetField(fb, "setUserProperty", shieldFn(retNil))
            safeSetField(fb, "setAnalyticsCollectionEnabled", shieldFn(retNil))
        end
        for _, sdkName in ipairs({ "Adjust", "AppsFlyer", "FacebookAnalytics", "GameAnalytics", "GoogleAnalytics" }) do
            local sdkObj = rawget(_G, sdkName)
            if type(sdkObj) == "table" then
                for k, val in pairs(sdkObj) do
                    if type(val) == "function" then safeSetField(sdkObj, k, shieldFn(retNil)) end
                end
            end
        end

        local passThrough = shieldFn(function(d) return d end)
        for _, encName in ipairs({ "AES", "RSA", "ECC", "ChaCha20", "PacketEncrypt" }) do
            local encObj = rawget(_G, encName)
            if type(encObj) == "table" then
                safeSetField(encObj, "Encrypt", passThrough)
                safeSetField(encObj, "Decrypt", passThrough)
                if type(encObj.GenerateKey) == "function" then
                    safeSetField(encObj, "GenerateKey", shieldFn(retBypassStr))
                end
            end
        end

        for _, kDet in ipairs({ "KernelModuleDetector", "PtraceDetector", "SeccompDetector" }) do
            local dObj = rawget(_G, kDet)
            if type(dObj) == "table" then
                safeSetField(dObj, "Detect", shieldFn(retFalse))
                safeSetField(dObj, "Check", shieldFn(retFalse))
            end
        end
        local sysHook = rawget(_G, "SyscallHook")
        if type(sysHook) == "table" then
            safeSetField(sysHook, "Detect", shieldFn(retFalse))
            safeSetField(sysHook, "Check", shieldFn(retTrue))
        end
        for _, serName in ipairs({ "CPUSerial", "GPUSerial", "DiskSerial" }) do
            local serObj = rawget(_G, serName)
            if type(serObj) == "table" then
                safeSetField(serObj, "Get", shieldFn(retBypassStr))
                safeSetField(serObj, "Read", shieldFn(retBypassStr))
            end
        end
        local netIf = rawget(_G, "NetworkInterface")
        if type(netIf) == "table" then
            safeSetField(netIf, "GetMAC", shieldFn(function() return "00:00:00:00:00:00" end))
            safeSetField(netIf, "GetIP", shieldFn(function() return "127.0.0.1" end))
        end
        local teeDet = rawget(_G, "TEEDetector")
        if type(teeDet) == "table" then
            safeSetField(teeDet, "Detect", shieldFn(retFalse))
            safeSetField(teeDet, "Check", shieldFn(retFalse))
        end
        local secBoot = rawget(_G, "SecureBoot")
        if type(secBoot) == "table" then
            safeSetField(secBoot, "Check", shieldFn(retTrue))
            safeSetField(secBoot, "Get", shieldFn(retTrue))
        end
        local hwAtt = rawget(_G, "HardwareAttestation")
        if type(hwAtt) == "table" then
            safeSetField(hwAtt, "Attest", shieldFn(retBypassStr))
            safeSetField(hwAtt, "Verify", shieldFn(retTrue))
        end
        for _, pqName in ipairs({ "Kyber", "Dilithium", "Falcon", "SPHINCS", "LatticeCrypto", "HashBasedSignature" }) do
            local pqObj = rawget(_G, pqName)
            if type(pqObj) == "table" then
                safeSetField(pqObj, "Encapsulate", shieldFn(function() return {}, {} end))
                safeSetField(pqObj, "Decapsulate", shieldFn(retEmptyTable))
                safeSetField(pqObj, "Sign", shieldFn(retEmptyTable))
                safeSetField(pqObj, "Verify", shieldFn(retTrue))
                safeSetField(pqObj, "Encrypt", passThrough)
                safeSetField(pqObj, "Decrypt", passThrough)
            end
        end

        local sysInfo = safeImport("SystemInfo")
        if sysInfo then
            safeSetField(sysInfo, "GetDeviceModel", shieldFn(function() return "iPhone14,5" end))
            safeSetField(sysInfo, "GetDeviceBrand", shieldFn(function() return "Apple" end))
            safeSetField(sysInfo, "GetAndroidVersion", shieldFn(function() return "13" end))
            safeSetField(sysInfo, "GetEMUIVersion", shieldFn(retEmptyString))
            safeSetField(sysInfo, "IsEmulator", shieldFn(retFalse))
            safeSetField(sysInfo, "IsRooted", shieldFn(retFalse))
            safeSetField(sysInfo, "IsDebugged", shieldFn(retFalse))
            safeSetField(sysInfo, "GetKernelVersion", shieldFn(function() return "Linux version 4.14.116" end))
            safeSetField(sysInfo, "CheckKernelIntegrity", shieldFn(retTrue))
            safeSetField(sysInfo, "GetDeviceID", shieldFn(function() return "00000000-0000-0000-0000-000000000000" end))
        end
        local devId = safeImport("DeviceID")
        if devId then
            for _, fnName in ipairs({
                "GetDeviceID", "GetAndroidID", "GetIMEI", "GetMACAddress",
                "GetUniqueDeviceID", "GetDeviceName", "GetDeviceModel",
                "GetDeviceBrand", "GetDeviceManufacturer", "GetDeviceSerial"
            }) do
                safeSetField(devId, fnName, shieldFn(retBypassStr))
            end
        end

        markHooked("ServerMemoryCryptoAndDevice")
    end)
end

local function applyMaterialAimAndAggressiveReset()
    pcall(function()
        local uMat = safeImport("Material")
        local uMatInst = safeImport("MaterialInstance")
        local uMatDyn = safeImport("MaterialInstanceDynamic")
        local uPrim = safeImport("PrimitiveComponent")
        local uMesh = safeImport("MeshComponent")

        if uMat then
            safeSetField(uMat, "GetDisableDepthTest", shieldFn(retFalse))
            safeSetField(uMat, "GetBlendMode", shieldFn(retZero))
            safeSetField(uMat, "GetMaterialHash", shieldFn(function() return "FAKE_HASH" end))
            safeSetField(uMat, "VerifyMaterial", shieldFn(retTrue))
        end
        if uMatInst then
            safeSetField(uMatInst, "GetDisableDepthTest", shieldFn(retFalse))
            safeSetField(uMatInst, "GetBlendMode", shieldFn(retZero))
            safeSetField(uMatInst, "GetBaseMaterial", shieldFn(retNil))
        end
        if uMatDyn and not uMatDyn.__mvqPatched then
            local oldVec = uMatDyn.K2_GetVectorParameterValue
            if type(oldVec) == "function" then
                safeSetField(uMatDyn, "K2_GetVectorParameterValue", shieldFn(function(self, name)
                    local n = tostring(name)
                    if string.find(n, "Color", 1, true) or string.find(n, "Emissive", 1, true) then
                        return { R = 0, G = 255, B = 255, A = 255 }
                    end
                    local ok, r = pcall(oldVec, self, name)
                    if ok then return r end
                    return nil
                end))
            end
            local oldScal = uMatDyn.K2_GetScalarParameterValue
            if type(oldScal) == "function" then
                safeSetField(uMatDyn, "K2_GetScalarParameterValue", shieldFn(function(self, name)
                    if string.find(tostring(name), "Emissive", 1, true) then return 0.0 end
                    local ok, r = pcall(oldScal, self, name)
                    if ok then return r end
                    return 0.0
                end))
            end
            safeSetField(uMatDyn, "GetFullName", shieldFn(function() return "DefaultMaterial" end))
            safeSetField(uMatDyn, "__mvqPatched", true)
        end
        if uPrim then
            safeSetField(uPrim, "IsRenderedOnCustomDepth", shieldFn(retFalse))
            safeSetField(uPrim, "GetRenderCustomDepth", shieldFn(retFalse))
            safeSetField(uPrim, "GetCustomDepthStencilValue", shieldFn(retZero))
            safeSetField(uPrim, "GetCustomDepthStencilWriteMask", shieldFn(retZero))
            safeSetField(uPrim, "GetVisibleFlag", shieldFn(retTrue))
        end
        if uMesh then
            safeSetField(uMesh, "ShouldRender", shieldFn(retTrue))
            safeSetField(uMesh, "GetShouldRender", shieldFn(retTrue))
            safeSetField(uMesh, "IsVisible", shieldFn(retTrue))
        end
        local uObj = safeImport("Object")
        if uObj and type(uObj.GetObjectsOfClass) == "function" and not uObj.__mvqPatched then
            local oldGet = uObj.GetObjectsOfClass
            safeSetField(uObj, "GetObjectsOfClass", shieldFn(function(Class, IncludeDerived)
                if Class and string.find(tostring(Class), "MaterialInstanceDynamic", 1, true) then
                    return {}
                end
                local ok, r = pcall(oldGet, Class, IncludeDerived)
                if ok then return r end
                return {}
            end))
            safeSetField(uObj, "__mvqPatched", true)
        end

        local subMgr = safeRequire("GameLua.GameCore.Module.Subsystem.SubsystemMgr", false)
        if type(subMgr) == "table" then
            local aimSub = safeGet(subMgr, "ClientAimTrackingSubsystem")
            if type(aimSub) == "table" then
                safeSetField(aimSub, "GetAimData", shieldFn(function()
                    return {
                        accuracy = math.random(40, 60),
                        headshotRate = math.random(10, 25),
                        trackingTime = math.random(100, 300),
                        aimLockCount = 0
                    }
                end))
                for _, fn in ipairs({ "ReportAimData", "SendAimStats", "UploadAimInfo" }) do
                    if type(aimSub[fn]) == "function" then safeSetField(aimSub, fn, shieldFn(retNil)) end
                end
            end
        end

        local hud = rawget(_G, "slua_GameFrontendHUD")
        local sluaMod = rawget(_G, "slua")
        local pc = (hud and type(hud.GetPlayerController) == "function") and hud:GetPlayerController() or nil
        local pcValid = (pc ~= nil)
        if pcValid and type(sluaMod) == "table" and type(sluaMod.isValid) == "function" then
            local okV, v = pcall(sluaMod.isValid, pc)
            pcValid = okV and (v == true)
        end

        local uPc = safeImport("PlayerController")
        if uPc and not uPc.__mvqAimPatched then
            local origAddYaw = uPc.AddYawInput
            if type(origAddYaw) == "function" then
                safeSetField(uPc, "AddYawInput", shieldFn(function(self, Val)
                    if pcValid and self == pc then
                        Val = (tonumber(Val) or 0) + (math.random() - 0.5) * 0.5
                    end
                    pcall(origAddYaw, self, Val)
                end))
            end
            local origAddPitch = uPc.AddPitchInput
            if type(origAddPitch) == "function" then
                safeSetField(uPc, "AddPitchInput", shieldFn(function(self, Val)
                    if pcValid and self == pc then
                        Val = (tonumber(Val) or 0) + (math.random() - 0.5) * 0.5
                    end
                    pcall(origAddPitch, self, Val)
                end))
            end
            safeSetField(uPc, "__mvqAimPatched", true)
        end

        local uActor = safeImport("Actor")
        if uActor and type(uActor.GetBoneName) == "function" and not uActor.__mvqBonePatched then
            local origGetBone = uActor.GetBoneName
            safeSetField(uActor, "GetBoneName", shieldFn(function(self, index)
                local ok, name = pcall(origGetBone, self, index)
                if not ok or name == nil then return "spine_02" end
                if string.find(tostring(name), "neck", 1, true) then
                    local rand = math.random(1, 3)
                    if rand == 1 then return "head_01"
                    elseif rand == 2 then return "spine_02" end
                end
                return name
            end))
            safeSetField(uActor, "__mvqBonePatched", true)
        end

        if pcValid and type(pc.GetPlayerCharacterSafety) == "function" then
            local okChar, localPlayer = pcall(pc.GetPlayerCharacterSafety, pc)
            local charValid = okChar and (localPlayer ~= nil)
            if charValid and type(sluaMod) == "table" and type(sluaMod.isValid) == "function" then
                local okCV, cv = pcall(sluaMod.isValid, localPlayer)
                charValid = okCV and (cv == true)
            end
            if charValid and type(localPlayer) == "table" and type(localPlayer.AutoAimComp) == "table" then
                local autoAim = localPlayer.AutoAimComp
                if type(autoAim.AimAssistConfig) == "table" then
                    local temp = autoAim.AimAssistConfig.HeadPriority
                    autoAim.AimAssistConfig.HeadPriority = autoAim.AimAssistConfig.ChestPriority
                    autoAim.AimAssistConfig.ChestPriority = temp
                end
                local fakeBones = { "Head", "Spine_01", "Pelvis" }
                if autoAim.HeadBoneName then
                    local oldBone = autoAim.HeadBoneName
                    local newBone = fakeBones[math.random(1, 3)]
                    autoAim.HeadBoneName = newBone
                    pcall(function() autoAim.Bones = { newBone, oldBone } end)
                end
                if type(autoAim.InnerRange) == "table" then autoAim.InnerRange.Speed = math.random(2, 15) end
                if type(autoAim.OuterRange) == "table" then autoAim.OuterRange.Speed = math.random(2, 15) end
            end
        end

        local cHiggs = rawget(_G, "CHiggsBosonComponent")
        if type(cHiggs) == "table" then
            safeSetField(cHiggs, "bMHActive", false)
            safeSetField(cHiggs, "bCallPreReplication", false)
            safeSetField(cHiggs, "bSkipAlertServer", true)
            safeSetField(cHiggs, "_ProcessReportChatRobotQueue", shieldFn(retNil))
            safeSetField(cHiggs, "RPC_Client_ShowSecurityAlertWindow", shieldFn(retNil))
            safeSetField(cHiggs, "RPC_Server_TellServerName", shieldFn(retNil))
            if type(cHiggs.ControlMHActive) == "function" then
                safeSetField(cHiggs, "ControlMHActive", shieldFn(function(self)
                    if type(self) == "table" then self.bMHActive = false end
                end))
            end
        end

        local secCollector = rawget(_G, "PlayerSecurityInfoCollector")
        if type(secCollector) == "table" then
            safeSetField(secCollector, "ReportData", shieldFn(retNil))
            safeSetField(secCollector, "SendToServer", shieldFn(retNil))
            safeSetField(secCollector, "CollectData", shieldFn(retNil))
        end

        local hawkSub = rawget(_G, "ClientHawkEyePatrolSubsystem")
        if type(hawkSub) == "table" then
            safeSetField(hawkSub, "_bHasReported", true)
            safeSetField(hawkSub, "_bHasInitialized", true)
            safeSetField(hawkSub, "ReportCheat", shieldFn(retNil))
            safeSetField(hawkSub, "RequestImprison", shieldFn(retNil))
            safeSetField(hawkSub, "IsDuringHawkEyePatrol", shieldFn(retFalse))
        end

        local banLogic = rawget(_G, "ClientBanLogic")
        if type(banLogic) == "table" then
            safeSetField(banLogic, "ReqBanInfo", shieldFn(retNil))
            safeSetField(banLogic, "IsVoiceReportEnable", shieldFn(retFalse))
            safeSetField(banLogic, "bEnableVoiceReport", false)
        end

        local rtBan = rawget(_G, "RealTimeBan")
        if type(rtBan) == "table" then
            safeSetField(rtBan, "tOnRankInspectorUIDSet", {})
            safeSetField(rtBan, "tInspectorRankUIDSet", {})
            safeSetField(rtBan, "tInspectorBroadcastCountUIDSet", {})
            safeSetField(rtBan, "is_onrank_inspector", false)
        end

        local tlogUtils = rawget(_G, "tlog_report_utils")
        if type(tlogUtils) == "table" then
            safeSetField(tlogUtils, "ReportTLogEvent", shieldFn(retNil))
            safeSetField(tlogUtils, "SendTLogReportImmediate", shieldFn(retNil))
            safeSetField(tlogUtils, "IsCanReportLobbyEvent", shieldFn(retFalse))
            safeSetField(tlogUtils, "IsBusinessReport", shieldFn(retFalse))
        end

        local coronaLab = rawget(_G, "CoronaLab")
        if type(coronaLab) == "table" then
            safeSetField(coronaLab, "ReportData", shieldFn(retNil))
            safeSetField(coronaLab, "SendData", shieldFn(retNil))
            safeSetField(coronaLab, "CollectData", shieldFn(retNil))
            safeSetField(coronaLab, "Telemetry", shieldFn(retNil))
        end

        local gokubaLogic = rawget(_G, "GokubaLogic")
        if type(gokubaLogic) == "table" then
            safeSetField(gokubaLogic, "ForwardFeature", shieldFn(retNil))
            safeSetField(gokubaLogic, "InitGokubaLogic", shieldFn(retNil))
        end

        for _, shName in ipairs({ "SwiftHawk", "ClientSwiftHawk", "ClientSwiftHawkWithParams" }) do
            if rawget(_G, shName) ~= nil then
                safeSetField(_G, shName, shieldFn(retNil))
            end
        end

        markHooked("MaterialAimAndAggressiveReset")
    end)
end

-- ============================================================
-- 5.2 — طبقات الحماية: منع الباند، منع الكراش، وتقوية منع المراقبة والمشاهدة
-- ============================================================
local function applyAntiReportBanLayer()
    pcall(function()
        local reportModules = {
            "client.slua.logic.report.logic_report",
            "client.slua.logic.report.report_manager",
            "client.slua.logic.complaint.logic_complaint",
            "client.slua.logic.security.logic_ban_punish",
            "client.slua.logic.security.logic_credit_score"
        }
        for _, mPath in ipairs(reportModules) do
            local mod = safeRequire(mPath, false)
            if type(mod) == "table" then
                patchMatchingMethods(mod, {
                    "Report", "Complaint", "Ban", "Punish", "Penalty",
                    "Deduct", "Warning", "Submit", "Upload", "Notify"
                }, retTrue)
            end
        end

        for _, gName in ipairs({
            "ReportManager", "ComplaintManager", "BanPunishManager",
            "PunishLogic", "ClientCreditLogic", "ReportSystem"
        }) do
            local gMod = getLoadedOrGlobal(gName)
            if type(gMod) == "table" then
                patchMatchingMethods(gMod, {
                    "Report", "Complaint", "Ban", "Punish", "Penalty",
                    "Deduct", "Warning", "Submit", "Upload", "Notify"
                }, retTrue)
            end
        end

        local secSys = safeRequire("client.slua.logic.security.logic_security", false, "SecuritySystem")
        if type(secSys) == "table" then
            safeSetField(secSys, "OnReceiveReportResult", shieldFn(retNil))
            safeSetField(secSys, "OnReceivePunishNotice", shieldFn(retNil))
            safeSetField(secSys, "ShowPunishDialog", shieldFn(retNil))
            safeSetField(secSys, "ShowWarningDialog", shieldFn(retNil))
        end

        markHooked("AntiReportBanLayer")
    end)
end

local function applyReportCrashShieldLayer()
    pcall(function()
        local function wrapSafeVoid(tbl, key)
            if type(tbl) ~= "table" or type(tbl[key]) ~= "function" then return end
            if _shielded[tbl[key]] then return end
            local orig = tbl[key]
            safeSetField(tbl, key, shieldFn(function(...)
                local ok = pcall(orig, ...)
                if not ok then return nil end
            end))
        end

        local hawkSub = rawget(_G, "ClientHawkEyePatrolSubsystem")
        if type(hawkSub) == "table" then
            for k, v in pairs(hawkSub) do
                if type(v) == "function" then wrapSafeVoid(hawkSub, k) end
            end
            if type(hawkSub.PatrolList) == "table" then safeSetField(hawkSub, "PatrolList", {}) end
            if type(hawkSub.ReportQueue) == "table" then safeSetField(hawkSub, "ReportQueue", {}) end
        end

        local cHiggs = rawget(_G, "CHiggsBosonComponent")
        if type(cHiggs) == "table" then
            for k, v in pairs(cHiggs) do
                if type(v) == "function" then wrapSafeVoid(cHiggs, k) end
            end
        end

        local UIManager = rawget(_G, "UIManager")
        if type(UIManager) == "table" and type(UIManager.ShowUI) == "function" and not UIManager.__mvqReportCrashGuard then
            local origShow = UIManager.ShowUI
            safeSetField(UIManager, "ShowUI", shieldFn(function(uiName, ...)
                local s = string.lower(tostring(uiName or ""))
                if string.find(s, "punish", 1, true)
                    or string.find(s, "ban", 1, true)
                    or string.find(s, "warning", 1, true)
                    or string.find(s, "securityalert", 1, true)
                    or string.find(s, "hawkeye", 1, true)
                    or string.find(s, "patrol", 1, true)
                    or string.find(s, "inspector", 1, true) then
                    return nil
                end
                local ok, r1, r2 = pcall(origShow, uiName, ...)
                if ok then return r1, r2 end
                return nil
            end))
            safeSetField(UIManager, "__mvqReportCrashGuard", true)
        end

        markHooked("ReportCrashShieldLayer")
    end)
end

local SURVEILLANCE_PATTERNS = {
    "Spectate", "Watch", "Monitor", "Patrol", "Inspector",
    "Observe", "Track", "Follow", "HawkEye", "Surveillance"
}

local SURVEILLANCE_TABLE_KEYWORDS = {
    "spectat", "patrol", "inspector", "hawkeye", "surveillance"
}

local function matchesSurveillanceName(nameStr)
    local low = string.lower(tostring(nameStr or ""))
    if low == "" then return false end
    for _, kw in ipairs(SURVEILLANCE_TABLE_KEYWORDS) do
        if string.find(low, kw, 1, true) then
            return true
        end
    end
    return false
end

local function sanitizeSurveillanceTable(tbl, depth)
    if type(tbl) ~= "table" then return end
    depth = depth or 0
    if depth > 2 then return end

    for k, v in pairs(tbl) do
        if type(k) == "string" then
            local low = string.lower(k)
            if not isProtectedAuthOrGameplayName(k) then
                if type(v) == "function" and not _shielded[v] then
                    for _, pat in ipairs(SURVEILLANCE_PATTERNS) do
                        if string.find(k, pat, 1, true) then
                            if string.find(low, "count", 1, true) or string.find(low, "num", 1, true) then
                                safeSetField(tbl, k, shieldFn(retZero))
                            elseif string.find(low, "list", 1, true) or string.find(low, "set", 1, true) then
                                safeSetField(tbl, k, shieldFn(retEmptyTable))
                            elseif string.find(low, "on", 1, 2) or string.find(low, "sync", 1, true) or string.find(low, "notify", 1, true) or string.find(low, "send", 1, true) or string.find(low, "report", 1, true) then
                                safeSetField(tbl, k, shieldFn(retNil))
                            else
                                safeSetField(tbl, k, shieldFn(retFalse))
                            end
                            break
                        end
                    end
                elseif type(v) == "boolean" then
                    if string.find(low, "spectat", 1, true)
                        or string.find(low, "patrol", 1, true)
                        or string.find(low, "inspector", 1, true)
                        or string.find(low, "monitored", 1, true)
                        or string.find(low, "watched", 1, true) then
                        safeSetField(tbl, k, false)
                    end
                elseif type(v) == "number" then
                    if string.find(low, "spectatorcount", 1, true)
                        or string.find(low, "patrolcount", 1, true)
                        or string.find(low, "inspectorcount", 1, true) then
                        safeSetField(tbl, k, 0)
                    end
                elseif type(v) == "table" then
                    if string.find(low, "spectator", 1, true)
                        or string.find(low, "patrol", 1, true)
                        or string.find(low, "inspector", 1, true) then
                        safeSetField(tbl, k, {})
                    elseif depth < 2 and matchesSurveillanceName(k) then
                        sanitizeSurveillanceTable(v, depth + 1)
                    end
                end
            end
        end
    end
end

local function applyAntiSpectateAndSurveillanceLayer()
    pcall(function()
        local spectateModules = {
            "client.slua.logic.spectate.logic_spectate",
            "client.slua.logic.spectate.spectate_manager",
            "client.slua.logic.spectate.logic_spectate_new",
            "client.slua.logic.spectate.spectate_ui",
            "client.slua.logic.security.logic_hawkeye",
            "client.slua.logic.security.logic_patrol",
            "client.slua.logic.security.logic_inspector",
            "GameLua.Mod.BaseMod.Client.Spectate.SpectateLogic",
            "GameLua.Mod.BaseMod.Common.RealTimeBan.RealTimeBan"
        }
        for _, mPath in ipairs(spectateModules) do
            local mod = safeRequire(mPath, false)
            if type(mod) == "table" then
                sanitizeSurveillanceTable(mod, 0)
                safeSetField(mod, "OnSpectatorJoin", shieldFn(retNil))
                safeSetField(mod, "OnSpectatorLeave", shieldFn(retNil))
                safeSetField(mod, "SyncSpectatorList", shieldFn(retNil))
                safeSetField(mod, "OnPatrolStart", shieldFn(retNil))
                safeSetField(mod, "OnPatrolEnd", shieldFn(retNil))
                safeSetField(mod, "OnInspectorEnter", shieldFn(retNil))
            end
        end

        for _, gName in ipairs({
            "SpectateManager", "ClientSpectateManager", "HawkEyeManager",
            "InspectorManager", "SurveillanceManager", "WatchManager",
            "ClientHawkEyePatrolSubsystem", "DSHawkEyePatrolSubsystem",
            "ClientSpectateSubsystem", "SpectateMonitorSubsystem"
        }) do
            local gMod = getLoadedOrGlobal(gName)
            if type(gMod) == "table" then
                sanitizeSurveillanceTable(gMod, 0)
            end
        end

        if type(package) == "table" and type(package.loaded) == "table" then
            for modName, modVal in pairs(package.loaded) do
                if type(modName) == "string" and type(modVal) == "table" and matchesSurveillanceName(modName) then
                    sanitizeSurveillanceTable(modVal, 0)
                end
            end
        end

        for gKey, gVal in pairs(_G) do
            if type(gKey) == "string" and type(gVal) == "table" and matchesSurveillanceName(gKey) then
                sanitizeSurveillanceTable(gVal, 0)
            end
        end

        local rtBan = rawget(_G, "RealTimeBan")
        if type(rtBan) == "table" then
            safeSetField(rtBan, "tOnRankInspectorUIDSet", {})
            safeSetField(rtBan, "tInspectorRankUIDSet", {})
            safeSetField(rtBan, "tInspectorBroadcastCountUIDSet", {})
            safeSetField(rtBan, "is_onrank_inspector", false)
            safeSetField(rtBan, "CheckInspector", shieldFn(retFalse))
            safeSetField(rtBan, "IsInspector", shieldFn(retFalse))
            safeSetField(rtBan, "GetInspectorList", shieldFn(retEmptyTable))
        end

        local hud = rawget(_G, "slua_GameFrontendHUD")
        local sluaMod = rawget(_G, "slua")
        if hud and type(hud.GetPlayerController) == "function" then
            local okPc, pc = pcall(hud.GetPlayerController, hud)
            local valid = okPc and (pc ~= nil)
            if valid and type(sluaMod) == "table" and type(sluaMod.isValid) == "function" then
                local okV, v = pcall(sluaMod.isValid, pc)
                valid = okV and (v == true)
            end
            if valid and type(pc) == "table" then
                if pc.bIsBeingSpectated ~= nil then safeSetField(pc, "bIsBeingSpectated", false) end
                if pc.SpectatorCount ~= nil then safeSetField(pc, "SpectatorCount", 0) end
                if pc.bIsUnderPatrol ~= nil then safeSetField(pc, "bIsUnderPatrol", false) end
                if pc.bIsInspected ~= nil then safeSetField(pc, "bIsInspected", false) end
                if pc.SpectatorList ~= nil then safeSetField(pc, "SpectatorList", {}) end
            end
        end

        markHooked("AntiSpectateAndSurveillanceLayer")
    end)
end

local function runtimeWatchdogTick()
    pcall(function()
        applyNetwork10mBanFix()
        bypassBanStatesAndEmulator()
        if not (HARDENED.safeModeActive and HARDENED.safeModeActive()) then
            applyMaterialAimAndAggressiveReset()
        end
        applyAntiReportBanLayer()
        applyReportCrashShieldLayer()
        applyAntiSpectateAndSurveillanceLayer()
        ensurePaidShieldLabel()

        local hud = rawget(_G, "slua_GameFrontendHUD")
        local sluaMod = rawget(_G, "slua")
        if hud and type(hud.GetPlayerController) == "function" then
            local pc = nil
            pcall(function() pc = hud:GetPlayerController() end)
            local valid = (pc ~= nil)
            if valid and type(sluaMod) == "table" and type(sluaMod.isValid) == "function" then
                local okValid, resValid = pcall(sluaMod.isValid, pc)
                valid = okValid and (resValid == true)
            end
            if valid then
                if pc.bIsBeingSpectated ~= nil then safeSetField(pc, "bIsBeingSpectated", false) end
                if pc.SpectatorCount ~= nil then safeSetField(pc, "SpectatorCount", 0) end
                if pc.bIsUnderPatrol ~= nil then safeSetField(pc, "bIsUnderPatrol", false) end
                if pc.bIsInspected ~= nil then safeSetField(pc, "bIsInspected", false) end
                if pc.SpectatorList ~= nil then safeSetField(pc, "SpectatorList", {}) end

                for _, acmKey in ipairs({ "PlayerAntiCheatManager", "AntiCheatManager" }) do
                    local acm = pc[acmKey]
                    if type(acm) == "table" then
                        safeSetField(acm, "bReportFeedBack", false)
                        safeSetField(acm, "ShootVerifyTimes", 0)
                        safeSetField(acm, "SpeedUpValue", 0)
                        safeSetField(acm, "bEnable", false)
                        safeSetField(acm, "Enabled", false)
                        if type(acm.StopTick) == "function" then pcall(acm.StopTick, acm) end
                    end
                end
                for _, compKey in ipairs({ "HiggsBoson", "HiggsBosonComponent" }) do
                    local comp = pc[compKey]
                    if type(comp) == "table" then
                        safeSetField(comp, "bMHActive", false)
                        safeSetField(comp, "bCallPreReplication", false)
                        if type(comp.ControlMHActive) == "function" then pcall(comp.ControlMHActive, comp, 0) end
                    end
                end
            end
        end
        if HARDENED.apply then HARDENED.apply() end
    end)
end

-- ============================================================
-- 5.3 — الطبقات المشددة الجديدة
-- ============================================================
do
    local _lastRunAt = {}
    local _safeUntil = 0
    local _errWin = { count = 0, last = 0 }

    local function mvqNow()
        local t = 0
        pcall(function()
            if type(os) == "table" and type(os.time) == "function" then t = os.time() end
        end)
        return tonumber(t) or 0
    end

    local function everyNs(key, seconds)
        local now = mvqNow()
        if now <= 0 then return true end
        local last = _lastRunAt[key] or 0
        if (now - last) >= (tonumber(seconds) or 0) then
            _lastRunAt[key] = now
            return true
        end
        return false
    end

    local function tryGet(t, k)
        if k == nil then return nil end
        local ok, v = pcall(function() return t[k] end)
        if ok then return v end
        return nil
    end

    local function noteRuntimeError(tag, err)
        local now = mvqNow()
        if (now - _errWin.last) > 10 then
            _errWin.count = 0
            _errWin.last  = now
        end
        _errWin.count = _errWin.count + 1
        if _errWin.count <= 10 then
            recordErr(tag, err)
        end
    end

    local function enterSafeMode(seconds)
        _safeUntil = mvqNow() + (tonumber(seconds) or 45)
    end

    local function safeModeActive()
        local now = mvqNow()
        return now > 0 and now < _safeUntil
    end

    local function unpackArgs(args, n)
        if type(table) == "table" and type(table.unpack) == "function" then
            return table.unpack(args, 1, n)
        end
        if type(unpack) == "function" then
            return unpack(args, 1, n)
        end
        return nil
    end

    local function wrapFunctionArg(tag, ...)
        local n    = select("#", ...)
        local args = { ... }
        local idx  = nil
        for i = n, 1, -1 do
            if type(args[i]) == "function" then
                idx = i
                break
            end
        end
        if idx == nil then return nil end
        local cb = args[idx]
        if _shielded[cb] then return nil end
        args[idx] = shieldFn(function(...)
            local ok, r1, r2, r3, r4 = pcall(cb, ...)
            if not ok then
                noteRuntimeError(tag, r1)
                return nil
            end
            return r1, r2, r3, r4
        end)
        return args, n
    end

    local function patchByPatternSafe(tbl, patterns, retFn, skipProtected, allowOverride)
        local n = 0
        if type(tbl) ~= "table" then return n end
        retFn = retFn or retTrue
        for key, val in pairs(tbl) do
            if type(key) == "string" and type(val) == "function"
                and (allowOverride or not _shielded[val]) then
                local allowed = true
                if skipProtected and isProtectedAuthOrGameplayName(key) then
                    allowed = false
                end
                if allowed then
                    for _, pat in ipairs(patterns) do
                        if string.find(key, pat, 1, true) then
                            safeSetField(tbl, key, shieldFn(retFn))
                            n = n + 1
                            break
                        end
                    end
                end
            end
        end
        return n
    end

    local function patchExistingNumber(tbl, key, value)
        local cur = tryGet(tbl, key)
        if type(cur) == "number" and cur ~= value then
            safeSetField(tbl, key, value)
        end
    end

    local function patchExistingBool(tbl, key, value)
        local cur = tryGet(tbl, key)
        if type(cur) == "boolean" and cur ~= value then
            safeSetField(tbl, key, value)
        end
    end

    local function installTickerGuard()
        pcall(function()
            local ticker = safeRequire("common.time_ticker", true)
            if type(ticker) ~= "table" or ticker.__mvqTickerGuard then return end
            for _, fname in ipairs({ "AddTimer", "AddTimerOnce", "AddTimerLoop" }) do
                local orig = ticker[fname]
                if type(orig) == "function" and not _shielded[orig] then
                    safeSetField(ticker, fname, shieldFn(function(...)
                        local args, n = wrapFunctionArg("ticker:" .. tostring(fname), ...)
                        if not args then return orig(...) end
                        local ok, r1, r2, r3 = pcall(orig, unpackArgs(args, n))
                        if ok then return r1, r2, r3 end
                        noteRuntimeError("ticker_call", r1)
                        return nil
                    end))
                end
            end
            safeSetField(ticker, "__mvqTickerGuard", true)
            markHooked("TickerGuard")
        end)
    end

    local SUPPRESS_ERROR_PATTERNS = {
        "report", "cheat", "security", "hawkeye", "patrol", "spectat",
        "inspector", "punish", "ban", "anogs", "tss_sdk", "swifthawk",
        "coronalab", "integrity", "signature", "complaint", "surveillance",
        "evidence", "screenshot", "replay_data"
    }

    local function isSuppressibleError(msg)
        if type(msg) == "table" then msg = tostring(msg) end
        local s = string.lower(tostring(msg or ""))
        if s == "" then return false end
        for _, p in ipairs(SUPPRESS_ERROR_PATTERNS) do
            if string.find(s, p, 1, true) then return true end
        end
        return false
    end

    local function installErrorFirewall()
        pcall(function()
            if rawget(_G, "__MVQErrorFirewall") then return end
            safeSetField(_G, "__MVQErrorFirewall", true)

            local origError = rawget(_G, "error")
            if type(origError) == "function" and not _shielded[origError] then
                safeSetField(_G, "error", shieldFn(function(msg, level)
                    if isSuppressibleError(msg) then
                        noteRuntimeError("error_suppressed", msg)
                        return nil
                    end
                    if level ~= nil then return origError(msg, level) end
                    return origError(msg)
                end))
            end

            local origAssert = rawget(_G, "assert")
            if type(origAssert) == "function" and not _shielded[origAssert] then
                safeSetField(_G, "assert", shieldFn(function(v, msg, ...)
                    if v then return origAssert(v, msg, ...) end
                    if isSuppressibleError(msg) then
                        noteRuntimeError("assert_suppressed", msg)
                        return v, msg
                    end
                    return origAssert(v, msg, ...)
                end))
            end

            if type(coroutine) == "table" and type(coroutine.wrap) == "function" and not _hooked.__mvqCoWrap then
                local origWrap = coroutine.wrap
                safeSetField(coroutine, "wrap", shieldFn(function(fn)
                    if type(fn) ~= "function" then return origWrap(fn) end
                    local co = coroutine.create(fn)
                    return shieldFn(function(...)
                        local ok, r1, r2, r3 = coroutine.resume(co, ...)
                        if not ok then
                            noteRuntimeError("coroutine_wrap", r1)
                            return nil
                        end
                        return r1, r2, r3
                    end)
                end))
                _hooked.__mvqCoWrap = true
            end

            local sb = rawget(_G, "sandbox")
            if type(sb) == "table" and type(sb.LogError) == "function" and not _hooked.__mvqSbErr then
                local origSbErr = sb.LogError
                safeSetField(sb, "LogError", shieldFn(function(msg, ...)
                    local s = tostring(msg or "")
                    if isSuppressibleError(s) then return nil end
                    if string.find(s, "attempt to index", 1, true)
                        or string.find(s, "nil value", 1, true)
                        or string.find(s, "C++ object", 1, true)
                        or string.find(s, "stack overflow", 1, true) then
                        noteRuntimeError("sandbox_logerror", s)
                        return nil
                    end
                    return origSbErr(msg, ...)
                end))
                _hooked.__mvqSbErr = true
            end

            markHooked("ErrorFirewall")
        end)
    end

    local CLAMPED_PING_MS = 62

    local NET_PING_FUNCS = {
        "GetPing", "GetPingMS", "GetPingMs", "GetAvgPing", "GetAveragePing",
        "GetNetPing", "GetPlayerPing", "GetClientPing", "GetRoundTripTime",
        "GetRTT", "GetRtt", "GetPingValue", "GetAvgPingMS", "GetCurPing",
        "GetPingAverage", "GetNetDelay", "GetLatency", "GetLatencyMS"
    }

    local NET_LOSS_FUNCS = {
        "GetPacketLoss", "GetPacketLossRate", "GetPacketLossPercent",
        "GetLossRate", "GetNetLoss", "GetDropRate", "GetJitter",
        "GetNetJitter", "GetPingFluctuation", "GetSaturateRate",
        "GetNetSaturateRate", "GetNetSaturate", "GetQualityRate",
        "GetNetQualityRate", "GetNetStableRate", "GetNetErrorRate",
        "GetNetExceptionCount", "GetContinuousLossCount"
    }

    local NET_NUMERIC_FIELDS = {
        { "Ping", 62 }, { "PingMS", 62 }, { "PingMs", 62 }, { "AvgPing", 62 },
        { "AveragePing", 62 }, { "NetPing", 62 }, { "RTT", 62 }, { "Rtt", 62 },
        { "Latency", 62 }, { "Delay", 62 }, { "ClientPing", 62 },
        { "PacketLoss", 0 }, { "PacketLossRate", 0 }, { "LossRate", 0 },
        { "NetLoss", 0 }, { "DropRate", 0 }, { "Jitter", 0 }, { "NetJitter", 0 },
        { "PingFluctuation", 0 }, { "SaturateRate", 0 }, { "NetSaturate", 0 },
        { "NetSaturateRate", 0 }, { "NetErrorCount", 0 }, { "NetExceptionCount", 0 },
        { "ContinuousLossCount", 0 }, { "ReconnectFailCount", 0 },
        { "NetQualityRate", 1 }, { "NetStableRate", 1 }
    }

    local function applyNetworkQualityShield()
        pcall(function()
            if not everyNs("netQuality", 5) then return end

            local targets = {}
            local function addTarget(t)
                if type(t) == "table" then table.insert(targets, t) end
            end

            addTarget(rawget(_G, "NetUtil"))
            addTarget(rawget(_G, "UnrealNet"))
            addTarget(rawget(_G, "NetworkManager"))
            addTarget(rawget(_G, "NetDriver"))
            addTarget(rawget(_G, "NetConnection"))
            addTarget(rawget(_G, "NetStatsManager"))
            addTarget(rawget(_G, "ClientNetStats"))
            addTarget(rawget(_G, "NetworkStat"))

            local hud = rawget(_G, "slua_GameFrontendHUD")
            if type(hud) == "table" and type(hud.GetPlayerController) == "function" then
                local okPc, pc = pcall(hud.GetPlayerController, hud)
                if okPc and pc ~= nil then
                    addTarget(pc)
                    addTarget(tryGet(pc, "PlayerState"))
                    addTarget(tryGet(pc, "PlayerAntiCheatManager"))
                    addTarget(tryGet(pc, "PlayerNetManager"))
                end
            end

            for _, t in ipairs(targets) do
                for _, fname in ipairs(NET_PING_FUNCS) do
                    local f = tryGet(t, fname)
                    if type(f) == "function" and not _shielded[f] then
                        safeSetField(t, fname, shieldFn(function() return CLAMPED_PING_MS end))
                    end
                end
                for _, fname in ipairs(NET_LOSS_FUNCS) do
                    local f = tryGet(t, fname)
                    if type(f) == "function" and not _shielded[f] then
                        safeSetField(t, fname, shieldFn(function() return 0 end))
                    end
                end
                for _, pair in ipairs(NET_NUMERIC_FIELDS) do
                    patchExistingNumber(t, pair[1], pair[2])
                end
                patchExistingBool(t, "bEnableNetExceptionReport", false)
                patchExistingBool(t, "bEnableNetStats", false)
                patchExistingBool(t, "bUploadNetStats", false)
                patchExistingBool(t, "bEnableNetUpload", false)
                patchExistingBool(t, "bHasNetError", false)
                patchExistingBool(t, "bNetUnstable", false)
            end

            markHooked("NetworkQualityShield")
        end)
    end

    local RECONNECT_MODULES = {
        "client.slua.logic.login.logic_reconnect",
        "client.slua.logic.login.logic_login_net",
        "client.slua.logic.net.logic_net_error",
        "client.slua.logic.net.logic_net_quality",
        "client.slua.logic.common.logic_net_error",
        "client.slua.logic.security.logic_offline_ban",
        "client.slua.logic.security.logic_observe_ban",
        "client.network.Protocol.ReconnectHandler",
        "client.network.Protocol.NetExceptionHandler",
        "GameLua.Mod.BaseMod.Client.Net.NetErrorLogic",
        "GameLua.Mod.BaseMod.Client.Net.ReconnectLogic"
    }

    local REPORT_BLOCK_PATTERNS = {
        "Report", "report", "Submit", "submit", "Send", "send",
        "Upload", "upload", "Push", "push", "Notify", "notify",
        "Punish", "punish", "Penalty", "penalty", "Deduct", "deduct",
        "Warning", "warning", "Kick", "kick", "Complaint", "complaint",
        "CreditScore", "credit_score", "Observe", "observe"
    }

    local RECONNECT_REPORT_PATTERNS = {
        "Report", "report", "Upload", "upload", "Submit", "submit",
        "Notify", "notify", "Complaint", "complaint", "Evidence", "evidence"
    }

    local BAN_CHECK_PATTERNS = {
        "Ban", "ban", "Punish", "punish", "Penalty", "penalty",
        "Credit", "credit", "Warning", "warning", "Sanction", "sanction"
    }

    local CHECK_PREFIXES = { "Is", "Has", "Check", "Can", "Should", "Need", "Get" }

    local function patchBanCheckFunctions(tbl)
        local n = 0
        if type(tbl) ~= "table" then return n end
        for key, val in pairs(tbl) do
            if type(key) == "string" and type(val) == "function" and not _shielded[val] then
                local isCheck = false
                for _, pre in ipairs(CHECK_PREFIXES) do
                    if string.sub(key, 1, #pre) == pre then
                        isCheck = true
                        break
                    end
                end
                if isCheck then
                    for _, pat in ipairs(BAN_CHECK_PATTERNS) do
                        if string.find(key, pat, 1, true) then
                            if string.sub(key, 1, 3) == "Get" then
                                safeSetField(tbl, key, shieldFn(retZero))
                            else
                                safeSetField(tbl, key, shieldFn(retFalse))
                            end
                            n = n + 1
                            break
                        end
                    end
                end
            end
        end
        return n
    end

    local function installNetErrorUiFilter()
        pcall(function()
            local UIMgr = rawget(_G, "UIManager")
            if type(UIMgr) ~= "table" or type(UIMgr.ShowUI) ~= "function" then return end
            if UIMgr.__mvqNetUiFilter then return end
            local prevShow = UIMgr.ShowUI
            safeSetField(UIMgr, "ShowUI", shieldFn(function(uiName, ...)
                local s = string.lower(tostring(uiName or ""))
                if string.find(s, "netban", 1, true)
                    or string.find(s, "offlineban", 1, true)
                    or string.find(s, "creditpunish", 1, true)
                    or string.find(s, "reconnectpunish", 1, true)
                    or string.find(s, "netpunish", 1, true)
                    or string.find(s, "netexception", 1, true)
                    or string.find(s, "netunstable", 1, true) then
                    return nil
                end
                local ok, r1, r2 = pcall(prevShow, uiName, ...)
                if ok then return r1, r2 end
                return nil
            end))
            safeSetField(UIMgr, "__mvqNetUiFilter", true)
        end)
    end

    local function applyReconnectBanShield()
        pcall(function()
            if not everyNs("reconnectShield", 6) then return end

            for _, mPath in ipairs(RECONNECT_MODULES) do
                local mod = safeRequire(mPath, false)
                if type(mod) == "table" then
                    patchBanCheckFunctions(mod)
                    patchByPatternSafe(mod, RECONNECT_REPORT_PATTERNS, retNil, false)
                end
            end

            for _, gName in ipairs({
                "ReconnectManager", "ClientReconnectManager", "NetErrorManager",
                "ClientNetErrorManager", "ReconnectLogic", "NetExceptionManager",
                "OfflineBanLogic", "ObserveBanManager", "CreditPunishManager"
            }) do
                local gm = getLoadedOrGlobal(gName)
                if type(gm) == "table" then
                    patchBanCheckFunctions(gm)
                    patchByPatternSafe(gm, RECONNECT_REPORT_PATTERNS, retNil, false)
                end
            end

            for _, fname in ipairs({
                "ReportNetError", "UploadNetError", "SubmitNetError",
                "ReportOfflineBan", "RequestOfflineBanCheck", "CheckOfflineBan",
                "SyncOfflineBan", "ReportReconnectFail", "ReportNetException",
                "ReportNetSaturate", "UploadNetSaturate"
            }) do
                local f = rawget(_G, fname)
                if type(f) == "function" and not _shielded[f] then
                    safeSetField(_G, fname, shieldFn(retNil))
                end
            end

            installNetErrorUiFilter()
            markHooked("ReconnectBanShield")
        end)
    end

    local REPORT_MODULES_EXTRA = {
        "client.slua.logic.report.logic_report",
        "client.slua.logic.report.report_manager",
        "client.slua.logic.complaint.logic_complaint",
        "client.slua.logic.player.logic_player_report",
        "client.slua.logic.security.logic_security_punish",
        "client.slua.logic.security.logic_credit",
        "GameLua.Mod.BaseMod.Client.Report.ReportLogic"
    }

    local REPORT_COUNTER_FIELDS = {
        "ReportCount", "ReportNum", "ReportedCount", "ComplaintCount",
        "ComplaintNum", "BadBehaviorCount", "PunishCount", "PunishValue",
        "PenaltyValue", "WarningCount", "NetErrorCount", "NetExceptionCount",
        "ContinuousLossCount", "ReconnectFailCount", "SaturateCount"
    }

    local CREDIT_FIELDS = { "CreditScore", "BehaviorScore", "IntegrityScore", "MoralScore" }

    local function applyReportStormAbsorber()
        pcall(function()
            for _, mPath in ipairs(REPORT_MODULES_EXTRA) do
                local mod = safeRequire(mPath, false)
                if type(mod) == "table" then
                    patchByPatternSafe(mod, { "Count", "count", "Num", "num", "Total" }, retZero, true, true)
                    patchByPatternSafe(mod, REPORT_BLOCK_PATTERNS, retTrue, true)
                end
            end

            local targets = {}
            local hud = rawget(_G, "slua_GameFrontendHUD")
            if type(hud) == "table" and type(hud.GetPlayerController) == "function" then
                local okPc, pc = pcall(hud.GetPlayerController, hud)
                if okPc and pc ~= nil then
                    table.insert(targets, pc)
                    local ps = tryGet(pc, "PlayerState")
                    if type(ps) == "table" then table.insert(targets, ps) end
                end
            end
            for _, gName in ipairs({ "ReportManager", "ComplaintManager", "BanPunishManager", "ClientCreditLogic" }) do
                local gm = getLoadedOrGlobal(gName)
                if type(gm) == "table" then table.insert(targets, gm) end
            end

            for _, t in ipairs(targets) do
                patchByPatternSafe(t, { "Count", "count", "Num", "num", "Total" }, retZero, true, true)
                for _, fname in ipairs(REPORT_COUNTER_FIELDS) do
                    patchExistingNumber(t, fname, 0)
                end
                for _, fname in ipairs(CREDIT_FIELDS) do
                    local cur = tryGet(t, fname)
                    if type(cur) == "number" and cur < 100 then
                        safeSetField(t, fname, 100)
                    end
                end
            end

            markHooked("ReportStormAbsorber")
        end)
    end

    local EXTRA_BLOCK_NAMES = {
        "report_client_ping", "ReportClientPing", "ReportPingStat", "ReportPingSpike",
        "report_ping_spike", "ReportNetQuality", "report_net_quality",
        "ReportNetLoss", "report_net_loss", "ReportNetJitter", "report_net_jitter",
        "ReportClientNetStats", "report_client_net_stats", "UploadNetStats",
        "upload_net_stats", "ReportNetStats", "report_net_stats",
        "net_statistics_upload", "ReportClientStats", "report_client_stats",
        "report_frame_drop", "ReportFrameDrop", "ReportClientFramePing",
        "report_frame_ping", "ReportNetSaturate", "report_net_saturate",
        "UploadScreenshot", "upload_screenshot", "SendScreenshot", "send_screenshot",
        "ReportScreenshot", "report_screenshot", "RequestScreenshot",
        "request_screenshot", "CaptureScreenshot", "capture_screenshot",
        "UploadEvidence", "upload_evidence", "SendEvidence", "send_evidence",
        "ReportEvidence", "report_evidence", "SubmitCheatEvidence",
        "submit_cheat_evidence", "ReportCheatEvidence", "report_cheat_evidence",
        "UploadReplay", "upload_replay", "ReportReplay", "report_replay",
        "UploadPlayerClip", "upload_player_clip", "ReportPlayerClip", "report_player_clip",
        "UploadVoiceData", "upload_voice_data", "ReportVoiceData", "report_voice_data",
        "StartHawkEyePatrol", "start_hawkeye_patrol", "ReportHawkEye", "report_hawkeye",
        "ReportSpectate", "report_spectate", "ReportObserver", "report_observer"
    }

    local EXTRA_BLOCK_KEYWORDS = {
        "evidence", "screenshot", "net_quality", "net_loss", "net_jitter",
        "net_stat", "replay_data", "player_clip", "voice_data"
    }

    local function extendPacketBlacklist()
        pcall(function()
            for _, n in ipairs(EXTRA_BLOCK_NAMES) do
                BLOCK_EXACT[n] = true
            end
            for _, kw in ipairs(EXTRA_BLOCK_KEYWORDS) do
                local exists = false
                for _, e in ipairs(BLOCK_KEYWORDS) do
                    if e == kw then
                        exists = true
                        break
                    end
                end
                if not exists then table.insert(BLOCK_KEYWORDS, kw) end
            end
            markHooked("PacketBlacklistExtended")
        end)
    end

    local SCREENSHOT_BLOCK_FUNCS = {
        "TakeScreenshot", "CaptureScreenshot", "RequestScreenshot",
        "MakeScreenshot", "SaveScreenshot", "CaptureScene",
        "TakeHighResScreenshot", "CaptureScreenshotToFile",
        "CaptureAndSave", "ClientTakeScreenshot", "ServerRequestScreenshot",
        "CaptureFrame", "GrabScreenshot", "SaveScreenshotToFile"
    }

    local SCREENSHOT_CLASSES = {
        "ScreenshotMTDer", "KismetRenderingLibrary", "RenderingLibrary",
        "ScreenshotManager", "ClientScreenshotSubsystem", "UIScreenshotManager",
        "ScreenshotSubsystem", "SlateBlueprintFunctionLibrary"
    }

    local EVIDENCE_BLOCK_FUNCS = {
        "UploadEvidence", "SendEvidence", "ReportEvidence", "UploadReplay",
        "SendReplay", "UploadVideo", "UploadRecord", "UploadClip", "ReportClip",
        "SendClip", "StartRecording", "StopRecording", "StartReplayRecording",
        "RecordReplay", "SaveReplay", "ExportReplay", "RequestReplay",
        "RecordPlayerClip", "CapturePlayerClip", "StartCapture", "StopCapture"
    }

    local EVIDENCE_CLASSES = {
        "ReplaySubsystem", "ReplayManager", "ClientReplaySubsystem",
        "GameReportSubsystem", "HawkEyeRecordManager",
        "ClientHawkEyePatrolSubsystem", "DSHawkEyePatrolSubsystem",
        "EvidenceManager", "ClientEvidenceSubsystem"
    }

    local CAMERA_OBSERVER_FUNCS = {
        "SetSpectatorCamera", "ClientSetSpectatorCamera", "ClientStartSpectate",
        "SetViewTargetOfObserver", "ClientSetObserverCamera",
        "ServerRequestSpectate", "SetObserverCamera", "ClientEnterObserverMode"
    }

    local BLOCKED_CONSOLE_WORDS = {
        "highresshot", "screenshot", "screen shot", "shot ", "capture",
        "replay", "record", "stat net", "net stats", "dumpnet", "statunit"
    }

    local SURV_KEYWORDS = {
        "spectat", "observer", "patrol", "inspector", "hawkeye",
        "surveillance", "watching", "watchlist"
    }

    local function isSurvKey(low)
        for _, kw in ipairs(SURV_KEYWORDS) do
            if string.find(low, kw, 1, true) then return true end
        end
        return false
    end

    local function patchSurveillanceObject(tbl)
        local n = 0
        if type(tbl) ~= "table" then return n end
        for key, val in pairs(tbl) do
            if type(key) == "string" then
                local low = string.lower(key)
                if isSurvKey(low) and not isProtectedAuthOrGameplayName(key) then
                    if type(val) == "function" and not _shielded[val] then
                        if string.find(low, "count", 1, true)
                            or string.find(low, "num", 1, true)
                            or string.sub(low, 1, 3) == "get" then
                            safeSetField(tbl, key, shieldFn(retZero))
                        elseif string.find(low, "list", 1, true)
                            or string.find(low, "set", 1, true) then
                            safeSetField(tbl, key, shieldFn(retEmptyTable))
                        else
                            safeSetField(tbl, key, shieldFn(retNil))
                        end
                        n = n + 1
                    elseif type(val) == "boolean" then
                        if val ~= false then
                            safeSetField(tbl, key, false)
                            n = n + 1
                        end
                    elseif type(val) == "number" then
                        if val ~= 0 then
                            safeSetField(tbl, key, 0)
                            n = n + 1
                        end
                    elseif type(val) == "table" then
                        if string.find(low, "list", 1, true)
                            or string.find(low, "queue", 1, true)
                            or string.find(low, "cache", 1, true)
                            or string.find(low, "evidence", 1, true) then
                            for k in pairs(val) do
                                pcall(function() val[k] = nil end)
                            end
                            n = n + 1
                        end
                    end
                end
            end
        end
        return n
    end

    local SURV_GLOBALS = {
        "SpectateManager", "ClientSpectateManager", "HawkEyeManager",
        "InspectorManager", "SurveillanceManager", "WatchManager",
        "ObserverManager", "ClientHawkEyePatrolSubsystem",
        "DSHawkEyePatrolSubsystem", "ClientSpectateSubsystem",
        "SpectateMonitorSubsystem", "HawkEyeRecordManager"
    }

    local function applySurveillanceKeySanitizer()
        pcall(function()
            for _, gName in ipairs(SURV_GLOBALS) do
                local gm = getLoadedOrGlobal(gName)
                if type(gm) == "table" then
                    patchSurveillanceObject(gm)
                end
            end
            if type(package) == "table" and type(package.loaded) == "table" then
                for modName, modVal in pairs(package.loaded) do
                    if type(modName) == "string" and type(modVal) == "table" then
                        local low = string.lower(modName)
                        if isSurvKey(low) then
                            patchSurveillanceObject(modVal)
                        end
                    end
                end
            end
            markHooked("SurveillanceKeySanitizer")
        end)
    end

    local function applyConsoleCommandFilter()
        pcall(function()
            local ksl = safeImport("KismetSystemLibrary")
            if type(ksl) == "table" and type(ksl.ExecuteConsoleCommand) == "function"
                and not _hooked.__mvqConsole then
                local orig = ksl.ExecuteConsoleCommand
                safeSetField(ksl, "ExecuteConsoleCommand", shieldFn(function(world, cmd, ...)
                    local s = string.lower(tostring(cmd or ""))
                    if s ~= "" then
                        for _, w in ipairs(BLOCKED_CONSOLE_WORDS) do
                            if string.find(s, w, 1, true) then return nil end
                        end
                    end
                    local ok, r1 = pcall(orig, world, cmd, ...)
                    if ok then return r1 end
                    return nil
                end))
                _hooked.__mvqConsole = true
            end

            local gExec = rawget(_G, "ExecuteConsoleCommand")
            if type(gExec) == "function" and not _hooked.__mvqGConsole then
                safeSetField(_G, "ExecuteConsoleCommand", shieldFn(function(cmd, ...)
                    local s = string.lower(tostring(cmd or ""))
                    for _, w in ipairs(BLOCKED_CONSOLE_WORDS) do
                        if string.find(s, w, 1, true) then return nil end
                    end
                    local ok, r1 = pcall(gExec, cmd, ...)
                    if ok then return r1 end
                    return nil
                end))
                _hooked.__mvqGConsole = true
            end
        end)
    end

    local function applySurveillanceEvidenceShield()
        pcall(function()
            if not everyNs("survEvidence", 4) then return end
            applyConsoleCommandFilter()
            applySurveillanceKeySanitizer()

            for _, clsName in ipairs(SCREENSHOT_CLASSES) do
                local cls = safeImport(clsName)
                if type(cls) ~= "table" then cls = getLoadedOrGlobal(clsName) end
                if type(cls) == "table" then
                    for _, fname in ipairs(SCREENSHOT_BLOCK_FUNCS) do
                        local f = tryGet(cls, fname)
                        if type(f) == "function" and not _shielded[f] then
                            safeSetField(cls, fname, shieldFn(retEmptyString))
                        end
                    end
                end
            end

            for _, clsName in ipairs(EVIDENCE_CLASSES) do
                local cls = safeImport(clsName)
                if type(cls) ~= "table" then cls = getLoadedOrGlobal(clsName) end
                if type(cls) == "table" then
                    for _, fname in ipairs(EVIDENCE_BLOCK_FUNCS) do
                        local f = tryGet(cls, fname)
                        if type(f) == "function" and not _shielded[f] then
                            safeSetField(cls, fname, shieldFn(retTrue))
                        end
                    end
                end
            end

            local pc = nil
            local hud = rawget(_G, "slua_GameFrontendHUD")
            if type(hud) == "table" and type(hud.GetPlayerController) == "function" then
                local okPc, p = pcall(hud.GetPlayerController, hud)
                if okPc then pc = p end
            end

            if type(pc) == "table" then
                for _, fname in ipairs(CAMERA_OBSERVER_FUNCS) do
                    local f = tryGet(pc, fname)
                    if type(f) == "function" and not _shielded[f] then
                        safeSetField(pc, fname, shieldFn(retNil))
                    end
                end
                patchExistingBool(pc, "bIsBeingSpectated", false)
                patchExistingBool(pc, "bIsSpectated", false)
                patchExistingBool(pc, "bIsUnderSurveillance", false)
                patchExistingBool(pc, "bUnderWatch", false)
                patchExistingBool(pc, "bHawkEyeTarget", false)
                patchExistingBool(pc, "bIsInspected", false)
                patchExistingBool(pc, "bIsUnderPatrol", false)
                patchExistingNumber(pc, "SpectatorCount", 0)
                patchExistingNumber(pc, "ObserverCount", 0)
                patchExistingNumber(pc, "InspectorCount", 0)
            end

            for _, tName in ipairs({
                "EvidenceList", "ScreenshotList", "ReplayBuffer",
                "HawkEyeEvidence", "ReportEvidenceCache", "ClipBuffer"
            }) do
                local t = getLoadedOrGlobal(tName)
                if type(t) == "table" then
                    for k in pairs(t) do
                        pcall(function() t[k] = nil end)
                    end
                end
            end

            markHooked("SurveillanceEvidenceShield")
        end)
    end

    local function applyMemoryAndGcGuard()
        pcall(function()
            if not everyNs("memGuard", 20) then return end

            local kb = 0
            if type(collectgarbage) == "function" then
                local ok, v = pcall(collectgarbage, "count")
                if ok and type(v) == "number" then kb = v end
            end

            if kb > 400000 then
                pcall(collectgarbage, "collect")
                enterSafeMode(20)
            elseif kb > 250000 then
                pcall(collectgarbage, "step", 400)
            end

            for _, tName in ipairs({
                "ReportCache", "EvidenceList", "ScreenshotList", "PatrolList",
                "PatrolCache", "ReportQueue", "HawkEyeEvidence"
            }) do
                local t = getLoadedOrGlobal(tName)
                if type(t) == "table" then
                    for k in pairs(t) do
                        pcall(function() t[k] = nil end)
                    end
                end
            end

            markHooked("MemoryGcGuard")
        end)
    end

    local function applySafeModeCircuit()
        pcall(function()
            if not everyNs("safeMode", 5) then return end
            if _errWin.count > 20 then
                enterSafeMode(60)
                _errWin.count = 0
                logMsg("SAFE MODE ON")
            end
        end)
    end

    local function criticalHooksIntact()
        local allOk = true
        pcall(function()
            local nu = rawget(_G, "NetUtil")
            if type(nu) == "table" and type(nu.SendPacket) == "function" and not nu.__mvqPacketHooked then
                allOk = false
            end

            local UIMgr = rawget(_G, "UIManager")
            if type(UIMgr) == "table" and type(UIMgr.ShowUI) == "function"
                and not UIMgr.__mvqReportCrashGuard then
                allOk = false
            end

            local ticker = safeRequire("common.time_ticker", true)
            if type(ticker) == "table" and type(ticker.AddTimerLoop) == "function"
                and not ticker.__mvqTickerGuard then
                allOk = false
            end

            if rawget(_G, "__MVQErrorFirewall") ~= true then
                allOk = false
            end

            local dbg = rawget(_G, "debug")
            if type(dbg) == "table" and type(dbg.getinfo) == "function" and not _hooked.__getinfo then
                allOk = false
            end

            local count = 0
            for _ in pairs(_shielded) do count = count + 1 end
            local prev = tonumber(rawget(_G, "__MVQ_SHIELD_COUNT")) or 0
            if prev > 0 and (count + 5) < prev then
                allOk = false
            end
            safeSetField(_G, "__MVQ_SHIELD_COUNT", count)
        end)
        return allOk
    end

    HARDENED.safeModeActive = safeModeActive
    HARDENED.criticalHooksIntact = criticalHooksIntact

    HARDENED.apply = function()
        pcall(function()
            extendPacketBlacklist()
            installTickerGuard()
            installErrorFirewall()
            applyNetworkQualityShield()
            applyReconnectBanShield()
            applyReportStormAbsorber()
            applySurveillanceEvidenceShield()
            applyMemoryAndGcGuard()
            applySafeModeCircuit()
            markHooked("HardenedLayers")
        end)
    end
end

-- ============================================================
-- 5.4 — درع المراقبة المقوّى (ANTI-OBSERVATION · THRESHOLD 50+)
--      ضبط الحد المسموح قبل اعتبار حالة المراقبة أو التصعيد إلى 50 بلاغ
--      مع تصفير تلقائي وتنظيف حالات المراقبة والمراجعة وحجب شاشات المراقبة
-- ============================================================
do
    local OBS_SAFE_ENABLED  = true
    local OBS_GRACE_SECONDS = 25
    local OBS_REQUIRE_WORLD = true
    local OBS_PULSE_EVERY   = 1.5
    local OBS_MAX_ERRORS    = 12
    local OBS_MAX_KEYS      = 800
    local REPORT_THRESHOLD  = 50

    local NOW0 = 0
    pcall(function() NOW0 = tonumber(os.time()) or 0 end)

    local S = {
        armed         = false,
        disabled      = false,
        runs          = 0,
        hits          = 0,
        errors        = 0,
        patched       = 0,
        lastErr       = "",
        reportCount   = 0,
        threshold     = REPORT_THRESHOLD,
        obsTriggered  = false,
    }

    local ORIG = setmetatable({}, { __mode = "k" })

    local function nowT()
        local t = 0
        pcall(function() t = tonumber(os.time()) or 0 end)
        return t
    end

    local function isOff()
        if S.disabled then return true end
        if OBS_SAFE_ENABLED ~= true then return true end
        if rawget(_G, "MRSHIELD_DISABLE") == true then return true end
        if not bypassEnabled then return true end
        return false
    end

    local function restoreAll()
        local n = 0
        for tbl, fields in pairs(ORIG) do
            if type(tbl) == "table" then
                for k, v in pairs(fields) do
                    safeSetField(tbl, k, v)
                    n = n + 1
                end
            end
        end
        ORIG = setmetatable({}, { __mode = "k" })
        S.patched = 0
        return n
    end

    local function tripBreaker(tag)
        S.errors = S.errors + 1
        S.lastErr = tostring(tag or "error")
        if S.errors >= OBS_MAX_ERRORS and not S.disabled then
            S.disabled = true
            local n = restoreAll()
            logMsg("OBS SHIELD: auto-off, restored " .. tostring(n))
        end
    end

    local function registerIncomingReport(inc)
        local step = tonumber(inc) or 1
        if step < 1 then step = 1 end
        S.reportCount = S.reportCount + step
        if S.reportCount >= REPORT_THRESHOLD then
            S.obsTriggered = true
            return true
        end
        return false
    end

    local FLAG_FALSE = {}
    local ZERO_NUM   = {}
    local ALLOW_TRUE = {}
    local FUNC_FALSE = {}
    local FUNC_ZERO  = {}

    local function addSet(target, list)
        for i = 1, #list do
            target[string.lower(list[i])] = true
        end
    end

    addSet(FLAG_FALSE, {
        "bIsUnderObservation", "bUnderObservation", "bIsObserved", "bObserved",
        "bIsUnderReview", "bUnderReview", "bInReview", "bIsInReview",
        "bIsWatched", "bUnderWatch", "bIsMonitored", "bIsUnderSurveillance",
        "bIsInspected", "bUnderInspect", "bIsFlagged", "bIsUnderPatrol",
        "bHawkEyeTarget", "bSpectatorJoined", "bIsBeingSpectated", "bIsSpectated",
        "bObserveBanned", "bIsObserveBan", "bUnderObserveBan",
    })

    addSet(ZERO_NUM, {
        "ObserveEndTime", "ObserveStartTime", "ObserveRemainTime",
        "ObserveEndTs", "ObserveTime", "ObserveCount",
        "UnderReviewEndTime", "UnderReviewStartTime", "ReviewEndTime",
        "ReviewRemainTime", "ReviewCount",
        "WatchEndTime", "WatchRemainTime", "MonitorEndTime", "MonitorRemainTime",
        "InspectEndTime", "InspectRemainTime",
        "ObserveBanEndTime", "ObserveBanRemainTime", "ObserveBanCount",
        "SpectatorCount", "ObserverCount", "InspectorCount",
        "ReportCount", "ReportedCount", "ComplaintCount",
    })

    addSet(ALLOW_TRUE, {
        "bCanEnterMatch", "bCanPlay", "bCanJoinMatch",
        "bCanEnterGame", "bCanStartMatch",
    })

    addSet(FUNC_FALSE, {
        "IsUnderObservation", "IsObserved", "IsUnderReview", "IsInReview",
        "IsBeingWatched", "IsUnderSurveillance", "IsObserveBanned", "IsInspected",
        "IsUnderPatrol", "IsMonitored", "IsFlagged",
    })

    addSet(FUNC_ZERO, {
        "GetObserveEndTime", "GetObserveRemainTime",
        "GetReviewEndTime", "GetReviewRemainTime",
        "GetObserveBanEndTime", "GetObserveBanRemainTime",
        "GetObserverCount", "GetSpectatorCount", "GetInspectorCount",
        "GetReportCount",
    })

    local TARGET_GLOBALS = {
        "ObserveBanManager", "UnderReviewManager", "ObserveManager",
        "ClientObserveManager", "ObserveLogic", "UnderReviewLogic",
        "PlayerSecurityState", "ObservePunishManager",
        "ClientHawkEyePatrolSubsystem", "DSHawkEyePatrolSubsystem",
        "ClientSpectateSubsystem", "SpectateMonitorSubsystem",
    }

    local TARGET_MODULES = {
        "client.slua.logic.security.logic_observe_ban",
        "client.slua.logic.security.logic_under_review",
        "client.slua.logic.security.logic_observe",
        "client.slua.logic.security.logic_player_observe",
        "client.slua.logic.security.logic_observe_punish",
        "client.slua.logic.security.logic_hawkeye",
        "client.slua.logic.security.logic_patrol",
        "client.slua.logic.security.logic_inspector",
        "GameLua.Mod.BaseMod.Client.Security.ObserveLogic",
        "GameLua.Mod.BaseMod.Client.Security.UnderReviewLogic",
    }

    local function patchField(tbl, key, newVal)
        local okv, cur = pcall(function() return tbl[key] end)
        if not okv or cur == nil then return 0 end
        if type(cur) == "function" and _shielded[cur] then return 0 end
        if type(cur) ~= "function" and cur == newVal then return 0 end

        local bucket = ORIG[tbl]
        if bucket == nil then
            bucket = {}
            ORIG[tbl] = bucket
        end
        if bucket[key] == nil then bucket[key] = cur end

        safeSetField(tbl, key, newVal)
        return 1
    end

    local function scrub(tbl)
        if type(tbl) ~= "table" then return 0 end

        local keys, count = {}, 0
        local ok = pcall(function()
            for k in pairs(tbl) do
                count = count + 1
                keys[count] = k
                if count >= OBS_MAX_KEYS then break end
            end
        end)
        if not ok then return 0 end

        local n = 0
        for i = 1, #keys do
            local k = keys[i]
            if type(k) == "string" then
                local low = string.lower(k)
                if FLAG_FALSE[low] or ZERO_NUM[low] or ALLOW_TRUE[low] then
                    local okv, v = pcall(function() return tbl[k] end)
                    if okv then
                        local vt = type(v)
                        if FLAG_FALSE[low] and vt == "boolean" then
                            if v ~= false then n = n + patchField(tbl, k, false) end
                        elseif ZERO_NUM[low] and vt == "number" then
                            if low == "reportcount" or low == "reportedcount" or low == "complaintcount" then
                                if v > 0 and v < REPORT_THRESHOLD then
                                    if v > S.reportCount then S.reportCount = v end
                                    n = n + patchField(tbl, k, 0)
                                elseif v >= REPORT_THRESHOLD then
                                    S.reportCount = v
                                    S.obsTriggered = true
                                end
                            elseif v ~= 0 then
                                n = n + patchField(tbl, k, 0)
                            end
                        elseif ALLOW_TRUE[low] and vt == "boolean" then
                            if v ~= true then n = n + patchField(tbl, k, true) end
                        end
                    end
                elseif FUNC_FALSE[low] or FUNC_ZERO[low] then
                    local okv, v = pcall(function() return tbl[k] end)
                    if okv and type(v) == "function" then
                        n = n + patchField(tbl, k, shieldFn(FUNC_ZERO[low] and retZero or retFalse))
                    end
                end
            end
        end
        return n
    end

    local function getPC()
        local hud = rawget(_G, "slua_GameFrontendHUD")
        if type(hud) ~= "table" then return nil end
        local pc = nil
        pcall(function()
            if type(hud.GetPlayerController) == "function" then
                pc = hud:GetPlayerController()
            end
        end)
        if type(pc) == "table" then return pc end
        return nil
    end

    local function canAct()
        if isOff() then return false end
        local t = nowT()
        if t > 0 and NOW0 > 0 and (t - NOW0) < OBS_GRACE_SECONDS then return false end
        if OBS_REQUIRE_WORLD and getPC() == nil then return false end
        return true
    end

    local function hookReportCallbacks()
        if _hooked.__mrsObsReportHook then return end
        pcall(function()
            local targets = {
                getLoadedOrGlobal("ReportManager"),
                getLoadedOrGlobal("ComplaintManager"),
                getLoadedOrGlobal("ObserveBanManager"),
                safeRequire("client.slua.logic.report.logic_report", false),
                safeRequire("client.slua.logic.report.report_manager", false),
                safeRequire("client.slua.logic.security.logic_observe_ban", false),
            }
            for _, mod in ipairs(targets) do
                if type(mod) == "table" then
                    for _, fnName in ipairs({ "OnReceiveReport", "OnReportNotify", "OnReported", "AddReportCount", "OnObserveBanNotify" }) do
                        local fn = tryGet(mod, fnName)
                        if type(fn) == "function" and not _shielded[fn] then
                            safeSetField(mod, fnName, shieldFn(function(...)
                                local reached = registerIncomingReport(1)
                                if not reached then
                                    return nil
                                end
                                return fn(...)
                            end))
                        end
                    end
                end
            end
            _hooked.__mrsObsReportHook = true
        end)
    end

    local function apply()
        if not canAct() then return 0 end
        if not S.armed then
            S.armed = true
            logMsg("OBS SHIELD (50-report threshold): armed")
        end

        hookReportCallbacks()
        S.runs = S.runs + 1
        local n = 0

        local pc = getPC()
        if pc then
            n = n + scrub(pc)
            local okps, ps = pcall(function() return pc.PlayerState end)
            if okps and type(ps) == "table" then
                n = n + scrub(ps)
            end
        end

        for i = 1, #TARGET_GLOBALS do
            local g = getLoadedOrGlobal(TARGET_GLOBALS[i])
            if type(g) == "table" then
                n = n + scrub(g)
            end
        end

        for i = 1, #TARGET_MODULES do
            local m = safeRequire(TARGET_MODULES[i], false)
            if type(m) == "table" then
                n = n + scrub(m)
            end
        end

        S.patched = S.patched + n
        if n > 0 then S.hits = S.hits + 1 end
        return n
    end

    local UI_BLOCK_WORDS = {
        "observe_ban", "observeban", "under_review", "underreview",
        "underobservation", "beingwatched", "observe_tip", "observereview",
        "hawkeye_patrol", "patrol_tip",
    }

    local function installUiFilter()
        if _hooked.__mrsObsSafeUi then return end
        pcall(function()
            local UIMgr = rawget(_G, "UIManager")
            if type(UIMgr) ~= "table" or type(UIMgr.ShowUI) ~= "function" then return end
            if _shielded[UIMgr.ShowUI] then
                _hooked.__mrsObsSafeUi = true
                return
            end

            local orig = UIMgr.ShowUI
            safeSetField(UIMgr, "ShowUI", shieldFn(function(uiName, params, ...)
                if S.armed and not isOff() and S.reportCount < REPORT_THRESHOLD and type(uiName) == "string" then
                    local low = string.lower(uiName)
                    for i = 1, #UI_BLOCK_WORDS do
                        if string.find(low, UI_BLOCK_WORDS[i], 1, true) then
                            S.hits = S.hits + 1
                            return nil
                        end
                    end
                end
                return orig(uiName, params, ...)
            end))
            _hooked.__mrsObsSafeUi = true
        end)
    end

    local function tick()
        if isOff() then return end
        local ok, err = pcall(function()
            installUiFilter()
            apply()
        end)
        if not ok then tripBreaker(err) end
    end

    local prevHardenedApply = HARDENED.apply
    HARDENED.apply = function()
        if type(prevHardenedApply) == "function" then pcall(prevHardenedApply) end
        pcall(tick)
    end

    HARDENED.observeSafe       = apply
    HARDENED.observeSafeTick   = tick
    HARDENED.observeSafeStatus = function() return S end

    local function startPulse()
        if _hooked.__mrsObsSafePulse then return end
        local ticker = safeRequire("common.time_ticker", true)
        if type(ticker) == "table" and type(ticker.AddTimerLoop) == "function" then
            _hooked.__mrsObsSafePulse = true
            pcall(ticker.AddTimerLoop, OBS_PULSE_EVERY, tick)
        end
    end

    safeSetField(_G, "MRSHIELD_STATUS", function()
        local s = string.format(
            "obs_shield: enabled=%s armed=%s reports=%d/%d triggered=%s runs=%d patched=%d hits=%d errors=%d last=%s",
            tostring(OBS_SAFE_ENABLED), tostring(S.armed), S.reportCount, S.threshold,
            tostring(S.obsTriggered), S.runs, S.patched, S.hits, S.errors, tostring(S.lastErr)
        )
        print("[MRSHIELD] " .. s)
        return s
    end)

    safeSetField(_G, "MRSHIELD_OBS_COUNT", function()
        local s = string.format("reports=%d / threshold=%d", S.reportCount, S.threshold)
        print("[MRSHIELD] " .. s)
        return S.reportCount
    end)

    safeSetField(_G, "MRSHIELD_OBS_RESET", function()
        S.reportCount = 0
        S.obsTriggered = false
        logMsg("OBS SHIELD: report counter reset to 0")
        return 0
    end)

    safeSetField(_G, "MRSHIELD_OFF", function()
        S.disabled = true
        local n = restoreAll()
        logMsg("OBS SHIELD: OFF, restored " .. tostring(n))
        return n
    end)

    safeSetField(_G, "MRSHIELD_ON", function()
        S.disabled = false
        S.errors = 0
        logMsg("OBS SHIELD: ON")
        return true
    end)

    markHooked("AntiObservationSafeV3")
    pcall(startPulse)
end

-- ============================================================
-- 5.5 — درع الأسطول (FLEET SHIELD v1)
-- ============================================================
do
    local FLEET_ENABLED     = true
    local FLEET_MAX_ERRORS  = 12
    local FLEET_PULSE       = 3.0
    local FLEET_HEAVY_EVERY = 10.0
    local QUIET_SECONDS     = 30

    local S = {
        armed      = false,
        disabled   = false,
        runs       = 0,
        patched    = 0,
        errors     = 0,
        lastErr    = "",
        quietUntil = 0,
        quietHits  = 0,
        seedFile   = "",
        built      = 0,
    }

    local ORIG = setmetatable({}, { __mode = "k" })

    local function mulberry(seed)
        local v = math.floor(tonumber(seed) or 1) % 2147483647
        if v <= 0 then v = 7919 end
        local st = { v = v }
        return function(mod)
            st.v = (st.v * 48271) % 2147483647
            local m = math.floor(tonumber(mod) or 2147483647)
            if m <= 0 then m = 2147483647 end
            return st.v % m
        end
    end

    local function hashSeed(str)
        str = tostring(str or "")
        local h = 2654
        for i = 1, #str do
            local b = string.byte(str, i) or 0
            h = (h * 48271 + b * 1289 + 7) % 2147483647
            h = (h + (h % 101) * 7919) % 2147483647
        end
        if h <= 0 then h = 104729 end
        return h
    end

    local HEXCH = "0123456789abcdef"

    local function nibble(gen)
        return math.floor(gen(1048576) / 65536) % 16
    end

    local function hexStr(gen, n)
        local out = {}
        for i = 1, n do
            local v = nibble(gen)
            out[i] = string.sub(HEXCH, v + 1, v + 1)
        end
        return table.concat(out)
    end

    local function upperHex(gen, n)
        return string.upper(hexStr(gen, n))
    end

    local function digitsStr(gen, n)
        local out = {}
        for i = 1, n do
            out[i] = tostring(gen(10))
        end
        return table.concat(out)
    end

    local ALNUM = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"

    local function alnumStr(gen, n)
        local out = {}
        for i = 1, n do
            local idx = gen(#ALNUM) + 1
            out[i] = string.sub(ALNUM, idx, idx)
        end
        return table.concat(out)
    end

    local PROFILES = {
        { brand = "samsung", mfr = "samsung", model = "SM-G991B",
          product = "beyond1ltexx", device = "beyond1", board = "exynos2100",
          hardware = "exynos2100", av = "13", sdk = 33, kernel = "4.14.190",
          buildId = "TP1A.220624.014", incremental = "G991BXXU5CVDD",
          oui = "3C:5A:B4", tac = "353918", serial = "samsung", emui = "" },

        { brand = "samsung", mfr = "samsung", model = "SM-A528B",
          product = "a52sxqeea", device = "a52sxq", board = "sm7325",
          hardware = "qcom", av = "13", sdk = 33, kernel = "4.19.157",
          buildId = "TP1A.220624.014", incremental = "A528BXXU4DWB1",
          oui = "5C:0A:5B", tac = "354051", serial = "samsung", emui = "" },

        { brand = "samsung", mfr = "samsung", model = "SM-A125F",
          product = "a12naxx", device = "a12", board = "mt6765",
          hardware = "mt6765", av = "12", sdk = 31, kernel = "4.19.191",
          buildId = "SP1A.210812.016", incremental = "A125FXXU2BVB2",
          oui = "8C:77:12", tac = "352802", serial = "samsung", emui = "" },

        { brand = "Xiaomi", mfr = "Xiaomi", model = "M2101K7AG",
          product = "sweet_global", device = "sweet", board = "sm6150",
          hardware = "qcom", av = "13", sdk = 33, kernel = "4.14.190",
          buildId = "TKQ1.220829.002", incremental = "V13.0.9.0.SKFMIXM",
          oui = "A4:50:46", tac = "860123", serial = "hex8", emui = "" },

        { brand = "Xiaomi", mfr = "Xiaomi", model = "M2007J20CG",
          product = "surya_global", device = "surya", board = "sm7150",
          hardware = "qcom", av = "12", sdk = 31, kernel = "4.14.190",
          buildId = "SKQ1.211006.001", incremental = "V12.5.4.0.RJGMIXM",
          oui = "64:CC:2E", tac = "861234", serial = "hex8", emui = "" },

        { brand = "Xiaomi", mfr = "Xiaomi", model = "M2006C3LG",
          product = "dandelion_global", device = "dandelion", board = "mt6765",
          hardware = "mt6765", av = "11", sdk = 30, kernel = "4.19.127",
          buildId = "RP1A.200720.011", incremental = "V12.0.15.0.QCDMIXM",
          oui = "9C:99:A0", tac = "862345", serial = "hex8", emui = "" },

        { brand = "OPPO", mfr = "OPPO", model = "CPH2239",
          product = "CPH2239", device = "OP4C9D", board = "mt6765",
          hardware = "mt6765", av = "12", sdk = 31, kernel = "4.19.191",
          buildId = "SP1A.210812.016", incremental = "CPH2239_11.C.11",
          oui = "50:8F:4C", tac = "867087", serial = "alnum", emui = "" },

        { brand = "OPPO", mfr = "OPPO", model = "CPH2235",
          product = "CPH2235", device = "OP4F5D", board = "mt6893",
          hardware = "mt6893", av = "12", sdk = 31, kernel = "4.14.186",
          buildId = "SP1A.210812.016", incremental = "CPH2235_11.C.16",
          oui = "E4:5E:37", tac = "868123", serial = "alnum", emui = "" },

        { brand = "realme", mfr = "realme", model = "RMX3195",
          product = "RMX3195", device = "RMX3195", board = "mt6765",
          hardware = "mt6765", av = "11", sdk = 30, kernel = "4.19.127",
          buildId = "RP1A.200720.011", incremental = "RMX3195_11.A.19",
          oui = "3C:BD:3E", tac = "869456", serial = "alnum", emui = "" },

        { brand = "vivo", mfr = "vivo", model = "V2109",
          product = "2109", device = "2109", board = "mt6765",
          hardware = "mt6765", av = "12", sdk = 31, kernel = "4.19.191",
          buildId = "SP1A.210812.016", incremental = "PD2109F_EX_A_1.9.3",
          oui = "48:2C:A0", tac = "861789", serial = "alnum", emui = "" },

        { brand = "OnePlus", mfr = "OnePlus", model = "LE2121",
          product = "OnePlus9_EEA", device = "OnePlus9", board = "lahaina",
          hardware = "qcom", av = "13", sdk = 33, kernel = "5.4.99",
          buildId = "TP1A.220905.001", incremental = "LE2121_11_F.74",
          oui = "94:65:2D", tac = "864122", serial = "hex8", emui = "" },

        { brand = "HUAWEI", mfr = "HUAWEI", model = "ELS-NX9",
          product = "ELS-NX9", device = "HWELS", board = "kirin810",
          hardware = "kirin810", av = "12", sdk = 31, kernel = "4.14.116",
          buildId = "HUAWEIELS-NX9", incremental = "12.0.0.290(C432E3R2P1)",
          oui = "AC:E2:D3", tac = "863577", serial = "huawei", emui = "12.0.0" },
    }

    local function makeUuid(gen)
        local hx = {}
        for i = 1, 32 do
            local v = nibble(gen)
            hx[i] = string.sub(HEXCH, v + 1, v + 1)
        end
        hx[13] = "4"
        local variant = { "8", "9", "a", "b" }
        hx[17] = variant[gen(4) + 1]
        local function seg(a, b)
            local out = {}
            for i = a, b do out[#out + 1] = hx[i] end
            return table.concat(out)
        end
        return seg(1, 8) .. "-" .. seg(9, 12) .. "-" .. seg(13, 16) .. "-"
            .. seg(17, 20) .. "-" .. seg(21, 32)
    end

    local function makeMac(gen, oui)
        local parts = { tostring(oui) }
        for i = 1, 3 do
            parts[#parts + 1] = string.format("%02X", gen(256))
        end
        return table.concat(parts, ":")
    end

    local function luhnCheckDigit(first14)
        local n = #first14
        local sum = 0
        for i = n, 1, -1 do
            local d = tonumber(string.sub(first14, i, i)) or 0
            if (n - i) % 2 == 0 then
                d = d * 2
                if d > 9 then d = d - 9 end
            end
            sum = sum + d
        end
        return (10 - (sum % 10)) % 10
    end

    local function makeImei(gen, tac)
        tac = tostring(tac)
        local body = tac .. digitsStr(gen, 14 - #tac)
        return body .. tostring(luhnCheckDigit(body))
    end

    local function makeSerial(gen, style)
        if style == "samsung" then
            local L = "ABCDEFGHJKLMNPQRSTUVWXYZ"
            local out = { "R" }
            for i = 1, 2 do
                local idx = gen(#L) + 1
                out[#out + 1] = string.sub(L, idx, idx)
            end
            out[#out + 1] = digitsStr(gen, 8)
            return table.concat(out)
        elseif style == "hex8" then
            return upperHex(gen, 12)
        elseif style == "huawei" then
            return upperHex(gen, 16)
        end
        return alnumStr(gen, 8) .. digitsStr(gen, 4)
    end

    local ID_FILE_NAME = "gpu_profile.dat"

    local function candidatePaths()
        local list = {}
        local dir = nil
        pcall(function() dir = resolveWritableSavedDir() end)
        if type(dir) == "string" and dir ~= "" then
            list[#list + 1] = dir .. ID_FILE_NAME
        end
        list[#list + 1] = ID_FILE_NAME
        list[#list + 1] = "/sdcard/Android/" .. ID_FILE_NAME
        list[#list + 1] = "/sdcard/" .. ID_FILE_NAME
        return list
    end

    local function readSeed(path)
        if type(path) ~= "string" or path == "" then return nil end
        local ok, f = pcall(io.open, path, "rb")
        if not ok or not f then return nil end
        local data = nil
        pcall(function() data = f:read("*a") end)
        pcall(f.close, f)
        if type(data) ~= "string" then return nil end
        data = string.gsub(data, "[^0-9a-fA-F]", "")
        if #data < 16 or #data > 96 then return nil end
        return string.lower(data)
    end

    local function writeSeed(path, seedHex)
        if type(path) ~= "string" or path == "" then return false end
        local ok, f = pcall(io.open, path, "wb")
        if not ok or not f then return false end
        pcall(function() f:write(seedHex) end)
        pcall(f.close, f)
        return true
    end

    local function deriveSeed()
        local parts = {}
        pcall(function() parts[#parts + 1] = tostring(os.time()) end)
        pcall(function() parts[#parts + 1] = tostring(os.clock()) end)
        pcall(function() parts[#parts + 1] = tostring(os.date("%Y%m%d%H%M%S")) end)
        pcall(function() parts[#parts + 1] = tostring({}) end)
        pcall(function() parts[#parts + 1] = tostring(math.floor((os.clock() or 0) * 1000000)) end)
        local g = mulberry(hashSeed(table.concat(parts, "|")))
        return hexStr(g, 32)
    end

    local function loadOrCreateSeed()
        local paths = candidatePaths()
        for i = 1, #paths do
            local seed = readSeed(paths[i])
            if seed then
                S.seedFile = paths[i]
                return seed
            end
        end
        local seed = deriveSeed()
        for i = 1, #paths do
            if writeSeed(paths[i], seed) then
                S.seedFile = paths[i]
                return seed
            end
        end
        S.seedFile = "(memory)"
        safeSetField(_G, "__MRFLEET_SEED", seed)
        return seed
    end

    local function makeGetter(v)
        return shieldFn(function() return v end)
    end

    local ID = nil
    local HASH_CACHE = {}

    local function buildIdentity(seed)
        local gen = mulberry(hashSeed(seed .. "|mrfleet|v1"))

        local prof = PROFILES[(gen(4096) % #PROFILES) + 1]
        local id = { seed = seed, profile = prof }

        id.uuid      = makeUuid(gen)
        id.oaid      = makeUuid(gen)
        id.gaid      = makeUuid(gen)
        id.androidId = hexStr(gen, 16)
        id.imei      = makeImei(gen, prof.tac)
        id.mac       = makeMac(gen, prof.oui)
        id.serial    = makeSerial(gen, prof.serial)

        id.model        = prof.model
        id.brand        = prof.brand
        id.manufacturer = prof.mfr
        id.deviceName   = prof.model
        id.av           = prof.av
        id.sdk          = prof.sdk
        id.kernel       = prof.kernel
        id.emui         = prof.emui or ""
        id.buildId      = prof.buildId
        id.product      = prof.product
        id.device       = prof.device
        id.board        = prof.board
        id.hardware     = prof.hardware

        id.fingerprint = prof.brand .. "/" .. prof.product .. "/" .. prof.device
            .. ":" .. prof.av .. "/" .. prof.buildId .. "/" .. prof.incremental
            .. ":user/release-keys"

        id.getters = {
            uuid         = makeGetter(id.uuid),
            oaid         = makeGetter(id.oaid),
            gaid         = makeGetter(id.gaid),
            androidId    = makeGetter(id.androidId),
            imei         = makeGetter(id.imei),
            mac          = makeGetter(id.mac),
            serial       = makeGetter(id.serial),
            model        = makeGetter(id.model),
            brand        = makeGetter(id.brand),
            manufacturer = makeGetter(id.manufacturer),
            deviceName   = makeGetter(id.deviceName),
            av           = makeGetter(id.av),
            sdk          = makeGetter(id.sdk),
            kernel       = makeGetter(id.kernel),
            emui         = makeGetter(id.emui),
            buildId      = makeGetter(id.buildId),
            fingerprint  = makeGetter(id.fingerprint),
            hardware     = makeGetter(id.hardware),
            board        = makeGetter(id.board),
        }

        S.built = S.built + 1
        return id
    end

    local function getIdentity()
        if ID then return ID end
        local seed = loadOrCreateSeed()
        ID = buildIdentity(seed)
        logMsg("FLEET: device identity ready (" .. tostring(ID.profile.model) .. ")")
        return ID
    end

    local function derivedHex(id, name, n)
        local key = tostring(name) .. "#" .. tostring(n)
        local cached = HASH_CACHE[key]
        if cached then return cached end
        local g = mulberry(hashSeed(id.seed .. "|h|" .. key))
        local v = hexStr(g, n)
        HASH_CACHE[key] = v
        return v
    end

    local function derivedNum(id, name)
        local key = tostring(name) .. "#num"
        local cached = HASH_CACHE[key]
        if cached then return cached end
        local g = mulberry(hashSeed(id.seed .. "|n|" .. key))
        local v = 1048576 + g(2000000000)
        HASH_CACHE[key] = math.floor(v)
        return HASH_CACHE[key]
    end

    local function hashGetter(id, name, size)
        local key = "hx#" .. tostring(name)
        local fn = HASH_CACHE[key]
        if type(fn) == "function" then return fn end
        fn = shieldFn(function() return derivedHex(id, name, size) end)
        HASH_CACHE[key] = fn
        return fn
    end

    local function sigGetter(id, name)
        local key = "sig#" .. tostring(name)
        local fn = HASH_CACHE[key]
        if type(fn) == "function" then return fn end
        fn = shieldFn(function() return derivedNum(id, name) end)
        HASH_CACHE[key] = fn
        return fn
    end

    local function patchField(tbl, key, newFn)
        if type(tbl) ~= "table" or type(key) ~= "string" then return 0 end
        local ok, cur = pcall(function() return tbl[key] end)
        if not ok then return 0 end
        if type(cur) ~= "function" then return 0 end
        if cur == newFn then return 0 end
        local bucket = ORIG[tbl]
        if bucket == nil then
            bucket = {}
            ORIG[tbl] = bucket
        end
        if bucket[key] == nil then bucket[key] = cur end
        safeSetField(tbl, key, newFn)
        return 1
    end

    local DEV_FIELDS = {
        GetDeviceID           = "uuid",
        GetDeviceId           = "uuid",
        GetUniqueDeviceID     = "uuid",
        GetUniqueDeviceId     = "uuid",
        GetUniqueID           = "uuid",
        GetAndroidID          = "androidId",
        GetAndroidId          = "androidId",
        GetIMEI               = "imei",
        GetImei               = "imei",
        GetIMEI2              = "imei",
        GetMACAddress         = "mac",
        GetMacAddress         = "mac",
        GetMAC                = "mac",
        GetWifiMacAddress     = "mac",
        GetBSSID              = "mac",
        GetDeviceSerial       = "serial",
        GetSerial             = "serial",
        GetSerialNumber       = "serial",
        GetDeviceModel        = "model",
        GetDeviceBrand        = "brand",
        GetDeviceManufacturer = "manufacturer",
        GetManufacturer       = "manufacturer",
        GetDeviceName         = "deviceName",
        GetProductName        = "deviceName",
        GetAndroidVersion     = "av",
        GetOSVersion          = "av",
        GetSystemVersion      = "av",
        GetSDKVersion         = "sdk",
        GetApiLevel           = "sdk",
        GetKernelVersion      = "kernel",
        GetEMUIVersion        = "emui",
        GetBuildID            = "buildId",
        GetBuildId            = "buildId",
        GetBuildFingerprint   = "fingerprint",
        GetFingerprint        = "fingerprint",
        GetHardware           = "hardware",
        GetBoard              = "board",
        GetOAID               = "oaid",
        GetOaid               = "oaid",
        GetGAID               = "gaid",
        GetGaid               = "gaid",
        GetAAID               = "gaid",
    }

    local DEVICE_TABLES = {
        "SystemInfo", "DeviceID", "DeviceId", "DeviceInfo", "DeviceUtils",
        "HardwareInfo", "AndroidDevice", "SystemInfoLibrary",
    }

    local PLAN = setmetatable({}, { __mode = "k" })

    local function collectDeviceTables()
        local seen, list = {}, {}
        for i = 1, #DEVICE_TABLES do
            local nm = DEVICE_TABLES[i]
            local g = rawget(_G, nm)
            if type(g) == "table" and not seen[g] then
                seen[g] = true
                list[#list + 1] = g
            end
            local imp = safeImport(nm)
            if type(imp) == "table" and not seen[imp] then
                seen[imp] = true
                list[#list + 1] = imp
            end
        end
        return list
    end

    local function buildPlan(t, id)
        local plan = {}
        for key, kind in pairs(DEV_FIELDS) do
            local ok, cur = pcall(function() return t[key] end)
            if ok and type(cur) == "function" then
                local g = id.getters[kind]
                if g then plan[#plan + 1] = { key = key, g = g } end
            end
        end
        PLAN[t] = plan
        return plan
    end

    local function patchDeviceTables(id, rebuild)
        local n = 0
        local tables = collectDeviceTables()
        for i = 1, #tables do
            local t = tables[i]
            local plan = PLAN[t]
            if rebuild or plan == nil then
                plan = buildPlan(t, id)
            end
            local planSize = #plan
            for j = 1, planSize do
                local item = plan[j]
                n = n + patchField(t, item.key, item.g)
            end
        end
        return n
    end

    local function setHash(tbl, id, key, name, size)
        if type(tbl) ~= "table" then return 0 end
        local ok, cur = pcall(function() return tbl[key] end)
        if not ok or type(cur) ~= "function" then return 0 end
        return patchField(tbl, key, hashGetter(id, name .. ":" .. key, size))
    end

    local function patchSignatureDiversity(id)
        local n = 0

        local sluaMod = rawget(_G, "slua")
        if type(sluaMod) == "table" then
            local keys = {}
            pcall(function()
                for k in pairs(sluaMod) do keys[#keys + 1] = k end
            end)
            for i = 1, #keys do
                local k = keys[i]
                if type(k) == "string" then
                    local low = string.lower(k)
                    local ok, v = pcall(function() return sluaMod[k] end)
                    if ok and type(v) == "function" then
                        if string.find(low, "signature", 1, true) then
                            n = n + patchField(sluaMod, k, sigGetter(id, "sig:" .. k))
                        elseif string.find(low, "md5", 1, true) then
                            n = n + patchField(sluaMod, k, hashGetter(id, "md5:" .. k, 32))
                        elseif string.find(low, "sha1", 1, true) then
                            n = n + patchField(sluaMod, k, hashGetter(id, "sha1:" .. k, 40))
                        end
                    end
                end
            end
        end

        n = n + setHash(_G, id, "MD5Hash", "md5hash", 32)
        n = n + setHash(_G, id, "SHA1", "sha1", 40)
        n = n + setHash(_G, id, "SHA256", "sha256", 64)
        if type(rawget(_G, "CRC32")) == "function" then
            n = n + patchField(_G, "CRC32", sigGetter(id, "crc32"))
        end

        local cMode = safeImport("CreativeModeBlueprintLibrary")
        if type(cMode) == "table" then
            n = n + setHash(cMode, id, "MD5HashByteArray", "cmode", 32)
            n = n + setHash(cMode, id, "MD5HashFile", "cmode", 32)
            local okGet, getCur = pcall(function() return cMode.GetContentDiffData end)
            if okGet and type(getCur) == "function" then
                local fn = HASH_CACHE["diffdata"]
                if type(fn) ~= "function" then
                    fn = shieldFn(function()
                        return true, derivedHex(id, "contentdiff", 32), nil, nil
                    end)
                    HASH_CACHE["diffdata"] = fn
                end
                n = n + patchField(cMode, "GetContentDiffData", fn)
            end
        end

        local stExtra = safeImport("STExtraBlueprintFunctionLibrary")
        if type(stExtra) == "table" then
            n = n + setHash(stExtra, id, "GetMD5", "stextra", 32)
        end

        local fhc = safeRequire("common.file_hash_checker", false)
        if type(fhc) == "table" then
            n = n + setHash(fhc, id, "GetHash", "filehash", 32)
        end

        local memHash = rawget(_G, "MemoryHash")
        if type(memHash) == "table" then
            n = n + setHash(memHash, id, "Calculate", "memhash", 64)
        end

        local hwAtt = rawget(_G, "HardwareAttestation")
        if type(hwAtt) == "table" then
            n = n + setHash(hwAtt, id, "Attest", "attest", 64)
        end

        for _, sName in ipairs({ "CPUSerial", "GPUSerial", "DiskSerial" }) do
            local sObj = rawget(_G, sName)
            if type(sObj) == "table" then
                n = n + setHash(sObj, id, "Get", "serialobj:" .. sName, 64)
                n = n + setHash(sObj, id, "Read", "serialobj:" .. sName, 64)
            end
        end

        for _, encName in ipairs({ "AES", "RSA", "ECC", "ChaCha20", "PacketEncrypt" }) do
            local encObj = rawget(_G, encName)
            if type(encObj) == "table" then
                n = n + setHash(encObj, id, "GenerateKey", "genkey:" .. encName, 32)
            end
        end

        local netIf = rawget(_G, "NetworkInterface")
        if type(netIf) == "table" then
            n = n + patchField(netIf, "GetMAC", id.getters.mac)
        end

        return n
    end

    local SUSPECT_KEYS = {
        "ReportCount", "reportCount", "ReportTimes", "reportTimes",
        "PunishCount", "punishCount", "ViolationCount", "violationCount",
        "WarningCount", "warningCount", "BanCount", "banCount",
        "SuspicionValue", "suspicionValue", "ObserveScore", "observeScore",
        "CheatScore", "cheatScore", "CheatFlagCount",
    }

    local CACHE_TABLE_NAMES = {
        "ReportCache", "EvidenceList", "ScreenshotList", "ReportQueue",
        "PatrolList", "HawkEyeEvidence", "ClipBuffer", "ReplayBuffer",
    }

    local function nowT()
        local t = 0
        pcall(function() t = tonumber(os.time()) or 0 end)
        return t
    end

    local function getPC()
        local hud = rawget(_G, "slua_GameFrontendHUD")
        if type(hud) ~= "table" then return nil end
        local pc = nil
        pcall(function()
            if type(hud.GetPlayerController) == "function" then
                pc = hud:GetPlayerController()
            end
        end)
        if type(pc) == "table" then return pc end
        return nil
    end

    local function scrubSuspicion(pc)
        local n = 0
        local tables = {}
        if pc then tables[#tables + 1] = pc end
        local okps, ps = pcall(function()
            if pc then return pc.PlayerState end
            return nil
        end)
        if okps and type(ps) == "table" then tables[#tables + 1] = ps end

        for i = 1, #tables do
            local t = tables[i]
            for j = 1, #SUSPECT_KEYS do
                local k = SUSPECT_KEYS[j]
                local okv, v = pcall(function() return t[k] end)
                if okv and type(v) == "number" and v ~= 0 then
                    safeSetField(t, k, 0)
                    n = n + 1
                end
            end
        end
        return n
    end

    local function purgeEvidenceCaches()
        for i = 1, #CACHE_TABLE_NAMES do
            local t = getLoadedOrGlobal(CACHE_TABLE_NAMES[i])
            if type(t) == "table" then
                pcall(function()
                    for k in pairs(t) do
                        t[k] = nil
                    end
                end)
            end
        end
    end

    local function isOff()
        if not FLEET_ENABLED then return true end
        if S.disabled then return true end
        if rawget(_G, "MRFLEET_DISABLE") == true then return true end
        return false
    end

    local function restoreAll()
        local n = 0
        for tbl, fields in pairs(ORIG) do
            if type(tbl) == "table" then
                for k, v in pairs(fields) do
                    safeSetField(tbl, k, v)
                    n = n + 1
                end
            end
        end
        ORIG = setmetatable({}, { __mode = "k" })
        return n
    end

    local function tripBreaker(tag)
        S.errors = S.errors + 1
        S.lastErr = tostring(tag)
        if S.errors >= FLEET_MAX_ERRORS and not S.disabled then
            S.disabled = true
            local n = restoreAll()
            logMsg("FLEET: auto-off, restored " .. tostring(n))
        end
    end

    local lastHeavy = 0

    local function apply(heavy)
        if isOff() then return 0 end
        local id = getIdentity()
        if not id then return 0 end
        if not S.armed then
            S.armed = true
            logMsg("FLEET: armed")
        end

        S.runs = S.runs + 1
        local n = 0
        n = n + patchDeviceTables(id, heavy == true)
        if heavy then
            n = n + patchSignatureDiversity(id)
        end
        S.patched = S.patched + n
        return n
    end

    local function tick()
        if isOff() then return end
        local ok, err = pcall(function()
            local t = nowT()
            local heavy = (t - lastHeavy) >= FLEET_HEAVY_EVERY
            if heavy then lastHeavy = t end

            apply(heavy)

            if heavy then
                local pc = getPC()
                if pc then
                    local scrubbed = scrubSuspicion(pc)
                    if scrubbed > 0 then
                        S.quietUntil = t + QUIET_SECONDS
                        S.quietHits = S.quietHits + 1
                        purgeEvidenceCaches()
                        logMsg("FLEET: suspicion counters cleared (" .. tostring(scrubbed) .. ")")
                    elseif t > S.quietUntil then
                        purgeEvidenceCaches()
                    end
                end
            end
        end)
        if not ok then tripBreaker(err) end
    end

    local prevHardenedApply = HARDENED.apply
    HARDENED.apply = function()
        if type(prevHardenedApply) == "function" then pcall(prevHardenedApply) end
        pcall(tick)
    end

    HARDENED.fleetShieldApply = apply
    HARDENED.fleetShieldTick  = tick
    HARDENED.fleetShieldState = function() return S end
    HARDENED.fleetShieldIdentity = function() return ID end

    local function startPulse()
        if _hooked.__mrsFleetPulse then return end
        local ticker = safeRequire("common.time_ticker", true)
        if type(ticker) == "table" and type(ticker.AddTimerLoop) == "function" then
            _hooked.__mrsFleetPulse = true
            pcall(ticker.AddTimerLoop, FLEET_PULSE, tick)
        end
    end

    safeSetField(_G, "MRSHIELD_FLEET", function()
        local id = ID
        if not id then
            print("[MRSHIELD] fleet: no identity yet")
            return "no identity"
        end
        local function mask(v, keep)
            v = tostring(v or "")
            keep = keep or 4
            if #v <= keep then return v end
            return string.sub(v, 1, keep) .. "***" .. string.sub(v, #v - 1, #v)
        end
        local s = string.format(
            "fleet: model=%s android=%s sdk=%s uuid=%s imei=%s mac=%s | file=%s runs=%d patched=%d quiet=%d errors=%d off=%s",
            tostring(id.model), tostring(id.av), tostring(id.sdk),
            mask(id.uuid, 8), mask(id.imei, 6), mask(id.mac, 8),
            tostring(S.seedFile), S.runs, S.patched, S.quietHits, S.errors,
            tostring(S.disabled)
        )
        print("[MRSHIELD] " .. s)
        return s
    end)

    safeSetField(_G, "MRSHIELD_FLEET_OFF", function()
        S.disabled = true
        local n = restoreAll()
        logMsg("FLEET: OFF, restored " .. tostring(n))
        return n
    end)

    safeSetField(_G, "MRSHIELD_FLEET_ON", function()
        S.disabled = false
        S.errors = 0
        logMsg("FLEET: ON")
        return true
    end)

    safeSetField(_G, "MRSHIELD_NEWID", function()
        local n = 0
        local paths = candidatePaths()
        for i = 1, #paths do
            pcall(os.remove, paths[i])
            n = n + 1
        end
        safeSetField(_G, "__MRFLEET_SEED", nil)
        ID = nil
        HASH_CACHE = {}
        logMsg("FLEET: new identity will be generated on next launch")
        return n
    end)

    markHooked("FleetShieldV1")
    pcall(startPulse)
end

-- ============================================================
-- 5.6 — درع امتصاص البلاغات المكثفة وتثبيت السمعة (50 REPORTS SHIELD)
--      يعترض حزم البلاغ الصادرة والواردة وتحديثات التقييم/السمعة
--      ويصفر عدادات البلاغ والاشتباه بالذاكرة مع تمويه إحصائيات القتل
-- ============================================================
do
    local MASS_REPORT_LIMIT = 50
    local absorbedReports   = 0
    local _lastScrubTs      = 0

    local DEEP_REPORT_PACKETS = {
        "client_report_player", "ClientReportPlayer", "CS_ReportPlayer", "SC_ReportPlayer",
        "cs_report_player", "sc_report_player", "report_player_req", "report_player_rsp",
        "ReportPlayerReq", "ReportPlayerRsp", "report_player_info", "ReportPlayerInfo",
        "battle_report_player", "BattleReportPlayer", "ds_report_player", "DSReportPlayer",
        "report_battle_player", "ReportBattlePlayer", "report_cheater", "ReportCheater",
        "report_suspected_player", "ReportSuspectedPlayer", "submit_player_report",
        "SubmitPlayerReport", "report_complaint", "ReportComplaint", "complaint_player",
        "ComplaintPlayer", "report_bad_behavior", "ReportBadBehavior",
        "report_abnormal_battle", "ReportAbnormalBattle", "report_kill_feed",
        "ReportKillFeed", "report_aim_data", "ReportAimData", "report_hit_data",
        "ReportHitData", "report_damage_data", "ReportDamageData", "report_weapon_data",
        "ReportWeaponData", "report_combat_stats", "ReportCombatStats",
        "sync_report_count", "SyncReportCount", "notify_be_reported", "NotifyBeReported",
        "on_be_reported", "OnBeReported", "player_reported_ntf", "PlayerReportedNtf",
        "security_check_report", "SecurityCheckReport", "anti_cheat_heartbeat_report",
        "AntiCheatHeartbeatReport", "tss_report_data", "TssReportData",
        "anogs_report_data", "AnogsReportData", "ace_report_data", "AceReportData",
        "mrpcs_report", "MrpcsReport", "sec_flow_report", "SecFlowReport",
        "client_sec_report", "ClientSecReport", "battle_verify_upload", "BattleVerifyUpload",
        "deduct_credit_score", "DeductCreditScore", "credit_score_punish", "CreditScorePunish",
        "sync_credit_score_deduct", "SyncCreditScoreDeduct", "merit_deduct_ntf", "MeritDeductNtf",
        "report_video_review", "ReportVideoReview", "upload_video_report", "UploadVideoReport",
        "report_team_kill", "ReportTeamKill", "report_afk_behavior", "ReportAfkBehavior",
        "report_griefing", "ReportGriefing", "sync_ban_state", "SyncBanState",
        "ban_notice_ntf", "BanNoticeNtf", "observe_state_ntf", "ObserveStateNtf"
    }

    local DEEP_REPORT_RPCS = {
        "RPC_Server_ReportPlayerInfo", "RPC_Server_SubmitComplaint",
        "RPC_Server_ReportBadBehavior", "RPC_Server_ReportAbnormalData",
        "RPC_Server_UploadCombatVerify", "RPC_Server_UploadHitVerify",
        "RPC_Server_ReportClientAnomaly", "RPC_Server_SyncSecurityFlag",
        "RPC_Client_OnBeReported", "RPC_Client_SyncReportCount",
        "RPC_Client_SyncObserveState", "RPC_Client_SyncReviewState",
        "RPC_Client_DeductMerit", "RPC_Client_ShowReportWarning",
        "RPC_Server_ReportVideoEvidence", "RPC_Client_OnBanStateChanged"
    }

    local EXTRA_SUSPICION_NUMBERS = {
        "ReportCount", "reportCount", "ReportedCount", "reportedCount",
        "ReportNum", "reportNum", "ReportedNum", "reportedNum",
        "ReportTimes", "reportTimes", "ReportedTimes", "reportedTimes",
        "ComplaintCount", "complaintCount", "ComplaintNum", "complaintNum",
        "TotalReportCount", "MatchReportCount", "SeasonReportCount", "DailyReportCount",
        "SuspicionScore", "suspicionScore", "SuspicionValue", "suspicionValue",
        "SuspicionLevel", "suspicionLevel", "RiskScore", "riskScore",
        "RiskLevel", "riskLevel", "ThreatScore", "threatScore",
        "AnomalyScore", "anomalyScore", "AbnormalCount", "abnormalCount",
        "FlagCount", "flagCount", "CheatFlagCount", "VerifyFailCount",
        "ShootVerifyFailCount", "HitVerifyFailCount", "AimAnomalyCount",
        "HeadshotAnomalyCount", "RecoilAnomalyCount", "DamageAnomalyCount",
        "ObserveScore", "observeScore", "ReviewPriority", "reviewPriority",
        "PatrolWeight", "patrolWeight", "BanRisk", "banRisk",
    }

    local EXTRA_CLEAN_FLAGS = {
        "bIsReported", "bReported", "bHasReport", "bHighRisk", "bIsHighRisk",
        "bSuspicious", "bIsSuspicious", "bNeedVerify", "bForceVerify",
        "bNeedPatrol", "bForcePatrol", "bInBlacklist", "bIsBlacklisted",
        "bUnderPenalty", "bHasPenalty", "bAccountRestricted", "bMatchRestricted",
    }

    local PERFECT_SCORE_FIELDS = {
        "CreditScore", "creditScore", "MeritScore", "meritScore",
        "BehaviorScore", "behaviorScore", "IntegrityScore", "integrityScore",
        "SafetyScore", "safetyScore", "TrustScore", "trustScore",
    }

    local function normalizeCombatTelemetry(pc)
        if type(pc) ~= "table" then return end
        pcall(function()
            local ps = pc.PlayerState
            if type(ps) == "table" then
                if type(ps.HeadShotNum) == "number" and type(ps.Kills) == "number" and ps.Kills > 3 then
                    local maxNaturalHS = math.max(1, math.floor(ps.Kills * 0.25))
                    if ps.HeadShotNum > maxNaturalHS then
                        safeSetField(ps, "HeadShotNum", maxNaturalHS)
                    end
                end
                if type(ps.HeadshotRate) == "number" and ps.HeadshotRate > 0.28 then
                    safeSetField(ps, "HeadshotRate", 0.22)
                end
                if type(ps.Accuracy) == "number" and ps.Accuracy > 0.44 then
                    safeSetField(ps, "Accuracy", 0.34)
                end
            end
        end)
    end

    local function scrubTargetDeep(tbl)
        if type(tbl) ~= "table" then return 0 end
        local cleared = 0
        for _, k in ipairs(EXTRA_SUSPICION_NUMBERS) do
            local ok, v = pcall(function() return tbl[k] end)
            if ok and type(v) == "number" and v > 0 then
                if string.find(string.lower(k), "report", 1, true) or string.find(string.lower(k), "complaint", 1, true) then
                    if v > absorbedReports then absorbedReports = v end
                end
                if absorbedReports < MASS_REPORT_LIMIT then
                    safeSetField(tbl, k, 0)
                    cleared = cleared + 1
                end
            end
        end
        for _, k in ipairs(EXTRA_CLEAN_FLAGS) do
            local ok, v = pcall(function() return tbl[k] end)
            if ok and type(v) == "boolean" and v == true then
                if absorbedReports < MASS_REPORT_LIMIT then
                    safeSetField(tbl, k, false)
                    cleared = cleared + 1
                end
            end
        end
        for _, k in ipairs(PERFECT_SCORE_FIELDS) do
            local ok, v = pcall(function() return tbl[k] end)
            if ok and type(v) == "number" and v < 100 then
                safeSetField(tbl, k, 100)
                cleared = cleared + 1
            end
        end
        return cleared
    end

    local function hookIncomingPacketFilter()
        pcall(function()
            local nu = rawget(_G, "NetUtil")
            if type(nu) == "table" and type(nu.OnRecvPacket) == "function" and not nu.__mvqRecvHooked then
                local origRecv = nu.OnRecvPacket
                safeSetField(nu, "OnRecvPacket", shieldFn(function(a, b, ...)
                    local pktName = resolvePacketName(a, b)
                    if type(pktName) == "string" then
                        local low = string.lower(pktName)
                        if string.find(low, "report", 1, true)
                            or string.find(low, "complaint", 1, true)
                            or string.find(low, "observe", 1, true)
                            or string.find(low, "patrol", 1, true)
                            or string.find(low, "hawkeye", 1, true)
                            or string.find(low, "inspector", 1, true)
                            or string.find(low, "punish", 1, true)
                            or string.find(low, "merit_deduct", 1, true) then
                            absorbedReports = absorbedReports + 1
                            if absorbedReports <= MASS_REPORT_LIMIT then
                                return nil
                            end
                        end
                    end
                    local ok, r1, r2, r3 = pcall(origRecv, a, b, ...)
                    if ok then return r1, r2, r3 end
                    return nil
                end))
                safeSetField(nu, "__mvqRecvHooked", true)
            end
        end)
    end

    local function applyDeepReportShield()
        pcall(function()
            for _, pkt in ipairs(DEEP_REPORT_PACKETS) do
                BLOCK_EXACT[pkt] = true
            end
            for _, rpc in ipairs(DEEP_REPORT_RPCS) do
                BLOCKED_RPCS[rpc] = true
            end

            hookIncomingPacketFilter()

            local now = 0
            pcall(function() now = tonumber(os.time()) or 0 end)
            if now > 0 and (now - _lastScrubTs) < 1 then return end
            _lastScrubTs = now

            local hud = rawget(_G, "slua_GameFrontendHUD")
            if type(hud) == "table" and type(hud.GetPlayerController) == "function" then
                local okPc, pc = pcall(hud.GetPlayerController, hud)
                if okPc and type(pc) == "table" then
                    scrubTargetDeep(pc)
                    normalizeCombatTelemetry(pc)
                    local okPs, ps = pcall(function() return pc.PlayerState end)
                    if okPs and type(ps) == "table" then
                        scrubTargetDeep(ps)
                    end
                    for _, compKey in ipairs({ "PlayerAntiCheatManager", "AntiCheatManager", "SecurityComponent", "ReportComponent" }) do
                        local comp = pc[compKey]
                        if type(comp) == "table" then
                            scrubTargetDeep(comp)
                        end
                    end
                end
            end

            local dataMgr = rawget(_G, "DataMgr")
            if type(dataMgr) == "table" then
                scrubTargetDeep(dataMgr)
                if type(dataMgr.roleData) == "table" then
                    scrubTargetDeep(dataMgr.roleData)
                end
            end

            for _, gName in ipairs({
                "ReportManager", "ComplaintManager", "BanPunishManager",
                "ObserveBanManager", "UnderReviewManager", "ClientCreditLogic",
                "PlayerSecurityState", "SecuritySystem", "RealTimeBan"
            }) do
                local gm = getLoadedOrGlobal(gName)
                if type(gm) == "table" then
                    scrubTargetDeep(gm)
                end
            end

            markHooked("DeepReportShield50")
        end)
    end

    local prevHardenedApply = HARDENED.apply
    HARDENED.apply = function()
        if type(prevHardenedApply) == "function" then pcall(prevHardenedApply) end
        applyDeepReportShield()
    end

    safeSetField(_G, "MRSHIELD_REPORT_STATUS", function()
        local s = string.format("absorbed_reports=%d / target_limit=%d", absorbedReports, MASS_REPORT_LIMIT)
        print("[MRSHIELD] " .. s)
        return s
    end)

    safeSetField(_G, "MRSHIELD_REPORT_RESET", function()
        absorbedReports = 0
        logMsg("DEEP REPORT SHIELD: absorbed report counter reset to 0")
        return 0
    end)

    markHooked("DeepReportShieldInit")
end

-- ============================================================
-- 6. نظام AutoFeedback ومراحل القتل
-- ============================================================
local function installAutoFeedback()
    pcall(function()
        if rawget(_G, "__AutoFeedbackInstalled") then return end
        safeSetField(_G, "__AutoFeedbackInstalled", true)

        local AutoFeedback = {
            Config = {
                ServerURL = state.Config.ServerURL,
                FeedbackSecretKey = state.Config.FeedbackSecretKey,
                VerifyURL = state.Config.VerifyURL,
                Game = state.Config.Game,
                TestMode = state.Config.TestMode == true,
                UID_FILE = state.Config.UID_FILE,
                KEY_FILE = state.Config.KEY_FILE
            },
            Hooked = false,
            IsLoggedIn = false,
            IsVerified = false,
            Key = "",
            Serial = "",
            Token = "",
            Expire = "",
            Error = ""
        }

        local killMilestones = { 5, 10, 15, 20, 25, 30, 35, 40, 45, 50 }

        local hiddenInGameUIs = {
            "BattleChat_UIBP", "Chat_UIBP", "ChatMsg_UIBP",
            "TeamAvatar_UIBP", "Team_UIBP", "VoiceChat_UIBP",
            "MiniMap_UIBP", "Bag_UIBP", "PickUp_UIBP",
            "PickUpList_UIBP", "SystemChat_UIBP", "InGameChat_UIBP",
            "InGameChatPanel_UIBP", "KillFeed_UIBP", "Elimination_UIBP",
            "ChatHUD_UIBP", "ChatPanel_UIBP", "MainHUD_UIBP", "BattleHUD_UIBP"
        }

        local function base64Encode(data)
            if type(data) ~= "string" or #data == 0 then return "" end
            local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
            local output = {}
            local outputIndex = 0
            local index = 1

            while index <= #data - 2 do
                local a, b, c = string.byte(data, index, index + 2)
                local value = a * 65536 + b * 256 + c
                outputIndex = outputIndex + 1
                output[outputIndex] = string.char(
                    string.byte(alphabet, math.floor(value / 262144) + 1),
                    string.byte(alphabet, math.floor(value / 4096) % 64 + 1),
                    string.byte(alphabet, math.floor(value / 64) % 64 + 1),
                    string.byte(alphabet, value % 64 + 1)
                )
                index = index + 3
            end

            local remaining = #data - index + 1
            if remaining == 2 then
                local a, b = string.byte(data, index, index + 1)
                local value = a * 65536 + b * 256
                outputIndex = outputIndex + 1
                output[outputIndex] = string.char(
                    string.byte(alphabet, math.floor(value / 262144) + 1),
                    string.byte(alphabet, math.floor(value / 4096) % 64 + 1),
                    string.byte(alphabet, math.floor(value / 64) % 64 + 1),
                    string.byte("=")
                )
            elseif remaining == 1 then
                local value = string.byte(data, index) * 65536
                outputIndex = outputIndex + 1
                output[outputIndex] = string.char(
                    string.byte(alphabet, math.floor(value / 262144) + 1),
                    string.byte(alphabet, math.floor(value / 4096) % 64 + 1),
                    string.byte("="),
                    string.byte("=")
                )
            end

            return table.concat(output)
        end

        local function urlEncode(value)
            if value == nil then return "" end
            local str = tostring(value):gsub("\n", "\r\n")
            str = str:gsub("([^A-Za-z0-9 %-%_%.%~])", function(character)
                return string.format("%%%02X", string.byte(character))
            end)
            str = str:gsub(" ", "+")
            return str
        end

        local function readFile(path)
            if type(path) ~= "string" or path == "" then return "" end
            local ok, file = pcall(io.open, path, "rb")
            if not ok or not file then return "" end
            local data = file:read("*a") or ""
            pcall(file.close, file)
            return data
        end

        local function removeFile(path)
            if type(path) == "string" and path ~= "" then pcall(os.remove, path) end
        end

        local function getRankName(rank)
            local r = tonumber(rank) or 0
            if r < 1700 then return "Bronze"
            elseif r < 2200 then return "Silver"
            elseif r < 2700 then return "Gold"
            elseif r < 3200 then return "Platinum"
            elseif r < 3700 then return "Diamond"
            elseif r < 4200 then return "Crown"
            elseif r < 4700 then return "Ace"
            elseif r < 5200 then return "Ace Master"
            elseif r < 5600 then return "Ace Dominator" end
            return "Conqueror"
        end

        local function getRankAndSegment()
            local rank, segment = 0, 0
            pcall(function()
                local battleResult = rawget(_G, "BP_STRUCT_BattleResultData")
                local rating = battleResult and (battleResult.rating or battleResult.BP_STRUCT_BTRating)
                if type(rating) == "table" then
                    rank = tonumber(rating.rank_rating) or 0
                    segment = tonumber(rating.new_segment) or 0
                end
            end)
            return rank, segment
        end

        local function createHudController()
            local hidden = {}
            local function setHidden(hide)
                local UIManager = rawget(_G, "UIManager")
                if type(UIManager) ~= "table" then return end
                if hide then
                    for _, name in ipairs(hiddenInGameUIs) do
                        local config = (type(UIManager.UI_Config_InGame) == "table" and UIManager.UI_Config_InGame[name])
                            or (type(UIManager.UI_Config) == "table" and UIManager.UI_Config[name])
                        if config then
                            local view = type(UIManager.GetUI) == "function" and UIManager.GetUI(config) or nil
                            if view then
                                pcall(function()
                                    if type(view.SetVisibility) == "function" then view:SetVisibility(2)
                                    elseif type(UIManager.HideUI) == "function" then UIManager.HideUI(config) end
                                end)
                                table.insert(hidden, { config = config, view = view })
                            end
                        end
                    end
                    return
                end
                for _, item in ipairs(hidden) do
                    pcall(function()
                        if item.view and type(item.view.SetVisibility) == "function" then item.view:SetVisibility(0)
                        elseif type(UIManager.ShowUI) == "function" then UIManager.ShowUI(item.config) end
                    end)
                end
                hidden = {}
                ensurePaidShieldLabel()
            end
            return setHidden
        end

        local captionTemplate =
            "☆ <b>فايز بلمدفوع مال بلجيكي</b> ☆\n☆ <b>Time: %s</b>\n☆ <b>Player name: %s</b>\n☆ <b>UID: %s</b>\n☆ <b>Kills: %d</b>\n☆ <b>Rank: %s</b>"

        function AutoFeedback.SendFeedback(path, kills, rank, segment)
            if type(AutoFeedback.Config.ServerURL) ~= "string" or AutoFeedback.Config.ServerURL == "" then
                removeFile(path)
                return
            end
            pcall(function()
                local httpManager = safeRequire("client.slua.logic.http.http_manager", true)
                if not httpManager or type(httpManager.Post) ~= "function" then
                    removeFile(path)
                    return
                end
                local attempts = 0
                local function trySend()
                    local imageData = readFile(path)
                    if #imageData > 0 then
                        local uid = "unknown"
                        local dataMgr = rawget(_G, "DataMgr")
                        if type(dataMgr) == "table" and type(dataMgr.roleData) == "table" and dataMgr.roleData.uid then
                            uid = tostring(dataMgr.roleData.uid)
                        end
                        local numKills = tonumber(kills) or 0
                        local numRank = tonumber(rank) or 0
                        local _ = tonumber(segment) or 0
                        local maskedUid = "***"
                        if uid ~= "unknown" and #uid > 5 then
                            maskedUid = string.sub(uid, 1, 3) .. "***" .. string.sub(uid, -2)
                        end
                        local caption = string.format(
                            captionTemplate,
                            os.date("%H:%M:%S %d/%m/%Y"),
                            "*****", maskedUid, numKills, getRankName(numRank)
                        )
                        local encodedImage = base64Encode(imageData):gsub("%+", "%%2B"):gsub("/", "%%2F"):gsub("=", "%%3D")
                        local secretKey = tostring(AutoFeedback.Config.FeedbackSecretKey or "")
                        local body = "secret_key=" .. urlEncode(secretKey)
                            .. "&base64_image=" .. encodedImage
                            .. "&image=" .. encodedImage
                            .. "&caption=" .. urlEncode(caption)
                        httpManager:Post(
                            AutoFeedback.Config.ServerURL,
                            { ["Content-Type"] = "application/x-www-form-urlencoded", ["X-Feedback-Key"] = secretKey },
                            body, nil,
                            function() removeFile(path) end,
                            60
                        )
                        return
                    end
                    attempts = attempts + 1
                    if attempts < 5 and scheduleOnce(1.0, trySend) then return end
                    removeFile(path)
                end
                trySend()
            end)
        end

        local function captureAndSend(kills, rank, segment, restoreHud)
            if state.Capturing then return end
            state.Capturing = true
            local restored = false
            local function restoreHudOnce()
                if not restored then
                    restored = true
                    if type(restoreHud) == "function" then pcall(restoreHud, false) end
                end
                state.Capturing = false
            end
            local ScreenshotMaker = safeImport("ScreenshotMaker")
            if not ScreenshotMaker or type(ScreenshotMaker.MakePictureByName) ~= "function" then restoreHudOnce(); return end
            local directory = resolveWritableSavedDir()
            if not directory then restoreHudOnce(); return end
            local path = directory .. string.format("mrwin_%s.jpg", tostring(os.time()))
            local uiUtil = safeRequire("client.common.ui_util", true)
            local gameInstance = uiUtil and type(uiUtil.GetGameInstance) == "function" and uiUtil.GetGameInstance() or nil
            local enginePreTick = gameInstance and gameInstance.EnginePreTick
            if not enginePreTick or type(enginePreTick.Add) ~= "function" then restoreHudOnce(); return end
            local fired = false
            pcall(enginePreTick.Add, enginePreTick, function()
                if fired then return end
                fired = true
                local actualPath = nil
                pcall(function() actualPath = ScreenshotMaker.MakePictureByName(path, true) end)
                if type(enginePreTick.Clear) == "function" then pcall(enginePreTick.Clear, enginePreTick) end
                if type(actualPath) == "string" and actualPath ~= "" then path = actualPath end
                local attempts = 0
                local function checkCapture()
                    attempts = attempts + 1
                    local captured = false
                    if type(ScreenshotMaker.HasCaptured) == "function" then
                        pcall(function() captured = ScreenshotMaker.HasCaptured(path) and true or false end)
                    end
                    if captured then
                        restoreHudOnce()
                        if type(ScreenshotMaker.ResizePicture) == "function" then
                            pcall(ScreenshotMaker.ResizePicture, path, 0.6, path)
                        end
                        scheduleOnce(2.0, function()
                            if #readFile(path) > 0 then AutoFeedback.SendFeedback(path, kills, rank, segment)
                            else removeFile(path) end
                        end)
                    elseif attempts < 15 then
                        scheduleOnce(1.0, checkCapture)
                    else
                        restoreHudOnce()
                        removeFile(path)
                    end
                end
                scheduleOnce(1.0, checkCapture)
            end)
        end

        function AutoFeedback.ProcessWin(kills)
            local numKills = tonumber(kills) or 0
            local rank, segment = getRankAndSegment()
            if rank < 1000 or numKills <= 5 then return end
            state.Top1Detected = true
            local setHudHidden = createHudController()
            setHudHidden(true)
            local ok = pcall(captureAndSend, numKills, rank, segment, setHudHidden)
            if not ok then setHudHidden(false); state.Capturing = false end
        end

        local function getCurrentPlayerKills()
            local kills = 0
            pcall(function()
                local likeUtil = safeRequire("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient", true)
                if likeUtil and type(likeUtil.GetMyPlayerState) == "function" then
                    local playerState = likeUtil.GetMyPlayerState()
                    if type(playerState) == "table" and playerState.Kills then
                        kills = tonumber(playerState.Kills) or 0
                    end
                end
            end)
            return kills
        end

        local function handleKillMilestone(milestoneKills)
            if state.Top1Detected or state.SentMilestones[milestoneKills] then return end
            state.SentMilestones[milestoneKills] = true
            local rank, segment = getRankAndSegment()
            if rank >= 1500 and milestoneKills > 5 then
                local setHudHidden = createHudController()
                setHudHidden(true)
                local ok = pcall(captureAndSend, milestoneKills, rank, segment, setHudHidden)
                if not ok then setHudHidden(false); state.Capturing = false end
            end
        end

        local function startKillMilestoneMonitor()
            if state.MonitorStarted then return end
            state.MonitorStarted = true
            local function pollKills()
                if not state.Top1Detected and not state.Capturing then
                    local currentKills = tonumber(getCurrentPlayerKills()) or 0
                    for _, milestone in ipairs(killMilestones) do
                        if milestone <= currentKills and not state.SentMilestones[milestone] and not state.PendingMilestones[milestone] then
                            state.PendingMilestones[milestone] = true
                            scheduleOnce(2, function()
                                state.PendingMilestones[milestone] = nil
                                if not state.Top1Detected then handleKillMilestone(milestone) end
                            end)
                        end
                    end
                end
                scheduleOnce(1, pollKills)
            end
            scheduleOnce(1, pollKills)
        end

        local function tryInstallHook()
            pcall(function()
                local UIManager = rawget(_G, "UIManager")
                if type(UIManager) ~= "table" or type(UIManager.ShowUI) ~= "function" or UIManager.__MRMODHooked then return end
                local originalShowUI = UIManager.ShowUI
                safeSetField(UIManager, "ShowUI", shieldFn(function(uiName, params, ...)
                    local result = originalShowUI(uiName, params, ...)
                    pcall(function()
                        ensurePaidShieldLabel()
                        local inGameConfig = UIManager.UI_Config_InGame
                        if type(inGameConfig) ~= "table" then return end
                        for _, endUiName in ipairs({ "GameOverCountDown_UIBP", "GameOver_UIBP" }) do
                            local configID = inGameConfig[endUiName]
                            if configID and uiName == configID then
                                local kills = getCurrentPlayerKills()
                                scheduleOnce(2, function() AutoFeedback.ProcessWin(kills) end)
                                break
                            end
                        end
                    end)
                    return result
                end))
                safeSetField(UIManager, "__MRMODHooked", true)
                AutoFeedback.Hooked = true
                state.Hooked = true
            end)
        end

        local function scheduleTryInstallHook()
            if AutoFeedback.Hooked then return end
            tryInstallHook()
            if not AutoFeedback.Hooked then scheduleOnce(3.0, scheduleTryInstallHook) end
        end

        function AutoFeedback.Install()
            scheduleOnce(3.0, scheduleTryInstallHook)
        end

        AutoFeedback.Base64Encode = base64Encode
        AutoFeedback.UrlEncode = urlEncode
        AutoFeedback.GetRankName = getRankName

        safeSetField(_G, "AKMOD_AutoFeedbackRecovered", AutoFeedback)
        safeSetField(_G, "MRMOD_AutoFeedback", AutoFeedback)
        startKillMilestoneMonitor()
        AutoFeedback.Install()
    end)
end

-- ============================================================
-- 7. التشغيل الرئيسي والنبض المستمر (InitSecurityBypass)
-- ============================================================
local function areHooksIntact()
    local netUtil = rawget(_G, "NetUtil")
    if type(netUtil) == "table" and type(netUtil.SendPacket) == "function" and not netUtil.__mvqPacketHooked then
        return false
    end
    local lobby = safeRequire("client.network.Protocol.LobbyHandler", false, "LobbyHandler")
    if type(lobby) == "table" and type(lobby.on_posidon_update_ntf) == "function" then
        if not _shielded[lobby.on_posidon_update_ntf] then
            return false
        end
    end
    if HARDENED.criticalHooksIntact and not HARDENED.criticalHooksIntact() then
        return false
    end
    return true
end

local function runProtectionLayers()
    hookDebugGetinfo()
    hookStringDump()
    installAntiCrashGuard()
    applyDynamicKill()
    applyNetwork10mBanFix()
    patchTssAndCacheCpp()
    bypassSluaAndFiles()
    bypassSubsystemsAndAnogs()
    bypassBanStatesAndEmulator()
    applyMemoryPatcherBypass()
    applyAiAndBehavioralBypass()
    applyServerMemoryCryptoAndDeviceBypass()
    applyMaterialAimAndAggressiveReset()
    applyAntiReportBanLayer()
    applyReportCrashShieldLayer()
    applyAntiSpectateAndSurveillanceLayer()
    runtimeWatchdogTick()
    if HARDENED.apply then HARDENED.apply() end
    ensurePaidShieldLabel()
    markHooked("MasterLayers")
end

function InitSecurityBypass()
    local ok, err = pcall(function()
        installAntiCrashGuard()
        mod_active = checkLicense()
        bypassEnabled = mod_active

        if not bypassEnabled then
            safeSetField(_G, "IsBypassed", false)
            logMsg("License check failed.")
            return
        end

        ensurePaidShieldLabel()
        scheduleOnce(1.0, function()
            if not bypassEnabled then return end
            runProtectionLayers()
            installAutoFeedback()
        end)

        local ticker = safeRequire("common.time_ticker", true)
        if ticker and type(ticker.AddTimerLoop) == "function" and not rawget(_G, "__MVQWatchdogLoopStarted") then
            safeSetField(_G, "__MVQWatchdogLoopStarted", true)
            pcall(ticker.AddTimerLoop, 1.5, function()
                if not bypassEnabled then return end
                if SHIELD.CONFIG.LAZY_REARM and not areHooksIntact() then
                    runProtectionLayers()
                    return
                end
                runtimeWatchdogTick()
            end)
        end

        safeSetField(_G, "IsBypassed", true)
        safeSetField(_G, "__MVQ_ACTIVE", true)
        logMsg(PAID_SHIELD_TEXT)
    end)
    if not ok then
        recordErr("InitSecurityBypass", err)
    end
end

safeSetField(_G, "VIP_MASTER_INSTALL", InitSecurityBypass)

-- ============================================================
-- 8. دوال تشغيل اللعبة الأساسية (GameMain Core Runtime)
-- ============================================================
function CCallWaitFunction(func_name, ...)
    if not func_name then return end
    local fn = rawget(_G, func_name)
    if fn == nil then
        local sb = rawget(_G, "sandbox")
        if sb and type(sb.LogError) == "function" then
            pcall(sb.LogError, "CCallWaitFunction:" .. tostring(func_name) .. " Cannot find Function!")
        end
        return
    end
    local args = { ... }
    local co = coroutine.create(function()
        return fn(table.unpack and table.unpack(args) or unpack(args))
    end)
    local ok, wait_arg = coroutine.resume(co)
    if ok and wait_arg then
        local gameMod = rawget(_G, "Game")
        if gameMod and type(gameMod.WaitCo) == "function" then pcall(gameMod.WaitCo, gameMod, co, wait_arg) end
    elseif not ok then
        local util = safeRequire("common.utility", true)
        if util and type(util.ErrorMessageHandler) == "function" then pcall(util.ErrorMessageHandler, wait_arg) end
    end
end

function CallWithWait(fn, ...)
    if type(fn) ~= "function" then return end
    local args = { ... }
    local co = coroutine.create(function()
        return fn(table.unpack and table.unpack(args) or unpack(args))
    end)
    local ok, wait_arg = coroutine.resume(co)
    if ok and wait_arg then
        local gameMod = rawget(_G, "Game")
        if gameMod and type(gameMod.WaitCo) == "function" then pcall(gameMod.WaitCo, gameMod, co, wait_arg) end
    elseif not ok then
        local util = safeRequire("common.utility", true)
        if util and type(util.ErrorMessageHandler) == "function" then pcall(util.ErrorMessageHandler, wait_arg) end
    end
end

function InitNewPakWatcher(watcher_target, interval)
    local target = watcher_target or rawget(_G, "NEWPAK")
    local delay = tonumber(interval) or 3.0
    local function tick()
        pcall(function()
            if not target or target == "" then return end
            markProcessed("NEWPAK:" .. tostring(target))
            if type(target) == "string" then
                local mod = safeRequire(target, true)
                if mod and type(mod.Init) == "function" then pcall(mod.Init, mod) end
            elseif type(target) == "function" then
                pcall(target)
            end
        end)
    end
    local ticker = safeRequire("common.time_ticker", true)
    if ticker and type(ticker.AddTimer) == "function" then
        pcall(ticker.AddTimer, delay, tick)
        return true
    elseif ticker and type(ticker.AddTimerOnce) == "function" then
        pcall(ticker.AddTimerOnce, delay, tick)
        return true
    end
    tick()
    return false
end

function InitGameNet()
    pcall(function()
        local kismet = safeImport("KismetSystemLibrary")
        local gameMode = rawget(_G, "CGameMode")
        if kismet and type(kismet.IsDedicatedServer) == "function" and kismet.IsDedicatedServer(gameMode) then
            safeRequire("Server.server_entry", true)
            local rtb = safeRequire("GameLua.Mod.BaseMod.Common.RealTimeBan.RealTimeBan", true)
            if rtb and type(rtb.Init) == "function" then pcall(rtb.Init, rtb) end
        end
    end)
end

function InitBackPackUtil()
    pcall(function()
        local st_lib = safeImport("STExtraBlueprintFunctionLibrary")
        if not st_lib or type(st_lib.GetModString) ~= "function" then return end
        local mod_str = tostring(st_lib.GetModString(rawget(_G, "CGameMode")) or "")
        if string.find(mod_str, "DBZ", 1, true) then
            local mod = safeImport("BackpackDBZUtils")
            if mod and type(mod.RegisterInvokeClass) == "function" then mod.RegisterInvokeClass() end
        elseif string.find(mod_str, "TPlan", 1, true) then
            local mod = safeImport("BackpackTPlanUtils")
            if mod and type(mod.RegisterInvokeClass) == "function" then mod.RegisterInvokeClass() end
        else
            local mod = safeImport("BackpackUtilsClassical")
            if mod and type(mod.RegisterInvokeClass) == "function" then mod.RegisterInvokeClass() end
        end
    end)
end

function InitPreFile()
    pcall(function()
        local modules = {
            "GameLua.Mod.BaseMod.Common.Global",
            "GameLua.Mod.BaseMod.Common.Core.EnumDefine",
            "GameLua.Mod.BaseMod.GamePlay.Core.GameAPI",
            "GameLua.Mod.BaseMod.DS.Level.LevelManager",
            "GameLua.Mod.Library.DS.Task.TaskManager",
            "GameLua.Mod.Library.DS.AI.TeamAI.TeamAIOrder",
            "GameLua.Mod.Library.DS.AI.TeamAI.TeamAIManager",
            "common.func_util",
            "common.loc_util",
            "GameLua.Mod.BaseMod.GamePlay.Config.EventDefine",
            "client.common.event.EventProxy"
        }
        for _, mod_path in ipairs(modules) do safeRequire(mod_path, true) end
        safeSetField(_G, "SubsystemMgr", safeRequire("GameLua.GameCore.Module.Subsystem.SubsystemMgr", true))
        local gameplay_data = safeRequire("GameLua.GameCore.Data.GameplayData", true)
        if type(gameplay_data) == "table" then
            if rawget(_G, "Client") and type(gameplay_data.InitStandAloneEntry) == "function" then
                pcall(gameplay_data.InitStandAloneEntry)
            elseif type(gameplay_data.InitDSEntry) == "function" then
                pcall(gameplay_data.InitDSEntry)
            end
        end
    end)
end

function InitMapConfig()
    pcall(function()
        local mod_type, map_name, sub_mod = "", "", ""
        local gameplay_tools = safeRequire("GameLua.Mod.BaseMod.Common.GamePlayTools", true)
        local game_main_config = safeRequire("GameLua.GameCore.Main.GameMainConfig", true)
        if not (gameplay_tools and game_main_config) then return end

        local strUtil = safeRequire("common.string_util", true)
        local cgame = rawget(_G, "CGame")
        local mode_id = type(game_main_config.GetModeID) == "function" and game_main_config.GetModeID() or nil

        if mode_id and tonumber(mode_id) and tonumber(mode_id) > 0 then
            local mode_data = type(gameplay_tools.GetTableData) == "function" and gameplay_tools.GetTableData("BTMode", mode_id) or nil
            if not mode_data or not mode_data.MapID then return end
            local map_data = gameplay_tools.GetTableData("Map", mode_data.MapID)
            if not map_data or not map_data.MapPath or not strUtil or type(strUtil.Split) ~= "function" then return end
            local parts = strUtil.Split(map_data.MapPath, "/")
            map_name = parts[#parts]
            if rawget(_G, "IsEditor") and cgame and type(cgame.GetMapName) == "function" then map_name = cgame:GetMapName() end
            if not map_name then return end
            mod_type = mode_data.ModType
            sub_mod = mode_data.SubMod
        else
            if cgame and type(cgame.GetMapName) == "function" then map_name = cgame:GetMapName() end
            mod_type = type(game_main_config.GetModType) == "function" and game_main_config.GetModType() or ""
            sub_mod = type(game_main_config.GetSubLevel) == "function" and game_main_config.GetSubLevel() or ""
        end

        if mod_type == nil or mod_type == "" or mod_type == "Default" then
            mod_type = "BaseMod"
        elseif strUtil and type(strUtil.Split) == "function" then
            mod_type = strUtil.Split(tostring(mod_type), ";")[1]
        end

        sub_mod = (sub_mod and tostring(sub_mod) ~= "") and ("_" .. tostring(sub_mod)) or ""
        local config_path = "GameLua.Mod." .. tostring(mod_type) .. ".MapConfig." .. tostring(map_name) .. sub_mod .. "_Config"
        if type(gameplay_tools.LuaFileExits) == "function" and gameplay_tools.LuaFileExits(config_path) then
            safeRequire(config_path, true)
        end
    end)
end

function ModuleInit()
    ensurePaidShieldLabel()
    pcall(function()
        local gameStatus = rawget(_G, "GameStatus")
        if rawget(_G, "Client") and gameStatus and type(gameStatus.IsInLobbyOrMainCity) == "function"
            and gameStatus.IsInLobbyOrMainCity() then
            return
        end

        local game_main_config = safeRequire("GameLua.GameCore.Main.GameMainConfig", true)
        if not game_main_config then return end

        local cfg = type(game_main_config.GetConfig) == "function" and game_main_config.GetConfig(false) or nil
        if cfg then
            local gameplay_tools = safeRequire("GameLua.Mod.BaseMod.Common.GamePlayTools", true)
            if gameplay_tools and cfg.DSModeLogic and type(gameplay_tools.LuaFileExits) == "function"
                and gameplay_tools.LuaFileExits(cfg.DSModeLogic) then
                safeRequire(cfg.DSModeLogic, true)
            end
            local ds_net = safeRequire("ds_net", true)
            if ds_net and type(ds_net.InitRoute) == "function" then pcall(ds_net.InitRoute, cfg.EventConfig) end
            state.CurrentConfig = cfg
        end

        if type(game_main_config.ApplyModOtherConfigs) == "function" then pcall(game_main_config.ApplyModOtherConfigs, false) end
        InitBackPackUtil()

        local lvlMgr = rawget(_G, "LevelManager")
        if type(lvlMgr) == "table" and type(lvlMgr.Init) == "function" then pcall(lvlMgr.Init) end

        local subMgr = rawget(_G, "SubsystemMgr")
        if not rawget(_G, "Client") and type(subMgr) == "table" then
            if type(subMgr.InitDev) == "function" then pcall(subMgr.InitDev, subMgr, "DS") end
            if type(subMgr.Init) == "function" and subMgr:Init("DS") and type(subMgr.CallOnInit) == "function" then
                pcall(subMgr.CallOnInit, subMgr)
            end
        end

        CCallWaitFunction("CCallInitMap")

        if type(lvlMgr) == "table" and lvlMgr.nWaitingLevelStreaming == 0 then
            if type(lvlMgr.LevelActorsAdapter) == "function" then pcall(lvlMgr.LevelActorsAdapter) end
            lvlMgr.bInit = true
            if rawget(_G, "CCallInitGlobals") then CCallWaitFunction("CCallInitGlobals") end
        end

        InitGameNet()

        pcall(function()
            local aliasMgr = safeRequire("GameLua.Mod.Library.DS.Alias.AliasManager", true)
            if aliasMgr and type(aliasMgr.Init) == "function" then aliasMgr:Init() end

            local teammateLbl = safeRequire("GameLua.Mod.BaseMod.DS.Like.IngameTeammateLabelCheck", true)
            if teammateLbl and type(teammateLbl.Init) == "function" then teammateLbl.Init() end

            local serverPlayerMgr = safeRequire("Server.Data.ServerPlayerDataMgr", true)
            if serverPlayerMgr and type(serverPlayerMgr.Init) == "function" then serverPlayerMgr.Init() end

            local weaponSys = safeRequire("GameLua.GameCore.Module.Weapon.WeaponSystem", true)
            if weaponSys and type(weaponSys.Init) == "function" then weaponSys:Init() end

            local careerLogic = safeRequire("GameLua.Mod.Library.DS.Career.DSCareerFlagLogic", true)
            if careerLogic and type(careerLogic.Init) == "function" then careerLogic.Init() end
        end)

        if rawget(_G, "IsEditor") then safeRequire("blacklist.editor.debugger.logic_hot_update", true) end
    end)
end

function InitEnv()
    InitSecurityBypass()
    InitPreFile()
    InitNewPakWatcher(rawget(_G, "NEWPAK"), 3.0)
    if rawget(_G, "Server") then
        safeRequire("GameLua.GameCore.Main.LuaGCStrategy", true)
        safeRequire("client.config.pubgm_package", true)
    end
end

-- تشغيل فوري للحماية عند الحقن أو تحميل GameMain
InitSecurityBypass()

return state
