// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does hunting monsters with a friend in a shared 3D world feel better than alone?
// Date: 2026-11-28
// Mythical Empires Online: the game. The starter's check hooks are kept: the fixed step, the
// clock hook, window.game, and the play and figures scenes.
'use strict';
(() => {
  // ---- Built to be checked ----------------------------------------------------------------
  const params = new URLSearchParams(location.search);
  const tune = new Proxy({}, { get: (_, k) => CONFIG[k].value });
  const STEP = 1 / 60;
  const TITLE = 'Mythical Empires Online';
  const CONTROLS = ['Phone: left thumb moves, drag right to look, tap a monster to attack', 'Computer: WASD, drag to look, Tab target, 1-4 abilities, Enter chat, B gear'];
  const clock = window.GAME_CLOCK || { now: () => performance.now() / 1000 };
  const CHEAP = params.get('render') === 'cheap';
  function makeRng(s) {
    return () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), s | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  }
  const SEED = params.get('seed') ? Number(params.get('seed')) : CHEAP ? CONFIG.seed : (CONFIG.seed ^ (Date.now() & 0x7fffffff));
  const rng = makeRng(SEED);       // gameplay: loot, damage rolls, monster choices
  const fxr = makeRng(4242);       // looks only
  const events = [];

  const D = GAME_DATA, T = THREE, WD = World;
  const $ = id => document.getElementById(id);
  const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
  const angDiff = (a, b) => Math.atan2(Math.sin(a - b), Math.cos(a - b));
  const BAD_CHARS = new RegExp('[\\u0000-\\u001f\\u007f\\u200b-\\u200f\\u2028-\\u202e]', 'g');
  const fmtGold = g => `${Math.floor(g).toLocaleString('en-US')} gold`;

  // ---- Renderer -------------------------------------------------------------------------
  const canvas = $('game');
  const renderer = new T.WebGLRenderer({ canvas, antialias: !CHEAP, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(devicePixelRatio || 1, CHEAP ? 1 : 1.6));
  const scene = new T.Scene();
  const FOG = new T.Color('#d8d0c0');
  scene.fog = new T.Fog(FOG, 30, tune.view_distance); scene.background = FOG;
  const camera = new T.PerspectiveCamera(58, 1, 0.3, 700);
  scene.add(new T.HemisphereLight('#c9dcff', '#5a4a30', 0.62));
  const sun = new T.DirectionalLight('#ffe2b8', 0.78); sun.position.set(-80, 120, 60); scene.add(sun);
  function fit() {
    renderer.setSize(innerWidth, innerHeight, false);
    canvas.style.width = innerWidth + 'px'; canvas.style.height = innerHeight + 'px';
    camera.aspect = innerWidth / Math.max(1, innerHeight); camera.updateProjectionMatrix();
    document.body.classList.toggle('portrait', innerHeight > innerWidth);
  }
  addEventListener('resize', fit); fit();
  const world = WD.build(scene, makeRng(7), CHEAP);
  const H = (x, z) => WD.height(x, z);

  // ---- Audio ----------------------------------------------------------------------------
  let audio = null, muted = false;
  function startAudio() {
    if (!audio) { try { const ac = window.GAME_AUDIO || new (window.AudioContext || window.webkitAudioContext)(); const out = ac.createGain(); out.gain.value = tune.volume; out.connect(ac.destination); audio = { ac, out }; } catch (e) { return; } }
    if (audio.ac.state === 'suspended') audio.ac.resume();
  }
  function tone(f, dur, type = 'sine', vol = 0.15, delay = 0, slide = 0) {
    if (!audio || muted) return;
    const t = audio.ac.currentTime + delay, o = audio.ac.createOscillator(), g = audio.ac.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t); if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(20, f * slide), t + dur);
    g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + dur); o.connect(g).connect(audio.out); o.start(t); o.stop(t + dur + 0.02);
  }
  const lastSfx = {};
  function sfx(n) {
    const now = clock.now(); if (now - (lastSfx[n] || 0) < 0.05) return; lastSfx[n] = now;
    switch (n) {
      case 'hit': tone(180 + fxr() * 60, 0.08, 'triangle', 0.12, 0, 0.5); break;
      case 'crit': tone(320, 0.12, 'square', 0.12, 0, 0.5); tone(160, 0.15, 'triangle', 0.1); break;
      case 'swing': tone(420, 0.07, 'sawtooth', 0.04, 0, 0.4); break;
      case 'shoot': tone(700, 0.08, 'triangle', 0.07, 0, 0.5); break;
      case 'fire': tone(220, 0.35, 'sawtooth', 0.08, 0, 0.4); break;
      case 'frost': tone(1200, 0.2, 'sine', 0.08, 0, 0.6); tone(1800, 0.15, 'sine', 0.05, 0.05); break;
      case 'hurt': tone(110, 0.12, 'sawtooth', 0.12, 0, 0.6); break;
      case 'level': [523, 659, 784, 1047, 1319].forEach((f, i) => tone(f, 0.3, 'triangle', 0.13, i * 0.09)); break;
      case 'loot0': tone(660, 0.1, 'triangle', 0.1); break;
      case 'loot1': tone(660, 0.1, 'triangle', 0.12); tone(990, 0.16, 'triangle', 0.1, 0.07); break;
      case 'loot2': [660, 880, 1320].forEach((f, i) => tone(f, 0.18, 'triangle', 0.12, i * 0.07)); break;
      case 'loot3': [523, 784, 1047, 1568].forEach((f, i) => tone(f, 0.3, 'sine', 0.14, i * 0.08)); break;
      case 'gold': tone(1500, 0.05, 'square', 0.04); tone(1900, 0.06, 'square', 0.03, 0.04); break;
      case 'die': tone(200, 0.9, 'sawtooth', 0.15, 0, 0.3); break;
      case 'mobdie': tone(150, 0.25, 'triangle', 0.1, 0, 0.5); break;
      case 'ui': tone(880, 0.05, 'square', 0.05); break;
      case 'error': tone(160, 0.12, 'square', 0.07); break;
      case 'chat': tone(1100, 0.06, 'sine', 0.06); break;
      case 'roar': tone(70, 1.0, 'sawtooth', 0.2, 0, 0.6); break;
    }
  }

  // ---- Input: keys by position, pointers for the stick, the camera and taps -----------------
  const down = new Set(), hit = new Set();
  const pressed = c => hit.has(c);
  const typing = () => document.activeElement && (document.activeElement.tagName === 'INPUT' || document.activeElement.tagName === 'TEXTAREA');
  addEventListener('keydown', e => {
    startAudio();
    if (typing()) {
      if (e.code === 'Enter' && document.activeElement === $('chatin')) { e.preventDefault(); sendChat(); }
      else if (e.code === 'Enter' && document.activeElement === $('cname')) { e.preventDefault(); document.activeElement.blur(); actions.push(createAndEnter); }
      else if (e.code === 'Escape') document.activeElement.blur();
      return;
    }
    if (!e.repeat) { down.add(e.code); hit.add(e.code); }
    if (['Space', 'Tab', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) e.preventDefault();
  });
  addEventListener('keyup', e => down.delete(e.code));
  addEventListener('blur', () => { down.clear(); pointers.clear(); joy.active = false; });
  const actions = [];
  const pointers = new Map();
  const joy = { active: false, id: -1, ox: 0, oy: 0, x: 0, y: 0 };
  const cam = { yaw: -Math.PI / 2, pitch: 0.38, dist: tune.cam_distance, lastDrag: -9 };
  canvas.addEventListener('pointerdown', e => {
    startAudio(); e.preventDefault();
    if (S.scene !== 'play') return;
    const touch = e.pointerType !== 'mouse';
    const p = { id: e.pointerId, sx: e.clientX, sy: e.clientY, x: e.clientX, y: e.clientY, t: clock.now(), role: 'cam', moved: 0 };
    if (touch && e.clientX < innerWidth * 0.45 && !joy.active) { p.role = 'joy'; Object.assign(joy, { active: true, id: e.pointerId, ox: e.clientX, oy: e.clientY, x: e.clientX, y: e.clientY }); }
    pointers.set(e.pointerId, p);
    try { canvas.setPointerCapture(e.pointerId); } catch (err) { /* old browser */ }
  });
  canvas.addEventListener('pointermove', e => {
    const p = pointers.get(e.pointerId); if (!p) return;
    const dx = e.clientX - p.x, dy = e.clientY - p.y; p.x = e.clientX; p.y = e.clientY; p.moved += Math.abs(dx) + Math.abs(dy);
    if (p.role === 'joy') {
      joy.x = e.clientX; joy.y = e.clientY;
      const ddx = joy.x - joy.ox, ddy = joy.y - joy.oy, d = Math.hypot(ddx, ddy), R = 60;
      if (d > R) { joy.ox = joy.x - ddx / d * R; joy.oy = joy.y - ddy / d * R; }
    } else if (p.moved > 6) {
      cam.yaw -= dx * tune.cam_drag; cam.pitch = clamp(cam.pitch + dy * tune.cam_drag, 0.05, 1.25); cam.lastDrag = clock.now();
    }
  });
  const endPointer = e => {
    const p = pointers.get(e.pointerId); if (!p) return;
    pointers.delete(e.pointerId);
    if (p.role === 'joy') { joy.active = false; }
    if (p.moved < 12 && clock.now() - p.t < 0.4) { const x = p.sx, y = p.sy; actions.push(() => tapAt(x, y)); }
  };
  canvas.addEventListener('pointerup', endPointer); canvas.addEventListener('pointercancel', endPointer);
  canvas.addEventListener('wheel', e => { cam.dist = clamp(cam.dist + Math.sign(e.deltaY) * 1.2, 4, 22); e.preventDefault(); }, { passive: false });
  addEventListener('contextmenu', e => e.preventDefault());

  // ---- State --------------------------------------------------------------------------------
  const S = { scene: 'create', t: 0, me: null, mobs: [], remotes: new Map(), target: null, host: false, zone: '', projectiles: [], fxs: [], score: 0, hint: 1, firstKill: false, lastSnap: 0, snapFrom: null, hostSince: 0 };
  window.addEventListener('pagehide', () => { if (S.me) saveChar(); });

  // ---- Monsters: the same ids, homes and levels on every player's page ------------------------
  (function makeMobs() {
    const wr = makeRng(99);
    let id = 0;
    for (const sp of D.SPAWNS) {
      const M = D.MONSTERS[sp.type];
      for (let i = 0; i < sp.n; i++) {
        const a = wr() * Math.PI * 2, d = sp.rMin ? sp.rMin + wr() * (sp.r - sp.rMin) : wr() * sp.r;
        const hx = sp.x + Math.cos(a) * d, hz = sp.z + Math.sin(a) * d;
        const lv = sp.lv[0] + Math.floor(wr() * (sp.lv[1] - sp.lv[0] + 1));
        const max = Math.round((tune.mob_hp_base + tune.mob_hp_per_level * lv) * M.hp);
        const m = { id, type: sp.type, M, lv, hx, hz, x: hx, z: hz, ry: wr() * 6, hp: max, max, st: 0, tgt: null, threat: {}, atkT: 1, respT: 0, wT: wr() * 5, wx: hx, wz: hz,
          stunT: 0, rootT: 0, slowT: 0, slowP: 0, n: 0, swings: 0, sweepT: 10, pend: 0, model: null, dx: hx, dz: hz, dry: 0, seenN: 0, deadAt: -99 };
        m.model = WD.monster(sp.type); m.model.root.position.set(hx, H(hx, hz), hz); scene.add(m.model.root);
        S.mobs.push(m); id++;
      }
    }
  })();
  const ST = { idle: 0, wander: 1, chase: 2, ret: 3, dead: 4 };
  const mobDmg = m => (tune.mob_dmg_base + tune.mob_dmg_per_level * m.lv) * m.M.dmg;

  // ---- The character ------------------------------------------------------------------------
  const NAMES = { good: ['Aer', 'Bran', 'Cor', 'Dela', 'Eli', 'Fen', 'Gal', 'Hal', 'Isa', 'Jor', 'Kel', 'Lia', 'Mar', 'Nor', 'Ori', 'Per', 'Ros', 'Syl', 'Tor', 'Wen'], dark: ['Gaz', 'Mor', 'Vex', 'Zul', 'Krag', 'Nyx', 'Skar', 'Thra', 'Vor', 'Grim', 'Hex', 'Mal', 'Rot', 'Sly', 'Urk', 'Drak', 'Ash', 'Bane', 'Kro', 'Zar'] };
  const ENDS = ['ric', 'wyn', 'dor', 'ra', 'iel', 'mund', 'ana', 'ius', 'ok', 'ash', 'eth', 'gar', 'ith', 'or', 'a', 'ix'];
  const randName = side => { const a = NAMES[side][Math.floor(Math.random() * NAMES[side].length)], b = ENDS[Math.floor(Math.random() * ENDS.length)]; return a + b; };
  const RARITY = D.RARITY;
  let itemSeq = 1;
  function makeItem(cls, slot, ilvl, rar) {
    const R = RARITY[rar], mats = D.ITEMS.materials; let matName = mats[0][1];
    for (const [lv, n] of mats) if (ilvl >= lv) matName = n;
    const bases = D.ITEMS.bases[cls][slot], base = bases[Math.floor(rng() * bases.length)];
    const it = { id: Date.now().toString(36) + (itemSeq++).toString(36), slot, rar, ilvl, name: '' };
    let suffix = '';
    if (slot === 'weapon') it.dmg = Math.round((2 + 1.7 * ilvl) * R.mult * 10) / 10;
    if (slot === 'armor') { it.armor = Math.round((3 + 2.3 * ilvl) * R.mult); it.hp = Math.round(ilvl * 4 * R.mult); }
    if (slot === 'trinket' || rar >= 1) {
      const pick = ['hp', 'crit', 'regen'][Math.floor(rng() * 3)];
      if (pick === 'hp') it.hp = (it.hp || 0) + Math.round((6 + ilvl * 5) * R.mult * (slot === 'trinket' ? 1.4 : 0.6));
      if (pick === 'crit') it.crit = Math.round((0.006 + ilvl * 0.002) * R.mult * (slot === 'trinket' ? 1.6 : 0.8) * 1000) / 1000;
      if (pick === 'regen') it.regen = Math.round((0.05 + ilvl * 0.012) * R.mult * (slot === 'trinket' ? 1.5 : 0.7) * 100) / 100;
      if (rar >= 1) suffix = ' ' + D.ITEMS.suffixes[pick];
    }
    it.name = `${matName} ${base}${suffix}`;
    return it;
  }
  const itemScore = it => it ? (it.dmg || 0) * 3 + (it.armor || 0) + (it.hp || 0) * 0.3 + (it.crit || 0) * 300 + (it.regen || 0) * 80 : 0;
  function rollRarity(lv) {
    let tot = 0; const ok = RARITY.filter(r => !r.minLevel || lv >= r.minLevel); for (const r of ok) tot += r.weight;
    let x = rng() * tot; for (const r of ok) { x -= r.weight; if (x < 0) return RARITY.indexOf(r); } return 0;
  }
  function newChar(name, side, race, cls) {
    return { v: 1, name, side, race, cls, level: 1, xp: 0, gold: 0, bag: [],
      equip: { weapon: makeItem(cls, 'weapon', 1, 0), armor: makeItem(cls, 'armor', 1, 0), trinket: null }, x: D.SIDES[side].spawn[0], z: D.SIDES[side].spawn[1] };
  }
  function stats() {
    const me = S.me, C = D.CLASSES[me.cls], fx = D.RACES[me.race].fx, e = me.equip, L = me.level;
    const gear = k => (e.weapon && e.weapon[k] || 0) + (e.armor && e.armor[k] || 0) + (e.trinket && e.trinket[k] || 0);
    return {
      maxHp: Math.round((C.hp + C.hpPerLevel * (L - 1)) * (fx.hp || 1) + gear('hp')),
      power: C.power + C.powerPerLevel * (L - 1) + gear('dmg'),
      armor: C.armor + gear('armor'),
      crit: tune.crit_chance + (fx.crit || 0) + gear('crit'),
      regen: (fx.regen || 1) * (1 + gear('regen')),
      speed: tune.move_speed * (fx.speed || 1),
      ability: fx.ability || 1, leech: fx.leech || 0, taken: fx.taken || 1, xp: fx.xp || 1, gold: fx.gold || 1, killHeal: fx.killHeal || 0,
      resMax: C.resMax + (C.resource === 'mana' ? 10 * (L - 1) : 0),
    };
  }
  const xpNeed = L => Math.round(tune.xp_base * Math.pow(L, tune.xp_exp));
  const gearKey = me => `${me.race}|${me.cls}|${me.equip.weapon ? me.equip.weapon.rar : 0}|${me.equip.armor ? me.equip.armor.rar : 0}`;
  function rebuildMyModel() {
    const me = S.me; if (me.model) scene.remove(me.model.root);
    me.model = WD.humanoid(me.race, me.cls, { weapon: me.equip.weapon ? me.equip.weapon.rar : 0, armor: me.equip.armor ? me.equip.armor.rar : 0 });
    me.modelKey = gearKey(me); scene.add(me.model.root);
  }
  function enterWorld(c) {
    const st0 = c;
    S.me = Object.assign({}, st0, { hp: 1, res: 0, alive: true, deadT: 0, gcd: 0, cds: {}, cast: null, autoT: 0.5, combatT: 99, ry: st0.side === 'good' ? Math.PI / 2 : -Math.PI / 2, fx: [0, 0, -1], fxN: 0, atN: 0, model: null, dash: null, moving: false, sinceSave: 0, dirty: true });
    const s = stats(); S.me.hp = s.maxHp; S.me.res = D.CLASSES[c.cls].resStart ? s.resMax : 0;
    if (!isFinite(S.me.x) || Math.abs(S.me.x) > 230 || Math.abs(S.me.z) > 150) { S.me.x = D.SIDES[c.side].spawn[0]; S.me.z = D.SIDES[c.side].spawn[1]; }
    rebuildMyModel();
    cam.yaw = c.side === 'good' ? -Math.PI / 2 : Math.PI / 2; cam.pitch = 0.38;
    S.scene = 'play'; S.hint = S.me.level <= 1 && !S.me.xp ? 1 : 0;
    $('create').classList.add('hidden'); $('hud').classList.remove('hidden');
    if (preview) { scene.remove(preview.root); preview = null; }
    buildActionBar(); updateFrames(); saveChar();
    toast(`Welcome to Sylvanara, ${S.me.name}.`, '#ffe9a8');
    if (Net.mode === 'solo') chatLine(null, 'You are playing solo.', '#9aa6b2');
    else if (Net.mode === 'link') chatLine(null, Net.status === 'up' ? 'Connected. Friends who open your link appear here.' : 'Offline: playing solo.', '#9aa6b2');
    events.push({ type: 'enter' });
  }
  function charData() { const m = S.me; return { v: 1, name: m.name, side: m.side, race: m.race, cls: m.cls, level: m.level, xp: m.xp, gold: Math.floor(m.gold), equip: m.equip, bag: m.bag, x: Math.round(m.x * 10) / 10, z: Math.round(m.z * 10) / 10 }; }
  function saveChar() { if (!S.me) return; S.me.sinceSave = 0; S.me.dirty = false; Net.save(charData()); }

  // ---- Targets and the host's monster brain --------------------------------------------------
  const myKey = () => Net.me;
  function playersForHost() { // every living character in the world, as the host sees them
    const out = [];
    if (S.me && S.scene === 'play') out.push({ key: myKey(), x: S.me.x, z: S.me.z, alive: S.me.alive, level: S.me.level, me: true });
    for (const r of S.remotes.values()) if (r.inWorld) out.push({ key: r.peer, x: r.x, z: r.z, alive: r.alive, level: r.level, me: false });
    return out;
  }
  function engage(m, key, amount) {
    m.threat[key] = (m.threat[key] || 0) + (amount || 1);
    if (m.st !== ST.chase) { m.st = ST.chase; m.tgt = key; m.atkT = Math.min(m.atkT, 0.6); }
  }
  function hostDamage(m, d, key, ctl) { // the host applies a hit from anyone
    if (m.st === ST.dead) return;
    m.hp -= d; engage(m, key, d);
    if (ctl) { if (ctl.st) m.stunT = Math.max(m.stunT, ctl.st); if (ctl.rt) m.rootT = Math.max(m.rootT, ctl.rt); if (ctl.sl) { m.slowP = ctl.sl; m.slowT = ctl.sf || 4; } }
    if (m.hp <= 0) {
      m.deaths = (m.deaths || 0) + 1;
      const credit = Object.keys(m.threat);
      if (Net.mode !== 'solo') Net.emit('kill', { m: m.id, cr: credit, k: m.deaths });
      markDead(m);
      m.respT = m.M.elite ? tune.boss_respawn : tune.mob_respawn;
      if (credit.includes(myKey())) award(m, m.deaths);
      m.threat = {}; m.tgt = null;
    }
  }
  function markDead(m) { // how a death looks, on every page, once
    if (m.st === ST.dead && S.t - m.deadAt < 3) { m.hp = 0; return; }
    m.st = ST.dead; m.hp = 0; m.deadAt = S.t; sfx('mobdie');
    burst(m.dx, H(m.dx, m.dz) + 1, m.M.color, 14);
    if (S.target === 'm' + m.id) S.target = null;
    if (m.M.elite) banner(`${m.M.name} has fallen!`, 'The Ember Heart is quiet, for now', '#ffd250');
  }
  function award(m, deathNo) { // xp and loot for one death, once
    if (!S.me || m.awarded === deathNo) return;
    m.awarded = deathNo; awardKill(m);
  }
  function hostMobs(dt) {
    const players = playersForHost();
    const byKey = k => players.find(p => p.key === k);
    for (const m of S.mobs) {
      m.stunT = Math.max(0, m.stunT - dt); m.rootT = Math.max(0, m.rootT - dt); m.slowT = Math.max(0, m.slowT - dt);
      if (m.st === ST.dead) {
        m.respT -= dt;
        if (m.respT <= 0) { m.hp = m.max; m.st = ST.idle; m.x = m.hx; m.z = m.hz; m.threat = {}; m.tgt = null; m.pend = 0; if (m.M.elite) banner('Ashmaw the Elder Wyrm stirs', 'Gather your friends at the Ember Heart', '#ff8a5a'); }
        continue;
      }
      const speed = m.M.speed * (m.slowT > 0 ? 1 - m.slowP : 1);
      if (m.st === ST.idle || m.st === ST.wander) {
        m.wT -= dt;
        if (m.wT <= 0) { m.wT = 4 + rng() * 6; const a = rng() * Math.PI * 2, d = rng() * tune.wander; m.wx = m.hx + Math.cos(a) * d; m.wz = m.hz + Math.sin(a) * d; m.st = ST.wander; }
        if (m.st === ST.wander) moveMob(m, m.wx, m.wz, speed * 0.35, dt, 0.5) && (m.st = ST.idle);
        if (m.M.aggro > 0) {
          let best = null, bd = 1e9;
          for (const p of players) {
            if (!p.alive) continue;
            const r = Math.max(4, m.M.aggro - Math.max(0, p.level - m.lv) * 1.2), d = Math.hypot(p.x - m.x, p.z - m.z);
            if (d < r && d < bd) { bd = d; best = p; }
          }
          if (best) engage(m, best.key, 1);
        }
        continue;
      }
      if (m.st === ST.ret) {
        m.hp = Math.min(m.max, m.hp + m.max * dt * 0.5);
        if (moveMob(m, m.hx, m.hz, speed * 1.6, dt, 1)) { m.st = ST.idle; m.hp = m.max; m.threat = {}; m.tgt = null; }
        continue;
      }
      // chasing someone
      let p = byKey(m.tgt);
      if (!p || !p.alive) {
        delete m.threat[m.tgt];
        const next = Object.keys(m.threat).map(byKey).filter(q => q && q.alive).sort((a, b) => m.threat[b.key] - m.threat[a.key])[0];
        if (next) { m.tgt = next.key; p = next; } else { m.st = ST.ret; m.tgt = null; continue; }
      }
      if (Math.hypot(m.x - m.hx, m.z - m.hz) > tune.leash * (m.M.elite ? 0.8 : 1)) { m.st = ST.ret; m.tgt = null; m.threat = {}; continue; }
      const d = Math.hypot(p.x - m.x, p.z - m.z), reach = m.M.ranged ? m.M.ranged - 2 : 1.4 + m.M.size * 0.9;
      if (m.stunT > 0) continue;
      if (d > reach && m.rootT <= 0) moveMob(m, p.x, p.z, speed, dt, reach);
      else m.ry = Math.atan2(p.x - m.x, p.z - m.z);
      m.atkT -= dt;
      if (d <= reach + 0.6 && m.atkT <= 0) { m.atkT = m.M.every; mobAttack(m, p, players); }
      if (m.M.sweep) {
        m.sweepT -= dt;
        if (m.sweepT <= 0) { m.sweepT = 10; for (const q of players) if (q.alive && Math.hypot(q.x - m.x, q.z - m.z) < m.M.sweep) mobHits(m, q, mobDmg(m) * 1.4, 2); m.n++; fxRing(m.x, m.z, m.M.sweep, '#ff7a3a'); }
      }
    }
  }
  function moveMob(m, tx, tz, speed, dt, stop) {
    const dx = tx - m.x, dz = tz - m.z, d = Math.hypot(dx, dz);
    if (d <= stop) return true;
    const s = Math.min(d - stop, speed * dt); m.x += dx / d * s; m.z += dz / d * s; m.ry = Math.atan2(dx, dz);
    return false;
  }
  function mobAttack(m, p, players) {
    m.n++; m.swings++;
    let dmg = mobDmg(m) * (0.85 + rng() * 0.3), kind = m.M.ranged ? 1 : 0;
    if (m.M.breath && m.swings % m.M.breath === 0) { dmg *= 1.5; kind = 3; }
    mobHits(m, p, dmg, kind);
  }
  function mobHits(m, p, dmg, kind) {
    if (p.me) takeHit(m, dmg, kind);
    else Net.emit('mhit', { to: p.key, d: Math.round(dmg * 10) / 10, m: m.id, k: kind });
    showMobAttack(m, p.me ? S.me : S.remotes.get(p.key), kind);
  }
  function showMobAttack(m, victim, kind) {
    m.model.atk = 1;
    if (!victim) return;
    if (kind === 1) projectile(m.dx, H(m.dx, m.dz) + 1, m.dz, () => [victim.dx !== undefined ? victim.dx : victim.x, (victim.dz !== undefined ? victim.dz : victim.z)], '#b9d34a', 22, null);
    if (kind === 3) { const vx = victim.dx !== undefined ? victim.dx : victim.x, vz = victim.dz !== undefined ? victim.dz : victim.z; projectile(m.dx, H(m.dx, m.dz) + 1.6, m.dz, () => [vx, vz], '#ff6a2a', 26, null, 1.6); }
  }
  // the share of the world everyone else needs, from the host
  let snapT = 0;
  function sendSnapshot(dt) {
    snapT -= dt; if (snapT > 0) return; snapT = 1 / (Net.limits.snapHz || tune.mob_sync_rate);
    const keys = [], rows = [];
    const ki = k => { if (k == null) return -1; let i = keys.indexOf(k); if (i < 0) { keys.push(k); i = keys.length - 1; } return i; };
    for (const m of S.mobs) rows.push([m.id, Math.round(m.x * 10), Math.round(m.z * 10), Math.round(m.ry * 100), Math.round(m.hp / m.max * 1000), m.st, ki(m.tgt), m.n % 1000]);
    if (!Net.limits.split) { Net.emit('mobs', { k: keys, m: rows }); return; }
    const half = Math.ceil(rows.length / 2);
    Net.emit('mobs', { k: keys, m: rows.slice(0, half) });
    Net.emit('mobs', { k: keys, m: rows.slice(half) });
  }
  function onSnapshot(msg) {
    if (msg.sameTab || S.host) return;
    if (msg.peer !== electHost()) return;
    S.lastSnap = S.t; S.snapFrom = msg.peer;
    const d = msg.data || {}, keys = Array.isArray(d.k) ? d.k : [];
    for (const row of (Array.isArray(d.m) ? d.m : [])) {
      if (!Array.isArray(row)) continue;
      const m = S.mobs[row[0]]; if (!m) continue;
      const st = row[5] | 0, wasDead = m.st === ST.dead;
      m.x = row[1] / 10; m.z = row[2] / 10; m.ry = row[3] / 100; m.hp = clamp(row[4] / 1000, 0, 1) * m.max; m.pend = 0;
      if (st === ST.dead && !wasDead) markDead(m);
      else if (st !== ST.dead && wasDead && S.t - m.deadAt > 1.5) { m.st = st; m.dx = m.x; m.dz = m.z; }
      else if (st !== ST.dead) m.st = st;
      m.tgt = row[6] >= 0 ? keys[row[6]] : null;
      const n = row[7] | 0; if (n !== m.seenN) { m.seenN = n; if (m.st !== ST.dead) m.model.atk = 1; }
    }
  }
  // the host: the living player with the lowest peer label; one who has gone quiet is skipped
  const quiet = new Map();
  function electHost() {
    if (Net.mode === 'solo') return Net.me;
    const ids = [];
    for (const p of Net.peers()) {
      const inWorld = p.sameTab ? S.scene === 'play' : p.presence && p.presence.g === 1;
      if (!inWorld) continue;
      if (!p.sameTab && quiet.has(p.peer) && S.t - quiet.get(p.peer) > 6) continue;
      ids.push(p.peer);
    }
    ids.sort(); return ids[0] || Net.me;
  }
  function updateHostRole() {
    const h = electHost(), was = S.host;
    S.host = S.scene === 'play' && h === Net.me;
    if (!S.host && h !== Net.me) { // a host that sends nothing for a while is marked quiet
      if (S.t - S.lastSnap > 4 && S.snapFrom !== h) quiet.set(h, quiet.get(h) || S.t);
      if (S.snapFrom === h && S.t - S.lastSnap < 2) quiet.delete(h);
    }
    if (S.host && !was) { // taking over: carry on from the last picture of the world
      S.hostSince = S.t;
      for (const m of S.mobs) { m.threat = {}; if (m.tgt) m.threat[m.tgt] = 1; if (m.st === ST.dead) m.respT = tune.mob_respawn * 0.5; }
    }
  }

  // ---- Combat: the local player ---------------------------------------------------------------
  function targetEnt() {
    const t = S.target; if (!t) return null;
    if (t[0] === 'm') { const m = S.mobs[+t.slice(1)]; return m && m.st !== ST.dead ? m : null; }
    const r = S.remotes.get(t.slice(1)); return r && r.inWorld ? r : null;
  }
  const dist2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
  function dealDamage(m, d, crit, ctl) {
    if (!m || m.st === ST.dead) return;
    const s = stats();
    if (s.leech) S.me.hp = Math.min(s.maxHp, S.me.hp + d * s.leech);
    floatText(m.dx, H(m.dx, m.dz) + m.model.height + 0.3, m.dz, Math.round(d), crit ? 'crit' : 'dmg');
    sfx(crit ? 'crit' : 'hit');
    S.me.combatT = 0;
    if (S.host) hostDamage(m, d, myKey(), ctl);
    else {
      m.pend += d;
      const msg = { m: m.id, d: Math.round(d * 10) / 10 }; if (ctl) Object.assign(msg, ctl);
      Net.emit('hit', msg);
    }
  }
  function rollDmg(coef, isAbility) {
    const s = stats();
    let d = s.power * coef * (isAbility ? s.ability : 1) * (0.9 + rng() * 0.2);
    const crit = rng() < s.crit; if (crit) d *= tune.crit_mult;
    return [d, crit];
  }
  function fail(msg) { toast(msg, '#ff8a7a', 1.2); sfx('error'); }
  function setFx(k, m) { S.me.fxN = (S.me.fxN + 1) % 1000; S.me.fx = [k, S.me.fxN, m ? m.id : -1]; }
  function useAbility(slot) {
    const me = S.me; if (!me || !me.alive || S.scene !== 'play') return;
    const C = D.CLASSES[me.cls], id = C.abilities[slot], A = D.ABILITIES[id], s = stats();
    if (me.level < A.level) return fail(`${A.name} opens at level ${A.level}`);
    if (me.cast) return fail('Already casting');
    if (me.gcd > 0 || (me.cds[id] || 0) > 0) return fail('Not ready yet');
    if (me.res < A.cost) return fail(`Not enough ${C.resource}`);
    let tgt = null;
    if (A.target === 'enemy' || A.target === 'at_target') {
      tgt = targetEnt(); if (!tgt || tgt.type === undefined) { autoTarget(); tgt = targetEnt(); }
      if (!tgt || tgt.type === undefined) return fail('No monster targeted');
      const d = dist2(me, tgt);
      if (d > A.range + (tgt.M ? tgt.M.size : 0)) { S.chase = true; return fail('Out of range: moving closer'); }
      if (A.minRange && d < A.minRange) return fail('Too close');
    }
    if (A.cast > 0) {
      if (me.moving) return fail('Stand still to cast');
      me.cast = { id, t: 0, total: A.cast, tgt: tgt ? tgt.id : -1 }; me.gcd = tune.gcd; me.model.cast = 1;
      sfx(id === 'fireball' ? 'fire' : 'shoot'); return;
    }
    resolveAbility(id, tgt);
  }
  function resolveAbility(id, tgt) {
    const me = S.me, A = D.ABILITIES[id], s = stats();
    me.res -= A.cost; me.gcd = Math.max(me.gcd, tune.gcd); if (A.cd) me.cds[id] = A.cd;
    me.combatT = Math.min(me.combatT, A.coef ? 0 : me.combatT);
    setFx(Object.keys(D.ABILITIES).indexOf(id), tgt);
    me.model.atk = 1;
    if (tgt) me.ry = Math.atan2(tgt.x - me.x, tgt.z - me.z);
    const ranged = ['fireball', 'ice_lance', 'aimed_shot', 'quick_shot'];
    if (ranged.includes(id)) {
      const col = A.color, [d, crit] = rollDmg(A.coef, true), m = tgt;
      const ctl = id === 'ice_lance' ? { sl: A.slow, sf: A.slowFor } : null;
      projectile(me.x, H(me.x, me.z) + 1.5, me.z, () => [m.dx, m.dz], col, id === 'fireball' ? 26 : 40, () => dealDamage(m, d, crit, ctl), id === 'fireball' ? 1.4 : 0.8);
      sfx(id === 'fireball' ? 'fire' : id === 'ice_lance' ? 'frost' : 'shoot');
    } else if (id === 'heroic_strike') { const [d, crit] = rollDmg(A.coef, true); dealDamage(tgt, d, crit); sfx('swing'); }
    else if (id === 'charge') {
      const dx = tgt.x - me.x, dz = tgt.z - me.z, dd = Math.hypot(dx, dz), stop = 1.6 + tgt.M.size;
      me.dash = { x0: me.x, z0: me.z, x1: me.x + dx / dd * (dd - stop), z1: me.z + dz / dd * (dd - stop), t: 0, dur: 0.28, then: () => { const [d, crit] = rollDmg(A.coef, true); dealDamage(tgt, d, crit, { st: A.stun }); me.res = Math.min(s.resMax, me.res + A.gain); } };
      sfx('swing');
    } else if (id === 'whirlwind' || id === 'frost_nova') {
      for (const m of S.mobs) if (m.st !== ST.dead && dist2(me, m) < A.radius + m.M.size) { const [d, crit] = rollDmg(A.coef, true); dealDamage(m, d, crit, A.root ? { rt: A.root } : null); }
      fxRing(me.x, me.z, A.radius, A.color); sfx(id === 'frost_nova' ? 'frost' : 'swing');
      if (id === 'whirlwind') me.spin = 0.4;
    } else if (id === 'volley') {
      const cx = tgt.x, cz = tgt.z;
      for (let i = 0; i < 9; i++) { const a = fxr() * 6.28, r = fxr() * A.radius; projectile(cx + Math.cos(a) * r, H(cx, cz) + 14, cz + Math.sin(a) * r, () => [cx + Math.cos(a) * r, cz + Math.sin(a) * r], A.color, 30, null, 0.5); }
      setTimeout(() => { if (!S.me) return; for (const m of S.mobs) if (m.st !== ST.dead && Math.hypot(m.x - cx, m.z - cz) < A.radius + m.M.size) { const [d, crit] = rollDmg(A.coef, true); dealDamage(m, d, crit); } fxRing(cx, cz, A.radius, A.color); }, 450);
      sfx('shoot');
    } else if (id === 'last_stand') { me.hp = Math.min(s.maxHp, me.hp + s.maxHp * A.heal); floatText(me.x, H(me.x, me.z) + 2.6, me.z, '+' + Math.round(s.maxHp * A.heal), 'heal'); fxRing(me.x, me.z, 2.5, A.color); sfx('level'); }
    else if (id === 'blink' || id === 'disengage') {
      let dir = me.ry; if (id === 'disengage') { const t = targetEnt(); dir = t ? Math.atan2(me.x - t.x, me.z - t.z) : me.ry + Math.PI; }
      const dist = Math.abs(A.dash), nx = clamp(me.x + Math.sin(dir) * dist, -225, 225), nz = clamp(me.z + Math.cos(dir) * dist, -145, 145);
      if (id === 'blink') { burst(me.x, H(me.x, me.z) + 1, '#c9a2ff', 10); me.x = nx; me.z = nz; burst(nx, H(nx, nz) + 1, '#c9a2ff', 10); sfx('frost'); }
      else { me.dash = { x0: me.x, z0: me.z, x1: nx, z1: nz, t: 0, dur: 0.35, hop: 1 }; sfx('swing'); }
    }
  }
  function autoAttack(dt) {
    const me = S.me, t = targetEnt();
    if (!t || t.type === undefined || me.cast || me.dash) return;
    const C = D.CLASSES[me.cls], d = dist2(me, t);
    me.autoT -= dt;
    if (d > C.auto.range + t.M.size || me.autoT > 0) return;
    me.autoT = C.auto.every;
    if (!me.moving) me.ry = Math.atan2(t.x - me.x, t.z - me.z);
    me.model.atk = 1; setFx(99, t);
    const [dmg, crit] = rollDmg(C.auto.coef, false);
    if (C.auto.kind === 'melee') { dealDamage(t, dmg, crit); sfx('swing'); if (me.cls === 'warrior') me.res = Math.min(stats().resMax, me.res + tune.rage_per_hit); }
    else { const m = t; projectile(me.x, H(me.x, me.z) + 1.5, me.z, () => [m.dx, m.dz], C.auto.kind === 'bolt' ? '#c9b6ff' : '#e8d8a0', 38, () => dealDamage(m, dmg, crit), 0.5); sfx('shoot'); }
  }
  function takeHit(m, dmg, kind) {
    const me = S.me; if (!me || !me.alive) return;
    const s = stats(), red = Math.min(0.6, s.armor / (s.armor + tune.armor_k + 8 * m.lv));
    const d = dmg * (1 - red) * s.taken;
    me.hp -= d; me.combatT = 0; me.hurt = 0.25;
    if (me.cls === 'warrior') me.res = Math.min(s.resMax, me.res + tune.rage_per_hurt);
    floatText(me.x, H(me.x, me.z) + 2.4, me.z, Math.round(d), 'hurt'); sfx('hurt');
    if (!S.target) S.target = 'm' + m.id;
    if (me.cast && kind !== 1) me.cast.t = Math.max(0, me.cast.t - 0.3);
    if (me.hp <= 0) die();
  }
  function die() {
    const me = S.me; me.hp = 0; me.alive = false; me.deadT = 0; me.cast = null; S.target = null; sfx('die');
    $('death').classList.remove('hidden'); $('banner').classList.remove('show'); bannerT = 0; events.push({ type: 'death' });
  }
  function release() {
    const me = S.me; if (me.alive || me.deadT < tune.respawn_delay) return;
    const sp = D.SIDES[me.side].spawn; me.x = sp[0] + (rng() - 0.5) * 4; me.z = sp[1] + (rng() - 0.5) * 4;
    me.alive = true; const s = stats(); me.hp = s.maxHp; me.res = D.CLASSES[me.cls].resStart ? s.resMax : 0;
    $('death').classList.add('hidden'); fxRing(me.x, me.z, 3, '#ffe9a8'); saveChar();
  }
  function awardKill(m) {
    const me = S.me, s = stats();
    const diff = m.lv - me.level, fac = diff <= -5 ? 0 : diff <= -3 ? 0.4 : diff >= 3 ? 1.25 : 1;
    const xp = Math.round((tune.xp_per_kill_base + tune.xp_per_kill_level * m.lv) * m.M.xp * s.xp * fac);
    if (xp > 0 && me.level < tune.level_cap) { me.xp += xp; floatText(me.x, H(me.x, me.z) + 3, me.z, `+${xp} XP`, 'xp'); }
    const gold = Math.round(tune.gold_per_level * m.lv * (0.5 + rng()) * s.gold * (m.M.elite ? 12 : 1));
    me.gold += gold; sfx('gold');
    if (s.killHeal) me.hp = Math.min(s.maxHp, me.hp + s.maxHp * s.killHeal);
    const drops = m.M.elite ? [3, 2] : rng() < tune.drop_chance ? [rollRarity(m.lv)] : [];
    for (const rar of drops) {
      const slot = ['weapon', 'armor', 'trinket'][Math.floor(rng() * 3)];
      const it = makeItem(me.cls, slot, m.lv, rar);
      if (me.bag.length >= tune.bag_slots) { me.gold += it.ilvl * 8 * (rar + 1); toast(`Bag full: sold ${it.name}`, '#9aa6b2'); continue; }
      me.bag.push(it); lootToast(it); sfx('loot' + rar);
      if (itemScore(it) > itemScore(me.equip[slot])) toast(`Better than your ${slot}. Open gear (B) to equip.`, '#a8ffc8', 2.2);
    }
    toast(`+${fmtGold(gold)}`, '#ffd76a', 1.2);
    if (!S.firstKill) { S.firstKill = true; S.hint = 0; }
    while (me.level < tune.level_cap && me.xp >= xpNeed(me.level)) levelUp();
    me.dirty = true; if (drops.length) saveChar();
    events.push({ type: 'kill', m: m.id });
  }
  function levelUp() {
    const me = S.me; me.xp -= xpNeed(me.level); me.level++;
    if (me.level >= tune.level_cap) me.xp = 0;
    const s = stats(); me.hp = s.maxHp; if (D.CLASSES[me.cls].resStart) me.res = s.resMax;
    const C = D.CLASSES[me.cls], fresh = C.abilities.map(a => D.ABILITIES[a]).find(a => a.level === me.level);
    banner(`Level ${me.level}!`, fresh ? `New ability: ${fresh.name}` : 'You feel stronger', '#ffd250');
    pillar(me.x, me.z); sfx('level'); buildActionBar(); saveChar();
    events.push({ type: 'level', level: me.level });
  }
  function autoTarget() { // the nearest living monster in front, then the nearest at all
    const me = S.me; let best = null, bs = 1e9;
    for (const m of S.mobs) {
      if (m.st === ST.dead) continue; const d = dist2(me, m); if (d > 40) continue;
      const a = Math.abs(angDiff(Math.atan2(m.x - me.x, m.z - me.z), cam.yaw + Math.PI));
      const sc = d + a * 12 + ('m' + m.id === S.target ? 1000 : 0);
      if (sc < bs) { bs = sc; best = m; }
    }
    if (best) { S.target = 'm' + best.id; S.chase = true; }
  }
  function tapAt(x, y) { // the thing nearest the tap on screen
    if (S.scene !== 'play') return;
    let best = null, bd = 1e9;
    const v = new T.Vector3();
    const consider = (key, wx, wy, wz, size) => {
      v.set(wx, wy, wz).project(camera); if (v.z > 1) return;
      const sx = (v.x + 1) / 2 * innerWidth, sy = (1 - v.y) / 2 * innerHeight, d = Math.hypot(sx - x, sy - y);
      const r = 46 + size * 20; if (d < r && d < bd) { bd = d; best = key; }
    };
    for (const m of S.mobs) if (m.st !== ST.dead && m.model.root.visible) consider('m' + m.id, m.dx, H(m.dx, m.dz) + m.model.height * 0.5, m.dz, m.M.size);
    for (const r of S.remotes.values()) if (r.inWorld && r.model) consider('p' + r.peer, r.dx, H(r.dx, r.dz) + 1, r.dz, 1);
    if (best) { S.target = best; sfx('ui'); if (best[0] === 'm') { S.me.autoT = Math.min(S.me.autoT, 0.15); S.chase = true; } }
  }

  // ---- Remote players: everyone else's presence ----------------------------------------------
  const PRES_KEYS = ['g', 'n', 's', 'r', 'c', 'l', 'x', 'z', 'ry', 'hp', 'a', 'tg', 'fx', 'w', 'ar'];
  function syncRemotes() {
    const seen = new Set();
    for (const p of Net.peers()) {
      if (p.sameTab) continue;
      const pr = p.presence || {};
      if (pr.g !== 1 || !D.RACES[pr.r] || !D.CLASSES[pr.c]) continue;
      seen.add(p.peer);
      let r = S.remotes.get(p.peer);
      if (!r) { r = { peer: p.peer, dx: +pr.x || 0, dz: +pr.z || 0, dry: +pr.ry || 0, model: null, mk: '', fxSeen: -1, np: null, bubble: null, bubbleT: 0 }; S.remotes.set(p.peer, r); if (S.scene === 'play') chatLine(null, `${String(pr.n || 'Someone').slice(0, 16)} entered the world.`, '#9aa6b2'); }
      r.inWorld = true; r.name = String(pr.n || 'Someone').slice(0, 16); r.side = pr.s === 'dark' ? 'dark' : 'good'; r.race = pr.r; r.cls = pr.c;
      r.level = clamp(+pr.l || 1, 1, 99); r.x = clamp(+pr.x || 0, -240, 240); r.z = clamp(+pr.z || 0, -160, 160); r.ry = +pr.ry || 0;
      r.hpPct = clamp(+pr.hp || 0, 0, 100); r.alive = pr.a !== 2; r.anim = pr.a | 0; r.tg = pr.tg | 0;
      const mk = `${r.race}|${r.cls}|${pr.w | 0}|${pr.ar | 0}`;
      if (mk !== r.mk) { if (r.model) scene.remove(r.model.root); r.model = WD.humanoid(r.race, r.cls, { weapon: clamp(pr.w | 0, 0, 3), armor: clamp(pr.ar | 0, 0, 3) }); r.model.root.position.set(r.dx, H(r.dx, r.dz), r.dz); scene.add(r.model.root); r.mk = mk; }
      const fx = Array.isArray(pr.fx) ? pr.fx : null;
      if (fx && fx[1] !== r.fxSeen) {
        if (r.fxSeen !== -1) remoteFx(r, fx[0] | 0, S.mobs[fx[2] | 0]);
        r.fxSeen = fx[1];
      }
    }
    for (const [peer, r] of S.remotes) if (!seen.has(peer)) { if (r.model) scene.remove(r.model.root); if (r.np) r.np.remove(); if (r.bubble) r.bubble.remove(); S.remotes.delete(peer); if (S.target === 'p' + peer) S.target = null; chatLine(null, `${r.name} left.`, '#9aa6b2'); }
  }
  function remoteFx(r, k, m) {
    if (!r.model) return;
    r.model.atk = 1;
    if (!m || m.st === ST.dead) return;
    const ids = Object.keys(D.ABILITIES), id = ids[k];
    const from = [r.dx, H(r.dx, r.dz) + 1.5, r.dz];
    if (k === 99) { if (r.cls !== 'warrior') projectile(from[0], from[1], from[2], () => [m.dx, m.dz], r.cls === 'mage' ? '#c9b6ff' : '#e8d8a0', 38, null, 0.5); return; }
    if (!id) return; const A = D.ABILITIES[id];
    if (['fireball', 'ice_lance', 'aimed_shot', 'quick_shot'].includes(id)) projectile(from[0], from[1], from[2], () => [m.dx, m.dz], A.color, 30, null, id === 'fireball' ? 1.4 : 0.8);
    if (A.radius) fxRing(id === 'volley' ? m.dx : r.dx, id === 'volley' ? m.dz : r.dz, A.radius, A.color);
  }
  let presT = 0, lastPres = '';
  function sendPresence(dt) {
    presT -= dt; if (presT > 0) return; presT = 1 / tune.presence_rate;
    const me = S.me;
    const p = me && S.scene === 'play' ? { g: 1, n: me.name, s: me.side, r: me.race, c: me.cls, l: me.level, x: Math.round(me.x * 10) / 10, z: Math.round(me.z * 10) / 10, ry: Math.round(me.ry * 100) / 100,
      hp: Math.round(me.hp / stats().maxHp * 100), a: !me.alive ? 2 : me.cast ? 3 : me.moving ? 1 : 0, tg: S.target && S.target[0] === 'm' ? +S.target.slice(1) : -1, fx: me.fx,
      w: me.equip.weapon ? me.equip.weapon.rar : 0, ar: me.equip.armor ? me.equip.armor.rar : 0 } : { g: 0 };
    const s = JSON.stringify(p); if (s === lastPres) return; lastPres = s;
    const patch = {}; for (const k of PRES_KEYS) patch[k] = k in p ? p[k] : null;
    Net.presence(patch);
  }
  // events from the room
  Net.on('mobs', onSnapshot);
  Net.on('hit', msg => {
    if (!S.host || msg.sameTab) return;
    const d = msg.data || {}, m = S.mobs[d.m | 0]; if (!m) return;
    const dmg = clamp(+d.d || 0, 0, 5000);
    hostDamage(m, dmg, msg.peer, { st: clamp(+d.st || 0, 0, 3), rt: clamp(+d.rt || 0, 0, 5), sl: clamp(+d.sl || 0, 0, 0.8), sf: clamp(+d.sf || 0, 0, 6) });
    const r = S.remotes.get(msg.peer); if (r) floatText(m.dx, H(m.dx, m.dz) + m.model.height + 0.3, m.dz, Math.round(dmg), 'other');
  });
  Net.on('kill', msg => {
    if (msg.sameTab || msg.peer !== electHost()) return;
    const d = msg.data || {}, m = S.mobs[d.m | 0]; if (!m) return;
    markDead(m);
    if (Array.isArray(d.cr) && d.cr.map(String).includes(myKey())) award(m, 'k' + (d.k | 0));
  });
  Net.on('mhit', msg => {
    if (msg.sameTab) return;
    const d = msg.data || {}, m = S.mobs[d.m | 0]; if (!m) return;
    if (String(d.to) === myKey()) takeHit(m, clamp(+d.d || 0, 0, 2000), d.k | 0);
    else showMobAttack(m, S.remotes.get(String(d.to)), d.k | 0);
  });
  Net.on('chat', msg => {
    if (msg.sameTab) return;
    const d = msg.data || {}, r = S.remotes.get(msg.peer); if (!r) return;
    let txt = String(d.t || '').replace(BAD_CHARS, '').slice(0, 120); if (!txt) return;
    if (S.me && r.side !== S.me.side) txt = garble(txt);
    chatLine(r.name, txt, r.side === (S.me ? S.me.side : 'good') ? '#cfe3ff' : '#ff9a8a');
    bubble(r, txt); sfx('chat');
  });
  function garble(s) { // the other side's tongue, like WoW's languages
    const sy = ['ka', 'zul', 'mor', 'eth', 'grak', 'nu', 'vos', 'thar', 'ul', 'ri'];
    return s.split(/\s+/).map(w => { let h = 0; for (const c of w) h = (h * 31 + c.charCodeAt(0)) >>> 0; let o = ''; const n = Math.max(1, Math.ceil(w.length / 3)); for (let i = 0; i < n; i++) o += sy[(h >> (i * 3)) % sy.length]; return o; }).join(' ');
  }
  function sendChat() {
    const inp = $('chatin'), txt = inp.value.replace(/[\u0000-\u001f\u007f]/g, '').trim().slice(0, 120);
    inp.value = ''; inp.blur(); $('chatbox').classList.remove('open');
    if (!txt || !S.me) return;
    chatLine(S.me.name, txt, '#ffffff'); bubble(S.me, txt);
    if (Net.mode !== 'solo') Net.emit('chat', { t: txt });
  }

  // ---- Looks: projectiles, rings, bursts, the level pillar -------------------------------------
  function projectile(x, y, z, to, color, speed, onHit, size = 0.8) {
    const g = WD.glow(color, size * 2.2, 0.95); g.position.set(x, y, z); scene.add(g);
    const core = new T.Mesh(WD.ball(size * 0.22, 0), new T.MeshBasicMaterial({ color })); g.add(core);
    S.projectiles.push({ g, to, speed, onHit, t: 0 });
  }
  function fxRing(x, z, r, color) {
    const m = new T.Mesh(new T.RingGeometry(r * 0.85, r, 40).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ color, transparent: true, opacity: 0.8, depthWrite: false, side: T.DoubleSide }));
    m.position.set(x, H(x, z) + 0.15, z); scene.add(m); S.fxs.push({ o: m, t: 0, dur: 0.6, kind: 'ring' });
  }
  function burst(x, y, z, color, n) {
    for (let i = 0; i < n; i++) {
      const s = WD.glow(color, 0.5, 0.9); s.position.set(x, y, z); scene.add(s);
      S.fxs.push({ o: s, t: 0, dur: 0.6 + fxr() * 0.3, kind: 'spark', vx: (fxr() - 0.5) * 8, vy: fxr() * 6, vz: (fxr() - 0.5) * 8 });
    }
  }
  function pillar(x, z) {
    const m = new T.Mesh(new T.CylinderGeometry(1.4, 1.4, 14, 16, 1, true), new T.MeshBasicMaterial({ color: '#ffd250', transparent: true, opacity: 0.55, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide }));
    m.position.set(x, H(x, z) + 7, z); scene.add(m); S.fxs.push({ o: m, t: 0, dur: 1.6, kind: 'pillar' });
  }
  function updateFx(dt) {
    for (const p of S.projectiles) {
      const [tx, tz] = p.to(); const ty = H(tx, tz) + 1.2;
      const dx = tx - p.g.position.x, dy = ty - p.g.position.y, dz = tz - p.g.position.z, d = Math.hypot(dx, dy, dz);
      p.t += dt;
      if (d < 0.6 || p.t > 3) { p.done = true; scene.remove(p.g); if (p.onHit) p.onHit(); continue; }
      const s = Math.min(d, p.speed * dt); p.g.position.x += dx / d * s; p.g.position.y += dy / d * s; p.g.position.z += dz / d * s;
    }
    S.projectiles = S.projectiles.filter(p => !p.done);
    for (const f of S.fxs) {
      f.t += dt; const k = f.t / f.dur;
      if (f.kind === 'ring') { f.o.scale.setScalar(0.4 + k * 0.6); f.o.material.opacity = 0.8 * (1 - k); }
      else if (f.kind === 'spark') { f.o.position.x += f.vx * dt; f.o.position.y += f.vy * dt; f.o.position.z += f.vz * dt; f.vy -= 12 * dt; f.o.material = f.o.material; f.o.scale.setScalar(0.5 * (1 - k)); }
      else if (f.kind === 'pillar') { f.o.material.opacity = 0.55 * (1 - k); f.o.scale.x = f.o.scale.z = 1 + k * 0.5; }
      if (k >= 1) { f.done = true; scene.remove(f.o); }
    }
    S.fxs = S.fxs.filter(f => !f.done);
  }

  // ---- The HUD: frames, bar, nameplates, numbers, chat, toasts ---------------------------------
  const layer = $('labels');
  function el(tag, cls, parent) { const e = document.createElement(tag); if (cls) e.className = cls; if (parent) parent.appendChild(e); return e; }
  function nameplate(ent) {
    if (!ent.np) { ent.np = el('div', 'np', layer); ent.npName = el('div', 'npn', ent.np); ent.npBar = el('div', 'npb', ent.np); ent.npFill = el('div', 'npf', ent.npBar); }
    return ent.np;
  }
  const v3 = new T.Vector3();
  let hudBoxes = [];
  function measureHud() { // labels in the world hide behind the HUD's panels instead of running under them
    hudBoxes = [];
    for (const id of ['pf', 'tf', 'mmwrap', 'sidebtns', 'actions', 'targetbtn', 'chatarea', 'hint']) {
      const e = $(id); if (!e || e.classList.contains('hidden')) continue;
      const r = e.getBoundingClientRect(); if (r.width) hudBoxes.push([r.left - 40, r.top - 6, r.right + 40, r.bottom + 22]);
    }
  }
  function placeAt(div, x, y, z, avoidHud) {
    v3.set(x, y, z).project(camera);
    if (v3.z > 1 || Math.abs(v3.x) > 1.2 || Math.abs(v3.y) > 1.2) { div.style.display = 'none'; return false; }
    const sx = (v3.x + 1) / 2 * innerWidth, sy = (1 - v3.y) / 2 * innerHeight;
    if (avoidHud) for (const b of hudBoxes) if (sx > b[0] && sx < b[2] && sy > b[1] && sy < b[3]) { div.style.display = 'none'; return false; }
    div.style.display = 'block'; div.style.transform = `translate(${sx.toFixed(1)}px, ${sy.toFixed(1)}px) translate(-50%, -100%)`;
    return true;
  }
  function conColor(lv) { const d = lv - (S.me ? S.me.level : 1); return d <= -5 ? '#9a9a9a' : d <= -3 ? '#4fd44f' : d <= 2 ? '#ffe14a' : d <= 4 ? '#ff9a3a' : '#ff4a3a'; }
  function updateLabels(dt) {
    const me = S.me; hudT -= dt; if (hudT <= 0) { hudT = 0.5; measureHud(); }
    for (const m of S.mobs) {
      const show = m.model.root.visible && m.st !== ST.dead && me && Math.hypot(m.dx - me.x, m.dz - me.z) < 42;
      if (!show) { if (m.np) m.np.style.display = 'none'; continue; }
      nameplate(m);
      const tgt = S.target === 'm' + m.id;
      if (m.npLv !== m.lv || m.npT !== tgt) { m.npName.textContent = `${m.M.name}  ${m.M.elite ? 'Elite ' : ''}${m.lv}`; m.npName.style.color = conColor(m.lv); m.npLv = m.lv; m.npT = tgt; m.np.classList.toggle('tgt', tgt); }
      const hp = clamp((m.hp - m.pend) / m.max, 0, 1);
      m.npBar.style.display = hp < 1 || tgt ? 'block' : 'none'; m.npFill.style.width = (hp * 100).toFixed(1) + '%';
      placeAt(m.np, m.dx, H(m.dx, m.dz) + m.model.height + 0.5, m.dz, true);
    }
    for (const r of S.remotes.values()) {
      if (!r.model) continue; nameplate(r);
      const friend = me && r.side === me.side;
      const label = `${r.name}  ${r.level}`;
      if (r.npName.textContent !== label) r.npName.textContent = label;
      r.npName.style.color = friend ? '#8fd0ff' : '#ff6a5a'; r.npFill.style.width = r.hpPct + '%'; r.npFill.style.background = friend ? '#3fd06a' : '#e04a3a';
      r.np.classList.toggle('tgt', S.target === 'p' + r.peer);
      placeAt(r.np, r.dx, H(r.dx, r.dz) + r.model.height + 0.5, r.dz, true);
      if (r.bubble) { r.bubbleT -= dt; if (r.bubbleT <= 0) { r.bubble.remove(); r.bubble = null; } else placeAt(r.bubble, r.dx, H(r.dx, r.dz) + r.model.height + 1.2, r.dz); }
    }
    if (me && me.bubble) { me.bubbleT -= dt; if (me.bubbleT <= 0) { me.bubble.remove(); me.bubble = null; } else placeAt(me.bubble, me.x, H(me.x, me.z) + me.model.height + 0.9, me.z); }
    for (const f of floats) { f.t += dt; const k = f.t / f.dur; if (k >= 1) { f.el.remove(); f.done = true; continue; } f.el.style.opacity = String(1 - k * k); placeAt(f.el, f.x, f.y + k * 1.4, f.z); }
    for (let i = floats.length - 1; i >= 0; i--) if (floats[i].done) floats.splice(i, 1);
  }
  const floats = [];
  function floatText(x, y, z, txt, kind) {
    if (floats.length > 40) { const f = floats.shift(); f.el.remove(); }
    const e = el('div', 'ft ' + kind, layer); e.textContent = String(txt);
    floats.push({ el: e, x: x + (fxr() - 0.5) * 0.8, y, z: z + (fxr() - 0.5) * 0.8, t: 0, dur: kind === 'xp' ? 1.6 : 1.0 });
  }
  function bubble(ent, txt) { if (ent.bubble) ent.bubble.remove(); ent.bubble = el('div', 'bubble', layer); ent.bubble.textContent = txt; ent.bubbleT = 5; }
  function chatLine(name, txt, color) {
    const log = $('chatlog'), line = el('div', 'cl', log);
    if (name) { const n = el('span', 'cn', line); n.textContent = `[${name}] `; }
    const t = el('span', '', line); t.textContent = txt; line.style.color = color || '#fff';
    while (log.children.length > 30) log.removeChild(log.firstChild);
    log.scrollTop = log.scrollHeight; line.dataset.t = String(clock.now());
  }
  function toast(txt, color, dur = 1.8) {
    const box = $('toasts'), t = el('div', 'toast', box); t.textContent = txt; t.style.color = color || '#fff';
    while (box.children.length > 4) box.removeChild(box.firstChild);
    setTimeout(() => t.classList.add('fade'), dur * 1000); setTimeout(() => t.remove(), dur * 1000 + 600);
  }
  function lootToast(it) { toast(`You receive: [${it.name}]`, RARITY[it.rar].color, 2.6); }
  let bannerT = 0;
  function banner(title, sub, color) { $('bannerT').textContent = title; $('bannerS').textContent = sub || ''; $('bannerT').style.color = color || '#ffe9a8'; $('banner').classList.add('show'); bannerT = 3; }

  // ability icons, drawn once
  function abilityIcon(id) {
    const A = D.ABILITIES[id], c = document.createElement('canvas'); c.width = c.height = 96; const g = c.getContext('2d');
    const gr = g.createRadialGradient(48, 40, 6, 48, 48, 60); gr.addColorStop(0, A.color); gr.addColorStop(1, '#1a1410'); g.fillStyle = gr; g.fillRect(0, 0, 96, 96);
    g.strokeStyle = '#fff'; g.fillStyle = '#fff'; g.lineWidth = 6; g.lineCap = 'round'; g.lineJoin = 'round';
    const L = (pts) => { g.beginPath(); pts.forEach(([x, y], i) => i ? g.lineTo(x, y) : g.moveTo(x, y)); g.stroke(); };
    switch (id) {
      case 'heroic_strike': L([[24, 72], [70, 26]]); L([[30, 50], [46, 66]]); break;
      case 'charge': L([[18, 48], [72, 48]]); L([[56, 32], [74, 48], [56, 64]]); g.lineWidth = 3; L([[14, 34], [36, 34]]); L([[14, 62], [36, 62]]); break;
      case 'whirlwind': for (let i = 0; i < 3; i++) { g.beginPath(); g.arc(48, 48, 12 + i * 10, i, i + 3.6); g.stroke(); } break;
      case 'last_stand': L([[48, 18], [72, 28], [68, 58], [48, 78], [28, 58], [24, 28], [48, 18]]); L([[48, 36], [48, 62]]); L([[36, 49], [60, 49]]); break;
      case 'fireball': g.beginPath(); g.arc(56, 42, 16, 0, 7); g.fill(); L([[42, 54], [20, 76]]); L([[48, 60], [32, 80]]); break;
      case 'ice_lance': g.beginPath(); g.moveTo(74, 22); g.lineTo(60, 52); g.lineTo(22, 74); g.lineTo(44, 40); g.closePath(); g.fill(); break;
      case 'frost_nova': for (let i = 0; i < 6; i++) { const a = i * Math.PI / 3; L([[48, 48], [48 + Math.cos(a) * 30, 48 + Math.sin(a) * 30]]); } break;
      case 'blink': L([[22, 30], [40, 48], [22, 66]]); L([[44, 30], [62, 48], [44, 66]]); g.beginPath(); g.arc(72, 48, 6, 0, 7); g.fill(); break;
      case 'aimed_shot': g.beginPath(); g.arc(48, 48, 22, 0, 7); g.stroke(); L([[48, 16], [48, 34]]); L([[48, 62], [48, 80]]); L([[16, 48], [34, 48]]); L([[62, 48], [80, 48]]); break;
      case 'quick_shot': L([[18, 72], [74, 24]]); L([[56, 22], [76, 22], [76, 42]]); break;
      case 'disengage': g.beginPath(); g.arc(52, 52, 24, 3.4, 6.1); g.stroke(); L([[24, 40], [28, 58], [44, 52]]); break;
      case 'volley': for (const x of [28, 48, 68]) { L([[x, 18], [x, 66]]); L([[x - 8, 56], [x, 70], [x + 8, 56]]); } break;
    }
    return c.toDataURL();
  }
  function buildActionBar() {
    const bar = $('actions'); bar.textContent = '';
    D.CLASSES[S.me.cls].abilities.forEach((id, i) => {
      const A = D.ABILITIES[id], b = el('button', 'ab', bar); b.dataset.i = String(i);
      b.style.backgroundImage = `url(${abilityIcon(id)})`;
      el('div', 'abcd', b); const k = el('div', 'abk', b); k.textContent = String(i + 1);
      const c = el('div', 'abc', b); c.textContent = A.cost ? String(A.cost) : '';
      if (S.me.level < A.level) { b.classList.add('locked'); const l = el('div', 'abl', b); l.textContent = 'Lv ' + A.level; }
      b.title = `${A.name}: ${A.text}`;
      b.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); startAudio(); actions.push(() => useAbility(i)); });
    });
  }
  function updateFrames() {
    const me = S.me, s = stats(), C = D.CLASSES[me.cls], R = D.RACES[me.race];
    $('pfName').textContent = me.name; $('pfLv').textContent = String(me.level);
    $('pfSub').textContent = `${R.name} ${C.name}`;
    $('pfHp').style.width = clamp(me.hp / s.maxHp * 100, 0, 100) + '%'; $('pfHpT').textContent = `${Math.ceil(Math.max(0, me.hp))} / ${s.maxHp}`;
    $('pfRes').style.width = clamp(me.res / s.resMax * 100, 0, 100) + '%'; $('pfResT').textContent = `${Math.floor(me.res)} ${C.resource}`;
    $('pfRes').className = 'fill res ' + C.resource;
    const need = xpNeed(me.level); $('xpfill').style.width = (me.level >= tune.level_cap ? 100 : clamp(me.xp / need * 100, 0, 100)) + '%';
    $('xptext').textContent = me.level >= tune.level_cap ? `Level ${me.level} (max)` : `Level ${me.level}  ·  ${me.xp} / ${need} XP`;
    const t = targetEnt(), tf = $('tf');
    if (!t) tf.classList.add('hidden');
    else {
      tf.classList.remove('hidden');
      if (t.type !== undefined) { $('tfName').textContent = t.M.name; $('tfLv').textContent = (t.M.elite ? 'Elite ' : '') + t.lv; $('tfLv').style.color = conColor(t.lv); const hp = clamp((t.hp - t.pend) / t.max, 0, 1); $('tfHp').style.width = (hp * 100) + '%'; $('tfHpT').textContent = `${Math.max(0, Math.ceil(t.hp - t.pend))} / ${t.max}`; $('tfSub').textContent = t.st === ST.chase ? 'In combat' : ''; }
      else { $('tfName').textContent = t.name; $('tfLv').textContent = String(t.level); $('tfLv').style.color = '#cfe3ff'; $('tfHp').style.width = t.hpPct + '%'; $('tfHpT').textContent = t.hpPct + '%'; $('tfSub').textContent = `${D.RACES[t.race].name} ${D.CLASSES[t.cls].name}${t.side !== me.side ? '  ·  other side' : ''}`; }
    }
    const btns = $('actions').children;
    C.abilities.forEach((id, i) => {
      const A = D.ABILITIES[id], b = btns[i]; if (!b) return;
      const cd = Math.max(me.cds[id] || 0, me.gcd), frac = A.cd && (me.cds[id] || 0) > me.gcd ? (me.cds[id] || 0) / A.cd : me.gcd / tune.gcd;
      b.firstChild.style.background = cd > 0 ? `conic-gradient(rgba(0,0,0,0.65) ${(frac * 360).toFixed(0)}deg, transparent 0)` : 'none';
      b.classList.toggle('nores', me.res < A.cost);
    });
    const cb = $('castbar');
    if (me.cast) { cb.classList.remove('hidden'); $('castfill').style.width = (me.cast.t / me.cast.total * 100) + '%'; $('casttext').textContent = D.ABILITIES[me.cast.id].name; } else cb.classList.add('hidden');
    const n = [...S.remotes.values()].filter(r => r.inWorld).length;
    $('online').textContent = Net.mode === 'solo' ? 'Solo' : `${n + 1} in world${S.host ? '  ·  host' : ''}`;
    $('gold').textContent = fmtGold(me.gold);
    if (!me.alive) { const left = Math.max(0, tune.respawn_delay - me.deadT); $('release').textContent = left > 0 ? `Rise in ${Math.ceil(left)}` : `Rise in ${D.SIDES[me.side].capital}`; $('release').disabled = left > 0; }
  }
  // the minimap: north up, 90 m around you
  const mm = $('minimap'), mmg = mm.getContext('2d');
  function drawMinimap() {
    const me = S.me, R = 90, sz = mm.width, k = sz / 2 / R;
    mmg.clearRect(0, 0, sz, sz); mmg.save(); mmg.beginPath(); mmg.arc(sz / 2, sz / 2, sz / 2 - 2, 0, 7); mmg.clip();
    mmg.fillStyle = 'rgba(30,40,28,0.85)'; mmg.fillRect(0, 0, sz, sz);
    const P = (x, z) => [sz / 2 + (x - me.x) * k, sz / 2 + (z - me.z) * k];
    for (const zn of D.ZONES) { const [x, y] = P(zn.x, zn.z); mmg.fillStyle = zn.name === 'Valoria' ? 'rgba(90,150,240,0.5)' : zn.name === 'Gloomspire' ? 'rgba(160,80,230,0.5)' : zn.name === 'Noxmarsh Fen' ? 'rgba(40,90,70,0.5)' : zn.name === 'The Ember Heart' ? 'rgba(200,80,40,0.45)' : zn.name === 'The Shattered Crags' ? 'rgba(140,130,120,0.45)' : 'rgba(0,0,0,0)'; mmg.beginPath(); mmg.arc(x, y, zn.r * k, 0, 7); mmg.fill(); }
    for (const m of S.mobs) { if (m.st === ST.dead) continue; const [x, y] = P(m.dx, m.dz); if (Math.hypot(x - sz / 2, y - sz / 2) > sz / 2) continue; mmg.fillStyle = S.target === 'm' + m.id ? '#ffffff' : m.M.elite ? '#ff7a3a' : '#e04a3a'; mmg.fillRect(x - 2, y - 2, m.M.elite ? 6 : 4, m.M.elite ? 6 : 4); }
    for (const r of S.remotes.values()) { const [x, y] = P(r.dx, r.dz); mmg.fillStyle = r.side === me.side ? '#4fd0ff' : '#ff4a8a'; mmg.beginPath(); mmg.arc(x, y, 3.5, 0, 7); mmg.fill(); }
    mmg.restore();
    mmg.save(); mmg.translate(sz / 2, sz / 2); mmg.rotate(-me.ry + Math.PI); mmg.fillStyle = '#ffe14a'; mmg.beginPath(); mmg.moveTo(0, -7); mmg.lineTo(5, 5); mmg.lineTo(0, 2); mmg.lineTo(-5, 5); mmg.closePath(); mmg.fill(); mmg.restore();
    mmg.strokeStyle = '#c9b48a'; mmg.lineWidth = 3; mmg.beginPath(); mmg.arc(sz / 2, sz / 2, sz / 2 - 2, 0, 7); mmg.stroke();
    mmg.fillStyle = '#e8dcc0'; mmg.font = '700 12px Georgia, serif'; mmg.textAlign = 'center'; mmg.fillText('N', sz / 2, 13);
  }
  // the gear and bag panel
  function openGear() { if (!S.me) return; $('gear').classList.remove('hidden'); renderGear(); }
  function closeGear() { $('gear').classList.add('hidden'); $('tip').classList.add('hidden'); }
  function itemLines(it) {
    const out = [];
    if (it.dmg) out.push(`+${it.dmg} weapon power`); if (it.armor) out.push(`+${it.armor} armor`); if (it.hp) out.push(`+${it.hp} health`);
    if (it.crit) out.push(`+${(it.crit * 100).toFixed(1)}% critical strike`); if (it.regen) out.push(`+${Math.round(it.regen * 100)}% regen`);
    return out;
  }
  function slotDiv(parent, it, label, onTap) {
    const d = el('button', 'slot', parent);
    if (it) { d.style.borderColor = RARITY[it.rar].color; const n = el('div', 'sn', d); n.textContent = it.name; n.style.color = RARITY[it.rar].color; const s = el('div', 'ss', d); s.textContent = itemLines(it)[0] || ''; }
    else { const n = el('div', 'sn empty', d); n.textContent = label; }
    d.addEventListener('click', e => { e.stopPropagation(); sfx('ui'); onTap(); });
  }
  function renderGear() {
    const me = S.me, s = stats(), C = D.CLASSES[me.cls], R = D.RACES[me.race];
    $('gTitle').textContent = `${me.name}  ·  Level ${me.level} ${R.name} ${C.name}`;
    $('gTrait').textContent = `${R.trait}: ${R.text}`;
    $('gStats').textContent = `Health ${s.maxHp}   Power ${s.power.toFixed(1)}   Armor ${s.armor}   Crit ${(s.crit * 100).toFixed(1)}%   Gold ${fmtGold(me.gold)}`;
    const eq = $('gEquip'); eq.textContent = '';
    for (const slot of ['weapon', 'armor', 'trinket']) slotDiv(eq, me.equip[slot], `No ${slot}`, () => me.equip[slot] && showTip(me.equip[slot], 'equipped'));
    const bag = $('gBag'); bag.textContent = '';
    for (let i = 0; i < tune.bag_slots; i++) { const it = me.bag[i]; slotDiv(bag, it, 'Empty', () => it && showTip(it, 'bag')); }
    $('gBagN').textContent = `Bag ${me.bag.length} / ${tune.bag_slots}`;
  }
  function showTip(it, where) {
    const tip = $('tip'); tip.classList.remove('hidden');
    $('tipName').textContent = it.name; $('tipName').style.color = RARITY[it.rar].color;
    $('tipSub').textContent = `${RARITY[it.rar].name} ${it.slot}  ·  item level ${it.ilvl}`;
    const lines = $('tipLines'); lines.textContent = ''; for (const l of itemLines(it)) { const d = el('div', '', lines); d.textContent = l; }
    const cur = S.me.equip[it.slot], cmp = where === 'bag' ? itemScore(it) - itemScore(cur) : 0;
    $('tipCmp').textContent = where === 'bag' ? (cmp > 0 ? 'An upgrade over what you wear' : cmp < 0 ? 'Weaker than what you wear' : 'About the same as what you wear') : 'Equipped';
    $('tipCmp').style.color = cmp > 0 ? '#5fff7a' : cmp < 0 ? '#ff8a7a' : '#c9d6df';
    $('tipEquip').classList.toggle('hidden', where !== 'bag'); $('tipSell').classList.toggle('hidden', where !== 'bag');
    tipItem = it;
  }
  let tipItem = null;
  $('tipEquip').addEventListener('click', () => {
    const me = S.me, it = tipItem; if (!it) return; const i = me.bag.indexOf(it); if (i < 0) return;
    me.bag.splice(i, 1); if (me.equip[it.slot]) me.bag.push(me.equip[it.slot]); me.equip[it.slot] = it;
    const s = stats(); me.hp = Math.min(me.hp, s.maxHp);
    if (gearKey(me) !== me.modelKey) { const p = me.model.root.position.clone(); rebuildMyModel(); me.model.root.position.copy(p); }
    $('tip').classList.add('hidden'); renderGear(); saveChar(); sfx('loot1');
  });
  $('tipSell').addEventListener('click', () => {
    const me = S.me, it = tipItem; if (!it) return; const i = me.bag.indexOf(it); if (i < 0) return;
    me.bag.splice(i, 1); const g = it.ilvl * 8 * (it.rar + 1); me.gold += g; toast(`Sold for ${fmtGold(g)}`, '#ffd76a');
    $('tip').classList.add('hidden'); renderGear(); saveChar(); sfx('gold');
  });
  $('tipClose').addEventListener('click', () => $('tip').classList.add('hidden'));
  $('gearbtn').addEventListener('click', () => { sfx('ui'); $('gear').classList.contains('hidden') ? openGear() : closeGear(); });
  $('gClose').addEventListener('click', closeGear);
  $('release').addEventListener('click', () => actions.push(release));
  $('chatbtn').addEventListener('click', () => { const b = $('chatbox'); b.classList.add('open'); $('chatin').focus(); });
  $('chatsend').addEventListener('click', sendChat);
  $('targetbtn').addEventListener('pointerdown', e => { e.preventDefault(); actions.push(autoTarget); sfx('ui'); });
  $('mutebtn').addEventListener('click', () => { muted = !muted; $('mutebtn').classList.toggle('off', muted); });

  // ---- Character creation ---------------------------------------------------------------------
  const pick = { side: 'good', race: 'valoria', cls: 'warrior', name: '' };
  let preview = null, saved = null;
  function buildCreate() {
    const races = $('races'); races.textContent = '';
    for (const [id, R] of Object.entries(D.RACES)) {
      if (R.side !== pick.side) continue;
      const b = el('button', 'rc' + (pick.race === id ? ' on' : ''), races);
      const n = el('div', 'rcn', b); n.textContent = R.name; const c = el('div', 'rcc', b); c.textContent = R.city;
      b.addEventListener('click', () => { pick.race = id; sfx('ui'); buildCreate(); });
    }
    const R = D.RACES[pick.race];
    $('raceinfo').textContent = `${R.city}, ${R.people}, ruled by ${R.ruler}. ${R.trait}: ${R.text}.`;
    const cl = $('classes'); cl.textContent = '';
    for (const [id, C] of Object.entries(D.CLASSES)) {
      const b = el('button', 'cc' + (pick.cls === id ? ' on' : ''), cl); b.style.setProperty('--cc', C.color);
      const n = el('div', 'ccn', b); n.textContent = C.name; const t = el('div', 'cct', b); t.textContent = C.text;
      b.addEventListener('click', () => { pick.cls = id; sfx('ui'); buildCreate(); });
    }
    document.querySelectorAll('.sideb').forEach(b => b.classList.toggle('on', b.dataset.side === pick.side));
    $('create').dataset.side = pick.side;
    if (!preview || preview.key !== pick.race + pick.cls) {
      if (preview) scene.remove(preview.root);
      preview = WD.humanoid(pick.race, pick.cls, { weapon: 0, armor: 0 }); preview.key = pick.race + pick.cls; scene.add(preview.root);
    }
  }
  document.querySelectorAll('.sideb').forEach(b => b.addEventListener('click', () => {
    pick.side = b.dataset.side; pick.race = Object.keys(D.RACES).find(k => D.RACES[k].side === pick.side);
    if (!$('cname').dataset.typed) $('cname').value = randName(pick.side); sfx('ui'); buildCreate();
  }));
  $('dice').addEventListener('click', () => { $('cname').value = randName(pick.side); $('cname').dataset.typed = ''; sfx('ui'); });
  $('cname').addEventListener('input', () => { $('cname').dataset.typed = '1'; });
  function cleanName(s) { s = String(s || '').replace(/[^A-Za-zÀ-ɏ' -]/g, '').trim().slice(0, 14); return s ? s[0].toUpperCase() + s.slice(1) : randName(pick.side); }
  function createAndEnter() {
    if (saved && !confirmNew) { $('newwarn').classList.remove('hidden'); confirmNew = true; return; }
    const c = newChar(cleanName($('cname').value), pick.side, pick.race, pick.cls);
    enterWorld(c);
  }
  let confirmNew = false;
  $('enter').addEventListener('click', () => { startAudio(); actions.push(createAndEnter); });
  $('continue').addEventListener('click', () => { startAudio(); if (saved) actions.push(() => enterWorld(saved)); });
  function showSaved(c) {
    if (!c || !D.RACES[c.race] || !D.CLASSES[c.cls]) return;
    saved = c; c.level = clamp(c.level | 0, 1, tune.level_cap); c.bag = Array.isArray(c.bag) ? c.bag : []; c.equip = c.equip || { weapon: null, armor: null, trinket: null };
    $('cont').classList.remove('hidden');
    $('contName').textContent = `${c.name}, level ${c.level} ${D.RACES[c.race].name} ${D.CLASSES[c.cls].name}`;
  }

  // ---- The camera and moving ------------------------------------------------------------------
  function movePlayer(dt) {
    const me = S.me;
    me.gcd = Math.max(0, me.gcd - dt); for (const k in me.cds) me.cds[k] = Math.max(0, me.cds[k] - dt);
    me.hurt = Math.max(0, (me.hurt || 0) - dt); me.spin = Math.max(0, (me.spin || 0) - dt);
    if (!me.alive) { me.deadT += dt; me.moving = false; return; }
    if (me.dash) {
      const d = me.dash; d.t += dt; const k = Math.min(1, d.t / d.dur);
      me.x = d.x0 + (d.x1 - d.x0) * k; me.z = d.z0 + (d.z1 - d.z0) * k;
      if (k >= 1) { me.dash = null; if (d.then) d.then(); }
      me.moving = true; return;
    }
    let f = 0, s = 0;
    if (!typing()) {
      if (down.has('KeyW') || down.has('ArrowUp')) f += 1; if (down.has('KeyS') || down.has('ArrowDown')) f -= 1;
      if (down.has('KeyD') || down.has('ArrowRight')) s += 1; if (down.has('KeyA') || down.has('ArrowLeft')) s -= 1;
    }
    if (joy.active) { const dx = joy.x - joy.ox, dy = joy.y - joy.oy, d = Math.hypot(dx, dy); if (d > 8) { const m = Math.min(1, d / 50); s = dx / d * m; f = -dy / d * m; } }
    const fx = -Math.sin(cam.yaw), fz = -Math.cos(cam.yaw), rx = Math.cos(cam.yaw), rz = -Math.sin(cam.yaw);
    let mx = fx * f + rx * s, mz = fz * f + rz * s; let mag = Math.min(1, Math.hypot(mx, mz));
    if (mag > 0.05) S.chase = false;
    else if (S.chase && !me.cast) { // run to the monster you picked, like tap-to-attack on phones
      const t = targetEnt();
      if (!t || t.type === undefined) S.chase = false;
      else {
        const reach = Math.max(2.2, D.CLASSES[me.cls].auto.range + t.M.size - 0.8), d = dist2(me, t);
        if (d > 45) S.chase = false;
        else if (d > reach) { mx = t.x - me.x; mz = t.z - me.z; mag = 1; f = 1; s = 0; }
      }
    }
    me.moving = mag > 0.05;
    if (me.moving) {
      const sp = stats().speed * (f < 0 && !joy.active ? 0.6 : 1) * mag;
      const ml = Math.hypot(mx, mz) || 1; mx /= ml; mz /= ml;
      me.x = clamp(me.x + mx * sp * dt, -228, 228); me.z = clamp(me.z + mz * sp * dt, -148, 148);
      const want = Math.atan2(mx, mz) + (f < 0 && !joy.active && s === 0 ? Math.PI : 0);
      me.ry += angDiff(want, me.ry) * Math.min(1, dt * tune.turn_speed);
      if (me.cast) { me.cast = null; fail('Cast interrupted'); }
      if (joy.active && clock.now() - cam.lastDrag > 0.6) { const behind = me.ry + Math.PI; cam.yaw += angDiff(behind, cam.yaw) * Math.min(1, dt * 1.2) * mag * Math.abs(Math.sin(angDiff(behind, cam.yaw)) + 0.2); }
    }
  }
  function updateCamera(dt) {
    const me = S.me; if (!me) return;
    const px = me.model.root.position.x, py = me.model.root.position.y, pz = me.model.root.position.z;
    const d = cam.dist, cp = Math.cos(cam.pitch);
    let cx = px + Math.sin(cam.yaw) * cp * d, cz = pz + Math.cos(cam.yaw) * cp * d, cy = py + tune.cam_height * 0.4 + Math.sin(cam.pitch) * d;
    cy = Math.max(cy, H(cx, cz) + 0.8);
    camera.position.lerp(new T.Vector3(cx, cy, cz), Math.min(1, dt * 12));
    camera.lookAt(px, py + 1.7, pz);
  }

  // ---- Scenes ---------------------------------------------------------------------------------
  let zoneT = 0, regenT = 0;
  const scenes = {
    create: {
      update(dt) {
        S.t += dt;
        if (pressed('Enter') && !typing()) createAndEnter();
        hostMobsIfAlone(dt);
      },
      draw(dt) {
        // the hero stands outside the gates with the capital behind
        const R = D.RACES[pick.race], g = R.side === 'good' ? 1 : -1, x = g * -142, z = 2;
        if (preview) { preview.root.position.set(x, H(x, z), z); preview.root.rotation.y = g * Math.PI / 2 + Math.sin(S.t * 0.6) * 0.5; WD.animate(preview, dt, false, false, S.t); }
        const portrait = innerHeight > innerWidth || innerWidth <= 760, y = H(x, z);
        if (portrait) { camera.position.set(x + g * 8.5, y + 1.7, z); camera.lookAt(x, y - 1.9, z); } // the hero sits above the panel
        else { camera.position.set(x + g * 5.2, y + 2.0, z + g * 0.6); camera.lookAt(x, y + 1.1, z + g * 2.1); }
      },
    },
    play: {
      update(dt) {
        const me = S.me; S.t += dt;
        if (pressed('KeyP') && Net.mode === 'solo') { S.scene = 'pause'; $('pause').classList.remove('hidden'); return; }
        if (pressed('Tab')) autoTarget();
        for (let i = 0; i < 4; i++) if (pressed('Digit' + (i + 1))) useAbility(i);
        if (pressed('KeyB') || pressed('KeyI')) $('gear').classList.contains('hidden') ? openGear() : closeGear();
        if (pressed('Escape')) { if (!$('gear').classList.contains('hidden')) closeGear(); else S.target = null; }
        if (pressed('Enter')) { $('chatbox').classList.add('open'); setTimeout(() => $('chatin').focus(), 0); }
        if (pressed('KeyM')) { muted = !muted; $('mutebtn').classList.toggle('off', muted); }
        movePlayer(dt);
        if (me.cast) {
          me.cast.t += dt; me.model.cast = 1;
          if (me.cast.t >= me.cast.total) {
            const c = me.cast; me.cast = null; const m = S.mobs[c.tgt];
            if (m && m.st !== ST.dead && dist2(me, m) <= D.ABILITIES[c.id].range + m.M.size + 2 && me.res >= D.ABILITIES[c.id].cost) resolveAbility(c.id, m); else fail('Target lost');
          }
        }
        if (me.alive) autoAttack(dt);
        // regen
        const s = stats(), C = D.CLASSES[me.cls];
        me.combatT += dt;
        if (me.alive) {
          if (C.resource === 'mana') me.res = Math.min(s.resMax, me.res + s.resMax * tune.mana_regen * s.regen * dt * (me.combatT > 5 ? 2 : 1));
          else if (C.resource === 'focus') me.res = Math.min(s.resMax, me.res + tune.focus_regen * s.regen * dt);
          else if (me.combatT > 5) me.res = Math.max(0, me.res - tune.rage_decay * dt);
          if (me.combatT > 5) me.hp = Math.min(s.maxHp, me.hp + s.maxHp * tune.out_of_combat_regen * s.regen * dt);
        }
        // the shared world
        syncRemotes(); updateHostRole();
        if (S.host) { hostMobs(dt); if (Net.mode !== 'solo') sendSnapshot(dt); }
        sendPresence(dt);
        // zones, saving
        zoneT -= dt;
        if (zoneT <= 0) {
          zoneT = 0.5; const zn = D.ZONES.find(z => Math.hypot(me.x - z.x, me.z - z.z) < z.r);
          const name = zn ? zn.name : 'The Wilds'; if (name !== S.zone) { if (S.zone) banner(name, zn ? (zn.lv === 'City' ? (name === 'Valoria' ? 'Capital of the Good Realms' : 'Capital of the Dark Realms') : `Level ${zn.lv}`) : '', '#ffe9a8'); S.zone = name; $('zone').textContent = name; }
        }
        me.sinceSave += dt; if (me.sinceSave > tune.save_every) saveChar();
        S.score = me.level * 1000 + me.xp;
      },
      draw(dt) {
        const me = S.me;
        updateFx(dt);
        // where everything is drawn: smooth toward the latest positions
        const vd = tune.view_distance + 10;
        for (const m of S.mobs) {
          const k = S.host ? 1 : Math.min(1, dt * 7);
          m.dx += (m.x - m.dx) * k; m.dz += (m.z - m.dz) * k; m.dry += angDiff(m.ry, m.dry) * Math.min(1, dt * 10);
          const far = Math.hypot(m.dx - me.x, m.dz - me.z) > vd, dead = m.st === ST.dead, gone = dead && S.t - m.deadAt > 4;
          m.model.root.visible = !far && !gone;
          if (!m.model.root.visible) continue;
          m.model.root.position.set(m.dx, H(m.dx, m.dz), m.dz); m.model.root.rotation.y = m.dry;
          const moving = !dead && (Math.abs(m.x - m.dx) + Math.abs(m.z - m.dz) > 0.05 || m.st === ST.wander || m.st === ST.ret || (m.st === ST.chase && S.host && m.stunT <= 0 && m.rootT <= 0));
          WD.animate(m.model, dt, moving, dead, S.t + m.id);
        }
        for (const r of S.remotes.values()) {
          if (!r.model) continue;
          const k = Math.min(1, dt * 10);
          r.dx += (r.x - r.dx) * k; r.dz += (r.z - r.dz) * k; r.dry += angDiff(r.ry, r.dry) * k;
          r.model.root.position.set(r.dx, H(r.dx, r.dz), r.dz); r.model.root.rotation.y = r.dry;
          r.model.root.visible = Math.hypot(r.dx - me.x, r.dz - me.z) < vd;
          if (r.anim === 3) r.model.cast = 1;
          WD.animate(r.model, dt, r.anim === 1, !r.alive, S.t);
        }
        me.model.root.position.set(me.x, H(me.x, me.z), me.z); me.model.root.rotation.y = me.ry + (me.spin > 0 ? (0.4 - me.spin) * 15.7 : 0);
        WD.animate(me.model, dt, me.moving && !me.dash, !me.alive, S.t);
        for (const g of world.groups) g.group.visible = Math.hypot(g.x - me.x, g.z - me.z) < vd + g.r;
        updateCamera(dt);
        updateLabels(dt); frT -= dt; if (frT <= 0) { frT = 0.06; updateFrames(); }
        mmT -= dt; if (mmT <= 0) { mmT = 0.1; drawMinimap(); }
        // the first-minute marker over the nearest starter camp
        if (S.hint > 0) {
          const camp = D.SPAWNS.find(s => s.id === (me.side === 'good' ? 'valoria_wolves' : 'gloom_wolves'));
          hintMark.visible = true; hintMark.position.set(camp.x, H(camp.x, camp.z) + 9 + Math.sin(S.t * 3) * 0.6, camp.z); hintMark.rotation.y = S.t;
          $('hint').classList.remove('hidden');
        } else { hintMark.visible = false; $('hint').classList.add('hidden'); }
        bannerT -= dt; if (bannerT <= 0) $('banner').classList.remove('show');
        joyEl();
        for (const line of $('chatlog').children) line.classList.toggle('old', clock.now() - Number(line.dataset.t) > 12);
      },
    },
    pause: {
      update() { if (pressed('KeyP') || pressed('Escape') || pressed('Enter')) { S.scene = 'play'; $('pause').classList.add('hidden'); } },
      draw(dt) { updateCamera(dt); },
    },
    figures: { // every race and every monster side by side, for the outline check (?scene=figures)
      update(dt) { S.t += dt; },
      draw(dt) {
        if (!figs) {
          figs = []; const x0 = -60, z0 = 60; let i = 0;
          for (const o of world.props) o.visible = false;
          for (const id of Object.keys(D.RACES)) { const x = x0 - 13 + i * 2.9 + (i >= 5 ? 1.2 : 0), z = z0 + (i % 2) * 1.6; const m = WD.humanoid(id, ['warrior', 'mage', 'ranger'][i % 3], { weapon: i % 4, armor: (i + 1) % 4 }); m.root.position.set(x, H(x, z), z); scene.add(m.root); figs.push({ m, label: D.RACES[id].name, x, z, h: m.height }); i++; }
          let j = 0; for (const t of ['wolf', 'boar', 'lurker', 'golem', 'wyrmling', 'ashmaw']) { const m = WD.monster(t); const x = x0 - 15 + j * 5.2 + (t === 'ashmaw' ? 4 : 0), z = z0 - 9 - (t === 'ashmaw' ? 4 : 0); m.root.position.set(x, H(x, z), z); scene.add(m.root); figs.push({ m, label: D.MONSTERS[t].name, x, z, h: m.height }); j++; }
          for (const s of S.mobs) s.model.root.visible = false;
          for (const f of figs) { f.el = el('div', 'np figlabel', layer); f.el.textContent = f.label; }
        }
        for (const f of figs) { WD.animate(f.m, dt, false, false, S.t); f.m.root.rotation.y = 0.35; placeAt(f.el, f.x, H(f.x, f.z) + f.h + 0.4, f.z); }
        camera.position.set(-58, H(-60, 60) + 7.5, 80); camera.lookAt(-58, H(-60, 60) + 2.0, 54);
      },
    },
  };
  let figs = null, mmT = 0, frT = 0, hudT = 0;
  const hintMark = new T.Group(); { const c = new T.Mesh(WD.cone(1.2, 2.4, 4), new T.MeshBasicMaterial({ color: '#ffe14a' })); c.rotation.x = Math.PI; hintMark.add(c); hintMark.add(WD.glow('#ffe14a', 6, 0.7)); hintMark.visible = false; scene.add(hintMark); }
  function hostMobsIfAlone(dt) { /* the world waits while you make your character */ }
  function joyEl() {
    const b = $('joy'), k = $('joyk');
    if (!joy.active) { b.style.display = 'none'; return; }
    b.style.display = 'block'; b.style.left = joy.ox + 'px'; b.style.top = joy.oy + 'px';
    k.style.transform = `translate(${joy.x - joy.ox}px, ${joy.y - joy.oy}px)`;
  }

  // ---- Loop: fixed step, frame time clamped ---------------------------------------------------
  function step() { while (actions.length) actions.shift()(); scenes[S.scene].update(STEP); hit.clear(); }
  let last = clock.now(), acc = 0, lastDraw = clock.now();
  function tick() {
    const now = clock.now(); acc += Math.min(now - last, 0.25); last = now;
    while (acc >= STEP) { step(); acc -= STEP; }
    drawFrame();
  }
  function drawFrame() {
    const now = clock.now(), dt = Math.min(0.1, Math.max(0.001, now - lastDraw)); lastDraw = now;
    for (const a of world.animated) a(S.t);
    scenes[S.scene].draw(dt);
    renderer.render(scene, camera);
  }
  function frame() { tick(); requestAnimationFrame(frame); }
  function timer() { if (document.visibilityState === 'visible' && clock.now() - last > 0.1) tick(); }

  window.game = {
    get scene() { return S.scene; }, get state() { return S },
    press(code) { hit.add(code); }, hold(code, on) { on ? down.add(code) : down.delete(code); },
    get events() { return events; },
    step(n = 1, draw = true) { for (let i = 0; i < n; i++) step(); if (draw) drawFrame(); },
  };

  // ---- Start ----------------------------------------------------------------------------------
  $('cname').value = randName(pick.side);
  buildCreate();
  $('netstatus').textContent = 'Connecting...';
  const auto = params.get('autostart');
  Net.init().then(async mode => {
    $('netstatus').textContent = mode === 'link' ? (Net.status === 'up' ? `Online: everyone with this link shares one world${Net.world !== 'main' ? ` (world: ${Net.world})` : ''}` : 'Can\'t reach the online world right now: you\'ll play solo')
      : mode === 'online' ? 'Online: everyone on this page shares one world' : mode === 'mock' ? 'Test room (this browser only)' : 'Solo: publish and invite friends to play together';
    $('netstatus').className = 'net ' + (mode === 'link' ? (Net.status === 'up' ? 'online' : '') : mode);
    if (mode !== 'solo') Net.onPeers(() => {});
    const c = auto ? null : await Net.load();
    if (c) showSaved(c);
  });
  if (auto || params.get('scene') === 'play') {
    const side = params.get('side') === 'dark' ? 'dark' : 'good';
    const race = D.RACES[params.get('race')] ? params.get('race') : side === 'good' ? 'valoria' : 'gloomspire';
    const cls = D.CLASSES[params.get('cls')] ? params.get('cls') : 'warrior';
    const c = newChar(cleanName(auto || 'Tester'), D.RACES[race].side, race, cls);
    if (params.get('tp')) { const [x, z] = params.get('tp').split(',').map(Number); if (isFinite(x) && isFinite(z)) { c.x = x; c.z = z; } }
    if (params.get('level')) c.level = clamp(+params.get('level') | 0, 1, 10);
    enterWorld(c);
    if (params.get('fight') === '1') setInterval(() => { if (S.me && S.me.alive && !targetEnt()) autoTarget(); }, 700);
  }
  if (params.get('scene') === 'figures') { S.scene = 'figures'; $('create').classList.add('hidden'); }
  requestAnimationFrame(frame); setInterval(timer, 50);
})();
