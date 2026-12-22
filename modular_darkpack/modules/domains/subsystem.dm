SUBSYSTEM_DEF(vampire_domains)
	name = "Vampire Domains"
	wait = 1 MINUTES
	runlevels = RUNLEVEL_GAME
	/// clan type -> /datum/vampire_domain
	var/list/datum/vampire_domain/domains = list()
	/// turf -> /datum/vampire_domain
	var/list/turf_owner = list()
	/// feeder weakref -> (domain or area -> last trespass time)
	var/list/violations = list()
	/// Lazily cached count of claimable turfs.
	var/cached_total_turfs
	/// area -> /datum/area_control
	var/list/area_control_cache = list()
	/// All coteries.
	var/list/datum/vampire_coterie/coteries = list()
	//! this is needed because SSdcs simply wasn't working in testing if you can get it working do so
	var/setup = FALSE

/datum/controller/subsystem/vampire_domains/fire()
	if(!setup)
		seed_roundstart()
	if(!persistence_loaded)
		load_persistence()
	for(var/clan_type in domains)
		var/datum/vampire_domain/domain = domains[clan_type]
		if(!length(domain.turfs))
			continue
		// No living Prince, no growth.
		var/mob/living/carbon/human/prince = domain.get_prince()
		if(!prince || prince.stat == DEAD || !HAS_TRAIT(prince, TRAIT_PRINCE))
			continue
		// Members physically present in their own domain generate influence.
		var/present = 0
		for(var/mob/living/carbon/human/H as anything in get_kindred(domain.clan))
			if(turf_owner[get_turf(H)] == domain)
				present++
		if(present)
			domain.influence += min(present, 3) * 0.1
	// Decay old trespass records.
	for(var/datum/weakref/ref as anything in violations)
		var/list/record = violations[ref]
		for(var/key in record)
			if(world.time - record[key] > DOMAIN_REPEAT_WINDOW)
				record -= key
		if(!length(record))
			violations -= ref

/datum/controller/subsystem/vampire_domains/proc/create_coterie(mob/living/carbon/human/founder, name)
	if(!founder || founder.coterie || !get_domain(founder.get_clan()))
		return null
	return new /datum/vampire_coterie(founder, name)

/datum/controller/subsystem/vampire_domains/proc/get_domain(datum/subsplat/vampire_clan/clan)
	if(!clan)
		return null
	if(!domains[clan.type])
		domains[clan.type] = new /datum/vampire_domain(clan)
	return domains[clan.type]

/datum/controller/subsystem/vampire_domains/proc/get_domain_at(turf/T)
	return T ? turf_owner[T] : null

/datum/controller/subsystem/vampire_domains/proc/is_claimable_turf(turf/T)
	if(!T || T.density || isshuttleturf(T) || T.skip_minimap_rendering)
		return FALSE
	var/area/A = T.loc
	return !A.skip_minimap_rendering

/datum/controller/subsystem/vampire_domains/proc/total_claimable_turfs()
	if(isnull(cached_total_turfs))
		cached_total_turfs = 0
		for(var/area/A as anything in GLOB.areas)
			if(A.skip_minimap_rendering)
				continue
			for(var/turf/T as anything in A.get_turfs_from_all_zlevels())
				if(is_station_level(T.z) && is_claimable_turf(T))
					cached_total_turfs++
	return cached_total_turfs

/// All living kindred, optionally filtered to one clan (pass null for everyone, clanless included).
/datum/controller/subsystem/vampire_domains/proc/get_kindred(datum/subsplat/vampire_clan/clan)
	. = list()
	for(var/mob/living/carbon/human/H as anything in GLOB.alive_player_list)
		if(!ishuman(H) || !get_kindred_splat(H))
			continue
		if(clan && H.get_clan()?.type != clan.type)
			continue
		. += H

/// Establishes a domain for every clan that defines starting_domain_areas and has a member in the round.
/datum/controller/subsystem/vampire_domains/proc/seed_roundstart()
	setup = TRUE
	for(var/datum/subsplat/vampire_clan/clan as anything in GLOB.vampire_clans)
		var/list/area_types = clan.starting_domain_areas
		if(!clan || !length(get_kindred(clan)))
			continue
		establish_domain(clan, area_types, clan.starting_influence)

/*
* One-stop setup for a clan's starting domain: claims every given area outright,
* grants `starting_influence`, then spends that influence expanding outward.
* Can also be called by admins/events mid-round to hand a clan a domain.
*/
/datum/controller/subsystem/vampire_domains/proc/establish_domain(datum/subsplat/vampire_clan/clan, list/area_types, starting_influence = 0)
	var/datum/vampire_domain/domain = get_domain(clan)
	if(!domain)
		return null
	domain.influence += starting_influence
	var/seeded = 0
	for(var/area_type in area_types)
		seeded += seed_area(domain, area_type)
	// Starting areas are free territory and increase the domain budget.
	domain.starting_turfs += seeded
	// Starting influence funds additional expansion around those areas.
	var/expanded = expand_domain(domain, round(starting_influence * DOMAIN_INFLUENCE_TURFS))
	if(seeded + expanded)
		domain.alert_clan("Your clan's domain is established: [seeded] turfs held outright, [expanded] more claimed around them.")
	return domain

/*
* Claims every unowned claimable turf in areas of `area_type` (subtypes included) for `domain`.
* Ignores budget; this is a grant, not a claim. Turfs already held by another clan are left alone.
* Returns the number of turfs added.
*/
/datum/controller/subsystem/vampire_domains/proc/seed_area(datum/vampire_domain/domain, area_type)
	. = 0
	for(var/area/A as anything in GLOB.areas)
		if(!istype(A, area_type))
			continue
		for(var/turf/T as anything in A.get_turfs_from_all_zlevels())
			if(turf_owner[T] || !is_claimable_turf(T))
				continue
			turf_owner[T] = domain
			domain.turfs += T
			.++
	if(.)
		domain.overlay_cache.Cut()

/*
* Spends up to `amount` influence (1 per turf) growing `domain` outward from all of its
* current turfs. Nearest-first BFS. Only takes unowned ground: never contests, never enters
* allied land. If `lock_area` is set the spread stays inside it, otherwise it may cross areas.
* Capped by the domain's available influence. Returns the number of turfs added.
* This is functionally deprecated for players since I think I want it only being done through the table
*/
/datum/controller/subsystem/vampire_domains/proc/expand_domain(datum/vampire_domain/domain, amount, area/lock_area)
	. = 0
	var/remaining = min(amount, domain.available_influence())
	if(remaining <= 0 || !length(domain.turfs))
		return
	var/list/queue = domain.turfs.Copy()
	var/list/seen = list()
	for(var/turf/T as anything in queue)
		seen[T] = TRUE
	var/head = 1
	while(head <= length(queue) && remaining > 0)
		var/turf/current = queue[head++]
		for(var/dir in GLOB.cardinals)
			var/turf/neighbor = get_step(current, dir)
			if(!neighbor || seen[neighbor])
				continue
			seen[neighbor] = TRUE
			if(turf_owner[neighbor] || !is_claimable_turf(neighbor))
				continue
			if(lock_area && neighbor.loc != lock_area)
				continue
			turf_owner[neighbor] = domain
			domain.turfs += neighbor
			queue += neighbor
			remaining--
			.++
			if(remaining <= 0)
				break
	if(.)
		domain.overlay_cache.Cut()

/// True if `T` belongs to `domain` or is cardinally adjacent to one of its turfs.
/datum/controller/subsystem/vampire_domains/proc/touches_domain(turf/T, datum/vampire_domain/domain)
	if(turf_owner[T] == domain)
		return TRUE
	for(var/dir in GLOB.cardinals)
		var/turf/neighbor = get_step(T, dir)
		if(neighbor && turf_owner[neighbor] == domain)
			return TRUE
	return FALSE
/*
* Flood-fills outward from the Prince's turf, restricted to the area they stand in,
* spending the domain's available influence. Nearest turfs are taken first.
*/
/datum/controller/subsystem/vampire_domains/proc/try_claim(mob/living/carbon/human/prince)
	if(!HAS_TRAIT(prince, TRAIT_PRINCE))
		to_chat(prince, span_warning("Only a Prince may claim territory."))
		return FALSE
	var/datum/vampire_domain/domain = get_domain(prince.get_clan())
	var/turf/start = get_turf(prince)
	if(!domain || !is_claimable_turf(start))
		to_chat(prince, span_warning("You can't claim anything here."))
		return FALSE
	var/area/lock_area = start.loc
	var/datum/vampire_domain/start_owner = turf_owner[start]
	var/start_linked = touches_domain(start, domain)
	if(start_owner && start_owner != domain)
		if(start_owner.is_allied_with(domain))
			to_chat(prince, span_warning("This ground belongs to your allies."))
			return FALSE
		if(!start_linked)
			to_chat(prince, span_warning("You can only contest [start_owner.clan.name] ground that borders your own domain."))
			return FALSE
	var/remaining = domain.available_influence()
	if(remaining <= 0)
		to_chat(prince, span_warning("Your clan has no influence left to claim more ground."))
		return FALSE
	var/list/queue = list(start)
	var/list/seen = list()
	var/list/linked = list()
	seen[start] = TRUE
	linked[start] = start_linked
	var/list/to_claim = list()
	var/list/seized = list() // domain -> turf count*
	var/head = 1
	while(head <= length(queue) && remaining > 0)
		var/turf/current = queue[head++]
		var/datum/vampire_domain/owner = turf_owner[current]
		if(owner != domain)
			var/cost = owner ? DOMAIN_CONTEST_COST_MULT : 1
			// Enemy ground can only be entered by a claim that is connected to our domain.
			if(owner && !linked[current])
				continue
			if(cost > remaining)
				continue
			remaining -= cost
			to_claim += current
			if(owner)
				seized[owner] = (seized[owner] || 0) + 1
		for(var/dir in GLOB.cardinals)
			var/turf/neighbor = get_step(current, dir)
			if(!neighbor || seen[neighbor])
				continue
			if(neighbor.loc != lock_area || !is_claimable_turf(neighbor))
				continue
			var/datum/vampire_domain/neighbor_owner = turf_owner[neighbor]
			if(neighbor_owner && neighbor_owner != domain && neighbor_owner.is_allied_with(domain))
				continue
			seen[neighbor] = TRUE
			linked[neighbor] = linked[current] || touches_domain(neighbor, domain)
			queue += neighbor
	if(!length(to_claim))
		to_chat(prince, span_warning("You lack the influence to claim anything here."))
		return FALSE
	var/list/touched = list(domain)
	for(var/turf/T as anything in to_claim)
		var/datum/vampire_domain/previous = turf_owner[T]
		if(previous)
			previous.turfs -= T
			touched |= previous
		turf_owner[T] = domain
		domain.turfs += T
	for(var/datum/vampire_domain/D as anything in touched)
		D.overlay_cache.Cut()
	domain.prince_ref = WEAKREF(prince)
	domain.alert_clan("The Prince has claimed [length(to_claim)] more turfs in [lock_area.name].")
	for(var/datum/vampire_domain/victim as anything in seized)
		victim.alert_clan("[domain.clan.name] has seized [seized[victim]] of your turfs in [lock_area.name]!")
	to_chat(prince, span_notice("Claimed [length(to_claim)] turfs ([domain.available_influence()] influence left)."))
	return TRUE

/// Releases every turf the Prince's domain holds in the area they're standing in.
/datum/controller/subsystem/vampire_domains/proc/release(mob/living/carbon/human/prince)
	if(!HAS_TRAIT(prince, TRAIT_PRINCE))
		return FALSE
	var/datum/vampire_domain/domain = get_domain(prince.get_clan())
	var/area/A = get_area(prince)
	if(!domain || !A)
		return FALSE
	var/released = 0
	for(var/turf/T as anything in domain.turfs.Copy())
		if(T.loc != A)
			continue
		domain.turfs -= T
		turf_owner -= T
		released++
	if(!released)
		return FALSE
	domain.overlay_cache.Cut()
	domain.alert_clan("The Prince has relinquished [released] turfs in [A.name].")
	return TRUE

/datum/controller/subsystem/vampire_domains/proc/propose_alliance(mob/living/carbon/human/prince, mob/living/carbon/human/other_prince)
	if(!HAS_TRAIT(prince, TRAIT_PRINCE) || !HAS_TRAIT(other_prince, TRAIT_PRINCE))
		return FALSE
	var/datum/vampire_domain/ours = get_domain(prince.get_clan())
	var/datum/vampire_domain/theirs = get_domain(other_prince.get_clan())
	if(!ours || !theirs || ours == theirs || ours.is_allied_with(theirs))
		return FALSE
	var/answer = tgui_alert(other_prince, "The Prince of [ours.clan.name] proposes an alliance between your domains. Allies may feed in each other's territory and cannot seize it.", "Alliance", list("Accept", "Decline"), 60 SECONDS)
	if(answer != "Accept")
		to_chat(prince, span_warning("The [theirs.clan.name] Prince declines."))
		return FALSE
	ours.allies |= theirs
	theirs.allies |= ours
	ours.influence += 2
	theirs.influence += 2
	ours.overlay_cache.Cut()
	theirs.overlay_cache.Cut()
	ours.alert_clan("An alliance with [theirs.clan.name] has been sworn.")
	theirs.alert_clan("An alliance with [ours.clan.name] has been sworn.")
	return TRUE

/datum/controller/subsystem/vampire_domains/proc/break_alliance(datum/vampire_domain/ours, datum/vampire_domain/theirs)
	ours.allies -= theirs
	theirs.allies -= ours
	ours.overlay_cache.Cut()
	theirs.overlay_cache.Cut()
	ours.alert_clan("The alliance with [theirs.clan.name] is broken.")
	theirs.alert_clan("The alliance with [ours.clan.name] is broken.")

/*
* Reports feeding in another clan's domain, and tells any Territorial
* kindred whose hunting ground covers this area. Returns TRUE if it was a domain trespass.
*/
/datum/controller/subsystem/vampire_domains/proc/check_feed_violation(mob/living/carbon/human/feeder, mob/living/victim)
	var/turf/T = get_turf(victim)
	var/area/A = get_area(T)
	if(!T || !A)
		return FALSE
	var/datum/vampire_domain/domain = turf_owner[T]
	var/datum/vampire_domain/own = get_domain(feeder.get_clan())
	var/domain_trespass = domain && !(own && domain.is_allied_with(own)) && !domain.has_permit(feeder)
	var/list/territorials = list()
	for(var/mob/living/carbon/human/H as anything in get_kindred(null))
		if(H == feeder || !HAS_TRAIT(H, TRAIT_VAMPIRE_TERRITORIAL))
			continue
		var/datum/quirk/darkpack/territorial/terr = H.get_quirk(/datum/quirk/darkpack/territorial)
		if(terr?.covers(A))
			territorials += H
	if(!domain_trespass && !length(territorials))
		return FALSE
	// Named on a repeat offence in the same place.
	var/datum/weakref/ref = WEAKREF(feeder)
	var/list/record = violations[ref]
	if(!record)
		record = list()
		violations[ref] = record
	var/key = domain || A
	var/last = record[key]
	record[key] = world.time
	var/named = last && (world.time - last) <= DOMAIN_REPEAT_WINDOW
	var/who = named ? feeder.real_name : "Someone"
	if(domain_trespass)
		domain.alert_clan("[who] has fed in [A.name] without the Prince's leave.")
		if(named)
			domain.influence += 1
	for(var/mob/living/carbon/human/H as anything in territorials)
		to_chat(H, span_userdanger("[who] is feeding on your hunting grounds in [A.name]!"))
	return domain_trespass

/// Prince grants a temporary feeding permit to a specific kindred.
/datum/controller/subsystem/vampire_domains/proc/grant_permit(mob/living/carbon/human/prince, mob/living/carbon/human/guest)
	if(!HAS_TRAIT(prince, TRAIT_PRINCE))
		return FALSE
	var/datum/vampire_domain/domain = get_domain(prince.get_clan())
	if(!domain)
		return FALSE
	domain.feed_permits[WEAKREF(guest)] = world.time + DOMAIN_PERMIT_DURATION
	to_chat(guest, span_notice("Prince [prince.real_name] grants you leave to feed in the [domain.clan.name] domain for a time."))
	return TRUE

/*
* Transparent overlay matching the minimap's crop and scale, with this domain's turfs
* tinted in the clan colour. `highlight` brightens it (used for hovered/allied domains).
*/
/datum/controller/subsystem/vampire_domains/proc/build_overlay(datum/vampire_domain/domain, datum/minimap/minimap, highlight = FALSE)
	var/cache_key = "[minimap.z]-[highlight]"
	if(cache_key in domain.overlay_cache)
		return domain.overlay_cache[cache_key]
	var/icon/overlay = icon('icons/ui_icons/minimap/minimap.dmi')
	overlay.Blend(rgb(255, 255, 255, 0), ICON_MULTIPLY) // wipe to fully transparent*
	var/list/rgb_list = rgb2num(domain.clan.domain_color || "#ffffff")
	var/tint = rgb(rgb_list[1], rgb_list[2], rgb_list[3], highlight ? 140 : 80)
	var/max_x = minimap.min_x + 1
	var/max_y = minimap.min_y + 1
	for(var/turf/T as anything in domain.turfs)
		if(T.z != minimap.z)
			continue
		overlay.DrawBox(tint, T.x, T.y)
		max_x = max(max_x, T.x)
		max_y = max(max_y, T.y)
	overlay.Crop(minimap.min_x, minimap.min_y, max_x, max_y)
	overlay.Scale(overlay.Width() * MINIMAP_PIXEL_MULTIPLIER, overlay.Height() * MINIMAP_PIXEL_MULTIPLIER)
	domain.overlay_cache[cache_key] = overlay
	return overlay

/*
* For the minimap display's hover handler. `icon_x`/`icon_y` are pixel coords inside the
* displayed minimap icon. Returns list("text", "primary", "allies") or null if unclaimed.
*/
/datum/controller/subsystem/vampire_domains/proc/get_hover_info(datum/minimap/minimap, icon_x, icon_y)
	var/world_x = minimap.min_x + FLOOR(icon_x / MINIMAP_PIXEL_MULTIPLIER, 1)
	var/world_y = minimap.min_y + FLOOR(icon_y / MINIMAP_PIXEL_MULTIPLIER, 1)
	var/turf/T = locate(world_x, world_y, minimap.z)
	var/datum/vampire_domain/domain = get_domain_at(T)
	if(!domain)
		return null
	var/list/ally_names = list()
	for(var/datum/vampire_domain/ally as anything in domain.allies)
		ally_names += ally.clan.name
	var/text = ": Domain of [domain.clan.name]"
	if(length(ally_names))
		text += " (allied: [english_list(ally_names)])"
	return list("text" = text, "primary" = domain, "allies" = domain.allies.Copy())


/// Claims as many of `wanted` as the Prince's domain can afford. Returns turfs gained.
/datum/controller/subsystem/vampire_domains/proc/claim_turf_list(mob/living/carbon/human/prince, list/turf/wanted)
	. = 0
	if(!HAS_TRAIT(prince, TRAIT_PRINCE))
		return
	var/datum/vampire_domain/domain = get_domain(prince.get_clan())
	if(!domain)
		return
	var/remaining = domain.available_influence()
	if(remaining <= 0)
		to_chat(prince, span_warning("Your clan has no influence left to claim more ground."))
		return

	var/list/to_claim = list()
	var/list/claim_set = list()
	var/list/contested = list()
	// Pass 1: unowned ground, 1 each, no connection needed (same as try_claim).
	for(var/turf/T as anything in wanted)
		if(remaining <= 0)
			break
		if(claim_set[T] || !is_claimable_turf(T))
			continue
		var/datum/vampire_domain/owner = turf_owner[T]
		if(owner == domain)
			continue
		if(owner)
			if(!owner.is_allied_with(domain))
				contested |= T
			continue
		to_claim += T
		claim_set[T] = TRUE
		remaining--

	// Pass 2: enemy ground. Must border our land (including what pass 1 just took); costs extra.
	var/list/seized = list()
	var/progress = TRUE
	while(progress && length(contested) && remaining >= DOMAIN_CONTEST_COST_MULT)
		progress = FALSE
		for(var/turf/T as anything in contested.Copy())
			if(remaining < DOMAIN_CONTEST_COST_MULT)
				break
			var/connected = FALSE
			for(var/dir in GLOB.cardinals)
				var/turf/neighbor = get_step(T, dir)
				if(neighbor && (turf_owner[neighbor] == domain || claim_set[neighbor]))
					connected = TRUE
					break
			if(!connected)
				continue
			contested -= T
			remaining -= DOMAIN_CONTEST_COST_MULT
			to_claim += T
			claim_set[T] = TRUE
			var/datum/vampire_domain/victim = turf_owner[T]
			seized[victim] = (seized[victim] || 0) + 1
			progress = TRUE

	if(!length(to_claim))
		to_chat(prince, span_warning("You can't claim anything there: not enough influence, or enemy ground that doesn't border yours."))
		return

	var/list/touched = list(domain)
	for(var/turf/T as anything in to_claim)
		var/datum/vampire_domain/previous = turf_owner[T]
		if(previous)
			previous.turfs -= T
			touched |= previous
		turf_owner[T] = domain
		domain.turfs += T
	for(var/datum/vampire_domain/D as anything in touched)
		D.overlay_cache.Cut()
	domain.prince_ref = WEAKREF(prince)
	domain.alert_clan("The Prince has claimed [length(to_claim)] more turfs.")
	for(var/datum/vampire_domain/victim as anything in seized)
		victim.alert_clan("[domain.clan.name] has seized [seized[victim]] of your turfs!")
	to_chat(prince, span_notice("Claimed [length(to_claim)] turfs ([domain.available_influence()] influence left)."))
	return length(to_claim)

/// Gives up any of `targets` the Prince's own domain holds. Returns turfs released.
/datum/controller/subsystem/vampire_domains/proc/release_turf_list(mob/living/carbon/human/prince, list/turf/targets)
	. = 0
	if(!HAS_TRAIT(prince, TRAIT_PRINCE))
		return
	var/datum/vampire_domain/domain = get_domain(prince.get_clan())
	if(!domain)
		return
	for(var/turf/T as anything in targets)
		if(turf_owner[T] != domain)
			continue
		domain.turfs -= T
		turf_owner -= T
		.++
	if(!.)
		return
	domain.overlay_cache.Cut()
	domain.alert_clan("The Prince has relinquished [.] turfs.")
	to_chat(prince, span_notice("Released [.] turfs."))

/*
 * Returns the cash skimmed; the CALLER should subtract it from the shop's take.
 * Shops owned by the controlling clan or its allies pay nothing.
 */
/datum/controller/subsystem/vampire_domains/proc/skim_sale(obj/structure/retail/shop, price)
	. = 0
	var/area/A = get_area(shop)
	var/datum/area_control/ctl = get_area_control(A)
	var/datum/vampire_domain/D = ctl?.controller
	if(!D || price <= 0)
		return
	if(ishuman(shop.my_owner))
		var/mob/living/carbon/human/owner = shop.my_owner
		var/datum/vampire_domain/owners_domain = get_domain(owner.get_clan())
		if(owners_domain && D.is_allied_with(owners_domain))
			return
	var/strength = get_control_strength(A, D)
	var/rate = DOMAIN_RETAIL_CUT_BASE + (DOMAIN_RETAIL_CUT_MAX - DOMAIN_RETAIL_CUT_BASE) * (strength || 0)
	var/datum/vampire_coterie/coterie = coterie_for_area(A, D)
	if(coterie)
		rate *= coterie.get_retail_multiplier(A)
	var/cut = round(price * rate, 1)
	if(cut <= 0)
		return
	var/coterie_part = 0
	if(coterie)
		coterie_part = round(cut * min(coterie.lien * COTERIE_LIEN_TRIBUTE_SHARE, 0.5), 1)
		coterie.treasury += coterie_part
	D.treasury += cut - coterie_part
	D.tribute_total += cut
	D.influence += min(cut / DOMAIN_CASH_PER_INFLUENCE, DOMAIN_TRIBUTE_INFLUENCE_CAP)
	shop.tribute_paid += cut
	return cut

/*
 * Extra hunting dice for `H` in `A`. Add to the `bonus` arg of the hunt roll.
 * +1 for hunting in ground your clan (or an ally) controls, +1 more at 75% control,
 * plus any Chasse merit from a coterie that has designated the area.
 */
/datum/controller/subsystem/vampire_domains/proc/get_hunt_bonus(mob/living/carbon/human/H, area/A, resonance)
	. = 0
	var/datum/vampire_domain/D = get_domain(H.get_clan())
	var/strength = get_control_strength(A, D)
	if(isnull(strength))
		return
	.++
	if(!isnull(get_control_strength(A, D, 0.75)))
		.++
	var/datum/vampire_coterie/coterie = H.coterie
	if(coterie && (A in coterie.designated_areas))
		. += coterie.get_hunt_bonus(H, A, resonance)

/// Dice for peaceful/social/investigative rolls in a designated area (the Lien trait).
/datum/controller/subsystem/vampire_domains/proc/get_lien_bonus(mob/living/carbon/human/H, area/A)
	var/datum/vampire_coterie/coterie = H.coterie
	if(!coterie || !(A in coterie.designated_areas))
		return 0
	if(!coterie.holds_area(A))
		return 0
	return coterie.lien

/// The coterie (if any) that designated `A` and still has a member clan backing the controller.
/datum/controller/subsystem/vampire_domains/proc/coterie_for_area(area/A, datum/vampire_domain/controller)
	for(var/datum/vampire_coterie/C as anything in coteries)
		if((A in C.designated_areas) && C.holds_area(A, controller))
			return C
	return null

/datum/controller/subsystem/vampire_domains/proc/get_area_control(area/A)
	if(!A)
		return null
	var/datum/area_control/ctl = area_control_cache[A]
	if(!ctl)
		ctl = new
		ctl.area = A
		area_control_cache[A] = ctl
	if(world.time - ctl.computed_at >= DOMAIN_CONTROL_CACHE_TTL)
		ctl.recompute()
	return ctl

/*
 * How strongly `D` (or one of its allies) controls `A`.
 * Returns null if it doesn't control the area at `min_share`,
 * otherwise 0-1 (0 = just over min_share, 1 = total control).
 * Every buff calls this with its own min_share, so a strong buff can demand 0.75
 * while the basic ones use the default 0.5.
 */
/datum/controller/subsystem/vampire_domains/proc/get_control_strength(area/A, datum/vampire_domain/D, min_share = DOMAIN_CONTROL_THRESHOLD)
	if(!D)
		return null
	var/datum/area_control/ctl = get_area_control(A)
	if(!ctl?.controller || !D.is_allied_with(ctl.controller))
		return null
	min_share = max(min_share, DOMAIN_CONTROL_THRESHOLD)
	if(ctl.share < min_share)
		return null
	return clamp((ctl.share - min_share) / max(1 - min_share, 0.01), 0, 1)
