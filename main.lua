local mod = SMODS.current_mod

mod.config = mod.config or {}
if mod.config.blue_stake_effect == nil then mod.config.blue_stake_effect = true end
if mod.config.red_ante_counter == nil then mod.config.red_ante_counter = true end
G.rebalatro_config = mod.config

mod.config_tab = function()
    return {
        n = G.UIT.ROOT,
        config = { align = "cm", padding = 0.05, colour = G.C.CLEAR },
        nodes = {
            {
                n = G.UIT.R,
                config = { align = "cm", padding = 0 },
                nodes = {
                    create_toggle{
                        label = "Blue Stake vignette & sound effects",
                        ref_table = mod.config,
                        ref_value = 'blue_stake_effect',
                    }
                }
            },
            {
                n = G.UIT.R,
                config = { align = "cm", padding = 0 },
                nodes = {
                    create_toggle{
                        label = "Red Ante counter",
                        ref_table = mod.config,
                        ref_value = 'red_ante_counter',
                    }
                }
            }
        }
    }
end

mod.optional_features = function()
    return {
        object_weights = true
    }
end

local files = {
    'blinds',     
    'challenges',        
    'decks',      
    'hooks',
    'jokers',
    'planets',
    'spectrals',
    'tags',
    'vouchers',
    'seals',
    'jokerdisplay_compat'
}

for _, f in ipairs(files) do
    local chunk = SMODS.load_file('src/' .. f .. '.lua')
    if chunk then
        local ok, err = pcall(chunk)
        if not ok then
            sendDebugMessage('[Rebalatro] failed loading ' .. f .. ': ' .. tostring(err), 'Rebalatro')
        end
    end
end
