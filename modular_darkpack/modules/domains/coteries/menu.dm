GLOBAL_DATUM_INIT(coterie_menu, /datum/coterie_menu, new)

/datum/coterie_menu
	var/name = "Coterie"

/datum/vampire_coterie/proc/announce(message)
	for(var/mob/living/carbon/human/H as anything in get_members())
		to_chat(H, span_notice("<b>[name]:</b> [message]"))

/datum/vampire_coterie/proc/invite(mob/living/carbon/human/inviter, mob/living/carbon/human/target)
	if(inviter != get_leader())
		return FALSE
	if(length(members) >= COTERIE_MAX_MEMBERS)
		to_chat(inviter, span_warning("[name] is full."))
		return FALSE
	var/reason = join_block_reason(target)
	if(reason)
		to_chat(inviter, span_warning("[target.real_name] can't join: [reason]."))
		return FALSE
	if(pending_invites[REF(target)] > world.time)
		to_chat(inviter, span_warning("[target.real_name] already has an open invitation."))
		return FALSE
	pending_invites[REF(target)] = world.time + COTERIE_INVITE_WAIT
	to_chat(inviter, span_notice("You extend an invitation to [target.real_name]."))
	INVOKE_ASYNC(src, PROC_REF(ask_invite), inviter, target)
	return TRUE

/// Sleeps on a tgui_alert; always call via INVOKE_ASYNC.
/datum/vampire_coterie/proc/ask_invite(mob/living/carbon/human/inviter, mob/living/carbon/human/target)
	var/answer = tgui_alert(target, "[inviter.real_name] invites you to join the coterie [name].", "Coterie Invitation", list("Join", "Decline"), 60 SECONDS)
	if(QDELETED(src))
		return
	pending_invites -= REF(target)
	if(answer != "Join")
		to_chat(inviter, span_warning("[target.real_name] declines your invitation."))
		SStgui.update_uis(GLOB.coterie_menu)
		return
	// Re-check: things may have changed while they thought about it.
	var/reason = join_block_reason(target)
	if(reason || length(members) >= COTERIE_MAX_MEMBERS)
		to_chat(target, span_warning("You can't join [name] anymore: [reason || "it is full"]."))
		return
	add_member(target)
	announce("[target.real_name] ([target.get_clan()?.name]) has joined.")
	GLOB.coterie_menu.update_static_data_for_all_viewers()
	SStgui.update_uis(GLOB.coterie_menu)

/datum/vampire_coterie/proc/member_by_ref(key)
	for(var/mob/living/carbon/human/H as anything in get_members())
		if(REF(H) == key)
			return H
	return null

/datum/vampire_coterie/proc/area_by_ref(key)
	for(var/area/A as anything in designated_areas)
		if(REF(A) == key)
			return A
	return null

/datum/vampire_coterie/proc/refresh_card(mob/living/carbon/human/H)
	if(card_cooldowns[REF(H)] > world.time)
		return FALSE
	card_cooldowns[REF(H)] = world.time + COTERIE_CARD_COOLDOWN
	snapshot_card(H)
	return TRUE

/datum/coterie_menu/ui_state(mob/user)
	return GLOB.always_state

/datum/coterie_menu/ui_status(mob/user, datum/ui_state/state)
	if(!ishuman(user) || !get_kindred_splat(user))
		return UI_CLOSE
	return UI_INTERACTIVE

/datum/coterie_menu/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "CoterieMenu", "Coterie")
		ui.open()

/datum/coterie_menu/ui_static_data(mob/user)
	. = list()
	var/mob/living/carbon/human/H = user
	var/datum/vampire_coterie/C = H.coterie
	var/list/cards = list()
	if(C)
		for(var/key in C.cards)
			var/list/card = C.cards[key]
			cards += list(list("ref" = key, "name" = card["name"], "clan" = card["clan"], "icon" = card["icon"]))
	.["cards"] = cards
	var/list/catalog = list()
	for(var/type in coterie_merit_catalog())
		var/datum/coterie_merit/M = SScoterie_merits_get(type)
		catalog += list(list(
			"type" = "[type]",
			"name" = M.name,
			"desc" = M.desc,
			"dots" = M.dots,
			"flaw" = M.flaw,
			"category" = M.category,
			"temperaments" = M.temperaments.Copy(),
			"cult" = M.cult_linked,
			"clan" = M.clan_label,
			"once" = M.uses_per_session,
		))
	.["catalog"] = catalog

/datum/coterie_menu/ui_data(mob/user)
	. = list()
	var/mob/living/carbon/human/me = user
	var/datum/vampire_coterie/C = me.coterie
	.["in_coterie"] = !isnull(C)
	.["can_create"] = !C && !isnull(SSvampire_domains.get_domain(me.get_clan()))
	.["max_members"] = COTERIE_MAX_MEMBERS
	if(!C)
		return
	var/mob/living/carbon/human/boss = C.get_leader()
	var/is_leader = (me == boss)
	.["name"] = C.name
	.["persistent"] = C.persistent
	.["roster_size"] = length(C.roster)
	.["is_leader"] = is_leader
	.["self"] = REF(me)
	.["pool"] = list("total" = C.pool_total(), "spent" = C.pool_spent(), "free" = C.pool_free())
	.["traits"] = list("chasse" = C.chasse, "lien" = C.lien, "portillon" = C.portillon, "max" = COTERIE_MAX_TRAIT)
	.["max_areas"] = C.max_areas()
	.["treasury"] = C.treasury
	var/list/owned = list()
	for(var/type in C.merits)
		owned += "[type]"
	for(var/type in C.flaws)
		owned += "[type]"
	.["owned"] = owned
	.["has_cult"] = C.has_cult
	// type -> why it can't be bought right now (owned entries skipped)
	var/list/blocked = list()
	for(var/type in coterie_merit_catalog())
		if(C.has_entry(type))
			continue
		var/block = C.can_buy_merit(type)
		if(block)
			blocked["[type]"] = block
	.["blocked"] = blocked
	// type -> once-per-session uses remaining (only merits with a limit)
	var/list/uses_left = list()
	for(var/type in C.merits)
		var/left = C.merit_uses_left(type)
		if(!isnull(left))
			uses_left["[type]"] = left
	.["uses_left"] = uses_left

	var/list/member_rows = list()
	for(var/mob/living/carbon/human/H as anything in C.get_members())
		var/list/card = C.cards[REF(H)]
		member_rows += list(list(
			"ref" = REF(H),
			"leader" = (H == boss),
			"online" = !isnull(H.client),
			"live_name" = H.real_name,
			"card_age" = card ? round((world.time - card["taken"]) / 10) : null,
			"cooling" = C.card_cooldowns[REF(H)] > world.time,
		))
	.["members"] = member_rows

	var/list/area_rows = list()
	for(var/area/A as anything in C.designated_areas)
		var/datum/area_control/ctl = SSvampire_domains.get_area_control(A)
		area_rows += list(list(
			"ref" = REF(A),
			"name" = A.name,
			"share" = ctl ? round(ctl.share * 100) : 0,
			"controller" = ctl?.controller?.clan.name,
			"held" = C.holds_area(A),
		))
	.["areas"] = area_rows
	var/area/here = get_area(me)
	var/datum/area_control/here_ctl = SSvampire_domains.get_area_control(here)
	if(here && here_ctl)
		.["here"] = list(
			"name" = here.name,
			"share" = round(here_ctl.share * 100),
			"controller" = here_ctl.controller?.clan.name,
			"designated" = (here in C.designated_areas),
			"eligible" = C.holds_area(here),
			"threshold" = DOMAIN_CONTROL_THRESHOLD * 100,
		)

	if(is_leader)
		var/list/candidates = list()
		for(var/mob/living/carbon/human/H as anything in SSvampire_domains.get_kindred(null))
			if(H == me || H.coterie)
				continue
			var/reason = C.join_block_reason(H)
			if(!reason && C.pending_invites[REF(H)] > world.time)
				reason = "invitation pending"
			candidates += list(list("ref" = REF(H), "name" = H.real_name, "clan" = H.get_clan()?.name, "blocked" = reason))
		.["candidates"] = candidates

/datum/coterie_menu/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/carbon/human/user = ui.user
	if(!ishuman(user))
		return FALSE
	var/datum/vampire_coterie/C = user.coterie

	if(action == "create")
		if(C)
			return FALSE
		var/chosen = tgui_input_text(user, "Name your coterie.", "Coterie", "", 32)
		chosen = strip_html_full(chosen, 32)
		if(!chosen || user.coterie)
			return FALSE
		if(!SSvampire_domains.create_coterie(user, chosen))
			to_chat(user, span_warning("You can't found a coterie right now."))
			return FALSE
		update_static_data_for_all_viewers()
		return TRUE

	if(!C)
		return FALSE
	var/is_leader = (user == C.get_leader())

	switch(action)
		if("leave")
			C.remove_member(user, "you left")
			update_static_data_for_all_viewers()
			return TRUE
		if("refresh_card")
			var/mob/living/carbon/human/H = C.member_by_ref(params["ref"])
			if(!H || (H != user && !is_leader))
				return FALSE
			if(!C.refresh_card(H))
				to_chat(user, span_warning("That card was only just updated."))
				return FALSE
			update_static_data_for_all_viewers()
			return TRUE
		if("use_merit")
			var/type = text2path(params["type"])
			if(!(type in coterie_merit_catalog()))
				return FALSE
			var/datum/coterie_merit/M = SScoterie_merits_get(type)
			if(!M.uses_per_session || !C.use_merit(type, user))
				return FALSE
			C.announce("[user.real_name] calls on [M.name].")
			return TRUE
		if("refresh_all")
			if(!is_leader)
				return FALSE
			for(var/mob/living/carbon/human/H as anything in C.get_members())
				C.refresh_card(H)
			update_static_data_for_all_viewers()
			return TRUE

	// Everything below is leader-only.
	if(!is_leader)
		return FALSE
	switch(action)
		if("rename")
			var/chosen = strip_html_full(tgui_input_text(user, "New coterie name.", "Coterie", C.name, 32), 32)
			if(!chosen)
				return FALSE
			C.name = chosen
			return TRUE
		if("disband")
			for(var/mob/living/carbon/human/H as anything in C.get_members())
				to_chat(H, span_warning("[C.name] has been disbanded."))
			qdel(C)
			update_static_data_for_all_viewers()
			return TRUE
		if("kick")
			var/mob/living/carbon/human/H = C.member_by_ref(params["ref"])
			if(!H || H == user)
				return FALSE
			C.remove_member(H, "you were removed by the leader")
			update_static_data_for_all_viewers()
			return TRUE
		if("promote")
			var/mob/living/carbon/human/H = C.member_by_ref(params["ref"])
			if(!H || H == user)
				return FALSE
			C.set_leader(H)
			C.announce("[H.real_name] now leads the coterie.")
			return TRUE
		if("toggle_persistent")
			C.set_persistent(!C.persistent)
			C.announce(C.persistent ? "The coterie will endure: it, its dots and its alliances are now remembered between rounds on this map." : "The coterie will no longer be remembered between rounds.")
			return TRUE
		if("invite")
			for(var/mob/living/carbon/human/H as anything in SSvampire_domains.get_kindred(null))
				if(REF(H) == params["target"])
					return C.invite(user, H)
			return FALSE
		if("buy_trait")
			return C.buy_trait(params["trait"])
		if("lower_trait")
			return C.lower_trait(params["trait"])
		if("buy_merit")
			var/type = text2path(params["type"])
			if(!(type in coterie_merit_catalog()))
				return FALSE
			var/block = C.can_buy_merit(type)
			if(block)
				to_chat(user, span_warning("You can't take that: [block]."))
				return FALSE
			return C.buy_merit(type)
		if("drop_merit")
			var/type = text2path(params["type"])
			if(!(type in coterie_merit_catalog()))
				return FALSE
			return C.drop_merit(type)
		if("designate_here")
			return C.designate_area(user, get_area(user))
		if("release_area")
			var/area/A = C.area_by_ref(params["ref"])
			if(!A)
				return FALSE
			C.designated_areas -= A
			return TRUE
	return FALSE

/// Add with add_verb() wherever the kindred splat is granted.
/mob/living/carbon/human/proc/open_coterie_menu()
	set name = "Coterie"
	set desc = "Found or manage your coterie."
	set category = "Kindred"
	GLOB.coterie_menu.ui_interact(src)
