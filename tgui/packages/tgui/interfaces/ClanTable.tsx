import { useEffect, useRef, useState } from 'react';
import { Box, Button, Section, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Tool = 'pen' | 'erase' | 'claim' | 'release';

type Stroke = {
  id: string;
  z: number;
  color: string;
  width: number;
  author: string;
  points: number[]; // flat x, y, x, y in map-image pixels
};

type DomainRow = {
  id: string;
  name: string;
  color: string;
  turfs: number;
  prince: string | null;
  prince_online: boolean;
  allies: string[];
  pending: boolean;
  own: boolean;
};

type Level = {
  z: number;
  label: string;
  image: string | null;
  width: number;
  height: number;
  mult: number;
  min_x: number;
  min_y: number;
  layers: { id: string; image: string }[];
};

const NO_LEVEL: Level = {
  z: 0,
  label: '',
  image: null,
  width: 0,
  height: 0,
  mult: 1,
  min_x: 0,
  min_y: 0,
  layers: [],
};

type Data = {
  levels: Level[];
  default_z: number;
  domains: DomainRow[];
  strokes: Stroke[];
  viewers: string[];
  can_draw: boolean;
  is_prince: boolean;
  own_id: string | null;
  own_color: string | null;
  budget: number;
  held: number;
  influence: number;
};

const PALETTE = [
  '#ffffff',
  '#ff4d4d',
  '#ffb84d',
  '#ffe94d',
  '#6bdc6b',
  '#4dd2ff',
  '#6f7bff',
  '#d36bff',
  '#000000',
];
const WIDTHS = [3, 6, 12];
const BRUSHES = [1, 2, 3, 5];
const MAX_POINTS = 300; // keep in step with CLAN_TABLE_MAX_STROKE_POINTS
const MAX_CELLS = 600; // keep in step with CLAN_TABLE_MAX_PAINT_BATCH
const MIN_STEP = 5; // board units between recorded points
const BOARD_TARGET = 1000; // board resolution: map is upscaled to roughly this many units

const newId = () =>
  (Math.random().toString(36).slice(2, 10) + Date.now().toString(36)).slice(
    0,
    16,
  );

const distToSegment = (
  px: number,
  py: number,
  ax: number,
  ay: number,
  bx: number,
  by: number,
) => {
  const dx = bx - ax;
  const dy = by - ay;
  const len2 = dx * dx + dy * dy;
  const t = len2
    ? Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2))
    : 0;
  return Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
};

const drawStroke = (
  ctx: CanvasRenderingContext2D,
  points: number[],
  color: string,
  width: number,
) => {
  if (points.length < 2) return;
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  ctx.lineWidth = width;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  if (points.length === 2) {
    ctx.beginPath();
    ctx.arc(points[0], points[1], width / 2, 0, Math.PI * 2);
    ctx.fill();
    return;
  }
  ctx.beginPath();
  ctx.moveTo(points[0], points[1]);
  for (let i = 2; i < points.length; i += 2) {
    ctx.lineTo(points[i], points[i + 1]);
  }
  ctx.stroke();
};

type BoardProps = {
  level: number;
  tool: Tool;
  color: string;
  width: number;
  brush: number;
  zoom: number;
  showClaims: boolean;
};

type Draft = {
  id: string;
  z: number;
  color: string;
  width: number;
  points: number[];
  sent: number;
};

const MapBoard = (props: BoardProps) => {
  const { act, data } = useBackend<Data>();
  const { can_draw, is_prince } = data;
  const { level, tool, color, width, brush, zoom, showClaims } = props;
  const map = data.levels.find((l) => l.z === level) ?? NO_LEVEL;
  const layers = map.layers;
  // Strokes are per level: only this level's are drawn, hit-tested and erased.
  const strokes = data.strokes.filter((s) => s.z === level);

  const canvasRef = useRef<HTMLCanvasElement>(null);
  const viewRef = useRef<HTMLDivElement>(null);
  const [view, setView] = useState({ w: 0, h: 0 });
  const draft = useRef<Draft | null>(null);
  const finished = useRef<(Draft & { t: number })[]>([]);
  const cells = useRef<Map<string, [number, number]>>(new Map());
  const erased = useRef<Set<string>>(new Set());
  const flushTimer = useRef<number | null>(null);
  const dragging = useRef(false);

  // Board units: the map image upscaled by S so strokes and brushes are smooth.
  const S = Math.max(
    1,
    Math.round(BOARD_TARGET / Math.max(map.width, map.height, 1)),
  );
  const W = map.width * S;
  const H = map.height * S;
  const cell = map.mult * S; // one turf in board units
  const fit = view.w && view.h ? Math.min(view.w / W, view.h / H) : 1;
  const scale = fit * zoom;

  // Track the viewport so the map fills it.
  useEffect(() => {
    const el = viewRef.current;
    if (!el) return;
    const update = () => setView({ w: el.clientWidth, h: el.clientHeight });
    update();
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => ro.disconnect();
  }, [map.image, level]);

  // A half-finished brush stroke makes no sense on another level.
  useEffect(() => {
    cells.current.clear();
  }, [level]);

  const toWorld = (x: number, y: number): [number, number] => [
    map.min_x + Math.floor(x / cell),
    map.min_y + Math.floor((H - 1 - y) / cell),
  ];

  const pointerPos = (e: React.PointerEvent): [number, number] => {
    const rect = canvasRef.current!.getBoundingClientRect();
    const x = ((e.clientX - rect.left) * W) / rect.width;
    const y = ((e.clientY - rect.top) * H) / rect.height;
    return [
      Math.max(0, Math.min(W - 1, Math.round(x))),
      Math.max(0, Math.min(H - 1, Math.round(y))),
    ];
  };

  const redraw = () => {
    const canvas = canvasRef.current;
    const ctx = canvas?.getContext('2d');
    if (!canvas || !ctx) return;
    ctx.clearRect(0, 0, canvas.width, canvas.height);

    const now = Date.now();
    finished.current = finished.current.filter(
      (f) => now - f.t < 3000 && !strokes.some((s) => s.id === f.id),
    );
    const own = draft.current?.id;
    for (const s of strokes) {
      if (s.id !== own) drawStroke(ctx, s.points, s.color, s.width);
    }
    for (const f of finished.current) {
      if (f.z === level) drawStroke(ctx, f.points, f.color, f.width);
    }
    if (draft.current) {
      drawStroke(
        ctx,
        draft.current.points,
        draft.current.color,
        draft.current.width,
      );
    }

    if (cells.current.size) {
      ctx.fillStyle =
        tool === 'claim' ? 'rgba(60,255,122,0.5)' : 'rgba(255,74,74,0.5)';
      cells.current.forEach(([wx, wy]) => {
        ctx.fillRect(
          (wx - map.min_x) * cell,
          H - (wy - map.min_y + 1) * cell,
          cell,
          cell,
        );
      });
    }
  };

  // Redraw after every render (new server data, zoom, tool change).
  useEffect(redraw);

  // Never leave the flush timer running if the window closes mid-stroke.
  useEffect(
    () => () => {
      if (flushTimer.current !== null) window.clearInterval(flushTimer.current);
    },
    [],
  );

  const flushDraft = () => {
    const d = draft.current;
    if (!d || d.points.length <= d.sent) return;
    act('stroke_append', { id: d.id, points: d.points.slice(d.sent) });
    d.sent = d.points.length;
  };

  const flushCells = () => {
    if (!cells.current.size) return;
    act('paint_claims', {
      z: level,
      mode: tool,
      cells: Array.from(cells.current.values()),
    });
    cells.current.clear();
  };

  const addBrush = (x: number, y: number) => {
    const [wx, wy] = toWorld(x, y);
    const r = brush - 1;
    for (let dx = -r; dx <= r; dx++) {
      for (let dy = -r; dy <= r; dy++) {
        if (dx * dx + dy * dy <= r * r + r) {
          cells.current.set(`${wx + dx},${wy + dy}`, [wx + dx, wy + dy]);
        }
      }
    }
    if (cells.current.size >= MAX_CELLS) flushCells();
  };

  const eraseAt = (x: number, y: number) => {
    for (const s of strokes) {
      if (erased.current.has(s.id)) continue;
      const p = s.points;
      const tol = Math.max(10, s.width / 2 + 4);
      let hit = p.length === 2 && Math.hypot(p[0] - x, p[1] - y) <= tol;
      for (let i = 2; i < p.length && !hit; i += 2) {
        hit = distToSegment(x, y, p[i - 2], p[i - 1], p[i], p[i + 1]) <= tol;
      }
      if (hit) {
        erased.current.add(s.id);
        act('erase_stroke', { id: s.id });
        return;
      }
    }
  };

  const canUse =
    ((tool === 'pen' || tool === 'erase') && can_draw) ||
    ((tool === 'claim' || tool === 'release') && is_prince);

  const onDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (e.button !== 0 || !canUse) return;
    e.currentTarget.setPointerCapture(e.pointerId);
    dragging.current = true;
    const [x, y] = pointerPos(e);
    if (tool === 'pen') {
      const id = newId();
      draft.current = { id, z: level, color, width, points: [x, y], sent: 2 };
      act('stroke_begin', { id, z: level, color, width, points: [x, y] });
      flushTimer.current = window.setInterval(flushDraft, 250);
    } else if (tool === 'erase') {
      eraseAt(x, y);
    } else {
      addBrush(x, y);
    }
    redraw();
  };

  const onMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (!dragging.current) return;
    const [x, y] = pointerPos(e);
    if (tool === 'pen' && draft.current) {
      const p = draft.current.points;
      if (
        p.length < MAX_POINTS * 2 &&
        Math.hypot(x - p[p.length - 2], y - p[p.length - 1]) >= MIN_STEP
      ) {
        p.push(x, y);
      }
    } else if (tool === 'erase') {
      eraseAt(x, y);
    } else if (tool === 'claim' || tool === 'release') {
      addBrush(x, y);
    }
    redraw();
  };

  const onUp = () => {
    if (!dragging.current) return;
    dragging.current = false;
    if (flushTimer.current !== null) {
      window.clearInterval(flushTimer.current);
      flushTimer.current = null;
    }
    if (tool === 'pen' && draft.current) {
      flushDraft();
      // Keep drawing it locally until the server copy arrives.
      finished.current.push({ ...draft.current, t: Date.now() });
      draft.current = null;
    } else if (tool === 'claim' || tool === 'release') {
      flushCells();
    }
    erased.current.clear();
    redraw();
  };

  if (!map.image) {
    return (
      <Section fill title="Map">
        <Box color="bad">
          The table can't find a map for this level. (Has the minimap been
          generated yet?)
        </Box>
      </Section>
    );
  }

  return (
    <div
      ref={viewRef}
      style={{
        width: '100%',
        height: '100%',
        overflow: 'auto',
        background: '#05080b',
        border: '1px solid #2a3440',
      }}
    >
      <div
        style={{
          width: W * scale,
          height: H * scale,
          position: 'relative',
          margin: '0 auto',
        }}
      >
        <div
          style={{
            width: W,
            height: H,
            transform: `scale(${scale})`,
            transformOrigin: 'top left',
            position: 'absolute',
            left: 0,
            top: 0,
          }}
        >
          <div
            style={{
              width: map.width,
              height: map.height,
              transform: `scale(${S})`,
              transformOrigin: 'top left',
              position: 'absolute',
              left: 0,
              top: 0,
            }}
          >
            <img
              src={`data:image/png;base64,${map.image}`}
              style={{
                display: 'block',
                imageRendering: 'pixelated',
                pointerEvents: 'none',
              }}
            />
            {showClaims &&
              layers.map((l) => (
                <img
                  key={l.id}
                  src={`data:image/png;base64,${l.image}`}
                  style={{
                    position: 'absolute',
                    left: 0,
                    bottom: 0,
                    imageRendering: 'pixelated',
                    pointerEvents: 'none',
                  }}
                />
              ))}
          </div>
          <canvas
            ref={canvasRef}
            width={W}
            height={H}
            onPointerDown={onDown}
            onPointerMove={onMove}
            onPointerUp={onUp}
            onPointerCancel={onUp}
            style={{
              position: 'absolute',
              left: 0,
              top: 0,
              touchAction: 'none',
              cursor: canUse ? 'crosshair' : 'not-allowed',
            }}
          />
        </div>
      </div>
    </div>
  );
};

const HINTS: Record<Tool, string> = {
  pen: 'Drag to draw. Everyone with the table open sees it live.',
  erase:
    'Drag over a line to erase it. You can erase your own; Princes can erase any.',
  claim:
    'Drag to claim ground. Unowned turfs cost 1 influence. Enemy ground costs more and must border your domain. Allied ground is off limits.',
  release: 'Drag over your own claimed turfs to give them up.',
};

export const ClanTable = () => {
  const { act, data } = useBackend<Data>();
  const { can_draw, is_prince, own_color, domains, viewers } = data;

  const [selectedZ, setSelectedZ] = useState<number | null>(null);
  const [tool, setTool] = useState<Tool>('pen');
  const [color, setColor] = useState('#ffffff');
  const [width, setWidth] = useState(6);
  const [brush, setBrush] = useState(2);
  const [zoom, setZoom] = useState(1);
  const [showClaims, setShowClaims] = useState(true);

  const levels = data.levels;
  const level = levels.some((l) => l.z === selectedZ)
    ? (selectedZ as number)
    : data.default_z;
  const levelIndex = levels.findIndex((l) => l.z === level);
  const goLevel = (delta: number) => {
    const next = levels[levelIndex + delta];
    if (next) setSelectedZ(next.z);
  };

  const palette =
    own_color && !PALETTE.includes(own_color)
      ? [own_color, ...PALETTE]
      : PALETTE;
  const byId: Record<string, DomainRow> = {};
  domains.forEach((d) => (byId[d.id] = d));

  return (
    <Window width={1180} height={780} title="Clan War Table">
      <Window.Content>
        <Stack fill>
          <Stack.Item grow style={{ minWidth: 0 }}>
            <MapBoard
              level={level}
              tool={tool}
              color={color}
              width={width}
              brush={brush}
              zoom={zoom}
              showClaims={showClaims}
            />
          </Stack.Item>
          <Stack.Item basis="310px">
            <Stack fill vertical>
              <Stack.Item>
                <Section title="Tools">
                  <Stack wrap>
                    <Stack.Item>
                      <Button
                        icon="pen"
                        selected={tool === 'pen'}
                        disabled={!can_draw}
                        onClick={() => setTool('pen')}
                      >
                        Draw
                      </Button>
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon="eraser"
                        selected={tool === 'erase'}
                        disabled={!can_draw}
                        onClick={() => setTool('erase')}
                      >
                        Erase
                      </Button>
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon="plus"
                        color="good"
                        selected={tool === 'claim'}
                        disabled={!is_prince}
                        tooltip={is_prince ? undefined : 'Princes only'}
                        onClick={() => setTool('claim')}
                      >
                        Claim
                      </Button>
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon="minus"
                        color="bad"
                        selected={tool === 'release'}
                        disabled={!is_prince}
                        tooltip={is_prince ? undefined : 'Princes only'}
                        onClick={() => setTool('release')}
                      >
                        Release
                      </Button>
                    </Stack.Item>
                  </Stack>
                  <Box mt={1} color="label" fontSize="12px">
                    {HINTS[tool]}
                  </Box>
                  {(tool === 'pen' || tool === 'erase') && (
                    <Box mt={1}>
                      {tool === 'pen' && (
                        <>
                          <Box inline mr={1} color="label">
                            Colour
                          </Box>
                          {palette.map((c) => (
                            <Box
                              key={c}
                              inline
                              mr={0.5}
                              onClick={() => setColor(c)}
                              style={{
                                width: '18px',
                                height: '18px',
                                background: c,
                                cursor: 'pointer',
                                verticalAlign: 'middle',
                                border:
                                  c === color
                                    ? '2px solid #f0c040'
                                    : '1px solid #555',
                              }}
                            />
                          ))}
                          <Box mt={1}>
                            <Box inline mr={1} color="label">
                              Width
                            </Box>
                            {WIDTHS.map((w) => (
                              <Button
                                key={w}
                                compact
                                selected={w === width}
                                onClick={() => setWidth(w)}
                              >
                                {w}
                              </Button>
                            ))}
                          </Box>
                        </>
                      )}
                    </Box>
                  )}
                  {(tool === 'claim' || tool === 'release') && (
                    <Box mt={1}>
                      <Box inline mr={1} color="label">
                        Brush
                      </Box>
                      {BRUSHES.map((b) => (
                        <Button
                          key={b}
                          compact
                          selected={b === brush}
                          onClick={() => setBrush(b)}
                        >
                          {b}
                        </Button>
                      ))}
                    </Box>
                  )}
                </Section>
              </Stack.Item>
              {levels.length > 1 && (
                <Stack.Item>
                  <Section
                    title="Level"
                    buttons={
                      <>
                        <Button
                          compact
                          icon="arrow-up"
                          tooltip="Up one level"
                          disabled={levelIndex >= levels.length - 1}
                          onClick={() => goLevel(1)}
                        />
                        <Button
                          compact
                          icon="arrow-down"
                          tooltip="Down one level"
                          disabled={levelIndex <= 0}
                          onClick={() => goLevel(-1)}
                        />
                      </>
                    }
                  >
                    <Stack wrap>
                      {[...levels].reverse().map((l) => (
                        <Stack.Item key={l.z}>
                          <Button
                            selected={l.z === level}
                            tooltip={`z-level ${l.z}`}
                            onClick={() => setSelectedZ(l.z)}
                          >
                            {l.label}
                          </Button>
                        </Stack.Item>
                      ))}
                    </Stack>
                    <Box mt={1} color="label" fontSize="12px">
                      Drawings are per level. Claims are shown and edited on the
                      level you are viewing.
                    </Box>
                  </Section>
                </Stack.Item>
              )}
              <Stack.Item>
                <Section title="View">
                  <Button
                    icon="search-minus"
                    onClick={() => setZoom(Math.max(1, zoom / 1.25))}
                  />
                  <Button mx={1} onClick={() => setZoom(1)}>
                    Fit {zoom > 1 ? `×${zoom.toFixed(1)}` : ''}
                  </Button>
                  <Button
                    icon="search-plus"
                    onClick={() => setZoom(Math.min(8, zoom * 1.25))}
                  />
                  <Button
                    ml={1}
                    icon={showClaims ? 'eye' : 'eye-slash'}
                    selected={showClaims}
                    onClick={() => setShowClaims(!showClaims)}
                  >
                    Claims
                  </Button>
                  {is_prince && (
                    <Button.Confirm
                      ml={1}
                      icon="trash"
                      color="bad"
                      confirmContent="Wipe board?"
                      onClick={() => act('clear_strokes')}
                    >
                      Clear
                    </Button.Confirm>
                  )}
                  <Box mt={1} color="label" fontSize="12px">
                    At the table: {viewers.join(', ') || 'nobody'}
                  </Box>
                </Section>
              </Stack.Item>
              <Stack.Item grow>
                <Section
                  fill
                  scrollable
                  title="Domains"
                  buttons={
                    <Box color="label" fontSize="12px">
                      {data.held}/{data.budget} turfs
                    </Box>
                  }
                >
                  <Stack vertical>
                    {domains.map((d) => {
                      const allied = !!byId[data.own_id ?? '']?.allies.includes(
                        d.id,
                      );
                      return (
                        <Stack.Item key={d.id}>
                          <Stack align="center">
                            <Stack.Item>
                              <Box
                                style={{
                                  width: '12px',
                                  height: '12px',
                                  background: d.color,
                                }}
                              />
                            </Stack.Item>
                            <Stack.Item grow>
                              <Box bold={d.own}>
                                {d.name}
                                {d.own && ' (you)'}
                              </Box>
                              <Box color="label" fontSize="11px">
                                {d.turfs} turfs ·{' '}
                                {d.prince ? `Prince ${d.prince}` : 'no Prince'}
                                {allied && ' · allied'}
                              </Box>
                            </Stack.Item>
                            <Stack.Item>
                              {is_prince && !d.own && allied && (
                                <Button.Confirm
                                  compact
                                  color="bad"
                                  confirmContent="Sure?"
                                  onClick={() =>
                                    act('break_alliance', { domain: d.id })
                                  }
                                >
                                  Break
                                </Button.Confirm>
                              )}
                              {is_prince && !d.own && !allied && (
                                <Button
                                  compact
                                  icon="handshake"
                                  disabled={!d.prince_online || d.pending}
                                  tooltip={
                                    d.pending
                                      ? 'Awaiting a reply or cooling down'
                                      : !d.prince_online
                                        ? 'Their Prince is not available'
                                        : undefined
                                  }
                                  onClick={() =>
                                    act('propose_alliance', { domain: d.id })
                                  }
                                >
                                  Ally
                                </Button>
                              )}
                            </Stack.Item>
                          </Stack>
                        </Stack.Item>
                      );
                    })}
                  </Stack>
                  {data.own_id && (
                    <Box mt={2} color="label" fontSize="12px">
                      Influence: {data.influence}
                    </Box>
                  )}
                </Section>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
