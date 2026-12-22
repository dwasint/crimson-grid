/datum/coterie_merit/clan
	abstract_type = /datum/coterie_merit/clan
	category = COTERIE_CAT_CLAN
	area_independent = TRUE
	uses_per_session = COTERIE_ONCE_PER_SESSION

/datum/coterie_merit/clan/call_to_purpose
	name = "Call to Purpose"
	desc = "Banu Haqim: once per session, motivate a teammate to gain a Willpower point effect."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/banu_haqim)
	clan_label = "Banu Haqim"

/datum/coterie_merit/clan/boot_and_rally
	name = "Boot and Rally"
	desc = "Brujah: once per session, a coterie mate rerolls all regular dice on a failed Physical test."
	dots = 1
	required_clans = list(/datum/subsplat/vampire_clan/brujah, /datum/subsplat/vampire_clan/true_brujah)
	clan_label = "Brujah"

/datum/coterie_merit/clan/pack_tactics
	name = "Pack Tactics"
	desc = "Gangrel: +1 die to Brawl or Melee while the coterie fights together."
	dots = 3
	required_clans = list(/datum/subsplat/vampire_clan/gangrel)
	clan_label = "Gangrel"
	uses_per_session = 0
	dice_mods = list(COTERIE_ROLL_PACK_COMBAT = 1)

/datum/coterie_merit/clan/ars_moriendi
	name = "Ars Moriendi"
	desc = "Hecata: once per session, mask a killed person's corpse."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/giovanni, /datum/subsplat/vampire_clan/cappadocian, /datum/subsplat/vampire_clan/samedi, /datum/subsplat/vampire_clan/nagaraja)
	clan_label = "Hecata"

/datum/coterie_merit/clan/at_any_cost
	name = "At Any Cost"
	desc = "Lasombra: once per session, +2 successes on a roll; the result counts as a Messy Critical."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/lasombra)
	clan_label = "Lasombra"

/datum/coterie_merit/clan/everything_is_connected
	name = "Everything is Connected"
	desc = "Malkavian: once per session, substitute a skill on an information test."
	dots = 3
	required_clans = list(/datum/subsplat/vampire_clan/malkavian)
	clan_label = "Malkavian"

/datum/coterie_merit/clan/discerning
	name = "Discerning"
	desc = "Ministry: once per session, learn a Storyteller character's wants after a coterie member has spoken to them."
	dots = 1
	required_clans = list(/datum/subsplat/vampire_clan/setite)
	clan_label = "Ministry"

/datum/coterie_merit/clan/contextual_contact
	name = "Contextual Contact"
	desc = "Nosferatu: once per session, add the highest coterie contact rating to an information test."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/nosferatu)
	clan_label = "Nosferatu"

/datum/coterie_merit/clan/restraint
	name = "Restraint"
	desc = "Salubri: once per session, a member rerolls all Hunger dice for free."
	dots = 3
	required_clans = list(/datum/subsplat/vampire_clan/salubri, /datum/subsplat/vampire_clan/salubri/warrior)
	clan_label = "Salubri"

/datum/coterie_merit/clan/all_access
	name = "All Access"
	desc = "Toreador: once per session, get past the bouncers into a mortal event."
	dots = 1
	required_clans = list(/datum/subsplat/vampire_clan/toreador)
	clan_label = "Toreador"

/datum/coterie_merit/clan/multi_level_lorekeeping
	name = "Multi-Level Lorekeeping"
	desc = "Tremere: once per session, use another member's loresheet."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/tremere)
	clan_label = "Tremere"

/datum/coterie_merit/clan/old_world_hospitality
	name = "Old-World Hospitality"
	desc = "Tzimisce: extra Superficial Willpower recovery while daysleeping in the Tzimisce's haven."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/tzimisce, /datum/subsplat/vampire_clan/old_clan_tzimisce)
	clan_label = "Tzimisce"
	uses_per_session = 0

/datum/coterie_merit/clan/kindred_legacies
	name = "Kindred Legacies"
	desc = "Ventrue: once per session, ask about the history of a vampire the coterie has just met."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/ventrue)
	clan_label = "Ventrue"

/datum/coterie_merit/clan/versatile_vitae
	name = "Versatile Vitae"
	desc = "Caitiff: once per session, let a coterie mate use a Discipline they lack for a scene."
	dots = 2
	required_clans = list(/datum/subsplat/vampire_clan/caitiff)
	clan_label = "Caitiff"
