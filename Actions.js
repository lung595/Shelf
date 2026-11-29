.pragma library

// Leading icon of each kind of item
const glyph = {
    image: "image", pdf: "picture_as_pdf", doc: "description", iso: "album",
    archive: "folder_zip", video: "movie", audio: "music_note", file: "draft",
    command: "terminal", link: "link", color: "palette", secret: "key",
    otp: "pin", json: "data_object", text: "notes"
};

// One action. An empty running label means it is instant. The first choice is
// the one a quick drop applies; holding over the tile offers the others.
function act(icon, label, run, done, ok, choices) {
    return {
        "icon": icon,
        "label": label,
        "run": run || "",
        "done": done || "",
        "ok": ok !== false,
        "choices": choices || []
    };
}

function sum(done, ok) {
    return act("fingerprint", "Checksum", "Checksum", done, ok, ["SHA-256", "SHA-1", "MD5"]);
}

const zip = act("folder_zip", "ZIP", "Compression", "Compressé en ZIP");
const cloud = act("cloud_upload", "Cloud", "Envoi", "Envoyé, lien copié", true, ["Proton Drive", "Google Drive", "Dropbox"]);

// The three handiest actions of each kind. Files also get the cloud: see actions().
// The same list feeds the preview's buttons and the tiles shown during a drag.
const quick = {
    image: [act("transform", "Convertir", "Conversion", "Converti, 412 Ko", true, ["WebP", "PNG", "JPG", "AVIF"]),
            act("document_scanner", "Texte", "Lecture du texte", "Texte copié"),
            act("compress", "Réduire", "Compression", "Réduit, 640 Ko")],
    pdf: [act("compress", "Réduire", "Compression", "Réduit, 118 Ko"),
          act("image", "En images", "Export des pages", "3 images sur le shelf", true, ["PNG", "JPG"]),
          act("document_scanner", "Texte", "Lecture du texte", "Texte copié")],
    doc: [act("picture_as_pdf", "En PDF", "Conversion en PDF", "PDF prêt"), zip, sum("SHA-256 copié")],
    iso: [sum("SHA-256 identique au hash copié"),
          act("hard_drive", "Monter", "", "Image montée"),
          act("folder_open", "Dossier", "", "Dossier ouvert")],
    archive: [act("unarchive", "Extraire", "Extraction", "Extrait, 14 fichiers"),
              act("list", "Contenu", "", "14 fichiers listés"),
              sum("SHA-256 différent du hash copié", false)],
    video: [act("gif_box", "En GIF", "Conversion en GIF", "GIF prêt"),
            act("compress", "Réduire", "Compression", "Réduit, 8,2 Mo"),
            act("music_note", "Audio", "Extraction de l'audio", "MP3 prêt")],
    audio: [act("transform", "Convertir", "Conversion", "Converti", true, ["MP3", "FLAC", "OGG", "WAV"]), zip, sum("SHA-256 copié")],
    file: [sum("SHA-256 copié"), zip, act("open_in_new", "Ouvrir", "", "Ouvert")],
    command: [act("play_arrow", "Lancer", "", "Lancée dans un terminal")],
    link: [act("open_in_new", "Ouvrir", "", "Ouvert"),
           act("cleaning_services", "Nettoyer", "", "Traqueurs retirés"),
           act("qr_code_2", "QR code", "", "QR code affiché")],
    color: [act("swap_horiz", "En RGB", "", "rgb(253, 185, 117) copié")],
    secret: [act("visibility", "Voir"), act("lock_open", "Pas sensible")],
    otp: [act("visibility", "Voir")],
    json: [act("data_object", "Mettre en forme", "", "JSON mis en forme")],
    text: [act("format_clear", "Sans format", "", "Collé sans mise en forme"),
           act("match_case", "Minuscules", "", "Passé en minuscules"),
           act("qr_code_2", "QR code", "", "QR code affiché")]
};

const files = ["image", "pdf", "doc", "iso", "archive", "video", "audio", "file"];

function actions(kind) {
    const list = quick[kind] ?? [];
    return files.includes(kind) ? list.concat([cloud]) : list;
}

// What a drag can be dropped on: "see" is a button to hold, not a place to drop
function tiles(kind) {
    return actions(kind).filter(action => action.icon !== "visibility");
}

// What the pane says about an item, the Depot way: one or two figures with a small
// caption, and a pill for the one thing worth a warning. Made up in the mockup.
const stats = {
    image: [["2,1 Mo", "taille"], ["2560 × 1440", "pixels"]],
    pdf: [["340 Ko", "taille"], ["3", "pages"]],
    doc: [["88 Ko", "taille"], ["12", "pages"]],
    iso: [["2,4 Go", "taille"], ["a3f1…9c2e", "SHA-256"]],
    archive: [["12 Mo", "taille"], ["14", "fichiers"]],
    video: [["48 Mo", "taille"], ["1:24", "durée"]],
    audio: [["8,4 Mo", "taille"], ["3:42", "durée"]],
    file: [],
    command: [["bash", "shell"]],
    link: [["github.com", "site"]],
    color: [["253, 185, 117", "RGB"], ["30°, 97 %", "HSL"]],
    secret: [],
    otp: [],
    json: [["3", "clés"]],
    text: [["7", "mots"], ["37", "caractères"]]
};

// [text, tone]: the tone is "error", "warning", "success" or "" for the item's own colour
const badge = {
    image: ["PNG", ""], pdf: ["PDF", ""], doc: ["DOCX", ""], iso: ["ISO", ""],
    archive: ["ZIP", ""], video: ["MP4", ""], audio: ["MP3", ""], file: ["Fichier", ""],
    command: ["Réécrit l'historique distant", "error"], link: ["2 traqueurs", "warning"],
    color: ["Couleur", ""], secret: ["Jeton GitHub", ""], otp: ["Code 2FA", ""],
    json: ["JSON valide", "success"], text: ["Texte", ""]
};

// A hue per kind, so an item is recognised by its colour. Kinds left out take the theme's.
const hue = {
    pdf: "#FF8A7A", doc: "#7AA8FF", iso: "#B894FF", archive: "#F2C14E",
    video: "#FF7FAE", audio: "#4FD1B0", command: "#8FD46B", link: "#5CC8F0", json: "#FFA95C"
};

// How each kind shows itself in the preview; the others get a Material shape
const form = {
    pdf: "page", doc: "page", text: "page", command: "terminal", link: "link",
    json: "code", color: "swatch", secret: "hidden", otp: "hidden", video: "poster"
};

// The shape behind the icon of a file that has no picture to show
const shape = {
    image: "sunny", pdf: "pentagon", doc: "clover4", iso: "cookie12",
    archive: "gem", video: "cookie6", audio: "flower", file: "cookie9"
};

const mono = ["command", "secret", "otp", "json", "color"];

function pretty(kind, text) {
    if (kind !== "json")
        return text;
    try {
        return JSON.stringify(JSON.parse(text), null, 2);
    } catch (e) {
        return text;
    }
}

// "gh********3f": two characters at each end, never for a one-time code
function mask(text, kind) {
    if (kind === "otp" || text.length <= 6)
        return "*".repeat(text.length);
    return text.slice(0, 2) + "*".repeat(Math.min(8, text.length - 4)) + text.slice(-2);
}

function kindOf(name) {
    const ext = name.slice(name.lastIndexOf(".") + 1).toLowerCase();
    const kinds = {
        image: ["png", "jpg", "jpeg", "webp", "avif", "gif", "svg", "heic", "bmp"],
        pdf: ["pdf"], doc: ["docx", "doc", "odt", "pptx", "xlsx", "md", "html", "txt"],
        iso: ["iso", "img"], archive: ["zip", "7z", "tar", "gz", "xz", "zst", "rar"],
        video: ["mp4", "mkv", "webm", "mov"], audio: ["mp3", "flac", "ogg", "wav", "m4a", "opus"]
    };
    for (const kind in kinds)
        if (kinds[kind].includes(ext))
            return kind;
    return "file";
}

function countdown(seconds) {
    const s = Math.max(0, Math.ceil(seconds));
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
}

// The current row (0..p wide, y0..y1) and the pane (p..w wide, full height) as one
// outline, an SVG path. Where they meet, the two inner corners curve the other way.
function outline(w, h, p, y0, y1, r) {
    const arc = (rad, sweep, x, y) => rad < 0.5 ? `L ${x} ${y} ` : `A ${rad} ${rad} 0 0 ${sweep} ${x} ${y} `;
    if (p < r * 2)
        return `M ${r} 0 L ${w - r} 0 ` + arc(r, 1, w, r) + `L ${w} ${h - r} ` + arc(r, 1, w - r, h) + `L ${r} ${h} ` + arc(r, 1, 0, h - r) + `L 0 ${r} ` + arc(r, 1, r, 0) + "Z";
    const a = Math.min(r, y0 / 2);
    const b = Math.min(r, (h - y1) / 2);
    return `M ${p + a} 0 L ${w - r} 0 ` + arc(r, 1, w, r) + `L ${w} ${h - r} ` + arc(r, 1, w - r, h) + `L ${p + b} ${h} ` + arc(b, 1, p, h - b) + `L ${p} ${y1 + b} ` + arc(b, 0, p - b, y1) + `L ${r} ${y1} ` + arc(r, 1, 0, y1 - r) + `L 0 ${y0 + r} ` + arc(r, 1, r, y0) + `L ${p - a} ${y0} ` + arc(a, 0, p, y0 - a) + `L ${p} ${a} ` + arc(a, 1, p + a, 0) + "Z";
}

// Which of `count` equal cells of a band (w wide, top..top+h) holds the point x, y; -1 for
// none. A band still opening (under 20 px) holds nothing, so a drop never hits a half-drawn tile.
function cell(x, y, w, top, h, count) {
    if (count === 0 || h < 20 || x < 0 || x >= w || y < top || y >= top + h)
        return -1;
    return Math.min(count - 1, Math.floor(x / (w / count)));
}
