#define COTERIE_MAX_MEMBERS 6
#define COTERIE_INVITE_WAIT (70 SECONDS)
#define COTERIE_CARD_COOLDOWN (10 SECONDS)

/// Share of an area's claimable turfs the leading domain needs before it "controls" it.
#define DOMAIN_CONTROL_THRESHOLD 0.5
/// Area control is recounted at most this often per area (no hooks into claim code needed).
#define DOMAIN_CONTROL_CACHE_TTL (30 SECONDS)

/// Retail tribute: rate at threshold control, and rate at 100% control.
#define DOMAIN_RETAIL_CUT_BASE 0.05
#define DOMAIN_RETAIL_CUT_MAX 0.15
/// Cash of tribute needed to earn 1 influence.
#define DOMAIN_CASH_PER_INFLUENCE 500
/// Influence from tribute is capped per sale so one huge purchase can't spike it.
#define DOMAIN_TRIBUTE_INFLUENCE_CAP 0.5

#define COTERIE_BASE_FREE_DOTS 1 // per member, wiki: one free dot per player character
#define COTERIE_MAX_TRAIT 5
/// Fraction of a sale's tribute the coterie keeps, per dot of Lien (rest goes to the clan domain).
#define COTERIE_LIEN_TRIBUTE_SHARE 0.1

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

#define DOMAIN_PERSIST_VERSION 1
/// TRUE = save every alliance, not just ones implied by persistent coteries.
#define DOMAIN_PERSIST_ALL_ALLIANCES FALSE
/// Autosave every this many subsystem fires (1 fire = 1 minute), as crash insurance.
#define DOMAIN_PERSIST_AUTOSAVE_FIRES 5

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

/// TRUE: a Chasse/Lien/Portillon merit needs at least one dot in that trait before it can be bought.
/// Set to FALSE if you'd rather let the pool be spent freely.
#define COTERIE_MERITS_NEED_TRAIT TRUE

// ---- Merit categories (the three domain traits, plus the wiki's non-domain groups) ----
#define COTERIE_CAT_CHASSE "chasse"
#define COTERIE_CAT_LIEN "lien"
#define COTERIE_CAT_PORTILLON "portillon"
#define COTERIE_CAT_ADVANTAGE "advantage"
#define COTERIE_CAT_CLAN "clan"
#define COTERIE_CAT_GENERAL "general"

// ---- Roll tags: pass these to get_dice_mod() / get_coterie_dice() ----
#define COTERIE_ROLL_HUNT "hunt"
/// Any Social pool. Pass COTERIE_SUB_INTIMIDATION as the subtag when rolling Intimidation (Bullies exempts it).
#define COTERIE_ROLL_SOCIAL "social"
/// Manipulation/Subterfuge against mortals in the domain (Community Outreach).
#define COTERIE_ROLL_MORTAL_SOCIAL "mortal_social"
#define COTERIE_ROLL_FINANCE "finance"
/// Peaceful interaction, locating things, street word, investigation (the Lien trait itself is added separately).
#define COTERIE_ROLL_INVESTIGATE "investigate"
/// Dice the coterie rolls to defend (Portillon pools). Negative = a penalty.
#define COTERIE_ROLL_PORTILLON "portillon"
/// Escaping pursuit / avoiding detection (Bolt Holes).
#define COTERIE_ROLL_ESCAPE "escape"
/// Pursuit and transit tests (Transit).
#define COTERIE_ROLL_PURSUIT "pursuit"
/// Tracing infiltrators (Police Station).
#define COTERIE_ROLL_TRACE "trace"
/// Negotiating with criminals (Prison).
#define COTERIE_ROLL_NEGOTIATE_CRIMINALS "negotiate_criminals"
/// Animalism spying through rats (Back Alleys).
#define COTERIE_ROLL_ANIMALISM_SPY "animalism_spy"
/// Brawl/Melee while the coterie fights together (Gangrel Pack Tactics).
#define COTERIE_ROLL_PACK_COMBAT "pack_combat"
/// Concealing the coterie's activities (difficulty mods only: Visibility).
#define COTERIE_ROLL_CONCEAL "conceal"

#define COTERIE_SUB_INTIMIDATION "intimidation"

// ---- Effect flags: query with has_effect() / coterie_effect_active() ----
/// A 1 on a hunting roll means tainted blood.
#define COTERIE_FX_TAINTED_ON_ONE "tainted_on_one"
/// Failed hunting tests become total failures.
#define COTERIE_FX_HUNT_FAIL_TOTAL "hunt_fail_total"
/// Enemies who breach the cult's security first ignore Portillon.
#define COTERIE_FX_IGNORE_PORTILLON_AFTER_BREACH "ignore_portillon_after_breach"
/// Meeting rival members in the domain needs a fury frenzy test.
#define COTERIE_FX_FURY_FRENZY_RIVALS "fury_frenzy_rivals"
/// Portillon (and Haven) drop by 2 if the police turn on the coterie.
#define COTERIE_FX_POLICE_BETRAYAL "police_betrayal"
/// Portillon dips while events run (Cultural Landmark).
#define COTERIE_FX_EVENT_PORTILLON_DIP "event_portillon_dip"
/// Weekly discounted feed at a set establishment (Built-in Flock).
#define COTERIE_FX_WEEKLY_FLOCK_FEED "weekly_flock_feed"
/// Immunity for specific crimes (Privileged).
#define COTERIE_FX_CRIME_IMMUNITY "crime_immunity"
/// Arson/destruction attempts only partly succeed (Firehouse).
#define COTERIE_FX_FIRE_RESISTANT "fire_resistant"
/// Foes with Influence/religious/medical ties get a die to infiltrate (City Hall, Hospital, Transitions).
#define COTERIE_FX_EASY_INFILTRATION "easy_infiltration"
/// Haven merits are granted/modified here (Mithraeum, Members Only, Abandoned Building, Transit).
#define COTERIE_FX_HAVEN_MERITS "haven_merits"

/// "Once per session" for clan merits. 0 on a merit means passive / unlimited.
#define COTERIE_ONCE_PER_SESSION 1

#define PREDATOR_ALLEYCAT "alleycat"
#define PREDATOR_BAGGER "bagger"
#define PREDATOR_BLOOD_LEECH "blood leech"
#define PREDATOR_CLEAVER "cleaver"
#define PREDATOR_CONSENSUALIST "consensualist"
#define PREDATOR_EXTORTIONIST "extortionist"
#define PREDATOR_FARMER "farmer"
#define PREDATOR_GRAVEROBBER "graverobber"
#define PREDATOR_GRIM_REAPER "grim reaper"
#define PREDATOR_MONTERO "montero"
#define PREDATOR_OSIRIS "osiris"
#define PREDATOR_PURSUER "pursuer"
#define PREDATOR_ROADSIDE_KILLER "roadside killer"
#define PREDATOR_SANDMAN "sandman"
#define PREDATOR_SCENE_QUEEN "scene queen"
#define PREDATOR_SIREN "siren"
#define PREDATOR_TRAPDOOR "trapdoor"

/// key (saved value) -> display name
GLOBAL_LIST_INIT(predator_types, list(
	PREDATOR_ALLEYCAT = "Alleycat",
	PREDATOR_BAGGER = "Bagger",
	PREDATOR_BLOOD_LEECH = "Blood Leech",
	PREDATOR_CLEAVER = "Cleaver",
	PREDATOR_CONSENSUALIST = "Consensualist",
	PREDATOR_EXTORTIONIST = "Extortionist",
	PREDATOR_FARMER = "Farmer",
	PREDATOR_GRAVEROBBER = "Graverobber",
	PREDATOR_GRIM_REAPER = "Grim Reaper",
	PREDATOR_MONTERO = "Montero",
	PREDATOR_OSIRIS = "Osiris",
	PREDATOR_PURSUER = "Pursuer",
	PREDATOR_ROADSIDE_KILLER = "Roadside Killer",
	PREDATOR_SANDMAN = "Sandman",
	PREDATOR_SCENE_QUEEN = "Scene Queen",
	PREDATOR_SIREN = "Siren",
	PREDATOR_TRAPDOOR = "Trapdoor",
))
