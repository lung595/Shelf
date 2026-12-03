// Os.js: which system an image holds, on labels, .disk/info lines and file names as the systems'
// own images carry them; the icon names a system is looked up under; os-release read back; the
// commands, argv only; an icon's pixels turned into a one-colour mark. Nothing runs: made-up
// values only.
// Run from the plugin root: gjs tests/os.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Os = load("Os.js");

// Volume labels, as blkid prints them
[["PVE", "proxmox"], ["Fedora-WS-Live-45", "fedora"], ["Ubuntu 24.04.1 LTS amd64", "ubuntu"], ["Debian 12.8.0 amd64 n", "debian"],
    ["ARCH_202611", "arch"], ["MANJARO_KDE_2412", "manjaro"], ["Linux Mint 22 Cinnamon 64-bit", "linuxmint"], ["Pop_OS 22.04 amd64 Intel", "pop"],
    ["nixos-minimal-24.11-x86_64", "nixos"], ["Kali Live", "kali"], ["openSUSE-Tumbleweed-DVD-x86_64", "opensuse"], ["CCCOMA_X64FRE_EN-US_DV9", "windows"],
    ["EOS_202411", ""], ["CDROM", ""], ["", ""]
].forEach(([label, os]) => eq("label " + label, Os.detect({ "label": label }), os));

// File names, the last resort
[["/home/u/Downloads/proxmox-ve_9.3-1.iso", "proxmox"], ["/d/Fedora-Workstation-Live-x86_64-45.iso", "fedora"], ["/d/archlinux-2026.11.01-x86_64.iso", "arch"],
    ["/d/Win11_24H2_English_x64.iso", "windows"], ["/d/kubuntu-24.04-desktop-amd64.iso", "ubuntu"], ["/d/linuxmint-22-cinnamon-64bit.iso", "linuxmint"],
    ["/d/pop-os_22.04_amd64_intel_37.iso", "pop"], ["/d/EndeavourOS_Mercury-2025.02.08.iso", "endeavouros"], ["/d/debian-12.8.0-amd64-netinst.iso", "debian"],
    ["/d/rhel-9.5-x86_64-dvd.iso", "rhel"], ["/d/backup-aarch64.img", ""], ["/d/holiday.iso", ""],
    // A folder never names the system
    ["/home/u/ubuntu/disk.iso", ""], ["/home/u/windows 11/tools.iso", ""]
].forEach(([name, os]) => eq("name " + name, Os.detect({ name }), os));

// What the image says of itself wins over its label, its label over its name
eq("inside beats label", Os.detect({ "inside": "Linux Mint 22 \"Wilma\" - Release amd64 20240718\n", "label": "Ubuntu", "name": "/d/debian.iso" }), "linuxmint");
eq("label beats name", Os.detect({ "inside": "", "label": "Kali Live", "name": "/d/debian.iso" }), "kali");
eq("os-release ID wins over its words", Os.detect({ "inside": "NAME=\"Pop!_OS\"\nID=pop\nID_LIKE=\"ubuntu debian\"\n" }), "pop");
eq("an unknown ID falls back to the words", Os.detect({ "inside": "ID=strange\nNAME=\"Based on Debian\"\n" }), "debian");
eq("Proxmox's own id file", Os.detect({ "inside": "RELEASE='9.3'\nISONAME='proxmox-ve'\nPRODUCT='pve'\n", "label": "x" }), "proxmox");
eq("nothing known", Os.detect({}), "");
eq("nothing at all", Os.detect(null), "");

// os-release
eq("os-release read", Os.release("NAME=\"Fedora Linux\"\nID=fedora\nLOGO=fedora-logo-icon\nVERSION_ID=45\n"), { "id": "fedora", "like": [], "logo": "fedora-logo-icon" });
eq("quotes, ID_LIKE, aliases", Os.release("ID=\"opensuse-tumbleweed\"\nID_LIKE='suse opensuse'\n"), { "id": "opensuse", "like": ["suse", "opensuse"], "logo": "" });
eq("a logo that is no plain name is dropped", Os.release("ID=x\nLOGO=../../etc/passwd\n").logo, "");
eq("an id that is no plain name is dropped", [Os.id("a b"), Os.id("../x"), Os.id("Arch"), Os.id("archlinux")], ["", "", "arch", "arch"]);

// Icon names
eq("icons of fedora", Os.icons("fedora"), ["distributor-logo-fedora", "fedora-logo", "fedora-logo-icon", "fedora"]);
eq("the running system: LOGO= first, then its family", Os.icons("nobara", "nobara-logo", ["fedora"]).slice(0, 6), ["nobara-logo", "distributor-logo-nobara", "nobara-logo-icon", "nobara", "distributor-logo-fedora", "fedora-logo"]);
eq("arch is drawn as archlinux too", Os.icons("arch").includes("distributor-logo-archlinux"), true);
eq("mint under its three names", ["distributor-logo-linuxmint", "distributor-logo-mint", "distributor-logo-linux-mint"].every(n => Os.icons("linuxmint").includes(n)), true);
eq("no system, no icon", Os.icons(""), []);

// Commands: argv only, the path after -- or as an option's value
const p = "/d/-x 'odd'.iso";
eq("stat", Os.stamp(p), ["stat", "-L", "-c", "%Y", "--", p]);
eq("key", [Os.key(p, "1796291909\n"), Os.key(p, "stat: cannot stat"), Os.key(p, "")], [p + "\n1796291909", "", ""]);
eq("blkid first", Os.labels(p)[0], ["blkid", "-o", "value", "-s", "LABEL", "--", p]);
eq("every label command names the path once, whole", Os.labels(p).every(a => a.filter(x => x === p).length === 1), true);
eq("7z prints the files to stdout", Os.insides(p)[0], ["7z", "e", "-so", "-bd", "-bso0", "-bsp0", "--", p, ".disk/info", "etc/os-release", ".pve-cd-id.txt", "arch/version"]);
eq("labels read back", [Os.label("blkid", "PVE\n"), Os.label("isoinfo", "CD-ROM is in ISO 9660 format\nSystem id: \nVolume id: Fedora-WS-Live-45\nVolume set id: \n"), Os.label("file", "ISO 9660 CD-ROM filesystem data (DOS/MBR boot sector) 'PVE' (bootable)\n"), Os.label("file", "data\n"), Os.label("blkid", "")], ["PVE", "Fedora-WS-Live-45", "PVE", "", ""]);

// The mark, on 4x4 pictures: o is clear, letters are solid colours
const ink = { "o": [0, 0, 0, 0], "b": [40, 90, 200, 255], "w": [255, 255, 255, 255], "k": [0, 0, 0, 255], "n": [30, 60, 160, 255], "y": [240, 150, 30, 255] };
function px(rows) {
    return rows.join("").split("").reduce((all, c) => all.concat(ink[c]), []);
}
eq("a flat logo keeps its alpha", Os.mark(px(["obbo", "bbbb", "bbbb", "obbo"]), 4), [0, 255, 255, 0, 255, 255, 255, 255, 255, 255, 255, 255, 0, 255, 255, 0]);
eq("two close tones stay flat", Os.mark(px(["bbnn", "bbnn", "oooo", "oooo"]), 4).slice(0, 8), [255, 255, 255, 255, 255, 255, 255, 255]);
eq("a white glyph on a plate: the plate goes", Os.mark(px(["bbbb", "bwwb", "bbwb", "bbbb"]), 4), [0, 0, 0, 0, 0, 255, 255, 0, 0, 0, 255, 0, 0, 0, 0, 0]);
eq("a dark glyph on a white plate: the plate goes", Os.mark(px(["wwww", "wkkw", "wwkw", "wwww"]), 4), [0, 0, 0, 0, 0, 255, 255, 0, 0, 0, 255, 0, 0, 0, 0, 0]);
eq("a plate of two tones: the one at the rim goes", Os.mark(px(["nnnn", "nwwn", "nbbn", "nnnn"]), 4).slice(4, 12), [0, 255, 255, 0, 0, 0, 0, 0]);
eq("no plate: white details are cut out of the body", Os.mark(px(["obooo", "bwboo", "obobo", "ooobb"]), 5), [0, 255, 0, 0, 0, 255, 0, 255, 0, 0, 0, 255, 0, 255, 0, 0, 0, 0, 255, 255]);
eq("no plate, a second colour: two strengths", Os.mark(px(["okooo", "kyooo", "okoko", "oookk"]), 5), [0, 255, 0, 0, 0, 255, 102, 0, 0, 0, 0, 255, 0, 255, 0, 0, 0, 0, 255, 255]);
eq("an empty picture", Os.mark(px(["oooo", "oooo", "oooo", "oooo"]), 4).every(a => a === 0), true);
done();
