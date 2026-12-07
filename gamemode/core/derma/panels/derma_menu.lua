local PANEL = {}
function PANEL:Init()
    self.Items = {}
    self:SetSize(200, 0)
    self:DockPadding(6, 7, 6, 7)
    self:MakePopup()
    self:SetKeyboardInputEnabled(false)
    self:SetMouseInputEnabled(true)
    self:SetDrawOnTop(true)
    self:SetZPos(10000)
    self.MaxTextWidth = 0
    self.MaxIconWidth = 0
    self._openTime = CurTime()
    self.deleteSelf = true
    self.maxHeight = nil
    self._scrollPanel = nil
    self._usingScroll = false
    if RegisterDermaMenuForClose then RegisterDermaMenuForClose(self) end
    local function isMenuTreeHovered(menu)
        if not IsValid(menu) then return false end
        if menu:IsHovered() or menu:IsChildHovered() then return true end
        for _, item in ipairs(menu.Items or {}) do
            local submenu = IsValid(item) and item._submenu
            if IsValid(submenu) and item._submenu_open and isMenuTreeHovered(submenu) then return true end
        end
        return false
    end

    self.Think = function()
        if CurTime() - self._openTime < 0.1 then return end
        if (input.IsMouseDown(MOUSE_LEFT) or input.IsMouseDown(MOUSE_RIGHT)) and not self:IsChildHovered() then
            local anySubmenuHovered = isMenuTreeHovered(self)
            if not anySubmenuHovered then
                if self.deleteSelf ~= false then
                    self:Remove()
                else
                    self:Hide()
                end
            end
        end
    end

    self.OnKeyCodePressed = function(panel, keyCode)
        local focusedItem = nil
        local focusedIndex = 1
        for i, item in ipairs(panel.Items) do
            if IsValid(item) and item:IsHovered() then
                focusedItem = item
                focusedIndex = i
                break
            end
        end

        if keyCode == KEY_DOWN then
            local nextIndex = focusedIndex + 1
            if nextIndex > #panel.Items then nextIndex = 1 end
            for i = nextIndex, #panel.Items do
                local item = panel.Items[i]
                if IsValid(item) and item.SetHovered then
                    item:SetHovered(true)
                    if focusedItem then focusedItem:SetHovered(false) end
                    break
                end
            end
        elseif keyCode == KEY_UP then
            local prevIndex = focusedIndex - 1
            if prevIndex < 1 then prevIndex = #panel.Items end
            for i = prevIndex, 1, -1 do
                local item = panel.Items[i]
                if IsValid(item) and item.SetHovered then
                    item:SetHovered(true)
                    if focusedItem then focusedItem:SetHovered(false) end
                    break
                end
            end
        elseif keyCode == KEY_RIGHT and focusedItem and focusedItem._submenu then
            if not focusedItem._submenu_open then focusedItem:OpenSubMenu() end
        elseif keyCode == KEY_LEFT then
            if focusedItem and focusedItem._submenu and focusedItem._submenu_open then
                focusedItem:CloseSubMenu()
            else
                panel:Remove()
            end
        elseif keyCode == KEY_ENTER or keyCode == KEY_SPACE then
            if focusedItem then focusedItem:DoClick() end
        elseif keyCode == KEY_ESCAPE then
            panel:Remove()
        end
    end
end

function PANEL:SetQuickStyle(title)
    self.quickTitle = title
    self:DockPadding(8, 36, 8, 8)
    self:UpdateSize()
end

function PANEL:Paint(w, h)
    if self.quickTitle then
        draw.RoundedBox(6, 0, 0, w, h, Color(24, 27, 31, 248))
        surface.SetDrawColor(255, 255, 255, 24)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetDrawColor(ColorAlpha(lia.color.theme.theme, 200))
        surface.DrawRect(0, 10, 2, 16)
        draw.SimpleText(self.quickTitle, "LiliaFont.16", 14, 18, lia.color.theme.theme, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        surface.SetDrawColor(255, 255, 255, 22)
        surface.DrawRect(10, 32, w - 20, 1)
        return
    end

    local windowShadow = lia.color.theme and lia.color.theme.window_shadow or Color(18, 32, 32, 90)
    local backgroundPanel = lia.color.theme and lia.color.theme.background_panelpopup or Color(20, 28, 28)
    local accentColor = lia.color.theme.theme
    lia.derma.rect(0, 0, w, h):Rad(14):Color(windowShadow):Shape(lia.derma.SHAPE_IOS):Shadow(10, 16):Draw()
    lia.derma.rect(0, 0, w, h):Rad(14):Color(backgroundPanel):Shape(lia.derma.SHAPE_IOS):Draw()
    lia.derma.rect(0, 0, w, h):Rad(14):Color(ColorAlpha(Color(255, 255, 255), 18)):Outline(1):Draw()
    lia.derma.rect(0, 0, w, h):Rad(14):Color(ColorAlpha(accentColor, 65)):Outline(1):Draw()
    lia.derma.rect(10, 8, w - 20, 2):Rad(2):Color(ColorAlpha(accentColor, 120)):Draw()
end

function PANEL:AddOption(text, func, icon, optData)
    surface.SetFont("LiliaFont.18")
    local textW = select(1, surface.GetTextSize(text))
    local iconW = icon and 16 or 0
    self.MaxTextWidth = math.max(self.MaxTextWidth or 0, textW)
    self.MaxIconWidth = math.max(self.MaxIconWidth or 0, iconW)
    local parentPanel = self._usingScroll and self._scrollPanel or self
    local option = vgui.Create("DButton", parentPanel)
    option:SetText("")
    option:Dock(TOP)
    option:DockMargin(2, 2, 2, 0)
    option:SetTall(self.quickTitle and 30 or 26)
    option.sumTall = self.quickTitle and 32 or 28
    option.Icon = icon
    option.Text = text
    option._quickMenu = self.quickTitle and self or nil
    option.Func = func
    option.OnMousePressed = function(_, keyCode) if keyCode == MOUSE_LEFT then option:DoClick() end end
    option.IconWidth = icon and 16 or 0
    option._cachedIconMat = nil
    local function syncOptionImage(newIcon)
        if not newIcon then
            if IsValid(option.m_Image) then option.m_Image:Remove() end
            option.m_Image = nil
            return
        end

        if not IsValid(option.m_Image) then
            option.m_Image = vgui.Create("DImage", option)
            option.m_Image:SetMouseInputEnabled(false)
        end

        option.m_Image:SetImage(newIcon)
        option.m_Image:SizeToContents()
        option:InvalidateLayout(true)
    end

    function option:SetImage(newIcon)
        option.Icon = newIcon
        option._cachedIconMat = nil
        syncOptionImage(newIcon)
        local newIconWidth = newIcon and 16 or 0
        if IsValid(option:GetParent()) then
            local parent = option:GetParent()
            if parent.MaxIconWidth then
                parent.MaxIconWidth = math.max(parent.MaxIconWidth, newIconWidth)
                parent:UpdateSize()
            end
        end
    end

    function option:SetIcon(newIcon)
        return option:SetImage(newIcon)
    end

    function option:SetRadio(isRadio)
        option._isRadio = tobool(isRadio)
    end

    function option:GetRadio()
        return option._isRadio
    end

    function option:SetChecked(checked)
        local wasChecked = option._isChecked
        option._isChecked = tobool(checked)
        if option._isRadio and option._isChecked and not wasChecked then
            local parent = option:GetParent()
            if IsValid(parent) and parent.Items then
                for _, item in ipairs(parent.Items) do
                    if IsValid(item) and item ~= option and item._isRadio then item:SetChecked(false) end
                end
            end
        end

        if option.OnChecked and wasChecked ~= option._isChecked then option:OnChecked(option._isChecked) end
    end

    function option:GetChecked()
        return option._isChecked
    end

    function option:SetIsCheckable(checkable)
        option._isCheckable = tobool(checkable)
    end

    function option:GetIsCheckable()
        return option._isCheckable
    end

    option._submenu = nil
    option._submenu_open = false
    option._isRadio = false
    option._isChecked = false
    option._isCheckable = false
    option.OnChecked = nil
    option.DoClick = function()
        if option._isCheckable then option:SetChecked(not option._isChecked) end
        if option._submenu then
            if option._submenu_open then
                option:CloseSubMenu()
            else
                option:OpenSubMenu()
            end
            return
        end

        if option.Func then
            option.Func()
            lia.webcontent.playButtonSound()
        end

        timer.Simple(0.01, function()
            local function closeAllMenus(panel)
                while IsValid(panel) do
                    if panel:GetName() == "liaDermaMenu" then
                        local parent = panel:GetParent()
                        panel:Close()
                        panel = parent
                    else
                        panel = panel:GetParent()
                    end
                end
            end

            closeAllMenus(option)
        end)
    end

    option.OnKeyCodePressed = function(panel, keyCode)
        if keyCode == KEY_RIGHT and panel._submenu then
            if not panel._submenu_open then panel:OpenSubMenu() end
        elseif keyCode == KEY_LEFT and panel._submenu and panel._submenu_open then
            panel:CloseSubMenu()
        elseif keyCode == KEY_ENTER or keyCode == KEY_SPACE then
            panel:DoClick()
        end
    end

    function option:AddSubMenu()
        if IsValid(option._submenu) then option._submenu:Remove() end
        local submenu = vgui.Create("liaDermaMenu")
        submenu:SetDrawOnTop(true)
        submenu:SetParent(nil)
        submenu:SetVisible(false)
        submenu:SetZPos(10000)
        option._submenu = submenu
        if IsValid(self._quickMenu) then submenu:SetQuickStyle(self.Text:upper()) end
        option._submenu_open = false
        option.OnRemove = function()
            if IsValid(submenu) then
                if option._submenu_open then option:CloseSubMenu() end
                submenu:Remove()
                submenu = nil
            end
        end

        function option:OpenSubMenu()
            if not IsValid(submenu) then return end
            for _, sibling in ipairs(self:GetParent().Items or {}) do
                if IsValid(sibling) and sibling ~= self and sibling.CloseSubMenu then sibling:CloseSubMenu() end
            end

            if submenu.RunDeferredBuild then submenu:RunDeferredBuild() end
            local parentX, parentY = self:LocalToScreen(self:GetWide(), 0)
            local submenuWidth, submenuHeight = submenu:GetSize()
            local screenWidth, screenHeight = ScrW(), ScrH()
            local x, y = parentX, parentY
            if parentX + submenuWidth > screenWidth - 10 then x = parentX - submenuWidth - self:GetWide() end
            if parentY + submenuHeight > screenHeight - 10 then y = parentY - submenuHeight + self:GetTall() end
            if IsValid(self._quickMenu) then
                local menuX = self._quickMenu:LocalToScreen(0, 0)
                x = menuX + self._quickMenu:GetWide() + 8
                if x + submenuWidth > screenWidth - 16 then x = menuX - submenuWidth - 8 end
                x = math.Clamp(x, 16, math.max(16, screenWidth - submenuWidth - 16))
                y = math.Clamp(parentY, 16, math.max(16, screenHeight - submenuHeight - 16))
            else
                if y < 10 then y = 10 end
                if x < 10 then x = 10 end
            end

            submenu:SetPos(x, y)
            submenu:MakePopup()
            submenu:SetVisible(true)
            submenu:SetKeyboardInputEnabled(false)
            submenu:SetMouseInputEnabled(true)
            submenu:SetAlpha(255)
            option._submenu_open = true
        end

        function option:CloseSubMenu()
            if IsValid(submenu) then
                submenu:SetVisible(false)
                submenu:SetAlpha(0)
            end

            option._submenu_open = false
            if submenu and submenu.Items then
                for _, item in ipairs(submenu.Items) do
                    if IsValid(item) and item.CloseSubMenu then item:CloseSubMenu() end
                end
            end
        end

        function option:GetSubMenu()
            return option._submenu
        end

        function option:IsSubMenuOpen()
            return option._submenu_open and IsValid(option._submenu) and option._submenu:IsVisible()
        end

        function option:ToggleSubMenu()
            if option._submenu_open then
                option:CloseSubMenu()
            else
                option:OpenSubMenu()
            end
        end

        function option:SetSubMenuPositionMode(mode)
            option._submenu_position_mode = mode or "auto"
        end

        function option:GetSubMenuPositionMode()
            return option._submenu_position_mode or "auto"
        end

        local function isAnySubmenuHovered(opt)
            if not IsValid(opt) then return false end
            if opt:IsHovered() then return true end
            if opt._submenu and IsValid(opt._submenu) and opt._submenu:IsVisible() then
                if isAnySubmenuHovered(opt._submenu) then return true end
                for _, item in ipairs(opt._submenu.Items or {}) do
                    if IsValid(item) and isAnySubmenuHovered(item) then return true end
                end
            end
            return false
        end

        option.OnCursorExited = function() timer.Simple(0.3, function() if IsValid(option) and not isAnySubmenuHovered(option) then option:CloseSubMenu() end end) end
        submenu.OnCursorExited = function() timer.Simple(0.3, function() if IsValid(option) and not isAnySubmenuHovered(option) then option:CloseSubMenu() end end) end
        return submenu
    end

    option.AddSubMenu = option.AddSubMenu
    if optData then
        for k, v in pairs(optData) do
            option[k] = v
        end
    end

    function option:PerformLayout(w, h)
        if not IsValid(self.m_Image) then return end
        h = h or self:GetTall()
        local textPadding = 14
        if self._isCheckable then textPadding = textPadding + 16 + 8 end
        local iconSize = 16
        self.m_Image:SetSize(iconSize, iconSize)
        self.m_Image:SetPos(textPadding, math.floor((h - iconSize) * 0.5))
    end

    option.Paint = function(pnl, w, h)
        w = w or pnl:GetWide()
        h = h or pnl:GetTall()
        local textColor = lia.color.theme and lia.color.theme.text or Color(210, 235, 235)
        local bgColor = Color(25, 28, 35, 250)
        local accentColor = lia.color.theme.theme
        if IsValid(pnl._quickMenu) then
            local active = pnl:IsHovered() or pnl._submenu_open
            if active then
                draw.RoundedBox(4, 0, 0, w, h, ColorAlpha(accentColor, 40))
                surface.SetDrawColor(ColorAlpha(accentColor, 220))
                surface.DrawRect(0, 5, 2, h - 10)
            end

            if IsValid(pnl.m_Image) then
                pnl.m_Image:SetImageColor(Color(190, 195, 203))
                pnl.m_Image:SetPos(10, math.floor((h - 16) * 0.5))
                pnl.m_Image:SetSize(16, 16)
            end

            local textX = pnl.Icon and 36 or 10
            local available = math.max(0, w - textX - 30)
            if pnl._quickTextWidth ~= available or pnl._quickTextSource ~= pnl.Text then
                surface.SetFont("LiliaFont.18")
                local displayText = pnl.Text
                if surface.GetTextSize(displayText) > available then
                    while displayText ~= "" and surface.GetTextSize(displayText .. "…") > available do
                        displayText = utf8.sub(displayText, 1, -2)
                    end

                    displayText = displayText .. "…"
                end

                pnl._quickTextWidth = available
                pnl._quickTextSource = pnl.Text
                pnl._quickText = displayText
            end

            draw.SimpleText(pnl._quickText, "LiliaFont.18", textX, h * 0.5, textColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            if pnl._submenu then
                surface.SetDrawColor(active and accentColor or textColor)
                surface.DrawLine(w - 17, h * 0.5 - 4, w - 13, h * 0.5)
                surface.DrawLine(w - 13, h * 0.5, w - 17, h * 0.5 + 4)
            end
            return
        end

        local hovered = pnl:IsHovered()
        local selected = pnl._isChecked == true
        local base = ColorAlpha(bgColor, 185)
        if selected then
            base = ColorAlpha(bgColor, 220)
        elseif hovered then
            base = ColorAlpha(bgColor, 205)
        end

        lia.derma.rect(0, 0, w, h):Rad(6):Color(base):Shape(lia.derma.SHAPE_IOS):Draw()
        if selected then
            lia.derma.rect(0, 0, w, h):Rad(6):Color(ColorAlpha(accentColor, 55)):Shape(lia.derma.SHAPE_IOS):Draw()
            lia.derma.rect(0, 0, w, h):Rad(6):Color(ColorAlpha(accentColor, 220)):Outline(1):Draw()
        elseif hovered then
            lia.derma.rect(0, 0, w, h):Rad(6):Color(ColorAlpha(accentColor, 28)):Shape(lia.derma.SHAPE_IOS):Draw()
            lia.derma.rect(0, 0, w, h):Rad(6):Color(ColorAlpha(accentColor, 170)):Outline(1):Draw()
        else
            lia.derma.rect(0, 0, w, h):Rad(6):Color(ColorAlpha(Color(255, 255, 255), 18)):Outline(1):Draw()
        end

        if selected or hovered then lia.derma.rect(2, 4, 3, h - 8):Rad(2):Color(ColorAlpha(accentColor, selected and 220 or 160)):Draw() end
        if hovered then
            if pnl._submenu and not pnl._submenu_open and not pnl._hoverTimer then
                pnl._hoverTimer = timer.Simple(0.1, function()
                    if IsValid(pnl) and pnl:IsHovered() and pnl._submenu and not pnl._submenu_open then pnl:OpenSubMenu() end
                    if IsValid(pnl) then pnl._hoverTimer = nil end
                end)
            end
        else
            if pnl._hoverTimer then
                timer.Remove(pnl._hoverTimer)
                pnl._hoverTimer = nil
            end
        end

        local textPadding = 14
        local iconMat = pnl._cachedIconMat
        if pnl.Icon and not iconMat then
            iconMat = type(pnl.Icon) == "IMaterial" and pnl.Icon or Material(pnl.Icon)
            pnl._cachedIconMat = iconMat
        end

        local checkboxSize = 16
        local checkboxX = textPadding
        local checkboxY = (h - checkboxSize) * 0.5
        if pnl._isCheckable then
            local checkAccentColor = lia.color.theme and lia.color.theme.accent or Color(60, 140, 140)
            if pnl._isRadio then
                lia.derma.rect(checkboxX, checkboxY, checkboxSize, checkboxSize):Rad(checkboxSize * 0.5):Color(checkAccentColor):Draw()
                if pnl._isChecked then lia.derma.rect(checkboxX + 4, checkboxY + 4, checkboxSize - 8, checkboxSize - 8):Rad((checkboxSize - 8) * 0.5):Color(color_white):Draw() end
            else
                lia.derma.rect(checkboxX, checkboxY, checkboxSize, checkboxSize):Rad(4):Color(checkAccentColor):Draw()
                if pnl._isChecked then draw.SimpleText("✓", "LiliaFont.14", checkboxX + checkboxSize * 0.5, checkboxY + checkboxSize * 0.5, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER) end
            end

            textPadding = textPadding + checkboxSize + 8
        end

        if IsValid(pnl.m_Image) then
            pnl.m_Image:SetVisible(true)
            pnl:PerformLayout(w, h)
        elseif iconMat then
            local iconSize = 16
            lia.derma.drawSurfaceTexture(iconMat, color_white, textPadding, (h - iconSize) * 0.5, iconSize, iconSize)
        end

        local currentIconWidth = pnl.Icon and 16 or 0
        local iconTextGap = currentIconWidth > 0 and 8 or 0
        local textX = textPadding + currentIconWidth + iconTextGap
        if pnl._submenu then
            local arrowSize = 16
            local arrowX = w - arrowSize - 8
            local arrowY = h * 0.5
            local arrowSymbol = pnl._submenu_open and "◄" or "►"
            draw.SimpleText(arrowSymbol, "LiliaFont.16", arrowX, arrowY, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        if currentIconWidth > 0 then
            local parent = pnl:GetParent()
            if IsValid(parent) and parent.MaxIconWidth and currentIconWidth > parent.MaxIconWidth then
                parent.MaxIconWidth = currentIconWidth
                parent:UpdateSize()
            end
        end

        draw.SimpleText(pnl.Text, "LiliaFont.18", textX, h * 0.5, textColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    table.insert(self.Items, option)
    if icon then option:SetImage(icon) end
    self:UpdateSize()
    return option
end

function PANEL:AddSpacer()
    local parentPanel = self._usingScroll and self._scrollPanel or self
    local spacer = vgui.Create("DPanel", parentPanel)
    spacer:Dock(TOP)
    spacer:DockMargin(8, 6, 8, 6)
    spacer:SetTall(1)
    spacer.sumTall = 13
    local focusPanelColor = lia.color.theme and lia.color.theme.focus_panel or Color(48, 72, 72)
    spacer.Paint = function(_, w, h) lia.derma.rect(0, 0, w, h):Color(focusPanelColor):Draw() end
    table.insert(self.Items, spacer)
    self:UpdateSize()
    return spacer
end

function PANEL:SetDeferredBuild(builder)
    self._deferredBuilders = builder and {builder} or nil
    self._deferredBuilt = false
end

function PANEL:AppendDeferredBuild(builder)
    if not isfunction(builder) then return end
    self._deferredBuilders = self._deferredBuilders or {}
    self._deferredBuilders[#self._deferredBuilders + 1] = builder
    self._deferredBuilt = false
end

function PANEL:RunDeferredBuild()
    if self._deferredBuilt or not self._deferredBuilders or #self._deferredBuilders == 0 then return end
    self._deferredBuilt = true
    local builders = self._deferredBuilders
    self._deferredBuilders = nil
    for _, builder in ipairs(builders) do
        builder(self)
    end

    self:UpdateSize()
end

function PANEL:AddSubMenu(text, func, icon)
    local option = self:AddOption(text, func, icon)
    local submenu = option:AddSubMenu()
    return submenu, option
end

function PANEL:AddSubMenuSeparator()
    if not IsValid(self) then return end
    local parentPanel = self._usingScroll and self._scrollPanel or self
    local spacer = vgui.Create("DPanel", parentPanel)
    spacer:Dock(TOP)
    spacer:DockMargin(8, 3, 8, 3)
    spacer:SetTall(1)
    spacer.sumTall = 7
    local accentColor = lia.color.theme and lia.color.theme.accent or Color(60, 140, 140)
    spacer.Paint = function(_, w, h) lia.derma.rect(0, 0, w, h):Color(accentColor):Draw() end
    table.insert(self.Items, spacer)
    self:UpdateSize()
    return spacer
end

function PANEL:CloseAllSubMenus()
    for _, item in ipairs(self.Items or {}) do
        if IsValid(item) and item.CloseSubMenu then item:CloseSubMenu() end
    end
end

function PANEL:GetAllSubMenus()
    local submenus = {}
    for _, item in ipairs(self.Items or {}) do
        if IsValid(item) and item._submenu then table.insert(submenus, item._submenu) end
    end
    return submenus
end

function PANEL:UpdateSize()
    local height = self.quickTitle and 44 or 16
    for _, item in ipairs(self.Items) do
        if IsValid(item) then height = height + item.sumTall end
    end

    local iconExtra = self.MaxIconWidth > 0 and (self.MaxIconWidth + 8) or 0
    local maxWidth = math.max(200, self.MaxTextWidth + 60 + iconExtra)
    local limit = self.maxHeight or (ScrH() * 0.8)
    if self.quickTitle then
        maxWidth = math.min(math.max(260, self.MaxTextWidth + 88), 420, math.max(1, ScrW() - 32))
        limit = math.min(limit, math.max(1, ScrH() - 32))
    end

    if height > limit then
        if not self._usingScroll then
            self._usingScroll = true
            self._scrollPanel = vgui.Create("liaScrollPanel", self)
            self._scrollPanel:Dock(FILL)
            self._scrollPanel:DockMargin(0, 0, 0, 0)
            for _, item in ipairs(self.Items) do
                if IsValid(item) then item:SetParent(self._scrollPanel) end
            end
        end

        self:SetSize(maxWidth, limit)
    else
        if self._usingScroll then
            self._usingScroll = false
            for _, item in ipairs(self.Items) do
                if IsValid(item) then item:SetParent(self) end
            end

            if IsValid(self._scrollPanel) then
                self._scrollPanel:Remove()
                self._scrollPanel = nil
            end
        end

        self:SetSize(maxWidth, height)
    end
end

function PANEL:Open(x, y, skipanimation, ownerpanel)
    if RegisterDermaMenuForClose then RegisterDermaMenuForClose(self) end
    if x and y then
        self:SetPos(x, y)
    else
        x = x or gui.MouseX()
        y = y or gui.MouseY()
        self:SetPos(x, y)
    end

    self:InvalidateLayout(true)
    local w, h = self:GetWide(), self:GetTall()
    self:SetSize(w, h)
    local screenW, screenH = ScrW(), ScrH()
    local posX, posY = self:GetPos()
    if posY + h > screenH then
        if ownerpanel then
            local _, ownerH = ownerpanel:GetSize()
            posY = posY + ownerH - h
        else
            posY = screenH - h
        end
    end

    if posX + w > screenW then posX = screenW - w end
    if posY < 1 then posY = 1 end
    if posX < 1 then posX = 1 end
    local p = self:GetParent()
    if IsValid(p) and p:IsModal() then
        posX, posY = p:ScreenToLocal(posX, posY)
        if posY + h > p:GetTall() then posY = p:GetTall() - h end
        if posX + w > p:GetWide() then posX = p:GetWide() - w end
        if posY < 1 then posY = 1 end
        if posX < 1 then posX = 1 end
        self:SetPos(posX, posY)
    else
        self:SetPos(posX, posY)
        self:MakePopup()
    end

    self:SetVisible(true)
    self:SetMouseInputEnabled(true)
    self:SetKeyboardInputEnabled(false)
    self._openTime = CurTime()
    if not skipanimation then
        self:SetAlpha(0)
        self:AlphaTo(255, 0.1, 0)
    else
        self:SetAlpha(255)
    end

    if IsValid(ownerpanel) then self.ownerPanel = ownerpanel end
end

function PANEL:CloseMenu()
    self:Close()
end

function PANEL:GetOpenSubMenu()
    for _, item in ipairs(self.Items) do
        if IsValid(item) and item._submenu and item._submenu_open and IsValid(item._submenu) then return item._submenu end
    end
    return nil
end

function PANEL:GetDeleteSelf()
    if self.deleteSelf == nil then return true end
    return self.deleteSelf == true
end

function PANEL:SetDeleteSelf(deleteSelf)
    self.deleteSelf = tobool(deleteSelf)
end

function PANEL:SetMaxHeight(height)
    self.maxHeight = tonumber(height)
    self:UpdateSize()
end

function PANEL:AddCVar(name, convar, on, off, funcFunction)
    local option = self:AddOption(name, function()
        local value = GetConVar(convar):GetBool() and on or off
        RunConsoleCommand(convar, value)
        if funcFunction then funcFunction(value) end
    end)

    option.ConVar = convar
    option.ConVarOn = on
    option.ConVarOff = off
    return option
end

function PANEL:AddPanel(pnl)
    local parentPanel = self._usingScroll and self._scrollPanel or self
    pnl:SetParent(parentPanel)
    pnl:Dock(TOP)
    pnl:DockMargin(2, 2, 2, 0)
    table.insert(self.Items, pnl)
    self:UpdateSize()
    return pnl
end

function PANEL:GetChild(childIndex)
    if not childIndex or childIndex < 1 then return nil end
    return self.Items[childIndex]
end

function PANEL:ChildCount()
    return #self.Items
end

function PANEL:GetDrawBorder()
    return self.drawBorder or false
end

function PANEL:GetDrawColumn()
    return self.drawColumn or false
end

function PANEL:GetMinimumWidth()
    return self.minimumWidth or 120
end

function PANEL:ClearHighlights()
    for _, item in ipairs(self.Items) do
        if IsValid(item) and item.SetHovered then item:SetHovered(false) end
    end
end

function PANEL:Hide()
    self:CloseAllSubMenus()
    self:SetVisible(false)
end

function PANEL:HighlightItem(item)
    if not IsValid(item) then return end
    self:ClearHighlights()
    item:SetHovered(true)
end

function PANEL:OptionSelected(option)
    if option and IsValid(option) and option.Func then option:DoClick() end
end

function PANEL:OptionSelectedInternal(option)
    self:OptionSelected(option, option.Text)
end

function PANEL:SetDrawBorder(bool)
    self.drawBorder = tobool(bool)
end

function PANEL:SetDrawColumn(drawColumn)
    self.drawColumn = tobool(drawColumn)
end

function PANEL:SetMinimumWidth(minWidth)
    self.minimumWidth = tonumber(minWidth) or 120
    self:UpdateSize()
end

function PANEL:SetOpenSubMenu(item)
    if IsValid(item) and item._submenu and not item._submenu_open then item:OpenSubMenu() end
end

function PANEL:AddItem(pnl)
    return self:AddPanel(pnl)
end

function PANEL:GetCanvas()
    return self.canvas
end

function PANEL:GetPadding()
    return self.padding or 0
end

function PANEL:GetVBar()
    return self.vbar
end

function PANEL:InnerWidth()
    local padding = self:GetPadding()
    return self:GetWide() - (padding * 2)
end

function PANEL:PerformLayoutInternal()
end

function PANEL:Rebuild()
    self:UpdateSize()
end

function PANEL:ScrollToChild(panel)
    if not IsValid(panel) then return end
    local canvas = self:GetCanvas()
    if not IsValid(canvas) then return end
    local panelY = panel:GetY()
    local canvasY = canvas:GetY()
    local scrollY = panelY - canvasY
    local vbar = self:GetVBar()
    if IsValid(vbar) then vbar:AnimateTo(scrollY, 0.5, 0, 0.5) end
end

function PANEL:SetCanvas(canvas)
    if IsValid(self.canvas) then self.canvas:Remove() end
    self.canvas = canvas
    if IsValid(canvas) then
        canvas:SetParent(self)
        canvas:Dock(FILL)
    end
end

function PANEL:SetPadding(padding)
    self.padding = tonumber(padding) or 0
    self:DockPadding(self.padding, self.padding, self.padding, self.padding)
end

function PANEL:Clear()
    self:CloseAllSubMenus()
    for _, item in ipairs(self.Items) do
        if IsValid(item) then
            if item._submenu and IsValid(item._submenu) then
                item._submenu:Remove()
                item._submenu = nil
            end

            item:Remove()
        end
    end

    self.Items = {}
    self.MaxTextWidth = 0
    self.MaxIconWidth = 0
    if IsValid(self._scrollPanel) then
        self._scrollPanel:Remove()
        self._scrollPanel = nil
        self._usingScroll = false
    end

    self:UpdateSize()
end

function PANEL:Close()
    self:CloseAllSubMenus()
    if self.deleteSelf ~= false then
        self:Remove()
    else
        self:SetVisible(false)
    end
end

function PANEL:SetPadding(left, top, right, bottom)
    if bottom == nil and right == nil and top == nil then
        local pad = left or 0
        self:DockPadding(pad, pad, pad, pad)
    else
        self:DockPadding(left or 0, top or 0, right or 0, bottom or 0)
    end
end

vgui.Register("liaDermaMenu", PANEL, "DPanel")
if not _liaDermaMenuOverride then
    _liaDermaMenuOverride = true
    local oldDermaMenu = DermaMenu
    local function shouldUseOriginalDermaMenu()
        local info = debug.getinfo(3, "S") or debug.getinfo(2, "S")
        local src = info and info.short_src or ""
        src = string.lower(src)
        return src:find("vgui/dmenubar.lua", 1, true) ~= nil or src:find("spawnmenu", 1, true) ~= nil or src:find("creationmenu", 1, true) ~= nil or src:find("controlpanel", 1, true) ~= nil
    end

    function DermaMenu(parentmenu, parent)
        local useOriginal = oldDermaMenu and type(oldDermaMenu) == "function" and shouldUseOriginalDermaMenu()
        if useOriginal then
            local menu = oldDermaMenu(parentmenu, parent)
            return menu
        end

        if not parentmenu then
            if oldDermaMenu and type(oldDermaMenu) == "function" then
                oldDermaMenu(false)
            elseif CloseDermaMenus then
                CloseDermaMenus()
            end
        end

        local menu = vgui.Create("liaDermaMenu", parent)
        if not IsValid(menu) then
            ErrorNoHalt("[Lilia] Failed to create liaDermaMenu! Falling back to DMenu.\n")
            if oldDermaMenu and type(oldDermaMenu) == "function" then
                return oldDermaMenu(parentmenu, parent)
            else
                return vgui.Create("DMenu", parent)
            end
        end
        return menu
    end
end
