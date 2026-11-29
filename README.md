# Mythical Empires Online

A small 3D MMO in the Mythic Realms world, playable in a phone or computer browser.
Open the link, make a character, and everyone with the same link shares one world.

Play: https://furiouzzwill.github.io/mythicalempires/
Private world for a group: add `?world=yourname` to the link.

Live multiplayer runs on Supabase Realtime (broadcast only, no tables); the project URL and its
publishable key are in `js/online-config.js`. Characters save in each player's browser.
This branch is the playable build; it was made with Claude Code Game Studios' prototype flow.
