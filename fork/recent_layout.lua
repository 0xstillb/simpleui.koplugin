-- Scale-safe layout math for the Recent Books module.

local M = {}

function M.fontSize(base_size, module_scale, label_scale)
    return math.max(8, math.floor(base_size * (module_scale or 1) * (label_scale or 1)))
end

function M.labelHeight(base_height, measured_height)
    return math.max(1, tonumber(base_height) or 0, tonumber(measured_height) or 0)
end

-- Reserve a maximum of five slots while reducing the slot count when scaled
-- covers no longer fit. This prevents negative HorizontalSpan widths.
function M.slotGeometry(inner_width, cell_width, available, min_gap)
    inner_width = math.max(1, math.floor(tonumber(inner_width) or 1))
    cell_width = math.max(1, math.floor(tonumber(cell_width) or 1))
    available = math.max(0, math.floor(tonumber(available) or 0))
    min_gap = math.max(0, math.floor(tonumber(min_gap) or 0))

    local max_fit = math.floor((inner_width + min_gap) / (cell_width + min_gap))
    local slot_count = math.max(1, math.min(5, max_fit))
    local visible_count = math.min(available, slot_count)
    local gap = 0
    if slot_count > 1 then
        gap = math.max(0, math.floor((inner_width - slot_count * cell_width) / (slot_count - 1)))
    end
    return visible_count, gap, slot_count
end

function M.contentHeight(dims, options)
    options = options or {}
    if options.overlay then
        return dims.RECENT_H + math.floor(dims.RECENT_W * 0.28)
    end

    local height = dims.RECENT_H
    if options.progress then
        height = height + dims.RB_GAP1 + dims.RB_BAR_H
        if options.text then height = height + dims.RB_GAP2 end
    end
    if options.text then
        if not options.progress then height = height + dims.RB_GAP1 end
        height = height + M.labelHeight(dims.RB_LABEL_H, options.label_height)
    end
    return height
end

return M
