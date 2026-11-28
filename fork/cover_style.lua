-- Rounded-cover and e-ink friendly shadow helpers kept outside upstream modules.

local Blitbuffer     = require("ffi/blitbuffer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom           = require("ui/geometry")
local OverlapGroup   = require("ui/widget/overlapgroup")
local Screen         = require("device").screen
local SUISettings    = require("infra/sui_store")
local VerticalSpan   = require("ui/widget/verticalspan")

local M = {}

M.RADIUS        = Screen:scaleBySize(7)
M.SHADOW_OFFSET = math.max(1, Screen:scaleBySize(5))
M.SHADOW_COLOR  = Blitbuffer.gray(0x88)

local function _maskCorners(bb, x, y, w, h, radius, bg, bottom_right_bg)
    if not radius or radius <= 0 or w <= 0 or h <= 0 then return end
    bg = bg or Blitbuffer.COLOR_WHITE
    bottom_right_bg = bottom_right_bg or bg

    local r = math.min(radius, math.floor(w / 2), math.floor(h / 2))
    local r2 = r * r
    for row = 0, r - 1 do
        local dy = r - row - 0.5
        local run = math.floor(r - math.sqrt(math.max(0, r2 - dy * dy)))
        if run > 0 then
            bb:paintRect(x,           y + row,         run, 1, bg)
            bb:paintRect(x + w - run, y + row,         run, 1, bg)
            bb:paintRect(x,           y + h - 1 - row, run, 1, bg)
            bb:paintRect(x + w - run, y + h - 1 - row, run, 1, bottom_right_bg)
        end
    end
end

local function _paintShadow(bb, x, y, w, h)
    local off = M.SHADOW_OFFSET
    if off <= 0 or w <= 0 or h <= 0 then return end
    local r, color = M.RADIUS, M.SHADOW_COLOR
    local r2 = r * r
    local right, bottom = x + w, y + h

    for row = 0, math.min(r - 1, h - 1) do
        local dy = r - row - 0.5
        local sw = math.max(0, off - r + math.floor(math.sqrt(math.max(0, r2 - dy * dy))))
        if sw > 0 then bb:paintRect(right, y + off + row, sw, 1, color) end
    end
    if h > 2 * r then bb:paintRect(right, y + off + r, off, h - 2 * r, color) end
    for row = math.max(r, h - r), h - 1 do
        local dy = row - (h - r) + 0.5
        local sw = math.max(0, off - r + math.floor(math.sqrt(math.max(0, r2 - dy * dy))))
        if sw > 0 then bb:paintRect(right, y + off + row, sw, 1, color) end
    end

    for col = 0, math.min(r - 1, w - 1) do
        local dx = r - col - 0.5
        local sh = math.max(0, off - r + math.floor(math.sqrt(math.max(0, r2 - dx * dx))))
        if sh > 0 then bb:paintRect(x + off + col, bottom, 1, sh, color) end
    end
    if w > 2 * r then bb:paintRect(x + off + r, bottom, w - 2 * r, off, color) end
    for col = math.max(r, w - r), w - 1 do
        local dx = col - (w - r) + 0.5
        local sh = math.max(0, off - r + math.floor(math.sqrt(math.max(0, r2 - dx * dx))))
        if sh > 0 then bb:paintRect(x + off + col, bottom, 1, sh, color) end
    end
end

function M.addCornerMask(widget, bottom_right_bg)
    if not widget or widget._simpleui_fork_corner_masked then return widget end
    widget._simpleui_fork_corner_masked = true
    local original = widget.paintTo
    function widget:paintTo(bb, x, y)
        original(self, bb, x, y)
        local size = self:getSize()
        _maskCorners(
            bb, math.floor(x), math.floor(y), size.w, size.h,
            M.RADIUS + (self.bordersize or 0),
            Blitbuffer.COLOR_WHITE, bottom_right_bg
        )
    end
    return widget
end

-- Decorates an already-sized cover frame. The caller reserves SHADOW_OFFSET
-- pixels from its requested width and height before constructing the frame.
function M.decorate(frame, cover_w, cover_h)
    if not frame then return nil end
    frame.radius = frame.radius or M.RADIUS
    M.addCornerMask(frame, M.SHADOW_COLOR)

    local shadow = FrameContainer:new{
        width      = cover_w,
        height     = cover_h,
        bordersize = 0,
        radius     = M.RADIUS,
        padding    = 0,
        margin     = 0,
        background = M.SHADOW_COLOR,
        VerticalSpan:new{ width = 0 },
    }
    shadow.overlap_offset = { M.SHADOW_OFFSET, M.SHADOW_OFFSET }
    return OverlapGroup:new{
        dimen = Geom:new{
            w = cover_w + M.SHADOW_OFFSET,
            h = cover_h + M.SHADOW_OFFSET,
        },
        shadow,
        frame,
    }
end

local function _getMosaicMenuItem()
    local ok_mm, MosaicMenu = pcall(require, "mosaicmenu")
    local ok_up, userpatch = pcall(require, "userpatch")
    if not (ok_mm and MosaicMenu and ok_up and userpatch) then return nil end
    return userpatch.getUpValue(MosaicMenu._updateItemsBuildUI, "MosaicMenuItem")
end

function M.installMosaicPatch()
    if not SUISettings:nilOrTrue("simpleui_fork_cover_style") then return end
    local MosaicMenuItem = _getMosaicMenuItem()
    if not MosaicMenuItem or MosaicMenuItem._simpleui_fork_cover_patched then return end

    local original = MosaicMenuItem.paintTo
    MosaicMenuItem._simpleui_fork_cover_orig_paintTo = original
    MosaicMenuItem._simpleui_fork_cover_patched = true
    function MosaicMenuItem:paintTo(bb, x, y)
        original(self, bb, x, y)
        if self.file_deleted then return end
        if self.is_directory and not self._foldercover_processed then return end

        local target = self._cover_frame
            or (self[1] and self[1][1] and self[1][1][1])
        if not target or not target.dimen then return end

        local w, h = target.dimen.w, target.dimen.h
        local px, py
        if target.dimen.x and target.dimen.x ~= 0 then
            px, py = target.dimen.x, target.dimen.y
        else
            px = math.floor(x + (self.width - w) / 2 + 0.5)
            py = math.floor(y + (self.height - h) / 2 + 0.5)
        end
        _paintShadow(bb, px, py, w, h)
        _maskCorners(
            bb, px, py, w, h, M.RADIUS + (target.bordersize or 0),
            Blitbuffer.COLOR_WHITE, M.SHADOW_COLOR
        )
    end
end

function M.uninstallMosaicPatch()
    local MosaicMenuItem = _getMosaicMenuItem()
    if not MosaicMenuItem or not MosaicMenuItem._simpleui_fork_cover_patched then return end
    MosaicMenuItem.paintTo = MosaicMenuItem._simpleui_fork_cover_orig_paintTo
    MosaicMenuItem._simpleui_fork_cover_orig_paintTo = nil
    MosaicMenuItem._simpleui_fork_cover_patched = nil
end

return M
