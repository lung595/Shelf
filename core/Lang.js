.pragma library

.import "Detect.js" as Detect
.import "Code.js" as Code

// Which language a copied text is written in, and which texts are never looked at: a secret,
// code, a link, a path, a few words, a huge text. Pure and local (no dictionary file, no
// program), so every copy can be tagged at once and gjs tests cover it. Only languages Argos
// Translate has come out, as their two letter codes; a text the tables are not sure about gives
// "": a wrong chip on a row is worse than no chip. No setting is read here: the row keeps the
// raw code and the face hides it when it is one of the user's languages.

// What is read of a text, the fewest words a row's text needs to be tagged (letters for a script
// without spaces), the longest text looked at, and how sure a tag must be
const most = { "read": 2000, "words": 4, "letters": 8, "detect": 200000, "sure": 0.5 };

// The scripts one language (or a few, told apart below) writes in: [code, first, last] of each
// Unicode block, as code points of the Basic Multilingual Plane
const scripts = [
    ["ko", 0xac00, 0xd7af], ["ko", 0x1100, 0x11ff], ["kana", 0x3040, 0x30ff], ["han", 0x4e00, 0x9fff],
    ["th", 0x0e00, 0x0e7f], ["hi", 0x0900, 0x097f], ["bn", 0x0980, 0x09ff], ["he", 0x0590, 0x05ff],
    ["el", 0x0370, 0x03ff], ["el", 0x1f00, 0x1fff], ["arab", 0x0600, 0x06ff], ["cyr", 0x0400, 0x04ff],
    ["latin", 0x41, 0x5a], ["latin", 0x61, 0x7a], ["latin", 0xc0, 0x24f]
];

// The most common small words of each language written in Latin letters. A word that several
// languages share is in each of them: it then tells none apart, and the others decide
const words = {
    "en": "the of and to in is that it for was on are with as be at this have from or by not but what all were when we there can an your which their if will would about how them then she so these has more her him could than been its who now my did only may very after just where most know you they he do does don't i'm it's had should because any our us me before please a i am no yes up out get got go going make made see need want like new one two time day today tomorrow yesterday here some into over also back still good great thanks thank sorry hello hey let's let i'll i've you're we're can't won't didn't doesn't isn't wasn't that's there's what's again next last first each other many much such too off down while during through between both few own same always never often really sure maybe okay file files open close click save send sent call take use used using work works working find found add added update fix fixed error failed done right left help try check look looks keep put set run show tell think thought say said come came give gave week month year morning night home way thing things people someone something anything nothing everything every without within until since already yet soon later late early long little big small old best better well being able must might shall ever against under above below around another those why whose yours myself yourself finished required successfully complete completed unable cannot enabled disabled available loading warning missing unknown",
    "fr": "le la les de des du un une et est en que qui dans pour pas sur au aux avec ce cette ces il elle ils elles nous vous je tu on ne se sa son ses leur leurs mais ou où donc par plus être avoir fait sont était ont comme tout tous très bien aussi sans sous entre après avant chez votre notre vos nos mon ma mes c'est d'un d'une l'on qu'il n'est j'ai a à y ai as avons avez suis es sommes êtes sera serai serait peut peux pouvez pouvons faire fais faut veux veut voulez dois doit va vais vas allons allez vient viens oui non merci bonjour salut bonsoir s'il plaît quand comment pourquoi quoi quel quelle quels quelles ici là alors encore déjà jamais toujours peu beaucoup trop moins même autre autres rien quelque quelques chaque demain hier aujourd'hui matin soir midi jour jours semaine mois année an ans heure heures fois temps chose monde maison deux trois premier dernier dernière nouveau nouvelle bon bonne petit petite grand grande ça cela ceci celui celle ceux dont puis car si ni lui eux moi toi me te ton ta tes vers depuis pendant contre parce lorsque afin ainsi d'accord fichier fichiers erreur ouvrir fermer ajouter mettre voir voici voilà prochain prochaine devant derrière aucun aucune",
    "de": "der die das und ist in den von zu mit sich des auf für nicht ein eine einer einem einen dem als auch es an werden aus er hat dass sie nach wird bei noch wie über einen so zum war haben nur oder aber vor zur bis mehr durch man sein wurde sei ich wir ihr sind kann wenn bitte diese dieser dieses mich mir uns",
    "es": "el la los las de del y que en un una es no se por con para su sus al lo como más pero le ya o este esta estos fue ha sí porque muy sin sobre también me hasta hay donde quien desde todo nos durante todos uno les ni contra otros ese eso ante ellos e esto mí antes algunos qué unos yo otro otras otra él tanto esa estas mucho quienes nada son está están usted",
    "it": "il lo la i gli le di del della dei degli delle e è che in un una uno per non con su si da come ma più anche o al alla ai alle nel nella nei nelle sono ha hanno questo questa questi queste era essere se ci io tu lui lei noi voi loro mi ti perché quando molto tutto tutti dopo prima senza tra fra cui dal dalla sul sulla c'è dell'",
    "pt": "o a os as de do da dos das e que em um uma é não se por com para seu sua seus suas ao aos à às como mais mas foi ele ela eles elas já ou este esta isso isto são está estão tem têm ser nos na no nas pelo pela pelos pelas também só muito quando você vocês eu nós me até sem sobre depois antes entre foram há",
    "nl": "de het een en van in is dat op te zijn met voor niet aan er ook als bij door maar om heeft hebben naar dan nog wordt uit je ze hij zij wij we ik u deze dit die wat was werd kan kunnen zal zou moet meer geen over tot onder al wel zo ons hun mijn jouw haar hem",
    "sv": "och i att det som en är av för på med den till inte har de ett om var men så kan man vi jag du han hon dem sig från eller när ska skulle nu här där också bara efter under vid mot utan mycket alla detta denna dessa vara blir blev hade än över upp ut någon något min din sin vår er",
    "da": "og i at det som en er af for på med den til ikke har de et om var men så kan man vi jeg du han hun dem sig fra eller når skal skulle nu her der også kun efter under ved mod uden meget alle dette denne disse være bliver blev havde end over op ud nogen noget min din sin vores jer hvad hvor hvis",
    "nb": "og i at det som en er av for på med den til ikke har de et om var men så kan man vi jeg du han hun dem seg fra eller når skal skulle nå her der også bare etter under ved mot uten mye alle dette denne disse være blir ble hadde enn over opp ut noen noe min din sin vår dere hva hvor hvis",
    "fi": "ja on ei että se hän oli olla mutta kun niin kuin tai jos myös vain minä sinä me te he tämä tuo nämä ne joka mikä mitä missä ovat ole olen olet olemme ollut sen sitä tässä siellä täällä nyt vielä kanssa ilman ennen jälkeen koska kaikki hyvin paljon sekä sillä eli voi voidaan pitää",
    "pl": "i w z na się nie do to że jest o jak ale po co tak za od przez ten ta te być był była było są dla czy już tylko może ich go jej jego mu mi my wy oni ja ty on ona tego tym tej które który która oraz lub przy pod nad bez kiedy gdzie bardzo też aby więc",
    "cs": "a v se na je že to s z do o i ale jak po co tak za od ten ta to být byl byla bylo jsou pro už jen může jejich ho její jeho mu mi my vy oni já ty on ona toho tím této které který která nebo při pod nad bez když kde velmi také aby proto jsem jsi jsme není",
    "ro": "și în de la a un o este nu că se cu pe pentru din care mai sau dar ce ca au fost fi sunt era lui ei lor acest această aceste acești eu tu el ea noi voi ei ele mă te îl îi ne vă foarte după înainte fără între până când unde cum dacă doar tot toate toți prin către",
    "tr": "ve bir bu da de için ile ne o ama gibi çok daha en var yok mı mi mu mü ben sen biz siz onlar olan olarak değil kadar sonra önce her şey ki ya veya ise bile nasıl neden nerede hangi kim şu bunu bunun buna onu onun ona beni seni bizi lütfen evet hayır olan oldu olacak",
    "hu": "a az és hogy nem is egy van volt meg de ha már csak még mint vagy ez azt el ki be fel le én te ő mi ti ők nagyon után előtt nélkül között minden mert akkor itt ott most úgy így aki ami amely lehet kell lesz lett vannak nincs igen kérem ezt arra erre",
    "id": "yang dan di ke dari ini itu untuk dengan tidak akan pada adalah juga atau saya kami kita anda mereka dia ada sudah belum bisa dapat harus telah oleh sebagai dalam karena jika kalau tetapi tapi lebih sangat hanya saja semua para seperti bahwa sebuah lagi masih maka agar supaya apa siapa mana kapan bagaimana",
    "ca": "el la els les de del dels i que en un una és no es per amb per a seu seva seus seves al als ho com més però li ja o aquest aquesta aquests aquestes va ha han sí perquè molt sense sobre també em fins hi on qui des tot tots ens durant ni contra altres això abans alguns què uns jo són està estan vostè hem heu pogut us plau dels molts aquí"
};

// Letters only one of them writes (or nearly): one in a text is worth several small words
const letters = {
    "de": "ßäöü", "es": "ñ¿¡", "pt": "ãõ", "fr": "œêèàùçëï", "sv": "åäö", "da": "æ", "nb": "", "fi": "äö",
    "pl": "łąęśźżćń", "cs": "řěůďťň", "ro": "țșăâî", "tr": "ğışİ", "hu": "őűö", "ca": "·", "it": "", "nl": "",
    "en": "", "id": ""
};

// Frequent word endings and beginnings, as three letters with the word's edge (a space): they
// tell two close languages apart when the small words are shared
const trigrams = {
    "en": "ing|the|ed | th|ion|ly | wh|ght|tha| of|ng |ld |oul|ck |sh |th |wn | yo|ful|ess|igh|ook|een|ay |ow |ked|ted|hav| sh|ear|'s |'t ",
    "fr": "ent|eux|ait| qu|ion| le|eau|aux|ais|es |ez |ée |és |oir|oi |eur|ois|oin| d'| l'",
    "de": "sch|ich|ein|che|ung|en | ge|der|cht|ie ",
    "es": "ión|ado|os | es|ció|dad| qu|ar | lo|as ",
    "it": "zio|one|are| ch|tà |ell|ato|gli|ere|to ",
    "pt": "ção|ões|ado| qu|ade|ar |nh|lh|ão |em ",
    "nl": "een|ijk|oor| ge|sch|aar| he|ing|aan|en ",
    "sv": "ing| oc|för|het|ar |ade| sk|tt | ör|och|nte|ade",
    "da": "ing| og|for|hed|er |ede| sk| af|lse|et |ænd|træ|øj |opd|nde|ldt",
    "nb": "ing| og|for|het|er |ene| sk| av|lse|et | nå|øy |opp|ytt|nne|ett",
    "fi": "nen|ssa|ään|lla|sta|ist|tä |een|aan|in ",
    "pl": "nie|ych|rze|ego|prz|szy|cie|ie |ów | wy",
    "cs": "ých|ení|ost| př|ého|pro|ní |ou |sti| je",
    "ro": "ul |lor|are|ele| în|ție|ată|ște|esc|ui ",
    "tr": "lar|ler| bi|yor|ınd|eri|ini|dan|nda|ın ",
    "hu": "ság|ek |nak|nek| eg|ban|ben| sz| ho|ok ",
    "id": "ang|kan|nya|men|ber| me|an | di|eng|ya ",
    "ca": "ció|ent| qu|ats| el|tat| am|es |ió |ls |ny |tge|eu |gut|l·l| i "
};

// A small word counts less the more languages write it: "de" is in seven of them and says
// little, "the" is in one and says a lot
const tables = (() => {
    const out = {}, shared = {};
    for (const code in words)
        for (const w of new Set(words[code].split(" ")))
            shared[w] = (shared[w] ?? 0) + 1;
    for (const code in words)
        out[code] = {
            "words": new Map(words[code].split(" ").map(w => [w, 1 / shared[w]])),
            "letters": new Set(letters[code]),
            "trigrams": new Set(trigrams[code].split("|").filter(t => t.length === 3))
        };
    return out;
})();

const none = { "lang": "", "sure": 0 };

// Languages close enough to share most of their small words: between two of one family the
// best must lead by more, or a French note gets a Romanian or a Spanish tag
const families = [["fr", "es", "it", "pt", "ro", "ca"]];

// The text as the tables read it: its start, in lower case, without links, digits or signs, and
// without a note's marker at the start of a line ("TODO:" is no Spanish word there)
function bare(text) {
    return String(text ?? "").slice(0, most.read).toLowerCase().replace(/\b(?:https?:\/\/|www\.)\S+/g, " ")
        .replace(/^\s*(?:todo|fixme|xxx|hack|note|nb)\b\s*:/gm, " ").replace(/[\d_]+/g, " ");
}

// { lang, sure }: the language's code and how sure it is, from 0 to 1; lang "" when unsure. A
// text in Latin letters that stays unsure also says its best guess, for a translation the user
// asked for by hand: a wrong guess there costs a poor translation, not a wrong chip on a row
function identify(text) {
    const t = bare(text);
    // The script first: most of them name their language, or a few a letter tells apart
    const count = {};
    let all = 0;
    for (let i = 0; i < t.length; i++) {
        const c = t.charCodeAt(i);
        if (c < 0x41)
            continue;
        const block = scripts.find(s => c >= s[1] && c <= s[2]);
        if (block) {
            count[block[0]] = (count[block[0]] ?? 0) + 1;
            all++;
        }
    }
    if (all === 0)
        return none;
    // Japanese mixes kana with Han: together they are one script, and any kana makes it Japanese
    const cjk = (count.kana ?? 0) + (count.han ?? 0);
    if (cjk >= all * 0.6)
        return { "lang": count.kana ? "ja" : "zh", "sure": cjk / all };
    const top = Object.keys(count).sort((a, b) => count[b] - count[a])[0];
    if (count[top] < all * 0.6)
        return none;
    const sure = count[top] / all;
    if (top === "arab")
        return { "lang": /[پچژگ]/.test(t) && !/[ٹڈڑے]/.test(t) ? "fa" : /[ٹڈڑے]/.test(t) ? "ur" : "ar", sure };
    if (top === "cyr")
        return { "lang": /[іїєґ]/.test(t) ? "uk" : /ъ/.test(t) && !/[ыэ]/.test(t) ? "bg" : "ru", sure };
    if (top !== "latin")
        return { "lang": top, sure };
    // Vietnamese has no small words of the tables': its own letters and syllables tell it
    return vietnamese(t) ? { "lang": "vi", sure } : latin(t);
}

// A text in Latin letters: each language's score is the share of its words that are that
// language's small words, plus the share of its trigrams that are that language's, plus its own
// letters. The best one wins only when it leads the second clearly: Danish and Norwegian, or
// Spanish and Catalan, share most of their small words, and a short text of theirs stays unsure.
function latin(t) {
    const list = t.split(/[^a-zà-ɏ'’·]+/).map(w => w.replace(/’/g, "'").replace(/^'+|'+$/g, "")).filter(w => w !== "");
    // One or two words name no language: "de la" is Spanish, French, Romanian and Catalan
    if (list.length < 3)
        return none;
    const padded = " " + list.join(" ") + " ";
    const scores = [];
    for (const code in tables) {
        const table = tables[code];
        let hits = 0, weight = 0, own = 0, tri = 0, solo = 0;
        for (const w of list) {
            // "l'article", "don't": the part before the apostrophe is a small word too
            const cut = w.indexOf("'");
            const worth = table.words.get(w) ?? (cut > 0 ? table.words.get(w.slice(0, cut)) : undefined);
            if (worth !== undefined) {
                hits++;
                weight += worth;
                // A word no other language writes
                if (worth === 1)
                    solo++;
            }
        }
        for (let i = 0; i + 3 <= padded.length; i++)
            if (table.trigrams.has(padded.substr(i, 3)))
                tri++;
        for (let i = 0; i < padded.length; i++)
            if (table.letters.has(padded[i]))
                own++;
        scores.push({ code, solo, "hits": hits + Math.min(own, 2), "score": weight / list.length + 0.6 * tri / padded.length * 3 + Math.min(0.3, own * 0.08) });
    }
    scores.sort((a, b) => b.score - a.score);
    const [best, second] = scores;
    const unsure = { "lang": "", "sure": 0, "guess": best.score > 0 ? best.code : "" };
    // Two small words at least (one with a letter of its own), and a clear lead: a shared word
    // ("de", "la", "en") alone names no language
    const gap = best.score - second.score, ratio = best.score >= second.score * 1.2;
    const close = families.some(f => f.includes(best.code) && f.includes(second.code));
    if (best.hits < 2 || best.score < 0.12 || (close ? gap < 0.05 || !ratio : gap < 0.1 && !ratio))
        return unsure;
    // Two languages in one text, each with words only it writes: neither is the text's
    if (second.solo >= 3 && second.solo * 2 >= best.solo)
        return unsure;
    return { "lang": best.code, "sure": Math.min(1, 0.5 + (best.score - second.score)) };
}

// Letters only Vietnamese writes: ơ and ư, and the vowels that carry two marks or a dot under
// them (ạ, ẩ, ế, ộ, ờ, ữ...)
const viet = /[ơưƠƯ\u1ea0-\u1ef9]/;
// One Vietnamese syllable, its marks off: a first consonant or two (ngh, ng, nh, ch, gh, gi, kh,
// ph, qu, th, tr), up to three vowels, a last consonant (ch, ng, nh, c, m, n, p, t)
const syllable = /^(?:ngh|ng|nh|ch|gh|gi|kh|ph|qu|th|tr|[bcdghklmnpqrstvx])?[aeiouy]{1,3}(?:ch|ng|nh|[cmnpt])?$/;
// Vietnamese's most common small words, their marks off, those no other language writes as often
const vietWords = new Set("va cua khong nhu mot cac nhung duoc trong nguoi voi nay thi toi chung nhau cung nhieu rat dang theo truoc khi nao".split(" "));

// Whether a text is Vietnamese: a word in six or more (a short text: one) holds a letter only
// Vietnamese writes; or, read by a tesseract that has no Vietnamese, which drops those marks
// ("nguoi", "duoc"), seven words in ten or more are one syllable as Vietnamese spells it, with
// one at least that starts with ng, nh or kh or ends with nh, or two of its common small words
// ("va", "toi"), as English and French have neither. Five words at least for that: "I can go to
// the top" has the shape, not the words. tesseract often reads a bold font's n as u ("khoug",
// "uhau" for "không", "nhau"): a last "ug" and a first "uh" count as the "ng" and "nh" they were
function vietnamese(text) {
    const words = String(text ?? "").normalize("NFC").toLowerCase().split(/[^a-zà-ɏ\u1e00-\u1eff]+/).filter(w => w !== "");
    const own = words.filter(w => viet.test(w)).length;
    if (own > 0 && own >= words.length / 6)
        return true;
    const flat = words.map(w => w.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/đ/g, "d").replace(/ug$/, "ng").replace(/^uh/, "nh"));
    const small = new Set(flat.filter(w => vietWords.has(w))).size;
    return words.length >= 5 && flat.filter(w => syllable.test(w)).length >= words.length * 0.7 && (small >= 2 || flat.some(w => /^(?:ng|nh|kh)|nh$/.test(w)));
}

// What a line of code looks like whatever its words say: it opens a block, starts with a tag
// or with a call on a name, tests or throws with a call, declares a name with "=", a function,
// a class, an import or a QML property, or holds an arrow function
const shapes = [/\{\s*(?:(?:\/\/|#)\s.*)?$/, /^\s*[\w.]+\.\w+\(/, /^\s*<\/?[a-zA-Z][\w-]*(?:\s[^<>]*)?\/?>/, /^\s*(?:if|for|while|switch|catch)\s*\(.*\)/,
                /^\s*(?:throw|raise|return|await|yield|assert)\s+(?:new\s+)?[\w.]+\(/, /^\s*(?:const|let|var|val)\s+[\w\[\]{},\s:<>]+=\s*\S/,
                /^\s*(?:def|fn|func|function|class|struct|enum|interface|impl)\s+\w+\s*[(<:{]/,
                /^\s*(?:import\s+[\w.*{}, ]+\s+from\s+['"]|from\s+[\w.]+\s+import\s|import\s+[\w.]+(?:\s+\d[\d.]*)?(?:\s+as\s+\w+)?\s*$|#\s*include\s*[<"])/,
                /^\s*(?:(?:readonly|required|default)\s+)*property\s+(?:int|real|bool|string|var|color|url|alias|list<\w+>|[A-Z]\w*)\s+\w+\s*(?::|$)/,
                /\)\s*=>|\w\s*=>\s*[\w({\[]/];
// Weaker signs, which a sentence about code may hold too ("call init() before run()"): a
// method called on a name, a call that ends the line, a plain assignment, a ";" at the end
const hints = [/;\s*(?:(?:\/\/|#)\s.*)?$/, /\w\.\w+\(/, /\w\([^()]*\)\s*:?\s*$/, /^\s*[\w.\[\]"']+\s*(?:[-+*\/%|&^]|<<|>>)?=\s*\S/];

// Whether a text is code that core/Code.js names no language for: it wants several lines to be
// sure of one, and a copied line or two of code must still never be translated. Half of the
// lines at least look like code: by a shape of theirs, or, in a line that does not read as a
// sentence, by a weaker sign or by brackets and signs making a good part of it
function coded(t) {
    const lines = t.split("\n").filter(line => line.trim() !== "");
    const code = lines.filter(line => {
        if (shapes.some(re => re.test(line)))
            return true;
        // Without its last ";", which alone makes core/Code.js call a sentence no prose
        if (Code.prosy(line.replace(/;\s*$/, "")))
            return false;
        const signs = (line.match(/[{}()\[\];=<>]/g) ?? []).length;
        return hints.some(re => re.test(line)) || signs >= 4 && signs >= line.replace(/\s/g, "").length * 0.15;
    });
    return code.length > 0 && code.length * 2 >= lines.length;
}

// Why a text is never looked at, "" when it may be: first match wins. kind is the row's
// (core/Detect.js kind); a secret is one whatever the Secrets switches say
function skip(text, kind) {
    const t = String(text ?? "");
    if (!["text", "markdown"].includes(kind ?? "text"))
        return "kind";
    if (t.length > most.detect)
        return "huge";
    if (Detect.secret(t) !== null)
        return "secret";
    if (Code.detect(t) !== null || coded(t.slice(0, most.read)))
        return "code";
    const tokens = t.split(/\s+/).filter(w => w !== "");
    const links = tokens.filter(w => /^(?:https?|ftp):\/\/|^www\./i.test(w)).length;
    const paths = tokens.filter(w => /^(?:~|\.{1,2})?\/[^\s\/]|^[a-z]:\\/i.test(w)).length;
    if (links * 2 > tokens.length)
        return "link";
    if (paths * 2 > tokens.length)
        return "path";
    // A script without spaces has no words to count: its letters are
    const packed = /[぀-ヿ一-鿿฀-๿]/.test(t);
    if (packed ? t.replace(/[\s\d!-~]/g, "").length < most.letters : tokens.filter(w => /[^\d\W]|[^\x00-\x7f]/.test(w)).length < most.words)
        return "short";
    return "";
}

// What a row keeps: the language's code, "" for a text skipped or not sure enough
function tag(text, kind) {
    if (skip(text, kind) !== "")
        return "";
    const got = identify(text);
    return got.sure >= most.sure ? got.lang : "";
}

// Whether a language is one the user reads: theirs (my) or one of those never to translate
function mine(lang, my, never) {
    return lang === "" || lang === my || (Array.isArray(never) ? never : []).includes(lang);
}
