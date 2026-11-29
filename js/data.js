// PROTOTYPE - NOT FOR PRODUCTION
// Mythical Empires Online: the game's content as plain data. Races, classes, abilities,
// monsters, spawns and loot live here so the browser build and a later Unreal build share
// one source: tools/export-unreal.js writes each table below as a DataTable CSV.
// Tuning numbers (speeds, timers, curves) are in config.js; this file is the content.
'use strict';
window.GAME_DATA = (() => {
  const SIDES = {
    good: { name: 'The Good Realms', capital: 'Valoria', color: '#4a8fe0', spawn: [-166, 0], banner: '#2f6fd0' },
    dark: { name: 'The Dark Realms', capital: 'Gloomspire', color: '#a04ae6', spawn: [166, 0], banner: '#7a2fc0' },
  };

  // The ten Mythic Realms cities, each its own race with a ruler and one racial trait.
  // Trait fields multiply or add to the character's stats (see game.js stats()).
  const RACES = {
    valoria: { side: 'good', name: 'Valorian', people: 'humans', city: 'Valoria', ruler: 'King Aldric the Brave',
      trait: 'Valorian Resolve', text: '+10% experience', fx: { xp: 1.10 },
      look: { skin: '#e2b08a', hair: '#5a3a22', height: 1.0, build: 1.0, parts: ['hair', 'cape'] , cape: '#2f6fd0' } },
    thalindor: { side: 'good', name: 'Dwarf', people: 'dwarves', city: 'Thalindor', ruler: 'King Durin Stoneheart',
      trait: 'Stoneskin', text: 'Take 10% less damage', fx: { taken: 0.90 },
      look: { skin: '#d79c78', hair: '#b5652b', height: 0.76, build: 1.35, parts: ['beard', 'helm'] } },
    eldoria: { side: 'good', name: 'High Elf', people: 'high elves', city: 'Eldoria', ruler: 'High Lord Elenion',
      trait: 'Arcane Affinity', text: '+25% mana, rage and focus regen', fx: { regen: 1.25 },
      look: { skin: '#f1d2b8', hair: '#f3e39a', height: 1.1, build: 0.85, parts: ['ears', 'hair', 'circlet'] } },
    lorienvale: { side: 'good', name: 'Forest Elf', people: 'forest elves', city: 'Lorienvale', ruler: 'Lady Aria Greenleaf',
      trait: 'Swift as Wind', text: 'Move 10% faster', fx: { speed: 1.10 },
      look: { skin: '#d9b48f', hair: '#3b2a1a', height: 1.05, build: 0.9, parts: ['ears', 'hood'], hood: '#3f7a3a' } },
    frosthaven: { side: 'good', name: 'Northman', people: 'northmen', city: 'Frosthaven', ruler: 'Jarl Hrothgar Iceborn',
      trait: 'Frostborn Vigor', text: '+15% max health', fx: { hp: 1.15 },
      look: { skin: '#eac2a6', hair: '#e8d8b0', height: 1.14, build: 1.2, parts: ['beard', 'horns_helm', 'fur'] } },
    elaria: { side: 'good', name: 'Elarian', people: 'wizards of the sky city', city: 'Elaria', ruler: 'Archmage Thalor Skyward',
      trait: 'Skyward Mind', text: '+10% ability damage', fx: { ability: 1.10 },
      look: { skin: '#e8c2a0', hair: '#cfd6e6', height: 1.0, build: 0.95, parts: ['beard', 'wizard_hat'], hat: '#3550b0' } },
    grimgrove: { side: 'dark', name: 'Goblin', people: 'goblins', city: 'Grimgrove', ruler: 'King Grimlok the Cunning',
      trait: 'Greedy Fingers', text: '+30% gold from kills', fx: { gold: 1.30 },
      look: { skin: '#6fae3c', hair: '#2a2a1a', height: 0.7, build: 0.9, parts: ['big_ears', 'nose'] } },
    noxmarsh: { side: 'dark', name: 'Noxmarsh Witch', people: 'witches of the swamp', city: 'Noxmarsh', ruler: 'Mistress Morgana Nightshade',
      trait: 'Nightshade Blood', text: 'Each kill heals 6% of your health', fx: { killHeal: 0.06 },
      look: { skin: '#a8c49a', hair: '#1d1d2a', height: 0.98, build: 0.9, parts: ['hair', 'witch_hat'], hat: '#2b1f3a' } },
    drakefang: { side: 'dark', name: 'Drakefang', people: 'mercenaries of the dragon skull', city: 'Drakefang', ruler: 'Warlord Zarek Bloodscale',
      trait: 'Bloodscale', text: '+6% critical strike chance', fx: { crit: 0.06 },
      look: { skin: '#b5493a', hair: '#2a0d08', height: 1.1, build: 1.15, parts: ['crest', 'tail'] } },
    gloomspire: { side: 'dark', name: 'Gloomspire Sorcerer', people: 'dark sorcerers', city: 'Gloomspire', ruler: 'Lord Malakar Shadowbane',
      trait: 'Shadow Siphon', text: '6% of damage you deal heals you', fx: { leech: 0.06 },
      look: { skin: '#8f8fa0', hair: '#14101c', height: 1.04, build: 0.95, parts: ['horns', 'glow_eyes', 'hood'], hood: '#2a1838' } },
  };

  // Classes: base stats per level, the weapon they swing and their four abilities (the
  // fourth opens at level 5). Ability power is a multiple of the character's power, which
  // grows with level and the weapon (see game.js power()).
  const CLASSES = {
    warrior: { name: 'Warrior', color: '#c0392b', resource: 'rage', resMax: 100, resStart: 0,
      hp: 130, hpPerLevel: 24, power: 14, powerPerLevel: 3.0, armor: 6,
      auto: { range: 3.4, every: 2.2, coef: 1.0, kind: 'melee' },
      text: 'Plate-clad fighter. Builds rage by hitting and being hit.',
      abilities: ['heroic_strike', 'charge', 'whirlwind', 'last_stand'] },
    mage: { name: 'Mage', color: '#3d7be0', resource: 'mana', resMax: 120, resStart: 120,
      hp: 95, hpPerLevel: 16, power: 15, powerPerLevel: 3.3, armor: 1,
      auto: { range: 26, every: 2.0, coef: 0.7, kind: 'bolt' },
      text: 'Fire and frost from range. Keep your distance.',
      abilities: ['fireball', 'ice_lance', 'frost_nova', 'blink'] },
    ranger: { name: 'Ranger', color: '#3f9a4a', resource: 'focus', resMax: 100, resStart: 100,
      hp: 110, hpPerLevel: 19, power: 14.5, powerPerLevel: 3.1, armor: 3,
      auto: { range: 28, every: 2.4, coef: 0.85, kind: 'arrow' },
      text: 'A bow and quick feet. Shoots, then gets out of reach.',
      abilities: ['aimed_shot', 'quick_shot', 'disengage', 'volley'] },
  };

  // target: 'enemy' needs a hostile target in range; 'self' needs none; 'around' hits
  // everything near you; 'at_target' hits everything near your target.
  const ABILITIES = {
    heroic_strike: { name: 'Heroic Strike', cls: 'warrior', level: 1, target: 'enemy', range: 3.6, cost: 25, cd: 0, cast: 0, coef: 1.7, color: '#ffb04a', text: 'A heavy blow.' },
    charge: { name: 'Charge', cls: 'warrior', level: 1, target: 'enemy', range: 25, minRange: 5, cost: 0, cd: 12, cast: 0, coef: 0.6, gain: 25, stun: 1.5, color: '#ff7a3a', text: 'Rush to your target, stun it and gain rage.' },
    whirlwind: { name: 'Whirlwind', cls: 'warrior', level: 1, target: 'around', radius: 6, cost: 30, cd: 6, cast: 0, coef: 1.1, color: '#ffd27a', text: 'Hit every enemy around you.' },
    last_stand: { name: 'Last Stand', cls: 'warrior', level: 5, target: 'self', cost: 0, cd: 40, cast: 0, heal: 0.35, color: '#7dff9a', text: 'Heal 35% of your health.' },
    fireball: { name: 'Fireball', cls: 'mage', level: 1, target: 'enemy', range: 30, cost: 18, cd: 0, cast: 1.5, coef: 2.0, color: '#ff7a2a', text: 'A slow, heavy ball of fire. Stand still to cast.' },
    ice_lance: { name: 'Ice Lance', cls: 'mage', level: 1, target: 'enemy', range: 30, cost: 9, cd: 0, cast: 0, coef: 0.8, slow: 0.4, slowFor: 4, color: '#9fe6ff', text: 'Instant. Slows the target by 40%.' },
    frost_nova: { name: 'Frost Nova', cls: 'mage', level: 1, target: 'around', radius: 9, cost: 20, cd: 14, cast: 0, coef: 0.4, root: 4, color: '#bff4ff', text: 'Freeze enemies around you in place.' },
    blink: { name: 'Blink', cls: 'mage', level: 5, target: 'self', cost: 15, cd: 12, cast: 0, dash: 14, color: '#c9a2ff', text: 'Teleport forward.' },
    aimed_shot: { name: 'Aimed Shot', cls: 'ranger', level: 1, target: 'enemy', range: 32, cost: 35, cd: 0, cast: 1.2, coef: 2.0, color: '#ffe27a', text: 'A careful, heavy shot. Stand still to aim.' },
    quick_shot: { name: 'Quick Shot', cls: 'ranger', level: 1, target: 'enemy', range: 30, cost: 20, cd: 0, cast: 0, coef: 0.95, color: '#d6ff8a', text: 'Instant shot.' },
    disengage: { name: 'Disengage', cls: 'ranger', level: 1, target: 'self', cost: 0, cd: 12, cast: 0, dash: -12, color: '#8affd0', text: 'Leap backwards, out of reach.' },
    volley: { name: 'Volley', cls: 'ranger', level: 5, target: 'at_target', range: 32, radius: 7, cost: 45, cd: 10, cast: 0, coef: 1.3, color: '#ffd04a', text: 'Rain arrows on your target and everything near it.' },
  };

  // Monsters. hp and dmg multiply the level formula in config.js; aggro is how close you can
  // get before it attacks (0: only fights back).
  const MONSTERS = {
    wolf: { name: 'Grey Wolf', hp: 0.9, dmg: 0.85, speed: 6.2, every: 2.0, aggro: 7, ranged: 0, size: 1.0, color: '#8a8f96', xp: 1.0 },
    boar: { name: 'Thornback Boar', hp: 1.15, dmg: 1.0, speed: 5.5, every: 2.2, aggro: 0, ranged: 0, size: 1.0, color: '#7a5236', xp: 1.0 },
    lurker: { name: 'Bog Lurker', hp: 0.95, dmg: 0.9, speed: 4.8, every: 2.3, aggro: 11, ranged: 16, size: 1.0, color: '#4f7a4a', xp: 1.05 },
    golem: { name: 'Stone Golem', hp: 1.6, dmg: 1.3, speed: 3.8, every: 2.8, aggro: 8, ranged: 0, size: 1.25, color: '#7d7a72', xp: 1.15 },
    wyrmling: { name: 'Ember Wyrmling', hp: 1.15, dmg: 1.15, speed: 6.4, every: 2.1, aggro: 13, ranged: 0, size: 1.1, color: '#c2452b', xp: 1.1, breath: 3 },
    ashmaw: { name: 'Ashmaw the Elder Wyrm', hp: 16, dmg: 2.2, speed: 5.0, every: 2.4, aggro: 20, ranged: 0, size: 3.2, color: '#7a1e14', xp: 8, elite: true, sweep: 9 },
  };

  // Where monsters live: centre, radius, how many, level range. Capitals sit at x = -185 and
  // x = +185; levels rise toward the centre.
  const SPAWNS = [
    { id: 'valoria_wolves', zone: 'Valorian Fields', type: 'wolf', x: -128, z: 30, r: 26, n: 6, lv: [1, 2] },
    { id: 'valoria_boars', zone: 'Valorian Fields', type: 'boar', x: -118, z: -40, r: 22, n: 6, lv: [2, 3] },
    { id: 'gloom_wolves', zone: 'Gloomspire Wastes', type: 'wolf', x: 128, z: -30, r: 26, n: 6, lv: [1, 2] },
    { id: 'gloom_boars', zone: 'Gloomspire Wastes', type: 'boar', x: 118, z: 40, r: 22, n: 6, lv: [2, 3] },
    { id: 'fen_lurkers', zone: 'Noxmarsh Fen', type: 'lurker', x: 0, z: 88, r: 36, n: 9, lv: [4, 6] },
    { id: 'crag_golems', zone: 'The Shattered Crags', type: 'golem', x: 0, z: -88, r: 34, n: 8, lv: [6, 8] },
    { id: 'heart_wyrmlings', zone: 'The Ember Heart', type: 'wyrmling', x: 0, z: 0, r: 40, rMin: 16, n: 7, lv: [8, 10] },
    { id: 'ashmaw', zone: 'The Ember Heart', type: 'ashmaw', x: 0, z: 0, r: 0, n: 1, lv: [12, 12] },
  ];

  // Areas for the "you entered" banner and the map; checked in order, first match wins.
  const ZONES = [
    { name: 'Valoria', x: -185, z: 0, r: 34, lv: 'City' },
    { name: 'Gloomspire', x: 185, z: 0, r: 34, lv: 'City' },
    { name: 'The Ember Heart', x: 0, z: 0, r: 48, lv: '8-12' },
    { name: 'Noxmarsh Fen', x: 0, z: 88, r: 55, lv: '4-6' },
    { name: 'The Shattered Crags', x: 0, z: -88, r: 55, lv: '6-8' },
    { name: 'Valorian Fields', x: -110, z: 0, r: 90, lv: '1-3' },
    { name: 'Gloomspire Wastes', x: 110, z: 0, r: 90, lv: '1-3' },
  ];

  const RARITY = [
    { id: 'common', name: 'Common', color: '#e8e8e8', mult: 1.0, weight: 55 },
    { id: 'uncommon', name: 'Uncommon', color: '#1eff00', mult: 1.25, weight: 32 },
    { id: 'rare', name: 'Rare', color: '#3d9bff', mult: 1.55, weight: 11 },
    { id: 'epic', name: 'Epic', color: '#b463ff', mult: 1.95, weight: 2, minLevel: 5 },
  ];

  // Item names: material by item level band, base by class and slot, a suffix from the stat.
  const ITEMS = {
    materials: [[1, 'Worn'], [3, 'Oak'], [5, 'Iron'], [7, 'Runed'], [9, 'Dragonbone'], [12, 'Ashmaw']],
    bases: {
      warrior: { weapon: ['Sword', 'Axe', 'Mace'], armor: ['Mail', 'Breastplate'], trinket: ['Signet', 'Warband'] },
      mage: { weapon: ['Staff', 'Wand'], armor: ['Robe', 'Mantle'], trinket: ['Amulet', 'Focus Orb'] },
      ranger: { weapon: ['Bow', 'Longbow'], armor: ['Jerkin', 'Hunting Coat'], trinket: ['Charm', 'Talisman'] },
    },
    suffixes: { hp: 'of the Bear', crit: 'of the Hawk', regen: 'of the Owl' },
  };

  return { SIDES, RACES, CLASSES, ABILITIES, MONSTERS, SPAWNS, ZONES, RARITY, ITEMS };
})();
