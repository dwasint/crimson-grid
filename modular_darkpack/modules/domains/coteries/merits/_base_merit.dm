GLOBAL_LIST_EMPTY(coterie_merit_singletons)

/proc/SScoterie_merits_get(type)
	if(!GLOB.coterie_merit_singletons[type])
		GLOB.coterie_merit_singletons[type] = new type
	return GLOB.coterie_merit_singletons[type]

/datum/coterie_merit
	var/name = "merit"
	var/desc = ""
	var/dots = 1
	/// TRUE = a flaw: refunds `dots` to the pool instead of costing them.
	var/flaw = FALSE
	/// Area typepaths this merit works in. Empty = anywhere designated.
	var/list/area_types = list()
	var/retail_mult = 1
	var/hunt_bonus = 0

/datum/coterie_merit/proc/fits_area(area/A)
	if(!length(area_types))
		return TRUE
	for(var/type in area_types)
		if(istype(A, type))
			return TRUE
	return FALSE
