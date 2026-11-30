// PROTOTYPE - NOT FOR PRODUCTION
// Mythical Empires Online: the world and everything in it, drawn with three.js from simple
// shapes. Each race and monster has its own outline; real .glb models can replace these
// later and the same files would load in Unreal.
'use strict';
window.World = (() => {
  const T = THREE;
  const MATS = {}, GEOS = {};
  function mat(color, emissive, opts) {
    const key = color + '|' + (emissive || '') + '|' + (opts ? JSON.stringify(opts) : '');
    if (!MATS[key]) {
      const o = Object.assign({ color: new T.Color(color) }, opts || {});
      if (emissive) { o.emissive = new T.Color(emissive); o.emissiveIntensity = 1; }
      MATS[key] = new T.MeshLambertMaterial(o);
    }
    return MATS[key];
  }
  function geo(key, make) { if (!GEOS[key]) GEOS[key] = make(); return GEOS[key]; }
  const box = (w, h, d) => geo(`b${w},${h},${d}`, () => new T.BoxGeometry(w, h, d));
  const cyl = (a, b, h, s = 8) => geo(`c${a},${b},${h},${s}`, () => new T.CylinderGeometry(a, b, h, s));
  const cone = (r, h, s = 8) => geo(`k${r},${h},${s}`, () => new T.ConeGeometry(r, h, s));
  const ball = (r, d = 1) => geo(`s${r},${d}`, () => new T.IcosahedronGeometry(r, d));
  const rock = r => geo(`r${r}`, () => new T.DodecahedronGeometry(r, 0));
  function mesh(g, m, x = 0, y = 0, z = 0, parent) {
    const o = new T.Mesh(g, m); o.position.set(x, y, z); if (parent) parent.add(o); return o;
  }
  const smooth = t => { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); };

  // ---- glow sprites and blob shadows ----
  function radialTexture(inner, outer) {
    const c = document.createElement('canvas'); c.width = c.height = 64;
    const g = c.getContext('2d'), gr = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    gr.addColorStop(0, inner); gr.addColorStop(1, outer); g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
    return new T.CanvasTexture(c);
  }
  const GLOW_TEX = radialTexture('rgba(255,255,255,1)', 'rgba(255,255,255,0)');
  const SHADOW_TEX = radialTexture('rgba(0,0,0,0.55)', 'rgba(0,0,0,0)');
  const glowMats = {};
  function glow(color, size, opacity = 0.9) {
    const key = color + opacity;
    if (!glowMats[key]) glowMats[key] = new T.SpriteMaterial({ map: GLOW_TEX, color: new T.Color(color), transparent: true, opacity, blending: T.AdditiveBlending, depthWrite: false, fog: false });
    const s = new T.Sprite(glowMats[key]); s.scale.set(size, size, 1); return s;
  }
  const shadowMat = new T.MeshBasicMaterial({ map: SHADOW_TEX, transparent: true, depthWrite: false });
  const shadowGeo = new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
  function shadow(size) { const m = new T.Mesh(shadowGeo, shadowMat); m.scale.set(size, 1, size); m.renderOrder = 1; return m; }

  // ---- the land ----
  function roadZ(x) { return Math.sin(x * 0.021) * 9; }
  function height(x, z) {
    let h = Math.sin(x * 0.045) * 1.2 + Math.cos(z * 0.05) * 1.0 + Math.sin((x + z) * 0.11) * 0.45 + Math.cos((x - z) * 0.07) * 0.7;
    const dc = Math.hypot(x, z + 88); if (dc < 62) h += (1 - dc / 62) * (3.5 + 2.6 * Math.sin(x * 0.31) * Math.cos(z * 0.27));
    const df = Math.hypot(x, z - 88); if (df < 60) h -= (1 - df / 60) * 2.4;
    const d0 = Math.hypot(x, z); if (d0 < 22) h -= (1 - d0 / 22) * 3.2; else if (d0 < 30) h += (1 - (d0 - 22) / 8) * 1.3;
    for (const cx of [-185, 185]) { const d = Math.hypot(x - cx, z); if (d < 52) h *= smooth(d / 52); }
    const dr = Math.abs(z - roadZ(x)); if (dr < 6 && Math.abs(x) > 32 && Math.abs(x) < 170) h = h * (0.35 + 0.65 * smooth(dr / 6));
    h += Math.max(0, Math.abs(x) - 208) * 0.9 + Math.max(0, Math.abs(z) - 128) * 0.9;
    return h;
  }
  function groundColor(x, z, h, rnd) {
    const df = Math.hypot(x, z - 88), dc = Math.hypot(x, z + 88), d0 = Math.hypot(x, z);
    let c;
    const dark = smooth((x - 20) / 60); // the Dark Realms' land turns ashen
    c = new T.Color('#4f7a34').lerp(new T.Color('#55503a'), dark);
    if (df < 56) c.lerp(new T.Color('#3f5a35'), smooth((56 - df) / 20));
    if (dc < 58) c.lerp(new T.Color('#8a8478'), smooth((58 - dc) / 18) * (0.6 + 0.4 * Math.min(1, h / 4)));
    if (d0 < 46) c.lerp(new T.Color('#4a3a33'), smooth((46 - d0) / 18));
    if (d0 < 13) c.lerp(new T.Color('#2a1a16'), 0.8);
    if (Math.abs(z - roadZ(x)) < 3.2 && Math.abs(x) > 32 && Math.abs(x) < 172) c.lerp(new T.Color('#b49c6c'), 0.85);
    const dv = Math.hypot(x + 185, z), dg = Math.hypot(x - 185, z);
    if (dv < 36) c.lerp(new T.Color('#a8a293'), smooth((36 - dv) / 4));
    if (dg < 36) c.lerp(new T.Color('#3a3640'), smooth((36 - dg) / 4));
    if (Math.abs(x) > 210 || Math.abs(z) > 130) c.lerp(new T.Color('#5d7d45'), 0.3);
    const v = 0.92 + rnd * 0.14; c.r *= v; c.g *= v; c.b *= v;
    return c;
  }

  function build(scene, rng, cheap) {
    const animated = [], groups = [];
    // sky dome
    const skyGeo = new T.SphereGeometry(420, 24, 12), cols = [], pos = skyGeo.attributes.position;
    for (let i = 0; i < pos.count; i++) {
      const y = pos.getY(i) / 420, c = new T.Color('#f6d7a8').lerp(new T.Color('#5d8fd8'), smooth((y + 0.05) / 0.6));
      cols.push(c.r, c.g, c.b);
    }
    skyGeo.setAttribute('color', new T.Float32BufferAttribute(cols, 3));
    scene.add(new T.Mesh(skyGeo, new T.MeshBasicMaterial({ vertexColors: true, side: T.BackSide, fog: false, depthWrite: false })));

    // terrain
    const SX = 480, SZ = 320, NX = cheap ? 96 : 150, NZ = cheap ? 64 : 100;
    const tg = new T.PlaneGeometry(SX, SZ, NX, NZ).rotateX(-Math.PI / 2).toNonIndexed();
    const tp = tg.attributes.position, tc = [];
    for (let i = 0; i < tp.count; i++) { const x = tp.getX(i), z = tp.getZ(i); tp.setY(i, height(x, z)); }
    for (let i = 0; i < tp.count; i += 3) { // one colour per face for the low-poly look
      const x = (tp.getX(i) + tp.getX(i + 1) + tp.getX(i + 2)) / 3, z = (tp.getZ(i) + tp.getZ(i + 1) + tp.getZ(i + 2)) / 3;
      const c = groundColor(x, z, (tp.getY(i) + tp.getY(i + 1) + tp.getY(i + 2)) / 3, rng());
      for (let k = 0; k < 3; k++) tc.push(c.r, c.g, c.b);
    }
    tg.setAttribute('color', new T.Float32BufferAttribute(tc, 3)); tg.computeVertexNormals();
    const terrain = new T.Mesh(tg, new T.MeshLambertMaterial({ vertexColors: true }));
    scene.add(terrain);

    // the fen's water and the Ember Heart's lava
    const water = mesh(new T.CircleGeometry(52, 40).rotateX(-Math.PI / 2), new T.MeshLambertMaterial({ color: '#3b5a4e', transparent: true, opacity: 0.82 }), 0, -1.15, 88, scene);
    animated.push(t => { water.position.y = -1.15 + Math.sin(t * 0.8) * 0.06; });
    const lava = mesh(new T.CircleGeometry(9, 24).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ color: '#ff5a1a' }), 0, height(0, 0) + 0.25, 0, scene);
    const lavaGlow = glow('#ff6a2a', 30, 0.55); lavaGlow.position.set(0, height(0, 0) + 3, 0); scene.add(lavaGlow);
    animated.push(t => { lava.material.color.setHSL(0.04 + 0.015 * Math.sin(t * 1.7), 1, 0.52 + 0.06 * Math.sin(t * 2.3)); lavaGlow.material.opacity = 0.45 + 0.15 * Math.sin(t * 2); });

    // trees and rocks, instanced
    const near = (x, z) => {
      if (Math.hypot(x + 185, z) < 56 || Math.hypot(x - 185, z) < 56 || Math.hypot(x, z) < 52) return true;
      if (Math.abs(z - roadZ(x)) < 8 && Math.abs(x) < 175) return true;
      for (const s of GAME_DATA.SPAWNS) if (Math.hypot(x - s.x, z - s.z) < s.r * 0.75 && s.r) return true;
      return Math.hypot(x, z - 88) < 46;
    };
    const trees = [];
    for (let i = 0; i < (cheap ? 260 : 480); i++) {
      const x = (rng() - 0.5) * 460, z = (rng() - 0.5) * 300;
      if (near(x, z) || Math.hypot(x, z + 88) < 50) continue;
      trees.push({ x, z, s: 0.8 + rng() * 0.7, kind: rng() < 0.55 ? 0 : 1, dark: x > 30 + rng() * 50, r: rng() });
    }
    const trunkM = new T.InstancedMesh(cyl(0.25, 0.38, 2.4, 6), mat('#6b4a2e'), trees.length);
    const pineM = new T.InstancedMesh(cone(1.7, 4.6, 7), mat('#ffffff'), trees.length);
    const roundM = new T.InstancedMesh(ball(2.0, 0), mat('#ffffff'), trees.length);
    const m4 = new T.Matrix4(), q = new T.Quaternion(), sc = new T.Vector3(), p3 = new T.Vector3(), up = new T.Vector3(0, 1, 0);
    let np = 0, nr = 0;
    trees.forEach((t, i) => {
      const y = height(t.x, t.z);
      q.setFromAxisAngle(up, t.r * 6); sc.set(t.s, t.s, t.s); p3.set(t.x, y + 1.2 * t.s, t.z);
      trunkM.setMatrixAt(i, m4.compose(p3, q, sc));
      const col = t.dark ? new T.Color().setHSL(0.78 + t.r * 0.06, 0.25, 0.22 + t.r * 0.08) : new T.Color().setHSL(0.26 + t.r * 0.08, 0.45, 0.26 + t.r * 0.1);
      if (t.kind === 0) { p3.set(t.x, y + 4.4 * t.s, t.z); pineM.setMatrixAt(np, m4.compose(p3, q, sc)); pineM.setColorAt(np++, col); }
      else { p3.set(t.x, y + 4.0 * t.s, t.z); roundM.setMatrixAt(nr, m4.compose(p3, q, sc)); roundM.setColorAt(nr++, col); }
    });
    pineM.count = np; roundM.count = nr;
    const props = [trunkM, pineM, roundM];
    [trunkM, pineM, roundM].forEach(m => { m.instanceMatrix.needsUpdate = true; if (m.instanceColor) m.instanceColor.needsUpdate = true; scene.add(m); });
    const rocks = [];
    for (let i = 0; i < (cheap ? 120 : 220); i++) {
      const inCrag = i < 140, a = rng() * Math.PI * 2, d = rng() * 58;
      const x = inCrag ? Math.cos(a) * d : (rng() - 0.5) * 440, z = inCrag ? -88 + Math.sin(a) * d * 0.8 : (rng() - 0.5) * 290;
      if (!inCrag && near(x, z)) continue;
      if (inCrag && Math.hypot(x, z + 88) < 12) continue;
      rocks.push({ x, z, s: inCrag ? 0.8 + rng() * 2.6 : 0.4 + rng() * 1.1, r: rng() });
    }
    const rockM = new T.InstancedMesh(rock(1), mat('#ffffff'), rocks.length);
    rocks.forEach((r, i) => {
      q.setFromAxisAngle(up, r.r * 6); sc.set(r.s, r.s * (0.6 + r.r * 0.8), r.s); p3.set(r.x, height(r.x, r.z) + r.s * 0.3, r.z);
      rockM.setMatrixAt(i, m4.compose(p3, q, sc)); rockM.setColorAt(i, new T.Color().setHSL(0.08, 0.06, 0.38 + r.r * 0.18));
    });
    rockM.instanceMatrix.needsUpdate = true; if (rockM.instanceColor) rockM.instanceColor.needsUpdate = true; scene.add(rockM); props.push(rockM);
    // reeds and dead trees in the fen
    for (let i = 0; i < 40; i++) {
      const a = rng() * Math.PI * 2, d = 30 + rng() * 22, x = Math.cos(a) * d, z = 88 + Math.sin(a) * d;
      const g = new T.Group(); g.position.set(x, height(x, z), z); g.rotation.y = rng() * 6;
      mesh(cyl(0.18, 0.3, 4, 5), mat('#3a3328'), 0, 2, 0, g);
      mesh(cyl(0.08, 0.12, 2, 4), mat('#3a3328'), 0.6, 3.2, 0, g).rotation.z = -0.9;
      scene.add(g);
    }

    groups.push(buildValoria(scene), buildGloomspire(scene, animated));
    return { terrain, animated, groups, props };
  }

  function addTo(g, o, x, y, z, ry) { o.position.set(x, y, z); if (ry) o.rotation.y = ry; g.add(o); return o; }
  function buildValoria(scene) {
    const g = new T.Group(), cx = -185, stone = mat('#d8d1c1'), stone2 = mat('#b3ab98'), roof = mat('#2f5fb0'), banner = mat('#2f6fd0'), gold = mat('#e6c35a');
    g.position.set(cx, 0, 0);
    for (let i = 0; i < 16; i++) { // the wall, open toward the fields (+x)
      const a = i / 16 * Math.PI * 2; if (Math.abs(Math.atan2(Math.sin(a), Math.cos(a))) < 0.32) continue;
      const w = addTo(g, new T.Mesh(box(12.6, 6, 1.6), stone2), Math.cos(a) * 32, 3, Math.sin(a) * 32, -a + Math.PI / 2);
      for (let k = -2; k <= 2; k++) addTo(w, new T.Mesh(box(1.2, 1, 1.7), stone2), k * 2.6, 3.4, 0);
    }
    for (let i = 0; i < 8; i++) { // towers
      const a = (i + 0.5) / 8 * Math.PI * 2 + (i === 0 || i === 7 ? 0 : 0);
      const tx = Math.cos(a) * 32, tz = Math.sin(a) * 32;
      addTo(g, new T.Mesh(cyl(2.6, 3, 10, 8), stone), tx, 5, tz);
      addTo(g, new T.Mesh(cone(3.3, 4.4, 8), roof), tx, 12.2, tz);
    }
    for (const s of [-1, 1]) { // the gate towers and banners
      addTo(g, new T.Mesh(cyl(2.8, 3.2, 13, 8), stone), 31.5, 6.5, s * 6.5);
      addTo(g, new T.Mesh(cone(3.5, 5, 8), roof), 31.5, 15.5, s * 6.5);
      addTo(g, new T.Mesh(box(0.2, 5, 2.4), banner), 34.4, 8, s * 6.5);
    }
    // the keep of King Aldric
    addTo(g, new T.Mesh(box(16, 12, 16), stone), -8, 6, 0);
    addTo(g, new T.Mesh(box(17, 1.2, 17), stone2), -8, 12.6, 0);
    for (const [x, z] of [[-16, -8], [-16, 8], [0, -8], [0, 8]]) {
      addTo(g, new T.Mesh(cyl(2.2, 2.4, 18, 8), stone), x, 9, z);
      addTo(g, new T.Mesh(cone(2.9, 6, 8), roof), x, 21, z);
    }
    addTo(g, new T.Mesh(box(0.3, 7, 4), banner), 0.3, 7, 0);
    addTo(g, new T.Mesh(box(0.35, 1.2, 1.2), gold), 0.5, 8.5, 0);
    for (let i = 0; i < 7; i++) { // houses
      const a = -1.1 + i * 0.37, d = 20 + (i % 2) * 3, x = Math.cos(a + Math.PI) * -d * 0.2 + Math.cos(a) * d, z = Math.sin(a) * d;
      if (x > 18) continue;
      const h = new T.Group(); addTo(g, h, x, 0, z, -a);
      addTo(h, new T.Mesh(box(6, 4, 5), stone), 0, 2, 0);
      const r = addTo(h, new T.Mesh(cyl(0.01, 4.4, 3, 4), roof), 0, 5.4, 0); r.rotation.y = Math.PI / 4; r.scale.set(1, 1, 0.85);
    }
    // the fountain where heroes rise
    addTo(g, new T.Mesh(cyl(4, 4.4, 0.9, 16), stone2), 19, 0.45, 0);
    addTo(g, new T.Mesh(cyl(3.4, 3.4, 0.2, 16), mat('#6fb6e8', '#2a5a80')), 19, 0.95, 0);
    addTo(g, new T.Mesh(cyl(0.5, 0.7, 3, 8), stone), 19, 2, 0);
    const gl = glow('#9fd4ff', 7, 0.6); addTo(g, gl, 19, 3.8, 0);
    scene.add(g); return { group: g, x: cx, z: 0, r: 60 };
  }
  function buildGloomspire(scene, animated) {
    const g = new T.Group(), cx = 185, obs = mat('#2b2731'), obs2 = mat('#3a3442'), purple = mat('#7a2fc0', '#4a1580'), spike = mat('#1c1a20');
    g.position.set(cx, 0, 0);
    for (let i = 0; i < 16; i++) {
      const a = i / 16 * Math.PI * 2, rel = Math.atan2(Math.sin(a - Math.PI), Math.cos(a - Math.PI)); if (Math.abs(rel) < 0.32) continue;
      const w = addTo(g, new T.Mesh(box(12.6, 7, 1.8), obs2), Math.cos(a) * 32, 3.5, Math.sin(a) * 32, -a + Math.PI / 2);
      for (let k = -2; k <= 2; k++) addTo(w, new T.Mesh(cone(0.7, 2.6, 4), spike), k * 2.6, 4.6, 0);
    }
    const fires = [];
    for (let i = 0; i < 8; i++) {
      const a = (i + 0.5) / 8 * Math.PI * 2, tx = Math.cos(a) * 32, tz = Math.sin(a) * 32;
      addTo(g, new T.Mesh(cyl(1.8, 3, 13, 6), obs), tx, 6.5, tz);
      addTo(g, new T.Mesh(cone(2.2, 7, 6), spike), tx, 16.5, tz);
    }
    for (const s of [-1, 1]) {
      addTo(g, new T.Mesh(cyl(2, 3.2, 15, 6), obs), -31.5, 7.5, s * 6.5);
      addTo(g, new T.Mesh(cone(2.4, 8, 6), spike), -31.5, 19, s * 6.5);
      const br = addTo(g, new T.Mesh(cyl(1.1, 0.6, 1.4, 6), obs2), -36, 1.2, s * 6.5);
      const fl = addTo(g, new T.Mesh(cone(0.8, 2.4, 6), mat('#b04aff', '#9b30ff')), -36, 3, s * 6.5);
      const gw = glow('#b04aff', 6, 0.8); addTo(g, gw, -36, 3.2, s * 6.5); fires.push([fl, gw]);
      addTo(g, new T.Mesh(box(0.2, 5, 2.4), purple), -34.4, 8, s * 6.5);
    }
    // the great spire of Lord Malakar
    addTo(g, new T.Mesh(cyl(7, 10, 8, 8), obs), 6, 4, 0);
    addTo(g, new T.Mesh(cyl(3.5, 6, 22, 8), obs2), 6, 19, 0);
    addTo(g, new T.Mesh(cone(3.6, 18, 8), spike), 6, 39, 0);
    for (const [x, z] of [[0, -9], [0, 9], [13, -7], [13, 7]]) { addTo(g, new T.Mesh(cyl(1.2, 2, 14, 6), obs), x, 7, z); addTo(g, new T.Mesh(cone(1.4, 7, 6), spike), x, 17.5, z); }
    const crystal = addTo(g, new T.Mesh(geo('oct3', () => new T.OctahedronGeometry(3, 0)), mat('#c070ff', '#8a2ae0')), 6, 52, 0);
    const cg = glow('#c070ff', 26, 0.7); addTo(g, cg, 6, 52, 0);
    for (let i = 0; i < 7; i++) {
      const a = -1.1 + i * 0.37, d = 20 + (i % 2) * 3, x = -Math.cos(a) * d, z = Math.sin(a) * d; if (x < -18) continue;
      const h = new T.Group(); addTo(g, h, x, 0, z, a);
      addTo(h, new T.Mesh(box(5, 4.5, 5), obs2), 0, 2.25, 0);
      addTo(h, new T.Mesh(cone(3.9, 4.5, 4), spike), 0, 6.7, 0).rotation.y = Math.PI / 4;
    }
    addTo(g, new T.Mesh(cyl(4, 4.4, 0.9, 6), obs2), -19, 0.45, 0);
    const pool = addTo(g, new T.Mesh(cyl(3.4, 3.4, 0.2, 6), mat('#7a2fc0', '#5a1aa0')), -19, 0.95, 0);
    const pg = glow('#b04aff', 9, 0.6); addTo(g, pg, -19, 2.5, 0); fires.push([pool, pg]);
    animated.push(t => {
      crystal.rotation.y = t * 0.6; crystal.position.y = 52 + Math.sin(t * 1.3) * 0.8; cg.material.opacity = 0.6 + 0.15 * Math.sin(t * 2.2);
      fires.forEach(([f, gw], i) => { f.scale.y = 1 + 0.18 * Math.sin(t * 9 + i); gw.material.opacity = 0.65 + 0.2 * Math.sin(t * 7 + i * 2); });
    });
    scene.add(g); return { group: g, x: cx, z: 0, r: 60 };
  }

  // ---- characters: one humanoid, shaped by race and dressed by class ----
  const SIDE_TRIM = { good: '#2f6fd0', dark: '#7a2fc0' };
  const RARITY_TINT = ['#9aa0a8', '#3fae2a', '#2f7fd8', '#9a4ae0'];
  function humanoid(raceId, clsId, gear) {
    const R = GAME_DATA.RACES[raceId], L = R.look, side = R.side, root = new T.Group(), body = new T.Group();
    root.add(body);
    const skin = mat(L.skin), hair = mat(L.hair), trim = mat(SIDE_TRIM[side]);
    const armorTint = RARITY_TINT[gear && gear.armor != null ? gear.armor : 0], wepTint = RARITY_TINT[gear && gear.weapon != null ? gear.weapon : 0];
    const torsoCol = clsId === 'warrior' ? mat('#8d939c') : clsId === 'mage' ? mat(side === 'good' ? '#4b4fb0' : '#4a2a6a') : mat('#7a5a3a');
    const pants = clsId === 'warrior' ? mat('#5a5f68') : clsId === 'mage' ? mat('#3a3250') : mat('#4a3a2a');
    const legL = new T.Group(), legR = new T.Group(), armL = new T.Group(), armR = new T.Group(), head = new T.Group();
    legL.position.set(-0.15, 0.95, 0); legR.position.set(0.15, 0.95, 0);
    for (const lg of [legL, legR]) { mesh(box(0.24, 0.9, 0.26), pants, 0, -0.45, 0, lg); mesh(box(0.27, 0.2, 0.36), mat('#3a2a1e'), 0, -0.86, 0.05, lg); body.add(lg); }
    mesh(box(0.62, 0.72, 0.36), torsoCol, 0, 1.31, 0, body);
    mesh(box(0.64, 0.14, 0.38), trim, 0, 1.0, 0, body); // belt in the side's colour
    mesh(box(0.3, 0.5, 0.05), trim, 0, 1.35, 0.19, body); // tabard
    if (clsId === 'mage') { const sk = mesh(cyl(0.34, 0.46, 0.75, 8), torsoCol, 0, 0.62, 0, body); sk.scale.z = 0.8; }
    armL.position.set(-0.4, 1.62, 0); armR.position.set(0.4, 1.62, 0);
    for (const ar of [armL, armR]) {
      mesh(box(0.17, 0.62, 0.19), torsoCol, 0, -0.3, 0, ar); mesh(box(0.15, 0.14, 0.17), skin, 0, -0.66, 0, ar);
      mesh(box(0.3, 0.16, 0.34), mat(armorTint), 0, 0.02, 0, ar); // shoulder pad, coloured by armour rarity
      body.add(ar);
    }
    head.position.set(0, 1.84, 0); body.add(head);
    mesh(ball(0.22, 1), skin, 0, 0, 0, head);
    const eye = mat('#1a1a22'); mesh(box(0.05, 0.05, 0.02), eye, -0.08, 0.03, 0.21, head); mesh(box(0.05, 0.05, 0.02), eye, 0.08, 0.03, 0.21, head);
    // race features
    const P = L.parts || [];
    if (P.includes('hair')) mesh(box(0.42, 0.14, 0.44), hair, 0, 0.16, -0.02, head);
    if (P.includes('beard')) { const b = mesh(cone(0.2, 0.42, 6), hair, 0, -0.26, 0.09, head); b.rotation.x = Math.PI; }
    if (P.includes('helm')) { mesh(geo('helm', () => new T.SphereGeometry(0.25, 8, 6, 0, Math.PI * 2, 0, Math.PI / 2)), mat('#9aa3ad'), 0, 0.03, 0, head); }
    if (P.includes('ears')) for (const s of [-1, 1]) { const e = mesh(cone(0.06, 0.34, 4), skin, s * 0.26, 0.05, -0.02, head); e.rotation.z = -s * 1.25; }
    if (P.includes('big_ears')) for (const s of [-1, 1]) { const e = mesh(cone(0.11, 0.44, 4), skin, s * 0.3, 0.04, 0, head); e.rotation.z = -s * 1.4; e.scale.z = 0.4; }
    if (P.includes('nose')) { const n = mesh(cone(0.06, 0.24, 5), skin, 0, -0.02, 0.27, head); n.rotation.x = Math.PI / 2; }
    if (P.includes('circlet')) { const c = mesh(geo('torus', () => new T.TorusGeometry(0.23, 0.025, 4, 16)), mat('#f0cf5a', '#5a4a10'), 0, 0.1, 0, head); c.rotation.x = Math.PI / 2; }
    if (P.includes('hood')) { mesh(cone(0.32, 0.55, 8), mat(L.hood || '#3a3a3a'), 0, 0.14, -0.04, head); }
    if (P.includes('horns_helm')) { mesh(geo('helm', () => new T.SphereGeometry(0.25, 8, 6, 0, Math.PI * 2, 0, Math.PI / 2)), mat('#8a8f96'), 0, 0.03, 0, head); for (const s of [-1, 1]) { const h = mesh(cone(0.07, 0.4, 5), mat('#efe6cf'), s * 0.3, 0.18, 0, head); h.rotation.z = -s * 0.9; } }
    if (P.includes('fur')) { const f = mesh(geo('fur', () => new T.TorusGeometry(0.34, 0.11, 5, 10)), mat('#d8cdb8'), 0, 1.66, 0, body); f.rotation.x = Math.PI / 2; }
    if (P.includes('wizard_hat') || P.includes('witch_hat')) {
      const hc = mat(L.hat || '#33334a');
      mesh(cyl(0.38, 0.38, 0.04, 12), hc, 0, 0.14, 0, head);
      const tip = mesh(cone(0.22, 0.62, 8), hc, 0, 0.46, 0, head);
      if (P.includes('witch_hat')) { tip.rotation.z = 0.35; tip.position.x = 0.07; }
    }
    if (P.includes('crest')) for (let i = 0; i < 4; i++) { const c = mesh(cone(0.05, 0.22, 4), mat('#e9c27a'), 0, 0.2 - i * 0.02, 0.1 - i * 0.1, head); c.rotation.x = -0.5 - i * 0.2; }
    if (P.includes('tail')) { const t = mesh(cone(0.1, 0.7, 5), skin, 0, 0.92, -0.32, body); t.rotation.x = -2.2; }
    if (P.includes('horns')) for (const s of [-1, 1]) { const h = mesh(cone(0.06, 0.38, 5), mat('#2a2420'), s * 0.17, 0.24, -0.05, head); h.rotation.z = -s * 0.5; h.rotation.x = -0.5; }
    if (P.includes('glow_eyes')) for (const s of [-1, 1]) mesh(box(0.07, 0.04, 0.03), mat('#d070ff', '#b040ff'), s * 0.08, 0.03, 0.215, head);
    if (P.includes('cape')) { const c = mesh(box(0.56, 1.2, 0.04), mat(L.cape || '#2f6fd0'), 0, 1.05, -0.22, body); c.rotation.x = 0.08; }
    // the weapon, coloured by its rarity; rare and epic weapons glow
    const wg = new T.Group(); armR.add(wg); wg.position.set(0, -0.68, 0.05);
    const wm = mat(wepTint, gear && gear.weapon >= 2 ? wepTint : null);
    if (clsId === 'warrior') { mesh(box(0.07, 0.95, 0.16), wm, 0, -0.1, 0.42, wg).rotation.x = Math.PI / 2; mesh(box(0.08, 0.06, 0.34), mat('#6b5a3a'), 0, 0, 0, wg); }
    else if (clsId === 'mage') { mesh(cyl(0.035, 0.045, 1.7, 5), mat('#6b4a2e'), 0, 0.3, 0, wg); mesh(ball(0.11, 0), wm, 0, 1.18, 0, wg); }
    else { const bow = new T.Group(); armL.add(bow); bow.position.set(0, -0.66, 0.08); mesh(geo('bow', () => new T.TorusGeometry(0.55, 0.03, 4, 12, Math.PI)), wm, 0, 0, 0, bow).rotation.z = -Math.PI / 2; mesh(box(0.01, 1.1, 0.01), mat('#e8e8e8'), -0.02, 0, 0, bow); }
    if (gear && gear.weapon >= 2) { const gw = glow(RARITY_TINT[gear.weapon], 0.9, 0.7); gw.position.set(0, 0.2, 0.3); wg.add(gw); }
    const s = L.height, b = L.build;
    root.scale.set(s * Math.sqrt(b), s, s * Math.sqrt(b));
    const sh = shadow(1.4); root.add(sh); sh.position.y = 0.04;
    return { root, body, legL, legR, armL, armR, head, kind: 'humanoid', atk: 0, cast: 0, walk: 0, height: 2.2 * s };
  }

  // ---- monsters ----
  function quadLegs(body, mt, w, l, len, thick) {
    const legs = [];
    for (const [x, z] of [[-w, l], [w, l], [-w, -l], [w, -l]]) { const g = new T.Group(); g.position.set(x, len, z); mesh(box(thick, len, thick), mt, 0, -len / 2, 0, g); body.add(g); legs.push(g); }
    return legs;
  }
  function monster(type) {
    const M = GAME_DATA.MONSTERS[type], root = new T.Group(), body = new T.Group(); root.add(body);
    const out = { root, body, legs: [], kind: type, atk: 0, walk: 0, height: 1.6 };
    if (type === 'wolf') {
      const fur = mat('#858a91'), dark = mat('#5a5e64');
      mesh(box(0.5, 0.48, 1.25), fur, 0, 0.78, 0, body);
      const hd = new T.Group(); hd.position.set(0, 1.0, 0.7); body.add(hd); out.head = hd;
      mesh(box(0.38, 0.34, 0.4), fur, 0, 0, 0.1, hd); mesh(box(0.22, 0.18, 0.3), dark, 0, -0.06, 0.42, hd);
      for (const s of [-1, 1]) mesh(cone(0.07, 0.22, 4), dark, s * 0.13, 0.24, 0.02, hd);
      for (const s of [-1, 1]) mesh(box(0.05, 0.05, 0.02), mat('#ffcf5a', '#aa6a10'), s * 0.1, 0.06, 0.31, hd);
      const tail = mesh(cone(0.1, 0.6, 5), fur, 0, 0.95, -0.82, body); tail.rotation.x = -2.1;
      out.legs = quadLegs(body, dark, 0.17, 0.42, 0.58, 0.13); out.height = 1.5;
    } else if (type === 'boar') {
      const hide = mat('#7a5236'), dark = mat('#4a3020');
      const b = mesh(ball(0.62, 1), hide, 0, 0.78, 0, body); b.scale.set(0.95, 0.85, 1.35);
      const hd = new T.Group(); hd.position.set(0, 0.8, 0.82); body.add(hd); out.head = hd;
      mesh(box(0.44, 0.4, 0.42), hide, 0, 0, 0, hd); mesh(box(0.26, 0.2, 0.18), mat('#b08070'), 0, -0.06, 0.26, hd);
      for (const s of [-1, 1]) { const t = mesh(cone(0.05, 0.3, 4), mat('#f0ead8'), s * 0.17, -0.08, 0.25, hd); t.rotation.x = -0.9; t.rotation.z = s * 0.3; }
      for (let i = 0; i < 5; i++) mesh(cone(0.06, 0.32, 4), dark, 0, 1.28 - Math.abs(i - 2) * 0.03, 0.45 - i * 0.22, body);
      out.legs = quadLegs(body, dark, 0.26, 0.42, 0.45, 0.15); out.height = 1.5;
    } else if (type === 'lurker') {
      const sk = mat('#4f7a4a'), belly = mat('#a8b878');
      const b = mesh(ball(0.75, 1), sk, 0, 0.62, 0, body); b.scale.set(1.0, 0.62, 1.1);
      mesh(box(0.9, 0.12, 0.7), belly, 0, 0.3, 0.15, body);
      for (const s of [-1, 1]) { mesh(ball(0.16, 0), sk, s * 0.32, 1.0, 0.45, body); mesh(ball(0.08, 0), mat('#f6ff6a', '#c0d020'), s * 0.32, 1.05, 0.56, body); }
      for (let i = 0; i < 6; i++) { const c = mesh(cone(0.07, 0.4, 4), mat('#2f4a2c'), (i % 2 ? 0.2 : -0.2), 1.02, 0.2 - i * 0.14, body); c.rotation.x = -0.6; }
      out.legs = quadLegs(body, sk, 0.48, 0.38, 0.4, 0.16); out.height = 1.4;
    } else if (type === 'golem') {
      const st = mat('#7d7a72'), rune = mat('#7ff0ff', '#3fd0ff');
      const t = mesh(rock(0.85), st, 0, 1.75, 0, body); t.scale.set(1.15, 1.05, 0.9);
      const hd = mesh(rock(0.42), st, 0, 2.75, 0.12, body); out.head = hd;
      mesh(box(0.3, 0.08, 0.05), rune, 0, 2.78, 0.5, body); mesh(box(0.1, 0.45, 0.05), rune, 0.2, 1.8, 0.78, body); mesh(box(0.35, 0.08, 0.05), rune, -0.15, 1.55, 0.78, body);
      out.armL = new T.Group(); out.armR = new T.Group();
      for (const [a, s] of [[out.armL, -1], [out.armR, 1]]) { a.position.set(s * 1.05, 2.2, 0); mesh(rock(0.42), st, 0, -0.5, 0, a); mesh(rock(0.5), st, 0, -1.15, 0.1, a); body.add(a); }
      out.legs = [new T.Group(), new T.Group()];
      out.legs.forEach((g, i) => { g.position.set(i ? 0.45 : -0.45, 1.0, 0); mesh(rock(0.45), st, 0, -0.55, 0, g); body.add(g); });
      out.height = 3.2;
    } else if (type === 'wyrmling' || type === 'ashmaw') {
      const boss = type === 'ashmaw';
      const sc = mat(boss ? '#5a1a12' : '#c2452b'), belly = mat(boss ? '#c9732a' : '#f0a050'), horn = mat('#e9dcc0');
      const b = mesh(box(0.7, 0.62, 1.5), sc, 0, 0.9, 0, body);
      mesh(box(0.5, 0.1, 1.2), belly, 0, 0.58, 0.05, body);
      const neck = mesh(box(0.34, 0.34, 0.6), sc, 0, 1.25, 0.9, body); neck.rotation.x = -0.6;
      const hd = new T.Group(); hd.position.set(0, 1.55, 1.25); body.add(hd); out.head = hd;
      mesh(box(0.42, 0.34, 0.6), sc, 0, 0, 0.1, hd); mesh(box(0.3, 0.14, 0.32), sc, 0, -0.12, 0.5, hd);
      for (const s of [-1, 1]) { const h = mesh(cone(0.06, 0.4, 5), horn, s * 0.16, 0.25, -0.12, hd); h.rotation.x = -1.0; mesh(box(0.06, 0.05, 0.02), mat('#ffe07a', '#ffb020'), s * 0.13, 0.06, 0.4, hd); }
      for (let i = 0; i < 6; i++) mesh(cone(0.07, 0.28, 4), horn, 0, 1.25 - i * 0.02, 0.5 - i * 0.24, body);
      let tz = -0.75; const tail = [];
      for (let i = 0; i < 4; i++) { const s = 0.28 - i * 0.05; const t = mesh(box(s, s, 0.45), sc, 0, 0.9 - i * 0.08, tz, body); tz -= 0.42; tail.push(t); }
      out.tail = tail;
      out.wings = [];
      for (const s of [-1, 1]) {
        const wg = new T.Group(); wg.position.set(s * 0.32, 1.2, 0.2); body.add(wg);
        const shape = new T.BufferGeometry(); shape.setAttribute('position', new T.Float32BufferAttribute([0, 0, 0.35, s * 1.6, 0.3, -0.2, 0, 0, -0.6, s * 1.6, 0.3, -0.2, s * 1.1, -0.1, -0.9, 0, 0, -0.6], 3)); shape.computeVertexNormals();
        mesh(shape, new T.MeshLambertMaterial({ color: boss ? '#3a0e0a' : '#8a2a1a', side: T.DoubleSide }), 0, 0, 0, wg);
        out.wings.push(wg);
      }
      out.legs = quadLegs(body, sc, 0.3, 0.45, 0.6, 0.16);
      if (boss) { const cg = glow('#ff7a2a', 3.2, 0.8); cg.position.set(0, 0.9, 0.6); body.add(cg); out.height = 2.2; }
      else out.height = 2.0;
    }
    root.scale.setScalar(M.size);
    out.height *= M.size;
    const sh = shadow(type === 'ashmaw' ? 2.6 : 1.6); root.add(sh); sh.position.y = 0.04;
    return out;
  }

  // ---- animation: walking, attacking, casting, dying ----
  function animate(m, dt, moving, dead, t) {
    const target = dead ? -Math.PI / 2 : 0, k = Math.min(1, dt * 6);
    if (m.kind === 'humanoid') m.body.rotation.x += (target - m.body.rotation.x) * k; // people fall on their back
    else m.body.rotation.z += (target - m.body.rotation.z) * k;                      // beasts roll on their side
    if (dead) { m.body.position.y = m.kind === 'humanoid' ? 0.25 : 0.1; return; }
    m.body.position.y = 0;
    m.walk += dt * (moving ? 9 : 0);
    const sw = moving ? Math.sin(m.walk) : 0;
    m.atk = Math.max(0, m.atk - dt * 3); m.cast = Math.max(0, (m.cast || 0) - dt * 2);
    if (m.kind === 'humanoid') {
      m.legL.rotation.x = sw * 0.65; m.legR.rotation.x = -sw * 0.65;
      const swing = m.atk > 0 ? Math.sin((1 - m.atk) * Math.PI) : 0;
      m.armL.rotation.x = -sw * 0.5 - (m.cast > 0 ? 1.3 : 0);
      m.armR.rotation.x = sw * 0.5 - swing * 2.2 - (m.cast > 0 ? 1.3 : 0);
      m.body.position.y = moving ? Math.abs(Math.sin(m.walk)) * 0.06 : Math.sin(t * 2) * 0.015;
    } else {
      m.legs.forEach((l, i) => { l.rotation.x = (i % 2 === (i < 2 ? 0 : 1) ? sw : -sw) * 0.6; });
      const lunge = m.atk > 0 ? Math.sin((1 - m.atk) * Math.PI) : 0;
      m.body.position.z = lunge * 0.35;
      if (m.head) m.head.rotation.x = -lunge * 0.4;
      if (m.armR) { m.armR.rotation.x = -lunge * 1.6 + sw * 0.3; m.armL.rotation.x = -sw * 0.3; }
      if (m.wings) m.wings.forEach((w, i) => { w.rotation.z = (i ? -1 : 1) * (0.25 + Math.sin(t * (moving ? 9 : 3)) * 0.35); });
      if (m.tail) m.tail.forEach((s, i) => { s.position.x = Math.sin(t * 3 + i * 0.7) * 0.08 * (i + 1); });
      m.body.position.y = Math.sin(t * 2.5) * 0.02;
    }
  }

  return { build, height, roadZ, humanoid, monster, animate, glow, mat, mesh, box, cone, ball, cyl, shadow };
})();
