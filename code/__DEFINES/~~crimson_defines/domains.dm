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
