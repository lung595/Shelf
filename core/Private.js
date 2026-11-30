.pragma library

// Private mode's clock: the minutes set (10 unless told) during which DMS's clipboard history keeps nothing (the
// daemon pauses it with DMS's own "disabled" setting). Pure, so tests/private.test.js pins the
// timing; the daemon holds the deadline and the header shows the minutes left.

// The deadline of a private mode started at now (ms since the epoch), for so many minutes
function until(now, mins) {
    return now + (mins > 0 ? mins : 10) * 60000;
}

// Whole minutes left, rounded up so the last minute shows "1 min"; 0 when off or over
function minutes(deadline, now) {
    return deadline > now ? Math.ceil((deadline - now) / 60000) : 0;
}

// Whether a private mode with this deadline has run out; 0 is off, never over
function over(deadline, now) {
    return deadline > 0 && now >= deadline;
}

