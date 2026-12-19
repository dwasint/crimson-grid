/datum/area_control
	var/area/area
	var/total = 0
	/// domain -> claimable turfs held in this area
	var/list/counts = list()
	var/computed_at = -1e9
	/// Leading domain, only set if it clears DOMAIN_CONTROL_THRESHOLD. Ties go to whichever was counted first.
	var/datum/vampire_domain/controller
	/// Leader's share, 0-1 (set even when below threshold).
	var/share = 0

/datum/area_control/proc/recompute()
	computed_at = world.time
	total = 0
	counts = list()
	controller = null
	share = 0
	for(var/turf/T as anything in area.get_turfs_from_all_zlevels())
		if(!SSvampire_domains.is_claimable_turf(T))
			continue
		total++
		var/datum/vampire_domain/owner = SSvampire_domains.turf_owner[T]
		if(owner)
			counts[owner] = (counts[owner] || 0) + 1
	if(!total)
		return
	var/best = 0
	var/datum/vampire_domain/leader
	for(var/datum/vampire_domain/D as anything in counts)
		if(counts[D] > best)
			best = counts[D]
			leader = D
	share = best / total
	if(share >= DOMAIN_CONTROL_THRESHOLD)
		controller = leader
