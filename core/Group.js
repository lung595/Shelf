// The layout of a connected button group (ui/ActionGroup.qml), the buttons of the Island's
// cards: its members share the whole width, so the group ends where the card's text does.
// Pure, so tests/group.test.js covers it.
.pragma library

// The width of each member in `room` pixels, `gap` between two of them.
// naturals: what each takes with its content and padding; fixed[i]: an icon-only member keeps
// that width. The others get equal parts when the widest fits its part ("equal"); else what is
// left goes to the narrowest first, raised until they level with the next, so the short labels
// still come out as wide as each other beside a long one ("weighted"); with less room than they
// need they shrink in proportion and their labels are cut ("cut"). Whole pixels that always add
// up to `room`: the rest of the division goes to the first member that may grow, or to the
// widest where the others were levelled (they stay equal).
function plan(naturals, fixed, room, gap) {
    const n = naturals.length;
    if (n === 0)
        return { "widths": [], "mode": "equal" };
    const open = naturals.map((w, i) => !fixed[i]);
    const free = naturals.filter((w, i) => open[i]);
    const left = Math.max(0, room - gap * (n - 1) - naturals.reduce((sum, w, i) => sum + (open[i] ? 0 : w), 0));
    const need = free.reduce((sum, w) => sum + w, 0);
    const part = free.length > 0 ? left / free.length : 0;
    const mode = free.every(w => w <= part) ? "equal" : need <= left ? "weighted" : "cut";
    // The level the narrowest are raised to: the k narrowest share what the others leave
    const sorted = free.slice().sort((a, b) => a - b);
    let level = 0;
    for (let k = 1, above = need; k <= sorted.length && mode === "weighted"; k++) {
        above -= sorted[k - 1];
        level = (left - above) / k;
        if (k === sorted.length || level <= sorted[k])
            break;
    }
    const widths = naturals.map((w, i) => !open[i] ? w : Math.floor(mode === "equal" ? part : mode === "weighted" ? Math.max(w, level) : w * left / need));
    // Only icons: the first takes what is left, the group still ends at the edge
    const first = free.length === 0 ? 0 : mode === "weighted" ? naturals.findIndex((w, i) => open[i] && w === sorted[sorted.length - 1]) : open.indexOf(true);
    // (never under nothing: a room smaller than the gaps alone holds no group anyway)
    widths[first] = Math.max(0, widths[first] + room - gap * (n - 1) - widths.reduce((sum, w) => sum + w, 0));
    return { "widths": widths, "mode": mode };
}

// The same widths with member `pressed` wider by `grow`, taken from its neighbours: half each,
// all of it from the only one at an end. A neighbour never goes under `floor`, and the sum
// stays the same. -1 (or a member alone): as they were.
function pressedWidths(widths, pressed, grow, floor) {
    const out = widths.slice();
    const beside = [pressed - 1, pressed + 1].filter(i => i >= 0 && i < widths.length);
    if (pressed < 0 || pressed >= widths.length || beside.length === 0)
        return out;
    for (const i of beside) {
        const give = Math.max(0, Math.min(Math.round(grow / beside.length), out[i] - floor));
        out[i] -= give;
        out[pressed] += give;
    }
    return out;
}

// Where each member starts
function starts(widths, gap) {
    let x = 0;
    return widths.map(w => {
        const at = x;
        x += w + gap;
        return at;
    });
}

// The width the card asks its sheet for: equal parts wide enough for the widest label, `most`
// at most (the card grows that far before it gives up on equal parts), and never less than
// what the members need side by side
function want(naturals, fixed, gap, most) {
    const n = naturals.length;
    const free = naturals.filter((w, i) => !fixed[i]);
    const rest = naturals.reduce((sum, w, i) => sum + (fixed[i] ? w : 0), 0) + gap * Math.max(0, n - 1);
    const equal = rest + free.length * Math.max(0, ...free);
    return Math.max(rest + free.reduce((sum, w) => sum + w, 0), Math.min(equal, most));
}
