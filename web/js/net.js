// PROTOTYPE - NOT FOR PRODUCTION
// Mythical Empires Online: who else is here, and where your character is kept.
// Four backends behind one face:
//   link:   a plain link anyone can open: Supabase Realtime broadcast on one channel per world
//           (js/online-config.js holds the project URL and its publishable key)
//   online: the published Claude page's room (presence + events) and db (saved character)
//   mock:   ?mock=1 — tabs or iframes of the same page talk through a BroadcastChannel,
//           so two players can be tried on one machine
//   solo:   nobody else; the character is kept in this browser
'use strict';
window.Net = (() => {
  const params = new URLSearchParams(location.search);
  const listeners = {};            // topic -> [fn]
  const peerFns = [];
  let mode = 'solo', room = null, db = null, uid = null, me = 'local', status = '';
  let sbChan = null, sbUp = false, sbLast = 0, sbTimer = 0, sbDirty = false, world = 'main';
  const PRES_HZ = 5;               // link mode: your position goes out at most this often
  const KEEPALIVE = 2000, GONE = 6000;
  let mockPeers = new Map(), mockPresence = {}, chan = null, mockLast = 0;
  const storeKey = 'meo.char.v1' + (params.get('slot') ? '.' + params.get('slot') : '');

  function fire(topic, msg) { for (const fn of (listeners[topic] || [])) { try { fn(msg); } catch (e) { console.error(e); } } }
  function firePeers() { const p = peers(); for (const fn of peerFns) { try { fn(p); } catch (e) { console.error(e); } } }

  // ---- mock room: BroadcastChannel between tabs of this page ----
  function startMock() {
    mode = 'mock';
    me = 'mk' + Math.random().toString(36).slice(2, 10);
    chan = new BroadcastChannel('meo-mock-v1');
    chan.onmessage = ev => {
      const m = ev.data; if (!m || m.peer === me) return;
      if (m.k === 'p') { mockPeers.set(m.peer, { presence: m.presence, seen: Date.now() }); firePeers(); }
      else if (m.k === 'e') fire(m.topic, { topic: m.topic, data: m.data, peer: m.peer, by: null, isMe: false, sameTab: false, kind: 'viewer', guest: false });
      else if (m.k === 'bye') { mockPeers.delete(m.peer); firePeers(); }
    };
    setInterval(() => { // keepalive and pruning
      chan.postMessage({ k: 'p', peer: me, presence: mockPresence });
      let gone = false; for (const [p, v] of mockPeers) if (Date.now() - v.seen > 2500) { mockPeers.delete(p); gone = true; }
      if (gone) firePeers();
    }, 400);
    addEventListener('pagehide', () => chan.postMessage({ k: 'bye', peer: me }));
  }

  // ---- what the game calls ----
  function sbSendPres(force) { // link mode: absolute state, throttled, with a keepalive
    if (!sbChan || !sbUp) return;
    const now = Date.now();
    if (!force && now - sbLast < 1000 / PRES_HZ) { if (!sbTimer) sbTimer = setTimeout(() => { sbTimer = 0; sbSendPres(true); }, 1000 / PRES_HZ - (now - sbLast)); return; }
    sbLast = now; sbDirty = false;
    sbChan.send({ type: 'broadcast', event: 'pres', payload: { p: me, d: mockPresence } }).catch(() => {});
  }
  function presence(patch) {
    if (mode === 'online') { room.presence(patch).catch(() => {}); return; }
    if (mode === 'link') {
      for (const k in patch) { if (patch[k] === null) delete mockPresence[k]; else mockPresence[k] = patch[k]; }
      sbDirty = true; sbSendPres(false); return;
    }
    if (mode === 'mock') {
      for (const k in patch) { if (patch[k] === null) delete mockPresence[k]; else mockPresence[k] = patch[k]; }
      const now = Date.now(); if (now - mockLast > 30) { mockLast = now; chan.postMessage({ k: 'p', peer: me, presence: mockPresence }); }
    }
  }
  function peers() { // everyone in the room, you included, as { peer, isMe, sameTab, presence }
    if (mode === 'online') return room.peers();
    const out = [{ peer: me, isMe: true, sameTab: true, presence: mockPresence }];
    if (mode === 'mock' || mode === 'link') for (const [p, v] of mockPeers) out.push({ peer: p, isMe: false, sameTab: false, presence: v.presence || {} });
    return out;
  }
  function emit(topic, data) {
    if (mode === 'online') return room.emit(topic, data).catch(() => {});
    if (mode === 'mock') chan.postMessage({ k: 'e', peer: me, topic, data });
    if (mode === 'link' && sbChan && sbUp) return sbChan.send({ type: 'broadcast', event: topic, payload: { p: me, d: data } }).catch(() => {});
    return Promise.resolve();
  }
  const hooked = new Set();
  function hook(topic) { // one room listener per topic, fanned out to the game's listeners
    if (mode !== 'online' || hooked.has(topic)) return;
    hooked.add(topic); room.on(topic, msg => fire(topic, msg), () => {});
  }
  function on(topic, fn) { (listeners[topic] = listeners[topic] || []).push(fn); hook(topic); }
  function onPeers(fn) { peerFns.push(fn); }
  function connected() { return mode === 'online' ? room.connected() : mode === 'link' ? sbUp : mode === 'mock'; }

  // ---- the saved character ----
  function localLoad() { try { return JSON.parse(localStorage.getItem(storeKey)); } catch (e) { return null; } }
  function localSave(c) { try { localStorage.setItem(storeKey, JSON.stringify(c)); } catch (e) { /* not kept */ } }
  let writing = false, queued = null;
  async function save(c) { // one write at a time to the db document; the latest wins
    localSave(c);
    if (!db || !uid) return;
    if (writing) { queued = c; return; }
    writing = true;
    try { await db.doc('data/users/' + uid + '/char').set(JSON.parse(JSON.stringify(c))); } catch (e) { /* kept locally */ }
    writing = false;
    if (queued) { const q = queued; queued = null; save(q); }
  }
  async function load() {
    if (db && uid) {
      try {
        const snap = await Promise.race([db.doc('data/users/' + uid + '/char').get(), new Promise((_, rej) => setTimeout(() => rej(new Error('slow')), 8000))]);
        if (snap.exists) return snap.data();
      } catch (e) { /* fall back */ }
    }
    return localLoad();
  }
  async function remove() {
    try { localStorage.removeItem(storeKey); } catch (e) { /* ignore */ }
    if (db && uid) { try { await db.doc('data/users/' + uid + '/char').delete(); } catch (e) { /* ignore */ } }
  }

  // ---- link mode: Supabase Realtime, one channel per world ----
  function startLink(cfg) {
    mode = 'link';
    me = 'p' + Math.random().toString(36).slice(2, 10);
    world = String(params.get('world') || cfg.world || 'main').toLowerCase().replace(/[^a-z0-9-]/g, '').slice(0, 24) || 'main';
    const sb = window.supabase.createClient(cfg.url, cfg.key, { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false }, realtime: { params: { eventsPerSecond: 20 } } });
    sbChan = sb.channel('meo-' + world, { config: { broadcast: { self: false, ack: false } } });
    sbChan.on('broadcast', { event: '*' }, msg => {
      const pl = msg && msg.payload || {}, peer = typeof pl.p === 'string' ? pl.p.slice(0, 16) : '';
      if (!peer || peer === me) return;
      if (msg.event === 'pres') { mockPeers.set(peer, { presence: pl.d && typeof pl.d === 'object' ? pl.d : {}, seen: Date.now() }); firePeers(); }
      else if (msg.event === 'bye') { mockPeers.delete(peer); firePeers(); }
      else { if (mockPeers.has(peer)) mockPeers.get(peer).seen = Date.now(); fire(msg.event, { topic: msg.event, data: pl.d, peer, by: null, isMe: false, sameTab: false, kind: 'viewer', guest: false }); }
    });
    return new Promise(resolve => {
      let settled = false; const done = ok => { if (!settled) { settled = true; status = ok ? 'up' : 'down'; resolve(); } };
      sbChan.subscribe(st => {
        if (st === 'SUBSCRIBED') { sbUp = true; status = 'up'; sbSendPres(true); done(true); }
        else if (st === 'CHANNEL_ERROR' || st === 'TIMED_OUT' || st === 'CLOSED') { sbUp = false; status = 'down'; done(false); }
      });
      setTimeout(() => done(false), 10000);
      setInterval(() => { // keepalive, and forget players who went quiet
        if (sbUp && (sbDirty || Date.now() - sbLast > KEEPALIVE)) sbSendPres(true);
        let gone = false; for (const [p, v] of mockPeers) if (Date.now() - v.seen > GONE) { mockPeers.delete(p); gone = true; }
        if (gone) firePeers();
      }, 1000);
      addEventListener('pagehide', () => { if (sbUp) sbChan.send({ type: 'broadcast', event: 'bye', payload: { p: me } }).catch(() => {}); });
    });
  }

  // ---- start: find the room and the db, or carry on solo ----
  async function init() {
    if (params.get('mock') === '1') { startMock(); return mode; }
    const cfg = window.MEO_ONLINE;
    if (cfg && cfg.url && cfg.key && window.supabase && typeof window.supabase.createClient === 'function') {
      try { await startLink(cfg); } catch (e) { status = 'down'; }
      return mode;
    }
    const C = window.claude;
    if (!C || typeof C.use !== 'function') return mode;
    try {
      const [r, d, u] = await Promise.all([C.use('room'), C.use('db'), C.use('user')]);
      if (d && u) { db = d; try { uid = await u.id(); } catch (e) { uid = null; } }
      if (r) {
        room = r; mode = 'online';
        const mine = () => { const p = room.peers().find(x => x.sameTab); if (p) me = p.peer; };
        mine(); room.onPeers(() => { mine(); firePeers(); }, () => {});
        for (const topic of Object.keys(listeners)) hook(topic);
      }
    } catch (e) { /* solo */ }
    return mode;
  }

  return {
    init, presence, peers, emit, on, onPeers, connected, save, load, remove,
    get mode() { return mode; }, get me() { return me; }, get canSave() { return !!(db && uid); },
    get status() { return status; }, get world() { return world; },
    // how much a backend wants sent: link mode is metered by Supabase, so monster updates are fewer and in one message
    get limits() { return mode === 'link' ? { snapHz: 2, split: false } : { snapHz: 0, split: true }; },
  };
})();
