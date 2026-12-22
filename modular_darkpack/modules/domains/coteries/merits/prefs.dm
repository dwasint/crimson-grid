
/datum/preference/choiced/predator_type
	savefile_key = "predator_type"
	savefile_identifier = PREFERENCE_CHARACTER
	category = PREFERENCE_CATEGORY_NON_CONTEXTUAL
	priority = PREFERENCE_PRIORITY_REQUIRES_SUBSPLAT
	can_randomize = FALSE
	should_update_preview = FALSE // nothing visual

/datum/preference/choiced/predator_type/init_possible_values()
	return assoc_to_keys(GLOB.predator_types)

/datum/preference/choiced/predator_type/create_default_value()
	return PREDATOR_ALLEYCAT

/datum/preference/choiced/predator_type/compile_constant_data()
	var/list/data = ..()
	data[CHOICED_PREFERENCE_DISPLAY_NAMES] = GLOB.predator_types
	return data

/// Only shown for kindred.
/datum/preference/choiced/predator_type/is_accessible(datum/preferences/preferences)
	. = ..()
	if(!.)
		return FALSE
	var/splat_type = preferences.read_preference(/datum/preference/choiced/splats)
	return ispath(splat_type, /datum/splat/vampire) // adjust to your actual vampire splat path

/datum/preference/choiced/predator_type/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	target.predator_type = value
