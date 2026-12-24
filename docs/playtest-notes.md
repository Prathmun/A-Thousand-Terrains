# Playtest notes

Collected while Prathmun plays the ecology build. Nothing here is built until he says so.
Quotes are his words.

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
   Added by him: "Perhaps the capture folds require tending so a war elsewhere could precipitate
   them losing control."

## Ideas, not requests

- **Runes that mean something.** "No changes on the runes yet". "I guess runes meaning something
  might be something interesting to explore mechanically. Visually they could glow in different
  colors and combine based on light blending rules. The mechanics of the runes could be themed to
  their color. Just an idea."
