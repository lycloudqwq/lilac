local mp = require("mp")
local msg = require("mp.msg")
local utils = require("mp.utils")
local options = require("mp.options")

local opts = {
    seek_back = 30,          -- 播放键左侧按钮后退的秒数
    seek_forward = 30,       -- 播放键右侧按钮前进的秒数
    hide_timeout = 1500,     -- 鼠标静止多少毫秒后隐藏（播放、暂停都生效）
    fade_duration = 320,     -- 淡入淡出时长（毫秒），0 表示不做动画
    min_scale = 0.75,        -- 缩放下限
    max_scale = 2.0,         -- 缩放上限
    min_width = 640,         -- 窗口宽度（像素）小于该值时不显示控制条
    volume_step = 1,         -- 在音量条上滚动滚轮时每格调整的音量
    speeds = "0.5,0.75,1,1.5,2,3", -- 倍速面板里的选项
    playlist_rows = 7,       -- 播放列表面板一次显示的行数
    sub_avoid = true,        -- 控制条显示时把字幕上移，避免被挡住
    font = "Microsoft YaHei UI",
    icon_font = "Segoe Fluent Icons",
}
options.read_options(opts, "lilac_osc")

local speeds = {}
for v in opts.speeds:gmatch("[^,%s]+") do
    speeds[#speeds + 1] = tonumber(v)
end

-- 设计稿尺寸（窗口 1280×720 时，缩放系数 s = 1）
local D = {
    bar_w = 600, bar_h = 90, bar_r = 16, bar_bottom = 22,
    bar_pad_x = 14, bar_pad_top = 10, bar_pad_bottom = 8, row1_h = 40, row2_h = 30,
    btn = 30, btn_r = 7, icon = 19, btn_gap = 2,
    play_btn = 40,
    play_tri_w = 21, play_tri_h = 24, play_tri_r = 5, play_tri_dx = 1.5, -- 播放图标：实心圆角三角，右移做视觉居中
    pause_bar_w = 7, pause_bar_h = 22, pause_gap = 7, pause_bar_r = 1.5, -- 暂停图标：两条实心竖条
    seek_btn = 34, seek_gap = 14, seek_ring = 10.5, seek_stroke = 1.6, seek_num = 11,
    vol_w = 88, track = 4, knob = 12,
    time_w = 48, time_w_hours = 58, time_fs = 12, time_gap = 10, seek_hit = 16,
    speed_fs = 13, speed_pad = 7,
    pill_h = 34, pill_r = 10, pill_top = 14, pill_pad = 16, title_fs = 13,
    wc_btn_w = 38, wc_btn_h = 28, wc_pad = 2, wc_icon = 11,
    pop_gap = 8, pop_pad = 6, pop_r = 12, pop_row = 30, pop_head = 26, row_r = 7,
    pop_fs = 13, pop_small_fs = 12, check = 14,
    bubble_fs = 11, bubble_h = 19, bubble_pad = 7,
    thumb_w = 320, thumb_h = 240, thumb_gap = 6, -- 缩略图按视频比例放进 thumb_w × thumb_h 的框里
}

-- 颜色：ASS 使用 BGR 顺序
local C = {
    text = "F4F2F2",  -- #F2F2F4
    bar = "1E1A1A",   -- #1A1A1E
    pop = "2C2828",   -- #28282C
    white = "FFFFFF",
    lilac = "FFB3C9", -- #C9B3FF
    red = "1C2BC4",   -- #C42B1C，关闭按钮悬停
    -- Tailwind CSS cyan
    played = "EED322",   -- cyan-400 #22D3EE
    buffered = "90740E", -- cyan-700 #0E7490
    track = "634E16",    -- cyan-900 #164E63
    knob = "F9E867",     -- cyan-300 #67E8F9
}

local TEXT_K = 1.12 -- 设计稿字号（CSS px）换算到 ASS \fs 的系数（Microsoft YaHei UI）

-- 码位转 UTF-8，只处理 U+0800–U+FFFF（下面的图标都在这个范围内）
local function u8(cp)
    return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

-- Segoe Fluent Icons
local G = {
    play = u8(0xE768),
    mute = u8(0xE74F), vol0 = u8(0xE992), vol1 = u8(0xE993), vol2 = u8(0xE994), vol3 = u8(0xE995),
    audio = u8(0xE7F6), sub = u8(0xE7F0), list = u8(0xE8FD),
    fullscreen = u8(0xE740), unfullscreen = u8(0xE73F),
    minimize = u8(0xE921), maximize = u8(0xE922), restore = u8(0xE923), close = u8(0xE8BB),
    check = u8(0xE73E), prev = u8(0xE892), next = u8(0xE893), minus = u8(0xE738), plus = u8(0xE710),
}

local LANG = {
    chi = "中文", zho = "中文", zh = "中文",
    chs = "简体中文", sc = "简体中文", ["zh-hans"] = "简体中文", ["zh-cn"] = "简体中文", ["zh-sg"] = "简体中文",
    cht = "繁體中文", tc = "繁體中文", ["zh-hant"] = "繁體中文", ["zh-tw"] = "繁體中文", ["zh-hk"] = "繁體中文",
    jpn = "日本語", ja = "日本語", eng = "English", en = "English", kor = "한국어", ko = "한국어",
    fre = "Français", fra = "Français", fr = "Français", ger = "Deutsch", deu = "Deutsch", de = "Deutsch",
    spa = "Español", es = "Español", ita = "Italiano", it = "Italiano", rus = "Русский", ru = "Русский",
    por = "Português", pt = "Português", tha = "ไทย", th = "ไทย", vie = "Tiếng Việt", vi = "Tiếng Việt",
}

local CODEC = {
    aac = "AAC", ac3 = "AC-3", eac3 = "E-AC-3", dts = "DTS", truehd = "TrueHD", flac = "FLAC",
    opus = "Opus", mp3 = "MP3", vorbis = "Vorbis", alac = "ALAC",
    ass = "ASS", ssa = "SSA", subrip = "SRT", webvtt = "VTT", hdmv_pgs_subtitle = "PGS",
    dvd_subtitle = "VobSub", dvb_subtitle = "DVB", mov_text = "TX3G",
}

local CHANNELS = { [1] = "1.0", [2] = "2.0", [3] = "2.1", [6] = "5.1", [8] = "7.1" }

local PANELS = { speed = true, audio = true, sub = true, list = true }

local state = {
    osd_w = 0, osd_h = 0,
    mx = -1, my = -1, mouse_in = false,
    fade = 0, fade_target = 0, fade_last = 0,
    popup = nil, list_scroll = nil,
    hover = nil, pressed = nil, dragging = nil,
    show_remaining = true,
    vol_bubble_until = 0,
    hits = {},
    seek_geom = nil, vol_geom = nil,
    thumb_on = false,     -- 是否在向 thumbfast 请求缩略图
    thumb_frame = nil,    -- thumbfast 最近一次生成的缩略图（thumbfast-render 消息）
    thumb_seq = 0,        -- 缩略图更新次数，用来判断要不要重新 overlay-add
    thumb_key = nil,      -- 上一次 overlay-add 的参数
    sub_margin = nil, osd_margin = nil,
}

local props = {
    pause = false, time_pos = nil, duration = nil, volume = 100, mute = false, speed = 1,
    aid = false, sid = false, sub_delay = 0, tracks = {}, playlist = {}, playlist_pos = -1,
    chapters = {}, cache = nil, title = "", fullscreen = false, maximized = false,
    sub_align = "bottom", osd_align = "top",
}

local thumbfast = { width = 0, height = 0, disabled = true, available = false }

------------------------------------------------------------------------
-- 工具函数
------------------------------------------------------------------------

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function esc(s)
    if not s:find("[\\{}]") then return s end
    local r = mp.command_native({ "escape-ass", s })
    return type(r) == "string" and r or s
end

local function fmt_time(t, hours)
    t = math.max(0, math.floor(t))
    local hh = math.floor(t / 3600)
    local mm = math.floor(t % 3600 / 60)
    local ss = t % 60
    if hours or hh > 0 then
        return string.format("%d:%02d:%02d", hh, mm, ss)
    end
    return string.format("%d:%02d", mm, ss)
end

local function fmt_speed(v)
    if math.abs(v - math.floor(v + 0.5)) < 1e-6 then
        return string.format("%.1f", v)
    end
    return (string.format("%.2f", v):gsub("0+$", ""))
end

local function fmt_num(v)
    if math.abs(v - math.floor(v + 0.5)) < 1e-6 then
        return string.format("%d", math.floor(v + 0.5))
    end
    return string.format("%g", v)
end

local function utf8_chars(s)
    local t = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end

-- 估算单个字符宽度（以字号为 1 的 em 计）
local function char_em(ch)
    local b1 = ch:byte(1)
    if b1 < 128 then
        if ch == " " then return 0.3 end
        if ch:match("%u") then return 0.62 end
        if ch:match("[%l%d]") then return 0.54 end
        return 0.34
    end
    if #ch == 3 then
        local cp = (b1 % 16) * 4096 + (ch:byte(2) % 64) * 64 + (ch:byte(3) % 64)
        if cp >= 0x2E80 then return 1.0 end
        return 0.6
    end
    if #ch >= 4 then return 1.0 end
    return 0.6
end

local function estimate_em(s)
    local total = 0
    for _, ch in ipairs(utf8_chars(s)) do total = total + char_em(ch) end
    return total
end

-- 文字宽度：exact 为 true 时用 libass 实际排版测一次（结果缓存），否则按字符估算
local measure_ov
local width_cache, width_cache_n = {}, 0
local function text_width(s, px, exact)
    if s == "" then return 0 end
    if not exact then return estimate_em(s) * px end
    local em = width_cache[s]
    if not em then
        em = estimate_em(s)
        measure_ov = measure_ov or mp.create_osd_overlay("ass-events")
        measure_ov.hidden = true
        measure_ov.compute_bounds = true
        measure_ov.res_x, measure_ov.res_y = state.osd_w, state.osd_h
        measure_ov.data = string.format("{\\an7\\pos(0,0)\\fn%s\\fs%.2f\\bord0\\shad0\\q2}%s",
            opts.font, 24 * TEXT_K, esc(s))
        local r = measure_ov:update()
        -- 文字超出窗口时测量结果被截断，这时退回估算值
        if type(r) == "table" and r.x1 and r.x1 < state.osd_w - 1 then
            em = r.x1 / 24
        end
        if width_cache_n > 600 then width_cache, width_cache_n = {}, 0 end
        width_cache[s] = em
        width_cache_n = width_cache_n + 1
    end
    return em * px
end

-- 按宽度截断，末尾加省略号
local function truncate(s, px, maxw)
    if maxw <= 0 then return "" end
    local full = text_width(s, px, true)
    if full <= maxw then return s end
    local est = estimate_em(s) * px
    local ratio = est > 0 and full / est or 1
    local acc = 0.6 * px * ratio
    local outc = {}
    for _, ch in ipairs(utf8_chars(s)) do
        local cw = char_em(ch) * px * ratio
        if acc + cw > maxw then break end
        acc = acc + cw
        outc[#outc + 1] = ch
    end
    return table.concat(outc) .. "…"
end

local function track_label(tr)
    local lang = tr.lang and (LANG[tr.lang:lower()] or tr.lang) or nil
    local title = tr.title
    local primary
    local parts = {}
    local function add(v) if v and v ~= "" then parts[#parts + 1] = v end end
    if tr.external and lang then
        -- 外挂文件的 title 是文件名，识别出语言时优先显示语言
        primary = lang
    elseif title and title ~= "" then
        primary = title
        if lang and not title:find(lang, 1, true) then add(lang) end
    else
        primary = lang or ((tr.type == "audio" and "音轨 " or "字幕 ") .. tr.id)
    end
    local codec = tr.codec
    if codec then add(CODEC[codec] or (codec:match("^pcm") and "PCM") or codec:upper()) end
    if tr.type == "audio" then
        local ch = tr["demux-channel-count"]
        if ch then add(CHANNELS[ch] or (ch .. "ch")) end
        if tr.external then add("外挂") end
        if tr.default then add("默认") end
    else
        add(tr.external and "外挂" or "内嵌")
    end
    return primary, table.concat(parts, " · ")
end

local function entry_name(e)
    if e.title and e.title ~= "" then return e.title end
    local f = e.filename or ""
    local _, name = utils.split_path(f)
    if not name or name == "" then name = f end
    return (name:gsub("%.[^%.]+$", ""))
end

local function chapter_at(t)
    local name = nil
    for i, ch in ipairs(props.chapters or {}) do
        if ch.time and ch.time <= t then
            name = (ch.title and ch.title ~= "") and ch.title or ("第 " .. i .. " 章")
        end
    end
    return name
end

------------------------------------------------------------------------
-- ASS 绘制
------------------------------------------------------------------------

local out = {}

local function alpha(op)
    local a = 255 - math.floor(clamp(op * state.fade, 0, 1) * 255 + 0.5)
    return string.format("%02X", a)
end

-- \p3 绘图：坐标乘 4，精度 1/4 像素
local function n4(v) return math.floor(v * 4 + 0.5) end

local function path_rrect(x, y, w, h, r)
    r = math.max(0, math.min(r, w / 2, h / 2))
    local k = r * 0.4477
    local x2, y2 = x + w, y + h
    return string.format(
        "m %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d",
        n4(x + r), n4(y), n4(x2 - r), n4(y),
        n4(x2 - k), n4(y), n4(x2), n4(y + k), n4(x2), n4(y + r),
        n4(x2), n4(y2 - r),
        n4(x2), n4(y2 - k), n4(x2 - k), n4(y2), n4(x2 - r), n4(y2),
        n4(x + r), n4(y2),
        n4(x + k), n4(y2), n4(x), n4(y2 - k), n4(x), n4(y2 - r),
        n4(x), n4(y + r),
        n4(x), n4(y + k), n4(x + k), n4(y), n4(x + r), n4(y))
end

-- 圆角多边形：每个顶点沿两条边各退 r，再用贝塞尔曲线连起来。
local function path_round_poly(pts, r)
    local n = #pts
    local p = {}
    for i = 1, n do
        local v, a, b = pts[i], pts[(i - 2) % n + 1], pts[i % n + 1]
        local function toward(q)
            local dx, dy = q[1] - v[1], q[2] - v[2]
            local len = math.sqrt(dx * dx + dy * dy)
            return v[1] + dx / len * r, v[2] + dy / len * r
        end
        local x1, y1 = toward(a)
        local x2, y2 = toward(b)
        local c1x, c1y = x1 + (v[1] - x1) * 0.55, y1 + (v[2] - y1) * 0.55
        local c2x, c2y = x2 + (v[1] - x2) * 0.55, y2 + (v[2] - y2) * 0.55
        p[#p + 1] = string.format("%s %d %d b %d %d %d %d %d %d", i == 1 and "m" or "l",
            n4(x1), n4(y1), n4(c1x), n4(c1y), n4(c2x), n4(c2y), n4(x2), n4(y2))
    end
    return table.concat(p, " ")
end

local function shape(path, color, op)
    if op <= 0 then return end
    out[#out + 1] = string.format("{\\an7\\pos(0,0)\\bord0\\shad0\\blur0\\1c&H%s&\\1a&H%s&\\p3}%s{\\p0}",
        color, alpha(op), path)
end

local function rrect(x, y, w, h, r, color, op)
    if w <= 0 or h <= 0 then return end
    shape(path_rrect(x, y, w, h, r), color, op)
end

local function circle(cx, cy, r, color, op)
    rrect(cx - r, cy - r, 2 * r, 2 * r, r, color, op)
end

local function label(x, y, an, s, px, color, op, bold)
    if s == "" then return end
    out[#out + 1] = string.format("{\\an%d\\pos(%.2f,%.2f)\\fn%s\\fs%.2f\\b%d\\bord0\\shad0\\blur0\\q2\\1c&H%s&\\1a&H%s&}%s",
        an, x, y, opts.font, px * TEXT_K, bold and 1 or 0, color, alpha(op), esc(s))
end

local function icon(x, y, glyph, px, color, op)
    out[#out + 1] = string.format("{\\an5\\pos(%.2f,%.2f)\\fn%s\\fs%.2f\\b0\\bord0\\shad0\\blur0\\q2\\1c&H%s&\\1a&H%s&}%s",
        x, y, opts.icon_font, px, color, alpha(op), glyph)
end

-- 圆形箭头（快退 dir=-1 / 快进 dir=1），中间写秒数
local function seek_icon(cx, cy, s, dir, seconds)
    local R, t = D.seek_ring * s, D.seek_stroke * s
    local m = dir < 0 and 1 or -1
    local outer, inner = {}, {}
    for deg = -90, 180, 10 do
        local a = math.rad(deg)
        outer[#outer + 1] = { cx + m * math.cos(a) * (R + t / 2), cy + math.sin(a) * (R + t / 2) }
        inner[#inner + 1] = { cx + m * math.cos(a) * (R - t / 2), cy + math.sin(a) * (R - t / 2) }
    end
    local p = { string.format("m %d %d", n4(outer[1][1]), n4(outer[1][2])) }
    for i = 2, #outer do p[#p + 1] = string.format("l %d %d", n4(outer[i][1]), n4(outer[i][2])) end
    for i = #inner, 1, -1 do p[#p + 1] = string.format("l %d %d", n4(inner[i][1]), n4(inner[i][2])) end
    shape(table.concat(p, " "), C.text, 1)
    local ay = cy - R
    local tip = cx - m * 4.4 * s
    local base = cx + m * 0.9 * s
    shape(string.format("m %d %d l %d %d l %d %d", n4(tip), n4(ay), n4(base), n4(ay - 3.7 * s), n4(base), n4(ay + 3.7 * s)),
        C.text, 1)
    label(cx, cy + 0.6 * s, 5, fmt_num(seconds), D.seek_num * s, C.text, 1, true)
end

------------------------------------------------------------------------
-- 输入区域（强制绑定，盖过 input.conf）
------------------------------------------------------------------------

local section_on = {}

local function set_section(name, rect)
    if rect then
        mp.set_mouse_area(math.floor(rect[1]), math.floor(rect[2]), math.ceil(rect[3]), math.ceil(rect[4]), name)
        if not section_on[name] then
            mp.enable_key_bindings(name)
            section_on[name] = true
        end
    elseif section_on[name] then
        mp.disable_key_bindings(name)
        section_on[name] = false
    end
end

local function update_sections(rects)
    local active = state.fade_target == 1 and rects ~= nil
    rects = rects or {}
    set_section("lilac-title", active and rects.title or nil)
    set_section("lilac-wc", active and rects.wc or nil)
    set_section("lilac-bar", active and rects.bar or nil)
    set_section("lilac-vol", active and rects.vol or nil)
    set_section("lilac-pop", active and rects.pop or nil)
    set_section("lilac-modal", (active and state.popup) and { 0, 0, state.osd_w, state.osd_h } or nil)
end

-- 控制条显示时把底部对齐的字幕和 OSD 消息上移。
local function update_margins(visible, s)
    local m = 0
    if visible and opts.sub_avoid then
        m = math.floor((D.bar_bottom + D.bar_h + D.pop_gap) * s * 720 / state.osd_h + 0.5)
    end
    local sub_m = props.sub_align == "bottom" and m or 0
    local osd_m = props.osd_align == "bottom" and m or 0
    if sub_m ~= state.sub_margin then
        state.sub_margin = sub_m
        mp.set_property_number("sub-margin-y-offset", sub_m)
    end
    if osd_m ~= state.osd_margin then
        state.osd_margin = osd_m
        mp.set_property_number("osd-margin-y-offset", osd_m)
    end
end

-- 缩略图用 thumbfast 的渲染模式：thumbfast 只负责生成图片，
-- 由这里用 overlay-add 按 dw × dh 显示，这样尺寸能跟着窗口缩放。
local function update_thumb(req)
    if req then
        mp.commandv("script-message-to", "thumbfast", "thumb", tostring(req.time), "", "", mp.get_script_name())
        state.thumb_on = true
        local f = state.thumb_frame
        if not f then return end
        local key = string.format("%d %d %d %d %d", req.x, req.y, req.dw, req.dh, state.thumb_seq)
        if key == state.thumb_key then return end
        state.thumb_key = key
        mp.command_native_async({
            name = "overlay-add", id = f.overlay_id, x = req.x, y = req.y,
            file = f.thumbnail .. ".bgra", offset = 0, fmt = "bgra",
            w = f.width, h = f.height, stride = 4 * f.width, dw = req.dw, dh = req.dh,
        }, function() end)
    elseif state.thumb_on then
        mp.commandv("script-message-to", "thumbfast", "clear")
        if state.thumb_key then
            mp.command_native_async({ name = "overlay-remove", id = state.thumb_frame.overlay_id }, function() end)
        end
        state.thumb_on, state.thumb_frame, state.thumb_key = false, nil, nil
    end
end

------------------------------------------------------------------------
-- 渲染
------------------------------------------------------------------------

local ov = mp.create_osd_overlay("ass-events")
local render_pending = false

local function popup_rows()
    local p = state.popup
    local rows = {}
    if p == "speed" then
        for _, v in ipairs(speeds) do
            rows[#rows + 1] = { kind = "speed", value = v, label = fmt_speed(v) .. "×",
                selected = math.abs((props.speed or 1) - v) < 1e-6 }
        end
    elseif p == "audio" then
        for _, tr in ipairs(props.tracks or {}) do
            if tr.type == "audio" then
                local l, d = track_label(tr)
                rows[#rows + 1] = { kind = "aid", value = tr.id, label = l, detail = d, selected = props.aid == tr.id }
            end
        end
        if #rows == 0 then rows[1] = { label = "没有音轨", disabled = true } end
    elseif p == "sub" then
        rows[1] = { kind = "sid", value = "no", label = "关闭", selected = not props.sid }
        for _, tr in ipairs(props.tracks or {}) do
            if tr.type == "sub" then
                local l, d = track_label(tr)
                rows[#rows + 1] = { kind = "sid", value = tr.id, label = l, detail = d, selected = props.sid == tr.id }
            end
        end
    elseif p == "list" then
        for i, e in ipairs(props.playlist or {}) do
            rows[#rows + 1] = { kind = "pl", value = i - 1, label = entry_name(e), index = i,
                current = (e.current or e.playing) and true or false }
        end
        if #rows == 0 then rows[1] = { label = "播放列表是空的", disabled = true } end
    end
    return rows
end

local function render()
    render_pending = false
    local w, h = state.osd_w, state.osd_h
    -- 窗口太窄时不显示任何悬浮元素
    if w < opts.min_width then state.popup = nil end
    if state.fade <= 0 or w < opts.min_width then
        ov:remove()
        state.hits = {}
        update_sections(nil)
        update_thumb(nil)
        update_margins(false, 1)
        return
    end

    out = {}
    local hits = {}
    local rects = {}
    local hv = state.hover
    local s = clamp(math.min(w / 1280, h / 720), opts.min_scale, opts.max_scale)
    local bord = math.max(1, math.floor(s + 0.5))

    local function hit(id, x1, y1, x2, y2, data)
        hits[#hits + 1] = { id = id, x1 = x1, y1 = y1, x2 = x2, y2 = y2, data = data }
    end
    local function panel(x, y, pw, ph, r, color, op, border_op)
        rrect(x - bord, y - bord, pw + 2 * bord, ph + 2 * bord, r + bord, C.white, border_op)
        rrect(x, y, pw, ph, r, color, op)
    end
    local function btn_bg(id, x, y, bw_, bh_, active)
        if active then
            rrect(x, y, bw_, bh_, D.btn_r * s, C.white, 0.18)
        elseif hv == id then
            rrect(x, y, bw_, bh_, D.btn_r * s, C.white, 0.12)
        end
    end
    local function button(id, cx, cy, size, glyph, isize, active, op)
        btn_bg(id, cx - size / 2, cy - size / 2, size, size, active)
        icon(cx, cy, glyph, isize, C.text, op or 1)
        hit(id, cx - size / 2, cy - size / 2, cx + size / 2, cy + size / 2)
    end
    local function bubble(cx, bottom, txt)
        local fs = D.bubble_fs * s
        local bw_ = text_width(txt, fs) + 2 * D.bubble_pad * s
        local bh_ = D.bubble_h * s
        local x1 = clamp(cx - bw_ / 2, 8 * s, w - 8 * s - bw_)
        rrect(x1, bottom - bh_, bw_, bh_, 6 * s, C.pop, 0.95)
        label(x1 + bw_ / 2, bottom - bh_ / 2, 5, txt, fs, C.text, 1)
        return bottom - bh_
    end

    -- 顶部：窗口按钮
    local pill_h = D.pill_h * s
    local pill_y = D.pill_top * s
    local wc_w = (3 * D.wc_btn_w + 2 * D.wc_pad) * s
    local wc_x = w - D.pill_top * s - wc_w
    panel(wc_x, pill_y, wc_w, pill_h, D.pill_r * s, C.bar, 0.84, 0.09)
    local wc = {
        { "wc_min", G.minimize }, { "wc_max", props.maximized and G.restore or G.maximize }, { "wc_close", G.close },
    }
    for i, b in ipairs(wc) do
        local x1 = wc_x + D.wc_pad * s + (i - 1) * D.wc_btn_w * s
        local y1 = pill_y + (pill_h - D.wc_btn_h * s) / 2
        if hv == b[1] then
            if b[1] == "wc_close" then
                rrect(x1, y1, D.wc_btn_w * s, D.wc_btn_h * s, D.btn_r * s, C.red, 1)
            else
                rrect(x1, y1, D.wc_btn_w * s, D.wc_btn_h * s, D.btn_r * s, C.white, 0.12)
            end
        end
        icon(x1 + D.wc_btn_w * s / 2, pill_y + pill_h / 2, b[2], D.wc_icon * s, C.text, 1)
        hit(b[1], x1, pill_y, x1 + D.wc_btn_w * s, pill_y + pill_h)
    end
    rects.wc = { wc_x, pill_y, wc_x + wc_w, pill_y + pill_h }

    -- 顶部：标题
    local title = props.title or ""
    if title ~= "" then
        local fs = D.title_fs * s
        local pad = D.pill_pad * s
        local max_pw = w * 0.46
        local txt = truncate(title, fs, max_pw - 2 * pad)
        local pw = math.min(max_pw, text_width(txt, fs, true) + 2 * pad)
        local px = (w - pw) / 2
        panel(px, pill_y, pw, pill_h, D.pill_r * s, C.bar, 0.84, 0.09)
        label(w / 2, pill_y + pill_h / 2, 5, txt, fs, C.text, 1)
        hit("title", px, pill_y, px + pw, pill_y + pill_h)
        rects.title = { px, pill_y, px + pw, pill_y + pill_h }
    end

    -- 底部：控制条
    local bw = D.bar_w * s
    local bh = D.bar_h * s
    local bx = (w - bw) / 2
    local by = h - D.bar_bottom * s - bh
    panel(bx, by, bw, bh, D.bar_r * s, C.bar, 0.84, 0.09)
    hit("bar", bx, by, bx + bw, by + bh)
    rects.bar = { bx, by, bx + bw, by + bh }
    local left, right = bx + D.bar_pad_x * s, bx + bw - D.bar_pad_x * s
    local r1 = by + (D.bar_pad_top + D.row1_h / 2) * s
    local r2 = by + bh - (D.bar_pad_bottom + D.row2_h / 2) * s
    local bs = D.btn * s

    -- 音量
    local vol = props.volume or 0
    local vg = props.mute and G.mute or (vol <= 0 and G.vol0) or (vol < 34 and G.vol1) or (vol < 67 and G.vol2) or G.vol3
    button("vol_icon", left + bs / 2, r1, bs, vg, D.icon * s)
    local vx = left + bs + 6 * s
    local vw = D.vol_w * s
    local vth = D.track * s
    local vf = clamp(vol / 100, 0, 1)
    rrect(vx, r1 - vth / 2, vw, vth, vth / 2, C.white, 0.25)
    if vf > 0 then rrect(vx, r1 - vth / 2, vw * vf, vth, vth / 2, C.text, props.mute and 0.4 or 1) end
    circle(vx + vw * vf, r1, D.knob * s / 2, C.white, 1)
    hit("vol_slider", vx - 6 * s, r1 - 10 * s, vx + vw + 6 * s, r1 + 10 * s)
    state.vol_geom = { x1 = vx, w = vw }
    if state.dragging == "vol" or mp.get_time() < state.vol_bubble_until then
        bubble(vx + vw * vf, r1 - 9 * s, tostring(math.floor(vol + 0.5)))
    end
    rects.vol = { left, r1 - bs / 2, vx + vw + 6 * s, r1 + bs / 2 }

    -- 中间：快退 / 播放暂停 / 快进
    local cx = bx + bw / 2
    local pb = D.play_btn * s
    btn_bg("play", cx - pb / 2, r1 - pb / 2, pb, pb)
    if props.pause then
        local tw_, th_ = D.play_tri_w * s, D.play_tri_h * s
        local x0 = cx + D.play_tri_dx * s - tw_ / 2
        shape(path_round_poly({ { x0, r1 - th_ / 2 }, { x0 + tw_, r1 }, { x0, r1 + th_ / 2 } }, D.play_tri_r * s), C.text, 1)
    else
        local pw_, ph_, pg = D.pause_bar_w * s, D.pause_bar_h * s, D.pause_gap * s
        rrect(cx - pg / 2 - pw_, r1 - ph_ / 2, pw_, ph_, D.pause_bar_r * s, C.text, 1)
        rrect(cx + pg / 2, r1 - ph_ / 2, pw_, ph_, D.pause_bar_r * s, C.text, 1)
    end
    hit("play", cx - pb / 2, r1 - pb / 2, cx + pb / 2, r1 + pb / 2)
    local off = (D.play_btn / 2 + D.seek_gap + D.seek_btn / 2) * s
    local sb = D.seek_btn * s
    for _, b in ipairs({ { "seek_back", cx - off, -1, opts.seek_back }, { "seek_fwd", cx + off, 1, opts.seek_forward } }) do
        btn_bg(b[1], b[2] - sb / 2, r1 - sb / 2, sb, sb)
        seek_icon(b[2], r1, s, b[3], b[4])
        hit(b[1], b[2] - sb / 2, r1 - sb / 2, b[2] + sb / 2, r1 + sb / 2)
    end

    -- 右侧：倍速 / 音轨 / 字幕 / 播放列表 / 全屏
    local x = right
    local function rbtn(id, glyph, active, op)
        button(id, x - bs / 2, r1, bs, glyph, D.icon * s, active, op)
        x = x - bs - D.btn_gap * s
    end
    local n_audio = 0
    for _, tr in ipairs(props.tracks or {}) do
        if tr.type == "audio" then n_audio = n_audio + 1 end
    end
    rbtn("fs", props.fullscreen and G.unfullscreen or G.fullscreen)
    rbtn("list", G.list, state.popup == "list")
    rbtn("sub", G.sub, state.popup == "sub")
    rbtn("audio", G.audio, state.popup == "audio", n_audio <= 1 and 0.4 or 1)
    local spd = props.speed or 1
    local st = fmt_speed(spd) .. "×"
    local sfs = D.speed_fs * s
    local cw = text_width(st, sfs) + 2 * D.speed_pad * s
    btn_bg("speed", x - cw, r1 - bs / 2, cw, bs, state.popup == "speed")
    label(x - cw / 2, r1, 5, st, sfs, math.abs(spd - 1) > 1e-6 and C.lilac or C.text, 1)
    hit("speed", x - cw, r1 - bs / 2, x, r1 + bs / 2)

    -- 第二行：时间 + 进度条
    local dur = props.duration
    local pos = props.time_pos or 0
    local hours = dur and dur >= 3600
    local tw = (hours and D.time_w_hours or D.time_w) * s
    local tfs = D.time_fs * s
    label(left, r2, 4, fmt_time(pos, hours), tfs, C.text, 1)
    local rt = "--:--"
    if dur and dur > 0 then
        rt = state.show_remaining and ("-" .. fmt_time(dur - pos, hours)) or fmt_time(dur, hours)
    end
    label(right, r2, 6, rt, tfs, C.text, 1)
    hit("time_right", right - tw, r2 - 10 * s, right, r2 + 10 * s)

    local sx1, sx2 = left + tw + D.time_gap * s, right - tw - D.time_gap * s
    local sw = sx2 - sx1
    local th = D.track * s
    rrect(sx1, r2 - th / 2, sw, th, th / 2, C.track, 1)
    state.seek_geom = nil
    local thumb_req
    if dur and dur > 0 then
        local cache = props.cache
        if type(cache) == "table" and type(cache["seekable-ranges"]) == "table" then
            for _, rg in ipairs(cache["seekable-ranges"]) do
                local a = clamp((rg.start or 0) / dur, 0, 1)
                local b = clamp((rg["end"] or 0) / dur, 0, 1)
                if b > a then rrect(sx1 + sw * a, r2 - th / 2, sw * (b - a), th, th / 2, C.buffered, 1) end
            end
        end
        local f = clamp(pos / dur, 0, 1)
        if f > 0 then rrect(sx1, r2 - th / 2, sw * f, th, th / 2, C.played, 1) end
        for _, ch in ipairs(props.chapters or {}) do
            if ch.time and ch.time > 0 and ch.time < dur then
                rrect(sx1 + sw * ch.time / dur - s, r2 - th / 2, 2 * s, th, 0, C.bar, 1)
            end
        end
        circle(sx1 + sw * f, r2, D.knob * s / 2, C.knob, 1)
        hit("seekbar", sx1 - 6 * s, r2 - D.seek_hit * s / 2, sx2 + 6 * s, r2 + D.seek_hit * s / 2)
        state.seek_geom = { x1 = sx1, x2 = sx2 }

        -- 悬停：时间气泡 + 缩略图（thumbfast）
        if (hv == "seekbar" or state.dragging == "seek") and not state.popup then
            local hf = clamp((state.mx - sx1) / sw, 0, 1)
            local ht = hf * dur
            local txt = fmt_time(ht, hours)
            local chn = chapter_at(ht)
            if chn then txt = txt .. " · " .. chn end
            local hx = sx1 + sw * hf
            local top = bubble(hx, by - D.pop_gap * s, txt)
            if not thumbfast.disabled and thumbfast.width > 0 then
                local f = state.thumb_frame
                local aw, ah = f and f.width or thumbfast.width, f and f.height or thumbfast.height
                local k = math.min(D.thumb_w * s / aw, D.thumb_h * s / ah)
                local dw, dh = math.floor(aw * k + 0.5), math.floor(ah * k + 0.5)
                local tx = math.floor(clamp(hx - dw / 2, 8 * s, w - 8 * s - dw) + 0.5)
                local ty = math.floor(top - D.thumb_gap * s - dh + 0.5)
                if f then rrect(tx - bord, ty - bord, dw + 2 * bord, dh + 2 * bord, 2 * bord, C.white, 0.14) end
                thumb_req = { time = ht, x = tx, y = ty, dw = dw, dh = dh }
            end
        end
    end
    update_thumb(thumb_req)

    -- 弹出面板
    if state.popup then
        local p = state.popup
        local rows = popup_rows()
        local pad, rowh, headh = D.pop_pad * s, D.pop_row * s, D.pop_head * s
        local fs, sfs2 = D.pop_fs * s, D.pop_small_fs * s
        local pw
        if p == "speed" then
            pw = 150 * s
        elseif p == "list" then
            pw = 320 * s
        else
            pw = 260 * s
            for _, r in ipairs(rows) do
                local need = 2 * pad + 16 * s + 24 * s + text_width(r.label, fs, true)
                if r.detail and r.detail ~= "" then need = need + 16 * s + text_width(r.detail, sfs2, true) end
                pw = math.max(pw, need)
            end
            pw = math.min(pw, 460 * s)
        end

        -- 面板高度受窗口高度限制，放不下时减少可见行数
        local extra = p == "sub" and (13 * s + rowh) or 0
        local limit_top = pill_y + pill_h + 8 * s
        local py2 = by - D.pop_gap * s
        local fit = math.floor((py2 - limit_top - 2 * pad - headh - extra) / rowh)
        local nvis = #rows
        if p == "list" then nvis = math.min(nvis, opts.playlist_rows) end
        nvis = math.max(1, math.min(nvis, fit))
        local scroll = 0
        if p == "list" then
            local maxs = math.max(0, #rows - nvis)
            if state.list_scroll == nil then
                local cur = 1
                for i, r in ipairs(rows) do if r.current then cur = i end end
                state.list_scroll = cur - math.floor(nvis / 2) - 1
            end
            state.list_scroll = clamp(state.list_scroll, 0, maxs)
            scroll = state.list_scroll
        end
        local ph = 2 * pad + headh + nvis * rowh + extra
        local px2 = bx + bw
        local px1 = px2 - pw
        local py1 = py2 - ph
        panel(px1, py1, pw, ph, D.pop_r * s, C.pop, 0.95, 0.10)
        hit("pop_bg", px1, py1, px2, py2, { pop = true })
        rects.pop = { px1, py1, px2, py2 }

        -- 标题行
        local hy = py1 + pad + headh / 2
        local hx = px1 + pad + 8 * s
        local heads = { speed = "播放速度", audio = "音轨", sub = "字幕", list = "播放列表" }
        label(hx, hy, 4, heads[p], sfs2, C.white, 0.55)
        if p == "list" then
            local cnt = string.format("%d / %d", (props.playlist_pos or -1) + 1, #(props.playlist or {}))
            label(hx + text_width(heads[p], sfs2, true) + 8 * s, hy, 4, cnt, sfs2, C.white, 0.55)
            local nb = 24 * s
            local nx = px2 - pad - 4 * s - nb / 2
            for _, b in ipairs({ { "pop_next", nx, G.next }, { "pop_prev", nx - nb - 2 * s, G.prev } }) do
                if hv == b[1] then rrect(b[2] - nb / 2, hy - nb / 2, nb, nb, D.btn_r * s, C.white, 0.12) end
                icon(b[2], hy, b[3], 12 * s, C.text, 1)
                hit(b[1], b[2] - nb / 2, hy - nb / 2, b[2] + nb / 2, hy + nb / 2, { pop = true })
            end
        end

        -- 选项
        local rx1, rx2 = px1 + pad, px2 - pad
        for i = 1, nvis do
            local r = rows[i + scroll]
            local ry = py1 + pad + headh + (i - 1) * rowh
            local cy = ry + rowh / 2
            local id = "pop_row_" .. (i + scroll)
            if r.current then
                rrect(rx1, ry, rx2 - rx1, rowh, D.row_r * s, C.lilac, 0.10)
            elseif hv == id and not r.disabled then
                rrect(rx1, ry, rx2 - rx1, rowh, D.row_r * s, C.white, 0.10)
            end
            local col = r.current and C.lilac or C.text
            local tx = rx1 + 8 * s
            if p == "list" then
                if r.current then
                    icon(tx + 9 * s, cy, G.play, 12 * s, C.lilac, 1)
                else
                    label(tx + 9 * s, cy, 5, tostring(r.index), sfs2, C.white, 0.5)
                end
                tx = tx + 18 * s + 8 * s
            else
                if r.selected then icon(tx + 8 * s, cy, G.check, D.check * s, C.lilac, 1) end
                tx = tx + 16 * s + 8 * s
            end
            local maxw = rx2 - 8 * s - tx
            if r.detail and r.detail ~= "" then
                local dw = math.min(text_width(r.detail, sfs2, true), maxw * 0.5)
                label(rx2 - 8 * s, cy, 6, truncate(r.detail, sfs2, dw), sfs2, C.white, 0.5)
                maxw = maxw - dw - 16 * s
            end
            label(tx, cy, 4, truncate(r.label, fs, maxw), fs, r.disabled and C.white or col, r.disabled and 0.5 or 1)
            if not r.disabled then hit(id, rx1, ry, rx2, ry + rowh, { pop = true, row = r }) end
        end

        -- 字幕延迟
        if p == "sub" then
            local dy = py1 + pad + headh + nvis * rowh + 6 * s
            rrect(rx1 + 4 * s, dy, rx2 - rx1 - 8 * s, math.max(1, s), 0, C.white, 0.10)
            local ry = dy + 7 * s
            local cy = ry + rowh / 2
            label(rx1 + 8 * s, cy, 4, "字幕延迟", fs, C.white, 0.7)
            local nb = 24 * s
            local plus_x = rx2 - 8 * s - nb / 2
            local val_x = plus_x - nb / 2 - 26 * s
            local minus_x = val_x - 26 * s - nb / 2
            label(val_x, cy, 5, string.format("%.1fs", props.sub_delay or 0), fs, C.text, 1)
            for _, b in ipairs({ { "pop_delay_minus", minus_x, G.minus }, { "pop_delay_plus", plus_x, G.plus } }) do
                if hv == b[1] then rrect(b[2] - nb / 2, cy - nb / 2, nb, nb, D.btn_r * s, C.white, 0.12) end
                icon(b[2], cy, b[3], 12 * s, C.text, 1)
                hit(b[1], b[2] - nb / 2, cy - nb / 2, b[2] + nb / 2, cy + nb / 2, { pop = true })
            end
        end
    end

    state.hits = hits
    ov.res_x, ov.res_y = w, h
    ov.data = table.concat(out, "\n")
    ov:update()
    update_sections(rects)
    update_margins(state.fade_target == 1, s)
end

local function request_render(now)
    if state.fade <= 0 and state.fade_target == 0 then return end
    if now then
        render()
        return
    end
    if render_pending then return end
    render_pending = true
    mp.add_timeout(1 / 30, function()
        if render_pending then render() end
    end)
end

------------------------------------------------------------------------
-- 显示 / 隐藏
------------------------------------------------------------------------

local fade_timer
fade_timer = mp.add_periodic_timer(1 / 60, function()
    local now = mp.get_time()
    local step = (now - state.fade_last) * 1000 / opts.fade_duration
    state.fade_last = now
    if state.fade < state.fade_target then
        state.fade = math.min(state.fade_target, state.fade + step)
    else
        state.fade = math.max(state.fade_target, state.fade - step)
    end
    if state.fade == state.fade_target then fade_timer:kill() end
    render()
end)
fade_timer:kill()

local function set_fade(target)
    state.fade_target = target
    state.fade_last = mp.get_time()
    if opts.fade_duration <= 0 then
        state.fade = target
    elseif not fade_timer:is_enabled() then
        fade_timer:resume()
    end
    render()
end

local function hit_test(x, y)
    for i = #state.hits, 1, -1 do
        local hb = state.hits[i]
        if x >= hb.x1 and x < hb.x2 and y >= hb.y1 and y < hb.y2 then return hb end
    end
    return nil
end

local hide_timer

local function arm_hide()
    hide_timer:kill()
    hide_timer:resume()
end

local function show()
    if state.fade_target ~= 1 then set_fade(1) end
    arm_hide()
end

local function hide()
    state.popup = nil
    state.hover = nil
    hide_timer:kill()
    set_fade(0)
end

-- 鼠标停在悬浮元素上、按住或拖动时不隐藏
hide_timer = mp.add_timeout(opts.hide_timeout / 1000, function()
    local over = state.mouse_in and hit_test(state.mx, state.my) ~= nil
    if state.dragging or state.pressed or over then
        arm_hide()
    else
        hide()
    end
end)
hide_timer:kill()

------------------------------------------------------------------------
-- 交互
------------------------------------------------------------------------

local function fresh_mouse()
    local m = mp.get_property_native("mouse-pos")
    if m then state.mx, state.my, state.mouse_in = m.x, m.y, m.hover end
end

local function seek_to_mouse(exact)
    local g, dur = state.seek_geom, props.duration
    if not g or not dur then return end
    local f = clamp((state.mx - g.x1) / (g.x2 - g.x1), 0, 1)
    mp.commandv("seek", tostring(f * 100), exact and "absolute-percent+exact" or "absolute-percent+keyframes")
end

local function bubble_volume()
    state.vol_bubble_until = mp.get_time() + 0.9
    mp.add_timeout(0.95, request_render)
end

local function volume_to_mouse()
    local g = state.vol_geom
    local v = clamp((state.mx - g.x1) / g.w, 0, 1) * 100
    mp.set_property_number("volume", math.floor(v + 0.5))
    bubble_volume()
end

local function toggle_maximize()
    if props.fullscreen then
        mp.set_property_native("fullscreen", false)
    else
        mp.commandv("cycle", "window-maximized")
    end
end

local function activate(hb)
    local id = hb.id
    if PANELS[id] then
        if state.popup == id then
            state.popup = nil
        else
            state.popup = id
            state.list_scroll = nil
        end
    elseif id == "play" then
        mp.commandv("cycle", "pause")
    elseif id == "seek_back" then
        mp.commandv("seek", tostring(-opts.seek_back))
    elseif id == "seek_fwd" then
        mp.commandv("seek", tostring(opts.seek_forward))
    elseif id == "vol_icon" then
        mp.commandv("cycle", "mute")
    elseif id == "fs" then
        mp.commandv("cycle", "fullscreen")
    elseif id == "time_right" then
        state.show_remaining = not state.show_remaining
    elseif id == "wc_min" then
        mp.set_property_native("window-minimized", true)
    elseif id == "wc_max" then
        toggle_maximize()
    elseif id == "wc_close" then
        mp.commandv("quit")
    elseif id == "pop_prev" then
        mp.commandv("playlist-prev")
    elseif id == "pop_next" then
        mp.commandv("playlist-next")
    elseif id == "pop_delay_minus" then
        mp.commandv("add", "sub-delay", "-0.1")
    elseif id == "pop_delay_plus" then
        mp.commandv("add", "sub-delay", "0.1")
    elseif hb.data and hb.data.row then
        local r = hb.data.row
        if r.kind == "speed" then
            mp.set_property_number("speed", r.value)
        elseif r.kind == "aid" then
            mp.set_property_number("aid", r.value)
        elseif r.kind == "sid" then
            mp.set_property("sid", tostring(r.value))
        elseif r.kind == "pl" then
            mp.set_property_number("playlist-pos", r.value)
        end
    end
end

local function on_left(ev)
    fresh_mouse()
    local hb = hit_test(state.mx, state.my)
    if ev == "down" then
        state.pressed = nil
        if not hb then
            -- 面板打开时点画面空白处：只关面板，不暂停
            if state.popup then
                state.popup = nil
                request_render(true)
            end
            return
        end
        local in_pop = hb.data and hb.data.pop
        if state.popup and not in_pop and not PANELS[hb.id] then state.popup = nil end
        if hb.id == "title" then
            mp.commandv("begin-vo-dragging")
            request_render(true)
            return
        end
        state.pressed = hb.id
        if hb.id == "seekbar" then
            state.dragging = "seek"
            seek_to_mouse(false)
        elseif hb.id == "vol_slider" then
            state.dragging = "vol"
            volume_to_mouse()
        end
        request_render(true)
    else
        if state.dragging == "seek" then seek_to_mouse(true) end
        state.dragging = nil
        if hb and state.pressed and hb.id == state.pressed then activate(hb) end
        state.pressed = nil
        show()
        request_render(true)
    end
end

local function on_dbl()
    fresh_mouse()
    local hb = hit_test(state.mx, state.my)
    if hb and hb.id == "title" then toggle_maximize() end
end

local function on_wheel(dir)
    fresh_mouse()
    local hb = hit_test(state.mx, state.my)
    if not hb then return end
    if hb.id == "vol_icon" or hb.id == "vol_slider" then
        mp.commandv("add", "volume", tostring(dir * opts.volume_step))
        bubble_volume()
        show()
        request_render(true)
    elseif state.popup == "list" and hb.data and hb.data.pop then
        state.list_scroll = (state.list_scroll or 0) - dir
        show()
        request_render(true)
    end
end

-- { 按键, 单次按下（mouse 命令产生的 press 事件）, 按下, 松开 }
local left_click = {
    { "mbtn_left", function() on_left("down"); on_left("up") end,
        function() on_left("down") end, function() on_left("up") end },
    { "mbtn_left_dbl", on_dbl },
}
local wheel = {
    { "wheel_up", function() on_wheel(1) end },
    { "wheel_down", function() on_wheel(-1) end },
}

mp.set_key_bindings(left_click, "lilac-modal", "force")
mp.set_key_bindings(left_click, "lilac-title", "force")
mp.set_key_bindings(left_click, "lilac-wc", "force")
mp.set_key_bindings(left_click, "lilac-bar", "force")
mp.set_key_bindings(wheel, "lilac-vol", "force")
mp.set_key_bindings({ left_click[1], left_click[2], wheel[1], wheel[2] }, "lilac-pop", "force")

mp.observe_property("mouse-pos", "native", function(_, m)
    if not m then return end
    local moved = m.x ~= state.mx or m.y ~= state.my
    state.mx, state.my, state.mouse_in = m.x, m.y, m.hover
    if state.dragging == "seek" then
        seek_to_mouse(false)
    elseif state.dragging == "vol" then
        volume_to_mouse()
    end
    if m.hover and moved then
        show()
    elseif not m.hover and state.fade_target == 1 then
        arm_hide()
    end
    local hb = m.hover and hit_test(m.x, m.y) or nil
    local id = hb and hb.id or nil
    if id ~= state.hover or id == "seekbar" or state.dragging then
        state.hover = id
        request_render()
    end
end)

------------------------------------------------------------------------
-- 属性监听
------------------------------------------------------------------------

local function observe(name, key, kind)
    mp.observe_property(name, kind, function(_, v)
        props[key] = v
        request_render()
    end)
end

observe("pause", "pause", "bool")
observe("time-pos", "time_pos", "number")
observe("duration", "duration", "number")
observe("volume", "volume", "number")
observe("mute", "mute", "bool")
observe("speed", "speed", "number")
observe("aid", "aid", "native")
observe("sid", "sid", "native")
observe("sub-delay", "sub_delay", "number")
observe("track-list", "tracks", "native")
observe("playlist", "playlist", "native")
observe("playlist-pos", "playlist_pos", "number")
observe("chapter-list", "chapters", "native")
observe("demuxer-cache-state", "cache", "native")
observe("media-title", "title", "string")
observe("fullscreen", "fullscreen", "bool")
observe("window-maximized", "maximized", "bool")
observe("sub-align-y", "sub_align", "string")
observe("osd-align-y", "osd_align", "string")

mp.observe_property("osd-dimensions", "native", function(_, d)
    if d then state.osd_w, state.osd_h = d.w or 0, d.h or 0 end
    request_render()
end)

mp.register_event("file-loaded", function() state.list_scroll = nil end)

------------------------------------------------------------------------
-- 脚本消息（在 input.conf 里绑定）
------------------------------------------------------------------------

-- 键盘操作后显示控制条代替原生 OSD，配合 input.conf 里的 no-osd 前缀使用：
--   UP no-osd add volume 5; script-message-to lilac_osc flash volume
--   LEFT no-osd seek -3; script-message-to lilac_osc flash
mp.register_script_message("flash", function(what)
    if what == "volume" then bubble_volume() end
    show()
    request_render(true)
end)

-- 直接打开某个面板，例如：p script-message-to lilac_osc open-panel list
mp.register_script_message("open-panel", function(name)
    if not PANELS[name] then
        msg.warn("open-panel 只接受 speed、audio、sub、list")
        return
    end
    show()
    state.popup = name
    state.list_scroll = nil
    request_render(true)
end)

mp.register_script_message("thumbfast-info", function(json)
    local data = utils.parse_json(json)
    if type(data) == "table" and data.width and data.height then
        thumbfast = data
        request_render()
    end
end)

-- 渲染模式下 thumbfast 每生成一张新缩略图就发一次
mp.register_script_message("thumbfast-render", function(json)
    local data = utils.parse_json(json)
    if type(data) == "table" and data.width and data.thumbnail and state.thumb_on then
        state.thumb_frame = data
        state.thumb_seq = state.thumb_seq + 1
        request_render(true)
    end
end)
