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
