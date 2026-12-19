#define TRAIT_PRINCE "prince"

#define DOMAIN_TRAIT_SOURCE "vampire_domain"
/// Extra influence (turfs) granted per point of earned influence.

#define DOMAIN_INFLUENCE_TURFS 2
/// Taking a turf owned by another (non-allied) clan costs this many times more.

#define DOMAIN_CONTEST_COST_MULT 3
/// Second trespass by the same person inside this window gets them named.

#define DOMAIN_REPEAT_WINDOW (10 MINUTES)
/// How long a feeding permit lasts.

#define DOMAIN_PERMIT_DURATION (15 MINUTES)

// ----------------------------------------------------------------------------
// Domain datum

// ----------------------------------------------------------------------------

/datum/vampire_domain
	/// Clan singleton that owns this domain.
	var/datum/subsplat/vampire_clan/clan
	/// Weakref to the current Prince.
	var/datum/weakref/prince_ref
	/// Every turf this domain holds.
	var/list/turf/turfs = list()
	/// Allied domains (symmetric).
	var/list/datum/vampire_domain/allies = list()
	/// Earned progression. Raises how much territory the clan can hold.
	var/influence = 0
	/// Starting-area turfs granted outright; these do not consume influence.
	var/starting_turfs = 0
	/// weakref -> expiry time. Permits given by the Prince to outsiders.
	var/list/feed_permits = list()
	/// Cached minimap overlays, keyed "[z]-[highlight]". Cleared when claims or alliances change.
	var/list/overlay_cache = list()

/datum/vampire_domain/New(datum/subsplat/vampire_clan/clan)
	src.clan = clan

/datum/vampire_domain/proc/get_prince()
	return prince_ref?.resolve()
/// Total turfs this domain may hold right now.

/datum/vampire_domain/proc/get_budget()
	// Only explicitly seeded starting areas and earned influence provide territory.
	return starting_turfs + round(influence * DOMAIN_INFLUENCE_TURFS)

/datum/vampire_domain/proc/available_influence()
	return max(0, get_budget() - length(turfs))

/datum/vampire_domain/proc/is_allied_with(datum/vampire_domain/other)
	return other == src || (other in allies)

/datum/vampire_domain/proc/has_permit(mob/living/carbon/human/feeder)
	var/datum/weakref/ref = WEAKREF(feeder)
	var/expiry = feed_permits[ref]
	if(!expiry)
		return FALSE
	if(expiry < world.time)
		feed_permits -= ref
		return FALSE
	return TRUE
/// Messages every living member of this clan (stand-in for the clan think / spy network).

/datum/vampire_domain/proc/alert_clan(message)
	for(var/mob/living/carbon/human/H as anything in SSvampire_domains.get_kindred(clan))
		to_chat(H, span_cult("<b>[clan.name] network:</b> [message]"))

/mob/living/carbon/human/proc/grant_prince()
	ADD_TRAIT(src, TRAIT_PRINCE, DOMAIN_TRAIT_SOURCE)
	var/datum/vampire_domain/domain = SSvampire_domains.get_domain(get_clan())
	if(domain)
		domain.prince_ref = WEAKREF(src)
	add_verb(src, list(/mob/living/carbon/human/proc/prince_claim_area, /mob/living/carbon/human/proc/prince_release_area, /mob/living/carbon/human/proc/prince_permit, /mob/living/carbon/human/proc/prince_ally))

/mob/living/carbon/human/proc/revoke_prince()
	REMOVE_TRAIT(src, TRAIT_PRINCE, DOMAIN_TRAIT_SOURCE)
	remove_verb(src, list(/mob/living/carbon/human/proc/prince_claim_area, /mob/living/carbon/human/proc/prince_release_area, /mob/living/carbon/human/proc/prince_permit, /mob/living/carbon/human/proc/prince_ally))

/mob/living/carbon/human/proc/prince_claim_area()
	set name = "Claim Territory"
	set desc = "Claim ground around you for your clan's domain, spreading outward until your influence runs out."
	set category = "Kindred"
	SSvampire_domains.try_claim(src)

/mob/living/carbon/human/proc/prince_release_area()
	set name = "Release Territory"
	set desc = "Relinquish your domain's turfs in the area you are standing in."
	set category = "Kindred"
	if(!SSvampire_domains.release(src))
		to_chat(src, span_warning("Your domain holds nothing in this area."))

/mob/living/carbon/human/proc/prince_permit()
	set name = "Grant Feeding Leave"
	set desc = "Allow a specific kindred to feed in your domain for a time."
	set category = "Kindred"
	var/list/candidates = list()
	for(var/mob/living/carbon/human/H as anything in SSvampire_domains.get_kindred(null))
		if(H != src)
			candidates[H.real_name] = H
	var/choice = tgui_input_list(src, "Who may feed?", "Feeding Leave", candidates)
	if(choice)
		SSvampire_domains.grant_permit(src, candidates[choice])

/mob/living/carbon/human/proc/prince_ally()
	set name = "Propose Alliance"
	set desc = "Propose an alliance with another clan's Prince."
	set category = "Kindred"
	var/list/candidates = list()
	for(var/mob/living/carbon/human/H as anything in SSvampire_domains.get_kindred(null))
		if(H != src && HAS_TRAIT(H, TRAIT_PRINCE))
			candidates["[H.real_name] ([H.get_clan()?.name])"] = H
	if(!length(candidates))
		to_chat(src, span_warning("No other Prince is present."))
		return
	var/choice = tgui_input_list(src, "Ally with whom?", "Alliance", candidates)
	if(choice)
		SSvampire_domains.propose_alliance(src, candidates[choice])
