.pragma library

// The lyrics model of the music card (ui/peek/AudioLyrics.qml): items from timed lines, word
// cues estimated for lines timed as a whole, row layout and the word-by-word fill's edge.
//
// Copied unchanged, below this header, from the pureLyricsPlus plugin (lyrics/LyricsModel.js),
// itself a fork of DankMaterialShell's Modules/DDash/Media/LyricsModel.js. Both are MIT:
//   Copyright (c) 2026 lung595            (docs/licenses/pureLyricsPlus-LICENSE)
//   Copyright (c) 2025 Avenge Media LLC   (docs/licenses/DMS-LICENSE)
// The romaji, duet and singer functions stay in the file though Shelf calls none of them: a
// whole copy is easier to keep in step with its source than a cut one.

// A gap longer than breakGap seconds before a line, also before the first one, is an instrumental break.
function buildItems(lines, breakGap) {
    const items = [];
    let previousEnd = 0;
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        if (line.t - previousEnd > breakGap)
            items.push({
                kind: "break",
                line: i,
                t: previousEnd,
                e: line.t,
                move: line.move
            });
        items.push({
            kind: "line",
            line: i,
            t: line.t,
            e: line.e,
            move: line.move,
            group: line
        });
        if (Number.isFinite(line.e))
            previousEnd = Math.max(previousEnd, line.e);
    }
    return items;
}

// Lines synced per line only get word cues estimated from word length, spread over the time the
// line is sung, so they still fill word by word. Marked estimated so the clock runs while sung.
function estimateWords(lines) {
    return lines.map(line => {
        if (!line.parts || line.parts.every(part => part.w.length > 0))
            return line;
        return Object.assign({}, line, {
            parts: line.parts.map(part => part.w.length > 0 ? part : Object.assign({}, part, {
                w: estimateCues(part),
                estimated: true
            }))
        });
    });
}

function estimateCues(part) {
    const text = part.x ?? "";
    const words = text.match(/\S+\s*/g);
    if (!words || !Number.isFinite(part.t))
        return [];
    const lead = text.length - words.join("").length;
    words[0] = text.slice(0, lead) + words[0];
    // Each word weighs its letters plus a beat for the attack; the line is sung over 90% of its
    // slot, at most ~0.16 s per weight so a long pause after it is not filled slowly.
    const weights = words.map(word => word.trim().length + 2);
    const total = weights.reduce((a, b) => a + b, 0);
    const slot = Number.isFinite(part.e) ? part.e - part.t : total * 0.08;
    const span = Math.min(slot * 0.9, total * 0.16);
    const cues = [];
    let at = part.t;
    for (let i = 0; i < words.length; i++) {
        const length = span * weights[i] / total;
        cues.push({ x: words[i], t: at, e: at + length });
        at += length;
    }
    return cues;
}

function plainItems(lines) {
    return lines.map((text, i) => ({
                kind: "plain",
                line: i,
                text
            }));
}

// Scripts romanize.py handles, and the ones each UI language reads besides Latin.
const ROMANIZABLE = /[぀-ヿㇰ-ㇿｦ-ﾟ㐀-鿿豈-﫿가-힣]/g;
const READS = {
    ja: /[぀-ヿㇰ-ㇿｦ-ﾟ㐀-鿿豈-﫿]/,
    zh: /[㐀-鿿豈-﫿]/,
    ko: /[가-힣]/
};

function needsRomaji(text, language) {
    const found = (text ?? "").match(ROMANIZABLE);
    const reads = READS[language];
    return !!found && (!reads || found.some(c => !reads.test(c)));
}

// What romanize.py gets for a part: its word cues, so each cue keeps its own timing, or the whole part.
function partSegments(part) {
    return part.w.length > 0 ? part.w.map(word => word.x) : [part.x];
}

function romajiRequests(lines, plainLines, language) {
    const requests = [];
    for (const line of lines) {
        for (const part of line.parts) {
            if (needsRomaji(part.x, language))
                requests.push(partSegments(part));
        }
    }
    for (const text of plainLines) {
        if (needsRomaji(text, language))
            requests.push([text]);
    }
    return requests;
}

// romaji maps a request, as JSON, to its romanized segments. Replace swaps each part's text; below
// keeps it and adds the romaji as a background part right under it, sung on the same cues.
function romanizeLines(lines, romaji, below) {
    return lines.map(line => {
        let changed = false;
        const parts = [];
        for (const part of line.parts) {
            const segments = romaji[JSON.stringify(partSegments(part))];
            if (!segments) {
                parts.push(part);
                continue;
            }
            changed = true;
            const roman = Object.assign({}, part, {
                x: segments.join(""),
                w: part.w.map((word, i) => Object.assign({}, word, { x: segments[i] }))
            });
            if (below)
                parts.push(part, Object.assign(roman, { background: true }));
            else
                parts.push(roman);
        }
        return changed ? Object.assign({}, line, {
            parts,
            x: below ? line.x : parts.map(part => part.x).join("\n")
        }) : line;
    });
}

function romanizePlain(items, romaji, below) {
    return items.map(item => {
        const segments = romaji[JSON.stringify([item.text])];
        return segments ? Object.assign({}, item, below ? { sub: segments[0] } : { text: segments[0] }) : item;
    });
}

// The break being played wins over the line before it, and the line moving in early wins over the break.
function centreItem(items, at, followIndex) {
    let centre = 0;
    for (let i = 0; i < items.length; i++) {
        const item = items[i];
        if (item.t > at && item.line > followIndex)
            break;
        if (item.t <= at || (item.kind === "line" && item.line <= followIndex))
            centre = i;
    }
    return centre;
}

// Cues in text order, each with its character range and an end that never runs past the next cue.
function cueSpans(part) {
    const cues = part.w ?? [];
    const byTime = cues.map(cue => cue.t).sort((a, b) => a - b);
    const spans = [];
    let offset = 0;
    for (const cue of cues) {
        const next = byTime.find(t => t > cue.t) ?? Infinity;
        spans.push({
            start: offset,
            end: offset + cue.x.length,
            t: cue.t,
            e: Math.min(part.e, next, cue.e > cue.t ? cue.e : Infinity)
        });
        offset += cue.x.length;
    }
    return spans;
}

// Character ranges of the rows the text wraps into. Text without spaces breaks between cues, and
// a token wider than a row breaks between characters.
function layoutRows(text, spans, maxWidth, measure) {
    const tokens = [];
    if (/\s/.test(text.trim())) {
        const pattern = /\S+/g;
        let match;
        while ((match = pattern.exec(text)) !== null)
            tokens.push([match.index, match.index + match[0].length]);
    } else if (spans.length > 0) {
        for (const span of spans)
            tokens.push([span.start, span.end]);
    } else {
        tokens.push([0, text.length]);
    }
    const rows = [];
    let row = null;
    for (const [start, end] of tokens) {
        if (row && measure(text.slice(row.start, end)) <= maxWidth) {
            row.end = end;
            continue;
        }
        if (row)
            rows.push(row);
        row = {
            start,
            end
        };
        while (row.end - row.start > 1 && measure(text.slice(row.start, row.end)) > maxWidth) {
            let cut = row.start + 1;
            while (cut + 1 < row.end && measure(text.slice(row.start, cut + 1)) <= maxWidth)
                cut++;
            rows.push({
                start: row.start,
                end: cut
            });
            row = {
                start: cut,
                end: row.end
            };
        }
    }
    if (row)
        rows.push(row);
    return rows.map(range => {
        const rowText = text.slice(range.start, range.end);
        return {
            text: rowText,
            width: measure(rowText),
            segments: rowSegments(text, range, spans, measure)
        };
    });
}

// The pixel stretch of each cue inside a row. A cue split over two rows splits its time in proportion.
function rowSegments(text, range, spans, measure) {
    const segments = [];
    for (const span of spans) {
        const from = Math.max(span.start, range.start);
        const to = Math.min(span.end, range.end);
        if (from >= to)
            continue;
        const length = Math.max(1, span.end - span.start);
        const duration = Number.isFinite(span.e) ? span.e - span.t : 0;
        segments.push({
            x0: measure(text.slice(range.start, from)),
            x1: measure(text.slice(range.start, to)),
            t: span.t + duration * (from - span.start) / length,
            e: span.t + duration * (to - span.start) / length
        });
    }
    return segments;
}

function partLayouts(parts, width, lead, background, gap) {
    let y = 0;
    return parts.map(part => {
        const metrics = part.background ? background : lead;
        const rows = layoutRows(part.x || "\u00a0", cueSpans(part), width, text => metrics.advanceWidth(text));
        const rowHeight = Math.ceil(metrics.lineHeight);
        const layout = {
            part,
            rows,
            rowHeight,
            font: metrics.font,
            y
        };
        y += rows.length * rowHeight + gap;
        return layout;
    });
}

// Shelf's own: the narrowest width that wraps the parts into no more rows than `width` does,
// so the rows of a wrapped line come out about as long as each other and no word stands alone
// under a full row. Never narrower than the longest word, which would then be cut
function balancedWidth(parts, width, lead) {
    const rows = w => partLayouts(parts, w, lead, lead, 0).reduce((n, layout) => n + layout.rows.length, 0);
    const most = rows(width);
    if (most < 2)
        return width;
    const word = Math.max(...parts.map(part => Math.max(...String(part.x ?? "").split(/\s+/).map(w => lead.advanceWidth(w)))));
    let low = Math.max(width / most, word);
    let high = width;
    for (let i = 0; i < 6 && low < high; i++) {
        const mid = (low + high) / 2;
        if (rows(mid) <= most)
            high = mid;
        else
            low = mid;
    }
    return high;
}

function layoutsHeight(layouts, gap) {
    return layouts.reduce((sum, layout) => sum + layout.rows.length * layout.rowHeight, 0) + Math.max(0, layouts.length - 1) * gap;
}

function rowHeight(item, layouts, breakSize, padding, gap) {
    return (item.kind === "break" ? breakSize : layoutsHeight(layouts, gap)) + padding * 2;
}

// Where the fill's edge sits: each started cue sweeps across its own span over its own time, and
// without the sweep it fills at once. The soft lead runs ahead of the edge, so the row's first cue
// starts a lead's width before its glyphs and nothing is lit before it begins.
function fillEdge(segments, at, sweep, lead) {
    let edge = -lead;
    for (const segment of segments) {
        if (segment.t > at)
            continue;
        const progress = sweep && segment.e > segment.t ? Math.min(1, (at - segment.t) / (segment.e - segment.t)) : 1;
        const from = segment.x0 > 0 ? segment.x0 : -lead;
        edge = Math.max(edge, from + (segment.x1 - from) * progress);
    }
    return edge;
}

// The timing edge jumps across a word sung in a few frames and snaps to the end of one cut short.
// Averaging it over a window centred on the clock turns every jump into a glide of the window's
// length that starts half a window early, since the cue times are known ahead.
function smoothEdge(segments, at, lead, window) {
    const taps = 7;
    let edge = 0;
    let total = 0;
    for (let i = 0; i < taps; i++) {
        const weight = Math.min(i + 1, taps - i);
        edge += weight * fillEdge(segments, at + window * (i / (taps - 1) - 0.5), true, lead);
        total += weight;
    }
    return edge / total;
}

// The first strong character decides, so digits and punctuation do not count.
function isRtl(text) {
    for (let i = 0; i < text.length; i++) {
        const code = text.charCodeAt(i);
        if ((code >= 0x0590 && code <= 0x08FF) || (code >= 0xFB1D && code <= 0xFDFF) || (code >= 0xFE70 && code <= 0xFEFF))
            return true;
        if ((code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A) || (code >= 0xC0 && code <= 0x58F) || (code >= 0x900 && code <= 0x1FFF) || (code >= 0x2E80 && code <= 0xA4CF) || (code >= 0xAC00 && code <= 0xD7AF))
            return false;
    }
    return false;
}

// Credits for the unnamed singers of a duet, by voice number: voice n keeps the nth credit unless
// the lyrics name it already, else takes the next credit nobody has, so a named v1 and an unnamed v2
// never show the same artist, even when v1's name is spelled unlike its credit.
function voiceCredits(lines, credits) {
    // QV4 has no Array.prototype.flatMap.
    const parts = [];
    for (const line of Array.from(lines ?? []))
        parts.push(...Array.from(line.parts ?? []));
    const used = new Set(parts.map(part => part.voiceName.toLowerCase()).filter(name => name));
    const numbers = [...new Set(parts.filter(part => part.side !== 0 && !part.voiceName).map(part => Number(/^v(\d+)$/.exec(part.voice)?.[1] ?? 0)))].filter(number => number > 0).sort((a, b) => a - b);
    const byVoice = [];
    numbers.forEach(number => {
        const own = credits[number - 1];
        // No nth credit: no name, since a fallback could be v1's own artist spelled another way.
        const pick = !own ? undefined : !used.has(own.toLowerCase()) ? own : credits.find(name => !used.has(name.toLowerCase()));
        if (pick) {
            byVoice[number - 1] = pick;
            used.add(pick.toLowerCase());
        }
    });
    return byVoice;
}

// Who sings a part: the voice's own name, else the credit voiceCredits gave its number, else the
// track's artist for lyrics with one singer or none. A voice with no matching credit, or a group
// voice, gets no name rather than the wrong one.
function singerFor(part, credits, artistLabel) {
    if (part.voiceName)
        return part.voiceName;
    const number = Number(/^v(\d+)$/.exec(part.voice)?.[1] ?? 0);
    // One singer: numbering would name only the first credited artist of "A ft. B". The controller
    // flags chorus only in duets, so a solo song's group voice (v1000+) is caught by its number.
    if (!part.voice || part.side === 0 && !part.chorus)
        return number >= 1000 ? "" : artistLabel;
    if (part.chorus)
        return "";
    return number > 0 ? credits?.[number - 1] ?? "" : "";
}
