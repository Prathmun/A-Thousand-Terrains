# Playtest notes

Collected while Prathmun played the ecology build. Quotes are Prathmun's words.
**Built in `playtest-1`: all eleven.** What each became is at the end.

## December 24, 2026

1. **Click on individual units.** "I need a way to get information on individual units the dreamers
   are just asking to be clicked on."
2. **Reefs should only block new Vessels in connected water.** "Yes, I agree it should only count
   connected water". Today `callVessels` in `sim/waters.inl` looks for a reef within 40 tiles in a
   straight line, even across land, so a reef in one lake can stop Vessels rising in another.
   This will likely mean more reefs, so rerun the long tests after changing it.
3. **Dreamers against Vessels.** "It seems like the dreamers are both very strong and spawn very
   readily. The vessels don't seem to have much of a chance." The eight 24-hour test worlds agree:
   about 10 wakings per hour of world time, one awake about half the time, and Vessels down to
   1-6% of the map over the last five hours in every world, after peaks of 10-59%.
4. **Vessels should be able to reach their apex.** "I want them to at least be able to reach their
   apex, but it's fine if it's rare."
5. **Dreamers as events.** "I agree dreamers should be an event, not a constant presence."
6. **Fish gathering.** "The fish all gathering in one spot looks unnatural." Likely cause: in
   `fish()` in `sim/waters.inl`, a hungry fish that senses no seaweed heads for the nearest deeper
   water, so they all run down the same slope and starve in the same pocket.
7. **The Vessel apex needs a fall.** On an empire folding its coral around a Dreamer: "That sounds
   interesting. There still needs to be a way for them to fall from their apex occasionally".
8. **How the Vessel apex falls (agreed).** "That apex fall works." The empire holds a Dreamer asleep
   inside unbroken coral; if the reef divides and the ring is cut, the Dreamer wakes inside it.
   Prathmun added: "Perhaps the capture folds require tending so a war elsewhere could precipitate
   them losing control."
9. **Rune light magic, for the next build.** First offered as an idea: "I guess runes meaning
   something might be something interesting to explore mechanically. Visually they could glow in
   different colors and combine based on light blending rules. The mechanics of the runes could be
   themed to their color." Then: "Okay, you've convinced me, the rune light magic is now a request
   for our next build lol". The sketch that won Prathmun over: red for war, green for growth, blue for
   water; overlapping light blends (red and green make yellow, red and blue magenta, green and blue
   cyan, all three white, rare and powerful, maybe the orcs' apex); a clan's colours come from what
   it has lived through; overlapping pages of two clans make a colour neither meant. The glow must
   look different from team colours.
10. **A visual language for actions.** "It's usually not obvious when and what action units are
    taking. There needs to be a consistent visual language for things that are done."
11. **Purple dots in the abyss mean nothing.** Prathmun asked what they were. They are shader decoration
    (`shaders/ground.gdshader`, depth over 4.6). Offered: make them show stillness, or remove them.
    Not answered yet.

## What each note became in `playtest-1`

1. Click any creature for a card (what it is doing, health, whose it is, Follow). Hover for a tooltip.
2. `callVessels` counts only reefs reachable through connected water within 40 steps.
3. Dreamers wake far less often, and tire. Vessels keep more ground early on. Coral with no deep
   water near it bleaches, so the two need each other.
4. A reef that closes a ring of coral around a Dreamer becomes a dreaming reef, the Vessel apex.
5. See 3. A waking now leaves a bed of new abyss behind.
6. Hungry fish that sense no seaweed search in directions of their own.
7. and 8. The ring needs tending. War, division or neglect opens it, and the Dreamer wakes inside, a size larger.
9. Letters glow red, green or blue from what the clan has lived through, and overlapping light adds.
   Each colour and blend does something. White lets a golden clan speak the whole Word, which costs it its page.
10. Deeds: one set of icons, motions and colours for every people (`T`).
11. The dots now show stillness: the longer nothing has stirred, the more there are. Claude's choice, not yet confirmed.

Not in the notes, added while testing: old forests open springs where hardly any deep water is left
near them. Without it the 24-hour worlds dried out.
