local BP = _G.BetterPlates

function BP:InitializeSlash()
    SLASH_BETTERPLATES1 = "/bplates"
    SLASH_BETTERPLATES2 = "/betterplates"

    SlashCmdList.BETTERPLATES = function(msg)
        msg = string.lower(tostring(msg or ""))
        local NP = BP:GetModule("NamePlates")
        if msg == "" then
            BP.Config:Toggle()
        elseif msg == "reset" then
            BP.Config:Reset()
        elseif msg == "perf" then
            NP:TogglePerf()
        else
            BP:Print("/bplates, /bplates reset, /bplates perf")
        end
    end
end
