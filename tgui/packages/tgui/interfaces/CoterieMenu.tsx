import { useState } from 'react';
import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Card = { ref: string; name: string; clan: string; icon: string | null };
type Member = {
  ref: string;
  leader: boolean;
  online: boolean;
  live_name: string;
  card_age: number | null;
  cooling: boolean;
};
type CatalogEntry = {
  type: string;
  name: string;
  desc: string;
  dots: number;
  flaw: boolean;
  category: string;
  temperaments: string[];
  cult: boolean;
  clan: string | null;
  once: number;
};
type AreaRow = {
  ref: string;
  name: string;
  share: number;
  controller: string | null;
  held: boolean;
};
type Candidate = {
  ref: string;
  name: string;
  clan: string | null;
  blocked: string | null;
};

type Data = {
  in_coterie: boolean;
  can_create: boolean;
  max_members: number;
  cards: Card[];
  catalog: CatalogEntry[];
  // Below only when in a coterie
  name?: string;
  persistent?: boolean;
  roster_size?: number;
  is_leader?: boolean;
  self?: string;
  pool?: { total: number; spent: number; free: number };
  traits?: { chasse: number; lien: number; portillon: number; max: number };
  max_areas?: number;
  treasury?: number;
  owned?: string[];
  blocked?: Record<string, string>;
  uses_left?: Record<string, number>;
  has_cult?: boolean;
  members?: Member[];
  areas?: AreaRow[];
  here?: {
    name: string;
    share: number;
    controller: string | null;
    designated: boolean;
    eligible: boolean;
    threshold: number;
  };
  candidates?: Candidate[];
};

const TRAIT_INFO: Record<string, string> = {
  chasse:
    'Hunting value and size. Each dot lets you stake one more area and unlocks Chasse merits.',
  lien: 'Integration with locals. Adds dice to social and investigative rolls in your areas, and raises your cut of retail tribute, and unlocks Lien merits.',
  portillon:
    'Security against intruders. Mostly resists threats rather than adding dice. Unlocks Portillon merits.',
};

const age = (s: number | null) => {
  if (s === null) return 'never';
  if (s < 60) return `${s}s ago`;
  if (s < 3600) return `${Math.floor(s / 60)}m ago`;
  return `${Math.floor(s / 3600)}h ago`;
};

const Members = () => {
  const { act, data } = useBackend<Data>();
  const { members = [], cards, is_leader, self, max_members } = data;
  const cardByRef: Record<string, Card> = {};
  cards.forEach((c) => (cardByRef[c.ref] = c));

  return (
    <Section
      title={`Members (${members.length}/${max_members})`}
      buttons={
        is_leader && (
          <Button
            icon="sync"
            tooltip="Re-take everyone's card"
            onClick={() => act('refresh_all')}
          >
            Refresh all
          </Button>
        )
      }
    >
      <Stack wrap>
        {members.map((m) => {
          const card = cardByRef[m.ref];
          const mine = m.ref === self;
          return (
            <Stack.Item key={m.ref} m={0.5} style={{ width: '170px' }}>
              <Box
                p={1}
                style={{
                  border: m.leader ? '1px solid #f0c040' : '1px solid #2a3440',
                  background: 'rgba(255,255,255,0.03)',
                  textAlign: 'center',
                }}
              >
                {card?.icon ? (
                  <img
                    src={`data:image/png;base64,${card.icon}`}
                    style={{
                      width: '64px',
                      height: '64px',
                      imageRendering: 'pixelated',
                    }}
                  />
                ) : (
                  <Box
                    style={{ width: '64px', height: '64px', margin: '0 auto' }}
                  />
                )}
                <Box bold>
                  {card?.name ?? m.live_name}
                  {mine && ' (you)'}
                </Box>
                <Box color="label" fontSize="11px">
                  {card?.clan}
                  {m.leader && ' · Leader'}
                </Box>
                <Box color={m.online ? 'good' : 'grey'} fontSize="11px">
                  {m.online ? 'Online' : 'Away'}
                </Box>
                <Box color="label" fontSize="11px">
                  Card taken {age(m.card_age)}
                </Box>
                <Box mt={0.5}>
                  {(mine || is_leader) && (
                    <Button
                      compact
                      icon="sync"
                      disabled={m.cooling}
                      tooltip="Update how this card looks"
                      onClick={() => act('refresh_card', { ref: m.ref })}
                    />
                  )}
                  {is_leader && !mine && (
                    <>
                      <Button
                        compact
                        icon="crown"
                        tooltip="Make leader"
                        onClick={() => act('promote', { ref: m.ref })}
                      />
                      <Button.Confirm
                        compact
                        icon="user-minus"
                        color="bad"
                        confirmContent="Sure?"
                        tooltip="Remove from coterie"
                        onClick={() => act('kick', { ref: m.ref })}
                      />
                    </>
                  )}
                </Box>
              </Box>
            </Stack.Item>
          );
        })}
      </Stack>
    </Section>
  );
};

const Pool = () => {
  const { act, data } = useBackend<Data>();
  const { pool, traits, is_leader, max_areas, treasury } = data;
  if (!pool || !traits) return null;
  const rows: ['chasse' | 'lien' | 'portillon', string][] = [
    ['chasse', 'Chasse'],
    ['lien', 'Lien'],
    ['portillon', 'Portillon'],
  ];
  return (
    <Section
      title="Domain"
      buttons={
        <Box color="label">
          {pool.free} free of {pool.total} dots
        </Box>
      }
    >
      <LabeledList>
        {rows.map(([key, label]) => (
          <LabeledList.Item
            key={key}
            label={label}
            buttons={
              is_leader && (
                <>
                  <Button
                    compact
                    icon="minus"
                    disabled={traits[key] <= 0}
                    onClick={() => act('lower_trait', { trait: key })}
                  />
                  <Button
                    compact
                    icon="plus"
                    disabled={traits[key] >= traits.max || pool.free < 1}
                    onClick={() => act('buy_trait', { trait: key })}
                  />
                </>
              )
            }
          >
            <Box inline bold mr={1}>
              {'●'.repeat(traits[key]) + '○'.repeat(traits.max - traits[key])}
            </Box>
            <Box inline color="label" fontSize="11px">
              {TRAIT_INFO[key]}
            </Box>
          </LabeledList.Item>
        ))}
        <LabeledList.Item label="Areas staked">
          {max_areas} max
        </LabeledList.Item>
        <LabeledList.Item label="Treasury">${treasury}</LabeledList.Item>
      </LabeledList>
    </Section>
  );
};

const Areas = () => {
  const { act, data } = useBackend<Data>();
  const { areas = [], here, is_leader, max_areas = 0 } = data;
  return (
    <Section title={`Staked areas (${areas.length}/${max_areas})`}>
      {areas.length === 0 && <Box color="label">No areas staked yet.</Box>}
      {areas.map((a) => (
        <Stack key={a.ref} align="center" mb={0.5}>
          <Stack.Item grow>
            <Box bold>{a.name}</Box>
            <Box color={a.held ? 'good' : 'bad'} fontSize="11px">
              {a.held
                ? `Held: ${a.controller} at ${a.share}%`
                : `Lost: nobody allied holds enough (${a.share}%). Buffs are off.`}
            </Box>
          </Stack.Item>
          {is_leader && (
            <Stack.Item>
              <Button
                compact
                color="bad"
                icon="times"
                onClick={() => act('release_area', { ref: a.ref })}
              >
                Release
              </Button>
            </Stack.Item>
          )}
        </Stack>
      ))}
      {here && (
        <Box mt={1} pt={1} style={{ borderTop: '1px solid #2a3440' }}>
          <Box color="label" fontSize="12px">
            You are in <b>{here.name}</b>:{' '}
            {here.controller
              ? `${here.controller} controls ${here.share}%`
              : `uncontrolled (leader has ${here.share}%, needs ${here.threshold}%)`}
          </Box>
          {is_leader && (
            <Button
              mt={0.5}
              icon="flag"
              disabled={
                here.designated || !here.eligible || areas.length >= max_areas
              }
              tooltip={
                here.designated
                  ? 'Already staked'
                  : !here.eligible
                    ? 'A member’s clan (or ally) must control this area'
                    : areas.length >= max_areas
                      ? 'Not enough Chasse'
                      : undefined
              }
              onClick={() => act('designate_here')}
            >
              Stake this area
            </Button>
          )}
        </Box>
      )}
    </Section>
  );
};

// [key, tab label, heading shown above the list]
const TABS: [string, string, string][] = [
  ['chasse', 'Chasse', 'Hunting grounds'],
  ['lien', 'Lien', 'Integration'],
  ['portillon', 'Portillon', 'Security'],
  ['advantage', 'Advantages', 'Coterie advantages'],
  ['clan', 'Clan', 'Clan merits'],
  ['general', 'Other', 'Other merits'],
  ['flaw', 'Flaws', 'Flaws (refund dots)'],
];

const Merits = () => {
  const { act, data } = useBackend<Data>();
  const {
    catalog,
    owned = [],
    blocked = {},
    uses_left = {},
    pool,
    is_leader,
  } = data;
  const [tab, setTab] = useState('chasse');

  const entry = (c: CatalogEntry) => {
    const flaw = c.flaw;
    const has = owned.includes(c.type);
    const why = blocked[c.type];
    const left = uses_left[c.type];
    const tooFew = !flaw && (pool?.free ?? 0) < c.dots;
    return (
      <Stack key={c.type} align="center" mb={0.5}>
        <Stack.Item grow>
          <Box bold>
            {c.name}{' '}
            <Box inline color="label">
              ({flaw ? '+' : ''}
              {c.dots})
            </Box>
            {c.cult && (
              <Box inline ml={1} color="average" fontSize="11px">
                Cult
              </Box>
            )}
            {c.clan && (
              <Box inline ml={1} color="average" fontSize="11px">
                {c.clan}
              </Box>
            )}
          </Box>
          {c.temperaments.length > 0 && (
            <Box color="grey" fontSize="10px">
              {c.temperaments.join(' / ')}
            </Box>
          )}
          <Box color="label" fontSize="11px">
            {c.desc}
          </Box>
          {!has && why && (
            <Box color="bad" fontSize="11px">
              Unavailable: {why}
            </Box>
          )}
        </Stack.Item>
        {has && left !== undefined && (
          <Stack.Item>
            <Button
              compact
              icon="bolt"
              disabled={left < 1}
              tooltip={
                left < 1 ? 'Already used this session' : 'Once per session'
              }
              onClick={() => act('use_merit', { type: c.type })}
            >
              Invoke ({left} left)
            </Button>
          </Stack.Item>
        )}
        {is_leader ? (
          <Stack.Item>
            {has ? (
              <Button
                compact
                color="bad"
                disabled={flaw && (pool?.free ?? 0) < c.dots}
                onClick={() => act('drop_merit', { type: c.type })}
              >
                Drop
              </Button>
            ) : (
              <Button
                compact
                color="good"
                disabled={tooFew || !!why}
                tooltip={why}
                onClick={() => act('buy_merit', { type: c.type })}
              >
                {flaw ? 'Take' : 'Buy'}
              </Button>
            )}
          </Stack.Item>
        ) : (
          has && (
            <Stack.Item>
              <Box color="good">Active</Box>
            </Stack.Item>
          )
        )}
      </Stack>
    );
  };

  const inTab = (key: string) =>
    key === 'flaw'
      ? catalog.filter((c) => c.flaw)
      : catalog.filter((c) => !c.flaw && c.category === key);

  const visible = TABS.filter(([key]) => inTab(key).length > 0);
  const current = visible.find(([key]) => key === tab) ?? visible[0];
  if (!current) return null;
  const rows = inTab(current[0]);

  return (
    <Section title="Merits">
      <Tabs>
        {visible.map(([key, label]) => (
          <Tabs.Tab
            key={key}
            selected={key === current[0]}
            onClick={() => setTab(key)}
          >
            {label}
          </Tabs.Tab>
        ))}
      </Tabs>
      <Box color="label" fontSize="11px" mb={1}>
        {current[2]}
      </Box>
      <Box pr={1} style={{ maxHeight: '480px', overflowY: 'auto' }}>
        {rows.map(entry)}
      </Box>
    </Section>
  );
};

const Invites = () => {
  const { act, data } = useBackend<Data>();
  const { candidates = [], members = [], max_members } = data;
  const full = members.length >= max_members;
  return (
    <Section title="Invite" scrollable height="180px">
      <Box color="label" fontSize="11px" mb={1}>
        Only kindred whose clan is allied with every member's clan can join.
      </Box>
      {candidates.map((c) => (
        <Stack key={c.ref} align="center">
          <Stack.Item grow>
            <Box>{c.name}</Box>
            <Box color="label" fontSize="11px">
              {c.clan ?? 'Clanless'}
              {c.blocked && ` · ${c.blocked}`}
            </Box>
          </Stack.Item>
          <Stack.Item>
            <Button
              compact
              icon="envelope"
              disabled={!!c.blocked || full}
              onClick={() => act('invite', { target: c.ref })}
            >
              Invite
            </Button>
          </Stack.Item>
        </Stack>
      ))}
    </Section>
  );
};

export const CoterieMenu = () => {
  const { act, data } = useBackend<Data>();
  const { in_coterie, can_create, name, is_leader, persistent, roster_size } =
    data;

  return (
    <Window width={900} height={720} title="Coterie">
      <Window.Content scrollable>
        {!in_coterie ? (
          <Section title="Coterie">
            <NoticeBox info>
              A coterie is a small group of kindred from allied clans. Members
              pool dots into a shared domain, stake out areas their clans
              control, and share the benefits.
            </NoticeBox>
            <Button
              icon="users"
              disabled={!can_create}
              tooltip={can_create ? undefined : 'You need a clan to found one'}
              onClick={() => act('create')}
            >
              Found a coterie
            </Button>
          </Section>
        ) : (
          <Stack vertical>
            <Stack.Item>
              <Section
                title={name}
                buttons={
                  <>
                    {is_leader && (
                      <>
                        <Button.Checkbox
                          checked={!!persistent}
                          tooltip="Remember this coterie, its dots and merits, and the alliances between its members' clans on this map. Members rejoin automatically on the characters they joined with. Staked areas and the treasury reset each round."
                          onClick={() => act('toggle_persistent')}
                        >
                          Persistent
                        </Button.Checkbox>
                        <Button icon="pen" onClick={() => act('rename')}>
                          Rename
                        </Button>
                        <Button.Confirm
                          icon="skull"
                          color="bad"
                          confirmContent="Disband?"
                          onClick={() => act('disband')}
                        >
                          Disband
                        </Button.Confirm>
                      </>
                    )}
                    <Button.Confirm
                      icon="sign-out-alt"
                      color="bad"
                      confirmContent="Leave?"
                      onClick={() => act('leave')}
                    >
                      Leave
                    </Button.Confirm>
                  </>
                }
              >
                <Box color="label">
                  Your coterie's domain traits and merits belong to the group,
                  not to you. If you leave, you take nothing with you.
                </Box>
                {persistent && (
                  <Box mt={1} color="good">
                    Persistent on this map: {roster_size} on the roster. Each
                    member's character is linked to the coterie and rejoins when
                    played, if their clan is allied with those present. Leaving
                    or being removed breaks the link.
                  </Box>
                )}
              </Section>
            </Stack.Item>
            <Stack.Item>
              <Members />
            </Stack.Item>
            <Stack.Item>
              <Stack>
                <Stack.Item grow basis="50%">
                  <Pool />
                  <Areas />
                  {is_leader && <Invites />}
                </Stack.Item>
                <Stack.Item grow basis="50%">
                  <Merits />
                </Stack.Item>
              </Stack>
            </Stack.Item>
          </Stack>
        )}
      </Window.Content>
    </Window>
  );
};
