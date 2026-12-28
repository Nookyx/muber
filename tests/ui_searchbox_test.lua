-- Search inputs on SearchBoxTemplate: the shared factory builds both
-- tabs' boxes with the Auction House chrome, the placeholder inside
-- the box, and the clear button driven by the template handler.

local T, H = ...

T.test("both search boxes are SearchBoxTemplate with placeholders inside", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    T.eq(ui.findSearchEdit.template, "SearchBoxTemplate", "Find uses SearchBoxTemplate")
    T.eq(ui.findSearchEdit.Instructions.text, "Name or zone", "Find placeholder sits inside the box")
    T.eq(ui.findSearchEdit:GetScript("OnEnter"), nil, "Find box carries no hover tooltip")
    T.eq(ui.favSearchEdit.template, "SearchBoxTemplate", "Favorites uses SearchBoxTemplate")
    T.eq(ui.favSearchEdit.Instructions.text, "Character name", "Favorites placeholder sits inside the box")
    T.eq(ui.favSearchEdit:GetScript("OnEnter"), nil, "Favorites box carries no hover tooltip")
    T.eq(ui.findSearchEdit.width, 200, "Find box keeps its width")
    T.eq(ui.findSearchEdit.height, 24, "Find box keeps its height")
    T.clean(world)
end)

T.test("the clear button tracks focus and text, and clears the query", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    local edit = ui.findSearchEdit

    T.ok(not edit.clearButton.shown, "unfocused and empty: clear button hidden")
    T.ok(edit.Instructions.shown, "the placeholder shows when empty")

    edit:SetFocus()
    T.ok(edit.clearButton.shown, "focus shows the clear button")
    edit:ClearFocus()
    T.ok(not edit.clearButton.shown, "focus loss with empty text hides the clear button")

    edit:SetText("freyja")
    edit:RunScript("OnTextChanged")
    T.ok(edit.clearButton.shown, "text shows the clear button")
    T.ok(not edit.Instructions.shown, "the placeholder hides with text")
    T.eq(ui.findSearchQuery, "freyja", "typing applies the query")

    edit.clearButton:RunScript("OnClick")
    T.eq(edit:GetText(), "", "the clear button empties the box")
    T.eq(ui.findSearchQuery, "", "clearing empties the query through the text path")
    T.ok(not edit.clearButton.shown, "clearing hides the clear button")
    T.ok(edit.Instructions.shown, "clearing restores the placeholder")
    T.clean(world)
end)

T.test("Enter applies the query and clears focus", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    ui.findSearchEdit:SetText("thunder")
    ui.findSearchEdit:RunScript("OnEnterPressed")
    T.eq(ui.findSearchQuery, "thunder", "Enter applies the search text")
    T.eq(ui.findSearchEdit.hasFocus, false, "Enter clears focus")
    T.clean(world)
end)
