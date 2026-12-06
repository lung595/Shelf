import QtQuick
import qs.Common
import "ui"
import "core/Shape.js" as Shape

// The pane's preview (ui/Preview.qml) alone, on made-up rows: a copied e-mail address as a
// contact card (its monogram, the local part, the domain's pill, the alias service's chip only
// for a known domain, no monogram in a short pane; the letter's ink on the shape's centre of
// area whatever the letter; a click on the address asks for its copy, only where one is
// heard, and a light crosses it once the copy is confirmed), and a held secret (its mask as the row
// carries it, the app it came from, everything only while revealed; a 2FA code wholly dots).
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 400
    height: 400

    function find(item, name) {
        for (const child of item.children) {
            const hit = child.objectName === name ? child : find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }
    function texts(p) {
        return ["contactInitial", "contactLocal", "contactDomain"].map(n => find(p, n).text);
    }

    // How far the letter's ink is from where the shape's weight sits (`at`, from the shape's
    // middle in shares of its side), in px: [0, 0] within half a pixel, the letter's place being whole pixels
    function off(p, at) {
        const shape = find(p, "contactShape"), letter = find(p, "contactInitial");
        ink.font = letter.font;
        ink.text = letter.text;
        const box = ink.tightBoundingRect;
        const dx = letter.x + box.x + box.width / 2 - shape.width * (0.5 + at.x);
        const dy = letter.y + letter.baselineOffset + box.y + box.height / 2 - shape.height * (0.5 + at.y);
        return [Math.abs(dx) <= 0.5 ? 0 : dx, Math.abs(dy) <= 0.5 ? 0 : dy];
    }

    TextMetrics {
        id: ink
    }
    Tally {
        id: tally
    }
    Component {
        id: preview
        Preview {
            width: 300
            height: 320
            moving: false
            spatial: null
            accent: "#808080"
        }
    }

    Timer {
        interval: 300
        running: true
        onTriggered: {
            const p = preview.createObject(h, {
                "it": {
                    "id": 3,
                    "kind": "email",
                    "title": "immich.atlantic843@passmail.com"
                }
            });
            tally.check("an address: its letter, its local part, its domain", [p.form, texts(p)], ["contact", ["I", "immich.atlantic843", "@passmail.com"]]);
            const alias = find(p, "contactAlias");
            tally.check("a Proton Pass domain says so", [alias.visible, find(alias, "contactAliasText").text], [true, "Proton Pass alias"]);
            const shape = find(p, "contactShape");
            tally.check("the monogram shows, in a shape the address picks", [shape.visible, shape.toShape !== "", shape.width > 0], [true, true, true]);
            const first = shape.toShape;
            const middle = {
                "x": 0,
                "y": 0
            };
            const letters = ["I", "J", "Q", "W", "M", "1"];
            tally.check("the ink of a narrow, a hooked, a tailed or a wide letter sits on the shape's middle", letters.map(l => (p.full = l + "x@example.org", off(p, middle))), letters.map(() => [0, 0]));
            // A shape heavier at the bottom, as a pentagon is: its outline told as DMS's MorphShape tells it
            shape.toProfile = Array.from({
                "length": 128
            }, (_, i) => 0.4 + 0.1 * Math.sin(-Math.PI + 2 * Math.PI * i / 128));
            const low = Shape.centroid(shape.toProfile);
            tally.check("a shape heavier at the bottom: the letters sit lower, on its centre of area", [low.y > 0.03, letters.map(l => (p.full = l + "x@example.org", off(p, low)))], [true, letters.map(() => [0, 0])]);
            shape.toProfile = [];
            // The address copies at a click only where a copy is heard (the pane's own preview)
            const area = find(p, "contactCopy");
            let asked = 0;
            p.copied.connect(() => asked++);
            tally.check("no one hears a copy: the address is not a button", area.visible, false);
            p.copyable = true;
            area.clicked(null);
            const light = find(p, "contactCopy").parent.children.find(o => o.tint !== undefined);
            tally.check("heard: a click asks for the copy, and says nothing before it is confirmed", [area.visible, area.cursorShape === Qt.PointingHandCursor, asked, light.visible], [true, true, 1, false]);
            p.confirm(7);
            tally.check("another row's copy confirmed: nothing", light.visible, false);
            p.confirm(3);
            tally.check("its own: a light crosses the address", light.visible, true);
            p.full = "mailto:Marie.Dupont@Example.org";
            tally.check("the whole text once read: mailto: gone, no chip for another domain", [texts(p), alias.visible], [["M", "Marie.Dupont", "@example.org"], false]);
            tally.check("another address morphs from the shape before", [shape.fromShape, shape.toShape !== first], [first, true]);
            p.height = 150;
            tally.check("a short pane keeps the words, not the monogram", [shape.visible, find(p, "contactLocal").visible], [false, true]);
            p.destroy();

            const s = preview.createObject(h, {
                "it": {
                    "kind": "secret",
                    "plain": "••••••••x7Q",
                    "from": "Proton Pass",
                    "revealed": false
                }
            });
            tally.check("a held secret: its mask as the row carries it, the app under it", [find(s, "hiddenText").text, find(s, "hiddenFrom").visible, find(s, "hiddenFrom").text], ["••••••••x7Q", true, "from Proton Pass"]);
            s.it = {
                "kind": "secret",
                "plain": "hT7pVxa3QmK9x7Q",
                "from": "",
                "revealed": true
            };
            tally.check("the eye held: everything; no app known, no line", [find(s, "hiddenText").text, find(s, "hiddenFrom").visible], ["hT7pVxa3QmK9x7Q", false]);
            s.it = {
                "kind": "otp",
                "plain": "482916",
                "revealed": false
            };
            tally.check("a 2FA code stays wholly masked", find(s, "hiddenText").text, "••••••");
            s.destroy();
            tally.finish();
        }
    }
}
