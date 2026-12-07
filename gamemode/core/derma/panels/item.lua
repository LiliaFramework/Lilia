local PANEL = {}
local renderedIcons = {}
local function getItemValue(item, method, key, default)
    local accessor = item and item[method]
    if isfunction(accessor) then return accessor(item) end
    return item and item[key] or default
end

local function renderNewIcon(panel, itemTable)
    local model = itemTable.model or ""
    if itemTable.iconCam and (not renderedIcons[string.lower(model)] or itemTable.forceRender) then
        local iconCam = itemTable.iconCam
        iconCam = {
            cam_pos = iconCam.pos,
            cam_ang = iconCam.ang,
            cam_fov = iconCam.fov
        }

        renderedIcons[string.lower(model)] = true
        panel.Icon:RebuildSpawnIconEx(iconCam)
        itemTable.forceRender = nil
    end
end

local function drawIcon(mat, _, x, y)
    surface.SetDrawColor(color_white)
    if isstring(mat) then mat = Material(mat) end
    surface.SetMaterial(mat)
    surface.DrawTexturedRect(0, 0, x, y)
end

function PANEL:getItem()
    return self.itemTable
end

function PANEL:Init()
    self:Droppable("inv")
    self:SetSize(64, 64)
end

function PANEL:PaintBehind(w, h)
    surface.SetDrawColor(lia.color.theme.window_shadow or Color(0, 0, 0, 85))
    surface.DrawRect(2, 2, w - 4, h - 4)
end

function PANEL:ExtraPaint()
end

function PANEL:Paint(w, h)
    self:PaintBehind(w, h)
    self:ExtraPaint(w, h)
end

function PANEL:PaintOver(w, h)
    local itemTable = lia.item.instances[self.itemID]
    if itemTable and itemTable.paintOver then
        w, h = self:GetSize()
        itemTable.paintOver(self, itemTable, w, h)
    end

    hook.Run("ItemPaintOver", self, itemTable, w, h)
end

local function buildActionFunc(action, actionIndex, itemTable, sub, optionKey)
    return function()
        itemTable.player = LocalPlayer()
        local send = true
        if action.onClick then send = action.onClick(itemTable, sub and sub.data) end
        local snd = action.sound
        if snd then
            if istable(snd) then
                LocalPlayer():EmitSound(unpack(snd))
            elseif isstring(snd) then
                surface.PlaySound(snd)
            end
        end

        if send ~= false then
            lia.debug("[WW2RP EQUIP DEBUG] client sending", "action=", actionIndex, "itemID=", itemTable:getID(), "uniqueID=", itemTable.uniqueID, "equip=", itemTable:getData("equip", false))
            net.Start("liaInvAct")
            net.WriteString(actionIndex)
            net.WriteType(itemTable.id)
            net.WriteType(optionKey or sub and sub.data)
            net.SendToServer()
        end

        itemTable.player = nil
    end
end

function PANEL:openActionMenu()
    local itemTable = self.itemTable
    assert(itemTable, "Cannot open action menu for invalid item")
    itemTable.player = LocalPlayer()
    if lia.DevMode then lia.debug("[Item Menu]", itemTable.uniqueID, itemTable:getID(), "icon", "entityValid=", IsValid(itemTable.entity), "equip=", itemTable:getData("equip", false), "actions=", table.Count(itemTable.functions)) end
    local menu = lia.derma.dermaMenu()
    if hook.Run("OnCreateItemInteractionMenu", self, menu, itemTable) then
        if lia.DevMode then lia.debug("[Item Menu]", itemTable.uniqueID, itemTable:getID(), "blocked by OnCreateItemInteractionMenu") end
        if IsValid(menu) then menu:Remove() end
        return
    end

    for k, v in SortedPairs(itemTable.functions) do
        if not lia.item.canShowAction(itemTable, k, v, true) then continue end
        local isMulti = v.isMulti or (v.multiOptions and (istable(v.multiOptions) or isfunction(v.multiOptions)))
        if isMulti then
            local subMenu = menu:AddSubMenu(tostring(v.name or k), buildActionFunc(v, k, itemTable), v.icon or "icon16/brick.png")
            local options = v.multiOptions
            if isfunction(options) then options = options(itemTable, LocalPlayer()) end
            if not options then
                if lia.DevMode then lia.debug("[Item Action]", itemTable.uniqueID, itemTable:getID(), k, "missing multiOptions") end
                return
            end

            for optionKey, optionFunc in pairs(options) do
                if isfunction(optionFunc) then
                    local subOption = {
                        name = optionKey,
                        onRun = optionFunc
                    }

                    subMenu:AddOption(tostring(optionKey), buildActionFunc(v, k, itemTable, subOption, optionKey), "icon16/brick.png")
                elseif istable(optionFunc) then
                    if isfunction(optionFunc[2]) then
                        local canRun, reason = optionFunc[2](itemTable, LocalPlayer())
                        if not canRun then
                            if lia.DevMode then lia.debug("[Item Action]", itemTable.uniqueID, itemTable:getID(), k, optionKey, "blocked by sub-option predicate", tostring(reason)) end
                            continue
                        end
                    end

                    local subOption = {
                        name = optionFunc.name or optionKey,
                        onRun = optionFunc[1] or optionFunc.onRun,
                        icon = optionFunc.icon
                    }

                    subMenu:AddOption(tostring(subOption.name), buildActionFunc(v, k, itemTable, subOption, optionKey), subOption.icon or "icon16/brick.png")
                else
                    subMenu:AddOption(tostring(optionFunc.name or "Sub Option"), buildActionFunc(v, k, itemTable, optionFunc), optionFunc.icon or "icon16/brick.png")
                end
            end
        else
            menu:AddOption(tostring(v.name or k), buildActionFunc(v, k, itemTable), v.icon or "icon16/brick.png")
        end
    end

    menu:Open()
    itemTable.player = nil
end

function PANEL:setItemType(itemTypeOrID)
    local item = lia.item.list[itemTypeOrID]
    if isnumber(itemTypeOrID) then
        item = lia.item.instances[itemTypeOrID]
        self.itemID = itemTypeOrID
    else
        self.itemType = itemTypeOrID
    end

    assert(item, string.format("Invalid item type or ID %s", item and item.name or itemTypeOrID))
    self.liaToolTip = true
    self.itemTable = item
    self:SetModel(getItemValue(item, "getModel", "model", ""))
    local paintMat = hook.Run("PaintItem", item)
    local entity
    if self.Icon and self.Icon.GetEntity then
        entity = self.Icon:GetEntity()
    elseif self.GetEntity then
        entity = self:GetEntity()
    end

    if IsValid(entity) then
        local skin = getItemValue(item, "getSkin", "skin")
        if skin and isnumber(skin) then entity:SetSkin(skin) end
        local bodygroups = getItemValue(item, "getBodygroups", "bodygroups", {})
        if bodygroups and istable(bodygroups) then lia.util.applyBodygroups(entity, bodygroups) end
        if isstring(paintMat) and paintMat ~= "" then
            entity:SetMaterial(paintMat)
        elseif isstring(item.material) and item.material ~= "" then
            entity:SetMaterial(item.material)
        else
            entity:SetMaterial("")
        end

        if skin or (bodygroups and next(bodygroups)) then item.forceRender = true end
    end

    self:updateTooltip()
    local itemIcon = item.icon
    if itemIcon then
        self.Icon:SetVisible(false)
        self.ExtraPaint = function(pnl, w, h) drawIcon(itemIcon, pnl, w, h) end
    else
        renderNewIcon(self, item)
        if self.Icon and self.Icon.UpdateVisuals then
            self.Icon.ItemTable = item
            self.Icon:UpdateVisuals()
        end
    end
end

function PANEL:updateTooltip()
    local lines = {}
    local item = self.itemTable
    local name = getItemValue(item, "getName", "name", item and item.uniqueID or "Unknown item")
    local desc = getItemValue(item, "getDesc", "desc", "")
    lines[#lines + 1] = "<font=LiliaFont.16b>" .. tostring(name) .. "</font>"
    local rarity = isfunction(item and item.getData) and item:getData("rarity") or item and item.rarity
    if rarity and rarity ~= "" then
        local rarityText = rarity
        local rarityColors = lia.item and lia.item.rarities
        local rarityColor = rarityColors and rarityColors[rarity]
        if rarityColor then rarityText = Format("<color=%s, %s, %s>%s</color>", rarityColor.r, rarityColor.g, rarityColor.b, rarity) end
        lines[#lines + 1] = "<font=LiliaFont.16>" .. rarityText .. "</font>"
    end

    lines[#lines + 1] = "<font=LiliaFont.16>" .. tostring(desc) .. "</font>"
    self:SetTooltip(table.concat(lines, "\n"))
end

function PANEL:ItemDataChanged()
    self:updateTooltip()
    if self.Icon and self.Icon.UpdateVisuals then self.Icon:UpdateVisuals() end
end

vgui.Register("liaItemIcon", PANEL, "SpawnIcon")
