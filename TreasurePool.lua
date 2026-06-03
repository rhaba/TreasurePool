--[[Copyright © 2019, Kenshi
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of TreasurePool nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL KENSHI BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.]]

_addon.name = 'TreasurePool'
_addon.author = 'Kenshi'
_addon.version = '2.0'

require('luau')
texts  = require('texts')
images = require('images')
packets = require('packets')

-- Config

defaults = {}
defaults.display = {}
defaults.display.pos = {}
defaults.display.pos.x = 400
defaults.display.pos.y = 200

settings = config.load(defaults)

-- =====================================================================
-- GSUI-style windowed panel
-- =====================================================================

local BORDER      = 3
local TITLE_BAR_H = 24
local PAD         = 6
local LINE_H      = 15
local CHAR_W      = 8

local panel         = {}
local panel_offsets = {}
local panel_n_lines = 0
local panel_w       = 240
local panel_visible = false
local panel_x       = settings.display.pos.x
local panel_y       = settings.display.pos.y
local cur_content   = ''

local drag_active      = false
local drag_ox, drag_oy = 0, 0

local function make_bg(x, y, w, h, alpha, r, g, b)
    return images.new({
        color = {alpha=alpha or 180, red=r or 15, green=g or 15, blue=b or 35},
        pos   = {x=x, y=y},
        size  = {width=w, height=h},
        draggable = false,
    })
end

local function make_text(str, x, y, size, r, g, b, bold)
    local t = texts.new({
        text  = {size=size or 10, font='Consolas',
                 alpha=255, red=r or 255, green=g or 255, blue=b or 255,
                 stroke={width=1, alpha=180, red=0, green=0, blue=0}},
        bg    = {alpha=0},
        pos   = {x=x, y=y},
        flags = {draggable=false, bold=bold or false},
    })
    t:text(str)
    return t
end

local function panel_destroy()
    for k, v in pairs(panel) do
        pcall(function() v:hide() end)
        pcall(function() v:destroy() end)
        panel[k] = nil
    end
end

local function panel_build()
    panel_destroy()
    panel_offsets = {}

    local inner_w = panel_w - BORDER * 2
    local cont_h  = PAD + panel_n_lines * LINE_H + PAD + 5
    local total_h = BORDER + TITLE_BAR_H + cont_h + BORDER
    local cont_oy = BORDER + TITLE_BAR_H

    local function add_bg(key, ox, oy, w, h, alpha, r, g, b)
        panel[key] = make_bg(panel_x+ox, panel_y+oy, w, h, alpha, r, g, b)
        panel_offsets[key] = {ox, oy}
    end
    local function add_text(key, str, ox, oy, size, r, g, b, bold)
        panel[key] = make_text(str, panel_x+ox, panel_y+oy, size, r, g, b, bold)
        panel_offsets[key] = {ox, oy}
    end

    local bc = {a=220, r=70, g=130, b=200}
    add_bg('b_top',      0,              0,              panel_w, BORDER,       bc.a, bc.r, bc.g, bc.b)
    add_bg('b_bot',      0,              total_h-BORDER, panel_w, BORDER,       bc.a, bc.r, bc.g, bc.b)
    add_bg('b_left',     0,              0,              BORDER,  total_h,      bc.a, bc.r, bc.g, bc.b)
    add_bg('b_right',    panel_w-BORDER, 0,              BORDER,  total_h,      bc.a, bc.r, bc.g, bc.b)
    add_bg('title_bg',   BORDER,         BORDER,         inner_w, TITLE_BAR_H, 240, 30, 60, 120)
    add_text('title_text', 'Treasure Pool', BORDER+8, BORDER+6,  11, 200, 200, 230, true)
    add_bg('cont_bg',    BORDER,         cont_oy,        inner_w, cont_h,      210, 12, 12, 32)
    add_text('content',  '',             BORDER+PAD,     cont_oy+PAD, 10, 220, 220, 240)

    for _, v in pairs(panel) do
        if panel_visible then v:show() else v:hide() end
    end
end

local function panel_reposition()
    for k, v in pairs(panel) do
        local off = panel_offsets[k]
        if off then pcall(function() v:pos(panel_x+off[1], panel_y+off[2]) end) end
    end
end

local function panel_show()
    panel_visible = true
    for _, v in pairs(panel) do pcall(function() v:show() end) end
end

local function panel_hide()
    panel_visible = false
    for _, v in pairs(panel) do pcall(function() v:hide() end) end
end

local function count_lines(str)
    if not str or str == '' then return 0 end
    local n = 1
    for _ in str:gmatch('\n') do n = n + 1 end
    return n
end

local function longest_line(str)
    local max = 0
    for line in (str..'\n'):gmatch('([^\n]*)\n') do
        if #line > max then max = #line end
    end
    return max
end

local function set_content(str)
    cur_content = str or ''
    local stripped = cur_content:gsub('\\cs%b()', ''):gsub('\\cr', '')
    local n     = math.max(count_lines(stripped), 1)
    local new_w = math.max(160, BORDER*2 + PAD*2 + longest_line(stripped) * CHAR_W + 15)
    if n ~= panel_n_lines or new_w ~= panel_w then
        panel_n_lines = n
        panel_w       = new_w
        panel_build()
    end
    if panel.content then panel.content:text(cur_content) end
end

local function in_title_bar(mx, my)
    local tb_x = panel_x + BORDER
    local tb_y = panel_y + BORDER
    return mx >= tb_x and mx <= tb_x+(panel_w-BORDER*2) and my >= tb_y and my <= tb_y+TITLE_BAR_H
end

windower.register_event('mouse input', function(type, x, y, delta, blocked)
    if blocked then return end
    if type == 1 and panel_visible and in_title_bar(x, y) then
        drag_active, drag_ox, drag_oy = true, x-panel_x, y-panel_y
        return true
    elseif type == 0 and drag_active then
        panel_x, panel_y = x-drag_ox, y-drag_oy
        panel_reposition()
        return true
    elseif type == 2 and drag_active then
        drag_active = false
        settings.display.pos.x = panel_x
        settings.display.pos.y = panel_y
        config.save(settings)
        return true
    end
end)

-- =====================================================================
-- Treasure pool logic (unchanged from original)
-- =====================================================================

local items = T{}

windower.register_event('load', function()
    local treasure = windower.ffxi.get_items().treasure
    for i = 0, 9 do
        if treasure[i] and treasure[i].item_id then
            local item = res.items[treasure[i].item_id] and res.items[treasure[i].item_id].en or treasure[i].item_id
            local pos = treasure[i].timestamp + i
            table.insert(items, {position = pos, index = i, name = item, timestamp = treasure[i].timestamp,
                temp = treasure[i].timestamp + 300, lotter = nil, lot = nil})
        end
    end
    table.sort(items, function(a,b) return a and b and a.position < b.position end)
end)

windower.register_event('incoming chunk', function(id, data)
    if id == 0x0D2 then
        local packet = packets.parse('incoming', data)
        -- Ignore gil drop
        if packet.Item == 0xFFFF then
            return
        end
        -- Double packet and leaving pt fix
        for key, value in pairs(items) do
            if value and value.index == packet.Index then
                if value.timestamp == packet.Timestamp then
                    return
                else
                    table.remove(items, key)
                end
            end
        end
        -- Ignore item 0 packets
        if packet.Item == 0 then
            return
        end
        -- Create table
        local time_check = packet.Timestamp + 300
        local diff = os.difftime(time_check, os.time())
        local item = res.items[packet.Item] and res.items[packet.Item].en or packet.Item
        local pos = packet.Timestamp + packet.Index
        if diff <= 300 then
            table.insert(items, {position = pos, index = packet.Index, name = item, timestamp = packet.Timestamp,
                temp = packet.Timestamp + 300, lotter = nil, lot = nil})
        else
            table.insert(items, {position = pos, index = packet.Index, name = item, timestamp = packet.Timestamp,
                temp = os.time() + 300, lotter = nil, lot = nil})
        end
        -- Sort table
        table.sort(items, function(a,b) return a and b and a.position < b.position end)
    end
    if id == 0x0D3 then
        local packet = packets.parse('incoming', data)
        for key, value in pairs(items) do
            if value.index == packet.Index then
                if packet.Drop ~= 0 then
                    table.remove(items, key)
                    table.sort(items, function(a,b) return a and b and a.position < b.position end)
                else
                    value.lotter = packet['Highest Lotter Name']
                    value.lot = packet['Highest Lot']
                end
            end
        end
    end
    if id == 0xB then
        items = T{}
    end
end)

windower.register_event('prerender', function()
    if items:empty() then
        panel_hide()
        return
    end
    local current_string = ''
    for key, value in pairs(items) do
        if value and value.temp then
            local diff = os.difftime(value.temp, os.time())
            local timer = os.date('!%M:%S', diff)
            if diff >= 0 then
                current_string = current_string..(current_string ~= '' and '\n' or '')
                current_string = current_string..'['..key..'] '
                current_string = (
                    diff < 60 and
                    current_string..'\\cs(255,0,0)'..value.name..' -> '..timer
                    or diff > 180 and
                    current_string..'\\cs(0,255,0)'..value.name..' -> '..timer
                    or
                    current_string..'\\cs(255,128,0)'..value.name..' -> '..timer)..'\\cr'
                if value.lotter and value.lot and value.lot > 0 then
                    current_string = current_string..' | \\cs(0,255,255)'..value.lotter..': '..value.lot..'\\cr'
                end
            else
                table.remove(items, key)
            end
        end
    end
    if current_string ~= '' then
        set_content(current_string)
        panel_show()
    end
end)

windower.register_event('logout', function()
    items = T{}
    panel_hide()
end)
