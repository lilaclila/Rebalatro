if JokerDisplay then
    -- hook JokerDisplay.evaluate_hand for stone cards being played evaluate
    local jd_evaluate_hand_ref = JokerDisplay.evaluate_hand
    JokerDisplay.evaluate_hand = function(cards, count_facedowns)
        local c = {}
        if cards then
            for i=1, #cards do
                table.insert(c, cards[i])
            end
            if G.hand and G.hand.cards then
                for i=1, #G.hand.cards do
                    local v = G.hand.cards[i]
                    if v.ability and v.ability.effect == 'Stone Card' and not v.debuff then
                        local found = false
                        for j=1, #c do
                            if c[j] == v then found = true; break end
                        end
                        if not found then
                            table.insert(c, v)
                        end
                    end
                end
            end
        end
        return jd_evaluate_hand_ref(cards and c or nil, count_facedowns)
    end

    -- hook JokerDisplay.calculate_card_triggers for splash debuff bypass
    local jd_calculate_card_triggers_ref = JokerDisplay.calculate_card_triggers
    JokerDisplay.calculate_card_triggers = function(card, scoring_hand, held_in_hand)
        local is_debuffed = card.debuff
        if is_debuffed and card.ability and card.ability.set ~= 'Joker' and next(find_joker('Splash')) then
            card.debuff = false
            local ret = jd_calculate_card_triggers_ref(card, scoring_hand, held_in_hand)
            card.debuff = is_debuffed
            return ret
        end
        return jd_calculate_card_triggers_ref(card, scoring_hand, held_in_hand)
    end

    -- hook Card.update_joker_display to temp strip debuffs for splash
    local jd_update_ref = Card.update_joker_display
    function Card:update_joker_display(force_update, force_reload, _from)
        local is_splash = next(find_joker('Splash'))
        local old_debuffs = {}
        if is_splash then
            if G.play and G.play.cards then
                for i=1, #G.play.cards do
                    local c = G.play.cards[i]
                    if c.debuff then
                        old_debuffs[c] = true
                        c.debuff = false
                    end
                end
            end
            if G.hand and G.hand.cards then
                for i=1, #G.hand.cards do
                    local c = G.hand.cards[i]
                    if c.highlighted and c.debuff then
                        old_debuffs[c] = true
                        c.debuff = false
                    end
                end
            end
        end
        
        jd_update_ref(self, force_update, force_reload, _from)
        
        if is_splash then
            for c, _ in pairs(old_debuffs) do
                c.debuff = true
            end
        end
    end

    local jd_def = JokerDisplay.Definitions
    jd_def["j_idol"] = {
        text = {
            {
                border_nodes = {
                    { text = "X" },
                    { ref_table = "card.joker_display_values", ref_value = "x_mult", retrigger_type = "exp" }
                }
            }
        },
        reminder_text = {
            { text = "(" },
            { ref_table = "card.joker_display_values", ref_value = "localized_rank" },
            { text = " of " },
            { ref_table = "card.joker_display_values", ref_value = "localized_suit" },
            { text = ")" }
        },
        calc_function = function(card)
            local x_mult = card.ability.x_mult or 1
            local text, _, scoring_hand = JokerDisplay.evaluate_hand()
            if text ~= 'Unknown' and G.GAME and G.GAME.current_round and G.GAME.current_round.idol_card then
                for _, scoring_card in pairs(scoring_hand) do
                    if scoring_card.base.id == G.GAME.current_round.idol_card.id and scoring_card:is_suit(G.GAME.current_round.idol_card.suit) then
                        x_mult = x_mult + ((card.ability.extra or 0.1) * JokerDisplay.calculate_card_triggers(scoring_card, scoring_hand))
                    end
                end
            end
            card.joker_display_values.x_mult = x_mult
            
            local rank = 'Ace'
            local suit = 'Spades'
            if G.GAME and G.GAME.current_round and G.GAME.current_round.idol_card then
                rank = G.GAME.current_round.idol_card.rank
                suit = G.GAME.current_round.idol_card.suit
            end
            card.joker_display_values.localized_rank = localize(rank, 'ranks')
            card.joker_display_values.localized_suit = localize(suit, 'suits_plural')
            card.joker_display_values.suit_colour = lighten(G.C.SUITS[suit], 0.35)
        end,
        style_function = function(card, text, reminder_text, extra)
            if reminder_text and reminder_text.children[2] and reminder_text.children[4] then
                reminder_text.children[2].config.colour = G.C.ORANGE
                reminder_text.children[4].config.colour = card.joker_display_values.suit_colour
            end
            return false
        end
    }

    jd_def["j_sixth_sense"] = {
        text = {
            { text = "+" },
            { ref_table = "card.joker_display_values", ref_value = "count", retrigger_type = "mult" }
        },
        reminder_text = {
            { text = "(6)", scale = 0.35 },
        },
        calc_function = function(card)
            local _, _, scoring_hand = JokerDisplay.evaluate_hand()
            local sixth_sense_eval = #scoring_hand > 0 and scoring_hand[1]:get_id() == 6
            card.joker_display_values.active = G.GAME and G.GAME.current_round and G.GAME.current_round.hands_played == 0
            card.joker_display_values.count = (sixth_sense_eval and card.joker_display_values.active) and 1 or 0
        end,
        style_function = function(card, text, reminder_text, extra)
            if text and text.children[1] and text.children[2] then
                text.children[1].config.colour = card.joker_display_values.active and G.C.SECONDARY_SET.Spectral or G.C.UI.TEXT_INACTIVE
                text.children[2].config.colour = card.joker_display_values.active and G.C.SECONDARY_SET.Spectral or G.C.UI.TEXT_INACTIVE
            end
            return false
        end
    }

    jd_def["j_satellite"] = {
        text = {
            { text = "+$" },
            { ref_table = "card.joker_display_values", ref_value = "dollars" },
        },
        text_config = { colour = G.C.GOLD },
        reminder_text = {
            { ref_table = "card.joker_display_values", ref_value = "localized_text" }
        },
        calc_function = function(card)
            local planets_used = 0
            if G.GAME and G.GAME.consumeable_usage then
                for _, consumable in pairs(G.GAME.consumeable_usage) do
                    if consumable.set and consumable.set == 'Planet' then
                        planets_used = planets_used + 1
                    end
                end
            end
            card.joker_display_values.dollars = 2 + (planets_used * (card.ability.extra or 1))
            card.joker_display_values.localized_text = "(" .. localize("k_round") .. ")"
        end
    }

    jd_def["j_baron"] = {
        text = {
            {
                border_nodes = {
                    { text = "X" },
                    { ref_table = "card.joker_display_values", ref_value = "x_mult", retrigger_type = "exp" }
                }
            }
        },
        calc_function = function(card)
            local playing_hand = next(G.play.cards)
            local count = 0
            if G.hand and G.hand.cards then
                for _, playing_card in ipairs(G.hand.cards) do
                    if playing_hand or not playing_card.highlighted then
                        if playing_card.facing and not (playing_card.facing == 'back') and not playing_card.debuff and (playing_card:get_id() == 13 or playing_card:get_id() == 12) then
                            count = count + JokerDisplay.calculate_card_triggers(playing_card, nil, true)
                        end
                    end
                end
            end
            card.joker_display_values.x_mult = (card.ability.extra or 2) ^ count
        end
    }

    jd_def["j_flower_pot"] = {
        text = {
            {
                border_nodes = {
                    { text = "X" },
                    { ref_table = "card.joker_display_values", ref_value = "x_mult", retrigger_type = "exp" }
                }
            }
        },
        reminder_text = {
            { text = "(", scale = 0.35 },
            { text = "3 suits", colour = G.C.ORANGE, scale = 0.35 },
            { text = ")", scale = 0.35 }
        },
        calc_function = function(card)
            local text, _, scoring_hand = JokerDisplay.evaluate_hand()
            local x_mult = 1
            if text ~= 'Unknown' then
                local suits = {
                    ['Hearts'] = 0,
                    ['Diamonds'] = 0,
                    ['Spades'] = 0,
                    ['Clubs'] = 0
                }
                
                for i = 1, #scoring_hand do
                    local scoring_card = scoring_hand[i]
                    if scoring_card.facing and not (scoring_card.facing == 'back') and not scoring_card.debuff then
                        local is_wild = SMODS and SMODS.has_any_suit(scoring_card) or scoring_card.ability.name == 'Wild Card'
                        if not is_wild then
                            if scoring_card:is_suit('Hearts', true) and suits['Hearts'] == 0 then
                                suits['Hearts'] = 1
                            elseif scoring_card:is_suit('Diamonds', true) and suits['Diamonds'] == 0 then
                                suits['Diamonds'] = 1
                            elseif scoring_card:is_suit('Spades', true) and suits['Spades'] == 0 then
                                suits['Spades'] = 1
                            elseif scoring_card:is_suit('Clubs', true) and suits['Clubs'] == 0 then
                                suits['Clubs'] = 1
                            end
                        end
                    end
                end

                for i = 1, #scoring_hand do
                    local scoring_card = scoring_hand[i]
                    if scoring_card.facing and not (scoring_card.facing == 'back') and not scoring_card.debuff then
                        local is_wild = SMODS and SMODS.has_any_suit(scoring_card) or scoring_card.ability.name == 'Wild Card'
                        if is_wild then
                            if scoring_card:is_suit('Hearts') and suits['Hearts'] == 0 then
                                suits['Hearts'] = 1
                            elseif scoring_card:is_suit('Diamonds') and suits['Diamonds'] == 0 then
                                suits['Diamonds'] = 1
                            elseif scoring_card:is_suit('Spades') and suits['Spades'] == 0 then
                                suits['Spades'] = 1
                            elseif scoring_card:is_suit('Clubs') and suits['Clubs'] == 0 then
                                suits['Clubs'] = 1
                            end
                        end
                    end
                end
                
                local unique_suits = suits['Hearts'] + suits['Diamonds'] + suits['Spades'] + suits['Clubs']
                if unique_suits >= 3 then
                    local val = card.ability.x_mult or 3
                    if val <= 1 then val = 3 end
                    x_mult = val
                end
            end
            card.joker_display_values.x_mult = x_mult
        end
    }

    jd_def["j_bloodstone"] = {
        text = {
            { text = "Red Seal", colour = G.C.RED, scale = 0.35 }
        },
        reminder_text = {
            { text = "(" },
            { ref_table = "card.joker_display_values", ref_value = "odds", colour = G.C.GREEN },
            { text = ") " },
            { ref_table = "card.joker_display_values", ref_value = "localized_text", colour = lighten(G.C.SUITS["Hearts"], 0.35) },
        },
        calc_function = function(card)
            local odds_val = 3
            if card.ability and card.ability.extra and card.ability.extra.odds then
                odds_val = card.ability.extra.odds
            end
            card.joker_display_values.odds = localize { type = 'variable', key = "jdis_odds", vars = { (G.GAME and G.GAME.probabilities.normal or 1), odds_val } }
            card.joker_display_values.localized_text = localize("Hearts", 'suits_plural')
        end
    }

    jd_def["j_throwback"] = {
        text = {
            {
                border_nodes = {
                    { text = "X" },
                    { ref_table = "card.joker_display_values", ref_value = "x_mult", retrigger_type = "exp" }
                }
            }
        },
        calc_function = function(card)
            card.joker_display_values.x_mult = 1 + ((G.GAME and G.GAME.tags_gained or 0) * (card.ability.extra or 0.25))
        end
    }

    jd_def["j_swashbuckler"] = {
        text = {
            { text = "+" },
            { ref_table = "card.joker_display_values", ref_value = "mult", retrigger_type = "mult" }
        },
        text_config = { colour = G.C.MULT },
        calc_function = function(card)
            local mult = 0
            if G.jokers then
                for i = 1, #G.jokers.cards do
                    mult = mult + G.jokers.cards[i].sell_cost
                end
            end
            if G.consumeables then
                for i = 1, #G.consumeables.cards do
                    mult = mult + G.consumeables.cards[i].sell_cost
                end
            end
            card.joker_display_values.mult = mult
        end
    }
end
