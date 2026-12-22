
/datum/coterie_merit/chasse
	abstract_type = /datum/coterie_merit/chasse
	category = COTERIE_CAT_CHASSE

/datum/coterie_merit/chasse/built_in_flock
	name = "Built-in Flock"
	desc = "Once a week, feed at a set establishment with hunting Difficulty lowered by 1. Cult members only."
	dots = 1
	cult_linked = TRUE
	effect_flags = list(COTERIE_FX_WEEKLY_FLOCK_FEED)

/datum/coterie_merit/chasse/mithraeum
	name = "Mithraeum"
	desc = "The domain overlaps the local Mithraeum: two dots of Haven Merits, swappable at the start of each story. Cult members only."
	dots = 2
	cult_linked = TRUE
	effect_flags = list(COTERIE_FX_HAVEN_MERITS)

/datum/coterie_merit/chasse/funerary
	name = "Funerary"
	desc = "Cemeteries and funeral homes: Bagger and Graverobber hunters gain a die. The coterie loses a die on Social pools against high-clan snobs."
	dots = 1
	hunt_bonus = 1
	hunt_predators = list("bagger", "graverobber")

/datum/coterie_merit/chasse/apartment_towers
	name = "Apartment Towers"
	desc = "Extortionist hunters gain a die. Subtract a die from the domain's Portillon pools."
	dots = 2
	hunt_bonus = 1
	hunt_predators = list("extortionist")
	dice_mods = list(COTERIE_ROLL_PORTILLON = -1)

/datum/coterie_merit/chasse/back_alleys
	name = "Back Alleys"
	desc = "Alleycat and Montero hunters gain a die. Animalism pools using rats to spy on the domain gain a die."
	dots = 2
	temperaments = list("Phlegmatic")
	hunt_bonus = 1
	hunt_predators = list("alleycat", "montero")
	dice_mods = list(COTERIE_ROLL_ANIMALISM_SPY = 1)

/datum/coterie_merit/chasse/gated_community
	name = "Gated Community"
	desc = "Larceny Difficulty equals the average resident's Resources. Sandman hunters gain a die. Residents make good Allies, Contacts or Retainers, but may spot hunters. The Storyteller may deny it in the city centre."
	dots = 2
	temperaments = list("Melancholy")
	hunt_bonus = 1
	hunt_predators = list("sandman")

/datum/coterie_merit/chasse/shelter
	name = "Shelter"
	desc = "Alleycat and Sandman hunters gain a die. Any 1 on a hunting roll means tainted blood. Residents make good Allies, Contacts or Retainers. The Storyteller may deny it in prestigious areas."
	dots = 2
	temperaments = list("Choleric", "Melancholy")
	hunt_bonus = 1
	hunt_predators = list("alleycat", "sandman")
	effect_flags = list(COTERIE_FX_TAINTED_ON_ONE)

// Kept at their original paths.
/datum/coterie_merit/nightlife
	name = "Nightlife"
	desc = "Clubs and bars: one extra die when hunting here. A 1 on a hunting roll means tainted blood."
	dots = 3
	category = COTERIE_CAT_CHASSE
	temperaments = list("Choleric", "Sanguine")
	hunt_bonus = 1
	effect_flags = list(COTERIE_FX_TAINTED_ON_ONE)

/datum/coterie_merit/hospital
	name = "Hospital"
	desc = "Easy bagged blood and vulnerable patients: one extra die when hunting here. Hunters with medical backgrounds find it easy to infiltrate."
	dots = 2
	category = COTERIE_CAT_CHASSE
	temperaments = list("Melancholy", "Phlegmatic")
	hunt_bonus = 1
	effect_flags = list(COTERIE_FX_EASY_INFILTRATION)

// ======================================================================================
// LIEN merits (integration with mortals)
// ======================================================================================

/datum/coterie_merit/lien
	abstract_type = /datum/coterie_merit/lien
	category = COTERIE_CAT_LIEN

/datum/coterie_merit/lien/community_outreach
	name = "Community Outreach"
	desc = "One extra die on Manipulation and Subterfuge rolls with mortals in the domain. Cult members only."
	dots = 1
	cult_linked = TRUE
	dice_mods = list(COTERIE_ROLL_MORTAL_SOCIAL = 1)

/datum/coterie_merit/lien/cultural_landmark
	name = "Cultural Landmark"
	desc = "Farmer hunters gain a die and the coterie gains a Social die here, but Portillon dips while events run."
	dots = 2
	temperaments = list("Choleric", "Sanguine")
	hunt_bonus = 1
	hunt_predators = list("farmer")
	dice_mods = list(COTERIE_ROLL_SOCIAL = 1)
	effect_flags = list(COTERIE_FX_EVENT_PORTILLON_DIP)

// Kept at its original path. Retail multiplier is the existing behaviour; the dice are from the wiki.
/datum/coterie_merit/marketplace
	name = "Marketplace"
	desc = "The coterie leans on the local economy: retail tribute in this area is boosted by half, and the coterie gains two dice on Social or Finance pools when relevant."
	dots = 2
	category = COTERIE_CAT_LIEN
	temperaments = list("Melancholy", "Sanguine")
	retail_mult = 1.5
	dice_mods = list(COTERIE_ROLL_SOCIAL = 2, COTERIE_ROLL_FINANCE = 2)

/datum/coterie_merit/lien/members_only
	name = "Members Only"
	desc = "Havens here gain Luxury or Watchmen, but foes may get in easily."
	dots = 2
	temperaments = list("Sanguine")
	effect_flags = list(COTERIE_FX_HAVEN_MERITS, COTERIE_FX_EASY_INFILTRATION)

/datum/coterie_merit/lien/transitions
	name = "Transitions"
	desc = "A one-dot Melancholy herd. Hunters with religious or medical backgrounds gain a die to infiltrate."
	dots = 2
	temperaments = list("Melancholy")
	effect_flags = list(COTERIE_FX_EASY_INFILTRATION)

/datum/coterie_merit/lien/campus
	name = "Campus"
	desc = "The faculty works as a two-dot library with access. Academic or religious hunters gain a die to infiltrate."
	dots = 3
	temperaments = list("Choleric", "Melancholy")
	effect_flags = list(COTERIE_FX_EASY_INFILTRATION)

/datum/coterie_merit/lien/city_hall
	name = "City Hall"
	desc = "Political or urban Projects and one dot of Mask. Foes with Influence gain a die to infiltrate."
	dots = 3
	temperaments = list("Phlegmatic")
	effect_flags = list(COTERIE_FX_EASY_INFILTRATION)

// ======================================================================================
// PORTILLON merits (security)
// ======================================================================================

/datum/coterie_merit/portillon
	abstract_type = /datum/coterie_merit/portillon
	category = COTERIE_CAT_PORTILLON

/datum/coterie_merit/portillon/networked
	name = "Networked"
	desc = "Once per story, use the temple's security cameras for footage or have the patrol extend its route for a few nights. Cult members only."
	dots = 1
	cult_linked = TRUE
	uses_per_session = COTERIE_ONCE_PER_SESSION

/datum/coterie_merit/portillon/abandoned_building
	name = "Abandoned Building"
	desc = "Havens here gain Cell and Postern dots but are Creepy, and the building may be demolished."
	dots = 1
	temperaments = list("Melancholy")
	effect_flags = list(COTERIE_FX_HAVEN_MERITS)

/datum/coterie_merit/portillon/police_station
	name = "Police Station"
	desc = "A police contact adds two dice to trace infiltrators. If the police move against the coterie, subtract two from Portillon and Haven."
	dots = 2
	temperaments = list("Phlegmatic", "Sanguine")
	dice_mods = list(COTERIE_ROLL_TRACE = 2)
	effect_flags = list(COTERIE_FX_POLICE_BETRAYAL)

/datum/coterie_merit/portillon/prison
	name = "Prison"
	desc = "Two dice to negotiate with criminals. Entry and exit are Difficulty 3; a total failure lowers Portillon by two."
	dots = 2
	temperaments = list("Choleric", "Melancholy")
	dice_mods = list(COTERIE_ROLL_NEGOTIATE_CRIMINALS = 2)

/datum/coterie_merit/portillon/transit
	name = "Transit"
	desc = "Havens here gain two Postern dots, and the coterie gets two dice on pursuit and transit tests. Nosferatu and terrain-savvy foes can bypass two Portillon dots."
	dots = 2
	temperaments = list("Phlegmatic")
	dice_mods = list(COTERIE_ROLL_PURSUIT = 2)
	effect_flags = list(COTERIE_FX_HAVEN_MERITS)

/datum/coterie_merit/portillon/firehouse
	name = "Firehouse"
	desc = "Arson or destruction attempts only partly succeed unless the attacker neutralizes the firehouse first."
	dots = 3
	temperaments = list("Choleric", "Melancholy")
	effect_flags = list(COTERIE_FX_FIRE_RESISTANT)

// ======================================================================================
// COTERIE ADVANTAGES (not tied to a domain trait)
// ======================================================================================

/datum/coterie_merit/advantage
	abstract_type = /datum/coterie_merit/advantage
	category = COTERIE_CAT_ADVANTAGE

/datum/coterie_merit/advantage/bolt_holes
	abstract_type = /datum/coterie_merit/advantage/bolt_holes
	name = "Bolt Holes"
	desc = "Hidden escape routes: one bonus die per dot to escape pursuit or avoid detection."
	group = "bolt_holes"

/datum/coterie_merit/advantage/bolt_holes/one
	name = "Bolt Holes (•)"
	dots = 1
	dice_mods = list(COTERIE_ROLL_ESCAPE = 1)

/datum/coterie_merit/advantage/bolt_holes/two
	name = "Bolt Holes (••)"
	dots = 2
	dice_mods = list(COTERIE_ROLL_ESCAPE = 2)

/datum/coterie_merit/advantage/bolt_holes/three
	name = "Bolt Holes (•••)"
	dots = 3
	dice_mods = list(COTERIE_ROLL_ESCAPE = 3)

/// Hunting dice equal to the dots, only when seeking the coterie's chosen resonance (coterie.on_tap_resonance).
/datum/coterie_merit/advantage/on_tap
	abstract_type = /datum/coterie_merit/advantage/on_tap
	name = "On Tap"
	desc = "Pick a Resonance: add dice equal to the dots when hunting victims with that Resonance in the domain."
	group = "on_tap"
	resonance_gated = TRUE

/datum/coterie_merit/advantage/on_tap/one
	name = "On Tap (•)"
	dots = 1
	dice_mods = list(COTERIE_ROLL_HUNT = 1)

/datum/coterie_merit/advantage/on_tap/two
	name = "On Tap (••)"
	dots = 2
	dice_mods = list(COTERIE_ROLL_HUNT = 2)

/datum/coterie_merit/advantage/on_tap/three
	name = "On Tap (•••)"
	dots = 3
	dice_mods = list(COTERIE_ROLL_HUNT = 3)

/datum/coterie_merit/advantage/privileged
	name = "Privileged"
	desc = "Immunity from punishment for specific crimes, revocable if abused. Persists through a change of city leadership if the coterie backs the winners."
	dots = 3
	area_independent = TRUE
	effect_flags = list(COTERIE_FX_CRIME_IMMUNITY)

/datum/coterie_merit/advantage/transportation
	name = "Transportation"
	desc = "Luxury vehicles and drivers (Drive 6) on short notice, plus one rare vehicle per story. Driver deaths or heavy vehicle losses can make it unavailable for a time."
	dots = 2
	area_independent = TRUE
