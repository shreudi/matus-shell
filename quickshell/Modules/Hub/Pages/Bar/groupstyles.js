// Shared copy for bar widget-group style modes (illustrator header + settings rows)
.pragma library

function subtitle(style) {
    return style === "segmented" ? "Neighbouring widgets fuse, ChromeOS style" : style === "none" ? "No widget backgrounds at all" : "Each widget is its own floating pill"
}
