-- Small dependency registry. Modules declare their load-time dependencies in the TOC order.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Modules = NS.Modules or {}

function NS.Module(name, dependencies, laterDependencies)
    if type(name) ~= "string" or name == "" then error("Muber module needs a name") end
    if NS.Modules[name] then error("Muber module loaded twice: " .. name) end
    if type(dependencies) ~= "table" then dependencies = {} end
    for _, dependency in ipairs(dependencies) do
        if not NS.Modules[dependency] then
            error("Muber module " .. name .. " loaded before dependency " .. dependency)
        end
    end
    local module = { Name = name, Later = laterDependencies or {} }
    NS.Modules[name] = module
    return module
end

function NS.Mod(name)
    local module = NS.Modules[name]
    if not module then error("Muber module is not loaded: " .. tostring(name)) end
    return module
end
