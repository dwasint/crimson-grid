/mob/living/carbon/human
	/// Set/cleared only by /datum/vampire_coterie add/remove_member.
	var/datum/vampire_coterie/coterie

/datum/vampire_coterie
	var/name = "Unnamed Coterie"
	var/datum/weakref/leader
	var/list/datum/weakref/members = list()
	/// Dots members chip in from their own advantage dots.
	var/contributed_dots = 0
	/// Optional rule from the wiki: extra starting dots for older coteries.
	var/bonus_dots = 0
	// Domain traits (wiki: Chasse = size/feeding value, Lien = integration, Portillon = security).
	var/chasse = 0
	var/lien = 0
	var/portillon = 0
	/// area -> TRUE. Capped by Chasse.
	var/list/area/designated_areas = list()
	/// merit type -> TRUE
	var/list/datum/coterie_merit/merits = list()
	/// flaw type -> TRUE (each flaw refunds its dots to the pool)
	var/list/datum/coterie_merit/flaws = list()
	var/treasury = 0
	/// REF(member) -> list("name", "clan", "icon" = base64, "taken" = world.time). Snapshot at join, refreshed manually.
	var/list/cards = list()
	/// REF(member) -> world.time before which a card refresh is refused.
	var/list/card_cooldowns = list()
	/// REF(invitee) -> world.time their invitation expires (also blocks duplicate invites).
	var/list/pending_invites = list()
	/// Opted in to being saved per map and restored next round (leader toggles in the menu).
	var/persistent = FALSE
	/// ckey -> "[clan type]" for everyone who belongs to this persistent coterie, present or not.
	/// Counts toward the dot pool so one absent member can't shrink the coterie's spending.
	var/list/roster = list()
	/// Who leads when they're present. Survives rounds.
	var/leader_ckey
	/// Stable id for a persistent coterie; characters point at it through their coterie_id preference.
	var/id

/datum/vampire_coterie/New(mob/living/carbon/human/founder, name)
	if(name)
		src.name = name
	SSvampire_domains.coteries += src
	if(founder)
		add_member(founder)
		set_leader(founder)

/datum/vampire_coterie/proc/set_leader(mob/living/carbon/human/H)
	leader = WEAKREF(H)
	leader_ckey = H.ckey

/datum/vampire_coterie/Destroy()
	for(var/mob/living/carbon/human/H as anything in get_members())
		H.coterie = null
	SSvampire_domains.coteries -= src
	return ..()

/datum/vampire_coterie/proc/get_members()
	. = list()
	for(var/datum/weakref/ref as anything in members)
		var/mob/living/carbon/human/H = ref.resolve()
		if(H)
			. += H

/datum/vampire_coterie/proc/get_leader()
	RETURN_TYPE(/mob/living/carbon/human)
	return leader?.resolve()

/datum/vampire_coterie/proc/add_member(mob/living/carbon/human/H)
	if(!H || H.coterie)
		return FALSE
	members += WEAKREF(H)
	H.coterie = src
	snapshot_card(H)
	if(H.ckey)
		// One coterie at a time: joining this one drops the ckey from every other roster.
		for(var/datum/vampire_coterie/other as anything in SSvampire_domains.coteries)
			if(other != src)
				other.roster -= H.ckey
		if(persistent)
			roster[H.ckey] = "[H.get_clan()?.type]"
	// Joining a persistent coterie links the character to it; joining any other clears a stale link.
	H.set_coterie_pref(persistent ? id : "")
	return TRUE

/// Why `H` can't join right now, or null if they can. Every member's clan must be allied
/// with (or be the same as) the newcomer's clan: pairwise, since alliances aren't transitive.
/datum/vampire_coterie/proc/join_block_reason(mob/living/carbon/human/H)
	if(H.coterie)
		return "already in a coterie"
	var/datum/vampire_domain/theirs = SSvampire_domains.get_domain(H.get_clan())
	if(!theirs)
		return "has no clan"
	for(var/mob/living/carbon/human/member as anything in get_members())
		var/datum/vampire_domain/mine = SSvampire_domains.get_domain(member.get_clan())
		if(!mine || !mine.is_allied_with(theirs))
			return "[theirs.clan.name] is not allied with [mine?.clan.name || "a member's clan"]"
	return null

/// `forget` = FALSE for non-voluntary absences (gibbed, cryo'd): they stay on a persistent roster.
/datum/vampire_coterie/proc/remove_member(mob/living/carbon/human/H, reason, forget = TRUE)
	// Wiki: backgrounds belong to the coterie; a leaver takes nothing with them.
	var/was_leader = (H == get_leader())
	for(var/datum/weakref/ref as anything in members)
		if(ref.resolve() == H)
			members -= ref
	cards -= REF(H)
	card_cooldowns -= REF(H)
	H.coterie = null
	if(forget && H.ckey)
		roster -= H.ckey
	if(forget)
		H.set_coterie_pref("")
	if(reason)
		to_chat(H, span_warning("You are no longer part of [name]: [reason]."))
	var/list/remaining = get_members()
	if(!length(remaining))
		// A persistent coterie with people on its roster sleeps until one of them shows up.
		if(!persistent || !length(roster))
			qdel(src)
		return
	if(was_leader && forget)
		set_leader(remaining[1])
		to_chat(remaining[1], span_notice("You now lead [name]."))
	rebalance()
	SStgui.update_uis(GLOB.coterie_menu)

/// Snapshot how `H` looks right now. Done on join; afterwards only on request.
/datum/vampire_coterie/proc/snapshot_card(mob/living/carbon/human/H)
	var/icon/flat = getFlatIcon(H, SOUTH, no_anim = TRUE)
	cards[REF(H)] = list(
		"name" = H.real_name,
		"clan" = H.get_clan()?.name || "Clanless",
		"icon" = flat ? icon2base64(flat) : null,
		"taken" = world.time,
	)

/// Members lost their dots: shed spending until the pool balances again.
/datum/vampire_coterie/proc/rebalance()
	var/guard = 50
	while(pool_free() < 0 && guard--)
		if(portillon)
			portillon--
		else if(lien)
			lien--
		else if(length(merits))
			merits -= merits[length(merits)]
		else if(chasse)
			chasse--
		else
			break
	while(length(designated_areas) > max_areas())
		designated_areas.Cut(length(designated_areas), length(designated_areas) + 1)

/// An alliance broke. If it split this coterie, the smaller side goes (ties: not the leader's side).
/datum/vampire_coterie/proc/on_alliance_broken(datum/vampire_domain/ours, datum/vampire_domain/theirs)
	var/list/side_a = list()
	var/list/side_b = list()
	for(var/mob/living/carbon/human/H as anything in get_members())
		var/datum/vampire_domain/D = SSvampire_domains.get_domain(H.get_clan())
		if(D == ours)
			side_a += H
		else if(D == theirs)
			side_b += H
	if(!length(side_a) || !length(side_b))
		return
	var/mob/living/carbon/human/boss = get_leader()
	var/list/evict
	if(boss in side_a)
		evict = side_b
	else if(boss in side_b)
		evict = side_a
	else
		evict = (length(side_a) > length(side_b)) ? side_b : side_a
	for(var/mob/living/carbon/human/H as anything in evict)
		remove_member(H, "your clan's alliance was broken")

/// Free dots + contributed dots.
/datum/vampire_coterie/proc/pool_total()
	// A persistent coterie is sized by its whole roster, not whoever is online this round.
	var/count = persistent ? max(length(roster), length(members)) : length(members)
	var/free = count * COTERIE_BASE_FREE_DOTS
	if(count <= 3)
		free += count // wiki: small groups may start with two free dots each
	return free + contributed_dots + bonus_dots

/datum/vampire_coterie/proc/pool_spent()
	. = chasse + lien + portillon
	for(var/type in merits)
		var/datum/coterie_merit/M = SScoterie_merits_get(type)
		. += M.dots
	for(var/type in flaws)
		var/datum/coterie_merit/F = SScoterie_merits_get(type)
		. -= F.dots

/datum/vampire_coterie/proc/pool_free()
	return pool_total() - pool_spent()

/datum/vampire_coterie/proc/buy_trait(trait, dots = 1)
	if(!(trait in list("chasse", "lien", "portillon")) || dots < 1 || dots > pool_free())
		return FALSE
	var/current = vars[trait]
	if(current + dots > COTERIE_MAX_TRAIT)
		return FALSE
	vars[trait] = current + dots
	return TRUE

/datum/vampire_coterie/proc/lower_trait(trait)
	if(!(trait in list("chasse", "lien", "portillon")) || !vars[trait])
		return FALSE
	if(trait == "chasse" && length(designated_areas) > chasse - 1)
		return FALSE // release an area first
	vars[trait]--
	return TRUE

/datum/vampire_coterie/proc/drop_merit(merit_type)
	var/datum/coterie_merit/M = SScoterie_merits_get(merit_type)
	if(!M)
		return FALSE
	if(merit_type in merits)
		merits -= merit_type
		return TRUE
	if(merit_type in flaws)
		if(M.dots > pool_free()) // dropping a flaw un-refunds its dots
			return FALSE
		flaws -= merit_type
		return TRUE
	return FALSE

/datum/vampire_coterie/proc/buy_merit(merit_type)
	var/datum/coterie_merit/M = SScoterie_merits_get(merit_type)
	if(!M || (merit_type in merits) || (merit_type in flaws))
		return FALSE
	if(!M.flaw && M.dots > pool_free())
		return FALSE
	if(M.flaw)
		flaws[merit_type] = TRUE
	else
		merits[merit_type] = TRUE
	return TRUE

/// Wiki: Chasse sets the size of the domain; 1 designated area per Chasse dot.
/datum/vampire_coterie/proc/max_areas()
	return chasse

/// A coterie holds an area when a member's clan (or ally) controls it at the threshold.
/datum/vampire_coterie/proc/holds_area(area/A, datum/vampire_domain/controller)
	var/datum/area_control/ctl = SSvampire_domains.get_area_control(A)
	if(!ctl?.controller)
		return FALSE
	if(controller && ctl.controller != controller)
		return FALSE
	for(var/mob/living/carbon/human/H as anything in get_members())
		var/datum/vampire_domain/mine = SSvampire_domains.get_domain(H.get_clan())
		if(mine && mine.is_allied_with(ctl.controller))
			return TRUE
	return FALSE

/datum/vampire_coterie/proc/designate_area(mob/living/carbon/human/user, area/A)
	if(user != get_leader())
		to_chat(user, span_warning("Only the coterie's leader can stake out ground."))
		return FALSE
	if(A in designated_areas)
		return FALSE
	if(length(designated_areas) >= max_areas())
		to_chat(user, span_warning("Your Chasse can't cover more ground. Release an area or buy another dot."))
		return FALSE
	if(!holds_area(A))
		to_chat(user, span_warning("No clan in your coterie controls enough of [A.name] to stake it."))
		return FALSE
	designated_areas[A] = TRUE
	to_chat(user, span_notice("[A.name] is now your coterie's domain."))
	return TRUE

/datum/vampire_coterie/proc/release_area(area/A)
	designated_areas -= A

/// Multiplier on retail tribute in `A` from merits like Marketplace.
/datum/vampire_coterie/proc/get_retail_multiplier(area/A)
	. = 1
	for(var/type in merits)
		var/datum/coterie_merit/M = SScoterie_merits_get(type)
		if(M.fits_area(A))
			. *= M.retail_mult

/datum/vampire_coterie/proc/get_hunt_bonus(mob/living/carbon/human/H, area/A)
	. = 0
	for(var/type in merits)
		var/datum/coterie_merit/M = SScoterie_merits_get(type)
		if(M.fits_area(A))
			. += M.hunt_bonus

/// Weekly-style upkeep for the Territorial flaw etc. Call from SSvampire_domains.fire() if wanted.
/datum/vampire_coterie/proc/prune_lost_areas()
	for(var/area/A as anything in designated_areas)
		if(!holds_area(A))
			designated_areas -= A

/// Prince verb: see how the area you stand in is split.
/mob/living/carbon/human/proc/prince_survey_area()
	set name = "Survey Control"
	set desc = "See who controls the area you are standing in."
	set category = "Kindred"
	var/area/A = get_area(src)
	var/datum/area_control/ctl = SSvampire_domains.get_area_control(A)
	if(!ctl || !ctl.total)
		to_chat(src, span_warning("Nothing here can be claimed."))
		return
	var/list/lines = list()
	for(var/datum/vampire_domain/D as anything in ctl.counts)
		lines += "[D.clan.name]: [round(100 * ctl.counts[D] / ctl.total)]%"
	var/verdict = ctl.controller ? "Controlled by [ctl.controller.clan.name]." : "Contested; nobody holds [DOMAIN_CONTROL_THRESHOLD * 100]%."
	to_chat(src, span_notice("<b>[A.name]</b>: [verdict] [english_list(lines, "unclaimed")]"))
