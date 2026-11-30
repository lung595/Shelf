.pragma library

// Private mode's clock: 10 minutes during which DMS's clipboard history keeps nothing (the
// daemon pauses it with DMS's own "disabled" setting). Pure, so tests/private.test.js pins the
// timing; the daemon holds the deadline and the header shows the minutes left.

const span = 10 * 60 * 1000;

// The deadline of a private mode started at now (ms since the epoch)
function until(now) {
    return now + span;
}

// Whole minutes left, rounded up so the last minute shows "1 min"; 0 when off or over
function minutes(deadline, now) {
    return deadline > now ? Math.ceil((deadline - now) / 60000) : 0;
}

// Whether a private mode with this deadline has run out; 0 is off, never over
function over(deadline, now) {
    return deadline > 0 && now >= deadline;
}

