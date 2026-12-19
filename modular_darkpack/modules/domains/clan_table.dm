/// Strokes kept on one board; the oldest is dropped past this.
#define CLAN_TABLE_MAX_STROKES 120
/// Points (x/y pairs) in one stroke.
#define CLAN_TABLE_MAX_STROKE_POINTS 300
/// Points across the whole board. Keeps ui_data small.
#define CLAN_TABLE_MAX_TOTAL_POINTS 3000
/// Highest board coordinate accepted. The client upscales the map to ~1000 board units.
#define CLAN_TABLE_BOARD_MAX 4095
/// Cells accepted in one paint_claims call.
#define CLAN_TABLE_MAX_PAINT_BATCH 600
/// How long a proposal blocks the pair while the other Prince answers (tgui_alert is 60s).
#define CLAN_TABLE_ALLIANCE_WAIT (70 SECONDS)
/// Cooldown after a proposal is declined or times out.
#define CLAN_TABLE_ALLIANCE_DECLINE_COOLDOWN (2 MINUTES)


//! TODO Change this to not be a minimap table tbh

/obj/machinery/minimap_table/clan_table
	name = "clan war table"
	desc = "A hologram table showing every claimed street of the city. Sketch plans on it, press a clan's claim, or treat with another Prince."
	/// Station z-levels that have a minimap, ascending. Filled by load_levels().
	var/list/levels = list()
	/// "z" -> list("minimap" = /datum/minimap, "base_b64", "width", "height"). Base image is built once per level.
	var/list/level_data = list()
	/// "z" -> (domain id -> list("icon" = /icon, "image" = base64)). Rebuilt only when a domain's overlay changes.
	var/list/layer_cache = list()
	/// Shared board, all levels (each stroke carries its z). Entry: list("id", "z", "color", "width", "author", "points" = flat x,y list).
	var/list/strokes = list()
	/// stroke id -> ckey of the drawer (never sent to clients).
	var/list/stroke_owners = list()
	/// Number of x/y pairs on the board.
	var/total_points = 0
	/// ckey -> world.time before which another paint is refused.
	var/list/paint_cooldowns = list()
	/// "ourtype>theirtype" -> world.time the pair is blocked until.
	var/list/alliance_pending = list()

/obj/machinery/minimap_table/clan_table/interact(mob/user)
	if(!is_operational || !length(levels))
		return FALSE
	add_fingerprint(user)
	ui_interact(user)
	return TRUE

/obj/machinery/minimap_table/clan_table/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		refresh_layers()
		ui = new(user, src, "ClanTable", name)
		ui.open()
		show_minimap(user)

/obj/machinery/minimap_table/clan_table/ui_status(mob/user, datum/ui_state/state)
	if(!is_operational)
		return UI_CLOSE
	if(isobserver(user))
		return UI_UPDATE
	if(get_dist(src, user) > interactivity_range)
		return UI_CLOSE
	return UI_INTERACTIVE

/obj/machinery/minimap_table/clan_table/ui_close(mob/user)
	. = ..()
	hide_minimap(user)

/obj/machinery/minimap_table/clan_table/show_minimap(mob/user)
	viewers |= user
	begin_processing()

/obj/machinery/minimap_table/clan_table/hide_minimap(mob/user)
	viewers -= user
	if(!length(viewers))
		addtimer(CALLBACK(src, PROC_REF(deactive_without_viewers)), 10 SECONDS, TIMER_OVERRIDE | TIMER_UNIQUE)

/obj/machinery/minimap_table/clan_table/remove_table_huds(datum/hud/hud)
	return

/// While anyone has the window open, notice territory changes made elsewhere (verbs, other tables).
/obj/machinery/minimap_table/clan_table/process(seconds_per_tick)
	if(!length(viewers))
		end_processing()
		return
	if(refresh_layers())
		update_static_data_for_all_viewers()

/// The parent resolves one level (the top one). We also want every level in the stack.
/obj/machinery/minimap_table/clan_table/set_minimap()
	. = ..()
	load_levels()

/obj/machinery/minimap_table/clan_table/proc/load_levels()
	var/list/found = SSmapping.levels_by_trait(target_z_trait)
	if(!length(found))
		return
	found = sortTim(found.Copy(), GLOBAL_PROC_REF(cmp_numeric_asc))
	levels = list()
	level_data = list()
	for(var/z in found)
		var/datum/minimap/level_minimap = get_minimap_for_z(z)
		if(!level_minimap)
			continue
		levels += z
		level_data["[z]"] = list("minimap" = level_minimap, "base_b64" = null, "width" = 0, "height" = 0)

/// Rebuilds cached base64 images for every level. Returns TRUE if anything the client shows changed.
/obj/machinery/minimap_table/clan_table/proc/refresh_layers()
	. = FALSE
	for(var/z in levels)
		var/key = "[z]"
		var/list/data = level_data[key]
		var/datum/minimap/level_minimap = data["minimap"]
		if(isnull(data["base_b64"]))
			var/icon/base = level_minimap.base_map
			if(base)
				data["base_b64"] = icon2base64(base)
				data["width"] = base.Width()
				data["height"] = base.Height()
				. = TRUE
		var/list/cache = layer_cache[key]
		if(!cache)
			cache = list()
			layer_cache[key] = cache
		var/list/seen = list()
		for(var/clan_type in SSvampire_domains.domains)
			var/datum/vampire_domain/domain = SSvampire_domains.domains[clan_type]
			var/id = "[clan_type]"
			seen += id
			// build_overlay only draws turfs on this level; skip domains with none here.
			var/has_turfs = FALSE
			for(var/turf/T as anything in domain.turfs)
				if(T.z == z)
					has_turfs = TRUE
					break
			var/icon/overlay = has_turfs ? SSvampire_domains.build_overlay(domain, level_minimap) : null
			var/list/entry = cache[id]
			// build_overlay hands back the same icon until the domain's cache is Cut(), so this is a cheap change check.
			if(entry && entry["icon"] == overlay)
				continue
			cache[id] = list("icon" = overlay, "image" = overlay ? icon2base64(overlay) : null)
			. = TRUE
		for(var/id in cache.Copy())
			if(!(id in seen))
				cache -= id
				. = TRUE

/obj/machinery/minimap_table/clan_table/proc/user_domain(mob/user)
	if(!ishuman(user))
		return null
	var/mob/living/carbon/human/H = user
	return SSvampire_domains.get_domain(H.get_clan())

/obj/machinery/minimap_table/clan_table/proc/is_prince(mob/user)
	return ishuman(user) && HAS_TRAIT(user, TRAIT_PRINCE) && !isnull(user_domain(user))

/obj/machinery/minimap_table/clan_table/proc/can_draw(mob/user)
	return ishuman(user) && !isnull(get_kindred_splat(user))

/obj/machinery/minimap_table/clan_table/proc/domain_from_id(id)
	if(!istext(id))
		return null
	for(var/clan_type in SSvampire_domains.domains)
		if("[clan_type]" == id)
			return SSvampire_domains.domains[clan_type]
	return null

/obj/machinery/minimap_table/clan_table/proc/valid_color(color)
	if(!istext(color))
		return FALSE
	var/static/regex/hex_color = regex(@"^#[0-9a-fA-F]{6}$")
	return hex_color.Find(color) ? TRUE : FALSE

/obj/machinery/minimap_table/clan_table/proc/valid_stroke_id(id)
	if(!istext(id))
		return FALSE
	var/static/regex/stroke_id = regex(@"^[a-z0-9]{4,24}$")
	return stroke_id.Find(id) ? TRUE : FALSE

/obj/machinery/minimap_table/clan_table/ui_static_data(mob/user)
	. = list()
	var/list/out = list()
	var/index = 0
	for(var/z in levels)
		index++
		var/key = "[z]"
		var/list/data = level_data[key]
		var/datum/minimap/level_minimap = data["minimap"]
		var/list/layers = list()
		var/list/cache = layer_cache[key]
		for(var/id in cache)
			var/image = cache[id]["image"]
			if(image)
				layers += list(list("id" = id, "image" = image))
		out += list(list(
			"z" = z,
			"label" = "Level [index]",
			"image" = data["base_b64"],
			"width" = data["width"],
			"height" = data["height"],
			"mult" = MINIMAP_PIXEL_MULTIPLIER,
			"min_x" = level_minimap.min_x,
			"min_y" = level_minimap.min_y,
			"layers" = layers,
		))
	.["levels"] = out
	// Open on the level the table stands on, falling back to the top of the stack.
	.["default_z"] = (src.z in levels) ? src.z : (length(levels) ? levels[length(levels)] : 0)

/obj/machinery/minimap_table/clan_table/ui_data(mob/user)
	. = list()
	var/datum/vampire_domain/own = user_domain(user)
	.["can_draw"] = can_draw(user)
	.["is_prince"] = is_prince(user)
	.["own_id"] = own ? "[own.clan.type]" : null
	.["own_color"] = own ? (own.clan.domain_color || "#ffffff") : null
	.["budget"] = own ? own.get_budget() : 0
	.["held"] = own ? length(own.turfs) : 0
	.["influence"] = own ? round(own.influence, 0.1) : 0
	var/list/names = list()
	for(var/mob/viewer as anything in viewers)
		names += viewer.real_name
	.["viewers"] = names
	.["strokes"] = strokes

	var/list/rows = list()
	for(var/clan_type in SSvampire_domains.domains)
		var/datum/vampire_domain/D = SSvampire_domains.domains[clan_type]
		var/id = "[clan_type]"
		var/mob/living/carbon/human/prince = D.get_prince()
		var/prince_ok = prince && prince.stat != DEAD && HAS_TRAIT(prince, TRAIT_PRINCE)
		var/list/ally_ids = list()
		for(var/datum/vampire_domain/A as anything in D.allies)
			ally_ids += "[A.clan.type]"
		var/pending = FALSE
		if(own && own != D)
			pending = (alliance_pending["[own.clan.type]>[id]"] > world.time) || (alliance_pending["[id]>[own.clan.type]"] > world.time)
		rows += list(list(
			"id" = id,
			"name" = D.clan.name,
			"color" = D.clan.domain_color || "#ffffff",
			"turfs" = length(D.turfs),
			"prince" = prince_ok ? prince.real_name : null,
			"prince_online" = (prince_ok && prince.client) ? TRUE : FALSE,
			"allies" = ally_ids,
			"pending" = pending,
			"own" = (D == own),
		))
	.["domains"] = rows

/obj/machinery/minimap_table/clan_table/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui.user
	switch(action)
		if("stroke_begin")
			return begin_stroke(user, params)
		if("stroke_append")
			return append_stroke(user, params)
		if("erase_stroke")
			return erase_stroke(user, params["id"])
		if("clear_strokes")
			if(!is_prince(user))
				return FALSE
			strokes.Cut()
			stroke_owners.Cut()
			total_points = 0
			return TRUE
		if("paint_claims")
			return paint_claims(user, params)
		if("propose_alliance")
			request_alliance(user, params["domain"])
			return TRUE
		if("break_alliance")
			sever_alliance(user, params["domain"])
			return TRUE
	return FALSE

/obj/machinery/minimap_table/clan_table/proc/get_stroke(id)
	for(var/list/stroke as anything in strokes)
		if(stroke["id"] == id)
			return stroke
	return null

/obj/machinery/minimap_table/clan_table/proc/drop_stroke(list/stroke)
	var/index = strokes.Find(stroke)
	if(index)
		strokes.Cut(index, index + 1)
	stroke_owners -= stroke["id"]

/obj/machinery/minimap_table/clan_table/proc/recount_points()
	total_points = 0
	for(var/list/stroke as anything in strokes)
		total_points += length(stroke["points"]) / 2

/// Drops the oldest strokes (never `keep_id`) until the board is back under its caps.
/obj/machinery/minimap_table/clan_table/proc/trim_strokes(keep_id)
	recount_points()
	while(length(strokes) > CLAN_TABLE_MAX_STROKES || total_points > CLAN_TABLE_MAX_TOTAL_POINTS)
		var/list/victim
		for(var/list/stroke as anything in strokes)
			if(stroke["id"] != keep_id)
				victim = stroke
				break
		if(!victim)
			break
		drop_stroke(victim)
		recount_points()

/// Flat [x, y, x, y...] -> clamped int, at most max_pairs pairs.
/obj/machinery/minimap_table/clan_table/proc/sanitize_points(list/raw, max_pairs)
	. = list()
	if(!islist(raw) || max_pairs <= 0)
		return
	var/pairs = 0
	for(var/i in 1 to length(raw) - 1 step 2)
		var/px = raw[i]
		var/py = raw[i + 1]
		if(!isnum(px) || !isnum(py))
			continue
		. += clamp(round(px), 0, CLAN_TABLE_BOARD_MAX)
		. += clamp(round(py), 0, CLAN_TABLE_BOARD_MAX)
		if(++pairs >= max_pairs)
			break

/obj/machinery/minimap_table/clan_table/proc/begin_stroke(mob/user, list/params)
	if(!can_draw(user))
		return FALSE
	var/id = params["id"]
	var/color = params["color"]
	var/width = params["width"]
	var/z = params["z"]
	if(!valid_stroke_id(id) || !valid_color(color) || !isnum(width) || !isnum(z) || get_stroke(id))
		return FALSE
	z = round(z)
	if(!(z in levels))
		return FALSE
	var/list/points = sanitize_points(params["points"], CLAN_TABLE_MAX_STROKE_POINTS)
	if(!length(points))
		return FALSE
	strokes += list(list(
		"id" = id,
		"z" = z,
		"color" = color,
		"width" = clamp(round(width), 1, 32),
		"author" = user.real_name,
		"points" = points,
	))
	stroke_owners[id] = user.ckey
	trim_strokes(id)
	return TRUE

/obj/machinery/minimap_table/clan_table/proc/append_stroke(mob/user, list/params)
	var/id = params["id"]
	var/list/stroke = get_stroke(id)
	if(!stroke || stroke_owners[id] != user.ckey)
		return FALSE
	var/list/points = stroke["points"]
	var/list/extra = sanitize_points(params["points"], CLAN_TABLE_MAX_STROKE_POINTS - length(points) / 2)
	if(!length(extra))
		return FALSE
	points += extra
	trim_strokes(id)
	return TRUE

/obj/machinery/minimap_table/clan_table/proc/erase_stroke(mob/user, id)
	var/list/stroke = get_stroke(id)
	if(!stroke || !can_draw(user))
		return FALSE
	// Anyone can tidy their own scribbles; only a Prince can wipe someone else's.
	if(stroke_owners[id] != user.ckey && !is_prince(user))
		return FALSE
	drop_stroke(stroke)
	recount_points()
	return TRUE

/obj/machinery/minimap_table/clan_table/proc/paint_claims(mob/user, list/params)
	if(!is_prince(user))
		to_chat(user, span_warning("Only a Prince may change the clan's claims."))
		return FALSE
	if(world.time < paint_cooldowns[user.ckey])
		return FALSE
	var/mode = params["mode"]
	var/list/cells = params["cells"]
	var/z = params["z"]
	if(!islist(cells) || (mode != "claim" && mode != "release") || !isnum(z))
		return FALSE
	z = round(z)
	if(!(z in levels))
		return FALSE
	paint_cooldowns[user.ckey] = world.time + 0.5 SECONDS
	var/list/turf/targets = list()
	var/count = 0
	for(var/list/cell as anything in cells)
		if(!islist(cell) || length(cell) < 2)
			continue
		if(++count > CLAN_TABLE_MAX_PAINT_BATCH)
			break
		var/cx = cell[1]
		var/cy = cell[2]
		if(!isnum(cx) || !isnum(cy))
			continue
		var/turf/T = locate(round(cx), round(cy), z)
		if(T)
			targets += T
	if(!length(targets))
		return FALSE
	var/changed
	if(mode == "claim")
		changed = SSvampire_domains.claim_turf_list(user, targets)
	else
		changed = SSvampire_domains.release_turf_list(user, targets)
	if(changed && refresh_layers())
		update_static_data_for_all_viewers()
	return TRUE

/obj/machinery/minimap_table/clan_table/proc/request_alliance(mob/user, id)
	if(!is_prince(user))
		return
	var/datum/vampire_domain/own = user_domain(user)
	var/datum/vampire_domain/target = domain_from_id(id)
	if(!own || !target || own == target)
		return
	if(own.is_allied_with(target))
		to_chat(user, span_warning("You are already allied with [target.clan.name]."))
		return
	var/mob/living/carbon/human/other = target.get_prince()
	if(!other || other.stat == DEAD || !other.client || !HAS_TRAIT(other, TRAIT_PRINCE))
		to_chat(user, span_warning("[target.clan.name] has no Prince who can answer you right now."))
		return
	var/key = "[own.clan.type]>[target.clan.type]"
	var/reverse_key = "[target.clan.type]>[own.clan.type]"
	if(alliance_pending[key] > world.time || alliance_pending[reverse_key] > world.time)
		to_chat(user, span_warning("A proposal between your clans is already pending or was just refused."))
		return
	alliance_pending[key] = world.time + CLAN_TABLE_ALLIANCE_WAIT
	to_chat(user, span_notice("You send word to the [target.clan.name] Prince."))
	// propose_alliance() sleeps on a tgui_alert for up to 60s.
	INVOKE_ASYNC(src, PROC_REF(send_alliance), user, other, own, target, key)

/obj/machinery/minimap_table/clan_table/proc/send_alliance(mob/living/carbon/human/user, mob/living/carbon/human/other, datum/vampire_domain/own, datum/vampire_domain/target, key)
	SSvampire_domains.propose_alliance(user, other)
	alliance_pending[key] = own.is_allied_with(target) ? 0 : world.time + CLAN_TABLE_ALLIANCE_DECLINE_COOLDOWN
	SStgui.update_uis(src)

/obj/machinery/minimap_table/clan_table/proc/sever_alliance(mob/user, id)
	if(!is_prince(user))
		return
	var/datum/vampire_domain/own = user_domain(user)
	var/datum/vampire_domain/target = domain_from_id(id)
	if(!own || !target || own == target || !own.is_allied_with(target))
		return
	SSvampire_domains.break_alliance(own, target)
