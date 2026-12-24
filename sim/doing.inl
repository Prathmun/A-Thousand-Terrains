// WHAT IS IT DOING? One answer for every kind of unit, read by the drawing and by the cards.
u8 doing(const Unit &a) const {
	const Colony &C = cs[a.col]; if (a.sleep) return DO_SLEEP;
	switch (a.k) {
		case U_ORC: switch (a.act) { case A_FIGHT: return DO_FIGHT; case A_CHOP: return DO_CHOP; case A_PICK: return DO_FETCH; case A_DELIVER: return DO_HOME; case A_BUILD: return DO_BUILD; case A_GLYPH: return DO_WRITE; case A_HUNT: return DO_HUNT; default: break; }
			return a.party ? DO_MARCH : a.plen > 1 && C.alarm > 0 ? DO_FIGHT : a.carry ? DO_HOME : DO_IDLE;
		case U_BANNER: return a.val ? DO_FIGHT : DO_MARCH;
		case U_BOAR: return a.party || a.hp < a.mhp ? DO_FIGHT : DO_IDLE;
		case U_RABBIT: return a.food > P.rabbit_hungry_s ? DO_SEARCH : DO_IDLE;
		case U_FISH: return a.food > P.fish_hungry_s ? DO_SEARCH : DO_IDLE;
		case U_CRAB: switch (a.act) { case A_FIGHT: return DO_FIGHT; case A_PICK: return DO_FETCH; case A_HUNT: return DO_HUNT; case A_CORAL: return DO_BUILD; case A_HOME: return DO_TEND; default: break; } return a.party ? DO_MARCH : DO_IDLE;
		case U_HULK: return a.val <= 0 ? DO_IDLE : wet(id(a.x, a.y)) ? DO_MARCH : DO_FLOOD;
		case U_DREAMER: return a.top > 0 ? DO_FIGHT : DO_DEEPEN;
		case U_HOLDER: return a.act == 1 ? (a.tgt >= 0 ? DO_FIGHT : DO_DANCE) : a.act == 2 ? DO_SMOOTH : a.act == 3 ? DO_HOME : DO_IDLE;
		case U_TENDER: return a.top > a.age ? DO_FIGHT : a.act == A_PLANT ? DO_GROW : a.act == A_SOW ? DO_TEND : DO_IDLE;
		case U_CAP: return C.alarm > 0 ? DO_FIGHT : DO_IDLE;
		default: return DO_IDLE;
	}
}
