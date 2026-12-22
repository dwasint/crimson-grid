
/datum/coterie_merit/flaw
	abstract_type = /datum/coterie_merit/flaw
	flaw = TRUE

// ---- Domain-trait flaws ----

/datum/coterie_merit/flaw/disputed_domain
	name = "Disputed Domain"
	desc = "The territory overlaps a rival's. Meeting rival members there needs a fury frenzy test."
	dots = 2
	category = COTERIE_CAT_CHASSE
	effect_flags = list(COTERIE_FX_FURY_FRENZY_RIVALS)

/datum/coterie_merit/flaw/visibility
	name = "Visibility"
	desc = "Failed hunting tests in the domain become total failures. Rolls to conceal the coterie's activities there get +2 Difficulty."
	dots = 2
	category = COTERIE_CAT_LIEN
	difficulty_mods = list(COTERIE_ROLL_CONCEAL = 2)
	effect_flags = list(COTERIE_FX_HUNT_FAIL_TOTAL)

/datum/coterie_merit/flaw/shared_vulnerabilities
	name = "Shared Vulnerabilities"
	desc = "The cult's security is lax: enemies who breach it first can ignore the domain's Portillon. Cult members only."
	dots = 1
	category = COTERIE_CAT_PORTILLON
	cult_linked = TRUE
	area_independent = TRUE
	effect_flags = list(COTERIE_FX_IGNORE_PORTILLON_AFTER_BREACH)

// ---- General coterie flaws ----

/datum/coterie_merit/flaw/bullies
	name = "Bullies"
	desc = "-1 die on Social pools with other vampires, except Intimidation. Doesn't apply to the old master's henchmen."
	dots = 1
	area_independent = TRUE
	dice_mods = list(COTERIE_ROLL_SOCIAL = -1)
	dice_exempt = list(COTERIE_ROLL_SOCIAL = list(COTERIE_SUB_INTIMIDATION))

/datum/coterie_merit/flaw/custodians
	name = "Custodians"
	desc = "The coterie must perform assigned tasks. Failure costs coterie Status first, then character Status; losing all Status makes the coterie Suspect and keeps the flaw."
	dots = 2
	area_independent = TRUE

/// The wiki gives no cost difference between Folkloric Blocks and Banes; adjust dots or split into subtypes to taste.
/datum/coterie_merit/flaw/cursed
	name = "Cursed"
	desc = "Choose Folkloric Blocks or Banes: the coterie suffers their effects outside its domain."
	dots = 1
	area_independent = TRUE

/datum/coterie_merit/flaw/targeted
	name = "Targeted"
	desc = "A hunting agency or similar threat has penetrated the defences: Portillon is halved (rounded up) against it."
	dots = 1
	area_independent = TRUE

// Kept at its original path.
/datum/coterie_merit/flaw/territorial
	name = "Territorial"
	desc = "Each week away from the domain, Chasse, Lien and Portillon each drop by one (never below 1 this way). If some members stay to keep it up, hunting pools lose a die; if only one stays, two. Reclaiming takes a month in the domain."
	dots = 1

// Kept at its original path.
/datum/coterie_merit/flaw/under_siege
	name = "Under Siege"
	desc = "Once per story, an admin/event can knock one domain trait down to 1 or deny a merit."
	dots = 1
