"""The voiceover for the landscape build video: (line id, what is spoken).

Spellings like "Chat G-P-T" and "M-M-O" are only there so the voice reads them letter by letter.
"""

LINES = [
    ("open", "This is Valoria, the starting city of Mythical Empires, a fantasy M-M-O I'm building with A.I."),
    ("was", "When we started, it looked like this. Every building, wall and barrel was a rough stand-in."),
    ("blockout", "Here's how it works. Claude builds the whole city first, as a blockout in Blender, "
                 "and wires it into the game engine, so it's playable from day one."),
    ("how_a", "Then we upgrade it, one piece at a time."),
    ("how_b", "Claude writes the prompt."),
    ("how_c", "I make the model in Meshy, or the texture in Chat G-P-T."),
    ("how_d", "Then Claude fits it back into the game, fixing the size, the direction it faces and the detail, "
              "and swaps it in everywhere it's used."),
    ("well", "We started small, with the well."),
    ("props", "Then the barrels, crates and lamp posts."),
    ("stall", "The market stalls."),
    ("street", "The streets got new cobblestones from Chat G-P-T,"),
    ("houses", "and the houses are three different Meshy designs, mixed all over town."),
    ("walls", "Next came the city walls and towers,"),
    ("gate", "the main gate, with fresh grass and dirt,"),
    ("trees", "and the woods outside the walls."),
    ("smithy_a", "The real test was a building you can walk into."),
    ("smithy_b", "Meshy only makes a solid shell, so Claude cuts it open and builds a room inside that fits it exactly."),
    ("walkin", "Then the furniture went in. The forge, the anvil, the bellows, the workbench and the weapon rack "
               "are all Meshy models. And you walk straight in off the street. No loading screen."),
    ("outro_a", "Next up, the tavern and the general store get the same treatment."),
    ("outro_b", "Then come the N-P-Cs, the quests and the combat."),
    ("outro_c", "Subscribe if you want to watch an M-M-O get built, one piece at a time."),
]

# What the captions file shows for each line (the plain spelling).
CAPTION = {
    "open": "This is Valoria, the starting city of Mythical Empires, a fantasy MMO I'm building with AI.",
    "how_c": "I make the model in Meshy, or the texture in ChatGPT.",
    "street": "The streets got new cobblestones from ChatGPT,",
    "outro_b": "Then come the NPCs, the quests and the combat.",
    "outro_c": "Subscribe if you want to watch an MMO get built, one piece at a time.",
}
