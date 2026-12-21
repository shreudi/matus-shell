.pragma library

// Declarative definitions of quick-toggle kinds, default footprints, size
// constraints, and tray categories.

var TOGGLE_TYPES = {
    network: { kind: "toggle", category: "connectivity", defaultSize: [2, 1], maxHeight: 8 },
    bluetooth: { kind: "toggle", category: "connectivity", defaultSize: [2, 1], maxHeight: 8 },
    nightLight: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    idleInhibitor: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    dnd: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    gameMode: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    screenSnip: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    screenRecord: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    colorPicker: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    powerProfile: { kind: "toggle", category: "system", defaultSize: [2, 1], maxHeight: 8 },
    audio: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },
    mic: { kind: "toggle", category: "system", defaultSize: [1, 1], maxHeight: 8 },

    volumeSlider: { kind: "slider", category: "sliders", defaultSize: [5, 1], maxHeight: 8 },
    micSlider: { kind: "slider", category: "sliders", defaultSize: [5, 1], maxHeight: 8 },
    brightnessSlider: { kind: "slider", category: "sliders", defaultSize: [5, 1], maxHeight: 8 }
};

function allTypes() {
    return Object.keys(TOGGLE_TYPES);
}

function canonicalType(type) {
    if (type === "brightness")
        return "brightnessSlider";
    if (type === "volume")
        return "volumeSlider";
    if (type === "microphone")
        return "micSlider";
    return type;
}

function displayName(type) {
    switch (canonicalType(type)) {
    case "network": return "Internet";
    case "bluetooth": return "Bluetooth";
    case "nightLight": return "Night Light";
    case "idleInhibitor": return "Keep Awake";
    case "dnd": return "Do Not Disturb";
    case "gameMode": return "Game Mode";
    case "powerProfile": return "Power Profile";
    case "screenSnip": return "Screen Snip";
    case "screenRecord": return "Screen Record";
    case "colorPicker": return "Color Picker";
    case "audio": return "Output";
    case "mic": return "Mic";
    case "volumeSlider": return "Volume";
    case "brightnessSlider": return "Brightness";
    case "micSlider": return "Mic Level";
    default: return type;
    }
}

function hasType(type) {
    return typeof type === "string" && TOGGLE_TYPES[canonicalType(type)] !== undefined;
}

function kind(type) {
    var metadata = TOGGLE_TYPES[canonicalType(type)];
    return metadata ? metadata.kind : "unknown";
}

// Tray section the type groups under when it is not on the grid.
function category(type) {
    var metadata = TOGGLE_TYPES[canonicalType(type)];
    return metadata && metadata.category ? metadata.category : "system";
}

function categoryOrder() {
    return ["connectivity", "system", "sliders"];
}

// Network/Bluetooth use the expanded-icon treatment: a larger icon docked left
// when wide, and a band-centered icon with centered labels when tall.
function centerExpandedIcon(type) {
    var resolved = canonicalType(type);
    return resolved === "network" || resolved === "bluetooth";
}

// Types that swap to the endpoint face (shape icon + caption/title + big
// metric) when resized taller than one row.
function endpointType(type) {
    var resolved = canonicalType(type);
    if (resolved === "network" || resolved === "bluetooth" || resolved === "audio" || resolved === "mic")
        return resolved;
    return "";
}

// Dialog sheet ID triggered when a tile or slider opens its menu.
function menuDialog(type) {
    var resolved = canonicalType(type);
    if (resolved === "network")
        return "wifi";
    if (resolved === "bluetooth")
        return "bluetooth";
    if (resolved === "audio" || resolved === "volumeSlider")
        return "audioOutput";
    if (resolved === "mic" || resolved === "micSlider")
        return "audioInput";
    return "";
}

function hasMenu(type) {
    return menuDialog(type) !== "";
}

// Static icon glyphs for toggles without dynamic state icons.
function defaultIcon(type) {
    switch (canonicalType(type)) {
    case "nightLight": return "bedtime";
    case "idleInhibitor": return "coffee";
    case "dnd": return "notifications_paused";
    case "gameMode": return "sports_esports";
    case "screenSnip": return "screenshot_region";
    case "screenRecord": return "screen_record";
    case "colorPicker": return "colorize";
    default: return "";
    }
}

function volumeIcon(volume, muted) {
    if (muted || volume === 0)
        return "volume_off";
    var vol = volume || 0;
    if (vol <= 33)
        return "volume_mute";
    if (vol <= 66)
        return "volume_down";
    return "volume_up";
}

function micIcon(volume, muted) {
    return (muted || !volume) ? "mic_off" : "mic";
}

// Widget tiles render as real delegates in the tray; nothing needs a cheap preview.
function usesTrayPreview(type) {
    return false;
}

function isPermanent(type) {
    return false;
}

function availableForFamily(type, family) {
    return true;
}

function isResizable(type, columns) {
    var metadata = TOGGLE_TYPES[canonicalType(type)];
    if (!metadata)
        return true;
    if (metadata.allowedSizes) {
        var fitting = metadata.allowedSizes.filter(function (candidate) {
            return candidate[0] <= positiveColumns(columns);
        });
        return fitting.length > 1;
    }
    return true;
}

function defaultSize(type) {
    var metadata = TOGGLE_TYPES[canonicalType(type)];
    if (!metadata)
        return [1, 1];
    return [metadata.defaultSize[0], metadata.defaultSize[1]];
}

function finiteInteger(value, fallback) {
    var number = Number(value);
    if (!isFinite(number))
        return fallback;
    return Math.floor(number);
}

function positiveColumns(columns) {
    return Math.max(1, finiteInteger(columns, 1));
}

function distance(width, height, candidate) {
    return Math.abs(width - candidate[0]) + Math.abs(height - candidate[1]);
}

function normalizeSize(type, width, height, columns) {
    var resolvedType = canonicalType(type);
    var metadata = TOGGLE_TYPES[resolvedType];
    var cols = positiveColumns(columns);
    var fallback = defaultSize(resolvedType);
    var minW = metadata && metadata.minWidth !== undefined ? metadata.minWidth : ((metadata && metadata.kind === "widget") ? 1 : 0);
    var minH = metadata && metadata.minHeight !== undefined ? metadata.minHeight : 1;
    var rawW = finiteInteger(width, fallback[0]);
    var normalizedHeight = Math.max(minH, finiteInteger(height, fallback[1]));

    if (metadata && metadata.fixedHeight !== undefined)
        normalizedHeight = metadata.fixedHeight;

    if (metadata.maxHeight !== undefined)
        normalizedHeight = Math.min(normalizedHeight, metadata.maxHeight);

    // Height > 1 vertical tiles must be at least 1 column wide to maintain grid alignment.
    // Width 0 (square cell width = cellHeight) is only allowed for single-row (height === 1) compact toggles.
    // Sliders must also be at least 1 column wide.
    if (normalizedHeight > 1 || (metadata && metadata.kind === "slider")) {
        minW = Math.max(1, minW);
    }

    var normalizedWidth = Math.max(minW, rawW);

    if (!metadata)
        return [Math.min(normalizedWidth, cols), normalizedHeight];

    if (metadata.allowedSizes) {
        var fittingSizes = [];
        for (var i = 0; i < metadata.allowedSizes.length; i++) {
            var candidate = metadata.allowedSizes[i];
            if (candidate[0] <= cols)
                fittingSizes.push(candidate);
        }

        if (fittingSizes.length === 0)
            return [cols, 1];

        var best = fittingSizes[0];
        var bestDistance = distance(normalizedWidth, normalizedHeight, best);
        for (var j = 1; j < fittingSizes.length; j++) {
            var candidateDistance = distance(normalizedWidth, normalizedHeight, fittingSizes[j]);
            if (candidateDistance < bestDistance) {
                best = fittingSizes[j];
                bestDistance = candidateDistance;
            }
        }
        return [best[0], best[1]];
    }

    // sizeW 0 is the legal square-width footprint (tile width = one cell
    // height) for single-row compact toggles (height === 1).
    return [Math.min(normalizedWidth, cols), normalizedHeight];
}

function isSizeAllowed(type, width, height, columns) {
    var resolvedType = canonicalType(type);
    var normalized = normalizeSize(resolvedType, width, height, columns);
    var requestedWidth = finiteInteger(width, -1);
    var requestedHeight = finiteInteger(height, -1);
    if (requestedWidth !== normalized[0] || requestedHeight !== normalized[1])
        return false;

    var metadata = TOGGLE_TYPES[resolvedType];
    var minW = metadata && metadata.minWidth !== undefined ? Math.min(metadata.minWidth, positiveColumns(columns)) : ((metadata && metadata.kind === "widget") ? 1 : 0);
    var minH = metadata && metadata.minHeight !== undefined ? metadata.minHeight : 1;
    if (requestedHeight > 1 || (metadata && metadata.kind === "slider")) {
        minW = Math.max(1, minW);
    }
    if (!metadata)
        return requestedWidth >= 1 && requestedWidth <= positiveColumns(columns) && requestedHeight >= 1;
    if (metadata.allowedSizes) {
        for (var i = 0; i < metadata.allowedSizes.length; i++) {
            if (metadata.allowedSizes[i][0] === requestedWidth && metadata.allowedSizes[i][1] === requestedHeight)
                return requestedWidth <= positiveColumns(columns);
        }
        return false;
    }
    if (metadata.fixedHeight !== undefined && requestedHeight !== metadata.fixedHeight)
        return false;
    return requestedWidth >= minW && requestedWidth <= positiveColumns(columns) && requestedHeight >= minH && requestedHeight <= (metadata.maxHeight || 8);
}

function item(type, id, width, height, columns, extraProps) {
    var resolvedType = canonicalType(type);
    var normalized = normalizeSize(resolvedType, width, height, columns);
    var stableId = typeof id === "string" && id.length > 0 ? id : resolvedType;
    var res = {
        "id": stableId,
        "type": resolvedType,
        "sizeW": normalized[0],
        "sizeH": normalized[1]
    };
    if (extraProps && typeof extraProps === "object") {
        for (var k in extraProps) {
            if (k !== "id" && k !== "type" && k !== "sizeW" && k !== "sizeH" && k !== "size" && k !== "layoutX" && k !== "layoutY" && k !== "pixelWidth")
                res[k] = extraProps[k];
        }
    }
    return res;
}

function asArray(value) {
    if (value === null || value === undefined)
        return [];
    if (Array.isArray(value))
        return value.slice();
    var result = [];
    if (typeof value.length === "number") {
        for (var i = 0; i < value.length; i++)
            result.push(value[i]);
    }
    return result;
}

function warn(options, message) {
    if (options && typeof options.warn === "function")
        options.warn(message);
    else if (!options || options.logWarnings !== false)
        console.warn(message);
}

function normalizePages(rawPages, columns, options) {
    var raw = asArray(rawPages);
    if (raw.length === 0)
        return [[]];

    if (raw[0] && typeof raw[0] === "object" && !Array.isArray(raw[0]) && raw[0].type !== undefined)
        raw = [raw];

    var result = [];
    var seen = Object.create(null);
    for (var pageIndex = 0; pageIndex < raw.length; pageIndex++) {
        var sourcePage = asArray(raw[pageIndex]);
        var page = [];
        for (var itemIndex = 0; itemIndex < sourcePage.length; itemIndex++) {
            var source = sourcePage[itemIndex];
            if (!source || typeof source !== "object")
                continue;
            var type = typeof source.type === "string" ? source.type : "";
            if (type.length === 0)
                continue;

            var id = typeof source.id === "string" && source.id.length > 0 ? source.id : type;
            if (seen[id]) {
                warn(options, "[QuickToggleCatalog] Ignoring duplicate toggle id: " + id);
                continue;
            }
            seen[id] = { "page": pageIndex, "index": itemIndex };

            var sourceWidth = source.sizeW !== undefined ? source.sizeW : source.size;
            if (!hasType(type)) {
                warn(options, "[QuickToggleCatalog] Ignoring unknown toggle type: " + type);
                continue;
            }
            var sourceSize = item(type, id, sourceWidth, source.sizeH, columns, source);
            page.push(sourceSize);
        }
        result.push(page);
    }

    return result.length > 0 ? result : [[]];
}
