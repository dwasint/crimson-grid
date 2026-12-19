/datum/controller/subsystem/vampire_domains
	var/persistence_loaded = FALSE
	var/save_counter = 0

/datum/controller/subsystem/vampire_domains/proc/persistence_path()
	return "data/persistent_data/vampire_domains/[sanitize_filename(SSmapping.current_map.map_name)].json"

/datum/controller/subsystem/vampire_domains/proc/clan_by_type(type)
	for(var/datum/subsplat/vampire_clan/clan as anything in GLOB.vampire_clans)
		if(clan.type == type)
			return clan
	return null

/datum/vampire_coterie/proc/set_persistent(new_state)
	persistent = new_state
	roster = list()
	if(!persistent)
		// Opting out: every present character forgets the link.
		for(var/mob/living/carbon/human/H as anything in get_members())
			H.set_coterie_pref("")
		return
	if(!id)
		id = copytext(md5("[name][world.realtime][rand(1, 999999)]"), 1, 13)
	for(var/mob/living/carbon/human/H as anything in get_members())
		if(H.ckey)
			roster[H.ckey] = "[H.get_clan()?.type]"
			H.set_coterie_pref(id)
	leader_ckey = get_leader()?.ckey || leader_ckey

/// A rostered player showed up. Their card is snapshotted fresh by add_member().
/datum/vampire_coterie/proc/restore_member(mob/living/carbon/human/H)
	if(!add_member(H))
		return FALSE
	if(H.ckey == leader_ckey || !get_leader())
		leader = WEAKREF(H)
	to_chat(H, span_notice("You take your place in [name] once more."))
	announce("[H.real_name] ([H.get_clan()?.name]) has returned.")
	GLOB.coterie_menu.update_static_data_for_all_viewers()
	SStgui.update_uis(GLOB.coterie_menu)
	return TRUE

/// Keep roster clans current for anyone online, then serialise.
/datum/vampire_coterie/proc/to_save()
	for(var/mob/living/carbon/human/H as anything in get_members())
		if(H.ckey)
			roster[H.ckey] = "[H.get_clan()?.type]"
	// Staked areas and the treasury are deliberately NOT saved: turf claims reset every
	// round, so both would describe ground and income that no longer exist.
	var/list/merit_types = list()
	for(var/type in merits)
		merit_types += "[type]"
	var/list/flaw_types = list()
	for(var/type in flaws)
		flaw_types += "[type]"
	return list(
		"id" = id,
		"name" = name,
		"leader" = leader_ckey,
		"chasse" = chasse,
		"lien" = lien,
		"portillon" = portillon,
		"merits" = merit_types,
		"flaws" = flaw_types,
		"roster" = roster.Copy(),
	)

/datum/controller/subsystem/vampire_domains/proc/save_persistence()
	// Never write before we've read, or an early save would wipe last round's data.
	if(!persistence_loaded)
		return FALSE
	var/list/coterie_rows = list()
	var/list/alliance_keys = list() // "typeA|typeB" (sorted) -> list(typeA, typeB)
	for(var/datum/vampire_coterie/C as anything in coteries)
		if(!C.persistent || !length(C.roster))
			continue
		var/list/row = C.to_save()
		coterie_rows += list(row)
		var/list/clan_types = list()
		for(var/ckey in C.roster)
			clan_types |= C.roster[ckey]
		for(var/a in clan_types)
			for(var/b in clan_types)
				if(a >= b || a == "null" || b == "null")
					continue
				alliance_keys["[a]|[b]"] = list(a, b)

	for(var/clan_type in domains)
		var/datum/vampire_domain/D = domains[clan_type]
		for(var/datum/vampire_domain/ally as anything in D.allies)
			var/a = "[D.clan.type]"
			var/b = "[ally.clan.type]"
			if(a < b)
				alliance_keys["[a]|[b]"] = list(a, b)
	var/list/out = list(
		"version" = DOMAIN_PERSIST_VERSION,
		"coteries" = coterie_rows,
		"alliances" = alliance_keys.Copy(),
	)
	var/path = persistence_path()
	fdel(path)
	text2file(json_encode(out), path)
	return TRUE

/datum/controller/subsystem/vampire_domains/proc/load_persistence()
	persistence_loaded = TRUE
	var/path = persistence_path()
	if(!fexists(path))
		return
	var/list/data = json_decode(file2text(path))
	if(!islist(data) || data["version"] != DOMAIN_PERSIST_VERSION)
		return

	// Alliances first, so coterie restoration can pass the allied-only check.
	var/list/saved_alliances = data["alliances"]
	for(var/key in saved_alliances)
		var/list/pair = saved_alliances[key]
		if(!islist(pair) || length(pair) != 2)
			continue
		var/datum/subsplat/vampire_clan/clan_a = clan_by_type(text2path(pair[1]))
		var/datum/subsplat/vampire_clan/clan_b = clan_by_type(text2path(pair[2]))
		if(!clan_a || !clan_b || clan_a == clan_b)
			continue
		var/datum/vampire_domain/domain_a = get_domain(clan_a)
		var/datum/vampire_domain/domain_b = get_domain(clan_b)
		// No influence bonus: that's for newly sworn alliances only.
		domain_a.allies |= domain_b
		domain_b.allies |= domain_a
		domain_a.overlay_cache.Cut()
		domain_b.overlay_cache.Cut()

	var/list/catalog = coterie_merit_catalog()
	for(var/list/row as anything in data["coteries"])
		if(!islist(row) || !istext(row["name"]) || !istext(row["id"]))
			continue
		var/datum/vampire_coterie/C = new /datum/vampire_coterie(null, row["name"])
		C.persistent = TRUE
		C.id = row["id"]
		C.leader_ckey = row["leader"]
		C.chasse = clamp(round(row["chasse"] || 0), 0, COTERIE_MAX_TRAIT)
		C.lien = clamp(round(row["lien"] || 0), 0, COTERIE_MAX_TRAIT)
		C.portillon = clamp(round(row["portillon"] || 0), 0, COTERIE_MAX_TRAIT)
		for(var/text in row["merits"])
			var/type = text2path(text)
			if(type in catalog)
				C.merits[type] = TRUE
		for(var/text in row["flaws"])
			var/type = text2path(text)
			if(type in catalog)
				C.flaws[type] = TRUE
		var/list/saved_roster = row["roster"]
		for(var/ckey in saved_roster)
			C.roster[ckey] = saved_roster[ckey]
		// Map changes or edited merit lists can leave a coterie over budget; shed spending
		// rather than load an illegal state.
		C.rebalance()
		if(!length(C.roster))
			qdel(C)

/*
 * Try to put `H` back into the persistent coterie their character points at.
 * Returns TRUE if they're in (or there's nothing to do), FALSE if worth retrying later.
 * Clears the character's link if it can never be honoured (coterie gone, or they were
 * removed from the roster while away).
 */
/datum/controller/subsystem/vampire_domains/proc/try_rejoin_coterie(mob/living/carbon/human/H)
	if(H.coterie || !length(H.coterie_pref_id))
		return TRUE
	// Not loaded yet (we load on the first fire): try again later, don't clear anything.
	if(!persistence_loaded)
		return FALSE
	var/datum/vampire_coterie/target
	for(var/datum/vampire_coterie/C as anything in coteries)
		if(C.persistent && C.id == H.coterie_pref_id)
			target = C
			break
	if(!target || !target.roster[H.ckey])
		H.set_coterie_pref("")
		return TRUE
	// Their clan this round may not be allied with whoever is present, or it may be full.
	// They stay on the roster (so the pool doesn't shrink) and are retried each tick.
	if(target.join_block_reason(H) || length(target.members) >= COTERIE_MAX_MEMBERS)
		return FALSE
	return target.restore_member(H)

/// Call every fire(): catch characters that weren't ready (or allied) when they spawned.
/datum/controller/subsystem/vampire_domains/proc/process_coterie_restoration()
	for(var/mob/living/carbon/human/H as anything in get_kindred(null))
		if(H.ckey && !H.coterie && length(H.coterie_pref_id))
			try_rejoin_coterie(H)


/*
* The preference holds one link per map as "mapname-id,mapname-id".
* Map names are reduced to [A-Za-z0-9_] and ids are hex, so "-" and "," never occur inside
* either part. Only the entry for the current map is read or changed; the rest are kept as is.
*/

/// Current map, safe to embed in the link string.
/proc/coterie_map_key()
	var/static/regex/unsafe = regex(@"[^a-zA-Z0-9_]", "g")
	return unsafe.Replace("[SSmapping.current_map.map_name]", "_")

/// The id stored for `map_key` in `links`, or "" if there isn't one.
/proc/coterie_link_get(links, map_key)
	if(!istext(links))
		return ""
	var/prefix = "[map_key]-"
	for(var/entry in splittext(links, ","))
		if(findtext(entry, prefix) == 1)
			return copytext(entry, length(prefix) + 1)
	return ""

/// `links` with the entry for `map_key` replaced by `id` (or removed if `id` is empty).
/proc/coterie_link_set(links, map_key, id)
	var/list/kept = list()
	var/prefix = "[map_key]-"
	if(istext(links))
		for(var/entry in splittext(links, ","))
			if(length(entry) && findtext(entry, prefix) != 1)
				kept += entry
	if(length(id))
		kept += "[prefix][id]"
	return jointext(kept, ",")

/mob/living/carbon/human
	/// Every map's link, exactly as stored in the preference ("mapname-id,mapname-id").
	var/coterie_links = ""
	/// The id for THIS map, parsed out of coterie_links.
	var/coterie_pref_id = ""

/datum/preference/text/coterie_id
	savefile_key = "coterie_id"
	savefile_identifier = PREFERENCE_CHARACTER
	category = PREFERENCE_CATEGORY_NON_CONTEXTUAL
	maximum_value_length = 512

/datum/preference/text/coterie_id/create_default_value()
	return ""

/datum/preference/text/coterie_id/is_accessible(datum/preferences/preferences)
	. = ..()
	return FALSE // never shown or editable by the player

/// Runs when the character is applied to a mob. Mind and clan usually aren't set yet at this
/// point, so we only record the link and let queue_coterie_rejoin wait until they are.
/datum/preference/text/coterie_id/apply_to_human(mob/living/carbon/human/target, value)
	if(istype(target, /mob/living/carbon/human/dummy) || !length(value))
		return
	target.coterie_links = value
	target.coterie_pref_id = coterie_link_get(value, coterie_map_key())
	if(length(target.coterie_pref_id))
		target.queue_coterie_rejoin()

/// Polls (5s, up to a minute) until the character has a mind, a ckey and a clan, then tries to rejoin.
/mob/living/carbon/human/proc/queue_coterie_rejoin(attempt = 1)
	if(QDELETED(src) || coterie || !length(coterie_pref_id))
		return
	if(!mind || !ckey || !get_clan() || !SSvampire_domains.persistence_loaded)
		if(attempt < 12)
			addtimer(CALLBACK(src, PROC_REF(queue_coterie_rejoin), attempt + 1), 5 SECONDS)
		return // past that, the once-a-minute sweep in fire() still catches them
	SSvampire_domains.try_rejoin_coterie(src)

/// Sets (or, with "", clears) this map's link and saves the whole string if they're online.
/// Links for other maps are left untouched.
/mob/living/carbon/human/proc/set_coterie_pref(id)
	if(coterie_pref_id == id)
		return
	coterie_pref_id = id
	coterie_links = coterie_link_set(coterie_links, coterie_map_key(), id)
	var/datum/preferences/prefs = client?.prefs
	if(!prefs)
		return // offline: the stale link is cleared next time they try to rejoin
	prefs.write_preference(GLOB.preference_entries[/datum/preference/text/coterie_id], coterie_links)
	prefs.save_character()
