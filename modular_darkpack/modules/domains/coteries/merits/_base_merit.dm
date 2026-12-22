GLOBAL_LIST_EMPTY(coterie_merit_singletons)

/proc/SScoterie_merits_get(type)
	if(!GLOB.coterie_merit_singletons[type])
		GLOB.coterie_merit_singletons[type] = new type
	return GLOB.coterie_merit_singletons[type]

/// Every buyable merit/flaw typepath (abstract parents excluded). `flaws` = TRUE for flaws only, FALSE for merits only, null for both.
/proc/coterie_merit_catalog(flaws, category)
	var/static/list/catalog
	if(!catalog)
		catalog = list()
		for(var/type in subtypesof(/datum/coterie_merit))
			var/datum/coterie_merit/M = type
			if(type == initial(M.abstract_type))
				continue
			catalog += type
	. = list()
	for(var/type in catalog)
		var/datum/coterie_merit/M = type
		if(!isnull(flaws) && !!initial(M.flaw) != !!flaws)
			continue
		if(category && initial(M.category) != category)
			continue
		. += type

/datum/coterie_merit
	/// The type that is NOT buyable because it only exists to hold shared vars. Children inherit this
	/// value, so each grouping parent re-declares it as itself (a child is buyable when type != abstract_type).
	abstract_type = /datum/coterie_merit

	var/name = "merit"
	var/desc = ""
	var/dots = 1
	/// TRUE = a flaw: refunds `dots` to the pool instead of costing them.
	var/flaw = FALSE
	/// COTERIE_CAT_*. Chasse/Lien/Portillon merits need a dot in that trait (see COTERIE_MERITS_NEED_TRAIT).
	var/category = COTERIE_CAT_GENERAL
	/// Wiki temperament tags. Flavour/UI only.
	var/list/temperaments = list()
	/// Area typepaths this merit works in. Empty = anywhere designated.
	var/list/area_types = list()
	/// TRUE = works anywhere, not just inside a designated, held area (Bullies, Targeted, clan merits...).
	var/area_independent = FALSE
	var/retail_mult = 1
	/// Legacy shorthand: extra hunting dice. Folded into dice_mods[COTERIE_ROLL_HUNT] on New().
	var/hunt_bonus = 0
	/// Lowercase predator names the hunting bonus is limited to. Empty = any predator.
	var/list/hunt_predators = list()
	/// roll tag -> dice (negative = penalty). Read via /datum/vampire_coterie/proc/get_dice_mod().
	var/list/dice_mods = list()
	/// roll tag -> list of subtags that are exempt from that mod (Bullies exempts Intimidation).
	var/list/dice_exempt = list()
	/// roll tag -> difficulty change (negative = easier). Read via get_difficulty_mod().
	var/list/difficulty_mods = list()
	/// COTERIE_FX_* flags. Read via has_effect().
	var/list/effect_flags = list()
	/// Only available to coteries with a cult (coterie.has_cult).
	var/cult_linked = FALSE
	/// Hunting dice only apply when the coterie's chosen On Tap resonance is being sought.
	var/resonance_gated = FALSE
	/// Merits sharing a group are mutually exclusive (the rank variants of Bolt Holes / On Tap).
	var/group
	/// Clan merits: clan typepaths (subtypes count) of which at least one member must be in the coterie.
	var/list/required_clans
	/// Clan merits: wiki clan name, for messages.
	var/clan_label
	/// TRUE = defined but not buyable (hidden from the catalog).
	var/disabled = FALSE
	/// Clan merits: uses per session. 0 = passive/unlimited.
	var/uses_per_session = 0

/datum/coterie_merit/New()
	. = ..()
	if(hunt_bonus)
		dice_mods[COTERIE_ROLL_HUNT] = (dice_mods[COTERIE_ROLL_HUNT] || 0) + hunt_bonus

/datum/coterie_merit/proc/fits_area(area/A)
	if(!length(area_types))
		return TRUE
	for(var/type in area_types)
		if(istype(A, type))
			return TRUE
	return FALSE

/// `in_domain` = the area is designated by the coterie and still held.
/datum/coterie_merit/proc/applies_to(area/A, in_domain)
	if(area_independent)
		return TRUE
	return in_domain && fits_area(A)

/datum/coterie_merit/proc/matches_predator(predator)
	if(!length(hunt_predators) || isnull(predator))
		return TRUE
	return (predator in hunt_predators)
