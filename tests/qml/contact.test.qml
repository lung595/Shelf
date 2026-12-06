import QtQuick
import qs.Common
import "ui"

// The pane's preview (ui/Preview.qml) alone, on made-up rows: a copied e-mail address as a
// contact card (its monogram, the local part, the domain's pill, the alias service's chip only
// for a known domain, no monogram in a short pane), and a held secret (its mask as the row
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
